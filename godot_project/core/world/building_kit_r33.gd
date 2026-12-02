extends RefCounted
class_name BuildingKitR33

## Architectural Relief, Zero-Floating Exterior Stairs & Anti-Stuck Building Kit.
## Coordinates `building_kit_r33_stairs.gd` and `building_kit_r33_facades.gd` under `res://core/world/`.

const Stairs: GDScript = preload("res://core/world/building_kit_r33_stairs.gd")
const Facades: GDScript = preload("res://core/world/building_kit_r33_facades.gd")
const Prop3DLib: GDScript = preload("res://core/world/prop_3d_library.gd")

const LAYER_WALKABLE: int = Stairs.LAYER_WALKABLE
const LAYER_SOLID: int = Stairs.LAYER_SOLID
const LAYER_NPC: int = Stairs.LAYER_NPC
const LAYER_GUARDRAIL: int = Stairs.LAYER_GUARDRAIL
const LAYER_CAMERA_WALL: int = Stairs.LAYER_CAMERA_WALL

const FLOOR_PLINTH_Y: float = Stairs.FLOOR_PLINTH_Y
const FLOOR_SLAB_T: float = Stairs.FLOOR_SLAB_T
const WALL_T: float = Stairs.WALL_T
const WAINSCOT_H: float = Stairs.WAINSCOT_H
const CUTCAP_H: float = Stairs.CUTCAP_H

const DOOR_TRIGGER_DIST: float = Stairs.DOOR_TRIGGER_DIST
const DOOR_RELEASE_DIST: float = Stairs.DOOR_RELEASE_DIST
const DOOR_OPEN_SEC: float = Stairs.DOOR_OPEN_SEC
const DOOR_CLOSE_SEC: float = Stairs.DOOR_CLOSE_SEC
const CUTAWAY_FADE_SEC: float = Stairs.CUTAWAY_FADE_SEC

static func _build_wall_band_mesh(
	parent: Node3D,
	mats: Materials,
	bname: String,
	local_center: Vector3,
	size: Vector3,
	along_x: bool,
	rs0: float,
	rs1: float,
	uy0: float,
	uy1: float,
	base_h: float,
	wall_h: float,
	split_ys: Array[float],
	s_min: float,
	wall_tex: String,
	tint: Color = Color.WHITE
) -> MeshInstance3D:
	var hx: float = maxf(0.002, size.x * 0.5)
	var hy: float = maxf(0.002, size.y * 0.5)
	var hz: float = maxf(0.002, size.z * 0.5)
	var y_mid: float = (uy0 + uy1) * 0.5
	var tile_m: float = 3.8
	var u0: float = (rs0 - s_min) / tile_m
	var u1: float = (rs1 - s_min) / tile_m
	var uz: float = (size.z if along_x else size.x) / tile_m
	var clean_border_band: bool = (wall_tex == "plaster_timber_cream")

	var tiers: Array[float] = [base_h]
	for sy: float in split_ys:
		if sy > base_h + 0.8 and sy < wall_h - 0.8:
			tiers.append(sy)
	tiers.append(wall_h)
	tiers.sort()

	var y_bands: Array[Array] = []
	if clean_border_band and tiers.size() >= 3:
		for ti: int in range(tiers.size() - 1):
			var t_lo: float = tiers[ti]
			var t_hi: float = tiers[ti + 1]
			var lo_w: float = maxf(uy0, t_lo)
			var hi_w: float = minf(uy1, t_hi)
			if hi_w - lo_w > 0.002:
				y_bands.append([lo_w, hi_w, t_lo, t_hi])
	else:
		y_bands.append([uy0, uy1, base_h, wall_h])

	var v_map: Callable = func(y_val: float, tier_lo: float, tier_hi: float) -> float:
		if clean_border_band:
			var t: float = clampf((y_val - tier_lo) / maxf(1.0, tier_hi - tier_lo), 0.0, 1.0)
			return lerpf(0.86, 0.14, t)
		return (wall_h - y_val) / tile_m

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for yb: Array in y_bands:
		var lo_w: float = float(yb[0])
		var hi_w: float = float(yb[1])
		var y_lo: float = lo_w - y_mid
		var y_hi: float = hi_w - y_mid
		var v_bot: float = v_map.call(lo_w, float(yb[2]), float(yb[3])) as float
		var v_top: float = v_map.call(hi_w, float(yb[2]), float(yb[3])) as float
		var b0: Vector3 = Vector3(-hx, y_lo, -hz)
		var b1: Vector3 = Vector3( hx, y_lo, -hz)
		var b2: Vector3 = Vector3( hx, y_hi, -hz)
		var b3: Vector3 = Vector3(-hx, y_hi, -hz)
		var b4: Vector3 = Vector3(-hx, y_lo,  hz)
		var b5: Vector3 = Vector3( hx, y_lo,  hz)
		var b6: Vector3 = Vector3( hx, y_hi,  hz)
		var b7: Vector3 = Vector3(-hx, y_hi,  hz)
		if along_x:
			Stairs._emit_quad(st, b4, b7, b6, b5, Vector3(0, 0, 1), Vector2(u0, v_bot), Vector2(u0, v_top), Vector2(u1, v_top), Vector2(u1, v_bot))
			Stairs._emit_quad(st, b1, b2, b3, b0, Vector3(0, 0, -1), Vector2(u0, v_bot), Vector2(u0, v_top), Vector2(u1, v_top), Vector2(u1, v_bot))
			Stairs._emit_quad(st, b5, b6, b2, b1, Vector3(1, 0, 0), Vector2(0.15, v_bot), Vector2(0.15, v_top), Vector2(0.15 + uz, v_top), Vector2(0.15 + uz, v_bot))
			Stairs._emit_quad(st, b0, b3, b7, b4, Vector3(-1, 0, 0), Vector2(0.15, v_bot), Vector2(0.15, v_top), Vector2(0.15 + uz, v_top), Vector2(0.15 + uz, v_bot))
		else:
			Stairs._emit_quad(st, b5, b6, b2, b1, Vector3(1, 0, 0), Vector2(u1, v_bot), Vector2(u1, v_top), Vector2(u0, v_top), Vector2(u0, v_bot))
			Stairs._emit_quad(st, b0, b3, b7, b4, Vector3(-1, 0, 0), Vector2(u0, v_bot), Vector2(u0, v_top), Vector2(u1, v_top), Vector2(u1, v_bot))
			Stairs._emit_quad(st, b4, b7, b6, b5, Vector3(0, 0, 1), Vector2(0.15, v_bot), Vector2(0.15, v_top), Vector2(0.15 + uz, v_top), Vector2(0.15 + uz, v_bot))
			Stairs._emit_quad(st, b1, b2, b3, b0, Vector3(0, 0, -1), Vector2(0.15, v_bot), Vector2(0.15, v_top), Vector2(0.15 + uz, v_top), Vector2(0.15 + uz, v_bot))

	var ct0: Vector3 = Vector3(-hx,  hy, -hz)
	var ct1: Vector3 = Vector3( hx,  hy, -hz)
	var ct2: Vector3 = Vector3( hx,  hy,  hz)
	var ct3: Vector3 = Vector3(-hx,  hy,  hz)
	var cb0: Vector3 = Vector3(-hx, -hy, -hz)
	var cb1: Vector3 = Vector3( hx, -hy, -hz)
	var cb2: Vector3 = Vector3( hx, -hy,  hz)
	var cb3: Vector3 = Vector3(-hx, -hy,  hz)
	var cv0: float = 0.25 if clean_border_band else 0.0
	var cv1: float = 0.35 if clean_border_band else (size.z / tile_m)
	Stairs._emit_quad(st, ct0, ct1, ct2, ct3, Vector3(0, 1, 0), Vector2(0.0, cv0), Vector2(size.x / tile_m, cv0), Vector2(size.x / tile_m, cv1), Vector2(0.0, cv1))
	Stairs._emit_quad(st, cb3, cb2, cb1, cb0, Vector3(0, -1, 0), Vector2(0.0, cv0), Vector2(size.x / tile_m, cv0), Vector2(size.x / tile_m, cv1), Vector2(0.0, cv1))

	var mi: MeshInstance3D = Stairs._commit_st_mesh(parent, mats, bname, st, wall_tex, tint, false, false)
	mi.position = local_center
	return mi


# ---------------------------------------------------------------------------
# Shared TRUE 3D Architectural Double-Leaf Door & Stone Surround
# ---------------------------------------------------------------------------
static func _build_3d_door_leaf(
	piv: Node3D,
	mats: Materials,
	leaf_prefix: String,
	side_sign: float,
	leaf_w: float,
	leaf_h: float,
	door_style: String
) -> void:
	var x_center: float = side_sign * (leaf_w * 0.5)
	var y_bot: float = 0.042
	var h_span: float = maxf(1.70, leaf_h - 0.025)
	var y_top: float = y_bot + h_span

	var oak_tint: Color = Color(0.84, 0.66, 0.48)
	var frame_tint: Color = Color(0.90, 0.84, 0.78)
	var iron_tint: Color = Color(0.24, 0.26, 0.30)
	var brass_tint: Color = Color(1.30, 1.00, 0.42)
	if door_style == "cottage":
		oak_tint = Color(0.98, 0.80, 0.58)
		frame_tint = Color(0.94, 0.86, 0.76)
	elif door_style == "cathedral":
		oak_tint = Color(0.68, 0.50, 0.37)
		frame_tint = Color(0.74, 0.66, 0.58)
	elif door_style == "smithy":
		oak_tint = Color(0.50, 0.44, 0.40)
		frame_tint = Color(0.66, 0.62, 0.60)
		brass_tint = Color(1.16, 0.90, 0.42)

	var stile_w: float = clampf(leaf_w * 0.175, 0.15, 0.21)
	var rail_bot_h: float = 0.22
	var rail_mid_h: float = 0.14
	var rail_top_h: float = 0.18
	var inner_w: float = maxf(0.25, leaf_w - stile_w * 2.0)

	var has_cottage_glass: bool = (door_style == "cottage" or door_style == "balcony")
	var win_y0: float = y_bot + h_span * 0.52
	var win_y1: float = y_top - rail_top_h - 0.08
	var win_w: float = inner_w + 0.024
	var win_h: float = maxf(0.32, (win_y1 - win_y0) + 0.024)

	var plank_y0: float = y_bot + 0.08
	var plank_y1: float = (win_y0 - 0.08) if has_cottage_glass else (y_top - 0.08)
	var plank_h: float = maxf(0.45, plank_y1 - plank_y0)
	var st_planks: SurfaceTool = SurfaceTool.new()
	st_planks.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plank_cols: int = 4
	var seam_g: float = 0.010
	var p_w: float = (inner_w - 0.010 - seam_g * float(plank_cols - 1)) / float(plank_cols)
	var p_start: float = stile_w + 0.005
	for pi: int in range(plank_cols):
		var px_local: float = p_start + p_w * 0.5 + float(pi) * (p_w + seam_g)
		var px: float = side_sign * px_local
		Stairs._append_box_uv_rot90(st_planks, Vector3(px, plank_y0 + plank_h * 0.5, 0.0), Vector3(p_w, plank_h, 0.080), 0.72, float(pi) * 0.23)
	Stairs._append_box_uv_rot90(st_planks, Vector3(x_center, plank_y0 + plank_h * 0.5, 0.0), Vector3(inner_w + 0.05, plank_h, 0.036), 0.72, 0.11)
	Stairs._commit_st_mesh(piv, mats, leaf_prefix + "_Planks", st_planks, "wood_planks_oak", oak_tint)

	if has_cottage_glass:
		var glass_mi: MeshInstance3D = MeshInstance3D.new()
		glass_mi.name = leaf_prefix + "_Glass"
		var qm: QuadMesh = QuadMesh.new()
		qm.size = Vector2(win_w, win_h)
		glass_mi.mesh = qm
		if mats != null:
			glass_mi.material_override = mats.get_clear_window_glass_mat()
		else:
			glass_mi.material_override = mats.get_glass_mat(Color(0.84, 0.93, 1.0, 0.14))
		glass_mi.position = Vector3(x_center, (win_y0 + win_y1) * 0.5, 0.0)
		glass_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piv.add_child(glass_mi)
		mats.mark_no_batch(glass_mi)

		var st_mull: SurfaceTool = SurfaceTool.new()
		st_mull.begin(Mesh.PRIMITIVE_TRIANGLES)
		Stairs._append_box_uv(st_mull, Vector3(x_center, (win_y0 + win_y1) * 0.5, 0.0), Vector3(0.055, win_h, 0.082), 0.6)
		var mull_left_w: float = maxf(0.08, (win_w - 0.055) * 0.5)
		Stairs._append_box_uv(st_mull, Vector3(x_center - (0.0275 + mull_left_w * 0.5), (win_y0 + win_y1) * 0.5, 0.0), Vector3(mull_left_w, 0.050, 0.068), 0.6)
		Stairs._append_box_uv(st_mull, Vector3(x_center + (0.0275 + mull_left_w * 0.5), (win_y0 + win_y1) * 0.5, 0.0), Vector3(mull_left_w, 0.050, 0.068), 0.6)
		Stairs._commit_st_mesh(piv, mats, leaf_prefix + "_WindowMullions", st_mull, "timber_beam_dark", frame_tint)

	var st_frame: SurfaceTool = SurfaceTool.new()
	st_frame.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x_hinge_stile: float = side_sign * (stile_w * 0.5)
	var x_meet_stile: float = side_sign * (leaf_w - stile_w * 0.5)
	Stairs._append_box_uv(st_frame, Vector3(x_hinge_stile, y_bot + h_span * 0.5, 0.0), Vector3(stile_w, h_span, 0.130), 1.2)
	Stairs._append_box_uv(st_frame, Vector3(x_meet_stile, y_bot + h_span * 0.5, 0.0), Vector3(stile_w, h_span, 0.130), 1.2)
	var rail_w: float = inner_w + 0.11
	Stairs._append_box_uv(st_frame, Vector3(x_center, y_bot + rail_bot_h * 0.5, 0.0), Vector3(rail_w, rail_bot_h, 0.130), 1.2)
	Stairs._append_box_uv(st_frame, Vector3(x_center, y_top - rail_top_h * 0.5, 0.0), Vector3(rail_w, rail_top_h, 0.130), 1.2)
	var mid_rail_y: float = (win_y0 - rail_mid_h * 0.5) if has_cottage_glass else (y_bot + h_span * 0.44)
	Stairs._append_box_uv(st_frame, Vector3(x_center, mid_rail_y, 0.0), Vector3(rail_w, rail_mid_h, 0.130), 1.2)
	if has_cottage_glass:
		Stairs._append_box_uv(st_frame, Vector3(x_center, win_y1 + 0.0425, 0.0), Vector3(rail_w, 0.085, 0.130), 1.0)
	elif door_style == "cathedral":
		var rib_base_y: float = mid_rail_y + rail_mid_h * 0.5
		var rib_top_y: float = y_top - rail_top_h
		var rib_h: float = maxf(0.40, rib_top_y - rib_base_y)
		var rib_x0: float = side_sign * (stile_w + 0.06)
		var rib_x1: float = side_sign * (leaf_w - stile_w - 0.06)
		Stairs._append_box_uv(st_frame, Vector3(rib_x0, rib_base_y + rib_h * 0.32, 0.0), Vector3(0.065, rib_h * 0.64, 0.126), 1.0)
		Stairs._append_box_uv(st_frame, Vector3(rib_x1, rib_base_y + rib_h * 0.32, 0.0), Vector3(0.065, rib_h * 0.64, 0.126), 1.0)
		var arch_y: float = rib_base_y + rib_h * 0.80
		Stairs._append_box_uv(st_frame, Vector3(x_center, arch_y, 0.0), Vector3(maxf(0.18, inner_w - 0.14), 0.075, 0.128), 1.0)
	if side_sign > 0.0:
		Stairs._append_box_uv(st_frame, Vector3(leaf_w + 0.008, y_bot + h_span * 0.5, 0.0), Vector3(0.096, h_span, 0.178), 1.2)
	Stairs._commit_st_mesh(piv, mats, leaf_prefix + "_Frame", st_frame, "timber_beam_dark", frame_tint)

	var st_iron: SurfaceTool = SurfaceTool.new()
	st_iron.begin(Mesh.PRIMITIVE_TRIANGLES)
	var strap_heights: Array[float] = [y_bot + 0.37, y_bot + h_span * 0.50, y_top - 0.36]
	if has_cottage_glass:
		strap_heights = [y_bot + 0.37, mid_rail_y - 0.01, y_top - 0.13]
	var strap_len: float = clampf(leaf_w * 0.65, 0.35, leaf_w - 0.22)
	var strap_h: float = 0.082 if door_style == "smithy" else 0.068
	var strap_body_len: float = maxf(0.20, strap_len - 0.06)
	var strap_cx: float = side_sign * (0.090 + strap_body_len * 0.5)

	for sh_i: int in range(strap_heights.size()):
		var sy: float = strap_heights[sh_i]
		Stairs._append_box_uv(st_iron, Vector3(side_sign * 0.068, sy, 0.0), Vector3(0.044, strap_h + 0.04, 0.185), 0.6)
		Stairs._append_box_uv(st_iron, Vector3(strap_cx, sy, 0.0), Vector3(strap_body_len, strap_h, 0.175), 0.6)
		var tip_x: float = side_sign * (0.090 + strap_body_len + 0.04)
		Stairs._append_box_uv(st_iron, Vector3(tip_x, sy, 0.0), Vector3(0.08, strap_h * 1.45, 0.175), 0.6)
		for ri: int in range(3):
			var rx_local: float = 0.145 + float(ri) * ((strap_body_len - 0.09) * 0.5)
			Stairs._append_box_uv(st_iron, Vector3(side_sign * rx_local, sy, 0.0), Vector3(0.042, 0.042, 0.220), 0.4)

	if door_style == "smithy":
		var plate_w: float = clampf(leaf_w * 0.22, 0.16, 0.24)
		var plate_h: float = 0.20
		var p_bot_y: float = y_bot + 0.13
		var p_top_y: float = y_top - 0.12
		var plate_cx: float = side_sign * (leaf_w - 0.068 - plate_w * 0.5)
		Stairs._append_box_uv(st_iron, Vector3(plate_cx, p_bot_y, 0.0), Vector3(plate_w, plate_h, 0.175), 0.5)
		Stairs._append_box_uv(st_iron, Vector3(plate_cx, p_top_y, 0.0), Vector3(plate_w, plate_h * 0.90, 0.175), 0.5)
		for p_sgn: float in [-1.0, 1.0]:
			Stairs._append_box_uv(st_iron, Vector3(plate_cx + p_sgn * plate_w * 0.28, p_bot_y, 0.0), Vector3(0.038, 0.038, 0.220), 0.4)
			Stairs._append_box_uv(st_iron, Vector3(plate_cx + p_sgn * plate_w * 0.28, p_top_y, 0.0), Vector3(0.038, 0.038, 0.220), 0.4)

	Stairs._commit_st_mesh(piv, mats, leaf_prefix + "_Iron", st_iron, "curb_stone", iron_tint)

	var st_brass: SurfaceTool = SurfaceTool.new()
	st_brass.begin(Mesh.PRIMITIVE_TRIANGLES)
	var handle_x: float = side_sign * (leaf_w - clampf(stile_w * 0.62, 0.098, 0.128))
	var handle_y: float = y_bot + clampf(h_span * 0.39, 0.95, 1.25)
	Stairs._append_box_uv(st_brass, Vector3(handle_x, handle_y, 0.0), Vector3(0.072, 0.24, 0.175), 0.4)
	for f_sgn: float in [-1.0, 1.0]:
		Stairs._append_box_uv(st_brass, Vector3(handle_x, handle_y + 0.04, f_sgn * 0.105), Vector3(0.045, 0.045, 0.036), 0.3)
		Stairs._append_box_uv(st_brass, Vector3(handle_x, handle_y - 0.06, f_sgn * 0.132), Vector3(0.115, 0.028, 0.028), 0.3)
		Stairs._append_box_uv(st_brass, Vector3(handle_x - 0.048, handle_y - 0.01, f_sgn * 0.132), Vector3(0.024, 0.082, 0.028), 0.3)
		Stairs._append_box_uv(st_brass, Vector3(handle_x + 0.048, handle_y - 0.01, f_sgn * 0.132), Vector3(0.024, 0.082, 0.028), 0.3)

	if door_style == "cathedral":
		var crest_y: float = mid_rail_y + (y_top - rail_top_h - mid_rail_y) * 0.48
		Stairs._append_box_uv(st_brass, Vector3(x_center, crest_y, 0.0), Vector3(0.065, 0.42, 0.128), 0.4)
		Stairs._append_box_uv(st_brass, Vector3(x_center - 0.105, crest_y + 0.06, 0.0), Vector3(0.145, 0.062, 0.128), 0.4)
		Stairs._append_box_uv(st_brass, Vector3(x_center + 0.105, crest_y + 0.06, 0.0), Vector3(0.145, 0.062, 0.128), 0.4)
		Stairs._append_box_uv(st_brass, Vector3(x_center, crest_y + 0.06, 0.0), Vector3(0.11, 0.11, 0.175), 0.4)

	Stairs._commit_st_mesh(piv, mats, leaf_prefix + "_Brass", st_brass, "plaster_warm_ochre", brass_tint)


static func _build_3d_portal_surround(
	door_frame_node: Node3D,
	solid_body: StaticBody3D,
	mats: Materials,
	pname: String,
	local_base_center: Vector3,
	out_yaw_deg: float,
	width_m: float,
	height_m: float,
	door_style: String,
	wall_thick: float = WALL_T
) -> void:
	var jamb_w: float = 0.20
	var jamb_d: float = wall_thick + 0.14
	var jamb_h: float = height_m - 0.05
	var jamb_tex: String = "curb_stone" if door_style != "smithy" else "stone_foundation"
	var jamb_tint: Color = Color(1.04, 1.00, 0.94) if door_style == "cathedral" else (Color(0.76, 0.76, 0.80) if door_style == "smithy" else Color(0.96, 0.93, 0.88))
	var lintel_tex: String = "curb_stone" if door_style == "cathedral" else "timber_beam_dark"
	var lintel_tint: Color = jamb_tint if door_style == "cathedral" else Color.WHITE
	var frame_xf: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(out_yaw_deg)), local_base_center)

	for sgn: float in [-1.0, 1.0]:
		var jx: float = sgn * (width_m * 0.5 - jamb_w * 0.5)
		var j_tag: String = "L" if sgn < 0.0 else "R"
		var st_jamb: SurfaceTool = SurfaceTool.new()
		st_jamb.begin(Mesh.PRIMITIVE_TRIANGLES)
		Stairs._append_box_uv(st_jamb, Vector3(jx, jamb_h * 0.5, 0.0), Vector3(jamb_w, jamb_h, jamb_d), 1.8)
		Stairs._append_box_uv(st_jamb, Vector3(jx, 0.17, 0.0), Vector3(jamb_w + 0.07, 0.30, jamb_d + 0.08), 1.4)
		Stairs._append_box_uv(st_jamb, Vector3(jx, height_m - 0.125, 0.0), Vector3(jamb_w + 0.08, 0.23, jamb_d + 0.08), 1.4)
		Stairs._commit_st_mesh(door_frame_node, mats, "%s_StoneJamb%s" % [pname, j_tag], st_jamb, jamb_tex, jamb_tint)

		if solid_body != null:
			var col_pos: Vector3 = frame_xf * Vector3(jx + sgn * 0.06, height_m * 0.5, 0.0)
			Stairs._add_col_shape(
				solid_body, "%s_JambCol_%d" % [pname, int(sgn)],
				col_pos,
				Vector3(jamb_w + 0.28, height_m, jamb_d + 0.12),
				Vector3(0.0, out_yaw_deg, 0.0)
			)

	var half_wt: float = wall_thick * 0.5
	var emit_wall_relief: Callable = func(st_r: SurfaceTool, cx: float, cy: float, sx: float, sy: float, z_in: float, z_out: float, tile: float) -> void:
		var depth: float = z_out - z_in
		var mid: float = (z_in + z_out) * 0.5
		for z_sgn: float in [-1.0, 1.0]:
			Stairs._append_box_uv(st_r, Vector3(cx, cy, z_sgn * mid), Vector3(sx, sy, depth), tile)

	var st_arch: SurfaceTool = SurfaceTool.new()
	st_arch.begin(Mesh.PRIMITIVE_TRIANGLES)
	var key_bot_y: float = height_m + 0.06
	var key_top_y: float = height_m + (0.63 if door_style == "cathedral" else 0.55)
	emit_wall_relief.call(st_arch, 0.0, (key_bot_y + key_top_y) * 0.5, 0.34, key_top_y - key_bot_y, half_wt + 0.030, half_wt + 0.170, 1.2)
	for vs_sgn: float in [-1.0, 1.0]:
		var vx1: float = vs_sgn * (width_m * 0.22)
		var vx2: float = vs_sgn * (width_m * 0.40)
		var v1_bot: float = height_m + 0.07
		var v1_top: float = height_m + 0.51
		var v2_bot: float = height_m + 0.09
		var v2_top: float = height_m + 0.41
		emit_wall_relief.call(st_arch, vx1, (v1_bot + v1_top) * 0.5, 0.28, v1_top - v1_bot, half_wt + 0.030, half_wt + 0.140, 1.2)
		emit_wall_relief.call(st_arch, vx2, (v2_bot + v2_top) * 0.5, 0.26, v2_top - v2_bot, half_wt + 0.030, half_wt + 0.140, 1.2)

	if door_style == "cathedral":
		emit_wall_relief.call(st_arch, 0.0, height_m + 0.65, width_m * 0.58, 0.20, half_wt, half_wt + 0.080, 1.5)
		emit_wall_relief.call(st_arch, 0.0, height_m + 0.88, 0.20, 0.26, half_wt, half_wt + 0.120, 1.2)

	var clear_w_portal: float = maxf(0.80, width_m - jamb_w * 2.0)
	Stairs._commit_st_mesh(door_frame_node, mats, pname + "_StoneArchTop", st_arch, jamb_tex, jamb_tint)

	var st_thresh: SurfaceTool = SurfaceTool.new()
	st_thresh.begin(Mesh.PRIMITIVE_TRIANGLES)
	Stairs._append_box_uv(st_thresh, Vector3(0.0, -0.006, 0.0), Vector3(clear_w_portal, 0.056, wall_thick + 0.08), 1.4)
	Stairs._commit_st_mesh(door_frame_node, mats, pname + "_ThresholdSill", st_thresh, jamb_tex, jamb_tint)

	var st_lintel: SurfaceTool = SurfaceTool.new()
	st_lintel.begin(Mesh.PRIMITIVE_TRIANGLES)
	emit_wall_relief.call(st_lintel, 0.0, height_m + 0.16, width_m + 0.34, 0.26, half_wt, half_wt + 0.080, 1.8)
	emit_wall_relief.call(st_lintel, 0.0, height_m + 0.37, width_m + 0.52, 0.16, half_wt, half_wt + 0.110, 1.8)
	Stairs._append_box_uv(st_lintel, Vector3(0.0, height_m - 0.070, 0.0), Vector3(maxf(0.40, clear_w_portal - 0.12), 0.060, wall_thick + 0.08), 1.4)
	Stairs._commit_st_mesh(door_frame_node, mats, pname + "_PortalLintel", st_lintel, lintel_tex, lintel_tint)


static func _build_door_assembly(
	vis_parent: Node3D,
	solid_body: StaticBody3D,
	mats: Materials,
	dname: String,
	local_base_center: Vector3,
	side_k: String,
	width_m: float,
	height_m: float,
	door_style: String,
	floor_idx: int = 0,
	swing_sign: float = 1.0
) -> Dictionary:
	var out_yaw_deg: float = Stairs._side_out_yaw_deg(side_k)
	var root: Node3D = Node3D.new()
	root.name = dname
	root.position = local_base_center
	root.rotation_degrees.y = out_yaw_deg
	vis_parent.add_child(root)
	mats.mark_no_batch(root)

	_build_3d_portal_surround(root, solid_body, mats, dname, local_base_center, out_yaw_deg, width_m, height_m, door_style, WALL_T)

	var jamb_inset: float = 0.20
	var clear_w: float = maxf(1.20, width_m - jamb_inset * 2.0)
	var leaf_w: float = clear_w * 0.5 - 0.008
	var leaf_h: float = height_m - 0.085

	var piv_l: Node3D = Node3D.new()
	piv_l.name = "HingeL"
	piv_l.position = Vector3(-clear_w * 0.5, 0.0, 0.0)
	root.add_child(piv_l)
	mats.mark_no_batch(piv_l)
	_build_3d_door_leaf(piv_l, mats, "DoorLeafL", 1.0, leaf_w, leaf_h, door_style)

	var piv_r: Node3D = Node3D.new()
	piv_r.name = "HingeR"
	piv_r.position = Vector3(clear_w * 0.5, 0.0, 0.0)
	root.add_child(piv_r)
	mats.mark_no_batch(piv_r)
	_build_3d_door_leaf(piv_r, mats, "DoorLeafR", -1.0, leaf_w, leaf_h, door_style)

	var closed_body: StaticBody3D = Stairs._make_body(root, dname + "_ClosedCol", LAYER_SOLID, mats)
	Stairs._add_col_shape(closed_body, "Shape", Vector3(0.0, height_m * 0.5, 0.0), Vector3(clear_w, height_m, 0.24))

	return {
		"name": dname,
		"side": side_k,
		"floor_idx": floor_idx,
		"local_pos": local_base_center,
		"width": width_m,
		"height": height_m,
		"swing_sign": swing_sign,
		"piv_l": piv_l,
		"piv_r": piv_r,
		"closed_body": closed_body,
		"open_ratio": 0.0,
		"is_open": false,
	}


# ---------------------------------------------------------------------------
# True Transparent Clear / Stained Mullion Window (ZERO Sky Backdrop Box!)
# ---------------------------------------------------------------------------
static func _build_mullion_window(
	vis_parent: Node3D,
	solid_body: StaticBody3D,
	mats: Materials,
	wname: String,
	local_center: Vector3,
	width_m: float,
	height_m: float,
	along_x: bool,
	is_stained: bool,
	_stained_tint: Color = Color(0.74, 0.86, 0.98, 0.36)
) -> void:
	var frame_d: float = 0.27
	var sill_h: float = 0.10
	var head_h: float = 0.09
	var jamb_w: float = 0.10
	var mull_t: float = 0.068

	var sill_top_y: float = -height_m * 0.5 + sill_h
	var head_bot_y: float = height_m * 0.5 - head_h
	var inner_w: float = maxf(0.30, width_m - jamb_w * 2.0)
	var inner_h: float = maxf(0.30, head_bot_y - sill_top_y)
	var inner_cy: float = (sill_top_y + head_bot_y) * 0.5

	var v_size: Callable = func(sw: float, sh: float, sd: float) -> Vector3:
		return Vector3(sw, sh, sd) if along_x else Vector3(sd, sh, sw)
	var s_off: Callable = func(ds: float, dy: float) -> Vector3:
		return local_center + (Vector3(ds, dy, 0.0) if along_x else Vector3(0.0, dy, ds))

	if is_stained:
		var qw: float = maxf(0.12, (inner_w - mull_t * 0.8) * 0.5)
		var qh: float = maxf(0.12, (inner_h - mull_t * 0.8) * 0.5)
		var qdx: float = (qw + mull_t * 0.6) * 0.5
		var qdy: float = (qh + mull_t * 0.6) * 0.5
		var jewel_defs: Array = [
			["NW", -qdx,  qdy, Color(0.24, 0.56, 0.96, 0.28)],
			["NE",  qdx,  qdy, Color(0.95, 0.64, 0.18, 0.28)],
			["SW", -qdx, -qdy, Color(0.84, 0.30, 0.50, 0.28)],
			["SE",  qdx, -qdy, Color(0.24, 0.78, 0.60, 0.28)],
		]
		for jd_v: Variant in jewel_defs:
			var jd: Array = jd_v as Array
			var qmi: MeshInstance3D = MeshInstance3D.new()
			qmi.name = "%s_WindowGlass_%s" % [wname, str(jd[0])]
			var qmesh: QuadMesh = QuadMesh.new()
			qmesh.size = Vector2(qw, qh)
			qmi.mesh = qmesh
			var qtint: Color = jd[3] as Color
			if mats != null:
				qmi.material_override = mats.get_stained_glass_mat(qtint)
			else:
				qmi.material_override = mats.get_glass_mat(qtint)
			qmi.position = s_off.call(float(jd[1]), inner_cy + float(jd[2])) as Vector3
			if not along_x:
				qmi.rotation_degrees.y = 90.0
			qmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			vis_parent.add_child(qmi)
			mats.mark_no_batch(qmi)
	else:
		var glass_mi: MeshInstance3D = MeshInstance3D.new()
		glass_mi.name = wname + "_WindowGlass"
		var qm: QuadMesh = QuadMesh.new()
		qm.size = Vector2(inner_w, inner_h)
		glass_mi.mesh = qm
		if mats != null:
			glass_mi.material_override = mats.get_clear_window_glass_mat()
		else:
			glass_mi.material_override = mats.get_glass_mat(Color(0.84, 0.93, 1.0, 0.14))
		glass_mi.position = s_off.call(0.0, inner_cy) as Vector3
		if not along_x:
			glass_mi.rotation_degrees.y = 90.0
		glass_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vis_parent.add_child(glass_mi)
		mats.mark_no_batch(glass_mi)

	Stairs._add_vis_box(vis_parent, mats, wname + "_Sill", s_off.call(0.0, -height_m * 0.5 + sill_h * 0.5) as Vector3, v_size.call(inner_w, sill_h, WALL_T + 0.16) as Vector3, "wood_oak_furniture", 2.0)
	Stairs._add_vis_box(vis_parent, mats, wname + "_Head", s_off.call(0.0, height_m * 0.5 - head_h * 0.5) as Vector3, v_size.call(inner_w, head_h, WALL_T + 0.12) as Vector3, "timber_beam_dark", 2.0)
	for sgn: float in [-1.0, 1.0]:
		Stairs._add_vis_box(vis_parent, mats, wname + "_Jamb_%d" % int(sgn), s_off.call(sgn * (width_m * 0.5 - jamb_w * 0.5), 0.0) as Vector3, v_size.call(jamb_w, height_m, frame_d) as Vector3, "timber_beam_dark", 2.0)
	Stairs._add_vis_box(vis_parent, mats, wname + "_VMull", s_off.call(0.0, inner_cy) as Vector3, v_size.call(mull_t, inner_h, 0.13) as Vector3, "timber_beam_dark", 1.5)
	Stairs._add_vis_box(vis_parent, mats, wname + "_HMull", s_off.call(0.0, inner_cy) as Vector3, v_size.call(inner_w, mull_t, 0.07) as Vector3, "timber_beam_dark", 1.5)

	Stairs._add_col_shape(solid_body, wname + "_Col", local_center, v_size.call(width_m, height_m, WALL_T) as Vector3)


# ---------------------------------------------------------------------------
# Reusable 5-Face Woven Rug (Zero Bottom Face -> Zero Z-Fight!)
# ---------------------------------------------------------------------------


static func _build_segmented_wall(
	wain_parent: Node3D,
	upper_parent: Node3D,
	solid_body: StaticBody3D,
	mats: Materials,
	side: String,
	s_min: float,
	s_max: float,
	perp_coord: float,
	y_bot: float,
	y_top: float,
	wall_tex: String,
	plinth_tex: String,
	openings: Array,
	split_ys: Array[float],
	is_cathedral_stained: bool,
	skip_wainscot: bool = false,
	extend_col_bot_y: float = 0.0,
	wain_tex_override: String = "",
	inset_cap_ext: bool = false
) -> Array[Dictionary]:
	var base_side: String = Stairs._normalize_wall_side(side.split("_")[0])
	var along_x: bool = (base_side == "south" or base_side == "north")
	var base_cap_y: float = y_bot + WAINSCOT_H + CUTCAP_H
	var wain_y: float = y_bot + WAINSCOT_H
	var eff_wain_tex: String = wain_tex_override if not wain_tex_override.is_empty() else plinth_tex

	var sorted_ops: Array = openings.duplicate()
	sorted_ops.sort_custom(func(a: Dictionary, c: Dictionary) -> bool:
		var ay: float = float(a["y0"])
		var cy: float = float(c["y0"])
		if absf(ay - cy) > 0.05:
			return ay < cy
		return float(a["s0"]) < float(c["s0"])
	)

	var emit_wall_rect: Callable = func(tag: String, rs0: float, rs1: float, ry0: float, ry1: float, add_col: bool) -> void:
		var span: float = rs1 - rs0
		var rh: float = ry1 - ry0
		if span < 0.025 or rh < 0.025:
			return
		var smid: float = (rs0 + rs1) * 0.5
		var pos_fn: Callable = func(ymid: float) -> Vector3:
			return Vector3(smid, ymid, perp_coord) if along_x else Vector3(perp_coord, ymid, smid)
		var sz_fn: Callable = func(thick: float, h_val: float) -> Vector3:
			return Vector3(span, h_val, thick) if along_x else Vector3(thick, h_val, span)

		var upper_start: float = y_bot if skip_wainscot else base_cap_y
		if not skip_wainscot:
			if ry0 < wain_y:
				var wy1: float = minf(ry1, wain_y)
				Stairs._add_vis_box(
					wain_parent, mats, "%s_%s_Wain" % [side, tag],
					pos_fn.call((ry0 + wy1) * 0.5) as Vector3,
					sz_fn.call(WALL_T, wy1 - ry0) as Vector3,
					eff_wain_tex, 3.0
				)
			if ry0 < base_cap_y and ry1 > wain_y:
				var cy0: float = maxf(ry0, wain_y)
				var cy1: float = minf(ry1, base_cap_y)
				var cap_s0: float = maxf(rs0, s_min + 0.06)
				var cap_s1: float = minf(rs1, s_max - 0.06)
				var cap_span: float = cap_s1 - cap_s0
				if cy1 - cy0 > 0.01 and cap_span > 0.025:
					var cap_smid: float = (cap_s0 + cap_s1) * 0.5
					if inset_cap_ext:
						# Inset 2F dark cutcap >= 0.035m inside exterior wall face; wall_tex fascia covers exterior flush
						var out_sign_w: float = 1.0 if (base_side == "south" or base_side == "east") else -1.0
						var ext_inset: float = 0.035
						var int_out: float = 0.04
						var cap_t: float = WALL_T - ext_inset + int_out
						var cap_perp: float = perp_coord - out_sign_w * ((ext_inset + int_out) * 0.5)
						var cap_pos_in: Vector3 = Vector3(cap_smid, (cy0 + cy1) * 0.5, cap_perp) if along_x else Vector3(cap_perp, (cy0 + cy1) * 0.5, cap_smid)
						var cap_sz_in: Vector3 = Vector3(cap_span, cy1 - cy0, cap_t) if along_x else Vector3(cap_t, cy1 - cy0, cap_span)
						Stairs._add_cutcap_box(wain_parent, mats, "%s_%s_Cap" % [side, tag], cap_pos_in, cap_sz_in)
						var ext_t: float = 0.032
						var ext_perp: float = perp_coord + out_sign_w * (WALL_T * 0.5 - ext_t * 0.5)
						_build_wall_band_mesh(
							upper_parent, mats, "%s_%s_CapExt" % [side, tag],
							Vector3(smid, (cy0 + cy1) * 0.5, ext_perp) if along_x else Vector3(ext_perp, (cy0 + cy1) * 0.5, smid),
							sz_fn.call(ext_t, cy1 - cy0) as Vector3,
							along_x, rs0, rs1, cy0, cy1, upper_start, y_top, split_ys, s_min, wall_tex
						)
					else:
						var cap_pos: Vector3 = Vector3(cap_smid, (cy0 + cy1) * 0.5, perp_coord) if along_x else Vector3(perp_coord, (cy0 + cy1) * 0.5, cap_smid)
						var cap_sz: Vector3 = Vector3(cap_span, cy1 - cy0, WALL_T + 0.08) if along_x else Vector3(WALL_T + 0.08, cy1 - cy0, cap_span)
						Stairs._add_cutcap_box(wain_parent, mats, "%s_%s_Cap" % [side, tag], cap_pos, cap_sz)

		if ry1 > upper_start:
			var uy0: float = maxf(ry0, upper_start)
			var uy1: float = ry1
			if uy1 - uy0 > 0.02:
				_build_wall_band_mesh(
					upper_parent, mats, "%s_%s_Upper" % [side, tag],
					pos_fn.call((uy0 + uy1) * 0.5) as Vector3,
					sz_fn.call(WALL_T, uy1 - uy0) as Vector3,
					along_x, rs0, rs1, uy0, uy1, upper_start, y_top, split_ys, s_min, wall_tex
				)

		if add_col and solid_body != null:
			var col_y0: float = extend_col_bot_y if (ry0 <= y_bot + 0.02 and extend_col_bot_y < ry0) else ry0
			var col_h: float = ry1 - col_y0
			Stairs._add_col_shape(
				solid_body, "%s_%s_Col" % [side, tag],
				pos_fn.call((col_y0 + ry1) * 0.5) as Vector3,
				sz_fn.call(WALL_T, col_h) as Vector3
			)

	var built_doors: Array[Dictionary] = []
	var op_holes: Array[Rect2] = []
	var op_idx: int = 0
	for op_v: Variant in sorted_ops:
		var od: Dictionary = op_v as Dictionary
		var os0: float = clampf(float(od["s0"]), s_min + 0.04, s_max - 0.14)
		var os1: float = clampf(float(od["s1"]), os0 + 0.10, s_max - 0.04)
		var oy0: float = clampf(float(od["y0"]), y_bot, y_top - 0.10)
		var oy1: float = clampf(float(od["y1"]), oy0 + 0.10, y_top)
		op_holes.append(Rect2(os0, oy0, os1 - os0, oy1 - oy0))

		var omid: float = (os0 + os1) * 0.5
		if str(od["kind"]) == "door":
			var base_pos: Vector3 = Vector3(omid, oy0, perp_coord) if along_x else Vector3(perp_coord, oy0, omid)
			var d_style: String = str(od.get("style", "tavern"))
			var dname: String = "%s_Door_%d_%d" % [side, int(od.get("floor_idx", 0)), op_idx]
			var d_ref: Dictionary = _build_door_assembly(
				upper_parent, solid_body, mats, dname, base_pos, base_side,
				os1 - os0, oy1 - oy0, d_style, int(od.get("floor_idx", 0)), float(od.get("swing_sign", 1.0))
			)
			built_doors.append(d_ref)
		else:
			var opos: Vector3 = Vector3(omid, (oy0 + oy1) * 0.5, perp_coord) if along_x else Vector3(perp_coord, (oy0 + oy1) * 0.5, omid)
			var wtex_s: String = str(od.get("tex", ""))
			var use_stained: bool = is_cathedral_stained or ("stained" in wtex_s)
			var st_tint: Color = Color(0.58, 0.78, 0.98, 0.36) if (op_idx % 2 == 0) else Color(0.96, 0.78, 0.46, 0.36)
			_build_mullion_window(
				upper_parent, solid_body, mats,
				"%s_Win_%d" % [side, op_idx],
				opos, os1 - os0, oy1 - oy0, along_x, use_stained, st_tint
			)
		op_idx += 1

	var wall_base_rect: Rect2 = Rect2(s_min, y_bot, s_max - s_min, y_top - y_bot)
	var wall_pieces: Array[Rect2] = Stairs._subtract_rects_from_rect(wall_base_rect, op_holes, 0.025)
	for pi: int in range(wall_pieces.size()):
		var pr: Rect2 = wall_pieces[pi]
		emit_wall_rect.call("Seg_%d" % pi, pr.position.x, pr.end.x, pr.position.y, pr.end.y, true)

	return built_doors


static func _generate_default_windows(
	W: float,
	D: float,
	floors: Array[Dictionary],
	door_x: float,
	door_w: float
) -> Array[Dictionary]:
	var wins: Array[Dictionary] = []
	for f: Dictionary in floors:
		var fi: int = int(f.get("idx", 0))
		if fi < 0:
			continue
		var fy: float = float(f.get("y_local", 0.0))
		var ch: float = float(f.get("ceil_h", 4.4))
		var wy: float = fy + clampf(ch * 0.48, 1.65, 2.25)
		var wh: float = clampf(ch * 0.38, 1.35, 1.85)
		if W >= 16.0:
			for ox: float in [-W * 0.30, 0.0, W * 0.30]:
				wins.append({"wall": "north", "offset": ox, "y": wy, "w": 1.80, "h": wh, "floor_idx": fi})
				if fi >= 1 or absf(ox - door_x) > door_w * 0.5 + 1.25:
					wins.append({"wall": "south", "offset": ox, "y": wy, "w": 1.75, "h": wh, "floor_idx": fi})
		else:
			for ox: float in [-W * 0.26, W * 0.26]:
				wins.append({"wall": "north", "offset": ox, "y": wy, "w": 1.65, "h": wh, "floor_idx": fi})
				if fi >= 1 or absf(ox - door_x) > door_w * 0.5 + 1.05:
					wins.append({"wall": "south", "offset": ox, "y": wy, "w": 1.55, "h": wh, "floor_idx": fi})
		for side: String in ["west", "east"]:
			if D >= 12.0:
				for oz: float in [-D * 0.24, D * 0.24]:
					wins.append({"wall": side, "offset": oz, "y": wy, "w": 1.70, "h": wh, "floor_idx": fi})
			else:
				wins.append({"wall": side, "offset": 0.0, "y": wy, "w": 1.70, "h": wh, "floor_idx": fi})
	return wins


# ---------------------------------------------------------------------------
# Unified Roof + Vaulted Interior Ceiling Builder (Zero Flat-Box Soffit!)
# ---------------------------------------------------------------------------
static func _build_pitched_roof_and_vaulted_ceiling(
	roof_ceiling_grp: Node3D,
	solid_body: StaticBody3D,
	mats: Materials,
	W: float, D: float, wall_top_y: float, roof_h: float, ceiling_ridge_h: float,
	roof_tex: String, wall_tex: String, rafter_tex: String, plinth_tex: String,
	has_dormers: bool, has_chimney: bool, chimney_xz: Vector2
) -> void:
	var over_w: float = W + 1.10
	var over_d: float = D + 1.10
	var ridge_along_x: bool = W >= D
	var ohx: float = over_w * 0.5
	var ohz: float = over_d * 0.5
	var roof_base_y: float = wall_top_y + 0.04

	var st_roof: SurfaceTool = SurfaceTool.new()
	st_roof.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_gable_ext: SurfaceTool = SurfaceTool.new()
	st_gable_ext.begin(Mesh.PRIMITIVE_TRIANGLES)

	if ridge_along_x:
		var slope_len: float = sqrt(ohz * ohz + roof_h * roof_h)
		var u_w: float = over_w / 3.8
		var v_s: float = slope_len / 3.8
		var n_pos: Vector3 = Vector3(0.0, ohz, roof_h).normalized()
		var n_neg: Vector3 = Vector3(0.0, ohz, -roof_h).normalized()
		Stairs._emit_quad(st_roof, Vector3(-ohx, roof_base_y, ohz), Vector3(-ohx, roof_base_y + roof_h, 0.0), Vector3(ohx, roof_base_y + roof_h, 0.0), Vector3(ohx, roof_base_y, ohz), n_pos, Vector2(0, v_s), Vector2(0, 0), Vector2(u_w, 0), Vector2(u_w, v_s))
		Stairs._emit_quad(st_roof, Vector3(ohx, roof_base_y, -ohz), Vector3(ohx, roof_base_y + roof_h, 0.0), Vector3(-ohx, roof_base_y + roof_h, 0.0), Vector3(-ohx, roof_base_y, -ohz), n_neg, Vector2(0, v_s), Vector2(0, 0), Vector2(u_w, 0), Vector2(u_w, v_s))
		var gx: float = W * 0.5 - 0.02
		var gz_eave: float = ohz - 0.04
		Stairs._emit_tri(st_gable_ext, Vector3(gx, roof_base_y, gz_eave), Vector3(gx, roof_base_y + roof_h, 0.0), Vector3(gx, roof_base_y, -gz_eave), Vector3(1, 0, 0), Vector2(0, roof_h / 3.8), Vector2(gz_eave / 3.8, 0), Vector2(over_d / 3.8, roof_h / 3.8))
		Stairs._emit_tri(st_gable_ext, Vector3(-gx, roof_base_y, -gz_eave), Vector3(-gx, roof_base_y + roof_h, 0.0), Vector3(-gx, roof_base_y, gz_eave), Vector3(-1, 0, 0), Vector2(0, roof_h / 3.8), Vector2(gz_eave / 3.8, 0), Vector2(over_d / 3.8, roof_h / 3.8))
	else:
		var slope_len: float = sqrt(ohx * ohx + roof_h * roof_h)
		var u_d: float = over_d / 3.8
		var v_s: float = slope_len / 3.8
		var n_pos: Vector3 = Vector3(roof_h, ohx, 0.0).normalized()
		var n_neg: Vector3 = Vector3(-roof_h, ohx, 0.0).normalized()
		Stairs._emit_quad(st_roof, Vector3(ohx, roof_base_y, ohz), Vector3(0.0, roof_base_y + roof_h, ohz), Vector3(0.0, roof_base_y + roof_h, -ohz), Vector3(ohx, roof_base_y, -ohz), n_pos, Vector2(0, v_s), Vector2(0, 0), Vector2(u_d, 0), Vector2(u_d, v_s))
		Stairs._emit_quad(st_roof, Vector3(-ohx, roof_base_y, -ohz), Vector3(0.0, roof_base_y + roof_h, -ohz), Vector3(0.0, roof_base_y + roof_h, ohz), Vector3(-ohx, roof_base_y, ohz), n_neg, Vector2(0, v_s), Vector2(0, 0), Vector2(u_d, 0), Vector2(u_d, v_s))
		var gz: float = D * 0.5 - 0.02
		var gx_eave: float = ohx - 0.04
		Stairs._emit_tri(st_gable_ext, Vector3(-gx_eave, roof_base_y, gz), Vector3(0.0, roof_base_y + roof_h, gz), Vector3(gx_eave, roof_base_y, gz), Vector3(0, 0, 1), Vector2(0, roof_h / 3.8), Vector2(gx_eave / 3.8, 0), Vector2(over_w / 3.8, roof_h / 3.8))
		Stairs._emit_tri(st_gable_ext, Vector3(gx_eave, roof_base_y, -gz), Vector3(0.0, roof_base_y + roof_h, -gz), Vector3(-gx_eave, roof_base_y, -gz), Vector3(0, 0, -1), Vector2(0, roof_h / 3.8), Vector2(gx_eave / 3.8, 0), Vector2(over_w / 3.8, roof_h / 3.8))

	Stairs._commit_st_mesh(roof_ceiling_grp, mats, "MainGableRoof", st_roof, roof_tex, Color.WHITE, false, false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, true)
	Stairs._commit_st_mesh(roof_ceiling_grp, mats, "MainGableRoof_Gable", st_gable_ext, wall_tex, Color.WHITE)

	if ridge_along_x:
		Stairs._add_vis_box(roof_ceiling_grp, mats, "RoofRidgeCap", Vector3(0.0, roof_base_y + roof_h + 0.10, 0.0), Vector3(over_w + 0.12, 0.18, 0.36), roof_tex, 3.0)
		for sgn: float in [-1.0, 1.0]:
			Stairs._add_vis_box(roof_ceiling_grp, mats, "RoofEaveFascia_%d" % int(sgn), Vector3(0.0, wall_top_y - 0.04, sgn * ohz), Vector3(over_w + 0.12, 0.18, 0.14), rafter_tex, 3.0)
	else:
		Stairs._add_vis_box(roof_ceiling_grp, mats, "RoofRidgeCap", Vector3(0.0, roof_base_y + roof_h + 0.10, 0.0), Vector3(0.36, 0.18, over_d + 0.12), roof_tex, 3.0)
		for sgn: float in [-1.0, 1.0]:
			Stairs._add_vis_box(roof_ceiling_grp, mats, "RoofEaveFascia_%d" % int(sgn), Vector3(sgn * ohx, wall_top_y - 0.04, 0.0), Vector3(0.14, 0.18, over_d + 0.12), rafter_tex, 3.0)

	if has_dormers:
		var dx_off: float = minf(W * 0.28, 4.8)
		for sgn_x: float in [-1.0, 1.0]:
			for sgn_z: float in [-1.0, 1.0]:
				var yaw_d: float = 0.0 if sgn_z > 0.0 else 180.0
				var dorm: Node3D = Prop3DLib.add_3d_roof_dormer(
					roof_ceiling_grp, mats, "RoofDormer_%d_%d" % [int(sgn_x), int(sgn_z)],
					Vector3(sgn_x * dx_off, wall_top_y + 0.34, sgn_z * (D * 0.32)), yaw_d, 1.08, roof_tex, wall_tex
				)
				if dorm != null:
					mats.mark_no_batch(dorm)

	if has_chimney:
		var cx: float = clampf(chimney_xz.x, -W * 0.5 + 0.70, W * 0.5 - 0.70)
		var cz: float = clampf(chimney_xz.y, -D * 0.5 + 0.70, D * 0.5 - 0.70)
		var ch_bot: float = wall_top_y + 0.08
		var ch_top: float = roof_base_y + roof_h + 1.15
		var ch_h: float = ch_top - ch_bot
		Stairs._add_vis_box(roof_ceiling_grp, mats, "RoofChimneyStack", Vector3(cx, ch_bot + ch_h * 0.5, cz), Vector3(0.96, ch_h, 0.96), "hearth_brick_stone", 2.5)
		Stairs._add_vis_box(roof_ceiling_grp, mats, "RoofChimneyCap", Vector3(cx, ch_top + 0.11, cz), Vector3(1.18, 0.22, 1.18), plinth_tex, 2.0)

	var chx: float = (W + 0.24) * 0.5
	var chz: float = (D + 0.24) * 0.5
	var deck_thick: float = 0.12

	var st_deck: SurfaceTool = SurfaceTool.new()
	st_deck.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_gable_int: SurfaceTool = SurfaceTool.new()
	st_gable_int.begin(Mesh.PRIMITIVE_TRIANGLES)

	if ridge_along_x:
		var slope_len: float = sqrt(chz * chz + ceiling_ridge_h * ceiling_ridge_h)
		var u_w: float = (W + 0.24) / 3.2
		var v_s: float = slope_len / 3.2
		var n_pos: Vector3 = Vector3(0.0, chz, ceiling_ridge_h).normalized()
		var n_neg: Vector3 = Vector3(0.0, chz, -ceiling_ridge_h).normalized()
		Stairs._emit_quad(st_deck, Vector3(chx, wall_top_y, chz), Vector3(chx, wall_top_y + ceiling_ridge_h, 0.0), Vector3(-chx, wall_top_y + ceiling_ridge_h, 0.0), Vector3(-chx, wall_top_y, chz), -n_pos, Vector2(u_w, v_s), Vector2(u_w, 0), Vector2(0, 0), Vector2(0, v_s))
		Stairs._emit_quad(st_deck, Vector3(-chx, wall_top_y, -chz), Vector3(-chx, wall_top_y + ceiling_ridge_h, 0.0), Vector3(chx, wall_top_y + ceiling_ridge_h, 0.0), Vector3(chx, wall_top_y, -chz), -n_neg, Vector2(0, v_s), Vector2(0, 0), Vector2(u_w, 0), Vector2(u_w, v_s))
		Stairs._emit_quad(st_deck, Vector3(-chx, wall_top_y + deck_thick, chz), Vector3(-chx, wall_top_y + ceiling_ridge_h + deck_thick, 0.0), Vector3(chx, wall_top_y + ceiling_ridge_h + deck_thick, 0.0), Vector3(chx, wall_top_y + deck_thick, chz), n_pos, Vector2(0, v_s), Vector2(0, 0), Vector2(u_w, 0), Vector2(u_w, v_s))
		Stairs._emit_quad(st_deck, Vector3(chx, wall_top_y + deck_thick, -chz), Vector3(chx, wall_top_y + ceiling_ridge_h + deck_thick, 0.0), Vector3(-chx, wall_top_y + ceiling_ridge_h + deck_thick, 0.0), Vector3(-chx, wall_top_y + deck_thick, -chz), n_neg, Vector2(0, v_s), Vector2(0, 0), Vector2(u_w, 0), Vector2(u_w, v_s))
		var gw_x: float = W * 0.5 - 0.30
		Stairs._emit_tri(st_gable_int, Vector3(gw_x, wall_top_y, -chz), Vector3(gw_x, wall_top_y + ceiling_ridge_h, 0.0), Vector3(gw_x, wall_top_y, chz), Vector3(-1, 0, 0), Vector2(0, 1), Vector2(0.5, 0), Vector2(1, 1))
		Stairs._emit_tri(st_gable_int, Vector3(-gw_x, wall_top_y, chz), Vector3(-gw_x, wall_top_y + ceiling_ridge_h, 0.0), Vector3(-gw_x, wall_top_y, -chz), Vector3(1, 0, 0), Vector2(0, 1), Vector2(0.5, 0), Vector2(1, 1))
	else:
		var slope_len: float = sqrt(chx * chx + ceiling_ridge_h * ceiling_ridge_h)
		var u_d: float = (D + 0.24) / 3.2
		var v_s: float = slope_len / 3.2
		var n_pos: Vector3 = Vector3(ceiling_ridge_h, chx, 0.0).normalized()
		var n_neg: Vector3 = Vector3(-ceiling_ridge_h, chx, 0.0).normalized()
		Stairs._emit_quad(st_deck, Vector3(chx, wall_top_y, -chz), Vector3(0.0, wall_top_y + ceiling_ridge_h, -chz), Vector3(0.0, wall_top_y + ceiling_ridge_h, chz), Vector3(chx, wall_top_y, chz), -n_pos, Vector2(u_d, v_s), Vector2(u_d, 0), Vector2(0, 0), Vector2(0, v_s))
		Stairs._emit_quad(st_deck, Vector3(-chx, wall_top_y, chz), Vector3(0.0, wall_top_y + ceiling_ridge_h, chz), Vector3(0.0, wall_top_y + ceiling_ridge_h, -chz), Vector3(-chx, wall_top_y, -chz), -n_neg, Vector2(0, v_s), Vector2(0, 0), Vector2(u_d, 0), Vector2(u_d, v_s))
		Stairs._emit_quad(st_deck, Vector3(chx, wall_top_y + deck_thick, chz), Vector3(0.0, wall_top_y + ceiling_ridge_h + deck_thick, chz), Vector3(0.0, wall_top_y + ceiling_ridge_h + deck_thick, -chz), Vector3(chx, wall_top_y + deck_thick, -chz), n_pos, Vector2(0, v_s), Vector2(0, 0), Vector2(u_d, 0), Vector2(u_d, v_s))
		Stairs._emit_quad(st_deck, Vector3(-chx, wall_top_y + deck_thick, -chz), Vector3(0.0, wall_top_y + ceiling_ridge_h + deck_thick, -chz), Vector3(0.0, wall_top_y + ceiling_ridge_h + deck_thick, chz), Vector3(-chx, wall_top_y + deck_thick, chz), n_neg, Vector2(0, v_s), Vector2(0, 0), Vector2(u_d, 0), Vector2(u_d, v_s))
		var gw_z: float = D * 0.5 - 0.30
		Stairs._emit_tri(st_gable_int, Vector3(chx, wall_top_y, gw_z), Vector3(0.0, wall_top_y + ceiling_ridge_h, gw_z), Vector3(-chx, wall_top_y, gw_z), Vector3(0, 0, -1), Vector2(0, 1), Vector2(0.5, 0), Vector2(1, 1))
		Stairs._emit_tri(st_gable_int, Vector3(-chx, wall_top_y, -gw_z), Vector3(0.0, wall_top_y + ceiling_ridge_h, -gw_z), Vector3(chx, wall_top_y, -gw_z), Vector3(0, 0, 1), Vector2(0, 1), Vector2(0.5, 0), Vector2(1, 1))

	Stairs._commit_st_mesh(roof_ceiling_grp, mats, "CeilingDeck", st_deck, "wood_planks_oak", Color(0.88, 0.74, 0.58), false, false, 0.08, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	Stairs._commit_st_mesh(roof_ceiling_grp, mats, "CeilingGables", st_gable_int, wall_tex, Color(0.96, 0.92, 0.86), false, false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	if ridge_along_x:
		Stairs._add_vis_box(roof_ceiling_grp, mats, "CeilingRidgeBeam", Vector3(0.0, wall_top_y + ceiling_ridge_h - 0.16, 0.0), Vector3(W - 0.44, 0.28, 0.30), rafter_tex, 3.0)
		var n_trusses: int = maxi(3, int(round(W / 4.0)))
		var slope_rad: float = atan2(ceiling_ridge_h, chz)
		var rafter_len: float = sqrt(chz * chz + ceiling_ridge_h * ceiling_ridge_h) - 0.35
		for ti: int in range(n_trusses):
			var tx: float = lerpf(-W * 0.38, W * 0.38, float(ti) / float(maxi(1, n_trusses - 1)))
			Stairs._add_vis_box(roof_ceiling_grp, mats, "CeilingTieBeam_%d" % ti, Vector3(tx, wall_top_y - 0.16, 0.0), Vector3(0.24, 0.26, D - 0.78), rafter_tex, 3.0)
			var kp_bot: float = wall_top_y
			var kp_top: float = wall_top_y + ceiling_ridge_h - 0.34
			if kp_top - kp_bot > 0.20:
				Stairs._add_vis_box(roof_ceiling_grp, mats, "CeilingKingPost_%d" % ti, Vector3(tx, (kp_bot + kp_top) * 0.5, 0.0), Vector3(0.20, kp_top - kp_bot, 0.20), rafter_tex, 2.0)
			for sgn: float in [-1.0, 1.0]:
				var r_mi: MeshInstance3D = Stairs._add_vis_box(
					roof_ceiling_grp, mats, "CeilingRafter_%d_%d" % [ti, int(sgn)],
					Vector3(tx, wall_top_y + ceiling_ridge_h * 0.5 - 0.14, sgn * chz * 0.5),
					Vector3(0.18, 0.18, rafter_len), rafter_tex, 2.5
				)
				r_mi.rotation.x = sgn * slope_rad
		for si: int in range(n_trusses - 1):
			var x0: float = lerpf(-W * 0.38, W * 0.38, float(si) / float(maxi(1, n_trusses - 1)))
			var x1: float = lerpf(-W * 0.38, W * 0.38, float(si + 1) / float(maxi(1, n_trusses - 1)))
			var sx: float = (x0 + x1) * 0.5
			var bay_w: float = maxf(0.80, absf(x1 - x0) - 0.52)
			for sgn: float in [-1.0, 1.0]:
				var sk_mi: MeshInstance3D = Stairs._add_vis_box(
					roof_ceiling_grp, mats, "CeilingSkylight_%d_%d" % [si, int(sgn)],
					Vector3(sx, wall_top_y + ceiling_ridge_h * 0.60 - 0.07, sgn * chz * 0.40),
					Vector3(bay_w, 0.05, minf(1.80, chz * 0.46)),
					"window_warm_leaded", 1.6, Color(1.15, 1.06, 0.88), 0.0, false, false, 0.36,
					GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				)
				sk_mi.rotation.x = sgn * slope_rad
	else:
		Stairs._add_vis_box(roof_ceiling_grp, mats, "CeilingRidgeBeam", Vector3(0.0, wall_top_y + ceiling_ridge_h - 0.16, 0.0), Vector3(0.30, 0.28, D - 0.44), rafter_tex, 3.0)
		var n_trusses: int = maxi(3, int(round(D / 4.0)))
		var slope_rad: float = atan2(ceiling_ridge_h, chx)
		var rafter_len: float = sqrt(chx * chx + ceiling_ridge_h * ceiling_ridge_h) - 0.35
		for ti: int in range(n_trusses):
			var tz: float = lerpf(-D * 0.38, D * 0.38, float(ti) / float(maxi(1, n_trusses - 1)))
			Stairs._add_vis_box(roof_ceiling_grp, mats, "CeilingTieBeam_%d" % ti, Vector3(0.0, wall_top_y - 0.16, tz), Vector3(W - 0.78, 0.26, 0.24), rafter_tex, 3.0)
			var kp_bot: float = wall_top_y
			var kp_top: float = wall_top_y + ceiling_ridge_h - 0.34
			if kp_top - kp_bot > 0.20:
				Stairs._add_vis_box(roof_ceiling_grp, mats, "CeilingKingPost_%d" % ti, Vector3(0.0, (kp_bot + kp_top) * 0.5, tz), Vector3(0.20, kp_top - kp_bot, 0.20), rafter_tex, 2.0)
			for sgn: float in [-1.0, 1.0]:
				var r_mi: MeshInstance3D = Stairs._add_vis_box(
					roof_ceiling_grp, mats, "CeilingRafter_%d_%d" % [ti, int(sgn)],
					Vector3(sgn * chx * 0.5, wall_top_y + ceiling_ridge_h * 0.5 - 0.14, tz),
					Vector3(rafter_len, 0.18, 0.18), rafter_tex, 2.5
				)
				r_mi.rotation.z = -sgn * slope_rad
		for si: int in range(n_trusses - 1):
			var z0: float = lerpf(-D * 0.38, D * 0.38, float(si) / float(maxi(1, n_trusses - 1)))
			var z1: float = lerpf(-D * 0.38, D * 0.38, float(si + 1) / float(maxi(1, n_trusses - 1)))
			var sz: float = (z0 + z1) * 0.5
			var bay_d: float = maxf(0.80, absf(z1 - z0) - 0.52)
			for sgn: float in [-1.0, 1.0]:
				var sk_mi: MeshInstance3D = Stairs._add_vis_box(
					roof_ceiling_grp, mats, "CeilingSkylight_%d_%d" % [si, int(sgn)],
					Vector3(sgn * chx * 0.40, wall_top_y + ceiling_ridge_h * 0.60 - 0.07, sz),
					Vector3(minf(1.80, chx * 0.46), 0.05, bay_d),
					"window_warm_leaded", 1.6, Color(1.15, 1.06, 0.88), 0.0, false, false, 0.36,
					GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				)
				sk_mi.rotation.z = -sgn * slope_rad

	if solid_body != null:
		Stairs._add_col_shape(solid_body, "CeilingRidge_Col", Vector3(0.0, roof_base_y + roof_h * 0.55, 0.0), Vector3(W, roof_h * 0.70, D))


static func _build_flat_coffered_ceiling(
	roof_ceiling_grp: Node3D,
	mats: Materials,
	W: float, D: float, total_h: float, rafter_tex: String
) -> void:
	var deck_bot_y: float = total_h - 0.185
	var n_beams_x: int = maxi(3, int(round(W / 4.2)))
	var n_beams_z: int = maxi(3, int(round(D / 4.2)))
	for xi: int in range(n_beams_x):
		var tx: float = lerpf(-W * 0.38, W * 0.38, float(xi) / float(maxi(1, n_beams_x - 1)))
		Stairs._add_vis_box(
			roof_ceiling_grp, mats, "CeilingCofferedBeamX_%d" % xi,
			Vector3(tx, deck_bot_y - 0.12, 0.0),
			Vector3(0.24, 0.24, D - 0.74), rafter_tex, 3.0
		)
	for zi: int in range(n_beams_z):
		var tz: float = lerpf(-D * 0.38, D * 0.38, float(zi) / float(maxi(1, n_beams_z - 1)))
		Stairs._add_vis_box(
			roof_ceiling_grp, mats, "CeilingCofferedBeamZ_%d" % zi,
			Vector3(0.0, deck_bot_y - 0.12, tz),
			Vector3(W - 0.74, 0.16, 0.20), rafter_tex, 3.0
		)


# ---------------------------------------------------------------------------
# 1. UNIFIED IN-PLACE MULTI-FLOOR BUILDING API
# ---------------------------------------------------------------------------
static func build_in_place_building(parent: Node3D, mats: Materials, cfg: Dictionary) -> Dictionary:
	var bid: String = str(cfg.get("id", "building"))
	var name_zh: String = str(cfg.get("name_zh", bid))
	var ground_center: Vector3 = Stairs._to_vec3(cfg.get("center", Vector3.ZERO), Vector3.ZERO)
	var plinth_y: float = float(cfg.get("plinth_y", FLOOR_PLINTH_Y))
	var floor_center: Vector3 = ground_center + Vector3(0.0, plinth_y, 0.0)

	var yaw_deg: float = 0.0
	if cfg.has("face_target_xz"):
		var tgt: Vector2 = Stairs._to_vec2(cfg["face_target_xz"], Vector2.ZERO)
		yaw_deg = rad_to_deg(atan2(tgt.x - ground_center.x, tgt.y - ground_center.z))
	elif cfg.has("yaw_deg"):
		yaw_deg = float(cfg["yaw_deg"])
	else:
		yaw_deg = rad_to_deg(atan2(-ground_center.x, -ground_center.z))

	var def_sz: Vector3 = Vector3(20.0, 8.8, 16.0)
	var sz_vec: Vector3 = Stairs._to_vec3(cfg.get("size", cfg.get("int_size", cfg.get("ext_size", def_sz))), def_sz)
	var W: float = maxf(8.0, float(cfg.get("width", sz_vec.x)))
	var D: float = maxf(8.0, float(cfg.get("depth", sz_vec.z)))

	var floors: Array[Dictionary] = []
	var raw_floors: Variant = cfg.get("floors", [])
	if raw_floors is Array and not (raw_floors as Array).is_empty():
		for fv: Variant in (raw_floors as Array):
			if fv is Dictionary:
				floors.append((fv as Dictionary).duplicate())
	else:
		floors.append({"idx": 0, "code": "1F", "label_zh": "1F 大厅", "y_local": 0.0, "ceil_h": 4.4})
		floors.append({"idx": 1, "code": "2F", "label_zh": "2F 环廊", "y_local": 4.4, "ceil_h": 4.4})
	floors.sort_custom(func(a: Dictionary, c: Dictionary) -> bool: return int(a.get("idx", 0)) < int(c.get("idx", 0)))

	var top_floor_d: Dictionary = floors[floors.size() - 1]
	var max_floor_top: float = float(top_floor_d.get("y_local", 0.0)) + float(top_floor_d.get("ceil_h", 4.4))
	var total_h: float = maxf(float(cfg.get("total_h", sz_vec.y)), max_floor_top)

	var has_b1: bool = false
	var b1_y: float = -4.2
	var floor_2f_y: float = 4.4
	var has_2f: bool = false
	for f: Dictionary in floors:
		var f_i: int = int(f.get("idx", 0))
		if f_i < 0:
			has_b1 = true
			b1_y = float(f.get("y_local", -4.2))
		elif f_i == 1:
			has_2f = true
			floor_2f_y = float(f.get("y_local", 4.4))

	var has_basement_cutout: bool = bool(cfg.get("has_basement_cutout", has_b1))
	var has_rooftop_garden: bool = bool(cfg.get("has_rooftop_garden", false))
	var rooftop_label_zh: String = str(cfg.get("rooftop_label_zh", "顶楼空中花园"))
	var roof_h: float = maxf(2.6, float(cfg.get("roof_h", clampf(minf(W, D) * 0.22, 3.0, 4.2))))
	var ceiling_ridge_h: float = clampf(minf(W, D) * 0.11, 1.25, 1.75)

	var wall_tex: String = str(cfg.get("wall_tex", "plaster_timber_cream"))
	var lower_wall_tex: String = str(cfg.get("lower_wall_tex", wall_tex))
	var plinth_tex: String = str(cfg.get("plinth_tex", "stone_foundation"))
	var roof_tex: String = str(cfg.get("roof_tex", "roof_terracotta"))
	var floor_tex: String = str(cfg.get("floor_tex", "wood_planks_oak"))
	var floor_2f_tex: String = str(cfg.get("floor_2f_tex", floor_tex))
	var basement_wall_tex: String = str(cfg.get("basement_wall_tex", "stone_foundation"))
	var basement_floor_tex: String = str(cfg.get("basement_floor_tex", "plaza_flagstone"))
	var roof_rafter_tex: String = str(cfg.get("roof_rafter_tex", "timber_beam_dark"))
	var is_cathedral_stained: bool = (str(cfg.get("door_style", "")) == "cathedral" or "chapel" in bid)

	var door_style: String = str(cfg.get("door_style", "tavern"))
	var door_w: float = maxf(2.2, float(cfg.get("door_width", 2.8)))
	var door_h: float = clampf(float(cfg.get("door_height", 3.0)), 2.50, floor_2f_y - 0.45 if has_2f else total_h - 0.65)
	var max_door_off: float = maxf(0.0, W * 0.5 - 0.80 - door_w * 0.5)
	var door_x: float = clampf(float(cfg.get("door_x", 0.0)), -max_door_off, max_door_off)

	var sign_kind: String = str(cfg.get("sign_kind", ""))
	if not cfg.has("sign_kind"):
		if "smithy" in bid:
			sign_kind = "forge"
		elif "bakery" in bid:
			sign_kind = "bakery"
		elif "alchemy" in bid or "atelier" in bid:
			sign_kind = "alchemy"
		elif "guild" in bid:
			sign_kind = "guild"
		elif "tavern" in bid:
			sign_kind = "tavern"

	var facade_style: String = str(cfg.get("facade_style", ""))
	var ext_stair_side: String = Stairs._normalize_wall_side(str(cfg.get("ext_stair_side", ""))) if cfg.has("ext_stair_side") else ""

	var has_chimney: bool = bool(cfg.get("has_chimney", not ("chapel" in bid)))
	var default_chim_xz: Vector2 = Vector2(-W * 0.5 + 1.25, -D * 0.5 + 1.25)
	var chimney_local_xz: Vector2 = Stairs._to_vec2(cfg.get("chimney_local_xz", default_chim_xz), default_chim_xz)
	var has_dormers: bool = bool(cfg.get("has_dormers", (not has_rooftop_garden) and has_2f))

	var yaw_rad: float = deg_to_rad(yaw_deg)
	var xform: Transform3D = Transform3D(Basis(Vector3.UP, yaw_rad), floor_center)
	var inv_xform: Transform3D = xform.affine_inverse()
	var local_to_world: Callable = func(lp: Vector3) -> Vector3: return xform * lp
	var world_to_local: Callable = func(wp: Vector3) -> Vector3: return inv_xform * wp

	var root: Node3D = Node3D.new()
	root.name = "R33Building_" + bid
	root.position = floor_center
	root.rotation_degrees.y = yaw_deg
	parent.add_child(root)
	mats.mark_no_batch(root)

	var solid_body: StaticBody3D = Stairs._make_body(root, "SolidBody", LAYER_SOLID | LAYER_CAMERA_WALL, mats)
	var walk_body: StaticBody3D = Stairs._make_body(root, "WalkBody", LAYER_WALKABLE, mats)
	var rail_body: StaticBody3D = Stairs._make_body(root, "RailBody", LAYER_GUARDRAIL, mats)
	var cam_ceil_body: StaticBody3D = Stairs._make_body(root, "CeilingCameraBlocker", 0, mats)
	Stairs._add_col_shape(cam_ceil_body, "CeilingDeck_CamCol", Vector3(0.0, total_h - 0.08 if has_rooftop_garden else total_h + 0.16, 0.0), Vector3(W, 0.24, D))

	var floor_groups: Dictionary = {}
	for f: Dictionary in floors:
		var f_idx: int = int(f.get("idx", 0))
		var f_code: String = str(f.get("code", "1F"))
		var fg: Node3D = Node3D.new()
		fg.name = "FloorGroup_" + f_code
		root.add_child(fg)
		mats.mark_no_batch(fg)
		floor_groups[f_idx] = fg

	var wall_groups: Dictionary = {}
	var wall_groups_by_floor: Dictionary = {}
	var curb_groups: Dictionary = {}
	var curb_groups_by_floor: Dictionary = {}
	for side_k: String in ["north", "south", "east", "west"]:
		var wg: Node3D = Node3D.new()
		wg.name = "WallGroup_" + side_k.capitalize()
		root.add_child(wg)
		mats.mark_no_batch(wg)
		wall_groups[side_k] = wg
		var cg: Node3D = Node3D.new()
		cg.name = "CurbGroup_" + side_k.capitalize()
		root.add_child(cg)
		mats.mark_no_batch(cg)
		curb_groups[side_k] = cg
	for f: Dictionary in floors:
		var f_idx: int = int(f.get("idx", 0))
		var f_code: String = str(f.get("code", str(f_idx)))
		var f_walls: Dictionary = {}
		for side_k: String in ["north", "south", "east", "west"]:
			var wgf: Node3D = Node3D.new()
			wgf.name = "WallFloor_%s_%s" % [f_code, side_k.capitalize()]
			root.add_child(wgf)
			mats.mark_no_batch(wgf)
			f_walls[side_k] = wgf
		wall_groups_by_floor[f_idx] = f_walls
		if f_idx == 0:
			curb_groups_by_floor[0] = curb_groups
		else:
			var f_curbs: Dictionary = {}
			for side_k: String in ["north", "south", "east", "west"]:
				var cgf: Node3D = Node3D.new()
				cgf.name = "CurbFloor_%s_%s" % [f_code, side_k.capitalize()]
				root.add_child(cgf)
				mats.mark_no_batch(cgf)
				f_curbs[side_k] = cgf
			curb_groups_by_floor[f_idx] = f_curbs

	var ext_floor_groups: Dictionary = {}
	for efi: int in [0, 1, 2]:
		var efg: Node3D = Node3D.new()
		efg.name = "ExtFloorGroup_%d" % efi
		root.add_child(efg)
		mats.mark_no_batch(efg)
		ext_floor_groups[efi] = efg

	var roof_ceiling_grp: Node3D = Node3D.new()
	roof_ceiling_grp.name = "RoofCeilingGroup"
	root.add_child(roof_ceiling_grp)
	mats.mark_no_batch(roof_ceiling_grp)

	var rooftop_grp: Node3D = Node3D.new()
	rooftop_grp.name = "RooftopGardenGroup"
	root.add_child(rooftop_grp)
	mats.mark_no_batch(rooftop_grp)

	var ext_decor_grp: Node3D = Node3D.new()
	ext_decor_grp.name = "ExtDecorGroup"
	root.add_child(ext_decor_grp)
	mats.mark_no_batch(ext_decor_grp)

	var all_lights: Array[OmniLight3D] = []
	var flicker_lights: Array[Dictionary] = []
	var porch_lights: Array[Dictionary] = []
	var doors_list: Array[Dictionary] = []
	var stairs_meta: Array[Dictionary] = []
	var audit_items: Array[Dictionary] = []
	var occluder_nodes: Array[Node3D] = []

	# 1. Exterior Stone Foundation Skirt + Front Porch Steps
	if not has_basement_cutout:
		var skirt_h: float = plinth_y
		var skirt_cy: float = -skirt_h * 0.5
		var skirt_t: float = WALL_T
		var f_skirt_l_w: float = (door_x - door_w * 0.5) - (-W * 0.5)
		if f_skirt_l_w > 0.2:
			Stairs._add_vis_box(ext_decor_grp, mats, "FoundationSkirt_FL", Vector3(-W * 0.5 + f_skirt_l_w * 0.5, skirt_cy, D * 0.5 - skirt_t * 0.5), Vector3(f_skirt_l_w, skirt_h, skirt_t), plinth_tex, 3.0)
		var f_skirt_r_w: float = (W * 0.5) - (door_x + door_w * 0.5)
		if f_skirt_r_w > 0.2:
			Stairs._add_vis_box(ext_decor_grp, mats, "FoundationSkirt_FR", Vector3(W * 0.5 - f_skirt_r_w * 0.5, skirt_cy, D * 0.5 - skirt_t * 0.5), Vector3(f_skirt_r_w, skirt_h, skirt_t), plinth_tex, 3.0)
		Stairs._add_vis_box(ext_decor_grp, mats, "FoundationSkirt_B", Vector3(0.0, skirt_cy, -D * 0.5 + skirt_t * 0.5), Vector3(W, skirt_h, skirt_t), plinth_tex, 3.0)
		Stairs._add_vis_box(ext_decor_grp, mats, "FoundationSkirt_L", Vector3(-W * 0.5 + skirt_t * 0.5, skirt_cy, 0.0), Vector3(skirt_t, skirt_h, maxf(0.4, D - skirt_t * 2.0)), plinth_tex, 3.0)
		Stairs._add_vis_box(ext_decor_grp, mats, "FoundationSkirt_R", Vector3(W * 0.5 - skirt_t * 0.5, skirt_cy, 0.0), Vector3(skirt_t, skirt_h, maxf(0.4, D - skirt_t * 2.0)), plinth_tex, 3.0)

	var ext_gnd_grp: Node3D = ext_floor_groups.get(0, ext_decor_grp) as Node3D
	var porch_w: float = minf(W - 0.6, door_w + 1.80)
	Stairs._add_vis_box(ext_gnd_grp, mats, "FrontPorchThreshold", Vector3(door_x, -0.105, D * 0.5 + 0.31), Vector3(porch_w - 0.04, 0.17, 0.58), "curb_stone", 2.5)
	Stairs._add_vis_box(ext_gnd_grp, mats, "FrontPorchStepLower", Vector3(door_x, -0.1325, D * 0.5 + 0.89), Vector3(porch_w - 0.06, 0.135, 0.56), plinth_tex, 2.5)
	var ramp_run: float = 1.48
	var ramp_rise: float = plinth_y
	var ramp_len: float = sqrt(ramp_run * ramp_run + ramp_rise * ramp_rise)
	var ramp_pitch: float = atan2(ramp_rise, ramp_run)
	Stairs._add_col_shape(
		walk_body, "FrontPorch_RampCol",
		Vector3(door_x, -ramp_rise * 0.5 - 0.10, D * 0.5 + ramp_run * 0.5),
		Vector3(porch_w + 0.30, 0.22, ramp_len + 0.16),
		Vector3(rad_to_deg(ramp_pitch), 0.0, 0.0)
	)
	Stairs._add_col_shape(
		walk_body, "DoorThreshold_WalkCol",
		Vector3(door_x, -FLOOR_SLAB_T * 0.5, D * 0.5 - WALL_T * 0.5),
		Vector3(door_w + 0.40, FLOOR_SLAB_T, WALL_T + 0.30)
	)
	for sgn: float in [-1.0, 1.0]:
		var cx_p: float = door_x + sgn * (porch_w * 0.5 + 0.16)
		var cz_p: float = D * 0.5 + 0.56
		Stairs._add_vis_box(ext_gnd_grp, mats, "PorchCheek_%d" % int(sgn), Vector3(cx_p, 0.03, cz_p), Vector3(0.32, 0.46, 1.08), plinth_tex, 2.0)
		Stairs._add_col_shape(solid_body, "PorchCheek_Col_%d" % int(sgn), Vector3(cx_p, 0.03, cz_p), Vector3(0.32, 0.46, 1.08))

	# 2. Floor Slabs (B1 / 1F / 2F) with stair_openings & atrium_rects cutouts
	var openings_by_floor: Dictionary = {}
	for f: Dictionary in floors:
		openings_by_floor[int(f.get("idx", 0))] = []
	for so_v: Variant in (cfg.get("stair_openings", []) as Array):
		if so_v is Dictionary:
			var so: Dictionary = so_v as Dictionary
			var fi: int = int(so.get("floor_idx", 1))
			var rect: Rect2 = Stairs._to_rect2(so.get("rect_xz", so.get("rect", Rect2())))
			if rect.size.x > 0.05 and rect.size.y > 0.05:
				if not openings_by_floor.has(fi):
					openings_by_floor[fi] = []
				(openings_by_floor[fi] as Array).append(rect)
	if cfg.has("atrium_rect_xz"):
		var ar: Rect2 = Stairs._to_rect2(cfg["atrium_rect_xz"])
		if ar.size.x > 0.05 and ar.size.y > 0.05:
			for f: Dictionary in floors:
				var fi: int = int(f.get("idx", 0))
				if fi >= 1:
					(openings_by_floor[fi] as Array).append(ar)
	for ar_v: Variant in (cfg.get("atrium_rects", []) as Array):
		var ar2: Rect2 = Stairs._to_rect2(ar_v)
		if ar2.size.x > 0.05 and ar2.size.y > 0.05:
			for f: Dictionary in floors:
				var fi: int = int(f.get("idx", 0))
				if fi >= 1:
					(openings_by_floor[fi] as Array).append(ar2)

	var full_slab_rect: Rect2 = Rect2(-(W - 0.16) * 0.5, -(D - 0.16) * 0.5, W - 0.16, D - 0.16)
	var inner_slab_rect: Rect2 = Rect2(-(W * 0.5 - WALL_T), -(D * 0.5 - WALL_T), W - WALL_T * 2.0, D - WALL_T * 2.0)
	for f: Dictionary in floors:
		var fi: int = int(f.get("idx", 0))
		var fy: float = float(f.get("y_local", 0.0))
		var fg: Node3D = floor_groups[fi] as Node3D
		var slab_tex: String = basement_floor_tex if fi < 0 else (floor_2f_tex if fi >= 1 else floor_tex)
		var holes: Array[Rect2] = []
		for h_v: Variant in (openings_by_floor.get(fi, []) as Array):
			holes.append(h_v as Rect2)
		var base_rect: Rect2 = inner_slab_rect if fi >= 0 else full_slab_rect
		var strips: Array[Rect2] = Stairs._subtract_rects_from_rect(base_rect, holes)
		for si: int in range(strips.size()):
			var sr: Rect2 = strips[si]
			var s_ctr: Vector3 = Vector3(sr.position.x + sr.size.x * 0.5, fy - FLOOR_SLAB_T * 0.5, sr.position.y + sr.size.y * 0.5)
			var s_sz: Vector3 = Vector3(sr.size.x, FLOOR_SLAB_T, sr.size.y)
			Stairs._add_vis_box(fg, mats, "FloorSlab_%s_%d" % [str(f.get("code", fi)), si], s_ctr, s_sz, slab_tex, 3.4)
			Stairs._add_col_shape(walk_body, "FloorSlab_%s_%d_WalkCol" % [str(f.get("code", fi)), si], s_ctr, s_sz)

	# 3. Corner Posts (per floor, with 1F & 2F cut-section curbs!) + B1 Basement Stone Walls
	var wall_top_y: float = (total_h - 0.18) if has_rooftop_garden else total_h
	var ag_floors: Array[Dictionary] = []
	for f: Dictionary in floors:
		if int(f.get("idx", 0)) >= 0:
			ag_floors.append(f)
	if ag_floors.is_empty():
		ag_floors.append({"idx": 0, "code": "1F", "y_local": 0.0, "ceil_h": wall_top_y})

	var floor_bands: Array[Dictionary] = []
	for ai: int in range(ag_floors.size()):
		var fi_b: int = int(ag_floors[ai].get("idx", 0))
		var code_b: String = str(ag_floors[ai].get("code", "1F"))
		var by0: float = 0.0 if ai == 0 else float(ag_floors[ai].get("y_local", 0.0))
		var by1: float = float(ag_floors[ai + 1].get("y_local", wall_top_y)) if (ai + 1 < ag_floors.size()) else wall_top_y
		floor_bands.append({"idx": fi_b, "code": code_b, "y0": by0, "y1": by1, "is_ground": (ai == 0)})

	var post_sz: float = 0.42
	var corner_coords: Array = [
		["NW", -1.0, -1.0, "north"],
		["NE",  1.0, -1.0, "north"],
		["SW", -1.0,  1.0, "south"],
		["SE",  1.0,  1.0, "south"],
	]
	for cc_v: Variant in corner_coords:
		var cc: Array = cc_v as Array
		var tag: String = str(cc[0])
		var sx: float = float(cc[1])
		var sz: float = float(cc[2])
		var target_side: String = str(cc[3])
		var cx: float = sx * (W * 0.5 - 0.19)
		var cz: float = sz * (D * 0.5 - 0.19)
		var cg_corner: Node3D = curb_groups[target_side] as Node3D

		if has_b1:
			var b1_fg: Node3D = floor_groups[-1] as Node3D
			var b1_wg_corner: Node3D = (wall_groups_by_floor[-1] as Dictionary)[target_side] as Node3D
			var b1_wain_h: float = WAINSCOT_H + CUTCAP_H
			Stairs._add_vis_box(b1_fg, mats, "CornerB1Base_" + tag, Vector3(cx, b1_y + WAINSCOT_H * 0.5, cz), Vector3(post_sz, WAINSCOT_H, post_sz), basement_wall_tex, 2.5)
			Stairs._add_cutcap_box(b1_fg, mats, "CornerB1Cap_" + tag, Vector3(cx, b1_y + WAINSCOT_H + CUTCAP_H * 0.5, cz), Vector3(post_sz + 0.08, CUTCAP_H, post_sz + 0.08))
			var b1_corner_top: float = -0.025
			var b1_up_h: float = b1_corner_top - (b1_y + b1_wain_h)
			if b1_up_h > 0.1:
				Stairs._add_vis_box(b1_wg_corner, mats, "CornerB1Upper_" + tag, Vector3(cx, b1_y + b1_wain_h + b1_up_h * 0.5, cz), Vector3(post_sz, b1_up_h, post_sz), basement_wall_tex, 2.8)
			Stairs._add_col_shape(solid_body, "CornerB1_Col_" + tag, Vector3(cx, b1_y * 0.5, cz), Vector3(post_sz, absf(b1_y), post_sz))

		Stairs._add_vis_box(cg_corner, mats, "CornerBase_" + tag, Vector3(cx, WAINSCOT_H * 0.5, cz), Vector3(post_sz, WAINSCOT_H, post_sz), plinth_tex, 2.5)
		var gnd_cap_post_sz: float = post_sz - 0.01
		var gnd_cap_cx: float = sx * (W * 0.5 - 0.245)
		var gnd_cap_cz: float = sz * (D * 0.5 - 0.245)
		Stairs._add_cutcap_box(cg_corner, mats, "CornerCap_" + tag, Vector3(gnd_cap_cx, WAINSCOT_H + CUTCAP_H * 0.5, gnd_cap_cz), Vector3(gnd_cap_post_sz, CUTCAP_H, gnd_cap_post_sz))
		var gnd_wg_c: Node3D = (wall_groups_by_floor[int(floor_bands[0]["idx"])] as Dictionary)[target_side] as Node3D
		var gnd_cap_ext_ns: Vector3 = Vector3(cx, WAINSCOT_H + CUTCAP_H * 0.5, sz * (D * 0.5 - 0.016))
		Stairs._add_vis_box(gnd_wg_c, mats, "CornerCapExtNS_1F_" + tag, gnd_cap_ext_ns, Vector3(post_sz, CUTCAP_H, 0.032), lower_wall_tex, 2.5)
		var gnd_cap_ext_ew: Vector3 = Vector3(sx * (W * 0.5 - 0.016), WAINSCOT_H + CUTCAP_H * 0.5, sz * (D * 0.5 - 0.206))
		Stairs._add_vis_box(gnd_wg_c, mats, "CornerCapExtEW_1F_" + tag, gnd_cap_ext_ew, Vector3(0.032, CUTCAP_H, post_sz - 0.032), lower_wall_tex, 2.5)
		for band_i: int in range(floor_bands.size()):
			var fb: Dictionary = floor_bands[band_i]
			var f_bi: int = int(fb["idx"])
			var f_wg_c: Node3D = (wall_groups_by_floor[f_bi] as Dictionary)[target_side] as Node3D
			var f_cg_c: Node3D = (curb_groups_by_floor[f_bi] as Dictionary)[target_side] as Node3D
			var by0_c: float = float(fb["y0"])
			var by1_c: float = float(fb["y1"]) - (0.03 if (band_i + 1 < floor_bands.size()) else 0.0)
			if not bool(fb["is_ground"]):
				var cbase_y0: float = by0_c - 0.03
				var cbase_y1: float = by0_c + WAINSCOT_H
				Stairs._add_vis_box(f_cg_c, mats, "CornerBase_%s_%s" % [str(fb["code"]), tag], Vector3(cx, (cbase_y0 + cbase_y1) * 0.5, cz), Vector3(post_sz, cbase_y1 - cbase_y0, post_sz), wall_tex, 2.5)
				# Inset 2F CornerCap >= 0.035m inside outer faces so zero exterior dark stripe shows
				var cap_post_sz: float = post_sz - 0.01
				var cap_cx: float = sx * (W * 0.5 - 0.245)
				var cap_cz: float = sz * (D * 0.5 - 0.245)
				Stairs._add_cutcap_box(f_cg_c, mats, "CornerCap_%s_%s" % [str(fb["code"]), tag], Vector3(cap_cx, cbase_y1 + CUTCAP_H * 0.5, cap_cz), Vector3(cap_post_sz, CUTCAP_H, cap_post_sz))
				var cap_ext_ns: Vector3 = Vector3(cx, cbase_y1 + CUTCAP_H * 0.5, sz * (D * 0.5 - 0.016))
				Stairs._add_vis_box(f_wg_c, mats, "CornerCapExtNS_%s_%s" % [str(fb["code"]), tag], cap_ext_ns, Vector3(post_sz, CUTCAP_H, 0.032), wall_tex, 2.5)
				var cap_ext_ew: Vector3 = Vector3(sx * (W * 0.5 - 0.016), cbase_y1 + CUTCAP_H * 0.5, sz * (D * 0.5 - 0.206))
				Stairs._add_vis_box(f_wg_c, mats, "CornerCapExtEW_%s_%s" % [str(fb["code"]), tag], cap_ext_ew, Vector3(0.032, CUTCAP_H, post_sz - 0.032), wall_tex, 2.5)
			var up_y0: float = by0_c + WAINSCOT_H + CUTCAP_H
			var up_h: float = by1_c - up_y0
			if up_h > 0.05:
				Stairs._add_vis_box(f_wg_c, mats, "CornerUpper_%s_%s" % [str(fb["code"]), tag], Vector3(cx, up_y0 + up_h * 0.5, cz), Vector3(post_sz, up_h, post_sz), roof_rafter_tex, 3.0)
		Stairs._add_col_shape(solid_body, "Corner_Col_" + tag, Vector3(cx, (wall_top_y - plinth_y) * 0.5, cz), Vector3(post_sz, wall_top_y + plinth_y, post_sz))

	var half_x_span: float = W * 0.5 - 0.40
	var half_z_span: float = D * 0.5 - 0.40

	if has_b1:
		var b1_fg: Node3D = floor_groups[-1] as Node3D
		var b1_wdict: Dictionary = wall_groups_by_floor[-1] as Dictionary
		var b1_specs: Array = [
			["north", -half_x_span, half_x_span, -D * 0.5 + WALL_T * 0.5],
			["south", -half_x_span, half_x_span,  D * 0.5 - WALL_T * 0.5],
			["west",  -half_z_span, half_z_span, -W * 0.5 + WALL_T * 0.5],
			["east",  -half_z_span, half_z_span,  W * 0.5 - WALL_T * 0.5],
		]
		for bs_v: Variant in b1_specs:
			var bs: Array = bs_v as Array
			var sname: String = str(bs[0])
			_build_segmented_wall(
				b1_fg, b1_wdict[sname] as Node3D, solid_body, mats,
				sname + "_B1", float(bs[1]), float(bs[2]), float(bs[3]),
				b1_y, 0.0, basement_wall_tex, basement_wall_tex,
				[], [], false, false, b1_y
			)
		var fg_1f_ribs: Node3D = floor_groups[0] as Node3D
		var b1_holes: Array = openings_by_floor.get(0, []) as Array
		var n_ribs: int = maxi(2, int(round(W / 4.8)))
		for ri: int in range(n_ribs):
			var rx: float = lerpf(-W * 0.34, W * 0.34, float(ri) / float(maxi(1, n_ribs - 1)))
			var hits_hole: bool = false
			for hr_v: Variant in b1_holes:
				var hr: Rect2 = hr_v as Rect2
				if rx >= hr.position.x - 0.45 and rx <= hr.end.x + 0.45:
					hits_hole = true
					break
			if not hits_hole:
				Stairs._add_vis_box(
					fg_1f_ribs, mats, "B1CeilingVaultBeam_%d" % ri,
					Vector3(rx, -FLOOR_SLAB_T - 0.11, 0.0),
					Vector3(0.26, 0.22, D - 0.90),
					basement_wall_tex, 2.8, Color(0.92, 0.90, 0.86)
				)

	# 4. 1F Front Door + Optional 2F Balcony Doors + Clear/Stained Glass Windows
	var openings_by_wall: Dictionary = {"north": [], "south": [], "east": [], "west": []}
	(openings_by_wall["south"] as Array).append({
		"s0": door_x - door_w * 0.5, "s1": door_x + door_w * 0.5,
		"y0": 0.0, "y1": door_h, "kind": "door", "style": door_style,
		"floor_idx": 0, "swing_sign": 1.0,
	})

	var door_2f_raw: Variant = cfg.get("door_2f", null)
	var door_2f_cfgs: Array[Dictionary] = []
	if door_2f_raw is Dictionary and not (door_2f_raw as Dictionary).is_empty():
		door_2f_cfgs.append(door_2f_raw as Dictionary)
	elif door_2f_raw is Array:
		for d2_v: Variant in (door_2f_raw as Array):
			if d2_v is Dictionary and not (d2_v as Dictionary).is_empty():
				door_2f_cfgs.append(d2_v as Dictionary)
	for d2: Dictionary in door_2f_cfgs:
		var d2_side: String = Stairs._normalize_wall_side(str(d2.get("side", d2.get("wall", cfg.get("ext_stair_side", "east")))))
		var d2_max_s: float = (half_x_span if (d2_side == "north" or d2_side == "south") else half_z_span) - 0.45
		var d2_w: float = clampf(float(d2.get("width", d2.get("w", 2.2))), 1.6, maxf(1.8, d2_max_s * 1.4))
		var d2_y0: float = float(d2.get("y", d2.get("floor_y", floor_2f_y)))
		var d2_h: float = clampf(float(d2.get("height", d2.get("h", 2.65))), 2.1, maxf(2.15, wall_top_y - d2_y0 - 0.45))
		var d2_off: float = clampf(float(d2.get("offset", d2.get("center_s", d2.get("s", 0.0)))), -d2_max_s + d2_w * 0.5, d2_max_s - d2_w * 0.5)
		(openings_by_wall[d2_side] as Array).append({
			"s0": d2_off - d2_w * 0.5, "s1": d2_off + d2_w * 0.5,
			"y0": d2_y0, "y1": d2_y0 + d2_h, "kind": "door",
			"style": str(d2.get("style", d2.get("door_style", door_style))),
			"floor_idx": 1, "swing_sign": float(d2.get("swing_sign", 1.0)),
		})
		var d2_along_x: bool = (d2_side == "north" or d2_side == "south")
		var d2_perp: float = (D * 0.5 - WALL_T * 0.5) if d2_side == "south" else ((-D * 0.5 + WALL_T * 0.5) if d2_side == "north" else ((W * 0.5 - WALL_T * 0.5) if d2_side == "east" else (-W * 0.5 + WALL_T * 0.5)))
		var d2_wpos: Vector3 = Vector3(d2_off, d2_y0 - FLOOR_SLAB_T * 0.5, d2_perp) if d2_along_x else Vector3(d2_perp, d2_y0 - FLOOR_SLAB_T * 0.5, d2_off)
		var d2_wsz: Vector3 = Vector3(d2_w + 0.24, FLOOR_SLAB_T, WALL_T + 0.24) if d2_along_x else Vector3(WALL_T + 0.24, FLOOR_SLAB_T, d2_w + 0.24)
		Stairs._add_col_shape(walk_body, "Door2F_%s_WalkCol" % d2_side, d2_wpos, d2_wsz)

	var raw_wins: Array = cfg.get("windows", []) as Array
	var win_list: Array[Dictionary] = []
	if raw_wins.is_empty():
		win_list = _generate_default_windows(W, D, floors, door_x, door_w)
	else:
		for rw: Variant in raw_wins:
			if rw is Dictionary:
				win_list.append((rw as Dictionary).duplicate())

	for w: Dictionary in win_list:
		var side: String = Stairs._normalize_wall_side(str(w.get("wall", w.get("side", "north"))))
		var max_s: float = (half_x_span if (side == "north" or side == "south") else half_z_span) - 0.35
		var ww: float = clampf(float(w.get("w", 1.75)), 0.70, maxf(0.80, max_s * 1.5))
		var wh: float = clampf(float(w.get("h", 1.60)), 0.70, wall_top_y - 1.15)
		var off: float = clampf(float(w.get("offset", 0.0)), -max_s + ww * 0.5, max_s - ww * 0.5)
		var wy: float = clampf(float(w.get("y", 2.00)), 0.72 + wh * 0.5, wall_top_y - 0.42 - wh * 0.5)
		var cand_s0: float = off - ww * 0.5
		var cand_s1: float = off + ww * 0.5
		var cand_y0: float = wy - wh * 0.5
		var cand_y1: float = wy + wh * 0.5

		var clash: bool = false
		for ex: Variant in (openings_by_wall[side] as Array):
			var exd: Dictionary = ex as Dictionary
			var overlap_s: float = minf(cand_s1, float(exd["s1"])) - maxf(cand_s0, float(exd["s0"]))
			var overlap_y: float = minf(cand_y1, float(exd["y1"])) - maxf(cand_y0, float(exd["y0"]))
			if overlap_s > -0.26 and overlap_y > -0.26:
				clash = true
				break
		if not clash:
			(openings_by_wall[side] as Array).append({
				"s0": cand_s0, "s1": cand_s1, "y0": cand_y0, "y1": cand_y1,
				"kind": "window", "tex": str(w.get("tex", cfg.get("window_tex", ""))),
			})

	var wall_specs: Array = [
		["north", -half_x_span, half_x_span, -D * 0.5 + WALL_T * 0.5],
		["south", -half_x_span, half_x_span,  D * 0.5 - WALL_T * 0.5],
		["west",  -half_z_span, half_z_span, -W * 0.5 + WALL_T * 0.5],
		["east",  -half_z_span, half_z_span,  W * 0.5 - WALL_T * 0.5],
	]
	for fb: Dictionary in floor_bands:
		var f_bi: int = int(fb["idx"])
		var f_code: String = str(fb["code"])
		var by0: float = float(fb["y0"])
		var by1: float = float(fb["y1"])
		var is_gnd: bool = bool(fb["is_ground"])
		var f_wdict: Dictionary = wall_groups_by_floor[f_bi] as Dictionary
		var f_cdict: Dictionary = curb_groups_by_floor[f_bi] as Dictionary
		var ext_col_bot: float = (0.0 if has_b1 else -plinth_y) if is_gnd else by0
		var band_wall_tex: String = lower_wall_tex if is_gnd else wall_tex
		var band_wain_tex: String = plinth_tex if is_gnd else wall_tex

		for ws_v: Variant in wall_specs:
			var ws: Array = ws_v as Array
			var sname: String = str(ws[0])
			var f_ops: Array = []
			for op_v: Variant in (openings_by_wall[sname] as Array):
				var od: Dictionary = (op_v as Dictionary).duplicate()
				var match_fi: int = int(od.get("floor_idx", -99))
				if match_fi == -99:
					var y_mid: float = (float(od["y0"]) + float(od["y1"])) * 0.5
					match_fi = int(floor_bands[floor_bands.size() - 1]["idx"])
					for cand_fb: Dictionary in floor_bands:
						if y_mid < float(cand_fb["y1"]):
							match_fi = int(cand_fb["idx"])
							break
				if match_fi == f_bi:
					od["y0"] = clampf(float(od["y0"]), by0, by1 - 0.15)
					od["y1"] = clampf(float(od["y1"]), float(od["y0"]) + 0.10, by1)
					f_ops.append(od)

			var up_parent: Node3D = f_wdict[sname] as Node3D
			var wn_parent: Node3D = f_cdict[sname] as Node3D
			var band_label: String = sname if is_gnd else ("%s_%s" % [sname, f_code])
			var built_d: Array[Dictionary] = _build_segmented_wall(
				wn_parent, up_parent, solid_body, mats,
				band_label, float(ws[1]), float(ws[2]), float(ws[3]),
				by0, by1, band_wall_tex, plinth_tex,
				f_ops, [], is_cathedral_stained, false, ext_col_bot, band_wain_tex, true
			)
			for bd_item: Dictionary in built_d:
				doors_list.append(bd_item)

	# 5. Front Porch Awning, Lanterns, Shop Hanging Sign (attached to 1F south wall)
	var south_wg: Node3D = (wall_groups_by_floor[int(floor_bands[0]["idx"])] as Dictionary)["south"] as Node3D
	var z_face: float = D * 0.5
	var aw_w: float = minf(W - 0.8, door_w + 1.85)
	var aw_y: float = minf(wall_top_y - 0.25, door_h + 0.86)
	var hw: float = aw_w * 0.5
	var z0: float = z_face + 0.06
	var z1: float = z_face + 1.44
	var y0_aw: float = aw_y
	var y1_aw: float = aw_y - 0.42

	var is_cathedral_portico: bool = (door_style == "cathedral" or "chapel" in bid)
	var is_mayor_portico: bool = (door_style == "manor" or "mayor" in bid or facade_style.to_lower() == "mayor")
	if is_cathedral_portico:
		var cat_y0: float = minf(wall_top_y - 0.35, door_h + 1.12)
		var cat_y1: float = cat_y0 - 0.48
		var slab_t: float = 0.042
		var st_cat: SurfaceTool = SurfaceTool.new()
		st_cat.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n_cat: Vector3 = Vector3(0.0, z1 - z0, cat_y0 - cat_y1).normalized()
		var t0: Vector3 = Vector3(-hw, cat_y1, z1)
		var t1: Vector3 = Vector3(-hw, cat_y0, z0)
		var t2: Vector3 = Vector3( hw, cat_y0, z0)
		var t3: Vector3 = Vector3( hw, cat_y1, z1)
		var b0: Vector3 = Vector3(-hw, cat_y1 - slab_t, z1)
		var b1: Vector3 = Vector3(-hw, cat_y0 - slab_t, z0)
		var b2: Vector3 = Vector3( hw, cat_y0 - slab_t, z0)
		var b3: Vector3 = Vector3( hw, cat_y1 - slab_t, z1)
		Stairs._emit_quad(st_cat, t0, t1, t2, t3, n_cat, Vector2(0, 1.4), Vector2(0, 0), Vector2(aw_w / 2.2, 0), Vector2(aw_w / 2.2, 1.4))
		Stairs._emit_quad(st_cat, b3, b2, b1, b0, -n_cat, Vector2(aw_w / 2.2, 1.4), Vector2(aw_w / 2.2, 0), Vector2(0, 0), Vector2(0, 1.4))
		Stairs._emit_quad(st_cat, b0, t0, t3, b3, Vector3(0, 0, 1), Vector2(0, 0.08), Vector2(0, 0), Vector2(aw_w / 2.2, 0), Vector2(aw_w / 2.2, 0.08))
		Stairs._emit_quad(st_cat, b2, t2, t1, b1, Vector3(0, 0, -1), Vector2(0, 0.08), Vector2(0, 0), Vector2(aw_w / 2.2, 0), Vector2(aw_w / 2.2, 0.08))
		Stairs._emit_quad(st_cat, b1, t1, t0, b0, Vector3(-1, 0, 0), Vector2(0, 0.08), Vector2(0, 0), Vector2(1.4, 0), Vector2(1.4, 0.08))
		Stairs._emit_quad(st_cat, b3, t3, t2, b2, Vector3(1, 0, 0), Vector2(0, 0.08), Vector2(0, 0), Vector2(1.4, 0), Vector2(1.4, 0.08))
		var cat_mi: MeshInstance3D = Stairs._commit_st_mesh(south_wg, mats, "CathedralPorticoCanopy", st_cat, "roof_slate_blue", Color(0.92, 0.96, 1.02))
		cat_mi.position = Vector3(door_x, 0.0, 0.0)
		y1_aw = cat_y1
	elif is_mayor_portico:
		# Neoclassical stone entablature canopy + triangular stone pediment + navy/bronze civic crest
		var stone_tint: Color = Color(1.03, 1.00, 0.94)
		var ent_w: float = minf(W - 0.6, porch_w + 1.40)
		var ent_y0: float = aw_y - 0.24
		var ent_y1: float = aw_y - 0.02
		var ent_z0: float = z_face + 0.004
		var ent_z1: float = z_face + 1.62
		Stairs._add_vis_box(south_wg, mats, "MayorPorticoCanopy", Vector3(door_x, (ent_y0 + ent_y1) * 0.5, (ent_z0 + ent_z1) * 0.5), Vector3(ent_w, ent_y1 - ent_y0, ent_z1 - ent_z0), "curb_stone", 2.0, stone_tint)
		var ped_y0: float = ent_y1 + 0.005
		var ped_y1: float = ped_y0 + 0.80
		var ped_hw: float = minf(W * 0.5 - 0.35, porch_w * 0.5 + 0.66)
		var ped_z0: float = z_face + 1.14
		var ped_z1: float = z_face + 1.64
		var st_ped: SurfaceTool = SurfaceTool.new()
		st_ped.begin(Mesh.PRIMITIVE_TRIANGLES)
		var pf0: Vector3 = Vector3(-ped_hw, ped_y0, ped_z1)
		var pf1: Vector3 = Vector3( ped_hw, ped_y0, ped_z1)
		var pf2: Vector3 = Vector3( 0.0,     ped_y1, ped_z1)
		var pb0: Vector3 = Vector3(-ped_hw, ped_y0, ped_z0)
		var pb1: Vector3 = Vector3( ped_hw, ped_y0, ped_z0)
		var pb2: Vector3 = Vector3( 0.0,     ped_y1, ped_z0)
		st_ped.set_normal(Vector3(0, 0, 1))
		st_ped.set_uv(Vector2(0, 1)); st_ped.add_vertex(pf0)
		st_ped.set_uv(Vector2(ped_hw, 0)); st_ped.add_vertex(pf2)
		st_ped.set_uv(Vector2(ped_hw * 2.0, 1)); st_ped.add_vertex(pf1)
		st_ped.set_normal(Vector3(0, 0, -1))
		st_ped.set_uv(Vector2(0, 1)); st_ped.add_vertex(pb1)
		st_ped.set_uv(Vector2(ped_hw, 0)); st_ped.add_vertex(pb2)
		st_ped.set_uv(Vector2(ped_hw * 2.0, 1)); st_ped.add_vertex(pb0)
		var n_pl: Vector3 = Vector3(-(ped_y1 - ped_y0), ped_hw, 0.0).normalized()
		var n_pr: Vector3 = Vector3( (ped_y1 - ped_y0), ped_hw, 0.0).normalized()
		Stairs._emit_quad(st_ped, pf0, pb0, pb2, pf2, n_pl, Vector2(0, 0), Vector2(0.5, 0), Vector2(0.5, 2.0), Vector2(0, 2.0))
		Stairs._emit_quad(st_ped, pb1, pf1, pf2, pb2, n_pr, Vector2(0, 0), Vector2(0.5, 0), Vector2(0.5, 2.0), Vector2(0, 2.0))
		Stairs._emit_quad(st_ped, pb0, pf0, pf1, pb1, Vector3(0, -1, 0), Vector2(0, 0), Vector2(0.5, 0), Vector2(0.5, 2.0), Vector2(0, 2.0))
		var ped_mi: MeshInstance3D = Stairs._commit_st_mesh(south_wg, mats, "MayorPorticoPediment", st_ped, "curb_stone", stone_tint)
		ped_mi.position = Vector3(door_x, 0.0, 0.0)
		# Recessed navy tympanum triangle + aged-bronze civic emblem on front pediment
		var tym_hw: float = ped_hw * 0.72
		var tym_y0: float = ped_y0 + 0.09
		var tym_y1: float = ped_y0 + 0.62
		var tym_z0: float = ped_z1 + 0.002
		var tym_z1: float = ped_z1 + 0.036
		var st_tym: SurfaceTool = SurfaceTool.new()
		st_tym.begin(Mesh.PRIMITIVE_TRIANGLES)
		var tf0: Vector3 = Vector3(-tym_hw, tym_y0, tym_z1)
		var tf1: Vector3 = Vector3( tym_hw, tym_y0, tym_z1)
		var tf2: Vector3 = Vector3( 0.0,    tym_y1, tym_z1)
		var tb0: Vector3 = Vector3(-tym_hw, tym_y0, tym_z0)
		var tb1: Vector3 = Vector3( tym_hw, tym_y0, tym_z0)
		var tb2: Vector3 = Vector3( 0.0,    tym_y1, tym_z0)
		st_tym.set_normal(Vector3(0, 0, 1))
		st_tym.set_uv(Vector2(0, 1)); st_tym.add_vertex(tf0)
		st_tym.set_uv(Vector2(1, 0)); st_tym.add_vertex(tf2)
		st_tym.set_uv(Vector2(2, 1)); st_tym.add_vertex(tf1)
		var nt_l: Vector3 = Vector3(-(tym_y1 - tym_y0), tym_hw, 0.0).normalized()
		var nt_r: Vector3 = Vector3( (tym_y1 - tym_y0), tym_hw, 0.0).normalized()
		Stairs._emit_quad(st_tym, tf0, tb0, tb2, tf2, nt_l, Vector2(0, 0), Vector2(0.1, 0), Vector2(0.1, 1.2), Vector2(0, 1.2))
		Stairs._emit_quad(st_tym, tb1, tf1, tf2, tb2, nt_r, Vector2(0, 0), Vector2(0.1, 0), Vector2(0.1, 1.2), Vector2(0, 1.2))
		Stairs._emit_quad(st_tym, tb0, tf0, tf1, tb1, Vector3(0, -1, 0), Vector2(0, 0), Vector2(0.1, 0), Vector2(0.1, 1.2), Vector2(0, 1.2))
		var tym_mi: MeshInstance3D = Stairs._commit_st_mesh(south_wg, mats, "MayorPorticoTympanum", st_tym, "roof_slate_blue", Color(0.32, 0.46, 0.72))
		tym_mi.position = Vector3(door_x, 0.0, 0.0)
		var crest_mi: MeshInstance3D = Stairs._add_vis_box(south_wg, mats, "MayorPorticoCrest", Vector3(door_x, (tym_y0 + tym_y1) * 0.5 - 0.03, tym_z1 + 0.022), Vector3(0.28, 0.28, 0.04), "wood_oak_furniture", 0.8, Color(0.84, 0.70, 0.42))
		crest_mi.rotation_degrees.z = 45.0
		Stairs._add_col_shape(solid_body, "MayorPorticoCanopy_Col", Vector3(door_x, (ent_y0 + ped_y1) * 0.5, (ped_z0 + ped_z1) * 0.5), Vector3(ent_w, ped_y1 - ent_y0, ped_z1 - ped_z0))
		y1_aw = ent_y0
	else:
		var aw_tex: String = "awning_red_cream"
		if "alchemy" in bid or "atelier" in bid:
			aw_tex = "awning_teal_gold"
		elif "bakery" in bid or "harbor" in bid:
			aw_tex = "awning_blue_cream"
		var slab_t: float = 0.042
		var st_aw: SurfaceTool = SurfaceTool.new()
		st_aw.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n_top: Vector3 = Vector3(0.0, z1 - z0, y0_aw - y1_aw).normalized()
		var t0: Vector3 = Vector3(-hw, y1_aw, z1)
		var t1: Vector3 = Vector3(-hw, y0_aw, z0)
		var t2: Vector3 = Vector3( hw, y0_aw, z0)
		var t3: Vector3 = Vector3( hw, y1_aw, z1)
		var b0: Vector3 = Vector3(-hw, y1_aw - slab_t, z1)
		var b1: Vector3 = Vector3(-hw, y0_aw - slab_t, z0)
		var b2: Vector3 = Vector3( hw, y0_aw - slab_t, z0)
		var b3: Vector3 = Vector3( hw, y1_aw - slab_t, z1)
		Stairs._emit_quad(st_aw, t0, t1, t2, t3, n_top, Vector2(0, 1.4), Vector2(0, 0), Vector2(aw_w / 1.5, 0), Vector2(aw_w / 1.5, 1.4))
		Stairs._emit_quad(st_aw, b3, b2, b1, b0, -n_top, Vector2(aw_w / 1.5, 1.4), Vector2(aw_w / 1.5, 0), Vector2(0, 0), Vector2(0, 1.4))
		Stairs._emit_quad(st_aw, b0, t0, t3, b3, Vector3(0, 0, 1), Vector2(0, 0.08), Vector2(0, 0), Vector2(aw_w / 1.5, 0), Vector2(aw_w / 1.5, 0.08))
		Stairs._emit_quad(st_aw, b2, t2, t1, b1, Vector3(0, 0, -1), Vector2(0, 0.08), Vector2(0, 0), Vector2(aw_w / 1.5, 0), Vector2(aw_w / 1.5, 0.08))
		Stairs._emit_quad(st_aw, b1, t1, t0, b0, Vector3(-1, 0, 0), Vector2(0, 0.08), Vector2(0, 0), Vector2(1.4, 0), Vector2(1.4, 0.08))
		Stairs._emit_quad(st_aw, b3, t3, t2, b2, Vector3(1, 0, 0), Vector2(0, 0.08), Vector2(0, 0), Vector2(1.4, 0), Vector2(1.4, 0.08))
		var aw_mi: MeshInstance3D = Stairs._commit_st_mesh(south_wg, mats, "FrontDoorAwning", st_aw, aw_tex, Color.WHITE)
		aw_mi.position = Vector3(door_x, 0.0, 0.0)

	for sgn: float in [-1.0, 1.0]:
		if not is_mayor_portico:
			var bx: float = door_x + sgn * (hw - 0.14)
			Stairs._add_vis_box(south_wg, mats, "AwningBracket_%d" % int(sgn), Vector3(bx, y1_aw - 0.10, (z0 + z1) * 0.5), Vector3(0.10, 0.10, 1.24), "timber_beam_dark", 1.0)
		var lx: float = door_x + sgn * (door_w * 0.5 + 0.56)
		var ly: float = minf(door_h - 0.15, 2.45)
		Stairs._add_vis_box(south_wg, mats, "PorchLampArm_%d" % int(sgn), Vector3(lx, ly + 0.24, z_face + 0.16), Vector3(0.06, 0.06, 0.28), "timber_beam_dark", 1.0)
		var l_node: Node3D = Prop3DLib.add_3d_lantern(south_wg, mats, "PorchLantern_%d" % int(sgn), Vector3(lx, ly - 0.30, z_face + 0.28), 0.40, 0.50, 1.55, false)
		if l_node != null:
			mats.mark_no_batch(l_node)
		var pol: OmniLight3D = OmniLight3D.new()
		pol.name = "PorchOmni_%d" % int(sgn)
		pol.position = Vector3(lx, ly - 0.05, z_face + 0.55)
		pol.light_color = Color("#FFCD7A")
		pol.light_energy = 1.45
		pol.omni_range = 8.5
		pol.omni_attenuation = 1.35
		pol.shadow_enabled = false
		ext_decor_grp.add_child(pol)
		porch_lights.append({"light": pol, "base": 1.45, "phase": sgn * 1.1})

	var sign_local_x: float = door_x + minf(W * 0.5 - 0.75, door_w * 0.5 + 1.28)
	if is_mayor_portico:
		sign_local_x = door_x + minf(W * 0.5 - 0.85, porch_w * 0.5 + 1.44)
	if not sign_kind.is_empty():
		var sx: float = sign_local_x
		var sy: float = minf(wall_top_y - 0.85, door_h + 0.24)
		var mapped_type: String = "tavern"
		if sign_kind == "smithy" or sign_kind == "forge":
			mapped_type = "forge"
		elif sign_kind == "bakery":
			mapped_type = "bakery"
		elif sign_kind == "alchemy":
			mapped_type = "alchemy"
		elif sign_kind == "guild":
			mapped_type = "guild"
		elif sign_kind == "mayor":
			mapped_type = "mayor"
		elif sign_kind == "chapel":
			mapped_type = "chapel"
		Stairs._add_vis_box(south_wg, mats, "ShopSignBracket", Vector3(sx, sy + 0.72, z_face + 0.42), Vector3(0.10, 0.10, 0.78), "timber_beam_dark", 1.0)
		Stairs.add_shop_sign(south_wg, mats, "ShopHangingSign", Vector3(sx, sy - 0.18, z_face + 0.78), mapped_type, 1.15, 0.92, 0.0, false)

	var front_flower_xs: Array[float] = []
	if W >= 11.5:
		for sgn: float in [-1.0, 1.0]:
			var fx: float = clampf(door_x + sgn * (door_w * 0.5 + 2.35), -W * 0.5 + 1.05, W * 0.5 - 1.05)
			if absf(fx - door_x) > porch_w * 0.5 + 0.95:
				var fb_n: Node3D = Prop3DLib.add_3d_flower_box(ext_gnd_grp, mats, "ExtFrontFlower_%d" % int(sgn), Vector3(fx, -plinth_y - 0.02, z_face + 0.48), 1.15, 0.56, 0.0, false)
				if fb_n != null:
					mats.mark_no_batch(fb_n)
				Stairs._add_col_shape(solid_body, "ExtFrontFlower_Col_%d" % int(sgn), Vector3(fx, -plinth_y + 0.26, z_face + 0.48), Vector3(1.15, 0.56, 0.48))
				front_flower_xs.append(fx)

	# 2F Exterior Cornice/Belt Beam (warm curb_stone 0.24m x 0.07m spanning 1F/2F joint on stone styles; dark timber on timber/brick styles)
	var f_style_lc: String = facade_style.to_lower().strip_edges()
	var is_stone_belt: bool = (f_style_lc in ["chapel", "guild", "mayor"]) or ("chapel" in bid) or ("guild" in bid) or ("mayor" in bid) or is_cathedral_portico or is_mayor_portico
	var belt_y0: float = floor_2f_y - 0.12
	var belt_y1: float = floor_2f_y + (0.12 if is_stone_belt else 0.06)
	if has_2f:
		var belt_tex: String = "curb_stone" if is_stone_belt else "timber_beam_dark"
		var belt_tint: Color = Color(1.03, 1.00, 0.94) if is_stone_belt else Color.WHITE
		var belt_h: float = belt_y1 - belt_y0
		var belt_ymid: float = (belt_y0 + belt_y1) * 0.5
		var belt_specs: Array = [
			["south", true,  D * 0.5 + 0.039, W * 0.5 - 0.48],
			["north", true, -D * 0.5 - 0.039, W * 0.5 - 0.48],
			["east",  false, W * 0.5 + 0.039, D * 0.5 - 0.48],
			["west",  false,-W * 0.5 - 0.039, D * 0.5 - 0.48],
		]
		for bs_v: Variant in belt_specs:
			var bsa: Array = bs_v as Array
			var b_side: String = str(bsa[0])
			var along_x: bool = bool(bsa[1])
			var perp_v: float = float(bsa[2])
			var max_hs: float = float(bsa[3])
			var belt_gaps: Array[Vector2] = []
			if b_side == "south" and belt_y0 <= door_h + 1.25 and belt_y1 >= door_h - 0.15:
				belt_gaps.append(Vector2(door_x - porch_w * 0.5 - 0.36, door_x + porch_w * 0.5 + 0.36))
			for op_v: Variant in (openings_by_wall.get(b_side, []) as Array):
				var od: Dictionary = op_v as Dictionary
				var arch_pad: float = 0.62 if str(od.get("kind", "")) == "door" else 0.04
				if float(od["y0"]) <= belt_y1 + 0.06 and float(od["y1"]) >= belt_y0 - arch_pad:
					belt_gaps.append(Vector2(float(od["s0"]) - 0.06, float(od["s1"]) + 0.06))
			var b_segs: Array[Vector2] = Stairs._subtract_spans(-max_hs, max_hs, belt_gaps)
			var belt_fi: int = 1 if wall_groups_by_floor.has(1) else int(floor_bands[0]["idx"])
			var wg_b: Node3D = (wall_groups_by_floor[belt_fi] as Dictionary)[b_side] as Node3D
			for bi: int in range(b_segs.size()):
				var bs_seg: Vector2 = b_segs[bi]
				var b_len: float = bs_seg.y - bs_seg.x
				var b_mid: float = (bs_seg.x + bs_seg.y) * 0.5
				var b_pos: Vector3 = Vector3(b_mid, belt_ymid, perp_v) if along_x else Vector3(perp_v, belt_ymid, b_mid)
				var b_sz: Vector3 = Vector3(b_len, belt_h, 0.070) if along_x else Vector3(0.070, belt_h, b_len)
				Stairs._add_vis_box(wg_b, mats, "ExtBelt2F_%s_%d" % [b_side, bi], b_pos, b_sz, belt_tex, 3.0, belt_tint)

	# 6. Warm Interior Even Fill Lights
	var light_span: float = maxf(W, D)
	for f: Dictionary in floors:
		var fi: int = int(f.get("idx", 0))
		var fy: float = float(f.get("y_local", 0.0))
		var ch: float = float(f.get("ceil_h", 4.4))
		var fg: Node3D = floor_groups[fi] as Node3D
		var ly: float = fy + clampf(ch * 0.72, 2.55, 3.50)
		var l_col: Color = Color("#FFD492") if fi < 0 else Color("#FFE4B8")
		var main_e: float = 1.85 if fi < 0 else 1.75
		var corner_e: float = 1.45 if fi < 0 else 1.35

		var pts: Array = [
			["Center", Vector3(0.0, ly, 0.0), main_e + 0.15, maxf(12.5, light_span * 0.80)],
			["West", Vector3(-W * 0.27, ly - 0.15, 0.0), corner_e + 0.10, maxf(8.5, W * 0.45)],
			["East", Vector3( W * 0.27, ly - 0.15, 0.0), corner_e + 0.10, maxf(8.5, W * 0.45)],
		]
		for lp_v: Variant in pts:
			var lpa: Array = lp_v as Array
			var ol: OmniLight3D = OmniLight3D.new()
			ol.name = "FloorFill_%s_%s" % [str(f.get("code", fi)), str(lpa[0])]
			ol.position = lpa[1] as Vector3
			ol.light_color = l_col
			ol.light_energy = float(lpa[2])
			ol.omni_range = float(lpa[3])
			ol.omni_attenuation = 1.05
			ol.shadow_enabled = false
			ol.visible = false
			fg.add_child(ol)
			all_lights.append(ol)

	var entry_ol: OmniLight3D = OmniLight3D.new()
	entry_ol.name = "SouthEntryDaylightBounce"
	entry_ol.position = Vector3(door_x, 2.35, D * 0.5 - 1.65)
	entry_ol.light_color = Color("#FFF0D2")
	entry_ol.light_energy = 1.40
	entry_ol.omni_range = 10.5
	entry_ol.omni_attenuation = 1.15
	entry_ol.shadow_enabled = false
	entry_ol.visible = false
	(floor_groups[0] as Node3D).add_child(entry_ol)
	all_lights.append(entry_ol)

	# 7. Roof / Coffered Ceiling / Walkable Rooftop Garden Terrace
	if has_rooftop_garden:
		_build_flat_coffered_ceiling(roof_ceiling_grp, mats, W, D, total_h, roof_rafter_tex)
	else:
		_build_pitched_roof_and_vaulted_ceiling(
			roof_ceiling_grp, solid_body, mats, W, D, wall_top_y, roof_h, ceiling_ridge_h,
			roof_tex, wall_tex, roof_rafter_tex, plinth_tex, has_dormers, has_chimney, chimney_local_xz
		)

	audit_items.append({
		"id": "bld_" + bid,
		"category": "building",
		"pos": floor_center,
		"size": Vector3(W, wall_top_y, D),
		"floor_y": ground_center.y,
		"yaw": yaw_deg,
		"node": root,
	})

	var out_raw: Vector3 = local_to_world.call(Vector3(door_x, 0.0, D * 0.5 + 2.15)) as Vector3
	var door_outside_spawn: Vector3 = Vector3(out_raw.x, ground_center.y, out_raw.z)
	var door_world_pos: Vector3 = local_to_world.call(Vector3(door_x, 0.0, D * 0.5 - WALL_T * 0.5)) as Vector3

	var bld: Dictionary = {
		"id": bid,
		"name_zh": name_zh,
		"root": root,
		"center": ground_center,
		"floor_center": floor_center,
		"plinth_y": plinth_y,
		"yaw_deg": yaw_deg,
		"xform": xform,
		"inv_xform": inv_xform,
		"local_to_world": local_to_world,
		"world_to_local": world_to_local,
		"width": W,
		"depth": D,
		"wall_h": total_h,
		"total_h": total_h,
		"wall_top_y": wall_top_y,
		"floor_2f_y": floor_2f_y,
		"has_2f": has_2f,
		"roof_h": roof_h,
		"ceiling_ridge_h": 0.0 if has_rooftop_garden else ceiling_ridge_h,
		"floors": floors,
		"solid_body": solid_body,
		"walk_body": walk_body,
		"rail_body": rail_body,
		"cam_ceil_body": cam_ceil_body,
		"floor_groups": floor_groups,
		"ext_floor_groups": ext_floor_groups,
		"wall_groups": wall_groups,
		"wall_groups_by_floor": wall_groups_by_floor,
		"curb_groups": curb_groups,
		"curb_groups_by_floor": curb_groups_by_floor,
		"roof_ceiling_grp": roof_ceiling_grp,
		"rooftop_grp": rooftop_grp,
		"ext_decor_grp": ext_decor_grp,
		"occluder_nodes": occluder_nodes,
		"openings_by_wall": openings_by_wall,
		"balcony_spans": [],
		"ext_stair_rects": [],
		"ext_stair_side": ext_stair_side,
		"front_flower_xs": front_flower_xs,
		"porch_w": porch_w,
		"sign_kind": sign_kind,
		"sign_local_x": sign_local_x,
		"wall_tex": wall_tex,
		"lower_wall_tex": lower_wall_tex,
		"roof_tex": roof_tex,
		"facade_style": facade_style,
		"is_stone_belt": is_stone_belt,
		"ext_belt_y0": belt_y0,
		"ext_belt_y1": belt_y1,
		"facade_craft_count": 0,
		"doors": doors_list,
		"stairs_meta": stairs_meta,
		"all_lights": all_lights,
		"flicker_lights": flicker_lights,
		"porch_lights": porch_lights,
		"door_outside_spawn": door_outside_spawn,
		"door_outside_yaw_deg": wrapf(yaw_deg, -180.0, 180.0),
		"door_world_pos": door_world_pos,
		"door_x": door_x,
		"door_width": door_w,
		"door_height": door_h,
		"entry_spawn_local": Vector3(door_x, 0.0, D * 0.5 - 2.35),
		"has_rooftop_garden": has_rooftop_garden,
		"rooftop_y_local": total_h,
		"rooftop_label_zh": rooftop_label_zh,
		"has_basement_cutout": has_basement_cutout,
		"has_chimney": has_chimney,
		"chimney_local_xz": chimney_local_xz,
		"plinth_tex": plinth_tex,
		"is_inside": false,
		"on_rooftop": false,
		"current_floor_idx": 0,
		"cutaway_alphas": {},
		"anim_t": 0.0,
		"audit_items": audit_items,
	}

	if has_rooftop_garden and bool(cfg.get("auto_rooftop_deck", true)):
		var r_ops: Array = cfg.get("rooftop_openings", []) as Array
		Stairs.add_rooftop_garden_deck(bld, mats, "RooftopGarden", float(cfg.get("parapet_h", 0.95)), r_ops)

	return bld


# ---------------------------------------------------------------------------
# 2. ROOFTOP GARDEN DECK, PLANTERS, PERGOLA & 2F BALCONY / EXTERIOR STAIRS
# ---------------------------------------------------------------------------

# ---------------------------------------------------------------------------
# Public API Forwarders to BuildingKitR33Stairs & BuildingKitR33Facades
# ---------------------------------------------------------------------------
static func _to_vec3(v: Variant, def_v: Vector3) -> Vector3:
	return Stairs._to_vec3(v, def_v)

static func _to_vec2(v: Variant, def_v: Vector2) -> Vector2:
	return Stairs._to_vec2(v, def_v)

static func _to_rect2(v: Variant) -> Rect2:
	return Stairs._to_rect2(v)

static func _normalize_wall_side(raw_side: String) -> String:
	return Stairs._normalize_wall_side(raw_side)

static func _side_out_yaw_deg(side_k: String) -> float:
	return Stairs._side_out_yaw_deg(side_k)

static func _make_body(parent: Node3D, bname: String, layer_bits: int, mats: Materials) -> StaticBody3D:
	return Stairs._make_body(parent, bname, layer_bits, mats)

static func _add_col_shape(body: StaticBody3D, cname: String, local_center: Vector3, size: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> CollisionShape3D:
	return Stairs._add_col_shape(body, cname, local_center, size, rot_deg)

static func _add_cyl_col_shape(body: StaticBody3D, cname: String, local_center: Vector3, radius: float, height: float) -> CollisionShape3D:
	return Stairs._add_cyl_col_shape(body, cname, local_center, radius, height)

static func _add_vis_box(parent: Node3D, mats: Materials, bname: String, local_center: Vector3, size: Vector3, tex_key: String, tile_m: float = 3.5, tint: Color = Color.WHITE, rot_y_deg: float = 0.0, _static_batch: bool = false, _cutaway_mat: bool = false, emissive: float = 0.0, cast_shadow: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON) -> MeshInstance3D:
	return Stairs._add_vis_box(parent, mats, bname, local_center, size, tex_key, tile_m, tint, rot_y_deg, _static_batch, _cutaway_mat, emissive, cast_shadow)

static func _add_cutcap_box(parent: Node3D, mats: Materials, bname: String, local_center: Vector3, size: Vector3) -> MeshInstance3D:
	return Stairs._add_cutcap_box(parent, mats, bname, local_center, size)

static func _emit_quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, nrm: Vector3, u0: Vector2, u1: Vector2, u2: Vector2, u3: Vector2) -> void:
	Stairs._emit_quad(st, p0, p1, p2, p3, nrm, u0, u1, u2, u3)

static func _emit_tri(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, nrm: Vector3, u0: Vector2, u1: Vector2, u2: Vector2) -> void:
	Stairs._emit_tri(st, p0, p1, p2, nrm, u0, u1, u2)

static func _commit_st_mesh(parent: Node3D, mats: Materials, mname: String, st: SurfaceTool, tex_key: String, tint: Color, _static_batch: bool = false, _cutaway_mat: bool = false, emissive: float = 0.0, cast_shadow: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON, double_sided: bool = false) -> MeshInstance3D:
	return Stairs._commit_st_mesh(parent, mats, mname, st, tex_key, tint, _static_batch, _cutaway_mat, emissive, cast_shadow, double_sided)

static func add_rooftop_garden_deck(bld: Dictionary, mats: Materials, bname: String = "RooftopGarden", parapet_h: float = 0.95, opening_rects: Array = []) -> Node3D:
	return Stairs.add_rooftop_garden_deck(bld, mats, bname, parapet_h, opening_rects)

static func add_rooftop_planter(bld: Dictionary, mats: Materials, pname: String, local_base: Vector3, size_xz: Vector2 = Vector2(1.6, 0.7), yaw_deg: float = 0.0, bloom_tint: Color = Color(0.95, 0.56, 0.62)) -> Node3D:
	return Stairs.add_rooftop_planter(bld, mats, pname, local_base, size_xz, yaw_deg, bloom_tint)

static func add_rooftop_pergola(bld: Dictionary, mats: Materials, pname: String, local_base: Vector3, size_xz: Vector2 = Vector2(4.2, 3.2), height_m: float = 2.75, yaw_deg: float = 0.0) -> Node3D:
	return Stairs.add_rooftop_pergola(bld, mats, pname, local_base, size_xz, height_m, yaw_deg)

static func add_rooftop_tea_table(bld: Dictionary, mats: Materials, tname: String, local_base: Vector3, yaw_deg: float = 0.0, cushion_tint: Color = Color(0.90, 0.64, 0.34)) -> Node3D:
	return Stairs.add_rooftop_tea_table(bld, mats, tname, local_base, yaw_deg, cushion_tint)

static func add_2f_balcony(bld: Dictionary, mats: Materials, side: String, floor_y: float, center_s: float, length_m: float, depth_m: float = 2.4, rail_open_spans: Array = []) -> Node3D:
	return Stairs.add_2f_balcony(bld, mats, side, floor_y, center_s, length_m, depth_m, rail_open_spans)

static func add_2f_balcony_and_door(bld: Dictionary, mats: Materials, side: String, floor_y: float, center_s: float, length_m: float, depth_m: float = 2.4, _door_style: String = "tavern", rail_open_spans: Array = []) -> Node3D:
	return Stairs.add_2f_balcony_and_door(bld, mats, side, floor_y, center_s, length_m, depth_m, _door_style, rail_open_spans)

static func add_exterior_staircase(bld: Dictionary, mats: Materials, sname: String, bot_local: Vector3, top_local: Vector3, width_m: float = 2.0, steps: int = 12, step_tex: String = "stone_foundation", cheek_tex: String = "timber_beam_dark", attach_floor_idx: int = -99) -> void:
	Stairs.add_exterior_staircase(bld, mats, sname, bot_local, top_local, width_m, steps, step_tex, cheek_tex, attach_floor_idx)

static func seal_wall_stair_crevice(bld: Dictionary, mats: Materials, cname: String, local_center: Vector3, size: Vector3, tex_key: String = "stone_foundation", attach_floor_idx: int = 0) -> void:
	Stairs.seal_wall_stair_crevice(bld, mats, cname, local_center, size, tex_key, attach_floor_idx)

static func _get_floor_parent(bld: Dictionary, floor_idx: int) -> Node3D:
	return Stairs._get_floor_parent(bld, floor_idx)

static func _get_interior_col_body(bld: Dictionary, col_layer: int) -> StaticBody3D:
	return Stairs._get_interior_col_body(bld, col_layer)

static func add_cyl_furniture_col(bld: Dictionary, cname: String, local_center: Vector3, radius: float, height: float, col_layer: int = LAYER_SOLID) -> void:
	Stairs.add_cyl_furniture_col(bld, cname, local_center, radius, height, col_layer)

static func _get_ceiling_y_at(bld: Dictionary, lx: float, lz: float) -> float:
	return Stairs._get_ceiling_y_at(bld, lx, lz)

static func add_interior_staircase(bld: Dictionary, mats: Materials, sname: String, from_floor: int, to_floor: int, bot_local: Vector3, top_local: Vector3, width_m: float, steps: int, step_tex: String = "wood_oak_furniture", cheek_tex: String = "timber_beam_dark") -> void:
	Stairs.add_interior_staircase(bld, mats, sname, from_floor, to_floor, bot_local, top_local, width_m, steps, step_tex, cheek_tex)

static func add_ceiling_chandelier(bld: Dictionary, mats: Materials, cname: String, local_pos: Vector3, drop_h: float, radius: float, light_energy: float = 2.4, light_range: float = 16.0) -> void:
	Stairs.add_ceiling_chandelier(bld, mats, cname, local_pos, drop_h, radius, light_energy, light_range)

static func add_floor_prop_box(bld: Dictionary, mats: Materials, floor_idx: int, pname: String, local_center: Vector3, size: Vector3, tex_key: String, tile_m: float = 1.6, tint: Color = Color.WHITE, yaw_deg: float = 0.0, add_col: bool = true, col_layer: int = LAYER_SOLID, emissive: float = 0.0) -> MeshInstance3D:
	return Stairs.add_floor_prop_box(bld, mats, floor_idx, pname, local_center, size, tex_key, tile_m, tint, yaw_deg, add_col, col_layer, emissive)

static func add_floor_rug(bld: Dictionary, mats: Materials, floor_idx: int, rname: String, local_pos: Vector3, size_xz: Vector2, yaw_deg: float, tint: Color) -> void:
	Stairs.add_floor_rug(bld, mats, floor_idx, rname, local_pos, size_xz, yaw_deg, tint)

static func get_wall_parent(bld: Dictionary, wall_side: String, floor_idx: int = 0) -> Node3D:
	return Stairs.get_wall_parent(bld, wall_side, floor_idx)

static func add_floor_wall_sconce(bld: Dictionary, mats: Materials, floor_idx: int, wall_side: String, sname: String, local_pos: Vector3, yaw_deg: float, energy: float = 1.9, range_m: float = 13.0) -> void:
	Stairs.add_floor_wall_sconce(bld, mats, floor_idx, wall_side, sname, local_pos, yaw_deg, energy, range_m)

static func add_oak_table_set(bld: Dictionary, mats: Materials, floor_idx: int, tname: String, local_base: Vector3, size_xz: Vector2, yaw_deg: float = 0.0, with_benches: bool = true, with_mugs: bool = false) -> void:
	Stairs.add_oak_table_set(bld, mats, floor_idx, tname, local_base, size_xz, yaw_deg, with_benches, with_mugs)

static func add_bookshelf(bld: Dictionary, mats: Materials, floor_idx: int, sname: String, local_base: Vector3, width: float, height: float, yaw_deg: float = 0.0) -> void:
	Stairs.add_bookshelf(bld, mats, floor_idx, sname, local_base, width, height, yaw_deg)

static func add_crate_stack(bld: Dictionary, mats: Materials, floor_idx: int, cname: String, local_base: Vector3, yaw_deg: float = 0.0, tex_key: String = "market_fruit_crates", crate_tint: Color = Color.WHITE) -> void:
	Stairs.add_crate_stack(bld, mats, floor_idx, cname, local_base, yaw_deg, tex_key, crate_tint)

static func add_bed(bld: Dictionary, mats: Materials, floor_idx: int, bname: String, local_base: Vector3, yaw_deg: float = 0.0, quilt_tint: Color = Color.WHITE) -> void:
	Stairs.add_bed(bld, mats, floor_idx, bname, local_base, yaw_deg, quilt_tint)

static func add_counter(bld: Dictionary, mats: Materials, floor_idx: int, cname: String, local_base: Vector3, length: float, depth: float, height: float, yaw_deg: float = 0.0, tex_key: String = "wood_oak_furniture") -> void:
	Stairs.add_counter(bld, mats, floor_idx, cname, local_base, length, depth, height, yaw_deg, tex_key)

static func add_barrel_cluster(bld: Dictionary, mats: Materials, floor_idx: int, cname: String, local_base: Vector3, count: int = 3, yaw_deg: float = 0.0) -> void:
	Stairs.add_barrel_cluster(bld, mats, floor_idx, cname, local_base, count, yaw_deg)

static func add_hearth_fireplace(bld: Dictionary, mats: Materials, floor_idx: int, hname: String, local_base: Vector3, yaw_deg: float = 0.0, scale_f: float = 1.0, hood_top_y: float = -999.0) -> OmniLight3D:
	return Stairs.add_hearth_fireplace(bld, mats, floor_idx, hname, local_base, yaw_deg, scale_f, hood_top_y)

static func add_pennant_banner(bld_or_parent: Variant, mats: Materials, wall_side_or_name: String, bname_or_pos: Variant, pos_or_w: Variant = 0.78, w_or_h: Variant = 1.35, h_or_yaw: Variant = 0.0, yaw_or_style: Variant = "crimson_gold", color_style: String = "crimson_gold", _static_batch: bool = false) -> Node3D:
	return Stairs.add_pennant_banner(bld_or_parent, mats, wall_side_or_name, bname_or_pos, pos_or_w, w_or_h, h_or_yaw, yaw_or_style, color_style, _static_batch)

static func add_weapon_shield_trophy(bld: Dictionary, mats: Materials, wall_side: String, wname: String, local_base: Vector3, width_m: float = 1.05, height_m: float = 1.22, yaw_deg: float = 0.0) -> Node3D:
	return Stairs.add_weapon_shield_trophy(bld, mats, wall_side, wname, local_base, width_m, height_m, yaw_deg)

static func add_wall_shield(parent: Node3D, mats: Materials, w_name: String, base_pos: Vector3, width_m: float = 1.05, height_m: float = 1.22, yaw_deg: float = 0.0, _static_batch: bool = false) -> Node3D:
	return Stairs.add_wall_shield(parent, mats, w_name, base_pos, width_m, height_m, yaw_deg, _static_batch)

static func add_shop_sign(parent: Node3D, mats: Materials, s_name: String, base_pos: Vector3, sign_type: String, width_m: float = 1.15, height_m: float = 0.95, yaw_deg: float = 0.0, _static_batch: bool = false) -> Node3D:
	return Stairs.add_shop_sign(parent, mats, s_name, base_pos, sign_type, width_m, height_m, yaw_deg, _static_batch)

static func apply_building_facade_craft(bld: Dictionary, mats: Materials, facade_style: String) -> int:
	return Facades.apply_building_facade_craft(bld, mats, facade_style)

static func update_building_state(bld: Dictionary, cam_mode: String, player_pos: Vector3, party_pts: Array, cam_pos: Vector3, dt: float) -> Dictionary:
	return Facades.update_building_state(bld, cam_mode, player_pos, party_pts, cam_pos, dt)
