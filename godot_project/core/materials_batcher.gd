extends RefCounted

## Core Spatial-Chunk Mega-Batcher, GLB Mesh Instancer & Procedural Geometry Builder.
## Helper owned by `Materials` (`res://core/materials.gd`).
## NOTE: Intentionally omits `class_name` to prevent cyclic preload dependencies with `Materials`.

const R27_MESHES_DIR: String = "res://assets/round27_nextgen/meshes"

const META_BATCH_MESH: StringName = &"_r27_batch_mesh"
const META_BATCH_COL: StringName = &"_r27_batch_col"
const META_NO_BATCH: StringName = &"_r27_no_batch"
const META_MAT_KEY: StringName = &"_r27_mat_key"
const META_TEX_PATH: StringName = &"_r27_tex_path"

const R36_TEX_DIR: String = "res://assets/round36_battle_cinema/textures"

const SHADER_WATER_EMERALD: String = "res://shaders/round27_nextgen/r27_hd2d_water_emerald.gdshader"
const SHADER_R28_WATER_EMERALD: String = "res://shaders/round28_expanded_city/r28_water_emerald.gdshader"
const SHADER_WATERFALL: String = "res://shaders/round27_nextgen/r27_hd2d_waterfall.gdshader"
const SHADER_GODRAY: String = "res://shaders/round27_nextgen/r27_hd2d_godray.gdshader"

const LAYER_WALKABLE: int = 1
const LAYER_SOLID: int = 2
const LAYER_GUARDRAIL: int = 32
const LAYER_CAMERA_WALL: int = 128

const WORLD_ARR_SIZE: int = 128
const WORLD_1K_ARR_SIZE: int = 1024
const PROP_ARR_SIZE: int = 144

const _PIXEL_AA_GLSL: String = """
vec2 pixel_aa_uv(vec2 uv, vec2 tex_size) {
	vec2 px = uv * tex_size;
	vec2 fw = max(fwidth(px), vec2(0.0001));
	vec2 i = floor(px);
	vec2 f = fract(px);
	vec2 half_w = 0.5 * clamp(fw, vec2(0.001), vec2(1.0));
	vec2 f_aa = clamp(f / (2.0 * half_w), vec2(0.0), vec2(0.5))
		+ clamp((f - (1.0 - half_w)) / (2.0 * half_w), vec2(0.0), vec2(0.5));
	return (i + f_aa) / tex_size;
}
"""

var _mats: RefCounted = null

var _box_mesh_cache: Dictionary = {}
var _panel_mesh_cache: Dictionary = {}
var _glb_scene_cache: Dictionary = {}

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

var _world_1k_layer_map: Dictionary = {}
var _world_1k_albedo_imgs: Array[Image] = []
var _world_1k_normal_imgs: Array[Image] = []
var _world_1k_rough_imgs: Array[Image] = []
var _world_1k_arr_dirty: bool = false
var _world_1k_albedo_arr: Texture2DArray = null
var _world_1k_normal_arr: Texture2DArray = null
var _world_1k_rough_arr: Texture2DArray = null
var _batch_world_1k_cb_mat: ShaderMaterial = null
var _batch_world_1k_db_mat: ShaderMaterial = null

var _prop_layer_map: Dictionary = {}
var _prop_imgs: Array[Image] = []
var _prop_arr_dirty: bool = false
var _prop_arr: Texture2DArray = null
var _batch_prop_mat: ShaderMaterial = null
var _batch_prop_bb_mat: ShaderMaterial = null


func _init(mats: RefCounted = null) -> void:
	_mats = mats


func _resolve_r27_glb_path(mesh_filename: String) -> String:
	if mesh_filename.begins_with("res://"):
		return mesh_filename
	var fn := mesh_filename if mesh_filename.ends_with(".glb") or mesh_filename.ends_with(".gltf") else (mesh_filename + ".glb")
	return R27_MESHES_DIR.path_join(fn)


func has_r27_glb(mesh_filename: String) -> bool:
	return _mats._res_exists_on_disk(_resolve_r27_glb_path(mesh_filename))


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



func _ensure_batch_world_shaders() -> void:
	if _batch_world_cull_back_mat != null and _batch_world_1k_cb_mat != null and _mats._r33_batch_shaders_ready:
		return
	_mats._batch_shaders_enhanced = true
	_mats._r33_batch_shaders_ready = true

	var sh_cb: Shader = Shader.new()
	sh_cb.code = _mats._build_r33_world_shader_code(
		true, "cull_back", "0.58", "0.12", "", false, false, "0.06"
	)
	_batch_world_cull_back_mat = ShaderMaterial.new()
	_batch_world_cull_back_mat.shader = sh_cb
	_batch_world_cull_back_mat.set_shader_parameter("parallax_depth", 0.030)
	_batch_world_cull_back_mat.set_meta(META_MAT_KEY, "R33_MEGA_WORLD_CB")

	var sh_db: Shader = Shader.new()
	sh_db.code = _mats._build_r33_world_shader_code(
		true, "cull_disabled", "0.52", "0.10", "if (!FRONT_FACING) { NORMAL = -NORMAL; }", false, false, "0.02"
	)
	_batch_world_double_mat = ShaderMaterial.new()
	_batch_world_double_mat.shader = sh_db
	_batch_world_double_mat.set_shader_parameter("parallax_depth", 0.028)
	_batch_world_double_mat.set_meta(META_MAT_KEY, "R33_MEGA_WORLD_DB")

	var sh_1k_cb: Shader = Shader.new()
	sh_1k_cb.code = sh_cb.code
	_batch_world_1k_cb_mat = ShaderMaterial.new()
	_batch_world_1k_cb_mat.shader = sh_1k_cb
	_batch_world_1k_cb_mat.set_shader_parameter("normal_strength", 0.80)
	_batch_world_1k_cb_mat.set_shader_parameter("parallax_depth", 0.034)
	_batch_world_1k_cb_mat.set_meta(META_MAT_KEY, "CORE_MEGA_WORLD_1K_CB")

	var sh_1k_db: Shader = Shader.new()
	sh_1k_db.code = sh_db.code
	_batch_world_1k_db_mat = ShaderMaterial.new()
	_batch_world_1k_db_mat.shader = sh_1k_db
	_batch_world_1k_db_mat.set_shader_parameter("normal_strength", 0.56)
	_batch_world_1k_db_mat.set_shader_parameter("parallax_depth", 0.030)
	_batch_world_1k_db_mat.set_meta(META_MAT_KEY, "CORE_MEGA_WORLD_1K_DB")


func _ensure_batch_prop_shader() -> void:
	if _batch_prop_mat != null and _mats._prop_shaders_enhanced:
		return
	_mats._prop_shaders_enhanced = true

	var make_prop_code := func(is_bb: bool) -> String:
		var bb_vert := """
	vec3 cam_right_w = vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z);
	float cr_len = length(cam_right_w);
	vec3 right_w = cr_len > 0.0001 ? (cam_right_w / cr_len) : vec3(1.0, 0.0, 0.0);
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + right_w * CUSTOM0.x;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world_pos, 1.0)).xyz;
	vec3 cam_fwd_w = vec3(INV_VIEW_MATRIX[2].x, 0.0, INV_VIEW_MATRIX[2].z);
	float cf_len = length(cam_fwd_w);
	vec3 fwd_w = cf_len > 0.0001 ? (cam_fwd_w / cf_len) : vec3(0.0, 0.0, 1.0);
	NORMAL = (inverse(MODEL_MATRIX) * vec4(normalize(vec3(fwd_w.x, 0.35, fwd_w.z)), 0.0)).xyz;""" if is_bb else ""

		return """shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_lambert_wrap, specular_schlick_ggx;
uniform sampler2DArray prop_arr : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.5;
uniform float backlight_wrap : hint_range(0.0, 1.0) = 0.10;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.10;
uniform float ambient_lift : hint_range(0.0, 0.4) = 0.0;
varying float v_layer;
varying float v_emissive;
%s
void vertex() {
	v_layer = UV2.x;
	v_emissive = UV2.y;%s
}
void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec2 tsize = max(vec2(textureSize(prop_arr, 0).xy), vec2(1.0));
	vec2 aa_uv = pixel_aa_uv(UV, tsize);
	vec4 tex = textureGrad(prop_arr, vec3(aa_uv, round(v_layer)), dFdx(UV), dFdy(UV)) * COLOR;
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
""" % [_PIXEL_AA_GLSL, bb_vert]

	var sh := Shader.new()
	sh.code = make_prop_code.call(false)
	_batch_prop_mat = ShaderMaterial.new()
	_batch_prop_mat.shader = sh
	_batch_prop_mat.set_meta(META_MAT_KEY, "R29_MEGA_PROP")

	var sh_bb := Shader.new()
	sh_bb.code = make_prop_code.call(true)
	_batch_prop_bb_mat = ShaderMaterial.new()
	_batch_prop_bb_mat.shader = sh_bb
	_batch_prop_bb_mat.set_meta(META_MAT_KEY, "R29_MEGA_PROP_BB")


func _register_world_tex_layer(atex: Texture2D, ntex: Texture2D, rtex: Texture2D) -> int:
	var ap := str(atex.get_meta(META_TEX_PATH, atex.resource_path)) if atex != null else "none"
	var np := str(ntex.get_meta(META_TEX_PATH, ntex.resource_path)) if ntex != null else "none"
	var rp := str(rtex.get_meta(META_TEX_PATH, rtex.resource_path)) if rtex != null else "none"
	var k := "%s|%s|%s" % [ap, np, rp]
	if _world_layer_map.has(k):
		return int(_world_layer_map[k])
	var idx := _world_albedo_imgs.size()
	_world_albedo_imgs.append(_mats._tex_to_rgba8_image(atex, WORLD_ARR_SIZE, WORLD_ARR_SIZE, true))
	_world_normal_imgs.append(_mats._tex_to_rgba8_image(ntex, WORLD_ARR_SIZE, WORLD_ARR_SIZE, true))
	_world_rough_imgs.append(_mats._tex_to_rgba8_image(rtex, WORLD_ARR_SIZE, WORLD_ARR_SIZE, true))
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
	_prop_imgs.append(_mats._tex_to_rgba8_image(ptex, PROP_ARR_SIZE, PROP_ARR_SIZE, false))
	var info := {"layer": idx, "w": w, "h": h}
	_prop_layer_map[pp] = info
	_prop_arr_dirty = true
	return info



func _register_world_1k_tex_layer(atex: Texture2D, ntex: Texture2D, rtex: Texture2D) -> int:
	var ap := str(atex.get_meta(META_TEX_PATH, atex.resource_path)) if atex != null else "none"
	var np := str(ntex.get_meta(META_TEX_PATH, ntex.resource_path)) if ntex != null else "none"
	var rp := str(rtex.get_meta(META_TEX_PATH, rtex.resource_path)) if rtex != null else "none"
	var k := "%s|%s|%s" % [ap, np, rp]
	if _world_1k_layer_map.has(k):
		return int(_world_1k_layer_map[k])
	var idx := _world_1k_albedo_imgs.size()
	_world_1k_albedo_imgs.append(_mats._tex_to_rgba8_image(atex, WORLD_1K_ARR_SIZE, WORLD_1K_ARR_SIZE, true))
	_world_1k_normal_imgs.append(_mats._tex_to_rgba8_image(ntex, WORLD_1K_ARR_SIZE, WORLD_1K_ARR_SIZE, true))
	_world_1k_rough_imgs.append(_mats._tex_to_rgba8_image(rtex, WORLD_1K_ARR_SIZE, WORLD_1K_ARR_SIZE, true))
	_world_1k_layer_map[k] = idx
	_world_1k_arr_dirty = true
	return idx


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

	if _world_1k_arr_dirty and not _world_1k_albedo_imgs.is_empty():
		_ensure_batch_world_shaders()
		_world_1k_albedo_arr = Texture2DArray.new()
		_world_1k_albedo_arr.create_from_images(_world_1k_albedo_imgs)
		_world_1k_normal_arr = Texture2DArray.new()
		_world_1k_normal_arr.create_from_images(_world_1k_normal_imgs)
		_world_1k_rough_arr = Texture2DArray.new()
		_world_1k_rough_arr.create_from_images(_world_1k_rough_imgs)
		for sm1k in [_batch_world_1k_cb_mat, _batch_world_1k_db_mat]:
			sm1k.set_shader_parameter("albedo_arr", _world_1k_albedo_arr)
			sm1k.set_shader_parameter("normal_arr", _world_1k_normal_arr)
			sm1k.set_shader_parameter("rough_arr", _world_1k_rough_arr)
		_world_1k_arr_dirty = false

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



func _classify_for_mega_batch(mat: Material) -> Dictionary:
	if mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		var sh := sm.shader
		var sh_path := sh.resource_path if sh != null else ""
		if _mats._smooth_prop_single_shader != null and sh == _mats._smooth_prop_single_shader:
			var ptex0 := sm.get_shader_parameter("sprite_tex") as Texture2D
			var pinfo0 := _register_prop_tex_layer(ptex0)
			if not pinfo0.is_empty():
				var tint0_v: Variant = sm.get_shader_parameter("tint")
				var tint0_c: Color = tint0_v as Color if tint0_v is Color else Color.WHITE
				var bb0 := _sp_bool(sm, "billboard_y", true)
				var em0_s := _sp_float(sm, "emissive_strength", 0.0)
				return {
					"kind": "mega_prop_bb" if bb0 else "mega_prop",
					"layer": int(pinfo0["layer"]),
					"pw": int(pinfo0["w"]),
					"ph": int(pinfo0["h"]),
					"tint": _mats._srgb_to_linear_color(tint0_c),
					"emissive": em0_s,
				}
		if _mats._is_world_cb_shader(sh) or _mats._is_world_db_shader(sh):
			var is_dbl: bool = bool(_mats._is_world_db_shader(sh))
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
				var ap: String = str(atex.get_meta(META_TEX_PATH, atex.resource_path)) if atex != null else ""
				var uvs_v: Variant = sm.get_shader_parameter("uv_scale")
				var uv_sc: Vector2 = uvs_v as Vector2 if uvs_v is Vector2 else Vector2.ONE
				var tint_v: Variant = sm.get_shader_parameter("tint")
				var tint_c: Color = tint_v as Color if tint_v is Color else Color.WHITE
				var is_1k_r36: bool = (R36_TEX_DIR in ap) and atex != null and atex.get_width() >= 512
				if is_1k_r36:
					var layer1k := _register_world_1k_tex_layer(atex, ntex, rtex)
					return {
						"kind": "mega_world_1k_db" if is_dbl else "mega_world_1k_cb",
						"layer": layer1k,
						"uv_scale": uv_sc,
						"tint": _mats._srgb_to_linear_color(tint_c),
						"emissive": em_s,
					}
				var layer := _register_world_tex_layer(atex, ntex, rtex)
				return {
					"kind": "mega_world_db" if is_dbl else "mega_world_cb",
					"layer": layer,
					"uv_scale": uv_sc,
					"tint": _mats._srgb_to_linear_color(tint_c),
					"emissive": em_s,
				}
		elif _mats._is_sprite_shader_path(sh_path):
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
						"tint": _mats._srgb_to_linear_color(tint_c),
						"emissive": em_s,
					}
	return {"kind": "fallback", "mat": mat, "mkey": _mats._canonical_mat_key(mat)}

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


func _is_inside_static_3d_door(node: Node) -> bool:
	var p: Node = node
	while p != null:
		if String(p.name).ends_with("3DDoor"):
			return true
		p = p.get_parent()
	return false


func _is_dynamic_node_name(node_name: String) -> bool:
	return (
		"Bell" in node_name
		or "DoorLeaf" in node_name
		or "DoorPivot" in node_name
		or "AutoDoor" in node_name
		or "_Door_" in node_name
		or "GateOpenDoor" in node_name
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
		if _mats._smooth_prop_single_shader != null and sm.shader == _mats._smooth_prop_single_shader:
			return true
		var sh := sm.shader
		if _mats._is_world_cb_shader(sh) or _mats._is_world_db_shader(sh):
			return not _sp_bool(sm, "alpha_cutout", false) and _sp_float(sm, "wind_sway", 0.0) <= 0.0001
		var sp := sh.resource_path if sh != null else ""
		if _mats._is_sprite_shader_path(sp):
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
			if _is_dynamic_node_name(cur.name) and not _is_inside_static_3d_door(cur):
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
			if rn != rg and _is_dynamic_node_name(rn.name) and not _is_inside_static_3d_door(rn):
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
		elif kind == "mega_world_1k_cb":
			mat = _batch_world_1k_cb_mat
		elif kind == "mega_world_1k_db":
			mat = _batch_world_1k_db_mat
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
	return consolidate_mesh_list(group_root, collected, "%s_Merged" % group_root.name, 1)


func consolidate_mesh_list(group_root: Node3D, collected: Array[MeshInstance3D], out_prefix: String = "", min_bucket_items: int = 1) -> Dictionary:
	if group_root == null or not is_instance_valid(group_root):
		return {"merged_meshes": 0, "source_meshes": 0}
	var need_cnt: int = maxi(1, min_bucket_items)
	if collected.size() <= 1 or collected.size() < need_cnt:
		return {"merged_meshes": 0, "source_meshes": collected.size()}

	var buckets: Dictionary = {}
	for mi: MeshInstance3D in collected:
		if mi == null or not is_instance_valid(mi) or mi.mesh == null:
			continue
		var sc: int = mi.mesh.get_surface_count()
		if sc <= 0 or (need_cnt >= 2 and sc != 1):
			continue
		var xf := _get_rel_transform(mi, group_root)
		var shadow_mode := int(mi.cast_shadow)
		var flip_wind := xf.basis.determinant() < 0.0
		var nrm_basis := xf.basis.inverse().transposed()
		for si in range(sc):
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
				bucket = {"st": st, "kind": kind, "mat": desc.get("mat", null), "shadow": shadow_mode, "items": [] as Array[MeshInstance3D]}
				buckets[bkey] = bucket

			_emit_surface_into_bucket(bucket["st"] as SurfaceTool, mi, si, xf, flip_wind, nrm_basis, desc)
			var b_items: Array[MeshInstance3D] = bucket["items"] as Array[MeshInstance3D]
			if not (mi in b_items):
				b_items.append(mi)

	_sync_texture_arrays()

	var merged_cnt := 0
	var pfx: String = out_prefix if not out_prefix.is_empty() else ("%s_Merged" % group_root.name)
	var merged_sources: Array[MeshInstance3D] = []
	for bkey in buckets.keys():
		var bucket := buckets[bkey] as Dictionary
		var b_items: Array[MeshInstance3D] = bucket["items"] as Array[MeshInstance3D]
		if need_cnt >= 2 and b_items.size() < need_cnt:
			continue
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
		elif kind == "mega_world_1k_cb":
			mat = _batch_world_1k_cb_mat
		elif kind == "mega_world_1k_db":
			mat = _batch_world_1k_db_mat
		elif kind == "mega_prop":
			mat = _batch_prop_mat
		elif kind == "mega_prop_bb":
			mat = _batch_prop_bb_mat
		if mat != null:
			mesh.surface_set_material(0, mat)
		var mmi := MeshInstance3D.new()
		mmi.name = "%s_%d" % [pfx, merged_cnt]
		mmi.mesh = mesh
		mmi.cast_shadow = int(bucket["shadow"]) as GeometryInstance3D.ShadowCastingSetting
		mmi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		if kind == "mega_prop_bb":
			mmi.extra_cull_margin = 2.0
		group_root.add_child(mmi)
		merged_cnt += 1
		for src_mi: MeshInstance3D in b_items:
			if not (src_mi in merged_sources):
				merged_sources.append(src_mi)

	for i in range(merged_sources.size() - 1, -1, -1):
		var mi := merged_sources[i]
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

	return {"merged_meshes": merged_cnt, "source_meshes": merged_sources.size()}


func _collect_meshes_recursive(node: Node, skip_subtrees: Array, out: Array[MeshInstance3D], is_root: bool = false, allow_dynamic_children: bool = false) -> void:
	if node in skip_subtrees or (not is_root and not allow_dynamic_children and _is_dynamic_node_name(node.name) and not _is_inside_static_3d_door(node)):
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
			elif _mats._is_sprite_shader_path(sp):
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
	var mat: ShaderMaterial = _mats.get_world_mat(tex_key, Vector2.ONE, tint, false, false) as ShaderMaterial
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
	var mat: ShaderMaterial = _mats.get_world_mat(tex_key, Vector2.ONE, tint, false, false, emissive) as ShaderMaterial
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
		mi.material_override = _mats.get_world_mat(tex_key, Vector2.ONE, tint, false, true)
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
	var mat: ShaderMaterial = _mats._get_cached_prop_sprite_mat(prop_key, billboard_y, emissive) as ShaderMaterial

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

	var g_inset := 0.025 if bool(_mats.get("r28_enhanced_mode")) else 0.0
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
		roof_mesh.surface_set_material(0, _mats.get_world_mat(tex_key, Vector2.ONE, tint, false, true))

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
		gable_mesh.surface_set_material(0, _mats.get_world_mat(gable_tex_key, Vector2.ONE, tint, false, false))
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
		mesh.surface_set_material(0, _mats.get_world_mat(tex_key, Vector2.ONE, tint, false, false))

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
		m_steps.surface_set_material(0, _mats.get_world_mat(tread_tex, Vector2.ONE, Color.WHITE, false, false))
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
		m_base.surface_set_material(0, _mats.get_world_mat(riser_tex, Vector2.ONE, Color(0.95, 0.93, 0.90), false, false))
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

func _build_annulus_sector_mesh(
	r_inner: float,
	r_outer: float,
	y_bot: float,
	y_top: float,
	ang0_rad: float,
	ang1_rad: float,
	segs: int,
	tile_m: float,
	uv_radial: bool,
	mat: Material
) -> ArrayMesh:
	var r_in := maxf(0.0, minf(r_inner, r_outer))
	var r_out := maxf(r_in + 0.04, maxf(r_inner, r_outer))
	var safe_tile := maxf(0.25, tile_m)
	var n_segs := maxi(3, segs)
	var span := ang1_rad - ang0_rad
	var full_circle := absf(span - TAU) < 0.002

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var arc_len_mid := ((r_in + r_out) * 0.5) * absf(span)
	var rad_span := r_out - r_in
	var height := y_top - y_bot
	var v_h := maxf(0.10, height / safe_tile)

	for i in range(n_segs):
		var t0 := float(i) / float(n_segs)
		var t1 := float(i + 1) / float(n_segs)
		var a0 := lerpf(ang0_rad, ang1_rad, t0)
		var a1 := lerpf(ang0_rad, ang1_rad, t1)
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))

		var o0_t := Vector3(d0.x * r_out, y_top, d0.z * r_out)
		var o1_t := Vector3(d1.x * r_out, y_top, d1.z * r_out)
		var o0_b := Vector3(d0.x * r_out, y_bot, d0.z * r_out)
		var o1_b := Vector3(d1.x * r_out, y_bot, d1.z * r_out)

		var u_arc0 := t0 * (arc_len_mid / safe_tile)
		var u_arc1 := t1 * (arc_len_mid / safe_tile)
		var u_out0 := t0 * (r_out * absf(span) / safe_tile)
		var u_out1 := t1 * (r_out * absf(span) / safe_tile)
		var u_in0 := t0 * (r_in * absf(span) / safe_tile)
		var u_in1 := t1 * (r_in * absf(span) / safe_tile)

		if r_in <= 0.001:
			var c_t := Vector3(0.0, y_top, 0.0)
			var c_b := Vector3(0.0, y_bot, 0.0)
			var uv_c := Vector2(u_arc0, 0.0) if uv_radial else Vector2(0.0, 0.0)
			var uv_o0 := Vector2(u_arc0, rad_span / safe_tile) if uv_radial else Vector2(o0_t.x / safe_tile, o0_t.z / safe_tile)
			var uv_o1 := Vector2(u_arc1, rad_span / safe_tile) if uv_radial else Vector2(o1_t.x / safe_tile, o1_t.z / safe_tile)
			_emit_tri_uv(st, c_t, o0_t, o1_t, Vector3(0.0, 1.0, 0.0), uv_c, uv_o0, uv_o1)
			_emit_tri_uv(st, c_b, o1_b, o0_b, Vector3(0.0, -1.0, 0.0), uv_c, uv_o1, uv_o0)
		else:
			var i0_t := Vector3(d0.x * r_in, y_top, d0.z * r_in)
			var i1_t := Vector3(d1.x * r_in, y_top, d1.z * r_in)
			var i0_b := Vector3(d0.x * r_in, y_bot, d0.z * r_in)
			var i1_b := Vector3(d1.x * r_in, y_bot, d1.z * r_in)

			var uv_i0 := Vector2(u_arc0, 0.0) if uv_radial else Vector2(i0_t.x / safe_tile, i0_t.z / safe_tile)
			var uv_o0 := Vector2(u_arc0, rad_span / safe_tile) if uv_radial else Vector2(o0_t.x / safe_tile, o0_t.z / safe_tile)
			var uv_o1 := Vector2(u_arc1, rad_span / safe_tile) if uv_radial else Vector2(o1_t.x / safe_tile, o1_t.z / safe_tile)
			var uv_i1 := Vector2(u_arc1, 0.0) if uv_radial else Vector2(i1_t.x / safe_tile, i1_t.z / safe_tile)

			_emit_quad_uv(st, i0_t, o0_t, o1_t, i1_t, Vector3(0.0, 1.0, 0.0), uv_i0, uv_o0, uv_o1, uv_i1)
			_emit_quad_uv(st, i1_b, o1_b, o0_b, i0_b, Vector3(0.0, -1.0, 0.0), uv_i1, uv_o1, uv_o0, uv_i0)

			var n_in := -((d0 + d1) * 0.5).normalized()
			_emit_quad_uv(
				st, i0_b, i0_t, i1_t, i1_b, n_in,
				Vector2(u_in0, v_h), Vector2(u_in0, 0.0), Vector2(u_in1, 0.0), Vector2(u_in1, v_h)
			)

		var n_out := ((d0 + d1) * 0.5).normalized()
		_emit_quad_uv(
			st, o1_b, o1_t, o0_t, o0_b, n_out,
			Vector2(u_out1, v_h), Vector2(u_out1, 0.0), Vector2(u_out0, 0.0), Vector2(u_out0, v_h)
		)

	if not full_circle:
		var d_s := Vector3(cos(ang0_rad), 0.0, sin(ang0_rad))
		var d_e := Vector3(cos(ang1_rad), 0.0, sin(ang1_rad))
		var n_start := Vector3(sin(ang0_rad), 0.0, -cos(ang0_rad)).normalized()
		var n_end := Vector3(-sin(ang1_rad), 0.0, cos(ang1_rad)).normalized()
		var v_r := maxf(0.10, rad_span / safe_tile)

		var si_t := Vector3(d_s.x * r_in, y_top, d_s.z * r_in)
		var si_b := Vector3(d_s.x * r_in, y_bot, d_s.z * r_in)
		var so_t := Vector3(d_s.x * r_out, y_top, d_s.z * r_out)
		var so_b := Vector3(d_s.x * r_out, y_bot, d_s.z * r_out)
		_emit_quad_uv(st, so_b, so_t, si_t, si_b, n_start,
			Vector2(0.0, v_h), Vector2(0.0, 0.0), Vector2(v_r, 0.0), Vector2(v_r, v_h))

		var ei_t := Vector3(d_e.x * r_in, y_top, d_e.z * r_in)
		var ei_b := Vector3(d_e.x * r_in, y_bot, d_e.z * r_in)
		var eo_t := Vector3(d_e.x * r_out, y_top, d_e.z * r_out)
		var eo_b := Vector3(d_e.x * r_out, y_bot, d_e.z * r_out)
		_emit_quad_uv(st, ei_b, ei_t, eo_t, eo_b, n_end,
			Vector2(0.0, v_h), Vector2(0.0, 0.0), Vector2(v_r, 0.0), Vector2(v_r, v_h))

	st.generate_tangents()
	var mesh := st.commit()
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)
	return mesh


func add_annulus_sector(
	parent: Node3D,
	node_name: String,
	center_y: float,
	r_inner: float,
	r_outer: float,
	thickness: float,
	ang0_deg: float,
	ang1_deg: float,
	segs: int,
	tex_key: String,
	tile_m: float = 4.0,
	tint: Color = Color.WHITE,
	add_col: bool = true,
	col_layer: int = LAYER_WALKABLE,
	uv_radial: bool = false
) -> MeshInstance3D:
	var a_min_deg := minf(ang0_deg, ang1_deg)
	var a_max_deg := maxf(ang0_deg, ang1_deg)
	if absf(a_max_deg - a_min_deg) < 0.1:
		a_max_deg = a_min_deg + 1.0
	var ang0 := deg_to_rad(a_min_deg)
	var ang1 := deg_to_rad(a_max_deg)
	var thick := maxf(0.04, thickness)
	var r_in := maxf(0.0, minf(r_inner, r_outer))
	var r_out := maxf(r_in + 0.04, maxf(r_inner, r_outer))
	var n_segs := maxi(3, segs)

	var mat: ShaderMaterial = _mats.get_world_mat(tex_key, Vector2.ONE, tint, false, false) as ShaderMaterial
	var _ignored_uv_radial: bool = uv_radial
	var mesh := _build_annulus_sector_mesh(r_in, r_out, -thick, 0.0, ang0, ang1, n_segs, tile_m, false, mat)

	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = Vector3(0.0, center_y, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	_register_mesh_for_batch(mi, true)

	if add_col:
		var sb := StaticBody3D.new()
		sb.name = node_name + "_Col"
		sb.collision_layer = col_layer
		sb.collision_mask = 0
		var full_circle := absf((ang1 - ang0) - TAU) < 0.002
		if r_in <= 0.001 and full_circle:
			var cs := CollisionShape3D.new()
			var cy := CylinderShape3D.new()
			cy.radius = r_out
			cy.height = thick
			cs.shape = cy
			cs.position = Vector3(0.0, -thick * 0.5, 0.0)
			sb.add_child(cs)
		else:
			for i in range(n_segs):
				var t0 := float(i) / float(n_segs)
				var t1 := float(i + 1) / float(n_segs)
				var a0 := lerpf(ang0, ang1, t0)
				var a1 := lerpf(ang0, ang1, t1)
				var d0 := Vector3(cos(a0), 0.0, sin(a0))
				var d1 := Vector3(cos(a1), 0.0, sin(a1))
				var pts := PackedVector3Array()
				if r_in <= 0.001:
					pts = PackedVector3Array([
						Vector3(0.0, 0.0, 0.0), d0 * r_out, d1 * r_out,
						Vector3(0.0, -thick, 0.0), d0 * r_out + Vector3(0.0, -thick, 0.0), d1 * r_out + Vector3(0.0, -thick, 0.0)
					])
				else:
					pts = PackedVector3Array([
						d0 * r_in, d0 * r_out, d1 * r_out, d1 * r_in,
						d0 * r_in + Vector3(0.0, -thick, 0.0),
						d0 * r_out + Vector3(0.0, -thick, 0.0),
						d1 * r_out + Vector3(0.0, -thick, 0.0),
						d1 * r_in + Vector3(0.0, -thick, 0.0),
					])
				var shp := ConvexPolygonShape3D.new()
				shp.points = pts
				var cs := CollisionShape3D.new()
				cs.name = "SecCol_%d" % i
				cs.shape = shp
				sb.add_child(cs)
		mi.add_child(sb)
		_register_collider_for_batch(sb, true)

	return mi


func add_curved_wall(
	parent: Node3D,
	node_name: String,
	base_y: float,
	radius: float,
	wall_thickness: float,
	height: float,
	ang0_deg: float,
	ang1_deg: float,
	segs: int,
	tex_key: String,
	tile_m: float = 4.0,
	tint: Color = Color.WHITE,
	add_col: bool = true,
	col_layer: int = LAYER_SOLID,
	with_cap: bool = true,
	cap_tex: String = "curb_stone"
) -> Node3D:
	var a_min_deg := minf(ang0_deg, ang1_deg)
	var a_max_deg := maxf(ang0_deg, ang1_deg)
	if absf(a_max_deg - a_min_deg) < 0.1:
		a_max_deg = a_min_deg + 1.0
	var ang0 := deg_to_rad(a_min_deg)
	var ang1 := deg_to_rad(a_max_deg)
	var n_segs := maxi(3, segs)
	var h := maxf(0.10, height)
	var wt := maxf(0.12, wall_thickness)
	var r_in := maxf(0.10, radius - wt * 0.5)
	var r_out := radius + wt * 0.5

	var root := Node3D.new()
	root.name = node_name
	root.position = Vector3(0.0, base_y, 0.0)
	parent.add_child(root)

	var cap_h := 0.16 if (with_cap and h > 0.36) else 0.0
	var body_top := h - cap_h

	var wall_mat: ShaderMaterial = _mats.get_world_mat(tex_key, Vector2.ONE, tint, false, false) as ShaderMaterial
	var wall_mesh := _build_annulus_sector_mesh(r_in, r_out, 0.0, body_top, ang0, ang1, n_segs, tile_m, true, wall_mat)
	var mi := MeshInstance3D.new()
	mi.name = "WallBody"
	mi.mesh = wall_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	root.add_child(mi)
	_register_mesh_for_batch(mi, true)

	if cap_h > 0.001:
		var cap_mat: ShaderMaterial = _mats.get_world_mat(cap_tex, Vector2.ONE, tint, false, false) as ShaderMaterial
		var cap_mesh := _build_annulus_sector_mesh(maxf(0.05, r_in - 0.06), r_out + 0.06, body_top, h, ang0, ang1, n_segs, tile_m, true, cap_mat)
		var cap_mi := MeshInstance3D.new()
		cap_mi.name = "WallCap"
		cap_mi.mesh = cap_mesh
		cap_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		cap_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		root.add_child(cap_mi)
		_register_mesh_for_batch(cap_mi, true)

	if add_col:
		var eff_layer := col_layer
		if (col_layer & LAYER_SOLID) != 0 and h >= 2.6:
			eff_layer = col_layer | LAYER_CAMERA_WALL
		var sb := StaticBody3D.new()
		sb.name = node_name + "_Col"
		sb.collision_layer = eff_layer
		sb.collision_mask = 0
		for i in range(n_segs):
			var a_s := lerpf(ang0, ang1, float(i) / float(n_segs))
			var a_e := lerpf(ang0, ang1, float(i + 1) / float(n_segs))
			var a_mid := (a_s + a_e) * 0.5
			var da := a_e - a_s
			var chord := 2.0 * r_out * sin(da * 0.5)
			var bx := BoxShape3D.new()
			bx.size = Vector3(wt, h, maxf(0.12, chord))
			var cs := CollisionShape3D.new()
			cs.name = "SegCol_%d" % i
			cs.shape = bx
			cs.position = Vector3(cos(a_mid) * radius, h * 0.5, sin(a_mid) * radius)
			cs.rotation.y = -a_mid
			sb.add_child(cs)
		root.add_child(sb)
		_register_collider_for_batch(sb, true)

	return root


func add_solid_prop_box(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	rot_deg: Vector3,
	tex_key: String,
	tile_m: float = 2.5,
	tint: Color = Color.WHITE,
	col_layer: int = LAYER_SOLID,
	static_batch: bool = true
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = make_box_mesh(size, tex_key, tile_m, tint)
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	_register_mesh_for_batch(mi, static_batch)

	var eff_layer := col_layer
	if (col_layer & LAYER_SOLID) != 0 and size.y >= 2.6:
		eff_layer = col_layer | LAYER_CAMERA_WALL
	var sb := add_box_collider(mi, size, eff_layer, node_name + "_Col")
	_register_collider_for_batch(sb, static_batch)
	return mi


func add_solid_cylinder(
	parent: Node3D,
	node_name: String,
	base_pos: Vector3,
	radius: float,
	height: float,
	tex_key: String,
	segs: int = 10,
	tile_m: float = 2.5,
	tint: Color = Color.WHITE,
	col_layer: int = LAYER_SOLID,
	static_batch: bool = true
) -> MeshInstance3D:
	var eff_layer := col_layer
	if (col_layer & LAYER_SOLID) != 0 and height >= 2.6:
		eff_layer = col_layer | LAYER_CAMERA_WALL
	return add_cylinder_pillar(
		parent, node_name, base_pos, radius, height,
		tex_key, segs, tile_m, tint, true, eff_layer, static_batch
	)
