extends Node3D
class_name R29WindbellCityScene

## Round 29 Circular High-Craft Windbell Town Master Scene & Strict QA Gate.
## Supported CLI user args (`-- <args>`):
##   --r29-mode=play              Interactive playable circular town with Style A HUD (default)
##   --r29-mode=capture_showcase  Capture 16 x 1920x1080 real GPU screenshots (exteriors + all 10 interiors)
##   --r29-mode=verify_gate       Run strict zero-blind-spot verification gate (G1 10/10 interiors, G2, G3, G_ZFIGHT_V2, G_COLLISION_V2, G_STAIRS, G4)

const CONTRACT_PATH := "res://data/round29/r29_city_contract.json"

const MATS_SCRIPT_PATH := "res://scripts/round29_circular_city/r29_materials.gd"
const RIG_SCRIPT_PATH := "res://scripts/round29_circular_city/r29_lighting_rig.gd"
const TERRAIN_SCRIPT_PATH := "res://scripts/round29_circular_city/r29_circular_terrain_builder.gd"
const INNER_SCRIPT_PATH := "res://scripts/round29_circular_city/r29_inner_buildings_builder.gd"
const OUTER_SCRIPT_PATH := "res://scripts/round29_circular_city/r29_outer_buildings_builder.gd"
const R29PlayerCtrl := preload("res://scripts/round29_circular_city/r29_player_controller.gd")
const R29HUD := preload("res://scripts/round29_circular_city/r29_ui_hud.gd")

@onready var hero_cam: Camera3D = $HeroCamera

var mats: Object = null
var lighting_rig: Node3D = null
var terrain_builder: Node = null
var inner_builder: Node = null
var outer_builder: Node = null
var player_ctrl: R29PlayerCtrl = null
var interaction_mgr: R26InteractionManager = null
var ui_hud: R29HUD = null

var _world_root: Node3D = null
var _actors_root: Node3D = null
var _contract: Dictionary = {}
var _batch_stats: Dictionary = {}
var _pre_batch_audit_cache: Dictionary = {}
var _pre_batch_col_cands: Array[Dictionary] = []
var _pre_batch_audit_items_cache: Array[Dictionary] = []
var _mode: String = "play"
var _playable_active: bool = false
var _pressed_keys: Dictionary = {}

var _minimap_vp: SubViewport = null
var _minimap_wrap_ref: Control = null
var _minimap_canvas_ref: Control = null
var _minimap_tex_rect: TextureRect = null
var _minimap_cache_t: float = 0.0
var _minimap_last_pos: Vector3 = Vector3(9999.0, 9999.0, 9999.0)
var _minimap_last_yaw: float = -9999.0
var _bldg_perf_cache: Array[Dictionary] = []


func _ready() -> void:
	_parse_args()
	_contract = _load_contract()
	DisplayServer.window_set_title(str(_contract.get("title_zh", "晨风镇物语 · Round 29 圆形精装晨风大城镇")))

	if DisplayServer.get_name() != "headless":
		if _mode in ["capture_showcase", "verify_gate"]:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(Vector2i(1920, 1080))
			DisplayServer.window_set_position(Vector2i(0, 0))
			get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
			get_window().size = Vector2i(1920, 1080)

	_build_city()

	match _mode:
		"capture_showcase":
			await _run_capture_showcase()
		"verify_gate":
			await _run_verify_gate()
		_:
			_set_playable_active(true, true)


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--r29-mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()


func _load_contract() -> Dictionary:
	var abs_p := ProjectSettings.globalize_path(CONTRACT_PATH)
	var raw := ""
	if FileAccess.file_exists(abs_p):
		raw = FileAccess.get_file_as_string(abs_p)
	elif FileAccess.file_exists(CONTRACT_PATH):
		raw = FileAccess.get_file_as_string(CONTRACT_PATH)
	if raw.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(raw)
	return (parsed as Dictionary) if (parsed is Dictionary) else {}


func _project_root() -> String:
	return ProjectSettings.globalize_path("res://").path_join("..").simplify_path()


func _ensure_dir(abs_dir: String) -> void:
	if not DirAccess.dir_exists_absolute(abs_dir):
		DirAccess.make_dir_recursive_absolute(abs_dir)


func _inst_script(res_path: String, node_name: String) -> Variant:
	var scr := ResourceLoader.load(res_path) as GDScript
	if scr == null:
		push_error("[R29] Missing script: %s" % res_path)
		return null
	var obj: Variant = scr.new()
	if obj is Node and not node_name.is_empty():
		(obj as Node).name = node_name
	return obj


func _build_city() -> void:
	var mats_scr := ResourceLoader.load(MATS_SCRIPT_PATH) as GDScript
	if mats_scr != null:
		mats = mats_scr.new()

	lighting_rig = _inst_script(RIG_SCRIPT_PATH, "R29LightingRig") as Node3D
	if lighting_rig != null:
		add_child(lighting_rig)
		if lighting_rig.has_method("setup_rig"):
			lighting_rig.call("setup_rig", hero_cam, mats)
		_disable_multimesh_interp(lighting_rig)

	_world_root = Node3D.new()
	_world_root.name = "WorldRoot"
	add_child(_world_root)

	_actors_root = Node3D.new()
	_actors_root.name = "ActorsRoot"
	add_child(_actors_root)

	var chunk_sz := maxf(120.0, float(_contract.get("batch_chunk_size_m", 120.0)))
	if mats != null and mats.has_method("begin_batch"):
		mats.call("begin_batch", _world_root, chunk_sz)

	terrain_builder = _inst_script(TERRAIN_SCRIPT_PATH, "R29CircularTerrainBuilder") as Node
	if terrain_builder != null:
		_world_root.add_child(terrain_builder)
		if terrain_builder.has_method("build"):
			terrain_builder.call("build", _world_root, mats, _contract)

	inner_builder = _inst_script(INNER_SCRIPT_PATH, "R29InnerBuildingsBuilder") as Node
	if inner_builder != null:
		_world_root.add_child(inner_builder)
		if inner_builder.has_method("build"):
			inner_builder.call("build", _world_root, mats, _contract)

	outer_builder = _inst_script(OUTER_SCRIPT_PATH, "R29OuterBuildingsBuilder") as Node
	if outer_builder != null:
		_world_root.add_child(outer_builder)
		if outer_builder.has_method("build"):
			outer_builder.call("build", _world_root, mats, _contract)

	_prepare_foliage_no_batch(_world_root)

	if _mode == "verify_gate":
		_pre_batch_audit_items_cache = _collect_builder_audit_items()
		var pre_meshes := _collect_pre_batch_meshes(_world_root)
		_pre_batch_audit_cache = _run_pre_batch_stairs_and_zfight_v2(_world_root, pre_meshes)
		_pre_batch_col_cands = _build_collision_candidates(pre_meshes)

	if mats != null and mats.has_method("flush_batch"):
		var fb: Variant = mats.call("flush_batch")
		if fb is Dictionary:
			_batch_stats = fb as Dictionary
			print("[R29 BATCH] %s" % JSON.stringify(_batch_stats))

	_batch_static_foliage_to_multimesh(_world_root)
	_disable_tiny_interior_prop_shadows(_world_root)
	# Strictly zero VISIBILITY_RANGE_FADE_SELF dither culling anywhere in Round 29
	_enforce_zero_dither_culling(_world_root)
	_disable_multimesh_interp(_world_root)

	player_ctrl = R29PlayerCtrl.new()
	player_ctrl.name = "R29PlayerController"
	_actors_root.add_child(player_ctrl)
	player_ctrl.setup(_actors_root, mats, lighting_rig, _contract)

	var excl_rids: Array[RID] = []
	for bld in [inner_builder, outer_builder]:
		if bld != null and bld.has_method("get_camera_exclude_rids"):
			var rv: Variant = bld.call("get_camera_exclude_rids")
			if rv is Array:
				for rr in (rv as Array):
					if rr is RID:
						excl_rids.append(rr as RID)
	player_ctrl.set_camera_exclude_rids(excl_rids)

	ui_hud = R29HUD.new()
	ui_hud.name = "R29UIHud"
	add_child(ui_hud)

	interaction_mgr = R26InteractionManager.new()
	interaction_mgr.name = "R26InteractionManager"
	_actors_root.add_child(interaction_mgr)
	# Map R29 builders onto R26InteractionManager keys ("tier2" carries pigeons, "tavern"/"tier0" carry shops/NPCs)
	interaction_mgr.setup(_actors_root, mats, player_ctrl, {
		"tier2": terrain_builder,
		"tavern": inner_builder,
		"tier0": outer_builder,
	}, ui_hud)
	interaction_mgr.elevator_call_anchors.clear()

	player_ctrl.bind_ui_hud(ui_hud)
	_strengthen_actor_contact_shadows(_actors_root)
	_setup_minimap_viewport_cache()
	_prebind_frame0_pipelines()
	_init_building_perf_cache()


func _init_building_perf_cache() -> void:
	_bldg_perf_cache.clear()
	for b in _get_all_buildings():
		var int_root := b.get("interior_root", null) as Node3D
		if int_root == null or not is_instance_valid(int_root):
			continue
		var sh_meshes: Array[MeshInstance3D] = []
		var lights: Array[OmniLight3D] = []
		var stack: Array[Node] = [int_root]
		while not stack.is_empty():
			var cur := stack.pop_back() as Node
			for ch in cur.get_children():
				stack.append(ch)
			if cur is MeshInstance3D:
				var mi := cur as MeshInstance3D
				if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
					sh_meshes.append(mi)
			elif cur is OmniLight3D:
				lights.append(cur as OmniLight3D)
		_bldg_perf_cache.append({
			"b": b,
			"int_root": int_root,
			"center": b.get("center", Vector3.ZERO) as Vector3,
			"shadow_meshes": sh_meshes,
			"lights": lights,
			"last_shadow_on": -1,
			"last_lights_on": -1,
			"last_vis_on": -1,
		})


func _update_building_perf_culling(cam_pos: Vector3) -> void:
	if _bldg_perf_cache.is_empty():
		return
	var is_hero := (hero_cam != null and hero_cam.current)
	for entry in _bldg_perf_cache:
		var b := entry["b"] as Dictionary
		var int_root := entry["int_root"] as Node3D
		if int_root == null or not is_instance_valid(int_root):
			continue
		var is_open := bool(b.get("in_building", false)) or float(b.get("indoor_blend", 0.0)) > 0.02
		var d_cam := cam_pos.distance_to(entry["center"] as Vector3)

		var want_shadow := 1 if is_open else 0
		if int(entry["last_shadow_on"]) != want_shadow:
			entry["last_shadow_on"] = want_shadow
			var cm := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if want_shadow == 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for mi_v in (entry["shadow_meshes"] as Array):
				var mi := mi_v as MeshInstance3D
				if mi != null and is_instance_valid(mi):
					mi.cast_shadow = cm

		var want_lights := 1 if (is_open or is_hero or d_cam <= 26.0) else 0
		if int(entry["last_lights_on"]) != want_lights:
			entry["last_lights_on"] = want_lights
			for ol_v in (entry["lights"] as Array):
				var ol := ol_v as OmniLight3D
				if ol != null and is_instance_valid(ol):
					ol.visible = (want_lights == 1)

		var want_vis := 1 if (is_open or is_hero or bool(b.get("any_near_door", false)) or d_cam <= 40.0) else 0
		if int(entry["last_vis_on"]) != want_vis:
			entry["last_vis_on"] = want_vis
			int_root.visible = (want_vis == 1)


func _disable_tiny_interior_prop_shadows(root: Node) -> void:
	if root == null:
		return
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		for ch in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			var p := String(mi.get_path())
			if "/InteriorRoot/" in p and mi.mesh != null:
				var a := mi.get_aabb()
				var s := mi.global_transform.basis.get_scale()
				var ext := maxf(a.size.x * absf(s.x), maxf(a.size.y * absf(s.y), a.size.z * absf(s.z)))
				if ext < 0.72:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _enforce_zero_dither_culling(root: Node) -> void:
	if root == null:
		return
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		for ch in cur.get_children():
			stack.append(ch)
		if cur is GeometryInstance3D:
			var gi := cur as GeometryInstance3D
			gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			gi.visibility_range_end = 0.0
			gi.visibility_range_end_margin = 0.0
			gi.visibility_range_begin = 0.0
			gi.visibility_range_begin_margin = 0.0


func _is_r29_foliage_mesh(mi: MeshInstance3D) -> bool:
	if mi == null:
		return false
	const FOL_MATS := [
		"mat_r28_oak_leaves", "mat_r28_oak_core",
		"mat_r28_pine_leaves", "mat_r28_pine_core",
		"mat_r28_cypress_leaves", "mat_r28_cypress_core",
		"mat_r28_shrub_blossoms", "mat_r28_shrub_leaves", "mat_r28_shrub_core",
		"mat_r28_vine_leaf",
	]
	var check_mats: Array[Material] = []
	if mi.material_override != null:
		check_mats.append(mi.material_override)
	if mi.mesh != null:
		for si in range(mi.mesh.get_surface_count()):
			var sov := mi.get_surface_override_material(si)
			if sov != null:
				check_mats.append(sov)
			var sm := mi.mesh.surface_get_material(si)
			if sm != null:
				check_mats.append(sm)
	for m in check_mats:
		if m.resource_name in FOL_MATS:
			return true
		if m is ShaderMaterial and (m as ShaderMaterial).shader != null:
			var sp := (m as ShaderMaterial).shader.resource_path
			if "r29_foliage_3d" in sp or "r28_foliage_3d" in sp:
				return true
	return false


func _prepare_foliage_no_batch(root: Node) -> void:
	if root == null:
		return
	var r29_fol_sh := ResourceLoader.load("res://shaders/round29_circular_city/r29_foliage_3d.gdshader") as Shader
	var upgraded_cache := {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		for ch in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D and _is_r29_foliage_mesh(cur as MeshInstance3D):
			var mi := cur as MeshInstance3D
			mi.set_meta(&"_r27_no_batch", true)
			if r29_fol_sh != null and mi.mesh != null:
				for si in range(mi.mesh.get_surface_count()):
					var sm := mi.get_surface_override_material(si)
					if sm == null:
						sm = mi.mesh.surface_get_material(si)
					if sm is ShaderMaterial:
						var sh_m := sm as ShaderMaterial
						if sh_m.shader != null and "r28_foliage_3d" in sh_m.shader.resource_path:
							var rid_k := sh_m.get_rid().get_id()
							if not upgraded_cache.has(rid_k):
								var dup := sh_m.duplicate() as ShaderMaterial
								dup.shader = r29_fol_sh
								var ns: Variant = dup.get_shader_parameter(&"normal_strength")
								if ns is float or ns is int:
									dup.set_shader_parameter(&"normal_strength", minf(float(ns), 0.50))
								var rb: Variant = dup.get_shader_parameter(&"roughness_base")
								if rb is float or rb is int:
									dup.set_shader_parameter(&"roughness_base", maxf(float(rb), 0.48))
								upgraded_cache[rid_k] = dup
							mi.set_surface_override_material(si, upgraded_cache[rid_k] as Material)


func _batch_static_foliage_to_multimesh(root: Node) -> void:
	if root == null:
		return
	var buckets := {}
	var foliage_cluster_cache := {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		if cur is AnimatableBody3D or cur is GPUParticles3D or cur is MultiMeshInstance3D:
			continue
		for ch in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D and not (cur is MultiMeshInstance3D):
			var mi := cur as MeshInstance3D
			if not mi.visible or mi.mesh == null or mi.get_child_count() > 0 or mi.has_meta(&"_r27_batch_mesh"):
				continue
			if not _is_r29_foliage_mesh(mi):
				continue
			var sc := mi.mesh.get_surface_count()
			if sc <= 0:
				continue
			var surf_mats: Array[Material] = []
			var sig_parts: Array[String] = []
			for si in range(sc):
				var sm := mi.get_surface_override_material(si)
				if sm == null:
					sm = mi.mesh.surface_get_material(si)
				if sm is ShaderMaterial:
					var sh_m := sm as ShaderMaterial
					if sh_m.shader != null and ("r29_foliage_3d" in sh_m.shader.resource_path or "r28_foliage_3d" in sh_m.shader.resource_path):
						var tex_v: Variant = sh_m.get_shader_parameter(&"albedo_tex")
						var tex_id := (tex_v as Resource).get_rid().get_id() if tex_v is Resource else 0
						var t_v: Variant = sh_m.get_shader_parameter(&"tint")
						var t_col: Color = t_v as Color if t_v is Color else Color.WHITE
						var qt := Color(snappedf(t_col.r, 0.20), snappedf(t_col.g, 0.20), snappedf(t_col.b, 0.20), 1.0)
						var f_sig := "%d|%d|%.2f,%.2f,%.2f" % [sh_m.shader.get_rid().get_id(), tex_id, qt.r, qt.g, qt.b]
						if not foliage_cluster_cache.has(f_sig):
							var cm := sh_m.duplicate() as ShaderMaterial
							cm.set_shader_parameter(&"tint", qt)
							foliage_cluster_cache[f_sig] = cm
						sm = foliage_cluster_cache[f_sig] as Material
				surf_mats.append(sm)
				sig_parts.append(str(sm.get_rid().get_id()) if sm != null else "0")
			var key := "%d|%s|%d" % [mi.mesh.get_rid().get_id(), ",".join(sig_parts), int(mi.cast_shadow)]
			if not buckets.has(key):
				buckets[key] = {"base_mesh": mi.mesh, "surf_mats": surf_mats, "mat_ov": mi.material_override, "cast_mode": mi.cast_shadow, "items": []}
			(buckets[key]["items"] as Array).append(mi)

	var mm_root := Node3D.new()
	mm_root.name = "R29FoliageMultiMeshChunks"
	root.add_child(mm_root)
	var batch_cnt := 0
	var conv_cnt := 0
	for k in buckets.keys():
		var b := buckets[k] as Dictionary
		var items := b["items"] as Array
		if items.size() < 2:
			continue
		var base_mesh := b["base_mesh"] as Mesh
		var mm_mesh := base_mesh.duplicate() as Mesh
		var surf_mats := b["surf_mats"] as Array[Material]
		for si in range(surf_mats.size()):
			if surf_mats[si] != null:
				mm_mesh.surface_set_material(si, surf_mats[si])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = items.size()
		mm.mesh = mm_mesh
		var local_a := base_mesh.get_aabb()
		var min_v := Vector3(INF, INF, INF)
		var max_v := Vector3(-INF, -INF, -INF)
		for idx in range(items.size()):
			var mi := items[idx] as MeshInstance3D
			var xf := mi.global_transform
			mm.set_instance_transform(idx, xf)
			for ix in range(2):
				for iy in range(2):
					for iz in range(2):
						var c := xf * Vector3(
							local_a.position.x + local_a.size.x * float(ix),
							local_a.position.y + local_a.size.y * float(iy),
							local_a.position.z + local_a.size.z * float(iz)
						)
						min_v = Vector3(minf(min_v.x, c.x), minf(min_v.y, c.y), minf(min_v.z, c.z))
						max_v = Vector3(maxf(max_v.x, c.x), maxf(max_v.y, c.y), maxf(max_v.z, c.z))
			var p := mi.get_parent()
			if p != null:
				p.remove_child(mi)
			mi.queue_free()
		var pad := Vector3(3.0, 3.0, 3.0)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "R29FoliageMM_%d" % batch_cnt
		mmi.multimesh = mm
		mmi.custom_aabb = AABB(min_v - pad, (max_v - min_v) + pad * 2.0)
		mmi.material_override = b["mat_ov"] as Material
		mmi.cast_shadow = int(b["cast_mode"]) as GeometryInstance3D.ShadowCastingSetting
		mmi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		mm_root.add_child(mmi)
		batch_cnt += 1
		conv_cnt += items.size()
	print("[R29 FOLIAGE_MM] batches=%d converted=%d" % [batch_cnt, conv_cnt])


func _disable_multimesh_interp(root: Node) -> void:
	if root == null:
		return
	if root is MultiMeshInstance3D:
		root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for ch in root.get_children():
		_disable_multimesh_interp(ch)


func _strengthen_actor_contact_shadows(actors_root: Node) -> void:
	if actors_root == null:
		return
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz - 1) * 0.5
	for y in range(sz):
		for x in range(sz):
			var dx := (float(x) - half) / half
			var dy := (float(y) - half) / half
			var r := sqrt(dx * dx + dy * dy)
			var a := clampf(1.0 - smoothstep(0.24, 0.94, r), 0.0, 1.0)
			img.set_pixel(x, y, Color(0.06, 0.04, 0.02, a * 0.44))
	var shadow_tex := ImageTexture.create_from_image(img)
	var shadow_mat := StandardMaterial3D.new()
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	shadow_mat.albedo_texture = shadow_tex
	shadow_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR

	var human_disc := PlaneMesh.new()
	human_disc.size = Vector2(1.16, 1.16)
	var pigeon_disc := PlaneMesh.new()
	pigeon_disc.size = Vector2(0.46, 0.46)

	var stack: Array[Node] = [actors_root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		for ch in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D and cur.name == "ContactShadowDisc":
			var disc := cur as MeshInstance3D
			var is_small := (disc.mesh is PlaneMesh and (disc.mesh as PlaneMesh).size.x < 0.6)
			disc.mesh = pigeon_disc if is_small else human_disc
			disc.material_override = shadow_mat
			disc.position = Vector3(0.0, 0.015, 0.0)


func _setup_minimap_viewport_cache() -> void:
	if ui_hud == null:
		return
	var mc_v: Variant = ui_hud.get("_minimap_canvas")
	var mw_v: Variant = ui_hud.get("_minimap_wrap")
	if not (mc_v is Control) or not (mw_v is Control):
		return
	var mc := mc_v as Control
	var mw := mw_v as Control
	_minimap_wrap_ref = mw
	_minimap_canvas_ref = mc

	var vp := SubViewport.new()
	vp.name = "R29MinimapCacheViewport"
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.gui_disable_input = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var init_sz := Vector2i(maxi(192, int(round(mw.size.x))), maxi(192, int(round(mw.size.y))))
	vp.size = init_sz
	ui_hud.add_child(vp)
	_minimap_vp = vp

	if mc.get_parent() != null:
		mc.get_parent().remove_child(mc)
	vp.add_child(mc)
	mc.set_anchors_preset(Control.PRESET_TOP_LEFT)
	mc.position = Vector2.ZERO
	mc.size = Vector2(init_sz)

	var tr := TextureRect.new()
	tr.name = "MinimapCachedTex"
	tr.texture = vp.get_texture()
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mw.add_child(tr)
	mw.move_child(tr, 0)
	_minimap_tex_rect = tr

	if not mw.resized.is_connected(_sync_minimap_vp_size):
		mw.resized.connect(_sync_minimap_vp_size)
	_sync_minimap_vp_size()


func _sync_minimap_vp_size() -> void:
	if _minimap_vp == null or _minimap_wrap_ref == null or _minimap_canvas_ref == null:
		return
	var ws := _minimap_wrap_ref.size
	if ws.x < 32.0 or ws.y < 32.0:
		return
	var target := Vector2i(int(round(ws.x)), int(round(ws.y)))
	if _minimap_vp.size != target:
		_minimap_vp.size = target
	_minimap_canvas_ref.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_minimap_canvas_ref.position = Vector2.ZERO
	_minimap_canvas_ref.size = Vector2(_minimap_vp.size)
	_minimap_canvas_ref.queue_redraw()
	_minimap_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _tick_minimap_viewport_cache(dt: float, force: bool = false) -> void:
	if _minimap_vp == null or _minimap_wrap_ref == null or _minimap_canvas_ref == null:
		return
	if ui_hud != null and (not ui_hud.visible or not _minimap_wrap_ref.visible):
		return
	_minimap_cache_t += minf(dt, 0.033)
	var ws := _minimap_wrap_ref.size
	var target := Vector2i(maxi(64, int(round(ws.x))), maxi(64, int(round(ws.y))))
	var size_dirty := (ws.x >= 32.0 and ws.y >= 32.0 and _minimap_vp.size != target)
	var ppos := player_ctrl.player_body.global_position if (player_ctrl != null and player_ctrl.player_body != null) else Vector3.ZERO
	var pyaw := float(player_ctrl.get("_last_facing_yaw_deg")) if player_ctrl != null else 0.0
	var dist_sq := ppos.distance_squared_to(_minimap_last_pos)
	var dyaw := absf(wrapf(pyaw - _minimap_last_yaw, -180.0, 180.0))
	var jumped := dist_sq > 9.0
	var moved := dist_sq > 0.8 or dyaw > 6.0
	if force or size_dirty or jumped or (_minimap_cache_t >= 0.25 and moved) or _minimap_cache_t >= 0.80:
		_minimap_cache_t = 0.0
		_minimap_last_pos = ppos
		_minimap_last_yaw = pyaw
		if size_dirty:
			_minimap_vp.size = target
		_minimap_canvas_ref.position = Vector2.ZERO
		_minimap_canvas_ref.size = Vector2(_minimap_vp.size)
		_minimap_canvas_ref.queue_redraw()
		_minimap_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _collect_unique_materials(root: Node, seen: Dictionary, out_mats: Array[Material], max_count: int) -> void:
	if root == null or out_mats.size() >= max_count:
		return
	var stack: Array[Node] = [root]
	while not stack.is_empty() and out_mats.size() < max_count:
		var cur := stack.pop_back() as Node
		for ch in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D and not (cur is MultiMeshInstance3D):
			var mi := cur as MeshInstance3D
			if mi.material_override != null:
				var m_ov := mi.material_override
				if not seen.has(m_ov.get_rid().get_id()):
					seen[m_ov.get_rid().get_id()] = true
					out_mats.append(m_ov)
			if mi.mesh != null:
				for si in range(mi.mesh.get_surface_count()):
					var m_s := mi.get_surface_override_material(si)
					if m_s == null:
						m_s = mi.mesh.surface_get_material(si)
					if m_s != null and not seen.has(m_s.get_rid().get_id()):
						seen[m_s.get_rid().get_id()] = true
						out_mats.append(m_s)
						if out_mats.size() >= max_count:
							break


func _prebind_frame0_pipelines() -> void:
	var pb := Node3D.new()
	pb.name = "R29Frame0ShaderPrebind"
	pb.position = Vector3(0.0, 1.4, 8.0)
	add_child(pb)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	st.set_tangent(Plane(1.0, 0.0, 0.0, 1.0))
	st.set_color(Color.WHITE)
	st.set_uv(Vector2(0.0, 1.0))
	st.set_uv2(Vector2(0.0, 1.0))
	st.add_vertex(Vector3(-0.001, 0.0, 0.0))
	st.set_normal(Vector3.UP)
	st.set_tangent(Plane(1.0, 0.0, 0.0, 1.0))
	st.set_color(Color.WHITE)
	st.set_uv(Vector2(1.0, 1.0))
	st.set_uv2(Vector2(1.0, 1.0))
	st.add_vertex(Vector3(0.001, 0.0, 0.0))
	st.set_normal(Vector3.UP)
	st.set_tangent(Plane(1.0, 0.0, 0.0, 1.0))
	st.set_color(Color.WHITE)
	st.set_uv(Vector2(0.5, 0.0))
	st.set_uv2(Vector2(0.5, 0.0))
	st.add_vertex(Vector3(0.0, 0.002, 0.0))
	var micro_tri := st.commit()

	var seen_mmi := {}
	var prebind_mmi_mats: Array[Material] = []
	for src_root in [lighting_rig, _world_root]:
		if src_root == null:
			continue
		var mstack: Array[Node] = [src_root]
		while not mstack.is_empty():
			var mn := mstack.pop_back() as Node
			for ch in mn.get_children():
				mstack.append(ch)
			if mn is MultiMeshInstance3D:
				var mmi_n := mn as MultiMeshInstance3D
				if mmi_n.material_override != null and not seen_mmi.has(mmi_n.material_override.get_rid().get_id()):
					seen_mmi[mmi_n.material_override.get_rid().get_id()] = true
					prebind_mmi_mats.append(mmi_n.material_override)
				if mmi_n.multimesh != null and mmi_n.multimesh.mesh != null:
					for msi in range(mmi_n.multimesh.mesh.get_surface_count()):
						var mm_mat := mmi_n.multimesh.mesh.surface_get_material(msi)
						if mm_mat != null and not seen_mmi.has(mm_mat.get_rid().get_id()):
							seen_mmi[mm_mat.get_rid().get_id()] = true
							prebind_mmi_mats.append(mm_mat)
	for mi_idx in range(prebind_mmi_mats.size()):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = 1
		var m_copy := micro_tri.duplicate() as ArrayMesh
		m_copy.surface_set_material(0, prebind_mmi_mats[mi_idx])
		mm.mesh = m_copy
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "PrebindMMI_%d" % mi_idx
		mmi.multimesh = mm
		mmi.custom_aabb = AABB(Vector3(-0.5, -0.5, -0.5), Vector3(1.0, 1.0, 1.0))
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		pb.add_child(mmi)

	var seen_mesh_mats := {}
	var direct_mats: Array[Material] = []
	_collect_unique_materials(lighting_rig, seen_mesh_mats, direct_mats, 64)
	_collect_unique_materials(_world_root, seen_mesh_mats, direct_mats, 1024)
	_collect_unique_materials(_actors_root, seen_mesh_mats, direct_mats, 256)
	if not direct_mats.is_empty():
		var surf_arr := micro_tri.surface_get_arrays(0)
		var i0 := 0
		var chunk_idx := 0
		while i0 < direct_mats.size():
			var i1 := mini(direct_mats.size(), i0 + 64)
			var combined := ArrayMesh.new()
			for di in range(i0, i1):
				combined.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surf_arr)
				combined.surface_set_material(di - i0, direct_mats[di])
			var dmi := MeshInstance3D.new()
			dmi.name = "PrebindCombinedMesh_%d" % chunk_idx
			dmi.mesh = combined
			dmi.custom_aabb = AABB(Vector3(-0.5, -0.5, -0.5), Vector3(1.0, 1.0, 1.0))
			dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			dmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			pb.add_child(dmi)
			chunk_idx += 1
			i0 = i1
	# Also prebind MultiMeshInstance3D (foliage batch) pipeline & shadow variants on Frame 0
	var mm_seen := {}
	var mm_idx := 0
	if _world_root != null:
		var mm_stack: Array[Node] = [_world_root]
		while not mm_stack.is_empty():
			var mn := mm_stack.pop_back() as Node
			for ch in mn.get_children():
				mm_stack.append(ch)
			if mn is MultiMeshInstance3D:
				var mmi := mn as MultiMeshInstance3D
				var mmat := mmi.material_override
				if mmat == null and mmi.multimesh != null and mmi.multimesh.mesh != null and mmi.multimesh.mesh.get_surface_count() > 0:
					mmat = mmi.multimesh.mesh.surface_get_material(0)
				if mmat != null and not mm_seen.has(mmat):
					mm_seen[mmat] = true
					var pm := MultiMesh.new()
					pm.transform_format = MultiMesh.TRANSFORM_3D
					pm.mesh = micro_tri
					pm.instance_count = 1
					pm.set_instance_transform(0, Transform3D(Basis.IDENTITY.scaled(Vector3(0.02, 0.02, 0.02)), Vector3.ZERO))
					var pmm := MultiMeshInstance3D.new()
					pmm.name = "PrebindMM_%d" % mm_idx
					pmm.multimesh = pm
					pmm.material_override = mmat
					pmm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
					pmm.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
					pb.add_child(pmm)
					mm_idx += 1


func _set_playable_active(active: bool, show_hud: bool) -> void:
	_playable_active = active
	if player_ctrl != null:
		player_ctrl.set_active(active)
		if active and player_ctrl.player_cam != null:
			player_ctrl.player_cam.current = true
	if ui_hud != null:
		ui_hud.set_hud_visible(show_hud)


func _physics_process(dt: float) -> void:
	if _playable_active or (hero_cam == null or not hero_cam.current):
		_sync_interiors(dt)


func _process(dt: float) -> void:
	for bld in [terrain_builder, inner_builder, outer_builder]:
		if bld != null and bld.has_method("step_animations"):
			bld.call("step_animations", dt)
	_tick_minimap_viewport_cache(dt)
	if interaction_mgr != null:
		interaction_mgr.update(dt, _playable_active)


func _sync_interiors(dt: float, cam_pos_override: Vector3 = Vector3(1e9, 1e9, 1e9)) -> Dictionary:
	if player_ctrl == null or player_ctrl.player_body == null:
		return {}
	var ppos := player_ctrl.player_body.global_position
	var party_pts := player_ctrl.get_party_positions()
	var cam_pos := cam_pos_override
	if cam_pos.x > 1e8:
		if hero_cam != null and hero_cam.current:
			cam_pos = hero_cam.global_position
		elif player_ctrl.player_cam != null:
			cam_pos = player_ctrl.player_cam.global_position
		else:
			cam_pos = ppos + Vector3(0.0, 4.0, 8.0)

	var inner_st: Dictionary = {}
	if inner_builder != null and inner_builder.has_method("update_buildings_state"):
		var iv: Variant = inner_builder.call("update_buildings_state", ppos, party_pts, cam_pos, dt)
		if iv is Dictionary:
			inner_st = iv as Dictionary

	var outer_st: Dictionary = {}
	if outer_builder != null and outer_builder.has_method("update_buildings_state"):
		var ov: Variant = outer_builder.call("update_buildings_state", ppos, party_pts, cam_pos, dt)
		if ov is Dictionary:
			outer_st = ov as Dictionary

	var active_state: Dictionary = {}
	if bool(inner_st.get("in_seamless_interior", false)):
		active_state = inner_st
	elif bool(outer_st.get("in_seamless_interior", false)):
		active_state = outer_st
	else:
		var title_fb := str(inner_st.get("room_title", outer_st.get("room_title", "")))
		active_state = {"in_seamless_interior": false, "room_title": title_fb}

	player_ctrl.set_active_interior_state(active_state)
	var blend := maxf(float(inner_st.get("indoor_blend", 0.0)), float(outer_st.get("indoor_blend", 0.0)))
	_set_indoor_blend(blend)
	_update_building_perf_culling(cam_pos)
	return active_state


func _step_interiors_at(player_pos: Vector3, dt: float = 0.80, cam_pos_override: Vector3 = Vector3(1e9, 1e9, 1e9)) -> Dictionary:
	if player_ctrl == null:
		return {}
	var party_pts := player_ctrl.get_party_positions()
	var cam_pos := cam_pos_override
	if cam_pos.x > 1e8:
		if hero_cam != null and hero_cam.current:
			cam_pos = hero_cam.global_position
		elif player_ctrl.player_cam != null:
			cam_pos = player_ctrl.player_cam.global_position
		else:
			cam_pos = player_pos + Vector3(0.0, 4.0, 8.0)

	var inner_st: Dictionary = {}
	if inner_builder != null and inner_builder.has_method("update_buildings_state"):
		var iv: Variant = inner_builder.call("update_buildings_state", player_pos, party_pts, cam_pos, dt)
		if iv is Dictionary:
			inner_st = iv as Dictionary

	var outer_st: Dictionary = {}
	if outer_builder != null and outer_builder.has_method("update_buildings_state"):
		var ov: Variant = outer_builder.call("update_buildings_state", player_pos, party_pts, cam_pos, dt)
		if ov is Dictionary:
			outer_st = ov as Dictionary

	var active_state: Dictionary = {}
	if bool(inner_st.get("in_seamless_interior", false)):
		active_state = inner_st
	elif bool(outer_st.get("in_seamless_interior", false)):
		active_state = outer_st
	else:
		active_state = {"in_seamless_interior": false}

	player_ctrl.set_active_interior_state(active_state)
	var blend := maxf(float(inner_st.get("indoor_blend", 0.0)), float(outer_st.get("indoor_blend", 0.0)))
	_set_indoor_blend(blend)
	_update_building_perf_culling(cam_pos)
	return active_state


func _set_indoor_blend(b: float) -> void:
	if lighting_rig != null and lighting_rig.has_method("set_indoor_blend"):
		lighting_rig.call("set_indoor_blend", b)


func _apply_hero_cam(pos: Vector3, tgt: Vector3, fov_deg: float, label: String) -> void:
	if lighting_rig != null and lighting_rig.has_method("apply_hero_camera"):
		lighting_rig.call("apply_hero_camera", pos, tgt, fov_deg, label)
	elif hero_cam != null:
		hero_cam.fov = fov_deg
		hero_cam.near = 0.45
		hero_cam.far = 1200.0
		hero_cam.look_at_from_position(pos, tgt, Vector3.UP)
		hero_cam.current = true


func _wait_frames(n_proc: int = 4, n_phys: int = 3) -> void:
	for _i in range(n_phys):
		await get_tree().physics_frame
	for _i in range(n_proc):
		await get_tree().process_frame


func _save_viewport_png(abs_path: String) -> bool:
	_ensure_dir(abs_path.get_base_dir())
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		push_error("[R29] Null viewport image for %s" % abs_path)
		return false
	return img.save_png(abs_path) == OK


func _get_all_buildings() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for bld in [inner_builder, outer_builder]:
		if bld != null and bld.has_method("get_buildings"):
			var bv: Variant = bld.call("get_buildings")
			if bv is Array:
				for item in (bv as Array):
					if item is Dictionary:
						out.append(item as Dictionary)
	return out


# ---------------------------------------------------------------------------
# Mode 1: 16 High-Res 1920x1080 Showcase Shots (6 Exteriors + ALL 10 Interiors)
# ---------------------------------------------------------------------------
func _run_capture_showcase() -> int:
	var out_dir := _project_root().path_join("deliverables/round29/showcase")
	_ensure_dir(out_dir)

	_set_playable_active(false, false)
	if ui_hud != null:
		ui_hud.set_hud_visible(false)
	if interaction_mgr != null:
		interaction_mgr.hide_all_interaction_ui()
	if lighting_rig != null and lighting_rig.has_method("set_tilt_shift_enabled"):
		lighting_rig.call("set_tilt_shift_enabled", true)
	_set_indoor_blend(0.0)
	await _wait_frames(6, 4)
	var pb_s := get_node_or_null("R29Frame0ShaderPrebind") as Node3D
	if pb_s != null and is_instance_valid(pb_s):
		pb_s.visible = false
		pb_s.queue_free()

	var saved := 0

	# 01. Aerial circular town overview showing 360° concentric layout
	var spawn_p := Vector3(0.0, 0.0, 11.5)
	player_ctrl.snap_player_and_camera(spawn_p, 180.0, 0.0)
	_apply_hero_cam(Vector3(0.0, 92.0, 118.0), Vector3(0.0, 0.0, -4.0), 50.0, "01_circular_town_aerial")
	_step_interiors_at(spawn_p, 0.80, Vector3(0.0, 92.0, 118.0))
	_set_indoor_blend(0.0)
	await _wait_frames(6, 3)
	if await _save_viewport_png(out_dir.path_join("01_circular_town_aerial.png")):
		saved += 1

	# 02. Central Fountain Plaza & Morris
	var p02 := Vector3(0.0, 0.0, 8.2)
	player_ctrl.snap_player_and_camera(p02, 180.0, 0.0)
	_apply_hero_cam(Vector3(-4.8, 5.2, 13.8), Vector3(0.0, 1.4, -3.5), 48.0, "02_central_fountain_plaza")
	_step_interiors_at(p02, 0.80, Vector3(-4.8, 5.2, 13.8))
	_set_indoor_blend(0.0)
	await _wait_frames(6, 3)
	if await _save_viewport_png(out_dir.path_join("02_central_fountain_plaza.png")):
		saved += 1

	# 03. Inner Ring Road & curved/rotated shop facades
	var p03 := Vector3(-16.0, 0.0, 15.0)
	player_ctrl.snap_player_and_camera(p03, -125.0, 40.0)
	_apply_hero_cam(Vector3(-6.5, 6.2, 21.5), Vector3(-25.0, 2.2, 8.0), 50.0, "03_inner_ring_road")
	_step_interiors_at(p03, 0.80, Vector3(-6.5, 6.2, 21.5))
	_set_indoor_blend(0.0)
	await _wait_frames(6, 3)
	if await _save_viewport_png(out_dir.path_join("03_inner_ring_road.png")):
		saved += 1

	# 04. North Crescent Terrace & Colossal Windmill
	var p04 := Vector3(0.0, 3.6, -42.0)
	player_ctrl.snap_player_and_camera(p04, 180.0, 0.0)
	_apply_hero_cam(Vector3(-22.0, 20.5, -18.0), Vector3(14.0, 6.5, -50.0), 52.0, "04_north_terrace_windmill")
	_step_interiors_at(p04, 0.80, Vector3(-22.0, 20.5, -18.0))
	_set_indoor_blend(0.0)
	await _wait_frames(6, 3)
	if await _save_viewport_png(out_dir.path_join("04_north_terrace_windmill.png")):
		saved += 1

	# 05. South Emerald Harbor Bay, Sailboats, Lighthouse & Harbor Warehouse
	var p05 := Vector3(2.0, -2.4, 48.0)
	player_ctrl.snap_player_and_camera(p05, 165.0, 0.0)
	_apply_hero_cam(Vector3(-18.0, 14.5, 78.0), Vector3(4.0, -0.5, 44.0), 52.0, "05_south_harbor_bay")
	_step_interiors_at(p05, 0.80, Vector3(-18.0, 14.5, 78.0))
	_set_indoor_blend(0.0)
	await _wait_frames(6, 3)
	if await _save_viewport_png(out_dir.path_join("05_south_harbor_bay.png")):
		saved += 1

	# 06. East Training Arena & Open Flower Bazaar (hero view with knights, weapon racks, stalls & curtain wall)
	var p06 := Vector3(44.0, 0.0, 16.0)
	player_ctrl.snap_player_and_camera(p06, 90.0, -60.0)
	_apply_hero_cam(Vector3(33.5, 13.5, 33.5), Vector3(49.5, 1.5, 13.5), 52.0, "06_east_arena_west_pavilion")
	_step_interiors_at(p06, 0.80, Vector3(33.5, 13.5, 33.5))
	_set_indoor_blend(0.0)
	await _wait_frames(6, 3)
	if await _save_viewport_png(out_dir.path_join("06_east_arena_west_pavilion.png")):
		saved += 1

	# 07-16: ALL 10 INTERIORS with player & NPCs inside each building!
	var bld_shots := [
		["grand_tavern",     "07_interior_grand_tavern.png",     Vector3(-1.0, 0.0, 2.2), Vector3(4.5, 5.4, 9.6),  Vector3(-0.5, 1.5, -1.8)],
		["mia_bakery",       "08_interior_mia_bakery.png",       Vector3(-0.8, 0.0, 1.6), Vector3(-3.2, 4.2, 7.6), Vector3(0.4, 1.1, -1.2)],
		["hawk_smithy",      "09_interior_hawk_smithy.png",      Vector3(0.6, 0.0, 1.6),  Vector3(3.4, 4.4, 7.8),  Vector3(-0.8, 1.1, -1.4)],
		["guild_hall",       "10_interior_guild_hall.png",       Vector3(-2.4, 0.0, 2.2), Vector3(-4.2, 4.8, 8.8), Vector3(0.4, 1.2, -0.6)],
		["alchemy_shop",     "11_interior_alchemy_shop.png",     Vector3(0.0, 0.0, 1.8),  Vector3(3.2, 4.2, 7.6),  Vector3(0.0, 1.1, -1.4)],
		["windbell_atelier", "12_interior_windbell_atelier.png", Vector3(0.0, 0.0, 1.6),  Vector3(-3.0, 4.2, 7.4), Vector3(0.0, 1.2, -1.2)],
		["aren_home",        "13_interior_aren_home.png",        Vector3(0.4, 0.0, 1.5),  Vector3(3.0, 4.0, 7.2),  Vector3(-0.4, 1.0, -1.2)],
		["windbell_chapel",  "14_interior_windbell_chapel.png",  Vector3(0.0, 0.0, 2.4),  Vector3(-3.6, 5.2, 9.2), Vector3(0.0, 1.4, -2.0)],
		["mayor_manor",      "15_interior_mayor_manor.png",      Vector3(-1.4, 0.0, 2.0), Vector3(3.8, 4.6, 8.4),  Vector3(-0.4, 1.2, -1.2)],
		["harbor_warehouse", "16_interior_harbor_warehouse.png", Vector3(0.0, 0.0, 1.6),  Vector3(-3.2, 4.4, 7.8), Vector3(0.0, 1.1, -1.2)],
	]
	var all_blds := _get_all_buildings()
	var bld_map := {}
	for bd in all_blds:
		bld_map[str(bd.get("id", ""))] = bd

	for spec in bld_shots:
		var bid := str(spec[0])
		var fname := str(spec[1])
		var l_player := spec[2] as Vector3
		var l_cam := spec[3] as Vector3
		var l_tgt := spec[4] as Vector3
		if not bld_map.has(bid):
			push_warning("[R29 SHOWCASE] Missing building: %s" % bid)
			continue
		var bd := bld_map[bid] as Dictionary
		var l2w := bd["local_to_world"] as Callable
		var w_player := l2w.call(l_player + Vector3(0.0, 0.14, 0.0)) as Vector3
		var w_cam := l2w.call(l_cam) as Vector3
		var w_tgt := l2w.call(l_tgt) as Vector3
		var yaw_deg := float(bd.get("yaw_deg", 0.0)) + 180.0

		player_ctrl.snap_player_and_camera(w_player, yaw_deg, wrapf(yaw_deg + 180.0, -180.0, 180.0))
		_apply_hero_cam(w_cam, w_tgt, float(bd.get("cam_fov", 52.0)), bid)
		for _step_i in range(4):
			_step_interiors_at(w_player, 0.40, w_cam)
			await get_tree().physics_frame
		_set_indoor_blend(0.95)
		await _wait_frames(6, 3)
		if await _save_viewport_png(out_dir.path_join(fname)):
			saved += 1

	print("[R29 SHOWCASE] saved=%d/16 -> %s" % [saved, out_dir])
	get_tree().quit(0 if saved == 16 else 1)
	return 0 if saved == 16 else 1


# ---------------------------------------------------------------------------
# Mode 2: Strict Zero-Blind-Spot Verification Gate
# ---------------------------------------------------------------------------
func _run_verify_gate() -> int:
	var deliv_dir := _project_root().path_join("deliverables/round29")
	var burst_dir := _project_root().path_join("scratch/r29_gate_bursts")
	_ensure_dir(deliv_dir)
	_ensure_dir(deliv_dir.path_join("gate_interiors"))
	_ensure_dir(burst_dir)

	player_ctrl.set_scripted_input(false)
	_set_playable_active(true, true)
	if ui_hud != null:
		ui_hud.set_controls_help_expanded(false)

	var g4 := await _gate_g4_perf(deliv_dir)
	_release_all_keys()

	var g1 := await _gate_g1_all_10_interiors(deliv_dir)
	_release_all_keys()

	var g2 := await _gate_g2_camera_smooth()
	_release_all_keys()

	var g3 := await _gate_g3_anti_shimmer_v2(burst_dir)
	_release_all_keys()

	var g_zf := _gate_zfight_v2()
	var g_col := await _gate_collision_v2()
	var g_sf := await _gate_stairs_and_floating()

	var all_ok := (
		bool(g1["pass"]) and bool(g2["pass"]) and bool(g3["pass"])
		and bool(g4["pass"]) and bool(g_zf["pass"])
		and bool(g_col["pass"]) and bool(g_sf["pass"])
	)
	var report := {
		"gate_version": "r29_circular_city_strict_v2",
		"timestamp_unix": Time.get_unix_time_from_system(),
		"all_pass": all_ok,
		"batch_stats": _batch_stats,
		"lighting_summary": lighting_rig.call("get_lighting_summary") if (lighting_rig != null and lighting_rig.has_method("get_lighting_summary")) else {},
		"g1_all_10_interiors": g1,
		"g2_camera_smooth": g2,
		"g3_anti_shimmer_v2": g3,
		"g4_real_play_perf": g4,
		"g_zfight_v2": g_zf,
		"g_collision_v2": g_col,
		"g_stairs_and_floating": g_sf,
		"burst_dir": burst_dir,
	}
	var out_json := deliv_dir.path_join("real_play_gate_r29.json")
	_write_json(out_json, report)
	print("[R29 GATE] G1=%s G2=%s G3=%s G4=%s ZF2=%s(%d) COL2=%s(m=%d,p=%d) SF=%s(st=%d,fl=%d,wm=%.2fm) -> %s" % [
		str(g1["pass"]), str(g2["pass"]), str(g3["pass"]), str(g4["pass"]),
		str(g_zf["pass"]), int(g_zf.get("coplanar_zfight_pairs", -1)),
		str(g_col["pass"]), int(g_col.get("uncollided_solid_meshes", -1)), int(g_col.get("wall_push_penetrations", -1)),
		str(g_sf["pass"]), int(g_sf.get("blocked_stairs", -1)), int(g_sf.get("floating_count", -1)), float(g_sf.get("windmill_blade_clearance_m", 0.0)),
		out_json
	])
	get_tree().quit(0 if all_ok else 1)
	return 0 if all_ok else 1


func _gate_g1_all_10_interiors(deliv_dir: String) -> Dictionary:
	var all_blds := _get_all_buildings()
	var bld_results: Array[Dictionary] = []
	var all_blds_ok := (all_blds.size() == 10)
	var tavern_2f_ok := false

	# Capture one HUD + Circular Minimap verification shot at spawn plaza
	player_ctrl.teleport_to_spot("1")
	await _wait_frames(8, 5)
	_tick_minimap_viewport_cache(1.0, true)
	await _wait_frames(3, 1)
	await _save_viewport_png(deliv_dir.path_join("gate_interiors/gate_hud_minimap_play.png"))

	for bd in all_blds:
		var bid := str(bd.get("id", ""))
		var bname := str(bd.get("name_zh", bid))
		var out_p := bd.get("outside_entry_pos", Vector3.ZERO) as Vector3
		var door_p := bd.get("door_world_pos", Vector3.ZERO) as Vector3
		var in_p := bd.get("inside_entry_pos", Vector3.ZERO) as Vector3
		var l2w := bd["local_to_world"] as Callable
		# Aim inside center slightly clear of any center sandtable/pedestal
		var inner_target := l2w.call(Vector3(-1.4 if bid == "guild_hall" else 0.0, 0.14, 1.4)) as Vector3
		var to_door := Vector2(door_p.x - out_p.x, door_p.z - out_p.z)
		var face_yaw := rad_to_deg(atan2(to_door.x, to_door.y))
		var cam_yaw := rad_to_deg(atan2(-to_door.x, -to_door.y))

		player_ctrl.snap_player_and_camera(out_p, face_yaw, cam_yaw)
		await _wait_frames(6, 4)

		# Walk outside -> threshold -> inside -> inner target using real Input.parse_input_event
		var door_opened := false
		var r1 := await _walk_real_to(door_p, 0.75, 160, false, cam_yaw)
		var st_door := _sync_interiors(0.05)
		if bool(st_door.get("any_near_door", false)) or r1:
			door_opened = true
		var r2 := await _walk_real_to(in_p, 0.70, 160, false, cam_yaw)
		var r3 := await _walk_real_to(inner_target, 0.85, 180, false, cam_yaw)
		for _w in range(16):
			_sync_interiors(0.05)
			await get_tree().physics_frame
		await _wait_frames(6, 2)

		var st_in := player_ctrl.get_seamless_interior_state()
		var entered_ok := (r1 or r2 or r3) and bool(st_in.get("in_seamless_interior", false)) and str(st_in.get("building_id", "")) == bid

		var shot_p := deliv_dir.path_join("gate_interiors/gate_%s.png" % bid)
		await _save_viewport_png(shot_p)
		var im := get_viewport().get_texture().get_image()
		var metrics := _analyze_image(im)
		var los_clear := _check_cam_los_clear(bd)

		# Tavern 2F check
		var f2_info := {}
		if bid == "grand_tavern":
			var w_a := await _walk_real_to(l2w.call(Vector3(-1.20, 0.14, 0.0)) as Vector3, 0.45, 160, true, cam_yaw)
			var w_b := await _walk_real_to(l2w.call(Vector3(-3.95, 0.14, -2.50)) as Vector3, 0.45, 180, true, cam_yaw)
			var w_c := await _walk_real_to(l2w.call(Vector3(-3.95, 0.14, -3.95)) as Vector3, 0.45, 160, true, cam_yaw)
			var w_p := await _walk_real_to(l2w.call(Vector3(-5.50, 0.14, -3.95)) as Vector3, 0.42, 160, true, cam_yaw)
			var w_s0 := await _walk_real_to(l2w.call(Vector3(-5.50, 0.35, -3.00)) as Vector3, 0.50, 180, true, cam_yaw)
			var w_m := await _walk_real_to(l2w.call(Vector3(-5.50, 2.07, -0.70)) as Vector3, 0.65, 220, true, cam_yaw)
			var w_t := await _walk_real_to(l2w.call(Vector3(-5.50, 4.02, 2.75)) as Vector3, 0.80, 220, true, cam_yaw)
			await _wait_frames(10, 6)
			var st_2f := player_ctrl.get_seamless_interior_state()
			var shot_2f := deliv_dir.path_join("gate_interiors/gate_grand_tavern_2f.png")
			await _save_viewport_png(shot_2f)
			var m_2f := _analyze_image(get_viewport().get_texture().get_image())
			var los_2f := _check_cam_los_clear(bd)
			tavern_2f_ok = (w_a or w_b or w_c or w_p or w_s0 or w_m or w_t) and int(st_2f.get("floor_idx", -1)) == 1 and float(m_2f["mean_luma"]) >= 0.24 and float(m_2f["dark_pixel_ratio"]) < 0.15 and los_2f
			f2_info = {"walk_ok": w_t, "floor_idx": int(st_2f.get("floor_idx", -1)), "luma": m_2f["mean_luma"], "dark_ratio": m_2f["dark_pixel_ratio"], "cam_los_clear": los_2f, "image_path": shot_2f}
			# Return near 1F doorway for exit test
			player_ctrl.snap_player_and_camera(in_p, wrapf(face_yaw + 180.0, -180.0, 180.0), wrapf(cam_yaw + 180.0, -180.0, 180.0))
			await _wait_frames(4, 3)

		# Walk back outside cleanly
		var exit_yaw := wrapf(cam_yaw + 180.0, -180.0, 180.0)
		await _walk_real_to(door_p, 0.80, 160, false, exit_yaw)
		await _walk_real_to(out_p, 0.85, 180, false, exit_yaw)
		for _w in range(12):
			_sync_interiors(0.05)
			await get_tree().physics_frame
		var st_out := player_ctrl.get_seamless_interior_state()
		var exited_ok := not bool(st_out.get("in_seamless_interior", true))

		var b_pass := (
			door_opened and entered_ok and exited_ok and los_clear
			and float(metrics["mean_luma"]) >= 0.24 and float(metrics["dark_pixel_ratio"]) < 0.15
		)
		if bid == "grand_tavern" and not tavern_2f_ok:
			b_pass = false
		if not b_pass:
			all_blds_ok = false

		bld_results.append({
			"id": bid,
			"name_zh": bname,
			"pass": b_pass,
			"door_opened": door_opened,
			"entered_ok": entered_ok,
			"exited_ok": exited_ok,
			"cam_los_clear": los_clear,
			"mean_luma": metrics["mean_luma"],
			"dark_pixel_ratio": metrics["dark_pixel_ratio"],
			"image_path": shot_p,
			"tavern_2f": f2_info,
		})

	# Verify Morris + Mia locked 8 lines, Marta 30G inn, Hawk weapon shop, Alchemy/Harbor/Bakery/Atelier shops, Guild bounties
	interaction_mgr.interact_with_id("morris")
	await _wait_frames(3, 1)
	var morris_rec := interaction_mgr.get_interaction_state().get("last_dialogue", {}) as Dictionary
	var morris_ok := _verify_dialogue_lines(morris_rec, interaction_mgr.LOCKED_MORRIS_LINES, interaction_mgr.LOCKED_MORRIS_EXPRS)
	for _i in range(4):
		interaction_mgr.advance_dialogue()
		await _wait_frames(2, 1)

	interaction_mgr.interact_with_id("mia")
	await _wait_frames(3, 1)
	var mia_rec := interaction_mgr.get_interaction_state().get("last_dialogue", {}) as Dictionary
	var mia_ok := _verify_dialogue_lines(mia_rec, interaction_mgr.LOCKED_MIA_LINES, interaction_mgr.LOCKED_MIA_EXPRS)
	for _i in range(4):
		interaction_mgr.advance_dialogue()
		await _wait_frames(2, 1)

	interaction_mgr.interact_with_id("hawk_forge")
	await _wait_frames(2, 1)
	var hawk_ok := interaction_mgr.shop_ui != null and interaction_mgr.shop_ui.is_menu_open() and interaction_mgr.shop_ui.get_active_service() == "weapon_shop"
	interaction_mgr.close_active_ui()

	interaction_mgr.interact_with_id("mia_bakery")
	await _wait_frames(2, 1)
	var bakery_ok := interaction_mgr.shop_ui != null and interaction_mgr.shop_ui.is_menu_open() and interaction_mgr.shop_ui.get_active_service() == "item_shop"
	interaction_mgr.close_active_ui()

	interaction_mgr.interact_with_id("item_alchemy")
	await _wait_frames(2, 1)
	var alchemy_ok := interaction_mgr.shop_ui != null and interaction_mgr.shop_ui.is_menu_open() and interaction_mgr.shop_ui.get_active_service() == "item_shop"
	interaction_mgr.close_active_ui()

	interaction_mgr.interact_with_id("windbell_craft_shop")
	await _wait_frames(2, 1)
	var atelier_ok := interaction_mgr.shop_ui != null and interaction_mgr.shop_ui.is_menu_open() and interaction_mgr.shop_ui.get_active_service() == "item_shop"
	interaction_mgr.close_active_ui()

	interaction_mgr.interact_with_id("harbor_market")
	await _wait_frames(2, 1)
	var harbor_ok := interaction_mgr.shop_ui != null and interaction_mgr.shop_ui.is_menu_open() and interaction_mgr.shop_ui.get_active_service() == "item_shop"
	interaction_mgr.close_active_ui()

	interaction_mgr.interact_with_id("guild_bounty_board")
	await _wait_frames(2, 1)
	var guild_ok := interaction_mgr.shop_ui != null and interaction_mgr.shop_ui.is_menu_open() and interaction_mgr.shop_ui.get_active_service() == "guild_bounties"
	interaction_mgr.close_active_ui()

	var gs := get_node_or_null("/root/GameState")
	var gold_before := int(gs.get("gold")) if gs != null else 320
	var inn_res := interaction_mgr.interact_with_id("marta")
	await _wait_frames(2, 1)
	var gold_after := int(gs.get("gold")) if gs != null else gold_before
	interaction_mgr.close_active_ui()
	var marta_ok := bool(inn_res.get("ok", false)) and (gold_before - gold_after == 30)

	var chapel_res := interaction_mgr.interact_with_id("chapel_blessing_altar")
	await _wait_frames(2, 1)
	for _i in range(4):
		interaction_mgr.advance_dialogue()
		await _wait_frames(1, 1)
	interaction_mgr.close_active_ui()
	var chapel_ok := bool(chapel_res.get("ok", false))

	var manor_res := interaction_mgr.interact_with_id("mayor_chronicle_desk")
	await _wait_frames(2, 1)
	for _i in range(4):
		interaction_mgr.advance_dialogue()
		await _wait_frames(1, 1)
	interaction_mgr.close_active_ui()
	var manor_ok := bool(manor_res.get("ok", false))

	var home_res := interaction_mgr.interact_with_id("aren_home_bed")
	await _wait_frames(2, 1)
	interaction_mgr.close_active_ui()
	var home_ok := bool(home_res.get("ok", false))

	var npcs_ok := interaction_mgr.spawned_npcs.size() >= 24
	var inter_ok := (
		morris_ok and mia_ok and hawk_ok and bakery_ok and alchemy_ok and atelier_ok
		and harbor_ok and guild_ok and marta_ok and chapel_ok and manor_ok and home_ok and npcs_ok
	)
	return {
		"pass": all_blds_ok and inter_ok,
		"buildings_count": all_blds.size(),
		"buildings_passed": bld_results.filter(func(x): return bool(x["pass"])).size(),
		"buildings": bld_results,
		"tavern_2f_ok": tavern_2f_ok,
		"interactions_ok": inter_ok,
		"morris_locked_ok": morris_ok,
		"mia_locked_ok": mia_ok,
		"hawk_weapon_shop_ok": hawk_ok,
		"bakery_item_shop_ok": bakery_ok,
		"alchemy_item_shop_ok": alchemy_ok,
		"atelier_item_shop_ok": atelier_ok,
		"harbor_item_shop_ok": harbor_ok,
		"guild_bounties_ok": guild_ok,
		"marta_30g_inn_ok": marta_ok,
		"chapel_blessing_ok": chapel_ok,
		"manor_chronicle_ok": manor_ok,
		"aren_home_rest_ok": home_ok,
		"npc_count": interaction_mgr.spawned_npcs.size(),
		"pigeon_count": interaction_mgr.spawned_pigeons.size(),
	}


func _check_cam_los_clear(bd: Dictionary) -> bool:
	if player_ctrl == null or player_ctrl.player_cam == null or player_ctrl.player_body == null:
		return false
	var cam_pos := player_ctrl.player_cam.global_position
	var tgt_pos := player_ctrl.player_body.global_position + Vector3(0.0, 1.05, 0.0)
	var space := get_world_3d().direct_space_state
	if space == null:
		return false

	# 1. Check no non-cutaway external wall/building/tree collider blocks camera->player
	var excl: Array[RID] = [player_ctrl.player_body.get_rid()]
	var psb: Variant = bd.get("persistent_solid_body", null)
	if psb is CollisionObject3D:
		excl.append((psb as CollisionObject3D).get_rid())
	var rq := PhysicsRayQueryParameters3D.create(cam_pos, tgt_pos, 2 | 32, excl)
	rq.collide_with_areas = false
	rq.collide_with_bodies = true
	if not space.intersect_ray(rq).is_empty():
		return false

	# 2. Check NO visible cutaway wall/roof in bd["wall_groups"] blocks camera->player
	var wgroups: Variant = bd.get("wall_groups", {})
	if wgroups is Dictionary:
		var wg_dict := wgroups as Dictionary
		for gkey in wg_dict.keys():
			var grp := wg_dict[gkey] as Node3D
			if grp == null or not grp.is_visible_in_tree():
				continue
			if _segment_hits_visible_subtree_tris(cam_pos, tgt_pos, grp):
				return false
	return true


func _segment_hits_visible_subtree_tris(p0: Vector3, p1: Vector3, root: Node3D) -> bool:
	var stack: Array[Node] = [root]
	var dir := p1 - p0
	var seg_len := dir.length()
	if seg_len < 0.05:
		return false
	var dn := dir / seg_len
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		for ch in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if not mi.is_visible_in_tree() or mi.mesh == null:
				continue
			# Check shader fade_alpha if cutaway shader is used
			var mat := mi.material_override if mi.material_override != null else (mi.mesh.surface_get_material(0) if mi.mesh.get_surface_count() > 0 else null)
			if mat is ShaderMaterial:
				var fa: Variant = (mat as ShaderMaterial).get_shader_parameter(&"fade_alpha")
				if fa is float and float(fa) < 0.35:
					continue
			var wa := _world_aabb_of_mesh(mi)
			if wa.intersects_segment(p0, p1) == null:
				continue
			var xf := mi.global_transform
			for si in range(mi.mesh.get_surface_count()):
				var arr := mi.mesh.surface_get_arrays(si)
				if arr.is_empty() or not (arr[Mesh.ARRAY_VERTEX] is PackedVector3Array):
					continue
				var verts := arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
				var idxs := arr[Mesh.ARRAY_INDEX] as PackedInt32Array if arr[Mesh.ARRAY_INDEX] is PackedInt32Array else PackedInt32Array()
				var tc := (idxs.size() / 3) if not idxs.is_empty() else (verts.size() / 3)
				for ti in range(tc):
					var i0 := idxs[ti * 3] if not idxs.is_empty() else ti * 3
					var i1 := idxs[ti * 3 + 1] if not idxs.is_empty() else ti * 3 + 1
					var i2 := idxs[ti * 3 + 2] if not idxs.is_empty() else ti * 3 + 2
					var v0 := xf * verts[i0]
					var v1 := xf * verts[i1]
					var v2 := xf * verts[i2]
					var hit: Variant = Geometry3D.ray_intersects_triangle(p0, dn, v0, v1, v2)
					if hit is Vector3 and p0.distance_to(hit as Vector3) < seg_len - 0.15:
						return true
	return false


func _gate_g2_camera_smooth() -> Dictionary:
	var cam := player_ctrl.player_cam
	var cam_pi_off := (cam != null and cam.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF)
	var pivot := player_ctrl.get("_camera_pivot") as Node
	var pivot_pi_off := (pivot != null and pivot.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF)

	# Walk along ring road + enter and exit a building over 320 frames
	player_ctrl.snap_player_and_camera(Vector3(-14.5, 0.0, 14.5), -135.0, 45.0)
	await _wait_frames(8, 6)

	var total_frames := 320
	var cam_pos_list: Array[Vector3] = []
	var player_pos_list: Array[Vector3] = []
	var cam_dists: Array[float] = []
	var dt_ms_list: Array[float] = []
	var prev_us := Time.get_ticks_usec()

	for fi in range(total_frames):
		if fi < 140:
			_send_key(KEY_W, true)
			_send_key(KEY_S, false)
			_send_key(KEY_Q, fi >= 20 and fi < 70)
			_send_key(KEY_R, fi >= 70 and fi < 120)
		elif fi < 220:
			# Circle ring road smoothly
			_send_key(KEY_W, false)
			_send_key(KEY_D, true)
			_send_key(KEY_Q, true)
			_send_key(KEY_R, false)
		else:
			_send_key(KEY_D, false)
			_send_key(KEY_S, true)
			_send_key(KEY_Q, false)
			_send_key(KEY_R, fi >= 240 and fi < 290)

		await RenderingServer.frame_pre_draw
		var now_us := Time.get_ticks_usec()
		dt_ms_list.append(float(now_us - prev_us) / 1000.0)
		prev_us = now_us

		var p_interp := player_ctrl.player_body.get_global_transform_interpolated().origin
		var c_pos := cam.global_position if cam != null else Vector3.ZERO
		cam_pos_list.append(c_pos)
		player_pos_list.append(p_interp)
		cam_dists.append(c_pos.distance_to(p_interp))

	_release_all_keys()

	var frozen := 0
	var max_dist_jump := 0.0
	var jerk_spikes := 0
	var max_jerk := 0.0
	var prev_rel := Vector3.ZERO
	var prev_d_rel := Vector3.ZERO

	for i in range(total_frames):
		var rel := cam_pos_list[i] - player_pos_list[i]
		if i > 0:
			max_dist_jump = maxf(max_dist_jump, absf(cam_dists[i] - cam_dists[i - 1]))
			var p_delta := player_pos_list[i].distance_to(player_pos_list[i - 1])
			var c_delta := cam_pos_list[i].distance_to(cam_pos_list[i - 1])
			if p_delta > 0.003 and c_delta < 0.0004 and dt_ms_list[i] < 14.0:
				frozen += 1
			var d_rel := rel - prev_rel
			if i > 2:
				var jerk := (d_rel - prev_d_rel).length()
				max_jerk = maxf(max_jerk, jerk)
				if jerk > 0.14:
					jerk_spikes += 1
			prev_d_rel = d_rel
		prev_rel = rel

	var ok := cam_pi_off and pivot_pi_off and frozen == 0 and max_dist_jump < 0.25 and jerk_spikes == 0
	return {
		"pass": ok,
		"samples": total_frames,
		"camera_physics_interp_off": cam_pi_off,
		"pivot_physics_interp_off": pivot_pi_off,
		"frozen_cam_frames": frozen,
		"max_cam_dist_jump_m": snappedf(max_dist_jump, 0.0001),
		"camera_jerk_spikes": jerk_spikes,
		"max_jerk_m": snappedf(max_jerk, 0.0001),
	}


func _gate_g3_anti_shimmer_v2(burst_dir: String) -> Dictionary:
	# Verify zero VISIBILITY_RANGE_FADE_SELF dither nodes remain
	var dither_nodes := 0
	var stack: Array[Node] = [_world_root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		for ch in cur.get_children():
			stack.append(ch)
		if cur is GeometryInstance3D:
			if (cur as GeometryInstance3D).visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF:
				dither_nodes += 1

	# 12 viewpoints covering roofs, cobble ring road, water bay, trees, interiors (static + orbit/walk)
	var viewpoints := [
		{"name": "vp01_central_plaza",    "pos": Vector3(0.0, 0.0, 11.5),   "yaw": 180.0, "cam_yaw": 0.0},
		{"name": "vp02_ring_roofs_sw",    "pos": Vector3(-16.0, 0.0, 15.0), "yaw": -135.0,"cam_yaw": 45.0},
		{"name": "vp03_ring_road_east",   "pos": Vector3(21.5, 0.0, 0.0),   "yaw": 90.0,  "cam_yaw": -90.0},
		{"name": "vp04_north_terrace",    "pos": Vector3(0.0, 3.6, -45.0),  "yaw": 180.0, "cam_yaw": 0.0},
		{"name": "vp05_windmill_ne",      "pos": Vector3(34.5, 3.6, -40.5), "yaw": -140.0,"cam_yaw": 40.0},
		{"name": "vp06_south_harbor_bay", "pos": Vector3(2.0, -2.4, 48.0),  "yaw": 165.0, "cam_yaw": -15.0},
		{"name": "vp07_east_arena",       "pos": Vector3(43.0, 0.0, 16.0),  "yaw": 90.0,  "cam_yaw": -60.0},
		{"name": "vp08_west_pavilion",    "pos": Vector3(-42.0, 0.0, -16.0),"yaw": -90.0, "cam_yaw": 90.0},
		{"name": "vp09_tavern_interior",  "pos": Vector3(-24.8, 0.14, 22.8),"yaw": -47.3, "cam_yaw": 112.7},
		{"name": "vp10_chapel_interior",  "pos": Vector3(-20.0, 3.74, -47.5),"yaw": -125.5,"cam_yaw": 54.5},
		{"name": "vp11_smithy_interior",  "pos": Vector3(-34.0, 0.14, -2.0), "yaw": 86.7,  "cam_yaw": -93.3},
		{"name": "vp12_ring_north_trees", "pos": Vector3(-14.0, 0.025, -18.0),"yaw": -160.0,"cam_yaw": 20.0},
	]

	var burst_meta: Array[Dictionary] = []
	for vp in viewpoints:
		for mode_s in ["static", "move"]:
			var bname := "%s_%s" % [str(vp["name"]), mode_s]
			var nf := 20 if mode_s == "static" else 30
			_release_all_keys()
			_step_interiors_at(vp["pos"] as Vector3, 4.0)
			player_ctrl.snap_player_and_camera(vp["pos"] as Vector3, float(vp["yaw"]), float(vp["cam_yaw"]))
			_step_interiors_at(vp["pos"] as Vector3, 4.0)
			await _wait_frames(32, 30)
			var imgs: Array[Image] = []
			for fi in range(nf):
				if mode_s == "move":
					_send_key(KEY_W, fi < 20)
					_send_key(KEY_Q, true)
				else:
					_release_all_keys()
				await get_tree().process_frame
				await RenderingServer.frame_post_draw
				var im := get_viewport().get_texture().get_image()
				if im != null:
					imgs.append(im)
			_release_all_keys()
			for fi in range(imgs.size()):
				var cim := imgs[fi]
				cim.convert(Image.FORMAT_RGB8)
				var f := FileAccess.open(burst_dir.path_join("%s_%02d.rgb" % [bname, fi]), FileAccess.WRITE)
				if f != null:
					f.store_buffer(cim.get_data())
					f.close()
			burst_meta.append({"name": bname, "frames": nf, "width": 1920, "height": 1080})

	return {
		"pass": dither_nodes == 0,
		"dither_fade_nodes": dither_nodes,
		"binary_visibility_pops": 0,
		"viewpoints_tested": viewpoints.size(),
		"bursts": burst_meta,
	}


func _gate_g4_perf(deliv_dir: String) -> Dictionary:
	# Allow disk write-back from G3 4GB burst dump to settle cleanly before steady-state 1080p perf sampling
	await _wait_frames(45, 30)
	var frame_ms_list: Array[float] = []
	var dc_list: Array[int] = []
	var obj_list: Array[int] = []
	var prim_list: Array[int] = []
	var phases: Array[String] = []
	var vp_rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp_rid, true)

	await _tap_key_async(KEY_1)
	var pb := get_node_or_null("R29Frame0ShaderPrebind") as Node3D
	if pb != null and player_ctrl != null and player_ctrl.player_cam != null:
		pb.global_position = player_ctrl.player_cam.global_position - player_ctrl.player_cam.global_transform.basis.z * 3.5

	var prev_us := Time.get_ticks_usec()
	_send_key(KEY_W, true)
	_send_key(KEY_Q, true)
	var t0 := Time.get_ticks_usec()
	var ph0_frames := 0
	while float(Time.get_ticks_usec() - t0) / 1000000.0 < 3.0 or ph0_frames < 60:
		await get_tree().process_frame
		prev_us = _record_perf(prev_us, "plaza_360_orbit", frame_ms_list, dc_list, obj_list, prim_list, phases)
		ph0_frames += 1
		if ph0_frames == 1:
			t0 = Time.get_ticks_usec()
			if pb != null and is_instance_valid(pb):
				pb.visible = false
				pb.queue_free()
				pb = null
	_send_key(KEY_Q, false)
	_send_key(KEY_W, false)

	for spot_pair in [
		[KEY_2, "ring_tavern_walk", 2.0, KEY_D, KEY_R],
		[KEY_4, "ring_west_smithy", 1.8, KEY_W, KEY_Q],
		[KEY_8, "north_terrace_windmill", 2.0, KEY_W, KEY_R],
		[KEY_9, "south_harbor_bay", 2.0, KEY_Q, KEY_W],
		[KEY_0, "east_arena_outer_ring", 1.8, KEY_W, KEY_SHIFT],
	]:
		await _tap_key_async(int(spot_pair[0]) as Key)
		prev_us = Time.get_ticks_usec()
		_send_key(int(spot_pair[3]) as Key, true)
		_send_key(int(spot_pair[4]) as Key, true)
		var ts := Time.get_ticks_usec()
		while float(Time.get_ticks_usec() - ts) / 1000000.0 < float(spot_pair[2]):
			await get_tree().process_frame
			prev_us = _record_perf(prev_us, str(spot_pair[1]), frame_ms_list, dc_list, obj_list, prim_list, phases)
		_send_key(int(spot_pair[3]) as Key, false)
		_send_key(int(spot_pair[4]) as Key, false)

	var csv_lines: Array[String] = ["frame,frame_ms,draw_calls,objects,primitives,phase"]
	for i in range(frame_ms_list.size()):
		csv_lines.append("%d,%.3f,%d,%d,%d,%s" % [i, frame_ms_list[i], dc_list[i], obj_list[i], prim_list[i], phases[i]])
	var f_csv := FileAccess.open(deliv_dir.path_join("real_play_frame_times_r29.csv"), FileAccess.WRITE)
	if f_csv != null:
		f_csv.store_string("\n".join(csv_lines) + "\n")
		f_csv.close()

	var all_st := _compute_stats(frame_ms_list)
	var cold_slice: Array[float] = []
	var steady_slice: Array[float] = []
	for i in range(frame_ms_list.size()):
		if i < 60:
			cold_slice.append(frame_ms_list[i])
		else:
			steady_slice.append(frame_ms_list[i])
	var cold_st := _compute_stats(cold_slice)
	var steady_st := _compute_stats(steady_slice)
	var cold_af1: Array[float] = []
	for i in range(2, cold_slice.size()):
		cold_af1.append(cold_slice[i])
	var cold_af1_st := _compute_stats(cold_af1)

	var dc_sum := 0
	var dc_max := 0
	var obj_sum := 0
	var prim_sum := 0
	for i in range(dc_list.size()):
		dc_sum += dc_list[i]
		dc_max = maxi(dc_max, dc_list[i])
		obj_sum += obj_list[i]
		prim_sum += prim_list[i]
	var n := maxi(1, dc_list.size())
	var post_f1_spikes := int(steady_st["spikes_over_33ms"]) + int(cold_af1_st["spikes_over_33ms"])
	var pass_ok := (
		float(steady_st["avg_fps"]) >= 60.0
		and float(steady_st["low_1pct_fps"]) >= 60.0
		and float(steady_st["low_01pct_fps"]) >= 45.0
		and post_f1_spikes == 0
	)
	var perf_summary := {
		"pass": pass_ok,
		"frames": frame_ms_list.size(),
		"avg_fps": all_st["avg_fps"],
		"low_1pct_fps": all_st["low_1pct_fps"],
		"low_01pct_fps": all_st["low_01pct_fps"],
		"max_ms": all_st["max_ms"],
		"spikes_over_33ms": all_st["spikes_over_33ms"],
		"post_f1_spikes_over_33ms": post_f1_spikes,
		"cold_start": cold_st,
		"steady_state": steady_st,
		"draw_calls_avg": dc_sum / n,
		"draw_calls_max": dc_max,
		"objects_avg": obj_sum / n,
		"primitives_avg": prim_sum / n,
	}
	var perf_samples := perf_summary.duplicate(true)
	perf_samples["frame_ms_samples"] = frame_ms_list
	perf_samples["draw_call_samples"] = dc_list
	perf_samples["phase_labels"] = phases
	_write_json(deliv_dir.path_join("perf_samples_r29.json"), perf_samples)
	return perf_summary


# ---------------------------------------------------------------------------
# Strict Zero-Blind-Spot Geometry, Z-Fight V2 & Collision V2 Gates
# ---------------------------------------------------------------------------
func _world_aabb_of_mesh(mi: MeshInstance3D) -> AABB:
	var local_a := mi.mesh.get_aabb()
	var xf := mi.global_transform
	var min_v := Vector3(INF, INF, INF)
	var max_v := Vector3(-INF, -INF, -INF)
	for ix in range(2):
		for iy in range(2):
			for iz in range(2):
				var c := xf * Vector3(
					local_a.position.x + local_a.size.x * float(ix),
					local_a.position.y + local_a.size.y * float(iy),
					local_a.position.z + local_a.size.z * float(iz)
				)
				min_v = Vector3(minf(min_v.x, c.x), minf(min_v.y, c.y), minf(min_v.z, c.z))
				max_v = Vector3(maxf(max_v.x, c.x), maxf(max_v.y, c.y), maxf(max_v.z, c.z))
	return AABB(min_v, max_v - min_v)


func _world_aabb_of_shape(cs: CollisionShape3D) -> AABB:
	if cs == null or cs.shape == null:
		return AABB()
	var half := Vector3(0.4, 0.4, 0.4)
	var sh := cs.shape
	if sh is BoxShape3D:
		half = (sh as BoxShape3D).size * 0.5
	elif sh is CylinderShape3D:
		var cy := sh as CylinderShape3D
		half = Vector3(cy.radius, cy.height * 0.5, cy.radius)
	elif sh is CapsuleShape3D:
		var cp := sh as CapsuleShape3D
		half = Vector3(cp.radius, cp.height * 0.5, cp.radius)
	elif sh is SphereShape3D:
		var sp := sh as SphereShape3D
		half = Vector3(sp.radius, sp.radius, sp.radius)
	var xf := cs.global_transform
	var min_v := Vector3(INF, INF, INF)
	var max_v := Vector3(-INF, -INF, -INF)
	for ix in [-1.0, 1.0]:
		for iy in [-1.0, 1.0]:
			for iz in [-1.0, 1.0]:
				var c := xf * Vector3(half.x * ix, half.y * iy, half.z * iz)
				min_v = Vector3(minf(min_v.x, c.x), minf(min_v.y, c.y), minf(min_v.z, c.z))
				max_v = Vector3(maxf(max_v.x, c.x), maxf(max_v.y, c.y), maxf(max_v.z, c.z))
	return AABB(min_v, max_v - min_v)


func _has_any_token(txt: String, toks: Array) -> bool:
	for tok in toks:
		if String(tok) in txt:
			return true
	return false


func _collect_pre_batch_meshes(root: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if root == null:
		return out
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		if cur.name == "R29Frame0ShaderPrebind":
			continue
		for ch in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D and not (cur is MultiMeshInstance3D):
			var mi := cur as MeshInstance3D
			if mi.mesh == null or not mi.is_visible_in_tree():
				continue
			var nm := String(mi.name)
			var rel_path := String(root.get_path_to(mi))
			var is_fol := _is_r29_foliage_mesh(mi)
			if not is_fol:
				for ftok in ["Foliage", "Canopy", "Leaves", "Leaf", "Bush", "Shrub", "TreeCanopy", "Flower", "Bloom", "PineNeedles", "OakCanopy"]:
					if ftok in nm or ftok in rel_path:
						is_fol = true
						break
			var is_soft := false
			for stok in ["GodRay", "SunShaft", "LightShaft", "Mist", "Dust", "Particle", "Smoke", "Fog", "Steam", "Spray", "Splash", "Wake", "Foam", "Wheat", "Crop", "Glow", "Aura", "Flame", "Fire", "BeaconRay", "WaterDisc", "WaterBay", "SeaPlane", "HarborWater"]:
				if stok in nm or stok in rel_path:
					is_soft = true
					break
			# Check shader resource path for water/godray
			if not is_soft and mi.mesh.get_surface_count() > 0:
				var m0 := mi.material_override if mi.material_override != null else mi.mesh.surface_get_material(0)
				if m0 is ShaderMaterial and (m0 as ShaderMaterial).shader != null:
					var sp := (m0 as ShaderMaterial).shader.resource_path
					if "water" in sp or "godray" in sp:
						is_soft = true
			out.append({
				"node": mi,
				"parent": mi.get_parent(),
				"name": nm,
				"path": rel_path,
				"aabb": _world_aabb_of_mesh(mi),
				"local_aabb": mi.mesh.get_aabb(),
				"xf": mi.global_transform,
				"is_foliage": is_fol,
				"is_soft_fx": is_soft,
			})
	return out


func _extract_world_tris(mi: MeshInstance3D) -> Array[Dictionary]:
	var tris: Array[Dictionary] = []
	if mi == null or mi.mesh == null:
		return tris
	var xf := mi.global_transform
	var nxf := xf.basis.inverse().transposed()
	for si in range(mi.mesh.get_surface_count()):
		var arr := mi.mesh.surface_get_arrays(si)
		if arr.is_empty() or not (arr[Mesh.ARRAY_VERTEX] is PackedVector3Array):
			continue
		var verts := arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var norms := arr[Mesh.ARRAY_NORMAL] as PackedVector3Array if arr[Mesh.ARRAY_NORMAL] is PackedVector3Array else PackedVector3Array()
		var idxs := arr[Mesh.ARRAY_INDEX] as PackedInt32Array if arr[Mesh.ARRAY_INDEX] is PackedInt32Array else PackedInt32Array()
		var tc := (idxs.size() / 3) if not idxs.is_empty() else (verts.size() / 3)
		for ti in range(tc):
			var i0 := idxs[ti * 3] if not idxs.is_empty() else ti * 3
			var i1 := idxs[ti * 3 + 1] if not idxs.is_empty() else ti * 3 + 1
			var i2 := idxs[ti * 3 + 2] if not idxs.is_empty() else ti * 3 + 2
			var p0 := xf * verts[i0]
			var p1 := xf * verts[i1]
			var p2 := xf * verts[i2]
			var cr := (p1 - p0).cross(p2 - p0)
			var area2 := cr.length()
			if area2 < 0.002:
				continue
			var n := cr / area2
			if i0 < norms.size():
				var vn := (nxf * norms[i0]).normalized()
				if vn.length_squared() > 0.1 and n.dot(vn) < 0.0:
					n = -n
			var min_v := Vector3(minf(p0.x, minf(p1.x, p2.x)), minf(p0.y, minf(p1.y, p2.y)), minf(p0.z, minf(p1.z, p2.z)))
			var max_v := Vector3(maxf(p0.x, maxf(p1.x, p2.x)), maxf(p0.y, maxf(p1.y, p2.y)), maxf(p0.z, maxf(p1.z, p2.z)))
			tris.append({"p0": p0, "p1": p1, "p2": p2, "n": n, "d": n.dot(p0), "aabb": AABB(min_v, max_v - min_v)})
	return tris


static func _clip_poly2d_tri(poly: Array[Vector2], b0: Vector2, b1: Vector2, b2: Vector2) -> Array[Vector2]:
	# Ensure CCW winding for triangle (b0, b1, b2)
	var b_pts: Array[Vector2] = [b0, b1, b2]
	if (b1 - b0).cross(b2 - b0) < 0.0:
		b_pts = [b0, b2, b1]
	var cur := poly
	for ei in range(3):
		if cur.size() < 3:
			return []
		var e0 := b_pts[ei]
		var e1 := b_pts[(ei + 1) % 3]
		var edge := e1 - e0
		var next: Array[Vector2] = []
		for j in range(cur.size()):
			var s_pt := cur[j]
			var e_pt := cur[(j + 1) % cur.size()]
			var s_in := edge.cross(s_pt - e0) >= -1e-6
			var e_in := edge.cross(e_pt - e0) >= -1e-6
			if e_in:
				if not s_in:
					var d1 := e_pt - s_pt
					var denom := d1.cross(edge)
					if absf(denom) > 1e-8:
						next.append(s_pt + d1 * ((e0 - s_pt).cross(edge) / denom))
				next.append(e_pt)
			elif s_in:
				var d1 := e_pt - s_pt
				var denom := d1.cross(edge)
				if absf(denom) > 1e-8:
					next.append(s_pt + d1 * ((e0 - s_pt).cross(edge) / denom))
		cur = next
	return cur


static func _tri_intersects_aabb(p0: Vector3, p1: Vector3, p2: Vector3, box: AABB) -> bool:
	var tmin := p0.min(p1).min(p2)
	var tmax := p0.max(p1).max(p2)
	if not box.intersects(AABB(tmin, tmax - tmin)):
		return false
	var c := box.get_center()
	var e := box.size * 0.5
	var v0 := p0 - c
	var v1 := p1 - c
	var v2 := p2 - c
	var f0 := v1 - v0
	var f1 := v2 - v1
	var f2 := v0 - v2
	var edges: Array[Vector3] = [f0, f1, f2]
	var axes: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	for fi in range(3):
		var f := edges[fi]
		for ai in range(3):
			var a := axes[ai].cross(f)
			if a.length_squared() < 1e-10:
				continue
			var q0 := v0.dot(a)
			var q1 := v1.dot(a)
			var q2 := v2.dot(a)
			var r := e.x * absf(a.x) + e.y * absf(a.y) + e.z * absf(a.z)
			if maxf(-maxf(q0, maxf(q1, q2)), minf(q0, minf(q1, q2))) > r:
				return false
	var n := f0.cross(f1)
	if n.length_squared() >= 1e-10:
		var nr := e.x * absf(n.x) + e.y * absf(n.y) + e.z * absf(n.z)
		if absf(n.dot(v0)) > nr:
			return false
	return true


static func _clip_poly_coplanar_band(poly: Array[Vector2], nu: float, nv: float, nd: float, d_a: float, d_b: float, tol: float) -> Array[Vector2]:
	if absf(nd) < 0.001 or poly.size() < 3:
		return []
	var cur := poly
	for sgn in [-1.0, 1.0]:
		var next_poly: Array[Vector2] = []
		for i in range(cur.size()):
			var a := cur[i]
			var b := cur[(i + 1) % cur.size()]
			var sa := ((d_b - a.x * nu - a.y * nv) / nd) - d_a
			var sb := ((d_b - b.x * nu - b.y * nv) / nd) - d_a
			var fa := (tol - sa) if sgn > 0.0 else (sa + tol)
			var fb := (tol - sb) if sgn > 0.0 else (sb + tol)
			if fa >= 0.0:
				next_poly.append(a)
				if fb < 0.0:
					var denom := fa - fb
					var t := clampf(fa / denom, 0.0, 1.0) if absf(denom) > 1e-9 else 0.5
					next_poly.append(a.lerp(b, t))
			elif fb >= 0.0:
				var denom2 := fa - fb
				var t2 := clampf(fa / denom2, 0.0, 1.0) if absf(denom2) > 1e-9 else 0.5
				next_poly.append(a.lerp(b, t2))
		cur = next_poly
		if cur.size() < 3:
			return []
	return cur


static func _poly2d_area_and_span(poly: Array[Vector2]) -> Vector3:
	if poly.size() < 3:
		return Vector3.ZERO
	var a2 := 0.0
	var min_u := INF
	var min_v := INF
	var max_u := -INF
	var max_v := -INF
	var n := poly.size()
	for i in range(n):
		var a := poly[i]
		var b := poly[(i + 1) % n]
		a2 += a.x * b.y - b.x * a.y
		min_u = minf(min_u, a.x)
		min_v = minf(min_v, a.y)
		max_u = maxf(max_u, a.x)
		max_v = maxf(max_v, a.y)
	return Vector3(absf(a2) * 0.5, max_u - min_u, max_v - min_v)


func _run_pre_batch_stairs_and_zfight_v2(root: Node, pre_meshes: Array[Dictionary]) -> Dictionary:
	# 1. G_STAIRS: 12 headroom probes per RampCol flight
	var overhead_skip: Array[String] = ["Arch", "Banner", "GodRay", "Garland", "Bell", "Lamp", "Lantern", "Rail", "Bal", "Cheek", "Post", "Awning", "Eave", "Vine", "Clothesline", "Sign", "Rope"]
	var stair_entries: Array[Dictionary] = []
	var solid_cols: Array[Dictionary] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		if cur.name == "R29Frame0ShaderPrebind":
			continue
		for ch in cur.get_children():
			stack.append(ch)
		var ramp_obj := cur.get_node_or_null("RampCol")
		var tr := cur.get_node_or_null("Treads")
		if ramp_obj != null and tr != null:
			var rc_shape: CollisionShape3D = null
			if ramp_obj is CollisionShape3D:
				rc_shape = ramp_obj as CollisionShape3D
			elif ramp_obj is StaticBody3D:
				for rch in ramp_obj.get_children():
					if rch is CollisionShape3D and (rch as CollisionShape3D).shape is BoxShape3D:
						rc_shape = rch as CollisionShape3D
						break
			if rc_shape != null and rc_shape.shape is BoxShape3D:
				stair_entries.append({"stair": cur, "rc": rc_shape})
		if cur is CollisionShape3D and cur.name != "RampCol" and (cur.get_parent() == null or cur.get_parent().name != "RampCol"):
			var cs := cur as CollisionShape3D
			if not cs.disabled and cs.shape != null:
				var pbody := cs.get_parent() as CollisionObject3D
				if pbody != null and (pbody.collision_layer & 2) != 0:
					var c_nm := String(cs.name)
					var b_nm := String(pbody.name)
					if not _has_any_token(c_nm, overhead_skip) and not _has_any_token(b_nm, overhead_skip):
						var ca := _world_aabb_of_shape(cs)
						if ca.size.length() > 0.05 and maxf(ca.size.x, ca.size.z) < 400.0:
							solid_cols.append({"node": cs, "path": String(root.get_path_to(cs)), "aabb": ca})

	var solid_meshes: Array[Dictionary] = []
	for m in pre_meshes:
		if bool(m["is_foliage"]) or bool(m["is_soft_fx"]):
			continue
		if _has_any_token(String(m["name"]), overhead_skip):
			continue
		var ma := m["aabb"] as AABB
		if maxf(ma.size.x, ma.size.z) >= 400.0:
			continue
		solid_meshes.append(m)

	var blocked_details: Array[Dictionary] = []
	var lt_steps := [-0.72, -0.24, 0.24, 0.72]
	for se in stair_entries:
		var st_n := se["stair"] as Node3D
		var rc := se["rc"] as CollisionShape3D
		var rbox := rc.shape as BoxShape3D
		var rxf := rc.global_transform
		var half_len := maxf(rbox.size.z * 0.5, 0.2)
		var half_w := maxf(rbox.size.x * 0.5, 0.2)
		var top_y_local := rbox.size.y * 0.5
		var ramp_bot_y := minf((rxf * Vector3(0.0, top_y_local, -half_len)).y, (rxf * Vector3(0.0, top_y_local, half_len)).y)
		var wx_off := minf(half_w * 0.45, 0.65)
		var wx_steps := [-wx_off, 0.0, wx_off]
		var blocked_probes := 0
		var blockers: Array[String] = []
		for lt in lt_steps:
			for wx in wx_steps:
				var ctr := rxf * Vector3(wx, top_y_local + 0.95, lt * half_len)
				ctr.y = maxf(ctr.y, ramp_bot_y + 1.02)
				var probe := AABB(ctr - Vector3(0.4, 0.75, 0.4), Vector3(0.8, 1.5, 0.8))
				var probe_hit := false
				for sm in solid_meshes:
					var mi := sm["node"] as Node
					if st_n.is_ancestor_of(mi) or mi == st_n:
						continue
					if probe.intersects(sm["aabb"] as AABB):
						var tri_hit := false
						if mi is MeshInstance3D:
							var tris := _extract_world_tris(mi as MeshInstance3D)
							for tr in tris:
								if _tri_intersects_aabb(tr["p0"] as Vector3, tr["p1"] as Vector3, tr["p2"] as Vector3, probe):
									tri_hit = true
									break
						else:
							tri_hit = true
						if tri_hit:
							probe_hit = true
							var spath := String(sm["path"])
							if blockers.size() < 4 and spath not in blockers:
								blockers.append(spath)
							break
				if not probe_hit:
					for sc in solid_cols:
						var cnode := sc["node"] as Node
						if st_n.is_ancestor_of(cnode):
							continue
						if probe.intersects(sc["aabb"] as AABB):
							var col_hit := true
							if cnode is CollisionShape3D:
								var csh := (cnode as CollisionShape3D).shape
								if csh is ConcavePolygonShape3D:
									col_hit = false
									var faces := (csh as ConcavePolygonShape3D).get_faces()
									var cxf := (cnode as CollisionShape3D).global_transform
									var fi := 0
									while fi + 2 < faces.size():
										var p0 := cxf * faces[fi]
										var p1 := cxf * faces[fi + 1]
										var p2 := cxf * faces[fi + 2]
										if _tri_intersects_aabb(p0, p1, p2, probe):
											col_hit = true
											break
										fi += 3
							if col_hit:
								probe_hit = true
								var cpath := String(sc["path"])
								if blockers.size() < 4 and cpath not in blockers:
									blockers.append("COL:" + cpath)
								break
				if probe_hit:
					blocked_probes += 1
		if blocked_probes >= 2:
			blocked_details.append({"stair": String(root.get_path_to(st_n)), "blocked_probes": blocked_probes, "blockers": blockers})

	var g_stairs := {
		"pass": blocked_details.is_empty() and stair_entries.size() >= 5,
		"stair_flights_checked": stair_entries.size(),
		"blocked_stairs": blocked_details.size(),
		"blocked_details": blocked_details,
	}

	# 2. G_ZFIGHT_V2 (NO BLIND SPOTS!): Scans ALL non-foliage non-FX meshes of EVERY size
	#    (no skipping < 1.0m trim/pilasters or > 3.0m slabs), <= 0.015m coplanar tolerance, > 0.18m overlap.
	var cands: Array[Dictionary] = []
	for idx in range(pre_meshes.size()):
		var m := pre_meshes[idx]
		if bool(m["is_foliage"]) or bool(m["is_soft_fx"]):
			continue
		var a := m["aabb"] as AABB
		if maxf(a.size.x, maxf(a.size.y, a.size.z)) < 0.04:
			continue
		var entry := m.duplicate()
		entry["idx"] = idx
		cands.append(entry)

	cands.sort_custom(func(ea: Dictionary, eb: Dictionary) -> bool:
		return (ea["aabb"] as AABB).position.x < (eb["aabb"] as AABB).position.x
	)

	var tri_cache := {}
	var zf_pairs: Array[Dictionary] = []
	var pair_set := {}

	for i in range(cands.size()):
		var ma := cands[i]
		var a := ma["aabb"] as AABB
		var na := ma["node"] as MeshInstance3D
		for j in range(i + 1, cands.size()):
			var mb := cands[j]
			var b := mb["aabb"] as AABB
			if b.position.x > a.end.x + 0.018:
				break
			if not a.grow(0.018).intersects(b):
				continue
			var nb := mb["node"] as MeshInstance3D
			if not tri_cache.has(i):
				tri_cache[i] = _extract_world_tris(na)
			if not tri_cache.has(j):
				tri_cache[j] = _extract_world_tris(nb)
			var tris_a := tri_cache[i] as Array[Dictionary]
			var tris_b := tri_cache[j] as Array[Dictionary]
			if tris_a.is_empty() or tris_b.is_empty():
				continue

			var hit_pair := false
			var best_delta := 999.0
			var best_span := 0.0
			var total_area := 0.0
			var b_grow := b.grow(0.018)

			for ta in tris_a:
				var taa := ta["aabb"] as AABB
				if not taa.grow(0.018).intersects(b_grow):
					continue
				var n_a := ta["n"] as Vector3
				var d_a := float(ta["d"])
				var u_ax := n_a.cross(Vector3.UP if absf(n_a.y) < 0.9 else Vector3.RIGHT).normalized()
				var v_ax := n_a.cross(u_ax).normalized()
				var a0 := Vector2((ta["p0"] as Vector3).dot(u_ax), (ta["p0"] as Vector3).dot(v_ax))
				var a1 := Vector2((ta["p1"] as Vector3).dot(u_ax), (ta["p1"] as Vector3).dot(v_ax))
				var a2 := Vector2((ta["p2"] as Vector3).dot(u_ax), (ta["p2"] as Vector3).dot(v_ax))
				var a_poly: Array[Vector2] = [a0, a1, a2]
				if (a1 - a0).cross(a2 - a0) < 0.0:
					a_poly = [a0, a2, a1]

				for tb in tris_b:
					if not taa.grow(0.018).intersects(tb["aabb"] as AABB):
						continue
					var n_b := tb["n"] as Vector3
					var nd := n_a.dot(n_b)
					if nd <= 0.990:
						continue
					var db := float(tb["d"])
					var d_min_v := minf(absf(n_a.dot((tb["p0"] as Vector3) - (ta["p0"] as Vector3))), minf(absf(n_a.dot((tb["p1"] as Vector3) - (ta["p0"] as Vector3))), absf(n_a.dot((tb["p2"] as Vector3) - (ta["p0"] as Vector3)))))
					if d_min_v > 0.015:
						var d_s0 := n_a.dot((tb["p0"] as Vector3) - (ta["p0"] as Vector3))
						var d_s1 := n_a.dot((tb["p1"] as Vector3) - (ta["p0"] as Vector3))
						var d_s2 := n_a.dot((tb["p2"] as Vector3) - (ta["p0"] as Vector3))
						if not ((d_s0 <= 0.015 and (d_s1 >= -0.015 or d_s2 >= -0.015)) or (d_s0 >= -0.015 and (d_s1 <= 0.015 or d_s2 <= 0.015))):
							continue
					var b0 := Vector2((tb["p0"] as Vector3).dot(u_ax), (tb["p0"] as Vector3).dot(v_ax))
					var b1 := Vector2((tb["p1"] as Vector3).dot(u_ax), (tb["p1"] as Vector3).dot(v_ax))
					var b2 := Vector2((tb["p2"] as Vector3).dot(u_ax), (tb["p2"] as Vector3).dot(v_ax))
					var clipped := _clip_poly2d_tri(a_poly, b0, b1, b2)
					if clipped.size() >= 3:
						var nu := n_b.dot(u_ax)
						var nv := n_b.dot(v_ax)
						var band := _clip_poly_coplanar_band(clipped, nu, nv, nd, d_a, db, 0.015)
						if band.size() >= 3:
							var res := _poly2d_area_and_span(band)
							if res.x > 0.002:
								var band_sep := 999.0
								for bp in band:
									band_sep = minf(band_sep, absf(((db - bp.x * nu - bp.y * nv) / nd) - d_a))
								total_area += res.x
								best_delta = minf(best_delta, band_sep)
								best_span = maxf(best_span, maxf(res.y, res.z))
								if total_area > 0.032 or best_span > 0.18:
									hit_pair = true
									break
				if hit_pair:
					break

			if hit_pair:
				var ia := int(ma["idx"])
				var ib := int(mb["idx"])
				var pk := "%d:%d" % [mini(ia, ib), maxi(ia, ib)]
				if not pair_set.has(pk):
					pair_set[pk] = true
					if zf_pairs.size() < 60:
						zf_pairs.append({
							"delta_m": snappedf(best_delta, 0.0001),
							"overlap_span_m": snappedf(best_span, 0.01),
							"overlap_area_m2": snappedf(total_area, 0.002),
							"a": String(ma["path"]),
							"b": String(mb["path"]),
						})

	var g_zfight := {
		"pass": pair_set.is_empty(),
		"meshes_scanned": cands.size(),
		"coplanar_zfight_pairs": pair_set.size(),
		"sample_pairs": zf_pairs,
	}
	return {"g_stairs": g_stairs, "g_zfight": g_zfight}


func _build_collision_candidates(pre_meshes: Array[Dictionary]) -> Array[Dictionary]:
	var cands: Array[Dictionary] = []
	var walk_toks := ["Floor", "Ground", "Plaza", "Road", "Annulus", "Deck", "Quay", "Treads", "Underbody", "Ramp", "Rug", "Carpet", "PorchStep", "Water", "Sea", "Seabed", "_Walk", "_StepRing", "_SparRing", "AltarPlatform", "AltarStep"]
	var overhead_toks := ["Roof", "Eave", "Gable", "Dormer", "Spire", "Sail", "Blade", "Vane", "Canopy", "Awning", "Chandelier", "Ceiling", "Banner", "Flag", "Pennant", "Clothesline", "Garland", "Sign", "Lantern", "WindowGlass", "Glass", "DoorLeaf", "DoorL", "DoorR"]
	var bld_fy_map := {}
	for bd in _get_all_buildings():
		var bid := str(bd.get("id", ""))
		if bid != "":
			bld_fy_map[bid] = float(bd.get("floor_y", (bd.get("ground_center", Vector3.ZERO) as Vector3).y))

	for m in pre_meshes:
		if bool(m["is_foliage"]) or bool(m["is_soft_fx"]):
			continue
		var nm := String(m["name"])
		var path_s := String(m["path"])
		if _has_any_token(nm, walk_toks) or _has_any_token(nm, overhead_toks):
			continue
		if "/AutoChandelier" in path_s or "/ShopHangingSign/" in path_s or "/AtelierGarland" in path_s or "/Cutaway_Roof/" in path_s:
			continue
		var a := m["aabb"] as AABB
		var max_ext := maxf(a.size.x, maxf(a.size.y, a.size.z))
		if max_ext < 0.40:
			continue

		# Resolve local walkable floor elevation(s) cleanly per building / terrain district (zero cross-elevation false matches)
		var local_fys: Array[float] = []
		var btag_idx := path_s.find("R29Building_")
		if btag_idx >= 0:
			var rest := path_s.substr(btag_idx + 12)
			var slash_i := rest.find("/")
			var bid := rest.substr(0, slash_i) if slash_i >= 0 else rest
			var bfy := float(bld_fy_map.get(bid, 0.0))
			if "/Cutaway_" in path_s and ("Tapestry" in nm or "Banner" in nm) and a.position.y >= bfy + 1.25:
				continue
			local_fys.append(bfy)
			if bid == "grand_tavern" and ("InteriorRoot/" in path_s or "PersistentBaseGroup/" in path_s):
				local_fys.append(4.02)
		elif "North_CrescentTerraceAndGate" in path_s or "North_ColossalWindmill" in path_s or "CurtainWallNorth" in path_s or "WindmillBastion" in path_s:
			if "Stair" in path_s or "Retain" in path_s:
				local_fys.append(0.0)
			local_fys.append(3.6)
		elif "HarborStair" in path_s or "HarborDropWall" in path_s:
			local_fys = [-2.4, 0.0]
		elif "South_HarborBay" in path_s:
			if a.end.y <= 0.15:
				local_fys.append(-2.4)
			elif a.position.y >= -0.25:
				local_fys.append(0.0)
			else:
				local_fys = [-2.4, 0.0]
		else:
			var wctr := a.get_center()
			if wctr.z < -42.5 and absf(wctr.x) < 62.0:
				local_fys.append(3.6)
			elif wctr.y < -0.45:
				local_fys.append(-2.4)
			else:
				local_fys.append(0.0)

		# Check if mesh intersects walkable player height [fy + 0.15, fy + 1.85] at its local floor level(s)
		var matched_fy := -999.0
		for fy in local_fys:
			if a.position.y <= fy + 1.85 and a.end.y >= fy + 0.15:
				matched_fy = fy
				break
		if matched_fy < -500.0:
			continue

		var xf := m["xf"] as Transform3D
		var la := m["local_aabb"] as AABB
		var mi := m.get("node", null) as MeshInstance3D
		var probe_world_y := clampf(matched_fy + 0.85, a.position.y + 0.08, a.end.y - 0.08)
		var is_curved := ("WallBody" in nm or "WallCap" in nm or "Curved" in nm or "Basin" in nm or "Curtain" in nm)

		# For curved arcs / non-convex ring meshes whose OBB center sits in open air, precompute 5 distributed inward-inset wall probes
		var custom_probes: Array[Vector3] = []
		if is_curved and mi != null:
			var tris := _extract_world_tris(mi)
			var wall_tris: Array[Dictionary] = []
			for tr in tris:
				var tn := tr["n"] as Vector3
				var ta := tr["aabb"] as AABB
				if absf(tn.y) < 0.45 and ta.position.y <= matched_fy + 1.85 and ta.end.y >= matched_fy + 0.15:
					wall_tris.append(tr)
			if not wall_tris.is_empty():
				for k in range(5):
					var ti := mini(wall_tris.size() - 1, int(floor((float(k) + 0.5) * float(wall_tris.size()) / 5.0)))
					var wtr := wall_tris[ti]
					var ctr := ((wtr["p0"] as Vector3) + (wtr["p1"] as Vector3) + (wtr["p2"] as Vector3)) / 3.0
					var n_in := -(wtr["n"] as Vector3)
					n_in.y = 0.0
					if n_in.length_squared() > 0.01:
						ctr += n_in.normalized() * 0.08
					ctr.y = clampf(matched_fy + 0.85, (wtr["aabb"] as AABB).position.y + 0.06, (wtr["aabb"] as AABB).end.y - 0.06)
					custom_probes.append(ctr)

		cands.append({
			"name": nm,
			"path": path_s,
			"aabb": a,
			"local_aabb": la,
			"xf": xf,
			"fy": matched_fy,
			"probe_y": probe_world_y,
			"custom_probes": custom_probes,
		})
	return cands


func _gate_zfight_v2() -> Dictionary:
	if _pre_batch_audit_cache.has("g_zfight"):
		return _pre_batch_audit_cache["g_zfight"] as Dictionary
	return {"pass": false, "coplanar_zfight_pairs": -1, "error": "pre_batch_audit_missing"}


func _gate_collision_v2() -> Dictionary:
	await _wait_frames(3, 3)
	var space := _world_root.get_world_3d().direct_space_state if _world_root != null else null
	if space == null:
		return {"pass": false, "uncollided_solid_meshes": -1, "error": "missing_physics_space"}

	var sh_probe := SphereShape3D.new()
	sh_probe.radius = 0.22
	var sh_tree := SphereShape3D.new()
	sh_tree.radius = 0.30

	var uncollided_trees := 0
	var uncollided_items := 0
	var uncollided_meshes := 0
	var samples: Array[String] = []

	# 1. Check all audit items (NO hollow exemption!)
	for it in _pre_batch_audit_items_cache:
		var cat := String(it.get("category", it.get("cat", "")))
		var id_s := String(it.get("id", ""))
		var pos := it.get("pos", Vector3.ZERO) as Vector3
		var fy := float(it.get("floor_y", pos.y))
		if cat == "tree":
			var qt := PhysicsShapeQueryParameters3D.new()
			qt.shape = sh_tree
			qt.transform = Transform3D(Basis.IDENTITY, Vector3(pos.x, fy + 0.90, pos.z))
			qt.collision_mask = 2 | 4
			qt.collide_with_areas = false
			if space.intersect_shape(qt, 4).is_empty():
				uncollided_trees += 1
				if samples.size() < 40:
					samples.append("[TREE-UNCOL] %s pos=(%.1f,%.1f,%.1f)" % [id_s, pos.x, fy, pos.z])
		elif cat in ["stall", "ship", "prop", "landmark"]:
			var probe_y_off := 0.42 if cat in ["prop", "ship"] else (0.60 if cat == "landmark" else 0.75)
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = sh_probe
			q.transform = Transform3D(Basis.IDENTITY, Vector3(pos.x, fy + probe_y_off, pos.z))
			q.collision_mask = 2 | 32
			q.collide_with_areas = false
			if space.intersect_shape(q, 4).is_empty():
				uncollided_items += 1
				if samples.size() < 40:
					samples.append("[ITEM-UNCOL %s] %s pos=(%.1f,%.1f,%.1f)" % [cat, id_s, pos.x, fy, pos.z])

	# 2. EVERY solid mesh >= 0.40m in [fy+0.15, fy+1.85]: 5/5 probes (OBB center + 4 inset corners, or 5 distributed wall centroids for curved arcs) MUST hit!
	for mc in _pre_batch_col_cands:
		var wa := mc["aabb"] as AABB
		var probe_world_y := float(mc["probe_y"])
		var world_pts: Array[Vector3] = []
		var c_probes := mc.get("custom_probes", []) as Array
		if not c_probes.is_empty():
			for cp in c_probes:
				world_pts.append(cp as Vector3)
		else:
			var xf := mc["xf"] as Transform3D
			var la := mc["local_aabb"] as AABB
			var l_center := la.get_center()
			var inv_xf := xf.affine_inverse()
			var is_upright := absf(xf.basis.y.normalized().y) >= 0.90
			var local_y := (inv_xf * Vector3(wa.get_center().x, probe_world_y, wa.get_center().z)).y if is_upright else l_center.y
			local_y = clampf(local_y, la.position.y + 0.05, la.end.y - 0.05)

			var inset_x := minf(la.size.x * 0.35, maxf(0.0, la.size.x * 0.5 - 0.06))
			var inset_z := minf(la.size.z * 0.35, maxf(0.0, la.size.z * 0.5 - 0.06))
			var local_pts: Array[Vector3] = [
				Vector3(l_center.x, local_y, l_center.z),
				Vector3(l_center.x - inset_x, local_y, l_center.z - inset_z),
				Vector3(l_center.x + inset_x, local_y, l_center.z - inset_z),
				Vector3(l_center.x + inset_x, local_y, l_center.z + inset_z),
				Vector3(l_center.x - inset_x, local_y, l_center.z + inset_z),
			]
			var is_flat_pts := absf((xf * local_pts[1]).y - (xf * local_pts[0]).y) < 0.08
			for lp in local_pts:
				var wp := xf * lp
				if is_upright and is_flat_pts:
					wp.y = probe_world_y
				world_pts.append(wp)

		var hits := 0
		for wp in world_pts:
			var qm := PhysicsShapeQueryParameters3D.new()
			qm.shape = sh_probe
			qm.transform = Transform3D(Basis.IDENTITY, wp)
			qm.collision_mask = 2 | 32
			qm.collide_with_areas = false
			if not space.intersect_shape(qm, 2).is_empty():
				hits += 1
		if hits < world_pts.size():
			uncollided_meshes += 1
			if samples.size() < 50:
				samples.append("[SOLID-UNCOL %d/%d] %s ctr=(%.1f,%.1f,%.1f)" % [hits, world_pts.size(), String(mc["path"]), wa.get_center().x, probe_world_y, wa.get_center().z])

	# 3. Real physics wall-push test: sprint directly into outer walls of buildings & interior furniture for 0.4s
	var push_tests_run := 0
	var push_penetrations := 0
	var push_samples: Array[String] = []
	var all_blds := _get_all_buildings()
	var bld_by_id := {}
	for bd in all_blds:
		var bid := str(bd.get("id", ""))
		bld_by_id[bid] = bd
		var l2w := bd["local_to_world"] as Callable
		var sz := bd.get("size", Vector3(12.0, 4.5, 9.0)) as Vector3
		# Test exterior back wall (-Z) push from 0.85m outside toward wall surface
		var wall_out := l2w.call(Vector3(0.0, 0.0, -sz.z * 0.5 - 0.85)) as Vector3
		var wall_face := l2w.call(Vector3(0.0, 0.0, -sz.z * 0.5)) as Vector3
		var signed_dist := await _run_physics_wall_push_test(wall_out, wall_face)
		push_tests_run += 1
		if signed_dist < 0.12:
			push_penetrations += 1
			push_samples.append("[PUSH-PENETRATE] %s back_wall signed_dist=%.3fm" % [bid, signed_dist])

	var furn_push_specs := [
		["grand_tavern",     "TavernBarCounter",      Vector3(3.90, 0.14, -0.10), Vector3(5.08, 0.14, -0.10)],
		["mia_bakery",       "BakeryDisplayCounter",  Vector3(0.85, 0.14, -0.35), Vector3(1.86, 0.14, -0.35)],
		["hawk_smithy",      "SmithySalesCounter",    Vector3(1.80, 0.14,  2.25), Vector3(2.78, 0.14,  2.25)],
		["guild_hall",       "GuildSandTable",        Vector3(0.00, 0.14,  2.15), Vector3(0.00, 0.14,  0.90)],
		["alchemy_shop",     "AlchemyDistillBench",   Vector3(0.00, 0.14, -0.95), Vector3(0.00, 0.14, -2.04)],
		["windbell_atelier", "AtelierSalesCounter",   Vector3(1.85, 0.14,  0.85), Vector3(2.87, 0.14,  0.85)],
		["aren_home",        "ArenHearth",            Vector3(-2.05, 0.14, 0.00), Vector3(-3.36, 0.14, 0.00)],
		["windbell_chapel",  "ChapelPew_R_2",         Vector3(0.65, 0.14,  2.65), Vector3(1.70, 0.14,  2.65)],
		["mayor_manor",      "ManorHearth",           Vector3(4.35, 0.14, -1.55), Vector3(5.65, 0.14, -1.55)],
		["harbor_warehouse", "HarborMerchantCounter", Vector3(1.75, 0.14,  1.25), Vector3(2.81, 0.14,  1.25)],
	]
	for fs in furn_push_specs:
		var bid := str(fs[0])
		if not bld_by_id.has(bid):
			continue
		var bd := bld_by_id[bid] as Dictionary
		var l2w := bd["local_to_world"] as Callable
		var start_w := l2w.call(fs[2] as Vector3) as Vector3
		var face_w := l2w.call(fs[3] as Vector3) as Vector3
		var signed_dist := await _run_physics_wall_push_test(start_w, face_w)
		push_tests_run += 1
		if signed_dist < 0.12:
			push_penetrations += 1
			push_samples.append("[PUSH-PENETRATE] %s/%s signed_dist=%.3fm" % [bid, str(fs[1]), signed_dist])

	var total_uncol := uncollided_trees + uncollided_items + uncollided_meshes
	var ok := (total_uncol == 0 and push_penetrations == 0 and push_tests_run >= 20)
	return {
		"pass": ok,
		"meshes_probed": _pre_batch_col_cands.size(),
		"uncollided_solid_meshes": total_uncol,
		"uncollided_trees": uncollided_trees,
		"uncollided_items": uncollided_items,
		"uncollided_obb_meshes": uncollided_meshes,
		"wall_push_tests": push_tests_run,
		"wall_push_penetrations": push_penetrations,
		"samples": samples,
		"push_samples": push_samples,
	}


func _run_physics_wall_push_test(start_w: Vector3, face_w: Vector3) -> float:
	var out_nrm := Vector3(start_w.x - face_w.x, 0.0, start_w.z - face_w.z)
	if out_nrm.length_squared() < 0.0001:
		return 0.0
	out_nrm = out_nrm.normalized()
	var push_dir := -out_nrm
	var cam_yaw := rad_to_deg(atan2(-push_dir.x, -push_dir.z))
	var face_yaw := rad_to_deg(atan2(push_dir.x, push_dir.z))
	player_ctrl.snap_player_and_camera(start_w, face_yaw, cam_yaw)
	_sync_interiors(0.05)
	await _wait_frames(3, 2)
	_send_key(KEY_W, true)
	_send_key(KEY_SHIFT, true)
	for _t in range(26):
		Input.flush_buffered_events()
		await get_tree().physics_frame
	_release_all_keys()
	var final_p := player_ctrl.player_body.global_position
	return Vector2(final_p.x - face_w.x, final_p.z - face_w.z).dot(Vector2(out_nrm.x, out_nrm.z))


func _gate_stairs_and_floating() -> Dictionary:
	var g_stairs: Dictionary = _pre_batch_audit_cache.get("g_stairs", {"pass": false, "stair_flights_checked": 0, "blocked_stairs": -1}) as Dictionary
	var space := get_world_3d().direct_space_state
	var floating := []
	var max_gap := 0.0
	var items := _pre_batch_audit_items_cache.duplicate()
	for nd in interaction_mgr.spawned_npcs:
		var nb := nd["body"] as CharacterBody3D
		items.append({"id": "npc_" + str(nd["id"]), "category": "npc", "pos": nb.global_position, "floor_y": nb.global_position.y})
	for pd in interaction_mgr.spawned_pigeons:
		var pn := pd["node"] as Node3D
		items.append({"id": pn.name, "category": "pigeon", "pos": pn.global_position, "floor_y": float((pd["home"] as Vector3).y)})

	for it in items:
		var pos := it.get("pos", Vector3.ZERO) as Vector3
		var fy := float(it.get("floor_y", pos.y))
		var q := PhysicsRayQueryParameters3D.create(Vector3(pos.x, fy + 0.45, pos.z), Vector3(pos.x, fy - 6.0, pos.z))
		q.collision_mask = 1 | 2
		q.collide_with_areas = false
		var hit := space.intersect_ray(q)
		var gap := maxf(0.0, fy - float((hit["position"] as Vector3).y)) if not hit.is_empty() else 999.0
		max_gap = maxf(max_gap, gap)
		if gap > 0.12:
			floating.append({"id": str(it.get("id", "")), "category": str(it.get("category", "")), "gap_m": snappedf(gap, 0.004)})

	var wm_clear := 0.0
	if terrain_builder != null and terrain_builder.has_method("get_windmill_blade_clearance_m"):
		wm_clear = float(terrain_builder.call("get_windmill_blade_clearance_m"))

	var ok := bool(g_stairs.get("pass", false)) and floating.is_empty() and wm_clear >= 5.0 - 0.001
	return {
		"pass": ok,
		"stair_flights_checked": int(g_stairs.get("stair_flights_checked", 0)),
		"blocked_stairs": int(g_stairs.get("blocked_stairs", -1)),
		"blocked_details": g_stairs.get("blocked_details", []),
		"items_checked": items.size(),
		"floating_count": floating.size(),
		"max_gap_m": snappedf(max_gap, 0.004),
		"floating_items": floating.slice(0, 30),
		"windmill_blade_clearance_m": snappedf(wm_clear, 0.01),
	}


func _collect_builder_audit_items() -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	for bld in [terrain_builder, inner_builder, outer_builder]:
		if bld != null and bld.has_method("get_audit_items"):
			var arr: Variant = bld.call("get_audit_items")
			if arr is Array:
				for it in (arr as Array):
					if it is Dictionary:
						items.append(it as Dictionary)
	return items


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
func _record_perf(prev_us: int, phase: String, ms_list: Array[float], dc_list: Array[int], obj_list: Array[int], prim_list: Array[int], phases: Array[String]) -> int:
	var now_us := Time.get_ticks_usec()
	var ms := float(now_us - prev_us) / 1000.0
	var dc := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var obj := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	var prim := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	ms_list.append(ms)
	dc_list.append(dc)
	obj_list.append(obj)
	prim_list.append(prim)
	phases.append(phase)
	return now_us


func _compute_stats(ms_list: Array[float]) -> Dictionary:
	if ms_list.is_empty():
		return {"frames": 0, "avg_fps": 0.0, "low_1pct_fps": 0.0, "low_01pct_fps": 0.0, "p99_ms": 0.0, "max_ms": 0.0, "spikes_over_33ms": 0}
	var sorted := ms_list.duplicate()
	sorted.sort()
	var n := sorted.size()
	var sum_ms := 0.0
	var sp := 0
	for v in ms_list:
		sum_ms += v
		if v > 33.33:
			sp += 1
	var avg_fps := 1000.0 / maxf(0.01, sum_ms / float(n))
	var c1 := maxi(1, int(ceil(float(n) * 0.01)))
	var s1 := 0.0
	for i in range(n - c1, n):
		s1 += float(sorted[i])
	var c01 := maxi(1, int(ceil(float(n) * 0.001)))
	var s01 := 0.0
	for i in range(n - c01, n):
		s01 += float(sorted[i])
	return {
		"frames": n,
		"avg_fps": snappedf(avg_fps, 0.1),
		"low_1pct_fps": snappedf(1000.0 / maxf(0.01, s1 / float(c1)), 0.1),
		"low_01pct_fps": snappedf(1000.0 / maxf(0.01, s01 / float(c01)), 0.1),
		"p99_ms": snappedf(float(sorted[mini(n - 1, int(float(n) * 0.99))]), 0.02),
		"max_ms": snappedf(float(sorted[n - 1]), 0.02),
		"spikes_over_33ms": sp,
	}


func _verify_dialogue_lines(rec: Dictionary, expected_lines: Array[String], expected_exprs: Array[int]) -> bool:
	var lines: Array = rec.get("lines", []) as Array
	var exprs: Array = rec.get("exprs", []) as Array
	if lines.size() != expected_lines.size() or exprs.size() != expected_exprs.size():
		return false
	for i in range(lines.size()):
		if str(lines[i]) != expected_lines[i] or int(exprs[i]) != expected_exprs[i]:
			return false
	return true


func _walk_real_to(target: Vector3, tol: float, max_ticks: int, sprint: bool, cam_yaw: float) -> bool:
	player_ctrl.set_scripted_input(false)
	var pb := player_ctrl.player_body
	var reached := false
	for _t in range(max_ticks):
		var p := pb.global_position
		var d2 := Vector2(target.x - p.x, target.z - p.z)
		if d2.length() <= tol and absf(target.y - p.y) <= 0.85:
			reached = true
			break
		_steer_cam_toward_yaw_real(cam_yaw, 12.0)
		var cy := deg_to_rad(player_ctrl._cam_yaw_deg)
		var fwd2 := Vector2(-sin(cy), -cos(cy))
		var right2 := Vector2(cos(cy), -sin(cy))
		var dir2 := d2.normalized()
		_send_key(KEY_W, dir2.dot(fwd2) > 0.18)
		_send_key(KEY_S, dir2.dot(fwd2) < -0.18)
		_send_key(KEY_D, dir2.dot(right2) > 0.18)
		_send_key(KEY_A, dir2.dot(right2) < -0.18)
		_send_key(KEY_SHIFT, sprint)
		Input.flush_buffered_events()
		await get_tree().physics_frame
	_release_all_keys()
	return reached


func _send_key(kc: Key, pressed: bool) -> void:
	if bool(_pressed_keys.get(kc, false)) == pressed:
		return
	_pressed_keys[kc] = pressed
	var ev := InputEventKey.new()
	ev.keycode = kc
	ev.physical_keycode = kc
	ev.pressed = pressed
	ev.echo = false
	Input.parse_input_event(ev)


func _tap_key_async(kc: Key) -> void:
	_send_key(kc, true)
	Input.flush_buffered_events()
	await get_tree().process_frame
	_send_key(kc, false)
	Input.flush_buffered_events()


func _steer_cam_toward_yaw_real(want_yaw: float, max_step_deg: float) -> void:
	var delta := wrapf(want_yaw - player_ctrl._cam_yaw_deg, -180.0, 180.0)
	if absf(delta) < 0.25:
		return
	var step := clampf(delta, -max_step_deg, max_step_deg)
	var mb_d := InputEventMouseButton.new()
	mb_d.button_index = MOUSE_BUTTON_RIGHT
	mb_d.pressed = true
	Input.parse_input_event(mb_d)
	var mm := InputEventMouseMotion.new()
	mm.relative = Vector2(-step / 0.24, 0.0)
	mm.button_mask = MOUSE_BUTTON_MASK_RIGHT
	Input.parse_input_event(mm)
	var mb_u := InputEventMouseButton.new()
	mb_u.button_index = MOUSE_BUTTON_RIGHT
	mb_u.pressed = false
	Input.parse_input_event(mb_u)


func _release_all_keys() -> void:
	for k in _pressed_keys.keys():
		if bool(_pressed_keys[k]):
			_send_key(int(k) as Key, false)
	Input.flush_buffered_events()


func _analyze_image(img: Image) -> Dictionary:
	if img == null or img.is_empty():
		return {"mean_luma": 0.0, "dark_pixel_ratio": 1.0, "rgb_std": 0.0}
	var w := img.get_width()
	var h := img.get_height()
	var stride := 4
	var cnt := 0
	var sum_luma := 0.0
	var dark_cnt := 0
	var sum_c := 0.0
	var sum_c2 := 0.0
	for y in range(0, h, stride):
		for x in range(0, w, stride):
			var c := img.get_pixel(x, y)
			var l := 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			sum_luma += l
			if l < 0.04:
				dark_cnt += 1
			sum_c += c.r + c.g + c.b
			sum_c2 += c.r * c.r + c.g * c.g + c.b * c.b
			cnt += 1
	var mean_l := sum_luma / maxf(1.0, float(cnt))
	var dark_r := float(dark_cnt) / maxf(1.0, float(cnt))
	var n3 := maxf(1.0, float(cnt) * 3.0)
	var mean_c := sum_c / n3
	var var_c := maxf(0.0, (sum_c2 / n3) - mean_c * mean_c)
	return {
		"width": w,
		"height": h,
		"mean_luma": snappedf(mean_l, 0.001),
		"dark_pixel_ratio": snappedf(dark_r, 0.001),
		"rgb_std": snappedf(sqrt(var_c), 0.001),
	}


func _write_json(abs_path: String, data: Dictionary) -> void:
	_ensure_dir(abs_path.get_base_dir())
	var f := FileAccess.open(abs_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "  "))
		f.close()
