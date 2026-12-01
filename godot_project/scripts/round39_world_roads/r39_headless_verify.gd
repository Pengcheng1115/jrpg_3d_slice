extends SceneTree

## Round 39 Headless Verification Suite (`r39_headless_verify.gd`).
## Verifies all Round 39 shaders, 2.5D relief sprite actor, database integrity,
## bidirectional sell economy, 36/36 chest rewards, 11 persistent quests + save/load,
## 44 gathering nodes, and UI panels cleanly in headless mode.

var _passed: int = 0
var _failed: int = 0
var _checks: Array[Dictionary] = []


func _initialize() -> void:
	_suite_1_shaders_and_relief_actor()
	_suite_2_database_and_chests()
	_suite_3_sell_economy_and_quick_slots()
	_suite_4_persistent_quests_and_saveload()
	_suite_5_gather_manager_44_nodes()
	_suite_6_ui_panels_instantiation()
	_finish()


func _assert(cond: bool, name: String, detail: String = "") -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		print("[R39 HEADLESS FAIL] %s | %s" % [name, detail])
	_checks.append({"name": name, "pass": cond, "detail": detail})


func _suite_1_shaders_and_relief_actor() -> void:
	var sh_p: String = "res://shaders/round39_world_roads/r39_hd2d_sprite.gdshader"
	_assert(ResourceLoader.exists(sh_p), "r39_sprite_shader_exists", sh_p)
	var sh: Shader = ResourceLoader.load(sh_p) as Shader
	_assert(sh != null, "r39_sprite_shader_loads", "")
	if sh != null:
		var code: String = sh.code
		_assert("normal_relief_strength" in code, "shader_has_normal_relief", "")
		_assert("cam_distance_m" in code, "shader_has_cam_distance", "")
		_assert("near_outline_soften" in code, "shader_has_near_outline_soften", "")
		_assert("layer_depth_offset" in code, "shader_has_layer_depth_offset", "")
		_assert("relief_shade_mult" in code, "shader_has_relief_shade_mult", "")

	var actor_scr: GDScript = ResourceLoader.load("res://scripts/round39_world_roads/r39_battle_sprite_actor.gd") as GDScript
	_assert(actor_scr != null, "r39_actor_script_loads", "")
	if actor_scr != null:
		var actor: Node3D = actor_scr.new() as Node3D
		get_root().add_child(actor)
		var tex: Texture2D = ResourceLoader.load("res://assets/round38_heroes/sprites/chars/aren_sheet.png") as Texture2D
		actor.call("setup_character", "aren", tex, null, {"cols": 8, "rows": 4})
		actor.call("set_camera_distance_m", 7.5)
		actor.call("update_ground_shadow_snap", -0.02, Vector3(0.0, 0.96, 0.28).normalized())
		var diag: Dictionary = actor.call("get_r39_actor_diagnostics") as Dictionary
		_assert(bool(actor.call("is_relief_depth_enabled")), "r39_actor_relief_enabled", str(diag))
		_assert(int(diag.get("relief_back_count", 0)) == 2, "r39_actor_has_2_relief_layers", str(diag))
		_assert(absf(float(diag.get("cam_distance_m", 0.0)) - 7.5) < 0.05, "r39_actor_cam_dist_synced", str(diag))
		actor.queue_free()


func _suite_2_database_and_chests() -> void:
	var rpg_scr: GDScript = ResourceLoader.load("res://scripts/round39_world_roads/r39_rpg_state.gd") as GDScript
	_assert(rpg_scr != null, "r39_rpg_state_script_loads", "")
	if rpg_scr == null:
		return
	var rpg: Node = rpg_scr.new() as Node
	get_root().add_child(rpg)
	var ok: bool = bool(rpg.call("setup"))
	_assert(ok, "r39_rpg_state_setup_ok", "")

	var all_chests: Dictionary = rpg.call("get_all_chest_rewards") as Dictionary
	_assert(all_chests.size() == 36, "r39_36_chests_configured", "count=%d" % all_chests.size())
	var recipes: Array = rpg.call("get_all_recipes") as Array
	_assert(recipes.size() == 16, "r39_16_alchemy_recipes", "count=%d" % recipes.size())

	var car_cat: Array = rpg.call("get_shop_catalog", "caravan_trader") as Array
	var sb_cat: Array = rpg.call("get_shop_catalog", "south_bay_stall") as Array
	var hawk_cat: Array = rpg.call("get_shop_catalog", "hawk_smithy") as Array
	var alch_cat: Array = rpg.call("get_shop_catalog", "alchemy_atelier") as Array
	var harb_cat: Array = rpg.call("get_shop_catalog", "harbor_market") as Array
	_assert(car_cat.size() >= 15, "shop_caravan_trader_rich", "count=%d" % car_cat.size())
	_assert(sb_cat.size() >= 12, "shop_south_bay_stall_rich", "count=%d" % sb_cat.size())
	_assert(hawk_cat.size() >= 15 and alch_cat.size() >= 15 and harb_cat.size() >= 20, "town_shops_intact", "h=%d a=%d hb=%d" % [hawk_cat.size(), alch_cat.size(), harb_cat.size()])

	# Claim one town chest + one south bay chest
	var cr1: Dictionary = rpg.call("claim_chest_reward", "Chest_01", 0) as Dictionary
	var cr2: Dictionary = rpg.call("claim_chest_reward", "r38_south_chest_01", 0) as Dictionary
	_assert(bool(cr1.get("ok", false)) and bool(cr2.get("ok", false)), "claim_town_and_south_chests_ok", "")
	rpg.queue_free()


func _suite_3_sell_economy_and_quick_slots() -> void:
	var rpg_scr: GDScript = ResourceLoader.load("res://scripts/round39_world_roads/r39_rpg_state.gd") as GDScript
	if rpg_scr == null:
		return
	var rpg: Node = rpg_scr.new() as Node
	get_root().add_child(rpg)
	rpg.call("setup")

	rpg.call("add_item", "item_mat_sea_pearl", 5)
	rpg.call("add_item", "item_wind_tonic", 3)
	var sp: int = int(rpg.call("get_sell_price", "item", "item_mat_sea_pearl"))
	_assert(sp > 0, "sell_price_positive", "price=%d" % sp)

	var sellables: Array = rpg.call("get_sellable_entries", "material") as Array
	_assert(sellables.size() >= 1, "sellable_materials_listed", "count=%d" % sellables.size())

	var g0: int = int(rpg.call("get_gold"))
	var sr: Dictionary = rpg.call("sell_entry", "item", "item_mat_sea_pearl", 2) as Dictionary
	var g1: int = int(rpg.call("get_gold"))
	_assert(bool(sr.get("ok", false)) and g1 == g0 + sp * 2, "sell_entry_grants_exact_gold", "g0=%d g1=%d sp=%d" % [g0, g1, sp])

	# Surplus bulk clear
	rpg.call("add_item", "item_mat_slime_gel", 12)
	var bulk: Dictionary = rpg.call("sell_all_surplus_loot") as Dictionary
	_assert(bool(bulk.get("ok", false)) and int(bulk.get("sold_count", 0)) >= 1, "sell_all_surplus_ok", str(bulk))

	# Custom F1-F4 quick slot binding
	var qok: bool = bool(rpg.call("set_quick_item_slot", 2, "item_wind_tonic"))
	var qarr: Array = rpg.call("get_quick_items") as Array
	_assert(qok and qarr.size() >= 3 and str(qarr[2]) == "item_wind_tonic", "quick_slot_bind_ok", str(qarr))
	rpg.queue_free()


func _suite_4_persistent_quests_and_saveload() -> void:
	var rpg_scr: GDScript = ResourceLoader.load("res://scripts/round39_world_roads/r39_rpg_state.gd") as GDScript
	if rpg_scr == null:
		return
	var rpg: Node = rpg_scr.new() as Node
	get_root().add_child(rpg)
	rpg.call("setup")

	var grouped: Dictionary = rpg.call("get_all_quests_grouped") as Dictionary
	var total_q: int = (
		(grouped.get("ready", []) as Array).size()
		+ (grouped.get("active", []) as Array).size()
		+ (grouped.get("available", []) as Array).size()
		+ (grouped.get("completed", []) as Array).size()
	)
	_assert(total_q == 11, "total_quests_eq_11", "count=%d" % total_q)
	_assert(str(rpg.call("get_quest_status", "q_main_windbell_journey")) == "active", "main_quest_auto_active", "")
	_assert(str(rpg.call("get_tracked_quest_id")) == "q_main_windbell_journey", "main_quest_auto_tracked", "")

	# NPC badge status check
	var st_hawk: Dictionary = rpg.call("get_npc_quest_status", "hawk") as Dictionary
	_assert(str(st_hawk.get("badge", "")) == "accept", "hawk_badge_accept", str(st_hawk))

	# Complete a side quest end-to-end
	var acc: Dictionary = rpg.call("accept_quest", "q_side_hawk_ore") as Dictionary
	_assert(bool(acc.get("ok", false)), "accept_hawk_ore_quest", str(acc))
	for _i: int in range(3):
		rpg.call("record_gather_stat", "ore", "item_mat_iron_ore", 1)
	_assert(str(rpg.call("get_quest_status", "q_side_hawk_ore")) == "ready", "hawk_ore_quest_ready", "")
	var st_hawk2: Dictionary = rpg.call("get_npc_quest_status", "hawk") as Dictionary
	_assert(str(st_hawk2.get("badge", "")) == "turnin", "hawk_badge_turnin", str(st_hawk2))

	var g_pre: int = int(rpg.call("get_gold"))
	var tr: Dictionary = rpg.call("turnin_quest", "q_side_hawk_ore") as Dictionary
	_assert(bool(tr.get("ok", false)) and int(rpg.call("get_gold")) > g_pre, "turnin_hawk_ore_grants_rewards", str(tr))
	_assert(str(rpg.call("get_quest_status", "q_side_hawk_ore")) == "completed", "hawk_ore_completed", "")

	# Progress main quest via gather + defeat + world gate
	rpg.call("record_monster_defeated", "mon_wolf", 2)
	rpg.call("notify_quest_event", "visit_world_gate", "world_gate_east", 1)
	_assert(str(rpg.call("get_quest_status", "q_main_windbell_journey")) == "ready", "main_quest_becomes_ready", "")

	# Atomic Save / Load persistence check
	var cap: Dictionary = rpg.call("capture_state") as Dictionary
	var rpg2: Node = rpg_scr.new() as Node
	get_root().add_child(rpg2)
	rpg2.call("setup")
	var loaded: bool = bool(rpg2.call("apply_state", cap))
	_assert(loaded, "r39_apply_state_ok", "")
	_assert(str(rpg2.call("get_quest_status", "q_side_hawk_ore")) == "completed", "save_load_preserves_completed_quest", "")
	_assert(str(rpg2.call("get_quest_status", "q_main_windbell_journey")) == "ready", "save_load_preserves_ready_quest", "")
	rpg.queue_free()
	rpg2.queue_free()


func _suite_5_gather_manager_44_nodes() -> void:
	var g_scr: GDScript = ResourceLoader.load("res://scripts/round39_world_roads/r39_gather_manager.gd") as GDScript
	var m_scr: GDScript = ResourceLoader.load("res://scripts/round39_world_roads/r39_materials.gd") as GDScript
	var rpg_scr: GDScript = ResourceLoader.load("res://scripts/round39_world_roads/r39_rpg_state.gd") as GDScript
	_assert(g_scr != null and m_scr != null and rpg_scr != null, "gather_scripts_load", "")
	if g_scr == null or m_scr == null or rpg_scr == null:
		return
	var host: Node3D = Node3D.new()
	get_root().add_child(host)
	var mats: RefCounted = m_scr.new() as RefCounted
	var gm: Node = g_scr.new() as Node
	host.add_child(gm)
	gm.call("setup", host, mats)
	gm.call("build_all")
	var diag: Dictionary = gm.call("get_gather_diagnostics") as Dictionary
	_assert(int(diag.get("total", 0)) == 44, "gather_total_nodes_44", str(diag))
	var by_k: Dictionary = diag.get("by_kind", {}) as Dictionary
	_assert(int(by_k.get("herb", 0)) == 12 and int(by_k.get("ore", 0)) == 12 and int(by_k.get("crop", 0)) == 10 and int(by_k.get("sea", 0)) == 10, "gather_4_kinds_counts", str(by_k))

	var rpg: Node = rpg_scr.new() as Node
	get_root().add_child(rpg)
	rpg.call("setup")
	var markers: Array = gm.call("get_gather_markers") as Array
	var n0: Dictionary = markers[0] as Dictionary
	var p0: Vector3 = n0.get("pos", Vector3.ZERO) as Vector3
	var prompt: Dictionary = gm.call("get_nearest_gather_prompt", p0 + Vector3(0.5, 0.0, 0.0), 3.0) as Dictionary
	_assert(not prompt.is_empty(), "gather_prompt_detected", str(prompt))
	var gres: Dictionary = gm.call("try_gather", str(n0.get("id", "")), rpg) as Dictionary
	_assert(bool(gres.get("ok", false)) and int(gres.get("bonus_exp", 0)) == 15, "gather_yields_items_and_exp", str(gres))
	var again: Dictionary = gm.call("try_gather", str(n0.get("id", "")), rpg) as Dictionary
	_assert(not bool(again.get("ok", true)), "gather_depleted_blocks_repeat", str(again))
	var rc: int = int(gm.call("respawn_all_nodes"))
	_assert(rc >= 1, "gather_respawn_all_ok", "respawned=%d" % rc)
	rpg.queue_free()
	host.queue_free()


func _suite_6_ui_panels_instantiation() -> void:
	for sp: String in [
		"res://scripts/round39_world_roads/r39_town_services_ui.gd",
		"res://scripts/round39_world_roads/r39_growth_menu_ui.gd",
		"res://scripts/round39_world_roads/r39_ui_hud.gd",
		"res://scripts/round39_world_roads/r39_quest_npc_markers.gd",
		"res://scripts/round39_world_roads/r39_tiered_terrain_builder.gd",
		"res://scripts/round39_world_roads/r39_world_roads_builder.gd",
		"res://scripts/round39_world_roads/r39_lighting_rig.gd",
		"res://scripts/round39_world_roads/r39_player_controller.gd",
		"res://scripts/round39_world_roads/r39_windbell_city_scene.gd",
	]:
		var sc: GDScript = ResourceLoader.load(sp) as GDScript
		_assert(sc != null, "compile_load_" + sp.get_file(), sp)


func _finish() -> void:
	var out_dir: String = ProjectSettings.globalize_path("res://..").path_join("deliverables/round39")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var report: Dictionary = {
		"suite": "r39_headless_verify",
		"passed": _passed,
		"failed": _failed,
		"total": _passed + _failed,
		"all_pass": _failed == 0,
		"checks": _checks,
	}
	var f: FileAccess = FileAccess.open(out_dir.path_join("r39_headless_report.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "  "))
		f.close()
	print("[R39 HEADLESS] passed=%d/%d failed=%d all_pass=%s" % [_passed, _passed + _failed, _failed, str(_failed == 0)])
	quit(0 if _failed == 0 else 1)
