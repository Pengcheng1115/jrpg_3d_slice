extends RefCounted

## BuildingKitR33 Exterior 3D Facade Craft & Runtime Cutaway/Door/Occluder Updater.

const Stairs: GDScript = preload("res://core/world/building_kit_r33_stairs.gd")
const Prop3DLib: GDScript = preload("res://core/world/prop_3d_library.gd")

const LAYER_SOLID: int = Stairs.LAYER_SOLID
const LAYER_CAMERA_WALL: int = Stairs.LAYER_CAMERA_WALL
const FLOOR_PLINTH_Y: float = Stairs.FLOOR_PLINTH_Y
const WAINSCOT_H: float = Stairs.WAINSCOT_H
const CUTCAP_H: float = Stairs.CUTCAP_H
const WALL_T: float = Stairs.WALL_T
const DOOR_TRIGGER_DIST: float = Stairs.DOOR_TRIGGER_DIST
const DOOR_RELEASE_DIST: float = Stairs.DOOR_RELEASE_DIST
const DOOR_OPEN_SEC: float = Stairs.DOOR_OPEN_SEC
const DOOR_CLOSE_SEC: float = Stairs.DOOR_CLOSE_SEC
const CUTAWAY_FADE_SEC: float = Stairs.CUTAWAY_FADE_SEC

static func _facade_side_metrics(bld: Dictionary, side_k: String) -> Dictionary:
	var W: float = float(bld.get("width", 20.0))
	var D: float = float(bld.get("depth", 16.0))
	var along_x: bool = (side_k == "south" or side_k == "north")
	var wall_face: float = (D * 0.5) if along_x else (W * 0.5)
	var out_sign: float = 1.0 if (side_k == "south" or side_k == "east") else -1.0
	var half_span: float = (W * 0.5 - 0.44) if along_x else (D * 0.5 - 0.44)
	return {
		"along_x": along_x,
		"wall_face": wall_face,
		"out_sign": out_sign,
		"s_min": -half_span,
		"s_max": half_span,
		"yaw_deg": Stairs._side_out_yaw_deg(side_k),
	}


static func _facade_local_bounds(bld: Dictionary, side_k: String, s0: float, s1: float, out_near: float, out_far: float) -> Dictionary:
	var m: Dictionary = _facade_side_metrics(bld, side_k)
	var along_x: bool = bool(m["along_x"])
	var wf: float = float(m["wall_face"])
	var os: float = float(m["out_sign"])
	var p0: float = os * (wf + out_near)
	var p1: float = os * (wf + out_far)
	if along_x:
		return {"min_x": minf(s0, s1), "max_x": maxf(s0, s1), "min_z": minf(p0, p1), "max_z": maxf(p0, p1)}
	return {"min_x": minf(p0, p1), "max_x": maxf(p0, p1), "min_z": minf(s0, s1), "max_z": maxf(s0, s1)}


static func _record_facade_placed(
	bld: Dictionary,
	side_k: String,
	s0: float,
	s1: float,
	y0: float,
	y1: float,
	out_near: float,
	out_far: float,
	tag: String
) -> void:
	var fp: Dictionary = bld.get("_facade_placed", {}) as Dictionary
	var arr: Array = fp.get(side_k, []) as Array
	arr.append({
		"s0": minf(s0, s1),
		"s1": maxf(s0, s1),
		"y0": minf(y0, y1),
		"y1": maxf(y0, y1),
		"out_near": minf(out_near, out_far),
		"out_far": maxf(out_near, out_far),
		"tag": tag,
	})
	fp[side_k] = arr
	bld["_facade_placed"] = fp


static func _collect_ext_meshes_bounds(bld: Dictionary) -> Array[Dictionary]:
	if bld.has("_facade_ext_mesh_bounds"):
		return bld["_facade_ext_mesh_bounds"] as Array[Dictionary]
	var out: Array[Dictionary] = []
	var root_n: Node = bld.get("root", null) as Node
	var ext_map: Dictionary = bld.get("ext_floor_groups", {}) as Dictionary
	for grp_v: Variant in ext_map.values():
		var grp: Node = grp_v as Node
		if grp == null or not is_instance_valid(grp):
			continue
		var stack: Array[Node] = [grp]
		while not stack.is_empty():
			var cur: Node = stack.pop_back() as Node
			if cur is MeshInstance3D:
				var mi: MeshInstance3D = cur as MeshInstance3D
				if mi.mesh != null:
					var xform: Transform3D = Transform3D.IDENTITY
					var p: Node = mi
					while p != null and p != root_n:
						if p is Node3D:
							xform = (p as Node3D).transform * xform
						p = p.get_parent()
					var aabb: AABB = xform * mi.mesh.get_aabb()
					out.append({
						"min_x": aabb.position.x,
						"max_x": aabb.end.x,
						"min_z": aabb.position.z,
						"max_z": aabb.end.z,
						"y0": aabb.position.y,
						"y1": aabb.end.y,
					})
			for ch_v: Variant in cur.get_children():
				stack.append(ch_v as Node)
	return out


static func _is_facade_clear(
	bld: Dictionary,
	side_k: String,
	s0: float,
	s1: float,
	y0: float,
	y1: float,
	out_far: float,
	pad_s: float = 0.14,
	pad_y: float = 0.08,
	ignore_openings: bool = false,
	out_near_req: float = 0.004,
	check_placed: bool = false
) -> bool:
	var m: Dictionary = _facade_side_metrics(bld, side_k)
	var s_min: float = float(m["s_min"])
	var s_max: float = float(m["s_max"])
	if s0 < s_min - 0.02 or s1 > s_max + 0.02:
		return false

	var ops: Array = (bld.get("openings_by_wall", {}) as Dictionary).get(side_k, []) as Array
	if not ignore_openings:
		for op_v: Variant in ops:
			var od: Dictionary = op_v as Dictionary
			if minf(s1 + pad_s, float(od["s1"])) - maxf(s0 - pad_s, float(od["s0"])) > 0.0:
				if minf(y1 + pad_y, float(od["y1"])) - maxf(y0 - pad_y, float(od["y0"])) > 0.0:
					return false

	# South porch, awning, sign, and front flowers clearance
	if side_k == "south":
		var door_x: float = float(bld.get("door_x", 0.0))
		var door_w: float = float(bld.get("door_width", 2.8))
		var door_h: float = float(bld.get("door_height", 3.0))
		var porch_w: float = float(bld.get("porch_w", door_w + 1.80))
		if y0 < door_h + 1.25:
			var p_s0: float = door_x - porch_w * 0.5 - 0.36
			var p_s1: float = door_x + porch_w * 0.5 + 0.36
			if minf(s1, p_s1) - maxf(s0, p_s0) > 0.0:
				return false
		if out_far > 0.18 and y0 < 0.72:
			for fx: Variant in (bld.get("front_flower_xs", []) as Array):
				var fxf: float = float(fx)
				if minf(s1, fxf + 0.64) - maxf(s0, fxf - 0.64) > 0.0:
					return false
		var sign_k: String = str(bld.get("sign_kind", ""))
		if not sign_k.is_empty() and out_far > 0.30:
			var W: float = float(bld.get("width", 20.0))
			var sx: float = float(bld.get("sign_local_x", door_x + minf(W * 0.5 - 0.75, door_w * 0.5 + 1.28)))
			var sy: float = minf(float(bld.get("wall_top_y", 8.8)) - 0.85, door_h + 0.24)
			if minf(s1, sx + 0.75) - maxf(s0, sx - 0.75) > 0.0 and minf(y1, sy + 0.85) - maxf(y0, sy - 0.45) > 0.0:
				return false

	var lb: Dictionary = _facade_local_bounds(bld, side_k, s0 - 0.12, s1 + 0.12, maxf(0.0, out_near_req) - 0.02, out_far + 0.15)
	for bs_v: Variant in (bld.get("balcony_spans", []) as Array):
		var bs: Dictionary = bs_v as Dictionary
		if minf(float(lb["max_x"]), float(bs["max_x"])) - maxf(float(lb["min_x"]), float(bs["min_x"])) > 0.0:
			if minf(float(lb["max_z"]), float(bs["max_z"])) - maxf(float(lb["min_z"]), float(bs["min_z"])) > 0.0:
				if minf(y1, float(bs["y1"])) - maxf(y0, float(bs["y0"])) > 0.0:
					return false

	for sr_v: Variant in (bld.get("ext_stair_rects", []) as Array):
		var sr: Dictionary = sr_v as Dictionary
		if minf(float(lb["max_x"]), float(sr["max_x"])) - maxf(float(lb["min_x"]), float(sr["min_x"])) > 0.0:
			if minf(float(lb["max_z"]), float(sr["max_z"])) - maxf(float(lb["min_z"]), float(sr["min_z"])) > 0.0:
				if minf(y1, float(sr["y1"])) - maxf(y0, float(sr["y0"])) > 0.0:
					return false

	for em_d: Dictionary in _collect_ext_meshes_bounds(bld):
		if minf(float(lb["max_x"]), float(em_d["max_x"])) - maxf(float(lb["min_x"]), float(em_d["min_x"])) > 0.0:
			if minf(float(lb["max_z"]), float(em_d["max_z"])) - maxf(float(lb["min_z"]), float(em_d["min_z"])) > 0.0:
				if minf(y1 + 0.04, float(em_d["y1"])) - maxf(y0 - 0.04, float(em_d["y0"])) > 0.0:
					return false

	if check_placed:
		var placed_arr: Array = (bld.get("_facade_placed", {}) as Dictionary).get(side_k, []) as Array
		for p_v: Variant in placed_arr:
			var pd: Dictionary = p_v as Dictionary
			if minf(s1 + 0.025, float(pd["s1"])) - maxf(s0 - 0.025, float(pd["s0"])) > 0.0:
				if minf(y1 + 0.025, float(pd["y1"])) - maxf(y0 - 0.025, float(pd["y0"])) > 0.0:
					if minf(out_far + 0.025, float(pd["out_far"])) - maxf(out_near_req - 0.025, float(pd["out_near"])) > 0.0:
						return false

	return true


static func _add_facade_box(
	bld: Dictionary,
	mats: Materials,
	side_k: String,
	fi: int,
	bname: String,
	s_center: float,
	y_bot: float,
	y_top: float,
	out_near: float,
	out_far: float,
	span_s: float,
	tex_key: String,
	tile_m: float = 2.4,
	tint: Color = Color.WHITE,
	add_col: bool = false,
	emissive: float = 0.0,
	cast_shadow: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON,
	counter: Array[int] = [],
	record_placed: bool = true
) -> MeshInstance3D:
	var h: float = y_top - y_bot
	var d_out: float = out_far - out_near
	if h < 0.025 or d_out < 0.015 or span_s < 0.025:
		return null
	var m: Dictionary = _facade_side_metrics(bld, side_k)
	var along_x: bool = bool(m["along_x"])
	var wf: float = float(m["wall_face"])
	var os: float = float(m["out_sign"])
	var perp_ctr: float = os * (wf + (out_near + out_far) * 0.5)
	var y_ctr: float = (y_bot + y_top) * 0.5
	var pos: Vector3 = Vector3(s_center, y_ctr, perp_ctr) if along_x else Vector3(perp_ctr, y_ctr, s_center)
	var sz: Vector3 = Vector3(span_s, h, d_out) if along_x else Vector3(d_out, h, span_s)

	var parent_grp: Node3D = Stairs.get_wall_parent(bld, side_k, fi)
	var mi: MeshInstance3D = Stairs._add_vis_box(parent_grp, mats, bname, pos, sz, tex_key, tile_m, tint, 0.0, false, false, emissive, cast_shadow)

	var solid_body: StaticBody3D = bld.get("solid_body", null) as StaticBody3D
	if add_col and solid_body != null:
		var col_near: float = maxf(0.0, out_near)
		var col_d: float = maxf(0.08, out_far - col_near)
		var col_perp: float = os * (wf + (col_near + out_far) * 0.5)
		var col_pos: Vector3 = Vector3(s_center, y_ctr, col_perp) if along_x else Vector3(col_perp, y_ctr, s_center)
		var col_sz: Vector3 = Vector3(span_s, h, col_d) if along_x else Vector3(col_d, h, span_s)
		Stairs._add_col_shape(solid_body, bname + "_Col", col_pos, col_sz)

	if record_placed:
		_record_facade_placed(bld, side_k, s_center - span_s * 0.5, s_center + span_s * 0.5, y_bot, y_top, out_near, out_far, bname)

	if not counter.is_empty():
		counter[0] += 1
	return mi


static func _add_facade_glass(
	bld: Dictionary,
	mats: Materials,
	side_k: String,
	fi: int,
	gname: String,
	s_center: float,
	y_bot: float,
	y_top: float,
	out_dist: float,
	span_s: float,
	tint: Color = Color(0.84, 0.94, 1.0, 0.16)
) -> MeshInstance3D:
	var h: float = y_top - y_bot
	if h < 0.08 or span_s < 0.08:
		return null
	var m: Dictionary = _facade_side_metrics(bld, side_k)
	var along_x: bool = bool(m["along_x"])
	var wf: float = float(m["wall_face"])
	var os: float = float(m["out_sign"])
	var perp: float = os * (wf + out_dist)
	var pos: Vector3 = Vector3(s_center, (y_bot + y_top) * 0.5, perp) if along_x else Vector3(perp, (y_bot + y_top) * 0.5, s_center)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = gname
	var qm: QuadMesh = QuadMesh.new()
	qm.size = Vector2(span_s, h)
	mi.mesh = qm
	if mats != null:
		mi.material_override = mats.get_clear_window_glass_mat(tint)
	else:
		mi.material_override = mats.get_glass_mat(tint)
	mi.position = pos
	mi.rotation_degrees.y = float(m["yaw_deg"])
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Stairs.get_wall_parent(bld, side_k, fi).add_child(mi)
	mats.mark_no_batch(mi)
	return mi


static func _add_facade_cyl(
	bld: Dictionary,
	mats: Materials,
	side_k: String,
	fi: int,
	cname: String,
	s_center: float,
	y_bot: float,
	y_top: float,
	out_center: float,
	radius: float,
	radial_segs: int,
	tex_key: String,
	tint: Color = Color.WHITE,
	add_col: bool = false,
	emissive: float = 0.0,
	cast_shadow: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON,
	counter: Array[int] = [],
	record_placed: bool = true
) -> MeshInstance3D:
	var h: float = y_top - y_bot
	if h < 0.025 or radius < 0.02:
		return null
	var m: Dictionary = _facade_side_metrics(bld, side_k)
	var along_x: bool = bool(m["along_x"])
	var wf: float = float(m["wall_face"])
	var os: float = float(m["out_sign"])
	var perp_ctr: float = os * (wf + out_center)
	var y_ctr: float = (y_bot + y_top) * 0.5
	var pos: Vector3 = Vector3(s_center, y_ctr, perp_ctr) if along_x else Vector3(perp_ctr, y_ctr, s_center)

	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = h
	cm.radial_segments = maxi(8, radial_segs)
	cm.rings = 1
	var st: SurfaceTool = SurfaceTool.new()
	st.create_from(cm, 0)
	st.generate_tangents()
	var arr_m: ArrayMesh = st.commit()
	var mat: ShaderMaterial = mats.get_world_mat(tex_key, Vector2(2.0, maxf(1.0, h)), tint, false, false, emissive)
	if arr_m != null and arr_m.get_surface_count() > 0 and mat != null:
		arr_m.surface_set_material(0, mat)

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = cname
	mi.mesh = arr_m
	mi.position = pos
	mi.cast_shadow = cast_shadow
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	Stairs.get_wall_parent(bld, side_k, fi).add_child(mi)
	mats.mark_no_batch(mi)

	var solid_body: StaticBody3D = bld.get("solid_body", null) as StaticBody3D
	if add_col and solid_body != null:
		Stairs._add_cyl_col_shape(solid_body, cname + "_Col", pos, radius, h)

	if record_placed:
		_record_facade_placed(bld, side_k, s_center - radius, s_center + radius, y_bot, y_top, out_center - radius, out_center + radius, cname)

	if not counter.is_empty():
		counter[0] += 1
	return mi


static func _will_have_display_bay(bld: Dictionary, style: String, side_k: String, od: Dictionary) -> bool:
	if not (style in ["alchemy", "bakery"]) or side_k != "south":
		return false
	if str(od.get("kind", "")) != "window" or float(od["y0"]) >= 2.6:
		return false
	var plinth_y: float = float(bld.get("plinth_y", FLOOR_PLINTH_Y))
	var s0: float = float(od["s0"])
	var s1: float = float(od["s1"])
	var y1: float = float(od["y1"])
	var smid: float = (s0 + s1) * 0.5
	var bay_w: float = minf(1.66, (s1 - s0) - 0.08)
	var bay_out_chk: float = 0.54 if style == "alchemy" else 0.44
	return _is_facade_clear(bld, "south", smid - bay_w * 0.5, smid + bay_w * 0.5, -plinth_y, y1 + 0.30, bay_out_chk, 0.02, 0.02, true)


static func _facade_style_mats(style: String) -> Dictionary:
	var is_stone_style: bool = style in ["chapel", "guild", "mayor", "smithy"]
	var is_timber_style: bool = style in ["tavern", "alchemy", "bakery"]
	var quoin_tex: String = "curb_stone" if style in ["chapel", "guild", "mayor", "alchemy"] else ("hearth_brick_stone" if style == "bakery" else "stone_foundation")
	if style == "tavern":
		quoin_tex = "timber_beam_dark"
	var quoin_tint: Color = Color(1.02, 0.99, 0.95) if is_stone_style else Color(0.96, 0.92, 0.88)
	var trim_tex: String = "curb_stone" if style in ["chapel", "guild", "mayor"] else "timber_beam_dark"
	var trim_tint: Color = Color(1.00, 0.97, 0.92) if trim_tex == "curb_stone" else Color.WHITE
	return {
		"is_stone": is_stone_style,
		"is_timber": is_timber_style,
		"quoin_tex": quoin_tex,
		"quoin_tint": quoin_tint,
		"trim_tex": trim_tex,
		"trim_tint": trim_tint,
	}


static func _collect_ext_block_s_gaps(
	bld: Dictionary,
	side_k: String,
	y0: float,
	y1: float,
	out_near: float,
	out_far: float,
	pad_s: float = 0.10
) -> Array[Vector2]:
	var gaps: Array[Vector2] = []
	var m: Dictionary = _facade_side_metrics(bld, side_k)
	var along_x: bool = bool(m["along_x"])
	var wf: float = float(m["wall_face"])
	var os: float = float(m["out_sign"])
	var p0: float = os * (wf + out_near)
	var p1: float = os * (wf + out_far)
	var p_min: float = minf(p0, p1) - 0.15
	var p_max: float = maxf(p0, p1) + 0.15

	var blocks: Array[Dictionary] = []
	for arr_key: String in ["balcony_spans", "ext_stair_rects"]:
		for r_v: Variant in (bld.get(arr_key, []) as Array):
			blocks.append(r_v as Dictionary)
	blocks.append_array(_collect_ext_meshes_bounds(bld))

	for rd: Dictionary in blocks:
		if minf(y1 + 0.06, float(rd["y1"])) - maxf(y0 - 0.06, float(rd["y0"])) <= 0.0:
			continue
		var perp_a: float = float(rd["min_z"]) if along_x else float(rd["min_x"])
		var perp_b: float = float(rd["max_z"]) if along_x else float(rd["max_x"])
		if minf(p_max, perp_b) - maxf(p_min, perp_a) <= 0.0:
			continue
		var rs0: float = float(rd["min_x"]) if along_x else float(rd["min_z"])
		var rs1: float = float(rd["max_x"]) if along_x else float(rd["max_z"])
		gaps.append(Vector2(rs0 - pad_s, rs1 + pad_s))
	return gaps


static func _build_facade_quoins_and_windows(
	bld: Dictionary,
	mats: Materials,
	style: String,
	counter: Array[int]
) -> void:
	var W: float = float(bld.get("width", 20.0))
	var D: float = float(bld.get("depth", 16.0))
	var plinth_y: float = float(bld.get("plinth_y", FLOOR_PLINTH_Y))
	var floor_2f_y: float = float(bld.get("floor_2f_y", 4.4))
	var has_2f: bool = bool(bld.get("has_2f", true))
	var wall_top_y: float = float(bld.get("wall_top_y", 8.8))
	var ext_stair_side: String = str(bld.get("ext_stair_side", ""))

	var sm: Dictionary = _facade_style_mats(style)
	var is_stone_style: bool = bool(sm["is_stone"])
	var is_timber_style: bool = bool(sm["is_timber"])
	var is_stone_belt: bool = bool(bld.get("is_stone_belt", style in ["chapel", "guild", "mayor"]))
	var ext_b0: float = float(bld.get("ext_belt_y0", floor_2f_y - 0.12))
	var ext_b1: float = float(bld.get("ext_belt_y1", floor_2f_y + (0.12 if is_stone_belt else 0.06)))
	var quoin_tex: String = str(sm["quoin_tex"])
	var quoin_tint: Color = sm["quoin_tint"] as Color
	var trim_tex: String = str(sm["trim_tex"])
	var trim_tint: Color = sm["trim_tint"] as Color

	# 1. Stepped 3D Corner Stone Quoins / Timber Corner Piers wrapped cleanly OUTSIDE walls (0 overlap w/ skirt, corner posts or cutcaps!)
	var corner_defs: Array = [
		["NW", -1.0, -1.0, "north", "west"],
		["NE",  1.0, -1.0, "north", "east"],
		["SW", -1.0,  1.0, "south", "west"],
		["SE",  1.0,  1.0, "south", "east"],
	]
	for cd_v: Variant in corner_defs:
		var cd: Array = cd_v as Array
		var ctag: String = str(cd[0])
		var sx: float = float(cd[1])
		var sz: float = float(cd[2])
		var ns_side: String = str(cd[3])
		var ew_side: String = str(cd[4])

		var q_bands: Array = [
			[0, -plinth_y, WAINSCOT_H - 0.04, 0.11],
			[0, WAINSCOT_H + CUTCAP_H + 0.04, 1.56, 0.09],
			[0, 1.62, 2.74, 0.11],
			[0, 2.80, minf(floor_2f_y - 0.34, ext_b0 - 0.04), 0.09],
		]
		if has_2f:
			var q2_start: float = ext_b1 + 0.04
			q_bands.append([1, q2_start, floor_2f_y + 1.02, 0.10])
			q_bands.append([1, floor_2f_y + 1.08, floor_2f_y + 2.02, 0.085])
			q_bands.append([1, floor_2f_y + 2.08, floor_2f_y + 3.08, 0.105])
			q_bands.append([1, floor_2f_y + 3.14, wall_top_y - 0.42, 0.09])

		for qi: int in range(q_bands.size()):
			var qb: Array = q_bands[qi] as Array
			var qfi: int = int(qb[0])
			var qy0: float = float(qb[1])
			var qy1: float = float(qb[2])
			var q_proj: float = float(qb[3])
			var qh: float = qy1 - qy0
			if qh < 0.14:
				continue
			var qymid: float = (qy0 + qy1) * 0.5
			var arm_len: float = 0.42
			# N/S outer wrap plate (extends cleanly past corner by q_proj, z strictly outside D*0.5 + 0.004)
			var p_ns: Node3D = Stairs.get_wall_parent(bld, ns_side, qfi)
			var ns_span: float = arm_len + q_proj
			var ns_pos: Vector3 = Vector3(sx * (W * 0.5 + q_proj - ns_span * 0.5), qymid, sz * (D * 0.5 + q_proj * 0.5 + 0.004))
			var ns_sz: Vector3 = Vector3(ns_span, qh, q_proj)
			Stairs._add_vis_box(p_ns, mats, "FacadeQuoinNS_%s_%d" % [ctag, qi], ns_pos, ns_sz, quoin_tex, 1.6, quoin_tint)
			# E/W outer wrap plate (stops flush at D*0.5 so 0 overlap with N/S wrap plate, x strictly outside W*0.5 + 0.004)
			var p_ew: Node3D = Stairs.get_wall_parent(bld, ew_side, qfi)
			var ew_pos: Vector3 = Vector3(sx * (W * 0.5 + q_proj * 0.5 + 0.004), qymid, sz * (D * 0.5 - arm_len * 0.5))
			var ew_sz: Vector3 = Vector3(q_proj, qh, arm_len)
			Stairs._add_vis_box(p_ew, mats, "FacadeQuoinEW_%s_%d" % [ctag, qi], ew_pos, ew_sz, quoin_tex, 1.6, quoin_tint)
			_record_facade_placed(bld, ns_side, sx * (W * 0.5 - arm_len), sx * (W * 0.5 + q_proj), qy0, qy1, 0.004, q_proj + 0.02, "Quoin")
			_record_facade_placed(bld, ew_side, sz * (D * 0.5 - arm_len), sz * (D * 0.5 + q_proj), qy0, qy1, 0.004, q_proj + 0.02, "Quoin")
			counter[0] += 2

	# 2. Automatic 3D Window Relief on ALL Windows (skipping 1F south bays owned by display bay builder, & clearing ext_stairs!)
	var openings_by_wall: Dictionary = bld.get("openings_by_wall", {}) as Dictionary
	for side_k: String in ["north", "south", "east", "west"]:
		var ops: Array = openings_by_wall.get(side_k, []) as Array
		var is_ext_stair_wall: bool = (side_k == ext_stair_side)
		for wi: int in range(ops.size()):
			var od: Dictionary = ops[wi] as Dictionary
			if str(od.get("kind", "")) != "window":
				continue
			if _will_have_display_bay(bld, style, side_k, od):
				continue
			var s0: float = float(od["s0"])
			var s1: float = float(od["s1"])
			var y0: float = float(od["y0"])
			var y1: float = float(od["y1"])
			var smid: float = (s0 + s1) * 0.5
			var ww: float = s1 - s0
			var fi: int = 1 if (has_2f and y0 >= floor_2f_y - 0.25) else 0
			var min_floor_cap: float = maxf(ext_b1 + 0.04, floor_2f_y + WAINSCOT_H + CUTCAP_H + 0.02) if fi >= 1 else (WAINSCOT_H + CUTCAP_H + 0.02)
			var max_ceil_y: float = minf(floor_2f_y - 0.34, ext_b0 - 0.04) if (fi == 0 and has_2f) else (wall_top_y - 0.42)

			var sill_y1: float = y0 - 0.025
			var sill_y0: float = maxf(min_floor_cap, sill_y1 - 0.11)
			var sill_hs: float = (ww + 0.28) * 0.5
			if sill_y1 - sill_y0 >= 0.05 and _is_facade_clear(bld, side_k, smid - sill_hs, smid + sill_hs, sill_y0, sill_y1, 0.17, 0.04, 0.02, true, 0.004, true):
				_add_facade_box(bld, mats, side_k, fi, "FacadeWinSill_%s_%d" % [side_k, wi], smid, sill_y0, sill_y1, 0.004, 0.17, ww + 0.28, trim_tex, 1.4, trim_tint, false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
				for bsgn: float in [-1.0, 1.0]:
					var corb_s: float = smid + bsgn * (ww * 0.36)
					var corb_y1: float = sill_y0 - 0.025
					var corb_y0: float = maxf(min_floor_cap, corb_y1 - 0.13)
					if corb_y1 - corb_y0 >= 0.05 and _is_facade_clear(bld, side_k, corb_s - 0.08, corb_s + 0.08, corb_y0, corb_y1, 0.12, 0.04, 0.02, true, 0.004, true):
						_add_facade_box(bld, mats, side_k, fi, "FacadeWinCorb_%s_%d_%d" % [side_k, wi, int(bsgn)], corb_s, corb_y0, corb_y1, 0.004, 0.12, 0.15, trim_tex, 1.0, trim_tint, false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter)

			var hood_y0: float = y1 + 0.025
			var hood_y1: float = minf(max_ceil_y, hood_y0 + 0.14)
			var hood_hs: float = (ww + 0.34) * 0.5
			if hood_y1 - hood_y0 >= 0.05 and _is_facade_clear(bld, side_k, smid - hood_hs, smid + hood_hs, hood_y0, hood_y1, 0.18, 0.04, 0.02, true, 0.004, true):
				_add_facade_box(bld, mats, side_k, fi, "FacadeWinHood_%s_%d" % [side_k, wi], smid, hood_y0, hood_y1, 0.004, 0.18, ww + 0.34, trim_tex, 1.5, trim_tint, false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
				var key_y0: float = hood_y1 + 0.005
				var key_y1: float = minf(max_ceil_y, key_y0 + 0.15)
				if is_stone_style and key_y1 - key_y0 >= 0.06 and _is_facade_clear(bld, side_k, smid - 0.14, smid + 0.14, key_y0, key_y1, 0.21, 0.04, 0.02, true, 0.004, true):
					_add_facade_box(bld, mats, side_k, fi, "FacadeWinKey_%s_%d" % [side_k, wi], smid, key_y0, key_y1, 0.004, 0.21, 0.26, quoin_tex, 1.0, quoin_tint, false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter)

			var shut_w: float = 0.32 if (style in ["mayor", "tavern", "bakery", "alchemy"]) else 0.15
			var shut_tex: String = "plaster_sage_trim" if style == "mayor" else ("roof_slate_blue" if style == "bakery" else ("wood_oak_furniture" if is_timber_style else quoin_tex))
			var shut_tint: Color = Color(0.46, 0.72, 0.48) if style == "mayor" else (Color(0.84, 0.90, 0.98) if style == "bakery" else Color(0.88, 0.76, 0.62))
			for lsgn: float in [-1.0, 1.0]:
				var sh_s0: float = (s0 - 0.04 - shut_w) if lsgn < 0.0 else (s1 + 0.04)
				var sh_s1: float = sh_s0 + shut_w
				if _is_facade_clear(bld, side_k, sh_s0, sh_s1, y0 + 0.03, y1 - 0.03, 0.13, 0.06, 0.04, false, 0.004, true):
					_add_facade_box(bld, mats, side_k, fi, "FacadeWinSide_%s_%d_%d" % [side_k, wi, int(lsgn)], (sh_s0 + sh_s1) * 0.5, y0 + 0.03, y1 - 0.03, 0.004, 0.08, shut_w, shut_tex, 1.2, shut_tint, false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
					if shut_w >= 0.25:
						for slat_i: int in range(3):
							var slat_y: float = lerpf(y0 + 0.24, y1 - 0.24, float(slat_i) / 2.0)
							_add_facade_box(bld, mats, side_k, fi, "FacadeShutterSlat_%s_%d_%d_%d" % [side_k, wi, int(lsgn), slat_i], (sh_s0 + sh_s1) * 0.5, slat_y - 0.04, slat_y + 0.04, 0.084, 0.125, shut_w - 0.05, "timber_beam_dark", 0.8, Color.WHITE, false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter, false)

			if fi == 1 and (not is_ext_stair_wall) and (style in ["mayor", "tavern", "bakery", "alchemy"]):
				var fbox_y1: float = sill_y0 - 0.025
				var fbox_y0: float = fbox_y1 - 0.26
				if fbox_y0 >= min_floor_cap and _is_facade_clear(bld, side_k, smid - 0.55, smid + 0.55, fbox_y0, fbox_y1 + 0.26, 0.30, 0.05, 0.04, true, 0.004, true):
					_add_facade_box(bld, mats, side_k, 1, "FacadeWinBox_%s_%d" % [side_k, wi], smid, fbox_y0, fbox_y1, 0.004, 0.26, minf(1.15, ww * 0.78), "wood_oak_furniture", 1.2, Color(0.92, 0.82, 0.70), true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter)
					_add_facade_box(bld, mats, side_k, 1, "FacadeWinLeaf_%s_%d" % [side_k, wi], smid, fbox_y1 + 0.005, fbox_y1 + 0.16, 0.02, 0.24, minf(1.05, ww * 0.70), "grass_terrace_wheat", 0.9, Color(0.46, 0.82, 0.34), false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter)
					_add_facade_box(bld, mats, side_k, 1, "FacadeWinFlower_%s_%d" % [side_k, wi], smid, fbox_y1 + 0.165, fbox_y1 + 0.26, 0.05, 0.22, minf(0.85, ww * 0.56), "awning_red_cream", 0.7, Color(1.08, 0.64, 0.54), false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter)


static func _collect_placed_s_gaps(
	bld: Dictionary,
	side_k: String,
	y0: float,
	y1: float,
	out_near: float,
	out_far: float,
	pad_s: float = 0.04,
	exclude_prefix: String = ""
) -> Array[Vector2]:
	var gaps: Array[Vector2] = []
	var placed_arr: Array = (bld.get("_facade_placed", {}) as Dictionary).get(side_k, []) as Array
	for p_v: Variant in placed_arr:
		var pd: Dictionary = p_v as Dictionary
		if not exclude_prefix.is_empty() and str(pd.get("tag", "")).begins_with(exclude_prefix):
			continue
		if minf(y1 + 0.02, float(pd["y1"])) - maxf(y0 - 0.02, float(pd["y0"])) > 0.0:
			if minf(out_far + 0.02, float(pd["out_far"])) - maxf(out_near - 0.02, float(pd["out_near"])) > 0.0:
				gaps.append(Vector2(float(pd["s0"]) - pad_s, float(pd["s1"]) + pad_s))
	return gaps


static func _build_facade_belts_and_eaves(
	bld: Dictionary,
	mats: Materials,
	style: String,
	counter: Array[int]
) -> void:
	var floor_2f_y: float = float(bld.get("floor_2f_y", 4.4))
	var has_2f: bool = bool(bld.get("has_2f", true))
	var wall_top_y: float = float(bld.get("wall_top_y", 8.8))
	var has_rooftop: bool = bool(bld.get("has_rooftop_garden", false))
	var door_x: float = float(bld.get("door_x", 0.0))
	var door_w: float = float(bld.get("door_width", 2.8))
	var door_h: float = float(bld.get("door_height", 3.0))
	var porch_w: float = float(bld.get("porch_w", door_w + 1.80))
	var openings_by_wall: Dictionary = bld.get("openings_by_wall", {}) as Dictionary

	var sm: Dictionary = _facade_style_mats(style)
	var quoin_tex: String = str(sm["quoin_tex"])
	var quoin_tint: Color = sm["quoin_tint"] as Color
	var trim_tex: String = str(sm["trim_tex"])
	var trim_tint: Color = sm["trim_tint"] as Color

	for side_k: String in ["north", "south", "east", "west"]:
		var m: Dictionary = _facade_side_metrics(bld, side_k)
		var s_min: float = float(m["s_min"]) + 0.48
		var s_max: float = float(m["s_max"]) - 0.48
		var eave_fi: int = 1 if has_2f else 0
		var corb_y1: float = (wall_top_y - 0.40) if has_rooftop else (wall_top_y - 0.16)
		var corb_y0: float = corb_y1 - 0.24

		if not has_rooftop:
			var eave_gaps: Array[Vector2] = _collect_placed_s_gaps(bld, side_k, corb_y1 + 0.02, wall_top_y - 0.04, 0.004, 0.16, 0.03)
			eave_gaps.append_array(_collect_ext_block_s_gaps(bld, side_k, corb_y1 + 0.02, wall_top_y - 0.04, 0.004, 0.16, 0.06))
			var eave_segs: Array[Vector2] = Stairs._subtract_spans(s_min, s_max, eave_gaps)
			for ei: int in range(eave_segs.size()):
				var es: Vector2 = eave_segs[ei]
				if es.y - es.x >= 0.35:
					_add_facade_box(bld, mats, side_k, eave_fi, "FacadeEaveCornice_%s_%d" % [side_k, ei], (es.x + es.y) * 0.5, corb_y1 + 0.02, wall_top_y - 0.04, 0.004, 0.16, es.y - es.x, trim_tex, 2.2, trim_tint, false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)

		var n_corbs: int = maxi(4, int(round((s_max - s_min) / 2.4)))
		for ci: int in range(n_corbs):
			var cs: float = lerpf(s_min + 0.5, s_max - 0.5, float(ci) / float(maxi(1, n_corbs - 1)))
			if _is_facade_clear(bld, side_k, cs - 0.14, cs + 0.14, corb_y0, corb_y1, 0.18, 0.04, 0.02, false, 0.004, true):
				_add_facade_box(bld, mats, side_k, eave_fi, "FacadeEaveCorbel_%s_%d" % [side_k, ci], cs, corb_y0, corb_y1, 0.004, 0.17, 0.22, trim_tex, 1.0, trim_tint, false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter)

		if style == "chapel":
			var n_dent: int = maxi(8, int(round((s_max - s_min) / 1.15)))
			for di: int in range(n_dent):
				var ds: float = lerpf(s_min + 0.25, s_max - 0.25, float(di) / float(maxi(1, n_dent - 1)))
				if _is_facade_clear(bld, side_k, ds - 0.14, ds + 0.14, corb_y0 + 0.04, corb_y1 - 0.04, 0.21, 0.04, 0.02, false, 0.004, true):
					_add_facade_box(bld, mats, side_k, eave_fi, "FacadeChapelDentil_%s_%d" % [side_k, di], ds, corb_y0 + 0.04, corb_y1 - 0.04, 0.004, 0.20, 0.22, "curb_stone", 1.0, Color(1.04, 1.01, 0.96), false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter)

		var is_stone_belt: bool = bool(bld.get("is_stone_belt", style in ["chapel", "guild", "mayor"]))
		if has_2f and not is_stone_belt:
			var sc_y1: float = float(bld.get("ext_belt_y0", floor_2f_y - 0.12)) - 0.03
			var sc_y0: float = sc_y1 - 0.13
			var ops: Array = openings_by_wall.get(side_k, []) as Array
			var sc_gaps: Array[Vector2] = _collect_placed_s_gaps(bld, side_k, sc_y0, sc_y1, 0.004, 0.13, 0.03)
			sc_gaps.append_array(_collect_ext_block_s_gaps(bld, side_k, sc_y0, sc_y1, 0.004, 0.13, 0.08))
			if side_k == "south" and sc_y0 <= door_h + 1.40 and sc_y1 >= door_h - 0.25:
				sc_gaps.append(Vector2(door_x - porch_w * 0.5 - 0.34, door_x + porch_w * 0.5 + 0.34))
			for op_v: Variant in ops:
				var od: Dictionary = op_v as Dictionary
				if float(od["y0"]) <= sc_y1 + 0.15 and float(od["y1"]) >= sc_y0 - 0.65:
					sc_gaps.append(Vector2(float(od["s0"]) - 0.10, float(od["s1"]) + 0.10))
			var sc_segs: Array[Vector2] = Stairs._subtract_spans(s_min, s_max, sc_gaps)
			for si: int in range(sc_segs.size()):
				var sg: Vector2 = sc_segs[si]
				if sg.y - sg.x >= 0.35:
					_add_facade_box(bld, mats, side_k, 0, "FacadeStringcourse_%s_%d" % [side_k, si], (sg.x + sg.y) * 0.5, sc_y0, sc_y1, 0.004, 0.13, sg.y - sg.x, quoin_tex, 2.2, quoin_tint, false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter)


static func _build_facade_buttresses_or_pilasters(
	bld: Dictionary,
	mats: Materials,
	style: String,
	counter: Array[int]
) -> void:
	var plinth_y: float = float(bld.get("plinth_y", FLOOR_PLINTH_Y))
	var floor_2f_y: float = float(bld.get("floor_2f_y", 4.4))
	var has_2f: bool = bool(bld.get("has_2f", true))
	var wall_top_y: float = float(bld.get("wall_top_y", 8.8))
	var has_rooftop: bool = bool(bld.get("has_rooftop_garden", false))
	var ext_stair_side: String = str(bld.get("ext_stair_side", ""))
	var is_stone_belt: bool = bool(bld.get("is_stone_belt", style in ["chapel", "guild", "mayor"]))
	var ext_b0: float = float(bld.get("ext_belt_y0", floor_2f_y - 0.12))
	var ext_b1: float = float(bld.get("ext_belt_y1", floor_2f_y + (0.12 if is_stone_belt else 0.06)))

	var is_buttress: bool = (style in ["chapel", "smithy"])
	var mat_tex: String = "curb_stone" if style in ["chapel", "mayor", "alchemy"] else "stone_foundation"
	var mat_tint: Color = Color(1.02, 0.99, 0.95) if mat_tex == "curb_stone" else Color(0.94, 0.92, 0.88)
	if style == "bakery":
		mat_tex = "hearth_brick_stone"
		mat_tint = Color.WHITE

	var corb_y1: float = (wall_top_y - 0.40) if has_rooftop else (wall_top_y - 0.16)
	var corb_y0: float = corb_y1 - 0.24

	for side_k: String in ["north", "south", "east", "west"]:
		var m: Dictionary = _facade_side_metrics(bld, side_k)
		var s_min: float = float(m["s_min"])
		var s_max: float = float(m["s_max"])
		var span: float = s_max - s_min
		var bay_count: int = 4 if span >= 17.0 else 3
		var is_stair_wall: bool = (side_k == ext_stair_side)
		var deep_out: float = (0.34 if is_buttress else 0.22) if not is_stair_wall else 0.11

		for bi: int in range(bay_count):
			var cand_s: float = lerpf(s_min + 1.4, s_max - 1.4, float(bi) / float(maxi(1, bay_count - 1)))
			var pw: float = 0.56 if is_buttress else 0.44
			var top_1f: float = ((ext_b0 - 0.03) if is_stone_belt else (floor_2f_y - 0.34)) if has_2f else (corb_y0 - 0.03)
			if _is_facade_clear(bld, side_k, cand_s - pw * 0.5, cand_s + pw * 0.5, -plinth_y, top_1f, deep_out + 0.08, 0.22, 0.10, false, 0.004, true):
				# Split cleanly across 1F CutCap [0.52..0.64] and stack Drip strictly above Sub1F
				_add_facade_box(bld, mats, side_k, 0, "FacadePierBase1F_%s_%d" % [side_k, bi], cand_s, -plinth_y, WAINSCOT_H - 0.03, 0.004, deep_out + 0.06, pw + 0.08, mat_tex, 1.8, mat_tint, deep_out >= 0.14, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
				_add_facade_box(bld, mats, side_k, 0, "FacadePierSub1F_%s_%d" % [side_k, bi], cand_s, WAINSCOT_H + CUTCAP_H + 0.03, 1.15, 0.004, deep_out + 0.04, pw + 0.04, mat_tex, 1.8, mat_tint, deep_out >= 0.14, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
				var shaft_y0: float = 1.16
				if is_buttress and deep_out >= 0.20:
					_add_facade_box(bld, mats, side_k, 0, "FacadeButtressDrip1F_%s_%d" % [side_k, bi], cand_s, 1.16, 1.34, 0.004, deep_out + 0.10, pw + 0.12, "curb_stone", 1.2, mat_tint, true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter)
					shaft_y0 = 1.35
				_add_facade_box(bld, mats, side_k, 0, "FacadePierShaft1F_%s_%d" % [side_k, bi], cand_s, shaft_y0, top_1f, 0.004, deep_out, pw, mat_tex, 2.0, mat_tint, deep_out >= 0.14, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)

			if has_2f and (style in ["chapel", "guild", "mayor", "smithy"]):
				var up_out: float = maxf(0.10, deep_out - 0.08)
				var base2_y0: float = ext_b1 + 0.03
				var base2_y1: float = base2_y0 + 0.34
				var top_2f: float = corb_y0 - 0.03
				if _is_facade_clear(bld, side_k, cand_s - pw * 0.5, cand_s + pw * 0.5, base2_y0, top_2f, up_out + 0.06, 0.22, 0.10, false, 0.004, true):
					_add_facade_box(bld, mats, side_k, 1, "FacadePierBase2F_%s_%d" % [side_k, bi], cand_s, base2_y0, base2_y1, 0.004, up_out + 0.03, pw, mat_tex, 1.8, mat_tint, up_out >= 0.14, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
					var shaft2_y1: float = (top_2f - 0.25) if is_buttress else top_2f
					_add_facade_box(bld, mats, side_k, 1, "FacadePier2F_%s_%d" % [side_k, bi], cand_s, base2_y1 + 0.01, shaft2_y1, 0.004, up_out, pw - 0.06, mat_tex, 2.0, mat_tint, up_out >= 0.16, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
					if is_buttress:
						_add_facade_box(bld, mats, side_k, 1, "FacadeButtressCap2F_%s_%d" % [side_k, bi], cand_s, top_2f - 0.24, top_2f, 0.004, up_out + 0.06, pw + 0.04, "curb_stone", 1.2, mat_tint, false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter)


static func _build_facade_half_timber_2f(
	bld: Dictionary,
	mats: Materials,
	timber_tex: String,
	timber_tint: Color,
	counter: Array[int]
) -> void:
	if not bool(bld.get("has_2f", true)):
		return
	var floor_2f_y: float = float(bld.get("floor_2f_y", 4.4))
	var wall_top_y: float = float(bld.get("wall_top_y", 8.8))
	var has_rooftop: bool = bool(bld.get("has_rooftop_garden", false))
	var y_lo: float = float(bld.get("ext_belt_y1", floor_2f_y + 0.06)) + 0.03
	var corb_y0: float = ((wall_top_y - 0.40) if has_rooftop else (wall_top_y - 0.16)) - 0.24
	var y_hi: float = corb_y0 - 0.03
	if y_hi - y_lo < 0.80:
		return
	var rail_y: float = lerpf(y_lo, y_hi, 0.50)

	for side_k: String in ["north", "south", "east", "west"]:
		var m: Dictionary = _facade_side_metrics(bld, side_k)
		var s_min: float = float(m["s_min"]) + 0.48
		var s_max: float = float(m["s_max"]) - 0.48
		var n_studs: int = maxi(4, int(round((s_max - s_min) / 2.2)))
		for si: int in range(n_studs):
			var cs: float = lerpf(s_min + 0.35, s_max - 0.35, float(si) / float(maxi(1, n_studs - 1)))
			if _is_facade_clear(bld, side_k, cs - 0.11, cs + 0.11, y_lo, y_hi, 0.075, 0.38, 0.06, false, 0.004, true):
				# Split vertically across MidRail and strictly below TopPlate (0 overlap!)
				_add_facade_box(bld, mats, side_k, 1, "FacadeTimberStudLo_%s_%d" % [side_k, si], cs, y_lo, rail_y - 0.075, 0.004, 0.065, 0.17, timber_tex, 2.0, timber_tint, false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
				_add_facade_box(bld, mats, side_k, 1, "FacadeTimberStudHi_%s_%d" % [side_k, si], cs, rail_y + 0.075, y_hi - 0.145, 0.004, 0.065, 0.17, timber_tex, 2.0, timber_tint, false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)

		# Horizontal timber top plate & mid rail proud at out=0.095, split cleanly around openings & chimneys/pipes/ext_stairs
		var ops: Array = (bld.get("openings_by_wall", {}) as Dictionary).get(side_k, []) as Array
		for h_tag_pair: Array in [["TopPlate", y_hi - 0.14, y_hi], ["MidRail", rail_y - 0.07, rail_y + 0.07]]:
			var h_name: String = str(h_tag_pair[0])
			var hy0: float = float(h_tag_pair[1])
			var hy1: float = float(h_tag_pair[2])
			var gaps: Array[Vector2] = _collect_placed_s_gaps(bld, side_k, hy0, hy1, 0.004, 0.095, 0.04, "FacadeTimberStud")
			gaps.append_array(_collect_ext_block_s_gaps(bld, side_k, hy0, hy1, 0.004, 0.095, 0.08))
			for op_v: Variant in ops:
				var od: Dictionary = op_v as Dictionary
				if float(od["y0"]) <= hy1 + 0.16 and float(od["y1"]) >= hy0 - 0.16:
					gaps.append(Vector2(float(od["s0"]) - 0.42, float(od["s1"]) + 0.42))
			var segs: Array[Vector2] = Stairs._subtract_spans(s_min, s_max, gaps)
			for sg_i: int in range(segs.size()):
				var sg: Vector2 = segs[sg_i]
				if sg.y - sg.x >= 0.40:
					_add_facade_box(bld, mats, side_k, 1, "FacadeTimber%s_%s_%d" % [h_name, side_k, sg_i], (sg.x + sg.y) * 0.5, hy0, hy1, 0.004, 0.095, sg.y - sg.x, timber_tex, 2.2, timber_tint, false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter)

		# Recessed diagonal knee braces (out = 0.005..0.038, clear of studs & rails)
		var wf: float = float(m["wall_face"])
		var os: float = float(m["out_sign"])
		var along_x: bool = bool(m["along_x"])
		var parent_2f: Node3D = Stairs.get_wall_parent(bld, side_k, 1)
		for b_sgn: float in [-1.0, 1.0]:
			var bs_mid: float = (s_min + 0.55) if b_sgn < 0.0 else (s_max - 0.55)
			if _is_facade_clear(bld, side_k, bs_mid - 0.42, bs_mid + 0.42, rail_y + 0.12, y_hi - 0.18, 0.045, 0.22, 0.06, false, 0.004, true):
				var perp_b: float = os * (wf + 0.0215)
				var b_pos: Vector3 = Vector3(bs_mid, (rail_y + 0.12 + y_hi - 0.18) * 0.5, perp_b) if along_x else Vector3(perp_b, (rail_y + 0.12 + y_hi - 0.18) * 0.5, bs_mid)
				var b_sz: Vector3 = Vector3(0.12, 0.92, 0.033) if along_x else Vector3(0.033, 0.92, 0.12)
				var b_mi: MeshInstance3D = Stairs._add_vis_box(parent_2f, mats, "FacadeTimberBrace_%s_%d" % [side_k, int(b_sgn)], b_pos, b_sz, timber_tex, 1.4, timber_tint)
				if along_x:
					b_mi.rotation_degrees.z = b_sgn * 34.0
				else:
					b_mi.rotation_degrees.x = -b_sgn * 34.0
				_record_facade_placed(bld, side_k, bs_mid - 0.36, bs_mid + 0.36, rail_y + 0.12, y_hi - 0.18, 0.005, 0.038, "FacadeTimberBrace")
				counter[0] += 1


static func _build_facade_display_bay_windows(
	bld: Dictionary,
	mats: Materials,
	style: String,
	counter: Array[int]
) -> void:
	var plinth_y: float = float(bld.get("plinth_y", FLOOR_PLINTH_Y))
	var openings: Array = (bld.get("openings_by_wall", {}) as Dictionary).get("south", []) as Array
	var is_bakery: bool = (style == "bakery")
	var base_tex: String = "hearth_brick_stone" if is_bakery else "curb_stone"
	var aw_tex: String = "awning_blue_cream" if is_bakery else "awning_teal_gold"

	var bay_idx: int = 0
	for op_v: Variant in openings:
		var od: Dictionary = op_v as Dictionary
		if not _will_have_display_bay(bld, style, "south", od):
			continue
		var s0: float = float(od["s0"])
		var s1: float = float(od["s1"])
		var y0: float = float(od["y0"])
		var y1: float = float(od["y1"])
		var smid: float = (s0 + s1) * 0.5
		var bay_w: float = minf(1.66, (s1 - s0) - 0.08)

		var bay_out: float = 0.42 if is_bakery else 0.52
		var mul_tex: String = "wood_oak_furniture" if is_bakery else "timber_beam_dark"
		var mul_tint: Color = Color(0.88, 0.76, 0.62) if is_bakery else Color(0.92, 0.84, 0.74)

		# Split apron strictly around 1F CutCap [0.52..0.64], shelf strictly below built-in window Sill [y0..y0+0.10] & south_Seg_Upper
		_add_facade_box(bld, mats, "south", 0, "FacadeBayApronLo_%d" % bay_idx, smid, -plinth_y, WAINSCOT_H - 0.03, 0.004, bay_out, bay_w, base_tex, 1.8, Color.WHITE, true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
		_add_facade_box(bld, mats, "south", 0, "FacadeBayApronHi_%d" % bay_idx, smid, WAINSCOT_H + CUTCAP_H + 0.03, y0 - 0.135, 0.004, bay_out, bay_w, base_tex, 1.8, Color.WHITE, true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
		_add_facade_box(bld, mats, "south", 0, "FacadeBayShelf_%d" % bay_idx, smid, y0 - 0.130, y0 - 0.025, 0.004, bay_out + 0.04, bay_w + 0.12, "wood_oak_furniture", 1.5, Color(0.95, 0.86, 0.74), true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
		for bsgn: float in [-1.0, 1.0]:
			_add_facade_box(bld, mats, "south", 0, "FacadeBayCorbel_%d_%d" % [bay_idx, int(bsgn)], smid + bsgn * (bay_w * 0.40), y0 - 0.34, y0 - 0.135, bay_out + 0.004, bay_out + 0.055, 0.14, "curb_stone", 1.0, Color(0.96, 0.94, 0.90), false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
		_add_facade_box(bld, mats, "south", 0, "FacadeBayDisplayDeck_%d" % bay_idx, smid, y0, y0 + 0.055, 0.085, bay_out, bay_w - 0.02, "wood_oak_furniture", 1.5, Color(0.98, 0.90, 0.78), false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
		for bsgn: float in [-1.0, 1.0]:
			_add_facade_box(bld, mats, "south", 0, "FacadeBayPost_%d_%d" % [bay_idx, int(bsgn)], smid + bsgn * (bay_w * 0.5 - 0.05), y0 + 0.058, y1 + 0.035, 0.085, bay_out, 0.10, "timber_beam_dark", 1.2, Color.WHITE, true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
		_add_facade_box(bld, mats, "south", 0, "FacadeBayRoof_%d" % bay_idx, smid, y1 + 0.04, y1 + 0.24, 0.004, bay_out + 0.08, bay_w + 0.18, aw_tex, 1.4, Color.WHITE, false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
		_add_facade_glass(bld, mats, "south", 0, "FacadeBayGlass_%d" % bay_idx, smid, y0 + 0.058, y1 + 0.035, bay_out - 0.02, bay_w - 0.20, Color(0.86, 0.95, 1.0, 0.14))
		var mul_y0: float = y0 + 0.058
		var mul_y1: float = y1 + 0.035
		var trans_y: float = lerpf(mul_y0, mul_y1, 0.56)
		_add_facade_box(bld, mats, "south", 0, "FacadeBayMullionH_%d" % bay_idx, smid, trans_y - 0.03, trans_y + 0.03, bay_out - 0.015, bay_out + 0.020, bay_w - 0.22, mul_tex, 1.0, mul_tint, false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter, false)
		_add_facade_box(bld, mats, "south", 0, "FacadeBayMullionVLo_%d" % bay_idx, smid, mul_y0, trans_y - 0.032, bay_out - 0.015, bay_out + 0.020, 0.06, mul_tex, 1.0, mul_tint, false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter, false)
		_add_facade_box(bld, mats, "south", 0, "FacadeBayMullionVHi_%d" % bay_idx, smid, trans_y + 0.032, mul_y1, bay_out - 0.015, bay_out + 0.020, 0.06, mul_tex, 1.0, mul_tint, false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter, false)
		var glass_sb: StaticBody3D = bld.get("solid_body", null) as StaticBody3D
		if glass_sb != null:
			var gm: Dictionary = _facade_side_metrics(bld, "south")
			Stairs._add_col_shape(glass_sb, "FacadeBayGlass_%d_Col" % bay_idx, Vector3(smid, (y0 + 0.058 + y1 + 0.035) * 0.5, float(gm["wall_face"]) + bay_out - 0.03), Vector3(bay_w - 0.12, (y1 + 0.035) - (y0 + 0.058), 0.06))

		var s_scale: float = minf(1.0, maxf(0.55, (bay_w - 0.30) / 1.15))
		if is_bakery:
			var loaf_offsets: Array[float] = [-0.42, 0.0, 0.42]
			for li: int in range(loaf_offsets.size()):
				_add_facade_box(bld, mats, "south", 0, "FacadeBayLoaf_%d_%d" % [bay_idx, li], smid + loaf_offsets[li] * s_scale, y0 + 0.058, y0 + 0.22, 0.14, 0.34, 0.28 * s_scale, "plaster_warm_ochre", 0.7, Color(1.12, 0.84, 0.38), false, 0.08, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter, false)
		else:
			var flask_cols: Array = [
				[-0.44, Color(0.24, 1.15, 0.62), "plaster_sage_trim", 0.30],
				[ 0.00, Color(1.20, 0.92, 0.24), "plaster_warm_ochre", 0.38],
				[ 0.44, Color(0.22, 0.90, 1.24), "roof_slate_blue", 0.27],
			]
			var f_out_ctr: float = bay_out - 0.20
			for fi_k: int in range(flask_cols.size()):
				var fc: Array = flask_cols[fi_k] as Array
				var fx: float = smid + float(fc[0]) * s_scale
				var fh: float = float(fc[3])
				_add_facade_cyl(bld, mats, "south", 0, "FacadeBayFlask_%d_%d" % [bay_idx, fi_k], fx, y0 + 0.058, y0 + 0.058 + fh, f_out_ctr, 0.105, 12, str(fc[2]), fc[1] as Color, false, 1.25, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter, false)
				_add_facade_cyl(bld, mats, "south", 0, "FacadeBayFlaskNeck_%d_%d" % [bay_idx, fi_k], fx, y0 + 0.060 + fh, y0 + 0.145 + fh, f_out_ctr, 0.042, 8, "plaster_warm_ochre", Color(0.90, 0.96, 1.00), false, 0.40, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter, false)
				_add_facade_cyl(bld, mats, "south", 0, "FacadeBayFlaskCork_%d_%d" % [bay_idx, fi_k], fx, y0 + 0.147 + fh, y0 + 0.192 + fh, f_out_ctr, 0.048, 8, "wood_oak_furniture", Color(0.92, 0.78, 0.56), false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter, false)
		bay_idx += 1


static func _build_facade_chimney_stack(
	bld: Dictionary,
	mats: Materials,
	side_k: String,
	s_center: float,
	chim_w: float,
	chim_depth: float,
	tex_key: String,
	is_forge: bool,
	counter: Array[int]
) -> void:
	var plinth_y: float = float(bld.get("plinth_y", FLOOR_PLINTH_Y))
	var floor_2f_y: float = float(bld.get("floor_2f_y", 4.4))
	var has_2f: bool = bool(bld.get("has_2f", true))
	var wall_top_y: float = float(bld.get("wall_top_y", 8.8))
	var has_rooftop: bool = bool(bld.get("has_rooftop_garden", false))

	var eff_depth: float = maxf(chim_depth, 0.92 if has_rooftop else 1.08)
	var y1_top: float = (float(bld.get("ext_belt_y0", floor_2f_y - 0.12)) - 0.03) if has_2f else (wall_top_y - 0.28)
	# 1F Chimney split cleanly across CutCap [0.52..0.64] and band [2.14..2.34]
	_add_facade_box(bld, mats, side_k, 0, "FacadeChimneyHearthBase_1F", s_center, -plinth_y, WAINSCOT_H - 0.03, 0.004, eff_depth + 0.04, chim_w + 0.26, tex_key, 2.2, Color.WHITE, true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
	_add_facade_box(bld, mats, side_k, 0, "FacadeChimneyBase_1F", s_center, WAINSCOT_H + CUTCAP_H + 0.03, 2.13, 0.004, eff_depth, chim_w + 0.22, tex_key, 2.2, Color.WHITE, true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
	_add_facade_box(bld, mats, side_k, 0, "FacadeChimneyIronBand_1F", s_center, 2.14, 2.34, 0.004, eff_depth + 0.05, chim_w + 0.28, "curb_stone", 1.2, Color(0.24, 0.26, 0.30) if is_forge else Color(0.92, 0.88, 0.84), false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter)
	_add_facade_box(bld, mats, side_k, 0, "FacadeChimneySlope_1F", s_center, 2.35, y1_top, 0.004, eff_depth - 0.08, chim_w + 0.04, tex_key, 2.2, Color.WHITE, true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)

	if is_forge:
		_add_facade_box(bld, mats, side_k, 0, "FacadeChimneyEmber_Flame", s_center, 0.72, 1.38, eff_depth + 0.005, eff_depth + 0.08, chim_w * 0.54, "plaster_warm_ochre", 0.8, Color(1.22, 0.52, 0.18), false, 1.65, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter, false)
		for gi: int in range(3):
			var gx: float = s_center + lerpf(-chim_w * 0.20, chim_w * 0.20, float(gi) / 2.0)
			_add_facade_box(bld, mats, side_k, 0, "FacadeChimneyGrate_%d" % gi, gx, 0.70, 1.40, eff_depth + 0.085, eff_depth + 0.13, 0.07, "curb_stone", 0.6, Color(0.24, 0.26, 0.30), false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter, false)
	else:
		_add_facade_box(bld, mats, side_k, 0, "FacadeOvenGlow_Flame", s_center, 0.70, 1.12, eff_depth + 0.005, eff_depth + 0.08, chim_w * 0.44, "plaster_warm_ochre", 0.8, Color(1.18, 0.68, 0.26), false, 1.15, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter, false)
		_add_facade_box(bld, mats, side_k, 0, "FacadeOvenLintel", s_center, 1.13, 1.35, eff_depth + 0.005, eff_depth + 0.11, chim_w * 0.70, "curb_stone", 1.2, Color(0.95, 0.90, 0.84), false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter, false)

	if has_2f:
		var flue_d: float = eff_depth - 0.04
		var eave_cut_y: float = wall_top_y - 0.26
		var mid_band_y: float = lerpf(floor_2f_y + WAINSCOT_H + CUTCAP_H + 0.50, eave_cut_y - 0.45, 0.5)
		var plinth2_y0: float = float(bld.get("ext_belt_y1", floor_2f_y + 0.06)) + 0.03
		_add_facade_box(bld, mats, side_k, 1, "FacadeChimneyPlinth_2F", s_center, plinth2_y0, floor_2f_y + WAINSCOT_H - 0.03, 0.004, flue_d, chim_w - 0.12, tex_key, 2.2, Color.WHITE, true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
		_add_facade_box(bld, mats, side_k, 1, "FacadeChimneyFlueLo_2F", s_center, floor_2f_y + WAINSCOT_H + 0.01, mid_band_y - 0.005, 0.004, flue_d - 0.04, chim_w - 0.16, tex_key, 2.2, Color.WHITE, true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
		_add_facade_box(bld, mats, side_k, 1, "FacadeChimneyBand2F_0", s_center, mid_band_y, mid_band_y + 0.14, 0.004, flue_d + 0.02, chim_w - 0.08, "curb_stone", 1.0, Color(0.24, 0.26, 0.30), true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter)
		_add_facade_box(bld, mats, side_k, 1, "FacadeChimneyFlueHi_2F", s_center, mid_band_y + 0.145, eave_cut_y, 0.004, flue_d - 0.04, chim_w - 0.16, tex_key, 2.2, Color.WHITE, true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)

		# Upper chimney stack strictly outside RoofEaveFascia (0.61) or RooftopGarden (0.22)!
		var out_top_near: float = 0.24 if has_rooftop else 0.63
		var out_top_far: float = maxf(out_top_near + 0.44, flue_d - 0.04)
		var band1_y: float = wall_top_y + 1.15
		_add_facade_box(bld, mats, side_k, 1, "FacadeChimneyCrownLo_2F", s_center, eave_cut_y + 0.005, band1_y - 0.005, out_top_near, out_top_far, chim_w - 0.20, tex_key, 2.0, Color.WHITE, true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
		_add_facade_box(bld, mats, side_k, 1, "FacadeChimneyBand2F_1", s_center, band1_y, band1_y + 0.14, out_top_near, out_top_far + 0.04, chim_w - 0.12, "curb_stone", 1.0, Color(0.24, 0.26, 0.30), true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter)
		_add_facade_box(bld, mats, side_k, 1, "FacadeChimneyCrownHi_2F", s_center, band1_y + 0.145, wall_top_y + 1.90, out_top_near, out_top_far, chim_w - 0.20, tex_key, 2.0, Color.WHITE, true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
		_add_facade_box(bld, mats, side_k, 1, "FacadeChimneyCap_2F", s_center, wall_top_y + 1.91, wall_top_y + 2.13, out_top_near, out_top_far + 0.06, chim_w, "curb_stone", 1.6, Color(0.90, 0.88, 0.84), true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)


static func _build_facade_style_attachments(
	bld: Dictionary,
	mats: Materials,
	style: String,
	counter: Array[int]
) -> void:
	var plinth_y: float = float(bld.get("plinth_y", FLOOR_PLINTH_Y))
	var floor_2f_y: float = float(bld.get("floor_2f_y", 4.4))
	var has_2f: bool = bool(bld.get("has_2f", true))
	var wall_top_y: float = float(bld.get("wall_top_y", 8.8))
	var has_rooftop: bool = bool(bld.get("has_rooftop_garden", false))
	var door_x: float = float(bld.get("door_x", 0.0))
	var door_w: float = float(bld.get("door_width", 2.8))
	var door_h: float = float(bld.get("door_height", 3.0))
	var porch_w: float = float(bld.get("porch_w", door_w + 1.80))
	var aw_y: float = minf(wall_top_y - 0.25, door_h + 0.86)
	var col_s_off: float = porch_w * 0.5 + 0.44

	match style:
		"guild":
			var gm_s: Dictionary = _facade_side_metrics(bld, "south")
			var g_wf: float = float(gm_s["wall_face"])
			var g_south_wg: Node3D = Stairs.get_wall_parent(bld, "south", 0)
			for sgn: float in [-1.0, 1.0]:
				var col_s: float = door_x + sgn * col_s_off
				_add_facade_box(bld, mats, "south", 0, "FacadeGuildPorticoPed_%d" % int(sgn), col_s, -plinth_y, 0.96, 1.16, 1.60, 0.52, "stone_foundation", 1.8, Color.WHITE, true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
				_add_facade_box(bld, mats, "south", 0, "FacadeGuildPorticoShaft_%d" % int(sgn), col_s, 0.98, aw_y + 0.02, 1.19, 1.57, 0.40, "curb_stone", 1.8, Color(1.02, 0.99, 0.95), true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
				_add_facade_box(bld, mats, "south", 0, "FacadeGuildPorticoBracket_%d" % int(sgn), col_s, 1.44, 1.62, 1.575, 1.88, 0.20, "curb_stone", 1.0, Color(1.02, 0.99, 0.95), true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
				var gl_node: Node3D = Prop3DLib.add_3d_lantern(g_south_wg, mats, "FacadeGuildPorticoLantern_%d" % int(sgn), Vector3(col_s, 1.00, g_wf + 1.76), 0.34, 0.44, 1.30, false)
				mats.mark_no_batch(gl_node)
				counter[0] += 1
			_add_facade_box(bld, mats, "south", 0, "FacadeGuildPorticoBeam", door_x, aw_y + 0.03, aw_y + 0.27, 1.15, 1.61, porch_w + 1.40, "curb_stone", 2.0, Color(1.02, 0.99, 0.95), false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)

			for cab_s: float in [-8.90, 8.90, -6.20, 6.20]:
				if absf(cab_s - door_x) > 4.6 and _is_facade_clear(bld, "south", cab_s - 0.92, cab_s + 0.92, -plinth_y, 2.75, 0.56, 0.10, 0.08, false, 0.004, true):
					_add_facade_box(bld, mats, "south", 0, "FacadeGuildBountyPlinth", cab_s, -plinth_y, WAINSCOT_H - 0.03, 0.004, 0.42, 1.72, "stone_foundation", 1.6, Color.WHITE, true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
					_add_facade_box(bld, mats, "south", 0, "FacadeGuildBountyFrame", cab_s, WAINSCOT_H + CUTCAP_H + 0.03, 2.38, 0.004, 0.34, 1.64, "timber_beam_dark", 1.6, Color.WHITE, true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
					_add_facade_box(bld, mats, "south", 0, "FacadeGuildBountyBoard", cab_s, 0.80, 2.24, 0.344, 0.40, 1.38, "bounty_board_parchment", 1.2, Color(1.06, 0.98, 0.86), false, 0.35, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter, false)
					_add_facade_box(bld, mats, "south", 0, "FacadeGuildBountyAwning", cab_s, 2.39, 2.66, 0.004, 0.56, 1.84, "roof_slate_blue", 1.4, Color.WHITE, false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
					break

		"mayor":
			for sgn: float in [-1.0, 1.0]:
				var col_s: float = door_x + sgn * col_s_off
				_add_facade_box(bld, mats, "south", 0, "FacadeMayorPorticoBase_%d" % int(sgn), col_s, -plinth_y, 0.48, 1.16, 1.60, 0.50, "curb_stone", 1.5, Color(1.04, 1.01, 0.96), true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
				_add_facade_box(bld, mats, "south", 0, "FacadeMayorPorticoCol_%d" % int(sgn), col_s, 0.50, aw_y - 0.44, 1.19, 1.57, 0.38, "curb_stone", 1.8, Color(1.04, 1.01, 0.96), true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
				_add_facade_box(bld, mats, "south", 0, "FacadeMayorPorticoCap_%d" % int(sgn), col_s, aw_y - 0.435, aw_y - 0.245, 1.15, 1.61, 0.52, "curb_stone", 1.4, Color(1.04, 1.01, 0.96), true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter)

		"tavern":
			for sgn: float in [-1.0, 1.0]:
				var tcol_s: float = door_x + sgn * col_s_off
				_add_facade_box(bld, mats, "south", 0, "FacadeTavernPorchPlinth_%d" % int(sgn), tcol_s, -plinth_y, 0.46, 1.16, 1.58, 0.44, "stone_foundation", 1.5, Color.WHITE, true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
				_add_facade_box(bld, mats, "south", 0, "FacadeTavernPorchPost_%d" % int(sgn), tcol_s, 0.48, aw_y + 0.02, 1.20, 1.54, 0.28, "timber_beam_dark", 1.8, Color.WHITE, true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
			_add_facade_box(bld, mats, "south", 0, "FacadeTavernPorchBeam", door_x, aw_y + 0.03, aw_y + 0.27, 1.16, 1.58, porch_w + 1.36, "timber_beam_dark", 2.2, Color.WHITE, false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)

			for rack_s: float in [9.40, -9.40, 6.40, -6.40, 5.20, -5.20]:
				if absf(rack_s - door_x) > 4.6 and _is_facade_clear(bld, "south", rack_s - 0.98, rack_s + 0.98, -plinth_y, 2.20, 0.90, 0.08, 0.08, false, 0.004, true):
					_add_facade_box(bld, mats, "south", 0, "FacadeTavernRackPlinth", rack_s, -plinth_y, 0.16, 0.004, 0.78, 1.80, "stone_foundation", 1.6, Color.WHITE, true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
					for rsgn: float in [-1.0, 1.0]:
						_add_facade_box(bld, mats, "south", 0, "FacadeTavernRackPost_%d" % int(rsgn), rack_s + rsgn * 0.80, 0.165, 1.875, 0.56, 0.74, 0.16, "timber_beam_dark", 1.4, Color.WHITE, true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
					_add_facade_box(bld, mats, "south", 0, "FacadeTavernRackCanopy", rack_s, 1.88, 2.12, 0.004, 0.90, 1.94, "roof_terracotta", 1.5, Color.WHITE, false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
					for bi: int in range(2):
						var bx: float = rack_s + (-0.38 if bi == 0 else 0.38)
						# Split barrel strictly around central iron hoop band (zero overlap!)
						_add_facade_box(bld, mats, "south", 0, "FacadeTavernAlcoveBarrelLo_%d" % bi, bx, 0.18, 0.475, 0.10, 0.52, 0.60, "wood_oak_furniture", 1.2, Color(0.92, 0.82, 0.70), true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
						_add_facade_box(bld, mats, "south", 0, "FacadeTavernAlcoveHoop_%d" % bi, bx, 0.48, 0.58, 0.08, 0.54, 0.64, "curb_stone", 0.8, Color(0.28, 0.30, 0.34), false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter)
						_add_facade_box(bld, mats, "south", 0, "FacadeTavernAlcoveBarrelHi_%d" % bi, bx, 0.585, 0.96, 0.10, 0.52, 0.60, "wood_oak_furniture", 1.2, Color(0.92, 0.82, 0.70), true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
					break

		"smithy":
			for forge_s: float in [-8.20, 8.20, -5.80, 5.80, 0.0]:
				if _is_facade_clear(bld, "north", forge_s - 0.95, forge_s + 0.95, -plinth_y, wall_top_y, 1.15, 0.06, 0.06, false, 0.004, true):
					_build_facade_chimney_stack(bld, mats, "north", forge_s, 1.48, 1.08, "stone_foundation", true, counter)
					break
			var lint_cap: float = (floor_2f_y - 0.34) if has_2f else (wall_top_y - 0.42)
			for op_v: Variant in ((bld.get("openings_by_wall", {}) as Dictionary).get("south", []) as Array):
				var od: Dictionary = op_v as Dictionary
				if str(od.get("kind", "")) == "window" and float(od["y0"]) < floor_2f_y:
					var smid: float = (float(od["s0"]) + float(od["s1"])) * 0.5
					var ww: float = float(od["s1"]) - float(od["s0"])
					var ly0: float = float(od["y1"]) + 0.19
					var ly1: float = minf(lint_cap, ly0 + 0.14)
					if ly1 - ly0 >= 0.05 and _is_facade_clear(bld, "south", smid - (ww + 0.42) * 0.5, smid + (ww + 0.42) * 0.5, ly0, ly1, 0.21, 0.04, 0.02, true, 0.004, true):
						_add_facade_box(bld, mats, "south", 0, "FacadeSmithyRivetLintel_%d" % int(smid * 10.0), smid, ly0, ly1, 0.004, 0.21, ww + 0.42, "curb_stone", 1.0, Color(0.28, 0.30, 0.34), false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter)
			for rack_x: float in [-8.10, -5.80, 5.80, 8.10]:
				if absf(rack_x - door_x) > 4.6 and _is_facade_clear(bld, "south", rack_x - 0.90, rack_x + 0.90, -plinth_y, 2.40, 0.68, 0.06, 0.06, false, 0.004, true):
					_add_facade_box(bld, mats, "south", 0, "FacadeSmithyRackPlinth", rack_x, -plinth_y, WAINSCOT_H - 0.03, 0.004, 0.54, 1.56, "stone_foundation", 1.5, Color.WHITE, true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
					for rs: float in [-0.62, 0.62]:
						_add_facade_box(bld, mats, "south", 0, "FacadeSmithyRackPost_%d" % int(rs * 10.0), rack_x + rs, WAINSCOT_H + CUTCAP_H + 0.03, 1.915, 0.26, 0.44, 0.14, "timber_beam_dark", 1.2, Color.WHITE, true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
					_add_facade_box(bld, mats, "south", 0, "FacadeSmithyRackAwning", rack_x, 1.92, 2.18, 0.004, 0.66, 1.72, "roof_slate_blue", 1.4, Color.WHITE, false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
					for wi: int in range(3):
						var wx: float = rack_x - 0.40 + float(wi) * 0.40
						_add_facade_box(bld, mats, "south", 0, "FacadeSmithyExtBlade_%d" % wi, wx, WAINSCOT_H + CUTCAP_H + 0.04, 1.62, 0.16, 0.26, 0.09, "curb_stone", 0.6, Color(0.86, 0.90, 0.96), true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter)
					break
			for q_x: float in [8.10, -8.10, 5.80, -5.80]:
				if absf(q_x - door_x) > 4.6 and _is_facade_clear(bld, "south", q_x - 0.85, q_x + 0.85, -plinth_y, 1.20, 0.72, 0.06, 0.06, false, 0.004, true):
					# Sit strictly in front of 1F CutCap (+0.045) for upper stone lip or stop below 0.50 -> put quench trough at out=0.05..0.72 (0.01m clear in front of CutCap!)
					_add_facade_box(bld, mats, "south", 0, "FacadeSmithyQuenchStone", q_x, -plinth_y, 0.72, 0.05, 0.72, 1.54, "stone_foundation", 1.6, Color.WHITE, true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
					_add_facade_box(bld, mats, "south", 0, "FacadeSmithyQuenchWater", q_x, 0.725, 0.79, 0.10, 0.60, 1.32, "water_stone_moss", 1.0, Color(0.32, 0.72, 0.78), false, 0.08, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter)
					break

		"alchemy":
			_build_facade_display_bay_windows(bld, mats, "alchemy", counter)
			var pipe_groups: Array = [
				[true,  [["south", -8.15], ["south", 8.15], ["south", -7.25], ["south", 7.25]]],
				[false, [["west", -3.20], ["north", 3.00], ["east", -3.20], ["north", -3.00]]],
			]
			for pg_v: Variant in pipe_groups:
				var pga: Array = pg_v as Array
				var is_hero_front: bool = bool(pga[0])
				var pipe_candidates: Array = pga[1] as Array
				for pc_v: Variant in pipe_candidates:
					var pca: Array = pc_v as Array
					var pside: String = str(pca[0])
					var ps: float = float(pca[1])
					if _is_facade_clear(bld, pside, ps - 0.60, ps + 0.66, -plinth_y, wall_top_y, 0.98, 0.08, 0.08, false, 0.004, true):
						_add_facade_box(bld, mats, pside, 0, "FacadeAlchemyPipePlinth_%s" % pside, ps, -plinth_y, WAINSCOT_H - 0.03, 0.004, 0.62, 1.04, "curb_stone", 1.4, Color(0.94, 0.92, 0.88), true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
						_add_facade_box(bld, mats, pside, 0, "FacadeAlchemyPipeWallTie_%s" % pside, ps, WAINSCOT_H + CUTCAP_H + 0.03, 1.04, 0.004, 0.60, 0.84, "curb_stone", 1.4, Color(0.94, 0.92, 0.88), true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
						var pipe_1f_top: float = (float(bld.get("ext_belt_y0", floor_2f_y - 0.12)) - 0.03) if has_2f else (wall_top_y - 0.28)
						var stack_1f_y0: float = 1.05
						if is_hero_front:
							_add_facade_cyl(bld, mats, pside, 0, "FacadeAlchemyRetortVessel_%s" % pside, ps, 1.05, 1.88, 0.42, 0.28, 14, "wood_oak_furniture", Color(0.92, 0.54, 0.32), true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
							_add_facade_cyl(bld, mats, pside, 0, "FacadeAlchemyRetortCollar_%s" % pside, ps, 1.885, 2.06, 0.42, 0.32, 14, "plaster_warm_ochre", Color(1.06, 0.86, 0.36), true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
							_add_facade_cyl(bld, mats, pside, 0, "FacadeAlchemySightGlass_%s" % pside, ps + 0.42, 1.24, 2.02, 0.40, 0.085, 10, "plaster_sage_trim", Color(0.24, 1.15, 0.62), true, 0.95, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter)
							_add_facade_box(bld, mats, pside, 0, "FacadeAlchemyWallElbow1F_%s" % pside, ps, 2.65, 2.85, 0.004, 0.245, 0.22, "plaster_warm_ochre", 0.8, Color(1.06, 0.86, 0.36), true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
							stack_1f_y0 = 2.065
						else:
							_add_facade_cyl(bld, mats, pside, 0, "FacadeAlchemySightGlass_%s" % pside, ps + 0.26, 1.45, 2.25, 0.36, 0.075, 10, "plaster_sage_trim", Color(0.32, 1.02, 0.68), true, 0.45, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter)
						_add_facade_cyl(bld, mats, pside, 0, "FacadeAlchemyCopperStack1F_%s" % pside, ps, stack_1f_y0, pipe_1f_top, 0.42, 0.16, 12, "wood_oak_furniture", Color(0.92, 0.54, 0.32), true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
						if has_2f:
							var p2_ctr: float = 0.44 if has_rooftop else 0.80
							var p2_y0: float = float(bld.get("ext_belt_y1", floor_2f_y + 0.06)) + 0.03
							_add_facade_box(bld, mats, pside, 1, "FacadeAlchemyPipeCollar2F_%s" % pside, ps, p2_y0, floor_2f_y + WAINSCOT_H - 0.03, 0.004, p2_ctr + 0.22, 0.60, "curb_stone", 1.2, Color(0.94, 0.92, 0.88), true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
							var prev_y: float = floor_2f_y + WAINSCOT_H
							for ci: int in range(3):
								var cy: float = floor_2f_y + 1.15 + float(ci) * 0.68
								_add_facade_cyl(bld, mats, pside, 1, "FacadeAlchemyCopperSeg2F_%s_%d" % [pside, ci], ps, prev_y, cy - 0.005, p2_ctr, 0.15, 12, "wood_oak_furniture", Color(0.92, 0.54, 0.32), true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
								_add_facade_cyl(bld, mats, pside, 1, "FacadeAlchemyBrassCoil_%s_%d" % [pside, ci], ps, cy, cy + 0.14, p2_ctr, 0.21, 14, "plaster_warm_ochre", Color(1.06, 0.86, 0.36), true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter)
								prev_y = cy + 0.145
							_add_facade_cyl(bld, mats, pside, 1, "FacadeAlchemyCopperSeg2F_Top_%s" % pside, ps, prev_y, wall_top_y + 1.35, p2_ctr, 0.15, 12, "wood_oak_furniture", Color(0.92, 0.54, 0.32), true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
							_add_facade_cyl(bld, mats, pside, 1, "FacadeAlchemyCopperCap_Top_%s" % pside, ps, wall_top_y + 1.355, wall_top_y + 1.49, p2_ctr, 0.21, 14, "plaster_warm_ochre", Color(1.06, 0.86, 0.36), true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
						break

		"bakery":
			for oven_s: float in [-7.40, 7.40, -5.20, 5.20, 0.0]:
				if _is_facade_clear(bld, "north", oven_s - 0.85, oven_s + 0.85, -plinth_y, wall_top_y, 1.10, 0.06, 0.06, false, 0.004, true):
					_build_facade_chimney_stack(bld, mats, "north", oven_s, 1.32, 0.94, "hearth_brick_stone", false, counter)
					break
			_build_facade_display_bay_windows(bld, mats, "bakery", counter)
			for t_spec: Array in [["east", -1.40], ["north", 3.10]]:
				var tside: String = str(t_spec[0])
				var ts: float = float(t_spec[1])
				if _is_facade_clear(bld, tside, ts - 0.55, ts + 0.55, -plinth_y, 3.60, 0.34, 0.08, 0.08, false, 0.004, true):
					_add_facade_box(bld, mats, tside, 0, "FacadeBakeryTrellisBox_%s" % tside, ts, -plinth_y, WAINSCOT_H - 0.03, 0.004, 0.32, 0.98, "wood_oak_furniture", 1.2, Color.WHITE, true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
					_add_facade_box(bld, mats, tside, 0, "FacadeBakeryTrellisFrame_%s" % tside, ts, WAINSCOT_H + CUTCAP_H + 0.03, 3.25, 0.045, 0.13, 0.86, "timber_beam_dark", 1.4, Color.WHITE, false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter)
					_add_facade_box(bld, mats, tside, 0, "FacadeBakeryTrellisLeaf_%s" % tside, ts, 0.85, 3.05, 0.135, 0.21, 0.72, "grass_terrace_wheat", 1.0, Color(0.48, 0.84, 0.36), true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter)
					_add_facade_box(bld, mats, tside, 0, "FacadeBakeryTrellisFlower_%s" % tside, ts, 1.65, 2.45, 0.215, 0.285, 0.52, "awning_red_cream", 0.7, Color(1.12, 0.76, 0.58), true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter)


static func _build_facade_upper_ornaments(
	bld: Dictionary,
	mats: Materials,
	style: String,
	counter: Array[int]
) -> void:
	var floor_2f_y: float = float(bld.get("floor_2f_y", 4.4))
	var has_2f: bool = bool(bld.get("has_2f", true))
	var wall_top_y: float = float(bld.get("wall_top_y", 8.8))
	var door_x: float = float(bld.get("door_x", 0.0))
	var door_h: float = float(bld.get("door_height", 3.0))

	match style:
		"chapel":
			var med_fi: int = 1 if has_2f else 0
			var med_y: float = clampf(door_h + 1.55, floor_2f_y + 1.02, wall_top_y - 0.90) if has_2f else minf(wall_top_y - 0.50, door_h + 1.25)
			if not _is_facade_clear(bld, "south", door_x - 0.42, door_x + 0.42, med_y - 0.36, med_y + 0.36, 0.28, 0.08, 0.06, false, 0.004, true):
				med_y = floor_2f_y + 1.02 if has_2f else wall_top_y - 0.55
			if _is_facade_clear(bld, "south", door_x - 0.42, door_x + 0.42, med_y - 0.36, med_y + 0.36, 0.28, 0.04, 0.04, false, 0.004, true):
				_add_facade_box(bld, mats, "south", med_fi, "FacadeChapelMedallionRing", door_x, med_y - 0.34, med_y + 0.34, 0.004, 0.15, 0.72, "curb_stone", 1.2, Color(1.02, 0.98, 0.92), false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
				_add_facade_box(bld, mats, "south", med_fi, "FacadeChapelMedallionBell", door_x, med_y - 0.20, med_y + 0.20, 0.155, 0.27, 0.36, "wood_oak_furniture", 0.8, Color(0.82, 0.68, 0.42), false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)

		"guild":
			if has_2f:
				var guild_slot_specs: Array = [
					["south", [-2.35, -4.85, -6.30, -1.65], "crimson_gold"],
					["south", [ 2.35,  4.85,  6.30,  1.65], "chapel_blue"],
					["north", [-2.35, -4.85, -6.30, -1.65], "chapel_blue"],
					["north", [ 2.35,  4.85,  6.30,  1.65], "crimson_gold"],
				]
				for gs_v: Variant in guild_slot_specs:
					var gsa: Array = gs_v as Array
					var gside: String = str(gsa[0])
					var cands: Array = gsa[1] as Array
					var col_style: String = str(gsa[2])
					var bm: Dictionary = _facade_side_metrics(bld, gside)
					for cand_v: Variant in cands:
						var gs: float = float(cand_v)
						if _is_facade_clear(bld, gside, gs - 0.58, gs + 0.58, floor_2f_y + 0.72, floor_2f_y + 2.80, 0.22, 0.08, 0.06, false, 0.06, true):
							var perp_b: float = float(bm["out_sign"]) * (float(bm["wall_face"]) + 0.14)
							var pos_b: Vector3 = Vector3(gs, floor_2f_y + 0.76, perp_b) if bool(bm["along_x"]) else Vector3(perp_b, floor_2f_y + 0.76, gs)
							Stairs._build_pennant_banner_node(Stairs.get_wall_parent(bld, gside, 1), mats, "FacadeGuildBanner_%s_%d" % [gside, int(gs * 10.0)], pos_b, 0.88, 1.95, float(bm["yaw_deg"]), col_style)
							_record_facade_placed(bld, gside, gs - 0.58, gs + 0.58, floor_2f_y + 0.72, floor_2f_y + 2.75, 0.06, 0.22, "GuildBanner")
							counter[0] += 1
							break

		"mayor":
			if has_2f:
				var bm_m: Dictionary = _facade_side_metrics(bld, "south")
				for cands_v: Variant in [[-2.15, -4.60, -6.10], [2.15, 4.60, 6.10]]:
					var cands_m: Array = cands_v as Array
					for cand_v: Variant in cands_m:
						var bs: float = float(cand_v)
						if _is_facade_clear(bld, "south", bs - 0.56, bs + 0.56, floor_2f_y + 0.84, floor_2f_y + 2.72, 0.22, 0.08, 0.06, false, 0.06, true):
							Stairs._build_pennant_banner_node(Stairs.get_wall_parent(bld, "south", 1), mats, "FacadeMayorBanner_%d" % int(bs * 10.0), Vector3(bs, floor_2f_y + 0.86, float(bm_m["wall_face"]) + 0.14), 0.82, 1.80, 0.0, "chapel_blue")
							_record_facade_placed(bld, "south", bs - 0.56, bs + 0.56, floor_2f_y + 0.84, floor_2f_y + 2.70, 0.06, 0.22, "MayorBanner")
							counter[0] += 1
							break

		"alchemy":
			if has_2f:
				for h_spec: Array in [["south", -2.90], ["south", 2.90], ["west", 0.00], ["north", -2.90]]:
					var hside: String = str(h_spec[0])
					var hs: float = float(h_spec[1])
					if _is_facade_clear(bld, hside, hs - 0.45, hs + 0.45, floor_2f_y + 0.90, floor_2f_y + 1.72, 0.34, 0.08, 0.06, false, 0.004, true):
						var hm: Dictionary = _facade_side_metrics(bld, hside)
						var h_along_x: bool = bool(hm["along_x"])
						_add_facade_box(bld, mats, hside, 1, "FacadeAlchemyHerbBracket_%s_%d" % [hside, int(hs * 10.0)], hs, floor_2f_y + 0.92, floor_2f_y + 1.08, 0.004, 0.24, 0.62, "curb_stone", 1.0, Color(0.95, 0.92, 0.88), true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
						_add_facade_box(bld, mats, hside, 1, "FacadeAlchemyHerbBox_%s_%d" % [hside, int(hs * 10.0)], hs, floor_2f_y + 1.09, floor_2f_y + 1.34, 0.004, 0.30, 0.76, "wood_oak_furniture", 1.2, Color(0.88, 0.76, 0.62), true, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, counter)
						for hi_idx: int in [-1, 0, 1]:
							var sp_mi: MeshInstance3D = _add_facade_box(bld, mats, hside, 1, "FacadeAlchemyHerbSprig_%s_%d_%d" % [hside, int(hs * 10.0), hi_idx], hs + float(hi_idx) * 0.20, floor_2f_y + 1.35, floor_2f_y + 1.64, 0.08, 0.22, 0.13, "grass_terrace_wheat", 0.7, Color(0.34, 0.56, 0.30), false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, counter, false)
							if sp_mi != null and hi_idx != 0:
								if h_along_x:
									sp_mi.rotation_degrees.z = float(hi_idx) * 18.0
								else:
									sp_mi.rotation_degrees.x = float(hi_idx) * 18.0
						_record_facade_placed(bld, hside, hs - 0.38, hs + 0.38, floor_2f_y + 1.34, floor_2f_y + 1.66, 0.04, 0.28, "AlchemyHerbSprigs")


static func apply_building_facade_craft(bld: Dictionary, mats: Materials, facade_style: String) -> int:
	if bld.is_empty() or mats == null:
		return 0
	var style: String = facade_style.to_lower().strip_edges()
	if style.is_empty():
		style = str(bld.get("facade_style", "tavern")).to_lower().strip_edges()
	if style.is_empty():
		style = "tavern"

	bld["_facade_placed"] = {}
	bld["_facade_ext_mesh_bounds"] = _collect_ext_meshes_bounds(bld)
	var counter: Array[int] = [0]

	# Pass 1: Corner Quoins + Window Relief (skipping 1F south bays reserved for alchemy/bakery bay display windows)
	_build_facade_quoins_and_windows(bld, mats, style, counter)

	# Pass 2: Style-specific Hero Ground & Wall Masses (chimneys, porticos, display bays, racks, pipe stacks)
	_build_facade_style_attachments(bld, mats, style, counter)

	# Pass 3: Structural Wall Buttresses & Pilasters (auto-avoiding chimneys/bays/cabinets via _facade_placed)
	if style in ["chapel", "guild", "mayor", "smithy", "alchemy", "bakery"]:
		_build_facade_buttresses_or_pilasters(bld, mats, style, counter)

	# Pass 4: Continuous Horizontal Belts, Upper Ornaments, 2F Half-Timber Frames & Eave Cornice/Corbels/Dentils
	_build_facade_belts_and_eaves(bld, mats, style, counter)
	_build_facade_upper_ornaments(bld, mats, style, counter)
	if style in ["tavern", "alchemy", "bakery"]:
		var tim_tex: String = "wood_oak_furniture" if style == "bakery" else "timber_beam_dark"
		var tim_tint: Color = Color(0.82, 0.64, 0.46) if style == "bakery" else (Color(0.92, 0.84, 0.74) if style == "alchemy" else Color.WHITE)
		_build_facade_half_timber_2f(bld, mats, tim_tex, tim_tint, counter)

	bld.erase("_facade_ext_mesh_bounds")
	bld["facade_craft_count"] = counter[0]
	return counter[0]


# ---------------------------------------------------------------------------
# 5. RUNTIME IN-PLACE SEAMLESS CUTAWAY, DOORS, OCCLUDERS & LIGHTING UPDATER
# ---------------------------------------------------------------------------
static func _apply_group_alpha(
	bld: Dictionary,
	key: String,
	grp: Node3D,
	target_alpha: float,
	step_dt: float,
	snap: bool
) -> void:
	if grp == null or not is_instance_valid(grp):
		return
	var alphas: Dictionary = bld["cutaway_alphas"] as Dictionary
	var prev_alpha: float = float(alphas.get(key, 1.0))
	var next_alpha: float = target_alpha if snap else move_toward(prev_alpha, target_alpha, step_dt / CUTAWAY_FADE_SEC)
	alphas[key] = next_alpha

	var last_applied: float = float(grp.get_meta(&"_r32_last_alpha", -1.0))
	if absf(next_alpha - last_applied) < 0.0005:
		return
	grp.set_meta(&"_r32_last_alpha", next_alpha)

	var vis: bool = next_alpha > 0.01
	if grp.visible != vis:
		grp.visible = vis
	var transp: float = clampf(1.0 - next_alpha, 0.0, 1.0)
	var allow_shadow: bool = (next_alpha >= 0.995)

	var stack: Array[Node] = [grp]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is GeometryInstance3D:
			var gi: GeometryInstance3D = cur as GeometryInstance3D
			if not gi.has_meta(&"_r32_orig_shadow"):
				gi.set_meta(&"_r32_orig_shadow", int(gi.cast_shadow))
			var orig_sh: GeometryInstance3D.ShadowCastingSetting = int(gi.get_meta(&"_r32_orig_shadow")) as GeometryInstance3D.ShadowCastingSetting
			gi.transparency = transp
			gi.visible = vis
			gi.cast_shadow = orig_sh if allow_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _get_node_floor_idx(bld: Dictionary, node: Node) -> int:
	if node == null:
		return 0
	if node.has_meta(&"_r33_floor_idx"):
		return int(node.get_meta(&"_r33_floor_idx"))
	if node.has_meta(&"_r32_floor_idx"):
		return int(node.get_meta(&"_r32_floor_idx"))
	var root: Node = bld.get("root", null) as Node
	var floor_groups: Dictionary = bld.get("floor_groups", {}) as Dictionary
	var wall_groups_by_floor: Dictionary = bld.get("wall_groups_by_floor", {}) as Dictionary
	var roof_ceiling_grp: Node = bld.get("roof_ceiling_grp", null) as Node
	var rooftop_grp: Node = bld.get("rooftop_grp", null) as Node

	var top_fi: int = 0
	for fk: Variant in floor_groups.keys():
		top_fi = maxi(top_fi, int(fk))

	var resolved_fi: int = -999
	var cur: Node = node.get_parent() if node is OmniLight3D else node
	while cur != null and cur != root:
		if cur == roof_ceiling_grp or cur == rooftop_grp:
			resolved_fi = top_fi
			break
		for fk: Variant in floor_groups.keys():
			if cur == floor_groups[fk]:
				resolved_fi = int(fk)
				break
		if resolved_fi != -999:
			break
		for wfk: Variant in wall_groups_by_floor.keys():
			var wdict: Dictionary = wall_groups_by_floor[wfk] as Dictionary
			for side_n: Variant in wdict.values():
				if cur == side_n:
					resolved_fi = int(wfk)
					break
			if resolved_fi != -999:
				break
		if resolved_fi != -999:
			break
		cur = cur.get_parent()

	if resolved_fi == -999:
		var local_y: float = 0.0
		if node is Node3D:
			var n3: Node3D = node as Node3D
			local_y = n3.position.y
			if n3.is_inside_tree() and bld.has("world_to_local"):
				var wtl: Callable = bld["world_to_local"] as Callable
				local_y = (wtl.call(n3.global_position) as Vector3).y
		resolved_fi = Stairs._infer_floor_idx_for_y(bld, local_y)

	node.set_meta(&"_r32_floor_idx", resolved_fi)
	return resolved_fi


static func _get_light_floor_idx(bld: Dictionary, ol: OmniLight3D) -> int:
	return _get_node_floor_idx(bld, ol)


static func _is_pt_in_cam_corridor_2d(cam_2d: Vector2, p_2d: Vector2, pt_2d: Vector2, max_perp_dist: float) -> bool:
	var seg: Vector2 = p_2d - cam_2d
	var seg_len: float = seg.length()
	if seg_len < 0.25:
		return false
	var dir: Vector2 = seg / seg_len
	var rel: Vector2 = pt_2d - cam_2d
	var proj: float = rel.dot(dir)
	var dot_frac: float = proj / seg_len
	if dot_frac <= 0.05 or proj >= seg_len - 0.30:
		return false
	var perp_dist: float = absf(rel.x * dir.y - rel.y * dir.x)
	return perp_dist < max_perp_dist


static func _apply_occluder_fade(occ_node: Node3D, target_transp: float, step_dt: float, snap: bool) -> void:
	if occ_node == null or not is_instance_valid(occ_node):
		return
	var prev_tr: float = float(occ_node.get_meta(&"_r33_occ_tr", 0.0))
	var next_tr: float = target_transp if snap else move_toward(prev_tr, target_transp, step_dt / 0.18)
	occ_node.set_meta(&"_r33_occ_tr", next_tr)
	var last_tr: float = float(occ_node.get_meta(&"_r33_occ_last_tr", -1.0))
	if absf(next_tr - last_tr) < 0.002:
		return
	occ_node.set_meta(&"_r33_occ_last_tr", next_tr)
	var allow_shadow: bool = (next_tr <= 0.02)
	var stack: Array[Node] = [occ_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is GeometryInstance3D:
			var gi: GeometryInstance3D = cur as GeometryInstance3D
			if not gi.has_meta(&"_r32_orig_shadow"):
				gi.set_meta(&"_r32_orig_shadow", int(gi.cast_shadow))
			var orig_sh: GeometryInstance3D.ShadowCastingSetting = int(gi.get_meta(&"_r32_orig_shadow")) as GeometryInstance3D.ShadowCastingSetting
			gi.transparency = clampf(next_tr, 0.0, 0.95)
			gi.cast_shadow = orig_sh if allow_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func update_building_state(
	bld: Dictionary,
	cam_mode: String,
	player_pos: Vector3,
	party_pts: Array,
	cam_pos: Vector3,
	dt: float
) -> Dictionary:
	var step_dt: float = clampf(dt, 0.0, 0.12)
	var snap: bool = (dt >= 0.45)
	var anim_t: float = float(bld.get("anim_t", 0.0)) + step_dt
	bld["anim_t"] = anim_t

	var wtl: Callable = bld["world_to_local"] as Callable
	var l2w: Callable = bld["local_to_world"] as Callable
	var p_loc: Vector3 = wtl.call(player_pos) as Vector3
	var cam_loc: Vector3 = wtl.call(cam_pos) as Vector3

	var W: float = float(bld.get("width", 20.0))
	var D: float = float(bld.get("depth", 16.0))
	var total_h: float = float(bld.get("total_h", 8.8))
	var has_rooftop: bool = bool(bld.get("has_rooftop_garden", false))
	var floors: Array = bld.get("floors", []) as Array
	var min_floor_y: float = float((floors[0] as Dictionary).get("y_local", 0.0)) if not floors.is_empty() else 0.0

	var was_inside: bool = bool(bld.get("is_inside", false))
	var margin_in: float = 0.10 if was_inside else 0.15
	var in_horiz: bool = (absf(p_loc.x) <= W * 0.5 - margin_in) and (absf(p_loc.z) <= D * 0.5 - margin_in)
	var on_rooftop: bool = (
		has_rooftop
		and (absf(p_loc.x) <= W * 0.5 + 0.35)
		and (absf(p_loc.z) <= D * 0.5 + 0.35)
		and p_loc.y >= total_h - 0.35
		and p_loc.y <= total_h + 6.5
	)
	var is_inside: bool = (not on_rooftop) and in_horiz and (p_loc.y >= min_floor_y - 0.50) and (p_loc.y < total_h - 0.25)
	bld["is_inside"] = is_inside
	bld["on_rooftop"] = on_rooftop

	# 1. Floor index detection with smooth stair hysteresis
	var cur_idx: int = int(bld.get("current_floor_idx", 0))
	var valid_idx: bool = false
	for fv: Variant in floors:
		if int((fv as Dictionary).get("idx", 0)) == cur_idx:
			valid_idx = true
			break
	if not valid_idx and not floors.is_empty():
		cur_idx = int((floors[0] as Dictionary).get("idx", 0))

	if is_inside:
		for i: int in range(floors.size() - 1):
			var f_lo: Dictionary = floors[i] as Dictionary
			var f_hi: Dictionary = floors[i + 1] as Dictionary
			var idx_lo: int = int(f_lo.get("idx", 0))
			var idx_hi: int = int(f_hi.get("idx", 0))
			var y_hi: float = float(f_hi.get("y_local", 0.0))
			if cur_idx <= idx_lo and p_loc.y >= y_hi - 0.65:
				cur_idx = idx_hi
			elif cur_idx >= idx_hi and p_loc.y <= y_hi - 1.25:
				cur_idx = idx_lo
		bld["current_floor_idx"] = cur_idx
	elif not on_rooftop:
		cur_idx = 0
		bld["current_floor_idx"] = 0

	var floor_code: String = ""
	var floor_label_zh: String = ""
	var active_floor_y_local: float = 0.0
	if on_rooftop:
		var top_idx: int = int((floors[floors.size() - 1] as Dictionary).get("idx", 1)) if not floors.is_empty() else 1
		cur_idx = top_idx + 1
		floor_code = "RF"
		floor_label_zh = str(bld.get("rooftop_label_zh", "顶楼空中花园"))
		active_floor_y_local = total_h
	elif is_inside:
		floor_code = "1F"
		floor_label_zh = "1F 大厅"
		for fv: Variant in floors:
			var fd: Dictionary = fv as Dictionary
			if int(fd.get("idx", 0)) == cur_idx:
				floor_code = str(fd.get("code", "1F"))
				floor_label_zh = str(fd.get("label_zh", floor_code))
				active_floor_y_local = float(fd.get("y_local", 0.0))
				break
	var room_center_world: Vector3 = l2w.call(Vector3(0.0, active_floor_y_local, 0.0)) as Vector3

	# 2. Animate ALL 3D double doors (1F front + 2F balcony)
	var actors_local: Array[Vector3] = [p_loc]
	for pp_v: Variant in party_pts:
		if pp_v is Vector3:
			actors_local.append(wtl.call(pp_v as Vector3) as Vector3)

	var near_door: bool = false
	var door_open_max: float = 0.0
	for d_v: Variant in (bld.get("doors", []) as Array):
		var dd: Dictionary = d_v as Dictionary
		var d_loc: Vector3 = dd.get("local_pos", Vector3.ZERO) as Vector3
		var was_open: bool = bool(dd.get("is_open", false))
		var trig_dist: float = DOOR_RELEASE_DIST if was_open else DOOR_TRIGGER_DIST
		var open_want: bool = false
		for ap_l: Vector3 in actors_local:
			if absf(ap_l.y - d_loc.y) <= 2.40 and Vector2(ap_l.x - d_loc.x, ap_l.z - d_loc.z).length() <= trig_dist:
				open_want = true
				break
		if absf(p_loc.y - d_loc.y) <= 2.40 and Vector2(p_loc.x - d_loc.x, p_loc.z - d_loc.z).length() <= trig_dist:
			near_door = true
		dd["is_open"] = open_want

		var ratio: float = float(dd.get("open_ratio", 0.0))
		if snap:
			ratio = 1.0 if open_want else 0.0
		else:
			var rate: float = step_dt / (DOOR_OPEN_SEC if open_want else DOOR_CLOSE_SEC)
			ratio = move_toward(ratio, 1.0 if open_want else 0.0, rate)
		dd["open_ratio"] = ratio
		door_open_max = maxf(door_open_max, ratio)

		var ease: float = ratio * ratio * (3.0 - 2.0 * ratio)
		var swing_sign: float = float(dd.get("swing_sign", 1.0))
		var open_rad: float = deg_to_rad(88.0) * ease * swing_sign
		var piv_l: Node3D = dd.get("piv_l", null) as Node3D
		var piv_r: Node3D = dd.get("piv_r", null) as Node3D
		if piv_l != null and is_instance_valid(piv_l):
			piv_l.rotation.y = open_rad
		if piv_r != null and is_instance_valid(piv_r):
			piv_r.rotation.y = -open_rad

		var cbody: StaticBody3D = dd.get("closed_body", null) as StaticBody3D
		if cbody != null and is_instance_valid(cbody):
			cbody.collision_layer = LAYER_SOLID if ratio < 0.10 else 0

	# 3. Seamless Transparency Cutaway (ZERO position / scale changes!)
	var roof_ceiling_grp: Node3D = bld.get("roof_ceiling_grp", null) as Node3D
	var rooftop_grp: Node3D = bld.get("rooftop_grp", null) as Node3D
	var floor_groups: Dictionary = bld.get("floor_groups", {}) as Dictionary
	var ext_floor_groups: Dictionary = bld.get("ext_floor_groups", {}) as Dictionary
	var wall_groups: Dictionary = bld.get("wall_groups", {}) as Dictionary
	var wall_groups_by_floor: Dictionary = bld.get("wall_groups_by_floor", {}) as Dictionary
	var curb_groups: Dictionary = bld.get("curb_groups", {}) as Dictionary
	var curb_groups_by_floor: Dictionary = bld.get("curb_groups_by_floor", {}) as Dictionary

	var do_overhead_cut: bool = is_inside and (cam_mode != "free_3d")
	_apply_group_alpha(bld, "roof_ceiling", roof_ceiling_grp, 0.0 if do_overhead_cut else 1.0, step_dt, snap)
	_apply_group_alpha(bld, "rooftop", rooftop_grp, 0.0 if do_overhead_cut else 1.0, step_dt, snap)

	for f_k: Variant in floor_groups.keys():
		var fi: int = int(f_k)
		var target_fa: float = 0.0 if (do_overhead_cut and fi > cur_idx) else 1.0
		_apply_group_alpha(bld, "floor_%d" % fi, floor_groups[f_k] as Node3D, target_fa, step_dt, snap)

	for ef_k: Variant in ext_floor_groups.keys():
		var efi: int = int(ef_k)
		var target_efa: float = 0.0 if (do_overhead_cut and efi > cur_idx) else 1.0
		_apply_group_alpha(bld, "ext_floor_%d" % efi, ext_floor_groups[ef_k] as Node3D, target_efa, step_dt, snap)

	if do_overhead_cut:
		var cam_vec: Vector2 = Vector2(cam_loc.x - p_loc.x, cam_loc.z - p_loc.z)
		var cam_dir: Vector2 = cam_vec.normalized() if cam_vec.length() > 0.01 else Vector2(0.0, 1.0)
		var wall_dots: Dictionary = {
			"south": cam_dir.y,
			"north": -cam_dir.y,
			"east": cam_dir.x,
			"west": -cam_dir.x,
		}
		var wall_outside: Dictionary = {
			"south": cam_loc.z > D * 0.5 - 0.45,
			"north": cam_loc.z < -D * 0.5 + 0.45,
			"east": cam_loc.x > W * 0.5 - 0.45,
			"west": cam_loc.x < -W * 0.5 + 0.45,
		}
		var hide_by_side: Dictionary = {}
		for side_k: String in ["north", "south", "east", "west"]:
			var dv: float = float(wall_dots[side_k])
			var is_out: bool = bool(wall_outside[side_k])
			var hide_wall: bool = (dv > 0.35) or (is_out and dv > 0.015)
			hide_by_side[side_k] = hide_wall
			var keep_legacy_wg: bool = (cur_idx >= 0) and (not hide_wall)
			_apply_group_alpha(bld, "wall_" + side_k, wall_groups.get(side_k, null) as Node3D, 1.0 if keep_legacy_wg else 0.0, step_dt, snap)
			var keep_curb: bool = (cur_idx >= 0) or (not hide_wall)
			_apply_group_alpha(bld, "curb_" + side_k, curb_groups.get(side_k, null) as Node3D, 1.0 if keep_curb else 0.0, step_dt, snap)
		for cf_k: Variant in curb_groups_by_floor.keys():
			var cfi: int = int(cf_k)
			if cfi == 0:
				continue
			var cdict: Dictionary = curb_groups_by_floor[cf_k] as Dictionary
			var hide_cf: bool = (cfi > cur_idx)
			for side_k: String in ["north", "south", "east", "west"]:
				_apply_group_alpha(bld, "curb_f%d_%s" % [cfi, side_k], cdict.get(side_k, null) as Node3D, 0.0 if hide_cf else 1.0, step_dt, snap)
		for wf_k: Variant in wall_groups_by_floor.keys():
			var wfi: int = int(wf_k)
			var wdict: Dictionary = wall_groups_by_floor[wf_k] as Dictionary
			for side_k: String in ["north", "south", "east", "west"]:
				var hide_wf: bool = (wfi > cur_idx) or bool(hide_by_side.get(side_k, false))
				_apply_group_alpha(bld, "wall_f%d_%s" % [wfi, side_k], wdict.get(side_k, null) as Node3D, 0.0 if hide_wf else 1.0, step_dt, snap)
	else:
		for side_k: String in ["north", "south", "east", "west"]:
			_apply_group_alpha(bld, "wall_" + side_k, wall_groups.get(side_k, null) as Node3D, 1.0, step_dt, snap)
			_apply_group_alpha(bld, "curb_" + side_k, curb_groups.get(side_k, null) as Node3D, 1.0, step_dt, snap)
		for cf_k: Variant in curb_groups_by_floor.keys():
			var cfi: int = int(cf_k)
			if cfi == 0:
				continue
			var cdict: Dictionary = curb_groups_by_floor[cf_k] as Dictionary
			for side_k: String in ["north", "south", "east", "west"]:
				_apply_group_alpha(bld, "curb_f%d_%s" % [cfi, side_k], cdict.get(side_k, null) as Node3D, 1.0, step_dt, snap)
		for wf_k: Variant in wall_groups_by_floor.keys():
			var wfi: int = int(wf_k)
			var wdict: Dictionary = wall_groups_by_floor[wf_k] as Dictionary
			for side_k: String in ["north", "south", "east", "west"]:
				_apply_group_alpha(bld, "wall_f%d_%s" % [wfi, side_k], wdict.get(side_k, null) as Node3D, 1.0, step_dt, snap)

	# 3b. Soft Camera-to-Player LOS Occlusion Fading on Interior Stairs & Columns
	var cam_2d: Vector2 = Vector2(cam_loc.x, cam_loc.z)
	var p_2d: Vector2 = Vector2(p_loc.x, p_loc.z)
	for occ_v: Variant in (bld.get("occluder_nodes", []) as Array):
		var occ_n: Node3D = occ_v as Node3D
		if occ_n == null or not is_instance_valid(occ_n):
			continue
		var occ_fi: int = int(occ_n.get_meta(&"_r33_occ_floor")) if occ_n.has_meta(&"_r33_occ_floor") else _get_node_floor_idx(bld, occ_n)
		if do_overhead_cut and occ_fi > cur_idx:
			continue
		var target_tr: float = 0.0
		if do_overhead_cut and occ_fi == cur_idx:
			if occ_n.has_meta(&"_r33_occ_bot") and occ_n.has_meta(&"_r33_occ_top"):
				var b_pt: Vector3 = occ_n.get_meta(&"_r33_occ_bot") as Vector3
				var t_pt: Vector3 = occ_n.get_meta(&"_r33_occ_top") as Vector3
				for frac: float in [0.25, 0.50, 0.75]:
					var s_pt: Vector3 = b_pt.lerp(t_pt, frac)
					if _is_pt_in_cam_corridor_2d(cam_2d, p_2d, Vector2(s_pt.x, s_pt.z), 2.20):
						target_tr = 0.58
						break
			else:
				var c_pt: Vector3 = (occ_n.get_meta(&"_r33_occ_local_center") as Vector3) if occ_n.has_meta(&"_r33_occ_local_center") else occ_n.position
				if _is_pt_in_cam_corridor_2d(cam_2d, p_2d, Vector2(c_pt.x, c_pt.z), 2.20):
					target_tr = 0.58
		_apply_occluder_fade(occ_n, target_tr, step_dt, snap)

	var cut_alphas_now: Dictionary = bld.get("cutaway_alphas", {}) as Dictionary
	var floating_ext_stairs_hidden: bool = false
	if do_overhead_cut:
		var has_rt: bool = rooftop_grp != null and is_instance_valid(rooftop_grp)
		var has_rc: bool = roof_ceiling_grp != null and is_instance_valid(roof_ceiling_grp)
		var all_upper_hidden: bool = (not has_rt or float(cut_alphas_now.get("rooftop", 1.0)) <= 0.05) and (not has_rc or float(cut_alphas_now.get("roof_ceiling", 1.0)) <= 0.05)
		for ef_k2: Variant in ext_floor_groups.keys():
			var efi2: int = int(ef_k2)
			if efi2 > cur_idx and float(cut_alphas_now.get("ext_floor_%d" % efi2, 1.0)) > 0.05:
				all_upper_hidden = false
				break
		floating_ext_stairs_hidden = all_upper_hidden

	# 4. Ceiling Camera Blocker (ONLY active inside in free_3d mode)
	var cam_ceil_body: StaticBody3D = bld.get("cam_ceil_body", null) as StaticBody3D
	if cam_ceil_body != null and is_instance_valid(cam_ceil_body):
		cam_ceil_body.collision_layer = LAYER_CAMERA_WALL if (is_inside and cam_mode == "free_3d") else 0

	# 5. Floor-scoped & fade-budgeted Interior OmniLight3Ds
	var fc_world: Vector3 = bld.get("floor_center", Vector3.ZERO) as Vector3
	var dist_to_bld: float = player_pos.distance_to(fc_world)
	var lights_on: bool = is_inside or (dist_to_bld <= 28.0)
	var any_cut_fading: bool = false
	if do_overhead_cut:
		for a_v: Variant in cut_alphas_now.values():
			var av: float = float(a_v)
			if av > 0.01 and av < 0.99:
				any_cut_fading = true
				break

	for ol_v: Variant in (bld.get("all_lights", []) as Array):
		var ol: OmniLight3D = ol_v as OmniLight3D
		if ol == null or not is_instance_valid(ol):
			continue
		if not lights_on:
			ol.visible = false
			continue
		var ol_name: String = String(ol.name)
		if not is_inside:
			var out_keep: bool = ("_Center" in ol_name) or ("SouthEntry" in ol_name) or ("Hearth" in ol_name) or ("Forge" in ol_name) or ("Oven" in ol_name)
			ol.visible = out_keep
		elif do_overhead_cut:
			var ol_fi: int = _get_light_floor_idx(bld, ol)
			if ol_fi > cur_idx:
				ol.visible = false
			elif ol_fi < cur_idx:
				ol.visible = (not any_cut_fading) and ("Altar" in ol_name)
			else:
				var is_lat_fill: bool = ("FloorFill_" in ol_name) and not ("_Center" in ol_name)
				ol.visible = (not any_cut_fading) or (not is_lat_fill)
		else:
			ol.visible = true

	if lights_on:
		for fl_v: Variant in (bld.get("flicker_lights", []) as Array):
			var fld: Dictionary = fl_v as Dictionary
			var ol: OmniLight3D = fld.get("light", null) as OmniLight3D
			if ol != null and is_instance_valid(ol) and ol.visible:
				ol.light_energy = float(fld.get("base", 2.0)) * (0.95 + 0.05 * sin(anim_t * 5.2 + float(fld.get("phase", 0.0))))

	var porch_on: bool = dist_to_bld <= 32.0
	for pl_v: Variant in (bld.get("porch_lights", []) as Array):
		var pd: Dictionary = pl_v as Dictionary
		var ol: OmniLight3D = pd.get("light", null) as OmniLight3D
		if ol != null and is_instance_valid(ol):
			ol.visible = porch_on
			if porch_on:
				ol.light_energy = float(pd.get("base", 1.45)) * (0.95 + 0.05 * sin(anim_t * 5.0 + float(pd.get("phase", 0.0))))

	return {
		"id": str(bld.get("id", "")),
		"is_inside": is_inside,
		"on_rooftop": on_rooftop,
		"floor_idx": cur_idx,
		"floor_code": floor_code,
		"floor_label_zh": floor_label_zh,
		"near_door": near_door,
		"door_open_max": door_open_max,
		"wall_slide_offset": 0.0,
		"cam_mode": cam_mode,
		"yaw_deg": float(bld.get("yaw_deg", 0.0)),
		"room_center_world": room_center_world,
		"floating_ext_stairs_hidden": floating_ext_stairs_hidden,
	}
