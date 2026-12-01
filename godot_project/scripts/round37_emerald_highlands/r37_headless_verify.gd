extends SceneTree

## Round 37 Headless Comprehensive Verification Gate (`--headless --script`).
## Runs 5 suites with 0 GPU dependencies:
##   1_r37_shaders_and_assets  - R36/R37 shaders, 3 new R37 768x384 mip-0 sheets, flower/stone textures
##   2_r37_rpg_database        - R37 DB JSON (7 enemies, 54 equips, 14 gems, 40 items, 8 chest_rewards, all R35UITheme icons non-null)
##   3_r37_highlands_world     - R37HighlandsBuilder Zones 6..9, 8 chests, Ranger NPC, Campfire, Altar, sample_ground_y, ZF2/uncol=0
##   4_r37_monsters_and_combat - R37HighlandsMonsterManager (17 total, 7 highlands, exact calibrated heights) + R37CombatEngine Boss Golem combat
##   5_r37_hud_and_regressions - R37UIHud Zones 6..9 banners/minimap/28 chests + R35 save/load & 0 stat drift

const DB_PATH: String = "res://data/round37/r37_rpg_database.json"
const CONTRACT_PATH: String = "res://data/round34/r34_city_contract.json"
const SAVE_PATH: String = "user://r37_headless_test_save.json"

const R36_SHADERS: Array[String] = [
	"res://shaders/round36_battle_cinema/r36_hd2d_battle_sprite.gdshader",
	"res://shaders/round36_battle_cinema/r36_vfx_slash_arc.gdshader",
	"res://shaders/round36_battle_cinema/r36_vfx_energy_nova.gdshader",
	"res://shaders/round36_battle_cinema/r36_vfx_ground_rune.gdshader",
	"res://shaders/round36_battle_cinema/r36_vfx_tether_stream.gdshader",
	"res://shaders/round36_battle_cinema/r36_hd2d_battle_post_grade.gdshader",
]

const R37_MONSTER_SHEETS: Array[String] = ["mon_boar", "mon_wind_hawk", "mon_cliff_golem"]
const EQUIP_SLOTS: Array[String] = ["weapon", "offhand", "head", "body", "legs", "feet", "hand", "accessory"]

var _current_suite: String = ""
var _checks: Array[Dictionary] = []
var _failures: Array[String] = []
var _suite_counts: Dictionary = {}


func _initialize() -> void:
	_run_suite_1_r37_shaders_and_assets()
	await _run_suite_2_r37_rpg_database()
	await _run_suite_3_r37_highlands_world()
	await _run_suite_4_r37_monsters_and_combat()
	await _run_suite_5_r37_hud_and_regressions()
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
	_checks.append({"suite": _current_suite, "name": check_name, "passed": cond, "detail": detail})


func _load_json_dict(path: String) -> Dictionary:
	var abs_p: String = ProjectSettings.globalize_path(path)
	var use_p: String = abs_p if FileAccess.file_exists(abs_p) else path
	if not FileAccess.file_exists(use_p):
		return {}
	var raw: String = FileAccess.get_file_as_string(use_p)
	var j: JSON = JSON.new()
	if j.parse(raw) != OK:
		return {}
	return (j.data as Dictionary) if (j.data is Dictionary) else {}


func _run_suite_1_r37_shaders_and_assets() -> void:
	_set_suite("1_r37_shaders_and_assets")
	for sh_p: String in R36_SHADERS:
		var sh: Shader = ResourceLoader.load(sh_p) as Shader
		var u_cnt: int = sh.get_shader_uniform_list().size() if sh != null else 0
		_assert(sh != null and u_cnt > 0, "shader_compiles_" + sh_p.get_file(), "uniforms=%d" % u_cnt)

	var mats_scr: GDScript = load("res://scripts/round37_emerald_highlands/r37_materials.gd") as GDScript
	_assert(mats_scr != null, "load_r37_materials", "r37_materials.gd")
	if mats_scr == null:
		return
	var mats: Object = mats_scr.new()
	for sk: String in R37_MONSTER_SHEETS:
		var t: Texture2D = mats.call("get_char_sheet_texture", sk) as Texture2D
		var mip: bool = (t.has_mipmaps() or (t.get_image() != null and t.get_image().has_mipmaps())) if t != null else true
		_assert(
			t != null and not mip and t.get_width() == 768 and t.get_height() == 384,
			"r37_sheet_8col_mip0_" + sk,
			"%dx%d mip=%s" % [t.get_width() if t != null else 0, t.get_height() if t != null else 0, str(mip)]
		)
	var fm_amber: ShaderMaterial = mats.call("get_highlands_flower_blades_3d_mat", "amber") as ShaderMaterial
	var fm_sky: ShaderMaterial = mats.call("get_highlands_flower_blades_3d_mat", "sky") as ShaderMaterial
	var fm_meadow: ShaderMaterial = mats.call("get_highlands_flower_blades_3d_mat", "meadow") as ShaderMaterial
	_assert(fm_amber != null and fm_sky != null and fm_meadow != null, "r37_flower_and_grass_mats", "amber/sky/meadow")


func _run_suite_2_r37_rpg_database() -> void:
	_set_suite("2_r37_rpg_database")
	var db: Dictionary = _load_json_dict(DB_PATH)
	_assert(not db.is_empty(), "db_json_loaded", DB_PATH)
	if db.is_empty():
		return

	var enemies: Dictionary = db.get("enemies", {}) as Dictionary
	var equips: Dictionary = db.get("equipment", {}) as Dictionary
	var gems: Dictionary = db.get("chime_gems", {}) as Dictionary
	var items: Dictionary = db.get("items", {}) as Dictionary
	var chests: Dictionary = db.get("chest_rewards", {}) as Dictionary
	var arts: Dictionary = db.get("arts", {}) as Dictionary

	_assert(enemies.size() >= 7, "enemies_ge_7", "count=%d" % enemies.size())
	for sp: String in R37_MONSTER_SHEETS:
		_assert(enemies.has(sp), "enemy_present_" + sp, "ok")
	_assert(equips.size() >= 54, "equipment_ge_54", "count=%d" % equips.size())
	_assert(gems.size() >= 14, "chime_gems_ge_14", "count=%d" % gems.size())
	_assert(items.size() >= 40, "items_ge_40", "count=%d" % items.size())
	_assert(chests.size() == 8, "chest_rewards_eq_8", "count=%d" % chests.size())

	var rpg_scr: GDScript = load("res://scripts/round37_emerald_highlands/r37_rpg_state.gd") as GDScript
	var theme_scr: GDScript = load("res://scripts/round35_xc_systems/r35_ui_theme.gd") as GDScript
	_assert(rpg_scr != null and theme_scr != null, "load_rpg_and_theme", "ok")
	if rpg_scr == null or theme_scr == null:
		return

	var rpg: R35RPGState = rpg_scr.new() as R35RPGState
	rpg.name = "R37VerifyRPGState"
	root.add_child(rpg)
	await process_frame
	_assert(rpg.setup(), "r37_rpg_setup_default_loads_r37_db", "enemies=%d" % rpg.get_database().get("enemies", {}).size())

	var theme: RefCounted = theme_scr.new() as RefCounted
	var missing_icons: Array[String] = []
	for k: Variant in equips.keys():
		if not (theme.call("resolve_equipment_icon", equips[k]) is Texture2D):
			missing_icons.append("eq:" + str(k))
	for k: Variant in gems.keys():
		if not (theme.call("resolve_gem_icon", gems[k]) is Texture2D):
			missing_icons.append("gem:" + str(k))
	for k: Variant in items.keys():
		if not (theme.call("resolve_item_icon", items[k]) is Texture2D):
			missing_icons.append("item:" + str(k))
	for k: Variant in arts.keys():
		if not (theme.call("resolve_art_icon", arts[k]) is Texture2D):
			missing_icons.append("art:" + str(k))
	_assert(missing_icons.is_empty(), "all_r37_db_icons_non_null", str(missing_icons.slice(0, 10)))

	# Test claiming all 8 chest_rewards including gem & equip grants
	for ci: int in range(1, 9):
		var cid: String = "r37_chest_%02d" % ci
		var cr: Dictionary = rpg.claim_chest_reward(cid, 0)
		_assert(bool(cr.get("ok", false)), "claim_" + cid, str(cr))
	_assert(rpg.get_opened_chests().size() == 8, "all_8_r37_chests_recorded", str(rpg.get_opened_chests().size()))
	_assert(rpg.get_owned_gems().has("gem_emerald_resonance") and rpg.get_owned_gems().has("gem_cloudcliff_valor"), "r37_gems_claimed", str(rpg.get_owned_gems().keys()))

	if rpg.get_parent() == root:
		root.remove_child(rpg)
	rpg.free()


func _run_suite_3_r37_highlands_world() -> void:
	_set_suite("3_r37_highlands_world")
	var contract: Dictionary = _load_json_dict(CONTRACT_PATH)
	var mats_scr: GDScript = load("res://scripts/round37_emerald_highlands/r37_materials.gd") as GDScript
	var bld_scr: GDScript = load("res://scripts/round37_emerald_highlands/r37_highlands_builder.gd") as GDScript
	_assert(not contract.is_empty() and mats_scr != null and bld_scr != null, "load_highlands_builder", "ok")
	if contract.is_empty() or mats_scr == null or bld_scr == null:
		return

	var mats: Object = mats_scr.new()
	var wroot: Node3D = Node3D.new()
	wroot.name = "R37VerifyHighlandsRoot"
	root.add_child(wroot)

	var hb: Node = bld_scr.new() as Node
	hb.name = "R37HighlandsBuilder"
	wroot.add_child(hb)
	hb.call("setup", wroot, mats, contract)
	hb.call("build_all")
	await process_frame

	var stats: Dictionary = hb.call("get_outskirts_stats") as Dictionary
	_assert(int(stats.get("zones_built", 0)) == 9, "zones_built_eq_9", str(stats))
	_assert(bool(stats.get("north_pass_opened", false)), "north_pass_opened", str(stats))
	_assert(int(stats.get("highlands_chests", 0)) == 8, "highlands_chests_eq_8", str(stats))
	_assert(int(stats.get("highlands_amber_flowers", 0)) >= 300, "highlands_amber_flowers_ge_300", str(stats))
	_assert(int(stats.get("highlands_sky_flowers", 0)) >= 150, "highlands_sky_flowers_ge_150", str(stats))

	var all_chests: Array = hb.call("get_treasure_chests") as Array
	_assert(all_chests.size() == 11, "outskirts_plus_highlands_chests_eq_11", "count=%d" % all_chests.size())

	var npcs: Array = hb.call("get_npc_anchors") as Array
	var has_ranger: bool = false
	for nv: Variant in npcs:
		if nv is Dictionary and str((nv as Dictionary).get("id", "")) == "npc_highlands_ranger":
			has_ranger = true
	_assert(has_ranger, "npc_highlands_ranger_present", str(npcs.size()))

	var extras: Array = hb.call("get_interact_anchors") as Array
	var has_camp: bool = false
	var has_altar: bool = false
	for ev: Variant in extras:
		if ev is Dictionary:
			var eid: String = str((ev as Dictionary).get("id", ""))
			if eid == "highlands_campfire_rest":
				has_camp = true
			elif eid == "cloudcliff_windbell_altar":
				has_altar = true
	_assert(has_camp and has_altar, "campfire_and_altar_anchors_present", "camp=%s altar=%s" % [str(has_camp), str(has_altar)])

	var y_z6: float = float(hb.call("sample_ground_y", 0.0, -310.0))
	var y_pav: float = float(hb.call("sample_ground_y", 48.0, -364.0))
	var y_t3: float = float(hb.call("sample_ground_y", -56.0, -382.0))
	var y_z9: float = float(hb.call("sample_ground_y", 0.0, -430.0))
	_assert(
		absf(y_z6 - 14.025) < 0.1 and absf(y_pav - 12.6) < 0.1 and absf(y_t3 - 21.0) < 0.1 and absf(y_z9 - 26.0) < 0.1,
		"sample_ground_y_zones_6_to_9",
		"z6=%.2f pav=%.2f t3=%.2f z9=%.2f" % [y_z6, y_pav, y_t3, y_z9]
	)

	hb.call("step_animations", 0.05, 1.0)
	hb.call("update_distance_culling", Vector3(0.0, 26.0, -430.0))

	if wroot.get_parent() == root:
		root.remove_child(wroot)
	wroot.free()


func _run_suite_4_r37_monsters_and_combat() -> void:
	_set_suite("4_r37_monsters_and_combat")
	var contract: Dictionary = _load_json_dict(CONTRACT_PATH)
	contract["world_bounds"] = {"min_x": -120.0, "max_x": 120.0, "min_z": -464.0, "max_z": 128.0}

	var mats: Object = (load("res://scripts/round37_emerald_highlands/r37_materials.gd") as GDScript).new()
	var rpg: R35RPGState = (load("res://scripts/round37_emerald_highlands/r37_rpg_state.gd") as GDScript).new() as R35RPGState
	var bld: Node = (load("res://scripts/round37_emerald_highlands/r37_highlands_builder.gd") as GDScript).new() as Node
	var rig: Node3D = (load("res://scripts/round37_emerald_highlands/r37_lighting_rig.gd") as GDScript).new() as Node3D
	var ctrl_scr: GDScript = load("res://scripts/round36_battle_cinema/r36_player_controller.gd") as GDScript
	var vfx_scr: GDScript = load("res://scripts/round36_battle_cinema/r36_combat_vfx.gd") as GDScript
	var mon_scr: GDScript = load("res://scripts/round37_emerald_highlands/r37_highlands_monster_manager.gd") as GDScript
	var eng_scr: GDScript = load("res://scripts/round37_emerald_highlands/r37_combat_engine.gd") as GDScript

	var wroot: Node3D = Node3D.new()
	wroot.name = "R37Suite4Root"
	root.add_child(wroot)
	wroot.add_child(rpg)
	rpg.setup()
	wroot.add_child(bld)
	bld.call("setup", wroot, mats, contract)
	bld.call("build_all")
	wroot.add_child(rig)

	var pctrl: R30PlayerController = ctrl_scr.new() as R30PlayerController
	wroot.add_child(pctrl)
	pctrl.setup(wroot, mats, rig, contract)
	var wb: Dictionary = pctrl.call("get_world_bounds") as Dictionary
	_assert(float(wb.get("min_z", 0.0)) <= -460.0, "player_ctrl_world_bounds_extended", str(wb))

	var mon_mgr: Node = mon_scr.new() as Node
	wroot.add_child(mon_mgr)
	mon_mgr.call("setup", wroot, mats, pctrl, bld, null)
	var mdiag: Dictionary = mon_mgr.call("get_monster_diagnostics") as Dictionary
	_assert(
		int(mdiag.get("total_monsters", 0)) == 17 and int(mdiag.get("highlands_monster_count", 0)) == 7,
		"monster_counts_17_total_7_highlands",
		str(mdiag)
	)

	var cal_h: Dictionary = mon_mgr.call("get_calibrated_heights") as Dictionary
	var sp_h: Dictionary = cal_h.get("measured_by_species", {}) as Dictionary
	_assert(
		absf(float(sp_h.get("mon_boar", 0.0)) - 1.18) < 0.04
		and absf(float(sp_h.get("mon_wind_hawk", 0.0)) - 1.32) < 0.04
		and absf(float(sp_h.get("mon_cliff_golem", 0.0)) - 2.45) < 0.04,
		"r37_species_heights_calibrated",
		str(sp_h)
	)

	var vfx: R35CombatVfx = vfx_scr.new() as R35CombatVfx
	wroot.add_child(vfx)
	vfx.setup(wroot)
	var engine: R35CombatEngine = eng_scr.new() as R35CombatEngine
	wroot.add_child(engine)
	engine.setup(rpg, pctrl, vfx, wroot)
	engine.call("set_monster_manager", mon_mgr)

	var g_pos: Vector3 = Vector3(0.0, 26.0, -430.0)
	var ok_start: bool = engine.start_encounter([{"species_id": "mon_cliff_golem", "world_monster_id": "cliff_golem_boss_1", "level": 13, "pos": g_pos, "is_unique": true}], g_pos, "cliff_golem_boss_1")
	_assert(ok_start and engine.is_in_combat(), "cliff_golem_boss_combat_started", str(ok_start))

	var enemies_v: Variant = engine.get("_enemies")
	var golem_h_combat: float = 0.0
	var golem_guard_en: bool = false
	if enemies_v is Array and not (enemies_v as Array).is_empty():
		var e0: Dictionary = (enemies_v as Array)[0] as Dictionary
		golem_h_combat = float(engine.call("_get_enemy_visual_h", e0))
		golem_guard_en = bool(e0.get("guard_stance_enabled", false))
	_assert(absf(golem_h_combat - 2.45) < 0.08 and golem_guard_en, "cliff_golem_combat_height_and_guard", "h=%.2f guard=%s" % [golem_h_combat, str(golem_guard_en)])

	for _i: int in range(1800):
		if not engine.is_in_combat():
			break
		engine.step(0.1)
		for si: int in range(5):
			engine.trigger_art(si)
	_assert(not engine.is_in_combat(), "cliff_golem_combat_completed", str(engine.is_in_combat()))

	if wroot.get_parent() == root:
		root.remove_child(wroot)
	wroot.free()


func _run_suite_5_r37_hud_and_regressions() -> void:
	_set_suite("5_r37_hud_and_regressions")
	var hud_scr: GDScript = load("res://scripts/round37_emerald_highlands/r37_ui_hud.gd") as GDScript
	_assert(hud_scr != null, "load_r37_ui_hud", "r37_ui_hud.gd")
	if hud_scr != null:
		var hud: R30UIHud = hud_scr.new() as R30UIHud
		hud.name = "R37TestHUD"
		root.add_child(hud)
		await process_frame

		var keys_seen: Dictionary = {}
		for zp: Vector3 in [
			Vector3(0.0, 14.0, -310.0),
			Vector3(48.0, 12.6, -364.0),
			Vector3(-56.0, 21.0, -382.0),
			Vector3(0.0, 26.0, -430.0),
		]:
			hud.set_area_by_position(zp, false, "", "")
			hud.update_player_pose(zp, 180.0, 0.0, false)
			keys_seen[str(hud.get("_current_area_key"))] = true

		var hd: Dictionary = hud.call("get_r37_hud_diagnostics") as Dictionary
		_assert(keys_seen.size() == 4, "hud_recognizes_4_highland_zones", str(keys_seen.keys()))
		_assert(bool(hd.get("highlands_domain", false)) and int(hd.get("chests_total", 0)) == 28, "hud_highlands_domain_and_28_chests", str(hd))
		if hud.get_parent() == root:
			root.remove_child(hud)
		hud.free()

	# Verify R35 save/load & 0 stat drift on R37DB + new Highland gear
	var rpg: R35RPGState = (load("res://scripts/round37_emerald_highlands/r37_rpg_state.gd") as GDScript).new() as R35RPGState
	root.add_child(rpg)
	rpg.setup()
	var db: Dictionary = rpg.get_database()
	rpg.add_battle_rewards(8000, 200, 120, 60, 1000, [], ["eq_wpn_cloudcliff_greatsword", "eq_off_emerald_bastion_shield"])
	var base_st: Dictionary = rpg.get_hero_stats("aren")
	var eq_res: Dictionary = rpg.equip_item("aren", "weapon", "eq_wpn_cloudcliff_greatsword")
	var equipped_st: Dictionary = rpg.get_hero_stats("aren")
	_assert(bool(eq_res.get("ok", false)) and int(equipped_st.get("atk", 0)) > int(base_st.get("atk", 0)), "highland_greatsword_boosts_atk", "res=%s base=%s new=%s" % [str(eq_res), str(base_st.get("atk")), str(equipped_st.get("atk"))])

	var orig_def: Dictionary = (db["heroes"]["aren"] as Dictionary).get("default_equipment", {}) as Dictionary
	for sl: String in EQUIP_SLOTS:
		rpg.unequip_item("aren", sl)
	for sl_k: Variant in orig_def.keys():
		rpg.equip_item("aren", str(sl_k), str(orig_def[sl_k]))
	var end_st: Dictionary = rpg.get_hero_stats("aren")
	_assert(int(base_st["atk"]) == int(end_st["atk"]) and int(base_st["max_hp"]) == int(end_st["max_hp"]), "zero_stat_drift_after_unequip", str(end_st))

	var sv_err: Error = rpg.save_atomic(SAVE_PATH)
	var ld_res: Dictionary = rpg.load_save(SAVE_PATH)
	_assert(sv_err == OK and bool(ld_res.get("ok", false)), "atomic_save_load_r37_ok", str(ld_res))
	for ext: String in ["", ".bak", ".tmp"]:
		var abs_f: String = ProjectSettings.globalize_path(SAVE_PATH + ext)
		if FileAccess.file_exists(abs_f):
			DirAccess.remove_absolute(abs_f)
	if rpg.get_parent() == root:
		root.remove_child(rpg)
	rpg.free()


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
	print("[R37_VERIFY_JSON] " + JSON.stringify(summary))
	quit(0 if all_pass else 1)
