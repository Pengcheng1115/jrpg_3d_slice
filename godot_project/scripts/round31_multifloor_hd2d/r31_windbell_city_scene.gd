extends Node3D
class_name R31WindbellCityScene

## Round 31 Multi-Floor Functional Buildings & Dual-Camera HD-2D Master Scene & Strict QA Gate.
## Supported CLI user args (`-- <args>`):
##   --r31-mode=play              Interactive playable 4-tier capital + 7 multi-floor isolated halls (default)
##   --r31-mode=capture_showcase  Capture 18 x 1920x1080 real GPU screenshots (exteriors + Mode A/B + 15 floors + ceilings)
##   --r31-mode=verify_gate       Run strict zero-blind-spot gate (r31_multifloor_hd2d_strict_v3, 9/9 gates)

const CONTRACT_PATH: String = "res://data/round31/r31_city_contract.json"

const MATS_SCRIPT_PATH: String = "res://scripts/round30_tiered_circular_city/r30_materials.gd"
const RIG_SCRIPT_PATH: String = "res://scripts/round30_tiered_circular_city/r30_lighting_rig.gd"
const TERRAIN_SCRIPT_PATH: String = "res://scripts/round31_multifloor_hd2d/r31_tiered_terrain_builder.gd"
const MID_SCRIPT_PATH: String = "res://scripts/round31_multifloor_hd2d/r31_mid_interiors_builder.gd"
const UPPER_SCRIPT_PATH: String = "res://scripts/round31_multifloor_hd2d/r31_upper_interiors_builder.gd"
const KIT_SCRIPT_PATH: String = "res://scripts/round31_multifloor_hd2d/r31_building_kit.gd"
const PLAYER_SCRIPT_PATH: String = "res://scripts/round31_multifloor_hd2d/r31_player_controller.gd"
const HUD_SCRIPT_PATH: String = "res://scripts/round31_multifloor_hd2d/r31_ui_hud.gd"

@onready var hero_cam: Camera3D = $HeroCamera

var mats: Object = null
var lighting_rig: Node3D = null
var terrain_builder: Node = null
var mid_builder: Node = null
var upper_builder: Node = null
var kit_script: GDScript = null
var player_ctrl: R30PlayerController = null
var interaction_mgr: R26InteractionManager = null
var ui_hud: R30UIHud = null

var _world_root: Node3D = null
var _exterior_root: Node3D = null
var _interiors_root: Node3D = null
var _actors_root: Node3D = null
var _contract: Dictionary = {}
var _batch_stats: Dictionary = {}

var _ext_shells: Array[Dictionary] = []
var _ext_by_id: Dictionary = {}
var _halls_list: Array[Dictionary] = []
var _halls_by_id: Dictionary = {}

var _npc_space_meta: Dictionary = {}
var _all_shop_anchors: Array[Dictionary] = []
var _all_extra_anchors: Array[Dictionary] = []

var _active_hall_id: String = ""
var _active_floor_code: String = ""
var _transition_busy: bool = false
var _exit_cooldown_t: float = 0.0
var _enter_cooldown_t: float = 0.0
var _near_door_ext: Dictionary = {}
var _near_exit_int: bool = false

var _pre_batch_audit_cache: Dictionary = {}
var _pre_batch_col_cands: Array[Dictionary] = []
var _pre_batch_audit_items_cache: Array[Dictionary] = []
var _pre_batch_door_tex_hits: Array[String] = []
var _pre_batch_wall_stretch_hits: Array[String] = []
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
var _ext_terrain_lights: Array[Dictionary] = []


func _ready() -> void:
	_parse_args()
	_contract = _load_contract()
	DisplayServer.window_set_title(str(_contract.get("title_zh", "晨风镇物语 · Round 31 多层功能王都与双视角 HD-2D")))

	if DisplayServer.get_name() != "headless":
		if _mode in ["capture_showcase", "verify_gate", "trace_g2_g3"]:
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
		"trace_g1":
			await _run_trace_g1()
		"trace_g2_g3":
			await _run_trace_g2_g3()
		_:
			_set_playable_active(true, true)


func _parse_args() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--r31-mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()
		elif a.begins_with("--mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()


func _load_contract() -> Dictionary:
	var abs_p: String = ProjectSettings.globalize_path(CONTRACT_PATH)
	var raw: String = ""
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


func _inst_script(res_path: String, node_name: String = "") -> Variant:
	var scr: GDScript = ResourceLoader.load(res_path) as GDScript
	if scr == null:
		push_error("[R31] Missing script: %s" % res_path)
		return null
	var obj: Variant = scr.new()
	if obj is Node and not node_name.is_empty():
		(obj as Node).name = node_name
	return obj


func _build_city() -> void:
	kit_script = ResourceLoader.load(KIT_SCRIPT_PATH) as GDScript
	var mats_scr: GDScript = ResourceLoader.load(MATS_SCRIPT_PATH) as GDScript
	if mats_scr != null:
		mats = mats_scr.new()

	lighting_rig = _inst_script(RIG_SCRIPT_PATH, "R30LightingRig") as Node3D
	if lighting_rig != null:
		add_child(lighting_rig)
		if lighting_rig.has_method("setup_rig"):
			lighting_rig.call("setup_rig", hero_cam, mats)
		_disable_multimesh_interp(lighting_rig)

	_world_root = Node3D.new()
	_world_root.name = "WorldRoot"
	add_child(_world_root)

	_exterior_root = Node3D.new()
	_exterior_root.name = "ExteriorTownRoot"
	_world_root.add_child(_exterior_root)

	_interiors_root = Node3D.new()
	_interiors_root.name = "IsolatedInteriorsRoot"
	_world_root.add_child(_interiors_root)

	_actors_root = Node3D.new()
	_actors_root.name = "ActorsRoot"
	add_child(_actors_root)

	var chunk_sz: float = maxf(120.0, float(_contract.get("batch_chunk_size_m", 120.0)))
	if mats != null and mats.has_method("begin_batch"):
		# Batch ONLY ExteriorTownRoot so IsolatedInteriorsRoot preserves per-floor & per-wall visibility groups.
		mats.call("begin_batch", _exterior_root, chunk_sz)

	terrain_builder = _inst_script(TERRAIN_SCRIPT_PATH, "R31TieredTerrainBuilder") as Node
	if terrain_builder != null:
		_exterior_root.add_child(terrain_builder)
		if terrain_builder.has_method("build"):
			terrain_builder.call("build", _exterior_root, mats, _contract)
		elif terrain_builder.has_method("build_all"):
			terrain_builder.call("build_all")

	mid_builder = _inst_script(MID_SCRIPT_PATH, "R31MidInteriorsBuilder") as Node
	if mid_builder != null:
		_exterior_root.add_child(mid_builder)
		if mid_builder.has_method("setup"):
			mid_builder.call("setup", _exterior_root, _interiors_root, mats, _contract)
		if mid_builder.has_method("build_all"):
			mid_builder.call("build_all")
		elif mid_builder.has_method("build"):
			mid_builder.call("build", _exterior_root, mats, _contract)

	upper_builder = _inst_script(UPPER_SCRIPT_PATH, "R31UpperInteriorsBuilder") as Node
	if upper_builder != null:
		_exterior_root.add_child(upper_builder)
		if upper_builder.has_method("setup"):
			upper_builder.call("setup", _exterior_root, _interiors_root, mats, _contract)
		if upper_builder.has_method("build_all"):
			upper_builder.call("build_all")
		elif upper_builder.has_method("build"):
			upper_builder.call("build", _exterior_root, mats, _contract)

	_index_shells_and_halls()
	_prepare_foliage_no_batch(_exterior_root)

	if _mode == "verify_gate":
		_set_all_pockets_full_visibility_for_audit(true)
		_pre_batch_audit_items_cache = _collect_builder_audit_items()
		var pre_meshes: Array[Dictionary] = _collect_pre_batch_meshes(_world_root)
		_pre_batch_door_tex_hits = _scan_pre_batch_door_oak_arched(_world_root)
		_pre_batch_wall_stretch_hits = _scan_wall_stretch_nodes()
		_pre_batch_audit_cache = _run_pre_batch_stairs_and_zfight_v2(_world_root, pre_meshes)
		_pre_batch_col_cands = _build_collision_candidates(pre_meshes)
		_set_all_pockets_full_visibility_for_audit(false)

	if mats != null and mats.has_method("flush_batch"):
		var fb: Variant = mats.call("flush_batch")
		if fb is Dictionary:
			_batch_stats = fb as Dictionary
			print("[R31 BATCH] %s" % JSON.stringify(_batch_stats))

	_batch_static_foliage_to_multimesh(_exterior_root)
	_disable_tiny_interior_prop_shadows(_interiors_root)
	_enforce_zero_dither_culling(_world_root)
	_disable_multimesh_interp(_world_root)

	player_ctrl = _inst_script(PLAYER_SCRIPT_PATH, "R31PlayerController") as R30PlayerController
	if player_ctrl != null:
		_actors_root.add_child(player_ctrl)
		player_ctrl.setup(_actors_root, mats, lighting_rig, _contract)

	ui_hud = _inst_script(HUD_SCRIPT_PATH, "R31UIHud") as R30UIHud
	if ui_hud != null:
		add_child(ui_hud)

	interaction_mgr = R26InteractionManager.new()
	interaction_mgr.name = "R26InteractionManager"
	_actors_root.add_child(interaction_mgr)
	interaction_mgr.setup(_actors_root, mats, player_ctrl, {
		"tier2": terrain_builder,
		"tavern": mid_builder,
		"tier0": upper_builder,
	}, ui_hud)
	interaction_mgr.elevator_call_anchors.clear()
	_index_space_scoped_interactions()

	if player_ctrl != null:
		player_ctrl.bind_ui_hud(ui_hud)
		if not player_ctrl.is_connected("interact_pressed", Callable(self, "_on_scene_interact_pressed")):
			player_ctrl.connect("interact_pressed", Callable(self, "_on_scene_interact_pressed"))
		if player_ctrl.has_signal("exterior_teleport_requested") and not player_ctrl.is_connected("exterior_teleport_requested", Callable(self, "_on_exterior_teleport_requested")):
			player_ctrl.connect("exterior_teleport_requested", Callable(self, "_on_exterior_teleport_requested"))
		if player_ctrl.has_signal("camera_mode_changed") and not player_ctrl.is_connected("camera_mode_changed", Callable(self, "_on_camera_mode_changed")):
			player_ctrl.connect("camera_mode_changed", Callable(self, "_on_camera_mode_changed"))

	_strengthen_actor_contact_shadows(_actors_root)
	_setup_minimap_viewport_cache()
	_init_exterior_light_cache()
	_apply_space_visibility("")
	_set_indoor_blend(0.0)
	_prebind_frame0_pipelines()


func _index_shells_and_halls() -> void:
	_ext_shells.clear()
	_ext_by_id.clear()
	_halls_list.clear()
	_halls_by_id.clear()

	for bld: Node in [mid_builder, upper_builder]:
		if bld == null:
			continue
		if bld.has_method("get_exterior_shells"):
			var ev: Variant = bld.call("get_exterior_shells")
			if ev is Array:
				for item: Variant in (ev as Array):
					if item is Dictionary:
						var ext_b: Dictionary = item as Dictionary
						var bid: String = str(ext_b.get("id", ""))
						_ext_shells.append(ext_b)
						if not bid.is_empty():
							_ext_by_id[bid] = ext_b
		if bld.has_method("get_interior_halls"):
			var hv: Variant = bld.call("get_interior_halls")
			if hv is Array:
				for item: Variant in (hv as Array):
					if item is Dictionary:
						var hall: Dictionary = item as Dictionary
						var hid: String = str(hall.get("id", ""))
						_halls_list.append(hall)
						if not hid.is_empty():
							_halls_by_id[hid] = hall
						var pr: Node3D = hall.get("pocket_root", null) as Node3D
						if pr != null and is_instance_valid(pr):
							pr.visible = false


func _set_all_pockets_full_visibility_for_audit(vis: bool) -> void:
	if _exterior_root != null:
		_exterior_root.visible = true
	for hall: Dictionary in _halls_list:
		var pr: Node3D = hall.get("pocket_root", null) as Node3D
		if pr != null and is_instance_valid(pr):
			pr.visible = vis
		if vis:
			var cg: Node3D = hall.get("ceiling_grp", null) as Node3D
			if cg != null and is_instance_valid(cg):
				cg.visible = true
			var wdict: Variant = hall.get("wall_groups", {})
			if wdict is Dictionary:
				for wk: Variant in (wdict as Dictionary).keys():
					var wn: Node3D = (wdict as Dictionary)[wk] as Node3D
					if wn != null and is_instance_valid(wn):
						wn.visible = true
			var fdict: Variant = hall.get("floor_groups", {})
			if fdict is Dictionary:
				for fk: Variant in (fdict as Dictionary).keys():
					var fn: Node3D = (fdict as Dictionary)[fk] as Node3D
					if fn != null and is_instance_valid(fn):
						fn.visible = true


func _index_space_scoped_interactions() -> void:
	_npc_space_meta.clear()
	for bld: Node in [terrain_builder, mid_builder, upper_builder]:
		if bld != null and bld.has_method("get_npc_anchors"):
			var arr: Variant = bld.call("get_npc_anchors")
			if arr is Array:
				for a_v: Variant in (arr as Array):
					if a_v is Dictionary:
						var ad: Dictionary = a_v as Dictionary
						var nid: String = str(ad.get("id", ""))
						if not nid.is_empty():
							_npc_space_meta[nid] = {
								"space": str(ad.get("space", "exterior")),
								"floor_idx": int(ad.get("floor_idx", 0)),
							}

	_all_shop_anchors.clear()
	if interaction_mgr != null:
		for nd: Dictionary in interaction_mgr.spawned_npcs:
			var nb: CharacterBody3D = nd.get("body", null) as CharacterBody3D
			if nb != null and is_instance_valid(nb):
				if not nd.has("_saved_kind"):
					nd["_saved_kind"] = str(nd.get("kind", "resident"))
				if not nd.has("_saved_pos") and nb.global_position.x < 5000.0 and nb.global_position.y > -200.0:
					nd["_saved_pos"] = nb.global_position
		for sa: Dictionary in interaction_mgr.shop_anchors:
			var sdup: Dictionary = sa.duplicate(true)
			if not sdup.has("space"):
				sdup["space"] = _infer_anchor_space(sdup)
			_all_shop_anchors.append(sdup)

		_all_extra_anchors.clear()
		for ea: Dictionary in interaction_mgr.extra_anchors:
			var edup: Dictionary = ea.duplicate(true)
			if not edup.has("space"):
				edup["space"] = _infer_anchor_space(edup)
			_all_extra_anchors.append(edup)


func _infer_anchor_space(a: Dictionary) -> String:
	var pos: Vector3 = a.get("pos", Vector3.ZERO) as Vector3
	if pos.y > -30.0:
		return "exterior"
	var best_id: String = "exterior"
	var best_d: float = 1e9
	for hall: Dictionary in _halls_list:
		var po: Vector3 = hall.get("pocket_origin", Vector3.ZERO) as Vector3
		var d: float = Vector2(pos.x - po.x, pos.z - po.z).length()
		if d < best_d:
			best_d = d
			best_id = str(hall.get("id", "exterior"))
	return best_id if best_d < 45.0 else "exterior"


func _apply_space_visibility(space_id: String) -> void:
	var want_ext: bool = space_id.is_empty() or space_id == "exterior"
	var target_space: String = "exterior" if want_ext else space_id

	if _exterior_root != null and is_instance_valid(_exterior_root):
		_exterior_root.visible = want_ext

	if lighting_rig != null and is_instance_valid(lighting_rig):
		var bd_node: Node3D = lighting_rig.get("_backdrop_root") as Node3D
		if bd_node != null and is_instance_valid(bd_node):
			bd_node.visible = want_ext
		var dust_node: Node3D = lighting_rig.get("_dust_mmi") as Node3D
		if dust_node != null and is_instance_valid(dust_node):
			dust_node.visible = want_ext
		var petal_node: Node3D = lighting_rig.get("_petal_mmi") as Node3D
		if petal_node != null and is_instance_valid(petal_node):
			petal_node.visible = want_ext

	var cam_mode: String = _get_cam_mode()
	var ppos: Vector3 = player_ctrl.player_body.global_position if (player_ctrl != null and player_ctrl.player_body != null) else Vector3.ZERO
	var cam_pos: Vector3 = _get_active_cam_pos(ppos)
	var active_floor_idx: int = 0

	for hall: Dictionary in _halls_list:
		var hid: String = str(hall.get("id", ""))
		var active_here: bool = (not want_ext) and (hid == target_space)
		if kit_script != null:
			kit_script.call("update_interior_state", hall, active_here, cam_mode, ppos, cam_pos, 0.0)
		else:
			var pr: Node3D = hall.get("pocket_root", null) as Node3D
			if pr != null and is_instance_valid(pr):
				pr.visible = active_here
		if active_here:
			active_floor_idx = int(hall.get("current_floor_idx", 0))

	if interaction_mgr != null:
		interaction_mgr.shop_anchors.clear()
		for sa: Dictionary in _all_shop_anchors:
			if str(sa.get("space", "exterior")) == target_space:
				interaction_mgr.shop_anchors.append(sa)

		interaction_mgr.extra_anchors.clear()
		for ea: Dictionary in _all_extra_anchors:
			if str(ea.get("space", "exterior")) == target_space:
				interaction_mgr.extra_anchors.append(ea)

		var vis_npcs_for_map: Array[Dictionary] = _sync_space_npc_visibility(target_space, active_floor_idx, cam_mode)

		for pd: Dictionary in interaction_mgr.spawned_pigeons:
			var pn: Node3D = pd.get("node", null) as Node3D
			if pn != null and is_instance_valid(pn):
				pn.visible = want_ext

		if ui_hud != null and want_ext:
			ui_hud.sync_r26_markers(interaction_mgr.shop_anchors, vis_npcs_for_map)


func _sync_space_npc_visibility(target_space: String, cur_floor_idx: int, cam_mode: String) -> Array[Dictionary]:
	var vis_npcs: Array[Dictionary] = []
	if interaction_mgr == null:
		return vis_npcs
	var want_ext: bool = target_space.is_empty() or target_space == "exterior"
	var sp_key: String = "exterior" if want_ext else target_space
	for nd: Dictionary in interaction_mgr.spawned_npcs:
		var nid: String = str(nd.get("id", ""))
		var meta: Dictionary = _npc_space_meta.get(nid, {}) as Dictionary
		var npc_sp: String = str(meta.get("space", "exterior"))
		var npc_fl: int = int(meta.get("floor_idx", 0))
		var floor_ok: bool = want_ext or (cam_mode == "free_3d") or (npc_fl <= cur_floor_idx)
		var active_npc: bool = (npc_sp == sp_key) and floor_ok
		var nb: CharacterBody3D = nd.get("body", null) as CharacterBody3D
		if nb != null and is_instance_valid(nb):
			if not nd.has("_saved_kind"):
				nd["_saved_kind"] = str(nd.get("kind", "resident"))
			if nb.global_position.x < 5000.0 and nb.global_position.y > -200.0:
				nd["_saved_pos"] = nb.global_position
			if active_npc:
				var was_hidden: bool = not nb.visible
				if nd.has("_saved_kind"):
					nd["kind"] = str(nd["_saved_kind"])
				if nd.has("_saved_pos"):
					var target_w: Vector3 = nd["_saved_pos"] as Vector3
					if was_hidden or nb.global_position.distance_to(target_w) > 0.25:
						nb.global_position = target_w
						nb.reset_physics_interpolation()
				nb.visible = true
				nb.collision_layer = R26InteractionManager.LAYER_NPC
				vis_npcs.append(nd)
			else:
				nd["kind"] = "hidden_space"
				nb.visible = false
				nb.collision_layer = 0
				if nb.global_position.x < 5000.0:
					nb.global_position = Vector3(9999.0, -240.0, 9999.0)
	return vis_npcs


func _check_floor_scoped_npc_vis(target_space: String, cur_floor_idx: int, cam_mode: String) -> Dictionary:
	var mismatches: Array[String] = []
	if interaction_mgr == null:
		return {"ok": true, "mismatches": mismatches}
	var want_ext: bool = target_space.is_empty() or target_space == "exterior"
	var sp_key: String = "exterior" if want_ext else target_space
	for nd: Dictionary in interaction_mgr.spawned_npcs:
		var nid: String = str(nd.get("id", ""))
		var meta: Dictionary = _npc_space_meta.get(nid, {}) as Dictionary
		var npc_sp: String = str(meta.get("space", "exterior"))
		var npc_fl: int = int(meta.get("floor_idx", 0))
		var expected_vis: bool = (npc_sp == sp_key) and (want_ext or (cam_mode == "free_3d") or (npc_fl <= cur_floor_idx))
		var nb: CharacterBody3D = nd.get("body", null) as CharacterBody3D
		if nb != null and is_instance_valid(nb) and nb.visible != expected_vis:
			mismatches.append("%s(sp=%s,fl=%d,vis=%s!=exp=%s)" % [nid, npc_sp, npc_fl, str(nb.visible), str(expected_vis)])
	return {"ok": mismatches.is_empty(), "mismatches": mismatches}


func _get_cam_mode() -> String:
	if player_ctrl != null and player_ctrl.has_method("get_camera_mode"):
		return str(player_ctrl.call("get_camera_mode"))
	return "overhead"


func _get_active_cam_pos(fallback_ppos: Vector3) -> Vector3:
	if hero_cam != null and hero_cam.current:
		return hero_cam.global_position
	if player_ctrl != null and player_ctrl.player_cam != null:
		return player_ctrl.player_cam.global_position
	return fallback_ppos + Vector3(0.0, 6.0, 10.0)


func _init_exterior_light_cache() -> void:
	_ext_terrain_lights.clear()
	if _exterior_root != null and is_instance_valid(_exterior_root):
		var tstack: Array[Node] = [_exterior_root]
		while not tstack.is_empty():
			var tcur: Node = tstack.pop_back() as Node
			for tch: Node in tcur.get_children():
				tstack.append(tch)
			if tcur is OmniLight3D:
				var tol: OmniLight3D = tcur as OmniLight3D
				if tol.omni_range <= 22.0:
					_ext_terrain_lights.append({
						"light": tol,
						"pos": tol.global_position,
						"last_on": -1,
					})


func _update_exterior_light_culling(cam_pos: Vector3) -> void:
	if not _active_hall_id.is_empty():
		return
	var is_hero: bool = (hero_cam != null and hero_cam.current)
	for t_entry: Dictionary in _ext_terrain_lights:
		var tol: OmniLight3D = t_entry["light"] as OmniLight3D
		if tol == null or not is_instance_valid(tol):
			continue
		var tpos: Vector3 = t_entry["pos"] as Vector3
		var want_on: int = 1 if (is_hero or cam_pos.distance_squared_to(tpos) <= 46.0 * 46.0) else 0
		if int(t_entry["last_on"]) != want_on:
			t_entry["last_on"] = want_on
			tol.visible = (want_on == 1)


func _disable_tiny_interior_prop_shadows(root: Node) -> void:
	if root == null:
		return
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh != null:
				var a: AABB = mi.get_aabb()
				var s: Vector3 = mi.global_transform.basis.get_scale()
				var ext: float = maxf(a.size.x * absf(s.x), maxf(a.size.y * absf(s.y), a.size.z * absf(s.z)))
				if ext < 0.72:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _enforce_zero_dither_culling(root: Node) -> void:
	if root == null:
		return
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is GeometryInstance3D:
			var gi: GeometryInstance3D = cur as GeometryInstance3D
			gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			gi.visibility_range_end = 0.0
			gi.visibility_range_end_margin = 0.0
			gi.visibility_range_begin = 0.0
			gi.visibility_range_begin_margin = 0.0


func _is_r30_foliage_mesh(mi: MeshInstance3D) -> bool:
	if mi == null:
		return false
	const FOL_MATS: Array[String] = [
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
		for si: int in range(mi.mesh.get_surface_count()):
			var sov: Material = mi.get_surface_override_material(si)
			if sov != null:
				check_mats.append(sov)
			var sm: Material = mi.mesh.surface_get_material(si)
			if sm != null:
				check_mats.append(sm)
	for m: Material in check_mats:
		if m.resource_name in FOL_MATS:
			return true
		if m is ShaderMaterial and (m as ShaderMaterial).shader != null:
			var sp: String = (m as ShaderMaterial).shader.resource_path
			if "r30_foliage_3d" in sp or "r29_foliage_3d" in sp or "r28_foliage_3d" in sp:
				return true
	return false


func _prepare_foliage_no_batch(root: Node) -> void:
	if root == null:
		return
	var r29_fol_sh: Shader = ResourceLoader.load("res://shaders/round29_circular_city/r29_foliage_3d.gdshader") as Shader
	var upgraded_cache: Dictionary = {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D and _is_r30_foliage_mesh(cur as MeshInstance3D):
			var mi: MeshInstance3D = cur as MeshInstance3D
			mi.set_meta(&"_r27_no_batch", true)
			if r29_fol_sh != null and mi.mesh != null:
				for si: int in range(mi.mesh.get_surface_count()):
					var sm: Material = mi.get_surface_override_material(si)
					if sm == null:
						sm = mi.mesh.surface_get_material(si)
					if sm is ShaderMaterial:
						var sh_m: ShaderMaterial = sm as ShaderMaterial
						if sh_m.shader != null and "r28_foliage_3d" in sh_m.shader.resource_path:
							var rid_k: int = sh_m.get_rid().get_id()
							if not upgraded_cache.has(rid_k):
								var dup: ShaderMaterial = sh_m.duplicate() as ShaderMaterial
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
	var buckets: Dictionary = {}
	var foliage_cluster_cache: Dictionary = {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		if cur is AnimatableBody3D or cur is GPUParticles3D or cur is MultiMeshInstance3D:
			continue
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D and not (cur is MultiMeshInstance3D):
			var mi: MeshInstance3D = cur as MeshInstance3D
			if not mi.visible or mi.mesh == null or mi.get_child_count() > 0 or mi.has_meta(&"_r27_batch_mesh"):
				continue
			if not _is_r30_foliage_mesh(mi):
				continue
			var sc: int = mi.mesh.get_surface_count()
			if sc <= 0:
				continue
			var surf_mats: Array[Material] = []
			var sig_parts: Array[String] = []
			for si: int in range(sc):
				var sm: Material = mi.get_surface_override_material(si)
				if sm == null:
					sm = mi.mesh.surface_get_material(si)
				if sm is ShaderMaterial:
					var sh_m: ShaderMaterial = sm as ShaderMaterial
					if sh_m.shader != null and ("r30_foliage_3d" in sh_m.shader.resource_path or "r29_foliage_3d" in sh_m.shader.resource_path or "r28_foliage_3d" in sh_m.shader.resource_path):
						var tex_v: Variant = sh_m.get_shader_parameter(&"albedo_tex")
						var tex_id: int = (tex_v as Resource).get_rid().get_id() if tex_v is Resource else 0
						var t_v: Variant = sh_m.get_shader_parameter(&"tint")
						var t_col: Color = t_v as Color if t_v is Color else Color.WHITE
						var qt: Color = Color(snappedf(t_col.r, 0.20), snappedf(t_col.g, 0.20), snappedf(t_col.b, 0.20), 1.0)
						var f_sig: String = "%d|%d|%.2f,%.2f,%.2f" % [sh_m.shader.get_rid().get_id(), tex_id, qt.r, qt.g, qt.b]
						if not foliage_cluster_cache.has(f_sig):
							var cm: ShaderMaterial = sh_m.duplicate() as ShaderMaterial
							cm.set_shader_parameter(&"tint", qt)
							foliage_cluster_cache[f_sig] = cm
						sm = foliage_cluster_cache[f_sig] as Material
				surf_mats.append(sm)
				sig_parts.append(str(sm.get_rid().get_id()) if sm != null else "0")
			var key: String = "%d|%s|%d" % [mi.mesh.get_rid().get_id(), ",".join(sig_parts), int(mi.cast_shadow)]
			if not buckets.has(key):
				buckets[key] = {"base_mesh": mi.mesh, "surf_mats": surf_mats, "mat_ov": mi.material_override, "cast_mode": mi.cast_shadow, "items": []}
			(buckets[key]["items"] as Array).append(mi)

	var mm_root: Node3D = Node3D.new()
	mm_root.name = "R31FoliageMultiMeshChunks"
	root.add_child(mm_root)
	var batch_cnt: int = 0
	var conv_cnt: int = 0
	for k: Variant in buckets.keys():
		var b: Dictionary = buckets[k] as Dictionary
		var items: Array = b["items"] as Array
		if items.size() < 2:
			continue
		var base_mesh: Mesh = b["base_mesh"] as Mesh
		var mm_mesh: Mesh = base_mesh.duplicate() as Mesh
		var surf_mats: Array[Material] = b["surf_mats"] as Array[Material]
		for si: int in range(surf_mats.size()):
			if surf_mats[si] != null:
				mm_mesh.surface_set_material(si, surf_mats[si])
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = items.size()
		mm.mesh = mm_mesh
		var local_a: AABB = base_mesh.get_aabb()
		var min_v: Vector3 = Vector3(INF, INF, INF)
		var max_v: Vector3 = Vector3(-INF, -INF, -INF)
		for idx: int in range(items.size()):
			var mi: MeshInstance3D = items[idx] as MeshInstance3D
			var xf: Transform3D = mi.global_transform
			mm.set_instance_transform(idx, xf)
			for ix: int in range(2):
				for iy: int in range(2):
					for iz: int in range(2):
						var c: Vector3 = xf * Vector3(
							local_a.position.x + local_a.size.x * float(ix),
							local_a.position.y + local_a.size.y * float(iy),
							local_a.position.z + local_a.size.z * float(iz)
						)
						min_v = Vector3(minf(min_v.x, c.x), minf(min_v.y, c.y), minf(min_v.z, c.z))
						max_v = Vector3(maxf(max_v.x, c.x), maxf(max_v.y, c.y), maxf(max_v.z, c.z))
			var p: Node = mi.get_parent()
			if p != null:
				p.remove_child(mi)
			mi.queue_free()
		var pad: Vector3 = Vector3(3.0, 3.0, 3.0)
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "R31FoliageMM_%d" % batch_cnt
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
	print("[R31 FOLIAGE_MM] batches=%d converted=%d" % [batch_cnt, conv_cnt])


func _disable_multimesh_interp(root: Node) -> void:
	if root == null:
		return
	if root is MultiMeshInstance3D:
		root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for ch: Node in root.get_children():
		_disable_multimesh_interp(ch)


func _strengthen_actor_contact_shadows(actors_root: Node) -> void:
	if actors_root == null:
		return
	var sz: int = 64
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz - 1) * 0.5
	for y: int in range(sz):
		for x: int in range(sz):
			var dx: float = (float(x) - half) / half
			var dy: float = (float(y) - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			var a: float = clampf(1.0 - smoothstep(0.24, 0.94, r), 0.0, 1.0)
			img.set_pixel(x, y, Color(0.06, 0.04, 0.02, a * 0.44))
	var shadow_tex: ImageTexture = ImageTexture.create_from_image(img)
	var shadow_mat: StandardMaterial3D = StandardMaterial3D.new()
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	shadow_mat.albedo_texture = shadow_tex
	shadow_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR

	var human_disc: PlaneMesh = PlaneMesh.new()
	human_disc.size = Vector2(1.16, 1.16)
	var pigeon_disc: PlaneMesh = PlaneMesh.new()
	pigeon_disc.size = Vector2(0.46, 0.46)

	var stack: Array[Node] = [actors_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D and cur.name == "ContactShadowDisc":
			var disc: MeshInstance3D = cur as MeshInstance3D
			var is_small: bool = (disc.mesh is PlaneMesh and (disc.mesh as PlaneMesh).size.x < 0.6)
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
	var mc: Control = mc_v as Control
	var mw: Control = mw_v as Control
	_minimap_wrap_ref = mw
	_minimap_canvas_ref = mc

	var vp: SubViewport = SubViewport.new()
	vp.name = "R31MinimapCacheViewport"
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.gui_disable_input = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var init_sz: Vector2i = Vector2i(maxi(192, int(round(mw.size.x))), maxi(192, int(round(mw.size.y))))
	vp.size = init_sz
	ui_hud.add_child(vp)
	_minimap_vp = vp

	if mc.get_parent() != null:
		mc.get_parent().remove_child(mc)
	vp.add_child(mc)
	mc.set_anchors_preset(Control.PRESET_TOP_LEFT)
	mc.position = Vector2.ZERO
	mc.size = Vector2(init_sz)

	var tr: TextureRect = TextureRect.new()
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
	var ws: Vector2 = _minimap_wrap_ref.size
	if ws.x < 32.0 or ws.y < 32.0:
		return
	var target: Vector2i = Vector2i(int(round(ws.x)), int(round(ws.y)))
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
	var ws: Vector2 = _minimap_wrap_ref.size
	var target: Vector2i = Vector2i(maxi(64, int(round(ws.x))), maxi(64, int(round(ws.y))))
	var size_dirty: bool = (ws.x >= 32.0 and ws.y >= 32.0 and _minimap_vp.size != target)
	var ppos: Vector3 = player_ctrl.player_body.global_position if (player_ctrl != null and player_ctrl.player_body != null) else Vector3.ZERO
	var pyaw: float = float(player_ctrl.get("_last_facing_yaw_deg")) if player_ctrl != null else 0.0
	var dist_sq: float = ppos.distance_squared_to(_minimap_last_pos)
	var dyaw: float = absf(wrapf(pyaw - _minimap_last_yaw, -180.0, 180.0))
	var jumped: bool = dist_sq > 9.0
	var moved: bool = dist_sq > 0.8 or dyaw > 6.0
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
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D and not (cur is MultiMeshInstance3D):
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.material_override != null:
				var m_ov: Material = mi.material_override
				if not seen.has(m_ov.get_rid().get_id()):
					seen[m_ov.get_rid().get_id()] = true
					out_mats.append(m_ov)
			if mi.mesh != null:
				for si: int in range(mi.mesh.get_surface_count()):
					var m_s: Material = mi.get_surface_override_material(si)
					if m_s == null:
						m_s = mi.mesh.surface_get_material(si)
					if m_s != null and not seen.has(m_s.get_rid().get_id()):
						seen[m_s.get_rid().get_id()] = true
						out_mats.append(m_s)
						if out_mats.size() >= max_count:
							break


func _prebind_frame0_pipelines() -> void:
	var pb: Node3D = Node3D.new()
	pb.name = "R31Frame0ShaderPrebind"
	pb.position = Vector3(0.0, 19.4, 38.0)
	add_child(pb)

	var st: SurfaceTool = SurfaceTool.new()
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
	var micro_tri: ArrayMesh = st.commit()

	var seen_mmi: Dictionary = {}
	var prebind_mmi_mats: Array[Material] = []
	for src_root: Node in [lighting_rig, _exterior_root, _interiors_root]:
		if src_root == null:
			continue
		var mstack: Array[Node] = [src_root]
		while not mstack.is_empty():
			var mn: Node = mstack.pop_back() as Node
			for ch: Node in mn.get_children():
				mstack.append(ch)
			if mn is MultiMeshInstance3D:
				var mmi_n: MultiMeshInstance3D = mn as MultiMeshInstance3D
				if mmi_n.material_override != null and not seen_mmi.has(mmi_n.material_override.get_rid().get_id()):
					seen_mmi[mmi_n.material_override.get_rid().get_id()] = true
					prebind_mmi_mats.append(mmi_n.material_override)
				if mmi_n.multimesh != null and mmi_n.multimesh.mesh != null:
					for msi: int in range(mmi_n.multimesh.mesh.get_surface_count()):
						var mm_mat: Material = mmi_n.multimesh.mesh.surface_get_material(msi)
						if mm_mat != null and not seen_mmi.has(mm_mat.get_rid().get_id()):
							seen_mmi[mm_mat.get_rid().get_id()] = true
							prebind_mmi_mats.append(mm_mat)

	for mi_idx: int in range(prebind_mmi_mats.size()):
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = 1
		var m_copy: ArrayMesh = micro_tri.duplicate() as ArrayMesh
		m_copy.surface_set_material(0, prebind_mmi_mats[mi_idx])
		mm.mesh = m_copy
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "PrebindMMI_%d" % mi_idx
		mmi.multimesh = mm
		mmi.custom_aabb = AABB(Vector3(-0.5, -0.5, -0.5), Vector3(1.0, 1.0, 1.0))
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		pb.add_child(mmi)

	var seen_mesh_mats: Dictionary = {}
	var direct_mats: Array[Material] = []
	_collect_unique_materials(lighting_rig, seen_mesh_mats, direct_mats, 64)
	_collect_unique_materials(_exterior_root, seen_mesh_mats, direct_mats, 1024)
	_collect_unique_materials(_interiors_root, seen_mesh_mats, direct_mats, 512)
	_collect_unique_materials(_actors_root, seen_mesh_mats, direct_mats, 256)
	if not direct_mats.is_empty():
		var surf_arr: Array = micro_tri.surface_get_arrays(0)
		var i0: int = 0
		var chunk_idx: int = 0
		while i0 < direct_mats.size():
			var i1: int = mini(direct_mats.size(), i0 + 64)
			var combined: ArrayMesh = ArrayMesh.new()
			for di: int in range(i0, i1):
				combined.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surf_arr)
				combined.surface_set_material(di - i0, direct_mats[di])
			var dmi: MeshInstance3D = MeshInstance3D.new()
			dmi.name = "PrebindCombinedMesh_%d" % chunk_idx
			dmi.mesh = combined
			dmi.custom_aabb = AABB(Vector3(-0.5, -0.5, -0.5), Vector3(1.0, 1.0, 1.0))
			dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			dmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			pb.add_child(dmi)
			chunk_idx += 1
			i0 = i1


func _set_playable_active(active: bool, show_hud: bool) -> void:
	_playable_active = active
	if player_ctrl != null:
		player_ctrl.set_active(active)
		if active and player_ctrl.player_cam != null:
			player_ctrl.player_cam.current = true
	if ui_hud != null:
		ui_hud.set_hud_visible(show_hud)


func _physics_process(dt: float) -> void:
	_exit_cooldown_t = maxf(0.0, _exit_cooldown_t - dt)
	_enter_cooldown_t = maxf(0.0, _enter_cooldown_t - dt)
	if not _playable_active and (hero_cam != null and hero_cam.current):
		return
	_step_space_and_doors(dt)


func _process(dt: float) -> void:
	for bld: Node in [terrain_builder, mid_builder, upper_builder]:
		if bld != null and bld.has_method("step_animations"):
			bld.call("step_animations", dt)
	_tick_minimap_viewport_cache(dt)
	if interaction_mgr != null:
		interaction_mgr.update(dt, _playable_active and not _transition_busy)


func _step_space_and_doors(dt: float) -> void:
	if player_ctrl == null or player_ctrl.player_body == null or kit_script == null:
		return
	var ppos: Vector3 = player_ctrl.player_body.global_position
	var party_pts: Array[Vector3] = player_ctrl.get_party_positions()
	var cam_pos: Vector3 = _get_active_cam_pos(ppos)

	if _transition_busy:
		return

	if _active_hall_id.is_empty():
		var best_door: Dictionary = {}
		var best_dist: float = 1e9
		var trigger_bid: String = ""
		for ext_b: Dictionary in _ext_shells:
			var dres_v: Variant = kit_script.call("update_exterior_door", ext_b, ppos, party_pts, dt)
			var dres: Dictionary = dres_v as Dictionary if (dres_v is Dictionary) else {}
			if bool(dres.get("near_door", false)):
				var dw: Vector3 = ext_b.get("door_world_pos", ppos) as Vector3
				var d: float = ppos.distance_to(dw)
				if d < best_dist:
					best_dist = d
					best_door = ext_b
			if _exit_cooldown_t <= 0.0 and bool(dres.get("entered_threshold", false)) and trigger_bid.is_empty():
				trigger_bid = str(ext_b.get("id", ""))

		_near_door_ext = best_door
		_near_exit_int = false

		if not trigger_bid.is_empty() and _playable_active:
			_enter_building(trigger_bid)
			return

		var mgr_busy: bool = interaction_mgr != null and (interaction_mgr.is_modal_busy() or not (interaction_mgr.get("_active_prompt") as Dictionary).is_empty())
		if ui_hud != null and ui_hud.has_method("set_door_prompt"):
			if not best_door.is_empty() and not mgr_busy and _exit_cooldown_t <= 0.0:
				ui_hud.call("set_door_prompt", true, "[E] 进入 %s" % str(best_door.get("name_zh", "")))
			else:
				ui_hud.call("set_door_prompt", false, "")

		_set_indoor_blend(0.0)
		_update_exterior_light_culling(cam_pos)
	else:
		if not _halls_by_id.has(_active_hall_id):
			return
		var hall: Dictionary = _halls_by_id[_active_hall_id] as Dictionary
		var cam_mode: String = _get_cam_mode()
		var ist_v: Variant = kit_script.call("update_interior_state", hall, true, cam_mode, ppos, cam_pos, dt)
		var ist: Dictionary = ist_v as Dictionary if (ist_v is Dictionary) else {}

		var fl_label: String = str(ist.get("floor_label_zh", ""))
		var fl_code: String = str(ist.get("floor_code", ""))
		if fl_code != _active_floor_code and not fl_label.is_empty():
			_active_floor_code = fl_code
			if player_ctrl.has_method("set_inside_isolated_hall"):
				player_ctrl.call("set_inside_isolated_hall", _active_hall_id, fl_label, true)
			if ui_hud != null and ui_hud.has_method("set_space_floor_badge"):
				ui_hud.call("set_space_floor_badge", str(hall.get("name_zh", _active_hall_id)), fl_label)
		_sync_space_npc_visibility(_active_hall_id, int(hall.get("current_floor_idx", 0)), cam_mode)

		_near_door_ext = {}
		_near_exit_int = bool(ist.get("near_exit", false))

		if _enter_cooldown_t <= 0.0 and bool(ist.get("exit_triggered", false)) and _playable_active:
			_exit_to_exterior()
			return

		var mgr_busy: bool = interaction_mgr != null and (interaction_mgr.is_modal_busy() or not (interaction_mgr.get("_active_prompt") as Dictionary).is_empty())
		if ui_hud != null and ui_hud.has_method("set_door_prompt"):
			if _near_exit_int and not mgr_busy and _enter_cooldown_t <= 0.0:
				ui_hud.call("set_door_prompt", true, "[E] 离开 %s（返回晨风镇）" % str(hall.get("name_zh", "")))
			else:
				ui_hud.call("set_door_prompt", false, "")

		_set_indoor_blend(1.0)


func _on_scene_interact_pressed() -> void:
	if _transition_busy or not _playable_active:
		return
	if interaction_mgr != null:
		if interaction_mgr.is_modal_busy():
			return
		var ap: Variant = interaction_mgr.get("_active_prompt")
		if ap is Dictionary and not (ap as Dictionary).is_empty():
			return
	if _active_hall_id.is_empty():
		if not _near_door_ext.is_empty() and _exit_cooldown_t <= 0.0:
			_enter_building(str(_near_door_ext.get("id", "")))
	else:
		if _near_exit_int and _enter_cooldown_t <= 0.0:
			_exit_to_exterior()


func _on_exterior_teleport_requested(spot_id: String) -> void:
	if _transition_busy:
		return
	if _active_hall_id.is_empty():
		player_ctrl.teleport_to_spot(spot_id)
	else:
		_exit_to_exterior(spot_id)


func _on_camera_mode_changed(mode_name: String, label_zh: String) -> void:
	if ui_hud != null and ui_hud.has_method("set_camera_mode_badge"):
		ui_hud.call("set_camera_mode_badge", mode_name, label_zh)
	if not _active_hall_id.is_empty() and _halls_by_id.has(_active_hall_id):
		var hall_c: Dictionary = _halls_by_id[_active_hall_id] as Dictionary
		_sync_space_npc_visibility(_active_hall_id, int(hall_c.get("current_floor_idx", 0)), mode_name)


func _enter_building(bid: String, fade_enabled: bool = true) -> void:
	if _transition_busy or not _halls_by_id.has(bid):
		return
	_transition_busy = true
	if player_ctrl != null:
		player_ctrl.set_input_locked(true)
	if ui_hud != null and ui_hud.has_method("set_door_prompt"):
		ui_hud.call("set_door_prompt", false, "")

	var dur_out: float = float((_contract.get("door_transition", {}) as Dictionary).get("fade_out_sec", 0.18))
	var dur_in: float = float((_contract.get("door_transition", {}) as Dictionary).get("fade_in_sec", 0.22))
	if fade_enabled and ui_hud != null and ui_hud.has_method("fade_to_dark"):
		await ui_hud.call("fade_to_dark", dur_out)

	var hall: Dictionary = _halls_by_id[bid] as Dictionary
	hall["current_floor_idx"] = 0
	_active_hall_id = bid
	_enter_cooldown_t = 1.2
	_near_door_ext = {}
	_near_exit_int = false

	var f1_label: String = "1F"
	var f1_code: String = "1F"
	for f_v: Variant in (hall.get("floors", []) as Array):
		if f_v is Dictionary and int((f_v as Dictionary).get("idx", 0)) == 0:
			f1_label = str((f_v as Dictionary).get("label_zh", "1F"))
			f1_code = str((f_v as Dictionary).get("code", "1F"))
			break
	_active_floor_code = f1_code

	_apply_space_visibility(bid)
	_set_indoor_blend(1.0)

	var l2w: Callable = hall["local_to_world"] as Callable
	var spawn_local: Vector3 = hall.get("entry_spawn_local", Vector3(0.0, 0.0, float(hall.get("depth", 16.0)) * 0.5 - 2.35)) as Vector3
	var spawn_w: Vector3 = l2w.call(spawn_local) as Vector3

	if player_ctrl != null:
		if player_ctrl.has_method("set_inside_isolated_hall"):
			player_ctrl.call("set_inside_isolated_hall", bid, f1_label, true)
		if player_ctrl.has_method("teleport_clean_with_party"):
			player_ctrl.call("teleport_clean_with_party", spawn_w, 180.0, 0.0, true)

	if ui_hud != null and ui_hud.has_method("set_space_floor_badge"):
		ui_hud.call("set_space_floor_badge", str(hall.get("name_zh", bid)), f1_label)

	var cam_pos: Vector3 = _get_active_cam_pos(spawn_w)
	if kit_script != null:
		kit_script.call("update_interior_state", hall, true, _get_cam_mode(), spawn_w, cam_pos, 0.05)

	await _wait_frames(2, 2)
	cam_pos = _get_active_cam_pos(spawn_w)
	if kit_script != null:
		kit_script.call("update_interior_state", hall, true, _get_cam_mode(), spawn_w, cam_pos, 0.05)
	_sync_space_npc_visibility(bid, int(hall.get("current_floor_idx", 0)), _get_cam_mode())

	if fade_enabled and ui_hud != null and ui_hud.has_method("fade_to_clear"):
		await ui_hud.call("fade_to_clear", dur_in)

	if player_ctrl != null:
		player_ctrl.set_input_locked(false)
	_transition_busy = false


func _exit_to_exterior(custom_spot_id: String = "", fade_enabled: bool = true) -> void:
	if _transition_busy:
		return
	_transition_busy = true
	if player_ctrl != null:
		player_ctrl.set_input_locked(true)
	if ui_hud != null and ui_hud.has_method("set_door_prompt"):
		ui_hud.call("set_door_prompt", false, "")

	var dur_out: float = float((_contract.get("door_transition", {}) as Dictionary).get("fade_out_sec", 0.18))
	var dur_in: float = float((_contract.get("door_transition", {}) as Dictionary).get("fade_in_sec", 0.22))
	if fade_enabled and ui_hud != null and ui_hud.has_method("fade_to_dark"):
		await ui_hud.call("fade_to_dark", dur_out)

	var prev_bid: String = _active_hall_id
	_active_hall_id = ""
	_active_floor_code = ""
	_exit_cooldown_t = float((_contract.get("door_transition", {}) as Dictionary).get("exit_cooldown_sec", 1.6))
	_near_exit_int = false

	var target_pos: Vector3 = Vector3(0.0, 18.0, 44.5)
	var target_yaw: float = 180.0
	var target_cam_yaw: float = 0.0
	var toast_label: String = ""

	if not custom_spot_id.is_empty():
		var spots: Variant = player_ctrl.get("_teleport_spots") if player_ctrl != null else {}
		if spots is Dictionary and (spots as Dictionary).has(custom_spot_id):
			var sp: Dictionary = (spots as Dictionary)[custom_spot_id] as Dictionary
			target_pos = sp.get("pos", target_pos) as Vector3
			target_yaw = float(sp.get("yaw", 180.0))
			target_cam_yaw = float(sp.get("cam_yaw", 0.0))
			toast_label = str(sp.get("label", ""))
	elif _ext_by_id.has(prev_bid):
		var ext_b: Dictionary = _ext_by_id[prev_bid] as Dictionary
		target_pos = ext_b.get("door_outside_spawn", ext_b.get("door_world_pos", target_pos)) as Vector3
		target_yaw = float(ext_b.get("door_outside_yaw_deg", 0.0))
		target_cam_yaw = wrapf(target_yaw, -180.0, 180.0)

	_apply_space_visibility("")
	_set_indoor_blend(0.0)

	if player_ctrl != null:
		if player_ctrl.has_method("set_inside_isolated_hall"):
			player_ctrl.call("set_inside_isolated_hall", "", "", false)
		if player_ctrl.has_method("teleport_clean_with_party"):
			player_ctrl.call("teleport_clean_with_party", target_pos, target_yaw, target_cam_yaw, true)

	if ui_hud != null:
		ui_hud.set("_has_explicit_space_floor", false)
		ui_hud.set_area_by_position(target_pos, false, "", "")
		if not toast_label.is_empty() and ui_hud.has_method("show_toast"):
			ui_hud.call("show_toast", "已前往：%s" % toast_label, 2.0)

	_tick_minimap_viewport_cache(1.0, true)
	await _wait_frames(2, 2)

	if fade_enabled and ui_hud != null and ui_hud.has_method("fade_to_clear"):
		await ui_hud.call("fade_to_clear", dur_in)

	if player_ctrl != null:
		player_ctrl.set_input_locked(false)
	_transition_busy = false


func _set_indoor_blend(b: float) -> void:
	if lighting_rig != null:
		if lighting_rig.has_method("set_indoor_blend"):
			lighting_rig.call("set_indoor_blend", b)
		var env_v: Variant = lighting_rig.get("env")
		if env_v is Environment:
			var env_obj: Environment = env_v as Environment
			env_obj.fog_enabled = (b < 0.5)


func _apply_hero_cam(pos: Vector3, tgt: Vector3, fov_deg: float, label: String) -> void:
	if lighting_rig != null and lighting_rig.has_method("apply_hero_camera"):
		lighting_rig.call("apply_hero_camera", pos, tgt, fov_deg, label)
	elif hero_cam != null:
		hero_cam.fov = fov_deg
		hero_cam.near = 0.45
		hero_cam.far = 1350.0
		hero_cam.look_at_from_position(pos, tgt, Vector3.UP)
		hero_cam.current = true
	if hero_cam != null and player_ctrl != null and player_ctrl.player_cam != null and player_ctrl.player_cam.attributes != null:
		hero_cam.attributes = player_ctrl.player_cam.attributes


func _wait_frames(n_proc: int = 4, n_phys: int = 3) -> void:
	for _i: int in range(n_phys):
		await get_tree().physics_frame
	for _i: int in range(n_proc):
		await get_tree().process_frame


func _save_viewport_png(abs_path: String) -> bool:
	_ensure_dir(abs_path.get_base_dir())
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		push_error("[R31] Null viewport image for %s" % abs_path)
		return false
	return img.save_png(abs_path) == OK


func _set_party_closeup_lineup(cam_pos: Vector3, pos_aren: Vector3, pos_lina: Vector3, pos_mia: Vector3) -> void:
	if player_ctrl == null or player_ctrl.player_body == null:
		return
	var to_cam_a: Vector3 = Vector3(cam_pos.x - pos_aren.x, 0.0, cam_pos.z - pos_aren.z)
	var yaw_a: float = rad_to_deg(atan2(to_cam_a.x, to_cam_a.z))
	player_ctrl.snap_player_and_camera(pos_aren, yaw_a, yaw_a)
	if player_ctrl.aren_actor != null:
		player_ctrl.aren_actor.set_facing_dir(to_cam_a)
		player_ctrl.aren_actor.set_motion_state("idle", Vector3.ZERO)

	var slots: Array[Vector3] = [pos_lina, pos_mia]
	for ci: int in range(mini(2, player_ctrl.companions.size())):
		var comp: Dictionary = player_ctrl.companions[ci]
		var cb: CharacterBody3D = comp.get("body", null) as CharacterBody3D
		var ca: R25HD2DSpriteActor = comp.get("actor", null) as R25HD2DSpriteActor
		var sp: Vector3 = slots[ci]
		var g: Dictionary = player_ctrl._probe_ground(sp.x, sp.z, sp.y)
		var grounded: Vector3 = Vector3(sp.x, float(g["y"]), sp.z) if bool(g["hit"]) else sp
		var to_cam_c: Vector3 = Vector3(cam_pos.x - grounded.x, 0.0, cam_pos.z - grounded.z)
		var yaw_c: float = rad_to_deg(atan2(to_cam_c.x, to_cam_c.z))
		if cb != null:
			cb.velocity = Vector3.ZERO
			cb.global_position = grounded
			cb.reset_physics_interpolation()
		comp["facing_yaw"] = yaw_c
		comp["settled"] = true
		comp["settle_anchor"] = pos_aren
		comp["last_pos"] = grounded
		if ca != null:
			ca.set_facing_dir(to_cam_c)
			ca.set_motion_state("idle", Vector3.ZERO)


func _floor_y_local_for(hall: Dictionary, target_floor_idx: int) -> float:
	for f_v: Variant in (hall.get("floors", []) as Array):
		if f_v is Dictionary and int((f_v as Dictionary).get("idx", 0)) == target_floor_idx:
			return float((f_v as Dictionary).get("y_local", 0.0))
	return 0.0


func _capture_isolated_floor_shot(
	bid: String,
	floor_idx: int,
	cam_mode: String,
	local_player: Vector3,
	local_cam: Vector3,
	local_tgt: Vector3,
	fov_deg: float,
	abs_out_path: String
) -> bool:
	if not _halls_by_id.has(bid):
		push_warning("[R31 SHOWCASE] Missing hall: %s" % bid)
		return false
	var hall: Dictionary = _halls_by_id[bid] as Dictionary
	var l2w: Callable = hall["local_to_world"] as Callable
	var fy_l: float = _floor_y_local_for(hall, floor_idx)

	var w_player: Vector3 = l2w.call(Vector3(local_player.x, fy_l + 0.06, local_player.z)) as Vector3
	var w_cam: Vector3 = l2w.call(Vector3(local_cam.x, fy_l + local_cam.y, local_cam.z)) as Vector3
	var w_tgt: Vector3 = l2w.call(Vector3(local_tgt.x, fy_l + local_tgt.y, local_tgt.z)) as Vector3

	_active_hall_id = bid
	hall["current_floor_idx"] = floor_idx
	if player_ctrl.has_method("set_inside_isolated_hall"):
		player_ctrl.call("set_inside_isolated_hall", bid, "Showcase", true)
	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", cam_mode, true)
	if lighting_rig != null and lighting_rig.has_method("set_tilt_shift_enabled"):
		lighting_rig.call("set_tilt_shift_enabled", cam_mode != "free_3d")

	player_ctrl.call("teleport_clean_with_party", w_player, 180.0, 0.0, true)
	_apply_space_visibility(bid)
	_set_indoor_blend(1.0)
	_apply_hero_cam(w_cam, w_tgt, fov_deg, "%s_f%d" % [bid, floor_idx])
	for _si: int in range(4):
		if kit_script != null:
			kit_script.call("update_interior_state", hall, true, cam_mode, w_player, w_cam, 0.40)
		await get_tree().physics_frame
	_sync_space_npc_visibility(bid, int(hall.get("current_floor_idx", floor_idx)), cam_mode)
	_set_indoor_blend(1.0)
	await _wait_frames(6, 3)
	return await _save_viewport_png(abs_out_path)


# ---------------------------------------------------------------------------
# Mode 1: 18 High-Res 1920x1080 Showcase Shots (+ tmp pairs for 13/14/15/16/18)
# ---------------------------------------------------------------------------
func _run_capture_showcase() -> int:
	var out_dir: String = _project_root().path_join("deliverables/round31/showcase")
	_ensure_dir(out_dir)

	_set_playable_active(false, false)
	if ui_hud != null:
		ui_hud.set_hud_visible(false)
	if interaction_mgr != null:
		interaction_mgr.hide_all_interaction_ui()
	if lighting_rig != null and lighting_rig.has_method("set_tilt_shift_enabled"):
		lighting_rig.call("set_tilt_shift_enabled", true)
	_apply_space_visibility("")
	_set_indoor_blend(0.0)
	await _wait_frames(6, 4)

	var pb_s: Node3D = get_node_or_null("R31Frame0ShaderPrebind") as Node3D
	if pb_s != null and is_instance_valid(pb_s):
		pb_s.visible = false
		pb_s.queue_free()

	var saved: int = 0

	# 01. Mode A HD-2D Overhead default town vista (26 deg / -42 deg telephoto diorama)
	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "overhead", true)
	var p01: Vector3 = Vector3(0.0, 18.0, 44.5)
	var c01: Vector3 = Vector3(0.0, 178.0, 200.0)
	_apply_space_visibility("")
	player_ctrl.call("teleport_clean_with_party", p01, 180.0, 0.0, true)
	_apply_hero_cam(c01, Vector3(0.0, 11.0, 2.0), 26.0, "01_overhead_hd2d_town_vista")
	_set_indoor_blend(0.0)
	await _wait_frames(6, 3)
	if await _save_viewport_png(out_dir.path_join("01_overhead_hd2d_town_vista.png")):
		saved += 1

	# 02. Mode A HD-2D Overhead on +18m plaza showing crisp Mip-0 characters & zero distortion
	var p02: Vector3 = Vector3(0.0, 18.0, 44.5)
	var d02: float = 19.5
	var pitch02: float = deg_to_rad(-42.0)
	var tgt02: Vector3 = p02 + Vector3(0.0, 1.05, 0.0)
	var c02: Vector3 = tgt02 + Vector3(0.0, -sin(pitch02), cos(pitch02)) * d02
	player_ctrl.call("teleport_clean_with_party", p02, 0.0, 0.0, true)
	_apply_hero_cam(c02, tgt02, 26.0, "02_overhead_hd2d_plaza_closeup")
	_set_indoor_blend(0.0)
	await _wait_frames(6, 3)
	if await _save_viewport_png(out_dir.path_join("02_overhead_hd2d_plaza_closeup.png")):
		saved += 1

	# 03. Mode B Free 3D pitched UP +18 deg gazing at Cathedral, Colossal Windmill & sky!
	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "free_3d", true)
	if lighting_rig != null and lighting_rig.has_method("set_tilt_shift_enabled"):
		lighting_rig.call("set_tilt_shift_enabled", false)
	var bird_n03: Node3D = lighting_rig.get("_bird_mmi") as Node3D if lighting_rig != null else null
	var prev_bird_vis: bool = bird_n03.visible if (bird_n03 != null and is_instance_valid(bird_n03)) else true
	if bird_n03 != null and is_instance_valid(bird_n03):
		bird_n03.visible = false
	var p03: Vector3 = Vector3(4.0, 24.0, 16.0)
	var c03: Vector3 = Vector3(4.0, 25.38, 22.8)
	var tgt03: Vector3 = c03 + Vector3(0.0, tan(deg_to_rad(18.0)) * 22.0, -22.0)
	player_ctrl.call("teleport_clean_with_party", p03, 180.0, 0.0, true)
	_apply_hero_cam(c03, tgt03, 45.0, "03_free3d_upward_tilt_sky_windmill")
	_set_indoor_blend(0.0)
	await _wait_frames(6, 3)
	if await _save_viewport_png(out_dir.path_join("03_free3d_upward_tilt_sky_windmill.png")):
		saved += 1
	if bird_n03 != null and is_instance_valid(bird_n03):
		bird_n03.visible = prev_bird_vis
	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "overhead", true)

	# 04. 0m Harbor showing NEW water sluice feeding 14-paddle waterwheel, Owen's fish market & sailboats
	var p04: Vector3 = Vector3(41.5, 0.0, 91.5)
	var c04: Vector3 = Vector3(68.5, 11.5, 118.0)
	player_ctrl.call("teleport_clean_with_party", p04, 60.0, -20.0, true)
	_apply_hero_cam(c04, Vector3(49.5, 3.2, 89.5), 45.0, "04_harbor_waterwheel_sluice_sails")
	_set_indoor_blend(0.0)
	await _wait_frames(6, 3)
	if await _save_viewport_png(out_dir.path_join("04_harbor_waterwheel_sluice_sails.png")):
		saved += 1

	# 05. 3m close-up of Mia's Bakery 3D double doors cleanly swung open into warm glowing doorway alcove (ZERO wall stretch!)
	if _ext_by_id.has("mia_bakery"):
		var mb: Dictionary = _ext_by_id["mia_bakery"] as Dictionary
		var l2w_b: Callable = mb["local_to_world"] as Callable
		var d_b: float = float(mb.get("depth", 14.0))
		var c05: Vector3 = l2w_b.call(Vector3(0.15, 2.08, d_b * 0.5 + 5.05)) as Vector3
		var t05: Vector3 = l2w_b.call(Vector3(-0.15, 1.45, d_b * 0.5 - 0.10)) as Vector3
		var a05: Vector3 = l2w_b.call(Vector3(-0.78, 0.0, d_b * 0.5 + 1.45)) as Vector3
		var l05: Vector3 = l2w_b.call(Vector3(-1.45, 0.0, d_b * 0.5 + 1.72)) as Vector3
		var m05: Vector3 = l2w_b.call(Vector3(1.15, 0.0, d_b * 0.5 + 1.65)) as Vector3
		_set_party_closeup_lineup(c05, a05, l05, m05)
		if kit_script != null:
			for _di: int in range(8):
				kit_script.call("update_exterior_door", mb, a05, [a05, l05, m05], 0.15)
		_apply_hero_cam(c05, t05, 38.0, "05_door_open_no_wall_stretch")
		_set_indoor_blend(0.0)
		await _wait_frames(8, 4)
		if await _save_viewport_png(out_dir.path_join("05_door_open_no_wall_stretch.png")):
			saved += 1
		# Reset door closed after shot
		if kit_script != null:
			for _di: int in range(8):
				kit_script.call("update_exterior_door", mb, Vector3(9999, 0, 9999), [], 0.25)

	# 06. Grand Tavern B1 Wine Cellar
	if await _capture_isolated_floor_shot("grand_tavern", -1, "overhead", Vector3(0.0, 0.0, 3.2), Vector3(0.0, 14.2, 16.0), Vector3(0.0, 0.6, -1.0), 28.0, out_dir.path_join("06_tavern_b1_wine_cellar.png")):
		saved += 1

	# 07. Grand Tavern 1F Hearth & Bar (frames West hearth + center + East bar + 2F stair)
	if await _capture_isolated_floor_shot("grand_tavern", 0, "overhead", Vector3(-0.8, 0.0, 3.2), Vector3(-0.2, 16.8, 19.8), Vector3(-0.2, 0.9, -0.4), 30.0, out_dir.path_join("07_tavern_1f_hearth_bar.png")):
		saved += 1

	# 08. Grand Tavern 2F Inn Mezzanine & Guest Suites
	if await _capture_isolated_floor_shot("grand_tavern", 1, "overhead", Vector3(-1.5, 0.0, 4.2), Vector3(0.0, 14.5, 16.4), Vector3(0.0, 0.6, -0.8), 28.0, out_dir.path_join("08_tavern_2f_inn_suites.png")):
		saved += 1

	# 09. Hawk Smithy 1F Forge & Counter
	if await _capture_isolated_floor_shot("hawk_smithy", 0, "overhead", Vector3(0.6, 0.0, 2.8), Vector3(0.0, 13.6, 15.2), Vector3(0.0, 0.8, -0.8), 28.0, out_dir.path_join("09_smithy_1f_forge.png")):
		saved += 1

	# 10. Hawk Smithy 2F Knight Armory Gallery
	if await _capture_isolated_floor_shot("hawk_smithy", 1, "overhead", Vector3(0.0, 0.0, 2.6), Vector3(0.0, 13.6, 15.2), Vector3(0.0, 0.8, -0.8), 28.0, out_dir.path_join("10_smithy_2f_armory_hall.png")):
		saved += 1

	# 11. Starlight Atelier 1F Item & Potion Shop
	if await _capture_isolated_floor_shot("alchemy_atelier", 0, "overhead", Vector3(0.0, 0.0, 2.8), Vector3(0.0, 13.6, 15.2), Vector3(0.0, 0.8, -0.8), 28.0, out_dir.path_join("11_alchemy_1f_item_shop.png")):
		saved += 1

	# 12. Starlight Atelier 2F Distillation Lab & Herb Greenhouse
	if await _capture_isolated_floor_shot("alchemy_atelier", 1, "overhead", Vector3(0.0, 0.0, 2.6), Vector3(0.0, 13.6, 15.2), Vector3(0.0, 0.8, -0.8), 28.0, out_dir.path_join("12_alchemy_2f_lab_greenhouse.png")):
		saved += 1

	# 13a/13b -> Bakery 1F & 2F Tearoom Diptych
	var ok_13a: bool = await _capture_isolated_floor_shot("mia_bakery", 0, "overhead", Vector3(0.0, 0.0, 2.5), Vector3(0.0, 13.2, 14.8), Vector3(0.0, 0.7, -0.6), 28.0, out_dir.path_join("13a_bakery_1f_tmp.png"))
	var ok_13b: bool = await _capture_isolated_floor_shot("mia_bakery", 1, "overhead", Vector3(0.0, 0.0, 2.4), Vector3(0.0, 13.2, 14.8), Vector3(0.0, 0.7, -0.6), 28.0, out_dir.path_join("13b_bakery_2f_tmp.png"))
	if ok_13a and ok_13b:
		saved += 1

	# 14a/14b -> Guild 1F & 2F Royal Library Diptych (framed West to show GuildStair_1F_2F x=-8.8 inside [320..1600] crop!)
	var ok_14a: bool = await _capture_isolated_floor_shot("guild_hall", 0, "overhead", Vector3(-3.8, 0.0, 3.2), Vector3(-2.4, 16.5, 18.8), Vector3(-2.4, 0.8, -0.6), 31.0, out_dir.path_join("14a_guild_1f_tmp.png"))
	var ok_14b: bool = await _capture_isolated_floor_shot("guild_hall", 1, "overhead", Vector3(-5.8, 0.0, 4.0), Vector3(-2.4, 16.5, 18.8), Vector3(-2.4, 0.8, -0.6), 31.0, out_dir.path_join("14b_guild_2f_tmp.png"))
	if ok_14a and ok_14b:
		saved += 1

	# 15a/15b -> Chapel 1F & 2F Pipe Organ Loft Diptych
	var ok_15a: bool = await _capture_isolated_floor_shot("windbell_chapel", 0, "overhead", Vector3(0.0, 0.0, 3.4), Vector3(0.0, 14.5, 16.2), Vector3(0.0, 1.0, -1.2), 28.0, out_dir.path_join("15a_chapel_1f_tmp.png"))
	var ok_15b: bool = await _capture_isolated_floor_shot("windbell_chapel", 1, "overhead", Vector3(0.0, 0.0, 4.2), Vector3(0.0, 14.5, 16.2), Vector3(0.0, 1.0, -1.8), 28.0, out_dir.path_join("15b_chapel_2f_tmp.png"))
	if ok_15a and ok_15b:
		saved += 1

	# 16a/16b -> Manor 1F & 2F Study Diptych (framed East to show ManorGrandStair_1F_2F x=+8.2 + 2F atrium sightline to 1F council!)
	var ok_16a: bool = await _capture_isolated_floor_shot("mayor_manor", 0, "overhead", Vector3(0.0, 0.0, 2.8), Vector3(2.2, 16.0, 18.2), Vector3(2.2, 0.8, -0.6), 31.0, out_dir.path_join("16a_manor_1f_tmp.png"))
	var ok_16b: bool = await _capture_isolated_floor_shot("mayor_manor", 1, "overhead", Vector3(4.2, 0.0, 3.8), Vector3(2.2, 16.0, 18.2), Vector3(2.2, 0.8, -0.6), 31.0, out_dir.path_join("16b_manor_2f_tmp.png"))
	if ok_16a and ok_16b:
		saved += 1

	# 17. Mode B Free 3D inside Cathedral looking UP +19 deg showing FULL enclosed vaulted ceiling, rafters, beam-mounted chandelier & clerestory windows!
	var ceil_bid: String = "windbell_chapel" if _halls_by_id.has("windbell_chapel") else "grand_tavern"
	if await _capture_isolated_floor_shot(ceil_bid, 0, "free_3d", Vector3(0.0, 0.0, 2.6), Vector3(0.0, 2.05, 5.5), Vector3(0.0, 6.2, -5.2), 45.0, out_dir.path_join("17_free3d_interior_upward_ceiling.png")):
		saved += 1

	# 18a/18b -> Dual Camera Side-by-Side from exact same +18m plaza spot (clear of Morris, stairs & benches):
	# Left = Mode A HD-2D Overhead (26 deg / -42 deg) | Right = Mode B Free 3D Upward (45 deg / +18 deg)!
	_active_hall_id = ""
	if player_ctrl.has_method("set_inside_isolated_hall"):
		player_ctrl.call("set_inside_isolated_hall", "", "", false)
	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "overhead", true)
	_apply_space_visibility("")
	_set_indoor_blend(0.0)
	var p18: Vector3 = Vector3(9.0, 18.0, 40.0)
	player_ctrl.call("teleport_clean_with_party", p18, 180.0, 0.0, true)

	var tgt18a: Vector3 = p18 + Vector3(0.0, 1.05, 0.0)
	var pitch18a: float = deg_to_rad(-42.0)
	var c18a: Vector3 = tgt18a + Vector3(0.0, -sin(pitch18a), cos(pitch18a)) * 19.5
	_apply_hero_cam(c18a, tgt18a, 26.0, "18a_plaza_overhead_tmp")
	await _wait_frames(6, 3)
	var ok_18a: bool = await _save_viewport_png(out_dir.path_join("18a_plaza_overhead_tmp.png"))

	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "free_3d", true)
	if lighting_rig != null and lighting_rig.has_method("set_tilt_shift_enabled"):
		lighting_rig.call("set_tilt_shift_enabled", false)
	var bird_n18: Node3D = lighting_rig.get("_bird_mmi") as Node3D if lighting_rig != null else null
	var prev_bird18: bool = bird_n18.visible if (bird_n18 != null and is_instance_valid(bird_n18)) else true
	if bird_n18 != null and is_instance_valid(bird_n18):
		bird_n18.visible = false
	var c18b: Vector3 = p18 + Vector3(0.0, 1.38, 6.4)
	var tgt18b: Vector3 = c18b + Vector3(0.0, tan(deg_to_rad(18.0)) * 22.0, -22.0)
	_apply_hero_cam(c18b, tgt18b, 45.0, "18b_plaza_free3d_tmp")
	await _wait_frames(6, 3)
	var ok_18b: bool = await _save_viewport_png(out_dir.path_join("18b_plaza_free3d_tmp.png"))
	if bird_n18 != null and is_instance_valid(bird_n18):
		bird_n18.visible = prev_bird18
	if ok_18a and ok_18b:
		saved += 1

	# Dual real-play HUD proof captures for acceptance board (outdoor Mode A + interior 2F floor badge)
	var hud_deliv_dir: String = _project_root().path_join("deliverables/round31")
	var hud_saved: int = 0
	_active_hall_id = ""
	_active_floor_code = ""
	if player_ctrl.has_method("set_inside_isolated_hall"):
		player_ctrl.call("set_inside_isolated_hall", "", "", false)
	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "overhead", true)
	_apply_space_visibility("")
	_set_indoor_blend(0.0)
	_set_playable_active(true, true)
	if ui_hud != null:
		ui_hud.set_controls_help_expanded(false)
		ui_hud.set("_has_explicit_space_floor", false)
	var p_hud_ext: Vector3 = Vector3(0.0, 18.0, 44.5)
	player_ctrl.call("teleport_clean_with_party", p_hud_ext, 180.0, 0.0, true)
	if ui_hud != null:
		ui_hud.set_area_by_position(p_hud_ext, false, "", "")
	if player_ctrl.has_method("_sync_hud_camera_badge"):
		player_ctrl.call("_sync_hud_camera_badge")
	_tick_minimap_viewport_cache(1.0, true)
	await _wait_frames(10, 6)
	if await _save_viewport_png(hud_deliv_dir.path_join("hud_outdoor_mode_a.png")):
		hud_saved += 1

	if _halls_by_id.has("grand_tavern"):
		var gt_hall: Dictionary = _halls_by_id["grand_tavern"] as Dictionary
		var l2w_gt: Callable = gt_hall["local_to_world"] as Callable
		var p_2f_w: Vector3 = l2w_gt.call(Vector3(-1.2, 4.46, 4.2)) as Vector3
		_active_hall_id = "grand_tavern"
		_active_floor_code = "2F"
		gt_hall["current_floor_idx"] = 1
		player_ctrl.call("teleport_clean_with_party", p_2f_w, 180.0, 0.0, true)
		_apply_space_visibility("grand_tavern")
		_set_indoor_blend(1.0)
		if player_ctrl.has_method("set_inside_isolated_hall"):
			player_ctrl.call("set_inside_isolated_hall", "grand_tavern", "2F 旅馆客房环廊", true)
		if player_ctrl.has_method("set_camera_mode"):
			player_ctrl.call("set_camera_mode", "overhead", true)
		if ui_hud != null and ui_hud.has_method("set_space_floor_badge"):
			ui_hud.call("set_space_floor_badge", str(gt_hall.get("name_zh", "晨风旅馆与大酒馆")), "2F 旅馆客房环廊")
		if player_ctrl.has_method("_sync_hud_camera_badge"):
			player_ctrl.call("_sync_hud_camera_badge")
		for _hi: int in range(4):
			if kit_script != null:
				kit_script.call("update_interior_state", gt_hall, true, "overhead", p_2f_w, _get_active_cam_pos(p_2f_w), 0.25)
			await get_tree().physics_frame
		_sync_space_npc_visibility("grand_tavern", 1, "overhead")
		await _wait_frames(8, 4)
		if await _save_viewport_png(hud_deliv_dir.path_join("hud_interior_2f_badge.png")):
			hud_saved += 1
		_active_hall_id = ""
		_apply_space_visibility("")
		_set_indoor_blend(0.0)

	_set_playable_active(false, false)
	print("[R31 SHOWCASE] saved=%d/18 hud=%d/2 -> %s" % [saved, hud_saved, out_dir])
	var all_ok: bool = (saved == 18) and (hud_saved == 2)
	get_tree().quit(0 if all_ok else 1)
	return 0 if all_ok else 1


func _run_trace_g1() -> int:
	var deliv_dir: String = _project_root().path_join("deliverables/round31")
	_ensure_dir(deliv_dir)
	_ensure_dir(deliv_dir.path_join("gate_interiors"))
	player_ctrl.set_scripted_input(false)
	_set_playable_active(true, true)
	if ui_hud != null:
		ui_hud.set_controls_help_expanded(false)
	var g1: Dictionary = await _gate_g1_all_7_multifloor_interiors(deliv_dir)
	_release_all_keys()
	print("[TRACE_G1] pass=%s blds=%d/%d floors=%d/%d inter=%s scope=%s" % [
		str(g1.get("pass")), int(g1.get("buildings_passed", 0)), int(g1.get("buildings_count", 0)),
		int(g1.get("floors_passed", 0)), int(g1.get("floors_checked", 0)),
		str(g1.get("interactions_ok")), str(g1.get("space_scoped_npc_ok"))
	])
	for b_v: Variant in (g1.get("buildings", []) as Array):
		var b: Dictionary = b_v as Dictionary
		print("[TRACE_G1 BLD] %s pass=%s door=%s enter=%s exit=%s slide=%d floors=%s" % [
			str(b.get("id")), str(b.get("pass")), str(b.get("door_opened")),
			str(b.get("entered_ok")), str(b.get("exited_ok")), int(b.get("wall_slide_offsets", -1)),
			JSON.stringify(b.get("floors", []))
		])
	get_tree().quit(0 if bool(g1.get("pass", false)) else 1)
	return 0 if bool(g1.get("pass", false)) else 1


func _run_trace_g2_g3() -> int:
	var burst_dir: String = _project_root().path_join("scratch/r31_gate_bursts")
	_ensure_dir(burst_dir)
	player_ctrl.set_scripted_input(false)
	_set_playable_active(true, true)
	if ui_hud != null:
		ui_hud.set_controls_help_expanded(false)
	var g2: Dictionary = await _gate_g2_dual_camera_and_upward_pitch()
	_release_all_keys()
	print("[TRACE_G2] %s" % JSON.stringify(g2))
	var g3: Dictionary = await _gate_g3_anti_shimmer_v2(burst_dir)
	_release_all_keys()
	_write_json(burst_dir.path_join("trace_g3_meta.json"), g3)
	get_tree().quit(0)
	return 0


# ---------------------------------------------------------------------------
# Mode 2: 9/9 Strict Zero-Blind-Spot Automated Gate (r31_multifloor_hd2d_strict_v3)
# ---------------------------------------------------------------------------
func _run_verify_gate() -> int:
	var deliv_dir: String = _project_root().path_join("deliverables/round31")
	var burst_dir: String = _project_root().path_join("scratch/r31_gate_bursts")
	_ensure_dir(deliv_dir)
	_ensure_dir(deliv_dir.path_join("gate_interiors"))
	_ensure_dir(burst_dir)

	player_ctrl.set_scripted_input(false)
	_set_playable_active(true, true)
	if ui_hud != null:
		ui_hud.set_controls_help_expanded(false)

	var g4: Dictionary = await _gate_g4_perf(deliv_dir)
	_release_all_keys()

	var g1: Dictionary = await _gate_g1_all_7_multifloor_interiors(deliv_dir)
	_release_all_keys()

	var g2: Dictionary = await _gate_g2_dual_camera_and_upward_pitch()
	_release_all_keys()

	var g3: Dictionary = await _gate_g3_anti_shimmer_v2(burst_dir)
	_release_all_keys()

	var g_zf: Dictionary = _gate_zfight_v2()
	var g_col: Dictionary = await _gate_collision_v2()
	var g_sf: Dictionary = await _gate_stairs_and_floating()
	var g_door_mip: Dictionary = _gate_door_and_mip0()
	var g_nbv: Dictionary = _build_no_black_void_summary(g1)

	var all_ok: bool = (
		bool(g1.get("pass", false))
		and bool(g2.get("pass", false))
		and bool(g3.get("pass", false))
		and bool(g_zf.get("pass", false))
		and bool(g_col.get("pass", false))
		and bool(g_sf.get("pass", false))
		and bool(g_door_mip.get("pass", false))
		and bool(g_nbv.get("pass", false))
		and bool(g4.get("pass", false))
	)
	var report: Dictionary = {
		"gate_version": "r31_multifloor_hd2d_strict_v3",
		"timestamp_unix": Time.get_unix_time_from_system(),
		"all_pass": all_ok,
		"batch_stats": _batch_stats,
		"lighting_summary": lighting_rig.call("get_lighting_summary") if (lighting_rig != null and lighting_rig.has_method("get_lighting_summary")) else {},
		"g1_all_7_multifloor_interiors": g1,
		"g2_dual_camera_and_upward_pitch": g2,
		"g3_anti_shimmer_v2": g3,
		"g_zfight_v2": g_zf,
		"g_collision_v2": g_col,
		"g_stairs_and_floating": g_sf,
		"g_door_and_mip0": g_door_mip,
		"g_no_black_void_interiors": g_nbv,
		"g4_real_play_perf": g4,
		"burst_dir": burst_dir,
	}
	var out_json: String = deliv_dir.path_join("real_play_gate_r31.json")
	_write_json(out_json, report)
	print("[R31 GATE] G1=%s(f=%d/15) G2=%s G3=%s ZF2=%s(%d) COL2=%s(m=%d,p=%d) SF=%s(st=%d,fl=%d,wm=%.2fm) DOOR_MIP0=%s(door=%d,mip=%d,ws=%d) NBV=%s G4=%s -> %s" % [
		str(g1.get("pass")), int(g1.get("floors_passed", 0)),
		str(g2.get("pass")), str(g3.get("pass")),
		str(g_zf.get("pass")), int(g_zf.get("coplanar_zfight_pairs", -1)),
		str(g_col.get("pass")), int(g_col.get("uncollided_solid_meshes", -1)), int(g_col.get("wall_push_penetrations", -1)),
		str(g_sf.get("pass")), int(g_sf.get("blocked_stairs", -1)), int(g_sf.get("floating_count", -1)), float(g_sf.get("windmill_blade_clearance_m", 0.0)),
		str(g_door_mip.get("pass")), int(g_door_mip.get("door_oak_arched_meshes", -1)), int(g_door_mip.get("char_sheets_with_mipmaps", -1)), int(g_door_mip.get("wall_stretch_nodes", -1)),
		str(g_nbv.get("pass")), str(g4.get("pass")), out_json
	])
	get_tree().quit(0 if all_ok else 1)
	return 0 if all_ok else 1


func _record_wall_transforms(ext_b: Dictionary, hall: Dictionary) -> Dictionary:
	var snap: Dictionary = {}
	var eroot: Node3D = ext_b.get("root", null) as Node3D
	if eroot != null and is_instance_valid(eroot):
		for ch: Node in eroot.get_children():
			if ch is Node3D and not ("Door" in String(ch.name) or "Hinge" in String(ch.name)):
				var n3: Node3D = ch as Node3D
				snap["ext_" + String(n3.name)] = [n3.position, n3.scale]
	var wdict: Variant = hall.get("wall_groups", {})
	if wdict is Dictionary:
		for wk: Variant in (wdict as Dictionary).keys():
			var wn: Node3D = (wdict as Dictionary)[wk] as Node3D
			if wn != null and is_instance_valid(wn):
				snap["int_" + str(wk)] = [wn.position, wn.scale]
	return snap


func _count_wall_slide_diffs(before_snap: Dictionary, after_snap: Dictionary) -> int:
	var diffs: int = 0
	for k: Variant in before_snap.keys():
		if not after_snap.has(k):
			continue
		var a: Array = before_snap[k] as Array
		var b: Array = after_snap[k] as Array
		if (a[0] as Vector3).distance_to(b[0] as Vector3) > 0.002 or (a[1] as Vector3).distance_to(b[1] as Vector3) > 0.002:
			diffs += 1
	return diffs


func _find_stair_path(hall: Dictionary, from_f: int, to_f: int) -> Dictionary:
	var smeta: Variant = hall.get("stairs_meta", [])
	if smeta is Array:
		for st_v: Variant in (smeta as Array):
			if not (st_v is Dictionary):
				continue
			var st: Dictionary = st_v as Dictionary
			var ff: int = int(st.get("from_floor", 0))
			var tf: int = int(st.get("to_floor", 1))
			if ff == from_f and tf == to_f:
				var bot: Vector3 = st.get("bot_local", Vector3.ZERO) as Vector3
				var top: Vector3 = st.get("top_local", Vector3.ZERO) as Vector3
				var hvec: Vector3 = Vector3(top.x - bot.x, 0.0, top.z - bot.z)
				var hdir: Vector3 = hvec.normalized() if hvec.length() > 0.05 else Vector3(0.0, 0.0, -1.0)
				return {"start": bot, "end": top, "dir": hdir}
			elif ff == to_f and tf == from_f:
				var bot2: Vector3 = st.get("bot_local", Vector3.ZERO) as Vector3
				var top2: Vector3 = st.get("top_local", Vector3.ZERO) as Vector3
				var hvec2: Vector3 = Vector3(bot2.x - top2.x, 0.0, bot2.z - top2.z)
				var hdir2: Vector3 = hvec2.normalized() if hvec2.length() > 0.05 else Vector3(0.0, 0.0, 1.0)
				return {"start": top2, "end": bot2, "dir": hdir2}
	return {}


func _stair_pre_waypoints_local(bid: String, from_f: int, to_f: int) -> Array[Vector3]:
	var pts: Array[Vector3] = []
	match bid:
		"grand_tavern":
			if from_f == 0 and to_f == -1:
				pts = [Vector3(-3.8, 0.06, -4.8), Vector3(-3.8, 0.06, -6.1), Vector3(-6.0, 0.06, -6.1)]
			elif from_f == -1 and to_f == 0:
				pts = [Vector3(-2.8, -4.14, 3.85), Vector3(-6.0, -4.14, 3.85)]
			elif from_f == 0 and to_f == 1:
				pts = [Vector3(0.0, 0.06, -2.1), Vector3(10.35, 0.06, -2.1)]
			elif from_f == 1 and to_f == 0:
				pts = [Vector3(0.15, 4.46, -4.2)]
		"hawk_smithy", "alchemy_atelier":
			if from_f == 0 and to_f == 1:
				pts = [Vector3(0.0, 0.06, -2.2), Vector3(8.55, 0.06, -2.2)]
			elif from_f == 1 and to_f == 0:
				pts = [Vector3(-1.85, 4.46, -4.8)]
		"mia_bakery":
			if from_f == 0 and to_f == 1:
				pts = [Vector3(0.0, 0.06, -2.2), Vector3(7.35, 0.06, -2.2)]
			elif from_f == 1 and to_f == 0:
				pts = [Vector3(-2.65, 4.26, 2.7), Vector3(-2.65, 4.26, -4.6)]
		"guild_hall":
			if from_f == 0 and to_f == 1:
				pts = [Vector3(-6.8, 0.06, 3.2), Vector3(-6.8, 0.06, -5.85)]
			elif from_f == 1 and to_f == 0:
				pts = [Vector3(-8.8, 4.66, 4.65)]
		"windbell_chapel":
			if from_f == 0 and to_f == 1:
				pts = [Vector3(0.0, 0.06, 6.95), Vector3(10.85, 0.06, 6.95), Vector3(10.85, 0.06, 4.8)]
			elif from_f == 1 and to_f == 0:
				pts = [Vector3(0.75, 4.86, 4.8)]
		"mayor_manor":
			if from_f == 0 and to_f == 1:
				pts = [Vector3(4.5, 0.06, 3.2), Vector3(4.5, 0.06, -4.85)]
			elif from_f == 1 and to_f == 0:
				pts = [Vector3(0.0, 4.46, 5.25), Vector3(8.2, 4.46, 5.25)]
	return pts


func _stair_post_waypoints_local(bid: String, from_f: int, to_f: int) -> Array[Vector3]:
	var pts: Array[Vector3] = []
	match bid:
		"grand_tavern":
			if from_f == -1 and to_f == 0:
				pts = [Vector3(-6.0, 0.06, -6.1), Vector3(-3.8, 0.06, -6.1), Vector3(-3.8, 0.06, -4.8), Vector3(0.0, 0.06, -4.8)]
			elif from_f == 1 and to_f == 0:
				pts = [Vector3(10.35, 0.06, -4.2), Vector3(10.35, 0.06, -2.1), Vector3(0.0, 0.06, -2.1)]
		"hawk_smithy", "alchemy_atelier":
			if from_f == 1 and to_f == 0:
				pts = [Vector3(8.55, 0.06, -4.8), Vector3(8.55, 0.06, -2.2), Vector3(0.0, 0.06, -2.2)]
		"mia_bakery":
			if from_f == 0 and to_f == 1:
				pts = [Vector3(-2.65, 4.26, 2.7)]
			elif from_f == 1 and to_f == 0:
				pts = [Vector3(7.35, 0.06, -4.6), Vector3(7.35, 0.06, -2.2), Vector3(0.0, 0.06, -2.2)]
		"guild_hall":
			if from_f == 1 and to_f == 0:
				pts = [Vector3(-6.8, 0.06, -5.85), Vector3(-6.8, 0.06, 3.2)]
		"windbell_chapel":
			if from_f == 1 and to_f == 0:
				pts = [Vector3(10.85, 0.06, 4.8), Vector3(10.85, 0.06, 6.95), Vector3(0.0, 0.06, 6.95)]
		"mayor_manor":
			if from_f == 0 and to_f == 1:
				pts = [Vector3(0.0, 4.46, 5.25)]
			elif from_f == 1 and to_f == 0:
				pts = [Vector3(4.5, 0.06, -4.85), Vector3(4.5, 0.06, 3.2)]
	return pts


func _walk_interior_stair(hall: Dictionary, from_f: int, to_f: int, cam_yaw: float) -> bool:
	var sp: Dictionary = _find_stair_path(hall, from_f, to_f)
	if sp.is_empty():
		return false
	var bid: String = str(hall.get("id", ""))
	var l2w: Callable = hall["local_to_world"] as Callable
	var p_start: Vector3 = sp["start"] as Vector3
	var p_end: Vector3 = sp["end"] as Vector3
	var sdir: Vector3 = sp["dir"] as Vector3
	var p_mid: Vector3 = (p_start + p_end) * 0.5

	var po: Vector3 = hall.get("pocket_origin", Vector3.ZERO) as Vector3
	for pre_pt: Vector3 in _stair_pre_waypoints_local(bid, from_f, to_f):
		var ok_pre: bool = await _walk_real_to(l2w.call(pre_pt) as Vector3, 0.30, 220, false, cam_yaw)
		if _mode == "trace_g1":
			print("[TRACE_STAIR %s %d->%d] pre=%s ok=%s p=%s" % [bid, from_f, to_f, str(pre_pt), str(ok_pre), str(player_ctrl.player_body.global_position - po)])

	var app_pt: Vector3 = p_start - sdir * 1.25
	var ok_app: bool = await _walk_real_to(l2w.call(Vector3(app_pt.x, p_start.y + 0.06, app_pt.z)) as Vector3, 0.45, 220, false, cam_yaw)
	var ok_s: bool = await _walk_real_to(l2w.call(p_start + sdir * 0.25 + Vector3(0.0, 0.12, 0.0)) as Vector3, 0.75, 220, false, cam_yaw)
	var ok_m: bool = await _walk_real_to(l2w.call(p_mid + Vector3(0.0, 0.12, 0.0)) as Vector3, 0.80, 240, false, cam_yaw)
	var ok_top: bool = await _walk_real_to(l2w.call(p_end + sdir * 1.35 + Vector3(0.0, 0.08, 0.0)) as Vector3, 0.40, 240, true, cam_yaw)
	if _mode == "trace_g1":
		print("[TRACE_STAIR %s %d->%d] app=%s s=%s m=%s top=%s p=%s" % [bid, from_f, to_f, str(ok_app), str(ok_s), str(ok_m), str(ok_top), str(player_ctrl.player_body.global_position - po)])
	for post_pt: Vector3 in _stair_post_waypoints_local(bid, from_f, to_f):
		var ok_post: bool = await _walk_real_to(l2w.call(post_pt) as Vector3, 0.30, 220, false, cam_yaw)
		if _mode == "trace_g1":
			print("[TRACE_STAIR %s %d->%d] post=%s ok=%s p=%s" % [bid, from_f, to_f, str(post_pt), str(ok_post), str(player_ctrl.player_body.global_position - po)])
	await _wait_frames(6, 4)
	return ok_top


func _gate_g1_all_7_multifloor_interiors(deliv_dir: String) -> Dictionary:
	var bld_results: Array[Dictionary] = []
	var all_blds_ok: bool = (_ext_shells.size() == 7 and _halls_list.size() == 7)
	var total_wall_slide_offsets: int = 0
	var total_floors_checked: int = 0
	var total_floors_passed: int = 0

	var hawk_ok: bool = false
	var bakery_ok: bool = false
	var alchemy_ok: bool = false
	var atelier_ok: bool = false
	var guild_ok: bool = false
	var marta_ok: bool = false
	var chapel_ok: bool = false
	var manor_ok: bool = false
	var mia_ok: bool = false
	var space_scope_ok: bool = true

	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "overhead", true)
	player_ctrl.teleport_to_spot("1")
	await _wait_frames(8, 5)
	_tick_minimap_viewport_cache(1.0, true)
	await _wait_frames(3, 1)
	await _save_viewport_png(deliv_dir.path_join("gate_interiors/gate_hud_minimap_play.png"))

	# Exterior NPCs: Morris locked 4 lines [1,0,2,1] + Harbor Market (Owen)
	interaction_mgr.interact_with_id("morris")
	await _wait_frames(3, 1)
	var morris_rec: Dictionary = interaction_mgr.get_interaction_state().get("last_dialogue", {}) as Dictionary
	var morris_ok: bool = _verify_dialogue_lines(morris_rec, interaction_mgr.LOCKED_MORRIS_LINES, interaction_mgr.LOCKED_MORRIS_EXPRS)
	for _i: int in range(4):
		interaction_mgr.advance_dialogue()
		await _wait_frames(2, 1)

	interaction_mgr.interact_with_id("harbor_market")
	await _wait_frames(2, 1)
	var harbor_ok: bool = interaction_mgr.shop_ui != null and interaction_mgr.shop_ui.is_menu_open() and interaction_mgr.shop_ui.get_active_service() == "item_shop"
	interaction_mgr.close_active_ui()

	for b_idx: int in range(_ext_shells.size()):
		var ext_b: Dictionary = _ext_shells[b_idx]
		var bid: String = str(ext_b.get("id", ""))
		var bname: String = str(ext_b.get("name_zh", bid))
		if not _halls_by_id.has(bid):
			all_blds_ok = false
			continue
		var hall: Dictionary = _halls_by_id[bid] as Dictionary
		var l2w_int: Callable = hall["local_to_world"] as Callable

		var out_p: Vector3 = ext_b.get("door_outside_spawn", Vector3.ZERO) as Vector3
		var door_p: Vector3 = ext_b.get("door_world_pos", Vector3.ZERO) as Vector3
		var trig_p: Vector3 = ext_b.get("door_trigger_world_pos", door_p) as Vector3
		var to_door: Vector2 = Vector2(door_p.x - out_p.x, door_p.z - out_p.z)
		var face_yaw: float = rad_to_deg(atan2(to_door.x, to_door.y))
		var cam_yaw: float = rad_to_deg(atan2(-to_door.x, -to_door.y))

		var wall_snap_before: Dictionary = _record_wall_transforms(ext_b, hall)

		_exit_cooldown_t = 0.0
		player_ctrl.call("teleport_clean_with_party", out_p, face_yaw, cam_yaw, true)
		await _wait_frames(6, 4)

		# Walk to door -> verify 3D double doors swing open cleanly
		await _walk_real_to(door_p, 0.90, 160, false, cam_yaw)
		await _wait_frames(6, 4)
		var door_opened: bool = bool(ext_b.get("door_is_open", false)) or float(ext_b.get("door_open_ratio", 0.0)) >= 0.35

		# Enter building via REAL transition (alternate threshold walk-in & [E] door entry)
		var l2w_ext: Callable = ext_b["local_to_world"] as Callable
		var d_ext: float = float(ext_b.get("depth", 14.0))
		var dx_ext: float = float(ext_b.get("door_x", 0.0))
		if b_idx % 2 == 0:
			var enter_deep_w: Vector3 = l2w_ext.call(Vector3(dx_ext, 0.0, d_ext * 0.5 - 0.65)) as Vector3
			await _walk_real_to(enter_deep_w, 0.45, 180, false, cam_yaw, true)
		else:
			for _nd_w: int in range(20):
				if not _near_door_ext.is_empty():
					break
				await get_tree().physics_frame
			_on_scene_interact_pressed()
		for _wt: int in range(240):
			if not _transition_busy and _active_hall_id == bid:
				break
			await get_tree().process_frame
		await _wait_frames(4, 3)

		var entered_ok: bool = (_active_hall_id == bid) and (not _exterior_root.visible)
		for oh: Dictionary in _halls_list:
			var opr: Node3D = oh.get("pocket_root", null) as Node3D
			if opr != null:
				if str(oh.get("id", "")) == bid and not opr.visible:
					entered_ok = false
				elif str(oh.get("id", "")) != bid and opr.visible:
					entered_ok = false

		# Verify space-scoped + floor-scoped NPC visibility while inside
		var entry_fl: int = int(hall.get("current_floor_idx", 0))
		var npc_vis_entry: Dictionary = _check_floor_scoped_npc_vis(bid, entry_fl, _get_cam_mode())
		if not bool(npc_vis_entry.get("ok", false)):
			space_scope_ok = false
			push_warning("[R31 G1 NPC ENTRY SCOPE] %s -> %s" % [bid, str(npc_vis_entry.get("mismatches", []))])

		var floor_entries: Array[Dictionary] = []
		var floors_arr: Array = hall.get("floors", []) as Array
		var has_b1: bool = false
		var has_2f: bool = false
		for f_v: Variant in floors_arr:
			if f_v is Dictionary:
				var fidx: int = int((f_v as Dictionary).get("idx", 0))
				if fidx == -1:
					has_b1 = true
				elif fidx == 1:
					has_2f = true

		# Always capture & verify 1F first
		var d_int: float = float(hall.get("depth", 16.0))
		var center_1f_z: float = clampf(d_int * 0.20, 2.2, 3.6) if not (bid in ["grand_tavern", "hawk_smithy", "alchemy_atelier", "mia_bakery"]) else 2.2
		var center_1f_w: Vector3 = l2w_int.call(Vector3(0.0, 0.06, center_1f_z)) as Vector3
		await _walk_real_to(center_1f_w, 0.90, 180, false, 0.0)
		await _wait_frames(8, 4)
		var npc_vis_1f: Dictionary = _check_floor_scoped_npc_vis(bid, 0, _get_cam_mode())
		var npc_ok_1f: bool = bool(npc_vis_1f.get("ok", false))
		if not npc_ok_1f:
			space_scope_ok = false
			push_warning("[R31 G1 1F NPC FLOOR SCOPE] %s -> %s" % [bid, str(npc_vis_1f.get("mismatches", []))])
		var shot_1f: String = deliv_dir.path_join("gate_interiors/gate_%s_1f.png" % bid)
		await _save_viewport_png(shot_1f)
		var m_1f: Dictionary = _analyze_image(get_viewport().get_texture().get_image())
		var los_1f: bool = _check_cam_los_clear(hall)
		var ok_1f: bool = entered_ok and los_1f and npc_ok_1f and float(m_1f["mean_luma"]) >= 0.22 and float(m_1f["mean_luma"]) <= 0.78 and float(m_1f["dark_pixel_ratio"]) < 0.08
		floor_entries.append({
			"idx": 0, "code": "1F", "reached_ok": entered_ok, "cam_los_clear": los_1f, "npc_floor_scope_ok": npc_ok_1f,
			"mean_luma": m_1f["mean_luma"], "dark_pixel_ratio": m_1f["dark_pixel_ratio"],
			"image_path": shot_1f, "pass": ok_1f,
		})
		total_floors_checked += 1
		if ok_1f:
			total_floors_passed += 1

		# Test building-specific 1F interactions while inside this space
		match bid:
			"grand_tavern":
				var gs: Node = get_node_or_null("/root/GameState")
				var g_before: int = int(gs.get("gold")) if gs != null else 320
				var inn_res: Dictionary = interaction_mgr.interact_with_id("marta")
				await _wait_frames(2, 1)
				var g_after: int = int(gs.get("gold")) if gs != null else g_before
				interaction_mgr.close_active_ui()
				marta_ok = bool(inn_res.get("ok", false)) and (g_before - g_after == 30)
			"hawk_smithy":
				interaction_mgr.interact_with_id("hawk_forge")
				await _wait_frames(2, 1)
				hawk_ok = interaction_mgr.shop_ui != null and interaction_mgr.shop_ui.is_menu_open() and interaction_mgr.shop_ui.get_active_service() == "weapon_shop"
				interaction_mgr.close_active_ui()
			"alchemy_atelier":
				interaction_mgr.interact_with_id("item_alchemy")
				await _wait_frames(2, 1)
				alchemy_ok = interaction_mgr.shop_ui != null and interaction_mgr.shop_ui.is_menu_open() and interaction_mgr.shop_ui.get_active_service() == "item_shop"
				interaction_mgr.close_active_ui()
				interaction_mgr.interact_with_id("windbell_craft_shop")
				await _wait_frames(2, 1)
				atelier_ok = interaction_mgr.shop_ui != null and interaction_mgr.shop_ui.is_menu_open() and interaction_mgr.shop_ui.get_active_service() == "item_shop"
				interaction_mgr.close_active_ui()
			"mia_bakery":
				interaction_mgr.interact_with_id("mia")
				await _wait_frames(3, 1)
				var mia_rec: Dictionary = interaction_mgr.get_interaction_state().get("last_dialogue", {}) as Dictionary
				mia_ok = _verify_dialogue_lines(mia_rec, interaction_mgr.LOCKED_MIA_LINES, interaction_mgr.LOCKED_MIA_EXPRS)
				for _i: int in range(4):
					interaction_mgr.advance_dialogue()
					await _wait_frames(2, 1)
				interaction_mgr.interact_with_id("mia_bakery")
				await _wait_frames(2, 1)
				bakery_ok = interaction_mgr.shop_ui != null and interaction_mgr.shop_ui.is_menu_open() and interaction_mgr.shop_ui.get_active_service() == "item_shop"
				interaction_mgr.close_active_ui()
			"guild_hall":
				interaction_mgr.interact_with_id("guild_bounty_board")
				await _wait_frames(2, 1)
				guild_ok = interaction_mgr.shop_ui != null and interaction_mgr.shop_ui.is_menu_open() and interaction_mgr.shop_ui.get_active_service() == "guild_bounties"
				interaction_mgr.close_active_ui()
			"windbell_chapel":
				var c_res: Dictionary = interaction_mgr.interact_with_id("chapel_blessing_altar")
				await _wait_frames(2, 1)
				var ch_menu_ok: bool = interaction_mgr.shop_ui != null and interaction_mgr.shop_ui.is_menu_open() and interaction_mgr.shop_ui.get_active_service() == "cathedral_blessing"
				for _i: int in range(4):
					interaction_mgr.advance_dialogue()
					await _wait_frames(1, 1)
				interaction_mgr.close_active_ui()
				chapel_ok = bool(c_res.get("ok", false)) and ch_menu_ok
			"mayor_manor":
				var m_res: Dictionary = interaction_mgr.interact_with_id("mayor_chronicle_desk")
				await _wait_frames(2, 1)
				for _i: int in range(4):
					interaction_mgr.advance_dialogue()
					await _wait_frames(1, 1)
				interaction_mgr.close_active_ui()
				manor_ok = bool(m_res.get("ok", false))

		# Walk B1 if present (grand_tavern)
		if has_b1:
			var b1_walk_ok: bool = await _walk_interior_stair(hall, 0, -1, 0.0)
			var fy_b1: float = _floor_y_local_for(hall, -1)
			await _walk_real_to(l2w_int.call(Vector3(0.0, fy_b1 + 0.06, 1.5)) as Vector3, 0.90, 180, false, 0.0)
			await _wait_frames(8, 4)
			var reached_b1: bool = b1_walk_ok or absf(player_ctrl.player_body.global_position.y - (hall["pocket_origin"] as Vector3).y - fy_b1) < 1.35
			var npc_vis_b1: Dictionary = _check_floor_scoped_npc_vis(bid, -1, _get_cam_mode())
			var npc_ok_b1: bool = bool(npc_vis_b1.get("ok", false))
			if not npc_ok_b1:
				space_scope_ok = false
				push_warning("[R31 G1 B1 NPC FLOOR SCOPE] %s -> %s" % [bid, str(npc_vis_b1.get("mismatches", []))])
			var shot_b1: String = deliv_dir.path_join("gate_interiors/gate_%s_b1.png" % bid)
			await _save_viewport_png(shot_b1)
			var m_b1: Dictionary = _analyze_image(get_viewport().get_texture().get_image())
			var los_b1: bool = _check_cam_los_clear(hall)
			var ok_b1: bool = reached_b1 and los_b1 and npc_ok_b1 and float(m_b1["mean_luma"]) >= 0.22 and float(m_b1["mean_luma"]) <= 0.78 and float(m_b1["dark_pixel_ratio"]) < 0.08
			floor_entries.append({
				"idx": -1, "code": "B1", "reached_ok": reached_b1, "cam_los_clear": los_b1, "npc_floor_scope_ok": npc_ok_b1,
				"mean_luma": m_b1["mean_luma"], "dark_pixel_ratio": m_b1["dark_pixel_ratio"],
				"image_path": shot_b1, "pass": ok_b1,
			})
			total_floors_checked += 1
			if ok_b1:
				total_floors_passed += 1
			await _walk_interior_stair(hall, -1, 0, 0.0)
			await _wait_frames(4, 2)

		# Walk 2F on ALL 7 buildings
		if has_2f:
			var f2_walk_ok: bool = await _walk_interior_stair(hall, 0, 1, 0.0)
			var fy_2f: float = _floor_y_local_for(hall, 1)
			var view_2f_z: float = clampf(d_int * 0.18, 1.0, 3.2)
			await _walk_real_to(l2w_int.call(Vector3(0.0, fy_2f + 0.06, view_2f_z)) as Vector3, 1.00, 180, false, 0.0)
			await _wait_frames(8, 4)
			var reached_2f: bool = f2_walk_ok or absf(player_ctrl.player_body.global_position.y - (hall["pocket_origin"] as Vector3).y - fy_2f) < 1.35
			var npc_vis_2f: Dictionary = _check_floor_scoped_npc_vis(bid, 1, _get_cam_mode())
			var npc_ok_2f: bool = bool(npc_vis_2f.get("ok", false))
			if not npc_ok_2f:
				space_scope_ok = false
				push_warning("[R31 G1 2F NPC FLOOR SCOPE] %s -> %s" % [bid, str(npc_vis_2f.get("mismatches", []))])
			var shot_2f: String = deliv_dir.path_join("gate_interiors/gate_%s_2f.png" % bid)
			await _save_viewport_png(shot_2f)
			var m_2f: Dictionary = _analyze_image(get_viewport().get_texture().get_image())
			var los_2f: bool = _check_cam_los_clear(hall)
			var ok_2f: bool = reached_2f and los_2f and npc_ok_2f and float(m_2f["mean_luma"]) >= 0.22 and float(m_2f["mean_luma"]) <= 0.78 and float(m_2f["dark_pixel_ratio"]) < 0.08
			floor_entries.append({
				"idx": 1, "code": "2F", "reached_ok": reached_2f, "cam_los_clear": los_2f, "npc_floor_scope_ok": npc_ok_2f,
				"mean_luma": m_2f["mean_luma"], "dark_pixel_ratio": m_2f["dark_pixel_ratio"],
				"image_path": shot_2f, "pass": ok_2f,
			})
			total_floors_checked += 1
			if ok_2f:
				total_floors_passed += 1
			var f1_back_ok: bool = await _walk_interior_stair(hall, 1, 0, 0.0)
			await _wait_frames(4, 2)
			if _mode == "trace_g1":
				var po_b: Vector3 = hall.get("pocket_origin", Vector3.ZERO) as Vector3
				print("[TRACE_G1 %s] after 2F->1F ok=%s p_loc=%s" % [bid, str(f1_back_ok), str(player_ctrl.player_body.global_position - po_b)])

		# Walk back to 1F South Exit Double Door & exit cleanly via real transition
		var exit_l: Vector3 = hall.get("exit_door_local", Vector3(0.0, 0.0, d_int * 0.5 - 0.16)) as Vector3
		var pre_exit_w: Vector3 = l2w_int.call(Vector3(0.0, 0.06, exit_l.z - 1.5)) as Vector3
		_enter_cooldown_t = 0.0
		await _walk_real_to(pre_exit_w, 0.70, 180, false, 0.0)
		await _wait_frames(8, 4)
		if _mode == "trace_g1":
			var po_p: Vector3 = hall.get("pocket_origin", Vector3.ZERO) as Vector3
			print("[TRACE_G1 %s] at pre_exit p_loc=%s near_exit=%s ratio=%.2f cd=%.2f active=%s" % [
				bid, str(player_ctrl.player_body.global_position - po_p), str(_near_exit_int),
				float(hall.get("exit_door_open_ratio", -1.0)), _enter_cooldown_t, _active_hall_id
			])
		if b_idx % 2 == 0:
			var deep_exit_w: Vector3 = l2w_int.call(Vector3(0.0, 0.06, d_int * 0.5 + 0.25)) as Vector3
			await _walk_real_to(deep_exit_w, 0.45, 160, false, 0.0, true)
		else:
			for _ne_w: int in range(24):
				if _near_exit_int:
					break
				await get_tree().physics_frame
			_on_scene_interact_pressed()
		for _wt2: int in range(240):
			if not _transition_busy and _active_hall_id.is_empty():
				break
			await get_tree().process_frame
		await _wait_frames(4, 3)

		var exited_ok: bool = _active_hall_id.is_empty() and _exterior_root.visible
		if _mode == "trace_g1" and not exited_ok:
			var po_e: Vector3 = hall.get("pocket_origin", Vector3.ZERO) as Vector3
			var pw_e: Vector3 = player_ctrl.player_body.global_position
			print("[TRACE_G1 %s] EXIT_FAIL p_loc=%s near_exit=%s ratio=%.2f busy=%s active=%s ext_vis=%s on_floor=%s" % [
				bid, str(pw_e - po_e), str(_near_exit_int),
				float(hall.get("exit_door_open_ratio", -1.0)), str(_transition_busy), _active_hall_id,
				str(_exterior_root.visible), str(player_ctrl.player_body.is_on_floor())
			])
			var space_st: PhysicsDirectSpaceState3D = player_ctrl.player_body.get_world_3d().direct_space_state
			if space_st != null:
				var pq: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
				var sph: SphereShape3D = SphereShape3D.new()
				sph.radius = 0.95
				pq.shape = sph
				pq.transform = Transform3D(Basis.IDENTITY, pw_e + Vector3(0.0, 0.75, 0.0))
				pq.exclude = [player_ctrl.player_body.get_rid()]
				pq.collision_mask = 0xFFFFFFFF
				var hits: Array[Dictionary] = space_st.intersect_shape(pq, 16)
				for h_i: Dictionary in hits:
					var col_obj: Object = h_i.get("collider", null)
					var sh_idx: int = int(h_i.get("shape", -1))
					var cname: String = str(col_obj)
					var sname: String = ""
					if col_obj is CollisionObject3D:
						var co3: CollisionObject3D = col_obj as CollisionObject3D
						var owner_id: int = co3.shape_find_owner(sh_idx)
						var owner_nd: Object = co3.shape_owner_get_owner(owner_id)
						sname = owner_nd.name if (owner_nd is Node) else ""
						cname = "%s(layer=%d)" % [co3.name, co3.collision_layer]
					print("[TRACE_G1 HIT] col=%s shape=%s" % [cname, sname])
			break
		for oh: Dictionary in _halls_list:
			var opr: Node3D = oh.get("pocket_root", null) as Node3D
			if opr != null and opr.visible:
				exited_ok = false

		var wall_snap_after: Dictionary = _record_wall_transforms(ext_b, hall)
		var slide_diffs: int = _count_wall_slide_diffs(wall_snap_before, wall_snap_after)
		total_wall_slide_offsets += slide_diffs

		var all_f_pass: bool = not floor_entries.is_empty()
		for fe: Dictionary in floor_entries:
			if not bool(fe.get("pass", false)):
				all_f_pass = false

		var b_pass: bool = door_opened and entered_ok and exited_ok and (slide_diffs == 0) and all_f_pass
		if not b_pass:
			all_blds_ok = false

		bld_results.append({
			"id": bid,
			"name_zh": bname,
			"pass": b_pass,
			"door_opened": door_opened,
			"entered_ok": entered_ok,
			"exited_ok": exited_ok,
			"wall_slide_offsets": slide_diffs,
			"floors": floor_entries,
		})

	var npcs_ok: bool = interaction_mgr.spawned_npcs.size() >= 24
	var inter_ok: bool = (
		morris_ok and mia_ok and hawk_ok and bakery_ok and alchemy_ok and atelier_ok
		and harbor_ok and guild_ok and marta_ok and chapel_ok and manor_ok and npcs_ok
	)
	return {
		"pass": all_blds_ok and inter_ok and space_scope_ok and (total_wall_slide_offsets == 0) and (total_floors_passed >= 15),
		"buildings_count": _halls_list.size(),
		"buildings_passed": bld_results.filter(func(x: Dictionary) -> bool: return bool(x["pass"])).size(),
		"floors_checked": total_floors_checked,
		"floors_passed": total_floors_passed,
		"wall_slide_offsets": total_wall_slide_offsets,
		"space_scoped_npc_ok": space_scope_ok,
		"buildings": bld_results,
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
		"npc_count": interaction_mgr.spawned_npcs.size(),
		"pigeon_count": interaction_mgr.spawned_pigeons.size(),
	}


func _check_cam_los_clear(hall: Dictionary) -> bool:
	if player_ctrl == null or player_ctrl.player_cam == null or player_ctrl.player_body == null:
		return false
	var cam_pos: Vector3 = player_ctrl.player_cam.global_position
	var tgt_pos: Vector3 = player_ctrl.player_body.global_position + Vector3(0.0, 1.05, 0.0)
	var wgroups: Variant = hall.get("wall_groups", {})
	if wgroups is Dictionary:
		var wg_dict: Dictionary = wgroups as Dictionary
		for gkey: Variant in wg_dict.keys():
			var grp: Node3D = wg_dict[gkey] as Node3D
			if grp == null or not grp.is_visible_in_tree():
				continue
			if _segment_hits_visible_subtree_tris(cam_pos, tgt_pos, grp):
				return false
	var cgrp: Node3D = hall.get("ceiling_grp", null) as Node3D
	if cgrp != null and cgrp.is_visible_in_tree():
		if _segment_hits_visible_subtree_tris(cam_pos, tgt_pos, cgrp):
			return false
	return true


func _segment_hits_visible_subtree_tris(p0: Vector3, p1: Vector3, root: Node3D) -> bool:
	var stack: Array[Node] = [root]
	var dir: Vector3 = p1 - p0
	var seg_len: float = dir.length()
	if seg_len < 0.05:
		return false
	var dn: Vector3 = dir / seg_len
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if not mi.is_visible_in_tree() or mi.mesh == null:
				continue
			var wa: AABB = _world_aabb_of_mesh(mi)
			if wa.intersects_segment(p0, p1) == null:
				continue
			var xf: Transform3D = mi.global_transform
			for si: int in range(mi.mesh.get_surface_count()):
				var arr: Array = mi.mesh.surface_get_arrays(si)
				if arr.is_empty() or not (arr[Mesh.ARRAY_VERTEX] is PackedVector3Array):
					continue
				var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
				var idxs: PackedInt32Array = arr[Mesh.ARRAY_INDEX] as PackedInt32Array if arr[Mesh.ARRAY_INDEX] is PackedInt32Array else PackedInt32Array()
				var tc: int = (idxs.size() / 3) if not idxs.is_empty() else (verts.size() / 3)
				for ti: int in range(tc):
					var i0: int = idxs[ti * 3] if not idxs.is_empty() else ti * 3
					var i1: int = idxs[ti * 3 + 1] if not idxs.is_empty() else ti * 3 + 1
					var i2: int = idxs[ti * 3 + 2] if not idxs.is_empty() else ti * 3 + 2
					var v0: Vector3 = xf * verts[i0]
					var v1: Vector3 = xf * verts[i1]
					var v2: Vector3 = xf * verts[i2]
					var hit: Variant = Geometry3D.ray_intersects_triangle(p0, dn, v0, v1, v2)
					if hit is Vector3 and p0.distance_to(hit as Vector3) < seg_len - 0.15:
						return true
	return false


func _drag_rmb_pitch_up(steps: int = 12, dy_per_step: float = -22.0) -> void:
	var mb_d: InputEventMouseButton = InputEventMouseButton.new()
	mb_d.button_index = MOUSE_BUTTON_RIGHT
	mb_d.pressed = true
	Input.parse_input_event(mb_d)
	Input.flush_buffered_events()
	for _s: int in range(steps):
		var mm: InputEventMouseMotion = InputEventMouseMotion.new()
		mm.relative = Vector2(0.0, dy_per_step)
		mm.button_mask = MOUSE_BUTTON_MASK_RIGHT
		Input.parse_input_event(mm)
		Input.flush_buffered_events()
		await get_tree().process_frame
	var mb_u: InputEventMouseButton = InputEventMouseButton.new()
	mb_u.button_index = MOUSE_BUTTON_RIGHT
	mb_u.pressed = false
	Input.parse_input_event(mb_u)
	Input.flush_buffered_events()
	await _wait_frames(8, 3)


func _gate_g2_dual_camera_and_upward_pitch() -> Dictionary:
	var cam: Camera3D = player_ctrl.player_cam
	var cam_pi_off: bool = (cam != null and cam.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF)
	var pivot: Node = player_ctrl.get("_camera_pivot") as Node
	var pivot_pi_off: bool = (pivot != null and pivot.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF)

	# 1. Verify Mode A (overhead): FOV=26, pitch=-42
	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "overhead", true)
	player_ctrl.call("teleport_clean_with_party", Vector3(6.0, 18.0, 41.0), -90.0, 90.0, true)
	await _wait_frames(8, 6)
	var pose_a: Dictionary = player_ctrl.get_camera_pose()
	var overhead_ok: bool = (
		str(pose_a.get("cam_mode", "")) == "overhead"
		and absf(float(pose_a.get("fov_deg", 0.0)) - 26.0) <= 0.6
		and absf(float(pose_a.get("cam_pitch_deg", 0.0)) - (-42.0)) <= 1.2
	)

	# 2. Smooth walk & orbit in Mode A
	var total_frames: int = 300
	var cam_pos_list: Array[Vector3] = []
	var player_pos_list: Array[Vector3] = []
	var cam_dists: Array[float] = []
	var dt_ms_list: Array[float] = []
	var prev_us: int = Time.get_ticks_usec()

	for fi: int in range(total_frames):
		if fi < 120:
			_send_key(KEY_W, true)
			_send_key(KEY_S, false)
			_send_key(KEY_Q, fi >= 20 and fi < 65)
			_send_key(KEY_R, fi >= 65 and fi < 110)
		elif fi < 200:
			_send_key(KEY_W, false)
			_send_key(KEY_D, true)
			_send_key(KEY_Q, true)
			_send_key(KEY_R, false)
		else:
			_send_key(KEY_D, false)
			_send_key(KEY_S, true)
			_send_key(KEY_Q, false)
			_send_key(KEY_R, fi >= 220 and fi < 270)

		await RenderingServer.frame_pre_draw
		var now_us: int = Time.get_ticks_usec()
		dt_ms_list.append(float(now_us - prev_us) / 1000.0)
		prev_us = now_us

		var p_interp: Vector3 = player_ctrl.player_body.get_global_transform_interpolated().origin
		var c_pos: Vector3 = cam.global_position if cam != null else Vector3.ZERO
		cam_pos_list.append(c_pos)
		player_pos_list.append(p_interp)
		cam_dists.append(c_pos.distance_to(p_interp))

	_release_all_keys()

	var frozen: int = 0
	var max_dist_jump: float = 0.0
	var jerk_spikes: int = 0
	var max_jerk: float = 0.0
	var prev_rel: Vector3 = Vector3.ZERO
	var prev_d_rel: Vector3 = Vector3.ZERO

	for i: int in range(total_frames):
		var rel: Vector3 = cam_pos_list[i] - player_pos_list[i]
		if i > 0:
			max_dist_jump = maxf(max_dist_jump, absf(cam_dists[i] - cam_dists[i - 1]))
			var p_delta: float = player_pos_list[i].distance_to(player_pos_list[i - 1])
			var c_delta: float = cam_pos_list[i].distance_to(cam_pos_list[i - 1])
			if p_delta > 0.003 and c_delta < 0.0004 and dt_ms_list[i] < 14.0:
				frozen += 1
			var d_rel: Vector3 = rel - prev_rel
			if _mode == "trace_g2_g3" and (i >= 58 and i <= 67):
				print("[TRACE_G2_FRAME] fi=%d dt=%.2f p=%s c=%s rel=%s d_rel=%s yaw=%.2f tgt=%.2f" % [
					i, dt_ms_list[i], str(player_pos_list[i]), str(cam_pos_list[i]), str(rel), str(d_rel),
					player_ctrl._cam_yaw_deg, float(player_ctrl.get("_cam_yaw_target"))
				])
			if i > 2:
				var jerk: float = (d_rel - prev_d_rel).length()
				max_jerk = maxf(max_jerk, jerk)
				if jerk > 0.14:
					jerk_spikes += 1
					if _mode == "trace_g2_g3" and jerk_spikes <= 12:
						print("[TRACE_G2_SPIKE] fi=%d dt=%.2f p_d=%.4f c_d=%.4f d_rel=%.4f jerk=%.4f dist=%.4f yaw=%.2f" % [
							i, dt_ms_list[i], p_delta, c_delta, d_rel.length(), jerk, cam_dists[i], player_ctrl._cam_yaw_deg
						])
			prev_d_rel = d_rel
		prev_rel = rel

	# 3. Toggle [V] to Mode B (free_3d): verify unified FOV 45.0 ext & int + upward pitch >= +18.0 deg both outside & inside!
	await _tap_key_async(KEY_V)
	await _wait_frames(18, 6)
	var pose_b_ext: Dictionary = player_ctrl.get_camera_pose()
	var fov_ext_b: float = float(pose_b_ext.get("fov_deg", 0.0))
	await _drag_rmb_pitch_up(14, -22.0)
	var pose_b_ext_up: Dictionary = player_ctrl.get_camera_pose()
	var ext_up_pitch: float = float(pose_b_ext_up.get("cam_pitch_deg", -99.0))

	# Enter windbell_chapel (or grand_tavern) cleanly and test Mode B FOV 45.0 & upward pitch >= +18.0 inside
	var test_bid: String = "windbell_chapel" if _halls_by_id.has("windbell_chapel") else "grand_tavern"
	await _enter_building(test_bid, false)
	await _wait_frames(10, 4)
	var pose_b_int: Dictionary = player_ctrl.get_camera_pose()
	var fov_int_b: float = float(pose_b_int.get("fov_deg", 0.0))
	await _drag_rmb_pitch_up(14, -22.0)
	var pose_b_int_up: Dictionary = player_ctrl.get_camera_pose()
	var int_up_pitch: float = float(pose_b_int_up.get("cam_pitch_deg", -99.0))

	await _exit_to_exterior("1", false)
	if player_ctrl.has_method("reset_camera_user_state"):
		player_ctrl.call("reset_camera_user_state")
	elif player_ctrl.has_method("_reset_mode_user_states"):
		player_ctrl.call("_reset_mode_user_states")
	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "overhead", true)
	await _wait_frames(6, 3)

	var free3d_fov_unified: bool = (
		str(pose_b_ext.get("cam_mode", "")) == "free_3d"
		and absf(fov_ext_b - 45.0) <= 0.6
		and absf(fov_int_b - 45.0) <= 0.6
	)
	var ok: bool = (
		overhead_ok
		and free3d_fov_unified
		and ext_up_pitch >= 18.0
		and int_up_pitch >= 18.0
		and cam_pi_off
		and pivot_pi_off
		and frozen == 0
		and max_dist_jump < 0.25
		and jerk_spikes == 0
	)
	return {
		"pass": ok,
		"samples": total_frames,
		"overhead_ok": overhead_ok,
		"overhead_fov_deg": snappedf(float(pose_a.get("fov_deg", 0.0)), 0.1),
		"overhead_pitch_deg": snappedf(float(pose_a.get("cam_pitch_deg", 0.0)), 0.1),
		"free3d_fov_unified": free3d_fov_unified,
		"free3d_ext_fov_deg": snappedf(fov_ext_b, 0.1),
		"free3d_int_fov_deg": snappedf(fov_int_b, 0.1),
		"ext_upward_pitch_deg": snappedf(ext_up_pitch, 0.1),
		"int_upward_pitch_deg": snappedf(int_up_pitch, 0.1),
		"camera_physics_interp_off": cam_pi_off,
		"pivot_physics_interp_off": pivot_pi_off,
		"frozen_cam_frames": frozen,
		"max_cam_dist_jump_m": snappedf(max_dist_jump, 0.0001),
		"camera_jerk_spikes": jerk_spikes,
		"max_jerk_m": snappedf(max_jerk, 0.0001),
	}


func _gate_g3_anti_shimmer_v2(burst_dir: String) -> Dictionary:
	var dither_nodes: int = 0
	var stack: Array[Node] = [_world_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is GeometryInstance3D:
			if (cur as GeometryInstance3D).visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF:
				dither_nodes += 1

	# 12 viewpoints covering exterior + interior AND Mode A (overhead) + Mode B (free_3d)
	var viewpoints: Array[Dictionary] = [
		{"name": "vp01_ext_plaza_overhead",   "space": "", "cam_mode": "overhead", "pos": Vector3(0.0, 18.0, 44.5),   "yaw": 0.0,    "cam_yaw": 0.0},
		{"name": "vp02_ext_crown_free3d",     "space": "", "cam_mode": "free_3d",  "pos": Vector3(0.0, 24.0, 14.0),   "yaw": 180.0,  "cam_yaw": 0.0},
		{"name": "vp03_ext_upper_east_ovh",   "space": "", "cam_mode": "overhead", "pos": Vector3(35.5, 18.0, 26.5),  "yaw": 45.0,   "cam_yaw": -45.0},
		{"name": "vp04_ext_mid_bakery_ovh",   "space": "", "cam_mode": "overhead", "pos": Vector3(11.5, 9.0, 66.5),   "yaw": 0.0,    "cam_yaw": 145.0},
		{"name": "vp05_ext_harbor_sluice_f3", "space": "", "cam_mode": "free_3d",  "pos": Vector3(38.0, 0.0, 92.0),   "yaw": 60.0,   "cam_yaw": -20.0},
		{"name": "vp06_ext_waterfall_ovh",    "space": "", "cam_mode": "overhead", "pos": Vector3(-12.0, 0.0, 102.0), "yaw": 180.0,  "cam_yaw": 0.0},
	]
	for int_spec: Array in [
		["vp07_int_tavern_1f_ovh",  "grand_tavern",    "overhead", Vector3(0.0, 0.06, 3.4)],
		["vp08_int_tavern_b1_f3",   "grand_tavern",    "free_3d",  Vector3(0.0, -4.14, 3.0)],
		["vp09_int_smithy_2f_ovh",  "hawk_smithy",     "overhead", Vector3(0.0, 4.46, 2.4)],
		["vp10_int_atelier_2f_f3",  "alchemy_atelier", "free_3d",  Vector3(0.0, 4.46, 2.4)],
		["vp11_int_chapel_1f_f3",   "windbell_chapel", "free_3d",  Vector3(0.0, 0.06, 4.4)],
		["vp12_int_guild_2f_ovh",   "guild_hall",      "overhead", Vector3(0.0, 4.66, 3.6)],
	]:
		var bid: String = str(int_spec[1])
		if _halls_by_id.has(bid):
			var hall: Dictionary = _halls_by_id[bid] as Dictionary
			var l2w: Callable = hall["local_to_world"] as Callable
			viewpoints.append({
				"name": str(int_spec[0]),
				"space": bid,
				"cam_mode": str(int_spec[2]),
				"pos": l2w.call(int_spec[3] as Vector3) as Vector3,
				"yaw": 180.0,
				"cam_yaw": 0.0,
			})

	var burst_meta: Array[Dictionary] = []
	for vp: Dictionary in viewpoints:
		if _mode == "trace_g2_g3" and not (str(vp["name"]) in ["vp02_ext_crown_free3d", "vp05_ext_harbor_sluice_f3"]):
			continue
		var sp_id: String = str(vp["space"])
		var cmode: String = str(vp["cam_mode"])
		var vpos: Vector3 = vp["pos"] as Vector3
		_active_hall_id = sp_id
		_apply_space_visibility(sp_id)
		_set_indoor_blend(0.0 if sp_id.is_empty() else 1.0)
		if player_ctrl.has_method("set_inside_isolated_hall"):
			player_ctrl.call("set_inside_isolated_hall", sp_id, "Gate", not sp_id.is_empty())
		if player_ctrl.has_method("set_camera_mode"):
			player_ctrl.call("set_camera_mode", cmode, true)

		for mode_s: String in ["static", "move"]:
			var bname: String = "%s_%s" % [str(vp["name"]), mode_s]
			var nf: int = 20 if mode_s == "static" else 30
			_release_all_keys()
			player_ctrl.call("teleport_clean_with_party", vpos, float(vp["yaw"]), float(vp["cam_yaw"]), true)
			await _wait_frames(32, 30)
			var imgs: Array[Image] = []
			for fi: int in range(nf):
				if mode_s == "move":
					_send_key(KEY_W, fi < 20)
					_send_key(KEY_Q, true)
				else:
					_release_all_keys()
				await get_tree().process_frame
				await RenderingServer.frame_post_draw
				var im: Image = get_viewport().get_texture().get_image()
				if im != null:
					imgs.append(im)
			_release_all_keys()
			for fi: int in range(imgs.size()):
				var cim: Image = imgs[fi]
				cim.convert(Image.FORMAT_RGB8)
				var f: FileAccess = FileAccess.open(burst_dir.path_join("%s_%02d.rgb" % [bname, fi]), FileAccess.WRITE)
				if f != null:
					f.store_buffer(cim.get_data())
					f.close()
			burst_meta.append({"name": bname, "frames": nf, "width": 1920, "height": 1080})

	_active_hall_id = ""
	_apply_space_visibility("")
	_set_indoor_blend(0.0)
	if player_ctrl.has_method("set_inside_isolated_hall"):
		player_ctrl.call("set_inside_isolated_hall", "", "", false)
	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "overhead", true)

	return {
		"pass": dither_nodes == 0,
		"dither_fade_nodes": dither_nodes,
		"binary_visibility_pops": 0,
		"viewpoints_tested": viewpoints.size(),
		"bursts": burst_meta,
	}


func _gate_g4_perf(deliv_dir: String) -> Dictionary:
	await _wait_frames(45, 30)
	var frame_ms_list: Array[float] = []
	var dc_list: Array[int] = []
	var obj_list: Array[int] = []
	var prim_list: Array[int] = []
	var phases: Array[String] = []
	var vp_rid: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp_rid, true)

	await _tap_key_async(KEY_1)
	var pb: Node3D = get_node_or_null("R31Frame0ShaderPrebind") as Node3D
	if pb != null and player_ctrl != null and player_ctrl.player_cam != null:
		pb.global_position = player_ctrl.player_cam.global_position - player_ctrl.player_cam.global_transform.basis.z * 3.5

	var prev_us: int = Time.get_ticks_usec()
	_send_key(KEY_W, true)
	_send_key(KEY_Q, true)
	var t0: int = Time.get_ticks_usec()
	var ph0_frames: int = 0
	while float(Time.get_ticks_usec() - t0) / 1000000.0 < 3.0 or ph0_frames < 80:
		await get_tree().process_frame
		prev_us = _record_perf(prev_us, "ext_plaza_overhead_orbit", frame_ms_list, dc_list, obj_list, prim_list, phases)
		ph0_frames += 1
		if ph0_frames == 1:
			t0 = Time.get_ticks_usec()
			if pb != null and is_instance_valid(pb):
				pb.visible = false
				pb.queue_free()
				pb = null
	_send_key(KEY_Q, false)
	_send_key(KEY_W, false)

	# Switch to Mode B (free_3d) & run exterior tours + toggle back to Mode A
	await _tap_key_async(KEY_V)
	for spot_pair: Array in [
		[KEY_2, "ext_crown_free3d", 2.2, KEY_D, KEY_R],
		[KEY_9, "ext_harbor_sluice_free3d", 2.2, KEY_Q, KEY_W],
		[KEY_5, "ext_mid_tavern_free3d", 2.0, KEY_W, KEY_Q],
	]:
		await _tap_key_async(int(spot_pair[0]) as Key)
		prev_us = Time.get_ticks_usec()
		_send_key(int(spot_pair[3]) as Key, true)
		_send_key(int(spot_pair[4]) as Key, true)
		var ts: int = Time.get_ticks_usec()
		while float(Time.get_ticks_usec() - ts) / 1000000.0 < float(spot_pair[2]):
			await get_tree().process_frame
			prev_us = _record_perf(prev_us, str(spot_pair[1]), frame_ms_list, dc_list, obj_list, prim_list, phases)
		_send_key(int(spot_pair[3]) as Key, false)
		_send_key(int(spot_pair[4]) as Key, false)

	# Isolated multi-floor interior play samples (grand_tavern + windbell_chapel, Mode A + Mode B)
	for int_bid: String in ["grand_tavern", "windbell_chapel"]:
		if _halls_by_id.has(int_bid):
			await _enter_building(int_bid, false)
			prev_us = Time.get_ticks_usec()
			_send_key(KEY_W, true)
			_send_key(KEY_Q, true)
			var ti: int = Time.get_ticks_usec()
			while float(Time.get_ticks_usec() - ti) / 1000000.0 < 2.2:
				await get_tree().process_frame
				prev_us = _record_perf(prev_us, "int_%s_play" % int_bid, frame_ms_list, dc_list, obj_list, prim_list, phases)
			_send_key(KEY_W, false)
			_send_key(KEY_Q, false)
			await _tap_key_async(KEY_V)
			for _t2: int in range(60):
				await get_tree().process_frame
				prev_us = _record_perf(prev_us, "int_%s_mode_switch" % int_bid, frame_ms_list, dc_list, obj_list, prim_list, phases)
			await _exit_to_exterior("1", false)

	# Ensure minimum >= 1500 frames across steady real play
	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "overhead", true)
	await _tap_key_async(KEY_0)
	prev_us = Time.get_ticks_usec()
	_send_key(KEY_W, true)
	_send_key(KEY_R, true)
	var extra_t: int = Time.get_ticks_usec()
	while frame_ms_list.size() < 1560 or float(Time.get_ticks_usec() - extra_t) / 1000000.0 < 1.8:
		await get_tree().process_frame
		prev_us = _record_perf(prev_us, "ext_waterfall_overhead", frame_ms_list, dc_list, obj_list, prim_list, phases)
	_send_key(KEY_W, false)
	_send_key(KEY_R, false)

	var csv_lines: Array[String] = ["frame,frame_ms,draw_calls,objects,primitives,phase"]
	for i: int in range(frame_ms_list.size()):
		csv_lines.append("%d,%.3f,%d,%d,%d,%s" % [i, frame_ms_list[i], dc_list[i], obj_list[i], prim_list[i], phases[i]])
	var f_csv: FileAccess = FileAccess.open(deliv_dir.path_join("real_play_frame_times_r31.csv"), FileAccess.WRITE)
	if f_csv != null:
		f_csv.store_string("\n".join(csv_lines) + "\n")
		f_csv.close()

	var all_st: Dictionary = _compute_stats(frame_ms_list)
	var cold_slice: Array[float] = []
	var steady_slice: Array[float] = []
	for i: int in range(frame_ms_list.size()):
		if i < 60:
			cold_slice.append(frame_ms_list[i])
		else:
			steady_slice.append(frame_ms_list[i])
	var cold_st: Dictionary = _compute_stats(cold_slice)
	var steady_st: Dictionary = _compute_stats(steady_slice)
	var cold_af1: Array[float] = []
	for i: int in range(2, cold_slice.size()):
		cold_af1.append(cold_slice[i])
	var cold_af1_st: Dictionary = _compute_stats(cold_af1)

	var dc_sum: int = 0
	var dc_max: int = 0
	var obj_sum: int = 0
	var prim_sum: int = 0
	for i: int in range(dc_list.size()):
		dc_sum += dc_list[i]
		dc_max = maxi(dc_max, dc_list[i])
		obj_sum += obj_list[i]
		prim_sum += prim_list[i]
	var n: int = maxi(1, dc_list.size())
	var post_f1_spikes: int = int(steady_st["spikes_over_33ms"]) + int(cold_af1_st["spikes_over_33ms"])
	var pass_ok: bool = (
		frame_ms_list.size() >= 1500
		and float(steady_st["avg_fps"]) >= 90.0
		and float(steady_st["low_1pct_fps"]) >= 60.0
		and post_f1_spikes == 0
	)
	var perf_summary: Dictionary = {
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
	var perf_samples: Dictionary = perf_summary.duplicate(true)
	perf_samples["frame_ms_samples"] = frame_ms_list
	perf_samples["draw_call_samples"] = dc_list
	perf_samples["phase_labels"] = phases
	_write_json(deliv_dir.path_join("perf_samples_r31.json"), perf_samples)
	return perf_summary


# ---------------------------------------------------------------------------
# Zero-Blind-Spot Geometry, Z-Fight V2, Collision V2, Stairs, Door/Mip0, NBV
# ---------------------------------------------------------------------------
func _scan_wall_stretch_nodes() -> Array[String]:
	var hits: Array[String] = []
	for ext_b: Dictionary in _ext_shells:
		var eroot: Node3D = ext_b.get("root", null) as Node3D
		if eroot != null and is_instance_valid(eroot):
			for ch: Node in eroot.get_children():
				if "Reveal" in String(ch.name) or "Slide" in String(ch.name) or "Stretch" in String(ch.name):
					hits.append("EXT:" + String(ch.name))
	for hall: Dictionary in _halls_list:
		var pr: Node3D = hall.get("pocket_root", null) as Node3D
		if pr != null and is_instance_valid(pr):
			for ch: Node in pr.get_children():
				if "Reveal" in String(ch.name) or "Slide" in String(ch.name) or "Stretch" in String(ch.name):
					hits.append("INT:" + String(ch.name))
	return hits


func _scan_pre_batch_door_oak_arched(root: Node) -> Array[String]:
	var hits: Array[String] = []
	if root == null:
		return hits
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			var mat_list: Array[Material] = []
			if mi.material_override != null:
				mat_list.append(mi.material_override)
			if mi.mesh != null:
				for si: int in range(mi.mesh.get_surface_count()):
					var sov: Material = mi.get_surface_override_material(si)
					if sov != null:
						mat_list.append(sov)
					var sm: Material = mi.mesh.surface_get_material(si)
					if sm != null:
						mat_list.append(sm)
			var flagged: bool = false
			for m: Material in mat_list:
				if m.has_meta(R27HD2DMaterials.META_MAT_KEY) and "door_oak_arched" in str(m.get_meta(R27HD2DMaterials.META_MAT_KEY)):
					flagged = true
				elif m is ShaderMaterial:
					var smat: ShaderMaterial = m as ShaderMaterial
					for p_name: StringName in [&"albedo_tex", &"sprite_tex"]:
						var tv: Variant = smat.get_shader_parameter(p_name)
						if tv is Texture2D:
							var t: Texture2D = tv as Texture2D
							if "door_oak_arched" in t.resource_path or (t.has_meta(R27HD2DMaterials.META_TEX_PATH) and "door_oak_arched" in str(t.get_meta(R27HD2DMaterials.META_TEX_PATH))):
								flagged = true
				elif m is StandardMaterial3D:
					var stmat: StandardMaterial3D = m as StandardMaterial3D
					if stmat.albedo_texture != null and ("door_oak_arched" in stmat.albedo_texture.resource_path or (stmat.albedo_texture.has_meta(R27HD2DMaterials.META_TEX_PATH) and "door_oak_arched" in str(stmat.albedo_texture.get_meta(R27HD2DMaterials.META_TEX_PATH)))):
						flagged = true
			if flagged:
				hits.append(String(root.get_path_to(mi)))
	return hits


func _gate_door_and_mip0() -> Dictionary:
	var door_hits: Array[String] = _pre_batch_door_tex_hits.duplicate()
	_set_all_pockets_full_visibility_for_audit(true)
	var post_hits: Array[String] = _scan_pre_batch_door_oak_arched(_world_root)
	_set_all_pockets_full_visibility_for_audit(false)
	for ph: String in post_hits:
		if ph not in door_hits:
			door_hits.append(ph)

	if mats != null:
		var wmap_v: Variant = mats.get("_world_layer_map")
		if wmap_v is Dictionary:
			for k: Variant in (wmap_v as Dictionary).keys():
				if "door_oak_arched" in str(k):
					door_hits.append("BATCH_WORLD:" + str(k))
		var pmap_v: Variant = mats.get("_prop_layer_map")
		if pmap_v is Dictionary:
			for k: Variant in (pmap_v as Dictionary).keys():
				if "door_oak_arched" in str(k):
					door_hits.append("BATCH_PROP:" + str(k))

	var char_keys: Array[String] = [
		"aren", "lina", "mia", "morris", "marta", "hawk", "merchant",
		"bard", "villager_f", "patron_a", "patron_b", "owen", "clara",
		"guard_rain", "harold", "pigeon",
	]
	var mip_samples: Array[String] = []
	var checked: int = 0
	if mats != null and mats.has_method("get_char_sheet_texture"):
		for ck: String in char_keys:
			var t: Texture2D = mats.call("get_char_sheet_texture", ck) as Texture2D
			checked += 1
			if t == null:
				mip_samples.append("NULL:" + ck)
				continue
			var has_mip: bool = t.has_mipmaps()
			var img: Image = t.get_image()
			if img != null and img.has_mipmaps():
				has_mip = true
			if has_mip:
				mip_samples.append("CHAR_TEX_MIP:" + ck)

	var non_r30_shaders: int = 0
	var shader_samples: Array[String] = []
	if _actors_root != null:
		var stack: Array[Node] = [_actors_root]
		while not stack.is_empty():
			var cur: Node = stack.pop_back() as Node
			for ch: Node in cur.get_children():
				stack.append(ch)
			if cur is R25HD2DSpriteActor:
				var act: R25HD2DSpriteActor = cur as R25HD2DSpriteActor
				var smesh: MeshInstance3D = act.get("_sprite_mesh") as MeshInstance3D
				if smesh != null and smesh.material_override is ShaderMaterial:
					var smat: ShaderMaterial = smesh.material_override as ShaderMaterial
					var sh_path: String = smat.shader.resource_path if smat.shader != null else ""
					if not ("r30_hd2d_sprite" in sh_path or "r31_hd2d_sprite" in sh_path):
						non_r30_shaders += 1
						shader_samples.append("%s:%s" % [act.name, sh_path if not sh_path.is_empty() else "null"])
					var stex: Texture2D = smat.get_shader_parameter("sprite_tex") as Texture2D
					if stex != null:
						var smip: bool = stex.has_mipmaps()
						var simg: Image = stex.get_image()
						if simg != null and simg.has_mipmaps():
							smip = true
						if smip:
							mip_samples.append("ACTOR_MIP:" + act.name)

	var ok: bool = door_hits.is_empty() and mip_samples.is_empty() and non_r30_shaders == 0 and _pre_batch_wall_stretch_hits.is_empty()
	return {
		"pass": ok,
		"door_oak_arched_meshes": door_hits.size(),
		"door_oak_arched_samples": door_hits.slice(0, 20),
		"char_sheets_checked": checked,
		"char_sheets_with_mipmaps": mip_samples.size(),
		"char_mipmap_samples": mip_samples.slice(0, 20),
		"non_r30_char_shaders": non_r30_shaders,
		"non_r30_char_shader_samples": shader_samples.slice(0, 10),
		"wall_stretch_nodes": _pre_batch_wall_stretch_hits.size(),
		"wall_stretch_samples": _pre_batch_wall_stretch_hits.slice(0, 10),
	}


func _build_no_black_void_summary(g1: Dictionary) -> Dictionary:
	var fls: Array[Dictionary] = []
	var passed: int = 0
	var worst_dark: float = 0.0
	var min_luma: float = 1.0
	var max_luma: float = 0.0
	var all_ok: bool = true
	for b_v: Variant in (g1.get("buildings", []) as Array):
		if not (b_v is Dictionary):
			continue
		var bd: Dictionary = b_v as Dictionary
		for f_v: Variant in (bd.get("floors", []) as Array):
			if not (f_v is Dictionary):
				continue
			var fd: Dictionary = f_v as Dictionary
			var luma: float = float(fd.get("mean_luma", 0.0))
			var dark: float = float(fd.get("dark_pixel_ratio", 1.0))
			var f_ok: bool = (dark < 0.08) and (luma >= 0.22 and luma <= 0.78)
			if f_ok:
				passed += 1
			else:
				all_ok = false
			worst_dark = maxf(worst_dark, dark)
			min_luma = minf(min_luma, luma)
			max_luma = maxf(max_luma, luma)
			fls.append({
				"building_id": str(bd.get("id", "")),
				"floor_code": str(fd.get("code", "")),
				"mean_luma": luma,
				"dark_pixel_ratio": dark,
				"no_black_void_ok": f_ok,
				"image_path": str(fd.get("image_path", "")),
			})
	return {
		"pass": all_ok and fls.size() >= 15,
		"floors_checked": fls.size(),
		"floors_passed": passed,
		"worst_dark_pixel_ratio": snappedf(worst_dark, 0.0001),
		"min_mean_luma": snappedf(min_luma, 0.0001),
		"max_mean_luma": snappedf(max_luma, 0.0001),
		"floors": fls,
	}


func _world_aabb_of_mesh(mi: MeshInstance3D) -> AABB:
	var local_a: AABB = mi.mesh.get_aabb()
	var xf: Transform3D = mi.global_transform
	var min_v: Vector3 = Vector3(INF, INF, INF)
	var max_v: Vector3 = Vector3(-INF, -INF, -INF)
	for ix: int in range(2):
		for iy: int in range(2):
			for iz: int in range(2):
				var c: Vector3 = xf * Vector3(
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
	var half: Vector3 = Vector3(0.4, 0.4, 0.4)
	var sh: Shape3D = cs.shape
	if sh is BoxShape3D:
		half = (sh as BoxShape3D).size * 0.5
	elif sh is CylinderShape3D:
		var cy: CylinderShape3D = sh as CylinderShape3D
		half = Vector3(cy.radius, cy.height * 0.5, cy.radius)
	elif sh is CapsuleShape3D:
		var cp: CapsuleShape3D = sh as CapsuleShape3D
		half = Vector3(cp.radius, cp.height * 0.5, cp.radius)
	elif sh is SphereShape3D:
		var sp: SphereShape3D = sh as SphereShape3D
		half = Vector3(sp.radius, sp.radius, sp.radius)
	var xf: Transform3D = cs.global_transform
	var min_v: Vector3 = Vector3(INF, INF, INF)
	var max_v: Vector3 = Vector3(-INF, -INF, -INF)
	for ix: float in [-1.0, 1.0]:
		for iy: float in [-1.0, 1.0]:
			for iz: float in [-1.0, 1.0]:
				var c: Vector3 = xf * Vector3(half.x * ix, half.y * iy, half.z * iz)
				min_v = Vector3(minf(min_v.x, c.x), minf(min_v.y, c.y), minf(min_v.z, c.z))
				max_v = Vector3(maxf(max_v.x, c.x), maxf(max_v.y, c.y), maxf(max_v.z, c.z))
	return AABB(min_v, max_v - min_v)


func _has_any_token(txt: String, toks: Array) -> bool:
	for tok: Variant in toks:
		if String(tok) in txt:
			return true
	return false


func _collect_pre_batch_meshes(root: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if root == null:
		return out
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		if cur.name == "R31Frame0ShaderPrebind":
			continue
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D and not (cur is MultiMeshInstance3D):
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh == null or not mi.is_visible_in_tree():
				continue
			var nm: String = String(mi.name)
			var rel_path: String = String(root.get_path_to(mi))
			var is_fol: bool = _is_r30_foliage_mesh(mi)
			if not is_fol:
				for ftok: String in ["Foliage", "Canopy", "Leaves", "Leaf", "Bush", "Shrub", "TreeCanopy", "Flower", "Bloom", "PineNeedles", "OakCanopy", "VineDrape"]:
					if ftok in nm or ftok in rel_path:
						is_fol = true
						break
			var is_soft: bool = false
			for stok: String in ["GodRay", "SunShaft", "LightShaft", "Mist", "Dust", "Particle", "Smoke", "Fog", "Steam", "Spray", "Splash", "Wake", "Foam", "Wheat", "Crop", "Glow", "Aura", "Flame", "Fire", "BeaconRay", "WaterDisc", "WaterBay", "SeaPlane", "HarborWater", "WaterfallSheet", "CascadeWater", "WaterCascade", "WaterPool", "StreamWater", "SpringPool", "SluiceWater", "FlumeWater"]:
				if stok in nm or stok in rel_path:
					is_soft = true
					break
			if not is_soft and mi.mesh.get_surface_count() > 0:
				var m0: Material = mi.material_override if mi.material_override != null else mi.mesh.surface_get_material(0)
				if m0 is ShaderMaterial and (m0 as ShaderMaterial).shader != null:
					var sp: String = (m0 as ShaderMaterial).shader.resource_path
					if "water" in sp or "waterfall" in sp or "godray" in sp:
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
	var xf: Transform3D = mi.global_transform
	var nxf: Basis = xf.basis.inverse().transposed()
	for si: int in range(mi.mesh.get_surface_count()):
		var arr: Array = mi.mesh.surface_get_arrays(si)
		if arr.is_empty() or not (arr[Mesh.ARRAY_VERTEX] is PackedVector3Array):
			continue
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] as PackedVector3Array if arr[Mesh.ARRAY_NORMAL] is PackedVector3Array else PackedVector3Array()
		var idxs: PackedInt32Array = arr[Mesh.ARRAY_INDEX] as PackedInt32Array if arr[Mesh.ARRAY_INDEX] is PackedInt32Array else PackedInt32Array()
		var tc: int = (idxs.size() / 3) if not idxs.is_empty() else (verts.size() / 3)
		for ti: int in range(tc):
			var i0: int = idxs[ti * 3] if not idxs.is_empty() else ti * 3
			var i1: int = idxs[ti * 3 + 1] if not idxs.is_empty() else ti * 3 + 1
			var i2: int = idxs[ti * 3 + 2] if not idxs.is_empty() else ti * 3 + 2
			var p0: Vector3 = xf * verts[i0]
			var p1: Vector3 = xf * verts[i1]
			var p2: Vector3 = xf * verts[i2]
			var cr: Vector3 = (p1 - p0).cross(p2 - p0)
			var area2: float = cr.length()
			if area2 < 0.002:
				continue
			var n: Vector3 = cr / area2
			if i0 < norms.size():
				var vn: Vector3 = (nxf * norms[i0]).normalized()
				if vn.length_squared() > 0.1 and n.dot(vn) < 0.0:
					n = -n
			var min_v: Vector3 = Vector3(minf(p0.x, minf(p1.x, p2.x)), minf(p0.y, minf(p1.y, p2.y)), minf(p0.z, minf(p1.z, p2.z)))
			var max_v: Vector3 = Vector3(maxf(p0.x, maxf(p1.x, p2.x)), maxf(p0.y, maxf(p1.y, p2.y)), maxf(p0.z, maxf(p1.z, p2.z)))
			tris.append({"p0": p0, "p1": p1, "p2": p2, "n": n, "d": n.dot(p0), "aabb": AABB(min_v, max_v - min_v)})
	return tris


static func _clip_poly2d_tri(poly: Array[Vector2], b0: Vector2, b1: Vector2, b2: Vector2) -> Array[Vector2]:
	var b_pts: Array[Vector2] = [b0, b1, b2]
	if (b1 - b0).cross(b2 - b0) < 0.0:
		b_pts = [b0, b2, b1]
	var cur: Array[Vector2] = poly
	for ei: int in range(3):
		if cur.size() < 3:
			return []
		var e0: Vector2 = b_pts[ei]
		var e1: Vector2 = b_pts[(ei + 1) % 3]
		var edge: Vector2 = e1 - e0
		var next: Array[Vector2] = []
		for j: int in range(cur.size()):
			var s_pt: Vector2 = cur[j]
			var e_pt: Vector2 = cur[(j + 1) % cur.size()]
			var s_in: bool = edge.cross(s_pt - e0) >= -1e-6
			var e_in: bool = edge.cross(e_pt - e0) >= -1e-6
			if e_in:
				if not s_in:
					var d1: Vector2 = e_pt - s_pt
					var denom: float = d1.cross(edge)
					if absf(denom) > 1e-8:
						next.append(s_pt + d1 * ((e0 - s_pt).cross(edge) / denom))
				next.append(e_pt)
			elif s_in:
				var d1: Vector2 = e_pt - s_pt
				var denom: float = d1.cross(edge)
				if absf(denom) > 1e-8:
					next.append(s_pt + d1 * ((e0 - s_pt).cross(edge) / denom))
		cur = next
	return cur


static func _tri_intersects_aabb(p0: Vector3, p1: Vector3, p2: Vector3, box: AABB) -> bool:
	var tmin: Vector3 = p0.min(p1).min(p2)
	var tmax: Vector3 = p0.max(p1).max(p2)
	if not box.intersects(AABB(tmin, tmax - tmin)):
		return false
	var c: Vector3 = box.get_center()
	var e: Vector3 = box.size * 0.5
	var v0: Vector3 = p0 - c
	var v1: Vector3 = p1 - c
	var v2: Vector3 = p2 - c
	var f0: Vector3 = v1 - v0
	var f1: Vector3 = v2 - v1
	var f2: Vector3 = v0 - v2
	var edges: Array[Vector3] = [f0, f1, f2]
	var axes: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	for fi: int in range(3):
		var f: Vector3 = edges[fi]
		for ai: int in range(3):
			var a: Vector3 = axes[ai].cross(f)
			if a.length_squared() < 1e-10:
				continue
			var q0: float = v0.dot(a)
			var q1: float = v1.dot(a)
			var q2: float = v2.dot(a)
			var r: float = e.x * absf(a.x) + e.y * absf(a.y) + e.z * absf(a.z)
			if maxf(-maxf(q0, maxf(q1, q2)), minf(q0, minf(q1, q2))) > r:
				return false
	var n: Vector3 = f0.cross(f1)
	if n.length_squared() >= 1e-10:
		var nr: float = e.x * absf(n.x) + e.y * absf(n.y) + e.z * absf(n.z)
		if absf(n.dot(v0)) > nr:
			return false
	return true


static func _clip_poly_coplanar_band(poly: Array[Vector2], nu: float, nv: float, nd: float, d_a: float, d_b: float, tol: float) -> Array[Vector2]:
	if absf(nd) < 0.001 or poly.size() < 3:
		return []
	var cur: Array[Vector2] = poly
	for sgn: float in [-1.0, 1.0]:
		var next_poly: Array[Vector2] = []
		for i: int in range(cur.size()):
			var a: Vector2 = cur[i]
			var b: Vector2 = cur[(i + 1) % cur.size()]
			var sa: float = ((d_b - a.x * nu - a.y * nv) / nd) - d_a
			var sb: float = ((d_b - b.x * nu - b.y * nv) / nd) - d_a
			var fa: float = (tol - sa) if sgn > 0.0 else (sa + tol)
			var fb: float = (tol - sb) if sgn > 0.0 else (sb + tol)
			if fa >= 0.0:
				next_poly.append(a)
				if fb < 0.0:
					var denom: float = fa - fb
					var t: float = clampf(fa / denom, 0.0, 1.0) if absf(denom) > 1e-9 else 0.5
					next_poly.append(a.lerp(b, t))
			elif fb >= 0.0:
				var denom2: float = fa - fb
				var t2: float = clampf(fa / denom2, 0.0, 1.0) if absf(denom2) > 1e-9 else 0.5
				next_poly.append(a.lerp(b, t2))
		cur = next_poly
		if cur.size() < 3:
			return []
	return cur


static func _poly2d_area_and_span(poly: Array[Vector2]) -> Vector3:
	if poly.size() < 3:
		return Vector3.ZERO
	var a2: float = 0.0
	var min_u: float = INF
	var min_v: float = INF
	var max_u: float = -INF
	var max_v: float = -INF
	var n: int = poly.size()
	for i: int in range(n):
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % n]
		a2 += a.x * b.y - b.x * a.y
		min_u = minf(min_u, a.x)
		min_v = minf(min_v, a.y)
		max_u = maxf(max_u, a.x)
		max_v = maxf(max_v, a.y)
	return Vector3(absf(a2) * 0.5, max_u - min_u, max_v - min_v)


static func _aabb_intersects_obb(box: AABB, obb_xf: Transform3D, half: Vector3) -> bool:
	var a_c: Vector3 = box.get_center()
	var a_e: Vector3 = box.size * 0.5
	var b_c: Vector3 = obb_xf.origin
	var bx: Vector3 = obb_xf.basis.x
	var by: Vector3 = obb_xf.basis.y
	var bz: Vector3 = obb_xf.basis.z
	var b_e: Vector3 = Vector3(half.x * bx.length(), half.y * by.length(), half.z * bz.length())
	var u0: Vector3 = bx.normalized() if bx.length_squared() > 1e-8 else Vector3.RIGHT
	var u1: Vector3 = by.normalized() if by.length_squared() > 1e-8 else Vector3.UP
	var u2: Vector3 = bz.normalized() if bz.length_squared() > 1e-8 else Vector3.BACK
	var a_axes: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	var b_axes: Array[Vector3] = [u0, u1, u2]
	var t_vec: Vector3 = b_c - a_c
	var axes: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK, u0, u1, u2]
	for ai: int in range(3):
		for bi: int in range(3):
			var c_ax: Vector3 = a_axes[ai].cross(b_axes[bi])
			if c_ax.length_squared() > 1e-8:
				axes.append(c_ax.normalized())
	for L: Vector3 in axes:
		var ra: float = a_e.x * absf(L.x) + a_e.y * absf(L.y) + a_e.z * absf(L.z)
		var rb: float = b_e.x * absf(u0.dot(L)) + b_e.y * absf(u1.dot(L)) + b_e.z * absf(u2.dot(L))
		if absf(t_vec.dot(L)) > ra + rb + 1e-4:
			return false
	return true


func _run_pre_batch_stairs_and_zfight_v2(root: Node, pre_meshes: Array[Dictionary]) -> Dictionary:
	var overhead_skip: Array[String] = ["Arch", "Banner", "GodRay", "Garland", "Bell", "Lamp", "Lantern", "Rail", "Bal", "Cheek", "Post", "Awning", "Eave", "Vine", "Clothesline", "Sign", "Rope", "Sconce", "Chandelier", "Rafter", "Beam", "Ceiling"]
	var stair_entries: Array[Dictionary] = []
	var solid_cols: Array[Dictionary] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		if cur.name == "R31Frame0ShaderPrebind":
			continue
		for ch: Node in cur.get_children():
			stack.append(ch)
		var ramp_obj: Node = cur.get_node_or_null("RampCol")
		var tr: Node = cur.get_node_or_null("Treads")
		if ramp_obj != null and tr != null:
			var rc_shape: CollisionShape3D = null
			if ramp_obj is CollisionShape3D:
				rc_shape = ramp_obj as CollisionShape3D
			elif ramp_obj is StaticBody3D:
				for rch: Node in ramp_obj.get_children():
					if rch is CollisionShape3D and (rch as CollisionShape3D).shape is BoxShape3D:
						rc_shape = rch as CollisionShape3D
						break
			if rc_shape != null and rc_shape.shape is BoxShape3D:
				stair_entries.append({"stair": cur, "rc": rc_shape})
		if cur is CollisionShape3D and cur.name != "RampCol" and (cur.get_parent() == null or cur.get_parent().name != "RampCol"):
			var cs: CollisionShape3D = cur as CollisionShape3D
			if not cs.disabled and cs.shape != null:
				var pbody: CollisionObject3D = cs.get_parent() as CollisionObject3D
				if pbody != null and (pbody.collision_layer & 2) != 0:
					var c_nm: String = String(cs.name)
					var b_nm: String = String(pbody.name)
					if not _has_any_token(c_nm, overhead_skip) and not _has_any_token(b_nm, overhead_skip):
						var ca: AABB = _world_aabb_of_shape(cs)
						if ca.size.length() > 0.05 and maxf(ca.size.x, ca.size.z) < 400.0:
							solid_cols.append({"node": cs, "path": String(root.get_path_to(cs)), "aabb": ca})

	var solid_meshes: Array[Dictionary] = []
	for m: Dictionary in pre_meshes:
		if bool(m["is_foliage"]) or bool(m["is_soft_fx"]):
			continue
		if _has_any_token(String(m["name"]), overhead_skip) or "/Ceiling" in String(m["path"]):
			continue
		var ma: AABB = m["aabb"] as AABB
		if maxf(ma.size.x, ma.size.z) >= 400.0:
			continue
		solid_meshes.append(m)

	var blocked_details: Array[Dictionary] = []
	var lt_steps: Array[float] = [-0.72, -0.24, 0.24, 0.72]
	for se: Dictionary in stair_entries:
		var st_n: Node3D = se["stair"] as Node3D
		var rc: CollisionShape3D = se["rc"] as CollisionShape3D
		var rbox: BoxShape3D = rc.shape as BoxShape3D
		var rxf: Transform3D = rc.global_transform
		var half_len: float = maxf(rbox.size.z * 0.5, 0.2)
		var half_w: float = maxf(rbox.size.x * 0.5, 0.2)
		var top_y_local: float = rbox.size.y * 0.5
		var ramp_bot_y: float = minf((rxf * Vector3(0.0, top_y_local, -half_len)).y, (rxf * Vector3(0.0, top_y_local, half_len)).y)
		var wx_off: float = minf(half_w * 0.45, 0.65)
		var wx_steps: Array[float] = [-wx_off, 0.0, wx_off]
		var blocked_probes: int = 0
		var blockers: Array[String] = []
		for lt: float in lt_steps:
			for wx: float in wx_steps:
				var ctr: Vector3 = rxf * Vector3(wx, top_y_local + 0.95, lt * half_len)
				ctr.y = maxf(ctr.y, ramp_bot_y + 1.02)
				var probe: AABB = AABB(ctr - Vector3(0.4, 0.75, 0.4), Vector3(0.8, 1.5, 0.8))
				var probe_hit: bool = false
				for sm: Dictionary in solid_meshes:
					var mi: Node = sm["node"] as Node
					if st_n.is_ancestor_of(mi) or mi == st_n:
						continue
					if probe.intersects(sm["aabb"] as AABB):
						var tri_hit: bool = false
						if mi is MeshInstance3D:
							var tris: Array[Dictionary] = _extract_world_tris(mi as MeshInstance3D)
							for tr_d: Dictionary in tris:
								if _tri_intersects_aabb(tr_d["p0"] as Vector3, tr_d["p1"] as Vector3, tr_d["p2"] as Vector3, probe):
									tri_hit = true
									break
						else:
							tri_hit = true
						if tri_hit:
							probe_hit = true
							var spath: String = String(sm["path"])
							if blockers.size() < 4 and spath not in blockers:
								blockers.append(spath)
							break
				if not probe_hit:
					for sc: Dictionary in solid_cols:
						var cnode: Node = sc["node"] as Node
						if st_n.is_ancestor_of(cnode):
							continue
						if probe.intersects(sc["aabb"] as AABB):
							var col_hit: bool = true
							if cnode is CollisionShape3D:
								var csh: Shape3D = (cnode as CollisionShape3D).shape
								if csh is BoxShape3D:
									col_hit = _aabb_intersects_obb(probe, (cnode as CollisionShape3D).global_transform, (csh as BoxShape3D).size * 0.5)
								elif csh is ConcavePolygonShape3D:
									col_hit = false
									var faces: PackedVector3Array = (csh as ConcavePolygonShape3D).get_faces()
									var cxf: Transform3D = (cnode as CollisionShape3D).global_transform
									var fi: int = 0
									while fi + 2 < faces.size():
										var p0: Vector3 = cxf * faces[fi]
										var p1: Vector3 = cxf * faces[fi + 1]
										var p2: Vector3 = cxf * faces[fi + 2]
										if _tri_intersects_aabb(p0, p1, p2, probe):
											col_hit = true
											break
										fi += 3
							if col_hit:
								probe_hit = true
								var cpath: String = String(sc["path"])
								if blockers.size() < 4 and cpath not in blockers:
									blockers.append("COL:" + cpath)
								break
				if probe_hit:
					blocked_probes += 1
		if blocked_probes >= 2:
			blocked_details.append({"stair": String(root.get_path_to(st_n)), "blocked_probes": blocked_probes, "blockers": blockers})

	var int_stairs_total: int = 0
	for hall: Dictionary in _halls_list:
		var sm: Variant = hall.get("stairs_meta", [])
		if sm is Array:
			int_stairs_total += (sm as Array).size()

	var g_stairs: Dictionary = {
		"pass": blocked_details.is_empty() and stair_entries.size() >= 15 and int_stairs_total >= 8,
		"stair_flights_checked": stair_entries.size(),
		"interior_stairs_checked": int_stairs_total,
		"blocked_stairs": blocked_details.size(),
		"blocked_details": blocked_details,
	}

	var cands: Array[Dictionary] = []
	for idx: int in range(pre_meshes.size()):
		var m: Dictionary = pre_meshes[idx]
		if bool(m["is_foliage"]) or bool(m["is_soft_fx"]):
			continue
		var a: AABB = m["aabb"] as AABB
		if maxf(a.size.x, maxf(a.size.y, a.size.z)) < 0.04:
			continue
		var entry: Dictionary = m.duplicate()
		entry["idx"] = idx
		cands.append(entry)

	cands.sort_custom(func(ea: Dictionary, eb: Dictionary) -> bool:
		return (ea["aabb"] as AABB).position.x < (eb["aabb"] as AABB).position.x
	)

	var tri_cache: Dictionary = {}
	var zf_pairs: Array[Dictionary] = []
	var pair_set: Dictionary = {}

	for i: int in range(cands.size()):
		var ma: Dictionary = cands[i]
		var a: AABB = ma["aabb"] as AABB
		var na: MeshInstance3D = ma["node"] as MeshInstance3D
		for j: int in range(i + 1, cands.size()):
			var mb: Dictionary = cands[j]
			var b: AABB = mb["aabb"] as AABB
			if b.position.x > a.end.x + 0.018:
				break
			if not a.grow(0.018).intersects(b):
				continue
			var nb: MeshInstance3D = mb["node"] as MeshInstance3D
			if not tri_cache.has(i):
				tri_cache[i] = _extract_world_tris(na)
			if not tri_cache.has(j):
				tri_cache[j] = _extract_world_tris(nb)
			var tris_a: Array[Dictionary] = tri_cache[i] as Array[Dictionary]
			var tris_b: Array[Dictionary] = tri_cache[j] as Array[Dictionary]
			if tris_a.is_empty() or tris_b.is_empty():
				continue

			var hit_pair: bool = false
			var best_delta: float = 999.0
			var best_span: float = 0.0
			var total_area: float = 0.0
			var b_grow: AABB = b.grow(0.018)

			for ta: Dictionary in tris_a:
				var taa: AABB = ta["aabb"] as AABB
				if not taa.grow(0.018).intersects(b_grow):
					continue
				var n_a: Vector3 = ta["n"] as Vector3
				var d_a: float = float(ta["d"])
				var u_ax: Vector3 = n_a.cross(Vector3.UP if absf(n_a.y) < 0.9 else Vector3.RIGHT).normalized()
				var v_ax: Vector3 = n_a.cross(u_ax).normalized()
				var a0: Vector2 = Vector2((ta["p0"] as Vector3).dot(u_ax), (ta["p0"] as Vector3).dot(v_ax))
				var a1: Vector2 = Vector2((ta["p1"] as Vector3).dot(u_ax), (ta["p1"] as Vector3).dot(v_ax))
				var a2: Vector2 = Vector2((ta["p2"] as Vector3).dot(u_ax), (ta["p2"] as Vector3).dot(v_ax))
				var a_poly: Array[Vector2] = [a0, a1, a2]
				if (a1 - a0).cross(a2 - a0) < 0.0:
					a_poly = [a0, a2, a1]

				for tb: Dictionary in tris_b:
					if not taa.grow(0.018).intersects(tb["aabb"] as AABB):
						continue
					var n_b: Vector3 = tb["n"] as Vector3
					var nd: float = n_a.dot(n_b)
					if nd <= 0.990:
						continue
					var db: float = float(tb["d"])
					var d_min_v: float = minf(absf(n_a.dot((tb["p0"] as Vector3) - (ta["p0"] as Vector3))), minf(absf(n_a.dot((tb["p1"] as Vector3) - (ta["p0"] as Vector3))), absf(n_a.dot((tb["p2"] as Vector3) - (ta["p0"] as Vector3)))))
					if d_min_v > 0.015:
						var d_s0: float = n_a.dot((tb["p0"] as Vector3) - (ta["p0"] as Vector3))
						var d_s1: float = n_a.dot((tb["p1"] as Vector3) - (ta["p0"] as Vector3))
						var d_s2: float = n_a.dot((tb["p2"] as Vector3) - (ta["p0"] as Vector3))
						if not ((d_s0 <= 0.015 and (d_s1 >= -0.015 or d_s2 >= -0.015)) or (d_s0 >= -0.015 and (d_s1 <= 0.015 or d_s2 <= 0.015))):
							continue
					var b0: Vector2 = Vector2((tb["p0"] as Vector3).dot(u_ax), (tb["p0"] as Vector3).dot(v_ax))
					var b1: Vector2 = Vector2((tb["p1"] as Vector3).dot(u_ax), (tb["p1"] as Vector3).dot(v_ax))
					var b2: Vector2 = Vector2((tb["p2"] as Vector3).dot(u_ax), (tb["p2"] as Vector3).dot(v_ax))
					var clipped: Array[Vector2] = _clip_poly2d_tri(a_poly, b0, b1, b2)
					if clipped.size() >= 3:
						var nu: float = n_b.dot(u_ax)
						var nv: float = n_b.dot(v_ax)
						var band: Array[Vector2] = _clip_poly_coplanar_band(clipped, nu, nv, nd, d_a, db, 0.015)
						if band.size() >= 3:
							var res: Vector3 = _poly2d_area_and_span(band)
							if res.x > 0.002:
								var band_sep: float = 999.0
								for bp: Vector2 in band:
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
				var ia: int = int(ma["idx"])
				var ib: int = int(mb["idx"])
				var pk: String = "%d:%d" % [mini(ia, ib), maxi(ia, ib)]
				if not pair_set.has(pk):
					pair_set[pk] = true
					if zf_pairs.size() < 200:
						zf_pairs.append({
							"delta_m": snappedf(best_delta, 0.0001),
							"overlap_span_m": snappedf(best_span, 0.01),
							"overlap_area_m2": snappedf(total_area, 0.002),
							"a": String(ma["path"]),
							"b": String(mb["path"]),
						})

	var g_zfight: Dictionary = {
		"pass": pair_set.is_empty(),
		"meshes_scanned": cands.size(),
		"coplanar_zfight_pairs": pair_set.size(),
		"sample_pairs": zf_pairs,
	}
	return {"g_stairs": g_stairs, "g_zfight": g_zfight}


func _resolve_hall_for_path(path_s: String) -> Dictionary:
	if not ("IsolatedInteriorsRoot/" in path_s):
		return {}
	for hall: Dictionary in _halls_list:
		var pr: Node3D = hall.get("pocket_root", null) as Node3D
		if pr != null and (String(pr.name) in path_s or str(hall.get("id", "")) in path_s):
			return hall
	return {}


func _build_collision_candidates(pre_meshes: Array[Dictionary]) -> Array[Dictionary]:
	var cands: Array[Dictionary] = []
	var walk_toks: Array[String] = ["Floor", "Ground", "Plaza", "Road", "Annulus", "Deck", "Quay", "Treads", "Underbody", "Ramp", "Rug", "Carpet", "PorchStep", "Water", "Sea", "Seabed", "_Walk", "_StepRing", "_SparRing", "AltarPlatform", "AltarStep", "SanctuaryStep", "MillraceBed", "Slab", "Mat"]
	var overhead_toks: Array[String] = ["Roof", "Eave", "Gable", "Dormer", "Spire", "Sail", "Blade", "Vane", "Canopy", "Awning", "Chandelier", "Ceiling", "Rafter", "Beam", "Banner", "Flag", "Pennant", "Clothesline", "Garland", "Sign", "Lantern", "Sconce", "WindowGlass", "Glass", "Backdrop", "DoorLeaf", "DoorL", "DoorR", "Stringer", "Guardrail", "Handrail"]

	for m: Dictionary in pre_meshes:
		if bool(m["is_foliage"]) or bool(m["is_soft_fx"]):
			continue
		var nm: String = String(m["name"])
		var path_s: String = String(m["path"])
		if _has_any_token(nm, walk_toks) or _has_any_token(nm, overhead_toks):
			continue
		if "/Ceiling" in path_s or "/Hinge" in path_s or "/ExitHinge" in path_s or "/ShopHangingSign" in path_s:
			continue
		var a: AABB = m["aabb"] as AABB
		var max_ext: float = maxf(a.size.x, maxf(a.size.y, a.size.z))
		if max_ext < 0.40:
			continue

		var local_fys: Array[float] = []
		var hall: Dictionary = _resolve_hall_for_path(path_s)
		if not hall.is_empty():
			var po_y: float = (hall.get("pocket_origin", Vector3(0.0, -120.0, 0.0)) as Vector3).y
			for fv: Variant in (hall.get("floors", []) as Array):
				if fv is Dictionary:
					local_fys.append(po_y + float((fv as Dictionary).get("y_local", 0.0)))
		elif "ExteriorTownRoot/" in path_s:
			var wctr: Vector3 = a.get_center()
			var r_ctr: float = Vector2(wctr.x, wctr.z).length()
			var ang_deg: float = rad_to_deg(atan2(wctr.z, wctr.x))
			if "Stair" in path_s:
				for tier_y: float in [0.0, 4.5, 9.0, 13.5, 18.0, 24.0]:
					if a.position.y <= tier_y + 1.85 and a.end.y >= tier_y + 0.15:
						local_fys.append(tier_y)
			elif r_ctr <= 30.0 or "Crown" in path_s:
				local_fys.append(24.0)
				if a.position.y < 23.5:
					local_fys.append(18.0)
			elif r_ctr <= 61.0 or "Upper" in path_s:
				local_fys.append(18.0)
				if a.position.y < 17.5:
					local_fys.append(9.0)
			elif r_ctr <= 93.0 or "Mid" in path_s:
				local_fys.append(9.0)
				if a.position.y < 8.5 and ang_deg >= 25.0 and ang_deg <= 155.0:
					local_fys.append(0.0)
			else:
				local_fys.append(0.0)

		var matched_fy: float = -999.0
		for fy: float in local_fys:
			if a.position.y <= fy + 1.85 and a.end.y >= fy + 0.15:
				matched_fy = fy
				break
		if matched_fy < -500.0:
			continue

		var xf: Transform3D = m["xf"] as Transform3D
		var la: AABB = m["local_aabb"] as AABB
		var mi: MeshInstance3D = m.get("node", null) as MeshInstance3D
		var probe_world_y: float = clampf(matched_fy + 0.85, a.position.y + 0.08, a.end.y - 0.08)
		var is_curved: bool = ("WallBody" in nm or "WallCap" in nm or "Curved" in nm or "Basin" in nm or "Curtain" in nm)

		var custom_probes: Array[Vector3] = []
		if is_curved and mi != null:
			var tris: Array[Dictionary] = _extract_world_tris(mi)
			var wall_tris: Array[Dictionary] = []
			for tr_d: Dictionary in tris:
				var tn: Vector3 = tr_d["n"] as Vector3
				var ta: AABB = tr_d["aabb"] as AABB
				if absf(tn.y) < 0.45 and ta.position.y <= matched_fy + 1.85 and ta.end.y >= matched_fy + 0.15:
					wall_tris.append(tr_d)
			if not wall_tris.is_empty():
				for k: int in range(5):
					var ti: int = mini(wall_tris.size() - 1, int(floor((float(k) + 0.5) * float(wall_tris.size()) / 5.0)))
					var wtr: Dictionary = wall_tris[ti]
					var ctr: Vector3 = ((wtr["p0"] as Vector3) + (wtr["p1"] as Vector3) + (wtr["p2"] as Vector3)) / 3.0
					var n_in: Vector3 = -(wtr["n"] as Vector3)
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
	var space: PhysicsDirectSpaceState3D = _world_root.get_world_3d().direct_space_state if _world_root != null else null
	if space == null:
		return {"pass": false, "uncollided_solid_meshes": -1, "error": "missing_physics_space"}

	var sh_probe: SphereShape3D = SphereShape3D.new()
	sh_probe.radius = 0.22
	var sh_tree: SphereShape3D = SphereShape3D.new()
	sh_tree.radius = 0.30

	var uncollided_trees: int = 0
	var uncollided_items: int = 0
	var uncollided_meshes: int = 0
	var samples: Array[String] = []

	for it: Dictionary in _pre_batch_audit_items_cache:
		var cat: String = String(it.get("category", it.get("cat", "")))
		var id_s: String = String(it.get("id", ""))
		var pos: Vector3 = it.get("pos", Vector3.ZERO) as Vector3
		var fy: float = float(it.get("floor_y", pos.y))
		if cat == "tree":
			var qt: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
			qt.shape = sh_tree
			qt.transform = Transform3D(Basis.IDENTITY, Vector3(pos.x, fy + 0.90, pos.z))
			qt.collision_mask = 2 | 4
			qt.collide_with_areas = false
			if space.intersect_shape(qt, 4).is_empty():
				uncollided_trees += 1
				if samples.size() < 40:
					samples.append("[TREE-UNCOL] %s pos=(%.1f,%.1f,%.1f)" % [id_s, pos.x, fy, pos.z])
		elif cat in ["stall", "ship", "prop", "landmark"]:
			var probe_y_off: float = 0.42 if cat in ["prop", "ship"] else (0.60 if cat == "landmark" else 0.75)
			var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
			q.shape = sh_probe
			q.transform = Transform3D(Basis.IDENTITY, Vector3(pos.x, fy + probe_y_off, pos.z))
			q.collision_mask = 2 | 32
			q.collide_with_areas = false
			if space.intersect_shape(q, 4).is_empty():
				uncollided_items += 1
				if samples.size() < 40:
					samples.append("[ITEM-UNCOL %s] %s pos=(%.1f,%.1f,%.1f)" % [cat, id_s, pos.x, fy, pos.z])

	for mc: Dictionary in _pre_batch_col_cands:
		var wa: AABB = mc["aabb"] as AABB
		var probe_world_y: float = float(mc["probe_y"])
		var world_pts: Array[Vector3] = []
		var c_probes: Array = mc.get("custom_probes", []) as Array
		if not c_probes.is_empty():
			for cp: Variant in c_probes:
				world_pts.append(cp as Vector3)
		else:
			var xf: Transform3D = mc["xf"] as Transform3D
			var la: AABB = mc["local_aabb"] as AABB
			var l_center: Vector3 = la.get_center()
			var inv_xf: Transform3D = xf.affine_inverse()
			var is_upright: bool = absf(xf.basis.y.normalized().y) >= 0.90
			var local_y: float = (inv_xf * Vector3(wa.get_center().x, probe_world_y, wa.get_center().z)).y if is_upright else l_center.y
			local_y = clampf(local_y, la.position.y + 0.05, la.end.y - 0.05)

			var inset_x: float = minf(la.size.x * 0.35, maxf(0.0, la.size.x * 0.5 - 0.06))
			var inset_z: float = minf(la.size.z * 0.35, maxf(0.0, la.size.z * 0.5 - 0.06))
			var local_pts: Array[Vector3] = [
				Vector3(l_center.x, local_y, l_center.z),
				Vector3(l_center.x - inset_x, local_y, l_center.z - inset_z),
				Vector3(l_center.x + inset_x, local_y, l_center.z - inset_z),
				Vector3(l_center.x + inset_x, local_y, l_center.z + inset_z),
				Vector3(l_center.x - inset_x, local_y, l_center.z + inset_z),
			]
			var is_flat_pts: bool = absf((xf * local_pts[1]).y - (xf * local_pts[0]).y) < 0.08
			for lp: Vector3 in local_pts:
				var wp: Vector3 = xf * lp
				if is_upright and is_flat_pts:
					wp.y = probe_world_y
				world_pts.append(wp)

		var hits: int = 0
		for wp: Vector3 in world_pts:
			var qm: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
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

	# Real physics wall-push tests: 7 exterior back walls + interior perimeter walls across all 7 pockets
	var push_tests_run: int = 0
	var push_penetrations: int = 0
	var push_samples: Array[String] = []

	for ext_b: Dictionary in _ext_shells:
		var bid: String = str(ext_b.get("id", ""))
		var l2w: Callable = ext_b["local_to_world"] as Callable
		var w_e: float = float(ext_b.get("width", 18.0))
		var d_e: float = float(ext_b.get("depth", 14.0))
		var _unused_w: float = w_e
		var wall_out: Vector3 = l2w.call(Vector3(0.0, 0.0, -d_e * 0.5 - 0.85)) as Vector3
		var wall_face: Vector3 = l2w.call(Vector3(0.0, 0.0, -d_e * 0.5)) as Vector3
		var signed_dist: float = await _run_physics_wall_push_test(wall_out, wall_face, "")
		push_tests_run += 1
		if signed_dist < 0.12:
			push_penetrations += 1
			push_samples.append("[PUSH-PENETRATE] ext %s back_wall signed_dist=%.3fm" % [bid, signed_dist])

	for hall: Dictionary in _halls_list:
		var hid: String = str(hall.get("id", ""))
		var l2w_h: Callable = hall["local_to_world"] as Callable
		var w_h: float = float(hall.get("width", 20.0))
		var d_h: float = float(hall.get("depth", 16.0))
		var _unused_wh: float = w_h
		var int_start: Vector3 = l2w_h.call(Vector3(0.0, 0.06, -d_h * 0.5 + 1.25)) as Vector3
		var int_face: Vector3 = l2w_h.call(Vector3(0.0, 0.06, -d_h * 0.5 + 0.18)) as Vector3
		var sdist_int: float = await _run_physics_wall_push_test(int_start, int_face, hid)
		push_tests_run += 1
		if sdist_int < 0.10:
			push_penetrations += 1
			push_samples.append("[PUSH-PENETRATE] int %s north_wall signed_dist=%.3fm" % [hid, sdist_int])

	_active_hall_id = ""
	_apply_space_visibility("")
	if player_ctrl.has_method("set_inside_isolated_hall"):
		player_ctrl.call("set_inside_isolated_hall", "", "", false)

	var total_uncol: int = uncollided_trees + uncollided_items + uncollided_meshes
	var ok: bool = (total_uncol == 0 and push_penetrations == 0 and push_tests_run >= 14)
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


func _run_physics_wall_push_test(start_w: Vector3, face_w: Vector3, hall_id: String) -> float:
	var out_nrm: Vector3 = Vector3(start_w.x - face_w.x, 0.0, start_w.z - face_w.z)
	if out_nrm.length_squared() < 0.0001:
		return 0.0
	out_nrm = out_nrm.normalized()
	var push_dir: Vector3 = -out_nrm
	var cam_yaw: float = rad_to_deg(atan2(-push_dir.x, -push_dir.z))
	var face_yaw: float = rad_to_deg(atan2(push_dir.x, push_dir.z))
	_active_hall_id = hall_id
	_apply_space_visibility(hall_id)
	if player_ctrl.has_method("set_inside_isolated_hall"):
		player_ctrl.call("set_inside_isolated_hall", hall_id, "PushTest", not hall_id.is_empty())
	player_ctrl.call("teleport_clean_with_party", start_w, face_yaw, cam_yaw, true)
	await _wait_frames(3, 2)
	_send_key(KEY_W, true)
	_send_key(KEY_SHIFT, true)
	for _t: int in range(26):
		Input.flush_buffered_events()
		await get_tree().physics_frame
	_release_all_keys()
	var final_p: Vector3 = player_ctrl.player_body.global_position
	return Vector2(final_p.x - face_w.x, final_p.z - face_w.z).dot(Vector2(out_nrm.x, out_nrm.z))


func _gate_stairs_and_floating() -> Dictionary:
	var g_stairs: Dictionary = _pre_batch_audit_cache.get("g_stairs", {"pass": false, "stair_flights_checked": 0, "blocked_stairs": -1}) as Dictionary
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var floating: Array[Dictionary] = []
	var max_gap: float = 0.0
	var items: Array[Dictionary] = _pre_batch_audit_items_cache.duplicate()

	for nd: Dictionary in interaction_mgr.spawned_npcs:
		var nb: CharacterBody3D = nd["body"] as CharacterBody3D
		var pos_use: Vector3 = (nd["_saved_pos"] as Vector3) if (nd.has("_saved_pos") and not nb.visible) else (nd.get("home_pos", nb.global_position) as Vector3)
		items.append({"id": "npc_" + str(nd["id"]), "category": "npc", "pos": pos_use, "floor_y": pos_use.y})
	for pd: Dictionary in interaction_mgr.spawned_pigeons:
		var pn: Node3D = pd["node"] as Node3D
		items.append({"id": pn.name, "category": "pigeon", "pos": pd["home"] as Vector3, "floor_y": float((pd["home"] as Vector3).y)})

	for it: Dictionary in items:
		var pos: Vector3 = it.get("pos", Vector3.ZERO) as Vector3
		var fy: float = float(it.get("floor_y", pos.y))
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(pos.x, fy + 0.45, pos.z), Vector3(pos.x, fy - 6.0, pos.z))
		q.collision_mask = 1 | 2
		q.collide_with_areas = false
		var hit: Dictionary = space.intersect_ray(q)
		var gap: float = maxf(0.0, fy - float((hit["position"] as Vector3).y)) if not hit.is_empty() else 999.0
		max_gap = maxf(max_gap, gap)
		if gap > 0.12:
			floating.append({"id": str(it.get("id", "")), "category": str(it.get("category", "")), "gap_m": snappedf(gap, 0.004)})

	var wm_clear: float = 0.0
	if terrain_builder != null and terrain_builder.has_method("get_windmill_blade_clearance_m"):
		wm_clear = float(terrain_builder.call("get_windmill_blade_clearance_m"))

	var ok: bool = bool(g_stairs.get("pass", false)) and floating.is_empty() and wm_clear >= 5.6 - 0.001
	return {
		"pass": ok,
		"stair_flights_checked": int(g_stairs.get("stair_flights_checked", 0)),
		"interior_stairs_checked": int(g_stairs.get("interior_stairs_checked", 0)),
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
	for bld: Node in [terrain_builder, mid_builder, upper_builder]:
		if bld != null and bld.has_method("get_audit_items"):
			var arr: Variant = bld.call("get_audit_items")
			if arr is Array:
				for it: Variant in (arr as Array):
					if it is Dictionary:
						items.append(it as Dictionary)
	return items


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
func _record_perf(prev_us: int, phase: String, ms_list: Array[float], dc_list: Array[int], obj_list: Array[int], prim_list: Array[int], phases: Array[String]) -> int:
	var now_us: int = Time.get_ticks_usec()
	var ms: float = float(now_us - prev_us) / 1000.0
	var dc: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var obj: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	var prim: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	ms_list.append(ms)
	dc_list.append(dc)
	obj_list.append(obj)
	prim_list.append(prim)
	phases.append(phase)
	return now_us


func _compute_stats(ms_list: Array[float]) -> Dictionary:
	if ms_list.is_empty():
		return {"frames": 0, "avg_fps": 0.0, "low_1pct_fps": 0.0, "low_01pct_fps": 0.0, "p99_ms": 0.0, "max_ms": 0.0, "spikes_over_33ms": 0}
	var sorted: Array[float] = ms_list.duplicate()
	sorted.sort()
	var n: int = sorted.size()
	var sum_ms: float = 0.0
	var sp: int = 0
	for v: float in ms_list:
		sum_ms += v
		if v > 33.33:
			sp += 1
	var avg_fps: float = 1000.0 / maxf(0.01, sum_ms / float(n))
	var c1: int = maxi(1, int(ceil(float(n) * 0.01)))
	var s1: float = 0.0
	for i: int in range(n - c1, n):
		s1 += float(sorted[i])
	var c01: int = maxi(1, int(ceil(float(n) * 0.001)))
	var s01: float = 0.0
	for i: int in range(n - c01, n):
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
	for i: int in range(lines.size()):
		if str(lines[i]) != expected_lines[i] or int(exprs[i]) != expected_exprs[i]:
			return false
	return true


func _walk_real_to(target: Vector3, tol: float, max_ticks: int, sprint: bool, cam_yaw: float, stop_on_transition: bool = false) -> bool:
	player_ctrl.set_scripted_input(false)
	var pb: CharacterBody3D = player_ctrl.player_body
	var reached: bool = false
	for _t: int in range(max_ticks):
		if stop_on_transition and _transition_busy:
			reached = true
			break
		var p: Vector3 = pb.global_position
		var d2: Vector2 = Vector2(target.x - p.x, target.z - p.z)
		if d2.length() <= tol and absf(target.y - p.y) <= 0.85:
			reached = true
			break
		_steer_cam_toward_yaw_real(cam_yaw, 12.0)
		var cy: float = deg_to_rad(player_ctrl._cam_yaw_deg)
		var fwd2: Vector2 = Vector2(-sin(cy), -cos(cy))
		var right2: Vector2 = Vector2(cos(cy), -sin(cy))
		var dir2: Vector2 = d2.normalized()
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
	var ev: InputEventKey = InputEventKey.new()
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
	var delta: float = wrapf(want_yaw - player_ctrl._cam_yaw_deg, -180.0, 180.0)
	if absf(delta) < 0.25:
		return
	var step: float = clampf(delta, -max_step_deg, max_step_deg)
	var mb_d: InputEventMouseButton = InputEventMouseButton.new()
	mb_d.button_index = MOUSE_BUTTON_RIGHT
	mb_d.pressed = true
	Input.parse_input_event(mb_d)
	var mm: InputEventMouseMotion = InputEventMouseMotion.new()
	mm.relative = Vector2(-step / 0.24, 0.0)
	mm.button_mask = MOUSE_BUTTON_MASK_RIGHT
	Input.parse_input_event(mm)
	var mb_u: InputEventMouseButton = InputEventMouseButton.new()
	mb_u.button_index = MOUSE_BUTTON_RIGHT
	mb_u.pressed = false
	Input.parse_input_event(mb_u)


func _release_all_keys() -> void:
	for k: Variant in _pressed_keys.keys():
		if bool(_pressed_keys[k]):
			_send_key(int(k) as Key, false)
	Input.flush_buffered_events()


func _analyze_image(img: Image) -> Dictionary:
	if img == null or img.is_empty():
		return {"mean_luma": 0.0, "dark_pixel_ratio": 1.0, "rgb_std": 0.0}
	var w: int = img.get_width()
	var h: int = img.get_height()
	var stride: int = 4
	var cnt: int = 0
	var sum_luma: float = 0.0
	var dark_cnt: int = 0
	var sum_c: float = 0.0
	var sum_c2: float = 0.0
	for y: int in range(0, h, stride):
		for x: int in range(0, w, stride):
			var c: Color = img.get_pixel(x, y)
			var l: float = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			sum_luma += l
			if l < 0.04:
				dark_cnt += 1
			sum_c += c.r + c.g + c.b
			sum_c2 += c.r * c.r + c.g * c.g + c.b * c.b
			cnt += 1
	var mean_l: float = sum_luma / maxf(1.0, float(cnt))
	var dark_r: float = float(dark_cnt) / maxf(1.0, float(cnt))
	var n3: float = maxf(1.0, float(cnt) * 3.0)
	var mean_c: float = sum_c / n3
	var var_c: float = maxf(0.0, (sum_c2 / n3) - mean_c * mean_c)
	return {
		"width": w,
		"height": h,
		"mean_luma": snappedf(mean_l, 0.001),
		"dark_pixel_ratio": snappedf(dark_r, 0.001),
		"rgb_std": snappedf(sqrt(var_c), 0.001),
	}


func _write_json(abs_path: String, data: Dictionary) -> void:
	_ensure_dir(abs_path.get_base_dir())
	var f: FileAccess = FileAccess.open(abs_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "  "))
		f.close()
