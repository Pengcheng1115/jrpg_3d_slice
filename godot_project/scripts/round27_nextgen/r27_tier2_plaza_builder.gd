extends Node3D
class_name R27Tier2PlazaBuilder

## Round 27 Next-Gen Tier 2 Main Plateau Builder (+24.0m Arcade Market, +26.4m Fountain Plaza,
## +28.8m Skybridge & Clocktower, East Plaza Starlight/Alchemy Tower, East Waterfall Spring Channel,
## and 2nd Seamless Enterable Building: Windbell Guild Hall 14x11m).
## Strictly honors r26_city_contract.json -> tiers.tier2_main_plaza and keeps
## X in [-11.4, +11.4], Z in [-42.5, -19.2] flat at Y = 26.4m for Grand Tavern.

const R27Materials := preload("res://scripts/round27_nextgen/r27_hd2d_materials.gd")
const R27Props3D := preload("res://scripts/round27_nextgen/r27_prop_3d_library.gd")

const MARKET_Y := 24.0
const PLAZA_Y := 26.4
const SKYBRIDGE_Y := 28.8

const GUILD_CENTER := Vector3(21.5, 26.4, -24.0)
const GUILD_HALF_W := 7.0    # X in [14.5, 28.5]
const GUILD_HALF_D := 5.5    # Z in [-29.5, -18.5]
const GUILD_FLOOR_Y := 26.44
const GUILD_EAVE_Y := 30.80  # 4.36m wall height
const GUILD_PEAK_Y := 32.00  # 5.56m vaulted peak (> 5.2m headroom)
const GUILD_WALL_T := 0.38

const LAYER_WALKABLE := 1
const LAYER_SOLID := 2
const LAYER_GUARDRAIL := 32
const LAYER_CAMERA_WALL := 128

const DOOR_TRIGGER_DIST := 3.20
const DOOR_RELEASE_DIST := 3.55
const DOOR_OPEN_SEC := 0.25
const DOOR_CLOSE_SEC := 0.32
const REVEAL_SLIDE_SEC := 0.22
const HYST_XZ := 0.35

var _mats: R27Materials = null
var _root: Node3D = null
var _water_mats: Array[ShaderMaterial] = []
var _godray_mats: Array[ShaderMaterial] = []
var _fountain_particles: GPUParticles3D = null
var _fountain_droplet_tex: Texture2D = null
var _windbell_pivots: Array[Dictionary] = []
var _lantern_lights: Array[Dictionary] = []
var _anim_t: float = 0.0

# Guild Hall seamless state & cutaway groups
var _guild_root: Node3D = null
var _guild_south_cutaway: Node3D = null
var _guild_south_roof: Node3D = null
var _guild_west_cutaway: Node3D = null
var _guild_upper_roof: Node3D = null
var _guild_cam_blocker: StaticBody3D = null
var _guild_doors: Array[Dictionary] = []
var _guild_hearth_flame: Node3D = null
var _guild_hearth_light: OmniLight3D = null
var _in_guild_hall: bool = false
var _guild_south_blend: float = 0.0
var _guild_south_roof_blend: float = 0.0
var _guild_west_blend: float = 0.0
var _guild_roof_blend: float = 0.0
var _guild_indoor_blend: float = 0.0

var _shop_anchors: Array[Dictionary] = []
var _npc_anchors: Array[Dictionary] = []
var _interact_anchors: Array[Dictionary] = []
var _pigeon_anchors: Array[Vector3] = []
var _audit_items: Array[Dictionary] = []


func build(parent: Node3D, mats: R27Materials) -> void:
	_mats = mats
	_clear_state()

	_root = Node3D.new()
	_root.name = "R27Tier2MarketAndPlaza"
	parent.add_child(_root)

	_build_market_boulevard()
	_build_west_arcade_row()
	_build_east_arcade_row()
	_build_cross_street_skybridge()
	_build_grand_staircase_and_retaining()
	_build_fountain_plaza()
	_build_windbell_fountain(Vector3(0.0, PLAZA_Y, -15.0))
	_build_east_elevated_overlook_and_clocktower()
	_build_east_plaza_starlight_tower()
	_build_west_canyon_promenade()
	_build_windbell_guild_hall()
	_build_east_waterfall_spring_channel()
	_build_tier2_cliff_cladding()
	_build_tier2_godrays()
	_build_perimeter_guardrails()
	_register_anchors()


func _clear_state() -> void:
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null
	_water_mats.clear()
	_godray_mats.clear()
	_fountain_particles = null
	_windbell_pivots.clear()
	_lantern_lights.clear()
	_guild_root = null
	_guild_south_cutaway = null
	_guild_south_roof = null
	_guild_west_cutaway = null
	_guild_upper_roof = null
	_guild_cam_blocker = null
	_guild_doors.clear()
	_guild_hearth_flame = null
	_guild_hearth_light = null
	_in_guild_hall = false
	_guild_south_blend = 0.0
	_guild_south_roof_blend = 0.0
	_guild_west_blend = 0.0
	_guild_roof_blend = 0.0
	_guild_indoor_blend = 0.0
	_shop_anchors.clear()
	_npc_anchors.clear()
	_interact_anchors.clear()
	_pigeon_anchors.clear()
	_audit_items.clear()


func get_shop_anchors() -> Array[Dictionary]:
	return _shop_anchors.duplicate(true)


func get_npc_anchors() -> Array[Dictionary]:
	return _npc_anchors.duplicate(true)


func get_interact_anchors() -> Array[Dictionary]:
	return _interact_anchors.duplicate(true)


func get_pigeon_anchors() -> Array[Vector3]:
	return _pigeon_anchors.duplicate()


func get_audit_items() -> Array[Dictionary]:
	return _audit_items.duplicate(true)


func get_camera_exclude_rids() -> Array[RID]:
	var out: Array[RID] = []
	if _guild_cam_blocker != null and is_instance_valid(_guild_cam_blocker):
		out.append(_guild_cam_blocker.get_rid())
	return out


func get_door_states() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d in _guild_doors:
		out.append({
			"id": str(d["id"]),
			"open_ratio": float(d["open_ratio"]),
			"is_open": bool(d["is_open"]),
		})
	return out


func step_animations(dt: float) -> void:
	var step_dt := clampf(dt, 0.0, 0.1)
	_anim_t += step_dt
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
			ol.light_energy = base_e * (0.94 + 0.06 * sin(_anim_t * 4.5 + ph))

	if _guild_hearth_flame != null and is_instance_valid(_guild_hearth_flame):
		_guild_hearth_flame.scale = Vector3(
			1.0 + 0.07 * sin(_anim_t * 9.5),
			0.92 + 0.16 * sin(_anim_t * 13.5),
			1.0 + 0.07 * cos(_anim_t * 11.0)
		)
	if _guild_hearth_light != null and is_instance_valid(_guild_hearth_light):
		_guild_hearth_light.light_energy = 3.20 * (0.92 + 0.08 * sin(_anim_t * 7.6) + 0.04 * cos(_anim_t * 14.2))


func update_guild_hall_state(player_pos: Vector3, party_pos: Array[Vector3], dt: float) -> Dictionary:
	# Spatial containment with 0.35m hysteresis inside Guild Hall X in [14.5, 28.5], Z in [-29.5, -18.5]
	var min_x := GUILD_CENTER.x - GUILD_HALF_W + 0.18
	var max_x := GUILD_CENTER.x + GUILD_HALF_W - 0.18
	var min_z := GUILD_CENTER.z - GUILD_HALF_D + 0.18
	var max_z := GUILD_CENTER.z + GUILD_HALF_D - 0.18
	var valid_y := (player_pos.y >= GUILD_FLOOR_Y - 0.6) and (player_pos.y <= GUILD_PEAK_Y + 0.5)

	if _in_guild_hall:
		_in_guild_hall = (
			player_pos.x >= (min_x - HYST_XZ) and player_pos.x <= (max_x + HYST_XZ)
			and player_pos.z >= (min_z - HYST_XZ) and player_pos.z <= (max_z + HYST_XZ)
			and valid_y
		)
	else:
		_in_guild_hall = (
			player_pos.x >= min_x and player_pos.x <= max_x
			and player_pos.z >= min_z and player_pos.z <= max_z
			and valid_y
		)

	# Animate West double oak door on proximity
	var all_party: Array[Vector3] = [player_pos]
	for pp in party_pos:
		all_party.append(pp)

	var any_near_door := false
	for d in _guild_doors:
		var dpos := d["world_pos"] as Vector3
		var is_open := bool(d["is_open"])
		var trig := DOOR_RELEASE_DIST if is_open else DOOR_TRIGGER_DIST
		var near := false
		for p in all_party:
			if absf(p.y - dpos.y) <= 2.30 and Vector2(p.x - dpos.x, p.z - dpos.z).length() <= trig:
				near = true
				break
		if near:
			any_near_door = true
		d["is_open"] = near

		var ratio := float(d["open_ratio"])
		if dt >= 0.45:
			ratio = 1.0 if near else 0.0
		else:
			var rate := clampf(dt, 0.0, 0.1) / (DOOR_OPEN_SEC if near else DOOR_CLOSE_SEC)
			ratio = move_toward(ratio, 1.0 if near else 0.0, rate)
		d["open_ratio"] = ratio

		var ease := ratio * ratio * (3.0 - 2.0 * ratio)
		var open_rad := deg_to_rad(92.0) * ease
		var piv_l := d["piv_l"] as Node3D
		var piv_r := d["piv_r"] as Node3D
		if piv_l != null:
			piv_l.rotation.y = -open_rad
		if piv_r != null:
			piv_r.rotation.y = open_rad
		var cbody := d["closed_body"] as StaticBody3D
		if cbody != null:
			cbody.collision_layer = LAYER_SOLID if ratio < 0.15 else 0

	# Camera-aware cutaway for West & South facades + South roof slope
	var cam_fwd := Vector3(0.0, 0.0, -1.0)
	var cam_pos := player_pos + Vector3(0.0, 3.0, 6.0)
	if is_inside_tree() and get_viewport() != null:
		var acam := get_viewport().get_camera_3d()
		if acam != null:
			cam_pos = acam.global_position
			var b := acam.global_transform.basis
			var f := Vector3(-b.z.x, 0.0, -b.z.z)
			if f.length_squared() > 0.0001:
				cam_fwd = f.normalized()

	var hide_south := _in_guild_hall and (cam_fwd.z < 0.35 or cam_pos.z > (GUILD_CENTER.z + GUILD_HALF_D - 1.2))
	var hide_south_roof := _in_guild_hall and (cam_pos.z > (GUILD_CENTER.z + GUILD_HALF_D - 1.5) or cam_pos.y > (GUILD_EAVE_Y - 0.15))
	var hide_west := _in_guild_hall and (cam_fwd.x > 0.25 or cam_pos.x < (GUILD_CENTER.x - GUILD_HALF_W + 1.2))
	var hide_north_roof := _in_guild_hall and (cam_fwd.z > 0.45 and cam_pos.z < (GUILD_CENTER.z - GUILD_HALF_D + 0.8))

	var s_tgt := 1.0 if hide_south else 0.0
	var sr_tgt := 1.0 if hide_south_roof else 0.0
	var w_tgt := 1.0 if hide_west else 0.0
	var r_tgt := 1.0 if hide_north_roof else 0.0
	var i_tgt := 1.0 if _in_guild_hall else 0.0

	if dt >= 0.45:
		_guild_south_blend = s_tgt
		_guild_south_roof_blend = sr_tgt
		_guild_west_blend = w_tgt
		_guild_roof_blend = r_tgt
		_guild_indoor_blend = i_tgt
	else:
		var rstep := clampf(dt, 0.0, 0.1) / REVEAL_SLIDE_SEC
		_guild_south_blend = move_toward(_guild_south_blend, s_tgt, rstep)
		_guild_south_roof_blend = move_toward(_guild_south_roof_blend, sr_tgt, rstep)
		_guild_west_blend = move_toward(_guild_west_blend, w_tgt, rstep)
		_guild_roof_blend = move_toward(_guild_roof_blend, r_tgt, rstep)
		_guild_indoor_blend = move_toward(_guild_indoor_blend, i_tgt, rstep)

	_apply_reveal(_guild_south_cutaway, _guild_south_blend, Vector3(0.0, -6.5, 0.0))
	_apply_reveal(_guild_south_roof, _guild_south_roof_blend, Vector3(0.0, 5.5, 0.0))
	_apply_reveal(_guild_west_cutaway, _guild_west_blend, Vector3(0.0, -6.5, 0.0))
	_apply_reveal(_guild_upper_roof, _guild_roof_blend, Vector3(0.0, 5.5, 0.0))

	if _guild_cam_blocker != null:
		_guild_cam_blocker.collision_layer = 0 if (_in_guild_hall or any_near_door) else LAYER_CAMERA_WALL

	return {
		"in_guild": _in_guild_hall,
		"in_guild_hall": _in_guild_hall,
		"in_seamless_interior": _in_guild_hall,
		"building_id": "guild_hall",
		"floor_idx": 0,
		"room_title": "晨风冒险者行会 · 书屋" if _in_guild_hall else "",
		"recommended_cam_dist": 7.2,
		"recommended_cam_pitch": -20.0,
		"recommended_cam_fov": 50.0,
		"indoor_blend": _guild_indoor_blend * 0.85,
		"active_cam_blocker_rid": _guild_cam_blocker.get_rid() if (_guild_cam_blocker != null and _guild_cam_blocker.collision_layer != 0) else RID(),
	}


func _apply_reveal(grp: Node3D, blend: float, slide: Vector3) -> void:
	if grp == null or not is_instance_valid(grp):
		return
	var t := clampf(blend, 0.0, 1.0)
	var ease := t * t * (3.0 - 2.0 * t)
	grp.position = slide * ease
	grp.visible = t < 0.99


# ---------------------------------------------------------------------------
# Thin Centralized Material/Batch Helpers
# ---------------------------------------------------------------------------
func _box(
	parent: Node3D,
	pname: String,
	pos: Vector3,
	size: Vector3,
	tex_key: String,
	tile_m: float = 4.0,
	tint: Color = Color.WHITE,
	add_col: bool = true,
	col_layer: int = 2,
	static_batch: bool = true
) -> MeshInstance3D:
	if static_batch:
		return _mats.add_textured_box(parent, pname, pos, size, tex_key, tile_m, tint, add_col, col_layer)
	return _mats.add_textured_box(parent, pname, pos, size, tex_key, tile_m, tint, add_col, col_layer, false)


func _panel(
	parent: Node3D,
	pname: String,
	pos: Vector3,
	size: Vector3,
	tex_key: String,
	u_span: float,
	v_span: float,
	tint: Color = Color.WHITE,
	emissive: float = 0.0,
	add_col: bool = false,
	col_layer: int = 2,
	static_batch: bool = true
) -> MeshInstance3D:
	return _mats.add_panel_box(parent, pname, pos, size, tex_key, u_span, v_span, tint, emissive, add_col, col_layer, 0.0, static_batch)


func _roof(
	parent: Node3D,
	rname: String,
	pos: Vector3,
	width_x: float,
	depth_z: float,
	ridge_h: float,
	yaw_deg: float = 0.0,
	tex_key: String = "roof_terracotta",
	tile_m: float = 4.0,
	tint: Color = Color.WHITE,
	ridge_along_x: bool = true,
	add_col: bool = false,
	gable_tex: String = "plaster_timber_cream",
	static_batch: bool = true
) -> MeshInstance3D:
	if static_batch:
		return _mats.add_sloped_roof(parent, rname, pos, width_x, depth_z, ridge_h, yaw_deg, tex_key, tile_m, tint, ridge_along_x, add_col, gable_tex)
	return _mats.add_sloped_roof(parent, rname, pos, width_x, depth_z, ridge_h, yaw_deg, tex_key, tile_m, tint, ridge_along_x, add_col, gable_tex, false)


func _stair(
	parent: Node3D,
	sname: String,
	p0: Vector3,
	p1: Vector3,
	width_m: float,
	steps: int,
	tread_tex: String = "plaza_flagstone",
	riser_tex: String = "stone_foundation",
	tile_m: float = 4.0,
	add_ramp: bool = true
) -> Node3D:
	return _mats.add_stair_flight(parent, sname, p0, p1, width_m, steps, tread_tex, riser_tex, tile_m, add_ramp)


func _add_xform_box(
	parent: Node3D,
	bname: String,
	center: Vector3,
	rot_deg: Vector3,
	size: Vector3,
	tex_key: String,
	tile_m: float = 4.0,
	tint: Color = Color.WHITE,
	double_sided: bool = false,
	add_col: bool = false,
	col_layer: int = 2
) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b := Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z)))
	var hx := maxf(0.002, size.x * 0.5)
	var hy := maxf(0.002, size.y * 0.5)
	var hz := maxf(0.002, size.z * 0.5)
	var safe_t := maxf(0.25, tile_m)
	var ux := size.x / safe_t
	var uy := size.y / safe_t
	var uz := size.z / safe_t
	var c := [
		b * Vector3(-hx, -hy, -hz), b * Vector3( hx, -hy, -hz),
		b * Vector3( hx,  hy, -hz), b * Vector3(-hx,  hy, -hz),
		b * Vector3(-hx, -hy,  hz), b * Vector3( hx, -hy,  hz),
		b * Vector3( hx,  hy,  hz), b * Vector3(-hx,  hy,  hz),
	]
	_emit_quad_st(st, c[5], c[6], c[2], c[1], b * Vector3(1, 0, 0), Vector2(0, uy), Vector2(0, 0), Vector2(uz, 0), Vector2(uz, uy))
	_emit_quad_st(st, c[0], c[3], c[7], c[4], b * Vector3(-1, 0, 0), Vector2(0, uy), Vector2(0, 0), Vector2(uz, 0), Vector2(uz, uy))
	_emit_quad_st(st, c[3], c[2], c[6], c[7], b * Vector3(0, 1, 0), Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uz), Vector2(0, uz))
	_emit_quad_st(st, c[4], c[5], c[1], c[0], b * Vector3(0, -1, 0), Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uz), Vector2(0, uz))
	_emit_quad_st(st, c[4], c[7], c[6], c[5], b * Vector3(0, 0, 1), Vector2(0, uy), Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uy))
	_emit_quad_st(st, c[1], c[2], c[3], c[0], b * Vector3(0, 0, -1), Vector2(0, uy), Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uy))
	st.generate_tangents()
	var mesh := st.commit()
	if mesh != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, _mats.get_world_mat(tex_key, Vector2.ONE, tint, false, double_sided))
	var mi := MeshInstance3D.new()
	mi.name = bname
	mi.mesh = mesh
	mi.position = center
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	if add_col:
		_mats.add_box_collider(mi, size, col_layer, bname + "_Col")
	return mi


func _emit_tri_st(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, nrm: Vector3, uv0: Vector2, uv1: Vector2, uv2: Vector2) -> void:
	st.set_normal(nrm)
	st.set_uv(uv0)
	st.add_vertex(p0)
	st.set_normal(nrm)
	st.set_uv(uv1)
	st.add_vertex(p1)
	st.set_normal(nrm)
	st.set_uv(uv2)
	st.add_vertex(p2)


func _emit_quad_st(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, nrm: Vector3, uv0: Vector2, uv1: Vector2, uv2: Vector2, uv3: Vector2) -> void:
	_emit_tri_st(st, p0, p1, p2, nrm, uv0, uv1, uv2)
	_emit_tri_st(st, p0, p2, p3, nrm, uv0, uv2, uv3)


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


func _add_streetlamp(parent: Node3D, l_name: String, base_pos: Vector3, light_energy: float = 1.15, range_m: float = 8.0, phase: float = 0.0) -> void:
	_box(parent, l_name + "_Plinth", base_pos + Vector3(0.0, 0.22, 0.0), Vector3(0.38, 0.44, 0.38), "stone_foundation", 2.0, Color.WHITE, true, 2, true)
	_box(parent, l_name + "_Post", base_pos + Vector3(0.0, 1.79, 0.0), Vector3(0.16, 2.70, 0.16), "timber_beam_dark", 2.0, Color.WHITE, true, 2, true)
	_box(parent, l_name + "_Arm", base_pos + Vector3(0.0, 3.06, 0.0), Vector3(0.46, 0.12, 0.14), "timber_beam_dark", 2.0, Color.WHITE, false, 2, true)
	R27Props3D.add_3d_lantern(parent, _mats, l_name + "_Lantern3D", base_pos + Vector3(0.0, 2.48, 0.0), 0.46, 0.56, 1.45, true)

	var ol := OmniLight3D.new()
	ol.name = l_name + "_Light"
	ol.position = base_pos + Vector3(0.0, 2.80, 0.0)
	ol.light_color = Color("#FFD288")
	ol.light_energy = light_energy
	ol.omni_range = range_m
	ol.omni_attenuation = 1.25
	ol.shadow_enabled = false
	parent.add_child(ol)
	_lantern_lights.append({"light": ol, "base_energy": light_energy, "phase": phase})
	_record_audit(l_name, "prop", base_pos, Vector3(0.42, 3.2, 0.42), base_pos.y, parent)


func _add_hanging_windbell(parent: Node3D, b_name: String, pivot_pos: Vector3, phase: float) -> void:
	var pivot := Node3D.new()
	pivot.name = b_name
	pivot.position = pivot_pos
	parent.add_child(pivot)
	_box(pivot, "Cord", Vector3(0.0, -0.14, 0.0), Vector3(0.04, 0.28, 0.04), "timber_beam_dark", 2.0, Color.WHITE, false, 2, false)
	_box(pivot, "BellBody", Vector3(0.0, -0.34, 0.0), Vector3(0.18, 0.20, 0.18), "wood_oak_furniture", 0.6, Color(1.32, 1.06, 0.52), false, 2, false)
	_box(pivot, "Tag", Vector3(0.0, -0.56, 0.0), Vector3(0.09, 0.24, 0.02), "awning_red_cream", 1.0, Color.WHITE, false, 2, false)
	_windbell_pivots.append({"node": pivot, "phase": phase})


func _add_water_quad(parent: Node3D, w_name: String, center_pos: Vector3, size_xz: Vector2, radial: bool, flow_dir: Vector2, px_density: float, foam_w: float, alpha: float = 0.94) -> MeshInstance3D:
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


func _add_water_disc(parent: Node3D, w_name: String, center_pos: Vector3, radius_m: float, segments: int, radial: bool, flow_dir: Vector2, px_density: float, foam_w: float, alpha: float = 0.94) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := maxi(8, segments)
	var n_up := Vector3(0.0, 1.0, 0.0)
	for i in range(segs):
		var a0 := float(i) / float(segs) * TAU
		var a1 := float(i + 1) / float(segs) * TAU
		var c0 := cos(a0)
		var s0 := sin(a0)
		var c1 := cos(a1)
		var s1 := sin(a1)
		st.set_normal(n_up)
		st.set_uv(Vector2(0.5, 0.5))
		st.add_vertex(Vector3.ZERO)
		st.set_normal(n_up)
		st.set_uv(Vector2(0.5 + 0.5 * c0, 0.5 + 0.5 * s0))
		st.add_vertex(Vector3(c0 * radius_m, 0.0, s0 * radius_m))
		st.set_normal(n_up)
		st.set_uv(Vector2(0.5 + 0.5 * c1, 0.5 + 0.5 * s1))
		st.add_vertex(Vector3(c1 * radius_m, 0.0, s1 * radius_m))
	st.generate_tangents()
	var mesh := st.commit()
	var mat := _mats.get_emerald_water_mat(radial, flow_dir, px_density, foam_w, alpha)
	_water_mats.append(mat)

	var mi := MeshInstance3D.new()
	mi.name = w_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = center_pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(mi)
	_mats.mark_no_batch(mi)
	return mi


func _add_oak_tree(parent: Node3D, t_name: String, base_pos: Vector3, canopy_scale: float = 1.0, yaw_deg: float = 0.0) -> void:
	var tree := R27Props3D.add_3d_oak_organic(parent, _mats, t_name, base_pos, canopy_scale, yaw_deg)
	var cw := 4.4 * canopy_scale
	var ch := 6.2 * canopy_scale
	_record_audit(t_name, "tree", base_pos, Vector3(cw * 0.65, ch, cw * 0.65), base_pos.y, tree)


func _add_pine_tree(parent: Node3D, p_name: String, base_pos: Vector3, scale_f: float, yaw_deg: float, cluster: bool) -> void:
	var pine := (
		R27Props3D.add_3d_pine_cluster(parent, _mats, p_name, base_pos, scale_f, yaw_deg)
		if cluster
		else R27Props3D.add_3d_pine_tall(parent, _mats, p_name, base_pos, scale_f, yaw_deg)
	)
	var h := (7.5 if cluster else 8.5) * scale_f
	_record_audit(p_name, "tree", base_pos, Vector3(3.6 * scale_f, h, 3.6 * scale_f), base_pos.y, pine)


func _add_3d_fruit_basket(parent: Node3D, b_name: String, base_pos: Vector3, scale_m: float = 1.0, yaw_deg: float = 0.0) -> void:
	var g := Node3D.new()
	g.name = b_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	var s := scale_m
	R27Props3D._add_rot_box(g, _mats, "Crate", Vector3(0.0, 0.10 * s, 0.0), Vector3(0.56 * s, 0.20 * s, 0.44 * s), Vector3.ZERO, "wood_oak_furniture", 1.2, Color(0.90, 0.76, 0.58), 0.0, false, true)
	var orange_m := R27Props3D._get_faceted_blob_mesh(_mats, Vector3(0.068 * s, 0.064 * s, 0.068 * s), 2, 6, "plaster_warm_ochre", 0.5, Color(1.16, 0.68, 0.20))
	var apple_m := R27Props3D._get_faceted_blob_mesh(_mats, Vector3(0.062 * s, 0.060 * s, 0.062 * s), 2, 6, "awning_red_cream", 0.5, Color(1.10, 0.30, 0.26))
	var melon_m := R27Props3D._get_faceted_blob_mesh(_mats, Vector3(0.095 * s, 0.075 * s, 0.080 * s), 3, 6, "grass_terrace_wheat", 0.7, Color(0.46, 0.84, 0.34))
	var pts_o: Array[Vector3] = [Vector3(-0.14 * s, 0.23 * s, -0.08 * s), Vector3(-0.02 * s, 0.24 * s, -0.09 * s), Vector3(-0.08 * s, 0.29 * s, 0.02 * s), Vector3(0.11 * s, 0.23 * s, -0.07 * s)]
	for oi in range(pts_o.size()):
		R27Props3D._spawn_mesh(g, _mats, "Orange_%d" % oi, orange_m, pts_o[oi], Vector3.ZERO, false, true)
	var pts_a: Array[Vector3] = [Vector3(-0.15 * s, 0.23 * s, 0.08 * s), Vector3(0.02 * s, 0.24 * s, 0.09 * s), Vector3(0.07 * s, 0.29 * s, -0.02 * s)]
	for ai in range(pts_a.size()):
		R27Props3D._spawn_mesh(g, _mats, "Apple_%d" % ai, apple_m, pts_a[ai], Vector3.ZERO, false, true)
	R27Props3D._spawn_mesh(g, _mats, "Melon", melon_m, Vector3(0.15 * s, 0.25 * s, 0.07 * s), Vector3(0.0, 24.0, 0.0), false, true)


func _add_3d_loaves_and_jars(parent: Node3D, j_name: String, base_pos: Vector3, scale_m: float = 1.0, yaw_deg: float = 0.0) -> void:
	var g := Node3D.new()
	g.name = j_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	var s := scale_m
	var tray_m := R27Props3D._add_rot_box(g, _mats, "Tray", Vector3(0.0, 0.025 * s, 0.0), Vector3(0.66 * s, 0.05 * s, 0.42 * s), Vector3.ZERO, "wood_oak_furniture", 1.0, Color(0.84, 0.70, 0.52), 0.0, false, true)
	if tray_m != null:
		pass
	var loaf_m := R27Props3D._get_faceted_blob_mesh(_mats, Vector3(0.11 * s, 0.07 * s, 0.075 * s), 3, 6, "plaster_warm_ochre", 0.5, Color(1.12, 0.80, 0.40))
	for li in range(3):
		var lx := -0.17 * s + float(li) * 0.14 * s
		var lz := -0.07 * s if (li % 2 == 0) else 0.07 * s
		R27Props3D._spawn_mesh(g, _mats, "Loaf_%d" % li, loaf_m, Vector3(lx, 0.095 * s, lz), Vector3(0.0, float(li) * 28.0, 0.0), false, true)
	var jar_prof := [Vector2(0.0, 0.0), Vector2(0.055 * s, 0.01 * s), Vector2(0.072 * s, 0.11 * s), Vector2(0.042 * s, 0.18 * s), Vector2(0.052 * s, 0.21 * s)]
	var jar_amber_m := R27Props3D._get_lathe_mesh(_mats, jar_prof, 8, "plaster_warm_ochre", 0.5, Color(1.06, 0.72, 0.34))
	var jar_jade_m := R27Props3D._get_lathe_mesh(_mats, jar_prof, 8, "plaster_sage_trim", 0.5, Color(0.46, 0.82, 0.66))
	R27Props3D._spawn_mesh(g, _mats, "JarA", jar_amber_m, Vector3(0.18 * s, 0.05 * s, -0.08 * s), Vector3.ZERO, false, true)
	R27Props3D._spawn_mesh(g, _mats, "JarB", jar_jade_m, Vector3(0.24 * s, 0.05 * s, 0.09 * s), Vector3.ZERO, false, true)


func _add_3d_spice_sacks_and_cloth(parent: Node3D, s_name: String, base_pos: Vector3, scale_m: float = 1.0, yaw_deg: float = 0.0) -> void:
	var g := Node3D.new()
	g.name = s_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	var s := scale_m
	R27Props3D._add_rot_box(g, _mats, "Pallet", Vector3(0.0, 0.04 * s, 0.0), Vector3(0.76 * s, 0.08 * s, 0.50 * s), Vector3.ZERO, "wood_oak_furniture", 1.2, Color(0.82, 0.68, 0.50), 0.0, false, true)
	var sack_m := R27Props3D._get_faceted_blob_mesh(_mats, Vector3(0.14 * s, 0.19 * s, 0.13 * s), 3, 7, "plaster_warm_ochre", 0.6, Color(0.82, 0.68, 0.48))
	var sack2_m := R27Props3D._get_faceted_blob_mesh(_mats, Vector3(0.13 * s, 0.16 * s, 0.12 * s), 3, 7, "plaster_timber_cream", 0.6, Color(0.78, 0.70, 0.56))
	R27Props3D._spawn_mesh(g, _mats, "SpiceSackA", sack_m, Vector3(-0.18 * s, 0.24 * s, -0.05 * s), Vector3(4.0, 18.0, -5.0), false, true)
	R27Props3D._spawn_mesh(g, _mats, "SpiceSackB", sack2_m, Vector3(-0.02 * s, 0.21 * s, 0.09 * s), Vector3(-6.0, -24.0, 4.0), false, true)
	R27Props3D._add_rot_box(g, _mats, "ClothBoltA", Vector3(0.18 * s, 0.12 * s, -0.09 * s), Vector3(0.28 * s, 0.08 * s, 0.18 * s), Vector3(0.0, 10.0, 0.0), "awning_teal_gold", 0.8, Color(0.84, 0.90, 0.88), 0.0, false, true)
	R27Props3D._add_rot_box(g, _mats, "ClothBoltB", Vector3(0.18 * s, 0.20 * s, -0.07 * s), Vector3(0.26 * s, 0.08 * s, 0.16 * s), Vector3(0.0, -14.0, 0.0), "awning_red_cream", 0.8, Color(0.88, 0.72, 0.68), 0.0, false, true)
	R27Props3D._add_rot_box(g, _mats, "ClothBoltC", Vector3(0.20 * s, 0.12 * s, 0.11 * s), Vector3(0.24 * s, 0.075 * s, 0.15 * s), Vector3(0.0, 6.0, 0.0), "awning_blue_cream", 0.8, Color(0.76, 0.84, 0.92), 0.0, false, true)


func _get_fountain_droplet_texture() -> Texture2D:
	if _fountain_droplet_tex != null:
		return _fountain_droplet_tex
	var sz := 16
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz - 1) * 0.5
	for y in range(sz):
		for x in range(sz):
			var d := Vector2((float(x) - half) / half, (float(y) - half) / half).length()
			var a := clampf(1.0 - smoothstep_f(0.15, 0.96, d), 0.0, 1.0)
			img.set_pixel(x, y, Color(0.92, 0.99, 1.0, a))
	_fountain_droplet_tex = ImageTexture.create_from_image(img)
	return _fountain_droplet_tex


func smoothstep_f(e0: float, e1: float, x: float) -> float:
	var t := clampf((x - e0) / maxf(0.0001, e1 - e0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


# ---------------------------------------------------------------------------
# 1. South Covered Arcade Market Boulevard (Y = 24.0m, Z in [-4.0, +20.0])
# ---------------------------------------------------------------------------
func _build_market_boulevard() -> void:
	var g := _make_group("Tier2_ArcadeBoulevard")
	var y := MARKET_Y

	# Main 9.6m wide Cobble Street + West/East 9.2m wide Flagstone Arcades (Z in [-4.0, +20.0], top = 24.0m)
	_box(g, "MainCobbleRoad", Vector3(0.0, y - 0.50, 8.0), Vector3(9.6, 1.00, 24.0), "cobble_street", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "WestArcadeFloor", Vector3(-9.4, y - 0.50, 8.0), Vector3(9.2, 1.00, 24.0), "plaza_flagstone", 4.0, Color(0.98, 0.96, 0.94), true, LAYER_WALKABLE)
	_box(g, "EastArcadeFloor", Vector3(9.4, y - 0.50, 8.0), Vector3(9.2, 1.00, 24.0), "plaza_flagstone", 4.0, Color(0.98, 0.96, 0.94), true, LAYER_WALKABLE)
	_box(g, "EastSkywalkArrivalDeck", Vector3(17.0, y - 0.50, 17.65), Vector3(6.0, 1.00, 4.30), "plaza_flagstone", 4.0, Color(0.98, 0.96, 0.94), true, LAYER_WALKABLE)
	_box(g, "EastSkywalkArrivalPier", Vector3(17.0, 19.0, 17.65), Vector3(4.8, 9.0, 3.6), "cliff_rock_strata", 6.0, Color.WHITE, true, LAYER_SOLID)

	# Recessed Mountain Bastion Core (clad by sculpted cliff_strata GLBs in _build_tier2_cliff_cladding!)
	_box(g, "MarketCliffSkirt", Vector3(0.0, 17.5, 7.6), Vector3(26.6, 11.4, 22.6), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)

	# Central Inlaid Flagstone Runner & Crosswalks
	_box(g, "CenterStoneRunner", Vector3(0.0, y + 0.008, 7.8), Vector3(1.8, 0.016, 22.0), "plaza_flagstone", 4.0, Color(0.90, 0.85, 0.78), false, LAYER_WALKABLE)
	for cz: float in [11.2, 4.0, -2.0]:
		_box(g, "Crosswalk_%.1f" % cz, Vector3(0.0, y + 0.010, cz), Vector3(8.2, 0.020, 1.7), "plaza_flagstone", 4.0, Color(0.88, 0.83, 0.76), false, LAYER_WALKABLE)

	# Raised Stone Curbs between open shop entryways (warmed/darkened weathered stone so curbs don't blow out white!)
	for sx: float in [-4.92, 4.92]:
		var side_tag := "W" if sx < 0.0 else "E"
		for seg in [[15.8, 13.8], [8.2, 6.2], [0.8, -0.4]]:
			var z0 := float(seg[1])
			var z1 := float(seg[0])
			var cz := (z0 + z1) * 0.5
			_box(g, "Curb_%s_%.1f" % [side_tag, cz], Vector3(sx, y + 0.05, cz), Vector3(0.32, 0.10, z1 - z0), "curb_stone", 3.0, Color(0.68, 0.62, 0.54), false, LAYER_SOLID)

	# Street Drainage Rills + Iron-Stone Grates + Subtle Moss Patches (dark wet slate channel so zero white foam glare!)
	for side_x: float in [-4.35, 4.35]:
		var tag := "W" if side_x < 0.0 else "E"
		_box(g, "DrainRill_%s" % tag, Vector3(side_x, y + 0.004, 7.6), Vector3(0.38, 0.012, 22.0), "water_stone_moss", 2.8, Color(0.34, 0.44, 0.42), false, LAYER_WALKABLE)
		_box(g, "DrainCurbStrip_%s" % tag, Vector3(side_x + (0.24 if side_x > 0.0 else -0.24), y + 0.016, 7.6), Vector3(0.14, 0.028, 22.0), "curb_stone", 2.5, Color(0.66, 0.60, 0.52), false, LAYER_WALKABLE)
		for gz: float in [13.0, 7.0, 0.5]:
			_box(g, "DrainGrate_%s_%.0f" % [tag, gz], Vector3(side_x, y + 0.014, gz), Vector3(0.46, 0.022, 0.72), "curb_stone", 1.5, Color(0.56, 0.58, 0.62), false, LAYER_WALKABLE)
			_box(g, "MossPatch_%s_%.0f" % [tag, gz], Vector3(side_x * 1.06, y + 0.006, gz + 1.2), Vector3(0.55, 0.012, 1.15), "dirt_path_moss", 2.0, Color.WHITE, false, LAYER_WALKABLE)

	# 8 Warm Glowing Streetlamps flanking Boulevard
	var lamp_zs := [14.8, 9.6, 1.8, -2.6]
	for i in range(lamp_zs.size()):
		var lz := float(lamp_zs[i])
		_add_streetlamp(g, "MarketLamp_W_%d" % i, Vector3(-4.52, y, lz), 1.55, 8.6, float(i) * 0.9)
		_add_streetlamp(g, "MarketLamp_E_%d" % i, Vector3(4.52, y, lz), 1.55, 8.6, float(i) * 0.9 + 1.4)

	# South Market Gateway Archway (Z = +19.5)
	_mats.add_arch_opening(g, "SouthMarketGateArch", Vector3(0.0, y, 19.5), 6.2, 4.8, 1.1, 0.0, "stone_foundation", "timber_beam_dark", 4.0, true)
	_box(g, "SouthGateWallW", Vector3(-8.8, y + 2.3, 19.5), Vector3(10.0, 4.6, 1.0), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "SouthGateEastLintel", Vector3(9.2, y + 4.4, 19.5), Vector3(9.6, 0.85, 1.0), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "SouthGateEastPierMid", Vector3(9.2, y + 2.1, 19.5), Vector3(0.8, 4.2, 1.0), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "SouthGateEastPierOuter", Vector3(13.6, y + 2.1, 19.5), Vector3(0.8, 4.2, 1.0), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_roof(g, "SouthGateRoof", Vector3(0.0, y + 5.5, 19.5), 9.0, 2.2, 1.6, 0.0, "roof_slate_blue", 2.0, Color.WHITE, true, false, "plaster_timber_cream")
	R27Props3D.add_3d_pennant_banner(g, _mats, "SouthGateBannerL", Vector3(-3.8, y + 3.4, 18.85), 0.72, 1.35, 0.0, "crimson_gold", true)
	R27Props3D.add_3d_pennant_banner(g, _mats, "SouthGateBannerR", Vector3(3.8, y + 3.4, 18.85), 0.72, 1.35, 0.0, "crimson_gold", true)

	# 3 Overhead Festival Windbell Pennant Lines spanning across Boulevard
	var line_zs := [14.0, 7.2, -0.8]
	for li in range(line_zs.size()):
		var pz := float(line_zs[li])
		_box(g, "FestivalRope_%d" % li, Vector3(0.0, y + 4.65, pz), Vector3(10.0, 0.05, 0.05), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)
		for bi in range(7):
			var bx := -3.6 + float(bi) * 1.2
			var sag := -0.24 * sin(float(bi + 1) / 8.0 * PI)
			var p_style := "crimson_gold" if (li + bi) % 2 == 0 else "teal_festival"
			R27Props3D.add_3d_pennant_banner(g, _mats, "Pennant_%d_%d" % [li, bi], Vector3(bx, y + 3.85 + sag, pz), 0.65, 0.78, 0.0, p_style, true)
			if bi % 2 == 1:
				_add_hanging_windbell(g, "LineBell_%d_%d" % [li, bi], Vector3(bx + 0.45, y + 4.60 + sag, pz), float(li + bi) * 0.7)

	# 3 High Overhead Clotheslines / Festival Drape Lines strung between 2F Arcade facades (Y = 29.65m, high & clear!)
	var cloth_specs := [
		[Vector3(-4.45, y + 5.65, 16.4), Vector3(4.45, y + 5.65, 16.2), 0.48, 11],
		[Vector3(-4.45, y + 5.75, 9.8),  Vector3(4.45, y + 5.75, 9.5),  0.54, 23],
		[Vector3(-4.45, y + 5.65, 1.2),  Vector3(4.45, y + 5.65, 1.4),  0.50, 37],
	]
	for ci in range(cloth_specs.size()):
		var cs := cloth_specs[ci] as Array
		R27Props3D.add_3d_clothesline(
			g, _mats, "MarketClothesline_%d" % ci,
			cs[0] as Vector3, cs[1] as Vector3, float(cs[2]), int(cs[3]), true
		)


func _build_west_arcade_row() -> void:
	var g := _make_group("Tier2_WestArcadeRow")
	var y := MARKET_Y

	_box(g, "WestBackWall", Vector3(-9.8, y + 3.7, 6.4), Vector3(0.55, 7.4, 20.6), "plaster_timber_cream", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "WestRearTownVolume", Vector3(-11.7, y + 3.6, 6.4), Vector3(3.4, 7.2, 20.4), "plaster_timber_cream", 4.0, Color(0.95, 0.94, 0.92), true, LAYER_SOLID)
	_box(g, "WestBackPlinth", Vector3(-11.4, y + 0.75, 6.4), Vector3(3.9, 1.5, 20.6), "stone_foundation", 4.0, Color.WHITE, false, LAYER_SOLID)

	for div_z: float in [16.2, 7.6, 0.5, -3.9]:
		_box(g, "WestShopDivider_%.1f" % div_z, Vector3(-7.4, y + 1.85, div_z), Vector3(4.6, 3.7, 0.36), "plaster_timber_cream", 4.0, Color.WHITE, true, LAYER_SOLID)
		_box(g, "WestDividerTrim_%.1f" % div_z, Vector3(-7.4, y + 0.55, div_z), Vector3(4.64, 1.10, 0.40), "stone_foundation", 4.0, Color.WHITE, false, LAYER_SOLID)

	var post_zs := [16.0, 13.6, 9.0, 7.6, 5.5, 1.6, 0.5, -1.2, -3.8]
	for pzi in range(post_zs.size()):
		var pz := float(post_zs[pzi])
		_box(g, "WestPostBase_%d" % pzi, Vector3(-5.05, y + 0.22, pz), Vector3(0.46, 0.44, 0.46), "stone_foundation", 2.0, Color.WHITE, true, LAYER_SOLID)
		_mats.add_cylinder_pillar(g, "WestPost_%d" % pzi, Vector3(-5.05, y + 0.44, pz), 0.16, 3.06, "timber_beam_dark", 8, 2.0, Color.WHITE, true, LAYER_SOLID)

	# Upper 2F Facade (Y = 27.5..31.2)
	_box(g, "West2F_FloorSlab", Vector3(-7.1, y + 3.62, 6.2), Vector3(5.8, 0.28, 20.6), "timber_beam_dark", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "West2F_BayForge", Vector3(-7.1, y + 5.45, 11.9), Vector3(5.4, 3.4, 8.6), "plaster_warm_ochre", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "West2F_BayFruit", Vector3(-7.1, y + 5.45, 4.1), Vector3(5.4, 3.4, 7.2), "plaster_timber_cream", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "West2F_BayAlchemy", Vector3(-7.1, y + 5.45, -1.7), Vector3(5.4, 3.4, 4.4), "plaster_sage_trim", 4.0, Color.WHITE, true, LAYER_SOLID)

	for wz: float in [13.8, 10.2, 6.2, -1.7]:
		_panel(g, "WestBayWin_%.1f" % wz, Vector3(-4.22, y + 5.35, wz), Vector3(0.68, 1.95, 2.15), "window_warm_leaded", 2.15, 1.95, Color(1.04, 0.99, 0.92), 0.20, false, LAYER_SOLID)
		_box(g, "WestBayRoof_%.1f" % wz, Vector3(-4.18, y + 6.42, wz), Vector3(0.84, 0.22, 2.40), "roof_terracotta", 1.5, Color.WHITE, false, LAYER_SOLID)
		_box(g, "WestBayCorbel_%.1f" % wz, Vector3(-4.26, y + 4.26, wz), Vector3(0.64, 0.24, 2.25), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)
		R27Props3D.add_3d_flower_box(g, _mats, "WestFlowerBox_%.1f" % wz, Vector3(-3.84, y + 4.38, wz), 1.45, 0.65, 90.0, true)
	_panel(g, "WestBridgeDoorFrame", Vector3(-4.26, y + 5.85, 4.0), Vector3(0.22, 2.35, 1.65), "door_oak_arched", 1.65, 2.35, Color.WHITE, 0.0, false, LAYER_SOLID)

	_roof(g, "WestRoof_Forge", Vector3(-7.1, y + 7.15, 11.9), 6.8, 9.2, 2.2, 0.0, "roof_terracotta", 2.0, Color.WHITE, false, false, "plaster_warm_ochre")
	_roof(g, "WestRoof_Fruit", Vector3(-7.0, y + 7.15, 4.1), 7.0, 7.4, 2.5, 0.0, "roof_slate_blue", 2.0, Color.WHITE, false, false, "plaster_timber_cream")
	_roof(g, "WestRoof_Alchemy", Vector3(-7.1, y + 7.15, -1.7), 6.8, 4.8, 2.1, 0.0, "roof_terracotta", 2.0, Color.WHITE, false, false, "plaster_sage_trim")
	_box(g, "WestChimney_Forge", Vector3(-8.8, y + 8.6, 11.0), Vector3(1.1, 3.6, 1.1), "hearth_brick_stone", 3.0, Color.WHITE, false, LAYER_SOLID)
	_box(g, "WestChimney_Alchemy", Vector3(-8.8, y + 8.3, -1.8), Vector3(0.9, 3.0, 0.9), "stone_foundation", 3.0, Color.WHITE, false, LAYER_SOLID)

	# R27 Sculpted Euro Roof Dormers along West Arcade roofs (facing East onto Boulevard)
	R27Props3D.add_3d_roof_dormer(g, _mats, "WestDormer_Forge", Vector3(-6.4, y + 7.45, 11.9), 90.0, 1.05, "roof_terracotta", "plaster_warm_ochre")
	R27Props3D.add_3d_roof_dormer(g, _mats, "WestDormer_Fruit", Vector3(-6.3, y + 7.52, 4.1), 90.0, 1.08, "roof_slate_blue", "plaster_timber_cream")
	R27Props3D.add_3d_roof_dormer(g, _mats, "WestDormer_Alchemy", Vector3(-6.4, y + 7.45, -1.7), 90.0, 1.00, "roof_terracotta", "plaster_sage_trim")

	# --- SHOP 1: Hawk's Open Forge (Z = +11.0) ---
	_box(g, "ForgeHearthBase", Vector3(-8.8, y + 0.75, 11.0), Vector3(1.5, 1.5, 2.4), "hearth_brick_stone", 2.5, Color.WHITE, true, LAYER_SOLID)
	_box(g, "ForgeHood", Vector3(-8.7, y + 2.45, 11.0), Vector3(1.3, 1.9, 2.0), "stone_foundation", 2.5, Color(0.75, 0.72, 0.70), false, LAYER_SOLID)
	_box(g, "ForgeEmbers", Vector3(-8.12, y + 0.95, 11.0), Vector3(0.38, 0.44, 1.05), "hearth_brick_stone", 1.0, Color(1.4, 0.75, 0.35), false, LAYER_SOLID)
	_panel(g, "ForgeGlowFire", Vector3(-8.06, y + 1.15, 11.0), Vector3(0.24, 0.56, 0.95), "hearth_brick_stone", 0.95, 0.56, Color(1.15, 0.65, 0.30), 1.15, false, LAYER_SOLID)
	var forge_light := OmniLight3D.new()
	forge_light.name = "ForgeHearthLight"
	forge_light.position = Vector3(-7.4, y + 1.45, 11.0)
	forge_light.light_color = Color("#FF8E3C")
	forge_light.light_energy = 1.45
	forge_light.omni_range = 6.8
	forge_light.shadow_enabled = false
	g.add_child(forge_light)
	_lantern_lights.append({"light": forge_light, "base_energy": 1.45, "phase": 0.4})

	_box(g, "ForgeAnvilBlock", Vector3(-6.7, y + 0.32, 12.4), Vector3(0.55, 0.64, 0.55), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "ForgeAnvilTop", Vector3(-6.7, y + 0.76, 12.4), Vector3(0.44, 0.24, 0.78), "curb_stone", 1.5, Color(0.55, 0.58, 0.62), false, LAYER_SOLID)
	_box(g, "ForgeCounter", Vector3(-6.4, y + 0.46, 9.4), Vector3(0.95, 0.92, 2.2), "wood_oak_furniture", 2.5, Color.WHITE, true, LAYER_SOLID)
	R27Props3D.add_3d_lantern(g, _mats, "ForgeCounterLamp", Vector3(-6.3, y + 0.92, 8.65), 0.34, 0.44, 1.45, true)
	_box(g, "ForgeIngotA", Vector3(-6.55, y + 0.99, 8.90), Vector3(0.28, 0.12, 0.42), "curb_stone", 1.2, Color(0.56, 0.60, 0.66), false, LAYER_SOLID)
	_add_3d_loaves_and_jars(g, "ForgeCounterJars", Vector3(-6.36, y + 0.92, 9.40), 0.98, 90.0)
	_add_3d_fruit_basket(g, "ForgeCounterFruit", Vector3(-6.36, y + 0.92, 10.10), 0.96, 86.0)
	_add_3d_spice_sacks_and_cloth(g, "WestFgDisplaySacks", Vector3(-5.64, y, 8.15), 1.02, 82.0)
	_add_3d_fruit_basket(g, "WestFgDisplayCrate", Vector3(-5.64, y, 9.08), 0.95, 76.0)
	_box(g, "ForgeWeaponRack", Vector3(-8.8, y + 1.1, 14.2), Vector3(0.55, 2.2, 1.8), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
	R27Props3D.add_3d_wall_shield(g, _mats, "ForgeShieldWall", Vector3(-9.42, y + 1.45, 13.8), 0.95, 0.95, 90.0)
	R27Props3D.add_3d_shop_sign(g, _mats, "ForgeSign", Vector3(-4.65, y + 2.45, 11.0), "forge", 1.05, 0.95, 90.0, true)
	_add_slanted_awning(g, "ForgeAwning", Vector3(-4.25, y + 3.05, 12.2), 1.65, 5.2, "awning_red_cream", -1.0)
	_record_audit("shop_hawk_forge", "stall", Vector3(-6.8, y, 11.0), Vector3(3.8, 3.2, 6.2), y, g)

	# R27 Fix for Showcase 05 Left Foreground: richly stocked foreground market display counter (Z = +14.8, off cobble road)
	_box(g, "WestFgStallCounter", Vector3(-6.2, y + 0.44, 14.8), Vector3(1.10, 0.88, 2.20), "wood_oak_furniture", 2.2, Color.WHITE, true, LAYER_SOLID)
	_add_3d_fruit_basket(g, "WestFgFruitBasket", Vector3(-6.15, y + 0.88, 15.35), 1.02, 85.0)
	_add_3d_loaves_and_jars(g, "WestFgLoavesJars", Vector3(-6.15, y + 0.88, 14.25), 1.05, 92.0)
	_add_3d_fruit_basket(g, "WestFgCrateFront", Vector3(-5.45, y, 14.95), 0.90, 74.0)
	_record_audit("prop_west_fg_stall", "prop", Vector3(-6.2, y, 14.8), Vector3(1.10, 1.25, 2.20), y, g)

	# --- SHOP 2: Sunfruit & Flower Stall (Z = +3.5) ---
	_box(g, "FruitCounterMain", Vector3(-6.5, y + 0.44, 3.6), Vector3(1.15, 0.88, 3.4), "market_fruit_crates", 2.2, Color.WHITE, true, LAYER_SOLID)
	_box(g, "FruitTieredCrates", Vector3(-8.2, y + 0.65, 3.6), Vector3(1.20, 1.30, 3.2), "market_fruit_crates", 2.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "FruitFrontBasketA", Vector3(-5.55, y + 0.34, 5.0), Vector3(0.68, 0.68, 0.68), "market_fruit_crates", 1.5, Color.WHITE, true, LAYER_SOLID)
	R27Props3D.add_3d_shrub_flowers(g, _mats, "FruitFlowerL", Vector3(-5.45, y, 1.9), 1.15, 0.95, 75.0)
	R27Props3D.add_3d_flower_box(g, _mats, "FruitFlowerR", Vector3(-6.45, y + 0.88, 4.4), 1.10, 0.56, 90.0, true)
	R27Props3D.add_3d_food_feast(g, _mats, "FruitCounterFeast", Vector3(-6.45, y + 0.88, 3.45), 1.0, 90.0)
	_add_3d_fruit_basket(g, "FruitBasketCounter", Vector3(-6.45, y + 0.88, 2.50), 1.05, 90.0)
	_add_3d_loaves_and_jars(g, "FruitCounterLoavesJars", Vector3(-6.45, y + 0.88, 5.05), 0.96, 86.0)
	_add_3d_fruit_basket(g, "FruitBasketFront", Vector3(-5.55, y + 0.68, 5.0), 0.95, 78.0)
	R27Props3D.add_3d_hanging_herbs(g, _mats, "FruitHangingHerbs", Vector3(-5.15, y + 2.35, 3.5), 1.10, 0.85, 90.0)
	_add_slanted_awning(g, "FruitAwning", Vector3(-4.25, y + 3.05, 3.8), 1.65, 4.4, "awning_red_cream", -1.0)
	_record_audit("shop_fruit_stall", "stall", Vector3(-6.8, y, 3.5), Vector3(3.6, 3.0, 4.4), y, g)

	# --- SHOP 3: Apothecary & Potion Open Stall (Z = -2.0) ---
	_box(g, "AlchemyBottleCabinet", Vector3(-9.1, y + 1.55, -2.0), Vector3(0.75, 3.1, 3.2), "wood_planks_oak", 3.0, Color(0.48, 0.42, 0.36), true, LAYER_SOLID)
	R27Props3D.add_3d_bar_bottles_cabinet(g, _mats, Vector3(-8.74, y, -2.0), 3.0, 1.0)
	_box(g, "AlchemyDesk", Vector3(-6.5, y + 0.45, -2.0), Vector3(1.05, 0.90, 2.5), "wood_oak_furniture", 2.2, Color.WHITE, true, LAYER_SOLID)
	_add_3d_loaves_and_jars(g, "AlchemyJarsOnDesk", Vector3(-6.45, y + 0.90, -2.0), 1.0, 90.0)
	R27Props3D.add_3d_hanging_herbs(g, _mats, "AlchemyHerbs", Vector3(-5.3, y + 2.35, -2.2), 1.05, 0.85, 90.0)
	R27Props3D.add_3d_shop_sign(g, _mats, "AlchemySign", Vector3(-4.65, y + 2.45, -1.8), "alchemy", 0.95, 0.90, 90.0, true)
	_add_slanted_awning(g, "AlchemyAwning", Vector3(-4.25, y + 3.05, -1.9), 1.60, 3.4, "awning_teal_gold", -1.0)
	var alch_light := OmniLight3D.new()
	alch_light.name = "AlchemyGlow"
	alch_light.position = Vector3(-7.2, y + 1.85, -2.0)
	alch_light.light_color = Color("#88F0C4")
	alch_light.light_energy = 1.45
	alch_light.omni_range = 6.2
	alch_light.shadow_enabled = false
	g.add_child(alch_light)
	_record_audit("shop_alchemy_stall", "stall", Vector3(-6.8, y, -2.0), Vector3(3.4, 3.0, 3.4), y, g)


func _build_east_arcade_row() -> void:
	var g := _make_group("Tier2_EastArcadeRow")
	var y := MARKET_Y

	_box(g, "EastBackWall1F", Vector3(9.8, y + 2.28, 6.2), Vector3(0.55, 4.56, 20.2), "plaster_warm_ochre", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "EastBackWall2FN", Vector3(9.8, y + 6.2, -0.8), Vector3(0.55, 2.8, 6.0), "plaster_warm_ochre", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "EastBackWall2FS", Vector3(9.8, y + 6.2, 11.1), Vector3(0.55, 2.8, 10.6), "plaster_warm_ochre", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "EastRearTownVolume1F", Vector3(11.7, y + 2.28, 6.2), Vector3(3.4, 4.56, 20.0), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "EastRearTownVolume2FN", Vector3(11.7, y + 6.2, -0.8), Vector3(3.4, 2.8, 6.0), "plaster_warm_ochre", 4.0, Color(0.95, 0.94, 0.92), true, LAYER_SOLID)
	_box(g, "EastRearTownVolume2FS", Vector3(11.7, y + 6.2, 11.1), Vector3(3.4, 2.8, 10.6), "plaster_warm_ochre", 4.0, Color(0.95, 0.94, 0.92), true, LAYER_SOLID)
	_box(g, "EastBackPlinth", Vector3(9.75, y + 0.75, 6.2), Vector3(0.62, 1.5, 20.2), "stone_foundation", 4.0, Color.WHITE, false, LAYER_SOLID)

	for div_z: float in [16.2, 7.6, 0.5, -3.9]:
		_box(g, "EastShopDivider_%.1f" % div_z, Vector3(7.4, y + 1.85, div_z), Vector3(4.6, 3.7, 0.36), "plaster_warm_ochre", 4.0, Color.WHITE, true, LAYER_SOLID)
		_box(g, "EastDividerTrim_%.1f" % div_z, Vector3(7.4, y + 0.55, div_z), Vector3(4.64, 1.10, 0.40), "stone_foundation", 4.0, Color.WHITE, false, LAYER_SOLID)

	var post_zs := [16.0, 13.6, 9.0, 7.6, 5.5, 1.6, 0.5, -1.2, -3.8]
	for pzi in range(post_zs.size()):
		var pz := float(post_zs[pzi])
		_box(g, "EastPostBase_%d" % pzi, Vector3(5.05, y + 0.22, pz), Vector3(0.46, 0.44, 0.46), "stone_foundation", 2.0, Color.WHITE, true, LAYER_SOLID)
		_mats.add_cylinder_pillar(g, "EastPost_%d" % pzi, Vector3(5.05, y + 0.44, pz), 0.16, 3.06, "timber_beam_dark", 8, 2.0, Color.WHITE, true, LAYER_SOLID)

	# Upper 2F Split around Skybridge Passage at Z in [2.3, 5.7]
	_box(g, "East2F_FloorNorth", Vector3(7.2, y + 3.62, -0.8), Vector3(5.6, 0.28, 6.2), "timber_beam_dark", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "East2F_FloorSouth", Vector3(7.2, y + 3.62, 11.1), Vector3(5.6, 0.28, 10.6), "timber_beam_dark", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "East2F_BayBakery", Vector3(7.2, y + 5.45, 11.1), Vector3(5.4, 3.4, 10.6), "plaster_timber_cream", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "East2F_BayCafe", Vector3(7.2, y + 5.45, -0.8), Vector3(5.4, 3.4, 6.0), "plaster_sage_trim", 4.0, Color.WHITE, true, LAYER_SOLID)

	# Bridge Passage Floor, Safety Parapets & Overhead Roof through East Arcade at Y = +28.8m
	_box(g, "EastBridgePassageDeck", Vector3(9.15, SKYBRIDGE_Y - 0.14, 4.0), Vector3(8.7, 0.28, 3.4), "wood_deck_bridge", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "EastBridgePassageRailN", Vector3(9.15, SKYBRIDGE_Y + 0.52, 2.36), Vector3(8.7, 1.05, 0.24), "stone_foundation", 3.0, Color.WHITE, true, LAYER_GUARDRAIL)
	_box(g, "EastBridgePassageRailS", Vector3(9.15, SKYBRIDGE_Y + 0.52, 5.64), Vector3(8.7, 1.05, 0.24), "stone_foundation", 3.0, Color.WHITE, true, LAYER_GUARDRAIL)
	_box(g, "EastBridgePassageRoof", Vector3(7.2, SKYBRIDGE_Y + 2.85, 4.0), Vector3(5.6, 0.36, 3.8), "roof_slate_blue", 2.0, Color.WHITE, false, LAYER_SOLID)

	for wz: float in [13.8, 10.2, 7.6, -1.8]:
		_panel(g, "EastBayWin_%.1f" % wz, Vector3(4.32, y + 5.35, wz), Vector3(0.66, 1.90, 2.10), "window_warm_leaded", 2.10, 1.90, Color(1.04, 0.99, 0.92), 0.20, false, LAYER_SOLID)
		_box(g, "EastBayRoof_%.1f" % wz, Vector3(4.28, y + 6.40, wz), Vector3(0.82, 0.22, 2.35), "roof_slate_blue", 1.5, Color.WHITE, false, LAYER_SOLID)
		R27Props3D.add_3d_flower_box(g, _mats, "EastFlowerBox_%.1f" % wz, Vector3(3.92, y + 4.38, wz), 1.45, 0.65, -90.0, true)

	_roof(g, "EastRoof_Bakery", Vector3(7.2, y + 7.15, 11.1), 6.8, 11.0, 2.3, 0.0, "roof_slate_blue", 2.0, Color.WHITE, false, false, "plaster_timber_cream")
	_roof(g, "EastRoof_Cafe", Vector3(7.2, y + 7.15, -0.8), 6.8, 6.2, 2.1, 0.0, "roof_terracotta", 2.0, Color.WHITE, false, false, "plaster_sage_trim")
	_box(g, "EastChimney_Bakery", Vector3(8.8, y + 8.6, 11.0), Vector3(1.1, 3.6, 1.1), "hearth_brick_stone", 3.0, Color.WHITE, false, LAYER_SOLID)

	# R27 Sculpted Euro Roof Dormers along East Arcade roofs (facing West onto Boulevard)
	R27Props3D.add_3d_roof_dormer(g, _mats, "EastDormer_Bakery", Vector3(6.5, y + 7.48, 11.1), -90.0, 1.08, "roof_slate_blue", "plaster_timber_cream")
	R27Props3D.add_3d_roof_dormer(g, _mats, "EastDormer_Cafe", Vector3(6.5, y + 7.45, -0.8), -90.0, 1.02, "roof_terracotta", "plaster_sage_trim")

	# --- SHOP 4: Mia's Open Morningwind Bakery (Z = +11.0) ---
	_box(g, "BakeryBrickOven", Vector3(8.8, y + 1.05, 11.0), Vector3(1.4, 2.1, 2.2), "hearth_brick_stone", 2.5, Color.WHITE, true, LAYER_SOLID)
	_panel(g, "BakeryOvenGlow", Vector3(8.05, y + 1.02, 11.0), Vector3(0.22, 0.56, 0.90), "hearth_brick_stone", 0.90, 0.56, Color(1.15, 0.72, 0.35), 1.05, false, LAYER_SOLID)
	var oven_light := OmniLight3D.new()
	oven_light.name = "BakeryOvenLight"
	oven_light.position = Vector3(7.4, y + 1.5, 11.0)
	oven_light.light_color = Color("#FFAE58")
	oven_light.light_energy = 1.05
	oven_light.omni_range = 5.6
	oven_light.shadow_enabled = false
	g.add_child(oven_light)
	_lantern_lights.append({"light": oven_light, "base_energy": 1.05, "phase": 1.2})

	_box(g, "BakeryDisplayCounter", Vector3(6.2, y + 0.45, 11.2), Vector3(1.05, 0.90, 3.2), "wood_oak_furniture", 2.4, Color.WHITE, true, LAYER_SOLID)
	_add_3d_loaves_and_jars(g, "BakeryNorthLoavesJars", Vector3(6.14, y + 0.90, 10.02), 1.06, -90.0)
	_add_3d_fruit_basket(g, "BakeryNorthBasket", Vector3(6.16, y + 0.90, 10.58), 0.94, -86.0)
	R27Props3D.add_3d_food_feast(g, _mats, "BakeryBreadPlatter", Vector3(6.1, y + 0.90, 11.2), 1.25, -90.0)
	_add_3d_loaves_and_jars(g, "BakeryLoavesJars", Vector3(6.15, y + 0.90, 12.25), 0.96, -90.0)
	_add_3d_spice_sacks_and_cloth(g, "BakeryFgSackStand", Vector3(5.78, y, 8.65), 1.00, -82.0)
	_box(g, "BakeryFlourPallet", Vector3(8.2, y + 0.08, 13.4), Vector3(0.95, 0.16, 1.35), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "BakeryFlourSackA", Vector3(8.2, y + 0.46, 13.1), Vector3(0.62, 0.60, 0.52), "plaster_timber_cream", 1.8, Color(0.94, 0.87, 0.72), true, LAYER_SOLID)
	_box(g, "BakeryFlourSackB", Vector3(8.2, y + 0.42, 13.7), Vector3(0.58, 0.52, 0.50), "plaster_warm_ochre", 1.8, Color(0.98, 0.92, 0.78), true, LAYER_SOLID)
	R27Props3D.add_3d_shop_sign(g, _mats, "BakerySign", Vector3(4.65, y + 2.45, 11.0), "bakery", 1.05, 0.95, -90.0, true)
	_add_slanted_awning(g, "BakeryAwning", Vector3(4.25, y + 3.05, 12.0), 1.65, 5.2, "awning_blue_cream", 1.0)
	_record_audit("shop_mia_bakery", "stall", Vector3(6.8, y, 11.0), Vector3(3.8, 3.2, 6.2), y, g)

	# --- SHOP 5: Windbell Craft & Tapestry Stall (Z = +3.5) ---
	_panel(g, "CraftTapestryWallA", Vector3(9.15, y + 1.65, 2.65), Vector3(0.20, 2.5, 1.55), "tapestry_windbell", 1.55, 2.5, Color.WHITE, 0.0, false, LAYER_SOLID)
	_panel(g, "CraftTapestryWallB", Vector3(9.15, y + 1.65, 4.55), Vector3(0.20, 2.5, 1.55), "tapestry_windbell", 1.55, 2.5, Color.WHITE, 0.0, false, LAYER_SOLID)
	_box(g, "CraftCounter", Vector3(6.4, y + 0.45, 3.6), Vector3(1.05, 0.90, 3.2), "wood_oak_furniture", 2.2, Color.WHITE, true, LAYER_SOLID)
	_add_3d_spice_sacks_and_cloth(g, "CraftClothBoltsN", Vector3(6.35, y + 0.90, 2.75), 0.96, -90.0)
	_add_3d_loaves_and_jars(g, "CraftCeramicJarsC", Vector3(6.35, y + 0.90, 3.65), 1.00, -90.0)
	_add_3d_fruit_basket(g, "CraftBasketS", Vector3(6.35, y + 0.90, 4.55), 0.95, -86.0)
	_panel(g, "CraftBannerDrapeA", Vector3(5.84, y + 0.44, 2.9), Vector3(0.10, 0.78, 1.15), "tapestry_windbell", 1.15, 0.78, Color.WHITE, 0.0, false, LAYER_SOLID)
	_panel(g, "CraftBannerDrapeB", Vector3(5.84, y + 0.44, 4.3), Vector3(0.10, 0.78, 1.15), "tapestry_windbell", 1.15, 0.78, Color.WHITE, 0.0, false, LAYER_SOLID)
	for bi in range(4):
		_add_hanging_windbell(g, "CraftBell_%d" % bi, Vector3(5.45, y + 2.85, 2.2 + float(bi) * 0.95), float(bi) * 1.1)
	_add_slanted_awning(g, "CraftAwning", Vector3(4.25, y + 3.05, 3.8), 1.65, 4.4, "awning_teal_gold", 1.0)
	_record_audit("shop_craft_stall", "stall", Vector3(6.8, y, 3.5), Vector3(3.6, 3.0, 4.4), y, g)

	# --- SHOP 6: Street Cafe, Cargo Wagon & Bounty Board Nook (Z = -2.0) ---
	for ti in range(2):
		var tz := -1.0 - float(ti) * 1.9
		_box(g, "CafeTable_%d" % ti, Vector3(6.4, y + 0.39, tz), Vector3(1.15, 0.78, 1.15), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
		_box(g, "CafeBenchA_%d" % ti, Vector3(5.55, y + 0.24, tz), Vector3(0.42, 0.48, 1.05), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
		_box(g, "CafeBenchB_%d" % ti, Vector3(7.25, y + 0.24, tz), Vector3(0.42, 0.48, 1.05), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
		R27Props3D.add_3d_beer_mugs(g, _mats, "CafeMugs_%d" % ti, Vector3(6.4, y + 0.78, tz), 1.0, -90.0)

	var wg_pos := Vector3(8.35, y, -2.2)
	_box(g, "CargoWagonBed", wg_pos + Vector3(0.0, 0.68, 0.0), Vector3(1.45, 0.36, 2.35), "wood_oak_furniture", 2.2, Color.WHITE, true, LAYER_SOLID)
	_box(g, "CargoWagonRails", wg_pos + Vector3(0.0, 1.02, 0.0), Vector3(1.42, 0.42, 2.30), "wood_planks_oak", 2.2, Color(0.95, 0.90, 0.84), false, LAYER_SOLID)
	for wx: float in [-0.76, 0.76]:
		for wz: float in [-0.78, 0.78]:
			_add_xform_box(g, "WagonWheel_%.1f_%.1f" % [wx, wz], wg_pos + Vector3(wx, 0.42, wz), Vector3(0.0, 0.0, 0.0), Vector3(0.12, 0.84, 0.84), "timber_beam_dark", 1.5)
	_box(g, "WagonCrate", wg_pos + Vector3(0.0, 1.15, 0.45), Vector3(0.85, 0.68, 0.85), "market_fruit_crates", 1.8, Color.WHITE, false, LAYER_SOLID)
	_record_audit("prop_cargo_wagon", "prop", wg_pos, Vector3(1.6, 1.5, 2.4), y, g)

	_box(g, "BountyBoardPostL", Vector3(5.35, y + 1.05, -3.4), Vector3(0.16, 2.1, 0.16), "timber_beam_dark", 2.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "BountyBoardPostR", Vector3(6.95, y + 1.05, -3.4), Vector3(0.16, 2.1, 0.16), "timber_beam_dark", 2.0, Color.WHITE, true, LAYER_SOLID)
	_panel(g, "BountyBoardPanel", Vector3(6.15, y + 1.45, -3.4), Vector3(1.55, 1.22, 0.12), "bounty_board_parchment", 1.55, 1.22, Color.WHITE, 0.0, true, LAYER_SOLID)
	_roof(g, "BountyBoardRoof", Vector3(6.15, y + 2.10, -3.4), 1.85, 0.62, 0.36, 0.0, "roof_terracotta", 2.0, Color.WHITE, true, false, "timber_beam_dark")
	_record_audit("prop_market_bounty_board", "prop", Vector3(6.15, y, -3.4), Vector3(1.85, 2.45, 0.62), y, g)


func _add_slanted_awning(parent: Node3D, a_name: String, pos: Vector3, depth_x: float, len_z: float, tex_key: String, dir_sign: float) -> void:
	_add_xform_box(parent, a_name, pos, Vector3(0.0, 0.0, 22.0 * dir_sign), Vector3(depth_x, 0.08, len_z), tex_key, 2.0, Color.WHITE, true)
	for sz: float in [-len_z * 0.42, len_z * 0.42]:
		_add_xform_box(parent, "%s_Strut_%.1f" % [a_name, sz], pos + Vector3(dir_sign * depth_x * 0.28, -0.32, sz), Vector3(0.0, 0.0, -35.0 * dir_sign), Vector3(depth_x * 0.75, 0.09, 0.09), "timber_beam_dark", 2.0)


func _build_cross_street_skybridge() -> void:
	var g := _make_group("Tier2_CrossStreetSkybridge")
	_box(g, "BridgeWalkDeck", Vector3(0.15, SKYBRIDGE_Y - 0.14, 4.0), Vector3(9.3, 0.28, 3.2), "wood_deck_bridge", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "BridgeStoneBeamN", Vector3(0.15, SKYBRIDGE_Y - 0.36, 2.45), Vector3(9.2, 0.28, 0.26), "stone_foundation", 4.0, Color.WHITE, false, LAYER_SOLID)
	_box(g, "BridgeStoneBeamS", Vector3(0.15, SKYBRIDGE_Y - 0.36, 5.55), Vector3(9.2, 0.28, 0.26), "stone_foundation", 4.0, Color.WHITE, false, LAYER_SOLID)

	_box(g, "BridgeParapetN", Vector3(0.15, SKYBRIDGE_Y + 0.52, 2.50), Vector3(9.3, 1.05, 0.24), "stone_foundation", 3.0, Color.WHITE, true, LAYER_GUARDRAIL)
	_box(g, "BridgeParapetS", Vector3(0.15, SKYBRIDGE_Y + 0.52, 5.50), Vector3(9.3, 1.05, 0.24), "stone_foundation", 3.0, Color.WHITE, true, LAYER_GUARDRAIL)
	_box(g, "BridgeWestCap", Vector3(-4.40, SKYBRIDGE_Y + 0.52, 4.0), Vector3(0.28, 1.05, 2.8), "stone_foundation", 3.0, Color.WHITE, true, LAYER_GUARDRAIL)

	for px: float in [-4.3, -1.4, 1.4, 4.4]:
		_mats.add_cylinder_pillar(g, "BridgePostN_%.1f" % px, Vector3(px, SKYBRIDGE_Y, 2.52), 0.14, 2.55, "timber_beam_dark", 8, 2.0, Color.WHITE, false, LAYER_SOLID)
		_mats.add_cylinder_pillar(g, "BridgePostS_%.1f" % px, Vector3(px, SKYBRIDGE_Y, 5.48), 0.14, 2.55, "timber_beam_dark", 8, 2.0, Color.WHITE, false, LAYER_SOLID)
	_roof(g, "BridgeCoveredRoof", Vector3(0.15, SKYBRIDGE_Y + 2.55, 4.0), 9.6, 3.8, 1.65, 0.0, "roof_slate_blue", 1.8, Color.WHITE, true, false, "plaster_timber_cream")

	for sgn: float in [-1.0, 1.0]:
		for bz: float in [2.55, 5.45]:
			_add_xform_box(g, "BridgeKneeBrace_%.0f_%.1f" % [sgn, bz], Vector3(sgn * 4.0, SKYBRIDGE_Y - 0.88, bz), Vector3(0.0, 0.0, sgn * 42.0), Vector3(1.8, 0.24, 0.22), "timber_beam_dark", 2.0)
		R27Props3D.add_3d_lantern(g, _mats, "BridgeLantern_%.0f" % sgn, Vector3(sgn * 2.2, SKYBRIDGE_Y - 0.76, 4.0), 0.52, 0.56, 1.45, true)
		var bl := OmniLight3D.new()
		bl.position = Vector3(sgn * 2.2, SKYBRIDGE_Y - 0.55, 4.0)
		bl.light_color = Color("#FFD48E")
		bl.light_energy = 1.15
		bl.omni_range = 7.5
		bl.shadow_enabled = false
		g.add_child(bl)
		_add_hanging_windbell(g, "BridgeBell_%.0f" % sgn, Vector3(sgn * 0.9, SKYBRIDGE_Y - 0.30, 2.55), sgn * 1.1 + 0.5)


func _build_grand_staircase_and_retaining() -> void:
	var g := _make_group("Tier2_GrandMarketStaircase")
	_stair(g, "MarketGrandStairs", Vector3(0.0, MARKET_Y, -4.0), Vector3(0.0, PLAZA_Y - 0.015, -8.98), 12.0, 12, "plaza_flagstone", "stone_foundation", 4.0, true)

	for sgn: float in [-1.0, 1.0]:
		var sx: float = sgn * 6.35
		_box(g, "StairCheek_%.0f" % sgn, Vector3(sx, MARKET_Y + 1.45, -6.5), Vector3(0.68, 2.9, 5.2), "stone_foundation", 4.0, Color.WHITE, true, LAYER_GUARDRAIL)
		_box(g, "StairCapBot_%.0f" % sgn, Vector3(sx, MARKET_Y + 0.85, -3.9), Vector3(0.86, 1.7, 0.86), "plaza_flagstone", 2.0, Color.WHITE, true, LAYER_GUARDRAIL)
		_box(g, "StairCapTop_%.0f" % sgn, Vector3(sx, MARKET_Y + 2.15, -9.0), Vector3(0.92, 2.3, 0.92), "plaza_flagstone", 2.0, Color.WHITE, true, LAYER_GUARDRAIL)
		R27Props3D.add_3d_flower_box(g, _mats, "StairFlowers_%.0f" % sgn, Vector3(sx, MARKET_Y + 1.70, -3.9), 0.88, 0.52, 0.0, true)
		# R27 Fix for Showcase 06: shift West foreground lamp outward by 1.4m so hero party silhouette stays 100% clear!
		var lamp_x := (-7.75 if sgn < 0.0 else sx)
		var lamp_z := (-9.35 if sgn < 0.0 else -9.25)
		_add_streetlamp(g, "PlazaGateLamp_%.0f" % sgn, Vector3(lamp_x, PLAZA_Y, lamp_z), 1.75, 9.5, sgn * 0.8)

	_box(g, "Tier2RetainingWest", Vector3(-19.35, MARKET_Y + 1.19, -6.5), Vector3(25.3, 2.38, 5.0), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "Tier2RetainingEast", Vector3(19.35, MARKET_Y + 1.19, -6.5), Vector3(25.3, 2.38, 5.0), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)


# ---------------------------------------------------------------------------
# 2. Windbell Fountain Plaza (Y = 26.4m, X in [-32, +32], Z in [-42, -9])
# ---------------------------------------------------------------------------
func _build_fountain_plaza() -> void:
	var g := _make_group("Tier2_FountainPlaza")
	var py := PLAZA_Y

	# Main Plaza Deck carved cleanly around (0, -15) 2.8m x 2.8m Fountain Basin Pit so real 1.1m water depth works!
	# Total span stays strictly X in [-32, +32], Z in [-42, -9], top flush at Y = 26.40m.
	_box(g, "Tier2PlazaDeck_W", Vector3(-16.7, py - 1.20, -25.5), Vector3(30.6, 2.40, 33.0), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "Tier2PlazaDeck_E", Vector3(16.7, py - 1.20, -25.5), Vector3(30.6, 2.40, 33.0), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "Tier2PlazaDeck_S", Vector3(0.0, py - 1.20, -11.3), Vector3(2.8, 2.40, 4.6), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "Tier2PlazaDeck_N", Vector3(0.0, py - 1.20, -29.2), Vector3(2.8, 2.40, 25.6), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)

	# Solid recessed cliff massif grounding Plaza down to +11.8m (clad by sculpted cliff_strata GLBs!)
	_box(g, "PlazaCliffMassif", Vector3(0.0, 17.9, -25.5), Vector3(61.8, 12.2, 31.4), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)

	# Ornamental Cobble Border Rings around Fountain at (0.0, 26.4, -15.0)
	_box(g, "FountainSquareRingN", Vector3(0.0, py + 0.008, -18.5), Vector3(15.05, 0.016, 0.85), "cobble_street", 4.0, Color(0.92, 0.90, 0.86), false, LAYER_WALKABLE)
	_box(g, "FountainSquareRingS", Vector3(0.0, py + 0.008, -10.6), Vector3(15.05, 0.016, 0.85), "cobble_street", 4.0, Color(0.92, 0.90, 0.86), false, LAYER_WALKABLE)
	_box(g, "FountainSquareRingW", Vector3(-7.1, py + 0.008, -14.55), Vector3(0.85, 0.016, 7.05), "cobble_street", 4.0, Color(0.92, 0.90, 0.86), false, LAYER_WALKABLE)
	_box(g, "FountainSquareRingE", Vector3(7.1, py + 0.008, -14.55), Vector3(0.85, 0.016, 7.05), "cobble_street", 4.0, Color(0.92, 0.90, 0.86), false, LAYER_WALKABLE)

	# 4 Angled Plaza Benches around Fountain
	var bench_specs := [
		[Vector3(-4.4, py, -12.2), -45.0],
		[Vector3(4.4, py, -12.2), 45.0],
		[Vector3(-4.6, py, -17.2), -135.0],
		[Vector3(4.6, py, -17.2), 135.0],
	]
	for bi in range(bench_specs.size()):
		var bp := bench_specs[bi][0] as Vector3
		var byaw := float(bench_specs[bi][1])
		_add_xform_box(g, "PlazaBenchSeat_%d" % bi, bp + Vector3(0.0, 0.42, 0.0), Vector3(0.0, byaw, 0.0), Vector3(1.85, 0.14, 0.56), "wood_oak_furniture", 2.0, Color.WHITE, false, true, LAYER_SOLID)
		_add_xform_box(g, "PlazaBenchLeg_%d" % bi, bp + Vector3(0.0, 0.20, 0.0), Vector3(0.0, byaw, 0.0), Vector3(1.55, 0.40, 0.42), "stone_foundation", 2.0)
		_record_audit("plaza_bench_%d" % bi, "prop", bp, Vector3(1.85, 0.50, 0.56), py, g)

	# Lush Blooming Flowerbeds
	var flower_spots: Array[Vector3] = [
		Vector3(-9.4, py, -11.4), Vector3(9.4, py, -11.4),
		Vector3(-12.6, py, -16.5), Vector3(12.4, py, -16.5),
		Vector3(-14.2, py, -26.5), Vector3(13.2, py, -27.5),
	]
	for fi in range(flower_spots.size()):
		var fp := flower_spots[fi]
		_box(g, "PlazaPlanter_%d" % fi, fp + Vector3(0.0, 0.24, 0.0), Vector3(1.55, 0.48, 0.95), "stone_foundation", 2.0, Color.WHITE, true, LAYER_SOLID)
		R27Props3D.add_3d_shrub_flowers(g, _mats, "PlazaFlowers_%d" % fi, fp + Vector3(0.0, 0.46, 0.0), 1.45, 0.92, float(fi) * 35.0)
		_record_audit("plaza_planter_%d" % fi, "prop", fp, Vector3(1.55, 1.30, 0.95), py, g)

	# 6 Organic Blender-Sculpted Oak Trees framing Plaza & Canyon
	_add_oak_tree(g, "PlazaOak_SW", Vector3(-16.2, py, -11.8), 1.08, 15.0)
	_add_oak_tree(g, "PlazaOak_WMid", Vector3(-16.6, py, -24.5), 1.12, 48.0)
	_add_oak_tree(g, "PlazaOak_WNorth", Vector3(-16.2, py, -37.5), 1.02, -22.0)
	_add_oak_tree(g, "PlazaOak_SE", Vector3(11.6, py, -11.6), 1.00, 72.0)
	_add_oak_tree(g, "PlazaOak_EMid", Vector3(29.8, py, -15.5), 1.04, -40.0)
	_add_oak_tree(g, "PlazaOak_ENorth", Vector3(29.5, py, -30.5), 0.96, 105.0)

	# 10 Alpine Pines framing Plaza Canyon Ledges, Retaining Flanks & Guild Hall Garden (off walkways!)
	var pine_specs := [
		["PlazaPine_WCanyonN",  Vector3(-29.5, py, -39.2), 1.15,  18.0, false],
		["PlazaPine_WCanyonM1", Vector3(-29.2, py, -29.5), 1.05,  55.0, true],
		["PlazaPine_WCanyonM2", Vector3(-29.2, py, -20.5), 1.05, -24.0, false],
		["PlazaPine_WCanyonS",  Vector3(-29.5, py, -13.0), 0.96,  72.0, true],
		["PlazaPine_NWTavern",  Vector3(-22.5, py, -39.5), 1.18, -12.0, false],
		["PlazaPine_NWNook",    Vector3(-13.8, py, -39.8), 0.95,  40.0, true],
		["PlazaPine_SWRetain",  Vector3(-25.8, py, -10.4), 1.06, -38.0, false],
		["PlazaPine_SWFlank",   Vector3(-21.8, py, -10.5), 0.96,  26.0, true],
		["PlazaPine_GuildNE",   Vector3( 30.0, py, -40.0), 1.08, -50.0, false],
		["PlazaPine_GuildSE",   Vector3( 29.8, py, -11.2), 0.98,  34.0, true],
	]
	for ps in pine_specs:
		var pa := ps as Array
		_add_pine_tree(g, str(pa[0]), pa[1] as Vector3, float(pa[2]), float(pa[3]), bool(pa[4]))

	# Plaza Streetlamps
	_add_streetlamp(g, "PlazaLamp_NW", Vector3(-12.2, py, -18.2), 1.75, 9.5, 0.3)
	_add_streetlamp(g, "PlazaLamp_NE", Vector3(12.2, py, -18.2), 1.75, 9.5, 1.7)
	_add_streetlamp(g, "PlazaLamp_GuildDoor", Vector3(13.2, py, -22.0), 1.75, 9.5, 2.5)
	_add_streetlamp(g, "PlazaLamp_GuildS", Vector3(13.2, py, -26.2), 1.75, 9.5, 3.1)


func _build_windbell_fountain(c: Vector3) -> void:
	var g := _make_group("WindbellOctagonalFountain")

	# Outer Octagonal Stone Basin (radius 2.45m, height 0.68m)
	for si in range(8):
		var a := float(si) / 8.0 * TAU + PI / 8.0
		var p_wall := Vector3(c.x + cos(a) * 2.26, c.y + 0.34, c.z + sin(a) * 2.26)
		var yaw_d := rad_to_deg(-a) + 90.0
		_add_xform_box(g, "BasinWall_%d" % si, p_wall, Vector3(0.0, yaw_d, 0.0), Vector3(1.96, 0.68, 0.36), "stone_foundation", 2.5, Color.WHITE, false, true, LAYER_SOLID)
		_add_xform_box(g, "BasinCoping_%d" % si, p_wall + Vector3(0.0, 0.39, 0.0), Vector3(0.0, yaw_d, 0.0), Vector3(2.04, 0.14, 0.44), "plaza_flagstone", 2.5, Color(0.92, 0.89, 0.84))

	# Darker Deep Pool Floor (1.1m deep below c.y + 0.54m water surface -> top at c.y - 0.56m!)
	_mats.add_cylinder_pillar(g, "BasinDeepFloor", c + Vector3(0.0, -0.78, 0.0), 2.18, 0.22, "water_stone_moss", 8, 2.0, Color(0.32, 0.40, 0.44), true, LAYER_SOLID)
	_box(g, "BasinPitWallW", c + Vector3(-1.46, -0.28, 0.0), Vector3(0.16, 0.56, 2.96), "water_stone_moss", 2.0, Color(0.38, 0.44, 0.48), false, LAYER_SOLID)
	_box(g, "BasinPitWallE", c + Vector3(1.46, -0.28, 0.0), Vector3(0.16, 0.56, 2.96), "water_stone_moss", 2.0, Color(0.38, 0.44, 0.48), false, LAYER_SOLID)
	_box(g, "BasinPitWallS", c + Vector3(0.0, -0.28, 1.46), Vector3(2.96, 0.56, 0.16), "water_stone_moss", 2.0, Color(0.38, 0.44, 0.48), false, LAYER_SOLID)
	_box(g, "BasinPitWallN", c + Vector3(0.0, -0.28, -1.46), Vector3(2.96, 0.56, 0.16), "water_stone_moss", 2.0, Color(0.38, 0.44, 0.48), false, LAYER_SOLID)

	_mats.add_cylinder_pillar(g, "BasinCenterPlinth", c + Vector3(0.0, -0.56, 0.0), 0.72, 0.56, "stone_foundation", 8, 2.0, Color(0.92, 0.94, 0.96), true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "SpirePedestal", c, 0.62, 1.51, "stone_foundation", 8, 2.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "MidBowl", c + Vector3(0.0, 1.48, 0.0), 1.08, 0.24, "plaza_flagstone", 8, 2.0, Color(0.92, 0.90, 0.86), false, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "UpperShaft", c + Vector3(0.0, 1.72, 0.0), 0.36, 0.85, "stone_foundation", 8, 2.0, Color.WHITE, false, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "TopBowl", c + Vector3(0.0, 2.54, 0.0), 0.56, 0.18, "plaza_flagstone", 8, 1.5, Color(0.92, 0.90, 0.86), false, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "Finial", c + Vector3(0.0, 2.72, 0.0), 0.16, 0.44, "wood_oak_furniture", 8, 0.6, Color(1.32, 1.06, 0.52), false, LAYER_SOLID)

	# Deep Emerald Water Discs (octagonal/16-sided radial discs strictly <= inner_rim_radius - 0.10m, zero protruding corners!)
	_add_water_disc(g, "FountainMainPool", c + Vector3(0.0, 0.54, 0.0), 2.10, 8, true, Vector2(0.0, 1.0), 20.0, 0.12, 0.94)
	_add_water_disc(g, "FountainMidPool", c + Vector3(0.0, 1.74, 0.0), 0.88, 16, true, Vector2(0.0, 1.0), 24.0, 0.12, 0.94)
	_add_water_disc(g, "FountainTopPool", c + Vector3(0.0, 2.74, 0.0), 0.40, 16, true, Vector2(0.0, 1.0), 24.0, 0.14, 0.94)

	# GPUParticles3D Sparkling Fountain Water-Arc Droplets (amount=28, preprocess=1.5)
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 46.0
	pm.initial_velocity_min = 2.6
	pm.initial_velocity_max = 3.9
	pm.gravity = Vector3(0.0, -8.8, 0.0)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.22
	pm.scale_min = 0.85
	pm.scale_max = 1.45

	var d_mat := StandardMaterial3D.new()
	d_mat.albedo_texture = _get_fountain_droplet_texture()
	d_mat.albedo_color = Color("#E8FBFF")
	d_mat.emission_enabled = true
	d_mat.emission = Color("#A8F2FF")
	d_mat.emission_energy_multiplier = 1.35
	d_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	d_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	d_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	d_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	d_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	var qm := QuadMesh.new()
	qm.size = Vector2(0.11, 0.11)
	qm.material = d_mat

	_fountain_particles = GPUParticles3D.new()
	_fountain_particles.name = "FountainSparklingArcDroplets"
	_fountain_particles.position = c + Vector3(0.0, 3.04, 0.0)
	_fountain_particles.amount = 28
	_fountain_particles.lifetime = 1.32
	_fountain_particles.preprocess = 1.5
	_fountain_particles.explosiveness = 0.0
	_fountain_particles.randomness = 0.35
	_fountain_particles.visibility_aabb = AABB(Vector3(-3.0, -3.5, -3.0), Vector3(6.0, 6.0, 6.0))
	_fountain_particles.process_material = pm
	_fountain_particles.draw_pass_1 = qm
	_fountain_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(_fountain_particles)

	_record_audit("landmark_windbell_fountain", "landmark", c, Vector3(4.9, 3.6, 4.9), c.y, g)


# ---------------------------------------------------------------------------
# 3. East Elevated Arcade & Clocktower (Y = 28.8m)
# ---------------------------------------------------------------------------
func _build_east_elevated_overlook_and_clocktower() -> void:
	var g := _make_group("Tier2_EastOverlookAndClocktower")

	_stair(g, "EastOverlookStairs", Vector3(15.0, PLAZA_Y, -10.5), Vector3(15.0, SKYBRIDGE_Y - 0.015, -4.98), 3.2, 12, "plaza_flagstone", "stone_foundation", 4.0, true)
	for sx: float in [13.2, 16.8]:
		_box(g, "EastStairCheek_%.1f" % sx, Vector3(sx, PLAZA_Y + 1.45, -7.75), Vector3(0.45, 2.9, 5.7), "stone_foundation", 3.0, Color.WHITE, true, LAYER_GUARDRAIL)

	_box(g, "EastOverlookDeck", Vector3(19.25, SKYBRIDGE_Y - 1.20, 1.0), Vector3(11.5, 2.40, 12.0), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "EastOverlookSubBase", Vector3(19.25, MARKET_Y - 3.8, 1.0), Vector3(11.0, 12.8, 11.4), "cliff_rock_strata", 6.0, Color.WHITE, true, LAYER_SOLID)

	_box(g, "EastOverlookRail_NW", Vector3(13.56, SKYBRIDGE_Y + 0.52, -5.0), Vector3(0.24, 1.05, 0.30), "stone_foundation", 2.0, Color.WHITE, true, LAYER_GUARDRAIL)
	_box(g, "EastOverlookRail_NE", Vector3(20.9, SKYBRIDGE_Y + 0.52, -5.0), Vector3(8.2, 1.05, 0.34), "stone_foundation", 3.0, Color.WHITE, true, LAYER_GUARDRAIL)
	_box(g, "EastOverlookRail_WN", Vector3(13.65, SKYBRIDGE_Y + 0.52, -1.35), Vector3(0.34, 1.05, 7.2), "stone_foundation", 3.0, Color.WHITE, true, LAYER_GUARDRAIL)
	_box(g, "EastOverlookRail_WS", Vector3(13.65, SKYBRIDGE_Y + 0.52, 6.35), Vector3(0.34, 1.05, 1.3), "stone_foundation", 3.0, Color.WHITE, true, LAYER_GUARDRAIL)
	_box(g, "EastOverlookRail_S", Vector3(19.25, SKYBRIDGE_Y + 0.52, 6.85), Vector3(11.5, 1.05, 0.36), "stone_foundation", 3.0, Color.WHITE, true, LAYER_GUARDRAIL)
	_add_streetlamp(g, "EastOverlookLamp", Vector3(14.3, SKYBRIDGE_Y, -3.8), 1.65, 9.0, 2.1)

	var ct_pos := Vector3(22.3, SKYBRIDGE_Y, 1.0)
	_box(g, "ClocktowerStoneBase", ct_pos + Vector3(0.0, 2.2, 0.0), Vector3(5.0, 4.4, 5.0), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "ClocktowerMidShaft", ct_pos + Vector3(0.0, 6.9, 0.0), Vector3(4.6, 5.0, 4.6), "plaster_timber_cream", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "ClocktowerBelfry", ct_pos + Vector3(0.0, 10.6, 0.0), Vector3(4.8, 2.4, 4.8), "plaster_warm_ochre", 4.0, Color.WHITE, true, LAYER_SOLID)
	_roof(g, "ClocktowerSpire", ct_pos + Vector3(0.0, 11.8, 0.0), 5.6, 5.6, 4.2, 0.0, "roof_slate_blue", 2.0, Color.WHITE, true, false, "plaster_timber_cream")
	_mats.add_cylinder_pillar(g, "ClocktowerFinial", ct_pos + Vector3(0.0, 15.9, 0.0), 0.14, 1.4, "wood_oak_furniture", 8, 0.8, Color(1.32, 1.06, 0.52), false, LAYER_SOLID)

	_box(g, "ClockDialRim", ct_pos + Vector3(-2.36, 8.2, 0.0), Vector3(0.20, 2.35, 2.35), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)
	_panel(g, "ClockDialFace", ct_pos + Vector3(-2.42, 8.2, 0.0), Vector3(0.14, 1.95, 1.95), "bounty_board_parchment", 1.95, 1.95, Color(1.16, 1.04, 0.82), 0.75, false, LAYER_SOLID)
	_box(g, "ClockHandHour", ct_pos + Vector3(-2.48, 8.38, 0.0), Vector3(0.08, 0.62, 0.12), "timber_beam_dark", 1.0, Color.WHITE, false, LAYER_SOLID)
	_box(g, "ClockHandMin", ct_pos + Vector3(-2.48, 8.2, 0.34), Vector3(0.08, 0.10, 0.78), "timber_beam_dark", 1.0, Color.WHITE, false, LAYER_SOLID)
	R27Props3D.add_3d_pennant_banner(g, _mats, "ClocktowerBannerA", ct_pos + Vector3(-2.42, 4.8, -1.35), 0.85, 1.75, -90.0, "crimson_gold", true)
	R27Props3D.add_3d_pennant_banner(g, _mats, "ClocktowerBannerB", ct_pos + Vector3(-2.42, 4.8, 1.35), 0.85, 1.75, -90.0, "crimson_gold", true)
	_record_audit("landmark_clocktower", "landmark", ct_pos, Vector3(5.0, 17.0, 5.0), SKYBRIDGE_Y, g)


# ---------------------------------------------------------------------------
# 3B. Iconic East Plaza Round Starlight / Alchemy Tower (S5/S6 Silhouette!)
#     NE Plaza Perimeter (27.8, 26.4, -35.8) — strictly off all walkways & stairs!
# ---------------------------------------------------------------------------
func _build_east_plaza_starlight_tower() -> void:
	var g := _make_group("Tier2_EastPlazaStarlightTower")
	var tp := Vector3(27.8, PLAZA_Y, -35.8)

	# 1. Rusticated 12-sided stone plinth & fortified base
	_mats.add_cylinder_pillar(g, "StarlightPlinth", tp, 2.75, 1.15, "curb_stone", 12, 3.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "StarlightStoneBase", tp + Vector3(0.0, 1.15, 0.0), 2.42, 4.65, "stone_foundation", 12, 3.5, Color.WHITE, true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "StarlightBeltCourse", tp + Vector3(0.0, 5.80, 0.0), 2.54, 0.32, "curb_stone", 12, 2.5, Color(0.95, 0.93, 0.90), false, LAYER_SOLID)

	# 2. Tall Cream Half-Timber Round Shaft + Dark Oak Vertical Buttress Ribs
	_mats.add_cylinder_pillar(g, "StarlightMidShaft", tp + Vector3(0.0, 6.12, 0.0), 2.15, 5.10, "plaster_timber_cream", 12, 3.5, Color.WHITE, true, LAYER_SOLID)
	for ri in range(6):
		var ra := float(ri) * TAU / 6.0
		var rpos := tp + Vector3(cos(ra) * 2.16, 8.67, sin(ra) * 2.16)
		_add_xform_box(g, "StarlightRib_%d" % ri, rpos, Vector3(0.0, rad_to_deg(-ra), 0.0), Vector3(0.24, 5.10, 0.24), "timber_beam_dark", 2.0)

	# 3. Corbelled Sage-Trim Starlight Observatory Drum (Y = 11.22..13.52 above Plaza)
	_mats.add_cylinder_pillar(g, "StarlightGalleryCorbel", tp + Vector3(0.0, 11.12, 0.0), 2.48, 0.34, "timber_beam_dark", 12, 2.5, Color.WHITE, false, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "StarlightObservatoryDrum", tp + Vector3(0.0, 11.46, 0.0), 2.38, 2.12, "plaster_sage_trim", 12, 3.0, Color.WHITE, true, LAYER_SOLID)

	# 4. Flared Slate-Blue Conical Spire Turret + Brass Finial
	R27Props3D.add_3d_conical_turret(
		g, _mats, "StarlightTowerSpire",
		tp + Vector3(0.0, 13.45, 0.0), Vector3(1.18, 1.44, 1.18), 15.0,
		"roof_slate_blue", Color(0.92, 0.96, 1.0)
	)

	# 5. Arched Oak Entrance Door (facing SW/W toward Plaza & NE Stair) + 8 Warm Glowing Observatory Windows
	_panel(g, "StarlightTowerDoor", tp + Vector3(-2.36, 1.35, 0.0), Vector3(0.16, 2.55, 1.35), "door_oak_arched", 1.35, 2.55, Color.WHITE, 0.0, true, LAYER_SOLID)
	for wi in range(4):
		var wa := float(wi) * TAU / 4.0 + 0.35
		var mid_p := tp + Vector3(cos(wa) * 2.16, 8.6, sin(wa) * 2.16)
		_add_xform_box(g, "StarlightMidWin_%d" % wi, mid_p, Vector3(0.0, rad_to_deg(-wa), 0.0), Vector3(0.18, 1.55, 0.92), "window_warm_leaded", 1.0, Color(1.10, 1.02, 0.86), false)
	for oi in range(8):
		var oa := float(oi) * TAU / 8.0
		var obs_p := tp + Vector3(cos(oa) * 2.40, 12.50, sin(oa) * 2.40)
		_panel(g, "StarlightObsGlow_%d" % oi, obs_p, Vector3(0.18, 1.18, 0.72), "window_warm_leaded", 0.72, 1.18, Color(1.15, 1.06, 0.82), 0.78, false, LAYER_SOLID)
		# Rotate glow panel tangentially
		var obs_node := g.get_node_or_null("StarlightObsGlow_%d" % oi) as Node3D
		if obs_node != null:
			obs_node.rotation_degrees.y = rad_to_deg(-oa)

	# 6. Warm Porch Lantern + Starlight Beacon OmniLight
	R27Props3D.add_3d_lantern(g, _mats, "StarlightPorchLantern", tp + Vector3(-2.68, 2.55, 0.0), 0.44, 0.54, 1.55, true)
	var sl_light := OmniLight3D.new()
	sl_light.name = "StarlightTowerWarmBeacon"
	sl_light.position = tp + Vector3(-1.4, 12.6, 1.4)
	sl_light.light_color = Color("#FFD488")
	sl_light.light_energy = 1.65
	sl_light.omni_range = 13.0
	sl_light.shadow_enabled = false
	g.add_child(sl_light)
	_lantern_lights.append({"light": sl_light, "base_energy": 1.65, "phase": 2.3})

	_record_audit("landmark_starlight_tower", "building", tp, Vector3(5.2, 19.5, 5.2), PLAZA_Y, g)


func _build_west_canyon_promenade() -> void:
	var g := _make_group("Tier2_WestCanyonPromenade")
	for bz: float in [-34.0, -25.0, -16.0, -11.0]:
		_box(g, "WestBenchSeat_%.0f" % bz, Vector3(-29.8, PLAZA_Y + 0.42, bz), Vector3(0.56, 0.14, 1.9), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
		_box(g, "WestBenchLeg_%.0f" % bz, Vector3(-29.8, PLAZA_Y + 0.20, bz), Vector3(0.42, 0.40, 1.5), "stone_foundation", 2.0, Color.WHITE, false, LAYER_SOLID)
		_add_streetlamp(g, "WestRimLamp_%.0f" % bz, Vector3(-30.6, PLAZA_Y, bz + 2.2), 1.55, 8.5, bz * 0.3)

	_add_balustrade_segment(g, "WestCanyonBal", Vector3(-31.7, PLAZA_Y, -41.7), Vector3(-31.7, PLAZA_Y, -9.2), 1.05)


func _add_balustrade_segment(parent: Node3D, b_name: String, p0: Vector3, p1: Vector3, height: float = 1.05) -> void:
	var span := p1 - p0
	var length := span.length()
	if length < 0.2:
		return
	var mid := (p0 + p1) * 0.5
	var yaw := rad_to_deg(atan2(-span.z, span.x))

	_add_xform_box(parent, b_name + "_Base", mid + Vector3(0.0, 0.14, 0.0), Vector3(0.0, yaw, 0.0), Vector3(length, 0.28, 0.34), "stone_foundation", 3.0)
	_add_xform_box(parent, b_name + "_Rail", mid + Vector3(0.0, height - 0.09, 0.0), Vector3(0.0, yaw, 0.0), Vector3(length, 0.18, 0.38), "plaza_flagstone", 3.0, Color(1.05, 1.03, 1.0))

	var n_posts := maxi(2, int(ceil(length / 2.4)) + 1)
	for i in range(n_posts):
		var t := float(i) / float(n_posts - 1)
		var pp := p0.lerp(p1, t)
		_add_xform_box(parent, "%s_Post_%d" % [b_name, i], pp + Vector3(0.0, height * 0.5, 0.0), Vector3(0.0, yaw, 0.0), Vector3(0.28, height, 0.30), "stone_foundation", 2.0)

	_mats.add_world_collider_box(parent, b_name + "_GuardCol", mid + Vector3(0.0, 1.15, 0.0), Vector3(length + 0.3, 2.3, 0.45), yaw, LAYER_GUARDRAIL)


# ---------------------------------------------------------------------------
# 4. 2nd Seamless Enterable Building: Windbell Guild Hall (14m x 11m)
#    Center = (21.5, 26.4, -24.0), Floor = 26.44m, West Door = (14.5, 26.44, -24.0)
# ---------------------------------------------------------------------------
func _build_windbell_guild_hall() -> void:
	_guild_root = _make_group("WindbellGuildHall")
	var pers := Node3D.new()
	pers.name = "GuildPersistentGroup"
	_guild_root.add_child(pers)

	_guild_south_cutaway = Node3D.new()
	_guild_south_cutaway.name = "GuildSouthCutawayGroup"
	_guild_root.add_child(_guild_south_cutaway)
	_mats.mark_no_batch(_guild_south_cutaway)

	_guild_south_roof = Node3D.new()
	_guild_south_roof.name = "GuildSouthRoofGroup"
	_guild_root.add_child(_guild_south_roof)
	_mats.mark_no_batch(_guild_south_roof)

	_guild_west_cutaway = Node3D.new()
	_guild_west_cutaway.name = "GuildWestCutawayGroup"
	_guild_root.add_child(_guild_west_cutaway)
	_mats.mark_no_batch(_guild_west_cutaway)

	_guild_upper_roof = Node3D.new()
	_guild_upper_roof.name = "GuildUpperRoofGroup"
	_guild_root.add_child(_guild_upper_roof)
	_mats.mark_no_batch(_guild_upper_roof)

	_guild_cam_blocker = StaticBody3D.new()
	_guild_cam_blocker.name = "GuildCameraBlocker"
	_guild_cam_blocker.collision_layer = LAYER_CAMERA_WALL
	_guild_cam_blocker.collision_mask = 0
	_guild_root.add_child(_guild_cam_blocker)

	var c := GUILD_CENTER
	var fy := GUILD_FLOOR_Y
	var ey := GUILD_EAVE_Y
	var py := GUILD_PEAK_Y
	var hw := GUILD_HALF_W
	var hd := GUILD_HALF_D
	var wt := GUILD_WALL_T
	var wall_h := ey - fy  # 4.36m

	# 1. Floor slab & West plaza entry ramp
	_box(pers, "GuildFloorOak", Vector3(c.x, fy - 0.12, c.z), Vector3(hw * 2.0, 0.24, hd * 2.0), "wood_planks_oak", 3.5, Color.WHITE, true, LAYER_WALKABLE)
	_box(pers, "GuildWestPorchPad", Vector3(c.x - hw - 0.85, fy - 0.12, c.z), Vector3(1.7, 0.24, 5.2), "plaza_flagstone", 3.0, Color.WHITE, true, LAYER_WALKABLE)
	_stair(pers, "GuildPorchStep", Vector3(c.x - hw - 2.35, PLAZA_Y, c.z), Vector3(c.x - hw - 1.70, fy, c.z), 5.2, 2, "plaza_flagstone", "stone_foundation", 3.0, true)

	# 2. Persistent North & East Walls
	var n_z := c.z - hd + wt * 0.5
	for seg in [[c.x - hw, c.x - 4.8], [c.x - 2.2, c.x + 2.2], [c.x + 4.8, c.x + hw]]:
		var sx0 := float(seg[0])
		var sx1 := float(seg[1])
		_box(pers, "GuildN_Pier_%.1f" % sx0, Vector3((sx0 + sx1) * 0.5, fy + wall_h * 0.5, n_z), Vector3(sx1 - sx0, wall_h, wt), "plaster_timber_cream", 4.0, Color.WHITE, true, LAYER_SOLID)
	for wx: float in [c.x - 3.5, c.x + 3.5]:
		_box(pers, "GuildN_Apron_%.1f" % wx, Vector3(wx, fy + 0.34, n_z), Vector3(2.6, 0.68, wt), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
		_box(pers, "GuildN_Lintel_%.1f" % wx, Vector3(wx, ey - 0.38, n_z), Vector3(2.6, 0.76, wt), "plaster_timber_cream", 4.0, Color.WHITE, true, LAYER_SOLID)
		_panel(pers, "GuildN_Win_%.1f" % wx, Vector3(wx, fy + 2.14, n_z), Vector3(2.5, 2.8, 0.14), "window_warm_leaded", 2.5, 2.8, Color(1.06, 1.0, 0.92), 0.25, true, LAYER_SOLID)

	var e_x := c.x + hw - wt * 0.5
	var s_z := c.z + hd - wt * 0.5
	_box(pers, "GuildE_WallPlinth", Vector3(e_x, fy + 0.42, c.z), Vector3(wt, 0.84, hd * 2.0), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(pers, "GuildE_WallUpper", Vector3(e_x, fy + 0.84 + (wall_h - 0.84) * 0.5, c.z), Vector3(wt, wall_h - 0.84, hd * 2.0), "plaster_timber_cream", 4.0, Color.WHITE, true, LAYER_SOLID)

	# R27 Fix for Showcase 08 far-right cutaway edge: persistent SE corner enclosure + timber pilasters!
	_box(pers, "GuildSE_CornerPilaster", Vector3(e_x, fy + wall_h * 0.5, s_z), Vector3(0.46, wall_h, 0.46), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)
	_box(pers, "GuildSE_ReturnPlinth", Vector3(c.x + hw - 0.85, fy + 0.42, s_z), Vector3(1.50, 0.84, wt), "stone_foundation", 3.0, Color.WHITE, false, LAYER_SOLID)
	_box(pers, "GuildSE_ReturnUpper", Vector3(c.x + hw - 0.85, fy + 0.84 + (wall_h - 0.84) * 0.5, s_z), Vector3(1.50, wall_h - 0.84, wt), "plaster_timber_cream", 4.0, Color.WHITE, false, LAYER_SOLID)
	_box(pers, "GuildSE_ReturnTopBeam", Vector3(c.x + hw - 0.85, ey - 0.08, s_z), Vector3(1.60, 0.24, wt + 0.08), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)
	for pz_pil: float in [c.z - hd + 0.22, c.z - 1.65, c.z + 1.65, c.z + hd - 0.22]:
		_box(pers, "GuildE_TimberPilaster_%.1f" % pz_pil, Vector3(e_x - wt * 0.5 - 0.06, fy + wall_h * 0.5, pz_pil), Vector3(0.24, wall_h, 0.26), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)

	# 3. Persistent Wall Colliders for West & South walls
	var w_x := c.x - hw + wt * 0.5
	_mats.add_world_collider_box(pers, "GuildSouthWall_Col", Vector3(c.x, fy + wall_h * 0.5, s_z), Vector3(hw * 2.0, wall_h, wt), 0.0, LAYER_SOLID)
	_mats.add_world_collider_box(pers, "GuildWestWallN_Col", Vector3(w_x, fy + wall_h * 0.5, c.z - 3.45), Vector3(wt, wall_h, 4.1), 0.0, LAYER_SOLID)
	_mats.add_world_collider_box(pers, "GuildWestWallS_Col", Vector3(w_x, fy + wall_h * 0.5, c.z + 3.45), Vector3(wt, wall_h, 4.1), 0.0, LAYER_SOLID)
	_mats.add_world_collider_box(_guild_cam_blocker, "GuildCam_S", Vector3(c.x, fy + 2.6, s_z), Vector3(hw * 2.0, 5.2, 0.45), 0.0, LAYER_CAMERA_WALL)
	_mats.add_world_collider_box(_guild_cam_blocker, "GuildCam_W", Vector3(w_x, fy + 2.6, c.z), Vector3(0.45, 5.2, hd * 2.0), 0.0, LAYER_CAMERA_WALL)

	# 4. West Cutaway Facade
	for z_seg in [[c.z - hd, c.z - 4.4], [c.z - 2.2, c.z - 1.4], [c.z + 1.4, c.z + 2.2], [c.z + 4.4, c.z + hd]]:
		var z0 := float(z_seg[0])
		var z1 := float(z_seg[1])
		_box(_guild_west_cutaway, "GuildW_Pier_%.1f" % z0, Vector3(w_x, fy + wall_h * 0.5, (z0 + z1) * 0.5), Vector3(wt, wall_h, z1 - z0), "plaster_timber_cream", 4.0, Color.WHITE, false, LAYER_SOLID, false)
	for wz: float in [c.z - 3.3, c.z + 3.3]:
		_box(_guild_west_cutaway, "GuildW_Apron_%.1f" % wz, Vector3(w_x, fy + 0.34, wz), Vector3(wt, 0.68, 2.2), "stone_foundation", 4.0, Color.WHITE, false, LAYER_SOLID, false)
		_box(_guild_west_cutaway, "GuildW_Lintel_%.1f" % wz, Vector3(w_x, ey - 0.38, wz), Vector3(wt, 0.76, 2.2), "plaster_timber_cream", 4.0, Color.WHITE, false, LAYER_SOLID, false)
		_panel(_guild_west_cutaway, "GuildW_Win_%.1f" % wz, Vector3(w_x, fy + 2.14, wz), Vector3(0.14, 2.8, 2.15), "window_warm_leaded", 2.15, 2.8, Color(1.06, 1.0, 0.92), 0.25, false, LAYER_SOLID, false)
		R27Props3D.add_3d_flower_box(_guild_west_cutaway, _mats, "GuildW_Flower_%.1f" % wz, Vector3(c.x - hw - 0.32, fy, wz), 1.35, 0.60, 90.0, false)
	_box(_guild_west_cutaway, "GuildW_DoorHeader", Vector3(w_x, fy + 3.63, c.z), Vector3(wt, 1.46, 2.8), "plaster_timber_cream", 4.0, Color.WHITE, false, LAYER_SOLID, false)
	_box(_guild_west_cutaway, "GuildW_DoorTimber", Vector3(w_x, fy + 2.98, c.z), Vector3(wt + 0.12, 0.22, 3.2), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID, false)
	R27Props3D.add_3d_chapel_banner(_guild_west_cutaway, _mats, "GuildBannerL", Vector3(c.x - hw - 0.24, fy + 1.85, c.z - 1.75), 0.68, 1.50, 90.0, false)
	R27Props3D.add_3d_chapel_banner(_guild_west_cutaway, _mats, "GuildBannerR", Vector3(c.x - hw - 0.24, fy + 1.85, c.z + 1.75), 0.68, 1.50, 90.0, false)
	_box(_guild_west_cutaway, "GuildPorchLamp_Arm", Vector3(c.x - hw - 0.28, fy + 3.12, c.z), Vector3(0.56, 0.08, 0.08), "timber_beam_dark", 1.0, Color.WHITE, false, LAYER_SOLID, false)
	R27Props3D.add_3d_lantern(_guild_west_cutaway, _mats, "GuildPorchLamp", Vector3(c.x - hw - 0.55, fy + 2.55, c.z), 0.48, 0.56, 1.45, false)

	# 5. South Cutaway Facade (stops cleanly at c.x + hw - 1.60 so it doesn't Z-fight persistent SE corner return!)
	for x_seg in [[c.x - hw, c.x - 5.2], [c.x - 2.8, c.x - 1.2], [c.x + 1.2, c.x + 2.8], [c.x + 5.2, c.x + hw - 1.60]]:
		var x0 := float(x_seg[0])
		var x1 := float(x_seg[1])
		_box(_guild_south_cutaway, "GuildS_Pier_%.1f" % x0, Vector3((x0 + x1) * 0.5, fy + wall_h * 0.5, s_z), Vector3(x1 - x0, wall_h, wt), "plaster_timber_cream", 4.0, Color.WHITE, false, LAYER_SOLID, false)
	for wx: float in [c.x - 4.0, c.x, c.x + 4.0]:
		_box(_guild_south_cutaway, "GuildS_Apron_%.1f" % wx, Vector3(wx, fy + 0.34, s_z), Vector3(2.4, 0.68, wt), "stone_foundation", 4.0, Color.WHITE, false, LAYER_SOLID, false)
		_box(_guild_south_cutaway, "GuildS_Lintel_%.1f" % wx, Vector3(wx, ey - 0.38, s_z), Vector3(2.4, 0.76, wt), "plaster_timber_cream", 4.0, Color.WHITE, false, LAYER_SOLID, false)
		_panel(_guild_south_cutaway, "GuildS_Win_%.1f" % wx, Vector3(wx, fy + 2.14, s_z), Vector3(2.35, 2.8, 0.14), "window_warm_leaded", 2.35, 2.8, Color(1.06, 1.0, 0.92), 0.25, false, LAYER_SOLID, false)

	# 6. Automatic Double Oak Door on West Plaza Entrance
	_build_guild_west_auto_door(Vector3(w_x, fy, c.z), 2.80, 2.90)

	# 7. Vaulted Oak Ceiling Trusses, Ridge/Eave Plates & Split Roof Slopes
	_box(pers, "GuildRidgeBeam", Vector3(c.x, py - 0.10, c.z), Vector3(hw * 2.0 - 0.1, 0.24, 0.24), "timber_beam_dark", 4.0, Color.WHITE, false, LAYER_SOLID)
	_box(pers, "GuildEavePlateN", Vector3(c.x, ey - 0.02, n_z), Vector3(hw * 2.0, 0.22, wt + 0.14), "timber_beam_dark", 4.0, Color.WHITE, false, LAYER_SOLID)
	_box(pers, "GuildEavePlateE", Vector3(e_x, ey - 0.02, c.z), Vector3(wt + 0.14, 0.22, hd * 2.0), "timber_beam_dark", 4.0, Color.WHITE, false, LAYER_SOLID)
	for tx: float in [c.x - 3.6, c.x, c.x + 3.6]:
		_box(pers, "GuildTrussTie_%.1f" % tx, Vector3(tx, ey - 0.08, c.z), Vector3(0.20, 0.22, hd * 2.0 - 0.4), "timber_beam_dark", 4.0, Color.WHITE, false, LAYER_SOLID)
		_box(pers, "GuildTrussKing_%.1f" % tx, Vector3(tx, (ey + py) * 0.5, c.z), Vector3(0.20, py - ey, 0.22), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)
		var r_len := sqrt(hd * hd + (py - ey) * (py - ey))
		var r_deg := rad_to_deg(atan2(py - ey, hd))
		for sgn: float in [-1.0, 1.0]:
			_add_xform_box(pers, "GuildRafter_%.1f_%d" % [tx, int(sgn)], Vector3(tx, (ey + py) * 0.5, c.z + sgn * hd * 0.5), Vector3(sgn * r_deg, 0.0, 0.0), Vector3(0.18, 0.22, r_len), "timber_beam_dark", 4.0)

	_build_guild_gable(pers, "GuildGable_E", e_x, wt, hd * 2.0 + 0.20, ey - 0.10, py + 0.04, c.z)
	_build_guild_gable(_guild_west_cutaway, "GuildGable_W", w_x, wt, hd * 2.0 + 0.20, ey - 0.10, py + 0.04, c.z)

	_build_guild_roof_half(_guild_upper_roof, "GuildNorthRoof", c, hw + 0.7, hd + 0.7, ey, py, -1.0)
	_build_guild_roof_half(_guild_south_roof, "GuildSouthRoof", c, hw + 0.7, hd + 0.7, ey, py, 1.0)

	# 8. Guild Hall Interior Furnishings
	_box(pers, "GuildCenterRug", Vector3(c.x, fy + 0.008, c.z), Vector3(7.6, 0.016, 5.6), "rug_teal_cream", 2.8, Color.WHITE, false, LAYER_WALKABLE)
	_box(pers, "GuildEntryRunner", Vector3(c.x - 4.8, fy + 0.010, c.z), Vector3(4.0, 0.016, 2.2), "rug_crimson_gold", 2.5, Color.WHITE, false, LAYER_WALKABLE)

	var tbl_x := c.x + 0.8
	_box(pers, "GuildMapTableTop", Vector3(tbl_x, fy + 0.78, c.z), Vector3(2.80, 0.12, 1.80), "wood_oak_furniture", 2.2, Color.WHITE, true, LAYER_SOLID)
	for lx: float in [-1.1, 1.1]:
		for lz: float in [-0.65, 0.65]:
			_box(pers, "GuildMapLeg_%.1f_%.1f" % [lx, lz], Vector3(tbl_x + lx, fy + 0.36, c.z + lz), Vector3(0.14, 0.72, 0.14), "timber_beam_dark", 1.5, Color.WHITE, false, LAYER_SOLID)
	_panel(pers, "GuildTacticalMapSheet", Vector3(tbl_x, fy + 0.85, c.z), Vector3(2.10, 0.02, 1.30), "bounty_board_parchment", 2.1, 1.3, Color(1.04, 1.0, 0.92), 0.10, false, LAYER_SOLID)
	var scroll_m := R27Props3D._get_lathe_mesh(_mats, [Vector2(0.042, -0.26), Vector2(0.042, 0.26)], 8, "bounty_board_parchment", 0.6, Color(1.06, 1.0, 0.88))
	R27Props3D._spawn_mesh(pers, _mats, "GuildMapScrollE", scroll_m, Vector3(tbl_x + 1.08, fy + 0.885, c.z - 0.18), Vector3(90.0, 12.0, 0.0), false, true)
	R27Props3D._spawn_mesh(pers, _mats, "GuildMapScrollW", scroll_m, Vector3(tbl_x - 1.08, fy + 0.885, c.z + 0.36), Vector3(90.0, -24.0, 0.0), false, true)
	var compass_m := R27Props3D._get_lathe_mesh(_mats, [Vector2(0.105, 0.0), Vector2(0.105, 0.036)], 10, "wood_oak_furniture", 0.5, Color(1.28, 1.04, 0.48))
	R27Props3D._spawn_mesh(pers, _mats, "GuildMapCompassBase", compass_m, Vector3(tbl_x + 0.72, fy + 0.86, c.z + 0.42), Vector3.ZERO, false, true)
	R27Props3D._add_rot_box(pers, _mats, "GuildMapCompassNeedle", Vector3(tbl_x + 0.72, fy + 0.905, c.z + 0.42), Vector3(0.15, 0.018, 0.03), Vector3(0.0, 32.0, 0.0), "awning_red_cream", 0.4, Color(1.1, 0.32, 0.28), 0.0, false, true)
	R27Props3D._add_rot_box(pers, _mats, "GuildMapTomeA", Vector3(tbl_x - 0.86, fy + 0.875, c.z - 0.54), Vector3(0.32, 0.07, 0.24), Vector3(0.0, 8.0, 0.0), "plaster_timber_cream", 0.8, Color(0.82, 0.28, 0.24), 0.0, false, true)
	R27Props3D._add_rot_box(pers, _mats, "GuildMapTomeB", Vector3(tbl_x - 0.84, fy + 0.935, c.z - 0.52), Vector3(0.28, 0.055, 0.21), Vector3(0.0, 22.0, 0.0), "plaster_timber_cream", 0.8, Color(0.26, 0.50, 0.76), 0.0, false, true)
	_record_audit("guild_map_table", "furniture", Vector3(tbl_x, fy, c.z), Vector3(2.8, 0.9, 1.8), fy, pers)

	for b_z: float in [c.z - 3.4, c.z + 3.4]:
		_box(pers, "GuildShelfE_%.1f" % b_z, Vector3(e_x - 0.52, fy + 1.45, b_z), Vector3(0.58, 2.90, 2.80), "wood_oak_furniture", 2.5, Color.WHITE, true, LAYER_SOLID)
		_panel(pers, "GuildShelfBackE_%.1f" % b_z, Vector3(e_x - 0.82, fy + 1.45, b_z), Vector3(0.04, 2.75, 2.65), "wood_planks_oak", 2.65, 2.75, Color(0.45, 0.36, 0.28), 0.0, false, LAYER_SOLID)
		R27Props3D.add_3d_bookshelf_books(pers, _mats, "GuildShelfBooksE_%.1f" % b_z, Vector3(e_x - 0.84, fy + 1.45, b_z), 2.55, 2.68, -90.0)
	_box(pers, "GuildShelfN", Vector3(c.x, fy + 1.35, n_z + 0.50), Vector3(3.6, 2.70, 0.56), "wood_oak_furniture", 2.5, Color.WHITE, true, LAYER_SOLID)
	_panel(pers, "GuildShelfBackN", Vector3(c.x, fy + 1.35, n_z + 0.79), Vector3(3.4, 2.55, 0.04), "wood_planks_oak", 3.4, 2.55, Color(0.45, 0.36, 0.28), 0.0, false, LAYER_SOLID)
	R27Props3D.add_3d_bookshelf_books(pers, _mats, "GuildShelfBooksN", Vector3(c.x, fy + 1.35, n_z + 0.81), 3.30, 2.48, 0.0)

	# Guild Stone Fireplace + Iron Kettle + Crackling Warm Hearth Light
	_box(pers, "GuildHearthBase", Vector3(e_x - 0.65, fy + 1.15, c.z), Vector3(0.88, 2.30, 2.20), "hearth_brick_stone", 3.0, Color.WHITE, true, LAYER_SOLID)
	_box(pers, "GuildHearthMantel", Vector3(e_x - 0.72, fy + 2.20, c.z), Vector3(1.10, 0.22, 2.45), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)
	var flue_bot := fy + 2.22
	var flue_top := py + 1.20
	_box(pers, "GuildHearthFlue", Vector3(e_x - 0.55, (flue_bot + flue_top) * 0.5, c.z), Vector3(0.75, flue_top - flue_bot, 1.40), "hearth_brick_stone", 3.5, Color.WHITE, true, LAYER_SOLID)
	_guild_hearth_flame = R27Props3D.add_3d_hearth_fire(pers, _mats, "GuildHearthFire3D", Vector3(e_x - 1.18, fy + 0.08, c.z), 1.02, -90.0)
	var kettle := R27Props3D.add_3d_hearth_kettle(pers, _mats, "GuildHearthKettle3D", Vector3(e_x - 1.18, fy + 0.22, c.z), true)
	if kettle != null:
		kettle.rotation_degrees.y = 90.0

	_guild_hearth_light = OmniLight3D.new()
	_guild_hearth_light.name = "GuildHearthOmni"
	_guild_hearth_light.position = Vector3(e_x - 1.9, fy + 1.25, c.z)
	_guild_hearth_light.light_color = Color("#FF8C36")
	_guild_hearth_light.light_energy = 3.20
	_guild_hearth_light.omni_range = 11.5
	_guild_hearth_light.omni_attenuation = 1.25
	_guild_hearth_light.shadow_enabled = false
	pers.add_child(_guild_hearth_light)

	# Guild Clerk Oak Desk
	var dk_pos := Vector3(c.x + 3.3, fy, c.z + 2.8)
	_box(pers, "GuildClerkDeskTop", dk_pos + Vector3(0.0, 0.78, 0.0), Vector3(1.85, 0.10, 0.84), "wood_oak_furniture", 1.8, Color.WHITE, true, LAYER_SOLID)
	_box(pers, "GuildClerkDeskApron", dk_pos + Vector3(0.0, 0.56, 0.0), Vector3(1.62, 0.34, 0.62), "wood_planks_oak", 1.8, Color(0.92, 0.86, 0.78), false, LAYER_SOLID)
	for dlx: float in [-0.78, 0.78]:
		for dlz: float in [-0.30, 0.30]:
			_box(pers, "GuildClerkLeg_%.1f_%.1f" % [dlx, dlz], dk_pos + Vector3(dlx, 0.37, dlz), Vector3(0.11, 0.74, 0.11), "timber_beam_dark", 1.4, Color.WHITE, false, LAYER_SOLID)
	_panel(pers, "GuildClerkLedger", dk_pos + Vector3(-0.25, 0.84, 0.0), Vector3(0.75, 0.02, 0.52), "bounty_board_parchment", 0.75, 0.52, Color(1.04, 1.0, 0.92), 0.12, false, LAYER_SOLID)
	R27Props3D._spawn_mesh(pers, _mats, "GuildClerkScroll", scroll_m, dk_pos + Vector3(0.50, 0.87, 0.22), Vector3(90.0, -18.0, 0.0), false, true)
	R27Props3D._add_rot_box(pers, _mats, "GuildClerkTomeA", dk_pos + Vector3(0.54, 0.865, -0.14), Vector3(0.30, 0.065, 0.22), Vector3(0.0, -6.0, 0.0), "plaster_timber_cream", 0.8, Color(0.36, 0.66, 0.40), 0.0, false, true)
	R27Props3D._add_rot_box(pers, _mats, "GuildClerkTomeB", dk_pos + Vector3(0.53, 0.925, -0.13), Vector3(0.26, 0.055, 0.20), Vector3(0.0, 14.0, 0.0), "plaster_timber_cream", 0.8, Color(0.74, 0.44, 0.28), 0.0, false, true)
	var inkwell_m := R27Props3D._get_lathe_mesh(_mats, [Vector2(0.055, 0.0), Vector2(0.062, 0.04), Vector2(0.035, 0.075)], 8, "wood_oak_furniture", 0.4, Color(1.24, 1.00, 0.48))
	R27Props3D._spawn_mesh(pers, _mats, "GuildClerkInkwell", inkwell_m, dk_pos + Vector3(0.22, 0.83, -0.22), Vector3.ZERO, false, true)
	_box(pers, "GuildBountyFrame", Vector3(c.x - 4.0, fy + 1.45, n_z + 0.36), Vector3(1.55, 1.22, 0.12), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)
	_panel(pers, "GuildBountyParch", Vector3(c.x - 4.0, fy + 1.45, n_z + 0.44), Vector3(1.38, 1.06, 0.04), "bounty_board_parchment", 1.38, 1.06, Color.WHITE, 0.10, false, LAYER_SOLID)

	# 2 Ornate Wrought-Iron Candle Chandeliers anchored cleanly straight into GuildRidgeBeam!
	var rod_top := py - 0.10
	for lx: float in [c.x - 2.6, c.x + 2.6]:
		R27Props3D.add_3d_wrought_chandelier(
			pers, _mats, "GuildWroughtChandelier_%.1f" % lx,
			Vector3(lx, rod_top, c.z), 1.95, 0.95, true, 2.25, 13.0, false
		)

	R27Props3D.add_3d_potted_plant(pers, _mats, "GuildPlantNW", Vector3(c.x - 5.8, fy, c.z - 4.4), 1.0, 15.0)
	R27Props3D.add_3d_potted_plant(pers, _mats, "GuildPlantSW", Vector3(c.x - 5.8, fy, c.z + 4.4), 1.0, -25.0)
	_record_audit("bld_windbell_guild_hall", "building", Vector3(c.x, PLAZA_Y, c.z), Vector3(14.0, 5.6, 11.0), PLAZA_Y, _guild_root)


func _build_guild_west_auto_door(base_center: Vector3, width_m: float, height_m: float) -> void:
	var root := Node3D.new()
	root.name = "Door_GuildHallWest"
	root.position = base_center
	_guild_west_cutaway.add_child(root)

	var leaf_w := width_m * 0.5 - 0.03
	var leaf_h := height_m - 0.04
	var piv_l := Node3D.new()
	piv_l.name = "HingeL"
	piv_l.position = Vector3(0.0, 0.0, -width_m * 0.5 + 0.02)
	root.add_child(piv_l)
	_panel(piv_l, "LeafL", Vector3(0.0, leaf_h * 0.5, leaf_w * 0.5), Vector3(0.10, leaf_h, leaf_w), "door_oak_arched", leaf_w, leaf_h, Color.WHITE, 0.0, false, LAYER_SOLID, false)

	var piv_r := Node3D.new()
	piv_r.name = "HingeR"
	piv_r.position = Vector3(0.0, 0.0, width_m * 0.5 - 0.02)
	root.add_child(piv_r)
	_panel(piv_r, "LeafR", Vector3(0.0, leaf_h * 0.5, -leaf_w * 0.5), Vector3(0.10, leaf_h, leaf_w), "door_oak_arched", leaf_w, leaf_h, Color.WHITE, 0.0, false, LAYER_SOLID, false)

	var cbody := StaticBody3D.new()
	cbody.name = "GuildDoor_ClosedCol"
	cbody.collision_layer = LAYER_SOLID
	cbody.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(0.24, height_m, width_m - 0.20)
	cs.shape = bx
	cs.position = base_center + Vector3(0.0, height_m * 0.5, 0.0)
	cbody.add_child(cs)
	_guild_root.add_child(cbody)

	_guild_doors.append({
		"id": "guild_west_door",
		"world_pos": base_center,
		"piv_l": piv_l,
		"piv_r": piv_r,
		"closed_body": cbody,
		"open_ratio": 0.0,
		"is_open": false,
	})


func _build_guild_gable(parent: Node3D, gname: String, cx: float, thick_x: float, base_z: float, y_base: float, y_peak: float, cz: float) -> void:
	var hx := thick_x * 0.5
	var hz := base_z * 0.5
	var h := y_peak - y_base
	var tile := 4.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_emit_tri_st(st, Vector3(hx, 0.0, hz), Vector3(hx, h, 0.0), Vector3(hx, 0.0, -hz), Vector3(1, 0, 0), Vector2(0.0, h / tile), Vector2(hz / tile, 0.0), Vector2(base_z / tile, h / tile))
	_emit_tri_st(st, Vector3(-hx, 0.0, -hz), Vector3(-hx, h, 0.0), Vector3(-hx, 0.0, hz), Vector3(-1, 0, 0), Vector2(0.0, h / tile), Vector2(hz / tile, 0.0), Vector2(base_z / tile, h / tile))
	st.generate_tangents()
	var mesh := st.commit()
	if mesh != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, _mats.get_world_mat("plaster_timber_cream", Vector2.ONE, Color.WHITE, false, true))
	var mi := MeshInstance3D.new()
	mi.name = gname
	mi.mesh = mesh
	mi.position = Vector3(cx, y_base, cz)
	parent.add_child(mi)

	_box(parent, gname + "_KingStud", Vector3(cx, y_base + h * 0.5, cz), Vector3(thick_x + 0.06, h, 0.20), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)
	var diag_len := sqrt(hz * hz + h * h)
	var diag_deg := rad_to_deg(atan2(h, hz))
	for sgn: float in [-1.0, 1.0]:
		_add_xform_box(parent, "%s_SlopeBeam_%d" % [gname, int(sgn)], Vector3(cx, y_base + h * 0.5, cz + sgn * hz * 0.5), Vector3(sgn * diag_deg, 0.0, 0.0), Vector3(thick_x + 0.08, 0.20, diag_len), "timber_beam_dark", 4.0)


func _build_guild_roof_half(parent: Node3D, rname: String, c: Vector3, hw: float, hd: float, y_eave: float, y_peak: float, z_sgn: float) -> void:
	var rise := y_peak - y_eave
	var slen := sqrt(hd * hd + rise * rise)
	var uw := (hw * 2.0) / 2.2
	var vs := slen / 2.2

	var st_r := SurfaceTool.new()
	st_r.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_ext := Vector3(0.0, hd, z_sgn * rise).normalized()
	if z_sgn < 0.0:
		_emit_quad_st(st_r, Vector3(c.x + hw, y_eave + 0.14, c.z - hd), Vector3(c.x + hw, y_peak + 0.14, c.z + 0.12), Vector3(c.x - hw, y_peak + 0.14, c.z + 0.12), Vector3(c.x - hw, y_eave + 0.14, c.z - hd), n_ext, Vector2(0, vs), Vector2(0, 0), Vector2(uw, 0), Vector2(uw, vs))
	else:
		_emit_quad_st(st_r, Vector3(c.x - hw, y_eave + 0.14, c.z + hd), Vector3(c.x - hw, y_peak + 0.14, c.z - 0.12), Vector3(c.x + hw, y_peak + 0.14, c.z - 0.12), Vector3(c.x + hw, y_eave + 0.14, c.z + hd), n_ext, Vector2(0, vs), Vector2(0, 0), Vector2(uw, 0), Vector2(uw, vs))
	st_r.generate_tangents()
	var m_r := st_r.commit()
	if m_r != null and m_r.get_surface_count() > 0:
		m_r.surface_set_material(0, _mats.get_world_mat("roof_slate_blue", Vector2.ONE, Color.WHITE, false, true))
	var mi_r := MeshInstance3D.new()
	mi_r.name = rname + "_Slope"
	mi_r.mesh = m_r
	parent.add_child(mi_r)

	var st_c := SurfaceTool.new()
	st_c.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_in := Vector3(0.0, -hd, -z_sgn * rise).normalized()
	var in_hw := GUILD_HALF_W + 0.15
	var in_hd := GUILD_HALF_D + 0.15
	if z_sgn < 0.0:
		_emit_quad_st(st_c, Vector3(c.x + in_hw, y_eave - 0.04, c.z - in_hd), Vector3(c.x - in_hw, y_eave - 0.04, c.z - in_hd), Vector3(c.x - in_hw, y_peak - 0.02, c.z + 0.14), Vector3(c.x + in_hw, y_peak - 0.02, c.z + 0.14), n_in, Vector2(0, vs), Vector2(uw, vs), Vector2(uw, 0), Vector2(0, 0))
	else:
		_emit_quad_st(st_c, Vector3(c.x - in_hw, y_eave - 0.04, c.z + in_hd), Vector3(c.x + in_hw, y_eave - 0.04, c.z + in_hd), Vector3(c.x + in_hw, y_peak - 0.02, c.z - 0.14), Vector3(c.x - in_hw, y_peak - 0.02, c.z - 0.14), n_in, Vector2(0, vs), Vector2(uw, vs), Vector2(uw, 0), Vector2(0, 0))
	st_c.generate_tangents()
	var m_c := st_c.commit()
	if m_c != null and m_c.get_surface_count() > 0:
		m_c.surface_set_material(0, _mats.get_world_mat("wood_planks_oak", Vector2.ONE, Color(0.95, 0.88, 0.78), false, true))
	var mi_c := MeshInstance3D.new()
	mi_c.name = rname + "_OakCeiling"
	mi_c.mesh = m_c
	parent.add_child(mi_c)


# ---------------------------------------------------------------------------
# 5. East Plaza Water Channel Source (X = +36.2, Y = 24.0) feeding Waterfall
# ---------------------------------------------------------------------------
func _build_east_waterfall_spring_channel() -> void:
	var g := _make_group("EastWaterfallSpringChannel")
	_box(g, "SpringCliffFoundation", Vector3(36.2, 17.6, 0.9), Vector3(6.8, 12.8, 25.4), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "SpringChannelBedN", Vector3(36.2, MARKET_Y - 0.48, 1.0), Vector3(4.6, 0.56, 25.8), "water_stone_moss", 3.5, Color(0.55, 0.62, 0.64), true, LAYER_SOLID)
	_box(g, "SpringChannelWallNW", Vector3(33.7, MARKET_Y + 0.35, 1.0), Vector3(0.60, 1.15, 25.8), "water_stone_moss", 3.5, Color.WHITE, true, LAYER_GUARDRAIL)
	_box(g, "SpringChannelWallNE", Vector3(38.7, MARKET_Y + 0.35, 1.0), Vector3(0.60, 1.15, 25.8), "water_stone_moss", 3.5, Color.WHITE, true, LAYER_GUARDRAIL)
	_box(g, "SpringHeadArch", Vector3(36.2, MARKET_Y + 1.8, -11.4), Vector3(6.2, 3.6, 1.6), "cliff_rock_strata", 4.0, Color.WHITE, false, LAYER_SOLID)
	_add_water_quad(g, "SpringChannelWaterN", Vector3(36.2, MARKET_Y + 0.04, 1.0), Vector2(4.2, 25.4), false, Vector2(0.0, 1.0), 18.0, 0.22, 0.94)

	_box(g, "SpringAqueductBed", Vector3(36.6, MARKET_Y - 0.52, 29.05), Vector3(3.4, 0.70, 30.3), "water_stone_moss", 3.5, Color(0.55, 0.62, 0.64), true, LAYER_SOLID)
	_box(g, "SpringAqueductWallW", Vector3(35.15, MARKET_Y + 0.35, 29.05), Vector3(0.50, 1.10, 30.3), "water_stone_moss", 3.5, Color.WHITE, true, LAYER_GUARDRAIL)
	_box(g, "SpringAqueductWallE", Vector3(38.05, MARKET_Y + 0.35, 29.05), Vector3(0.50, 1.10, 30.3), "water_stone_moss", 3.5, Color.WHITE, true, LAYER_GUARDRAIL)
	for pz: float in [23.2, 32.5, 40.5]:
		_box(g, "SpringAqueductPier_%.1f" % pz, Vector3(36.8, 17.8, pz), Vector3(2.4, 11.4, 2.0), "cliff_rock_strata", 6.0, Color.WHITE, true, LAYER_SOLID)
	_add_water_quad(g, "SpringChannelWaterS", Vector3(36.6, MARKET_Y + 0.04, 29.4), Vector2(2.4, 31.6), false, Vector2(0.0, 1.0), 18.0, 0.22, 0.94)


# ---------------------------------------------------------------------------
# 5B. Sculpted Blender Stratified Cliff Cladding (Y_top <= 23.08m < 23.2m!)
# ---------------------------------------------------------------------------
func _build_tier2_cliff_cladding() -> void:
	var g := _make_group("Tier2_SculptedCliffCladding")
	var cliff_mat := _mats.get_triplanar_cliff_mat(0.60, Color(0.92, 0.90, 0.88), Color(0.66, 0.86, 0.48), 1.6)

	var specs := [
		["MarketCliffWest_S",  "cliff_strata_a.glb", Vector3(-13.4, 11.8, 12.0),  Vector3(0.64, 0.94, 0.64), -90.0],
		["MarketCliffWest_N",  "cliff_strata_b.glb", Vector3(-13.4, 11.8, 1.5),   Vector3(0.60, 0.94, 0.64), -90.0],
		["MarketCliffSouth_W", "cliff_strata_c.glb", Vector3(-9.6,  11.8, 19.0),  Vector3(0.45, 0.92, 0.56),   0.0],
		["MarketCliffEast_N",  "cliff_strata_a.glb", Vector3(13.4,  11.8, 3.5),   Vector3(0.74, 0.94, 0.60),  90.0],
		["PlazaCliffWest_S",   "cliff_strata_b.glb", Vector3(-31.2, 11.8, -16.8), Vector3(0.82, 0.94, 0.72), -90.0],
		["PlazaCliffWest_N",   "cliff_strata_c.glb", Vector3(-31.2, 11.8, -32.2), Vector3(0.94, 0.94, 0.72), -90.0],
		["PlazaCliffSouth_W",  "cliff_strata_a.glb", Vector3(-23.0, 11.8, -9.2),  Vector3(0.82, 0.94, 0.62),   0.0],
		["PlazaCliffEast_N",   "cliff_strata_b.glb", Vector3(31.2,  11.8, -28.0), Vector3(1.15, 0.94, 0.72),  90.0],
		["SpringCliffEast",    "cliff_strata_c.glb", Vector3(39.4,  11.8, 1.0),   Vector3(1.22, 0.94, 0.68),  90.0],
		["EastOverlookCliffE", "cliff_strata_a.glb", Vector3(24.6,  12.0, 1.0),   Vector3(0.56, 0.92, 0.58),  90.0],
	]
	for sp in specs:
		var sa := sp as Array
		_mats.add_r27_glb_instance(
			g, str(sa[0]), str(sa[1]),
			sa[2] as Vector3, sa[3] as Vector3, float(sa[4]),
			{"_all": cliff_mat}, true, false
		)


# ---------------------------------------------------------------------------
# 5C. Warm Golden-Hour Slanted God-Ray Shafts across Skybridge & Fountain Plaza
# ---------------------------------------------------------------------------
func _build_tier2_godrays() -> void:
	var g := _make_group("Tier2_GodRayShafts")
	var ray_dir := Vector3(0.62, -0.34, -0.71).normalized()
	var specs := [
		["Tier2GodRay_MarketS",   Vector3(-9.5, 36.2, 15.8), 18.0, 0.85, 2.35, 0.14],
		["Tier2GodRay_Skybridge", Vector3(-8.8, 37.2,  2.8), 17.5, 0.90, 2.55, 0.15],
		["Tier2GodRay_Fountain",  Vector3(-11.2, 39.5, -6.5), 22.0, 1.10, 3.15, 0.16],
	]
	for sp in specs:
		var sa := sp as Array
		var mi := _mats.add_godray_beam(
			g, str(sa[0]), sa[1] as Vector3,
			float(sa[2]), float(sa[3]), float(sa[4]), ray_dir, float(sa[5])
		)
		if mi != null and mi.material_override is ShaderMaterial:
			_godray_mats.append(mi.material_override as ShaderMaterial)


# ---------------------------------------------------------------------------
# 6. Perimeter Safety Guardrails (col_layer = 32)
# ---------------------------------------------------------------------------
func _build_perimeter_guardrails() -> void:
	var g := _make_group("Tier2_PerimeterGuardrails")
	var py := PLAZA_Y

	_add_balustrade_segment(g, "PlazaSouthBal_W", Vector3(-31.7, py - 0.02, -8.9), Vector3(-6.7, py - 0.02, -8.9), 1.07)
	_add_balustrade_segment(g, "PlazaSouthBal_E1", Vector3(6.7, py - 0.02, -8.9), Vector3(13.2, py - 0.02, -8.9), 1.07)
	_add_balustrade_segment(g, "PlazaSouthBal_E2", Vector3(16.8, py - 0.02, -8.9), Vector3(31.7, py - 0.02, -8.9), 1.07)

	_add_balustrade_segment(g, "PlazaNorthBal_W", Vector3(-31.7, py, -41.7), Vector3(-11.4, py, -41.7), 1.05)
	_add_balustrade_segment(g, "PlazaNorthBal_E", Vector3(23.0, py, -41.7), Vector3(31.7, py, -41.7), 1.05)

	_add_balustrade_segment(g, "PlazaEastBal", Vector3(31.7, py, -41.7), Vector3(31.7, py, -9.2), 1.05)

	_mats.add_world_collider_box(g, "Market_WestBoundCol", Vector3(-14.0, MARKET_Y + 1.5, 8.0), Vector3(0.6, 3.0, 24.0), 0.0, LAYER_GUARDRAIL)
	_mats.add_world_collider_box(g, "Market_EastBoundCol", Vector3(14.0, MARKET_Y + 1.5, 5.75), Vector3(0.6, 3.0, 19.5), 0.0, LAYER_GUARDRAIL)
	_add_balustrade_segment(g, "EastSkywalkArrBal_N", Vector3(14.0, MARKET_Y, 15.62), Vector3(19.88, MARKET_Y, 15.62), 1.05)
	_add_balustrade_segment(g, "EastSkywalkArrBal_E", Vector3(19.88, MARKET_Y, 15.62), Vector3(19.88, MARKET_Y, 19.85), 1.05)
	_add_balustrade_segment(g, "MarketSouthBal_W", Vector3(-13.8, MARKET_Y, 19.85), Vector3(-2.7, MARKET_Y, 19.85), 1.05)
	_add_balustrade_segment(g, "MarketSouthBal_E", Vector3(2.7, MARKET_Y, 19.85), Vector3(13.8, MARKET_Y, 19.85), 1.05)


# ---------------------------------------------------------------------------
# 7. Register Anchors (Shops, NPCs, Guild Hall Interactions, Plaza Pigeons)
# ---------------------------------------------------------------------------
func _register_anchors() -> void:
	var y := MARKET_Y
	var py := PLAZA_Y

	_shop_anchors = [
		{
			"id": "hawk_forge", "name": "霍克的露天铁匠铺", "title": "霍克的露天铁匠铺",
			"service": "weapon_shop", "shop_type": "weapon",
			"pos": Vector3(-6.2, y, 11.0), "yaw_deg": 90.0, "npc_id": "hawk", "radius": 2.8,
			"label": "[E] 霍克铁匠铺（武器与护甲）", "prompt": "[E] 霍克铁匠铺 · 武器锻造",
		},
		{
			"id": "fruit_stall", "name": "晨露鲜果与花艺摊", "title": "晨露鲜果与花艺摊",
			"service": "fruit", "shop_type": "fruit",
			"pos": Vector3(-6.2, y, 3.5), "yaw_deg": 90.0, "npc_id": "villager_f_fruit", "radius": 2.8,
			"label": "[E] 鲜果花摊（晨露果篮与风铃花）", "prompt": "[E] 鲜果花摊 · 挑选旅途补给",
			"line": "刚摘下的日照金橘和风铃蓝花篮！顺着云梯从河港一路走上来，闻闻花香最解乏啦。",
		},
		{
			"id": "item_alchemy", "name": "风铃炼金药剂屋", "title": "风铃炼金药剂屋",
			"service": "item_shop", "shop_type": "item",
			"pos": Vector3(-6.2, y, -2.0), "yaw_deg": 90.0, "npc_id": "merchant_alchemy", "radius": 2.8,
			"label": "[E] 炼金药铺（治疗药草与魔力以太）", "prompt": "[E] 炼金药铺 · 购买回复药水",
		},
		{
			"id": "mia_bakery", "name": "米娅的晨风面包坊", "title": "米娅的晨风面包坊",
			"service": "bakery", "shop_type": "bakery",
			"pos": Vector3(6.2, y, 11.0), "yaw_deg": -90.0, "npc_id": "mia", "radius": 2.8,
			"label": "[E] 与米娅交谈（晨风面包坊）", "prompt": "[E] 与米娅交谈 / 购买现烤面包",
		},
		{
			"id": "craft_stall", "name": "风铃织锦工艺摊", "title": "风铃织锦工艺摊",
			"service": "craft", "shop_type": "craft",
			"pos": Vector3(6.2, y, 3.5), "yaw_deg": -90.0, "npc_id": "merchant_craft", "radius": 2.8,
			"label": "[E] 织锦工艺摊（晨风铜铃与挂毯）", "prompt": "[E] 织锦工艺摊 · 查看晨风特产",
			"line": "风铃镇手工编织的黄铜风铃与庆典挂毯，挂在山城圣堂和行会里都能听见清脆铃音哦！",
		},
	]

	_npc_anchors = [
		{
			"id": "hawk", "char_key": "hawk", "name": "铁匠霍克", "name_zh": "铁匠霍克",
			"role": "武器店老板", "service": "weapon_shop",
			"pos": Vector3(-7.4, y, 11.0), "yaw_deg": 90.0, "shop_id": "hawk_forge", "dialogue_id": "hawk_forge_talk", "tier": "+24m",
		},
		{
			"id": "villager_f_fruit", "char_key": "villager_f", "name": "花果摊主艾琳", "name_zh": "花果摊主艾琳",
			"role": "集市摊主", "service": "",
			"pos": Vector3(-7.4, y, 3.5), "yaw_deg": 90.0, "shop_id": "fruit_stall", "dialogue_id": "fruit_stall_talk", "tier": "+24m",
			"line": "今天的日照金橘特别甜！从 0m 河港坐水力升降梯上来买一篮鲜果的船员可多了。",
		},
		{
			"id": "merchant_alchemy", "char_key": "merchant", "name": "炼金药师莱昂", "name_zh": "炼金药师莱昂",
			"role": "道具店老板", "service": "item_shop",
			"pos": Vector3(-7.4, y, -2.0), "yaw_deg": 90.0, "shop_id": "item_alchemy", "dialogue_id": "alchemy_talk", "tier": "+24m",
			"line": "各种草药和以太我都配齐了，准备登顶去 +46m 巨风车高台之前随时来补给！",
		},
		{
			"id": "mia", "char_key": "mia", "name": "面包师米娅", "name_zh": "面包师米娅",
			"role": "晨风面包坊店主", "service": "",
			"pos": Vector3(7.2, y, 11.0), "yaw_deg": -90.0, "shop_id": "mia_bakery", "dialogue_id": "mia_locked", "tier": "+24m",
		},
		{
			"id": "merchant_craft", "char_key": "merchant", "name": "风铃织锦匠", "name_zh": "风铃织锦匠",
			"role": "工艺品商人", "service": "",
			"pos": Vector3(7.4, y, 3.5), "yaw_deg": -90.0, "shop_id": "craft_stall", "dialogue_id": "craft_talk", "tier": "+24m",
			"line": "听见拱廊上风铃的声音了吗？那可是从 +46m 峰顶一路传下来的晨风祝福哦。",
		},
		{
			"id": "morris", "char_key": "morris", "name": "镇长莫里斯", "name_zh": "镇长莫里斯",
			"role": "晨风镇镇长", "service": "",
			"pos": Vector3(3.2, py, -12.6), "yaw_deg": -35.0, "shop_id": "", "dialogue_id": "morris_locked", "tier": "+26.4m",
		},
		{
			"id": "guild_clerk", "char_key": "villager_f", "name": "行会书记官 菲娜", "name_zh": "行会书记官 菲娜",
			"role": "晨风冒险者行会书记官", "service": "",
			"pos": Vector3(GUILD_CENTER.x + 3.3, GUILD_FLOOR_Y, GUILD_CENTER.z + 1.8), "yaw_deg": 180.0,
			"shop_id": "", "dialogue_id": "guild_clerk_info", "tier": "+26.4m",
			"lines": [
				"欢迎来到晨风冒险者行会书屋！整座四层山城的情报卷宗和峡谷测绘图都在这里归档呢。",
				"从这里出门沿着东北仪仗石阶一路向上，就能抵达 +34m 晨风圣堂与 +46m 巨风车峰顶观景台！",
			],
		},
		{
			"id": "market_shopper_w", "char_key": "villager_f", "name": "集市居民", "name_zh": "集市居民",
			"role": "行人", "service": "",
			"pos": Vector3(-3.4, y, 5.8), "yaw_deg": -80.0, "shop_id": "", "dialogue_id": "town_chatter_market", "tier": "+24m",
			"line": "清晨的面包香和铁匠铺的炉火声一响，整条 +24m 拱廊大街就热闹起来了！",
		},
		{
			"id": "cafe_guest_e", "char_key": "patron_a", "name": "休假旅人", "name_zh": "休假旅人",
			"role": "咖啡座客人", "service": "",
			"pos": Vector3(5.6, y, -1.0), "yaw_deg": 90.0, "shop_id": "", "dialogue_id": "town_chatter_cafe", "tier": "+24m",
			"line": "坐完东侧水力升降梯上来喝杯热麦茶，看着风铃天桥下往来的行人真是惬意。",
		},
		{
			"id": "canyon_watcher", "char_key": "patron_b", "name": "眺望旅人", "name_zh": "眺望旅人",
			"role": "西峡谷观景游客", "service": "",
			"pos": Vector3(-28.6, py, -18.5), "yaw_deg": -90.0, "shop_id": "", "dialogue_id": "town_chatter_canyon", "tier": "+26.4m",
			"line": "从西侧观景长廊往下望，+12m 七孔石桥、0m 水车磨坊和金黄麦田梯田一目了然！",
		},
		{
			"id": "overlook_watcher", "char_key": "villager_f", "name": "天桥旅人", "name_zh": "天桥旅人",
			"role": "风铃桥游人", "service": "",
			"pos": Vector3(1.5, SKYBRIDGE_Y, 3.8), "yaw_deg": 180.0, "shop_id": "", "dialogue_id": "town_chatter_bridge", "tier": "+28.8m",
			"line": "站在 +28.8m 的风铃天桥上，下面集市的炉火香和远处的瀑布水汽都感受得到！",
		},
	]

	_interact_anchors = [
		{
			"id": "guild_tactical_map",
			"kind": "guild_lore",
			"name": "晨风峡谷立体沙盘图",
			"label": "[E] 查看晨风四层山城测绘图",
			"pos": Vector3(GUILD_CENTER.x + 0.8, GUILD_FLOOR_Y, GUILD_CENTER.z),
			"radius": 2.4,
			"line": "桌上的羊皮卷绘着晨风镇四层地势：0m 河港水车 -> +12m 七孔桥崖壁栈道 -> +24m 拱廊集市与大酒馆 -> +34m 晨风圣堂 -> +46m 巨风车峰顶！",
		},
		{
			"id": "guild_bounty_commissions",
			"kind": "tavern",
			"name": "行会委托公告栏",
			"label": "[E] 查看冒险者行会委托榜",
			"pos": Vector3(GUILD_CENTER.x - 4.0, GUILD_FLOOR_Y, GUILD_CENTER.z - 4.2),
			"radius": 2.4,
		},
	]

	_pigeon_anchors = [
		Vector3(-3.2, py, -12.4),
		Vector3(-4.0, py, -11.2),
		Vector3(4.2, py, -11.4),
		Vector3(3.8, py, -16.0),
		Vector3(-3.8, py, -16.6),
		Vector3(2.2, py, -18.2),
	]
