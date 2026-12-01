extends RefCounted
class_name R27HD2DMaterials

## Round 27 Next-Gen HD-2D Material Library, GLB Loader & Spatial-Chunk Batcher.
## - Prioritizes mastered Round 27 textures (res://assets/round27_nextgen/textures/)
##   for ALL world surfaces, falling back cleanly to R26 -> R25 for sprites & chars.
## - Upgrades MEGA_WORLD_CB / MEGA_WORLD_DB (and single-material world shaders) with:
##     * World-space macro-weathering breakup (0.91..1.08) so plazas/walls never tile robotically
##     * Reduced BACKLIGHT (0.08) for deep velvety chiaroscuro shadow contrast
##     * Deeper normal_strength (1.25) and sunlit-only warm grazing rim light
## - Provides Round 27 next-gen helpers:
##     * load_r27_glb_scene / add_r27_glb_instance (resource + runtime GLTFDocument fallback)
##     * get_triplanar_cliff_mat / get_emerald_water_mat / get_waterfall_mat / add_godray_beam

const CONTRACT_PATH := "res://data/round26/r26_city_contract.json"

const R27_TEXTURES_DIR := "res://assets/round27_nextgen/textures"
const R27_MESHES_DIR := "res://assets/round27_nextgen/meshes"

const R26_TEXTURES_DIR := "res://assets/round26_hd2d_full/textures"
const R26_CHARS_DIR := "res://assets/round26_hd2d_full/sprites/chars"
const R26_PROPS_DIR := "res://assets/round26_hd2d_full/sprites/props"

const R25_TEXTURES_DIR := "res://assets/round25_hd2d_xc2/textures"
const R25_CHARS_DIR := "res://assets/round25_hd2d_xc2/sprites/chars"
const R25_PROPS_DIR := "res://assets/round25_hd2d_xc2/sprites/props"

const R28_CHARS_DIR := "res://assets/round28_expanded_city/sprites/chars"

const SHADER_WORLD_CULL_BACK := "res://shaders/round25_hd2d_xc2/r25_hd2d_pixel_world.gdshader"
const SHADER_WORLD_DOUBLE := "res://shaders/round25_hd2d_xc2/r25_hd2d_pixel_world_double.gdshader"
const SHADER_SPRITE := "res://shaders/round25_hd2d_xc2/r25_hd2d_sprite.gdshader"
const SHADER_R28_SPRITE := "res://shaders/round28_expanded_city/r28_hd2d_sprite.gdshader"

const SHADER_TRIPLANAR_CLIFF := "res://shaders/round27_nextgen/r27_hd2d_cliff_triplanar.gdshader"
const SHADER_WATER_EMERALD := "res://shaders/round27_nextgen/r27_hd2d_water_emerald.gdshader"
const SHADER_R28_WATER_EMERALD := "res://shaders/round28_expanded_city/r28_water_emerald.gdshader"
const SHADER_WATERFALL := "res://shaders/round27_nextgen/r27_hd2d_waterfall.gdshader"
const SHADER_GODRAY := "res://shaders/round27_nextgen/r27_hd2d_godray.gdshader"

const META_BATCH_MESH := &"_r27_batch_mesh"
const META_BATCH_COL := &"_r27_batch_col"
const META_NO_BATCH := &"_r27_no_batch"
const META_MAT_KEY := &"_r27_mat_key"
const META_TEX_PATH := &"_r27_tex_path"

const WORLD_ARR_SIZE := 128
const PROP_ARR_SIZE := 144

var r28_enhanced_mode: bool = false

var _tex_cache: Dictionary = {}
var _mat_cache: Dictionary = {}
var _sprite_mat_cache: Dictionary = {}
var _box_mesh_cache: Dictionary = {}
var _panel_mesh_cache: Dictionary = {}
var _shader_cache: Dictionary = {}
var _glb_scene_cache: Dictionary = {}

var _fallback_white: Texture2D = null
var _fallback_normal: Texture2D = null
var _fallback_rough: Texture2D = null
var _glass_mat: StandardMaterial3D = null

var _world_single_cb_shader: Shader = null
var _world_single_db_shader: Shader = null
var _single_shaders_enhanced: bool = false
var _batch_shaders_enhanced: bool = false
var _prop_shaders_enhanced: bool = false

var _batch_active: bool = false
var _batch_root: Node3D = null
var _chunk_size_m: float = 40.0
var _pending_meshes: Array[MeshInstance3D] = []
var _pending_colliders: Array[StaticBody3D] = []
var _last_batch_stats: Dictionary = {}

var _world_layer_map: Dictionary = {}
var _world_albedo_imgs: Array[Image] = []
var _world_normal_imgs: Array[Image] = []
var _world_rough_imgs: Array[Image] = []
var _world_arr_dirty: bool = false
var _world_albedo_arr: Texture2DArray = null
var _world_normal_arr: Texture2DArray = null
var _world_rough_arr: Texture2DArray = null
var _batch_world_cull_back_mat: ShaderMaterial = null
var _batch_world_double_mat: ShaderMaterial = null

var _prop_layer_map: Dictionary = {}
var _prop_imgs: Array[Image] = []
var _prop_arr_dirty: bool = false
var _prop_arr: Texture2DArray = null
var _batch_prop_mat: ShaderMaterial = null
var _batch_prop_bb_mat: ShaderMaterial = null


func _get_shader(path: String) -> Shader:
	if _shader_cache.has(path):
		return _shader_cache[path] as Shader
	var sh := ResourceLoader.load(path) as Shader
	if sh == null:
		var abs_p := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_p):
			var code := FileAccess.get_file_as_string(abs_p)
			if not code.is_empty():
				sh = Shader.new()
				sh.code = code
	if sh != null:
		_shader_cache[path] = sh
	return sh


func _ensure_fallbacks() -> void:
	if _fallback_white != null:
		return
	_fallback_white = _make_solid_tex(Color(0.76, 0.70, 0.60, 1.0))
	_fallback_normal = _make_solid_tex(Color(0.5, 0.5, 1.0, 1.0))
	_fallback_rough = _make_solid_tex(Color(0.84, 0.84, 0.84, 1.0))
	_fallback_white.set_meta(META_TEX_PATH, "fallback_white")
	_fallback_normal.set_meta(META_TEX_PATH, "fallback_normal")
	_fallback_rough.set_meta(META_TEX_PATH, "fallback_rough")


func _make_solid_tex(col: Color) -> Texture2D:
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(col)
	return ImageTexture.create_from_image(img)


func _res_exists_on_disk(res_path: String) -> bool:
	if FileAccess.file_exists(res_path):
		return true
	var abs_p := ProjectSettings.globalize_path(res_path)
	return FileAccess.file_exists(abs_p)


func _resolve_world_tex_path(filename: String) -> String:
	var p27 := R27_TEXTURES_DIR.path_join(filename)
	if _res_exists_on_disk(p27):
		return p27
	var p26 := R26_TEXTURES_DIR.path_join(filename)
	if _res_exists_on_disk(p26):
		return p26
	var p25 := R25_TEXTURES_DIR.path_join(filename)
	if _res_exists_on_disk(p25):
		return p25
	return p27


func _resolve_asset_path(r26_dir: String, r25_dir: String, filename: String) -> String:
	var p26 := r26_dir.path_join(filename)
	if _res_exists_on_disk(p26):
		return p26
	var p25 := r25_dir.path_join(filename)
	if _res_exists_on_disk(p25):
		return p25
	return p26


func _load_texture_robust(res_path: String, fallback: Texture2D = null, want_mipmaps: bool = false) -> Texture2D:
	_ensure_fallbacks()
	var cache_k := (res_path + "|mip") if want_mipmaps else res_path
	if _tex_cache.has(cache_k):
		return _tex_cache[cache_k] as Texture2D

	var tex: Texture2D = null
	if want_mipmaps:
		var img: Image = null
		var abs_path := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path):
			img = Image.load_from_file(abs_path)
		if (img == null or img.is_empty()) and ResourceLoader.exists(res_path):
			var r_tex := ResourceLoader.load(res_path) as Texture2D
			if r_tex != null:
				img = r_tex.get_image()
				if img != null:
					img = img.duplicate() as Image
		if img != null and not img.is_empty():
			if img.is_compressed():
				img.decompress()
			if img.get_format() != Image.FORMAT_RGBA8:
				img.convert(Image.FORMAT_RGBA8)
			if not img.has_mipmaps():
				img.generate_mipmaps()
			tex = ImageTexture.create_from_image(img)

	if tex == null and FileAccess.file_exists(res_path + ".import") and ResourceLoader.exists(res_path):
		var res := ResourceLoader.load(res_path)
		if res is Texture2D:
			tex = res as Texture2D

	if tex == null:
		var abs_path2 := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path2):
			var img2 := Image.load_from_file(abs_path2)
			if img2 != null and not img2.is_empty():
				if want_mipmaps:
					if img2.get_format() != Image.FORMAT_RGBA8:
						img2.convert(Image.FORMAT_RGBA8)
					if not img2.has_mipmaps():
						img2.generate_mipmaps()
				tex = ImageTexture.create_from_image(img2)

	if tex == null and ResourceLoader.exists(res_path):
		var res2 := ResourceLoader.load(res_path)
		if res2 is Texture2D:
			tex = res2 as Texture2D

	if tex == null:
		tex = fallback if fallback != null else _fallback_white

	if tex != null and not tex.has_meta(META_TEX_PATH):
		tex.set_meta(META_TEX_PATH, res_path)
	_tex_cache[cache_k] = tex
	return tex


# ---------------------------------------------------------------------------
# Round 27 GLB Mesh Scene Loader & Instancing Helpers
# ---------------------------------------------------------------------------
func _resolve_r27_glb_path(mesh_filename: String) -> String:
	if mesh_filename.begins_with("res://"):
		return mesh_filename
	var fn := mesh_filename if mesh_filename.ends_with(".glb") or mesh_filename.ends_with(".gltf") else (mesh_filename + ".glb")
	return R27_MESHES_DIR.path_join(fn)


func has_r27_glb(mesh_filename: String) -> bool:
	return _res_exists_on_disk(_resolve_r27_glb_path(mesh_filename))


func _set_owner_recursive(node: Node, owner_node: Node) -> void:
	for ch in node.get_children():
		ch.owner = owner_node
		_set_owner_recursive(ch, owner_node)


func load_r27_glb_scene(mesh_filename: String) -> Node3D:
	var res_path := _resolve_r27_glb_path(mesh_filename)
	if _glb_scene_cache.has(res_path):
		var cached_ps := _glb_scene_cache[res_path] as PackedScene
		return (cached_ps.instantiate() as Node3D) if cached_ps != null else null

	var ps: PackedScene = null
	if FileAccess.file_exists(res_path + ".import") and ResourceLoader.exists(res_path):
		var res := ResourceLoader.load(res_path)
		if res is PackedScene:
			ps = res as PackedScene

	if ps == null:
		var abs_path := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path):
			var doc := GLTFDocument.new()
			var state := GLTFState.new()
			if doc.append_from_file(abs_path, state) == OK:
				var gen_root := doc.generate_scene(state)
				if gen_root is Node3D:
					_set_owner_recursive(gen_root, gen_root)
					var packed := PackedScene.new()
					if packed.pack(gen_root) == OK:
						ps = packed
				if gen_root != null:
					gen_root.free()

	if ps == null and ResourceLoader.exists(res_path):
		var res2 := ResourceLoader.load(res_path)
		if res2 is PackedScene:
			ps = res2 as PackedScene

	if ps == null:
		push_warning("[R27] Failed to load GLB scene: %s" % res_path)
		return null

	_glb_scene_cache[res_path] = ps
	return ps.instantiate() as Node3D


func _resolve_glb_override_mat(overrides: Dictionary, mi_name: String, surf_idx: int, orig_mat: Material) -> Material:
	if overrides.is_empty():
		return null
	if overrides.has(mi_name) and overrides[mi_name] is Material:
		return overrides[mi_name] as Material
	if orig_mat != null:
		var mname := orig_mat.resource_name
		if not mname.is_empty():
			if overrides.has(mname) and overrides[mname] is Material:
				return overrides[mname] as Material
			for k in overrides.keys():
				var ks := str(k)
				if not ks.is_empty() and ks != "*" and ks != "_all" and (ks in mname):
					if overrides[k] is Material:
						return overrides[k] as Material
	if overrides.has(surf_idx) and overrides[surf_idx] is Material:
		return overrides[surf_idx] as Material
	var idx_s := str(surf_idx)
	if overrides.has(idx_s) and overrides[idx_s] is Material:
		return overrides[idx_s] as Material
	for global_k in ["_all", "*", ""]:
		if overrides.has(global_k) and overrides[global_k] is Material:
			return overrides[global_k] as Material
	return null


func add_r27_glb_instance(
	parent: Node3D,
	node_name: String,
	mesh_filename: String,
	pos: Vector3,
	scale_v: Vector3,
	yaw_deg: float,
	material_overrides: Dictionary = {},
	cast_shadow: bool = true,
	static_batch: bool = false
) -> Node3D:
	var inst := load_r27_glb_scene(mesh_filename)
	if inst == null:
		inst = Node3D.new()
	inst.name = node_name
	inst.position = pos
	inst.scale = scale_v
	inst.rotation_degrees.y = yaw_deg

	if not static_batch:
		mark_no_batch(inst)

	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		for ch in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			mi.cast_shadow = (
				GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				if cast_shadow
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			)
			mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			if mi.mesh != null:
				var sc := mi.mesh.get_surface_count()
				for si in range(sc):
					var orig := mi.mesh.surface_get_material(si)
					var ov := _resolve_glb_override_mat(material_overrides, mi.name, si, orig)
					if ov != null:
						mi.set_surface_override_material(si, ov)
			if not static_batch:
				mark_no_batch(mi)

	parent.add_child(inst)
	if static_batch:
		var reg_stack: Array[Node] = [inst]
		while not reg_stack.is_empty():
			var rc := reg_stack.pop_back() as Node
			for rch in rc.get_children():
				reg_stack.append(rch)
			if rc is MeshInstance3D:
				_register_mesh_for_batch(rc as MeshInstance3D, true)
	return inst


# ---------------------------------------------------------------------------
# Round 27 Next-Gen Shaders & Volumetric God-Rays
# ---------------------------------------------------------------------------
func get_triplanar_cliff_mat(
	top_grass: float = 0.60,
	rock_tint: Color = Color.WHITE,
	grass_tint: Color = Color(0.74, 0.88, 0.56),
	wet_y: float = 1.6,
	distance_haze_mix: float = 0.0,
	distance_haze_color: Color = Color(0.45, 0.58, 0.72),
	triplanar_scale: float = 0.17,
	macro_mountain_mode: float = 0.0
) -> ShaderMaterial:
	_ensure_fallbacks()
	var ckey := "TRI|%.2f|%s|%s|%.2f|%.2f|%s|%.3f|%.1f" % [
		top_grass, rock_tint.to_html(true), grass_tint.to_html(true),
		wet_y, distance_haze_mix, distance_haze_color.to_html(false), triplanar_scale, macro_mountain_mode
	]
	if _mat_cache.has(ckey):
		return _mat_cache[ckey] as ShaderMaterial

	var sh := _get_shader(SHADER_TRIPLANAR_CLIFF)
	var mat := ShaderMaterial.new()
	if sh != null:
		mat.shader = sh

	mat.set_shader_parameter("cliff_albedo", _load_texture_robust(_resolve_world_tex_path("cliff_rock_strata.png"), _fallback_white))
	mat.set_shader_parameter("cliff_normal", _load_texture_robust(_resolve_world_tex_path("cliff_rock_strata_normal.png"), _fallback_normal))
	mat.set_shader_parameter("cliff_rough", _load_texture_robust(_resolve_world_tex_path("cliff_rock_strata_rough.png"), _fallback_rough))
	mat.set_shader_parameter("grass_albedo", _load_texture_robust(_resolve_world_tex_path("grass_terrace_wheat.png"), _fallback_white))
	mat.set_shader_parameter("grass_normal", _load_texture_robust(_resolve_world_tex_path("grass_terrace_wheat_normal.png"), _fallback_normal))
	mat.set_shader_parameter("grass_rough", _load_texture_robust(_resolve_world_tex_path("grass_terrace_wheat_rough.png"), _fallback_rough))

	mat.set_shader_parameter("triplanar_scale", triplanar_scale)
	mat.set_shader_parameter("top_grass_threshold", top_grass)
	mat.set_shader_parameter("rock_tint", rock_tint)
	mat.set_shader_parameter("grass_tint", grass_tint)
	mat.set_shader_parameter("wet_waterline_y", wet_y)
	mat.set_shader_parameter("distance_haze_mix", distance_haze_mix)
	mat.set_shader_parameter("distance_haze_color", Vector3(distance_haze_color.r, distance_haze_color.g, distance_haze_color.b))
	mat.set_shader_parameter("macro_mountain_mode", macro_mountain_mode)
	mat.set_meta(META_MAT_KEY, ckey)
	_mat_cache[ckey] = mat
	return mat


func get_emerald_water_mat(
	radial_mode: bool = false,
	flow_dir: Vector2 = Vector2(0.0, 1.0),
	px_density: float = 20.0,
	foam_w: float = 0.08,
	alpha: float = 0.94
) -> ShaderMaterial:
	var sh := _get_shader(SHADER_R28_WATER_EMERALD if r28_enhanced_mode else SHADER_WATER_EMERALD)
	var mat := ShaderMaterial.new()
	if sh != null:
		mat.shader = sh
	mat.set_shader_parameter("radial_mode", radial_mode)
	mat.set_shader_parameter("flow_dir", flow_dir)
	mat.set_shader_parameter("pixel_density", px_density)
	mat.set_shader_parameter("foam_edge_width", foam_w)
	mat.set_shader_parameter("foam_depth", 0.42)
	mat.set_shader_parameter("world_space_pixels", not radial_mode)
	mat.set_shader_parameter("water_alpha", alpha)
	return mat


func get_waterfall_mat(flow_speed: float = 1.45) -> ShaderMaterial:
	var sh := _get_shader(SHADER_WATERFALL)
	var mat := ShaderMaterial.new()
	if sh != null:
		mat.shader = sh
	mat.set_shader_parameter("flow_speed", flow_speed)
	return mat


func add_godray_beam(
	parent: Node3D,
	bname: String,
	top_pos: Vector3,
	length_m: float,
	radius_top: float,
	radius_bot: float,
	ray_dir: Vector3,
	intensity: float = 0.16
) -> MeshInstance3D:
	var dir := ray_dir.normalized() if ray_dir.length_squared() > 0.0001 else Vector3(0.62, -0.34, -0.71).normalized()
	var safe_len := maxf(1.0, length_m)
	var r_top := maxf(0.15, radius_top)
	var r_bot := maxf(0.25, radius_bot)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 16
	var rings := 6
	for ri in range(rings):
		var v0 := float(ri) / float(rings)
		var v1 := float(ri + 1) / float(rings)
		var y0 := -v0 * safe_len
		var y1 := -v1 * safe_len
		var rad0 := lerpf(r_top, r_bot, v0)
		var rad1 := lerpf(r_top, r_bot, v1)
		for si in range(segs):
			var u0 := float(si) / float(segs)
			var u1 := float(si + 1) / float(segs)
			var a0 := u0 * TAU
			var a1 := u1 * TAU
			var d0 := Vector3(cos(a0), 0.0, sin(a0))
			var d1 := Vector3(cos(a1), 0.0, sin(a1))
			var p00 := Vector3(d0.x * rad0, y0, d0.z * rad0)
			var p10 := Vector3(d1.x * rad0, y0, d1.z * rad0)
			var p01 := Vector3(d0.x * rad1, y1, d0.z * rad1)
			var p11 := Vector3(d1.x * rad1, y1, d1.z * rad1)
			var n0 := d0
			var n1 := d1
			st.set_normal(n0)
			st.set_uv(Vector2(u0, v0))
			st.add_vertex(p00)
			st.set_normal(n1)
			st.set_uv(Vector2(u1, v0))
			st.add_vertex(p10)
			st.set_normal(n1)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(p11)

			st.set_normal(n0)
			st.set_uv(Vector2(u0, v0))
			st.add_vertex(p00)
			st.set_normal(n1)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(p11)
			st.set_normal(n0)
			st.set_uv(Vector2(u0, v1))
			st.add_vertex(p01)

	var mesh := st.commit()
	var mat := ShaderMaterial.new()
	var sh := _get_shader(SHADER_GODRAY)
	if sh != null:
		mat.shader = sh
	mat.set_shader_parameter("intensity", intensity)

	var mi := MeshInstance3D.new()
	mi.name = bname
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED

	# Orient local -Y along ray_dir (so local +Y == -dir)
	var up_axis := -dir
	var ref := Vector3.RIGHT if absf(up_axis.dot(Vector3.RIGHT)) < 0.90 else Vector3.FORWARD
	var x_axis := ref.cross(up_axis).normalized()
	var z_axis := x_axis.cross(up_axis).normalized()
	mi.transform = Transform3D(Basis(x_axis, up_axis, z_axis), top_pos)

	parent.add_child(mi)
	mark_no_batch(mi)
	return mi


# ---------------------------------------------------------------------------
# Spatial-Chunk Per-Material Static Batcher
# ---------------------------------------------------------------------------
func begin_batch(root_parent: Node3D, chunk_size_m: float = 40.0) -> void:
	_batch_active = true
	_batch_root = root_parent
	_chunk_size_m = maxf(8.0, chunk_size_m)
	_pending_meshes.clear()
	_pending_colliders.clear()


func mark_no_batch(node: Node) -> void:
	if node != null:
		node.set_meta(META_NO_BATCH, true)


func set_node_cast_shadow(node: GeometryInstance3D, enabled: bool) -> void:
	if node != null:
		node.cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if enabled
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)


func get_last_batch_stats() -> Dictionary:
	return _last_batch_stats.duplicate(true)


func _is_under_batch_scope(node: Node) -> bool:
	if not _batch_active or _batch_root == null or not is_instance_valid(node):
		return false
	var cur: Node = node
	while cur != null:
		if cur.has_meta(META_NO_BATCH) and bool(cur.get_meta(META_NO_BATCH)):
			return false
		if cur == _batch_root:
			return true
		cur = cur.get_parent()
	return false


func _get_rel_transform(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _is_sprite_shader_path(sh_path: String) -> bool:
	return sh_path == SHADER_SPRITE or sh_path == SHADER_R28_SPRITE


func _canonical_mat_key(mat: Material) -> String:
	if mat == null:
		return "null"
	if mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		var sh_path := sm.shader.resource_path if sm.shader != null else "noshader"
		if _is_sprite_shader_path(sh_path):
			var stex := sm.get_shader_parameter("sprite_tex") as Texture2D
			var stp := str(stex.get_meta(META_TEX_PATH, stex.resource_path)) if stex != null else "none"
			var em := _sp_float(sm, "emissive_strength", 0.0)
			var bb := _sp_bool(sm, "billboard_y", true)
			var hf := _sp_int(sm, "hframes", 1)
			var vf := _sp_int(sm, "vframes", 1)
			var fc := _sp_int(sm, "frame_col", 0)
			var fr := _sp_int(sm, "frame_row", 0)
			var fh := _sp_bool(sm, "flip_h", false)
			var tn_v: Variant = sm.get_shader_parameter("tint")
			var tn: Color = tn_v as Color if tn_v is Color else Color.WHITE
			return "SPR|%s|%s|%.2f|%s|%d,%d,%d,%d|%s|%s" % [
				sh_path, stp, em, str(bb), hf, vf, fc, fr, str(fh), tn.to_html(true)
			]
		if mat.has_meta(META_MAT_KEY):
			return str(mat.get_meta(META_MAT_KEY))
		var atex := sm.get_shader_parameter("albedo_tex") as Texture2D
		var atp := str(atex.get_meta(META_TEX_PATH, atex.resource_path)) if atex != null else "none"
		var uvs: Variant = sm.get_shader_parameter("uv_scale")
		var uv_v: Vector2 = uvs as Vector2 if uvs is Vector2 else Vector2.ONE
		var tint_v: Variant = sm.get_shader_parameter("tint")
		var tint_c: Color = tint_v as Color if tint_v is Color else Color.WHITE
		var ac := _sp_bool(sm, "alpha_cutout", false)
		var em_s := _sp_float(sm, "emissive_strength", 0.0)
		var em_v: Variant = sm.get_shader_parameter("emissive_color")
		var em_c: Color = em_v as Color if em_v is Color else Color(1.0, 0.82, 0.48)
		return "WLD|%s|%s|%.3f,%.3f|%s|%s|%.3f|%s" % [
			sh_path, atp, uv_v.x, uv_v.y, tint_c.to_html(true), str(ac), em_s, em_c.to_html(false)
		]
	if mat.has_meta(META_MAT_KEY):
		return str(mat.get_meta(META_MAT_KEY))
	return "MAT_%d" % mat.get_instance_id()


func _srgb_to_linear_channel(v: float) -> float:
	if v <= 0.04045:
		return v / 12.92
	return pow((v + 0.055) / 1.055, 2.4)


func _srgb_to_linear_color(c: Color) -> Color:
	return Color(
		_srgb_to_linear_channel(c.r),
		_srgb_to_linear_channel(c.g),
		_srgb_to_linear_channel(c.b),
		c.a
	)


func _tex_to_rgba8_image(tex: Texture2D, target_w: int, target_h: int, fit_resize: bool) -> Image:
	var img: Image = tex.get_image() if tex != null else null
	if img == null or img.is_empty():
		var empty_img := Image.create(target_w, target_h, false, Image.FORMAT_RGBA8)
		empty_img.fill(Color(0.76, 0.70, 0.60, 1.0))
		if r28_enhanced_mode and fit_resize:
			empty_img.generate_mipmaps()
		return empty_img
	img = img.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	if img.has_mipmaps():
		img.clear_mipmaps()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	if fit_resize:
		if img.get_width() != target_w or img.get_height() != target_h:
			img.resize(target_w, target_h, Image.INTERPOLATE_NEAREST)
		if r28_enhanced_mode:
			img.generate_mipmaps()
		return img
	var canvas := Image.create(target_w, target_h, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0.0, 0.0, 0.0, 0.0))
	var cw := mini(img.get_width(), target_w)
	var ch := mini(img.get_height(), target_h)
	canvas.blit_rect(img, Rect2i(0, 0, cw, ch), Vector2i(0, 0))
	return canvas


const _NOISE_GLSL := """
float r27_hash31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}
float r27_noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = r27_hash31(i);
	float n100 = r27_hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = r27_hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = r27_hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = r27_hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = r27_hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = r27_hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = r27_hash31(i + vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	return mix(mix(nx00, nx10, f.y), mix(nx01, nx11, f.y), f.z);
}
"""


func _ensure_single_world_shaders() -> void:
	if _world_single_cb_shader != null and _single_shaders_enhanced == r28_enhanced_mode:
		return
	_single_shaders_enhanced = r28_enhanced_mode
	var filter_mode := "filter_nearest_mipmap_anisotropic" if r28_enhanced_mode else "filter_nearest"
	var cb_nrm := "0.78" if r28_enhanced_mode else "1.25"
	var db_nrm := "0.72" if r28_enhanced_mode else "1.18"
	var make_single := func(cull_mode: String, nrm_s: String, rim_s: String, sh_w: String, spec_s: String, rmin_s: String, flip_s: String, has_sway: bool) -> String:
		var sway_u := "uniform float wind_sway : hint_range(0.0, 0.25) = 0.0;" if has_sway else ""
		var sway_v := """
	if (wind_sway > 0.0001) {
		float pin = clamp(UV.y, 0.0, 1.0);
		float gust = sin(TIME * 2.6 + v_world_pos.x * 0.75 + v_world_pos.z * 0.55) * 0.65
			+ cos(TIME * 4.3 + v_world_pos.x * 1.4 - v_world_pos.z * 0.9) * 0.35;
		VERTEX.x += gust * wind_sway * pin;
		VERTEX.z += gust * wind_sway * 0.55 * pin;
	}""" if has_sway else ""
		return """shader_type spatial;
render_mode %s, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
uniform sampler2D albedo_tex : source_color, %s, repeat_enable;
uniform sampler2D normal_tex : hint_normal, %s, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, %s, repeat_enable;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float normal_strength : hint_range(0.0, 2.5) = %s;
uniform bool alpha_cutout = false;
uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.5;
uniform float emissive_strength : hint_range(0.0, 8.0) = 0.0;
uniform vec3 emissive_color : source_color = vec3(1.0, 0.86, 0.56);
uniform float rim_strength : hint_range(0.0, 1.0) = %s;
uniform float shadow_warmth : hint_range(0.0, 1.0) = %s;
%s
varying vec3 v_world_pos;
varying vec3 v_world_normal;
%s
void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);%s
}
void fragment() {
	%s
	vec2 uv = UV * uv_scale;
	vec4 tex = texture(albedo_tex, uv) * tint * COLOR;
	float mn = r27_noise3(v_world_pos * 0.14) * 0.65 + r27_noise3(v_world_pos * 0.37 + vec3(5.3, 2.1, 9.7)) * 0.35;
	tex.rgb *= mix(0.91, 1.08, mn);
	ALBEDO = tex.rgb;
	ALPHA = alpha_cutout ? tex.a : 1.0;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;
	NORMAL_MAP = texture(normal_tex, uv).rgb;
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = clamp(texture(rough_tex, uv).r, %s, 0.98);
	METALLIC = 0.0;
	SPECULAR = %s;
	float sun_face = smoothstep(0.32, 0.88, clamp(dot(normalize(v_world_normal), normalize(-vec3(0.62, -0.34, -0.71))) * 0.5 + 0.5, 0.0, 1.0));
	RIM = rim_strength * sun_face;
	RIM_TINT = 0.68;
	BACKLIGHT = tex.rgb * shadow_warmth;
	float fres = pow(max(0.0001, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0)), 3.2);
	vec3 warm_rim_add = vec3(1.0, 0.86, 0.62) * (fres * rim_strength * sun_face * 0.06);
	EMISSION = tex.rgb * emissive_color * emissive_strength + warm_rim_add;
}
""" % [cull_mode, filter_mode, filter_mode, filter_mode, nrm_s, rim_s, sh_w, sway_u, _NOISE_GLSL, sway_v, flip_s, rmin_s, spec_s]

	_world_single_cb_shader = Shader.new()
	_world_single_cb_shader.code = make_single.call("cull_back", cb_nrm, "0.22", "0.11", "0.34", "0.15", "", false)

	_world_single_db_shader = Shader.new()
	_world_single_db_shader.code = make_single.call("cull_disabled", db_nrm, "0.22", "0.11", "0.24", "0.20", "if (!FRONT_FACING) { NORMAL = -NORMAL; }", true)


func _ensure_batch_world_shaders() -> void:
	if _batch_world_cull_back_mat != null and _batch_shaders_enhanced == r28_enhanced_mode:
		return
	_batch_shaders_enhanced = r28_enhanced_mode
	var filter_mode := "filter_nearest_mipmap_anisotropic" if r28_enhanced_mode else "filter_nearest"
	var cb_nrm := "0.78" if r28_enhanced_mode else "1.25"
	var db_nrm := "0.72" if r28_enhanced_mode else "1.18"
	var make_code := func(cull_mode: String, nrm_s: String, rim_s: String, sh_w: String, spec_s: String, rmin_s: String, flip_s: String, radd_s: String) -> String:
		return """shader_type spatial;
render_mode %s, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
uniform sampler2DArray albedo_arr : source_color, %s, repeat_enable;
uniform sampler2DArray normal_arr : hint_normal, %s, repeat_enable;
uniform sampler2DArray rough_arr : hint_default_white, %s, repeat_enable;
uniform float normal_strength : hint_range(0.0, 2.5) = %s;
uniform vec3 emissive_color : source_color = vec3(1.0, 0.86, 0.56);
uniform float rim_strength : hint_range(0.0, 1.0) = %s;
uniform float shadow_warmth : hint_range(0.0, 1.0) = %s;
varying float v_layer;
varying float v_emissive;
varying vec3 v_world_pos;
varying vec3 v_world_normal;
%s
void vertex() {
	v_layer = UV2.x;
	v_emissive = UV2.y;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	%s
	vec3 uvw = vec3(UV, round(v_layer));
	vec4 tex = texture(albedo_arr, uvw) * COLOR;
	float mn = r27_noise3(v_world_pos * 0.14) * 0.65 + r27_noise3(v_world_pos * 0.37 + vec3(5.3, 2.1, 9.7)) * 0.35;
	tex.rgb *= mix(0.91, 1.08, mn);
	ALBEDO = tex.rgb;
	NORMAL_MAP = texture(normal_arr, uvw).rgb;
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = clamp(texture(rough_arr, uvw).r, %s, 0.98);
	METALLIC = 0.0;
	SPECULAR = %s;
	float sun_face = smoothstep(0.32, 0.88, clamp(dot(normalize(v_world_normal), normalize(-vec3(0.62, -0.34, -0.71))) * 0.5 + 0.5, 0.0, 1.0));
	RIM = rim_strength * sun_face;
	RIM_TINT = 0.68;
	BACKLIGHT = tex.rgb * shadow_warmth;
	float fres = pow(max(0.0001, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0)), 3.2);
	vec3 warm_rim_add = vec3(1.0, 0.86, 0.62) * (fres * rim_strength * sun_face * %s);
	EMISSION = tex.rgb * emissive_color * v_emissive + warm_rim_add;
}
""" % [cull_mode, filter_mode, filter_mode, filter_mode, nrm_s, rim_s, sh_w, _NOISE_GLSL, flip_s, rmin_s, spec_s, radd_s]

	var sh_cb := Shader.new()
	sh_cb.code = make_code.call("cull_back", cb_nrm, "0.22", "0.11", "0.34", "0.15", "", "0.06")
	_batch_world_cull_back_mat = ShaderMaterial.new()
	_batch_world_cull_back_mat.shader = sh_cb
	_batch_world_cull_back_mat.set_meta(META_MAT_KEY, "MEGA_WORLD_CB")

	var sh_db := Shader.new()
	sh_db.code = make_code.call("cull_disabled", db_nrm, "0.22", "0.11", "0.24", "0.20", "if (!FRONT_FACING) { NORMAL = -NORMAL; }", "0.02")
	_batch_world_double_mat = ShaderMaterial.new()
	_batch_world_double_mat.shader = sh_db
	_batch_world_double_mat.set_meta(META_MAT_KEY, "MEGA_WORLD_DB")


func _ensure_batch_prop_shader() -> void:
	if _batch_prop_mat != null and _prop_shaders_enhanced == r28_enhanced_mode:
		return
	_prop_shaders_enhanced = r28_enhanced_mode
	var p_wrap := "0.10" if r28_enhanced_mode else "0.42"
	var p_rim := "0.10" if r28_enhanced_mode else "0.32"
	var p_lift := "0.0" if r28_enhanced_mode else "0.08"
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_lambert_wrap, specular_schlick_ggx;
uniform sampler2DArray prop_arr : source_color, filter_nearest, repeat_disable;
uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.5;
uniform float backlight_wrap : hint_range(0.0, 1.0) = %s;
uniform float rim_strength : hint_range(0.0, 1.0) = %s;
uniform float ambient_lift : hint_range(0.0, 0.4) = %s;
varying float v_layer;
varying float v_emissive;
void vertex() {
	v_layer = UV2.x;
	v_emissive = UV2.y;
}
void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec4 tex = texture(prop_arr, vec3(UV, round(v_layer))) * COLOR;
	ALBEDO = tex.rgb;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;
	ROUGHNESS = 0.88;
	METALLIC = 0.0;
	SPECULAR = 0.06;
	BACKLIGHT = tex.rgb * backlight_wrap;
	RIM = rim_strength;
	RIM_TINT = 0.65;
	float fres = pow(max(0.0001, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0)), 3.0);
	vec3 warm_rim = tex.rgb * vec3(1.05, 0.92, 0.72) * (fres * rim_strength * 0.14);
	EMISSION = tex.rgb * (v_emissive + ambient_lift) + warm_rim;
}
""" % [p_wrap, p_rim, p_lift]
	_batch_prop_mat = ShaderMaterial.new()
	_batch_prop_mat.shader = sh
	_batch_prop_mat.set_meta(META_MAT_KEY, "MEGA_PROP")

	var sh_bb := Shader.new()
	sh_bb.code = """shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_lambert_wrap, specular_schlick_ggx;
uniform sampler2DArray prop_arr : source_color, filter_nearest, repeat_disable;
uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.5;
uniform float backlight_wrap : hint_range(0.0, 1.0) = %s;
uniform float rim_strength : hint_range(0.0, 1.0) = %s;
uniform float ambient_lift : hint_range(0.0, 0.4) = %s;
varying float v_layer;
varying float v_emissive;
void vertex() {
	v_layer = UV2.x;
	v_emissive = UV2.y;
	vec3 cam_right_w = vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z);
	float cr_len = length(cam_right_w);
	vec3 right_w = cr_len > 0.0001 ? (cam_right_w / cr_len) : vec3(1.0, 0.0, 0.0);
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + right_w * CUSTOM0.x;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world_pos, 1.0)).xyz;
	vec3 cam_fwd_w = vec3(INV_VIEW_MATRIX[2].x, 0.0, INV_VIEW_MATRIX[2].z);
	float cf_len = length(cam_fwd_w);
	vec3 fwd_w = cf_len > 0.0001 ? (cam_fwd_w / cf_len) : vec3(0.0, 0.0, 1.0);
	NORMAL = (inverse(MODEL_MATRIX) * vec4(normalize(vec3(fwd_w.x, 0.35, fwd_w.z)), 0.0)).xyz;
}
void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec4 tex = texture(prop_arr, vec3(UV, round(v_layer))) * COLOR;
	ALBEDO = tex.rgb;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;
	ROUGHNESS = 0.88;
	METALLIC = 0.0;
	SPECULAR = 0.06;
	BACKLIGHT = tex.rgb * backlight_wrap;
	RIM = rim_strength;
	RIM_TINT = 0.65;
	float fres = pow(max(0.0001, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0)), 3.0);
	vec3 warm_rim = tex.rgb * vec3(1.05, 0.92, 0.72) * (fres * rim_strength * 0.14);
	EMISSION = tex.rgb * (v_emissive + ambient_lift) + warm_rim;
}
""" % [p_wrap, p_rim, p_lift]
	_batch_prop_bb_mat = ShaderMaterial.new()
	_batch_prop_bb_mat.shader = sh_bb
	_batch_prop_bb_mat.set_meta(META_MAT_KEY, "MEGA_PROP_BB")


func _register_world_tex_layer(atex: Texture2D, ntex: Texture2D, rtex: Texture2D) -> int:
	var ap := str(atex.get_meta(META_TEX_PATH, atex.resource_path)) if atex != null else "none"
	var np := str(ntex.get_meta(META_TEX_PATH, ntex.resource_path)) if ntex != null else "none"
	var rp := str(rtex.get_meta(META_TEX_PATH, rtex.resource_path)) if rtex != null else "none"
	var k := "%s|%s|%s" % [ap, np, rp]
	if _world_layer_map.has(k):
		return int(_world_layer_map[k])
	var idx := _world_albedo_imgs.size()
	_world_albedo_imgs.append(_tex_to_rgba8_image(atex, WORLD_ARR_SIZE, WORLD_ARR_SIZE, true))
	_world_normal_imgs.append(_tex_to_rgba8_image(ntex, WORLD_ARR_SIZE, WORLD_ARR_SIZE, true))
	_world_rough_imgs.append(_tex_to_rgba8_image(rtex, WORLD_ARR_SIZE, WORLD_ARR_SIZE, true))
	_world_layer_map[k] = idx
	_world_arr_dirty = true
	return idx


func _register_prop_tex_layer(ptex: Texture2D) -> Dictionary:
	var pp := str(ptex.get_meta(META_TEX_PATH, ptex.resource_path)) if ptex != null else "none"
	if _prop_layer_map.has(pp):
		return _prop_layer_map[pp] as Dictionary
	var w := ptex.get_width() if ptex != null else 0
	var h := ptex.get_height() if ptex != null else 0
	if ptex == null or w <= 0 or h <= 0 or w > PROP_ARR_SIZE or h > PROP_ARR_SIZE:
		return {}
	var idx := _prop_imgs.size()
	_prop_imgs.append(_tex_to_rgba8_image(ptex, PROP_ARR_SIZE, PROP_ARR_SIZE, false))
	var info := {"layer": idx, "w": w, "h": h}
	_prop_layer_map[pp] = info
	_prop_arr_dirty = true
	return info


func _sync_texture_arrays() -> void:
	if _world_arr_dirty and not _world_albedo_imgs.is_empty():
		_ensure_batch_world_shaders()
		_world_albedo_arr = Texture2DArray.new()
		_world_albedo_arr.create_from_images(_world_albedo_imgs)
		_world_normal_arr = Texture2DArray.new()
		_world_normal_arr.create_from_images(_world_normal_imgs)
		_world_rough_arr = Texture2DArray.new()
		_world_rough_arr.create_from_images(_world_rough_imgs)
		for sm in [_batch_world_cull_back_mat, _batch_world_double_mat]:
			sm.set_shader_parameter("albedo_arr", _world_albedo_arr)
			sm.set_shader_parameter("normal_arr", _world_normal_arr)
			sm.set_shader_parameter("rough_arr", _world_rough_arr)
		_world_arr_dirty = false

	if _prop_arr_dirty and not _prop_imgs.is_empty():
		_ensure_batch_prop_shader()
		_prop_arr = Texture2DArray.new()
		_prop_arr.create_from_images(_prop_imgs)
		_batch_prop_mat.set_shader_parameter("prop_arr", _prop_arr)
		_batch_prop_bb_mat.set_shader_parameter("prop_arr", _prop_arr)
		_prop_arr_dirty = false


func _sp_float(sm: ShaderMaterial, pname: String, def_v: float = 0.0) -> float:
	var v: Variant = sm.get_shader_parameter(pname)
	if v is float or v is int:
		return float(v)
	return def_v


func _sp_int(sm: ShaderMaterial, pname: String, def_v: int = 0) -> int:
	var v: Variant = sm.get_shader_parameter(pname)
	if v is int or v is float:
		return int(v)
	return def_v


func _sp_bool(sm: ShaderMaterial, pname: String, def_v: bool = false) -> bool:
	var v: Variant = sm.get_shader_parameter(pname)
	if v is bool:
		return bool(v)
	return def_v


func _is_world_cb_shader(sh: Shader) -> bool:
	if sh == null:
		return false
	return sh == _world_single_cb_shader or sh.resource_path == SHADER_WORLD_CULL_BACK


func _is_world_db_shader(sh: Shader) -> bool:
	if sh == null:
		return false
	return sh == _world_single_db_shader or sh.resource_path == SHADER_WORLD_DOUBLE


func _classify_for_mega_batch(mat: Material) -> Dictionary:
	if mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		var sh := sm.shader
		var sh_path := sh.resource_path if sh != null else ""
		if _is_world_cb_shader(sh) or _is_world_db_shader(sh):
			var is_dbl := _is_world_db_shader(sh)
			var ac := _sp_bool(sm, "alpha_cutout", false)
			var ws := _sp_float(sm, "wind_sway", 0.0) if is_dbl else 0.0
			var em_s := _sp_float(sm, "emissive_strength", 0.0)
			var em_v: Variant = sm.get_shader_parameter("emissive_color")
			var em_c: Color = em_v as Color if em_v is Color else Color(1.0, 0.86, 0.56)
			var warm_em_ok := (em_s <= 0.001) or (absf(em_c.r - 1.0) < 0.06 and absf(em_c.g - 0.84) < 0.08 and absf(em_c.b - 0.52) < 0.12)
			if not ac and ws <= 0.0001 and warm_em_ok:
				var atex := sm.get_shader_parameter("albedo_tex") as Texture2D
				var ntex := sm.get_shader_parameter("normal_tex") as Texture2D
				var rtex := sm.get_shader_parameter("rough_tex") as Texture2D
				var layer := _register_world_tex_layer(atex, ntex, rtex)
				var uvs_v: Variant = sm.get_shader_parameter("uv_scale")
				var uv_sc: Vector2 = uvs_v as Vector2 if uvs_v is Vector2 else Vector2.ONE
				var tint_v: Variant = sm.get_shader_parameter("tint")
				var tint_c: Color = tint_v as Color if tint_v is Color else Color.WHITE
				return {
					"kind": "mega_world_db" if is_dbl else "mega_world_cb",
					"layer": layer,
					"uv_scale": uv_sc,
					"tint": _srgb_to_linear_color(tint_c),
					"emissive": em_s,
				}
		elif _is_sprite_shader_path(sh_path):
			var bb := _sp_bool(sm, "billboard_y", true)
			var hf := _sp_int(sm, "hframes", 1)
			var vf := _sp_int(sm, "vframes", 1)
			if hf == 1 and vf == 1:
				var ptex := sm.get_shader_parameter("sprite_tex") as Texture2D
				var pinfo := _register_prop_tex_layer(ptex)
				if not pinfo.is_empty():
					var tint_v: Variant = sm.get_shader_parameter("tint")
					var tint_c: Color = tint_v as Color if tint_v is Color else Color.WHITE
					var em_s := _sp_float(sm, "emissive_strength", 0.0)
					return {
						"kind": "mega_prop_bb" if bb else "mega_prop",
						"layer": int(pinfo["layer"]),
						"pw": int(pinfo["w"]),
						"ph": int(pinfo["h"]),
						"tint": _srgb_to_linear_color(tint_c),
						"emissive": em_s,
					}
	return {"kind": "fallback", "mat": mat, "mkey": _canonical_mat_key(mat)}


func _emit_surface_into_bucket(
	st_b: SurfaceTool,
	mi: MeshInstance3D,
	si: int,
	xf: Transform3D,
	flip_wind: bool,
	nrm_basis: Basis,
	desc: Dictionary
) -> void:
	var arrays := mi.mesh.surface_get_arrays(si)
	if arrays.is_empty():
		return
	var v_var: Variant = arrays[Mesh.ARRAY_VERTEX]
	if not (v_var is PackedVector3Array):
		return
	var verts: PackedVector3Array = v_var as PackedVector3Array
	var n_var: Variant = arrays[Mesh.ARRAY_NORMAL]
	var nrms: PackedVector3Array = n_var as PackedVector3Array if (n_var is PackedVector3Array) else PackedVector3Array()
	var u_var: Variant = arrays[Mesh.ARRAY_TEX_UV]
	var uvs: PackedVector2Array = u_var as PackedVector2Array if (u_var is PackedVector2Array) else PackedVector2Array()
	var c_var: Variant = arrays[Mesh.ARRAY_COLOR]
	var cols: PackedColorArray = c_var as PackedColorArray if (c_var is PackedColorArray) else PackedColorArray()
	var idx_var: Variant = arrays[Mesh.ARRAY_INDEX]
	var idxs: PackedInt32Array = idx_var as PackedInt32Array if (idx_var is PackedInt32Array) else PackedInt32Array()
	var has_nrm := nrms.size() == verts.size()
	var has_uv := uvs.size() == verts.size()
	var has_col := cols.size() == verts.size()

	var kind := str(desc["kind"])
	var is_mega := kind != "fallback"
	var is_prop_tex := (kind == "mega_prop" or kind == "mega_prop_bb")
	var uv2_val := Vector2(float(desc.get("layer", 0)), float(desc.get("emissive", 0.0)))
	var v_col := desc.get("tint", Color.WHITE) as Color
	var uv_sc := desc.get("uv_scale", Vector2.ONE) as Vector2
	var pw := float(desc.get("pw", 144))
	var ph := float(desc.get("ph", 144))
	var inset_u := 0.15 / maxf(1.0, pw)
	var inset_v := 0.15 / maxf(1.0, ph)
	var x_scale := xf.basis.get_scale().x

	var emit_vert := func(vi: int) -> void:
		var wn := (nrm_basis * nrms[vi]).normalized() if has_nrm else Vector3.UP
		if flip_wind:
			wn = -wn
		st_b.set_normal(wn)
		if has_uv:
			var u := uvs[vi]
			if is_prop_tex:
				u = Vector2(
					clampf(u.x, inset_u, 1.0 - inset_u) * (pw / float(PROP_ARR_SIZE)),
					clampf(u.y, inset_v, 1.0 - inset_v) * (ph / float(PROP_ARR_SIZE))
				)
			elif kind != "fallback":
				u = u * uv_sc
			st_b.set_uv(u)
		if is_mega:
			st_b.set_uv2(uv2_val)
			st_b.set_color(v_col * cols[vi] if has_col else v_col)
		elif has_col:
			st_b.set_color(cols[vi])
		if kind == "mega_prop_bb":
			st_b.set_custom(0, Color(verts[vi].x * x_scale, 0.0, 0.0, 0.0))
			st_b.add_vertex(xf * Vector3(0.0, verts[vi].y, 0.0))
		else:
			st_b.add_vertex(xf * verts[vi])

	if idxs.size() >= 3:
		for ti in range(idxs.size() / 3):
			var i0 := idxs[ti * 3]
			var i1 := idxs[ti * 3 + (2 if flip_wind else 1)]
			var i2 := idxs[ti * 3 + (1 if flip_wind else 2)]
			emit_vert.call(i0)
			emit_vert.call(i1)
			emit_vert.call(i2)
	else:
		for ti in range(verts.size() / 3):
			var i0 := ti * 3
			var i1 := ti * 3 + (2 if flip_wind else 1)
			var i2 := ti * 3 + (1 if flip_wind else 2)
			emit_vert.call(i0)
			emit_vert.call(i1)
			emit_vert.call(i2)


func _is_dynamic_node_name(node_name: String) -> bool:
	return (
		"Bell" in node_name
		or "Door" in node_name
		or "Hinge" in node_name
		or "HearthFire" in node_name
		or "CamBlock" in node_name
		or "CameraBlock" in node_name
		or "ClosedCol" in node_name
		or "Elevator" in node_name
		or "StopGate" in node_name
		or "Waterwheel" in node_name
		or "Sailboat" in node_name
		or "GodRay" in node_name
	)


func _is_auto_batchable_material(mat: Material) -> bool:
	if mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		var sh := sm.shader
		var sh_path := sh.resource_path if sh != null else ""
		if _is_world_cb_shader(sh):
			return true
		if _is_world_db_shader(sh):
			return _sp_float(sm, "wind_sway", 0.0) <= 0.0001
		if _is_sprite_shader_path(sh_path):
			return _sp_int(sm, "hframes", 1) == 1 and _sp_int(sm, "vframes", 1)
	return false


func _get_effective_surface_mat(mi: MeshInstance3D, si: int) -> Material:
	if mi.material_override != null:
		return mi.material_override
	var surf_ov := mi.get_surface_override_material(si)
	if surf_ov != null:
		return surf_ov
	return mi.mesh.surface_get_material(si)


func _auto_discover_unregistered_static_nodes() -> void:
	var known_m := {}
	for mi in _pending_meshes:
		if is_instance_valid(mi):
			known_m[mi.get_instance_id()] = true
	var known_c := {}
	for sb in _pending_colliders:
		if is_instance_valid(sb):
			known_c[sb.get_instance_id()] = true

	var rigid_groups: Array[Node3D] = []
	var bell_groups: Array[Node3D] = []
	var stack: Array[Node] = [_batch_root]
	var skip_subtrees_check := func(node: Node) -> bool:
		var cur: Node = node
		while cur != null and cur != _batch_root:
			if cur.has_meta(META_NO_BATCH) and bool(cur.get_meta(META_NO_BATCH)):
				return true
			if cur is AnimatableBody3D:
				return true
			if _is_dynamic_node_name(cur.name):
				return true
			cur = cur.get_parent()
		return false

	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		if cur is Node3D and cur != _batch_root:
			var n3 := cur as Node3D
			var nm: String = n3.name
			if nm in [
				"FrontSouthFacadeGroup", "SouthGallery2FBridgeGroup", "UpperRoofGroup",
				"GuildSouthCutawayGroup", "GuildWestCutawayGroup", "GuildUpperRoofGroup",
				"ColossalWindmillRotor",
			]:
				rigid_groups.append(n3)
			elif not (n3 is MeshInstance3D) and (
				nm.ends_with("Bell") or "Bell_" in nm
				or nm.begins_with("BridgeBell") or nm.begins_with("CraftBell")
				or nm.begins_with("LineBell") or nm.begins_with("CliffBell")
			):
				bell_groups.append(n3)
		for ch in cur.get_children():
			stack.append(ch)
		if cur == _batch_root:
			continue
		if cur is MeshInstance3D and not (cur is MultiMeshInstance3D):
			var mi := cur as MeshInstance3D
			if known_m.has(mi.get_instance_id()) or mi.mesh == null or not mi.visible:
				continue
			if "Mist" in mi.name:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var pname: String = str(mi.get_parent().name) if mi.get_parent() != null else ""
			if pname == "R27StaticBatchChunks" or pname == "R26StaticBatchChunks":
				continue
			if skip_subtrees_check.call(mi):
				continue
			var surf_cnt := mi.mesh.get_surface_count()
			var ok_all := surf_cnt > 0
			for si in range(surf_cnt):
				var mat := _get_effective_surface_mat(mi, si)
				if not _is_auto_batchable_material(mat):
					ok_all = false
					break
			if ok_all:
				mi.set_meta(META_BATCH_MESH, true)
				_pending_meshes.append(mi)
				known_m[mi.get_instance_id()] = true
		elif cur is StaticBody3D:
			var sb := cur as StaticBody3D
			if known_c.has(sb.get_instance_id()):
				continue
			var pname: String = str(sb.get_parent().name) if sb.get_parent() != null else ""
			if pname == "R27StaticColliderChunks" or pname == "R26StaticColliderChunks":
				continue
			if skip_subtrees_check.call(sb):
				continue
			sb.set_meta(META_BATCH_COL, true)
			_pending_colliders.append(sb)
			known_c[sb.get_instance_id()] = true

	for rg in rigid_groups:
		if not is_instance_valid(rg):
			continue
		var skips: Array = []
		var rstack: Array[Node] = [rg]
		while not rstack.is_empty():
			var rn: Node = rstack.pop_back() as Node
			if rn != rg and _is_dynamic_node_name(rn.name):
				skips.append(rn)
				continue
			for rch in rn.get_children():
				rstack.append(rch)
		consolidate_rigid_group(rg, skips)

	for bg in bell_groups:
		if not is_instance_valid(bg):
			continue
		var bstack: Array[Node] = [bg]
		while not bstack.is_empty():
			var bn: Node = bstack.pop_back() as Node
			if bn is MeshInstance3D:
				(bn as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for bch in bn.get_children():
				bstack.append(bch)
		consolidate_rigid_group(bg, [], true)


func flush_batch() -> Dictionary:
	var t0_us := Time.get_ticks_usec()
	if not _batch_active or _batch_root == null or not is_instance_valid(_batch_root):
		_batch_active = false
		_pending_meshes.clear()
		_pending_colliders.clear()
		return {"batched": false, "chunk_meshes": 0, "collider_bodies": 0}

	_auto_discover_unregistered_static_nodes()

	var mesh_buckets: Dictionary = {}
	var batched_mesh_nodes: Array[MeshInstance3D] = []
	var source_meshes_count := 0

	for mi in _pending_meshes:
		if not is_instance_valid(mi) or mi.mesh == null or not mi.visible:
			continue
		if not _is_under_batch_scope(mi):
			continue
		var xf := _get_rel_transform(mi, _batch_root)
		var pos := xf.origin
		var cix := int(floor(pos.x / _chunk_size_m))
		var ciz := int(floor(pos.z / _chunk_size_m))
		var shadow_mode := int(mi.cast_shadow)
		var flip_wind := xf.basis.determinant() < 0.0
		var nrm_basis := xf.basis.inverse().transposed()
		var surf_cnt := mi.mesh.get_surface_count()
		if surf_cnt <= 0:
			continue

		for si in range(surf_cnt):
			var mat := _get_effective_surface_mat(mi, si)
			var desc := _classify_for_mega_batch(mat)
			var kind := str(desc["kind"])
			var bkey := "%d|%d|%d|%s" % [
				cix, ciz, shadow_mode,
				kind if kind != "fallback" else str(desc["mkey"])
			]
			var bucket: Dictionary
			if mesh_buckets.has(bkey):
				bucket = mesh_buckets[bkey] as Dictionary
			else:
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				if kind == "mega_prop_bb":
					st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
				bucket = {
					"st": st,
					"kind": kind,
					"mat": desc.get("mat", null),
					"shadow": shadow_mode,
					"cix": cix,
					"ciz": ciz,
					"count": 0,
				}
				mesh_buckets[bkey] = bucket

			_emit_surface_into_bucket(bucket["st"] as SurfaceTool, mi, si, xf, flip_wind, nrm_basis, desc)
			bucket["count"] = int(bucket["count"]) + 1
		source_meshes_count += 1
		batched_mesh_nodes.append(mi)

	_sync_texture_arrays()

	var chunk_vis_root := _batch_root.get_node_or_null("R27StaticBatchChunks") as Node3D
	if chunk_vis_root == null:
		chunk_vis_root = Node3D.new()
		chunk_vis_root.name = "R27StaticBatchChunks"
		_batch_root.add_child(chunk_vis_root)

	var chunk_meshes_created := 0
	for bkey in mesh_buckets.keys():
		var bucket := mesh_buckets[bkey] as Dictionary
		var st := bucket["st"] as SurfaceTool
		var kind := str(bucket["kind"])
		if kind != "mega_prop" and kind != "mega_prop_bb":
			st.generate_tangents()
		var merged_mesh := st.commit()
		if merged_mesh == null or merged_mesh.get_surface_count() == 0:
			continue
		var mat: Material = bucket["mat"] as Material
		if kind == "mega_world_cb":
			mat = _batch_world_cull_back_mat
		elif kind == "mega_world_db":
			mat = _batch_world_double_mat
		elif kind == "mega_prop":
			mat = _batch_prop_mat
		elif kind == "mega_prop_bb":
			mat = _batch_prop_bb_mat
		if mat != null:
			merged_mesh.surface_set_material(0, mat)
		var cmi := MeshInstance3D.new()
		cmi.name = "Chunk_%d_%d_%d" % [int(bucket["cix"]), int(bucket["ciz"]), chunk_meshes_created]
		cmi.mesh = merged_mesh
		cmi.cast_shadow = int(bucket["shadow"]) as GeometryInstance3D.ShadowCastingSetting
		cmi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		if kind == "mega_prop_bb":
			cmi.extra_cull_margin = 2.0
		chunk_vis_root.add_child(cmi)
		chunk_meshes_created += 1

	var col_buckets: Dictionary = {}
	var chunk_col_root := _batch_root.get_node_or_null("R27StaticColliderChunks") as Node3D
	if chunk_col_root == null:
		chunk_col_root = Node3D.new()
		chunk_col_root.name = "R27StaticColliderChunks"
		_batch_root.add_child(chunk_col_root)

	var source_cols_count := 0
	var batched_col_bodies: Array[StaticBody3D] = []
	for sb in _pending_colliders:
		if not is_instance_valid(sb):
			continue
		if not _is_under_batch_scope(sb):
			continue
		var xf := _get_rel_transform(sb, _batch_root)
		var cix := int(floor(xf.origin.x / _chunk_size_m))
		var ciz := int(floor(xf.origin.z / _chunk_size_m))
		var clayer := sb.collision_layer
		var ckey := "%d|%d|%d" % [cix, ciz, clayer]
		var merged_sb: StaticBody3D
		if col_buckets.has(ckey):
			merged_sb = col_buckets[ckey] as StaticBody3D
		else:
			merged_sb = StaticBody3D.new()
			merged_sb.name = "ColChunk_%d_%d_L%d" % [cix, ciz, clayer]
			merged_sb.collision_layer = clayer
			merged_sb.collision_mask = 0
			chunk_col_root.add_child(merged_sb)
			col_buckets[ckey] = merged_sb

		var children := sb.get_children()
		for ch in children:
			if ch is CollisionShape3D:
				var cs := ch as CollisionShape3D
				var cs_xf := xf * cs.transform
				sb.remove_child(cs)
				cs.transform = cs_xf
				merged_sb.add_child(cs)
		source_cols_count += 1
		batched_col_bodies.append(sb)

	for sb in batched_col_bodies:
		if is_instance_valid(sb):
			var p := sb.get_parent()
			if p != null:
				p.remove_child(sb)
			sb.free()

	for i in range(batched_mesh_nodes.size() - 1, -1, -1):
		var mi := batched_mesh_nodes[i]
		if not is_instance_valid(mi):
			continue
		var p := mi.get_parent()
		var survivors := mi.get_children()
		for ch in survivors:
			if ch is Node3D and not (ch.has_meta(META_BATCH_MESH) or ch.has_meta(META_BATCH_COL)):
				var ch3 := ch as Node3D
				var cxf := mi.transform * ch3.transform
				mi.remove_child(ch3)
				if p != null:
					p.add_child(ch3)
					ch3.transform = cxf
		if p != null:
			p.remove_child(mi)
		mi.free()

	_pending_meshes.clear()
	_pending_colliders.clear()
	_batch_active = false

	var elapsed_ms := float(Time.get_ticks_usec() - t0_us) / 1000.0
	_last_batch_stats = {
		"batched": true,
		"chunk_size_m": _chunk_size_m,
		"chunk_meshes": chunk_meshes_created,
		"collider_bodies": col_buckets.size(),
		"source_meshes_batched": source_meshes_count,
		"source_colliders_batched": source_cols_count,
		"elapsed_ms": snappedf(elapsed_ms, 0.1),
	}
	return _last_batch_stats.duplicate(true)


func consolidate_rigid_group(group_root: Node3D, skip_subtrees: Array = [], allow_dynamic_children: bool = false) -> Dictionary:
	if group_root == null or not is_instance_valid(group_root):
		return {"merged_meshes": 0, "source_meshes": 0}
	var collected: Array[MeshInstance3D] = []
	_collect_meshes_recursive(group_root, skip_subtrees, collected, true, allow_dynamic_children)
	if collected.size() <= 1:
		return {"merged_meshes": collected.size(), "source_meshes": collected.size()}

	var buckets: Dictionary = {}
	for mi in collected:
		if mi.mesh == null:
			continue
		var xf := _get_rel_transform(mi, group_root)
		var shadow_mode := int(mi.cast_shadow)
		var flip_wind := xf.basis.determinant() < 0.0
		var nrm_basis := xf.basis.inverse().transposed()
		for si in range(mi.mesh.get_surface_count()):
			var mat := _get_effective_surface_mat(mi, si)
			var desc := _classify_for_mega_batch(mat)
			var kind := str(desc["kind"])
			var bkey := "%d|%s" % [shadow_mode, kind if kind != "fallback" else str(desc["mkey"])]
			var bucket: Dictionary
			if buckets.has(bkey):
				bucket = buckets[bkey] as Dictionary
			else:
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				if kind == "mega_prop_bb":
					st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
				bucket = {"st": st, "kind": kind, "mat": desc.get("mat", null), "shadow": shadow_mode}
				buckets[bkey] = bucket

			_emit_surface_into_bucket(bucket["st"] as SurfaceTool, mi, si, xf, flip_wind, nrm_basis, desc)

	_sync_texture_arrays()

	var merged_cnt := 0
	for bkey in buckets.keys():
		var bucket := buckets[bkey] as Dictionary
		var st := bucket["st"] as SurfaceTool
		var kind := str(bucket["kind"])
		if kind != "mega_prop" and kind != "mega_prop_bb":
			st.generate_tangents()
		var mesh := st.commit()
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		var mat: Material = bucket["mat"] as Material
		if kind == "mega_world_cb":
			mat = _batch_world_cull_back_mat
		elif kind == "mega_world_db":
			mat = _batch_world_double_mat
		elif kind == "mega_prop":
			mat = _batch_prop_mat
		elif kind == "mega_prop_bb":
			mat = _batch_prop_bb_mat
		if mat != null:
			mesh.surface_set_material(0, mat)
		var mmi := MeshInstance3D.new()
		mmi.name = "%s_Merged_%d" % [group_root.name, merged_cnt]
		mmi.mesh = mesh
		mmi.cast_shadow = int(bucket["shadow"]) as GeometryInstance3D.ShadowCastingSetting
		mmi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		if kind == "mega_prop_bb":
			mmi.extra_cull_margin = 2.0
		group_root.add_child(mmi)
		merged_cnt += 1

	for i in range(collected.size() - 1, -1, -1):
		var mi := collected[i]
		if not is_instance_valid(mi):
			continue
		var p := mi.get_parent()
		for ch in mi.get_children():
			if ch is Node3D:
				var ch3 := ch as Node3D
				var cxf := mi.transform * ch3.transform
				mi.remove_child(ch3)
				if p != null:
					p.add_child(ch3)
					ch3.transform = cxf
		if p != null:
			p.remove_child(mi)
		mi.free()

	return {"merged_meshes": merged_cnt, "source_meshes": collected.size()}


func _collect_meshes_recursive(node: Node, skip_subtrees: Array, out: Array[MeshInstance3D], is_root: bool = false, allow_dynamic_children: bool = false) -> void:
	if node in skip_subtrees or (not is_root and not allow_dynamic_children and _is_dynamic_node_name(node.name)):
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if not mi.visible or mi.mesh == null or mi.mesh.get_surface_count() <= 0:
			for ch in node.get_children():
				_collect_meshes_recursive(ch, skip_subtrees, out, false, allow_dynamic_children)
			return
		var mat := _get_effective_surface_mat(mi, 0)
		var merge_ok := true
		if mat is ShaderMaterial:
			var sm := mat as ShaderMaterial
			var sp := sm.shader.resource_path if sm.shader != null else ""
			if sp in [SHADER_WATER_EMERALD, SHADER_R28_WATER_EMERALD, SHADER_WATERFALL, SHADER_GODRAY]:
				merge_ok = false
			elif _is_sprite_shader_path(sp):
				var hf := _sp_int(sm, "hframes", 1)
				var vf := _sp_int(sm, "vframes", 1)
				if hf > 1 or vf > 1:
					merge_ok = false
		elif mat is StandardMaterial3D:
			var std := mat as StandardMaterial3D
			if std.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				merge_ok = false
		if merge_ok:
			out.append(mi)
	for ch in node.get_children():
		_collect_meshes_recursive(ch, skip_subtrees, out, false, allow_dynamic_children)


# ---------------------------------------------------------------------------
# Materials & Assets (R27 Mastered Textures Priority -> R26 -> R25 Fallback)
# ---------------------------------------------------------------------------
func get_world_mat(
	tex_key: String,
	uv_scale: Vector2 = Vector2.ONE,
	tint: Color = Color.WHITE,
	alpha_cutout: bool = false,
	double_sided: bool = false,
	emissive: float = 0.0,
	emissive_color: Color = Color(1.0, 0.86, 0.56)
) -> ShaderMaterial:
	_ensure_fallbacks()
	_ensure_single_world_shaders()
	var clean_key := tex_key.trim_suffix(".png")
	var cache_key := "%s|%.3f,%.3f|%s|%s|%s|%.3f|%s" % [
		clean_key, uv_scale.x, uv_scale.y, tint.to_html(true),
		str(alpha_cutout), str(double_sided), emissive, emissive_color.to_html(false)
	]
	if _mat_cache.has(cache_key):
		return _mat_cache[cache_key] as ShaderMaterial

	var sh := _world_single_db_shader if double_sided else _world_single_cb_shader
	var mat := ShaderMaterial.new()
	if sh != null:
		mat.shader = sh

	var base_p := _resolve_world_tex_path(clean_key + ".png")
	var nrm_p := _resolve_world_tex_path(clean_key + "_normal.png")
	var rgh_p := _resolve_world_tex_path(clean_key + "_rough.png")

	mat.set_shader_parameter("albedo_tex", _load_texture_robust(base_p, _fallback_white, r28_enhanced_mode))
	mat.set_shader_parameter("normal_tex", _load_texture_robust(nrm_p, _fallback_normal, r28_enhanced_mode))
	mat.set_shader_parameter("rough_tex", _load_texture_robust(rgh_p, _fallback_rough, r28_enhanced_mode))
	mat.set_shader_parameter("uv_scale", uv_scale)
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("alpha_cutout", alpha_cutout)
	var nrm_s := (0.72 if double_sided else 0.78) if r28_enhanced_mode else (1.18 if double_sided else 1.25)
	mat.set_shader_parameter("normal_strength", nrm_s)
	mat.set_shader_parameter("shadow_warmth", 0.11)
	mat.set_shader_parameter("emissive_strength", emissive)
	mat.set_shader_parameter("emissive_color", emissive_color)
	mat.set_meta(META_MAT_KEY, cache_key)
	_mat_cache[cache_key] = mat
	return mat


func get_water_mat(
	radial_mode: bool = false,
	flow_dir: Vector2 = Vector2(0.0, 1.0),
	pixel_density: float = 20.0,
	foam_edge_width: float = 0.08,
	_world_space_pixels: bool = true,
	water_alpha: float = 0.94
) -> ShaderMaterial:
	return get_emerald_water_mat(radial_mode, flow_dir, pixel_density, foam_edge_width, water_alpha)


func get_glass_mat(tint: Color = Color(0.76, 0.88, 0.92, 0.24)) -> StandardMaterial3D:
	if _glass_mat != null and tint.is_equal_approx(_glass_mat.albedo_color):
		return _glass_mat
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.12
	m.metallic_specular = 0.65
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if _glass_mat == null:
		_glass_mat = m
	return m


func get_char_sheet_texture(char_key: String) -> Texture2D:
	var fn := char_key + "_sheet.png"
	if r28_enhanced_mode:
		var p28 := R28_CHARS_DIR.path_join(fn)
		if _res_exists_on_disk(p28):
			return _load_texture_robust(p28, _fallback_white)
	var p := _resolve_asset_path(R26_CHARS_DIR, R25_CHARS_DIR, fn)
	return _load_texture_robust(p, _fallback_white)


func get_prop_texture(prop_key: String) -> Texture2D:
	var p := _resolve_asset_path(R26_PROPS_DIR, R25_PROPS_DIR, prop_key + ".png")
	return _load_texture_robust(p, _fallback_white)


func make_sprite_shader_mat(
	tex: Texture2D,
	hframes: int = 6,
	vframes: int = 4,
	emissive: float = 0.0
) -> ShaderMaterial:
	var sh := _get_shader(SHADER_R28_SPRITE if r28_enhanced_mode else SHADER_SPRITE)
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
	if r28_enhanced_mode:
		mat.set_shader_parameter("backlight_wrap", 0.10)
		mat.set_shader_parameter("rim_strength", 0.10)
		mat.set_shader_parameter("ambient_lift", 0.0)
	else:
		mat.set_shader_parameter("backlight_wrap", 0.42)
		mat.set_shader_parameter("ambient_lift", 0.08)
	return mat


func _get_cached_prop_sprite_mat(prop_key: String, billboard_y: bool, emissive: float) -> ShaderMaterial:
	var t := get_prop_texture(prop_key)
	var ckey := "%s|%s|%.3f" % [prop_key, str(billboard_y), emissive]
	if _sprite_mat_cache.has(ckey):
		return _sprite_mat_cache[ckey] as ShaderMaterial
	var m := make_sprite_shader_mat(t, 1, 1, emissive)
	m.set_shader_parameter("billboard_y", billboard_y)
	m.set_meta(META_MAT_KEY, "SPR_" + ckey)
	_sprite_mat_cache[ckey] = m
	return m


# ---------------------------------------------------------------------------
# Procedural Pixel-Density Geometry Helpers (Batch-Aware)
# ---------------------------------------------------------------------------
func _build_uv_box_mesh(size: Vector3, u_tile_m: float, v_tile_m: float, mat: Material) -> ArrayMesh:
	var hx := maxf(0.002, size.x * 0.5)
	var hy := maxf(0.002, size.y * 0.5)
	var hz := maxf(0.002, size.z * 0.5)
	var su := maxf(0.10, u_tile_m)
	var sv := maxf(0.10, v_tile_m)

	var ux := size.x / su
	var uy := size.y / sv
	var uz := size.z / su

	var c := [
		Vector3(-hx, -hy, -hz),
		Vector3( hx, -hy, -hz),
		Vector3( hx,  hy, -hz),
		Vector3(-hx,  hy, -hz),
		Vector3(-hx, -hy,  hz),
		Vector3( hx, -hy,  hz),
		Vector3( hx,  hy,  hz),
		Vector3(-hx,  hy,  hz),
	]

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	_emit_quad_uv(st, c[5], c[6], c[2], c[1], Vector3(1, 0, 0),
		Vector2(0.0, uy), Vector2(0.0, 0.0), Vector2(uz, 0.0), Vector2(uz, uy))
	_emit_quad_uv(st, c[0], c[3], c[7], c[4], Vector3(-1, 0, 0),
		Vector2(0.0, uy), Vector2(0.0, 0.0), Vector2(uz, 0.0), Vector2(uz, uy))
	_emit_quad_uv(st, c[3], c[2], c[6], c[7], Vector3(0, 1, 0),
		Vector2(0.0, 0.0), Vector2(ux, 0.0), Vector2(ux, size.z / sv), Vector2(0.0, size.z / sv))
	_emit_quad_uv(st, c[4], c[5], c[1], c[0], Vector3(0, -1, 0),
		Vector2(0.0, 0.0), Vector2(ux, 0.0), Vector2(ux, size.z / sv), Vector2(0.0, size.z / sv))
	_emit_quad_uv(st, c[4], c[7], c[6], c[5], Vector3(0, 0, 1),
		Vector2(0.0, uy), Vector2(0.0, 0.0), Vector2(ux, 0.0), Vector2(ux, uy))
	_emit_quad_uv(st, c[1], c[2], c[3], c[0], Vector3(0, 0, -1),
		Vector2(0.0, uy), Vector2(0.0, 0.0), Vector2(ux, 0.0), Vector2(ux, uy))

	st.generate_tangents()
	var mesh := st.commit()
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)
	return mesh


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
	var mat := get_world_mat(tex_key, Vector2.ONE, tint, false, false)
	var mesh := _build_uv_box_mesh(size, safe_tile, safe_tile, mat)
	_box_mesh_cache[mesh_key] = mesh
	return mesh


func _make_panel_box_mesh(
	size: Vector3,
	tex_key: String,
	face_u_span: float,
	face_v_span: float,
	tint: Color,
	emissive: float
) -> ArrayMesh:
	var su := maxf(0.10, face_u_span)
	var sv := maxf(0.10, face_v_span)
	var mkey := "%.4f,%.4f,%.4f|%.3f,%.3f|%s|%s|%.3f" % [
		size.x, size.y, size.z, su, sv, tex_key, tint.to_html(true), emissive
	]
	if _panel_mesh_cache.has(mkey):
		return _panel_mesh_cache[mkey] as ArrayMesh
	var mat := get_world_mat(tex_key, Vector2.ONE, tint, false, false, emissive)
	var mesh := _build_uv_box_mesh(size, su, sv, mat)
	_panel_mesh_cache[mkey] = mesh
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


func _register_mesh_for_batch(mi: MeshInstance3D, static_batch: bool) -> void:
	if static_batch and _batch_active and _is_under_batch_scope(mi):
		mi.set_meta(META_BATCH_MESH, true)
		_pending_meshes.append(mi)
	else:
		mi.set_meta(META_NO_BATCH, true)


func _register_collider_for_batch(sb: StaticBody3D, static_batch: bool) -> void:
	if static_batch and _batch_active and _is_under_batch_scope(sb):
		sb.set_meta(META_BATCH_COL, true)
		_pending_colliders.append(sb)
	else:
		sb.set_meta(META_NO_BATCH, true)


func add_textured_box(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	tex_key: String,
	tile_m: float = 4.0,
	tint: Color = Color.WHITE,
	add_collider: bool = true,
	col_layer: int = 2,
	static_batch: bool = true
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = make_box_mesh(size, tex_key, tile_m, tint)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	_register_mesh_for_batch(mi, static_batch)

	if add_collider:
		var eff_layer := col_layer
		if (col_layer & 2) != 0 and size.y >= 2.6:
			eff_layer = col_layer | 128
		var sb := add_box_collider(mi, size, eff_layer, node_name + "_Col")
		_register_collider_for_batch(sb, static_batch)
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
	double_sided: bool = false,
	static_batch: bool = true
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
	_register_mesh_for_batch(mi, static_batch)

	if add_collider:
		var eff_layer := col_layer
		if (col_layer & 2) != 0 and size.y >= 2.6:
			eff_layer = col_layer | 128
		var sb := add_box_collider(mi, size, eff_layer, node_name + "_Col")
		_register_collider_for_batch(sb, static_batch)
	return mi


func add_panel_box(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	tex_key: String,
	face_u_span: float,
	face_v_span: float,
	tint: Color = Color.WHITE,
	emissive: float = 0.0,
	add_collider: bool = false,
	col_layer: int = 2,
	yaw_deg: float = 0.0,
	static_batch: bool = true
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _make_panel_box_mesh(size, tex_key, face_u_span, face_v_span, tint, emissive)
	mi.position = pos
	mi.rotation_degrees.y = yaw_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	_register_mesh_for_batch(mi, static_batch)

	if add_collider:
		var eff_layer := col_layer
		if (col_layer & 2) != 0 and size.y >= 2.6:
			eff_layer = col_layer | 128
		var sb := add_box_collider(mi, size, eff_layer, node_name + "_Col")
		_register_collider_for_batch(sb, static_batch)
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
	col_layer: int = 2,
	static_batch: bool = true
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
	_register_collider_for_batch(sb, static_batch)
	return sb


func add_prop_cutout(
	parent: Node3D,
	node_name: String,
	prop_key: String,
	pos: Vector3,
	width_m: float,
	height_m: float,
	yaw_deg: float = 0.0,
	billboard_y: bool = false,
	emissive: float = 0.0,
	static_batch: bool = true
) -> MeshInstance3D:
	var mat := _get_cached_prop_sprite_mat(prop_key, billboard_y, emissive)

	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.position = pos
	mi.rotation_degrees.y = yaw_deg

	if not billboard_y:
		var hw := width_m * 0.5
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_emit_quad_uv(
			st,
			Vector3(-hw, 0.0, 0.0),
			Vector3(-hw, height_m, 0.0),
			Vector3(hw, height_m, 0.0),
			Vector3(hw, 0.0, 0.0),
			Vector3(0.0, 0.0, 1.0),
			Vector2(0.0, 1.0), Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0)
		)
		st.generate_tangents()
		var mesh := st.commit()
		if mesh != null and mesh.get_surface_count() > 0:
			mesh.surface_set_material(0, mat)
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if emissive < 0.2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		parent.add_child(mi)
		_register_mesh_for_batch(mi, static_batch)
	else:
		var qm := QuadMesh.new()
		qm.size = Vector2(width_m, height_m)
		qm.center_offset = Vector3(0.0, height_m * 0.5, 0.0)
		mi.mesh = qm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (emissive < 0.2 and (width_m >= 0.9 or height_m >= 0.9)) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		parent.add_child(mi)
		_register_mesh_for_batch(mi, static_batch)

	return mi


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
	gable_tex_key: String = "plaster_timber_cream",
	static_batch: bool = true
) -> MeshInstance3D:
	var safe_tile := maxf(0.25, tile_m)
	var hx := width_x * 0.5
	var hz := depth_z * 0.5
	var rh := maxf(0.2, ridge_h)

	var st_roof := SurfaceTool.new()
	st_roof.begin(Mesh.PRIMITIVE_TRIANGLES)

	var st_gable := SurfaceTool.new()
	st_gable.begin(Mesh.PRIMITIVE_TRIANGLES)

	var g_inset := 0.025 if r28_enhanced_mode else 0.0
	var gx := maxf(0.05, hx - g_inset)
	var gz := maxf(0.05, hz - g_inset)

	if ridge_along_x:
		var slope_len := sqrt(hz * hz + rh * rh)
		var u_w := width_x / safe_tile
		var v_s := slope_len / safe_tile
		var n_pos_z := Vector3(0.0, hz, rh).normalized()
		var n_neg_z := Vector3(0.0, hz, -rh).normalized()

		_emit_quad_uv(st_roof,
			Vector3(-hx, 0.0, hz), Vector3(-hx, rh, 0.0), Vector3(hx, rh, 0.0), Vector3(hx, 0.0, hz),
			n_pos_z, Vector2(0.0, v_s), Vector2(0.0, 0.0), Vector2(u_w, 0.0), Vector2(u_w, v_s))
		_emit_quad_uv(st_roof,
			Vector3(hx, 0.0, -hz), Vector3(hx, rh, 0.0), Vector3(-hx, rh, 0.0), Vector3(-hx, 0.0, -hz),
			n_neg_z, Vector2(0.0, v_s), Vector2(0.0, 0.0), Vector2(u_w, 0.0), Vector2(u_w, v_s))

		_emit_tri_uv(st_gable,
			Vector3(gx, 0.0, hz), Vector3(gx, rh, 0.0), Vector3(gx, 0.0, -hz), Vector3(1, 0, 0),
			Vector2(0.0, rh / safe_tile), Vector2(hz / safe_tile, 0.0), Vector2(depth_z / safe_tile, rh / safe_tile))
		_emit_tri_uv(st_gable,
			Vector3(-gx, 0.0, -hz), Vector3(-gx, rh, 0.0), Vector3(-gx, 0.0, hz), Vector3(-1, 0, 0),
			Vector2(0.0, rh / safe_tile), Vector2(hz / safe_tile, 0.0), Vector2(depth_z / safe_tile, rh / safe_tile))
	else:
		var slope_len := sqrt(hx * hx + rh * rh)
		var u_d := depth_z / safe_tile
		var v_s := slope_len / safe_tile
		var n_pos_x := Vector3(rh, hx, 0.0).normalized()
		var n_neg_x := Vector3(-rh, hx, 0.0).normalized()

		_emit_quad_uv(st_roof,
			Vector3(hx, 0.0, hz), Vector3(0.0, rh, hz), Vector3(0.0, rh, -hz), Vector3(hx, 0.0, -hz),
			n_pos_x, Vector2(0.0, v_s), Vector2(0.0, 0.0), Vector2(u_d, 0.0), Vector2(u_d, v_s))
		_emit_quad_uv(st_roof,
			Vector3(-hx, 0.0, -hz), Vector3(0.0, rh, -hz), Vector3(0.0, rh, hz), Vector3(-hx, 0.0, hz),
			n_neg_x, Vector2(0.0, v_s), Vector2(0.0, 0.0), Vector2(u_d, 0.0), Vector2(u_d, v_s))

		_emit_tri_uv(st_gable,
			Vector3(-hx, 0.0, gz), Vector3(0.0, rh, gz), Vector3(hx, 0.0, gz), Vector3(0, 0, 1),
			Vector2(0.0, rh / safe_tile), Vector2(hx / safe_tile, 0.0), Vector2(width_x / safe_tile, rh / safe_tile))
		_emit_tri_uv(st_gable,
			Vector3(hx, 0.0, -gz), Vector3(0.0, rh, -gz), Vector3(-hx, 0.0, -gz), Vector3(0, 0, -1),
			Vector2(0.0, rh / safe_tile), Vector2(hx / safe_tile, 0.0), Vector2(width_x / safe_tile, rh / safe_tile))

	var sx := gx if ridge_along_x else hx
	var sz := hz if ridge_along_x else gz
	_emit_quad_uv(st_gable,
		Vector3(-sx, 0.0, sz), Vector3(sx, 0.0, sz), Vector3(sx, 0.0, -sz), Vector3(-sx, 0.0, -sz),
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
	_register_mesh_for_batch(mi, static_batch)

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
		_register_mesh_for_batch(g_mi, static_batch)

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
		_register_collider_for_batch(sb, static_batch)
	return mi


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
	col_layer: int = 2,
	static_batch: bool = true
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

		_emit_quad_uv(st, p1b, p1t, p0t, p0b, n_mid,
			Vector2(t1 * u_max, v_max), Vector2(t1 * u_max, 0.0),
			Vector2(t0 * u_max, 0.0), Vector2(t0 * u_max, v_max))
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
	_register_mesh_for_batch(mi, static_batch)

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
		_register_collider_for_batch(sb, static_batch)
	return mi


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
	add_collider: bool = true,
	static_batch: bool = true
) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	root.position = center_base
	root.rotation_degrees.y = yaw_deg
	parent.add_child(root)

	var pier_w := maxf(0.45, wall_thick * 0.9)
	var pier_x := open_w * 0.5 + pier_w * 0.5
	var col_h := open_h

	add_textured_box(root, "PierL", Vector3(-pier_x, col_h * 0.5, 0.0), Vector3(pier_w, col_h, wall_thick), tex_key, tile_m, Color.WHITE, add_collider, 2, static_batch)
	add_textured_box(root, "PierR", Vector3(pier_x, col_h * 0.5, 0.0), Vector3(pier_w, col_h, wall_thick), tex_key, tile_m, Color.WHITE, add_collider, 2, static_batch)

	var lintel_h := 0.55
	add_textured_box(root, "Lintel", Vector3(0.0, open_h + lintel_h * 0.5, 0.0), Vector3(open_w + pier_w * 2.0, lintel_h, wall_thick + 0.08), tex_key, tile_m, Color(1.02, 1.00, 0.96), add_collider, 2, static_batch)
	add_textured_box(root, "TrimBeam", Vector3(0.0, open_h + lintel_h + 0.14, 0.0), Vector3(open_w + pier_w * 2.1, 0.28, wall_thick + 0.16), trim_tex_key, tile_m, Color.WHITE, false, 2, static_batch)
	for sgn in [-1.0, 1.0]:
		var brace := add_rotated_textured_box(root, "Corbel_%d" % int(sgn),
			Vector3(sgn * (open_w * 0.5 - 0.18), open_h - 0.26, 0.0),
			Vector3(0.68, 0.24, wall_thick * 0.85), 0.0, trim_tex_key, tile_m, Color.WHITE, false, 2, false, static_batch)
		brace.rotation_degrees.z = sgn * 38.0
	return root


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
	add_ramp_collider: bool = true,
	static_batch: bool = true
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
	var tread_h := minf(0.14, maxf(0.04, step_rise * 0.82))
	for i in range(n_steps):
		var t_mid := (float(i) + 0.5) / float(n_steps)
		var step_top_local := float(i + 1) * step_rise
		var base_top_local := maxf(0.02, step_top_local - tread_h * 0.5)
		_append_box_to_st(st_steps, Vector3(width_m, tread_h, step_run + 0.04),
			Vector3(0.0, step_top_local - tread_h * 0.5, -t_mid * run), safe_tile)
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
	_register_mesh_for_batch(mi_steps, static_batch)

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
	_register_mesh_for_batch(mi_base, static_batch)

	if add_ramp_collider:
		var slope_len := sqrt(run * run + rise * rise)
		var pitch := atan2(rise, run)
		var ramp_thick := 0.28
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
		_register_collider_for_batch(sb, static_batch)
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
