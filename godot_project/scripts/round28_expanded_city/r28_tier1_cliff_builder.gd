extends Node3D
class_name R28Tier1CliffBuilder

## Round 28 Expanded Tier 1 (5.5x Grand Capital: +12m Cliffside Mid-Town, West Upper Stair
## Landing Pad, West Bridgehead & West Caravan Frontier Town w/ Kingdom Gatehouse & Valley Ramp,
## 7-Arch Stone Viaduct, Twin Round-Tower Gatehouse, 6 Hanging Cliff Houses, Curved Waterfalls,
## East Viewing Bridge + Cliffside Tea-Garden + East Winery Promenade w/ Coastal Stair,
## East Switchback Stairway +12m->+18m->+24m, and Continuous Stratified Cliff Backing [-158..+146]).

const R27Mats := preload("res://scripts/round27_nextgen/r27_hd2d_materials.gd")
const R27Props3D := preload("res://scripts/round27_nextgen/r27_prop_3d_library.gd")
const R28Trees := preload("res://scripts/round28_expanded_city/r28_tree_3d_library.gd")

const ELEV_X := 22.0
const ELEV_Z := 46.0
const ELEV_STOPS := [
	{"idx": 0, "y": 0.0,  "label": "0m 河港商业码头",  "exit_pos": Vector3(18.5, 0.0,  46.0)},
	{"idx": 1, "y": 12.0, "label": "+12m 崖壁中城栈道", "exit_pos": Vector3(18.5, 12.0, 46.0)},
	{"idx": 2, "y": 24.0, "label": "+24m 台地拱廊主城", "exit_pos": Vector3(18.5, 24.0, 46.0)},
]
const ELEV_SPEED_MPS := 5.6
const SUN_RAY_DIR := Vector3(0.62, -0.34, -0.71)
const LAYER_WALKABLE := 1
const LAYER_SOLID := 2
const LAYER_GUARDRAIL := 32

var _mats: R27Mats = null
var _root: Node3D = null
var _water_mats: Array[ShaderMaterial] = []
var _godray_mats: Array[ShaderMaterial] = []
var _windbell_pivots: Array[Dictionary] = []
var _lantern_lights: Array[Dictionary] = []
var _anim_t: float = 0.0
var _mist_tex_cache: Texture2D = null

var _elev_body: AnimatableBody3D = null
var _elev_gears: Array[Node3D] = []
var _elev_car_gate: Node3D = null
var _elev_stop_gates: Array[Node3D] = []
var _elev_current_stop: int = 0
var _elev_target_stop: int = 0
var _elev_y: float = 0.0
var _elev_moving: bool = false
var _elev_progress: float = 1.0
var _elev_call_anchors: Array[Dictionary] = []

var _shop_anchors: Array[Dictionary] = []
var _npc_anchors: Array[Dictionary] = []
var _interact_anchors: Array[Dictionary] = []
var _audit_items: Array[Dictionary] = []


func build(parent: Node3D, mats: R27Mats) -> void:
	_mats = mats
	_clear_state()

	_root = Node3D.new()
	_root.name = "Tier1_ExpandedCliffMidTown"
	parent.add_child(_root)

	_build_terraced_cliff_massif()
	_build_tier1_cliff_decks_and_promenade()
	_build_west_upper_stair_landing_pad()
	_build_7arch_viaduct_and_gatehouse()
	_build_west_bridgehead_travellers_plaza()
	_build_west_caravan_frontier_town()
	_build_6_hanging_cliff_houses()
	_build_cascading_waterfall()
	_build_east_viewing_bridge_and_tea_bastion()
	_build_east_winery_promenade_and_stair()
	_build_east_switchback_stairway()
	_build_central_ceremonial_stairs()
	_build_mechanical_elevator_and_east_skywalk()
	_build_tier1_godrays()
	_register_anchors()


func _clear_state() -> void:
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null
	_water_mats.clear()
	_godray_mats.clear()
	_windbell_pivots.clear()
	_lantern_lights.clear()
	_elev_body = null
	_elev_gears.clear()
	_elev_car_gate = null
	_elev_stop_gates.clear()
	_elev_current_stop = 0
	_elev_target_stop = 0
	_elev_y = 0.0
	_elev_moving = false
	_elev_progress = 1.0
	_elev_call_anchors.clear()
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


func get_elevator_call_anchors() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for a in _elev_call_anchors:
		var d := (a as Dictionary).duplicate(true)
		if str(d.get("kind", "")) == "elevator_panel":
			d["pos"] = Vector3(ELEV_X + 1.15, _elev_y, ELEV_Z - 1.25)
		out.append(d)
	return out


func call_elevator_to_stop(stop_idx: int) -> void:
	var clamped := clampi(stop_idx, 0, ELEV_STOPS.size() - 1)
	if clamped == _elev_current_stop and not _elev_moving:
		return
	_elev_target_stop = clamped
	_elev_moving = true
	_elev_progress = 0.0


func get_elevator_state() -> Dictionary:
	var cpos := Vector3(ELEV_X, _elev_y, ELEV_Z)
	return {
		"current_stop": _elev_current_stop,
		"current_stop_idx": _elev_current_stop,
		"target_stop": _elev_target_stop,
		"target_stop_idx": _elev_target_stop,
		"moving": _elev_moving,
		"is_moving": _elev_moving,
		"platform_y": _elev_y,
		"car_y": _elev_y,
		"platform_pos": cpos,
		"car_center": cpos,
		"platform_body": _elev_body,
		"car_body": _elev_body,
		"stops": ELEV_STOPS,
		"progress": _elev_progress,
	}


func is_pos_on_elevator(pos: Vector3) -> bool:
	return (
		absf(pos.x - ELEV_X) <= 1.95
		and absf(pos.z - ELEV_Z) <= 1.95
		and absf(pos.y - _elev_y) <= 1.45
	)


func step_animations(dt: float) -> void:
	_anim_t += dt
	for wm in _water_mats:
		if wm != null:
			wm.set_shader_parameter("u_anim_time", _anim_t)
	for gm in _godray_mats:
		if gm != null:
			gm.set_shader_parameter("u_anim_time", _anim_t)

	for wb in _windbell_pivots:
		var node := wb["node"] as Node3D
		if node != null and is_instance_valid(node):
			var ph := float(wb["phase"])
			node.rotation.z = sin(_anim_t * 2.2 + ph) * 0.08
			node.rotation.x = cos(_anim_t * 1.7 + ph * 1.3) * 0.04

	for ll in _lantern_lights:
		var ol := ll["light"] as OmniLight3D
		if ol != null and is_instance_valid(ol):
			var base_e := float(ll["base_energy"])
			var ph := float(ll["phase"])
			ol.light_energy = base_e * (0.94 + 0.06 * sin(_anim_t * 4.4 + ph))

	_step_elevator(dt)


func _step_elevator(dt: float) -> void:
	if _elev_body == null or not is_instance_valid(_elev_body):
		return

	var target_y := float((ELEV_STOPS[_elev_target_stop] as Dictionary)["y"])
	var start_y := float((ELEV_STOPS[_elev_current_stop] as Dictionary)["y"])
	if _elev_moving:
		var dy := target_y - _elev_y
		var step := ELEV_SPEED_MPS * dt
		if absf(dy) <= maxf(0.02, step):
			_elev_y = target_y
			_elev_current_stop = _elev_target_stop
			_elev_moving = false
			_elev_progress = 1.0
		else:
			_elev_y += signf(dy) * step
			var span := maxf(0.1, absf(target_y - start_y))
			_elev_progress = clampf(absf(_elev_y - start_y) / span, 0.0, 1.0)
	else:
		_elev_y = target_y

	_elev_body.position = Vector3(ELEV_X, _elev_y, ELEV_Z)

	var gear_spd := 72.0 if _elev_moving else 10.0
	for gi in range(_elev_gears.size()):
		var gnode := _elev_gears[gi]
		if gnode != null and is_instance_valid(gnode):
			var dir_s := 1.0 if (gi % 2 == 0) else -1.0
			gnode.rotate_z(deg_to_rad(gear_spd * dir_s) * dt)

	if _elev_car_gate != null and is_instance_valid(_elev_car_gate):
		var want_car_y := 1.92 if not _elev_moving else 0.0
		_elev_car_gate.position.y = lerpf(_elev_car_gate.position.y, want_car_y, clampf(dt * 12.0, 0.0, 1.0))

	for si in range(_elev_stop_gates.size()):
		var sg := _elev_stop_gates[si]
		if sg != null and is_instance_valid(sg):
			var stop_y := float((ELEV_STOPS[si] as Dictionary)["y"])
			var open_here := (not _elev_moving) and (_elev_current_stop == si)
			var want_y := stop_y + (2.05 if open_here else 0.0)
			sg.position.y = lerpf(sg.position.y, want_y, clampf(dt * 12.0, 0.0, 1.0))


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
	scale_max: float = 1.85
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
	proc.spread = 44.0
	proc.initial_velocity_min = 0.60
	proc.initial_velocity_max = 1.85
	proc.gravity = Vector3(0.0, -0.25, 0.0)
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
	qm.size = Vector2(1.12, 1.12)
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
	pm.subdivide_width = 1
	pm.subdivide_depth = 1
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


func _add_lantern(parent: Node3D, l_name: String, base_pos: Vector3, energy: float = 1.35, range_m: float = 9.0, phase: float = 0.0, audit_it: bool = true) -> void:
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
	if audit_it:
		_record_audit(l_name, "prop", base_pos, Vector3(0.42, 3.1, 0.42), base_pos.y, g)


func _add_wall_sconce(parent: Node3D, s_name: String, pos: Vector3, energy: float = 1.20, range_m: float = 7.5, phase: float = 0.0) -> void:
	var g := Node3D.new()
	g.name = s_name
	g.position = pos
	parent.add_child(g)
	_mats.add_textured_box(g, "IronBracket", Vector3(0.0, 0.22, 0.0), Vector3(0.42, 0.10, 0.12), "stone_foundation", 1.0, Color(0.28, 0.28, 0.30), false, LAYER_SOLID)
	R27Props3D.add_3d_lantern(g, _mats, "SconceLantern3D", Vector3(0.0, -0.34, 0.0), 0.40, 0.50, 1.55, true)
	var ol := OmniLight3D.new()
	ol.name = "SconceLight"
	ol.position = Vector3(0.0, -0.10, 0.0)
	ol.light_color = Color("#FFCC78")
	ol.light_energy = energy
	ol.omni_range = range_m
	ol.omni_attenuation = 1.25
	ol.shadow_enabled = false
	g.add_child(ol)
	_lantern_lights.append({"light": ol, "base_energy": energy, "phase": phase})


func _add_hanging_windbell(parent: Node3D, b_name: String, pivot_pos: Vector3, phase: float) -> void:
	var pivot := Node3D.new()
	pivot.name = b_name
	pivot.position = pivot_pos
	parent.add_child(pivot)
	_mats.mark_no_batch(pivot)
	var c := _mats.add_textured_box(pivot, "Cord", Vector3(0.0, -0.14, 0.0), Vector3(0.04, 0.28, 0.04), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID, false)
	var b := _mats.add_textured_box(pivot, "BellBody", Vector3(0.0, -0.34, 0.0), Vector3(0.18, 0.20, 0.18), "wood_oak_furniture", 1.0, Color(1.18, 0.92, 0.44), false, LAYER_SOLID, false)
	var t := _mats.add_textured_box(pivot, "Tag", Vector3(0.0, -0.56, 0.0), Vector3(0.09, 0.24, 0.02), "awning_red_cream", 1.0, Color.WHITE, false, LAYER_SOLID, false)
	_mats.set_node_cast_shadow(c, false)
	_mats.set_node_cast_shadow(b, false)
	_mats.set_node_cast_shadow(t, false)
	_mats.consolidate_rigid_group(pivot)
	_windbell_pivots.append({"node": pivot, "phase": phase})


func _add_pine_tree(parent: Node3D, p_name: String, base_pos: Vector3, scale_f: float, yaw_deg: float, cluster: bool, _tint: Color = Color.WHITE) -> void:
	var bright_tint := Color(0.96, 1.02, 0.95) if cluster else Color(0.98, 1.02, 0.96)
	var g := (
		R28Trees.add_3d_pine_cluster(parent, _mats, p_name, base_pos, scale_f, yaw_deg, bright_tint)
		if cluster
		else R28Trees.add_3d_pine_tall(parent, _mats, p_name, base_pos, scale_f, yaw_deg, bright_tint)
	)
	_record_audit(p_name, "tree", base_pos, Vector3(2.8 * scale_f, 7.8 * scale_f, 2.8 * scale_f), base_pos.y, g)


func _add_oak_tree(parent: Node3D, t_name: String, base_pos: Vector3, canopy_scale: float, yaw_deg: float) -> void:
	var g := R28Trees.add_3d_oak_organic(parent, _mats, t_name, base_pos, canopy_scale, yaw_deg, Color(0.99, 1.01, 0.94))
	_record_audit(t_name, "tree", base_pos, Vector3(2.6 * canopy_scale, 5.5 * canopy_scale, 2.6 * canopy_scale), base_pos.y, g)


func _add_cliff_vine(parent: Node3D, v_name: String, pos: Vector3, scale_v: Vector3, yaw_deg: float, tint: Color = Color(0.95, 1.0, 0.92)) -> void:
	R28Trees.add_3d_cliff_vine(parent, _mats, v_name, pos, scale_v, yaw_deg, tint)


func _add_river_boulder(parent: Node3D, b_name: String, pos: Vector3, scale_v: Vector3, yaw_deg: float, large: bool, wet_y: float = 1.8) -> void:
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


func _add_strata_cliff(parent: Node3D, c_name: String, glb_name: String, pos: Vector3, scale_v: Vector3, yaw_deg: float, cliff_mat: Material) -> void:
	_mats.add_r27_glb_instance(parent, c_name, glb_name, pos, scale_v, yaw_deg, {"_all": cliff_mat}, true, true)


func _add_bench(parent: Node3D, b_name: String, base_pos: Vector3, yaw_deg: float = 0.0) -> void:
	_mats.add_rotated_textured_box(parent, b_name + "_Seat", base_pos + Vector3(0.0, 0.44, 0.0), Vector3(2.0, 0.14, 0.56), yaw_deg, "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_rotated_textured_box(parent, b_name + "_Leg", base_pos + Vector3(0.0, 0.21, 0.0), Vector3(1.65, 0.42, 0.42), yaw_deg, "stone_foundation", 2.0, Color.WHITE, false, LAYER_SOLID)
	_record_audit(b_name, "prop", base_pos, Vector3(2.0, 0.52, 0.56), base_pos.y, parent)


func _add_stair_side_cheek(parent: Node3D, rname: String, p0: Vector3, p1: Vector3, lateral_offset: Vector3) -> void:
	var a := p0 + lateral_offset
	var b := p1 + lateral_offset
	var delta := b - a
	var length := delta.length()
	var mid := (a + b) * 0.5
	var horiz := Vector2(delta.x, delta.z).length()
	var yaw := rad_to_deg(atan2(-delta.x, -delta.z))
	var pitch := rad_to_deg(atan2(delta.y, maxf(0.1, horiz)))

	var rail := _mats.add_rotated_textured_box(parent, rname + "_Rail", mid + Vector3(0.0, 0.85, 0.0), Vector3(0.32, 0.22, length + 0.4), yaw, "plaza_flagstone", 3.0, Color.WHITE, false, LAYER_SOLID | LAYER_GUARDRAIL)
	rail.rotation.x = deg_to_rad(pitch)
	var wall := _mats.add_rotated_textured_box(parent, rname + "_Wall", mid + Vector3(0.0, 0.22, 0.0), Vector3(0.28, 0.90, length + 0.2), yaw, "stone_foundation", 3.0, Color.WHITE, false, LAYER_SOLID | LAYER_GUARDRAIL)
	wall.rotation.x = deg_to_rad(pitch)
	var y_bot := minf(a.y, b.y) - 0.15
	for si in range(3):
		var t0 := float(si) / 3.0
		var t1 := float(si + 1) / 3.0
		var p_seg := a.lerp(b, (t0 + t1) * 0.5)
		var y_top := maxf(a.lerp(b, t0).y, a.lerp(b, t1).y) + 1.15
		var col_h := y_top - y_bot
		_mats.add_world_collider_box(parent, "%s_Col_%d" % [rname, si], Vector3(p_seg.x, (y_bot + y_top) * 0.5, p_seg.z), Vector3(0.38, col_h, length / 3.0 + 0.25), yaw, LAYER_SOLID | LAYER_GUARDRAIL)


func _build_terraced_cliff_massif() -> void:
	var g := _make_group("Tier1_TerracedSandstoneCliff")
	var cliff_mat := _mats.get_triplanar_cliff_mat(0.60, Color(0.92, 0.90, 0.88), Color(0.66, 0.86, 0.48), 1.6)
	# Under-deck shaded cliff strata material (prevents bright neon-green grass shelves under cantilevered walkways/towers in 03/04!)
	var cliff_under_mat := _mats.get_triplanar_cliff_mat(0.94, Color(0.84, 0.80, 0.76), Color(0.42, 0.56, 0.34), 1.6)

	# 1. Recessed Lower Cliff Cores (0m -> +11.0m, strictly below +12m deck!)
	_mats.add_textured_box(g, "LowerCliffCore",     Vector3( -1.6, 4.55, 30.6), Vector3(34.8, 12.1, 21.2), "cliff_rock_strata", 6.0, Color(0.88, 0.85, 0.82), true, LAYER_SOLID)
	_mats.add_textured_box(g, "LowerCliffWestCore", Vector3(-27.25, 4.55, 30.6), Vector3(16.5, 12.1, 21.2), "cliff_rock_strata", 6.0, Color(0.88, 0.85, 0.82), true, LAYER_SOLID)
	_mats.add_textured_box(g, "LowerCliffEastCore", Vector3( 32.9, 4.55, 30.6), Vector3(17.2, 12.1, 21.2), "cliff_rock_strata", 6.0, Color(0.88, 0.85, 0.82), true, LAYER_SOLID)

	# Grounded 0m -> +11.85m North Mountain Base spanning full 5.5x width [-146, +146]
	_mats.add_textured_box(g, "MountainBaseCliff_NorthCenter",  Vector3(   1.15, 4.425, -23.35), Vector3(72.7, 14.85, 86.3), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "MountainBaseCliff_NorthWest",    Vector3( -59.6,  4.425, -14.5),  Vector3(48.8, 14.85, 60.0), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "MountainBaseCliff_NorthEast",    Vector3(  62.75, 4.425, -13.0),  Vector3(50.5, 14.85, 63.0), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "MountainBaseCliff_NorthFarWest", Vector3(-115.0,  4.425, -17.0),  Vector3(62.0, 14.85, 70.0), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "MountainBaseCliff_NorthFarEast", Vector3( 117.0,  4.425, -13.0),  Vector3(58.0, 14.85, 74.0), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "LowerCliffWestFlank", Vector3(-27.0, 4.5, 23.0), Vector3(15.2, 13.0, 6.4), "cliff_rock_strata", 6.0, Color.WHITE, true, LAYER_SOLID)

	# 2. Sculpted Stratified 0m -> +12m Cliff Modules (STRICT HARD CLAMP: Y_top <= 11.00m! Uses cliff_under_mat under promenade/towers)
	for si in range(5):
		var lower_south_strata := [
			["cliff_strata_a.glb", Vector3(-26.5, 0.0, 40.6), Vector3(0.70, 0.88, 0.68),  2.0],
			["cliff_strata_b.glb", Vector3(-16.0, 0.0, 41.2), Vector3(0.68, 0.90, 0.70), -2.0],
			["cliff_strata_c.glb", Vector3( -3.8, 0.0, 41.3), Vector3(0.68, 0.89, 0.72),  1.5],
			["cliff_strata_a.glb", Vector3(  8.4, 0.0, 41.1), Vector3(0.68, 0.90, 0.68), -1.5],
			["cliff_strata_b.glb", Vector3( 28.6, 0.0, 41.4), Vector3(0.42, 0.88, 0.66),  2.5],
		]
		var sa := lower_south_strata[si] as Array
		_add_strata_cliff(g, "LowerStrataSouth_%d" % si, str(sa[0]), sa[1] as Vector3, sa[2] as Vector3, float(sa[3]), cliff_under_mat)

	var west_canyon_strata := [
		["cliff_strata_a.glb", Vector3(-35.2, -2.2,  14.0), Vector3(0.88, 1.08, 0.92), -88.0],
		["cliff_strata_b.glb", Vector3(-35.0, -2.2,  -3.5), Vector3(0.95, 1.10, 0.95), -92.0],
		["cliff_strata_c.glb", Vector3(-34.9, -2.2, -21.5), Vector3(0.98, 1.10, 0.95), -87.0],
		["cliff_strata_a.glb", Vector3(-34.6, -2.2, -38.5), Vector3(0.90, 1.08, 0.92), -93.0],
	]
	for wci in range(west_canyon_strata.size()):
		var wc := west_canyon_strata[wci] as Array
		_add_strata_cliff(g, "WestCanyonStrata_%d" % wci, str(wc[0]), wc[1] as Vector3, wc[2] as Vector3, float(wc[3]), cliff_under_mat)

	# Waterfall Back Rocks + 04 Blemish Fix: replace protruding green-topped EastWaterfallFlankLower with stone coping buttress + sculpted river boulders!
	_mats.add_textured_box(g, "WaterfallBackRockLower", Vector3(36.2, 5.55, 48.2), Vector3(6.8, 11.1, 5.2), "water_stone_moss", 4.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "WaterfallBackRockUpper", Vector3(36.2, 17.8, 46.2), Vector3(6.8, 11.6, 1.4), "water_stone_moss", 4.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "WaterfallCatchBasinButtress", Vector3(41.9, 4.15, 49.4), Vector3(4.2, 13.7, 6.2), "water_stone_moss", 4.0, Color(0.90, 0.89, 0.86), true, LAYER_SOLID)
	_mats.add_textured_box(g, "WaterfallCatchBasinCoping",   Vector3(41.9, 11.12, 49.4), Vector3(4.5, 0.28, 6.5), "curb_stone", 3.0, Color(0.92, 0.90, 0.86), true, LAYER_SOLID)
	_add_river_boulder(g, "WaterfallCatchBoulder_TopE", Vector3(41.6, 11.2, 48.6), Vector3(1.15, 0.95, 1.15), -32.0, true, 12.1)
	_add_river_boulder(g, "WaterfallCatchBoulder_TopS", Vector3(41.0, 10.9, 51.4), Vector3(0.95, 0.88, 1.00),  48.0, false, 12.1)
	_add_river_boulder(g, "WaterfallCatchBoulder_MidE", Vector3(43.2,  5.6, 51.8), Vector3(1.25, 1.45, 1.15),  16.0, true, 7.2)
	_add_river_boulder(g, "WaterfallCatchBoulder_LowE", Vector3(42.8,  0.8, 52.8), Vector3(1.15, 1.25, 1.10), -54.0, false, 1.8)

	# 3. Continuous Upper Cliff Backing (+12m -> +23.3m) across FULL 5.5x EXPANDED WIDTH X in [-146, +144]
	#    Respects West Cliff Stair Notch (X in [-44, -36], Z >= 10), East Switchback Notch (X in [68.5, 75.5], Z >= 21.8),
	#    Tier 2 Far-West Villas South Wall (Z <= 16.0, buttresses Z=16..21.2), and Tier 2 East Spice Promenade (Z <= 24.0, Y=24.0)!
	_mats.add_textured_box(g, "UpperCliffContinuousBacking_Center", Vector3(  4.0, 17.70, 15.25), Vector3(79.0, 11.80, 7.5), "cliff_rock_strata", 6.0, Color(0.86, 0.83, 0.80), true, LAYER_SOLID)
	_mats.add_textured_box(g, "UpperCliffWallW",                    Vector3(-19.5, 17.70, 16.4),  Vector3(31.0, 11.80, 6.4), "cliff_rock_strata", 6.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "UpperCliffWallE1",                   Vector3(  8.8, 17.70, 16.4),  Vector3(10.0, 11.80, 6.4), "cliff_rock_strata", 6.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "UpperCliffWallE2",                   Vector3( 31.5, 17.70, 16.4),  Vector3(22.0, 11.80, 6.4), "cliff_rock_strata", 6.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "UpperCliffBacking_WestWing",         Vector3(-64.40, 17.65, 12.45), Vector3(39.1, 11.70, 6.8), "cliff_rock_strata", 6.0, Color(0.86, 0.83, 0.80), true, LAYER_SOLID)
	_mats.add_textured_box(g, "UpperCliffBacking_WestStairNotch",   Vector3(-40.0,  17.65,  5.8), Vector3( 9.5, 11.70, 6.8), "cliff_rock_strata", 6.0, Color(0.86, 0.83, 0.80), true, LAYER_SOLID)
	_mats.add_textured_box(g, "UpperCliffBacking_FarWest",          Vector3(-115.0, 17.60, 12.6), Vector3(62.0, 11.60, 6.2), "cliff_rock_strata", 6.0, Color(0.86, 0.83, 0.80), true, LAYER_SOLID)
	_mats.add_textured_box(g, "UpperCliffBacking_EastWing1",        Vector3( 55.25, 17.65, 19.0), Vector3(26.5, 11.70, 6.4), "cliff_rock_strata", 6.0, Color(0.86, 0.83, 0.80), true, LAYER_SOLID)
	_mats.add_textured_box(g, "UpperCliffBacking_EastStairNotch",   Vector3( 72.0,  17.65, 18.0), Vector3( 7.2, 11.70, 6.4), "cliff_rock_strata", 6.0, Color(0.86, 0.83, 0.80), true, LAYER_SOLID)
	_mats.add_textured_box(g, "UpperCliffBacking_EastWing2",        Vector3( 81.75, 17.65, 18.8), Vector3(12.5, 11.70, 5.8), "cliff_rock_strata", 6.0, Color(0.86, 0.83, 0.80), true, LAYER_SOLID)
	_mats.add_textured_box(g, "UpperCliffBacking_FarEast",          Vector3( 116.0, 17.50, 20.2), Vector3(56.0, 11.40, 6.4), "cliff_rock_strata", 6.0, Color(0.86, 0.83, 0.80), true, LAYER_SOLID)

	var upper_strata := [
		["cliff_strata_a.glb", Vector3(-134.0, 11.8, 14.5), Vector3(0.95, 0.95, 0.56),  1.0],
		["cliff_strata_b.glb", Vector3(-115.0, 11.8, 14.5), Vector3(0.95, 0.95, 0.56), -1.5],
		["cliff_strata_c.glb", Vector3( -96.0, 11.8, 14.5), Vector3(0.95, 0.95, 0.56),  2.0],
		["cliff_strata_a.glb", Vector3(-74.0, 11.8, 14.5), Vector3(0.95, 0.96, 0.62),  1.0],
		["cliff_strata_b.glb", Vector3(-55.0, 11.8, 14.5), Vector3(0.95, 0.96, 0.62), -1.5],
		["cliff_strata_a.glb", Vector3(-26.5, 11.8, 19.3), Vector3(0.76, 0.96, 0.68),  1.5],
		["cliff_strata_b.glb", Vector3(-11.5, 11.8, 19.3), Vector3(0.75, 0.96, 0.68), -1.5],
		["cliff_strata_c.glb", Vector3(  8.8, 11.8, 19.3), Vector3(0.48, 0.96, 0.68),  2.0],
		["cliff_strata_c.glb", Vector3( 17.0, 11.8, 17.6), Vector3(0.42, 0.96, 0.62),  0.0],
		["cliff_strata_a.glb", Vector3( 26.5, 11.8, 19.3), Vector3(0.62, 0.96, 0.68), -2.0],
		["cliff_strata_b.glb", Vector3( 36.8, 11.8, 19.3), Vector3(0.56, 0.96, 0.68),  1.0],
		["cliff_strata_c.glb", Vector3( 54.0, 11.8, 21.8), Vector3(1.10, 0.96, 0.62), -1.0],
		["cliff_strata_a.glb", Vector3( 82.0, 11.8, 21.8), Vector3(0.62, 0.96, 0.62),  1.5],
		["cliff_strata_b.glb", Vector3(100.0, 11.8, 23.0), Vector3(0.95, 0.94, 0.56), -1.5],
		["cliff_strata_c.glb", Vector3(119.0, 11.8, 23.0), Vector3(0.95, 0.94, 0.56),  1.0],
		["cliff_strata_a.glb", Vector3(136.0, 11.8, 23.0), Vector3(0.75, 0.94, 0.56), -1.0],
	]
	for ui in range(upper_strata.size()):
		var ua := upper_strata[ui] as Array
		_add_strata_cliff(g, "UpperStrataFace_%d" % ui, str(ua[0]), ua[1] as Vector3, ua[2] as Vector3, float(ua[3]), cliff_under_mat)


func _build_tier1_cliff_decks_and_promenade() -> void:
	var g := _make_group("Tier1_CliffPromenadeDecks")

	# Main Tier 1 Mid-Town Deck (Y_top = 12.0, X in [-34.0, +35.0], Z in [20.0, 36.5])
	_mats.add_textured_box(g, "Tier1MidTownDeck", Vector3(0.5, 11.50, 28.25), Vector3(69.0, 1.00, 16.5), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)

	# Wide Uninterrupted Cantilevered Cliff Promenade (Y_top = 12.0, X in [-34.0, +20.0], Z in [36.5, 46.0])
	_mats.add_textured_box(g, "Tier1PromenadeMain", Vector3(-7.0, 11.65, 41.25), Vector3(54.0, 0.70, 9.5), "wood_deck_bridge", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_mats.add_textured_box(g, "Tier1ElevBoardingApron", Vector3(18.0, 11.65, 46.95), Vector3(4.0, 0.70, 1.90), "wood_deck_bridge", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_mats.add_textured_box(g, "Tier1PromenadeEastNorth", Vector3(27.25, 11.65, 40.25), Vector3(14.5, 0.70, 7.5), "wood_deck_bridge", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_mats.add_textured_box(g, "Tier1WaterfallOverlookDeck", Vector3(29.25, 11.65, 44.9), Vector3(10.5, 0.70, 1.8), "wood_deck_bridge", 4.0, Color.WHITE, true, LAYER_WALKABLE)

	# Grounded Vertical Stone Buttress Piers supporting +12m Promenade & East Overlook
	for pier_spec in [
		[-25.0, 44.6, true], [-10.0, 44.6, false], [-2.0, 44.6, false], [6.0, 44.6, false],
		[13.5, 44.6, false], [27.5, 44.8, false], [32.5, 44.8, false],
	]:
		var pa := pier_spec as Array
		var sx := float(pa[0])
		var sz := float(pa[1])
		var to_bed := bool(pa[2])
		var pier_cy := 4.25 if to_bed else 5.50
		var pier_h := 14.10 if to_bed else 11.60
		_mats.add_textured_box(g, "PromenadePier_%.0f" % sx, Vector3(sx, pier_cy, sz), Vector3(0.88, pier_h, 1.10), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
		if not to_bed:
			_mats.add_textured_box(g, "PromenadePierBase_%.0f" % sx, Vector3(sx, 0.40, sz), Vector3(1.10, 0.90, 1.30), "water_stone_moss", 3.0, Color.WHITE, true, LAYER_SOLID)

	var mid_road := _mats.add_textured_box(g, "Tier1MidTownCobble", Vector3(0.0, 12.014, 39.8), Vector3(64.0, 0.028, 5.0), "cobble_street", 4.0, Color(0.97, 0.95, 0.92), false, LAYER_WALKABLE)
	_mats.set_node_cast_shadow(mid_road, false)
	var gate_road := _mats.add_textured_box(g, "Tier1GateCobble", Vector3(-29.0, 12.014, 33.45), Vector3(10.0, 0.028, 7.7), "cobble_street", 4.0, Color(0.97, 0.95, 0.92), false, LAYER_WALKABLE)
	_mats.set_node_cast_shadow(gate_road, false)
	var house_pave := _mats.add_textured_box(g, "Tier1HouseFlagstone", Vector3(5.0, 12.014, 32.3), Vector3(58.0, 0.028, 7.8), "plaza_flagstone", 4.0, Color(1.03, 1.01, 0.97), false, LAYER_WALKABLE)
	_mats.set_node_cast_shadow(house_pave, false)

	_add_balustrade(g, "Tier1PromRail_S_West", Vector3(-33.8, 12.0, 45.85), Vector3(-20.4, 12.0, 45.85), 1.05)
	_add_balustrade(g, "Tier1PromRail_S_East", Vector3(-15.6, 12.0, 45.85), Vector3(16.15, 12.0, 45.85), 1.05)
	_add_balustrade(g, "Tier1ElevApronRail_W", Vector3(16.15, 12.0, 45.85), Vector3(16.15, 12.0, 47.80), 1.05)
	_add_balustrade(g, "Tier1ElevApronRail_S", Vector3(16.15, 12.0, 47.80), Vector3(19.90, 12.0, 47.80), 1.05)
	_add_balustrade(g, "Tier1PromRail_W", Vector3(-33.8, 12.0, 38.80), Vector3(-33.8, 12.0, 45.85), 1.05)
	_add_balustrade(g, "Tier1EastOverlook_S", Vector3(24.1, 12.0, 45.65), Vector3(34.3, 12.0, 45.65), 1.05)
	# Leave Z in [39.0, 45.0] OPEN on X=34.3 for the East Waterfall Viewing Bridge!
	_add_balustrade(g, "Tier1EastOverlook_E_N", Vector3(34.3, 12.0, 36.20), Vector3(34.3, 12.0, 38.90), 1.05)

	_mats.add_arch_opening(g, "WestStairGatewayArch", Vector3(-18.0, 12.0, 45.85), 4.6, 3.6, 0.65, 0.0, "stone_foundation", "timber_beam_dark", 3.5, true)
	R27Props3D.add_3d_windbell_arch_garland(g, _mats, "WestStairArchGarland3D", Vector3(-18.0, 14.45, 46.15), 3.9, 1.15, 0.0)
	_add_lantern(g, "WestStairLampL", Vector3(-20.6, 12.0, 45.55), 1.35, 9.5, 0.3)
	_add_lantern(g, "WestStairLampR", Vector3(-15.4, 12.0, 45.55), 1.35, 9.5, 1.1)

	for lx in [-28.0, -9.0, 4.5, 14.5]:
		_add_lantern(g, "Tier1PromLamp_%.1f" % lx, Vector3(lx, 12.0, 45.55), 1.35, 9.5, lx * 0.25)
	_add_lantern(g, "Tier1PromLamp_33.8", Vector3(33.8, 12.0, 45.35), 1.35, 9.5, 2.4)

	# Alpine Pine Conifers framing Tier 1 Mid-Town nooks (kept strictly clear of (-40, 12, 22) landing pad!)
	_add_pine_tree(g, "CliffPine_MidTownNW", Vector3(-31.8, 12.0, 20.6), 0.96, 24.0, false, Color(0.42, 0.66, 0.38))
	_add_pine_tree(g, "CliffPine_CentralW",  Vector3( -4.8, 12.0, 22.8), 0.94,-18.0, false, Color(0.46, 0.70, 0.40))
	_add_pine_tree(g, "CliffPine_CentralE",  Vector3(  4.8, 12.0, 22.8), 0.92, 42.0, true,  Color(0.44, 0.68, 0.40))
	_add_pine_tree(g, "CliffPine_EastNook",  Vector3( 32.5, 12.0, 21.8), 1.00,-30.0, false, Color(0.42, 0.65, 0.38))
	_add_pine_tree(g, "CliffPine_EastCorner",Vector3( 33.2, 12.0, 32.8), 0.88, 15.0, true,  Color(0.48, 0.72, 0.42))

	_add_cliff_vine(g, "CliffBrowVine_0", Vector3(-11.0, 11.10, 44.6), Vector3(1.15, 1.05, 1.0), 0.0)
	_add_cliff_vine(g, "CliffBrowVine_1", Vector3(  2.5, 11.10, 44.6), Vector3(1.05, 0.95, 1.0), 8.0)
	_add_cliff_vine(g, "CliffBrowVine_2", Vector3(-14.5, 23.30, 21.2), Vector3(1.10, 1.15, 1.0),-6.0)
	_add_cliff_vine(g, "CliffBrowVine_3", Vector3( 26.8, 23.30, 21.2), Vector3(1.08, 1.05, 1.0), 5.0)


func _build_west_upper_stair_landing_pad() -> void:
	var g := _make_group("Tier1_WestUpperStairLandingPad")
	var cliff_under_mat := _mats.get_triplanar_cliff_mat(0.94, Color(0.84, 0.80, 0.76), Color(0.42, 0.56, 0.34), 1.6)

	# Seamless +12m Stone Terrace (X in [-46.0, -34.0], Z in [18.0, 28.8]) + junction strip [-34.0, -32.0] x [18.0, 20.0]
	# Flush with ViaductRoadDeck (Z in [28.8, 35.2]) and West Gatehouse Courtyard!
	# Receives r28-mid-expand's West Cliffside Grand Stair at (-40.0, 12.0, 22.0) with ZERO gap!
	_mats.add_textured_box(g, "WestLandingMainDeck", Vector3(-40.0, 11.50, 23.4), Vector3(12.0, 1.00, 10.8), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_mats.add_textured_box(g, "WestLandingEastTab",  Vector3(-33.0, 11.50, 19.0), Vector3( 2.0, 1.00,  2.0), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	var pad_cob := _mats.add_textured_box(g, "WestLandingCobble", Vector3(-40.0, 12.014, 24.5), Vector3(6.4, 0.028, 8.6), "cobble_street", 4.0, Color(0.97, 0.95, 0.92), false, LAYER_WALKABLE)
	_mats.set_node_cast_shadow(pad_cob, false)

	# Grounded Rock Pier & Stratified Cliff Skirt below West Upper Stair Landing Pad (Y <= 11.0m)
	_mats.add_textured_box(g, "WestLandingRockCore", Vector3(-40.0, 4.10, 23.4), Vector3(11.2, 13.8, 10.0), "cliff_rock_strata", 6.0, Color(0.88, 0.85, 0.82), true, LAYER_SOLID)
	_add_strata_cliff(g, "WestLandingStrataW", "cliff_strata_a.glb", Vector3(-45.2, -1.2, 23.4), Vector3(0.56, 1.00, 0.60), -90.0, cliff_under_mat)

	# Guardrails leaving X in [-43.0, -37.0] wide open at Z=18.0 for the incoming West Stair,
	# and leaving Z in [28.8, 35.2] open along the bridge/gatehouse!
	_add_balustrade(g, "WestLandingBal_W",  Vector3(-45.8, 12.0, 18.2), Vector3(-45.8, 12.0, 29.0), 1.05)
	_add_balustrade(g, "WestLandingBal_NW", Vector3(-45.8, 12.0, 18.2), Vector3(-43.0, 12.0, 18.2), 1.05)
	_add_balustrade(g, "WestLandingBal_NE", Vector3(-37.0, 12.0, 18.2), Vector3(-32.2, 12.0, 18.2), 1.05)
	_add_lantern(g, "WestLandingLampW", Vector3(-43.2, 12.0, 19.6), 1.35, 9.0, 0.4)
	_add_lantern(g, "WestLandingLampE", Vector3(-36.8, 12.0, 19.6), 1.35, 9.0, 1.2)


func _add_balustrade(parent: Node3D, b_name: String, p0: Vector3, p1: Vector3, height: float = 1.05) -> void:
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


func _build_7arch_viaduct_and_gatehouse() -> void:
	var g := _make_group("Tier1_7ArchViaductAndGatehouse")
	var x0 := -92.0
	var x1 := -34.0
	var zc := 32.0
	var w := 6.4
	var n_arches := 7
	var total_span := x1 - x0
	var bay_span := total_span / float(n_arches)

	_mats.add_textured_box(g, "ViaductRoadDeck", Vector3((x0 + x1) * 0.5, 11.65, zc), Vector3(total_span, 0.70, w), "cobble_street", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	var curb_n := _mats.add_textured_box(g, "ViaductCurbN", Vector3((x0 + x1) * 0.5, 12.03, zc - w * 0.43), Vector3(total_span, 0.06, 0.58), "curb_stone", 3.5, Color.WHITE, false, LAYER_WALKABLE)
	_mats.set_node_cast_shadow(curb_n, false)
	var curb_s := _mats.add_textured_box(g, "ViaductCurbS", Vector3((x0 + x1) * 0.5, 12.03, zc + w * 0.43), Vector3(total_span, 0.06, 0.58), "curb_stone", 3.5, Color.WHITE, false, LAYER_WALKABLE)
	_mats.set_node_cast_shadow(curb_s, false)

	# North parapet stops cleanly at X=-46.0 so West Upper Stair Landing Pad (X in [-46, -32]) joins flush at Z=29..32!
	# West end barrier REMOVED so 7-Arch Bridge enters West Bridgehead Travellers' Plaza smoothly!
	_add_balustrade(g, "ViaductParapetN", Vector3(-90.0, 12.0, zc - w * 0.46), Vector3(-46.0, 12.0, zc - w * 0.46), 1.05)
	_add_balustrade(g, "ViaductParapetS", Vector3(-90.0, 12.0, zc + w * 0.46), Vector3(x1 - 0.2, 12.0, zc + w * 0.46), 1.05)

	var pier_w := 1.88
	var arch_clear := bay_span - pier_w
	var arch_r := arch_clear * 0.5
	var spring_y := 8.10
	for pi in range(n_arches + 1):
		var px := x0 + float(pi) * bay_span
		_mats.add_textured_box(g, "ViaductPier_%d" % pi, Vector3(px, 4.20, zc), Vector3(pier_w, 14.20, w + 0.35), "stone_foundation", 4.5, Color.WHITE, true, LAYER_SOLID)
		_mats.add_textured_box(g, "ViaductPierFoot_%d" % pi, Vector3(px, -0.85, zc), Vector3(pier_w + 0.55, 4.10, w + 0.85), "water_stone_moss", 4.0, Color.WHITE, false, LAYER_SOLID)
		if pi > 0 and pi < n_arches:
			_add_lantern(g, "ViaductLampN_%d" % pi, Vector3(px, 12.0, zc - w * 0.44), 1.25, 10.0, float(pi) * 0.6, false)
			_add_lantern(g, "ViaductLampS_%d" % pi, Vector3(px, 12.0, zc + w * 0.44), 1.25, 10.0, float(pi) * 0.6 + 1.0, false)
			if pi % 2 == 1:
				_mats.add_textured_box(g, "ViaductPennantPole_%d" % pi, Vector3(px, 13.72, zc + w * 0.48), Vector3(0.10, 1.44, 0.10), "timber_beam_dark", 1.5, Color.WHITE, false, LAYER_SOLID)
				R27Props3D.add_3d_pennant_banner(g, _mats, "ViaductPennant3D_%d" % pi, Vector3(px, 13.05, zc + w * 0.50), 0.78, 1.35, 0.0, "crimson_gold", true)

		if pi < n_arches:
			var ax := px + bay_span * 0.5
			var n_vous := 10
			for vi in range(n_vous):
				var t := (float(vi) + 0.5) / float(n_vous)
				var ang := lerpf(0.08, PI - 0.08, t)
				var vx := ax - cos(ang) * (arch_r + 0.16)
				var vy := spring_y + sin(ang) * (arch_r + 0.16)
				var vb := _mats.add_textured_box(g, "ArchVous_%d_%d" % [pi, vi], Vector3(vx, vy, zc), Vector3(0.46, 0.88, w + 0.06), "curb_stone", 2.5, Color(0.96, 0.94, 0.90), false, LAYER_SOLID)
				vb.rotation.z = ang - PI * 0.5
			for sgn in [-1.0, 1.0]:
				_mats.add_textured_box(g, "ArchSpandrelLow_%d_%.0f" % [pi, sgn], Vector3(ax + sgn * (arch_r * 0.78), 9.44, zc), Vector3(arch_r * 0.46, 2.08, w - 0.06), "stone_foundation", 4.0, Color.WHITE, false, LAYER_SOLID)
				_mats.add_textured_box(g, "ArchSpandrelTop_%d_%.0f" % [pi, sgn], Vector3(ax + sgn * (arch_r * 0.48), 10.90, zc), Vector3(arch_r * 0.60, 0.82, w - 0.06), "stone_foundation", 4.0, Color.WHITE, false, LAYER_SOLID)

	for vspec in [
		["ViaductVine_0", Vector3(x0 + bay_span * 1.0, 11.45, zc + w * 0.5 + 0.14), Vector3(0.95, 1.05, 1.0),   0.0],
		["ViaductVine_1", Vector3(x0 + bay_span * 2.5, 11.45, zc + w * 0.5 + 0.12), Vector3(1.10, 0.95, 1.0),   0.0],
		["ViaductVine_2", Vector3(x0 + bay_span * 4.0, 11.45, zc + w * 0.5 + 0.14), Vector3(1.00, 1.18, 1.0),   0.0],
		["ViaductVine_3", Vector3(x0 + bay_span * 5.5, 11.45, zc + w * 0.5 + 0.12), Vector3(0.92, 0.90, 1.0),   0.0],
		["ViaductVine_4", Vector3(x0 + bay_span * 3.0, 11.45, zc - w * 0.5 - 0.14), Vector3(1.02, 1.12, 1.0), 180.0],
		["ViaductVine_5", Vector3(x0 + bay_span * 5.0, 11.45, zc - w * 0.5 - 0.14), Vector3(0.96, 1.00, 1.0), 180.0],
	]:
		var vs := vspec as Array
		_add_cliff_vine(g, str(vs[0]), vs[1] as Vector3, vs[2] as Vector3, float(vs[3]))

	_add_river_boulder(g, "GorgeBoulder_Pier2", Vector3(-75.2, -2.55, 36.4), Vector3(1.15, 1.25, 1.10),  28.0, true,  0.25)
	_add_river_boulder(g, "GorgeBoulder_Pier4", Vector3(-59.0, -2.55, 27.4), Vector3(1.10, 1.20, 1.05), -45.0, true,  0.25)
	_add_river_boulder(g, "GorgeBoulder_Pier5", Vector3(-50.5, -2.45, 37.0), Vector3(0.95, 1.05, 0.95),  62.0, false, 0.25)

	# Twin Round-Tower Crenellated West Gatehouse at (-34.0, 12.0, 32.0), 6.80m EXACT clear opening!
	var gp := Vector3(-34.0, 12.0, zc)
	for side_pair in [["N", -1.0], ["S", 1.0]]:
		var sname := str((side_pair as Array)[0])
		var sgn := float((side_pair as Array)[1])
		var tz := sgn * 5.45
		_mats.add_cylinder_pillar(g, "GateButtress_" + sname, gp + Vector3(-0.2, -14.4, tz), 2.15, 14.4, "cliff_rock_strata", 12, 4.5, Color.WHITE, true, LAYER_SOLID)
		_mats.add_cylinder_pillar(g, "GateTower_" + sname, gp + Vector3(0.0, 0.0, tz), 2.05, 8.40, "stone_foundation", 12, 4.0, Color.WHITE, true, LAYER_SOLID)
		_mats.add_cylinder_pillar(g, "GateCorbel_" + sname, gp + Vector3(0.0, 8.15, tz), 2.26, 0.55, "curb_stone", 12, 3.0, Color(0.96, 0.94, 0.90), false, LAYER_SOLID)
		_mats.add_cylinder_pillar(g, "GateUpperDrum_" + sname, gp + Vector3(0.0, 8.40, tz), 1.85, 1.30, "stone_foundation", 12, 3.0, Color(0.94, 0.92, 0.88), false, LAYER_SOLID)
		for mi in range(8):
			var ma := float(mi) * TAU / 8.0
			var mx := cos(ma) * 2.08
			var mz := sin(ma) * 2.08
			_mats.add_rotated_textured_box(g, "GateMerlon_%s_%d" % [sname, mi], gp + Vector3(mx, 9.05, tz + mz), Vector3(0.42, 0.72, 0.58), -rad_to_deg(ma), "curb_stone", 2.0, Color(0.98, 0.96, 0.92), false, LAYER_SOLID)
		R27Props3D.add_3d_conical_turret(g, _mats, "GateTurret_" + sname, gp + Vector3(0.0, 9.55, tz), Vector3(1.02, 1.12, 1.02), 0.0, "roof_slate_blue")
		_add_wall_sconce(g, "GateSconceE_" + sname, gp + Vector3(2.22, 2.65, tz - sgn * 0.95), 1.25, 8.0, sgn * 0.6)
		_add_wall_sconce(g, "GateSconceW_" + sname, gp + Vector3(-2.22, 2.65, tz - sgn * 0.95), 1.25, 8.0, sgn * 1.3)

	_mats.add_arch_opening(g, "WestCliffGateArch", gp, 6.2, 4.6, 1.4, 90.0, "stone_foundation", "timber_beam_dark", 3.5, true)
	_mats.add_textured_box(g, "GateBridgeChamber", gp + Vector3(0.0, 6.2, 0.0), Vector3(3.8, 3.2, 7.6), "plaster_timber_cream", 5.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_sloped_roof(g, "GatehouseRoof", gp + Vector3(0.0, 7.8, 0.0), 4.4, 8.2, 2.1, 0.0, "roof_terracotta", 2.0, Color.WHITE, false, false, "plaster_timber_cream")
	_mats.add_panel_box(g, "GatehouseWinE", gp + Vector3(1.92, 6.1, 0.0), Vector3(0.18, 1.65, 2.2), "window_warm_leaded", 2.2, 1.65, Color(1.06, 1.0, 0.92), 0.28, false, LAYER_SOLID)
	_mats.add_panel_box(g, "GatehouseWinW", gp + Vector3(-1.92, 6.1, 0.0), Vector3(0.18, 1.65, 2.2), "window_warm_leaded", 2.2, 1.65, Color(1.06, 1.0, 0.92), 0.28, false, LAYER_SOLID)
	R27Props3D.add_3d_pennant_banner(g, _mats, "GatehouseBannerN3D", gp + Vector3(2.16, 4.4, -5.45), 0.85, 1.55, -90.0, "crimson_gold", true)
	R27Props3D.add_3d_pennant_banner(g, _mats, "GatehouseBannerS3D", gp + Vector3(2.16, 4.4,  5.45), 0.85, 1.55, -90.0, "crimson_gold", true)
	_add_lantern(g, "GateLantern_E", gp + Vector3(2.55, 0.0, -5.5), 1.45, 9.5, 0.7)
	_add_lantern(g, "GateLantern_ES", gp + Vector3(2.55, 0.0, 4.2), 1.45, 9.5, 1.5)
	# 03 Blemish Fix: wrap the exposed lip beneath the right (South) West Gatehouse tower & promenade seam with a proper stepped stone plinth
	_mats.add_textured_box(g, "GateSouthTowerPlinth",    Vector3(-32.2, 4.15, 39.2), Vector3(7.8, 14.3, 8.2), "stone_foundation", 4.5, Color(0.94, 0.92, 0.88), true, LAYER_SOLID)
	_mats.add_textured_box(g, "GateSouthTowerCornice",   Vector3(-32.2, 11.15, 39.2), Vector3(8.2, 0.56, 8.6), "curb_stone", 3.5, Color(0.96, 0.94, 0.90), true, LAYER_SOLID)
	_mats.add_textured_box(g, "GatePromenadeSpandrel",   Vector3(-29.2, 10.45, 41.25), Vector3(9.8, 1.75, 9.2), "stone_foundation", 4.0, Color(0.92, 0.90, 0.86), false, LAYER_SOLID)
	_record_audit("bld_west_cliff_gatehouse", "building", gp, Vector3(4.3, 14.2, 15.0), 12.0, g)


func _build_west_bridgehead_travellers_plaza() -> void:
	var g := _make_group("Tier1_WestBridgeheadPlaza")
	var cliff_mat := _mats.get_triplanar_cliff_mat(0.60, Color(0.92, 0.90, 0.88), Color(0.66, 0.86, 0.48), 1.6)

	# Seamless +12m Plaza Deck (X in [-112.0, -90.0], Z in [18.0, 48.0]; carved cleanly around ViaductRoadDeck X=-92..-90 Z=28.8..35.2)
	_mats.add_textured_box(g, "WestBridgePlazaDeckMain",  Vector3(-102.0, 11.50, 33.0), Vector3(20.0, 1.00, 30.0), "plaza_flagstone", 4.5, Color.WHITE, true, LAYER_WALKABLE)
	_mats.add_textured_box(g, "WestBridgePlazaDeckTabN",  Vector3( -91.0, 11.50, 23.4), Vector3( 2.0, 1.00, 10.8), "plaza_flagstone", 4.5, Color.WHITE, true, LAYER_WALKABLE)
	_mats.add_textured_box(g, "WestBridgePlazaDeckTabS",  Vector3( -91.0, 11.50, 41.6), Vector3( 2.0, 1.00, 12.8), "plaza_flagstone", 4.5, Color.WHITE, true, LAYER_WALKABLE)
	var plaza_cob := _mats.add_textured_box(g, "WestBridgePlazaCobble", Vector3(-99.0, 12.014, 33.0), Vector3(13.0, 0.028, 10.0), "cobble_street", 4.0, Color(0.97, 0.95, 0.92), false, LAYER_WALKABLE)
	_mats.set_node_cast_shadow(plaza_cob, false)

	# Continuous Rock Backing down to Y=-2.8m + Sculpted cliff_strata (Y_top <= 11.0m!)
	_mats.add_textured_box(g, "WestBridgeheadRockCore", Vector3(-101.2, 4.10, 33.0), Vector3(19.6, 13.8, 28.4), "cliff_rock_strata", 7.0, Color(0.88, 0.85, 0.82), true, LAYER_SOLID)
	_add_strata_cliff(g, "WestBridgeStrata_W", "cliff_strata_a.glb", Vector3(-110.8, -1.2, 33.0), Vector3(1.38, 1.00, 0.66), -90.0, cliff_mat)
	_add_strata_cliff(g, "WestBridgeStrata_S", "cliff_strata_b.glb", Vector3(-101.0, -1.2, 47.0), Vector3(0.98, 1.00, 0.66),   0.0, cliff_mat)
	_add_strata_cliff(g, "WestBridgeStrata_N", "cliff_strata_c.glb", Vector3(-101.0, -1.2, 18.8), Vector3(0.98, 1.00, 0.62), 180.0, cliff_mat)

	# Perimeter Stone Balustrades (leaving X=-90..92 open at Z in [28.8, 35.2] AND X=-111.7 open at Z in [28.4, 35.6] for West Caravan Town!)
	_add_balustrade(g, "WestBridgeBal_WN",  Vector3(-111.7, 12.0, 18.3), Vector3(-111.7, 12.0, 28.5), 1.05)
	_add_balustrade(g, "WestBridgeBal_WS",  Vector3(-111.7, 12.0, 35.5), Vector3(-111.7, 12.0, 47.7), 1.05)
	_add_balustrade(g, "WestBridgeBal_N",   Vector3(-111.7, 12.0, 18.3), Vector3( -90.3, 12.0, 18.3), 1.05)
	_add_balustrade(g, "WestBridgeBal_S",   Vector3(-111.7, 12.0, 47.7), Vector3( -90.3, 12.0, 47.7), 1.05)
	_add_balustrade(g, "WestBridgeBal_EN",  Vector3( -90.3, 12.0, 18.3), Vector3( -90.3, 12.0, 28.9), 1.05)
	_add_balustrade(g, "WestBridgeBal_ES",  Vector3( -90.3, 12.0, 35.1), Vector3( -90.3, 12.0, 47.7), 1.05)

	# Stone Welcome Archway framing West End of 7-Arch Bridge (X=-92.4, Z=32.0, 5.4m clear opening)
	_mats.add_arch_opening(g, "WestBridgeWelcomeArch", Vector3(-92.4, 12.0, 32.0), 5.4, 4.2, 0.90, 90.0, "stone_foundation", "timber_beam_dark", 3.5, true)
	R27Props3D.add_3d_windbell_arch_garland(g, _mats, "WestBridgeWelcomeGarland3D", Vector3(-92.4, 15.05, 32.0), 4.8, 1.15, 90.0)
	_add_hanging_windbell(g, "WestBridgeWelcomeBell", Vector3(-92.4, 16.15, 32.0), 1.4)

	# Travellers' Waystation & Stables at (-103.0, 12.0, 24.0)
	var wp := Vector3(-103.0, 12.0, 24.0)
	_mats.add_textured_box(g, "WaystationPlinth", wp + Vector3(0.0, 0.45, 0.0), Vector3(8.8, 0.90, 6.2), "stone_foundation", 3.5, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "WaystationBody",   wp + Vector3(0.0, 2.40, 0.0), Vector3(8.6, 3.00, 6.0), "plaster_warm_ochre", 4.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_sloped_roof(g, "WaystationRoof",    wp + Vector3(0.0, 3.90, 0.0), 9.4, 6.8, 2.30, 0.0, "roof_terracotta", 2.0, Color.WHITE, true, false, "plaster_timber_cream")
	R27Props3D.add_3d_roof_dormer(g, _mats, "WaystationDormer3D", wp + Vector3(0.0, 4.45, 1.90), 0.0, 1.0, "roof_terracotta", "plaster_warm_ochre")
	_mats.add_panel_box(g, "WaystationDoor", wp + Vector3(-1.4, 1.25, 3.04), Vector3(1.50, 2.45, 0.16), "door_oak_arched", 1.50, 2.45, Color.WHITE, 0.0, false, LAYER_SOLID)
	_mats.add_panel_box(g, "WaystationWinS", wp + Vector3(1.8, 2.10, 3.04),  Vector3(1.90, 1.45, 0.16), "window_warm_leaded", 1.90, 1.45, Color(1.06, 1.0, 0.92), 0.25, false, LAYER_SOLID)
	R27Props3D.add_3d_flower_box(g, _mats, "WaystationFlowers3D", wp + Vector3(1.8, 1.20, 3.24), 1.45, 0.58, 0.0, true)
	# Attached Open Stables Shelter East of Waystation
	var st_p := wp + Vector3(6.6, 0.0, -0.4)
	for sx in [-1.8, 1.8]:
		for sz in [-2.2, 2.2]:
			_mats.add_cylinder_pillar(g, "StablesPost_%.1f_%.1f" % [sx, sz], st_p + Vector3(sx, 0.0, sz), 0.14, 2.75, "timber_beam_dark", 8, 2.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_sloped_roof(g, "StablesRoof", st_p + Vector3(0.0, 2.75, 0.0), 4.4, 5.2, 1.25, 0.0, "roof_slate_blue", 1.8, Color.WHITE, true, false, "timber_beam_dark")
	_mats.add_textured_box(g, "StablesWaterTrough", st_p + Vector3(0.0, 0.34, 1.6), Vector3(1.8, 0.68, 0.65), "wood_oak_furniture", 1.8, Color.WHITE, true, LAYER_SOLID)
	R27Props3D.add_3d_wheat_sheaf(g, _mats, "StablesHaySheaf3D", st_p + Vector3(-0.8, 0.0, -1.0), 1.05, 25.0)
	_record_audit("bld_west_waystation", "building", wp, Vector3(8.8, 6.2, 6.2), 12.0, g)

	# Timber Carriage at (-102.0, 12.0, 41.0)
	var cp := Vector3(-102.0, 12.0, 41.0)
	_mats.add_textured_box(g, "CarriageBed",  cp + Vector3(0.0, 0.90, 0.0), Vector3(3.4, 0.40, 1.85), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "CarriageHood", cp + Vector3(0.0, 1.65, 0.0), Vector3(3.0, 1.20, 1.72), "sail_cloth_cream", 2.0, Color(0.96, 0.92, 0.84), true, LAYER_SOLID)
	for wx_s in [-1.15, 1.15]:
		for wz_s in [-0.98, 0.98]:
			var wh := _mats.add_cylinder_pillar(g, "CarriageWheel_%.1f_%.1f" % [wx_s, wz_s], cp + Vector3(wx_s, 0.48, wz_s), 0.48, 0.18, "timber_beam_dark", 10, 1.5, Color.WHITE, false, LAYER_SOLID)
			wh.rotation_degrees.x = 90.0
	_record_audit("prop_west_carriage", "prop", cp, Vector3(3.4, 2.2, 2.0), 12.0, g)

	# Signpost + Benches + Lanterns + Alpine Pines
	var sp_p := Vector3(-95.0, 12.0, 36.2)
	_mats.add_cylinder_pillar(g, "WaystationSignPost", sp_p, 0.10, 2.40, "timber_beam_dark", 8, 1.5, Color.WHITE, true, LAYER_SOLID)
	_mats.add_rotated_textured_box(g, "WaystationSignArmE", sp_p + Vector3(0.35, 2.05, 0.0), Vector3(0.95, 0.24, 0.08), 10.0, "wood_oak_furniture", 1.2, Color.WHITE, false, LAYER_SOLID)
	_mats.add_rotated_textured_box(g, "WaystationSignArmN", sp_p + Vector3(-0.25, 1.72, 0.0), Vector3(0.88, 0.24, 0.08), -18.0, "wood_oak_furniture", 1.2, Color.WHITE, false, LAYER_SOLID)
	_record_audit("prop_west_signpost", "prop", sp_p, Vector3(0.6, 2.4, 0.6), 12.0, g)

	_add_bench(g, "WestBridgeBenchN", Vector3(-97.5, 12.0, 28.0), 0.0)
	_add_bench(g, "WestBridgeBenchS", Vector3(-106.5, 12.0, 36.5), 90.0)
	for lpos in [Vector3(-92.8, 12.0, 27.6), Vector3(-92.8, 12.0, 36.4), Vector3(-106.5, 12.0, 29.5), Vector3(-103.5, 12.0, 44.5)]:
		_add_lantern(g, "WestBridgeLamp_%.0f_%.0f" % [lpos.x, lpos.z], lpos, 1.35, 9.5, lpos.z * 0.2)

	_add_pine_tree(g, "WestBridgePine_NW", Vector3(-110.2, 12.0, 24.5), 1.06,  20.0, false, Color(0.42, 0.66, 0.38))
	_add_pine_tree(g, "WestBridgePine_SW", Vector3(-109.5, 12.0, 45.0), 1.02, -35.0, true,  Color(0.46, 0.70, 0.40))
	_add_pine_tree(g, "WestBridgePine_SE", Vector3( -94.0, 12.0, 44.8), 0.98,  48.0, false, Color(0.44, 0.68, 0.40))


func _build_west_caravan_frontier_town() -> void:
	var g := _make_group("Tier1_WestCaravanFrontierTown")
	var cliff_mat := _mats.get_triplanar_cliff_mat(0.60, Color(0.92, 0.90, 0.88), Color(0.66, 0.86, 0.48), 1.6)

	# 1. West Caravan Frontier Town Deck (X in [-158.0, -112.0], Z in [18.0, 46.0], Y=12.0)
	_mats.add_textured_box(g, "WestCaravanTownDeck", Vector3(-135.0, 11.50, 32.0), Vector3(46.0, 1.00, 28.0), "plaza_flagstone", 4.5, Color.WHITE, true, LAYER_WALKABLE)
	var main_cob := _mats.add_textured_box(g, "WestCaravanCobbleEW", Vector3(-134.0, 12.014, 32.0), Vector3(44.0, 0.028, 6.8), "cobble_street", 4.0, Color(0.97, 0.95, 0.92), false, LAYER_WALKABLE)
	_mats.set_node_cast_shadow(main_cob, false)
	var ramp_cob := _mats.add_textured_box(g, "WestCaravanCobbleRampS", Vector3(-124.0, 12.014, 40.7), Vector3(6.4, 0.028, 10.6), "cobble_street", 4.0, Color(0.97, 0.95, 0.92), false, LAYER_WALKABLE)
	_mats.set_node_cast_shadow(ramp_cob, false)

	# Grounded Rock Backing Core + Stone Piers + Stratified Cliff Skirts down to Y=-2.8m
	_mats.add_textured_box(g, "WestCaravanRockCore", Vector3(-135.0, 4.10, 32.0), Vector3(44.4, 13.8, 26.4), "cliff_rock_strata", 7.0, Color(0.88, 0.85, 0.82), true, LAYER_SOLID)
	for px: float in [-154.0, -142.0, -130.0, -118.0]:
		_mats.add_textured_box(g, "WestCaravanPierS_%.0f" % px, Vector3(px, 4.50, 45.4), Vector3(1.10, 13.6, 1.10), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_add_strata_cliff(g, "WestCaravanStrata_SW", "cliff_strata_a.glb", Vector3(-145.0, -1.2, 45.2), Vector3(1.05, 0.98, 0.64),  0.0, cliff_mat)
	_add_strata_cliff(g, "WestCaravanStrata_SE", "cliff_strata_b.glb", Vector3(-117.0, -1.2, 45.2), Vector3(0.55, 0.98, 0.64),  0.0, cliff_mat)
	_add_strata_cliff(g, "WestCaravanStrata_W",  "cliff_strata_c.glb", Vector3(-156.8, -1.2, 32.0), Vector3(1.30, 0.98, 0.66), -90.0, cliff_mat)

	# Perimeter Balustrades (leaving X=-112 open at Z in [28.4, 35.6], and Z=46.0 open at X in [-126.8, -121.2] for West Valley Stair!)
	_add_balustrade(g, "WestCaravanBal_N",  Vector3(-157.7, 12.0, 18.3), Vector3(-112.2, 12.0, 18.3), 1.05)
	_add_balustrade(g, "WestCaravanBal_WN", Vector3(-157.7, 12.0, 18.3), Vector3(-157.7, 12.0, 29.0), 1.05)
	_add_balustrade(g, "WestCaravanBal_WS", Vector3(-157.7, 12.0, 35.0), Vector3(-157.7, 12.0, 45.7), 1.05)
	_add_balustrade(g, "WestCaravanBal_SW", Vector3(-157.7, 12.0, 45.7), Vector3(-126.8, 12.0, 45.7), 1.05)
	_add_balustrade(g, "WestCaravanBal_SE", Vector3(-121.2, 12.0, 45.7), Vector3(-112.2, 12.0, 45.7), 1.05)

	# 2. Western Kingdom Stone Gatehouse at (-150.0, 12.0, 32.0) framing West Frontier Road (5.8m clear opening!)
	var fgp := Vector3(-150.0, 12.0, 32.0)
	_mats.add_arch_opening(g, "WesternKingdomArch", fgp, 5.8, 4.6, 1.30, 90.0, "stone_foundation", "timber_beam_dark", 3.5, true)
	for side_pair in [["N", -1.0], ["S", 1.0]]:
		var sname := str((side_pair as Array)[0])
		var sgn := float((side_pair as Array)[1])
		var tz := sgn * 5.05
		_mats.add_cylinder_pillar(g, "FrontierTower_" + sname, fgp + Vector3(0.0, 0.0, tz), 2.15, 8.80, "stone_foundation", 10, 4.0, Color.WHITE, true, LAYER_SOLID)
		_mats.add_cylinder_pillar(g, "FrontierCorbel_" + sname, fgp + Vector3(0.0, 8.60, tz), 2.38, 0.55, "curb_stone", 10, 3.0, Color.WHITE, false, LAYER_SOLID)
		R27Props3D.add_3d_conical_turret(g, _mats, "FrontierTurret_" + sname, fgp + Vector3(0.0, 9.15, tz), Vector3(1.06, 1.15, 1.06), 0.0, "roof_slate_blue")
		R27Props3D.add_3d_pennant_banner(g, _mats, "FrontierBanner_" + sname, fgp + Vector3(2.25, 5.4, tz), 0.90, 1.65, -90.0, "crimson_gold", true)
	_mats.add_textured_box(g, "FrontierGateBridge", fgp + Vector3(0.0, 6.6, 0.0), Vector3(3.4, 2.8, 6.8), "plaster_timber_cream", 5.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_sloped_roof(g, "FrontierGateRoof", fgp + Vector3(0.0, 8.0, 0.0), 4.0, 7.6, 2.0, 0.0, "roof_terracotta", 2.0, Color.WHITE, false, false, "plaster_timber_cream")
	_mats.add_panel_box(g, "FrontierGateWinE", fgp + Vector3(1.74, 6.5, 0.0), Vector3(0.18, 1.50, 2.1), "window_warm_leaded", 2.1, 1.50, Color(1.08, 1.0, 0.90), 0.30, false, LAYER_SOLID)
	R27Props3D.add_3d_windbell_arch_garland(g, _mats, "FrontierGateGarland3D", fgp + Vector3(0.0, 4.10, 0.0), 5.2, 1.15, 90.0)
	_record_audit("bld_western_kingdom_gatehouse", "landmark", fgp, Vector3(4.2, 14.5, 14.4), 12.0, g)

	# 3. Caravan Supply Outpost (-128.0, 12.0, 24.5) & Frontier Merchant Tent (-140.0, 12.0, 25.0) — strictly Z >= 22.0 clear of Tier 2 buttresses!
	var sp_p := Vector3(-128.0, 12.0, 24.5)
	_mats.add_textured_box(g, "SupplyOutpostPlinth", sp_p + Vector3(0.0, 0.45, 0.0), Vector3(8.4, 0.90, 5.2), "stone_foundation", 3.5, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "SupplyOutpostBody",   sp_p + Vector3(0.0, 2.35, 0.0), Vector3(8.2, 2.90, 5.0), "plaster_sage_trim", 4.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_sloped_roof(g, "SupplyOutpostRoof",    sp_p + Vector3(0.0, 3.80, 0.0), 9.0, 5.8, 2.15, 0.0, "roof_slate_blue", 2.0, Color.WHITE, true, false, "plaster_timber_cream")
	R27Props3D.add_3d_roof_dormer(g, _mats, "SupplyOutpostDormer3D", sp_p + Vector3(0.0, 4.35, 1.55), 0.0, 1.0, "roof_slate_blue", "plaster_sage_trim")
	_mats.add_panel_box(g, "SupplyOutpostDoor", sp_p + Vector3(-1.4, 1.25, 2.54), Vector3(1.50, 2.40, 0.16), "door_oak_arched", 1.50, 2.40, Color.WHITE, 0.0, false, LAYER_SOLID)
	_mats.add_panel_box(g, "SupplyOutpostWin",  sp_p + Vector3( 1.8, 2.05, 2.54), Vector3(1.90, 1.40, 0.16), "window_warm_leaded", 1.90, 1.40, Color(1.06, 1.0, 0.92), 0.25, false, LAYER_SOLID)
	_record_audit("bld_west_supply_outpost", "building", sp_p, Vector3(8.4, 6.0, 5.2), 12.0, g)

	# Frontier Merchant Pavilion Tent at (-140.0, 12.0, 25.2)
	var tp_p := Vector3(-140.0, 12.0, 25.2)
	for sx: float in [-2.6, 2.6]:
		for sz: float in [-1.8, 1.8]:
			_mats.add_cylinder_pillar(g, "CaravanTentPost_%.1f_%.1f" % [sx, sz], tp_p + Vector3(sx, 0.0, sz), 0.12, 2.85, "timber_beam_dark", 6, 1.5, Color.WHITE, true, LAYER_SOLID)
	_mats.add_sloped_roof(g, "CaravanTentCanopy", tp_p + Vector3(0.0, 2.80, 0.0), 6.2, 4.6, 1.65, 0.0, "awning_teal_gold", 2.0, Color.WHITE, false, false, "sail_cloth_cream")
	_mats.add_textured_box(g, "CaravanTentCrates", tp_p + Vector3(0.0, 0.45, 0.0), Vector3(3.2, 0.90, 1.2), "market_fruit_crates", 2.0, Color.WHITE, true, LAYER_SOLID)
	_record_audit("prop_caravan_supply_tent", "stall", tp_p, Vector3(6.0, 4.2, 4.4), 12.0, g)

	# 2 Parked Covered Caravan Wagons (strictly clear of X in [-127, -121] West Valley Stair approach!)
	for wg_spec in [
		{"name": "CaravanWagon_W", "pos": Vector3(-138.0, 12.0, 40.5), "yaw": 10.0},
		{"name": "CaravanWagon_E", "pos": Vector3(-116.8, 12.0, 40.5), "yaw": -8.0},
	]:
		var wp := wg_spec["pos"] as Vector3
		var wn := str(wg_spec["name"])
		var wgn := Node3D.new()
		wgn.name = wn
		wgn.position = wp
		wgn.rotation_degrees.y = float(wg_spec["yaw"])
		g.add_child(wgn)
		_mats.add_textured_box(wgn, "Bed",  Vector3(0.0, 0.90, 0.0), Vector3(3.4, 0.40, 1.85), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
		_mats.add_textured_box(wgn, "Hood", Vector3(0.0, 1.65, 0.0), Vector3(3.0, 1.20, 1.72), "sail_cloth_cream", 2.0, Color(0.96, 0.92, 0.84), true, LAYER_SOLID)
		for wx_s: float in [-1.15, 1.15]:
			for wz_s: float in [-0.98, 0.98]:
				var wh := _mats.add_cylinder_pillar(wgn, "Wheel_%.1f_%.1f" % [wx_s, wz_s], Vector3(wx_s, 0.48, wz_s), 0.48, 0.18, "timber_beam_dark", 8, 1.5, Color.WHITE, false, LAYER_SOLID)
				wh.rotation_degrees.x = 90.0
		_record_audit("prop_" + wn.to_lower(), "prop", wp, Vector3(3.6, 2.2, 2.0), 12.0, wgn)

	_add_pine_tree(g, "WestCaravanPine_SW", Vector3(-153.5, 12.0, 43.0), 1.05, 16.0, false, Color(0.42, 0.66, 0.38))
	_add_pine_tree(g, "WestCaravanPine_N",  Vector3(-118.5, 12.0, 23.5), 1.00, -28.0, true, Color(0.46, 0.70, 0.40))
	for lpos in [Vector3(-145.5, 12.0, 28.0), Vector3(-145.5, 12.0, 36.0), Vector3(-127.8, 12.0, 36.5), Vector3(-120.2, 12.0, 44.5), Vector3(-127.8, 12.0, 44.5)]:
		_add_lantern(g, "WestCaravanLamp_%.0f_%.0f" % [lpos.x, lpos.z], lpos, 1.35, 9.5, lpos.x * 0.15)

	# 4. 5.2m-Wide West Valley Stairway (-124, 12, 46) -> (-124, 6, 54) -> (-124, 0, 62) down to Tier 0 West Windmill Valley!
	var w_top := Vector3(-124.0, 12.0, 46.0)
	var w_mid_in := Vector3(-124.0, 6.015, 53.1)
	var w_mid := Vector3(-124.0, 6.0, 54.0)
	var w_mid_out := Vector3(-124.0, 6.0, 54.9)
	var w_bot := Vector3(-124.0, 0.015, 62.0)

	_mats.add_stair_flight(g, "WestValleyStairFlight1", w_top, w_mid_in, 5.2, 16, "plaza_flagstone", "stone_foundation", 4.0, true)
	_mats.add_textured_box(g, "WestValleyMidLanding", Vector3(-124.0, 1.38, 54.0), Vector3(5.8, 8.76, 2.0), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	var w_pave := _mats.add_textured_box(g, "WestValleyMidPave", Vector3(-124.0, 5.88, 54.0), Vector3(5.8, 0.24, 2.0), "plaza_flagstone", 3.5, Color(1.04, 1.02, 0.98), true, LAYER_WALKABLE)
	_mats.set_node_cast_shadow(w_pave, false)
	_mats.add_stair_flight(g, "WestValleyStairFlight2", w_mid_out, w_bot, 5.2, 16, "plaza_flagstone", "stone_foundation", 4.0, true)

	_add_stair_side_cheek(g, "WestValleyF1_RailW", w_top, w_mid_in, Vector3(-2.82, 0.0, 0.0))
	_add_stair_side_cheek(g, "WestValleyF1_RailE", w_top, w_mid_in, Vector3( 2.82, 0.0, 0.0))
	_add_balustrade(g, "WestValleyMidRail_W", Vector3(-126.82, 6.0, 53.0), Vector3(-126.82, 6.0, 55.0), 1.05)
	_add_balustrade(g, "WestValleyMidRail_E", Vector3(-121.18, 6.0, 53.0), Vector3(-121.18, 6.0, 55.0), 1.05)
	_add_stair_side_cheek(g, "WestValleyF2_RailW", w_mid_out, w_bot, Vector3(-2.82, 0.0, 0.0))
	_add_stair_side_cheek(g, "WestValleyF2_RailE", w_mid_out, w_bot, Vector3( 2.82, 0.0, 0.0))
	_mats.add_arch_opening(g, "WestValleyStairHeadArch", w_top + Vector3(0.0, 0.0, -0.35), 5.2, 3.8, 0.75, 0.0, "stone_foundation", "timber_beam_dark", 3.5, true)
	_add_lantern(g, "WestValleyStairMidLamp", w_mid + Vector3(-2.6, 0.0, 0.0), 1.35, 9.0, 0.8)


func _build_6_hanging_cliff_houses() -> void:
	var g := _make_group("Tier1_6HangingCliffHouses")

	var house_specs := [
		{"name": "CliffHouse_W1", "pos": Vector3(-26.5, 12.0, 24.4), "sz": Vector3(6.8, 5.4, 5.8), "wall": "plaster_warm_ochre",  "roof": "roof_terracotta", "dormer": true,  "chimney": true},
		{"name": "CliffHouse_W2", "pos": Vector3(-18.0, 12.0, 24.4), "sz": Vector3(7.0, 5.8, 5.8), "wall": "plaster_sage_trim",   "roof": "roof_slate_blue", "dormer": true,  "chimney": false},
		{"name": "CliffHouse_W3", "pos": Vector3( -9.5, 12.0, 24.4), "sz": Vector3(6.6, 5.2, 5.6), "wall": "plaster_timber_cream","roof": "roof_terracotta", "dormer": false, "chimney": true},
		{"name": "CliffHouse_E1", "pos": Vector3(  9.2, 12.0, 24.4), "sz": Vector3(6.4, 5.2, 5.6), "wall": "plaster_timber_cream","roof": "roof_slate_blue", "dormer": false, "chimney": true},
		{"name": "CliffHouse_E2", "pos": Vector3( 24.5, 12.0, 24.4), "sz": Vector3(6.8, 5.6, 5.8), "wall": "plaster_warm_ochre",  "roof": "roof_terracotta", "dormer": true,  "chimney": false},
		{"name": "CliffHouse_E3", "pos": Vector3( 31.8, 12.0, 26.8), "sz": Vector3(5.8, 5.0, 5.6), "wall": "plaster_sage_trim",   "roof": "roof_slate_blue", "dormer": false, "chimney": true},
	]

	for hi in range(house_specs.size()):
		var hs := house_specs[hi] as Dictionary
		var hname := str(hs["name"])
		var hp := hs["pos"] as Vector3
		var hsz := hs["sz"] as Vector3
		var wall_tex := str(hs["wall"])
		var roof_tex := str(hs["roof"])

		_mats.add_textured_box(g, hname + "_Base", hp + Vector3(0.0, 1.35, 0.0), Vector3(hsz.x * 0.94, 2.70, hsz.z * 0.92), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
		_mats.add_textured_box(g, hname + "_Upper", hp + Vector3(0.0, 4.05, 0.22), Vector3(hsz.x, 2.70, hsz.z), wall_tex, (5.0 if wall_tex == "plaster_timber_cream" else 4.0), Color.WHITE, true, LAYER_SOLID)
		_mats.add_sloped_roof(g, hname + "_Roof", hp + Vector3(0.0, 5.40, 0.22), hsz.x + 0.8, hsz.z + 0.8, 2.0, 0.0, roof_tex, 2.0, Color.WHITE, true, false, wall_tex)

		if bool(hs["dormer"]):
			R27Props3D.add_3d_roof_dormer(g, _mats, hname + "_Dormer3D", hp + Vector3(0.3, 5.95, hsz.z * 0.28), 0.0, 0.95, roof_tex, wall_tex)
		if bool(hs["chimney"]):
			var ch_x := -hsz.x * 0.28 if (hi % 2 == 0) else hsz.x * 0.28
			_mats.add_textured_box(g, hname + "_Chimney", hp + Vector3(ch_x, 6.85, -hsz.z * 0.14), Vector3(0.75, 2.6, 0.75), "hearth_brick_stone", 2.5, Color.WHITE, false, LAYER_SOLID)
			_mats.add_textured_box(g, hname + "_ChimneyCap", hp + Vector3(ch_x, 8.20, -hsz.z * 0.14), Vector3(0.94, 0.18, 0.94), "curb_stone", 2.0, Color.WHITE, false, LAYER_SOLID)

		for sgn_x in [-1.0, 1.0]:
			var stilt := _mats.add_rotated_textured_box(
				g, "%s_Stilt_%.0f" % [hname, sgn_x],
				hp + Vector3(sgn_x * hsz.x * 0.36, 1.85, hsz.z * 0.45),
				Vector3(0.24, 2.6, 0.24), 0.0, "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID
			)
			stilt.rotation_degrees.x = 32.0

		_mats.add_panel_box(g, hname + "_Door", hp + Vector3(-hsz.x * 0.22, 1.15, hsz.z * 0.47), Vector3(1.35, 2.30, 0.16), "door_oak_arched", 1.35, 2.30, Color.WHITE, 0.0, false, LAYER_SOLID)
		_mats.add_panel_box(g, hname + "_Win1F", hp + Vector3(hsz.x * 0.20, 1.45, hsz.z * 0.47), Vector3(1.55, 1.35, 0.16), "window_warm_leaded", 1.55, 1.35, Color(1.06, 1.0, 0.92), 0.25, false, LAYER_SOLID)
		_mats.add_panel_box(g, hname + "_Bay2F", hp + Vector3(0.0, 4.00, hsz.z * 0.56), Vector3(2.2, 1.65, 0.45), "window_warm_leaded", 2.2, 1.65, Color(1.06, 1.0, 0.92), 0.28, false, LAYER_SOLID)
		R27Props3D.add_3d_flower_box(g, _mats, hname + "_Flowers3D", hp + Vector3(0.0, 3.05, hsz.z * 0.56 + 0.14), 1.45, 0.62, 0.0, true)
		_record_audit("bld_" + hname.to_lower(), "building", hp, hsz, 12.0, g)

	var tp := Vector3(-18.0, 12.0, 29.2)
	_mats.add_textured_box(g, "CliffTeaCounter", tp + Vector3(0.0, 0.45, 0.0), Vector3(3.4, 0.90, 0.95), "wood_oak_furniture", 2.2, Color.WHITE, true, LAYER_SOLID)
	R27Props3D.add_3d_food_feast(g, _mats, "CliffTeaFood3D", tp + Vector3(-0.6, 0.90, 0.0), 0.95, 0.0)
	R27Props3D.add_3d_beer_mugs(g, _mats, "CliffTeaMugs3D", tp + Vector3(0.7, 0.90, 0.0), 0.95, 0.0)
	R27Props3D.add_3d_hanging_herbs(g, _mats, "CliffTeaHerbs3D", tp + Vector3(0.0, 2.35, 0.55), 1.2, 0.85, 0.0)
	var tea_awn := _mats.add_rotated_textured_box(g, "CliffTeaAwning", tp + Vector3(0.0, 3.05, 0.6), Vector3(4.2, 0.08, 1.7), 0.0, "awning_teal_gold", 2.0, Color.WHITE, false, LAYER_SOLID, true)
	tea_awn.rotation_degrees.x = 22.0
	_record_audit("stall_cliff_tea", "stall", tp, Vector3(3.6, 3.0, 1.8), 12.0, g)

	R27Props3D.add_3d_clothesline(g, _mats, "CliffClothesline_W", Vector3(-24.2, 17.9, 25.8), Vector3(-15.8, 17.9, 26.8), 0.42, 2702, true)
	R27Props3D.add_3d_clothesline(g, _mats, "CliffClothesline_E", Vector3(22.4, 17.9, 25.8), Vector3(30.4, 17.9, 27.6), 0.42, 2703, true)

	for rz in [29.6, 34.4]:
		_mats.add_textured_box(g, "CliffPennantRopeW_%.1f" % rz, Vector3(-18.0, 16.4, rz), Vector3(22.0, 0.05, 0.05), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)
		for bi in range(6):
			var bx := -26.5 + float(bi) * 3.4
			var bstyle := "teal_festival" if (bi % 2 == 1) else "crimson_gold"
			R27Props3D.add_3d_pennant_banner(g, _mats, "CliffPennant3D_%.1f_%d" % [rz, bi], Vector3(bx, 15.10, rz), 0.72, 1.35, 0.0, bstyle, true)
			if bi % 2 == 0:
				_add_hanging_windbell(g, "CliffBell_%.1f_%d" % [rz, bi], Vector3(bx + 1.5, 16.35, rz), float(bi) * 0.9 + rz)


func _build_cascading_waterfall() -> void:
	var g := _make_group("Tier1_MultiTierWaterfall")

	_mats.add_textured_box(g, "WaterfallUpperChuteL", Vector3(32.8, 22.8, 45.0), Vector3(1.6, 3.4, 5.2), "water_stone_moss", 3.5, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "WaterfallUpperChuteR", Vector3(40.2, 22.8, 45.0), Vector3(2.4, 3.4, 5.2), "water_stone_moss", 3.5, Color.WHITE, true, LAYER_SOLID)

	_add_river_boulder(g, "WaterfallBoulder_UpL",  Vector3(32.8, 23.0, 46.8), Vector3(0.72, 0.80, 0.78),  18.0, false, 23.6)
	_add_river_boulder(g, "WaterfallBoulder_UpR",  Vector3(39.8, 23.0, 46.8), Vector3(0.80, 0.88, 0.82), -24.0, false, 23.6)
	_add_river_boulder(g, "WaterfallBoulder_MidE", Vector3(39.6, 11.4, 50.2), Vector3(0.85, 0.95, 0.85),  44.0, false, 12.4)

	_add_pine_tree(g, "CliffPine_WaterfallRimL", Vector3(32.8, 24.5, 43.4), 0.96,  12.0, false, Color(0.42, 0.65, 0.38))
	_add_pine_tree(g, "CliffPine_WaterfallRimR", Vector3(40.3, 24.5, 44.2), 1.12, -26.0, false, Color(0.40, 0.62, 0.36))
	_add_pine_tree(g, "CliffPine_WaterfallRimE", Vector3(40.2, 24.5, 46.5), 0.95,  38.0, true,  Color(0.46, 0.68, 0.40))

	var wf_upper_mat := _mats.get_waterfall_mat(1.55)
	_water_mats.append(wf_upper_mat)
	_mats.add_r27_glb_instance(g, "WaterfallUpperSheet", "curved_waterfall_sheet.glb", Vector3(36.2, 23.95, 46.8), Vector3(0.95, 0.96, 1.05), 0.0, {"_all": wf_upper_mat}, false, false)

	_mats.add_textured_box(g, "WaterfallMidLedgeFloor", Vector3(36.5, 10.15, 49.5), Vector3(7.4, 1.0, 4.4), "water_stone_moss", 4.0, Color(0.55, 0.62, 0.60), true, LAYER_SOLID)
	_mats.add_textured_box(g, "WaterfallMidRimW", Vector3(32.9, 11.40, 49.5), Vector3(0.7, 1.5, 4.6), "water_stone_moss", 3.5, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "WaterfallMidRimE", Vector3(40.0, 11.40, 49.5), Vector3(0.8, 1.5, 4.6), "water_stone_moss", 3.5, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "WaterfallMidRimS", Vector3(36.5, 11.35, 51.5), Vector3(7.6, 1.4, 0.7), "water_stone_moss", 3.5, Color.WHITE, true, LAYER_SOLID)
	_add_water_quad(g, "WaterfallMidSplashPool", Vector3(36.4, 12.02, 49.5), Vector2(6.4, 3.8), true, Vector2(0.0, 1.0), 26.0, 0.18, 0.94)

	var wf_lower_mat := _mats.get_waterfall_mat(1.62)
	_water_mats.append(wf_lower_mat)
	_mats.add_r27_glb_instance(g, "WaterfallLowerSheet", "curved_waterfall_sheet.glb", Vector3(36.2, 12.05, 51.2), Vector3(1.06, 1.02, 1.15), 0.0, {"_all": wf_lower_mat}, false, false)

	_add_mist_gpu_particles(g, "MidFallBasinMistGPU", Vector3(36.2, 12.35, 49.6), Vector3(2.2, 0.28, 1.4), 24, 0.78, 1.55)


func _build_east_viewing_bridge_and_tea_bastion() -> void:
	var g := _make_group("Tier1_EastViewingBridgeAndTeaBastion")
	var cliff_mat := _mats.get_triplanar_cliff_mat(0.60, Color(0.92, 0.90, 0.88), Color(0.66, 0.86, 0.48), 1.6)

	# 1. 6.0m-wide Timber Waterfall Viewing Bridge (X in [34.5, 44.0], Z in [39.0, 45.0], Y=12.0)
	#    Strictly North of WaterfallUpperSheet (Z >= 46.8) and WaterfallMidSplashPool (Z >= 47.6)!
	_mats.add_textured_box(g, "EastViewingBridgeDeck", Vector3(39.25, 11.65, 42.0), Vector3(9.5, 0.70, 6.0), "wood_deck_bridge", 3.5, Color.WHITE, true, LAYER_WALKABLE)
	_mats.add_textured_box(g, "EastViewingBridgeBeamN", Vector3(39.25, 11.15, 39.20), Vector3(9.5, 0.40, 0.34), "timber_beam_dark", 2.5, Color.WHITE, false, LAYER_SOLID)
	_mats.add_textured_box(g, "EastViewingBridgeBeamS", Vector3(39.25, 11.15, 44.80), Vector3(9.5, 0.40, 0.34), "timber_beam_dark", 2.5, Color.WHITE, false, LAYER_SOLID)
	_add_balustrade(g, "EastViewingBridgeRailN", Vector3(34.5, 12.0, 39.15), Vector3(44.0, 12.0, 39.15), 1.05)
	_add_balustrade(g, "EastViewingBridgeRailS", Vector3(34.5, 12.0, 44.85), Vector3(44.0, 12.0, 44.85), 1.05)
	for px in [34.7, 43.8]:
		for pz in [39.3, 44.7]:
			_mats.add_textured_box(g, "EastViewBridgePier_%.1f_%.1f" % [px, pz], Vector3(px, 5.50, pz), Vector3(0.85, 11.8, 0.85), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_add_lantern(g, "EastViewBridgeLampW", Vector3(34.8, 12.0, 39.5), 1.35, 9.0, 0.4)
	_add_lantern(g, "EastViewBridgeLampE", Vector3(43.6, 12.0, 44.5), 1.35, 9.0, 1.3)

	# 2. Grand 38m x 26m East Cliffside Tea-Garden Bastion (X in [44.0, 82.0], Z in [24.0, 50.0], Y=12.0)
	_mats.add_textured_box(g, "EastTeaBastionDeck", Vector3(63.0, 11.50, 37.0), Vector3(38.0, 1.00, 26.0), "plaza_flagstone", 4.5, Color.WHITE, true, LAYER_WALKABLE)
	var b_cob := _mats.add_textured_box(g, "EastTeaBastionCobble", Vector3(60.0, 12.014, 38.0), Vector3(28.0, 0.028, 16.0), "cobble_street", 4.0, Color(0.97, 0.95, 0.92), false, LAYER_WALKABLE)
	_mats.set_node_cast_shadow(b_cob, false)

	# Grounded Rock Backing Core & Stone Buttresses down to Y=-2.8m + cliff_strata cladding (Y_top <= 11.0m!)
	_mats.add_textured_box(g, "EastTeaBastionRockCore", Vector3(63.0, 4.10, 37.0), Vector3(36.0, 13.8, 24.4), "cliff_rock_strata", 7.0, Color(0.88, 0.85, 0.82), true, LAYER_SOLID)
	for px in [47.5, 57.5, 67.5, 77.5]:
		_mats.add_textured_box(g, "EastBastionPierS_%.0f" % px, Vector3(px, 4.50, 49.4), Vector3(1.10, 13.6, 1.10), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	for pz in [28.0, 38.0, 46.5]:
		_mats.add_textured_box(g, "EastBastionPierE_%.0f" % pz, Vector3(81.4, 4.50, pz), Vector3(1.10, 13.6, 1.10), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)

	_add_strata_cliff(g, "EastBastionStrata_SW", "cliff_strata_a.glb", Vector3(53.0, -1.2, 49.0), Vector3(0.92, 0.98, 0.66),  0.0, cliff_mat)
	_add_strata_cliff(g, "EastBastionStrata_SE", "cliff_strata_b.glb", Vector3(72.0, -1.2, 49.0), Vector3(0.92, 0.98, 0.66),  0.0, cliff_mat)
	_add_strata_cliff(g, "EastBastionStrata_W",  "cliff_strata_b.glb", Vector3(44.8, -1.2, 31.0), Vector3(0.68, 0.98, 0.60), -90.0, cliff_mat)
	_add_cliff_vine(g, "EastBastionVine_S1", Vector3(56.0, 11.4, 50.05), Vector3(1.15, 1.15, 1.0), 0.0)
	_add_cliff_vine(g, "EastBastionVine_S2", Vector3(71.0, 11.4, 50.05), Vector3(1.10, 1.05, 1.0), 0.0)

	# Perimeter Balustrades (leaving West Viewing Bridge Z in [39, 45], North Stair X in [68.8, 75.2], AND East Winery Entry Z in [35.0, 44.0] open!)
	_add_balustrade(g, "EastBastionBal_S",  Vector3(44.2, 12.0, 49.8), Vector3(81.8, 12.0, 49.8), 1.05)
	_add_balustrade(g, "EastBastionBal_EN", Vector3(81.8, 12.0, 24.2), Vector3(81.8, 12.0, 35.0), 1.05)
	_add_balustrade(g, "EastBastionBal_ES", Vector3(81.8, 12.0, 44.0), Vector3(81.8, 12.0, 49.8), 1.05)
	_add_balustrade(g, "EastBastionBal_WN", Vector3(44.2, 12.0, 24.2), Vector3(44.2, 12.0, 39.0), 1.05)
	_add_balustrade(g, "EastBastionBal_WS", Vector3(44.2, 12.0, 45.0), Vector3(44.2, 12.0, 49.8), 1.05)
	_add_balustrade(g, "EastBastionBal_NW", Vector3(44.2, 12.0, 24.2), Vector3(68.8, 12.0, 24.2), 1.05)
	_add_balustrade(g, "EastBastionBal_NE", Vector3(75.2, 12.0, 24.2), Vector3(81.8, 12.0, 24.2), 1.05)

	# 3. Stone Tea Pergola at (53.0, 12.0, 32.0) + 3 Tea-Table Sets
	var pg_p := Vector3(53.0, 12.0, 32.0)
	_mats.add_textured_box(g, "TeaPergolaFloor", pg_p + Vector3(0.0, 0.032, 0.0), Vector3(7.4, 0.064, 6.4), "curb_stone", 3.0, Color(0.96, 0.94, 0.90), false, LAYER_WALKABLE)
	for px in [-3.1, 3.1]:
		for pz in [-2.6, 2.6]:
			_mats.add_textured_box(g, "PergolaPlinth_%.1f_%.1f" % [px, pz], pg_p + Vector3(px, 0.25, pz), Vector3(0.56, 0.50, 0.56), "stone_foundation", 2.0, Color.WHITE, true, LAYER_SOLID)
			_mats.add_cylinder_pillar(g, "PergolaCol_%.1f_%.1f" % [px, pz], pg_p + Vector3(px, 0.50, pz), 0.17, 2.85, "timber_beam_dark", 8, 2.0, Color.WHITE, true, LAYER_SOLID)
	# Corner carved stone dwarf balustrade wings leaving center N/S/W/E entries wide open!
	for sx in [-2.4, 2.4]:
		for pz in [-2.6, 2.6]:
			_mats.add_textured_box(g, "PergolaCornerRail_%.1f_%.1f" % [sx, pz], pg_p + Vector3(sx, 0.52, pz), Vector3(1.35, 0.88, 0.28), "stone_foundation", 2.5, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
	_mats.add_textured_box(g, "PergolaBeamN", pg_p + Vector3(0.0, 3.45, -2.6), Vector3(6.9, 0.28, 0.30), "timber_beam_dark", 2.5, Color.WHITE, false, LAYER_SOLID)
	_mats.add_textured_box(g, "PergolaBeamS", pg_p + Vector3(0.0, 3.45,  2.6), Vector3(6.9, 0.28, 0.30), "timber_beam_dark", 2.5, Color.WHITE, false, LAYER_SOLID)
	for rx in [-2.8, -1.4, 0.0, 1.4, 2.8]:
		_mats.add_textured_box(g, "PergolaRafter_%.1f" % rx, pg_p + Vector3(rx, 3.66, 0.0), Vector3(0.18, 0.20, 6.2), "wood_oak_furniture", 2.5, Color.WHITE, false, LAYER_SOLID)
	R27Props3D.add_3d_windbell_arch_garland(g, _mats, "PergolaGarlandS3D", pg_p + Vector3(0.0, 2.35, 2.65), 5.6, 1.10, 0.0)
	R27Props3D.add_3d_lantern(g, _mats, "PergolaCenterLantern3D", pg_p + Vector3(0.0, 2.75, 0.0), 0.48, 0.58, 1.55, true)
	var pg_light := OmniLight3D.new()
	pg_light.name = "TeaPergolaLight"
	pg_light.position = pg_p + Vector3(0.0, 3.05, 0.0)
	pg_light.light_color = Color("#FFD48C")
	pg_light.light_energy = 1.65
	pg_light.omni_range = 11.0
	pg_light.shadow_enabled = false
	g.add_child(pg_light)
	_lantern_lights.append({"light": pg_light, "base_energy": 1.65, "phase": 0.9})
	_record_audit("landmark_east_tea_pergola", "landmark", pg_p, Vector3(7.4, 3.8, 6.4), 12.0, g)

	# 3 Tea-Table Sets (inside pergola + 2 overlooking harbor)
	for ti in range(3):
		var tp := [Vector3(53.0, 12.0, 32.0), Vector3(50.5, 12.0, 44.5), Vector3(61.5, 12.0, 44.5)][ti] as Vector3
		_mats.add_cylinder_pillar(g, "TeaTablePedestal_%d" % ti, tp, 0.22, 0.72, "stone_foundation", 8, 1.5, Color.WHITE, true, LAYER_SOLID)
		_mats.add_cylinder_pillar(g, "TeaTableTop_%d" % ti, tp + Vector3(0.0, 0.72, 0.0), 0.78, 0.10, "wood_oak_furniture", 10, 1.5, Color.WHITE, true, LAYER_SOLID)
		R27Props3D.add_3d_beer_mugs(g, _mats, "TeaTableCups_%d" % ti, tp + Vector3(-0.22, 0.82, 0.05), 0.85, float(ti) * 28.0)
		R27Props3D.add_3d_food_feast(g, _mats, "TeaTableSnacks_%d" % ti, tp + Vector3(0.22, 0.82, -0.05), 0.75, float(ti) * -20.0)
		_add_bench(g, "TeaTableBench_%d" % ti, tp + Vector3(0.0, 0.0, -1.25), 0.0)
		_record_audit("prop_tea_table_%d" % ti, "prop", tp, Vector3(1.6, 0.9, 1.6), 12.0, g)

	# Pine/Oak Garden Grove & Planter Beds (strictly clear of X in [68.5, 75.5] stair approach!)
	_add_pine_tree(g, "EastBastionPine_NW", Vector3(47.2, 12.0, 27.0), 1.04, -22.0, false, Color(0.42, 0.66, 0.38))
	_add_pine_tree(g, "EastBastionPine_NE", Vector3(79.0, 12.0, 27.0), 1.00,  36.0, true,  Color(0.46, 0.70, 0.40))
	_add_pine_tree(g, "EastBastionPine_SE", Vector3(79.0, 12.0, 46.8), 1.08, -14.0, false, Color(0.44, 0.68, 0.40))
	_add_oak_tree(g, "EastBastionOak_N",  Vector3(62.0, 12.0, 27.5), 1.02, 24.0)
	_add_oak_tree(g, "EastBastionOak_S",  Vector3(69.5, 12.0, 46.5), 0.98, -40.0)

	for fl_pos in [Vector3(47.2, 12.0, 36.2), Vector3(58.5, 12.0, 27.2), Vector3(77.2, 12.0, 39.5)]:
		_mats.add_textured_box(g, "TeaGardenPlanter_%.0f_%.0f" % [fl_pos.x, fl_pos.z], fl_pos + Vector3(0.0, 0.24, 0.0), Vector3(1.65, 0.48, 0.95), "stone_foundation", 2.0, Color.WHITE, true, LAYER_SOLID)
		R28Trees.add_3d_shrub_flowers(g, _mats, "TeaGardenRoses_%.0f_%.0f" % [fl_pos.x, fl_pos.z], fl_pos + Vector3(0.0, 0.46, 0.0), 0.85, Color(1.0, 0.92, 0.82))
		_record_audit("tea_planter_%.0f_%.0f" % [fl_pos.x, fl_pos.z], "prop", fl_pos, Vector3(1.65, 1.35, 0.95), 12.0, g)

	for lp in [Vector3(46.0, 12.0, 47.8), Vector3(56.0, 12.0, 47.8), Vector3(64.8, 12.0, 47.8), Vector3(79.5, 12.0, 34.0)]:
		_add_lantern(g, "EastBastionLamp_%.0f_%.0f" % [lp.x, lp.z], lp, 1.35, 9.5, lp.x * 0.2)


func _build_east_winery_promenade_and_stair() -> void:
	var g := _make_group("Tier1_EastWineryPromenadeAndStair")
	var cliff_mat := _mats.get_triplanar_cliff_mat(0.60, Color(0.92, 0.90, 0.88), Color(0.66, 0.86, 0.48), 1.6)

	# 1. East Cliffside Winery Promenade Deck (X in [82.0, 142.0], Z in [24.0, 48.0], Y=12.0)
	_mats.add_textured_box(g, "EastWineryPromDeck", Vector3(112.0, 11.50, 36.0), Vector3(60.0, 1.00, 24.0), "plaza_flagstone", 4.5, Color.WHITE, true, LAYER_WALKABLE)
	var win_cob := _mats.add_textured_box(g, "EastWineryCobbleEW", Vector3(110.5, 12.014, 40.2), Vector3(55.0, 0.028, 7.6), "cobble_street", 4.0, Color(0.97, 0.95, 0.92), false, LAYER_WALKABLE)
	_mats.set_node_cast_shadow(win_cob, false)
	var win_stair_cob := _mats.add_textured_box(g, "EastWineryCobbleStairS", Vector3(116.0, 12.014, 45.9), Vector3(6.4, 0.028, 3.8), "cobble_street", 3.5, Color(0.97, 0.95, 0.92), false, LAYER_WALKABLE)
	_mats.set_node_cast_shadow(win_stair_cob, false)

	# Grounded Rock Core, Stone Buttress Piers & Stratified Cliffs down to Y=-2.8m
	_mats.add_textured_box(g, "EastWineryRockCore", Vector3(111.1, 4.10, 36.1), Vector3(60.0, 13.8, 22.2), "cliff_rock_strata", 7.0, Color(0.88, 0.85, 0.82), true, LAYER_SOLID)
	for px: float in [86.0, 98.0, 108.0, 126.0, 138.0]:
		_mats.add_textured_box(g, "EastWineryPierS_%.0f" % px, Vector3(px, 4.50, 47.4), Vector3(1.10, 13.6, 1.10), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_add_strata_cliff(g, "EastWineryStrata_S1", "cliff_strata_a.glb", Vector3( 96.0, -1.2, 47.0), Vector3(1.10, 0.98, 0.64), 0.0, cliff_mat)
	_add_strata_cliff(g, "EastWineryStrata_S2", "cliff_strata_b.glb", Vector3(130.0, -1.2, 47.0), Vector3(0.95, 0.98, 0.64), 0.0, cliff_mat)
	_add_strata_cliff(g, "EastWineryStrata_E",  "cliff_strata_c.glb", Vector3(141.0, -1.2, 36.0), Vector3(1.15, 0.98, 0.64), 90.0, cliff_mat)

	# Perimeter Balustrades (leaving X=82.0 open Z in [35, 44], and Z=48.0 open across X in [113.2, 118.8] for East Coastal Stair!)
	_add_balustrade(g, "EastWineryBal_N",  Vector3( 82.2, 12.0, 24.3), Vector3(141.7, 12.0, 24.3), 1.05)
	_add_balustrade(g, "EastWineryBal_E",  Vector3(141.7, 12.0, 24.3), Vector3(141.7, 12.0, 47.7), 1.05)
	_add_balustrade(g, "EastWineryBal_SW", Vector3( 82.2, 12.0, 47.7), Vector3(113.2, 12.0, 47.7), 1.05)
	_add_balustrade(g, "EastWineryBal_SE", Vector3(118.8, 12.0, 47.7), Vector3(141.7, 12.0, 47.7), 1.05)

	# 2. Arched Cliffside Winery Loggia & Cellar Pavilion centered around (108.0, 12.0, 30.5) (overlooking (108, 12, 34) open terrace!)
	var wp := Vector3(108.0, 12.0, 30.0)
	_mats.add_textured_box(g, "WineryCellarPlinth", wp + Vector3(0.0, 0.45, -1.2), Vector3(15.6, 0.90, 4.8), "stone_foundation", 3.8, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "WineryCellarBody",   wp + Vector3(0.0, 2.50, -1.2), Vector3(15.2, 3.20, 4.4), "plaster_warm_ochre", 4.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_sloped_roof(g, "WineryCellarRoof",    wp + Vector3(0.0, 4.10,  0.0), 17.6, 8.2, 2.45, 0.0, "roof_terracotta", 2.2, Color.WHITE, true, false, "plaster_timber_cream")
	R27Props3D.add_3d_roof_dormer(g, _mats, "WineryDormerL3D", wp + Vector3(-4.2, 4.75, 2.2), 0.0, 1.0, "roof_terracotta", "plaster_warm_ochre")
	R27Props3D.add_3d_roof_dormer(g, _mats, "WineryDormerR3D", wp + Vector3( 4.2, 4.75, 2.2), 0.0, 1.0, "roof_terracotta", "plaster_warm_ochre")
	# Front Arched Loggia Colonnade along Z=33.6 (walkable sunlit veranda between stone pillars!)
	for lx_off: float in [-6.8, -2.4, 2.4, 6.8]:
		_mats.add_textured_box(g, "WineryColBase_%.1f" % lx_off, wp + Vector3(lx_off, 0.30, 3.4), Vector3(0.75, 0.60, 0.75), "stone_foundation", 2.0, Color.WHITE, true, LAYER_SOLID)
		_mats.add_cylinder_pillar(g, "WineryCol_%.1f" % lx_off, wp + Vector3(lx_off, 0.60, 3.4), 0.24, 3.45, "curb_stone", 8, 2.2, Color(1.02, 1.0, 0.96), true, LAYER_SOLID)
	_mats.add_panel_box(g, "WineryCellarDoor", wp + Vector3(0.0, 1.30, 1.04), Vector3(1.80, 2.50, 0.16), "door_oak_arched", 1.80, 2.50, Color.WHITE, 0.0, false, LAYER_SOLID)
	for wx: float in [-4.5, 4.5]:
		_mats.add_panel_box(g, "WineryWin_%.1f" % wx, wp + Vector3(wx, 2.15, 1.04), Vector3(2.00, 1.45, 0.16), "window_warm_leaded", 2.00, 1.45, Color(1.08, 1.0, 0.90), 0.28, false, LAYER_SOLID)
		R27Props3D.add_3d_fish_barrel(g, _mats, "WineryOakCask_%.1f" % wx, wp + Vector3(wx, 0.0, 2.2), 1.08, wx * 7.0, true)
	R27Props3D.add_3d_hanging_herbs(g, _mats, "WineryHerbs3D", wp + Vector3(0.0, 3.20, 3.4), 1.35, 0.95, 0.0)
	_record_audit("bld_east_winery_loggia", "landmark", wp, Vector3(16.0, 6.6, 8.2), 12.0, g)

	# 3. East Lookout Sea-View Gazebo at (133.5, 12.0, 32.0) + Terraced Rose Planters
	var gp_p := Vector3(133.5, 12.0, 32.0)
	_mats.add_cylinder_pillar(g, "EastLookoutPlinth", gp_p, 3.40, 0.22, "curb_stone", 8, 2.5, Color.WHITE, true, LAYER_WALKABLE)
	for gi in range(4):
		var ga := deg_to_rad(45.0 + float(gi) * 90.0)
		_mats.add_cylinder_pillar(g, "EastLookoutPost_%d" % gi, gp_p + Vector3(cos(ga) * 2.5, 0.20, sin(ga) * 2.5), 0.16, 3.00, "timber_beam_dark", 8, 2.0, Color.WHITE, true, LAYER_SOLID)
	_add_balustrade(g, "EastLookoutRail_N", gp_p + Vector3(-1.77, 0.22, -1.77), gp_p + Vector3( 1.77, 0.22, -1.77), 0.92)
	_add_balustrade(g, "EastLookoutRail_E", gp_p + Vector3( 1.77, 0.22, -1.77), gp_p + Vector3( 1.77, 0.22,  1.77), 0.92)
	_add_balustrade(g, "EastLookoutRail_S", gp_p + Vector3(-1.77, 0.22,  1.77), gp_p + Vector3( 1.77, 0.22,  1.77), 0.92)
	R27Props3D.add_3d_conical_turret(g, _mats, "EastLookoutCap", gp_p + Vector3(0.0, 3.15, 0.0), Vector3(1.18, 0.95, 1.18), 22.5, "roof_slate_blue", Color.WHITE)
	_add_bench(g, "EastLookoutBench", gp_p + Vector3(0.0, 0.20, -1.1), 0.0)
	_record_audit("landmark_east_winery_gazebo", "landmark", gp_p, Vector3(6.8, 7.0, 6.8), 12.0, g)

	for fl_pos in [Vector3(92.0, 12.0, 31.0), Vector3(122.0, 12.0, 31.0), Vector3(126.0, 12.0, 44.5)]:
		_mats.add_textured_box(g, "WineryPlanter_%.0f_%.0f" % [fl_pos.x, fl_pos.z], fl_pos + Vector3(0.0, 0.24, 0.0), Vector3(1.80, 0.48, 0.95), "stone_foundation", 2.0, Color.WHITE, true, LAYER_SOLID)
		R28Trees.add_3d_shrub_flowers(g, _mats, "WineryFlowers_%.0f_%.0f" % [fl_pos.x, fl_pos.z], fl_pos + Vector3(0.0, 0.46, 0.0), 0.85, Color(1.0, 0.93, 0.82))
		_record_audit("winery_planter_%.0f_%.0f" % [fl_pos.x, fl_pos.z], "prop", fl_pos, Vector3(1.80, 1.35, 0.95), 12.0, g)

	_add_pine_tree(g, "EastWineryPine_NW", Vector3(87.0, 12.0, 27.5), 1.04, 24.0, false, Color(0.42, 0.66, 0.38))
	_add_pine_tree(g, "EastWineryPine_NE", Vector3(138.5, 12.0, 27.5), 1.02, -18.0, true, Color(0.46, 0.70, 0.40))
	_add_oak_tree(g, "EastWineryOak_S", Vector3(95.0, 12.0, 44.5), 1.02, -32.0)
	for lpos in [Vector3(90.0, 12.0, 45.8), Vector3(104.0, 12.0, 45.8), Vector3(112.4, 12.0, 46.2), Vector3(119.6, 12.0, 46.2), Vector3(134.0, 12.0, 45.8)]:
		_add_lantern(g, "EastWineryLamp_%.0f_%.0f" % [lpos.x, lpos.z], lpos, 1.35, 9.5, lpos.x * 0.18)

	# 4. 5.2m-Wide East Coastal Cliff Stairway (116, 12, 48) -> (116, 6, 56) -> (116, 0, 64) down to Tier 0 East Customs Port!
	var e_top := Vector3(116.0, 12.0, 48.0)
	var e_mid_in := Vector3(116.0, 6.015, 55.1)
	var e_mid := Vector3(116.0, 6.0, 56.0)
	var e_mid_out := Vector3(116.0, 6.0, 56.9)
	var e_bot := Vector3(116.0, 0.015, 64.0)

	_mats.add_stair_flight(g, "EastCoastalStairFlight1", e_top, e_mid_in, 5.2, 16, "plaza_flagstone", "stone_foundation", 4.0, true)
	_mats.add_textured_box(g, "EastCoastalMidLanding", Vector3(116.0, 1.38, 56.0), Vector3(5.8, 8.76, 2.0), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	var e_pave := _mats.add_textured_box(g, "EastCoastalMidPave", Vector3(116.0, 5.88, 56.0), Vector3(5.8, 0.24, 2.0), "plaza_flagstone", 3.5, Color(1.04, 1.02, 0.98), true, LAYER_WALKABLE)
	_mats.set_node_cast_shadow(e_pave, false)
	_mats.add_stair_flight(g, "EastCoastalStairFlight2", e_mid_out, e_bot, 5.2, 16, "plaza_flagstone", "stone_foundation", 4.0, true)

	_add_stair_side_cheek(g, "EastCoastalF1_RailW", e_top, e_mid_in, Vector3(-2.82, 0.0, 0.0))
	_add_stair_side_cheek(g, "EastCoastalF1_RailE", e_top, e_mid_in, Vector3( 2.82, 0.0, 0.0))
	_add_balustrade(g, "EastCoastalMidRail_W", Vector3(113.18, 6.0, 55.0), Vector3(113.18, 6.0, 57.0), 1.05)
	_add_balustrade(g, "EastCoastalMidRail_E", Vector3(118.82, 6.0, 55.0), Vector3(118.82, 6.0, 57.0), 1.05)
	_add_stair_side_cheek(g, "EastCoastalF2_RailW", e_mid_out, e_bot, Vector3(-2.82, 0.0, 0.0))
	_add_stair_side_cheek(g, "EastCoastalF2_RailE", e_mid_out, e_bot, Vector3( 2.82, 0.0, 0.0))
	_mats.add_arch_opening(g, "EastCoastalStairHeadArch", e_top + Vector3(0.0, 0.0, -0.35), 5.2, 3.8, 0.75, 0.0, "stone_foundation", "timber_beam_dark", 3.5, true)
	_add_lantern(g, "EastCoastalStairMidLamp", e_mid + Vector3(2.6, 0.0, 0.0), 1.35, 9.0, 1.4)


func _build_east_switchback_stairway() -> void:
	var g := _make_group("Tier1_EastSwitchbackStairway")
	# 5.2m-wide Stairway (+12m -> +18m -> +24m) ascending (72, 12, 36) -> (72, 18, 29) -> (72, 24, 22)
	var p_bot := Vector3(72.0, 12.0, 36.0)
	var p_mid_in := Vector3(72.0, 17.985, 30.2)
	var p_mid := Vector3(72.0, 18.0, 29.0)
	var p_mid_out := Vector3(72.0, 18.0, 27.8)
	var p_top := Vector3(72.0, 23.985, 22.0)

	_mats.add_stair_flight(g, "EastSwitchFlight1", p_bot, p_mid_in, 5.2, 16, "plaza_flagstone", "stone_foundation", 4.0, true)
	_mats.add_textured_box(g, "EastSwitchMidLanding", p_mid + Vector3(0.0, -3.12, 0.0), Vector3(5.8, 5.76, 2.4), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	var mid_pave := _mats.add_textured_box(g, "EastSwitchMidPave", p_mid + Vector3(0.0, -0.12, 0.0), Vector3(5.8, 0.24, 2.4), "plaza_flagstone", 3.5, Color(1.04, 1.02, 0.98), true, LAYER_WALKABLE)
	_mats.set_node_cast_shadow(mid_pave, false)

	_mats.add_stair_flight(g, "EastSwitchFlight2", p_mid_out, p_top, 5.2, 16, "plaza_flagstone", "stone_foundation", 4.0, true)
	_mats.add_textured_box(g, "EastSwitchFlight2Underbody", Vector3(72.0, 15.0, 24.8), Vector3(5.1, 6.0, 5.2), "stone_foundation", 4.0, Color.WHITE, false, LAYER_SOLID)

	_add_stair_side_cheek(g, "EastFlight1_RailW", p_bot, p_mid_in, Vector3(-2.82, 0.0, 0.0))
	_add_stair_side_cheek(g, "EastFlight1_RailE", p_bot, p_mid_in, Vector3( 2.82, 0.0, 0.0))
	_add_balustrade(g, "EastMidRail_W", Vector3(69.18, 18.0, 27.8), Vector3(69.18, 18.0, 30.2), 1.05)
	_add_balustrade(g, "EastMidRail_E", Vector3(74.82, 18.0, 27.8), Vector3(74.82, 18.0, 30.2), 1.05)
	_add_stair_side_cheek(g, "EastFlight2_RailW", p_mid_out, p_top, Vector3(-2.82, 0.0, 0.0))
	_add_stair_side_cheek(g, "EastFlight2_RailE", p_mid_out, p_top, Vector3( 2.82, 0.0, 0.0))

	_mats.add_arch_opening(g, "EastStairBotArch", p_bot + Vector3(0.0, 0.0, 0.4), 5.2, 3.8, 0.75, 0.0, "stone_foundation", "timber_beam_dark", 3.5, true)
	R27Props3D.add_3d_windbell_arch_garland(g, _mats, "EastStairGarland3D", p_bot + Vector3(0.0, 3.05, 0.6), 4.6, 1.15, 0.0)
	_add_lantern(g, "EastStairBotLampW", p_bot + Vector3(-3.0, 0.0, 1.0), 1.40, 9.5, 0.3)
	_add_lantern(g, "EastStairBotLampE", p_bot + Vector3( 3.0, 0.0, 1.0), 1.40, 9.5, 1.1)
	_add_lantern(g, "EastStairMidLampW", p_mid + Vector3(-2.5, 0.0, 0.0), 1.40, 9.5, 1.9)


func _build_central_ceremonial_stairs() -> void:
	var g := _make_group("Tier1_CentralCeremonialStairs")
	_mats.add_stair_flight(g, "CeremonialFlight1", Vector3(0.0, 12.0, 35.8), Vector3(0.0, 17.985, 28.2), 5.2, 18, "plaza_flagstone", "stone_foundation", 4.0, true)

	_mats.add_textured_box(g, "CeremonialMidLanding", Vector3(0.0, 14.87, 27.1), Vector3(10.8, 5.76, 2.2), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	var mid_pave := _mats.add_textured_box(g, "CeremonialMidPave", Vector3(0.0, 17.88, 27.1), Vector3(10.8, 0.24, 2.2), "plaza_flagstone", 3.5, Color(1.04, 1.02, 0.98), true, LAYER_WALKABLE)
	_mats.set_node_cast_shadow(mid_pave, false)
	_add_balustrade(g, "MidTerraceBal_W_S", Vector3(-5.3, 18.0, 28.1), Vector3(-2.7, 18.0, 28.1), 1.05)
	_add_balustrade(g, "MidTerraceBal_W_W", Vector3(-5.3, 18.0, 26.1), Vector3(-5.3, 18.0, 28.1), 1.05)
	_add_balustrade(g, "MidTerraceBal_W_N", Vector3(-5.3, 18.0, 26.1), Vector3(-2.7, 18.0, 26.1), 1.05)
	_add_balustrade(g, "MidTerraceBal_E_S", Vector3(2.7, 18.0, 28.1), Vector3(5.3, 18.0, 28.1), 1.05)
	_add_balustrade(g, "MidTerraceBal_E_E", Vector3(5.3, 18.0, 26.1), Vector3(5.3, 18.0, 28.1), 1.05)
	_add_balustrade(g, "MidTerraceBal_E_N", Vector3(2.7, 18.0, 26.1), Vector3(5.3, 18.0, 26.1), 1.05)

	_mats.add_arch_opening(g, "CeremonialMidArch", Vector3(0.0, 18.0, 26.15), 5.4, 4.0, 0.95, 0.0, "stone_foundation", "timber_beam_dark", 4.0, true)
	R27Props3D.add_3d_windbell_arch_garland(g, _mats, "MidArchWindbell3D", Vector3(0.0, 20.85, 26.62), 4.6, 1.15, 0.0)
	_add_hanging_windbell(g, "MidArchCenterBell", Vector3(0.0, 21.95, 26.15), 0.7)

	_mats.add_stair_flight(g, "CeremonialFlight2", Vector3(0.0, 18.0, 26.0), Vector3(0.0, 23.985, 19.8), 5.2, 18, "plaza_flagstone", "stone_foundation", 4.0, true)

	for sgn in [-1.0, 1.0]:
		var sx: float = sgn * 2.82
		var c1 := _mats.add_textured_box(g, "CeremCheek1_%.0f" % sgn, Vector3(sx, 15.48, 32.0), Vector3(0.46, 1.25, 9.5), "stone_foundation", 3.5, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
		c1.rotation.x = atan2(5.985, 7.6)
		var c2 := _mats.add_textured_box(g, "CeremCheek2_%.0f" % sgn, Vector3(sx, 21.48, 22.9), Vector3(0.46, 1.25, 8.4), "stone_foundation", 3.5, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
		c2.rotation.x = atan2(5.985, 6.2)
		_add_lantern(g, "CeremBotLamp_%.0f" % sgn, Vector3(sgn * 3.2, 12.0, 35.8), 1.40, 9.5, sgn * 0.5)
		_add_lantern(g, "CeremMidLamp_%.0f" % sgn, Vector3(sgn * 4.2, 18.0, 27.1), 1.40, 9.5, sgn * 1.1)


func _build_mechanical_elevator_and_east_skywalk() -> void:
	var g := _make_group("Tier1_MechanicalElevatorAndSkywalk")

	var corners := [
		Vector2(ELEV_X - 2.15, ELEV_Z - 2.15),
		Vector2(ELEV_X + 2.15, ELEV_Z - 2.15),
		Vector2(ELEV_X - 2.15, ELEV_Z + 2.15),
		Vector2(ELEV_X + 2.15, ELEV_Z + 2.15),
	]
	for ci in range(corners.size()):
		var cp := corners[ci] as Vector2
		_mats.add_textured_box(g, "ElevCornerPlinth_%d" % ci, Vector3(cp.x, 0.35, cp.y), Vector3(0.55, 0.70, 0.55), "stone_foundation", 2.0, Color.WHITE, true, LAYER_SOLID)
		_mats.add_textured_box(g, "ElevShaftColumn_%d" % ci, Vector3(cp.x, 14.0, cp.y), Vector3(0.42, 28.0, 0.42), "timber_beam_dark", 4.0, Color.WHITE, true, LAYER_SOLID)

	for ry in [6.0, 12.0, 18.0, 24.0, 27.6]:
		_mats.add_textured_box(g, "ElevBraceN_%.0f" % ry, Vector3(ELEV_X, ry, ELEV_Z - 2.15), Vector3(4.3, 0.32, 0.30), "timber_beam_dark", 3.0, Color.WHITE, false, LAYER_SOLID)
		_mats.add_textured_box(g, "ElevBraceS_%.0f" % ry, Vector3(ELEV_X, ry, ELEV_Z + 2.15), Vector3(4.3, 0.32, 0.30), "timber_beam_dark", 3.0, Color.WHITE, false, LAYER_SOLID)
		_mats.add_textured_box(g, "ElevBraceE_%.0f" % ry, Vector3(ELEV_X + 2.15, ry, ELEV_Z), Vector3(0.30, 0.32, 4.3), "timber_beam_dark", 3.0, Color.WHITE, false, LAYER_SOLID)

	_mats.add_sloped_roof(g, "ElevCrownRoof", Vector3(ELEV_X, 27.9, ELEV_Z), 5.2, 5.2, 2.1, 0.0, "roof_slate_blue", 2.0, Color.WHITE, true, false, "timber_beam_dark")
	for gi in range(2):
		var gear_s := R27Props3D.add_3d_elevator_gear(
			g, _mats, "ElevGearPivot_%d" % gi,
			Vector3(ELEV_X - 0.8 + float(gi) * 1.6, 25.85 - float(gi) * 0.45, ELEV_Z + 2.38),
			0.92, 0.16, 0.0, false
		)
		_elev_gears.append(gear_s)
		var gear_w := R27Props3D.add_3d_elevator_gear(
			g, _mats, "ElevGearPivotW_%d" % gi,
			Vector3(ELEV_X - 2.38, 25.85 - float(gi) * 0.50, ELEV_Z - 0.5 + float(gi) * 1.1),
			0.82, 0.15, -90.0, false
		)
		_elev_gears.append(gear_w)

	_elev_body = AnimatableBody3D.new()
	_elev_body.name = "WindbellMechanicalElevatorCar"
	_elev_body.sync_to_physics = false
	_elev_body.collision_layer = LAYER_WALKABLE
	_elev_body.collision_mask = 0
	_elev_body.position = Vector3(ELEV_X, _elev_y, ELEV_Z)
	g.add_child(_elev_body)
	_mats.mark_no_batch(_elev_body)

	var deck_col := CollisionShape3D.new()
	deck_col.name = "PlatformFloorCol"
	var deck_bx := BoxShape3D.new()
	deck_bx.size = Vector3(3.6, 0.36, 3.6)
	deck_col.shape = deck_bx
	deck_col.position = Vector3(0.0, -0.18, 0.0)
	_elev_body.add_child(deck_col)

	_mats.add_textured_box(_elev_body, "CarFloor", Vector3(0.0, -0.18, 0.0), Vector3(3.6, 0.36, 3.6), "harbor_wood_pier", 2.5, Color.WHITE, false, LAYER_WALKABLE, false)
	_mats.add_textured_box(_elev_body, "CarTrimN", Vector3(0.0, 0.52, -1.72), Vector3(3.6, 1.04, 0.16), "timber_beam_dark", 2.0, Color.WHITE, true, LAYER_GUARDRAIL, false)
	_mats.add_textured_box(_elev_body, "CarTrimS", Vector3(0.0, 0.52,  1.72), Vector3(3.6, 1.04, 0.16), "timber_beam_dark", 2.0, Color.WHITE, true, LAYER_GUARDRAIL, false)
	_mats.add_textured_box(_elev_body, "CarTrimE", Vector3(1.72, 0.52, 0.0), Vector3(0.16, 1.04, 3.6), "timber_beam_dark", 2.0, Color.WHITE, true, LAYER_GUARDRAIL, false)

	for cx in [-1.66, 1.66]:
		for cz in [-1.66, 1.66]:
			_mats.add_cylinder_pillar(_elev_body, "CarPost_%.1f_%.1f" % [cx, cz], Vector3(cx, 0.0, cz), 0.09, 2.75, "timber_beam_dark", 6, 2.0, Color.WHITE, false, LAYER_SOLID, false)
	_mats.add_textured_box(_elev_body, "CarRoofBeam", Vector3(0.0, 2.80, 0.0), Vector3(3.6, 0.18, 3.6), "wood_oak_furniture", 2.5, Color.WHITE, false, LAYER_SOLID, false)
	R27Props3D.add_3d_lantern(_elev_body, _mats, "CarLantern3D", Vector3(0.0, 2.16, 0.0), 0.46, 0.56, 1.45, false)

	_mats.add_textured_box(_elev_body, "CarLeverBox", Vector3(1.25, 0.52, -1.25), Vector3(0.45, 1.04, 0.45), "wood_oak_furniture", 1.5, Color.WHITE, true, LAYER_SOLID, false)
	R27Props3D.add_3d_elevator_gear(_elev_body, _mats, "CarLeverGear3D", Vector3(1.25, 1.30, -1.25), 0.28, 0.10, 0.0, false)

	_elev_car_gate = Node3D.new()
	_elev_car_gate.name = "CarWestSafetyGate"
	_elev_car_gate.position = Vector3(-1.74, 1.92, 0.0)
	_elev_body.add_child(_elev_car_gate)
	_mats.add_textured_box(_elev_car_gate, "GateBar", Vector3(0.0, 0.39, 0.0), Vector3(0.14, 0.78, 3.2), "wood_oak_furniture", 2.0, Color(1.18, 0.92, 0.44), true, LAYER_GUARDRAIL, false)
	_mats.consolidate_rigid_group(_elev_body, [_elev_car_gate])

	for si in range(ELEV_STOPS.size()):
		var sd := ELEV_STOPS[si] as Dictionary
		var sy := float(sd["y"])
		var sg := Node3D.new()
		sg.name = "ElevStopGate_%d" % si
		sg.position = Vector3(ELEV_X - 2.02, sy + (2.05 if si == 0 else 0.0), ELEV_Z)
		g.add_child(sg)
		_mats.mark_no_batch(sg)
		_mats.add_textured_box(sg, "StopBar", Vector3(0.0, 0.42, 0.0), Vector3(0.14, 0.84, 3.3), "timber_beam_dark", 2.0, Color.WHITE, true, LAYER_GUARDRAIL, false)
		_elev_stop_gates.append(sg)

		var cp := Vector3(18.4, sy, 47.35)
		_mats.add_textured_box(g, "ElevCallPost_%d" % si, cp + Vector3(0.0, 0.62, 0.0), Vector3(0.46, 1.24, 0.46), "stone_foundation", 1.8, Color.WHITE, true, LAYER_SOLID)
		R27Props3D.add_3d_elevator_gear(g, _mats, "ElevCallGear3D_%d" % si, cp + Vector3(0.0, 1.46, 0.0), 0.30, 0.10, 0.0, true)
		_add_lantern(g, "ElevStopLamp_%d" % si, Vector3(16.55, sy, 47.35), 1.35, 8.5, float(si) * 0.9)
		_record_audit("prop_elev_call_%d" % si, "prop", cp, Vector3(0.48, 1.8, 0.48), sy, g)

	_mats.add_textured_box(g, "EastElevatorSkywalkDeck", Vector3(17.0, 23.65, 33.9), Vector3(6.0, 0.70, 28.2), "wood_deck_bridge", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	var sky_pave := _mats.add_textured_box(g, "EastElevatorSkywalkCurb", Vector3(17.0, 24.014, 33.9), Vector3(4.6, 0.028, 27.6), "plaza_flagstone", 3.5, Color(1.02, 1.0, 0.96), false, LAYER_WALKABLE)
	_mats.set_node_cast_shadow(sky_pave, false)

	for px in [14.35, 19.65]:
		_mats.add_textured_box(g, "SkywalkPierN_%.0f" % px, Vector3(px, 17.65, 21.0), Vector3(0.55, 11.3, 0.55), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
		if px < 17.0:
			_mats.add_textured_box(g, "SkywalkPierS_%.0f" % px, Vector3(px, 11.65, 47.7), Vector3(0.55, 23.3, 0.55), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
		else:
			_mats.add_textured_box(g, "SkywalkPierS_%.0f" % px, Vector3(px, 17.65, 47.7), Vector3(0.55, 11.3, 0.55), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
		_mats.add_textured_box(g, "SkywalkGirder_%.0f" % px, Vector3(px, 22.95, 34.35), Vector3(0.38, 0.70, 26.7), "timber_beam_dark", 3.5, Color.WHITE, false, LAYER_SOLID)
		var br_n := _mats.add_rotated_textured_box(g, "SkywalkTrussN_%.0f" % px, Vector3(px, 21.85, 23.2), Vector3(0.30, 0.30, 5.2), 0.0, "timber_beam_dark", 2.5, Color.WHITE, false, LAYER_SOLID)
		br_n.rotation_degrees.x = -34.0
		var br_s := _mats.add_rotated_textured_box(g, "SkywalkTrussS_%.0f" % px, Vector3(px, 21.85, 45.5), Vector3(0.30, 0.30, 5.2), 0.0, "timber_beam_dark", 2.5, Color.WHITE, false, LAYER_SOLID)
		br_s.rotation_degrees.x = 34.0
		for tz in [29.0, 35.0, 41.0]:
			var br_a := _mats.add_rotated_textured_box(g, "SkywalkTrussV1_%.0f_%.0f" % [px, tz], Vector3(px, 22.05, tz - 1.2), Vector3(0.24, 0.24, 3.0), 0.0, "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)
			br_a.rotation_degrees.x = -38.0
			var br_b := _mats.add_rotated_textured_box(g, "SkywalkTrussV2_%.0f_%.0f" % [px, tz], Vector3(px, 22.05, tz + 1.2), Vector3(0.24, 0.24, 3.0), 0.0, "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)
			br_b.rotation_degrees.x = 38.0

	_add_balustrade(g, "SkywalkRail_W", Vector3(14.15, 24.0, 20.0), Vector3(14.15, 24.0, 47.85), 1.05)
	_add_balustrade(g, "SkywalkRail_S", Vector3(14.15, 24.0, 47.85), Vector3(19.85, 24.0, 47.85), 1.05)
	_add_balustrade(g, "SkywalkRail_E", Vector3(19.85, 24.0, 20.0), Vector3(19.85, 24.0, 44.05), 1.05)

	for az in [25.0, 33.0, 41.0]:
		_mats.add_textured_box(g, "SkywalkArchPostW_%.0f" % az, Vector3(14.25, 25.60, az), Vector3(0.28, 3.20, 0.28), "timber_beam_dark", 2.5, Color.WHITE, true, LAYER_SOLID)
		_mats.add_textured_box(g, "SkywalkArchPostE_%.0f" % az, Vector3(19.75, 25.60, az), Vector3(0.28, 3.20, 0.28), "timber_beam_dark", 2.5, Color.WHITE, true, LAYER_SOLID)
		_mats.add_textured_box(g, "SkywalkArchBeam_%.0f" % az, Vector3(17.00, 27.20, az), Vector3(6.10, 0.28, 0.32), "timber_beam_dark", 2.5, Color.WHITE, false, LAYER_SOLID)
		for ksgn in [-1.0, 1.0]:
			var kb := _mats.add_rotated_textured_box(g, "SkywalkArchKnee_%.0f_%.0f" % [az, ksgn], Vector3(17.0 + ksgn * 2.25, 26.72, az), Vector3(0.95, 0.20, 0.22), 0.0, "timber_beam_dark", 1.8, Color.WHITE, false, LAYER_SOLID)
			kb.rotation_degrees.z = ksgn * 40.0
		R27Props3D.add_3d_windbell_arch_garland(g, _mats, "SkywalkGarland3D_%.0f" % az, Vector3(17.0, 25.95, az + 0.16), 5.0, 1.15, 0.0)
		_add_hanging_windbell(g, "SkywalkBell_%.0f" % az, Vector3(17.0, 27.06, az), az * 0.3)
		_add_lantern(g, "SkywalkLamp_%.0f" % az, Vector3(14.55, 24.0, az + 2.2), 1.35, 9.0, az * 0.2)


func _build_tier1_godrays() -> void:
	var g := _make_group("Tier1_CliffGodRays")
	var dir := SUN_RAY_DIR.normalized()
	for rd in [
		["GodRay_ViaductGatehouse", Vector3( -56.0, 32.0, 48.0), 34.0, 2.2, 6.2, 0.15],
		["GodRay_WestCaravanTown",  Vector3(-128.0, 32.0, 46.0), 34.0, 2.2, 6.0, 0.14],
		["GodRay_EastTeaGarden",    Vector3(  52.0, 34.0, 46.0), 30.0, 2.0, 5.4, 0.14],
		["GodRay_EastWineryProm",   Vector3( 112.0, 34.0, 48.0), 34.0, 2.2, 5.8, 0.14],
	]:
		var ra := rd as Array
		var mi := _mats.add_godray_beam(g, str(ra[0]), ra[1] as Vector3, float(ra[2]), float(ra[3]), float(ra[4]), dir, float(ra[5]))
		if mi != null and mi.material_override is ShaderMaterial:
			_godray_mats.append(mi.material_override as ShaderMaterial)


func _register_anchors() -> void:
	_elev_call_anchors = [
		{
			"id": "elevator_call_0",
			"kind": "elevator_call",
			"stop_idx": 0,
			"pos": Vector3(18.4, 0.0, 47.35),
			"radius": 2.8,
			"label": "[E] 呼唤风铃机械升降机（0m 码头站）",
			"prompt": "[E] 升降机控制台（0m / +12m / +24m）",
		},
		{
			"id": "elevator_call_1",
			"kind": "elevator_call",
			"stop_idx": 1,
			"pos": Vector3(18.4, 12.0, 47.35),
			"radius": 2.8,
			"label": "[E] 呼唤风铃机械升降机（+12m 崖壁站）",
			"prompt": "[E] 升降机控制台（0m / +12m / +24m）",
		},
		{
			"id": "elevator_call_2",
			"kind": "elevator_call",
			"stop_idx": 2,
			"pos": Vector3(18.4, 24.0, 47.35),
			"radius": 2.8,
			"label": "[E] 呼唤风铃机械升降机（+24m 主城站）",
			"prompt": "[E] 升降机控制台（0m / +12m / +24m）",
		},
		{
			"id": "elevator_car_panel",
			"kind": "elevator_panel",
			"stop_idx": -1,
			"pos": Vector3(ELEV_X + 1.15, _elev_y, ELEV_Z - 1.25),
			"radius": 2.8,
			"label": "[E] 操作机械升降机（选择楼层 0m / +12m / +24m）",
			"prompt": "[E] 升降机楼层选择",
		},
	]

	_shop_anchors = [
		{
			"id": "cliff_tea_stall",
			"name": "崖壁草药茶摊",
			"title": "崖壁草药茶摊",
			"service": "tea",
			"shop_type": "tea",
			"pos": Vector3(-18.0, 12.0, 30.8),
			"yaw_deg": 0.0,
			"npc_id": "cliff_tea_keeper",
			"radius": 2.7,
			"label": "[E] 崖壁草药茶摊（山风清茶）",
			"prompt": "[E] 崖壁草药茶摊 · 小憩品茶",
			"line": "爬完西侧大阶梯喝一杯晨风薄荷草药茶吧，看着七孔石桥和河港可解乏啦！",
		},
	]

	_npc_anchors = [
		{
			"id": "guard_rain",
			"char_key": "guard_rain",
			"name": "城门卫兵雷恩",
			"name_zh": "城门卫兵雷恩",
			"role": "七孔桥关卡卫兵",
			"service": "",
			"pos": Vector3(-31.0, 12.0, 28.4),
			"yaw_deg": -55.0,
			"shop_id": "",
			"dialogue_id": "guard_rain_talk",
			"line": "七孔古石桥如今直通西桥头驿站广场，北边还有新修的西崖大阶梯能一路登上 +26.4m 钟楼住宅区！",
		},
		{
			"id": "cliff_tea_keeper",
			"char_key": "villager_f",
			"name": "崖壁茶摊老板娘",
			"name_zh": "崖壁茶摊老板娘",
			"role": "草药茶摊主",
			"service": "",
			"pos": Vector3(-18.0, 12.0, 28.1),
			"yaw_deg": 0.0,
			"shop_id": "cliff_tea_stall",
			"dialogue_id": "cliff_tea_talk",
			"line": "我们这些悬空吊脚屋可是用百年胡桃木斜撑在崖壁上的，推开窗就是瀑布和河港风景！",
		},
		{
			"id": "bridge_traveler",
			"char_key": "patron_b",
			"name": "石桥行商",
			"name_zh": "石桥行商",
			"role": "往来旅人",
			"service": "",
			"pos": Vector3(-55.0, 12.0, 31.2),
			"yaw_deg": 90.0,
			"shop_id": "",
			"dialogue_id": "bridge_traveler_talk",
			"line": "站在七孔石桥中央往下看，绿金色的峡谷河水、0m 西岸麦田农庄和十九米东港灯塔尽收眼底！",
		},
		{
			"id": "waterfall_watcher",
			"char_key": "patron_a",
			"name": "观瀑游人",
			"name_zh": "观瀑游人",
			"role": "崖壁栈道游客",
			"service": "",
			"pos": Vector3(31.8, 12.0, 41.8),
			"yaw_deg": 90.0,
			"shop_id": "",
			"dialogue_id": "waterfall_watcher_talk",
			"line": "跨过我旁边这座观瀑木桥就是东崖茶园高台了，顺着东折返阶梯还能直接爬上 +24m 东城工坊街！",
		},
		# 3 West Bridgehead Travellers' Plaza NPCs
		{
			"id": "west_waystation_keeper",
			"char_key": "patron_a",
			"name": "西桥驿站主洛克",
			"name_zh": "西桥驿站主洛克",
			"role": "西桥头驿站与马厩主人",
			"service": "",
			"pos": Vector3(-101.0, 12.0, 29.0),
			"yaw_deg": 0.0,
			"shop_id": "",
			"dialogue_id": "west_waystation_talk",
			"lines": ["欢迎光临西桥头旅人广场！过七孔桥往西走累了的马匹和商车都在这儿歇脚饮水。"],
		},
		{
			"id": "west_caravan_guard",
			"char_key": "patron_b",
			"name": "西境商队护卫凯恩",
			"name_zh": "西境商队护卫凯恩",
			"role": "七孔桥商队护卫",
			"service": "",
			"pos": Vector3(-96.2, 12.0, 35.0),
			"yaw_deg": 90.0,
			"shop_id": "",
			"dialogue_id": "west_caravan_guard_talk",
			"lines": ["西山坡麦浪翻金，商车整装待发，穿过迎宾石拱门就能直接进晨风崖壁中城！"],
		},
		{
			"id": "west_bridgehead_traveller",
			"char_key": "villager_f",
			"name": "西境旅商塞琳娜",
			"name_zh": "西境旅商塞琳娜",
			"role": "丝绸香料行商",
			"service": "",
			"pos": Vector3(-100.5, 12.0, 38.0),
			"yaw_deg": 45.0,
			"shop_id": "",
			"dialogue_id": "west_traveller_talk",
			"lines": ["我们刚从西境峡谷赶路过来，远望晨风圣堂和三座巨风车在夕阳下简直像黄金城堡！"],
		},
		# 3 East Cliffside Tea-Garden Bastion NPCs
		{
			"id": "east_cliff_tea_host",
			"char_key": "villager_f",
			"name": "崖亭茶主人晴子",
			"name_zh": "崖亭茶主人晴子",
			"role": "东崖观瀑茶园主人",
			"service": "",
			"pos": Vector3(54.8, 12.0, 34.0),
			"yaw_deg": -90.0,
			"shop_id": "",
			"dialogue_id": "east_tea_host_talk",
			"lines": ["请进石架凉亭坐坐吧！听着瀑布从水渠旁飞泻而下的水声，品一杯清香乌龙茶最惬意不过。"],
		},
		{
			"id": "east_cliff_poet",
			"char_key": "bard",
			"name": "观海诗客维尔",
			"name_zh": "观海诗客维尔",
			"role": "东崖吟游诗人",
			"service": "",
			"pos": Vector3(60.0, 12.0, 42.5),
			"yaw_deg": 180.0,
			"shop_id": "",
			"dialogue_id": "east_cliff_poet_talk",
			"lines": ["站在东崖茶园栏杆边写诗，海风里带着船坞松木味，远处十九米灯塔像一支点燃的画笔！"],
		},
		{
			"id": "east_cliff_guard",
			"char_key": "patron_b",
			"name": "东崖巡逻卫兵里昂",
			"name_zh": "东崖巡逻卫兵里昂",
			"role": "东阶梯守卫",
			"service": "",
			"pos": Vector3(68.2, 12.0, 37.5),
			"yaw_deg": -90.0,
			"shop_id": "",
			"dialogue_id": "east_cliff_guard_talk",
			"lines": ["顺着我身旁这座五米宽的东侧折返石阶上去，就是 +24m 东城铁匠、织染与木工坊大道！"],
		},
		# 2 West Caravan Frontier Town NPCs
		{
			"id": "west_frontier_captain",
			"char_key": "guard_rain",
			"name": "西境关卡队长巴顿",
			"name_zh": "西境关卡队长巴顿",
			"role": "西方王国石门守将",
			"service": "",
			"pos": Vector3(-144.0, 12.0, 35.2),
			"yaw_deg": 90.0,
			"shop_id": "",
			"dialogue_id": "west_frontier_captain_talk",
			"lines": ["穿过西境双塔关门便是开阔的商队驿镇，往南顺着石梯就能直下 0m 西谷风车麦田！"],
		},
		{
			"id": "west_caravan_quartermaster",
			"char_key": "patron_a",
			"name": "商队补给官诺亚",
			"name_zh": "商队补给官诺亚",
			"role": "西城补给哨站管事",
			"service": "",
			"pos": Vector3(-128.0, 12.0, 29.0),
			"yaw_deg": 0.0,
			"shop_id": "",
			"dialogue_id": "west_quartermaster_talk",
			"lines": ["新运来的谷仓面粉与葡萄酒正在装车，跨过七孔石桥就能一路运往中城集市和酒馆。"],
		},
		# 2 East Cliffside Winery Promenade NPCs
		{
			"id": "east_winery_vintner",
			"char_key": "villager_f",
			"name": "崖廊酿酒主管薇拉",
			"name_zh": "崖廊酿酒主管薇拉",
			"role": "东崖拱廊酒坊主事",
			"service": "",
			"pos": Vector3(108.0, 12.0, 37.5),
			"yaw_deg": 0.0,
			"shop_id": "",
			"dialogue_id": "east_winery_vintner_talk",
			"lines": ["迎着翡翠海风在三拱石廊下品一口晨风陈酿，下方就是热闹的东港海关与海鲜集市！"],
		},
		{
			"id": "east_promenade_lookout",
			"char_key": "bard",
			"name": "东崖海景画师赛门",
			"name_zh": "东崖海景画师赛门",
			"role": "崖壁观海画师",
			"service": "",
			"pos": Vector3(132.0, 12.0, 39.0),
			"yaw_deg": -90.0,
			"shop_id": "",
			"dialogue_id": "east_promenade_lookout_talk",
			"lines": ["我这幅海景画正描绘着外海岬角烽火台、十九米灯塔，以及远处天际线上层峦叠翠的群山！"],
		},
	]

	_interact_anchors = [
		{
			"id": "west_bridgehead_waystation_post",
			"kind": "guild_lore",
			"name": "西桥头驿站路标铭牌",
			"label": "[E] 查看西桥头驿站商路路标",
			"pos": Vector3(-95.0, 12.0, 36.2),
			"radius": 2.6,
			"line": "木牌指着三个方向：『向东过七孔古桥入中城与西崖大阶梯；向西进商队驿城与西谷风车坡；下桥南望西岸农庄。』",
		},
		{
			"id": "east_cliff_tea_pavilion_plaque",
			"kind": "guild_lore",
			"name": "东崖观瀑茶亭风物志",
			"label": "[E] 查看东崖茶园高台石碑",
			"pos": Vector3(51.0, 12.0, 34.0),
			"radius": 2.6,
			"line": "石碑刻着：『+12m 东崖观瀑茶园高台，西连观瀑木桥，北登折返长阶直达 +24m 东城工坊，东接海景拱廊酒坊。』",
		},
		{
			"id": "west_frontier_gate_tablet",
			"kind": "guild_lore",
			"name": "西方王国石门镇碑",
			"label": "[E] 查看西境关门镇边铭文",
			"pos": Vector3(-146.5, 12.0, 29.0),
			"radius": 2.6,
			"line": "碑文记着：『西境双塔石门镇守晨风高原西道，商车云集，顺南阶可下达西谷风车庄与日落长栈桥。』",
		},
		{
			"id": "east_winery_vintage_register",
			"kind": "guild_lore",
			"name": "东崖拱廊酒坊年份簿",
			"label": "[E] 翻阅东崖酒坊酿酒年份簿",
			"pos": Vector3(105.0, 12.0, 34.0),
			"radius": 2.6,
			"line": "酒簿写着：『采自西谷梯田的晨风金葡萄在此发酵陈酿，东下石梯即为海关码头与东岬海角堡垒。』",
		},
	]
