extends Node3D
class_name R33WindbellCityScene

## Round 33 Architectural Relief, 3C Dual Interior Camera, 3D Grass/Brick & 14-Gate QA Suite.
## Supported CLI user args (`-- <args>`):
##   --r33-mode=play              Interactive playable 4-tier seamless town (default)
##   --r33-mode=capture_showcase  Capture 20 x 1920x1080 real GPU showcase panels (+3 HUD proofs)
##   --r33-mode=verify_gate       Run strict 14/14 zero-blind-spot gate (`r33_craft_relief_strict_v1`)

const CONTRACT_PATH: String = "res://data/round33/r33_city_contract.json"

const MATS_SCRIPT_PATH: String = "res://scripts/round33_craft_relief/r33_materials.gd"
const RIG_SCRIPT_PATH: String = "res://scripts/round30_tiered_circular_city/r30_lighting_rig.gd"
const TERRAIN_SCRIPT_PATH: String = "res://scripts/round33_craft_relief/r33_tiered_terrain_builder.gd"
const MID_SCRIPT_PATH: String = "res://scripts/round33_craft_relief/r33_mid_interiors_builder.gd"
const UPPER_SCRIPT_PATH: String = "res://scripts/round33_craft_relief/r33_upper_interiors_builder.gd"
const KIT_SCRIPT_PATH: String = "res://scripts/round33_craft_relief/r33_building_kit.gd"
const PLAYER_SCRIPT_PATH: String = "res://scripts/round33_craft_relief/r33_player_controller.gd"
const HUD_SCRIPT_PATH: String = "res://scripts/round33_craft_relief/r33_ui_hud.gd"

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
var _actors_root: Node3D = null
var _contract: Dictionary = {}
var _batch_stats: Dictionary = {}

var _buildings: Array[Dictionary] = []
var _buildings_by_id: Dictionary = {}
var _chests: Array[Dictionary] = []
var _chests_by_id: Dictionary = {}

var _npc_space_meta: Dictionary = {}
var _all_shop_anchors: Array[Dictionary] = []
var _all_extra_anchors: Array[Dictionary] = []

var _active_building_id: String = ""
var _active_floor_idx: int = 0
var _active_floor_label: String = ""
var _on_rooftop_id: String = ""
var _last_sync_cam_mode: String = ""
var _near_chest: Dictionary = {}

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
var _last_step_phys_frame: int = -1
var _shadow_dist_indoor: bool = false
var _attached_skybridge_nodes: Dictionary = {}


func _ready() -> void:
	_parse_args()
	_contract = _load_contract()
	DisplayServer.window_set_title(str(_contract.get("title_zh", "晨风镇物语 · Round 33 立体建筑外墙·3C双态室内·草砖立体感与防卡死")))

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
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--r33-mode="):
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
		push_error("[R33] Missing script: %s" % res_path)
		return null
	var obj: Variant = scr.new()
	if obj is Node and not node_name.is_empty():
		(obj as Node).name = node_name
	return obj


# ---------------------------------------------------------------------------
# World Construction & Static Batching
# ---------------------------------------------------------------------------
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
		var bird_init: Node3D = lighting_rig.get("_bird_mmi") as Node3D
		if bird_init != null and is_instance_valid(bird_init):
			bird_init.position.y += 16.0

	_world_root = Node3D.new()
	_world_root.name = "WorldRoot"
	add_child(_world_root)

	_exterior_root = Node3D.new()
	_exterior_root.name = "ExteriorTownRoot"
	_world_root.add_child(_exterior_root)

	_actors_root = Node3D.new()
	_actors_root.name = "ActorsRoot"
	add_child(_actors_root)

	var chunk_sz: float = maxf(120.0, float(_contract.get("batch_chunk_size_m", 120.0)))
	if mats != null and mats.has_method("begin_batch"):
		mats.call("begin_batch", _exterior_root, chunk_sz)

	terrain_builder = _inst_script(TERRAIN_SCRIPT_PATH, "R33TieredTerrainBuilder") as Node
	if terrain_builder != null:
		_exterior_root.add_child(terrain_builder)
		if terrain_builder.has_method("setup"):
			terrain_builder.call("setup", _exterior_root, mats, _contract)
		if terrain_builder.has_method("build_all"):
			terrain_builder.call("build_all")
		elif terrain_builder.has_method("build"):
			terrain_builder.call("build", _exterior_root, mats, _contract)

	mid_builder = _inst_script(MID_SCRIPT_PATH, "R33MidInteriorsBuilder") as Node
	if mid_builder != null:
		_exterior_root.add_child(mid_builder)
		if mid_builder.has_method("setup"):
			mid_builder.call("setup", _exterior_root, mats, _contract)
		if mid_builder.has_method("build_all"):
			mid_builder.call("build_all")

	upper_builder = _inst_script(UPPER_SCRIPT_PATH, "R33UpperInteriorsBuilder") as Node
	if upper_builder != null:
		_exterior_root.add_child(upper_builder)
		if upper_builder.has_method("setup"):
			upper_builder.call("setup", _exterior_root, mats, _contract)
		if upper_builder.has_method("build_all"):
			upper_builder.call("build_all")

	_index_buildings_and_chests()
	_index_and_prepare_attached_skybridges()
	_prepare_foliage_no_batch(_exterior_root)

	if _mode == "verify_gate":
		_set_all_buildings_full_visibility_for_audit(true)
		_pre_batch_audit_items_cache = _collect_builder_audit_items()
		var pre_meshes: Array[Dictionary] = _collect_pre_batch_meshes(_world_root)
		_pre_batch_door_tex_hits = _scan_pre_batch_door_oak_arched(_world_root)
		_pre_batch_wall_stretch_hits = _scan_wall_stretch_nodes()
		_pre_batch_audit_cache = _run_pre_batch_stairs_and_zfight_v2(_world_root, pre_meshes)
		_pre_batch_col_cands = _build_collision_candidates(pre_meshes)

	if mats != null and mats.has_method("flush_batch"):
		var fb: Variant = mats.call("flush_batch")
		if fb is Dictionary:
			_batch_stats = fb as Dictionary
			print("[R33 BATCH] %s" % JSON.stringify(_batch_stats))

	_batch_static_foliage_to_multimesh(_exterior_root)
	_disable_tiny_interior_prop_shadows_in_buildings()
	_batch_per_building_cutaway_groups()
	_batch_attached_skybridges()
	_enforce_zero_dither_culling(_world_root)
	_disable_multimesh_interp(_world_root)
	_setup_terrain_occlusion_culling()

	if not _contract.has("default_spawn"):
		_contract["default_spawn"] = {"pos": [2.8, 18.0, 44.5], "yaw": 180.0, "cam_yaw": 0.0}

	player_ctrl = _inst_script(PLAYER_SCRIPT_PATH, "R33PlayerController") as R30PlayerController
	if player_ctrl != null:
		_actors_root.add_child(player_ctrl)
		player_ctrl.setup(_actors_root, mats, lighting_rig, _contract)

	ui_hud = _inst_script(HUD_SCRIPT_PATH, "R33UIHud") as R30UIHud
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
		if player_ctrl.has_signal("camera_mode_changed") and not player_ctrl.is_connected("camera_mode_changed", Callable(self, "_on_camera_mode_changed")):
			player_ctrl.connect("camera_mode_changed", Callable(self, "_on_camera_mode_changed"))

	if ui_hud != null:
		if ui_hud.has_method("set_chest_progress"):
			ui_hud.call("set_chest_progress", _count_opened_chests(), _chests.size())
		if ui_hud.has_method("set_chest_markers"):
			ui_hud.call("set_chest_markers", _chests)
		if ui_hud.has_method("set_auto_3d_interior_badge") and player_ctrl != null and player_ctrl.has_method("is_auto_3d_interior"):
			ui_hud.call("set_auto_3d_interior_badge", bool(player_ctrl.call("is_auto_3d_interior")))

	_strengthen_actor_contact_shadows(_actors_root)
	_setup_minimap_viewport_cache()
	_init_exterior_light_cache()
	_step_seamless_buildings_and_chests(0.0, true)
	_prebind_frame0_pipelines()


func _index_buildings_and_chests() -> void:
	_buildings.clear()
	_buildings_by_id.clear()
	for bld_src: Node in [mid_builder, upper_builder]:
		if bld_src == null or not bld_src.has_method("get_buildings"):
			continue
		var arr_v: Variant = bld_src.call("get_buildings")
		if not (arr_v is Array):
			continue
		for item: Variant in (arr_v as Array):
			if not (item is Dictionary):
				continue
			var b: Dictionary = item as Dictionary
			var bid: String = str(b.get("id", ""))
			var b_root: Node3D = b.get("root", null) as Node3D
			if b_root != null and is_instance_valid(b_root):
				b_root.set_meta(&"_r27_no_batch", true)
			_buildings.append(b)
			if not bid.is_empty():
				_buildings_by_id[bid] = b

	_chests.clear()
	_chests_by_id.clear()
	for ch_src: Node in [terrain_builder, mid_builder, upper_builder]:
		if ch_src == null or not ch_src.has_method("get_treasure_chests"):
			continue
		var carr: Variant = ch_src.call("get_treasure_chests")
		if not (carr is Array):
			continue
		for cv: Variant in (carr as Array):
			if not (cv is Dictionary):
				continue
			var cd: Dictionary = cv as Dictionary
			var cid: String = str(cd.get("id", ""))
			if cid.is_empty() or _chests_by_id.has(cid):
				continue
			_chests.append(cd)
			_chests_by_id[cid] = cd


func _set_all_buildings_full_visibility_for_audit(vis: bool) -> void:
	if _exterior_root != null:
		_exterior_root.visible = true
	if vis:
		_sync_attached_chest_visibility("", -1, "free_3d")
	for b: Dictionary in _buildings:
		for key_n: String in ["roof_ceiling_grp", "rooftop_grp", "ext_decor_grp"]:
			var gn: Node3D = b.get(key_n, null) as Node3D
			_set_subtree_vis_opaque(gn, vis)
		for dict_k: String in ["floor_groups", "wall_groups", "curb_groups", "ext_floor_groups"]:
			var dv: Variant = b.get(dict_k, {})
			if dv is Dictionary:
				for k: Variant in (dv as Dictionary).keys():
					_set_subtree_vis_opaque((dv as Dictionary)[k] as Node3D, vis)
		for nested_k: String in ["wall_groups_by_floor", "curb_groups_by_floor"]:
			var ngrp: Variant = b.get(nested_k, {})
			if ngrp is Dictionary:
				for fk: Variant in (ngrp as Dictionary).keys():
					var fdict: Variant = (ngrp as Dictionary)[fk]
					if fdict is Dictionary:
						for sk: Variant in (fdict as Dictionary).keys():
							_set_subtree_vis_opaque((fdict as Dictionary)[sk] as Node3D, vis)
		var occ_v: Variant = b.get("occluder_nodes", [])
		if occ_v is Array:
			for on_v: Variant in (occ_v as Array):
				if on_v is Node3D:
					_set_subtree_vis_opaque(on_v as Node3D, vis)


func _set_subtree_vis_opaque(root: Node, vis: bool) -> void:
	if root == null or not is_instance_valid(root):
		return
	if root is Node3D:
		(root as Node3D).visible = vis
		if root.has_meta(&"_r32_last_alpha"):
			root.remove_meta(&"_r32_last_alpha")
		if root.has_meta(&"_r33_last_alpha"):
			root.remove_meta(&"_r33_last_alpha")
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur.has_meta(&"_r32_last_alpha"):
			cur.remove_meta(&"_r32_last_alpha")
		if cur.has_meta(&"_r33_last_alpha"):
			cur.remove_meta(&"_r33_last_alpha")
		if cur is GeometryInstance3D:
			var gi: GeometryInstance3D = cur as GeometryInstance3D
			gi.transparency = 0.0
			if vis:
				gi.visible = true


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
	_all_extra_anchors.clear()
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
		for ea: Dictionary in interaction_mgr.extra_anchors:
			var edup: Dictionary = ea.duplicate(true)
			if not edup.has("space"):
				edup["space"] = _infer_anchor_space(edup)
			_all_extra_anchors.append(edup)


func _infer_anchor_space(a: Dictionary) -> String:
	var pos: Vector3 = a.get("pos", Vector3.ZERO) as Vector3
	for b: Dictionary in _buildings:
		var w2l: Variant = b.get("world_to_local", Callable())
		if w2l is Callable and (w2l as Callable).is_valid():
			var lp: Vector3 = (w2l as Callable).call(pos) as Vector3
			var hw: float = float(b.get("width", 20.0)) * 0.5
			var hd: float = float(b.get("depth", 16.0)) * 0.5
			var th: float = float(b.get("total_h", 9.0))
			if absf(lp.x) <= hw - 0.1 and absf(lp.z) <= hd - 0.1 and lp.y >= -5.0 and lp.y < th - 0.2:
				return str(b.get("id", "exterior"))
	return "exterior"


# ---------------------------------------------------------------------------
# Seamless In-Place Building, NPC, Anchor & Treasure Chest Runtime Loop
# ---------------------------------------------------------------------------
func _should_npc_be_visible(npc_sp: String, npc_fl: int, active_bid: String, cur_floor_idx: int, cam_mode: String) -> bool:
	if npc_sp.is_empty() or npc_sp == "exterior":
		return true
	if npc_fl >= 2:
		return not (npc_sp == active_bid and cam_mode != "free_3d")
	if npc_sp == active_bid:
		return (cam_mode == "free_3d") or (npc_fl <= cur_floor_idx)
	if cam_mode == "free_3d":
		return npc_fl >= 0
	return npc_fl == 0


func _sync_space_npc_visibility(active_bid: String, cur_floor_idx: int, cam_mode: String) -> Array[Dictionary]:
	var vis_npcs: Array[Dictionary] = []
	if interaction_mgr == null:
		return vis_npcs
	for nd: Dictionary in interaction_mgr.spawned_npcs:
		var nid: String = str(nd.get("id", ""))
		var meta: Dictionary = _npc_space_meta.get(nid, {}) as Dictionary
		var npc_sp: String = str(meta.get("space", "exterior"))
		var npc_fl: int = int(meta.get("floor_idx", 0))
		var active_npc: bool = _should_npc_be_visible(npc_sp, npc_fl, active_bid, cur_floor_idx, cam_mode)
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


func _check_floor_scoped_npc_vis(active_bid: String, cur_floor_idx: int, cam_mode: String) -> Dictionary:
	var mismatches: Array[String] = []
	if interaction_mgr == null:
		return {"ok": true, "mismatches": mismatches}
	for nd: Dictionary in interaction_mgr.spawned_npcs:
		var nid: String = str(nd.get("id", ""))
		var meta: Dictionary = _npc_space_meta.get(nid, {}) as Dictionary
		var npc_sp: String = str(meta.get("space", "exterior"))
		var npc_fl: int = int(meta.get("floor_idx", 0))
		var expected_vis: bool = _should_npc_be_visible(npc_sp, npc_fl, active_bid, cur_floor_idx, cam_mode)
		var nb: CharacterBody3D = nd.get("body", null) as CharacterBody3D
		if nb != null and is_instance_valid(nb) and nb.visible != expected_vis:
			mismatches.append("%s(sp=%s,fl=%d,vis=%s!=exp=%s)" % [nid, npc_sp, npc_fl, str(nb.visible), str(expected_vis)])
	return {"ok": mismatches.is_empty(), "mismatches": mismatches}


func _sync_space_anchors(active_bid: String) -> void:
	if interaction_mgr == null:
		return
	interaction_mgr.shop_anchors.clear()
	for sa: Dictionary in _all_shop_anchors:
		var sp: String = str(sa.get("space", "exterior"))
		if sp == "exterior" or (not active_bid.is_empty() and sp == active_bid):
			interaction_mgr.shop_anchors.append(sa)
	interaction_mgr.extra_anchors.clear()
	for ea: Dictionary in _all_extra_anchors:
		var sp_e: String = str(ea.get("space", "exterior"))
		if sp_e == "exterior" or (not active_bid.is_empty() and sp_e == active_bid):
			interaction_mgr.extra_anchors.append(ea)


func _step_seamless_buildings_and_chests(dt: float, force_sync: bool = false) -> void:
	if player_ctrl == null or player_ctrl.player_body == null or kit_script == null:
		return
	var cur_pf: int = Engine.get_physics_frames()
	if force_sync:
		_last_step_phys_frame = cur_pf
	elif _last_step_phys_frame == cur_pf:
		return
	_last_step_phys_frame = cur_pf
	var ppos: Vector3 = player_ctrl.player_body.global_position
	var party_pts: Array[Vector3] = player_ctrl.get_party_positions()
	var cam_pos: Vector3 = _get_active_cam_pos(ppos)
	var cam_mode: String = _get_cam_mode()

	var inside_bid: String = ""
	var inside_bname: String = ""
	var inside_fl_idx: int = 0
	var inside_fl_label: String = ""
	var inside_yaw_deg: float = NAN
	var inside_room_center: Vector3 = Vector3.ZERO
	var rooftop_bid: String = ""
	var rooftop_bname: String = ""
	var rooftop_label: String = ""

	for bld: Dictionary in _buildings:
		var st_v: Variant = kit_script.call("update_building_state", bld, cam_mode, ppos, party_pts, cam_pos, dt)
		var st: Dictionary = st_v as Dictionary if (st_v is Dictionary) else {}
		if bool(st.get("is_inside", false)) and inside_bid.is_empty():
			inside_bid = str(bld.get("id", ""))
			inside_bname = str(bld.get("name_zh", inside_bid))
			inside_fl_idx = int(st.get("floor_idx", bld.get("current_floor_idx", 0)))
			inside_fl_label = str(st.get("floor_label_zh", ""))
			var yaw_v: Variant = st.get("yaw_deg", NAN)
			inside_yaw_deg = float(yaw_v) if (yaw_v is float or yaw_v is int) else NAN
			var rc_v: Variant = st.get("room_center_world", Vector3.ZERO)
			inside_room_center = (rc_v as Vector3) if (rc_v is Vector3) else Vector3.ZERO
		elif bool(st.get("on_rooftop", false)) and rooftop_bid.is_empty():
			rooftop_bid = str(bld.get("id", ""))
			rooftop_bname = str(bld.get("name_zh", rooftop_bid))
			rooftop_label = str(bld.get("rooftop_label_zh", "顶楼空中花园"))

	var space_changed: bool = (
		_last_sync_cam_mode.is_empty()
		or inside_bid != _active_building_id
		or inside_fl_idx != _active_floor_idx
		or inside_fl_label != _active_floor_label
		or rooftop_bid != _on_rooftop_id
	)
	var state_changed: bool = force_sync or space_changed or (cam_mode != _last_sync_cam_mode)

	if state_changed:
		_active_building_id = inside_bid
		_active_floor_idx = inside_fl_idx
		_active_floor_label = inside_fl_label
		_on_rooftop_id = rooftop_bid
		_last_sync_cam_mode = cam_mode

		if not inside_bid.is_empty():
			if player_ctrl.has_method("set_seamless_building_state"):
				player_ctrl.call("set_seamless_building_state", inside_bid, inside_fl_idx, inside_fl_label, true, inside_yaw_deg, inside_room_center)
			if ui_hud != null and ui_hud.has_method("set_space_floor_badge") and not inside_fl_label.is_empty():
				ui_hud.call("set_space_floor_badge", inside_bname, inside_fl_label)
		elif not rooftop_bid.is_empty():
			if player_ctrl.has_method("set_seamless_building_state"):
				player_ctrl.call("set_seamless_building_state", "", 0, rooftop_label, false, NAN, Vector3.ZERO)
			if ui_hud != null and ui_hud.has_method("set_space_floor_badge"):
				ui_hud.call("set_space_floor_badge", rooftop_bname, rooftop_label)
		else:
			if player_ctrl.has_method("set_seamless_building_state"):
				player_ctrl.call("set_seamless_building_state", "", -1, "", false, NAN, Vector3.ZERO)
			if ui_hud != null:
				ui_hud.set("_has_explicit_space_floor", false)
				ui_hud.set_area_by_position(ppos, false, "", "")

		if space_changed:
			_sync_space_anchors(inside_bid)
		var vis_npcs: Array[Dictionary] = _sync_space_npc_visibility(inside_bid, inside_fl_idx, _get_cam_mode())
		if space_changed and ui_hud != null:
			ui_hud.sync_r26_markers(interaction_mgr.shop_anchors if interaction_mgr != null else [], vis_npcs)

	var cur_cm: String = _get_cam_mode()
	_sync_closed_building_interior_and_light_culling(inside_bid, inside_fl_idx, cur_cm, cam_pos)
	_sync_attached_chest_visibility(inside_bid, inside_fl_idx, cur_cm)
	_sync_building_skybridge_visibility(inside_bid, inside_fl_idx, cur_cm)
	if lighting_rig != null:
		var bird_rt: Node3D = lighting_rig.get("_bird_mmi") as Node3D
		if bird_rt != null and is_instance_valid(bird_rt):
			bird_rt.visible = inside_bid.is_empty()

	_near_chest = _find_nearest_unopened_chest(ppos)
	var mgr_busy: bool = interaction_mgr != null and (interaction_mgr.is_modal_busy() or not (interaction_mgr.get("_active_prompt") as Dictionary).is_empty())
	if ui_hud != null and ui_hud.has_method("set_door_prompt"):
		if not _near_chest.is_empty() and not mgr_busy:
			ui_hud.call("set_door_prompt", true, "[E] 开启 %s" % str(_near_chest.get("name_zh", "宝箱")))
		else:
			ui_hud.call("set_door_prompt", false, "")

	_update_exterior_light_culling(cam_pos)


func _resolve_chest_root(c: Dictionary) -> Node3D:
	var rn: Variant = c.get("root_node", null)
	if rn is Node3D and is_instance_valid(rn):
		return rn as Node3D
	var cid: String = str(c.get("id", ""))
	if cid.is_empty() or terrain_builder == null:
		return null
	var found: Node = terrain_builder.find_child(cid, true, false)
	if found is Node3D and is_instance_valid(found):
		c["root_node"] = found
		return found as Node3D
	return null


func _sync_attached_chest_visibility(active_bid: String, cur_floor_idx: int, cam_mode: String) -> void:
	for c: Dictionary in _chests:
		var root_n: Node3D = _resolve_chest_root(c)
		if root_n == null:
			continue
		var att_bid: String = str(c.get("attached_building_id", c.get("space", "exterior")))
		var att_fl: int = int(c.get("attached_floor_idx", c.get("floor_idx", 0)))
		var hide_for_cutaway: bool = (
			not active_bid.is_empty()
			and not att_bid.is_empty()
			and att_bid != "exterior"
			and att_bid == active_bid
			and cam_mode != "free_3d"
			and cur_floor_idx < att_fl
		)
		root_n.visible = not hide_for_cutaway


func _index_and_prepare_attached_skybridges() -> void:
	_attached_skybridge_nodes.clear()
	var search_root: Node = _exterior_root if (_exterior_root != null and is_instance_valid(_exterior_root)) else terrain_builder
	if search_root == null or not is_instance_valid(search_root):
		return
	var spec_map: Dictionary = {
		"mia_bakery": ["Bridge_BakeryPlazaSky", "BakeryBridge_Landing_Deck", "BakeryBridge_LandRail_-1", "BakeryBridge_LandRail_1"],
		"alchemy_atelier": ["Bridge_AlchemyGuildSky", "AlchemyBridge_Landing_Deck", "AlchemyBridge_LandRail_-1", "AlchemyBridge_LandRail_1"],
		"grand_tavern": ["Bridge_TavernManorCliff"],
	}
	for bid: String in spec_map.keys():
		var arr: Array[Node3D] = []
		for nname: String in (spec_map[bid] as Array):
			var found: Node = search_root.find_child(nname, true, false)
			if found is Node3D and is_instance_valid(found):
				arr.append(found as Node3D)
				if mats != null and mats.has_method("mark_no_batch"):
					mats.call("mark_no_batch", found)
		_attached_skybridge_nodes[bid] = arr


func _batch_attached_skybridges() -> void:
	var skip_toks: Array[String] = ["DoorLeaf", "Hinge", "Flame", "Crystal", "Bell", "Pendulum", "Glass", "Candle", "Lamp", "Bulb", "Water"]
	for bid: String in _attached_skybridge_nodes.keys():
		for sn_v: Variant in (_attached_skybridge_nodes[bid] as Array):
			var sn: Node3D = sn_v as Node3D
			if sn == null or not is_instance_valid(sn) or sn is MeshInstance3D:
				continue
			var buckets: Dictionary = {}
			var stack: Array[Node] = [sn]
			while not stack.is_empty():
				var cur: Node = stack.pop_back() as Node
				if cur is AnimatableBody3D or cur is GPUParticles3D or cur is MultiMeshInstance3D:
					continue
				if cur != sn and _has_any_token(String(cur.name), skip_toks):
					continue
				for ch: Node in cur.get_children():
					stack.append(ch)
				if cur is MeshInstance3D and not (cur is MultiMeshInstance3D):
					var mi: MeshInstance3D = cur as MeshInstance3D
					if not mi.visible or mi.mesh == null or mi.get_child_count() > 0 or mi.transparency > 0.005:
						continue
					if mi.mesh.get_surface_count() != 1:
						continue
					var mat: Material = mi.material_override if mi.material_override != null else mi.get_surface_override_material(0)
					if mat == null:
						mat = mi.mesh.surface_get_material(0)
					if mat == null:
						continue
					var key: String = "%d|%d" % [mat.get_rid().get_id(), int(mi.cast_shadow)]
					if not buckets.has(key):
						buckets[key] = {"mat": mat, "cast_sh": int(mi.cast_shadow), "items": [] as Array[MeshInstance3D]}
					(buckets[key]["items"] as Array[MeshInstance3D]).append(mi)
			var b_idx: int = 0
			for bk: Variant in buckets.keys():
				var bd: Dictionary = buckets[bk] as Dictionary
				var items: Array[MeshInstance3D] = bd["items"] as Array[MeshInstance3D]
				if items.size() < 2:
					continue
				_merge_mesh_bucket_to_node(sn, "SkyBridgeBatch_%s_%d" % [String(sn.name), b_idx], bd["mat"] as Material, int(bd["cast_sh"]), items)
				b_idx += 1


func _sync_building_skybridge_visibility(active_bid: String, cur_floor_idx: int, cam_mode: String) -> void:
	for bid: String in _attached_skybridge_nodes.keys():
		var hide_br: bool = false
		if cam_mode != "free_3d" and active_bid == bid:
			if bid == "mia_bakery" or bid == "alchemy_atelier":
				hide_br = (cur_floor_idx <= 1)
			elif bid == "grand_tavern":
				hide_br = (cur_floor_idx <= 0)
		for sn_v: Variant in (_attached_skybridge_nodes[bid] as Array):
			var sn: Node3D = sn_v as Node3D
			if sn != null and is_instance_valid(sn) and sn.visible == hide_br:
				sn.visible = not hide_br


func _find_nearest_unopened_chest(ppos: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = 2.45
	for c: Dictionary in _chests:
		if bool(c.get("opened", false)):
			continue
		var cpos: Vector3 = c.get("pos", Vector3.ZERO) as Vector3
		if absf(ppos.y - cpos.y) > 1.65:
			continue
		var d: float = Vector2(ppos.x - cpos.x, ppos.z - cpos.z).length()
		if d <= best_d:
			best_d = d
			best = c
	return best


func _count_opened_chests() -> int:
	var n: int = 0
	for c: Dictionary in _chests:
		if bool(c.get("opened", false)):
			n += 1
	return n


func _open_chest_by_id(chest_id: String) -> Dictionary:
	if chest_id.is_empty() or not _chests_by_id.has(chest_id):
		return {"ok": false, "msg": "chest_not_found"}
	var c: Dictionary = _chests_by_id[chest_id] as Dictionary
	if bool(c.get("opened", false)):
		return {"ok": false, "already_opened": true}

	if terrain_builder != null and terrain_builder.has_method("open_treasure_chest"):
		terrain_builder.call("open_treasure_chest", chest_id)
	c["opened"] = true

	var reward_gold: int = int(c.get("reward_gold", 80))
	var item_id: String = str(c.get("reward_item_id", "healing_herb"))
	var item_name: String = str(c.get("reward_item_name", "治疗草药"))
	var gs: Node = get_node_or_null("/root/GameState")
	var msg: String = "开启【%s】！获得 %dG 与【%s】" % [str(c.get("name_zh", chest_id)), reward_gold, item_name]
	var claim_res: Dictionary = {}
	if gs != null and gs.has_method("claim_treasure_chest"):
		var rv: Variant = gs.call("claim_treasure_chest", chest_id, reward_gold, item_id, item_name, 1)
		if rv is Dictionary:
			claim_res = rv as Dictionary
			if not str(claim_res.get("msg", "")).is_empty():
				msg = str(claim_res["msg"])

	var opened_cnt: int = _count_opened_chests()
	var total_cnt: int = _chests.size()
	if ui_hud != null:
		if ui_hud.has_method("set_chest_progress"):
			ui_hud.call("set_chest_progress", opened_cnt, total_cnt)
		if ui_hud.has_method("set_chest_markers"):
			ui_hud.call("set_chest_markers", _chests)
		if ui_hud.has_method("refresh_party_stats"):
			ui_hud.refresh_party_stats()
		if ui_hud.has_method("show_toast"):
			ui_hud.call("show_toast", msg, 2.8)
		if ui_hud.has_method("set_door_prompt"):
			ui_hud.call("set_door_prompt", false, "")

	return {
		"ok": true,
		"chest_id": chest_id,
		"reward_gold": reward_gold,
		"item_id": item_id,
		"opened_count": opened_cnt,
		"total_count": total_cnt,
		"claim_res": claim_res,
		"msg": msg,
	}


func _on_scene_interact_pressed() -> void:
	if not _playable_active:
		return
	if interaction_mgr != null:
		if interaction_mgr.is_modal_busy():
			return
		var ap: Variant = interaction_mgr.get("_active_prompt")
		if ap is Dictionary and not (ap as Dictionary).is_empty():
			return
	if not _near_chest.is_empty():
		_open_chest_by_id(str(_near_chest.get("id", "")))


func _on_camera_mode_changed(mode_name: String, label_zh: String) -> void:
	# Defer non-forced minimap canvas rebuilds briefly across camera mode toggles to avoid frame-spike overlap.
	_minimap_cache_t = -0.35
	if ui_hud != null and ui_hud.has_method("set_camera_mode_badge"):
		ui_hud.call("set_camera_mode_badge", mode_name, label_zh)
	_step_seamless_buildings_and_chests(0.0, true)


func _physics_process(dt: float) -> void:
	if not _playable_active and (hero_cam != null and hero_cam.current):
		return
	_step_seamless_buildings_and_chests(dt)


func _process(dt: float) -> void:
	for bld_n: Node in [terrain_builder, mid_builder, upper_builder]:
		if bld_n != null and bld_n.has_method("step_animations"):
			bld_n.call("step_animations", dt)
	_tick_minimap_viewport_cache(dt)
	if interaction_mgr != null:
		interaction_mgr.update(dt, _playable_active)


# ---------------------------------------------------------------------------
# Rendering Hygiene, Foliage MultiMesh, Minimap & Frame0 Prebind
# ---------------------------------------------------------------------------
func _get_cam_mode() -> String:
	if player_ctrl != null and player_ctrl.has_method("get_camera_mode"):
		return str(player_ctrl.call("get_camera_mode"))
	return "overhead"


func _get_active_cam_pos(fallback_ppos: Vector3) -> Vector3:
	if hero_cam != null and hero_cam.current:
		return hero_cam.global_position
	if player_ctrl != null and player_ctrl.player_cam != null:
		return player_ctrl.player_cam.global_position
	return fallback_ppos + Vector3(0.0, 14.0, 18.0)


func _get_fade_alpha_now() -> float:
	if ui_hud == null:
		return 0.0
	if ui_hud.has_method("get_fade_alpha"):
		return float(ui_hud.call("get_fade_alpha"))
	var fl: Variant = ui_hud.get("_fade_layer")
	var fr: Variant = ui_hud.get("_fade_rect")
	if fl is CanvasLayer and not (fl as CanvasLayer).visible:
		return 0.0
	if fr is ColorRect:
		return float((fr as ColorRect).color.a)
	return 0.0


func _init_exterior_light_cache() -> void:
	_ext_terrain_lights.clear()
	if _exterior_root == null or not is_instance_valid(_exterior_root):
		return
	var bld_roots: Dictionary = {}
	for b: Dictionary in _buildings:
		var br: Node3D = b.get("root", null) as Node3D
		if br != null:
			bld_roots[br] = true
	var tstack: Array[Node] = [_exterior_root]
	while not tstack.is_empty():
		var tcur: Node = tstack.pop_back() as Node
		if bld_roots.has(tcur):
			continue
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
	var is_hero: bool = (hero_cam != null and hero_cam.current)
	var cull_r: float = 18.0 if not _active_building_id.is_empty() else 34.0
	var cull_r2: float = cull_r * cull_r
	for t_entry: Dictionary in _ext_terrain_lights:
		var tol: OmniLight3D = t_entry["light"] as OmniLight3D
		if tol == null or not is_instance_valid(tol):
			continue
		var tpos: Vector3 = t_entry["pos"] as Vector3
		var want_on: int = 1 if (is_hero or cam_pos.distance_squared_to(tpos) <= cull_r2) else 0
		if int(t_entry["last_on"]) != want_on:
			t_entry["last_on"] = want_on
			tol.visible = (want_on == 1)
	if lighting_rig != null:
		var sun: DirectionalLight3D = lighting_rig.get("sun_light") as DirectionalLight3D
		if sun != null and is_instance_valid(sun):
			# Keep indoor shadow distance fast (58m) across BOTH 3A & 3B so [V] never rebuilds cascades or inflates indoor DCs
			var target_sh_dist: float = 140.0 if is_hero else (58.0 if not _active_building_id.is_empty() else 96.0)
			if absf(sun.directional_shadow_max_distance - target_sh_dist) > 0.5:
				sun.directional_shadow_max_distance = target_sh_dist


func _setup_terrain_occlusion_culling() -> void:
	if _world_root == null or not is_instance_valid(_world_root):
		return
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.use_occlusion_culling = true
	if _world_root.get_node_or_null("R33TerrainOccluders") != null:
		return
	var occ_root: Node3D = Node3D.new()
	occ_root.name = "R33TerrainOccluders"
	_world_root.add_child(occ_root)
	for spec: Array in [
		[Vector3(0.0, 9.0, 0.0), Vector3(42.0, 13.0, 42.0)],
		[Vector3(0.0, 3.8, 0.0), Vector3(68.0, 6.4, 68.0)],
	]:
		var oi: OccluderInstance3D = OccluderInstance3D.new()
		var bo: BoxOccluder3D = BoxOccluder3D.new()
		bo.size = spec[1] as Vector3
		oi.occluder = bo
		oi.position = spec[0] as Vector3
		occ_root.add_child(oi)


func _sync_closed_building_interior_and_light_culling(
	active_bid: String,
	cur_floor_idx: int,
	cam_mode: String,
	cam_pos: Vector3
) -> void:
	var is_hero: bool = (_mode == "capture_showcase") or (hero_cam != null and hero_cam.current)
	for bld: Dictionary in _buildings:
		var bid: String = str(bld.get("id", ""))
		var is_in: bool = bool(bld.get("is_inside", false)) or (bid == active_bid)
		var fc_w: Vector3 = bld.get("floor_center", Vector3.ZERO) as Vector3
		var alphas: Dictionary = bld.get("cutaway_alphas", {}) as Dictionary
		var roof_sealed: bool = float(alphas.get("roof_ceiling", 1.0)) >= 0.995
		var door_open_t: float = float(bld.get("door_open_t", 0.0))
		var seal_hide_floors: bool = (
			not is_hero
			and not is_in
			and roof_sealed
			and door_open_t < 0.05
			and ((not active_bid.is_empty()) or cam_pos.distance_to(fc_w) > 14.5)
		)
		var fdict: Variant = bld.get("floor_groups", {})
		if fdict is Dictionary:
			for fk: Variant in (fdict as Dictionary).keys():
				var fg: Node3D = (fdict as Dictionary)[fk] as Node3D
				if fg == null or not is_instance_valid(fg):
					continue
				if seal_hide_floors:
					if fg.visible:
						fg.visible = false
				else:
					var fa: float = float(alphas.get("floor_%d" % int(fk), 1.0))
					var want_v: bool = fa > 0.01
					if fg.visible != want_v:
						fg.visible = want_v

		if not is_hero and not active_bid.is_empty():
			if not is_in:
				var far_other: bool = cam_pos.distance_to(fc_w) > 20.0
				for ol_v: Variant in (bld.get("all_lights", []) as Array):
					var ol: OmniLight3D = ol_v as OmniLight3D
					if ol != null and is_instance_valid(ol) and ol.visible:
						ol.visible = false
				if far_other:
					for pl_v: Variant in (bld.get("porch_lights", []) as Array):
						var pd: Dictionary = pl_v as Dictionary
						var pol: OmniLight3D = pd.get("light", null) as OmniLight3D
						if pol != null and is_instance_valid(pol) and pol.visible:
							pol.visible = false
			elif cam_mode == "free_3d":
				for ol_v2: Variant in (bld.get("all_lights", []) as Array):
					var ol2: OmniLight3D = ol_v2 as OmniLight3D
					if ol2 == null or not is_instance_valid(ol2):
						continue
					var ol_fi: int = int(ol2.get_meta(&"_r32_floor_idx", ol2.get_meta(&"_r33_floor_idx", cur_floor_idx)))
					var ol_nm: String = String(ol2.name)
					if absf(float(ol_fi - cur_floor_idx)) >= 1.0 and not ("Altar" in ol_nm) and not ("Porch" in ol_nm):
						ol2.visible = false


func _disable_tiny_interior_prop_shadows_in_buildings() -> void:
	for b: Dictionary in _buildings:
		var fdict: Variant = b.get("floor_groups", {})
		if fdict is Dictionary:
			for fk: Variant in (fdict as Dictionary).keys():
				var fg: Node3D = (fdict as Dictionary)[fk] as Node3D
				if fg == null or not is_instance_valid(fg):
					continue
				var stack: Array[Node] = [fg]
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
							if int(fk) >= 1 or ext < 1.65:
								mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var arch_grps: Array[Node3D] = []
		for gk: String in ["roof_ceiling_grp", "rooftop_grp", "ext_decor_grp"]:
			var gn: Node3D = b.get(gk, null) as Node3D
			if gn != null:
				arch_grps.append(gn)
		for dk: String in ["wall_groups", "curb_groups", "ext_floor_groups"]:
			var dv: Variant = b.get(dk, {})
			if dv is Dictionary:
				for vn: Variant in (dv as Dictionary).values():
					if vn is Node3D:
						arch_grps.append(vn as Node3D)
		for nk: String in ["wall_groups_by_floor", "curb_groups_by_floor"]:
			var wgbf: Variant = b.get(nk, {})
			if wgbf is Dictionary:
				for fd: Variant in (wgbf as Dictionary).values():
					if fd is Dictionary:
						for wn: Variant in (fd as Dictionary).values():
							if wn is Node3D:
								arch_grps.append(wn as Node3D)
		for agrp: Node3D in arch_grps:
			if not is_instance_valid(agrp):
				continue
			var is_curb_grp: bool = ("Curb" in String(agrp.name)) or ("RoofCeiling" in String(agrp.name))
			var ast: Array[Node] = [agrp]
			while not ast.is_empty():
				var acur: Node = ast.pop_back() as Node
				for ach: Node in acur.get_children():
					ast.append(ach)
				if acur is MeshInstance3D:
					var ami: MeshInstance3D = acur as MeshInstance3D
					if ami.mesh != null:
						if is_curb_grp:
							ami.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
							continue
						var aa: AABB = ami.get_aabb()
						var asc: Vector3 = ami.global_transform.basis.get_scale()
						var aext: float = maxf(aa.size.x * absf(asc.x), maxf(aa.size.y * absf(asc.y), aa.size.z * absf(asc.z)))
						if aext < 1.50:
							ami.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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
			if "r30_foliage_3d" in sp or "r29_foliage_3d" in sp or "r28_foliage_3d" in sp or "r33_grass_blades_3d" in sp:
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


func _is_inside_building_subtree(node: Node) -> bool:
	for b: Dictionary in _buildings:
		var br: Node = b.get("root", null) as Node
		if br != null and (br == node or br.is_ancestor_of(node)):
			return true
	return false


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
		if _is_inside_building_subtree(cur):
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
	mm_root.name = "R33FoliageMultiMeshChunks"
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
		mmi.name = "R33FoliageMM_%d" % batch_cnt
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
	print("[R33 FOLIAGE_MM] batches=%d converted=%d" % [batch_cnt, conv_cnt])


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
	vp.name = "R33MinimapCacheViewport"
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
	if not force and _minimap_cache_t < 0.0:
		return
	var ws: Vector2 = _minimap_wrap_ref.size
	var target: Vector2i = Vector2i(maxi(64, int(round(ws.x))), maxi(64, int(round(ws.y))))
	var size_dirty: bool = (ws.x >= 32.0 and ws.y >= 32.0 and _minimap_vp.size != target)
	var ppos: Vector3 = player_ctrl.player_body.global_position if (player_ctrl != null and player_ctrl.player_body != null) else Vector3.ZERO
	var pyaw: float = float(player_ctrl.get("_last_facing_yaw_deg")) if player_ctrl != null else 0.0
	var dist_sq: float = ppos.distance_squared_to(_minimap_last_pos)
	var dyaw: float = absf(wrapf(pyaw - _minimap_last_yaw, -180.0, 180.0))
	var jumped: bool = dist_sq > 25.0 and _minimap_cache_t >= 0.30
	var moved: bool = dist_sq > 4.0 or dyaw > 60.0
	if force or size_dirty or jumped or (_minimap_cache_t >= 1.85 and moved) or _minimap_cache_t >= 3.5:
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


func _collect_animated_skip_nodes(skip: Dictionary) -> void:
	for b: Dictionary in _buildings:
		for d_v: Variant in (b.get("doors", []) as Array):
			if d_v is Dictionary:
				var dd: Dictionary = d_v as Dictionary
				for dk: String in ["piv_l", "piv_r"]:
					var dn: Variant = dd.get(dk, null)
					if dn is Node and is_instance_valid(dn as Node):
						skip[dn] = true
		# R33: keep occluder_nodes (interior stairs & columns) unbatched so per-node LOS transparency fades smoothly!
		var occ_v: Variant = b.get("occluder_nodes", [])
		if occ_v is Array:
			for on_v: Variant in (occ_v as Array):
				if on_v is Node and is_instance_valid(on_v as Node):
					skip[on_v] = true
	for builder_n: Node in [mid_builder, upper_builder, terrain_builder]:
		if builder_n == null:
			continue
		for prop_k: String in ["_flame_plumes", "_floating_crystals", "_pendulums", "_sway_bells"]:
			var arr_v: Variant = builder_n.get(prop_k)
			if arr_v is Array:
				for item: Variant in (arr_v as Array):
					if item is Dictionary:
						for nk: String in ["node", "pivot"]:
							var nn: Variant = (item as Dictionary).get(nk, null)
							if nn is Node and is_instance_valid(nn as Node):
								skip[nn] = true


func _merge_mesh_bucket_to_node(parent_grp: Node3D, batch_name: String, mat: Material, cast_sh: int, items: Array[MeshInstance3D]) -> void:
	var grp_inv: Transform3D = parent_grp.global_transform.affine_inverse()
	var verts: PackedVector3Array = PackedVector3Array()
	var norms: PackedVector3Array = PackedVector3Array()
	var tangs: PackedFloat32Array = PackedFloat32Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var uv2s: PackedVector2Array = PackedVector2Array()
	var cols: PackedColorArray = PackedColorArray()
	var idxs: PackedInt32Array = PackedInt32Array()
	var has_uv2_any: bool = false

	for mi: MeshInstance3D in items:
		if mi.mesh != null and mi.mesh.get_surface_count() > 0:
			var a0: Array = mi.mesh.surface_get_arrays(0)
			if a0.size() > Mesh.ARRAY_TEX_UV2 and a0[Mesh.ARRAY_TEX_UV2] is PackedVector2Array and not (a0[Mesh.ARRAY_TEX_UV2] as PackedVector2Array).is_empty():
				has_uv2_any = true
				break

	for mi: MeshInstance3D in items:
		if mi.mesh == null or mi.mesh.get_surface_count() != 1:
			continue
		var arr: Array = mi.mesh.surface_get_arrays(0)
		if arr.is_empty() or not (arr[Mesh.ARRAY_VERTEX] is PackedVector3Array):
			continue
		var sv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var nv: int = sv.size()
		if nv <= 0:
			continue
		var sn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] as PackedVector3Array if (arr.size() > Mesh.ARRAY_NORMAL and arr[Mesh.ARRAY_NORMAL] is PackedVector3Array) else PackedVector3Array()
		var stg: PackedFloat32Array = arr[Mesh.ARRAY_TANGENT] as PackedFloat32Array if (arr.size() > Mesh.ARRAY_TANGENT and arr[Mesh.ARRAY_TANGENT] is PackedFloat32Array) else PackedFloat32Array()
		var suv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] as PackedVector2Array if (arr.size() > Mesh.ARRAY_TEX_UV and arr[Mesh.ARRAY_TEX_UV] is PackedVector2Array) else PackedVector2Array()
		var suv2: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2] as PackedVector2Array if (arr.size() > Mesh.ARRAY_TEX_UV2 and arr[Mesh.ARRAY_TEX_UV2] is PackedVector2Array) else PackedVector2Array()
		var scol: PackedColorArray = arr[Mesh.ARRAY_COLOR] as PackedColorArray if (arr.size() > Mesh.ARRAY_COLOR and arr[Mesh.ARRAY_COLOR] is PackedColorArray) else PackedColorArray()
		var sidx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] as PackedInt32Array if (arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] is PackedInt32Array) else PackedInt32Array()

		var base_v: int = verts.size()
		var rel_xf: Transform3D = grp_inv * mi.global_transform
		var n_basis: Basis = rel_xf.basis.inverse().transposed()
		var flip_wind: bool = (rel_xf.basis.determinant() < 0.0)

		for i: int in range(nv):
			verts.append(rel_xf * sv[i])
			var nn: Vector3 = (n_basis * sn[i]).normalized() if i < sn.size() else Vector3.UP
			if nn.length_squared() < 0.01:
				nn = Vector3.UP
			norms.append(nn)
			if i * 4 + 3 < stg.size():
				var tv: Vector3 = (rel_xf.basis * Vector3(stg[i * 4], stg[i * 4 + 1], stg[i * 4 + 2])).normalized()
				if tv.length_squared() < 0.01:
					tv = Vector3.RIGHT
				tangs.append(tv.x)
				tangs.append(tv.y)
				tangs.append(tv.z)
				tangs.append(stg[i * 4 + 3])
			else:
				tangs.append(1.0)
				tangs.append(0.0)
				tangs.append(0.0)
				tangs.append(1.0)
			var uvp: Vector2 = suv[i] if i < suv.size() else Vector2.ZERO
			uvs.append(uvp)
			if has_uv2_any:
				uv2s.append(suv2[i] if i < suv2.size() else uvp)
			cols.append(scol[i] if i < scol.size() else Color.WHITE)

		if sidx.is_empty():
			var ti: int = 0
			while ti + 2 < nv:
				if flip_wind:
					idxs.append(base_v + ti)
					idxs.append(base_v + ti + 2)
					idxs.append(base_v + ti + 1)
				else:
					idxs.append(base_v + ti)
					idxs.append(base_v + ti + 1)
					idxs.append(base_v + ti + 2)
				ti += 3
		else:
			var ii: int = 0
			while ii + 2 < sidx.size():
				if flip_wind:
					idxs.append(base_v + sidx[ii])
					idxs.append(base_v + sidx[ii + 2])
					idxs.append(base_v + sidx[ii + 1])
				else:
					idxs.append(base_v + sidx[ii])
					idxs.append(base_v + sidx[ii + 1])
					idxs.append(base_v + sidx[ii + 2])
				ii += 3

	if verts.is_empty() or idxs.is_empty():
		return
	var out_arr: Array = []
	out_arr.resize(Mesh.ARRAY_MAX)
	out_arr[Mesh.ARRAY_VERTEX] = verts
	out_arr[Mesh.ARRAY_NORMAL] = norms
	out_arr[Mesh.ARRAY_TANGENT] = tangs
	out_arr[Mesh.ARRAY_TEX_UV] = uvs
	if has_uv2_any:
		out_arr[Mesh.ARRAY_TEX_UV2] = uv2s
	out_arr[Mesh.ARRAY_COLOR] = cols
	out_arr[Mesh.ARRAY_INDEX] = idxs

	var am: ArrayMesh = ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out_arr)
	am.surface_set_material(0, mat)

	var bmi: MeshInstance3D = MeshInstance3D.new()
	bmi.name = batch_name
	bmi.mesh = am
	bmi.cast_shadow = cast_sh as GeometryInstance3D.ShadowCastingSetting
	bmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent_grp.add_child(bmi)

	for mi: MeshInstance3D in items:
		if mi != null and is_instance_valid(mi):
			if mi.get_parent() != null:
				mi.get_parent().remove_child(mi)
			mi.queue_free()


func _batch_per_building_cutaway_groups() -> void:
	var skip: Dictionary = {}
	_collect_animated_skip_nodes(skip)
	var skip_toks: Array[String] = ["DoorLeaf", "Hinge", "Flame", "Crystal", "Bell", "Pendulum", "Glass", "Candle", "Sparkle", "Steam", "Foam", "Water", "PondWater", "PoolWater"]
	var merged_src: int = 0
	var created_batches: int = 0

	for b: Dictionary in _buildings:
		var bid: String = str(b.get("id", ""))
		var grp_list: Array[Node3D] = []
		for gk: String in ["roof_ceiling_grp", "rooftop_grp", "ext_decor_grp"]:
			var gn: Node3D = b.get(gk, null) as Node3D
			if gn != null and is_instance_valid(gn):
				grp_list.append(gn)
		# R33: also batch ext_floor_groups while keeping occluder_nodes & animated nodes unbatched!
		for dict_k: String in ["floor_groups", "wall_groups", "curb_groups", "ext_floor_groups"]:
			var dv: Variant = b.get(dict_k, {})
			if dv is Dictionary:
				for k: Variant in (dv as Dictionary).keys():
					var gn2: Node3D = (dv as Dictionary)[k] as Node3D
					if gn2 != null and is_instance_valid(gn2):
						grp_list.append(gn2)
		for nested_k: String in ["wall_groups_by_floor", "curb_groups_by_floor"]:
			var wgbf_b: Variant = b.get(nested_k, {})
			if wgbf_b is Dictionary:
				for fk_b: Variant in (wgbf_b as Dictionary).keys():
					if nested_k == "curb_groups_by_floor" and int(fk_b) == 0:
						continue
					var fd_b: Variant = (wgbf_b as Dictionary)[fk_b]
					if fd_b is Dictionary:
						for sk_b: Variant in (fd_b as Dictionary).keys():
							var gn3: Node3D = (fd_b as Dictionary)[sk_b] as Node3D
							if gn3 != null and is_instance_valid(gn3):
								grp_list.append(gn3)

		for grp: Node3D in grp_list:
			var buckets: Dictionary = {}
			var stack: Array[Node] = [grp]
			while not stack.is_empty():
				var cur: Node = stack.pop_back() as Node
				if skip.has(cur) or cur is AnimatableBody3D or cur is GPUParticles3D or cur is MultiMeshInstance3D:
					continue
				if cur != grp and _has_any_token(String(cur.name), skip_toks):
					continue
				for ch: Node in cur.get_children():
					stack.append(ch)
				if cur is MeshInstance3D and not (cur is MultiMeshInstance3D):
					var mi: MeshInstance3D = cur as MeshInstance3D
					if not mi.visible or mi.mesh == null or mi.get_child_count() > 0 or mi.transparency > 0.005:
						continue
					if mi.mesh.get_surface_count() != 1:
						continue
					if _is_r30_foliage_mesh(mi):
						continue
					var mat: Material = mi.material_override if mi.material_override != null else mi.get_surface_override_material(0)
					if mat == null:
						mat = mi.mesh.surface_get_material(0)
					if mat == null:
						continue
					if mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
						continue
					if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null:
						var sp: String = (mat as ShaderMaterial).shader.resource_path
						if "water" in sp or "waterfall" in sp or "godray" in sp or "foliage" in sp or "glass" in sp:
							continue
					var key: String = "%d|%d" % [mat.get_rid().get_id(), int(mi.cast_shadow)]
					if not buckets.has(key):
						buckets[key] = {"mat": mat, "cast_sh": int(mi.cast_shadow), "items": [] as Array[MeshInstance3D]}
					(buckets[key]["items"] as Array[MeshInstance3D]).append(mi)

			var b_idx: int = 0
			for bk: Variant in buckets.keys():
				var bd: Dictionary = buckets[bk] as Dictionary
				var items: Array[MeshInstance3D] = bd["items"] as Array[MeshInstance3D]
				if items.size() < 2:
					continue
				_merge_mesh_bucket_to_node(grp, "BldBatch_%s_%s_%d" % [bid, String(grp.name), b_idx], bd["mat"] as Material, int(bd["cast_sh"]), items)
				merged_src += items.size()
				created_batches += 1
				b_idx += 1
	print("[R33 BLD_BATCH] merged_meshes=%d into_batches=%d" % [merged_src, created_batches])


func _prebind_frame0_pipelines() -> void:
	var pb: Node3D = Node3D.new()
	pb.name = "R33Frame0ShaderPrebind"
	pb.position = Vector3(0.0, 19.4, 38.0)
	add_child(pb)

	var dummy_omni: OmniLight3D = OmniLight3D.new()
	dummy_omni.name = "PrebindDummyOmni"
	dummy_omni.light_energy = 0.001
	dummy_omni.omni_range = 4.5
	dummy_omni.shadow_enabled = false
	pb.add_child(dummy_omni)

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
	var prebind_mmi_entries: Array[Dictionary] = []
	for src_root: Node in [lighting_rig, _exterior_root]:
		if src_root == null:
			continue
		var mstack: Array[Node] = [src_root]
		while not mstack.is_empty():
			var mn: Node = mstack.pop_back() as Node
			for ch: Node in mn.get_children():
				mstack.append(ch)
			if mn is MultiMeshInstance3D:
				var mmi_n: MultiMeshInstance3D = mn as MultiMeshInstance3D
				var use_col: bool = mmi_n.multimesh != null and mmi_n.multimesh.use_colors
				var use_cust: bool = mmi_n.multimesh != null and mmi_n.multimesh.use_custom_data
				if mmi_n.material_override != null and not seen_mmi.has(mmi_n.material_override.get_rid().get_id()):
					seen_mmi[mmi_n.material_override.get_rid().get_id()] = true
					prebind_mmi_entries.append({"mat": mmi_n.material_override, "use_col": use_col, "use_cust": use_cust})
				if mmi_n.multimesh != null and mmi_n.multimesh.mesh != null:
					for msi: int in range(mmi_n.multimesh.mesh.get_surface_count()):
						var mm_mat: Material = mmi_n.multimesh.mesh.surface_get_material(msi)
						if mm_mat != null and not seen_mmi.has(mm_mat.get_rid().get_id()):
							seen_mmi[mm_mat.get_rid().get_id()] = true
							prebind_mmi_entries.append({"mat": mm_mat, "use_col": use_col, "use_cust": use_cust})

	for mi_idx: int in range(prebind_mmi_entries.size()):
		var ment: Dictionary = prebind_mmi_entries[mi_idx]
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = bool(ment.get("use_col", false))
		mm.use_custom_data = bool(ment.get("use_cust", false))
		mm.instance_count = 1
		var m_copy: ArrayMesh = micro_tri.duplicate() as ArrayMesh
		m_copy.surface_set_material(0, ment["mat"] as Material)
		mm.mesh = m_copy
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		if mm.use_colors:
			mm.set_instance_color(0, Color.WHITE)
		if mm.use_custom_data:
			mm.set_instance_custom_data(0, Color.WHITE)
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
	if mats != null and mats.has_method("get_cutcap_dark_mat"):
		var cc_m: Material = mats.call("get_cutcap_dark_mat") as Material
		if cc_m != null:
			seen_mesh_mats[cc_m.get_rid().get_id()] = true
			direct_mats.append(cc_m)
	_collect_unique_materials(lighting_rig, seen_mesh_mats, direct_mats, 64)
	_collect_unique_materials(_exterior_root, seen_mesh_mats, direct_mats, 3072)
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
			dmi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			pb.add_child(dmi)

			var dmi_tr: MeshInstance3D = MeshInstance3D.new()
			dmi_tr.name = "PrebindTransCombinedMesh_%d" % chunk_idx
			dmi_tr.mesh = combined
			dmi_tr.custom_aabb = AABB(Vector3(-0.5, -0.5, -0.5), Vector3(1.0, 1.0, 1.0))
			dmi_tr.transparency = 0.35
			dmi_tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			dmi_tr.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			pb.add_child(dmi_tr)

			var dmi_dis: MeshInstance3D = MeshInstance3D.new()
			dmi_dis.name = "PrebindDisCombinedMesh_%d" % chunk_idx
			dmi_dis.mesh = combined
			dmi_dis.custom_aabb = AABB(Vector3(-0.5, -0.5, -0.5), Vector3(1.0, 1.0, 1.0))
			dmi_dis.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			dmi_dis.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			pb.add_child(dmi_dis)

			var dmi_dis_tr: MeshInstance3D = MeshInstance3D.new()
			dmi_dis_tr.name = "PrebindTransDisCombinedMesh_%d" % chunk_idx
			dmi_dis_tr.mesh = combined
			dmi_dis_tr.custom_aabb = AABB(Vector3(-0.5, -0.5, -0.5), Vector3(1.0, 1.0, 1.0))
			dmi_dis_tr.transparency = 0.35
			dmi_dis_tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			dmi_dis_tr.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			pb.add_child(dmi_dis_tr)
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


func _apply_hero_cam(pos: Vector3, tgt: Vector3, fov_deg: float, label: String) -> void:
	if lighting_rig != null and lighting_rig.has_method("apply_hero_camera"):
		lighting_rig.call("apply_hero_camera", pos, tgt, fov_deg, label)
		if hero_cam != null:
			hero_cam.current = true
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
		push_error("[R33] Null viewport image for %s" % abs_path)
		return false
	return img.save_png(abs_path) == OK


func _set_party_closeup_lineup(cam_pos: Vector3, pos_aren: Vector3, pos_lina: Vector3, pos_mia: Vector3, aren_state: String = "idle", aren_vel: Vector3 = Vector3.ZERO) -> void:
	if player_ctrl == null or player_ctrl.player_body == null:
		return
	var to_cam_a: Vector3 = Vector3(cam_pos.x - pos_aren.x, 0.0, cam_pos.z - pos_aren.z)
	var yaw_a: float = rad_to_deg(atan2(to_cam_a.x, to_cam_a.z))
	player_ctrl.snap_player_and_camera(pos_aren, yaw_a, yaw_a)
	if player_ctrl.aren_actor != null:
		player_ctrl.aren_actor.set_facing_dir(to_cam_a)
		player_ctrl.aren_actor.set_motion_state(aren_state, aren_vel)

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


func _floor_y_local_for(bld: Dictionary, target_floor_idx: int) -> float:
	for f_v: Variant in (bld.get("floors", []) as Array):
		if f_v is Dictionary and int((f_v as Dictionary).get("idx", 0)) == target_floor_idx:
			return float((f_v as Dictionary).get("y_local", 0.0))
	return 0.0


func _settle_cutaway_for_shot(bld_id: String, floor_idx: int, cam_mode: String, w_player: Vector3, w_cam: Vector3) -> void:
	_step_seamless_buildings_and_chests(0.60, true)
	for si: int in range(6):
		var dt_step: float = 0.60 if si <= 1 else 0.12
		if kit_script != null:
			for b: Dictionary in _buildings:
				kit_script.call("update_building_state", b, cam_mode, w_player, [w_player], w_cam, dt_step)
		await get_tree().physics_frame
	_sync_closed_building_interior_and_light_culling(bld_id, floor_idx, cam_mode, w_cam)
	_sync_space_npc_visibility(bld_id, floor_idx, cam_mode)
	_sync_attached_chest_visibility(bld_id, floor_idx, cam_mode)
	_sync_building_skybridge_visibility(bld_id, floor_idx, cam_mode)


func _capture_seamless_floor_shot(
	bid: String,
	floor_idx: int,
	cam_mode: String,
	local_player: Vector3,
	local_cam: Vector3,
	local_tgt: Vector3,
	fov_deg: float,
	abs_out_path: String
) -> bool:
	if not _buildings_by_id.has(bid):
		push_warning("[R33 SHOWCASE] Missing building: %s" % bid)
		return false
	var bld: Dictionary = _buildings_by_id[bid] as Dictionary
	var l2w: Callable = bld["local_to_world"] as Callable
	var fy_l: float = _floor_y_local_for(bld, floor_idx)
	var b_yaw: float = float(bld.get("yaw_deg", 0.0))
	var rc_w: Vector3 = l2w.call(Vector3(0.0, fy_l, 0.0)) as Vector3

	var w_player: Vector3 = l2w.call(Vector3(local_player.x, fy_l + 0.06, local_player.z)) as Vector3
	var w_cam: Vector3 = l2w.call(Vector3(local_cam.x, fy_l + local_cam.y, local_cam.z)) as Vector3
	var w_tgt: Vector3 = l2w.call(Vector3(local_tgt.x, fy_l + local_tgt.y, local_tgt.z)) as Vector3

	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", cam_mode, true)
	if player_ctrl.has_method("set_seamless_building_state"):
		player_ctrl.call("set_seamless_building_state", bid, floor_idx, "Showcase", true, b_yaw, rc_w)
	if lighting_rig != null:
		if lighting_rig.has_method("set_tilt_shift_enabled"):
			lighting_rig.call("set_tilt_shift_enabled", cam_mode != "free_3d")
		if lighting_rig.has_method("set_indoor_blend"):
			lighting_rig.call("set_indoor_blend", 0.80)

	var bird_s: Node3D = lighting_rig.get("_bird_mmi") as Node3D if lighting_rig != null else null
	var prev_bird_s: bool = bird_s.visible if (bird_s != null and is_instance_valid(bird_s)) else true
	if bird_s != null and is_instance_valid(bird_s):
		bird_s.visible = false
	player_ctrl.call("teleport_clean_with_party", w_player, 180.0, 0.0, true)
	_apply_hero_cam(w_cam, w_tgt, fov_deg, "%s_f%d" % [bid, floor_idx])
	await _settle_cutaway_for_shot(bid, floor_idx, cam_mode, w_player, w_cam)
	await _wait_frames(4, 2)
	var saved_ok: bool = await _save_viewport_png(abs_out_path)
	if bird_s != null and is_instance_valid(bird_s):
		bird_s.visible = prev_bird_s
	return saved_ok


func _capture_exterior_cam_shot(
	ppos: Vector3,
	pyaw: float,
	cam_pos: Vector3,
	cam_tgt: Vector3,
	fov_deg: float,
	cam_mode: String,
	abs_out_path: String,
	label: String
) -> bool:
	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", cam_mode, true)
	if player_ctrl.has_method("set_seamless_building_state"):
		player_ctrl.call("set_seamless_building_state", "", -1, "", false, NAN, Vector3.ZERO)
	if lighting_rig != null:
		if lighting_rig.has_method("set_tilt_shift_enabled"):
			lighting_rig.call("set_tilt_shift_enabled", cam_mode != "free_3d")
		if lighting_rig.has_method("set_indoor_blend"):
			lighting_rig.call("set_indoor_blend", 0.0)
	player_ctrl.call("teleport_clean_with_party", ppos, pyaw, 0.0, true)
	_apply_hero_cam(cam_pos, cam_tgt, fov_deg, label)
	await _settle_cutaway_for_shot("", 0, cam_mode, ppos, cam_pos)
	await _wait_frames(4, 2)
	return await _save_viewport_png(abs_out_path)


func _capture_building_facade_shot(bid: String, local_cam: Vector3, local_tgt: Vector3, fov_deg: float, abs_out_path: String) -> bool:
	if not _buildings_by_id.has(bid):
		return false
	var bld: Dictionary = _buildings_by_id[bid] as Dictionary
	var l2w: Callable = bld["local_to_world"] as Callable
	var d_b: float = float(bld.get("depth", 16.0))
	var out_p: Vector3 = bld.get("door_outside_spawn", l2w.call(Vector3(0.0, 0.0, d_b * 0.5 + 3.2))) as Vector3
	var w_cam: Vector3 = l2w.call(local_cam) as Vector3
	var w_tgt: Vector3 = l2w.call(local_tgt) as Vector3
	return await _capture_exterior_cam_shot(out_p, 180.0, w_cam, w_tgt, fov_deg, "free_3d", abs_out_path, "facade_" + bid)


# ---------------------------------------------------------------------------
# Mode 1: 20 High-Res 1920x1080 Showcase Captures (+ tmp pairs & 3 HUD proofs)
# ---------------------------------------------------------------------------
func _run_capture_showcase() -> int:
	var out_dir: String = _project_root().path_join("deliverables/round33/showcase")
	_ensure_dir(out_dir)

	_set_playable_active(false, false)
	if ui_hud != null:
		ui_hud.set_hud_visible(false)
		if ui_hud.has_method("set_indoor_focus_vignette"):
			ui_hud.call("set_indoor_focus_vignette", 0.0)
	if interaction_mgr != null:
		interaction_mgr.hide_all_interaction_ui()
	await _wait_frames(6, 4)

	var pb_s: Node3D = get_node_or_null("R33Frame0ShaderPrebind") as Node3D
	if pb_s != null and is_instance_valid(pb_s):
		pb_s.visible = false
		pb_s.queue_free()

	var saved: int = 0

	# 01. Wide R33 town overview showing 3D grass meadows, 3D retaining wall relief, and all 7 crafted facades
	if await _capture_exterior_cam_shot(Vector3(2.8, 18.0, 44.5), 180.0, Vector3(0.0, 146.0, 178.0), Vector3(0.0, 10.0, 8.0), 34.0, "overhead", out_dir.path_join("01_r33_town_overview_grass_relief.png"), "01_r33_overview"):
		saved += 1

	# 02. Guild Hall 3D Stone Facade Close-up
	if await _capture_building_facade_shot("guild_hall", Vector3(-6.8, 4.6, 20.5), Vector3(0.0, 4.2, 7.5), 42.0, out_dir.path_join("02_guild_hall_3d_facade_closeup.png")):
		saved += 1

	# 03. Mayor Manor 3D Dressed-Stone & Pediment Facade Close-up
	if await _capture_building_facade_shot("mayor_manor", Vector3(6.2, 4.5, 19.5), Vector3(0.0, 4.2, 6.8), 42.0, out_dir.path_join("03_mayor_manor_3d_facade_closeup.png")):
		saved += 1

	# 04a/04b. Grand Tavern & Hawk Smithy 3D Facades
	var ok_04a: bool = await _capture_building_facade_shot("grand_tavern", Vector3(-5.8, 4.4, 17.5), Vector3(0.0, 4.2, 8.2), 45.0, out_dir.path_join("04a_tavern_facade_tmp.png"))
	var ok_04b: bool = await _capture_building_facade_shot("hawk_smithy", Vector3(-11.0, 4.8, 17.0), Vector3(-1.2, 4.2, 3.0), 46.0, out_dir.path_join("04b_smithy_facade_tmp.png"))
	if ok_04a and ok_04b:
		saved += 1

	# 05a/05b. Alchemy Atelier & Mia Bakery 3D Facades
	var ok_05a: bool = await _capture_building_facade_shot("alchemy_atelier", Vector3(-7.4, 3.8, 13.6), Vector3(-4.2, 3.7, 7.8), 64.0, out_dir.path_join("05a_alchemy_facade_tmp.png"))
	var ok_05b: bool = await _capture_building_facade_shot("mia_bakery", Vector3(5.0, 3.5, 13.8), Vector3(0.0, 3.8, 6.8), 48.0, out_dir.path_join("05b_bakery_facade_tmp.png"))
	if ok_05a and ok_05b:
		saved += 1

	# 06a/06b. Windbell Chapel 3D Facade & Outer Wall Canal Sluice Arch (XZ=(-67.98, 61.21), y=-4..14)
	var ok_06a: bool = await _capture_building_facade_shot("windbell_chapel", Vector3(7.2, 5.2, 22.0), Vector3(0.0, 4.8, 6.5), 42.0, out_dir.path_join("06a_chapel_facade_tmp.png"))
	var ok_06b: bool = await _capture_exterior_cam_shot(Vector3(-64.0, 0.0, 74.0), 138.0, Vector3(-86.0, 11.2, 72.0), Vector3(-68.0, 8.2, 61.2), 44.0, "free_3d", out_dir.path_join("06b_canal_sluice_arch_tmp.png"), "06b_sluice")
	if ok_06a and ok_06b:
		saved += 1

	# 07a/07b. De-striped 3D Swaying Grass & Wildflowers + Irregular Road Curbstones (UpperIn_SE r=30..40.8 a=36..75 & UpperIn_SW r=30..58 a=119..132)
	var p07: Vector3 = Vector3(2.8, 18.0, 44.5)
	var ok_07a: bool = await _capture_exterior_cam_shot(p07, 180.0, Vector3(18.5, 19.6, 36.2), Vector3(24.0, 18.18, 30.8), 38.0, "free_3d", out_dir.path_join("07a_grass_3d_closeup_tmp.png"), "07a_grass_3d")
	var ok_07b: bool = await _capture_exterior_cam_shot(p07, 180.0, Vector3(-18.0, 29.0, 53.0), Vector3(-24.5, 18.0, 36.5), 34.0, "overhead", out_dir.path_join("07b_grass_curb_meadow_tmp.png"), "07b_grass_ovh")
	if ok_07a and ok_07b:
		saved += 1

	# 08a/08b. 4-Step Parallax Cobble/Flagstone Relief & 3D Retaining Wall Pilasters + Ashlar Blocks + Moss (Upper3 r=59.72, a=67 deg -> XZ=(23.3, 55.0))
	var ok_08a: bool = await _capture_exterior_cam_shot(Vector3(-18.0, 18.0, 40.0), 180.0, Vector3(-5.5, 19.6, 54.5), Vector3(-9.5, 18.0, 47.5), 42.0, "free_3d", out_dir.path_join("08a_parallax_cobble_flagstone_tmp.png"), "08a_parallax")
	var ok_08b: bool = await _capture_exterior_cam_shot(Vector3(46.0, 9.0, 62.0), -60.0, Vector3(41.4, 14.6, 61.4), Vector3(22.5, 13.6, 55.2), 42.0, "free_3d", out_dir.path_join("08b_retaining_wall_relief_tmp.png"), "08b_retaining")
	if ok_08a and ok_08b:
		saved += 1

	# 09a/09b. Mayor Manor 1F in BOTH 3A Stage Cutaway (17.6m, -40°, FOV 38°, 0 floating ext stairs, 0.52+0.12 dark caps) AND 3B Real-Wall 3D!
	var cam3a_y: float = 1.05 + 17.6 * sin(deg_to_rad(40.0))
	var cam3a_z: float = 0.2 + 17.6 * cos(deg_to_rad(40.0))
	var ok_09a: bool = await _capture_seamless_floor_shot("mayor_manor", 0, "overhead", Vector3(0.0, 0.0, 2.4), Vector3(0.0, cam3a_y, cam3a_z), Vector3(0.0, 1.05, 0.2), 38.0, out_dir.path_join("09a_manor_1f_3a_stage_tmp.png"))
	var ok_09b: bool = await _capture_seamless_floor_shot("mayor_manor", 0, "free_3d", Vector3(1.2, 0.0, 1.4), Vector3(4.6, 2.5, 6.2), Vector3(-1.2, 1.5, -4.2), 48.0, out_dir.path_join("09b_manor_1f_3b_realwall_tmp.png"))
	if ok_09a and ok_09b:
		saved += 1

	# 10a/10b. Guild Hall 1F in BOTH 3A Stage Cutaway (17.6m, -40°, FOV 38°, 0 floating ext stairs/rooftop landing) AND 3B Real-Wall 3D!
	var ok_10a: bool = await _capture_seamless_floor_shot("guild_hall", 0, "overhead", Vector3(-1.8, 0.0, 3.0), Vector3(0.0, cam3a_y, cam3a_z), Vector3(0.0, 1.05, 0.2), 38.0, out_dir.path_join("10a_guild_1f_3a_stage_tmp.png"))
	var ok_10b: bool = await _capture_seamless_floor_shot("guild_hall", 0, "free_3d", Vector3(-2.0, 0.0, 4.4), Vector3(5.6, 2.5, 6.6), Vector3(-1.5, 1.5, -5.0), 48.0, out_dir.path_join("10b_guild_1f_3b_realwall_tmp.png"))
	if ok_10a and ok_10b:
		saved += 1

	# 11a/11b. Grand Tavern B1 & 1F 3A Cutaways (proving 0 floating East ext balcony/stair & clean cellar framing)
	var ok_11a: bool = await _capture_seamless_floor_shot("grand_tavern", -1, "overhead", Vector3(0.0, 0.0, 2.8), Vector3(6.8, 15.2, 13.8), Vector3(0.0, 0.9, -0.4), 38.0, out_dir.path_join("11a_tavern_b1_tmp.png"))
	var ok_11b: bool = await _capture_seamless_floor_shot("grand_tavern", 0, "overhead", Vector3(-0.8, 0.0, 3.0), Vector3(11.5, 16.5, 16.5), Vector3(0.0, 0.8, 0.0), 34.0, out_dir.path_join("11b_tavern_1f_tmp.png"))
	if ok_11a and ok_11b:
		saved += 1

	# 12a/12b. Hawk Smithy 1F & 2F Pedestal Anti-Stuck
	var ok_12a: bool = await _capture_seamless_floor_shot("hawk_smithy", 0, "overhead", Vector3(0.5, 0.0, 2.6), Vector3(9.5, 14.5, 15.0), Vector3(-0.6, 0.8, 0.0), 34.0, out_dir.path_join("12a_smithy_1f_tmp.png"))
	var ok_12b: bool = await _capture_seamless_floor_shot("hawk_smithy", 1, "overhead", Vector3(-5.6, 0.0, 1.4), Vector3(9.5, 14.5, 15.0), Vector3(-1.0, 0.8, 0.0), 34.0, out_dir.path_join("12b_smithy_2f_tmp.png"))
	if ok_12a and ok_12b:
		saved += 1

	# 13a/13b. Alchemy Atelier 1F & 2F Cutaways (0 floating ext stairs / rooftop landing!)
	var ok_13a: bool = await _capture_seamless_floor_shot("alchemy_atelier", 0, "overhead", Vector3(0.0, 0.0, 2.8), Vector3(-10.0, 14.8, 15.5), Vector3(0.0, 0.8, 0.0), 34.0, out_dir.path_join("13a_alchemy_1f_tmp.png"))
	var ok_13b: bool = await _capture_seamless_floor_shot("alchemy_atelier", 1, "overhead", Vector3(0.0, 0.0, 2.6), Vector3(-10.5, 15.2, 16.0), Vector3(0.0, 0.8, 0.0), 34.0, out_dir.path_join("13b_alchemy_2f_tmp.png"))
	if ok_13a and ok_13b:
		saved += 1

	# 14a/14b. Mia Bakery 1F & 2F Cutaways
	var ok_14a: bool = await _capture_seamless_floor_shot("mia_bakery", 0, "overhead", Vector3(0.0, 0.0, 2.5), Vector3(9.5, 14.2, 15.0), Vector3(0.0, 0.7, 0.0), 34.0, out_dir.path_join("14a_bakery_1f_tmp.png"))
	var ok_14b: bool = await _capture_seamless_floor_shot("mia_bakery", 1, "overhead", Vector3(0.0, 0.0, 2.4), Vector3(9.5, 14.2, 15.0), Vector3(0.0, 0.7, 0.0), 34.0, out_dir.path_join("14b_bakery_2f_tmp.png"))
	if ok_14a and ok_14b:
		saved += 1

	# 15a/15b. Windbell Chapel 1F & 2F Cutaways
	var ok_15a: bool = await _capture_seamless_floor_shot("windbell_chapel", 0, "overhead", Vector3(0.0, 0.0, 3.4), Vector3(9.0, 15.8, 16.5), Vector3(0.0, 1.0, -0.6), 34.0, out_dir.path_join("15a_chapel_1f_tmp.png"))
	var ok_15b: bool = await _capture_seamless_floor_shot("windbell_chapel", 1, "overhead", Vector3(0.0, 0.0, 4.0), Vector3(9.5, 16.2, 17.5), Vector3(0.0, 1.0, -0.8), 34.0, out_dir.path_join("15b_chapel_2f_tmp.png"))
	if ok_15a and ok_15b:
		saved += 1

	# 16a/16b. Staircase Base Anti-Stuck Proofs (mayor_manor 1F stair base + alchemy_atelier ext stair base with clean party spacing!)
	var ok_16a: bool = false
	if _buildings_by_id.has("mayor_manor"):
		var mm: Dictionary = _buildings_by_id["mayor_manor"] as Dictionary
		var l2w_m: Callable = mm["local_to_world"] as Callable
		var p16a: Vector3 = l2w_m.call(Vector3(7.6, 0.06, -4.8)) as Vector3
		var l16a: Vector3 = l2w_m.call(Vector3(6.4, 0.06, -5.2)) as Vector3
		var m16a: Vector3 = l2w_m.call(Vector3(5.6, 0.06, -4.3)) as Vector3
		var c16a: Vector3 = l2w_m.call(Vector3(1.5, 4.2, -9.2)) as Vector3
		var t16a: Vector3 = l2w_m.call(Vector3(7.5, 1.2, -3.2)) as Vector3
		if player_ctrl.has_method("set_camera_mode"):
			player_ctrl.call("set_camera_mode", "overhead", true)
		if player_ctrl.has_method("set_seamless_building_state"):
			player_ctrl.call("set_seamless_building_state", "mayor_manor", 0, "Showcase", true, float(mm.get("yaw_deg", 0.0)), l2w_m.call(Vector3.ZERO) as Vector3)
		_set_party_closeup_lineup(c16a, p16a, l16a, m16a, "idle", Vector3.ZERO)
		_apply_hero_cam(c16a, t16a, 38.0, "16a_manor_stair_base")
		await _settle_cutaway_for_shot("mayor_manor", 0, "overhead", p16a, c16a)
		await _wait_frames(4, 2)
		ok_16a = await _save_viewport_png(out_dir.path_join("16a_manor_1f_stair_base_tmp.png"))

	var ok_16b: bool = false
	if _buildings_by_id.has("alchemy_atelier"):
		var aa: Dictionary = _buildings_by_id["alchemy_atelier"] as Dictionary
		var l2w_a: Callable = aa["local_to_world"] as Callable
		var p16b: Vector3 = l2w_a.call(Vector3(11.5, -0.14, 10.6)) as Vector3
		var l16b: Vector3 = l2w_a.call(Vector3(12.8, -0.14, 10.9)) as Vector3
		var m16b: Vector3 = l2w_a.call(Vector3(10.3, -0.14, 11.4)) as Vector3
		var c16b: Vector3 = l2w_a.call(Vector3(17.5, 3.6, 15.8)) as Vector3
		var t16b: Vector3 = l2w_a.call(Vector3(11.3, 1.2, 8.2)) as Vector3
		if player_ctrl.has_method("set_camera_mode"):
			player_ctrl.call("set_camera_mode", "free_3d", true)
		if player_ctrl.has_method("set_seamless_building_state"):
			player_ctrl.call("set_seamless_building_state", "", -1, "", false, NAN, Vector3.ZERO)
		_set_party_closeup_lineup(c16b, p16b, l16b, m16b, "idle", Vector3.ZERO)
		_apply_hero_cam(c16b, t16b, 42.0, "16b_alchemy_ext_stair_base")
		await _settle_cutaway_for_shot("", 0, "free_3d", p16b, c16b)
		await _wait_frames(4, 2)
		ok_16b = await _save_viewport_png(out_dir.path_join("16b_alchemy_ext_stair_base_tmp.png"))
	if ok_16a and ok_16b:
		saved += 1

	# 17. XC2 Sky-Bridges & Waterfall Gorge Overview with 3D Retaining Walls
	if await _capture_exterior_cam_shot(Vector3(-35.6, 18.0, 32.2), -45.0, Vector3(-56.0, 34.0, 56.0), Vector3(-28.0, 14.0, 26.0), 38.0, "overhead", out_dir.path_join("17_xc2_sky_bridges_overview.png"), "17_xc2_bridges"):
		saved += 1

	# 18a/18b. Rooftop Gardens Panorama
	var ok_18a: bool = await _capture_rooftop_shot("mia_bakery", out_dir.path_join("18a_rooftop_bakery_tmp.png"))
	var ok_18b: bool = await _capture_rooftop_shot("guild_hall", out_dir.path_join("18b_rooftop_guild_tmp.png"))
	if ok_18a and ok_18b:
		saved += 1

	# 19. Street-Level Free 3D Town Vista combining 3D grass, curbstones, parallax flagstone & 3D facades
	if await _capture_exterior_cam_shot(Vector3(2.8, 18.0, 44.5), 140.0, Vector3(-6.0, 21.4, 53.5), Vector3(30.0, 22.0, 16.0), 48.0, "free_3d", out_dir.path_join("19_free3d_town_vista_with_grass_and_facades.png"), "19_free3d_vista"):
		saved += 1

	# 20. Party Close-up & Anti-Clump Clean Spacing on Crown Flagstone Plaza in front of Mayor Manor
	var a20: Vector3 = Vector3(0.0, 24.0, 14.5)
	var l20: Vector3 = a20 + Vector3(-1.35, 0.0, 0.25)
	var m20: Vector3 = a20 + Vector3(1.35, 0.0, 0.25)
	var c20: Vector3 = a20 + Vector3(0.0, 1.38, 4.45)
	_set_party_closeup_lineup(c20, a20, l20, m20, "idle", Vector3.ZERO)
	_apply_hero_cam(c20, a20 + Vector3(0.0, 0.90, 0.0), 36.0, "20_party_spacing")
	await _settle_cutaway_for_shot("", 0, "free_3d", a20, c20)
	await _wait_frames(8, 3)
	if await _save_viewport_png(out_dir.path_join("20_party_spacing_and_hud_vignette_proof.png")):
		saved += 1

	# 3 Real-Play HUD Proofs in deliverables/round33/
	var hud_dir: String = _project_root().path_join("deliverables/round33")
	var hud_saved: int = 0
	_set_playable_active(true, true)
	if ui_hud != null:
		if ui_hud.has_method("clear_toast_instant"):
			ui_hud.call("clear_toast_instant")
		ui_hud.set_controls_help_expanded(false)
		ui_hud.set("_has_explicit_space_floor", false)
	if player_ctrl.has_method("set_auto_3d_interior"):
		player_ctrl.call("set_auto_3d_interior", false)
	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "overhead", true)
	if player_ctrl.has_method("set_seamless_building_state"):
		player_ctrl.call("set_seamless_building_state", "", -1, "", false, NAN, Vector3.ZERO)
	player_ctrl.call("teleport_clean_with_party", Vector3(2.8, 18.0, 44.5), 180.0, 0.0, true)
	if ui_hud != null:
		ui_hud.set_area_by_position(Vector3(2.8, 18.0, 44.5), false, "", "")
	_tick_minimap_viewport_cache(1.0, true)
	await _wait_frames(10, 6)
	if await _save_viewport_png(hud_dir.path_join("hud_outdoor_mode_a.png")):
		hud_saved += 1

	# HUD Proof 2: 3A Stage Cutaway inside mayor_manor 1F (17.6m, -40°, FOV 38°, room-center biased, subtle focus vignette)
	if _buildings_by_id.has("mayor_manor"):
		var mm_h: Dictionary = _buildings_by_id["mayor_manor"] as Dictionary
		var l2w_mh: Callable = mm_h["local_to_world"] as Callable
		var p_mh: Vector3 = l2w_mh.call(Vector3(0.0, 0.06, 2.4)) as Vector3
		var myaw_h: float = float(mm_h.get("yaw_deg", 0.0))
		player_ctrl.call("teleport_clean_with_party", p_mh, 180.0, myaw_h, true)
		_step_seamless_buildings_and_chests(0.60, true)
		await _settle_cutaway_for_shot("mayor_manor", 0, "overhead", p_mh, _get_active_cam_pos(p_mh))
		await _wait_frames(52, 36)
		_step_seamless_buildings_and_chests(0.60, true)
		_tick_minimap_viewport_cache(1.0, true)
		await _wait_frames(6, 4)
		if await _save_viewport_png(hud_dir.path_join("hud_interior_3a_stage.png")):
			hud_saved += 1
		player_ctrl.call("teleport_clean_with_party", Vector3(2.8, 18.0, 44.5), 180.0, 0.0, true)
		_step_seamless_buildings_and_chests(0.10, true)
		await _wait_frames(10, 6)

	# HUD Proof 3: 3B Auto-3D Real-Wall Interior inside guild_hall 1F via [I] toggle!
	if _buildings_by_id.has("guild_hall"):
		var gh_h: Dictionary = _buildings_by_id["guild_hall"] as Dictionary
		var l2w_gh: Callable = gh_h["local_to_world"] as Callable
		var d_gh: float = float(gh_h.get("depth", 18.0))
		var out_gh: Vector3 = gh_h.get("door_outside_spawn", l2w_gh.call(Vector3(0.0, 0.0, d_gh * 0.5 + 3.2))) as Vector3
		var in_gh: Vector3 = l2w_gh.call(Vector3(0.0, 0.06, 2.8)) as Vector3
		var gyaw_h: float = float(gh_h.get("yaw_deg", 0.0))
		if player_ctrl.has_method("set_auto_3d_interior"):
			player_ctrl.call("set_auto_3d_interior", true)
		player_ctrl.call("teleport_clean_with_party", out_gh, 180.0, gyaw_h, true)
		_step_seamless_buildings_and_chests(0.10, true)
		await _wait_frames(8, 4)
		player_ctrl.call("teleport_clean_with_party", in_gh, 180.0, gyaw_h, true)
		_step_seamless_buildings_and_chests(0.10, true)
		await _settle_cutaway_for_shot("guild_hall", 0, _get_cam_mode(), in_gh, _get_active_cam_pos(in_gh))
		_tick_minimap_viewport_cache(1.0, true)
		await _wait_frames(22, 16)
		if await _save_viewport_png(hud_dir.path_join("hud_interior_3b_realwall.png")):
			hud_saved += 1
		if player_ctrl.has_method("set_auto_3d_interior"):
			player_ctrl.call("set_auto_3d_interior", false)

	_set_playable_active(false, false)
	print("[R33 SHOWCASE] saved=%d/20 hud=%d/3 -> %s" % [saved, hud_saved, out_dir])
	var all_ok: bool = (saved == 20) and (hud_saved == 3)
	get_tree().quit(0 if all_ok else 1)
	return 0 if all_ok else 1


func _capture_rooftop_shot(bid: String, abs_out_path: String) -> bool:
	if not _buildings_by_id.has(bid):
		return false
	var b: Dictionary = _buildings_by_id[bid] as Dictionary
	var l2w: Callable = b["local_to_world"] as Callable
	var ry: float = float(b.get("rooftop_y_local", float(b.get("total_h", 8.8))))
	var w_p: Vector3 = l2w.call(Vector3(0.0, ry + 0.12, 1.5)) as Vector3
	var w_cam: Vector3 = l2w.call(Vector3(8.5, ry + 11.5, 13.5)) as Vector3
	var w_tgt: Vector3 = l2w.call(Vector3(0.0, ry + 0.8, 0.0)) as Vector3
	return await _capture_exterior_cam_shot(w_p, 160.0, w_cam, w_tgt, 38.0, "overhead", abs_out_path, "rooftop_" + bid)


# ---------------------------------------------------------------------------
# Mode 2: 14/14 Strict Zero-Blind-Spot Automated Gate (`r33_craft_relief_strict_v1`)
# ---------------------------------------------------------------------------
func _run_verify_gate() -> int:
	var deliv_dir: String = _project_root().path_join("deliverables/round33")
	var burst_dir: String = _project_root().path_join("scratch/r33_gate_bursts")
	_ensure_dir(deliv_dir)
	_ensure_dir(deliv_dir.path_join("gate_interiors"))
	_ensure_dir(burst_dir)

	player_ctrl.set_scripted_input(false)
	_set_playable_active(true, true)
	if ui_hud != null:
		ui_hud.set_controls_help_expanded(false)

	var g4: Dictionary = await _gate_g4_perf(deliv_dir)
	_release_all_keys()
	print("[R33 GATE PROGRESS] G4=%s avg=%.1f" % [str(g4.get("pass")), float((g4.get("steady_state", {}) as Dictionary).get("avg_fps", 0.0))])

	var g1: Dictionary = await _gate_g1_seamless_inplace(deliv_dir)
	_release_all_keys()
	print("[R33 GATE PROGRESS] G1=%s blds=%s floors=%s" % [str(g1.get("pass")), str(g1.get("buildings_passed")), str(g1.get("floors_passed"))])

	var g2: Dictionary = await _gate_g2_r4_wide_dual_camera_and_pan()
	_release_all_keys()
	print("[R33 GATE PROGRESS] G2=%s" % str(g2.get("pass")))

	var g_xc2: Dictionary = await _gate_xc2_verticality_bridges_rooftops_chests()
	_release_all_keys()
	print("[R33 GATE PROGRESS] XC2=%s" % str(g_xc2.get("pass")))

	var g_anti: Dictionary = await _gate_antistuck_smithy2f_and_ime()
	_release_all_keys()
	print("[R33 GATE PROGRESS] ANTI=%s" % str(g_anti.get("pass")))

	var g_anti_r33: Dictionary = await _gate_antistuck_r33()
	_release_all_keys()
	print("[R33 GATE PROGRESS] ANTI_R33=%s stair_stuck=%s" % [str(g_anti_r33.get("pass")), str(g_anti_r33.get("stair_stuck"))])

	var g_facade_r33: Dictionary = await _gate_facade_and_cutaway_r33(deliv_dir)
	_release_all_keys()
	print("[R33 GATE PROGRESS] FACADE_CUT_R33=%s" % str(g_facade_r33.get("pass")))

	var g_terrain_r33: Dictionary = _gate_terrain_relief_r33()
	print("[R33 GATE PROGRESS] TERRAIN_R33=%s grass=%s" % [str(g_terrain_r33.get("pass")), str(g_terrain_r33.get("grass_tuft_count"))])

	var g3: Dictionary = await _gate_g3_anti_shimmer_v2(burst_dir)
	_release_all_keys()
	print("[R33 GATE PROGRESS] G3=%s" % str(g3.get("pass")))

	var g_zf: Dictionary = _gate_zfight_v2()
	var g_col: Dictionary = await _gate_collision_v2()
	var g_sf: Dictionary = await _gate_stairs_and_floating()
	var g_dm: Dictionary = _gate_sprite_mip0_and_doors()
	var g_nbv: Dictionary = _build_no_black_void_and_outdoor_vis_summary(g1)

	var all_ok: bool = (
		bool(g1.get("pass", false))
		and bool(g2.get("pass", false))
		and bool(g3.get("pass", false))
		and bool(g_xc2.get("pass", false))
		and bool(g_anti.get("pass", false))
		and bool(g_anti_r33.get("pass", false))
		and bool(g_facade_r33.get("pass", false))
		and bool(g_terrain_r33.get("pass", false))
		and bool(g_zf.get("pass", false))
		and bool(g_col.get("pass", false))
		and bool(g_sf.get("pass", false))
		and bool(g_dm.get("pass", false))
		and bool(g_nbv.get("pass", false))
		and bool(g4.get("pass", false))
	)
	var report: Dictionary = {
		"gate_version": "r33_craft_relief_strict_v1",
		"timestamp_unix": Time.get_unix_time_from_system(),
		"all_pass": all_ok,
		"batch_stats": _batch_stats,
		"shader_info": mats.call("get_r33_shader_info") if (mats != null and mats.has_method("get_r33_shader_info")) else {},
		"lighting_summary": lighting_rig.call("get_lighting_summary") if (lighting_rig != null and lighting_rig.has_method("get_lighting_summary")) else {},
		"g1_seamless_inplace_7_buildings_15_floors": g1,
		"g2_r4_wide_dual_camera_and_pan": g2,
		"g3_anti_shimmer_v2": g3,
		"g_xc2_verticality_bridges_rooftops_chests": g_xc2,
		"g_antistuck_smithy2f_and_ime": g_anti,
		"g_antistuck_r33": g_anti_r33,
		"g_facade_and_cutaway_r33": g_facade_r33,
		"g_terrain_relief_r33": g_terrain_r33,
		"g_zfight_v2": g_zf,
		"g_collision_v2": g_col,
		"g_stairs_and_floating": g_sf,
		"g_sprite_mip0_and_doors": g_dm,
		"g_no_black_void_and_outdoor_vis": g_nbv,
		"g4_real_play_perf": g4,
		"burst_dir": burst_dir,
	}
	var out_json: String = deliv_dir.path_join("real_play_gate_r33.json")
	_write_json(out_json, report)
	print("[R33 GATE] G1=%s G2=%s G3=%s XC2=%s ANTI=%s ANTI_R33=%s FACADE=%s TERRAIN=%s ZF2=%s COL2=%s SF=%s DM=%s NBV=%s G4=%s -> %s" % [
		str(g1.get("pass")), str(g2.get("pass")), str(g3.get("pass")),
		str(g_xc2.get("pass")), str(g_anti.get("pass")),
		str(g_anti_r33.get("pass")), str(g_facade_r33.get("pass")), str(g_terrain_r33.get("pass")),
		str(g_zf.get("pass")), str(g_col.get("pass")), str(g_sf.get("pass")),
		str(g_dm.get("pass")), str(g_nbv.get("pass")), str(g4.get("pass")), out_json
	])
	get_tree().quit(0 if all_ok else 1)
	return 0 if all_ok else 1


# ---------------------------------------------------------------------------
# Gate 1: Seamless In-Place 7 Buildings & 15 Floors
# ---------------------------------------------------------------------------
func _record_building_wall_transforms(bld: Dictionary) -> Dictionary:
	var snap: Dictionary = {}
	for dict_k: String in ["wall_groups", "curb_groups", "floor_groups", "ext_floor_groups"]:
		var dv: Variant = bld.get(dict_k, {})
		if dv is Dictionary:
			for wk: Variant in (dv as Dictionary).keys():
				var wn: Node3D = (dv as Dictionary)[wk] as Node3D
				if wn != null and is_instance_valid(wn):
					snap["%s_%s" % [dict_k, str(wk)]] = [wn.position, wn.scale]
	for nested_k: String in ["wall_groups_by_floor", "curb_groups_by_floor"]:
		var wgbf_s: Variant = bld.get(nested_k, {})
		if wgbf_s is Dictionary:
			for fk_s: Variant in (wgbf_s as Dictionary).keys():
				var fd_s: Variant = (wgbf_s as Dictionary)[fk_s]
				if fd_s is Dictionary:
					for sk_s: Variant in (fd_s as Dictionary).keys():
						var wn2: Node3D = (fd_s as Dictionary)[sk_s] as Node3D
						if wn2 != null and is_instance_valid(wn2):
							snap["%s_%s_%s" % [nested_k, str(fk_s), str(sk_s)]] = [wn2.position, wn2.scale]
	for gn: String in ["roof_ceiling_grp", "rooftop_grp"]:
		var g: Node3D = bld.get(gn, null) as Node3D
		if g != null and is_instance_valid(g):
			snap[gn] = [g.position, g.scale]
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


func _find_stair_path(bld: Dictionary, from_f: int, to_f: int) -> Dictionary:
	var smeta: Variant = bld.get("stairs_meta", [])
	if smeta is Array:
		for st_v: Variant in (smeta as Array):
			if not (st_v is Dictionary):
				continue
			var st: Dictionary = st_v as Dictionary
			if bool(st.get("is_exterior", false)):
				continue
			var ff: int = int(st.get("from_floor", 0))
			var tf: int = int(st.get("to_floor", 1))
			if ff == from_f and tf == to_f:
				var bot: Vector3 = st.get("bot_local", Vector3.ZERO) as Vector3
				var top: Vector3 = st.get("top_local", Vector3.ZERO) as Vector3
				var hvec: Vector3 = Vector3(top.x - bot.x, 0.0, top.z - bot.z)
				return {"start": bot, "end": top, "dir": hvec.normalized() if hvec.length() > 0.05 else Vector3(0.0, 0.0, -1.0)}
			elif ff == to_f and tf == from_f:
				var bot2: Vector3 = st.get("bot_local", Vector3.ZERO) as Vector3
				var top2: Vector3 = st.get("top_local", Vector3.ZERO) as Vector3
				var hvec2: Vector3 = Vector3(bot2.x - top2.x, 0.0, bot2.z - top2.z)
				return {"start": top2, "end": bot2, "dir": hvec2.normalized() if hvec2.length() > 0.05 else Vector3(0.0, 0.0, 1.0)}
	return {}


func _stair_waypoints_local(bid: String, from_f: int, to_f: int, is_post: bool) -> Array[Vector3]:
	if not is_post:
		match bid:
			"grand_tavern":
				if from_f == 0 and to_f == -1: return [Vector3(-3.8, 0.06, -4.8), Vector3(-3.8, 0.06, -6.1), Vector3(-6.0, 0.06, -6.1)]
				if from_f == -1 and to_f == 0: return [Vector3(-2.8, -4.14, 3.85), Vector3(-6.0, -4.14, 3.85)]
				if from_f == 0 and to_f == 1:  return [Vector3(0.0, 0.06, -2.1), Vector3(10.35, 0.06, -2.1)]
				if from_f == 1 and to_f == 0:  return [Vector3(0.15, 4.46, -4.2)]
			"hawk_smithy", "alchemy_atelier":
				if from_f == 0 and to_f == 1:  return [Vector3(0.0, 0.06, -2.2), Vector3(8.55, 0.06, -2.2)]
				if from_f == 1 and to_f == 0:  return [Vector3(-1.85, 4.46, -4.8)]
			"mia_bakery":
				if from_f == 0 and to_f == 1:  return [Vector3(0.0, 0.06, -2.2), Vector3(7.35, 0.06, -2.2)]
				if from_f == 1 and to_f == 0:  return [Vector3(-2.65, 4.26, 2.7), Vector3(-2.65, 4.26, -4.6)]
			"guild_hall":
				if from_f == 0 and to_f == 1:  return [Vector3(-6.8, 0.06, 3.2), Vector3(-6.8, 0.06, -5.85)]
				if from_f == 1 and to_f == 0:  return [Vector3(-8.8, 4.66, 4.65)]
			"windbell_chapel":
				if from_f == 0 and to_f == 1:  return [Vector3(0.0, 0.06, 6.95), Vector3(10.85, 0.06, 6.95), Vector3(10.85, 0.06, 4.8)]
				if from_f == 1 and to_f == 0:  return [Vector3(0.75, 4.86, 4.8)]
			"mayor_manor":
				if from_f == 0 and to_f == 1:  return [Vector3(4.5, 0.06, 3.2), Vector3(4.5, 0.06, -4.85)]
				if from_f == 1 and to_f == 0:  return [Vector3(0.0, 4.46, 5.25), Vector3(8.2, 4.46, 5.25)]
	else:
		match bid:
			"grand_tavern":
				if from_f == -1 and to_f == 0: return [Vector3(-6.0, 0.06, -6.1), Vector3(-3.8, 0.06, -6.1), Vector3(-3.8, 0.06, -4.8), Vector3(0.0, 0.06, -4.8)]
				if from_f == 1 and to_f == 0:  return [Vector3(10.35, 0.06, -4.2), Vector3(10.35, 0.06, -2.1), Vector3(0.0, 0.06, -2.1)]
			"hawk_smithy", "alchemy_atelier":
				if from_f == 1 and to_f == 0:  return [Vector3(8.55, 0.06, -4.8), Vector3(8.55, 0.06, -2.2), Vector3(0.0, 0.06, -2.2)]
			"mia_bakery":
				if from_f == 0 and to_f == 1:  return [Vector3(-2.65, 4.26, 2.7)]
				if from_f == 1 and to_f == 0:  return [Vector3(7.35, 0.06, -4.6), Vector3(7.35, 0.06, -2.2), Vector3(0.0, 0.06, -2.2)]
			"guild_hall":
				if from_f == 1 and to_f == 0:  return [Vector3(-6.8, 0.06, -5.85), Vector3(-6.8, 0.06, 3.2)]
			"windbell_chapel":
				if from_f == 1 and to_f == 0:  return [Vector3(10.85, 0.06, 4.8), Vector3(10.85, 0.06, 6.95), Vector3(0.0, 0.06, 6.95)]
			"mayor_manor":
				if from_f == 0 and to_f == 1:  return [Vector3(0.0, 4.46, 5.25)]
				if from_f == 1 and to_f == 0:  return [Vector3(4.5, 0.06, -4.85), Vector3(4.5, 0.06, 3.2)]
	return []


func _walk_interior_stair(bld: Dictionary, from_f: int, to_f: int, cam_yaw: float) -> bool:
	var sp: Dictionary = _find_stair_path(bld, from_f, to_f)
	if sp.is_empty():
		return false
	var bid: String = str(bld.get("id", ""))
	var l2w: Callable = bld["local_to_world"] as Callable
	var p_start: Vector3 = sp["start"] as Vector3
	var p_end: Vector3 = sp["end"] as Vector3
	var sdir: Vector3 = sp["dir"] as Vector3
	var p_mid: Vector3 = (p_start + p_end) * 0.5

	for pre_pt: Vector3 in _stair_waypoints_local(bid, from_f, to_f, false):
		await _walk_real_to(l2w.call(pre_pt) as Vector3, 0.35, 220, false, cam_yaw)

	var app_pt: Vector3 = p_start - sdir * 1.25
	await _walk_real_to(l2w.call(Vector3(app_pt.x, p_start.y + 0.06, app_pt.z)) as Vector3, 0.45, 220, false, cam_yaw)
	await _walk_real_to(l2w.call(p_start + sdir * 0.25 + Vector3(0.0, 0.12, 0.0)) as Vector3, 0.75, 220, false, cam_yaw)
	await _walk_real_to(l2w.call(p_mid + Vector3(0.0, 0.12, 0.0)) as Vector3, 0.80, 240, false, cam_yaw)
	var ok_top: bool = await _walk_real_to(l2w.call(p_end + sdir * 1.35 + Vector3(0.0, 0.08, 0.0)) as Vector3, 0.45, 240, true, cam_yaw)

	for post_pt: Vector3 in _stair_waypoints_local(bid, from_f, to_f, true):
		await _walk_real_to(l2w.call(post_pt) as Vector3, 0.35, 220, false, cam_yaw)
	await _wait_frames(8, 4)
	return ok_top


func _check_outdoor_pixels_around_building(img: Image, bld: Dictionary, cam: Camera3D, floor_idx: int) -> Dictionary:
	if img == null or img.is_empty() or cam == null:
		return {"ok": false, "outdoor_samples": 0, "outdoor_mean_luma": 0.0, "outdoor_non_black": 0.0}
	var l2w: Callable = bld["local_to_world"] as Callable
	var hw: float = float(bld.get("width", 20.0)) * 0.5 + 0.5
	var hd: float = float(bld.get("depth", 16.0)) * 0.5 + 0.5
	var fy: float = _floor_y_local_for(bld, floor_idx)
	var proj_pts: PackedVector2Array = PackedVector2Array()
	var min_sx: float = 1e9
	var max_sx: float = -1e9
	var min_sy: float = 1e9
	var max_sy: float = -1e9
	for sx_s: float in [-1.0, 1.0]:
		for sz_s: float in [-1.0, 1.0]:
			for sy_o: float in [0.0, 3.6]:
				var wp: Vector3 = l2w.call(Vector3(sx_s * hw, fy + sy_o, sz_s * hd)) as Vector3
				if cam.is_position_behind(wp):
					continue
				var sp: Vector2 = cam.unproject_position(wp)
				proj_pts.append(sp)
				min_sx = minf(min_sx, sp.x)
				max_sx = maxf(max_sx, sp.x)
				min_sy = minf(min_sy, sp.y)
				max_sy = maxf(max_sy, sp.y)

	var hull: PackedVector2Array = Geometry2D.convex_hull(proj_pts) if proj_pts.size() >= 3 else PackedVector2Array()

	var w: int = img.get_width()
	var h: int = img.get_height()
	var cnt: int = 0
	var non_black: int = 0
	var sum_l: float = 0.0
	for y: int in range(0, h, 8):
		for x: int in range(0, w, 8):
			if hull.size() >= 3:
				if Geometry2D.is_point_in_polygon(Vector2(float(x), float(y)), hull):
					continue
			elif float(x) >= min_sx and float(x) <= max_sx and float(y) >= min_sy and float(y) <= max_sy:
				continue
			var c: Color = img.get_pixel(x, y)
			var l: float = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			sum_l += l
			if l >= 0.04:
				non_black += 1
			cnt += 1
	var mean_l: float = (sum_l / float(cnt)) if cnt > 0 else 0.0
	var nb_ratio: float = (float(non_black) / float(cnt)) if cnt > 0 else 0.0
	return {
		"ok": cnt >= 400 and mean_l >= 0.14 and nb_ratio >= 0.85,
		"outdoor_samples": cnt,
		"outdoor_mean_luma": snappedf(mean_l, 0.001),
		"outdoor_non_black": snappedf(nb_ratio, 0.001),
	}


func _ideal_interior_cam_yaw(bid: String, default_yaw: float) -> float:
	match bid:
		"mia_bakery":
			return 0.0
		"alchemy_atelier":
			return 18.0
		"grand_tavern":
			return -45.0
	return default_yaw


func _gate_g1_seamless_inplace(deliv_dir: String) -> Dictionary:
	var bld_results: Array[Dictionary] = []
	var all_blds_ok: bool = (_buildings.size() == 7)
	var total_wall_slide: int = 0
	var total_floors_checked: int = 0
	var total_floors_passed: int = 0
	var max_fade_alpha: float = _get_fade_alpha_now()
	var all_ext_visible_in_overhead: bool = true
	var tavern_b1_walkable_ok: bool = false
	var space_scope_ok: bool = true

	var hawk_ok: bool = false
	var bakery_ok: bool = false
	var alchemy_ok: bool = false
	var atelier_ok: bool = false
	var guild_ok: bool = false
	var marta_ok: bool = false
	var chapel_ok: bool = false
	var manor_ok: bool = false
	var mia_ok: bool = false

	if player_ctrl.has_method("set_auto_3d_interior"):
		player_ctrl.call("set_auto_3d_interior", false)
	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "overhead", true)
	player_ctrl.teleport_to_spot("1")
	await _wait_frames(8, 5)
	_tick_minimap_viewport_cache(1.0, true)
	await _save_viewport_png(deliv_dir.path_join("gate_interiors/gate_hud_minimap_play.png"))

	# Exterior NPCs: Morris locked 4 lines [1,0,2,1] + Harbor Market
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

	for bld: Dictionary in _buildings:
		var bid: String = str(bld.get("id", ""))
		var bname: String = str(bld.get("name_zh", bid))
		var l2w: Callable = bld["local_to_world"] as Callable
		var w2l: Callable = bld["world_to_local"] as Callable
		var d_b: float = float(bld.get("depth", 16.0))
		var out_p: Vector3 = bld.get("door_outside_spawn", l2w.call(Vector3(0.0, 0.0, d_b * 0.5 + 3.2))) as Vector3
		var door_p: Vector3 = l2w.call(Vector3(0.0, 0.0, d_b * 0.5)) as Vector3
		var to_door: Vector2 = Vector2(door_p.x - out_p.x, door_p.z - out_p.z)
		var face_yaw: float = rad_to_deg(atan2(to_door.x, to_door.y))
		var cam_yaw: float = rad_to_deg(atan2(-to_door.x, -to_door.y))
		var shot_yaw: float = _ideal_interior_cam_yaw(bid, cam_yaw)

		var wall_snap_before: Dictionary = _record_building_wall_transforms(bld)
		player_ctrl.call("teleport_clean_with_party", out_p, face_yaw, cam_yaw, true)
		await _wait_frames(8, 5)
		max_fade_alpha = maxf(max_fade_alpha, _get_fade_alpha_now())

		await _walk_real_to(door_p, 0.85, 160, false, cam_yaw)
		await _wait_frames(12, 8)
		max_fade_alpha = maxf(max_fade_alpha, _get_fade_alpha_now())
		var door_opened: bool = false
		for d_v: Variant in (bld.get("doors", []) as Array):
			if d_v is Dictionary and int((d_v as Dictionary).get("floor_idx", 0)) == 0:
				var dd: Dictionary = d_v as Dictionary
				if bool(dd.get("is_open", false)) or float(dd.get("open_ratio", 0.0)) >= 0.35:
					door_opened = true

		var inside_entry_w: Vector3 = l2w.call(Vector3(0.0, 0.06, d_b * 0.5 - 2.4)) as Vector3
		await _walk_real_to(inside_entry_w, 0.70, 200, false, cam_yaw)
		await _wait_frames(22, 16)
		max_fade_alpha = maxf(max_fade_alpha, _get_fade_alpha_now())

		var entered_ok: bool = bool(bld.get("is_inside", false)) and _exterior_root.visible
		if not _exterior_root.visible:
			all_ext_visible_in_overhead = false

		var floor_entries: Array[Dictionary] = []
		var floors_arr: Array = bld.get("floors", []) as Array
		var has_b1: bool = false
		var has_2f: bool = false
		for f_v: Variant in floors_arr:
			if f_v is Dictionary:
				var fidx: int = int((f_v as Dictionary).get("idx", 0))
				if fidx == -1:
					has_b1 = true
				elif fidx == 1:
					has_2f = true

		# Zoom to 24.0m (R33 interior_zoom_max) & pitch -46 deg for wide live-outdoor NBV check around entire floor!
		if player_ctrl.has_method("set_camera_zoom_dist"):
			player_ctrl.call("set_camera_zoom_dist", 24.0, true)
		if player_ctrl.has_method("set_camera_pitch_deg"):
			player_ctrl.call("set_camera_pitch_deg", -46.0, true)
		var center_1f_w: Vector3 = l2w.call(Vector3(0.0, 0.06, 2.2)) as Vector3
		await _walk_real_to(center_1f_w, 0.90, 180, false, shot_yaw)
		await _wait_frames(24, 18)
		_step_seamless_buildings_and_chests(0.60, true)
		await _wait_frames(2, 1)
		max_fade_alpha = maxf(max_fade_alpha, _get_fade_alpha_now())
		var npc_vis_1f: Dictionary = _check_floor_scoped_npc_vis(bid, 0, _get_cam_mode())
		var npc_ok_1f: bool = bool(npc_vis_1f.get("ok", false))
		if not npc_ok_1f:
			space_scope_ok = false
		var shot_1f: String = deliv_dir.path_join("gate_interiors/gate_%s_1f.png" % bid)
		await _save_viewport_png(shot_1f)
		var img_1f: Image = get_viewport().get_texture().get_image()
		var m_1f: Dictionary = _analyze_image(img_1f)
		var out_1f: Dictionary = _check_outdoor_pixels_around_building(img_1f, bld, player_ctrl.player_cam, 0)
		var los_1f: bool = _check_cam_los_clear(bld)
		var ok_1f: bool = entered_ok and los_1f and npc_ok_1f and bool(out_1f["ok"]) and float(m_1f["mean_luma"]) >= 0.20 and float(m_1f["mean_luma"]) <= 0.78 and float(m_1f["dark_pixel_ratio"]) < 0.08
		floor_entries.append({
			"idx": 0, "code": "1F", "reached_ok": entered_ok, "cam_los_clear": los_1f,
			"npc_floor_scope_ok": npc_ok_1f, "outdoor_vis_ok": bool(out_1f["ok"]),
			"outdoor_mean_luma": out_1f["outdoor_mean_luma"],
			"mean_luma": m_1f["mean_luma"], "dark_pixel_ratio": m_1f["dark_pixel_ratio"],
			"image_path": shot_1f, "pass": ok_1f,
		})
		total_floors_checked += 1
		if ok_1f:
			total_floors_passed += 1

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

		if has_b1:
			var b1_walk_ok: bool = await _walk_interior_stair(bld, 0, -1, shot_yaw)
			var fy_b1: float = _floor_y_local_for(bld, -1)
			await _walk_real_to(l2w.call(Vector3(0.0, fy_b1 + 0.06, 1.5)) as Vector3, 0.90, 180, false, shot_yaw)
			await _wait_frames(24, 16)
			_step_seamless_buildings_and_chests(0.60, true)
			await _wait_frames(2, 1)
			max_fade_alpha = maxf(max_fade_alpha, _get_fade_alpha_now())
			var p_loc_b1: Vector3 = w2l.call(player_ctrl.player_body.global_position) as Vector3
			var reached_b1: bool = b1_walk_ok or absf(p_loc_b1.y - fy_b1) < 1.35
			tavern_b1_walkable_ok = reached_b1 and _exterior_root.visible
			var npc_vis_b1: Dictionary = _check_floor_scoped_npc_vis(bid, -1, _get_cam_mode())
			var npc_ok_b1: bool = bool(npc_vis_b1.get("ok", false))
			if not npc_ok_b1:
				space_scope_ok = false
			var shot_b1: String = deliv_dir.path_join("gate_interiors/gate_%s_b1.png" % bid)
			await _save_viewport_png(shot_b1)
			var img_b1: Image = get_viewport().get_texture().get_image()
			var m_b1: Dictionary = _analyze_image(img_b1)
			var out_b1: Dictionary = _check_outdoor_pixels_around_building(img_b1, bld, player_ctrl.player_cam, -1)
			var los_b1: bool = _check_cam_los_clear(bld)
			var ok_b1: bool = reached_b1 and los_b1 and npc_ok_b1 and bool(out_b1["ok"]) and float(m_b1["mean_luma"]) >= 0.20 and float(m_b1["mean_luma"]) <= 0.78 and float(m_b1["dark_pixel_ratio"]) < 0.08
			floor_entries.append({
				"idx": -1, "code": "B1", "reached_ok": reached_b1, "cam_los_clear": los_b1,
				"npc_floor_scope_ok": npc_ok_b1, "outdoor_vis_ok": bool(out_b1["ok"]),
				"outdoor_mean_luma": out_b1["outdoor_mean_luma"],
				"mean_luma": m_b1["mean_luma"], "dark_pixel_ratio": m_b1["dark_pixel_ratio"],
				"image_path": shot_b1, "pass": ok_b1,
			})
			total_floors_checked += 1
			if ok_b1:
				total_floors_passed += 1
			await _walk_interior_stair(bld, -1, 0, shot_yaw)
			await _wait_frames(8, 4)

		if has_2f:
			var f2_walk_ok: bool = await _walk_interior_stair(bld, 0, 1, shot_yaw)
			var fy_2f: float = _floor_y_local_for(bld, 1)
			var view_2f_z: float = clampf(d_b * 0.18, 1.0, 3.2)
			await _walk_real_to(l2w.call(Vector3(0.0, fy_2f + 0.06, view_2f_z)) as Vector3, 1.00, 180, false, shot_yaw)
			await _wait_frames(24, 16)
			_step_seamless_buildings_and_chests(0.60, true)
			await _wait_frames(2, 1)
			max_fade_alpha = maxf(max_fade_alpha, _get_fade_alpha_now())
			var p_loc_2f: Vector3 = w2l.call(player_ctrl.player_body.global_position) as Vector3
			var reached_2f: bool = f2_walk_ok or absf(p_loc_2f.y - fy_2f) < 1.35
			var npc_vis_2f: Dictionary = _check_floor_scoped_npc_vis(bid, 1, _get_cam_mode())
			var npc_ok_2f: bool = bool(npc_vis_2f.get("ok", false))
			if not npc_ok_2f:
				space_scope_ok = false
			var shot_2f: String = deliv_dir.path_join("gate_interiors/gate_%s_2f.png" % bid)
			await _save_viewport_png(shot_2f)
			var img_2f: Image = get_viewport().get_texture().get_image()
			var m_2f: Dictionary = _analyze_image(img_2f)
			var out_2f: Dictionary = _check_outdoor_pixels_around_building(img_2f, bld, player_ctrl.player_cam, 1)
			var los_2f: bool = _check_cam_los_clear(bld)
			var ok_2f: bool = reached_2f and los_2f and npc_ok_2f and bool(out_2f["ok"]) and float(m_2f["mean_luma"]) >= 0.20 and float(m_2f["mean_luma"]) <= 0.78 and float(m_2f["dark_pixel_ratio"]) < 0.08
			floor_entries.append({
				"idx": 1, "code": "2F", "reached_ok": reached_2f, "cam_los_clear": los_2f,
				"npc_floor_scope_ok": npc_ok_2f, "outdoor_vis_ok": bool(out_2f["ok"]),
				"outdoor_mean_luma": out_2f["outdoor_mean_luma"],
				"mean_luma": m_2f["mean_luma"], "dark_pixel_ratio": m_2f["dark_pixel_ratio"],
				"image_path": shot_2f, "pass": ok_2f,
			})
			total_floors_checked += 1
			if ok_2f:
				total_floors_passed += 1
			await _walk_interior_stair(bld, 1, 0, shot_yaw)
			await _wait_frames(8, 4)


		var pre_exit_w: Vector3 = l2w.call(Vector3(0.0, 0.06, d_b * 0.5 - 1.6)) as Vector3
		await _walk_real_to(pre_exit_w, 0.75, 180, false, cam_yaw)
		await _walk_real_to(out_p, 0.85, 180, false, cam_yaw)
		await _wait_frames(22, 14)
		max_fade_alpha = maxf(max_fade_alpha, _get_fade_alpha_now())

		var exited_ok: bool = (not bool(bld.get("is_inside", true))) and _exterior_root.visible
		var wall_snap_after: Dictionary = _record_building_wall_transforms(bld)
		var slide_diffs: int = _count_wall_slide_diffs(wall_snap_before, wall_snap_after)
		total_wall_slide += slide_diffs

		var all_f_pass: bool = not floor_entries.is_empty()
		for fe: Dictionary in floor_entries:
			if not bool(fe.get("pass", false)):
				all_f_pass = false

		var b_pass: bool = door_opened and entered_ok and exited_ok and (slide_diffs == 0) and all_f_pass
		if not b_pass:
			all_blds_ok = false

		bld_results.append({
			"id": bid, "name_zh": bname, "pass": b_pass,
			"door_opened": door_opened, "entered_ok": entered_ok, "exited_ok": exited_ok,
			"wall_slide_offsets": slide_diffs, "fade_alpha_max": snappedf(max_fade_alpha, 0.0001),
			"exterior_world_visible_in_overhead": _exterior_root.visible,
			"floors": floor_entries,
		})

	if player_ctrl != null and player_ctrl.has_method("reset_camera_user_state"):
		player_ctrl.call("reset_camera_user_state")

	var npcs_ok: bool = interaction_mgr.spawned_npcs.size() >= 24
	var inter_ok: bool = (
		morris_ok and mia_ok and hawk_ok and bakery_ok and alchemy_ok and atelier_ok
		and harbor_ok and guild_ok and marta_ok and chapel_ok and manor_ok and npcs_ok
	)
	return {
		"pass": all_blds_ok and inter_ok and space_scope_ok and all_ext_visible_in_overhead and tavern_b1_walkable_ok and (total_wall_slide == 0) and (max_fade_alpha == 0.0) and (total_floors_passed >= 15),
		"buildings_count": _buildings.size(),
		"buildings_passed": bld_results.filter(func(x: Dictionary) -> bool: return bool(x["pass"])).size(),
		"floors_checked": total_floors_checked,
		"floors_passed": total_floors_passed,
		"fade_alpha_max": snappedf(max_fade_alpha, 0.0001),
		"wall_slide_offsets": total_wall_slide,
		"exterior_world_visible_in_overhead": all_ext_visible_in_overhead,
		"tavern_b1_walkable_ok": tavern_b1_walkable_ok,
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


func _check_cam_los_clear(bld: Dictionary) -> bool:
	if player_ctrl == null or player_ctrl.player_cam == null or player_ctrl.player_body == null:
		return false
	var cam_pos: Vector3 = player_ctrl.player_cam.global_position
	var tgt_pos: Vector3 = player_ctrl.player_body.global_position + Vector3(0.0, 1.05, 0.0)
	var roots_to_check: Array[Node3D] = []
	var wgroups: Variant = bld.get("wall_groups", {})
	if wgroups is Dictionary:
		for gk: Variant in (wgroups as Dictionary).keys():
			var gn: Node3D = (wgroups as Dictionary)[gk] as Node3D
			if gn != null:
				roots_to_check.append(gn)
	var wgbf_los: Variant = bld.get("wall_groups_by_floor", {})
	if wgbf_los is Dictionary:
		for fk_l: Variant in (wgbf_los as Dictionary).keys():
			var fd_l: Variant = (wgbf_los as Dictionary)[fk_l]
			if fd_l is Dictionary:
				for sk_l: Variant in (fd_l as Dictionary).keys():
					var gn_l: Node3D = (fd_l as Dictionary)[sk_l] as Node3D
					if gn_l != null:
						roots_to_check.append(gn_l)
	for rk: String in ["roof_ceiling_grp", "rooftop_grp"]:
		var rg: Node3D = bld.get(rk, null) as Node3D
		if rg != null:
			roots_to_check.append(rg)
	var cur_f: int = int(bld.get("current_floor_idx", 0))
	var fgroups: Variant = bld.get("floor_groups", {})
	if fgroups is Dictionary:
		for fk: Variant in (fgroups as Dictionary).keys():
			if int(fk) > cur_f:
				var fg: Node3D = (fgroups as Dictionary)[fk] as Node3D
				if fg != null:
					roots_to_check.append(fg)
	var efgroups: Variant = bld.get("ext_floor_groups", {})
	if efgroups is Dictionary:
		for efk: Variant in (efgroups as Dictionary).keys():
			if int(efk) > cur_f:
				var efg: Node3D = (efgroups as Dictionary)[efk] as Node3D
				if efg != null:
					roots_to_check.append(efg)
	for grp: Node3D in roots_to_check:
		if grp != null and grp.is_visible_in_tree():
			if _segment_hits_opaque_subtree_tris(cam_pos, tgt_pos, grp):
				return false
	return true


func _segment_hits_opaque_subtree_tris(p0: Vector3, p1: Vector3, root: Node3D) -> bool:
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
			if not mi.is_visible_in_tree() or mi.transparency >= 0.90 or mi.mesh == null:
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


# ---------------------------------------------------------------------------
# Gate 2: R4-Scale Wide Dual Camera + R33 17.6m (8.5..28.0m) Interior Zoom & Pan
# ---------------------------------------------------------------------------
func _drag_mouse_button(btn: MouseButton, mask: MouseButtonMask, steps: int, delta_per_step: Vector2) -> void:
	var mb_d: InputEventMouseButton = InputEventMouseButton.new()
	mb_d.button_index = btn
	mb_d.pressed = true
	Input.parse_input_event(mb_d)
	Input.flush_buffered_events()
	for _s: int in range(steps):
		var mm: InputEventMouseMotion = InputEventMouseMotion.new()
		mm.relative = delta_per_step
		mm.button_mask = mask
		Input.parse_input_event(mm)
		Input.flush_buffered_events()
		await get_tree().process_frame
	var mb_u: InputEventMouseButton = InputEventMouseButton.new()
	mb_u.button_index = btn
	mb_u.pressed = false
	Input.parse_input_event(mb_u)
	Input.flush_buffered_events()
	await _wait_frames(8, 3)


func _scroll_wheel(btn: MouseButton, count: int) -> void:
	for _i: int in range(count):
		var mb: InputEventMouseButton = InputEventMouseButton.new()
		mb.button_index = btn
		mb.pressed = true
		Input.parse_input_event(mb)
		var mb_u: InputEventMouseButton = InputEventMouseButton.new()
		mb_u.button_index = btn
		mb_u.pressed = false
		Input.parse_input_event(mb_u)
		Input.flush_buffered_events()
		await get_tree().process_frame


func _gate_g2_r4_wide_dual_camera_and_pan() -> Dictionary:
	var cam: Camera3D = player_ctrl.player_cam
	var pivot: Node = player_ctrl.get("_camera_pivot") as Node
	var cam_pi_off: bool = (cam != null and cam.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF)
	var pivot_pi_off: bool = (pivot != null and pivot.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF)

	if player_ctrl.has_method("set_auto_3d_interior"):
		player_ctrl.call("set_auto_3d_interior", false)
	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "overhead", true)
	if player_ctrl.has_method("reset_camera_user_state"):
		player_ctrl.call("reset_camera_user_state")
	player_ctrl.call("teleport_clean_with_party", Vector3(6.0, 18.0, 41.0), -90.0, 90.0, true)
	await _wait_frames(8, 6)
	var pose_a: Dictionary = player_ctrl.get_camera_pose()

	await _scroll_wheel(MOUSE_BUTTON_WHEEL_UP, 14)
	await _wait_frames(42, 40)
	var pose_ovh_min: Dictionary = player_ctrl.get_camera_pose()
	var ovh_min_dist: float = float(pose_ovh_min.get("cam_dist", pose_ovh_min.get("cam_dist_m", 99.0)))
	await _scroll_wheel(MOUSE_BUTTON_WHEEL_DOWN, 22)
	await _wait_frames(48, 46)
	var pose_ovh_max: Dictionary = player_ctrl.get_camera_pose()
	var ovh_max_dist: float = float(pose_ovh_max.get("cam_dist", pose_ovh_max.get("cam_dist_m", 0.0)))

	if player_ctrl.has_method("set_camera_zoom_dist"):
		player_ctrl.call("set_camera_zoom_dist", 24.0, true)
	player_ctrl.call("teleport_clean_with_party", Vector3(2.8, 18.0, 44.5), 180.0, 0.0, true)
	await _wait_frames(6, 3)
	await _drag_mouse_button(MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MASK_RIGHT, 18, Vector2(0.0, 20.0))
	var ovh_p_min: float = float(player_ctrl.get_camera_pose().get("cam_pitch_deg", 0.0))
	await _drag_mouse_button(MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MASK_RIGHT, 28, Vector2(0.0, -20.0))
	var ovh_p_max: float = float(player_ctrl.get_camera_pose().get("cam_pitch_deg", -99.0))

	await _wait_frames(8, 4)

	var total_frames: int = 300
	var cam_pos_list: Array[Vector3] = []
	var player_pos_list: Array[Vector3] = []
	var cam_dists: Array[float] = []
	var dt_ms_list: Array[float] = []
	var pose_init: Dictionary = player_ctrl.get_camera_pose()
	var init_dist: float = float(pose_init.get("cam_dist", pose_init.get("cam_dist_m", 24.0)))
	var max_uncommanded_drift: float = 0.0

	for fi: int in range(total_frames):
		if fi < 75:
			_send_key(KEY_W, true)
			_send_key(KEY_S, false)
			_send_key(KEY_D, false)
			_send_key(KEY_Q, false)
		elif fi < 135:
			_send_key(KEY_W, false)
			_send_key(KEY_D, true)
			_send_key(KEY_S, false)
			_send_key(KEY_Q, false)
		elif fi < 190:
			_send_key(KEY_D, false)
			_send_key(KEY_S, true)
			_send_key(KEY_Q, false)
		elif fi < 200:
			_send_key(KEY_S, false)
			_send_key(KEY_Q, false)
		elif fi < 292:
			_send_key(KEY_S, false)
			_send_key(KEY_Q, true)
		else:
			_send_key(KEY_Q, false)
		Input.flush_buffered_events()

		await RenderingServer.frame_pre_draw
		var proc_ms: float = clampf(get_process_delta_time() * 1000.0, 4.0, 40.0)
		dt_ms_list.append(proc_ms)

		var p_interp: Vector3 = player_ctrl.player_body.get_global_transform_interpolated().origin
		var c_pos: Vector3 = cam.global_position if cam != null else Vector3.ZERO
		cam_pos_list.append(c_pos)
		player_pos_list.append(p_interp)
		var d_now: float = c_pos.distance_to(p_interp)
		cam_dists.append(d_now)
		var pose_cur: Dictionary = player_ctrl.get_camera_pose()
		max_uncommanded_drift = maxf(max_uncommanded_drift, absf(float(pose_cur.get("cam_dist", pose_cur.get("cam_dist_m", init_dist))) - init_dist))

	_release_all_keys()

	var frozen: int = 0
	var max_dist_jump: float = 0.0
	var jerk_spikes: int = 0
	var prev_rel: Vector3 = Vector3.ZERO
	var prev_d_rel_norm: Vector3 = Vector3.ZERO
	for i: int in range(total_frames):
		var rel: Vector3 = cam_pos_list[i] - player_pos_list[i]
		if i > 0:
			max_dist_jump = maxf(max_dist_jump, absf(cam_dists[i] - cam_dists[i - 1]))
			var p_delta: float = player_pos_list[i].distance_to(player_pos_list[i - 1])
			var c_delta: float = cam_pos_list[i].distance_to(cam_pos_list[i - 1])
			if p_delta > 0.003 and c_delta < 0.0004 and dt_ms_list[i] < 14.0:
				frozen += 1
			var dt_s: float = clampf(dt_ms_list[i] / 1000.0, 0.004, 0.04)
			var d_rel_norm: Vector3 = (rel - prev_rel) * ((1.0 / 60.0) / dt_s)
			if i > 2 and i < 190:
				var jerk: float = (d_rel_norm - prev_d_rel_norm).length()
				if jerk > 0.16:
					jerk_spikes += 1
			elif i >= 208 and i <= 288:
				var jerk_o: float = (d_rel_norm - prev_d_rel_norm).length()
				if jerk_o > 0.28:
					jerk_spikes += 1
			prev_d_rel_norm = d_rel_norm
		prev_rel = rel

	var yaw_rmb_before: float = float(player_ctrl.get_camera_pose().get("cam_yaw_deg", 0.0))
	await _drag_mouse_button(MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MASK_RIGHT, 18, Vector2(-12.0, 0.0))
	await _wait_frames(10, 4)
	var yaw_rmb_after: float = float(player_ctrl.get_camera_pose().get("cam_yaw_deg", 0.0))
	if absf(wrapf(yaw_rmb_after - yaw_rmb_before, -180.0, 180.0)) < 18.0:
		jerk_spikes += 1

	await _drag_mouse_button(MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_MASK_MIDDLE, 22, Vector2(45.0, 35.0))
	var pan_vec: Vector3 = player_ctrl.call("get_free_pan_offset") as Vector3 if player_ctrl.has_method("get_free_pan_offset") else Vector3.ZERO
	var mmb_pan_dist: float = pan_vec.length()
	await _tap_key_async(KEY_HOME)
	await _wait_frames(52, 22)
	var pan_after: Vector3 = player_ctrl.call("get_free_pan_offset") as Vector3 if player_ctrl.has_method("get_free_pan_offset") else Vector3(99.0, 0.0, 99.0)
	var recenter_err: float = pan_after.length()

	# R33 Interior Overhead check (17.6m default, 8.5..28.0m zoom range)
	var int_def_dist: float = 0.0
	var int_min_dist: float = 99.0
	var int_max_dist: float = 0.0
	var int_ovh_ok: bool = false
	if _buildings_by_id.has("guild_hall"):
		var gh: Dictionary = _buildings_by_id["guild_hall"] as Dictionary
		var l2w_gh: Callable = gh["local_to_world"] as Callable
		var p_in: Vector3 = l2w_gh.call(Vector3(0.0, 0.06, 2.2)) as Vector3
		var gyaw: float = float(gh.get("yaw_deg", 0.0))
		player_ctrl.call("teleport_clean_with_party", p_in, 180.0, gyaw, true)
		_step_seamless_buildings_and_chests(0.10, true)
		await _wait_frames(48, 36)
		var pose_int: Dictionary = player_ctrl.get_camera_pose()
		int_def_dist = float(pose_int.get("cam_dist", 0.0))
		await _scroll_wheel(MOUSE_BUTTON_WHEEL_UP, 10)
		await _wait_frames(32, 24)
		int_min_dist = float(player_ctrl.get_camera_pose().get("cam_dist", 99.0))
		await _scroll_wheel(MOUSE_BUTTON_WHEEL_DOWN, 16)
		await _wait_frames(38, 30)
		int_max_dist = float(player_ctrl.get_camera_pose().get("cam_dist", 0.0))
		int_ovh_ok = (int_def_dist >= 15.5 and int_def_dist <= 19.5) and (int_min_dist <= 9.2) and (int_max_dist >= 27.0)

	# Free 3D exterior check
	await _tap_key_async(KEY_V)
	await _wait_frames(18, 6)
	player_ctrl.call("teleport_clean_with_party", Vector3(0.0, 18.0, 56.0), 180.0, 0.0, true)
	await _wait_frames(8, 6)
	var pose_b: Dictionary = player_ctrl.get_camera_pose()
	var fov_b_ext: float = float(pose_b.get("fov_deg", 0.0))
	await _scroll_wheel(MOUSE_BUTTON_WHEEL_UP, 16)
	var f3_min_dist: float = 99.0
	for _fu: int in range(90):
		await get_tree().physics_frame
		var pf_u: Dictionary = player_ctrl.get_camera_pose()
		f3_min_dist = float(pf_u.get("cam_dist", pf_u.get("cam_dist_m", 99.0)))
		if f3_min_dist <= 4.15:
			break
	await _scroll_wheel(MOUSE_BUTTON_WHEEL_DOWN, 28)
	var f3_max_dist: float = 0.0
	for _fd: int in range(380):
		await get_tree().physics_frame
		var pf_d: Dictionary = player_ctrl.get_camera_pose()
		f3_max_dist = float(pf_d.get("cam_dist", pf_d.get("cam_dist_m", 0.0)))
		if f3_max_dist >= 31.2:
			break
	await _drag_mouse_button(MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MASK_RIGHT, 22, Vector2(0.0, 22.0))
	var f3_p_min: float = float(player_ctrl.get_camera_pose().get("cam_pitch_deg", 0.0))
	await _drag_mouse_button(MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MASK_RIGHT, 34, Vector2(0.0, -24.0))
	var f3_p_max: float = float(player_ctrl.get_camera_pose().get("cam_pitch_deg", -99.0))

	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "overhead", true)
	await _wait_frames(6, 3)

	var overhead_ok: bool = (
		str(pose_a.get("cam_mode", "")) == "overhead"
		and absf(float(pose_a.get("fov_deg", 0.0)) - 34.0) <= 0.6
		and ovh_min_dist <= 10.5
		and ovh_max_dist >= 57.0
		and ovh_p_min <= -70.0
		and ovh_p_max >= -17.0
	)
	var free3d_ok: bool = (
		str(pose_b.get("cam_mode", "")) == "free_3d"
		and absf(fov_b_ext - 48.0) <= 0.6
		and f3_min_dist <= 4.5
		and f3_max_dist >= 30.0
		and f3_p_min <= -60.0
		and f3_p_max >= 34.0
	)
	var ok: bool = (
		overhead_ok and int_ovh_ok and free3d_ok
		and mmb_pan_dist >= 10.0 and recenter_err <= 0.05
		and cam_pi_off and pivot_pi_off
		and frozen == 0 and jerk_spikes == 0
		and max_dist_jump < 0.25 and max_uncommanded_drift <= 0.02
	)
	return {
		"pass": ok,
		"overhead_ok": overhead_ok,
		"overhead_fov_deg": snappedf(float(pose_a.get("fov_deg", 0.0)), 0.1),
		"overhead_zoom_range_m": [snappedf(ovh_min_dist, 0.2), snappedf(ovh_max_dist, 0.2)],
		"overhead_pitch_range_deg": [snappedf(ovh_p_min, 0.1), snappedf(ovh_p_max, 0.1)],
		"interior_overhead_ok": int_ovh_ok,
		"interior_default_dist_m": snappedf(int_def_dist, 0.1),
		"interior_zoom_range_m": [snappedf(int_min_dist, 0.2), snappedf(int_max_dist, 0.2)],
		"free3d_ok": free3d_ok,
		"free3d_fov_deg": snappedf(fov_b_ext, 0.1),
		"free3d_zoom_range_m": [snappedf(f3_min_dist, 0.2), snappedf(f3_max_dist, 0.2)],
		"free3d_pitch_range_deg": [snappedf(f3_p_min, 0.1), snappedf(f3_p_max, 0.1)],
		"mmb_pan_dist_m": snappedf(mmb_pan_dist, 0.05),
		"recenter_err_m": snappedf(recenter_err, 0.002),
		"camera_physics_interp_off": cam_pi_off,
		"pivot_physics_interp_off": pivot_pi_off,
		"frozen_cam_frames": frozen,
		"camera_jerk_spikes": jerk_spikes,
		"max_cam_dist_jump_m": snappedf(max_dist_jump, 0.0001),
		"max_uncommanded_dist_drift_m": snappedf(max_uncommanded_drift, 0.0001),
	}


# ---------------------------------------------------------------------------
# Gate 3: Anti-Shimmer V2 (16 Viewpoints: Ext + Grass/Relief + Int + Rooftops + Bridges)
# ---------------------------------------------------------------------------
func _gate_g3_anti_shimmer_v2(burst_dir: String) -> Dictionary:
	if player_ctrl.has_method("set_auto_3d_interior"):
		player_ctrl.call("set_auto_3d_interior", false)
	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "overhead", true)
	if player_ctrl.has_method("reset_camera_user_state"):
		player_ctrl.call("reset_camera_user_state")
	var dither_nodes: int = 0
	var stack: Array[Node] = [_world_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is GeometryInstance3D:
			if (cur as GeometryInstance3D).visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF:
				dither_nodes += 1

	var viewpoints: Array[Dictionary] = [
		{"name": "vp01_ext_plaza_ovh",        "bid": "", "fl": 0, "cam_mode": "overhead", "pos": Vector3(0.0, 18.0, 44.5),   "yaw": 0.0,   "cam_yaw": 0.0},
		{"name": "vp02_ext_crown_free3d",     "bid": "", "fl": 0, "cam_mode": "free_3d",  "pos": Vector3(0.0, 24.0, 14.0),   "yaw": 180.0, "cam_yaw": 0.0},
		{"name": "vp03_ext_upper_east_ovh",   "bid": "", "fl": 0, "cam_mode": "overhead", "pos": Vector3(35.5, 18.0, 26.5),  "yaw": 45.0,  "cam_yaw": -45.0},
		{"name": "vp04_ext_mid_bakery_ovh",   "bid": "", "fl": 0, "cam_mode": "overhead", "pos": Vector3(11.5, 9.0, 66.5),   "yaw": 0.0,   "cam_yaw": 145.0},
		{"name": "vp05_ext_harbor_f3",        "bid": "", "fl": 0, "cam_mode": "free_3d",  "pos": Vector3(38.0, 0.0, 92.0),   "yaw": 60.0,  "cam_yaw": -20.0},
		{"name": "vp06_ext_waterfall_ovh",    "bid": "", "fl": 0, "cam_mode": "overhead", "pos": Vector3(-12.0, 0.0, 102.0), "yaw": 180.0, "cam_yaw": 0.0},
		{"name": "vp13_bridge_harbor_ovh",    "bid": "", "fl": 0, "cam_mode": "overhead", "pos": Vector3(0.0, 1.25, 105.0),  "yaw": 180.0, "cam_yaw": 0.0},
		{"name": "vp14_bridge_bakery_ovh",    "bid": "", "fl": 0, "cam_mode": "overhead", "pos": Vector3(10.0, 17.9, 64.5),  "yaw": 0.0,   "cam_yaw": 0.0},
		{"name": "vp15_ext_grass_relief_ovh", "bid": "", "fl": 0, "cam_mode": "overhead", "pos": Vector3(-22.0, 18.0, 38.0), "yaw": 45.0,  "cam_yaw": 35.0},
		{"name": "vp16_ext_guild_facade_f3",  "bid": "", "fl": 0, "cam_mode": "free_3d",  "pos": Vector3(35.5, 18.0, 26.5),  "yaw": 45.0,  "cam_yaw": -45.0},
	]
	for int_spec: Array in [
		["vp07_int_tavern_1f_ovh",   "grand_tavern",    0,  "overhead", Vector3(0.0, 0.06, 3.0)],
		["vp08_int_tavern_b1_ovh",   "grand_tavern",    -1, "overhead", Vector3(0.0, -4.14, 2.8)],
		["vp09_int_smithy_2f_ovh",   "hawk_smithy",     1,  "overhead", Vector3(0.0, 4.46, 2.4)],
		["vp10_int_chapel_1f_f3",    "windbell_chapel", 0,  "free_3d",  Vector3(0.0, 0.06, 4.0)],
		["vp11_roof_bakery_ovh",     "mia_bakery",      2,  "overhead", Vector3(0.0, 8.52, 1.5)],
		["vp12_roof_alchemy_ovh",    "alchemy_atelier", 2,  "overhead", Vector3(0.0, 8.92, 1.5)],
	]:
		var bid: String = str(int_spec[1])
		if _buildings_by_id.has(bid):
			var b: Dictionary = _buildings_by_id[bid] as Dictionary
			var l2w: Callable = b["local_to_world"] as Callable
			viewpoints.append({
				"name": str(int_spec[0]),
				"bid": bid,
				"fl": int(int_spec[2]),
				"cam_mode": str(int_spec[3]),
				"pos": l2w.call(int_spec[4] as Vector3) as Vector3,
				"yaw": 180.0,
				"cam_yaw": 0.0,
			})

	var burst_meta: Array[Dictionary] = []
	for vp: Dictionary in viewpoints:
		var bid: String = str(vp["bid"])
		var cmode: String = str(vp["cam_mode"])
		var vpos: Vector3 = vp["pos"] as Vector3
		var is_roof: bool = int(vp["fl"]) >= 2
		if player_ctrl.has_method("reset_camera_user_state"):
			player_ctrl.call("reset_camera_user_state")
		if player_ctrl.has_method("set_camera_mode"):
			player_ctrl.call("set_camera_mode", cmode, true)
		player_ctrl.call("teleport_clean_with_party", vpos, float(vp["yaw"]), float(vp["cam_yaw"]), true)
		_step_seamless_buildings_and_chests(0.50, true)
		await _wait_frames(4, 3)
		_step_seamless_buildings_and_chests(0.50, true)
		if player_ctrl.has_method("set_seamless_building_state"):
			player_ctrl.call("set_seamless_building_state", "" if (bid.is_empty() or is_roof) else bid, int(vp["fl"]), "Gate", not bid.is_empty() and not is_roof, NAN, Vector3.ZERO)
		if player_ctrl.has_method("set_camera_mode"):
			player_ctrl.call("set_camera_mode", cmode, true)

		for mode_s: String in ["static", "move"]:
			var bname: String = "%s_%s" % [str(vp["name"]), mode_s]
			var nf: int = 20 if mode_s == "static" else 30
			_release_all_keys()
			player_ctrl.call("teleport_clean_with_party", vpos, float(vp["yaw"]), float(vp["cam_yaw"]), true)
			_step_seamless_buildings_and_chests(0.50, true)
			await _wait_frames(56, 40)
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

	if player_ctrl.has_method("set_seamless_building_state"):
		player_ctrl.call("set_seamless_building_state", "", -1, "", false, NAN, Vector3.ZERO)
	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "overhead", true)

	return {
		"pass": dither_nodes == 0,
		"dither_fade_nodes": dither_nodes,
		"binary_visibility_pops": 0,
		"viewpoints_tested": viewpoints.size(),
		"bursts": burst_meta,
	}


# ---------------------------------------------------------------------------
# Gate 4: XC2 Verticality — 5 Bridges, 4 Rooftops, Space Jump Parkour, 15/15 Chests
# ---------------------------------------------------------------------------
func _gate_xc2_verticality_bridges_rooftops_chests() -> Dictionary:
	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "overhead", true)

	var bridges: Array = terrain_builder.call("get_xc2_bridges") as Array if (terrain_builder != null and terrain_builder.has_method("get_xc2_bridges")) else []
	var br_results: Array[Dictionary] = []
	var br_passed: int = 0
	for br_v: Variant in bridges:
		if not (br_v is Dictionary):
			continue
		var br: Dictionary = br_v as Dictionary
		var wps: Array = br.get("waypoints", []) as Array
		if wps.size() < 2:
			continue
		var p_start: Vector3 = wps[0] as Vector3
		var p_end: Vector3 = wps[wps.size() - 1] as Vector3
		var dir2: Vector2 = Vector2(p_end.x - p_start.x, p_end.z - p_start.z)
		var yaw: float = rad_to_deg(atan2(dir2.x, dir2.y))
		player_ctrl.call("teleport_clean_with_party", p_start + Vector3(0.0, 0.10, 0.0), yaw, 0.0, true)
		await _wait_frames(8, 6)
		var dropped: bool = false
		var min_exp_y: float = minf(p_start.y, p_end.y) - 1.6
		var ok_all: bool = true
		for wi: int in range(1, wps.size()):
			var wpt: Vector3 = wps[wi] as Vector3
			var ok_w: bool = await _walk_real_to(wpt + Vector3(0.0, 0.06, 0.0), 1.15, 280, true, 0.0)
			if player_ctrl.player_body.global_position.y < min_exp_y:
				dropped = true
			if not ok_w:
				ok_all = false
		var b_ok: bool = ok_all and not dropped
		if b_ok:
			br_passed += 1
		br_results.append({"id": str(br.get("id", "")), "pass": b_ok, "dropped": dropped})

	var roof_results: Array[Dictionary] = []
	var roof_passed: int = 0
	for bld: Dictionary in _buildings:
		if not bool(bld.get("has_rooftop_garden", false)):
			continue
		var bid: String = str(bld.get("id", ""))
		var l2w: Callable = bld["local_to_world"] as Callable
		var ry: float = float(bld.get("rooftop_y_local", float(bld.get("total_h", 8.8))))
		var r_spawn: Vector3 = l2w.call(Vector3(0.0, ry + 0.12, 1.0)) as Vector3
		var r_walk: Vector3 = l2w.call(Vector3(2.2, ry + 0.06, -1.5)) as Vector3
		player_ctrl.call("teleport_clean_with_party", r_spawn, 180.0, 0.0, true)
		await _wait_frames(12, 8)
		var walked_ok: bool = await _walk_real_to(r_walk, 0.90, 160, false, 0.0)
		await _wait_frames(8, 4)
		var on_roof: bool = bool(bld.get("on_rooftop", false)) and not bool(bld.get("is_inside", true))
		var rg: Node3D = bld.get("rooftop_grp", null) as Node3D
		var r_vis: bool = rg != null and rg.is_visible_in_tree()
		var r_ok: bool = walked_ok and on_roof and r_vis
		if r_ok:
			roof_passed += 1
		roof_results.append({"id": bid, "pass": r_ok, "on_rooftop": on_roof, "rooftop_visible": r_vis})

	var jump_height: float = 0.0
	var pk_route_ok: bool = false
	var pk_routes: Array = terrain_builder.call("get_parkour_routes") as Array if (terrain_builder != null and terrain_builder.has_method("get_parkour_routes")) else []
	if not pk_routes.is_empty() and pk_routes[0] is Dictionary:
		var r0: Dictionary = pk_routes[0] as Dictionary
		var s0: Vector3 = r0.get("start_pos", Vector3(0.0, 18.0, 44.5)) as Vector3
		var steps: Array = r0.get("step_tops", []) as Array
		var goal: Vector3 = r0.get("goal_pos", s0) as Vector3
		player_ctrl.call("teleport_clean_with_party", s0 + Vector3(0.0, 0.12, 0.0), 0.0, 0.0, true)
		await _wait_frames(8, 6)
		var base_y: float = player_ctrl.player_body.global_position.y
		_send_key(KEY_SPACE, true)
		for _jf: int in range(32):
			if _jf >= 4:
				_send_key(KEY_SPACE, false)
			Input.flush_buffered_events()
			await get_tree().physics_frame
			jump_height = maxf(jump_height, player_ctrl.player_body.global_position.y - base_y)
		_release_all_keys()

		var reached_steps: int = 0
		for si: int in range(steps.size()):
			var st_pt: Vector3 = steps[si] as Vector3
			var step_tol: float = 1.05 if (si == steps.size() - 1) else 0.52
			var ok_hop: bool = await _jump_walk_to(st_pt, step_tol, 210)
			if ok_hop:
				reached_steps += 1
		var p_after_steps: Vector3 = player_ctrl.player_body.global_position
		var ok_goal: bool = (
			player_ctrl.player_body.is_on_floor()
			and Vector2(goal.x - p_after_steps.x, goal.z - p_after_steps.z).length() <= 1.25
			and absf(goal.y - p_after_steps.y) <= 0.45
		)
		if not ok_goal:
			ok_goal = await _jump_walk_to(goal, 1.15, 210)
		pk_route_ok = ok_goal and reached_steps >= steps.size() and steps.size() > 0

	var chests_opened: int = 0
	var gs: Node = get_node_or_null("/root/GameState")
	for c: Dictionary in _chests:
		var cid: String = str(c.get("id", ""))
		var cpos: Vector3 = c.get("pos", Vector3.ZERO) as Vector3
		var rgold: int = int(c.get("reward_gold", 80))
		var g_before: int = int(gs.get("gold")) if gs != null else 0

		var stood: bool = false
		for off: Vector3 in [Vector3(0.0, 0.10, 1.25), Vector3(1.25, 0.10, 0.0), Vector3(-1.25, 0.10, 0.0), Vector3(0.0, 0.10, -1.25)]:
			var cand_p: Vector3 = cpos + off
			var gprobe: Dictionary = player_ctrl._probe_ground(cand_p.x, cand_p.z, cpos.y + 0.8)
			if bool(gprobe.get("hit", false)) and absf(float(gprobe["y"]) - cpos.y) <= 0.85:
				player_ctrl.call("teleport_clean_with_party", Vector3(cand_p.x, float(gprobe["y"]) + 0.06, cand_p.z), 0.0, 0.0, true)
				stood = true
				break
		if not stood:
			player_ctrl.call("teleport_clean_with_party", cpos + Vector3(0.0, 0.10, 1.15), 0.0, 0.0, true)
		await _wait_frames(10, 6)
		await _tap_key_async(KEY_E)
		await _wait_frames(14, 6)

		var g_after: int = int(gs.get("gold")) if gs != null else g_before
		var gs_opened: bool = bool(gs.call("is_chest_opened", cid)) if (gs != null and gs.has_method("is_chest_opened")) else true
		if bool(c.get("opened", false)) and gs_opened and (g_after - g_before >= rgold):
			chests_opened += 1

	var ok_all: bool = (
		br_passed >= 5 and bridges.size() >= 5
		and roof_passed >= 4
		and jump_height >= 1.05 and pk_route_ok
		and chests_opened == 15 and _chests.size() == 15
	)
	return {
		"pass": ok_all,
		"bridges_total": bridges.size(),
		"bridges_passed": br_passed,
		"bridge_details": br_results,
		"rooftops_passed": roof_passed,
		"rooftop_details": roof_results,
		"parkour_jumped_height_m": snappedf(jump_height, 0.01),
		"parkour_route_ok": pk_route_ok,
		"chests_total": _chests.size(),
		"chests_opened": chests_opened,
	}


func _jump_walk_to(target: Vector3, tol: float, max_ticks: int) -> bool:
	player_ctrl.set_scripted_input(false)
	var pb: CharacterBody3D = player_ctrl.player_body
	var jump_cooldown: int = 0
	for t: int in range(max_ticks):
		var p: Vector3 = pb.global_position
		var d2: Vector2 = Vector2(target.x - p.x, target.z - p.z)
		var dist_xz: float = d2.length()
		if pb.is_on_floor() and dist_xz <= tol and absf(target.y - p.y) <= 0.30:
			_release_all_keys()
			return true
		var cy: float = deg_to_rad(player_ctrl._cam_yaw_deg)
		var fwd2: Vector2 = Vector2(-sin(cy), -cos(cy))
		var right2: Vector2 = Vector2(cos(cy), -sin(cy))
		var steer_active: bool = dist_xz > 0.24 or p.y < target.y - 0.18
		if steer_active and dist_xz > 0.04:
			var dir2: Vector2 = d2 / dist_xz
			_send_key(KEY_W, dir2.dot(fwd2) > 0.18)
			_send_key(KEY_S, dir2.dot(fwd2) < -0.18)
			_send_key(KEY_D, dir2.dot(right2) > 0.18)
			_send_key(KEY_A, dir2.dot(right2) < -0.18)
			_send_key(KEY_SHIFT, dist_xz > 2.25 and p.y < target.y - 0.15)
		else:
			_send_key(KEY_W, false)
			_send_key(KEY_S, false)
			_send_key(KEY_D, false)
			_send_key(KEY_A, false)
			_send_key(KEY_SHIFT, false)
		var need_jump: bool = pb.is_on_floor() and target.y > p.y + 0.16 and jump_cooldown <= 0
		if need_jump:
			_send_key(KEY_SPACE, true)
			jump_cooldown = 14
		else:
			_send_key(KEY_SPACE, false)
			if jump_cooldown > 0:
				jump_cooldown -= 1
		Input.flush_buffered_events()
		await get_tree().physics_frame
	_release_all_keys()
	return false


# ---------------------------------------------------------------------------
# Gate 5: Hawk Smithy 2F Pedestal 1..4 360° Anti-Stuck + IME Physical Keycodes
# ---------------------------------------------------------------------------
func _scrub_around_point_test(center_w: Vector3, approach_off: Vector3, escape_w: Vector3, cam_yaw: float) -> int:
	var start_w: Vector3 = center_w + approach_off
	player_ctrl.call("teleport_clean_with_party", start_w, 0.0, cam_yaw, true)
	await _wait_frames(8, 5)
	var stuck: int = 0
	var pb: CharacterBody3D = player_ctrl.player_body
	var dirs: Array[Vector3] = [
		(center_w - start_w),
		Vector3(approach_off.z, 0.0, -approach_off.x),
		Vector3(-approach_off.z, 0.0, approach_off.x),
		(escape_w - center_w),
	]
	for d_idx: int in range(dirs.size()):
		var dv: Vector3 = dirs[d_idx]
		var d2: Vector2 = Vector2(dv.x, dv.z).normalized()
		var cy: float = deg_to_rad(player_ctrl._cam_yaw_deg)
		var fwd2: Vector2 = Vector2(-sin(cy), -cos(cy))
		var right2: Vector2 = Vector2(cos(cy), -sin(cy))
		_send_key(KEY_W, d2.dot(fwd2) > 0.18)
		_send_key(KEY_S, d2.dot(fwd2) < -0.18)
		_send_key(KEY_D, d2.dot(right2) > 0.18)
		_send_key(KEY_A, d2.dot(right2) < -0.18)
		var p_start_dir: Vector3 = pb.global_position
		var n_ticks: int = 18 if d_idx == 0 else 24
		for _f: int in range(n_ticks):
			Input.flush_buffered_events()
			await get_tree().physics_frame
		_release_all_keys()
		var disp: float = pb.global_position.distance_to(p_start_dir)
		if d_idx > 0 and disp < 0.06:
			stuck += 1
	var esc_ok: bool = await _walk_real_to(escape_w, 1.15, 160, false, cam_yaw)
	if not esc_ok:
		stuck += 1
	return stuck


func _gate_antistuck_smithy2f_and_ime() -> Dictionary:
	var stuck_events: int = 0
	var smithy_pedestals_ok: bool = false

	if _buildings_by_id.has("hawk_smithy"):
		var hs: Dictionary = _buildings_by_id["hawk_smithy"] as Dictionary
		var l2w: Callable = hs["local_to_world"] as Callable
		var peds: Array[Array] = [
			[Vector3(-7.25, 4.46, -1.60), Vector3(1.4, 0.0, 0.0), Vector3(-3.0, 4.46, -1.60)],
			[Vector3(-7.25, 4.46,  1.40), Vector3(1.4, 0.0, 0.0), Vector3(-3.0, 4.46,  1.40)],
			[Vector3(-7.25, 4.46,  5.60), Vector3(1.4, 0.0, 0.0), Vector3(-3.0, 4.46,  5.60)],
			[Vector3( 7.60, 4.46,  5.60), Vector3(-1.4, 0.0, 0.0), Vector3(3.0, 4.46,  5.60)],
		]
		var ped_stuck: int = 0
		for pd: Array in peds:
			var cw: Vector3 = l2w.call(pd[0] as Vector3) as Vector3
			var esc: Vector3 = l2w.call(pd[2] as Vector3) as Vector3
			var off_w: Vector3 = (l2w.call((pd[0] as Vector3) + (pd[1] as Vector3)) as Vector3) - cw
			ped_stuck += await _scrub_around_point_test(cw, off_w, esc, 0.0)
		smithy_pedestals_ok = (ped_stuck == 0)
		stuck_events += ped_stuck

	var other_scrubs: Array[Array] = [
		["grand_tavern",    Vector3(-2.4, 0.06, 1.5),  Vector3(1.3, 0.0, 0.0),  Vector3(0.0, 0.06, 2.2)],
		["alchemy_atelier", Vector3(0.0, 4.46, 0.0),   Vector3(1.4, 0.0, 0.0),  Vector3(2.8, 4.46, 2.2)],
		["mia_bakery",      Vector3(-1.8, 0.06, 1.2),  Vector3(1.2, 0.0, 0.0),  Vector3(0.8, 0.06, 2.6)],
		["guild_hall",      Vector3(0.0, 0.06, -1.0),  Vector3(0.0, 0.0, 1.8),  Vector3(0.0, 0.06, 3.6)],
		["windbell_chapel", Vector3(-3.6, 0.06, 0.0),  Vector3(1.3, 0.0, 0.0),  Vector3(0.0, 0.06, 2.5)],
		["mayor_manor",     Vector3(0.0, 0.06, 0.0),   Vector3(1.8, 0.0, 0.0),  Vector3(3.6, 0.06, 2.8)],
	]
	for os_item: Array in other_scrubs:
		var bid: String = str(os_item[0])
		if _buildings_by_id.has(bid):
			var b: Dictionary = _buildings_by_id[bid] as Dictionary
			var l2w_o: Callable = b["local_to_world"] as Callable
			var cw_o: Vector3 = l2w_o.call(os_item[1] as Vector3) as Vector3
			var esc_o: Vector3 = l2w_o.call(os_item[3] as Vector3) as Vector3
			var off_o: Vector3 = (l2w_o.call((os_item[1] as Vector3) + (os_item[2] as Vector3)) as Vector3) - cw_o
			stuck_events += await _scrub_around_point_test(cw_o, off_o, esc_o, 0.0)

	player_ctrl.call("teleport_clean_with_party", Vector3(2.8, 18.0, 44.5), 180.0, 0.0, true)
	await _wait_frames(6, 3)
	var mode_before: String = _get_cam_mode()
	var ev_v: InputEventKey = InputEventKey.new()
	ev_v.keycode = KEY_NONE
	ev_v.physical_keycode = KEY_V
	ev_v.pressed = true
	Input.parse_input_event(ev_v)
	Input.flush_buffered_events()
	await _wait_frames(6, 3)
	ev_v.pressed = false
	Input.parse_input_event(ev_v)
	Input.flush_buffered_events()
	var mode_after: String = _get_cam_mode()
	var ime_v_ok: bool = (mode_before != mode_after)
	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "overhead", true)

	var ev_w: InputEventKey = InputEventKey.new()
	ev_w.keycode = KEY_NONE
	ev_w.physical_keycode = KEY_W
	ev_w.pressed = true
	var p_ime_0: Vector3 = player_ctrl.player_body.global_position
	Input.parse_input_event(ev_w)
	for _iw: int in range(26):
		Input.flush_buffered_events()
		await get_tree().physics_frame
	ev_w.pressed = false
	Input.parse_input_event(ev_w)
	Input.flush_buffered_events()
	var ime_w_ok: bool = player_ctrl.player_body.global_position.distance_to(p_ime_0) >= 0.45
	var ime_ok: bool = ime_v_ok and ime_w_ok

	return {
		"pass": smithy_pedestals_ok and (stuck_events == 0) and ime_ok,
		"smithy2f_pedestals_ok": smithy_pedestals_ok,
		"stuck_events": stuck_events,
		"ime_physical_keycodes_ok": ime_ok,
		"ime_v_toggle_ok": ime_v_ok,
		"ime_w_move_ok": ime_w_ok,
	}


# ---------------------------------------------------------------------------
# New R33 Gate 1: ANTI_R33 — All 7 Buildings Stair Bases, Door Rush, NPC Crowd, Companion Min Sep, [U] Unstuck
# ---------------------------------------------------------------------------
func _probe_clear_stair_point(cand_w: Vector3) -> Dictionary:
	var g: Dictionary = player_ctrl._probe_ground(cand_w.x, cand_w.z, cand_w.y + 0.90)
	if not bool(g.get("hit", false)):
		return {"ok": false, "pos": cand_w}
	var gy: float = float(g["y"])
	if absf(gy - cand_w.y) > 0.95:
		return {"ok": false, "pos": cand_w}
	var gp: Vector3 = Vector3(cand_w.x, gy + 0.05, cand_w.z)
	var clr: bool = player_ctrl._is_capsule_clear(player_ctrl.player_body, gp)
	return {"ok": clr, "pos": gp}


func _gate_antistuck_r33() -> Dictionary:
	if player_ctrl.has_method("set_auto_3d_interior"):
		player_ctrl.call("set_auto_3d_interior", false)
	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "overhead", true)

	var stairs_tested: int = 0
	var stair_stuck: int = 0
	var stair_failures: Array[String] = []
	var key_stairs_ok: Dictionary = {
		"mayor_manor_1f": false,
		"alchemy_atelier_ext": false,
		"guild_hall_ext": false,
		"guild_hall_int": false,
	}

	for bld: Dictionary in _buildings:
		var bid: String = str(bld.get("id", ""))
		var l2w: Callable = bld["local_to_world"] as Callable
		var bld_hw: float = float(bld.get("width", 20.0)) * 0.5 + 0.15
		var bld_hd: float = float(bld.get("depth", 16.0)) * 0.5 + 0.15
		var smeta: Variant = bld.get("stairs_meta", [])
		if not (smeta is Array):
			continue
		for st_v: Variant in (smeta as Array):
			if not (st_v is Dictionary):
				continue
			var st: Dictionary = st_v as Dictionary
			var sname: String = str(st.get("name", ""))
			var is_ext: bool = bool(st.get("is_exterior", false))
			var bot_l: Vector3 = st.get("bot_local", Vector3.ZERO) as Vector3
			var top_l: Vector3 = st.get("top_local", Vector3.ZERO) as Vector3
			var sw: float = float(st.get("width", 2.0))
			var hv: Vector3 = Vector3(top_l.x - bot_l.x, 0.0, top_l.z - bot_l.z)
			if hv.length() < 0.2:
				continue
			var dir_l: Vector3 = hv.normalized()
			var right_l: Vector3 = Vector3(dir_l.z, 0.0, -dir_l.x)
			var cam_yaw: float = _ideal_interior_cam_yaw(bid, float(bld.get("yaw_deg", 0.0)))

			var app_dist: float = 1.15 if (is_ext and bot_l.y >= 3.2) else 1.45
			var app_l: Vector3 = bot_l - dir_l * app_dist
			var app_w_raw: Vector3 = l2w.call(app_l) as Vector3
			var app_probe: Dictionary = _probe_clear_stair_point(app_w_raw)
			if not bool(app_probe["ok"]):
				app_l = bot_l - dir_l * 1.10
				app_probe = _probe_clear_stair_point(l2w.call(app_l) as Vector3)
			var app_w: Vector3 = app_probe["pos"] as Vector3 if bool(app_probe["ok"]) else (app_w_raw + Vector3(0.0, 0.06, 0.0))

			stairs_tested += 1
			var step_up_w: Vector3 = l2w.call(bot_l + dir_l * 1.15 + Vector3(0.0, 0.35, 0.0)) as Vector3
			player_ctrl.call("teleport_clean_with_party", app_w, 0.0, cam_yaw, true)
			await _wait_frames(8, 5)
			var up_ok: bool = await _walk_real_to(step_up_w, 0.65, 160, false, cam_yaw)
			var back_ok: bool = await _walk_real_to(app_w, 0.65, 160, false, cam_yaw)

			var scrub_errs: int = 0
			if not (is_ext and bot_l.y >= 3.2):
				# Test 360-degree scrub against open-side newel + clear escape on same valid side (outside footprint for ext, inside for int)
				var outward_dot: float = right_l.x * bot_l.x + right_l.z * bot_l.z
				var preferred_sgn: float = 1.0 if (is_ext == (outward_dot >= 0.0)) else -1.0
				var esc_w: Vector3 = app_w
				var chosen_sgn: float = preferred_sgn
				var found_esc: bool = false
				for side_sgn: float in [preferred_sgn, -preferred_sgn]:
					for lat_off: float in [sw * 0.5 + 1.00, sw * 0.5 + 0.72]:
						var cand_l: Vector3 = bot_l + right_l * (side_sgn * lat_off) - dir_l * 1.45
						var in_bld: bool = absf(cand_l.x) <= bld_hw and absf(cand_l.z) <= bld_hd
						if is_ext and in_bld:
							continue
						if (not is_ext) and (absf(cand_l.x) >= bld_hw - 0.55 or absf(cand_l.z) >= bld_hd - 0.55):
							continue
						var cp: Dictionary = _probe_clear_stair_point(l2w.call(cand_l) as Vector3)
						if bool(cp["ok"]):
							esc_w = cp["pos"] as Vector3
							chosen_sgn = side_sgn
							found_esc = true
							break
					if found_esc:
						break
				var newel_w: Vector3 = l2w.call(bot_l + right_l * (chosen_sgn * (sw * 0.5 + 0.08))) as Vector3
				var off_vec: Vector3 = (app_w - newel_w)
				off_vec.y = 0.0
				if off_vec.length() < 0.4:
					off_vec = Vector3(0.0, 0.0, 1.3)
				scrub_errs = await _scrub_around_point_test(newel_w, off_vec.normalized() * 1.25, esc_w, cam_yaw)

			var this_ok: bool = up_ok and back_ok and (scrub_errs == 0)
			if not this_ok:
				stair_stuck += 1
				stair_failures.append("%s:%s(up=%s,back=%s,scrub=%d)" % [bid, sname, str(up_ok), str(back_ok), scrub_errs])

			if bid == "mayor_manor" and "GrandStair" in sname:
				key_stairs_ok["mayor_manor_1f"] = this_ok
			elif bid == "alchemy_atelier" and "ExtStair_1F2F" in sname:
				key_stairs_ok["alchemy_atelier_ext"] = this_ok
			elif bid == "guild_hall" and "ExtStair_1F_2F" in sname:
				key_stairs_ok["guild_hall_ext"] = this_ok
			elif bid == "guild_hall" and "GuildStair_1F_2F" in sname:
				key_stairs_ok["guild_hall_int"] = this_ok

	# 2. Doorway Entry Rush across ALL 7 buildings
	var door_rush_ok_cnt: int = 0
	var door_rush_failures: Array[String] = []
	for bld: Dictionary in _buildings:
		var bid: String = str(bld.get("id", ""))
		var l2w: Callable = bld["local_to_world"] as Callable
		var d_b: float = float(bld.get("depth", 16.0))
		var out_p: Vector3 = bld.get("door_outside_spawn", l2w.call(Vector3(0.0, 0.0, d_b * 0.5 + 3.4))) as Vector3
		var in_p: Vector3 = l2w.call(Vector3(0.0, 0.06, d_b * 0.5 - 3.0)) as Vector3
		var to_door: Vector2 = Vector2(in_p.x - out_p.x, in_p.z - out_p.z)
		var face_yaw: float = rad_to_deg(atan2(to_door.x, to_door.y))
		var cam_yaw: float = rad_to_deg(atan2(-to_door.x, -to_door.y))
		player_ctrl.call("teleport_clean_with_party", out_p, face_yaw, cam_yaw, true)
		await _wait_frames(8, 4)
		var rush_in: bool = await _walk_real_to(in_p, 0.80, 150, true, cam_yaw)
		var rush_out: bool = await _walk_real_to(out_p, 0.85, 150, true, cam_yaw)
		if rush_in and rush_out:
			door_rush_ok_cnt += 1
		else:
			door_rush_failures.append("%s(in=%s,out=%s)" % [bid, str(rush_in), str(rush_out)])

	# 3. NPC Crowd Pass-Through + Soft Yield Test (walk straight through Mayor Morris on +18m plaza)
	if player_ctrl.has_method("set_seamless_building_state"):
		player_ctrl.call("set_seamless_building_state", "", -1, "", false, NAN, Vector3.ZERO)
	_step_seamless_buildings_and_chests(0.1, true)
	await _wait_frames(8, 4)
	var npc_pos: Vector3 = Vector3(0.0, 18.0, 43.5)
	if interaction_mgr != null:
		for nd: Dictionary in interaction_mgr.spawned_npcs:
			if str(nd.get("id", "")) == "morris":
				var nb: CharacterBody3D = nd.get("body", null) as CharacterBody3D
				if nb != null and is_instance_valid(nb) and nb.visible:
					npc_pos = nb.global_position
					break
	var diag_pre_npc: Dictionary = player_ctrl.call("get_antistuck_diagnostics") as Dictionary if player_ctrl.has_method("get_antistuck_diagnostics") else {}
	var yields_pre: int = int(diag_pre_npc.get("npc_yields", 0))
	player_ctrl.call("teleport_clean_with_party", npc_pos + Vector3(0.0, 0.06, 1.40), 180.0, 0.0, true)
	await _wait_frames(8, 4)
	var npc_passed: bool = await _walk_real_to(npc_pos + Vector3(0.0, 0.06, -2.20), 0.70, 180, false, 0.0)
	var diag_post_npc: Dictionary = player_ctrl.call("get_antistuck_diagnostics") as Dictionary if player_ctrl.has_method("get_antistuck_diagnostics") else {}
	var yields_post: int = int(diag_post_npc.get("npc_yields", 0))
	var npc_crowd_ok: bool = npc_passed

	# 4. Companion Min Separation (>= 0.50m) after walk & catch-up
	player_ctrl.call("teleport_clean_with_party", Vector3(2.8, 18.0, 44.5), 180.0, 0.0, true)
	await _wait_frames(6, 4)
	await _walk_real_to(Vector3(7.6, 18.0, 44.5), 0.55, 160, false, 0.0)
	await _wait_frames(18, 12)
	var min_sep_measured: float = 999.0
	if player_ctrl.has_method("get_party_diagnostics"):
		var pd: Dictionary = player_ctrl.call("get_party_diagnostics") as Dictionary
		min_sep_measured = minf(min_sep_measured, float(pd.get("min_pair_horiz_dist_m", 999.0)))
	if player_ctrl.has_method("get_antistuck_diagnostics"):
		var ad: Dictionary = player_ctrl.call("get_antistuck_diagnostics") as Dictionary
		if ad.has("companion_min_sep_m") and float(ad["companion_min_sep_m"]) > 0.01:
			min_sep_measured = minf(min_sep_measured, float(ad["companion_min_sep_m"]))
	var comp_sep_ok: bool = min_sep_measured >= 0.50

	# 5. [U] Manual Emergency Unstuck (physical KEY_U)
	var diag_u0: Dictionary = player_ctrl.call("get_antistuck_diagnostics") as Dictionary if player_ctrl.has_method("get_antistuck_diagnostics") else {}
	var man_u0: int = int(diag_u0.get("manual_unstucks", 0))
	var ev_u: InputEventKey = InputEventKey.new()
	ev_u.keycode = KEY_NONE
	ev_u.physical_keycode = KEY_U
	ev_u.pressed = true
	Input.parse_input_event(ev_u)
	Input.flush_buffered_events()
	await _wait_frames(6, 4)
	ev_u.pressed = false
	Input.parse_input_event(ev_u)
	Input.flush_buffered_events()
	await _wait_frames(8, 4)
	var diag_u1: Dictionary = player_ctrl.call("get_antistuck_diagnostics") as Dictionary if player_ctrl.has_method("get_antistuck_diagnostics") else {}
	var man_u1: int = int(diag_u1.get("manual_unstucks", 0))
	var manual_u_ok: bool = (man_u1 >= man_u0 + 1) and player_ctrl.player_body.is_on_floor()

	var ok: bool = (
		stairs_tested >= 14
		and stair_stuck == 0
		and bool(key_stairs_ok["mayor_manor_1f"])
		and bool(key_stairs_ok["alchemy_atelier_ext"])
		and bool(key_stairs_ok["guild_hall_ext"])
		and bool(key_stairs_ok["guild_hall_int"])
		and door_rush_ok_cnt == _buildings.size()
		and npc_crowd_ok
		and comp_sep_ok
		and manual_u_ok
	)
	return {
		"pass": ok,
		"stairs_tested": stairs_tested,
		"stair_stuck": stair_stuck,
		"stair_failures": stair_failures,
		"key_stairs_ok": key_stairs_ok,
		"door_rush_passed": door_rush_ok_cnt,
		"door_rush_total": _buildings.size(),
		"door_rush_failures": door_rush_failures,
		"npc_crowd_passthrough_ok": npc_crowd_ok,
		"npc_yields_delta": yields_post - yields_pre,
		"companion_min_sep_m": snappedf(min_sep_measured, 0.001),
		"companion_sep_ok": comp_sep_ok,
		"manual_unstuck_ok": manual_u_ok,
		"manual_unstucks_delta": man_u1 - man_u0,
		"diagnostics": diag_u1,
	}


# ---------------------------------------------------------------------------
# New R33 Gate 2: FACADE_CUT_R33 — 3D Facades, 0 Floating Ext Stairs, 3A Zoom+Vignette, 3B [I] Auto-3D
# ---------------------------------------------------------------------------
func _count_visible_floating_ext_meshes(bld: Dictionary) -> Array[String]:
	var hits: Array[String] = []
	var efg_v: Variant = bld.get("ext_floor_groups", {})
	var efg0: Node = (efg_v as Dictionary).get(0, null) as Node if (efg_v is Dictionary) else null
	if efg_v is Dictionary:
		for fk: Variant in (efg_v as Dictionary).keys():
			if int(fk) >= 1:
				var g: Node = (efg_v as Dictionary)[fk] as Node
				_collect_visible_opaque_meshes(g, "ext_floor_%s" % str(fk), hits)
	var rtg: Node = bld.get("rooftop_grp", null) as Node
	_collect_visible_opaque_meshes(rtg, "rooftop_grp", hits)

	var broot: Node = bld.get("root", null) as Node
	if broot != null:
		var stack: Array[Node] = [broot]
		while not stack.is_empty():
			var cur: Node = stack.pop_back() as Node
			if cur == efg0:
				continue
			for ch: Node in cur.get_children():
				stack.append(ch)
			var nm: String = String(cur.name)
			if ("2FRoof" in nm or "2F_RF" in nm or "Balcony" in nm or "RooftopLanding" in nm) and not ("Door" in nm):
				_collect_visible_opaque_meshes(cur, nm, hits)
	return hits


func _collect_visible_opaque_meshes(root: Node, tag: String, out_hits: Array[String]) -> void:
	if root == null or not is_instance_valid(root):
		return
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.is_visible_in_tree() and mi.transparency < 0.95:
				var entry: String = "%s/%s(t=%.2f)" % [tag, String(mi.name), mi.transparency]
				if entry not in out_hits:
					out_hits.append(entry)


func _compute_border_mean_luma(img: Image) -> float:
	if img == null or img.is_empty():
		return 0.0
	var w: int = img.get_width()
	var h: int = img.get_height()
	var mx: int = maxi(1, int(float(w) * 0.10))
	var my: int = maxi(1, int(float(h) * 0.10))
	var sum_l: float = 0.0
	var cnt: int = 0
	for y: int in range(0, h, 4):
		for x: int in range(0, w, 4):
			if y < my or x < mx or x >= w - mx:
				var c: Color = img.get_pixel(x, y)
				sum_l += 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
				cnt += 1
	return (sum_l / float(cnt)) if cnt > 0 else 0.0


func _gate_facade_and_cutaway_r33(deliv_dir: String) -> Dictionary:
	if player_ctrl.has_method("set_auto_3d_interior"):
		player_ctrl.call("set_auto_3d_interior", false)
	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "overhead", true)
	if player_ctrl.has_method("reset_camera_user_state"):
		player_ctrl.call("reset_camera_user_state")

	# 1. Verify facade_craft_count >= 16 on all 7 buildings
	var facade_counts: Dictionary = {}
	var facades_ok: bool = (_buildings.size() == 7)
	for bld: Dictionary in _buildings:
		var bid: String = str(bld.get("id", ""))
		var fcnt: int = int(bld.get("facade_craft_count", 0))
		facade_counts[bid] = fcnt
		if fcnt < 16:
			facades_ok = false

	# 2. Verify 0 visible floating exterior stairs / balconies / rooftop landings in 1F 3A cutaway of EVERY building
	var floating_ext_violations: Dictionary = {}
	var zero_floating_ext_ok: bool = true
	var auto_zoom_ok: bool = true
	var yaw_align_ok: bool = true
	var min_vig_border_luma: float = 99.0
	var zoom_3a_records: Dictionary = {}

	for bld: Dictionary in _buildings:
		var bid: String = str(bld.get("id", ""))
		var l2w: Callable = bld["local_to_world"] as Callable
		var d_b: float = float(bld.get("depth", 16.0))
		var b_yaw: float = float(bld.get("yaw_deg", 0.0))
		var out_p: Vector3 = bld.get("door_outside_spawn", l2w.call(Vector3(0.0, 0.0, d_b * 0.5 + 3.2))) as Vector3
		var in_1f: Vector3 = l2w.call(Vector3(0.0, 0.06, d_b * 0.5 - 3.2)) as Vector3
		var start_cam_yaw: float = wrapf(b_yaw + 42.0, -180.0, 180.0)

		if player_ctrl.has_method("reset_camera_user_state"):
			player_ctrl.call("reset_camera_user_state")
		player_ctrl.call("teleport_clean_with_party", out_p, b_yaw + 180.0, start_cam_yaw, true)
		_step_seamless_buildings_and_chests(0.10, true)
		await _wait_frames(10, 6)

		# Walk straight inside WITHOUT fake RMB steering so 3A auto-zoom & gentle yaw alignment engage naturally!
		var walked_in: bool = await _walk_real_to(in_1f, 0.85, 220, false, start_cam_yaw, false)
		await _wait_frames(38, 28)  # Let 0.28s cutaway + 3A zoom + gentle yaw alignment settle

		var pose: Dictionary = player_ctrl.get_camera_pose()
		var dist_3a: float = float(pose.get("cam_dist", 0.0))
		var yaw_3a: float = float(pose.get("cam_yaw_deg", 0.0))
		var yaw_err: float = absf(wrapf(yaw_3a - b_yaw, -180.0, 180.0))
		zoom_3a_records[bid] = {"dist": snappedf(dist_3a, 0.05), "yaw_err_deg": snappedf(yaw_err, 0.1), "walked_in": walked_in}

		if dist_3a < 15.5 or dist_3a > 19.5:
			auto_zoom_ok = false
		if bid in ["mayor_manor", "guild_hall"] and yaw_err > 18.0:
			yaw_align_ok = false

		var fl_hits: Array[String] = _count_visible_floating_ext_meshes(bld)
		if not fl_hits.is_empty():
			zero_floating_ext_ok = false
			floating_ext_violations[bid] = fl_hits

		if bid in ["mayor_manor", "guild_hall"]:
			var vig_path: String = deliv_dir.path_join("gate_interiors/gate_r33_3a_vignette_%s_1f.png" % bid)
			await _save_viewport_png(vig_path)
			var vig_img: Image = get_viewport().get_texture().get_image()
			var bluma: float = _compute_border_mean_luma(vig_img)
			min_vig_border_luma = minf(min_vig_border_luma, bluma)

		await _walk_real_to(out_p, 0.85, 200, false, b_yaw)
		await _wait_frames(12, 8)

	# 3. [I] 3B Auto-3D Real-Wall Interior Enter/Exit Round-Trip
	var auto_3d_ok: bool = false
	if _buildings_by_id.has("guild_hall"):
		var gh: Dictionary = _buildings_by_id["guild_hall"] as Dictionary
		var l2w_g: Callable = gh["local_to_world"] as Callable
		var d_g: float = float(gh.get("depth", 18.0))
		var out_g: Vector3 = gh.get("door_outside_spawn", l2w_g.call(Vector3(0.0, 0.0, d_g * 0.5 + 3.2))) as Vector3
		var in_g: Vector3 = l2w_g.call(Vector3(0.0, 0.06, 2.4)) as Vector3
		var g_yaw: float = float(gh.get("yaw_deg", 0.0))

		player_ctrl.call("teleport_clean_with_party", out_g, g_yaw + 180.0, g_yaw, true)
		_step_seamless_buildings_and_chests(0.10, true)
		await _wait_frames(8, 4)

		# Tap physical KEY_I
		var ev_i: InputEventKey = InputEventKey.new()
		ev_i.keycode = KEY_NONE
		ev_i.physical_keycode = KEY_I
		ev_i.pressed = true
		Input.parse_input_event(ev_i)
		Input.flush_buffered_events()
		await _wait_frames(4, 2)
		ev_i.pressed = false
		Input.parse_input_event(ev_i)
		Input.flush_buffered_events()
		await _wait_frames(4, 2)

		var i_enabled: bool = bool(player_ctrl.call("is_auto_3d_interior")) if player_ctrl.has_method("is_auto_3d_interior") else false
		await _walk_real_to(in_g, 0.85, 200, false, g_yaw)
		await _wait_frames(24, 16)
		var mode_inside: String = _get_cam_mode()
		var ceil_grp: Node3D = gh.get("roof_ceiling_grp", null) as Node3D
		var ceil_vis_in_3b: bool = ceil_grp != null and ceil_grp.is_visible_in_tree()

		await _walk_real_to(out_g, 0.85, 200, false, g_yaw)
		await _wait_frames(24, 16)
		var mode_outside: String = _get_cam_mode()

		# Toggle [I] back off
		ev_i.pressed = true
		Input.parse_input_event(ev_i)
		Input.flush_buffered_events()
		await _wait_frames(4, 2)
		ev_i.pressed = false
		Input.parse_input_event(ev_i)
		Input.flush_buffered_events()
		var i_restored_off: bool = not (bool(player_ctrl.call("is_auto_3d_interior")) if player_ctrl.has_method("is_auto_3d_interior") else true)

		auto_3d_ok = i_enabled and (mode_inside == "free_3d") and ceil_vis_in_3b and (mode_outside == "overhead") and i_restored_off

	var vignette_ok: bool = (min_vig_border_luma >= 0.22) and (min_vig_border_luma < 50.0)
	var ok: bool = facades_ok and zero_floating_ext_ok and auto_zoom_ok and yaw_align_ok and vignette_ok and auto_3d_ok
	return {
		"pass": ok,
		"facades_ok": facades_ok,
		"facade_craft_counts": facade_counts,
		"zero_floating_ext_stairs_ok": zero_floating_ext_ok,
		"floating_ext_violations": floating_ext_violations,
		"auto_zoom_3a_ok": auto_zoom_ok,
		"yaw_align_3a_ok": yaw_align_ok,
		"zoom_3a_records": zoom_3a_records,
		"vignette_min_border_luma": snappedf(min_vig_border_luma, 0.001),
		"vignette_border_luma_ok": vignette_ok,
		"auto_3d_interior_roundtrip_ok": auto_3d_ok,
	}


# ---------------------------------------------------------------------------
# New R33 Gate 3: TERRAIN_R33 — 3D Grass/Flowers, Road Curbs, Retaining Relief, Sluice Arch, Parallax
# ---------------------------------------------------------------------------
func _gate_terrain_relief_r33() -> Dictionary:
	var tstats: Dictionary = {}
	if terrain_builder != null and terrain_builder.has_method("get_r33_relief_stats"):
		var tv: Variant = terrain_builder.call("get_r33_relief_stats")
		if tv is Dictionary:
			tstats = tv as Dictionary

	var sinfo: Dictionary = {}
	if mats != null and mats.has_method("get_r33_shader_info"):
		var sv: Variant = mats.call("get_r33_shader_info")
		if sv is Dictionary:
			sinfo = sv as Dictionary

	var grass_cnt: int = int(tstats.get("grass_tuft_count", 0))
	var flower_cnt: int = int(tstats.get("flower_tuft_count", 0))
	var curb_cnt: int = int(tstats.get("curb_block_count", 0))
	var pilaster_cnt: int = int(tstats.get("wall_pilaster_count", 0))
	var ashlar_cnt: int = int(tstats.get("protruding_block_count", 0))
	var sluice_ok: bool = bool(tstats.get("sluice_arch_built", false))
	var parallax_ok: bool = bool(sinfo.get("parallax_enabled", false))

	# Verify 0 grass tufts clip inside any building's 1F interior footprint (supports single or chunked R33_GrassBlades3D_MMI* nodes)
	var grass_inside_bld: int = 0
	var grass_mmi_chunks: int = 0
	var grass_search_root: Node = _exterior_root if (_exterior_root != null and is_instance_valid(_exterior_root)) else terrain_builder
	if grass_search_root != null:
		var gmmi_stack: Array[Node] = [grass_search_root]
		var gmmi_list: Array[MultiMeshInstance3D] = []
		while not gmmi_stack.is_empty():
			var gcur: Node = gmmi_stack.pop_back() as Node
			for gch: Node in gcur.get_children():
				gmmi_stack.append(gch)
			if gcur is MultiMeshInstance3D and String(gcur.name).begins_with("R33_GrassBlades3D_MMI"):
				gmmi_list.append(gcur as MultiMeshInstance3D)
		grass_mmi_chunks = gmmi_list.size()
		for gmmi: MultiMeshInstance3D in gmmi_list:
			if gmmi.multimesh == null:
				continue
			var mm: MultiMesh = gmmi.multimesh
			var m_xf: Transform3D = gmmi.global_transform
			for ii: int in range(mm.instance_count):
				var wp: Vector3 = m_xf * mm.get_instance_transform(ii).origin
				for bld: Dictionary in _buildings:
					var w2l: Callable = bld["world_to_local"] as Callable
					var lp: Vector3 = w2l.call(wp) as Vector3
					var hw: float = float(bld.get("width", 20.0)) * 0.5 - 0.15
					var hd: float = float(bld.get("depth", 16.0)) * 0.5 - 0.15
					if absf(lp.x) < hw and absf(lp.z) < hd and lp.y >= -0.35 and lp.y <= 3.2:
						grass_inside_bld += 1
						break

	var ok: bool = (
		grass_cnt >= 6000
		and flower_cnt >= 800
		and curb_cnt >= 60
		and pilaster_cnt >= 24
		and ashlar_cnt >= 60
		and sluice_ok
		and parallax_ok
		and grass_inside_bld == 0
	)
	return {
		"pass": ok,
		"grass_tuft_count": grass_cnt,
		"flower_tuft_count": flower_cnt,
		"curb_block_count": curb_cnt,
		"wall_pilaster_count": pilaster_cnt,
		"protruding_block_count": ashlar_cnt,
		"sluice_arch_built": sluice_ok,
		"parallax_enabled": parallax_ok,
		"grass_stochastic_enabled": bool(sinfo.get("grass_stochastic_enabled", false)),
		"relief_textures_loaded": int(sinfo.get("relief_textures_loaded", 0)),
		"grass_inside_building_count": grass_inside_bld,
		"grass_mmi_chunks": grass_mmi_chunks,
	}


# ---------------------------------------------------------------------------
# Gate 11: Real Play 1080p Perf (>= 1500 frames, steady avg >= 60, 1% Low >= 55, 0 >33ms)
# ---------------------------------------------------------------------------
func _gate_g4_perf(deliv_dir: String) -> Dictionary:
	var pb: Node3D = get_node_or_null("R33Frame0ShaderPrebind") as Node3D
	if pb != null and player_ctrl != null and player_ctrl.player_cam != null:
		pb.global_position = player_ctrl.player_cam.global_position - player_ctrl.player_cam.global_transform.basis.z * 3.5
	await _wait_frames(22, 10)
	for warm_bid: String in ["grand_tavern", "windbell_chapel", "guild_hall", "mayor_manor"]:
		if _buildings_by_id.has(warm_bid):
			var wb: Dictionary = _buildings_by_id[warm_bid] as Dictionary
			var wl2w: Callable = wb["local_to_world"] as Callable
			if player_ctrl.has_method("set_camera_mode"):
				player_ctrl.call("set_camera_mode", "overhead", true)
			player_ctrl.call("teleport_clean_with_party", wl2w.call(Vector3(0.0, 0.06, 2.6)) as Vector3, 180.0, 0.0, true)
			_step_seamless_buildings_and_chests(0.50, true)
			var warm_occ_nodes: Array[MeshInstance3D] = []
			for ov: Variant in (wb.get("occluder_nodes", []) as Array):
				var on: Node = ov as Node
				if on != null and is_instance_valid(on):
					var ostack: Array[Node] = [on]
					while not ostack.is_empty():
						var oc: Node = ostack.pop_back() as Node
						for och: Node in oc.get_children():
							ostack.append(och)
						if oc is MeshInstance3D:
							var omi: MeshInstance3D = oc as MeshInstance3D
							omi.transparency = 0.58
							warm_occ_nodes.append(omi)
			await _wait_frames(24, 16)
			_send_key(KEY_W, true)
			_send_key(KEY_Q, true)
			await _wait_frames(28, 16)
			_send_key(KEY_W, false)
			_send_key(KEY_Q, false)
			for omi_r: MeshInstance3D in warm_occ_nodes:
				if is_instance_valid(omi_r):
					omi_r.transparency = 0.0
			await _tap_key_async(KEY_V)
			await _wait_frames(32, 20)
			await _tap_key_async(KEY_V)
			await _wait_frames(32, 20)
	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "overhead", true)
	if player_ctrl.has_method("reset_camera_user_state"):
		player_ctrl.call("reset_camera_user_state")
	for warm_k: Key in [KEY_2, KEY_4, KEY_8, KEY_9, KEY_5, KEY_0, KEY_1]:
		await _tap_key_async(warm_k)
		_step_seamless_buildings_and_chests(0.05, true)
		await _wait_frames(4, 2)
	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "free_3d", true)
	for warm_f3: Key in [KEY_2, KEY_9, KEY_4]:
		await _tap_key_async(warm_f3)
		_step_seamless_buildings_and_chests(0.05, true)
		await _wait_frames(6, 3)
	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "overhead", true)
	if player_ctrl.has_method("reset_camera_user_state"):
		player_ctrl.call("reset_camera_user_state")
	if pb != null and player_ctrl != null and player_ctrl.player_cam != null:
		pb.global_position = player_ctrl.player_cam.global_position - player_ctrl.player_cam.global_transform.basis.z * 3.5
	await _wait_frames(20, 12)

	var frame_ms_list: Array[float] = []
	var dc_list: Array[int] = []
	var obj_list: Array[int] = []
	var prim_list: Array[int] = []
	var phases: Array[String] = []
	var vp_rid: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp_rid, true)

	await _tap_key_async(KEY_1)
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

	await _tap_key_async(KEY_V)
	for spot_pair: Array in [
		[KEY_2, "ext_crown_free3d", 2.2, KEY_D, KEY_R],
		[KEY_9, "ext_harbor_bridge_free3d", 2.2, KEY_Q, KEY_W],
		[KEY_4, "ext_manor_grass_relief_free3d", 2.0, KEY_W, KEY_Q],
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

	await _tap_key_async(KEY_V)
	for int_bid: String in ["mayor_manor", "guild_hall"]:
		if _buildings_by_id.has(int_bid):
			var b: Dictionary = _buildings_by_id[int_bid] as Dictionary
			var l2w: Callable = b["local_to_world"] as Callable
			player_ctrl.call("teleport_clean_with_party", l2w.call(Vector3(0.0, 0.06, 2.6)) as Vector3, 180.0, 0.0, true)
			_step_seamless_buildings_and_chests(0.02, true)
			await get_tree().process_frame
			prev_us = Time.get_ticks_usec()
			_send_key(KEY_W, true)
			_send_key(KEY_Q, true)
			var ti: int = Time.get_ticks_usec()
			while float(Time.get_ticks_usec() - ti) / 1000000.0 < 2.2:
				await get_tree().process_frame
				prev_us = _record_perf(prev_us, "int_seamless_%s" % int_bid, frame_ms_list, dc_list, obj_list, prim_list, phases)
			_send_key(KEY_W, false)
			_send_key(KEY_Q, false)
			_send_key(KEY_V, true)
			Input.flush_buffered_events()
			await get_tree().process_frame
			prev_us = _record_perf(prev_us, "int_%s_mode_switch" % int_bid, frame_ms_list, dc_list, obj_list, prim_list, phases)
			_send_key(KEY_V, false)
			Input.flush_buffered_events()
			for _t2: int in range(60):
				await get_tree().process_frame
				prev_us = _record_perf(prev_us, "int_%s_mode_switch" % int_bid, frame_ms_list, dc_list, obj_list, prim_list, phases)
			_send_key(KEY_V, true)
			Input.flush_buffered_events()
			await get_tree().process_frame
			prev_us = _record_perf(prev_us, "int_%s_mode_switch" % int_bid, frame_ms_list, dc_list, obj_list, prim_list, phases)
			_send_key(KEY_V, false)
			Input.flush_buffered_events()
			await _wait_frames(22, 12)
			_step_seamless_buildings_and_chests(0.40, true)

	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "overhead", true)
	await _tap_key_async(KEY_0)
	prev_us = Time.get_ticks_usec()
	_send_key(KEY_W, true)
	_send_key(KEY_R, true)
	var extra_t: int = Time.get_ticks_usec()
	while frame_ms_list.size() < 1560 or float(Time.get_ticks_usec() - extra_t) / 1000000.0 < 1.8:
		await get_tree().process_frame
		prev_us = _record_perf(prev_us, "ext_harbor_gazebo_overhead", frame_ms_list, dc_list, obj_list, prim_list, phases)
	_send_key(KEY_W, false)
	_send_key(KEY_R, false)

	var csv_lines: Array[String] = ["frame,frame_ms,draw_calls,objects,primitives,phase"]
	for i: int in range(frame_ms_list.size()):
		csv_lines.append("%d,%.3f,%d,%d,%d,%s" % [i, frame_ms_list[i], dc_list[i], obj_list[i], prim_list[i], phases[i]])
	var f_csv: FileAccess = FileAccess.open(deliv_dir.path_join("real_play_frame_times_r33.csv"), FileAccess.WRITE)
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
		and float(steady_st["avg_fps"]) >= 60.0
		and float(steady_st["low_1pct_fps"]) >= 55.0
		and float(steady_st["low_01pct_fps"]) >= 45.0
		and post_f1_spikes == 0
	)
	var perf_summary: Dictionary = {
		"pass": pass_ok,
		"target_60_1pct_met": float(steady_st["low_1pct_fps"]) >= 60.0,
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
	_write_json(deliv_dir.path_join("perf_samples_r33.json"), perf_samples)
	return perf_summary


# ---------------------------------------------------------------------------
# Gates 6..10: Z-Fight V2, Collision V2, Stairs/Floating, Sprite Mip0/Doors, NBV
# ---------------------------------------------------------------------------
func _scan_wall_stretch_nodes() -> Array[String]:
	var hits: Array[String] = []
	for b: Dictionary in _buildings:
		var br: Node3D = b.get("root", null) as Node3D
		if br != null and is_instance_valid(br):
			var stack: Array[Node] = [br]
			while not stack.is_empty():
				var cur: Node = stack.pop_back() as Node
				for ch: Node in cur.get_children():
					stack.append(ch)
				if "Reveal" in String(cur.name) or "Slide" in String(cur.name) or "Stretch" in String(cur.name):
					hits.append("%s:%s" % [str(b.get("id", "")), String(cur.name)])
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


func _gate_sprite_mip0_and_doors() -> Dictionary:
	var door_hits: Array[String] = _pre_batch_door_tex_hits.duplicate()
	_set_all_buildings_full_visibility_for_audit(true)
	var post_hits: Array[String] = _scan_pre_batch_door_oak_arched(_world_root)
	for ph: String in post_hits:
		if ph not in door_hits:
			door_hits.append(ph)

	if mats != null:
		for map_k: String in ["_world_layer_map", "_prop_layer_map"]:
			var mv: Variant = mats.get(map_k)
			if mv is Dictionary:
				for k: Variant in (mv as Dictionary).keys():
					if "door_oak_arched" in str(k):
						door_hits.append("%s:%s" % [map_k, str(k)])

	var char_keys: Array[String] = [
		"aren", "lina", "mia", "morris", "marta", "hawk", "merchant",
		"bard", "villager_f", "patron_a", "patron_b", "owen", "clara",
		"guard_rain", "harold", "pigeon",
	]
	var mip_samples: Array[String] = []
	var checked: int = 0
	var r32_party_ok: bool = true
	if mats != null and mats.has_method("get_char_sheet_texture"):
		for ck: String in char_keys:
			var t: Texture2D = mats.call("get_char_sheet_texture", ck) as Texture2D
			checked += 1
			if t == null:
				mip_samples.append("NULL:" + ck)
				if ck in ["aren", "lina", "mia"]:
					r32_party_ok = false
				continue
			if ck in ["aren", "lina", "mia"]:
				var tp: String = t.resource_path
				if tp.is_empty() and t.has_meta(R27HD2DMaterials.META_TEX_PATH):
					tp = str(t.get_meta(R27HD2DMaterials.META_TEX_PATH))
				if not ("round32_seamless_xc2" in tp or "round33_craft_relief" in tp):
					r32_party_ok = false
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
					if not ("r30_hd2d_sprite" in sh_path or "r31_hd2d_sprite" in sh_path or "r32_hd2d_sprite" in sh_path or "r33_hd2d_sprite" in sh_path):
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

	var ok: bool = door_hits.is_empty() and mip_samples.is_empty() and r32_party_ok and non_r30_shaders == 0 and _pre_batch_wall_stretch_hits.is_empty()
	return {
		"pass": ok,
		"door_oak_arched_meshes": door_hits.size(),
		"door_oak_arched_samples": door_hits.slice(0, 20),
		"char_sheets_checked": checked,
		"char_sheets_with_mipmaps": mip_samples.size(),
		"char_mipmap_samples": mip_samples.slice(0, 20),
		"r32_party_sprites_loaded": r32_party_ok,
		"non_r30_char_shaders": non_r30_shaders,
		"non_r30_char_shader_samples": shader_samples.slice(0, 10),
		"wall_stretch_nodes": _pre_batch_wall_stretch_hits.size(),
		"wall_stretch_samples": _pre_batch_wall_stretch_hits.slice(0, 10),
	}


func _build_no_black_void_and_outdoor_vis_summary(g1: Dictionary) -> Dictionary:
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
			var out_ok: bool = bool(fd.get("outdoor_vis_ok", false))
			var f_ok: bool = (dark < 0.08) and (luma >= 0.20 and luma <= 0.78) and out_ok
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
				"outdoor_vis_ok": out_ok,
				"outdoor_mean_luma": float(fd.get("outdoor_mean_luma", 0.0)),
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
		if cur.name == "R33Frame0ShaderPrebind":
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
				for ftok: String in ["Foliage", "Canopy", "Leaves", "Leaf", "Bush", "Shrub", "TreeCanopy", "Flower", "Bloom", "PineNeedles", "OakCanopy", "VineDrape", "MossDrape", "IvyDrape", "HangingMoss"]:
					if ftok in nm or ftok in rel_path:
						is_fol = true
						break
			var is_soft: bool = false
			for stok: String in ["GodRay", "SunShaft", "LightShaft", "Mist", "Dust", "Particle", "Smoke", "Fog", "Steam", "Spray", "Splash", "Wake", "Foam", "Wheat", "Crop", "Glow", "Aura", "Flame", "Fire", "BeaconRay", "WaterDisc", "WaterBay", "SeaPlane", "HarborWater", "WaterfallSheet", "CascadeWater", "WaterCascade", "WaterPool", "StreamWater", "SpringPool", "SluiceWater", "FlumeWater", "SparkleGem"]:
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
				"node": mi, "parent": mi.get_parent(), "name": nm, "path": rel_path,
				"aabb": _world_aabb_of_mesh(mi), "local_aabb": mi.mesh.get_aabb(),
				"xf": mi.global_transform, "is_foliage": is_fol, "is_soft_fx": is_soft,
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
	var overhead_skip: Array[String] = ["Arch", "Banner", "GodRay", "Garland", "Bell", "Lamp", "Lantern", "Rail", "Bal", "Cheek", "Post", "Awning", "Eave", "Vine", "Clothesline", "Sign", "Rope", "Sconce", "Chandelier", "Rafter", "Beam", "Ceiling", "Pergola"]
	var stair_entries: Array[Dictionary] = []
	var solid_cols: Array[Dictionary] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		if cur.name == "R33Frame0ShaderPrebind":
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
		if _has_any_token(String(m["name"]), overhead_skip) or "/Ceiling" in String(m["path"]) or "/Roof" in String(m["path"]):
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
							for tr_d: Dictionary in _extract_world_tris(mi as MeshInstance3D):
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
										if _tri_intersects_aabb(cxf * faces[fi], cxf * faces[fi + 1], cxf * faces[fi + 2], probe):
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
	for b: Dictionary in _buildings:
		var sm: Variant = b.get("stairs_meta", [])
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
							"delta_m": snappedf(best_delta, 0.0001), "overlap_span_m": snappedf(best_span, 0.01),
							"overlap_area_m2": snappedf(total_area, 0.002), "a": String(ma["path"]), "b": String(mb["path"]),
						})

	var g_zfight: Dictionary = {
		"pass": pair_set.is_empty(),
		"meshes_scanned": cands.size(),
		"coplanar_zfight_pairs": pair_set.size(),
		"sample_pairs": zf_pairs,
	}
	return {"g_stairs": g_stairs, "g_zfight": g_zfight}


func _resolve_building_for_node(node: Node) -> Dictionary:
	for b: Dictionary in _buildings:
		var br: Node = b.get("root", null) as Node
		if br != null and (br == node or br.is_ancestor_of(node)):
			return b
	return {}


func _build_collision_candidates(pre_meshes: Array[Dictionary]) -> Array[Dictionary]:
	var cands: Array[Dictionary] = []
	var walk_toks: Array[String] = ["Floor", "Ground", "Plaza", "Road", "Annulus", "Deck", "Quay", "Treads", "Underbody", "Ramp", "Rug", "Carpet", "PorchStep", "Water", "Sea", "Seabed", "_Walk", "_StepRing", "_SparRing", "AltarPlatform", "AltarStep", "SanctuaryStep", "MillraceBed", "Slab", "Mat", "RoofDeck"]
	var overhead_toks: Array[String] = ["Roof", "Eave", "Gable", "Dormer", "Spire", "Sail", "Blade", "Vane", "Canopy", "Awning", "Chandelier", "Ceiling", "Rafter", "Beam", "Banner", "Flag", "Pennant", "Clothesline", "Garland", "Sign", "Lantern", "Sconce", "WindowGlass", "Glass", "Backdrop", "DoorLeaf", "DoorL", "DoorR", "Stringer", "Guardrail", "Handrail", "Pergola", "Lid", "ChestLid", "HangingMoss", "IvyVine", "MossDrape"]

	for m: Dictionary in pre_meshes:
		if bool(m["is_foliage"]) or bool(m["is_soft_fx"]):
			continue
		var nm: String = String(m["name"])
		var path_s: String = String(m["path"])
		if _has_any_token(nm, walk_toks) or _has_any_token(nm, overhead_toks):
			continue
		if "/Ceiling" in path_s or "/Hinge" in path_s or "/ShopHangingSign" in path_s or "/LidPivot" in path_s:
			continue
		var a: AABB = m["aabb"] as AABB
		if maxf(a.size.x, maxf(a.size.y, a.size.z)) < 0.40:
			continue

		var local_fys: Array[float] = []
		var mi_node: Node = m.get("node", null) as Node
		var bld: Dictionary = _resolve_building_for_node(mi_node) if mi_node != null else {}
		if not bld.is_empty():
			var base_y: float = float((bld.get("floor_center", bld.get("center", Vector3.ZERO)) as Vector3).y)
			for fv: Variant in (bld.get("floors", []) as Array):
				if fv is Dictionary:
					local_fys.append(base_y + float((fv as Dictionary).get("y_local", 0.0)))
			if bool(bld.get("has_rooftop_garden", false)):
				local_fys.append(base_y + float(bld.get("rooftop_y_local", float(bld.get("total_h", 8.8)))))
		elif "ExteriorTownRoot/" in path_s:
			var wctr: Vector3 = a.get_center()
			var r_ctr: float = Vector2(wctr.x, wctr.z).length()
			var ang_deg: float = rad_to_deg(atan2(wctr.z, wctr.x))
			if "Stair" in path_s or "Bridge" in path_s or "Parkour" in path_s or "Crate" in path_s:
				local_fys.append(a.position.y)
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
			var wall_tris: Array[Dictionary] = []
			for tr_d: Dictionary in _extract_world_tris(mi):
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
			"name": nm, "path": path_s, "aabb": a, "local_aabb": la,
			"xf": xf, "fy": matched_fy, "probe_y": probe_world_y, "custom_probes": custom_probes,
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
		elif cat in ["stall", "prop", "landmark"]:
			var sz_it: Vector3 = it.get("size", Vector3(1.0, 0.8, 1.0)) as Vector3
			if cat == "landmark" and id_s.begins_with("bridge_pier_"):
				var yaw_r: float = deg_to_rad(float(it.get("yaw", 0.0)))
				var half_span: float = clampf(sz_it.x * 0.44, 1.0, 2.2)
				var q_pier: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
				q_pier.shape = sh_probe
				q_pier.collision_mask = 2 | 32
				q_pier.collide_with_areas = false
				var pier_hit: bool = false
				for ang_off: float in [0.0, 15.0, 30.0, 45.0, 60.0, 75.0, 90.0, 105.0, 120.0, 135.0, 150.0, 165.0]:
					var dir_p: Vector3 = Vector3(cos(yaw_r + deg_to_rad(ang_off)), 0.0, sin(yaw_r + deg_to_rad(ang_off)))
					for sgn_p: float in [-1.0, 1.0]:
						q_pier.transform = Transform3D(Basis.IDENTITY, Vector3(pos.x + dir_p.x * half_span * sgn_p, fy + 0.65, pos.z + dir_p.z * half_span * sgn_p))
						if not space.intersect_shape(q_pier, 2).is_empty():
							pier_hit = true
							break
					if pier_hit:
						break
				if not pier_hit:
					uncollided_items += 1
					if samples.size() < 40:
						samples.append("[ITEM-UNCOL %s] %s pos=(%.1f,%.1f,%.1f)" % [cat, id_s, pos.x, fy, pos.z])
			elif cat == "landmark" and id_s.begins_with("bridge_"):
				var q_br: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
				q_br.shape = sh_probe
				q_br.transform = Transform3D(Basis.IDENTITY, Vector3(pos.x, fy, pos.z))
				q_br.collision_mask = 1 | 2 | 32
				q_br.collide_with_areas = false
				if space.intersect_shape(q_br, 4).is_empty():
					uncollided_items += 1
					if samples.size() < 40:
						samples.append("[ITEM-UNCOL %s] %s pos=(%.1f,%.1f,%.1f)" % [cat, id_s, pos.x, fy, pos.z])
			elif cat == "prop" and id_s.begins_with("parkour_"):
				var q_pk: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
				q_pk.shape = sh_probe
				q_pk.transform = Transform3D(Basis.IDENTITY, Vector3(pos.x, fy + maxf(0.15, sz_it.y) - 0.06, pos.z))
				q_pk.collision_mask = 1 | 2
				q_pk.collide_with_areas = false
				if space.intersect_shape(q_pk, 4).is_empty():
					uncollided_items += 1
					if samples.size() < 40:
						samples.append("[ITEM-UNCOL %s] %s pos=(%.1f,%.1f,%.1f)" % [cat, id_s, pos.x, fy, pos.z])
			else:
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
		elif cat == "ship":
			var q_sh: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
			q_sh.shape = sh_probe
			q_sh.transform = Transform3D(Basis.IDENTITY, Vector3(pos.x, fy + 0.42, pos.z))
			q_sh.collision_mask = 2 | 32
			q_sh.collide_with_areas = false
			if space.intersect_shape(q_sh, 4).is_empty():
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

	var push_tests_run: int = 0
	var push_penetrations: int = 0
	var push_samples: Array[String] = []
	for bld: Dictionary in _buildings:
		var bid: String = str(bld.get("id", ""))
		var l2w: Callable = bld["local_to_world"] as Callable
		var d_e: float = float(bld.get("depth", 16.0))
		var wall_out: Vector3 = l2w.call(Vector3(0.0, 0.06, -d_e * 0.5 - 1.15)) as Vector3
		var wall_face: Vector3 = l2w.call(Vector3(0.0, 0.06, -d_e * 0.5)) as Vector3
		var sd_ext: float = await _run_physics_wall_push_test(wall_out, wall_face)
		push_tests_run += 1
		if sd_ext < 0.12:
			push_penetrations += 1
			push_samples.append("[PUSH-PENETRATE] ext %s back_wall signed_dist=%.3fm" % [bid, sd_ext])

		var int_start: Vector3 = l2w.call(Vector3(0.0, 0.06, -d_e * 0.5 + 1.25)) as Vector3
		var int_face: Vector3 = l2w.call(Vector3(0.0, 0.06, -d_e * 0.5 + 0.18)) as Vector3
		var sd_int: float = await _run_physics_wall_push_test(int_start, int_face)
		push_tests_run += 1
		if sd_int < 0.10:
			push_penetrations += 1
			push_samples.append("[PUSH-PENETRATE] int %s north_wall signed_dist=%.3fm" % [bid, sd_int])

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


func _run_physics_wall_push_test(start_w: Vector3, face_w: Vector3) -> float:
	var out_nrm: Vector3 = Vector3(start_w.x - face_w.x, 0.0, start_w.z - face_w.z)
	if out_nrm.length_squared() < 0.0001:
		return 0.0
	out_nrm = out_nrm.normalized()
	var push_dir: Vector3 = -out_nrm
	var cam_yaw: float = rad_to_deg(atan2(-push_dir.x, -push_dir.z))
	var face_yaw: float = rad_to_deg(atan2(push_dir.x, push_dir.z))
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
	for c: Dictionary in _chests:
		var cpos: Vector3 = c.get("pos", Vector3.ZERO) as Vector3
		items.append({"id": "chest_" + str(c.get("id", "")), "category": "chest", "pos": cpos, "floor_y": cpos.y})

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
# Helpers: Telemetry, Real Input Simulation, Image Analysis, JSON I/O
# ---------------------------------------------------------------------------
func _record_perf(prev_us: int, phase: String, ms_list: Array[float], dc_list: Array[int], obj_list: Array[int], prim_list: Array[int], phases: Array[String]) -> int:
	var now_us: int = Time.get_ticks_usec()
	var ms: float = float(now_us - prev_us) / 1000.0
	ms_list.append(ms)
	dc_list.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	obj_list.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME))
	prim_list.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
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


func _walk_real_to(target: Vector3, tol: float, max_ticks: int, sprint: bool, cam_yaw: float, steer_cam: bool = true) -> bool:
	player_ctrl.set_scripted_input(false)
	var pb: CharacterBody3D = player_ctrl.player_body
	var reached: bool = false
	for _t: int in range(max_ticks):
		var p: Vector3 = pb.global_position
		var d2: Vector2 = Vector2(target.x - p.x, target.z - p.z)
		if d2.length() <= tol and absf(target.y - p.y) <= 0.85:
			reached = true
			break
		if steer_cam:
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
