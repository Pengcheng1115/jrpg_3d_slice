extends Node3D
class_name R27Tier3SummitBuilder

## Round 27 Next-Gen Tier 3 Chapel Sanctuary (+34.0m) & Giant Rotating Windmill Summit (+46.0m).
## Target Reference S6 Overhaul:
##   - Sculpted Triplanar Cliff Cladding (cliff_strata_a/b/c.glb, strictly Y_top <= 33.0m / 45.04m)
##   - 13 Alpine Conifer Pines + 6 Draped Cliff Vines framing Chapel & Summit ledges (off walkways!)
##   - Conical Slate-Blue Bell Tower Spire + Euro Nave Dormers on Windbell Chapel
##   - Timber Gallery Collar + Terracotta Conical Cap on +46m Giant Windmill
##     (strictly preserving get_windmill_blade_clearance_m() >= 5.0m!)
##   - 2 Sunset Volumetric God-Ray Shafts across Summit Overlook

const R27Materials := preload("res://scripts/round27_nextgen/r27_hd2d_materials.gd")
const R27Props3D := preload("res://scripts/round27_nextgen/r27_prop_3d_library.gd")

const PLAZA_Y := 26.4
const CHAPEL_Y := 34.0
const SUMMIT_Y := 46.0

const CHAPEL_POS := Vector3(18.0, 34.0, -58.0)
const WINDMILL_POS := Vector3(0.0, 46.0, -84.0)
const WINDMILL_TOWER_H := 22.0
const WINDMILL_HUB_WORLD_Y := 64.5
const WINDMILL_SAIL_RADIUS := 13.5
const WINDMILL_HUB_LOCAL := Vector3(0.0, 18.5, 4.8)  # World (0.0, 64.5, -79.2)

const LAYER_WALKABLE := 1
const LAYER_SOLID := 2
const LAYER_GUARDRAIL := 32

var _mats: R27Materials = null
var _root: Node3D = null
var _windmill_pivot: Node3D = null
var _chapel_bell_pivot: Node3D = null
var _windbell_pivots: Array[Dictionary] = []
var _lantern_lights: Array[Dictionary] = []
var _godray_mats: Array[ShaderMaterial] = []
var _anim_t: float = 0.0

var _npc_anchors: Array[Dictionary] = []
var _interact_anchors: Array[Dictionary] = []
var _audit_items: Array[Dictionary] = []


func build(parent: Node3D, mats: R27Materials) -> void:
	_mats = mats
	_clear_state()

	_root = Node3D.new()
	_root.name = "R27Tier3ChapelAndSummit"
	parent.add_child(_root)

	_build_ne_sanctuary_stairs()
	_build_chapel_plateau_and_bastion()
	_build_windbell_chapel_sanctuary()
	_build_summit_switchback_stairs()
	_build_summit_plateau_and_overlook()
	_build_colossal_rotating_windmill()
	_build_tier3_cliffs_foliage_and_godrays()
	_register_anchors()


func _clear_state() -> void:
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null
	_windmill_pivot = null
	_chapel_bell_pivot = null
	_windbell_pivots.clear()
	_lantern_lights.clear()
	_godray_mats.clear()
	_npc_anchors.clear()
	_interact_anchors.clear()
	_audit_items.clear()


func get_npc_anchors() -> Array[Dictionary]:
	return _npc_anchors.duplicate(true)


func get_interact_anchors() -> Array[Dictionary]:
	return _interact_anchors.duplicate(true)


func get_audit_items() -> Array[Dictionary]:
	return _audit_items.duplicate(true)


func get_windmill_blade_clearance_m() -> float:
	return (WINDMILL_HUB_WORLD_Y - WINDMILL_SAIL_RADIUS) - SUMMIT_Y


func step_animations(dt: float) -> void:
	var step_dt := clampf(dt, 0.0, 0.1)
	_anim_t += step_dt

	for gm in _godray_mats:
		if gm != null:
			gm.set_shader_parameter("u_anim_time", _anim_t)

	if _windmill_pivot != null and is_instance_valid(_windmill_pivot):
		_windmill_pivot.rotate_z(deg_to_rad(-14.0) * step_dt)

	if _chapel_bell_pivot != null and is_instance_valid(_chapel_bell_pivot):
		_chapel_bell_pivot.rotation.x = sin(_anim_t * 1.9) * 0.11
		_chapel_bell_pivot.rotation.z = cos(_anim_t * 1.4) * 0.05

	for wb in _windbell_pivots:
		var node := wb["node"] as Node3D
		if node != null and is_instance_valid(node):
			var ph := float(wb["phase"])
			node.rotation.z = sin(_anim_t * 2.3 + ph) * 0.09
			node.rotation.x = cos(_anim_t * 1.8 + ph * 1.2) * 0.05

	for ll in _lantern_lights:
		var ol := ll["light"] as OmniLight3D
		if ol != null and is_instance_valid(ol):
			ol.light_energy = float(ll["base_energy"]) * (0.94 + 0.06 * sin(_anim_t * 4.5 + float(ll["phase"])))


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
func _make_group(gname: String) -> Node3D:
	var n := Node3D.new()
	n.name = gname
	_root.add_child(n)
	return n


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


func _box(parent: Node3D, pname: String, pos: Vector3, size: Vector3, tex_key: String, tile_m: float = 4.0, tint: Color = Color.WHITE, add_col: bool = true, col_layer: int = LAYER_SOLID, static_batch: bool = true) -> MeshInstance3D:
	if static_batch:
		return _mats.add_textured_box(parent, pname, pos, size, tex_key, tile_m, tint, add_col, col_layer)
	return _mats.add_textured_box(parent, pname, pos, size, tex_key, tile_m, tint, add_col, col_layer, false)


func _panel(parent: Node3D, pname: String, pos: Vector3, size: Vector3, tex_key: String, u_span: float, v_span: float, tint: Color = Color.WHITE, emissive: float = 0.0, add_col: bool = false, col_layer: int = LAYER_SOLID, static_batch: bool = true) -> MeshInstance3D:
	return _mats.add_panel_box(parent, pname, pos, size, tex_key, u_span, v_span, tint, emissive, add_col, col_layer, 0.0, static_batch)


func _roof(parent: Node3D, rname: String, pos: Vector3, width_x: float, depth_z: float, ridge_h: float, yaw_deg: float = 0.0, tex_key: String = "roof_slate_blue", tile_m: float = 2.2, tint: Color = Color.WHITE, ridge_along_x: bool = true, add_col: bool = false, gable_tex: String = "plaster_timber_cream") -> MeshInstance3D:
	return _mats.add_sloped_roof(parent, rname, pos, width_x, depth_z, ridge_h, yaw_deg, tex_key, tile_m, tint, ridge_along_x, add_col, gable_tex)


func _stair(parent: Node3D, sname: String, p0: Vector3, p1: Vector3, width_m: float, steps: int, tread_tex: String = "plaza_flagstone", riser_tex: String = "stone_foundation", tile_m: float = 4.0) -> Node3D:
	return _mats.add_stair_flight(parent, sname, p0, p1, width_m, steps, tread_tex, riser_tex, tile_m, true)


func _add_xform_box(parent: Node3D, bname: String, center: Vector3, rot_deg: Vector3, size: Vector3, tex_key: String, tile_m: float = 4.0, tint: Color = Color.WHITE, double_sided: bool = false, add_col: bool = false, col_layer: int = LAYER_SOLID) -> MeshInstance3D:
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


func _add_stone_lantern(parent: Node3D, lname: String, base_pos: Vector3, energy: float = 1.45, range_m: float = 9.0, phase: float = 0.0) -> void:
	_box(parent, lname + "_Plinth", base_pos + Vector3(0.0, 0.24, 0.0), Vector3(0.46, 0.48, 0.46), "stone_foundation", 2.0, Color.WHITE, true, LAYER_SOLID)
	_box(parent, lname + "_Shaft", base_pos + Vector3(0.0, 1.38, 0.0), Vector3(0.24, 1.80, 0.24), "stone_foundation", 2.0, Color.WHITE, true, LAYER_SOLID)
	_box(parent, lname + "_Cap", base_pos + Vector3(0.0, 2.55, 0.0), Vector3(0.56, 0.18, 0.56), "roof_slate_blue", 1.5, Color.WHITE, false, LAYER_SOLID)
	R27Props3D.add_3d_lantern(parent, _mats, lname + "_Lantern3D", base_pos + Vector3(0.0, 1.98, 0.0), 0.48, 0.58, 1.55, true)

	var ol := OmniLight3D.new()
	ol.name = lname + "_Omni"
	ol.position = base_pos + Vector3(0.0, 2.30, 0.0)
	ol.light_color = Color("#FFD48C")
	ol.light_energy = energy
	ol.omni_range = range_m
	ol.omni_attenuation = 1.25
	ol.shadow_enabled = false
	parent.add_child(ol)
	_lantern_lights.append({"light": ol, "base_energy": energy, "phase": phase})
	_record_audit(lname, "prop", base_pos, Vector3(0.50, 2.6, 0.50), base_pos.y, parent)


func _add_hanging_windbell(parent: Node3D, b_name: String, pivot_pos: Vector3, phase: float, scale_k: float = 1.0) -> void:
	var pivot := Node3D.new()
	pivot.name = b_name
	pivot.position = pivot_pos
	parent.add_child(pivot)
	_mats.mark_no_batch(pivot)
	_box(pivot, "Cord", Vector3(0.0, -0.16 * scale_k, 0.0), Vector3(0.05 * scale_k, 0.32 * scale_k, 0.05 * scale_k), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID, false)
	_box(pivot, "BellBody", Vector3(0.0, -0.40 * scale_k, 0.0), Vector3(0.22 * scale_k, 0.26 * scale_k, 0.22 * scale_k), "wood_oak_furniture", 0.6, Color(1.32, 1.06, 0.52), false, LAYER_SOLID, false)
	_box(pivot, "Tag", Vector3(0.0, -0.68 * scale_k, 0.0), Vector3(0.11 * scale_k, 0.30 * scale_k, 0.02 * scale_k), "awning_red_cream", 1.0, Color.WHITE, false, LAYER_SOLID, false)
	_windbell_pivots.append({"node": pivot, "phase": phase})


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


func _add_stair_side_railing(parent: Node3D, rname: String, p0: Vector3, p1: Vector3, lateral_offset: Vector3) -> void:
	var a := p0 + lateral_offset
	var b := p1 + lateral_offset
	var delta := b - a
	var length := delta.length()
	var mid := (a + b) * 0.5
	var horiz := Vector2(delta.x, delta.z).length()
	var yaw := rad_to_deg(atan2(-delta.x, -delta.z))
	var pitch := rad_to_deg(atan2(delta.y, maxf(0.1, horiz)))

	_add_xform_box(parent, rname + "_Rail", mid + Vector3(0.0, 0.85, 0.0), Vector3(pitch, yaw, 0.0), Vector3(0.32, 0.22, length + 0.4), "plaza_flagstone", 3.0)
	_add_xform_box(parent, rname + "_Wall", mid + Vector3(0.0, 0.22, 0.0), Vector3(pitch, yaw, 0.0), Vector3(0.28, 0.90, length + 0.2), "stone_foundation", 3.0)
	_mats.add_world_collider_box(parent, rname + "_Col", mid + Vector3(0.0, 0.70, 0.0), Vector3(0.36, 1.80, length + 0.3), yaw, LAYER_GUARDRAIL)


func _add_windbell_festival_arch(parent: Node3D, aname: String, center_base: Vector3, width_m: float, height_m: float, yaw_deg: float, phase: float) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var hx := width_m * 0.5
	for sgn: float in [-1.0, 1.0]:
		var p_off := b * Vector3(sgn * hx, 0.0, 0.0)
		_box(parent, "%s_Post_%d" % [aname, int(sgn)], center_base + p_off + Vector3(0.0, height_m * 0.5, 0.0), Vector3(0.26, height_m, 0.26), "timber_beam_dark", 2.0)
	_add_xform_box(parent, aname + "_CrossBeam", center_base + Vector3(0.0, height_m + 0.14, 0.0), Vector3(0.0, yaw_deg, 0.0), Vector3(width_m + 0.8, 0.28, 0.32), "timber_beam_dark", 2.0)
	R27Props3D.add_3d_windbell_arch_garland(parent, _mats, aname + "_Garland3D", center_base + Vector3(0.0, height_m - 1.15, 0.0), width_m * 0.90, 1.15, yaw_deg)
	_add_hanging_windbell(parent, aname + "_Bell", center_base + Vector3(0.0, height_m - 0.10, 0.0), phase, 0.95)


# ---------------------------------------------------------------------------
# 1. NE Ceremonial Sanctuary Stairs (+26.4m -> +34.0m)
# ---------------------------------------------------------------------------
func _build_ne_sanctuary_stairs() -> void:
	var g := _make_group("Tier3_NESanctuaryStairs")
	var p_bot := Vector3(16.0, PLAZA_Y, -34.0)
	var p_mid_in := Vector3(20.0, 30.2, -40.0)
	var p_mid := Vector3(20.0, 30.2, -42.0)
	var p_mid_out := Vector3(20.0, 30.2, -44.0)
	var p_top := Vector3(20.0, CHAPEL_Y - 0.015, -48.0)

	_stair(g, "NESanctuaryFlight1", p_bot, p_mid_in, 4.6, 16, "plaza_flagstone", "stone_foundation", 4.0)

	_box(g, "NESanctuaryMidLanding", p_mid + Vector3(0.0, -2.0, 0.0), Vector3(5.0, 4.0, 4.4), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "NESanctuaryMidPier", p_mid + Vector3(0.0, -5.8, 0.0), Vector3(4.9, 4.0, 4.3), "cliff_rock_strata", 6.0, Color.WHITE, true, LAYER_SOLID)

	_stair(g, "NESanctuaryFlight2", p_mid_out, p_top, 4.6, 16, "plaza_flagstone", "stone_foundation", 4.0)
	_box(g, "NESanctuaryFlight2_Base", Vector3(20.0, 28.25, -46.0), Vector3(4.5, 3.7, 4.2), "stone_foundation", 4.0, Color.WHITE, false, LAYER_SOLID)

	var f1_dir := Vector3(p_mid_in.x - p_bot.x, 0.0, p_mid_in.z - p_bot.z).normalized()
	var f1_right := Vector3(-f1_dir.z, 0.0, f1_dir.x) * 2.55
	_add_stair_side_railing(g, "NEFlight1_RailL", p_bot, p_mid_in, -f1_right)
	_add_stair_side_railing(g, "NEFlight1_RailR", p_bot, p_mid_in, f1_right)
	_add_balustrade_segment(g, "NEMid_RailW", Vector3(17.55, 30.2, -44.0), Vector3(17.55, 30.2, -40.0), 1.05)
	_add_balustrade_segment(g, "NEMid_RailE", Vector3(22.45, 30.2, -44.0), Vector3(22.45, 30.2, -40.0), 1.05)
	_add_stair_side_railing(g, "NEFlight2_RailW", p_mid_out, p_top, Vector3(-2.55, 0.0, 0.0))
	_add_stair_side_railing(g, "NEFlight2_RailE", p_mid_out, p_top, Vector3(2.55, 0.0, 0.0))

	_add_windbell_festival_arch(g, "NEStairArch_Bot", p_bot + Vector3(0.0, 0.0, -0.4), 5.0, 3.6, -32.0, 0.2)
	_add_windbell_festival_arch(g, "NEStairArch_Mid", p_mid, 4.9, 3.6, 0.0, 1.3)
	_add_windbell_festival_arch(g, "NEStairArch_Top", Vector3(20.0, CHAPEL_Y, -48.1), 5.0, 3.6, 0.0, 2.4)
	_add_stone_lantern(g, "NEStairLamp_BotL", p_bot + Vector3(-2.7, 0.0, 0.5), 1.45, 9.0, 0.4)
	_add_stone_lantern(g, "NEStairLamp_BotR", p_bot + Vector3(2.7, 0.0, 0.5), 1.45, 9.0, 1.2)
	_add_stone_lantern(g, "NEStairLamp_Mid", p_mid + Vector3(2.1, 0.0, 0.0), 1.45, 9.0, 2.0)


# ---------------------------------------------------------------------------
# 2. +34m Chapel Plateau, Sandstone Bastion & Mid-Axis City Overlook Balcony
# ---------------------------------------------------------------------------
func _build_chapel_plateau_and_bastion() -> void:
	var g := _make_group("Tier3_ChapelPlateau")
	var cy := CHAPEL_Y

	_box(g, "ChapelDeckMain", Vector3(13.0, cy - 1.20, -58.0), Vector3(50.0, 2.40, 20.0), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "ChapelDeckSouthOverlookW", Vector3(2.7, cy - 1.20, -46.0), Vector3(29.4, 2.40, 4.0), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "ChapelDeckSouthWingE", Vector3(30.3, cy - 1.20, -46.0), Vector3(15.4, 2.40, 4.0), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)

	# Recessed Sandstone Cliff Bastion Cores (clad cleanly by sculpted cliff_strata_a/b/c.glb!)
	_box(g, "ChapelCliffBastionMain", Vector3(13.0, 28.0, -58.2), Vector3(48.2, 9.6, 18.8), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "ChapelCliffBastionSouthW", Vector3(2.5, 28.0, -46.5), Vector3(28.4, 9.6, 3.0), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "ChapelCliffBastionSouthE", Vector3(30.3, 28.0, -46.5), Vector3(14.2, 9.6, 3.0), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "ChapelCliffSubBase", Vector3(13.0, 17.6, -56.5), Vector3(47.8, 11.6, 21.0), "cliff_rock_strata", 10.0, Color.WHITE, true, LAYER_SOLID)

	_box(g, "ChapelForecourtInlay", Vector3(18.0, cy + 0.008, -49.5), Vector3(12.0, 0.016, 4.2), "cobble_street", 4.0, Color(0.96, 0.94, 0.90), false, LAYER_WALKABLE)
	_box(g, "MidOverlookMedallion", Vector3(0.0, cy + 0.008, -46.0), Vector3(6.8, 0.016, 2.8), "cobble_street", 3.5, Color(1.04, 1.01, 0.96), false, LAYER_WALKABLE)

	var garden_pts: Array[Vector3] = [
		Vector3(2.5, cy, -51.0), Vector3(6.5, cy, -51.0),
		Vector3(10.5, cy, -49.5), Vector3(25.5, cy, -49.5),
		Vector3(31.5, cy, -55.0), Vector3(31.5, cy, -62.0),
	]
	for gi in range(garden_pts.size()):
		var gp := garden_pts[gi]
		_box(g, "ChapelPlanter_%d" % gi, gp + Vector3(0.0, 0.24, 0.0), Vector3(1.65, 0.48, 0.95), "stone_foundation", 2.0, Color.WHITE, true, LAYER_SOLID)
		R27Props3D.add_3d_shrub_flowers(g, _mats, "ChapelRoses3D_%d" % gi, gp + Vector3(0.0, 0.46, 0.0), 1.55, 0.95, float(gi) * 40.0)
		_record_audit("chapel_planter_%d" % gi, "prop", gp, Vector3(1.65, 1.35, 0.95), cy, g)

	for bx: float in [-4.5, 0.0, 4.5, 30.0]:
		var bz := -45.6 if bx < 10.0 else -58.0
		var byaw := 0.0 if bx < 10.0 else 90.0
		_add_xform_box(g, "ChapelBenchSeat_%.1f" % bx, Vector3(bx, cy + 0.42, bz), Vector3(0.0, byaw, 0.0), Vector3(1.9, 0.14, 0.56), "wood_oak_furniture", 2.0, Color.WHITE, false, true, LAYER_SOLID)
		_add_xform_box(g, "ChapelBenchLeg_%.1f" % bx, Vector3(bx, cy + 0.20, bz), Vector3(0.0, byaw, 0.0), Vector3(1.5, 0.40, 0.42), "stone_foundation", 2.0)
		_record_audit("chapel_bench_%.1f" % bx, "prop", Vector3(bx, cy, bz), Vector3(1.9, 0.5, 0.56), cy, g)

	for lp: Vector3 in [Vector3(-10.2, cy, -45.5), Vector3(-2.5, cy, -45.5), Vector3(4.5, cy, -45.5), Vector3(14.5, cy, -47.2), Vector3(25.2, cy, -47.2), Vector3(32.5, cy, -50.0)]:
		_add_stone_lantern(g, "ChapelLantern_%.0f_%.0f" % [lp.x, lp.z], lp, 1.50, 10.0, lp.x * 0.2)

	_add_balustrade_segment(g, "ChapelBal_SouthOverlookW", Vector3(-11.8, cy, -44.2), Vector3(17.4, cy, -44.2), 1.05)
	_add_balustrade_segment(g, "ChapelBal_StairNotchW", Vector3(17.4, cy, -48.0), Vector3(17.4, cy, -44.2), 1.05)
	_add_balustrade_segment(g, "ChapelBal_StairNotchE", Vector3(22.6, cy, -48.0), Vector3(22.6, cy, -44.2), 1.05)
	_add_balustrade_segment(g, "ChapelBal_SouthE", Vector3(22.6, cy, -44.2), Vector3(37.8, cy, -44.2), 1.05)
	_add_balustrade_segment(g, "ChapelBal_East", Vector3(37.8, cy, -67.8), Vector3(37.8, cy, -44.2), 1.05)
	_add_balustrade_segment(g, "ChapelBal_West", Vector3(-11.8, cy, -67.8), Vector3(-11.8, cy, -44.2), 1.05)
	_add_balustrade_segment(g, "ChapelBal_NorthW", Vector3(-11.8, cy, -67.8), Vector3(9.0, cy, -67.8), 1.05)
	_add_balustrade_segment(g, "ChapelBal_NorthE", Vector3(27.0, cy, -67.8), Vector3(37.8, cy, -67.8), 1.05)


# ---------------------------------------------------------------------------
# 3. Windbell Chapel Sanctuary (18m x 13m, Conical Turret Bell Spire + Dormers)
# ---------------------------------------------------------------------------
func _build_windbell_chapel_sanctuary() -> void:
	var g := _make_group("Tier3_WindbellChapelSanctuary")
	var c := CHAPEL_POS  # (18.0, 34.0, -58.0)
	var hw := 9.0        # X in [9.0, 27.0]
	var hd := 6.5        # Z in [-64.5, -51.5]
	var wall_h := 6.6    # Eave at 40.6m

	_box(g, "ChapelStonePlinth", c + Vector3(0.0, 0.55, 0.0), Vector3(hw * 2.0 + 0.6, 1.10, hd * 2.0 + 0.6), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "ChapelNaveBody", c + Vector3(0.0, wall_h * 0.5 + 0.8, 0.0), Vector3(hw * 2.0, wall_h - 0.8, hd * 2.0), "plaster_timber_cream", 4.0, Color.WHITE, true, LAYER_SOLID)

	for bx: float in [-8.6, -4.4, 4.4, 8.6]:
		for sz: float in [-hd - 0.35, hd + 0.35]:
			_box(g, "ChapelButtress_%.1f_%.1f" % [bx, sz], c + Vector3(bx, 3.4, sz), Vector3(0.85, 6.8, 0.90), "stone_foundation", 3.0, Color.WHITE, true, LAYER_SOLID)
			_box(g, "ChapelButtressCap_%.1f_%.1f" % [bx, sz], c + Vector3(bx, 6.95, sz), Vector3(0.98, 0.32, 1.02), "roof_slate_blue", 2.0, Color.WHITE, false, LAYER_SOLID)
	for sx: float in [-hw - 0.35, hw + 0.35]:
		for bz: float in [-4.2, 0.0, 4.2]:
			_box(g, "ChapelSideButt_%.1f_%.1f" % [sx, bz], c + Vector3(sx, 3.4, bz), Vector3(0.90, 6.8, 0.85), "stone_foundation", 3.0, Color.WHITE, true, LAYER_SOLID)

	# Slate-Blue Main Nave Roof + R27 Sculpted Euro Dormers along both slopes
	_roof(g, "ChapelMainNaveRoof", c + Vector3(0.0, wall_h, 0.0), hw * 2.0 + 1.4, hd * 2.0 + 1.2, 4.4, 0.0, "roof_slate_blue", 2.0, Color.WHITE, true, false, "plaster_timber_cream")
	for dx: float in [-5.2, 5.2]:
		R27Props3D.add_3d_roof_dormer(g, _mats, "ChapelDormerS_%.1f" % dx, c + Vector3(dx, wall_h + 0.65, 4.6), 0.0, 1.08, "roof_slate_blue", "plaster_timber_cream")
		R27Props3D.add_3d_roof_dormer(g, _mats, "ChapelDormerN_%.1f" % dx, c + Vector3(dx, wall_h + 0.65, -4.6), 180.0, 1.08, "roof_slate_blue", "plaster_timber_cream")

	# Monumental Bell Tower & Flared Conical Slate-Blue Turret Spire
	var bt_c := Vector3(c.x, c.y, c.z + 2.0)
	_box(g, "ChapelTowerShaft", bt_c + Vector3(0.0, 6.0, 0.0), Vector3(4.6, 12.0, 4.6), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "ChapelTowerBelfry", bt_c + Vector3(0.0, 11.2, 0.0), Vector3(4.2, 2.4, 4.2), "plaster_warm_ochre", 3.5, Color.WHITE, true, LAYER_SOLID)
	_panel(g, "ChapelTowerGlassS", bt_c + Vector3(0.0, 9.0, 2.34), Vector3(1.8, 2.4, 0.12), "stained_glass_chapel", 1.8, 2.4, Color.WHITE, 0.42, false, LAYER_SOLID)
	R27Props3D.add_3d_conical_turret(
		g, _mats, "ChapelTowerConicalSpire",
		bt_c + Vector3(0.0, 12.25, 0.0), Vector3(1.14, 1.32, 1.14), 22.5,
		"roof_slate_blue", Color(0.92, 0.96, 1.0)
	)

	_chapel_bell_pivot = Node3D.new()
	_chapel_bell_pivot.name = "ChapelSanctuaryBellPivot"
	_chapel_bell_pivot.position = bt_c + Vector3(0.0, 12.0, 2.15)
	g.add_child(_chapel_bell_pivot)
	_mats.mark_no_batch(_chapel_bell_pivot)
	_box(_chapel_bell_pivot, "SanctuaryBell", Vector3(0.0, -0.55, 0.0), Vector3(0.75, 0.85, 0.75), "wood_oak_furniture", 0.8, Color(1.32, 1.06, 0.50), false, LAYER_SOLID, false)

	for lx: float in [-6.5, -2.5, 2.5, 6.5]:
		var w_h := 3.6 if absf(lx) > 4.0 else 3.2
		_panel(g, "ChapelStainedS_%.1f" % lx, c + Vector3(lx, 3.5, hd + 0.06), Vector3(1.55, w_h, 0.14), "stained_glass_chapel", 1.55, w_h, Color.WHITE, 0.42, false, LAYER_SOLID)
	_panel(g, "ChapelRoseWindowS", c + Vector3(0.0, 5.8, hd + 0.08), Vector3(2.8, 2.8, 0.16), "stained_glass_chapel", 2.8, 2.8, Color(1.06, 1.02, 0.96), 0.45, false, LAYER_SOLID)

	for nx: float in [-6.4, 0.0, 6.4]:
		_panel(g, "ChapelStainedN_%.1f" % nx, c + Vector3(nx, 3.6, -hd - 0.06), Vector3(2.0, 4.0, 0.14), "stained_glass_chapel", 2.0, 4.0, Color.WHITE, 0.42, false, LAYER_SOLID)
	for sx: float in [-hw - 0.06, hw + 0.06]:
		for bz: float in [-2.2, 2.2]:
			_panel(g, "ChapelStainedSide_%.0f_%.1f" % [sx, bz], c + Vector3(sx, 3.6, bz), Vector3(0.14, 3.6, 1.65), "stained_glass_chapel", 1.65, 3.6, Color.WHITE, 0.42, false, LAYER_SOLID)

	var porch_pos := c + Vector3(0.0, 0.0, hd + 1.3)
	_box(g, "ChapelPorchFloor", porch_pos + Vector3(0.0, 0.12, 0.0), Vector3(5.6, 0.24, 2.8), "plaza_flagstone", 3.0, Color.WHITE, true, LAYER_WALKABLE)
	_stair(g, "ChapelPorchSteps", porch_pos + Vector3(0.0, 0.0, 1.65), porch_pos + Vector3(0.0, 0.24, 1.38), 4.6, 2, "plaza_flagstone", "stone_foundation", 3.0)
	_mats.add_arch_opening(g, "ChapelPorchArch", porch_pos + Vector3(0.0, 0.24, 1.1), 3.8, 3.8, 0.85, 0.0, "stone_foundation", "timber_beam_dark", 3.5, true)
	_roof(g, "ChapelPorchRoof", porch_pos + Vector3(0.0, 4.4, 0.0), 5.8, 3.2, 1.6, 0.0, "roof_terracotta", 1.8, Color.WHITE, false, false, "plaster_timber_cream")
	_panel(g, "ChapelMainDoors", c + Vector3(0.0, 1.85, hd + 0.06), Vector3(2.8, 3.3, 0.14), "door_oak_arched", 2.8, 3.3, Color.WHITE, 0.0, true, LAYER_SOLID)

	R27Props3D.add_3d_chapel_banner(g, _mats, "ChapelBannerL", porch_pos + Vector3(-2.45, 1.8, 1.45), 0.78, 1.85, 0.0, true)
	R27Props3D.add_3d_chapel_banner(g, _mats, "ChapelBannerR", porch_pos + Vector3(2.45, 1.8, 1.45), 0.78, 1.85, 0.0, true)
	_add_hanging_windbell(g, "ChapelPorchBell", porch_pos + Vector3(0.0, 3.85, 1.15), 0.9, 1.15)

	var chapel_glow := OmniLight3D.new()
	chapel_glow.name = "ChapelPorchWarmLight"
	chapel_glow.position = porch_pos + Vector3(0.0, 3.2, 0.4)
	chapel_glow.light_color = Color("#FFE0A4")
	chapel_glow.light_energy = 1.85
	chapel_glow.omni_range = 12.0
	chapel_glow.shadow_enabled = false
	g.add_child(chapel_glow)
	_record_audit("bld_windbell_chapel", "building", c, Vector3(18.0, 14.5, 13.0), CHAPEL_Y, g)


# ---------------------------------------------------------------------------
# 4. Summit Switchback Stairs (+34.0m -> +46.0m)
# ---------------------------------------------------------------------------
func _build_summit_switchback_stairs() -> void:
	var g := _make_group("Tier3_SummitSwitchbackStairs")
	var p_bot := Vector3(-4.0, CHAPEL_Y, -54.0)
	var p_mid_in := Vector3(-10.0, 40.0, -60.0)
	var p_mid := Vector3(-10.0, 40.0, -62.0)
	var p_mid_out := Vector3(-10.0, 40.0, -64.0)
	var p_top := Vector3(-4.0, SUMMIT_Y - 0.015, -70.0)

	_stair(g, "SummitStairFlight1", p_bot, p_mid_in, 4.2, 24, "plaza_flagstone", "stone_foundation", 4.0)

	_box(g, "SummitMidLanding", p_mid + Vector3(0.0, -3.0, 0.0), Vector3(5.2, 6.0, 4.4), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "SummitMidBastion", p_mid + Vector3(0.0, -8.5, 0.0), Vector3(5.4, 6.0, 4.6), "cliff_rock_strata", 6.0, Color.WHITE, true, LAYER_SOLID)

	_stair(g, "SummitStairFlight2", p_mid_out, p_top, 4.2, 24, "plaza_flagstone", "stone_foundation", 4.0)
	_box(g, "SummitFlight2_Cliff", Vector3(-7.0, 36.9, -67.0), Vector3(4.2, 5.8, 7.6), "cliff_rock_strata", 5.0, Color.WHITE, false, LAYER_SOLID)

	var f1_dir := Vector3(p_mid_in.x - p_bot.x, 0.0, p_mid_in.z - p_bot.z).normalized()
	var f1_r := Vector3(-f1_dir.z, 0.0, f1_dir.x) * 2.32
	_add_stair_side_railing(g, "SummitF1_RailL", p_bot, p_mid_in, -f1_r)
	_add_stair_side_railing(g, "SummitF1_RailR", p_bot, p_mid_in, f1_r)

	var f2_dir := Vector3(p_top.x - p_mid_out.x, 0.0, p_top.z - p_mid_out.z).normalized()
	var f2_r := Vector3(-f2_dir.z, 0.0, f2_dir.x) * 2.32
	_add_stair_side_railing(g, "SummitF2_RailL", p_mid_out, p_top, -f2_r)
	_add_stair_side_railing(g, "SummitF2_RailR", p_mid_out, p_top, f2_r)

	_add_balustrade_segment(g, "SummitMid_RailW", Vector3(-12.5, 40.0, -64.2), Vector3(-12.5, 40.0, -59.8), 1.05)

	_add_windbell_festival_arch(g, "SummitArch_Bot", p_bot + Vector3(0.0, 0.0, -0.5), 4.6, 3.6, 45.0, 0.5)
	_add_windbell_festival_arch(g, "SummitArch_Mid", p_mid, 4.8, 3.6, 0.0, 1.7)
	_add_windbell_festival_arch(g, "SummitArch_Top", p_top + Vector3(0.0, 0.0, -0.3), 4.8, 3.6, 0.0, 2.9)
	_add_stone_lantern(g, "SummitLamp_BotL", p_bot + Vector3(-2.4, 0.0, 0.4), 1.50, 9.5, 0.3)
	_add_stone_lantern(g, "SummitLamp_MidW", p_mid + Vector3(-2.1, 0.0, 0.0), 1.50, 9.5, 1.1)
	_add_stone_lantern(g, "SummitLamp_TopR", p_top + Vector3(2.4, 0.0, -0.4), 1.55, 10.0, 2.1)


# ---------------------------------------------------------------------------
# 5. +46m Giant Windmill Summit Plateau & Compass-Rose Terrace
# ---------------------------------------------------------------------------
func _build_summit_plateau_and_overlook() -> void:
	var g := _make_group("Tier3_SummitOverlookDeck")
	var sy := SUMMIT_Y

	_box(g, "SummitDeckMain", Vector3(0.0, sy - 1.20, -83.0), Vector3(48.0, 2.40, 26.0), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "SummitDeckWingW", Vector3(-15.3, sy - 1.20, -69.0), Vector3(17.4, 2.40, 2.0), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "SummitDeckWingE", Vector3(11.3, sy - 1.20, -69.0), Vector3(25.4, 2.40, 2.0), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)

	# Recessed Terraced Cliff Massif Cores (clad by sculpted cliff_strata_a/b/c.glb!)
	_box(g, "SummitCliffUpper", Vector3(0.0, 39.2, -83.2), Vector3(46.2, 11.2, 24.4), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "SummitCliffLower", Vector3(0.0, 29.0, -82.8), Vector3(48.0, 11.0, 27.0), "cliff_rock_strata", 10.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "SummitCliffWingW", Vector3(-15.3, 39.2, -69.4), Vector3(16.4, 11.2, 1.4), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "SummitCliffWingE", Vector3(11.3, 39.2, -69.4), Vector3(24.2, 11.2, 1.4), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)

	_box(g, "CompassRoseOuter", Vector3(0.0, sy + 0.008, -75.0), Vector3(9.0, 0.016, 9.0), "cobble_street", 4.0, Color(0.95, 0.93, 0.89), false, LAYER_WALKABLE)
	_add_xform_box(g, "CompassRoseStarA", Vector3(0.0, sy + 0.014, -75.0), Vector3(0.0, 45.0, 0.0), Vector3(6.2, 0.016, 6.2), "curb_stone", 2.5, Color(1.06, 1.02, 0.94))
	_box(g, "CompassRoseCenter", Vector3(0.0, sy + 0.020, -75.0), Vector3(2.8, 0.016, 2.8), "plaza_flagstone", 2.0, Color(1.08, 1.04, 0.96), false, LAYER_WALKABLE)

	_add_balustrade_segment(g, "SummitBal_SW", Vector3(-23.8, sy, -68.2), Vector3(-6.6, sy, -68.2), 1.05)
	_add_balustrade_segment(g, "SummitBal_NotchW", Vector3(-6.6, sy, -70.0), Vector3(-6.6, sy, -68.2), 1.05)
	_add_balustrade_segment(g, "SummitBal_NotchE", Vector3(-1.4, sy, -70.0), Vector3(-1.4, sy, -68.2), 1.05)
	_add_balustrade_segment(g, "SummitBal_SE", Vector3(-1.4, sy, -68.2), Vector3(23.8, sy, -68.2), 1.05)
	_add_balustrade_segment(g, "SummitBal_W", Vector3(-23.8, sy, -95.8), Vector3(-23.8, sy, -68.2), 1.05)
	_add_balustrade_segment(g, "SummitBal_E", Vector3(23.8, sy, -95.8), Vector3(23.8, sy, -68.2), 1.05)
	_add_balustrade_segment(g, "SummitBal_N", Vector3(-23.8, sy, -95.8), Vector3(23.8, sy, -95.8), 1.05)

	for bx: float in [-11.5, 6.5, 13.5]:
		_box(g, "SummitBenchSeat_%.1f" % bx, Vector3(bx, sy + 0.42, -71.5), Vector3(2.1, 0.14, 0.58), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
		_box(g, "SummitBenchLeg_%.1f" % bx, Vector3(bx, sy + 0.20, -71.5), Vector3(1.7, 0.40, 0.42), "stone_foundation", 2.0, Color.WHITE, false, LAYER_SOLID)
		_record_audit("summit_bench_%.1f" % bx, "prop", Vector3(bx, sy, -71.5), Vector3(2.1, 0.5, 0.58), sy, g)

	for lp: Vector3 in [Vector3(-18.0, sy, -70.2), Vector3(-8.5, sy, -70.2), Vector3(5.5, sy, -70.2), Vector3(18.0, sy, -70.2), Vector3(-14.0, sy, -83.0), Vector3(14.0, sy, -83.0)]:
		_add_stone_lantern(g, "SummitBeacon_%.0f_%.0f" % [lp.x, lp.z], lp, 1.65, 11.5, lp.x * 0.3)

	for wx: float in [-6.8, 6.8]:
		R27Props3D.add_3d_wheat_sheaf(g, _mats, "SummitWheat_%.1f" % wx, Vector3(wx, sy, -80.2), 1.15, wx * 8.0)


# ---------------------------------------------------------------------------
# 6. Colossal Rotating Windbell Windmill (0, 46, -84), Hub Y=64.5m, R=13.5m -> +51.0m min blade
#    Upgraded with Timber Gallery Collar + Terracotta Conical Cap (clearance == 5.0m!)
# ---------------------------------------------------------------------------
func _build_colossal_rotating_windmill() -> void:
	var g := _make_group("Tier3_ColossalWindmill")
	var wm := WINDMILL_POS  # (0.0, 46.0, -84.0)

	_mats.add_cylinder_pillar(g, "WindmillStonePlinth", wm, 5.2, 1.2, "curb_stone", 12, 4.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "WindmillStoneBase", wm + Vector3(0.0, 1.2, 0.0), 4.5, 6.4, "stone_foundation", 12, 4.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "WindmillUpperDrum", wm + Vector3(0.0, 7.6, 0.0), 3.7, 12.2, "plaster_timber_cream", 12, 4.0, Color.WHITE, true, LAYER_SOLID)

	# R27 Timber Gallery Collar (radial knee-braces + octagonal perimeter posts & rails at Y=+11.8m)
	_mats.add_cylinder_pillar(g, "WindmillGalleryDeck", wm + Vector3(0.0, 11.8, 0.0), 4.35, 0.38, "timber_beam_dark", 12, 3.0, Color.WHITE, false, LAYER_SOLID)
	var gal_r := 4.18
	for gi in range(12):
		var a := float(gi) * TAU / 12.0
		var a_mid := (float(gi) + 0.5) * TAU / 12.0
		var yaw_p := rad_to_deg(-a)
		var yaw_r := rad_to_deg(-a_mid)
		_add_xform_box(g, "WindmillGalleryPost_%d" % gi, wm + Vector3(cos(a) * gal_r, 12.48, sin(a) * gal_r), Vector3(0.0, yaw_p, 0.0), Vector3(0.16, 0.98, 0.16), "timber_beam_dark", 2.0)
		_add_xform_box(g, "WindmillGalleryBrace_%d" % gi, wm + Vector3(cos(a) * 3.85, 11.18, sin(a) * 3.85), Vector3(0.0, yaw_p, -38.0), Vector3(0.18, 1.25, 0.18), "timber_beam_dark", 2.0)
		var seg_l := (TAU * gal_r / 12.0) * 1.06
		_add_xform_box(g, "WindmillGalleryRailTop_%d" % gi, wm + Vector3(cos(a_mid) * gal_r, 12.92, sin(a_mid) * gal_r), Vector3(0.0, yaw_r, 0.0), Vector3(0.14, 0.14, seg_l), "wood_oak_furniture", 2.0)
		_add_xform_box(g, "WindmillGalleryRailMid_%d" % gi, wm + Vector3(cos(a_mid) * gal_r, 12.45, sin(a_mid) * gal_r), Vector3(0.0, yaw_r, 0.0), Vector3(0.10, 0.10, seg_l), "timber_beam_dark", 2.0)

	# R27 Sculpted Conical Terracotta Cap (replaces boxy gable crown; stays clear behind Z=-79.2 rotor!)
	R27Props3D.add_3d_conical_turret(
		g, _mats, "WindmillConicalCrown",
		wm + Vector3(0.0, 19.65, 0.0), Vector3(1.72, 1.45, 1.72), 22.5,
		"roof_terracotta", Color(1.0, 0.94, 0.88)
	)

	# Windmill Arched South Entry Door + Warm Glowing Tower Windows
	_panel(g, "WindmillEntryDoor", wm + Vector3(0.0, 1.65, 4.48), Vector3(2.2, 3.1, 0.16), "door_oak_arched", 2.2, 3.1, Color.WHITE, 0.0, true, LAYER_SOLID)
	R27Props3D.add_3d_chapel_banner(g, _mats, "WindmillBannerL", wm + Vector3(-2.0, 2.0, 4.55), 0.72, 1.65, 0.0, true)
	R27Props3D.add_3d_chapel_banner(g, _mats, "WindmillBannerR", wm + Vector3(2.0, 2.0, 4.55), 0.72, 1.65, 0.0, true)
	for wy: float in [5.5, 9.6, 14.2]:
		var wz := 3.72 if wy > 7.0 else 4.48
		_panel(g, "WindmillWinS_%.1f" % wy, wm + Vector3(0.0, wy, wz), Vector3(1.5, 1.9, 0.16), "window_warm_leaded", 1.5, 1.9, Color(1.06, 1.0, 0.92), 0.35, false, LAYER_SOLID)
		_panel(g, "WindmillWinN_%.1f" % wy, wm + Vector3(0.0, wy, -wz), Vector3(1.5, 1.9, 0.16), "window_warm_leaded", 1.5, 1.9, Color(1.06, 1.0, 0.92), 0.35, false, LAYER_SOLID)
	for wy_lat: float in [5.5, 14.2]:
		var wx := 3.72 if wy_lat > 7.0 else 4.48
		_panel(g, "WindmillWinE_%.1f" % wy_lat, wm + Vector3(wx, wy_lat, 0.0), Vector3(0.16, 1.9, 1.5), "window_warm_leaded", 1.5, 1.9, Color(1.06, 1.0, 0.92), 0.35, false, LAYER_SOLID)
		_panel(g, "WindmillWinW_%.1f" % wy_lat, wm + Vector3(-wx, wy_lat, 0.0), Vector3(0.16, 1.9, 1.5), "window_warm_leaded", 1.5, 1.9, Color(1.06, 1.0, 0.92), 0.35, false, LAYER_SOLID)

	# Colossal Rotating 4-Sail Rotor Assembly (Hub at world (0.0, 64.5, -79.2), sail radius = 13.5m -> +51.0m min blade!)
	_windmill_pivot = Node3D.new()
	_windmill_pivot.name = "ColossalWindmillRotor"
	_windmill_pivot.position = wm + WINDMILL_HUB_LOCAL
	_windmill_pivot.rotation_degrees = Vector3(0.0, 0.0, 22.0)
	_windmill_pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	g.add_child(_windmill_pivot)
	_mats.mark_no_batch(_windmill_pivot)

	_box(_windmill_pivot, "RotorAxle", Vector3(0.0, 0.0, -0.75), Vector3(1.10, 1.10, 2.60), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID, false)
	_box(_windmill_pivot, "RotorHubCap", Vector3(0.0, 0.0, 0.65), Vector3(1.30, 1.30, 0.45), "wood_oak_furniture", 1.4, Color(1.30, 1.02, 0.50), false, LAYER_SOLID, false)
	var hub_beacon := OmniLight3D.new()
	hub_beacon.name = "WindmillHubBeacon"
	hub_beacon.position = Vector3(0.0, 0.0, 1.2)
	hub_beacon.light_color = Color("#FFDC8A")
	hub_beacon.light_energy = 2.4
	hub_beacon.omni_range = 16.0
	hub_beacon.shadow_enabled = false
	_windmill_pivot.add_child(hub_beacon)

	for bi in range(4):
		var blade := Node3D.new()
		blade.name = "GiantSailBlade_%d" % bi
		blade.rotation_degrees.z = float(bi) * 90.0
		_windmill_pivot.add_child(blade)

		_box(blade, "MainSpar", Vector3(0.0, 6.75, 0.25), Vector3(0.38, WINDMILL_SAIL_RADIUS, 0.38), "timber_beam_dark", 3.0, Color.WHITE, false, LAYER_SOLID, false)
		for ri in range(6):
			var ry := 2.8 + float(ri) * 2.02
			_box(blade, "CrossRung_%d" % ri, Vector3(0.85, ry, 0.28), Vector3(2.40, 0.14, 0.12), "wood_oak_furniture", 2.0, Color.WHITE, false, LAYER_SOLID, false)
		_add_xform_box(blade, "CanvasSail", Vector3(0.95, 7.9, 0.34), Vector3(0.0, 8.0, 0.0), Vector3(2.25, 10.6, 0.08), "sail_cloth_cream", 2.5, Color(1.04, 1.01, 0.96), true)

	_record_audit("landmark_colossal_windmill", "landmark", wm, Vector3(10.0, 25.0, 10.0), SUMMIT_Y, g)


# ---------------------------------------------------------------------------
# 6B. Sculpted Stratified Cliffs (Y_top <= 33.0m / 45.04m), Pines, Vines & God-Rays
# ---------------------------------------------------------------------------
func _build_tier3_cliffs_foliage_and_godrays() -> void:
	var g := _make_group("Tier3_SculptedCliffsFoliageAndRays")
	var cliff_mat := _mats.get_triplanar_cliff_mat(0.60, Color(0.92, 0.90, 0.88), Color(0.66, 0.86, 0.48), 1.6)

	# 1. Stratified Cliffs (Chapel Y_top <= 33.0m < 33.1m; Summit Y_top <= 45.04m < 45.1m!)
	var cliff_specs := [
		["ChapelCliffS_W1",  "cliff_strata_a.glb", Vector3(-4.2,  24.0, -45.2), Vector3(0.84, 0.75, 0.56),   0.0],
		["ChapelCliffS_W2",  "cliff_strata_b.glb", Vector3(10.8,  24.0, -45.2), Vector3(0.56, 0.75, 0.56),   0.0],
		["ChapelCliffS_E",   "cliff_strata_c.glb", Vector3(30.4,  24.0, -45.2), Vector3(0.68, 0.75, 0.56),   0.0],
		["ChapelCliffW",     "cliff_strata_b.glb", Vector3(-11.2, 21.0, -56.5), Vector3(1.02, 1.00, 0.68), -90.0],
		["ChapelCliffE",     "cliff_strata_a.glb", Vector3(37.2,  21.0, -56.5), Vector3(1.02, 1.00, 0.68),  90.0],
		["ChapelCliffSubW",  "cliff_strata_c.glb", Vector3(-11.2, 12.0, -56.5), Vector3(1.02, 0.94, 0.68), -90.0],
		["SummitCliffS_W",   "cliff_strata_a.glb", Vector3(-18.2, 34.0, -68.8), Vector3(0.54, 0.92, 0.54),   0.0],
		["SummitCliffS_E",   "cliff_strata_b.glb", Vector3(11.4,  34.0, -68.8), Vector3(1.18, 0.92, 0.56),   0.0],
		["SummitCliffW",     "cliff_strata_c.glb", Vector3(-23.2, 34.0, -82.5), Vector3(1.22, 0.92, 0.72), -90.0],
		["SummitCliffE",     "cliff_strata_a.glb", Vector3(23.2,  34.0, -82.5), Vector3(1.22, 0.92, 0.72),  90.0],
		["SummitCliffLowS",  "cliff_strata_c.glb", Vector3(11.5,  24.0, -70.2), Vector3(1.18, 0.90, 0.66),   0.0],
		["SummitCliffLowW",  "cliff_strata_b.glb", Vector3(-24.0, 24.0, -82.5), Vector3(1.28, 0.92, 0.72), -90.0],
		["SummitCliffLowE",  "cliff_strata_a.glb", Vector3(24.0,  24.0, -82.5), Vector3(1.28, 0.92, 0.72),  90.0],
	]
	for cs in cliff_specs:
		var ca := cs as Array
		_mats.add_r27_glb_instance(
			g, str(ca[0]), str(ca[1]),
			ca[2] as Vector3, ca[3] as Vector3, float(ca[4]),
			{"_all": cliff_mat}, true, false
		)

	# 2. 13 Alpine Conifer Pines ringing Chapel (+34m) & Summit (+46m) ledges (off walkways!)
	var pine_specs := [
		["ChapelPine_SW",   Vector3(-9.5, CHAPEL_Y, -46.8), 1.08,  14.0, false],
		["ChapelPine_WMid", Vector3(-9.8, CHAPEL_Y, -53.2), 1.02, -32.0, true],
		["ChapelPine_SE",   Vector3(29.8, CHAPEL_Y, -46.5), 1.12,  45.0, false],
		["ChapelPine_EMid", Vector3(34.5, CHAPEL_Y, -49.5), 1.04, -18.0, true],
		["ChapelPine_E",    Vector3(34.5, CHAPEL_Y, -58.5), 1.15,  62.0, false],
		["ChapelPine_NE",   Vector3(34.2, CHAPEL_Y, -65.2), 1.00, -48.0, true],
		["ChapelPine_NW",   Vector3( 2.5, CHAPEL_Y, -65.5), 1.10,  28.0, false],
		["SummitPine_SW",   Vector3(-20.8, SUMMIT_Y, -72.0), 1.10, -24.0, false],
		["SummitPine_WMid", Vector3(-20.5, SUMMIT_Y, -82.0), 1.05,  52.0, true],
		["SummitPine_NW",   Vector3(-19.5, SUMMIT_Y, -91.5), 1.18, -10.0, false],
		["SummitPine_SE",   Vector3( 20.8, SUMMIT_Y, -72.5), 1.12,  36.0, false],
		["SummitPine_EMid", Vector3( 20.5, SUMMIT_Y, -83.5), 1.08, -42.0, true],
		["SummitPine_NE",   Vector3( 19.5, SUMMIT_Y, -91.5), 1.15,  19.0, false],
	]
	for ps in pine_specs:
		var pa := ps as Array
		var is_cluster := bool(pa[4])
		var sc := float(pa[2])
		var pnode := (
			R27Props3D.add_3d_pine_cluster(g, _mats, str(pa[0]), pa[1] as Vector3, sc, float(pa[3]))
			if is_cluster
			else R27Props3D.add_3d_pine_tall(g, _mats, str(pa[0]), pa[1] as Vector3, sc, float(pa[3]))
		)
		var pos_v := pa[1] as Vector3
		_record_audit(str(pa[0]), "tree", pos_v, Vector3(3.6 * sc, (7.5 if is_cluster else 8.5) * sc, 3.6 * sc), pos_v.y, pnode)

	# 3. 6 Cliff Vines draping over Chapel & Summit stone bastions
	var vine_specs := [
		["ChapelVine_SW",  Vector3(-8.0, CHAPEL_Y - 0.15, -43.95), Vector3(1.15, 1.10, 1.0),   0.0],
		["ChapelVine_SM",  Vector3( 4.0, CHAPEL_Y - 0.15, -43.95), Vector3(1.05, 1.00, 1.0),   0.0],
		["ChapelVine_SE",  Vector3(27.5, CHAPEL_Y - 0.15, -43.95), Vector3(1.10, 1.05, 1.0),   0.0],
		["SummitVine_SW",  Vector3(-17.0, SUMMIT_Y - 0.15, -67.95), Vector3(1.15, 1.15, 1.0),  0.0],
		["SummitVine_SE",  Vector3(  9.0, SUMMIT_Y - 0.15, -67.95), Vector3(1.20, 1.15, 1.0),  0.0],
		["SummitVine_E",   Vector3( 23.95, SUMMIT_Y - 0.15, -76.0), Vector3(1.10, 1.10, 1.0), 90.0],
	]
	for vs in vine_specs:
		var va := vs as Array
		R27Props3D.add_3d_cliff_vine(g, _mats, str(va[0]), va[1] as Vector3, va[2] as Vector3, float(va[3]))

	# 4. 2 Sunset God-Ray Shafts over Summit Overlook & Windmill
	var ray_dir := Vector3(0.62, -0.34, -0.71).normalized()
	var ray_specs := [
		["SummitGodRay_Overlook", Vector3(-16.0, 62.0, -64.0), 24.0, 1.25, 3.65, 0.15],
		["SummitGodRay_Chapel",   Vector3(  2.0, 52.0, -45.0), 22.0, 1.10, 3.20, 0.15],
	]
	for rs in ray_specs:
		var ra := rs as Array
		var mi := _mats.add_godray_beam(
			g, str(ra[0]), ra[1] as Vector3,
			float(ra[2]), float(ra[3]), float(ra[4]), ray_dir, float(ra[5])
		)
		if mi != null and mi.material_override is ShaderMaterial:
			_godray_mats.append(mi.material_override as ShaderMaterial)


# ---------------------------------------------------------------------------
# 7. NPCs & Interactive Anchors (Sister Clara +34m, Lookout Harold +46m)
# ---------------------------------------------------------------------------
func _register_anchors() -> void:
	_npc_anchors = [
		{
			"id": "clara", "name": "圣堂修女 克拉拉", "name_zh": "圣堂修女 克拉拉", "char_key": "clara",
			"role": "晨风圣堂司铎", "service": "", "tier": "+34m",
			"pos": Vector3(15.2, CHAPEL_Y, -49.5), "yaw_deg": -20.0,
			"lines": [
				"愿晨风的暖阳与清脆风铃护佑远行之人。站在这座 +34m 圣堂高台前，大酒馆、喷泉广场和集市都在脚下熠熠生辉呢。",
				"穿过圣堂旁的盘山风铃石阶再往上十二米，就能登上 +46m 巨风车峰顶，听见云端风帆转动的声音。",
			],
		},
		{
			"id": "chapel_pilgrim_a", "name": "圣堂巡礼旅人", "name_zh": "圣堂巡礼旅人", "char_key": "villager_f",
			"role": "祈愿旅人", "service": "", "tier": "+34m",
			"pos": Vector3(7.2, CHAPEL_Y, -52.5), "yaw_deg": 25.0,
			"line": "站在晨风圣堂庭院里聆听铜铃与彩窗微光，连走过四层石阶的疲惫都一扫而空了！",
		},
		{
			"id": "harold", "name": "风车守望者 哈罗德", "name_zh": "风车守望者 哈罗德", "char_key": "harold",
			"role": "峰顶守望者", "service": "", "tier": "+46m",
			"pos": Vector3(3.2, SUMMIT_Y, -71.8), "yaw_deg": -15.0,
			"lines": [
				"欢迎登上晨风镇最高处——+46m 巨风车峰顶观景台！二十二米高的风车塔台和十三米半的风帆每天都替整座山城吹散迷雾。",
				"拿望远镜往南一瞧，圣堂彩窗、大酒馆、七孔石桥与 0m 河港的帆船全部叠成一幅立体的画卷呢！",
			],
		},
	]

	_interact_anchors = [
		{
			"id": "chapel_sanctuary_bell", "kind": "chapel_lore", "name": "晨风圣堂祷告台",
			"label": "[E] 聆听圣堂风铃祷词",
			"pos": Vector3(18.0, CHAPEL_Y, -50.2), "radius": 2.6,
			"line": "彩绘玻璃窗透出琥珀与晴空的微光，圣堂塔楼的风铃随山谷微风清脆作响。",
		},
		{
			"id": "windmill_summit_plaque", "kind": "summit_lore", "name": "峰顶罗盘观景碑",
			"label": "[E] 查看峰顶四层全景碑文",
			"pos": Vector3(0.0, SUMMIT_Y, -75.0), "radius": 2.6,
			"line": "石碑刻着：『晨风巨风车枢纽高 +64.5m，四翼风帆下缘距峰顶五米有余，昼夜俯瞰河港、七孔桥、集市与圣堂四重画境。』",
		},
	]
