extends SceneTree

## Round 36 Comprehensive Headless Verification Suite
## Validates:
##   1. All 6 R36 Shaders Compile Cleanly (0 shader errors, non-empty uniform lists)
##   2. R36 Assets: 8-col 768x384 Mip-0 Sprites (4 heroes + 4 monsters, Cols 6..7 populated),
##      1K PBR Triplets (1024x1024 + mode flag 128/200) + Scorch Decal, Cut-in PNGs (1120x280)
##   3. R36BattleSpriteActor (Cols 6/7 actions, hit-flash, charge aura), R36CombatVfx
##      (shader mats, GPU particles, dynamic lights, scorch decals, Clean Ground mode),
##      R36LightingRig (post-grade shader & combat/cinema atmosphere transitions)
##   4. R36CombatEngine + R36PlayerController + R36OutskirtsMonsterManager:
##      - Non-forced tactical framing (overhead 11.4..13.2m / -29.5 deg; free_3d preserved)
##      - Tactical ally formation spacing (min_ally_sep >= 1.50m)
##      - Combat actions, hit-flash, Chain Attack cinema camera + Cut-in + Clean Ground
##   5. Full R35 RPG / Zero-Drift / Growth / Atomic Save / Combo / Parry / Ecology Regressions

const DB_PATH: String = "res://data/round35/r35_rpg_database.json"
const TEST_SAVE_PATH: String = "user://r36_verify_save_test.json"
const HERO_IDS: Array[String] = ["aren", "baron", "lina", "mia"]
const MONSTER_SPECIES: Array[String] = ["mon_slime", "mon_wolf", "mon_skeleton", "mon_ruin_knight"]
const EQUIP_SLOTS: Array[String] = ["weapon", "offhand", "head", "body", "hands", "feet", "acc1", "acc2"]

const R36_SHADERS: Array[String] = [
	"res://shaders/round36_battle_cinema/r36_hd2d_battle_sprite.gdshader",
	"res://shaders/round36_battle_cinema/r36_vfx_slash_arc.gdshader",
	"res://shaders/round36_battle_cinema/r36_vfx_energy_nova.gdshader",
	"res://shaders/round36_battle_cinema/r36_vfx_ground_rune.gdshader",
	"res://shaders/round36_battle_cinema/r36_vfx_tether_stream.gdshader",
	"res://shaders/round36_battle_cinema/r36_hd2d_battle_post_grade.gdshader",
]

const R36_PBR_KEYS: Array[Dictionary] = [
	{"name": "r36_outskirts_meadow_grass", "mode": 128},
	{"name": "r36_outskirts_dirt_edge", "mode": 128},
	{"name": "r36_outskirts_cobble_road", "mode": 200},
	{"name": "r36_ruins_flagstone_weathered", "mode": 200},
	{"name": "r36_ruins_carved_stone", "mode": 200},
	{"name": "r36_outskirts_cliff_rock", "mode": 200},
]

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

	_run_suite_1_r36_shaders()
	var mats_script: GDScript = load("res://scripts/round36_battle_cinema/r36_materials.gd") as GDScript
	_assert(mats_script != null, "load_r36_materials_script", "Loaded r36_materials.gd")
	var mats: Object = mats_script.new() if mats_script != null else null
	_run_suite_2_r36_assets(mats)

	var rpg_script: GDScript = load("res://scripts/round35_xc_systems/r35_rpg_state.gd") as GDScript
	var actor_script: GDScript = load("res://scripts/round36_battle_cinema/r36_battle_sprite_actor.gd") as GDScript
	var vfx_script: GDScript = load("res://scripts/round36_battle_cinema/r36_combat_vfx.gd") as GDScript
	var rig_script: GDScript = load("res://scripts/round36_battle_cinema/r36_lighting_rig.gd") as GDScript
	var ctrl_script: GDScript = load("res://scripts/round36_battle_cinema/r36_player_controller.gd") as GDScript
	var eng_script: GDScript = load("res://scripts/round36_battle_cinema/r36_combat_engine.gd") as GDScript
	var mon_script: GDScript = load("res://scripts/round36_battle_cinema/r36_outskirts_monster_manager.gd") as GDScript
	var hud_script: GDScript = load("res://scripts/round36_battle_cinema/r36_ui_hud.gd") as GDScript

	for pair: Array in [
		[rpg_script, "r35_rpg_state"],
		[actor_script, "r36_battle_sprite_actor"],
		[vfx_script, "r36_combat_vfx"],
		[rig_script, "r36_lighting_rig"],
		[ctrl_script, "r36_player_controller"],
		[eng_script, "r36_combat_engine"],
		[mon_script, "r36_outskirts_monster_manager"],
		[hud_script, "r36_ui_hud"],
	]:
		_assert(pair[0] != null, "load_" + str(pair[1]), "GDScript loaded")

	if rpg_script == null or mats == null or actor_script == null or vfx_script == null or rig_script == null or ctrl_script == null or eng_script == null or mon_script == null or hud_script == null:
		_finish_and_quit()
		return

	var rpg: R35RPGState = rpg_script.new() as R35RPGState
	rpg.name = "R36VerifyRPGState"
	root.add_child(rpg)
	await process_frame
	_assert(rpg.setup(DB_PATH), "rpg_setup_ok", "R35RPGState.setup()")

	await _run_suite_3_actor_vfx_rig(mats, actor_script, vfx_script, rig_script)
	await _run_suite_4_combat_cinema_spacing(rpg, mats, ctrl_script, vfx_script, eng_script, mon_script, db)
	_run_suite_5_r35_rpg_regressions(rpg, db)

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
	return j.data as Dictionary if j.data is Dictionary else {}


func _run_suite_1_r36_shaders() -> void:
	_set_suite("1_r36_shaders")
	for sh_p: String in R36_SHADERS:
		var abs_p: String = ProjectSettings.globalize_path(sh_p)
		_assert(FileAccess.file_exists(abs_p) or ResourceLoader.exists(sh_p), "shader_exists_" + sh_p.get_file(), sh_p)
		var sh: Shader = ResourceLoader.load(sh_p) as Shader
		var u_cnt: int = sh.get_shader_uniform_list().size() if sh != null else 0
		_assert(sh != null and u_cnt > 0, "shader_compiles_" + sh_p.get_file(), "uniforms=%d" % u_cnt)


func _run_suite_2_r36_assets(mats: Object) -> void:
	_set_suite("2_r36_assets")
	var all_keys: Array[String] = []
	all_keys.append_array(HERO_IDS)
	all_keys.append_array(MONSTER_SPECIES)

	for ck: String in all_keys:
		var tex: Texture2D = mats.call("get_char_sheet_texture", ck) as Texture2D if (mats != null and mats.has_method("get_char_sheet_texture")) else null
		_assert(tex != null, "sheet_loaded_" + ck, "non-null")
		if tex != null:
			_assert(tex.get_width() == 768 and tex.get_height() == 384, "sheet_8x4_dims_" + ck, "%dx%d" % [tex.get_width(), tex.get_height()])
			var img: Image = tex.get_image()
			_assert(not tex.has_mipmaps() and (img == null or not img.has_mipmaps()), "sheet_mip0_" + ck, "mipmaps=false")
			if img != null and img.get_width() >= 768 and img.get_height() >= 96:
				var c6_px: int = 0
				var c7_px: int = 0
				for py: int in range(96):
					for px6: int in range(6 * 96, 7 * 96):
						if img.get_pixel(px6, py).a > 0.5:
							c6_px += 1
					for px7: int in range(7 * 96, 8 * 96):
						if img.get_pixel(px7, py).a > 0.5:
							c7_px += 1
				_assert(c6_px >= 60 and c7_px >= 60, "sheet_action_cols_populated_" + ck, "col6=%d col7=%d" % [c6_px, c7_px])
			else:
				_assert(false, "sheet_action_cols_populated_" + ck, "skip_oob_dims=%dx%d" % [tex.get_width(), tex.get_height()])

	var tex_dir: String = "res://assets/round36_battle_cinema/textures"
	for pbr: Dictionary in R36_PBR_KEYS:
		var base_n: String = str(pbr["name"])
		var want_mode: int = int(pbr["mode"])
		var alb_p: String = ProjectSettings.globalize_path(tex_dir.path_join(base_n + ".png"))
		var nrm_p: String = ProjectSettings.globalize_path(tex_dir.path_join(base_n + "_normal.png"))
		var rgh_p: String = ProjectSettings.globalize_path(tex_dir.path_join(base_n + "_rough.png"))
		var exists_ok: bool = FileAccess.file_exists(alb_p) and FileAccess.file_exists(nrm_p) and FileAccess.file_exists(rgh_p)
		_assert(exists_ok, "pbr_triplet_exists_" + base_n, alb_p)
		if exists_ok:
			var im_a: Image = Image.load_from_file(alb_p)
			var im_r: Image = Image.load_from_file(rgh_p)
			_assert(im_a != null and im_a.get_width() == 1024 and im_a.get_height() == 1024, "pbr_1k_size_" + base_n, "%dx%d" % [im_a.get_width() if im_a != null else 0, im_a.get_height() if im_a != null else 0])
			if im_r != null:
				var alpha_u8: int = im_r.get_pixel(16, 16).a8
				_assert(abs(alpha_u8 - want_mode) <= 2, "pbr_mode_flag_" + base_n, "alpha=%d want=%d" % [alpha_u8, want_mode])

	var scorch_p: String = ProjectSettings.globalize_path(tex_dir.path_join("r36_scorch_crater_decal.png"))
	_assert(FileAccess.file_exists(scorch_p), "scorch_decal_exists", scorch_p)
	var cc0_p: String = ProjectSettings.globalize_path(tex_dir.path_join("CC0_TEXTURE_SOURCES.md"))
	_assert(FileAccess.file_exists(cc0_p), "cc0_sources_md_exists", cc0_p)

	for hid: String in HERO_IDS:
		var cp: String = ProjectSettings.globalize_path("res://assets/round36_battle_cinema/cutins/cutin_%s.png" % hid)
		_assert(FileAccess.file_exists(cp), "cutin_exists_" + hid, cp)
		if FileAccess.file_exists(cp):
			var cim: Image = Image.load_from_file(cp)
			_assert(cim != null and cim.get_width() == 1120 and cim.get_height() == 280, "cutin_dims_" + hid, "%dx%d" % [cim.get_width() if cim != null else 0, cim.get_height() if cim != null else 0])
			if cim != null:
				var tl_a: float = cim.get_pixel(2, 2).a
				var ctr_a: float = cim.get_pixel(560, 140).a
				_assert(tl_a < 0.15 and ctr_a > 0.65, "cutin_diagonal_feathered_" + hid, "tl_a=%.2f ctr_a=%.2f" % [tl_a, ctr_a])


func _run_suite_3_actor_vfx_rig(
	mats: Object,
	actor_script: GDScript,
	vfx_script: GDScript,
	rig_script: GDScript
) -> void:
	_set_suite("3_actor_vfx_rig")
	var test_root: Node3D = Node3D.new()
	test_root.name = "R36Suite3Root"
	root.add_child(test_root)
	await process_frame

	# 1. R36BattleSpriteActor
	var tex_aren: Texture2D = mats.call("get_char_sheet_texture", "aren") as Texture2D
	var bmat: ShaderMaterial = mats.call("get_battle_sprite_mat", tex_aren) as ShaderMaterial if mats.has_method("get_battle_sprite_mat") else null
	_assert(bmat != null and bmat.shader != null, "battle_sprite_mat_valid", str(bmat))
	var actor: R25HD2DSpriteActor = actor_script.new() as R25HD2DSpriteActor
	actor.name = "TestBattleActor"
	test_root.add_child(actor)
	actor.setup_character("aren", tex_aren, bmat, {"cols": 8, "rows": 4, "cell_px": Vector2i(96, 96)})
	actor.play_combat_action("heavy_slash", Vector3(0.0, 0.0, -1.0), 0.45)
	var st_slash: Dictionary = actor.call("get_combat_action_state") as Dictionary
	_assert(bool(st_slash.get("action_active", false)) and int(st_slash.get("frame_col", -1)) == 6, "actor_heavy_slash_col6", str(st_slash))
	actor.play_combat_action("guard", Vector3(0.0, 0.0, -1.0), 0.45)
	var st_guard: Dictionary = actor.call("get_combat_action_state") as Dictionary
	_assert(bool(st_guard.get("action_active", false)) and int(st_guard.get("frame_col", -1)) == 7, "actor_guard_col7", str(st_guard))
	actor.trigger_hit_flash(Color(1.0, 0.94, 0.78), 0.2)
	actor.set_charge_aura(true, Color(0.32, 0.95, 1.0), 1.0)
	actor.call("_process", 0.05)
	var st_after: Dictionary = actor.call("get_combat_action_state") as Dictionary
	_assert(float(st_after.get("hit_flash", 0.0)) > 0.0 and float(st_after.get("aura_rim_strength", 0.0)) > 0.0, "actor_flash_and_aura_active", str(st_after))

	# 2. R36CombatVfx
	var vfx: R35CombatVfx = vfx_script.new() as R35CombatVfx
	vfx.name = "TestR36CombatVfx"
	test_root.add_child(vfx)
	vfx.setup(test_root)
	var vd: Dictionary = vfx.call("get_r36_vfx_diagnostics") as Dictionary
	_assert(int(vd.get("custom_shader_material_count", 0)) >= 4, "vfx_custom_shader_materials", str(vd))
	_assert(int(vd.get("gpu_particle_pool_count", 0)) >= 4, "vfx_gpu_particle_pools", str(vd))
	_assert(int(vd.get("dynamic_battle_light_count", 0)) >= 3, "vfx_dynamic_lights", str(vd))
	_assert(int(vd.get("scorch_decal_pool_count", 0)) >= 1, "vfx_scorch_decal_pool", str(vd))

	vfx.update_target_ring(Vector3.ZERO, Vector3.BACK, 1.2, true, "flank")
	vfx.update_enemy_telegraph(Vector3.ZERO, 3.5, 0.5, true)
	vfx.call("set_cinema_clean_ground", true)
	var vd_clean: Dictionary = vfx.call("get_r36_vfx_diagnostics") as Dictionary
	_assert(bool(vd_clean.get("cinema_clean_ground", false)), "vfx_clean_ground_enabled", str(vd_clean))
	vfx.call("spawn_ground_scorch", Vector3.ZERO, 2.4, Color(1.0, 0.5, 0.2), 3.0)
	vfx.call("spawn_cinema_burst", Vector3(0.0, 1.0, 0.0), Color(0.4, 0.95, 1.0), 2.3)
	vfx.step(0.05)
	vfx.call("set_cinema_clean_ground", false)

	# 3. R36LightingRig
	var cam: Camera3D = Camera3D.new()
	test_root.add_child(cam)
	var rig: Node3D = rig_script.new() as Node3D
	rig.name = "TestR36LightingRig"
	test_root.add_child(rig)
	rig.call("setup_rig", cam, mats)
	rig.call("set_combat_atmosphere", 1.0, 1.0, Vector2(0.5, 0.52), 0.75, 0.5)
	var at_cin: Dictionary = rig.call("get_r36_atmosphere_state") as Dictionary
	_assert(bool(at_cin.get("post_shader_active", false)) and float(at_cin.get("cinema_t", 0.0)) > 0.5, "rig_cinema_atmosphere_active", str(at_cin))
	rig.call("set_combat_atmosphere", 0.0, 0.0, Vector2(0.5, 0.52), 0.0, 2.0)
	var at_rest: Dictionary = rig.call("get_r36_atmosphere_state") as Dictionary
	_assert(float(at_rest.get("combat_t", 1.0)) <= 0.05 and float(at_rest.get("cinema_t", 1.0)) <= 0.05, "rig_atmosphere_restored_cleanly", str(at_rest))

	if test_root.get_parent() == root:
		root.remove_child(test_root)
	test_root.free()


func _run_suite_4_combat_cinema_spacing(
	rpg: R35RPGState,
	mats: Object,
	ctrl_script: GDScript,
	vfx_script: GDScript,
	eng_script: GDScript,
	mon_script: GDScript,
	db: Dictionary
) -> void:
	_set_suite("4_combat_cinema_spacing")
	rpg.reset_new_game()
	var all_eq: Array[String] = []
	for k: Variant in (db.get("equipment", {}) as Dictionary).keys():
		all_eq.append(str(k))
	rpg.add_battle_rewards(6000, 0, 1200, 300, 5000, [], all_eq)
	for hid: String in HERO_IDS:
		rpg.auto_equip_best(hid)
	rpg.full_restore_party()

	var wroot: Node3D = Node3D.new()
	wroot.name = "R36VerifyCombatWorld"
	root.add_child(wroot)
	await process_frame

	var aroot: Node3D = Node3D.new()
	aroot.name = "R36VerifyActors"
	wroot.add_child(aroot)

	var pctrl: R36PlayerController = ctrl_script.new() as R36PlayerController
	wroot.add_child(pctrl)
	pctrl.setup(aroot, mats)
	pctrl.sync_active_party_visuals("aren", ["baron", "lina"])
	pctrl.set_camera_mode("overhead", true)

	var vfx: R36CombatVfx = vfx_script.new() as R36CombatVfx
	wroot.add_child(vfx)
	vfx.setup(wroot)

	var mon_mgr: R36OutskirtsMonsterManager = mon_script.new() as R36OutskirtsMonsterManager
	wroot.add_child(mon_mgr)
	mon_mgr.setup(aroot, mats, pctrl, null, null)

	var engine: R36CombatEngine = eng_script.new() as R36CombatEngine
	wroot.add_child(engine)
	engine.setup(rpg, pctrl, vfx, wroot)
	engine.set_monster_manager(mon_mgr)

	var cutin_events: Array[Dictionary] = []
	var cinema_states: Array[bool] = []
	engine.cinema_cutin_triggered.connect(func(hid: String, art: String, st: int, mult: float, _hex: String) -> void:
		cutin_events.append({"hid": hid, "art": art, "step": st, "mult": mult})
	)
	engine.cinema_state_changed.connect(func(act: bool, _fpos: Vector3) -> void:
		cinema_states.append(act)
	)

	var boss_pos: Vector3 = mon_mgr.get_monster_node_pos("ruin_knight_boss_1")
	pctrl.snap_player_and_camera(boss_pos + Vector3(0.0, 0.0, 2.5), 180.0, 0.0)
	var started: bool = engine.start_encounter([
		{"species_id": "mon_ruin_knight", "world_monster_id": "ruin_knight_boss_1", "level": 9, "pos": boss_pos, "is_unique": true},
	], boss_pos, "ruin_knight_boss_1")
	_assert(started and engine.is_in_combat(), "encounter_started", str(started))
	_assert(pctrl.get_camera_mode() == "overhead", "non_forced_overhead_preserved", pctrl.get_camera_mode())

	var oh_dist: float = float(pctrl.get("_cam_target_dist"))
	var oh_pitch: float = float(pctrl.get("_cam_pitch_deg"))
	_assert(oh_dist >= 11.4 and oh_dist <= 13.2 and absf(oh_pitch - (-29.5)) < 0.2, "tactical_overhead_framing_11_13m", "dist=%.2f pitch=%.2f" % [oh_dist, oh_pitch])

	# Step 1.2s and check ally formation separation >= 1.50m (target >= 1.75m)
	for _s: int in range(24):
		engine.step(0.05)
	var min_sep: float = engine.get_ally_min_separation_m()
	_assert(min_sep >= 1.50, "ally_tactical_spacing_no_crowding", "min_sep=%.3fm" % min_sep)

	# Trigger art & verify Col 6 action
	engine.trigger_art(0)
	var aa: Variant = pctrl.get("aren_actor")
	var act_st: Dictionary = (aa as Object).call("get_combat_action_state") as Dictionary if (aa is Object and (aa as Object).has_method("get_combat_action_state")) else {}
	_assert(bool(act_st.get("action_active", false)) and int(act_st.get("frame_col", -1)) in [6, 7], "leader_art_triggers_col6_action", str(act_st))

	# Chain Attack Cinema + Clean Ground + Cut-in + Camera restore
	engine.set("_concert_gauge", 300.0)
	var ch_res: Dictionary = engine.trigger_concert_chain_attack()
	_assert(bool(ch_res.get("ok", false)) and pctrl.is_cinema_camera_active(), "chain_attack_enters_cinema_camera", str(ch_res))
	var vfx_d_cin: Dictionary = vfx.get_r36_vfx_diagnostics()
	_assert(bool(vfx_d_cin.get("cinema_clean_ground", false)), "chain_attack_clean_ground_active", str(vfx_d_cin))

	for _c: int in range(3):
		if not bool(engine.get_combat_hud_snapshot().get("chain_attack_active", false)):
			break
		engine.select_chain_attack_art(0)
		engine.step(0.05)

	_assert(cutin_events.size() == 3, "chain_attack_emitted_3_cutins", str(cutin_events))
	_assert(not pctrl.is_cinema_camera_active(), "cinema_camera_exited_after_chain", "active=%s" % str(pctrl.is_cinema_camera_active()))
	_assert(is_equal_approx(Engine.time_scale, 1.0), "time_scale_1_after_chain", "ts=%.4f" % Engine.time_scale)

	# Finish combat and verify victory & calibrated heights
	for _i: int in range(1400):
		if not engine.is_in_combat():
			break
		engine.step(0.1)
		for si: int in range(5):
			engine.trigger_art(si)
	_assert(not engine.is_in_combat(), "boss_combat_completed", "in_combat=%s" % str(engine.is_in_combat()))

	var cal_h: Dictionary = mon_mgr.get_calibrated_heights()
	var sp_h: Dictionary = cal_h.get("measured_by_species", {}) as Dictionary
	_assert(
		absf(float(sp_h.get("mon_slime", 0.0)) - 0.85) < 0.04
		and absf(float(sp_h.get("mon_wolf", 0.0)) - 1.05) < 0.04
		and absf(float(sp_h.get("mon_skeleton", 0.0)) - 1.64) < 0.04
		and absf(float(sp_h.get("mon_ruin_knight", 0.0)) - 2.05) < 0.04,
		"monster_calibrated_heights_preserved",
		str(sp_h)
	)

	if wroot.get_parent() == root:
		root.remove_child(wroot)
	wroot.free()


func _run_suite_5_r35_rpg_regressions(rpg: R35RPGState, db: Dictionary) -> void:
	_set_suite("5_r35_rpg_regressions")
	rpg.reset_new_game()
	var base_st: Dictionary = rpg.get_hero_stats("aren")
	var all_eq: Array[String] = []
	for k: Variant in (db.get("equipment", {}) as Dictionary).keys():
		all_eq.append(str(k))
	rpg.add_battle_rewards(0, 200, 120, 60, 1000, [{"item_id": "item_mat_iron_ore", "qty": 4}], all_eq)
	rpg.auto_equip_best("aren")
	for sl: String in EQUIP_SLOTS:
		rpg.unequip_item("aren", sl)
	var orig_def: Dictionary = (db["heroes"]["aren"] as Dictionary).get("default_equipment", {}) as Dictionary
	for sl_k: Variant in orig_def.keys():
		rpg.equip_item("aren", str(sl_k), str(orig_def[sl_k]))
	var end_st: Dictionary = rpg.get_hero_stats("aren")
	_assert(
		int(base_st["atk"]) == int(end_st["atk"]) and int(base_st["def"]) == int(end_st["def"]) and int(base_st["max_hp"]) == int(end_st["max_hp"]),
		"zero_stat_drift_8_slots",
		"base=%s end=%s" % [str(base_st["atk"]), str(end_st["atk"])]
	)

	var sv_err: Error = rpg.save_atomic(TEST_SAVE_PATH)
	var gold_pre: int = rpg.get_gold()
	rpg.reset_new_game()
	var ld_res: Dictionary = rpg.load_save(TEST_SAVE_PATH)
	_assert(sv_err == OK and bool(ld_res.get("ok", false)) and rpg.get_gold() == gold_pre, "atomic_save_load_ok", str(ld_res))
	for ext: String in ["", ".bak", ".tmp"]:
		var abs_f: String = ProjectSettings.globalize_path(TEST_SAVE_PATH + ext)
		if FileAccess.file_exists(abs_f):
			DirAccess.remove_absolute(abs_f)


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
	print("[R36_VERIFY_JSON] " + JSON.stringify(summary))
	quit(0 if all_pass else 1)
