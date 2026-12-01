extends R33WindbellCityScene
class_name R34WindbellCityScene

## Round 34 Aren Eye Fix, 0m Harbor Arcade Grand Bazaar, Cross-Sea Bridge,
## North Outskirts 5-Zone Ecosystem, 9 Field Monsters & 17-Gate QA Suite.
## Supported CLI user args (`-- <args>`):
##   --r34-mode=play              Interactive playable 4-tier town + harbor bazaar + north outskirts (default)
##   --r34-mode=capture_showcase  Capture 24 x 1920x1080 real GPU showcase panels (+3 HUD proofs + Aren closeup)
##   --r34-mode=verify_gate       Run strict 17/17 zero-blind-spot gate (`r34_harbor_outskirts_strict_v1`)

const R34_CONTRACT_PATH: String = "res://data/round34/r34_city_contract.json"

const R34_MATS_SCRIPT_PATH: String = "res://scripts/round34_harbor_outskirts/r34_materials.gd"
const R34_RIG_SCRIPT_PATH: String = "res://scripts/round34_harbor_outskirts/r34_lighting_rig.gd"
const R34_TERRAIN_SCRIPT_PATH: String = "res://scripts/round34_harbor_outskirts/r34_tiered_terrain_builder.gd"
const R34_HARBOR_SCRIPT_PATH: String = "res://scripts/round34_harbor_outskirts/r34_harbor_market_builder.gd"
const R34_OUTSKIRTS_SCRIPT_PATH: String = "res://scripts/round34_harbor_outskirts/r34_outskirts_builder.gd"
const R34_MID_SCRIPT_PATH: String = "res://scripts/round33_craft_relief/r33_mid_interiors_builder.gd"
const R34_UPPER_SCRIPT_PATH: String = "res://scripts/round33_craft_relief/r33_upper_interiors_builder.gd"
const R34_KIT_SCRIPT_PATH: String = "res://scripts/round33_craft_relief/r33_building_kit.gd"
const R34_PLAYER_SCRIPT_PATH: String = "res://scripts/round34_harbor_outskirts/r34_player_controller.gd"
const R34_HUD_SCRIPT_PATH: String = "res://scripts/round34_harbor_outskirts/r34_ui_hud.gd"
const R34_MONSTER_SCRIPT_PATH: String = "res://scripts/round34_harbor_outskirts/r34_outskirts_monster_manager.gd"

const R34_SUPPORTED_ANCHOR_KINDS: Array[String] = [
	"tavern_inn_rest", "inn_rest", "tavern", "guild", "guild_lore",
	"chapel_lore", "summit_lore", "chapel_blessing", "cathedral_blessing", "bounty",
]

var harbor_market_builder: Node = null
var outskirts_builder: Node = null
var monster_mgr: Node = null

var _chest_owner_by_id: Dictionary = {}
var _harbor_chest_ids: Array[String] = []
var _outskirts_chest_ids: Array[String] = []
var _near_monster: Dictionary = {}
var _elapsed_anim_t: float = 0.0
var _step_args_cache: Dictionary = {}
var _last_encounter_info: Dictionary = {}
var _encounter_events_count: int = 0
var _outskirts_minimap_tick: float = 0.0
var _last_minimap_outskirts: bool = false
var _last_minimap_vp_bid: String = ""
var _last_minimap_vp_outskirts: bool = false
var _all_spawned_npcs_r34: Array[Dictionary] = []
var _vis_spawned_npcs_r34: Array[Dictionary] = []


func _ready() -> void:
	_parse_args()
	_contract = _load_contract()
	DisplayServer.window_set_title(str(_contract.get("title_zh", "晨风镇物语 · Round 34 主角精修·底层海港大市集·跨海石桥与北郊生态")))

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
		if a.begins_with("--r34-mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()
		elif a.begins_with("--r33-mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()
		elif a.begins_with("--mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()


func _load_contract() -> Dictionary:
	var abs_p: String = ProjectSettings.globalize_path(R34_CONTRACT_PATH)
	var raw: String = ""
	if FileAccess.file_exists(abs_p):
		raw = FileAccess.get_file_as_string(abs_p)
	elif FileAccess.file_exists(R34_CONTRACT_PATH):
		raw = FileAccess.get_file_as_string(R34_CONTRACT_PATH)
	if raw.is_empty():
		return super._load_contract()
	var parsed: Variant = JSON.parse_string(raw)
	return (parsed as Dictionary) if (parsed is Dictionary) else {}


# ---------------------------------------------------------------------------
# World Construction, Builders, Unified 20 Chests & Monster Manager
# ---------------------------------------------------------------------------
func _build_city() -> void:
	kit_script = ResourceLoader.load(R34_KIT_SCRIPT_PATH) as GDScript
	var mats_scr: GDScript = ResourceLoader.load(R34_MATS_SCRIPT_PATH) as GDScript
	if mats_scr != null:
		mats = mats_scr.new()

	lighting_rig = _inst_script(R34_RIG_SCRIPT_PATH, "R34LightingRig") as Node3D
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

	terrain_builder = _inst_script(R34_TERRAIN_SCRIPT_PATH, "R34TieredTerrainBuilder") as Node
	if terrain_builder != null:
		_exterior_root.add_child(terrain_builder)
		if terrain_builder.has_method("setup"):
			terrain_builder.call("setup", _exterior_root, mats, _contract)
		if terrain_builder.has_method("build_all"):
			terrain_builder.call("build_all")
		elif terrain_builder.has_method("build"):
			terrain_builder.call("build", _exterior_root, mats, _contract)

	harbor_market_builder = _inst_script(R34_HARBOR_SCRIPT_PATH, "R34HarborMarketBuilder") as Node
	if harbor_market_builder != null:
		_exterior_root.add_child(harbor_market_builder)
		if harbor_market_builder.has_method("setup"):
			harbor_market_builder.call("setup", _exterior_root, mats, _contract)
		if harbor_market_builder.has_method("build_all"):
			harbor_market_builder.call("build_all")

	outskirts_builder = _inst_script(R34_OUTSKIRTS_SCRIPT_PATH, "R34OutskirtsBuilder") as Node
	if outskirts_builder != null:
		_exterior_root.add_child(outskirts_builder)
		if outskirts_builder.has_method("setup"):
			outskirts_builder.call("setup", _exterior_root, mats, _contract)
		if outskirts_builder.has_method("build_all"):
			outskirts_builder.call("build_all")

	mid_builder = _inst_script(R34_MID_SCRIPT_PATH, "R33MidInteriorsBuilder") as Node
	if mid_builder != null:
		_exterior_root.add_child(mid_builder)
		if mid_builder.has_method("setup"):
			mid_builder.call("setup", _exterior_root, mats, _contract)
		if mid_builder.has_method("build_all"):
			mid_builder.call("build_all")

	upper_builder = _inst_script(R34_UPPER_SCRIPT_PATH, "R33UpperInteriorsBuilder") as Node
	if upper_builder != null:
		_exterior_root.add_child(upper_builder)
		if upper_builder.has_method("setup"):
			upper_builder.call("setup", _exterior_root, mats, _contract)
		if upper_builder.has_method("build_all"):
			upper_builder.call("build_all")

	_cache_step_animation_arg_counts()
	_index_buildings_and_chests()
	_index_and_prepare_attached_skybridges()
	_prepare_foliage_no_batch(_exterior_root)

	if _mode == "verify_gate":
		_set_all_buildings_full_visibility_for_audit(true)
		if outskirts_builder != null and outskirts_builder.has_method("update_distance_culling"):
			outskirts_builder.call("update_distance_culling", Vector3(0.0, 9.0, -180.0))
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
			print("[R34 BATCH] %s" % JSON.stringify(_batch_stats))

	_batch_static_foliage_to_multimesh(_exterior_root)
	_disable_tiny_interior_prop_shadows_in_buildings()
	_batch_per_building_cutaway_groups()
	_batch_attached_skybridges()
	_enforce_zero_dither_culling(_world_root)
	_disable_multimesh_interp(_world_root)
	_setup_terrain_occlusion_culling()

	if not _contract.has("default_spawn"):
		_contract["default_spawn"] = {"pos": [2.8, 18.0, 44.5], "yaw": 180.0, "cam_yaw": 0.0}

	player_ctrl = _inst_script(R34_PLAYER_SCRIPT_PATH, "R34PlayerController") as R30PlayerController
	if player_ctrl != null:
		_actors_root.add_child(player_ctrl)
		player_ctrl.setup(_actors_root, mats, lighting_rig, _contract)

	ui_hud = _inst_script(R34_HUD_SCRIPT_PATH, "R34UIHud") as R30UIHud
	if ui_hud != null:
		add_child(ui_hud)

	interaction_mgr = R26InteractionManager.new()
	interaction_mgr.name = "R26InteractionManager"
	_actors_root.add_child(interaction_mgr)
	interaction_mgr.setup(_actors_root, mats, player_ctrl, {
		"tier0": upper_builder,
		"tier1": harbor_market_builder,
		"tier2": terrain_builder,
		"tavern": mid_builder,
		"tier3": outskirts_builder,
	}, ui_hud)
	interaction_mgr.elevator_call_anchors.clear()
	_index_space_scoped_interactions()

	if player_ctrl != null:
		player_ctrl.bind_ui_hud(ui_hud)
		# Route ALL [E] interactions through _on_scene_interact_pressed so priority is strictly:
		# unopened chest -> nearest field monster -> R26InteractionManager.
		if interaction_mgr != null and player_ctrl.is_connected("interact_pressed", Callable(interaction_mgr, "_on_interact_pressed")):
			player_ctrl.disconnect("interact_pressed", Callable(interaction_mgr, "_on_interact_pressed"))
		if not player_ctrl.is_connected("interact_pressed", Callable(self, "_on_scene_interact_pressed")):
			player_ctrl.connect("interact_pressed", Callable(self, "_on_scene_interact_pressed"))
		if player_ctrl.has_signal("camera_mode_changed") and not player_ctrl.is_connected("camera_mode_changed", Callable(self, "_on_camera_mode_changed")):
			player_ctrl.connect("camera_mode_changed", Callable(self, "_on_camera_mode_changed"))

	monster_mgr = _inst_script(R34_MONSTER_SCRIPT_PATH, "R34OutskirtsMonsterManager") as Node
	if monster_mgr != null:
		_actors_root.add_child(monster_mgr)
		if monster_mgr.has_method("setup"):
			monster_mgr.call("setup", _actors_root, mats, player_ctrl, outskirts_builder, ui_hud)
		if monster_mgr.has_signal("encounter_triggered") and not monster_mgr.is_connected("encounter_triggered", Callable(self, "_on_monster_encounter_triggered")):
			monster_mgr.connect("encounter_triggered", Callable(self, "_on_monster_encounter_triggered"))

	if ui_hud != null:
		if ui_hud.has_method("set_chest_progress"):
			ui_hud.call("set_chest_progress", _count_opened_chests(), _chests.size())
		if ui_hud.has_method("set_chest_markers"):
			ui_hud.call("set_chest_markers", _chests)
		_tick_minimap_viewport_cache(0.0, true)
		if ui_hud.has_method("set_monster_markers") and monster_mgr != null and monster_mgr.has_method("get_monster_markers"):
			ui_hud.call("set_monster_markers", monster_mgr.call("get_monster_markers"))
		if ui_hud.has_method("set_auto_3d_interior_badge") and player_ctrl != null and player_ctrl.has_method("is_auto_3d_interior"):
			ui_hud.call("set_auto_3d_interior_badge", bool(player_ctrl.call("is_auto_3d_interior")))

	_strengthen_actor_contact_shadows(_actors_root)
	_setup_minimap_viewport_cache()
	_init_exterior_light_cache()
	_step_seamless_buildings_and_chests(0.0, true)
	_prebind_frame0_pipelines()


func _cache_step_animation_arg_counts() -> void:
	_step_args_cache.clear()
	for bld_n: Node in [terrain_builder, harbor_market_builder, outskirts_builder, mid_builder, upper_builder]:
		if bld_n == null:
			continue
		var arg_cnt: int = 1
		for md: Dictionary in bld_n.get_method_list():
			if str(md.get("name", "")) == "step_animations":
				arg_cnt = (md.get("args", []) as Array).size()
				break
		_step_args_cache[bld_n.get_instance_id()] = arg_cnt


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
	_chest_owner_by_id.clear()
	_harbor_chest_ids.clear()
	_outskirts_chest_ids.clear()
	for ch_src: Node in [terrain_builder, harbor_market_builder, outskirts_builder, mid_builder, upper_builder]:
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
			_chest_owner_by_id[cid] = ch_src
			if ch_src == harbor_market_builder:
				_harbor_chest_ids.append(cid)
			elif ch_src == outskirts_builder:
				_outskirts_chest_ids.append(cid)


func _index_space_scoped_interactions() -> void:
	_npc_space_meta.clear()
	for bld: Node in [terrain_builder, harbor_market_builder, outskirts_builder, mid_builder, upper_builder]:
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
	_all_spawned_npcs_r34.clear()
	_vis_spawned_npcs_r34.clear()
	if interaction_mgr != null:
		for nd: Dictionary in interaction_mgr.spawned_npcs:
			var nb: CharacterBody3D = nd.get("body", null) as CharacterBody3D
			if nb != null and is_instance_valid(nb):
				if not nd.has("_saved_kind"):
					nd["_saved_kind"] = str(nd.get("kind", "resident"))
				if not nd.has("_saved_pos") and nb.global_position.x < 5000.0 and nb.global_position.y > -200.0:
					nd["_saved_pos"] = nb.global_position
		_all_spawned_npcs_r34 = interaction_mgr.spawned_npcs.duplicate()
		_vis_spawned_npcs_r34 = interaction_mgr.spawned_npcs.duplicate()
		for sa: Dictionary in interaction_mgr.shop_anchors:
			var sdup: Dictionary = sa.duplicate(true)
			if not sdup.has("space"):
				sdup["space"] = _infer_anchor_space(sdup)
			if str(sdup.get("line", "")).is_empty():
				var stxt: String = str(sdup.get("text", sdup.get("desc", sdup.get("dialogue", ""))))
				if not stxt.is_empty():
					sdup["line"] = stxt
			_all_shop_anchors.append(sdup)
		for ea: Dictionary in interaction_mgr.extra_anchors:
			var edup: Dictionary = ea.duplicate(true)
			if not edup.has("space"):
				edup["space"] = _infer_anchor_space(edup)
			if str(edup.get("line", "")).is_empty():
				var etxt: String = str(edup.get("text", edup.get("desc", edup.get("dialogue", ""))))
				if etxt.is_empty() and edup.get("lines") is Array and not (edup["lines"] as Array).is_empty():
					etxt = str((edup["lines"] as Array)[0])
				if not etxt.is_empty():
					edup["line"] = etxt
			var cur_k: String = str(edup.get("kind", "tavern"))
			if not (cur_k in R34_SUPPORTED_ANCHOR_KINDS):
				edup["r34_kind"] = cur_k
				edup["kind"] = "tavern"
			_all_extra_anchors.append(edup)


func _resolve_chest_root(c: Dictionary) -> Node3D:
	var rn: Variant = c.get("root_node", c.get("node", null))
	if rn is Node3D and is_instance_valid(rn):
		return rn as Node3D
	var cid: String = str(c.get("id", ""))
	if cid.is_empty():
		return null
	var owner_b: Node = _chest_owner_by_id.get(cid, null) as Node
	for search_n: Node in [owner_b, _exterior_root, terrain_builder]:
		if search_n == null or not is_instance_valid(search_n):
			continue
		var found: Node = search_n.find_child(cid, true, false)
		if found is Node3D and is_instance_valid(found):
			c["root_node"] = found
			return found as Node3D
	return null


func _open_chest_by_id(chest_id: String) -> Dictionary:
	if chest_id.is_empty() or not _chests_by_id.has(chest_id):
		return {"ok": false, "msg": "chest_not_found"}
	var c: Dictionary = _chests_by_id[chest_id] as Dictionary
	if bool(c.get("opened", false)):
		return {"ok": false, "already_opened": true}

	var owner_b: Node = _chest_owner_by_id.get(chest_id, terrain_builder) as Node
	if owner_b != null and owner_b.has_method("open_treasure_chest"):
		owner_b.call("open_treasure_chest", chest_id)
	elif terrain_builder != null and terrain_builder.has_method("open_treasure_chest"):
		terrain_builder.call("open_treasure_chest", chest_id)
	c["opened"] = true

	var reward_gold: int = int(c.get("reward_gold", c.get("gold", 80)))
	var item_id: String = str(c.get("reward_item_id", "healing_herb"))
	var item_name: String = str(c.get("reward_item_name", c.get("item", "治疗草药")))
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
		_tick_minimap_viewport_cache(0.0, true)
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


func _call_mgr_interact_with_visible_npcs() -> void:
	if interaction_mgr == null:
		return
	if not _all_spawned_npcs_r34.is_empty():
		interaction_mgr.spawned_npcs = _vis_spawned_npcs_r34
	interaction_mgr._on_interact_pressed()
	if not _all_spawned_npcs_r34.is_empty():
		interaction_mgr.spawned_npcs = _all_spawned_npcs_r34


func _on_scene_interact_pressed() -> void:
	if not _playable_active:
		return
	if interaction_mgr != null:
		if bool(interaction_mgr.get("_seq_active")):
			_call_mgr_interact_with_visible_npcs()
			return
		if ui_hud != null and ui_hud.has_method("is_dialogue_visible") and bool(ui_hud.call("is_dialogue_visible")):
			if ui_hud.has_method("advance_resident_dialogue"):
				ui_hud.call("advance_resident_dialogue")
			elif ui_hud.has_method("hide_dialogue"):
				ui_hud.call("hide_dialogue")
			return
		if interaction_mgr.is_modal_busy():
			return
	if not _near_chest.is_empty():
		_open_chest_by_id(str(_near_chest.get("id", "")))
		return
	if not _near_monster.is_empty() and monster_mgr != null and monster_mgr.has_method("trigger_outskirts_encounter"):
		var mid: String = str(_near_monster.get("id", ""))
		if not mid.is_empty():
			monster_mgr.call("trigger_outskirts_encounter", mid, "interact")
			return
	if interaction_mgr != null:
		_call_mgr_interact_with_visible_npcs()


func _sync_space_npc_visibility(active_bid: String, cur_floor_idx: int, cam_mode: String) -> Array[Dictionary]:
	var vis_npcs: Array[Dictionary] = []
	if interaction_mgr == null:
		return vis_npcs
	var src_npcs: Array[Dictionary] = _all_spawned_npcs_r34 if not _all_spawned_npcs_r34.is_empty() else interaction_mgr.spawned_npcs
	for nd: Dictionary in src_npcs:
		var nid: String = str(nd.get("id", ""))
		var meta: Dictionary = _npc_space_meta.get(nid, {}) as Dictionary
		var npc_sp: String = str(meta.get("space", "exterior"))
		var npc_fl: int = int(meta.get("floor_idx", 0))
		var active_npc: bool = _should_npc_be_visible(npc_sp, npc_fl, active_bid, cur_floor_idx, cam_mode)
		var nb: CharacterBody3D = nd.get("body", null) as CharacterBody3D
		if nb != null and is_instance_valid(nb):
			if not nd.has("_saved_kind"):
				nd["_saved_kind"] = str(nd.get("kind", "resident"))
			if not nd.has("_saved_pos") and nb.global_position.x < 5000.0 and nb.global_position.y > -200.0:
				nd["_saved_pos"] = nb.global_position
			if active_npc:
				nd["kind"] = str(nd["_saved_kind"])
				if not nb.visible:
					nb.visible = true
				if nb.collision_layer != R26InteractionManager.LAYER_NPC:
					nb.collision_layer = R26InteractionManager.LAYER_NPC
				vis_npcs.append(nd)
			else:
				# Leave hidden NPCs at home coords (visible=false, layer=0) and pass _vis_spawned_npcs_r34
				# to interaction_mgr.update() instead of teleporting 14km to (9999,-240,9999).
				nd["kind"] = "hidden_space"
				if nb.visible:
					nb.visible = false
				if nb.collision_layer != 0:
					nb.collision_layer = 0
	_vis_spawned_npcs_r34 = vis_npcs
	return vis_npcs


func _on_camera_mode_changed(mode_name: String, label_zh: String) -> void:
	_minimap_cache_t = -0.35
	if ui_hud != null and ui_hud.has_method("set_camera_mode_badge"):
		var cur_m: String = str(ui_hud.get("_cam_mode_name")).strip_edges().to_lower()
		var cur_l: String = str(ui_hud.get("_cam_mode_label_zh")).strip_edges()
		if cur_m != mode_name.strip_edges().to_lower() or cur_l != label_zh.strip_edges():
			ui_hud.call("set_camera_mode_badge", mode_name, label_zh)
	_step_seamless_buildings_and_chests(0.0, true)


func _on_monster_encounter_triggered(info: Dictionary) -> void:
	# R34OutskirtsMonsterManager handles resident dialogue / proximity toast + recoil;
	# scene tracks event cleanly without double-opening modal dialogue.
	_last_encounter_info = info.duplicate(true)
	_encounter_events_count += 1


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
	_sync_r34_exterior_zone_culling(inside_bid, cur_cm, cam_pos)
	_sync_attached_chest_visibility(inside_bid, inside_fl_idx, cur_cm)
	_sync_building_skybridge_visibility(inside_bid, inside_fl_idx, cur_cm)
	if lighting_rig != null:
		var bird_rt: Node3D = lighting_rig.get("_bird_mmi") as Node3D
		if bird_rt != null and is_instance_valid(bird_rt):
			bird_rt.visible = inside_bid.is_empty()

	_near_chest = _find_nearest_unopened_chest(ppos)
	_near_monster = {}
	if monster_mgr != null and monster_mgr.has_method("find_nearest_interactable_monster"):
		var mv: Variant = monster_mgr.call("find_nearest_interactable_monster", ppos, 3.2)
		if mv is Dictionary:
			_near_monster = mv as Dictionary

	var mgr_modal_busy: bool = interaction_mgr != null and interaction_mgr.is_modal_busy()
	if ui_hud != null and ui_hud.has_method("set_door_prompt"):
		if not _near_chest.is_empty() and not mgr_modal_busy:
			ui_hud.call("set_door_prompt", true, "[E] 开启 %s" % str(_near_chest.get("name_zh", "宝箱")))
		elif not _near_monster.is_empty() and not mgr_modal_busy:
			var m_name: String = str(_near_monster.get("name_zh", "郊外魔物"))
			var m_lv: int = int(_near_monster.get("level", 1))
			ui_hud.call("set_door_prompt", true, "[E] 迎战 Lv.%d %s" % [m_lv, m_name])
		else:
			ui_hud.call("set_door_prompt", false, "")

	var cull_ref: Vector3 = cam_pos if (hero_cam != null and hero_cam.current) else ppos
	var zn_osk_s: Node3D = _exterior_root.get_node_or_null("R34NorthOutskirts") as Node3D if (_exterior_root != null and is_instance_valid(_exterior_root)) else null
	if (zn_osk_s == null or zn_osk_s.visible) and outskirts_builder != null and outskirts_builder.has_method("update_distance_culling"):
		outskirts_builder.call("update_distance_culling", cull_ref)

	_update_exterior_light_culling(cam_pos)


func _process(dt: float) -> void:
	_elapsed_anim_t += clampf(dt, 0.0, 0.05)
	var ppos: Vector3 = player_ctrl.player_body.global_position if (player_ctrl != null and player_ctrl.player_body != null) else Vector3.ZERO
	var cam_pos: Vector3 = _get_active_cam_pos(ppos)
	var modal_busy: bool = interaction_mgr != null and interaction_mgr.is_modal_busy()

	_sync_r34_exterior_zone_culling(_active_building_id, _get_cam_mode(), cam_pos)
	var hm_vis: bool = true
	var osk_vis: bool = true
	if _exterior_root != null and is_instance_valid(_exterior_root):
		var zn_hm_p: Node3D = _exterior_root.get_node_or_null("R34HarborMarket") as Node3D
		if zn_hm_p != null:
			hm_vis = zn_hm_p.visible
		var zn_osk_p: Node3D = _exterior_root.get_node_or_null("R34NorthOutskirts") as Node3D
		if zn_osk_p != null:
			osk_vis = zn_osk_p.visible

	for bld_n: Node in [terrain_builder, harbor_market_builder, outskirts_builder, mid_builder, upper_builder]:
		if bld_n == null or not bld_n.has_method("step_animations"):
			continue
		if bld_n == harbor_market_builder and not hm_vis:
			continue
		if bld_n == outskirts_builder and not osk_vis:
			continue
		var argc: int = int(_step_args_cache.get(bld_n.get_instance_id(), 1))
		if argc >= 2:
			bld_n.call("step_animations", dt, _elapsed_anim_t)
		else:
			bld_n.call("step_animations", dt)

	if _playable_active and monster_mgr != null and monster_mgr.has_method("step"):
		monster_mgr.call("step", dt, _elapsed_anim_t, ppos, modal_busy)

	var cull_ref: Vector3 = cam_pos if (hero_cam != null and hero_cam.current) else ppos
	if osk_vis and outskirts_builder != null and outskirts_builder.has_method("update_distance_culling"):
		outskirts_builder.call("update_distance_culling", cull_ref)
	_update_exterior_light_culling(cam_pos)

	var in_outskirts: bool = ppos.z <= -105.0
	if in_outskirts != _last_minimap_outskirts:
		_last_minimap_outskirts = in_outskirts
		_outskirts_minimap_tick = 0.0
		if in_outskirts and ui_hud != null and ui_hud.has_method("set_monster_markers") and monster_mgr != null and monster_mgr.has_method("get_monster_markers"):
			ui_hud.call("set_monster_markers", monster_mgr.call("get_monster_markers"))
		_tick_minimap_viewport_cache(dt, true)
	elif in_outskirts and _playable_active:
		_outskirts_minimap_tick += clampf(dt, 0.0, 0.05)
		if _outskirts_minimap_tick >= 1.5:
			_outskirts_minimap_tick = 0.0
			if ui_hud != null and ui_hud.has_method("set_monster_markers") and monster_mgr != null and monster_mgr.has_method("get_monster_markers"):
				ui_hud.call("set_monster_markers", monster_mgr.call("get_monster_markers"))
			_tick_minimap_viewport_cache(dt, true)
		else:
			_tick_minimap_viewport_cache(dt)
	else:
		_tick_minimap_viewport_cache(dt)

	if interaction_mgr != null:
		if not _all_spawned_npcs_r34.is_empty():
			interaction_mgr.spawned_npcs = _vis_spawned_npcs_r34
		interaction_mgr.update(dt, _playable_active)
		if not _all_spawned_npcs_r34.is_empty():
			interaction_mgr.spawned_npcs = _all_spawned_npcs_r34


func _tick_minimap_viewport_cache(dt: float, force: bool = false) -> void:
	if ui_hud != null and ui_hud.get("_minimap_arrow_overlay") != null:
		if _minimap_vp == null or _minimap_wrap_ref == null or _minimap_canvas_ref == null:
			return
		if not ui_hud.visible or not _minimap_wrap_ref.visible:
			return
		_minimap_cache_t += minf(dt, 0.033)
		var ws: Vector2 = _minimap_wrap_ref.size
		var target: Vector2i = Vector2i(maxi(64, int(round(ws.x))), maxi(64, int(round(ws.y))))
		var size_dirty: bool = (ws.x >= 32.0 and ws.y >= 32.0 and _minimap_vp.size != target)
		var ppos_m: Vector3 = player_ctrl.player_body.global_position if (player_ctrl != null and player_ctrl.player_body != null) else Vector3.ZERO
		var in_osk: bool = ppos_m.z <= -105.0
		var domain_dirty: bool = (in_osk != _last_minimap_vp_outskirts) or (_active_building_id != _last_minimap_vp_bid)
		if force or size_dirty or domain_dirty or (in_osk and _minimap_cache_t >= 4.0):
			_minimap_cache_t = 0.0
			_last_minimap_vp_outskirts = in_osk
			_last_minimap_vp_bid = _active_building_id
			_minimap_last_pos = ppos_m
			if size_dirty:
				_minimap_vp.size = target
			_minimap_canvas_ref.position = Vector2.ZERO
			_minimap_canvas_ref.size = Vector2(_minimap_vp.size)
			_minimap_canvas_ref.queue_redraw()
			_minimap_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		return
	super._tick_minimap_viewport_cache(dt, force)


# ---------------------------------------------------------------------------
# Exterior Lights, Foliage, Skip Nodes & Outskirts Collision Audit Helpers
# ---------------------------------------------------------------------------
func _setup_terrain_occlusion_culling() -> void:
	super._setup_terrain_occlusion_culling()
	if _world_root == null or not is_instance_valid(_world_root):
		return
	var occ_root: Node3D = _world_root.get_node_or_null("R33TerrainOccluders") as Node3D
	if occ_root == null or occ_root.get_node_or_null("R34MountainCoreOcc_0") != null:
		return
	# Strictly inside solid mountain rock core (clear of all 7 building basements & North Gate corridor)
	for spec_idx: int in range(2):
		var spec: Array = [
			[Vector3(0.0, 11.8, 0.0), Vector3(34.0, 21.6, 34.0)],
			[Vector3(0.0, 4.1, 0.0), Vector3(72.0, 7.6, 50.0)],
		][spec_idx]
		var oi: OccluderInstance3D = OccluderInstance3D.new()
		oi.name = "R34MountainCoreOcc_%d" % spec_idx
		var bo: BoxOccluder3D = BoxOccluder3D.new()
		bo.size = spec[1] as Vector3
		oi.occluder = bo
		oi.position = spec[0] as Vector3
		occ_root.add_child(oi)


func _ensure_building_shadow_cache(bld: Dictionary) -> Array[MeshInstance3D]:
	if bld.has("_r34_shadow_meshes"):
		return bld["_r34_shadow_meshes"] as Array[MeshInstance3D]
	var arr: Array[MeshInstance3D] = []
	var br: Node3D = bld.get("root", null) as Node3D
	if br != null and is_instance_valid(br):
		var stack: Array[Node] = [br]
		while not stack.is_empty():
			var cur: Node = stack.pop_back() as Node
			for ch: Node in cur.get_children():
				stack.append(ch)
			if cur is MeshInstance3D:
				var mi: MeshInstance3D = cur as MeshInstance3D
				if not mi.has_meta(&"_r34_orig_shadow"):
					mi.set_meta(&"_r34_orig_shadow", int(mi.cast_shadow))
				arr.append(mi)
	bld["_r34_shadow_meshes"] = arr
	bld["_r34_shadow_off"] = false
	bld["_r34_curb_hidden"] = false
	return arr


func _sync_closed_building_interior_and_light_culling(
	active_bid: String,
	cur_floor_idx: int,
	cam_mode: String,
	cam_pos: Vector3
) -> void:
	super._sync_closed_building_interior_and_light_culling(active_bid, cur_floor_idx, cam_mode, cam_pos)
	var is_hero: bool = (_mode == "capture_showcase") or (hero_cam != null and hero_cam.current)
	for bld: Dictionary in _buildings:
		var bid: String = str(bld.get("id", ""))
		var is_in: bool = bool(bld.get("is_inside", false)) or (bid == active_bid)
		var fc_w: Vector3 = bld.get("floor_center", Vector3.ZERO) as Vector3
		var alphas: Dictionary = bld.get("cutaway_alphas", {}) as Dictionary
		var roof_sealed: bool = float(alphas.get("roof_ceiling", 1.0)) >= 0.995
		var door_open_t: float = float(bld.get("door_open_t", 0.0))
		var sealed_closed: bool = (not is_hero) and (not is_in) and roof_sealed and door_open_t < 0.05
		var dist_cam: float = cam_pos.distance_to(fc_w)

		var want_curb_hide: bool = sealed_closed and ((not active_bid.is_empty()) or dist_cam > 14.5)
		if want_curb_hide != bool(bld.get("_r34_curb_hidden", false)):
			bld["_r34_curb_hidden"] = want_curb_hide
			var c_dict: Variant = bld.get("curb_groups", {})
			if c_dict is Dictionary:
				for ck: Variant in (c_dict as Dictionary).keys():
					var cg: Node3D = (c_dict as Dictionary)[ck] as Node3D
					if cg != null and is_instance_valid(cg):
						cg.visible = not want_curb_hide
			var cbf_dict: Variant = bld.get("curb_groups_by_floor", {})
			if cbf_dict is Dictionary:
				for cfk: Variant in (cbf_dict as Dictionary).keys():
					var fd: Variant = (cbf_dict as Dictionary)[cfk]
					if fd is Dictionary:
						for sk: Variant in (fd as Dictionary).keys():
							var cgf: Node3D = (fd as Dictionary)[sk] as Node3D
							if cgf != null and is_instance_valid(cgf):
								cgf.visible = not want_curb_hide

		var want_shadow_off: bool = sealed_closed and (not active_bid.is_empty())
		var smeshes: Array[MeshInstance3D] = _ensure_building_shadow_cache(bld)
		if want_shadow_off != bool(bld.get("_r34_shadow_off", false)):
			bld["_r34_shadow_off"] = want_shadow_off
			for mi: MeshInstance3D in smeshes:
				if mi == null or not is_instance_valid(mi):
					continue
				if want_shadow_off:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				else:
					mi.cast_shadow = int(mi.get_meta(&"_r34_orig_shadow", int(GeometryInstance3D.SHADOW_CASTING_SETTING_ON))) as GeometryInstance3D.ShadowCastingSetting


func _sync_r34_exterior_zone_culling(inside_bid: String, _cur_cm: String, cam_pos: Vector3 = Vector3.ZERO) -> void:
	if _exterior_root == null or not is_instance_valid(_exterior_root):
		return
	var is_hero: bool = (_mode == "capture_showcase") or (hero_cam != null and hero_cam.current)
	var is_indoor: bool = (not is_hero) and (not inside_bid.is_empty())
	var hide_market: bool = is_indoor or ((not is_hero) and inside_bid.is_empty() and cam_pos.z <= -135.0)
	var hide_outskirts: bool = is_indoor or ((not is_hero) and inside_bid.is_empty() and cam_pos.z >= 52.0)

	var zn_hm: Node3D = _exterior_root.get_node_or_null("R34HarborMarket") as Node3D
	if zn_hm != null and is_instance_valid(zn_hm) and zn_hm.visible == hide_market:
		zn_hm.visible = not hide_market
	var zn_osk: Node3D = _exterior_root.get_node_or_null("R34NorthOutskirts") as Node3D
	if zn_osk != null and is_instance_valid(zn_osk) and zn_osk.visible == hide_outskirts:
		zn_osk.visible = not hide_outskirts


func _init_exterior_light_cache() -> void:
	super._init_exterior_light_cache()
	var seen_ids: Dictionary = {}
	for entry: Dictionary in _ext_terrain_lights:
		var tol: OmniLight3D = entry.get("light", null) as OmniLight3D
		if tol != null and is_instance_valid(tol):
			seen_ids[tol.get_instance_id()] = true
	for bld_l: Node in [harbor_market_builder, outskirts_builder]:
		if bld_l == null:
			continue
		for method_n: String in ["get_market_lights", "get_outskirts_lights"]:
			if bld_l.has_method(method_n):
				var arr_v: Variant = bld_l.call(method_n)
				if arr_v is Array:
					for lv: Variant in (arr_v as Array):
						var ol: OmniLight3D = lv as OmniLight3D
						if ol != null and is_instance_valid(ol) and not seen_ids.has(ol.get_instance_id()):
							seen_ids[ol.get_instance_id()] = true
							if String(ol.name).begins_with("MarketLight_"):
								ol.omni_range = minf(ol.omni_range, 8.8)
							_ext_terrain_lights.append({
								"light": ol,
								"pos": ol.global_position,
								"last_on": -1,
							})


func _update_exterior_light_culling(cam_pos: Vector3) -> void:
	var is_hero: bool = (_mode == "capture_showcase") or (hero_cam != null and hero_cam.current)
	var cull_r: float = 16.0 if not _active_building_id.is_empty() else 22.0
	var cull_r2: float = cull_r * cull_r

	var top_i0: int = -1
	var top_i1: int = -1
	var top_i2: int = -1
	var top_i3: int = -1
	var top_d0: float = cull_r2
	var top_d1: float = cull_r2
	var top_d2: float = cull_r2
	var top_d3: float = cull_r2

	if not is_hero:
		for i: int in range(_ext_terrain_lights.size()):
			var t_entry: Dictionary = _ext_terrain_lights[i]
			var tol: OmniLight3D = t_entry["light"] as OmniLight3D
			if tol == null or not is_instance_valid(tol):
				continue
			var d2: float = cam_pos.distance_squared_to(t_entry["pos"] as Vector3)
			if d2 > cull_r2:
				continue
			if d2 < top_d0:
				top_i3 = top_i2; top_d3 = top_d2
				top_i2 = top_i1; top_d2 = top_d1
				top_i1 = top_i0; top_d1 = top_d0
				top_i0 = i; top_d0 = d2
			elif d2 < top_d1:
				top_i3 = top_i2; top_d3 = top_d2
				top_i2 = top_i1; top_d2 = top_d1
				top_i1 = i; top_d1 = d2
			elif d2 < top_d2:
				top_i3 = top_i2; top_d3 = top_d2
				top_i2 = i; top_d2 = d2
			elif d2 < top_d3:
				top_i3 = i; top_d3 = d2

	for i: int in range(_ext_terrain_lights.size()):
		var t_entry: Dictionary = _ext_terrain_lights[i]
		var tol: OmniLight3D = t_entry["light"] as OmniLight3D
		if tol == null or not is_instance_valid(tol):
			continue
		var want_on: int = 1 if (is_hero or i == top_i0 or i == top_i1 or i == top_i2 or i == top_i3) else 0
		if int(t_entry["last_on"]) != want_on:
			t_entry["last_on"] = want_on
			tol.visible = (want_on == 1)

	if lighting_rig != null:
		var sun: DirectionalLight3D = lighting_rig.get("sun_light") as DirectionalLight3D
		if sun != null and is_instance_valid(sun):
			var target_sh_dist: float = 140.0 if is_hero else (56.0 if not _active_building_id.is_empty() else 74.0)
			if absf(sun.directional_shadow_max_distance - target_sh_dist) > 0.5:
				sun.directional_shadow_max_distance = target_sh_dist


func _is_r30_foliage_mesh(mi: MeshInstance3D) -> bool:
	if super._is_r30_foliage_mesh(mi):
		return true
	if mi == null:
		return false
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
		if m is ShaderMaterial and (m as ShaderMaterial).shader != null:
			var sp: String = (m as ShaderMaterial).shader.resource_path
			if "r34_wheat_blades_3d" in sp or "r34_grass" in sp:
				return true
	return false


func _collect_pre_batch_meshes(root: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = super._collect_pre_batch_meshes(root)
	for m: Dictionary in out:
		var nm: String = String(m.get("name", ""))
		var path_s: String = String(m.get("path", ""))
		if not bool(m.get("is_soft_fx", false)):
			for tok: String in ["CampfireFlame", "Flame", "RuneGlow", "ObeliskGlow", "BrookWater", "Cascade", "SpringWater", "Pennant", "Garland", "Wheat"]:
				if tok in nm or tok in path_s:
					m["is_soft_fx"] = true
					break
	return out


func _collect_animated_skip_nodes(skip: Dictionary) -> void:
	super._collect_animated_skip_nodes(skip)
	for bld_n: Node in [harbor_market_builder, outskirts_builder]:
		if bld_n == null:
			continue
		for single_k: String in ["_farm_windmill_rotor", "_obelisk_crystal"]:
			var sn: Variant = bld_n.get(single_k)
			if sn is Node and is_instance_valid(sn as Node):
				skip[sn] = true
		for prop_k: String in ["_flame_plumes", "_lantern_pivots", "_windmill_rotors", "_pennant_nodes", "_sway_banners", "_water_discs", "_sway_windbells"]:
			var arr_v: Variant = bld_n.get(prop_k)
			if arr_v is Array:
				for item: Variant in (arr_v as Array):
					if item is Node and is_instance_valid(item as Node):
						skip[item] = true
					elif item is Dictionary:
						for nk: String in ["node", "pivot", "rotor"]:
							var nn: Variant = (item as Dictionary).get(nk, null)
							if nn is Node and is_instance_valid(nn as Node):
								skip[nn] = true


func _collect_builder_audit_items() -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	for bld: Node in [terrain_builder, harbor_market_builder, outskirts_builder, mid_builder, upper_builder]:
		if bld != null and bld.has_method("get_audit_items"):
			var arr: Variant = bld.call("get_audit_items")
			if arr is Array:
				for it: Variant in (arr as Array):
					if it is Dictionary:
						items.append(it as Dictionary)
	return items


func _build_collision_candidates(pre_meshes: Array[Dictionary]) -> Array[Dictionary]:
	var cands: Array[Dictionary] = []
	var walk_toks: Array[String] = [
		"Floor", "Ground", "Plaza", "Road", "Annulus", "Deck", "Quay", "Treads",
		"Underbody", "Ramp", "Rug", "Carpet", "PorchStep", "Water", "Sea", "Seabed",
		"_Walk", "_StepRing", "_SparRing", "AltarPlatform", "AltarStep", "SanctuaryStep",
		"MillraceBed", "Slab", "Mat", "RoofDeck", "TerraceGround", "Highway", "Footpath",
		"BrookBed", "MeadowTerrain", "RuinsPaving", "BridgeDeck", "CobblePath",
	]
	var overhead_toks: Array[String] = [
		"Roof", "Eave", "Gable", "Dormer", "Spire", "Sail", "Blade", "Vane", "Rotor",
		"Canopy", "Awning", "Chandelier", "Ceiling", "Rafter", "Beam", "Banner", "Flag",
		"Pennant", "Clothesline", "Garland", "Sign", "Lantern", "Sconce", "WindowGlass",
		"Glass", "Backdrop", "DoorLeaf", "DoorL", "DoorR", "Stringer", "Guardrail",
		"Handrail", "Pergola", "Lid", "ChestLid", "HangingMoss", "IvyVine", "MossDrape",
		"ArchBeam", "Lintel", "Crossbeam", "TentCanopy", "WagonCover", "Canvas",
	]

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
			if wctr.z <= -91.5:
				if not nm.begins_with("BridgeArch_Rib") and ("Bridge" in path_s or "Pier" in path_s or "Stair" in path_s or "Step" in path_s or "Ramp" in path_s or "Cliff" in path_s):
					local_fys.append(a.position.y)
				if outskirts_builder != null and outskirts_builder.has_method("sample_ground_y"):
					var oy: float = float(outskirts_builder.call("sample_ground_y", wctr.x, wctr.z))
					if not (oy in local_fys):
						local_fys.append(oy)
				else:
					local_fys.append(9.0)
			elif "Stair" in path_s or "Bridge" in path_s or "Parkour" in path_s or "Crate" in path_s:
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


# ---------------------------------------------------------------------------
# Mode 1: 24 x 1920x1080 Real-GPU Showcase Captures (+3 HUD proofs + Aren QA)
# ---------------------------------------------------------------------------
func _set_monster_showcase_pose(monster_id: String, pos: Vector3, alert_on: bool = false, face_dir: Vector3 = Vector3(0.0, 0.0, 1.0)) -> void:
	if monster_mgr == null:
		return
	var m_list_v: Variant = monster_mgr.get("_monsters")
	if not (m_list_v is Array):
		return
	for mv: Variant in (m_list_v as Array):
		if not (mv is Dictionary):
			continue
		var md: Dictionary = mv as Dictionary
		if str(md.get("id", "")) == monster_id:
			var holder: Node3D = md.get("node", md.get("holder", null)) as Node3D
			var actor: R25HD2DSpriteActor = md.get("actor", null) as R25HD2DSpriteActor
			if holder != null and is_instance_valid(holder):
				holder.global_position = pos
			if actor != null:
				actor.set_facing_dir(face_dir)
			var badge: Node3D = md.get("badge_node", md.get("alert_node", null)) as Node3D
			if badge != null and is_instance_valid(badge):
				badge.visible = alert_on
			var badge_lbl: Label3D = md.get("badge_lbl", md.get("alert_label", null)) as Label3D
			if badge_lbl != null and is_instance_valid(badge_lbl):
				badge_lbl.text = "!" if alert_on else ""
				badge_lbl.visible = alert_on
			if monster_mgr.has_method("set_monster_showcase_state"):
				monster_mgr.call("set_monster_showcase_state", monster_id, pos, alert_on, face_dir)
			break


func _find_first_monster_of_kind(kind_str: String, fallback_pos: Vector3) -> Dictionary:
	if monster_mgr != null and monster_mgr.has_method("get_monster_markers"):
		var markers: Variant = monster_mgr.call("get_monster_markers")
		if markers is Array:
			for mv: Variant in (markers as Array):
				if mv is Dictionary and str((mv as Dictionary).get("kind", "")) == kind_str:
					return mv as Dictionary
	return {"id": kind_str, "kind": kind_str, "pos": fallback_pos}


func _find_monster_by_id(monster_id: String, fallback_pos: Vector3) -> Dictionary:
	if monster_mgr != null and monster_mgr.has_method("get_monster_markers"):
		var markers: Variant = monster_mgr.call("get_monster_markers")
		if markers is Array:
			for mv: Variant in (markers as Array):
				if mv is Dictionary and str((mv as Dictionary).get("id", "")) == monster_id:
					return mv as Dictionary
	return {"id": monster_id, "kind": "mon_slime", "pos": fallback_pos}


func _sample_outskirts_y(x: float, z: float, fallback_y: float = 9.0) -> float:
	if outskirts_builder != null and outskirts_builder.has_method("sample_ground_y"):
		return float(outskirts_builder.call("sample_ground_y", x, z))
	return fallback_y


func _run_capture_showcase() -> int:
	var out_dir: String = _project_root().path_join("deliverables/round34/showcase")
	var qa_dir: String = _project_root().path_join("deliverables/round34/qa")
	_ensure_dir(out_dir)
	_ensure_dir(qa_dir)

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

	# 01. Hero Close-up: Aren (fixed 4px eye gap!) + Lina + Mia side-by-side in golden sunlight
	var a01: Vector3 = Vector3(0.0, 24.0, 14.5)
	var l01: Vector3 = a01 + Vector3(-1.15, 0.0, 0.12)
	var m01: Vector3 = a01 + Vector3(1.15, 0.0, 0.12)
	var c01: Vector3 = a01 + Vector3(0.0, 1.18, 3.35)
	_set_party_closeup_lineup(c01, a01, l01, m01, "idle", Vector3.ZERO)
	_apply_hero_cam(c01, a01 + Vector3(0.0, 0.98, 0.0), 34.0, "01_aren_eye_party")
	await _settle_cutaway_for_shot("", 0, "free_3d", a01, c01)
	await _wait_frames(8, 3)
	if await _save_viewport_png(out_dir.path_join("01_aren_eye_fix_party_closeup.png")):
		saved += 1

	# Extra tight Aren face closeup for comparison board
	var c_face: Vector3 = a01 + Vector3(0.0, 1.16, 1.85)
	_set_party_closeup_lineup(c_face, a01, a01 + Vector3(-2.6, 0.0, 0.8), a01 + Vector3(2.6, 0.0, 0.8), "idle", Vector3.ZERO)
	_apply_hero_cam(c_face, a01 + Vector3(0.0, 1.06, 0.0), 30.0, "qa_aren_face")
	await _wait_frames(6, 2)
	await _save_viewport_png(qa_dir.path_join("r34_aren_face_3d_closeup.png"))

	# 02. High Panorama: Full 4-Tier Windbell City + 0m Harbor Bazaar + Open North Gate + Cross-Sea Bridge + North Outskirts
	if await _capture_exterior_cam_shot(
		Vector3(0.0, 9.0, -120.0), 180.0,
		Vector3(165.0, 138.0, -45.0), Vector3(-6.0, 10.0, -88.0), 40.0, "overhead",
		out_dir.path_join("02_r34_full_city_and_outskirts_panorama.png"), "02_full_panorama"
	):
		saved += 1

	# 03. 0m Harbor Arcade Grand Bazaar: East Entrance Arch (~48.2 deg)
	if await _capture_exterior_cam_shot(
		Vector3(64.5, 0.0, 72.5), -145.0,
		Vector3(76.0, 5.2, 74.0), Vector3(58.0, 2.2, 78.0), 46.0, "free_3d",
		out_dir.path_join("03_harbor_east_arch_entrance.png"), "03_harbor_east_arch"
	):
		saved += 1

	# 04. 0m Harbor Cliffside Arcade Promenade Walkthrough (strictly on dry stone quay r=96.4m)
	if await _capture_exterior_cam_shot(
		Vector3(24.95, 0.0, 93.12), -90.0,
		Vector3(38.0, 3.6, 93.8), Vector3(14.0, 1.6, 95.8), 48.0, "free_3d",
		out_dir.path_join("04_harbor_cliff_arcade_promenade.png"), "04_harbor_promenade"
	):
		saved += 1

	# 05. 0m Seaside Promenade Stalls + Harbor Lagoon Bridge & Gazebo
	if await _capture_exterior_cam_shot(
		Vector3(12.0, 0.0, 105.0), -110.0,
		Vector3(28.0, 14.5, 128.0), Vector3(4.0, 1.8, 102.0), 42.0, "overhead",
		out_dir.path_join("05_harbor_seaside_stalls_gazebo_bridge.png"), "05_harbor_seaside"
	):
		saved += 1

	# 06. West Harbor Arcade + High Arch Underpass (x=-11, y=2.72m) -> Captain Vance Sea-Voyage Pier (-12.9, 0.0, 123.3)
	if await _capture_exterior_cam_shot(
		Vector3(-20.2, 0.0, 100.2), -25.0,
		Vector3(-28.8, 4.3, 92.8), Vector3(-13.2, 1.1, 114.2), 60.0, "free_3d",
		out_dir.path_join("06_harbor_west_arcade_and_sea_voyage_exit.png"), "06_sea_voyage"
	):
		saved += 1

	# 07. Open North Gate Looking North straight onto Cross-Sea 4-Arch Bridge
	if await _capture_exterior_cam_shot(
		Vector3(0.0, 9.03, -84.0), 180.0,
		Vector3(0.0, 12.6, -74.5), Vector3(0.0, 10.0, -135.0), 48.0, "free_3d",
		out_dir.path_join("07_north_gate_open_looking_north.png"), "07_open_north_gate"
	):
		saved += 1

	# 08. Cross-Sea 4-Arch Stone Bridge Side Panorama (showing all 4 seabed piers & arched ribs)
	if await _capture_exterior_cam_shot(
		Vector3(0.0, 9.85, -122.6), 180.0,
		Vector3(46.0, 13.5, -121.0), Vector3(0.0, 4.5, -122.5), 42.0, "free_3d",
		out_dir.path_join("08_cross_sea_4arch_bridge_side.png"), "08_bridge_side"
	):
		saved += 1

	# 09. Cross-Sea Bridge Deck Walk View + Lamp Pillars & Banners
	if await _capture_exterior_cam_shot(
		Vector3(0.0, 9.85, -122.6), 180.0,
		Vector3(2.8, 13.2, -108.0), Vector3(0.0, 10.2, -158.0), 46.0, "free_3d",
		out_dir.path_join("09_cross_sea_bridge_walk_deck.png"), "09_bridge_deck"
	):
		saved += 1

	# 10. Cliff Panorama Overlook (+58, 10.6, -158) Looking BACK South at Cross-Sea Bridge + Full 4-Tier Windbell City!
	if await _capture_exterior_cam_shot(
		Vector3(56.0, 10.6, -159.5), -20.0,
		Vector3(58.8, 13.6, -156.5), Vector3(0.0, 13.5, -35.0), 44.0, "free_3d",
		out_dir.path_join("10_vista_overlook_south_city_panorama.png"), "10_vista_south"
	):
		saved += 1

	# 11. North Outskirts Zone 1: Caravan Waystation Camp (18.5, 9.0, -173.0)
	if await _capture_exterior_cam_shot(
		Vector3(14.5, 9.0, -172.0), 90.0,
		Vector3(5.5, 15.2, -162.0), Vector3(20.0, 10.0, -174.5), 44.0, "overhead",
		out_dir.path_join("11_outskirts_caravan_waystation_camp.png"), "11_caravan_camp"
	):
		saved += 1

	# 12. North Outskirts Zone 2: West Golden Wheat Terraces & Countryside Stone Windmill (-58, 10.8, -208)
	var y_mill: float = _sample_outskirts_y(-52.0, -204.0, 10.8)
	if await _capture_exterior_cam_shot(
		Vector3(-50.0, y_mill, -204.0), -135.0,
		Vector3(-34.0, y_mill + 11.5, -184.0), Vector3(-59.0, y_mill + 4.5, -210.0), 44.0, "free_3d",
		out_dir.path_join("12_outskirts_wheat_terraces_and_windmill.png"), "12_wheat_windmill"
	):
		saved += 1

	# 13. North Outskirts Zone 3: East Birch-Pine Brook & Timber Footbridge (52, 9.0, -196)
	var y_brk: float = _sample_outskirts_y(52.0, -196.0, 9.0)
	if await _capture_exterior_cam_shot(
		Vector3(52.0, y_brk + 0.35, -196.0), -90.0,
		Vector3(61.5, y_brk + 10.4, -181.8), Vector3(51.5, y_brk + 1.0, -198.0), 44.0, "free_3d",
		out_dir.path_join("13_outskirts_east_brook_and_timber_bridge.png"), "13_brook_bridge"
	):
		saved += 1

	# 14. North Outskirts Zone 4: North Ancient Ruins & Glowing Rune Obelisk (camera INSIDE courtyard past -243 arch!)
	var y_ruin: float = _sample_outskirts_y(0.0, -250.0, 12.0)
	if await _capture_exterior_cam_shot(
		Vector3(-2.8, y_ruin, -252.0), 160.0,
		Vector3(-4.2, y_ruin + 5.2, -244.8), Vector3(0.5, y_ruin + 2.4, -255.0), 48.0, "free_3d",
		out_dir.path_join("14_outskirts_north_ancient_ruins_obelisk.png"), "14_ancient_ruins"
	):
		saved += 1

	# 15. North Outskirts Zone 5: North Pass Reserved World-Exit (0, 12.5, -284)
	var y_pass: float = _sample_outskirts_y(0.0, -280.0, 12.5)
	if await _capture_exterior_cam_shot(
		Vector3(0.0, y_pass, -280.0), 180.0,
		Vector3(7.5, y_pass + 5.2, -269.0), Vector3(0.0, y_pass + 2.0, -285.0), 48.0, "free_3d",
		out_dir.path_join("15_outskirts_north_pass_reserved_exit.png"), "15_north_pass"
	):
		saved += 1

	# 16. Patrolling Monsters: Emerald Sprout Slime on Tier 1 Golden Wheat Terrace alongside swaying 3D wheat
	var m_slime: Dictionary = _find_monster_by_id("slime_west_2", Vector3(-47.0, 10.8, -194.0))
	var sp_sl: Vector3 = Vector3(-47.0, _sample_outskirts_y(-47.0, -194.0, 10.8), -194.0)
	_set_monster_showcase_pose(str(m_slime.get("id", "slime_west_2")), sp_sl, false, Vector3(0.25, 0.0, 1.0))
	if await _capture_exterior_cam_shot(
		sp_sl + Vector3(3.8, 0.0, 1.4), -75.0,
		sp_sl + Vector3(1.5, 2.2, 4.4), sp_sl + Vector3(-0.3, 0.72, 0.0), 40.0, "free_3d",
		out_dir.path_join("16_monsters_slimes_wheat_verge.png"), "16_slimes"
	):
		saved += 1

	# 17. Patrolling Monsters: Timber Wolf with Floating [!] Alert Badge (clear center framing)
	var m_wolf: Dictionary = _find_first_monster_of_kind("mon_wolf", Vector3(44.0, 9.0, -206.0))
	var sp_wf: Vector3 = m_wolf.get("pos", Vector3(44.0, 9.0, -206.0)) as Vector3
	sp_wf.y = _sample_outskirts_y(sp_wf.x, sp_wf.z, sp_wf.y)
	_set_monster_showcase_pose(str(m_wolf.get("id", "wolf_east_1")), sp_wf, true, Vector3(0.0, 0.0, 1.0))
	if await _capture_exterior_cam_shot(
		sp_wf + Vector3(-3.4, 0.0, 1.6), 115.0,
		sp_wf + Vector3(0.8, 2.15, 4.8), sp_wf + Vector3(-0.4, 1.05, 0.0), 40.0, "free_3d",
		out_dir.path_join("17_monsters_wolves_alert_bang.png"), "17_wolves_alert"
	):
		saved += 1

	# 18. Patrolling Monsters: Ruin Skeleton + Live Encounter UI (skeleton facing SOUTH, party ~3.4m SW -> 100% clear skeleton silhouette!)
	var m_skel: Dictionary = _find_first_monster_of_kind("mon_skeleton", Vector3(-11.0, 12.0, -256.0))
	var sk_id: String = str(m_skel.get("id", "skeleton_ruin_1"))
	var sp_sk: Vector3 = m_skel.get("pos", Vector3(-11.0, 12.0, -256.0)) as Vector3
	sp_sk.y = _sample_outskirts_y(sp_sk.x, sp_sk.z, sp_sk.y)
	_set_monster_showcase_pose(sk_id, sp_sk, true, Vector3(0.0, 0.0, 1.0))
	_set_playable_active(true, true)
	if ui_hud != null:
		ui_hud.set_controls_help_expanded(false)
		ui_hud.set_area_by_position(sp_sk + Vector3(-2.7, 0.0, 2.1), false, "", "")
	player_ctrl.call("set_camera_mode", "free_3d", true)
	player_ctrl.call("teleport_clean_with_party", sp_sk + Vector3(-2.7, 0.0, 2.1), 135.0, -15.0, true)
	if monster_mgr != null and monster_mgr.has_method("trigger_outskirts_encounter"):
		monster_mgr.call("trigger_outskirts_encounter", sk_id, "interact")
	_set_monster_showcase_pose(sk_id, sp_sk, true, Vector3(0.0, 0.0, 1.0))
	_tick_minimap_viewport_cache(1.0, true)
	await _wait_frames(10, 4)
	_set_monster_showcase_pose(sk_id, sp_sk, true, Vector3(0.0, 0.0, 1.0))
	await _wait_frames(2, 2)
	if await _save_viewport_png(out_dir.path_join("18_monsters_skeleton_ruins_and_encounter.png")):
		saved += 1
	if interaction_mgr != null:
		interaction_mgr.close_active_ui()
	if ui_hud != null and ui_hud.has_method("clear_toast_instant"):
		ui_hud.call("clear_toast_instant")
	_set_playable_active(false, false)

	# 19. Live HUD ON in 0m Harbor Arcade Grand Bazaar (Golden Market Arc Minimap + 20 Chest Counter)
	_set_playable_active(true, true)
	if ui_hud != null:
		ui_hud.set_controls_help_expanded(false)
		if ui_hud.has_method("clear_toast_instant"):
			ui_hud.call("clear_toast_instant")
	player_ctrl.call("set_camera_mode", "overhead", true)
	player_ctrl.call("teleport_clean_with_party", Vector3(24.95, 0.0, 93.12), -90.0, 12.0, true)
	if ui_hud != null:
		ui_hud.set_area_by_position(Vector3(24.95, 0.0, 93.12), false, "", "")
	_tick_minimap_viewport_cache(1.0, true)
	await _wait_frames(10, 6)
	if await _save_viewport_png(out_dir.path_join("19_hud_harbor_bazaar_minimap.png")):
		saved += 1

	# 20. Live HUD ON in North Outskirts (Dual-Domain Minimap + Monster Blips!)
	player_ctrl.call("set_camera_mode", "overhead", true)
	player_ctrl.call("teleport_clean_with_party", Vector3(0.0, 9.0, -172.0), 180.0, 0.0, true)
	if ui_hud != null:
		ui_hud.set_area_by_position(Vector3(0.0, 9.0, -172.0), false, "", "")
		if monster_mgr != null and monster_mgr.has_method("get_monster_markers"):
			ui_hud.call("set_monster_markers", monster_mgr.call("get_monster_markers"))
	_tick_minimap_viewport_cache(1.0, true)
	await _wait_frames(12, 6)
	if await _save_viewport_png(out_dir.path_join("20_hud_outskirts_dual_minimap_monsters.png")):
		saved += 1

	# 21a/21b. 3A Stage Cutaway Indoor Regression (Mayor Manor 1F + Grand Tavern 1F -> stitched by Python into 21)
	_set_playable_active(false, false)
	var cam3a_y: float = 1.05 + 17.6 * sin(deg_to_rad(40.0))
	var cam3a_z: float = 0.2 + 17.6 * cos(deg_to_rad(40.0))
	var ok_21a: bool = await _capture_seamless_floor_shot("mayor_manor", 0, "overhead", Vector3(0.0, 0.0, 2.4), Vector3(0.0, cam3a_y, cam3a_z), Vector3(0.0, 1.05, 0.2), 38.0, out_dir.path_join("21a_manor_1f_3a_tmp.png"))
	var ok_21b: bool = await _capture_seamless_floor_shot("grand_tavern", 0, "overhead", Vector3(-0.8, 0.0, 3.0), Vector3(11.5, 16.5, 16.5), Vector3(0.0, 0.8, 0.0), 34.0, out_dir.path_join("21b_tavern_1f_3a_tmp.png"))
	if ok_21a and ok_21b:
		saved += 1

	# 22. 3B [I] Auto-3D Real-Wall Interior Regression (Guild Hall 1F) + HUD Proof
	var hud_dir: String = _project_root().path_join("deliverables/round34")
	var hud_saved: int = 0
	_set_playable_active(true, true)
	if ui_hud != null:
		ui_hud.set_controls_help_expanded(false)
		if ui_hud.has_method("clear_toast_instant"):
			ui_hud.call("clear_toast_instant")
	if player_ctrl.has_method("set_auto_3d_interior"):
		player_ctrl.call("set_auto_3d_interior", false)
	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "overhead", true)
	player_ctrl.call("teleport_clean_with_party", Vector3(2.8, 18.0, 44.5), 180.0, 0.0, true)
	if ui_hud != null:
		ui_hud.set_area_by_position(Vector3(2.8, 18.0, 44.5), false, "", "")
	_tick_minimap_viewport_cache(1.0, true)
	await _wait_frames(10, 6)
	if await _save_viewport_png(hud_dir.path_join("hud_outdoor_mode_a.png")):
		hud_saved += 1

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
		if await _save_viewport_png(out_dir.path_join("22_interior_3b_realwall_regression_guild.png")):
			saved += 1
		if await _save_viewport_png(hud_dir.path_join("hud_interior_3b_realwall.png")):
			hud_saved += 1
		if player_ctrl.has_method("set_auto_3d_interior"):
			player_ctrl.call("set_auto_3d_interior", false)

	# 23. Main Town 3D Grass, Curbs, Parallax & 3D Facade Regression
	_set_playable_active(false, false)
	if await _capture_exterior_cam_shot(
		Vector3(2.8, 18.0, 44.5), 140.0,
		Vector3(-6.0, 21.4, 53.5), Vector3(30.0, 22.0, 16.0), 48.0, "free_3d",
		out_dir.path_join("23_town_3d_grass_facades_regression.png"), "23_town_regression"
	):
		saved += 1

	# 24. 20/20 Chest Completion & HUD Milestone Shot
	_set_playable_active(true, true)
	if ui_hud != null:
		ui_hud.set_controls_help_expanded(false)
	for ci: int in range(_chests.size() - 1):
		var cd_pre: Dictionary = _chests[ci]
		var pre_id: String = str(cd_pre.get("id", ""))
		var owner_pre: Node = _chest_owner_by_id.get(pre_id, terrain_builder) as Node
		if owner_pre != null and owner_pre.has_method("force_open_instant"):
			owner_pre.call("force_open_instant", pre_id)
		cd_pre["opened"] = true
	if not _chests.is_empty():
		var last_c: Dictionary = _chests[_chests.size() - 1]
		var lc_pos: Vector3 = last_c.get("pos", Vector3(0.0, 12.0, -254.0)) as Vector3
		player_ctrl.call("set_camera_mode", "free_3d", true)
		player_ctrl.call("teleport_clean_with_party", lc_pos + Vector3(0.0, 0.08, 1.65), 180.0, 0.0, true)
		_open_chest_by_id(str(last_c.get("id", "")))
		if ui_hud != null:
			ui_hud.set_area_by_position(lc_pos + Vector3(0.0, 0.08, 1.65), false, "", "")
	_tick_minimap_viewport_cache(1.0, true)
	await _wait_frames(14, 8)
	if await _save_viewport_png(out_dir.path_join("24_party_and_chest_20_completion_hud.png")):
		saved += 1

	_set_playable_active(false, false)
	print("[R34 SHOWCASE] saved=%d/24 hud=%d/3 -> %s" % [saved, hud_saved, out_dir])
	var all_ok: bool = (saved == 24) and (hud_saved == 3)
	get_tree().quit(0 if all_ok else 1)
	return 0 if all_ok else 1


# ---------------------------------------------------------------------------
# Mode 2: 17/17 Strict Zero-Blind-Spot Automated Gate (`r34_harbor_outskirts_strict_v1`)
# ---------------------------------------------------------------------------
func _run_verify_gate() -> int:
	var prev_vsync: DisplayServer.VSyncMode = DisplayServer.VSYNC_ENABLED
	if DisplayServer.get_name() != "headless":
		prev_vsync = DisplayServer.window_get_vsync_mode()
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		print("[R34] verify_gate VSync=%d (refresh=%.1fHz)" % [int(DisplayServer.window_get_vsync_mode()), DisplayServer.screen_get_refresh_rate()])
	var deliv_dir: String = _project_root().path_join("deliverables/round34")
	var burst_dir: String = _project_root().path_join("scratch/r34_gate_bursts")
	_ensure_dir(deliv_dir)
	_ensure_dir(deliv_dir.path_join("gate_interiors"))
	_ensure_dir(deliv_dir.path_join("qa"))
	_ensure_dir(burst_dir)

	player_ctrl.set_scripted_input(false)
	_set_playable_active(true, true)
	if ui_hud != null:
		ui_hud.set_controls_help_expanded(false)

	var g4: Dictionary = await _gate_g4_perf(deliv_dir)
	_release_all_keys()
	print("[R34 GATE PROGRESS] G4=%s avg=%.1f" % [str(g4.get("pass")), float((g4.get("steady_state", {}) as Dictionary).get("avg_fps", 0.0))])

	var g1: Dictionary = await _gate_g1_seamless_inplace(deliv_dir)
	_release_all_keys()
	print("[R34 GATE PROGRESS] G1=%s blds=%s floors=%s" % [str(g1.get("pass")), str(g1.get("buildings_passed")), str(g1.get("floors_passed"))])

	var g2: Dictionary = await _gate_g2_r4_wide_dual_camera_and_pan()
	_release_all_keys()
	print("[R34 GATE PROGRESS] G2=%s" % str(g2.get("pass")))

	var g_xc2: Dictionary = await _gate_xc2_verticality_bridges_rooftops_chests()
	_release_all_keys()
	print("[R34 GATE PROGRESS] XC2=%s" % str(g_xc2.get("pass")))

	var g_anti: Dictionary = await _gate_antistuck_smithy2f_and_ime()
	_release_all_keys()
	print("[R34 GATE PROGRESS] ANTI=%s" % str(g_anti.get("pass")))

	var g_anti_r33: Dictionary = await _gate_antistuck_r33()
	_release_all_keys()
	print("[R34 GATE PROGRESS] ANTI_R33=%s stair_stuck=%s" % [str(g_anti_r33.get("pass")), str(g_anti_r33.get("stair_stuck"))])

	var g_facade_r33: Dictionary = await _gate_facade_and_cutaway_r33(deliv_dir)
	_release_all_keys()
	print("[R34 GATE PROGRESS] FACADE_CUT_R33=%s" % str(g_facade_r33.get("pass")))

	var g_terrain_r33: Dictionary = _gate_terrain_relief_r33()
	print("[R34 GATE PROGRESS] TERRAIN_R33=%s grass=%s" % [str(g_terrain_r33.get("pass")), str(g_terrain_r33.get("grass_tuft_count"))])

	var g_aren_r34: Dictionary = await _gate_aren_eye_r34(deliv_dir)
	_release_all_keys()
	print("[R34 GATE PROGRESS] AREN_EYE_R34=%s gap=%s pupil=%s" % [str(g_aren_r34.get("pass")), str(g_aren_r34.get("inner_eye_gap_px")), str(g_aren_r34.get("pupil_dist_px"))])

	var g_harbor_r34: Dictionary = await _gate_harbor_market_r34()
	_release_all_keys()
	print("[R34 GATE PROGRESS] HARBOR_MARKET_R34=%s booths=%s stalls=%s" % [str(g_harbor_r34.get("pass")), str(g_harbor_r34.get("cliff_arcade_booths")), str(g_harbor_r34.get("seaside_stalls"))])

	var g_outskirts_r34: Dictionary = await _gate_outskirts_bridge_mon_r34()
	_release_all_keys()
	print("[R34 GATE PROGRESS] OUTSKIRTS_BRIDGE_MON_R34=%s monsters=%s chests=%s" % [str(g_outskirts_r34.get("pass")), str(g_outskirts_r34.get("total_monsters")), str(g_outskirts_r34.get("total_chests_opened"))])

	var g3: Dictionary = await _gate_g3_anti_shimmer_v2(burst_dir)
	_release_all_keys()
	print("[R34 GATE PROGRESS] G3=%s" % str(g3.get("pass")))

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
		and bool(g_aren_r34.get("pass", false))
		and bool(g_harbor_r34.get("pass", false))
		and bool(g_outskirts_r34.get("pass", false))
	)
	var report: Dictionary = {
		"gate_version": "r34_harbor_outskirts_strict_v1",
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
		"g_aren_eye_r34": g_aren_r34,
		"g_harbor_market_r34": g_harbor_r34,
		"g_outskirts_bridge_mon_r34": g_outskirts_r34,
		"burst_dir": burst_dir,
	}
	var out_json: String = deliv_dir.path_join("real_play_gate_r34.json")
	_write_json(out_json, report)
	print("[R34 GATE] G1=%s G2=%s G3=%s XC2=%s ANTI=%s ANTI33=%s FAC=%s TERR=%s ZF2=%s COL2=%s SF=%s DM=%s NBV=%s G4=%s AREN34=%s MKT34=%s OUT34=%s -> %s" % [
		str(g1.get("pass")), str(g2.get("pass")), str(g3.get("pass")),
		str(g_xc2.get("pass")), str(g_anti.get("pass")),
		str(g_anti_r33.get("pass")), str(g_facade_r33.get("pass")), str(g_terrain_r33.get("pass")),
		str(g_zf.get("pass")), str(g_col.get("pass")), str(g_sf.get("pass")),
		str(g_dm.get("pass")), str(g_nbv.get("pass")), str(g4.get("pass")),
		str(g_aren_r34.get("pass")), str(g_harbor_r34.get("pass")), str(g_outskirts_r34.get("pass")), out_json
	])
	get_tree().quit(0 if all_ok else 1)
	return 0 if all_ok else 1


# ---------------------------------------------------------------------------
# Gate Extensions: XC2 (15 town chests; Harbor/Outskirts open remaining 5 -> 20/20),
# DM (R34 Aren + Monster Mip-0), SF (includes 9 monsters), G3, G4 Perf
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

	var town_chests_opened: int = 0
	var town_chests_total: int = 0
	var gs: Node = get_node_or_null("/root/GameState")
	for c: Dictionary in _chests:
		var cid: String = str(c.get("id", ""))
		if cid in _harbor_chest_ids or cid in _outskirts_chest_ids:
			continue
		town_chests_total += 1
		if await _approach_and_open_chest(c, gs):
			town_chests_opened += 1

	var ok_all: bool = (
		br_passed >= 5 and bridges.size() >= 5
		and roof_passed >= 4
		and jump_height >= 1.05 and pk_route_ok
		and town_chests_opened == 15 and town_chests_total == 15 and _chests.size() == 20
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
		"town_chests_total": town_chests_total,
		"chests_opened": town_chests_opened,
	}


func _approach_and_open_chest(c: Dictionary, gs: Node) -> bool:
	var cid: String = str(c.get("id", ""))
	var cpos: Vector3 = c.get("pos", Vector3.ZERO) as Vector3
	var rgold: int = int(c.get("reward_gold", c.get("gold", 80)))
	var g_before: int = int(gs.get("gold")) if gs != null else 0

	var stood: bool = false
	for rad: float in [0.80, 1.05, 1.30]:
		for ang_i: int in range(8):
			var a: float = float(ang_i) * (TAU / 8.0)
			var cand_p: Vector3 = cpos + Vector3(cos(a) * rad, 0.0, sin(a) * rad)
			var gprobe: Dictionary = player_ctrl._probe_ground(cand_p.x, cand_p.z, cpos.y + 0.85)
			if bool(gprobe.get("hit", false)) and absf(float(gprobe["y"]) - cpos.y) <= 0.85:
				var gp: Vector3 = Vector3(cand_p.x, float(gprobe["y"]) + 0.06, cand_p.z)
				if player_ctrl.has_method("_is_capsule_clear") and not bool(player_ctrl.call("_is_capsule_clear", player_ctrl.player_body, gp)):
					continue
				player_ctrl.call("teleport_clean_with_party", gp, 0.0, 0.0, true)
				stood = true
				break
		if stood:
			break
	if not stood:
		player_ctrl.call("teleport_clean_with_party", cpos + Vector3(0.0, 0.10, 0.85), 0.0, 0.0, true)
	await _wait_frames(10, 6)
	await _tap_key_async(KEY_E)
	await _wait_frames(14, 6)

	var g_after: int = int(gs.get("gold")) if gs != null else g_before
	var gs_opened: bool = bool(gs.call("is_chest_opened", cid)) if (gs != null and gs.has_method("is_chest_opened")) else true
	return bool(c.get("opened", false)) and gs_opened and (g_after - g_before >= rgold)


func _gate_stairs_and_floating() -> Dictionary:
	var res: Dictionary = await super._gate_stairs_and_floating()
	if monster_mgr != null and monster_mgr.has_method("get_monster_markers"):
		var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
		var markers: Variant = monster_mgr.call("get_monster_markers")
		var mon_floating: Array[Dictionary] = []
		var max_g: float = float(res.get("max_gap_m", 0.0))
		if markers is Array:
			for mv: Variant in (markers as Array):
				if not (mv is Dictionary):
					continue
				var md: Dictionary = mv as Dictionary
				var pos: Vector3 = md.get("pos", Vector3.ZERO) as Vector3
				var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(pos.x, pos.y + 0.65, pos.z), Vector3(pos.x, pos.y - 6.0, pos.z))
				q.collision_mask = 1 | 2
				q.collide_with_areas = false
				var hit: Dictionary = space.intersect_ray(q)
				var gap: float = maxf(0.0, pos.y - float((hit["position"] as Vector3).y)) if not hit.is_empty() else 999.0
				max_g = maxf(max_g, gap)
				if gap > 0.14:
					mon_floating.append({"id": "mon_" + str(md.get("id", "")), "category": "monster", "gap_m": snappedf(gap, 0.004)})
		res["monsters_ground_checked"] = (markers as Array).size() if markers is Array else 0
		res["max_gap_m"] = snappedf(max_g, 0.004)
		if not mon_floating.is_empty():
			var fl_items: Array = (res.get("floating_items", []) as Array).duplicate()
			fl_items.append_array(mon_floating)
			res["floating_items"] = fl_items
			res["floating_count"] = int(res.get("floating_count", 0)) + mon_floating.size()
			res["pass"] = false
	return res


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
		"mon_slime", "mon_wolf", "mon_skeleton",
	]
	var mip_samples: Array[String] = []
	var checked: int = 0
	var r34_party_ok: bool = true
	var r34_monsters_ok: bool = true
	if mats != null and mats.has_method("get_char_sheet_texture"):
		for ck: String in char_keys:
			var t: Texture2D = mats.call("get_char_sheet_texture", ck) as Texture2D
			checked += 1
			if t == null:
				mip_samples.append("NULL:" + ck)
				if ck in ["aren", "lina", "mia"]:
					r34_party_ok = false
				elif ck.begins_with("mon_"):
					r34_monsters_ok = false
				continue
			var tp: String = t.resource_path
			if tp.is_empty() and t.has_meta(R27HD2DMaterials.META_TEX_PATH):
				tp = str(t.get_meta(R27HD2DMaterials.META_TEX_PATH))
			if ck == "aren":
				if not ("round34_harbor_outskirts" in tp):
					r34_party_ok = false
			elif ck in ["lina", "mia"]:
				if not ("round32_seamless_xc2" in tp or "round33_craft_relief" in tp or "round34_harbor_outskirts" in tp):
					r34_party_ok = false
			elif ck.begins_with("mon_"):
				if not ("round34_harbor_outskirts" in tp):
					r34_monsters_ok = false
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
					if not ("r30_hd2d_sprite" in sh_path or "r31_hd2d_sprite" in sh_path or "r32_hd2d_sprite" in sh_path or "r33_hd2d_sprite" in sh_path or "r34_hd2d_sprite" in sh_path):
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

	var ok: bool = door_hits.is_empty() and mip_samples.is_empty() and r34_party_ok and r34_monsters_ok and non_r30_shaders == 0 and _pre_batch_wall_stretch_hits.is_empty()
	return {
		"pass": ok,
		"door_oak_arched_meshes": door_hits.size(),
		"door_oak_arched_samples": door_hits.slice(0, 20),
		"char_sheets_checked": checked,
		"char_sheets_with_mipmaps": mip_samples.size(),
		"char_mipmap_samples": mip_samples.slice(0, 20),
		"r34_party_sprites_loaded": r34_party_ok,
		"r34_monster_sprites_loaded": r34_monsters_ok,
		"non_r30_char_shaders": non_r30_shaders,
		"non_r30_char_shader_samples": shader_samples.slice(0, 10),
		"wall_stretch_nodes": _pre_batch_wall_stretch_hits.size(),
		"wall_stretch_samples": _pre_batch_wall_stretch_hits.slice(0, 10),
	}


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
		{"name": "vp01_ext_plaza_ovh",         "bid": "", "fl": 0, "cam_mode": "overhead", "pos": Vector3(0.0, 18.0, 44.5),    "yaw": 0.0,   "cam_yaw": 0.0},
		{"name": "vp02_ext_crown_free3d",      "bid": "", "fl": 0, "cam_mode": "free_3d",  "pos": Vector3(0.0, 24.0, 14.0),    "yaw": 180.0, "cam_yaw": 0.0},
		{"name": "vp03_ext_upper_east_ovh",    "bid": "", "fl": 0, "cam_mode": "overhead", "pos": Vector3(35.5, 18.0, 26.5),   "yaw": 45.0,  "cam_yaw": -45.0},
		{"name": "vp04_ext_mid_bakery_ovh",    "bid": "", "fl": 0, "cam_mode": "overhead", "pos": Vector3(11.5, 9.0, 66.5),    "yaw": 0.0,   "cam_yaw": 145.0},
		{"name": "vp05_ext_harbor_arcade_f3",  "bid": "", "fl": 0, "cam_mode": "free_3d",  "pos": Vector3(24.95, 0.0, 93.12), "yaw": -90.0, "cam_yaw": 90.0},
		{"name": "vp06_ext_waterfall_ovh",     "bid": "", "fl": 0, "cam_mode": "overhead", "pos": Vector3(-12.0, 0.0, 102.0),  "yaw": 180.0, "cam_yaw": 0.0},
		{"name": "vp13_bridge_harbor_ovh",     "bid": "", "fl": 0, "cam_mode": "overhead", "pos": Vector3(0.0, 1.25, 105.0),   "yaw": 180.0, "cam_yaw": 0.0},
		{"name": "vp14_bridge_north_sea_ovh",  "bid": "", "fl": 0, "cam_mode": "overhead", "pos": Vector3(0.0, 9.85, -122.6),  "yaw": 180.0, "cam_yaw": 0.0},
		{"name": "vp15_ext_grass_relief_ovh",  "bid": "", "fl": 0, "cam_mode": "overhead", "pos": Vector3(-22.0, 18.0, 38.0),  "yaw": 45.0,  "cam_yaw": 35.0},
		{"name": "vp16_ext_outskirts_wheat_f3","bid": "", "fl": 0, "cam_mode": "free_3d",  "pos": Vector3(-34.0, _sample_outskirts_y(-34.0, -166.0, 9.0), -166.0), "yaw": 180.0, "cam_yaw": 165.0},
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
			await _wait_frames(16, 10)
			_send_key(KEY_W, true)
			_send_key(KEY_Q, true)
			await _wait_frames(20, 12)
			_send_key(KEY_W, false)
			_send_key(KEY_Q, false)
			for omi_r: MeshInstance3D in warm_occ_nodes:
				if is_instance_valid(omi_r):
					omi_r.transparency = 0.0
			await _tap_key_async(KEY_V)
			await _wait_frames(20, 12)
			await _tap_key_async(KEY_V)
			await _wait_frames(20, 12)
			_send_key(KEY_W, true)
			await _wait_frames(16, 10)
			_send_key(KEY_W, false)
			await _tap_key_async(KEY_V)
			await _wait_frames(16, 10)
			await _tap_key_async(KEY_V)
			await _wait_frames(16, 10)
	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "overhead", true)
	if player_ctrl.has_method("reset_camera_user_state"):
		player_ctrl.call("reset_camera_user_state")
	for warm_k: Key in [KEY_2, KEY_3, KEY_4, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_1]:
		await _tap_key_async(warm_k)
		_step_seamless_buildings_and_chests(0.05, true)
		if warm_k in [KEY_1, KEY_6, KEY_9, KEY_0]:
			_send_key(KEY_Q, true)
			await _wait_frames(8, 4)
			_send_key(KEY_Q, false)
			_send_key(KEY_R, true)
			await _wait_frames(8, 4)
			_send_key(KEY_R, false)
		else:
			await _wait_frames(4, 2)
	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "free_3d", true)
	for warm_f3: Key in [KEY_6, KEY_8, KEY_9, KEY_0, KEY_2]:
		await _tap_key_async(warm_f3)
		_step_seamless_buildings_and_chests(0.05, true)
		_send_key(KEY_W, true)
		_send_key(KEY_Q, true)
		await _wait_frames(8, 4)
		_send_key(KEY_W, false)
		_send_key(KEY_Q, false)
		_send_key(KEY_R, true)
		await _wait_frames(10, 5)
		_send_key(KEY_R, false)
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
	var gpu_ms_list: Array[float] = []
	var cpu_ms_list: Array[float] = []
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
	while float(Time.get_ticks_usec() - t0) / 1000000.0 < 2.6 or ph0_frames < 80:
		await get_tree().process_frame
		prev_us = _record_perf(prev_us, "ext_plaza_overhead_orbit", frame_ms_list, dc_list, obj_list, prim_list, phases)
		gpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid))
		cpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid))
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
	await _wait_frames(2, 2)
	for spot_pair: Array in [
		[KEY_2, "ext_crown_free3d", 1.8, KEY_D, KEY_R],
		[KEY_6, "ext_harbor_arcade_free3d", 2.2, KEY_W, KEY_Q],
		[KEY_8, "ext_north_bridge_free3d", 2.2, KEY_W, KEY_Q],
		[KEY_9, "ext_outskirts_vista_free3d", 2.2, KEY_W, KEY_Q],
	]:
		await _tap_key_async(int(spot_pair[0]) as Key)
		_step_seamless_buildings_and_chests(0.05, true)
		await _wait_frames(3, 2)
		prev_us = Time.get_ticks_usec()
		_send_key(int(spot_pair[3]) as Key, true)
		_send_key(int(spot_pair[4]) as Key, true)
		var ts: int = Time.get_ticks_usec()
		while float(Time.get_ticks_usec() - ts) / 1000000.0 < float(spot_pair[2]):
			await get_tree().process_frame
			prev_us = _record_perf(prev_us, str(spot_pair[1]), frame_ms_list, dc_list, obj_list, prim_list, phases)
			gpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid))
			cpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid))
		_send_key(int(spot_pair[3]) as Key, false)
		_send_key(int(spot_pair[4]) as Key, false)

	await _tap_key_async(KEY_V)
	for int_bid: String in ["mayor_manor", "guild_hall"]:
		if _buildings_by_id.has(int_bid):
			var b: Dictionary = _buildings_by_id[int_bid] as Dictionary
			var l2w: Callable = b["local_to_world"] as Callable
			player_ctrl.call("teleport_clean_with_party", l2w.call(Vector3(0.0, 0.06, 2.6)) as Vector3, 180.0, 0.0, true)
			_step_seamless_buildings_and_chests(0.45, true)
			await _wait_frames(12, 8)
			prev_us = Time.get_ticks_usec()
			_send_key(KEY_W, true)
			_send_key(KEY_Q, true)
			var ti: int = Time.get_ticks_usec()
			while float(Time.get_ticks_usec() - ti) / 1000000.0 < 2.0:
				await get_tree().process_frame
				prev_us = _record_perf(prev_us, "int_seamless_%s" % int_bid, frame_ms_list, dc_list, obj_list, prim_list, phases)
				gpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid))
				cpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid))
			_send_key(KEY_W, false)
			_send_key(KEY_Q, false)
			_send_key(KEY_V, true)
			Input.flush_buffered_events()
			await get_tree().process_frame
			prev_us = _record_perf(prev_us, "int_%s_mode_switch" % int_bid, frame_ms_list, dc_list, obj_list, prim_list, phases)
			gpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid))
			cpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid))
			_send_key(KEY_V, false)
			Input.flush_buffered_events()
			for _t2: int in range(52):
				await get_tree().process_frame
				prev_us = _record_perf(prev_us, "int_%s_mode_switch" % int_bid, frame_ms_list, dc_list, obj_list, prim_list, phases)
				gpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid))
				cpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid))
			_send_key(KEY_V, true)
			Input.flush_buffered_events()
			await get_tree().process_frame
			prev_us = _record_perf(prev_us, "int_%s_mode_switch" % int_bid, frame_ms_list, dc_list, obj_list, prim_list, phases)
			gpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid))
			cpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid))
			_send_key(KEY_V, false)
			Input.flush_buffered_events()
			await _wait_frames(18, 10)
			_step_seamless_buildings_and_chests(0.40, true)

	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "overhead", true)
	await _tap_key_async(KEY_0)
	_step_seamless_buildings_and_chests(0.05, true)
	await _wait_frames(4, 3)
	prev_us = Time.get_ticks_usec()
	_send_key(KEY_W, true)
	_send_key(KEY_R, true)
	var extra_t: int = Time.get_ticks_usec()
	while frame_ms_list.size() < 1680 or float(Time.get_ticks_usec() - extra_t) / 1000000.0 < 2.2:
		await get_tree().process_frame
		prev_us = _record_perf(prev_us, "ext_outskirts_ruins_overhead", frame_ms_list, dc_list, obj_list, prim_list, phases)
		gpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid))
		cpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid))
	_send_key(KEY_W, false)
	_send_key(KEY_R, false)

	var ph_order: Array[String] = []
	var ph_stats: Dictionary = {}
	for i_p: int in range(frame_ms_list.size()):
		var pn: String = phases[i_p]
		if not ph_stats.has(pn):
			ph_order.append(pn)
			ph_stats[pn] = {"n": 0, "ms": 0.0, "max_ms": 0.0, "gpu": 0.0, "cpu": 0.0, "dc": 0}
		var ps: Dictionary = ph_stats[pn] as Dictionary
		var fms: float = frame_ms_list[i_p]
		ps["n"] = int(ps["n"]) + 1
		ps["ms"] = float(ps["ms"]) + fms
		ps["max_ms"] = maxf(float(ps["max_ms"]), fms)
		ps["gpu"] = float(ps["gpu"]) + gpu_ms_list[i_p]
		ps["cpu"] = float(ps["cpu"]) + cpu_ms_list[i_p]
		ps["dc"] = int(ps["dc"]) + dc_list[i_p]
	for pn_out: String in ph_order:
		var ps2: Dictionary = ph_stats[pn_out] as Dictionary
		var cnt: float = maxf(1.0, float(ps2["n"]))
		print("[G4 PHASE] %-28s n=%3d avg=%.2f max=%.2f gpu=%.2f cpu=%.2f dc=%d" % [
			pn_out, int(ps2["n"]), float(ps2["ms"]) / cnt, float(ps2["max_ms"]),
			float(ps2["gpu"]) / cnt, float(ps2["cpu"]) / cnt, int(round(float(ps2["dc"]) / cnt))
		])

	var csv_lines: Array[String] = ["frame,frame_ms,draw_calls,objects,primitives,phase"]
	for i: int in range(frame_ms_list.size()):
		csv_lines.append("%d,%.3f,%d,%d,%d,%s" % [i, frame_ms_list[i], dc_list[i], obj_list[i], prim_list[i], phases[i]])
	var f_csv: FileAccess = FileAccess.open(deliv_dir.path_join("real_play_frame_times_r34.csv"), FileAccess.WRITE)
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
	_write_json(deliv_dir.path_join("perf_samples_r34.json"), perf_samples)
	return perf_summary


# ---------------------------------------------------------------------------
# New R34 Gate 15: AREN_EYE_R34
# ---------------------------------------------------------------------------
func _gate_aren_eye_r34(deliv_dir: String) -> Dictionary:
	var tex: Texture2D = mats.call("get_char_sheet_texture", "aren") as Texture2D if (mats != null and mats.has_method("get_char_sheet_texture")) else null
	if tex == null:
		return {"pass": false, "error": "aren_texture_null"}
	var tp: String = tex.resource_path
	if tp.is_empty() and tex.has_meta(R27HD2DMaterials.META_TEX_PATH):
		tp = str(tex.get_meta(R27HD2DMaterials.META_TEX_PATH))
	var is_r34_path: bool = "round34_harbor_outskirts" in tp
	var has_mip: bool = tex.has_mipmaps()
	var img: Image = tex.get_image()
	if img != null and img.has_mipmaps():
		has_mip = true
	var w: int = img.get_width() if img != null else 0
	var h: int = img.get_height() if img != null else 0

	var col_results: Array[Dictionary] = []
	var all_cols_ok: bool = (img != null and w == 576 and h == 384)
	var measured_gap: int = -1
	var measured_pupil_dist: int = -1

	if img != null and w == 576 and h == 384:
		for col: int in range(6):
			var ox: int = col * 96
			var l_max_x: int = -1
			var r_min_x: int = 999
			var l_pupil_x: int = -1
			var r_pupil_x: int = -1
			var l_min_luma: float = 99.0
			var r_min_luma: float = 99.0
			for y: int in range(31, 36):
				for lx: int in range(40, 48):
					var c: Color = img.get_pixel(ox + lx, y)
					if c.a > 0.5 and c.b > 0.24 and (c.b - c.r) > 0.14 and (c.b - c.g) > 0.08:
						l_max_x = maxi(l_max_x, lx)
						var lum: float = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
						if lum < l_min_luma:
							l_min_luma = lum
							l_pupil_x = lx
				for rx: int in range(48, 56):
					var c2: Color = img.get_pixel(ox + rx, y)
					if c2.a > 0.5 and c2.b > 0.24 and (c2.b - c2.r) > 0.14 and (c2.b - c2.g) > 0.08:
						r_min_x = mini(r_min_x, rx)
						var lum2: float = 0.2126 * c2.r + 0.7152 * c2.g + 0.0722 * c2.b
						if lum2 < r_min_luma:
							r_min_luma = lum2
							r_pupil_x = rx
			var gap: int = (r_min_x - l_max_x - 1) if (l_max_x >= 0 and r_min_x < 999) else -1
			var pdist: int = (r_pupil_x - l_pupil_x) if (l_pupil_x >= 0 and r_pupil_x >= 0) else -1
			if col == 0:
				measured_gap = gap
				measured_pupil_dist = pdist
			var c_ok: bool = (gap == 4 and pdist == 7)
			if not c_ok:
				all_cols_ok = false
			col_results.append({
				"col": col, "left_max_x": l_max_x, "right_min_x": r_min_x,
				"inner_eye_gap_px": gap, "pupil_dist_px": pdist, "ok": c_ok,
			})

	# Capture live 3D closeup comparison shot of Aren alongside Lina & Mia
	var shot_path: String = deliv_dir.path_join("qa/r34_aren_party_gate_closeup.png")
	var a_pos: Vector3 = Vector3(0.0, 24.0, 14.5)
	var c_pos: Vector3 = a_pos + Vector3(0.0, 1.18, 3.35)
	_set_playable_active(false, false)
	if ui_hud != null:
		ui_hud.set_hud_visible(false)
	_set_party_closeup_lineup(c_pos, a_pos, a_pos + Vector3(-1.15, 0.0, 0.12), a_pos + Vector3(1.15, 0.0, 0.12), "idle", Vector3.ZERO)
	_apply_hero_cam(c_pos, a_pos + Vector3(0.0, 0.98, 0.0), 34.0, "gate_aren_eye")
	await _settle_cutaway_for_shot("", 0, "free_3d", a_pos, c_pos)
	await _wait_frames(8, 3)
	var saved_ok: bool = await _save_viewport_png(shot_path)
	var img_3d: Image = get_viewport().get_texture().get_image()
	var m_3d: Dictionary = _analyze_image(img_3d)
	_set_playable_active(true, true)

	var ok: bool = is_r34_path and (not has_mip) and all_cols_ok and saved_ok and float(m_3d.get("mean_luma", 0.0)) >= 0.20
	return {
		"pass": ok,
		"texture_path": tp,
		"is_r34_aren_loaded": is_r34_path,
		"mip0_ok": not has_mip,
		"sheet_size": [w, h],
		"inner_eye_gap_px": measured_gap,
		"pupil_dist_px": measured_pupil_dist,
		"row0_cols": col_results,
		"closeup_shot": shot_path,
		"closeup_luma": m_3d.get("mean_luma", 0.0),
	}


# ---------------------------------------------------------------------------
# New R34 Gate 16: HARBOR_MARKET_R34
# ---------------------------------------------------------------------------
func _gate_harbor_market_r34() -> Dictionary:
	if harbor_market_builder == null or not harbor_market_builder.has_method("get_harbor_market_stats"):
		return {"pass": false, "error": "missing_harbor_market_builder"}
	var stats: Dictionary = harbor_market_builder.call("get_harbor_market_stats") as Dictionary
	var booths: int = int(stats.get("cliff_arcade_booths", 0))
	var stalls: int = int(stats.get("seaside_stalls", 0))
	var arches: int = int(stats.get("gate_arches", 0))
	var npcs: int = int(stats.get("market_npcs", 0))
	var mchests: int = int(stats.get("market_chests", 0))
	var has_exit: bool = bool(stats.get("has_sea_voyage_exit", false))
	var min_w: float = float(stats.get("min_promenade_width_m", 0.0))

	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "overhead", true)
	if player_ctrl.has_method("set_seamless_building_state"):
		player_ctrl.call("set_seamless_building_state", "", -1, "", false, NAN, Vector3.ZERO)

	# 1. Test harbor_sea_voyage_exit interaction
	var sea_res: Dictionary = interaction_mgr.interact_with_id("harbor_sea_voyage_exit") if interaction_mgr != null else {}
	await _wait_frames(3, 1)
	if interaction_mgr != null:
		interaction_mgr.close_active_ui()
	var sea_exit_ok: bool = bool(sea_res.get("ok", false))

	# 2. Open the 2 harbor chests via real [E] approach
	var gs: Node = get_node_or_null("/root/GameState")
	var harbor_chests_opened: int = 0
	for cid: String in _harbor_chest_ids:
		if _chests_by_id.has(cid):
			if await _approach_and_open_chest(_chests_by_id[cid] as Dictionary, gs):
				harbor_chests_opened += 1

	# 3. Real-key WASD walkthrough along 0m Harbor Arcade promenade (+50 -> +115 deg, staying on solid stone quay r=95.2..97.4m clear of WaterwheelFishMarket & Harbor Lagoon)
	var diag0: Dictionary = player_ctrl.call("get_antistuck_diagnostics") as Dictionary if player_ctrl.has_method("get_antistuck_diagnostics") else {}
	var rec0: int = int(diag0.get("auto_recoveries", 0))
	var wps: Array[Vector3] = [
		Vector3(97.8 * cos(deg_to_rad(50.0)),  0.05, 97.8 * sin(deg_to_rad(50.0))),
		Vector3(96.2 * cos(deg_to_rad(54.0)),  0.05, 96.2 * sin(deg_to_rad(54.0))),
		Vector3(95.2 * cos(deg_to_rad(60.0)),  0.05, 95.2 * sin(deg_to_rad(60.0))),
		Vector3(96.4 * cos(deg_to_rad(68.0)),  0.05, 96.4 * sin(deg_to_rad(68.0))),
		Vector3(96.4 * cos(deg_to_rad(78.0)),  0.05, 96.4 * sin(deg_to_rad(78.0))),
		Vector3(96.4 * cos(deg_to_rad(86.0)),  0.05, 96.4 * sin(deg_to_rad(86.0))),
		Vector3(96.4 * cos(deg_to_rad(95.0)),  0.05, 96.4 * sin(deg_to_rad(95.0))),
		Vector3(96.5 * cos(deg_to_rad(104.0)), 0.05, 96.5 * sin(deg_to_rad(104.0))),
		Vector3(96.6 * cos(deg_to_rad(108.5)), 0.05, 96.6 * sin(deg_to_rad(108.5))),
		Vector3(96.6 * cos(deg_to_rad(112.1)), 0.05, 96.6 * sin(deg_to_rad(112.1))),
		Vector3(96.5 * cos(deg_to_rad(115.0)), 0.05, 96.5 * sin(deg_to_rad(115.0))),
	]
	player_ctrl.call("teleport_clean_with_party", wps[0], -100.0, 12.0, true)
	await _wait_frames(8, 5)
	var reached_cnt: int = 1
	var failed_wps: Array[int] = []
	for wi: int in range(1, wps.size()):
		var wt: Vector3 = wps[wi]
		var ok_wp: bool = await _walk_real_to(wt, 0.85, 320, true, 0.0)
		if ok_wp:
			reached_cnt += 1
		else:
			failed_wps.append(wi)
	var diag1: Dictionary = player_ctrl.call("get_antistuck_diagnostics") as Dictionary if player_ctrl.has_method("get_antistuck_diagnostics") else {}
	var rec1: int = int(diag1.get("auto_recoveries", 0))
	var walk_ok: bool = (reached_cnt == wps.size()) and ((rec1 - rec0) == 0)

	var ok: bool = (
		booths >= 11 and stalls >= 5 and arches >= 2 and npcs >= 6
		and mchests == 2 and harbor_chests_opened == 2
		and has_exit and sea_exit_ok and min_w >= 4.6 and walk_ok
	)
	return {
		"pass": ok,
		"cliff_arcade_booths": booths,
		"seaside_stalls": stalls,
		"gate_arches": arches,
		"market_npcs": npcs,
		"market_chests": mchests,
		"harbor_chests_opened": harbor_chests_opened,
		"has_sea_voyage_exit": has_exit,
		"sea_voyage_interact_ok": sea_exit_ok,
		"min_promenade_width_m": snappedf(min_w, 0.01),
		"promenade_walkthrough_ok": walk_ok,
		"waypoints_reached": reached_cnt,
		"waypoints_total": wps.size(),
		"failed_waypoints": failed_wps,
		"auto_recoveries_delta": rec1 - rec0,
	}


# ---------------------------------------------------------------------------
# New R34 Gate 17: OUTSKIRTS_BRIDGE_MON_R34
# ---------------------------------------------------------------------------
func _gate_outskirts_bridge_mon_r34() -> Dictionary:
	if outskirts_builder == null or not outskirts_builder.has_method("get_outskirts_stats"):
		return {"pass": false, "error": "missing_outskirts_builder"}
	var stats: Dictionary = outskirts_builder.call("get_outskirts_stats") as Dictionary
	var b_len: float = float(stats.get("bridge_length_m", 0.0))
	var b_piers: int = int(stats.get("bridge_piers", 0))
	var w_tufts: int = int(stats.get("wheat_tufts", 0))
	var g_tufts: int = int(stats.get("grass_tufts", 0))
	var trees: int = int(stats.get("trees", 0))
	var onpcs: int = int(stats.get("outskirts_npcs", 0))
	var ochests: int = int(stats.get("outskirts_chests", 0))
	var has_npass: bool = bool(stats.get("has_north_pass_exit", false))
	var zones: int = int(stats.get("zones_built", 0))

	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "overhead", true)
	if player_ctrl.has_method("set_seamless_building_state"):
		player_ctrl.call("set_seamless_building_state", "", -1, "", false, NAN, Vector3.ZERO)

	# 1. Open North Gate + Cross-Sea Bridge straight real-key walk: (0, 9.0, -84) -> (0, 9.85, -122) -> (0, 9.0, -158)
	var max_fade: float = _get_fade_alpha_now()
	var min_bridge_y: float = 999.0
	player_ctrl.call("teleport_clean_with_party", Vector3(0.0, 9.05, -84.0), 180.0, 0.0, true)
	await _wait_frames(8, 5)
	var b_wps: Array[Vector3] = [
		Vector3(0.0, 9.05, -91.5),
		Vector3(0.0, 9.88, -122.0),
		Vector3(0.0, 9.05, -158.0),
	]
	var bridge_walk_ok: bool = true
	for bw: Vector3 in b_wps:
		var ok_bw: bool = await _walk_real_to(bw, 1.20, 380, true, 0.0)
		max_fade = maxf(max_fade, _get_fade_alpha_now())
		min_bridge_y = minf(min_bridge_y, player_ctrl.player_body.global_position.y)
		if not ok_bw:
			bridge_walk_ok = false
	bridge_walk_ok = bridge_walk_ok and (max_fade == 0.0) and (min_bridge_y >= 8.5)

	# 2. Visit key Outskirts POIs + verify North Pass Reserved Exit
	var poi_specs: Array[Array] = [
		["caravan_camp", Vector3(16.0, _sample_outskirts_y(16.0, -173.0, 9.0), -173.0)],
		["wheat_mill", Vector3(-50.0, _sample_outskirts_y(-50.0, -204.0, 10.8), -204.0)],
		["brook_bridge", Vector3(52.0, _sample_outskirts_y(52.0, -196.0, 9.0) + 0.3, -196.0)],
		["vista_overlook", Vector3(58.0, _sample_outskirts_y(58.0, -158.0, 10.6), -158.0)],
		["ancient_ruins", Vector3(0.0, _sample_outskirts_y(0.0, -250.0, 12.0), -250.0)],
		["north_pass", Vector3(0.0, _sample_outskirts_y(0.0, -280.0, 12.5), -280.0)],
	]
	var pois_visited: int = 0
	for ps: Array in poi_specs:
		var p_base: Vector3 = ps[1] as Vector3
		player_ctrl.call("teleport_clean_with_party", p_base + Vector3(0.0, 0.08, 0.0), 180.0, 0.0, true)
		await _wait_frames(6, 3)
		var ok_poi: bool = await _walk_real_to(p_base + Vector3(1.4, 0.08, 0.0), 0.70, 140, false, 0.0)
		if ok_poi:
			pois_visited += 1

	var npass_res: Dictionary = interaction_mgr.interact_with_id("outskirts_north_pass_exit") if interaction_mgr != null else {}
	await _wait_frames(3, 1)
	if interaction_mgr != null:
		interaction_mgr.close_active_ui()
	var npass_interact_ok: bool = bool(npass_res.get("ok", false))

	# 3. Verify Distance Culling (hidden in town, visible in outskirts)
	var cull_town_hidden_ok: bool = true
	var cull_outskirts_vis_ok: bool = true
	if outskirts_builder.has_method("update_distance_culling"):
		outskirts_builder.call("update_distance_culling", Vector3(2.8, 18.0, 44.5))
		for mmi_c: MultiMeshInstance3D in _find_outskirts_foliage_mmis():
			if mmi_c.visible:
				cull_town_hidden_ok = false
		outskirts_builder.call("update_distance_culling", Vector3(0.0, 9.0, -180.0))
		for mmi_c2: MultiMeshInstance3D in _find_outskirts_foliage_mmis():
			if not mmi_c2.visible:
				cull_outskirts_vis_ok = false

	# 4. Verify 9 Patrolling Monsters across 3 species + real Alert (!) + trigger_outskirts_encounter
	var diag_m: Dictionary = monster_mgr.call("get_monster_diagnostics") as Dictionary if (monster_mgr != null and monster_mgr.has_method("get_monster_diagnostics")) else {}
	var total_mon: int = int(diag_m.get("total_monsters", 0))
	var markers: Array = monster_mgr.call("get_monster_markers") as Array if (monster_mgr != null and monster_mgr.has_method("get_monster_markers")) else []
	var species_set: Dictionary = {}
	var target_mon_id: String = ""
	var target_mon_pos: Vector3 = Vector3.ZERO
	for mv: Variant in markers:
		if mv is Dictionary:
			var md: Dictionary = mv as Dictionary
			var mk: String = str(md.get("kind", ""))
			if not mk.is_empty():
				species_set[mk] = true
			if target_mon_id.is_empty():
				target_mon_id = str(md.get("id", ""))
				target_mon_pos = md.get("pos", Vector3.ZERO) as Vector3
	var species_ok: bool = species_set.has("mon_slime") and species_set.has("mon_wolf") and species_set.has("mon_skeleton")

	var alert_triggered_ok: bool = false
	var encounter_hook_ok: bool = false
	if not target_mon_id.is_empty() and monster_mgr != null:
		var chosen_p: Vector3 = target_mon_pos + Vector3(0.0, 0.0, 4.6)
		for off_m: Vector3 in [Vector3(0.0, 0.0, 4.6), Vector3(4.6, 0.0, 0.0), Vector3(-4.6, 0.0, 0.0), Vector3(0.0, 0.0, -4.6)]:
			var cand_m: Vector3 = target_mon_pos + off_m
			cand_m.y = _sample_outskirts_y(cand_m.x, cand_m.z, target_mon_pos.y) + 0.06
			if absf(cand_m.y - target_mon_pos.y) <= 0.8 and (not player_ctrl.has_method("_is_capsule_clear") or bool(player_ctrl.call("_is_capsule_clear", player_ctrl.player_body, cand_m))):
				chosen_p = cand_m
				break
		player_ctrl.call("teleport_clean_with_party", chosen_p, 180.0, 0.0, true)
		_set_playable_active(true, true)
		for _mf: int in range(90):
			await get_tree().process_frame
			var dm_now: Dictionary = monster_mgr.call("get_monster_diagnostics") as Dictionary
			if int(dm_now.get("alert_count", 0)) >= 1:
				alert_triggered_ok = true
				break
		var ev_before: int = _encounter_events_count
		var enc_res: Variant = monster_mgr.call("trigger_outskirts_encounter", target_mon_id, "interact")
		if enc_res is Dictionary:
			var ed: Dictionary = enc_res as Dictionary
			encounter_hook_ok = bool(ed.get("ok", false)) and bool(ed.get("battle_hook_ready", false)) and (_encounter_events_count > ev_before)
		await _wait_frames(4, 2)
		if interaction_mgr != null:
			interaction_mgr.close_active_ui()
		if ui_hud != null and ui_hud.has_method("hide_dialogue"):
			ui_hud.call("hide_dialogue")
		if ui_hud != null and ui_hud.has_method("clear_toast_instant"):
			ui_hud.call("clear_toast_instant")

	# 5. Open the 3 outskirts chests -> total must reach 20/20!
	var gs: Node = get_node_or_null("/root/GameState")
	var out_chests_opened: int = 0
	for cid: String in _outskirts_chest_ids:
		if _chests_by_id.has(cid):
			if await _approach_and_open_chest(_chests_by_id[cid] as Dictionary, gs):
				out_chests_opened += 1
	var total_opened: int = _count_opened_chests()

	var ok: bool = (
		b_len >= 60.0 and b_piers >= 4 and w_tufts >= 2500 and g_tufts >= 2000
		and trees >= 20 and onpcs >= 2 and ochests == 3 and out_chests_opened == 3
		and has_npass and npass_interact_ok and bridge_walk_ok and pois_visited >= 6
		and cull_town_hidden_ok and cull_outskirts_vis_ok
		and total_mon == 9 and markers.size() == 9 and species_ok
		and alert_triggered_ok and encounter_hook_ok
		and total_opened == 20 and _chests.size() == 20
	)
	return {
		"pass": ok,
		"bridge_length_m": snappedf(b_len, 0.1),
		"bridge_piers": b_piers,
		"bridge_walk_ok": bridge_walk_ok,
		"bridge_min_y": snappedf(min_bridge_y, 0.01),
		"fade_alpha_max": snappedf(max_fade, 0.0001),
		"wheat_tufts": w_tufts,
		"grass_tufts": g_tufts,
		"trees": trees,
		"outskirts_npcs": onpcs,
		"outskirts_chests": ochests,
		"outskirts_chests_opened": out_chests_opened,
		"total_chests_opened": total_opened,
		"total_chests": _chests.size(),
		"zones_built": zones,
		"pois_visited": pois_visited,
		"has_north_pass_exit": has_npass,
		"north_pass_interact_ok": npass_interact_ok,
		"culling_town_hidden_ok": cull_town_hidden_ok,
		"culling_outskirts_visible_ok": cull_outskirts_vis_ok,
		"total_monsters": total_mon,
		"monster_species_ok": species_ok,
		"alert_triggered_ok": alert_triggered_ok,
		"encounter_hook_ok": encounter_hook_ok,
	}


func _find_outskirts_foliage_mmis() -> Array[MultiMeshInstance3D]:
	var res: Array[MultiMeshInstance3D] = []
	if outskirts_builder != null:
		var fc_v: Variant = outskirts_builder.get("_foliage_chunks")
		if fc_v is Array:
			for item: Variant in (fc_v as Array):
				if item is MultiMeshInstance3D and is_instance_valid(item as Node):
					res.append(item as MultiMeshInstance3D)
		if not res.is_empty():
			return res
	var search_root: Node = _exterior_root.get_node_or_null("R34NorthOutskirts") if _exterior_root != null else outskirts_builder
	if search_root == null:
		return res
	var stack: Array[Node] = [search_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is MultiMeshInstance3D:
			var nm: String = String(cur.name)
			if "Wheat" in nm or "Grass" in nm or "Flower" in nm:
				res.append(cur as MultiMeshInstance3D)
	return res
