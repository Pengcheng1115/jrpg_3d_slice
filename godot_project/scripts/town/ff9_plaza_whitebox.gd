extends Node3D
class_name FF9PlazaWhitebox

const SHADER_OCCLUDER_PATH := "res://shaders/ff9_occluder_catcher.gdshader"
const TOON_SHADER_PATH := "res://shaders/jrpg_toon.gdshader"
const OUTLINE_SHADER_PATH := "res://shaders/jrpg_outline.gdshader"

# Semantic color palette for Cam Occluder ID Pass (sRGB)
const SEMANTIC_COLORS := {
	"ground": Color("#3A4659"),
	"terrace_stairs": Color("#557A95"),
	"fountain": Color("#00E5FF"),
	"oak_tree": Color("#2ECC40"),
	"bakery_tree": Color("#A3E635"),
	"bench": Color("#FFB703"),
	"foreground_lamp": Color("#FF2E93"),
	"inn": Color("#FF8C42"),
	"blacksmith": Color("#9B5DE5"),
	"bakery": Color("#FFD166"),
	"mayor_manor": Color("#F15BB5"),
	"windmill": Color("#8338EC"),
	"north_gate": Color("#E63946"),
	"south_arch": Color("#E07A5F"),
	"inn_courtyard": Color("#F4A261"),
	"smithy_props": Color("#B565F7"),
	"ne_terrace_props": Color("#FF70A6"),
	"clothesline": Color("#4CC9F0"),
}

# Subtle grayscale clay differentiation for clean 3D readability (calibrated for ACES without blowout)
const CLAY_VALUES := {
	"ground": Color("#9A958E"),
	"terrace_stairs": Color("#8E887F"),
	"fountain": Color("#A8A39C"),
	"oak_tree": Color("#697A64"),
	"bakery_tree": Color("#71836A"),
	"bench": Color("#766A5F"),
	"foreground_lamp": Color("#474549"),
	"inn": Color("#968D84"),
	"blacksmith": Color("#8A837C"),
	"bakery": Color("#9C9388"),
	"mayor_manor": Color("#A39C92"),
	"windmill": Color("#999289"),
	"north_gate": Color("#8D877F"),
	"south_arch": Color("#948B80"),
	"inn_courtyard": Color("#8D8276"),
	"smithy_props": Color("#837D78"),
	"ne_terrace_props": Color("#999187"),
	"clothesline": Color("#7C746B"),
}

var whitebox_meshes: Array[MeshInstance3D] = []
var windmill_blades: Node3D = null
var north_exit_area: Area3D = null

var registered_obstacles: Array[Dictionary] = []
var registered_walkables: Array[Dictionary] = []
var anim_anchors: Dictionary = {}

var _part_uid_counter: int = 1
var _catcher_shader: Shader = null


func build_plaza() -> void:
	_catcher_shader = load(SHADER_OCCLUDER_PATH) as Shader
	whitebox_meshes.clear()
	registered_obstacles.clear()
	registered_walkables.clear()
	anim_anchors.clear()
	_part_uid_counter = 1

	anim_anchors["chimneys"] = []
	anim_anchors["clotheslines"] = []
	anim_anchors["trees"] = []

	_build_ground_and_north_terrace()
	_build_north_gate_and_perimeter()
	_build_central_fountain()
	_build_occluder_trees_and_benches()
	_build_foreground_lamps_and_planters()
	_build_inn_sw()
	_build_blacksmith_nw()
	_build_bakery_se()
	_build_mayor_manor_ne()
	_build_windmill_ne()
	_build_south_avenue_cam04()
	_build_inn_courtyard_cam05()
	_build_blacksmith_alley_cam06()
	_build_windmill_terrace_cam07()


func _next_part_id() -> int:
	var uid := _part_uid_counter
	_part_uid_counter += 1
	return uid


func _register_mesh(mi: MeshInstance3D, semantic_id: String, tint_override: Color = Color(-1, -1, -1), custom_part_uid: int = -1) -> void:
	mi.set_meta("semantic_id", semantic_id)
	mi.set_meta("part_uid", custom_part_uid if custom_part_uid > 0 else _next_part_id())
	if tint_override.r >= 0.0:
		mi.set_meta("clay_color", tint_override * 0.78)
	else:
		mi.set_meta("clay_color", CLAY_VALUES.get(semantic_id, Color("#98948D")))
	whitebox_meshes.append(mi)


func _add_box_mesh(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, rot_deg: Vector3, semantic_id: String, tint: Color = Color(-1, -1, -1)) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	_register_mesh(mi, semantic_id, tint)
	return mi


func _add_cyl_mesh(parent: Node3D, node_name: String, r_top: float, r_bot: float, height: float, radial_segs: int, pos: Vector3, rot_deg: Vector3, semantic_id: String, tint: Color = Color(-1, -1, -1)) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = height
	cm.radial_segments = radial_segs
	cm.rings = 1
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	_register_mesh(mi, semantic_id, tint)
	return mi


func _add_sphere_mesh(parent: Node3D, node_name: String, radius: float, scale_vec: Vector3, pos: Vector3, semantic_id: String, tint: Color = Color(-1, -1, -1), shared_part_uid: int = -1) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 16
	sm.rings = 10
	mi.mesh = sm
	mi.position = pos
	mi.scale = scale_vec
	parent.add_child(mi)
	_register_mesh(mi, semantic_id, tint, shared_part_uid)
	return mi


func _add_gable_roof(parent: Node3D, node_name: String, width: float, height: float, depth: float, pos: Vector3, rot_deg: Vector3, semantic_id: String, tint: Color = Color(-1, -1, -1)) -> MeshInstance3D:
	var hw := width * 0.5
	var hd := depth * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)

	var p_fl := Vector3(-hw, 0.0, hd)
	var p_fr := Vector3(hw, 0.0, hd)
	var p_ft := Vector3(0.0, height, hd)
	var p_bl := Vector3(-hw, 0.0, -hd)
	var p_br := Vector3(hw, 0.0, -hd)
	var p_bt := Vector3(0.0, height, -hd)

	_tri(st, p_fl, p_ft, p_fr)
	_tri(st, p_br, p_bt, p_bl)
	_quad(st, p_bl, p_bt, p_ft, p_fl)
	_quad(st, p_fr, p_ft, p_bt, p_br)
	_quad(st, p_fl, p_fr, p_br, p_bl)

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	_register_mesh(mi, semantic_id, tint)
	return mi


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.set_uv(Vector2(0, 0)); st.add_vertex(a)
	st.set_uv(Vector2(1, 0)); st.add_vertex(b)
	st.set_uv(Vector2(0.5, 1)); st.add_vertex(c)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.set_uv(Vector2(0, 0)); st.add_vertex(a)
	st.set_uv(Vector2(1, 0)); st.add_vertex(b)
	st.set_uv(Vector2(1, 1)); st.add_vertex(c)
	st.set_uv(Vector2(0, 0)); st.add_vertex(a)
	st.set_uv(Vector2(1, 1)); st.add_vertex(c)
	st.set_uv(Vector2(0, 1)); st.add_vertex(d)


func _add_static_box_col(parent: Node3D, size: Vector3, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, semantic_id: String = "obstacle", col_name: String = "", is_walkable: bool = false, is_boundary: bool = false) -> StaticBody3D:
	var sb := StaticBody3D.new()
	if not col_name.is_empty():
		sb.name = col_name
	sb.position = pos
	sb.rotation_degrees = rot_deg
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	parent.add_child(sb)

	sb.set_meta("audit_kind", "walkable" if is_walkable else "obstacle")
	sb.set_meta("audit_shape", "box")
	sb.set_meta("audit_size", size)
	sb.set_meta("audit_semantic", semantic_id)
	sb.set_meta("audit_boundary", is_boundary)
	if is_walkable:
		registered_walkables.append({"node": sb, "shape": "box", "size": size, "semantic_id": semantic_id})
	else:
		registered_obstacles.append({"node": sb, "shape": "box", "size": size, "semantic_id": semantic_id, "is_boundary": is_boundary})
	return sb


func _add_static_cyl_col(parent: Node3D, radius: float, height: float, pos: Vector3, semantic_id: String = "obstacle", col_name: String = "") -> StaticBody3D:
	var sb := StaticBody3D.new()
	if not col_name.is_empty():
		sb.name = col_name
	sb.position = pos
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = radius
	cy.height = height
	cs.shape = cy
	sb.add_child(cs)
	parent.add_child(sb)

	sb.set_meta("audit_kind", "obstacle")
	sb.set_meta("audit_shape", "cylinder")
	sb.set_meta("audit_radius", radius)
	sb.set_meta("audit_height", height)
	sb.set_meta("audit_semantic", semantic_id)
	registered_obstacles.append({"node": sb, "shape": "cylinder", "radius": radius, "height": height, "semantic_id": semantic_id, "is_boundary": false})
	return sb


func _add_smooth_ramp_col(parent: Node3D, ramp_name: String, min_x: float, max_x: float, z_low: float, y_low: float, z_high: float, y_high: float, z_flat_end: float = -9999.0) -> void:
	var z_top_back := z_high if z_flat_end < -9000.0 else z_flat_end
	var pts := PackedVector3Array([
		Vector3(min_x, y_low, z_low), Vector3(max_x, y_low, z_low),
		Vector3(min_x, y_high, z_high), Vector3(max_x, y_high, z_high),
		Vector3(min_x, y_high, z_top_back), Vector3(max_x, y_high, z_top_back),
		Vector3(min_x, y_low, z_top_back), Vector3(max_x, y_low, z_top_back),
	])
	var ramp_shape := ConvexPolygonShape3D.new()
	ramp_shape.points = pts
	var ramp_sb := StaticBody3D.new()
	ramp_sb.name = ramp_name
	var ramp_cs := CollisionShape3D.new()
	ramp_cs.shape = ramp_shape
	ramp_sb.add_child(ramp_cs)
	parent.add_child(ramp_sb)
	registered_walkables.append({
		"node": ramp_sb,
		"shape": "ramp",
		"min_x": min_x,
		"max_x": max_x,
		"z_low": z_low,
		"z_high": z_high,
		"y_low": y_low,
		"y_high": y_high,
		"semantic_id": "terrace_stairs"
	})


func _add_smooth_ramp_col_x(parent: Node3D, ramp_name: String, x_low: float, y_low: float, x_high: float, y_high: float, min_z: float, max_z: float) -> void:
	var pts := PackedVector3Array([
		Vector3(x_low, y_low, min_z), Vector3(x_low, y_low, max_z),
		Vector3(x_high, y_high, min_z), Vector3(x_high, y_high, max_z),
		Vector3(x_high, y_low, min_z), Vector3(x_high, y_low, max_z),
	])
	var ramp_shape := ConvexPolygonShape3D.new()
	ramp_shape.points = pts
	var ramp_sb := StaticBody3D.new()
	ramp_sb.name = ramp_name
	var ramp_cs := CollisionShape3D.new()
	ramp_cs.shape = ramp_shape
	ramp_sb.add_child(ramp_cs)
	parent.add_child(ramp_sb)
	registered_walkables.append({
		"node": ramp_sb,
		"shape": "ramp_x",
		"x_low": x_low,
		"x_high": x_high,
		"min_z": min_z,
		"max_z": max_z,
		"y_low": y_low,
		"y_high": y_high,
		"semantic_id": "inn_courtyard"
	})


func _add_catenary_rope(parent: Node3D, rope_name: String, p_a: Vector3, p_b: Vector3, sag: float, semantic_id: String = "clothesline") -> void:
	var segs := 12
	var r := 0.022
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segs):
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var pt0 := p_a.lerp(p_b, t0)
		var pt1 := p_a.lerp(p_b, t1)
		pt0.y -= 4.0 * sag * t0 * (1.0 - t0)
		pt1.y -= 4.0 * sag * t1 * (1.0 - t1)
		var seg_dir := (pt1 - pt0).normalized()
		var side := seg_dir.cross(Vector3.UP)
		if side.length_squared() < 0.001:
			side = Vector3.RIGHT
		side = side.normalized() * r
		var up := Vector3.UP * r
		_quad(st, pt0 - side, pt1 - side, pt1 + side, pt0 + side)
		_quad(st, pt0 - up, pt1 - up, pt1 + up, pt0 + up)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = rope_name
	mi.mesh = st.commit()
	parent.add_child(mi)
	_register_mesh(mi, semantic_id, Color("#7A6955"))


# ---------------------------------------------------------------------------
# 1. Ground y=0.0, North Terrace y=+0.60 (z <= -8.5), 3 Stone Stairways
# ---------------------------------------------------------------------------
func _build_ground_and_north_terrace() -> void:
	var g_root := Node3D.new()
	g_root.name = "GroundAndTerrace"
	add_child(g_root)

	# Main plaza floor y = 0.0 (snug to town stone walls so no floating outer concrete edge shows in side cams)
	_add_box_mesh(g_root, "PlazaFloor", Vector3(35.4, 1.0, 31.0), Vector3(1.1, -0.5, 7.0), Vector3.ZERO, "ground")
	_add_static_box_col(g_root, Vector3(36.0, 1.0, 34.0), Vector3(1.1, -0.5, 7.0), Vector3.ZERO, "ground", "PlazaFloorCol", true)

	# Circular plaza cobblestone ring accents around fountain (subtle low relief h=0.025m)
	_add_cyl_mesh(g_root, "PlazaCenterRing", 4.6, 4.7, 0.03, 32, Vector3(0.0, 0.015, 0.5), Vector3.ZERO, "ground", Color("#CFC9BF"))

	# North stone terrace y = +0.60m (z <= -8.5m, ends cleanly at WestGardenWall & East Overlook balustrade)
	_add_box_mesh(g_root, "NorthTerraceDeck", Vector3(35.4, 0.60, 10.0), Vector3(1.1, 0.30, -13.5), Vector3.ZERO, "terrace_stairs")
	_add_static_box_col(g_root, Vector3(36.0, 0.60, 10.0), Vector3(1.1, 0.30, -13.5), Vector3.ZERO, "terrace_stairs", "NorthTerraceDeckCol", true)

	# Rolling distant countryside hills & meadows strictly OUTSIDE town walls (|x| > 19m)
	_add_sphere_mesh(g_root, "DistantHill_W", 9.0, Vector3(1.8, 0.42, 1.0), Vector3(-12.0, -0.6, -28.0), "ground", Color("#8E9C85"))
	_add_sphere_mesh(g_root, "DistantHill_E", 10.0, Vector3(1.9, 0.46, 1.0), Vector3(11.0, -0.4, -30.0), "ground", Color("#8A9882"))
	_add_sphere_mesh(g_root, "DistantHill_FarE", 8.0, Vector3(1.2, 0.42, 1.6), Vector3(29.5, -0.8, -11.0), "ground", Color("#8C9A84"))
	_add_sphere_mesh(g_root, "DistantMeadow_SE", 8.0, Vector3(1.1, 0.30, 1.5), Vector3(28.0, -1.6, 4.0), "ground", Color("#8F9E86"))
	_add_sphere_mesh(g_root, "DistantMeadow_West", 8.0, Vector3(1.1, 0.34, 1.8), Vector3(-26.5, -1.4, 2.5), "ground", Color("#8D9C85"))
	_add_sphere_mesh(g_root, "DistantHill_South", 11.0, Vector3(2.2, 0.38, 1.0), Vector3(0.0, -0.8, 36.0), "ground", Color("#8E9D85"))

	# Stone retaining walls & balustrades along z = -8.55m (split for Central, West Smithy, and East Terrace stairs)
	var bal_segments := [
		{"tag": "FarW", "x_min": -16.0, "x_max": -11.16},
		{"tag": "MidW", "x_min": -8.24, "x_max": -3.56},
		{"tag": "MidE", "x_min": 3.56, "x_max": 14.64},
	]
	for seg in bal_segments:
		var x0: float = float(seg["x_min"])
		var x1: float = float(seg["x_max"])
		var seg_w := x1 - x0
		var x_mid := (x0 + x1) * 0.5
		var tag: String = str(seg["tag"])
		_add_box_mesh(g_root, "TerraceBalustradeBase_" + tag, Vector3(seg_w, 0.32, 0.42), Vector3(x_mid, 0.76, -8.55), Vector3.ZERO, "terrace_stairs", Color("#B5AEA4"))
		_add_box_mesh(g_root, "TerraceBalustradeTop_" + tag, Vector3(seg_w, 0.14, 0.48), Vector3(x_mid, 1.26, -8.55), Vector3.ZERO, "terrace_stairs", Color("#C6BFB4"))
		_add_static_box_col(g_root, Vector3(seg_w, 1.4, 0.50), Vector3(x_mid, 1.0, -8.55), Vector3.ZERO, "terrace_stairs", "TerraceBalustradeCol_" + tag)

		var num_bal := int(floor((seg_w - 0.6) / 1.12)) + 1
		for i in range(num_bal):
			var bx := x0 + 0.45 + float(i) * 1.12
			if bx <= x1 - 0.35:
				_add_box_mesh(g_root, "Baluster_%s_%d" % [tag, i], Vector3(0.18, 0.36, 0.22), Vector3(bx, 1.01, -8.55), Vector3.ZERO, "terrace_stairs", Color("#C0B9AE"))

	# 1A. Central 4-step wide stone stairs: x in [-3.2, 3.2], z in [-6.5, -8.5]
	_build_4step_stair(g_root, "Central", -3.2, 3.2, -6.5, -8.5)
	_add_smooth_ramp_col(g_root, "CentralStairsRampCollider", -3.2, 3.2, -6.30, 0.0, -8.30, 0.60, -8.55)

	# 1B. West Smithy 4-step stone stairs: x in [-10.8, -8.6], z in [-6.5, -8.5]
	_build_4step_stair(g_root, "WestSmithy", -10.8, -8.6, -6.5, -8.5)
	_add_smooth_ramp_col(g_root, "WestStairsRampCollider", -10.8, -8.6, -6.30, 0.0, -8.30, 0.60, -8.55)

	# 1C. East Terrace 4-step stone stairs: x in [15.0, 17.2], z in [-6.5, -8.5]
	_build_4step_stair(g_root, "EastTerrace", 15.0, 17.2, -6.5, -8.5)
	_add_smooth_ramp_col(g_root, "EastStairsRampCollider", 15.0, 17.2, -6.30, 0.0, -8.30, 0.60, -8.55)


func _build_4step_stair(parent: Node3D, prefix: String, min_x: float, max_x: float, z_front: float, z_back: float) -> void:
	var w := max_x - min_x
	var cx := (min_x + max_x) * 0.5
	var z_mid := (z_front + z_back) * 0.5
	for s in range(4):
		var step_h := 0.15 * float(s + 1)
		var step_z_center := z_front - 0.25 - float(s) * 0.50
		_add_box_mesh(parent, "%sStep_%d" % [prefix, s], Vector3(w, step_h, 0.52), Vector3(cx, step_h * 0.5, step_z_center), Vector3.ZERO, "terrace_stairs", Color("#C9C2B6"))

	for side_idx in range(2):
		var sx := (min_x - 0.18) if side_idx == 0 else (max_x + 0.18)
		var tag := "L" if side_idx == 0 else "R"
		_add_box_mesh(parent, "%sStairCheek_%s" % [prefix, tag], Vector3(0.36, 0.72, 2.2), Vector3(sx, 0.36, z_mid), Vector3.ZERO, "terrace_stairs", Color("#B4ADA3"))
		_add_box_mesh(parent, "%sStairPostFront_%s" % [prefix, tag], Vector3(0.46, 0.92, 0.46), Vector3(sx, 0.46, z_front + 0.12), Vector3.ZERO, "terrace_stairs", Color("#CCC5B9"))
		_add_box_mesh(parent, "%sStairPostTop_%s" % [prefix, tag], Vector3(0.48, 1.48, 0.48), Vector3(sx, 0.74, z_back - 0.05), Vector3.ZERO, "terrace_stairs", Color("#CCC5B9"))
		_add_static_box_col(parent, Vector3(0.46, 1.6, 2.45), Vector3(sx, 0.8, z_mid), Vector3.ZERO, "terrace_stairs", "%sStairPostCol_%s" % [prefix, tag])


# ---------------------------------------------------------------------------
# 2. North Stone Gate (z = -14.8, y = +0.60) + Flanking Walls + Exit Trigger
# ---------------------------------------------------------------------------
func _build_north_gate_and_perimeter() -> void:
	var n_root := Node3D.new()
	n_root.name = "NorthGateAndBounds"
	add_child(n_root)

	var gz := -14.8
	var gy := 0.60

	# Twin Stone Gate Pillars (opening width 3.2m: x in [-1.6, 1.6]) + arched stone voussoirs
	_add_box_mesh(n_root, "GatePillar_L", Vector3(1.2, 4.4, 1.3), Vector3(-2.2, gy + 2.2, gz), Vector3.ZERO, "north_gate")
	_add_box_mesh(n_root, "GatePillar_R", Vector3(1.2, 4.4, 1.3), Vector3(2.2, gy + 2.2, gz), Vector3.ZERO, "north_gate")
	_add_box_mesh(n_root, "GateArchLintel", Vector3(5.8, 1.15, 1.4), Vector3(0.0, gy + 4.20, gz), Vector3.ZERO, "north_gate", Color("#C4BDB3"))
	_add_box_mesh(n_root, "GateArchShoulder_L", Vector3(0.75, 0.75, 1.32), Vector3(-1.35, gy + 3.45, gz), Vector3(0.0, 0.0, 35.0), "north_gate", Color("#BEB7AC"))
	_add_box_mesh(n_root, "GateArchShoulder_R", Vector3(0.75, 0.75, 1.32), Vector3(1.35, gy + 3.45, gz), Vector3(0.0, 0.0, -35.0), "north_gate", Color("#BEB7AC"))
	_add_box_mesh(n_root, "GateKeystone", Vector3(0.65, 0.85, 1.52), Vector3(0.0, gy + 3.85, gz), Vector3.ZERO, "north_gate", Color("#D2CBC0"))
	for mx in [-2.2, -1.1, 0.0, 1.1, 2.2]:
		_add_box_mesh(n_root, "GateMerlon_%.1f" % mx, Vector3(0.62, 0.55, 1.15), Vector3(mx, gy + 5.05, gz), Vector3.ZERO, "north_gate")

	# Flanking Town Stone Walls running East & West from the North Gate
	_add_box_mesh(n_root, "NorthWall_W", Vector3(18.0, 2.8, 1.0), Vector3(-11.8, gy + 1.4, gz), Vector3.ZERO, "north_gate")
	_add_box_mesh(n_root, "NorthWallCap_W", Vector3(18.2, 0.28, 1.18), Vector3(-11.8, gy + 2.9, gz), Vector3.ZERO, "north_gate", Color("#CCC5BA"))
	_add_box_mesh(n_root, "NorthWall_E", Vector3(19.2, 2.8, 1.0), Vector3(12.4, gy + 1.4, gz), Vector3.ZERO, "north_gate")
	_add_box_mesh(n_root, "NorthWallCap_E", Vector3(19.4, 0.28, 1.18), Vector3(12.4, gy + 2.9, gz), Vector3.ZERO, "north_gate", Color("#CCC5BA"))

	# Low east perimeter stone wall behind Bakery (moved slightly east to x=17.8 for clean cam_02 clearance)
	_add_box_mesh(n_root, "EastGardenWall", Vector3(0.8, 1.65, 20.0), Vector3(17.8, 0.825, 1.2), Vector3.ZERO, "north_gate")
	_add_box_mesh(n_root, "EastGardenWallCap", Vector3(0.95, 0.20, 20.2), Vector3(17.8, 1.72, 1.2), Vector3.ZERO, "north_gate", Color("#CCC5BA"))

	# Low west perimeter stone wall behind Inn & Blacksmith
	_add_box_mesh(n_root, "WestGardenWall", Vector3(0.8, 1.95, 29.6), Vector3(-16.0, 0.975, -0.4), Vector3.ZERO, "north_gate")
	_add_box_mesh(n_root, "WestGardenWallCap", Vector3(0.95, 0.22, 29.8), Vector3(-16.0, 2.02, -0.4), Vector3.ZERO, "north_gate", Color("#CCC5BA"))

	# Gate Wall Colliders (leaving 3.2m clear center gap for NorthExitTrigger!)
	_add_static_box_col(n_root, Vector3(14.8, 4.5, 1.5), Vector3(-9.0, gy + 2.25, gz), Vector3.ZERO, "north_gate", "NorthGateWallCol_W", false, true)
	_add_static_box_col(n_root, Vector3(16.8, 4.5, 1.5), Vector3(10.0, gy + 2.25, gz), Vector3.ZERO, "north_gate", "NorthGateWallCol_E", false, true)

	# Outer playable bounds (expanded for cam_04 south ave, cam_05 inn courtyard, cam_06 smithy, cam_07 NE overlook)
	_add_static_box_col(n_root, Vector3(1.0, 5.0, 32.0), Vector3(-16.0, 2.5, -0.5), Vector3.ZERO, "perimeter", "WestBoundCol", false, true)
	_add_static_box_col(n_root, Vector3(1.0, 5.0, 22.0), Vector3(17.8, 2.5, 1.2), Vector3.ZERO, "perimeter", "EastBoundLowerCol", false, true)
	_add_static_box_col(n_root, Vector3(1.0, 5.0, 8.0), Vector3(18.2, 2.5, -11.8), Vector3.ZERO, "perimeter", "EastBoundTerraceCol", false, true)
	_add_static_box_col(n_root, Vector3(6.0, 5.0, 1.0), Vector3(0.0, 2.5, -16.8), Vector3.ZERO, "perimeter", "NorthExitBackstopCol", false, true)

	# South-West & South-East garden boundary walls connecting smoothly into South Avenue (x in [-4.8, +4.8])
	_add_static_box_col(n_root, Vector3(11.6, 4.0, 0.8), Vector3(-10.4, 2.0, 14.2), Vector3.ZERO, "inn_courtyard", "SWCourtyardSouthBoundCol", false, true)
	_add_static_box_col(n_root, Vector3(13.4, 4.0, 0.8), Vector3(11.3, 2.0, 11.2), Vector3.ZERO, "bakery", "SEGardenSouthBoundCol", false, true)
	_add_static_box_col(n_root, Vector3(0.8, 4.0, 4.4), Vector3(-4.8, 2.0, 16.0), Vector3.ZERO, "south_arch", "SouthAveFlankCol_W", false, true)
	_add_static_box_col(n_root, Vector3(0.8, 4.0, 7.2), Vector3(4.8, 2.0, 14.4), Vector3.ZERO, "south_arch", "SouthAveFlankCol_E", false, true)
	_add_static_box_col(n_root, Vector3(10.6, 4.0, 1.0), Vector3(0.0, 2.0, 17.7), Vector3.ZERO, "south_arch", "SouthAveEndCol", false, true)

	# North Exit Area3D Trigger inside the stone archway
	north_exit_area = Area3D.new()
	north_exit_area.name = "NorthExitTrigger"
	north_exit_area.position = Vector3(0.0, gy + 1.2, gz - 0.1)
	var ex_col := CollisionShape3D.new()
	var ex_box := BoxShape3D.new()
	ex_box.size = Vector3(3.2, 2.4, 2.0)
	ex_col.shape = ex_box
	north_exit_area.add_child(ex_col)
	n_root.add_child(north_exit_area)


# ---------------------------------------------------------------------------
# 3. Occluder #1: Central Multi-Tier Fountain (0.0, 0.0, 0.5)
# ---------------------------------------------------------------------------
func _build_central_fountain() -> void:
	var f_root := Node3D.new()
	f_root.name = "CentralFountain"
	f_root.position = Vector3(0.0, 0.0, 0.5)
	add_child(f_root)

	_add_cyl_mesh(f_root, "FountainStepBase", 2.28, 2.32, 0.14, 24, Vector3(0.0, 0.07, 0.0), Vector3.ZERO, "fountain")
	_add_cyl_mesh(f_root, "FountainLowerBasin", 2.10, 2.04, 0.72, 24, Vector3(0.0, 0.49, 0.0), Vector3.ZERO, "fountain")
	_add_cyl_mesh(f_root, "FountainLowerRim", 2.16, 2.16, 0.14, 24, Vector3(0.0, 0.78, 0.0), Vector3.ZERO, "fountain", Color("#DBD6CD"))
	_add_cyl_mesh(f_root, "FountainWaterDisk", 1.88, 1.88, 0.04, 24, Vector3(0.0, 0.77, 0.0), Vector3.ZERO, "fountain", Color("#9CC4CC"))
	_add_cyl_mesh(f_root, "FountainCenterColumn", 0.36, 0.48, 1.05, 16, Vector3(0.0, 1.25, 0.0), Vector3.ZERO, "fountain")
	_add_cyl_mesh(f_root, "FountainMidBowl", 1.18, 0.56, 0.28, 20, Vector3(0.0, 1.82, 0.0), Vector3.ZERO, "fountain", Color("#DDD8CF"))
	_add_cyl_mesh(f_root, "FountainMidRim", 1.22, 1.22, 0.08, 20, Vector3(0.0, 1.98, 0.0), Vector3.ZERO, "fountain", Color("#E2DDD5"))
	_add_cyl_mesh(f_root, "FountainUpperColumn", 0.24, 0.32, 0.62, 14, Vector3(0.0, 2.28, 0.0), Vector3.ZERO, "fountain")
	_add_cyl_mesh(f_root, "FountainUpperBowl", 0.68, 0.32, 0.20, 16, Vector3(0.0, 2.65, 0.0), Vector3.ZERO, "fountain", Color("#DDD8CF"))
	_add_cyl_mesh(f_root, "FountainSpire", 0.08, 0.22, 0.42, 12, Vector3(0.0, 2.94, 0.0), Vector3.ZERO, "fountain")

	_add_static_cyl_col(f_root, 1.88, 2.4, Vector3(0.0, 1.2, 0.0), "fountain", "FountainCol")
	anim_anchors["fountain_center"] = f_root.position


# ---------------------------------------------------------------------------
# 4. Occluder #2 & #3: SW Big Oak Tree (-4.8, 0, 4.6) + E Bakery Tree/Bench (clearance >= 1.10m!)
# ---------------------------------------------------------------------------
func _build_occluder_trees_and_benches() -> void:
	var oak := Node3D.new()
	oak.name = "SW_OakTree"
	oak.position = Vector3(-4.8, 0.0, 4.6)
	add_child(oak)

	_add_cyl_mesh(oak, "OakPlanterBorder", 1.15, 1.20, 0.08, 16, Vector3(0.0, 0.04, 0.0), Vector3.ZERO, "oak_tree", Color("#B9B3A9"))
	_add_cyl_mesh(oak, "OakStoneCurb", 0.62, 0.66, 0.34, 14, Vector3(0.0, 0.17, 0.0), Vector3.ZERO, "oak_tree", Color("#C4BEB3"))
	_add_cyl_mesh(oak, "OakTrunk", 0.36, 0.48, 2.15, 12, Vector3(0.0, 1.20, 0.0), Vector3.ZERO, "oak_tree", Color("#7D6B5D"))
	_add_cyl_mesh(oak, "OakBranch_L", 0.18, 0.26, 1.35, 8, Vector3(-0.48, 2.35, 0.12), Vector3(0.0, 0.0, 34.0), "oak_tree", Color("#7D6B5D"))
	_add_cyl_mesh(oak, "OakBranch_R", 0.18, 0.26, 1.35, 8, Vector3(0.45, 2.30, -0.18), Vector3(-12.0, 0.0, -32.0), "oak_tree", Color("#7D6B5D"))
	var oak_canopy_uid := _next_part_id()
	_add_sphere_mesh(oak, "OakCanopy_Center", 1.45, Vector3(1.18, 0.88, 1.12), Vector3(0.0, 3.40, 0.0), "oak_tree", Color(-1, -1, -1), oak_canopy_uid)
	_add_sphere_mesh(oak, "OakCanopy_LowW", 1.15, Vector3(1.10, 0.78, 1.05), Vector3(-1.05, 2.85, 0.22), "oak_tree", Color(-1, -1, -1), oak_canopy_uid)
	_add_sphere_mesh(oak, "OakCanopy_LowE", 1.12, Vector3(1.08, 0.76, 1.05), Vector3(0.95, 2.80, -0.25), "oak_tree", Color(-1, -1, -1), oak_canopy_uid)
	_add_sphere_mesh(oak, "OakCanopy_Top", 1.05, Vector3(1.02, 0.82, 1.00), Vector3(-0.15, 4.02, 0.10), "oak_tree", Color(-1, -1, -1), oak_canopy_uid)
	_add_static_cyl_col(oak, 0.55, 2.6, Vector3(0.0, 1.3, 0.0), "oak_tree", "OakTrunkCol")

	# Occluder #3: East Bakery Shade Tree (4.55, 0, 1.65) + Wooden Bench (6.05, 0, 3.35)
	# Guarantees >= 1.15m clear walkway between tree<->bench AND >= 1.30m between bench<->bakery!
	var btree := Node3D.new()
	btree.name = "EastBakeryShadeTree"
	btree.position = Vector3(4.55, 0.0, 1.65)
	add_child(btree)

	_add_cyl_mesh(btree, "BakeryTreeCurb", 0.50, 0.54, 0.26, 12, Vector3(0.0, 0.13, 0.0), Vector3.ZERO, "bakery_tree", Color("#C2BCB1"))
	_add_cyl_mesh(btree, "BakeryTreeTrunk", 0.26, 0.34, 2.05, 10, Vector3(0.0, 1.15, 0.0), Vector3.ZERO, "bakery_tree", Color("#827060"))
	var btree_canopy_uid := _next_part_id()
	_add_sphere_mesh(btree, "BakeryCanopy_Main", 1.25, Vector3(1.12, 0.86, 1.08), Vector3(0.0, 3.05, 0.0), "bakery_tree", Color(-1, -1, -1), btree_canopy_uid)
	_add_sphere_mesh(btree, "BakeryCanopy_SideA", 0.95, Vector3(1.05, 0.78, 1.0), Vector3(-0.78, 2.65, 0.20), "bakery_tree", Color(-1, -1, -1), btree_canopy_uid)
	_add_sphere_mesh(btree, "BakeryCanopy_SideB", 0.92, Vector3(1.02, 0.78, 1.0), Vector3(0.75, 2.68, -0.18), "bakery_tree", Color(-1, -1, -1), btree_canopy_uid)
	_add_static_cyl_col(btree, 0.42, 2.5, Vector3(0.0, 1.25, 0.0), "bakery_tree", "BakeryTreeCol")

	(anim_anchors["trees"] as Array).append({"name": "SW_OakTree", "pos": oak.position, "canopy_radius": 1.65})
	(anim_anchors["trees"] as Array).append({"name": "EastBakeryShadeTree", "pos": btree.position, "canopy_radius": 1.40})

	_build_bench(Vector3(6.05, 0.0, 3.35), -30.0, "PlazaBench_East")
	_build_bench(Vector3(-4.20, 0.0, -3.45), 18.0, "PlazaBench_NW")


func _build_bench(pos: Vector3, yaw_deg: float, node_name: String) -> void:
	var b := Node3D.new()
	b.name = node_name
	b.position = pos
	b.rotation_degrees.y = yaw_deg
	add_child(b)

	_add_box_mesh(b, "BenchSeat", Vector3(1.65, 0.10, 0.52), Vector3(0.0, 0.46, 0.0), Vector3.ZERO, "bench")
	_add_box_mesh(b, "BenchBack", Vector3(1.65, 0.38, 0.09), Vector3(0.0, 0.74, -0.22), Vector3(-10.0, 0.0, 0.0), "bench")
	_add_box_mesh(b, "BenchLeg_L", Vector3(0.14, 0.46, 0.48), Vector3(-0.68, 0.23, 0.0), Vector3.ZERO, "bench", Color("#6B6662"))
	_add_box_mesh(b, "BenchLeg_R", Vector3(0.14, 0.46, 0.48), Vector3(0.68, 0.23, 0.0), Vector3.ZERO, "bench", Color("#6B6662"))
	_add_static_box_col(b, Vector3(1.50, 0.95, 0.48), Vector3(0.0, 0.48, 0.0), Vector3.ZERO, "bench", node_name + "Col")


# ---------------------------------------------------------------------------
# 5. Occluder #4: Foreground Wrought-Iron Lamps & Low Planters (-2.8,0,8.2) & (3.5,0,8.0)
# ---------------------------------------------------------------------------
func _build_foreground_lamps_and_planters() -> void:
	var lamp_defs := [
		{"name": "ForegroundLamp_W", "pos": Vector3(-2.8, 0.0, 8.2), "planter_x": -1.05, "yaw": 10.0},
		{"name": "ForegroundLamp_E", "pos": Vector3(3.5, 0.0, 8.0), "planter_x": 1.05, "yaw": -12.0},
	]
	for ld in lamp_defs:
		var root := Node3D.new()
		root.name = ld["name"]
		root.position = ld["pos"]
		root.rotation_degrees.y = float(ld["yaw"])
		add_child(root)

		_add_cyl_mesh(root, "LampBase", 0.20, 0.28, 0.72, 10, Vector3(0.0, 0.36, 0.0), Vector3.ZERO, "foreground_lamp")
		_add_cyl_mesh(root, "LampPole", 0.08, 0.11, 2.35, 10, Vector3(0.0, 1.88, 0.0), Vector3.ZERO, "foreground_lamp")
		_add_box_mesh(root, "LampCrossbar", Vector3(0.95, 0.09, 0.09), Vector3(0.0, 3.06, 0.0), Vector3.ZERO, "foreground_lamp")
		_add_cyl_mesh(root, "LampFinial", 0.02, 0.10, 0.34, 8, Vector3(0.0, 3.26, 0.0), Vector3.ZERO, "foreground_lamp")
		for sx in [-0.42, 0.42]:
			_add_cyl_mesh(root, "LanternCap_" + ("L" if sx < 0 else "R"), 0.04, 0.22, 0.14, 6, Vector3(sx, 2.95, 0.0), Vector3.ZERO, "foreground_lamp")
			_add_cyl_mesh(root, "LanternGlass_" + ("L" if sx < 0 else "R"), 0.16, 0.12, 0.28, 6, Vector3(sx, 2.75, 0.0), Vector3.ZERO, "foreground_lamp", Color("#E6DFC8"))

		var px: float = float(ld["planter_x"])
		_add_box_mesh(root, "LowWallPlanterBody", Vector3(1.85, 0.78, 0.56), Vector3(px, 0.39, 0.0), Vector3.ZERO, "foreground_lamp", Color("#B8B1A7"))
		_add_box_mesh(root, "LowWallPlanterCoping", Vector3(1.94, 0.11, 0.64), Vector3(px, 0.83, 0.0), Vector3.ZERO, "foreground_lamp", Color("#CEC7BC"))
		var pfol_uid := _next_part_id()
		_add_sphere_mesh(root, "PlanterFoliage_A", 0.38, Vector3(1.25, 0.75, 0.85), Vector3(px - 0.38, 0.98, 0.0), "foreground_lamp", Color("#899D82"), pfol_uid)
		_add_sphere_mesh(root, "PlanterFoliage_B", 0.36, Vector3(1.20, 0.72, 0.85), Vector3(px + 0.36, 0.96, 0.0), "foreground_lamp", Color("#94A88B"), pfol_uid)
		# Unified planter+lamp-pedestal collider so no 2cm micro-slit between lamp & planter
		var comb_x := px * 0.55
		var comb_w := absf(px) + 1.15
		_add_static_box_col(root, Vector3(comb_w, 1.8, 0.56), Vector3(comb_x, 0.9, 0.0), Vector3.ZERO, "foreground_lamp", String(ld["name"]) + "_Col")


# ---------------------------------------------------------------------------
# 6. Main Buildings: SW Inn, NW Blacksmith, SE Bakery, NE Mayor Manor & Windmill
# ---------------------------------------------------------------------------
func _build_inn_sw() -> void:
	var inn := Node3D.new()
	inn.name = "Building_Inn"
	inn.position = Vector3(-10.4, 0.0, 3.0)
	inn.rotation_degrees.y = 66.0
	add_child(inn)

	_add_box_mesh(inn, "InnPlinth", Vector3(6.0, 0.42, 4.8), Vector3(0.0, 0.21, 0.0), Vector3.ZERO, "inn", Color("#B6AFA5"))
	_add_box_mesh(inn, "InnPorchStep1", Vector3(2.4, 0.18, 1.15), Vector3(0.0, 0.09, 2.75), Vector3.ZERO, "inn", Color("#BFB8AE"))
	_add_box_mesh(inn, "InnPorchStep2", Vector3(2.2, 0.36, 0.70), Vector3(0.0, 0.18, 2.52), Vector3.ZERO, "inn", Color("#C8C1B7"))

	_add_box_mesh(inn, "InnGroundBody", Vector3(5.6, 2.5, 4.4), Vector3(0.0, 1.67, 0.0), Vector3.ZERO, "inn")
	_add_box_mesh(inn, "InnUpperOverhang", Vector3(6.0, 2.2, 4.8), Vector3(0.0, 4.02, 0.05), Vector3.ZERO, "inn", Color("#CDC6BC"))
	_add_gable_roof(inn, "InnMainRoof", 6.9, 2.85, 5.6, Vector3(0.0, 5.12, 0.05), Vector3.ZERO, "inn", Color("#9F968D"))
	# Chimney placed visibly on south-side slope so cam_05 sees rising chimney smoke clearly!
	var inn_ch := _add_box_mesh(inn, "InnChimney", Vector3(0.95, 2.3, 0.95), Vector3(-1.55, 5.95, 0.75), Vector3.ZERO, "inn", Color("#ADA59B"))
	_add_box_mesh(inn, "InnChimneyCap", Vector3(1.12, 0.22, 1.12), Vector3(-1.55, 7.15, 0.75), Vector3.ZERO, "inn", Color("#C2BAB0"))

	_add_box_mesh(inn, "InnDoorFrame", Vector3(1.55, 2.15, 0.28), Vector3(0.0, 1.48, 2.24), Vector3.ZERO, "inn", Color("#9E9489"))
	_add_box_mesh(inn, "InnDoorPanel", Vector3(1.18, 1.95, 0.18), Vector3(0.0, 1.38, 2.26), Vector3.ZERO, "inn", Color("#7D7166"))
	_add_gable_roof(inn, "InnPorchCanopy", 2.15, 0.72, 1.35, Vector3(0.0, 2.58, 2.65), Vector3.ZERO, "inn", Color("#9B9188"))
	_add_box_mesh(inn, "InnWindow_L", Vector3(1.10, 1.05, 0.22), Vector3(-1.75, 1.75, 2.22), Vector3.ZERO, "inn", Color("#91887F"))
	_add_box_mesh(inn, "InnWindow_R", Vector3(1.10, 1.05, 0.22), Vector3(1.75, 1.75, 2.22), Vector3.ZERO, "inn", Color("#91887F"))
	_add_box_mesh(inn, "InnUpperWindow", Vector3(1.25, 1.25, 0.24), Vector3(0.0, 4.05, 2.48), Vector3.ZERO, "inn", Color("#91887F"))
	_add_box_mesh(inn, "InnWindowBox", Vector3(1.38, 0.34, 0.38), Vector3(0.0, 3.34, 2.62), Vector3.ZERO, "inn", Color("#8D9984"))

	# Side courtyard window + hanging beer mug tavern sign on south-facing wall (-X side faces SW courtyard!)
	_add_box_mesh(inn, "InnSouthWindow", Vector3(0.24, 1.10, 1.15), Vector3(-2.85, 1.85, 0.35), Vector3.ZERO, "inn", Color("#91887F"))
	_add_box_mesh(inn, "InnSouthFlowerBox", Vector3(0.36, 0.32, 1.28), Vector3(-2.98, 1.22, 0.35), Vector3.ZERO, "inn", Color("#8D9984"))
	_add_box_mesh(inn, "InnBeerSignArm", Vector3(1.15, 0.10, 0.10), Vector3(-3.35, 3.10, 1.45), Vector3.ZERO, "inn", Color("#5B585B"))
	_add_box_mesh(inn, "InnBeerSignBoard", Vector3(0.75, 0.85, 0.14), Vector3(-3.65, 2.55, 1.45), Vector3.ZERO, "inn", Color("#B69C76"))
	_add_cyl_mesh(inn, "InnBeerSignMug", 0.16, 0.14, 0.36, 10, Vector3(-3.65, 2.55, 1.54), Vector3(0.0, 0.0, 0.0), "inn", Color("#D8BA74"))

	# Front tavern hanging sign bracket (cam_01)
	_add_box_mesh(inn, "InnSignBracket", Vector3(0.10, 0.10, 1.10), Vector3(2.45, 2.88, 2.75), Vector3.ZERO, "inn", Color("#5B585B"))
	_add_box_mesh(inn, "InnSignBoard", Vector3(0.14, 0.85, 0.78), Vector3(2.45, 2.38, 3.12), Vector3.ZERO, "inn", Color("#A49582"))

	# Wooden barrels tucked snugly along plinth
	_add_cyl_mesh(inn, "InnBarrel_1", 0.36, 0.34, 0.88, 12, Vector3(-2.15, 0.44, 2.65), Vector3.ZERO, "inn", Color("#8F7E6D"))
	_add_cyl_mesh(inn, "InnBarrel_2", 0.36, 0.34, 0.88, 12, Vector3(-1.38, 0.44, 2.72), Vector3.ZERO, "inn", Color("#8F7E6D"))
	_add_cyl_mesh(inn, "InnBarrel_3", 0.34, 0.32, 0.82, 12, Vector3(1.95, 0.41, 2.72), Vector3.ZERO, "inn", Color("#8F7E6D"))

	_add_static_box_col(inn, Vector3(6.2, 5.0, 5.4), Vector3(0.0, 2.5, 0.2), Vector3.ZERO, "inn", "InnBuildingCol")
	(anim_anchors["chimneys"] as Array).append({"name": "InnChimney", "pos": inn.to_global(inn_ch.position + Vector3(0.0, 1.35, 0.0)), "amount": 20})


func _build_blacksmith_nw() -> void:
	var bs := Node3D.new()
	bs.name = "Building_Blacksmith"
	bs.position = Vector3(-12.6, 0.60, -13.0)
	bs.rotation_degrees.y = 40.0
	add_child(bs)

	_add_box_mesh(bs, "SmithPlinth", Vector3(5.6, 0.36, 4.6), Vector3(0.0, 0.18, 0.0), Vector3.ZERO, "blacksmith", Color("#AEA79E"))
	_add_box_mesh(bs, "SmithBody", Vector3(5.2, 2.8, 4.2), Vector3(0.0, 1.76, 0.0), Vector3.ZERO, "blacksmith")
	_add_gable_roof(bs, "SmithRoof", 6.2, 2.3, 5.0, Vector3(0.0, 3.16, 0.0), Vector3.ZERO, "blacksmith", Color("#988F87"))
	_add_box_mesh(bs, "SmithForgeChimneyBase", Vector3(1.6, 3.2, 1.6), Vector3(-2.4, 1.6, -0.8), Vector3.ZERO, "blacksmith", Color("#A7A098"))
	var bs_ch := _add_box_mesh(bs, "SmithForgeChimneyFlue", Vector3(1.05, 2.6, 1.05), Vector3(-2.4, 4.5, -0.8), Vector3.ZERO, "blacksmith", Color("#A7A098"))
	_add_box_mesh(bs, "SmithAwning", Vector3(4.6, 0.16, 1.9), Vector3(0.2, 2.35, 2.85), Vector3(14.0, 0.0, 0.0), "blacksmith", Color("#998E84"))
	_add_cyl_mesh(bs, "SmithPost_L", 0.11, 0.12, 2.2, 8, Vector3(-1.8, 1.1, 3.5), Vector3.ZERO, "blacksmith", Color("#7C6E62"))
	_add_cyl_mesh(bs, "SmithPost_R", 0.11, 0.12, 2.2, 8, Vector3(2.2, 1.1, 3.5), Vector3.ZERO, "blacksmith", Color("#7C6E62"))
	_add_box_mesh(bs, "SmithDoorFrame", Vector3(1.45, 2.0, 0.25), Vector3(-0.2, 1.36, 2.15), Vector3.ZERO, "blacksmith", Color("#867B71"))

	_add_static_box_col(bs, Vector3(6.0, 4.5, 5.6), Vector3(-0.1, 2.25, 0.4), Vector3.ZERO, "blacksmith", "BlacksmithBuildingCol")
	(anim_anchors["chimneys"] as Array).append({"name": "BlacksmithRoofChimney", "pos": bs.to_global(bs_ch.position + Vector3(0.0, 1.38, 0.0)), "amount": 22})


func _build_bakery_se() -> void:
	# Shifted gently east-southeast to (12.6, 0, 5.4) so East Bench <-> Bakery walkway clearance >= 1.25m and Mia >= 1.15m!
	var bk := Node3D.new()
	bk.name = "Building_Bakery"
	bk.position = Vector3(12.6, 0.0, 5.4)
	bk.rotation_degrees.y = -68.0
	add_child(bk)

	_add_box_mesh(bk, "BakeryPlinth", Vector3(6.2, 0.32, 4.6), Vector3(0.0, 0.16, 0.0), Vector3.ZERO, "bakery", Color("#BFB8AE"))
	_add_box_mesh(bk, "BakeryGroundBody", Vector3(5.8, 2.7, 4.2), Vector3(0.0, 1.67, 0.0), Vector3.ZERO, "bakery")
	_add_box_mesh(bk, "BakeryUpperBody", Vector3(6.1, 2.2, 4.5), Vector3(0.0, 4.12, 0.05), Vector3.ZERO, "bakery", Color("#D1CAC0"))
	_add_gable_roof(bk, "BakeryRoof", 7.0, 2.6, 5.4, Vector3(0.0, 5.22, 0.05), Vector3.ZERO, "bakery", Color("#A49A90"))
	var bk_ch := _add_box_mesh(bk, "BakeryChimney", Vector3(0.88, 2.2, 0.88), Vector3(1.65, 6.2, -1.15), Vector3.ZERO, "bakery", Color("#B2AAA0"))
	_add_box_mesh(bk, "BakeryChimneyCap", Vector3(1.04, 0.20, 1.04), Vector3(1.65, 7.35, -1.15), Vector3.ZERO, "bakery", Color("#C6BEB4"))

	_add_box_mesh(bk, "BakeryWindow_L", Vector3(1.15, 1.05, 0.22), Vector3(-1.6, 4.10, 2.32), Vector3.ZERO, "bakery", Color("#938A80"))
	_add_box_mesh(bk, "BakeryWindowSill_L", Vector3(1.32, 0.14, 0.34), Vector3(-1.6, 3.55, 2.38), Vector3.ZERO, "bakery", Color("#BEB7AD"))
	_add_box_mesh(bk, "BakeryWindow_R", Vector3(1.15, 1.05, 0.22), Vector3(1.6, 4.10, 2.32), Vector3.ZERO, "bakery", Color("#938A80"))
	_add_box_mesh(bk, "BakeryWindowSill_R", Vector3(1.32, 0.14, 0.34), Vector3(1.6, 3.55, 2.38), Vector3.ZERO, "bakery", Color("#BEB7AD"))
	_add_box_mesh(bk, "BakeryDoorFrame", Vector3(1.35, 2.15, 0.24), Vector3(1.85, 1.40, 2.15), Vector3.ZERO, "bakery", Color("#8E8378"))
	_add_box_mesh(bk, "BakeryDoorPanel", Vector3(1.02, 1.92, 0.14), Vector3(1.85, 1.32, 2.20), Vector3.ZERO, "bakery", Color("#73685E"))
	_add_box_mesh(bk, "BakerySignBracket", Vector3(0.08, 0.08, 0.85), Vector3(-2.75, 2.95, 2.62), Vector3.ZERO, "bakery", Color("#5B585B"))
	_add_box_mesh(bk, "BakerySignBoard", Vector3(0.12, 0.65, 0.65), Vector3(-2.75, 2.52, 2.92), Vector3.ZERO, "bakery", Color("#AC9D8A"))

	_add_box_mesh(bk, "BakeryAwningSlope", Vector3(4.3, 0.14, 2.05), Vector3(-0.6, 2.55, 2.95), Vector3(18.0, 0.0, 0.0), "bakery", Color("#D8CFC2"))
	_add_box_mesh(bk, "BakeryAwningValance", Vector3(4.3, 0.24, 0.10), Vector3(-0.6, 2.14, 3.88), Vector3.ZERO, "bakery", Color("#C9BCAE"))
	_add_cyl_mesh(bk, "BakeryStallPost_L", 0.09, 0.10, 2.30, 8, Vector3(-2.55, 1.15, 3.72), Vector3.ZERO, "bakery", Color("#87786A"))
	_add_cyl_mesh(bk, "BakeryStallPost_R", 0.09, 0.10, 2.30, 8, Vector3(1.35, 1.15, 3.72), Vector3.ZERO, "bakery", Color("#87786A"))
	_add_box_mesh(bk, "BakeryDisplayCounter", Vector3(3.4, 0.96, 0.95), Vector3(-0.6, 0.56, 3.12), Vector3.ZERO, "bakery", Color("#A69684"))
	_add_box_mesh(bk, "BakeryDisplayShelf", Vector3(3.2, 0.14, 0.72), Vector3(-0.6, 1.38, 3.02), Vector3(-10.0, 0.0, 0.0), "bakery", Color("#B5A592"))
	for lx in [-1.65, -0.95, -0.25, 0.45]:
		_add_sphere_mesh(bk, "BreadLoaf_%.1f" % lx, 0.20, Vector3(1.3, 0.7, 0.9), Vector3(lx, 1.54, 3.06), "bakery", Color("#C9A875"))

	# Crates tucked snugly beside stall within Bakery collider
	_add_box_mesh(bk, "BakeryCrate_1", Vector3(0.76, 0.68, 0.76), Vector3(-2.72, 0.34, 2.72), Vector3(0.0, 10.0, 0.0), "bakery", Color("#9E8D7B"))
	_add_box_mesh(bk, "BakeryCrate_2", Vector3(0.68, 0.56, 0.68), Vector3(-3.05, 0.28, 1.95), Vector3(0.0, -14.0, 0.0), "bakery", Color("#9E8D7B"))
	_add_box_mesh(bk, "BakeryCrate_3", Vector3(0.74, 0.62, 0.74), Vector3(2.25, 0.31, 2.82), Vector3(0.0, 18.0, 0.0), "bakery", Color("#9E8D7B"))

	_add_static_box_col(bk, Vector3(6.4, 4.8, 5.2), Vector3(-0.2, 2.4, 0.55), Vector3.ZERO, "bakery", "BakeryBuildingCol")
	(anim_anchors["chimneys"] as Array).append({"name": "BakeryChimney", "pos": bk.to_global(bk_ch.position + Vector3(0.0, 1.25, 0.0)), "amount": 18})


func _build_mayor_manor_ne() -> void:
	var mm := Node3D.new()
	mm.name = "Building_MayorManor"
	mm.position = Vector3(7.8, 0.60, -14.8)
	mm.rotation_degrees.y = -20.0
	add_child(mm)

	_add_box_mesh(mm, "ManorPlinth", Vector3(6.8, 0.45, 5.2), Vector3(0.0, 0.225, 0.0), Vector3.ZERO, "mayor_manor", Color("#BDB6AC"))
	_add_box_mesh(mm, "ManorSteps", Vector3(2.4, 0.42, 0.95), Vector3(0.0, 0.21, 2.95), Vector3.ZERO, "mayor_manor", Color("#CBC4BA"))
	_add_box_mesh(mm, "ManorMainBody", Vector3(6.4, 4.2, 4.8), Vector3(0.0, 2.55, 0.0), Vector3.ZERO, "mayor_manor")
	_add_gable_roof(mm, "ManorMainRoof", 7.3, 2.8, 5.6, Vector3(0.0, 4.65, 0.0), Vector3.ZERO, "mayor_manor", Color("#A1988E"))
	_add_box_mesh(mm, "ManorPorchWing", Vector3(2.8, 3.6, 1.4), Vector3(0.0, 2.25, 2.65), Vector3.ZERO, "mayor_manor", Color("#D3CCC2"))
	_add_gable_roof(mm, "ManorPorchRoof", 3.4, 1.5, 1.9, Vector3(0.0, 4.05, 2.65), Vector3.ZERO, "mayor_manor", Color("#A1988E"))
	_add_box_mesh(mm, "ManorDoorFrame", Vector3(1.35, 2.15, 0.26), Vector3(0.0, 1.52, 3.38), Vector3.ZERO, "mayor_manor", Color("#8C8177"))
	_add_box_mesh(mm, "ManorDoorPanel", Vector3(1.00, 1.92, 0.16), Vector3(0.0, 1.42, 3.44), Vector3.ZERO, "mayor_manor", Color("#74695F"))
	_add_box_mesh(mm, "ManorWindow_L", Vector3(1.05, 1.15, 0.22), Vector3(-2.15, 2.95, 2.42), Vector3.ZERO, "mayor_manor", Color("#91887F"))
	_add_box_mesh(mm, "ManorWindow_R", Vector3(1.05, 1.15, 0.22), Vector3(2.15, 2.95, 2.42), Vector3.ZERO, "mayor_manor", Color("#91887F"))
	_add_box_mesh(mm, "ManorUpperWindow", Vector3(1.00, 1.00, 0.22), Vector3(0.0, 3.45, 3.36), Vector3.ZERO, "mayor_manor", Color("#91887F"))
	_add_box_mesh(mm, "ManorChimney", Vector3(0.9, 2.6, 0.9), Vector3(2.1, 5.8, -1.2), Vector3.ZERO, "mayor_manor", Color("#B4ADA3"))

	_add_static_box_col(mm, Vector3(6.8, 5.2, 5.6), Vector3(0.0, 2.6, 0.2), Vector3.ZERO, "mayor_manor", "MayorManorCol")


func _build_windmill_ne() -> void:
	var wm := Node3D.new()
	wm.name = "Building_Windmill"
	wm.position = Vector3(15.2, 0.60, -13.0)
	wm.rotation_degrees.y = -36.0
	add_child(wm)

	_add_cyl_mesh(wm, "WindmillBase", 2.30, 2.48, 0.70, 12, Vector3(0.0, 0.35, 0.0), Vector3.ZERO, "windmill", Color("#B9B2A8"))
	_add_cyl_mesh(wm, "WindmillTower", 1.56, 2.12, 5.40, 12, Vector3(0.0, 3.40, 0.0), Vector3.ZERO, "windmill")
	_add_cyl_mesh(wm, "WindmillRoof", 0.08, 1.86, 2.25, 12, Vector3(0.0, 7.22, 0.0), Vector3.ZERO, "windmill", Color("#9D948B"))
	_add_box_mesh(wm, "WindmillDoor", Vector3(1.15, 1.85, 0.35), Vector3(0.0, 1.45, 2.02), Vector3.ZERO, "windmill", Color("#857A70"))
	# Small static mounting boss visible in whitebox pass (blades themselves are hidden during export!)
	_add_cyl_mesh(wm, "WindmillAxleSocket", 0.24, 0.28, 0.36, 10, Vector3(0.0, 5.35, 1.72), Vector3(90.0, 0.0, 0.0), "windmill", Color("#7C6F63"))

	# Real-time 3D painted storybook windmill blades (EXCLUDED from whitebox_meshes so it keeps painted wood/canvas look & hides cleanly during whitebox pass export!)
	windmill_blades = Node3D.new()
	windmill_blades.name = "WindmillBlades"
	windmill_blades.position = Vector3(0.0, 5.35, 1.88)
	windmill_blades.rotation_degrees.z = 28.0
	wm.add_child(windmill_blades)

	var wood_mat := _make_storybook_blade_material(Color("#7C5A43"), 0.006)
	var sail_mat := _make_storybook_blade_material(Color("#EDE2CB"), 0.005)
	var trim_mat := _make_storybook_blade_material(Color("#9D7456"), 0.004)

	_add_blade_part(windmill_blades, "WindmillHub", _cyl_mesh(0.28, 0.32, 0.68, 12), Vector3(0.0, 0.0, 0.14), Vector3(90.0, 0.0, 0.0), wood_mat)
	for i in range(4):
		var arm := Node3D.new()
		arm.name = "BladeArm_%d" % i
		arm.rotation_degrees.z = float(i) * 90.0
		windmill_blades.add_child(arm)

		_add_blade_part(arm, "Spar_%d" % i, _box_mesh(Vector3(0.14, 3.35, 0.14)), Vector3(0.0, 1.68, 0.25), Vector3.ZERO, wood_mat)
		_add_blade_part(arm, "Sail_%d" % i, _box_mesh(Vector3(0.74, 2.42, 0.05)), Vector3(0.34, 1.94, 0.25), Vector3(0.0, 10.0, 0.0), sail_mat)
		for r in range(3):
			var ry := 1.05 + float(r) * 0.85
			_add_blade_part(arm, "CrossRib_%d_%d" % [i, r], _box_mesh(Vector3(0.78, 0.07, 0.08)), Vector3(0.34, ry, 0.25), Vector3(0.0, 10.0, 0.0), trim_mat)

	_add_static_cyl_col(wm, 2.2, 6.0, Vector3(0.0, 3.0, 0.0), "windmill", "WindmillCol")


func _make_storybook_blade_material(albedo_col: Color, outline_w: float) -> Material:
	var toon_sh := load(TOON_SHADER_PATH) as Shader
	var out_sh := load(OUTLINE_SHADER_PATH) as Shader
	if toon_sh == null:
		var sm := StandardMaterial3D.new()
		sm.albedo_color = albedo_col
		sm.roughness = 0.88
		return sm
	var mat := ShaderMaterial.new()
	mat.shader = toon_sh
	mat.set_shader_parameter("albedo_color", albedo_col)
	mat.set_shader_parameter("roughness_val", 0.92)
	mat.set_shader_parameter("specular_val", 0.08)
	mat.set_shader_parameter("sat_adjust", 1.0)
	mat.set_shader_parameter("val_adjust", 1.0)
	mat.set_shader_parameter("use_three_band", false)
	mat.set_shader_parameter("shadow_min_brightness", 0.62)
	mat.set_shader_parameter("shadow_tint", Color("#6E6278"))
	mat.set_shader_parameter("rim_intensity", 0.14)
	if out_sh != null:
		var omat := ShaderMaterial.new()
		omat.shader = out_sh
		omat.set_shader_parameter("outline_color", Color("#2A1E1B"))
		omat.set_shader_parameter("outline_width", outline_w)
		mat.next_pass = omat
	return mat


func _add_blade_part(parent: Node3D, part_name: String, mesh: Mesh, pos: Vector3, rot_deg: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	mi.layers = 3
	parent.add_child(mi)


func _box_mesh(sz: Vector3) -> BoxMesh:
	var bm := BoxMesh.new()
	bm.size = sz
	return bm


func _cyl_mesh(rt: float, rb: float, h: float, segs: int) -> CylinderMesh:
	var cm := CylinderMesh.new()
	cm.top_radius = rt
	cm.bottom_radius = rb
	cm.height = h
	cm.radial_segments = segs
	return cm


# ---------------------------------------------------------------------------
# 7. Zone 4 (cam_04_south_avenue): z > 8.8
#    Boardwalk platform, Town Welcome Arch, Hanging Welcome Sign, Crates & Flower Barrels,
#    Overhead Clothesline, Foreground Stone Pillars & Street Lamps
# ---------------------------------------------------------------------------
func _build_south_avenue_cam04() -> void:
	var s_root := Node3D.new()
	s_root.name = "Zone04_SouthAvenue"
	add_child(s_root)

	# Low Timber Boardwalk Deck (y = +0.16m, x in [-3.4, +3.4], z in [10.4, 16.6])
	_add_box_mesh(s_root, "SouthBoardwalkDeck", Vector3(6.8, 0.16, 6.2), Vector3(0.0, 0.08, 13.5), Vector3.ZERO, "south_arch", Color("#9D856B"))
	_add_box_mesh(s_root, "SouthBoardwalkStep", Vector3(6.8, 0.08, 0.45), Vector3(0.0, 0.04, 10.18), Vector3.ZERO, "south_arch", Color("#A78F75"))
	_add_static_box_col(s_root, Vector3(6.8, 0.16, 6.2), Vector3(0.0, 0.08, 13.5), Vector3.ZERO, "south_arch", "SouthBoardwalkDeckCol", true)
	_add_smooth_ramp_col(s_root, "SouthBoardwalkRampCol", -3.4, 3.4, 9.8, 0.0, 10.4, 0.16)

	# Low timber curb rails flanking boardwalk
	for sx in [-3.45, 3.45]:
		var tag := "W" if sx < 0 else "E"
		_add_box_mesh(s_root, "BoardwalkCurb_" + tag, Vector3(0.22, 0.24, 6.0), Vector3(sx, 0.24, 13.5), Vector3.ZERO, "south_arch", Color("#7D6852"))

	# Town Welcome Timber Archway at z = 15.0 (4.2m wide walkable portal!)
	for sx in [-2.65, 2.65]:
		var tag := "W" if sx < 0 else "E"
		_add_box_mesh(s_root, "WelcomeArchPlinth_" + tag, Vector3(0.95, 0.72, 0.95), Vector3(sx, 0.36, 15.0), Vector3.ZERO, "south_arch", Color("#B9B1A7"))
		_add_box_mesh(s_root, "WelcomeArchPillar_" + tag, Vector3(0.46, 3.35, 0.46), Vector3(sx, 2.35, 15.0), Vector3.ZERO, "south_arch", Color("#806954"))
		_add_box_mesh(s_root, "WelcomeArchBrace_" + tag, Vector3(0.95, 0.18, 0.22), Vector3(sx * 0.78, 3.45, 15.0), Vector3(0.0, 0.0, 38.0 if sx < 0 else -38.0), "south_arch", Color("#806954"))
		_add_static_box_col(s_root, Vector3(0.98, 3.5, 0.98), Vector3(sx, 1.75, 15.0), Vector3.ZERO, "south_arch", "WelcomeArchPillarCol_" + tag)

	_add_box_mesh(s_root, "WelcomeArchBeam", Vector3(6.5, 0.36, 0.48), Vector3(0.0, 3.92, 15.0), Vector3.ZERO, "south_arch", Color("#755E4A"))
	_add_gable_roof(s_root, "WelcomeArchRoof", 7.1, 1.15, 1.35, Vector3(0.0, 4.10, 15.0), Vector3.ZERO, "south_arch", Color("#9C8A7C"))

	# Hanging Wooden Welcome Signboard suspended under archway beam!
	_add_box_mesh(s_root, "WelcomeSignChain_L", Vector3(0.06, 0.48, 0.06), Vector3(-0.75, 3.52, 15.0), Vector3.ZERO, "south_arch", Color("#5B585B"))
	_add_box_mesh(s_root, "WelcomeSignChain_R", Vector3(0.06, 0.48, 0.06), Vector3(0.75, 3.52, 15.0), Vector3.ZERO, "south_arch", Color("#5B585B"))
	_add_box_mesh(s_root, "WelcomeSignBoard", Vector3(2.15, 0.74, 0.16), Vector3(0.0, 3.05, 15.0), Vector3.ZERO, "south_arch", Color("#B9A483"))

	# Flanking Low Stone Garden Walls connecting Welcome Arch to SW & SE bounds
	_add_box_mesh(s_root, "SouthBorderWall_W", Vector3(2.2, 1.25, 0.58), Vector3(-4.0, 0.625, 15.0), Vector3.ZERO, "south_arch", Color("#B5AEA4"))
	_add_box_mesh(s_root, "SouthBorderWall_E", Vector3(2.2, 1.25, 0.58), Vector3(4.0, 0.625, 15.0), Vector3.ZERO, "south_arch", Color("#B5AEA4"))
	_add_box_mesh(s_root, "SouthGardenHedge_E", Vector3(13.0, 1.20, 0.75), Vector3(11.3, 0.60, 11.2), Vector3.ZERO, "bakery", Color("#7A926B"))

	# Wooden Crates & Flower Barrels lining boardwalk sides (flush clusters -> zero <0.85m pinch traps!)
	# Group A (Archway-adjacent crates flush against WelcomeArchPlinth)
	for arch_c in [{"name": "SouthCrate_W2", "pos": Vector3(-2.85, 0.16, 14.18), "yaw": 6.0}, {"name": "SouthCrate_E2", "pos": Vector3(2.85, 0.16, 14.18), "yaw": -8.0}]:
		var ap: Vector3 = arch_c["pos"]
		_add_box_mesh(s_root, arch_c["name"], Vector3(0.70, 0.58, 0.70), ap + Vector3(0.0, 0.29, 0.0), Vector3(0.0, float(arch_c["yaw"]), 0.0), "south_arch", Color("#9E8B78"))
		_add_static_box_col(s_root, Vector3(0.74, 0.62, 0.78), ap + Vector3(0.0, 0.31, 0.04), Vector3.ZERO, "south_arch", String(arch_c["name"]) + "_Col")

	# Group B (Boardwalk entry crate + flower barrel pairs, >= 2.0m from Archway crates!)
	for side_tag in ["W", "E"]:
		var sx := -2.95 if side_tag == "W" else 2.95
		var cpos := Vector3(sx, 0.16, 11.15)
		var bpos := Vector3(sx, 0.16, 11.85)
		_add_box_mesh(s_root, "SouthCrate_%s1" % side_tag, Vector3(0.72, 0.64, 0.72), cpos + Vector3(0.0, 0.32, 0.0), Vector3(0.0, 10.0 if side_tag == "W" else -10.0, 0.0), "south_arch", Color("#9E8B78"))
		_add_cyl_mesh(s_root, "SouthFlowerBarrel_%s" % side_tag, 0.34, 0.30, 0.64, 12, bpos + Vector3(0.0, 0.32, 0.0), Vector3.ZERO, "south_arch", Color("#8C7966"))
		_add_sphere_mesh(s_root, "SouthFlowerBarrel_%s_Bloom" % side_tag, 0.36, Vector3(1.1, 0.75, 1.1), bpos + Vector3(0.0, 0.74, 0.0), "south_arch", Color("#8FA480"))
		_add_static_box_col(s_root, Vector3(0.78, 1.0, 1.44), Vector3(sx, 0.66, 11.50), Vector3.ZERO, "south_arch", "SouthBoardwalkCluster_%s_Col" % side_tag)

	# Overhead Clothesline Poles & Rope across South Avenue in front of Welcome Arch (visible in cam_04!)
	_add_cyl_mesh(s_root, "SouthClothesPole_W", 0.09, 0.11, 4.35, 8, Vector3(-3.55, 2.18, 16.05), Vector3.ZERO, "clothesline")
	_add_cyl_mesh(s_root, "SouthClothesPole_E", 0.09, 0.11, 4.35, 8, Vector3(3.55, 2.18, 16.05), Vector3.ZERO, "clothesline")
	var sc_a := Vector3(-3.55, 4.18, 16.05)
	var sc_b := Vector3(3.55, 4.18, 16.05)
	_add_catenary_rope(s_root, "SouthClotheslineRope", sc_a, sc_b, 0.28, "clothesline")
	(anim_anchors["clotheslines"] as Array).append({"name": "SouthAveClothesline", "start": sc_a, "end": sc_b, "sag": 0.28})

	# Foreground Stone Gatepost Pillars & Hanging Iron Street Lamps at z = 17.4 (right in front of cam_04!)
	for fx in [-2.65, 2.65]:
		var tag := "W" if fx < 0 else "E"
		var fpos := Vector3(fx, 0.0, 17.45)
		_add_box_mesh(s_root, "SouthFgPillarBase_" + tag, Vector3(0.98, 1.25, 0.98), fpos + Vector3(0.0, 0.625, 0.0), Vector3.ZERO, "foreground_lamp", Color("#B9B2A7"))
		_add_box_mesh(s_root, "SouthFgPillarShaft_" + tag, Vector3(0.76, 1.85, 0.76), fpos + Vector3(0.0, 2.15, 0.0), Vector3.ZERO, "foreground_lamp", Color("#C5BEB3"))
		_add_box_mesh(s_root, "SouthFgPillarCap_" + tag, Vector3(0.92, 0.24, 0.92), fpos + Vector3(0.0, 3.18, 0.0), Vector3.ZERO, "foreground_lamp", Color("#D2CBC0"))
		_add_cyl_mesh(s_root, "SouthFgLampPost_" + tag, 0.07, 0.10, 1.05, 8, fpos + Vector3(0.0, 3.80, 0.0), Vector3.ZERO, "foreground_lamp")
		_add_cyl_mesh(s_root, "SouthFgLanternGlass_" + tag, 0.18, 0.14, 0.30, 6, fpos + Vector3(0.0, 4.35, 0.0), Vector3.ZERO, "foreground_lamp", Color("#E6DFC8"))
		_add_static_box_col(s_root, Vector3(0.98, 3.4, 0.98), fpos + Vector3(0.0, 1.7, 0.0), Vector3.ZERO, "foreground_lamp", "SouthFgPillarCol_" + tag)


# ---------------------------------------------------------------------------
# 8. Zone 5 (cam_05_inn_courtyard_sw): x < -5.6, z > 1.2
#    Wooden steps & terrace, beer sign, tavern tables/barrels, flower pots,
#    overhead clothesline, chimney smoke, foreground barrel stack & pillar occluder
# ---------------------------------------------------------------------------
func _build_inn_courtyard_cam05() -> void:
	var c_root := Node3D.new()
	c_root.name = "Zone05_InnCourtyardSW"
	add_child(c_root)

	# Raised Wooden Tavern Deck (y = +0.24m, x in [-15.2, -10.2], z in [8.4, 13.8] flush to south/west walls)
	_add_box_mesh(c_root, "InnWoodenDeck", Vector3(5.0, 0.24, 5.4), Vector3(-12.7, 0.12, 11.1), Vector3.ZERO, "inn_courtyard", Color("#9B8269"))
	_add_static_box_col(c_root, Vector3(5.0, 0.24, 5.4), Vector3(-12.7, 0.12, 11.1), Vector3.ZERO, "inn_courtyard", "InnWoodenDeckCol", true)

	# East-facing 2-step Wooden Stairs connecting cobblestones (y=0) to deck (y=+0.24)
	_add_box_mesh(c_root, "InnDeckStep1", Vector3(0.45, 0.12, 3.0), Vector3(-9.98, 0.06, 10.6), Vector3.ZERO, "inn_courtyard", Color("#AD9277"))
	_add_box_mesh(c_root, "InnDeckStep2", Vector3(0.45, 0.24, 3.0), Vector3(-10.18, 0.12, 10.6), Vector3.ZERO, "inn_courtyard", Color("#A48A6F"))
	_add_smooth_ramp_col_x(c_root, "InnDeckStairsRampCol", -9.55, 0.0, -10.25, 0.24, 9.1, 12.1)

	# Outdoor Tavern Wooden Table + Stools on the wooden deck (generous >= 1.4m clearance all around!)
	var tbl_pos := Vector3(-12.4, 0.24, 10.6)
	_add_cyl_mesh(c_root, "TavernTableTop", 0.62, 0.62, 0.10, 14, tbl_pos + Vector3(0.0, 0.72, 0.0), Vector3.ZERO, "inn_courtyard", Color("#A68C70"))
	_add_cyl_mesh(c_root, "TavernTableLeg", 0.16, 0.24, 0.68, 10, tbl_pos + Vector3(0.0, 0.34, 0.0), Vector3.ZERO, "inn_courtyard", Color("#7B6652"))
	_add_cyl_mesh(c_root, "TavernStool_1", 0.22, 0.20, 0.44, 10, tbl_pos + Vector3(-0.78, 0.22, 0.15), Vector3.ZERO, "inn_courtyard", Color("#8E7861"))
	_add_cyl_mesh(c_root, "TavernStool_2", 0.22, 0.20, 0.44, 10, tbl_pos + Vector3(0.75, 0.22, -0.22), Vector3.ZERO, "inn_courtyard", Color("#8E7861"))
	_add_static_cyl_col(c_root, 0.90, 1.2, tbl_pos + Vector3(0.0, 0.6, 0.0), "inn_courtyard", "TavernTableClusterCol")

	# Courtyard barrels tucked flush against West Garden Wall (-15.5)
	_add_cyl_mesh(c_root, "CourtyardBarrel_NW1", 0.36, 0.34, 0.88, 12, Vector3(-15.05, 0.24 + 0.44, 9.0), Vector3.ZERO, "inn_courtyard", Color("#8F7E6D"))
	_add_cyl_mesh(c_root, "CourtyardBarrel_NW2", 0.34, 0.32, 0.82, 12, Vector3(-15.05, 0.24 + 0.41, 9.85), Vector3.ZERO, "inn_courtyard", Color("#8F7E6D"))
	_add_static_box_col(c_root, Vector3(1.10, 1.1, 1.80), Vector3(-15.10, 0.75, 9.42), Vector3.ZERO, "inn_courtyard", "CourtyardWestBarrelsCol")

	# Flower pots: one on deck corner, one cleanly spaced (>= 1.4m from Inn & walkway!)
	for fp in [{"n": "CourtyardPot_A", "p": Vector3(-10.6, 0.24, 8.75)}, {"n": "CourtyardPot_B", "p": Vector3(-8.1, 0.0, 8.8)}]:
		var p: Vector3 = fp["p"]
		_add_cyl_mesh(c_root, fp["n"], 0.28, 0.22, 0.38, 10, p + Vector3(0.0, 0.19, 0.0), Vector3.ZERO, "inn_courtyard", Color("#9D7A62"))
		_add_sphere_mesh(c_root, String(fp["n"]) + "_Bush", 0.30, Vector3(1.1, 0.8, 1.1), p + Vector3(0.0, 0.50, 0.0), "inn_courtyard", Color("#88A07A"))
	_add_static_cyl_col(c_root, 0.34, 0.9, Vector3(-8.1, 0.45, 8.8), "inn_courtyard", "CourtyardPotBCol")

	# Courtyard South Stone Garden Wall & Overhead Clothesline Pole
	_add_box_mesh(c_root, "InnCourtyardSouthWall", Vector3(11.2, 1.25, 0.56), Vector3(-10.3, 0.625, 14.2), Vector3.ZERO, "inn_courtyard", Color("#B4ADA3"))
	_add_cyl_mesh(c_root, "InnClothesPole_E", 0.09, 0.11, 4.10, 8, Vector3(-6.4, 2.05, 13.6), Vector3.ZERO, "clothesline")
	var ic_a := Vector3(-11.8, 3.95, 6.6) # Anchored at Inn SW eave
	var ic_b := Vector3(-6.4, 3.95, 13.6)
	_add_catenary_rope(c_root, "InnCourtyardClotheslineRope", ic_a, ic_b, 0.34, "clothesline")
	(anim_anchors["clotheslines"] as Array).append({"name": "InnCourtyardClothesline", "start": ic_a, "end": ic_b, "sag": 0.34})

	# Foreground Beer Barrels & Stone/Timber Pergola Pillar Occluder flush against south courtyard wall (z=13.75)
	for fg in [{"name": "InnFgPillar_E", "pos": Vector3(-7.2, 0.0, 13.65)}, {"name": "InnFgPillar_W", "pos": Vector3(-12.8, 0.0, 13.65)}]:
		var fpos: Vector3 = fg["pos"]
		_add_box_mesh(c_root, String(fg["name"]) + "_Stone", Vector3(0.88, 1.15, 0.88), fpos + Vector3(0.0, 0.575, 0.0), Vector3.ZERO, "inn_courtyard", Color("#B9B2A7"))
		_add_box_mesh(c_root, String(fg["name"]) + "_Timber", Vector3(0.38, 2.25, 0.38), fpos + Vector3(0.0, 2.25, 0.0), Vector3.ZERO, "inn_courtyard", Color("#7B6550"))
		_add_cyl_mesh(c_root, String(fg["name"]) + "_Barrel", 0.38, 0.36, 0.92, 12, fpos + Vector3(-0.72, 0.46, -0.10), Vector3.ZERO, "inn_courtyard", Color("#8F7E6D"))
		_add_static_box_col(c_root, Vector3(1.55, 3.2, 1.15), fpos + Vector3(-0.35, 1.6, 0.05), Vector3.ZERO, "inn_courtyard", String(fg["name"]) + "_Col")


# ---------------------------------------------------------------------------
# 9. Zone 6 (cam_06_blacksmith_alley_nw): x < -5.6, z <= 1.2
#    Stone Forge + Tall Chimney, Anvil, Weapon Rack, Firewood, Long Stone Water Trough,
#    Low Stone Wall, Foreground Wooden Supply Rack & Handcart Occluder
# ---------------------------------------------------------------------------
func _build_blacksmith_alley_cam06() -> void:
	var a_root := Node3D.new()
	a_root.name = "Zone06_BlacksmithAlleyNW"
	add_child(a_root)

	# Outdoor Stone Forge Furnace + Tall Chimney flush against West Garden Wall (-15.5) at (-14.1, 0, -4.6)
	var fg := Node3D.new()
	fg.name = "OutdoorStoneForge"
	fg.position = Vector3(-14.1, 0.0, -4.6)
	a_root.add_child(fg)

	_add_box_mesh(fg, "ForgeBase", Vector3(1.95, 1.15, 2.05), Vector3(0.0, 0.575, 0.0), Vector3.ZERO, "smithy_props", Color("#989088"))
	_add_box_mesh(fg, "ForgeHearthBack", Vector3(0.65, 1.25, 1.95), Vector3(-0.62, 1.75, 0.0), Vector3.ZERO, "smithy_props", Color("#8D857E"))
	_add_box_mesh(fg, "ForgeHearthSide_N", Vector3(1.85, 1.25, 0.42), Vector3(0.0, 1.75, -0.78), Vector3.ZERO, "smithy_props", Color("#8D857E"))
	_add_box_mesh(fg, "ForgeHearthSide_S", Vector3(1.85, 1.25, 0.42), Vector3(0.0, 1.75, 0.78), Vector3.ZERO, "smithy_props", Color("#8D857E"))
	_add_box_mesh(fg, "ForgeHood", Vector3(1.85, 1.05, 1.95), Vector3(-0.05, 2.85, 0.0), Vector3.ZERO, "smithy_props", Color("#A49C93"))
	var yard_ch := _add_box_mesh(fg, "ForgeTallChimney", Vector3(1.05, 2.75, 1.05), Vector3(-0.35, 4.75, 0.0), Vector3.ZERO, "smithy_props", Color("#9E968D"))
	_add_box_mesh(fg, "ForgeChimneyCap", Vector3(1.24, 0.22, 1.24), Vector3(-0.35, 6.20, 0.0), Vector3.ZERO, "smithy_props", Color("#B5ADA3"))
	# Firewood stack snug against west/south side of forge (no gap trap!)
	for fw in range(3):
		_add_cyl_mesh(fg, "FirewoodLog_%d" % fw, 0.14, 0.14, 1.25, 8, Vector3(-0.95 - float(fw % 2) * 0.22, 0.16 + float(fw / 2) * 0.24, 0.0), Vector3(90.0, 0.0, 0.0), "smithy_props", Color("#876E55"))
	_add_static_box_col(fg, Vector3(2.85, 4.0, 2.15), Vector3(-0.42, 2.0, 0.0), Vector3.ZERO, "smithy_props", "OutdoorForgeCol")

	anim_anchors["forge_fire"] = fg.position + Vector3(0.35, 1.20, 0.0)
	(anim_anchors["chimneys"] as Array).append({"name": "YardForgeChimney", "pos": fg.position + yard_ch.position + Vector3(0.0, 1.50, 0.0), "amount": 22})

	# Iron Anvil on Oak Stump at (-10.8, 0.0, -4.8) (1.8m+ gap from forge!)
	var av := Node3D.new()
	av.name = "SmithyAnvil"
	av.position = Vector3(-10.8, 0.0, -4.8)
	a_root.add_child(av)
	_add_cyl_mesh(av, "AnvilStump", 0.34, 0.38, 0.56, 10, Vector3(0.0, 0.28, 0.0), Vector3.ZERO, "smithy_props", Color("#7C6650"))
	_add_box_mesh(av, "AnvilFoot", Vector3(0.56, 0.18, 0.42), Vector3(0.0, 0.64, 0.0), Vector3.ZERO, "smithy_props", Color("#5B585B"))
	_add_box_mesh(av, "AnvilHorn", Vector3(0.86, 0.24, 0.32), Vector3(0.0, 0.84, 0.0), Vector3.ZERO, "smithy_props", Color("#4A474A"))
	_add_static_cyl_col(av, 0.46, 1.2, Vector3(0.0, 0.6, 0.0), "smithy_props", "SmithyAnvilCol")

	# Weapon Rack flush against West Garden Wall at (-15.05, 0.0, -7.25)
	var wr := Node3D.new()
	wr.name = "SmithyWeaponRack"
	wr.position = Vector3(-15.05, 0.0, -7.25)
	wr.rotation_degrees.y = 90.0
	a_root.add_child(wr)
	_add_box_mesh(wr, "RackBase", Vector3(1.65, 0.22, 0.56), Vector3(0.0, 0.11, 0.0), Vector3.ZERO, "smithy_props", Color("#7D6852"))
	_add_box_mesh(wr, "RackPost_L", Vector3(0.14, 1.65, 0.14), Vector3(-0.72, 0.92, 0.0), Vector3.ZERO, "smithy_props", Color("#7D6852"))
	_add_box_mesh(wr, "RackPost_R", Vector3(0.14, 1.65, 0.14), Vector3(0.72, 0.92, 0.0), Vector3.ZERO, "smithy_props", Color("#7D6852"))
	_add_box_mesh(wr, "RackCrossbar", Vector3(1.68, 0.14, 0.18), Vector3(0.0, 1.48, 0.0), Vector3.ZERO, "smithy_props", Color("#87715B"))
	for sx in [-0.42, 0.0, 0.42]:
		_add_box_mesh(wr, "RackBlade_%.1f" % sx, Vector3(0.12, 1.15, 0.06), Vector3(sx, 0.85, 0.10), Vector3(-8.0, 0.0, 0.0), "smithy_props", Color("#9EA4AB"))
	_add_static_box_col(wr, Vector3(1.65, 1.7, 0.95), Vector3(0.0, 0.85, -0.15), Vector3.ZERO, "smithy_props", "SmithyWeaponRackCol")

	# Long Stone Quenching Water Trough at (-7.3, 0.0, -4.2) (>= 1.14m clearance in all 4 directions!)
	var tr := Node3D.new()
	tr.name = "SmithyWaterTrough"
	tr.position = Vector3(-7.3, 0.0, -4.2)
	a_root.add_child(tr)
	_add_box_mesh(tr, "TroughWall_W", Vector3(0.16, 0.78, 1.85), Vector3(-0.34, 0.39, 0.0), Vector3.ZERO, "smithy_props", Color("#ABA399"))
	_add_box_mesh(tr, "TroughWall_E", Vector3(0.16, 0.78, 1.85), Vector3(0.34, 0.39, 0.0), Vector3.ZERO, "smithy_props", Color("#ABA399"))
	_add_box_mesh(tr, "TroughWall_N", Vector3(0.84, 0.78, 0.16), Vector3(0.0, 0.39, -0.84), Vector3.ZERO, "smithy_props", Color("#ABA399"))
	_add_box_mesh(tr, "TroughWall_S", Vector3(0.84, 0.78, 0.16), Vector3(0.0, 0.39, 0.84), Vector3.ZERO, "smithy_props", Color("#ABA399"))
	_add_box_mesh(tr, "TroughBase", Vector3(0.84, 0.56, 1.85), Vector3(0.0, 0.28, 0.0), Vector3.ZERO, "smithy_props", Color("#76989E"))
	_add_static_box_col(tr, Vector3(0.88, 0.9, 1.88), Vector3(0.0, 0.45, 0.0), Vector3.ZERO, "smithy_props", "SmithyWaterTroughCol")
	anim_anchors["blacksmith_trough"] = {"pos": tr.position + Vector3(0.0, 0.69, 0.0), "size": Vector2(0.56, 1.52)}

	# Low Stone Wall along z = -2.0 (x in [-15.5, -11.6])
	_add_box_mesh(a_root, "SmithyLowWallBody", Vector3(3.9, 0.92, 0.48), Vector3(-13.55, 0.46, -2.0), Vector3.ZERO, "smithy_props", Color("#AFA89E"))
	_add_box_mesh(a_root, "SmithyLowWallCap", Vector3(4.0, 0.14, 0.56), Vector3(-13.55, 0.98, -2.0), Vector3.ZERO, "smithy_props", Color("#C4BDB2"))
	_add_static_box_col(a_root, Vector3(3.9, 1.2, 0.54), Vector3(-13.55, 0.6, -2.0), Vector3.ZERO, "smithy_props", "SmithyLowWallCol")

	# Foreground Wooden Supply Rack at (-9.3, 0.0, -1.6) (>= 1.5m gaps on both sides!)
	var rk := Node3D.new()
	rk.name = "SmithyFgWoodenRack"
	rk.position = Vector3(-9.3, 0.0, -1.6)
	rk.rotation_degrees.y = -10.0
	a_root.add_child(rk)
	_add_box_mesh(rk, "FgRackPost_L", Vector3(0.16, 2.35, 0.16), Vector3(-0.68, 1.18, 0.0), Vector3.ZERO, "smithy_props", Color("#7D6752"))
	_add_box_mesh(rk, "FgRackPost_R", Vector3(0.16, 2.35, 0.16), Vector3(0.68, 1.18, 0.0), Vector3.ZERO, "smithy_props", Color("#7D6752"))
	_add_box_mesh(rk, "FgRackShelf_1", Vector3(1.52, 0.10, 0.52), Vector3(0.0, 0.72, 0.0), Vector3.ZERO, "smithy_props", Color("#9B836B"))
	_add_box_mesh(rk, "FgRackShelf_2", Vector3(1.52, 0.10, 0.52), Vector3(0.0, 1.48, 0.0), Vector3.ZERO, "smithy_props", Color("#9B836B"))
	_add_gable_roof(rk, "FgRackRoof", 1.72, 0.45, 0.85, Vector3(0.0, 2.25, 0.0), Vector3.ZERO, "smithy_props", Color("#938375"))
	_add_static_box_col(rk, Vector3(1.55, 2.4, 0.56), Vector3(0.0, 1.2, 0.0), Vector3.ZERO, "smithy_props", "SmithyFgWoodenRackCol")

	# Foreground Wooden Handcart Occluder at (-6.7, 0.0, -1.1) (>= 1.2m clear to rack and Inn!)
	var ct := Node3D.new()
	ct.name = "SmithyFgHandcart"
	ct.position = Vector3(-6.7, 0.0, -1.1)
	ct.rotation_degrees.y = -22.0
	a_root.add_child(ct)
	_add_box_mesh(ct, "CartBed", Vector3(1.25, 0.42, 0.82), Vector3(0.0, 0.56, 0.0), Vector3.ZERO, "smithy_props", Color("#998068"))
	_add_box_mesh(ct, "CartHandle_L", Vector3(0.70, 0.08, 0.08), Vector3(0.85, 0.48, -0.32), Vector3(0.0, 0.0, -10.0), "smithy_props", Color("#7D6752"))
	_add_box_mesh(ct, "CartHandle_R", Vector3(0.70, 0.08, 0.08), Vector3(0.85, 0.48, 0.32), Vector3(0.0, 0.0, -10.0), "smithy_props", Color("#7D6752"))
	_add_cyl_mesh(ct, "CartWheel_L", 0.34, 0.34, 0.10, 12, Vector3(-0.15, 0.34, -0.48), Vector3(90.0, 0.0, 0.0), "smithy_props", Color("#6B5846"))
	_add_cyl_mesh(ct, "CartWheel_R", 0.34, 0.34, 0.10, 12, Vector3(-0.15, 0.34, 0.48), Vector3(90.0, 0.0, 0.0), "smithy_props", Color("#6B5846"))
	_add_static_box_col(ct, Vector3(1.45, 1.0, 0.96), Vector3(0.05, 0.5, 0.0), Vector3.ZERO, "smithy_props", "SmithyFgHandcartCol")


# ---------------------------------------------------------------------------
# 10. Zone 7 (cam_07_windmill_terrace_ne): x > 4.8, z < -4.8, y=+0.60m
#     Stone Overlook Balustrade, Flowerbeds & Wooden Crates,
#     Foreground Vine-Draped Stone Flower Pergola & Pillar Occluders
# ---------------------------------------------------------------------------
func _build_windmill_terrace_cam07() -> void:
	var n_root := Node3D.new()
	n_root.name = "Zone07_WindmillTerraceNE"
	add_child(n_root)

	var gy := 0.60

	# East Stone Overlook Balustrade along x = 18.0, z in [-14.8, -8.55]
	_add_box_mesh(n_root, "OverlookBalBase", Vector3(0.44, 0.32, 6.4), Vector3(18.0, gy + 0.16, -11.68), Vector3.ZERO, "ne_terrace_props", Color("#B5AEA4"))
	_add_box_mesh(n_root, "OverlookBalTop", Vector3(0.50, 0.14, 6.5), Vector3(18.0, gy + 0.66, -11.68), Vector3.ZERO, "ne_terrace_props", Color("#C6BFB4"))
	for i in range(6):
		var bz := -14.2 + float(i) * 1.05
		_add_box_mesh(n_root, "OverlookBaluster_%d" % i, Vector3(0.20, 0.36, 0.18), Vector3(18.0, gy + 0.41, bz), Vector3.ZERO, "ne_terrace_props", Color("#C0B9AE"))

	# Flowerbed & Wooden Flour Crates visible beside Manor & Windmill Overlook!
	_add_box_mesh(n_root, "TerraceFlowerbedBox", Vector3(2.15, 0.48, 0.78), Vector3(12.1, gy + 0.24, -13.8), Vector3.ZERO, "ne_terrace_props", Color("#B8B1A7"))
	_add_sphere_mesh(n_root, "TerraceFlowerFoliage_A", 0.38, Vector3(1.2, 0.78, 0.85), Vector3(11.6, gy + 0.62, -13.8), "ne_terrace_props", Color("#879E7B"))
	_add_sphere_mesh(n_root, "TerraceFlowerFoliage_B", 0.36, Vector3(1.15, 0.75, 0.85), Vector3(12.6, gy + 0.60, -13.8), "ne_terrace_props", Color("#93AA85"))
	_add_static_box_col(n_root, Vector3(2.2, 0.9, 0.82), Vector3(12.1, gy + 0.45, -13.8), Vector3.ZERO, "ne_terrace_props", "TerraceFlowerbedCol")

	# Stacked flour crates & grain barrel flush against East Overlook balustrade (clearly visible above balustrade!)
	_add_box_mesh(n_root, "WindmillCrate_1", Vector3(0.80, 0.72, 0.80), Vector3(17.1, gy + 0.36, -9.85), Vector3.ZERO, "ne_terrace_props", Color("#9E8D7B"))
	_add_box_mesh(n_root, "WindmillCrate_2", Vector3(0.62, 0.54, 0.62), Vector3(17.1, gy + 0.99, -9.85), Vector3(0.0, 18.0, 0.0), "ne_terrace_props", Color("#AA9885"))
	_add_cyl_mesh(n_root, "WindmillGrainBarrel", 0.36, 0.34, 0.90, 12, Vector3(17.15, gy + 0.45, -10.85), Vector3.ZERO, "ne_terrace_props", Color("#8F7E6D"))
	_add_static_box_col(n_root, Vector3(1.25, 1.4, 1.90), Vector3(17.15, gy + 0.7, -10.35), Vector3.ZERO, "ne_terrace_props", "WindmillOverlookCratesCol")

	# Foreground Flower Pergola Trellis Arch sitting cleanly on TerraceBalustrade_R (z = -8.55, x = 8.4 .. 11.4)!
	# Occludes Aren walking across the upper terrace (z = -9.5..-11.5) in cam_07!
	for px in [8.4, 11.4]:
		var tag := "L" if px < 10.0 else "R"
		_add_box_mesh(n_root, "TerracePergolaPillar_" + tag, Vector3(0.46, 2.35, 0.46), Vector3(px, gy + 1.18, -8.55), Vector3.ZERO, "ne_terrace_props", Color("#C4BDB2"))
	_add_box_mesh(n_root, "TerracePergolaBeam", Vector3(3.6, 0.22, 0.44), Vector3(9.9, gy + 2.42, -8.55), Vector3.ZERO, "ne_terrace_props", Color("#7C6650"))
	_add_sphere_mesh(n_root, "TerracePergolaVines_A", 0.42, Vector3(1.5, 0.65, 0.75), Vector3(9.1, gy + 2.58, -8.55), "ne_terrace_props", Color("#7D986D"))
	_add_sphere_mesh(n_root, "TerracePergolaVines_B", 0.40, Vector3(1.4, 0.65, 0.75), Vector3(10.7, gy + 2.56, -8.55), "ne_terrace_props", Color("#87A376"))

	# Foreground Lower-Terrace Stone Pillar & Flower Planter at (5.8, 0.0, -5.2) (clear >= 1.8m all sides)
	var fgp := Node3D.new()
	fgp.name = "NEFgStoneFlowerPillar"
	fgp.position = Vector3(5.8, 0.0, -5.2)
	n_root.add_child(fgp)
	_add_box_mesh(fgp, "FgPillarBase", Vector3(0.84, 0.95, 0.84), Vector3(0.0, 0.475, 0.0), Vector3.ZERO, "ne_terrace_props", Color("#B9B2A7"))
	_add_box_mesh(fgp, "FgPillarShaft", Vector3(0.56, 1.55, 0.56), Vector3(0.0, 1.72, 0.0), Vector3.ZERO, "ne_terrace_props", Color("#C6BFB4"))
	_add_box_mesh(fgp, "FgPillarCap", Vector3(0.76, 0.20, 0.76), Vector3(0.0, 2.58, 0.0), Vector3.ZERO, "ne_terrace_props", Color("#D2CBC0"))
	_add_sphere_mesh(fgp, "FgPillarUrnBloom", 0.36, Vector3(1.15, 0.82, 1.15), Vector3(0.0, 2.86, 0.0), "ne_terrace_props", Color("#879E7B"))
	_add_static_box_col(fgp, Vector3(0.86, 2.6, 0.86), Vector3(0.0, 1.3, 0.0), Vector3.ZERO, "ne_terrace_props", "NEFgStonePillarCol")


# ---------------------------------------------------------------------------
# Material Mode Switching (Clay, Depth, Normal, Occluder, PartID, WhiteboxPreview, PreRendered)
# ---------------------------------------------------------------------------
func apply_clay_materials() -> void:
	for mi in whitebox_meshes:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var mat := StandardMaterial3D.new()
		mat.albedo_color = mi.get_meta("clay_color", Color("#C4C0B9"))
		mat.roughness = 0.88
		mat.metallic = 0.0
		mi.material_override = mat


func apply_whitebox_preview_materials(sun_dir_world: Vector3 = Vector3.ZERO) -> void:
	var _unused := sun_dir_world
	for mi in whitebox_meshes:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var mat := ShaderMaterial.new()
		mat.shader = _catcher_shader
		mat.set_shader_parameter("use_whitebox_preview", true)
		mat.set_shader_parameter("whitebox_color", mi.get_meta("clay_color", Color("#C4C0B9")))
		var sem: String = str(mi.get_meta("semantic_id", ""))
		mat.set_shader_parameter("whitebox_grid_scale", 0.5 if (sem == "ground" or sem == "terrace_stairs") else 0.0)
		mi.material_override = mat


func apply_prerendered_material(bg_mat: ShaderMaterial) -> void:
	for mi in whitebox_meshes:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = bg_mat


func apply_depth_materials(near_dist: float, far_dist: float, packed16: bool = false) -> void:
	var sh := Shader.new()
	if not packed16:
		sh.code = """
shader_type spatial;
render_mode unshaded, depth_draw_opaque, cull_back, fog_disabled;
uniform float near_dist = 5.0;
uniform float far_dist = 40.0;
varying float v_view_z;
vec3 srgb_to_lin(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}
void vertex() {
	vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v_view_z = -vp.z;
}
void fragment() {
	float t = clamp((v_view_z - near_dist) / max(far_dist - near_dist, 0.001), 0.0, 1.0);
	float d = clamp(1.0 - t * 0.92, 0.08, 1.0);
	ALBEDO = srgb_to_lin(vec3(d));
}
"""
	else:
		sh.code = """
shader_type spatial;
render_mode unshaded, depth_draw_opaque, cull_back, fog_disabled;
uniform float near_dist = 5.0;
uniform float far_dist = 40.0;
varying float v_view_z;
vec3 srgb_to_lin(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}
void vertex() {
	vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v_view_z = -vp.z;
}
void fragment() {
	float t = clamp((v_view_z - near_dist) / max(far_dist - near_dist, 0.001), 0.0, 1.0);
	float d = 1.0 - t;
	float hi = floor(d * 255.0) / 255.0;
	float lo = fract(d * 255.0);
	ALBEDO = srgb_to_lin(vec3(hi, lo, 0.5));
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("near_dist", near_dist)
	mat.set_shader_parameter("far_dist", far_dist)
	for mi in whitebox_meshes:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = mat


func apply_normal_materials() -> void:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, depth_draw_opaque, cull_back, fog_disabled;
vec3 srgb_to_lin(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}
void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 enc = clamp(n * 0.5 + 0.5, vec3(0.0), vec3(1.0));
	ALBEDO = srgb_to_lin(enc);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	for mi in whitebox_meshes:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = mat


func apply_occluder_id_materials(per_part: bool = false) -> void:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, depth_draw_opaque, cull_back, fog_disabled;
uniform vec4 id_col = vec4(1.0, 0.0, 1.0, 1.0);
vec3 srgb_to_lin(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}
void fragment() {
	ALBEDO = srgb_to_lin(id_col.rgb);
}
"""
	var cache: Dictionary = {}
	for mi in whitebox_meshes:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not per_part:
			var sem: String = str(mi.get_meta("semantic_id", "ground"))
			if not cache.has(sem):
				var mat := ShaderMaterial.new()
				mat.shader = sh
				mat.set_shader_parameter("id_col", SEMANTIC_COLORS.get(sem, Color("#808080")))
				cache[sem] = mat
			mi.material_override = cache[sem]
		else:
			var pid := int(mi.get_meta("part_uid", 1))
			var col := Color(
				float((pid * 67 + 29) % 251) / 255.0,
				float((pid * 131 + 53) % 251) / 255.0,
				float((pid * 197 + 97) % 251) / 255.0,
				1.0
			)
			var mat := ShaderMaterial.new()
			mat.shader = sh
			mat.set_shader_parameter("id_col", col)
			mi.material_override = mat
