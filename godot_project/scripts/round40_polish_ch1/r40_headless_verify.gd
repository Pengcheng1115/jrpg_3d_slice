extends SceneTree

## Round 40 Headless Verification Suite
## Tests all 5 Round 40 pillars + full scene/script compilation + v3 RPG state & Ch1 systems.

const R40_BASE: String = "res://scripts/round40_polish_ch1/"
const REPORT_REL_PATH: String = "deliverables/round40/r40_headless_report.json"

var _checks: Dictionary = {}
var _details: Dictionary = {}


func _initialize() -> void:
	root.size = Vector2i(1920, 1080)
	_run_all()


func _record(key: String, passed: bool, detail: Variant = {}) -> void:
	_checks[key] = passed
	_details[key] = detail
	print("[R40 HEADLESS] %s = %s" % [key, "PASS" if passed else "FAIL"])
	if not passed:
		print("  detail: %s" % JSON.stringify(detail))


func _project_root() -> String:
	return ProjectSettings.globalize_path("res://").get_base_dir()


func _ensure_dir(abs_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(abs_dir)


func _write_json(abs_path: String, data: Dictionary) -> void:
	_ensure_dir(abs_path.get_base_dir())
	var f: FileAccess = FileAccess.open(abs_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "\t") + "\n")
		f.close()


func _check_icon_frames_recursive(node: Node, out: Dictionary, min_px: float = 56.0) -> void:
	if node is Control:
		var ctrl: Control = node as Control
		if not ctrl.is_visible_in_tree():
			return
		if ctrl.name == "R40SquareIconFrame":
			out["count"] = int(out.get("count", 0)) + 1
			var sz: Vector2 = ctrl.size
			if sz.x < min_px or sz.y < min_px or absf(sz.x - sz.y) > 2.0:
				out["bad_count"] = int(out.get("bad_count", 0)) + 1
	for ch: Node in node.get_children():
		_check_icon_frames_recursive(ch, out, min_px)


func _run_all() -> void:
	# 1. Script & Scene Compilation
	var req_scripts: Array[String] = [
		"r40_materials.gd",
		"r40_lighting_rig.gd",
		"r40_battle_sprite_actor.gd",
		"r40_ch1_world_builder.gd",
		"r40_gather_manager.gd",
		"r40_rpg_state.gd",
		"r40_player_controller.gd",
		"r40_ui_hud.gd",
		"r40_interaction_manager.gd",
		"r40_monster_manager.gd",
		"r40_combat_engine.gd",
		"r40_growth_menu_ui.gd",
		"r40_town_services_ui.gd",
		"r40_windbell_city_scene.gd",
	]
	var compiled_cnt: int = 0
	var missing_scripts: Array[String] = []
	for sname: String in req_scripts:
		var spath: String = R40_BASE + sname
		var scr: GDScript = ResourceLoader.load(spath) as GDScript
		if scr != null and scr.can_instantiate():
			compiled_cnt += 1
		else:
			missing_scripts.append(spath)
	var scene_res: PackedScene = ResourceLoader.load("res://scenes/round40_polish_ch1/r40_windbell_city.tscn") as PackedScene
	var scene_ok: bool = (scene_res != null)
	_record("r40_scripts_and_scene_compile", (compiled_cnt == req_scripts.size() and scene_ok), {
		"compiled": compiled_cnt,
		"expected": req_scripts.size(),
		"missing": missing_scripts,
		"scene_ok": scene_ok,
	})

	# 2. R40 Materials: 13 NPC 128px sheets + 3 Ch1 monster sheets (0 mipmaps)
	var mats_scr: GDScript = ResourceLoader.load(R40_BASE + "r40_materials.gd") as GDScript
	var mats: Object = mats_scr.new() if mats_scr != null else null
	var mat_info: Dictionary = mats.call("get_r40_material_info") as Dictionary if (mats != null and mats.has_method("get_r40_material_info")) else {}
	var mon_sheets_ok: int = 0
	for mk: String in ["mon_road_bandit", "mon_moss_stalker", "mon_siphon_golem"]:
		var mp: String = "res://assets/round40_polish_ch1/sprites/monsters/%s_sheet.png" % mk
		var t: Texture2D = ResourceLoader.load(mp) as Texture2D
		if t != null:
			var img: Image = t.get_image()
			if img != null and img.get_width() >= 768 and img.get_height() >= 384 and not img.has_mipmaps():
				mon_sheets_ok += 1
	var mats_ok: bool = (
		int(mat_info.get("r40_npc_sheets_on_disk", 0)) == 13
		and int(mat_info.get("r40_npc_sheets_mip0_ok", 0)) == 13
		and int(mat_info.get("r40_npc_sheets_128px_ok", 0)) == 13
		and mon_sheets_ok == 3
	)
	_record("r40_materials_npc_and_ch1_sheets", mats_ok, {"mat_info": mat_info, "mon_sheets_ok": mon_sheets_ok})

	# 3. Pillar 1 & Pillar 2: NPC 128px Proportions + Zero-Lag IME-Safe Dialogue
	await process_frame
	var sandbox: Node3D = Node3D.new()
	sandbox.name = "R40HeadlessSandbox"
	root.add_child(sandbox)
	await process_frame

	var hud_scr: GDScript = ResourceLoader.load(R40_BASE + "r40_ui_hud.gd") as GDScript
	var ui_hud: CanvasLayer = hud_scr.new() as CanvasLayer
	sandbox.add_child(ui_hud)

	var rig_scr: GDScript = ResourceLoader.load(R40_BASE + "r40_lighting_rig.gd") as GDScript
	var rig: Node3D = rig_scr.new() as Node3D
	sandbox.add_child(rig)
	rig.call("setup_rig", null, mats)

	var pctrl_scr: GDScript = ResourceLoader.load(R40_BASE + "r40_player_controller.gd") as GDScript
	var player_ctrl: Node = pctrl_scr.new() as Node
	sandbox.add_child(player_ctrl)
	var dummy_contract: Dictionary = {"default_spawn": {"pos": [2.8, 18.0, 44.5], "yaw": 180.0, "cam_yaw": 0.0}}
	player_ctrl.call("setup", sandbox, mats, rig, dummy_contract)

	var imgr_scr: GDScript = ResourceLoader.load(R40_BASE + "r40_interaction_manager.gd") as GDScript
	var imgr: Node = imgr_scr.new() as Node
	sandbox.add_child(imgr)
	imgr.call("setup", sandbox, mats, player_ctrl, {}, ui_hud)
	var extra_npc_specs: Array[Dictionary] = [
		{"id": "morris", "name_zh": "镇长莫里斯", "char_key": "morris", "pos": Vector3(2.8, 18.0, 42.2)},
		{"id": "mia", "name_zh": "烘焙师米娅", "char_key": "mia", "pos": Vector3(8.0, 18.0, 42.2)},
		{"id": "hawk", "name_zh": "锻造师霍克", "char_key": "hawk", "pos": Vector3(-8.0, 18.0, 42.2)},
		{"id": "marta", "name_zh": "药剂师玛塔", "char_key": "marta", "pos": Vector3(12.0, 18.0, 40.0)},
		{"id": "owen", "name_zh": "商人欧文", "char_key": "owen", "pos": Vector3(-12.0, 18.0, 40.0)},
		{"id": "clara", "name_zh": "圣堂修女克拉拉", "char_key": "clara", "pos": Vector3(15.0, 18.0, 40.0)},
		{"id": "guard_rain", "name_zh": "守卫雷恩", "char_key": "guard_rain", "pos": Vector3(-15.0, 18.0, 40.0)},
		{"id": "harold", "name_zh": "协会会长哈罗德", "char_key": "harold", "pos": Vector3(18.0, 18.0, 40.0)},
		{"id": "bard", "name_zh": "吟游诗人", "char_key": "bard", "pos": Vector3(-18.0, 18.0, 40.0)},
		{"id": "merchant", "name_zh": "行脚商", "char_key": "merchant", "pos": Vector3(21.0, 18.0, 40.0)},
	]
	imgr.call("_spawn_all_npcs", extra_npc_specs)
	await process_frame

	var npc_diag: Dictionary = imgr.call("get_npc_proportion_diagnostics") as Dictionary
	var by_key: Dictionary = npc_diag.get("by_key", {}) as Dictionary
	var max_h_err: float = 0.0
	for kv: Variant in by_key.values():
		if kv is Dictionary:
			var kd: Dictionary = kv as Dictionary
			max_h_err = maxf(max_h_err, absf(float(kd.get("visual_h_m", 0.0)) - float(kd.get("target_h_m", 0.0))))
	var vf_h: float = float((by_key.get("villager_f", {}) as Dictionary).get("visual_h_m", 9.9))
	var mia_h: float = float((by_key.get("mia", {}) as Dictionary).get("visual_h_m", 0.0))
	var aren_h: float = float(player_ctrl.call("get_hero_target_height_m", "aren")) if player_ctrl.has_method("get_hero_target_height_m") else 1.70
	var npc_prop_ok: bool = (
		bool(npc_diag.get("all_r39_actors", false))
		and bool(npc_diag.get("all_r39_shaders", false))
		and bool(npc_diag.get("all_mip0", false))
		and bool(npc_diag.get("all_128_cells", false))
		and bool(npc_diag.get("all_heights_calibrated", false))
		and max_h_err <= 0.03
		and int(npc_diag.get("npc_count", 0)) >= 13
		and int(npc_diag.get("unique_char_keys", 0)) >= 13
		and vf_h < aren_h
		and absf(mia_h - 1.56) <= 0.03
	)
	_record("pillar1_npc_128px_proportions", npc_prop_ok, {"npc_diag": npc_diag, "max_h_err": max_h_err, "aren_h": aren_h})

	# Pillar 2: Trigger Morris 4-line dialogue & inject 4 IME-mode (keycode=KEY_NONE, physical_keycode=KEY_E) presses
	imgr.call("interact_with_id", "morris")
	await process_frame
	var hud_dlg_open: Dictionary = ui_hud.call("get_r40_dialogue_ui_diagnostics") as Dictionary
	var seq_trace: Array[int] = []
	seq_trace.append(int(imgr.get("_seq_idx")) if bool(imgr.get("_seq_active")) else -1)
	for _i: int in range(4):
		await create_timer(0.11).timeout
		var ev_d: InputEventKey = InputEventKey.new()
		ev_d.physical_keycode = KEY_E
		ev_d.keycode = KEY_NONE
		ev_d.pressed = true
		ev_d.echo = false
		root.push_input(ev_d)
		await process_frame
		var ev_u: InputEventKey = InputEventKey.new()
		ev_u.physical_keycode = KEY_E
		ev_u.keycode = KEY_NONE
		ev_u.pressed = false
		ev_u.echo = false
		root.push_input(ev_u)
		await process_frame
		seq_trace.append(int(imgr.get("_seq_idx")) if bool(imgr.get("_seq_active")) else -1)

	var dlg_diag: Dictionary = imgr.call("get_dialogue_diagnostics") as Dictionary
	var hud_dlg_diag: Dictionary = ui_hud.call("get_r40_dialogue_ui_diagnostics") as Dictionary
	var dlg_ok: bool = (
		seq_trace == [0, 1, 2, 3, -1]
		and not bool(dlg_diag.get("seq_active", true))
		and bool(dlg_diag.get("locked_morris_lines_intact", false))
		and bool(dlg_diag.get("locked_mia_lines_intact", false))
		and int(hud_dlg_diag.get("r40_dlg_alloc_count", 99)) == 0
		and int(hud_dlg_open.get("dlg_body_font_px", 0)) >= 22
		and not bool(hud_dlg_open.get("exp_quick_wrap_visible", true))
		and bool(hud_dlg_diag.get("exp_quick_wrap_visible", false))
	)
	_record("pillar2_dialogue_ime_zero_lag", dlg_ok, {"seq_trace": seq_trace, "dlg_diag": dlg_diag, "hud_dlg_open": hud_dlg_open, "hud_dlg": hud_dlg_diag})

	# 4. Pillar 4 & Ch1 RPG State: OOC Recovery + Quests + Organ + Wind Seal Stage 1 + Waystones + Save v3
	var rpg_scr: GDScript = ResourceLoader.load(R40_BASE + "r40_rpg_state.gd") as GDScript
	var rpg: Node = rpg_scr.new() as Node
	sandbox.add_child(rpg)
	var db_ok: bool = bool(rpg.call("setup"))

	for hid: String in rpg.call("get_hero_order"):
		var hrec: Dictionary = rpg.call("get_hero_stats", hid) as Dictionary
		var mhp: int = maxi(100, int(hrec.get("max_hp", 100)))
		rpg.call("set_hero_hp", hid, 0 if hid == "baron" else int(round(float(mhp) * 0.40)))
	rpg.call("ensure_post_combat_revive", 0.35)
	var b_after_rev: Dictionary = rpg.call("get_hero_stats", "baron") as Dictionary
	var b_min_35: int = int(ceil(float(int(b_after_rev.get("max_hp", 100))) * 0.35))
	var revive_ok: bool = int(b_after_rev.get("hp", 0)) >= b_min_35

	var combat_suppressed: Dictionary = rpg.call("step_out_of_combat_recovery", 0.5, true) as Dictionary
	var healed_during_combat: bool = (int(combat_suppressed.get("healed_total", 0)) == 0)
	for _t: int in range(50):
		var snap_r: Dictionary = rpg.call("step_out_of_combat_recovery", 0.1, false) as Dictionary
		ui_hud.call("update_out_of_combat_regen_hud", snap_r)
	var ooc_full_ok: bool = bool(rpg.call("is_party_full_hp"))
	_record("pillar4_ooc_auto_recovery_and_revive", (revive_ok and healed_during_combat and ooc_full_ok), {
		"revive_ok": revive_ok,
		"healed_during_combat_zero": healed_during_combat,
		"ooc_full_ok": ooc_full_ok,
	})

	# Ch1 Quests, Wind Seal Stage 1, 44 Chests, 7 Waystones, v3 Save/Load
	rpg.call("record_gather_stat", "east", "item_herb", 1)
	rpg.call("record_gather_stat", "east", "item_herb", 1)
	rpg.call("record_monster_defeated", "mon_slime", 2)
	rpg.call("notify_quest_event", "visit_world_gate", "world_gate_east", 1)
	rpg.call("turnin_quest", "q_main_windbell_journey")

	rpg.call("accept_quest", "q_main_ch1_east_escort")
	rpg.call("record_monster_defeated", "mon_road_bandit", 2)
	var east_ready: String = str(rpg.call("get_quest_status", "q_main_ch1_east_escort"))
	rpg.call("turnin_quest", "q_main_ch1_east_escort")
	rpg.call("accept_quest", "q_main_ch1_west_mill_ruin")
	rpg.call("inspect_landmark", "r40_orph_organ_relief")
	rpg.call("record_monster_defeated", "mon_moss_stalker", 2)
	var west_ready: String = str(rpg.call("get_quest_status", "q_main_ch1_west_mill_ruin"))
	rpg.call("turnin_quest", "q_main_ch1_west_mill_ruin")
	rpg.call("accept_quest", "q_main_ch1_siphon_boss")
	var aren_pre: Dictionary = rpg.call("get_hero_stats", "aren") as Dictionary
	rpg.call("record_monster_defeated", "mon_siphon_golem", 1)
	rpg.call("unlock_wind_seal_stage", 1)
	var aren_post: Dictionary = rpg.call("get_hero_stats", "aren") as Dictionary
	var arts_st: Dictionary = rpg.call("get_hero_arts_state", "aren") as Dictionary
	var seal_arts: Array = arts_st.get("unlocked", []) as Array
	var seal_ok: bool = (
		int(rpg.call("get_wind_seal_stage")) == 1
		and seal_arts.has("art_aren_gale_flash")
		and int(aren_post.get("agi", 0)) >= int(aren_pre.get("agi", 0)) + 6
		and float(aren_post.get("crit", 0.0)) >= float(aren_pre.get("crit", 0.0)) + 0.075
	)
	rpg.call("discover_waystone", "waystone_west_mill")
	var snap_save: Dictionary = rpg.call("capture_state") as Dictionary
	rpg.call("reset_new_game")
	var loaded_ok: bool = bool(rpg.call("apply_state", snap_save))
	var post_load_seal: int = int(rpg.call("get_wind_seal_stage"))
	var rpg_diag: Dictionary = rpg.call("get_r40_state_diagnostics") as Dictionary
	var ch1_rpg_ok: bool = (
		db_ok
		and east_ready == "ready"
		and west_ready == "ready"
		and seal_ok
		and loaded_ok
		and post_load_seal == 1
		and int(rpg_diag.get("quests_count", 0)) >= 18
		and int(rpg_diag.get("chests_count", 0)) == 44
		and (rpg.call("get_waystones") as Array).size() == 7
	)
	_record("pillar5_rpg_ch1_quests_seal_waystones_save", ch1_rpg_ok, {
		"east_ready": east_ready,
		"west_ready": west_ready,
		"seal_ok": seal_ok,
		"post_load_seal": post_load_seal,
		"rpg_diag": rpg_diag,
	})

	# 5. Pillar 3: Bright Sunlit UI Typography & Square Icon Frames
	var th_scr: GDScript = ResourceLoader.load("res://scripts/round38_polish/r38_ui_theme.gd") as GDScript
	var ui_theme: RefCounted = th_scr.new() as RefCounted if th_scr != null else null

	var svc_scr: GDScript = ResourceLoader.load(R40_BASE + "r40_town_services_ui.gd") as GDScript
	var svc_ui: CanvasLayer = svc_scr.new() as CanvasLayer
	sandbox.add_child(svc_ui)
	svc_ui.call("setup", rpg, ui_theme)
	svc_ui.call("open_service", "harbor_market", "南湾海港集市")
	await process_frame
	await process_frame
	var hm_diag: Dictionary = svc_ui.call("get_r40_typography_diagnostics") as Dictionary
	var hm_icons: Dictionary = {"count": 0, "bad_count": 0}
	_check_icon_frames_recursive(svc_ui, hm_icons, 56.0)
	svc_ui.call("close_service")

	svc_ui.call("open_service", "weapon_shop", "霍克锻造工坊")
	await process_frame
	await process_frame
	var ws_diag: Dictionary = svc_ui.call("get_r40_typography_diagnostics") as Dictionary
	var ws_icons: Dictionary = {"count": 0, "bad_count": 0}
	_check_icon_frames_recursive(svc_ui, ws_icons, 56.0)
	svc_ui.call("close_service")

	var gm_scr: GDScript = ResourceLoader.load(R40_BASE + "r40_growth_menu_ui.gd") as GDScript
	var gm_ui: CanvasLayer = gm_scr.new() as CanvasLayer
	sandbox.add_child(gm_ui)
	gm_ui.call("setup", rpg, ui_theme)
	gm_ui.call("open_tab", "items")
	await process_frame
	await process_frame
	var gm_items: Dictionary = gm_ui.call("get_r40_growth_typography_diagnostics") as Dictionary
	gm_ui.call("open_tab", "quests")
	await process_frame
	await process_frame
	var gm_quests: Dictionary = gm_ui.call("get_r40_growth_typography_diagnostics") as Dictionary
	gm_ui.call("open_tab", "party_save")
	await process_frame
	var gm_ws: Dictionary = gm_ui.call("get_r40_growth_typography_diagnostics") as Dictionary
	gm_ui.call("close_menu")

	var ui_ok: bool = (
		int(hm_diag.get("min_font_px", 0)) >= 14
		and int(hm_diag.get("item_title_font_px", 0)) >= 19
		and int(hm_diag.get("item_desc_font_px", 0)) >= 15
		and int(hm_diag.get("offscreen_count", 99)) == 0
		and int(hm_icons.get("count", 0)) >= 1
		and int(hm_icons.get("bad_count", 99)) == 0
		and int(ws_diag.get("min_font_px", 0)) >= 14
		and int(ws_diag.get("item_title_font_px", 0)) >= 19
		and int(ws_diag.get("offscreen_count", 99)) == 0
		and int(gm_items.get("min_font_px", 0)) >= 14
		and int(gm_items.get("item_title_font_px", 0)) >= 18
		and int(gm_items.get("offscreen_count", 99)) == 0
		and int(gm_quests.get("min_font_px", 0)) >= 14
		and int(gm_ws.get("waystone_count", 0)) == 7
		and int(gm_ws.get("wind_seal_stage", 0)) == 1
	)
	_record("pillar3_ui_typography_and_square_icons", ui_ok, {
		"harbor_market": hm_diag,
		"hm_icons": hm_icons,
		"weapon_shop": ws_diag,
		"growth_items": gm_items,
		"growth_quests": gm_quests,
		"growth_waystones": gm_ws,
	})

	# 6. Pillar 5 World / Gather 50 / Monsters 36 / Combat / Lighting / Physics Bounds
	var rig_sum: Dictionary = rig.call("get_lighting_summary") as Dictionary
	var ch1_scr: GDScript = ResourceLoader.load(R40_BASE + "r40_ch1_world_builder.gd") as GDScript
	var ch1_world: Node = ch1_scr.new() as Node
	sandbox.add_child(ch1_world)
	ch1_world.call("setup", sandbox, mats, dummy_contract)
	ch1_world.call("build_all")
	var wstats: Dictionary = ch1_world.call("get_ch1_world_stats") as Dictionary
	var plaza_y: float = float(ch1_world.call("sample_ground_y", -304.0, 0.0))

	var g_scr: GDScript = ResourceLoader.load(R40_BASE + "r40_gather_manager.gd") as GDScript
	var gmgr: Node = g_scr.new() as Node
	sandbox.add_child(gmgr)
	gmgr.call("setup", sandbox, mats)
	gmgr.call("build_all")
	var raw_ex: Variant = ch1_world.call("get_extra_gather_specs")
	var ex_specs: Array[Dictionary] = []
	if raw_ex is Array:
		for sv: Variant in (raw_ex as Array):
			if sv is Dictionary:
				ex_specs.append(sv as Dictionary)
	var extra_added: int = int(gmgr.call("add_extra_gather_specs", ex_specs))
	var gdiag: Dictionary = gmgr.call("get_gather_diagnostics") as Dictionary

	var ob_scr: GDScript = ResourceLoader.load("res://scripts/round37_emerald_highlands/r37_highlands_builder.gd") as GDScript
	var ob: Node = ob_scr.new() as Node
	sandbox.add_child(ob)
	var mm_scr: GDScript = ResourceLoader.load(R40_BASE + "r40_monster_manager.gd") as GDScript
	var mmgr: Node = mm_scr.new() as Node
	sandbox.add_child(mmgr)
	mmgr.call("set_ch1_world_builder", ch1_world)
	mmgr.call("setup", sandbox, mats, player_ctrl, ob, ui_hud)
	mmgr.call("step", 0.05, 0.05, Vector3(0.0, 18.0, 44.5), false)
	mmgr.call("restore_all_monsters")
	var mdiag: Dictionary = mmgr.call("get_monster_diagnostics") as Dictionary

	var ce_scr: GDScript = ResourceLoader.load(R40_BASE + "r40_combat_engine.gd") as GDScript
	var ce: Node = ce_scr.new() as Node
	sandbox.add_child(ce)
	var cdiag: Dictionary = ce.call("get_r40_combat_diagnostics") as Dictionary if ce.has_method("get_r40_combat_diagnostics") else {}
	var pdiag: Dictionary = player_ctrl.call("get_r40_physics_diagnostics") as Dictionary if player_ctrl.has_method("get_r40_physics_diagnostics") else {}

	var ch1_world_ok: bool = (
		bool(rig_sum.get("r40_west_mill_clearance_ok", false))
		and int(wstats.get("chests", 0)) == 8
		and int(wstats.get("interacts", 0)) == 5
		and int(wstats.get("extra_gather_nodes", 0)) == 6
		and bool(wstats.get("windmill_rotor_ok", false))
		and not is_nan(plaza_y) and plaza_y >= 8.95
		and extra_added == 6
		and int(gdiag.get("total", 0)) == 50
		and int(mdiag.get("ch1_monster_count", 0)) == 10
		and int(mdiag.get("total_monster_count", 0)) == 36
		and is_equal_approx(float(pdiag.get("r40_world_min_x", 0.0)), -342.0)
	)
	_record("pillar5_world_gather50_monsters36_combat_bounds", ch1_world_ok, {
		"rig_sum": rig_sum,
		"wstats": wstats,
		"plaza_y": plaza_y,
		"gather_diag": gdiag,
		"monster_diag": mdiag,
		"combat_diag": cdiag,
		"player_diag": pdiag,
	})

	var all_pass: bool = true
	var pass_cnt: int = 0
	for k: String in _checks.keys():
		if bool(_checks[k]):
			pass_cnt += 1
		else:
			all_pass = false

	var report: Dictionary = {
		"suite": "r40_headless_verify",
		"all_pass": all_pass,
		"passed": pass_cnt,
		"total": _checks.size(),
		"checks": _checks,
		"details": _details,
	}
	var out_abs: String = _project_root().path_join(REPORT_REL_PATH)
	_write_json(out_abs, report)
	print("[R40 HEADLESS SUMMARY] %d/%d all_pass=%s -> %s" % [pass_cnt, _checks.size(), str(all_pass), out_abs])
	quit(0 if all_pass else 1)
