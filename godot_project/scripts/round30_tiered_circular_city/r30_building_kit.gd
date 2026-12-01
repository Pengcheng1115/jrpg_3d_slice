extends RefCounted
class_name R30BuildingKit

## Round 30 Modular Arbitrarily-Rotated Grand Hall & True-3D-Door Building Kit.
## - Front entrance ALWAYS on local +Z (z = +depth * 0.5), oriented via face_target_xz or yaw_deg.
## - Building floor sits at world Y = center.y + FLOOR_PLINTH_Y (+0.12m) so interior floors
##   never Z-fight coplanarly with exterior circular ground slabs.
## - ZERO tiled flat door textures anywhere! All doors (buildings + static landmark doors)
##   are handcrafted multi-part 3D double-leaf architectural doors (`tavern`, `cathedral`,
##   `smithy`, `cottage`) with vertical oak plank grooves, raised stile/rail molding,
##   3 wrought-iron hinge straps with studs, brass pull rings, leaded glass window panes on
##   cottage doors, gothic pointed inlays on cathedral doors, riveted iron plates on smithy
##   doors, and a stepped 3D stone/timber portal arch + keystone surround.
## - Supports massive 18x14m to 24x18m halls, wide doorways (2.6..3.2m), tall ceilings
##   (5.6..8.8m), wider stone porch steps (porch_w = door_w + 1.8m), Belt2F_Beam strictly on
##   wall_groups, FoundationSkirt in y in [-0.36, -0.04], and >= 0.035m Z-fight clearance.

const R27Props3D: GDScript = preload("res://scripts/round27_nextgen/r27_prop_3d_library.gd")

const LAYER_WALKABLE: int = 1
const LAYER_SOLID: int = 2
const LAYER_GUARDRAIL: int = 32
const LAYER_CAMERA_WALL: int = 128

const WALL_T: float = 0.36
const WAINSCOT_H: float = 0.50
const CUTCAP_H: float = 0.06
const FLOOR_PLINTH_Y: float = 0.12
const FLOOR_SLAB_T: float = 0.09
const HYST_XZ: float = 0.35

const DOOR_TRIGGER_DIST: float = 2.95
const DOOR_RELEASE_DIST: float = 3.35
const DOOR_OPEN_SEC: float = 0.24
const DOOR_CLOSE_SEC: float = 0.32
const REVEAL_SLIDE_SEC: float = 0.22


static func _to_vec3(v: Variant, def_v: Vector3) -> Vector3:
	if v is Vector3:
		return v as Vector3
	if v is Array and (v as Array).size() >= 3:
		var a: Array = v as Array
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return def_v


static func _to_vec2(v: Variant, def_v: Vector2) -> Vector2:
	if v is Vector2:
		return v as Vector2
	if v is Array and (v as Array).size() >= 2:
		var a: Array = v as Array
		return Vector2(float(a[0]), float(a[1]))
	return def_v


static func _make_body(parent: Node3D, bname: String, layer_bits: int, mats: R30Materials) -> StaticBody3D:
	var sb: StaticBody3D = StaticBody3D.new()
	sb.name = bname
	sb.collision_layer = layer_bits
	sb.collision_mask = 0
	parent.add_child(sb)
	mats.mark_no_batch(sb)
	return sb


static func _add_col_shape(body: StaticBody3D, cname: String, local_center: Vector3, size: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.name = cname
	var bx: BoxShape3D = BoxShape3D.new()
	bx.size = Vector3(maxf(0.04, size.x), maxf(0.04, size.y), maxf(0.04, size.z))
	cs.shape = bx
	cs.position = local_center
	cs.rotation_degrees = rot_deg
	body.add_child(cs)


static func _add_cyl_col_shape(body: StaticBody3D, cname: String, local_center: Vector3, radius: float, height: float) -> void:
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.name = cname
	var cy: CylinderShape3D = CylinderShape3D.new()
	cy.radius = maxf(0.04, radius)
	cy.height = maxf(0.04, height)
	cs.shape = cy
	cs.position = local_center
	body.add_child(cs)


static func _add_vis_box(
	parent: Node3D,
	mats: R30Materials,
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
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = bname
	if cutaway_mat or emissive > 0.001:
		var m: ShaderMaterial = mats.get_cutaway_world_mat(tex_key, Vector2.ONE, tint, false, emissive) if cutaway_mat else mats.get_world_mat(tex_key, Vector2.ONE, tint, false, false, emissive)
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


static func _append_box_uv(st: SurfaceTool, center: Vector3, size: Vector3, tile_m: float, one_to_one: bool = false) -> void:
	var hx: float = maxf(0.002, size.x * 0.5)
	var hy: float = maxf(0.002, size.y * 0.5)
	var hz: float = maxf(0.002, size.z * 0.5)
	var st_m: float = maxf(0.15, tile_m)
	var ux: float = 1.0 if one_to_one else (size.x / st_m)
	var uy: float = 1.0 if one_to_one else (size.y / st_m)
	var uz: float = 1.0 if one_to_one else (size.z / st_m)

	var c: Array[Vector3] = [
		center + Vector3(-hx, -hy, -hz),
		center + Vector3( hx, -hy, -hz),
		center + Vector3( hx,  hy, -hz),
		center + Vector3(-hx,  hy, -hz),
		center + Vector3(-hx, -hy,  hz),
		center + Vector3( hx, -hy,  hz),
		center + Vector3( hx,  hy,  hz),
		center + Vector3(-hx,  hy,  hz),
	]
	_emit_quad(st, c[5], c[6], c[2], c[1], Vector3(1, 0, 0), Vector2(0.0, uy), Vector2(0.0, 0.0), Vector2(uz, 0.0), Vector2(uz, uy))
	_emit_quad(st, c[0], c[3], c[7], c[4], Vector3(-1, 0, 0), Vector2(0.0, uy), Vector2(0.0, 0.0), Vector2(uz, 0.0), Vector2(uz, uy))
	_emit_quad(st, c[3], c[2], c[6], c[7], Vector3(0, 1, 0), Vector2(0.0, 0.0), Vector2(ux, 0.0), Vector2(ux, uz), Vector2(0.0, uz))
	_emit_quad(st, c[4], c[5], c[1], c[0], Vector3(0, -1, 0), Vector2(0.0, 0.0), Vector2(ux, 0.0), Vector2(ux, uz), Vector2(0.0, uz))
	_emit_quad(st, c[4], c[7], c[6], c[5], Vector3(0, 0, 1), Vector2(0.0, uy), Vector2(0.0, 0.0), Vector2(ux, 0.0), Vector2(ux, uy))
	_emit_quad(st, c[1], c[2], c[3], c[0], Vector3(0, 0, -1), Vector2(0.0, uy), Vector2(0.0, 0.0), Vector2(ux, 0.0), Vector2(ux, uy))


static func _append_box_uv_rot90(st: SurfaceTool, center: Vector3, size: Vector3, tile_m: float, v_off: float = 0.0) -> void:
	var hx: float = maxf(0.002, size.x * 0.5)
	var hy: float = maxf(0.002, size.y * 0.5)
	var hz: float = maxf(0.002, size.z * 0.5)
	var st_m: float = maxf(0.15, tile_m)
	var ux: float = size.x / st_m
	var uy: float = size.y / st_m
	var uz: float = size.z / st_m

	var c: Array[Vector3] = [
		center + Vector3(-hx, -hy, -hz),
		center + Vector3( hx, -hy, -hz),
		center + Vector3( hx,  hy, -hz),
		center + Vector3(-hx,  hy, -hz),
		center + Vector3(-hx, -hy,  hz),
		center + Vector3( hx, -hy,  hz),
		center + Vector3( hx,  hy,  hz),
		center + Vector3(-hx,  hy,  hz),
	]
	# Rotate UV 90 deg on +Z / -Z faces so horizontal wood_planks_oak boards run vertically!
	_emit_quad(st, c[5], c[6], c[2], c[1], Vector3(1, 0, 0), Vector2(0.0, v_off), Vector2(uy, v_off), Vector2(uy, v_off + uz), Vector2(0.0, v_off + uz))
	_emit_quad(st, c[0], c[3], c[7], c[4], Vector3(-1, 0, 0), Vector2(0.0, v_off), Vector2(uy, v_off), Vector2(uy, v_off + uz), Vector2(0.0, v_off + uz))
	_emit_quad(st, c[3], c[2], c[6], c[7], Vector3(0, 1, 0), Vector2(0.0, 0.0), Vector2(ux, 0.0), Vector2(ux, uz), Vector2(0.0, uz))
	_emit_quad(st, c[4], c[5], c[1], c[0], Vector3(0, -1, 0), Vector2(0.0, 0.0), Vector2(ux, 0.0), Vector2(ux, uz), Vector2(0.0, uz))
	_emit_quad(st, c[4], c[7], c[6], c[5], Vector3(0, 0, 1), Vector2(0.0, v_off), Vector2(uy, v_off), Vector2(uy, v_off + ux), Vector2(0.0, v_off + ux))
	_emit_quad(st, c[1], c[2], c[3], c[0], Vector3(0, 0, -1), Vector2(0.0, v_off), Vector2(uy, v_off), Vector2(uy, v_off + ux), Vector2(0.0, v_off + ux))


static func _build_wall_upper_box(
	parent: Node3D,
	mats: R30Materials,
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
	has_2f: bool,
	floor_2f_y: float,
	s_min: float,
	wall_tex: String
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
	var split_y: float = clampf(floor_2f_y - 0.10, base_h + 0.5, wall_h - 0.5)
	var use_2f_split: bool = clean_border_band and has_2f and floor_2f_y > base_h + 0.8 and floor_2f_y < wall_h - 0.8

	var v_map: Callable = func(y_val: float, tier_lo: float, tier_hi: float) -> float:
		if clean_border_band:
			var t: float = clampf((y_val - tier_lo) / maxf(1.0, tier_hi - tier_lo), 0.0, 1.0)
			return lerpf(0.86, 0.14, t)
		return (wall_h - y_val) / tile_m

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var y_bands: Array = []
	if use_2f_split:
		if uy0 < split_y - 0.002:
			y_bands.append([uy0, minf(uy1, split_y), base_h, split_y])
		if uy1 > split_y + 0.002:
			y_bands.append([maxf(uy0, split_y), uy1, split_y, wall_h])
	else:
		y_bands.append([uy0, uy1, base_h, wall_h])

	for yb_v: Variant in y_bands:
		var yb: Array = yb_v as Array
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
			_emit_quad(st, b4, b7, b6, b5, Vector3(0, 0, 1), Vector2(u0, v_bot), Vector2(u0, v_top), Vector2(u1, v_top), Vector2(u1, v_bot))
			_emit_quad(st, b1, b2, b3, b0, Vector3(0, 0, -1), Vector2(u0, v_bot), Vector2(u0, v_top), Vector2(u1, v_top), Vector2(u1, v_bot))
			_emit_quad(st, b5, b6, b2, b1, Vector3(1, 0, 0), Vector2(0.15, v_bot), Vector2(0.15, v_top), Vector2(0.15 + uz, v_top), Vector2(0.15 + uz, v_bot))
			_emit_quad(st, b0, b3, b7, b4, Vector3(-1, 0, 0), Vector2(0.15, v_bot), Vector2(0.15, v_top), Vector2(0.15 + uz, v_top), Vector2(0.15 + uz, v_bot))
		else:
			_emit_quad(st, b5, b6, b2, b1, Vector3(1, 0, 0), Vector2(u1, v_bot), Vector2(u1, v_top), Vector2(u0, v_top), Vector2(u0, v_bot))
			_emit_quad(st, b0, b3, b7, b4, Vector3(-1, 0, 0), Vector2(u0, v_bot), Vector2(u0, v_top), Vector2(u1, v_top), Vector2(u1, v_bot))
			_emit_quad(st, b4, b7, b6, b5, Vector3(0, 0, 1), Vector2(0.15, v_bot), Vector2(0.15, v_top), Vector2(0.15 + uz, v_top), Vector2(0.15 + uz, v_bot))
			_emit_quad(st, b1, b2, b3, b0, Vector3(0, 0, -1), Vector2(0.15, v_bot), Vector2(0.15, v_top), Vector2(0.15 + uz, v_top), Vector2(0.15 + uz, v_bot))

	# Top & bottom horizontal reveal caps (clean interior UV strip so edges stay trim-free)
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
	_emit_quad(st, ct0, ct1, ct2, ct3, Vector3(0, 1, 0), Vector2(0.0, cv0), Vector2(size.x / tile_m, cv0), Vector2(size.x / tile_m, cv1), Vector2(0.0, cv1))
	_emit_quad(st, cb3, cb2, cb1, cb0, Vector3(0, -1, 0), Vector2(0.0, cv0), Vector2(size.x / tile_m, cv0), Vector2(size.x / tile_m, cv1), Vector2(0.0, cv1))

	var mi: MeshInstance3D = _commit_st_mesh(parent, mats, bname, st, wall_tex, Color.WHITE, false, true)
	mi.position = local_center
	return mi


static func _commit_st_mesh(
	parent: Node3D,
	mats: R30Materials,
	mname: String,
	st: SurfaceTool,
	tex_key: String,
	tint: Color,
	static_batch: bool,
	cutaway_mat: bool,
	emissive: float = 0.0,
	cast_shadow: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
) -> MeshInstance3D:
	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	var mat: ShaderMaterial = mats.get_cutaway_world_mat(tex_key, Vector2.ONE, tint, false, emissive) if cutaway_mat else mats.get_world_mat(tex_key, Vector2.ONE, tint, false, false, emissive)
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = mname
	mi.mesh = mesh
	mi.cast_shadow = cast_shadow
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	mats._register_mesh_for_batch(mi, static_batch)
	return mi


static func _get_col_body_for_layer(b: Dictionary, col_layer: int) -> StaticBody3D:
	if col_layer == LAYER_WALKABLE:
		return b["persistent_walk_body"] as StaticBody3D
	if col_layer == LAYER_GUARDRAIL:
		return b["persistent_rail_body"] as StaticBody3D
	return b["persistent_solid_body"] as StaticBody3D


static func create_building(parent: Node3D, mats: R30Materials, cfg: Dictionary) -> Dictionary:
	var bid: String = str(cfg.get("id", "building"))
	var name_zh: String = str(cfg.get("name_zh", bid))
	var ground_center: Vector3 = _to_vec3(cfg.get("center", Vector3.ZERO), Vector3.ZERO)
	var floor_center: Vector3 = ground_center + Vector3(0.0, FLOOR_PLINTH_Y, 0.0)

	var yaw_deg: float = 0.0
	if cfg.has("face_target_xz"):
		var tgt: Vector2 = _to_vec2(cfg["face_target_xz"], Vector2.ZERO)
		yaw_deg = rad_to_deg(atan2(tgt.x - ground_center.x, tgt.y - ground_center.z))
	elif cfg.has("yaw_deg"):
		yaw_deg = float(cfg["yaw_deg"])
	else:
		yaw_deg = rad_to_deg(atan2(-ground_center.x, -ground_center.z))

	var sz_vec: Vector3 = _to_vec3(cfg.get("size", Vector3(18.0, 5.8, 14.0)), Vector3(18.0, 5.8, 14.0))
	var W: float = maxf(5.0, float(cfg.get("width", sz_vec.x)))
	var D: float = maxf(5.0, float(cfg.get("depth", sz_vec.z)))
	var wall_h: float = maxf(3.6, float(cfg.get("wall_h", sz_vec.y)))
	var roof_h: float = maxf(2.0, float(cfg.get("roof_h", clampf(minf(W, D) * 0.22, 2.6, 4.0))))

	var wall_tex: String = str(cfg.get("wall_tex", "plaster_timber_cream"))
	var plinth_tex: String = str(cfg.get("plinth_tex", "stone_foundation"))
	var floor_tex: String = str(cfg.get("floor_tex", "wood_planks_oak"))
	var roof_tex: String = str(cfg.get("roof_tex", "roof_terracotta"))

	var door_style: String = str(cfg.get("door_style", "tavern"))
	var door_w: float = maxf(2.2, float(cfg.get("door_width", 2.6)))
	var door_h: float = clampf(float(cfg.get("door_height", 2.8)), 2.60, wall_h - 0.85)
	var max_door_off: float = maxf(0.0, W * 0.5 - 0.65 - door_w * 0.5)
	var door_x: float = clampf(float(cfg.get("door_x", 0.0)), -max_door_off, max_door_off)
	var rear_door: bool = bool(cfg.get("rear_door", false))

	var has_2f: bool = bool(cfg.get("has_second_floor", int(cfg.get("floors", 1)) >= 2))
	var floor_2f_y: float = float(cfg.get("floor_2f_y", 4.20))
	var cam_dist: float = float(cfg.get("cam_dist", 12.0))
	var cam_pitch_deg: float = float(cfg.get("cam_pitch_deg", -22.0))
	var cam_fov: float = float(cfg.get("cam_fov", 44.0))
	var sign_kind: String = str(cfg.get("sign_kind", ""))
	var has_chimney: bool = bool(cfg.get("has_chimney", false))
	var default_chim_xz: Vector2 = Vector2(-W * 0.5 + 1.15, -D * 0.5 + 1.15)
	var chimney_local_xz: Vector2 = _to_vec2(cfg.get("chimney_local_xz", default_chim_xz), default_chim_xz)
	var has_dormers: bool = bool(cfg.get("has_dormers", false))
	var window_tex: String = str(cfg.get("window_tex", ""))

	var yaw_rad: float = deg_to_rad(yaw_deg)
	var xform: Transform3D = Transform3D(Basis(Vector3.UP, yaw_rad), floor_center)
	var inv_xform: Transform3D = xform.affine_inverse()
	var local_to_world: Callable = func(lp: Vector3) -> Vector3: return xform * lp
	var world_to_local: Callable = func(wp: Vector3) -> Vector3: return inv_xform * wp

	var root: Node3D = Node3D.new()
	root.name = "R30Building_" + bid
	root.position = floor_center
	root.rotation_degrees.y = yaw_deg
	parent.add_child(root)

	var persistent_group: Node3D = Node3D.new()
	persistent_group.name = "PersistentBaseGroup"
	root.add_child(persistent_group)

	var interior_root: Node3D = Node3D.new()
	interior_root.name = "InteriorRoot"
	root.add_child(interior_root)

	var exterior_root: Node3D = Node3D.new()
	exterior_root.name = "ExteriorRoot"
	root.add_child(exterior_root)

	var wall_groups: Dictionary = {}
	for wname: String in ["front", "back", "left", "right", "roof"]:
		var wg: Node3D = Node3D.new()
		wg.name = "Cutaway_" + wname.capitalize()
		root.add_child(wg)
		mats.mark_no_batch(wg)
		wall_groups[wname] = wg

	var solid_body: StaticBody3D = _make_body(root, "PersistentSolidBody", LAYER_SOLID | LAYER_CAMERA_WALL, mats)
	var walk_body: StaticBody3D = _make_body(root, "PersistentWalkBody", LAYER_WALKABLE, mats)
	var rail_body: StaticBody3D = _make_body(root, "PersistentRailBody", LAYER_GUARDRAIL, mats)
	var cam_blocker_body: StaticBody3D = _make_body(root, "CameraBlockerBody", LAYER_CAMERA_WALL, mats)

	var b: Dictionary = {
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
		"door_style": door_style,
		"door_world_pos": local_to_world.call(Vector3(door_x, 0.0, D * 0.5 - WALL_T * 0.5)),
		"outside_entry_pos": Vector3(
			(local_to_world.call(Vector3(door_x, 0.0, D * 0.5 + 2.85)) as Vector3).x,
			ground_center.y,
			(local_to_world.call(Vector3(door_x, 0.0, D * 0.5 + 2.85)) as Vector3).z
		),
		"inside_entry_pos": local_to_world.call(Vector3(door_x, 0.0, D * 0.5 - 2.60)),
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
		for rw: Variant in raw_wins:
			if rw is Dictionary:
				win_list.append((rw as Dictionary).duplicate())

	_build_all_walls(b, mats, W, D, wall_h, wall_tex, plinth_tex, door_x, door_w, door_h, door_style, rear_door, win_list, window_tex)
	_build_porch_awning_and_sign(b, mats, W, D, wall_h, door_x, door_w, door_h, door_style, sign_kind, bid)
	_build_roof_and_chimney(b, mats, W, D, wall_h, roof_h, roof_tex, wall_tex, plinth_tex, has_dormers, has_chimney, chimney_local_xz)
	_build_interior_lighting_and_trusses(b, mats, W, D, wall_h, has_2f, floor_2f_y)
	_build_camera_blocker(b, W, D, wall_h)

	return b


static func _build_floor_and_foundation(
	b: Dictionary, mats: R30Materials, W: float, D: float, floor_tex: String, plinth_tex: String, door_x: float, door_w: float
) -> void:
	var p_grp: Node3D = b["persistent_group"] as Node3D
	var walk_body: StaticBody3D = b["persistent_walk_body"] as StaticBody3D
	var solid_body: StaticBody3D = b["persistent_solid_body"] as StaticBody3D

	# Interior floor slab spans local y in [-FLOOR_SLAB_T, 0.0] -> world Y [ground + 0.03, ground + 0.12]
	var in_w: float = W - 0.10
	var in_d: float = D - 0.10
	_add_vis_box(p_grp, mats, "InteriorFloorSlab", Vector3(0.0, -FLOOR_SLAB_T * 0.5, 0.0), Vector3(in_w, FLOOR_SLAB_T, in_d), floor_tex, 3.5, Color.WHITE, 0.0, true)
	_add_col_shape(walk_body, "InteriorFloor_WalkCol", Vector3(0.0, -FLOOR_SLAB_T * 0.5, 0.0), Vector3(W, FLOOR_SLAB_T, D))

	# Exterior perimeter stone foundation skirt spanning local y in [-0.36, -0.04]
	# (world top +0.08m clears terrain 0.00m, +0.025m cobble, and floor bottom +0.03m cleanly!)
	var skirt_h: float = 0.32
	var skirt_cy: float = -0.20
	var skirt_t: float = 0.32
	var f_skirt_l_w: float = (door_x - door_w * 0.5) - (-W * 0.5)
	if f_skirt_l_w > 0.2:
		_add_vis_box(p_grp, mats, "FoundationSkirt_FL", Vector3(-W * 0.5 + f_skirt_l_w * 0.5, skirt_cy, D * 0.5 - skirt_t * 0.5), Vector3(f_skirt_l_w, skirt_h, skirt_t), plinth_tex, 3.0)
	var f_skirt_r_w: float = (W * 0.5) - (door_x + door_w * 0.5)
	if f_skirt_r_w > 0.2:
		_add_vis_box(p_grp, mats, "FoundationSkirt_FR", Vector3(W * 0.5 - f_skirt_r_w * 0.5, skirt_cy, D * 0.5 - skirt_t * 0.5), Vector3(f_skirt_r_w, skirt_h, skirt_t), plinth_tex, 3.0)
	_add_vis_box(p_grp, mats, "FoundationSkirt_B", Vector3(0.0, skirt_cy, -D * 0.5 + skirt_t * 0.5), Vector3(W, skirt_h, skirt_t), plinth_tex, 3.0)
	_add_vis_box(p_grp, mats, "FoundationSkirt_L", Vector3(-W * 0.5 + skirt_t * 0.5, skirt_cy, 0.0), Vector3(skirt_t, skirt_h, maxf(0.4, D - skirt_t * 2.0)), plinth_tex, 3.0)
	_add_vis_box(p_grp, mats, "FoundationSkirt_R", Vector3(W * 0.5 - skirt_t * 0.5, skirt_cy, 0.0), Vector3(skirt_t, skirt_h, maxf(0.4, D - skirt_t * 2.0)), plinth_tex, 3.0)

	# Wider front stone porch landing & gentle ramp bridge (porch_w = door_w + 1.8m)
	var porch_w: float = minf(W - 0.6, door_w + 1.80)
	_add_vis_box(p_grp, mats, "FrontPorchThreshold", Vector3(door_x, -0.11, D * 0.5 + 0.30), Vector3(porch_w - 0.04, 0.18, 0.60), "curb_stone", 2.5)
	_add_vis_box(p_grp, mats, "FrontPorchStepLower", Vector3(door_x, -0.1325, D * 0.5 + 0.88), Vector3(porch_w - 0.06, 0.135, 0.56), plinth_tex, 2.5)

	var ramp_run: float = 1.48
	var ramp_rise: float = FLOOR_PLINTH_Y
	var ramp_len: float = sqrt(ramp_run * ramp_run + ramp_rise * ramp_rise)
	var ramp_pitch: float = atan2(ramp_rise, ramp_run)
	_add_col_shape(
		walk_body, "FrontPorch_RampCol",
		Vector3(door_x, -ramp_rise * 0.5 - 0.11, D * 0.5 + ramp_run * 0.5),
		Vector3(porch_w + 0.30, 0.22, ramp_len + 0.16),
		Vector3(rad_to_deg(ramp_pitch), 0.0, 0.0)
	)

	# Flanking porch stone step cheeks (solid collided!)
	for sgn: float in [-1.0, 1.0]:
		var cx: float = door_x + sgn * (porch_w * 0.5 + 0.16)
		var cz: float = D * 0.5 + 0.55
		_add_vis_box(p_grp, mats, "PorchCheek_%d" % int(sgn), Vector3(cx, 0.03, cz), Vector3(0.32, 0.46, 1.10), plinth_tex, 2.0)
		_add_col_shape(solid_body, "PorchCheek_Col_%d" % int(sgn), Vector3(cx, 0.03, cz), Vector3(0.32, 0.46, 1.10))


static func _build_corner_posts(b: Dictionary, mats: R30Materials, W: float, D: float, wall_h: float, plinth_tex: String) -> void:
	var p_grp: Node3D = b["persistent_group"] as Node3D
	var w_groups: Dictionary = b["wall_groups"] as Dictionary
	var solid_body: StaticBody3D = b["persistent_solid_body"] as StaticBody3D
	var post_sz: float = 0.44
	var cap_y0: float = WAINSCOT_H - 0.03
	var cap_y1: float = WAINSCOT_H + CUTCAP_H + 0.03
	var cap_h: float = cap_y1 - cap_y0
	var upper_h: float = wall_h - cap_y1

	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var cx: float = sx * (W * 0.5 - 0.18)
			var cz: float = sz * (D * 0.5 - 0.18)
			var tag: String = "%s%s" % [("N" if sz < 0.0 else "S"), ("W" if sx < 0.0 else "E")]
			_add_vis_box(p_grp, mats, "CornerBase_" + tag, Vector3(cx, cap_y0 * 0.5, cz), Vector3(post_sz, cap_y0, post_sz), plinth_tex, 2.5)
			_add_vis_box(p_grp, mats, "CornerCap_" + tag, Vector3(cx, (cap_y0 + cap_y1) * 0.5, cz), Vector3(post_sz + 0.10, cap_h, post_sz + 0.10), "timber_beam_dark", 2.0)
			var target_grp: Node3D = (w_groups["front"] if sz > 0.0 else w_groups["back"]) as Node3D
			_add_vis_box(target_grp, mats, "CornerUpper_" + tag, Vector3(cx, cap_y1 + upper_h * 0.5, cz), Vector3(post_sz, upper_h, post_sz), "timber_beam_dark", 3.0, Color.WHITE, 0.0, false, true)
			_add_col_shape(solid_body, "Corner_Col_" + tag, Vector3(cx, wall_h * 0.5, cz), Vector3(post_sz, wall_h, post_sz))


static func _generate_default_windows(
	W: float, D: float, wall_h: float, door_x: float, door_w: float, rear_door: bool, has_2f: bool, floor_2f_y: float
) -> Array[Dictionary]:
	var wins: Array[Dictionary] = []
	var win_y1: float = 2.05
	var win_h1: float = clampf(wall_h * 0.30, 1.45, 2.15)
	if has_2f:
		win_y1 = 1.95
		win_h1 = minf(1.55, floor_2f_y - 1.35)
	if win_h1 < 0.90:
		win_h1 = 0.90

	# Front wall (+Z): flanking windows with generous pier margin around wide doors
	var left_space: float = (door_x - door_w * 0.5) - (-W * 0.5 + 0.65)
	if left_space >= 2.2:
		var ox: float = (-W * 0.5 + 0.65 + door_x - door_w * 0.5) * 0.5
		wins.append({"wall": "front", "offset": ox, "y": win_y1, "w": minf(1.90, left_space - 0.85), "h": win_h1})
	var right_space: float = (W * 0.5 - 0.65) - (door_x + door_w * 0.5)
	if right_space >= 2.2:
		var ox: float = (door_x + door_w * 0.5 + W * 0.5 - 0.65) * 0.5
		wins.append({"wall": "front", "offset": ox, "y": win_y1, "w": minf(1.90, right_space - 0.85), "h": win_h1})

	# Back wall (-Z)
	if rear_door:
		if W >= 10.0:
			wins.append({"wall": "back", "offset": -W * 0.28, "y": win_y1, "w": 1.75, "h": win_h1})
			wins.append({"wall": "back", "offset": W * 0.28, "y": win_y1, "w": 1.75, "h": win_h1})
	else:
		if W >= 15.0:
			for ox: float in [-W * 0.30, 0.0, W * 0.30]:
				wins.append({"wall": "back", "offset": ox, "y": win_y1, "w": 1.85, "h": win_h1})
		elif W >= 8.0:
			for ox: float in [-W * 0.24, W * 0.24]:
				wins.append({"wall": "back", "offset": ox, "y": win_y1, "w": 1.70, "h": win_h1})
		else:
			wins.append({"wall": "back", "offset": 0.0, "y": win_y1, "w": 1.65, "h": win_h1})

	# Left (-X) & Right (+X) walls
	for wside: String in ["left", "right"]:
		if D >= 11.0:
			for oz: float in [-D * 0.23, D * 0.23]:
				wins.append({"wall": wside, "offset": oz, "y": win_y1, "w": 1.75, "h": win_h1})
		elif D >= 7.5:
			wins.append({"wall": wside, "offset": 0.0, "y": win_y1, "w": 1.85, "h": win_h1})

	# 2F windows if 2-story building
	if has_2f and wall_h >= floor_2f_y + 2.2:
		var win_y2: float = floor_2f_y + 1.55
		var win_h2: float = minf(1.50, wall_h - floor_2f_y - 0.90)
		if win_h2 >= 0.85:
			for ox: float in [-W * 0.30, 0.0, W * 0.30]:
				wins.append({"wall": "front", "offset": ox, "y": win_y2, "w": 1.70, "h": win_h2})
				wins.append({"wall": "back", "offset": ox, "y": win_y2, "w": 1.70, "h": win_h2})
			for wside: String in ["left", "right"]:
				for oz: float in [-D * 0.23, D * 0.23]:
					wins.append({"wall": wside, "offset": oz, "y": win_y2, "w": 1.60, "h": win_h2})

	return wins


static func _build_all_walls(
	b: Dictionary, mats: R30Materials, W: float, D: float, wall_h: float,
	wall_tex: String, plinth_tex: String, door_x: float, door_w: float, door_h: float,
	door_style: String, rear_door: bool, win_list: Array[Dictionary], window_tex: String
) -> void:
	var half_x_span: float = W * 0.5 - 0.40
	var half_z_span: float = D * 0.5 - 0.40

	var openings_by_wall: Dictionary = {"front": [], "back": [], "left": [], "right": []}
	(openings_by_wall["front"] as Array).append({
		"s0": door_x - door_w * 0.5, "s1": door_x + door_w * 0.5,
		"y0": 0.0, "y1": door_h, "kind": "door", "swing": -1.0, "style": door_style
	})
	if rear_door:
		(openings_by_wall["back"] as Array).append({
			"s0": -door_w * 0.5, "s1": door_w * 0.5,
			"y0": 0.0, "y1": door_h, "kind": "door", "swing": 1.0, "style": door_style
		})

	for w: Dictionary in win_list:
		var side: String = str(w.get("wall", "back"))
		if not openings_by_wall.has(side):
			continue
		var max_s: float = (half_x_span if (side == "front" or side == "back") else half_z_span) - 0.30
		var ww: float = clampf(float(w.get("w", 1.65)), 0.70, maxf(0.80, max_s * 1.6))
		var wh: float = clampf(float(w.get("h", 1.55)), 0.70, wall_h - 1.15)
		var off: float = clampf(float(w.get("offset", 0.0)), -max_s + ww * 0.5, max_s - ww * 0.5)
		var wy: float = clampf(float(w.get("y", 1.95)), 0.72 + wh * 0.5, wall_h - 0.45 - wh * 0.5)
		var cand_s0: float = off - ww * 0.5
		var cand_s1: float = off + ww * 0.5
		var cand_y0: float = wy - wh * 0.5
		var cand_y1: float = wy + wh * 0.5

		var clash: bool = false
		for ex: Variant in (openings_by_wall[side] as Array):
			var exd: Dictionary = ex as Dictionary
			var overlap_s: float = minf(cand_s1, float(exd["s1"])) - maxf(cand_s0, float(exd["s0"]))
			var overlap_y: float = minf(cand_y1, float(exd["y1"])) - maxf(cand_y0, float(exd["y0"]))
			if overlap_s > -0.24 and overlap_y > -0.24:
				clash = true
				break
		if not clash:
			(openings_by_wall[side] as Array).append({
				"s0": cand_s0, "s1": cand_s1, "y0": cand_y0, "y1": cand_y1,
				"kind": "window", "tex": str(w.get("tex", window_tex)),
			})

	_build_segmented_wall(b, mats, "front", -half_x_span, half_x_span, D * 0.5 - WALL_T * 0.5, wall_h, wall_tex, plinth_tex, openings_by_wall["front"] as Array)
	_build_segmented_wall(b, mats, "back", -half_x_span, half_x_span, -D * 0.5 + WALL_T * 0.5, wall_h, wall_tex, plinth_tex, openings_by_wall["back"] as Array)
	_build_segmented_wall(b, mats, "left", -half_z_span, half_z_span, -W * 0.5 + WALL_T * 0.5, wall_h, wall_tex, plinth_tex, openings_by_wall["left"] as Array)
	_build_segmented_wall(b, mats, "right", -half_z_span, half_z_span, W * 0.5 - WALL_T * 0.5, wall_h, wall_tex, plinth_tex, openings_by_wall["right"] as Array)


static func _build_segmented_wall(
	b: Dictionary, mats: R30Materials, side: String, s_min: float, s_max: float,
	perp_coord: float, wall_h: float, wall_tex: String, plinth_tex: String, openings: Array
) -> void:
	var along_x: bool = (side == "front" or side == "back")
	var p_grp: Node3D = b["persistent_group"] as Node3D
	var w_grp: Node3D = (b["wall_groups"] as Dictionary)[side] as Node3D
	var solid_body: StaticBody3D = b["persistent_solid_body"] as StaticBody3D
	var has_2f: bool = bool(b.get("has_second_floor", false))
	var floor_2f_y: float = float(b.get("floor_2f_y", 4.20))
	var base_h: float = WAINSCOT_H + CUTCAP_H

	var sorted_ops: Array = openings.duplicate()
	sorted_ops.sort_custom(func(a: Dictionary, c: Dictionary) -> bool: return float(a["s0"]) < float(c["s0"]))

	var cols: Array[Dictionary] = []
	for op_v: Variant in sorted_ops:
		var op: Dictionary = op_v as Dictionary
		var os0: float = clampf(float(op["s0"]), s_min + 0.05, s_max - 0.15)
		var os1: float = clampf(float(op["s1"]), os0 + 0.10, s_max - 0.05)
		if cols.is_empty() or os0 >= float(cols[cols.size() - 1]["s1"]) - 0.02:
			cols.append({"s0": os0, "s1": os1, "ops": [op]})
		else:
			var last_c: Dictionary = cols[cols.size() - 1]
			last_c["s1"] = maxf(float(last_c["s1"]), os1)
			(last_c["ops"] as Array).append(op)

	var emit_wall_rect: Callable = func(tag: String, rs0: float, rs1: float, ry0: float, ry1: float, add_col: bool) -> void:
		var span: float = rs1 - rs0
		var rh: float = ry1 - ry0
		if span < 0.04 or rh < 0.04:
			return
		var smid: float = (rs0 + rs1) * 0.5
		var pos_fn: Callable = func(ymid: float) -> Vector3:
			return Vector3(smid, ymid, perp_coord) if along_x else Vector3(perp_coord, ymid, smid)
		var sz_fn: Callable = func(thick: float, h_val: float) -> Vector3:
			return Vector3(span, h_val, thick) if along_x else Vector3(thick, h_val, span)

		if ry0 < WAINSCOT_H:
			var wy1: float = minf(ry1, WAINSCOT_H)
			_add_vis_box(p_grp, mats, "%s_%s_Wain" % [side, tag], pos_fn.call((ry0 + wy1) * 0.5) as Vector3, sz_fn.call(WALL_T, wy1 - ry0) as Vector3, plinth_tex, 3.0)
		if ry0 < base_h and ry1 > WAINSCOT_H:
			var cy0: float = maxf(ry0, WAINSCOT_H)
			var cy1: float = minf(ry1, base_h)
			if cy1 - cy0 > 0.01:
				_add_vis_box(p_grp, mats, "%s_%s_Cap" % [side, tag], pos_fn.call((cy0 + cy1) * 0.5) as Vector3, sz_fn.call(WALL_T + 0.08, cy1 - cy0) as Vector3, "timber_beam_dark", 2.0)

		if ry1 > base_h:
			var uy0: float = maxf(ry0, base_h)
			var uy1: float = ry1
			if uy1 - uy0 > 0.02:
				_build_wall_upper_box(
					w_grp, mats, "%s_%s_Upper" % [side, tag],
					pos_fn.call((uy0 + uy1) * 0.5) as Vector3, sz_fn.call(WALL_T, uy1 - uy0) as Vector3,
					along_x, rs0, rs1, uy0, uy1, base_h, wall_h, has_2f, floor_2f_y, s_min, wall_tex
				)

		if add_col:
			_add_col_shape(solid_body, "%s_%s_Col" % [side, tag], pos_fn.call((ry0 + ry1) * 0.5) as Vector3, sz_fn.call(WALL_T, rh) as Vector3)

	var cursor: float = s_min
	var pier_idx: int = 0
	for col: Dictionary in cols:
		var cs0: float = float(col["s0"])
		var cs1: float = float(col["s1"])
		if cs0 - cursor > 0.04:
			emit_wall_rect.call("Pier_%d" % pier_idx, cursor, cs0, 0.0, wall_h, true)
			pier_idx += 1

		var col_ops: Array = (col["ops"] as Array).duplicate()
		col_ops.sort_custom(func(a: Dictionary, c: Dictionary) -> bool: return float(a["y0"]) < float(c["y0"]))

		var y_cur: float = 0.0
		var op_idx: int = 0
		for op_v: Variant in col_ops:
			var od: Dictionary = op_v as Dictionary
			var oy0: float = float(od["y0"])
			var oy1: float = float(od["y1"])
			var os0: float = float(od["s0"])
			var os1: float = float(od["s1"])
			if oy0 - y_cur > 0.04:
				emit_wall_rect.call("Spandrel_%d_%d" % [pier_idx, op_idx], cs0, cs1, y_cur, oy0, true)
			if os0 - cs0 > 0.04:
				emit_wall_rect.call("SideL_%d_%d" % [pier_idx, op_idx], cs0, os0, oy0, oy1, true)
			if cs1 - os1 > 0.04:
				emit_wall_rect.call("SideR_%d_%d" % [pier_idx, op_idx], os1, cs1, oy0, oy1, true)

			var omid: float = (os0 + os1) * 0.5
			var opos: Vector3 = Vector3(omid, (oy0 + oy1) * 0.5, perp_coord) if along_x else Vector3(perp_coord, (oy0 + oy1) * 0.5, omid)
			if str(od["kind"]) == "door":
				var base_pos: Vector3 = Vector3(omid, oy0, perp_coord) if along_x else Vector3(perp_coord, oy0, omid)
				var d_style: String = str(od.get("style", b.get("door_style", "tavern")))
				_build_auto_door(b, mats, w_grp, "%s_AutoDoor_%d" % [side, op_idx], base_pos, os1 - os0, oy1 - oy0, side, float(od.get("swing", -1.0)), d_style)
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
	b: Dictionary, mats: R30Materials, vis_parent: Node3D, wname: String,
	local_center: Vector3, width_m: float, height_m: float, along_x: bool, win_tex: String
) -> void:
	var solid_body: StaticBody3D = b["persistent_solid_body"] as StaticBody3D
	var frame_d: float = 0.28
	var sill_h: float = 0.12
	var head_h: float = 0.11
	var jamb_w: float = 0.10
	var mull_t: float = 0.07

	var sill_top_y: float = -height_m * 0.5 + 0.09
	var head_bot_y: float = height_m * 0.5 - 0.08
	var inner_w: float = maxf(0.30, width_m - jamb_w * 2.0)
	var inner_h: float = maxf(0.30, head_bot_y - sill_top_y)
	var inner_cy: float = (sill_top_y + head_bot_y) * 0.5
	var glass_sz: Vector3 = Vector3(inner_w, inner_h, 0.04) if along_x else Vector3(0.04, inner_h, inner_w)

	var v_size: Callable = func(sw: float, sh: float, sd: float) -> Vector3:
		return Vector3(sw, sh, sd) if along_x else Vector3(sd, sh, sw)
	var s_off: Callable = func(ds: float, dy: float) -> Vector3:
		return local_center + (Vector3(ds, dy, 0.0) if along_x else Vector3(0.0, dy, ds))

	var glass_mi: MeshInstance3D = MeshInstance3D.new()
	glass_mi.name = wname + "_Glass"
	var bm: BoxMesh = BoxMesh.new()
	bm.size = glass_sz
	glass_mi.mesh = bm
	if not win_tex.is_empty():
		glass_mi.material_override = mats.get_cutaway_world_mat(win_tex, Vector2.ONE, Color(1.05, 1.02, 0.96), false, 0.45)
	else:
		glass_mi.material_override = mats.get_glass_mat(Color(0.86, 0.94, 0.98, 0.24))
	glass_mi.position = s_off.call(0.0, inner_cy) as Vector3
	glass_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vis_parent.add_child(glass_mi)
	mats.mark_no_batch(glass_mi)

	_add_vis_box(vis_parent, mats, wname + "_Sill", s_off.call(0.0, -height_m * 0.5 + 0.03) as Vector3, v_size.call(width_m + 0.08, sill_h, WALL_T + 0.16) as Vector3, "wood_oak_furniture", 2.0, Color.WHITE, 0.0, false, true)
	_add_vis_box(vis_parent, mats, wname + "_Head", s_off.call(0.0, height_m * 0.5 - 0.025) as Vector3, v_size.call(width_m + 0.08, head_h, WALL_T + 0.12) as Vector3, "timber_beam_dark", 2.0, Color.WHITE, 0.0, false, true)
	for sgn: float in [-1.0, 1.0]:
		_add_vis_box(vis_parent, mats, wname + "_Jamb_%d" % int(sgn), s_off.call(sgn * (width_m * 0.5 - jamb_w * 0.5), inner_cy) as Vector3, v_size.call(jamb_w, inner_h, frame_d) as Vector3, "timber_beam_dark", 2.0, Color.WHITE, 0.0, false, true)
	_add_vis_box(vis_parent, mats, wname + "_VMull", s_off.call(0.0, inner_cy) as Vector3, v_size.call(mull_t, inner_h, 0.11) as Vector3, "timber_beam_dark", 1.5, Color.WHITE, 0.0, false, true)
	_add_vis_box(vis_parent, mats, wname + "_HMull", s_off.call(0.0, inner_cy) as Vector3, v_size.call(inner_w, mull_t, 0.11) as Vector3, "timber_beam_dark", 1.5, Color.WHITE, 0.0, false, true)

	_add_col_shape(solid_body, wname + "_Col", local_center, v_size.call(width_m, height_m, WALL_T) as Vector3)


# ---------------------------------------------------------------------------
# TRUE 3D Architectural Double-Leaf Doors (ZERO flat tiled door textures!)
# All Z-layers strictly separated by >= 0.022m per face (>= 0.044m depth delta)
# ---------------------------------------------------------------------------
static func _build_3d_door_leaf(
	piv: Node3D,
	mats: R30Materials,
	leaf_prefix: String,
	side_sign: float,
	leaf_w: float,
	leaf_h: float,
	door_style: String,
	static_batch: bool,
	cutaway_mat: bool
) -> void:
	# side_sign = +1.0 for HingeL (leaf stretches +X from 0 to +leaf_w)
	# side_sign = -1.0 for HingeR (leaf stretches -X from 0 to -leaf_w)
	var x_center: float = side_sign * (leaf_w * 0.5)
	var y_bot: float = 0.018
	var h_span: float = maxf(1.80, leaf_h)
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

	var stile_w: float = clampf(leaf_w * 0.175, 0.160, 0.21)
	var rail_bot_h: float = 0.22
	var rail_mid_h: float = 0.14
	var rail_top_h: float = 0.18
	var inner_w: float = maxf(0.25, leaf_w - stile_w * 2.0)

	# 1. Vertical Oak Plank Slabs using rotated wood_planks_oak (0 concentric squares!)
	#    Pierced upper bay for "cottage" leaded glass window cleanly embedded into stiles/rails.
	var has_cottage_glass: bool = (door_style == "cottage")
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
		_append_box_uv_rot90(st_planks, Vector3(px, plank_y0 + plank_h * 0.5, 0.0), Vector3(p_w, plank_h, 0.080), 0.72, float(pi) * 0.23)
	# Recessed oak tongue-and-groove backing spine inside seams (thickness = 0.036m -> z in [-0.018, +0.018])
	_append_box_uv_rot90(st_planks, Vector3(x_center, plank_y0 + plank_h * 0.5, 0.0), Vector3(inner_w + 0.05, plank_h, 0.036), 0.72, 0.11)
	_commit_st_mesh(piv, mats, leaf_prefix + "_Planks", st_planks, "wood_planks_oak", oak_tint, static_batch, cutaway_mat)

	# 1b. "cottage" Leaded Warm Glass Pane (thickness = 0.030m -> z in [-0.015, +0.015], embedded cleanly inside stiles!)
	if has_cottage_glass:
		var st_glass: SurfaceTool = SurfaceTool.new()
		st_glass.begin(Mesh.PRIMITIVE_TRIANGLES)
		_append_box_uv(st_glass, Vector3(x_center, (win_y0 + win_y1) * 0.5, 0.0), Vector3(win_w, win_h, 0.030), 1.0, true)
		_commit_st_mesh(
			piv, mats, leaf_prefix + "_Glass", st_glass, "window_warm_leaded",
			Color(1.06, 1.02, 0.95), static_batch, cutaway_mat, 0.42,
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)

		# 3D Dark Timber Window Mullions (thickness = 0.076m -> z in [-0.038, +0.038], 0.023m proud of glass!)
		var st_mull: SurfaceTool = SurfaceTool.new()
		st_mull.begin(Mesh.PRIMITIVE_TRIANGLES)
		_append_box_uv(st_mull, Vector3(x_center, (win_y0 + win_y1) * 0.5, 0.0), Vector3(0.055, win_h, 0.076), 0.6)
		var mull_left_w: float = maxf(0.08, (win_w - 0.055) * 0.5)
		_append_box_uv(st_mull, Vector3(x_center - (0.0275 + mull_left_w * 0.5), (win_y0 + win_y1) * 0.5, 0.0), Vector3(mull_left_w, 0.050, 0.076), 0.6)
		_append_box_uv(st_mull, Vector3(x_center + (0.0275 + mull_left_w * 0.5), (win_y0 + win_y1) * 0.5, 0.0), Vector3(mull_left_w, 0.050, 0.076), 0.6)
		_commit_st_mesh(piv, mats, leaf_prefix + "_WindowMullions", st_mull, "timber_beam_dark", frame_tint, static_batch, cutaway_mat)

	# 2. 3D Raised Perimeter Stile & Rail Frame (+ Center Astragal Batten on HingeL sealing seam!)
	#    Frame thickness = 0.130m -> z in [-0.065, +0.065], 0.025m proud of planks +-0.040m.
	var st_frame: SurfaceTool = SurfaceTool.new()
	st_frame.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x_hinge_stile: float = side_sign * (stile_w * 0.5)
	var x_meet_stile: float = side_sign * (leaf_w - stile_w * 0.5)
	_append_box_uv(st_frame, Vector3(x_hinge_stile, y_bot + h_span * 0.5, 0.0), Vector3(stile_w, h_span, 0.130), 1.2)
	_append_box_uv(st_frame, Vector3(x_meet_stile, y_bot + h_span * 0.5, 0.0), Vector3(stile_w, h_span, 0.130), 1.2)
	_append_box_uv(st_frame, Vector3(x_center, y_bot + rail_bot_h * 0.5, 0.0), Vector3(inner_w, rail_bot_h, 0.130), 1.2)
	_append_box_uv(st_frame, Vector3(x_center, y_top - rail_top_h * 0.5, 0.0), Vector3(inner_w, rail_top_h, 0.130), 1.2)
	var mid_rail_y: float = (win_y0 - rail_mid_h * 0.5) if has_cottage_glass else (y_bot + h_span * 0.44)
	_append_box_uv(st_frame, Vector3(x_center, mid_rail_y, 0.0), Vector3(inner_w, rail_mid_h, 0.130), 1.2)
	if has_cottage_glass:
		# Upper lintel trim sealing cleanly between win_y1 and rail_top with zero margin gaps
		_append_box_uv(st_frame, Vector3(x_center, win_y1 + 0.0425, 0.0), Vector3(inner_w, 0.085, 0.130), 1.0)
	elif door_style == "cathedral":
		# Tall Gothic pointed arch rib inlay framing upper cathedral panel (non-overlapping ribs!)
		var rib_base_y: float = mid_rail_y + rail_mid_h * 0.5
		var rib_top_y: float = y_top - rail_top_h
		var rib_h: float = maxf(0.40, rib_top_y - rib_base_y)
		var rib_x0: float = side_sign * (stile_w + 0.06)
		var rib_x1: float = side_sign * (leaf_w - stile_w - 0.06)
		_append_box_uv(st_frame, Vector3(rib_x0, rib_base_y + rib_h * 0.32, 0.0), Vector3(0.065, rib_h * 0.64, 0.126), 1.0)
		_append_box_uv(st_frame, Vector3(rib_x1, rib_base_y + rib_h * 0.32, 0.0), Vector3(0.065, rib_h * 0.64, 0.126), 1.0)
		var arch_y: float = rib_base_y + rib_h * 0.80
		_append_box_uv(st_frame, Vector3(x_center, arch_y, 0.0), Vector3(maxf(0.18, inner_w - 0.14), 0.075, 0.128), 1.0)
	if side_sign > 0.0:
		# Solid 3D Center Astragal Batten overlapping >= 0.040m onto both leaves (thickness 0.178m -> 0.024m proud of Frame!)
		_append_box_uv(st_frame, Vector3(leaf_w + 0.008, y_bot + h_span * 0.5, 0.0), Vector3(0.096, h_span, 0.178), 1.2)
	_commit_st_mesh(piv, mats, leaf_prefix + "_Frame", st_frame, "timber_beam_dark", frame_tint, static_batch, cutaway_mat)

	# 3. 3 Horizontal Wrought-Iron Hinge Straps + Barrel Knuckles + Rivet Studs (+ Smithy Corner Plates)
	var st_iron: SurfaceTool = SurfaceTool.new()
	st_iron.begin(Mesh.PRIMITIVE_TRIANGLES)
	var strap_heights: Array[float] = [y_bot + 0.37, y_bot + h_span * 0.50, y_top - 0.36]
	if has_cottage_glass:
		strap_heights = [y_bot + 0.37, mid_rail_y - 0.01, y_top - 0.13]
	var strap_len: float = clampf(leaf_w * 0.65, 0.38, leaf_w - 0.24)
	var strap_h: float = 0.082 if door_style == "smithy" else 0.068
	var strap_body_len: float = maxf(0.22, strap_len - 0.06)
	var strap_cx: float = side_sign * (0.090 + strap_body_len * 0.5)

	for sh_i: int in range(strap_heights.size()):
		var sy: float = strap_heights[sh_i]
		_append_box_uv(st_iron, Vector3(side_sign * 0.068, sy, 0.0), Vector3(0.044, strap_h + 0.04, 0.185), 0.6)
		_append_box_uv(st_iron, Vector3(strap_cx, sy, 0.0), Vector3(strap_body_len, strap_h, 0.175), 0.6)
		var tip_x: float = side_sign * (0.090 + strap_body_len + 0.04)
		_append_box_uv(st_iron, Vector3(tip_x, sy, 0.0), Vector3(0.08, strap_h * 1.45, 0.175), 0.6)
		for ri: int in range(3):
			var rx_local: float = 0.150 + float(ri) * ((strap_body_len - 0.10) * 0.5)
			_append_box_uv(st_iron, Vector3(side_sign * rx_local, sy, 0.0), Vector3(0.042, 0.042, 0.220), 0.4)

	if door_style == "smithy":
		var plate_w: float = clampf(leaf_w * 0.22, 0.16, 0.24)
		var plate_h: float = 0.20
		var p_bot_y: float = y_bot + 0.13
		var p_top_y: float = y_top - 0.12
		var plate_cx: float = side_sign * (leaf_w - 0.068 - plate_w * 0.5)
		_append_box_uv(st_iron, Vector3(plate_cx, p_bot_y, 0.0), Vector3(plate_w, plate_h, 0.175), 0.5)
		_append_box_uv(st_iron, Vector3(plate_cx, p_top_y, 0.0), Vector3(plate_w, plate_h * 0.90, 0.175), 0.5)
		for p_sgn: float in [-1.0, 1.0]:
			_append_box_uv(st_iron, Vector3(plate_cx + p_sgn * plate_w * 0.28, p_bot_y, 0.0), Vector3(0.038, 0.038, 0.220), 0.4)
			_append_box_uv(st_iron, Vector3(plate_cx + p_sgn * plate_w * 0.28, p_top_y, 0.0), Vector3(0.038, 0.038, 0.220), 0.4)

	_commit_st_mesh(piv, mats, leaf_prefix + "_Iron", st_iron, "curb_stone", iron_tint, static_batch, cutaway_mat)

	# 4. 3D Sculpted Brass Pull Rings, Escutcheon Plates & Gothic Cathedral Crest
	#    Uses clean matte plaster_warm_ochre tinted antique brass (ZERO concentric square borders!)
	var st_brass: SurfaceTool = SurfaceTool.new()
	st_brass.begin(Mesh.PRIMITIVE_TRIANGLES)
	var handle_x: float = side_sign * (leaf_w - clampf(stile_w * 0.62, 0.098, 0.128))
	var handle_y: float = y_bot + clampf(h_span * 0.39, 0.95, 1.25)
	_append_box_uv(st_brass, Vector3(handle_x, handle_y, 0.0), Vector3(0.072, 0.24, 0.175), 0.4)
	for f_sgn: float in [-1.0, 1.0]:
		_append_box_uv(st_brass, Vector3(handle_x, handle_y + 0.04, f_sgn * 0.105), Vector3(0.045, 0.045, 0.036), 0.3)
		_append_box_uv(st_brass, Vector3(handle_x, handle_y - 0.06, f_sgn * 0.132), Vector3(0.115, 0.028, 0.028), 0.3)
		_append_box_uv(st_brass, Vector3(handle_x - 0.048, handle_y - 0.01, f_sgn * 0.132), Vector3(0.024, 0.082, 0.028), 0.3)
		_append_box_uv(st_brass, Vector3(handle_x + 0.048, handle_y - 0.01, f_sgn * 0.132), Vector3(0.024, 0.082, 0.028), 0.3)

	if door_style == "cathedral":
		var crest_y: float = mid_rail_y + (y_top - rail_top_h - mid_rail_y) * 0.48
		_append_box_uv(st_brass, Vector3(x_center, crest_y, 0.0), Vector3(0.065, 0.42, 0.128), 0.4)
		_append_box_uv(st_brass, Vector3(x_center - 0.105, crest_y + 0.06, 0.0), Vector3(0.145, 0.062, 0.128), 0.4)
		_append_box_uv(st_brass, Vector3(x_center + 0.105, crest_y + 0.06, 0.0), Vector3(0.145, 0.062, 0.128), 0.4)
		_append_box_uv(st_brass, Vector3(x_center, crest_y + 0.06, 0.0), Vector3(0.11, 0.11, 0.175), 0.4)

	_commit_st_mesh(piv, mats, leaf_prefix + "_Brass", st_brass, "plaster_warm_ochre", brass_tint, static_batch, cutaway_mat)


static func _build_3d_portal_surround(
	vis_parent: Node3D,
	solid_body: StaticBody3D,
	mats: R30Materials,
	pname: String,
	local_base_center: Vector3,
	width_m: float,
	height_m: float,
	door_style: String,
	static_batch: bool,
	cutaway_mat: bool,
	wall_thick: float = WALL_T
) -> void:
	# Split Left Jamb, Right Jamb, and Top Arch into distinct meshes so COL2 probes hit solid jamb
	# geometry cleanly (never probing empty doorway air), with >= 0.030m separation across every plane.
	var jamb_w: float = 0.20
	var jamb_d: float = wall_thick + 0.14
	var jamb_h: float = height_m - 0.05
	var jamb_tex: String = "curb_stone" if door_style != "smithy" else "stone_foundation"
	var jamb_tint: Color = Color(1.04, 1.00, 0.94) if door_style == "cathedral" else (Color(0.76, 0.76, 0.80) if door_style == "smithy" else Color(0.96, 0.93, 0.88))
	var lintel_tex: String = "curb_stone" if door_style == "cathedral" else "timber_beam_dark"
	var lintel_tint: Color = jamb_tint if door_style == "cathedral" else Color.WHITE

	for sgn: float in [-1.0, 1.0]:
		var jx: float = local_base_center.x + sgn * (width_m * 0.5 - jamb_w * 0.5)
		var jz: float = local_base_center.z
		var j_tag: String = "L" if sgn < 0.0 else "R"
		var st_jamb: SurfaceTool = SurfaceTool.new()
		st_jamb.begin(Mesh.PRIMITIVE_TRIANGLES)
		_append_box_uv(st_jamb, Vector3(jx, local_base_center.y + jamb_h * 0.5, jz), Vector3(jamb_w, jamb_h, jamb_d), 1.8)
		_append_box_uv(st_jamb, Vector3(jx, local_base_center.y + 0.17, jz), Vector3(jamb_w + 0.07, 0.30, jamb_d + 0.08), 1.4)
		_append_box_uv(st_jamb, Vector3(jx, local_base_center.y + height_m - 0.125, jz), Vector3(jamb_w + 0.08, 0.23, jamb_d + 0.08), 1.4)
		_commit_st_mesh(vis_parent, mats, "%s_StoneJamb%s" % [pname, j_tag], st_jamb, jamb_tex, jamb_tint, static_batch, cutaway_mat)

		if solid_body != null:
			# Generous jamb collider extending slightly into flanking pier so all 5 OBB probes hit solidly
			_add_col_shape(
				solid_body, "%s_JambCol_%d" % [pname, int(sgn)],
				Vector3(jx + sgn * 0.06, local_base_center.y + height_m * 0.5, jz),
				Vector3(jamb_w + 0.28, height_m, jamb_d + 0.12)
			)

	# Stepped Keystone & Arch Voussoir Stones above portal (all X/Y/Z faces separated >= 0.030m!)
	var st_arch: SurfaceTool = SurfaceTool.new()
	st_arch.begin(Mesh.PRIMITIVE_TRIANGLES)
	var key_bot_y: float = local_base_center.y + height_m + 0.06
	var key_top_y: float = local_base_center.y + height_m + (0.63 if door_style == "cathedral" else 0.55)
	_append_box_uv(st_arch, Vector3(local_base_center.x, (key_bot_y + key_top_y) * 0.5, local_base_center.z), Vector3(0.34, key_top_y - key_bot_y, wall_thick + 0.34), 1.2)
	for vs_sgn: float in [-1.0, 1.0]:
		var vx1: float = local_base_center.x + vs_sgn * (width_m * 0.22)
		var vx2: float = local_base_center.x + vs_sgn * (width_m * 0.40)
		var v1_bot: float = local_base_center.y + height_m + 0.07
		var v1_top: float = local_base_center.y + height_m + 0.51
		var v2_bot: float = local_base_center.y + height_m + 0.09
		var v2_top: float = local_base_center.y + height_m + 0.41
		_append_box_uv(st_arch, Vector3(vx1, (v1_bot + v1_top) * 0.5, local_base_center.z), Vector3(0.28, v1_top - v1_bot, wall_thick + 0.28), 1.2)
		_append_box_uv(st_arch, Vector3(vx2, (v2_bot + v2_top) * 0.5, local_base_center.z), Vector3(0.26, v2_top - v2_bot, wall_thick + 0.28), 1.2)

	if door_style == "cathedral":
		# Gothic pointed stone tympanum tier & spire finial (strictly clear of keystone & hood!)
		_append_box_uv(st_arch, Vector3(local_base_center.x, local_base_center.y + height_m + 0.65, local_base_center.z), Vector3(width_m * 0.58, 0.20, wall_thick + 0.16), 1.5)
		_append_box_uv(st_arch, Vector3(local_base_center.x, local_base_center.y + height_m + 0.88, local_base_center.z), Vector3(0.20, 0.26, wall_thick + 0.24), 1.2)

	var clear_w_portal: float = maxf(0.80, width_m - jamb_w * 2.0)
	_commit_st_mesh(vis_parent, mats, pname + "_StoneArchTop", st_arch, jamb_tex, jamb_tint, static_batch, cutaway_mat)

	# Separate floor-level stone/oak threshold sill mesh (y in [-0.040, +0.040]) so StoneArchTop AABB
	# stays strictly above lintel for COL2 while bottom door edges seal into the sill!
	var st_thresh: SurfaceTool = SurfaceTool.new()
	st_thresh.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_box_uv(st_thresh, Vector3(local_base_center.x, local_base_center.y, local_base_center.z), Vector3(clear_w_portal, 0.080, wall_thick + 0.10), 1.4)
	_commit_st_mesh(vis_parent, mats, pname + "_ThresholdSill", st_thresh, jamb_tex, jamb_tint, static_batch, cutaway_mat)

	# Portal Lintel Beam (y in [+0.03, +0.29], depth +0.16), Arch Hood Mold (y in [+0.29, +0.45], depth +0.22),
	# and Header Door-Stop Bar (y in [-0.100, -0.040], clear of jamb caps) sealing top door edge!
	var st_lintel: SurfaceTool = SurfaceTool.new()
	st_lintel.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_box_uv(st_lintel, Vector3(local_base_center.x, local_base_center.y + height_m + 0.16, local_base_center.z), Vector3(width_m + 0.34, 0.26, wall_thick + 0.16), 1.8)
	_append_box_uv(st_lintel, Vector3(local_base_center.x, local_base_center.y + height_m + 0.37, local_base_center.z), Vector3(width_m + 0.52, 0.16, wall_thick + 0.22), 1.8)
	_append_box_uv(st_lintel, Vector3(local_base_center.x, local_base_center.y + height_m - 0.070, local_base_center.z), Vector3(maxf(0.40, clear_w_portal - 0.12), 0.060, wall_thick + 0.08), 1.4)
	_commit_st_mesh(vis_parent, mats, pname + "_PortalLintel", st_lintel, lintel_tex, lintel_tint, static_batch, cutaway_mat)


static func _build_auto_door(
	b: Dictionary, mats: R30Materials, vis_parent: Node3D, dname: String,
	local_base_center: Vector3, width_m: float, height_m: float, side: String, swing_sign: float,
	door_style: String = "tavern"
) -> void:
	var root: Node3D = Node3D.new()
	root.name = dname
	root.position = local_base_center
	vis_parent.add_child(root)
	mats.mark_no_batch(root)

	var solid_body: StaticBody3D = b["persistent_solid_body"] as StaticBody3D
	_build_3d_portal_surround(vis_parent, solid_body, mats, dname, local_base_center, width_m, height_m, door_style, false, true, WALL_T)

	var jamb_inset: float = 0.20
	var clear_w: float = maxf(1.20, width_m - jamb_inset * 2.0)
	var leaf_w: float = clear_w * 0.5 - 0.008
	var leaf_h: float = height_m - 0.080

	var piv_l: Node3D = Node3D.new()
	piv_l.name = "HingeL"
	piv_l.position = Vector3(-clear_w * 0.5, 0.0, 0.0)
	root.add_child(piv_l)
	_build_3d_door_leaf(piv_l, mats, "DoorLeafL", 1.0, leaf_w, leaf_h, door_style, false, true)

	var piv_r: Node3D = Node3D.new()
	piv_r.name = "HingeR"
	piv_r.position = Vector3(clear_w * 0.5, 0.0, 0.0)
	root.add_child(piv_r)
	_build_3d_door_leaf(piv_r, mats, "DoorLeafR", -1.0, leaf_w, leaf_h, door_style, false, true)

	# Dedicated closable door collider on building root (disabled when open_ratio >= 0.15)
	var b_root: Node3D = b["root"] as Node3D
	var closed_body: StaticBody3D = _make_body(b_root, dname + "_ClosedCol", LAYER_SOLID, mats)
	_add_col_shape(closed_body, "Shape", local_base_center + Vector3(0.0, height_m * 0.5, 0.0), Vector3(clear_w, height_m, 0.24))

	var ltw: Callable = b["local_to_world"] as Callable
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


static func build_3d_static_door(
	parent: Node3D,
	mats: R30Materials,
	dname: String,
	base_pos: Vector3,
	width_m: float,
	height_m: float,
	yaw_deg: float,
	door_style: String = "tavern",
	add_col: bool = true
) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = dname
	root.position = base_pos
	root.rotation_degrees.y = yaw_deg
	parent.add_child(root)

	var safe_w: float = maxf(1.20, width_m)
	var safe_h: float = maxf(2.00, height_m)
	var jamb_inset: float = 0.20
	var clear_w: float = maxf(0.80, safe_w - jamb_inset * 2.0)
	var leaf_w: float = clear_w * 0.5 - 0.008
	var leaf_h: float = safe_h - 0.080

	_build_3d_portal_surround(root, null, mats, dname, Vector3.ZERO, safe_w, safe_h, door_style, true, false, WALL_T)

	var piv_l: Node3D = Node3D.new()
	piv_l.name = "HingeL"
	piv_l.position = Vector3(-clear_w * 0.5, 0.0, 0.0)
	root.add_child(piv_l)
	_build_3d_door_leaf(piv_l, mats, "DoorLeafL", 1.0, leaf_w, leaf_h, door_style, true, false)

	var piv_r: Node3D = Node3D.new()
	piv_r.name = "HingeR"
	piv_r.position = Vector3(clear_w * 0.5, 0.0, 0.0)
	root.add_child(piv_r)
	_build_3d_door_leaf(piv_r, mats, "DoorLeafR", -1.0, leaf_w, leaf_h, door_style, true, false)

	if add_col:
		var eff_layer: int = LAYER_SOLID | (LAYER_CAMERA_WALL if safe_h >= 2.6 else 0)
		var sb: StaticBody3D = StaticBody3D.new()
		sb.name = dname + "_Col"
		sb.collision_layer = eff_layer
		sb.collision_mask = 0
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.name = "Shape"
		var bx: BoxShape3D = BoxShape3D.new()
		bx.size = Vector3(safe_w + 0.10, safe_h + 0.16, WALL_T + 0.24)
		cs.shape = bx
		cs.position = Vector3(0.0, safe_h * 0.5, 0.0)
		sb.add_child(cs)
		root.add_child(sb)
		mats._register_collider_for_batch(sb, true)

	return root


static func _build_porch_awning_and_sign(
	b: Dictionary, mats: R30Materials, W: float, D: float, wall_h: float,
	door_x: float, door_w: float, door_h: float, door_style: String, sign_kind: String, bid: String
) -> void:
	var f_grp: Node3D = (b["wall_groups"] as Dictionary)["front"] as Node3D
	var solid_body: StaticBody3D = b["persistent_solid_body"] as StaticBody3D
	var z_face: float = D * 0.5

	# Sloped 3D entrance canopy/awning seated cleanly above the 3D stone portal arch & keystone
	var aw_w: float = minf(W - 0.8, door_w + 1.85)
	var aw_y: float = minf(wall_h - 0.25, door_h + 0.86)
	var hw: float = aw_w * 0.5
	var z0: float = z_face + 0.06
	var z1: float = z_face + 1.44
	var y0: float = aw_y
	var y1: float = aw_y - 0.42

	if door_style == "cathedral" or "chapel" in bid:
		# Grand slate-blue Gothic stone entrance gable canopy (solid 0.04m thick slab, cull_back -> zero Z-fight!)
		var cat_y0: float = minf(wall_h - 0.35, door_h + 1.12)
		var cat_y1: float = cat_y0 - 0.48
		var slab_t: float = 0.042
		var st_cat: SurfaceTool = SurfaceTool.new()
		st_cat.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n_cat: Vector3 = Vector3(0.0, z1 - z0, cat_y0 - cat_y1).normalized()
		var t0: Vector3 = Vector3(-hw, cat_y1, z1)
		var t1: Vector3 = Vector3(-hw, cat_y0, z0)
		var t2: Vector3 = Vector3(hw, cat_y0, z0)
		var t3: Vector3 = Vector3(hw, cat_y1, z1)
		var b0: Vector3 = Vector3(-hw, cat_y1 - slab_t, z1)
		var b1: Vector3 = Vector3(-hw, cat_y0 - slab_t, z0)
		var b2: Vector3 = Vector3(hw, cat_y0 - slab_t, z0)
		var b3: Vector3 = Vector3(hw, cat_y1 - slab_t, z1)
		_emit_quad(st_cat, t0, t1, t2, t3, n_cat, Vector2(0, 1.4), Vector2(0, 0), Vector2(aw_w / 2.2, 0), Vector2(aw_w / 2.2, 1.4))
		_emit_quad(st_cat, b3, b2, b1, b0, -n_cat, Vector2(aw_w / 2.2, 1.4), Vector2(aw_w / 2.2, 0), Vector2(0, 0), Vector2(0, 1.4))
		_emit_quad(st_cat, b0, t0, t3, b3, Vector3(0, 0, 1), Vector2(0, 0.08), Vector2(0, 0), Vector2(aw_w / 2.2, 0), Vector2(aw_w / 2.2, 0.08))
		_emit_quad(st_cat, b2, t2, t1, b1, Vector3(0, 0, -1), Vector2(0, 0.08), Vector2(0, 0), Vector2(aw_w / 2.2, 0), Vector2(aw_w / 2.2, 0.08))
		_emit_quad(st_cat, b1, t1, t0, b0, Vector3(-1, 0, 0), Vector2(0, 0.08), Vector2(0, 0), Vector2(1.4, 0), Vector2(1.4, 0.08))
		_emit_quad(st_cat, b3, t3, t2, b2, Vector3(1, 0, 0), Vector2(0, 0.08), Vector2(0, 0), Vector2(1.4, 0), Vector2(1.4, 0.08))
		st_cat.generate_tangents()
		var cat_mesh: ArrayMesh = st_cat.commit()
		if cat_mesh != null and cat_mesh.get_surface_count() > 0:
			cat_mesh.surface_set_material(0, mats.get_cutaway_world_mat("roof_slate_blue", Vector2.ONE, Color(0.92, 0.96, 1.02), false))
		var cat_mi: MeshInstance3D = MeshInstance3D.new()
		cat_mi.name = "CathedralPorticoCanopy"
		cat_mi.mesh = cat_mesh
		cat_mi.position = Vector3(door_x, 0.0, 0.0)
		cat_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		f_grp.add_child(cat_mi)
		y1 = cat_y1
	else:
		var aw_tex: String = "awning_red_cream"
		if "alchemy" in bid or "atelier" in bid:
			aw_tex = "awning_teal_gold"
		elif "bakery" in bid or "harbor" in bid:
			aw_tex = "awning_blue_cream"

		var slab_t: float = 0.042
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n_top: Vector3 = Vector3(0.0, z1 - z0, y0 - y1).normalized()
		var t0: Vector3 = Vector3(-hw, y1, z1)
		var t1: Vector3 = Vector3(-hw, y0, z0)
		var t2: Vector3 = Vector3(hw, y0, z0)
		var t3: Vector3 = Vector3(hw, y1, z1)
		var b0: Vector3 = Vector3(-hw, y1 - slab_t, z1)
		var b1: Vector3 = Vector3(-hw, y0 - slab_t, z0)
		var b2: Vector3 = Vector3(hw, y0 - slab_t, z0)
		var b3: Vector3 = Vector3(hw, y1 - slab_t, z1)
		_emit_quad(st, t0, t1, t2, t3, n_top, Vector2(0, 1.4), Vector2(0, 0), Vector2(aw_w / 1.5, 0), Vector2(aw_w / 1.5, 1.4))
		_emit_quad(st, b3, b2, b1, b0, -n_top, Vector2(aw_w / 1.5, 1.4), Vector2(aw_w / 1.5, 0), Vector2(0, 0), Vector2(0, 1.4))
		_emit_quad(st, b0, t0, t3, b3, Vector3(0, 0, 1), Vector2(0, 0.08), Vector2(0, 0), Vector2(aw_w / 1.5, 0), Vector2(aw_w / 1.5, 0.08))
		_emit_quad(st, b2, t2, t1, b1, Vector3(0, 0, -1), Vector2(0, 0.08), Vector2(0, 0), Vector2(aw_w / 1.5, 0), Vector2(aw_w / 1.5, 0.08))
		_emit_quad(st, b1, t1, t0, b0, Vector3(-1, 0, 0), Vector2(0, 0.08), Vector2(0, 0), Vector2(1.4, 0), Vector2(1.4, 0.08))
		_emit_quad(st, b3, t3, t2, b2, Vector3(1, 0, 0), Vector2(0, 0.08), Vector2(0, 0), Vector2(1.4, 0), Vector2(1.4, 0.08))
		st.generate_tangents()
		var aw_mesh: ArrayMesh = st.commit()
		if aw_mesh != null and aw_mesh.get_surface_count() > 0:
			aw_mesh.surface_set_material(0, mats.get_cutaway_world_mat(aw_tex, Vector2.ONE, Color.WHITE, false))
		var aw_mi: MeshInstance3D = MeshInstance3D.new()
		aw_mi.name = "FrontDoorAwning"
		aw_mi.mesh = aw_mesh
		aw_mi.position = Vector3(door_x, 0.0, 0.0)
		aw_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		f_grp.add_child(aw_mi)

	for sgn: float in [-1.0, 1.0]:
		var bx: float = door_x + sgn * (hw - 0.14)
		_add_vis_box(f_grp, mats, "AwningBracket_%d" % int(sgn), Vector3(bx, y1 - 0.10, (z0 + z1) * 0.5), Vector3(0.10, 0.10, 1.24), "timber_beam_dark", 1.0, Color.WHITE, 0.0, false, true)
		var lx: float = door_x + sgn * (door_w * 0.5 + 0.56)
		var ly: float = minf(door_h - 0.15, 2.45)
		_add_vis_box(f_grp, mats, "PorchLampArm_%d" % int(sgn), Vector3(lx, ly + 0.24, z_face + 0.16), Vector3(0.06, 0.06, 0.28), "timber_beam_dark", 1.0, Color.WHITE, 0.0, false, true)
		R27Props3D.add_3d_lantern(f_grp, mats, "PorchLantern_%d" % int(sgn), Vector3(lx, ly - 0.30, z_face + 0.28), 0.40, 0.50, 1.55, false)
		var pol: OmniLight3D = OmniLight3D.new()
		pol.name = "PorchOmni_%d" % int(sgn)
		pol.position = Vector3(lx, ly - 0.05, z_face + 0.55)
		pol.light_color = Color("#FFCD7A")
		pol.light_energy = 1.45
		pol.omni_range = 8.5
		pol.omni_attenuation = 1.35
		pol.shadow_enabled = false
		f_grp.add_child(pol)

	# 3D Hanging Shop Signboard beside front door
	if not sign_kind.is_empty():
		var sx: float = door_x + minf(W * 0.5 - 0.75, door_w * 0.5 + 1.28)
		var sy: float = minf(wall_h - 0.85, door_h + 0.24)
		var mapped_type: String = "tavern"
		if sign_kind == "smithy" or sign_kind == "forge":
			mapped_type = "forge"
		elif sign_kind == "bakery":
			mapped_type = "bakery"
		elif sign_kind == "alchemy":
			mapped_type = "alchemy"
		elif sign_kind == "guild":
			mapped_type = "guild"
		_add_vis_box(f_grp, mats, "ShopSignBracket", Vector3(sx, sy + 0.72, z_face + 0.42), Vector3(0.10, 0.10, 0.78), "timber_beam_dark", 1.0, Color.WHITE, 0.0, false, true)
		add_shop_sign(f_grp, mats, "ShopHangingSign", Vector3(sx, sy - 0.18, z_face + 0.78), mapped_type, 1.15, 0.92, 0.0, false)

	# Low stone corner planter boxes outside front facade (outside porch clearance, solid collided)
	if W >= 11.5:
		var porch_w: float = minf(W - 0.6, door_w + 1.80)
		for sgn: float in [-1.0, 1.0]:
			var fx: float = sx_outside(door_x, W, door_w, sgn)
			if absf(fx - door_x) > porch_w * 0.5 + 0.95:
				R27Props3D.add_3d_flower_box(b["exterior_root"] as Node3D, mats, "ExtFrontFlower_%d" % int(sgn), Vector3(fx, -FLOOR_PLINTH_Y - 0.03, z_face + 0.48), 1.15, 0.56, 0.0, true)
				_add_col_shape(solid_body, "ExtFrontFlower_Col_%d" % int(sgn), Vector3(fx, -FLOOR_PLINTH_Y + 0.25, z_face + 0.48), Vector3(1.15, 0.56, 0.48))


static func sx_outside(door_x: float, W: float, door_w: float, sgn: float) -> float:
	return clampf(door_x + sgn * (door_w * 0.5 + 2.35), -W * 0.5 + 1.05, W * 0.5 - 1.05)


static func _build_roof_and_chimney(
	b: Dictionary, mats: R30Materials, W: float, D: float, wall_h: float, roof_h: float,
	roof_tex: String, wall_tex: String, plinth_tex: String, has_dormers: bool, has_chimney: bool, chimney_xz: Vector2
) -> void:
	var roof_grp: Node3D = (b["wall_groups"] as Dictionary)["roof"] as Node3D
	var over_w: float = W + 1.10
	var over_d: float = D + 1.10
	var ridge_along_x: bool = W >= D

	var r_mi: MeshInstance3D = mats.add_sloped_roof(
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
		var dx_off: float = minf(W * 0.28, 4.8)
		for sgn_x: float in [-1.0, 1.0]:
			for sgn_z: float in [-1.0, 1.0]:
				var yaw_d: float = 0.0 if sgn_z > 0.0 else 180.0
				R27Props3D.add_3d_roof_dormer(
					roof_grp, mats, "RoofDormer_%d_%d" % [int(sgn_x), int(sgn_z)],
					Vector3(sgn_x * dx_off, wall_h + 0.34, sgn_z * (D * 0.32)), yaw_d, 1.08, roof_tex, wall_tex
				)

	if has_chimney:
		var cx: float = clampf(chimney_xz.x, -W * 0.5 + 0.70, W * 0.5 - 0.70)
		var cz: float = clampf(chimney_xz.y, -D * 0.5 + 0.70, D * 0.5 - 0.70)
		var ch_bot: float = wall_h - 0.10
		var ch_top: float = wall_h + roof_h + 1.15
		var ch_h: float = ch_top - ch_bot
		_add_vis_box(roof_grp, mats, "RoofChimneyStack", Vector3(cx, ch_bot + ch_h * 0.5, cz), Vector3(0.96, ch_h, 0.96), "hearth_brick_stone", 2.5, Color.WHITE, 0.0, false, true)
		_add_vis_box(roof_grp, mats, "RoofChimneyCap", Vector3(cx, ch_top + 0.11, cz), Vector3(1.18, 0.22, 1.18), plinth_tex, 2.0, Color.WHITE, 0.0, false, true)


static func _build_interior_lighting_and_trusses(
	b: Dictionary, mats: R30Materials, W: float, D: float, wall_h: float, has_2f: bool, floor_2f_y: float
) -> void:
	var int_root: Node3D = b["interior_root"] as Node3D
	var w_groups: Dictionary = b["wall_groups"] as Dictionary
	var roof_grp: Node3D = w_groups["roof"] as Node3D

	var n_beams: int = maxi(2, int(round(W / 4.2)))
	for bi: int in range(n_beams):
		var bx: float = lerpf(-W * 0.36, W * 0.36, float(bi) / float(maxi(1, n_beams - 1)))
		_add_vis_box(roof_grp, mats, "RoofTieBeam_%d" % bi, Vector3(bx, wall_h - 0.16, 0.0), Vector3(0.22, 0.24, maxf(1.0, D - 0.80)), "timber_beam_dark", 3.5, Color.WHITE, 0.0, false, true)

	# Belt2F_Beam attached strictly to wall_groups["front"|"back"|"left"|"right"] (NEVER floating!)
	if has_2f:
		for sgn_z: float in [-1.0, 1.0]:
			var fb_grp: Node3D = (w_groups["front"] if sgn_z > 0.0 else w_groups["back"]) as Node3D
			_add_vis_box(fb_grp, mats, "Belt2F_Beam_%d" % int(sgn_z), Vector3(0.0, floor_2f_y - 0.10, sgn_z * (D * 0.5 - 0.44)), Vector3(W - 0.88, 0.20, 0.16), "timber_beam_dark", 3.0, Color.WHITE, 0.0, false, true)
		for sgn_x: float in [-1.0, 1.0]:
			var lr_grp: Node3D = (w_groups["right"] if sgn_x > 0.0 else w_groups["left"]) as Node3D
			_add_vis_box(lr_grp, mats, "Belt2F_SideBeam_%d" % int(sgn_x), Vector3(sgn_x * (W * 0.5 - 0.44), floor_2f_y - 0.10, 0.0), Vector3(0.16, 0.20, D - 1.24), "timber_beam_dark", 3.0, Color.WHITE, 0.0, false, true)

	# Generous warm interior lighting scaled cleanly for 18x14m .. 24x18m halls
	var main_light_y: float = minf(wall_h - 0.85, 3.85 if not has_2f else floor_2f_y - 0.55)
	var light_span: float = maxf(W, D)
	if W >= 14.0:
		for lx: float in [-W * 0.24, W * 0.24]:
			add_indoor_chandelier(b, mats, "AutoChandelier_%.1f" % lx, Vector3(lx, wall_h - 0.24, 0.0), 2.8, light_span * 0.92)
	else:
		add_indoor_chandelier(b, mats, "AutoChandelier_Main", Vector3(0.0, wall_h - 0.24, 0.0), 2.6, light_span * 0.95)

	var fill_pts: Array[Vector3] = [
		Vector3(-W * 0.28, main_light_y * 0.72, -D * 0.24),
		Vector3( W * 0.28, main_light_y * 0.72,  D * 0.22),
	]
	if W >= 18.0:
		fill_pts.append(Vector3(-W * 0.28, main_light_y * 0.72,  D * 0.22))
		fill_pts.append(Vector3( W * 0.28, main_light_y * 0.72, -D * 0.24))
	for fpt: Vector3 in fill_pts:
		var ol: OmniLight3D = OmniLight3D.new()
		ol.name = "WarmFill_%.1f_%.1f" % [fpt.x, fpt.z]
		ol.position = fpt
		ol.light_color = Color("#FFE0A6")
		ol.light_energy = 1.55
		ol.omni_range = maxf(10.0, light_span * 0.76)
		ol.omni_attenuation = 1.22
		ol.shadow_enabled = false
		int_root.add_child(ol)


static func _build_camera_blocker(b: Dictionary, W: float, D: float, wall_h: float) -> void:
	var cbody: StaticBody3D = b["cam_blocker_body"] as StaticBody3D
	_add_col_shape(cbody, "CamBlock_F", Vector3(0.0, wall_h * 0.5, D * 0.5 - WALL_T * 0.5), Vector3(W, wall_h, 0.42))
	_add_col_shape(cbody, "CamBlock_B", Vector3(0.0, wall_h * 0.5, -D * 0.5 + WALL_T * 0.5), Vector3(W, wall_h, 0.42))
	_add_col_shape(cbody, "CamBlock_L", Vector3(-W * 0.5 + WALL_T * 0.5, wall_h * 0.5, 0.0), Vector3(0.42, wall_h, D))
	_add_col_shape(cbody, "CamBlock_R", Vector3(W * 0.5 - WALL_T * 0.5, wall_h * 0.5, 0.0), Vector3(0.42, wall_h, D))


# ---------------------------------------------------------------------------
# Furniture & Interior Structure Helpers (Local Space + Permanent Solid Colliders)
# ---------------------------------------------------------------------------
static func add_walkable_deck(
	b: Dictionary, mats: R30Materials, dname: String, local_center: Vector3, size: Vector3,
	tex_key: String = "wood_planks_oak", tile_m: float = 3.5, tint: Color = Color.WHITE
) -> MeshInstance3D:
	var int_root: Node3D = b["interior_root"] as Node3D
	var walk_body: StaticBody3D = b["persistent_walk_body"] as StaticBody3D
	var mi: MeshInstance3D = _add_vis_box(int_root, mats, dname, local_center, size, tex_key, tile_m, tint, 0.0, true)
	_add_col_shape(walk_body, dname + "_WalkCol", local_center, size)
	return mi


static func add_furniture_box(
	b: Dictionary, mats: R30Materials, fname: String, local_center: Vector3, size: Vector3,
	tex_key: String, tile_m: float = 2.0, tint: Color = Color.WHITE, rot_y_deg: float = 0.0,
	add_col: bool = true, col_layer: int = 2
) -> MeshInstance3D:
	var int_root: Node3D = b["interior_root"] as Node3D
	var mi: MeshInstance3D = _add_vis_box(int_root, mats, fname, local_center, size, tex_key, tile_m, tint, rot_y_deg, true)
	if add_col:
		var body: StaticBody3D = _get_col_body_for_layer(b, col_layer)
		_add_col_shape(body, fname + "_Col", local_center, size, Vector3(0.0, rot_y_deg, 0.0))
	return mi


static func add_table_set(
	b: Dictionary, mats: R30Materials, tname: String, local_base: Vector3, size_xz: Vector2,
	yaw_deg: float = 0.0, with_benches: bool = true, with_mugs: bool = false
) -> void:
	var int_root: Node3D = b["interior_root"] as Node3D
	var solid_body: StaticBody3D = b["persistent_solid_body"] as StaticBody3D
	var fg: Node3D = Node3D.new()
	fg.name = tname
	fg.position = local_base
	fg.rotation_degrees.y = yaw_deg
	int_root.add_child(fg)

	var tw: float = maxf(0.80, size_xz.x)
	var td: float = maxf(0.80, size_xz.y)
	var basis_y: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))

	_add_vis_box(fg, mats, "TableTop", Vector3(0.0, 0.76, 0.0), Vector3(tw, 0.08, td), "wood_oak_furniture", 2.0, Color.WHITE, 0.0, true)
	var lx: float = maxf(0.24, tw * 0.5 - 0.16)
	var lz: float = maxf(0.24, td * 0.5 - 0.16)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_add_vis_box(fg, mats, "Leg_%d_%d" % [int(sx), int(sz)], Vector3(sx * lx, 0.36, sz * lz), Vector3(0.11, 0.72, 0.11), "timber_beam_dark", 1.2, Color.WHITE, 0.0, true)
	_add_col_shape(solid_body, tname + "_TableCol", local_base + basis_y * Vector3(0.0, 0.40, 0.0), Vector3(tw, 0.80, td), Vector3(0.0, yaw_deg, 0.0))

	if with_benches:
		var along_x: bool = tw >= td
		var blen: float = (tw * 0.90) if along_x else (td * 0.90)
		var b_off: float = (td * 0.5 + 0.36) if along_x else (tw * 0.5 + 0.36)
		for sgn: float in [-1.0, 1.0]:
			var bpos: Vector3 = Vector3(0.0, 0.0, sgn * b_off) if along_x else Vector3(sgn * b_off, 0.0, 0.0)
			var bsz: Vector3 = Vector3(blen, 0.08, 0.36) if along_x else Vector3(0.36, 0.08, blen)
			_add_vis_box(fg, mats, "BenchSeat_%d" % int(sgn), bpos + Vector3(0.0, 0.44, 0.0), bsz, "wood_oak_furniture", 2.0, Color.WHITE, 0.0, true)
			var leg_span: float = maxf(0.20, blen * 0.5 - 0.14)
			for ls: float in [-1.0, 1.0]:
				var lpos: Vector3 = bpos + (Vector3(ls * leg_span, 0.20, 0.0) if along_x else Vector3(0.0, 0.20, ls * leg_span))
				var lsz: Vector3 = Vector3(0.10, 0.40, 0.28) if along_x else Vector3(0.28, 0.40, 0.10)
				_add_vis_box(fg, mats, "BenchLeg_%d_%d" % [int(sgn), int(ls)], lpos, lsz, "timber_beam_dark", 1.2, Color.WHITE, 0.0, true)
			var bcol_sz: Vector3 = Vector3(blen, 0.48, 0.36) if along_x else Vector3(0.36, 0.48, blen)
			_add_col_shape(solid_body, "%s_BenchCol_%d" % [tname, int(sgn)], local_base + basis_y * (bpos + Vector3(0.0, 0.24, 0.0)), bcol_sz, Vector3(0.0, yaw_deg, 0.0))

	if with_mugs:
		R27Props3D.add_3d_beer_mugs(fg, mats, tname + "_Mugs", Vector3(tw * 0.18, 0.80, 0.0), 0.95, 15.0)
		R27Props3D.add_3d_lantern(fg, mats, tname + "_Candle", Vector3(-tw * 0.22, 0.80, 0.0), 0.30, 0.38, 1.35, true)


static func add_counter(
	b: Dictionary, mats: R30Materials, cname: String, local_base: Vector3,
	length: float, depth: float, height: float, yaw_deg: float = 0.0, tex_key: String = "wood_oak_furniture"
) -> void:
	var int_root: Node3D = b["interior_root"] as Node3D
	var solid_body: StaticBody3D = b["persistent_solid_body"] as StaticBody3D
	var fg: Node3D = Node3D.new()
	fg.name = cname
	fg.position = local_base
	fg.rotation_degrees.y = yaw_deg
	int_root.add_child(fg)

	var body_h: float = maxf(0.30, height - 0.09)
	_add_vis_box(fg, mats, "CounterBody", Vector3(0.0, body_h * 0.5, 0.0), Vector3(length, body_h, depth), "tavern_wood_wainscot", 2.5, Color.WHITE, 0.0, true)
	_add_vis_box(fg, mats, "CounterTop", Vector3(0.0, body_h + 0.045, 0.0), Vector3(length + 0.14, 0.09, depth + 0.14), tex_key, 2.5, Color.WHITE, 0.0, true)
	var basis_y: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	_add_col_shape(solid_body, cname + "_Col", local_base + basis_y * Vector3(0.0, height * 0.5, 0.0), Vector3(length + 0.14, height, depth + 0.14), Vector3(0.0, yaw_deg, 0.0))


static func add_bookshelf(
	b: Dictionary, mats: R30Materials, sname: String, local_base: Vector3,
	width: float, height: float, yaw_deg: float = 0.0
) -> void:
	var int_root: Node3D = b["interior_root"] as Node3D
	var solid_body: StaticBody3D = b["persistent_solid_body"] as StaticBody3D
	var fg: Node3D = Node3D.new()
	fg.name = sname
	fg.position = local_base
	fg.rotation_degrees.y = yaw_deg
	int_root.add_child(fg)

	var depth: float = 0.52
	_add_vis_box(fg, mats, "CaseFrame", Vector3(0.0, height * 0.5, -0.06), Vector3(width, height, depth - 0.12), "wood_oak_furniture", 2.2, Color.WHITE, 0.0, true)
	_add_vis_box(fg, mats, "Cornice", Vector3(0.0, height + 0.09, 0.0), Vector3(width + 0.12, 0.12, depth + 0.08), "timber_beam_dark", 2.0, Color.WHITE, 0.0, true)
	R27Props3D.add_3d_bookshelf_books(fg, mats, "Books3D", Vector3(0.0, height * 0.5 - 0.10, depth * 0.5 - 0.12), maxf(0.6, width - 0.14), maxf(0.6, height - 0.56), 0.0)
	var basis_y: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	_add_col_shape(solid_body, sname + "_Col", local_base + basis_y * Vector3(0.0, (height + 0.15) * 0.5, 0.0), Vector3(width + 0.08, height + 0.15, depth + 0.06), Vector3(0.0, yaw_deg, 0.0))


static func add_bed(
	b: Dictionary, mats: R30Materials, bname: String, local_base: Vector3,
	yaw_deg: float = 0.0, quilt_tint: Color = Color.WHITE
) -> void:
	var int_root: Node3D = b["interior_root"] as Node3D
	var solid_body: StaticBody3D = b["persistent_solid_body"] as StaticBody3D
	var fg: Node3D = Node3D.new()
	fg.name = bname
	fg.position = local_base
	fg.rotation_degrees.y = yaw_deg
	int_root.add_child(fg)

	_add_vis_box(fg, mats, "BedFrame", Vector3(0.0, 0.21, 0.06), Vector3(1.32, 0.42, 1.94), "wood_oak_furniture", 2.0, Color.WHITE, 0.0, true)
	_add_vis_box(fg, mats, "Headboard", Vector3(0.0, 0.62, -0.97), Vector3(1.38, 1.24, 0.12), "timber_beam_dark", 2.0, Color.WHITE, 0.0, true)
	_add_vis_box(fg, mats, "Quilt", Vector3(0.0, 0.49, 0.24), Vector3(1.24, 0.14, 1.50), "bed_quilt_plaid", 1.8, quilt_tint, 0.0, true)
	_add_vis_box(fg, mats, "Pillow", Vector3(0.0, 0.50, -0.68), Vector3(0.96, 0.16, 0.34), "plaster_timber_cream", 1.0, Color(1.02, 1.00, 0.96), 0.0, true)

	var basis_y: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	_add_col_shape(solid_body, bname + "_BaseCol", local_base + basis_y * Vector3(0.0, 0.30, 0.06), Vector3(1.32, 0.60, 1.94), Vector3(0.0, yaw_deg, 0.0))
	_add_col_shape(solid_body, bname + "_HeadCol", local_base + basis_y * Vector3(0.0, 0.62, -0.97), Vector3(1.38, 1.24, 0.14), Vector3(0.0, yaw_deg, 0.0))


static func add_hearth_fireplace(
	b: Dictionary, mats: R30Materials, hname: String, local_base: Vector3,
	yaw_deg: float = 0.0, scale_f: float = 1.0
) -> OmniLight3D:
	var int_root: Node3D = b["interior_root"] as Node3D
	var solid_body: StaticBody3D = b["persistent_solid_body"] as StaticBody3D
	var fg: Node3D = Node3D.new()
	fg.name = hname
	fg.position = local_base
	fg.rotation_degrees.y = yaw_deg
	int_root.add_child(fg)

	var s: float = maxf(0.65, scale_f)
	var basis_y: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	_add_vis_box(fg, mats, "Apron", Vector3(0.0, 0.07, 0.25 * s), Vector3(2.20 * s, 0.14, 1.65 * s), "stone_foundation", 2.5, Color.WHITE, 0.0, true)
	var box_h: float = 2.10 * s - 0.14
	_add_vis_box(fg, mats, "BackWall", Vector3(0.0, 0.14 + box_h * 0.5, -0.35 * s), Vector3(2.10 * s, box_h, 0.42 * s), "hearth_brick_stone", 2.5, Color.WHITE, 0.0, true)
	for sgn: float in [-1.0, 1.0]:
		_add_vis_box(fg, mats, "Pier_%d" % int(sgn), Vector3(sgn * 0.80 * s, 0.14 + box_h * 0.5, 0.30 * s), Vector3(0.50 * s, box_h, 0.88 * s), "hearth_brick_stone", 2.5, Color.WHITE, 0.0, true)
	_add_vis_box(fg, mats, "Mantel", Vector3(0.0, 2.22 * s, 0.24 * s), Vector3(2.36 * s, 0.24 * s, 1.15 * s), "timber_beam_dark", 2.2, Color.WHITE, 0.0, true)
	var hood_h: float = maxf(1.20, float(b.get("wall_h", 5.6)) - 2.34 * s)
	_add_vis_box(fg, mats, "ChimneyHood", Vector3(0.0, 2.34 * s + hood_h * 0.5, -0.05 * s), Vector3(1.65 * s, hood_h, 0.85 * s), "hearth_brick_stone", 3.0, Color.WHITE, 0.0, true)

	R27Props3D.add_3d_hearth_fire(fg, mats, "HearthFire3D", Vector3(0.0, 0.14, 0.25 * s), s, 0.0)
	_add_col_shape(solid_body, hname + "_Col", local_base + basis_y * Vector3(0.0, 1.50 * s, 0.18 * s), Vector3(2.20 * s, 3.00 * s, 1.50 * s), Vector3(0.0, yaw_deg, 0.0))
	_add_col_shape(solid_body, hname + "_HoodCol", local_base + basis_y * Vector3(0.0, 2.34 * s + hood_h * 0.5, -0.05 * s), Vector3(1.65 * s, hood_h, 0.85 * s), Vector3(0.0, yaw_deg, 0.0))

	var hl: OmniLight3D = OmniLight3D.new()
	hl.name = hname + "_Omni"
	hl.position = Vector3(0.0, 1.15 * s, 1.05 * s)
	hl.light_color = Color("#FF8C36")
	hl.light_energy = 3.2
	hl.omni_range = 12.0
	hl.omni_attenuation = 1.22
	hl.shadow_enabled = false
	fg.add_child(hl)
	(b["flicker_lights"] as Array).append({"light": hl, "base": 3.2, "phase": local_base.x * 0.7 + local_base.z * 0.5})
	return hl


static func add_indoor_chandelier(
	b: Dictionary, mats: R30Materials, lname: String, local_pos: Vector3,
	energy: float = 2.6, range_m: float = 12.0
) -> OmniLight3D:
	var int_root: Node3D = b["interior_root"] as Node3D
	var drop_h: float = clampf(local_pos.y - 2.95, 0.60, 1.55)
	var rad_m: float = clampf(minf(float(b["width"]), float(b["depth"])) * 0.11, 0.80, 1.45)
	var ch: Node3D = R27Props3D.add_3d_wrought_chandelier(int_root, mats, lname, local_pos, drop_h, rad_m, true, energy, range_m, false)
	var ol: OmniLight3D = ch.get_node_or_null("ChandelierLight") as OmniLight3D
	if ol != null:
		(b["flicker_lights"] as Array).append({"light": ol, "base": energy, "phase": local_pos.x * 0.6 + local_pos.z * 0.8})
	return ol


static func add_barrel_cluster(
	b: Dictionary, mats: R30Materials, cname: String, local_base: Vector3,
	count: int = 3, yaw_deg: float = 0.0
) -> void:
	var int_root: Node3D = b["interior_root"] as Node3D
	var solid_body: StaticBody3D = b["persistent_solid_body"] as StaticBody3D
	var fg: Node3D = Node3D.new()
	fg.name = cname
	fg.position = local_base
	fg.rotation_degrees.y = yaw_deg
	int_root.add_child(fg)

	var offsets: Array[Vector3] = [
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.94, 0.0, 0.18),
		Vector3(0.42, 0.0, -0.92),
		Vector3(-0.92, 0.0, -0.24),
		Vector3(0.04, 0.90, 0.03),
	]
	var basis_y: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var n: int = clampi(count, 1, offsets.size())
	for i: int in range(n):
		var off: Vector3 = offsets[i]
		var bn: String = "Barrel_%d" % i
		var hoop_shift: float = 0.0 if (i == 0 or i == 4) else (0.045 if (i % 2 == 1) else -0.045)
		_add_vis_box(fg, mats, bn + "_Body", off + Vector3(0.0, 0.45, 0.0), Vector3(0.66, 0.90, 0.66), "wood_oak_furniture", 1.5, Color(0.92, 0.84, 0.74), float(i * 22), true)
		_add_vis_box(fg, mats, bn + "_HoopLo", off + Vector3(0.0, 0.22 + hoop_shift, 0.0), Vector3(0.73, 0.08, 0.73), "curb_stone", 1.0, Color(0.32, 0.34, 0.38), float(i * 22), true)
		_add_vis_box(fg, mats, bn + "_HoopHi", off + Vector3(0.0, 0.72 - hoop_shift, 0.0), Vector3(0.73, 0.08, 0.73), "curb_stone", 1.0, Color(0.32, 0.34, 0.38), float(i * 22), true)
		_add_cyl_col_shape(solid_body, "%s_Col_%d" % [cname, i], local_base + basis_y * (off + Vector3(0.0, 0.45, 0.0)), 0.39, 0.90)


static func add_crate_stack(
	b: Dictionary, mats: R30Materials, cname: String, local_base: Vector3, yaw_deg: float = 0.0,
	tex_key: String = "market_fruit_crates", crate_tint: Color = Color.WHITE
) -> void:
	var int_root: Node3D = b["interior_root"] as Node3D
	var solid_body: StaticBody3D = b["persistent_solid_body"] as StaticBody3D
	var fg: Node3D = Node3D.new()
	fg.name = cname
	fg.position = local_base
	fg.rotation_degrees.y = yaw_deg
	int_root.add_child(fg)

	var basis_y: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var t0: String = "wood_oak_furniture" if tex_key == "market_fruit_crates" else tex_key
	var t2: String = "harbor_wood_pier" if tex_key == "market_fruit_crates" else tex_key
	var crates: Array = [
		[Vector3(-0.36, 0.36, 0.0), Vector3(0.72, 0.72, 0.72), 4.0, t0],
		[Vector3(0.42, 0.34, 0.14), Vector3(0.68, 0.68, 0.68), -8.0, tex_key],
		[Vector3(-0.04, 1.02, 0.06), Vector3(0.60, 0.60, 0.60), 14.0, t2],
	]
	for i: int in range(crates.size()):
		var ca: Array = crates[i] as Array
		var pos: Vector3 = ca[0] as Vector3
		var sz: Vector3 = ca[1] as Vector3
		var cy: float = float(ca[2])
		_add_vis_box(fg, mats, "Crate_%d" % i, pos, sz, str(ca[3]), 1.6, crate_tint, cy, true)
		_add_col_shape(solid_body, "%s_Col_%d" % [cname, i], local_base + basis_y * pos, sz, Vector3(0.0, yaw_deg + cy, 0.0))


static func add_rug(
	b: Dictionary, mats: R30Materials, rname: String, local_base: Vector3,
	size_xz: Vector2, yaw_deg: float = 0.0, tint: Color = Color(0.76, 0.24, 0.20)
) -> void:
	# 5-face woven carpet rising to local_base.y + 0.035m (NO bottom face -> zero Z-fight!).
	var int_root: Node3D = b["interior_root"] as Node3D
	var hx: float = maxf(0.30, size_xz.x * 0.5)
	var hz: float = maxf(0.30, size_xz.y * 0.5)
	var top_y: float = 0.035
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var u: float = size_xz.x / 2.4
	var v: float = size_xz.y / 2.4
	var t00: Vector3 = Vector3(-hx, top_y, -hz)
	var t10: Vector3 = Vector3(hx, top_y, -hz)
	var t11: Vector3 = Vector3(hx, top_y, hz)
	var t01: Vector3 = Vector3(-hx, top_y, hz)
	var b00: Vector3 = Vector3(-hx, 0.0, -hz)
	var b10: Vector3 = Vector3(hx, 0.0, -hz)
	var b11: Vector3 = Vector3(hx, 0.0, hz)
	var b01: Vector3 = Vector3(-hx, 0.0, hz)
	_emit_quad(st, t00, t10, t11, t01, Vector3.UP, Vector2(0, 0), Vector2(u, 0), Vector2(u, v), Vector2(0, v))
	_emit_quad(st, b01, t01, t11, b11, Vector3(0, 0, 1), Vector2(0, 0.05), Vector2(0, 0), Vector2(u, 0), Vector2(u, 0.05))
	_emit_quad(st, b10, t10, t00, b00, Vector3(0, 0, -1), Vector2(0, 0.05), Vector2(0, 0), Vector2(u, 0), Vector2(u, 0.05))
	_emit_quad(st, b11, t11, t10, b10, Vector3(1, 0, 0), Vector2(0, 0.05), Vector2(0, 0), Vector2(v, 0), Vector2(v, 0.05))
	_emit_quad(st, b00, t00, t01, b01, Vector3(-1, 0, 0), Vector2(0, 0.05), Vector2(0, 0), Vector2(v, 0), Vector2(v, 0.05))
	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	var mat: ShaderMaterial = mats.get_world_mat("rug_crimson_gold", Vector2.ONE, tint, false, false)
	if mesh != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, mat)

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = rname
	mi.mesh = mesh
	mi.position = local_base
	mi.rotation_degrees.y = yaw_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	int_root.add_child(mi)
	mats._register_mesh_for_batch(mi, true)


static func add_interior_stair(
	b: Dictionary, mats: R30Materials, sname: String,
	local_start: Vector3, local_end: Vector3, width: float, steps: int = 12
) -> void:
	var int_root: Node3D = b["interior_root"] as Node3D
	var walk_body: StaticBody3D = b["persistent_walk_body"] as StaticBody3D
	var rail_body: StaticBody3D = b["persistent_rail_body"] as StaticBody3D

	mats.add_stair_flight(int_root, sname, local_start, local_end, width, steps, "wood_oak_furniture", "tavern_wood_wainscot", 2.0, false, true)

	var delta: Vector3 = local_end - local_start
	var rise: float = delta.y
	var horiz: Vector2 = Vector2(delta.x, delta.z)
	var run: float = maxf(0.25, horiz.length())
	var fwd: Vector3 = Vector3(horiz.x, 0.0, horiz.y).normalized()
	var yaw_rad: float = atan2(-fwd.x, -fwd.z)
	var pitch: float = atan2(rise, run)
	var slope_len: float = sqrt(run * run + rise * rise)
	var stair_basis: Basis = Basis(Vector3.UP, yaw_rad) * Basis(Vector3.RIGHT, pitch)

	var ramp_thick: float = 0.28
	var ramp_n: Vector3 = Vector3(0.0, cos(pitch), sin(pitch))
	var ramp_local: Vector3 = Vector3(0.0, rise * 0.5, -run * 0.5) - ramp_n * (ramp_thick * 0.5 - 0.03)
	var r_cs: CollisionShape3D = CollisionShape3D.new()
	r_cs.name = sname + "_RampCol"
	var r_bx: BoxShape3D = BoxShape3D.new()
	r_bx.size = Vector3(width, ramp_thick, slope_len + 0.16)
	r_cs.shape = r_bx
	r_cs.transform = Transform3D(stair_basis, local_start + Basis(Vector3.UP, yaw_rad) * ramp_local)
	walk_body.add_child(r_cs)

	for sgn: float in [-1.0, 1.0]:
		var sx: float = sgn * (width * 0.5 + 0.07)
		var rail_local: Vector3 = Vector3(sx, rise * 0.5 + 0.92, -run * 0.5)
		var rail_mi: MeshInstance3D = MeshInstance3D.new()
		rail_mi.name = "%s_Handrail_%d" % [sname, int(sgn)]
		rail_mi.mesh = mats.make_box_mesh(Vector3(0.10, 0.10, slope_len + 0.16), "timber_beam_dark", 2.0)
		rail_mi.transform = Transform3D(stair_basis, local_start + Basis(Vector3.UP, yaw_rad) * rail_local)
		rail_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		int_root.add_child(rail_mi)
		mats._register_mesh_for_batch(rail_mi, true)

		for pi: int in range(4):
			var pt: float = float(pi) / 3.0
			var p_pos: Vector3 = local_start + Basis(Vector3.UP, yaw_rad) * Vector3(sx, pt * rise + 0.46, -pt * run)
			_add_vis_box(int_root, mats, "%s_Post_%d_%d" % [sname, int(sgn), pi], p_pos, Vector3(0.10, 0.92, 0.10), "timber_beam_dark", 1.2, Color.WHITE, rad_to_deg(yaw_rad), true)

		var g_cs: CollisionShape3D = CollisionShape3D.new()
		g_cs.name = "%s_RailCol_%d" % [sname, int(sgn)]
		var g_bx: BoxShape3D = BoxShape3D.new()
		g_bx.size = Vector3(0.16, 1.15, slope_len)
		g_cs.shape = g_bx
		g_cs.transform = Transform3D(stair_basis, local_start + Basis(Vector3.UP, yaw_rad) * Vector3(sx, rise * 0.5 + 0.56, -run * 0.5))
		rail_body.add_child(g_cs)


# ---------------------------------------------------------------------------
# Zero-Z-Fight Hanging Signs, Pennant Banners & Heraldic Wall Shields
# ---------------------------------------------------------------------------
static func add_shop_sign(
	parent: Node3D,
	mats: R30Materials,
	s_name: String,
	base_pos: Vector3,
	sign_type: String,
	width_m: float = 1.15,
	height_m: float = 0.95,
	yaw_deg: float = 0.0,
	static_batch: bool = true
) -> Node3D:
	var g: Node3D = Node3D.new()
	g.name = s_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	if not static_batch:
		mats.mark_no_batch(g)

	var iron: Color = Color(0.28, 0.28, 0.30)
	var brass: Color = Color(1.22, 0.98, 0.48)
	var board_h: float = height_m * 0.72
	var board_y: float = height_m * 0.42
	var cut: bool = not static_batch

	_add_vis_box(g, mats, "IronBracket", Vector3(0.0, height_m * 0.92, 0.0), Vector3(width_m + 0.18, 0.07, 0.07), "timber_beam_dark", 1.0, iron, 0.0, static_batch, cut)
	var ch_top: float = height_m * 0.92 - 0.035
	var ch_bot: float = board_y + board_h * 0.5
	var ch_h: float = maxf(0.04, ch_top - ch_bot)
	for sgn: float in [-1.0, 1.0]:
		_add_vis_box(g, mats, "Chain_%d" % int(sgn), Vector3(sgn * width_m * 0.36, (ch_top + ch_bot) * 0.5, 0.0), Vector3(0.04, ch_h, 0.04), "stone_foundation", 0.6, iron, 0.0, static_batch, cut)

	# Frame depth 0.08 vs BoardFace depth 0.15 -> 0.035m proud on both front & back
	_add_vis_box(g, mats, "BoardFrame", Vector3(0.0, board_y, 0.0), Vector3(width_m, board_h, 0.08), "timber_beam_dark", 1.2, Color.WHITE, 0.0, static_batch, cut)
	_add_vis_box(g, mats, "BoardFace", Vector3(0.0, board_y, 0.0), Vector3(width_m - 0.16, board_h - 0.16, 0.15), "plaster_timber_cream", 1.2, Color(1.04, 0.98, 0.88), 0.0, static_batch, cut, 0.16)

	# Raised 3D icon layers >= 0.04m proud of BoardFace (depth >= 0.23m)
	if sign_type == "forge":
		_add_vis_box(g, mats, "AnvilBase", Vector3(0.0, board_y - 0.12, 0.0), Vector3(width_m * 0.40, 0.13, 0.23), "stone_foundation", 0.8, Color(0.45, 0.48, 0.54), 0.0, static_batch, cut)
		var blade: MeshInstance3D = _add_vis_box(g, mats, "SwordBlade", Vector3(0.04, board_y + 0.09, 0.0), Vector3(width_m * 0.52, 0.08, 0.23), "curb_stone", 0.8, Color(0.95, 0.98, 1.05), 0.0, static_batch, cut)
		blade.rotation_degrees.z = 26.0
		var guard: MeshInstance3D = _add_vis_box(g, mats, "SwordGuard", Vector3(-0.14, board_y + 0.01, 0.0), Vector3(0.06, 0.20, 0.31), "wood_oak_furniture", 0.6, brass, 0.0, static_batch, cut)
		guard.rotation_degrees.z = 26.0
	elif sign_type == "bakery":
		var loaf: MeshInstance3D = _add_vis_box(g, mats, "BreadLoaf", Vector3(0.0, board_y - 0.05, 0.0), Vector3(width_m * 0.42, 0.14, 0.23), "plaster_warm_ochre", 0.8, Color(1.10, 0.82, 0.36), 0.0, static_batch, cut)
		loaf.rotation_degrees.z = 10.0
		var stalk: MeshInstance3D = _add_vis_box(g, mats, "WheatStalk", Vector3(0.0, board_y + 0.13, 0.0), Vector3(width_m * 0.46, 0.06, 0.24), "grass_terrace_wheat", 0.8, Color(1.16, 0.96, 0.44), 0.0, static_batch, cut)
		stalk.rotation_degrees.z = -12.0
	elif sign_type == "alchemy":
		var bulb: MeshInstance3D = _add_vis_box(g, mats, "PotionBulb", Vector3(0.0, board_y - 0.08, 0.0), Vector3(0.21, 0.21, 0.23), "plaster_sage_trim", 0.7, Color(0.42, 1.04, 0.72), 0.0, static_batch, cut, 0.45)
		bulb.rotation_degrees.z = 45.0
		_add_vis_box(g, mats, "PotionNeck", Vector3(0.0, board_y + 0.14, 0.0), Vector3(0.09, 0.11, 0.23), "plaster_timber_cream", 0.6, Color(0.86, 0.98, 0.94), 0.0, static_batch, cut)
	elif sign_type == "guild":
		var star: MeshInstance3D = _add_vis_box(g, mats, "GuildCrestDiamond", Vector3(0.0, board_y, 0.0), Vector3(0.26, 0.26, 0.23), "wood_oak_furniture", 0.6, brass, 0.0, static_batch, cut)
		star.rotation_degrees.z = 45.0
		_add_vis_box(g, mats, "GuildCrestCore", Vector3(0.0, board_y, 0.0), Vector3(0.12, 0.12, 0.31), "roof_slate_blue", 0.5, Color(0.76, 0.92, 1.12), 0.0, static_batch, cut)
	else:
		_add_vis_box(g, mats, "MugIcon", Vector3(0.0, board_y - 0.04, 0.0), Vector3(0.25, 0.28, 0.23), "wood_oak_furniture", 0.8, brass, 0.0, static_batch, cut)
		_add_vis_box(g, mats, "MugFoam", Vector3(0.0, board_y + 0.145, 0.0), Vector3(0.29, 0.09, 0.31), "plaster_timber_cream", 0.5, Color(1.06, 1.02, 0.94), 0.0, static_batch, cut)
	return g


static func add_pennant_banner(
	parent: Node3D,
	mats: R30Materials,
	b_name: String,
	base_pos: Vector3,
	width_m: float = 0.78,
	height_m: float = 1.35,
	yaw_deg: float = 0.0,
	color_style: String = "crimson_gold",
	static_batch: bool = true
) -> Node3D:
	var g: Node3D = Node3D.new()
	g.name = b_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	if not static_batch:
		mats.mark_no_batch(g)

	var tex_k: String = "awning_red_cream"
	var cloth_tint: Color = Color(1.02, 0.94, 0.88)
	var trim_tint: Color = Color(1.24, 1.00, 0.48)
	if color_style == "chapel_blue":
		tex_k = "awning_blue_cream"
		cloth_tint = Color(0.96, 1.02, 1.10)
	elif color_style == "teal_festival":
		tex_k = "awning_teal_gold"
		cloth_tint = Color(0.98, 1.00, 0.96)

	var cut: bool = not static_batch
	var bar_y: float = height_m - 0.05
	_add_vis_box(g, mats, "Crossbar", Vector3(0.0, bar_y, 0.0), Vector3(width_m + 0.12, 0.07, 0.07), "timber_beam_dark", 1.0, Color.WHITE, 0.0, static_batch, cut)
	for sgn: float in [-1.0, 1.0]:
		_add_vis_box(g, mats, "Finial_%d" % int(sgn), Vector3(sgn * (width_m * 0.5 + 0.105), bar_y, 0.0), Vector3(0.09, 0.11, 0.11), "wood_oak_furniture", 0.6, trim_tint, 0.0, static_batch, cut)

	var upper_h: float = height_m * 0.62
	var upper_top: float = bar_y - 0.035
	var upper_bot: float = upper_top - upper_h
	var tail_top: float = maxf(0.08, upper_bot - 0.04)
	_add_vis_box(g, mats, "ClothMain", Vector3(0.0, (upper_top + upper_bot) * 0.5, 0.0), Vector3(width_m, upper_h, 0.04), tex_k, 1.5, cloth_tint, 0.0, static_batch, cut)
	_add_vis_box(g, mats, "ClothTail", Vector3(0.0, tail_top * 0.5, 0.0), Vector3(width_m * 0.62, tail_top, 0.04), tex_k, 1.5, cloth_tint, 0.0, static_batch, cut)
	_add_vis_box(g, mats, "GoldBand", Vector3(0.0, (upper_bot + tail_top) * 0.5, 0.0), Vector3(width_m + 0.06, 0.09, 0.12), "wood_oak_furniture", 0.6, trim_tint, 0.0, static_batch, cut)
	var crest: MeshInstance3D = _add_vis_box(g, mats, "CrestDiamond", Vector3(0.0, upper_bot + upper_h * 0.54, 0.0), Vector3(width_m * 0.25, width_m * 0.25, 0.12), "wood_oak_furniture", 0.5, trim_tint, 0.0, static_batch, cut)
	crest.rotation_degrees.z = 45.0
	return g


static func add_chapel_banner(
	parent: Node3D,
	mats: R30Materials,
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
	mats: R30Materials,
	w_name: String,
	base_pos: Vector3,
	width_m: float = 1.05,
	height_m: float = 1.22,
	yaw_deg: float = 0.0,
	static_batch: bool = true
) -> Node3D:
	var g: Node3D = Node3D.new()
	g.name = w_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	if not static_batch:
		mats.mark_no_batch(g)

	var cy: float = height_m * 0.5
	var steel: Color = Color(0.86, 0.90, 0.96)
	var brass: Color = Color(1.22, 0.98, 0.46)
	var cut: bool = not static_batch

	# Crossed broadswords separated by >= 0.04m in Z from each other and from ShieldBody [0.04, 0.13]
	for sgn: float in [-1.0, 1.0]:
		var bz: float = -0.055 if sgn < 0.0 else -0.015
		var blade: MeshInstance3D = _add_vis_box(g, mats, "SwordBlade_%d" % int(sgn), Vector3(0.0, cy, bz), Vector3(0.09, height_m * 1.15, 0.036), "curb_stone", 0.8, steel, 0.0, static_batch, cut)
		blade.rotation_degrees.z = sgn * 36.0
		var guard: MeshInstance3D = _add_vis_box(g, mats, "SwordGuard_%d" % int(sgn), Vector3(-sgn * 0.24, cy + 0.32, bz), Vector3(0.28, 0.06, 0.115), "wood_oak_furniture", 0.5, brass, 0.0, static_batch, cut)
		guard.rotation_degrees.z = sgn * 36.0

	var hw: float = width_m * 0.34
	var y_top: float = cy + height_m * 0.35
	var y_mid: float = cy - height_m * 0.05
	var y_tip: float = cy - height_m * 0.44
	var zf: float = 0.13
	var zb: float = 0.04
	var pts: Array[Vector2] = [
		Vector2(-hw, y_top),
		Vector2(hw, y_top),
		Vector2(hw * 0.86, y_mid),
		Vector2(0.0, y_tip),
		Vector2(-hw * 0.86, y_mid),
	]
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cf: Vector3 = Vector3(0.0, cy, zf)
	var cb: Vector3 = Vector3(0.0, cy, zb)
	for i: int in range(pts.size()):
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[(i + 1) % pts.size()]
		_emit_tri(st, cf, Vector3(p0.x, p0.y, zf), Vector3(p1.x, p1.y, zf), Vector3(0, 0, 1), Vector2(0.5, 0.5), Vector2(p0.x + 0.5, p0.y), Vector2(p1.x + 0.5, p1.y))
		_emit_tri(st, cb, Vector3(p1.x, p1.y, zb), Vector3(p0.x, p0.y, zb), Vector3(0, 0, -1), Vector2(0.5, 0.5), Vector2(p1.x + 0.5, p1.y), Vector2(p0.x + 0.5, p0.y))
		var edge_n: Vector3 = Vector3(p0.y - p1.y, p1.x - p0.x, 0.0).normalized()
		_emit_quad(st, Vector3(p0.x, p0.y, zb), Vector3(p1.x, p1.y, zb), Vector3(p1.x, p1.y, zf), Vector3(p0.x, p0.y, zf), edge_n, Vector2(0, 0), Vector2(0.4, 0), Vector2(0.4, 0.1), Vector2(0, 0.1))
	st.generate_tangents()
	var smesh: ArrayMesh = st.commit()
	var smat: ShaderMaterial = mats.get_cutaway_world_mat("roof_slate_blue", Vector2.ONE, Color(0.84, 0.92, 1.05), false) if cut else mats.get_world_mat("roof_slate_blue", Vector2.ONE, Color(0.84, 0.92, 1.05), false, false)
	if smesh != null and smesh.get_surface_count() > 0:
		smesh.surface_set_material(0, smat)
	var smi: MeshInstance3D = MeshInstance3D.new()
	smi.name = "ShieldBody"
	smi.mesh = smesh
	smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	smi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	g.add_child(smi)
	mats._register_mesh_for_batch(smi, static_batch)

	_add_vis_box(g, mats, "ShieldBoss", Vector3(0.0, cy + 0.04, 0.17), Vector3(0.16, 0.16, 0.08), "wood_oak_furniture", 0.6, brass, 0.0, static_batch, cut)
	return g


# ---------------------------------------------------------------------------
# Per-Frame Automatic Doors, Building-Local Cutaway & Camera Reveal
# ---------------------------------------------------------------------------
static func _apply_reveal(grp: Node3D, blend: float, slide_offset: Vector3) -> void:
	if grp == null or not is_instance_valid(grp):
		return
	var t: float = clampf(blend, 0.0, 1.0)
	var ease: float = t * t * (3.0 - 2.0 * t)
	grp.position = slide_offset * ease
	grp.visible = t < 0.99


static func update_building_state(
	b: Dictionary, player_pos: Vector3, party_pos: Array[Vector3], cam_pos: Vector3, dt: float
) -> Dictionary:
	var wtl: Callable = b["world_to_local"] as Callable
	var p_loc: Vector3 = wtl.call(player_pos) as Vector3
	var cam_loc: Vector3 = wtl.call(cam_pos) as Vector3

	var W: float = float(b["width"])
	var D: float = float(b["depth"])
	var wall_h: float = float(b["wall_h"])
	var roof_h: float = float(b["roof_h"])
	var has_2f: bool = bool(b["has_second_floor"])
	var floor_2f_y: float = float(b["floor_2f_y"])

	var step_dt: float = clampf(dt, 0.0, 0.1)
	var flicker_list: Array = b["flicker_lights"] as Array
	var anim_t: float = float(b.get("anim_t", 0.0)) + step_dt
	b["anim_t"] = anim_t
	for fl_v: Variant in flicker_list:
		var fld: Dictionary = fl_v as Dictionary
		var ol: OmniLight3D = fld["light"] as OmniLight3D
		if ol != null and is_instance_valid(ol):
			ol.light_energy = float(fld["base"]) * (0.95 + 0.05 * sin(anim_t * 5.2 + float(fld["phase"])))

	var all_party: Array[Vector3] = [player_pos]
	for pp: Vector3 in party_pos:
		all_party.append(pp)

	var any_near_door: bool = false
	for d_raw: Variant in (b["doors"] as Array):
		var d: Dictionary = d_raw as Dictionary
		var dpos: Vector3 = d["world_pos"] as Vector3
		var is_open: bool = bool(d["is_open"])
		var trig: float = DOOR_RELEASE_DIST if is_open else DOOR_TRIGGER_DIST
		var near: bool = false
		for p: Vector3 in all_party:
			if absf(p.y - dpos.y) <= 2.40 and Vector2(p.x - dpos.x, p.z - dpos.z).length() <= trig:
				near = true
				break
		if near:
			any_near_door = true
		d["is_open"] = near

		var ratio: float = float(d["open_ratio"])
		if dt >= 0.45:
			ratio = 1.0 if near else 0.0
		else:
			var rate: float = step_dt / (DOOR_OPEN_SEC if near else DOOR_CLOSE_SEC)
			ratio = move_toward(ratio, 1.0 if near else 0.0, rate)
		d["open_ratio"] = ratio

		var ease: float = ratio * ratio * (3.0 - 2.0 * ratio)
		var open_rad: float = deg_to_rad(92.0) * ease * float(d["swing_sign"])
		var piv_l: Node3D = d["piv_l"] as Node3D
		var piv_r: Node3D = d["piv_r"] as Node3D
		if piv_l != null:
			piv_l.rotation.y = open_rad
		if piv_r != null:
			piv_r.rotation.y = -open_rad
		var cbody: StaticBody3D = d["closed_body"] as StaticBody3D
		if cbody != null:
			cbody.collision_layer = LAYER_SOLID if ratio < 0.15 else 0

	var hw: float = W * 0.5 - 0.12
	var hd: float = D * 0.5 - 0.12
	var valid_y: bool = p_loc.y >= -0.50 and p_loc.y <= (wall_h + roof_h)
	var was_in: bool = bool(b["in_building"])
	var in_b: bool = false
	if was_in:
		in_b = absf(p_loc.x) <= (hw + HYST_XZ) and absf(p_loc.z) <= (hd + HYST_XZ) and valid_y
	else:
		in_b = absf(p_loc.x) <= hw and absf(p_loc.z) <= hd and valid_y
	b["in_building"] = in_b

	var floor_idx: int = int(b["floor_idx"])
	if has_2f:
		if floor_idx == 0 and p_loc.y >= (floor_2f_y - 0.65):
			floor_idx = 1
		elif floor_idx == 1 and p_loc.y <= (floor_2f_y - 1.15):
			floor_idx = 0
	else:
		floor_idx = 0
	b["floor_idx"] = floor_idx

	var cam_xz: Vector2 = Vector2(cam_loc.x, cam_loc.z)
	var cam_dir: Vector2 = cam_xz.normalized() if cam_xz.length() > 0.01 else Vector2(0.0, 1.0)
	var hide_flags: Dictionary = b["wall_hide_flags"] as Dictionary
	var dots: Dictionary = {
		"front": cam_dir.y,
		"back": -cam_dir.y,
		"right": cam_dir.x,
		"left": -cam_dir.x,
	}
	for side_k: String in ["front", "back", "left", "right"]:
		var dval: float = float(dots[side_k])
		if bool(hide_flags[side_k]):
			hide_flags[side_k] = dval > 0.16
		else:
			hide_flags[side_k] = dval > 0.28

	var wall_blends: Dictionary = b["wall_blends"] as Dictionary
	var targets: Dictionary = {
		"front": 1.0 if (in_b and bool(hide_flags["front"])) else 0.0,
		"back": 1.0 if (in_b and bool(hide_flags["back"])) else 0.0,
		"left": 1.0 if (in_b and bool(hide_flags["left"])) else 0.0,
		"right": 1.0 if (in_b and bool(hide_flags["right"])) else 0.0,
		"roof": 1.0 if in_b else 0.0,
	}

	var indoor_target: float = 1.0 if in_b else 0.0
	var indoor_blend: float = float(b["indoor_blend"])
	if dt >= 0.45:
		for k: String in targets.keys():
			wall_blends[k] = float(targets[k])
		indoor_blend = indoor_target
	else:
		var rstep: float = step_dt / REVEAL_SLIDE_SEC
		for k: String in targets.keys():
			wall_blends[k] = move_toward(float(wall_blends[k]), float(targets[k]), rstep)
		indoor_blend = move_toward(indoor_blend, indoor_target, rstep)
	b["indoor_blend"] = indoor_blend

	var wg: Dictionary = b["wall_groups"] as Dictionary
	_apply_reveal(wg["roof"] as Node3D, float(wall_blends["roof"]), Vector3(0.0, roof_h + 2.8, 0.0))
	_apply_reveal(wg["front"] as Node3D, float(wall_blends["front"]), Vector3(0.0, -wall_h - 1.2, 0.0))
	_apply_reveal(wg["back"] as Node3D, float(wall_blends["back"]), Vector3(0.0, -wall_h - 1.2, 0.0))
	_apply_reveal(wg["left"] as Node3D, float(wall_blends["left"]), Vector3(0.0, -wall_h - 1.2, 0.0))
	_apply_reveal(wg["right"] as Node3D, float(wall_blends["right"]), Vector3(0.0, -wall_h - 1.2, 0.0))

	var cam_blocker_body: StaticBody3D = b["cam_blocker_body"] as StaticBody3D
	if cam_blocker_body != null:
		cam_blocker_body.collision_layer = 0 if (in_b or any_near_door) else LAYER_CAMERA_WALL

	var room_title: String = str(b["name_zh"])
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
