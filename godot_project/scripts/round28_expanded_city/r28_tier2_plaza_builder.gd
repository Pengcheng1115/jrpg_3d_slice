extends Node3D
class_name R28Tier2PlazaBuilder

## Round 28 (5.5x Grand Capital Expansion) Tier 2 Main Plateau Builder:
##   - Central +24.0m Market Boulevard with 6.5m Open Side Archways (Z in [3.5, 10.0]) & airy high pennants
##   - Spacious +26.4m Windbell Fountain Plaza with wide West & East Avenues (0 trees in West Ave!)
##   - 2nd Seamless Enterable Building: Windbell Guild Hall (21.5, 26.4, -24.0) with 16m+ courtyard,
##     dual sunlit North leaded windows & rich grouped multi-hue 3D library books
##   - West Clocktower Quarter (X in [-86, -30]) w/ 4-sided 3D circular animated clock dials & arched belfry,
##     + NEW Far-West Windbell Grand Academy & Noble Villa Quarter (X in [-144, -86], Z in [-50, +16])
##   - Outer West & South Retaining Cliffs clad w/ sculpted arch_buttress_stone.glb, balconies & vines
##   - East Starlight Botanical Park (X in [30, 88]) w/ StarlightAlchemyTower (58, 26.4, -30),
##     curved stone-curbed flowerbeds, clipped cypress hedges, telescopes, Glazed Conservatory (74, 26.4, -26),
##     + NEW Far-East Stone Amphitheater & Spice Merchant Promenade (X in [88, 146], Z in [-48, +22])
##   - East Artisan Row (Y=+24.0m) w/ stone-curbed Octagonal Artisan Spring Fountain feeding Waterfall (36.2, 23.95, 46.8)

const R27Materials := preload("res://scripts/round27_nextgen/r27_hd2d_materials.gd")
const R27Props3D := preload("res://scripts/round27_nextgen/r27_prop_3d_library.gd")
const R28Trees := preload("res://scripts/round28_expanded_city/r28_tree_3d_library.gd")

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
var _clock_hands: Array[Dictionary] = []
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
	_root.name = "R28Tier2ExpandedCityAndPlaza"
	parent.add_child(_root)

	_build_market_boulevard()
	_build_west_arcade_row()
	_build_east_arcade_row()
	_build_cross_street_skybridge()
	_build_grand_staircase_and_retaining()
	_build_west_market_arch_steps_and_pocket()
	_build_fountain_plaza()
	_build_windbell_fountain(Vector3(0.0, PLAZA_Y, -15.0))
	_build_windbell_guild_hall()

	_build_west_clocktower_quarter()
	_build_far_west_academy_and_villas()
	_build_east_starlight_botanical_park()
	_build_east_artisan_row()
	_build_far_east_amphitheater_and_spice_promenade()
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
	_clock_hands.clear()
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

	for ch in _clock_hands:
		var hp := ch["hour"] as Node3D
		var mp := ch["minute"] as Node3D
		if hp != null and is_instance_valid(hp):
			hp.rotation.z = 0.85 - _anim_t * 0.025
		if mp != null and is_instance_valid(mp):
			mp.rotation.z = -1.05 - _anim_t * 0.30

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
	col_layer: int = 2,
	static_batch: bool = true
) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hx := maxf(0.002, size.x * 0.5)
	var hy := maxf(0.002, size.y * 0.5)
	var hz := maxf(0.002, size.z * 0.5)
	var safe_t := maxf(0.25, tile_m)
	var ux := size.x / safe_t
	var uy := size.y / safe_t
	var uz := size.z / safe_t
	var c := [
		Vector3(-hx, -hy, -hz), Vector3( hx, -hy, -hz),
		Vector3( hx,  hy, -hz), Vector3(-hx,  hy, -hz),
		Vector3(-hx, -hy,  hz), Vector3( hx, -hy,  hz),
		Vector3( hx,  hy,  hz), Vector3(-hx,  hy,  hz),
	]
	_emit_quad_st(st, c[5], c[6], c[2], c[1], Vector3(1, 0, 0), Vector2(0, uy), Vector2(0, 0), Vector2(uz, 0), Vector2(uz, uy))
	_emit_quad_st(st, c[0], c[3], c[7], c[4], Vector3(-1, 0, 0), Vector2(0, uy), Vector2(0, 0), Vector2(uz, 0), Vector2(uz, uy))
	_emit_quad_st(st, c[3], c[2], c[6], c[7], Vector3(0, 1, 0), Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uz), Vector2(0, uz))
	_emit_quad_st(st, c[4], c[5], c[1], c[0], Vector3(0, -1, 0), Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uz), Vector2(0, uz))
	_emit_quad_st(st, c[4], c[7], c[6], c[5], Vector3(0, 0, 1), Vector2(0, uy), Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uy))
	_emit_quad_st(st, c[1], c[2], c[3], c[0], Vector3(0, 0, -1), Vector2(0, uy), Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uy))
	st.generate_tangents()
	var mesh := st.commit()
	if mesh != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, _mats.get_world_mat(tex_key, Vector2.ONE, tint, false, double_sided))
	var mi := MeshInstance3D.new()
	mi.name = bname
	mi.mesh = mesh
	mi.position = center
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	if add_col:
		var sb := _mats.add_box_collider(mi, size, col_layer, bname + "_Col")
		_mats._register_collider_for_batch(sb, static_batch)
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


func _add_mitered_arc_ring(
	parent: Node3D,
	rname: String,
	center: Vector3,
	mid_radius: float,
	height: float,
	thick: float,
	tex_key: String,
	tile_m: float = 2.5,
	tint: Color = Color.WHITE,
	start_ang: float = 0.0,
	end_ang: float = TAU,
	segments: int = 8,
	add_col: bool = true,
	col_layer: int = 2,
	y_base_offset: float = 0.0,
	static_batch: bool = true
) -> MeshInstance3D:
	var segs := maxi(1, segments)
	var span := end_ang - start_ang
	var d_ang := span / float(segs)
	var cos_half := maxf(0.35, cos(d_ang * 0.5))
	var r_in := maxf(0.05, mid_radius - thick * 0.5) / cos_half
	var r_out := (mid_radius + thick * 0.5) / cos_half
	var safe_t := maxf(0.25, tile_m)
	var chord_mid := absf(2.0 * mid_radius * tan(d_ang * 0.5))
	var v_h := height / safe_t
	var v_t := thick / safe_t
	var y0 := 0.0
	var y1 := height

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for si in range(segs):
		var t0 := start_ang + float(si) * d_ang
		var t1 := start_ang + float(si + 1) * d_ang
		var amid := (t0 + t1) * 0.5
		var c0 := cos(t0)
		var s0 := sin(t0)
		var c1 := cos(t1)
		var s1 := sin(t1)
		var p_i0 := Vector3(c0 * r_in, y0, s0 * r_in)
		var p_i1 := Vector3(c1 * r_in, y0, s1 * r_in)
		var p_o0 := Vector3(c0 * r_out, y0, s0 * r_out)
		var p_o1 := Vector3(c1 * r_out, y0, s1 * r_out)
		var p_I0 := Vector3(c0 * r_in, y1, s0 * r_in)
		var p_I1 := Vector3(c1 * r_in, y1, s1 * r_in)
		var p_O0 := Vector3(c0 * r_out, y1, s0 * r_out)
		var p_O1 := Vector3(c1 * r_out, y1, s1 * r_out)

		var u0 := float(si) * chord_mid / safe_t
		var u1 := float(si + 1) * chord_mid / safe_t
		var u_seg := chord_mid / safe_t
		var n_out := Vector3(cos(amid), 0.0, sin(amid)).normalized()
		var n_in := -n_out

		_emit_quad_st(st, p_O0, p_O1, p_I1, p_I0, Vector3.UP, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, v_t), Vector2(u0, v_t))
		_emit_quad_st(st, p_i0, p_i1, p_o1, p_o0, Vector3.DOWN, Vector2(u0, v_t), Vector2(u1, v_t), Vector2(u1, 0.0), Vector2(u0, 0.0))
		_emit_quad_st(st, p_o1, p_O1, p_O0, p_o0, n_out, Vector2(0.0, v_h), Vector2(0.0, 0.0), Vector2(u_seg, 0.0), Vector2(u_seg, v_h))
		_emit_quad_st(st, p_i0, p_I0, p_I1, p_i1, n_in, Vector2(0.0, v_h), Vector2(0.0, 0.0), Vector2(u_seg, 0.0), Vector2(u_seg, v_h))

	if absf(absf(span) - TAU) > 0.01:
		var c_s := cos(start_ang)
		var s_s := sin(start_ang)
		var n_start := Vector3(s_s, 0.0, -c_s).normalized()
		if span < 0.0:
			n_start = -n_start
		_emit_quad_st(
			st,
			Vector3(c_s * r_out, y0, s_s * r_out), Vector3(c_s * r_out, y1, s_s * r_out),
			Vector3(c_s * r_in, y1, s_s * r_in), Vector3(c_s * r_in, y0, s_s * r_in),
			n_start, Vector2(0.0, v_h), Vector2(0.0, 0.0), Vector2(v_t, 0.0), Vector2(v_t, v_h)
		)
		var c_e := cos(end_ang)
		var s_e := sin(end_ang)
		var n_end := Vector3(-s_e, 0.0, c_e).normalized()
		if span < 0.0:
			n_end = -n_end
		_emit_quad_st(
			st,
			Vector3(c_e * r_in, y0, s_e * r_in), Vector3(c_e * r_in, y1, s_e * r_in),
			Vector3(c_e * r_out, y1, s_e * r_out), Vector3(c_e * r_out, y0, s_e * r_out),
			n_end, Vector2(0.0, v_h), Vector2(0.0, 0.0), Vector2(v_t, 0.0), Vector2(v_t, v_h)
		)

	st.generate_tangents()
	var mesh := st.commit()
	if mesh != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, _mats.get_world_mat(tex_key, Vector2.ONE, tint, false, false))
	var mi := MeshInstance3D.new()
	mi.name = rname
	mi.mesh = mesh
	mi.position = center + Vector3(0.0, y_base_offset, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)

	if add_col:
		for si in range(segs):
			var amid := start_ang + (float(si) + 0.5) * d_ang
			var cpos := Vector3(cos(amid) * mid_radius, height * 0.5, sin(amid) * mid_radius)
			var cyaw := rad_to_deg(-amid) + 90.0
			var sb := StaticBody3D.new()
			sb.name = "%s_Col_%d" % [rname, si]
			sb.position = cpos
			sb.rotation_degrees.y = cyaw
			sb.collision_layer = col_layer
			sb.collision_mask = 0
			var cs := CollisionShape3D.new()
			var bx := BoxShape3D.new()
			bx.size = Vector3(maxf(0.25, chord_mid * 0.98), height, thick)
			cs.shape = bx
			sb.add_child(cs)
			mi.add_child(sb)
			_mats._register_collider_for_batch(sb, static_batch)
	return mi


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
	var tree := R28Trees.add_3d_oak_organic(parent, _mats, t_name, base_pos, canopy_scale, yaw_deg, Color(0.99, 1.01, 0.94))
	var cw := 4.4 * canopy_scale
	var ch := 6.2 * canopy_scale
	_record_audit(t_name, "tree", base_pos, Vector3(cw * 0.65, ch, cw * 0.65), base_pos.y, tree)


func _add_pine_tree(parent: Node3D, p_name: String, base_pos: Vector3, scale_f: float, yaw_deg: float, cluster: bool) -> void:
	var pine := (
		R28Trees.add_3d_pine_cluster(parent, _mats, p_name, base_pos, scale_f, yaw_deg, Color(0.96, 1.02, 0.95))
		if cluster
		else R28Trees.add_3d_pine_tall(parent, _mats, p_name, base_pos, scale_f, yaw_deg, Color(0.98, 1.02, 0.96))
	)
	var h := (7.5 if cluster else 8.5) * scale_f
	_record_audit(p_name, "tree", base_pos, Vector3(3.6 * scale_f, h, 3.6 * scale_f), base_pos.y, pine)


func _add_bench(parent: Node3D, b_name: String, base_pos: Vector3, yaw_deg: float, width_m: float = 1.85) -> void:
	_add_xform_box(parent, b_name + "_Seat", base_pos + Vector3(0.0, 0.42, 0.0), Vector3(0.0, yaw_deg, 0.0), Vector3(width_m, 0.14, 0.56), "wood_oak_furniture", 2.0, Color.WHITE, false, true, LAYER_SOLID)
	_add_xform_box(parent, b_name + "_Leg", base_pos + Vector3(0.0, 0.20, 0.0), Vector3(0.0, yaw_deg, 0.0), Vector3(width_m * 0.82, 0.40, 0.42), "stone_foundation", 2.0)
	_record_audit(b_name, "prop", base_pos, Vector3(width_m, 0.50, 0.56), base_pos.y, parent)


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
	R27Props3D._add_rot_box(g, _mats, "Tray", Vector3(0.0, 0.025 * s, 0.0), Vector3(0.66 * s, 0.05 * s, 0.42 * s), Vector3.ZERO, "wood_oak_furniture", 1.0, Color(0.84, 0.70, 0.52), 0.0, false, true)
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
#    With 6.5m Open Side Archways (Z in [3.5, 10.0]) West & East!
# ---------------------------------------------------------------------------
func _build_market_boulevard() -> void:
	var g := _make_group("Tier2_ArcadeBoulevard")
	var y := MARKET_Y

	_box(g, "MainCobbleRoad", Vector3(0.0, y - 0.50, 8.0), Vector3(9.6, 1.00, 24.0), "cobble_street", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "WestArcadeFloor", Vector3(-9.4, y - 0.50, 8.0), Vector3(9.2, 1.00, 24.0), "plaza_flagstone", 4.0, Color(0.98, 0.96, 0.94), true, LAYER_WALKABLE)
	_box(g, "EastArcadeFloor", Vector3(9.4, y - 0.50, 8.0), Vector3(9.2, 1.00, 24.0), "plaza_flagstone", 4.0, Color(0.98, 0.96, 0.94), true, LAYER_WALKABLE)
	_box(g, "EastSkywalkArrivalDeck", Vector3(17.0, y - 0.50, 17.65), Vector3(6.0, 1.00, 4.30), "plaza_flagstone", 4.0, Color(0.98, 0.96, 0.94), true, LAYER_WALKABLE)
	_box(g, "EastSkywalkArrivalPier", Vector3(17.0, 19.0, 17.65), Vector3(3.9, 9.0, 2.8), "cliff_rock_strata", 6.0, Color.WHITE, true, LAYER_SOLID)

	# Recessed Mountain Bastion Core (clad by sculpted cliff_strata GLBs)
	_box(g, "MarketCliffSkirt", Vector3(0.0, 17.5, 7.6), Vector3(26.6, 11.4, 22.6), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)

	# Central Inlaid Flagstone Runner (cleanly segmented around SideArchCrossing & Crosswalks), zero overlap
	for rseg in [[-3.2, -2.65], [-0.95, 3.65], [9.85, 11.55], [13.25, 18.8]]:
		var rz0 := float(rseg[0])
		var rz1 := float(rseg[1])
		_box(g, "CenterStoneRunner_%.1f" % ((rz0 + rz1) * 0.5), Vector3(0.0, y + 0.014, (rz0 + rz1) * 0.5), Vector3(1.8, 0.028, rz1 - rz0), "plaza_flagstone", 4.0, Color(0.90, 0.85, 0.78), false, LAYER_WALKABLE)
	_box(g, "SideArchCrossingPlaza", Vector3(0.0, y + 0.014, 6.75), Vector3(26.0, 0.028, 6.2), "plaza_flagstone", 4.0, Color(0.90, 0.85, 0.78), false, LAYER_WALKABLE)
	for cz: float in [12.4, -1.8]:
		_box(g, "Crosswalk_%.1f" % cz, Vector3(0.0, y + 0.014, cz), Vector3(8.2, 0.028, 1.7), "plaza_flagstone", 4.0, Color(0.88, 0.83, 0.76), false, LAYER_WALKABLE)

	# Raised Weathered Stone Curbs (cleanly broken around the 6.5m Side Archways Z in [3.5, 10.0])
	for sx: float in [-4.92, 4.92]:
		var side_tag := "W" if sx < 0.0 else "E"
		for seg in [[15.8, 13.8], [12.0, 10.3], [3.2, 1.4], [0.2, -0.8]]:
			var z0 := float(seg[1])
			var z1 := float(seg[0])
			var cz := (z0 + z1) * 0.5
			_box(g, "Curb_%s_%.1f" % [side_tag, cz], Vector3(sx, y + 0.05, cz), Vector3(0.32, 0.10, z1 - z0), "curb_stone", 3.0, Color(0.68, 0.62, 0.54), false, LAYER_SOLID)

	# Dark Wet-Slate Drainage Rills (cleanly bridged across Side Archway Z in [3.5, 10.0])
	for side_x: float in [-4.35, 4.35]:
		var tag := "W" if side_x < 0.0 else "E"
		for rseg in [[10.3, 16.5], [-3.2, 3.2]]:
			var z0 := float(rseg[0])
			var z1 := float(rseg[1])
			var rcz := (z0 + z1) * 0.5
			_box(g, "DrainRill_%s_%.0f" % [tag, rcz], Vector3(side_x, y + 0.013, rcz), Vector3(0.38, 0.026, z1 - z0), "water_stone_moss", 2.8, Color(0.34, 0.44, 0.42), false, LAYER_WALKABLE)
			_box(g, "DrainCurbStrip_%s_%.0f" % [tag, rcz], Vector3(side_x + (0.30 if side_x > 0.0 else -0.30), y + 0.028, rcz), Vector3(0.12, 0.056, z1 - z0), "curb_stone", 2.5, Color(0.66, 0.60, 0.52), false, LAYER_WALKABLE)
		for gz: float in [13.2, 1.4, -1.8]:
			_box(g, "DrainGrate_%s_%.0f" % [tag, gz], Vector3(side_x, y + 0.026, gz), Vector3(0.42, 0.052, 0.72), "curb_stone", 1.5, Color(0.56, 0.58, 0.62), false, LAYER_WALKABLE)

	# 8 Warm Glowing Streetlamps flanking Boulevard (outside 6.5m Side Archways)
	var lamp_zs := [15.4, 10.2, 3.2, -2.6]
	for i in range(lamp_zs.size()):
		var lz := float(lamp_zs[i])
		_add_streetlamp(g, "MarketLamp_W_%d" % i, Vector3(-4.52, y, lz), 1.55, 8.6, float(i) * 0.9)
		_add_streetlamp(g, "MarketLamp_E_%d" % i, Vector3(4.52, y, lz), 1.55, 8.6, float(i) * 0.9 + 1.4)

	# South Market Gateway Archway (Z = +19.5) — East side open into East Boulevard (X >= 14)
	_mats.add_arch_opening(g, "SouthMarketGateArch", Vector3(0.0, y, 19.5), 6.2, 4.8, 1.1, 0.0, "stone_foundation", "timber_beam_dark", 4.0, true)
	_box(g, "SouthGateWallW", Vector3(-8.8, y + 2.3, 19.5), Vector3(10.0, 4.6, 1.0), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "SouthGateEastLintel", Vector3(8.8, y + 4.4, 19.5), Vector3(10.0, 0.85, 1.0), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "SouthGateEastPierMid", Vector3(8.8, y + 2.1, 19.5), Vector3(0.8, 4.2, 1.0), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "SouthGateEastPierOuter", Vector3(13.5, y + 2.1, 19.5), Vector3(0.8, 4.2, 1.0), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_roof(g, "SouthGateRoof", Vector3(0.0, y + 5.5, 19.5), 9.0, 2.2, 1.6, 0.0, "roof_slate_blue", 2.0, Color.WHITE, true, false, "plaster_timber_cream")
	R27Props3D.add_3d_pennant_banner(g, _mats, "SouthGateBannerL", Vector3(-3.8, y + 3.4, 18.85), 0.72, 1.35, 0.0, "crimson_gold", true)
	R27Props3D.add_3d_pennant_banner(g, _mats, "SouthGateBannerR", Vector3(3.8, y + 3.4, 18.85), 0.72, 1.35, 0.0, "crimson_gold", true)

	# 3 Airy High Overhead Festival Windbell Pennant Lines spanning across Boulevard
	var line_zs := [14.0, 7.2, -0.8]
	var banner_palette: Array[String] = ["chapel_blue", "crimson_gold", "teal_festival"]
	for li in range(line_zs.size()):
		var pz := float(line_zs[li])
		_box(g, "FestivalRope_%d" % li, Vector3(0.0, y + 5.45, pz), Vector3(10.0, 0.05, 0.05), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)
		for bi in range(5):
			var bx := -3.2 + float(bi) * 1.6
			var sag := -0.20 * sin(float(bi + 1) / 6.0 * PI)
			var p_style: String = banner_palette[(li + bi) % banner_palette.size()]
			R27Props3D.add_3d_pennant_banner(g, _mats, "Pennant_%d_%d" % [li, bi], Vector3(bx, y + 4.68 + sag, pz), 0.40, 0.68, 0.0, p_style, true)
			if bi % 2 == 1:
				_add_hanging_windbell(g, "LineBell_%d_%d" % [li, bi], Vector3(bx + 0.65, y + 5.40 + sag, pz), float(li + bi) * 0.7)

	# 3 High Overhead Clotheslines strung between 2F Arcade facades (Y = 30.2m, clear above raised pennants)
	var cloth_specs := [
		[Vector3(-4.45, y + 6.20, 16.4), Vector3(4.45, y + 6.20, 16.2), 0.42, 11],
		[Vector3(-4.45, y + 6.30, 9.8),  Vector3(4.45, y + 6.30, 9.5),  0.46, 23],
		[Vector3(-4.45, y + 6.20, 1.2),  Vector3(4.45, y + 6.20, 1.4),  0.44, 37],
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

	# Split West Back Wall & Rear Volume cleanly around 6.5m Side Archway (Z in [3.5, 10.0])
	_box(g, "WestBackWall_S", Vector3(-9.8, y + 3.7, 13.3), Vector3(0.55, 7.4, 6.6), "plaster_timber_cream", 5.2, Color.WHITE, true, LAYER_SOLID)
	_box(g, "WestBackWall_N", Vector3(-9.8, y + 3.7, -0.35), Vector3(0.55, 7.4, 7.7), "plaster_timber_cream", 5.2, Color.WHITE, true, LAYER_SOLID)
	_box(g, "WestRearTownVolume_S", Vector3(-11.7, y + 3.6, 13.3), Vector3(3.4, 7.2, 6.44), "plaster_timber_cream", 5.2, Color(0.95, 0.94, 0.92), true, LAYER_SOLID)
	_box(g, "WestRearTownVolume_N", Vector3(-11.7, y + 3.6, -0.35), Vector3(3.4, 7.2, 7.54), "plaster_timber_cream", 5.2, Color(0.95, 0.94, 0.92), true, LAYER_SOLID)
	_box(g, "WestBackPlinth_S", Vector3(-11.4, y + 0.75, 13.3), Vector3(3.9, 1.5, 6.80), "stone_foundation", 4.0, Color.WHITE, false, LAYER_SOLID)
	_box(g, "WestBackPlinth_N", Vector3(-11.4, y + 0.75, -0.35), Vector3(3.9, 1.5, 7.90), "stone_foundation", 4.0, Color.WHITE, false, LAYER_SOLID)

	# Side Archway Stone Jambs & Timber Arch Header (Z in [3.5, 10.0], clear height 3.85m)
	_box(g, "WestArchPier_S", Vector3(-9.8, y + 1.95, 10.2), Vector3(3.8, 3.9, 0.45), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "WestArchPier_N", Vector3(-9.8, y + 1.95, 3.3), Vector3(3.8, 3.9, 0.45), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "WestArchLintel", Vector3(-9.2, y + 3.95, 6.75), Vector3(8.6, 0.42, 6.9), "timber_beam_dark", 3.5, Color.WHITE, false, LAYER_SOLID)
	_box(g, "WestArchTrimBeam", Vector3(-5.05, y + 3.68, 6.75), Vector3(0.18, 0.14, 6.40), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)
	for bz_w: float in [5.45, 6.75, 8.05]:
		_add_hanging_windbell(g, "WestArchBell_%.2f" % bz_w, Vector3(-5.05, y + 3.62, bz_w), bz_w * 0.4)
	for fz_w: float in [3.85, 9.65]:
		_box(g, "WestArchBoxHangerL_%.2f" % fz_w, Vector3(-5.05, y + 3.58, fz_w - 0.36), Vector3(0.10, 0.44, 0.08), "timber_beam_dark", 1.5, Color.WHITE, false, LAYER_SOLID)
		_box(g, "WestArchBoxHangerR_%.2f" % fz_w, Vector3(-5.05, y + 3.58, fz_w + 0.36), Vector3(0.10, 0.44, 0.08), "timber_beam_dark", 1.5, Color.WHITE, false, LAYER_SOLID)
		R27Props3D.add_3d_flower_box(g, _mats, "WestArchFlowerBox_%.2f" % fz_w, Vector3(-5.05, y + 3.16, fz_w), 1.05, 0.48, 90.0, true)

	for div_z: float in [16.2, 10.1, 3.4, 0.0, -3.9]:
		_box(g, "WestShopDivider_%.1f" % div_z, Vector3(-7.4, y + 1.85, div_z), Vector3(4.6, 3.7, 0.36), "plaster_timber_cream", 4.0, Color.WHITE, true, LAYER_SOLID)
		_box(g, "WestDividerTrim_%.1f" % div_z, Vector3(-7.4, y + 0.55, div_z), Vector3(4.64, 1.10, 0.40), "stone_foundation", 4.0, Color.WHITE, false, LAYER_SOLID)

	# Arcade Posts strictly outside Z in [3.5, 10.0]
	var post_zs := [16.0, 13.6, 10.25, 3.25, 1.4, -0.3, -3.8]
	for pzi in range(post_zs.size()):
		var pz := float(post_zs[pzi])
		_box(g, "WestPostBase_%d" % pzi, Vector3(-5.05, y + 0.22, pz), Vector3(0.46, 0.44, 0.46), "stone_foundation", 2.0, Color.WHITE, true, LAYER_SOLID)
		_mats.add_cylinder_pillar(g, "WestPost_%d" % pzi, Vector3(-5.05, y + 0.44, pz), 0.16, 3.30, "timber_beam_dark", 8, 2.0, Color.WHITE, true, LAYER_SOLID)

	# Upper 2F Facade (raised slightly to Y = 27.85m so 6.5m side archway stays lofty & sunlit!)
	_box(g, "West2F_FloorSlab", Vector3(-7.1, y + 3.92, 6.2), Vector3(5.8, 0.28, 20.6), "timber_beam_dark", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "West2F_BayForge", Vector3(-7.1, y + 5.70, 11.9), Vector3(5.4, 3.3, 8.6), "plaster_warm_ochre", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "West2F_BayFruit", Vector3(-7.1, y + 5.70, 4.1), Vector3(5.4, 3.3, 7.2), "plaster_timber_cream", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "West2F_BayAlchemy", Vector3(-7.1, y + 5.70, -1.7), Vector3(5.4, 3.3, 4.4), "plaster_sage_trim", 4.0, Color.WHITE, true, LAYER_SOLID)

	for wz: float in [13.8, 10.2, 6.2, -1.7]:
		_panel(g, "WestBayWin_%.1f" % wz, Vector3(-4.22, y + 5.60, wz), Vector3(0.68, 1.95, 2.15), "window_warm_leaded", 2.15, 1.95, Color(1.04, 0.99, 0.92), 0.20, false, LAYER_SOLID)
		_box(g, "WestBayRoof_%.1f" % wz, Vector3(-4.18, y + 6.67, wz), Vector3(0.84, 0.22, 2.40), "roof_terracotta", 1.5, Color.WHITE, false, LAYER_SOLID)
		_box(g, "WestBayCorbel_%.1f" % wz, Vector3(-4.26, y + 4.51, wz), Vector3(0.64, 0.24, 2.25), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)
		R27Props3D.add_3d_flower_box(g, _mats, "WestFlowerBox_%.1f" % wz, Vector3(-3.84, y + 4.63, wz), 1.45, 0.65, 90.0, true)
	_panel(g, "WestBridgeDoorFrame", Vector3(-4.26, y + 6.00, 4.0), Vector3(0.22, 2.35, 1.65), "door_oak_arched", 1.65, 2.35, Color.WHITE, 0.0, false, LAYER_SOLID)

	_roof(g, "WestRoof_Forge", Vector3(-7.1, y + 7.38, 12.2), 6.8, 8.2, 2.2, 0.0, "roof_terracotta", 2.0, Color.WHITE, false, false, "plaster_warm_ochre")
	_roof(g, "WestRoof_Fruit", Vector3(-7.0, y + 7.38, 4.2), 7.0, 6.8, 2.5, 0.0, "roof_slate_blue", 2.0, Color.WHITE, false, false, "plaster_timber_cream")
	_roof(g, "WestRoof_Alchemy", Vector3(-7.1, y + 7.38, -1.75), 6.8, 4.7, 2.1, 0.0, "roof_terracotta", 2.0, Color.WHITE, false, false, "plaster_sage_trim")
	_box(g, "WestChimney_Forge", Vector3(-8.8, y + 8.8, 12.2), Vector3(1.1, 3.6, 1.1), "hearth_brick_stone", 3.0, Color.WHITE, false, LAYER_SOLID)
	_box(g, "WestChimney_Alchemy", Vector3(-8.8, y + 8.5, -1.8), Vector3(0.9, 3.0, 0.9), "stone_foundation", 3.0, Color.WHITE, false, LAYER_SOLID)

	R27Props3D.add_3d_roof_dormer(g, _mats, "WestDormer_Forge", Vector3(-6.4, y + 7.68, 11.9), 90.0, 1.05, "roof_terracotta", "plaster_warm_ochre")
	R27Props3D.add_3d_roof_dormer(g, _mats, "WestDormer_Fruit", Vector3(-6.3, y + 7.75, 4.1), 90.0, 1.08, "roof_slate_blue", "plaster_timber_cream")
	R27Props3D.add_3d_roof_dormer(g, _mats, "WestDormer_Alchemy", Vector3(-6.4, y + 7.68, -1.7), 90.0, 1.00, "roof_terracotta", "plaster_sage_trim")

	# --- SHOP 1: Hawk's Open Forge (Z in [10.2, 15.8], cleanly south of 6.5m Side Archway!) ---
	_box(g, "ForgeHearthBase", Vector3(-8.8, y + 0.75, 12.2), Vector3(1.5, 1.5, 2.4), "hearth_brick_stone", 2.5, Color.WHITE, true, LAYER_SOLID)
	_box(g, "ForgeHood", Vector3(-8.7, y + 2.45, 12.2), Vector3(1.3, 1.9, 2.0), "stone_foundation", 2.5, Color(0.75, 0.72, 0.70), false, LAYER_SOLID)
	_box(g, "ForgeEmbers", Vector3(-8.12, y + 0.95, 12.2), Vector3(0.38, 0.44, 1.05), "hearth_brick_stone", 1.0, Color(1.4, 0.75, 0.35), false, LAYER_SOLID)
	_panel(g, "ForgeGlowFire", Vector3(-8.06, y + 1.15, 12.2), Vector3(0.24, 0.56, 0.95), "hearth_brick_stone", 0.95, 0.56, Color(1.15, 0.65, 0.30), 1.15, false, LAYER_SOLID)
	var forge_light := OmniLight3D.new()
	forge_light.name = "ForgeHearthLight"
	forge_light.position = Vector3(-7.4, y + 1.45, 12.2)
	forge_light.light_color = Color("#FF8E3C")
	forge_light.light_energy = 1.45
	forge_light.omni_range = 6.8
	forge_light.shadow_enabled = false
	g.add_child(forge_light)
	_lantern_lights.append({"light": forge_light, "base_energy": 1.45, "phase": 0.4})

	_box(g, "ForgeAnvilBlock", Vector3(-6.7, y + 0.32, 13.5), Vector3(0.55, 0.64, 0.55), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "ForgeAnvilTop", Vector3(-6.7, y + 0.76, 13.5), Vector3(0.44, 0.24, 0.78), "curb_stone", 1.5, Color(0.55, 0.58, 0.62), false, LAYER_SOLID)
	_box(g, "ForgeCounter", Vector3(-6.4, y + 0.46, 11.55), Vector3(0.95, 0.92, 2.2), "wood_oak_furniture", 2.5, Color.WHITE, true, LAYER_SOLID)
	R27Props3D.add_3d_lantern(g, _mats, "ForgeCounterLamp", Vector3(-6.3, y + 0.92, 10.75), 0.34, 0.44, 1.45, true)
	_box(g, "ForgeIngotA", Vector3(-6.55, y + 0.99, 11.05), Vector3(0.28, 0.12, 0.42), "curb_stone", 1.2, Color(0.56, 0.60, 0.66), false, LAYER_SOLID)
	_add_3d_loaves_and_jars(g, "ForgeCounterJars", Vector3(-6.36, y + 0.92, 11.55), 0.98, 90.0)
	_add_3d_fruit_basket(g, "ForgeCounterFruit", Vector3(-6.36, y + 0.92, 12.25), 0.96, 86.0)
	# Stocked Showcase 05 Left Foreground display outside Z in [3.5, 10.0]
	_add_3d_spice_sacks_and_cloth(g, "WestFgDisplaySacks", Vector3(-5.64, y, 10.42), 1.02, 82.0)
	_add_3d_fruit_basket(g, "WestFgDisplayCrate", Vector3(-5.64, y, 11.35), 0.95, 76.0)
	_box(g, "ForgeWeaponRack", Vector3(-8.8, y + 1.1, 14.9), Vector3(0.55, 2.2, 1.6), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
	R27Props3D.add_3d_wall_shield(g, _mats, "ForgeShieldWall", Vector3(-9.42, y + 1.45, 14.5), 0.95, 0.95, 90.0)
	R27Props3D.add_3d_shop_sign(g, _mats, "ForgeSign", Vector3(-4.65, y + 2.45, 11.8), "forge", 1.05, 0.95, 90.0, true)
	_add_slanted_awning(g, "ForgeAwning", Vector3(-4.25, y + 3.05, 12.8), 1.65, 5.0, "awning_red_cream", -1.0)
	_record_audit("shop_hawk_forge", "stall", Vector3(-6.8, y, 11.8), Vector3(3.8, 3.2, 5.6), y, g)

	_box(g, "WestFgStallCounter", Vector3(-6.2, y + 0.44, 15.0), Vector3(1.10, 0.88, 1.90), "wood_oak_furniture", 2.2, Color.WHITE, true, LAYER_SOLID)
	_add_3d_fruit_basket(g, "WestFgFruitBasket", Vector3(-6.15, y + 0.88, 15.45), 1.00, 85.0)
	_add_3d_loaves_and_jars(g, "WestFgLoavesJars", Vector3(-6.15, y + 0.88, 14.55), 1.00, 92.0)
	_record_audit("prop_west_fg_stall", "prop", Vector3(-6.2, y, 15.0), Vector3(1.10, 1.25, 1.90), y, g)

	# --- SHOP 2: Sunfruit & Flower Stall (Z = +1.8, cleanly north of 6.5m Side Archway!) ---
	_box(g, "FruitCounterMain", Vector3(-6.5, y + 0.44, 1.8), Vector3(1.15, 0.88, 2.7), "market_fruit_crates", 2.2, Color.WHITE, true, LAYER_SOLID)
	_box(g, "FruitTieredCrates", Vector3(-8.2, y + 0.65, 1.8), Vector3(1.20, 1.30, 2.6), "market_fruit_crates", 2.0, Color.WHITE, true, LAYER_SOLID)
	R28Trees.add_3d_shrub_flowers(g, _mats, "FruitFlowerL", Vector3(-5.45, y, 0.7), 0.85, Color(1.0, 0.92, 0.80))
	R27Props3D.add_3d_flower_box(g, _mats, "FruitFlowerR", Vector3(-6.45, y + 0.88, 2.65), 1.00, 0.56, 90.0, true)
	R27Props3D.add_3d_food_feast(g, _mats, "FruitCounterFeast", Vector3(-6.45, y + 0.88, 1.80), 0.96, 90.0)
	_add_3d_fruit_basket(g, "FruitBasketCounter", Vector3(-6.45, y + 0.88, 1.00), 1.00, 90.0)
	_add_3d_fruit_basket(g, "FruitBasketFront", Vector3(-5.55, y, 2.75), 0.95, 78.0)
	R27Props3D.add_3d_hanging_herbs(g, _mats, "FruitHangingHerbs", Vector3(-5.15, y + 2.35, 1.8), 1.10, 0.85, 90.0)
	_add_slanted_awning(g, "FruitAwning", Vector3(-4.25, y + 3.05, 1.8), 1.65, 3.0, "awning_red_cream", -1.0)
	_record_audit("shop_fruit_stall", "stall", Vector3(-6.8, y, 1.8), Vector3(3.6, 3.0, 3.0), y, g)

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

	# Split East Back Wall cleanly around 6.5m Open Side Archway (Z in [3.5, 10.0]) -> opens straight onto East Boulevard!
	_box(g, "EastBackWall1F_S", Vector3(9.8, y + 2.28, 13.3), Vector3(0.55, 4.56, 6.4), "plaster_warm_ochre", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "EastBackWall1F_N", Vector3(9.8, y + 2.28, -0.35), Vector3(0.55, 4.56, 7.5), "plaster_warm_ochre", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "EastBackWall2FN", Vector3(9.8, y + 6.3, -0.8), Vector3(0.55, 2.8, 6.0), "plaster_warm_ochre", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "EastBackWall2FS", Vector3(9.8, y + 6.3, 11.1), Vector3(0.55, 2.8, 10.6), "plaster_warm_ochre", 4.0, Color.WHITE, true, LAYER_SOLID)

	# Keep East Rear Town Volume cleanly behind South & North shops only (NEVER blocking Z in [3.5, 10.0]!)
	_box(g, "EastRearTownVolume_S", Vector3(11.7, y + 2.28, 13.3), Vector3(3.4, 4.56, 6.2), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "EastRearTownVolume_N", Vector3(11.7, y + 2.28, -0.35), Vector3(3.4, 4.56, 7.3), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "EastRearTownVolume2FN", Vector3(11.7, y + 6.3, -0.8), Vector3(3.4, 2.8, 6.0), "plaster_warm_ochre", 4.0, Color(0.95, 0.94, 0.92), true, LAYER_SOLID)
	_box(g, "EastRearTownVolume2FS", Vector3(11.7, y + 6.3, 11.1), Vector3(3.4, 2.8, 10.6), "plaster_warm_ochre", 4.0, Color(0.95, 0.94, 0.92), true, LAYER_SOLID)

	# East Side Archway Framing & Garland (Z in [3.5, 10.0], clear height 3.85m!)
	_box(g, "EastArchPier_S", Vector3(9.8, y + 1.95, 10.2), Vector3(3.8, 3.9, 0.45), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "EastArchPier_N", Vector3(9.8, y + 1.95, 3.3), Vector3(3.8, 3.9, 0.45), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "EastArchLintel", Vector3(9.2, y + 3.95, 6.75), Vector3(8.6, 0.42, 6.9), "timber_beam_dark", 3.5, Color.WHITE, false, LAYER_SOLID)
	_box(g, "EastArchTrimBeam", Vector3(5.05, y + 3.68, 6.75), Vector3(0.18, 0.14, 6.40), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)
	for bz_e: float in [5.45, 6.75, 8.05]:
		_add_hanging_windbell(g, "EastArchBell_%.2f" % bz_e, Vector3(5.05, y + 3.62, bz_e), bz_e * 0.4 + 0.5)
	for fz_e: float in [3.85, 9.65]:
		_box(g, "EastArchBoxHangerL_%.2f" % fz_e, Vector3(5.05, y + 3.58, fz_e - 0.36), Vector3(0.10, 0.44, 0.08), "timber_beam_dark", 1.5, Color.WHITE, false, LAYER_SOLID)
		_box(g, "EastArchBoxHangerR_%.2f" % fz_e, Vector3(5.05, y + 3.58, fz_e + 0.36), Vector3(0.10, 0.44, 0.08), "timber_beam_dark", 1.5, Color.WHITE, false, LAYER_SOLID)
		R27Props3D.add_3d_flower_box(g, _mats, "EastArchFlowerBox_%.2f" % fz_e, Vector3(5.05, y + 3.16, fz_e), 1.05, 0.48, -90.0, true)

	for div_z: float in [16.2, 10.1, 3.4, 0.0, -3.9]:
		_box(g, "EastShopDivider_%.1f" % div_z, Vector3(7.4, y + 1.85, div_z), Vector3(4.6, 3.7, 0.36), "plaster_warm_ochre", 4.0, Color.WHITE, true, LAYER_SOLID)
		_box(g, "EastDividerTrim_%.1f" % div_z, Vector3(7.4, y + 0.55, div_z), Vector3(4.64, 1.10, 0.40), "stone_foundation", 4.0, Color.WHITE, false, LAYER_SOLID)

	var post_zs := [16.0, 13.6, 10.25, 3.25, 1.4, -0.3, -3.8]
	for pzi in range(post_zs.size()):
		var pz := float(post_zs[pzi])
		_box(g, "EastPostBase_%d" % pzi, Vector3(5.05, y + 0.22, pz), Vector3(0.46, 0.44, 0.46), "stone_foundation", 2.0, Color.WHITE, true, LAYER_SOLID)
		_mats.add_cylinder_pillar(g, "EastPost_%d" % pzi, Vector3(5.05, y + 0.44, pz), 0.16, 3.30, "timber_beam_dark", 8, 2.0, Color.WHITE, true, LAYER_SOLID)

	# Upper 2F Split around Skybridge Passage at Z in [2.3, 5.7], Y = 28.8m
	_box(g, "East2F_FloorNorth", Vector3(7.2, y + 3.92, -0.8), Vector3(5.6, 0.28, 6.2), "timber_beam_dark", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "East2F_FloorSouth", Vector3(7.2, y + 3.92, 11.1), Vector3(5.6, 0.28, 10.6), "timber_beam_dark", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "East2F_BayBakery", Vector3(7.2, y + 5.70, 11.1), Vector3(5.4, 3.3, 10.6), "plaster_timber_cream", 5.2, Color.WHITE, true, LAYER_SOLID)
	for bpz: float in [6.3, 11.1, 15.9]:
		_box(g, "East2F_BakeryPilaster_%.1f" % bpz, Vector3(4.46, y + 5.70, bpz), Vector3(0.18, 3.3, 0.24), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)
	_box(g, "East2F_BayCafe", Vector3(7.2, y + 5.70, -0.8), Vector3(5.4, 3.3, 6.0), "plaster_sage_trim", 4.0, Color.WHITE, true, LAYER_SOLID)

	# Skybridge Passage Deck (Y = 28.8m) supported overhead with ZERO piers inside Z in [3.5, 10.0]!
	_box(g, "EastBridgePassageDeck", Vector3(9.10, SKYBRIDGE_Y - 0.14, 4.0), Vector3(8.6, 0.28, 3.4), "wood_deck_bridge", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "EastBridgePassageRailN", Vector3(9.35, SKYBRIDGE_Y + 0.52, 2.36), Vector3(9.1, 1.05, 0.24), "stone_foundation", 3.0, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
	_box(g, "EastBridgePassageRailS", Vector3(10.85, SKYBRIDGE_Y + 0.52, 5.64), Vector3(12.1, 1.05, 0.24), "stone_foundation", 3.0, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
	_box(g, "EastBridgePassageRoof", Vector3(7.2, SKYBRIDGE_Y + 2.85, 4.0), Vector3(5.6, 0.36, 3.8), "roof_slate_blue", 2.0, Color.WHITE, false, LAYER_SOLID)

	# Elevated Sky-Gallery turning North to EastOverlookStairs (X in [13.5, 16.5], Z in [-5.0, +5.7], Y = 28.8m)
	# Supported on columns strictly at Z = 2.4 & Z = -4.8 so Y=24m East Boulevard stays wide open!
	_box(g, "EastSkyGalleryDeck", Vector3(15.0, SKYBRIDGE_Y - 0.14, 0.35), Vector3(3.2, 0.28, 10.7), "wood_deck_bridge", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "EastSkyGalleryRailE", Vector3(16.48, SKYBRIDGE_Y + 0.52, 0.35), Vector3(0.24, 1.05, 10.7), "stone_foundation", 3.0, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
	_box(g, "EastSkyGalleryRailW", Vector3(13.52, SKYBRIDGE_Y + 0.52, -1.30), Vector3(0.24, 1.05, 7.4), "stone_foundation", 3.0, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
	for gx: float in [13.65, 16.35]:
		for gz: float in [-4.7, 2.3]:
			_mats.add_cylinder_pillar(g, "SkyGalleryPier_%.1f_%.1f" % [gx, gz], Vector3(gx, y, gz), 0.20, SKYBRIDGE_Y - y - 0.28, "stone_foundation", 8, 2.5, Color.WHITE, true, LAYER_SOLID)
	_add_xform_box(g, "SkyGalleryBraceS", Vector3(15.0, SKYBRIDGE_Y - 0.90, 3.9), Vector3(40.0, 0.0, 0.0), Vector3(0.24, 0.24, 3.6), "timber_beam_dark", 2.0)

	for wz: float in [13.8, 10.2, 7.6, -1.8]:
		_panel(g, "EastBayWin_%.1f" % wz, Vector3(4.32, y + 5.60, wz), Vector3(0.66, 1.90, 2.10), "window_warm_leaded", 2.10, 1.90, Color(1.04, 0.99, 0.92), 0.20, false, LAYER_SOLID)
		_box(g, "EastBayRoof_%.1f" % wz, Vector3(4.28, y + 6.65, wz), Vector3(0.82, 0.22, 2.35), "roof_slate_blue", 1.5, Color.WHITE, false, LAYER_SOLID)
		R27Props3D.add_3d_flower_box(g, _mats, "EastFlowerBox_%.1f" % wz, Vector3(3.92, y + 4.63, wz), 1.45, 0.65, -90.0, true)

	_roof(g, "EastRoof_Bakery", Vector3(7.2, y + 7.38, 11.1), 6.8, 11.0, 2.3, 0.0, "roof_slate_blue", 2.0, Color.WHITE, false, false, "plaster_timber_cream")
	_roof(g, "EastRoof_Cafe", Vector3(7.2, y + 7.38, -0.8), 6.8, 6.2, 2.1, 0.0, "roof_terracotta", 2.0, Color.WHITE, false, false, "plaster_sage_trim")
	_box(g, "EastChimney_Bakery", Vector3(8.8, y + 8.8, 12.2), Vector3(1.1, 3.6, 1.1), "hearth_brick_stone", 3.0, Color.WHITE, false, LAYER_SOLID)

	R27Props3D.add_3d_roof_dormer(g, _mats, "EastDormer_Bakery", Vector3(6.5, y + 7.71, 11.1), -90.0, 1.08, "roof_slate_blue", "plaster_timber_cream")
	R27Props3D.add_3d_roof_dormer(g, _mats, "EastDormer_Cafe", Vector3(6.5, y + 7.68, -0.8), -90.0, 1.02, "roof_terracotta", "plaster_sage_trim")

	# --- SHOP 4: Mia's Open Morningwind Bakery (Z in [10.2, 15.8], cleanly south of 6.5m Side Archway!) ---
	_box(g, "BakeryBrickOven", Vector3(8.8, y + 1.05, 12.0), Vector3(1.4, 2.1, 2.2), "hearth_brick_stone", 2.5, Color.WHITE, true, LAYER_SOLID)
	_panel(g, "BakeryOvenGlow", Vector3(8.05, y + 1.02, 12.0), Vector3(0.22, 0.56, 0.90), "hearth_brick_stone", 0.90, 0.56, Color(1.15, 0.72, 0.35), 1.05, false, LAYER_SOLID)
	var oven_light := OmniLight3D.new()
	oven_light.name = "BakeryOvenLight"
	oven_light.position = Vector3(7.4, y + 1.5, 12.0)
	oven_light.light_color = Color("#FFAE58")
	oven_light.light_energy = 1.05
	oven_light.omni_range = 5.6
	oven_light.shadow_enabled = false
	g.add_child(oven_light)
	_lantern_lights.append({"light": oven_light, "base_energy": 1.05, "phase": 1.2})

	_box(g, "BakeryDisplayCounter", Vector3(6.2, y + 0.45, 11.95), Vector3(1.05, 0.90, 3.1), "wood_oak_furniture", 2.4, Color.WHITE, true, LAYER_SOLID)
	_add_3d_loaves_and_jars(g, "BakeryNorthLoavesJars", Vector3(6.14, y + 0.90, 10.75), 1.06, -90.0)
	_add_3d_fruit_basket(g, "BakeryNorthBasket", Vector3(6.16, y + 0.90, 11.35), 0.94, -86.0)
	R27Props3D.add_3d_food_feast(g, _mats, "BakeryBreadPlatter", Vector3(6.1, y + 0.90, 12.10), 1.25, -90.0)
	_add_3d_loaves_and_jars(g, "BakeryLoavesJars", Vector3(6.15, y + 0.90, 13.05), 0.96, -90.0)
	_add_3d_spice_sacks_and_cloth(g, "BakeryFgSackStand", Vector3(5.68, y, 10.42), 1.00, -82.0)
	_box(g, "BakeryFlourPallet", Vector3(8.2, y + 0.08, 14.3), Vector3(0.95, 0.16, 1.35), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "BakeryFlourSackA", Vector3(8.2, y + 0.46, 14.0), Vector3(0.62, 0.60, 0.52), "plaster_timber_cream", 1.8, Color(0.94, 0.87, 0.72), true, LAYER_SOLID)
	_box(g, "BakeryFlourSackB", Vector3(8.2, y + 0.42, 14.6), Vector3(0.58, 0.52, 0.50), "plaster_warm_ochre", 1.8, Color(0.98, 0.92, 0.78), true, LAYER_SOLID)
	R27Props3D.add_3d_shop_sign(g, _mats, "BakerySign", Vector3(4.65, y + 2.45, 11.8), "bakery", 1.05, 0.95, -90.0, true)
	_add_slanted_awning(g, "BakeryAwning", Vector3(4.25, y + 3.05, 12.8), 1.65, 5.0, "awning_blue_cream", 1.0)
	_record_audit("shop_mia_bakery", "stall", Vector3(6.8, y, 11.8), Vector3(3.8, 3.2, 5.6), y, g)

	# --- SHOP 5: Windbell Craft & Tapestry Stall (Z = +1.8, cleanly north of 6.5m Side Archway!) ---
	_panel(g, "CraftTapestryWallA", Vector3(9.15, y + 1.65, 1.15), Vector3(0.20, 2.5, 1.35), "tapestry_windbell", 1.35, 2.5, Color.WHITE, 0.0, false, LAYER_SOLID)
	_panel(g, "CraftTapestryWallB", Vector3(9.15, y + 1.65, 2.65), Vector3(0.20, 2.5, 1.35), "tapestry_windbell", 1.35, 2.5, Color.WHITE, 0.0, false, LAYER_SOLID)
	_box(g, "CraftCounter", Vector3(6.4, y + 0.45, 1.8), Vector3(1.05, 0.90, 2.7), "wood_oak_furniture", 2.2, Color.WHITE, true, LAYER_SOLID)
	_add_3d_spice_sacks_and_cloth(g, "CraftClothBoltsN", Vector3(6.35, y + 0.90, 1.05), 0.94, -90.0)
	_add_3d_loaves_and_jars(g, "CraftCeramicJarsC", Vector3(6.35, y + 0.90, 1.85), 0.98, -90.0)
	_add_3d_fruit_basket(g, "CraftBasketS", Vector3(6.35, y + 0.90, 2.65), 0.92, -86.0)
	_panel(g, "CraftBannerDrapeA", Vector3(5.84, y + 0.44, 1.25), Vector3(0.10, 0.78, 1.05), "tapestry_windbell", 1.05, 0.78, Color.WHITE, 0.0, false, LAYER_SOLID)
	_panel(g, "CraftBannerDrapeB", Vector3(5.84, y + 0.44, 2.40), Vector3(0.10, 0.78, 1.05), "tapestry_windbell", 1.05, 0.78, Color.WHITE, 0.0, false, LAYER_SOLID)
	for bi in range(3):
		_add_hanging_windbell(g, "CraftBell_%d" % bi, Vector3(5.45, y + 2.85, 0.9 + float(bi) * 0.95), float(bi) * 1.1)
	_add_slanted_awning(g, "CraftAwning", Vector3(4.25, y + 3.05, 1.8), 1.65, 3.0, "awning_teal_gold", 1.0)
	_record_audit("shop_craft_stall", "stall", Vector3(6.8, y, 1.8), Vector3(3.6, 3.0, 3.0), y, g)

	# --- SHOP 6: Street Cafe, Cargo Wagon & Bounty Board Nook (Z = -2.0) ---
	for ti in range(2):
		var tz := -1.1 - float(ti) * 1.8
		_box(g, "CafeTable_%d" % ti, Vector3(6.4, y + 0.39, tz), Vector3(1.15, 0.78, 1.15), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
		_box(g, "CafeBenchA_%d" % ti, Vector3(5.55, y + 0.24, tz), Vector3(0.42, 0.48, 1.05), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
		_box(g, "CafeBenchB_%d" % ti, Vector3(7.25, y + 0.24, tz), Vector3(0.42, 0.48, 1.05), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
		R27Props3D.add_3d_beer_mugs(g, _mats, "CafeMugs_%d" % ti, Vector3(6.4, y + 0.78, tz), 1.0, -90.0)

	var wg_pos := Vector3(8.35, y, -2.2)
	_box(g, "CargoWagonBed", wg_pos + Vector3(0.0, 0.68, 0.0), Vector3(1.45, 0.36, 2.35), "wood_oak_furniture", 2.2, Color.WHITE, true, LAYER_SOLID)
	_box(g, "CargoWagonRails", wg_pos + Vector3(0.0, 1.02, 0.0), Vector3(1.42, 0.42, 2.30), "wood_planks_oak", 2.2, Color(0.95, 0.90, 0.84), false, LAYER_SOLID)
	for wx: float in [-0.76, 0.76]:
		for wz: float in [-0.78, 0.78]:
			_add_xform_box(g, "WagonWheel_%.1f_%.1f" % [wx, wz], wg_pos + Vector3(wx, 0.42, wz), Vector3.ZERO, Vector3(0.12, 0.84, 0.84), "timber_beam_dark", 1.5)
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

	_box(g, "BridgeParapetN", Vector3(0.15, SKYBRIDGE_Y + 0.52, 2.50), Vector3(9.3, 1.05, 0.24), "stone_foundation", 3.0, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
	_box(g, "BridgeParapetS", Vector3(0.15, SKYBRIDGE_Y + 0.52, 5.50), Vector3(9.3, 1.05, 0.24), "stone_foundation", 3.0, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
	_box(g, "BridgeWestCap", Vector3(-4.40, SKYBRIDGE_Y + 0.52, 4.0), Vector3(0.28, 1.05, 2.8), "stone_foundation", 3.0, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)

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
		_box(g, "StairCheek_%.0f" % sgn, Vector3(sx, MARKET_Y + 1.45, -6.5), Vector3(0.68, 2.9, 5.2), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
		_box(g, "StairCapBot_%.0f" % sgn, Vector3(sx, MARKET_Y + 0.85, -3.9), Vector3(0.86, 1.7, 0.86), "plaza_flagstone", 2.0, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
		_box(g, "StairCapTop_%.0f" % sgn, Vector3(sx, MARKET_Y + 2.15, -9.0), Vector3(0.92, 2.3, 0.92), "plaza_flagstone", 2.0, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
		R27Props3D.add_3d_flower_box(g, _mats, "StairFlowers_%.0f" % sgn, Vector3(sx, MARKET_Y + 1.70, -3.9), 0.88, 0.52, 0.0, true)
		var lamp_x := (-7.75 if sgn < 0.0 else sx)
		var lamp_z := (-9.35 if sgn < 0.0 else -9.25)
		_add_streetlamp(g, "PlazaGateLamp_%.0f" % sgn, Vector3(lamp_x, PLAZA_Y, lamp_z), 1.75, 9.5, sgn * 0.8)

	# West Retaining Wall (X in [-30.0, -6.7], Z in [-9.0, -4.0])
	_box(g, "Tier2RetainingWest", Vector3(-18.35, MARKET_Y + 1.19, -6.5), Vector3(23.3, 2.38, 5.0), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)

	# East Retaining Wall (X in [+6.7, +30.0], Z in [-9.0, -6.0]) leaving Z in [-6.0, +20.0] wide open at Y=24.0!
	_box(g, "Tier2RetainingEast", Vector3(18.35, MARKET_Y + 1.19, -7.5), Vector3(23.3, 2.38, 3.0), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)

	# East Overlook Stairs linking Fountain Plaza (15.0, 26.4, -10.5) up to Sky-Gallery (15.0, 28.8, -5.0)
	_stair(g, "EastOverlookStairs", Vector3(15.0, PLAZA_Y, -10.5), Vector3(15.0, SKYBRIDGE_Y - 0.015, -4.98), 3.2, 12, "plaza_flagstone", "stone_foundation", 4.0, true)
	for sx: float in [13.2, 16.8]:
		_box(g, "EastStairCheek_%.1f" % sx, Vector3(sx, PLAZA_Y + 1.45, -7.75), Vector3(0.45, 2.9, 5.7), "stone_foundation", 3.0, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
	_add_streetlamp(g, "EastOverlookLamp", Vector3(13.8, SKYBRIDGE_Y, -4.4), 1.65, 9.0, 2.1)


func _build_west_market_arch_steps_and_pocket() -> void:
	var g := _make_group("Tier2_WestArchStepsAndConnectors")

	# 1. Level West Archway Vestibule Deck (Y = 24.0, X in [-22.0, -14.0], flush with WestArcadeFloor!)
	_box(g, "WestArchVestibuleDeck", Vector3(-18.0, MARKET_Y - 0.50, 6.75), Vector3(8.0, 1.00, 7.5), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "WestArchVestibuleCliff", Vector3(-18.0, 17.5, 6.75), Vector3(7.6, 11.4, 7.0), "cliff_rock_strata", 6.0, Color.WHITE, true, LAYER_SOLID)

	# 2. Broad 6.5m-wide Stone Steps rising Y=24.0 -> 26.4 (X in [-30.0, -22.0], Z in [3.5, 10.0])
	_stair(g, "WestQuarterGrandStairs", Vector3(-22.0, MARKET_Y, 6.75), Vector3(-30.0, PLAZA_Y - 0.015, 6.75), 6.5, 10, "plaza_flagstone", "stone_foundation", 4.0, true)
	_box(g, "WestGrandStairUnderbody", Vector3(-26.0, 18.0, 6.75), Vector3(8.0, 12.0, 6.8), "cliff_rock_strata", 6.0, Color.WHITE, true, LAYER_SOLID)
	for sz: float in [3.32, 10.18]:
		_box(g, "WestGrandStairCheek_%.1f" % sz, Vector3(-26.0, MARKET_Y + 1.65, sz), Vector3(8.2, 3.3, 0.48), "stone_foundation", 3.5, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
	_add_streetlamp(g, "WestArchVestibuleLampN", Vector3(-21.6, MARKET_Y, 3.6), 1.55, 8.5, 0.6)
	_add_streetlamp(g, "WestArchVestibuleLampS", Vector3(-21.6, MARKET_Y, 9.9), 1.55, 8.5, 1.4)

	# 3. Raised Y=26.4 West Retaining Pocket Terrace (X in [-30.0, -13.6], Z in [-4.0, +3.1])
	#    Connects West Quarter cleanly behind WestArcade to Tier2RetainingWest!
	_box(g, "WestRetainingPocketDeck", Vector3(-21.8, PLAZA_Y - 1.20, -0.45), Vector3(16.4, 2.40, 7.1), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "WestRetainingPocketCore", Vector3(-21.8, 17.8, -0.45), Vector3(15.6, 12.0, 6.5), "cliff_rock_strata", 6.0, Color.WHITE, true, LAYER_SOLID)
	_add_balustrade_segment(g, "WestPocketBal_S", Vector3(-30.0, PLAZA_Y, 3.02), Vector3(-13.6, PLAZA_Y, 3.02), 1.05)
	_add_balustrade_segment(g, "WestPocketBal_E", Vector3(-13.6, PLAZA_Y, -4.0), Vector3(-13.6, PLAZA_Y, 3.02), 1.05)
	_add_bench(g, "WestPocketBench", Vector3(-20.5, PLAZA_Y, 1.8), 180.0, 1.85)
	_add_pine_tree(g, "WestPocketPine", Vector3(-25.5, PLAZA_Y, -1.2), 0.92, 22.0, true)

	# 4. East Level Boulevard Connector (Y=24.0, X in [14.0, 30.0], cleanly split around EastSkywalkArrivalDeck!)
	_box(g, "EastArtisanConnectorDeck_N", Vector3(22.0, MARKET_Y - 0.50, 4.75), Vector3(16.0, 1.00, 21.5), "cobble_street", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "EastArtisanConnectorDeck_SE", Vector3(25.0, MARKET_Y - 0.50, 17.75), Vector3(10.0, 1.00, 4.5), "cobble_street", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "EastArtisanConnectorDeck_Strip", Vector3(17.0, MARKET_Y - 0.50, 19.9), Vector3(6.0, 1.00, 0.20), "cobble_street", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "EastArtisanConnectorRunner", Vector3(22.0, MARKET_Y + 0.014, 6.75), Vector3(16.0, 0.028, 6.2), "plaza_flagstone", 4.0, Color(0.92, 0.88, 0.82), false, LAYER_WALKABLE)
	_box(g, "EastArtisanConnectorCliff", Vector3(21.75, 17.5, 6.7), Vector3(15.8, 11.4, 24.4), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)
	_add_streetlamp(g, "EastConnLampN", Vector3(22.0, MARKET_Y, 3.0), 1.60, 9.0, 0.7)
	_add_streetlamp(g, "EastConnLampS", Vector3(22.0, MARKET_Y, 10.5), 1.60, 9.0, 1.8)
	_add_bench(g, "EastConnBench", Vector3(23.5, MARKET_Y, -3.5), 0.0, 1.85)


# ---------------------------------------------------------------------------
# 2. Windbell Fountain Plaza (Y = 26.4m, X in [-32, +32], Z in [-42, -9])
#    Unobstructed 9m+ West & East Avenues + Spacious 16m+ Guild Courtyard!
# ---------------------------------------------------------------------------
func _build_fountain_plaza() -> void:
	var g := _make_group("Tier2_FountainPlaza")
	var py := PLAZA_Y

	_box(g, "Tier2PlazaDeck_W", Vector3(-15.7, py - 1.20, -25.5), Vector3(28.6, 2.40, 33.0), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "Tier2PlazaDeck_E", Vector3(15.7, py - 1.20, -25.5), Vector3(28.6, 2.40, 33.0), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "Tier2PlazaDeck_S", Vector3(0.0, py - 1.20, -11.3), Vector3(2.8, 2.40, 4.6), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "Tier2PlazaDeck_N", Vector3(0.0, py - 1.20, -29.2), Vector3(2.8, 2.40, 25.6), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)

	_box(g, "PlazaCliffMassif", Vector3(0.0, 17.9, -25.5), Vector3(59.6, 12.2, 31.4), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)

	# Ornamental Cobble Border Rings + Wide West/East Avenue Runners (0.0m edge-to-edge overlap)
	_box(g, "FountainSquareRingN", Vector3(0.0, py + 0.014, -18.5), Vector3(15.05, 0.028, 0.85), "cobble_street", 4.0, Color(0.92, 0.90, 0.86), false, LAYER_WALKABLE)
	_box(g, "FountainSquareRingS", Vector3(0.0, py + 0.014, -10.6), Vector3(15.05, 0.028, 0.85), "cobble_street", 4.0, Color(0.92, 0.90, 0.86), false, LAYER_WALKABLE)
	_box(g, "FountainSquareRingW", Vector3(-7.1, py + 0.014, -14.55), Vector3(0.85, 0.028, 7.05), "cobble_street", 4.0, Color(0.92, 0.90, 0.86), false, LAYER_WALKABLE)
	_box(g, "FountainSquareRingE", Vector3(7.1, py + 0.014, -14.55), Vector3(0.85, 0.028, 7.05), "cobble_street", 4.0, Color(0.92, 0.90, 0.86), false, LAYER_WALKABLE)
	_box(g, "PlazaWestAvenueRunner", Vector3(-18.7625, py + 0.014, -15.5), Vector3(22.475, 0.028, 6.2), "cobble_street", 4.0, Color(0.94, 0.91, 0.86), false, LAYER_WALKABLE)
	_box(g, "PlazaEastParkAvenueRunner", Vector3(18.7625, py + 0.014, -14.5), Vector3(22.475, 0.028, 5.4), "cobble_street", 4.0, Color(0.94, 0.91, 0.86), false, LAYER_WALKABLE)

	# 4 Angled Plaza Benches around Fountain (shifted off 06 bottom-center foreground edge)
	var bench_specs := [
		[Vector3(-5.2, py, -10.6), -35.0],
		[Vector3(5.2, py, -10.6), 35.0],
		[Vector3(-4.6, py, -17.8), -135.0],
		[Vector3(4.6, py, -17.8), 135.0],
	]
	for bi in range(bench_specs.size()):
		var bp := bench_specs[bi][0] as Vector3
		var byaw := float(bench_specs[bi][1])
		_add_bench(g, "PlazaBench_%d" % bi, bp, byaw, 1.85)

	# Lush Blooming Flowerbeds (strictly outside West/East 9m Avenues Z in [-20, -11]!)
	var flower_spots: Array[Vector3] = [
		Vector3(-10.2, py, -10.2), Vector3(8.2, py, -9.8),
		Vector3(-13.8, py, -22.2), Vector3(9.6, py, -20.8),
		Vector3(-14.2, py, -29.5), Vector3(12.2, py, -27.5),
	]
	for fi in range(flower_spots.size()):
		var fp := flower_spots[fi]
		_box(g, "PlazaPlanter_%d" % fi, fp + Vector3(0.0, 0.24, 0.0), Vector3(1.55, 0.48, 0.95), "stone_foundation", 2.0, Color.WHITE, true, LAYER_SOLID)
		R28Trees.add_3d_shrub_flowers(g, _mats, "PlazaFlowers_%d" % fi, fp + Vector3(0.0, 0.46, 0.0), 0.85, Color(1.0, 0.93, 0.82))
		_record_audit("plaza_planter_%d" % fi, "prop", fp, Vector3(1.55, 1.30, 0.95), py, g)

	# 4 Organic Oaks framing Plaza & North Retaining (PlazaOak_SE >= 4.1m clear of lamps & stairs!)
	_add_oak_tree(g, "PlazaOak_SW", Vector3(-16.2, py, -9.8), 1.05, 15.0)
	_add_oak_tree(g, "PlazaOak_WMid", Vector3(-16.6, py, -25.5), 1.12, 48.0)
	_add_oak_tree(g, "PlazaOak_WNorth", Vector3(-16.2, py, -37.5), 1.02, -22.0)
	_add_oak_tree(g, "PlazaOak_SE", Vector3(10.5, py, -9.6), 0.94, 72.0)

	# Alpine Pines framing North/South Plaza Borders (strictly outside West Ave Z in [-21.5, -9.5] & >= 4.5m from lamps!)
	var pine_specs := [
		["PlazaPine_NWTavern",  Vector3(-22.5, py, -39.5), 1.18, -12.0, false],
		["PlazaPine_NWNook",    Vector3(-13.8, py, -39.8), 0.95,  40.0, true],
		["PlazaPine_SWRetain",  Vector3(-28.4, py, -23.6), 1.06, -38.0, false],
		["PlazaPine_SWFlank",   Vector3(-21.2, py, -9.2),  0.96,  26.0, true],
	]
	for ps in pine_specs:
		var pa := ps as Array
		_add_pine_tree(g, str(pa[0]), pa[1] as Vector3, float(pa[2]), float(pa[3]), bool(pa[4]))

	# Plaza Streetlamps
	_add_streetlamp(g, "PlazaLamp_NW", Vector3(-12.2, py, -20.8), 1.75, 9.5, 0.3)
	_add_streetlamp(g, "PlazaLamp_NE", Vector3(12.2, py, -20.8), 1.75, 9.5, 1.7)
	_add_streetlamp(g, "PlazaLamp_GuildDoor", Vector3(13.2, py, -22.0), 1.75, 9.5, 2.5)
	_add_streetlamp(g, "PlazaLamp_GuildS", Vector3(13.2, py, -26.2), 1.75, 9.5, 3.1)
	_add_streetlamp(g, "PlazaWestAveLampN", Vector3(-25.0, py, -20.5), 1.65, 9.5, 0.9)
	_add_streetlamp(g, "PlazaWestAveLampS", Vector3(-25.8, py, -11.0), 1.65, 9.5, 2.2)


func _build_windbell_fountain(c: Vector3) -> void:
	var g := _make_group("WindbellOctagonalFountain")

	_add_mitered_arc_ring(g, "BasinWallRing", c, 2.26, 0.68, 0.36, "stone_foundation", 2.5, Color.WHITE, 0.0, TAU, 8, true, LAYER_SOLID, 0.0)
	_add_mitered_arc_ring(g, "BasinCopingRing", c, 2.26, 0.14, 0.44, "plaza_flagstone", 2.5, Color(0.92, 0.89, 0.84), 0.0, TAU, 8, true, LAYER_SOLID, 0.68)

	_mats.add_cylinder_pillar(g, "BasinDeepFloor", c + Vector3(0.0, -0.78, 0.0), 2.18, 0.22, "water_stone_moss", 8, 2.0, Color(0.32, 0.40, 0.44), true, LAYER_SOLID)
	_box(g, "BasinPitWallW", c + Vector3(-1.46, -0.28, 0.0), Vector3(0.16, 0.56, 2.76), "water_stone_moss", 2.0, Color(0.38, 0.44, 0.48), false, LAYER_SOLID)
	_box(g, "BasinPitWallE", c + Vector3(1.46, -0.28, 0.0), Vector3(0.16, 0.56, 2.76), "water_stone_moss", 2.0, Color(0.38, 0.44, 0.48), false, LAYER_SOLID)
	_box(g, "BasinPitWallS", c + Vector3(0.0, -0.28, 1.46), Vector3(3.08, 0.56, 0.16), "water_stone_moss", 2.0, Color(0.38, 0.44, 0.48), false, LAYER_SOLID)
	_box(g, "BasinPitWallN", c + Vector3(0.0, -0.28, -1.46), Vector3(3.08, 0.56, 0.16), "water_stone_moss", 2.0, Color(0.38, 0.44, 0.48), false, LAYER_SOLID)

	_mats.add_cylinder_pillar(g, "BasinCenterPlinth", c + Vector3(0.0, -0.56, 0.0), 0.72, 0.56, "stone_foundation", 8, 2.0, Color(0.92, 0.94, 0.96), true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "SpirePedestal", c, 0.62, 1.51, "stone_foundation", 8, 2.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "MidBowl", c + Vector3(0.0, 1.48, 0.0), 1.08, 0.24, "plaza_flagstone", 8, 2.0, Color(0.92, 0.90, 0.86), false, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "UpperShaft", c + Vector3(0.0, 1.72, 0.0), 0.36, 0.85, "stone_foundation", 8, 2.0, Color.WHITE, false, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "TopBowl", c + Vector3(0.0, 2.54, 0.0), 0.56, 0.18, "plaza_flagstone", 8, 1.5, Color(0.92, 0.90, 0.86), false, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "Finial", c + Vector3(0.0, 2.72, 0.0), 0.16, 0.44, "wood_oak_furniture", 8, 0.6, Color(1.32, 1.06, 0.52), false, LAYER_SOLID)

	_add_water_disc(g, "FountainMainPool", c + Vector3(0.0, 0.54, 0.0), 2.10, 8, true, Vector2(0.0, 1.0), 20.0, 0.12, 0.94)
	_add_water_disc(g, "FountainMidPool", c + Vector3(0.0, 1.74, 0.0), 0.88, 16, true, Vector2(0.0, 1.0), 24.0, 0.12, 0.94)
	_add_water_disc(g, "FountainTopPool", c + Vector3(0.0, 2.74, 0.0), 0.40, 16, true, Vector2(0.0, 1.0), 24.0, 0.14, 0.94)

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

	_mats.add_world_collider_box(parent, b_name + "_GuardCol", mid + Vector3(0.0, 1.15, 0.0), Vector3(length + 0.3, 2.3, 0.45), yaw, LAYER_SOLID | LAYER_GUARDRAIL)


func _add_stair_side_railing(parent: Node3D, rname: String, p_low: Vector3, p_high: Vector3, lateral_offset: Vector3) -> void:
	var a := p_low + lateral_offset
	var b := p_high + lateral_offset
	var delta := b - a
	var length := delta.length()
	var mid := (a + b) * 0.5
	var horiz := Vector2(delta.x, delta.z).length()
	var yaw := rad_to_deg(atan2(-delta.x, -delta.z))
	var pitch := rad_to_deg(atan2(delta.y, maxf(0.1, horiz)))

	_add_xform_box(parent, rname + "_Rail", mid + Vector3(0.0, 0.88, 0.0), Vector3(pitch, yaw, 0.0), Vector3(0.32, 0.22, length + 0.4), "plaza_flagstone", 3.0)
	_add_xform_box(parent, rname + "_Wall", mid + Vector3(0.0, 0.22, 0.0), Vector3(pitch, yaw, 0.0), Vector3(0.28, 0.90, length + 0.2), "stone_foundation", 3.0)
	_mats.add_world_collider_box(parent, rname + "_Col", mid + Vector3(0.0, 0.70, 0.0), Vector3(0.36, 1.85, length + 0.3), yaw, LAYER_SOLID | LAYER_GUARDRAIL)


# ---------------------------------------------------------------------------
# 3. 2nd Seamless Enterable Building: Windbell Guild Hall (14m x 11m)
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
	var wall_h := ey - fy

	_box(pers, "GuildFloorOak", Vector3(c.x, fy - 0.12, c.z), Vector3(hw * 2.0, 0.24, hd * 2.0), "wood_planks_oak", 3.5, Color.WHITE, true, LAYER_WALKABLE)
	_box(pers, "GuildWestPorchPad", Vector3(c.x - hw - 0.85, fy - 0.12, c.z), Vector3(1.7, 0.24, 5.2), "plaza_flagstone", 3.0, Color.WHITE, true, LAYER_WALKABLE)
	_stair(pers, "GuildPorchStep", Vector3(c.x - hw - 2.35, PLAZA_Y, c.z), Vector3(c.x - hw - 1.70, fy, c.z), 5.2, 2, "plaza_flagstone", "stone_foundation", 3.0, true)

	var n_z := c.z - hd + wt * 0.5
	for seg in [[c.x - hw, c.x - 3.4], [c.x - 1.0, c.x + 2.6], [c.x + 5.0, c.x + hw]]:
		var sx0 := float(seg[0])
		var sx1 := float(seg[1])
		_box(pers, "GuildN_Pier_%.1f" % sx0, Vector3((sx0 + sx1) * 0.5, fy + wall_h * 0.5, n_z), Vector3(sx1 - sx0, wall_h, wt), "plaster_timber_cream", 5.2, Color.WHITE, true, LAYER_SOLID)
	for wx: float in [c.x - 2.2, c.x + 3.8]:
		_box(pers, "GuildN_Apron_%.1f" % wx, Vector3(wx, fy + 0.34, n_z), Vector3(2.4, 0.68, wt), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
		_box(pers, "GuildN_Lintel_%.1f" % wx, Vector3(wx, ey - 0.38, n_z), Vector3(2.4, 0.76, wt), "plaster_timber_cream", 5.2, Color.WHITE, true, LAYER_SOLID)
		_panel(pers, "GuildN_Win_%.1f" % wx, Vector3(wx, fy + 2.14, n_z), Vector3(2.35, 2.8, 0.14), "window_warm_leaded", 2.35, 2.8, Color(1.14, 1.04, 0.84), 0.40, true, LAYER_SOLID)
		var gwin_light := OmniLight3D.new()
		gwin_light.name = "GuildN_SunBounce_%.1f" % wx
		gwin_light.position = Vector3(wx, fy + 2.35, n_z + 1.35)
		gwin_light.light_color = Color("#FFE2A8")
		gwin_light.light_energy = 0.90
		gwin_light.omni_range = 6.5
		gwin_light.shadow_enabled = false
		pers.add_child(gwin_light)
		_lantern_lights.append({"light": gwin_light, "base_energy": 0.90, "phase": wx * 0.1})

	var e_x := c.x + hw - wt * 0.5
	var s_z := c.z + hd - wt * 0.5
	_box(pers, "GuildE_WallPlinth", Vector3(e_x, fy + 0.42, c.z), Vector3(wt, 0.84, hd * 2.0), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(pers, "GuildE_WallUpper", Vector3(e_x, fy + 0.84 + (wall_h - 0.84) * 0.5, c.z), Vector3(wt, wall_h - 0.84, hd * 2.0), "plaster_timber_cream", 5.2, Color.WHITE, true, LAYER_SOLID)

	_box(pers, "GuildSE_CornerPilaster", Vector3(e_x, fy + wall_h * 0.5, s_z), Vector3(0.46, wall_h, 0.46), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)
	_box(pers, "GuildSE_ReturnPlinth", Vector3(c.x + hw - 0.85, fy + 0.42, s_z), Vector3(1.50, 0.84, wt), "stone_foundation", 3.0, Color.WHITE, false, LAYER_SOLID)
	_box(pers, "GuildSE_ReturnUpper", Vector3(c.x + hw - 0.85, fy + 0.84 + (wall_h - 0.84) * 0.5, s_z), Vector3(1.50, wall_h - 0.84, wt), "plaster_timber_cream", 4.0, Color.WHITE, false, LAYER_SOLID)
	_box(pers, "GuildSE_ReturnTopBeam", Vector3(c.x + hw - 0.85, ey - 0.08, s_z), Vector3(1.60, 0.24, wt + 0.08), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)
	for pz_pil: float in [c.z - hd + 0.22, c.z - 1.65, c.z + 1.65, c.z + hd - 0.22]:
		_box(pers, "GuildE_TimberPilaster_%.1f" % pz_pil, Vector3(e_x - wt * 0.5 - 0.06, fy + wall_h * 0.5, pz_pil), Vector3(0.24, wall_h, 0.26), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)

	var w_x := c.x - hw + wt * 0.5
	_mats.add_world_collider_box(pers, "GuildSouthWall_Col", Vector3(c.x, fy + wall_h * 0.5, s_z), Vector3(hw * 2.0, wall_h, wt), 0.0, LAYER_SOLID)
	_mats.add_world_collider_box(pers, "GuildWestWallN_Col", Vector3(w_x, fy + wall_h * 0.5, c.z - 3.45), Vector3(wt, wall_h, 4.1), 0.0, LAYER_SOLID)
	_mats.add_world_collider_box(pers, "GuildWestWallS_Col", Vector3(w_x, fy + wall_h * 0.5, c.z + 3.45), Vector3(wt, wall_h, 4.1), 0.0, LAYER_SOLID)
	_mats.add_world_collider_box(_guild_cam_blocker, "GuildCam_S", Vector3(c.x, fy + 2.6, s_z), Vector3(hw * 2.0, 5.2, 0.45), 0.0, LAYER_CAMERA_WALL)
	_mats.add_world_collider_box(_guild_cam_blocker, "GuildCam_W", Vector3(w_x, fy + 2.6, c.z), Vector3(0.45, 5.2, hd * 2.0), 0.0, LAYER_CAMERA_WALL)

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

	for x_seg in [[c.x - hw, c.x - 5.2], [c.x - 2.8, c.x - 1.2], [c.x + 1.2, c.x + 2.8], [c.x + 5.2, c.x + hw - 1.60]]:
		var x0 := float(x_seg[0])
		var x1 := float(x_seg[1])
		_box(_guild_south_cutaway, "GuildS_Pier_%.1f" % x0, Vector3((x0 + x1) * 0.5, fy + wall_h * 0.5, s_z), Vector3(x1 - x0, wall_h, wt), "plaster_timber_cream", 4.0, Color.WHITE, false, LAYER_SOLID, false)
	for wx: float in [c.x - 4.0, c.x, c.x + 4.0]:
		_box(_guild_south_cutaway, "GuildS_Apron_%.1f" % wx, Vector3(wx, fy + 0.34, s_z), Vector3(2.4, 0.68, wt), "stone_foundation", 4.0, Color.WHITE, false, LAYER_SOLID, false)
		_box(_guild_south_cutaway, "GuildS_Lintel_%.1f" % wx, Vector3(wx, ey - 0.38, s_z), Vector3(2.4, 0.76, wt), "plaster_timber_cream", 4.0, Color.WHITE, false, LAYER_SOLID, false)
		_panel(_guild_south_cutaway, "GuildS_Win_%.1f" % wx, Vector3(wx, fy + 2.14, s_z), Vector3(2.35, 2.8, 0.14), "window_warm_leaded", 2.35, 2.8, Color(1.06, 1.0, 0.92), 0.25, false, LAYER_SOLID, false)

	_build_guild_west_auto_door(Vector3(w_x, fy, c.z), 2.80, 2.90)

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

	_box(pers, "GuildCenterRug", Vector3(c.x, fy + 0.014, c.z), Vector3(7.6, 0.028, 5.6), "rug_teal_cream", 2.8, Color.WHITE, false, LAYER_WALKABLE)
	_box(pers, "GuildEntryRunner", Vector3(c.x - 5.3, fy + 0.014, c.z), Vector3(3.0, 0.028, 2.2), "rug_crimson_gold", 2.5, Color.WHITE, false, LAYER_WALKABLE)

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
	_box(pers, "GuildShelfN", Vector3(c.x + 0.8, fy + 1.35, n_z + 0.50), Vector3(3.15, 2.70, 0.56), "wood_oak_furniture", 2.5, Color.WHITE, true, LAYER_SOLID)
	_panel(pers, "GuildShelfBackN", Vector3(c.x + 0.8, fy + 1.35, n_z + 0.79), Vector3(2.96, 2.55, 0.04), "wood_planks_oak", 2.96, 2.55, Color(0.45, 0.36, 0.28), 0.0, false, LAYER_SOLID)
	R27Props3D.add_3d_bookshelf_books(pers, _mats, "GuildShelfBooksN", Vector3(c.x + 0.8, fy + 1.35, n_z + 0.81), 2.86, 2.48, 0.0)
	# Rich multi-hue grouped 3D folio & book stacks on Map Table, Shelf ledges & Clerk Desk
	_add_grouped_book_cluster(pers, "GuildTableBooksW", Vector3(tbl_x - 0.72, fy + 0.85, c.z + 0.42), 18.0)
	_add_grouped_book_cluster(pers, "GuildShelfNFolios", Vector3(c.x + 0.8, fy + 2.70, n_z + 0.52), 0.0)
	_add_grouped_book_cluster(pers, "GuildShelfEFolios", Vector3(e_x - 0.54, fy + 2.90, c.z - 3.4), -90.0)

	_box(pers, "GuildHearthBase", Vector3(e_x - 0.65, fy + 1.15, c.z), Vector3(0.88, 2.30, 2.20), "hearth_brick_stone", 3.0, Color.WHITE, true, LAYER_SOLID)
	_box(pers, "GuildHearthMantel", Vector3(e_x - 0.72, fy + 2.28, c.z), Vector3(1.10, 0.22, 2.45), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)
	var flue_bot := fy + 2.38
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
	_add_grouped_book_cluster(pers, "GuildClerkBooks", dk_pos + Vector3(-0.62, 0.83, -0.18), -15.0)
	var inkwell_m := R27Props3D._get_lathe_mesh(_mats, [Vector2(0.055, 0.0), Vector2(0.062, 0.04), Vector2(0.035, 0.075)], 8, "wood_oak_furniture", 0.4, Color(1.24, 1.00, 0.48))
	R27Props3D._spawn_mesh(pers, _mats, "GuildClerkInkwell", inkwell_m, dk_pos + Vector3(0.22, 0.83, -0.22), Vector3.ZERO, false, true)
	_box(pers, "GuildBountyFrame", Vector3(c.x - 5.1, fy + 1.45, n_z + 0.36), Vector3(1.55, 1.22, 0.12), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)
	_panel(pers, "GuildBountyParch", Vector3(c.x - 5.1, fy + 1.45, n_z + 0.44), Vector3(1.38, 1.06, 0.04), "bounty_board_parchment", 1.38, 1.06, Color.WHITE, 0.10, false, LAYER_SOLID)

	var rod_top := py - 0.10
	for lx: float in [c.x - 2.6, c.x + 2.6]:
		R27Props3D.add_3d_wrought_chandelier(
			pers, _mats, "GuildWroughtChandelier_%.1f" % lx,
			Vector3(lx, rod_top, c.z), 1.95, 0.95, true, 2.25, 13.0, false
		)

	R27Props3D.add_3d_potted_plant(pers, _mats, "GuildPlantNW", Vector3(c.x - 5.9, fy, c.z - 3.3), 1.0, 15.0)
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
		_emit_quad_st(st_r, Vector3(c.x + hw, y_eave + 0.14, c.z - hd), Vector3(c.x + hw, y_peak + 0.14, c.z - 0.02), Vector3(c.x - hw, y_peak + 0.14, c.z - 0.02), Vector3(c.x - hw, y_eave + 0.14, c.z - hd), n_ext, Vector2(0, vs), Vector2(0, 0), Vector2(uw, 0), Vector2(uw, vs))
	else:
		_emit_quad_st(st_r, Vector3(c.x - hw, y_eave + 0.14, c.z + hd), Vector3(c.x - hw, y_peak + 0.14, c.z + 0.02), Vector3(c.x + hw, y_peak + 0.14, c.z + 0.02), Vector3(c.x + hw, y_eave + 0.14, c.z + hd), n_ext, Vector2(0, vs), Vector2(0, 0), Vector2(uw, 0), Vector2(uw, vs))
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
		_emit_quad_st(st_c, Vector3(c.x + in_hw, y_eave - 0.04, c.z - in_hd), Vector3(c.x - in_hw, y_eave - 0.04, c.z - in_hd), Vector3(c.x - in_hw, y_peak - 0.02, c.z - 0.02), Vector3(c.x + in_hw, y_peak - 0.02, c.z - 0.02), n_in, Vector2(0, vs), Vector2(uw, vs), Vector2(uw, 0), Vector2(0, 0))
	else:
		_emit_quad_st(st_c, Vector3(c.x - in_hw, y_eave - 0.04, c.z + in_hd), Vector3(c.x + in_hw, y_eave - 0.04, c.z + in_hd), Vector3(c.x + in_hw, y_peak - 0.02, c.z + 0.02), Vector3(c.x - in_hw, y_peak - 0.02, c.z + 0.02), n_in, Vector2(0, vs), Vector2(uw, vs), Vector2(uw, 0), Vector2(0, 0))
	st_c.generate_tangents()
	var m_c := st_c.commit()
	if m_c != null and m_c.get_surface_count() > 0:
		m_c.surface_set_material(0, _mats.get_world_mat("wood_planks_oak", Vector2.ONE, Color(0.95, 0.88, 0.78), false, true))
	var mi_c := MeshInstance3D.new()
	mi_c.name = rname + "_OakCeiling"
	mi_c.mesh = m_c
	parent.add_child(mi_c)


# ---------------------------------------------------------------------------
# 4. NEW West Windbell Residential & Clocktower Quarter (Y = +26.4m)
#    X in [-86, -30], Z in [-44, +16]
# ---------------------------------------------------------------------------
func _build_west_clocktower_quarter() -> void:
	var g := _make_group("Tier2_WestClocktowerQuarter")
	var py := PLAZA_Y

	# Walkable terrace split cleanly around West Cliffside Grand Stair notch (X in [-43.0, -37.0], Z in [9.2, 16.0])
	_box(g, "WestQuarterDeck_W", Vector3(-64.5, py - 1.20, -14.0), Vector3(43.0, 2.40, 60.0), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "WestQuarterDeck_N", Vector3(-40.0, py - 1.20, -17.4), Vector3(6.0, 2.40, 53.2), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "WestQuarterDeck_E", Vector3(-33.5, py - 1.20, -14.0), Vector3(7.0, 2.40, 60.0), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)

	# Solid cliff massif under West Quarter down to +11.8m (strictly Y_top <= 23.1m, north of Z=15.0 near stair!)
	_box(g, "WestQuarterCliffCore_W", Vector3(-64.5, 17.45, -14.5), Vector3(40.0, 11.3, 57.0), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "WestQuarterCliffCore_E", Vector3(-37.0, 17.45, -17.5), Vector3(13.0, 11.3, 51.0), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)

	# Sunlit Cobble Lanes & Clocktower Square Inlays (zero horizontal overlap)
	_box(g, "WestSquareCobble", Vector3(-56.0, py + 0.014, -16.0), Vector3(24.0, 0.028, 20.0), "cobble_street", 4.0, Color(0.95, 0.92, 0.86), false, LAYER_WALKABLE)
	_box(g, "WestMainAveCobble_W", Vector3(-77.0, py + 0.014, -16.0), Vector3(18.0, 0.028, 5.8), "cobble_street", 4.0, Color(0.94, 0.90, 0.84), false, LAYER_WALKABLE)
	_box(g, "WestMainAveCobble_E", Vector3(-37.0, py + 0.014, -16.0), Vector3(14.0, 0.028, 5.8), "cobble_street", 4.0, Color(0.94, 0.90, 0.84), false, LAYER_WALKABLE)
	_box(g, "WestMarketLaneCobble", Vector3(-36.5, py + 0.014, 6.75), Vector3(13.0, 0.028, 5.4), "cobble_street", 4.0, Color(0.94, 0.90, 0.84), false, LAYER_WALKABLE)
	_box(g, "WestSanctuaryLaneCobble", Vector3(-41.0, py + 0.014, -34.75), Vector3(5.8, 0.028, 17.5), "cobble_street", 4.0, Color(0.94, 0.90, 0.84), false, LAYER_WALKABLE)
	_box(g, "WestOverlookPromenadeStrip_N", Vector3(-80.0, py + 0.014, -29.95), Vector3(8.0, 0.028, 22.1), "plaza_flagstone", 4.0, Color(0.96, 0.94, 0.90), false, LAYER_WALKABLE)
	_box(g, "WestOverlookPromenadeStrip_S", Vector3(-80.0, py + 0.014, -0.05), Vector3(8.0, 0.028, 26.1), "plaza_flagstone", 4.0, Color(0.96, 0.94, 0.90), false, LAYER_WALKABLE)

	# Central Square Octagonal Stone Well & Shade Garden (-56.0, 26.4, -16.0)
	var wc := Vector3(-56.0, py, -16.0)
	_mats.add_cylinder_pillar(g, "WestWellPlinth", wc, 2.25, 0.24, "plaza_flagstone", 8, 2.5, Color.WHITE, true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "WestWellRim", wc + Vector3(0.0, 0.24, 0.0), 1.35, 0.78, "stone_foundation", 8, 2.0, Color.WHITE, true, LAYER_SOLID)
	_add_water_disc(g, "WestWellWater", wc + Vector3(0.0, 0.76, 0.0), 1.05, 8, true, Vector2(0.0, 1.0), 22.0, 0.12, 0.94)
	_box(g, "WestWellPostL", wc + Vector3(-1.12, 1.55, 0.0), Vector3(0.20, 2.4, 0.20), "timber_beam_dark", 2.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "WestWellPostR", wc + Vector3(1.12, 1.55, 0.0), Vector3(0.20, 2.4, 0.20), "timber_beam_dark", 2.0, Color.WHITE, true, LAYER_SOLID)
	_roof(g, "WestWellRoof", wc + Vector3(0.0, 2.72, 0.0), 2.9, 2.0, 1.15, 0.0, "roof_terracotta", 1.8, Color.WHITE, true, false, "plaster_timber_cream")
	_add_hanging_windbell(g, "WestWellBell", wc + Vector3(0.0, 2.65, 0.0), 0.8)
	_record_audit("prop_west_square_well", "prop", wc, Vector3(4.5, 3.8, 4.5), py, g)

	# 2 Organic Shade Oaks, 4 Diagonal Benches, 4 Planters & 6 Streetlamps (0 trees in West Ave Z in [-21.5,-9.5]!)
	_add_oak_tree(g, "WestSquareOak_NW", Vector3(-63.2, py, -22.2), 1.05, 18.0)
	_add_oak_tree(g, "WestSquareOak_SE", Vector3(-48.5, py, -7.2), 1.02, -35.0)
	for b_spec in [
		[Vector3(-59.5, py, -19.2), 45.0],
		[Vector3(-52.5, py, -19.2), -45.0],
		[Vector3(-59.5, py, -12.8), 135.0],
		[Vector3(-52.5, py, -12.8), -135.0],
	]:
		var ba := b_spec as Array
		_add_bench(g, "WestSquareBench_%.0f_%.0f" % [(ba[0] as Vector3).x, (ba[0] as Vector3).z], ba[0] as Vector3, float(ba[1]), 1.75)

	for fi in range(4):
		var fp := [
			Vector3(-62.5, py, -12.2), Vector3(-49.5, py, -19.8),
			Vector3(-62.5, py, -26.5), Vector3(-47.5, py, -8.5),
		][fi] as Vector3
		_box(g, "WestSqPlanter_%d" % fi, fp + Vector3(0.0, 0.24, 0.0), Vector3(1.55, 0.48, 0.95), "stone_foundation", 2.0, Color.WHITE, true, LAYER_SOLID)
		R28Trees.add_3d_shrub_flowers(g, _mats, "WestSqFlowers_%d" % fi, fp + Vector3(0.0, 0.46, 0.0), 0.85, Color(1.0, 0.92, 0.82))
		_record_audit("west_sq_planter_%d" % fi, "prop", fp, Vector3(1.55, 1.30, 0.95), py, g)

	for li in range(6):
		var lp := [
			Vector3(-63.5, py, -14.2), Vector3(-48.5, py, -14.2),
			Vector3(-59.5, py, -24.5), Vector3(-52.5, py, -7.5),
			Vector3(-61.0, py, -31.0), Vector3(-44.5, py, -37.2),
		][li] as Vector3
		_add_streetlamp(g, "WestSquareLamp_%d" % li, lp, 1.60, 9.2, float(li) * 0.8)

	# 6 Generously Spaced 2-Story European Timber Townhouses (6-7m sunlit cobble lanes between every house!)
	var houses := [
		["WestHouse_NW",  Vector3(-52.0, py, -36.5), Vector3(7.6, 5.8, 6.4), "plaster_warm_ochre",   "roof_terracotta",   0.0, true,  true],
		["WestHouse_NE",  Vector3(-34.8, py, -27.2), Vector3(7.2, 5.6, 6.4), "plaster_timber_cream", "roof_slate_blue", -90.0, true,  true],
		["WestHouse_WN",  Vector3(-71.2, py, -20.5), Vector3(7.2, 5.8, 6.4), "plaster_sage_trim",    "roof_terracotta",  90.0, true,  true],
		["WestHouse_WS",  Vector3(-71.2, py,  -6.5), Vector3(7.2, 5.6, 6.4), "plaster_warm_ochre",   "roof_slate_blue",  90.0, true,  false],
		["WestHouse_SW",  Vector3(-66.5, py,   7.2), Vector3(7.8, 5.8, 6.4), "plaster_timber_cream", "roof_slate_blue", 180.0, true,  true],
		["WestHouse_SM",  Vector3(-52.4, py,   7.2), Vector3(7.6, 5.6, 6.4), "plaster_sage_trim",    "roof_terracotta", 180.0, true,  false],
	]
	for hs in houses:
		var ha := hs as Array
		_add_euro_townhouse(g, str(ha[0]), ha[1] as Vector3, ha[2] as Vector3, str(ha[3]), str(ha[4]), float(ha[5]), bool(ha[6]), bool(ha[7]))

	# 3 Colorful Overhead Clotheslines strung high above Townhouse eaves (Y >= 32.2m)
	R27Props3D.add_3d_clothesline(g, _mats, "WestClothesline_S", Vector3(-63.5, 32.4, 6.2), Vector3(-55.5, 32.4, 6.2), 0.45, 101, true)
	R27Props3D.add_3d_clothesline(g, _mats, "WestClothesline_W", Vector3(-69.5, 32.4, -17.2), Vector3(-69.5, 32.4, -9.8), 0.48, 202, true)
	R27Props3D.add_3d_clothesline(g, _mats, "WestClothesline_N", Vector3(-48.5, 32.4, -34.0), Vector3(-37.5, 32.4, -29.0), 0.50, 303, true)

	# Iconic 18m-tall West Windbell Clocktower at (-66.0, 26.4, -34.0)
	_build_west_windbell_clocktower(g, Vector3(-66.0, py, -34.0))

	# West Quarter South Bridge Overlook & Open Avenue Border (leaving X=-86 Z=-16 Academy Gateway 100% open!)
	_add_bench(g, "WestOverlookBench_N", Vector3(-79.0, py, -27.5), 90.0, 1.95)
	_add_bench(g, "WestOverlookBench_S", Vector3(-79.0, py, 1.0), 90.0, 1.95)
	_add_bench(g, "WestOverlookBench_Bridge", Vector3(-74.5, py, 13.2), 180.0, 1.95)
	_add_streetlamp(g, "WestOverlookLamp_N", Vector3(-79.0, py, -24.5), 1.55, 9.0, -5.0)
	_add_streetlamp(g, "WestOverlookLamp_S", Vector3(-79.0, py, 4.0), 1.55, 9.0, 0.2)
	_add_streetlamp(g, "WestOverlookLamp_Bridge", Vector3(-81.2, py, 13.8), 1.55, 9.0, 2.5)
	# Brass Scenic Telescope Stand overlooking 7-Arch Bridge & Wheat Farmstead
	var tel_p := Vector3(-78.5, py, 13.8)
	_mats.add_cylinder_pillar(g, "OverlookTelPost", tel_p, 0.12, 1.32, "stone_foundation", 8, 1.5, Color.WHITE, true, LAYER_SOLID)
	_add_xform_box(g, "OverlookTelScope", tel_p + Vector3(0.0, 1.42, 0.18), Vector3(18.0, 15.0, 0.0), Vector3(0.18, 0.18, 0.85), "wood_oak_furniture", 0.8, Color(1.26, 1.02, 0.48))
	_record_audit("prop_west_overlook_telescope", "prop", tel_p, Vector3(0.6, 1.6, 0.6), py, g)

	_add_pine_tree(g, "WestOverlookPine_NW", Vector3(-82.5, py, -40.5), 1.12, 16.0, false)
	_add_pine_tree(g, "WestOverlookPine_WMid", Vector3(-82.5, py, -24.5), 1.04, -30.0, true)
	_add_pine_tree(g, "WestOverlookPine_SW", Vector3(-82.5, py, 10.5), 1.08, 42.0, false)
	_add_pine_tree(g, "WestOverlookPine_N", Vector3(-75.5, py, -39.5), 0.96, -18.0, true)

	# Grand Loop Stair 1: West Cliffside Grand Stair (+26.4m -> +19.2m -> +12.0m)
	# Connects (-40.0, 26.4, 9.2..10.0) -> mid (-40.0, 19.2, 16.0) -> Tier 1 landing (-40.0, 12.0, 22.0..23.0)
	var st_top := Vector3(-40.0, py - 0.015, 9.2)
	var st_mid_n := Vector3(-40.0, 19.2, 15.5)
	var st_mid := Vector3(-40.0, 19.2, 16.0)
	var st_mid_s := Vector3(-40.0, 19.2, 16.5)
	var st_bot := Vector3(-40.0, 12.0, 22.8)
	_stair(g, "WestCliffStair_UpperFlight", st_mid_n, st_top, 5.2, 18, "plaza_flagstone", "stone_foundation", 4.0, true)
	_box(g, "WestCliffStair_MidLanding", Vector3(-40.0, 15.6, 16.0), Vector3(5.6, 7.2, 1.4), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "WestCliffStair_MidPave", Vector3(-40.0, 19.2 - 0.12, 16.0), Vector3(5.6, 0.24, 1.4), "plaza_flagstone", 3.5, Color.WHITE, true, LAYER_WALKABLE)
	_stair(g, "WestCliffStair_LowerFlight", st_bot, st_mid_s, 5.2, 18, "plaza_flagstone", "stone_foundation", 4.0, true)

	_add_stair_side_railing(g, "WestCliffStair_UpperRailW", st_mid_n, st_top, Vector3(-2.78, 0.0, 0.0))
	_add_stair_side_railing(g, "WestCliffStair_UpperRailE", st_mid_n, st_top, Vector3(2.78, 0.0, 0.0))
	_add_stair_side_railing(g, "WestCliffStair_LowerRailW", st_bot, st_mid_s, Vector3(-2.78, 0.0, 0.0))
	_add_stair_side_railing(g, "WestCliffStair_LowerRailE", st_bot, st_mid_s, Vector3(2.78, 0.0, 0.0))
	_add_balustrade_segment(g, "WestCliffStair_MidBalW", Vector3(-42.78, 19.2, 15.3), Vector3(-42.78, 19.2, 16.7), 1.05)
	_add_balustrade_segment(g, "WestCliffStair_MidBalE", Vector3(-37.22, 19.2, 15.3), Vector3(-37.22, 19.2, 16.7), 1.05)
	_add_streetlamp(g, "WestCliffStairLampTopW", Vector3(-43.2, py, 9.2), 1.60, 9.0, 0.4)
	_add_streetlamp(g, "WestCliffStairLampTopE", Vector3(-36.8, py, 9.2), 1.60, 9.0, 1.2)
	_add_streetlamp(g, "WestCliffStairLampMid", st_mid + Vector3(2.4, 0.0, 0.0), 1.50, 8.5, 2.0)

	# Grand Loop Stair 2 Base Archway: 6.0m open gateway at (-41.0, 26.4, -38.0) -> West Sanctuary Stair to Tier 3!
	_mats.add_arch_opening(g, "WestSanctuaryBaseArch", Vector3(-41.0, py, -38.0), 6.0, 4.2, 0.9, 0.0, "stone_foundation", "timber_beam_dark", 4.0, true)
	R27Props3D.add_3d_windbell_arch_garland(g, _mats, "WestSanctuaryBaseGarland", Vector3(-41.0, py + 3.05, -37.55), 5.2, 1.15, 0.0)
	_add_streetlamp(g, "WestSanctuaryArchLampE", Vector3(-37.4, py, -37.2), 1.60, 9.0, 2.8)


func _add_euro_townhouse(
	parent: Node3D,
	hname: String,
	base_pos: Vector3,
	sz: Vector3, # x=width, y=wall_h, z=depth (local front faces +Z!)
	wall_tex: String,
	roof_tex: String,
	facing_yaw_deg: float,
	has_dormer: bool,
	has_chimney: bool
) -> void:
	var h := Node3D.new()
	h.name = hname
	h.position = base_pos
	h.rotation_degrees.y = facing_yaw_deg
	parent.add_child(h)

	var w := sz.x
	var d := sz.z
	var h1 := 2.75
	var h2 := sz.y - h1

	# 1F stone plinth + 2F cantilevered plaster timber body
	_box(h, "Plinth1F", Vector3(0.0, h1 * 0.5, 0.0), Vector3(w * 0.96, h1, d * 0.94), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(h, "Body2F", Vector3(0.0, h1 + h2 * 0.5, 0.10), Vector3(w, h2, d), wall_tex, (5.0 if wall_tex == "plaster_timber_cream" else 4.0), Color.WHITE, true, LAYER_SOLID)
	_box(h, "BeltTimber", Vector3(0.0, h1, 0.06), Vector3(w + 0.16, 0.22, d + 0.16), "timber_beam_dark", 3.0, Color.WHITE, false, LAYER_SOLID)
	for sx: float in [-w * 0.48, 0.0, w * 0.48]:
		_box(h, "Post2F_%.1f" % sx, Vector3(sx, h1 + h2 * 0.5, d * 0.5 + 0.08), Vector3(0.20, h2, 0.18), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)

	# Cozy covered front porch (+Z)
	_box(h, "PorchStep", Vector3(-w * 0.16, 0.10, d * 0.5 + 0.55), Vector3(2.2, 0.20, 1.3), "plaza_flagstone", 2.5, Color.WHITE, true, LAYER_WALKABLE)
	_roof(h, "PorchAwning", Vector3(-w * 0.16, 2.35, d * 0.5 + 0.55), 2.5, 1.4, 0.75, 0.0, roof_tex, 1.8, Color.WHITE, true, false, wall_tex)
	_panel(h, "FrontDoor", Vector3(-w * 0.16, 1.25, d * 0.47 + 0.04), Vector3(1.30, 2.30, 0.14), "door_oak_arched", 1.30, 2.30, Color.WHITE, 0.0, false, LAYER_SOLID)
	_panel(h, "Win1F_R", Vector3(w * 0.22, 1.45, d * 0.47 + 0.04), Vector3(1.55, 1.35, 0.14), "window_warm_leaded", 1.55, 1.35, Color(1.06, 1.0, 0.92), 0.24, false, LAYER_SOLID)

	for wx: float in [-w * 0.25, w * 0.25]:
		_panel(h, "Win2F_%.1f" % wx, Vector3(wx, h1 + h2 * 0.50, d * 0.5 + 0.12), Vector3(1.45, 1.45, 0.14), "window_warm_leaded", 1.45, 1.45, Color(1.06, 1.0, 0.92), 0.26, false, LAYER_SOLID)
		R27Props3D.add_3d_flower_box(h, _mats, "Flower2F_%.1f" % wx, Vector3(wx, h1 + 0.35, d * 0.5 + 0.34), 1.35, 0.54, 0.0, true)

	_roof(h, "MainRoof", Vector3(0.0, sz.y, 0.10), w + 0.8, d + 0.8, 2.2, 0.0, roof_tex, 2.0, Color.WHITE, true, false, wall_tex)
	if has_dormer:
		R27Props3D.add_3d_roof_dormer(h, _mats, "Dormer3D", Vector3(0.25, sz.y + 0.48, d * 0.30 + 0.10), 0.0, 0.96, roof_tex, wall_tex)
	if has_chimney:
		_box(h, "Chimney", Vector3(-w * 0.30, sz.y + 1.45, -d * 0.16), Vector3(0.75, 2.8, 0.75), "hearth_brick_stone", 2.5, Color.WHITE, false, LAYER_SOLID)
		_box(h, "ChimneyCap", Vector3(-w * 0.30, sz.y + 2.90, -d * 0.16), Vector3(0.94, 0.18, 0.94), "curb_stone", 2.0, Color.WHITE, false, LAYER_SOLID)
	R27Props3D.add_3d_lantern(h, _mats, "PorchLamp", Vector3(-w * 0.16 + 0.95, 1.92, d * 0.5 + 0.18), 0.36, 0.44, 1.45, true)
	_record_audit("bld_" + hname.to_lower(), "building", base_pos, Vector3(w, sz.y + 2.2, d), base_pos.y, h)


func _build_west_windbell_clocktower(parent: Node3D, tp: Vector3) -> void:
	# Iconic 18m-tall West Windbell Clocktower at (-66.0, 26.4, -34.0)
	_box(parent, "WestClockStonePlinth", tp + Vector3(0.0, 0.45, 0.0), Vector3(6.2, 0.90, 6.2), "curb_stone", 3.5, Color.WHITE, true, LAYER_SOLID)
	_box(parent, "WestClockStoneBase", tp + Vector3(0.0, 3.10, 0.0), Vector3(5.4, 4.80, 5.4), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_panel(parent, "WestClockPortalS", tp + Vector3(0.0, 1.65, 2.74), Vector3(1.85, 2.80, 0.16), "door_oak_arched", 1.85, 2.80, Color.WHITE, 0.0, true, LAYER_SOLID)
	_box(parent, "WestClockMidShaft", tp + Vector3(0.0, 8.30, 0.0), Vector3(4.8, 5.60, 4.8), "plaster_timber_cream", 4.8, Color.WHITE, true, LAYER_SOLID)
	for cx: float in [-2.38, 2.38]:
		for cz: float in [-2.38, 2.38]:
			_box(parent, "WestClockCornerPost_%.1f_%.1f" % [cx, cz], tp + Vector3(cx, 8.30, cz), Vector3(0.28, 5.60, 0.28), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)

	_box(parent, "WestClockBelfryFloor", tp + Vector3(0.0, 11.42, 0.0), Vector3(5.3, 0.34, 5.3), "timber_beam_dark", 3.0, Color.WHITE, false, LAYER_SOLID)
	# Open-Arched Upper Belfry (Y in [11.55, 13.85]) revealing visible swinging bronze bell!
	for px: float in [-1.92, 1.92]:
		for pz: float in [-1.92, 1.92]:
			_box(parent, "WestClockBelfryPier_%.1f_%.1f" % [px, pz], tp + Vector3(px, 12.70, pz), Vector3(0.56, 2.30, 0.56), "stone_foundation", 3.0, Color.WHITE, true, LAYER_SOLID)
	for side_z: float in [-1.92, 1.92]:
		_box(parent, "WestClockBelfryLintelZ_%.1f" % side_z, tp + Vector3(0.0, 13.66, side_z), Vector3(4.40, 0.36, 0.44), "timber_beam_dark", 2.5, Color.WHITE, false, LAYER_SOLID)
	for side_x: float in [-1.92, 1.92]:
		_box(parent, "WestClockBelfryLintelX_%.1f" % side_x, tp + Vector3(side_x, 13.66, 0.0), Vector3(0.44, 0.36, 4.40), "timber_beam_dark", 2.5, Color.WHITE, false, LAYER_SOLID)
	_box(parent, "WestClockBelfryYoke", tp + Vector3(0.0, 13.52, 0.0), Vector3(3.60, 0.22, 0.24), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)

	# Visible Sculpted Hanging Bronze Bell inside open belfry
	var bell_piv := Node3D.new()
	bell_piv.name = "WestClockBelfryBell"
	bell_piv.position = tp + Vector3(0.0, 13.42, 0.0)
	parent.add_child(bell_piv)
	var bronze_bell_m := R27Props3D._get_lathe_mesh(
		_mats,
		[Vector2(0.62, -1.18), Vector2(0.56, -1.04), Vector2(0.42, -0.76), Vector2(0.36, -0.26), Vector2(0.22, -0.04)],
		16, "wood_oak_furniture", 0.8, Color(1.26, 0.96, 0.40), 0.08
	)
	R27Props3D._spawn_mesh(bell_piv, _mats, "BronzeBellMesh", bronze_bell_m, Vector3.ZERO, Vector3.ZERO, true, false)
	_box(bell_piv, "BellClapper", Vector3(0.0, -1.24, 0.0), Vector3(0.16, 0.22, 0.16), "timber_beam_dark", 1.0, Color.WHITE, false, LAYER_SOLID, false)
	_windbell_pivots.append({"node": bell_piv, "phase": 1.1})

	# 4 Real 3D Circular Brass-Rimmed Ivory Clock Dials (radius=1.85m, 12 radial ticks, animated hands!)
	for face_spec in [
		["S", Vector3(0.0, 9.20, 2.44), 0.0],
		["N", Vector3(0.0, 9.20, -2.44), 180.0],
		["E", Vector3(2.44, 9.20, 0.0), 90.0],
		["W", Vector3(-2.44, 9.20, 0.0), -90.0],
	]:
		var fa := face_spec as Array
		_add_clock_dial(parent, "WestClockDial_" + str(fa[0]), tp + (fa[1] as Vector3), float(fa[2]), 1.85)

	# Hanging Front Windbell & Crimson-Gold Banners + Conical Slate-Blue Spire (Total ~18.6m!)
	_add_hanging_windbell(parent, "WestClocktowerWindbell", tp + Vector3(0.0, 11.20, 2.65), 1.4)
	R27Props3D.add_3d_pennant_banner(parent, _mats, "WestClockBannerL", tp + Vector3(-1.35, 3.8, 2.75), 0.80, 1.65, 0.0, "crimson_gold", true)
	R27Props3D.add_3d_pennant_banner(parent, _mats, "WestClockBannerR", tp + Vector3(1.35, 3.8, 2.75), 0.80, 1.65, 0.0, "crimson_gold", true)
	R27Props3D.add_3d_conical_turret(
		parent, _mats, "WestClocktowerSpire",
		tp + Vector3(0.0, 13.85, 0.0), Vector3(1.22, 1.25, 1.22), 22.5,
		"roof_slate_blue", Color(0.92, 0.96, 1.0)
	)

	var ct_light := OmniLight3D.new()
	ct_light.name = "WestClocktowerBeacon"
	ct_light.position = tp + Vector3(1.4, 12.5, 2.2)
	ct_light.light_color = Color("#FFD488")
	ct_light.light_energy = 1.65
	ct_light.omni_range = 14.0
	ct_light.shadow_enabled = false
	parent.add_child(ct_light)
	_lantern_lights.append({"light": ct_light, "base_energy": 1.65, "phase": 1.1})
	_record_audit("landmark_west_clocktower", "building", tp, Vector3(6.2, 18.6, 6.2), tp.y, parent)


func _add_clock_dial(parent: Node3D, d_name: String, center_pos: Vector3, yaw_deg: float, radius_m: float = 1.85) -> void:
	var fnode := Node3D.new()
	fnode.name = d_name
	fnode.position = center_pos
	fnode.rotation_degrees.y = yaw_deg
	parent.add_child(fnode)

	var r_out := radius_m
	var r_face := radius_m * 0.90
	var bezel_m := R27Props3D._get_lathe_mesh(
		_mats,
		[Vector2(r_out, 0.0), Vector2(r_out + 0.04, 0.06), Vector2(r_out - 0.02, 0.14), Vector2(r_face - 0.04, 0.14), Vector2(r_face - 0.04, 0.04)],
		24, "wood_oak_furniture", 1.2, Color(1.28, 1.00, 0.42), 0.0
	)
	R27Props3D._spawn_mesh(fnode, _mats, "BrassBezel", bezel_m, Vector3.ZERO, Vector3(90.0, 0.0, 0.0), false, true)

	var face_m := R27Props3D._get_lathe_mesh(
		_mats,
		[Vector2(r_face, 0.02), Vector2(r_face, 0.10)],
		24, "plaster_timber_cream", 2.0, Color(1.22, 1.15, 0.94), 0.56
	)
	R27Props3D._spawn_mesh(fnode, _mats, "IvoryDial", face_m, Vector3.ZERO, Vector3(90.0, 0.0, 0.0), false, true)

	var boss_m := R27Props3D._get_lathe_mesh(
		_mats,
		[Vector2(0.18, 0.09), Vector2(0.14, 0.21)],
		12, "wood_oak_furniture", 0.5, Color(1.28, 1.02, 0.44), 0.0
	)
	R27Props3D._spawn_mesh(fnode, _mats, "CenterBoss", boss_m, Vector3.ZERO, Vector3(90.0, 0.0, 0.0), false, true)

	for hi in range(12):
		var tick_piv := Node3D.new()
		tick_piv.name = "Tick_%d" % hi
		tick_piv.rotation_degrees.z = float(hi) * 30.0
		fnode.add_child(tick_piv)
		var is_cardinal := (hi % 3 == 0)
		var tw := (0.11 if is_cardinal else 0.065)
		var th := (0.28 if is_cardinal else 0.18)
		_box(tick_piv, "Mark", Vector3(0.0, r_face * 0.80, 0.11), Vector3(tw, th, 0.04), "timber_beam_dark", 1.0, Color(0.24, 0.22, 0.22), false, LAYER_SOLID)

	var hp := Node3D.new()
	hp.name = "HourPivot"
	hp.position = Vector3(0.0, 0.0, 0.13)
	hp.rotation.z = 0.85
	fnode.add_child(hp)
	_box(hp, "HourArm", Vector3(0.0, r_face * 0.24, 0.0), Vector3(0.14, r_face * 0.54, 0.05), "timber_beam_dark", 1.0, Color(0.22, 0.20, 0.20), false, LAYER_SOLID, false)

	var mp := Node3D.new()
	mp.name = "MinutePivot"
	mp.position = Vector3(0.0, 0.0, 0.17)
	mp.rotation.z = -1.05
	fnode.add_child(mp)
	_box(mp, "MinuteArm", Vector3(0.0, r_face * 0.36, 0.0), Vector3(0.095, r_face * 0.78, 0.045), "timber_beam_dark", 1.0, Color(0.22, 0.20, 0.20), false, LAYER_SOLID, false)

	_clock_hands.append({"hour": hp, "minute": mp})


func _add_grouped_book_cluster(parent: Node3D, c_name: String, base_pos: Vector3, yaw_deg: float = 0.0) -> void:
	var g := Node3D.new()
	g.name = c_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	var hues: Array[Color] = [
		Color(0.86, 0.26, 0.24),
		Color(0.24, 0.48, 0.82),
		Color(0.30, 0.68, 0.40),
		Color(0.96, 0.76, 0.30),
		Color(0.64, 0.36, 0.72),
		Color(0.94, 0.88, 0.72),
	]
	# Upright grouped tomes with gold spine trim
	for bi in range(5):
		var bx := -0.22 + float(bi) * 0.088
		var bh := 0.26 + float((bi * 3) % 4) * 0.04
		var col: Color = hues[bi % hues.size()]
		_box(g, "UprightBook_%d" % bi, Vector3(bx, bh * 0.5, 0.0), Vector3(0.075, bh, 0.20), "plaster_timber_cream", 0.8, col, false, LAYER_SOLID)
		_box(g, "UprightSpine_%d" % bi, Vector3(bx, bh * 0.72, 0.102), Vector3(0.068, 0.032, 0.014), "wood_oak_furniture", 0.4, Color(1.26, 1.02, 0.42), false, LAYER_SOLID)
	# Flat stacked folios right beside upright cluster
	var stack_y := 0.0
	for si in range(3):
		var sh := 0.062 - float(si) * 0.008
		var scol: Color = hues[(si + 2) % hues.size()]
		var sx := 0.28 + float(si % 2) * 0.02
		var syaw := (-8.0 if si == 1 else (12.0 if si == 2 else 2.0))
		_add_xform_box(g, "FlatFolio_%d" % si, Vector3(sx, stack_y + sh * 0.5, 0.01), Vector3(0.0, syaw, 0.0), Vector3(0.32 - float(si) * 0.03, sh, 0.23 - float(si) * 0.02), "plaster_timber_cream", 0.8, scol)
		stack_y += sh


# ---------------------------------------------------------------------------
# 4B. NEW Far-West Windbell Grand Academy & Noble Villa Quarter (Y = +26.4m)
#     X in [-144, -86], Z in [-50, +16] — linked cleanly through (-86, 26.4, -16)!
# ---------------------------------------------------------------------------
func _build_far_west_academy_and_villas() -> void:
	var g := _make_group("Tier2_FarWestAcademyAndVillas")
	var py := PLAZA_Y

	# Continuous walkable deck (Y_top = 26.4m) + Cliff Core underneath down to +11.8m (flush with WestQuarter at X=-86)
	_box(g, "AcademyMainDeck", Vector3(-115.0, py - 1.20, -17.0), Vector3(58.0, 2.40, 66.0), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "AcademyCliffCore", Vector3(-113.5, 17.45, -17.0), Vector3(58.0, 11.3, 63.0), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)

	# Sunlit Cobble Avenues & Courtyard Paving (trimmed cleanly edge-to-edge, 0 overlap)
	_box(g, "AcademyMainAve", Vector3(-109.5, py + 0.014, -16.0), Vector3(47.0, 0.028, 6.4), "cobble_street", 4.0, Color(0.95, 0.92, 0.86), false, LAYER_WALKABLE)
	_box(g, "AcademyCloisterPaving", Vector3(-113.5, py + 0.014, -6.75), Vector3(34.0, 0.028, 12.1), "cobble_street", 4.0, Color(0.96, 0.94, 0.90), false, LAYER_WALKABLE)
	_box(g, "AcademyVillaLane", Vector3(-109.5, py + 0.014, 1.5), Vector3(47.0, 0.028, 4.4), "cobble_street", 4.0, Color(0.94, 0.90, 0.84), false, LAYER_WALKABLE)
	_box(g, "FarWestSunsetPromenade", Vector3(-138.0, py + 0.014, -17.0), Vector3(10.0, 0.028, 60.0), "plaza_flagstone", 4.0, Color(0.96, 0.94, 0.90), false, LAYER_WALKABLE)

	# Grand Academy Gateway Arch linking West Clocktower Square -> Far-West Academy at (-86.0, 26.4, -16.0)
	_mats.add_arch_opening(g, "WestAcademyGatewayArch", Vector3(-86.0, py, -16.0), 7.4, 4.8, 1.3, 90.0, "stone_foundation", "timber_beam_dark", 4.0, true)
	R27Props3D.add_3d_windbell_arch_garland(g, _mats, "AcademyGateGarland", Vector3(-85.4, py + 3.45, -16.0), 6.2, 1.15, 90.0)
	for gz: float in [-20.8, -11.2]:
		_box(g, "AcademyGatePier_%.1f" % gz, Vector3(-86.0, py + 1.85, gz), Vector3(1.4, 3.7, 1.4), "stone_foundation", 3.0, Color.WHITE, true, LAYER_SOLID)
		_box(g, "AcademyGateCap_%.1f" % gz, Vector3(-86.0, py + 3.82, gz), Vector3(1.7, 0.24, 1.7), "curb_stone", 2.0, Color.WHITE, false, LAYER_SOLID)
		_add_streetlamp(g, "AcademyGateLamp_%.1f" % gz, Vector3(-88.2, py, gz), 1.65, 9.5, gz * 0.2)

	# --- Windbell Grand Academy & Library Hall (-118.0, 26.4, -26.0) ---
	var ac := Vector3(-118.0, py, -31.5)
	_box(g, "AcademyMainHallBase", ac + Vector3(0.0, 1.65, 0.0), Vector3(17.6, 3.30, 9.4), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "AcademyMainHallUpper", ac + Vector3(0.0, 5.20, 0.0), Vector3(17.2, 3.80, 9.0), "plaster_timber_cream", 5.2, Color.WHITE, true, LAYER_SOLID)
	for apx: float in [-8.3, -3.5, 3.5, 8.3]:
		_box(g, "AcademyMainPilaster_%.1f" % apx, ac + Vector3(apx, 5.20, 4.54), Vector3(0.28, 3.76, 0.20), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)
	_box(g, "AcademyMainBelt", ac + Vector3(0.0, 3.30, 0.0), Vector3(17.8, 0.28, 9.6), "curb_stone", 3.0, Color.WHITE, false, LAYER_SOLID)
	_roof(g, "AcademyMainRoof", ac + Vector3(0.0, 7.10, 0.0), 18.4, 10.2, 3.3, 0.0, "roof_slate_blue", 2.5, Color.WHITE, true, false, "plaster_timber_cream")
	for dx: float in [-4.5, 4.5]:
		R27Props3D.add_3d_roof_dormer(g, _mats, "AcademyMainDormer_%.1f" % dx, ac + Vector3(dx, 7.75, 2.8), 0.0, 1.15, "roof_slate_blue", "plaster_timber_cream")
	for wx: float in [-5.8, 5.8]:
		_panel(g, "AcademyHallWin2F_%.1f" % wx, ac + Vector3(wx, 5.15, 4.55), Vector3(1.85, 2.15, 0.16), "window_warm_leaded", 1.85, 2.15, Color(1.10, 1.02, 0.86), 0.36, false, LAYER_SOLID)
	_panel(g, "AcademyRoseTransom", ac + Vector3(0.0, 5.25, 4.58), Vector3(2.40, 2.25, 0.18), "window_warm_leaded", 2.40, 2.25, Color(1.14, 1.04, 0.84), 0.42, false, LAYER_SOLID)
	_panel(g, "AcademyMainPortal", ac + Vector3(0.0, 1.60, 4.74), Vector3(2.50, 3.10, 0.18), "door_oak_arched", 2.50, 3.10, Color.WHITE, 0.0, true, LAYER_SOLID)

	# Arched Entrance Colonnade in front of Academy Portal (Z = -25.4)
	for cx: float in [-4.2, -1.6, 1.6, 4.2]:
		_mats.add_cylinder_pillar(g, "AcademyCol_%.1f" % cx, Vector3(-118.0 + cx, py, -25.4), 0.28, 3.45, "stone_foundation", 8, 2.5, Color.WHITE, true, LAYER_SOLID)
	_box(g, "AcademyColonnadeBeam", Vector3(-118.0, py + 3.60, -25.9), Vector3(9.6, 0.42, 1.8), "stone_foundation", 3.0, Color.WHITE, true, LAYER_SOLID)
	_roof(g, "AcademyPorchRoof", Vector3(-118.0, py + 3.82, -25.8), 10.0, 2.2, 1.25, 0.0, "roof_slate_blue", 2.0, Color.WHITE, true, false, "plaster_timber_cream")
	R27Props3D.add_3d_chapel_banner(g, _mats, "AcademyBannerL", Vector3(-120.5, py + 1.80, -25.1), 0.72, 1.55, 0.0, true)
	R27Props3D.add_3d_chapel_banner(g, _mats, "AcademyBannerR", Vector3(-115.5, py + 1.80, -25.1), 0.72, 1.55, 0.0, true)
	R27Props3D.add_3d_lantern(g, _mats, "AcademyPorchLampL", Vector3(-119.6, py + 2.85, -25.0), 0.40, 0.50, 1.55, true)
	R27Props3D.add_3d_lantern(g, _mats, "AcademyPorchLampR", Vector3(-116.4, py + 2.85, -25.0), 0.40, 0.50, 1.55, true)

	# Twin Flanking L-Wings & Slate Observatory Spires
	for sx_sgn: float in [-1.0, 1.0]:
		var wx := -118.0 + sx_sgn * 7.6
		var wtag := ("W" if sx_sgn < 0.0 else "E")
		_box(g, "AcademyWingBase_" + wtag, Vector3(wx, py + 1.50, -24.5), Vector3(5.6, 3.0, 8.0), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
		_box(g, "AcademyWingUpper_" + wtag, Vector3(wx, py + 4.45, -24.5), Vector3(5.4, 2.9, 7.8), "plaster_timber_cream", 5.0, Color.WHITE, true, LAYER_SOLID)
		_roof(g, "AcademyWingRoof_" + wtag, Vector3(wx, py + 5.90, -24.5), 6.2, 8.6, 2.3, 90.0, "roof_slate_blue", 2.2, Color.WHITE, true, false, "plaster_timber_cream")
		_panel(g, "AcademyWingWin_" + wtag, Vector3(wx, py + 4.35, -20.54), Vector3(1.85, 1.75, 0.14), "window_warm_leaded", 1.85, 1.75, Color(1.10, 1.02, 0.86), 0.42, false, LAYER_SOLID)
		_panel(g, "AcademyWingWin1F_" + wtag, Vector3(wx, py + 1.55, -20.44), Vector3(1.75, 1.55, 0.14), "window_warm_leaded", 1.75, 1.55, Color(1.06, 0.98, 0.84), 0.28, false, LAYER_SOLID)
		# Octagonal Slate Spire Tower
		var stp := Vector3(-118.0 + sx_sgn * 9.8, py, -28.0)
		_mats.add_cylinder_pillar(g, "AcademySpireBase_" + wtag, stp, 1.95, 5.2, "stone_foundation", 8, 3.0, Color.WHITE, true, LAYER_SOLID)
		_mats.add_cylinder_pillar(g, "AcademySpireShaft_" + wtag, stp + Vector3(0.0, 5.2, 0.0), 1.72, 4.8, "plaster_sage_trim", 8, 3.0, Color.WHITE, true, LAYER_SOLID)
		R27Props3D.add_3d_conical_turret(g, _mats, "AcademySpireTurret_" + wtag, stp + Vector3(0.0, 9.95, 0.0), Vector3(0.92, 1.15, 0.92), 22.5, "roof_slate_blue", Color(0.92, 0.96, 1.0))

	var ac_light := OmniLight3D.new()
	ac_light.name = "AcademyPorchBeacon"
	ac_light.position = Vector3(-118.0, py + 4.2, -23.5)
	ac_light.light_color = Color("#FFD488")
	ac_light.light_energy = 1.90
	ac_light.omni_range = 15.0
	ac_light.shadow_enabled = false
	g.add_child(ac_light)
	_lantern_lights.append({"light": ac_light, "base_energy": 1.90, "phase": 1.7})
	_record_audit("landmark_windbell_academy", "building", Vector3(-118.0, py, -28.5), Vector3(21.0, 14.5, 14.0), py, g)

	# --- Sunlit Academy Cloister Courtyard (-114, 26.4, -8) & Marble Scholar Fountain (-103.5, 26.4, -5.5) ---
	var fc := Vector3(-103.5, py, -5.5)
	_add_mitered_arc_ring(g, "AcademyFountainRim", fc, 2.02, 0.68, 0.38, "curb_stone", 2.0, Color.WHITE, 0.0, TAU, 8, true, LAYER_SOLID, 0.0)
	_mats.add_cylinder_pillar(g, "AcademyFountainPedestal", fc, 0.72, 1.35, "curb_stone", 8, 2.0, Color(1.04, 1.02, 0.98), true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "AcademyFountainObelisk", fc + Vector3(0.0, 1.35, 0.0), 0.38, 1.95, "stone_foundation", 8, 2.0, Color(1.06, 1.04, 1.0), true, LAYER_SOLID)
	_add_water_disc(g, "AcademyFountainWater", fc + Vector3(0.0, 0.50, 0.0), 1.66, 16, true, Vector2(0.0, 1.0), 22.0, 0.12, 0.94)
	_record_audit("prop_academy_scholar_fountain", "prop", fc, Vector3(4.3, 3.4, 4.3), py, g)

	# 2 Outdoor Academy Bookstalls on West Courtyard Edge
	for bsi in range(2):
		var bp := Vector3(-124.5, py, -6.5 + float(bsi) * 4.6)
		_box(g, "AcademyStallCounter_%d" % bsi, bp + Vector3(0.0, 0.48, 0.0), Vector3(1.3, 0.96, 2.8), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
		for pz: float in [-1.25, 1.25]:
			_box(g, "AcademyStallPost_%d_%.1f" % [bsi, pz], bp + Vector3(-0.5, 1.35, pz), Vector3(0.14, 2.7, 0.14), "timber_beam_dark", 1.5, Color.WHITE, true, LAYER_SOLID)
		_roof(g, "AcademyStallRoof_%d" % bsi, bp + Vector3(0.1, 2.72, 0.0), 1.9, 3.2, 0.9, 90.0, "awning_blue_cream", 1.5, Color.WHITE, true, false, "plaster_timber_cream")
		_add_grouped_book_cluster(g, "AcademyStallBooksA_%d" % bsi, bp + Vector3(0.15, 0.96, -0.55), 90.0)
		_add_grouped_book_cluster(g, "AcademyStallBooksB_%d" % bsi, bp + Vector3(0.15, 0.96, 0.55), 90.0)
		_record_audit("prop_academy_bookstall_%d" % bsi, "prop", bp, Vector3(1.9, 3.4, 3.2), py, g)

	# Cloister Study Benches, Curbed Flowerbeds, Cypress Hedges & Courtyard Lamps (0 trees in Z in [-21.5,-9.5]!)
	_add_bench(g, "AcademyStudyBench_N", Vector3(-119.0, py, -11.5), 0.0, 1.95)
	_add_bench(g, "AcademyStudyBench_S", Vector3(-111.0, py, -3.0), 180.0, 1.95)
	_add_bench(g, "AcademyStudyBench_E", Vector3(-98.0, py, -5.5), -90.0, 1.95)
	_add_curbed_flowerbed(g, "AcademyFlowerbed_W", Vector3(-129.5, py, -9.2), 1.85, 0.0)
	_add_curbed_flowerbed(g, "AcademyFlowerbed_NE", Vector3(-94.0, py, -24.5), 1.90, 25.0)
	_add_curbed_flowerbed(g, "AcademyFlowerbed_NW", Vector3(-132.5, py, -24.5), 1.90, -25.0)
	_add_cypress_hedge(g, "AcademyCypress_1", Vector3(-123.5, py, -20.0), 1.0)
	_add_cypress_hedge(g, "AcademyCypress_2", Vector3(-112.5, py, -20.0), 1.0)
	_add_oak_tree(g, "AcademyOak_SW", Vector3(-128.5, py, -2.0), 1.05, 18.0)
	_add_oak_tree(g, "AcademyOak_SE", Vector3(-95.5, py, -2.5), 1.02, -32.0)
	_add_oak_tree(g, "AcademyOak_NW", Vector3(-131.0, py, -38.5), 1.08, 42.0)
	_add_oak_tree(g, "AcademyOak_NE", Vector3(-100.5, py, -36.5), 1.04, -18.0)
	for al_i in range(6):
		var alp := [
			Vector3(-122.0, py, -11.5), Vector3(-106.0, py, -11.5),
			Vector3(-118.0, py, -2.0), Vector3(-99.6, py, -2.0),
			Vector3(-127.0, py, -20.5), Vector3(-101.0, py, -20.5),
		][al_i] as Vector3
		_add_streetlamp(g, "AcademyLamp_%d" % al_i, alp, 1.60, 9.2, float(al_i) * 0.7)

	# --- 3 Distinct L-Shaped Noble Stone Villas (Z in [+2, +14]) ---
	_add_noble_l_villa(g, "NobleVilla_W", Vector3(-126.0, py, 8.2), "plaster_timber_cream", "roof_slate_blue", 180.0, -1.0)
	_add_noble_l_villa(g, "NobleVilla_M", Vector3(-110.0, py, 8.2), "plaster_warm_ochre", "roof_terracotta", 180.0, 1.0)
	_add_noble_l_villa(g, "NobleVilla_E", Vector3(-94.0, py, 8.2), "plaster_sage_trim", "roof_slate_blue", 180.0, -1.0)

	# --- Far-West Sunset Terrace Overlook (X in [-144, -132]) ---
	var sut := Vector3(-141.5, py, -16.0)
	_mats.add_cylinder_pillar(g, "SunsetTelPost", sut, 0.12, 1.32, "stone_foundation", 8, 1.5, Color.WHITE, true, LAYER_SOLID)
	_add_xform_box(g, "SunsetTelScope", sut + Vector3(-0.18, 1.42, 0.0), Vector3(0.0, 0.0, 20.0), Vector3(0.85, 0.18, 0.18), "wood_oak_furniture", 0.8, Color(1.26, 1.02, 0.48))
	_record_audit("prop_sunset_terrace_telescope", "prop", sut, Vector3(0.6, 1.6, 0.6), py, g)
	for sbz: float in [-28.0, -4.0, 8.0]:
		_add_bench(g, "SunsetTerraceBench_%.0f" % sbz, Vector3(-141.2, py, sbz), 90.0, 1.95)
		_add_streetlamp(g, "SunsetTerraceLamp_%.0f" % sbz, Vector3(-142.4, py, sbz + 3.0), 1.55, 9.2, sbz * 0.25)
	_add_pine_tree(g, "SunsetTerracePine_NW", Vector3(-139.8, py, -40.0), 1.14, 12.0, false)
	_add_pine_tree(g, "SunsetTerracePine_N", Vector3(-139.2, py, -21.5), 1.04, -28.0, true)
	_add_pine_tree(g, "SunsetTerracePine_S", Vector3(-139.8, py, 8.5), 1.08, 36.0, false)


func _add_noble_l_villa(
	parent: Node3D,
	vname: String,
	base_pos: Vector3,
	wall_tex: String,
	roof_tex: String,
	yaw_deg: float,
	wing_side: float = 1.0
) -> void:
	var v := Node3D.new()
	v.name = vname
	v.position = base_pos
	v.rotation_degrees.y = yaw_deg
	parent.add_child(v)

	# Main 2-Story Wing + Perpendicular L-Wing (local +Z faces North onto Villa Lane when yaw=180)
	_box(v, "MainPlinth1F", Vector3(0.0, 1.45, -0.4), Vector3(7.6, 2.9, 5.4), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(v, "MainBody2F", Vector3(0.0, 4.30, -0.3), Vector3(7.8, 2.8, 5.6), wall_tex, (5.0 if wall_tex == "plaster_timber_cream" else 4.0), Color.WHITE, true, LAYER_SOLID)
	_box(v, "MainBelt", Vector3(0.0, 2.90, -0.3), Vector3(8.0, 0.22, 5.8), "timber_beam_dark", 2.5, Color.WHITE, false, LAYER_SOLID)
	_roof(v, "MainRoof", Vector3(0.0, 5.70, -0.3), 8.5, 6.4, 2.2, 0.0, roof_tex, 2.0, Color.WHITE, true, false, wall_tex)
	R27Props3D.add_3d_roof_dormer(v, _mats, "Dormer3D", Vector3(-wing_side * 1.4, 6.18, 1.55), 0.0, 0.96, roof_tex, wall_tex)
	_box(v, "Chimney", Vector3(-wing_side * 2.5, 7.20, -1.6), Vector3(0.75, 2.6, 0.75), "hearth_brick_stone", 2.5, Color.WHITE, false, LAYER_SOLID)
	_box(v, "ChimneyCap", Vector3(-wing_side * 2.5, 8.58, -1.6), Vector3(0.95, 0.18, 0.95), "curb_stone", 2.0, Color.WHITE, false, LAYER_SOLID)

	var lx := wing_side * 2.1
	_box(v, "WingPlinth1F", Vector3(lx, 1.40, 2.6), Vector3(3.8, 2.8, 3.6), "stone_foundation", 3.5, Color.WHITE, true, LAYER_SOLID)
	_box(v, "WingBody2F", Vector3(lx, 4.10, 2.7), Vector3(3.9, 2.6, 3.7), wall_tex, 3.5, Color.WHITE, true, LAYER_SOLID)
	_roof(v, "WingRoof", Vector3(lx, 5.40, 2.7), 4.5, 4.4, 1.85, 90.0, roof_tex, 2.0, Color.WHITE, true, false, wall_tex)

	_panel(v, "Door", Vector3(-wing_side * 1.6, 1.25, 2.34), Vector3(1.35, 2.30, 0.14), "door_oak_arched", 1.35, 2.30, Color.WHITE, 0.0, false, LAYER_SOLID)
	_panel(v, "Win1F", Vector3(lx, 1.45, 4.44), Vector3(1.55, 1.35, 0.14), "window_warm_leaded", 1.55, 1.35, Color(1.08, 1.00, 0.88), 0.28, false, LAYER_SOLID)
	_panel(v, "Win2F_Main", Vector3(-wing_side * 1.6, 4.30, 2.54), Vector3(1.50, 1.40, 0.14), "window_warm_leaded", 1.50, 1.40, Color(1.08, 1.00, 0.88), 0.30, false, LAYER_SOLID)
	_panel(v, "Win2F_Wing", Vector3(lx, 4.15, 4.58), Vector3(1.50, 1.35, 0.14), "window_warm_leaded", 1.50, 1.35, Color(1.08, 1.00, 0.88), 0.30, false, LAYER_SOLID)
	R27Props3D.add_3d_flower_box(v, _mats, "FlowerBox", Vector3(lx, 3.15, 4.78), 1.35, 0.54, 0.0, true)
	R27Props3D.add_3d_lantern(v, _mats, "VillaPorchLamp", Vector3(-wing_side * 0.65, 2.05, 2.52), 0.36, 0.44, 1.45, true)

	# Walled Rose Garden Court beside Entry
	var gx := -wing_side * 1.9
	_box(v, "GardenWallF", Vector3(gx, 0.42, 4.55), Vector3(3.6, 0.84, 0.34), "stone_foundation", 2.5, Color.WHITE, true, LAYER_SOLID)
	_box(v, "GardenWallS", Vector3(gx - wing_side * 1.65, 0.42, 3.45), Vector3(0.34, 0.84, 2.4), "stone_foundation", 2.5, Color.WHITE, true, LAYER_SOLID)
	_box(v, "GardenSoil", Vector3(gx, 0.12, 3.45), Vector3(2.8, 0.24, 1.8), "dirt_path_moss", 2.0, Color.WHITE, false, LAYER_SOLID)
	R28Trees.add_3d_shrub_flowers(v, _mats, "RoseGardenShrub", Vector3(gx, 0.24, 3.45), 0.95, Color(1.0, 0.92, 0.82))
	_record_audit("bld_" + vname.to_lower(), "building", base_pos, Vector3(8.5, 8.2, 8.6), base_pos.y, v)


func _add_curbed_flowerbed(parent: Node3D, f_name: String, center_pos: Vector3, radius_m: float = 1.85, yaw_deg: float = 0.0) -> void:
	var fb := Node3D.new()
	fb.name = f_name
	fb.position = center_pos
	fb.rotation_degrees.y = yaw_deg
	parent.add_child(fb)
	_add_mitered_arc_ring(fb, "CurbRing", Vector3.ZERO, radius_m, 0.48, 0.32, "curb_stone", 2.0, Color.WHITE, 0.0, TAU, 8, true, LAYER_SOLID, 0.0)
	_mats.add_cylinder_pillar(fb, "Soil", Vector3.ZERO, radius_m * 0.88, 0.34, "dirt_path_moss", 8, 2.0, Color.WHITE, false, LAYER_SOLID)
	R28Trees.add_3d_shrub_flowers(fb, _mats, "BloomsA", Vector3(-radius_m * 0.32, 0.34, 0.0), radius_m * 0.56, Color(1.0, 0.92, 0.82))
	R28Trees.add_3d_shrub_flowers(fb, _mats, "BloomsB", Vector3(radius_m * 0.32, 0.34, 0.0), radius_m * 0.54, Color(0.98, 0.95, 0.86))
	_record_audit("flowerbed_" + f_name.to_lower(), "prop", center_pos, Vector3(radius_m * 2.1, 1.35, radius_m * 2.1), center_pos.y, fb)


func _add_cypress_hedge(parent: Node3D, h_name: String, base_pos: Vector3, scale_m: float = 1.0) -> void:
	var cy := Node3D.new()
	cy.name = h_name
	cy.position = base_pos
	parent.add_child(cy)
	_mats.add_cylinder_pillar(cy, "Pot", Vector3.ZERO, 0.48 * scale_m, 0.44 * scale_m, "curb_stone", 8, 1.5, Color.WHITE, true, LAYER_SOLID)
	R28Trees.add_3d_cypress(cy, _mats, "Cypress3D", Vector3(0.0, 0.42 * scale_m, 0.0), scale_m * 0.78, 0.0, Color(0.96, 1.02, 0.94))
	_record_audit("cypress_" + h_name.to_lower(), "prop", base_pos, Vector3(0.96 * scale_m, 2.75 * scale_m, 0.96 * scale_m), base_pos.y, cy)


func _build_starlight_conservatory(parent: Node3D, cp: Vector3) -> void:
	# Glazed Botanical Glasshouse Conservatory at (74.0, 26.4, -26.0)
	_box(parent, "ConservatoryPlinth", cp + Vector3(0.0, 0.16, 0.0), Vector3(12.6, 0.32, 10.6), "curb_stone", 3.5, Color.WHITE, true, LAYER_WALKABLE)
	# Stone dwarf perimeter walls (leaving West entry Z in [-27.2, -24.8] & South entry X in [72.8, 75.2] open!)
	_box(parent, "ConsWallN", cp + Vector3(0.0, 0.72, -4.95), Vector3(12.2, 0.84, 0.38), "stone_foundation", 3.0, Color.WHITE, true, LAYER_SOLID)
	for sx: float in [-3.6, 3.6]:
		_box(parent, "ConsWallS_%.1f" % sx, cp + Vector3(sx, 0.72, 4.95), Vector3(4.9, 0.84, 0.38), "stone_foundation", 3.0, Color.WHITE, true, LAYER_SOLID)
	for sz: float in [-3.1, 3.1]:
		_box(parent, "ConsWallW_%.1f" % sz, cp + Vector3(-5.95, 0.72, sz), Vector3(0.38, 0.84, 3.8), "stone_foundation", 3.0, Color.WHITE, true, LAYER_SOLID)
	_box(parent, "ConsWallE", cp + Vector3(5.95, 0.72, 0.0), Vector3(0.38, 0.84, 10.2), "stone_foundation", 3.0, Color.WHITE, true, LAYER_SOLID)

	# Wrought-Iron Posts & Glazed Window Bays
	for px: float in [-5.95, -2.0, 2.0, 5.95]:
		for pz: float in [-4.95, 4.95]:
			_box(parent, "ConsMullionNS_%.1f_%.1f" % [px, pz], cp + Vector3(px, 2.05, pz), Vector3(0.24, 3.45, 0.24), "timber_beam_dark", 2.0, Color(0.28, 0.32, 0.36), true, LAYER_SOLID)
	for pz: float in [-1.6, 1.6]:
		for px: float in [-5.95, 5.95]:
			_box(parent, "ConsMullionEW_%.1f_%.1f" % [px, pz], cp + Vector3(px, 2.05, pz), Vector3(0.24, 3.45, 0.24), "timber_beam_dark", 2.0, Color(0.28, 0.32, 0.36), true, LAYER_SOLID)
	_box(parent, "ConsEaveRimN", cp + Vector3(0.0, 3.72, -4.95), Vector3(12.3, 0.24, 0.34), "timber_beam_dark", 2.5, Color(0.28, 0.32, 0.36), true, LAYER_SOLID)
	_box(parent, "ConsEaveRimS", cp + Vector3(0.0, 3.72, 4.95), Vector3(12.3, 0.24, 0.34), "timber_beam_dark", 2.5, Color(0.28, 0.32, 0.36), true, LAYER_SOLID)
	_box(parent, "ConsEaveRimW", cp + Vector3(-5.95, 3.72, 0.0), Vector3(0.34, 0.24, 10.2), "timber_beam_dark", 2.5, Color(0.28, 0.32, 0.36), true, LAYER_SOLID)
	_box(parent, "ConsEaveRimE", cp + Vector3(5.95, 3.72, 0.0), Vector3(0.34, 0.24, 10.2), "timber_beam_dark", 2.5, Color(0.28, 0.32, 0.36), true, LAYER_SOLID)

	# Glazed Window Panels along Walls + Solid Wall Colliders (West Z[-1.2,1.2] & South X[-1.2,1.2] doors open!)
	for gx: float in [-3.95, 0.0, 3.95]:
		_panel(parent, "ConsGlassN_%.1f" % gx, cp + Vector3(gx, 2.36, -4.95), Vector3(3.65, 2.45, 0.14), "window_warm_leaded", 3.65, 2.45, Color(0.84, 1.04, 1.06), 0.22, true, LAYER_SOLID)
	for gx: float in [-3.95, 3.95]:
		_panel(parent, "ConsGlassS_%.1f" % gx, cp + Vector3(gx, 2.36, 4.95), Vector3(3.65, 2.45, 0.14), "window_warm_leaded", 3.65, 2.45, Color(0.84, 1.04, 1.06), 0.22, true, LAYER_SOLID)
	for gz: float in [-3.2, 3.2]:
		_panel(parent, "ConsGlassW_%.1f" % gz, cp + Vector3(-5.95, 2.36, gz), Vector3(0.14, 2.45, 3.0), "window_warm_leaded", 3.0, 2.45, Color(0.84, 1.04, 1.06), 0.22, true, LAYER_SOLID)
	for gz: float in [-3.2, 0.0, 3.2]:
		_panel(parent, "ConsGlassE_%.1f" % gz, cp + Vector3(5.95, 2.36, gz), Vector3(0.14, 2.45, 3.0), "window_warm_leaded", 3.0, 2.45, Color(0.84, 1.04, 1.06), 0.22, true, LAYER_SOLID)
	_mats.add_world_collider_box(parent, "ConsFullWallN_Col", cp + Vector3(0.0, 2.0, -4.95), Vector3(12.2, 3.4, 0.36), 0.0, LAYER_SOLID)
	_mats.add_world_collider_box(parent, "ConsFullWallE_Col", cp + Vector3(5.95, 2.0, 0.0), Vector3(0.36, 3.4, 10.2), 0.0, LAYER_SOLID)
	for sx: float in [-3.6, 3.6]:
		_mats.add_world_collider_box(parent, "ConsFullWallS_%.1f_Col" % sx, cp + Vector3(sx, 2.0, 4.95), Vector3(4.9, 3.4, 0.36), 0.0, LAYER_SOLID)
	for sz: float in [-3.1, 3.1]:
		_mats.add_world_collider_box(parent, "ConsFullWallW_%.1f_Col" % sz, cp + Vector3(-5.95, 2.0, sz), Vector3(0.36, 3.4, 3.8), 0.0, LAYER_SOLID)
	# Solid roof/dome perimeter colliders
	_mats.add_world_collider_box(parent, "ConsDomeRimN_Col", cp + Vector3(0.0, 4.85, -4.55), Vector3(11.8, 2.2, 0.85), 0.0, LAYER_SOLID)
	_mats.add_world_collider_box(parent, "ConsDomeRimS_Col", cp + Vector3(0.0, 4.85, 4.55), Vector3(11.8, 2.2, 0.85), 0.0, LAYER_SOLID)
	_mats.add_world_collider_box(parent, "ConsDomeRimW_Col", cp + Vector3(-5.55, 4.85, 0.0), Vector3(0.85, 2.2, 9.2), 0.0, LAYER_SOLID)
	_mats.add_world_collider_box(parent, "ConsDomeRimE_Col", cp + Vector3(5.55, 4.85, 0.0), Vector3(0.85, 2.2, 9.2), 0.0, LAYER_SOLID)

	# Sculpted Blender conservatory_dome.glb (or iron-ribbed glazed barrel vault fallback)
	var dome_glb := "res://assets/round28_expanded_city/meshes/conservatory_dome.glb"
	if ResourceLoader.exists(dome_glb):
		var glass_ov := {
			"mat_conservatory_iron": _mats.get_world_mat("timber_beam_dark", Vector2.ONE, Color(0.28, 0.32, 0.36), false, true),
			"mat_conservatory_glass": _mats.get_world_mat("window_warm_leaded", Vector2.ONE, Color(0.86, 1.06, 1.08), false, true),
		}
		_mats.add_r27_glb_instance(parent, "ConservatoryDomeGLB", dome_glb, cp + Vector3(0.0, 3.75, 0.0), Vector3.ONE, 0.0, glass_ov, true, true)
	else:
		_roof(parent, "ConservatoryVaultRoof", cp + Vector3(0.0, 3.80, 0.0), 12.6, 10.6, 3.4, 0.0, "window_warm_leaded", 2.5, Color(0.84, 1.06, 1.10), true, false, "timber_beam_dark")
		_mats.add_cylinder_pillar(parent, "ConservatoryCupola", cp + Vector3(0.0, 6.45, 0.0), 2.1, 1.8, "window_warm_leaded", 12, 2.0, Color(0.92, 1.12, 1.12), false, LAYER_SOLID)
		R27Props3D.add_3d_conical_turret(parent, _mats, "ConservatoryCupolaCap", cp + Vector3(0.0, 8.20, 0.0), Vector3(0.88, 0.72, 0.88), 15.0, "roof_slate_blue", Color(0.88, 0.96, 1.0))

	# Lush Botanical Conservatory Interior Planters & Lanterns
	_add_curbed_flowerbed(parent, "ConsInteriorCenterBed", cp + Vector3(0.0, 0.32, 0.0), 1.65, 22.5)
	_mats.add_cylinder_pillar(parent, "ConsCenterUrnPedestal", cp + Vector3(0.0, 0.32, 0.0), 0.52, 1.15, "curb_stone", 8, 2.0, Color.WHITE, true, LAYER_SOLID)
	for ipos: Vector3 in [Vector3(-3.8, 0.32, -2.8), Vector3(3.8, 0.32, -2.8), Vector3(3.8, 0.32, 2.8)]:
		R27Props3D.add_3d_potted_plant(parent, _mats, "ConsPalm_%.1f_%.1f" % [ipos.x, ipos.z], cp + ipos, 1.25, ipos.x * 12.0)
	R27Props3D.add_3d_lantern(parent, _mats, "ConsPortalLampW", cp + Vector3(-6.22, 2.75, 0.0), 0.38, 0.46, 1.50, true)
	R27Props3D.add_3d_lantern(parent, _mats, "ConsPortalLampS", cp + Vector3(0.0, 2.75, 5.22), 0.38, 0.46, 1.50, true)
	var c_light := OmniLight3D.new()
	c_light.name = "ConservatoryWarmGlow"
	c_light.position = cp + Vector3(0.0, 4.10, 0.0)
	c_light.light_color = Color("#FFE0A2")
	c_light.light_energy = 2.25
	c_light.omni_range = 14.0
	c_light.shadow_enabled = false
	parent.add_child(c_light)
	_lantern_lights.append({"light": c_light, "base_energy": 2.25, "phase": 0.9})
	_record_audit("landmark_starlight_conservatory", "building", cp, Vector3(12.6, 11.2, 10.6), cp.y, parent)


func _add_retaining_arch_buttress(parent: Node3D, b_name: String, base_pos: Vector3, scale_v: Vector3, yaw_deg: float) -> void:
	var b_glb := "res://assets/round28_expanded_city/meshes/arch_buttress_stone.glb"
	if ResourceLoader.exists(b_glb):
		var ov := {"mat_buttress_stone": _mats.get_world_mat("stone_foundation", Vector2.ONE, Color(0.95, 0.92, 0.88), true, true)}
		_mats.add_r27_glb_instance(parent, b_name, b_glb, base_pos, scale_v, yaw_deg, ov, true, true)
		var col_root := Node3D.new()
		col_root.name = b_name + "_ColGroup"
		col_root.position = base_pos
		col_root.rotation_degrees.y = yaw_deg
		parent.add_child(col_root)
		var sx := scale_v.x
		var sy := scale_v.y
		var sz := scale_v.z
		_mats.add_world_collider_box(col_root, "PilasterL_Col", Vector3(-4.65 * sx, 7.1 * sy, 2.55 * sz), Vector3(2.5 * sx, 14.2 * sy, 4.9 * sz), 0.0, LAYER_SOLID)
		_mats.add_world_collider_box(col_root, "PilasterR_Col", Vector3(4.65 * sx, 7.1 * sy, 2.55 * sz), Vector3(2.5 * sx, 14.2 * sy, 4.9 * sz), 0.0, LAYER_SOLID)
		_mats.add_world_collider_box(col_root, "Crown_Col", Vector3(0.0, 12.4 * sy, 2.55 * sz), Vector3(11.8 * sx, 4.1 * sy, 4.9 * sz), 0.0, LAYER_SOLID)
		_mats.add_world_collider_box(col_root, "ArchBack_Col", Vector3(0.0, 6.2 * sy, 0.90 * sz), Vector3(11.6 * sx, 12.4 * sy, 1.8 * sz), 0.0, LAYER_SOLID)
	else:
		var bn := Node3D.new()
		bn.name = b_name
		bn.position = base_pos
		bn.rotation_degrees.y = yaw_deg
		bn.scale = scale_v
		parent.add_child(bn)
		for px: float in [-4.6, 4.6]:
			_box(bn, "Pilaster_%.1f" % px, Vector3(px, 7.1, 2.0), Vector3(2.2, 14.2, 3.8), "stone_foundation", 4.0, Color(0.95, 0.92, 0.88), false, LAYER_SOLID)
		_box(bn, "ArchCrown", Vector3(0.0, 12.6, 2.0), Vector3(11.6, 2.8, 3.8), "stone_foundation", 4.0, Color(0.95, 0.92, 0.88), false, LAYER_SOLID)
		_box(bn, "CorbelCornice", Vector3(0.0, 14.1, 2.2), Vector3(12.2, 0.65, 4.4), "curb_stone", 3.0, Color.WHITE, false, LAYER_SOLID)


# ---------------------------------------------------------------------------
# 5. East Starlight Botanical Park (Y = +26.4m, X in [+30, +88], Z in [-44, -8])
#    Relocated StarlightAlchemyTower (58, 26.4, -30) + Botanical Conservatory (74, 26.4, -26)!
# ---------------------------------------------------------------------------
func _build_east_starlight_botanical_park() -> void:
	var g := _make_group("Tier2_EastStarlightBotanicalPark")
	var py := PLAZA_Y

	# Main Park Deck (Y_top = 26.4m) split cleanly around 8.0m StarlightGardenSteps (X in [44,52], Z in [-10,-8])
	_box(g, "StarlightParkDeck_N", Vector3(59.0, py - 1.20, -27.0), Vector3(58.0, 2.40, 34.0), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "StarlightParkDeck_SW", Vector3(37.0, py - 1.20, -9.0), Vector3(14.0, 2.40, 2.0), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "StarlightParkDeck_SE", Vector3(70.0, py - 1.20, -9.0), Vector3(36.0, 2.40, 2.0), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "StarlightParkCliffCore", Vector3(59.0, 17.45, -26.0), Vector3(55.6, 11.3, 33.8), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)

	# Flagstone Garden Courts & Cobble Promenades (bare lawns replaced by sculpted curbed beds & Conservatory!)
	_box(g, "StarlightPromenadeEW", Vector3(59.0, py + 0.014, -14.5), Vector3(58.0, 0.028, 5.2), "cobble_street", 4.0, Color(0.95, 0.92, 0.86), false, LAYER_WALKABLE)
	_box(g, "StarlightTowerPlazaRing", Vector3(58.0, py + 0.014, -30.0), Vector3(13.0, 0.028, 13.0), "cobble_street", 4.0, Color(0.96, 0.93, 0.88), false, LAYER_WALKABLE)

	# Relocated Iconic Starlight / Alchemy Tower at (58.0, 26.4, -30.0)
	var tp := Vector3(58.0, py, -30.0)
	_mats.add_cylinder_pillar(g, "StarlightPlinth", tp, 2.75, 1.15, "curb_stone", 12, 3.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "StarlightStoneBase", tp + Vector3(0.0, 1.15, 0.0), 2.42, 4.65, "stone_foundation", 12, 3.5, Color.WHITE, true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "StarlightBeltCourse", tp + Vector3(0.0, 5.80, 0.0), 2.54, 0.32, "curb_stone", 12, 2.5, Color(0.95, 0.93, 0.90), false, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "StarlightMidShaft", tp + Vector3(0.0, 6.12, 0.0), 2.15, 5.10, "plaster_timber_cream", 12, 4.8, Color.WHITE, true, LAYER_SOLID)
	for ri in range(6):
		var ra := float(ri) * TAU / 6.0
		var rpos := tp + Vector3(cos(ra) * 2.16, 8.67, sin(ra) * 2.16)
		_add_xform_box(g, "StarlightRib_%d" % ri, rpos, Vector3(0.0, rad_to_deg(-ra), 0.0), Vector3(0.24, 5.10, 0.24), "timber_beam_dark", 2.0)

	_mats.add_cylinder_pillar(g, "StarlightGalleryCorbel", tp + Vector3(0.0, 11.12, 0.0), 2.48, 0.34, "timber_beam_dark", 12, 2.5, Color.WHITE, false, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "StarlightObservatoryDrum", tp + Vector3(0.0, 11.46, 0.0), 2.38, 2.12, "plaster_sage_trim", 12, 3.0, Color.WHITE, true, LAYER_SOLID)
	R27Props3D.add_3d_conical_turret(
		g, _mats, "StarlightTowerSpire",
		tp + Vector3(0.0, 13.45, 0.0), Vector3(1.18, 1.44, 1.18), 15.0,
		"roof_slate_blue", Color(0.92, 0.96, 1.0)
	)
	_panel(g, "StarlightTowerDoor", tp + Vector3(0.0, 1.35, 2.36), Vector3(1.35, 2.55, 0.16), "door_oak_arched", 1.35, 2.55, Color.WHITE, 0.0, true, LAYER_SOLID)
	for wi in range(4):
		var wa := float(wi) * TAU / 4.0 + 0.35
		var mid_p := tp + Vector3(cos(wa) * 2.16, 8.6, sin(wa) * 2.16)
		_add_xform_box(g, "StarlightMidWin_%d" % wi, mid_p, Vector3(0.0, rad_to_deg(-wa), 0.0), Vector3(0.18, 1.55, 0.92), "window_warm_leaded", 1.0, Color(1.10, 1.02, 0.86), false)
	for oi in range(8):
		var oa := float(oi) * TAU / 8.0
		var obs_p := tp + Vector3(cos(oa) * 2.40, 12.50, sin(oa) * 2.40)
		var obs_m := _panel(g, "StarlightObsGlow_%d" % oi, obs_p, Vector3(0.18, 1.18, 0.72), "window_warm_leaded", 0.72, 1.18, Color(1.12, 1.04, 0.82), 0.42, false, LAYER_SOLID)
		obs_m.rotation_degrees.y = rad_to_deg(-oa)

	R27Props3D.add_3d_lantern(g, _mats, "StarlightPorchLantern", tp + Vector3(0.0, 2.55, 2.68), 0.44, 0.54, 1.55, true)
	var sl_light := OmniLight3D.new()
	sl_light.name = "StarlightTowerWarmBeacon"
	sl_light.position = tp + Vector3(0.0, 12.6, 2.2)
	sl_light.light_color = Color("#FFD488")
	sl_light.light_energy = 1.65
	sl_light.omni_range = 14.0
	sl_light.shadow_enabled = false
	g.add_child(sl_light)
	_lantern_lights.append({"light": sl_light, "base_energy": 1.65, "phase": 2.3})
	_record_audit("landmark_starlight_tower", "building", tp, Vector3(5.2, 19.5, 5.2), py, g)

	# Glazed Botanical Glasshouse Conservatory at (74.0, 26.4, -26.0)
	_build_starlight_conservatory(g, Vector3(74.0, py, -26.0))

	# Stone Colonnade Pergola (X in [36, 52], Z = -38.0)
	for px: float in [36.0, 40.0, 44.0, 48.0, 52.0]:
		for pz: float in [-39.6, -36.4]:
			_mats.add_cylinder_pillar(g, "PergolaCol_%.0f_%.1f" % [px, pz], Vector3(px, py, pz), 0.22, 3.25, "stone_foundation", 8, 2.5, Color.WHITE, true, LAYER_SOLID)
		_box(g, "PergolaRafter_%.0f" % px, Vector3(px, py + 3.36, -38.0), Vector3(0.24, 0.24, 4.2), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)
	for bz: float in [-39.6, -36.4]:
		_box(g, "PergolaBeam_%.1f" % bz, Vector3(44.0, py + 3.22, bz), Vector3(17.2, 0.24, 0.26), "timber_beam_dark", 3.0, Color.WHITE, false, LAYER_SOLID)
	_add_bench(g, "PergolaBenchW", Vector3(40.0, py, -38.0), 0.0, 2.0)
	_add_bench(g, "PergolaBenchE", Vector3(48.0, py, -38.0), 0.0, 2.0)

	# 3 Raised Botanical Terraces + 6 Stone-Curbed Octagonal Flowerbeds + 8 Clipped Cypress Hedges
	var terr_specs := [
		[Vector3(41.5, py, -23.5), 5.0, 2.8],
		[Vector3(41.5, py, -31.0), 5.0, 2.8],
		[Vector3(74.0, py, -37.5), 5.2, 2.8],
	]
	for ti in range(terr_specs.size()):
		var ta := terr_specs[ti] as Array
		var tc := ta[0] as Vector3
		var tw := float(ta[1])
		var td := float(ta[2])
		_box(g, "BotanicalTerrace_%d" % ti, tc + Vector3(0.0, 0.24, 0.0), Vector3(tw, 0.48, td), "stone_foundation", 2.5, Color.WHITE, true, LAYER_SOLID)
		_box(g, "BotanicalSoil_%d" % ti, tc + Vector3(0.0, 0.49, 0.0), Vector3(tw - 0.36, 0.04, td - 0.36), "dirt_path_moss", 2.0, Color.WHITE, false, LAYER_SOLID)
		R28Trees.add_3d_shrub_flowers(g, _mats, "BotanicalShrubL_%d" % ti, tc + Vector3(-1.30, 0.48, 0.0), 0.85, Color(1.0, 0.92, 0.80))
		R28Trees.add_3d_shrub_flowers(g, _mats, "BotanicalShrubR_%d" % ti, tc + Vector3(1.30, 0.48, 0.0), 0.85, Color(0.98, 0.94, 0.84))
		_record_audit("botanical_terrace_%d" % ti, "prop", tc, Vector3(tw, 1.35, td), py, g)

	for cbi in range(6):
		var cbp := [
			Vector3(38.0, py, -18.8), Vector3(45.5, py, -18.8),
			Vector3(36.0, py, -27.5), Vector3(64.5, py, -18.8),
			Vector3(83.2, py, -21.5), Vector3(64.5, py, -38.0),
		][cbi] as Vector3
		_add_curbed_flowerbed(g, "ParkBed_%d" % cbi, cbp, 1.75, float(cbi) * 22.5)

	for chi in range(8):
		var chp := [
			Vector3(34.5, py, -19.0), Vector3(48.5, py, -19.0),
			Vector3(64.8, py, -24.0), Vector3(64.8, py, -28.0),
			Vector3(69.5, py, -19.2), Vector3(78.5, py, -19.2),
			Vector3(39.4, py, -10.0), Vector3(57.2, py, -10.0),
		][chi] as Vector3
		_add_cypress_hedge(g, "ParkCypress_%d" % chi, chp, 0.95)

	# 2 Floral Stone Garden Arches & 2 Brass Starlight Telescopes
	for gar_p: Vector3 in [Vector3(41.5, py, -18.2), Vector3(67.2, py, -18.2)]:
		_mats.add_arch_opening(g, "ParkFloralArch_%.0f" % gar_p.x, gar_p, 3.4, 3.6, 0.75, 90.0, "stone_foundation", "timber_beam_dark", 2.5, true)
		R27Props3D.add_3d_windbell_arch_garland(g, _mats, "ParkFloralGarland_%.0f" % gar_p.x, gar_p + Vector3(0.0, 2.45, 0.0), 3.0, 0.95, 90.0)
	for st_i in range(2):
		var st_p := [Vector3(45.0, py, -20.5), Vector3(67.0, py, -10.5)][st_i] as Vector3
		_mats.add_cylinder_pillar(g, "ParkStarTelPost_%d" % st_i, st_p, 0.14, 1.32, "stone_foundation", 8, 1.5, Color.WHITE, true, LAYER_SOLID)
		_add_xform_box(g, "ParkStarTelScope_%d" % st_i, st_p + Vector3(0.0, 1.42, 0.16), Vector3(-24.0, 20.0, 0.0), Vector3(0.18, 0.18, 0.84), "wood_oak_furniture", 0.8, Color(1.26, 1.02, 0.48))
		_record_audit("prop_park_telescope_%d" % st_i, "prop", st_p, Vector3(0.6, 1.6, 0.6), py, g)

	# Organic Oaks & Alpine Pines (clear of Conservatory, Guild Courtyard & East Amphitheater Avenue Z in [-20, -11]!)
	_add_oak_tree(g, "ParkOak_SW", Vector3(35.5, py, -10.5), 1.04, 15.0)
	_add_oak_tree(g, "ParkOak_E1", Vector3(62.5, py, -10.8), 1.04, 42.0)
	_add_oak_tree(g, "ParkOak_E2", Vector3(83.8, py, -34.5), 1.02, -30.0)
	_add_oak_tree(g, "ParkOak_NW", Vector3(47.5, py, -31.5), 0.98, 70.0)
	_add_pine_tree(g, "ParkPine_NE", Vector3(84.0, py, -40.5), 1.15, 20.0, false)
	_add_pine_tree(g, "ParkPine_E", Vector3(84.0, py, -10.5), 1.06, -40.0, true)
	_add_pine_tree(g, "ParkPine_NMid", Vector3(69.5, py, -40.5), 1.10, 52.0, false)
	_add_pine_tree(g, "ParkPine_NW", Vector3(33.5, py, -40.0), 1.02, -16.0, true)

	# Scenic Benches & Garden Lanterns (every lamp >= 3.8m clear of all trees/cypresses!)
	_add_bench(g, "ParkBench_TowerW", Vector3(51.5, py, -23.0), 90.0, 1.85)
	_add_bench(g, "ParkBench_TowerE", Vector3(63.8, py, -23.0), -90.0, 1.85)
	for lpi in range(6):
		var lpos := [
			Vector3(32.5, py, -14.8), Vector3(43.2, py, -10.5),
			Vector3(52.8, py, -10.5), Vector3(54.0, py, -22.5),
			Vector3(65.8, py, -32.2), Vector3(77.5, py, -11.2),
		][lpi] as Vector3
		_add_streetlamp(g, "ParkLamp_%d" % lpi, lpos, 1.65, 9.8, float(lpi) * 0.7)

	# Broad 8.0m-wide Grand Garden Steps (X in [44, 52], Z in [-10, -5], Y: 26.4 -> 24.0)
	_stair(g, "StarlightGardenSteps", Vector3(48.0, MARKET_Y, -5.0), Vector3(48.0, py - 0.015, -10.0), 8.0, 8, "plaza_flagstone", "stone_foundation", 4.0, true)
	for sx: float in [43.65, 52.35]:
		_box(g, "GardenStepCheek_%.1f" % sx, Vector3(sx, MARKET_Y + 1.45, -7.5), Vector3(0.68, 2.9, 5.2), "stone_foundation", 3.5, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)

	# Stepped Stone Retaining Walls along Z in [-8.0, -6.0] (Y_top=26.36 < 26.40 -> zero Z-fighting!)
	_box(g, "StarlightRetain_W1", Vector3(32.0, MARKET_Y + 1.18, -7.0), Vector3(4.0, 2.36, 2.0), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "StarlightRetain_W2", Vector3(41.2, MARKET_Y + 1.18, -7.0), Vector3(5.6, 2.36, 2.0), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "StarlightRetain_E", Vector3(70.0, MARKET_Y + 1.18, -7.0), Vector3(36.0, 2.36, 2.0), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "SpringGrottoBridgeLintel", Vector3(36.2, MARKET_Y + 1.78, -7.0), Vector3(4.8, 1.16, 2.0), "stone_foundation", 3.5, Color.WHITE, true, LAYER_SOLID)


# ---------------------------------------------------------------------------
# 6. NEW East Artisan Row (Y = +24.0m, X in [+30, +88], Z in [-6, +24])
#    Flush Spring Canal Bridges + 3 Roomy Craft Courtyards + Waterfall Overlook
#    + Seamless East Switchback Stair Join at (72.0, 24.0, 22.0)!
# ---------------------------------------------------------------------------
func _build_east_artisan_row() -> void:
	var g := _make_group("Tier2_EastArtisanRow")
	var y := MARKET_Y

	# Unified walkable cobblestone terrace (NO rectangular water cutout!) notched cleanly around East Stair [69,75]
	_box(g, "EastArtisanDeck_Main", Vector3(59.0, y - 0.50, 8.0), Vector3(58.0, 1.00, 28.0), "cobble_street", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "EastArtisanDeck_SouthWingW", Vector3(49.5, y - 0.50, 23.0), Vector3(39.0, 1.00, 2.0), "cobble_street", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "EastArtisanDeck_SouthWingE", Vector3(81.5, y - 0.50, 23.0), Vector3(13.0, 1.00, 2.0), "cobble_street", 4.0, Color.WHITE, true, LAYER_WALKABLE)

	# Segmented stone culvert runners + Main Flagstone Walkways (0 overlap, >= 0.028m top separation)
	_box(g, "SpringCulvertStrip_N", Vector3(36.2, y + 0.015, -0.675), Vector3(2.2, 0.030, 10.25), "water_stone_moss", 3.5, Color(0.86, 0.90, 0.88), false, LAYER_WALKABLE)
	_box(g, "SpringCulvertStrip_Mid", Vector3(36.2, y + 0.015, 9.825), Vector3(2.2, 0.030, 1.55), "water_stone_moss", 3.5, Color(0.86, 0.90, 0.88), false, LAYER_WALKABLE)
	_box(g, "SpringCulvertStrip_S", Vector3(36.2, y + 0.015, 19.075), Vector3(2.2, 0.030, 8.95), "water_stone_moss", 3.5, Color(0.86, 0.90, 0.88), false, LAYER_WALKABLE)
	# Crisp non-overlapping stone curb cheeks flanking the culvert & meeting the octagonal fountain basin cleanly
	for side_sgn: float in [-1.0, 1.0]:
		var cx_c := 36.2 + side_sgn * 1.24
		var ctag := "W" if side_sgn < 0.0 else "E"
		_box(g, "SpringCulvertCurbN_%s" % ctag, Vector3(cx_c, y + 0.038, -0.69), Vector3(0.24, 0.076, 10.22), "curb_stone", 2.5, Color.WHITE, false, LAYER_WALKABLE)
		_box(g, "SpringCulvertCurbMid_%s" % ctag, Vector3(cx_c, y + 0.038, 9.82), Vector3(0.24, 0.076, 1.48), "curb_stone", 2.5, Color.WHITE, false, LAYER_WALKABLE)
		_box(g, "SpringCulvertCurbS_%s" % ctag, Vector3(cx_c, y + 0.038, 19.08), Vector3(0.24, 0.076, 8.88), "curb_stone", 2.5, Color.WHITE, false, LAYER_WALKABLE)
	_box(g, "EastArtisanMainRunner", Vector3(59.0, y + 0.014, 6.75), Vector3(58.0, 0.028, 4.6), "plaza_flagstone", 4.0, Color(0.92, 0.88, 0.82), false, LAYER_WALKABLE)
	_box(g, "EastArtisanStairRunner", Vector3(72.0, y + 0.014, 15.525), Vector3(5.6, 0.028, 12.95), "plaza_flagstone", 4.0, Color(0.92, 0.88, 0.82), false, LAYER_WALKABLE)

	# Recessed Solid Cliff Backing under East Artisan Row (strictly Z <= 21.0 around stair notch, Y_top <= 23.0m, Y_bot = 12.2m!)
	_box(g, "EastArtisanCliffCore_W", Vector3(32.1, 17.6, 8.0), Vector3(3.6, 10.8, 25.0), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "EastArtisanCliffCore_M", Vector3(52.5, 17.6, 7.0), Vector3(27.0, 10.8, 25.0), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "EastArtisanCliffCore_Notch", Vector3(71.75, 17.6, 6.2), Vector3(10.5, 10.8, 22.8), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "EastArtisanCliffCore_E", Vector3(83.25, 17.6, 7.0), Vector3(11.5, 10.8, 25.0), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)

	# --- Proper Stone-Curbed Octagonal Artisan Spring Fountain at (36.8, 24.0, 12.6) (replaces square water cutout!) ---
	var sfc := Vector3(36.8, y, 12.6)
	_add_mitered_arc_ring(g, "ArtisanFountainRim", sfc, 1.98, 0.64, 0.36, "stone_foundation", 2.0, Color.WHITE, 0.0, TAU, 8, true, LAYER_SOLID, 0.0)
	_mats.add_cylinder_pillar(g, "ArtisanFountainSpout", sfc, 0.54, 1.35, "stone_foundation", 8, 1.8, Color.WHITE, true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "ArtisanFountainCap", sfc + Vector3(0.0, 1.35, 0.0), 0.72, 0.18, "curb_stone", 8, 1.5, Color.WHITE, false, LAYER_SOLID)
	_add_water_disc(g, "ArtisanFountainWater", sfc + Vector3(0.0, 0.48, 0.0), 1.62, 16, true, Vector2(0.0, 1.0), 22.0, 0.12, 0.94)
	_record_audit("prop_east_artisan_spring_fountain", "prop", sfc, Vector3(4.2, 1.6, 4.2), y, g)

	# --- CRAFT COURTYARD 1: Blacksmith Foundry Yard (46, 24, 6) ---
	var fp := Vector3(46.0, y, 3.6)
	_box(g, "FoundryPavilionDeck", fp + Vector3(0.0, 0.028, 0.0), Vector3(7.4, 0.056, 4.6), "plaza_flagstone", 3.0, Color(0.86, 0.82, 0.78), false, LAYER_WALKABLE)
	_box(g, "FoundryForgeBase", fp + Vector3(-1.4, 0.75, -0.8), Vector3(2.2, 1.5, 1.8), "hearth_brick_stone", 2.5, Color.WHITE, true, LAYER_SOLID)
	_box(g, "FoundryForgeChimney", fp + Vector3(-1.4, 3.80, -0.8), Vector3(1.2, 4.8, 1.2), "hearth_brick_stone", 3.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "FoundryChimneyCap", fp + Vector3(-1.4, 6.30, -0.8), Vector3(1.5, 0.24, 1.5), "curb_stone", 2.0, Color.WHITE, false, LAYER_SOLID)
	_panel(g, "FoundryGlowEmbers", fp + Vector3(-1.4, 0.95, 0.14), Vector3(1.15, 0.62, 0.18), "hearth_brick_stone", 1.15, 0.62, Color(1.25, 0.68, 0.28), 1.45, false, LAYER_SOLID)
	var f_light := OmniLight3D.new()
	f_light.name = "FoundryForgeOmni"
	f_light.position = fp + Vector3(-1.2, 1.35, 1.2)
	f_light.light_color = Color("#FF8E3C")
	f_light.light_energy = 1.85
	f_light.omni_range = 8.5
	f_light.shadow_enabled = false
	g.add_child(f_light)
	_lantern_lights.append({"light": f_light, "base_energy": 1.85, "phase": 0.5})
	for px: float in [-3.4, 3.4]:
		for pz: float in [-2.0, 2.0]:
			_box(g, "FoundryPost_%.1f_%.1f" % [px, pz], fp + Vector3(px, 1.8, pz), Vector3(0.24, 3.6, 0.24), "timber_beam_dark", 2.0, Color.WHITE, true, LAYER_SOLID)
	_roof(g, "FoundryShedRoof", fp + Vector3(0.4, 3.6, 0.0), 7.6, 5.0, 1.8, 0.0, "roof_terracotta", 2.0, Color.WHITE, true, false, "timber_beam_dark")
	_box(g, "FoundryAnvilStand", Vector3(46.2, y + 0.34, 5.9), Vector3(0.62, 0.68, 0.62), "wood_oak_furniture", 1.8, Color.WHITE, true, LAYER_SOLID)
	_box(g, "FoundryAnvilHorn", Vector3(46.2, y + 0.80, 5.9), Vector3(0.84, 0.26, 0.44), "curb_stone", 1.2, Color(0.48, 0.52, 0.58), true, LAYER_SOLID)
	_box(g, "FoundryWeaponRack", Vector3(48.8, y + 1.05, 5.2), Vector3(1.8, 2.1, 0.55), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
	R27Props3D.add_3d_wall_shield(g, _mats, "FoundryShield", Vector3(48.8, y + 1.55, 5.52), 0.95, 1.05, 0.0)
	_record_audit("craft_blacksmith_foundry", "building", fp, Vector3(7.6, 6.4, 5.0), y, g)

	# --- CRAFT COURTYARD 2: Weaver & Dye Courtyard (64, 24, 4) ---
	_add_euro_townhouse(g, "WeaverWorkshopHouse", Vector3(65.0, y, 0.2), Vector3(7.4, 5.4, 6.0), "plaster_sage_trim", "roof_slate_blue", 0.0, true, false)
	var dye_tints := [Color(0.84, 0.28, 0.26), Color(0.26, 0.46, 0.80), Color(0.92, 0.72, 0.26), Color(0.32, 0.68, 0.44)]
	for di in range(4):
		var vp := Vector3(61.5 + float(di % 2) * 1.65, y, 5.0 + float(di / 2) * 1.65)
		_mats.add_cylinder_pillar(g, "DyeVatWall_%d" % di, vp, 0.52, 0.74, "wood_oak_furniture", 8, 1.5, Color.WHITE, true, LAYER_SOLID)
		_mats.add_cylinder_pillar(g, "DyeVatLiquid_%d" % di, vp + Vector3(0.0, 0.58, 0.0), 0.42, 0.14, "plaster_timber_cream", 8, 1.0, dye_tints[di], false, LAYER_SOLID)
	for rx: float in [66.2, 69.2]:
		_box(g, "ClothRackPost_%.1f" % rx, Vector3(rx, y + 1.35, 6.2), Vector3(0.16, 2.7, 0.16), "timber_beam_dark", 2.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "ClothRackBeam", Vector3(67.7, y + 2.62, 6.2), Vector3(3.3, 0.14, 0.14), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)
	var cloth_styles: Array[String] = ["crimson_gold", "teal_festival", "chapel_blue"]
	for ci in range(3):
		var cstyle: String = cloth_styles[ci]
		R27Props3D.add_3d_pennant_banner(g, _mats, "WeaverCloth_%.1f" % float(ci), Vector3(66.8 + float(ci) * 0.9, y + 1.05, 6.22), 0.72, 1.45, 0.0, cstyle, true)
	_record_audit("craft_weaver_courtyard", "prop", Vector3(62.5, y, 5.8), Vector3(3.0, 2.6, 3.0), y, g)

	# --- CRAFT COURTYARD 3: Carpenter Workshop (46, 24, 16) ---
	var cp := Vector3(45.5, y, 17.5)
	_box(g, "CarpenterShedBack", cp + Vector3(0.0, 1.5, 2.0), Vector3(7.2, 3.0, 0.42), "plaster_timber_cream", 5.0, Color.WHITE, true, LAYER_SOLID)
	for px: float in [-3.4, 3.4]:
		for pz: float in [-1.8, 1.8]:
			_box(g, "CarpenterPost_%.1f_%.1f" % [px, pz], cp + Vector3(px, 1.5, pz), Vector3(0.22, 3.0, 0.22), "timber_beam_dark", 2.0, Color.WHITE, true, LAYER_SOLID)
	_roof(g, "CarpenterRoof", cp + Vector3(0.0, 3.0, 0.1), 8.0, 4.6, 1.7, 0.0, "roof_terracotta", 2.0, Color.WHITE, true, false, "plaster_timber_cream")
	R27Props3D.add_3d_roof_dormer(g, _mats, "CarpenterDormer", cp + Vector3(0.0, 3.35, -1.0), 180.0, 0.92, "roof_terracotta", "plaster_timber_cream")
	_box(g, "CarpenterWorkbench", Vector3(45.5, y + 0.44, 15.8), Vector3(2.8, 0.88, 1.05), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "CarpenterLumberStackA", Vector3(50.5, y + 0.36, 17.2), Vector3(2.6, 0.72, 1.4), "wood_planks_oak", 2.2, Color.WHITE, true, LAYER_SOLID)
	_box(g, "CarpenterLumberStackB", Vector3(50.5, y + 0.86, 17.2), Vector3(2.2, 0.30, 1.1), "wood_oak_furniture", 2.0, Color(0.92, 0.82, 0.66), true, LAYER_SOLID)
	_record_audit("craft_carpenter_workshop", "building", cp, Vector3(8.0, 4.8, 4.6), y, g)

	# Artisan Row Streetlamps & Open Threshold to Far-East Spice Promenade (X=88 open!)
	_add_streetlamp(g, "ArtisanLamp_Foundry", Vector3(42.5, y, 8.8), 1.60, 9.5, 0.3)
	_add_streetlamp(g, "ArtisanLamp_Weaver", Vector3(58.5, y, 8.8), 1.60, 9.5, 1.1)
	_add_streetlamp(g, "ArtisanLamp_Gateway", Vector3(84.5, y, 3.5), 1.60, 9.5, 1.5)
	_add_streetlamp(g, "ArtisanLamp_StairW", Vector3(68.5, y, 21.6), 1.65, 9.5, 1.9)
	_add_streetlamp(g, "ArtisanLamp_StairE", Vector3(75.5, y, 21.6), 1.65, 9.5, 2.7)


# ---------------------------------------------------------------------------
# 6B. NEW Far-East Stone Amphitheater (Y=+26.4m) & Spice Merchant Promenade (Y=+24.0m)
#     X in [+88, +146], Z in [-48, +22] — seamless joins at X=88!
# ---------------------------------------------------------------------------
func _build_far_east_amphitheater_and_spice_promenade() -> void:
	var g := _make_group("Tier2_FarEastAmphitheaterAndSpicePromenade")
	var py := PLAZA_Y
	var y := MARKET_Y

	# --- UPPER AMPHITHEATER PARK DECK (Y = 26.4m, X in [88, 146], Z in [-48, -8], notched for 10m steps X in [111,121]) ---
	_box(g, "AmphitheaterDeck_N", Vector3(117.0, py - 1.20, -29.5), Vector3(58.0, 2.40, 37.0), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "AmphitheaterDeck_SW", Vector3(99.5, py - 1.20, -9.5), Vector3(23.0, 2.40, 3.0), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "AmphitheaterDeck_SE", Vector3(133.5, py - 1.20, -9.5), Vector3(25.0, 2.40, 3.0), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "AmphitheaterCliffCore", Vector3(116.5, 17.45, -28.0), Vector3(56.0, 11.3, 37.0), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "AmphitheaterApproachCobble", Vector3(102.0, py + 0.014, -18.0), Vector3(28.0, 0.028, 6.2), "cobble_street", 4.0, Color(0.95, 0.92, 0.86), false, LAYER_WALKABLE)

	# --- Semicircular Stone Amphitheater & Bard's Stage centered at (116.0, 26.4, -22.0) ---
	var ac := Vector3(116.0, py, -22.0)
	_mats.add_cylinder_pillar(g, "AmpStagePlinth", ac, 5.2, 0.32, "stone_foundation", 16, 3.0, Color.WHITE, true, LAYER_WALKABLE)
	_mats.add_cylinder_pillar(g, "AmpStageMosaic", ac + Vector3(0.0, 0.32, 0.0), 4.4, 0.04, "rug_crimson_gold", 16, 2.5, Color(1.06, 1.00, 0.92), false, LAYER_WALKABLE)
	_stair(g, "AmpStageStepS", ac + Vector3(0.0, 0.0, 5.6), ac + Vector3(0.0, 0.32, 4.9), 3.4, 2, "plaza_flagstone", "stone_foundation", 2.0, true)
	_stair(g, "AmpStageStepW", ac + Vector3(-5.6, 0.0, 0.0), ac + Vector3(-4.9, 0.32, 0.0), 3.0, 2, "plaza_flagstone", "stone_foundation", 2.0, true)
	_stair(g, "AmpStageStepE", ac + Vector3(5.6, 0.0, 0.0), ac + Vector3(4.9, 0.32, 0.0), 3.0, 2, "plaza_flagstone", "stone_foundation", 2.0, true)

	# Open High Stage Canopy Pillars + Arched Beams (leaves Z=-18 sightline clear!)
	for cx: float in [-4.2, 4.2]:
		for cz: float in [-2.4, 2.0]:
			_mats.add_cylinder_pillar(g, "AmpCanopyCol_%.1f_%.1f" % [cx, cz], ac + Vector3(cx, 0.32, cz), 0.24, 4.85, "stone_foundation", 8, 2.5, Color.WHITE, true, LAYER_SOLID)
	_box(g, "AmpCanopyTop", ac + Vector3(0.0, 5.35, -0.2), Vector3(9.4, 0.32, 5.6), "timber_beam_dark", 2.5, Color.WHITE, false, LAYER_SOLID)
	_roof(g, "AmpCanopyRoof", ac + Vector3(0.0, 5.52, -0.2), 9.8, 6.0, 1.85, 0.0, "awning_red_cream", 2.0, Color.WHITE, true, false, "timber_beam_dark")
	for bx_s: float in [-6.2, 6.2]:
		var bp := ac + Vector3(bx_s, 0.0, 4.2)
		_mats.add_cylinder_pillar(g, "AmpBrazierPed_%.0f" % bx_s, bp, 0.56, 1.05, "stone_foundation", 8, 1.8, Color.WHITE, true, LAYER_SOLID)
		R27Props3D.add_3d_hearth_fire(g, _mats, "AmpBrazierFire_%.0f" % bx_s, bp + Vector3(0.0, 1.02, 0.0), 0.72, 0.0)
	var amp_light := OmniLight3D.new()
	amp_light.name = "AmphitheaterStageGlow"
	amp_light.position = ac + Vector3(0.0, 4.3, 0.2)
	amp_light.light_color = Color("#FFD68C")
	amp_light.light_energy = 2.15
	amp_light.omni_range = 16.0
	amp_light.shadow_enabled = false
	g.add_child(amp_light)
	_lantern_lights.append({"light": amp_light, "base_energy": 2.15, "phase": 1.4})

	# 4 Curved Stepped Stone Seating Tiers (mitered continuous blocks between 3 open radial aisles + solid colliders!)
	var tier_radii: Array[float] = [6.8, 8.6, 10.4, 12.2]
	var ang_min := -PI * 0.90
	var ang_max := -PI * 0.10
	var amp_blocks := [[0, 2], [3, 6], [7, 10], [11, 13]]
	for ti in range(tier_radii.size()):
		var tr: float = tier_radii[ti]
		var th: float = 0.52 + float(ti) * 0.48
		for bi in range(amp_blocks.size()):
			var b0 := int(amp_blocks[bi][0])
			var b1 := int(amp_blocks[bi][1])
			var a0 := lerpf(ang_min, ang_max, float(b0) / 13.0)
			var a1 := lerpf(ang_min, ang_max, float(b1) / 13.0)
			_add_mitered_arc_ring(g, "AmpTier_%d_b%d" % [ti, bi], ac, tr, th, 1.65, "stone_foundation", 3.0, Color(0.96, 0.93, 0.88), a0, a1, b1 - b0, true, LAYER_SOLID, 0.0)
	_record_audit("landmark_east_amphitheater", "building", ac, Vector3(24.0, 7.5, 16.0), py, g)

	for api in range(4):
		var ap := [Vector3(96.0, py, -36.0), Vector3(136.0, py, -36.0), Vector3(138.0, py, -15.5), Vector3(95.0, py, -28.0)][api] as Vector3
		_add_pine_tree(g, "AmpParkPine_%d" % api, ap, 1.06, float(api) * 32.0, (api % 2 == 0))
	for ami in range(4):
		var al := [Vector3(96.0, py, -15.0), Vector3(106.0, py, -13.0), Vector3(126.0, py, -13.0), Vector3(133.5, py, -13.8)][ami] as Vector3
		_add_streetlamp(g, "AmpLamp_%d" % ami, al, 1.65, 9.8, float(ami) * 0.8)

	# Wide 10.0m Grand Amphitheater Steps (X in [111, 121], Z in [-11, -6], Y: 24.0 -> 26.4)
	_stair(g, "AmphitheaterGrandSteps", Vector3(116.0, y, -6.0), Vector3(116.0, py - 0.015, -11.0), 10.0, 8, "plaza_flagstone", "stone_foundation", 4.0, true)
	for sx: float in [110.65, 121.35]:
		_box(g, "AmpStepCheek_%.1f" % sx, Vector3(sx, y + 1.45, -8.5), Vector3(0.68, 2.9, 5.2), "stone_foundation", 3.5, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
	_box(g, "AmpRetain_W", Vector3(99.5, y + 1.18, -7.0), Vector3(23.0, 2.36, 2.0), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "AmpRetain_E", Vector3(133.5, y + 1.18, -7.0), Vector3(25.0, 2.36, 2.0), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)

	# --- LOWER SPICE & SILK MERCHANT PROMENADE (Y = 24.0m, X in [88, 146], Z in [-6, +22]) ---
	_box(g, "SpicePromenadeDeck", Vector3(117.0, y - 0.50, 8.0), Vector3(58.0, 1.00, 28.0), "cobble_street", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "SpicePromenadeMainRunner", Vector3(115.0, y + 0.014, 8.0), Vector3(54.0, 0.028, 6.2), "plaza_flagstone", 4.0, Color(0.94, 0.90, 0.84), false, LAYER_WALKABLE)
	_box(g, "SpicePromenadeCliffCore", Vector3(116.5, 17.6, 7.5), Vector3(56.0, 10.8, 25.0), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)

	# 4 Varied Spice, Silk, Porcelain & Tea Merchant Pavilions (leaving Z in [3.5, 12.5] 9m boulevard open!)
	var pav_specs := [
		["SpicePavilion_Saffron", Vector3(98.0, y, 0.5), 0.0, "awning_red_cream", "crimson_gold"],
		["SpicePavilion_AzureSilk", Vector3(128.0, y, 0.5), 0.0, "awning_blue_cream", "chapel_blue"],
		["SpicePavilion_Perfume", Vector3(128.0, y, 16.2), 180.0, "awning_teal_gold", "teal_festival"],
	]
	for pvs in pav_specs:
		var pa := pvs as Array
		var pn := str(pa[0])
		var pp := pa[1] as Vector3
		var pyaw := float(pa[2])
		var proof := str(pa[3])
		var pban := str(pa[4])
		var pav := Node3D.new()
		pav.name = pn
		pav.position = pp
		pav.rotation_degrees.y = pyaw
		g.add_child(pav)
		_box(pav, "Floor", Vector3(0.0, 0.014, 0.0), Vector3(6.8, 0.028, 4.4), "plaza_flagstone", 3.0, Color(0.90, 0.86, 0.80), false, LAYER_WALKABLE)
		for cx: float in [-3.1, 3.1]:
			for cz: float in [-1.9, 1.9]:
				_box(pav, "Post_%.1f_%.1f" % [cx, cz], Vector3(cx, 1.65, cz), Vector3(0.22, 3.3, 0.22), "timber_beam_dark", 2.0, Color.WHITE, true, LAYER_SOLID)
		_roof(pav, "Canopy", Vector3(0.0, 3.30, 0.0), 7.4, 4.8, 1.6, 0.0, proof, 1.8, Color.WHITE, true, false, "timber_beam_dark")
		_box(pav, "Counter", Vector3(0.0, 0.48, 0.8), Vector3(4.6, 0.96, 1.1), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
		_add_3d_spice_sacks_and_cloth(pav, "SpiceGoods", Vector3(-1.1, 0.96, 0.8), 0.95, 0.0)
		_add_3d_fruit_basket(pav, "FruitDisplay", Vector3(1.1, 0.96, 0.8), 0.95, 0.0)
		R27Props3D.add_3d_pennant_banner(pav, _mats, "BannerL", Vector3(-2.6, 1.55, 1.95), 0.62, 1.35, 0.0, pban, true)
		R27Props3D.add_3d_pennant_banner(pav, _mats, "BannerR", Vector3(2.6, 1.55, 1.95), 0.62, 1.35, 0.0, pban, true)
		R27Props3D.add_3d_lantern(pav, _mats, "Lamp", Vector3(0.0, 2.55, 2.05), 0.36, 0.44, 1.50, true)
		_record_audit("bld_" + pn.to_lower(), "building", pp, Vector3(7.4, 4.9, 4.8), y, pav)

	# 4th Merchant Pavilion: Porcelain & Tea Shopfront House at (98.0, 24.0, 16.2)
	_add_euro_townhouse(g, "SpiceTeaShopHouse", Vector3(98.0, y, 16.2), Vector3(7.2, 5.4, 5.8), "plaster_warm_ochre", "roof_terracotta", 180.0, true, false)
	_add_3d_loaves_and_jars(g, "TeaHouseCounterJars", Vector3(98.0, y, 12.2), 1.0, 180.0)
	_add_curbed_flowerbed(g, "SpiceCourtBed", Vector3(113.0, y, 16.2), 1.75, 15.0)
	_add_curbed_flowerbed(g, "SpiceNorthBed", Vector3(113.0, y, 0.5), 1.75, 0.0)

	# Far-East Sea-View Stone Arch Loggia & Canyon Waterfall Overlook (X in [138, 146], Z in [-4, +20])
	for oz: float in [-1.0, 8.0, 17.0]:
		_mats.add_arch_opening(g, "EastSeaViewArch_%.0f" % oz, Vector3(144.2, y, oz), 4.6, 4.2, 0.85, -90.0, "stone_foundation", "timber_beam_dark", 3.0, true)
		_add_bench(g, "FarEastOverlookBench_%.0f" % oz, Vector3(141.5, y, oz), -90.0, 1.85)
		_add_streetlamp(g, "FarEastOverlookLamp_%.0f" % oz, Vector3(142.8, y, oz + 2.8), 1.60, 9.5, oz * 0.2)
	_add_pine_tree(g, "FarEastOverlookPine_S", Vector3(137.8, y, 19.6), 1.06, 20.0, false)
	_add_pine_tree(g, "FarEastOverlookPine_N", Vector3(141.5, y, -3.5), 1.00, -24.0, true)
	for sl_i in range(4):
		var sp_l := [Vector3(92.0, y, 4.5), Vector3(106.0, y, 4.5), Vector3(120.0, y, 11.5), Vector3(134.0, y, 4.5)][sl_i] as Vector3
		_add_streetlamp(g, "SpicePromLamp_%d" % sl_i, sp_l, 1.65, 9.5, float(sl_i) * 0.6)


# ---------------------------------------------------------------------------
# 7. Covered Spring Culvert + Grotto Shrine + South Aqueduct -> Waterfall (36.2, 23.95, 46.8)
#    Piers strictly outside Tier 1 Viewing Bridge (Z in [39, 45])!
# ---------------------------------------------------------------------------
func _build_east_waterfall_spring_channel() -> void:
	var g := _make_group("EastWaterfallSpringChannel")
	var y := MARKET_Y

	# North Spring Grotto Shrine Basin tucked neatly under SpringGrottoBridgeLintel (Z = -6.1)
	var gp := Vector3(36.2, y, -5.8)
	var g_step := (PI + 0.30) / 4.0
	_add_mitered_arc_ring(g, "GrottoBasinRim", gp, 1.35, 0.56, 0.34, "stone_foundation", 2.0, Color.WHITE, -0.15 - g_step * 0.5, PI + 0.15 + g_step * 0.5, 5, true, LAYER_SOLID, 0.0)
	_add_water_disc(g, "GrottoSpringDisc", gp + Vector3(0.0, 0.42, 0.15), 1.15, 8, true, Vector2(0.0, 1.0), 20.0, 0.12, 0.94)

	# South Aqueduct Stone Arch Portal at Z = 24.0 + Elevated Aqueduct to Waterfall Lip Z = +45.0
	_mats.add_arch_opening(g, "AqueductSouthPortal", Vector3(36.4, y - 0.50, 24.0), 2.8, 1.8, 0.85, 0.0, "water_stone_moss", "stone_foundation", 2.5, true)
	_box(g, "SpringAqueductBed", Vector3(36.4, y - 0.52, 34.5), Vector3(3.4, 0.70, 21.4), "water_stone_moss", 3.5, Color(0.55, 0.62, 0.64), true, LAYER_SOLID)
	_box(g, "SpringAqueductWallW", Vector3(34.95, y + 0.35, 34.5), Vector3(0.50, 1.10, 21.4), "water_stone_moss", 3.5, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
	_box(g, "SpringAqueductWallE", Vector3(37.85, y + 0.35, 34.5), Vector3(0.50, 1.10, 21.4), "water_stone_moss", 3.5, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
	for pz: float in [27.5, 37.5]:
		_box(g, "SpringAqueductPier_%.1f" % pz, Vector3(36.6, 17.8, pz), Vector3(2.4, 11.4, 2.0), "cliff_rock_strata", 6.0, Color.WHITE, true, LAYER_SOLID)
	_add_water_quad(g, "SpringChannelWaterS", Vector3(36.4, y + 0.04, 34.8), Vector2(2.4, 22.0), false, Vector2(0.0, 1.0), 18.0, 0.22, 0.94)


# ---------------------------------------------------------------------------
# 8. Sculpted Stratified Cliffs + Monumental Retaining Arch Buttresses + Balconies & Vines
#    Outer West/South walls broken up with arch_buttress_stone.glb (static_batch = true!)
# ---------------------------------------------------------------------------
func _build_tier2_cliff_cladding() -> void:
	var g := _make_group("Tier2_SculptedCliffCladding")
	var cliff_mat := _mats.get_triplanar_cliff_mat(0.60, Color(0.92, 0.90, 0.88), Color(0.66, 0.86, 0.48), 1.6)

	var specs := [
		# Central Market & Fountain Plaza fronts
		["MarketCliffWest_S",   "cliff_strata_a.glb", Vector3(-13.4, 11.8, 13.8),  Vector3(0.54, 0.92, 0.56), -90.0],
		["MarketCliffSouth_W",  "cliff_strata_c.glb", Vector3(-9.6,  11.8, 19.0),  Vector3(0.45, 0.92, 0.56),   0.0],
		["MarketCliffEast_S",   "cliff_strata_b.glb", Vector3( 9.6,  11.8, 19.0),  Vector3(0.45, 0.92, 0.56),   0.0],
		["WestPocketCliff_S",   "cliff_strata_a.glb", Vector3(-22.0, 11.8,  2.8),  Vector3(0.64, 0.92, 0.52),   0.0],
		["EastConnCliff_S",     "cliff_strata_b.glb", Vector3( 24.65, 11.8, 18.75), Vector3(0.54, 0.92, 0.52),   0.0],
		# Far-West Academy & Sunset Overlook outer West & South cliffs (Y_top <= 22.84m < 23.1m)
		["AcademyCliff_W1",     "cliff_strata_a.glb", Vector3(-143.12, 11.8, -38.0), Vector3(1.12, 0.92, 0.60), -90.0],
		["AcademyCliff_W2",     "cliff_strata_b.glb", Vector3(-142.88, 11.8, -16.0), Vector3(1.14, 0.92, 0.60), -90.0],
		["AcademyCliff_W3",     "cliff_strata_c.glb", Vector3(-143.16, 11.8,   6.0), Vector3(1.05, 0.92, 0.60), -90.0],
		["AcademyCliff_S1",     "cliff_strata_b.glb", Vector3(-130.0, 11.8,  14.2), Vector3(1.05, 0.92, 0.54),   0.0],
		["AcademyCliff_S2",     "cliff_strata_c.glb", Vector3(-106.0, 11.8,  14.2), Vector3(1.05, 0.92, 0.54),   0.0],
		["WestQuarterCliff_S1", "cliff_strata_a.glb", Vector3( -76.0, 11.8,  14.2), Vector3(1.05, 0.92, 0.54),   0.0],
		["WestQuarterCliff_S2", "cliff_strata_b.glb", Vector3( -54.0, 11.8,  14.2), Vector3(1.05, 0.92, 0.54),   0.0],
		# East Artisan, Starlight, Spice & Amphitheater outer South & East cliffs (Z <= 20.6 north of Tier 1 Winery/Bastion!)
		["EastArtisanCliff_S1", "cliff_strata_c.glb", Vector3(  49.0, 12.2,  20.4), Vector3(0.96, 0.89, 0.52),   0.0],
		["EastArtisanCliff_S2", "cliff_strata_a.glb", Vector3(  62.0, 12.2,  18.8), Vector3(0.58, 0.89, 0.48),   0.0],
		["EastArtisanCliff_S3", "cliff_strata_b.glb", Vector3(  82.85, 12.2,  20.58), Vector3(0.73, 0.89, 0.52),   0.0],
		["SpiceCliff_S4",       "cliff_strata_c.glb", Vector3( 106.0, 12.2,  20.4), Vector3(1.05, 0.89, 0.52),   0.0],
		["SpiceCliff_S5",       "cliff_strata_a.glb", Vector3( 130.0, 12.2,  20.4), Vector3(1.05, 0.89, 0.52),   0.0],
		["SpiceCliff_E1",       "cliff_strata_a.glb", Vector3( 144.68, 12.0,  10.0), Vector3(1.12, 0.90, 0.58),  90.0],
		["AmpCliff_E2",         "cliff_strata_c.glb", Vector3( 144.92, 12.0, -12.0), Vector3(1.14, 0.90, 0.62),  90.0],
		["AmpCliff_E3",         "cliff_strata_b.glb", Vector3( 144.66, 12.0, -34.0), Vector3(1.15, 0.90, 0.59),  90.0],
	]
	for sp in specs:
		var sa := sp as Array
		_mats.add_r27_glb_instance(
			g, str(sa[0]), str(sa[1]),
			sa[2] as Vector3, sa[3] as Vector3, float(sa[4]),
			{"_all": cliff_mat}, true, true
		)

	# Monumental Arched Retaining Buttresses + Mid-Cliff Stone Balconies + Draping Vines breaking up West/South Slabs
	var south_buttress_xs: Array[float] = [-134.0, -118.0, -102.0, -86.0, -68.0, -51.0]
	for sbi in range(south_buttress_xs.size()):
		var bx: float = south_buttress_xs[sbi]
		_add_retaining_arch_buttress(g, "Tier2SouthButtress_%d" % sbi, Vector3(bx, 12.0, 14.66), Vector3(0.95, 0.98, 0.66), 0.0)
		if sbi % 2 == 0:
			R28Trees.add_3d_cliff_vine(g, _mats, "Tier2SouthCliffVine_%d" % sbi, Vector3(bx + 4.8, 25.4, 18.0), Vector3(1.10, 1.15, 1.0), 0.0, Color(0.95, 1.0, 0.92))

	for wbz: float in [-34.0, -14.0, 4.0]:
		_add_retaining_arch_buttress(g, "Tier2WestButtress_%.0f" % wbz, Vector3(-142.8, 12.0, wbz), Vector3(0.95, 0.98, 0.66), -90.0)
	for ebz: float in [-34.0, -14.0, 8.0]:
		_add_retaining_arch_buttress(g, "Tier2EastButtress_%.0f" % ebz, Vector3(144.4, 12.0, ebz), Vector3(0.95, 0.98, 0.66), 90.0)


# ---------------------------------------------------------------------------
# 9. Golden-Hour God-Rays across Boulevard, Fountain Plaza, West Square, Academy & East Park/Amphitheater
# ---------------------------------------------------------------------------
func _build_tier2_godrays() -> void:
	var g := _make_group("Tier2_GodRayShafts")
	var ray_dir := Vector3(0.62, -0.34, -0.71).normalized()
	var specs := [
		["Tier2GodRay_MarketS",      Vector3(-9.5, 36.2, 15.8), 18.0, 0.85, 2.35, 0.14],
		["Tier2GodRay_Skybridge",    Vector3(-8.8, 37.2,  2.8), 17.5, 0.90, 2.55, 0.15],
		["Tier2GodRay_Fountain",     Vector3(-11.2, 39.5, -6.5), 22.0, 1.10, 3.15, 0.16],
		["Tier2GodRay_WestSquare",   Vector3(-64.0, 40.0, -8.0), 22.0, 1.15, 3.25, 0.15],
		["Tier2GodRay_Academy",      Vector3(-114.0, 40.0, -8.0), 22.0, 1.15, 3.25, 0.14],
		["Tier2GodRay_Starlight",    Vector3(46.0, 41.0, -16.0), 22.0, 1.15, 3.25, 0.15],
		["Tier2GodRay_Amphitheater", Vector3(114.0, 41.0, -18.0), 22.0, 1.15, 3.25, 0.14],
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
# 10. Perimeter Safety Guardrails (col_layer = 32)
# ---------------------------------------------------------------------------
func _build_perimeter_guardrails() -> void:
	var g := _make_group("Tier2_PerimeterGuardrails")
	var py := PLAZA_Y
	var my := MARKET_Y

	# Central Plaza South / North balustrades (leaving West & East 9m Avenues 100% open!)
	_add_balustrade_segment(g, "PlazaSouthBal_W", Vector3(-30.0, py - 0.02, -8.9), Vector3(-6.7, py - 0.02, -8.9), 1.07)
	_add_balustrade_segment(g, "PlazaSouthBal_E1", Vector3(6.7, py - 0.02, -8.9), Vector3(13.2, py - 0.02, -8.9), 1.07)
	_add_balustrade_segment(g, "PlazaSouthBal_E2", Vector3(16.8, py - 0.02, -8.9), Vector3(43.6, py - 0.02, -8.2), 1.07)
	_add_balustrade_segment(g, "StarlightSouthBal_E", Vector3(52.4, py - 0.02, -8.2), Vector3(110.6, py - 0.02, -8.2), 1.07)
	_add_balustrade_segment(g, "AmpSouthBal_E", Vector3(121.4, py - 0.02, -8.2), Vector3(145.7, py - 0.02, -8.2), 1.07)

	_add_balustrade_segment(g, "PlazaNorthBal_W", Vector3(-30.0, py, -41.7), Vector3(-11.4, py, -41.7), 1.05)
	_add_balustrade_segment(g, "PlazaNorthBal_E", Vector3(23.0, py, -41.7), Vector3(88.0, py, -41.7), 1.05)
	_add_balustrade_segment(g, "AmpNorthReturn", Vector3(88.0, py, -47.7), Vector3(88.0, py, -41.7), 1.05)
	_add_balustrade_segment(g, "AmpNorthBal", Vector3(88.0, py, -47.7), Vector3(145.7, py, -47.7), 1.05)

	# Market Boulevard South edges & East Skywalk Connector South edge
	_add_balustrade_segment(g, "MarketSouthBal_W", Vector3(-13.8, my, 19.85), Vector3(-2.7, my, 19.85), 1.05)
	_add_balustrade_segment(g, "MarketSouthBal_E", Vector3(2.7, my, 19.85), Vector3(14.0, my, 19.85), 1.05)
	_add_balustrade_segment(g, "EastConnSouthBal", Vector3(20.0, my, 19.85), Vector3(30.0, my, 19.85), 1.05)
	_add_balustrade_segment(g, "EastConnStepWestBal", Vector3(30.0, my, 19.85), Vector3(30.0, my, 23.80), 1.05)

	# West Clocktower + Far-West Academy Perimeter Balustrades (X in [-144, -30], open at X=-86 seam!)
	_add_balustrade_segment(g, "AcademyBal_W", Vector3(-143.7, py, -49.7), Vector3(-143.7, py, 15.7), 1.05)
	_add_balustrade_segment(g, "AcademyBal_N", Vector3(-143.7, py, -49.7), Vector3(-86.0, py, -49.7), 1.05)
	_add_balustrade_segment(g, "AcademyBal_NReturn", Vector3(-86.0, py, -49.7), Vector3(-86.0, py, -43.7), 1.05)
	_add_balustrade_segment(g, "WestQuarterBal_NW", Vector3(-86.0, py, -43.7), Vector3(-44.0, py, -43.7), 1.05)
	_add_balustrade_segment(g, "WestQuarterBal_NE", Vector3(-38.0, py, -43.7), Vector3(-30.0, py, -43.7), 1.05)
	_add_balustrade_segment(g, "AcademyWestQuarterBal_SW", Vector3(-143.7, py, 15.7), Vector3(-42.8, py, 15.7), 1.05)
	_add_balustrade_segment(g, "WestQuarterBal_SE", Vector3(-37.2, py, 15.7), Vector3(-30.2, py, 15.7), 1.05)
	_add_balustrade_segment(g, "WestQuarterBal_E_Link", Vector3(-30.2, py, 10.2), Vector3(-30.2, py, 15.7), 1.05)

	# Amphitheater East edge & East Artisan + Spice Promenade South/East edges (open at X=88, notched at X in [69,75]!)
	_add_balustrade_segment(g, "AmpEastBal", Vector3(145.7, py, -47.7), Vector3(145.7, py, -8.2), 1.05)
	_add_balustrade_segment(g, "SpiceEastBal", Vector3(145.7, my, -6.0), Vector3(145.7, my, 21.80), 1.05)
	_add_balustrade_segment(g, "EastArtisanBal_SW1", Vector3(30.0, my, 23.80), Vector3(35.0, my, 23.80), 1.05)
	_add_balustrade_segment(g, "EastArtisanBal_SW2", Vector3(37.8, my, 23.80), Vector3(69.0, my, 23.80), 1.05)
	_add_balustrade_segment(g, "EastArtisanBal_NotchW", Vector3(69.0, my, 22.0), Vector3(69.0, my, 23.80), 1.05)
	_add_balustrade_segment(g, "EastArtisanBal_NotchE", Vector3(75.0, my, 22.0), Vector3(75.0, my, 23.80), 1.05)
	_add_balustrade_segment(g, "EastArtisanBal_SE", Vector3(75.0, my, 23.80), Vector3(88.0, my, 23.80), 1.05)
	_add_balustrade_segment(g, "SpiceSouthStep", Vector3(88.0, my, 21.80), Vector3(88.0, my, 23.80), 1.05)
	_add_balustrade_segment(g, "SpiceSouthBal", Vector3(88.0, my, 21.80), Vector3(145.7, my, 21.80), 1.05)

	# Market N/S end boundary guardrails along outer West/East arcade backs (only where drop-offs exist, NOT blocking archways!)
	_mats.add_world_collider_box(g, "Market_WestBoundColS", Vector3(-14.0, my + 1.5, 15.2), Vector3(0.6, 3.0, 9.6), 0.0, LAYER_SOLID | LAYER_GUARDRAIL)


# ---------------------------------------------------------------------------
# 11. Register Anchors (Preserved R27 + 10 NEW West/East NPCs & 4 Interact Anchors)
# ---------------------------------------------------------------------------
func _register_anchors() -> void:
	var y := MARKET_Y
	var py := PLAZA_Y

	_shop_anchors = [
		{
			"id": "hawk_forge", "name": "霍克的露天铁匠铺", "title": "霍克的露天铁匠铺",
			"service": "weapon_shop", "shop_type": "weapon",
			"pos": Vector3(-6.2, y, 11.6), "yaw_deg": 90.0, "npc_id": "hawk", "radius": 2.8,
			"label": "[E] 霍克铁匠铺（武器与护甲）", "prompt": "[E] 霍克铁匠铺 · 武器锻造",
		},
		{
			"id": "fruit_stall", "name": "晨露鲜果与花艺摊", "title": "晨露鲜果与花艺摊",
			"service": "fruit", "shop_type": "fruit",
			"pos": Vector3(-6.2, y, 1.9), "yaw_deg": 90.0, "npc_id": "villager_f_fruit", "radius": 2.8,
			"label": "[E] 鲜果花摊（晨露果篮与风铃花）", "prompt": "[E] 鲜果花摊 · 挑选旅途补给",
			"line": "刚摘下的日照金橘和风铃蓝花篮！顺着西侧拱门石阶上去就是宽敞的西城钟楼住宅区啦。",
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
			"pos": Vector3(6.2, y, 11.6), "yaw_deg": -90.0, "npc_id": "mia", "radius": 2.8,
			"label": "[E] 与米娅交谈（晨风面包坊）", "prompt": "[E] 与米娅交谈 / 购买现烤面包",
		},
		{
			"id": "craft_stall", "name": "风铃织锦工艺摊", "title": "风铃织锦工艺摊",
			"service": "craft", "shop_type": "craft",
			"pos": Vector3(6.2, y, 1.9), "yaw_deg": -90.0, "npc_id": "merchant_craft", "radius": 2.8,
			"label": "[E] 织锦工艺摊（晨风铜铃与挂毯）", "prompt": "[E] 织锦工艺摊 · 查看晨风特产",
			"line": "东边工坊区刚染出整匹晨风蓝织锦，挂在山城圣堂和星光公园里可漂亮了！",
		},
	]

	_npc_anchors = [
		# --- Preserved Central Boulevard, Plaza, Skybridge & Guild Hall NPCs ---
		{
			"id": "hawk", "char_key": "hawk", "name": "铁匠霍克", "name_zh": "铁匠霍克",
			"role": "武器店老板", "service": "weapon_shop",
			"pos": Vector3(-7.4, y, 11.8), "yaw_deg": 90.0, "shop_id": "hawk_forge", "dialogue_id": "hawk_forge_talk", "tier": "+24m",
		},
		{
			"id": "villager_f_fruit", "char_key": "villager_f", "name": "花果摊主艾琳", "name_zh": "花果摊主艾琳",
			"role": "集市摊主", "service": "",
			"pos": Vector3(-7.4, y, 1.9), "yaw_deg": 90.0, "shop_id": "fruit_stall", "dialogue_id": "fruit_stall_talk", "tier": "+24m",
			"line": "今天的日照金橘特别甜！西城钟楼广场和东边工坊区的街坊每天清晨都会穿过拱门来买呢。",
		},
		{
			"id": "merchant_alchemy", "char_key": "merchant", "name": "炼金药师莱昂", "name_zh": "炼金药师莱昂",
			"role": "道具店老板", "service": "item_shop",
			"pos": Vector3(-7.4, y, -2.0), "yaw_deg": 90.0, "shop_id": "item_alchemy", "dialogue_id": "alchemy_talk", "tier": "+24m",
			"line": "各种草药和以太我都配齐了，东边星光植物园的星光塔学者还经常托我调配星露药剂呢！",
		},
		{
			"id": "mia", "char_key": "mia", "name": "面包师米娅", "name_zh": "面包师米娅",
			"role": "晨风面包坊店主", "service": "",
			"pos": Vector3(7.2, y, 11.8), "yaw_deg": -90.0, "shop_id": "mia_bakery", "dialogue_id": "mia_locked", "tier": "+24m",
		},
		{
			"id": "merchant_craft", "char_key": "merchant", "name": "风铃织锦匠", "name_zh": "风铃织锦匠",
			"role": "工艺品商人", "service": "",
			"pos": Vector3(7.4, y, 1.9), "yaw_deg": -90.0, "shop_id": "craft_stall", "dialogue_id": "craft_talk", "tier": "+24m",
			"line": "东边工坊区的染坊刚送来新鲜茜草和靛蓝布料，做出来的风铃挂毯色泽饱满极了。",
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
				"欢迎来到晨风冒险者行会书屋！整座扩建后的四层山城测绘图与东西两翼工坊、灯塔卷宗都在这里归档。",
				"行会东门外如今是一片开阔的阳光庭院，直通星光炼金塔和东城大工坊区呢！",
			],
		},
		{
			"id": "market_shopper_w", "char_key": "villager_f", "name": "集市居民", "name_zh": "集市居民",
			"role": "行人", "service": "",
			"pos": Vector3(-3.4, y, 6.6), "yaw_deg": -80.0, "shop_id": "", "dialogue_id": "town_chatter_market", "tier": "+24m",
			"line": "两侧开了六米半宽的大拱门之后，阳光洒满整条集市大街，来往西城和东城方便多啦！",
		},
		{
			"id": "cafe_guest_e", "char_key": "patron_a", "name": "休假旅人", "name_zh": "休假旅人",
			"role": "咖啡座客人", "service": "",
			"pos": Vector3(5.6, y, -1.1), "yaw_deg": 90.0, "shop_id": "", "dialogue_id": "town_chatter_cafe", "tier": "+24m",
			"line": "坐在东侧天桥下喝杯热麦茶，看着工坊区的匠人和水力升降梯上下往来真是惬意。",
		},
		{
			"id": "canyon_watcher", "char_key": "patron_b", "name": "眺望旅人", "name_zh": "眺望旅人",
			"role": "西峡谷观景游客", "service": "",
			"pos": Vector3(-82.5, py, -18.5), "yaw_deg": -90.0, "shop_id": "", "dialogue_id": "town_chatter_canyon", "tier": "+26.4m",
			"line": "从西侧观景长廊往下望，+12m 七孔石桥、0m 水车磨坊和河西金黄麦田农场一目了然！",
		},
		{
			"id": "overlook_watcher", "char_key": "villager_f", "name": "天桥旅人", "name_zh": "天桥旅人",
			"role": "风铃桥游人", "service": "",
			"pos": Vector3(1.5, SKYBRIDGE_Y, 3.8), "yaw_deg": 180.0, "shop_id": "", "dialogue_id": "town_chatter_bridge", "tier": "+28.8m",
			"line": "站在 +28.8m 风铃天桥上俯瞰整座扩建山城，西边钟楼和东边星光塔遥相呼应呢！",
		},

		# --- 5 NEW West Windbell Residential & Clocktower Quarter NPCs ---
		{
			"id": "west_clockmaker", "char_key": "patron_b", "name": "钟表匠 格林", "name_zh": "钟表匠 格林",
			"role": "西城钟楼守时匠", "service": "", "tier": "+26.4m",
			"pos": Vector3(-62.5, py, -31.5), "yaw_deg": 35.0,
			"lines": [
				"十八米高的西城风铃钟楼每逢整点都会四面报时，齿轮和琥珀表盘都是我亲手校准的。",
				"穿过钟楼东边那道拱门石阶往上走，就能直达 +34m 圣堂西回廊呢！",
			],
		},
		{
			"id": "west_bakers_wife", "char_key": "villager_f", "name": "烘焙师妻子 诺拉", "name_zh": "烘焙师妻子 诺拉",
			"role": "西城住宅区居民", "service": "", "tier": "+26.4m",
			"pos": Vector3(-53.5, py, 1.8), "yaw_deg": 0.0,
			"lines": [
				"搬进西城住宅区最喜欢的就是门前这些宽敞的石板小巷，阳光从橡树叶间照进来可暖和了。",
				"早上晾在二楼窗外的彩色床单被晨风吹得轻轻飘动，整片街区都有股青草和麦芽香！",
			],
		},
		{
			"id": "west_courtyard_elder", "char_key": "patron_a", "name": "广场长者 阿尔弗雷德", "name_zh": "广场长者 阿尔弗雷德",
			"role": "西城广场老者", "service": "", "tier": "+26.4m",
			"pos": Vector3(-53.5, py, -14.6), "yaw_deg": -120.0,
			"lines": [
				"这口八角石井供着整个西城住宅区的清泉，井顶的风铃还是当年建城时挂上去的。",
				"年轻人，沿着东南石阶往下走几步就是七孔桥北侧的新平台，走一圈风光好极了！",
			],
		},
		{
			"id": "west_painter", "char_key": "bard", "name": "风景画师 芙蕾雅", "name_zh": "风景画师 芙蕾雅",
			"role": "峡谷写生画师", "service": "", "tier": "+26.4m",
			"pos": Vector3(-80.2, py, -13.5), "yaw_deg": -95.0,
			"lines": [
				"每天黄昏我都在西悬崖观景台架起画板——桥下的麦田农舍、七孔石桥和远处雪峰都能画进一张画布！",
				"这台黄铜望远镜看得可真清楚，连河西风车农场的麦浪翻滚都数得出来。",
			],
		},
		{
			"id": "west_town_guard", "char_key": "guard_rain", "name": "西区巡逻卫兵 凯尔", "name_zh": "西区巡逻卫兵 凯尔",
			"role": "西城巡防卫兵", "service": "", "tier": "+26.4m",
			"pos": Vector3(-42.5, py, 6.8), "yaw_deg": 90.0,
			"lines": [
				"往东下宽石阶就是 +24m 拱廊集市主街，往南沿悬崖大阶梯能直接下到 +12m 七孔桥头！",
				"西区六座连栋木屋和钟楼广场全天安稳畅通，放心在街巷里漫步吧。",
			],
		},

		# --- 5 NEW East Artisan Row & Starlight Botanical Park NPCs ---
		{
			"id": "east_master_smith", "char_key": "patron_b", "name": "铸造大师 巴德", "name_zh": "铸造大师 巴德",
			"role": "风钢工坊主铸师", "service": "", "tier": "+24m",
			"pos": Vector3(47.8, y, 6.2), "yaw_deg": -45.0,
			"lines": [
				"霍克在集市卖成剑，重型风钢锻胚和农具全都在我这座大熔炉工坊里锤炼出来！",
				"门前这条清澈水渠直通 +12m 与 0m 大瀑布，我们淬火和冷却铁器全靠这股山泉活水呢。",
			],
		},
		{
			"id": "east_dye_weaver", "char_key": "villager_f", "name": "染布织娘 希尔达", "name_zh": "染布织娘 希尔达",
			"role": "织锦染坊主人", "service": "", "tier": "+24m",
			"pos": Vector3(62.5, y, 5.2), "yaw_deg": 20.0,
			"lines": [
				"瞧这四口大染缸——绯红茜草、深海靛蓝、金盏姜黄、翡翠松绿，晾出来的布匹在太阳下可鲜亮了！",
				"风铃节悬挂在主街和圣堂门前的织锦旗帜，一多半都是从我们这座小院里织出来的。",
			],
		},
		{
			"id": "east_carpenter", "char_key": "patron_a", "name": "木工匠 卢卡斯", "name_zh": "木工匠 卢卡斯",
			"role": "船坞木料合作匠师", "service": "", "tier": "+24m",
			"pos": Vector3(47.5, y, 14.8), "yaw_deg": 180.0,
			"lines": [
				"新堆好的雪松木和橡木方料很快就要沿着东侧盘山石阶送到 +12m 茶园栈道，再运往 0m 东港船坞！",
				"顺着东边这条宽敞工坊大道往东南走，就能从 +24m 盘山石阶直下瀑布观景桥和灯塔港。",
			],
		},
		{
			"id": "east_botanist", "char_key": "villager_f", "name": "植物学者 伊芙", "name_zh": "植物学者 伊芙",
			"role": "星光植物园园丁", "service": "", "tier": "+26.4m",
			"pos": Vector3(43.2, py, -20.6), "yaw_deg": 25.0,
			"lines": [
				"星光炼金塔搬迁到这座高台植物园中央之后，东边还建起了玻璃温室花房和石砌曲径花坛！",
				"穿过东侧花拱门往东走就能直达宏伟的东城露天石剧场，或者下八米大石阶去工坊区。",
			],
		},
		{
			"id": "east_starlight_scholar", "char_key": "merchant", "name": "星光塔学者 塞德里克", "name_zh": "星光塔学者 塞德里克",
			"role": "星光炼金观测师", "service": "", "tier": "+26.4m",
			"pos": Vector3(54.5, py, -29.0), "yaw_deg": -20.0,
			"lines": [
				"这座十二面星光观测塔如今被玻璃植物温室、柏木树篱和黄铜观星台环绕在星光公园正中！",
				"仰望山巅三座巨风车与最高的 +54m 皇家观星塔，整座晨风王都的星象都在同一条天际线上呢。",
			],
		},

		# --- 5 NEW Far-West Grand Academy & Noble Villa Quarter NPCs ---
		{
			"id": "academy_dean", "char_key": "merchant", "name": "院长 艾尔德里奇", "name_zh": "院长 艾尔德里奇",
			"role": "风铃大书院院长", "service": "", "tier": "+26.4m",
			"pos": Vector3(-118.0, py, -22.2), "yaw_deg": 0.0,
			"lines": [
				"欢迎来到风铃大书院与贵族宅邸区！钟楼广场往西穿过石拱门，便是学者与藏书的殿堂。",
				"中庭喷泉周围常年摆放着露天书摊，西南侧三座玫瑰石砌宅邸也是城中雅士们的居所。",
			],
		},
		{
			"id": "academy_librarian", "char_key": "villager_f", "name": "藏书司书 薇薇安", "name_zh": "藏书司书 薇薇安",
			"role": "书院露天书摊司书", "service": "", "tier": "+26.4m",
			"pos": Vector3(-122.4, py, -5.8), "yaw_deg": -90.0,
			"lines": [
				"书架上新抄录好了西谷风车麦田与海湾灯塔的地理志，阳光暖洋洋地照在石砌庭院里最适合翻书啦。",
				"行会书屋和我们大书院每周都会互换羊皮卷，冒险者随时都可以来查阅！",
			],
		},
		{
			"id": "academy_student", "char_key": "patron_a", "name": "见习学者 西奥", "name_zh": "见习学者 西奥",
			"role": "风铃学院学员", "service": "", "tier": "+26.4m",
			"pos": Vector3(-107.2, py, -7.2), "yaw_deg": -45.0,
			"lines": [
				"站在八角大理石喷泉旁望向东边的风铃钟楼，四面大钟指针正随着山风缓缓转动呢！",
				"课余时候我们最喜欢去最西边的日落露台吹风，俯瞰脚下奔流的大峡谷与西边商旅驿镇。",
			],
		},
		{
			"id": "academy_noble_lady", "char_key": "villager_f", "name": "贵族夫人 克拉拉", "name_zh": "贵族夫人 克拉拉",
			"role": "西城宅邸主人", "service": "", "tier": "+26.4m",
			"pos": Vector3(-110.0, py, 2.0), "yaw_deg": 180.0,
			"lines": [
				"我家院子里栽满晨露玫瑰，楼下悬崖还特地修筑了带石栏杆的中层观景阳台和拱形石墩呢。",
				"从这里沿着大道往东散步去钟楼广场买现烤面包，简直像走在画卷里一样惬意！",
			],
		},
		{
			"id": "academy_sunset_watcher", "char_key": "patron_b", "name": "日落眺望客 奥兰多", "name_zh": "日落眺望客 奥兰多",
			"role": "西端露台旅人", "service": "", "tier": "+26.4m",
			"pos": Vector3(-139.5, py, -15.2), "yaw_deg": -90.0,
			"lines": [
				"从这处西端日落露台往下俯瞰，+12m 西域商旅石门和 0m 河西大风车粮仓尽收眼底！",
				"远方雪山连绵起伏、金色海湾一望无际，这才是风铃晨风镇最壮阔的全景呢。",
			],
		},

		# --- 5 NEW Far-East Amphitheater & Spice Merchant Promenade NPCs ---
		{
			"id": "east_amp_bard", "char_key": "bard", "name": "庆典吟游诗人 奥菲斯", "name_zh": "庆典吟游诗人 奥菲斯",
			"role": "露天石剧场领唱", "service": "", "tier": "+26.4m",
			"pos": Vector3(116.0, py + 0.32, -21.8), "yaw_deg": -15.0,
			"lines": [
				"四层半圆形石阶看台、跃动的铜鼎篝火与高悬的绯红天幕——东城石剧场每晚都座无虚席！",
				"今晚要弹奏一首《晨风双瀑与三桅帆船之歌》，欢迎在阶梯石座上挑个好位置聆听！",
			],
		},
		{
			"id": "east_amp_director", "char_key": "patron_a", "name": "剧场司仪 罗兰", "name_zh": "剧场司仪 罗兰",
			"role": "东城剧场主管", "service": "", "tier": "+26.4m",
			"pos": Vector3(109.2, py, -17.8), "yaw_deg": 40.0,
			"lines": [
				"往西穿过星光植物园玻璃花房就是主城广场，往南走下十米宽大石阶便是香溢四方的香料长廊。",
				"多亏宽敞的半圆舞台和三条石阶走道，即使千人同聚也丝毫不觉拥挤呢。",
			],
		},
		{
			"id": "east_spice_merchant", "char_key": "merchant", "name": "香料行商 拉希德", "name_zh": "香料行商 拉希德",
			"role": "远洋香料亭店主", "service": "", "tier": "+24m",
			"pos": Vector3(98.0, y, 3.6), "yaw_deg": 0.0,
			"lines": [
				"这批藏红花、肉桂卷和豆蔻是东港双桅海船刚刚靠岸卸下的鲜货，隔着两条街都能闻到香气！",
				"买完香料还能顺便在工坊八角石泉旁歇歇脚，看着山泉静静涌向南边的悬崖瀑布。",
			],
		},
		{
			"id": "east_silk_draper", "char_key": "villager_f", "name": "丝绸女商 塞西莉亚", "name_zh": "丝绸女商 塞西莉亚",
			"role": "湛蓝丝绒商亭店主", "service": "", "tier": "+24m",
			"pos": Vector3(128.0, y, 3.6), "yaw_deg": 0.0,
			"lines": [
				"上等海蓝天鹅绒和金线织锦就陈列在棚下，顺着东边海景拱门望下去正是 0m 东港海鲜集市与外岬堡垒呢。",
				"从 +24m 香料长廊到 +26.4m 剧场，再到 0m 东港灯塔，一路都是连成一体的风景线！",
			],
		},
		{
			"id": "east_tea_master", "char_key": "patron_b", "name": "茗茶陶商 顾先生", "name_zh": "茗茶陶商 顾先生",
			"role": "青瓷茶舍掌柜", "service": "", "tier": "+24m",
			"pos": Vector3(101.2, y, 12.2), "yaw_deg": 180.0,
			"lines": [
				"楼下 +12m 崖壁葡萄园新酿了果酒，楼上 +24m 我们这间茶舍新到了青瓷茶罐和高山乌龙！",
				"坐在最东边海景石拱廊的长椅上吹吹海风喝杯热茶，整个人都舒畅极了。",
			],
		},
	]

	_interact_anchors = [
		{
			"id": "guild_tactical_map",
			"kind": "guild_lore",
			"name": "晨风峡谷立体沙盘图",
			"label": "[E] 查看晨风五层大都会测绘图",
			"pos": Vector3(GUILD_CENTER.x + 0.8, GUILD_FLOOR_Y, GUILD_CENTER.z),
			"radius": 2.4,
			"line": "沙盘全新标绘了五倍大晨风都城：西至西谷风车与风铃大书院，东至东港海关海鲜市集、香料长廊与露天石剧场，山巅三风车之上更耸立着 +54m 皇家观星塔！",
		},
		{
			"id": "guild_bounty_commissions",
			"kind": "tavern",
			"name": "行会委托公告栏",
			"label": "[E] 查看冒险者行会委托榜",
			"pos": Vector3(GUILD_CENTER.x - 5.1, GUILD_FLOOR_Y, GUILD_CENTER.z - 4.2),
			"radius": 2.4,
		},
		{
			"id": "west_clocktower_plaque",
			"kind": "tavern",
			"name": "风铃钟楼铭牌",
			"label": "[E] 阅读西城风铃钟楼铭文",
			"pos": Vector3(-66.0, py, -30.5),
			"radius": 2.5,
			"line": "铭牌镌刻着：『十八米西城钟楼立于风铃广场北畔，四面圆盘铜框指针昼夜转动，镂空钟楼内铜铃迎风轻响。』",
		},
		{
			"id": "west_overlook_telescope",
			"kind": "tavern",
			"name": "七孔桥观景望远镜",
			"label": "[E] 用望远镜俯瞰七孔桥与河西麦田",
			"pos": Vector3(-78.5, py, 13.0),
			"radius": 2.5,
			"line": "透过黄铜镜筒望去，+12m 七孔石桥飞跨西峡谷，桥下 0m 河西麦田、苹果果园与远方大风车粮仓尽收眼底。",
		},
		{
			"id": "academy_scholar_monument",
			"kind": "tavern",
			"name": "风铃大书院学术碑",
			"label": "[E] 阅读风铃大书院建院铭文",
			"pos": Vector3(-103.5, py, -8.2),
			"radius": 2.5,
			"line": "碑文写道：『群山环抱之中，唯求知与守护之钟声长鸣。西临日落露台，东接钟楼广场，愿此地永保书香。』",
		},
		{
			"id": "sunset_terrace_telescope",
			"kind": "tavern",
			"name": "西端日落峡谷望远镜",
			"label": "[E] 眺望西谷大风车与金色群峰",
			"pos": Vector3(-140.5, py, -16.0),
			"radius": 2.5,
			"line": "从西端露台向西望去，廊桥横跨溪谷，葡园梯田与乡村大风车在金色夕照下宛如诗篇。",
		},
		{
			"id": "east_foundry_hearth",
			"kind": "tavern",
			"name": "风钢锻炉展示架",
			"label": "[E] 查看风钢锻造工坊匠心铭牌",
			"pos": Vector3(46.2, y, 7.6),
			"radius": 2.5,
			"line": "展示架上陈列着新淬火的风钢长剑与盾徽：『引星光山泉过八角泉池再入高架石槽，奔流汇成崖壁双瀑。』",
		},
		{
			"id": "east_starlight_telescope",
			"kind": "tavern",
			"name": "星光炼金塔天文星盘",
			"label": "[E] 查阅星光塔黄道观测星盘",
			"pos": Vector3(55.6, py, -29.8),
			"radius": 2.5,
			"line": "星盘记录着东港船队航线、玻璃植物温室的四季花期与 +54m 皇家观星台的天球轨道。",
		},
		{
			"id": "amphitheater_playbill",
			"kind": "tavern",
			"name": "东城露天石剧场节目单",
			"label": "[E] 查看今晚剧场演出告示",
			"pos": Vector3(111.0, py, -17.2),
			"radius": 2.5,
			"line": "节目单预告：『今晚七时半奏响晨风竖琴合奏，随后由吟游诗人奥菲斯献唱《风车、航船与观星者》。』",
		},
		{
			"id": "spice_promenade_ledger",
			"kind": "tavern",
			"name": "远洋香料长廊商贸碑",
			"label": "[E] 查看东城香料丝绸商路碑记",
			"pos": Vector3(115.0, y, 6.2),
			"radius": 2.5,
			"line": "碑记列明：『来自 0m 海关集市的三桅大帆船货物沿着东崖石阶运抵此廊，与西域果酒、青瓷与锻钢共汇晨风商途。』",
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
