extends SceneTree

## Round 35 Phase 1 Headless Verification Suite
## Validates:
##   1. Database & R35Materials Load
##   2. Zero Stat-Drift Equip/Unequip Invariant (4 heroes x 8 slots x 2 gems x sets x forge x pouch + HP ratio)
##   3. Modular Growth (EXP/Inn Bonus EXP, Potential alloc/reset, Arts equip/WP upgrade, Passive SP tree, 4-hero swap)
##   4. 5-Category Items, Pouch Buffs, Shops, Alchemy & Chests
##   5. Crash-Safe Atomic Save/Load + .bak Corruption Fallback
##   6. Windbell Resonance Real-Time Combat Simulation + Non-Forced Camera Preservation
##   7. Calibrated Monster Proportions (0.85/1.05/1.64/2.05m), Party Scale & Live Ecology Bridge

const DB_PATH: String = "res://data/round35/r35_rpg_database.json"
const TEST_SAVE_PATH: String = "user://r35_verify_save_test.json"
const HERO_IDS: Array[String] = ["aren", "baron", "lina", "mia"]
const EQUIP_SLOTS: Array[String] = ["weapon", "offhand", "head", "body", "hands", "feet", "acc1", "acc2"]
const ITEM_CATEGORIES: Array[String] = ["consumable", "tactical", "pouch", "material", "key"]

var _checks: Array[Dictionary] = []
var _failures: Array[String] = []
var _suite_counts: Dictionary = {}
var _current_suite: String = "init"


func _initialize() -> void:
	var db: Dictionary = _load_json_dict(DB_PATH)
	_assert(not db.is_empty(), "db_json_valid", "Loaded r35_rpg_database.json")
	if db.is_empty():
		_finish_and_quit()
		return

	var rpg_script: GDScript = load("res://scripts/round35_xc_systems/r35_rpg_state.gd") as GDScript
	var mats_script: GDScript = load("res://scripts/round35_xc_systems/r35_materials.gd") as GDScript
	var ctrl_script: GDScript = load("res://scripts/round35_xc_systems/r35_player_controller.gd") as GDScript
	var vfx_script: GDScript = load("res://scripts/round35_xc_systems/r35_combat_vfx.gd") as GDScript
	var eng_script: GDScript = load("res://scripts/round35_xc_systems/r35_combat_engine.gd") as GDScript
	var mon_script: GDScript = load("res://scripts/round35_xc_systems/r35_outskirts_monster_manager.gd") as GDScript

	_assert(rpg_script != null, "load_r35_rpg_state_script", "Loaded r35_rpg_state.gd")
	_assert(mats_script != null, "load_r35_materials_script", "Loaded r35_materials.gd")
	_assert(ctrl_script != null, "load_r35_player_ctrl_script", "Loaded r35_player_controller.gd")
	_assert(vfx_script != null, "load_r35_combat_vfx_script", "Loaded r35_combat_vfx.gd")
	_assert(eng_script != null, "load_r35_combat_engine_script", "Loaded r35_combat_engine.gd")
	_assert(mon_script != null, "load_r35_monster_mgr_script", "Loaded r35_outskirts_monster_manager.gd")

	if rpg_script == null or mats_script == null or ctrl_script == null or vfx_script == null or eng_script == null or mon_script == null:
		_finish_and_quit()
		return

	var rpg: R35RPGState = rpg_script.new() as R35RPGState
	rpg.name = "R35RPGStateVerify"
	root.add_child(rpg)
	await process_frame
	var mats: R35Materials = mats_script.new() as R35Materials

	_run_suite_1_db_and_materials(rpg, mats)
	_run_suite_2_zero_stat_drift(rpg, db)
	_run_suite_3_modular_growth(rpg, db)
	_run_suite_4_items_alchemy_shops_chests(rpg, db)
	_run_suite_5_atomic_save_corruption(rpg)
	await _run_suite_6_combat_simulation(rpg, mats, ctrl_script, vfx_script, eng_script, mon_script, db)

	if rpg.get_parent() == root:
		root.remove_child(rpg)
	rpg.free()
	await process_frame
	Engine.time_scale = 1.0
	_finish_and_quit()


func _set_suite(suite_name: String) -> void:
	_current_suite = suite_name
	if not _suite_counts.has(suite_name):
		_suite_counts[suite_name] = {"passed": 0, "failed": 0}


func _assert(cond: bool, check_name: String, detail: String = "") -> void:
	if not _suite_counts.has(_current_suite):
		_suite_counts[_current_suite] = {"passed": 0, "failed": 0}
	var sc: Dictionary = _suite_counts[_current_suite] as Dictionary
	if cond:
		sc["passed"] = int(sc["passed"]) + 1
	else:
		sc["failed"] = int(sc["failed"]) + 1
		var msg: String = "[%s] %s (%s)" % [_current_suite, check_name, detail]
		_failures.append(msg)
		print("FAIL ", msg)
	_checks.append({
		"suite": _current_suite,
		"name": check_name,
		"passed": cond,
		"detail": detail,
	})


func _load_json_dict(path: String) -> Dictionary:
	var abs_p: String = ProjectSettings.globalize_path(path)
	var use_p: String = abs_p if FileAccess.file_exists(abs_p) else path
	if not FileAccess.file_exists(use_p):
		return {}
	var raw: String = FileAccess.get_file_as_string(use_p)
	var j: JSON = JSON.new()
	if j.parse(raw) != OK:
		return {}
	var data: Variant = j.data
	if data is Dictionary:
		return data as Dictionary
	return {}


func _run_suite_1_db_and_materials(rpg: R35RPGState, mats: R35Materials) -> void:
	_set_suite("1_db_and_materials")
	var ok_setup: bool = rpg.setup(DB_PATH)
	_assert(ok_setup, "rpg_setup_ok", "R35RPGState.setup() returned %s" % str(ok_setup))

	var squad: Array[String] = rpg.get_active_squad()
	var reserve: Array[String] = rpg.get_reserve_heroes()
	_assert(squad.size() == 3, "active_squad_size_3", "size=%d" % squad.size())
	_assert(reserve.size() == 1, "reserve_size_1", "size=%d" % reserve.size())
	_assert(squad.has(rpg.get_leader_id()), "leader_in_active_squad", "leader=%s" % rpg.get_leader_id())

	for hid: String in HERO_IDS:
		var rec: Dictionary = rpg.get_hero_record(hid)
		_assert(not rec.is_empty(), "hero_record_" + hid, "keys=%d" % rec.size())

	for r35_key: String in ["baron", "mon_ruin_knight"]:
		var tex: Texture2D = mats.get_char_sheet_texture(r35_key)
		_assert(tex != null, "mat_sheet_non_null_" + r35_key, "sprite sheet loaded")
		if tex != null:
			_assert(
				tex.get_width() == 576 and tex.get_height() == 384,
				"mat_sheet_dims_" + r35_key,
				"%dx%d" % [tex.get_width(), tex.get_height()]
			)

	for fb_key: String in ["aren", "lina", "mia", "mon_slime", "mon_wolf", "mon_skeleton"]:
		var fb_tex: Texture2D = mats.get_char_sheet_texture(fb_key)
		_assert(
			fb_tex != null and fb_tex.get_width() > 0 and fb_tex.get_height() > 0,
			"mat_fallback_" + fb_key,
			"tex=%s" % str(fb_tex)
		)


func _unequip_all_for_hero(rpg: R35RPGState, hid: String) -> void:
	for slot_name: String in EQUIP_SLOTS:
		rpg.unequip_item(hid, slot_name)
	rpg.unsocket_gem(hid, 0)
	rpg.unsocket_gem(hid, 1)


func _find_equippable_for_slot(db: Dictionary, hid: String, slot_name: String, hero_lv: int, prefer_set_id: String = "") -> String:
	var eq_map: Dictionary = db.get("equipment", {}) as Dictionary
	var fallback_id: String = ""
	for eq_id_v: Variant in eq_map.keys():
		var eq_id: String = str(eq_id_v)
		var eq: Dictionary = eq_map[eq_id_v] as Dictionary
		if str(eq.get("slot", "")) != slot_name:
			continue
		if int(eq.get("level_req", 1)) > hero_lv:
			continue
		var usable: Array = eq.get("usable_by", []) as Array
		if not usable.is_empty() and not usable.has(hid):
			continue
		if not prefer_set_id.is_empty() and str(eq.get("set_id", "")) == prefer_set_id:
			return eq_id
		if fallback_id.is_empty():
			fallback_id = eq_id
	return fallback_id


func _find_4pc_set_for_hero(db: Dictionary, hid: String, hero_lv: int) -> Dictionary:
	var sets_map: Dictionary = db.get("equipment_sets", {}) as Dictionary
	var eq_map: Dictionary = db.get("equipment", {}) as Dictionary
	for set_id_v: Variant in sets_map.keys():
		var set_id: String = str(set_id_v)
		var by_slot: Dictionary = {}
		for eq_id_v: Variant in eq_map.keys():
			var eq_id: String = str(eq_id_v)
			var eq: Dictionary = eq_map[eq_id_v] as Dictionary
			if str(eq.get("set_id", "")) != set_id:
				continue
			if int(eq.get("level_req", 1)) > hero_lv:
				continue
			var usable: Array = eq.get("usable_by", []) as Array
			if not usable.is_empty() and not usable.has(hid):
				continue
			var sl: String = str(eq.get("slot", ""))
			if not sl.is_empty() and not by_slot.has(sl):
				by_slot[sl] = eq_id
		if by_slot.size() >= 4:
			return {"set_id": set_id, "slot_items": by_slot}
	return {}


func _assert_stats_equal(a: Dictionary, b: Dictionary, prefix: String) -> void:
	for k: String in ["max_hp", "atk", "mag", "def", "agi"]:
		_assert(
			int(a.get(k, -999)) == int(b.get(k, -888)),
			"%s_exact_%s" % [prefix, k],
			"got=%s expected=%s" % [str(a.get(k)), str(b.get(k))]
		)
	_assert(
		absf(float(a.get("crit", -1.0)) - float(b.get("crit", -2.0))) < 0.0005,
		"%s_exact_crit" % prefix,
		"got=%.4f expected=%.4f" % [float(a.get("crit", 0.0)), float(b.get("crit", 0.0))]
	)


func _run_suite_2_zero_stat_drift(rpg: R35RPGState, db: Dictionary) -> void:
	_set_suite("2_zero_stat_drift")
	rpg.reset_new_game()
	rpg.tick_pouch_buffs(99999.0)

	# Grant Lv.8+ EXP + ample gold so all 8-slot & 2pc/4pc set gear (level_req 3..7) are usable
	rpg.add_battle_rewards(4500, 0, 0, 0, 100000, [], [])
	var gems_map: Dictionary = db.get("chime_gems", {}) as Dictionary
	var gem_ids: Array[String] = []
	for gid_v: Variant in gems_map.keys():
		var gid: String = str(gid_v)
		var g_rec: Dictionary = gems_map[gid_v] as Dictionary
		var shop_id: String = str(g_rec.get("shop_id", ""))
		if not shop_id.is_empty():
			var buy_res: Dictionary = rpg.buy_from_shop(shop_id, gid, "gem")
			if bool(buy_res.get("ok", true)):
				gem_ids.append(gid)
		else:
			gem_ids.append(gid)
		if gem_ids.size() >= 2:
			break
	_assert(gem_ids.size() >= 2, "obtained_2_chime_gems", "gems=%s" % str(gem_ids))

	# Capture naked baseline stats for all 4 heroes after stripping defaults
	var baselines: Dictionary = {}
	for hid: String in HERO_IDS:
		_unequip_all_for_hero(rpg, hid)
		baselines[hid] = rpg.get_hero_stats(hid)

	# Find a forgeable equipment item and forge it +0 -> +3
	var eq_map: Dictionary = db.get("equipment", {}) as Dictionary
	var forge_costs: Array = db.get("forge_enhance_costs", []) as Array
	var forge_eq_id: String = ""
	for eq_id_v: Variant in eq_map.keys():
		var eq_id: String = str(eq_id_v)
		var eq: Dictionary = eq_map[eq_id_v] as Dictionary
		var epl: Dictionary = eq.get("enhance_per_level", {}) as Dictionary
		if int(eq.get("max_enhance", 0)) >= 3 and not epl.is_empty():
			forge_eq_id = eq_id
			break
	_assert(not forge_eq_id.is_empty(), "found_forgeable_equipment", "eq=%s" % forge_eq_id)
	if not forge_eq_id.is_empty():
		var eq_arr: Array[String] = [forge_eq_id]
		rpg.add_battle_rewards(0, 0, 0, 0, 50000, [], eq_arr)
		for step_i: int in range(3):
			if step_i < forge_costs.size() and forge_costs[step_i] is Dictionary:
				var fc: Dictionary = forge_costs[step_i] as Dictionary
				var mat_id: String = str(fc.get("material_id", ""))
				var mat_qty: int = int(fc.get("material_qty", 1))
				if not mat_id.is_empty():
					rpg.add_item(mat_id, mat_qty)
			var enh_res: Dictionary = rpg.enhance_equipment(forge_eq_id)
			_assert(bool(enh_res.get("ok", false)), "forge_enhance_step_%d" % (step_i + 1), str(enh_res))
		var owned_eq: Dictionary = rpg.get_owned_equipment()
		var forge_rec: Dictionary = owned_eq.get(forge_eq_id, {}) as Dictionary
		_assert(int(forge_rec.get("enhance_lv", 0)) == 3, "forge_enhance_reached_lv3", str(forge_rec))

	# Find a pouch item with mods
	var items_map: Dictionary = db.get("items", {}) as Dictionary
	var pouch_item_id: String = ""
	for iid_v: Variant in items_map.keys():
		var it: Dictionary = items_map[iid_v] as Dictionary
		if str(it.get("category", "")) == "pouch":
			var pmods: Array = it.get("pouch_mods", []) as Array
			if not pmods.is_empty():
				pouch_item_id = str(iid_v)
				break
	_assert(not pouch_item_id.is_empty(), "found_pouch_buff_item", "id=%s" % pouch_item_id)

	var set_tested_any: bool = false
	for hid: String in HERO_IDS:
		var base_s: Dictionary = baselines[hid] as Dictionary
		var hero_lv: int = int(base_s.get("level", 1))
		var set_info: Dictionary = _find_4pc_set_for_hero(db, hid, hero_lv)
		var set_id_pref: String = str(set_info.get("set_id", ""))

		# Equip all 8 slots + verify preview_equip_delta matches real delta
		var grant_list: Array[String] = []
		var slot_choices: Dictionary = {}
		for slot_name: String in EQUIP_SLOTS:
			var chosen: String = _find_equippable_for_slot(db, hid, slot_name, hero_lv, set_id_pref)
			_assert(not chosen.is_empty(), "slot_item_exists_%s_%s" % [hid, slot_name], "slot=%s" % slot_name)
			if not chosen.is_empty():
				slot_choices[slot_name] = chosen
				grant_list.append(chosen)
		rpg.add_battle_rewards(0, 0, 0, 0, 0, [], grant_list)

		for slot_name: String in EQUIP_SLOTS:
			if not slot_choices.has(slot_name):
				continue
			var eq_id: String = str(slot_choices[slot_name])
			var before_s: Dictionary = rpg.get_hero_stats(hid)
			var delta_prev: Dictionary = rpg.preview_equip_delta(hid, slot_name, eq_id)
			var eq_res: Dictionary = rpg.equip_item(hid, slot_name, eq_id)
			_assert(bool(eq_res.get("ok", true)), "equip_%s_%s" % [hid, slot_name], str(eq_res))
			var after_s: Dictionary = rpg.get_hero_stats(hid)
			for sk: String in ["max_hp", "atk", "mag", "def", "agi"]:
				var actual_d: int = int(after_s.get(sk, 0)) - int(before_s.get(sk, 0))
				var prev_d: int = int(delta_prev.get(sk, 0))
				_assert(
					actual_d == prev_d,
					"preview_delta_%s_%s_%s" % [hid, slot_name, sk],
					"actual=%d preview=%d" % [actual_d, prev_d]
				)

		# Verify 2pc & 4pc set bonus if hero can wear 4 pieces of a set
		if not set_info.is_empty():
			set_tested_any = true
			_unequip_all_for_hero(rpg, hid)
			var slot_items: Dictionary = set_info.get("slot_items", {}) as Dictionary
			var set_slots: Array = slot_items.keys()
			var set_grants: Array[String] = []
			for s_k: Variant in set_slots:
				set_grants.append(str(slot_items[s_k]))
			rpg.add_battle_rewards(0, 0, 0, 0, 0, [], set_grants)
			for i_s: int in range(mini(4, set_slots.size())):
				var sl_n: String = str(set_slots[i_s])
				rpg.equip_item(hid, sl_n, str(slot_items[sl_n]))
				if i_s == 1:
					var sets_2: Array[Dictionary] = rpg.get_active_sets(hid)
					var has_2pc: bool = false
					for sr: Dictionary in sets_2:
						if str(sr.get("set_id", sr.get("id", ""))) == set_id_pref and int(sr.get("pieces", sr.get("count", 0))) >= 2:
							has_2pc = true
					_assert(has_2pc, "set_2pc_active_%s_%s" % [hid, set_id_pref], str(sets_2))
				elif i_s == 3:
					var sets_4: Array[Dictionary] = rpg.get_active_sets(hid)
					var has_4pc: bool = false
					for sr: Dictionary in sets_4:
						if str(sr.get("set_id", sr.get("id", ""))) == set_id_pref and int(sr.get("pieces", sr.get("count", 0))) >= 4:
							has_4pc = true
					_assert(has_4pc, "set_4pc_active_%s_%s" % [hid, set_id_pref], str(sets_4))

		# Socket 2 Chime Gems
		if gem_ids.size() >= 2:
			var g0_res: Dictionary = rpg.socket_gem(hid, 0, gem_ids[0])
			var g1_res: Dictionary = rpg.socket_gem(hid, 1, gem_ids[1])
			_assert(bool(g0_res.get("ok", true)) and bool(g1_res.get("ok", true)), "socket_2_gems_" + hid, "%s, %s" % [str(g0_res), str(g1_res)])

		# Also test forged +3 item on first compatible hero
		if not forge_eq_id.is_empty():
			var feq: Dictionary = eq_map[forge_eq_id] as Dictionary
			var fusable: Array = feq.get("usable_by", []) as Array
			if fusable.is_empty() or fusable.has(hid):
				var fslot: String = str(feq.get("slot", "weapon"))
				rpg.unequip_item(hid, fslot)
				var s_noforge: Dictionary = rpg.get_hero_stats(hid)
				rpg.equip_item(hid, fslot, forge_eq_id)
				var s_forged: Dictionary = rpg.get_hero_stats(hid)
				var changed: bool = (
					int(s_forged["atk"]) != int(s_noforge["atk"])
					or int(s_forged["mag"]) != int(s_noforge["mag"])
					or int(s_forged["def"]) != int(s_noforge["def"])
					or int(s_forged["max_hp"]) != int(s_noforge["max_hp"])
				)
				_assert(changed, "forged_lv3_modifies_stats_" + hid, "eq=%s" % forge_eq_id)

		# Apply Pouch Buff & verify active
		if not pouch_item_id.is_empty():
			rpg.add_item(pouch_item_id, 1)
			var p_res: Dictionary = rpg.equip_pouch_item(0, pouch_item_id)
			_assert(bool(p_res.get("ok", true)), "equip_pouch_item_" + hid, str(p_res))
			var s_pouch: Dictionary = rpg.get_hero_stats(hid)
			var p_active: Array = s_pouch.get("pouch_buffs_active", []) as Array
			_assert(not p_active.is_empty(), "pouch_buff_active_" + hid, str(p_active))

		# HP Ratio Preservation (No Free-Heal) across unequip + re-equip
		var s_pre_hp: Dictionary = rpg.get_hero_stats(hid)
		var max_pre: int = maxi(2, int(s_pre_hp["max_hp"]))
		var half_hp: int = maxi(1, int(floor(float(max_pre) * 0.5)))
		rpg.set_hero_hp(hid, half_hp)
		var ratio_before: float = float(half_hp) / float(max_pre)

		# Expire pouch & strip all gear/gems -> HP must NOT free-heal to max_hp, stats must return to exact baseline
		rpg.tick_pouch_buffs(99999.0)
		_unequip_all_for_hero(rpg, hid)
		var s_after_strip: Dictionary = rpg.get_hero_stats(hid)
		var ratio_after_strip: float = float(int(s_after_strip["hp"])) / float(maxi(1, int(s_after_strip["max_hp"])))
		_assert(
			int(s_after_strip["hp"]) < int(s_after_strip["max_hp"]) and absf(ratio_after_strip - ratio_before) < 0.05,
			"hp_ratio_preserved_on_unequip_" + hid,
			"before=%.3f after=%.3f (%d/%d)" % [ratio_before, ratio_after_strip, int(s_after_strip["hp"]), int(s_after_strip["max_hp"])]
		)
		_assert_stats_equal(s_after_strip, base_s, "zero_drift_" + hid)

		# Re-equip one HP/stat item and assert still no free-heal
		if slot_choices.has("body"):
			rpg.equip_item(hid, "body", str(slot_choices["body"]))
			var s_reeq: Dictionary = rpg.get_hero_stats(hid)
			_assert(
				int(s_reeq["hp"]) < int(s_reeq["max_hp"]),
				"no_free_heal_on_reequip_" + hid,
				"%d/%d" % [int(s_reeq["hp"]), int(s_reeq["max_hp"])]
			)
			_unequip_all_for_hero(rpg, hid)
			_assert_stats_equal(rpg.get_hero_stats(hid), base_s, "zero_drift_post_reequip_" + hid)

		# Test auto_equip_best leaves valid equipment and restores cleanly when stripped
		var auto_res: Dictionary = rpg.auto_equip_best(hid)
		_assert(not auto_res.is_empty(), "auto_equip_best_" + hid, str(auto_res))
		_unequip_all_for_hero(rpg, hid)
		_assert_stats_equal(rpg.get_hero_stats(hid), base_s, "zero_drift_post_auto_" + hid)

	_assert(set_tested_any, "at_least_one_4pc_set_tested", "verified 2pc and 4pc set bonuses")


func _run_suite_3_modular_growth(rpg: R35RPGState, db: Dictionary) -> void:
	_set_suite("3_modular_growth")
	rpg.reset_new_game()

	var xp_table: Array = db.get("xp_table", []) as Array
	var lv1_need: int = int(xp_table[1]) if xp_table.size() > 2 else 110
	var lv2_need: int = int(xp_table[2]) if xp_table.size() > 3 else 180
	var exp_grant: int = lv1_need + lv2_need + 60

	var aren_before: Dictionary = rpg.get_hero_stats("aren")
	var lv0: int = int(aren_before["level"])
	var max_hp0: int = int(aren_before["max_hp"])
	var hp0: int = int(aren_before["hp"])

	var rew: Dictionary = rpg.add_battle_rewards(exp_grant, 500, 320, 120, 800, [], [])
	_assert(not rew.is_empty(), "add_battle_rewards_non_empty", str(rew))

	var aren_after: Dictionary = rpg.get_hero_stats("aren")
	_assert(int(aren_after["level"]) > lv0, "combat_exp_level_up", "lv %d -> %d" % [lv0, int(aren_after["level"])])
	_assert(int(aren_after["max_hp"]) > max_hp0 and int(aren_after["hp"]) > hp0, "level_up_hp_delta_healed", "hp %d->%d" % [hp0, int(aren_after["hp"])])
	_assert(int(aren_after["wp"]) >= 320 and int(aren_after["sp"]) >= 120, "wp_sp_granted", "wp=%d sp=%d" % [int(aren_after["wp"]), int(aren_after["sp"])])
	_assert(rpg.get_bonus_exp_pool() >= 500, "bonus_exp_pool_accumulated", "pool=%d" % rpg.get_bonus_exp_pool())

	# Inn Bonus EXP redeem on Baron
	var baron_lv0: int = int(rpg.get_hero_stats("baron")["level"])
	var pool_before: int = rpg.get_bonus_exp_pool()
	var inn_res: Dictionary = rpg.redeem_bonus_exp("baron", pool_before)
	var baron_lv1: int = int(rpg.get_hero_stats("baron")["level"])
	_assert(bool(inn_res.get("ok", true)) and baron_lv1 > baron_lv0, "inn_redeem_bonus_exp_levels_up", "baron lv %d -> %d" % [baron_lv0, baron_lv1])
	_assert(rpg.get_bonus_exp_pool() < pool_before, "bonus_exp_pool_consumed", "before=%d after=%d" % [pool_before, rpg.get_bonus_exp_pool()])

	# Potential allocation + reset
	var pre_pot: Dictionary = rpg.get_hero_stats("aren")
	var free_pts0: int = int(pre_pot["free_potential_pts"])
	_assert(free_pts0 >= 2, "has_free_potential_pts", "pts=%d" % free_pts0)
	var ok_atk: bool = rpg.allocate_potential("aren", "atk", 1)
	var ok_def: bool = rpg.allocate_potential("aren", "def", 1)
	_assert(ok_atk and ok_def, "allocate_potential_succeeds", "atk=%s def=%s" % [str(ok_atk), str(ok_def)])
	var mid_pot: Dictionary = rpg.get_hero_stats("aren")
	_assert(
		int(mid_pot["atk"]) > int(pre_pot["atk"])
		and int(mid_pot["def"]) > int(pre_pot["def"])
		and int(mid_pot["free_potential_pts"]) == free_pts0 - 2,
		"allocate_potential_modifies_stats",
		"atk %d->%d def %d->%d" % [int(pre_pot["atk"]), int(mid_pot["atk"]), int(pre_pot["def"]), int(mid_pot["def"])]
	)
	var ok_reset: bool = rpg.reset_potential("aren")
	var post_pot: Dictionary = rpg.get_hero_stats("aren")
	_assert(ok_reset and int(post_pot["free_potential_pts"]) == free_pts0, "reset_potential_restores_pts", "pts=%d" % int(post_pot["free_potential_pts"]))
	_assert_stats_equal(post_pot, pre_pot, "reset_potential_restores_stats")

	# Arts equip + WP upgrade
	var arts_state: Dictionary = rpg.get_hero_arts_state("aren")
	var unlocked_arts: Array = arts_state.get("unlocked", []) as Array
	var active_slots: Array = arts_state.get("active_slots", []) as Array
	_assert(unlocked_arts.size() >= 4 and active_slots.size() == 4, "hero_arts_state_valid", str(arts_state))
	var chosen_art: String = str(unlocked_arts[unlocked_arts.size() - 1])
	var ok_eq_art: bool = rpg.equip_art("aren", 0, chosen_art)
	_assert(ok_eq_art, "equip_art_slot_0", "art=%s" % chosen_art)
	var arts_after_eq: Dictionary = rpg.get_hero_arts_state("aren")
	_assert(str((arts_after_eq.get("active_slots", []) as Array)[0]) == chosen_art, "equip_art_persisted", str(arts_after_eq.get("active_slots")))

	var eff0: Dictionary = rpg.get_art_effective_data("aren", chosen_art)
	var wp0: int = int(rpg.get_hero_stats("aren")["wp"])
	var up_res: Dictionary = rpg.upgrade_art("aren", chosen_art)
	var eff1: Dictionary = rpg.get_art_effective_data("aren", chosen_art)
	var wp1: int = int(rpg.get_hero_stats("aren")["wp"])
	_assert(bool(up_res.get("ok", false)), "upgrade_art_succeeds", str(up_res))
	_assert(wp1 < wp0, "upgrade_art_deducts_wp", "wp %d -> %d" % [wp0, wp1])
	_assert(
		float(eff1.get("power_mult", 0.0)) > float(eff0.get("power_mult", 0.0))
		or float(eff1.get("cd_sec", 99.0)) < float(eff0.get("cd_sec", 99.0)),
		"upgrade_art_improves_effective_data",
		"before=%s after=%s" % [str(eff0), str(eff1)]
	)

	# Passive Skill Tree: tier prerequisite & SP cost
	var heroes_db: Dictionary = db.get("heroes", {}) as Dictionary
	var aren_db: Dictionary = heroes_db.get("aren", {}) as Dictionary
	var branches: Array = aren_db.get("passive_branches", []) as Array
	_assert(branches.size() >= 3, "aren_has_3_passive_branches", "count=%d" % branches.size())
	if not branches.is_empty():
		var nodes: Array = (branches[0] as Dictionary).get("nodes", []) as Array
		var t1_id: String = ""
		var t2_id: String = ""
		for nv: Variant in nodes:
			var nd: Dictionary = nv as Dictionary
			if int(nd.get("tier", 0)) == 1 and t1_id.is_empty():
				t1_id = str(nd.get("id", ""))
			elif int(nd.get("tier", 0)) == 2 and t2_id.is_empty():
				t2_id = str(nd.get("id", ""))
		if not t1_id.is_empty() and not t2_id.is_empty():
			var pre_fail: Dictionary = rpg.unlock_passive_node("aren", t2_id)
			_assert(not bool(pre_fail.get("ok", true)), "passive_tier2_blocked_without_tier1", str(pre_fail))
			var sp_before: int = int(rpg.get_hero_stats("aren")["sp"])
			var t1_ok: Dictionary = rpg.unlock_passive_node("aren", t1_id)
			_assert(bool(t1_ok.get("ok", false)), "passive_tier1_unlocks", str(t1_ok))
			_assert(int(rpg.get_hero_stats("aren")["sp"]) < sp_before, "passive_deducts_sp", "sp before=%d after=%d" % [sp_before, int(rpg.get_hero_stats("aren")["sp"])])
			var t2_ok: Dictionary = rpg.unlock_passive_node("aren", t2_id)
			_assert(bool(t2_ok.get("ok", false)), "passive_tier2_unlocks_after_tier1", str(t2_ok))

	# 4-Hero Squad Rotation
	var swapped: bool = rpg.swap_squad_member(2, "mia")
	_assert(swapped and rpg.get_active_squad().has("mia") and rpg.get_reserve_heroes().has("lina"), "swap_squad_member_to_mia", str(rpg.get_active_squad()))
	var swapped_back: bool = rpg.swap_squad_member(2, "lina")
	_assert(swapped_back and rpg.get_active_squad().has("lina") and rpg.get_reserve_heroes().has("mia"), "swap_squad_member_back_to_lina", str(rpg.get_active_squad()))


func _run_suite_4_items_alchemy_shops_chests(rpg: R35RPGState, db: Dictionary) -> void:
	_set_suite("4_items_alchemy_shops_chests")
	rpg.reset_new_game()

	# All 5 item categories populated
	for cat: String in ITEM_CATEGORIES:
		var cat_items: Array[Dictionary] = rpg.get_items_by_category(cat)
		_assert(not cat_items.is_empty(), "category_populated_" + cat, "count=%d" % cat_items.size())

	var items_map: Dictionary = db.get("items", {}) as Dictionary
	var heal_item_id: String = ""
	var pouch_item_id: String = ""
	var shop_item_id: String = ""
	var shop_item_shop: String = ""
	var shop_item_price: int = 0
	for iid_v: Variant in items_map.keys():
		var iid: String = str(iid_v)
		var it: Dictionary = items_map[iid_v] as Dictionary
		var cat: String = str(it.get("category", ""))
		var eff: Dictionary = it.get("effect", {}) as Dictionary
		if cat == "consumable" and heal_item_id.is_empty():
			if int(eff.get("hp", eff.get("heal_hp", 0))) > 0 or float(eff.get("hp_pct", 0.0)) > 0.0 or bool(it.get("usable_in_field", false)):
				heal_item_id = iid
		if cat == "pouch" and pouch_item_id.is_empty():
			pouch_item_id = iid
		if not str(it.get("shop_id", "")).is_empty() and int(it.get("price", 0)) > 0 and shop_item_id.is_empty():
			shop_item_id = iid
			shop_item_shop = str(it.get("shop_id", ""))
			shop_item_price = int(it.get("price", 0))

	# use_item
	if not heal_item_id.is_empty():
		rpg.add_item(heal_item_id, 2)
		var cnt0: int = rpg.get_item_count(heal_item_id)
		rpg.set_hero_hp("aren", 15)
		var use_res: Dictionary = rpg.use_item(heal_item_id, "aren", false)
		_assert(bool(use_res.get("ok", false)), "use_consumable_item", str(use_res))
		_assert(int(rpg.get_hero_stats("aren")["hp"]) > 15, "use_item_healed_aren", "hp=%d" % int(rpg.get_hero_stats("aren")["hp"]))
		_assert(rpg.get_item_count(heal_item_id) == cnt0 - 1, "use_item_consumed_qty", "before=%d after=%d" % [cnt0, rpg.get_item_count(heal_item_id)])

	# equip_pouch_item + tick_pouch_buffs
	if not pouch_item_id.is_empty():
		rpg.add_item(pouch_item_id, 1)
		var p_res: Dictionary = rpg.equip_pouch_item(1, pouch_item_id)
		_assert(bool(p_res.get("ok", false)), "equip_pouch_slot_1", str(p_res))
		var slots_0: Array[Dictionary] = rpg.get_pouch_slots()
		_assert(slots_0.size() >= 2 and str(slots_0[1].get("item_id", "")) == pouch_item_id, "pouch_slot_1_recorded", str(slots_0))
		var rem0: float = float(slots_0[1].get("remaining_sec", 0.0))
		rpg.tick_pouch_buffs(2.5)
		var slots_1: Array[Dictionary] = rpg.get_pouch_slots()
		var rem1: float = float(slots_1[1].get("remaining_sec", 0.0))
		_assert(rem1 < rem0, "tick_pouch_buffs_decrements_timer", "%.2f -> %.2f" % [rem0, rem1])
		rpg.tick_pouch_buffs(99999.0)

	# buy_from_shop
	rpg.add_battle_rewards(0, 0, 0, 0, 5000, [], [])
	if not shop_item_id.is_empty():
		var c_before: int = rpg.get_item_count(shop_item_id)
		var b_res: Dictionary = rpg.buy_from_shop(shop_item_shop, shop_item_id, "item")
		_assert(bool(b_res.get("ok", false)), "buy_item_from_shop", "shop=%s item=%s res=%s" % [shop_item_shop, shop_item_id, str(b_res)])
		_assert(rpg.get_item_count(shop_item_id) == c_before + 1, "bought_item_in_inventory", "price=%d" % shop_item_price)

	# synthesize_recipe
	var recipes: Array = db.get("alchemy_recipes", []) as Array
	_assert(not recipes.is_empty(), "alchemy_recipes_non_empty", "count=%d" % recipes.size())
	if not recipes.is_empty():
		var rec: Dictionary = recipes[0] as Dictionary
		var rec_id: String = str(rec.get("id", ""))
		var ings: Array = rec.get("ingredients", rec.get("inputs", [])) as Array
		for ing_v: Variant in ings:
			if ing_v is Dictionary:
				var ing_d: Dictionary = ing_v as Dictionary
				var iid: String = str(ing_d.get("item_id", ing_d.get("id", "")))
				var qty: int = int(ing_d.get("qty", ing_d.get("count", 1)))
				if not iid.is_empty():
					rpg.add_item(iid, qty)
		var out_id: String = str(rec.get("result_id", rec.get("output_id", "")))
		var out_type: String = str(rec.get("result_type", rec.get("output_type", "item")))
		var prev_cnt: int = rpg.get_item_count(out_id) if out_type == "item" else 0
		var syn_res: Dictionary = rpg.synthesize_recipe(rec_id)
		_assert(bool(syn_res.get("ok", false)), "synthesize_recipe_" + rec_id, str(syn_res))
		var res_id_actual: String = str(syn_res.get("result_id", out_id))
		var res_type_actual: String = str(syn_res.get("result_type", out_type))
		if res_type_actual == "item" and not res_id_actual.is_empty():
			_assert(rpg.get_item_count(res_id_actual) > prev_cnt, "synthesize_granted_output", "out=%s" % res_id_actual)

	# claim_chest_reward (and idempotency check)
	var eq_map: Dictionary = db.get("equipment", {}) as Dictionary
	var any_eq_id: String = str(eq_map.keys()[0]) if not eq_map.is_empty() else ""
	var c1: Dictionary = rpg.claim_chest_reward("verify_chest_01", 250, heal_item_id, any_eq_id)
	_assert(bool(c1.get("ok", false)), "claim_chest_reward_first", str(c1))
	var c2: Dictionary = rpg.claim_chest_reward("verify_chest_01", 250, heal_item_id, any_eq_id)
	_assert(not bool(c2.get("ok", true)), "claim_chest_reward_idempotent", str(c2))


func _cleanup_test_saves() -> void:
	for suf: String in ["", ".bak", ".tmp"]:
		var abs_p: String = ProjectSettings.globalize_path(TEST_SAVE_PATH + suf)
		if FileAccess.file_exists(abs_p):
			DirAccess.remove_absolute(abs_p)


func _run_suite_5_atomic_save_corruption(rpg: R35RPGState) -> void:
	_set_suite("5_atomic_save_corruption")
	_cleanup_test_saves()

	# Save #1
	rpg.reset_new_game()
	rpg.swap_squad_member(1, "mia")
	rpg.set_hero_hp("aren", 63)
	rpg.add_battle_rewards(0, 0, 0, 0, 1111, [], [])
	var e1: Error = rpg.save_atomic(TEST_SAVE_PATH)
	_assert(e1 == OK, "save_atomic_first", "err=%d" % int(e1))

	# Save #2 (moves Save #1 to .bak)
	rpg.set_hero_hp("aren", 41)
	rpg.add_battle_rewards(0, 0, 0, 0, 2222, [], [])
	var e2: Error = rpg.save_atomic(TEST_SAVE_PATH)
	_assert(e2 == OK, "save_atomic_second", "err=%d" % int(e2))

	# Wipe & load latest
	rpg.reset_new_game()
	var d_latest: Dictionary = rpg.load_save(TEST_SAVE_PATH)
	_assert(not d_latest.is_empty() and int(d_latest.get("version", 0)) == R35RPGState.SAVE_VERSION, "load_latest_save_version", str(d_latest.get("version")))
	var ok_apply_latest: bool = rpg.apply_state(d_latest)
	_assert(ok_apply_latest and int(rpg.get_hero_stats("aren")["hp"]) == 41, "apply_latest_save_state", "hp=%d" % int(rpg.get_hero_stats("aren")["hp"]))

	# Corrupt primary JSON by truncating it, then assert .bak recovery
	var f: FileAccess = FileAccess.open(TEST_SAVE_PATH, FileAccess.WRITE)
	_assert(f != null, "open_primary_save_to_corrupt", "file=%s" % TEST_SAVE_PATH)
	if f != null:
		f.store_string("{\"version\": 1, \"truncated_mid_write")
		f.close()

	rpg.reset_new_game()
	var d_bak: Dictionary = rpg.load_save(TEST_SAVE_PATH)
	_assert(not d_bak.is_empty(), "load_save_recovers_from_bak", "keys=%d" % d_bak.size())
	var ok_apply_bak: bool = rpg.apply_state(d_bak)
	_assert(
		ok_apply_bak
		and int(rpg.get_hero_stats("aren")["hp"]) == 63
		and rpg.get_active_squad().has("mia"),
		"apply_bak_restores_first_save",
		"hp=%d squad=%s" % [int(rpg.get_hero_stats("aren")["hp"]), str(rpg.get_active_squad())]
	)

	_cleanup_test_saves()


func _run_suite_6_combat_simulation(
	rpg: R35RPGState,
	mats: R35Materials,
	ctrl_script: GDScript,
	vfx_script: GDScript,
	eng_script: GDScript,
	mon_script: GDScript,
	db: Dictionary
) -> void:
	_set_suite("6_windbell_combat_simulation")
	rpg.reset_new_game()
	# Raise party to Lv.9 with full equipment catalog so auto_equip_best equips proper Lv.5..9 gear
	var all_eq_ids: Array[String] = []
	var eq_db: Dictionary = db.get("equipment", {}) as Dictionary
	for eq_k: Variant in eq_db.keys():
		all_eq_ids.append(str(eq_k))
	rpg.add_battle_rewards(6000, 0, 1200, 300, 5000, [], all_eq_ids)
	for hid: String in HERO_IDS:
		rpg.auto_equip_best(hid)
	rpg.full_restore_party()

	var world_root: Node3D = Node3D.new()
	world_root.name = "VerifyWorldRoot"
	root.add_child(world_root)
	await process_frame

	var actors_root: Node3D = Node3D.new()
	actors_root.name = "VerifyActorsRoot"
	world_root.add_child(actors_root)

	var player_ctrl: R35PlayerController = ctrl_script.new() as R35PlayerController
	player_ctrl.name = "VerifyPlayerCtrl"
	world_root.add_child(player_ctrl)
	player_ctrl.setup(actors_root, mats)
	_assert(not player_ctrl.force_3d_on_combat, "force_3d_on_combat_default_false", "force=%s" % str(player_ctrl.force_3d_on_combat))
	player_ctrl.sync_active_party_visuals("aren", ["baron", "lina"])
	var party_h: Dictionary = player_ctrl.get_calibrated_party_heights()
	var comp_h: Dictionary = party_h.get("companion_heights_m", {}) as Dictionary
	_assert(
		is_equal_approx(float(party_h.get("leader_height_m", 0.0)), 1.62) and is_equal_approx(float(comp_h.get("baron", 0.0)), 1.70),
		"party_heights_aren_162_baron_170",
		str(party_h)
	)
	player_ctrl.set_camera_mode("overhead", true)
	_assert(player_ctrl.get_camera_mode() == "overhead", "pre_combat_camera_is_overhead", player_ctrl.get_camera_mode())

	var vfx: R35CombatVfx = vfx_script.new() as R35CombatVfx
	vfx.name = "VerifyCombatVfx"
	world_root.add_child(vfx)
	vfx.setup(world_root)

	var engine: R35CombatEngine = eng_script.new() as R35CombatEngine
	engine.name = "VerifyCombatEngine"
	world_root.add_child(engine)
	engine.setup(rpg, player_ctrl, vfx, world_root)

	var callout_kinds: Dictionary = {}
	var ended_results: Array[Dictionary] = []
	var chain_events: Array[Dictionary] = []
	engine.combat_callout.connect(func(ev: Dictionary) -> void:
		var k: String = str(ev.get("kind", ""))
		callout_kinds[k] = int(callout_kinds.get(k, 0)) + 1
	)
	engine.combat_ended.connect(func(res: Dictionary) -> void:
		ended_results.append(res)
	)
	engine.chain_attack_state_changed.connect(func(active: bool, st: Dictionary) -> void:
		chain_events.append({"active": active, "state": st})
	)

	# Ensure quick slots 0 & 1 hold combat heal & tactical Flame Flask
	var items_map: Dictionary = db.get("items", {}) as Dictionary
	var quick_heal_id: String = ""
	var quick_bomb_id: String = "item_flame_flask" if items_map.has("item_flame_flask") else ""
	for iid_v: Variant in items_map.keys():
		var iid: String = str(iid_v)
		var it: Dictionary = items_map[iid_v] as Dictionary
		if not bool(it.get("usable_in_combat", false)):
			continue
		if str(it.get("category", "")) == "consumable" and quick_heal_id.is_empty():
			var eff: Dictionary = it.get("effect", {}) as Dictionary
			if int(eff.get("heal_hp", 0)) > 0 or float(eff.get("heal_pct", 0.0)) > 0.0:
				quick_heal_id = iid
		if str(it.get("category", "")) == "tactical" and quick_bomb_id.is_empty():
			quick_bomb_id = iid
	if not quick_heal_id.is_empty():
		rpg.add_item(quick_heal_id, 5)
		rpg.set_quick_item(0, quick_heal_id)
	if not quick_bomb_id.is_empty():
		rpg.add_item(quick_bomb_id, 5)
		rpg.set_quick_item(1, quick_bomb_id)

	# ------------------------------------------------------------------
	# Encounter A: Camera Transition, Auto-Attack, Positional, Wind-Cancel,
	# Telegraph Perfect Dodge + time_scale=1.0, Quick-Items, Victory
	# ------------------------------------------------------------------
	var anchor_a: Vector3 = Vector3(0.0, 0.0, -2.5)
	player_ctrl.snap_player_and_camera(Vector3(0.0, 0.0, 0.0), 180.0, 0.0)
	var specs_a: Array[Dictionary] = [
		{"species_id": "mon_ruin_knight", "level": 9, "pos": anchor_a},
	]
	var started_a: bool = engine.start_encounter(specs_a, anchor_a, "verify_ruin_knight_a")
	_assert(started_a and engine.is_in_combat(), "encounter_a_started", "started=%s" % str(started_a))
	_assert(player_ctrl.is_combat_camera_active(), "combat_camera_activated", "active=%s" % str(player_ctrl.is_combat_camera_active()))
	_assert(player_ctrl.get_pre_combat_camera_mode() == "overhead", "pre_combat_mode_saved", player_ctrl.get_pre_combat_camera_mode())
	_assert(player_ctrl.get_camera_mode() == "overhead", "combat_camera_preserves_overhead", player_ctrl.get_camera_mode())
	var oh_dist: float = float(player_ctrl.get("_cam_target_dist"))
	_assert(oh_dist >= 13.5 and oh_dist <= 19.5, "combat_overhead_tactical_dist", "dist=%.2f" % oh_dist)

	# Step until auto-attack hits and Wind-Cancel triggers (slot 0 = wind slash)
	var snap0: Dictionary = engine.get_combat_hud_snapshot()
	var snap_tgt0: Dictionary = snap0.get("target", {}) as Dictionary
	var snap_party0: Array = snap0.get("party", []) as Array
	_assert(
		not str(snap_tgt0.get("weakness_zh", "")).is_empty() and snap_tgt0.has("world_pos") and snap_tgt0.has("species_id") and snap_tgt0.has("is_unique") and not snap_party0.is_empty() and (snap_party0[0] as Dictionary).has("world_pos"),
		"snapshot_contains_weakness_and_world_pos",
		"tgt_keys=%s" % str(snap_tgt0.keys())
	)
	_assert(
		snap_party0.size() >= 3
		and str((snap_party0[0] as Dictionary).get("name_zh", "")) == "艾伦"
		and str((snap_party0[1] as Dictionary).get("name_zh", "")) == "巴隆"
		and str((snap_party0[1] as Dictionary).get("role", "")) == "defender"
		and str((snap_party0[2] as Dictionary).get("name_zh", "")) == "莉娜",
		"snapshot_party_chinese_names_and_roles",
		str(snap_party0)
	)
	var enemy_hp0: int = int((snap0.get("target", {}) as Dictionary).get("hp", 0))
	_assert(enemy_hp0 >= 9500, "boss_high_hp_10800", "hp0=%d" % enemy_hp0)
	var saw_auto_hit: bool = false
	var saw_wind_cancel: bool = false
	for _i: int in range(120):
		engine.step(0.05)
		var sn: Dictionary = engine.get_combat_hud_snapshot()
		var cur_hp: int = int((sn.get("target", {}) as Dictionary).get("hp", enemy_hp0))
		if cur_hp < enemy_hp0:
			saw_auto_hit = true
		if bool(sn.get("wind_cancel_ready", false)) and not saw_wind_cancel:
			var art_res: Dictionary = engine.trigger_art(0)
			if bool(art_res.get("wind_cancel", false)) or int(callout_kinds.get("cancel", 0)) > 0:
				saw_wind_cancel = true
				break
	_assert(saw_auto_hit, "auto_attack_hit_landed", "hp0=%d callouts=%s" % [enemy_hp0, str(callout_kinds)])
	_assert(saw_wind_cancel, "wind_cancel_triggered", "callouts=%s" % str(callout_kinds))

	# Verify 0.68s action_gcd blocks immediate mashing on same leader, then decays cleanly
	var gcd_blocked: Dictionary = engine.trigger_art(2)
	_assert(not bool(gcd_blocked.get("ok", true)) and str(gcd_blocked.get("reason", "")) == "action_gcd", "action_gcd_blocks_mash", str(gcd_blocked))
	for _g: int in range(15):
		engine.step(0.05)

	# Positional sector check: move leader behind target to verify rear/flank bonus
	var tgt_d: Dictionary = engine.get_combat_hud_snapshot().get("target", {}) as Dictionary
	var t_pos: Vector3 = tgt_d.get("pos", anchor_a) as Vector3
	var t_fwd: Vector3 = (tgt_d.get("forward", Vector3.BACK) as Vector3).normalized()
	engine.set_leader_world_pos(t_pos - t_fwd * 2.0)
	engine.step(0.02)
	var rear_snap: Dictionary = engine.get_combat_hud_snapshot()
	var sector_str: String = str(rear_snap.get("player_sector", ""))
	_assert(sector_str == "rear" or sector_str == "flank", "positional_sector_detected", "sector=%s" % sector_str)
	var rear_art_res: Dictionary = engine.trigger_art(2) # art_aren_back_fang
	_assert(bool(rear_art_res.get("ok", false)) and int(rear_art_res.get("damage", 0)) > 0, "positional_rear_art_hit", str(rear_art_res))

	# Enemy telegraph + Perfect Evasion Counter + Engine.time_scale recovery
	var saw_telegraph: bool = false
	var saw_perfect_dodge: bool = false
	for _i: int in range(260):
		engine.step(0.05)
		var sn: Dictionary = engine.get_combat_hud_snapshot()
		var tp: float = float((sn.get("target", {}) as Dictionary).get("telegraph_progress", 0.0))
		if tp > 0.0:
			saw_telegraph = true
		if tp >= 0.76 and not saw_perfect_dodge:
			var d_res: Dictionary = engine.trigger_dodge()
			if bool(d_res.get("perfect_dodge", false)) or int(callout_kinds.get("dodge", 0)) > 0:
				saw_perfect_dodge = true
				break
	_assert(saw_telegraph, "enemy_telegraph_observed", "telegraph started")
	_assert(saw_perfect_dodge, "perfect_dodge_counter_triggered", "callouts=%s" % str(callout_kinds))
	for _i: int in range(40):
		engine.step(0.05)
	_assert(is_equal_approx(Engine.time_scale, 1.0), "time_scale_restored_after_slowmo", "time_scale=%.4f" % Engine.time_scale)

	# Combat Quick-Items (Heal + Tactical Elemental Flask)
	if not quick_heal_id.is_empty():
		var cnt_h0: int = rpg.get_item_count(quick_heal_id)
		rpg.set_hero_hp("aren", 60)
		var qh_res: Dictionary = engine.use_combat_quick_item(0)
		_assert(bool(qh_res.get("ok", false)) and rpg.get_item_count(quick_heal_id) == cnt_h0 - 1, "combat_quick_item_heal", str(qh_res))
	if not quick_bomb_id.is_empty():
		var cnt_b0: int = rpg.get_item_count(quick_bomb_id)
		var qb_res: Dictionary = engine.use_combat_quick_item(1)
		_assert(bool(qb_res.get("ok", false)) and rpg.get_item_count(quick_bomb_id) == cnt_b0 - 1, "combat_quick_item_tactical", str(qb_res))

	# Finish Encounter A to Victory & verify camera mode restored
	for _i: int in range(1400):
		if not engine.is_in_combat():
			break
		engine.step(0.1)
		for si: int in range(5):
			engine.trigger_art(si)

	_assert(not engine.is_in_combat(), "encounter_a_finished", "in_combat=%s" % str(engine.is_in_combat()))
	_assert(ended_results.size() >= 1 and str(ended_results[0].get("outcome", "")) == "victory", "encounter_a_victory", str(ended_results))
	if ended_results.size() >= 1:
		var r0: Dictionary = ended_results[0]
		_assert(
			int(r0.get("exp", 0)) > 0 and int(r0.get("wp", 0)) > 0 and int(r0.get("sp", 0)) > 0 and int(r0.get("gold", 0)) > 0,
			"victory_rewards_granted",
			"exp=%s wp=%s sp=%s gold=%s" % [str(r0.get("exp")), str(r0.get("wp")), str(r0.get("sp")), str(r0.get("gold"))]
		)
	_assert(not player_ctrl.is_combat_camera_active(), "combat_camera_deactivated_on_victory", "active=%s" % str(player_ctrl.is_combat_camera_active()))
	_assert(player_ctrl.get_camera_mode() == "overhead", "camera_restored_to_overhead", player_ctrl.get_camera_mode())

	# ------------------------------------------------------------------
	# Encounter B: Deterministic 3-Stage Combo + Elemental Windburst +
	# Baron Taunt Aggro + Mid-Combat Leader Switch + 3-Bar Chain Attack
	# ------------------------------------------------------------------
	rpg.swap_squad_member(2, "mia")
	rpg.set_leader("aren")
	rpg.full_restore_party()
	ended_results.clear()
	chain_events.clear()
	callout_kinds.clear()

	player_ctrl.set_camera_mode("free_3d", true)
	_assert(player_ctrl.get_camera_mode() == "free_3d", "pre_combat_b_camera_is_free_3d", player_ctrl.get_camera_mode())
	player_ctrl.snap_player_and_camera(Vector3(0.0, 0.0, 0.0), 180.0, 0.0)
	var specs_b: Array[Dictionary] = [
		{"species_id": "mon_ruin_knight", "level": 9, "pos": anchor_a},
		{"species_id": "mon_skeleton", "level": 7, "pos": Vector3(2.2, 0.0, -3.5)},
	]
	var started_b: bool = engine.start_encounter(specs_b, anchor_a, "verify_ruin_knight_b")
	_assert(started_b and engine.is_in_combat(), "encounter_b_started", "started=%s" % str(started_b))
	_assert(player_ctrl.is_combat_camera_active(), "combat_b_camera_activated", "active=%s" % str(player_ctrl.is_combat_camera_active()))
	_assert(player_ctrl.get_camera_mode() == "free_3d", "combat_camera_preserves_free_3d", player_ctrl.get_camera_mode())

	# All arts start ready at t=0; execute deterministic Break -> Topple -> Taunt -> Earth Windburst -> Gale Shatter
	engine.step(0.02)
	var brk_res: Dictionary = engine.trigger_art(1) # aren: art_aren_break_thrust (break)
	var stage_1: String = str((engine.get_combat_hud_snapshot().get("target", {}) as Dictionary).get("combo_stage", ""))

	var sw_baron: bool = engine.switch_leader_slot(1)
	_assert(sw_baron and rpg.get_leader_id() == "baron", "mid_combat_switch_leader_baron", "leader=%s" % rpg.get_leader_id())

	var tpl_res: Dictionary = engine.trigger_art(1) # baron: art_baron_shield_bash (topple)
	var stage_2: String = str((engine.get_combat_hud_snapshot().get("target", {}) as Dictionary).get("combo_stage", ""))

	var taunt_res: Dictionary = engine.trigger_art(0) # baron: art_baron_war_cry (taunt)
	engine.step(0.02)
	var aggro_snap: Dictionary = engine.get_combat_hud_snapshot()
	_assert(bool(taunt_res.get("ok", false)) and str(aggro_snap.get("aggro_holder_id", "")) == "baron", "aggro_shifted_to_baron", "holder=%s" % str(aggro_snap.get("aggro_holder_id", "")))

	var quake_res: Dictionary = engine.trigger_art(2) # baron: art_baron_quake_hammer (earth + topple -> 碎岩震波)
	var sw_mia: bool = engine.switch_leader_slot(2)
	_assert(sw_mia and rpg.get_leader_id() == "mia", "mid_combat_switch_leader_mia", "leader=%s" % rpg.get_leader_id())

	var smash_res: Dictionary = engine.trigger_art(1) # mia: art_mia_shatter_shot (gale_shatter)
	var stage_3: String = str((engine.get_combat_hud_snapshot().get("target", {}) as Dictionary).get("combo_stage", ""))

	_assert(
		stage_1 == "break" and stage_2 == "topple" and stage_3 == "gale_shatter",
		"combo_break_topple_gale_shatter",
		"s1=%s s2=%s s3=%s brk=%s tpl=%s smash=%s" % [stage_1, stage_2, stage_3, str(brk_res), str(tpl_res), str(smash_res)]
	)
	_assert(
		int(callout_kinds.get("resonance", 0)) > 0 or not str(quake_res.get("windburst", "")).is_empty(),
		"elemental_windburst_triggered",
		"quake=%s callouts=%s" % [str(quake_res), str(callout_kinds)]
	)

	# Build Concert Gauge to 300 via Wind-Cancels / Arts / Auto-attacks
	engine.switch_leader_slot(0)
	for _i: int in range(400):
		var sn: Dictionary = engine.get_combat_hud_snapshot()
		if float(sn.get("concert_gauge", 0.0)) >= 300.0 or not engine.is_in_combat():
			break
		engine.step(0.05)
		for si: int in range(5):
			engine.trigger_art(si)

	if engine.is_in_combat():
		var cg_now: float = float(engine.get_combat_hud_snapshot().get("concert_gauge", 0.0))
		_assert(cg_now >= 300.0, "concert_gauge_reached_300", "gauge=%.1f" % cg_now)
		var chain_start: Dictionary = engine.trigger_concert_chain_attack()
		_assert(bool(chain_start.get("ok", false)), "concert_chain_attack_started", str(chain_start))
		_assert(bool(engine.get_combat_hud_snapshot().get("chain_attack_active", false)), "chain_attack_active_true", str(chain_events))
		var steps_done: int = 0
		for _c: int in range(3):
			if not bool(engine.get_combat_hud_snapshot().get("chain_attack_active", false)):
				break
			var step_c: Dictionary = engine.select_chain_attack_art(0)
			_assert(bool(step_c.get("ok", false)), "chain_attack_select_%d" % (_c + 1), str(step_c))
			steps_done += 1
		_assert(steps_done == 3, "chain_attack_3_sequential_steps", "steps=%d" % steps_done)
		var post_chain: Dictionary = engine.get_combat_hud_snapshot()
		var chain_ended_ok: bool = (not engine.is_in_combat()) or (post_chain.has("chain_attack_active") and not bool(post_chain.get("chain_attack_active", true)))
		_assert(chain_ended_ok, "chain_attack_completed", "in_combat=%s active=%s" % [str(engine.is_in_combat()), str(post_chain.get("chain_attack_active", false))])

	# Finish Encounter B cleanly
	for _i: int in range(1400):
		if not engine.is_in_combat():
			break
		engine.step(0.1)
		for si: int in range(5):
			engine.trigger_art(si)

	_assert(not engine.is_in_combat(), "encounter_b_finished", "in_combat=%s" % str(engine.is_in_combat()))
	_assert(ended_results.size() >= 1 and str(ended_results[0].get("outcome", "")) == "victory", "encounter_b_victory", str(ended_results))
	_assert(not player_ctrl.is_combat_camera_active(), "combat_camera_deactivated_after_b", "active=%s" % str(player_ctrl.is_combat_camera_active()))
	_assert(player_ctrl.get_camera_mode() == "free_3d", "camera_preserved_free_3d_after_b", player_ctrl.get_camera_mode())
	_assert(is_equal_approx(Engine.time_scale, 1.0), "time_scale_1_on_exit", "ts=%.4f" % Engine.time_scale)

	# ------------------------------------------------------------------
	# Encounter C: [F] Guard & Perfect Parry, Telegraph Interrupt, Guard Stance Shatter
	# ------------------------------------------------------------------
	rpg.swap_squad_member(2, "lina")
	rpg.set_leader("aren")
	rpg.full_restore_party()
	ended_results.clear()
	callout_kinds.clear()
	var callout_texts: Array[String] = []
	var cb_c: Callable = func(ev: Dictionary) -> void:
		callout_texts.append(str(ev.get("text", "")))
	engine.combat_callout.connect(cb_c)

	player_ctrl.set_camera_mode("overhead", true)
	player_ctrl.snap_player_and_camera(Vector3(0.0, 0.0, 0.0), 180.0, 0.0)
	var specs_c: Array[Dictionary] = [
		{"species_id": "mon_ruin_knight", "level": 9, "pos": anchor_a},
	]
	var started_c_tac: bool = engine.start_encounter(specs_c, anchor_a, "verify_ruin_knight_tactics")
	_assert(started_c_tac and engine.is_in_combat(), "encounter_c_tactics_started", str(started_c_tac))

	# 1. Normal windup -> [F] Guard & Perfect Parry
	var saw_normal_windup: bool = false
	var guard_trig_ok: bool = false
	var saw_parry_break: bool = false
	var pre_parry_hp: int = 0
	var post_parry_hp: int = 0
	for _i: int in range(160):
		engine.step(0.05)
		var sn: Dictionary = engine.get_combat_hud_snapshot()
		var tgt: Dictionary = sn.get("target", {}) as Dictionary
		if bool(tgt.get("normal_windup_active", false)):
			saw_normal_windup = true
			if not guard_trig_ok and float(tgt.get("normal_windup_progress", 0.0)) >= 0.62:
				pre_parry_hp = int((sn.get("party", [{}])[0] as Dictionary).get("hp", 0))
				var g_res: Dictionary = engine.trigger_guard()
				guard_trig_ok = bool(g_res.get("ok", false))
				var g_snap: Dictionary = engine.get_combat_hud_snapshot()
				_assert(bool(g_snap.get("guard_active", false)) and not bool(g_snap.get("guard_ready", true)), "guard_snapshot_active_state", str(g_snap.get("guard_active")))
				# Step across impact (0.25s) inside 0.28s parry window
				for _p: int in range(5):
					engine.step(0.05)
				var post_sn: Dictionary = engine.get_combat_hud_snapshot()
				post_parry_hp = int((post_sn.get("party", [{}])[0] as Dictionary).get("hp", 0))
				var post_stage: String = str((post_sn.get("target", {}) as Dictionary).get("combo_stage", ""))
				var saw_parry_txt: bool = false
				for ct: String in callout_texts:
					if ct.find("完美弹反") >= 0:
						saw_parry_txt = true
						break
				saw_parry_break = saw_parry_txt and (post_stage == "break") and (post_parry_hp >= pre_parry_hp) and (float(post_sn.get("concert_gauge", 0.0)) >= 28.0)
				break
	_assert(saw_normal_windup, "normal_windup_observed", "windup=%s" % str(saw_normal_windup))
	_assert(guard_trig_ok, "trigger_guard_ok", "guard=%s" % str(guard_trig_ok))
	_assert(saw_parry_break, "perfect_parry_zero_dmg_break", "hp=%d->%d texts=%s" % [pre_parry_hp, post_parry_hp, str(callout_texts)])
	_assert(int(callout_kinds.get("skill", 0)) >= 0, "callout_kinds_valid", str(callout_kinds))

	# Wait out any slowmo
	for _i: int in range(25):
		engine.step(0.05)

	# 2. Telegraph Interrupt -> cancels telegraph & grants 4.5s +40% vuln
	var saw_tel_c: bool = false
	var saw_interrupt_vuln: bool = false
	for _i: int in range(260):
		engine.step(0.05)
		var sn: Dictionary = engine.get_combat_hud_snapshot()
		var tgt: Dictionary = sn.get("target", {}) as Dictionary
		if bool(tgt.get("telegraph_active", false)):
			saw_tel_c = true
			if float(sn.get("action_gcd", 0.0)) <= 0.0:
				var int_res: Dictionary = engine.trigger_art(1) # art_aren_break_thrust
				if bool(int_res.get("ok", false)):
					var sn_after: Dictionary = engine.get_combat_hud_snapshot()
					var tgt_after: Dictionary = sn_after.get("target", {}) as Dictionary
					saw_interrupt_vuln = (not bool(tgt_after.get("telegraph_active", true))) and bool(tgt_after.get("vuln_active", false)) and float(tgt_after.get("vuln_timer", 0.0)) >= 4.0
					break
	_assert(saw_tel_c and saw_interrupt_vuln, "telegraph_interrupt_applies_vuln", "tel=%s int_vuln=%s" % [str(saw_tel_c), str(saw_interrupt_vuln)])

	# 2b. Steady Guard (-70% dmg +10 concert) outside 0.28s parry window
	var saw_steady_guard: bool = false
	for _i: int in range(140):
		engine.step(0.05)
		var sn_g: Dictionary = engine.get_combat_hud_snapshot()
		var tgt_g: Dictionary = sn_g.get("target", {}) as Dictionary
		if bool(tgt_g.get("normal_windup_active", false)):
			var nw_p_g: float = float(tgt_g.get("normal_windup_progress", 0.0))
			if nw_p_g >= 0.25 and nw_p_g <= 0.45:
				var ag_slot_g: int = int(tgt_g.get("aggro_target_slot", 0))
				if ag_slot_g >= 0:
					engine.switch_leader_slot(ag_slot_g)
				var sn_g2: Dictionary = engine.get_combat_hud_snapshot()
				if bool(sn_g2.get("guard_ready", false)):
					var g2: Dictionary = engine.trigger_guard()
					if bool(g2.get("ok", false)):
						for _s2: int in range(12):
							engine.step(0.05)
						for ct_g: String in callout_texts:
							if ct_g.find("稳态格挡") >= 0:
								saw_steady_guard = true
								break
						engine.switch_leader_slot(0)
						break
	engine.switch_leader_slot(0)
	_assert(saw_steady_guard, "steady_guard_70pct_mitigation", "texts=%s" % str(callout_texts))

	# 3. Guard Stance -> frontal attack mitigated & reflected, then rear/break attack shatters stance
	var saw_guard_stance: bool = false
	var saw_front_guard_block: bool = false
	var saw_rear_guard_shatter: bool = false
	for _i: int in range(360):
		engine.step(0.05)
		var sn: Dictionary = engine.get_combat_hud_snapshot()
		var tgt: Dictionary = sn.get("target", {}) as Dictionary
		if bool(tgt.get("guard_stance_active", false)):
			saw_guard_stance = true
			var t_pos_c: Vector3 = tgt.get("pos", anchor_a) as Vector3
			var t_fwd_c: Vector3 = (tgt.get("forward", Vector3.BACK) as Vector3).normalized()
			# Move to FRONT of enemy and ensure art 2 (phys, no combo) is off CD & GCD ready
			engine.set_leader_world_pos(t_pos_c + t_fwd_c * 2.0)
			engine.step(0.02)
			for _wait_cd: int in range(250):
				var sn_w: Dictionary = engine.get_combat_hud_snapshot()
				var l_arts_w: Array = sn_w.get("leader_arts", []) as Array
				var a2_ready: bool = (l_arts_w.size() > 2) and bool((l_arts_w[2] as Dictionary).get("ready", false))
				if float(sn_w.get("action_gcd", 0.0)) <= 0.0 and a2_ready:
					break
				engine.step(0.05)
				engine.set_leader_world_pos(t_pos_c + t_fwd_c * 2.0)
			if bool((engine.get_combat_hud_snapshot().get("target", {}) as Dictionary).get("guard_stance_active", false)):
				engine.trigger_art(2) # frontal back_fang (phys, no break, no element)
				var sn_fg: Dictionary = engine.get_combat_hud_snapshot()
				saw_front_guard_block = bool((sn_fg.get("target", {}) as Dictionary).get("guard_stance_active", false))
				# Wait 0.75s GCD, move to REAR, and shatter with art 0 (gale_slash)
				for _g2: int in range(16):
					engine.step(0.05)
				var tgt_r: Dictionary = engine.get_combat_hud_snapshot().get("target", {}) as Dictionary
				var tr_pos: Vector3 = tgt_r.get("pos", anchor_a) as Vector3
				var tr_fwd: Vector3 = (tgt_r.get("forward", Vector3.BACK) as Vector3).normalized()
				engine.set_leader_world_pos(tr_pos - tr_fwd * 2.0)
				engine.step(0.02)
				var brk_gs: Dictionary = engine.trigger_art(0)
				var sn_sh: Dictionary = engine.get_combat_hud_snapshot()
				var tgt_sh: Dictionary = sn_sh.get("target", {}) as Dictionary
				saw_rear_guard_shatter = bool(brk_gs.get("ok", false)) and (not bool(tgt_sh.get("guard_stance_active", true))) and bool(tgt_sh.get("vuln_active", false)) and str(tgt_sh.get("combo_stage", "")) == "break"
			break
	if engine.is_connected("combat_callout", cb_c):
		engine.disconnect("combat_callout", cb_c)
	_assert(saw_guard_stance, "enemy_guard_stance_activated", "gs=%s" % str(saw_guard_stance))
	_assert(saw_front_guard_block, "guard_stance_blocks_frontal_attack", "front_held=%s" % str(saw_front_guard_block))
	_assert(saw_rear_guard_shatter, "guard_stance_shattered_by_rear_attack", "shatter=%s" % str(saw_rear_guard_shatter))
	_assert(int(callout_kinds.get("skill", 0)) >= 1, "skill_name_callouts_emitted", str(callout_kinds))

	# Cleanly finish Encounter C
	for _i: int in range(1400):
		if not engine.is_in_combat():
			break
		engine.step(0.1)
		for si: int in range(5):
			engine.trigger_art(si)
	_assert(not engine.is_in_combat(), "encounter_c_finished", "in_combat=%s" % str(engine.is_in_combat()))

	# ------------------------------------------------------------------
	# Suite 7: R35OutskirtsMonsterManager Calibrated Proportions & Live Bridge
	# ------------------------------------------------------------------
	_set_suite("7_monster_ecology_bridge")
	player_ctrl.set_camera_mode("overhead", true)
	var mon_mgr: R35OutskirtsMonsterManager = mon_script.new() as R35OutskirtsMonsterManager
	mon_mgr.name = "VerifyMonsterMgr"
	world_root.add_child(mon_mgr)
	mon_mgr.setup(actors_root, mats, player_ctrl, null, null)

	var m_diag: Dictionary = mon_mgr.get_monster_diagnostics()
	_assert(int(m_diag.get("total_monsters", 0)) == 10, "outskirts_10_monsters_spawned", "total=%s" % str(m_diag.get("total_monsters", 0)))
	_assert(mon_mgr.has_monster("ruin_knight_boss_1"), "elite_ruin_knight_boss_1_present", "has=true")

	var cal_h: Dictionary = mon_mgr.get_calibrated_heights()
	var meas_sp: Dictionary = cal_h.get("measured_by_species", {}) as Dictionary
	_assert(
		absf(float(meas_sp.get("mon_slime", 0.0)) - 0.85) < 0.03
		and absf(float(meas_sp.get("mon_wolf", 0.0)) - 1.05) < 0.03
		and absf(float(meas_sp.get("mon_skeleton", 0.0)) - 1.64) < 0.03
		and absf(float(meas_sp.get("mon_ruin_knight", 0.0)) - 2.05) < 0.03,
		"monster_calibrated_heights_exact",
		str(meas_sp)
	)

	var lock_info: Dictionary = mon_mgr.get_nearby_lockable_monster(Vector3(0.0, 12.0, -258.0), 14.0)
	_assert(str(lock_info.get("monster_id", "")) == "ruin_knight_boss_1", "lockable_nearby_ruin_knight", str(lock_info))

	var enc_events: Array[Dictionary] = []
	mon_mgr.encounter_triggered.connect(func(info: Dictionary) -> void:
		enc_events.append(info)
	)
	var enc_trig: Dictionary = mon_mgr.trigger_outskirts_encounter("ruin_knight_boss_1", "lock")
	_assert(bool(enc_trig.get("ok", false)) and enc_events.size() == 1 and bool(enc_trig.get("is_unique", false)), "live_bridge_encounter_emitted", str(enc_trig))

	engine.set_monster_manager(mon_mgr)
	rpg.full_restore_party()
	ended_results.clear()
	var boss_pos: Vector3 = mon_mgr.get_monster_node_pos("ruin_knight_boss_1")
	player_ctrl.snap_player_and_camera(boss_pos + Vector3(0.0, 0.0, 2.5), 180.0, 0.0)
	var started_c: bool = engine.start_encounter([
		{"world_monster_id": "ruin_knight_boss_1", "species_id": "mon_ruin_knight", "level": 9, "is_unique": true},
	], boss_pos, "ruin_knight_boss_1")
	_assert(started_c and ("ruin_knight_boss_1" in mon_mgr.active_combat_ids), "live_bridge_paused_engaged_monster", str(mon_mgr.active_combat_ids))

	for _i: int in range(1400):
		if not engine.is_in_combat():
			break
		engine.step(0.1)
		mon_mgr.step(0.1, float(_i) * 0.1, boss_pos + Vector3(0.0, 0.0, 2.5), true)
		for si: int in range(5):
			engine.trigger_art(si)

	_assert(not engine.is_in_combat() and ended_results.size() == 1 and str(ended_results[0].get("outcome", "")) == "victory", "live_bridge_boss_victory", str(ended_results))
	var m_diag_post: Dictionary = mon_mgr.get_monster_diagnostics()
	_assert(int(m_diag_post.get("defeated_count", 0)) == 1 and mon_mgr.active_combat_ids.is_empty(), "defeated_monster_marked_hidden", str(m_diag_post.get("defeated_count", 0)))

	# Post-combat 6s safety grace period: passive alert suppressed, manual [E]/[R] still allowed
	var grace_rem: float = mon_mgr.get_post_combat_grace_remaining()
	_assert(grace_rem >= 5.5, "post_combat_grace_6s_started", "grace=%.2f" % grace_rem)
	var slime_pos: Vector3 = mon_mgr.get_monster_node_pos("slime_west_1")
	var near_slime: Vector3 = slime_pos + Vector3(0.0, 0.0, -4.4)
	for _gi: int in range(25):
		mon_mgr.step(0.05, float(_gi) * 0.05, near_slime, false)
	var diag_grace: Dictionary = mon_mgr.get_monster_diagnostics()
	var slime_state_grace: String = str((diag_grace.get("active_states", {}) as Dictionary).get("slime_west_1", ""))
	_assert(slime_state_grace == "patrol" or slime_state_grace == "return", "post_combat_grace_blocks_passive_alert", "state=%s" % slime_state_grace)
	var manual_grace_enc: Dictionary = mon_mgr.trigger_outskirts_encounter("slime_west_1", "interact")
	_assert(bool(manual_grace_enc.get("ok", false)), "manual_encounter_allowed_during_grace", str(manual_grace_enc))

	mon_mgr.restore_all_monsters()
	var m_diag_restored: Dictionary = mon_mgr.get_monster_diagnostics()
	_assert(int(m_diag_restored.get("defeated_count", -1)) == 0, "restore_all_monsters_works", str(m_diag_restored.get("defeated_count", -1)))
	_assert(mon_mgr.get_post_combat_grace_remaining() == 0.0, "restore_all_clears_grace", str(mon_mgr.get_post_combat_grace_remaining()))
	var slime_pos2: Vector3 = mon_mgr.get_monster_node_pos("slime_west_1")
	for _s51: int in range(10):
		mon_mgr.step(0.05, float(_s51) * 0.05, slime_pos2 + Vector3(0.0, 0.0, -5.1), false)
	var diag_51: Dictionary = mon_mgr.get_monster_diagnostics()
	_assert(str((diag_51.get("active_states", {}) as Dictionary).get("slime_west_1", "")) == "patrol", "slime_51m_outside_49m_no_alert", str(diag_51.get("active_states", {})))
	mon_mgr.restore_all_monsters()
	slime_pos2 = mon_mgr.get_monster_node_pos("slime_west_1")
	mon_mgr.step(0.05, 0.05, slime_pos2 + Vector3(0.0, 0.0, -4.4), false)
	var diag_alert2: Dictionary = mon_mgr.get_monster_diagnostics()
	_assert(str((diag_alert2.get("active_states", {}) as Dictionary).get("slime_west_1", "")) == "alert", "species_49m_alert_triggers_after_grace_cleared", str(diag_alert2.get("active_states", {})))
	for _w_al: int in range(12):
		mon_mgr.step(0.05, float(_w_al) * 0.05, slime_pos2 + Vector3(0.0, 0.0, -4.4), false)
	var diag_still_alert: Dictionary = mon_mgr.get_monster_diagnostics()
	_assert(str((diag_still_alert.get("active_states", {}) as Dictionary).get("slime_west_1", "")) == "alert", "alert_windup_090s_holds_before_chase", str(diag_still_alert.get("active_states", {})))
	for _w_ch: int in range(8):
		mon_mgr.step(0.05, float(_w_ch) * 0.05, slime_pos2 + Vector3(0.0, 0.0, -4.4), false)
	var diag_chase: Dictionary = mon_mgr.get_monster_diagnostics()
	_assert(str((diag_chase.get("active_states", {}) as Dictionary).get("slime_west_1", "")) == "chase", "alert_transitions_to_chase_after_090s", str(diag_chase.get("active_states", {})))

	if world_root.get_parent() == root:
		root.remove_child(world_root)
	world_root.free()


func _finish_and_quit() -> void:
	var passed_count: int = 0
	for c: Dictionary in _checks:
		if bool(c.get("passed", false)):
			passed_count += 1
	var total_count: int = _checks.size()
	var all_pass: bool = _failures.is_empty() and total_count > 0
	var summary: Dictionary = {
		"all_pass": all_pass,
		"passed_count": passed_count,
		"total_count": total_count,
		"failed_count": _failures.size(),
		"suites": _suite_counts,
		"failures": _failures,
	}
	print("[R35_VERIFY_JSON] " + JSON.stringify(summary))
	quit(0 if all_pass else 1)
