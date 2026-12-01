extends RefCounted
class_name R29BuildingKit

## Round 29 Modular Arbitrarily-Rotated Seamless Enterable Building Kit.
## - Front entrance ALWAYS on local +Z (z = +depth * 0.5), oriented via face_target_xz or yaw_deg.
## - Building floor sits at world Y = center.y + FLOOR_ELEV_OFFSET (+0.12m) so interior floors
##   never Z-fight coplanarly with exterior circular ground slabs (world Y = center.y).
## - Real pierced doorways (>= 2.2m x 2.6m) & multi-mullion windows (zero flat wall Z-fighting!).
## - Persistent stone wainscot (0.0..0.50m) + dark cut-cap trim (0.50..0.56m) + permanent solid
##   wall/corner/window/furniture colliders in persistent_solid_body (LAYER_SOLID = 2).
## - Independent cutaway groups for front/back/left/right upper walls + roof slide smoothly
##   based on camera local angle so ALL rotated buildings reveal cleanly from any orbit angle!

const R27Props3D := preload("res://scripts/round27_nextgen/r27_prop_3d_library.gd")

const LAYER_WALKABLE := 1
const LAYER_SOLID := 2
const LAYER_GUARDRAIL := 32
const LAYER_CAMERA_WALL := 128

const WALL_T := 0.36
const WAINSCOT_H := 0.50
const CUTCAP_H := 0.06
const FLOOR_PLINTH_Y := 0.12
const FLOOR_SLAB_T := 0.09
const HYST_XZ := 0.35

const DOOR_TRIGGER_DIST := 2.80
const DOOR_RELEASE_DIST := 3.15
const DOOR_OPEN_SEC := 0.24
const DOOR_CLOSE_SEC := 0.32
const REVEAL_SLIDE_SEC := 0.22


static func _to_vec3(v: Variant, def_v: Vector3) -> Vector3:
	if v is Vector3:
		return v as Vector3
	if v is Array and (v as Array).size() >= 3:
		var a := v as Array
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return def_v


static func _to_vec2(v: Variant, def_v: Vector2) -> Vector2:
	if v is Vector2:
		return v as Vector2
	if v is Array and (v as Array).size() >= 2:
		var a := v as Array
		return Vector2(float(a[0]), float(a[1]))
	return def_v


static func _make_body(parent: Node3D, bname: String, layer_bits: int, mats: R29Materials) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = bname
	sb.collision_layer = layer_bits
	sb.collision_mask = 0
	parent.add_child(sb)
	mats.mark_no_batch(sb)
	return sb


static func _add_col_shape(body: StaticBody3D, cname: String, local_center: Vector3, size: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var cs := CollisionShape3D.new()
	cs.name = cname
	var bx := BoxShape3D.new()
	bx.size = Vector3(maxf(0.04, size.x), maxf(0.04, size.y), maxf(0.04, size.z))
	cs.shape = bx
	cs.position = local_center
	cs.rotation_degrees = rot_deg
	body.add_child(cs)


static func _add_cyl_col_shape(body: StaticBody3D, cname: String, local_center: Vector3, radius: float, height: float) -> void:
	var cs := CollisionShape3D.new()
	cs.name = cname
	var cy := CylinderShape3D.new()
	cy.radius = maxf(0.04, radius)
	cy.height = maxf(0.04, height)
	cs.shape = cy
	cs.position = local_center
	body.add_child(cs)


static func _add_vis_box(
	parent: Node3D,
	mats: R29Materials,
	bname: String,
	local_center: Vector3,
	size: Vector3,
	tex_key: String,
	tile_m: float = 3.5,
	tint: Color = Color.WHITE,
	rot_y_deg: float = 0.0,
	static_batch: bool = true,
	cutaway_mat: bool = false,
	emissive: float = 0.0
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = bname
	if cutaway_mat or emissive > 0.001:
		var m := mats.get_cutaway_world_mat(tex_key, Vector2.ONE, tint, false, emissive) if cutaway_mat else mats.get_world_mat(tex_key, Vector2.ONE, tint, false, false, emissive)
		mi.mesh = mats._build_uv_box_mesh(size, maxf(0.25, tile_m), maxf(0.25, tile_m), m)
	else:
		mi.mesh = mats.make_box_mesh(size, tex_key, tile_m, tint)
	mi.position = local_center
	mi.rotation_degrees.y = rot_y_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	mats._register_mesh_for_batch(mi, static_batch)
	return mi


static func _emit_quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, nrm: Vector3, u0: Vector2, u1: Vector2, u2: Vector2, u3: Vector2) -> void:
	st.set_normal(nrm)
	st.set_uv(u0)
	st.add_vertex(p0)
	st.set_uv(u1)
	st.add_vertex(p1)
	st.set_uv(u2)
	st.add_vertex(p2)
	st.set_normal(nrm)
	st.set_uv(u0)
	st.add_vertex(p0)
	st.set_uv(u2)
	st.add_vertex(p2)
	st.set_uv(u3)
	st.add_vertex(p3)


static func _emit_tri(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, nrm: Vector3, u0: Vector2, u1: Vector2, u2: Vector2) -> void:
	st.set_normal(nrm)
	st.set_uv(u0)
	st.add_vertex(p0)
	st.set_uv(u1)
	st.add_vertex(p1)
	st.set_uv(u2)
	st.add_vertex(p2)


static func _get_col_body_for_layer(b: Dictionary, col_layer: int) -> StaticBody3D:
	if col_layer == LAYER_WALKABLE:
		return b["persistent_walk_body"] as StaticBody3D
	if col_layer == LAYER_GUARDRAIL:
		return b["persistent_rail_body"] as StaticBody3D
	return b["persistent_solid_body"] as StaticBody3D


static func create_building(parent: Node3D, mats: R29Materials, cfg: Dictionary) -> Dictionary:
	var bid := str(cfg.get("id", "building"))
	var name_zh := str(cfg.get("name_zh", bid))
	var ground_center := _to_vec3(cfg.get("center", Vector3.ZERO), Vector3.ZERO)
	var floor_center := ground_center + Vector3(0.0, FLOOR_PLINTH_Y, 0.0)

	var yaw_deg := 0.0
	if cfg.has("face_target_xz"):
		var tgt := _to_vec2(cfg["face_target_xz"], Vector2.ZERO)
		yaw_deg = rad_to_deg(atan2(tgt.x - ground_center.x, tgt.y - ground_center.z))
	elif cfg.has("yaw_deg"):
		yaw_deg = float(cfg["yaw_deg"])
	else:
		yaw_deg = rad_to_deg(atan2(-ground_center.x, -ground_center.z))

	var W := maxf(5.0, float(cfg.get("width", 12.0)))
	var D := maxf(5.0, float(cfg.get("depth", 9.5)))
	var wall_h := maxf(3.4, float(cfg.get("wall_h", 4.4)))
	var roof_h := maxf(1.8, float(cfg.get("roof_h", 2.8)))

	var wall_tex := str(cfg.get("wall_tex", "plaster_timber_cream"))
	var plinth_tex := str(cfg.get("plinth_tex", "stone_foundation"))
	var floor_tex := str(cfg.get("floor_tex", "wood_planks_oak"))
	var roof_tex := str(cfg.get("roof_tex", "roof_terracotta"))

	var door_w := maxf(2.2, float(cfg.get("door_width", 2.25)))
	var door_h := clampf(float(cfg.get("door_height", 2.65)), 2.60, wall_h - 0.55)
	var max_door_off := maxf(0.0, W * 0.5 - 0.65 - door_w * 0.5)
	var door_x := clampf(float(cfg.get("door_x", 0.0)), -max_door_off, max_door_off)
	var rear_door := bool(cfg.get("rear_door", false))

	var has_2f := bool(cfg.get("has_second_floor", false))
	var floor_2f_y := float(cfg.get("floor_2f_y", 3.90))
	var cam_dist := float(cfg.get("cam_dist", 8.0))
	var cam_pitch_deg := float(cfg.get("cam_pitch_deg", -21.0))
	var cam_fov := float(cfg.get("cam_fov", 50.0))
	var sign_kind := str(cfg.get("sign_kind", ""))
	var has_chimney := bool(cfg.get("has_chimney", false))
	var chimney_local_xz := _to_vec2(cfg.get("chimney_local_xz", Vector2(-W * 0.5 + 0.95, -D * 0.5 + 1.15)), Vector2(-W * 0.5 + 0.95, -D * 0.5 + 1.15))
	var has_dormers := bool(cfg.get("has_dormers", false))
	var window_tex := str(cfg.get("window_tex", ""))

	var yaw_rad := deg_to_rad(yaw_deg)
	var xform := Transform3D(Basis(Vector3.UP, yaw_rad), floor_center)
	var inv_xform := xform.affine_inverse()
	var local_to_world := func(lp: Vector3) -> Vector3: return xform * lp
	var world_to_local := func(wp: Vector3) -> Vector3: return inv_xform * wp

	var root := Node3D.new()
	root.name = "R29Building_" + bid
	root.position = floor_center
	root.rotation_degrees.y = yaw_deg
	parent.add_child(root)

	var persistent_group := Node3D.new()
	persistent_group.name = "PersistentBaseGroup"
	root.add_child(persistent_group)

	var interior_root := Node3D.new()
	interior_root.name = "InteriorRoot"
	root.add_child(interior_root)

	var exterior_root := Node3D.new()
	exterior_root.name = "ExteriorRoot"
	root.add_child(exterior_root)

	var wall_groups := {}
	for wname in ["front", "back", "left", "right", "roof"]:
		var wg := Node3D.new()
		wg.name = "Cutaway_" + wname.capitalize()
		root.add_child(wg)
		mats.mark_no_batch(wg)
		wall_groups[wname] = wg

	var solid_body := _make_body(root, "PersistentSolidBody", LAYER_SOLID | LAYER_CAMERA_WALL, mats)
	var walk_body := _make_body(root, "PersistentWalkBody", LAYER_WALKABLE, mats)
	var rail_body := _make_body(root, "PersistentRailBody", LAYER_GUARDRAIL, mats)
	var cam_blocker_body := _make_body(root, "CameraBlockerBody", LAYER_CAMERA_WALL, mats)

	var b := {
		"id": bid,
		"name_zh": name_zh,
		"root": root,
		"persistent_group": persistent_group,
		"interior_root": interior_root,
		"exterior_root": exterior_root,
		"wall_groups": wall_groups,
		"persistent_solid_body": solid_body,
		"persistent_walk_body": walk_body,
		"persistent_rail_body": rail_body,
		"cam_blocker_body": cam_blocker_body,
		"local_to_world": local_to_world,
		"world_to_local": world_to_local,
		"center_world": floor_center,
		"ground_center_world": ground_center,
		"yaw_deg": yaw_deg,
		"width": W,
		"depth": D,
		"wall_h": wall_h,
		"roof_h": roof_h,
		"size": Vector3(W, wall_h, D),
		"has_second_floor": has_2f,
		"floor_2f_y": floor_2f_y,
		"cam_dist": cam_dist,
		"cam_pitch_deg": cam_pitch_deg,
		"cam_fov": cam_fov,
		"door_x": door_x,
		"door_world_pos": local_to_world.call(Vector3(door_x, 0.0, D * 0.5 - WALL_T * 0.5)),
		"outside_entry_pos": Vector3(
			(local_to_world.call(Vector3(door_x, 0.0, D * 0.5 + 2.60)) as Vector3).x,
			ground_center.y,
			(local_to_world.call(Vector3(door_x, 0.0, D * 0.5 + 2.60)) as Vector3).z
		),
		"inside_entry_pos": local_to_world.call(Vector3(door_x, 0.0, D * 0.5 - 2.40)),
		"doors": [],
		"in_building": false,
		"floor_idx": 0,
		"indoor_blend": 0.0,
		"wall_blends": {"front": 0.0, "back": 0.0, "left": 0.0, "right": 0.0, "roof": 0.0},
		"wall_hide_flags": {"front": false, "back": false, "left": false, "right": false},
		"flicker_lights": [],
		"audit_items": [],
	}

	_build_floor_and_foundation(b, mats, W, D, floor_tex, plinth_tex, door_x, door_w)
	_build_corner_posts(b, mats, W, D, wall_h, plinth_tex)

	var raw_wins: Array = cfg.get("windows", []) as Array
	var win_list: Array[Dictionary] = []
	if raw_wins.is_empty():
		win_list = _generate_default_windows(W, D, wall_h, door_x, door_w, rear_door, has_2f, floor_2f_y)
	else:
		for rw in raw_wins:
			if rw is Dictionary:
				win_list.append((rw as Dictionary).duplicate())

	_build_all_walls(b, mats, W, D, wall_h, wall_tex, plinth_tex, door_x, door_w, door_h, rear_door, win_list, window_tex)
	_build_porch_awning_and_sign(b, mats, W, D, wall_h, door_x, door_w, door_h, sign_kind, bid)
	_build_roof_and_chimney(b, mats, W, D, wall_h, roof_h, roof_tex, wall_tex, plinth_tex, has_dormers, has_chimney, chimney_local_xz)
	_build_interior_lighting_and_trusses(b, mats, W, D, wall_h, has_2f, floor_2f_y)
	_build_camera_blocker(b, W, D, wall_h)

	return b


static func _build_floor_and_foundation(
	b: Dictionary, mats: R29Materials, W: float, D: float, floor_tex: String, plinth_tex: String, door_x: float, door_w: float
) -> void:
	var p_grp := b["persistent_group"] as Node3D
	var walk_body := b["persistent_walk_body"] as StaticBody3D
	var solid_body := b["persistent_solid_body"] as StaticBody3D

	# Interior floor slab spans local y in [-FLOOR_SLAB_T, 0.0] -> world Y [ground + 0.03, ground + 0.12]
	# strictly clear of exterior ground slabs at world Y = ground (0.03m gap > 0.015m Z-fight tolerance!).
	var in_w := W - 0.10
	var in_d := D - 0.10
	_add_vis_box(p_grp, mats, "InteriorFloorSlab", Vector3(0.0, -FLOOR_SLAB_T * 0.5, 0.0), Vector3(in_w, FLOOR_SLAB_T, in_d), floor_tex, 3.5, Color.WHITE, 0.0, true)
	_add_col_shape(walk_body, "InteriorFloor_WalkCol", Vector3(0.0, -FLOOR_SLAB_T * 0.5, 0.0), Vector3(W, FLOOR_SLAB_T, D))

	# Exterior perimeter stone foundation skirt spanning local y in [-0.36, -0.04]:
	# world top (+0.08m) clears +0.025m cobble, 0.00 floor top (+0.12m), and -0.09 floor bottom (+0.03m) by >= 0.04m!
	var skirt_h := 0.32
	var skirt_cy := -0.20
	var skirt_t := 0.32
	var f_skirt_l_w := (door_x - door_w * 0.5) - (-W * 0.5)
	if f_skirt_l_w > 0.2:
		_add_vis_box(p_grp, mats, "FoundationSkirt_FL", Vector3(-W * 0.5 + f_skirt_l_w * 0.5, skirt_cy, D * 0.5 - skirt_t * 0.5), Vector3(f_skirt_l_w, skirt_h, skirt_t), plinth_tex, 3.0)
	var f_skirt_r_w := (W * 0.5) - (door_x + door_w * 0.5)
	if f_skirt_r_w > 0.2:
		_add_vis_box(p_grp, mats, "FoundationSkirt_FR", Vector3(W * 0.5 - f_skirt_r_w * 0.5, skirt_cy, D * 0.5 - skirt_t * 0.5), Vector3(f_skirt_r_w, skirt_h, skirt_t), plinth_tex, 3.0)
	_add_vis_box(p_grp, mats, "FoundationSkirt_B", Vector3(0.0, skirt_cy, -D * 0.5 + skirt_t * 0.5), Vector3(W, skirt_h, skirt_t), plinth_tex, 3.0)
	_add_vis_box(p_grp, mats, "FoundationSkirt_L", Vector3(-W * 0.5 + skirt_t * 0.5, skirt_cy, 0.0), Vector3(skirt_t, skirt_h, maxf(0.4, D - skirt_t * 2.0)), plinth_tex, 3.0)
	_add_vis_box(p_grp, mats, "FoundationSkirt_R", Vector3(W * 0.5 - skirt_t * 0.5, skirt_cy, 0.0), Vector3(skirt_t, skirt_h, maxf(0.4, D - skirt_t * 2.0)), plinth_tex, 3.0)

	# Front stone porch landing & gentle ramp bridge outside +Z door (z = +D*0.5 .. +D*0.5 + 1.35)
	# Bottom faces extend cleanly below exterior terrain (-FLOOR_PLINTH_Y - 0.08 = -0.20) so zero coplanar Z-fight!
	# Widths stay inset from PorchCheek inner edges (+-(porch_w * 0.5)) so zero overlap with PorchCheek.
	var porch_w := minf(W - 0.4, door_w + 1.50)
	_add_vis_box(p_grp, mats, "FrontPorchThreshold", Vector3(door_x, -0.11, D * 0.5 + 0.30), Vector3(porch_w - 0.04, 0.18, 0.60), "curb_stone", 2.5)
	_add_vis_box(p_grp, mats, "FrontPorchStepLower", Vector3(door_x, -0.1325, D * 0.5 + 0.88), Vector3(porch_w - 0.06, 0.135, 0.56), plinth_tex, 2.5)

	# Smooth walkable ramp collider from ground (z = +D*0.5 + 1.45, y = -FLOOR_PLINTH_Y) up to threshold (z = +D*0.5, y = 0.0)
	var ramp_run := 1.45
	var ramp_rise := FLOOR_PLINTH_Y
	var ramp_len := sqrt(ramp_run * ramp_run + ramp_rise * ramp_rise)
	var ramp_pitch := atan2(ramp_rise, ramp_run)
	_add_col_shape(
		walk_body, "FrontPorch_RampCol",
		Vector3(door_x, -ramp_rise * 0.5 - 0.11, D * 0.5 + ramp_run * 0.5),
		Vector3(porch_w + 0.30, 0.22, ramp_len + 0.16),
		Vector3(rad_to_deg(ramp_pitch), 0.0, 0.0)
	)

	# Flanking porch stone step cheeks (solid collided!)
	for sgn: float in [-1.0, 1.0]:
		var cx := door_x + sgn * (porch_w * 0.5 + 0.16)
		var cz := D * 0.5 + 0.55
		_add_vis_box(p_grp, mats, "PorchCheek_%d" % int(sgn), Vector3(cx, 0.03, cz), Vector3(0.32, 0.46, 1.10), plinth_tex, 2.0)
		_add_col_shape(solid_body, "PorchCheek_Col_%d" % int(sgn), Vector3(cx, 0.03, cz), Vector3(0.32, 0.46, 1.10))


static func _build_corner_posts(b: Dictionary, mats: R29Materials, W: float, D: float, wall_h: float, plinth_tex: String) -> void:
	var p_grp := b["persistent_group"] as Node3D
	var w_groups := b["wall_groups"] as Dictionary
	var solid_body := b["persistent_solid_body"] as StaticBody3D
	var post_sz := 0.44
	var cap_y0 := WAINSCOT_H - 0.03
	var cap_y1 := WAINSCOT_H + CUTCAP_H + 0.03
	var cap_h := cap_y1 - cap_y0
	var upper_h := wall_h - cap_y1

	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var cx := sx * (W * 0.5 - 0.18)
			var cz := sz * (D * 0.5 - 0.18)
			var tag := "%s%s" % [("N" if sz < 0.0 else "S"), ("W" if sx < 0.0 else "E")]
			_add_vis_box(p_grp, mats, "CornerBase_" + tag, Vector3(cx, cap_y0 * 0.5, cz), Vector3(post_sz, cap_y0, post_sz), plinth_tex, 2.5)
			_add_vis_box(p_grp, mats, "CornerCap_" + tag, Vector3(cx, (cap_y0 + cap_y1) * 0.5, cz), Vector3(post_sz + 0.10, cap_h, post_sz + 0.10), "timber_beam_dark", 2.0)
			var target_grp: Node3D = w_groups["front"] if sz > 0.0 else w_groups["back"]
			_add_vis_box(target_grp, mats, "CornerUpper_" + tag, Vector3(cx, cap_y1 + upper_h * 0.5, cz), Vector3(post_sz, upper_h, post_sz), "timber_beam_dark", 3.0, Color.WHITE, 0.0, false, true)
			_add_col_shape(solid_body, "Corner_Col_" + tag, Vector3(cx, wall_h * 0.5, cz), Vector3(post_sz, wall_h, post_sz))


static func _generate_default_windows(
	W: float, D: float, wall_h: float, door_x: float, door_w: float, rear_door: bool, has_2f: bool, floor_2f_y: float
) -> Array[Dictionary]:
	var wins: Array[Dictionary] = []
	var win_y1 := 1.85
	var win_h1 := minf(1.55, wall_h - 1.35)
	if win_h1 < 0.90:
		win_h1 = 0.90

	# Front wall (+Z): flanking windows if room on left/right of front door
	var left_space := (door_x - door_w * 0.5) - (-W * 0.5 + 0.55)
	if left_space >= 2.1:
		var ox := (-W * 0.5 + 0.55 + door_x - door_w * 0.5) * 0.5
		wins.append({"wall": "front", "offset": ox, "y": win_y1, "w": minf(1.75, left_space - 0.65), "h": win_h1})
	var right_space := (W * 0.5 - 0.55) - (door_x + door_w * 0.5)
	if right_space >= 2.1:
		var ox := (door_x + door_w * 0.5 + W * 0.5 - 0.55) * 0.5
		wins.append({"wall": "front", "offset": ox, "y": win_y1, "w": minf(1.75, right_space - 0.65), "h": win_h1})

	# Back wall (-Z)
	if rear_door:
		if W >= 10.0:
			wins.append({"wall": "back", "offset": -W * 0.28, "y": win_y1, "w": 1.65, "h": win_h1})
			wins.append({"wall": "back", "offset": W * 0.28, "y": win_y1, "w": 1.65, "h": win_h1})
	else:
		if W >= 13.0:
			for ox in [-W * 0.30, 0.0, W * 0.30]:
				wins.append({"wall": "back", "offset": ox, "y": win_y1, "w": 1.75, "h": win_h1})
		elif W >= 8.0:
			for ox in [-W * 0.24, W * 0.24]:
				wins.append({"wall": "back", "offset": ox, "y": win_y1, "w": 1.65, "h": win_h1})
		else:
			wins.append({"wall": "back", "offset": 0.0, "y": win_y1, "w": 1.65, "h": win_h1})

	# Left (-X) & Right (+X) walls
	for wside in ["left", "right"]:
		if D >= 11.0:
			for oz in [-D * 0.23, D * 0.23]:
				wins.append({"wall": wside, "offset": oz, "y": win_y1, "w": 1.65, "h": win_h1})
		elif D >= 7.5:
			wins.append({"wall": wside, "offset": 0.0, "y": win_y1, "w": 1.85, "h": win_h1})

	# 2F windows if 2-story building
	if has_2f and wall_h >= floor_2f_y + 2.2:
		var win_y2 := floor_2f_y + 1.45
		var win_h2 := minf(1.45, wall_h - floor_2f_y - 0.85)
		if win_h2 >= 0.85:
			for ox in [-W * 0.30, 0.0, W * 0.30]:
				wins.append({"wall": "front", "offset": ox, "y": win_y2, "w": 1.60, "h": win_h2})
				wins.append({"wall": "back", "offset": ox, "y": win_y2, "w": 1.60, "h": win_h2})
			for wside in ["left", "right"]:
				for oz in [-D * 0.23, D * 0.23]:
					wins.append({"wall": wside, "offset": oz, "y": win_y2, "w": 1.50, "h": win_h2})

	return wins


static func _build_all_walls(
	b: Dictionary, mats: R29Materials, W: float, D: float, wall_h: float,
	wall_tex: String, plinth_tex: String, door_x: float, door_w: float, door_h: float,
	rear_door: bool, win_list: Array[Dictionary], window_tex: String
) -> void:
	var half_x_span := W * 0.5 - 0.40
	var half_z_span := D * 0.5 - 0.40

	var openings_by_wall := {"front": [], "back": [], "left": [], "right": []}
	openings_by_wall["front"].append({"s0": door_x - door_w * 0.5, "s1": door_x + door_w * 0.5, "y0": 0.0, "y1": door_h, "kind": "door", "swing": -1.0})
	if rear_door:
		openings_by_wall["back"].append({"s0": -door_w * 0.5, "s1": door_w * 0.5, "y0": 0.0, "y1": door_h, "kind": "door", "swing": 1.0})

	for w in win_list:
		var side := str(w.get("wall", "back"))
		if not openings_by_wall.has(side):
			continue
		var max_s := (half_x_span if (side == "front" or side == "back") else half_z_span) - 0.30
		var ww := clampf(float(w.get("w", 1.60)), 0.70, maxf(0.80, max_s * 1.6))
		var wh := clampf(float(w.get("h", 1.50)), 0.70, wall_h - 1.15)
		var off := clampf(float(w.get("offset", 0.0)), -max_s + ww * 0.5, max_s - ww * 0.5)
		var wy := clampf(float(w.get("y", 1.85)), 0.72 + wh * 0.5, wall_h - 0.35 - wh * 0.5)
		var cand_s0 := off - ww * 0.5
		var cand_s1 := off + ww * 0.5
		var cand_y0 := wy - wh * 0.5
		var cand_y1 := wy + wh * 0.5

		# Reject only if 2D overlap with an existing opening on same wall
		var clash := false
		for ex in openings_by_wall[side]:
			var exd := ex as Dictionary
			var overlap_s := minf(cand_s1, float(exd["s1"])) - maxf(cand_s0, float(exd["s0"]))
			var overlap_y := minf(cand_y1, float(exd["y1"])) - maxf(cand_y0, float(exd["y0"]))
			if overlap_s > -0.22 and overlap_y > -0.22:
				clash = true
				break
		if not clash:
			openings_by_wall[side].append({
				"s0": cand_s0, "s1": cand_s1, "y0": cand_y0, "y1": cand_y1,
				"kind": "window", "tex": str(w.get("tex", window_tex)),
			})

	_build_segmented_wall(b, mats, "front", -half_x_span, half_x_span, D * 0.5 - WALL_T * 0.5, wall_h, wall_tex, plinth_tex, openings_by_wall["front"])
	_build_segmented_wall(b, mats, "back", -half_x_span, half_x_span, -D * 0.5 + WALL_T * 0.5, wall_h, wall_tex, plinth_tex, openings_by_wall["back"])
	_build_segmented_wall(b, mats, "left", -half_z_span, half_z_span, -W * 0.5 + WALL_T * 0.5, wall_h, wall_tex, plinth_tex, openings_by_wall["left"])
	_build_segmented_wall(b, mats, "right", -half_z_span, half_z_span, W * 0.5 - WALL_T * 0.5, wall_h, wall_tex, plinth_tex, openings_by_wall["right"])


static func _build_segmented_wall(
	b: Dictionary, mats: R29Materials, side: String, s_min: float, s_max: float,
	perp_coord: float, wall_h: float, wall_tex: String, plinth_tex: String, openings: Array
) -> void:
	var along_x := (side == "front" or side == "back")
	var p_grp := b["persistent_group"] as Node3D
	var w_grp := (b["wall_groups"] as Dictionary)[side] as Node3D
	var solid_body := b["persistent_solid_body"] as StaticBody3D
	var base_h := WAINSCOT_H + CUTCAP_H

	# Group openings by overlapping horizontal s-columns so stacked 1F+2F openings partition cleanly
	var sorted_ops := openings.duplicate()
	sorted_ops.sort_custom(func(a: Dictionary, c: Dictionary) -> bool: return float(a["s0"]) < float(c["s0"]))

	var cols: Array[Dictionary] = []
	for op in sorted_ops:
		var os0 := clampf(float(op["s0"]), s_min + 0.05, s_max - 0.15)
		var os1 := clampf(float(op["s1"]), os0 + 0.10, s_max - 0.05)
		if cols.is_empty() or os0 >= float(cols[cols.size() - 1]["s1"]) - 0.02:
			cols.append({"s0": os0, "s1": os1, "ops": [op]})
		else:
			var last_c := cols[cols.size() - 1]
			last_c["s1"] = maxf(float(last_c["s1"]), os1)
			(last_c["ops"] as Array).append(op)

	var emit_wall_rect := func(tag: String, rs0: float, rs1: float, ry0: float, ry1: float, add_col: bool) -> void:
		var span := rs1 - rs0
		var rh := ry1 - ry0
		if span < 0.04 or rh < 0.04:
			return
		var smid := (rs0 + rs1) * 0.5
		var pos_fn := func(ymid: float) -> Vector3:
			return Vector3(smid, ymid, perp_coord) if along_x else Vector3(perp_coord, ymid, smid)
		var sz_fn := func(thick: float, h_val: float) -> Vector3:
			return Vector3(span, h_val, thick) if along_x else Vector3(thick, h_val, span)

		# Lower persistent wainscot [0..WAINSCOT_H] + dark cut-cap [WAINSCOT_H..base_h]
		if ry0 < WAINSCOT_H:
			var wy1 := minf(ry1, WAINSCOT_H)
			_add_vis_box(p_grp, mats, "%s_%s_Wain" % [side, tag], pos_fn.call((ry0 + wy1) * 0.5), sz_fn.call(WALL_T, wy1 - ry0), plinth_tex, 3.0)
		if ry0 < base_h and ry1 > WAINSCOT_H:
			var cy0 := maxf(ry0, WAINSCOT_H)
			var cy1 := minf(ry1, base_h)
			if cy1 - cy0 > 0.01:
				_add_vis_box(p_grp, mats, "%s_%s_Cap" % [side, tag], pos_fn.call((cy0 + cy1) * 0.5), sz_fn.call(WALL_T + 0.08, cy1 - cy0), "timber_beam_dark", 2.0)

		# Upper cutaway wall [base_h..wall_h]
		if ry1 > base_h:
			var uy0 := maxf(ry0, base_h)
			var uy1 := ry1
			if uy1 - uy0 > 0.02:
				_add_vis_box(w_grp, mats, "%s_%s_Upper" % [side, tag], pos_fn.call((uy0 + uy1) * 0.5), sz_fn.call(WALL_T, uy1 - uy0), wall_tex, 3.8, Color.WHITE, 0.0, false, true)

		if add_col:
			_add_col_shape(solid_body, "%s_%s_Col" % [side, tag], pos_fn.call((ry0 + ry1) * 0.5), sz_fn.call(WALL_T, rh))

	var cursor := s_min
	var pier_idx := 0
	for col in cols:
		var cs0 := float(col["s0"])
		var cs1 := float(col["s1"])
		if cs0 - cursor > 0.04:
			emit_wall_rect.call("Pier_%d" % pier_idx, cursor, cs0, 0.0, wall_h, true)
			pier_idx += 1

		var col_ops := (col["ops"] as Array).duplicate()
		col_ops.sort_custom(func(a: Dictionary, c: Dictionary) -> bool: return float(a["y0"]) < float(c["y0"]))

		var y_cur := 0.0
		var op_idx := 0
		for op in col_ops:
			var od := op as Dictionary
			var oy0 := float(od["y0"])
			var oy1 := float(od["y1"])
			var os0 := float(od["s0"])
			var os1 := float(od["s1"])
			# Wall below opening
			if oy0 - y_cur > 0.04:
				emit_wall_rect.call("Spandrel_%d_%d" % [pier_idx, op_idx], cs0, cs1, y_cur, oy0, true)
			# Side trim inside column if opening narrower than column
			if os0 - cs0 > 0.04:
				emit_wall_rect.call("SideL_%d_%d" % [pier_idx, op_idx], cs0, os0, oy0, oy1, true)
			if cs1 - os1 > 0.04:
				emit_wall_rect.call("SideR_%d_%d" % [pier_idx, op_idx], os1, cs1, oy0, oy1, true)

			var omid := (os0 + os1) * 0.5
			var opos := Vector3(omid, (oy0 + oy1) * 0.5, perp_coord) if along_x else Vector3(perp_coord, (oy0 + oy1) * 0.5, omid)
			if str(od["kind"]) == "door":
				var base_pos := Vector3(omid, oy0, perp_coord) if along_x else Vector3(perp_coord, oy0, omid)
				_build_auto_door(b, mats, w_grp, "%s_AutoDoor_%d" % [side, op_idx], base_pos, os1 - os0, oy1 - oy0, side, float(od.get("swing", -1.0)))
			else:
				_build_mullion_window(b, mats, w_grp, "%s_Win_%d_%d" % [side, pier_idx, op_idx], opos, os1 - os0, oy1 - oy0, along_x, str(od.get("tex", "")))

			y_cur = maxf(y_cur, oy1)
			op_idx += 1

		if wall_h - y_cur > 0.04:
			emit_wall_rect.call("Lintel_%d" % pier_idx, cs0, cs1, y_cur, wall_h, true)
		cursor = cs1
		pier_idx += 1

	if s_max - cursor > 0.04:
		emit_wall_rect.call("PierEnd_%d" % pier_idx, cursor, s_max, 0.0, wall_h, true)


static func _build_mullion_window(
	b: Dictionary, mats: R29Materials, vis_parent: Node3D, wname: String,
	local_center: Vector3, width_m: float, height_m: float, along_x: bool, win_tex: String
) -> void:
	var solid_body := b["persistent_solid_body"] as StaticBody3D
	var frame_d := 0.28
	var sill_h := 0.12
	var head_h := 0.11
	var jamb_w := 0.10
	var mull_t := 0.07

	# Sill shifts down -0.03m and Head shifts up +0.03m so neither shares coplanar faces with SideL/R or Spandrel/Lintel
	var sill_top_y := -height_m * 0.5 + 0.09
	var head_bot_y := height_m * 0.5 - 0.08
	var inner_w := maxf(0.30, width_m - jamb_w * 2.0)
	var inner_h := maxf(0.30, head_bot_y - sill_top_y)
	var inner_cy := (sill_top_y + head_bot_y) * 0.5
	var glass_sz := Vector3(inner_w, inner_h, 0.04) if along_x else Vector3(0.04, inner_h, inner_w)

	var v_size := func(sw: float, sh: float, sd: float) -> Vector3:
		return Vector3(sw, sh, sd) if along_x else Vector3(sd, sh, sw)
	var s_off := func(ds: float, dy: float) -> Vector3:
		return local_center + (Vector3(ds, dy, 0.0) if along_x else Vector3(0.0, dy, ds))

	var glass_mi := MeshInstance3D.new()
	glass_mi.name = wname + "_Glass"
	var bm := BoxMesh.new()
	bm.size = glass_sz
	glass_mi.mesh = bm
	if not win_tex.is_empty():
		glass_mi.material_override = mats.get_cutaway_world_mat(win_tex, Vector2.ONE, Color(1.05, 1.02, 0.96), false, 0.45)
	else:
		glass_mi.material_override = mats.get_glass_mat(Color(0.86, 0.94, 0.98, 0.24))
	glass_mi.position = s_off.call(0.0, inner_cy)
	glass_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vis_parent.add_child(glass_mi)
	mats.mark_no_batch(glass_mi)

	# Non-overlapping sill, head, jambs, and central cross mullions
	_add_vis_box(vis_parent, mats, wname + "_Sill", s_off.call(0.0, -height_m * 0.5 + 0.03), v_size.call(width_m + 0.08, sill_h, WALL_T + 0.16), "wood_oak_furniture", 2.0, Color.WHITE, 0.0, false, true)
	_add_vis_box(vis_parent, mats, wname + "_Head", s_off.call(0.0, height_m * 0.5 - 0.025), v_size.call(width_m + 0.08, head_h, WALL_T + 0.12), "timber_beam_dark", 2.0, Color.WHITE, 0.0, false, true)
	for sgn: float in [-1.0, 1.0]:
		_add_vis_box(vis_parent, mats, wname + "_Jamb_%d" % int(sgn), s_off.call(sgn * (width_m * 0.5 - jamb_w * 0.5), inner_cy), v_size.call(jamb_w, inner_h, frame_d), "timber_beam_dark", 2.0, Color.WHITE, 0.0, false, true)
	_add_vis_box(vis_parent, mats, wname + "_VMull", s_off.call(0.0, inner_cy), v_size.call(mull_t, inner_h, 0.11), "timber_beam_dark", 1.5, Color.WHITE, 0.0, false, true)
	_add_vis_box(vis_parent, mats, wname + "_HMull", s_off.call(0.0, inner_cy), v_size.call(inner_w, mull_t, 0.11), "timber_beam_dark", 1.5, Color.WHITE, 0.0, false, true)

	_add_col_shape(solid_body, wname + "_Col", local_center, v_size.call(width_m, height_m, WALL_T))


static func _build_auto_door(
	b: Dictionary, mats: R29Materials, vis_parent: Node3D, dname: String,
	local_base_center: Vector3, width_m: float, height_m: float, side: String, swing_sign: float
) -> void:
	var root := Node3D.new()
	root.name = dname
	root.position = local_base_center
	vis_parent.add_child(root)
	mats.mark_no_batch(root)

	var leaf_w := width_m * 0.5 - 0.04
	var leaf_h := height_m - 0.06
	var leaf_t := 0.10

	var piv_l := Node3D.new()
	piv_l.name = "HingeL"
	piv_l.position = Vector3(-width_m * 0.5 + 0.03, 0.0, 0.0)
	root.add_child(piv_l)
	_add_vis_box(piv_l, mats, "AutoDoor_LeafL", Vector3(leaf_w * 0.5, leaf_h * 0.5, 0.0), Vector3(leaf_w, leaf_h, leaf_t), "door_oak_arched", leaf_w, Color.WHITE, 0.0, false, true)

	var piv_r := Node3D.new()
	piv_r.name = "HingeR"
	piv_r.position = Vector3(width_m * 0.5 - 0.03, 0.0, 0.0)
	root.add_child(piv_r)
	_add_vis_box(piv_r, mats, "AutoDoor_LeafR", Vector3(-leaf_w * 0.5, leaf_h * 0.5, 0.0), Vector3(leaf_w, leaf_h, leaf_t), "door_oak_arched", leaf_w, Color.WHITE, 0.0, false, true)

	# Door jambs & header beam on wall group (ArchBeam starts +0.03m above door height to clear Lintel bottom)
	for sgn: float in [-1.0, 1.0]:
		_add_vis_box(vis_parent, mats, dname + "_Jamb_%d" % int(sgn), local_base_center + Vector3(sgn * (width_m * 0.5 - 0.08), height_m * 0.5, 0.0), Vector3(0.16, height_m, WALL_T + 0.08), "timber_beam_dark", 2.0, Color.WHITE, 0.0, false, true)
	_add_vis_box(vis_parent, mats, dname + "_ArchBeam", local_base_center + Vector3(0.0, height_m + 0.12, 0.0), Vector3(width_m + 0.24, 0.18, WALL_T + 0.16), "timber_beam_dark", 2.0, Color.WHITE, 0.0, false, true)

	# Dedicated closable door collider on building root (disabled when open_ratio >= 0.15)
	var b_root := b["root"] as Node3D
	var closed_body := _make_body(b_root, dname + "_ClosedCol", LAYER_SOLID, mats)
	_add_col_shape(closed_body, "Shape", local_base_center + Vector3(0.0, height_m * 0.5, 0.0), Vector3(width_m - 0.16, height_m, 0.24))

	var ltw := b["local_to_world"] as Callable
	(b["doors"] as Array).append({
		"id": dname,
		"side": side,
		"world_pos": ltw.call(local_base_center),
		"piv_l": piv_l,
		"piv_r": piv_r,
		"closed_body": closed_body,
		"swing_sign": swing_sign,
		"open_ratio": 0.0,
		"is_open": false,
	})


static func _build_porch_awning_and_sign(
	b: Dictionary, mats: R29Materials, W: float, D: float, wall_h: float,
	door_x: float, door_w: float, door_h: float, sign_kind: String, bid: String
) -> void:
	var f_grp := (b["wall_groups"] as Dictionary)["front"] as Node3D
	var solid_body := b["persistent_solid_body"] as StaticBody3D
	var z_face := D * 0.5

	# Sloped 3D entrance canopy/awning cleanly projecting from z_face + 0.04 out to z_face + 1.38
	var aw_w := minf(W - 0.8, door_w + 1.65)
	var aw_tex := "awning_red_cream"
	if "alchemy" in bid or "chapel" in bid or "atelier" in bid:
		aw_tex = "awning_teal_gold"
	elif "bakery" in bid or "harbor" in bid:
		aw_tex = "awning_blue_cream"

	var aw_y := minf(wall_h - 0.25, door_h + 0.62)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := aw_w * 0.5
	var z0 := z_face + 0.04
	var z1 := z_face + 1.38
	var y0 := aw_y
	var y1 := aw_y - 0.42
	var n_top := Vector3(0.0, z1 - z0, y0 - y1).normalized()
	_emit_quad(st, Vector3(-hw, y1, z1), Vector3(-hw, y0, z0), Vector3(hw, y0, z0), Vector3(hw, y1, z1), n_top, Vector2(0, 1.4), Vector2(0, 0), Vector2(aw_w / 1.5, 0), Vector2(aw_w / 1.5, 1.4))
	_emit_quad(st, Vector3(hw, y1, z1), Vector3(hw, y0, z0), Vector3(-hw, y0, z0), Vector3(-hw, y1, z1), -n_top, Vector2(0, 1.4), Vector2(0, 0), Vector2(aw_w / 1.5, 0), Vector2(aw_w / 1.5, 1.4))
	st.generate_tangents()
	var aw_mesh := st.commit()
	if aw_mesh != null and aw_mesh.get_surface_count() > 0:
		aw_mesh.surface_set_material(0, mats.get_cutaway_world_mat(aw_tex, Vector2.ONE, Color.WHITE, true))
	var aw_mi := MeshInstance3D.new()
	aw_mi.name = "FrontDoorAwning"
	aw_mi.mesh = aw_mesh
	aw_mi.position = Vector3(door_x, 0.0, 0.0)
	aw_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	f_grp.add_child(aw_mi)

	for sgn: float in [-1.0, 1.0]:
		var bx := door_x + sgn * (hw - 0.14)
		_add_vis_box(f_grp, mats, "AwningBracket_%d" % int(sgn), Vector3(bx, y1 - 0.06, (z0 + z1) * 0.5), Vector3(0.10, 0.10, 1.24), "timber_beam_dark", 1.5, Color.WHITE, 0.0, false, true)
		# Warm porch lantern beside doorway
		var lx := door_x + sgn * (door_w * 0.5 + 0.42)
		var ly := minf(door_h - 0.15, 2.35)
		_add_vis_box(f_grp, mats, "PorchLampArm_%d" % int(sgn), Vector3(lx, ly + 0.24, z_face + 0.16), Vector3(0.06, 0.06, 0.28), "timber_beam_dark", 1.0, Color.WHITE, 0.0, false, true)
		R27Props3D.add_3d_lantern(f_grp, mats, "PorchLantern_%d" % int(sgn), Vector3(lx, ly - 0.30, z_face + 0.28), 0.40, 0.50, 1.55, false)
		var pol := OmniLight3D.new()
		pol.name = "PorchOmni_%d" % int(sgn)
		pol.position = Vector3(lx, ly - 0.05, z_face + 0.55)
		pol.light_color = Color("#FFCD7A")
		pol.light_energy = 1.45
		pol.omni_range = 8.0
		pol.omni_attenuation = 1.35
		pol.shadow_enabled = false
		f_grp.add_child(pol)

	# 3D Hanging Shop Signboard beside front door
	if not sign_kind.is_empty():
		var sx := door_x + minf(W * 0.5 - 0.75, door_w * 0.5 + 1.05)
		var sy := minf(wall_h - 0.85, door_h + 0.20)
		var mapped_type := "tavern"
		if sign_kind == "smithy" or sign_kind == "forge":
			mapped_type = "forge"
		elif sign_kind == "bakery":
			mapped_type = "bakery"
		elif sign_kind == "alchemy":
			mapped_type = "alchemy"
		_add_vis_box(f_grp, mats, "ShopSignBracket", Vector3(sx, sy + 0.72, z_face + 0.42), Vector3(0.10, 0.10, 0.78), "timber_beam_dark", 1.0, Color.WHITE, 0.0, false, true)
		add_shop_sign(f_grp, mats, "ShopHangingSign", Vector3(sx, sy - 0.18, z_face + 0.78), mapped_type, 1.15, 0.92, 0.0, false)

	# Low stone corner planter boxes outside front facade (outside porch clearance, solid collided)
	if W >= 10.5:
		var porch_w := minf(W - 0.4, door_w + 1.50)
		for sgn: float in [-1.0, 1.0]:
			var fx := sx_outside(door_x, W, door_w, sgn)
			if absf(fx - door_x) > porch_w * 0.5 + 0.95:
				R27Props3D.add_3d_flower_box(b["exterior_root"] as Node3D, mats, "ExtFrontFlower_%d" % int(sgn), Vector3(fx, -FLOOR_PLINTH_Y - 0.03, z_face + 0.48), 1.15, 0.56, 0.0, true)
				_add_col_shape(solid_body, "ExtFrontFlower_Col_%d" % int(sgn), Vector3(fx, -FLOOR_PLINTH_Y + 0.25, z_face + 0.48), Vector3(1.15, 0.56, 0.48))


static func sx_outside(door_x: float, W: float, door_w: float, sgn: float) -> float:
	return clampf(door_x + sgn * (door_w * 0.5 + 2.15), -W * 0.5 + 0.95, W * 0.5 - 0.95)


static func _build_roof_and_chimney(
	b: Dictionary, mats: R29Materials, W: float, D: float, wall_h: float, roof_h: float,
	roof_tex: String, wall_tex: String, plinth_tex: String, has_dormers: bool, has_chimney: bool, chimney_xz: Vector2
) -> void:
	var roof_grp := (b["wall_groups"] as Dictionary)["roof"] as Node3D
	var over_w := W + 1.10
	var over_d := D + 1.10
	var ridge_along_x := W >= D

	# Pitched gable roof with inner oak ceiling planks slightly above eave to prevent coplanar overlaps
	var r_mi := mats.add_sloped_roof(
		roof_grp, "MainGableRoof", Vector3(0.0, wall_h + 0.04, 0.0),
		over_w, over_d, roof_h, 0.0, roof_tex, 3.8, Color.WHITE, ridge_along_x, false, wall_tex, false
	)
	mats.mark_no_batch(r_mi)
	if ridge_along_x:
		_add_vis_box(roof_grp, mats, "RoofRidgeCap", Vector3(0.0, wall_h + roof_h + 0.14, 0.0), Vector3(over_w + 0.12, 0.18, 0.36), roof_tex, 3.0, Color.WHITE, 0.0, false, true)
		for sgn: float in [-1.0, 1.0]:
			_add_vis_box(roof_grp, mats, "RoofEaveFascia_%d" % int(sgn), Vector3(0.0, wall_h - 0.04, sgn * (over_d * 0.5)), Vector3(over_w + 0.12, 0.18, 0.14), "timber_beam_dark", 3.0, Color.WHITE, 0.0, false, true)
	else:
		_add_vis_box(roof_grp, mats, "RoofRidgeCap", Vector3(0.0, wall_h + roof_h + 0.14, 0.0), Vector3(0.36, 0.18, over_d + 0.12), roof_tex, 3.0, Color.WHITE, 0.0, false, true)
		for sgn: float in [-1.0, 1.0]:
			_add_vis_box(roof_grp, mats, "RoofEaveFascia_%d" % int(sgn), Vector3(sgn * (over_w * 0.5), wall_h - 0.04, 0.0), Vector3(0.14, 0.18, over_d + 0.12), "timber_beam_dark", 3.0, Color.WHITE, 0.0, false, true)

	if has_dormers:
		var dx_off := minf(W * 0.28, 4.2)
		for sgn_x: float in [-1.0, 1.0]:
			for sgn_z: float in [-1.0, 1.0]:
				var yaw_d := 0.0 if sgn_z > 0.0 else 180.0
				R27Props3D.add_3d_roof_dormer(
					roof_grp, mats, "RoofDormer_%d_%d" % [int(sgn_x), int(sgn_z)],
					Vector3(sgn_x * dx_off, wall_h + 0.34, sgn_z * (D * 0.32)), yaw_d, 1.05, roof_tex, wall_tex
				)

	if has_chimney:
		var cx := clampf(chimney_xz.x, -W * 0.5 + 0.70, W * 0.5 - 0.70)
		var cz := clampf(chimney_xz.y, -D * 0.5 + 0.70, D * 0.5 - 0.70)
		var ch_bot := wall_h - 0.10
		var ch_top := wall_h + roof_h + 1.10
		var ch_h := ch_top - ch_bot
		_add_vis_box(roof_grp, mats, "RoofChimneyStack", Vector3(cx, ch_bot + ch_h * 0.5, cz), Vector3(0.92, ch_h, 0.92), "hearth_brick_stone", 2.5, Color.WHITE, 0.0, false, true)
		_add_vis_box(roof_grp, mats, "RoofChimneyCap", Vector3(cx, ch_top + 0.11, cz), Vector3(1.12, 0.22, 1.12), plinth_tex, 2.0, Color.WHITE, 0.0, false, true)


static func _build_interior_lighting_and_trusses(
	b: Dictionary, mats: R29Materials, W: float, D: float, wall_h: float, has_2f: bool, floor_2f_y: float
) -> void:
	var int_root := b["interior_root"] as Node3D
	var roof_grp := (b["wall_groups"] as Dictionary)["roof"] as Node3D

	# Overhead tie beams live in roof_grp so they reveal cleanly during cutaway
	var n_beams := maxi(2, int(round(W / 4.2)))
	for bi in range(n_beams):
		var bx := lerpf(-W * 0.34, W * 0.34, float(bi) / float(maxi(1, n_beams - 1)))
		_add_vis_box(roof_grp, mats, "RoofTieBeam_%d" % bi, Vector3(bx, wall_h - 0.16, 0.0), Vector3(0.20, 0.24, maxf(1.0, D - 0.80)), "timber_beam_dark", 3.5, Color.WHITE, 0.0, false, true)

	if has_2f:
		var w_groups := b["wall_groups"] as Dictionary
		for sgn_z: float in [-1.0, 1.0]:
			var beam_grp: Node3D = w_groups["front"] if sgn_z > 0.0 else w_groups["back"]
			_add_vis_box(beam_grp, mats, "Belt2F_Beam_%d" % int(sgn_z), Vector3(0.0, floor_2f_y - 0.10, sgn_z * (D * 0.5 - 0.44)), Vector3(W - 0.88, 0.20, 0.16), "timber_beam_dark", 3.0, Color.WHITE, 0.0, false, true)

	# Warm cozy interior lights inside interior_root (guarantees >= 0.34 interior luma!)
	var main_light_y := minf(wall_h - 0.85, 3.65 if not has_2f else floor_2f_y - 0.55)
	var light_span := maxf(W, D)
	if W >= 14.0:
		for lx in [-W * 0.24, W * 0.24]:
			add_indoor_chandelier(b, mats, "AutoChandelier_%.1f" % lx, Vector3(lx, wall_h - 0.24, 0.0), 2.5, light_span * 0.85)
	else:
		add_indoor_chandelier(b, mats, "AutoChandelier_Main", Vector3(0.0, wall_h - 0.24, 0.0), 2.5, light_span * 0.95)

	# Soft warm bounce fills across corners so no corner darkens below threshold
	for fpt: Vector3 in [Vector3(-W * 0.25, main_light_y * 0.68, -D * 0.22), Vector3(W * 0.25, main_light_y * 0.68, D * 0.20)]:
		var ol := OmniLight3D.new()
		ol.name = "WarmFill_%.1f_%.1f" % [fpt.x, fpt.z]
		ol.position = fpt
		ol.light_color = Color("#FFE0A6")
		ol.light_energy = 1.35
		ol.omni_range = maxf(8.5, light_span * 0.72)
		ol.omni_attenuation = 1.25
		ol.shadow_enabled = false
		int_root.add_child(ol)


static func _build_camera_blocker(b: Dictionary, W: float, D: float, wall_h: float) -> void:
	var cbody := b["cam_blocker_body"] as StaticBody3D
	_add_col_shape(cbody, "CamBlock_F", Vector3(0.0, wall_h * 0.5, D * 0.5 - WALL_T * 0.5), Vector3(W, wall_h, 0.42))
	_add_col_shape(cbody, "CamBlock_B", Vector3(0.0, wall_h * 0.5, -D * 0.5 + WALL_T * 0.5), Vector3(W, wall_h, 0.42))
	_add_col_shape(cbody, "CamBlock_L", Vector3(-W * 0.5 + WALL_T * 0.5, wall_h * 0.5, 0.0), Vector3(0.42, wall_h, D))
	_add_col_shape(cbody, "CamBlock_R", Vector3(W * 0.5 - WALL_T * 0.5, wall_h * 0.5, 0.0), Vector3(0.42, wall_h, D))


# ---------------------------------------------------------------------------
# Furniture & Interior Structure Helpers (Local Space + Permanent Solid Colliders)
# ---------------------------------------------------------------------------
static func add_walkable_deck(
	b: Dictionary, mats: R29Materials, dname: String, local_center: Vector3, size: Vector3,
	tex_key: String = "wood_planks_oak", tile_m: float = 3.5, tint: Color = Color.WHITE
) -> MeshInstance3D:
	var int_root := b["interior_root"] as Node3D
	var walk_body := b["persistent_walk_body"] as StaticBody3D
	var mi := _add_vis_box(int_root, mats, dname, local_center, size, tex_key, tile_m, tint, 0.0, true)
	_add_col_shape(walk_body, dname + "_WalkCol", local_center, size)
	return mi


static func add_furniture_box(
	b: Dictionary, mats: R29Materials, fname: String, local_center: Vector3, size: Vector3,
	tex_key: String, tile_m: float = 2.0, tint: Color = Color.WHITE, rot_y_deg: float = 0.0,
	add_col: bool = true, col_layer: int = 2
) -> MeshInstance3D:
	var int_root := b["interior_root"] as Node3D
	var mi := _add_vis_box(int_root, mats, fname, local_center, size, tex_key, tile_m, tint, rot_y_deg, true)
	if add_col:
		var body := _get_col_body_for_layer(b, col_layer)
		_add_col_shape(body, fname + "_Col", local_center, size, Vector3(0.0, rot_y_deg, 0.0))
	return mi


static func add_table_set(
	b: Dictionary, mats: R29Materials, tname: String, local_base: Vector3, size_xz: Vector2,
	yaw_deg: float = 0.0, with_benches: bool = true, with_mugs: bool = false
) -> void:
	var int_root := b["interior_root"] as Node3D
	var solid_body := b["persistent_solid_body"] as StaticBody3D
	var fg := Node3D.new()
	fg.name = tname
	fg.position = local_base
	fg.rotation_degrees.y = yaw_deg
	int_root.add_child(fg)

	var tw := maxf(0.80, size_xz.x)
	var td := maxf(0.80, size_xz.y)
	var basis_y := Basis(Vector3.UP, deg_to_rad(yaw_deg))

	_add_vis_box(fg, mats, "TableTop", Vector3(0.0, 0.76, 0.0), Vector3(tw, 0.08, td), "wood_oak_furniture", 2.0, Color.WHITE, 0.0, true)
	var lx := maxf(0.24, tw * 0.5 - 0.16)
	var lz := maxf(0.24, td * 0.5 - 0.16)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_add_vis_box(fg, mats, "Leg_%d_%d" % [int(sx), int(sz)], Vector3(sx * lx, 0.36, sz * lz), Vector3(0.11, 0.72, 0.11), "timber_beam_dark", 1.2, Color.WHITE, 0.0, true)
	_add_col_shape(solid_body, tname + "_TableCol", local_base + basis_y * Vector3(0.0, 0.40, 0.0), Vector3(tw, 0.80, td), Vector3(0.0, yaw_deg, 0.0))

	if with_benches:
		var along_x := tw >= td
		var blen := (tw * 0.90) if along_x else (td * 0.90)
		var b_off := (td * 0.5 + 0.36) if along_x else (tw * 0.5 + 0.36)
		for sgn: float in [-1.0, 1.0]:
			var bpos := Vector3(0.0, 0.0, sgn * b_off) if along_x else Vector3(sgn * b_off, 0.0, 0.0)
			var bsz := Vector3(blen, 0.08, 0.36) if along_x else Vector3(0.36, 0.08, blen)
			_add_vis_box(fg, mats, "BenchSeat_%d" % int(sgn), bpos + Vector3(0.0, 0.44, 0.0), bsz, "wood_oak_furniture", 2.0, Color.WHITE, 0.0, true)
			var leg_span := maxf(0.20, blen * 0.5 - 0.14)
			for ls: float in [-1.0, 1.0]:
				var lpos := bpos + (Vector3(ls * leg_span, 0.20, 0.0) if along_x else Vector3(0.0, 0.20, ls * leg_span))
				var lsz := Vector3(0.10, 0.40, 0.28) if along_x else Vector3(0.28, 0.40, 0.10)
				_add_vis_box(fg, mats, "BenchLeg_%d_%d" % [int(sgn), int(ls)], lpos, lsz, "timber_beam_dark", 1.2, Color.WHITE, 0.0, true)
			var bcol_sz := Vector3(blen, 0.48, 0.36) if along_x else Vector3(0.36, 0.48, blen)
			_add_col_shape(solid_body, "%s_BenchCol_%d" % [tname, int(sgn)], local_base + basis_y * (bpos + Vector3(0.0, 0.24, 0.0)), bcol_sz, Vector3(0.0, yaw_deg, 0.0))

	if with_mugs:
		R27Props3D.add_3d_beer_mugs(fg, mats, tname + "_Mugs", Vector3(tw * 0.18, 0.80, 0.0), 0.95, 15.0)
		R27Props3D.add_3d_lantern(fg, mats, tname + "_Candle", Vector3(-tw * 0.22, 0.80, 0.0), 0.30, 0.38, 1.35, true)


static func add_counter(
	b: Dictionary, mats: R29Materials, cname: String, local_base: Vector3,
	length: float, depth: float, height: float, yaw_deg: float = 0.0, tex_key: String = "wood_oak_furniture"
) -> void:
	var int_root := b["interior_root"] as Node3D
	var solid_body := b["persistent_solid_body"] as StaticBody3D
	var fg := Node3D.new()
	fg.name = cname
	fg.position = local_base
	fg.rotation_degrees.y = yaw_deg
	int_root.add_child(fg)

	var body_h := maxf(0.30, height - 0.09)
	_add_vis_box(fg, mats, "CounterBody", Vector3(0.0, body_h * 0.5, 0.0), Vector3(length, body_h, depth), "tavern_wood_wainscot", 2.5, Color.WHITE, 0.0, true)
	_add_vis_box(fg, mats, "CounterTop", Vector3(0.0, body_h + 0.045, 0.0), Vector3(length + 0.14, 0.09, depth + 0.14), tex_key, 2.5, Color.WHITE, 0.0, true)
	var basis_y := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	_add_col_shape(solid_body, cname + "_Col", local_base + basis_y * Vector3(0.0, height * 0.5, 0.0), Vector3(length + 0.14, height, depth + 0.14), Vector3(0.0, yaw_deg, 0.0))


static func add_bookshelf(
	b: Dictionary, mats: R29Materials, sname: String, local_base: Vector3,
	width: float, height: float, yaw_deg: float = 0.0
) -> void:
	var int_root := b["interior_root"] as Node3D
	var solid_body := b["persistent_solid_body"] as StaticBody3D
	var fg := Node3D.new()
	fg.name = sname
	fg.position = local_base
	fg.rotation_degrees.y = yaw_deg
	int_root.add_child(fg)

	var depth := 0.52
	_add_vis_box(fg, mats, "CaseFrame", Vector3(0.0, height * 0.5, -0.06), Vector3(width, height, depth - 0.12), "wood_oak_furniture", 2.2, Color.WHITE, 0.0, true)
	_add_vis_box(fg, mats, "Cornice", Vector3(0.0, height + 0.09, 0.0), Vector3(width + 0.12, 0.12, depth + 0.08), "timber_beam_dark", 2.0, Color.WHITE, 0.0, true)
	R27Props3D.add_3d_bookshelf_books(fg, mats, "Books3D", Vector3(0.0, height * 0.5 - 0.10, depth * 0.5 - 0.12), maxf(0.6, width - 0.14), maxf(0.6, height - 0.56), 0.0)
	var basis_y := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	_add_col_shape(solid_body, sname + "_Col", local_base + basis_y * Vector3(0.0, (height + 0.15) * 0.5, 0.0), Vector3(width + 0.08, height + 0.15, depth + 0.06), Vector3(0.0, yaw_deg, 0.0))


static func add_bed(
	b: Dictionary, mats: R29Materials, bname: String, local_base: Vector3,
	yaw_deg: float = 0.0, quilt_tint: Color = Color.WHITE
) -> void:
	var int_root := b["interior_root"] as Node3D
	var solid_body := b["persistent_solid_body"] as StaticBody3D
	var fg := Node3D.new()
	fg.name = bname
	fg.position = local_base
	fg.rotation_degrees.y = yaw_deg
	int_root.add_child(fg)

	# Headboard at local -Z, bed stretches toward +Z (1.32m wide x 2.05m long)
	_add_vis_box(fg, mats, "BedFrame", Vector3(0.0, 0.21, 0.06), Vector3(1.32, 0.42, 1.94), "wood_oak_furniture", 2.0, Color.WHITE, 0.0, true)
	_add_vis_box(fg, mats, "Headboard", Vector3(0.0, 0.62, -0.97), Vector3(1.38, 1.24, 0.12), "timber_beam_dark", 2.0, Color.WHITE, 0.0, true)
	_add_vis_box(fg, mats, "Quilt", Vector3(0.0, 0.49, 0.24), Vector3(1.24, 0.14, 1.50), "bed_quilt_plaid", 1.8, quilt_tint, 0.0, true)
	_add_vis_box(fg, mats, "Pillow", Vector3(0.0, 0.50, -0.68), Vector3(0.96, 0.16, 0.34), "plaster_timber_cream", 1.0, Color(1.02, 1.00, 0.96), 0.0, true)

	var basis_y := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	_add_col_shape(solid_body, bname + "_BaseCol", local_base + basis_y * Vector3(0.0, 0.30, 0.06), Vector3(1.32, 0.60, 1.94), Vector3(0.0, yaw_deg, 0.0))
	_add_col_shape(solid_body, bname + "_HeadCol", local_base + basis_y * Vector3(0.0, 0.62, -0.97), Vector3(1.38, 1.24, 0.14), Vector3(0.0, yaw_deg, 0.0))


static func add_hearth_fireplace(
	b: Dictionary, mats: R29Materials, hname: String, local_base: Vector3,
	yaw_deg: float = 0.0, scale_f: float = 1.0
) -> OmniLight3D:
	var int_root := b["interior_root"] as Node3D
	var solid_body := b["persistent_solid_body"] as StaticBody3D
	var fg := Node3D.new()
	fg.name = hname
	fg.position = local_base
	fg.rotation_degrees.y = yaw_deg
	int_root.add_child(fg)

	var s := maxf(0.65, scale_f)
	var basis_y := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	# Hearth opens toward +Z in local frame; piers and backwall sit cleanly on top of Apron (y >= 0.14)
	_add_vis_box(fg, mats, "Apron", Vector3(0.0, 0.07, 0.25 * s), Vector3(2.20 * s, 0.14, 1.65 * s), "stone_foundation", 2.5, Color.WHITE, 0.0, true)
	var box_h := 2.10 * s - 0.14
	_add_vis_box(fg, mats, "BackWall", Vector3(0.0, 0.14 + box_h * 0.5, -0.35 * s), Vector3(2.10 * s, box_h, 0.42 * s), "hearth_brick_stone", 2.5, Color.WHITE, 0.0, true)
	for sgn: float in [-1.0, 1.0]:
		_add_vis_box(fg, mats, "Pier_%d" % int(sgn), Vector3(sgn * 0.80 * s, 0.14 + box_h * 0.5, 0.30 * s), Vector3(0.50 * s, box_h, 0.88 * s), "hearth_brick_stone", 2.5, Color.WHITE, 0.0, true)
	_add_vis_box(fg, mats, "Mantel", Vector3(0.0, 2.22 * s, 0.24 * s), Vector3(2.36 * s, 0.24 * s, 1.15 * s), "timber_beam_dark", 2.2, Color.WHITE, 0.0, true)
	var hood_h := maxf(1.20, float(b.get("wall_h", 4.4)) - 2.34 * s)
	_add_vis_box(fg, mats, "ChimneyHood", Vector3(0.0, 2.34 * s + hood_h * 0.5, -0.05 * s), Vector3(1.65 * s, hood_h, 0.85 * s), "hearth_brick_stone", 3.0, Color.WHITE, 0.0, true)

	R27Props3D.add_3d_hearth_fire(fg, mats, "HearthFire3D", Vector3(0.0, 0.14, 0.25 * s), s, 0.0)
	_add_col_shape(solid_body, hname + "_Col", local_base + basis_y * Vector3(0.0, 1.50 * s, 0.18 * s), Vector3(2.20 * s, 3.00 * s, 1.50 * s), Vector3(0.0, yaw_deg, 0.0))
	_add_col_shape(solid_body, hname + "_HoodCol", local_base + basis_y * Vector3(0.0, 2.34 * s + hood_h * 0.5, -0.05 * s), Vector3(1.65 * s, hood_h, 0.85 * s), Vector3(0.0, yaw_deg, 0.0))

	var hl := OmniLight3D.new()
	hl.name = hname + "_Omni"
	hl.position = Vector3(0.0, 1.15 * s, 1.05 * s)
	hl.light_color = Color("#FF8C36")
	hl.light_energy = 3.2
	hl.omni_range = 11.0
	hl.omni_attenuation = 1.22
	hl.shadow_enabled = false
	fg.add_child(hl)
	(b["flicker_lights"] as Array).append({"light": hl, "base": 3.2, "phase": local_base.x * 0.7 + local_base.z * 0.5})
	return hl


static func add_indoor_chandelier(
	b: Dictionary, mats: R29Materials, lname: String, local_pos: Vector3,
	energy: float = 2.4, range_m: float = 11.0
) -> OmniLight3D:
	var int_root := b["interior_root"] as Node3D
	var drop_h := clampf(local_pos.y - 2.85, 0.55, 1.35)
	var rad_m := clampf(minf(float(b["width"]), float(b["depth"])) * 0.13, 0.75, 1.30)
	var ch := R27Props3D.add_3d_wrought_chandelier(int_root, mats, lname, local_pos, drop_h, rad_m, true, energy, range_m, false)
	var ol := ch.get_node_or_null("ChandelierLight") as OmniLight3D
	if ol != null:
		(b["flicker_lights"] as Array).append({"light": ol, "base": energy, "phase": local_pos.x * 0.6 + local_pos.z * 0.8})
	return ol


static func add_barrel_cluster(
	b: Dictionary, mats: R29Materials, cname: String, local_base: Vector3,
	count: int = 3, yaw_deg: float = 0.0
) -> void:
	var int_root := b["interior_root"] as Node3D
	var solid_body := b["persistent_solid_body"] as StaticBody3D
	var fg := Node3D.new()
	fg.name = cname
	fg.position = local_base
	fg.rotation_degrees.y = yaw_deg
	int_root.add_child(fg)

	var offsets := [
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.84, 0.0, 0.16),
		Vector3(0.38, 0.0, -0.78),
		Vector3(-0.78, 0.0, -0.22),
		Vector3(0.42, 0.88, -0.26),
	]
	var basis_y := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var n := clampi(count, 1, offsets.size())
	for i in range(n):
		var off := offsets[i] as Vector3
		var bn := "Barrel_%d" % i
		_add_vis_box(fg, mats, bn + "_Body", off + Vector3(0.0, 0.45, 0.0), Vector3(0.68, 0.90, 0.68), "wood_oak_furniture", 1.5, Color(0.92, 0.84, 0.74), float(i * 22), true)
		_add_vis_box(fg, mats, bn + "_HoopLo", off + Vector3(0.0, 0.22, 0.0), Vector3(0.74, 0.08, 0.74), "curb_stone", 1.0, Color(0.32, 0.34, 0.38), float(i * 22), true)
		_add_vis_box(fg, mats, bn + "_HoopHi", off + Vector3(0.0, 0.72, 0.0), Vector3(0.74, 0.08, 0.74), "curb_stone", 1.0, Color(0.32, 0.34, 0.38), float(i * 22), true)
		_add_cyl_col_shape(solid_body, "%s_Col_%d" % [cname, i], local_base + basis_y * (off + Vector3(0.0, 0.45, 0.0)), 0.40, 0.90)


static func add_crate_stack(
	b: Dictionary, mats: R29Materials, cname: String, local_base: Vector3, yaw_deg: float = 0.0,
	tex_key: String = "market_fruit_crates", crate_tint: Color = Color.WHITE
) -> void:
	var int_root := b["interior_root"] as Node3D
	var solid_body := b["persistent_solid_body"] as StaticBody3D
	var fg := Node3D.new()
	fg.name = cname
	fg.position = local_base
	fg.rotation_degrees.y = yaw_deg
	int_root.add_child(fg)

	var basis_y := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var t0: String = "wood_oak_furniture" if tex_key == "market_fruit_crates" else tex_key
	var t2: String = "harbor_wood_pier" if tex_key == "market_fruit_crates" else tex_key
	var crates := [
		[Vector3(-0.36, 0.36, 0.0), Vector3(0.72, 0.72, 0.72), 4.0, t0],
		[Vector3(0.42, 0.34, 0.14), Vector3(0.68, 0.68, 0.68), -8.0, tex_key],
		[Vector3(-0.04, 1.02, 0.06), Vector3(0.60, 0.60, 0.60), 14.0, t2],
	]
	for i in range(crates.size()):
		var ca := crates[i] as Array
		var pos := ca[0] as Vector3
		var sz := ca[1] as Vector3
		var cy := float(ca[2])
		_add_vis_box(fg, mats, "Crate_%d" % i, pos, sz, str(ca[3]), 1.6, crate_tint, cy, true)
		_add_col_shape(solid_body, "%s_Col_%d" % [cname, i], local_base + basis_y * pos, sz, Vector3(0.0, yaw_deg + cy, 0.0))


static func add_rug(
	b: Dictionary, mats: R29Materials, rname: String, local_base: Vector3,
	size_xz: Vector2, yaw_deg: float = 0.0, tint: Color = Color(0.76, 0.24, 0.20)
) -> void:
	# 5-face woven carpet rising to local_base.y + 0.035m (strictly >= 0.03m above floor top,
	# NO bottom face at y=0.0 so zero coplanar Z-fight or floor intersection!).
	var int_root := b["interior_root"] as Node3D
	var hx := maxf(0.30, size_xz.x * 0.5)
	var hz := maxf(0.30, size_xz.y * 0.5)
	var top_y := 0.035
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var u := size_xz.x / 2.4
	var v := size_xz.y / 2.4
	var t00 := Vector3(-hx, top_y, -hz)
	var t10 := Vector3(hx, top_y, -hz)
	var t11 := Vector3(hx, top_y, hz)
	var t01 := Vector3(-hx, top_y, hz)
	var b00 := Vector3(-hx, 0.0, -hz)
	var b10 := Vector3(hx, 0.0, -hz)
	var b11 := Vector3(hx, 0.0, hz)
	var b01 := Vector3(-hx, 0.0, hz)
	_emit_quad(st, t00, t10, t11, t01, Vector3.UP, Vector2(0, 0), Vector2(u, 0), Vector2(u, v), Vector2(0, v))
	_emit_quad(st, b01, t01, t11, b11, Vector3(0, 0, 1), Vector2(0, 0.05), Vector2(0, 0), Vector2(u, 0), Vector2(u, 0.05))
	_emit_quad(st, b10, t10, t00, b00, Vector3(0, 0, -1), Vector2(0, 0.05), Vector2(0, 0), Vector2(u, 0), Vector2(u, 0.05))
	_emit_quad(st, b11, t11, t10, b10, Vector3(1, 0, 0), Vector2(0, 0.05), Vector2(0, 0), Vector2(v, 0), Vector2(v, 0.05))
	_emit_quad(st, b00, t00, t01, b01, Vector3(-1, 0, 0), Vector2(0, 0.05), Vector2(0, 0), Vector2(v, 0), Vector2(v, 0.05))
	st.generate_tangents()
	var mesh := st.commit()
	var mat := mats.get_world_mat("rug_crimson_gold", Vector2.ONE, tint, false, false)
	if mesh != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, mat)

	var mi := MeshInstance3D.new()
	mi.name = rname
	mi.mesh = mesh
	mi.position = local_base
	mi.rotation_degrees.y = yaw_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	int_root.add_child(mi)
	mats._register_mesh_for_batch(mi, true)


static func add_interior_stair(
	b: Dictionary, mats: R29Materials, sname: String,
	local_start: Vector3, local_end: Vector3, width: float, steps: int = 12
) -> void:
	var int_root := b["interior_root"] as Node3D
	var walk_body := b["persistent_walk_body"] as StaticBody3D
	var rail_body := b["persistent_rail_body"] as StaticBody3D

	mats.add_stair_flight(int_root, sname, local_start, local_end, width, steps, "wood_oak_furniture", "tavern_wood_wainscot", 2.0, false, true)

	var delta := local_end - local_start
	var rise := delta.y
	var horiz := Vector2(delta.x, delta.z)
	var run := maxf(0.25, horiz.length())
	var fwd := Vector3(horiz.x, 0.0, horiz.y).normalized()
	var yaw_rad := atan2(-fwd.x, -fwd.z)
	var pitch := atan2(rise, run)
	var slope_len := sqrt(run * run + rise * rise)
	var stair_basis := Basis(Vector3.UP, yaw_rad) * Basis(Vector3.RIGHT, pitch)

	var ramp_thick := 0.28
	var ramp_n := Vector3(0.0, cos(pitch), sin(pitch))
	var ramp_local := Vector3(0.0, rise * 0.5, -run * 0.5) - ramp_n * (ramp_thick * 0.5 - 0.03)
	var r_cs := CollisionShape3D.new()
	r_cs.name = sname + "_RampCol"
	var r_bx := BoxShape3D.new()
	r_bx.size = Vector3(width, ramp_thick, slope_len + 0.16)
	r_cs.shape = r_bx
	r_cs.transform = Transform3D(stair_basis, local_start + Basis(Vector3.UP, yaw_rad) * ramp_local)
	walk_body.add_child(r_cs)

	# Side handrails & guardrail colliders
	for sgn: float in [-1.0, 1.0]:
		var sx := sgn * (width * 0.5 + 0.07)
		var rail_local := Vector3(sx, rise * 0.5 + 0.92, -run * 0.5)
		var rail_mi := MeshInstance3D.new()
		rail_mi.name = "%s_Handrail_%d" % [sname, int(sgn)]
		rail_mi.mesh = mats.make_box_mesh(Vector3(0.10, 0.10, slope_len + 0.16), "timber_beam_dark", 2.0)
		rail_mi.transform = Transform3D(stair_basis, local_start + Basis(Vector3.UP, yaw_rad) * rail_local)
		rail_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		int_root.add_child(rail_mi)
		mats._register_mesh_for_batch(rail_mi, true)

		for pi in range(4):
			var pt := float(pi) / 3.0
			var p_pos := local_start + Basis(Vector3.UP, yaw_rad) * Vector3(sx, pt * rise + 0.46, -pt * run)
			_add_vis_box(int_root, mats, "%s_Post_%d_%d" % [sname, int(sgn), pi], p_pos, Vector3(0.10, 0.92, 0.10), "timber_beam_dark", 1.2, Color.WHITE, rad_to_deg(yaw_rad), true)

		var g_cs := CollisionShape3D.new()
		g_cs.name = "%s_RailCol_%d" % [sname, int(sgn)]
		var g_bx := BoxShape3D.new()
		g_bx.size = Vector3(0.16, 1.15, slope_len)
		g_cs.shape = g_bx
		g_cs.transform = Transform3D(stair_basis, local_start + Basis(Vector3.UP, yaw_rad) * Vector3(sx, rise * 0.5 + 0.56, -run * 0.5))
		rail_body.add_child(g_cs)


# ---------------------------------------------------------------------------
# Zero-Z-Fight R29 Hanging Signs, Pennant Banners & Heraldic Wall Shields
# ---------------------------------------------------------------------------
static func add_shop_sign(
	parent: Node3D,
	mats: R29Materials,
	s_name: String,
	base_pos: Vector3,
	sign_type: String,
	width_m: float = 1.15,
	height_m: float = 0.95,
	yaw_deg: float = 0.0,
	static_batch: bool = true
) -> Node3D:
	var g := Node3D.new()
	g.name = s_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	if not static_batch:
		mats.mark_no_batch(g)

	var iron := Color(0.28, 0.28, 0.30)
	var brass := Color(1.22, 0.98, 0.48)
	var board_h := height_m * 0.72
	var board_y := height_m * 0.42
	var cut := not static_batch

	_add_vis_box(g, mats, "IronBracket", Vector3(0.0, height_m * 0.92, 0.0), Vector3(width_m + 0.18, 0.07, 0.07), "timber_beam_dark", 1.0, iron, 0.0, static_batch, cut)
	var ch_top := height_m * 0.92 - 0.035
	var ch_bot := board_y + board_h * 0.5
	var ch_h := maxf(0.04, ch_top - ch_bot)
	for sgn: float in [-1.0, 1.0]:
		_add_vis_box(g, mats, "Chain_%d" % int(sgn), Vector3(sgn * width_m * 0.36, (ch_top + ch_bot) * 0.5, 0.0), Vector3(0.04, ch_h, 0.04), "stone_foundation", 0.6, iron, 0.0, static_batch, cut)

	# Frame depth 0.08 vs BoardFace depth 0.15 -> 0.035m proud on both front & back
	_add_vis_box(g, mats, "BoardFrame", Vector3(0.0, board_y, 0.0), Vector3(width_m, board_h, 0.08), "timber_beam_dark", 1.2, Color.WHITE, 0.0, static_batch, cut)
	_add_vis_box(g, mats, "BoardFace", Vector3(0.0, board_y, 0.0), Vector3(width_m - 0.16, board_h - 0.16, 0.15), "plaster_timber_cream", 1.2, Color(1.04, 0.98, 0.88), 0.0, static_batch, cut, 0.16)

	# Raised 3D icon layers >= 0.0375m proud of BoardFace (depth >= 0.23m)
	if sign_type == "forge":
		_add_vis_box(g, mats, "AnvilBase", Vector3(0.0, board_y - 0.12, 0.0), Vector3(width_m * 0.40, 0.13, 0.23), "stone_foundation", 0.8, Color(0.45, 0.48, 0.54), 0.0, static_batch, cut)
		var blade := _add_vis_box(g, mats, "SwordBlade", Vector3(0.04, board_y + 0.09, 0.0), Vector3(width_m * 0.52, 0.08, 0.23), "curb_stone", 0.8, Color(0.95, 0.98, 1.05), 0.0, static_batch, cut)
		blade.rotation_degrees.z = 26.0
		var guard := _add_vis_box(g, mats, "SwordGuard", Vector3(-0.14, board_y + 0.01, 0.0), Vector3(0.06, 0.20, 0.31), "wood_oak_furniture", 0.6, brass, 0.0, static_batch, cut)
		guard.rotation_degrees.z = 26.0
	elif sign_type == "bakery":
		var loaf := _add_vis_box(g, mats, "BreadLoaf", Vector3(0.0, board_y - 0.05, 0.0), Vector3(width_m * 0.42, 0.14, 0.23), "plaster_warm_ochre", 0.8, Color(1.10, 0.82, 0.36), 0.0, static_batch, cut)
		loaf.rotation_degrees.z = 10.0
		var stalk := _add_vis_box(g, mats, "WheatStalk", Vector3(0.0, board_y + 0.13, 0.0), Vector3(width_m * 0.46, 0.06, 0.24), "grass_terrace_wheat", 0.8, Color(1.16, 0.96, 0.44), 0.0, static_batch, cut)
		stalk.rotation_degrees.z = -12.0
	elif sign_type == "alchemy":
		var bulb := _add_vis_box(g, mats, "PotionBulb", Vector3(0.0, board_y - 0.08, 0.0), Vector3(0.21, 0.21, 0.23), "plaster_sage_trim", 0.7, Color(0.42, 1.04, 0.72), 0.0, static_batch, cut, 0.45)
		bulb.rotation_degrees.z = 45.0
		_add_vis_box(g, mats, "PotionNeck", Vector3(0.0, board_y + 0.14, 0.0), Vector3(0.09, 0.11, 0.23), "plaster_timber_cream", 0.6, Color(0.86, 0.98, 0.94), 0.0, static_batch, cut)
	else:
		_add_vis_box(g, mats, "MugIcon", Vector3(0.0, board_y - 0.04, 0.0), Vector3(0.25, 0.28, 0.23), "wood_oak_furniture", 0.8, brass, 0.0, static_batch, cut)
		_add_vis_box(g, mats, "MugFoam", Vector3(0.0, board_y + 0.145, 0.0), Vector3(0.29, 0.09, 0.31), "plaster_timber_cream", 0.5, Color(1.06, 1.02, 0.94), 0.0, static_batch, cut)
	return g


static func add_pennant_banner(
	parent: Node3D,
	mats: R29Materials,
	b_name: String,
	base_pos: Vector3,
	width_m: float = 0.78,
	height_m: float = 1.35,
	yaw_deg: float = 0.0,
	color_style: String = "crimson_gold",
	static_batch: bool = true
) -> Node3D:
	var g := Node3D.new()
	g.name = b_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	if not static_batch:
		mats.mark_no_batch(g)

	var tex_k := "awning_red_cream"
	var cloth_tint := Color(1.02, 0.94, 0.88)
	var trim_tint := Color(1.24, 1.00, 0.48)
	if color_style == "chapel_blue":
		tex_k = "awning_blue_cream"
		cloth_tint = Color(0.96, 1.02, 1.10)
	elif color_style == "teal_festival":
		tex_k = "awning_teal_gold"
		cloth_tint = Color(0.98, 1.00, 0.96)

	var cut := not static_batch
	var bar_y := height_m - 0.05
	_add_vis_box(g, mats, "Crossbar", Vector3(0.0, bar_y, 0.0), Vector3(width_m + 0.12, 0.07, 0.07), "timber_beam_dark", 1.0, Color.WHITE, 0.0, static_batch, cut)
	for sgn: float in [-1.0, 1.0]:
		_add_vis_box(g, mats, "Finial_%d" % int(sgn), Vector3(sgn * (width_m * 0.5 + 0.105), bar_y, 0.0), Vector3(0.09, 0.11, 0.11), "wood_oak_furniture", 0.6, trim_tint, 0.0, static_batch, cut)

	var upper_h := height_m * 0.62
	var upper_top := bar_y - 0.035
	var upper_bot := upper_top - upper_h
	var tail_top := maxf(0.08, upper_bot - 0.04)
	_add_vis_box(g, mats, "ClothMain", Vector3(0.0, (upper_top + upper_bot) * 0.5, 0.0), Vector3(width_m, upper_h, 0.04), tex_k, 1.5, cloth_tint, 0.0, static_batch, cut)
	_add_vis_box(g, mats, "ClothTail", Vector3(0.0, tail_top * 0.5, 0.0), Vector3(width_m * 0.62, tail_top, 0.04), tex_k, 1.5, cloth_tint, 0.0, static_batch, cut)
	_add_vis_box(g, mats, "GoldBand", Vector3(0.0, (upper_bot + tail_top) * 0.5, 0.0), Vector3(width_m + 0.06, 0.09, 0.12), "wood_oak_furniture", 0.6, trim_tint, 0.0, static_batch, cut)
	var crest := _add_vis_box(g, mats, "CrestDiamond", Vector3(0.0, upper_bot + upper_h * 0.54, 0.0), Vector3(width_m * 0.25, width_m * 0.25, 0.12), "wood_oak_furniture", 0.5, trim_tint, 0.0, static_batch, cut)
	crest.rotation_degrees.z = 45.0
	return g


static func add_chapel_banner(
	parent: Node3D,
	mats: R29Materials,
	b_name: String,
	base_pos: Vector3,
	width_m: float = 0.78,
	height_m: float = 1.85,
	yaw_deg: float = 0.0,
	static_batch: bool = true
) -> Node3D:
	return add_pennant_banner(parent, mats, b_name, base_pos, width_m, height_m, yaw_deg, "chapel_blue", static_batch)


static func add_wall_shield(
	parent: Node3D,
	mats: R29Materials,
	w_name: String,
	base_pos: Vector3,
	width_m: float = 1.05,
	height_m: float = 1.22,
	yaw_deg: float = 0.0
) -> Node3D:
	var g := Node3D.new()
	g.name = w_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)

	var cy := height_m * 0.5
	var steel := Color(0.86, 0.90, 0.96)
	var brass := Color(1.22, 0.98, 0.46)

	# Crossed broadswords separated by 0.04m in Z so blades never coplanar-overlap
	for sgn: float in [-1.0, 1.0]:
		var bz := -0.055 if sgn < 0.0 else -0.015
		var blade := _add_vis_box(g, mats, "SwordBlade_%d" % int(sgn), Vector3(0.0, cy, bz), Vector3(0.09, height_m * 1.15, 0.036), "curb_stone", 0.8, steel, 0.0, true)
		blade.rotation_degrees.z = sgn * 36.0
		var guard := _add_vis_box(g, mats, "SwordGuard_%d" % int(sgn), Vector3(-sgn * 0.24, cy + 0.32, bz), Vector3(0.28, 0.06, 0.115), "wood_oak_furniture", 0.5, brass, 0.0, true)
		guard.rotation_degrees.z = sgn * 36.0

	# Single unified 5-sided kite shield prism spanning z in [+0.04, +0.13] (zero internal overlap!)
	var hw := width_m * 0.34
	var y_top := cy + height_m * 0.35
	var y_mid := cy - height_m * 0.05
	var y_tip := cy - height_m * 0.44
	var zf := 0.13
	var zb := 0.04
	var pts: Array[Vector2] = [
		Vector2(-hw, y_top),
		Vector2(hw, y_top),
		Vector2(hw * 0.86, y_mid),
		Vector2(0.0, y_tip),
		Vector2(-hw * 0.86, y_mid),
	]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cf := Vector3(0.0, cy, zf)
	var cb := Vector3(0.0, cy, zb)
	for i in range(pts.size()):
		var p0 := pts[i] as Vector2
		var p1 := pts[(i + 1) % pts.size()] as Vector2
		_emit_tri(st, cf, Vector3(p0.x, p0.y, zf), Vector3(p1.x, p1.y, zf), Vector3(0, 0, 1), Vector2(0.5, 0.5), Vector2(p0.x + 0.5, p0.y), Vector2(p1.x + 0.5, p1.y))
		_emit_tri(st, cb, Vector3(p1.x, p1.y, zb), Vector3(p0.x, p0.y, zb), Vector3(0, 0, -1), Vector2(0.5, 0.5), Vector2(p1.x + 0.5, p1.y), Vector2(p0.x + 0.5, p0.y))
		var edge_n := Vector3(p0.y - p1.y, p1.x - p0.x, 0.0).normalized()
		_emit_quad(st, Vector3(p0.x, p0.y, zb), Vector3(p1.x, p1.y, zb), Vector3(p1.x, p1.y, zf), Vector3(p0.x, p0.y, zf), edge_n, Vector2(0, 0), Vector2(0.4, 0), Vector2(0.4, 0.1), Vector2(0, 0.1))
	st.generate_tangents()
	var smesh := st.commit()
	if smesh != null and smesh.get_surface_count() > 0:
		smesh.surface_set_material(0, mats.get_world_mat("roof_slate_blue", Vector2.ONE, Color(0.84, 0.92, 1.05), false, false))
	var smi := MeshInstance3D.new()
	smi.name = "ShieldBody"
	smi.mesh = smesh
	smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	smi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	g.add_child(smi)
	mats._register_mesh_for_batch(smi, true)

	_add_vis_box(g, mats, "ShieldBoss", Vector3(0.0, cy + 0.04, 0.17), Vector3(0.16, 0.16, 0.08), "wood_oak_furniture", 0.6, brass, 0.0, true)
	return g


# ---------------------------------------------------------------------------
# Per-Frame Automatic Doors, Building-Local Cutaway & Camera Reveal
# ---------------------------------------------------------------------------
static func _apply_reveal(grp: Node3D, blend: float, slide_offset: Vector3) -> void:
	if grp == null or not is_instance_valid(grp):
		return
	var t := clampf(blend, 0.0, 1.0)
	var ease := t * t * (3.0 - 2.0 * t)
	grp.position = slide_offset * ease
	grp.visible = t < 0.99


static func update_building_state(
	b: Dictionary, player_pos: Vector3, party_pos: Array[Vector3], cam_pos: Vector3, dt: float
) -> Dictionary:
	var wtl := b["world_to_local"] as Callable
	var p_loc := wtl.call(player_pos) as Vector3
	var cam_loc := wtl.call(cam_pos) as Vector3

	var W := float(b["width"])
	var D := float(b["depth"])
	var wall_h := float(b["wall_h"])
	var roof_h := float(b["roof_h"])
	var has_2f := bool(b["has_second_floor"])
	var floor_2f_y := float(b["floor_2f_y"])

	var step_dt := clampf(dt, 0.0, 0.1)
	var flicker_list := b["flicker_lights"] as Array
	var anim_t := float(b.get("anim_t", 0.0)) + step_dt
	b["anim_t"] = anim_t
	for fl in flicker_list:
		var fld := fl as Dictionary
		var ol := fld["light"] as OmniLight3D
		if ol != null and is_instance_valid(ol):
			ol.light_energy = float(fld["base"]) * (0.95 + 0.05 * sin(anim_t * 5.2 + float(fld["phase"])))

	# Automatic swinging double doors
	var all_party: Array[Vector3] = [player_pos]
	for pp in party_pos:
		all_party.append(pp)

	var any_near_door := false
	for d_raw in b["doors"]:
		var d := d_raw as Dictionary
		var dpos := d["world_pos"] as Vector3
		var is_open := bool(d["is_open"])
		var trig := DOOR_RELEASE_DIST if is_open else DOOR_TRIGGER_DIST
		var near := false
		for p in all_party:
			if absf(p.y - dpos.y) <= 2.40 and Vector2(p.x - dpos.x, p.z - dpos.z).length() <= trig:
				near = true
				break
		if near:
			any_near_door = true
		d["is_open"] = near

		var ratio := float(d["open_ratio"])
		if dt >= 0.45:
			ratio = 1.0 if near else 0.0
		else:
			var rate := step_dt / (DOOR_OPEN_SEC if near else DOOR_CLOSE_SEC)
			ratio = move_toward(ratio, 1.0 if near else 0.0, rate)
		d["open_ratio"] = ratio

		var ease := ratio * ratio * (3.0 - 2.0 * ratio)
		var open_rad := deg_to_rad(92.0) * ease * float(d["swing_sign"])
		var piv_l := d["piv_l"] as Node3D
		var piv_r := d["piv_r"] as Node3D
		if piv_l != null:
			piv_l.rotation.y = open_rad
		if piv_r != null:
			piv_r.rotation.y = -open_rad
		var cbody := d["closed_body"] as StaticBody3D
		if cbody != null:
			cbody.collision_layer = LAYER_SOLID if ratio < 0.15 else 0

	# Interior containment check in building-local space with 0.35m hysteresis
	var hw := W * 0.5 - 0.12
	var hd := D * 0.5 - 0.12
	var valid_y := p_loc.y >= -0.50 and p_loc.y <= (wall_h + roof_h)
	var was_in := bool(b["in_building"])
	var in_b := false
	if was_in:
		in_b = absf(p_loc.x) <= (hw + HYST_XZ) and absf(p_loc.z) <= (hd + HYST_XZ) and valid_y
	else:
		in_b = absf(p_loc.x) <= hw and absf(p_loc.z) <= hd and valid_y
	b["in_building"] = in_b

	var floor_idx := int(b["floor_idx"])
	if has_2f:
		if floor_idx == 0 and p_loc.y >= (floor_2f_y - 0.65):
			floor_idx = 1
		elif floor_idx == 1 and p_loc.y <= (floor_2f_y - 1.15):
			floor_idx = 0
	else:
		floor_idx = 0
	b["floor_idx"] = floor_idx

	# Determine which 1-2 walls lie between camera and building center in local space
	var cam_xz := Vector2(cam_loc.x, cam_loc.z)
	var cam_dir := cam_xz.normalized() if cam_xz.length() > 0.01 else Vector2(0.0, 1.0)
	var hide_flags := b["wall_hide_flags"] as Dictionary
	var dots := {
		"front": cam_dir.y,
		"back": -cam_dir.y,
		"right": cam_dir.x,
		"left": -cam_dir.x,
	}
	for side_k in ["front", "back", "left", "right"]:
		var dval := float(dots[side_k])
		if bool(hide_flags[side_k]):
			hide_flags[side_k] = dval > 0.16
		else:
			hide_flags[side_k] = dval > 0.28

	var wall_blends := b["wall_blends"] as Dictionary
	var targets := {
		"front": 1.0 if (in_b and bool(hide_flags["front"])) else 0.0,
		"back": 1.0 if (in_b and bool(hide_flags["back"])) else 0.0,
		"left": 1.0 if (in_b and bool(hide_flags["left"])) else 0.0,
		"right": 1.0 if (in_b and bool(hide_flags["right"])) else 0.0,
		"roof": 1.0 if in_b else 0.0,
	}

	var indoor_target := 1.0 if in_b else 0.0
	var indoor_blend := float(b["indoor_blend"])
	if dt >= 0.45:
		for k in targets.keys():
			wall_blends[k] = float(targets[k])
		indoor_blend = indoor_target
	else:
		var rstep := step_dt / REVEAL_SLIDE_SEC
		for k in targets.keys():
			wall_blends[k] = move_toward(float(wall_blends[k]), float(targets[k]), rstep)
		indoor_blend = move_toward(indoor_blend, indoor_target, rstep)
	b["indoor_blend"] = indoor_blend

	var wg := b["wall_groups"] as Dictionary
	_apply_reveal(wg["roof"] as Node3D, float(wall_blends["roof"]), Vector3(0.0, roof_h + 2.8, 0.0))
	_apply_reveal(wg["front"] as Node3D, float(wall_blends["front"]), Vector3(0.0, -wall_h - 1.2, 0.0))
	_apply_reveal(wg["back"] as Node3D, float(wall_blends["back"]), Vector3(0.0, -wall_h - 1.2, 0.0))
	_apply_reveal(wg["left"] as Node3D, float(wall_blends["left"]), Vector3(0.0, -wall_h - 1.2, 0.0))
	_apply_reveal(wg["right"] as Node3D, float(wall_blends["right"]), Vector3(0.0, -wall_h - 1.2, 0.0))

	var cam_blocker_body := b["cam_blocker_body"] as StaticBody3D
	if cam_blocker_body != null:
		cam_blocker_body.collision_layer = 0 if (in_b or any_near_door) else LAYER_CAMERA_WALL

	var room_title := str(b["name_zh"])
	if in_b and has_2f:
		room_title += (" · 2F 环廊" if floor_idx == 1 else " · 1F 大厅")

	return {
		"in_seamless_interior": in_b,
		"building_id": str(b["id"]),
		"room_title": room_title if in_b else "",
		"floor_idx": floor_idx,
		"recommended_cam_dist": float(b["cam_dist"]),
		"recommended_cam_pitch": float(b["cam_pitch_deg"]),
		"recommended_cam_fov": float(b["cam_fov"]),
		"indoor_blend": indoor_blend,
		"any_near_door": any_near_door,
		"active_cam_blocker_rid": cam_blocker_body.get_rid() if (cam_blocker_body != null and cam_blocker_body.collision_layer != 0) else RID(),
	}
