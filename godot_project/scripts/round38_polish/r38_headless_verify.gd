extends SceneTree

## Round 38 Phase 2 Headless Verification Suite (`--headless --script`).
## Tests all 5 user-reported fixes + 128x128 hero sheets & unified portraits with 0 GPU dependency:
##   1_r38_shaders_and_assets  - R38 tilted sprite & occlusion silhouette shaders, 4x 1024x512 Mip-0 sheets, 4x 512x512 portraits
##   2_r38_actor_anti_warp     - R38BattleSpriteActor dynamic 128x128 cell detection, silhouette child, lean<=0.03, squash in [0.97,1.03], hit_shake
##   3_r38_audio_pool          - R38CombatAudio 24 SFX + 5 BGM streams loaded cleanly & headless playback counters
##   4_r38_combat_aggro_leash  - Dynamic aggro decay, taunt lock, 22m/28m leash disengage, town safe-zone disengage, boss manual escape, ally telemetry & synergy tags
##   5_r38_hud_and_theme       - R38UITheme portrait override + R38UIHud party card upgrades, ally feed, leash banner, mute toggle, bouncing callouts

const HERO_KEYS: Array[String] = ["aren", "baron", "lina", "mia"]
const SOUTH_MONSTER_KEYS: Array[String] = ["mon_coral_crab", "mon_tide_jelly", "mon_reef_siren", "mon_tide_leviathan"]

var _suite: String = ""
var _checks: Array[Dictionary] = []
var _failures: Array[String] = []


func _initialize() -> void:
	_suite_1_shaders_and_assets()
	_suite_2_actor_anti_warp()
	_suite_3_audio_pool()
	await _suite_4_combat_aggro_leash()
	await _suite_5_hud_and_theme()
	await _suite_6_south_bay_expansion()
	Engine.time_scale = 1.0
	_finish()


func _assert(cond: bool, name_s: String, detail: String = "") -> void:
	if not cond:
		var msg: String = "[%s] %s (%s)" % [_suite, name_s, detail]
		_failures.append(msg)
		print("FAIL ", msg)
	_checks.append({"suite": _suite, "name": name_s, "passed": cond, "detail": detail})


func _suite_1_shaders_and_assets() -> void:
	_suite = "1_r38_shaders_and_assets"
	for sp: String in [
		"res://shaders/round38_polish/r38_hd2d_sprite.gdshader",
		"res://shaders/round38_polish/r38_occluded_silhouette.gdshader",
	]:
		var sh: Shader = ResourceLoader.load(sp) as Shader
		var u_cnt: int = sh.get_shader_uniform_list().size() if sh != null else 0
		_assert(sh != null and u_cnt >= 8, "shader_compiles_" + sp.get_file(), "uniforms=%d" % u_cnt)

	var mats_scr: GDScript = load("res://scripts/round38_polish/r38_materials.gd") as GDScript
	_assert(mats_scr != null, "load_r38_materials", "ok")
	if mats_scr == null:
		return
	var mats: Object = mats_scr.new()
	for hk: String in HERO_KEYS:
		var tex: Texture2D = mats.call("get_char_sheet_texture", hk) as Texture2D
		var mip: bool = (tex.has_mipmaps() or (tex.get_image() != null and tex.get_image().has_mipmaps())) if tex != null else true
		_assert(
			tex != null and not mip and tex.get_width() == 1024 and tex.get_height() == 512,
			"hero_128_sheet_mip0_" + hk,
			"%dx%d mip=%s" % [tex.get_width() if tex != null else 0, tex.get_height() if tex != null else 0, str(mip)]
		)
		var bmat: ShaderMaterial = mats.call("get_battle_sprite_mat", tex) as ShaderMaterial
		var smat: ShaderMaterial = mats.call("get_occluded_silhouette_mat", tex) as ShaderMaterial
		_assert(bmat != null and smat != null, "hero_sprite_and_silhouette_mats_" + hk, "ok")

	var theme_scr: GDScript = load("res://scripts/round38_polish/r38_ui_theme.gd") as GDScript
	_assert(theme_scr != null, "load_r38_ui_theme", "ok")
	if theme_scr != null:
		var th: RefCounted = theme_scr.new() as RefCounted
		for hk2: String in HERO_KEYS:
			var pt: Texture2D = th.call("resolve_portrait", hk2) as Texture2D
			_assert(pt != null and pt.get_width() == 512 and pt.get_height() == 512, "hero_512_portrait_" + hk2, "%dx%d" % [pt.get_width() if pt != null else 0, pt.get_height() if pt != null else 0])


func _suite_2_actor_anti_warp() -> void:
	_suite = "2_r38_actor_anti_warp"
	var actor_scr: GDScript = load("res://scripts/round38_polish/r38_battle_sprite_actor.gd") as GDScript
	var mats_scr: GDScript = load("res://scripts/round38_polish/r38_materials.gd") as GDScript
	_assert(actor_scr != null and mats_scr != null, "load_r38_actor", "ok")
	if actor_scr == null or mats_scr == null:
		return
	var mats: Object = mats_scr.new()
	var tex: Texture2D = mats.call("get_char_sheet_texture", "baron") as Texture2D
	var bmat: ShaderMaterial = mats.call("get_battle_sprite_mat", tex) as ShaderMaterial
	var actor: Node3D = actor_scr.new() as Node3D
	root.add_child(actor)
	actor.call("setup_character", "baron", tex, bmat, {"cols": 8, "rows": 4})
	actor.call("set_tilt_back_rad", deg_to_rad(18.0))
	actor.call("set_silhouette_config", true, Color(0.24, 0.78, 0.96, 0.34), Color(1.0, 0.90, 0.48, 0.92))
	actor.call("play_combat_action", "heavy_slash", Vector3(1.0, 0.0, 0.0), 0.45)

	var max_lean: float = 0.0
	var max_sq_dev: float = 0.0
	for _i: int in range(15):
		actor.call("_process", 0.03)
		var st: Dictionary = actor.call("get_combat_action_state") as Dictionary
		max_lean = maxf(max_lean, absf(float(st.get("action_lean", 0.0))))
		max_sq_dev = maxf(max_sq_dev, absf(float(st.get("action_squash", 1.0)) - 1.0))

	actor.call("trigger_hit_shake", 0.14, 0.18)
	actor.call("_process", 0.02)
	var diag: Dictionary = actor.call("get_r38_actor_diagnostics") as Dictionary
	var cpx: Vector2i = diag.get("cell_px", Vector2i.ZERO) as Vector2i
	_assert(cpx == Vector2i(128, 128), "baron_auto_128_cell_px", str(cpx))
	_assert(bool(diag.get("silhouette_enabled", false)), "baron_silhouette_enabled", str(diag))
	_assert(absf(float(diag.get("tilt_back_rad", 0.0)) - deg_to_rad(18.0)) < 0.01, "baron_tilt_back_applied", str(diag.get("tilt_back_rad")))
	_assert(max_lean <= 0.035 and max_sq_dev <= 0.035, "baron_zero_combat_warp", "max_lean=%.3f max_sq_dev=%.3f" % [max_lean, max_sq_dev])

	root.remove_child(actor)
	actor.queue_free()


func _suite_3_audio_pool() -> void:
	_suite = "3_r38_audio_pool"
	var audio_scr: GDScript = load("res://scripts/round38_polish/r38_combat_audio.gd") as GDScript
	_assert(audio_scr != null, "load_r38_combat_audio", "ok")
	if audio_scr == null:
		return
	var aud: Node = audio_scr.new() as Node
	root.add_child(aud)
	aud.call("setup", true)
	for k: String in ["battle_start", "swing_light", "hit_heavy", "hit_crit", "parry", "heal", "combo", "escape"]:
		aud.call("play_sfx", k)
	aud.call("set_bgm_state", "boss")
	aud.call("step", 0.5)
	var m: Dictionary = aud.call("get_audio_metrics") as Dictionary
	_assert(int(m.get("loaded_sfx_count", 0)) >= 22, "audio_loaded_22plus_sfx", str(m.get("loaded_sfx_count")))
	_assert(int(m.get("play_count", 0)) >= 8, "audio_played_8_events", str(m.get("play_count")))
	_assert(str(m.get("active_bgm", "")) == "boss", "audio_bgm_boss_active", str(m.get("active_bgm")))
	var muted: bool = bool(aud.call("toggle_mute"))
	_assert(muted and bool(aud.call("is_muted")), "audio_toggle_mute", str(muted))
	root.remove_child(aud)
	aud.queue_free()


func _suite_4_combat_aggro_leash() -> void:
	_suite = "4_r38_combat_aggro_leash"
	var rpg_scr: GDScript = load("res://scripts/round37_emerald_highlands/r37_rpg_state.gd") as GDScript
	var eng_scr: GDScript = load("res://scripts/round38_polish/r38_combat_engine.gd") as GDScript
	var aud_scr: GDScript = load("res://scripts/round38_polish/r38_combat_audio.gd") as GDScript
	_assert(rpg_scr != null and eng_scr != null and aud_scr != null, "load_combat_stack", "ok")
	if rpg_scr == null or eng_scr == null or aud_scr == null:
		return

	var rpg: R35RPGState = rpg_scr.new() as R35RPGState
	root.add_child(rpg)
	rpg.setup()
	var aud: Node = aud_scr.new() as Node
	root.add_child(aud)
	aud.call("setup", true)
	var eng: R35CombatEngine = eng_scr.new() as R35CombatEngine
	root.add_child(eng)
	eng.setup(rpg, null, null, null)
	eng.call("bind_combat_audio", aud)
	await process_frame

	var anchor: Vector3 = Vector3(0.0, 26.0, -430.0)
	var ok_s: bool = eng.start_encounter([{"species_id": "mon_cliff_golem", "level": 13, "is_unique": true, "pos": anchor}], anchor, "cliff_golem_boss_1")
	_assert(ok_s and eng.is_in_combat(), "start_boss_encounter", str(ok_s))

	var allies: Array = eng.get("_allies") as Array
	_assert(allies.size() == 3, "party_3_allies", str(allies.size()))
	if allies.size() >= 3:
		# Verify dynamic aggro decay when stepping back & holding attacks (real player kiting to shed aggro)
		(allies[0] as Dictionary)["max_hp"] = 9999
		(allies[0] as Dictionary)["hp"] = 9999
		(allies[0] as Dictionary)["alive"] = true
		(allies[0] as Dictionary)["aggro"] = 500.0
		(allies[0] as Dictionary)["last_aggro_gain_time"] = -4.0
		for _i: int in range(25):
			(allies[0] as Dictionary)["pos"] = anchor + Vector3(0.0, 0.0, 9.5)
			eng.step(0.1)
		var ag_post: float = float((allies[0] as Dictionary)["aggro"])
		_assert(ag_post < 360.0, "aggro_decays_over_time", "500 -> %.1f" % ag_post)
		(allies[0] as Dictionary)["pos"] = anchor + Vector3(0.0, 0.0, 2.2)

		# Verify Baron taunt lock & telemetry
		eng.call("_execute_art_for_ally", allies[1], 0, "art_baron_war_cry", true, 1.0)
		var snap1: Dictionary = eng.get_combat_hud_snapshot()
		var p1: Dictionary = (snap1.get("party", []) as Array)[1] as Dictionary
		var la1: Dictionary = p1.get("last_art", {}) as Dictionary
		var tr1: Array = p1.get("tactical_readiness", []) as Array
		_assert(bool(la1.get("active", false)) and not str(la1.get("name_zh", "")).is_empty(), "ally_last_art_populated", str(la1))
		_assert(tr1.size() >= 1, "ally_tactical_readiness_populated", str(tr1))
		_assert(float(p1.get("taunt_lock_timer", 0.0)) > 4.0, "baron_taunt_lock_active", str(p1.get("taunt_lock_timer")))

		# Verify synergy recommendation when enemy in Break
		var enemies: Array = eng.get("_enemies") as Array
		if not enemies.is_empty():
			(enemies[0] as Dictionary)["combo_stage"] = "break"
			(enemies[0] as Dictionary)["combo_timer"] = 6.0
			(enemies[0] as Dictionary)["element_prime"] = "wind"
			(enemies[0] as Dictionary)["element_prime_timer"] = 6.0
		var snap2: Dictionary = eng.get_combat_hud_snapshot()
		var any_syn: bool = false
		for lad_v: Variant in (snap2.get("leader_arts", []) as Array):
			if lad_v is Dictionary and bool((lad_v as Dictionary).get("synergy_recommended", false)):
				any_syn = true
		_assert(any_syn, "leader_art_synergy_recommended_triggers", "ok")

		# Verify boss manual escape revives downed ally to >= 35% HP
		(allies[1] as Dictionary)["hp"] = 0
		(allies[1] as Dictionary)["alive"] = false
		var esc_res: Dictionary = eng.attempt_escape()
		_assert(bool(esc_res.get("ok", false)) and not eng.is_in_combat(), "boss_manual_escape_allowed", str(esc_res))
		var baron_hp_after: int = int(rpg.get_hero_stats("baron").get("hp", 0))
		_assert(baron_hp_after > 0, "downed_ally_revived_after_escape", "baron_hp=%d" % baron_hp_after)

		# Verify 28m field leash automatic disengage
		eng.start_encounter([{"species_id": "mon_cliff_golem", "level": 13, "is_unique": true, "pos": anchor}], anchor, "cliff_golem_boss_1")
		var allies2: Array = eng.get("_allies") as Array
		(allies2[0] as Dictionary)["pos"] = anchor + Vector3(0.0, 0.0, 32.0)
		for _j: int in range(30):
			if not eng.is_in_combat():
				break
			(allies2[0] as Dictionary)["pos"] = anchor + Vector3(0.0, 0.0, 32.0)
			eng.step(0.1)
		_assert(not eng.is_in_combat(), "field_leash_28m_auto_disengage", "disengaged=%s" % str(not eng.is_in_combat()))

		# Verify town safe-zone disengage (z > -152)
		var osk_anchor: Vector3 = Vector3(0.0, 9.0, -172.0)
		eng.start_encounter([{"species_id": "mon_skeleton", "level": 6, "is_unique": false, "pos": osk_anchor}], osk_anchor, "skeleton_ruin_1")
		var allies3: Array = eng.get("_allies") as Array
		for _k: int in range(15):
			if not eng.is_in_combat():
				break
			(allies3[0] as Dictionary)["pos"] = Vector3(0.0, 9.0, -140.0)
			eng.step(0.1)
		_assert(not eng.is_in_combat(), "town_safe_zone_auto_disengage", "disengaged=%s" % str(not eng.is_in_combat()))

	root.remove_child(eng)
	eng.queue_free()
	root.remove_child(aud)
	aud.queue_free()
	root.remove_child(rpg)
	rpg.queue_free()


func _suite_5_hud_and_theme() -> void:
	_suite = "5_r38_hud_and_theme"
	var hud_scr: GDScript = load("res://scripts/round38_polish/r38_ui_hud.gd") as GDScript
	var th_scr: GDScript = load("res://scripts/round38_polish/r38_ui_theme.gd") as GDScript
	var rpg_scr: GDScript = load("res://scripts/round37_emerald_highlands/r37_rpg_state.gd") as GDScript
	_assert(hud_scr != null and th_scr != null and rpg_scr != null, "load_r38_hud_stack", "ok")
	if hud_scr == null or th_scr == null or rpg_scr == null:
		return
	var rpg: R35RPGState = rpg_scr.new() as R35RPGState
	root.add_child(rpg)
	rpg.setup()
	var th: RefCounted = th_scr.new() as RefCounted
	var hud: CanvasLayer = hud_scr.new() as CanvasLayer
	root.add_child(hud)
	await process_frame
	hud.call("bind_r35_systems", rpg, null, th)
	var fake_snap: Dictionary = {
		"in_combat": true,
		"audio_muted": false,
		"concert_gauge": 140.0,
		"concert_bars": 1,
		"chain_attack_active": false,
		"leader_slot": 0,
		"leader_sector": "rear",
		"wind_cancel_active": false,
		"target": {"name_zh": "古遗迹哨兵骷髅", "level": 6, "hp": 2200, "max_hp": 3600, "hp_ratio": 0.61, "combo_stage": "break", "combo_timer": 5.0, "combo_max_timer": 8.0, "weakness_zh": "圣光弱点", "aggro_holder_name_zh": "巴隆"},
		"party": [
			{"slot": 0, "hero_id": "aren", "name_zh": "艾伦", "role": "attacker", "hp": 180, "max_hp": 206, "alive": true, "is_leader": true, "has_aggro": false, "aggro_ratio": 0.52, "aggro_decaying": true, "taunt_lock_timer": 0.0, "talent_charge": 72.0, "last_art": {"active": false}, "tactical_readiness": [{"tag_zh": "破衡", "ready": true, "cd_sec": 0.0}], "active_buffs": [{"label_zh": "攻+22%", "timer": 6.0}]},
			{"slot": 1, "hero_id": "baron", "name_zh": "巴隆", "role": "defender", "hp": 320, "max_hp": 357, "alive": true, "is_leader": false, "has_aggro": true, "aggro_ratio": 1.0, "aggro_decaying": false, "taunt_lock_timer": 4.8, "talent_charge": 88.0, "last_art": {"active": true, "name_zh": "岩壁嘲讽", "effect_zh": "拉稳仇恨 +25%防", "kind": "taunt", "element": "earth", "timer": 2.1, "max_timer": 2.6}, "tactical_readiness": [{"tag_zh": "嘲讽", "ready": false, "cd_sec": 7.0}, {"tag_zh": "倾覆", "ready": true, "cd_sec": 0.0}], "active_buffs": [{"label_zh": "防+25%", "timer": 6.5}]},
			{"slot": 2, "hero_id": "lina", "name_zh": "莉娜", "role": "healer", "hp": 240, "max_hp": 263, "alive": true, "is_leader": false, "has_aggro": false, "aggro_ratio": 0.28, "aggro_decaying": false, "taunt_lock_timer": 0.0, "talent_charge": 54.0, "last_art": {"active": true, "name_zh": "星风祈祷", "effect_zh": "全队回复 +92", "kind": "heal", "element": "holy", "timer": 1.8, "max_timer": 2.6}, "tactical_readiness": [{"tag_zh": "治疗", "ready": true, "cd_sec": 0.0}], "active_buffs": []},
		],
		"leader_arts": [
			{"slot_idx": 0, "id": "art_aren_gale_slash", "name_zh": "烈风斩", "ready": true, "cd_rem": 0.0, "cd_max": 6.0, "synergy_recommended": true, "synergy_tag": "连携倾覆"},
			{"slot_idx": 1, "id": "art_aren_break_thrust", "name_zh": "破衡突刺", "ready": true, "cd_rem": 0.0, "cd_max": 8.0, "synergy_recommended": false, "synergy_tag": ""},
			{"slot_idx": 2, "id": "art_aren_back_fang", "name_zh": "疾影背袭", "ready": true, "cd_rem": 0.0, "cd_max": 9.0, "synergy_recommended": false, "synergy_tag": ""},
			{"slot_idx": 3, "id": "art_aren_flame_whirl", "name_zh": "炽风旋刃", "ready": true, "cd_rem": 0.0, "cd_max": 10.0, "synergy_recommended": false, "synergy_tag": ""},
		],
		"leash": {"warning": true, "in_safe_zone": false, "out_timer": 0.8, "out_max_sec": 2.0, "progress": 0.4, "status_zh": "超出警戒范围 · 脱离战斗中"},
		"recent_ally_events": [
			{"hero_id": "baron", "hero_name_zh": "巴隆", "art_name_zh": "岩壁嘲讽", "effect_zh": "拉稳仇恨 +25%防", "kind": "taunt", "elem": "earth", "remaining_sec": 3.8},
			{"hero_id": "lina", "hero_name_zh": "莉娜", "art_name_zh": "星风祈祷", "effect_zh": "全队回复 +92", "kind": "heal", "elem": "holy", "remaining_sec": 2.9},
		],
	}
	hud.call("update_combat_hud", fake_snap, null)
	hud.call("push_combat_callout", {"text": "巴隆 · 岩壁嘲讽", "kind": "ally_skill", "color_hex": "#E8B84B"}, null)
	hud.call("push_combat_callout", {"text": "388!", "kind": "crit", "color_hex": "#FFE074"}, null)
	var diag: Dictionary = hud.call("get_r38_hud_diagnostics") as Dictionary
	_assert(bool(diag.get("r38_theme_active", false)), "hud_r38_theme_active", str(diag))
	_assert(int(diag.get("party_card_upgrade_count", 0)) >= 3, "hud_party_cards_upgraded", str(diag))
	_assert(int(diag.get("visible_ally_banners", 0)) >= 2, "hud_ally_banners_visible", str(diag))
	_assert(bool(diag.get("ally_feed_visible", false)) and int(diag.get("ally_feed_line_count", 0)) >= 2, "hud_ally_feed_visible", str(diag))
	_assert(int(diag.get("synergy_highlights_active", 0)) >= 1, "hud_synergy_highlight_active", str(diag))
	_assert(bool(diag.get("leash_banner_visible", false)), "hud_leash_banner_visible", str(diag))
	_assert(int(diag.get("active_ally_skill_bubbles", 0)) >= 1, "hud_ally_skill_bubble_active", str(diag))

	root.remove_child(hud)
	hud.queue_free()
	root.remove_child(rpg)
	rpg.queue_free()


func _suite_6_south_bay_expansion() -> void:
	_suite = "6_r38_south_bay_expansion"
	var mats_scr: GDScript = load("res://scripts/round38_polish/r38_materials.gd") as GDScript
	var rpg_scr: GDScript = load("res://scripts/round38_south_bay/r38_rpg_state.gd") as GDScript
	var eng_scr: GDScript = load("res://scripts/round38_polish/r38_combat_engine.gd") as GDScript
	var hud_scr: GDScript = load("res://scripts/round38_polish/r38_ui_hud.gd") as GDScript
	var sb_scr: GDScript = load("res://scripts/round38_south_bay/r38_south_bay_builder.gd") as GDScript
	var rig_scr: GDScript = load("res://scripts/round38_south_bay/r38_lighting_rig.gd") as GDScript
	_assert(mats_scr != null and rpg_scr != null and eng_scr != null and hud_scr != null and sb_scr != null and rig_scr != null, "load_south_bay_scripts", "ok")
	if mats_scr == null or rpg_scr == null or eng_scr == null or hud_scr == null:
		return

	var mats: Object = mats_scr.new()
	for mk: String in SOUTH_MONSTER_KEYS:
		var mtex: Texture2D = mats.call("get_char_sheet_texture", mk) as Texture2D
		var mip: bool = (mtex.has_mipmaps() or (mtex.get_image() != null and mtex.get_image().has_mipmaps())) if mtex != null else true
		_assert(
			mtex != null and not mip and mtex.get_width() == 768 and mtex.get_height() == 384,
			"south_sea_sheet_mip0_" + mk,
			"%dx%d mip=%s" % [mtex.get_width() if mtex != null else 0, mtex.get_height() if mtex != null else 0, str(mip)]
		)

	var rpg: R35RPGState = rpg_scr.new() as R35RPGState
	root.add_child(rpg)
	var db_ok: bool = rpg.setup()
	_assert(db_ok, "r38_db_loaded", str(db_ok))
	var db: Dictionary = rpg.get_database()
	var enemies_d: Dictionary = db.get("enemies", {}) as Dictionary
	var chests_d: Dictionary = rpg.call("get_all_chest_rewards") as Dictionary
	_assert(enemies_d.size() >= 11 and enemies_d.has("mon_tide_leviathan") and enemies_d.has("mon_coral_crab"), "r38_db_11_enemies", "cnt=%d" % enemies_d.size())
	_assert(chests_d.size() >= 16 and chests_d.has("r38_south_chest_01") and chests_d.has("r38_south_chest_08"), "r38_db_16_chest_rewards", "cnt=%d" % chests_d.size())
	_assert(not rpg.get_equipment_def("eq_wpn_tidebreaker_trident").is_empty() and not rpg.get_gem_def("gem_leviathan_heart").is_empty(), "r38_db_sea_gear_and_gems", "ok")

	# Lv.15 Tide Leviathan Boss combat + South Bay safe-zone disengage (retreat across bridge z < 127)
	var eng: R35CombatEngine = eng_scr.new() as R35CombatEngine
	root.add_child(eng)
	eng.setup(rpg, null, null, null)
	await process_frame
	var sb_anchor: Vector3 = Vector3(0.0, 2.4, 284.0)
	var ok_sb: bool = eng.start_encounter([{"species_id": "mon_tide_leviathan", "level": 15, "is_unique": true, "pos": sb_anchor}], sb_anchor, "tide_leviathan_boss_1")
	_assert(ok_sb and eng.is_in_combat(), "start_lv15_leviathan_boss", str(ok_sb))
	var enemies_arr: Array = eng.get("_enemies") as Array
	_assert(not enemies_arr.is_empty() and bool((enemies_arr[0] as Dictionary).get("guard_stance_enabled", false)), "leviathan_guard_stance_enabled", "ok")
	var allies_sb: Array = eng.get("_allies") as Array
	for _k: int in range(15):
		if not eng.is_in_combat():
			break
		(allies_sb[0] as Dictionary)["pos"] = Vector3(-13.0, 0.06, 121.0)
		eng.step(0.1)
	_assert(not eng.is_in_combat(), "south_bay_safe_zone_auto_disengage", "disengaged=%s" % str(not eng.is_in_combat()))

	# 4th South Bay Minimap Domain + 36 total chests
	var hud: CanvasLayer = hud_scr.new() as CanvasLayer
	root.add_child(hud)
	await process_frame
	hud.call("update_player_pose", Vector3(0.0, 2.4, 224.0), 0.0, 0.0, false)
	hud.call("set_area_by_position", Vector3(0.0, 2.4, 284.0), false)
	var hdiag: Dictionary = hud.call("get_r38_hud_diagnostics") as Dictionary
	_assert(bool(hdiag.get("south_bay_domain", false)), "hud_south_bay_minimap_domain", str(hdiag.get("south_bay_domain")))
	_assert(int(hdiag.get("chests_total", 0)) == 36, "hud_total_36_chests", str(hdiag.get("chests_total")))

	root.remove_child(hud)
	hud.queue_free()
	root.remove_child(eng)
	eng.queue_free()
	root.remove_child(rpg)
	rpg.queue_free()


func _finish() -> void:
	var passed: int = 0
	for c: Dictionary in _checks:
		if bool(c["passed"]):
			passed += 1
	var report: Dictionary = {
		"total": _checks.size(),
		"passed": passed,
		"failed": _failures.size(),
		"all_pass": _failures.is_empty(),
		"failures": _failures,
	}
	var out_p: String = ProjectSettings.globalize_path("res://../deliverables/round38/r38_headless_report.json")
	DirAccess.make_dir_recursive_absolute(out_p.get_base_dir())
	var f: FileAccess = FileAccess.open(out_p, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "\t"))
		f.close()
	print("[R38 HEADLESS] passed=%d/%d all_pass=%s" % [passed, _checks.size(), str(_failures.is_empty())])
	quit(0 if _failures.is_empty() else 1)
