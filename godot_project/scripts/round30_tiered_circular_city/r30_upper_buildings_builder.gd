extends Node
class_name R30UpperBuildingsBuilder

## Round 30 Concentric Tiered Mountain Capital — Upper-Ring (+18.0m) & Summit Crown (+24.0m)
## Flagship Enterable Buildings Builder.
## Builds the 3 monumental upper/crown halls via R30BuildingKit (completing 7/7 = 100% enterable):
##   5. guild_hall      — 冒险者总行会与王都图书馆 (+45, +18, +16), 24.0 x 7.2 x 16.0m
##   6. mayor_manor     — 镇长莫里斯议事官邸 (-45, +18, +12), 20.0 x 6.2 x 15.0m
##   7. windbell_chapel — 晨风大圣堂 (0, +24, -7.5), 24.0 x 8.4 x 16.0m

const R27Props3D := preload("res://scripts/round27_nextgen/r27_prop_3d_library.gd")

const LAYER_WALKABLE := 1
const LAYER_SOLID := 2
const LAYER_GUARDRAIL := 32

var _mats: R30Materials = null
var _root: Node3D = null
var _contract: Dictionary = {}

var _buildings: Array[Dictionary] = []
var _swaying_bells: Array[Dictionary] = []
var _pulsing_flames: Array[Dictionary] = []
var _extra_flicker_lights: Array[Dictionary] = []
var _godray_mats: Array[ShaderMaterial] = []
var _rotating_globes: Array[Node3D] = []

var _npc_anchors: Array[Dictionary] = []
var _shop_anchors: Array[Dictionary] = []
var _interact_anchors: Array[Dictionary] = []
var _audit_items: Array[Dictionary] = []

var _anim_t: float = 0.0
var _last_active_bid: String = ""


func build(world_root: Node3D, mats: R30Materials, contract: Dictionary) -> void:
	_mats = mats
	_contract = contract
	_clear_state()

	_root = Node3D.new()
	_root.name = "R30UpperBuildings"
	world_root.add_child(_root)

	var contract_map: Dictionary = _index_contract_buildings(contract)

	_build_guild_hall(contract_map)
	_build_mayor_manor(contract_map)
	_build_windbell_chapel(contract_map)


func _clear_state() -> void:
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null
	_buildings.clear()
	_swaying_bells.clear()
	_pulsing_flames.clear()
	_extra_flicker_lights.clear()
	_godray_mats.clear()
	_rotating_globes.clear()
	_npc_anchors.clear()
	_shop_anchors.clear()
	_interact_anchors.clear()
	_audit_items.clear()
	_anim_t = 0.0
	_last_active_bid = ""


func step_animations(dt: float) -> void:
	var step_dt: float = clampf(dt, 0.0, 0.1)
	_anim_t += step_dt

	for sb: Dictionary in _swaying_bells:
		var piv: Node3D = sb.get("node", null) as Node3D
		if piv != null and is_instance_valid(piv):
			var ph: float = float(sb.get("phase", 0.0))
			var amp: float = float(sb.get("amp", 0.11))
			piv.rotation.z = sin(_anim_t * 2.1 + ph) * amp
			piv.rotation.x = cos(_anim_t * 1.65 + ph * 1.3) * (amp * 0.55)

	for pf: Dictionary in _pulsing_flames:
		var fn: Node3D = pf.get("node", null) as Node3D
		if fn != null and is_instance_valid(fn):
			var ph: float = float(pf.get("phase", 0.0))
			fn.scale = Vector3(
				1.0 + 0.06 * sin(_anim_t * 8.5 + ph),
				0.92 + 0.14 * sin(_anim_t * 12.0 + ph * 0.8),
				1.0 + 0.06 * cos(_anim_t * 9.5 + ph)
			)

	for fl: Dictionary in _extra_flicker_lights:
		var ol: OmniLight3D = fl.get("light", null) as OmniLight3D
		if ol != null and is_instance_valid(ol):
			var base_e: float = float(fl.get("base", 1.8))
			var ph: float = float(fl.get("phase", 0.0))
			ol.light_energy = base_e * (0.94 + 0.06 * sin(_anim_t * 5.0 + ph))

	for gm: ShaderMaterial in _godray_mats:
		if gm != null:
			gm.set_shader_parameter("u_anim_time", _anim_t)

	for gn: Node3D in _rotating_globes:
		if gn != null and is_instance_valid(gn):
			gn.rotation_degrees.y = wrapf(gn.rotation_degrees.y + step_dt * 12.0, 0.0, 360.0)


func get_buildings() -> Array[Dictionary]:
	return _buildings.duplicate()


func update_buildings_state(
	player_pos: Vector3,
	party_pos: Array[Vector3],
	cam_pos: Vector3,
	dt: float
) -> Dictionary:
	var active_st: Dictionary = {}
	var max_blend: float = 0.0
	var any_door: bool = false
	var last_title: String = ""

	for b: Dictionary in _buildings:
		var st: Dictionary = R30BuildingKit.update_building_state(b, player_pos, party_pos, cam_pos, dt)
		var bl: float = float(st.get("indoor_blend", 0.0))
		if bl > max_blend:
			max_blend = bl
		if bool(st.get("any_near_door", false)):
			any_door = true
		if bool(st.get("in_seamless_interior", false)):
			active_st = st
			_last_active_bid = str(st.get("building_id", ""))
		elif str(b.get("id", "")) == _last_active_bid and bl > 0.01:
			last_title = str(b.get("name_zh", ""))

	if not active_st.is_empty():
		return active_st

	return {
		"in_seamless_interior": false,
		"building_id": "",
		"room_title": last_title,
		"floor_idx": 0,
		"recommended_cam_dist": 9.8,
		"recommended_cam_pitch": -21.0,
		"recommended_cam_fov": 38.0,
		"indoor_blend": max_blend,
		"any_near_door": any_door,
		"active_cam_blocker_rid": RID(),
	}


func get_camera_exclude_rids() -> Array[RID]:
	var out: Array[RID] = []
	for b: Dictionary in _buildings:
		var cb: Variant = b.get("cam_blocker_body", null)
		if cb is CollisionObject3D and is_instance_valid(cb):
			out.append((cb as CollisionObject3D).get_rid())
	return out


func get_npc_anchors() -> Array[Dictionary]:
	return _npc_anchors.duplicate(true)


func get_shop_anchors() -> Array[Dictionary]:
	return _shop_anchors.duplicate(true)


func get_interact_anchors() -> Array[Dictionary]:
	return _interact_anchors.duplicate(true)


func get_audit_items() -> Array[Dictionary]:
	return _audit_items.duplicate(true)


# ---------------------------------------------------------------------------
# Shared Helpers (Contract Parsing, Local Transforms, Colliders & Decor)
# ---------------------------------------------------------------------------
func _index_contract_buildings(contract: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var raw_arr: Variant = contract.get("buildings", [])
	if raw_arr is Array:
		var arr: Array = raw_arr as Array
		for item: Variant in arr:
			if item is Dictionary:
				var d: Dictionary = item as Dictionary
				var bid: String = str(d.get("id", ""))
				if not bid.is_empty():
					out[bid] = d
	return out


func _build_cfg(contract_map: Dictionary, bid: String, defaults: Dictionary) -> Dictionary:
	var cfg: Dictionary = defaults.duplicate(true)
	if contract_map.has(bid):
		var c: Dictionary = contract_map[bid] as Dictionary
		if c.has("name_zh"):
			cfg["name_zh"] = str(c["name_zh"])
		if c.has("center"):
			var ca: Array = c["center"] as Array
			if ca.size() >= 3:
				cfg["center"] = Vector3(float(ca[0]), float(ca[1]), float(ca[2]))
		if c.has("face_target_xz"):
			var fa: Array = c["face_target_xz"] as Array
			if fa.size() >= 2:
				cfg["face_target_xz"] = Vector2(float(fa[0]), float(fa[1]))
		if c.has("size"):
			var sa: Array = c["size"] as Array
			if sa.size() >= 3:
				cfg["width"] = float(sa[0])
				cfg["wall_h"] = float(sa[1])
				cfg["depth"] = float(sa[2])
		if c.has("door_style"):
			cfg["door_style"] = str(c["door_style"])
		if c.has("door_width"):
			cfg["door_width"] = float(c["door_width"])
		if c.has("door_height"):
			cfg["door_height"] = float(c["door_height"])
		if c.has("cam_dist"):
			cfg["cam_dist"] = float(c["cam_dist"])
		if c.has("cam_pitch_deg"):
			cfg["cam_pitch_deg"] = float(c["cam_pitch_deg"])
		if c.has("cam_fov"):
			cfg["cam_fov"] = float(c["cam_fov"])
	return cfg


func _create_and_register(cfg: Dictionary) -> Dictionary:
	var b: Dictionary = R30BuildingKit.create_building(_root, _mats, cfg)
	b["size"] = Vector3(float(b["width"]), float(b["wall_h"]), float(b["depth"]))
	b["center"] = b["center_world"] as Vector3
	b["ground_center"] = b["ground_center_world"] as Vector3
	b["floor_y"] = float((b["center_world"] as Vector3).y)
	_buildings.append(b)
	_record_building_audit(b)
	return b


func _local_to_world(b: Dictionary, local_pos: Vector3) -> Vector3:
	var fn: Callable = b["local_to_world"] as Callable
	return fn.call(local_pos) as Vector3


func _local_yaw_to_world(b: Dictionary, local_yaw_deg: float) -> float:
	return wrapf(float(b["yaw_deg"]) + local_yaw_deg, -180.0, 180.0)


func _bldg_floor_y(b: Dictionary) -> float:
	return float((b["center_world"] as Vector3).y)


func _record_building_audit(b: Dictionary) -> void:
	var fy: float = _bldg_floor_y(b)
	_audit_items.append({
		"id": "bld_" + str(b["id"]),
		"category": "building",
		"pos": b["center_world"] as Vector3,
		"size": b["size"] as Vector3,
		"floor_y": fy,
		"yaw": float(b["yaw_deg"]),
		"node": b["root"] as Node3D,
	})


func _record_audit_local(
	b: Dictionary,
	id_str: String,
	cat: String,
	local_base: Vector3,
	size: Vector3,
	floor_world_y: float = -9999.0
) -> void:
	var fy: float = _bldg_floor_y(b) if floor_world_y < -5000.0 else floor_world_y
	_audit_items.append({
		"id": id_str,
		"category": cat,
		"pos": _local_to_world(b, local_base),
		"size": size,
		"floor_y": fy,
		"yaw": float(b["yaw_deg"]),
		"node": b["root"] as Node3D,
	})


func _add_solid_box_col(
	b: Dictionary,
	cname: String,
	local_center: Vector3,
	size: Vector3,
	rot_deg: Vector3 = Vector3.ZERO
) -> void:
	var solid_body: StaticBody3D = b["persistent_solid_body"] as StaticBody3D
	R30BuildingKit._add_col_shape(solid_body, cname, local_center, size, rot_deg)


func _add_solid_cyl_col(
	b: Dictionary,
	cname: String,
	local_center: Vector3,
	radius: float,
	height: float,
	rot_deg: Vector3 = Vector3.ZERO
) -> void:
	var solid_body: StaticBody3D = b["persistent_solid_body"] as StaticBody3D
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.name = cname
	var cy: CylinderShape3D = CylinderShape3D.new()
	cy.radius = maxf(0.04, radius)
	cy.height = maxf(0.04, height)
	cs.shape = cy
	cs.position = local_center
	cs.rotation_degrees = rot_deg
	solid_body.add_child(cs)


func _add_collided_potted_plant(
	b: Dictionary,
	pname: String,
	local_base: Vector3,
	scale_m: float = 0.96,
	yaw_deg: float = 0.0
) -> void:
	var int_root: Node3D = b["interior_root"] as Node3D
	R27Props3D.add_3d_potted_plant(int_root, _mats, pname, local_base, scale_m, yaw_deg)
	_add_solid_cyl_col(b, pname + "_Col", local_base + Vector3(0.0, 0.44 * scale_m, 0.0), 0.38 * scale_m, 0.88 * scale_m)


func _add_cutaway_box(
	parent: Node3D,
	bname: String,
	local_center: Vector3,
	size: Vector3,
	tex_key: String,
	tile_m: float,
	tint: Color,
	rot_y_deg: float
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = bname
	var m: ShaderMaterial = _mats.get_cutaway_world_mat(tex_key, Vector2.ONE, tint, false, 0.0)
	mi.mesh = _mats._build_uv_box_mesh(size, maxf(0.25, tile_m), maxf(0.25, tile_m), m)
	mi.position = local_center
	mi.rotation_degrees.y = rot_y_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	_mats.mark_no_batch(mi)
	return mi


func _add_wall_banner(
	b: Dictionary,
	wall_side: String,
	bname: String,
	local_base: Vector3,
	width_m: float,
	height_m: float,
	yaw_deg: float,
	color_style: String
) -> void:
	var wgroups: Dictionary = b["wall_groups"] as Dictionary
	var wg: Node3D = wgroups[wall_side] as Node3D
	var bn: Node3D = R30BuildingKit.add_pennant_banner(
		wg, _mats, bname, local_base, width_m, height_m, yaw_deg, color_style, false
	)
	_mats.mark_no_batch(bn)


func _add_wall_shield_on_wall(
	b: Dictionary,
	wall_side: String,
	sname: String,
	local_base: Vector3,
	width_m: float,
	height_m: float,
	yaw_deg: float
) -> void:
	var wgroups: Dictionary = b["wall_groups"] as Dictionary
	var wg: Node3D = wgroups[wall_side] as Node3D
	var sh: Node3D = R30BuildingKit.add_wall_shield(
		wg, _mats, sname, local_base, width_m, height_m, yaw_deg, false
	)
	_mats.mark_no_batch(sh)


func _add_wall_sconce(
	b: Dictionary,
	wall_side: String,
	sname: String,
	local_pos: Vector3,
	yaw_deg: float,
	light_energy: float = 1.65,
	light_range: float = 9.5
) -> void:
	var wgroups: Dictionary = b["wall_groups"] as Dictionary
	var wg: Node3D = wgroups[wall_side] as Node3D
	var sc_root: Node3D = Node3D.new()
	sc_root.name = sname
	sc_root.position = local_pos
	sc_root.rotation_degrees.y = yaw_deg
	wg.add_child(sc_root)
	_mats.mark_no_batch(sc_root)

	# Wall bracket mounted strictly clear of cutaway wall (+Z forward into room)
	_add_cutaway_box(sc_root, "BracketPlate", Vector3(0.0, 0.0, 0.04), Vector3(0.18, 0.34, 0.06), "timber_beam_dark", 0.8, Color.WHITE, 0.0)
	_add_cutaway_box(sc_root, "BracketArm", Vector3(0.0, 0.14, 0.22), Vector3(0.07, 0.07, 0.30), "timber_beam_dark", 0.8, Color(0.32, 0.30, 0.28), 0.0)
	R27Props3D.add_3d_lantern(sc_root, _mats, "SconceLantern", Vector3(0.0, -0.34, 0.34), 0.38, 0.46, 1.65, false)

	var ol: OmniLight3D = OmniLight3D.new()
	ol.name = sname + "_Omni"
	ol.position = Vector3(0.0, -0.10, 0.62)
	ol.light_color = Color("#FFC978")
	ol.light_energy = light_energy
	ol.omni_range = light_range
	ol.omni_attenuation = 1.30
	ol.shadow_enabled = false
	sc_root.add_child(ol)
	_extra_flicker_lights.append({"light": ol, "base": light_energy, "phase": local_pos.x * 0.6 + local_pos.z * 0.4})


func _attach_windbell_pendulum(
	parent: Node3D,
	bname: String,
	pivot_pos: Vector3,
	scale_f: float,
	phase: float,
	chime_tint: Color
) -> void:
	var piv: Node3D = Node3D.new()
	piv.name = bname
	piv.position = pivot_pos
	parent.add_child(piv)
	_mats.mark_no_batch(piv)

	var s: float = scale_f
	var brass: Color = Color(1.28, 1.04, 0.50)
	R27Props3D._add_rot_box(piv, _mats, "BellCord", Vector3(0.0, -0.14 * s, 0.0), Vector3(0.035, 0.28 * s, 0.035), Vector3.ZERO, "timber_beam_dark", 0.6, Color.WHITE, 0.0, false, false)
	R27Props3D._add_rot_box(piv, _mats, "BellDome", Vector3(0.0, -0.34 * s, 0.0), Vector3(0.24 * s, 0.14 * s, 0.24 * s), Vector3.ZERO, "wood_oak_furniture", 0.6, brass, 0.20, false, false)
	R27Props3D._add_rot_box(piv, _mats, "BellSkirt", Vector3(0.0, -0.47 * s, 0.0), Vector3(0.30 * s, 0.12 * s, 0.30 * s), Vector3.ZERO, "wood_oak_furniture", 0.6, brass, 0.22, false, false)
	R27Props3D._add_rot_box(piv, _mats, "BellOrb", Vector3(0.0, -0.60 * s, 0.0), Vector3(0.11 * s, 0.14 * s, 0.11 * s), Vector3.ZERO, "plaster_timber_cream", 0.5, chime_tint, 0.95, false, false)
	R27Props3D._add_rot_box(piv, _mats, "BellTag", Vector3(0.0, -0.82 * s, 0.0), Vector3(0.10 * s, 0.28 * s, 0.025), Vector3.ZERO, "awning_blue_cream", 0.6, Color.WHITE, 0.0, false, false)

	_swaying_bells.append({"node": piv, "phase": phase, "amp": 0.11})


func _add_pillar_windbell_bracket(
	b: Dictionary,
	bname: String,
	pillar_base: Vector3,
	arm_y: float,
	bracket_yaw_deg: float,
	reach_m: float,
	scale_f: float,
	phase: float,
	chime_tint: Color
) -> void:
	## Forged-brass cantilever bracket anchored via twin collar bands onto a stone nave pillar shaft (r=0.34m).
	var int_root: Node3D = b["interior_root"] as Node3D
	var mount_root: Node3D = Node3D.new()
	mount_root.name = bname + "_Mount"
	mount_root.position = pillar_base + Vector3(0.0, arm_y, 0.0)
	mount_root.rotation_degrees.y = bracket_yaw_deg
	int_root.add_child(mount_root)
	_mats.mark_no_batch(mount_root)

	var dark_brass: Color = Color(0.76, 0.60, 0.30)
	var forged_brass: Color = Color(1.06, 0.84, 0.42)
	var bright_brass: Color = Color(1.26, 1.02, 0.48)

	_mats.add_cylinder_pillar(mount_root, bname + "_UpperCollar", Vector3(0.0, -0.10, 0.0), 0.375, 0.20, "wood_oak_furniture", 12, 1.0, dark_brass, false, LAYER_SOLID, false)
	_mats.add_cylinder_pillar(mount_root, bname + "_LowerCollar", Vector3(0.0, -0.87, 0.0), 0.375, 0.18, "wood_oak_furniture", 12, 1.0, dark_brass, false, LAYER_SOLID, false)

	var arm_start: float = 0.30
	var arm_end: float = reach_m + 0.10
	var arm_len: float = arm_end - arm_start
	R27Props3D._add_rot_box(mount_root, _mats, bname + "_Arm", Vector3(0.0, 0.0, (arm_start + arm_end) * 0.5), Vector3(0.11, 0.11, arm_len), Vector3.ZERO, "wood_oak_furniture", 0.8, forged_brass, 0.0, true, false)

	var brace_p0: Vector3 = Vector3(0.0, -0.78, 0.31)
	var brace_p1: Vector3 = Vector3(0.0, -0.01, reach_m - 0.12)
	var brace_delta: Vector3 = brace_p1 - brace_p0
	var brace_len: float = brace_delta.length() + 0.08
	var brace_pitch_deg: float = rad_to_deg(atan2(brace_delta.z, brace_delta.y))
	R27Props3D._add_rot_box(mount_root, _mats, bname + "_Brace", (brace_p0 + brace_p1) * 0.5, Vector3(0.07, brace_len, 0.07), Vector3(brace_pitch_deg, 0.0, 0.0), "wood_oak_furniture", 0.8, forged_brass, 0.0, true, false)

	R27Props3D._add_rot_box(mount_root, _mats, bname + "_TipBoss", Vector3(0.0, 0.04, reach_m), Vector3(0.17, 0.20, 0.16), Vector3.ZERO, "wood_oak_furniture", 0.8, bright_brass, 0.08, true, false)
	R27Props3D._add_rot_box(mount_root, _mats, bname + "_TipFinial", Vector3(0.0, 0.20, reach_m), Vector3(0.10, 0.16, 0.10), Vector3(0.0, 45.0, 0.0), "wood_oak_furniture", 0.6, bright_brass, 0.14, true, false)
	R27Props3D._add_rot_box(mount_root, _mats, bname + "_Hook", Vector3(0.0, -0.095, reach_m), Vector3(0.07, 0.07, 0.07), Vector3(0.0, 45.0, 0.0), "wood_oak_furniture", 0.6, bright_brass, 0.12, false, false)

	_attach_windbell_pendulum(mount_root, bname, Vector3(0.0, -0.10, reach_m), scale_f, phase, chime_tint)


func _add_gable_timber_trim(
	b: Dictionary,
	width_m: float,
	depth_m: float,
	wall_h: float,
	roof_h: float
) -> void:
	## Half-timber dark-oak truss beams attached to roof_grp on +/-X gables (stepped X depth for ZF2 = 0).
	var roof_grp: Node3D = (b["wall_groups"] as Dictionary)["roof"] as Node3D
	var hx: float = (width_m + 1.10) * 0.5
	var hz: float = (depth_m + 1.10) * 0.5
	var base_y: float = wall_h + 0.04
	var max_z_tie: float = hz * (1.0 - 0.28 / roof_h)
	var y_collar: float = base_y + roof_h * 0.54
	var col_hz: float = hz * (1.0 - (y_collar + 0.10 - base_y) / roof_h) - 0.10
	var z_s1: float = hz * 0.36
	var top_s1: float = base_y + roof_h * (1.0 - (z_s1 + 0.09) / hz) - 0.14
	var z_s2: float = hz * 0.66
	var top_s2: float = base_y + roof_h * (1.0 - (z_s2 + 0.09) / hz) - 0.14
	var top_king: float = base_y + roof_h - 0.18
	var y_stud_bot: float = wall_h + 0.06

	for sgn_xv: float in [-1.0, 1.0]:
		var sgn_x: float = sgn_xv
		var tag: String = "W" if sgn_x < 0.0 else "E"
		var hx_beam: float = sgn_x * (hx + 0.025)
		var hx_post: float = sgn_x * (hx - 0.0175)
		_add_cutaway_box(roof_grp, "GableTieBeam_%s" % tag, Vector3(hx_beam, wall_h + 0.17, 0.0), Vector3(0.16, 0.18, max_z_tie * 2.0), "timber_beam_dark", 3.0, Color.WHITE, 0.0)
		_add_cutaway_box(roof_grp, "GableCollarBeam_%s" % tag, Vector3(hx_beam, y_collar, 0.0), Vector3(0.16, 0.16, col_hz * 2.0), "timber_beam_dark", 2.8, Color.WHITE, 0.0)
		_add_cutaway_box(roof_grp, "GableKingPost_%s" % tag, Vector3(hx_post, (y_stud_bot + top_king) * 0.5, 0.0), Vector3(0.115, top_king - y_stud_bot, 0.18), "timber_beam_dark", 2.5, Color.WHITE, 0.0)
		for sz_sgn_v: float in [-1.0, 1.0]:
			var sz_sgn: float = sz_sgn_v
			var z_tag: String = "N" if sz_sgn < 0.0 else "S"
			_add_cutaway_box(roof_grp, "GableStudIn_%s_%s" % [tag, z_tag], Vector3(hx_post, (y_stud_bot + top_s1) * 0.5, sz_sgn * z_s1), Vector3(0.115, top_s1 - y_stud_bot, 0.16), "timber_beam_dark", 2.5, Color.WHITE, 0.0)
			_add_cutaway_box(roof_grp, "GableStudOut_%s_%s" % [tag, z_tag], Vector3(hx_post, (y_stud_bot + top_s2) * 0.5, sz_sgn * z_s2), Vector3(0.115, top_s2 - y_stud_bot, 0.16), "timber_beam_dark", 2.5, Color.WHITE, 0.0)


func _add_flicker_omni(
	parent: Node3D,
	lname: String,
	pos: Vector3,
	col: Color,
	energy: float,
	range_m: float,
	phase: float
) -> OmniLight3D:
	var ol: OmniLight3D = OmniLight3D.new()
	ol.name = lname
	ol.position = pos
	ol.light_color = col
	ol.light_energy = energy
	ol.omni_range = range_m
	ol.omni_attenuation = 1.25
	ol.shadow_enabled = false
	parent.add_child(ol)
	_extra_flicker_lights.append({"light": ol, "base": energy, "phase": phase})
	return ol


func _add_hearth_with_pulse(
	b: Dictionary,
	hname: String,
	local_base: Vector3,
	yaw_deg: float,
	scale_f: float
) -> void:
	R30BuildingKit.add_hearth_fireplace(b, _mats, hname, local_base, yaw_deg, scale_f)
	var int_root: Node3D = b["interior_root"] as Node3D
	var hearth_n: Node = int_root.get_node_or_null(hname)
	if hearth_n != null:
		var fire_n: Node = hearth_n.get_node_or_null("HearthFire3D")
		if fire_n != null:
			var plumes: Node3D = fire_n.get_node_or_null("FlamePlumes3D") as Node3D
			if plumes != null:
				_pulsing_flames.append({"node": plumes, "phase": local_base.x + local_base.z})


func _add_chair(
	b: Dictionary,
	cname: String,
	local_base: Vector3,
	yaw_deg: float,
	cushion_tint: Color = Color(0.84, 0.34, 0.28)
) -> void:
	var rot_rad: float = deg_to_rad(yaw_deg)
	var by: Basis = Basis(Vector3.UP, rot_rad)
	# Chair faces +Z in its local frame; zero overlap between Seat, Cushion, and Back
	R30BuildingKit.add_furniture_box(
		b, _mats, cname + "_Seat", local_base + by * Vector3(0.0, 0.24, 0.0),
		Vector3(0.50, 0.48, 0.50), "wood_oak_furniture", 1.5, Color.WHITE, yaw_deg, true, LAYER_SOLID
	)
	R30BuildingKit.add_furniture_box(
		b, _mats, cname + "_Cushion", local_base + by * Vector3(0.0, 0.52, 0.04),
		Vector3(0.44, 0.07, 0.36), "rug_crimson_gold", 1.2, cushion_tint, yaw_deg, true, LAYER_SOLID
	)
	R30BuildingKit.add_furniture_box(
		b, _mats, cname + "_Back", local_base + by * Vector3(0.0, 0.80, -0.21),
		Vector3(0.50, 0.56, 0.08), "timber_beam_dark", 1.5, Color.WHITE, yaw_deg, true, LAYER_SOLID
	)


func _add_plush_settee(
	b: Dictionary,
	sname: String,
	local_base: Vector3,
	yaw_deg: float,
	cushion_tint: Color = Color(0.86, 0.24, 0.28)
) -> void:
	var rot_rad: float = deg_to_rad(yaw_deg)
	var by: Basis = Basis(Vector3.UP, rot_rad)
	# Settee faces +Z in local coords; non-overlapping seat, cushion, backrest, and armrests
	R30BuildingKit.add_furniture_box(
		b, _mats, sname + "_Base", local_base + by * Vector3(0.0, 0.24, 0.0),
		Vector3(1.96, 0.48, 0.78), "wood_oak_furniture", 2.0, Color.WHITE, yaw_deg, false
	)
	R30BuildingKit.add_furniture_box(
		b, _mats, sname + "_Cushion", local_base + by * Vector3(0.0, 0.53, 0.06),
		Vector3(1.62, 0.10, 0.56), "rug_crimson_gold", 1.5, cushion_tint, yaw_deg, false
	)
	R30BuildingKit.add_furniture_box(
		b, _mats, sname + "_Back", local_base + by * Vector3(0.0, 0.80, -0.32),
		Vector3(1.62, 0.58, 0.12), "wood_oak_furniture", 2.0, cushion_tint, yaw_deg, false
	)
	for sgn_v: float in [-1.0, 1.0]:
		var sgn: float = sgn_v
		R30BuildingKit.add_furniture_box(
			b, _mats, "%s_Arm_%d" % [sname, int(sgn)], local_base + by * Vector3(sgn * 0.91, 0.66, 0.0),
			Vector3(0.14, 0.34, 0.76), "timber_beam_dark", 1.6, Color.WHITE, yaw_deg, false
		)
	_add_solid_box_col(
		b, sname + "_Col", local_base + by * Vector3(0.0, 0.55, 0.0),
		Vector3(1.98, 1.10, 0.80), Vector3(0.0, yaw_deg, 0.0)
	)
	_record_audit_local(b, sname.to_lower(), "furniture", local_base, Vector3(1.98, 1.10, 0.80))


func _add_gallery_pillar(
	b: Dictionary,
	pname: String,
	local_base: Vector3,
	height_m: float,
	radius_m: float,
	tex_key: String,
	plinth_tex: String
) -> void:
	var int_root: Node3D = b["interior_root"] as Node3D
	var plinth_h: float = 0.44
	var cap_h: float = 0.30
	var shaft_h: float = maxf(1.20, height_m - plinth_h - cap_h)
	var pw: float = radius_m * 2.25

	R30BuildingKit.add_furniture_box(
		b, _mats, pname + "_Plinth", local_base + Vector3(0.0, plinth_h * 0.5, 0.0),
		Vector3(pw, plinth_h, pw), plinth_tex, 2.0, Color.WHITE, 0.0, false
	)
	_mats.add_solid_cylinder(
		int_root, pname + "_Shaft", local_base + Vector3(0.0, plinth_h, 0.0),
		radius_m, shaft_h, tex_key, 10, 2.5, Color.WHITE, LAYER_SOLID, true
	)
	R30BuildingKit.add_furniture_box(
		b, _mats, pname + "_Cap", local_base + Vector3(0.0, plinth_h + shaft_h + cap_h * 0.5, 0.0),
		Vector3(pw * 1.04, cap_h, pw * 1.04), plinth_tex, 2.0, Color.WHITE, 0.0, false
	)
	# Unified solid collider covering plinth through shaft
	_add_solid_box_col(
		b, pname + "_Col", local_base + Vector3(0.0, (plinth_h + shaft_h) * 0.5, 0.0),
		Vector3(pw, plinth_h + shaft_h, pw)
	)
	_record_audit_local(b, pname.to_lower(), "furniture", local_base, Vector3(pw, height_m, pw))


# ---------------------------------------------------------------------------
# Building 5: Guild Hall & Royal Library — 冒险者总行会与王都图书馆
# (+45, +18, +16), 24.0 x 7.2 x 16.0m
# ---------------------------------------------------------------------------
func _build_guild_hall(contract_map: Dictionary) -> void:
	var b: Dictionary = _create_and_register(_build_cfg(contract_map, "guild_hall", {
		"id": "guild_hall",
		"name_zh": "冒险者总行会与王都图书馆",
		"center": Vector3(45.0, 18.0, 16.0),
		"face_target_xz": Vector2(26.0, 36.0),
		"width": 24.0,
		"wall_h": 7.2,
		"depth": 16.0,
		"roof_h": 3.8,
		"has_second_floor": false,
		"wall_tex": "plaster_timber_cream",
		"plinth_tex": "stone_foundation",
		"floor_tex": "wood_planks_oak",
		"roof_tex": "roof_terracotta",
		"door_style": "tavern",
		"door_width": 2.8,
		"door_height": 3.1,
		"door_x": 0.0,
		"sign_kind": "guild",
		"has_chimney": true,
		"chimney_local_xz": Vector2(0.0, -6.8),
		"has_dormers": true,
		"cam_dist": 13.0,
		"cam_pitch_deg": -22.0,
		"cam_fov": 44.0,
		"windows": [
			{"wall": "front", "offset": -6.80, "y": 2.55, "w": 2.20, "h": 2.20},
			{"wall": "front", "offset":  6.80, "y": 2.55, "w": 2.20, "h": 2.20},
			{"wall": "back",  "offset": -3.40, "y": 2.75, "w": 1.90, "h": 2.40},
			{"wall": "back",  "offset":  3.40, "y": 2.75, "w": 1.90, "h": 2.40},
			{"wall": "left",  "offset":  0.00, "y": 2.75, "w": 2.00, "h": 2.30},
			{"wall": "right", "offset": -3.80, "y": 2.75, "w": 2.00, "h": 2.30},
			{"wall": "right", "offset":  3.80, "y": 2.75, "w": 2.00, "h": 2.30},
		],
	}))
	var int_root: Node3D = b["interior_root"] as Node3D

	# 1. Central Map & Strategy Rotunda: Plush crimson-gold reception carpet + 4 tall timber gallery pillars + 4-tier sand-table diorama
	R30BuildingKit.add_rug(b, _mats, "GuildRotundaCarpet", Vector3(0.0, 0.0, 0.30), Vector2(7.00, 6.80), 0.0, Color(0.80, 0.24, 0.22))

	var pillar_pts: Array[Vector3] = [
		Vector3(-4.05, 0.0, -3.35),
		Vector3( 4.05, 0.0, -3.35),
		Vector3(-4.05, 0.0,  3.35),
		Vector3( 4.05, 0.0,  3.35),
	]
	for pi: int in range(pillar_pts.size()):
		_add_gallery_pillar(b, "GuildGalleryPillar_%d" % pi, pillar_pts[pi], 6.56, 0.30, "timber_beam_dark", "stone_foundation")

	# Overhead gallery crossbeams + half-timber gable trusses in roof_grp so they reveal cleanly during cutaway
	var roof_grp: Node3D = (b["wall_groups"] as Dictionary)["roof"] as Node3D
	for sgn_xv: float in [-1.0, 1.0]:
		var sgn_x: float = sgn_xv
		_add_cutaway_box(roof_grp, "GuildGalleryBeamNS_%d" % int(sgn_x), Vector3(sgn_x * 4.05, 6.72, 0.0), Vector3(0.28, 0.32, 7.20), "timber_beam_dark", 3.0, Color.WHITE, 0.0)
	_add_gable_timber_trim(b, 24.0, 16.0, 7.2, 3.8)

	# Huge centerpiece carved-oak Sand-Table at (0, 0, 0)
	R30BuildingKit.add_furniture_box(b, _mats, "GuildSandTableTop", Vector3(0.0, 0.80, 0.0), Vector3(3.40, 0.12, 2.80), "wood_oak_furniture", 2.4, Color.WHITE, 0.0, false)
	R30BuildingKit.add_furniture_box(b, _mats, "GuildSandTableCurbN", Vector3(0.0, 0.90, -1.33), Vector3(3.40, 0.08, 0.14), "timber_beam_dark", 1.8, Color.WHITE, 0.0, false)
	R30BuildingKit.add_furniture_box(b, _mats, "GuildSandTableCurbS", Vector3(0.0, 0.90,  1.33), Vector3(3.40, 0.08, 0.14), "timber_beam_dark", 1.8, Color.WHITE, 0.0, false)
	R30BuildingKit.add_furniture_box(b, _mats, "GuildSandTableCurbW", Vector3(-1.63, 0.90, 0.0), Vector3(0.14, 0.08, 2.52), "timber_beam_dark", 1.8, Color.WHITE, 0.0, false)
	R30BuildingKit.add_furniture_box(b, _mats, "GuildSandTableCurbE", Vector3( 1.63, 0.90, 0.0), Vector3(0.14, 0.08, 2.52), "timber_beam_dark", 1.8, Color.WHITE, 0.0, false)
	for sx: float in [-1.40, 1.40]:
		for sz: float in [-1.10, 1.10]:
			R30BuildingKit.add_furniture_box(b, _mats, "SandTableLeg_%d_%d" % [int(sx * 10), int(sz * 10)], Vector3(sx, 0.37, sz), Vector3(0.18, 0.74, 0.18), "timber_beam_dark", 1.6, Color.WHITE, 0.0, false)
	R30BuildingKit.add_furniture_box(b, _mats, "SandTablePlinth", Vector3(0.0, 0.28, 0.0), Vector3(1.65, 0.56, 1.25), "tavern_wood_wainscot", 2.0, Color.WHITE, 0.0, false)
	_add_solid_box_col(b, "GuildSandTable_Col", Vector3(0.0, 0.48, 0.0), Vector3(3.44, 0.96, 2.84))
	_record_audit_local(b, "guild_sand_table", "furniture", Vector3(0.0, 0.0, 0.0), Vector3(3.44, 1.24, 2.84))

	# Miniature 4-Tier Concentric Mountain Capital + Harbor Relief (strictly stacked vertically, zero coplanar overlaps!)
	_mats.add_cylinder_pillar(int_root, "DioramaSeaDisc", Vector3(0.0, 0.86, 0.0), 1.20, 0.04, "water_stone_moss", 16, 1.2, Color(0.32, 0.84, 0.88), true, LAYER_SOLID, true)
	_mats.add_cylinder_pillar(int_root, "DioramaHarborTier0", Vector3(0.0, 0.90, 0.0), 1.06, 0.045, "harbor_wood_pier", 16, 1.2, Color(0.95, 0.90, 0.80), true, LAYER_SOLID, true)
	_mats.add_cylinder_pillar(int_root, "DioramaMidRingTier1", Vector3(0.0, 0.945, 0.0), 0.88, 0.075, "cobble_street", 16, 1.0, Color(0.96, 0.94, 0.88), true, LAYER_SOLID, true)
	_mats.add_cylinder_pillar(int_root, "DioramaUpperTier2", Vector3(0.0, 1.02, 0.0), 0.58, 0.075, "plaza_flagstone", 16, 1.0, Color(1.02, 1.00, 0.94), true, LAYER_SOLID, true)
	_mats.add_cylinder_pillar(int_root, "DioramaCrownTier3", Vector3(0.0, 1.095, 0.0), 0.28, 0.075, "curb_stone", 14, 0.8, Color(1.04, 1.02, 0.96), true, LAYER_SOLID, true)

	# Miniature 7 flagship buildings, waterfall cascade, windmill, and 3 harbor piers on diorama
	R30BuildingKit.add_furniture_box(b, _mats, "DioramaChapelRoof", Vector3(0.0, 1.22, -0.07), Vector3(0.18, 0.10, 0.14), "roof_slate_blue", 0.4, Color.WHITE, 0.0, false)
	R30BuildingKit.add_furniture_box(b, _mats, "DioramaWindmillTower", Vector3(0.15, 1.23, -0.11), Vector3(0.07, 0.12, 0.07), "plaster_timber_cream", 0.3, Color.WHITE, 0.0, false)
	R30BuildingKit.add_furniture_box(b, _mats, "DioramaFountainSpire", Vector3(0.0, 1.135, 0.44), Vector3(0.09, 0.08, 0.09), "curb_stone", 0.3, Color(0.95, 0.98, 1.05), 45.0, false)
	var mini_upper_pts: Array[Array] = [
		[Vector3( 0.40, 1.135, 0.14), "roof_terracotta", -42.0],
		[Vector3(-0.40, 1.135, 0.11), "roof_terracotta",  42.0],
	]
	for mui: int in range(mini_upper_pts.size()):
		var mu: Array = mini_upper_pts[mui]
		R30BuildingKit.add_furniture_box(b, _mats, "DioramaUpperBld_%d" % mui, mu[0] as Vector3, Vector3(0.15, 0.08, 0.12), str(mu[1]), 0.4, Color.WHITE, float(mu[2]), false)
	var mini_mid_pts: Array[Array] = [
		[Vector3(-0.68, 1.06,  0.32), "roof_terracotta", -64.0],
		[Vector3( 0.12, 1.06,  0.74), "roof_slate_blue",   0.0],
		[Vector3(-0.70, 1.06, -0.24), "roof_slate_blue", -110.0],
		[Vector3( 0.72, 1.06,  0.19), "roof_slate_blue",  75.0],
	]
	for mmi: int in range(mini_mid_pts.size()):
		var mm: Array = mini_mid_pts[mmi]
		R30BuildingKit.add_furniture_box(b, _mats, "DioramaMidBld_%d" % mmi, mm[0] as Vector3, Vector3(0.16, 0.08, 0.13), str(mm[1]), 0.4, Color.WHITE, float(mm[2]), false)
	R30BuildingKit.add_furniture_box(b, _mats, "DioramaWaterfallUpper", Vector3(-0.34, 1.11, 0.30), Vector3(0.08, 0.03, 0.24), "water_stone_moss", 0.5, Color(0.45, 0.96, 1.08), -42.0, false)
	R30BuildingKit.add_furniture_box(b, _mats, "DioramaWaterfallLower", Vector3(-0.64, 1.035, 0.58), Vector3(0.10, 0.03, 0.36), "water_stone_moss", 0.5, Color(0.45, 0.96, 1.08), -42.0, false)
	for mpi: int in range(3):
		var pa: float = deg_to_rad(75.0 + float(mpi) * 19.0)
		R30BuildingKit.add_furniture_box(b, _mats, "DioramaPier_%d" % mpi, Vector3(cos(pa) * 1.11, 0.915, sin(pa) * 1.11), Vector3(0.07, 0.03, 0.22), "harbor_wood_pier", 0.5, Color.WHITE, rad_to_deg(-pa) + 90.0, false)

	# 2. Stone Hearth Fireplace at back center (x=0, z=-6.8) + Heraldic Wall Shield (0.071m clear of ChimneyHood!)
	_add_hearth_with_pulse(b, "GuildBackHearth", Vector3(0.0, 0.0, -6.80), 0.0, 1.15)
	_record_audit_local(b, "guild_back_hearth", "furniture", Vector3(0.0, 0.0, -6.80), Vector3(2.55, 3.60, 1.90))
	# ChimneyHood front face = -6.80 + 0.375 * 1.15 = -6.36875 -> shield at -6.185 leaves 0.071m clear of hood!
	_add_wall_shield_on_wall(b, "back", "GuildHearthShield", Vector3(0.0, 2.85, -6.185), 1.12, 1.28, 0.0)

	# 3. Royal Scroll Library Wing (Left/Back): 6 tall floor-to-ceiling scroll & tome bookshelves strictly clear of windows
	R30BuildingKit.add_bookshelf(b, _mats, "GuildShelf_BackL1", Vector3(-9.30, 0.0, -7.24), 2.60, 3.90, 0.0)
	R30BuildingKit.add_bookshelf(b, _mats, "GuildShelf_BackL2", Vector3(-6.45, 0.0, -7.24), 2.60, 3.90, 0.0)
	R30BuildingKit.add_bookshelf(b, _mats, "GuildShelf_LeftN1", Vector3(-11.24, 0.0, -5.55), 2.40, 3.90, 90.0)
	R30BuildingKit.add_bookshelf(b, _mats, "GuildShelf_LeftN2", Vector3(-11.24, 0.0, -2.90), 2.20, 3.90, 90.0)
	R30BuildingKit.add_bookshelf(b, _mats, "GuildShelf_LeftS1", Vector3(-11.24, 0.0,  2.90), 2.20, 3.90, 90.0)
	R30BuildingKit.add_bookshelf(b, _mats, "GuildShelf_LeftS2", Vector3(-11.24, 0.0,  5.55), 2.40, 3.90, 90.0)
	_record_audit_local(b, "guild_shelf_back_l1", "furniture", Vector3(-9.30, 0.0, -7.24), Vector3(2.60, 3.90, 0.56))
	_record_audit_local(b, "guild_shelf_back_l2", "furniture", Vector3(-6.45, 0.0, -7.24), Vector3(2.60, 3.90, 0.56))
	_record_audit_local(b, "guild_shelf_left_n1", "furniture", Vector3(-11.24, 0.0, -5.55), Vector3(0.56, 3.90, 2.40))
	_record_audit_local(b, "guild_shelf_left_n2", "furniture", Vector3(-11.24, 0.0, -2.90), Vector3(0.56, 3.90, 2.20))
	_record_audit_local(b, "guild_shelf_left_s1", "furniture", Vector3(-11.24, 0.0,  2.90), Vector3(0.56, 3.90, 2.20))
	_record_audit_local(b, "guild_shelf_left_s2", "furniture", Vector3(-11.24, 0.0,  5.55), Vector3(0.56, 3.90, 2.40))

	# 3 Grand Scholar Reading Tables with chairs & warm desk lamps
	var scholar_zs: Array[float] = [-4.30, -0.70, 2.90]
	for ti: int in range(scholar_zs.size()):
		var tz: float = scholar_zs[ti]
		var tname: String = "GuildScholarTable_%d" % ti
		R30BuildingKit.add_table_set(b, _mats, tname, Vector3(-7.35, 0.0, tz), Vector2(2.20, 1.05), 0.0, false, false)
		R27Props3D.add_3d_lantern(int_root, _mats, "GuildScholarLamp_%d" % ti, Vector3(-6.60, 0.80, tz), 0.34, 0.42, 1.55, true)
		R30BuildingKit.add_furniture_box(b, _mats, "GuildScholarTome_%d" % ti, Vector3(-7.55, 0.825, tz), Vector3(0.46, 0.05, 0.34), "bounty_board_parchment", 0.8, Color(1.04, 0.98, 0.88), 8.0 * float(ti - 1), true, LAYER_SOLID)
		_add_chair(b, "GuildChairN_%d_A" % ti, Vector3(-7.95, 0.0, tz - 0.88), 0.0, Color(0.28, 0.48, 0.72))
		_add_chair(b, "GuildChairN_%d_B" % ti, Vector3(-6.75, 0.0, tz - 0.88), 0.0, Color(0.28, 0.48, 0.72))
		_add_chair(b, "GuildChairS_%d_A" % ti, Vector3(-7.95, 0.0, tz + 0.88), 180.0, Color(0.28, 0.48, 0.72))
		_add_chair(b, "GuildChairS_%d_B" % ti, Vector3(-6.75, 0.0, tz + 0.88), 180.0, Color(0.28, 0.48, 0.72))
		_record_audit_local(b, "guild_scholar_table_%d" % ti, "furniture", Vector3(-7.35, 0.0, tz), Vector3(2.20, 0.80, 1.05))

	# 4. Heraldic Banners mounted strictly on wall_groups["back"] clear of ALL windows & pillars
	_add_wall_banner(b, "back", "GuildBanner_BackL1", Vector3(-9.30, 4.30, -7.52), 0.96, 1.85, 0.0, "chapel_blue")
	_add_wall_banner(b, "back", "GuildBanner_BackL2", Vector3(-6.45, 4.30, -7.52), 0.96, 1.85, 0.0, "crimson_gold")
	_add_wall_banner(b, "back", "GuildBanner_BackR1", Vector3( 7.75, 2.55, -7.52), 1.05, 2.35, 0.0, "crimson_gold")
	_add_wall_banner(b, "back", "GuildBanner_BackR2", Vector3( 9.85, 2.55, -7.52), 1.05, 2.35, 0.0, "chapel_blue")

	# 5. Bounty & Reception Wing (Right/Front)
	# Wide oak guild reception counter
	R30BuildingKit.add_counter(b, _mats, "GuildReceptionCounter", Vector3(6.20, 0.0, 4.40), 3.60, 0.86, 1.02, 0.0, "wood_oak_furniture")
	R30BuildingKit.add_furniture_box(b, _mats, "GuildReceptionLedger", Vector3(5.60, 1.05, 4.40), Vector3(0.46, 0.06, 0.34), "bounty_board_parchment", 0.8, Color.WHITE, -8.0, true, LAYER_SOLID)
	R27Props3D.add_3d_lantern(int_root, _mats, "GuildCounterLamp", Vector3(7.35, 1.02, 4.40), 0.34, 0.44, 1.55, true)
	_record_audit_local(b, "guild_reception_counter", "furniture", Vector3(6.20, 0.0, 4.40), Vector3(3.74, 1.02, 1.00))

	# Grand parchment Bounty Notice Board mounted cleanly on solid pier at x = +10.2 (strictly clear of right windows at z=+-3.8)
	R30BuildingKit.add_furniture_box(b, _mats, "GuildBountyPierBase", Vector3(10.20, 0.14, 0.0), Vector3(0.48, 0.28, 3.30), "stone_foundation", 2.0, Color.WHITE, 0.0, false)
	for sgn_bv: float in [-1.0, 1.0]:
		var sgn_b: float = sgn_bv
		R30BuildingKit.add_furniture_box(b, _mats, "GuildBountyPierPost_%d" % int(sgn_b), Vector3(10.20, 1.44, sgn_b * 1.48), Vector3(0.34, 2.32, 0.28), "timber_beam_dark", 1.8, Color.WHITE, 0.0, false)
	R30BuildingKit.add_furniture_box(b, _mats, "GuildBountyBackPanel", Vector3(10.26, 1.44, 0.0), Vector3(0.14, 1.88, 2.68), "timber_beam_dark", 2.0, Color.WHITE, 0.0, false)
	R30BuildingKit.add_furniture_box(b, _mats, "GuildBountyParchment", Vector3(10.12, 1.44, 0.0), Vector3(0.08, 1.62, 2.42), "bounty_board_parchment", 2.2, Color(1.04, 1.00, 0.92), 0.0, false)
	R30BuildingKit.add_furniture_box(b, _mats, "GuildBountyCornice", Vector3(10.20, 2.68, 0.0), Vector3(0.56, 0.20, 3.36), "timber_beam_dark", 2.0, Color.WHITE, 0.0, false)
	_add_solid_box_col(b, "GuildBountyBoard_Col", Vector3(10.20, 1.38, 0.0), Vector3(0.56, 2.76, 3.36))
	_add_flicker_omni(int_root, "GuildBountyOmni", Vector3(9.35, 2.25, 0.0), Color("#FFD288"), 1.85, 9.0, 0.7)
	_record_audit_local(b, "guild_bounty_board_prop", "furniture", Vector3(10.20, 0.0, 0.0), Vector3(0.56, 2.78, 3.36))

	# Back-Right Archive Chest & Supply Crates (clear of back windows & banners)
	R30BuildingKit.add_counter(b, _mats, "GuildArchiveCabinet", Vector3(7.90, 0.0, -5.60), 2.80, 0.80, 1.05, 0.0, "wood_oak_furniture")
	R30BuildingKit.add_crate_stack(b, _mats, "GuildSupplyCrates", Vector3(10.35, 0.0, -5.85), -14.0, "wood_oak_furniture", Color(0.92, 0.86, 0.74))
	_record_audit_local(b, "guild_archive_cabinet", "furniture", Vector3(7.90, 0.0, -5.60), Vector3(2.94, 1.05, 0.94))

	# Glowing wall sconces mounted strictly on wall_groups clear of all windows
	_add_wall_sconce(b, "back", "GuildSconce_BL", Vector3(-4.85, 2.85, -7.60), 0.0)
	_add_wall_sconce(b, "back", "GuildSconce_BR", Vector3( 4.85, 2.85, -7.60), 0.0)
	_add_wall_sconce(b, "right", "GuildSconce_RN", Vector3(11.60, 2.85, -1.60), -90.0)
	_add_wall_sconce(b, "right", "GuildSconce_RS", Vector3(11.60, 2.85,  1.60), -90.0)
	_add_wall_sconce(b, "front", "GuildSconce_FL", Vector3(-3.40, 2.85,  7.60), 180.0)
	_add_wall_sconce(b, "front", "GuildSconce_FR", Vector3( 3.40, 2.85,  7.60), 180.0)

	# Potted plants framing doorway & corners
	_add_collided_potted_plant(b, "GuildPlant_EntryL", Vector3(-2.45, 0.0, 6.75), 1.02, 20.0)
	_add_collided_potted_plant(b, "GuildPlant_EntryR", Vector3( 2.45, 0.0, 6.75), 1.02, -20.0)
	_add_collided_potted_plant(b, "GuildPlant_SE", Vector3(10.65, 0.0, 6.60), 0.96, -35.0)

	# 6. NPCs & Interactions
	_npc_anchors.append({
		"id": "guild_clerk",
		"name": "行会书记官 菲娜",
		"name_zh": "行会书记官 菲娜",
		"char_key": "guild_clerk",
		"kind": "resident",
		"role": "行会书记官",
		"service": "guild_bounties",
		"tier": "+18m",
		"pos": _local_to_world(b, Vector3(6.20, 0.0, 3.45)),
		"yaw_deg": _local_yaw_to_world(b, 0.0),
		"lines": [
			"欢迎来到 +18m 上城环的冒险者总行会与王都图书馆！中央那座四层环山沙盘标出了从 0m 翡翠港到 +24m 大圣堂的全部委托动向。",
			"右手边悬赏板随时更新王都周边的魔物讨伐赏金，在柜台前就能登记接取！",
		],
	})
	_npc_anchors.append({
		"id": "guild_librarian",
		"name": "王都图书管理员 艾琳",
		"name_zh": "王都图书管理员 艾琳",
		"char_key": "villager_f",
		"kind": "resident",
		"role": "王都图书管理员",
		"service": "",
		"tier": "+18m",
		"pos": _local_to_world(b, Vector3(-5.60, 0.0, -4.30)),
		"yaw_deg": _local_yaw_to_world(b, 65.0),
		"lines": [
			"这六座顶天立地的高大书架收藏着晨风王都建城百年来的航海日志与星辰秘典。",
			"请放轻脚步，暖灯下的阅读长桌随时向每位求知的冒险者敞开。",
		],
	})
	_npc_anchors.append({
		"id": "guild_veteran",
		"name": "资深冒险者 罗兰",
		"name_zh": "资深冒险者 罗兰",
		"char_key": "patron_a",
		"kind": "resident",
		"role": "资深冒险者",
		"service": "",
		"tier": "+18m",
		"pos": _local_to_world(b, Vector3(7.80, 0.0, 1.35)),
		"yaw_deg": _local_yaw_to_world(b, -90.0),
		"lines": [
			"悬赏公告板上的高阶委托报酬真不赖！接完任务别忘了顺道去 +9m 商业环找霍克师傅淬炼武器。",
		],
	})

	_interact_anchors.append({
		"id": "guild_bounty_board",
		"kind": "bounty",
		"service": "guild_bounties",
		"name": "冒险者行会悬赏公告板",
		"label": "[E] 冒险者行会委托板 · 接取悬赏",
		"pos": _local_to_world(b, Vector3(8.60, 0.0, 0.0)),
		"radius": 2.9,
	})
	_interact_anchors.append({
		"id": "guild_tactical_map",
		"kind": "guild_lore",
		"name": "四层阶梯环山王都沙盘",
		"label": "[E] 查看晨风阶梯环山王都沙盘",
		"line": "雕花橡木沙盘精细再现了晨风王都四层同心环山格局：0m 翡翠海湾商港、+9m 环山拱廊四大工坊、+18m 喷泉总行会与镇长官邸、+24m 顶冠大圣堂与巨风车，西侧三叠瀑布贯通入海！",
		"pos": _local_to_world(b, Vector3(-2.35, 0.0, 0.0)),
		"radius": 2.8,
	})


# ---------------------------------------------------------------------------
# Building 6: Mayor Manor — 镇长莫里斯议事官邸
# (-45, +18, +12), 20.0 x 6.2 x 15.0m
# ---------------------------------------------------------------------------
func _build_mayor_manor(contract_map: Dictionary) -> void:
	var b: Dictionary = _create_and_register(_build_cfg(contract_map, "mayor_manor", {
		"id": "mayor_manor",
		"name_zh": "镇长莫里斯议事官邸",
		"center": Vector3(-45.0, 18.0, 12.0),
		"face_target_xz": Vector2(-26.0, 32.0),
		"width": 20.0,
		"wall_h": 6.2,
		"depth": 15.0,
		"roof_h": 3.4,
		"has_second_floor": false,
		"wall_tex": "plaster_timber_cream",
		"plinth_tex": "stone_foundation",
		"floor_tex": "wood_planks_oak",
		"roof_tex": "roof_terracotta",
		"door_style": "tavern",
		"door_width": 2.8,
		"door_height": 3.0,
		"door_x": 0.0,
		"sign_kind": "",
		"has_chimney": true,
		"chimney_local_xz": Vector2(8.4, -1.8),
		"has_dormers": true,
		"cam_dist": 12.2,
		"cam_pitch_deg": -22.0,
		"cam_fov": 44.0,
		"windows": [
			{"wall": "front", "offset": -5.60, "y": 2.40, "w": 2.00, "h": 1.90},
			{"wall": "front", "offset":  5.60, "y": 2.40, "w": 2.00, "h": 1.90},
			{"wall": "back",  "offset": -2.60, "y": 2.50, "w": 1.90, "h": 1.95},
			{"wall": "back",  "offset":  2.60, "y": 2.50, "w": 1.90, "h": 1.95},
			{"wall": "left",  "offset":  3.50, "y": 2.40, "w": 1.85, "h": 1.85},
			{"wall": "right", "offset":  3.20, "y": 2.40, "w": 1.90, "h": 1.85},
		],
	}))
	var int_root: Node3D = b["interior_root"] as Node3D
	_add_gable_timber_trim(b, 20.0, 15.0, 6.2, 3.4)
	R30BuildingKit.add_rug(b, _mats, "ManorCouncilRug", Vector3(-0.30, 0.0, -2.10), Vector2(8.80, 5.00), 0.0, Color(0.82, 0.22, 0.20))

	R30BuildingKit.add_table_set(b, _mats, "ManorCouncilTable", Vector3(-0.30, 0.0, -2.10), Vector2(6.80, 1.45), 0.0, false, false)
	R30BuildingKit.add_furniture_box(b, _mats, "ManorBlueprintSheet", Vector3(-0.30, 0.825, -2.10), Vector3(1.85, 0.05, 1.00), "bounty_board_parchment", 1.6, Color(1.04, 1.00, 0.92), 0.0, true, LAYER_SOLID)
	R30BuildingKit.add_furniture_box(b, _mats, "ManorScrollRollL", Vector3(-1.32, 0.855, -2.10), Vector3(0.14, 0.11, 1.06), "plaster_timber_cream", 0.8, Color(1.02, 0.94, 0.80), 0.0, true, LAYER_SOLID)
	R30BuildingKit.add_furniture_box(b, _mats, "ManorScrollRollR", Vector3( 0.72, 0.855, -2.10), Vector3(0.14, 0.11, 1.06), "plaster_timber_cream", 0.8, Color(1.02, 0.94, 0.80), 0.0, true, LAYER_SOLID)
	R30BuildingKit.add_furniture_box(b, _mats, "ManorBrassCompass", Vector3( 1.25, 0.85, -2.20), Vector3(0.22, 0.10, 0.22), "wood_oak_furniture", 0.5, Color(1.26, 1.02, 0.46), 22.0, false)
	R27Props3D.add_3d_lantern(int_root, _mats, "ManorCouncilLampL", Vector3(-2.85, 0.80, -2.10), 0.34, 0.44, 1.55, true)
	R27Props3D.add_3d_lantern(int_root, _mats, "ManorCouncilLampR", Vector3( 2.25, 0.80, -2.10), 0.34, 0.44, 1.55, true)
	_record_audit_local(b, "mayor_council_table", "furniture", Vector3(-0.30, 0.0, -2.10), Vector3(6.80, 0.80, 1.45))

	var chair_xs: Array[float] = [-2.55, -1.05, 0.45, 1.95]
	for ci: int in range(chair_xs.size()):
		var cx: float = chair_xs[ci]
		_add_chair(b, "ManorCouncilChairN_%d" % ci, Vector3(cx, 0.0, -3.20), 0.0, Color(0.84, 0.24, 0.24))
		_add_chair(b, "ManorCouncilChairS_%d" % ci, Vector3(cx, 0.0, -1.00), 180.0, Color(0.84, 0.24, 0.24))

	# 2. East Fireplace Reception Salon: Monumental hearth (x=+8.4) + shield (>=0.06m clear) + twin plush settees + tea table
	_add_hearth_with_pulse(b, "ManorHearth", Vector3(8.40, 0.0, -1.80), -90.0, 1.15)
	_record_audit_local(b, "manor_hearth", "furniture", Vector3(8.40, 0.0, -1.80), Vector3(1.90, 3.60, 2.55))
	# ChimneyHood front face = 8.40 - 0.375 * 1.15 = 7.96875 -> shield at x=7.78 leaves 0.076m clear of hood!
	_add_wall_shield_on_wall(b, "right", "ManorHearthShield", Vector3(7.78, 2.85, -1.80), 1.12, 1.28, -90.0)
	_add_wall_shield_on_wall(b, "back", "ManorBackShield", Vector3(0.0, 2.85, -6.96), 1.18, 1.35, 0.0)

	R30BuildingKit.add_rug(b, _mats, "ManorSalonRug", Vector3(4.80, 0.0, 2.65), Vector2(4.20, 3.80), 0.0, Color(0.28, 0.44, 0.64))
	_add_plush_settee(b, "ManorSettee_S", Vector3(4.80, 0.0, 4.05), 180.0, Color(0.86, 0.24, 0.28))
	_add_plush_settee(b, "ManorSettee_E", Vector3(6.45, 0.0, 2.50), -90.0, Color(0.86, 0.24, 0.28))
	R30BuildingKit.add_table_set(b, _mats, "ManorSalonTeaTable", Vector3(4.80, 0.0, 2.50), Vector2(1.25, 0.95), 0.0, false, false)
	R30BuildingKit.add_furniture_box(b, _mats, "ManorTeaTray", Vector3(4.80, 0.82, 2.50), Vector3(0.46, 0.04, 0.34), "wood_oak_furniture", 0.8, Color(1.18, 0.96, 0.48), 8.0, true, LAYER_SOLID)
	R27Props3D.add_3d_lantern(int_root, _mats, "ManorSalonLamp", Vector3(4.40, 0.80, 2.40), 0.30, 0.38, 1.45, true)
	_record_audit_local(b, "manor_salon_tea_table", "furniture", Vector3(4.80, 0.0, 2.50), Vector3(1.25, 0.80, 0.95))

	# 3. West Archive & Study Alcove: 4 tall chronicle bookshelves (>= 1.62m clear of all windows!) + mayor's desk + globe/astrolabe + potted palms
	R30BuildingKit.add_bookshelf(b, _mats, "ManorShelf_BackL", Vector3(-7.05, 0.0, -6.76), 2.80, 3.80, 0.0)
	R30BuildingKit.add_bookshelf(b, _mats, "ManorShelf_BackR", Vector3( 6.95, 0.0, -6.76), 2.60, 3.80, 0.0)
	R30BuildingKit.add_bookshelf(b, _mats, "ManorShelf_LeftN", Vector3(-9.26, 0.0, -3.80), 2.50, 3.80, 90.0)
	R30BuildingKit.add_bookshelf(b, _mats, "ManorShelf_LeftMid", Vector3(-9.26, 0.0, -0.30), 2.50, 3.80, 90.0)
	_record_audit_local(b, "manor_shelf_back_l", "furniture", Vector3(-7.05, 0.0, -6.76), Vector3(2.80, 3.80, 0.56))
	_record_audit_local(b, "manor_shelf_back_r", "furniture", Vector3( 6.95, 0.0, -6.76), Vector3(2.60, 3.80, 0.56))
	_record_audit_local(b, "manor_shelf_left_n", "furniture", Vector3(-9.26, 0.0, -3.80), Vector3(0.56, 3.80, 2.50))
	_record_audit_local(b, "manor_shelf_left_mid", "furniture", Vector3(-9.26, 0.0, -0.30), Vector3(0.56, 3.80, 2.50))

	# Oak Mayor's Writing Desk + Executive Chair
	R30BuildingKit.add_table_set(b, _mats, "ManorMayorDesk", Vector3(-6.40, 0.0, 3.00), Vector2(2.20, 1.05), 90.0, false, false)
	R30BuildingKit.add_furniture_box(b, _mats, "ManorMayorLedger", Vector3(-6.40, 0.825, 2.85), Vector3(0.46, 0.05, 0.58), "bounty_board_parchment", 0.9, Color(1.04, 0.98, 0.88), 10.0, true, LAYER_SOLID)
	R27Props3D.add_3d_lantern(int_root, _mats, "ManorMayorDeskLamp", Vector3(-6.40, 0.80, 3.65), 0.34, 0.44, 1.55, true)
	_add_chair(b, "ManorMayorChair", Vector3(-7.45, 0.0, 3.00), 90.0, Color(0.84, 0.24, 0.24))
	_record_audit_local(b, "manor_mayor_desk", "furniture", Vector3(-6.40, 0.0, 3.00), Vector3(1.05, 0.80, 2.20))

	# Carved Oak Globe / Astrolabe Stand
	var astro_pos: Vector3 = Vector3(-7.40, 0.0, 5.40)
	R30BuildingKit.add_furniture_box(b, _mats, "ManorAstroPlinth", astro_pos + Vector3(0.0, 0.14, 0.0), Vector3(0.76, 0.28, 0.76), "timber_beam_dark", 1.5, Color.WHITE, 0.0, false)
	R30BuildingKit.add_furniture_box(b, _mats, "ManorAstroPedestal", astro_pos + Vector3(0.0, 0.58, 0.0), Vector3(0.32, 0.60, 0.32), "wood_oak_furniture", 1.5, Color.WHITE, 0.0, false)
	R30BuildingKit.add_furniture_box(b, _mats, "ManorAstroHorizonRing", astro_pos + Vector3(0.0, 0.93, 0.0), Vector3(0.78, 0.08, 0.78), "wood_oak_furniture", 1.0, Color(1.24, 0.98, 0.44), 45.0, false)
	var globe_pivot: Node3D = Node3D.new()
	globe_pivot.name = "ManorGlobePivot"
	globe_pivot.position = astro_pos + Vector3(0.0, 1.32, 0.0)
	int_root.add_child(globe_pivot)
	_mats.mark_no_batch(globe_pivot)
	var globe_mesh: ArrayMesh = R27Props3D._get_faceted_blob_mesh(_mats, Vector3(0.28, 0.28, 0.28), 5, 10, "roof_slate_blue", 1.2, Color(0.74, 0.92, 1.08))
	R27Props3D._spawn_mesh(globe_pivot, _mats, "GlobeSphere", globe_mesh, Vector3.ZERO, Vector3(16.0, 0.0, 0.0), false, false)
	R27Props3D._add_rot_box(globe_pivot, _mats, "MeridianRing", Vector3.ZERO, Vector3(0.64, 0.64, 0.05), Vector3(0.0, 0.0, 18.0), "wood_oak_furniture", 0.6, Color(1.26, 1.02, 0.48), 0.0, false, false)
	_rotating_globes.append(globe_pivot)
	_add_solid_box_col(b, "ManorAstrolabe_Col", astro_pos + Vector3(0.0, 0.80, 0.0), Vector3(0.80, 1.60, 0.80))
	_record_audit_local(b, "manor_astrolabe_stand", "furniture", astro_pos, Vector3(0.80, 1.65, 0.80))

	# Wall Banners on back wall corners + Wall Sconces
	_add_wall_banner(b, "back", "ManorBanner_BL", Vector3(-4.85, 2.40, -7.02), 0.88, 2.00, 0.0, "crimson_gold")
	_add_wall_banner(b, "back", "ManorBanner_BR", Vector3( 4.35, 2.40, -7.02), 0.88, 2.00, 0.0, "crimson_gold")
	_add_wall_sconce(b, "front", "ManorSconce_FL", Vector3(-3.30, 2.65,  7.10), 180.0)
	_add_wall_sconce(b, "front", "ManorSconce_FR", Vector3( 3.30, 2.65,  7.10), 180.0)
	_add_wall_sconce(b, "right", "ManorSconce_RS", Vector3( 9.60, 2.65,  0.40), -90.0)

	# Potted Palms
	_add_collided_potted_plant(b, "ManorPlant_EntryL", Vector3(-2.60, 0.0, 6.35), 1.02, 22.0)
	_add_collided_potted_plant(b, "ManorPlant_EntryR", Vector3( 2.60, 0.0, 6.35), 1.02, -22.0)
	_add_collided_potted_plant(b, "ManorPlant_Study", Vector3(-8.65, 0.0, 5.80), 0.98, 40.0)
	_add_collided_potted_plant(b, "ManorPlant_Salon", Vector3( 8.65, 0.0, 5.80), 0.98, -40.0)

	# 4. NPCs & Chronicle Desk Interaction
	_npc_anchors.append({
		"id": "manor_clerk",
		"name": "官邸书记官 菲奥娜",
		"name_zh": "官邸书记官 菲奥娜",
		"char_key": "villager_f",
		"kind": "resident",
		"role": "镇长官邸总管书记官",
		"service": "",
		"tier": "+18m",
		"pos": _local_to_world(b, Vector3(-4.00, 0.0, 0.40)),
		"yaw_deg": _local_yaw_to_world(b, 25.0),
		"lines": [
			"欢迎来到 +18m 上城环的镇长莫里斯官邸！议事长桌上摊开的羊皮卷正是晨风四层阶梯环山王都的规划全图。",
			"最底层的 0m 半月海湾泊着远洋帆船与大水车鱼市；+9m 环山商业环集聚着双层大酒馆、面包坊、铁匠铺与炼金风铃馆。",
			"咱们所在的是 +18m 喷泉大广场与官邸行会环，再拾级而上便能抵达 +24m 顶冠大圣堂与巨风车。莫里斯镇长此刻正在中央喷泉前迎候各位！",
		],
	})
	_npc_anchors.append({
		"id": "manor_guard",
		"name": "官邸近卫 雷恩",
		"name_zh": "官邸近卫 雷恩",
		"char_key": "guard_rain",
		"kind": "resident",
		"role": "官邸近卫",
		"service": "",
		"tier": "+18m",
		"pos": _local_to_world(b, Vector3(-2.30, 0.0, 4.80)),
		"yaw_deg": _local_yaw_to_world(b, 15.0),
		"lines": [
			"站稳了，旅人！官邸西侧藏书阁与东侧壁炉会客厅整洁肃穆，若想查阅四层环山王都的城防图纸，请上前察看中央长桌！",
		],
	})
	_interact_anchors.append({
		"id": "mayor_chronicle_desk",
		"kind": "guild_lore",
		"name": "晨风环山王都规划图",
		"label": "[E] 查阅晨风环山王都规划图",
		"line": "羊皮总图清晰绘出四层同心阶梯格局：0m 翡翠海湾商港、+9m 环山商业拱廊大道、+18m 风铃喷泉广场与行会官邸、+24m 顶冠大圣堂与巨风车——七座旗舰殿堂贯通九道石阶与三叠飞瀑！",
		"pos": _local_to_world(b, Vector3(-0.30, 0.0, -0.35)),
		"radius": 2.9,
	})


# ---------------------------------------------------------------------------
# Building 7: Windbell Chapel — 晨风大圣堂
# (0, +24, -7.5), 24.0 x 8.4 x 16.0m
# ---------------------------------------------------------------------------
func _build_windbell_chapel(contract_map: Dictionary) -> void:
	var b: Dictionary = _create_and_register(_build_cfg(contract_map, "windbell_chapel", {
		"id": "windbell_chapel",
		"name_zh": "晨风大圣堂",
		"center": Vector3(0.0, 24.0, -7.5),
		"face_target_xz": Vector2(0.0, 20.0),
		"width": 24.0,
		"wall_h": 8.4,
		"depth": 16.0,
		"roof_h": 4.2,
		"has_second_floor": false,
		"wall_tex": "stone_foundation",
		"plinth_tex": "curb_stone",
		"floor_tex": "plaza_flagstone",
		"roof_tex": "roof_slate_blue",
		"window_tex": "stained_glass_chapel",
		"door_style": "cathedral",
		"door_width": 3.2,
		"door_height": 3.6,
		"door_x": 0.0,
		"sign_kind": "",
		"has_chimney": false,
		"has_dormers": true,
		"cam_dist": 13.2,
		"cam_pitch_deg": -21.0,
		"cam_fov": 44.0,
		"windows": [
			{"wall": "front", "offset": -6.80, "y": 3.90, "w": 2.20, "h": 4.60, "tex": "stained_glass_chapel"},
			{"wall": "front", "offset":  6.80, "y": 3.90, "w": 2.20, "h": 4.60, "tex": "stained_glass_chapel"},
			{"wall": "back",  "offset": -6.60, "y": 4.10, "w": 2.20, "h": 4.80, "tex": "stained_glass_chapel"},
			{"wall": "back",  "offset":  6.60, "y": 4.10, "w": 2.20, "h": 4.80, "tex": "stained_glass_chapel"},
			{"wall": "left",  "offset": -3.60, "y": 4.10, "w": 2.20, "h": 4.90, "tex": "stained_glass_chapel"},
			{"wall": "left",  "offset":  3.60, "y": 4.10, "w": 2.20, "h": 4.90, "tex": "stained_glass_chapel"},
			{"wall": "right", "offset": -3.60, "y": 4.10, "w": 2.20, "h": 4.90, "tex": "stained_glass_chapel"},
			{"wall": "right", "offset":  3.60, "y": 4.10, "w": 2.20, "h": 4.90, "tex": "stained_glass_chapel"},
		],
	}))
	var int_root: Node3D = b["interior_root"] as Node3D

	# 1. Grand 4.2m crimson-carpeted central aisle straight from 3.2m Gothic double doors to altar steps
	R30BuildingKit.add_rug(b, _mats, "ChapelNaveCarpet", Vector3(0.0, 0.0, 2.29), Vector2(4.20, 10.42), 0.0, Color(0.84, 0.20, 0.18))

	# Two dramatic rows of 4 tall carved stone nave pillars (8 pillars framing the grand hall)
	var nave_zs: Array[float] = [-2.20, 0.40, 3.00, 5.60]
	for npi: int in range(nave_zs.size()):
		var pz: float = nave_zs[npi]
		for sgn_xv: float in [-1.0, 1.0]:
			var sgn_x: float = sgn_xv
			var tag: String = "L" if sgn_x < 0.0 else "R"
			_add_gallery_pillar(b, "ChapelNavePillar_%s_%d" % [tag, npi], Vector3(sgn_x * 7.60, 0.0, pz), 8.10, 0.34, "stone_foundation", "curb_stone")

	# 2. 8 Solid Oak Prayer Pews (4 left + 4 right, wide walking gaps, zero Z-fight, 100% collided)
	var pew_zs: Array[float] = [-0.70, 1.25, 3.20, 5.15]
	for pi: int in range(pew_zs.size()):
		var pz: float = pew_zs[pi]
		for sgn_xv: float in [-1.0, 1.0]:
			var sgn_x: float = sgn_xv
			var px: float = sgn_x * 4.30
			var pname: String = "ChapelPew_%s_%d" % [("L" if sgn_x < 0.0 else "R"), pi]
			R30BuildingKit.add_furniture_box(b, _mats, pname + "_EndL", Vector3(px - 1.53, 0.48, pz), Vector3(0.14, 0.96, 0.56), "timber_beam_dark", 1.5, Color.WHITE, 0.0, false)
			R30BuildingKit.add_furniture_box(b, _mats, pname + "_EndR", Vector3(px + 1.53, 0.48, pz), Vector3(0.14, 0.96, 0.56), "timber_beam_dark", 1.5, Color.WHITE, 0.0, false)
			R30BuildingKit.add_furniture_box(b, _mats, pname + "_Seat", Vector3(px, 0.44, pz - 0.06), Vector3(2.88, 0.10, 0.36), "wood_oak_furniture", 2.2, Color.WHITE, 0.0, false)
			R30BuildingKit.add_furniture_box(b, _mats, pname + "_Back", Vector3(px, 0.77, pz + 0.19), Vector3(2.88, 0.68, 0.10), "wood_oak_furniture", 2.2, Color(0.95, 0.88, 0.78), 0.0, false)
			_add_solid_box_col(b, pname + "_Col", Vector3(px, 0.56, pz), Vector3(3.20, 1.12, 0.58))
			_record_audit_local(b, pname.to_lower(), "furniture", Vector3(px, 0.0, pz), Vector3(3.20, 1.12, 0.58))

	# 3. Chapel Blue Banners strictly on wall_groups["left"|"right"] clear of windows + gentle swaying brass nave windbells
	_add_wall_banner(b, "left",  "ChapelBanner_LC", Vector3(-11.46, 2.35,  0.00), 1.25, 2.85,  90.0, "chapel_blue")
	_add_wall_banner(b, "right", "ChapelBanner_RC", Vector3( 11.46, 2.35,  0.00), 1.25, 2.85, -90.0, "chapel_blue")
	_add_wall_banner(b, "left",  "ChapelBanner_LB", Vector3(-11.46, 2.45, -6.05), 1.05, 2.40,  90.0, "chapel_blue")
	_add_wall_banner(b, "right", "ChapelBanner_RB", Vector3( 11.46, 2.45, -6.05), 1.05, 2.40, -90.0, "chapel_blue")

	# Forged-brass pillar-mounted cantilever brackets anchoring swaying nave windbells onto ChapelNavePillar_L/R
	_add_pillar_windbell_bracket(b, "ChapelNaveBell_NW", Vector3(-7.60, 0.0, -2.20), 5.45,  12.0, 0.96, 1.18, 0.4, Color(0.76, 0.94, 1.22))
	_add_pillar_windbell_bracket(b, "ChapelNaveBell_NE", Vector3( 7.60, 0.0, -2.20), 5.45, -12.0, 0.96, 1.18, 1.8, Color(1.22, 0.98, 0.48))
	_add_pillar_windbell_bracket(b, "ChapelNaveBell_SW", Vector3(-7.60, 0.0,  3.00), 5.45,  90.0, 0.96, 1.15, 2.9, Color(0.76, 0.94, 1.22))
	_add_pillar_windbell_bracket(b, "ChapelNaveBell_SE", Vector3( 7.60, 0.0,  3.00), 5.45, -90.0, 0.96, 1.15, 4.1, Color(1.22, 0.98, 0.48))

	# 4. Warm golden slanted sunbeam shafts from stained-glass windows (mats.add_godray_beam)
	var ray_specs: Array[Array] = [
		["ChapelGodRay_L1", Vector3(-10.8, 6.20, -3.60), 9.2, 0.55, 1.65, Vector3( 0.68, -0.62,  0.12), 0.14],
		["ChapelGodRay_L2", Vector3(-10.8, 6.20,  3.60), 9.2, 0.55, 1.65, Vector3( 0.68, -0.62, -0.10), 0.14],
		["ChapelGodRay_R1", Vector3( 10.8, 6.20, -3.60), 9.2, 0.55, 1.65, Vector3(-0.68, -0.62,  0.12), 0.14],
		["ChapelGodRay_R2", Vector3( 10.8, 6.20,  3.60), 9.2, 0.55, 1.65, Vector3(-0.68, -0.62, -0.10), 0.14],
	]
	for rs: Array in ray_specs:
		var mi: MeshInstance3D = _mats.add_godray_beam(int_root, str(rs[0]), rs[1] as Vector3, float(rs[2]), float(rs[3]), float(rs[4]), rs[5] as Vector3, float(rs[6]))
		if mi != null and mi.material_override is ShaderMaterial:
			_godray_mats.append(mi.material_override as ShaderMaterial)

	# 5. Sanctuary Altar & Grand Pipe Organ: Wide 2-step raised stone altar platform at back (cleanly inset from back wall)
	R30BuildingKit.add_walkable_deck(b, _mats, "ChapelAltarPlatform", Vector3(0.0, 0.16, -5.42), Vector3(10.40, 0.32, 3.76), "curb_stone", 3.2, Color(1.04, 1.01, 0.96))
	R30BuildingKit.add_walkable_deck(b, _mats, "ChapelAltarStep1", Vector3(0.0, 0.08, -3.24), Vector3(7.20, 0.16, 0.56), "plaza_flagstone", 3.0, Color.WHITE)
	R30BuildingKit.add_rug(b, _mats, "ChapelAltarRug", Vector3(0.0, 0.32, -4.75), Vector2(3.80, 2.00), 0.0, Color(0.84, 0.20, 0.18))

	# Ornate Golden Altar Table + Chalice + Twin 3-Branch Candelabras
	var altar_y: float = 0.32
	R30BuildingKit.add_furniture_box(b, _mats, "ChapelAltarBase", Vector3(0.0, altar_y + 0.46, -4.75), Vector3(2.40, 0.92, 0.90), "stone_foundation", 2.2, Color(1.04, 1.02, 0.98), 0.0, true, LAYER_SOLID)
	R30BuildingKit.add_furniture_box(b, _mats, "ChapelAltarTop", Vector3(0.0, altar_y + 0.99, -4.75), Vector3(2.76, 0.14, 1.16), "curb_stone", 2.0, Color(1.16, 1.02, 0.72), 0.0, true, LAYER_SOLID)
	R30BuildingKit.add_furniture_box(b, _mats, "ChapelAltarCloth", Vector3(0.0, altar_y + 1.09, -4.75), Vector3(0.88, 0.06, 1.20), "awning_blue_cream", 1.2, Color.WHITE, 0.0, true, LAYER_SOLID)
	R30BuildingKit.add_furniture_box(b, _mats, "ChapelAltarChalice", Vector3(0.0, altar_y + 1.27, -4.75), Vector3(0.24, 0.30, 0.24), "wood_oak_furniture", 0.5, Color(1.30, 1.06, 0.48), 0.0, false)
	R30BuildingKit.add_furniture_box(b, _mats, "ChapelAltarCrossV", Vector3(0.0, altar_y + 1.48, -5.12), Vector3(0.10, 0.72, 0.08), "wood_oak_furniture", 0.5, Color(1.30, 1.06, 0.48), 0.0, true, LAYER_SOLID)
	R30BuildingKit.add_furniture_box(b, _mats, "ChapelAltarCrossH", Vector3(0.0, altar_y + 1.62, -5.12), Vector3(0.42, 0.10, 0.12), "wood_oak_furniture", 0.5, Color(1.30, 1.06, 0.48), 0.0, true, LAYER_SOLID)
	_record_audit_local(b, "chapel_altar", "furniture", Vector3(0.0, altar_y, -4.75), Vector3(2.76, 1.40, 1.16), _bldg_floor_y(b) + altar_y)

	for sgn_cv: float in [-1.0, 1.0]:
		var sgn_c: float = sgn_cv
		var cx: float = sgn_c * 2.15
		var cz: float = -4.85
		var cn: String = "ChapelCandelabra_%s" % ("L" if sgn_c < 0.0 else "R")
		R30BuildingKit.add_furniture_box(b, _mats, cn + "_Base", Vector3(cx, altar_y + 0.10, cz), Vector3(0.54, 0.20, 0.54), "wood_oak_furniture", 1.0, Color(1.24, 1.00, 0.48), 0.0, false)
		R30BuildingKit.add_furniture_box(b, _mats, cn + "_Stem", Vector3(cx, altar_y + 0.89, cz), Vector3(0.16, 1.38, 0.16), "wood_oak_furniture", 1.0, Color(1.26, 1.02, 0.48), 0.0, false)
		R30BuildingKit.add_furniture_box(b, _mats, cn + "_Arm", Vector3(cx, altar_y + 1.625, cz), Vector3(0.78, 0.09, 0.16), "wood_oak_furniture", 1.0, Color(1.28, 1.04, 0.50), 0.0, false)
		_add_solid_box_col(b, cn + "_Col", Vector3(cx, altar_y + 0.85, cz), Vector3(0.78, 1.70, 0.54))
		for ci: int in range(-1, 2):
			var ccx: float = cx + float(ci) * 0.28
			R30BuildingKit.add_furniture_box(b, _mats, "%s_Wax_%d" % [cn, ci + 1], Vector3(ccx, altar_y + 1.80, cz), Vector3(0.08, 0.26, 0.08), "plaster_timber_cream", 0.5, Color(1.06, 1.00, 0.86), 0.0, false)
			R27Props3D._add_rot_box(int_root, _mats, "%s_Flame_%d" % [cn, ci + 1], Vector3(ccx, altar_y + 1.99, cz), Vector3(0.06, 0.12, 0.06), Vector3(0.0, 45.0, 0.0), "plaster_timber_cream", 0.5, Color(1.22, 0.94, 0.42), 1.85, false, true)
		_add_flicker_omni(int_root, cn + "_Light", Vector3(cx, altar_y + 2.15, cz + 0.30), Color("#FFBA62"), 2.35, 12.0, sgn_c * 0.9)
		_record_audit_local(b, cn.to_lower(), "furniture", Vector3(cx, altar_y, cz), Vector3(0.78, 2.00, 0.54), _bldg_floor_y(b) + altar_y)

	# Towering Golden Brass Pipe Organ against back sanctuary bay (x in [-2.52, +2.52], 2.98m clear of back windows!)
	R30BuildingKit.add_furniture_box(b, _mats, "ChapelOrganChest", Vector3(0.0, altar_y + 0.925, -6.58), Vector3(4.80, 1.85, 0.92), "timber_beam_dark", 2.8, Color.WHITE, 0.0, true, LAYER_SOLID)
	R30BuildingKit.add_furniture_box(b, _mats, "ChapelOrganCornice", Vector3(0.0, altar_y + 1.94, -6.58), Vector3(5.04, 0.18, 1.02), "wood_oak_furniture", 2.4, Color(1.18, 0.94, 0.44), 0.0, true, LAYER_SOLID)
	for pi: int in range(13):
		var t_sym: float = absf(float(pi - 6)) / 6.0
		var p_h: float = lerpf(4.30, 2.00, t_sym)
		var px: float = lerpf(-2.10, 2.10, float(pi) / 12.0)
		var pipe_y: float = altar_y + 2.03 + p_h * 0.5
		R30BuildingKit.add_furniture_box(b, _mats, "ChapelOrganPipe_%d" % pi, Vector3(px, pipe_y, -6.58), Vector3(0.24, p_h, 0.24), "wood_oak_furniture", 1.2, Color(1.28, 1.05, 0.52), 0.0, true, LAYER_SOLID)
	_record_audit_local(b, "chapel_pipe_organ", "furniture", Vector3(0.0, altar_y, -6.58), Vector3(5.04, 6.20, 1.02), _bldg_floor_y(b) + altar_y)

	# Wall Sconces on solid front/back sanctuary piers
	_add_wall_sconce(b, "back", "ChapelSconce_BL", Vector3(-4.10, 3.15, -7.60), 0.0, 1.75, 11.0)
	_add_wall_sconce(b, "back", "ChapelSconce_BR", Vector3( 4.10, 3.15, -7.60), 0.0, 1.75, 11.0)
	_add_wall_sconce(b, "front", "ChapelSconce_FL", Vector3(-3.60, 3.15,  7.60), 180.0, 1.75, 11.0)
	_add_wall_sconce(b, "front", "ChapelSconce_FR", Vector3( 3.60, 3.15,  7.60), 180.0, 1.75, 11.0)

	# 6. NPCs & Blessing Altar Interact Anchor
	_npc_anchors.append({
		"id": "clara",
		"name": "圣堂修女 克拉拉",
		"name_zh": "圣堂修女 克拉拉",
		"char_key": "clara",
		"kind": "resident",
		"role": "晨风大圣堂司铎",
		"service": "",
		"tier": "+24m",
		"pos": _local_to_world(b, Vector3(-2.35, 0.0, -2.35)),
		"yaw_deg": _local_yaw_to_world(b, 20.0),
		"lines": [
			"愿晨风的暖阳与圣堂风铃护佑你的旅途，艾伦。站在 +24m 顶冠的晨风大圣堂门前，可以俯瞰整座四层环山王都与南方海湾。",
			"金色管风琴与彩绘玻璃透下的圣光永远欢迎每位旅人——若冒险感到疲惫，请随时在祭坛前祈福疗愈！",
		],
	})
	_npc_anchors.append({
		"id": "chapel_pilgrim_a",
		"name": "圣堂祈祷者 艾莉",
		"name_zh": "圣堂祈祷者 艾莉",
		"char_key": "villager_f",
		"kind": "resident",
		"role": "巡礼祷告者",
		"service": "",
		"tier": "+24m",
		"pos": _local_to_world(b, Vector3(2.30, 0.0, 0.25)),
		"yaw_deg": _local_yaw_to_world(b, 180.0),
		"line": "听着圣坛后方黄铜管风琴的悠长和声，望着彩绘玻璃洒下的金色光柱，整颗心都安静了下来。",
	})
	_npc_anchors.append({
		"id": "chapel_pilgrim_b",
		"name": "巡礼旅人 塞缪尔",
		"name_zh": "巡礼旅人 塞缪尔",
		"char_key": "patron_b",
		"kind": "resident",
		"role": "巡礼旅人",
		"service": "",
		"tier": "+24m",
		"pos": _local_to_world(b, Vector3(-2.30, 0.0, 2.25)),
		"yaw_deg": _local_yaw_to_world(b, 180.0),
		"line": "顺着喷泉大广场北面的冠顶长阶一路登上大圣堂，八根石柱支撑起的穹顶真让人敬畏啊。",
	})
	_interact_anchors.append({
		"id": "chapel_blessing_altar",
		"kind": "cathedral_blessing",
		"service": "cathedral_blessing",
		"name": "晨风大圣堂祭坛",
		"label": "[E] 晨风大圣堂祭坛 · 祈福祝福",
		"pos": _local_to_world(b, Vector3(0.0, 0.0, -2.50)),
		"radius": 3.1,
	})
