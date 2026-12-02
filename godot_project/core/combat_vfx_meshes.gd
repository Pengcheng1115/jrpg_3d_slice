extends RefCounted

## Mesh and GPU particle builder helper for CombatVfx.
## Builds continuous-UV procedural ArrayMeshes and soft particle textures/emitters.


func commit_uv_tri_mesh(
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


func build_uv_crescent_slash_mesh(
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
	return commit_uv_tri_mesh(verts, uvs, indices)


func build_uv_vortex_funnel_mesh(segs: int = 28) -> ArrayMesh:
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
	return commit_uv_tri_mesh(verts, uvs, indices)


func build_uv_ribbon_ring_mesh(r_in: float, r_out: float, y_flare: float, segs: int = 28) -> ArrayMesh:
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
	return commit_uv_tri_mesh(verts, uvs, indices)


func build_uv_beam_cylinder_mesh(r_bot: float, r_top: float, height: float, segs: int = 24) -> ArrayMesh:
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
	return commit_uv_tri_mesh(verts, uvs, indices)


func build_uv_dome_shield_mesh(arc_deg: float, radius: float, half_h: float, segs: int = 16) -> ArrayMesh:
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
	return commit_uv_tri_mesh(verts, uvs, indices)


func build_uv_lance_mesh(shaft_r: float, head_r: float, head_z: float, segs: int = 12) -> ArrayMesh:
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
	return commit_uv_tri_mesh(verts, uvs, indices)


func build_uv_tether_ribbon_mesh(segs: int = 18, half_w: float = 0.13, arch_h: float = 0.62) -> ArrayMesh:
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
	return commit_uv_tri_mesh(verts, uvs, indices)


func build_uv_cross_star_mesh(arm_len: float = 1.45, arm_w: float = 0.085) -> ArrayMesh:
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
	return commit_uv_tri_mesh(verts, uvs, indices)


func build_uv_spiral_ribbons_mesh(segs: int = 24, turns: float = 2.2, half_w: float = 0.05) -> ArrayMesh:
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
	return commit_uv_tri_mesh(verts, uvs, indices)


func build_uv_prayer_ribbons_mesh(segs: int = 24, radius: float = 0.86, height: float = 2.80, half_w: float = 0.125) -> ArrayMesh:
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
	return commit_uv_tri_mesh(verts, uvs, indices)


func build_particle_textures(particle_textures: Dictionary) -> void:
	if not particle_textures.is_empty():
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

	particle_textures["spark"] = ImageTexture.create_from_image(img_spark)
	particle_textures["petal"] = ImageTexture.create_from_image(img_petal)
	particle_textures["dust"] = ImageTexture.create_from_image(img_dust)
	particle_textures["star"] = ImageTexture.create_from_image(img_star)


func build_particle_emitter(particle_textures: Dictionary, ptype: String, slot_idx: int) -> GPUParticles3D:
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
	mat.albedo_texture = particle_textures.get(ptype, null) as Texture2D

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
	return gp


func build_uv_target_arrow_mesh(width_m: float = 0.44, height_m: float = 0.62) -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	# Dual crossed diamond chevron pointing downward (-Y tip at 0.0, top crest at +height_m)
	var hw: float = width_m * 0.5
	var mid_y: float = height_m * 0.56
	for rot_y: float in [0.0, PI * 0.5]:
		var cr: float = cos(rot_y)
		var sr: float = sin(rot_y)
		var right: Vector3 = Vector3(cr, 0.0, sr)
		var base_v: int = verts.size()
		verts.append(Vector3(0.0, 0.0, 0.0))
		uvs.append(Vector2(0.5, 0.0))
		verts.append(-right * hw + Vector3(0.0, mid_y, 0.0))
		uvs.append(Vector2(0.0, 0.56))
		verts.append(Vector3(0.0, height_m, 0.0))
		uvs.append(Vector2(0.5, 1.0))
		verts.append(right * hw + Vector3(0.0, mid_y, 0.0))
		uvs.append(Vector2(1.0, 0.56))
		indices.append(base_v)
		indices.append(base_v + 1)
		indices.append(base_v + 2)
		indices.append(base_v)
		indices.append(base_v + 2)
		indices.append(base_v + 3)
	return commit_uv_tri_mesh(verts, uvs, indices)
