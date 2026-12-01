extends Node3D
class_name R35CombatVfx

## Round 35 High-Contrast Pooled 3D Combat VFX & Positional Feedback.
## - Zero per-frame mesh, material, or scene-tree allocations after `setup()`.
## - `cast_shadow = SHADOW_CASTING_SETTING_OFF` and `gi_mode = GI_MODE_DISABLED`
##   on every MeshInstance3D so static scene batching & light bakes are untouched.
## - Daylight High-Contrast Dual-Layer Design:
##   Each skill/impact effect pairs a saturated BLEND_MODE_MIX contour/base
##   layer (alpha 0.84~0.94) with a bright BLEND_MODE_ADD inner core, sized and
##   timed (0.36~0.65s) for crisp readability at 15~19m HD-2D overhead camera.

const ARC_SEGMENTS: int = 18
const BURST_POOL_SIZE: int = 8
const CANCEL_RING_POOL_SIZE: int = 4
const HEAL_POOL_SIZE: int = 4
const SLASH_POOL_SIZE: int = 8
const PIERCE_POOL_SIZE: int = 6
const NOVA_POOL_SIZE: int = 6
const TAUNT_POOL_SIZE: int = 3
const BUFF_POOL_SIZE: int = 4
const GUARD_POOL_SIZE: int = 4

const NOVA_PILLAR_COUNT: int = 8
const SPARK_COUNT: int = 3
const BUFF_PRISM_COUNT: int = 4

var _initialized: bool = false
var _clock: float = 0.0

# Diagnostic counters populated during _build_all_pools()
var _total_pooled_nodes: int = 0
var _total_mesh_instances: int = 0
var _total_materials: int = 0

# Prebuilt shared meshes (populated once in _build_all_pools)
var _slash_outer_narrow: ArrayMesh = null
var _slash_core_narrow: ArrayMesh = null
var _slash_outer_med: ArrayMesh = null
var _slash_core_med: ArrayMesh = null
var _slash_outer_wide: ArrayMesh = null
var _slash_core_wide: ArrayMesh = null

var _nova_flame_mesh: ArrayMesh = null
var _nova_earth_mesh: ArrayMesh = null
var _nova_wind_mesh: ArrayMesh = null
var _nova_holy_mesh: ArrayMesh = null
var _nova_halo_ring_mesh: ArrayMesh = null

# Persistent positional / warning nodes
var _target_ring_root: Node3D = null
var _front_arc_mat: StandardMaterial3D = null
var _flank_left_mat: StandardMaterial3D = null
var _flank_right_mat: StandardMaterial3D = null
var _rear_arc_mat: StandardMaterial3D = null
var _front_arrow_mat: StandardMaterial3D = null

var _aggro_ring_root: Node3D = null
var _aggro_ring_inner: MeshInstance3D = null
var _aggro_ring_mat: StandardMaterial3D = null
var _aggro_ring_core_mat: StandardMaterial3D = null
var _aggro_tether_mesh: MeshInstance3D = null
var _aggro_tether_mat: StandardMaterial3D = null

var _telegraph_root: Node3D = null
var _telegraph_border_mesh: MeshInstance3D = null
var _telegraph_border_rim_mesh: MeshInstance3D = null
var _telegraph_fill_mesh: MeshInstance3D = null
var _telegraph_wave_edge_mesh: MeshInstance3D = null
var _telegraph_border_mat: StandardMaterial3D = null
var _telegraph_border_rim_mat: StandardMaterial3D = null
var _telegraph_fill_mat: StandardMaterial3D = null
var _telegraph_wave_edge_mat: StandardMaterial3D = null

var _enemy_guard_root: Node3D = null
var _enemy_guard_plate_mat: StandardMaterial3D = null
var _enemy_guard_frame_mat: StandardMaterial3D = null
var _enemy_guard_glow_mat: StandardMaterial3D = null

var _enemy_windup_root: Node3D = null
var _windup_star_pivot: Node3D = null
var _windup_star_mix_mat: StandardMaterial3D = null
var _windup_star_add_mat: StandardMaterial3D = null
var _windup_shrink_pivot: Node3D = null
var _windup_shrink_mix_mat: StandardMaterial3D = null
var _windup_shrink_add_mat: StandardMaterial3D = null
var _windup_target_mix_mat: StandardMaterial3D = null

# Pooled effect slots
var _burst_pool: Array[Dictionary] = []
var _burst_cursor: int = 0
var _cancel_pool: Array[Dictionary] = []
var _cancel_cursor: int = 0
var _heal_pool: Array[Dictionary] = []
var _heal_cursor: int = 0
var _slash_pool: Array[Dictionary] = []
var _slash_cursor: int = 0
var _pierce_pool: Array[Dictionary] = []
var _pierce_cursor: int = 0
var _nova_pool: Array[Dictionary] = []
var _nova_cursor: int = 0
var _taunt_pool: Array[Dictionary] = []
var _taunt_cursor: int = 0
var _buff_pool: Array[Dictionary] = []
var _buff_cursor: int = 0
var _guard_pool: Array[Dictionary] = []
var _guard_cursor: int = 0


func setup(root: Node3D) -> void:
	if root != null and is_instance_valid(root) and get_parent() != root:
		if get_parent() != null:
			get_parent().remove_child(self)
		root.add_child(self)
	if not _initialized:
		_build_all_pools()
		_initialized = true
	clear_all()


func _ensure_init() -> void:
	if not _initialized:
		_build_all_pools()
		_initialized = true


func _make_unshaded_mat(col: Color, additive: bool = false, priority: int = 2) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	mat.albedo_color = col
	mat.render_priority = priority
	_total_materials += 1
	return mat


func _make_mesh_inst(mesh: Mesh, mat: Material, node_name: String) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_total_mesh_instances += 1
	_total_pooled_nodes += 1
	return mi


func _make_pool_root(node_name: String, parent: Node3D = null) -> Node3D:
	var n: Node3D = Node3D.new()
	n.name = node_name
	if parent != null:
		parent.add_child(n)
	else:
		add_child(n)
	_total_pooled_nodes += 1
	return n


func _contrast_base_color(col: Color, alpha: float = 0.90) -> Color:
	var sat: float = clampf(col.s * 1.18 + 0.16, 0.25, 1.0) if col.s >= 0.08 else col.s
	var val: float = clampf(col.v * 0.66, 0.36, 0.78)
	return Color.from_hsv(col.h, sat, val, clampf(alpha, 0.0, 1.0))


func _bright_core_color(col: Color, white_mix: float = 0.52, alpha: float = 0.96) -> Color:
	var lit: Color = col.lerp(Color(1.0, 0.99, 0.95, 1.0), clampf(white_mix, 0.0, 1.0))
	lit.a = clampf(alpha, 0.0, 1.0)
	return lit


func _commit_tri_mesh(verts: PackedVector3Array, indices: PackedInt32Array) -> ArrayMesh:
	var count: int = verts.size()
	var normals: PackedVector3Array = PackedVector3Array()
	normals.resize(count)
	normals.fill(Vector3.UP)
	var uvs: PackedVector2Array = PackedVector2Array()
	uvs.resize(count)
	uvs.fill(Vector2.ZERO)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var am: ArrayMesh = ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am


func _build_box_mesh(sx: float, sy: float, sz: float) -> ArrayMesh:
	var hx: float = sx * 0.5
	var hy: float = sy * 0.5
	var hz: float = sz * 0.5
	var verts: PackedVector3Array = PackedVector3Array()
	var indices: PackedInt32Array = PackedInt32Array()
	_append_quad(verts, indices, Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz))
	_append_quad(verts, indices, Vector3(hx, -hy, -hz), Vector3(-hx, -hy, -hz), Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz))
	_append_quad(verts, indices, Vector3(-hx, hy, hz), Vector3(hx, hy, hz), Vector3(hx, hy, -hz), Vector3(-hx, hy, -hz))
	_append_quad(verts, indices, Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, -hy, hz), Vector3(-hx, -hy, hz))
	_append_quad(verts, indices, Vector3(hx, -hy, hz), Vector3(hx, -hy, -hz), Vector3(hx, hy, -hz), Vector3(hx, hy, hz))
	_append_quad(verts, indices, Vector3(-hx, -hy, -hz), Vector3(-hx, -hy, hz), Vector3(-hx, hy, hz), Vector3(-hx, hy, -hz))
	return _commit_tri_mesh(verts, indices)


func _append_quad(verts: PackedVector3Array, indices: PackedInt32Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var base: int = verts.size()
	verts.append(a)
	verts.append(b)
	verts.append(c)
	verts.append(d)
	indices.append(base)
	indices.append(base + 1)
	indices.append(base + 2)
	indices.append(base)
	indices.append(base + 2)
	indices.append(base + 3)


func _build_arc_annulus_mesh(start_deg: float, end_deg: float, r_inner: float, r_outer: float, segs: int = ARC_SEGMENTS) -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var indices: PackedInt32Array = PackedInt32Array()
	var s_rad: float = deg_to_rad(start_deg)
	var e_rad: float = deg_to_rad(end_deg)
	for i: int in range(segs + 1):
		var t: float = float(i) / float(segs)
		var a: float = lerpf(s_rad, e_rad, t)
		var sa: float = sin(a)
		var ca: float = cos(a)
		verts.append(Vector3(sa * r_inner, 0.0, ca * r_inner))
		verts.append(Vector3(sa * r_outer, 0.0, ca * r_outer))
		if i < segs:
			var b: int = i * 2
			indices.append(b)
			indices.append(b + 1)
			indices.append(b + 2)
			indices.append(b + 1)
			indices.append(b + 3)
			indices.append(b + 2)
	return _commit_tri_mesh(verts, indices)


func _build_disc_mesh(radius: float, segs: int = 32) -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var indices: PackedInt32Array = PackedInt32Array()
	verts.append(Vector3.ZERO)
	for i: int in range(segs + 1):
		var a: float = TAU * float(i) / float(segs)
		verts.append(Vector3(sin(a) * radius, 0.0, cos(a) * radius))
		if i < segs:
			indices.append(0)
			indices.append(i + 1)
			indices.append(i + 2)
	return _commit_tri_mesh(verts, indices)


func _build_chevron_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array([
		Vector3(0.0, 0.0, 1.32),
		Vector3(-0.20, 0.0, 1.06),
		Vector3(0.20, 0.0, 1.06),
	])
	var indices: PackedInt32Array = PackedInt32Array([0, 2, 1])
	return _commit_tri_mesh(verts, indices)


func _build_crescent_slash_mesh(arc_deg: float, r_inner_mid: float, r_outer_mid: float, r_tip: float, y_bevel: float, segs: int = 24) -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var indices: PackedInt32Array = PackedInt32Array()
	var half_rad: float = deg_to_rad(arc_deg * 0.5)
	for i: int in range(segs + 1):
		var t: float = float(i) / float(segs)
		var a: float = lerpf(-half_rad, half_rad, t)
		var sa: float = sin(a)
		var ca: float = cos(a)
		var profile: float = sin(PI * t)
		var r_out: float = lerpf(r_tip, r_outer_mid, pow(profile, 0.42))
		var r_in: float = lerpf(r_tip, r_inner_mid, pow(profile, 0.72))
		var y_off: float = y_bevel * profile
		verts.append(Vector3(sa * r_in, -y_off, ca * r_in))
		verts.append(Vector3(sa * r_out, y_off, ca * r_out))
		if i < segs:
			var b: int = i * 2
			indices.append(b)
			indices.append(b + 1)
			indices.append(b + 2)
			indices.append(b + 1)
			indices.append(b + 3)
			indices.append(b + 2)
	return _commit_tri_mesh(verts, indices)


func _build_pierce_lance_mesh(shaft_r: float, head_r: float, head_z: float, segs: int = 8) -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var indices: PackedInt32Array = PackedInt32Array()
	var rings: Array[Array] = [
		[0.0, shaft_r * 0.42],
		[0.16, shaft_r],
		[head_z - 0.04, shaft_r * 0.88],
		[head_z, head_r],
		[1.0, 0.008],
	]
	for r_idx: int in range(rings.size()):
		var z_val: float = float(rings[r_idx][0])
		var rad: float = float(rings[r_idx][1])
		for i: int in range(segs + 1):
			var a: float = TAU * float(i) / float(segs)
			verts.append(Vector3(cos(a) * rad, sin(a) * rad, z_val))
	var stride: int = segs + 1
	for r_idx: int in range(rings.size() - 1):
		var r0: int = r_idx * stride
		var r1: int = (r_idx + 1) * stride
		for i: int in range(segs):
			indices.append(r0 + i)
			indices.append(r1 + i)
			indices.append(r0 + i + 1)
			indices.append(r0 + i + 1)
			indices.append(r1 + i)
			indices.append(r1 + i + 1)
	return _commit_tri_mesh(verts, indices)


func _build_xy_ring_mesh(r_inner: float, r_outer: float, depth_z: float, segs: int = 18) -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var indices: PackedInt32Array = PackedInt32Array()
	var hz: float = depth_z * 0.5
	for i: int in range(segs + 1):
		var a: float = TAU * float(i) / float(segs)
		var ca: float = cos(a)
		var sa: float = sin(a)
		# Front & back inner/outer vertices per slice
		verts.append(Vector3(ca * r_inner, sa * r_inner, -hz))
		verts.append(Vector3(ca * r_outer, sa * r_outer, -hz))
		verts.append(Vector3(ca * r_outer, sa * r_outer, hz))
		verts.append(Vector3(ca * r_inner, sa * r_inner, hz))
		if i < segs:
			var b: int = i * 4
			var n: int = (i + 1) * 4
			for k: int in range(4):
				var k_next: int = (k + 1) % 4
				indices.append(b + k)
				indices.append(b + k_next)
				indices.append(n + k)
				indices.append(b + k_next)
				indices.append(n + k_next)
				indices.append(n + k)
	return _commit_tri_mesh(verts, indices)


func _build_xz_poly_ring_mesh(r_inner: float, r_outer: float, height_y: float, segs: int = 8) -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var indices: PackedInt32Array = PackedInt32Array()
	var hy: float = height_y * 0.5
	for i: int in range(segs + 1):
		var a: float = TAU * float(i) / float(segs)
		var sa: float = sin(a)
		var ca: float = cos(a)
		verts.append(Vector3(sa * r_inner, -hy, ca * r_inner))
		verts.append(Vector3(sa * r_outer, -hy, ca * r_outer))
		verts.append(Vector3(sa * r_outer, hy, ca * r_outer))
		verts.append(Vector3(sa * r_inner, hy, ca * r_inner))
		if i < segs:
			var b: int = i * 4
			var n: int = (i + 1) * 4
			for k: int in range(4):
				var k_next: int = (k + 1) % 4
				indices.append(b + k)
				indices.append(b + k_next)
				indices.append(n + k)
				indices.append(b + k_next)
				indices.append(n + k_next)
				indices.append(n + k)
	return _commit_tri_mesh(verts, indices)


func _build_star_sigil_mesh(points: int, r_outer: float, r_inner: float, ring_in: float, ring_out: float) -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var indices: PackedInt32Array = PackedInt32Array()
	# Outer rune ring
	var segs: int = maxi(16, points * 4)
	for i: int in range(segs + 1):
		var a: float = TAU * float(i) / float(segs)
		verts.append(Vector3(sin(a) * ring_in, 0.0, cos(a) * ring_in))
		verts.append(Vector3(sin(a) * ring_out, 0.0, cos(a) * ring_out))
		if i < segs:
			var b: int = i * 2
			indices.append(b)
			indices.append(b + 1)
			indices.append(b + 2)
			indices.append(b + 1)
			indices.append(b + 3)
			indices.append(b + 2)
	# Starburst spokes
	var half_w: float = r_outer * 0.12
	for p: int in range(points):
		var a: float = TAU * float(p) / float(points)
		var fwd: Vector3 = Vector3(sin(a), 0.0, cos(a))
		var right: Vector3 = Vector3(cos(a), 0.0, -sin(a))
		var base: int = verts.size()
		verts.append(fwd * r_inner - right * half_w)
		verts.append(fwd * r_inner + right * half_w)
		verts.append(fwd * r_outer)
		indices.append(base)
		indices.append(base + 1)
		indices.append(base + 2)
	return _commit_tri_mesh(verts, indices)


func _build_open_cylinder_mesh(r_bot: float, r_top: float, height: float, segs: int = 18) -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var indices: PackedInt32Array = PackedInt32Array()
	for i: int in range(segs + 1):
		var a: float = TAU * float(i) / float(segs)
		var sa: float = sin(a)
		var ca: float = cos(a)
		verts.append(Vector3(sa * r_bot, 0.0, ca * r_bot))
		verts.append(Vector3(sa * r_top, height, ca * r_top))
		if i < segs:
			var b: int = i * 2
			indices.append(b)
			indices.append(b + 1)
			indices.append(b + 2)
			indices.append(b + 1)
			indices.append(b + 3)
			indices.append(b + 2)
	return _commit_tri_mesh(verts, indices)


func _build_nova_pillar_mesh(style: String) -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var indices: PackedInt32Array = PackedInt32Array()
	if style == "wind":
		# Curved tangential wind-scythe blade rising from y=0 to y=1
		var segs: int = 10
		for i: int in range(segs + 1):
			var t: float = float(i) / float(segs)
			var twist: float = lerpf(-0.38, 0.78, t)
			var w: float = sin(PI * t) * 0.17 + 0.022
			var rad_off: float = lerpf(0.0, 0.18, t)
			var c: Vector3 = Vector3(sin(twist) * rad_off, t, cos(twist) * rad_off)
			var perp: Vector3 = Vector3(cos(twist), 0.0, -sin(twist)) * w
			verts.append(c - perp)
			verts.append(c + perp)
			if i < segs:
				var b: int = i * 2
				indices.append(b)
				indices.append(b + 1)
				indices.append(b + 2)
				indices.append(b + 1)
				indices.append(b + 3)
				indices.append(b + 2)
		return _commit_tri_mesh(verts, indices)

	if style == "spark":
		# Elongated shard pointing along +Z for radial hit-burst sparks
		var base: Vector3 = Vector3.ZERO
		var tip: Vector3 = Vector3(0.0, 0.0, 1.0)
		var r_mid: float = 0.14
		var z_mid: float = 0.28
		var ring_pts: Array[Vector3] = [
			Vector3(0.0, r_mid, z_mid),
			Vector3(r_mid, 0.0, z_mid),
			Vector3(0.0, -r_mid, z_mid),
			Vector3(-r_mid, 0.0, z_mid),
		]
		verts.append(base)
		for pt: Vector3 in ring_pts:
			verts.append(pt)
		verts.append(tip)
		for k: int in range(4):
			var kn: int = (k + 1) % 4
			indices.append(0)
			indices.append(1 + k)
			indices.append(1 + kn)
			indices.append(5)
			indices.append(1 + kn)
			indices.append(1 + k)
		return _commit_tri_mesh(verts, indices)

	if style == "prism":
		# Sleek vertical 4-sided diamond crystal centered at y=0
		var r_p: float = 0.13
		var h_p: float = 0.28
		verts.append(Vector3(0.0, -h_p, 0.0))
		verts.append(Vector3(0.0, 0.0, r_p))
		verts.append(Vector3(r_p, 0.0, 0.0))
		verts.append(Vector3(0.0, 0.0, -r_p))
		verts.append(Vector3(-r_p, 0.0, 0.0))
		verts.append(Vector3(0.0, h_p, 0.0))
		for k: int in range(4):
			var kn: int = (k + 1) % 4
			indices.append(0)
			indices.append(1 + kn)
			indices.append(1 + k)
			indices.append(5)
			indices.append(1 + k)
			indices.append(1 + kn)
		return _commit_tri_mesh(verts, indices)

	# Sleek vertical tapered spires for "flame", "earth", "holy" (y=0..1)
	var segs_p: int = 5 if style == "earth" else (4 if style == "holy" else 6)
	var levels: Array[Array] = []
	if style == "flame":
		levels = [
			[0.0, 0.14, 0.0],
			[0.24, 0.21, 0.05],
			[0.62, 0.12, -0.04],
			[1.0, 0.012, 0.04],
		]
	elif style == "earth":
		levels = [
			[0.0, 0.24, 0.0],
			[0.36, 0.18, 0.03],
			[0.74, 0.09, 0.06],
			[1.0, 0.008, 0.09],
		]
	else: # "holy"
		levels = [
			[0.0, 0.11, 0.0],
			[0.50, 0.09, 0.0],
			[0.88, 0.05, 0.0],
			[1.0, 0.010, 0.0],
		]
	for lv: Array in levels:
		var yv: float = float(lv[0])
		var rv: float = float(lv[1])
		var x_off: float = float(lv[2])
		for i: int in range(segs_p + 1):
			var a: float = TAU * float(i) / float(segs_p)
			verts.append(Vector3(cos(a) * rv + x_off, yv, sin(a) * rv))
	var stride: int = segs_p + 1
	for li: int in range(levels.size() - 1):
		var r0: int = li * stride
		var r1: int = (li + 1) * stride
		for i: int in range(segs_p):
			indices.append(r0 + i)
			indices.append(r1 + i)
			indices.append(r0 + i + 1)
			indices.append(r0 + i + 1)
			indices.append(r1 + i)
			indices.append(r1 + i + 1)
	return _commit_tri_mesh(verts, indices)


func _build_cross_star_mesh(arm_len: float, arm_width: float, add_vertical_plane: bool) -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var indices: PackedInt32Array = PackedInt32Array()
	# Horizontal / tilted 4-point star in XZ plane + optional vertical XY & ZY planes
	var dirs_xz: Array[Array] = [
		[Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, 1.0)],
		[Vector3(0.0, 0.0, 1.0), Vector3(1.0, 0.0, 0.0)],
	]
	for pair: Array in dirs_xz:
		var ax: Vector3 = (pair[0] as Vector3) * arm_len
		var px: Vector3 = (pair[1] as Vector3) * arm_width
		var b: int = verts.size()
		verts.append(ax)
		verts.append(px)
		verts.append(-ax)
		verts.append(-px)
		indices.append(b)
		indices.append(b + 1)
		indices.append(b + 2)
		indices.append(b)
		indices.append(b + 2)
		indices.append(b + 3)
	if add_vertical_plane:
		var planes: Array[Array] = [
			[Vector3(0.0, 1.0, 0.0), Vector3(1.0, 0.0, 0.0)],
			[Vector3(1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0)],
			[Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0)],
			[Vector3(0.0, 0.0, 1.0), Vector3(0.0, 1.0, 0.0)],
		]
		for pair_v: Array in planes:
			var av: Vector3 = (pair_v[0] as Vector3) * arm_len
			var pv: Vector3 = (pair_v[1] as Vector3) * arm_width
			var bv: int = verts.size()
			verts.append(av)
			verts.append(pv)
			verts.append(-av)
			verts.append(-pv)
			indices.append(bv)
			indices.append(bv + 1)
			indices.append(bv + 2)
			indices.append(bv)
			indices.append(bv + 2)
			indices.append(bv + 3)
	return _commit_tri_mesh(verts, indices)


func _build_curved_shield_mesh(arc_deg: float, radius: float, half_h: float, is_rim_frame: bool, segs: int = 12) -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var indices: PackedInt32Array = PackedInt32Array()
	var half_rad: float = deg_to_rad(arc_deg * 0.5)
	if not is_rim_frame:
		for i: int in range(segs + 1):
			var t: float = float(i) / float(segs)
			var a: float = lerpf(-half_rad, half_rad, t)
			var taper: float = 0.78 + 0.22 * sin(PI * t)
			var sa: float = sin(a) * radius
			var ca: float = cos(a) * radius
			verts.append(Vector3(sa, -half_h * taper, ca))
			verts.append(Vector3(sa, half_h * taper, ca))
			if i < segs:
				var b: int = i * 2
				indices.append(b)
				indices.append(b + 1)
				indices.append(b + 2)
				indices.append(b + 1)
				indices.append(b + 3)
				indices.append(b + 2)
		return _commit_tri_mesh(verts, indices)

	# Perimeter golden frame (top rail, bottom rail, left edge, right edge)
	var rim_w: float = 0.085
	for i: int in range(segs):
		var t0: float = float(i) / float(segs)
		var t1: float = float(i + 1) / float(segs)
		var a0: float = lerpf(-half_rad, half_rad, t0)
		var a1: float = lerpf(-half_rad, half_rad, t1)
		var tap0: float = 0.78 + 0.22 * sin(PI * t0)
		var tap1: float = 0.78 + 0.22 * sin(PI * t1)
		var p0_top: Vector3 = Vector3(sin(a0) * radius, half_h * tap0, cos(a0) * radius)
		var p1_top: Vector3 = Vector3(sin(a1) * radius, half_h * tap1, cos(a1) * radius)
		var p0_bot: Vector3 = Vector3(sin(a0) * radius, -half_h * tap0, cos(a0) * radius)
		var p1_bot: Vector3 = Vector3(sin(a1) * radius, -half_h * tap1, cos(a1) * radius)
		_append_quad(verts, indices, p0_top - Vector3(0, rim_w, 0), p0_top + Vector3(0, rim_w * 0.4, 0), p1_top + Vector3(0, rim_w * 0.4, 0), p1_top - Vector3(0, rim_w, 0))
		_append_quad(verts, indices, p0_bot - Vector3(0, rim_w * 0.4, 0), p0_bot + Vector3(0, rim_w, 0), p1_bot + Vector3(0, rim_w, 0), p1_bot - Vector3(0, rim_w * 0.4, 0))
	for edge_a: float in [-half_rad, half_rad]:
		var dir_x: float = cos(edge_a) * (-1.0 if edge_a < 0.0 else 1.0)
		var dir_z: float = -sin(edge_a) * (-1.0 if edge_a < 0.0 else 1.0)
		var edge_tan: Vector3 = Vector3(dir_x, 0.0, dir_z).normalized() * rim_w
		var pt_c: Vector3 = Vector3(sin(edge_a) * radius, 0.0, cos(edge_a) * radius)
		var eh: float = half_h * 0.80
		_append_quad(verts, indices, pt_c - edge_tan + Vector3(0, -eh, 0), pt_c + edge_tan + Vector3(0, -eh, 0), pt_c + edge_tan + Vector3(0, eh, 0), pt_c - edge_tan + Vector3(0, eh, 0))
	return _commit_tri_mesh(verts, indices)


func _build_hex_guard_wall_mesh(r: float, y_bot: float, y_top: float, segs: int, frames_only: bool) -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var indices: PackedInt32Array = PackedInt32Array()
	var bar_w: float = 0.065
	for i: int in range(segs):
		var a_center: float = TAU * float(i) / float(segs)
		var half_span: float = (TAU / float(segs)) * 0.40
		var a0: float = a_center - half_span
		var a1: float = a_center + half_span
		var p0_b: Vector3 = Vector3(sin(a0) * r, y_bot, cos(a0) * r)
		var p1_b: Vector3 = Vector3(sin(a1) * r, y_bot, cos(a1) * r)
		var p0_t: Vector3 = Vector3(sin(a0) * r, y_top, cos(a0) * r)
		var p1_t: Vector3 = Vector3(sin(a1) * r, y_top, cos(a1) * r)
		if not frames_only:
			_append_quad(verts, indices, p0_b, p1_b, p1_t, p0_t)
		else:
			var side_dir: Vector3 = (p1_b - p0_b).normalized() * bar_w
			_append_quad(verts, indices, p0_b, p1_b, p1_b + Vector3(0, bar_w, 0), p0_b + Vector3(0, bar_w, 0))
			_append_quad(verts, indices, p0_t - Vector3(0, bar_w, 0), p1_t - Vector3(0, bar_w, 0), p1_t, p0_t)
			_append_quad(verts, indices, p0_b, p0_b + side_dir, p0_t + side_dir, p0_t)
			_append_quad(verts, indices, p1_b - side_dir, p1_b, p1_t, p1_t - side_dir)
	if frames_only:
		# Continuous upper & lower golden hex rings
		for y_ring: float in [y_bot, y_top]:
			for i: int in range(segs):
				var a0: float = TAU * float(i) / float(segs)
				var a1: float = TAU * float(i + 1) / float(segs)
				var ri: float = r - 0.055
				var ro: float = r + 0.055
				_append_quad(
					verts,
					indices,
					Vector3(sin(a0) * ri, y_ring, cos(a0) * ri),
					Vector3(sin(a0) * ro, y_ring, cos(a0) * ro),
					Vector3(sin(a1) * ro, y_ring, cos(a1) * ro),
					Vector3(sin(a1) * ri, y_ring, cos(a1) * ri)
				)
	return _commit_tri_mesh(verts, indices)


func _build_octa_bastion_mesh(r_inner: float, r_outer: float, height: float, segs: int = 8) -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var indices: PackedInt32Array = PackedInt32Array()
	for i: int in range(segs):
		var a0: float = TAU * float(i) / float(segs)
		var a1: float = TAU * float(i + 1) / float(segs)
		var a_mid: float = (a0 + a1) * 0.5
		var p0: Vector3 = Vector3(sin(a0) * r_outer, 0.0, cos(a0) * r_outer)
		var p1: Vector3 = Vector3(sin(a1) * r_outer, 0.0, cos(a1) * r_outer)
		var t0: Vector3 = Vector3(sin(a0) * r_inner, height * 0.86, cos(a0) * r_inner)
		var t1: Vector3 = Vector3(sin(a1) * r_inner, height * 0.86, cos(a1) * r_inner)
		var crest: Vector3 = Vector3(sin(a_mid) * r_inner, height * 1.12, cos(a_mid) * r_inner)
		_append_quad(verts, indices, p0, p1, t1, t0)
		var b: int = verts.size()
		verts.append(t0)
		verts.append(t1)
		verts.append(crest)
		indices.append(b)
		indices.append(b + 1)
		indices.append(b + 2)
	return _commit_tri_mesh(verts, indices)


func _build_all_pools() -> void:
	_total_pooled_nodes = 0
	_total_mesh_instances = 0
	_total_materials = 0

	# Prebuild shared geometry assets
	_slash_outer_narrow = _build_crescent_slash_mesh(98.0, 0.78, 1.02, 0.89, 0.06, 18)
	_slash_core_narrow = _build_crescent_slash_mesh(92.0, 0.86, 0.99, 0.91, 0.04, 18)
	_slash_outer_med = _build_crescent_slash_mesh(142.0, 0.78, 1.02, 0.89, 0.07, 24)
	_slash_core_med = _build_crescent_slash_mesh(134.0, 0.86, 0.99, 0.91, 0.04, 24)
	_slash_outer_wide = _build_crescent_slash_mesh(210.0, 0.78, 1.02, 0.89, 0.08, 28)
	_slash_core_wide = _build_crescent_slash_mesh(200.0, 0.86, 0.99, 0.91, 0.04, 28)

	_nova_flame_mesh = _build_nova_pillar_mesh("flame")
	_nova_earth_mesh = _build_nova_pillar_mesh("earth")
	_nova_wind_mesh = _build_nova_pillar_mesh("wind")
	_nova_holy_mesh = _build_nova_pillar_mesh("holy")
	_nova_halo_ring_mesh = _build_xz_poly_ring_mesh(0.88, 1.00, 0.08, 24)

	var lance_outer_mesh: ArrayMesh = _build_pierce_lance_mesh(0.22, 0.42, 0.74, 8)
	var lance_core_mesh: ArrayMesh = _build_pierce_lance_mesh(0.12, 0.24, 0.76, 8)
	var xy_ring_outer_mesh: ArrayMesh = _build_xy_ring_mesh(0.70, 0.96, 0.12, 16)
	var xy_ring_inner_mesh: ArrayMesh = _build_xy_ring_mesh(0.76, 0.90, 0.08, 16)
	var parry_hex_outer_mesh: ArrayMesh = _build_xy_ring_mesh(0.76, 1.02, 0.14, 6)
	var parry_hex_inner_mesh: ArrayMesh = _build_xy_ring_mesh(0.82, 0.95, 0.09, 6)
	var hex_xz_ring_mesh: ArrayMesh = _build_xz_poly_ring_mesh(0.84, 1.00, 0.08, 6)
	var cancel_outer_mesh: ArrayMesh = _build_xz_poly_ring_mesh(0.84, 1.00, 0.08, 24)
	var cancel_inner_mesh: ArrayMesh = _build_xz_poly_ring_mesh(0.88, 0.97, 0.06, 24)
	var nova_ground_outer_mesh: ArrayMesh = _build_arc_annulus_mesh(0.0, 360.0, 0.88, 1.00, 32)
	var nova_ground_inner_mesh: ArrayMesh = _build_arc_annulus_mesh(0.0, 360.0, 0.78, 0.88, 32)
	var nova_sigil_mesh: ArrayMesh = _build_star_sigil_mesh(8, 0.94, 0.82, 0.76, 0.84)
	var cross_3d_outer_mesh: ArrayMesh = _build_cross_star_mesh(1.00, 0.24, true)
	var cross_3d_inner_mesh: ArrayMesh = _build_cross_star_mesh(0.92, 0.13, true)
	var spark_mesh: ArrayMesh = _build_nova_pillar_mesh("spark")
	var prism_mesh: ArrayMesh = _build_nova_pillar_mesh("prism")
	var shield_body_mesh: ArrayMesh = _build_curved_shield_mesh(104.0, 0.78, 0.56, false, 12)
	var shield_rim_mesh: ArrayMesh = _build_curved_shield_mesh(108.0, 0.79, 0.57, true, 12)
	var shield_sheen_mesh: ArrayMesh = _build_curved_shield_mesh(96.0, 0.80, 0.48, false, 12)
	var guard_plates_mesh: ArrayMesh = _build_hex_guard_wall_mesh(1.0, 0.20, 1.48, 6, false)
	var guard_frames_mesh: ArrayMesh = _build_hex_guard_wall_mesh(1.01, 0.20, 1.48, 6, true)
	var bastion_wall_mesh: ArrayMesh = _build_octa_bastion_mesh(0.92, 1.04, 0.78, 8)
	var heal_col_mesh: ArrayMesh = _build_open_cylinder_mesh(0.76, 0.90, 1.75, 18)
	var heal_core_col_mesh: ArrayMesh = _build_open_cylinder_mesh(0.68, 0.82, 1.85, 16)

	# 1. Target Lock-On Ring (Front -56..+56, Flanks +63..+117 / -117..-63, Rear 124..236)
	_target_ring_root = _make_pool_root("TargetLockRing")
	_front_arc_mat = _make_unshaded_mat(Color(0.95, 0.42, 0.36, 0.58), false, 3)
	_flank_left_mat = _make_unshaded_mat(Color(1.0, 0.80, 0.24, 0.68), false, 3)
	_flank_right_mat = _make_unshaded_mat(Color(1.0, 0.80, 0.24, 0.68), false, 3)
	_rear_arc_mat = _make_unshaded_mat(Color(0.18, 0.96, 0.78, 0.74), false, 3)
	_front_arrow_mat = _make_unshaded_mat(Color(1.0, 0.48, 0.40, 0.85), false, 4)

	_target_ring_root.add_child(_make_mesh_inst(_build_arc_annulus_mesh(-56.0, 56.0, 0.86, 1.02), _front_arc_mat, "FrontArc"))
	_target_ring_root.add_child(_make_mesh_inst(_build_arc_annulus_mesh(63.0, 117.0, 0.85, 1.04), _flank_left_mat, "FlankLeftArc"))
	_target_ring_root.add_child(_make_mesh_inst(_build_arc_annulus_mesh(-117.0, -63.0, 0.85, 1.04), _flank_right_mat, "FlankRightArc"))
	_target_ring_root.add_child(_make_mesh_inst(_build_arc_annulus_mesh(124.0, 236.0, 0.84, 1.06), _rear_arc_mat, "RearArc"))
	_target_ring_root.add_child(_make_mesh_inst(_build_chevron_mesh(), _front_arrow_mat, "FrontArrow"))
	_target_ring_root.visible = false

	# 2. Aggro Holder Ground Ring + Tether
	_aggro_ring_root = _make_pool_root("AggroHolderRing")
	_aggro_ring_mat = _make_unshaded_mat(Color(0.84, 0.16, 0.12, 0.88), false, 3)
	_aggro_ring_core_mat = _make_unshaded_mat(Color(1.0, 0.42, 0.26, 0.92), true, 4)
	_aggro_ring_inner = _make_mesh_inst(_build_arc_annulus_mesh(0.0, 360.0, 0.56, 0.76, 28), _aggro_ring_mat, "AggroRingOuter")
	var aggro_core: MeshInstance3D = _make_mesh_inst(_build_arc_annulus_mesh(0.0, 360.0, 0.61, 0.71, 28), _aggro_ring_core_mat, "AggroRingCore")
	_aggro_ring_root.add_child(_aggro_ring_inner)
	_aggro_ring_root.add_child(aggro_core)
	_aggro_ring_root.visible = false

	var tether_box: ArrayMesh = _build_box_mesh(0.075, 0.075, 1.0)
	_aggro_tether_mat = _make_unshaded_mat(Color(1.0, 0.36, 0.24, 0.72), true, 4)
	_aggro_tether_mesh = _make_mesh_inst(tether_box, _aggro_tether_mat, "AggroTether")
	add_child(_aggro_tether_mesh)
	_aggro_tether_mesh.visible = false

	# 3. Enemy Telegraph Danger Circle (Thick High-Contrast Scarlet Border + Expanding Fill + Wave Rim)
	_telegraph_root = _make_pool_root("EnemyTelegraphRing")
	_telegraph_border_mat = _make_unshaded_mat(Color(0.82, 0.08, 0.06, 0.94), false, 3)
	_telegraph_border_rim_mat = _make_unshaded_mat(Color(1.0, 0.52, 0.18, 0.92), true, 4)
	_telegraph_fill_mat = _make_unshaded_mat(Color(0.92, 0.24, 0.10, 0.44), false, 2)
	_telegraph_wave_edge_mat = _make_unshaded_mat(Color(1.0, 0.76, 0.26, 0.90), true, 4)
	_telegraph_border_mesh = _make_mesh_inst(_build_arc_annulus_mesh(0.0, 360.0, 0.85, 1.00, 36), _telegraph_border_mat, "TelegraphBorder")
	_telegraph_border_rim_mesh = _make_mesh_inst(_build_arc_annulus_mesh(0.0, 360.0, 0.82, 0.91, 36), _telegraph_border_rim_mat, "TelegraphBorderRim")
	_telegraph_fill_mesh = _make_mesh_inst(_build_disc_mesh(1.0, 32), _telegraph_fill_mat, "TelegraphFill")
	_telegraph_wave_edge_mesh = _make_mesh_inst(_build_arc_annulus_mesh(0.0, 360.0, 0.86, 1.00, 32), _telegraph_wave_edge_mat, "TelegraphWaveEdge")
	_telegraph_root.add_child(_telegraph_border_mesh)
	_telegraph_root.add_child(_telegraph_border_rim_mesh)
	_telegraph_root.add_child(_telegraph_fill_mesh)
	_telegraph_root.add_child(_telegraph_wave_edge_mesh)
	_telegraph_root.visible = false

	# 4. Persistent Enemy Guard Stance (Hexagonal Amber-Gold Shield Grating + Upper/Lower Rings)
	_enemy_guard_root = _make_pool_root("EnemyGuardStance")
	_enemy_guard_plate_mat = _make_unshaded_mat(Color(0.86, 0.54, 0.12, 0.44), false, 4)
	_enemy_guard_frame_mat = _make_unshaded_mat(Color(0.82, 0.52, 0.08, 0.94), false, 5)
	_enemy_guard_glow_mat = _make_unshaded_mat(Color(1.0, 0.88, 0.36, 0.90), true, 6)
	_enemy_guard_root.add_child(_make_mesh_inst(guard_plates_mesh, _enemy_guard_plate_mat, "GuardPlates"))
	_enemy_guard_root.add_child(_make_mesh_inst(guard_frames_mesh, _enemy_guard_frame_mat, "GuardFrames"))
	var guard_glow_mi: MeshInstance3D = _make_mesh_inst(guard_frames_mesh, _enemy_guard_glow_mat, "GuardGlowRim")
	guard_glow_mi.scale = Vector3(1.01, 1.0, 1.01)
	_enemy_guard_root.add_child(guard_glow_mi)
	_enemy_guard_root.visible = false

	# 5. Persistent Enemy Normal Windup Warning (Overhead Shrinking Red-Gold Star + Shrinking Ground Ring)
	_enemy_windup_root = _make_pool_root("EnemyNormalWindup")
	_windup_star_pivot = _make_pool_root("WindupStarPivot", _enemy_windup_root)
	_windup_star_pivot.position = Vector3(0.0, 1.68, 0.0)
	_windup_star_mix_mat = _make_unshaded_mat(Color(0.86, 0.08, 0.08, 0.95), false, 6)
	_windup_star_add_mat = _make_unshaded_mat(Color(1.0, 0.84, 0.24, 0.98), true, 7)
	_windup_star_pivot.add_child(_make_mesh_inst(cross_3d_outer_mesh, _windup_star_mix_mat, "StarMix"))
	_windup_star_pivot.add_child(_make_mesh_inst(cross_3d_inner_mesh, _windup_star_add_mat, "StarAdd"))

	_windup_shrink_pivot = _make_pool_root("WindupShrinkGround", _enemy_windup_root)
	_windup_shrink_pivot.position = Vector3(0.0, 0.07, 0.0)
	_windup_shrink_mix_mat = _make_unshaded_mat(Color(0.84, 0.10, 0.08, 0.92), false, 4)
	_windup_shrink_add_mat = _make_unshaded_mat(Color(1.0, 0.56, 0.18, 0.95), true, 5)
	_windup_shrink_pivot.add_child(_make_mesh_inst(_build_arc_annulus_mesh(0.0, 360.0, 0.82, 1.00, 28), _windup_shrink_mix_mat, "ShrinkRingMix"))
	_windup_shrink_pivot.add_child(_make_mesh_inst(_build_arc_annulus_mesh(0.0, 360.0, 0.78, 0.90, 28), _windup_shrink_add_mat, "ShrinkRingAdd"))

	_windup_target_mix_mat = _make_unshaded_mat(Color(1.0, 0.74, 0.20, 0.78), false, 3)
	var target_conv_mi: MeshInstance3D = _make_mesh_inst(_build_arc_annulus_mesh(0.0, 360.0, 0.68, 0.82, 28), _windup_target_mix_mat, "TargetConvergeRing")
	target_conv_mi.position = Vector3(0.0, 0.065, 0.0)
	_enemy_windup_root.add_child(target_conv_mi)
	_enemy_windup_root.visible = false

	# 6. Pooled Hit Bursts (High-Contrast Cross Star + Outlined Shock Ring + 3 Flying Spark Prisms)
	for i: int in range(BURST_POOL_SIZE):
		var root_b: Node3D = _make_pool_root("HitBurst_%d" % i)
		root_b.visible = false
		var mat_cross_mix: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, false, 5)
		var mat_cross_add: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, true, 6)
		var mat_ring_mix: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, false, 4)
		var mat_ring_add: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, true, 5)
		var mat_spark_mix: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, false, 5)
		var mat_spark_add: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, true, 6)

		var cross_pivot: Node3D = _make_pool_root("CrossPivot", root_b)
		var cross_mix_mi: MeshInstance3D = _make_mesh_inst(cross_3d_outer_mesh, mat_cross_mix, "CrossMix")
		var cross_add_mi: MeshInstance3D = _make_mesh_inst(cross_3d_inner_mesh, mat_cross_add, "CrossAdd")
		cross_pivot.add_child(cross_mix_mi)
		cross_pivot.add_child(cross_add_mi)

		var ring_pivot: Node3D = _make_pool_root("RingPivot", root_b)
		ring_pivot.rotation_degrees = Vector3(36.0, float(i * 47), 18.0)
		ring_pivot.add_child(_make_mesh_inst(cancel_outer_mesh, mat_ring_mix, "RingMix"))
		ring_pivot.add_child(_make_mesh_inst(cancel_inner_mesh, mat_ring_add, "RingAdd"))

		var sparks: Array[Node3D] = []
		for s_idx: int in range(SPARK_COUNT):
			var sp: Node3D = _make_pool_root("Spark_%d" % s_idx, root_b)
			sp.add_child(_make_mesh_inst(spark_mesh, mat_spark_mix, "SparkMix"))
			var sp_core: MeshInstance3D = _make_mesh_inst(spark_mesh, mat_spark_add, "SparkAdd")
			sp_core.scale = Vector3(0.60, 0.60, 0.92)
			sp.add_child(sp_core)
			sparks.append(sp)

		_burst_pool.append({
			"node": root_b,
			"cross_pivot": cross_pivot,
			"ring_pivot": ring_pivot,
			"sparks": sparks,
			"mat_cross_mix": mat_cross_mix,
			"mat_cross_add": mat_cross_add,
			"mat_ring_mix": mat_ring_mix,
			"mat_ring_add": mat_ring_add,
			"mat_spark_mix": mat_spark_mix,
			"mat_spark_add": mat_spark_add,
			"color": Color.WHITE,
			"scale": 1.0,
			"spin_sign": 1.0 if (i % 2 == 0) else -1.0,
			"age": 0.0,
			"duration": 0.36,
			"active": false,
		})

	# 7. Pooled Wind-Cancel Rings (Dual-Layer High-Contrast Gold-Teal Ripples up to 2.85m)
	for i: int in range(CANCEL_RING_POOL_SIZE):
		var root_c: Node3D = _make_pool_root("WindCancel_%d" % i)
		root_c.visible = false
		var mat_teal_mix: StandardMaterial3D = _make_unshaded_mat(Color(0.06, 0.64, 0.56, 0.92), false, 4)
		var mat_gold_add: StandardMaterial3D = _make_unshaded_mat(Color(1.0, 0.88, 0.34, 0.96), true, 5)
		var mat_gold_mix: StandardMaterial3D = _make_unshaded_mat(Color(0.76, 0.54, 0.10, 0.90), false, 4)
		var mat_teal_add: StandardMaterial3D = _make_unshaded_mat(Color(0.32, 1.0, 0.88, 0.94), true, 5)
		var mat_flare_add: StandardMaterial3D = _make_unshaded_mat(Color(0.78, 1.0, 0.92, 0.72), true, 5)

		var outer_grp: Node3D = _make_pool_root("OuterRipple", root_c)
		outer_grp.add_child(_make_mesh_inst(cancel_outer_mesh, mat_teal_mix, "OuterTealMix"))
		outer_grp.add_child(_make_mesh_inst(cancel_inner_mesh, mat_gold_add, "OuterGoldAdd"))

		var inner_grp: Node3D = _make_pool_root("InnerRipple", root_c)
		inner_grp.add_child(_make_mesh_inst(cancel_outer_mesh, mat_gold_mix, "InnerGoldMix"))
		inner_grp.add_child(_make_mesh_inst(cancel_inner_mesh, mat_teal_add, "InnerTealAdd"))

		var flare_mi: MeshInstance3D = _make_mesh_inst(heal_core_col_mesh, mat_flare_add, "ChimeFlare")
		flare_mi.visible = false
		flare_mi.scale = Vector3(0.55, 0.85, 0.55)
		root_c.add_child(flare_mi)

		_cancel_pool.append({
			"node": root_c,
			"outer_grp": outer_grp,
			"inner_grp": inner_grp,
			"flare_mi": flare_mi,
			"mat_teal_mix": mat_teal_mix,
			"mat_gold_add": mat_gold_add,
			"mat_gold_mix": mat_gold_mix,
			"mat_teal_add": mat_teal_add,
			"mat_flare_add": mat_flare_add,
			"base_y": 0.0,
			"age": 0.0,
			"duration": 0.45,
			"active": false,
		})

	# 8. Pooled Emerald + Gold-Rim Heal Pulses (Column + Dual Rising Counter-Rotating Rings)
	for i: int in range(HEAL_POOL_SIZE):
		var root_h: Node3D = _make_pool_root("HealPulse_%d" % i)
		root_h.visible = false
		var mat_col_mix: StandardMaterial3D = _make_unshaded_mat(Color(0.08, 0.66, 0.38, 0.08), false, 3)
		var mat_col_add: StandardMaterial3D = _make_unshaded_mat(Color(0.46, 1.0, 0.74, 0.10), true, 4)
		var mat_ground_gold: StandardMaterial3D = _make_unshaded_mat(Color(1.0, 0.88, 0.36, 0.90), false, 4)
		var mat_r1_mix: StandardMaterial3D = _make_unshaded_mat(Color(0.06, 0.62, 0.34, 0.90), false, 4)
		var mat_r1_add: StandardMaterial3D = _make_unshaded_mat(Color(1.0, 0.92, 0.44, 0.96), true, 5)
		var mat_r2_mix: StandardMaterial3D = _make_unshaded_mat(Color(0.76, 0.62, 0.12, 0.88), false, 4)
		var mat_r2_add: StandardMaterial3D = _make_unshaded_mat(Color(0.46, 1.0, 0.78, 0.94), true, 5)

		var col_outer: MeshInstance3D = _make_mesh_inst(heal_col_mesh, mat_col_mix, "HealColOuter")
		var col_inner: MeshInstance3D = _make_mesh_inst(heal_core_col_mesh, mat_col_add, "HealColInner")
		var ground_rim: MeshInstance3D = _make_mesh_inst(nova_ground_outer_mesh, mat_ground_gold, "HealGroundRim")
		ground_rim.position = Vector3(0.0, 0.04, 0.0)
		root_h.add_child(col_outer)
		root_h.add_child(col_inner)
		root_h.add_child(ground_rim)

		var ring1_grp: Node3D = _make_pool_root("HealRing1", root_h)
		ring1_grp.add_child(_make_mesh_inst(cancel_outer_mesh, mat_r1_mix, "R1Mix"))
		ring1_grp.add_child(_make_mesh_inst(cancel_inner_mesh, mat_r1_add, "R1Add"))

		var ring2_grp: Node3D = _make_pool_root("HealRing2", root_h)
		ring2_grp.add_child(_make_mesh_inst(cancel_outer_mesh, mat_r2_mix, "R2Mix"))
		ring2_grp.add_child(_make_mesh_inst(cancel_inner_mesh, mat_r2_add, "R2Add"))

		_heal_pool.append({
			"node": root_h,
			"col_outer": col_outer,
			"col_inner": col_inner,
			"ground_rim": ground_rim,
			"ring1_grp": ring1_grp,
			"ring2_grp": ring2_grp,
			"mat_col_mix": mat_col_mix,
			"mat_col_add": mat_col_add,
			"mat_ground_gold": mat_ground_gold,
			"mat_r1_mix": mat_r1_mix,
			"mat_r1_add": mat_r1_add,
			"mat_r2_mix": mat_r2_mix,
			"mat_r2_add": mat_r2_add,
			"age": 0.0,
			"duration": 0.62,
			"active": false,
		})

	# 9. Pooled Slash Arcs (Size 10: Tapered Crescent Main Blade + Offset Sub-Arc)
	for i: int in range(SLASH_POOL_SIZE):
		var root_s: Node3D = _make_pool_root("SlashArc_%d" % i)
		root_s.visible = false
		var mat_main_mix: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, false, 5)
		var mat_main_add: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, true, 6)
		var mat_sub_mix: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, false, 5)
		var mat_sub_add: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, true, 6)

		var main_pivot: Node3D = _make_pool_root("MainSwing", root_s)
		var main_mix_mi: MeshInstance3D = _make_mesh_inst(_slash_outer_med, mat_main_mix, "MainMix")
		var main_add_mi: MeshInstance3D = _make_mesh_inst(_slash_core_med, mat_main_add, "MainAdd")
		main_pivot.add_child(main_mix_mi)
		main_pivot.add_child(main_add_mi)

		var sub_pivot: Node3D = _make_pool_root("SubSwing", root_s)
		var sub_mix_mi: MeshInstance3D = _make_mesh_inst(_slash_outer_narrow, mat_sub_mix, "SubMix")
		var sub_add_mi: MeshInstance3D = _make_mesh_inst(_slash_core_narrow, mat_sub_add, "SubAdd")
		sub_pivot.add_child(sub_mix_mi)
		sub_pivot.add_child(sub_add_mi)

		_slash_pool.append({
			"node": root_s,
			"main_pivot": main_pivot,
			"main_mix_mi": main_mix_mi,
			"main_add_mi": main_add_mi,
			"sub_pivot": sub_pivot,
			"sub_mix_mi": sub_mix_mi,
			"sub_add_mi": sub_add_mi,
			"mat_main_mix": mat_main_mix,
			"mat_main_add": mat_main_add,
			"mat_sub_mix": mat_sub_mix,
			"mat_sub_add": mat_sub_add,
			"color": Color.WHITE,
			"radius": 2.4,
			"heavy": false,
			"swing_sign": 1.0,
			"base_yaw": 0.0,
			"age": 0.0,
			"duration": 0.42,
			"active": false,
		})

	# 10. Pooled Pierce Lances (Size 8: Dual-Layer Spear Beam + 3 Propulsion Rings)
	for i: int in range(PIERCE_POOL_SIZE):
		var root_p: Node3D = _make_pool_root("PierceLance_%d" % i)
		root_p.visible = false
		var mat_lance_mix: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, false, 5)
		var mat_lance_add: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, true, 6)
		var mat_pring_mix: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, false, 5)
		var mat_pring_add: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, true, 6)

		var beam_mix_mi: MeshInstance3D = _make_mesh_inst(lance_outer_mesh, mat_lance_mix, "LanceMix")
		var beam_add_mi: MeshInstance3D = _make_mesh_inst(lance_core_mesh, mat_lance_add, "LanceAdd")
		root_p.add_child(beam_mix_mi)
		root_p.add_child(beam_add_mi)

		var prings: Array[Node3D] = []
		for r_i: int in range(3):
			var pr: Node3D = _make_pool_root("PropRing_%d" % r_i, root_p)
			pr.add_child(_make_mesh_inst(xy_ring_outer_mesh, mat_pring_mix, "PRingMix"))
			pr.add_child(_make_mesh_inst(xy_ring_inner_mesh, mat_pring_add, "PRingAdd"))
			prings.append(pr)

		_pierce_pool.append({
			"node": root_p,
			"beam_mix_mi": beam_mix_mi,
			"beam_add_mi": beam_add_mi,
			"prings": prings,
			"mat_lance_mix": mat_lance_mix,
			"mat_lance_add": mat_lance_add,
			"mat_pring_mix": mat_pring_mix,
			"mat_pring_add": mat_pring_add,
			"color": Color.WHITE,
			"beam_len": 3.0,
			"width": 1.0,
			"ring_alpha": 0.55,
			"is_auto": false,
			"age": 0.0,
			"duration": 0.46,
			"active": false,
		})

	# 11. Pooled AOE Novas (Size 6: Hollow-Center Ground Ring + Rune Sigil + 8 Perimeter Pillars + Halos)
	for i: int in range(NOVA_POOL_SIZE):
		var root_n: Node3D = _make_pool_root("AoeNova_%d" % i)
		root_n.visible = false
		var mat_g_outer: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, false, 3)
		var mat_g_inner: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, true, 4)
		var mat_sigil: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, true, 4)
		var mat_pillar_mix: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, false, 5)
		var mat_pillar_add: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, true, 6)
		var mat_halo_a: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, true, 5)
		var mat_halo_b: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, false, 4)

		var g_outer_mi: MeshInstance3D = _make_mesh_inst(nova_ground_outer_mesh, mat_g_outer, "GroundOuter")
		var g_inner_mi: MeshInstance3D = _make_mesh_inst(nova_ground_inner_mesh, mat_g_inner, "GroundInner")
		var g_sigil_mi: MeshInstance3D = _make_mesh_inst(nova_sigil_mesh, mat_sigil, "GroundSigil")
		root_n.add_child(g_outer_mi)
		root_n.add_child(g_inner_mi)
		root_n.add_child(g_sigil_mi)

		var halo_a_mi: MeshInstance3D = _make_mesh_inst(_nova_halo_ring_mesh, mat_halo_a, "HaloA")
		var halo_b_mi: MeshInstance3D = _make_mesh_inst(_nova_halo_ring_mesh, mat_halo_b, "HaloB")
		root_n.add_child(halo_a_mi)
		root_n.add_child(halo_b_mi)

		var pillars_ring: Node3D = _make_pool_root("PillarsRing", root_n)
		var p_pivots: Array[Node3D] = []
		var p_mix_meshes: Array[MeshInstance3D] = []
		var p_add_meshes: Array[MeshInstance3D] = []
		for p_idx: int in range(NOVA_PILLAR_COUNT):
			var pp: Node3D = _make_pool_root("Pillar_%d" % p_idx, pillars_ring)
			var pm_mix: MeshInstance3D = _make_mesh_inst(_nova_wind_mesh, mat_pillar_mix, "PMix")
			var pm_add: MeshInstance3D = _make_mesh_inst(_nova_wind_mesh, mat_pillar_add, "PAdd")
			pm_add.scale = Vector3(0.65, 0.96, 0.65)
			pp.add_child(pm_mix)
			pp.add_child(pm_add)
			p_pivots.append(pp)
			p_mix_meshes.append(pm_mix)
			p_add_meshes.append(pm_add)

		_nova_pool.append({
			"node": root_n,
			"g_outer_mi": g_outer_mi,
			"g_inner_mi": g_inner_mi,
			"g_sigil_mi": g_sigil_mi,
			"halo_a_mi": halo_a_mi,
			"halo_b_mi": halo_b_mi,
			"pillars_ring": pillars_ring,
			"p_pivots": p_pivots,
			"p_mix_meshes": p_mix_meshes,
			"p_add_meshes": p_add_meshes,
			"mat_g_outer": mat_g_outer,
			"mat_g_inner": mat_g_inner,
			"mat_sigil": mat_sigil,
			"mat_pillar_mix": mat_pillar_mix,
			"mat_pillar_add": mat_pillar_add,
			"mat_halo_a": mat_halo_a,
			"mat_halo_b": mat_halo_b,
			"style": "wind",
			"color": Color.WHITE,
			"accent": Color.WHITE,
			"radius": 3.0,
			"age": 0.0,
			"duration": 0.60,
			"active": false,
		})

	# 12. Pooled Taunt Bastion (Size 4: Amber-Gold Octagonal Barrier + Crimson-Gold Warcry Waves)
	for i: int in range(TAUNT_POOL_SIZE):
		var root_t: Node3D = _make_pool_root("TauntBastion_%d" % i)
		root_t.visible = false
		var mat_bastion_mix: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, false, 4)
		var mat_bastion_add: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, true, 5)
		var mat_wave_mix: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, false, 3)
		var mat_wave_add: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, true, 4)
		var mat_wave2_mix: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, false, 4)
		var mat_crest_add: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, true, 5)

		var bastion_grp: Node3D = _make_pool_root("BastionWall", root_t)
		bastion_grp.add_child(_make_mesh_inst(bastion_wall_mesh, mat_bastion_mix, "WallMix"))
		var wall_add_mi: MeshInstance3D = _make_mesh_inst(bastion_wall_mesh, mat_bastion_add, "WallAdd")
		wall_add_mi.scale = Vector3(1.03, 1.03, 1.03)
		bastion_grp.add_child(wall_add_mi)

		var wave_grp: Node3D = _make_pool_root("WarcryWave", root_t)
		wave_grp.position = Vector3(0.0, 0.08, 0.0)
		wave_grp.add_child(_make_mesh_inst(nova_ground_outer_mesh, mat_wave_mix, "WaveMix"))
		wave_grp.add_child(_make_mesh_inst(nova_ground_inner_mesh, mat_wave_add, "WaveAdd"))

		var wave2_mi: MeshInstance3D = _make_mesh_inst(_nova_halo_ring_mesh, mat_wave2_mix, "WarcryMidRing")
		wave2_mi.position = Vector3(0.0, 0.58, 0.0)
		root_t.add_child(wave2_mi)

		var crest_mi: MeshInstance3D = _make_mesh_inst(hex_xz_ring_mesh, mat_crest_add, "BastionCrest")
		crest_mi.position = Vector3(0.0, 1.45, 0.0)
		root_t.add_child(crest_mi)

		_taunt_pool.append({
			"node": root_t,
			"bastion_grp": bastion_grp,
			"wave_grp": wave_grp,
			"wave2_mi": wave2_mi,
			"crest_mi": crest_mi,
			"mat_bastion_mix": mat_bastion_mix,
			"mat_bastion_add": mat_bastion_add,
			"mat_wave_mix": mat_wave_mix,
			"mat_wave_add": mat_wave_add,
			"mat_wave2_mix": mat_wave2_mix,
			"mat_crest_add": mat_crest_add,
			"color": Color.WHITE,
			"radius": 4.0,
			"age": 0.0,
			"duration": 0.65,
			"active": false,
		})

	# 13. Pooled Buff Auras (Size 6: Counter-Rotating Rising Rings + 4 Orbiting Prisms)
	for i: int in range(BUFF_POOL_SIZE):
		var root_bf: Node3D = _make_pool_root("BuffAura_%d" % i)
		root_bf.visible = false
		var mat_br1_mix: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, false, 4)
		var mat_br1_add: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, true, 5)
		var mat_br2_mix: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, false, 4)
		var mat_br2_add: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, true, 5)
		var mat_prism_mix: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, false, 5)
		var mat_prism_add: StandardMaterial3D = _make_unshaded_mat(Color.WHITE, true, 6)

		var br1: Node3D = _make_pool_root("BuffRing1", root_bf)
		br1.add_child(_make_mesh_inst(cancel_outer_mesh, mat_br1_mix, "BR1Mix"))
		br1.add_child(_make_mesh_inst(cancel_inner_mesh, mat_br1_add, "BR1Add"))

		var br2: Node3D = _make_pool_root("BuffRing2", root_bf)
		br2.add_child(_make_mesh_inst(cancel_outer_mesh, mat_br2_mix, "BR2Mix"))
		br2.add_child(_make_mesh_inst(cancel_inner_mesh, mat_br2_add, "BR2Add"))

		var orbit_grp: Node3D = _make_pool_root("PrismsOrbit", root_bf)
		var prisms: Array[Node3D] = []
		for k: int in range(BUFF_PRISM_COUNT):
			var pr_n: Node3D = _make_pool_root("Prism_%d" % k, orbit_grp)
			pr_n.add_child(_make_mesh_inst(prism_mesh, mat_prism_mix, "PrismMix"))
			var pr_core: MeshInstance3D = _make_mesh_inst(prism_mesh, mat_prism_add, "PrismAdd")
			pr_core.scale = Vector3(0.65, 0.72, 0.65)
			pr_n.add_child(pr_core)
			prisms.append(pr_n)

		_buff_pool.append({
			"node": root_bf,
			"br1": br1,
			"br2": br2,
			"orbit_grp": orbit_grp,
			"prisms": prisms,
			"mat_br1_mix": mat_br1_mix,
			"mat_br1_add": mat_br1_add,
			"mat_br2_mix": mat_br2_mix,
			"mat_br2_add": mat_br2_add,
			"mat_prism_mix": mat_prism_mix,
			"mat_prism_add": mat_prism_add,
			"color": Color.WHITE,
			"age": 0.0,
			"duration": 0.62,
			"active": false,
		})

	# 14. Pooled Guard Shields & Parry Flashes (Size 6)
	for i: int in range(GUARD_POOL_SIZE):
		var root_g: Node3D = _make_pool_root("GuardShield_%d" % i)
		root_g.visible = false
		var mat_sh_body: StandardMaterial3D = _make_unshaded_mat(Color(0.14, 0.48, 0.92, 0.72), false, 4)
		var mat_sh_rim: StandardMaterial3D = _make_unshaded_mat(Color(0.96, 0.78, 0.22, 0.94), false, 5)
		var mat_sh_sheen: StandardMaterial3D = _make_unshaded_mat(Color(0.58, 0.92, 1.0, 0.76), true, 6)
		var mat_p_hex_mix: StandardMaterial3D = _make_unshaded_mat(Color(0.18, 0.56, 0.96, 0.92), false, 5)
		var mat_p_hex_add: StandardMaterial3D = _make_unshaded_mat(Color(1.0, 0.92, 0.46, 0.98), true, 6)
		var mat_p_cross_mix: StandardMaterial3D = _make_unshaded_mat(Color(0.18, 0.52, 0.92, 0.90), false, 5)
		var mat_p_cross_add: StandardMaterial3D = _make_unshaded_mat(Color(1.0, 0.96, 0.68, 0.98), true, 6)
		var mat_p_ground: StandardMaterial3D = _make_unshaded_mat(Color(0.86, 0.70, 0.16, 0.86), false, 4)

		var shield_grp: Node3D = _make_pool_root("GuardBarrier", root_g)
		shield_grp.position = Vector3(0.0, 0.95, 0.0)
		shield_grp.add_child(_make_mesh_inst(shield_body_mesh, mat_sh_body, "ShieldBody"))
		shield_grp.add_child(_make_mesh_inst(shield_rim_mesh, mat_sh_rim, "ShieldGoldRim"))
		shield_grp.add_child(_make_mesh_inst(shield_sheen_mesh, mat_sh_sheen, "ShieldSheen"))

		var parry_grp: Node3D = _make_pool_root("ParryFlash", root_g)
		var parry_front_hex: Node3D = _make_pool_root("ParryFrontHex", parry_grp)
		parry_front_hex.position = Vector3(0.0, 0.96, 0.68)
		parry_front_hex.rotation_degrees = Vector3(-28.0, 0.0, 0.0)
		parry_front_hex.add_child(_make_mesh_inst(parry_hex_outer_mesh, mat_p_hex_mix, "HexMix"))
		parry_front_hex.add_child(_make_mesh_inst(parry_hex_inner_mesh, mat_p_hex_add, "HexAdd"))

		var parry_cross: Node3D = _make_pool_root("ParryCross", parry_grp)
		parry_cross.position = Vector3(0.0, 0.96, 0.72)
		parry_cross.add_child(_make_mesh_inst(cross_3d_outer_mesh, mat_p_cross_mix, "ParryCrossMix"))
		parry_cross.add_child(_make_mesh_inst(cross_3d_inner_mesh, mat_p_cross_add, "ParryCrossAdd"))

		var parry_ground_hex: MeshInstance3D = _make_mesh_inst(hex_xz_ring_mesh, mat_p_ground, "ParryGroundHex")
		parry_ground_hex.position = Vector3(0.0, 0.07, 0.35)
		parry_grp.add_child(parry_ground_hex)

		_guard_pool.append({
			"node": root_g,
			"shield_grp": shield_grp,
			"parry_grp": parry_grp,
			"parry_front_hex": parry_front_hex,
			"parry_cross": parry_cross,
			"parry_ground_hex": parry_ground_hex,
			"mat_sh_body": mat_sh_body,
			"mat_sh_rim": mat_sh_rim,
			"mat_sh_sheen": mat_sh_sheen,
			"mat_p_hex_mix": mat_p_hex_mix,
			"mat_p_hex_add": mat_p_hex_add,
			"mat_p_cross_mix": mat_p_cross_mix,
			"mat_p_cross_add": mat_p_cross_add,
			"mat_p_ground": mat_p_ground,
			"is_parry": false,
			"age": 0.0,
			"duration": 0.50,
			"active": false,
		})


func _set_vfx_pos(n: Node3D, p: Vector3) -> void:
	if n == null:
		return
	if n.is_inside_tree():
		n.global_position = p
	else:
		n.position = p


func _orient_node_z_to_dir(n: Node3D, dir: Vector3) -> void:
	var fwd: Vector3 = dir
	if fwd.length_squared() < 0.0001:
		fwd = Vector3(0.0, 0.0, 1.0)
	else:
		fwd = fwd.normalized()
	var up_ref: Vector3 = Vector3.UP if absf(fwd.y) < 0.98 else Vector3(0.0, 0.0, -1.0)
	var right: Vector3 = up_ref.cross(fwd).normalized()
	var up_ortho: Vector3 = fwd.cross(right).normalized()
	n.basis = Basis(right, up_ortho, fwd)


func _xz_yaw(dir: Vector3) -> float:
	var dx: float = dir.x
	var dz: float = dir.z
	if dx * dx + dz * dz < 0.0001:
		return 0.0
	return atan2(dx, dz)


func update_target_ring(enemy_pos: Vector3, enemy_forward: Vector3, radius: float, visible_now: bool, player_sector: String) -> void:
	_ensure_init()
	if _target_ring_root == null:
		return
	_target_ring_root.visible = visible_now
	if not visible_now:
		return

	var fwd_xz: Vector3 = Vector3(enemy_forward.x, 0.0, enemy_forward.z)
	if fwd_xz.length_squared() < 0.0001:
		fwd_xz = Vector3(0.0, 0.0, 1.0)
	else:
		fwd_xz = fwd_xz.normalized()

	var r: float = maxf(0.55, radius)
	_set_vfx_pos(_target_ring_root, Vector3(enemy_pos.x, enemy_pos.y + 0.04, enemy_pos.z))
	_target_ring_root.rotation = Vector3(0.0, atan2(fwd_xz.x, fwd_xz.z), 0.0)
	_target_ring_root.scale = Vector3(r, 1.0, r)

	var pulse: float = 0.85 + 0.15 * sin(_clock * 6.5)
	_front_arc_mat.albedo_color = Color(1.0, 0.48, 0.40, 0.92 * pulse) if player_sector == "front" else Color(0.95, 0.42, 0.36, 0.42)
	var flank_col: Color = Color(1.0, 0.86, 0.28, 0.96 * pulse) if player_sector == "flank" else Color(1.0, 0.78, 0.22, 0.48)
	_flank_left_mat.albedo_color = flank_col
	_flank_right_mat.albedo_color = flank_col
	_rear_arc_mat.albedo_color = Color(0.22, 1.0, 0.82, 0.98 * pulse) if player_sector == "rear" else Color(0.18, 0.90, 0.74, 0.52)


func update_aggro_ring(holder_pos: Vector3, visible_now: bool) -> void:
	_ensure_init()
	if _aggro_ring_root == null:
		return
	_aggro_ring_root.visible = visible_now
	if not visible_now:
		if _aggro_tether_mesh != null:
			_aggro_tether_mesh.visible = false
		return
	_set_vfx_pos(_aggro_ring_root, Vector3(holder_pos.x, holder_pos.y + 0.035, holder_pos.z))
	var pulse_s: float = 1.0 + 0.08 * sin(_clock * 5.2)
	_aggro_ring_root.scale = Vector3(pulse_s, 1.0, pulse_s)


func update_aggro_tether(enemy_pos: Vector3, holder_pos: Vector3, visible_now: bool) -> void:
	_ensure_init()
	if _aggro_tether_mesh == null:
		return
	if not visible_now:
		_aggro_tether_mesh.visible = false
		return
	var p_a: Vector3 = enemy_pos + Vector3(0.0, 0.90, 0.0)
	var p_b: Vector3 = holder_pos + Vector3(0.0, 0.85, 0.0)
	var seg: Vector3 = p_b - p_a
	var dist: float = seg.length()
	if dist < 0.25:
		_aggro_tether_mesh.visible = false
		return
	_aggro_tether_mesh.visible = true
	_set_vfx_pos(_aggro_tether_mesh, (p_a + p_b) * 0.5)
	_orient_node_z_to_dir(_aggro_tether_mesh, seg / dist)
	_aggro_tether_mesh.scale = Vector3(1.0, 1.0, dist)


func update_enemy_telegraph(center: Vector3, radius: float, progress: float, visible_now: bool) -> void:
	_ensure_init()
	if _telegraph_root == null:
		return
	_telegraph_root.visible = visible_now
	if not visible_now:
		return
	var r: float = maxf(0.8, radius)
	var p: float = clampf(progress, 0.0, 1.0)
	_set_vfx_pos(_telegraph_root, Vector3(center.x, center.y + 0.055, center.z))
	_telegraph_root.scale = Vector3(r, 1.0, r)

	var fill_s: float = maxf(0.08, p)
	_telegraph_fill_mesh.scale = Vector3(fill_s, 1.0, fill_s)
	_telegraph_wave_edge_mesh.scale = Vector3(fill_s, 1.0, fill_s)

	var near_impact: bool = p >= 0.65
	var sweet_spot: bool = p >= 0.80
	if sweet_spot:
		var flash: float = 0.5 + 0.5 * sin(_clock * 30.0)
		_telegraph_border_mat.albedo_color = Color(0.92, 0.14, 0.08, 0.96).lerp(Color(1.0, 0.82, 0.24, 0.98), flash * 0.72)
		_telegraph_border_rim_mat.albedo_color = Color(1.0, 0.88, 0.36, 0.96).lerp(Color(1.0, 0.98, 0.86, 1.0), flash)
		_telegraph_fill_mat.albedo_color = Color(1.0, 0.36, 0.12, 0.54 + 0.18 * flash)
		_telegraph_wave_edge_mat.albedo_color = Color(1.0, 0.94, 0.54, 0.96)
	elif near_impact:
		_telegraph_border_mat.albedo_color = Color(0.86, 0.10, 0.08, 0.95)
		_telegraph_border_rim_mat.albedo_color = Color(1.0, 0.62, 0.20, 0.92)
		_telegraph_fill_mat.albedo_color = Color(0.96, 0.28, 0.12, 0.44 + 0.14 * p)
		_telegraph_wave_edge_mat.albedo_color = Color(1.0, 0.82, 0.28, 0.90)
	else:
		_telegraph_border_mat.albedo_color = Color(0.78, 0.10, 0.08, 0.90)
		_telegraph_border_rim_mat.albedo_color = Color(1.0, 0.44, 0.16, 0.82)
		_telegraph_fill_mat.albedo_color = Color(0.90, 0.22, 0.10, 0.32 + 0.14 * p)
		_telegraph_wave_edge_mat.albedo_color = Color(1.0, 0.64, 0.20, 0.78)


func update_enemy_guard_stance(enemy_pos: Vector3, radius: float, visible_now: bool) -> void:
	_ensure_init()
	if _enemy_guard_root == null:
		return
	_enemy_guard_root.visible = visible_now
	if not visible_now:
		return
	var r: float = maxf(0.85, radius * 1.12)
	_set_vfx_pos(_enemy_guard_root, enemy_pos)
	var h_scale: float = clampf(0.88 + r * 0.14, 0.95, 1.35)
	var pulse: float = 0.86 + 0.14 * sin(_clock * 5.2)
	_enemy_guard_root.scale = Vector3(r, h_scale, r)
	_enemy_guard_root.rotation = Vector3(0.0, _clock * 0.85, 0.0)
	_enemy_guard_plate_mat.albedo_color = Color(0.86, 0.54, 0.12, 0.44 * pulse)
	_enemy_guard_frame_mat.albedo_color = Color(0.82, 0.52, 0.08, 0.94)
	_enemy_guard_glow_mat.albedo_color = Color(1.0, 0.88, 0.36, 0.82 + 0.16 * pulse)


func update_enemy_normal_windup(enemy_pos: Vector3, progress: float, visible_now: bool) -> void:
	_ensure_init()
	if _enemy_windup_root == null:
		return
	_enemy_windup_root.visible = visible_now
	if not visible_now:
		return
	var p: float = clampf(progress, 0.0, 1.0)
	_set_vfx_pos(_enemy_windup_root, enemy_pos)

	var star_s: float = lerpf(1.38, 0.38, p)
	_windup_star_pivot.scale = Vector3(star_s, star_s, star_s)
	_windup_star_pivot.rotation = Vector3(0.0, _clock * (3.6 + 6.5 * p), 0.0)

	var ring_s: float = lerpf(1.85, 0.80, p)
	_windup_shrink_pivot.scale = Vector3(ring_s, 1.0, ring_s)

	var parry_window: bool = p >= 0.62
	var flash: float = 0.5 + 0.5 * sin(_clock * 28.0) if parry_window else 0.0
	_windup_star_mix_mat.albedo_color = Color(0.88, 0.08, 0.08, 0.95).lerp(Color(1.0, 0.56, 0.14, 0.96), flash * 0.65)
	_windup_star_add_mat.albedo_color = Color(1.0, 0.82, 0.24, 0.96).lerp(Color(1.0, 0.98, 0.78, 1.0), flash)
	_windup_shrink_mix_mat.albedo_color = Color(0.86, 0.10, 0.08, 0.92)
	_windup_shrink_add_mat.albedo_color = Color(1.0, 0.64, 0.20, 0.94).lerp(Color(1.0, 0.96, 0.62, 1.0), flash)
	_windup_target_mix_mat.albedo_color = Color(1.0, 0.76, 0.22, 0.84 if parry_window else 0.62)


func spawn_hit_burst(world_pos: Vector3, color: Color, scale_m: float = 1.0) -> void:
	_ensure_init()
	if _burst_pool.is_empty():
		return
	var slot: Dictionary = _burst_pool[_burst_cursor]
	_burst_cursor = (_burst_cursor + 1) % _burst_pool.size()
	var node: Node3D = slot["node"] as Node3D
	_set_vfx_pos(node, world_pos + Vector3(0.0, 0.14, 0.0))
	var init_sc: float = clampf(scale_m, 0.45, 2.4)
	node.scale = Vector3.ONE * init_sc
	node.rotation = Vector3.ZERO
	node.visible = true

	var cross_pivot: Node3D = slot["cross_pivot"] as Node3D
	cross_pivot.position = Vector3(0.0, 0.22, 0.0)
	cross_pivot.scale = Vector3.ONE * 0.09
	cross_pivot.rotation = Vector3(deg_to_rad(14.0), deg_to_rad(float(_burst_cursor * 31)), deg_to_rad(10.0))
	var ring_pivot: Node3D = slot["ring_pivot"] as Node3D
	ring_pivot.position = Vector3(0.0, -0.68, 0.0)
	ring_pivot.scale = Vector3(0.68, 1.0, 0.68)

	var sparks: Array = slot["sparks"] as Array
	for s_idx: int in range(sparks.size()):
		var sp: Node3D = sparks[s_idx] as Node3D
		var a: float = TAU * float(s_idx) / float(SPARK_COUNT) + float(_burst_cursor) * 0.55
		var dir_sp: Vector3 = Vector3(sin(a), 0.34 + 0.14 * float(s_idx % 2), cos(a)).normalized()
		_orient_node_z_to_dir(sp, dir_sp)
		sp.position = dir_sp * 0.44
		sp.scale = Vector3(0.85, 0.85, 0.72)

	slot["color"] = color
	slot["scale"] = init_sc
	slot["age"] = 0.0
	slot["duration"] = 0.36
	slot["active"] = true

	(slot["mat_cross_mix"] as StandardMaterial3D).albedo_color = _contrast_base_color(color, 0.10)
	(slot["mat_cross_add"] as StandardMaterial3D).albedo_color = _bright_core_color(color, 0.52, 0.15)
	(slot["mat_ring_mix"] as StandardMaterial3D).albedo_color = _contrast_base_color(color, 0.36)
	(slot["mat_ring_add"] as StandardMaterial3D).albedo_color = _bright_core_color(color, 0.44, 0.42)
	(slot["mat_spark_mix"] as StandardMaterial3D).albedo_color = _contrast_base_color(color, 0.90)
	(slot["mat_spark_add"] as StandardMaterial3D).albedo_color = _bright_core_color(color, 0.58, 0.95)


func spawn_wind_cancel_ring(world_pos: Vector3) -> void:
	_ensure_init()
	if _cancel_pool.is_empty():
		return
	var slot: Dictionary = _cancel_pool[_cancel_cursor]
	_cancel_cursor = (_cancel_cursor + 1) % _cancel_pool.size()
	var node: Node3D = slot["node"] as Node3D
	var start_pos: Vector3 = world_pos + Vector3(0.0, 0.28, 0.0)
	_set_vfx_pos(node, start_pos)
	node.scale = Vector3.ONE
	node.rotation = Vector3.ZERO
	node.visible = true

	(slot["outer_grp"] as Node3D).scale = Vector3(0.65, 1.0, 0.65)
	(slot["inner_grp"] as Node3D).scale = Vector3(0.45, 1.0, 0.45)
	(slot["flare_mi"] as MeshInstance3D).visible = false

	slot["base_y"] = start_pos.y
	slot["age"] = 0.0
	slot["duration"] = 0.45
	slot["active"] = true
	(slot["mat_teal_mix"] as StandardMaterial3D).albedo_color = Color(0.06, 0.64, 0.56, 0.92)
	(slot["mat_gold_add"] as StandardMaterial3D).albedo_color = Color(1.0, 0.88, 0.34, 0.96)
	(slot["mat_gold_mix"] as StandardMaterial3D).albedo_color = Color(0.76, 0.54, 0.10, 0.90)
	(slot["mat_teal_add"] as StandardMaterial3D).albedo_color = Color(0.32, 1.0, 0.88, 0.94)


func spawn_heal_pulse(world_pos: Vector3) -> void:
	_ensure_init()
	if _heal_pool.is_empty():
		return
	var slot: Dictionary = _heal_pool[_heal_cursor]
	_heal_cursor = (_heal_cursor + 1) % _heal_pool.size()
	var node: Node3D = slot["node"] as Node3D
	_set_vfx_pos(node, world_pos + Vector3(0.0, 0.05, 0.0))
	node.scale = Vector3(0.95, 0.95, 0.95)
	node.rotation = Vector3.ZERO
	node.visible = true

	(slot["ring1_grp"] as Node3D).position = Vector3(0.0, 0.12, 0.0)
	(slot["ring1_grp"] as Node3D).scale = Vector3(0.90, 1.0, 0.90)
	(slot["ring2_grp"] as Node3D).position = Vector3(0.0, 0.42, 0.0)
	(slot["ring2_grp"] as Node3D).scale = Vector3(0.72, 1.0, 0.72)

	slot["age"] = 0.0
	slot["duration"] = 0.62
	slot["active"] = true
	(slot["mat_col_mix"] as StandardMaterial3D).albedo_color = Color(0.08, 0.66, 0.38, 0.08)
	(slot["mat_col_add"] as StandardMaterial3D).albedo_color = Color(0.46, 1.0, 0.74, 0.10)
	(slot["mat_ground_gold"] as StandardMaterial3D).albedo_color = Color(1.0, 0.88, 0.36, 0.84)
	(slot["mat_r1_mix"] as StandardMaterial3D).albedo_color = Color(0.06, 0.62, 0.34, 0.80)
	(slot["mat_r1_add"] as StandardMaterial3D).albedo_color = Color(1.0, 0.92, 0.44, 0.82)
	(slot["mat_r2_mix"] as StandardMaterial3D).albedo_color = Color(0.76, 0.62, 0.12, 0.76)
	(slot["mat_r2_add"] as StandardMaterial3D).albedo_color = Color(0.46, 1.0, 0.78, 0.80)


func spawn_slash_arc(caster_pos: Vector3, target_pos: Vector3, color: Color, arc_deg: float = 135.0, radius_m: float = 2.4, is_heavy: bool = false) -> void:
	_ensure_init()
	if _slash_pool.is_empty():
		return
	var slot: Dictionary = _slash_pool[_slash_cursor]
	var swing_sign: float = 1.0 if (_slash_cursor % 2 == 0) else -1.0
	_slash_cursor = (_slash_cursor + 1) % _slash_pool.size()

	var node: Node3D = slot["node"] as Node3D
	_set_vfx_pos(node, caster_pos + Vector3(0.0, 0.62, 0.0))
	var yaw: float = _xz_yaw(target_pos - caster_pos)
	node.rotation = Vector3(0.0, yaw, 0.0)
	node.scale = Vector3.ONE
	node.visible = true

	var main_mix_mi: MeshInstance3D = slot["main_mix_mi"] as MeshInstance3D
	var main_add_mi: MeshInstance3D = slot["main_add_mi"] as MeshInstance3D
	var sub_mix_mi: MeshInstance3D = slot["sub_mix_mi"] as MeshInstance3D
	var sub_add_mi: MeshInstance3D = slot["sub_add_mi"] as MeshInstance3D
	if arc_deg <= 115.0:
		main_mix_mi.mesh = _slash_outer_narrow
		main_add_mi.mesh = _slash_core_narrow
	elif arc_deg <= 170.0:
		main_mix_mi.mesh = _slash_outer_med
		main_add_mi.mesh = _slash_core_med
	else:
		main_mix_mi.mesh = _slash_outer_wide
		main_add_mi.mesh = _slash_core_wide
	sub_mix_mi.mesh = _slash_outer_narrow
	sub_add_mi.mesh = _slash_core_narrow

	var base_r: float = maxf(1.2, radius_m) * (1.12 if is_heavy else 1.0)
	var d_xz: float = Vector2(target_pos.x - caster_pos.x, target_pos.z - caster_pos.z).length()
	var r: float = base_r
	if d_xz > 1.35:
		var max_clear_r: float = maxf(1.15, (d_xz - (0.78 if is_heavy else 0.96)) / (1.08 if is_heavy else 1.03))
		r = minf(base_r, max_clear_r)
	var main_pivot: Node3D = slot["main_pivot"] as Node3D
	main_pivot.rotation = Vector3(deg_to_rad(-8.0), deg_to_rad(-24.0 * swing_sign), deg_to_rad((18.0 if is_heavy else 13.0) * swing_sign))
	main_pivot.scale = Vector3(r * 0.76, 1.0, r * 0.76)

	var sub_pivot: Node3D = slot["sub_pivot"] as Node3D
	sub_pivot.rotation = Vector3(deg_to_rad(10.0), deg_to_rad(-36.0 * swing_sign), deg_to_rad(-20.0 * swing_sign))
	sub_pivot.scale = Vector3(r * (0.86 if is_heavy else 0.68), 1.0, r * (0.86 if is_heavy else 0.68))

	slot["color"] = color
	slot["radius"] = r
	slot["heavy"] = is_heavy
	slot["swing_sign"] = swing_sign
	slot["base_yaw"] = yaw
	slot["age"] = 0.0
	slot["duration"] = 0.55 if is_heavy else 0.42
	slot["active"] = true

	(slot["mat_main_mix"] as StandardMaterial3D).albedo_color = _contrast_base_color(color, 0.72)
	(slot["mat_main_add"] as StandardMaterial3D).albedo_color = _bright_core_color(color, 0.36, 0.68)
	(slot["mat_sub_mix"] as StandardMaterial3D).albedo_color = _contrast_base_color(color, 0.52)
	(slot["mat_sub_add"] as StandardMaterial3D).albedo_color = _bright_core_color(color, 0.40, 0.46)


func spawn_pierce_lance(caster_pos: Vector3, target_pos: Vector3, color: Color, scale_m: float = 1.0) -> void:
	_ensure_init()
	if _pierce_pool.is_empty():
		return
	var slot: Dictionary = _pierce_pool[_pierce_cursor]
	_pierce_cursor = (_pierce_cursor + 1) % _pierce_pool.size()

	var p_start: Vector3 = caster_pos + Vector3(0.0, 0.95, 0.0)
	var p_end: Vector3 = target_pos + Vector3(0.0, 0.90, 0.0)
	var seg: Vector3 = p_end - p_start
	var dist: float = seg.length()
	var dir: Vector3 = seg / dist if dist > 0.08 else Vector3(0.0, 0.0, 1.0)

	var is_auto: bool = scale_m <= 0.78
	var sc: float = clampf(scale_m, 0.50, 2.2)
	var beam_len: float = clampf(maxf(0.75, dist - 1.25), 0.75, 16.0) if is_auto else clampf(maxf(1.1, dist - 0.55), 1.1, 16.0)
	var width: float = (sc * 1.15 * 0.38) if is_auto else (sc * 1.15)
	var ring_alpha: float = 0.0 if is_auto else 0.55

	var node: Node3D = slot["node"] as Node3D
	_set_vfx_pos(node, p_start)
	_orient_node_z_to_dir(node, dir)
	node.scale = Vector3.ONE
	node.visible = true

	var beam_mix_mi: MeshInstance3D = slot["beam_mix_mi"] as MeshInstance3D
	var beam_add_mi: MeshInstance3D = slot["beam_add_mi"] as MeshInstance3D
	beam_mix_mi.scale = Vector3(width * 1.12, width * 1.12, beam_len * 0.76)
	beam_add_mi.scale = Vector3(width * 1.12, width * 1.12, beam_len * 0.78)

	var prings: Array = slot["prings"] as Array
	var z_fracs: Array[float] = [0.18, 0.48, 0.78]
	for r_i: int in range(prings.size()):
		var pr: Node3D = prings[r_i] as Node3D
		if is_auto:
			pr.visible = false
		else:
			pr.visible = true
			pr.position = Vector3(0.0, 0.0, beam_len * z_fracs[r_i])
			var rs: float = width * (0.95 - 0.14 * float(r_i))
			pr.scale = Vector3(rs, rs, 1.0)

	slot["color"] = color
	slot["beam_len"] = beam_len
	slot["width"] = width
	slot["ring_alpha"] = ring_alpha
	slot["is_auto"] = is_auto
	slot["age"] = 0.0
	slot["duration"] = 0.42 if is_auto else 0.46
	slot["active"] = true

	(slot["mat_lance_mix"] as StandardMaterial3D).albedo_color = _contrast_base_color(color, 0.68 if is_auto else 0.88)
	(slot["mat_lance_add"] as StandardMaterial3D).albedo_color = _bright_core_color(color, 0.48 if is_auto else 0.58, 0.62 if is_auto else 0.90)
	(slot["mat_pring_mix"] as StandardMaterial3D).albedo_color = _contrast_base_color(color, ring_alpha)
	(slot["mat_pring_add"] as StandardMaterial3D).albedo_color = _bright_core_color(color, 0.45, ring_alpha)


func spawn_aoe_nova(center_pos: Vector3, radius_m: float, color: Color, style: String = "wind") -> void:
	_ensure_init()
	if _nova_pool.is_empty():
		return
	var slot: Dictionary = _nova_pool[_nova_cursor]
	_nova_cursor = (_nova_cursor + 1) % _nova_pool.size()

	var norm_style: String = style.to_lower()
	if norm_style not in ["flame", "earth", "wind", "holy"]:
		norm_style = "wind"

	var style_sig: Color = Color(0.24, 0.96, 0.74)
	var pillar_mesh: ArrayMesh = _nova_wind_mesh
	if norm_style == "flame":
		style_sig = Color(1.0, 0.36, 0.12)
		pillar_mesh = _nova_flame_mesh
	elif norm_style == "earth":
		style_sig = Color(0.92, 0.66, 0.20)
		pillar_mesh = _nova_earth_mesh
	elif norm_style == "holy":
		style_sig = Color(1.0, 0.90, 0.44)
		pillar_mesh = _nova_holy_mesh

	var main_col: Color = color.lerp(style_sig, 0.25)
	var accent_col: Color = style_sig.lerp(Color(1.0, 0.94, 0.72), 0.35)
	var r: float = clampf(radius_m, 1.2, 8.5)

	var node: Node3D = slot["node"] as Node3D
	_set_vfx_pos(node, center_pos + Vector3(0.0, 0.06, 0.0))
	node.scale = Vector3.ONE
	node.rotation = Vector3.ZERO
	node.visible = true

	var g_outer_mi: MeshInstance3D = slot["g_outer_mi"] as MeshInstance3D
	var g_inner_mi: MeshInstance3D = slot["g_inner_mi"] as MeshInstance3D
	var g_sigil_mi: MeshInstance3D = slot["g_sigil_mi"] as MeshInstance3D
	var g_out_init: float = maxf(r * 0.78, 0.82)
	var g_in_init: float = maxf(r * 0.84, 0.86)
	var sigil_init: float = maxf(r * 0.88, 0.90)
	g_outer_mi.scale = Vector3(g_out_init, 1.0, g_out_init)
	g_inner_mi.scale = Vector3(g_in_init, 1.0, g_in_init)
	g_sigil_mi.scale = Vector3(sigil_init, 1.0, sigil_init)

	var halo_a_mi: MeshInstance3D = slot["halo_a_mi"] as MeshInstance3D
	var halo_b_mi: MeshInstance3D = slot["halo_b_mi"] as MeshInstance3D
	halo_a_mi.visible = true
	halo_b_mi.visible = true
	var ha_init: float = maxf(r * 0.82, 0.86)
	var hb_init: float = maxf(r * 0.86, 0.90)
	halo_a_mi.scale = Vector3(ha_init, 1.0, ha_init)
	halo_b_mi.scale = Vector3(hb_init, 1.0, hb_init)
	if norm_style == "wind":
		halo_a_mi.position = Vector3(0.0, 0.95, 0.0)
		halo_a_mi.rotation_degrees = Vector3(18.0, 0.0, 12.0)
		halo_b_mi.position = Vector3(0.0, 1.15, 0.0)
		halo_b_mi.rotation_degrees = Vector3(-18.0, 35.0, -14.0)
	elif norm_style == "holy":
		halo_a_mi.position = Vector3(0.0, 1.25, 0.0)
		halo_a_mi.rotation_degrees = Vector3.ZERO
		halo_b_mi.position = Vector3(0.0, 2.05, 0.0)
		halo_b_mi.rotation_degrees = Vector3.ZERO
	elif norm_style == "earth":
		halo_a_mi.position = Vector3(0.0, 0.16, 0.0)
		halo_a_mi.rotation_degrees = Vector3.ZERO
		halo_b_mi.position = Vector3(0.0, 0.06, 0.0)
		halo_b_mi.rotation_degrees = Vector3.ZERO
	else: # flame
		halo_a_mi.position = Vector3(0.0, 0.38, 0.0)
		halo_a_mi.rotation_degrees = Vector3(10.0, 0.0, -8.0)
		halo_b_mi.position = Vector3(0.0, 0.18, 0.0)
		halo_b_mi.rotation_degrees = Vector3(-8.0, 25.0, 8.0)

	var p_pivots: Array = slot["p_pivots"] as Array
	var p_mix_meshes: Array = slot["p_mix_meshes"] as Array
	var p_add_meshes: Array = slot["p_add_meshes"] as Array
	var ring_r: float = maxf(r * 0.94, 1.10) if norm_style == "flame" else maxf(r * 0.85, 0.88)
	var ph: float = clampf(r * 0.48, 1.20, 2.35)
	if norm_style == "holy":
		ph *= 1.20
	elif norm_style == "earth":
		ph *= 0.82
	elif norm_style == "flame":
		ph *= 0.68

	var pw: float = clampf(r * 0.16, 0.38, 0.76) * (0.78 if norm_style == "flame" else 1.0)
	for p_idx: int in range(NOVA_PILLAR_COUNT):
		(p_mix_meshes[p_idx] as MeshInstance3D).mesh = pillar_mesh
		(p_add_meshes[p_idx] as MeshInstance3D).mesh = pillar_mesh
		var pp: Node3D = p_pivots[p_idx] as Node3D
		var a: float = TAU * float(p_idx) / float(NOVA_PILLAR_COUNT)
		pp.position = Vector3(sin(a) * ring_r, 0.0, cos(a) * ring_r)
		var out_tilt: float = 26.0 if norm_style == "earth" else (12.0 if norm_style == "flame" else 0.0)
		pp.rotation = Vector3(deg_to_rad(out_tilt), a, 0.0)
		pp.scale = Vector3(pw, ph * 0.58, pw)

	slot["style"] = norm_style
	slot["color"] = main_col
	slot["accent"] = accent_col
	slot["radius"] = r
	slot["age"] = 0.0
	slot["duration"] = 0.60
	slot["active"] = true

	var base_c: Color = _contrast_base_color(main_col, 0.84)
	var core_c: Color = _bright_core_color(accent_col, 0.54, 0.34)
	var pil_mix_a: float = 0.62 if norm_style == "flame" else 0.74
	var pil_add_a: float = 0.64 if norm_style == "flame" else 0.72
	(slot["mat_g_outer"] as StandardMaterial3D).albedo_color = base_c
	(slot["mat_g_inner"] as StandardMaterial3D).albedo_color = core_c
	(slot["mat_sigil"] as StandardMaterial3D).albedo_color = _bright_core_color(main_col, 0.42, 0.32)
	(slot["mat_pillar_mix"] as StandardMaterial3D).albedo_color = _contrast_base_color(main_col, pil_mix_a)
	(slot["mat_pillar_add"] as StandardMaterial3D).albedo_color = _bright_core_color(accent_col, 0.56, pil_add_a)
	(slot["mat_halo_a"] as StandardMaterial3D).albedo_color = _bright_core_color(accent_col, 0.56, 0.74 if norm_style == "flame" else 0.78)
	(slot["mat_halo_b"] as StandardMaterial3D).albedo_color = _contrast_base_color(accent_col, 0.34)


func spawn_taunt_bastion(caster_pos: Vector3, radius_m: float, color: Color) -> void:
	_ensure_init()
	if _taunt_pool.is_empty():
		return
	var slot: Dictionary = _taunt_pool[_taunt_cursor]
	_taunt_cursor = (_taunt_cursor + 1) % _taunt_pool.size()

	var node: Node3D = slot["node"] as Node3D
	_set_vfx_pos(node, caster_pos + Vector3(0.0, 0.05, 0.0))
	node.scale = Vector3.ONE
	node.rotation = Vector3.ZERO
	node.visible = true

	var amber_col: Color = color.lerp(Color(1.0, 0.72, 0.18), 0.45)
	var crimson_gold: Color = Color(1.0, 0.38, 0.14).lerp(amber_col, 0.35)
	var r: float = maxf(2.2, radius_m)

	var w_init: float = maxf(0.86, r * 0.44)
	var w2_init: float = maxf(0.84, r * 0.40)
	(slot["bastion_grp"] as Node3D).scale = Vector3(0.96, 0.90, 0.96)
	(slot["wave_grp"] as Node3D).scale = Vector3(w_init, 1.0, w_init)
	(slot["wave2_mi"] as MeshInstance3D).scale = Vector3(w2_init, 1.0, w2_init)
	(slot["crest_mi"] as MeshInstance3D).scale = Vector3(0.98, 1.0, 0.98)
	(slot["crest_mi"] as MeshInstance3D).position = Vector3(0.0, 1.72, 0.0)

	slot["color"] = amber_col
	slot["radius"] = r
	slot["age"] = 0.0
	slot["duration"] = 0.65
	slot["active"] = true

	(slot["mat_bastion_mix"] as StandardMaterial3D).albedo_color = _contrast_base_color(amber_col, 0.72)
	(slot["mat_bastion_add"] as StandardMaterial3D).albedo_color = _bright_core_color(amber_col, 0.56, 0.68)
	(slot["mat_wave_mix"] as StandardMaterial3D).albedo_color = _contrast_base_color(crimson_gold, 0.84)
	(slot["mat_wave_add"] as StandardMaterial3D).albedo_color = _bright_core_color(amber_col, 0.50, 0.32)
	(slot["mat_wave2_mix"] as StandardMaterial3D).albedo_color = _contrast_base_color(crimson_gold, 0.72)
	(slot["mat_crest_add"] as StandardMaterial3D).albedo_color = Color(1.0, 0.92, 0.42, 0.76)


func spawn_buff_aura(caster_pos: Vector3, color: Color) -> void:
	_ensure_init()
	if _buff_pool.is_empty():
		return
	var slot: Dictionary = _buff_pool[_buff_cursor]
	_buff_cursor = (_buff_cursor + 1) % _buff_pool.size()

	var node: Node3D = slot["node"] as Node3D
	_set_vfx_pos(node, caster_pos + Vector3(0.0, 0.06, 0.0))
	node.scale = Vector3.ONE
	node.rotation = Vector3.ZERO
	node.visible = true

	(slot["br1"] as Node3D).position = Vector3(0.0, 0.24, 0.0)
	(slot["br1"] as Node3D).scale = Vector3(1.02, 1.0, 1.02)
	(slot["br2"] as Node3D).position = Vector3(0.0, 0.68, 0.0)
	(slot["br2"] as Node3D).scale = Vector3(0.96, 1.0, 0.96)

	var orbit_grp: Node3D = slot["orbit_grp"] as Node3D
	orbit_grp.rotation = Vector3.ZERO
	var prisms: Array = slot["prisms"] as Array
	for k: int in range(prisms.size()):
		var pr: Node3D = prisms[k] as Node3D
		var a: float = TAU * float(k) / float(BUFF_PRISM_COUNT)
		pr.position = Vector3(sin(a) * 0.94, 0.55, cos(a) * 0.94)
		pr.scale = Vector3.ONE

	slot["color"] = color
	slot["age"] = 0.0
	slot["duration"] = 0.62
	slot["active"] = true

	var base_c: Color = _contrast_base_color(color, 0.64)
	var core_c: Color = _bright_core_color(color, 0.58, 0.54)
	(slot["mat_br1_mix"] as StandardMaterial3D).albedo_color = base_c
	(slot["mat_br1_add"] as StandardMaterial3D).albedo_color = core_c
	(slot["mat_br2_mix"] as StandardMaterial3D).albedo_color = _contrast_base_color(color, 0.58)
	(slot["mat_br2_add"] as StandardMaterial3D).albedo_color = _bright_core_color(color, 0.68, 0.50)
	(slot["mat_prism_mix"] as StandardMaterial3D).albedo_color = _contrast_base_color(color, 0.68)
	(slot["mat_prism_add"] as StandardMaterial3D).albedo_color = _bright_core_color(color, 0.58, 0.60)


func spawn_guard_shield(caster_pos: Vector3, facing_dir: Vector3, is_parry_flash: bool = false) -> void:
	_ensure_init()
	if _guard_pool.is_empty():
		return
	var slot: Dictionary = _guard_pool[_guard_cursor]
	_guard_cursor = (_guard_cursor + 1) % _guard_pool.size()

	var node: Node3D = slot["node"] as Node3D
	_set_vfx_pos(node, caster_pos)
	node.rotation = Vector3(0.0, _xz_yaw(facing_dir), 0.0)
	node.scale = Vector3.ONE
	node.visible = true

	var shield_grp: Node3D = slot["shield_grp"] as Node3D
	var parry_grp: Node3D = slot["parry_grp"] as Node3D
	shield_grp.visible = not is_parry_flash
	parry_grp.visible = is_parry_flash

	if not is_parry_flash:
		shield_grp.scale = Vector3(0.75, 0.75, 0.75)
		(slot["mat_sh_body"] as StandardMaterial3D).albedo_color = Color(0.12, 0.44, 0.88, 0.72)
		(slot["mat_sh_rim"] as StandardMaterial3D).albedo_color = Color(0.96, 0.78, 0.22, 0.94)
		(slot["mat_sh_sheen"] as StandardMaterial3D).albedo_color = Color(0.58, 0.92, 1.0, 0.78)
		slot["duration"] = 0.50
	else:
		(slot["parry_front_hex"] as Node3D).scale = Vector3(0.65, 0.65, 1.0)
		(slot["parry_cross"] as Node3D).scale = Vector3(0.75, 0.75, 0.75)
		(slot["parry_cross"] as Node3D).rotation = Vector3.ZERO
		(slot["parry_ground_hex"] as MeshInstance3D).scale = Vector3(0.70, 1.0, 0.70)
		(slot["mat_p_hex_mix"] as StandardMaterial3D).albedo_color = Color(0.16, 0.54, 0.94, 0.92)
		(slot["mat_p_hex_add"] as StandardMaterial3D).albedo_color = Color(1.0, 0.92, 0.44, 0.98)
		(slot["mat_p_cross_mix"] as StandardMaterial3D).albedo_color = Color(0.18, 0.52, 0.92, 0.90)
		(slot["mat_p_cross_add"] as StandardMaterial3D).albedo_color = Color(1.0, 0.96, 0.68, 0.98)
		(slot["mat_p_ground"] as StandardMaterial3D).albedo_color = Color(0.86, 0.70, 0.16, 0.88)
		slot["duration"] = 0.52

	slot["is_parry"] = is_parry_flash
	slot["age"] = 0.0
	slot["active"] = true


func step(dt: float) -> void:
	_ensure_init()
	var step_dt: float = clampf(dt, 0.0, 0.1)
	_clock += step_dt

	if _aggro_ring_root != null and _aggro_ring_root.visible:
		_aggro_ring_root.rotation.y += step_dt * 1.4
	if _enemy_guard_root != null and _enemy_guard_root.visible:
		_enemy_guard_root.rotation.y = _clock * 0.85

	_step_burst_pool(step_dt)
	_step_cancel_pool(step_dt)
	_step_heal_pool(step_dt)
	_step_slash_pool(step_dt)
	_step_pierce_pool(step_dt)
	_step_nova_pool(step_dt)
	_step_taunt_pool(step_dt)
	_step_buff_pool(step_dt)
	_step_guard_pool(step_dt)


func _step_burst_pool(dt: float) -> void:
	for slot: Dictionary in _burst_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		if age >= dur:
			slot["active"] = false
			(slot["node"] as Node3D).visible = false
			continue
		slot["age"] = age
		var t: float = age / dur
		var inv: float = 1.0 - t
		var ease_out: float = 1.0 - inv * inv

		var cross_pivot: Node3D = slot["cross_pivot"] as Node3D
		var c_sc: float = lerpf(0.09, 0.15, ease_out) * lerpf(1.0, 0.45, maxf(0.0, (t - 0.35) / 0.65))
		cross_pivot.scale = Vector3(c_sc, c_sc, c_sc)
		cross_pivot.rotation.y += dt * 3.8 * float(slot["spin_sign"])

		var ring_pivot: Node3D = slot["ring_pivot"] as Node3D
		var r_sc: float = lerpf(0.68, 1.42, ease_out)
		ring_pivot.scale = Vector3(r_sc, 1.0, r_sc)
		ring_pivot.rotation.z += dt * 6.5 * float(slot["spin_sign"])

		var sparks: Array = slot["sparks"] as Array
		var sp_dist: float = lerpf(0.44, 1.38, ease_out)
		var sp_len: float = lerpf(0.76, 0.34, t)
		for s_idx: int in range(sparks.size()):
			var sp: Node3D = sparks[s_idx] as Node3D
			var fwd_s: Vector3 = sp.basis.z
			sp.position = fwd_s * sp_dist
			sp.scale = Vector3(lerpf(0.90, 0.35, t), lerpf(0.90, 0.35, t), sp_len)

		var fade: float = clampf(inv / 0.70, 0.0, 1.0)
		var fade_sq: float = fade * fade
		var col: Color = slot["color"] as Color
		(slot["mat_cross_mix"] as StandardMaterial3D).albedo_color = _contrast_base_color(col, 0.10 * fade)
		(slot["mat_cross_add"] as StandardMaterial3D).albedo_color = _bright_core_color(col, 0.52, 0.15 * fade_sq)
		(slot["mat_ring_mix"] as StandardMaterial3D).albedo_color = _contrast_base_color(col, 0.36 * fade)
		(slot["mat_ring_add"] as StandardMaterial3D).albedo_color = _bright_core_color(col, 0.44, 0.42 * fade)
		(slot["mat_spark_mix"] as StandardMaterial3D).albedo_color = _contrast_base_color(col, 0.90 * fade)
		(slot["mat_spark_add"] as StandardMaterial3D).albedo_color = _bright_core_color(col, 0.58, 0.95 * fade)


func _step_cancel_pool(dt: float) -> void:
	for slot: Dictionary in _cancel_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		if age >= dur:
			slot["active"] = false
			(slot["node"] as Node3D).visible = false
			continue
		slot["age"] = age
		var t: float = age / dur
		var inv: float = 1.0 - t
		var ease_out: float = 1.0 - inv * inv

		var node_c: Node3D = slot["node"] as Node3D
		node_c.position.y = float(slot["base_y"]) + 0.18 * ease_out

		var out_sc: float = lerpf(0.58, 1.55, ease_out)
		var in_sc: float = lerpf(0.42, 1.18, ease_out)
		var outer_grp: Node3D = slot["outer_grp"] as Node3D
		var inner_grp: Node3D = slot["inner_grp"] as Node3D
		outer_grp.scale = Vector3(out_sc, 1.0, out_sc)
		inner_grp.scale = Vector3(in_sc, 1.0, in_sc)
		outer_grp.rotation.y += dt * 2.8
		inner_grp.rotation.y -= dt * 3.4

		var alpha: float = clampf(inv / 0.72, 0.0, 1.0)
		(slot["mat_teal_mix"] as StandardMaterial3D).albedo_color = Color(0.06, 0.64, 0.56, 0.92 * alpha)
		(slot["mat_gold_add"] as StandardMaterial3D).albedo_color = Color(1.0, 0.88, 0.34, 0.96 * alpha)
		(slot["mat_gold_mix"] as StandardMaterial3D).albedo_color = Color(0.76, 0.54, 0.10, 0.90 * alpha)
		(slot["mat_teal_add"] as StandardMaterial3D).albedo_color = Color(0.32, 1.0, 0.88, 0.94 * alpha)


func _step_heal_pool(dt: float) -> void:
	for slot: Dictionary in _heal_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		if age >= dur:
			slot["active"] = false
			(slot["node"] as Node3D).visible = false
			continue
		slot["age"] = age
		var t: float = age / dur
		var inv: float = 1.0 - t
		var ease_out: float = 1.0 - inv * inv

		var node_h: Node3D = slot["node"] as Node3D
		var col_sc: float = lerpf(0.95, 1.32, ease_out)
		node_h.scale = Vector3(col_sc, lerpf(0.90, 1.25, ease_out), col_sc)

		var ring1_grp: Node3D = slot["ring1_grp"] as Node3D
		var ring2_grp: Node3D = slot["ring2_grp"] as Node3D
		ring1_grp.position.y = lerpf(0.12, 1.75, ease_out)
		ring1_grp.rotation.y += dt * 3.2
		var r1s: float = lerpf(0.92, 1.28, ease_out)
		ring1_grp.scale = Vector3(r1s, 1.0, r1s)

		ring2_grp.position.y = lerpf(0.42, 2.15, t)
		ring2_grp.rotation.y -= dt * 3.8
		var r2s: float = lerpf(0.72, 1.12, t)
		ring2_grp.scale = Vector3(r2s, 1.0, r2s)

		var alpha: float = clampf(inv / 0.65, 0.0, 1.0)
		(slot["mat_col_mix"] as StandardMaterial3D).albedo_color = Color(0.08, 0.66, 0.38, 0.08 * alpha)
		(slot["mat_col_add"] as StandardMaterial3D).albedo_color = Color(0.46, 1.0, 0.74, 0.10 * alpha)
		(slot["mat_ground_gold"] as StandardMaterial3D).albedo_color = Color(1.0, 0.88, 0.36, 0.84 * alpha)
		(slot["mat_r1_mix"] as StandardMaterial3D).albedo_color = Color(0.06, 0.62, 0.34, 0.80 * alpha)
		(slot["mat_r1_add"] as StandardMaterial3D).albedo_color = Color(1.0, 0.92, 0.44, 0.82 * alpha)
		(slot["mat_r2_mix"] as StandardMaterial3D).albedo_color = Color(0.76, 0.62, 0.12, 0.76 * alpha)
		(slot["mat_r2_add"] as StandardMaterial3D).albedo_color = Color(0.46, 1.0, 0.78, 0.80 * alpha)


func _step_slash_pool(dt: float) -> void:
	for slot: Dictionary in _slash_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		if age >= dur:
			slot["active"] = false
			(slot["node"] as Node3D).visible = false
			continue
		slot["age"] = age
		var t: float = age / dur
		var inv: float = 1.0 - t
		var swing_ease: float = 1.0 - inv * inv * inv
		var r: float = float(slot["radius"])
		var sgn: float = float(slot["swing_sign"])
		var heavy: bool = bool(slot["heavy"])

		var main_pivot: Node3D = slot["main_pivot"] as Node3D
		main_pivot.rotation = Vector3(
			deg_to_rad(-8.0),
			deg_to_rad(lerpf(-24.0, 38.0, swing_ease) * sgn),
			deg_to_rad((18.0 if heavy else 13.0) * sgn)
		)
		var m_sc: float = r * lerpf(0.76, 1.08 if heavy else 1.03, swing_ease)
		main_pivot.scale = Vector3(m_sc, lerpf(1.0, 1.20, swing_ease), m_sc)

		var sub_pivot: Node3D = slot["sub_pivot"] as Node3D
		sub_pivot.rotation = Vector3(
			deg_to_rad(10.0),
			deg_to_rad(lerpf(-36.0, 22.0, swing_ease) * sgn),
			deg_to_rad(-20.0 * sgn)
		)
		var s_sc: float = r * lerpf(0.68, 0.88, swing_ease)
		sub_pivot.scale = Vector3(s_sc, 1.0, s_sc)

		var fade: float = 1.0 if t < 0.28 else pow(clampf((1.0 - t) / 0.72, 0.0, 1.0), 1.25)
		var col: Color = slot["color"] as Color
		(slot["mat_main_mix"] as StandardMaterial3D).albedo_color = _contrast_base_color(col, 0.72 * fade)
		(slot["mat_main_add"] as StandardMaterial3D).albedo_color = _bright_core_color(col, 0.36, 0.68 * fade)
		(slot["mat_sub_mix"] as StandardMaterial3D).albedo_color = _contrast_base_color(col, 0.52 * fade)
		(slot["mat_sub_add"] as StandardMaterial3D).albedo_color = _bright_core_color(col, 0.40, 0.46 * fade)


func _step_pierce_pool(dt: float) -> void:
	for slot: Dictionary in _pierce_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		if age >= dur:
			slot["active"] = false
			(slot["node"] as Node3D).visible = false
			continue
		slot["age"] = age
		var t: float = age / dur
		var inv: float = 1.0 - t
		var thrust: float = minf(1.0, t / 0.24)
		var beam_len: float = float(slot["beam_len"])
		var width: float = float(slot["width"])
		var is_auto: bool = bool(slot.get("is_auto", false))
		var ring_alpha: float = float(slot.get("ring_alpha", 0.55))

		var w_anim: float = width * lerpf(1.22, 0.34, t)
		var len_anim: float = beam_len * lerpf(0.76, 1.00, 1.0 - (1.0 - thrust) * (1.0 - thrust))
		(slot["beam_mix_mi"] as MeshInstance3D).scale = Vector3(w_anim, w_anim, len_anim)
		(slot["beam_add_mi"] as MeshInstance3D).scale = Vector3(w_anim * 0.96, w_anim * 0.96, len_anim * 1.01)

		var prings: Array = slot["prings"] as Array
		var z_fracs: Array[float] = [0.18, 0.48, 0.78]
		var r_ease: float = 1.0 - inv * inv
		for r_i: int in range(prings.size()):
			var pr: Node3D = prings[r_i] as Node3D
			if not pr.visible:
				continue
			var z_base: float = 0.36 if is_auto else z_fracs[r_i]
			pr.position.z = beam_len * (z_base + 0.12 * r_ease)
			var rs: float = width * (0.95 - 0.14 * float(r_i)) * lerpf(0.72, 1.48, r_ease)
			pr.scale = Vector3(rs, rs, 1.0)

		var fade: float = 1.0 if t < 0.25 else clampf(inv / 0.75, 0.0, 1.0)
		var col: Color = slot["color"] as Color
		(slot["mat_lance_mix"] as StandardMaterial3D).albedo_color = _contrast_base_color(col, (0.72 if is_auto else 0.88) * fade)
		(slot["mat_lance_add"] as StandardMaterial3D).albedo_color = _bright_core_color(col, 0.50 if is_auto else 0.58, (0.68 if is_auto else 0.90) * fade)
		(slot["mat_pring_mix"] as StandardMaterial3D).albedo_color = _contrast_base_color(col, ring_alpha * fade)
		(slot["mat_pring_add"] as StandardMaterial3D).albedo_color = _bright_core_color(col, 0.45, ring_alpha * fade)


func _step_nova_pool(dt: float) -> void:
	for slot: Dictionary in _nova_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		if age >= dur:
			slot["active"] = false
			(slot["node"] as Node3D).visible = false
			continue
		slot["age"] = age
		var t: float = age / dur
		var inv: float = 1.0 - t
		var ease_out: float = 1.0 - inv * inv * inv
		var r: float = float(slot["radius"])
		var norm_style: String = str(slot["style"])

		var g_outer_s: float = lerpf(maxf(r * 0.78, 0.82), r * 1.08, ease_out)
		var g_inner_s: float = lerpf(maxf(r * 0.84, 0.86), r * 1.00, ease_out)
		var sigil_s: float = lerpf(maxf(r * 0.88, 0.90), r * 1.02, ease_out)
		(slot["g_outer_mi"] as MeshInstance3D).scale = Vector3(g_outer_s, 1.0, g_outer_s)
		(slot["g_inner_mi"] as MeshInstance3D).scale = Vector3(g_inner_s, 1.0, g_inner_s)
		var g_sigil_mi: MeshInstance3D = slot["g_sigil_mi"] as MeshInstance3D
		g_sigil_mi.scale = Vector3(sigil_s, 1.0, sigil_s)
		g_sigil_mi.rotation.y += dt * 1.8

		var halo_a_mi: MeshInstance3D = slot["halo_a_mi"] as MeshInstance3D
		var halo_b_mi: MeshInstance3D = slot["halo_b_mi"] as MeshInstance3D
		var ha_s: float = lerpf(maxf(r * 0.82, 0.86), r * 1.06, ease_out)
		var hb_s: float = lerpf(maxf(r * 0.86, 0.90), r * 1.12, ease_out)
		halo_a_mi.scale = Vector3(ha_s, 1.0, ha_s)
		halo_b_mi.scale = Vector3(hb_s, 1.0, hb_s)
		if norm_style == "wind":
			halo_a_mi.rotation.y += dt * 6.5
			halo_b_mi.rotation.y -= dt * 7.2
		elif norm_style == "holy":
			halo_a_mi.position.y = lerpf(1.25, 2.20, ease_out)
			halo_b_mi.position.y = lerpf(2.05, 3.05, ease_out)
			halo_a_mi.rotation.y += dt * 2.2
			halo_b_mi.rotation.y -= dt * 2.6
		elif norm_style == "flame":
			halo_a_mi.rotation.y += dt * 4.5
			halo_b_mi.rotation.y -= dt * 4.0

		var pillars_ring: Node3D = slot["pillars_ring"] as Node3D
		if norm_style == "flame" or norm_style == "wind":
			pillars_ring.rotation.y += dt * (4.2 if norm_style == "wind" else 2.4)

		var p_pivots: Array = slot["p_pivots"] as Array
		var ring_start: float = maxf(r * 0.94, 1.10) if norm_style == "flame" else maxf(r * 0.85, 0.88)
		var ring_end: float = maxf(r * 1.06, 1.22) if norm_style == "flame" else maxf(r * 1.04, 1.05)
		var cur_r: float = lerpf(ring_start, ring_end, ease_out)
		var ph: float = clampf(r * 0.48, 1.20, 2.35)
		if norm_style == "holy":
			ph *= 1.20
		elif norm_style == "earth":
			ph *= 0.82
		elif norm_style == "flame":
			ph *= 0.68
		var h_anim: float = ph * lerpf(0.58, 1.12, ease_out) * lerpf(1.0, 0.65, maxf(0.0, (t - 0.55) / 0.45))
		var pw: float = clampf(r * 0.16, 0.38, 0.76) * (0.78 if norm_style == "flame" else 1.0) * lerpf(1.0, 0.62, t)
		for p_idx: int in range(p_pivots.size()):
			var pp: Node3D = p_pivots[p_idx] as Node3D
			var a: float = TAU * float(p_idx) / float(NOVA_PILLAR_COUNT)
			pp.position = Vector3(sin(a) * cur_r, 0.0, cos(a) * cur_r)
			pp.scale = Vector3(pw, h_anim, pw)
			if norm_style == "wind":
				pp.position.y = 0.58 * ease_out

		var fade: float = 1.0 if t < 0.30 else clampf(inv / 0.70, 0.0, 1.0)
		var main_col: Color = slot["color"] as Color
		var accent_col: Color = slot["accent"] as Color
		var pil_mix_a: float = 0.62 if norm_style == "flame" else 0.74
		var pil_add_a: float = 0.64 if norm_style == "flame" else 0.72
		(slot["mat_g_outer"] as StandardMaterial3D).albedo_color = _contrast_base_color(main_col, 0.84 * fade)
		(slot["mat_g_inner"] as StandardMaterial3D).albedo_color = _bright_core_color(accent_col, 0.54, 0.34 * fade)
		(slot["mat_sigil"] as StandardMaterial3D).albedo_color = _bright_core_color(main_col, 0.42, 0.32 * fade)
		(slot["mat_pillar_mix"] as StandardMaterial3D).albedo_color = _contrast_base_color(main_col, pil_mix_a * fade)
		(slot["mat_pillar_add"] as StandardMaterial3D).albedo_color = _bright_core_color(accent_col, 0.56, pil_add_a * fade)
		(slot["mat_halo_a"] as StandardMaterial3D).albedo_color = _bright_core_color(accent_col, 0.56, (0.74 if norm_style == "flame" else 0.78) * fade)
		(slot["mat_halo_b"] as StandardMaterial3D).albedo_color = _contrast_base_color(accent_col, 0.34 * fade)


func _step_taunt_pool(dt: float) -> void:
	for slot: Dictionary in _taunt_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		if age >= dur:
			slot["active"] = false
			(slot["node"] as Node3D).visible = false
			continue
		slot["age"] = age
		var t: float = age / dur
		var inv: float = 1.0 - t
		var ease_out: float = 1.0 - inv * inv
		var r: float = float(slot["radius"])

		var bastion_grp: Node3D = slot["bastion_grp"] as Node3D
		var b_sc: float = lerpf(0.96, 1.18, minf(1.0, t / 0.25))
		bastion_grp.scale = Vector3(b_sc, lerpf(0.90, 1.04, ease_out), b_sc)
		bastion_grp.rotation.y += dt * 1.4

		var w_sc: float = lerpf(maxf(0.86, r * 0.44), r * 1.06, ease_out)
		(slot["wave_grp"] as Node3D).scale = Vector3(w_sc, 1.0, w_sc)
		var w2_sc: float = lerpf(maxf(0.84, r * 0.40), r * 0.96, ease_out)
		var wave2_mi: MeshInstance3D = slot["wave2_mi"] as MeshInstance3D
		wave2_mi.scale = Vector3(w2_sc, 1.0, w2_sc)
		wave2_mi.rotation.y -= dt * 2.5

		var crest_mi: MeshInstance3D = slot["crest_mi"] as MeshInstance3D
		crest_mi.position.y = lerpf(1.72, 2.08, ease_out)
		crest_mi.scale = Vector3(lerpf(0.98, 1.28, ease_out), 1.0, lerpf(0.98, 1.28, ease_out))
		crest_mi.rotation.y += dt * 2.2

		var fade: float = 1.0 if t < 0.32 else clampf(inv / 0.68, 0.0, 1.0)
		var amber_col: Color = slot["color"] as Color
		var crimson_gold: Color = Color(1.0, 0.38, 0.14).lerp(amber_col, 0.35)
		(slot["mat_bastion_mix"] as StandardMaterial3D).albedo_color = _contrast_base_color(amber_col, 0.72 * fade)
		(slot["mat_bastion_add"] as StandardMaterial3D).albedo_color = _bright_core_color(amber_col, 0.56, 0.68 * fade)
		(slot["mat_wave_mix"] as StandardMaterial3D).albedo_color = _contrast_base_color(crimson_gold, 0.84 * fade)
		(slot["mat_wave_add"] as StandardMaterial3D).albedo_color = _bright_core_color(amber_col, 0.50, 0.32 * fade)
		(slot["mat_wave2_mix"] as StandardMaterial3D).albedo_color = _contrast_base_color(crimson_gold, 0.72 * fade)
		(slot["mat_crest_add"] as StandardMaterial3D).albedo_color = Color(1.0, 0.92, 0.42, 0.76 * fade)


func _step_buff_pool(dt: float) -> void:
	for slot: Dictionary in _buff_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		if age >= dur:
			slot["active"] = false
			(slot["node"] as Node3D).visible = false
			continue
		slot["age"] = age
		var t: float = age / dur
		var inv: float = 1.0 - t
		var ease_out: float = 1.0 - inv * inv

		var br1: Node3D = slot["br1"] as Node3D
		var br2: Node3D = slot["br2"] as Node3D
		br1.position.y = lerpf(0.24, 1.80, ease_out)
		br1.rotation.y += dt * 4.2
		var s1: float = lerpf(1.02, 1.22, ease_out)
		br1.scale = Vector3(s1, 1.0, s1)

		br2.position.y = lerpf(0.68, 2.12, t)
		br2.rotation.y -= dt * 4.8
		var s2: float = lerpf(0.96, 1.16, t)
		br2.scale = Vector3(s2, 1.0, s2)

		var orbit_grp: Node3D = slot["orbit_grp"] as Node3D
		orbit_grp.rotation.y += dt * 3.8
		var prisms: Array = slot["prisms"] as Array
		var pr_y: float = lerpf(0.55, 2.20, ease_out)
		var pr_r: float = lerpf(0.94, 1.14, ease_out)
		var pr_sc: float = lerpf(0.95, 0.58, maxf(0.0, (t - 0.55) / 0.45))
		for k: int in range(prisms.size()):
			var pr: Node3D = prisms[k] as Node3D
			var a: float = TAU * float(k) / float(BUFF_PRISM_COUNT)
			pr.position = Vector3(sin(a) * pr_r, pr_y + 0.12 * sin(t * TAU + float(k)), cos(a) * pr_r)
			pr.rotation.y += dt * 6.0
			pr.scale = Vector3(pr_sc, pr_sc, pr_sc)

		var fade: float = 1.0 if t < 0.30 else clampf(inv / 0.70, 0.0, 1.0)
		var col: Color = slot["color"] as Color
		(slot["mat_br1_mix"] as StandardMaterial3D).albedo_color = _contrast_base_color(col, 0.64 * fade)
		(slot["mat_br1_add"] as StandardMaterial3D).albedo_color = _bright_core_color(col, 0.58, 0.54 * fade)
		(slot["mat_br2_mix"] as StandardMaterial3D).albedo_color = _contrast_base_color(col, 0.58 * fade)
		(slot["mat_br2_add"] as StandardMaterial3D).albedo_color = _bright_core_color(col, 0.68, 0.50 * fade)
		(slot["mat_prism_mix"] as StandardMaterial3D).albedo_color = _contrast_base_color(col, 0.68 * fade)
		(slot["mat_prism_add"] as StandardMaterial3D).albedo_color = _bright_core_color(col, 0.58, 0.60 * fade)


func _step_guard_pool(dt: float) -> void:
	for slot: Dictionary in _guard_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		if age >= dur:
			slot["active"] = false
			(slot["node"] as Node3D).visible = false
			continue
		slot["age"] = age
		var t: float = age / dur
		var inv: float = 1.0 - t
		var is_parry: bool = bool(slot["is_parry"])

		if not is_parry:
			var pop: float = lerpf(0.75, 1.06, minf(1.0, t / 0.16))
			var shield_grp: Node3D = slot["shield_grp"] as Node3D
			shield_grp.scale = Vector3(pop, pop, pop)
			var shimmer: float = 0.85 + 0.15 * sin(t * 18.0)
			var fade_s: float = 1.0 if t < 0.62 else clampf(inv / 0.38, 0.0, 1.0)
			(slot["mat_sh_body"] as StandardMaterial3D).albedo_color = Color(0.12, 0.44, 0.88, 0.72 * fade_s)
			(slot["mat_sh_rim"] as StandardMaterial3D).albedo_color = Color(0.96, 0.78, 0.22, 0.94 * fade_s * shimmer)
			(slot["mat_sh_sheen"] as StandardMaterial3D).albedo_color = Color(0.58, 0.92, 1.0, 0.78 * fade_s * shimmer)
		else:
			var ease_out: float = 1.0 - inv * inv * inv
			var hex_s: float = lerpf(0.65, 2.35, ease_out)
			var parry_front_hex: Node3D = slot["parry_front_hex"] as Node3D
			parry_front_hex.scale = Vector3(hex_s, hex_s, 1.0)
			parry_front_hex.rotation.z += dt * 2.5

			var parry_cross: Node3D = slot["parry_cross"] as Node3D
			var cross_s: float = lerpf(0.80, 1.85, ease_out) * lerpf(1.0, 0.40, maxf(0.0, (t - 0.35) / 0.65))
			parry_cross.scale = Vector3(cross_s, cross_s, cross_s)
			parry_cross.rotation.z -= dt * 4.0

			var g_s: float = lerpf(0.70, 2.25, ease_out)
			var parry_ground_hex: MeshInstance3D = slot["parry_ground_hex"] as MeshInstance3D
			parry_ground_hex.scale = Vector3(g_s, 1.0, g_s)
			parry_ground_hex.rotation.y += dt * 3.0

			var fade_p: float = 1.0 if t < 0.28 else clampf(inv / 0.72, 0.0, 1.0)
			(slot["mat_p_hex_mix"] as StandardMaterial3D).albedo_color = Color(0.16, 0.54, 0.94, 0.92 * fade_p)
			(slot["mat_p_hex_add"] as StandardMaterial3D).albedo_color = Color(1.0, 0.92, 0.44, 0.98 * fade_p)
			(slot["mat_p_cross_mix"] as StandardMaterial3D).albedo_color = Color(0.18, 0.52, 0.92, 0.90 * fade_p)
			(slot["mat_p_cross_add"] as StandardMaterial3D).albedo_color = Color(1.0, 0.96, 0.68, 0.98 * fade_p)
			(slot["mat_p_ground"] as StandardMaterial3D).albedo_color = Color(0.86, 0.70, 0.16, 0.88 * fade_p)


func _clear_pool(pool: Array[Dictionary]) -> void:
	for slot: Dictionary in pool:
		slot["active"] = false
		var n: Node3D = slot["node"] as Node3D
		if n != null:
			n.visible = false


func _count_active(pool: Array[Dictionary]) -> int:
	var c: int = 0
	for slot: Dictionary in pool:
		if bool(slot.get("active", false)):
			c += 1
	return c


func clear_all() -> void:
	if not _initialized:
		return
	for n: Node3D in [_target_ring_root, _aggro_ring_root, _aggro_tether_mesh, _telegraph_root, _enemy_guard_root, _enemy_windup_root]:
		if n != null:
			n.visible = false
	_clear_pool(_burst_pool)
	_clear_pool(_cancel_pool)
	_clear_pool(_heal_pool)
	_clear_pool(_slash_pool)
	_clear_pool(_pierce_pool)
	_clear_pool(_nova_pool)
	_clear_pool(_taunt_pool)
	_clear_pool(_buff_pool)
	_clear_pool(_guard_pool)


func get_vfx_diagnostics() -> Dictionary:
	_ensure_init()
	var pools: Dictionary = {
		"hit_burst": {"capacity": _burst_pool.size(), "active": _count_active(_burst_pool)},
		"wind_cancel": {"capacity": _cancel_pool.size(), "active": _count_active(_cancel_pool)},
		"heal_pulse": {"capacity": _heal_pool.size(), "active": _count_active(_heal_pool)},
		"slash_arc": {"capacity": _slash_pool.size(), "active": _count_active(_slash_pool)},
		"pierce_lance": {"capacity": _pierce_pool.size(), "active": _count_active(_pierce_pool)},
		"aoe_nova": {"capacity": _nova_pool.size(), "active": _count_active(_nova_pool)},
		"taunt_bastion": {"capacity": _taunt_pool.size(), "active": _count_active(_taunt_pool)},
		"buff_aura": {"capacity": _buff_pool.size(), "active": _count_active(_buff_pool)},
		"guard_shield": {"capacity": _guard_pool.size(), "active": _count_active(_guard_pool)},
	}
	var total_cap: int = 0
	var total_act: int = 0
	for k: Variant in pools.keys():
		var entry: Dictionary = pools[k] as Dictionary
		total_cap += int(entry["capacity"])
		total_act += int(entry["active"])
	return {
		"initialized": _initialized,
		"pools": pools,
		"total_pool_slots": total_cap,
		"total_active_slots": total_act,
		"total_pooled_nodes": _total_pooled_nodes,
		"total_mesh_instances": _total_mesh_instances,
		"total_materials": _total_materials,
		"persistent_visible": {
			"target_ring": _target_ring_root != null and _target_ring_root.visible,
			"aggro_ring": _aggro_ring_root != null and _aggro_ring_root.visible,
			"aggro_tether": _aggro_tether_mesh != null and _aggro_tether_mesh.visible,
			"telegraph": _telegraph_root != null and _telegraph_root.visible,
			"enemy_guard_stance": _enemy_guard_root != null and _enemy_guard_root.visible,
			"enemy_normal_windup": _enemy_windup_root != null and _enemy_windup_root.visible,
		},
	}
