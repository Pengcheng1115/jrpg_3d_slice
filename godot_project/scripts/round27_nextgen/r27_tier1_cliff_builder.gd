extends Node3D
class_name R27Tier1CliffBuilder

## Round 27 Next-Gen Tier 1 (+12m Cliffside Mid-Town, Sculpted Stratified Triplanar Cliffs,
## Monumental 7-Arch Stone Viaduct Bridge with Hanging Vines, Twin Round-Tower Crenellated
## West Gatehouse with Conical Slate Turrets, 6 Stilted Hanging Cliff Houses with Roof Dormers,
## Chimneys & Overhead Clotheslines, Curved Multi-Tier Waterfall with GPUParticles3D Spray,
## Central Ceremonial Grand Stairway +12m -> +18m -> +24m, Interactive Windbell Elevator,
## Alpine Conifers, River Boulders, and +24m East Cliff Elevator Skywalk).
## Preserves all R26 walkable decks, colliders, stairs, and clearances verbatim.

const R27Mats := preload("res://scripts/round27_nextgen/r27_hd2d_materials.gd")
const R27Props3D := preload("res://scripts/round27_nextgen/r27_prop_3d_library.gd")

const ELEV_X := 22.0
const ELEV_Z := 46.0
const ELEV_STOPS := [
	{"idx": 0, "y": 0.0,  "label": "0m 河港商业码头",  "exit_pos": Vector3(18.5, 0.0,  46.0)},
	{"idx": 1, "y": 12.0, "label": "+12m 崖壁中城栈道", "exit_pos": Vector3(18.5, 12.0, 46.0)},
	{"idx": 2, "y": 24.0, "label": "+24m 台地拱廊主城", "exit_pos": Vector3(18.5, 24.0, 46.0)},
]
const ELEV_SPEED_MPS := 5.6
const SUN_RAY_DIR := Vector3(0.62, -0.34, -0.71)

var _mats: R27Mats = null
var _root: Node3D = null
var _water_mats: Array[ShaderMaterial] = []
var _godray_mats: Array[ShaderMaterial] = []
var _windbell_pivots: Array[Dictionary] = []
var _lantern_lights: Array[Dictionary] = []
var _anim_t: float = 0.0
var _mist_tex_cache: Texture2D = null

# Mechanical Elevator state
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
var _audit_items: Array[Dictionary] = []


func build(parent: Node3D, mats: R27Mats) -> void:
	_mats = mats
	_clear_state()

	_root = Node3D.new()
	_root.name = "Tier1_CliffMidTownAndElevator"
	parent.add_child(_root)

	_build_terraced_cliff_massif()
	_build_tier1_cliff_decks_and_promenade()
	_build_7arch_viaduct_and_gatehouse()
	_build_6_hanging_cliff_houses()
	_build_cascading_waterfall()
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
	if audit_it:
		_record_audit(l_name, "prop", base_pos, Vector3(0.42, 3.1, 0.42), base_pos.y, g)


func _add_wall_sconce(parent: Node3D, s_name: String, pos: Vector3, energy: float = 1.20, range_m: float = 7.5, phase: float = 0.0) -> void:
	var g := Node3D.new()
	g.name = s_name
	g.position = pos
	parent.add_child(g)
	_mats.add_textured_box(g, "IronBracket", Vector3(0.0, 0.22, 0.0), Vector3(0.42, 0.10, 0.12), "stone_foundation", 1.0, Color(0.28, 0.28, 0.30), false, 2)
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
	var c := _mats.add_textured_box(pivot, "Cord", Vector3(0.0, -0.14, 0.0), Vector3(0.04, 0.28, 0.04), "timber_beam_dark", 2.0, Color.WHITE, false, 2, false)
	var b := _mats.add_textured_box(pivot, "BellBody", Vector3(0.0, -0.34, 0.0), Vector3(0.18, 0.20, 0.18), "wood_oak_furniture", 1.0, Color(1.18, 0.92, 0.44), false, 2, false)
	var t := _mats.add_textured_box(pivot, "Tag", Vector3(0.0, -0.56, 0.0), Vector3(0.09, 0.24, 0.02), "awning_red_cream", 1.0, Color.WHITE, false, 2, false)
	_mats.set_node_cast_shadow(c, false)
	_mats.set_node_cast_shadow(b, false)
	_mats.set_node_cast_shadow(t, false)
	_mats.consolidate_rigid_group(pivot)
	_windbell_pivots.append({"node": pivot, "phase": phase})


func _add_pine_tree(parent: Node3D, p_name: String, base_pos: Vector3, scale_f: float, yaw_deg: float, cluster: bool, tint: Color) -> void:
	var g := (
		R27Props3D.add_3d_pine_cluster(parent, _mats, p_name, base_pos, scale_f, yaw_deg, tint)
		if cluster
		else R27Props3D.add_3d_pine_tall(parent, _mats, p_name, base_pos, scale_f, yaw_deg, tint)
	)
	_record_audit(p_name, "tree", base_pos, Vector3(2.8 * scale_f, 7.8 * scale_f, 2.8 * scale_f), base_pos.y, g)


func _add_cliff_vine(parent: Node3D, v_name: String, pos: Vector3, scale_v: Vector3, yaw_deg: float, tint: Color = Color(0.48, 0.78, 0.38)) -> void:
	R27Props3D.add_3d_cliff_vine(parent, _mats, v_name, pos, scale_v, yaw_deg, tint)


func _add_strata_cliff(parent: Node3D, c_name: String, glb_name: String, pos: Vector3, scale_v: Vector3, yaw_deg: float, cliff_mat: Material) -> void:
	_mats.add_r27_glb_instance(parent, c_name, glb_name, pos, scale_v, yaw_deg, {"_all": cliff_mat}, true, false)


func _build_terraced_cliff_massif() -> void:
	var g := _make_group("Tier1_TerracedSandstoneCliff")
	var cliff_mat := _mats.get_triplanar_cliff_mat(0.60, Color(0.92, 0.90, 0.88), Color(0.66, 0.86, 0.48), 1.6)

	# Recessed Lower Cliff Core + Solid Backing Walls (0m -> +10.6m, Z <= 41.2) sealing ALL gaps behind strata!
	_mats.add_textured_box(g, "LowerCliffCore", Vector3(-1.6, 4.55, 30.6), Vector3(34.8, 12.1, 21.2), "cliff_rock_strata", 6.0, Color(0.88, 0.85, 0.82), true, 2)
	_mats.add_textured_box(g, "LowerCliffWestCore", Vector3(-27.25, 4.55, 30.6), Vector3(16.5, 12.1, 21.2), "cliff_rock_strata", 6.0, Color(0.88, 0.85, 0.82), true, 2)
	_mats.add_textured_box(g, "LowerCliffEastCore", Vector3(32.9, 4.55, 30.6), Vector3(17.2, 12.1, 21.2), "cliff_rock_strata", 6.0, Color(0.88, 0.85, 0.82), true, 2)
	# Grounded 0m -> +11.85m North Mountain Base beneath Tier 2/3 (Z <= 19.8, strictly North of +12m decks!)
	_mats.add_textured_box(g, "MountainBaseCliff_North", Vector3(1.15, 4.925, -23.35), Vector3(72.7, 13.85, 86.3), "cliff_rock_strata", 8.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "LowerCliffWestFlank", Vector3(-27.0, 4.5, 23.0), Vector3(15.2, 13.0, 6.4), "cliff_rock_strata", 6.0, Color.WHITE, true, 2)
	# Solid West Gorge Shoulder (Y_top = 9.0, safely <= 11.15m) supporting West Canyon Pine
	_mats.add_textured_box(g, "WestGorgePineShoulder", Vector3(-38.0, 4.5, 22.8), Vector3(7.6, 9.0, 7.6), "cliff_rock_strata", 5.0, Color.WHITE, true, 2)

	# Sculpted Stratified 0m -> +12m Cliff Modules (STRICT HARD CLAMP: Y_top <= 11.15m!)
	# A. South-facing lower cliff wall beneath +12m Promenade (clear of Elevator Alcove X>=16.0 and West Stair Z>=46.0)
	var lower_south_strata := [
		["cliff_strata_a.glb", Vector3(-28.5, 0.0, 41.4), Vector3(0.75, 0.88, 0.72),  2.0],
		["cliff_strata_b.glb", Vector3(-16.0, 0.0, 41.2), Vector3(0.68, 0.90, 0.70), -2.0],
		["cliff_strata_c.glb", Vector3( -3.8, 0.0, 41.3), Vector3(0.68, 0.89, 0.72),  1.5],
		["cliff_strata_a.glb", Vector3(  8.4, 0.0, 41.1), Vector3(0.68, 0.90, 0.68), -1.5],
		["cliff_strata_b.glb", Vector3( 28.6, 0.0, 41.4), Vector3(0.42, 0.88, 0.66),  2.5],
	]
	for si in range(lower_south_strata.size()):
		var sa := lower_south_strata[si] as Array
		_add_strata_cliff(g, "LowerStrataSouth_%d" % si, str(sa[0]), sa[1] as Vector3, sa[2] as Vector3, float(sa[3]), cliff_mat)

	# B. West Canyon Gorge Cliff Buttresses (yaw=-90 facing West out into canyon river, Y_top = -2.2 + 12*1.08 = 10.76m <= 11.15m!)
	var west_canyon_strata := [
		["cliff_strata_a.glb", Vector3(-35.2, -2.2,  14.0), Vector3(0.88, 1.08, 0.92), -88.0],
		["cliff_strata_b.glb", Vector3(-35.0, -2.2,  -3.5), Vector3(0.95, 1.10, 0.95), -92.0],
		["cliff_strata_c.glb", Vector3(-34.9, -2.2, -21.5), Vector3(0.98, 1.10, 0.95), -87.0],
		["cliff_strata_a.glb", Vector3(-34.6, -2.2, -38.5), Vector3(0.90, 1.08, 0.92), -93.0],
	]
	for wci in range(west_canyon_strata.size()):
		var wc := west_canyon_strata[wci] as Array
		_add_strata_cliff(g, "WestCanyonStrata_%d" % wci, str(wc[0]), wc[1] as Vector3, wc[2] as Vector3, float(wc[3]), cliff_mat)

	# Solid mossy cliff backing behind the multi-tier waterfall (X = 36.2, Y_top = 11.1m lower / 23.6m upper)
	_mats.add_textured_box(g, "WaterfallBackRockLower", Vector3(36.2, 5.55, 48.2), Vector3(6.8, 11.1, 5.2), "water_stone_moss", 4.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "WaterfallBackRockUpper", Vector3(36.2, 17.6, 43.4), Vector3(6.8, 12.0, 4.0), "water_stone_moss", 4.0, Color.WHITE, true, 2)

	# East Waterfall Cliff Flank (east of X=40.2, sealed continuously to UpperStrataFace_4 with ZERO sky gaps!)
	_add_strata_cliff(g, "EastWaterfallFlankLower", "cliff_strata_c.glb", Vector3(43.2, -1.2, 50.0), Vector3(0.75, 0.98, 0.85), -90.0, cliff_mat)
	_add_strata_cliff(g, "EastWaterfallFlankUpper", "cliff_strata_b.glb", Vector3(42.5, 11.8, 33.0), Vector3(1.25, 0.98, 0.88), -90.0, cliff_mat)
	_mats.add_textured_box(g, "EastWaterfallFlankBacking", Vector3(42.6, 17.7, 32.0), Vector3(4.2, 11.8, 25.0), "cliff_rock_strata", 6.0, Color(0.86, 0.83, 0.80), true, 2)

	# Upper Cliff Face (+12m -> +24m) Continuous Recessed Rock Backing (Z <= 19.0, Y <= 23.65m)
	# Eliminates the empty-sky gap behind Skywalk [13.8, 20.5] and Central Stair [-4.0, +4.0] in Showcase 04!
	_mats.add_textured_box(g, "UpperCliffContinuousBacking", Vector3(4.0, 17.72, 15.25), Vector3(79.0, 11.85, 7.5), "cliff_rock_strata", 6.0, Color(0.86, 0.83, 0.80), true, 2)
	_mats.add_textured_box(g, "UpperCliffWallW", Vector3(-19.5, 17.8, 16.4), Vector3(31.0, 11.8, 6.4), "cliff_rock_strata", 6.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "UpperCliffWallE1", Vector3(8.8, 17.8, 16.4), Vector3(10.0, 11.8, 6.4), "cliff_rock_strata", 6.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "UpperCliffWallE2", Vector3(31.5, 17.8, 16.4), Vector3(22.0, 11.8, 6.4), "cliff_rock_strata", 6.0, Color.WHITE, true, 2)

	var upper_strata := [
		["cliff_strata_a.glb", Vector3(-26.5, 11.8, 19.3), Vector3(0.76, 0.98, 0.68),  1.5],
		["cliff_strata_b.glb", Vector3(-11.5, 11.8, 19.3), Vector3(0.75, 0.98, 0.68), -1.5],
		["cliff_strata_c.glb", Vector3(  8.8, 11.8, 19.3), Vector3(0.48, 0.98, 0.68),  2.0],
		["cliff_strata_c.glb", Vector3( 17.0, 11.8, 17.6), Vector3(0.42, 0.98, 0.62),  0.0],
		["cliff_strata_a.glb", Vector3( 26.5, 11.8, 19.3), Vector3(0.62, 0.98, 0.68), -2.0],
		["cliff_strata_b.glb", Vector3( 37.5, 11.8, 19.3), Vector3(0.60, 0.98, 0.68),  1.0],
	]
	for ui in range(upper_strata.size()):
		var ua := upper_strata[ui] as Array
		_add_strata_cliff(g, "UpperStrataFace_%d" % ui, str(ua[0]), ua[1] as Vector3, ua[2] as Vector3, float(ua[3]), cliff_mat)


func _build_tier1_cliff_decks_and_promenade() -> void:
	var g := _make_group("Tier1_CliffPromenadeDecks")

	# Main Tier 1 Mid-Town Deck (Y_top = 12.0, X in [-34.0, +35.0], Z in [20.0, 36.5])
	_mats.add_textured_box(g, "Tier1MidTownDeck", Vector3(0.5, 11.50, 28.25), Vector3(69.0, 1.00, 16.5), "plaza_flagstone", 4.0, Color.WHITE, true, 1)

	# Wide Uninterrupted Cantilevered Cliff Promenade (Y_top = 12.0, X in [-34.0, +20.0], Z in [36.5, 46.0])
	_mats.add_textured_box(g, "Tier1PromenadeMain", Vector3(-7.0, 11.65, 41.25), Vector3(54.0, 0.70, 9.5), "wood_deck_bridge", 4.0, Color.WHITE, true, 1)
	_mats.add_textured_box(g, "Tier1ElevBoardingApron", Vector3(18.0, 11.65, 46.95), Vector3(4.0, 0.70, 1.90), "wood_deck_bridge", 4.0, Color.WHITE, true, 1)
	_mats.add_textured_box(g, "Tier1PromenadeEastNorth", Vector3(27.25, 11.65, 40.25), Vector3(14.5, 0.70, 7.5), "wood_deck_bridge", 4.0, Color.WHITE, true, 1)
	_mats.add_textured_box(g, "Tier1WaterfallOverlookDeck", Vector3(29.25, 11.65, 44.9), Vector3(10.5, 0.70, 1.8), "wood_deck_bridge", 4.0, Color.WHITE, true, 1)

	# Grounded Vertical Stone Buttress Piers supporting +12m Promenade & East Overlook down to 0m Quay / Bedrock
	# (Replaces mid-air diagonal timber struts; strictly flush at Z=44.6..44.8, off all walking lanes!)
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
		_mats.add_textured_box(g, "PromenadePier_%.0f" % sx, Vector3(sx, pier_cy, sz), Vector3(0.88, pier_h, 1.10), "stone_foundation", 4.0, Color.WHITE, true, 2)
		if not to_bed:
			_mats.add_textured_box(g, "PromenadePierBase_%.0f" % sx, Vector3(sx, 0.40, sz), Vector3(1.10, 0.90, 1.30), "water_stone_moss", 3.0, Color.WHITE, true, 2)

	var mid_road := _mats.add_textured_box(g, "Tier1MidTownCobble", Vector3(0.0, 12.006, 39.8), Vector3(64.0, 0.012, 5.0), "cobble_street", 4.0, Color(0.97, 0.95, 0.92), false, 1)
	_mats.set_node_cast_shadow(mid_road, false)
	var gate_road := _mats.add_textured_box(g, "Tier1GateCobble", Vector3(-29.0, 12.006, 33.45), Vector3(10.0, 0.012, 7.7), "cobble_street", 4.0, Color(0.97, 0.95, 0.92), false, 1)
	_mats.set_node_cast_shadow(gate_road, false)
	var house_pave := _mats.add_textured_box(g, "Tier1HouseFlagstone", Vector3(5.0, 12.004, 32.3), Vector3(58.0, 0.008, 7.8), "plaza_flagstone", 4.0, Color(1.03, 1.01, 0.97), false, 1)
	_mats.set_node_cast_shadow(house_pave, false)

	_add_balustrade(g, "Tier1PromRail_S_West", Vector3(-33.8, 12.0, 45.85), Vector3(-20.4, 12.0, 45.85), 1.05)
	_add_balustrade(g, "Tier1PromRail_S_East", Vector3(-15.6, 12.0, 45.85), Vector3(16.15, 12.0, 45.85), 1.05)
	_add_balustrade(g, "Tier1ElevApronRail_W", Vector3(16.15, 12.0, 45.85), Vector3(16.15, 12.0, 47.80), 1.05)
	_add_balustrade(g, "Tier1ElevApronRail_S", Vector3(16.15, 12.0, 47.80), Vector3(19.90, 12.0, 47.80), 1.05)
	_add_balustrade(g, "Tier1PromRail_W", Vector3(-33.8, 12.0, 38.80), Vector3(-33.8, 12.0, 45.85), 1.05)
	_add_balustrade(g, "Tier1EastOverlook_S", Vector3(24.1, 12.0, 45.65), Vector3(34.3, 12.0, 45.65), 1.05)
	_add_balustrade(g, "Tier1EastOverlook_E", Vector3(34.3, 12.0, 36.20), Vector3(34.3, 12.0, 45.65), 1.05)

	_mats.add_arch_opening(g, "WestStairGatewayArch", Vector3(-18.0, 12.0, 45.85), 4.6, 3.6, 0.65, 0.0, "stone_foundation", "timber_beam_dark", 3.5, true)
	R27Props3D.add_3d_windbell_arch_garland(g, _mats, "WestStairArchGarland3D", Vector3(-18.0, 14.45, 46.15), 3.9, 1.15, 0.0)
	_add_lantern(g, "WestStairLampL", Vector3(-20.6, 12.0, 45.55), 1.35, 9.5, 0.3)
	_add_lantern(g, "WestStairLampR", Vector3(-15.4, 12.0, 45.55), 1.35, 9.5, 1.1)

	for lx in [-28.0, -9.0, 4.5, 14.5]:
		_add_lantern(g, "Tier1PromLamp_%.1f" % lx, Vector3(lx, 12.0, 45.55), 1.35, 9.5, lx * 0.25)
	_add_lantern(g, "Tier1PromLamp_33.8", Vector3(33.8, 12.0, 45.20), 1.35, 9.5, 2.4)

	# Alpine Pine Conifers framing Tier 1 Mid-Town nooks & West Gorge shoulder (strictly off walkways!)
	_add_pine_tree(g, "CliffPine_MidTownNW", Vector3(-32.2, 12.0, 21.8), 1.04, 24.0, false, Color(0.42, 0.66, 0.38))
	_add_pine_tree(g, "CliffPine_CentralW",  Vector3(-4.8,  12.0, 22.8), 0.94, -18.0, false, Color(0.46, 0.70, 0.40))
	_add_pine_tree(g, "CliffPine_CentralE",  Vector3(4.8,   12.0, 22.8), 0.92, 42.0, true, Color(0.44, 0.68, 0.40))
	_add_pine_tree(g, "CliffPine_EastNook",  Vector3(32.5,  12.0, 21.8), 1.00, -30.0, false, Color(0.42, 0.65, 0.38))
	_add_pine_tree(g, "CliffPine_EastCorner",Vector3(33.2,  12.0, 32.8), 0.88, 15.0, true, Color(0.48, 0.72, 0.42))
	_add_pine_tree(g, "CliffPine_GorgeShoulder", Vector3(-38.0, 9.0, 22.8), 1.05, 55.0, false, Color(0.42, 0.65, 0.38))

	# Hanging Cliff Vines along Upper & Lower Cliff Retaining Brows (4 here + 6 on 7-Arch Bridge = 10!)
	_add_cliff_vine(g, "CliffBrowVine_0", Vector3(-11.0, 11.10, 44.6), Vector3(1.15, 1.05, 1.0), 0.0)
	_add_cliff_vine(g, "CliffBrowVine_1", Vector3(  2.5, 11.10, 44.6), Vector3(1.05, 0.95, 1.0), 8.0)
	_add_cliff_vine(g, "CliffBrowVine_2", Vector3(-14.5, 23.30, 21.2), Vector3(1.10, 1.15, 1.0), -6.0)
	_add_cliff_vine(g, "CliffBrowVine_3", Vector3( 26.8, 23.30, 21.2), Vector3(1.08, 1.05, 1.0), 5.0)


func _add_balustrade(parent: Node3D, b_name: String, p0: Vector3, p1: Vector3, height: float = 1.05) -> void:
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


func _build_7arch_viaduct_and_gatehouse() -> void:
	var g := _make_group("Tier1_7ArchViaductAndGatehouse")
	var x0 := -92.0
	var x1 := -34.0
	var zc := 32.0
	var w := 6.4
	var n_arches := 7
	var total_span := x1 - x0
	var bay_span := total_span / float(n_arches)

	# Walkable Bridge Deck (Y_top = 12.0) + Cobble Road + Parapets (col_layer = 32)
	_mats.add_textured_box(g, "ViaductRoadDeck", Vector3((x0 + x1) * 0.5, 11.65, zc), Vector3(total_span, 0.70, w), "cobble_street", 4.0, Color.WHITE, true, 1)
	var curb_n := _mats.add_textured_box(g, "ViaductCurbN", Vector3((x0 + x1) * 0.5, 12.03, zc - w * 0.43), Vector3(total_span, 0.06, 0.58), "curb_stone", 3.5, Color.WHITE, false, 1)
	_mats.set_node_cast_shadow(curb_n, false)
	var curb_s := _mats.add_textured_box(g, "ViaductCurbS", Vector3((x0 + x1) * 0.5, 12.03, zc + w * 0.43), Vector3(total_span, 0.06, 0.58), "curb_stone", 3.5, Color.WHITE, false, 1)
	_mats.set_node_cast_shadow(curb_s, false)

	_add_balustrade(g, "ViaductParapetN", Vector3(x0 + 0.2, 12.0, zc - w * 0.46), Vector3(x1 - 0.2, 12.0, zc - w * 0.46), 1.05)
	_add_balustrade(g, "ViaductParapetS", Vector3(x0 + 0.2, 12.0, zc + w * 0.46), Vector3(x1 - 0.2, 12.0, zc + w * 0.46), 1.05)
	_mats.add_textured_box(g, "ViaductWestEndBarrier", Vector3(x0, 12.65, zc), Vector3(0.65, 1.30, w), "stone_foundation", 3.0, Color.WHITE, true, 32)

	# 8 Monumental Stone Piers descending cleanly to Riverbed (-2.9m) + 7 True Semicircular Arches
	var pier_w := 1.88
	var arch_clear := bay_span - pier_w
	var arch_r := arch_clear * 0.5
	var spring_y := 8.10
	for pi in range(n_arches + 1):
		var px := x0 + float(pi) * bay_span
		_mats.add_textured_box(g, "ViaductPier_%d" % pi, Vector3(px, 4.20, zc), Vector3(pier_w, 14.20, w + 0.35), "stone_foundation", 4.5, Color.WHITE, true, 2)
		_mats.add_textured_box(g, "ViaductPierFoot_%d" % pi, Vector3(px, -0.85, zc), Vector3(pier_w + 0.55, 4.10, w + 0.85), "water_stone_moss", 4.0, Color.WHITE, false, 2)
		if pi > 0 and pi < n_arches:
			_add_lantern(g, "ViaductLampN_%d" % pi, Vector3(px, 12.0, zc - w * 0.44), 1.25, 10.0, float(pi) * 0.6, false)
			_add_lantern(g, "ViaductLampS_%d" % pi, Vector3(px, 12.0, zc + w * 0.44), 1.25, 10.0, float(pi) * 0.6 + 1.0, false)
			if pi % 2 == 1:
				_mats.add_textured_box(g, "ViaductPennantPole_%d" % pi, Vector3(px, 13.72, zc + w * 0.48), Vector3(0.10, 1.44, 0.10), "timber_beam_dark", 1.5, Color.WHITE, false, 2)
				R27Props3D.add_3d_pennant_banner(g, _mats, "ViaductPennant3D_%d" % pi, Vector3(px, 13.05, zc + w * 0.50), 0.78, 1.35, 0.0, "crimson_gold", true)

		if pi < n_arches:
			var ax := px + bay_span * 0.5
			var n_vous := 10
			for vi in range(n_vous):
				var t := (float(vi) + 0.5) / float(n_vous)
				var ang := lerpf(0.08, PI - 0.08, t)
				var vx := ax - cos(ang) * (arch_r + 0.16)
				var vy := spring_y + sin(ang) * (arch_r + 0.16)
				var vb := _mats.add_textured_box(g, "ArchVous_%d_%d" % [pi, vi], Vector3(vx, vy, zc), Vector3(0.46, 0.88, w + 0.06), "curb_stone", 2.5, Color(0.96, 0.94, 0.90), false, 2)
				vb.rotation.z = ang - PI * 0.5
			for sgn in [-1.0, 1.0]:
				_mats.add_textured_box(g, "ArchSpandrelLow_%d_%.0f" % [pi, sgn], Vector3(ax + sgn * (arch_r * 0.78), 9.85, zc), Vector3(arch_r * 0.46, 2.90, w - 0.06), "stone_foundation", 4.0, Color.WHITE, false, 2)
				_mats.add_textured_box(g, "ArchSpandrelTop_%d_%.0f" % [pi, sgn], Vector3(ax + sgn * (arch_r * 0.48), 10.90, zc), Vector3(arch_r * 0.60, 0.82, w - 0.06), "stone_foundation", 4.0, Color.WHITE, false, 2)

	# Hanging Vines Draped down 7-Arch Bridge Piers & Spandrels (6 vines here + 4 on cliffs = 10 total!)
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

	# Sculpted River Boulders in West Gorge beside Bridge Piers
	R27Props3D.add_3d_river_boulder(g, _mats, "GorgeBoulder_Pier2", Vector3(-75.2, -2.55, 36.4), Vector3(1.15, 1.25, 1.10), 28.0, true, 0.25)
	R27Props3D.add_3d_river_boulder(g, _mats, "GorgeBoulder_Pier4", Vector3(-59.0, -2.55, 27.4), Vector3(1.10, 1.20, 1.05), -45.0, true, 0.25)
	R27Props3D.add_3d_river_boulder(g, _mats, "GorgeBoulder_Pier5", Vector3(-50.5, -2.45, 37.0), Vector3(0.95, 1.05, 0.95), 62.0, false, 0.25)

	# Twin Round-Tower Crenellated West Gatehouse at (-34.0, 12.0, 32.0):
	# Towers centered at Z = 32.0 +/- 5.45 with radius 2.05m -> clear inner edges at Z = 28.60 & 35.40 (6.80m EXACT clear walkthrough opening!)
	var gp := Vector3(-34.0, 12.0, zc)
	for side_pair in [["N", -1.0], ["S", 1.0]]:
		var sname := str((side_pair as Array)[0])
		var sgn := float((side_pair as Array)[1])
		var tz := sgn * 5.45
		# Grounded cylindrical stone pier descending to riverbed (-2.4m)
		_mats.add_cylinder_pillar(g, "GateButtress_" + sname, gp + Vector3(-0.2, -14.4, tz), 2.15, 14.4, "cliff_rock_strata", 12, 4.5, Color.WHITE, true, 2)
		# Main Round/Octagonal Stone Tower Drum (0..8.4m above +12m deck)
		_mats.add_cylinder_pillar(g, "GateTower_" + sname, gp + Vector3(0.0, 0.0, tz), 2.05, 8.40, "stone_foundation", 12, 4.0, Color.WHITE, true, 2)
		# Projecting Stone Corbel Ring & Recessed Upper Drum
		_mats.add_cylinder_pillar(g, "GateCorbel_" + sname, gp + Vector3(0.0, 8.15, tz), 2.26, 0.55, "curb_stone", 12, 3.0, Color(0.96, 0.94, 0.90), false, 2)
		_mats.add_cylinder_pillar(g, "GateUpperDrum_" + sname, gp + Vector3(0.0, 8.40, tz), 1.85, 1.30, "stone_foundation", 12, 3.0, Color(0.94, 0.92, 0.88), false, 2)
		# 8 Crenellated Stone Merlon Battlements ringing the parapet
		for mi in range(8):
			var ma := float(mi) * TAU / 8.0
			var mx := cos(ma) * 2.08
			var mz := sin(ma) * 2.08
			_mats.add_rotated_textured_box(g, "GateMerlon_%s_%d" % [sname, mi], gp + Vector3(mx, 9.05, tz + mz), Vector3(0.42, 0.72, 0.58), -rad_to_deg(ma), "curb_stone", 2.0, Color(0.98, 0.96, 0.92), false, 2)
		# Conical Slate Turret Roof + Brass Finial Spire
		R27Props3D.add_3d_conical_turret(g, _mats, "GateTurret_" + sname, gp + Vector3(0.0, 9.55, tz), Vector3(1.02, 1.12, 1.02), 0.0, "roof_slate_blue")
		# Warm Iron Tower Sconces on East & West approaches
		_add_wall_sconce(g, "GateSconceE_" + sname, gp + Vector3(2.22, 2.65, tz - sgn * 0.95), 1.25, 8.0, sgn * 0.6)
		_add_wall_sconce(g, "GateSconceW_" + sname, gp + Vector3(-2.22, 2.65, tz - sgn * 0.95), 1.25, 8.0, sgn * 1.3)

	# Elevated Gatehouse Guard Chamber spanning cleanly over the 6.8m clear opening (Y_bottom = 4.6m)
	_mats.add_textured_box(g, "GateBridgeChamber", gp + Vector3(0.0, 6.2, 0.0), Vector3(3.8, 3.2, 7.6), "plaster_timber_cream", 4.0, Color.WHITE, true, 2)
	_mats.add_sloped_roof(g, "GatehouseRoof", gp + Vector3(0.0, 7.8, 0.0), 4.4, 8.2, 2.1, 0.0, "roof_terracotta", 2.0, Color.WHITE, false, false, "plaster_timber_cream")
	_mats.add_panel_box(g, "GatehouseWinE", gp + Vector3(1.92, 6.1, 0.0), Vector3(0.18, 1.65, 2.2), "window_warm_leaded", 2.2, 1.65, Color(1.06, 1.0, 0.92), 0.28, false, 2)
	_mats.add_panel_box(g, "GatehouseWinW", gp + Vector3(-1.92, 6.1, 0.0), Vector3(0.18, 1.65, 2.2), "window_warm_leaded", 2.2, 1.65, Color(1.06, 1.0, 0.92), 0.28, false, 2)
	R27Props3D.add_3d_pennant_banner(g, _mats, "GatehouseBannerN3D", gp + Vector3(2.16, 4.4, -5.45), 0.85, 1.55, -90.0, "crimson_gold", true)
	R27Props3D.add_3d_pennant_banner(g, _mats, "GatehouseBannerS3D", gp + Vector3(2.16, 4.4,  5.45), 0.85, 1.55, -90.0, "crimson_gold", true)
	_add_lantern(g, "GateLantern_E", gp + Vector3(2.55, 0.0, -5.5), 1.45, 9.5, 0.7)
	_add_lantern(g, "GateLantern_ES", gp + Vector3(2.55, 0.0, 4.2), 1.45, 9.5, 1.5)
	_record_audit("bld_west_cliff_gatehouse", "building", gp, Vector3(4.3, 14.2, 15.0), 12.0, g)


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

		_mats.add_textured_box(g, hname + "_Base", hp + Vector3(0.0, 1.35, 0.0), Vector3(hsz.x * 0.94, 2.70, hsz.z * 0.92), "stone_foundation", 4.0, Color.WHITE, true, 2)
		_mats.add_textured_box(g, hname + "_Upper", hp + Vector3(0.0, 4.05, 0.22), Vector3(hsz.x, 2.70, hsz.z), wall_tex, 4.0, Color.WHITE, true, 2)
		_mats.add_sloped_roof(g, hname + "_Roof", hp + Vector3(0.0, 5.40, 0.22), hsz.x + 0.8, hsz.z + 0.8, 2.0, 0.0, roof_tex, 2.0, Color.WHITE, true, false, wall_tex)

		if bool(hs["dormer"]):
			R27Props3D.add_3d_roof_dormer(g, _mats, hname + "_Dormer3D", hp + Vector3(0.3, 5.95, hsz.z * 0.28), 0.0, 0.95, roof_tex, wall_tex)
		if bool(hs["chimney"]):
			var ch_x := -hsz.x * 0.28 if (hi % 2 == 0) else hsz.x * 0.28
			_mats.add_textured_box(g, hname + "_Chimney", hp + Vector3(ch_x, 6.85, -hsz.z * 0.14), Vector3(0.75, 2.6, 0.75), "hearth_brick_stone", 2.5, Color.WHITE, false, 2)
			_mats.add_textured_box(g, hname + "_ChimneyCap", hp + Vector3(ch_x, 8.20, -hsz.z * 0.14), Vector3(0.94, 0.18, 0.94), "curb_stone", 2.0, Color.WHITE, false, 2)

		for sgn_x in [-1.0, 1.0]:
			var stilt := _mats.add_rotated_textured_box(
				g, "%s_Stilt_%.0f" % [hname, sgn_x],
				hp + Vector3(sgn_x * hsz.x * 0.36, 1.85, hsz.z * 0.45),
				Vector3(0.24, 2.6, 0.24), 0.0, "timber_beam_dark", 2.0, Color.WHITE, false, 2
			)
			stilt.rotation_degrees.x = 32.0

		_mats.add_panel_box(g, hname + "_Door", hp + Vector3(-hsz.x * 0.22, 1.15, hsz.z * 0.47), Vector3(1.35, 2.30, 0.16), "door_oak_arched", 1.35, 2.30, Color.WHITE, 0.0, false, 2)
		_mats.add_panel_box(g, hname + "_Win1F", hp + Vector3(hsz.x * 0.20, 1.45, hsz.z * 0.47), Vector3(1.55, 1.35, 0.16), "window_warm_leaded", 1.55, 1.35, Color(1.06, 1.0, 0.92), 0.25, false, 2)
		_mats.add_panel_box(g, hname + "_Bay2F", hp + Vector3(0.0, 4.00, hsz.z * 0.56), Vector3(2.2, 1.65, 0.45), "window_warm_leaded", 2.2, 1.65, Color(1.06, 1.0, 0.92), 0.28, false, 2)
		R27Props3D.add_3d_flower_box(g, _mats, hname + "_Flowers3D", hp + Vector3(0.0, 3.05, hsz.z * 0.56 + 0.14), 1.45, 0.62, 0.0, true)
		_record_audit("bld_" + hname.to_lower(), "building", hp, hsz, 12.0, g)

	# Mid-Town Cliffside Open Tea & Herb Stall
	var tp := Vector3(-18.0, 12.0, 29.2)
	_mats.add_textured_box(g, "CliffTeaCounter", tp + Vector3(0.0, 0.45, 0.0), Vector3(3.4, 0.90, 0.95), "wood_oak_furniture", 2.2, Color.WHITE, true, 2)
	R27Props3D.add_3d_food_feast(g, _mats, "CliffTeaFood3D", tp + Vector3(-0.6, 0.90, 0.0), 0.95, 0.0)
	R27Props3D.add_3d_beer_mugs(g, _mats, "CliffTeaMugs3D", tp + Vector3(0.7, 0.90, 0.0), 0.95, 0.0)
	R27Props3D.add_3d_hanging_herbs(g, _mats, "CliffTeaHerbs3D", tp + Vector3(0.0, 2.35, 0.55), 1.2, 0.85, 0.0)
	var tea_awn := _mats.add_rotated_textured_box(g, "CliffTeaAwning", tp + Vector3(0.0, 3.05, 0.6), Vector3(4.2, 0.08, 1.7), 0.0, "awning_teal_gold", 2.0, Color.WHITE, false, 2, true)
	tea_awn.rotation_degrees.x = 22.0
	_record_audit("stall_cliff_tea", "stall", tp, Vector3(3.6, 3.0, 1.8), 12.0, g)

	# Overhead Clotheslines strung high above walkways (Y >= 17.0m on Cliff houses!)
	R27Props3D.add_3d_clothesline(g, _mats, "CliffClothesline_W", Vector3(-24.2, 17.9, 25.8), Vector3(-15.8, 17.9, 26.8), 0.42, 2702, true)
	R27Props3D.add_3d_clothesline(g, _mats, "CliffClothesline_E", Vector3(22.4, 17.9, 25.8), Vector3(30.4, 17.9, 27.6), 0.42, 2703, true)

	# Overhead Festival 3D Pennant Ropes connecting West Mid-Town houses
	for rz in [29.6, 34.4]:
		_mats.add_textured_box(g, "CliffPennantRopeW_%.1f" % rz, Vector3(-18.0, 16.4, rz), Vector3(22.0, 0.05, 0.05), "timber_beam_dark", 2.0, Color.WHITE, false, 2)
		for bi in range(6):
			var bx := -26.5 + float(bi) * 3.4
			var bstyle := "teal_festival" if (bi % 2 == 1) else "crimson_gold"
			R27Props3D.add_3d_pennant_banner(g, _mats, "CliffPennant3D_%.1f_%d" % [rz, bi], Vector3(bx, 15.10, rz), 0.72, 1.35, 0.0, bstyle, true)
			if bi % 2 == 0:
				_add_hanging_windbell(g, "CliffBell_%.1f_%d" % [rz, bi], Vector3(bx + 1.5, 16.35, rz), float(bi) * 0.9 + rz)


func _build_cascading_waterfall() -> void:
	var g := _make_group("Tier1_MultiTierWaterfall")

	# Upper Spillway Rock Framing (+24m, Y_top = 24.5)
	_mats.add_textured_box(g, "WaterfallUpperChuteL", Vector3(32.8, 22.8, 45.0), Vector3(1.6, 3.4, 5.2), "water_stone_moss", 3.5, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "WaterfallUpperChuteR", Vector3(40.2, 22.8, 45.0), Vector3(2.4, 3.4, 5.2), "water_stone_moss", 3.5, Color.WHITE, true, 2)

	# Sculpted Boulders framing Upper Chute & Mid Splash Basin
	R27Props3D.add_3d_river_boulder(g, _mats, "WaterfallBoulder_UpL", Vector3(32.8, 23.0, 46.8), Vector3(0.72, 0.80, 0.78), 18.0, false, 23.6)
	R27Props3D.add_3d_river_boulder(g, _mats, "WaterfallBoulder_UpR", Vector3(39.8, 23.0, 46.8), Vector3(0.80, 0.88, 0.82), -24.0, false, 23.6)
	R27Props3D.add_3d_river_boulder(g, _mats, "WaterfallBoulder_MidE", Vector3(39.6, 11.4, 50.2), Vector3(0.85, 0.95, 0.85), 44.0, false, 12.4)

	# Alpine Pines seated solidly on Upper Chute Rock Shoulders (Y_top = 24.5)
	_add_pine_tree(g, "CliffPine_WaterfallRimL", Vector3(32.8, 24.5, 43.4), 0.96, 12.0, false, Color(0.42, 0.65, 0.38))
	_add_pine_tree(g, "CliffPine_WaterfallRimR", Vector3(40.3, 24.5, 44.2), 1.12, -26.0, false, Color(0.40, 0.62, 0.36))
	_add_pine_tree(g, "CliffPine_WaterfallRimE", Vector3(40.2, 24.5, 46.5), 0.95, 38.0, true, Color(0.46, 0.68, 0.40))

	# Curved Sculpted Waterfall Sheets (curved_waterfall_sheet.glb: top at Y=0, bottom at Y=-12.5, Z=+2.6)
	var wf_upper_mat := _mats.get_waterfall_mat(1.55)
	_water_mats.append(wf_upper_mat)
	_mats.add_r27_glb_instance(g, "WaterfallUpperSheet", "curved_waterfall_sheet.glb", Vector3(36.2, 23.95, 46.8), Vector3(0.95, 0.96, 1.05), 0.0, {"_all": wf_upper_mat}, false, false)

	# +12m Mid-Cliff Splash Catch Basin with Recessed Floor (Y_top=10.65) for real Beer-Lambert water depth!
	_mats.add_textured_box(g, "WaterfallMidLedgeFloor", Vector3(36.5, 10.15, 49.5), Vector3(7.4, 1.0, 4.4), "water_stone_moss", 4.0, Color(0.55, 0.62, 0.60), true, 2)
	_mats.add_textured_box(g, "WaterfallMidRimW", Vector3(32.9, 11.40, 49.5), Vector3(0.7, 1.5, 4.6), "water_stone_moss", 3.5, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "WaterfallMidRimE", Vector3(40.0, 11.40, 49.5), Vector3(0.8, 1.5, 4.6), "water_stone_moss", 3.5, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "WaterfallMidRimS", Vector3(36.5, 11.35, 51.5), Vector3(7.6, 1.4, 0.7), "water_stone_moss", 3.5, Color.WHITE, true, 2)
	_add_water_quad(g, "WaterfallMidSplashPool", Vector3(36.4, 12.02, 49.5), Vector2(6.4, 3.8), true, Vector2(0.0, 1.0), 26.0, 0.18, 0.94)

	var wf_lower_mat := _mats.get_waterfall_mat(1.62)
	_water_mats.append(wf_lower_mat)
	_mats.add_r27_glb_instance(g, "WaterfallLowerSheet", "curved_waterfall_sheet.glb", Vector3(36.2, 12.05, 51.2), Vector3(1.06, 1.02, 1.15), 0.0, {"_all": wf_lower_mat}, false, false)

	# Real GPUParticles3D Mist & Spray Plume at +12m Catch Basin (amount=24, lifetime=1.8, preprocess=1.5)
	_add_mist_gpu_particles(g, "MidFallBasinMistGPU", Vector3(36.2, 12.35, 49.6), Vector3(2.2, 0.28, 1.4), 24, 0.78, 1.55)


func _build_central_ceremonial_stairs() -> void:
	var g := _make_group("Tier1_CentralCeremonialStairs")
	_mats.add_stair_flight(g, "CeremonialFlight1", Vector3(0.0, 12.0, 35.8), Vector3(0.0, 17.985, 28.2), 5.2, 18, "plaza_flagstone", "stone_foundation", 4.0, true)

	_mats.add_textured_box(g, "CeremonialMidLanding", Vector3(0.0, 14.99, 27.1), Vector3(10.8, 6.0, 2.2), "stone_foundation", 4.0, Color.WHITE, true, 1)
	var mid_pave := _mats.add_textured_box(g, "CeremonialMidPave", Vector3(0.0, 17.995, 27.1), Vector3(10.6, 0.010, 2.08), "plaza_flagstone", 3.5, Color(1.04, 1.02, 0.98), false, 1)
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
		var c1 := _mats.add_textured_box(g, "CeremCheek1_%.0f" % sgn, Vector3(sx, 15.48, 32.0), Vector3(0.46, 1.25, 9.5), "stone_foundation", 3.5, Color.WHITE, true, 32)
		c1.rotation.x = atan2(5.985, 7.6)
		var c2 := _mats.add_textured_box(g, "CeremCheek2_%.0f" % sgn, Vector3(sx, 21.48, 22.9), Vector3(0.46, 1.25, 8.4), "stone_foundation", 3.5, Color.WHITE, true, 32)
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
		_mats.add_textured_box(g, "ElevCornerPlinth_%d" % ci, Vector3(cp.x, 0.35, cp.y), Vector3(0.55, 0.70, 0.55), "stone_foundation", 2.0, Color.WHITE, true, 2)
		_mats.add_textured_box(g, "ElevShaftColumn_%d" % ci, Vector3(cp.x, 14.0, cp.y), Vector3(0.42, 28.0, 0.42), "timber_beam_dark", 4.0, Color.WHITE, true, 2)

	for ry in [6.0, 12.0, 18.0, 24.0, 27.6]:
		_mats.add_textured_box(g, "ElevBraceN_%.0f" % ry, Vector3(ELEV_X, ry, ELEV_Z - 2.15), Vector3(4.3, 0.32, 0.30), "timber_beam_dark", 3.0, Color.WHITE, false, 2)
		_mats.add_textured_box(g, "ElevBraceS_%.0f" % ry, Vector3(ELEV_X, ry, ELEV_Z + 2.15), Vector3(4.3, 0.32, 0.30), "timber_beam_dark", 3.0, Color.WHITE, false, 2)
		_mats.add_textured_box(g, "ElevBraceE_%.0f" % ry, Vector3(ELEV_X + 2.15, ry, ELEV_Z), Vector3(0.30, 0.32, 4.3), "timber_beam_dark", 3.0, Color.WHITE, false, 2)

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
	_elev_body.collision_layer = 1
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

	_mats.add_textured_box(_elev_body, "CarFloor", Vector3(0.0, -0.18, 0.0), Vector3(3.6, 0.36, 3.6), "harbor_wood_pier", 2.5, Color.WHITE, false, 1, false)
	_mats.add_textured_box(_elev_body, "CarTrimN", Vector3(0.0, 0.52, -1.72), Vector3(3.6, 1.04, 0.16), "timber_beam_dark", 2.0, Color.WHITE, true, 32, false)
	_mats.add_textured_box(_elev_body, "CarTrimS", Vector3(0.0, 0.52,  1.72), Vector3(3.6, 1.04, 0.16), "timber_beam_dark", 2.0, Color.WHITE, true, 32, false)
	_mats.add_textured_box(_elev_body, "CarTrimE", Vector3(1.72, 0.52, 0.0), Vector3(0.16, 1.04, 3.6), "timber_beam_dark", 2.0, Color.WHITE, true, 32, false)

	for cx in [-1.66, 1.66]:
		for cz in [-1.66, 1.66]:
			_mats.add_cylinder_pillar(_elev_body, "CarPost_%.1f_%.1f" % [cx, cz], Vector3(cx, 0.0, cz), 0.09, 2.75, "timber_beam_dark", 6, 2.0, Color.WHITE, false, 2, false)
	_mats.add_textured_box(_elev_body, "CarRoofBeam", Vector3(0.0, 2.80, 0.0), Vector3(3.6, 0.18, 3.6), "wood_oak_furniture", 2.5, Color.WHITE, false, 2, false)
	R27Props3D.add_3d_lantern(_elev_body, _mats, "CarLantern3D", Vector3(0.0, 2.16, 0.0), 0.46, 0.56, 1.45, false)

	_mats.add_textured_box(_elev_body, "CarLeverBox", Vector3(1.25, 0.52, -1.25), Vector3(0.45, 1.04, 0.45), "wood_oak_furniture", 1.5, Color.WHITE, true, 2, false)
	R27Props3D.add_3d_elevator_gear(_elev_body, _mats, "CarLeverGear3D", Vector3(1.25, 1.30, -1.25), 0.28, 0.10, 0.0, false)

	_elev_car_gate = Node3D.new()
	_elev_car_gate.name = "CarWestSafetyGate"
	_elev_car_gate.position = Vector3(-1.74, 1.92, 0.0)
	_elev_body.add_child(_elev_car_gate)
	_mats.add_textured_box(_elev_car_gate, "GateBar", Vector3(0.0, 0.39, 0.0), Vector3(0.14, 0.78, 3.2), "wood_oak_furniture", 2.0, Color(1.18, 0.92, 0.44), true, 32, false)
	_mats.consolidate_rigid_group(_elev_body, [_elev_car_gate])

	for si in range(ELEV_STOPS.size()):
		var sd := ELEV_STOPS[si] as Dictionary
		var sy := float(sd["y"])
		var sg := Node3D.new()
		sg.name = "ElevStopGate_%d" % si
		sg.position = Vector3(ELEV_X - 2.02, sy + (2.05 if si == 0 else 0.0), ELEV_Z)
		g.add_child(sg)
		_mats.mark_no_batch(sg)
		_mats.add_textured_box(sg, "StopBar", Vector3(0.0, 0.42, 0.0), Vector3(0.14, 0.84, 3.3), "timber_beam_dark", 2.0, Color.WHITE, true, 32, false)
		_elev_stop_gates.append(sg)

		var cp := Vector3(18.4, sy, 47.35)
		_mats.add_textured_box(g, "ElevCallPost_%d" % si, cp + Vector3(0.0, 0.62, 0.0), Vector3(0.46, 1.24, 0.46), "stone_foundation", 1.8, Color.WHITE, true, 2)
		R27Props3D.add_3d_elevator_gear(g, _mats, "ElevCallGear3D_%d" % si, cp + Vector3(0.0, 1.46, 0.0), 0.30, 0.10, 0.0, true)
		_add_lantern(g, "ElevStopLamp_%d" % si, Vector3(16.55, sy, 47.35), 1.35, 8.5, float(si) * 0.9)
		_record_audit("prop_elev_call_%d" % si, "prop", cp, Vector3(0.48, 1.8, 0.48), sy, g)

	_mats.add_textured_box(g, "EastElevatorSkywalkDeck", Vector3(17.0, 23.65, 33.9), Vector3(6.0, 0.70, 28.2), "wood_deck_bridge", 4.0, Color.WHITE, true, 1)
	var sky_pave := _mats.add_textured_box(g, "EastElevatorSkywalkCurb", Vector3(17.0, 24.01, 33.9), Vector3(4.6, 0.02, 27.6), "plaza_flagstone", 3.5, Color(1.02, 1.0, 0.96), false, 1)
	_mats.set_node_cast_shadow(sky_pave, false)

	for px in [14.35, 19.65]:
		_mats.add_textured_box(g, "SkywalkPierN_%.0f" % px, Vector3(px, 17.65, 21.0), Vector3(0.55, 11.3, 0.55), "stone_foundation", 4.0, Color.WHITE, true, 2)
		if px < 17.0:
			_mats.add_textured_box(g, "SkywalkPierS_%.0f" % px, Vector3(px, 11.65, 47.7), Vector3(0.55, 23.3, 0.55), "stone_foundation", 4.0, Color.WHITE, true, 2)
		else:
			_mats.add_textured_box(g, "SkywalkPierS_%.0f" % px, Vector3(px, 17.65, 47.7), Vector3(0.55, 11.3, 0.55), "stone_foundation", 4.0, Color.WHITE, true, 2)
		_mats.add_textured_box(g, "SkywalkGirder_%.0f" % px, Vector3(px, 22.95, 34.35), Vector3(0.38, 0.70, 26.7), "timber_beam_dark", 3.5, Color.WHITE, false, 2)
		var br_n := _mats.add_rotated_textured_box(g, "SkywalkTrussN_%.0f" % px, Vector3(px, 21.85, 23.2), Vector3(0.30, 0.30, 5.2), 0.0, "timber_beam_dark", 2.5, Color.WHITE, false, 2)
		br_n.rotation_degrees.x = -34.0
		var br_s := _mats.add_rotated_textured_box(g, "SkywalkTrussS_%.0f" % px, Vector3(px, 21.85, 45.5), Vector3(0.30, 0.30, 5.2), 0.0, "timber_beam_dark", 2.5, Color.WHITE, false, 2)
		br_s.rotation_degrees.x = 34.0
		for tz in [29.0, 35.0, 41.0]:
			var br_a := _mats.add_rotated_textured_box(g, "SkywalkTrussV1_%.0f_%.0f" % [px, tz], Vector3(px, 22.05, tz - 1.2), Vector3(0.24, 0.24, 3.0), 0.0, "timber_beam_dark", 2.0, Color.WHITE, false, 2)
			br_a.rotation_degrees.x = -38.0
			var br_b := _mats.add_rotated_textured_box(g, "SkywalkTrussV2_%.0f_%.0f" % [px, tz], Vector3(px, 22.05, tz + 1.2), Vector3(0.24, 0.24, 3.0), 0.0, "timber_beam_dark", 2.0, Color.WHITE, false, 2)
			br_b.rotation_degrees.x = 38.0

	_add_balustrade(g, "SkywalkRail_W", Vector3(14.15, 24.0, 20.0), Vector3(14.15, 24.0, 47.85), 1.05)
	_add_balustrade(g, "SkywalkRail_S", Vector3(14.15, 24.0, 47.85), Vector3(19.85, 24.0, 47.85), 1.05)
	_add_balustrade(g, "SkywalkRail_E", Vector3(19.85, 24.0, 20.0), Vector3(19.85, 24.0, 44.05), 1.05)

	for az in [25.0, 33.0, 41.0]:
		_mats.add_textured_box(g, "SkywalkArchPostW_%.0f" % az, Vector3(14.25, 25.60, az), Vector3(0.28, 3.20, 0.28), "timber_beam_dark", 2.5, Color.WHITE, true, 2)
		_mats.add_textured_box(g, "SkywalkArchPostE_%.0f" % az, Vector3(19.75, 25.60, az), Vector3(0.28, 3.20, 0.28), "timber_beam_dark", 2.5, Color.WHITE, true, 2)
		_mats.add_textured_box(g, "SkywalkArchBeam_%.0f" % az, Vector3(17.00, 27.20, az), Vector3(6.10, 0.28, 0.32), "timber_beam_dark", 2.5, Color.WHITE, false, 2)
		for ksgn in [-1.0, 1.0]:
			var kb := _mats.add_rotated_textured_box(g, "SkywalkArchKnee_%.0f_%.0f" % [az, ksgn], Vector3(17.0 + ksgn * 2.25, 26.72, az), Vector3(0.95, 0.20, 0.22), 0.0, "timber_beam_dark", 1.8, Color.WHITE, false, 2)
			kb.rotation_degrees.z = ksgn * 40.0
		R27Props3D.add_3d_windbell_arch_garland(g, _mats, "SkywalkGarland3D_%.0f" % az, Vector3(17.0, 25.95, az + 0.16), 5.0, 1.15, 0.0)
		_add_hanging_windbell(g, "SkywalkBell_%.0f" % az, Vector3(17.0, 27.06, az), az * 0.3)
		_add_lantern(g, "SkywalkLamp_%.0f" % az, Vector3(14.55, 24.0, az + 2.2), 1.35, 9.0, az * 0.2)


func _build_tier1_godrays() -> void:
	var g := _make_group("Tier1_CliffGodRays")
	var dir := SUN_RAY_DIR.normalized()
	var mi := _mats.add_godray_beam(g, "GodRay_ViaductGatehouse", Vector3(-56.0, 32.0, 48.0), 34.0, 2.2, 6.2, dir, 0.15)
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
			"line": "七孔古石桥通往西境麦田大道，今天商旅安稳，崖壁中城和瀑布栈道也一切平安！",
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
			"line": "站在七孔石桥中央往下看，绿金色的峡谷河水、0m 河港水车和整座四层山城尽收眼底！",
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
			"line": "瀑布从 +24m 东侧广场轰鸣而下，溅起的水雾在夕阳里像金碎玉一样亮！",
		},
	]
