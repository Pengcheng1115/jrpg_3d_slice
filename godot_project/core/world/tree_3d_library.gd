extends RefCounted
class_name Tree3DLibrary

## Round 28 True-3D Volumetric Foliage & Tree Instancing Library.
## Loads Blender 5.2.1 branched 3D GLBs (oak, pine tall, pine cluster, cypress, flowering shrub),
## applies cached mipmapped pixel-art foliage ShaderMaterials (r28_foliage_3d.gdshader),
## normalizes any legacy dark tints so no crown can crush to black, protects foliage from
## opaque mega-batching, and attaches batch-friendly solid TrunkCol CylinderShape3D colliders.

const FOLIAGE_SHADER_PATH := "res://shaders/round28_expanded_city/r28_foliage_3d.gdshader"
const MESH_DIR := "res://assets/round28_expanded_city/meshes"
const TEX_DIR := "res://assets/round28_expanded_city/textures/foliage"

const GLB_OAK := MESH_DIR + "/r28_oak_tree_3d.glb"
const GLB_PINE_TALL := MESH_DIR + "/r28_pine_tall_3d.glb"
const GLB_PINE_CLUSTER := MESH_DIR + "/r28_pine_cluster_3d.glb"
const GLB_CYPRESS := MESH_DIR + "/r28_cypress_3d.glb"
const GLB_SHRUB := MESH_DIR + "/r28_shrub_3d.glb"

const LAYER_SOLID := 2

static var _shader_cache: Shader = null
static var _tex_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}
static var _scene_cache: Dictionary = {}
static var _vine_mesh_cache: Dictionary = {}


static func clear_cache() -> void:
	_shader_cache = null
	_tex_cache.clear()
	_mat_cache.clear()
	_scene_cache.clear()
	_vine_mesh_cache.clear()


static func _get_foliage_shader() -> Shader:
	if _shader_cache != null:
		return _shader_cache
	var sh := ResourceLoader.load(FOLIAGE_SHADER_PATH) as Shader
	if sh == null:
		var abs_p := ProjectSettings.globalize_path(FOLIAGE_SHADER_PATH)
		if FileAccess.file_exists(abs_p):
			var code := FileAccess.get_file_as_string(abs_p)
			if not code.is_empty():
				sh = Shader.new()
				sh.code = code
	_shader_cache = sh
	return sh


static func _load_tex(stem_or_file: String) -> Texture2D:
	var res_path := TEX_DIR + "/" + stem_or_file
	if _tex_cache.has(res_path):
		return _tex_cache[res_path] as Texture2D

	var tex: Texture2D = null
	if FileAccess.file_exists(res_path + ".import") and ResourceLoader.exists(res_path):
		var res := ResourceLoader.load(res_path)
		if res is Texture2D:
			tex = res as Texture2D

	if tex == null:
		var abs_p := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_p):
			var img := Image.load_from_file(abs_p)
			if img != null and not img.is_empty():
				if not img.has_mipmaps():
					img.generate_mipmaps()
				tex = ImageTexture.create_from_image(img)

	if tex == null and ResourceLoader.exists(res_path):
		var res2 := ResourceLoader.load(res_path)
		if res2 is Texture2D:
			tex = res2 as Texture2D

	if tex != null:
		_tex_cache[res_path] = tex
	return tex


static func _load_glb_scene(res_path: String, mats: Materials) -> Node3D:
	if mats != null and mats.has_method("load_r27_glb_scene"):
		var inst_m := mats.load_r27_glb_scene(res_path)
		if inst_m != null:
			return inst_m

	if _scene_cache.has(res_path):
		var cached := _scene_cache[res_path] as PackedScene
		return (cached.instantiate() as Node3D) if cached != null else null

	var ps: PackedScene = null
	if FileAccess.file_exists(res_path + ".import") and ResourceLoader.exists(res_path):
		var res := ResourceLoader.load(res_path)
		if res is PackedScene:
			ps = res as PackedScene
	if ps == null:
		var abs_p := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_p):
			var doc := GLTFDocument.new()
			var state := GLTFState.new()
			if doc.append_from_file(abs_p, state) == OK:
				var gen := doc.generate_scene(state)
				if gen is Node3D:
					_set_owner_rec(gen, gen)
					var packed := PackedScene.new()
					if packed.pack(gen) == OK:
						ps = packed
				if gen != null:
					gen.free()
	if ps == null:
		push_warning("[R28Trees] Failed to load GLB: %s" % res_path)
		return null
	_scene_cache[res_path] = ps
	return ps.instantiate() as Node3D


static func _set_owner_rec(node: Node, owner_node: Node) -> void:
	for ch in node.get_children():
		ch.owner = owner_node
		_set_owner_rec(ch, owner_node)


## Lift dark tints softly into natural Mediterranean foliage range while damping neon lime green.
static func _normalize_foliage_tint(c: Color) -> Color:
	var luma := 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
	if luma < 0.001:
		return Color(0.86, 0.90, 0.78, 1.0)
	var base := c
	if luma < 0.68:
		var target_luma := clampf(lerpf(0.76, 0.90, luma / 0.68), 0.74, 0.94)
		var ratio := target_luma / luma
		base = Color(
			lerpf(target_luma, c.r * ratio, 0.54),
			lerpf(target_luma, c.g * ratio, 0.54),
			lerpf(target_luma, c.b * ratio, 0.54),
			1.0
		)
	var rb_max := maxf(base.r, base.b)
	var safe_g := minf(base.g, rb_max * 1.12 + 0.03)
	return Color(
		clampf(base.r, 0.68, 1.04),
		clampf(safe_g, 0.72, 0.96),
		clampf(base.b, 0.58, 0.92),
		1.0
	)


static func _normalize_blossom_tint(c: Color) -> Color:
	var luma := 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
	if luma < 0.001:
		return Color(1.0, 0.94, 0.84, 1.0)
	if luma < 0.78:
		var ratio := 0.92 / luma
		return Color(
			clampf(c.r * ratio, 0.76, 1.08),
			clampf(c.g * ratio, 0.76, 1.06),
			clampf(c.b * ratio, 0.72, 1.04),
			1.0
		)
	return Color(clampf(c.r, 0.78, 1.08), clampf(c.g, 0.76, 1.06), clampf(c.b, 0.72, 1.04), 1.0)


static func _get_cached_foliage_mat(
	tex_stem: String,
	tint: Color,
	alpha_cutout: bool,
	wind_sway: float,
	backlight: float,
	rim: float,
	normal_strength: float = 0.72,
	roughness_base: float = 0.84,
	uv_scale: Vector2 = Vector2.ONE,
	ao_mix: float = 0.68,
	ignore_vertex_color: bool = false,
	tile_leaf_heart: bool = false,
	hang_sway: bool = false
) -> ShaderMaterial:
	var q_tint := Color(
		snappedf(tint.r, 0.01),
		snappedf(tint.g, 0.01),
		snappedf(tint.b, 0.01),
		1.0
	)
	var key := "%s|%s|%s|%.3f|%.2f|%.2f|%.2f|%.2f|%.2f,%.2f|%.2f|%s%s%s" % [
		tex_stem, q_tint.to_html(false), str(alpha_cutout), wind_sway,
		backlight, rim, normal_strength, roughness_base, uv_scale.x, uv_scale.y, ao_mix,
		str(ignore_vertex_color), str(tile_leaf_heart), str(hang_sway)
	]
	if _mat_cache.has(key):
		var cached := _mat_cache[key] as ShaderMaterial
		if cached != null and is_instance_valid(cached):
			return cached

	var mat := ShaderMaterial.new()
	var sh := _get_foliage_shader()
	if sh != null:
		mat.shader = sh

	mat.set_shader_parameter("albedo_tex", _load_tex(tex_stem + ".png"))
	mat.set_shader_parameter("normal_tex", _load_tex(tex_stem + "_normal.png"))
	mat.set_shader_parameter("rough_tex", _load_tex(tex_stem + "_rough.png"))
	mat.set_shader_parameter("uv_scale", uv_scale)
	mat.set_shader_parameter("tint", q_tint)
	mat.set_shader_parameter("alpha_cutout", alpha_cutout)
	mat.set_shader_parameter("alpha_scissor", 0.45)
	mat.set_shader_parameter("normal_strength", normal_strength)
	mat.set_shader_parameter("roughness_base", roughness_base)
	mat.set_shader_parameter("wind_sway", wind_sway)
	mat.set_shader_parameter("wind_speed", 1.65)
	mat.set_shader_parameter("backlight_strength", backlight)
	mat.set_shader_parameter("rim_strength", rim)
	mat.set_shader_parameter("vertex_ao_mix", ao_mix)
	mat.set_shader_parameter("ignore_vertex_color", ignore_vertex_color)
	mat.set_shader_parameter("tile_leaf_heart", tile_leaf_heart)
	mat.set_shader_parameter("hang_sway", hang_sway)
	mat.set_meta(&"_r27_mat_key", "R28FOL|" + key)
	_mat_cache[key] = mat
	return mat


static func _get_bark_mat() -> ShaderMaterial:
	return _get_cached_foliage_mat(
		"r28_tree_bark",
		Color(1.0, 0.97, 0.94, 1.0),
		false,
		0.0,
		0.08,
		0.08,
		0.86,
		0.90,
		Vector2.ONE,
		0.55
	)


static func _apply_tree_materials_and_no_batch(
	inst: Node3D,
	mats: Materials,
	bark_mat: ShaderMaterial,
	core_mat: ShaderMaterial,
	leaves_mat: ShaderMaterial,
	vis_end_m: float = 0.0
) -> void:
	if mats != null:
		mats.mark_no_batch(inst)

	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		for ch in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			if vis_end_m > 0.0:
				mi.visibility_range_end = vis_end_m
				mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			if mats != null:
				mats.mark_no_batch(mi)
			if mi.mesh != null:
				var sc := mi.mesh.get_surface_count()
				for si in range(sc):
					var orig := mi.mesh.surface_get_material(si)
					var mname := orig.resource_name if orig != null else ""
					var target_mat: ShaderMaterial = leaves_mat
					if "bark" in mname or (mname.is_empty() and si == 0):
						target_mat = bark_mat
					elif "core" in mname or (mname.is_empty() and si == 1):
						target_mat = core_mat
					mi.set_surface_override_material(si, target_mat)


static func _attach_trunk_collider(
	root: Node3D,
	mats: Materials,
	radius_m: float,
	scale_f: float
) -> void:
	var sb := StaticBody3D.new()
	sb.name = "TrunkCol"
	sb.collision_layer = LAYER_SOLID
	sb.collision_mask = 0
	sb.position = Vector3(0.0, 1.8 * scale_f, 0.0)

	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var cyl := CylinderShape3D.new()
	cyl.radius = maxf(0.14, radius_m * scale_f)
	cyl.height = maxf(1.2, 3.6 * scale_f)
	cs.shape = cyl
	sb.add_child(cs)
	root.add_child(sb)

	if mats != null and mats.has_method("_register_collider_for_batch"):
		mats._register_collider_for_batch(sb, true)


static func _spawn_tree_common(
	parent: Node3D,
	mats: Materials,
	pname: String,
	pos: Vector3,
	scale_f: float,
	yaw_deg: float,
	glb_path: String,
	tex_stem: String,
	foliage_tint: Color,
	trunk_radius: float,
	wind_sway: float,
	core_tint_mul: Color,
	vis_end_m: float = 0.0
) -> Node3D:
	var root := Node3D.new()
	root.name = pname
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	parent.add_child(root)

	var inst := _load_glb_scene(glb_path, mats)
	if inst != null:
		inst.name = "MeshRoot"
		inst.scale = Vector3.ONE * scale_f
		root.add_child(inst)

		var safe_tint := _normalize_foliage_tint(foliage_tint)
		var core_tint := Color(
			safe_tint.r * core_tint_mul.r,
			safe_tint.g * core_tint_mul.g,
			safe_tint.b * core_tint_mul.b,
			1.0
		)
		var bark_mat := _get_bark_mat()
		var core_mat := _get_cached_foliage_mat(
			tex_stem, core_tint, false, wind_sway * 0.42, 0.28, 0.05, 0.62, 0.90
		)
		var leaves_mat := _get_cached_foliage_mat(
			tex_stem, safe_tint, true, wind_sway, 0.30, 0.09, 0.68, 0.88
		)
		_apply_tree_materials_and_no_batch(inst, mats, bark_mat, core_mat, leaves_mat, vis_end_m)

	if trunk_radius > 0.0:
		_attach_trunk_collider(root, mats, trunk_radius, scale_f)
	return root


# ---------------------------------------------------------------------------
# Public R28 Static API (Exact Contract with Tier Builders)
# ---------------------------------------------------------------------------
static func add_3d_pine_tall(
	parent: Node3D,
	mats: Materials,
	pname: String,
	pos: Vector3,
	scale_f: float = 1.0,
	yaw_deg: float = 0.0,
	foliage_tint: Color = Color(0.84, 0.88, 0.76)
) -> Node3D:
	return _spawn_tree_common(
		parent, mats, pname, pos, scale_f, yaw_deg,
		GLB_PINE_TALL, "r28_pine_needles", foliage_tint,
		0.38, 0.048, Color(0.88, 0.91, 0.86, 1.0)
	)


static func add_3d_pine_cluster(
	parent: Node3D,
	mats: Materials,
	pname: String,
	pos: Vector3,
	scale_f: float = 1.0,
	yaw_deg: float = 0.0,
	foliage_tint: Color = Color(0.82, 0.87, 0.74)
) -> Node3D:
	return _spawn_tree_common(
		parent, mats, pname, pos, scale_f, yaw_deg,
		GLB_PINE_CLUSTER, "r28_pine_needles", foliage_tint,
		0.48, 0.046, Color(0.88, 0.91, 0.85, 1.0)
	)


static func add_3d_oak_organic(
	parent: Node3D,
	mats: Materials,
	pname: String,
	pos: Vector3,
	scale_f: float = 1.0,
	yaw_deg: float = 0.0,
	foliage_tint: Color = Color(0.95, 0.91, 0.76)
) -> Node3D:
	return _spawn_tree_common(
		parent, mats, pname, pos, scale_f, yaw_deg,
		GLB_OAK, "r28_oak_leaves", foliage_tint,
		0.42, 0.056, Color(0.90, 0.92, 0.86, 1.0)
	)


static func add_3d_cypress(
	parent: Node3D,
	mats: Materials,
	pname: String,
	pos: Vector3,
	scale_f: float = 1.0,
	yaw_deg: float = 0.0,
	foliage_tint: Color = Color(0.78, 0.85, 0.74)
) -> Node3D:
	return _spawn_tree_common(
		parent, mats, pname, pos, scale_f, yaw_deg,
		GLB_CYPRESS, "r28_cypress_leaves", foliage_tint,
		0.28, 0.040, Color(0.86, 0.90, 0.84, 1.0),
		280.0
	)


static func add_3d_shrub_flowers(
	parent: Node3D,
	mats: Materials,
	pname: String,
	pos: Vector3,
	scale_f: float = 1.0,
	blossom_tint: Color = Color(1.0, 0.90, 0.78),
	yaw_deg: float = NAN
) -> Node3D:
	var eff_yaw := fmod(absf(pos.x * 47.0 + pos.z * 73.0), 360.0) if is_nan(yaw_deg) else yaw_deg
	var root := Node3D.new()
	root.name = pname
	root.position = pos
	root.rotation_degrees.y = eff_yaw
	parent.add_child(root)

	var inst := _load_glb_scene(GLB_SHRUB, mats)
	if inst != null:
		inst.name = "MeshRoot"
		inst.scale = Vector3.ONE * scale_f
		root.add_child(inst)

		var safe_blossom := _normalize_blossom_tint(blossom_tint)
		# Pull down sunlit shrub brightness ~12% into richer saturated emerald green
		var shrub_tint := Color(
			safe_blossom.r * 0.84,
			safe_blossom.g * 0.88,
			safe_blossom.b * 0.80,
			1.0
		)
		var core_green := Color(0.78, 0.86, 0.74, 1.0)
		var bark_mat := _get_bark_mat()
		var core_mat := _get_cached_foliage_mat(
			"r28_shrub_blossoms", core_green, false, 0.020, 0.28, 0.06, 0.65, 0.88
		)
		var leaves_mat := _get_cached_foliage_mat(
			"r28_shrub_blossoms", shrub_tint, true, 0.042, 0.28, 0.11, 0.70, 0.85
		)
		_apply_tree_materials_and_no_batch(inst, mats, bark_mat, core_mat, leaves_mat, 95.0)
	return root


static func add_3d_cliff_vine(
	parent: Node3D,
	mats: Materials,
	pname: String,
	pos: Vector3,
	scale_v: Vector3 = Vector3.ONE,
	yaw_deg: float = 0.0,
	vine_tint: Color = Color(0.95, 1.0, 0.92)
) -> Node3D:
	var safe_vine := _normalize_foliage_tint(vine_tint)
	var vine_mat := _get_cached_foliage_mat(
		"r28_oak_leaves",
		safe_vine,
		false,
		0.024,
		0.32,
		0.12,
		0.72,
		0.84,
		Vector2(1.4, 1.4),
		0.0,
		true,
		true,
		true
	)
	vine_mat.resource_name = "mat_r28_vine_leaf"

	var inst: Node3D = null
	if mats != null and mats.has_method("add_r27_glb_instance"):
		inst = mats.add_r27_glb_instance(
			parent, pname, "cliff_vine_drape.glb", pos, scale_v, yaw_deg,
			{"mat_vine_leaf": vine_mat, "_all": vine_mat}, false, false
		)
	else:
		inst = _load_glb_scene("res://assets/round27_nextgen/meshes/cliff_vine_drape.glb", mats)
		if inst == null:
			inst = Node3D.new()
		inst.name = pname
		inst.position = pos
		inst.scale = scale_v
		inst.rotation_degrees.y = yaw_deg
		parent.add_child(inst)

	if mats != null:
		mats.mark_no_batch(inst)

	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		for ch in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			if mats != null:
				mats.mark_no_batch(mi)
			if mi.mesh != null:
				# Replace surface material name away from legacy STATIC_GLB_MATS ("mat_vine_leaf")
				# so _prepare_static_glb_batching never strips _r27_no_batch.
				var src_rid := mi.mesh.get_rid().get_id()
				var mcache_k := "%d|%s" % [src_rid, safe_vine.to_html(false)]
				var clean_mesh: ArrayMesh = _vine_mesh_cache.get(mcache_k, null) as ArrayMesh
				if clean_mesh == null:
					clean_mesh = mi.mesh.duplicate() as ArrayMesh
					for si in range(clean_mesh.get_surface_count()):
						clean_mesh.surface_set_material(si, vine_mat)
					_vine_mesh_cache[mcache_k] = clean_mesh
				mi.mesh = clean_mesh
				for si in range(mi.mesh.get_surface_count()):
					mi.set_surface_override_material(si, vine_mat)
	return inst


static func add_3d_grove_multimesh(
	parent: Node3D,
	mats: Materials,
	gname: String,
	kind: String,
	transforms: Array[Transform3D],
	colors: Array[Color],
	vis_end_m: float = 240.0,
	cast_shadows: bool = false
) -> MultiMeshInstance3D:
	if parent == null or transforms.is_empty():
		return null
	var spec_map: Dictionary = {
		"pine": [GLB_PINE_TALL, "r28_pine_needles", 0.008],
		"pine_tall": [GLB_PINE_TALL, "r28_pine_needles", 0.008],
		"pine_c": [GLB_PINE_CLUSTER, "r28_pine_needles", 0.008],
		"pine_cluster": [GLB_PINE_CLUSTER, "r28_pine_needles", 0.008],
		"oak": [GLB_OAK, "r28_oak_leaves", 0.010],
		"cypress": [GLB_CYPRESS, "r28_cypress_leaves", 0.008],
		"shrub": [GLB_SHRUB, "r28_shrub_blossoms", 0.010],
	}
	var sp: Array = spec_map.get(kind, [GLB_PINE_TALL, "r28_pine_needles", 0.008]) as Array
	var glb_path: String = str(sp[0])
	var tex_stem: String = str(sp[1])
	var sway_val: float = float(sp[2])

	var inst := _load_glb_scene(glb_path, mats)
	if inst == null:
		return null

	var r29_sh: Shader = null
	if ResourceLoader.exists("res://shaders/round29_circular_city/r29_foliage_3d.gdshader"):
		r29_sh = ResourceLoader.load("res://shaders/round29_circular_city/r29_foliage_3d.gdshader") as Shader
	var bark_mat := _get_cached_foliage_mat(
		"r28_tree_bark", Color(1.0, 0.97, 0.94, 1.0), false, 0.0,
		0.08, 0.08, 0.46, 0.90, Vector2.ONE, 0.55, true
	).duplicate() as ShaderMaterial
	var core_mat := _get_cached_foliage_mat(
		tex_stem, Color(0.90, 0.92, 0.86, 1.0), false, sway_val * 0.5,
		0.24, 0.04, 0.44, 0.90, Vector2.ONE, 0.62, false
	).duplicate() as ShaderMaterial
	var leaves_mat := _get_cached_foliage_mat(
		tex_stem, Color(1.0, 1.0, 1.0, 1.0), true, sway_val,
		0.28, 0.06, 0.46, 0.88, Vector2.ONE, 0.68, false
	).duplicate() as ShaderMaterial
	for fm: ShaderMaterial in [bark_mat, core_mat, leaves_mat]:
		if fm != null:
			if r29_sh != null:
				fm.shader = r29_sh
			fm.set_shader_parameter(&"wind_speed", 0.85)

	var first_mmi: MultiMeshInstance3D = null
	var mesh_idx: int = 0
	var stack: Array[Dictionary] = [{"node": inst, "xf": Transform3D.IDENTITY}]
	while not stack.is_empty():
		var item: Dictionary = stack.pop_back() as Dictionary
		var cur: Node = item["node"] as Node
		var cur_xf: Transform3D = item["xf"] as Transform3D
		if cur != inst and cur is Node3D:
			cur_xf = cur_xf * (cur as Node3D).transform
		for ch in cur.get_children():
			stack.append({"node": ch, "xf": cur_xf})
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh == null:
				continue
			var src_mesh: Mesh = mi.mesh.duplicate() as Mesh
			for si in range(src_mesh.get_surface_count()):
				var orig := src_mesh.surface_get_material(si)
				var mname := orig.resource_name if orig != null else ""
				var tmat: ShaderMaterial = leaves_mat
				if "bark" in mname or (mname.is_empty() and si == 0):
					tmat = bark_mat
				elif "core" in mname or (mname.is_empty() and si == 1):
					tmat = core_mat
				src_mesh.surface_set_material(si, tmat)

			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.instance_count = transforms.size()
			mm.mesh = src_mesh
			for ti in range(transforms.size()):
				var xf_final: Transform3D = transforms[ti] * cur_xf
				mm.set_instance_transform(ti, xf_final)
				var col: Color = colors[ti] if ti < colors.size() else Color.WHITE
				mm.set_instance_color(ti, col)

			var mmi := MultiMeshInstance3D.new()
			mmi.name = gname if mesh_idx == 0 else "%s_%d" % [gname, mesh_idx]
			mesh_idx += 1
			mmi.multimesh = mm
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			mmi.visibility_range_end = vis_end_m
			mmi.visibility_range_end_margin = 10.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			parent.add_child(mmi)
			if mats != null:
				mats.mark_no_batch(mmi)
			if first_mmi == null:
				first_mmi = mmi

	inst.free()
	return first_mmi
