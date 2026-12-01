extends R35CombatVfx
class_name R36CombatVfx

## Round 36 Shader-Driven Combat VFX, Pooled GPUParticles3D, Dynamic Skill OmniLights,
## Ground Scorch Decals & Minimalist Translucent Ground Projections.
## - Replaces ALL R35 flat-color StandardMaterial3D prototype meshes with continuous-UV
##   procedural meshes driven by custom R36 GLSL spatial shaders (`r36_vfx_*`).
## - Maintains 100% API compatibility with R35CombatVfx while adding:
##     * 4 types x 2 pooled `GPUParticles3D` bursts (8 emitters total, `one_shot=true`, 0 runtime alloc)
##     * 3 pooled transient dynamic battle `OmniLight3D`s (`shadow_enabled=false`, 6.5..10.5m)
##     * 6 pooled ground impact scorch/dust decals (`spawn_ground_scorch`)
##     * Cinema Clean Ground Mode (`set_cinema_clean_ground`) hiding target/aggro/tether/telegraph/windup
##     * Dramatic Chain Attack burst (`spawn_cinema_burst`)
## - All generated ArrayMeshes guarantee `ARRAY_NORMAL` + `ARRAY_TEX_UV`, `cast_shadow = OFF`,
##   `gi_mode = DISABLED`, and zero per-frame allocations after `_build_all_pools()`.

const SHADER_SLASH_ARC_PATH: String = "res://shaders/round36_battle_cinema/r36_vfx_slash_arc.gdshader"
const SHADER_ENERGY_NOVA_PATH: String = "res://shaders/round36_battle_cinema/r36_vfx_energy_nova.gdshader"
const SHADER_GROUND_RUNE_PATH: String = "res://shaders/round36_battle_cinema/r36_vfx_ground_rune.gdshader"
const SHADER_TETHER_STREAM_PATH: String = "res://shaders/round36_battle_cinema/r36_vfx_tether_stream.gdshader"
const SCORCH_DECAL_TEX_PATH: String = "res://assets/round36_battle_cinema/textures/r36_scorch_crater_decal.png"

const LIGHT_POOL_SIZE: int = 3
const SCORCH_POOL_SIZE: int = 6
const PARTICLE_SLOTS_PER_TYPE: int = 2

var _sh_slash: Shader = null
var _sh_nova: Shader = null
var _sh_ground: Shader = null
var _sh_tether: Shader = null
var _scorch_decal_tex: Texture2D = null

var _custom_shader_material_count: int = 0
var _cinema_clean_ground: bool = false

# Continuous-UV shared geometry assets
var _uv_ground_quad: PlaneMesh = null
var _uv_slash_narrow: ArrayMesh = null
var _uv_slash_med: ArrayMesh = null
var _uv_slash_wide: ArrayMesh = null
var _uv_vortex_funnel: ArrayMesh = null
var _uv_ribbon_ring: ArrayMesh = null
var _uv_beam_cyl: ArrayMesh = null
var _uv_dome_shield: ArrayMesh = null
var _uv_hex_barrier: ArrayMesh = null
var _uv_lance_beam: ArrayMesh = null
var _uv_tether_ribbon: ArrayMesh = null
var _uv_parry_cross_star: ArrayMesh = null
var _uv_spiral_ribbons: ArrayMesh = null
var _uv_prayer_ribbons: ArrayMesh = null

# Persistent R36 ground projection shader materials & meshes
var _target_quad_mat: ShaderMaterial = null
var _aggro_quad_mat: ShaderMaterial = null
var _tether_stream_mat: ShaderMaterial = null
var _telegraph_quad_mat: ShaderMaterial = null
var _guard_barrier_mat: ShaderMaterial = null
var _guard_ground_mat: ShaderMaterial = null
var _windup_ground_mat: ShaderMaterial = null
var _windup_halo_mat: ShaderMaterial = null
var _windup_halo_mi: MeshInstance3D = null

# R36 new pools: dynamic lights, ground scorch decals, GPU particle bursts
var _light_pool: Array[Dictionary] = []
var _light_cursor: int = 0
var _scorch_pool: Array[Dictionary] = []
var _scorch_cursor: int = 0
var _gpu_particle_pool: Array[Dictionary] = []
var _gpu_type_cursors: Dictionary = {"spark": 0, "petal": 0, "dust": 0, "star": 0}
var _particle_textures: Dictionary = {}


func _load_r36_shaders_and_assets() -> void:
	if _sh_slash == null:
		_sh_slash = ResourceLoader.load(SHADER_SLASH_ARC_PATH) as Shader
	if _sh_nova == null:
		_sh_nova = ResourceLoader.load(SHADER_ENERGY_NOVA_PATH) as Shader
	if _sh_ground == null:
		_sh_ground = ResourceLoader.load(SHADER_GROUND_RUNE_PATH) as Shader
	if _sh_tether == null:
		_sh_tether = ResourceLoader.load(SHADER_TETHER_STREAM_PATH) as Shader

	if _scorch_decal_tex == null:
		var abs_sc: String = ProjectSettings.globalize_path(SCORCH_DECAL_TEX_PATH)
		if FileAccess.file_exists(abs_sc):
			var img: Image = Image.load_from_file(abs_sc)
			if img != null and not img.is_empty():
				_scorch_decal_tex = ImageTexture.create_from_image(img)
		elif ResourceLoader.exists(SCORCH_DECAL_TEX_PATH):
			var r_tex: Resource = ResourceLoader.load(SCORCH_DECAL_TEX_PATH)
			if r_tex is Texture2D:
				_scorch_decal_tex = r_tex as Texture2D


func _make_vfx_shader_mat(sh: Shader, priority: int = 4) -> Material:
	if sh != null:
		var sm: ShaderMaterial = ShaderMaterial.new()
		sm.shader = sh
		sm.render_priority = priority
		_total_materials += 1
		_custom_shader_material_count += 1
		return sm
	return _make_unshaded_mat(Color.WHITE, false, priority)


func _commit_uv_tri_mesh(
	verts: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	custom_normals: PackedVector3Array = PackedVector3Array()
) -> ArrayMesh:
	var count: int = verts.size()
	var normals: PackedVector3Array = custom_normals
	if normals.size() != count:
		normals = PackedVector3Array()
		normals.resize(count)
		normals.fill(Vector3.ZERO)
		var tri_count: int = indices.size() / 3
		for t: int in range(tri_count):
			var i0: int = indices[t * 3]
			var i1: int = indices[t * 3 + 1]
			var i2: int = indices[t * 3 + 2]
			var fn: Vector3 = (verts[i1] - verts[i0]).cross(verts[i2] - verts[i0])
			if fn.length_squared() > 0.0000001:
				fn = fn.normalized()
				normals[i0] += fn
				normals[i1] += fn
				normals[i2] += fn
		for vi: int in range(count):
			if normals[vi].length_squared() > 0.000001:
				normals[vi] = normals[vi].normalized()
			else:
				normals[vi] = Vector3.UP

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var am: ArrayMesh = ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am


func _build_uv_crescent_slash_mesh(
	arc_deg: float,
	r_inner_mid: float,
	r_outer_mid: float,
	r_tip: float,
	y_bevel: float,
	segs: int = 28
) -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	var half_rad: float = deg_to_rad(arc_deg * 0.5)
	for i: int in range(segs + 1):
		var u: float = float(i) / float(segs)
		var a: float = lerpf(-half_rad, half_rad, u)
		var sa: float = sin(a)
		var ca: float = cos(a)
		var profile: float = sin(PI * u)
		var r_out: float = lerpf(r_tip, r_outer_mid, pow(profile, 0.36))
		var r_in: float = lerpf(r_tip, r_inner_mid, pow(profile, 0.72))
		var y_off: float = y_bevel * profile
		verts.append(Vector3(sa * r_in, -y_off, ca * r_in))
		uvs.append(Vector2(u, 0.0))
		verts.append(Vector3(sa * r_out, y_off, ca * r_out))
		uvs.append(Vector2(u, 1.0))
		if i < segs:
			var b: int = i * 2
			indices.append(b)
			indices.append(b + 1)
			indices.append(b + 2)
			indices.append(b + 1)
			indices.append(b + 3)
			indices.append(b + 2)
	return _commit_uv_tri_mesh(verts, uvs, indices)


func _build_uv_vortex_funnel_mesh(segs: int = 28) -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	# Wide hollow-center rings (r >= 0.86) so target monster & ground scorch remain 100% clear inside
	var rings: Array[Array] = [
		[0.00, 0.86],
		[0.34, 1.02],
		[0.74, 1.22],
		[1.18, 1.38],
		[1.52, 1.48],
	]
	for ri: int in range(rings.size()):
		var yv: float = float(rings[ri][0])
		var rv: float = float(rings[ri][1])
		var v: float = float(ri) / float(rings.size() - 1)
		for i: int in range(segs + 1):
			var u: float = float(i) / float(segs)
			var a: float = TAU * u
			verts.append(Vector3(sin(a) * rv, yv, cos(a) * rv))
			uvs.append(Vector2(u, v))
	var stride: int = segs + 1
	for ri: int in range(rings.size() - 1):
		var r0: int = ri * stride
		var r1: int = (ri + 1) * stride
		for i: int in range(segs):
			indices.append(r0 + i)
			indices.append(r1 + i)
			indices.append(r0 + i + 1)
			indices.append(r0 + i + 1)
			indices.append(r1 + i)
			indices.append(r1 + i + 1)
	return _commit_uv_tri_mesh(verts, uvs, indices)


func _build_uv_ribbon_ring_mesh(r_in: float, r_out: float, y_flare: float, segs: int = 28) -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	for i: int in range(segs + 1):
		var u: float = float(i) / float(segs)
		var a: float = TAU * u
		var sa: float = sin(a)
		var ca: float = cos(a)
		verts.append(Vector3(sa * r_in, -y_flare * 0.5, ca * r_in))
		uvs.append(Vector2(u, 0.0))
		verts.append(Vector3(sa * r_out, y_flare * 0.5, ca * r_out))
		uvs.append(Vector2(u, 1.0))
		if i < segs:
			var b: int = i * 2
			indices.append(b)
			indices.append(b + 1)
			indices.append(b + 2)
			indices.append(b + 1)
			indices.append(b + 3)
			indices.append(b + 2)
	return _commit_uv_tri_mesh(verts, uvs, indices)


func _build_uv_beam_cylinder_mesh(r_bot: float, r_top: float, height: float, segs: int = 24) -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	var rows: int = 3
	for ri: int in range(rows + 1):
		var v: float = float(ri) / float(rows)
		var yv: float = v * height
		var rv: float = lerpf(r_bot, r_top, v)
		for i: int in range(segs + 1):
			var u: float = float(i) / float(segs)
			var a: float = TAU * u
			verts.append(Vector3(sin(a) * rv, yv, cos(a) * rv))
			uvs.append(Vector2(u, v))
	var stride: int = segs + 1
	for ri: int in range(rows):
		var r0: int = ri * stride
		var r1: int = (ri + 1) * stride
		for i: int in range(segs):
			indices.append(r0 + i)
			indices.append(r1 + i)
			indices.append(r0 + i + 1)
			indices.append(r0 + i + 1)
			indices.append(r1 + i)
			indices.append(r1 + i + 1)
	return _commit_uv_tri_mesh(verts, uvs, indices)


func _build_uv_dome_shield_mesh(arc_deg: float, radius: float, half_h: float, segs: int = 16) -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	var half_rad: float = deg_to_rad(arc_deg * 0.5)
	var v_steps: int = 4
	for vi: int in range(v_steps + 1):
		var v: float = float(vi) / float(v_steps)
		var y_norm: float = lerpf(-1.0, 1.0, v)
		var curve_r: float = radius * lerpf(0.92, 1.04, 1.0 - y_norm * y_norm)
		for i: int in range(segs + 1):
			var u: float = float(i) / float(segs)
			var a: float = lerpf(-half_rad, half_rad, u)
			var taper: float = 0.78 + 0.22 * sin(PI * u)
			verts.append(Vector3(sin(a) * curve_r, y_norm * half_h * taper, cos(a) * curve_r))
			uvs.append(Vector2(u, v))
	var stride: int = segs + 1
	for vi: int in range(v_steps):
		var r0: int = vi * stride
		var r1: int = (vi + 1) * stride
		for i: int in range(segs):
			indices.append(r0 + i)
			indices.append(r1 + i)
			indices.append(r0 + i + 1)
			indices.append(r0 + i + 1)
			indices.append(r1 + i)
			indices.append(r1 + i + 1)
	return _commit_uv_tri_mesh(verts, uvs, indices)


func _build_uv_lance_mesh(shaft_r: float, head_r: float, head_z: float, segs: int = 12) -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	var rings: Array[Array] = [
		[0.0, shaft_r * 0.35],
		[0.18, shaft_r],
		[head_z - 0.05, shaft_r * 0.82],
		[head_z, head_r],
		[1.0, 0.010],
	]
	for r_idx: int in range(rings.size()):
		var z_val: float = float(rings[r_idx][0])
		var rad: float = float(rings[r_idx][1])
		for i: int in range(segs + 1):
			var u: float = float(i) / float(segs)
			var a: float = TAU * u
			verts.append(Vector3(cos(a) * rad, sin(a) * rad, z_val))
			uvs.append(Vector2(u, z_val))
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
	return _commit_uv_tri_mesh(verts, uvs, indices)


func _build_uv_tether_ribbon_mesh(segs: int = 18, half_w: float = 0.13, arch_h: float = 0.62) -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	# Two crossed ribbon planes (+-40 deg) along z=0..1 with graceful catenary arch
	var angles_deg: Array[float] = [-40.0, 40.0]
	for ang_d: float in angles_deg:
		var base_v: int = verts.size()
		var ar: float = deg_to_rad(ang_d)
		var off_vec: Vector3 = Vector3(cos(ar) * half_w, sin(ar) * half_w, 0.0)
		for i: int in range(segs + 1):
			var u: float = float(i) / float(segs)
			var y_arc: float = sin(PI * u) * arch_h
			var w_taper: float = 0.65 + 0.35 * sin(PI * u)
			var center: Vector3 = Vector3(0.0, y_arc, u)
			verts.append(center - off_vec * w_taper)
			uvs.append(Vector2(u, 0.0))
			verts.append(center + off_vec * w_taper)
			uvs.append(Vector2(u, 1.0))
			if i < segs:
				var b: int = base_v + i * 2
				indices.append(b)
				indices.append(b + 1)
				indices.append(b + 2)
				indices.append(b + 1)
				indices.append(b + 3)
				indices.append(b + 2)
	return _commit_uv_tri_mesh(verts, uvs, indices)


func _build_uv_cross_star_mesh(arm_len: float = 1.45, arm_w: float = 0.085) -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	var dirs: Array[Array] = [
		[Vector3(1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0)],
		[Vector3(0.0, 1.0, 0.0), Vector3(1.0, 0.0, 0.0)],
		[Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, 1.0)],
		[Vector3(0.0, 0.0, 1.0), Vector3(1.0, 0.0, 0.0)],
		[Vector3(0.707, 0.707, 0.0), Vector3(-0.707, 0.707, 0.0)],
		[Vector3(-0.707, 0.707, 0.0), Vector3(0.707, 0.707, 0.0)],
	]
	for i_d: int in range(dirs.size()):
		var pair: Array = dirs[i_d]
		var len_mul: float = 0.62 if i_d >= 4 else 1.0
		var ax: Vector3 = (pair[0] as Vector3) * (arm_len * len_mul)
		var px: Vector3 = (pair[1] as Vector3) * (arm_w * (0.78 if i_d >= 4 else 1.0))
		var b: int = verts.size()
		verts.append(-ax)
		uvs.append(Vector2(0.0, 0.5))
		verts.append(-px)
		uvs.append(Vector2(0.5, 0.0))
		verts.append(ax)
		uvs.append(Vector2(1.0, 0.5))
		verts.append(px)
		uvs.append(Vector2(0.5, 1.0))
		indices.append(b)
		indices.append(b + 1)
		indices.append(b + 2)
		indices.append(b)
		indices.append(b + 2)
		indices.append(b + 3)
	return _commit_uv_tri_mesh(verts, uvs, indices)


func _build_uv_spiral_ribbons_mesh(segs: int = 24, turns: float = 2.2, half_w: float = 0.05) -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	for h_idx: int in range(2):
		var phase_off: float = float(h_idx) * PI
		var base_v: int = verts.size()
		for i: int in range(segs + 1):
			var u: float = float(i) / float(segs)
			var ang: float = u * TAU * turns + phase_off
			var rad: float = lerpf(0.24, 0.06, u)
			var c: Vector3 = Vector3(cos(ang) * rad, sin(ang) * rad, u)
			var tan_out: Vector3 = Vector3(cos(ang), sin(ang), 0.0) * half_w
			verts.append(c - tan_out)
			uvs.append(Vector2(u, 0.0))
			verts.append(c + tan_out)
			uvs.append(Vector2(u, 1.0))
			if i < segs:
				var b: int = base_v + i * 2
				indices.append(b)
				indices.append(b + 1)
				indices.append(b + 2)
				indices.append(b + 1)
				indices.append(b + 3)
				indices.append(b + 2)
	return _commit_uv_tri_mesh(verts, uvs, indices)


func _build_uv_prayer_ribbons_mesh(segs: int = 24, radius: float = 0.86, height: float = 2.80, half_w: float = 0.125) -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	# 3 luminous ascending golden-white light ribbons rising to 2.8m around caster
	for h_idx: int in range(3):
		var base_ang: float = TAU * float(h_idx) / 3.0
		var base_v: int = verts.size()
		for i: int in range(segs + 1):
			var u: float = float(i) / float(segs)
			var ang: float = base_ang + u * 2.4
			var r_cur: float = radius * lerpf(1.0, 0.68, u)
			var c: Vector3 = Vector3(cos(ang) * r_cur, u * height, sin(ang) * r_cur)
			var rib_dir: Vector3 = Vector3(cos(ang) * 0.45 - sin(ang) * 0.89, 0.0, sin(ang) * 0.45 + cos(ang) * 0.89)
			var tan_dir: Vector3 = rib_dir * half_w * sin(PI * clampf(u * 0.90 + 0.05, 0.05, 0.95))
			verts.append(c - tan_dir)
			uvs.append(Vector2(u, 0.0))
			verts.append(c + tan_dir)
			uvs.append(Vector2(u, 1.0))
			if i < segs:
				var b: int = base_v + i * 2
				indices.append(b)
				indices.append(b + 1)
				indices.append(b + 2)
				indices.append(b + 1)
				indices.append(b + 3)
				indices.append(b + 2)
	return _commit_uv_tri_mesh(verts, uvs, indices)


func _build_particle_textures() -> void:
	if not _particle_textures.is_empty():
		return
	var sz: int = 64
	var half: float = float(sz - 1) * 0.5

	# 1. Soft radial spark orb
	var img_spark: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	# 2. Airy teardrop/diamond petal ember
	var img_petal: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	# 3. Soft warm dust cloud puff
	var img_dust: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	# 4. Crisp 4-point star flare
	var img_star: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)

	for y: int in range(sz):
		for x: int in range(sz):
			var dx: float = (float(x) - half) / half
			var dy: float = (float(y) - half) / half
			var r: float = sqrt(dx * dx + dy * dy)

			# Spark: crisp elongated radiant ember streak aligned along flight vector
			var sp_a: float = clampf(exp(-dx * dx * 12.0) * exp(-dy * dy * 2.4) * (1.0 - smoothstep(0.68, 1.0, r)), 0.0, 1.0)
			img_spark.set_pixel(x, y, Color(1.0, 0.98, 0.92, sp_a))

			# Petal: slender diagonal leaf/ember silhouette with luminous vein
			var rx: float = (dx * 0.72 + dy * 0.69)
			var ry: float = (-dx * 0.69 + dy * 0.72)
			var pr: float = sqrt((rx * 1.15) * (rx * 1.15) + (ry * 2.15) * (ry * 2.15))
			var pt_a: float = clampf(1.0 - smoothstep(0.18, 0.92, pr), 0.0, 1.0)
			img_petal.set_pixel(x, y, Color(1.0, 1.0, 1.0, pt_a * pt_a))

			# Dust: soft irregular puffy cloud
			var wobble: float = 0.08 * sin(atan2(dy, dx) * 3.0)
			var du_a: float = clampf(1.0 - smoothstep(0.15, 0.88 + wobble, r), 0.0, 1.0)
			img_dust.set_pixel(x, y, Color(1.0, 0.97, 0.92, pow(du_a, 1.55) * 0.72))

			# Star: sharp 4-point cross ray + warm core
			var ax: float = absf(dx)
			var ay: float = absf(dy)
			var ray_h: float = exp(-ay * 10.5) * exp(-ax * 2.1)
			var ray_v: float = exp(-ax * 10.5) * exp(-ay * 2.1)
			var core_s: float = exp(-r * r * 7.5)
			var st_a: float = clampf((ray_h + ray_v + core_s * 0.85) * (1.0 - smoothstep(0.75, 1.0, r)), 0.0, 1.0)
			img_star.set_pixel(x, y, Color(1.0, 0.98, 0.90, st_a))

	_particle_textures["spark"] = ImageTexture.create_from_image(img_spark)
	_particle_textures["petal"] = ImageTexture.create_from_image(img_petal)
	_particle_textures["dust"] = ImageTexture.create_from_image(img_dust)
	_particle_textures["star"] = ImageTexture.create_from_image(img_star)


func _build_particle_emitter(ptype: String, slot_idx: int) -> GPUParticles3D:
	var gp: GPUParticles3D = GPUParticles3D.new()
	gp.name = "R36Particles_%s_%d" % [ptype, slot_idx]
	gp.emitting = false
	gp.one_shot = true
	gp.fixed_fps = 60
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gp.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	gp.visibility_aabb = AABB(Vector3(-5.0, -2.5, -5.0), Vector3(10.0, 8.0, 10.0))

	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.angle_min = -180.0
	pm.angle_max = 180.0

	var curve: Curve = Curve.new()
	curve.add_point(Vector2(0.0, 0.45))
	curve.add_point(Vector2(0.18, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	var curve_tex: CurveTexture = CurveTexture.new()
	curve_tex.curve = curve
	pm.scale_curve = curve_tex

	var grad: Gradient = Gradient.new()
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 0.0),
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.85),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.12, 0.60, 1.0])
	var grad_tex: GradientTexture1D = GradientTexture1D.new()
	grad_tex.gradient = grad
	pm.color_ramp = grad_tex

	var quad: QuadMesh = QuadMesh.new()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	mat.albedo_texture = _particle_textures.get(ptype, null) as Texture2D

	match ptype:
		"spark":
			gp.amount = 28
			gp.lifetime = 0.44
			gp.explosiveness = 0.95
			pm.particle_flag_align_y = true
			pm.spread = 125.0
			pm.initial_velocity_min = 4.6
			pm.initial_velocity_max = 8.8
			pm.gravity = Vector3(0.0, -9.8, 0.0)
			pm.damping_min = 1.8
			pm.damping_max = 3.6
			pm.scale_min = 0.95
			pm.scale_max = 1.65
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			pm.emission_sphere_radius = 0.22
			quad.size = Vector2(0.22, 0.64)
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			mat.render_priority = 7
		"petal":
			gp.amount = 28
			gp.lifetime = 0.68
			gp.explosiveness = 0.72
			pm.spread = 88.0
			pm.initial_velocity_min = 2.0
			pm.initial_velocity_max = 4.6
			pm.gravity = Vector3(0.0, 0.65, 0.0)
			pm.damping_min = 1.2
			pm.damping_max = 2.5
			pm.angular_velocity_min = -180.0
			pm.angular_velocity_max = 180.0
			pm.tangential_accel_min = 3.2
			pm.tangential_accel_max = 6.0
			pm.scale_min = 0.70
			pm.scale_max = 1.35
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
			pm.emission_ring_axis = Vector3.UP
			pm.emission_ring_radius = 1.35
			pm.emission_ring_inner_radius = 0.45
			pm.emission_ring_height = 0.35
			quad.size = Vector2(0.32, 0.32)
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			mat.render_priority = 6
		"dust":
			gp.amount = 18
			gp.lifetime = 0.56
			gp.explosiveness = 0.88
			pm.direction = Vector3(0.0, 0.35, 0.0)
			pm.spread = 155.0
			pm.initial_velocity_min = 1.6
			pm.initial_velocity_max = 3.6
			pm.gravity = Vector3(0.0, -1.2, 0.0)
			pm.damping_min = 3.2
			pm.damping_max = 5.0
			pm.scale_min = 0.85
			pm.scale_max = 1.55
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
			pm.emission_ring_axis = Vector3.UP
			pm.emission_ring_radius = 0.75
			pm.emission_ring_inner_radius = 0.25
			pm.emission_ring_height = 0.14
			quad.size = Vector2(0.54, 0.54)
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
			mat.render_priority = 3
		"star":
			gp.amount = 22
			gp.lifetime = 0.62
			gp.explosiveness = 0.92
			pm.spread = 135.0
			pm.initial_velocity_min = 2.8
			pm.initial_velocity_max = 6.2
			pm.gravity = Vector3(0.0, -3.4, 0.0)
			pm.damping_min = 1.8
			pm.damping_max = 3.2
			pm.angular_velocity_min = -140.0
			pm.angular_velocity_max = 140.0
			pm.scale_min = 0.75
			pm.scale_max = 1.45
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			pm.emission_sphere_radius = 0.32
			quad.size = Vector2(0.42, 0.42)
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			mat.render_priority = 7

	quad.material = mat
	gp.process_material = pm
	gp.draw_pass_1 = quad
	_total_materials += 1
	_total_pooled_nodes += 1
	add_child(gp)
	return gp


func _build_all_pools() -> void:
	_total_pooled_nodes = 0
	_total_mesh_instances = 0
	_total_materials = 0
	_custom_shader_material_count = 0

	_load_r36_shaders_and_assets()
	_build_particle_textures()

	# Prebuild continuous-UV geometry
	_uv_ground_quad = PlaneMesh.new()
	_uv_ground_quad.size = Vector2(2.0, 2.0)

	_uv_slash_narrow = _build_uv_crescent_slash_mesh(104.0, 0.72, 1.04, 0.90, 0.06, 22)
	_uv_slash_med = _build_uv_crescent_slash_mesh(148.0, 0.70, 1.05, 0.90, 0.08, 28)
	_uv_slash_wide = _build_uv_crescent_slash_mesh(210.0, 0.68, 1.06, 0.90, 0.10, 32)
	_uv_vortex_funnel = _build_uv_vortex_funnel_mesh(28)
	_uv_ribbon_ring = _build_uv_ribbon_ring_mesh(0.84, 1.10, 0.22, 28)
	_uv_beam_cyl = _build_uv_beam_cylinder_mesh(0.72, 0.94, 2.10, 24)
	_uv_dome_shield = _build_uv_dome_shield_mesh(112.0, 0.78, 0.34, 16)
	_uv_hex_barrier = _build_uv_beam_cylinder_mesh(0.95, 1.06, 1.48, 6)
	_uv_lance_beam = _build_uv_lance_mesh(0.15, 0.28, 0.78, 12)
	_uv_tether_ribbon = _build_uv_tether_ribbon_mesh(18, 0.045, 0.34)
	_uv_parry_cross_star = _build_uv_cross_star_mesh(1.45, 0.085)
	_uv_spiral_ribbons = _build_uv_spiral_ribbons_mesh(24, 2.2, 0.052)
	_uv_prayer_ribbons = _build_uv_prayer_ribbons_mesh(24, 0.86, 2.80, 0.125)

	# 1. Minimalist Target Corner-Bracket Ring (vivid gold-amber brackets, ground >= 85% visible)
	_target_ring_root = _make_pool_root("TargetLockRing")
	_target_quad_mat = _make_vfx_shader_mat(_sh_ground, 3) as ShaderMaterial
	if _target_quad_mat != null:
		_target_quad_mat.set_shader_parameter("mode", 0)
		_target_quad_mat.set_shader_parameter("opacity", 0.85)
		_target_quad_mat.set_shader_parameter("edge_color", Color(1.0, 0.68, 0.18, 1.0))
		_target_quad_mat.set_shader_parameter("core_color", Color(1.0, 0.92, 0.44, 1.0))
	var target_mi: MeshInstance3D = _make_mesh_inst(_uv_ground_quad, _target_quad_mat, "TargetBracketQuad")
	_target_ring_root.add_child(target_mi)
	_target_ring_root.visible = false

	# 2. Aggro Holder Whisper Ring + Light-Silk Arched Tether Ribbon
	_aggro_ring_root = _make_pool_root("AggroHolderRing")
	_aggro_quad_mat = _make_vfx_shader_mat(_sh_ground, 3) as ShaderMaterial
	if _aggro_quad_mat != null:
		_aggro_quad_mat.set_shader_parameter("mode", 1)
		_aggro_quad_mat.set_shader_parameter("opacity", 0.54)
		_aggro_quad_mat.set_shader_parameter("edge_color", Color(0.88, 0.22, 0.16, 1.0))
		_aggro_quad_mat.set_shader_parameter("core_color", Color(1.0, 0.78, 0.34, 1.0))
	_aggro_ring_inner = _make_mesh_inst(_uv_ground_quad, _aggro_quad_mat, "AggroWhisperQuad")
	_aggro_ring_root.add_child(_aggro_ring_inner)
	_aggro_ring_root.visible = false

	_tether_stream_mat = _make_vfx_shader_mat(_sh_tether, 4) as ShaderMaterial
	if _tether_stream_mat != null:
		_tether_stream_mat.set_shader_parameter("base_color", Color(0.95, 0.28, 0.14, 1.0))
		_tether_stream_mat.set_shader_parameter("core_color", Color(1.0, 0.88, 0.48, 1.0))
		_tether_stream_mat.set_shader_parameter("opacity", 0.78)
		_tether_stream_mat.set_shader_parameter("intensity", 2.15)
	_aggro_tether_mesh = _make_mesh_inst(_uv_tether_ribbon, _tether_stream_mat, "AggroLightSilkTether")
	add_child(_aggro_tether_mesh)
	_aggro_tether_mesh.visible = false

	# 3. Translucent Crimson-Amber Boss Telegraph Rune
	_telegraph_root = _make_pool_root("EnemyTelegraphRing")
	_telegraph_quad_mat = _make_vfx_shader_mat(_sh_ground, 3) as ShaderMaterial
	if _telegraph_quad_mat != null:
		_telegraph_quad_mat.set_shader_parameter("mode", 2)
		_telegraph_quad_mat.set_shader_parameter("opacity", 0.82)
		_telegraph_quad_mat.set_shader_parameter("edge_color", Color(0.94, 0.18, 0.12, 1.0))
		_telegraph_quad_mat.set_shader_parameter("core_color", Color(1.0, 0.84, 0.38, 1.0))
	_telegraph_border_mesh = _make_mesh_inst(_uv_ground_quad, _telegraph_quad_mat, "TelegraphRuneQuad")
	_telegraph_root.add_child(_telegraph_border_mesh)
	_telegraph_root.visible = false

	# 4. Enemy Guard Stance (Amber-Gold Energy Barrier + Ground Arcane Circle)
	_enemy_guard_root = _make_pool_root("EnemyGuardStance")
	_guard_barrier_mat = _make_vfx_shader_mat(_sh_nova, 5) as ShaderMaterial
	if _guard_barrier_mat != null:
		_guard_barrier_mat.set_shader_parameter("elem_style", 2)
		_guard_barrier_mat.set_shader_parameter("base_color", Color(0.90, 0.56, 0.14, 1.0))
		_guard_barrier_mat.set_shader_parameter("core_color", Color(1.0, 0.92, 0.48, 1.0))
		_guard_barrier_mat.set_shader_parameter("progress", 0.25)
		_guard_barrier_mat.set_shader_parameter("opacity", 0.74)
		_guard_barrier_mat.set_shader_parameter("intensity", 1.75)
	_guard_ground_mat = _make_vfx_shader_mat(_sh_ground, 3) as ShaderMaterial
	if _guard_ground_mat != null:
		_guard_ground_mat.set_shader_parameter("mode", 4)
		_guard_ground_mat.set_shader_parameter("opacity", 0.62)
		_guard_ground_mat.set_shader_parameter("edge_color", Color(0.92, 0.56, 0.12, 1.0))
		_guard_ground_mat.set_shader_parameter("core_color", Color(1.0, 0.92, 0.46, 1.0))
	_enemy_guard_root.add_child(_make_mesh_inst(_uv_hex_barrier, _guard_barrier_mat, "GuardEnergyBarrier"))
	var gg_mi: MeshInstance3D = _make_mesh_inst(_uv_ground_quad, _guard_ground_mat, "GuardGroundCircle")
	gg_mi.position = Vector3(0.0, 0.04, 0.0)
	_enemy_guard_root.add_child(gg_mi)
	_enemy_guard_root.visible = false

	# 5. Enemy Normal Windup Warning (Subtle Arcane Circle + Overhead Shrinking Halo)
	_enemy_windup_root = _make_pool_root("EnemyNormalWindup")
	_windup_ground_mat = _make_vfx_shader_mat(_sh_ground, 3) as ShaderMaterial
	if _windup_ground_mat != null:
		_windup_ground_mat.set_shader_parameter("mode", 4)
		_windup_ground_mat.set_shader_parameter("opacity", 0.56)
		_windup_ground_mat.set_shader_parameter("edge_color", Color(0.92, 0.20, 0.14, 1.0))
		_windup_ground_mat.set_shader_parameter("core_color", Color(1.0, 0.80, 0.30, 1.0))
	var wg_mi: MeshInstance3D = _make_mesh_inst(_uv_ground_quad, _windup_ground_mat, "WindupGroundCircle")
	wg_mi.position = Vector3(0.0, 0.038, 0.0)
	_enemy_windup_root.add_child(wg_mi)

	_windup_halo_mat = _make_vfx_shader_mat(_sh_nova, 6) as ShaderMaterial
	if _windup_halo_mat != null:
		_windup_halo_mat.set_shader_parameter("elem_style", 1)
		_windup_halo_mat.set_shader_parameter("base_color", Color(0.95, 0.24, 0.14, 1.0))
		_windup_halo_mat.set_shader_parameter("core_color", Color(1.0, 0.90, 0.42, 1.0))
		_windup_halo_mat.set_shader_parameter("progress", 0.22)
		_windup_halo_mat.set_shader_parameter("opacity", 0.82)
	_windup_halo_mi = _make_mesh_inst(_uv_ribbon_ring, _windup_halo_mat, "WindupOverheadHalo")
	_windup_halo_mi.position = Vector3(0.0, 1.55, 0.0)
	_enemy_windup_root.add_child(_windup_halo_mi)
	_enemy_windup_root.visible = false

	# 6. Pooled Hit Bursts (Crisp Impact Cross-Star Flash — ZERO closed floor rings!)
	for i: int in range(BURST_POOL_SIZE):
		var root_b: Node3D = _make_pool_root("HitBurst_%d" % i)
		root_b.visible = false
		var mat_halo: ShaderMaterial = _make_vfx_shader_mat(_sh_nova, 6) as ShaderMaterial
		if mat_halo != null:
			mat_halo.set_shader_parameter("u_edge_softness", 0.26)
			mat_halo.set_shader_parameter("edge_softness", 0.36)
		var star_mi: MeshInstance3D = _make_mesh_inst(_uv_parry_cross_star, mat_halo, "BurstCrossStar")
		star_mi.rotation_degrees = Vector3(14.0, float(i * 41), 18.0)
		root_b.add_child(star_mi)
		_burst_pool.append({
			"node": root_b,
			"star_mi": star_mi,
			"mat_halo": mat_halo,
			"color": Color.WHITE,
			"scale": 1.0,
			"spin_sign": 1.0 if (i % 2 == 0) else -1.0,
			"age": 0.0,
			"duration": 0.34,
			"active": false,
		})

	# 7. Pooled Wind-Cancel Arcane Circles + Swirling Vortex Ribbons
	for i: int in range(CANCEL_RING_POOL_SIZE):
		var root_c: Node3D = _make_pool_root("WindCancel_%d" % i)
		root_c.visible = false
		var mat_cg: ShaderMaterial = _make_vfx_shader_mat(_sh_ground, 4) as ShaderMaterial
		if mat_cg != null:
			mat_cg.set_shader_parameter("mode", 4)
		var mat_cr: ShaderMaterial = _make_vfx_shader_mat(_sh_nova, 5) as ShaderMaterial
		if mat_cr != null:
			mat_cr.set_shader_parameter("elem_style", 0)
		var g_mi: MeshInstance3D = _make_mesh_inst(_uv_ground_quad, mat_cg, "CancelArcaneQuad")
		g_mi.position = Vector3(0.0, -0.22, 0.0)
		var rib_mi: MeshInstance3D = _make_mesh_inst(_uv_ribbon_ring, mat_cr, "CancelSwirlRibbon")
		var vort_mi: MeshInstance3D = _make_mesh_inst(_uv_vortex_funnel, mat_cr, "CancelVortex")
		vort_mi.position = Vector3(0.0, -0.22, 0.0)
		root_c.add_child(g_mi)
		root_c.add_child(rib_mi)
		root_c.add_child(vort_mi)
		_cancel_pool.append({
			"node": root_c,
			"g_mi": g_mi,
			"rib_mi": rib_mi,
			"vort_mi": vort_mi,
			"mat_cg": mat_cg,
			"mat_cr": mat_cr,
			"base_y": 0.0,
			"age": 0.0,
			"duration": 0.48,
			"active": false,
		})

	# 8. Pooled Golden-Cyan Prayer Mandala + 3 Slender Ascending Light Ribbons
	for i: int in range(HEAL_POOL_SIZE):
		var root_h: Node3D = _make_pool_root("HealPulse_%d" % i)
		root_h.visible = false
		var mat_hg: ShaderMaterial = _make_vfx_shader_mat(_sh_ground, 3) as ShaderMaterial
		if mat_hg != null:
			mat_hg.set_shader_parameter("mode", 4)
		var mat_hb: ShaderMaterial = _make_vfx_shader_mat(_sh_tether, 5) as ShaderMaterial
		var g_mi: MeshInstance3D = _make_mesh_inst(_uv_ground_quad, mat_hg, "HealArcaneQuad")
		g_mi.position = Vector3(0.0, 0.032, 0.0)
		var ribbon_mi: MeshInstance3D = _make_mesh_inst(_uv_prayer_ribbons, mat_hb, "HealLightRibbons")
		root_h.add_child(g_mi)
		root_h.add_child(ribbon_mi)
		_heal_pool.append({
			"node": root_h,
			"g_mi": g_mi,
			"ribbon_mi": ribbon_mi,
			"mat_hg": mat_hg,
			"mat_hb": mat_hb,
			"age": 0.0,
			"duration": 0.65,
			"active": false,
		})

	# 9. Pooled Sweeping Crescent Slash Trails (`r36_vfx_slash_arc.gdshader`)
	for i: int in range(SLASH_POOL_SIZE):
		var root_s: Node3D = _make_pool_root("SlashArc_%d" % i)
		root_s.visible = false
		var mat_main: ShaderMaterial = _make_vfx_shader_mat(_sh_slash, 6) as ShaderMaterial
		var mat_sub: ShaderMaterial = _make_vfx_shader_mat(_sh_slash, 5) as ShaderMaterial
		var main_pivot: Node3D = _make_pool_root("MainSwing", root_s)
		var main_mi: MeshInstance3D = _make_mesh_inst(_uv_slash_med, mat_main, "MainSlashTrail")
		main_pivot.add_child(main_mi)
		var sub_pivot: Node3D = _make_pool_root("SubSwing", root_s)
		var sub_mi: MeshInstance3D = _make_mesh_inst(_uv_slash_narrow, mat_sub, "SubSlashTrail")
		sub_pivot.add_child(sub_mi)
		_slash_pool.append({
			"node": root_s,
			"main_pivot": main_pivot,
			"main_mi": main_mi,
			"sub_pivot": sub_pivot,
			"sub_mi": sub_mi,
			"mat_main": mat_main,
			"mat_sub": mat_sub,
			"color": Color.WHITE,
			"radius": 2.4,
			"heavy": false,
			"swing_sign": 1.0,
			"base_yaw": 0.0,
			"age": 0.0,
			"duration": 0.42,
			"active": false,
		})

	# 10. Pooled Pierce Wind-Arrow Beams + Twin Helical Spiral Air Ribbons
	for i: int in range(PIERCE_POOL_SIZE):
		var root_p: Node3D = _make_pool_root("PierceLance_%d" % i)
		root_p.visible = false
		var mat_lance: ShaderMaterial = _make_vfx_shader_mat(_sh_nova, 6) as ShaderMaterial
		var mat_spiral: ShaderMaterial = _make_vfx_shader_mat(_sh_tether, 5) as ShaderMaterial
		var beam_mi: MeshInstance3D = _make_mesh_inst(_uv_lance_beam, mat_lance, "PierceShaft")
		var spiral_mi: MeshInstance3D = _make_mesh_inst(_uv_spiral_ribbons, mat_spiral, "PierceSpiralRibbons")
		root_p.add_child(beam_mi)
		root_p.add_child(spiral_mi)
		_pierce_pool.append({
			"node": root_p,
			"beam_mi": beam_mi,
			"spiral_mi": spiral_mi,
			"mat_lance": mat_lance,
			"mat_spiral": mat_spiral,
			"color": Color.WHITE,
			"beam_len": 3.0,
			"width": 1.0,
			"is_auto": false,
			"age": 0.0,
			"duration": 0.44,
			"active": false,
		})

	# 11. Pooled Elemental Swirling Vortex Novas (`r36_vfx_energy_nova.gdshader` + `r36_vfx_ground_rune.gdshader`)
	for i: int in range(NOVA_POOL_SIZE):
		var root_n: Node3D = _make_pool_root("AoeNova_%d" % i)
		root_n.visible = false
		var mat_ng: ShaderMaterial = _make_vfx_shader_mat(_sh_ground, 3) as ShaderMaterial
		if mat_ng != null:
			mat_ng.set_shader_parameter("mode", 4)
		var mat_vortex: ShaderMaterial = _make_vfx_shader_mat(_sh_nova, 5) as ShaderMaterial
		var mat_halo: ShaderMaterial = _make_vfx_shader_mat(_sh_nova, 6) as ShaderMaterial
		var mat_prayer: ShaderMaterial = _make_vfx_shader_mat(_sh_tether, 6) as ShaderMaterial
		var g_mi: MeshInstance3D = _make_mesh_inst(_uv_ground_quad, mat_ng, "NovaArcaneGround")
		g_mi.position = Vector3(0.0, 0.025, 0.0)
		var vortex_mi: MeshInstance3D = _make_mesh_inst(_uv_vortex_funnel, mat_vortex, "NovaVortexFunnel")
		var halo_a_mi: MeshInstance3D = _make_mesh_inst(_uv_ribbon_ring, mat_halo, "NovaSwirlRibbonA")
		var halo_b_mi: MeshInstance3D = _make_mesh_inst(_uv_ribbon_ring, mat_halo, "NovaSwirlRibbonB")
		var prayer_mi: MeshInstance3D = _make_mesh_inst(_uv_prayer_ribbons, mat_prayer, "NovaHolyRibbons")
		prayer_mi.visible = false
		root_n.add_child(g_mi)
		root_n.add_child(vortex_mi)
		root_n.add_child(halo_a_mi)
		root_n.add_child(halo_b_mi)
		root_n.add_child(prayer_mi)
		_nova_pool.append({
			"node": root_n,
			"g_mi": g_mi,
			"vortex_mi": vortex_mi,
			"halo_a_mi": halo_a_mi,
			"halo_b_mi": halo_b_mi,
			"prayer_mi": prayer_mi,
			"mat_ng": mat_ng,
			"mat_vortex": mat_vortex,
			"mat_halo": mat_halo,
			"mat_prayer": mat_prayer,
			"style": "wind",
			"elem_id": 0,
			"color": Color.WHITE,
			"accent": Color.WHITE,
			"radius": 3.0,
			"age": 0.0,
			"duration": 0.62,
			"active": false,
		})

	# 12. Pooled Taunt Bastions (Hex Energy Wall + Expanding Warcry Circle)
	for i: int in range(TAUNT_POOL_SIZE):
		var root_t: Node3D = _make_pool_root("TauntBastion_%d" % i)
		root_t.visible = false
		var mat_tb: ShaderMaterial = _make_vfx_shader_mat(_sh_nova, 5) as ShaderMaterial
		if mat_tb != null:
			mat_tb.set_shader_parameter("elem_style", 2)
		var mat_tg: ShaderMaterial = _make_vfx_shader_mat(_sh_ground, 3) as ShaderMaterial
		if mat_tg != null:
			mat_tg.set_shader_parameter("mode", 4)
		var bastion_mi: MeshInstance3D = _make_mesh_inst(_uv_hex_barrier, mat_tb, "TauntHexWall")
		var wave_mi: MeshInstance3D = _make_mesh_inst(_uv_ground_quad, mat_tg, "TauntWarcryCircle")
		wave_mi.position = Vector3(0.0, 0.03, 0.0)
		var ring_mi: MeshInstance3D = _make_mesh_inst(_uv_ribbon_ring, mat_tb, "TauntUpperHalo")
		ring_mi.position = Vector3(0.0, 1.35, 0.0)
		root_t.add_child(bastion_mi)
		root_t.add_child(wave_mi)
		root_t.add_child(ring_mi)
		_taunt_pool.append({
			"node": root_t,
			"bastion_mi": bastion_mi,
			"wave_mi": wave_mi,
			"ring_mi": ring_mi,
			"mat_tb": mat_tb,
			"mat_tg": mat_tg,
			"color": Color.WHITE,
			"radius": 3.6,
			"age": 0.0,
			"duration": 0.62,
			"active": false,
		})

	# 13. Pooled Buff Auras (Swirling Ascending Ribbon Vortex + Arcane Circle)
	for i: int in range(BUFF_POOL_SIZE):
		var root_bf: Node3D = _make_pool_root("BuffAura_%d" % i)
		root_bf.visible = false
		var mat_bv: ShaderMaterial = _make_vfx_shader_mat(_sh_nova, 5) as ShaderMaterial
		if mat_bv != null:
			mat_bv.set_shader_parameter("elem_style", 3)
		var mat_bg: ShaderMaterial = _make_vfx_shader_mat(_sh_ground, 3) as ShaderMaterial
		if mat_bg != null:
			mat_bg.set_shader_parameter("mode", 4)
		var g_mi: MeshInstance3D = _make_mesh_inst(_uv_ground_quad, mat_bg, "BuffGroundCircle")
		g_mi.position = Vector3(0.0, 0.025, 0.0)
		var vort_mi: MeshInstance3D = _make_mesh_inst(_uv_vortex_funnel, mat_bv, "BuffVortex")
		var halo_mi: MeshInstance3D = _make_mesh_inst(_uv_ribbon_ring, mat_bv, "BuffRisingHalo")
		root_bf.add_child(g_mi)
		root_bf.add_child(vort_mi)
		root_bf.add_child(halo_mi)
		_buff_pool.append({
			"node": root_bf,
			"g_mi": g_mi,
			"vort_mi": vort_mi,
			"halo_mi": halo_mi,
			"mat_bv": mat_bv,
			"mat_bg": mat_bg,
			"color": Color.WHITE,
			"age": 0.0,
			"duration": 0.60,
			"active": false,
		})

	# 14. Pooled Guard Buckler Shields & Vivid Amber-Gold Cross-Star Parry Flashes
	for i: int in range(GUARD_POOL_SIZE):
		var root_g: Node3D = _make_pool_root("GuardShield_%d" % i)
		root_g.visible = false
		var mat_sd: ShaderMaterial = _make_vfx_shader_mat(_sh_nova, 6) as ShaderMaterial
		if mat_sd != null:
			mat_sd.set_shader_parameter("elem_style", 3)
		var mat_ps: ShaderMaterial = _make_vfx_shader_mat(_sh_tether, 7) as ShaderMaterial
		var mat_pg: ShaderMaterial = _make_vfx_shader_mat(_sh_ground, 4) as ShaderMaterial
		if mat_pg != null:
			mat_pg.set_shader_parameter("mode", 4)
		var shield_mi: MeshInstance3D = _make_mesh_inst(_uv_dome_shield, mat_sd, "GuardEnergyDome")
		shield_mi.position = Vector3(0.0, 0.86, 0.18)
		var parry_star_mi: MeshInstance3D = _make_mesh_inst(_uv_parry_cross_star, mat_ps, "ParryCrossStar")
		parry_star_mi.position = Vector3(0.0, 0.95, 0.42)
		var parry_ground_mi: MeshInstance3D = _make_mesh_inst(_uv_ground_quad, mat_pg, "ParryGroundArcane")
		parry_ground_mi.position = Vector3(0.0, 0.04, 0.0)
		parry_ground_mi.visible = false
		root_g.add_child(shield_mi)
		root_g.add_child(parry_star_mi)
		root_g.add_child(parry_ground_mi)
		_guard_pool.append({
			"node": root_g,
			"shield_mi": shield_mi,
			"parry_star_mi": parry_star_mi,
			"parry_ground_mi": parry_ground_mi,
			"mat_sd": mat_sd,
			"mat_ps": mat_ps,
			"mat_pg": mat_pg,
			"is_parry": false,
			"age": 0.0,
			"duration": 0.50,
			"active": false,
		})

	# 15. Pooled Ground Impact Scorch Decals (Size 6)
	for i: int in range(SCORCH_POOL_SIZE):
		var mat_sc: ShaderMaterial = _make_vfx_shader_mat(_sh_ground, 4) as ShaderMaterial
		if mat_sc != null:
			mat_sc.set_shader_parameter("mode", 3)
			mat_sc.set_shader_parameter("opacity", 0.96)
			if _scorch_decal_tex != null:
				mat_sc.set_shader_parameter("decal_tex", _scorch_decal_tex)
				mat_sc.set_shader_parameter("use_decal_tex", true)
			else:
				mat_sc.set_shader_parameter("use_decal_tex", false)
		var sc_mi: MeshInstance3D = _make_mesh_inst(_uv_ground_quad, mat_sc, "GroundScorch_%d" % i)
		sc_mi.visible = false
		add_child(sc_mi)
		_scorch_pool.append({
			"node": sc_mi,
			"mat": mat_sc,
			"color": Color(0.18, 0.12, 0.08),
			"core_color": Color(1.0, 0.52, 0.18),
			"radius": 2.4,
			"age": 0.0,
			"duration": 4.5,
			"active": false,
		})

	# 16. 3 Pooled Dynamic Transient Battle OmniLight3Ds (shadow_enabled = false)
	for i: int in range(LIGHT_POOL_SIZE):
		var lt: OmniLight3D = OmniLight3D.new()
		lt.name = "BattleDynLight_%d" % i
		lt.shadow_enabled = false
		lt.omni_range = 8.0
		lt.omni_attenuation = 1.45
		lt.light_energy = 0.0
		lt.visible = false
		_total_pooled_nodes += 1
		add_child(lt)
		_light_pool.append({
			"light": lt,
			"peak_energy": 2.5,
			"age": 0.0,
			"duration": 0.35,
			"active": false,
		})

	# 17. Pooled Real GPUParticles3D Bursts (4 distinct types x 2 slots = 8 emitters)
	for ptype: String in ["spark", "petal", "dust", "star"]:
		for slot_i: int in range(PARTICLE_SLOTS_PER_TYPE):
			var gp: GPUParticles3D = _build_particle_emitter(ptype, slot_i)
			_gpu_particle_pool.append({
				"type": ptype,
				"node": gp,
				"pm": gp.process_material as ParticleProcessMaterial,
				"age": 0.0,
				"duration": gp.lifetime + 0.15,
				"active": false,
			})


func prewarm_gpu_particles_frame0(anchor_pos: Vector3) -> void:
	_ensure_init()
	for entry: Dictionary in _gpu_particle_pool:
		var gp: GPUParticles3D = entry["node"] as GPUParticles3D
		if gp != null and is_instance_valid(gp):
			_set_vfx_pos(gp, anchor_pos + Vector3(0.0, -4.0, 0.0))
			gp.scale = Vector3.ONE * 0.05
			gp.emitting = true


func set_cinema_clean_ground(active: bool) -> void:
	_ensure_init()
	_cinema_clean_ground = active
	if active:
		for n: Node3D in [_target_ring_root, _aggro_ring_root, _aggro_tether_mesh, _telegraph_root, _enemy_windup_root]:
			if n != null:
				n.visible = false


func spawn_battle_light(world_pos: Vector3, col: Color, peak_energy: float = 2.6, range_m: float = 8.2, duration: float = 0.38) -> void:
	_ensure_init()
	if _light_pool.is_empty():
		return
	var chosen_idx: int = -1
	for i: int in range(_light_pool.size()):
		if not bool(_light_pool[i]["active"]):
			chosen_idx = i
			break
	if chosen_idx < 0:
		chosen_idx = _light_cursor
		_light_cursor = (_light_cursor + 1) % _light_pool.size()
	var slot: Dictionary = _light_pool[chosen_idx]
	var lt: OmniLight3D = slot["light"] as OmniLight3D
	_set_vfx_pos(lt, world_pos + Vector3(0.0, 1.65, 0.0))
	lt.light_color = col
	lt.omni_range = clampf(range_m, 6.5, 10.5)
	lt.light_energy = clampf(peak_energy, 0.5, 1.95)
	lt.visible = true
	slot["peak_energy"] = lt.light_energy
	slot["age"] = 0.0
	slot["duration"] = clampf(duration, 0.25, 0.65)
	slot["active"] = true


func _emit_gpu_particles(ptype: String, world_pos: Vector3, col: Color, scale_m: float = 1.0) -> void:
	_ensure_init()
	var candidates: Array[int] = []
	for i: int in range(_gpu_particle_pool.size()):
		if str(_gpu_particle_pool[i]["type"]) == ptype:
			candidates.append(i)
	if candidates.is_empty():
		return
	var cur: int = int(_gpu_type_cursors.get(ptype, 0)) % candidates.size()
	var slot_idx: int = candidates[cur]
	_gpu_type_cursors[ptype] = (cur + 1) % candidates.size()

	var slot: Dictionary = _gpu_particle_pool[slot_idx]
	var gp: GPUParticles3D = slot["node"] as GPUParticles3D
	var pm: ParticleProcessMaterial = slot["pm"] as ParticleProcessMaterial
	if gp == null or not is_instance_valid(gp):
		return
	_set_vfx_pos(gp, world_pos)
	gp.scale = Vector3.ONE * clampf(scale_m, 0.55, 2.4)
	if pm != null:
		pm.color = col
	gp.emitting = false
	gp.restart()
	gp.emitting = true
	slot["age"] = 0.0
	slot["active"] = true


func spawn_ground_scorch(pos: Vector3, radius: float = 2.95, col: Color = Color(0.035, 0.020, 0.014), duration: float = 4.5) -> void:
	_ensure_init()
	if _scorch_pool.is_empty():
		return
	var slot: Dictionary = _scorch_pool[_scorch_cursor]
	_scorch_cursor = (_scorch_cursor + 1) % _scorch_pool.size()
	var sc_mi: MeshInstance3D = slot["node"] as MeshInstance3D
	var r: float = clampf(maxf(2.90, radius), 2.90, 6.8)
	_set_vfx_pos(sc_mi, Vector3(pos.x, pos.y + 0.028, pos.z))
	sc_mi.rotation = Vector3(0.0, float(_scorch_cursor) * 1.17, 0.0)
	sc_mi.scale = Vector3(r, 1.0, r)
	sc_mi.visible = true

	var soot_col: Color = Color(0.032, 0.018, 0.012)
	var ember_col: Color = Color(1.0, 0.62, 0.14).lerp(col, 0.10)
	var mat: ShaderMaterial = slot["mat"] as ShaderMaterial
	if mat != null:
		mat.render_priority = 4
		mat.set_shader_parameter("edge_color", soot_col)
		mat.set_shader_parameter("core_color", ember_col)
		mat.set_shader_parameter("fill_progress", 0.0)
		mat.set_shader_parameter("opacity", 0.96)
	slot["color"] = soot_col
	slot["core_color"] = ember_col
	slot["radius"] = r
	slot["age"] = 0.0
	slot["duration"] = maxf(1.2, duration)
	slot["active"] = true


func spawn_cinema_burst(pos: Vector3, elem_col: Color, mult: float = 2.0) -> void:
	_ensure_init()
	var radius: float = clampf(2.2 + mult * 0.48, 2.5, 4.2)
	var gold_mix: Color = elem_col.lerp(Color(1.0, 0.88, 0.42), 0.35)
	var cyan_edge: Color = elem_col.lerp(Color(0.32, 0.95, 1.0), 0.45)
	# Two crossed razor-sharp high-contrast wind-blade slash arcs (NO screen-blocking milky funnel!)
	spawn_slash_arc(pos - Vector3(1.45, 0.0, 0.85), pos + Vector3(0.45, 0.0, 0.25), cyan_edge, 165.0, radius * 0.88, true)
	spawn_slash_arc(pos + Vector3(1.35, 0.0, 0.75), pos - Vector3(0.40, 0.0, 0.25), gold_mix, 155.0, radius * 0.82, true)
	spawn_ground_scorch(pos, radius * 0.68, elem_col.darkened(0.65), 4.2)
	_emit_gpu_particles("star", pos + Vector3(0.0, 0.95, 0.0), Color(1.0, 0.94, 0.56), 1.48)
	_emit_gpu_particles("spark", pos + Vector3(0.0, 0.82, 0.0), cyan_edge.lightened(0.30), 1.42)
	_emit_gpu_particles("petal", pos + Vector3(0.0, 0.60, 0.0), gold_mix, 1.12)
	spawn_battle_light(pos, gold_mix, 1.95, 10.2, 0.62)


func spawn_dust_puff(world_pos: Vector3, scale_m: float = 1.0, col: Color = Color(0.86, 0.78, 0.64, 0.92)) -> void:
	_emit_gpu_particles("dust", world_pos + Vector3(0.0, 0.12, 0.0), col, scale_m)


func _infer_elem_style_name(col: Color) -> String:
	if col.r > 0.78 and col.g < 0.55 and col.b < 0.35:
		return "flame"
	if col.r > 0.82 and col.g > 0.72 and col.b < 0.62:
		return "holy"
	if col.r > 0.68 and col.g > 0.46 and col.b < 0.26:
		return "earth"
	return "wind"


func _elem_style_to_id(style: String) -> int:
	match style.to_lower():
		"flame":
			return 1
		"earth":
			return 2
		"holy":
			return 3
		_:
			return 0


func update_target_ring(enemy_pos: Vector3, enemy_forward: Vector3, radius: float, visible_now: bool, player_sector: String) -> void:
	_ensure_init()
	if _target_ring_root == null:
		return
	if _cinema_clean_ground or not visible_now:
		_target_ring_root.visible = false
		return
	_target_ring_root.visible = true

	var fwd_xz: Vector3 = Vector3(enemy_forward.x, 0.0, enemy_forward.z)
	if fwd_xz.length_squared() < 0.0001:
		fwd_xz = Vector3(0.0, 0.0, 1.0)
	else:
		fwd_xz = fwd_xz.normalized()

	var r: float = maxf(0.65, radius)
	_set_vfx_pos(_target_ring_root, Vector3(enemy_pos.x, enemy_pos.y + 0.036, enemy_pos.z))
	_target_ring_root.rotation = Vector3(0.0, atan2(fwd_xz.x, fwd_xz.z), 0.0)
	_target_ring_root.scale = Vector3(r, 1.0, r)

	if _target_quad_mat != null:
		var sid: int = 2 if player_sector == "rear" else (1 if player_sector == "flank" else 0)
		_target_quad_mat.set_shader_parameter("sector_id", sid)
		_target_quad_mat.set_shader_parameter("edge_color", Color(1.0, 0.68, 0.18, 1.0))
		_target_quad_mat.set_shader_parameter("core_color", Color(1.0, 0.92, 0.44, 1.0))
		_target_quad_mat.set_shader_parameter("opacity", 0.85)


func update_aggro_ring(holder_pos: Vector3, visible_now: bool) -> void:
	_ensure_init()
	if _aggro_ring_root == null:
		return
	if _cinema_clean_ground or not visible_now:
		_aggro_ring_root.visible = false
		if _aggro_tether_mesh != null:
			_aggro_tether_mesh.visible = false
		return
	_aggro_ring_root.visible = true
	_set_vfx_pos(_aggro_ring_root, Vector3(holder_pos.x, holder_pos.y + 0.028, holder_pos.z))
	var pulse_s: float = 0.78 + 0.05 * sin(_clock * 4.5)
	_aggro_ring_root.scale = Vector3(pulse_s, 1.0, pulse_s)


func update_aggro_tether(enemy_pos: Vector3, holder_pos: Vector3, visible_now: bool) -> void:
	_ensure_init()
	if _aggro_tether_mesh == null:
		return
	if _cinema_clean_ground or not visible_now:
		_aggro_tether_mesh.visible = false
		return
	var p_a: Vector3 = enemy_pos + Vector3(0.0, 1.02, 0.0)
	var p_b: Vector3 = holder_pos + Vector3(0.0, 0.92, 0.0)
	var seg: Vector3 = p_b - p_a
	var dist: float = seg.length()
	if dist < 0.25:
		_aggro_tether_mesh.visible = false
		return
	_aggro_tether_mesh.visible = true
	_set_vfx_pos(_aggro_tether_mesh, p_a)
	_orient_node_z_to_dir(_aggro_tether_mesh, seg / dist)
	var arch_s: float = clampf(dist * 0.22, 0.55, 1.15)
	_aggro_tether_mesh.scale = Vector3(1.0, arch_s, dist)


func update_enemy_telegraph(center: Vector3, radius: float, progress: float, visible_now: bool) -> void:
	_ensure_init()
	if _telegraph_root == null:
		return
	if _cinema_clean_ground or not visible_now:
		_telegraph_root.visible = false
		return
	_telegraph_root.visible = true
	var r: float = maxf(0.85, radius)
	var p: float = clampf(progress, 0.0, 1.0)
	_set_vfx_pos(_telegraph_root, Vector3(center.x, center.y + 0.042, center.z))
	_telegraph_root.scale = Vector3(r, 1.0, r)
	if _telegraph_quad_mat != null:
		_telegraph_quad_mat.set_shader_parameter("fill_progress", p)
		_telegraph_quad_mat.set_shader_parameter("opacity", 0.74 if p >= 0.78 else 0.66)


func update_enemy_guard_stance(enemy_pos: Vector3, radius: float, visible_now: bool) -> void:
	_ensure_init()
	if _enemy_guard_root == null:
		return
	_enemy_guard_root.visible = visible_now
	if not visible_now:
		return
	var r: float = maxf(0.85, radius * 1.12)
	_set_vfx_pos(_enemy_guard_root, enemy_pos)
	var h_scale: float = clampf(0.88 + r * 0.14, 0.95, 1.32)
	_enemy_guard_root.scale = Vector3(r, h_scale, r)
	_enemy_guard_root.rotation = Vector3(0.0, _clock * 0.85, 0.0)


func update_enemy_normal_windup(enemy_pos: Vector3, progress: float, visible_now: bool) -> void:
	_ensure_init()
	if _enemy_windup_root == null:
		return
	if _cinema_clean_ground or not visible_now:
		_enemy_windup_root.visible = false
		return
	_enemy_windup_root.visible = true
	var p: float = clampf(progress, 0.0, 1.0)
	_set_vfx_pos(_enemy_windup_root, enemy_pos)

	if _windup_ground_mat != null:
		var g_s: float = lerpf(1.45, 0.85, p)
		_enemy_windup_root.scale = Vector3(g_s, 1.0, g_s)
		_windup_ground_mat.set_shader_parameter("fill_progress", p)
		_windup_ground_mat.set_shader_parameter("opacity", 0.68 if p >= 0.62 else 0.48)

	if _windup_halo_mi != null:
		var hs: float = lerpf(1.15, 0.42, p)
		_windup_halo_mi.scale = Vector3(hs, 1.0, hs)
		_windup_halo_mi.rotation.y = _clock * (3.2 + 5.0 * p)


func spawn_hit_burst(world_pos: Vector3, color: Color, scale_m: float = 1.0) -> void:
	_ensure_init()
	if not _burst_pool.is_empty():
		var slot: Dictionary = _burst_pool[_burst_cursor]
		_burst_cursor = (_burst_cursor + 1) % _burst_pool.size()
		var node: Node3D = slot["node"] as Node3D
		_set_vfx_pos(node, world_pos + Vector3(0.0, 0.14, 0.0))
		# Restrained small impact glint (<= 0.55m radius, 0.42 opacity) so target face/details stay crystal clear
		var init_sc: float = clampf(scale_m * 0.28, 0.22, 0.38)
		node.scale = Vector3.ONE * init_sc * 0.65
		node.rotation = Vector3.ZERO
		node.visible = true

		var mat_halo: ShaderMaterial = slot["mat_halo"] as ShaderMaterial
		if mat_halo != null:
			mat_halo.set_shader_parameter("elem_style", _elem_style_to_id(_infer_elem_style_name(color)))
			mat_halo.set_shader_parameter("base_color", _contrast_base_color(color, 1.0))
			mat_halo.set_shader_parameter("core_color", _bright_core_color(color, 0.72, 1.0))
			mat_halo.set_shader_parameter("progress", 0.08)
			mat_halo.set_shader_parameter("intensity", 1.75)
			mat_halo.set_shader_parameter("opacity", 0.42)

		slot["color"] = color
		slot["scale"] = init_sc
		slot["age"] = 0.0
		slot["duration"] = 0.30
		slot["active"] = true

	var spark_col: Color = color.lerp(Color(1.0, 0.84, 0.30), 0.58)
	_emit_gpu_particles("spark", world_pos + Vector3(0.0, 0.25, 0.0), spark_col, maxf(1.10, scale_m))
	if scale_m >= 1.15:
		spawn_battle_light(world_pos, spark_col, clampf(1.35 + scale_m * 0.18, 1.35, 1.72), 7.8, 0.30)


func spawn_wind_cancel_ring(world_pos: Vector3) -> void:
	_ensure_init()
	if not _cancel_pool.is_empty():
		var slot: Dictionary = _cancel_pool[_cancel_cursor]
		_cancel_cursor = (_cancel_cursor + 1) % _cancel_pool.size()
		var node: Node3D = slot["node"] as Node3D
		var start_pos: Vector3 = world_pos + Vector3(0.0, 0.24, 0.0)
		_set_vfx_pos(node, start_pos)
		node.scale = Vector3.ONE
		node.rotation = Vector3.ZERO
		node.visible = true

		# Slim tight caster ring (radius <= 1.2m, opacity <= 0.45) so enemies & scorch stay clear
		var vort_mi: MeshInstance3D = slot["vort_mi"] as MeshInstance3D
		if vort_mi != null:
			vort_mi.visible = false
		(slot["g_mi"] as MeshInstance3D).scale = Vector3(0.95, 1.0, 0.95)
		(slot["rib_mi"] as MeshInstance3D).scale = Vector3(0.92, 1.0, 0.92)
		var mat_cg: ShaderMaterial = slot["mat_cg"] as ShaderMaterial
		if mat_cg != null:
			mat_cg.set_shader_parameter("edge_color", Color(0.18, 0.86, 0.76, 1.0))
			mat_cg.set_shader_parameter("core_color", Color(1.0, 0.90, 0.46, 1.0))
			mat_cg.set_shader_parameter("opacity", 0.42)
		var mat_cr: ShaderMaterial = slot["mat_cr"] as ShaderMaterial
		if mat_cr != null:
			mat_cr.set_shader_parameter("base_color", Color(0.18, 0.88, 0.78, 1.0))
			mat_cr.set_shader_parameter("core_color", Color(1.0, 0.92, 0.50, 1.0))
			mat_cr.set_shader_parameter("progress", 0.12)
			mat_cr.set_shader_parameter("intensity", 1.75)
			mat_cr.set_shader_parameter("opacity", 0.44)

		slot["base_y"] = start_pos.y
		slot["age"] = 0.0
		slot["duration"] = 0.42
		slot["active"] = true

	_emit_gpu_particles("petal", world_pos + Vector3(0.0, 0.45, 0.0), Color(0.45, 1.0, 0.88, 1.0), 0.92)
	spawn_battle_light(world_pos, Color(0.36, 0.96, 0.82), 1.40, 7.2, 0.32)


func spawn_heal_pulse(world_pos: Vector3) -> void:
	_ensure_init()
	if not _heal_pool.is_empty():
		var slot: Dictionary = _heal_pool[_heal_cursor]
		_heal_cursor = (_heal_cursor + 1) % _heal_pool.size()
		var node: Node3D = slot["node"] as Node3D
		_set_vfx_pos(node, world_pos + Vector3(0.0, 0.01, 0.0))
		node.scale = Vector3.ONE
		node.rotation = Vector3.ZERO
		node.visible = true

		var g_mi: MeshInstance3D = slot["g_mi"] as MeshInstance3D
		g_mi.position = Vector3(0.0, 0.04, 0.0)
		g_mi.scale = Vector3(2.5, 1.0, 2.5)
		var mat_hg: ShaderMaterial = slot["mat_hg"] as ShaderMaterial
		if mat_hg != null:
			# Pure warm sunlit amber-gold prayer mandala (ZERO cyan tint!)
			mat_hg.set_shader_parameter("edge_color", Color(1.0, 0.72, 0.18, 1.0))
			mat_hg.set_shader_parameter("core_color", Color(1.0, 0.95, 0.52, 1.0))
			mat_hg.set_shader_parameter("opacity", 0.88)
		var mat_hb: ShaderMaterial = slot["mat_hb"] as ShaderMaterial
		if mat_hb != null:
			mat_hb.set_shader_parameter("base_color", Color(1.0, 0.76, 0.22, 1.0))
			mat_hb.set_shader_parameter("core_color", Color(1.0, 0.95, 0.56, 1.0))
			mat_hb.set_shader_parameter("scroll_speed", 2.6)
			mat_hb.set_shader_parameter("pulse_freq", 4.2)
			mat_hb.set_shader_parameter("opacity", 0.85)
			mat_hb.set_shader_parameter("intensity", 2.35)

		slot["age"] = 0.0
		slot["duration"] = 0.72
		slot["active"] = true

	_emit_gpu_particles("star", world_pos + Vector3(0.0, 1.05, 0.0), Color(1.0, 0.92, 0.44, 1.0), 1.25)
	_emit_gpu_particles("petal", world_pos + Vector3(0.0, 0.52, 0.0), Color(1.0, 0.90, 0.48, 1.0), 1.15)
	_emit_gpu_particles("spark", world_pos + Vector3(0.0, 0.78, 0.0), Color(1.0, 0.88, 0.42, 1.0), 1.08)
	spawn_battle_light(world_pos, Color(1.0, 0.90, 0.56), 1.75, 7.8, 0.48)


func spawn_slash_arc(caster_pos: Vector3, target_pos: Vector3, color: Color, arc_deg: float = 135.0, radius_m: float = 2.4, is_heavy: bool = false) -> void:
	_ensure_init()
	if not _slash_pool.is_empty():
		var slot: Dictionary = _slash_pool[_slash_cursor]
		var swing_sign: float = 1.0 if (_slash_cursor % 2 == 0) else -1.0
		_slash_cursor = (_slash_cursor + 1) % _slash_pool.size()

		var node: Node3D = slot["node"] as Node3D
		_set_vfx_pos(node, caster_pos + Vector3(0.0, 0.68, 0.0))
		var yaw: float = _xz_yaw(target_pos - caster_pos)
		node.rotation = Vector3(0.0, yaw, 0.0)
		node.scale = Vector3.ONE
		node.visible = true

		var main_mi: MeshInstance3D = slot["main_mi"] as MeshInstance3D
		var sub_mi: MeshInstance3D = slot["sub_mi"] as MeshInstance3D
		if arc_deg <= 115.0:
			main_mi.mesh = _uv_slash_narrow
		elif arc_deg <= 170.0:
			main_mi.mesh = _uv_slash_med
		else:
			main_mi.mesh = _uv_slash_wide
		sub_mi.visible = false

		var base_r: float = maxf(1.50, radius_m) * (1.16 if is_heavy else 1.0)
		var d_xz: float = Vector2(target_pos.x - caster_pos.x, target_pos.z - caster_pos.z).length()
		var r: float = base_r
		if d_xz > 1.0:
			r = minf(base_r, maxf(1.55, d_xz + 0.38))

		var main_pivot: Node3D = slot["main_pivot"] as Node3D
		main_pivot.rotation = Vector3(deg_to_rad(-2.0), deg_to_rad(-14.0 * swing_sign), deg_to_rad((7.5 if is_heavy else 5.5) * swing_sign))
		main_pivot.scale = Vector3(r * 0.96, 1.0, r * 0.96)

		var sub_pivot: Node3D = slot["sub_pivot"] as Node3D
		sub_pivot.visible = false

		var mat_main: ShaderMaterial = slot["mat_main"] as ShaderMaterial
		if mat_main != null:
			mat_main.set_shader_parameter("base_color", _contrast_base_color(color, 1.0))
			mat_main.set_shader_parameter("core_color", _bright_core_color(color, 0.82, 1.0))
			mat_main.set_shader_parameter("progress", 0.08)
			mat_main.set_shader_parameter("intensity", 2.55 if is_heavy else 2.20)
			mat_main.set_shader_parameter("opacity", 0.64 if is_heavy else 0.54)
			mat_main.set_shader_parameter("flip_dir", swing_sign)
			mat_main.set_shader_parameter("blend_mode", 0.48 if is_heavy else 0.25)

		slot["color"] = color
		slot["radius"] = r
		slot["heavy"] = is_heavy
		slot["swing_sign"] = swing_sign
		slot["base_yaw"] = yaw
		slot["age"] = 0.0
		slot["duration"] = 0.50 if is_heavy else 0.36
		slot["active"] = true

	var hit_pt: Vector3 = target_pos + Vector3(0.0, 0.68, 0.0)
	var spark_col: Color = color.lerp(Color(1.0, 0.84, 0.32), 0.62)
	_emit_gpu_particles("spark", hit_pt, spark_col, 1.42 if is_heavy else 1.18)
	if is_heavy:
		_emit_gpu_particles("dust", caster_pos + Vector3(0.0, 0.10, 0.0), Color(0.86, 0.78, 0.64, 0.90), 0.95)
	spawn_battle_light(hit_pt, spark_col, 1.78 if is_heavy else 1.50, 8.8 if is_heavy else 7.6, 0.36 if is_heavy else 0.30)


func spawn_pierce_lance(caster_pos: Vector3, target_pos: Vector3, color: Color, scale_m: float = 1.0) -> void:
	_ensure_init()
	if not _pierce_pool.is_empty():
		var slot: Dictionary = _pierce_pool[_pierce_cursor]
		_pierce_cursor = (_pierce_cursor + 1) % _pierce_pool.size()

		var p_start: Vector3 = caster_pos + Vector3(0.0, 0.95, 0.0)
		var p_end: Vector3 = target_pos + Vector3(0.0, 0.90, 0.0)
		var seg: Vector3 = p_end - p_start
		var dist: float = seg.length()
		var dir: Vector3 = seg / dist if dist > 0.08 else Vector3(0.0, 0.0, 1.0)

		var is_auto: bool = scale_m <= 0.78
		var sc: float = clampf(scale_m, 0.50, 2.2)
		var beam_len: float = clampf(maxf(0.95, dist - 0.55), 0.95, 16.0)
		var width: float = (sc * 0.28) if is_auto else (sc * 0.56)

		var node: Node3D = slot["node"] as Node3D
		_set_vfx_pos(node, p_start)
		_orient_node_z_to_dir(node, dir)
		node.scale = Vector3.ONE
		node.visible = true

		var beam_mi: MeshInstance3D = slot["beam_mi"] as MeshInstance3D
		beam_mi.scale = Vector3(width, width, beam_len * 0.96)
		var spiral_mi: MeshInstance3D = slot["spiral_mi"] as MeshInstance3D
		spiral_mi.visible = not is_auto
		spiral_mi.scale = Vector3(width * 1.35, width * 1.35, beam_len * 0.98)
		spiral_mi.rotation = Vector3.ZERO

		var elem_id: int = _elem_style_to_id(_infer_elem_style_name(color))
		var mat_l: ShaderMaterial = slot["mat_lance"] as ShaderMaterial
		if mat_l != null:
			mat_l.set_shader_parameter("elem_style", elem_id)
			mat_l.set_shader_parameter("base_color", _contrast_base_color(color, 1.0))
			mat_l.set_shader_parameter("core_color", _bright_core_color(color, 0.78, 1.0))
			mat_l.set_shader_parameter("progress", 0.08)
			mat_l.set_shader_parameter("intensity", 2.45)
			mat_l.set_shader_parameter("opacity", 0.84 if is_auto else 0.94)
		var mat_sp: ShaderMaterial = slot["mat_spiral"] as ShaderMaterial
		if mat_sp != null:
			mat_sp.set_shader_parameter("base_color", color)
			mat_sp.set_shader_parameter("core_color", _bright_core_color(color, 0.82, 1.0))
			mat_sp.set_shader_parameter("scroll_speed", 4.6)
			mat_sp.set_shader_parameter("pulse_freq", 6.5)
			mat_sp.set_shader_parameter("opacity", 0.88)
			mat_sp.set_shader_parameter("intensity", 2.25)

		slot["color"] = color
		slot["beam_len"] = beam_len
		slot["width"] = width
		slot["is_auto"] = is_auto
		slot["age"] = 0.0
		slot["duration"] = 0.36 if is_auto else 0.44
		slot["active"] = true

	if scale_m > 0.78:
		_emit_gpu_particles("spark", target_pos + Vector3(0.0, 0.85, 0.0), _bright_core_color(color, 0.55, 1.0), 1.05)
		spawn_battle_light(target_pos, color, 1.48, 7.6, 0.36)


func spawn_aoe_nova(center_pos: Vector3, radius_m: float, color: Color, style: String = "wind") -> void:
	_ensure_init()
	var norm_style: String = style.to_lower()
	if norm_style not in ["flame", "earth", "wind", "holy"]:
		norm_style = "wind"

	var style_sig: Color = Color(0.24, 0.96, 0.74)
	if norm_style == "flame":
		style_sig = Color(1.0, 0.36, 0.12)
	elif norm_style == "earth":
		style_sig = Color(0.92, 0.66, 0.20)
	elif norm_style == "holy":
		style_sig = Color(1.0, 0.88, 0.38)

	var main_col: Color = color.lerp(style_sig, 0.30)
	var accent_col: Color = style_sig.lerp(Color(1.0, 0.95, 0.74), 0.42)
	var r: float = clampf(radius_m, 1.2, 8.5)
	var elem_id: int = _elem_style_to_id(norm_style)

	if not _nova_pool.is_empty():
		var slot: Dictionary = _nova_pool[_nova_cursor]
		_nova_cursor = (_nova_cursor + 1) % _nova_pool.size()

		var is_holy: bool = (norm_style == "holy")
		var node: Node3D = slot["node"] as Node3D
		_set_vfx_pos(node, center_pos + Vector3(0.0, 0.01 if is_holy else 0.04, 0.0))
		node.scale = Vector3.ONE
		node.rotation = Vector3.ZERO
		node.visible = true

		var g_mi: MeshInstance3D = slot["g_mi"] as MeshInstance3D
		g_mi.position = Vector3(0.0, 0.04 if is_holy else 0.025, 0.0)
		var prayer_r: float = maxf(2.5, r * 0.86) if is_holy else r * 0.84
		g_mi.scale = Vector3(prayer_r, 1.0, prayer_r)
		g_mi.visible = (norm_style != "flame")

		var vortex_mi: MeshInstance3D = slot["vortex_mi"] as MeshInstance3D
		var halo_a_mi: MeshInstance3D = slot["halo_a_mi"] as MeshInstance3D
		var halo_b_mi: MeshInstance3D = slot["halo_b_mi"] as MeshInstance3D
		var prayer_mi: MeshInstance3D = slot["prayer_mi"] as MeshInstance3D
		vortex_mi.visible = not is_holy
		halo_a_mi.visible = not is_holy
		halo_b_mi.visible = not is_holy
		prayer_mi.visible = is_holy
		var v_h: float = clampf(r * 0.56, 1.25, 2.65)
		if norm_style == "earth":
			v_h *= 0.74
		var v_r0: float = maxf(1.65, r * 0.74)
		vortex_mi.scale = Vector3(v_r0, v_h, v_r0)
		if is_holy:
			prayer_mi.scale = Vector3.ONE * clampf(r * 0.42, 1.0, 1.35)

		halo_a_mi.scale = Vector3(r * 0.86, 1.0, r * 0.86)
		halo_b_mi.scale = Vector3(r * 0.96, 1.0, r * 0.96)
		if norm_style == "wind":
			halo_a_mi.position = Vector3(0.0, 0.85, 0.0)
			halo_a_mi.rotation_degrees = Vector3(16.0, 0.0, 12.0)
			halo_b_mi.position = Vector3(0.0, 1.25, 0.0)
			halo_b_mi.rotation_degrees = Vector3(-16.0, 42.0, -14.0)
		elif norm_style == "earth":
			halo_a_mi.position = Vector3(0.0, 0.22, 0.0)
			halo_a_mi.rotation_degrees = Vector3(4.0, 0.0, 0.0)
			halo_b_mi.position = Vector3(0.0, 0.44, 0.0)
			halo_b_mi.rotation_degrees = Vector3(-4.0, 30.0, 0.0)
		else:
			halo_a_mi.position = Vector3(0.0, 0.42, 0.0)
			halo_a_mi.rotation_degrees = Vector3(12.0, 0.0, -10.0)
			halo_b_mi.position = Vector3(0.0, 0.92, 0.0)
			halo_b_mi.rotation_degrees = Vector3(-10.0, 28.0, 10.0)

		var mat_ng: ShaderMaterial = slot["mat_ng"] as ShaderMaterial
		if mat_ng != null:
			if is_holy:
				mat_ng.set_shader_parameter("edge_color", Color(1.0, 0.72, 0.18, 1.0))
				mat_ng.set_shader_parameter("core_color", Color(1.0, 0.95, 0.52, 1.0))
				mat_ng.set_shader_parameter("opacity", 0.88)
			elif norm_style == "flame":
				mat_ng.set_shader_parameter("edge_color", main_col)
				mat_ng.set_shader_parameter("core_color", accent_col)
				mat_ng.set_shader_parameter("opacity", 0.0)
			else:
				mat_ng.set_shader_parameter("edge_color", main_col)
				mat_ng.set_shader_parameter("core_color", accent_col)
				mat_ng.set_shader_parameter("opacity", 0.20)
		var mat_pr: ShaderMaterial = slot["mat_prayer"] as ShaderMaterial
		if mat_pr != null and is_holy:
			mat_pr.set_shader_parameter("base_color", Color(1.0, 0.76, 0.22, 1.0))
			mat_pr.set_shader_parameter("core_color", Color(1.0, 0.95, 0.56, 1.0))
			mat_pr.set_shader_parameter("scroll_speed", 2.6)
			mat_pr.set_shader_parameter("pulse_freq", 4.2)
			mat_pr.set_shader_parameter("opacity", 0.85)
			mat_pr.set_shader_parameter("intensity", 2.35)
		var mat_vx: ShaderMaterial = slot["mat_vortex"] as ShaderMaterial
		if mat_vx != null:
			mat_vx.set_shader_parameter("elem_style", elem_id)
			mat_vx.set_shader_parameter("base_color", _contrast_base_color(main_col, 1.0))
			mat_vx.set_shader_parameter("core_color", accent_col)
			mat_vx.set_shader_parameter("progress", 0.08)
			mat_vx.set_shader_parameter("intensity", 2.15)
			mat_vx.set_shader_parameter("opacity", 0.22)
			mat_vx.set_shader_parameter("u_edge_softness", 0.0)
			mat_vx.set_shader_parameter("shield_grid", 0.0)
			mat_vx.set_shader_parameter("swirl_speed", 3.6 if norm_style == "wind" else 2.6)
		var mat_ha: ShaderMaterial = slot["mat_halo"] as ShaderMaterial
		if mat_ha != null:
			mat_ha.set_shader_parameter("elem_style", elem_id)
			mat_ha.set_shader_parameter("base_color", main_col)
			mat_ha.set_shader_parameter("core_color", accent_col)
			mat_ha.set_shader_parameter("progress", 0.08)
			mat_ha.set_shader_parameter("intensity", 2.40)
			mat_ha.set_shader_parameter("opacity", 0.74)
			mat_ha.set_shader_parameter("u_edge_softness", 0.0)
			mat_ha.set_shader_parameter("shield_grid", 0.0)

		slot["style"] = norm_style
		slot["elem_id"] = elem_id
		slot["color"] = main_col
		slot["accent"] = accent_col
		slot["radius"] = r
		slot["age"] = 0.0
		slot["duration"] = 0.72 if is_holy else 0.62
		slot["active"] = true

	if norm_style == "holy":
		_emit_gpu_particles("star", center_pos + Vector3(0.0, 1.05, 0.0), Color(1.0, 0.92, 0.44, 1.0), 1.25)
		_emit_gpu_particles("petal", center_pos + Vector3(0.0, 0.52, 0.0), Color(1.0, 0.90, 0.48, 1.0), 1.15)
		_emit_gpu_particles("spark", center_pos + Vector3(0.0, 0.78, 0.0), Color(1.0, 0.88, 0.42, 1.0), 1.08)
	else:
		_emit_gpu_particles("petal", center_pos + Vector3(0.0, 0.36, 0.0), accent_col, clampf(r * 0.42, 0.85, 1.8))
	if norm_style == "flame":
		_emit_gpu_particles("spark", center_pos + Vector3(0.0, 0.45, 0.0), Color(1.0, 0.78, 0.24, 1.0), 1.32)
	if norm_style == "earth" or norm_style == "flame":
		_emit_gpu_particles("dust", center_pos + Vector3(0.0, 0.14, 0.0), Color(0.84, 0.76, 0.62, 0.92), clampf(r * 0.40, 0.8, 1.6))
		spawn_ground_scorch(center_pos, maxf(2.95, r * 0.92), Color(1.0, 0.58, 0.14), 4.8)
	spawn_battle_light(center_pos, accent_col, 1.88, clampf(r * 2.4, 7.8, 10.5), 0.56)


func spawn_taunt_bastion(caster_pos: Vector3, radius_m: float, color: Color) -> void:
	_ensure_init()
	var amber_col: Color = color.lerp(Color(1.0, 0.72, 0.18), 0.48)
	var crimson_gold: Color = Color(1.0, 0.40, 0.16).lerp(amber_col, 0.38)
	var r: float = maxf(2.2, radius_m)

	if not _taunt_pool.is_empty():
		var slot: Dictionary = _taunt_pool[_taunt_cursor]
		_taunt_cursor = (_taunt_cursor + 1) % _taunt_pool.size()
		var node: Node3D = slot["node"] as Node3D
		_set_vfx_pos(node, caster_pos + Vector3(0.0, 0.04, 0.0))
		node.scale = Vector3.ONE
		node.rotation = Vector3.ZERO
		node.visible = true

		var mat_tb: ShaderMaterial = slot["mat_tb"] as ShaderMaterial
		if mat_tb != null:
			mat_tb.set_shader_parameter("base_color", _contrast_base_color(amber_col, 1.0))
			mat_tb.set_shader_parameter("core_color", Color(1.0, 0.92, 0.46, 1.0))
			mat_tb.set_shader_parameter("progress", 0.08)
			mat_tb.set_shader_parameter("intensity", 2.0)
			mat_tb.set_shader_parameter("opacity", 0.84)
		var mat_tg: ShaderMaterial = slot["mat_tg"] as ShaderMaterial
		if mat_tg != null:
			mat_tg.set_shader_parameter("edge_color", crimson_gold)
			mat_tg.set_shader_parameter("core_color", Color(1.0, 0.88, 0.40, 1.0))
			mat_tg.set_shader_parameter("opacity", 0.74)

		slot["color"] = amber_col
		slot["radius"] = r
		slot["age"] = 0.0
		slot["duration"] = 0.62
		slot["active"] = true

	_emit_gpu_particles("dust", caster_pos + Vector3(0.0, 0.12, 0.0), Color(0.92, 0.82, 0.62, 0.9), 1.1)
	spawn_battle_light(caster_pos, amber_col, 1.55, 8.0, 0.45)


func spawn_buff_aura(caster_pos: Vector3, color: Color) -> void:
	_ensure_init()
	if not _buff_pool.is_empty():
		var slot: Dictionary = _buff_pool[_buff_cursor]
		_buff_cursor = (_buff_cursor + 1) % _buff_pool.size()
		var node: Node3D = slot["node"] as Node3D
		_set_vfx_pos(node, caster_pos + Vector3(0.0, 0.04, 0.0))
		node.scale = Vector3.ONE
		node.rotation = Vector3.ZERO
		node.visible = true

		var mat_bv: ShaderMaterial = slot["mat_bv"] as ShaderMaterial
		if mat_bv != null:
			mat_bv.set_shader_parameter("elem_style", _elem_style_to_id(_infer_elem_style_name(color)))
			mat_bv.set_shader_parameter("base_color", _contrast_base_color(color, 1.0))
			mat_bv.set_shader_parameter("core_color", _bright_core_color(color, 0.68, 1.0))
			mat_bv.set_shader_parameter("progress", 0.06)
			mat_bv.set_shader_parameter("intensity", 1.95)
			mat_bv.set_shader_parameter("opacity", 0.84)
		var mat_bg: ShaderMaterial = slot["mat_bg"] as ShaderMaterial
		if mat_bg != null:
			mat_bg.set_shader_parameter("edge_color", color)
			mat_bg.set_shader_parameter("core_color", _bright_core_color(color, 0.65, 1.0))
			mat_bg.set_shader_parameter("opacity", 0.66)

		slot["color"] = color
		slot["age"] = 0.0
		slot["duration"] = 0.60
		slot["active"] = true

	_emit_gpu_particles("petal", caster_pos + Vector3(0.0, 0.35, 0.0), _bright_core_color(color, 0.45, 1.0), 0.92)


func spawn_guard_shield(caster_pos: Vector3, facing_dir: Vector3, is_parry_flash: bool = false) -> void:
	_ensure_init()
	var fwd_xz: Vector3 = Vector3(facing_dir.x, 0.0, facing_dir.z)
	fwd_xz = fwd_xz.normalized() if fwd_xz.length_squared() > 0.0001 else Vector3(0.0, 0.0, 1.0)
	var impact_pos: Vector3 = caster_pos + fwd_xz * 0.42 + Vector3(0.0, 0.95, 0.0)

	if not _guard_pool.is_empty():
		var slot: Dictionary = _guard_pool[_guard_cursor]
		_guard_cursor = (_guard_cursor + 1) % _guard_pool.size()
		var node: Node3D = slot["node"] as Node3D
		_set_vfx_pos(node, caster_pos)
		node.rotation = Vector3(0.0, _xz_yaw(fwd_xz), 0.0)
		node.scale = Vector3.ONE
		node.visible = true

		var shield_mi: MeshInstance3D = slot["shield_mi"] as MeshInstance3D
		var parry_star_mi: MeshInstance3D = slot["parry_star_mi"] as MeshInstance3D
		var parry_ground_mi: MeshInstance3D = slot["parry_ground_mi"] as MeshInstance3D
		shield_mi.visible = true
		parry_star_mi.visible = is_parry_flash
		parry_star_mi.position = Vector3(0.0, 0.95, 0.42)
		parry_star_mi.rotation = Vector3.ZERO
		parry_ground_mi.visible = false # Never draw concentric floor onion rings on Parry!

		var mat_sd: ShaderMaterial = slot["mat_sd"] as ShaderMaterial
		if mat_sd != null:
			mat_sd.set_shader_parameter("elem_style", 3)
			mat_sd.set_shader_parameter("progress", 0.08)
			if is_parry_flash:
				mat_sd.set_shader_parameter("base_color", Color(0.28, 0.76, 1.0, 1.0))
				mat_sd.set_shader_parameter("core_color", Color(1.0, 0.94, 0.56, 1.0))
				mat_sd.set_shader_parameter("intensity", 1.75)
				mat_sd.set_shader_parameter("opacity", 0.34)
				mat_sd.set_shader_parameter("u_edge_softness", 0.30)
				mat_sd.set_shader_parameter("edge_softness", 0.36)
				mat_sd.set_shader_parameter("shield_grid", 0.28)
			else:
				mat_sd.set_shader_parameter("base_color", Color(0.18, 0.56, 0.95, 1.0))
				mat_sd.set_shader_parameter("core_color", Color(0.84, 0.96, 1.0, 1.0))
				mat_sd.set_shader_parameter("intensity", 1.85)
				mat_sd.set_shader_parameter("opacity", 0.72)
				mat_sd.set_shader_parameter("u_edge_softness", 0.28)
				mat_sd.set_shader_parameter("edge_softness", 0.26)
				mat_sd.set_shader_parameter("shield_grid", 0.88)

		var mat_ps: ShaderMaterial = slot["mat_ps"] as ShaderMaterial
		if mat_ps != null and is_parry_flash:
			mat_ps.set_shader_parameter("base_color", Color(1.0, 0.72, 0.14, 1.0))
			mat_ps.set_shader_parameter("core_color", Color(1.0, 0.95, 0.55, 1.0))
			mat_ps.set_shader_parameter("scroll_speed", 3.6)
			mat_ps.set_shader_parameter("pulse_freq", 4.0)
			mat_ps.set_shader_parameter("opacity", 0.95)
			mat_ps.set_shader_parameter("intensity", 3.20)

		slot["is_parry"] = is_parry_flash
		slot["age"] = 0.0
		slot["duration"] = 0.54 if is_parry_flash else 0.48
		slot["active"] = true

	if is_parry_flash:
		_emit_gpu_particles("star", impact_pos, Color(1.0, 0.95, 0.54, 1.0), 1.48)
		_emit_gpu_particles("spark", impact_pos, Color(1.0, 0.88, 0.32, 1.0), 1.46)
		_emit_gpu_particles("spark", impact_pos + fwd_xz * 0.14, Color(1.0, 0.94, 0.62, 1.0), 1.26)
		spawn_battle_light(impact_pos, Color(1.0, 0.88, 0.44), 1.85, 9.0, 0.50)
	else:
		spawn_battle_light(caster_pos, Color(0.38, 0.78, 1.0), 1.35, 6.8, 0.34)


func step(dt: float) -> void:
	_ensure_init()
	var step_dt: float = clampf(dt, 0.0, 0.1)
	_clock += step_dt

	if _enemy_guard_root != null and _enemy_guard_root.visible:
		_enemy_guard_root.rotation.y = _clock * 0.85
	if _guard_barrier_mat != null and _enemy_guard_root != null and _enemy_guard_root.visible:
		_guard_barrier_mat.set_shader_parameter("progress", 0.18 + 0.12 * sin(_clock * 4.2))

	_step_burst_pool(step_dt)
	_step_cancel_pool(step_dt)
	_step_heal_pool(step_dt)
	_step_slash_pool(step_dt)
	_step_pierce_pool(step_dt)
	_step_nova_pool(step_dt)
	_step_taunt_pool(step_dt)
	_step_buff_pool(step_dt)
	_step_guard_pool(step_dt)
	_step_scorch_pool(step_dt)
	_step_light_pool(step_dt)
	_step_gpu_particle_pool(step_dt)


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
		var ease_out: float = 1.0 - (1.0 - t) * (1.0 - t)
		var sc: float = float(slot["scale"]) * lerpf(0.65, 1.0, ease_out)
		(slot["node"] as Node3D).scale = Vector3.ONE * sc
		(slot["star_mi"] as Node3D).rotation.y += dt * 3.2 * float(slot["spin_sign"])
		var mat_h: ShaderMaterial = slot["mat_halo"] as ShaderMaterial
		if mat_h != null:
			mat_h.set_shader_parameter("progress", t)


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
		var ease_out: float = 1.0 - (1.0 - t) * (1.0 - t)
		var node_c: Node3D = slot["node"] as Node3D
		node_c.position.y = float(slot["base_y"]) + 0.14 * ease_out
		var gs: float = lerpf(0.62, 1.08, ease_out)
		(slot["g_mi"] as MeshInstance3D).scale = Vector3(gs, 1.0, gs)
		var rib: MeshInstance3D = slot["rib_mi"] as MeshInstance3D
		rib.scale = Vector3(gs * 0.94, 1.0, gs * 0.94)
		rib.rotation.y += dt * 4.5
		var mat_cg: ShaderMaterial = slot["mat_cg"] as ShaderMaterial
		if mat_cg != null:
			mat_cg.set_shader_parameter("opacity", 0.42 * (1.0 - t * t))
		var mat_cr: ShaderMaterial = slot["mat_cr"] as ShaderMaterial
		if mat_cr != null:
			mat_cr.set_shader_parameter("progress", clampf(0.12 + t * 0.78, 0.12, 0.96))
			mat_cr.set_shader_parameter("opacity", 0.44 * (1.0 - t * t))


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
		var ease_out: float = 1.0 - (1.0 - t) * (1.0 - t)
		(slot["g_mi"] as MeshInstance3D).scale = Vector3.ONE * lerpf(2.42, 2.68, ease_out)
		var r_mi: MeshInstance3D = slot["ribbon_mi"] as MeshInstance3D
		r_mi.rotation.y += dt * 2.4
		r_mi.scale = Vector3(lerpf(0.95, 1.16, ease_out), lerpf(0.78, 1.16, ease_out), lerpf(0.95, 1.16, ease_out))
		var mat_hg: ShaderMaterial = slot["mat_hg"] as ShaderMaterial
		if mat_hg != null:
			mat_hg.set_shader_parameter("opacity", 0.88 * (1.0 - t * t))
		var mat_hb: ShaderMaterial = slot["mat_hb"] as ShaderMaterial
		if mat_hb != null:
			mat_hb.set_shader_parameter("opacity", 0.85 * (1.0 - t * t))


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
			deg_to_rad(-2.0),
			deg_to_rad(lerpf(-16.0, 26.0, swing_ease) * sgn),
			deg_to_rad((7.5 if heavy else 5.5) * sgn)
		)
		var m_sc: float = r * lerpf(0.92, 1.14 if heavy else 1.06, swing_ease)
		main_pivot.scale = Vector3(m_sc, lerpf(1.0, 1.16, swing_ease), m_sc)

		var sub_pivot: Node3D = slot["sub_pivot"] as Node3D
		sub_pivot.rotation = Vector3(
			deg_to_rad(10.0),
			deg_to_rad(lerpf(-24.0, 18.0, swing_ease) * sgn),
			deg_to_rad(-18.0 * sgn)
		)
		var s_sc: float = r * lerpf(0.76, 0.94, swing_ease)
		sub_pivot.scale = Vector3(s_sc, 1.0, s_sc)

		var mat_main: ShaderMaterial = slot["mat_main"] as ShaderMaterial
		if mat_main != null:
			mat_main.set_shader_parameter("progress", t)
		var mat_sub: ShaderMaterial = slot["mat_sub"] as ShaderMaterial
		if mat_sub != null:
			mat_sub.set_shader_parameter("progress", clampf(t * 1.12, 0.0, 1.0))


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
		var thrust: float = minf(1.0, t / 0.22)
		var beam_len: float = float(slot["beam_len"])
		var width: float = float(slot["width"])
		var is_auto: bool = bool(slot.get("is_auto", false))

		var w_anim: float = width * lerpf(1.12, 0.36, t)
		var len_anim: float = beam_len * lerpf(0.84, 1.04, 1.0 - (1.0 - thrust) * (1.0 - thrust))
		(slot["beam_mi"] as MeshInstance3D).scale = Vector3(w_anim, w_anim, len_anim)

		var spiral_mi: MeshInstance3D = slot["spiral_mi"] as MeshInstance3D
		if not is_auto and spiral_mi != null:
			spiral_mi.scale = Vector3(w_anim * 1.45, w_anim * 1.45, len_anim)
			spiral_mi.rotation.z += dt * 9.5

		var mat_l: ShaderMaterial = slot["mat_lance"] as ShaderMaterial
		if mat_l != null:
			mat_l.set_shader_parameter("progress", t)
		var mat_sp: ShaderMaterial = slot["mat_spiral"] as ShaderMaterial
		if mat_sp != null and not is_auto:
			mat_sp.set_shader_parameter("opacity", 0.88 * (1.0 - t * t))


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

		var g_s: float = lerpf(maxf(2.42, r * 0.84), maxf(2.68, r * 1.02), ease_out) if norm_style == "holy" else lerpf(r * 0.80, r * 1.12, ease_out)
		(slot["g_mi"] as MeshInstance3D).scale = Vector3(g_s, 1.0, g_s)

		var prayer_mi: MeshInstance3D = slot["prayer_mi"] as MeshInstance3D
		if norm_style == "holy" and prayer_mi != null:
			prayer_mi.rotation.y += dt * 2.4
			var pr_sc: float = clampf(r * 0.42, 1.0, 1.35)
			prayer_mi.scale = Vector3(pr_sc, pr_sc * lerpf(0.78, 1.14, ease_out), pr_sc)
			var mat_pr: ShaderMaterial = slot["mat_prayer"] as ShaderMaterial
			if mat_pr != null:
				mat_pr.set_shader_parameter("opacity", 0.85 * (1.0 - t * t))

		var vortex_mi: MeshInstance3D = slot["vortex_mi"] as MeshInstance3D
		var v_r: float = lerpf(r * 0.44, r * 0.66, ease_out) if norm_style == "holy" else lerpf(maxf(1.65, r * 0.72), maxf(2.15, r * 0.96), ease_out)
		var v_h: float = clampf(r * 0.56, 1.25, 2.65)
		if norm_style == "earth":
			v_h *= 0.74
		elif norm_style == "holy":
			v_h *= 1.18
		vortex_mi.scale = Vector3(v_r, v_h * lerpf(0.78, 1.18, ease_out), v_r)
		vortex_mi.rotation.y += dt * (4.2 if norm_style == "wind" else 2.6)

		var halo_a_mi: MeshInstance3D = slot["halo_a_mi"] as MeshInstance3D
		var halo_b_mi: MeshInstance3D = slot["halo_b_mi"] as MeshInstance3D
		var ha_s: float = lerpf(maxf(1.85, r * 0.82), maxf(2.45, r * 1.10), ease_out)
		var hb_s: float = lerpf(maxf(2.05, r * 0.90), maxf(2.65, r * 1.18), ease_out)
		halo_a_mi.scale = Vector3(ha_s, 1.0, ha_s)
		halo_b_mi.scale = Vector3(hb_s, 1.0, hb_s)
		halo_a_mi.rotation.y += dt * 5.2
		halo_b_mi.rotation.y -= dt * 5.8
		if norm_style == "holy":
			halo_a_mi.position.y = lerpf(1.15, 2.05, ease_out)
			halo_b_mi.position.y = lerpf(1.95, 2.95, ease_out)

		var mat_ng: ShaderMaterial = slot["mat_ng"] as ShaderMaterial
		if mat_ng != null:
			var ng_base_a: float = 0.88 if norm_style == "holy" else (0.0 if norm_style == "flame" else 0.20)
			mat_ng.set_shader_parameter("opacity", ng_base_a * (1.0 - t * t))
		var mat_vx: ShaderMaterial = slot["mat_vortex"] as ShaderMaterial
		if mat_vx != null:
			mat_vx.set_shader_parameter("progress", t)
		var mat_ha: ShaderMaterial = slot["mat_halo"] as ShaderMaterial
		if mat_ha != null:
			mat_ha.set_shader_parameter("progress", t)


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
		var ease_out: float = 1.0 - (1.0 - t) * (1.0 - t)
		var r: float = float(slot["radius"])

		var b_mi: MeshInstance3D = slot["bastion_mi"] as MeshInstance3D
		var b_sc: float = lerpf(0.95, 1.22, minf(1.0, t / 0.25))
		b_mi.scale = Vector3(b_sc, lerpf(0.88, 1.08, ease_out), b_sc)
		b_mi.rotation.y += dt * 1.8

		var w_sc: float = lerpf(maxf(1.0, r * 0.48), r * 1.08, ease_out)
		(slot["wave_mi"] as MeshInstance3D).scale = Vector3(w_sc, 1.0, w_sc)
		var r_mi: MeshInstance3D = slot["ring_mi"] as MeshInstance3D
		r_mi.position.y = lerpf(1.25, 1.85, ease_out)
		r_mi.scale = Vector3(lerpf(0.95, 1.32, ease_out), 1.0, lerpf(0.95, 1.32, ease_out))
		r_mi.rotation.y -= dt * 3.0

		var mat_tb: ShaderMaterial = slot["mat_tb"] as ShaderMaterial
		if mat_tb != null:
			mat_tb.set_shader_parameter("progress", t)
		var mat_tg: ShaderMaterial = slot["mat_tg"] as ShaderMaterial
		if mat_tg != null:
			mat_tg.set_shader_parameter("opacity", 0.74 * (1.0 - t * t))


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
		var ease_out: float = 1.0 - (1.0 - t) * (1.0 - t)
		(slot["g_mi"] as MeshInstance3D).scale = Vector3.ONE * lerpf(0.90, 1.22, ease_out)
		var vort: MeshInstance3D = slot["vort_mi"] as MeshInstance3D
		vort.scale = Vector3(lerpf(0.82, 1.05, ease_out), lerpf(0.75, 1.28, ease_out), lerpf(0.82, 1.05, ease_out))
		vort.rotation.y += dt * 3.8
		var halo: MeshInstance3D = slot["halo_mi"] as MeshInstance3D
		halo.position.y = lerpf(0.20, 1.95, ease_out)
		halo.rotation.y -= dt * 4.5
		halo.scale = Vector3(lerpf(0.88, 1.18, ease_out), 1.0, lerpf(0.88, 1.18, ease_out))
		var mat_bv: ShaderMaterial = slot["mat_bv"] as ShaderMaterial
		if mat_bv != null:
			mat_bv.set_shader_parameter("progress", t)
		var mat_bg: ShaderMaterial = slot["mat_bg"] as ShaderMaterial
		if mat_bg != null:
			mat_bg.set_shader_parameter("opacity", 0.66 * (1.0 - t * t))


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
		var ease_out: float = 1.0 - (1.0 - t) * (1.0 - t)
		var is_parry: bool = bool(slot["is_parry"])
		var mat_sd: ShaderMaterial = slot["mat_sd"] as ShaderMaterial
		if mat_sd != null:
			mat_sd.set_shader_parameter("progress", t)
		if not is_parry:
			var pop: float = lerpf(0.78, 1.06, minf(1.0, t / 0.16))
			(slot["shield_mi"] as MeshInstance3D).scale = Vector3(pop, pop, pop)
		else:
			var sh_mi: MeshInstance3D = slot["shield_mi"] as MeshInstance3D
			sh_mi.scale = Vector3.ONE * lerpf(0.88, 1.02, ease_out)
			var ps_mi: MeshInstance3D = slot["parry_star_mi"] as MeshInstance3D
			var ps: float = lerpf(0.96, 1.38, ease_out) * lerpf(1.0, 0.65, maxf(0.0, (t - 0.50) / 0.50))
			ps_mi.scale = Vector3(ps, ps, ps)
			ps_mi.rotation.z += dt * 1.4
			var mat_ps: ShaderMaterial = slot.get("mat_ps", null) as ShaderMaterial
			if mat_ps != null:
				mat_ps.set_shader_parameter("opacity", 0.95 * (1.0 - t * t))


func _step_scorch_pool(dt: float) -> void:
	for slot: Dictionary in _scorch_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		if age >= dur:
			slot["active"] = false
			(slot["node"] as MeshInstance3D).visible = false
			continue
		slot["age"] = age
		var t: float = age / dur
		var mat: ShaderMaterial = slot["mat"] as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter("fill_progress", t)


func _step_light_pool(dt: float) -> void:
	for slot: Dictionary in _light_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		var lt: OmniLight3D = slot["light"] as OmniLight3D
		if age >= dur:
			slot["active"] = false
			lt.light_energy = 0.0
			lt.visible = false
			continue
		slot["age"] = age
		var inv: float = 1.0 - (age / dur)
		lt.light_energy = float(slot["peak_energy"]) * inv * inv


func _step_gpu_particle_pool(dt: float) -> void:
	for slot: Dictionary in _gpu_particle_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		if age >= dur:
			slot["active"] = false
			var gp: GPUParticles3D = slot["node"] as GPUParticles3D
			if gp != null and is_instance_valid(gp):
				gp.emitting = false
			continue
		slot["age"] = age


func clear_all() -> void:
	if not _initialized:
		return
	_cinema_clean_ground = false
	super.clear_all()
	_clear_pool(_scorch_pool)
	for slot: Dictionary in _light_pool:
		slot["active"] = false
		var lt: OmniLight3D = slot["light"] as OmniLight3D
		if lt != null and is_instance_valid(lt):
			lt.light_energy = 0.0
			lt.visible = false
	for slot_p: Dictionary in _gpu_particle_pool:
		slot_p["active"] = false
		var gp: GPUParticles3D = slot_p["node"] as GPUParticles3D
		if gp != null and is_instance_valid(gp):
			gp.emitting = false


func get_vfx_diagnostics() -> Dictionary:
	var d: Dictionary = super.get_vfx_diagnostics()
	d["r36"] = get_r36_vfx_diagnostics()
	return d


func get_r36_vfx_diagnostics() -> Dictionary:
	_ensure_init()
	var active_lights: int = 0
	for ls: Dictionary in _light_pool:
		if bool(ls.get("active", false)):
			active_lights += 1
	var active_scorches: int = _count_active(_scorch_pool)
	var active_gp: int = 0
	for gs: Dictionary in _gpu_particle_pool:
		if bool(gs.get("active", false)):
			active_gp += 1
	return {
		"custom_shader_material_count": _custom_shader_material_count,
		"gpu_particle_pool_count": _gpu_particle_pool.size(),
		"gpu_particle_types": ["spark", "petal", "dust", "star"],
		"dynamic_battle_light_count": _light_pool.size(),
		"scorch_decal_pool_count": _scorch_pool.size(),
		"cinema_clean_ground": _cinema_clean_ground,
		"active_dynamic_lights": active_lights,
		"active_scorches": active_scorches,
		"active_gpu_particles": active_gp,
		"shaders_loaded": {
			"slash_arc": _sh_slash != null,
			"energy_nova": _sh_nova != null,
			"ground_rune": _sh_ground != null,
			"tether_stream": _sh_tether != null,
		},
	}
