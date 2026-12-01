extends RefCounted
class_name R25HD2DMaterials

## Round 25 HD-2D Pixel-Art Material & Procedural Geometry Library
## Implements r25_contract.json -> materials_api_contract with strict filter_nearest,
## uniform 32 px/m UV density on procedural boxes, robust PNG fallback loading,
## and architectural helpers (sloped roofs, pillars, arches, staircases).

const CONTRACT_PATH := "res://data/round25/r25_contract.json"
const TEXTURES_DIR := "res://assets/round25_hd2d_xc2/textures"
const CHARS_DIR := "res://assets/round25_hd2d_xc2/sprites/chars"
const PROPS_DIR := "res://assets/round25_hd2d_xc2/sprites/props"

const SHADER_WORLD_CULL_BACK := "res://shaders/round25_hd2d_xc2/r25_hd2d_pixel_world.gdshader"
const SHADER_WORLD_DOUBLE := "res://shaders/round25_hd2d_xc2/r25_hd2d_pixel_world_double.gdshader"
const SHADER_SPRITE := "res://shaders/round25_hd2d_xc2/r25_hd2d_sprite.gdshader"
const SHADER_WATER := "res://shaders/round25_hd2d_xc2/r25_hd2d_water.gdshader"

var _tex_cache: Dictionary = {}
var _mat_cache: Dictionary = {}
var _box_mesh_cache: Dictionary = {}
var _shader_cache: Dictionary = {}
var _fallback_white: Texture2D = null
var _fallback_normal: Texture2D = null
var _fallback_rough: Texture2D = null
var _glass_mat: StandardMaterial3D = null


func _get_shader(path: String) -> Shader:
	if _shader_cache.has(path):
		return _shader_cache[path] as Shader
	var sh := load(path) as Shader
	if sh != null:
		_shader_cache[path] = sh
	return sh


func _ensure_fallbacks() -> void:
	if _fallback_white != null:
		return
	_fallback_white = _make_solid_tex(Color(0.84, 0.78, 0.68, 1.0))
	_fallback_normal = _make_solid_tex(Color(0.5, 0.5, 1.0, 1.0))
	_fallback_rough = _make_solid_tex(Color(0.82, 0.82, 0.82, 1.0))


func _make_solid_tex(col: Color) -> Texture2D:
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(col)
	return ImageTexture.create_from_image(img)


func _load_texture_robust(res_path: String, fallback: Texture2D = null) -> Texture2D:
	_ensure_fallbacks()
	if _tex_cache.has(res_path):
		return _tex_cache[res_path] as Texture2D

	var tex: Texture2D = null
	# Prefer ResourceLoader only when .import exists (or resource already registered),
	# otherwise load raw PNG cleanly via Image.load_from_file without spamming import warnings.
	if FileAccess.file_exists(res_path + ".import") and ResourceLoader.exists(res_path):
		var res := ResourceLoader.load(res_path)
		if res is Texture2D:
			tex = res as Texture2D

	if tex == null:
		var abs_path := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)

	if tex == null and ResourceLoader.exists(res_path):
		var res2 := ResourceLoader.load(res_path)
		if res2 is Texture2D:
			tex = res2 as Texture2D

	if tex == null:
		tex = fallback if fallback != null else _fallback_white

	_tex_cache[res_path] = tex
	return tex


func get_world_mat(
	tex_key: String,
	uv_scale: Vector2 = Vector2.ONE,
	tint: Color = Color.WHITE,
	alpha_cutout: bool = false,
	double_sided: bool = false
) -> ShaderMaterial:
	_ensure_fallbacks()
	var cache_key := "%s|%.3f,%.3f|%s|%s|%s" % [
		tex_key, uv_scale.x, uv_scale.y, tint.to_html(true), str(alpha_cutout), str(double_sided)
	]
	if _mat_cache.has(cache_key):
		return _mat_cache[cache_key] as ShaderMaterial

	var sh := _get_shader(SHADER_WORLD_DOUBLE if double_sided else SHADER_WORLD_CULL_BACK)
	var mat := ShaderMaterial.new()
	if sh != null:
		mat.shader = sh

	var base_p := TEXTURES_DIR.path_join(tex_key + ".png")
	var nrm_p := TEXTURES_DIR.path_join(tex_key + "_normal.png")
	var rgh_p := TEXTURES_DIR.path_join(tex_key + "_rough.png")

	mat.set_shader_parameter("albedo_tex", _load_texture_robust(base_p, _fallback_white))
	mat.set_shader_parameter("normal_tex", _load_texture_robust(nrm_p, _fallback_normal))
	mat.set_shader_parameter("rough_tex", _load_texture_robust(rgh_p, _fallback_rough))
	mat.set_shader_parameter("uv_scale", uv_scale)
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("alpha_cutout", alpha_cutout)
	mat.set_shader_parameter("normal_strength", 1.0)
	mat.set_shader_parameter("emissive_strength", 0.0)
	_mat_cache[cache_key] = mat
	return mat


func get_water_mat(
	radial_mode: bool = false,
	flow_dir: Vector2 = Vector2(0.0, 1.0),
	pixel_density: float = 24.0,
	foam_edge_width: float = 0.09,
	world_space_pixels: bool = true,
	water_alpha: float = 0.90
) -> ShaderMaterial:
	var sh := _get_shader(SHADER_WATER)
	var mat := ShaderMaterial.new()
	if sh != null:
		mat.shader = sh
	mat.set_shader_parameter("radial_mode", radial_mode)
	mat.set_shader_parameter("flow_dir", flow_dir)
	mat.set_shader_parameter("pixel_density", pixel_density)
	mat.set_shader_parameter("foam_edge_width", foam_edge_width)
	mat.set_shader_parameter("world_space_pixels", world_space_pixels)
	mat.set_shader_parameter("water_alpha", water_alpha)
	return mat


func get_glass_mat(tint: Color = Color(0.76, 0.88, 0.92, 0.24)) -> StandardMaterial3D:
	if _glass_mat != null:
		return _glass_mat
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.12
	m.metallic_specular = 0.65
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_glass_mat = m
	return m


func get_char_sheet_texture(char_key: String) -> Texture2D:
	var p := CHARS_DIR.path_join(char_key + "_sheet.png")
	return _load_texture_robust(p, _fallback_white)


func get_prop_texture(prop_key: String) -> Texture2D:
	var p := PROPS_DIR.path_join(prop_key + ".png")
	return _load_texture_robust(p, _fallback_white)


func make_sprite_shader_mat(
	tex: Texture2D,
	hframes: int = 6,
	vframes: int = 4,
	emissive: float = 0.0
) -> ShaderMaterial:
	var sh := _get_shader(SHADER_SPRITE)
	var mat := ShaderMaterial.new()
	if sh != null:
		mat.shader = sh
	mat.set_shader_parameter("sprite_tex", tex if tex != null else _fallback_white)
	mat.set_shader_parameter("hframes", maxi(1, hframes))
	mat.set_shader_parameter("vframes", maxi(1, vframes))
	mat.set_shader_parameter("frame_col", 0)
	mat.set_shader_parameter("frame_row", 0)
	mat.set_shader_parameter("flip_h", false)
	mat.set_shader_parameter("billboard_y", true)
	mat.set_shader_parameter("alpha_scissor", 0.5)
	mat.set_shader_parameter("emissive_strength", emissive)
	return mat


func make_box_mesh(
	size: Vector3,
	tex_key: String,
	tile_m: float = 4.0,
	tint: Color = Color.WHITE
) -> ArrayMesh:
	var safe_tile := maxf(0.25, tile_m)
	var mesh_key := "%.4f,%.4f,%.4f|%.3f|%s|%s" % [
		size.x, size.y, size.z, safe_tile, tex_key, tint.to_html(true)
	]
	if _box_mesh_cache.has(mesh_key):
		return _box_mesh_cache[mesh_key] as ArrayMesh

	var hx := maxf(0.002, size.x * 0.5)
	var hy := maxf(0.002, size.y * 0.5)
	var hz := maxf(0.002, size.z * 0.5)

	var ux := size.x / safe_tile
	var uy := size.y / safe_tile
	var uz := size.z / safe_tile

	# Godot SurfaceTool front-face winding is CLOCKWISE from outside!
	var c := [
		Vector3(-hx, -hy, -hz), # 0
		Vector3( hx, -hy, -hz), # 1
		Vector3( hx,  hy, -hz), # 2
		Vector3(-hx,  hy, -hz), # 3
		Vector3(-hx, -hy,  hz), # 4
		Vector3( hx, -hy,  hz), # 5
		Vector3( hx,  hy,  hz), # 6
		Vector3(-hx,  hy,  hz), # 7
	]

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# +X right (viewed from +X: +Z is left, -Z is right)
	_emit_quad_uv(st, c[5], c[6], c[2], c[1], Vector3(1, 0, 0),
		Vector2(0.0, uy), Vector2(0.0, 0.0), Vector2(uz, 0.0), Vector2(uz, uy))
	# -X left (viewed from -X: -Z is left, +Z is right)
	_emit_quad_uv(st, c[0], c[3], c[7], c[4], Vector3(-1, 0, 0),
		Vector2(0.0, uy), Vector2(0.0, 0.0), Vector2(uz, 0.0), Vector2(uz, uy))
	# +Y top
	_emit_quad_uv(st, c[3], c[2], c[6], c[7], Vector3(0, 1, 0),
		Vector2(0.0, 0.0), Vector2(ux, 0.0), Vector2(ux, uz), Vector2(0.0, uz))
	# -Y bottom
	_emit_quad_uv(st, c[4], c[5], c[1], c[0], Vector3(0, -1, 0),
		Vector2(0.0, 0.0), Vector2(ux, 0.0), Vector2(ux, uz), Vector2(0.0, uz))
	# +Z front (viewed from +Z: -X is left, +X is right)
	_emit_quad_uv(st, c[4], c[7], c[6], c[5], Vector3(0, 0, 1),
		Vector2(0.0, uy), Vector2(0.0, 0.0), Vector2(ux, 0.0), Vector2(ux, uy))
	# -Z back (viewed from -Z: +X is left, -X is right)
	_emit_quad_uv(st, c[1], c[2], c[3], c[0], Vector3(0, 0, -1),
		Vector2(0.0, uy), Vector2(0.0, 0.0), Vector2(ux, 0.0), Vector2(ux, uy))

	st.generate_tangents()
	var mesh := st.commit()
	if mesh != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, get_world_mat(tex_key, Vector2.ONE, tint, false, false))
	_box_mesh_cache[mesh_key] = mesh
	return mesh


func _emit_quad_uv(
	st: SurfaceTool,
	p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3,
	nrm: Vector3,
	uv0: Vector2, uv1: Vector2, uv2: Vector2, uv3: Vector2
) -> void:
	st.set_normal(nrm)
	st.set_uv(uv0)
	st.add_vertex(p0)
	st.set_uv(uv1)
	st.add_vertex(p1)
	st.set_uv(uv2)
	st.add_vertex(p2)

	st.set_normal(nrm)
	st.set_uv(uv0)
	st.add_vertex(p0)
	st.set_uv(uv2)
	st.add_vertex(p2)
	st.set_uv(uv3)
	st.add_vertex(p3)


func add_textured_box(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	tex_key: String,
	tile_m: float = 4.0,
	tint: Color = Color.WHITE,
	add_collider: bool = true,
	col_layer: int = 2
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = make_box_mesh(size, tex_key, tile_m, tint)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)

	if add_collider:
		var eff_layer := col_layer
		if (col_layer & 2) != 0 and size.y >= 2.6:
			eff_layer = col_layer | 128
		add_box_collider(mi, size, eff_layer, node_name + "_Col")
	return mi


func add_rotated_textured_box(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	yaw_deg: float,
	tex_key: String,
	tile_m: float = 4.0,
	tint: Color = Color.WHITE,
	add_collider: bool = true,
	col_layer: int = 2,
	double_sided: bool = false
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = make_box_mesh(size, tex_key, tile_m, tint)
	if double_sided:
		mi.material_override = get_world_mat(tex_key, Vector2.ONE, tint, false, true)
	mi.position = pos
	mi.rotation_degrees.y = yaw_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)

	if add_collider:
		var eff_layer := col_layer
		if (col_layer & 2) != 0 and size.y >= 2.6:
			eff_layer = col_layer | 128
		add_box_collider(mi, size, eff_layer, node_name + "_Col")
	return mi


func add_box_collider(
	parent: Node3D,
	size: Vector3,
	col_layer: int = 2,
	body_name: String = "ColBody"
) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = body_name
	sb.collision_layer = col_layer
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bx := BoxShape3D.new()
	bx.size = size
	cs.shape = bx
	sb.add_child(cs)
	parent.add_child(sb)
	return sb


func add_world_collider_box(
	parent: Node3D,
	body_name: String,
	pos: Vector3,
	size: Vector3,
	yaw_deg: float = 0.0,
	col_layer: int = 2
) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = body_name
	sb.position = pos
	sb.rotation_degrees.y = yaw_deg
	sb.collision_layer = col_layer
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bx := BoxShape3D.new()
	bx.size = size
	cs.shape = bx
	sb.add_child(cs)
	parent.add_child(sb)
	return sb


## Places a crisp pixel-art 2.5D cutout prop.
## `pos` is the BOTTOM-CENTER anchor (flush with floor/counter/bracket bottom) so props never float.
func add_prop_cutout(
	parent: Node3D,
	node_name: String,
	prop_key: String,
	pos: Vector3,
	width_m: float,
	height_m: float,
	yaw_deg: float = 0.0,
	billboard_y: bool = false,
	emissive: float = 0.0
) -> MeshInstance3D:
	var tex := get_prop_texture(prop_key)
	var mat := make_sprite_shader_mat(tex, 1, 1, emissive)
	mat.set_shader_parameter("billboard_y", billboard_y)

	var qm := QuadMesh.new()
	qm.size = Vector2(width_m, height_m)
	qm.center_offset = Vector3(0.0, height_m * 0.5, 0.0)

	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = qm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees.y = yaw_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	return mi


## Builds a pitched gabled roof mesh whose eave bottom center sits at `pos` (local Y=0).
## `ridge_along_x = true`: ridge runs parallel to local X (slopes down along +/-Z).
## `ridge_along_x = false`: ridge runs parallel to local Z (slopes down along +/-X).
func add_sloped_roof(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	width_x: float,
	depth_z: float,
	ridge_h: float,
	yaw_deg: float = 0.0,
	tex_key: String = "roof_terracotta",
	tile_m: float = 4.0,
	tint: Color = Color.WHITE,
	ridge_along_x: bool = true,
	add_collider: bool = false,
	gable_tex_key: String = "plaster_timber_cream"
) -> MeshInstance3D:
	var safe_tile := maxf(0.25, tile_m)
	var hx := width_x * 0.5
	var hz := depth_z * 0.5
	var rh := maxf(0.2, ridge_h)

	var st_roof := SurfaceTool.new()
	st_roof.begin(Mesh.PRIMITIVE_TRIANGLES)

	var st_gable := SurfaceTool.new()
	st_gable.begin(Mesh.PRIMITIVE_TRIANGLES)

	if ridge_along_x:
		var slope_len := sqrt(hz * hz + rh * rh)
		var u_w := width_x / safe_tile
		var v_s := slope_len / safe_tile
		var n_pos_z := Vector3(0.0, hz, rh).normalized()
		var n_neg_z := Vector3(0.0, hz, -rh).normalized()

		# +Z slope (viewed from +Z/+Y: -X left, +X right)
		_emit_quad_uv(st_roof,
			Vector3(-hx, 0.0, hz), Vector3(-hx, rh, 0.0), Vector3(hx, rh, 0.0), Vector3(hx, 0.0, hz),
			n_pos_z, Vector2(0.0, v_s), Vector2(0.0, 0.0), Vector2(u_w, 0.0), Vector2(u_w, v_s))
		# -Z slope (viewed from -Z/+Y: +X left, -X right)
		_emit_quad_uv(st_roof,
			Vector3(hx, 0.0, -hz), Vector3(hx, rh, 0.0), Vector3(-hx, rh, 0.0), Vector3(-hx, 0.0, -hz),
			n_neg_z, Vector2(0.0, v_s), Vector2(0.0, 0.0), Vector2(u_w, 0.0), Vector2(u_w, v_s))

		# Gable triangles (+X and -X)
		_emit_tri_uv(st_gable,
			Vector3(hx, 0.0, hz), Vector3(hx, rh, 0.0), Vector3(hx, 0.0, -hz), Vector3(1, 0, 0),
			Vector2(0.0, rh / safe_tile), Vector2(hz / safe_tile, 0.0), Vector2(depth_z / safe_tile, rh / safe_tile))
		_emit_tri_uv(st_gable,
			Vector3(-hx, 0.0, -hz), Vector3(-hx, rh, 0.0), Vector3(-hx, 0.0, hz), Vector3(-1, 0, 0),
			Vector2(0.0, rh / safe_tile), Vector2(hz / safe_tile, 0.0), Vector2(depth_z / safe_tile, rh / safe_tile))
	else:
		var slope_len := sqrt(hx * hx + rh * rh)
		var u_d := depth_z / safe_tile
		var v_s := slope_len / safe_tile
		var n_pos_x := Vector3(rh, hx, 0.0).normalized()
		var n_neg_x := Vector3(-rh, hx, 0.0).normalized()

		# +X slope
		_emit_quad_uv(st_roof,
			Vector3(hx, 0.0, hz), Vector3(0.0, rh, hz), Vector3(0.0, rh, -hz), Vector3(hx, 0.0, -hz),
			n_pos_x, Vector2(0.0, v_s), Vector2(0.0, 0.0), Vector2(u_d, 0.0), Vector2(u_d, v_s))
		# -X slope
		_emit_quad_uv(st_roof,
			Vector3(-hx, 0.0, -hz), Vector3(0.0, rh, -hz), Vector3(0.0, rh, hz), Vector3(-hx, 0.0, hz),
			n_neg_x, Vector2(0.0, v_s), Vector2(0.0, 0.0), Vector2(u_d, 0.0), Vector2(u_d, v_s))

		# Gable triangles (+Z and -Z)
		_emit_tri_uv(st_gable,
			Vector3(-hx, 0.0, hz), Vector3(0.0, rh, hz), Vector3(hx, 0.0, hz), Vector3(0, 0, 1),
			Vector2(0.0, rh / safe_tile), Vector2(hx / safe_tile, 0.0), Vector2(width_x / safe_tile, rh / safe_tile))
		_emit_tri_uv(st_gable,
			Vector3(hx, 0.0, -hz), Vector3(0.0, rh, -hz), Vector3(-hx, 0.0, -hz), Vector3(0, 0, -1),
			Vector2(0.0, rh / safe_tile), Vector2(hx / safe_tile, 0.0), Vector2(width_x / safe_tile, rh / safe_tile))

	# Bottom eave soffit (prevent seeing sky from underneath)
	_emit_quad_uv(st_gable,
		Vector3(-hx, 0.0, hz), Vector3(hx, 0.0, hz), Vector3(hx, 0.0, -hz), Vector3(-hx, 0.0, -hz),
		Vector3(0, -1, 0),
		Vector2(0.0, 0.0), Vector2(width_x / safe_tile, 0.0),
		Vector2(width_x / safe_tile, depth_z / safe_tile), Vector2(0.0, depth_z / safe_tile))

	st_roof.generate_tangents()
	var roof_mesh := st_roof.commit()
	if roof_mesh != null and roof_mesh.get_surface_count() > 0:
		roof_mesh.surface_set_material(0, get_world_mat(tex_key, Vector2.ONE, tint, false, true))

	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = roof_mesh
	mi.position = pos
	mi.rotation_degrees.y = yaw_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)

	st_gable.generate_tangents()
	var gable_mesh := st_gable.commit()
	if gable_mesh != null and gable_mesh.get_surface_count() > 0:
		gable_mesh.surface_set_material(0, get_world_mat(gable_tex_key, Vector2.ONE, tint, false, false))
		var g_mi := MeshInstance3D.new()
		g_mi.name = node_name + "_Gable"
		g_mi.mesh = gable_mesh
		g_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		g_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		mi.add_child(g_mi)

	if add_collider:
		var sb := StaticBody3D.new()
		sb.name = node_name + "_Col"
		sb.collision_layer = 2
		sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(width_x, rh * 0.65, depth_z)
		cs.shape = bx
		cs.position = Vector3(0.0, rh * 0.325, 0.0)
		sb.add_child(cs)
		mi.add_child(sb)
	return mi


func _emit_tri_uv(
	st: SurfaceTool,
	p0: Vector3, p1: Vector3, p2: Vector3,
	nrm: Vector3,
	uv0: Vector2, uv1: Vector2, uv2: Vector2
) -> void:
	st.set_normal(nrm)
	st.set_uv(uv0)
	st.add_vertex(p0)
	st.set_normal(nrm)
	st.set_uv(uv1)
	st.add_vertex(p1)
	st.set_normal(nrm)
	st.set_uv(uv2)
	st.add_vertex(p2)


## Adds a cylindrical timber or stone pillar whose bottom base rests flush at `base_pos`.
func add_cylinder_pillar(
	parent: Node3D,
	node_name: String,
	base_pos: Vector3,
	radius: float,
	height: float,
	tex_key: String = "timber_beam_dark",
	segments: int = 10,
	tile_m: float = 4.0,
	tint: Color = Color.WHITE,
	add_collider: bool = true,
	col_layer: int = 2
) -> MeshInstance3D:
	var safe_tile := maxf(0.25, tile_m)
	var segs := maxi(6, segments)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var circum := TAU * radius
	var u_max := maxf(0.25, circum / safe_tile)
	var v_max := maxf(0.15, height / safe_tile)

	for i in range(segs):
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var a0 := t0 * TAU
		var a1 := t1 * TAU
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		var p0b := d0 * radius
		var p0t := d0 * radius + Vector3(0.0, height, 0.0)
		var p1t := d1 * radius + Vector3(0.0, height, 0.0)
		var p1b := d1 * radius
		var n_mid := ((d0 + d1) * 0.5).normalized()

		# Outward CW winding: p0b -> p1b -> p1t -> p0t? Wait:
		# (p1b - p0b) = tangent along +angle (-sin, 0, cos); (p0t - p0b) = (0, 1, 0).
		# Cross((p0t-p0b), (p1b-p0b)) = (0,1,0) x (-sin,0,cos) = (cos, 0, sin) = outward!
		#Wait: in Godot CW winding cross(v2-v0, v1-v0) = outward! So v0=p0b, v1=p0t, v2=p1t, v3=p1b?
		# Let's verify: (p1t - p0b) x (p0t - p0b) = (-sin, h, cos) x (0, h, 0) = (-cos*h, 0, -sin*h) INWARD!
		# Whereas v0=p1b, v1=p1t, v2=p0t, v3=p0b:
		# (p0t - p1b) x (p1t - p1b) = (sin, h, -cos) x (0, h, 0) = (+cos*h, 0, +sin*h) OUTWARD!
		_emit_quad_uv(st, p1b, p1t, p0t, p0b, n_mid,
			Vector2(t1 * u_max, v_max), Vector2(t1 * u_max, 0.0),
			Vector2(t0 * u_max, 0.0), Vector2(t0 * u_max, v_max))

		# Top & bottom caps
		_emit_tri_uv(st, Vector3(0.0, height, 0.0), p0t, p1t, Vector3(0, 1, 0),
			Vector2(0.5, 0.5), Vector2(0.5 + d0.x * 0.5, 0.5 + d0.z * 0.5), Vector2(0.5 + d1.x * 0.5, 0.5 + d1.z * 0.5))
		_emit_tri_uv(st, Vector3.ZERO, p1b, p0b, Vector3(0, -1, 0),
			Vector2(0.5, 0.5), Vector2(0.5 + d1.x * 0.5, 0.5 + d1.z * 0.5), Vector2(0.5 + d0.x * 0.5, 0.5 + d0.z * 0.5))

	st.generate_tangents()
	var mesh := st.commit()
	if mesh != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, get_world_mat(tex_key, Vector2.ONE, tint, false, false))

	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = base_pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)

	if add_collider:
		var sb := StaticBody3D.new()
		sb.name = node_name + "_Col"
		sb.collision_layer = col_layer
		sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = radius
		cy.height = height
		cs.shape = cy
		cs.position = Vector3(0.0, height * 0.5, 0.0)
		sb.add_child(cs)
		mi.add_child(sb)
	return mi


## Adds a clean stone/timber framed archway portal resting flush at `center_base`.
func add_arch_opening(
	parent: Node3D,
	node_name: String,
	center_base: Vector3,
	open_w: float,
	open_h: float,
	wall_thick: float,
	yaw_deg: float = 0.0,
	tex_key: String = "stone_foundation",
	trim_tex_key: String = "timber_beam_dark",
	tile_m: float = 4.0,
	add_collider: bool = true
) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	root.position = center_base
	root.rotation_degrees.y = yaw_deg
	parent.add_child(root)

	var pier_w := maxf(0.45, wall_thick * 0.9)
	var pier_x := open_w * 0.5 + pier_w * 0.5
	var col_h := open_h

	add_textured_box(root, "PierL", Vector3(-pier_x, col_h * 0.5, 0.0), Vector3(pier_w, col_h, wall_thick), tex_key, tile_m, Color.WHITE, add_collider, 2)
	add_textured_box(root, "PierR", Vector3(pier_x, col_h * 0.5, 0.0), Vector3(pier_w, col_h, wall_thick), tex_key, tile_m, Color.WHITE, add_collider, 2)

	# Stepped stone arch lintel & corbels
	var lintel_h := 0.55
	add_textured_box(root, "Lintel", Vector3(0.0, open_h + lintel_h * 0.5, 0.0), Vector3(open_w + pier_w * 2.0, lintel_h, wall_thick + 0.08), tex_key, tile_m, Color(1.04, 1.02, 0.98), add_collider, 2)
	add_textured_box(root, "TrimBeam", Vector3(0.0, open_h + lintel_h + 0.14, 0.0), Vector3(open_w + pier_w * 2.1, 0.28, wall_thick + 0.16), trim_tex_key, tile_m, Color.WHITE, false, 2)
	# Corner diagonal braces (visual bevels creating unmistakable arched silhouette)
	for sgn in [-1.0, 1.0]:
		var brace := add_rotated_textured_box(root, "Corbel_%d" % int(sgn),
			Vector3(sgn * (open_w * 0.5 - 0.18), open_h - 0.26, 0.0),
			Vector3(0.68, 0.24, wall_thick * 0.85), 0.0, trim_tex_key, tile_m, Color.WHITE, false, 2)
		brace.rotation_degrees.z = sgn * 38.0
	return root


## Builds a clean stepped stone or oak staircase between `start_pos` (bottom step front) and `end_pos` (top landing edge),
## with a smooth walkable ramp collider on layer 1 so CharacterBody3D glides effortlessly without jitter.
func add_stair_flight(
	parent: Node3D,
	node_name: String,
	start_pos: Vector3,
	end_pos: Vector3,
	width_m: float,
	step_count: int = 12,
	tread_tex: String = "plaza_flagstone",
	riser_tex: String = "stone_foundation",
	tile_m: float = 4.0,
	add_ramp_collider: bool = true
) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	parent.add_child(root)

	var delta := end_pos - start_pos
	var rise := delta.y
	var horiz := Vector2(delta.x, delta.z)
	var run := maxf(0.25, horiz.length())
	var fwd := Vector3(horiz.x, 0.0, horiz.y).normalized()
	var yaw_rad := atan2(-fwd.x, -fwd.z)
	var n_steps := maxi(2, step_count)
	var step_rise := rise / float(n_steps)
	var step_run := run / float(n_steps)

	var st_steps := SurfaceTool.new()
	st_steps.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_base := SurfaceTool.new()
	st_base.begin(Mesh.PRIMITIVE_TRIANGLES)

	var safe_tile := maxf(0.25, tile_m)
	var tread_h := minf(0.14, step_rise + 0.04)
	for i in range(n_steps):
		var t_mid := (float(i) + 0.5) / float(n_steps)
		var step_top_local := float(i + 1) * step_rise
		var base_top_local := maxf(0.02, step_top_local - tread_h * 0.5)
		# Top tread slab
		_append_box_to_st(st_steps, Vector3(width_m, tread_h, step_run + 0.04),
			Vector3(0.0, step_top_local - tread_h * 0.5, -t_mid * run), safe_tile)
		# Solid masonry/timber riser underbody strictly below tread top (0 coplanar Z-fighting!)
		_append_box_to_st(st_base, Vector3(width_m - 0.04, base_top_local, step_run),
			Vector3(0.0, base_top_local * 0.5, -t_mid * run), safe_tile)

	st_steps.generate_tangents()
	var m_steps := st_steps.commit()
	if m_steps != null and m_steps.get_surface_count() > 0:
		m_steps.surface_set_material(0, get_world_mat(tread_tex, Vector2.ONE, Color.WHITE, false, false))
	var mi_steps := MeshInstance3D.new()
	mi_steps.name = "Treads"
	mi_steps.mesh = m_steps
	mi_steps.position = start_pos
	mi_steps.rotation.y = yaw_rad
	mi_steps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi_steps.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	root.add_child(mi_steps)

	st_base.generate_tangents()
	var m_base := st_base.commit()
	if m_base != null and m_base.get_surface_count() > 0:
		m_base.surface_set_material(0, get_world_mat(riser_tex, Vector2.ONE, Color(0.95, 0.93, 0.90), false, false))
	var mi_base := MeshInstance3D.new()
	mi_base.name = "Underbody"
	mi_base.mesh = m_base
	mi_base.position = start_pos
	mi_base.rotation.y = yaw_rad
	mi_base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi_base.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	root.add_child(mi_base)

	if add_ramp_collider:
		var slope_len := sqrt(run * run + rise * rise)
		var pitch := atan2(rise, run)
		var ramp_thick := 0.28
		var mid := (start_pos + end_pos) * 0.5
		# Offset normal downward by half thickness so ramp surface passes cleanly through step noses
		var ramp_n := Vector3(0.0, cos(pitch), sin(pitch))
		var sb := StaticBody3D.new()
		sb.name = "RampCol"
		sb.collision_layer = 1
		sb.collision_mask = 0
		sb.position = start_pos
		sb.rotation.y = yaw_rad

		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(width_m, ramp_thick, slope_len + 0.16)
		cs.shape = bx
		cs.position = Vector3(0.0, rise * 0.5, -run * 0.5) - ramp_n * (ramp_thick * 0.5 - 0.03)
		cs.rotation.x = pitch
		sb.add_child(cs)
		root.add_child(sb)
	return root


func _append_box_to_st(st: SurfaceTool, sz: Vector3, center: Vector3, tile_m: float) -> void:
	var hx := sz.x * 0.5
	var hy := sz.y * 0.5
	var hz := sz.z * 0.5
	var ux := sz.x / tile_m
	var uy := sz.y / tile_m
	var uz := sz.z / tile_m
	var c := [
		center + Vector3(-hx, -hy, -hz),
		center + Vector3( hx, -hy, -hz),
		center + Vector3( hx,  hy, -hz),
		center + Vector3(-hx,  hy, -hz),
		center + Vector3(-hx, -hy,  hz),
		center + Vector3( hx, -hy,  hz),
		center + Vector3( hx,  hy,  hz),
		center + Vector3(-hx,  hy,  hz),
	]
	_emit_quad_uv(st, c[5], c[6], c[2], c[1], Vector3(1, 0, 0), Vector2(0, uy), Vector2(0, 0), Vector2(uz, 0), Vector2(uz, uy))
	_emit_quad_uv(st, c[0], c[3], c[7], c[4], Vector3(-1, 0, 0), Vector2(0, uy), Vector2(0, 0), Vector2(uz, 0), Vector2(uz, uy))
	_emit_quad_uv(st, c[3], c[2], c[6], c[7], Vector3(0, 1, 0), Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uz), Vector2(0, uz))
	_emit_quad_uv(st, c[4], c[5], c[1], c[0], Vector3(0, -1, 0), Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uz), Vector2(0, uz))
	_emit_quad_uv(st, c[4], c[7], c[6], c[5], Vector3(0, 0, 1), Vector2(0, uy), Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uy))
	_emit_quad_uv(st, c[1], c[2], c[3], c[0], Vector3(0, 0, -1), Vector2(0, uy), Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uy))
