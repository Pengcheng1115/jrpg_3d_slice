extends R38CombatEngine
class_name R40CombatEngine

## Round 40 Chapter 1 Combat Engine ("断路之税与古磨坊异动"):
## - Registers Chapter 1 monster species (`mon_road_bandit`, `mon_road_bandit_boss`,
##   `mon_moss_stalker`, `mon_siphon_golem`) with calibrated world heights,
##   elemental weaknesses, guard stances, target rings, and R39BattleSpriteActor visuals.
## - Emits `defeated_species` in victory results so R39/R40 quest kill counters
##   accurately credit every defeated species (including multi-enemy & boss encounters).
## - Supports Art `crit_bonus` (for Aren's Wind-Seal Awakening Art `art_aren_gale_flash`).
## - Guarantees downed allies revive to >= 35% max HP on ALL combat exits
##   (`_finish_victory`, `_auto_disengage_leash`, `attempt_escape`, `_finish_defeat`)
##   and primes Xenoblade-style out-of-combat auto-recovery immediately upon exit.

const R40_ACTOR_SCRIPT_PATH: String = "res://scripts/round39_world_roads/r39_battle_sprite_actor.gd"
const R40_SPRITE_SHADER_PATH: String = "res://shaders/round39_world_roads/r39_hd2d_sprite.gdshader"
const R40_MONSTER_SHEETS_DIR: String = "res://assets/round40_polish_ch1/sprites/monsters"
const R40_POST_COMBAT_REVIVE_PCT: float = 0.35

const R40_CH1_VISUAL_HEIGHTS: Dictionary = {
	"mon_road_bandit": 1.74,
	"mon_road_bandit_boss": 1.92,
	"mon_moss_stalker": 1.58,
	"mon_siphon_golem": 2.48,
}

const R40_CH1_FALLBACK_PX_H: Dictionary = {
	"mon_road_bandit": 76,
	"mon_road_bandit_boss": 82,
	"mon_moss_stalker": 68,
	"mon_siphon_golem": 90,
}

const R40_CH1_SHADOW_RADIUS: Dictionary = {
	"mon_road_bandit": 0.50,
	"mon_road_bandit_boss": 0.58,
	"mon_moss_stalker": 0.52,
	"mon_siphon_golem": 0.92,
}

const R40_CH1_WEAKNESS: Dictionary = {
	"mon_road_bandit": {"elem": "wind", "zh": "风系弱点"},
	"mon_road_bandit_boss": {"elem": "wind", "zh": "风系弱点"},
	"mon_moss_stalker": {"elem": "flame", "zh": "火系弱点"},
	"mon_siphon_golem": {"elem": "wind", "zh": "风系弱点"},
}

var _r40_actor_script_loaded: bool = false
var _r40_actor_script: GDScript = null
var _r40_sprite_shader_loaded: bool = false
var _r40_sprite_shader: Shader = null
var _r40_tex_cache: Dictionary = {}

var _r40_last_outcome: String = ""
var _r40_last_defeated_species: Array[String] = []
var _r40_revive_exit_count: int = 0


# ============================================================================
# Actor Script, Shader & Texture Resolution (R39BattleSpriteActor + Ch1 Sheets)
# ============================================================================

func _ensure_r36_actor_script() -> GDScript:
	if not _r40_actor_script_loaded:
		_r40_actor_script_loaded = true
		if ResourceLoader.exists(R40_ACTOR_SCRIPT_PATH):
			_r40_actor_script = ResourceLoader.load(R40_ACTOR_SCRIPT_PATH) as GDScript
	if _r40_actor_script != null:
		return _r40_actor_script
	return super._ensure_r36_actor_script()


func _ensure_r38_sprite_shader() -> Shader:
	if not _r40_sprite_shader_loaded:
		_r40_sprite_shader_loaded = true
		if ResourceLoader.exists(R40_SPRITE_SHADER_PATH):
			_r40_sprite_shader = ResourceLoader.load(R40_SPRITE_SHADER_PATH) as Shader
	if _r40_sprite_shader != null:
		return _r40_sprite_shader
	return super._ensure_r38_sprite_shader()


func _load_r40_monster_texture(species_id: String) -> Texture2D:
	if _r40_tex_cache.has(species_id):
		return _r40_tex_cache[species_id] as Texture2D

	var candidates: Array[String] = [species_id]
	if species_id == "mon_road_bandit_boss":
		candidates.append("mon_road_bandit")

	var mats_obj: Variant = _player_ctrl.get("_mats") if _player_ctrl != null else null
	for cand_key: String in candidates:
		if _player_ctrl != null and _player_ctrl.has_method("_resolve_char_sheet_tex"):
			var tv: Variant = _player_ctrl.call("_resolve_char_sheet_tex", cand_key)
			if tv is Texture2D:
				var t2d: Texture2D = tv as Texture2D
				_r40_tex_cache[species_id] = t2d
				return t2d
		if mats_obj is Object and (mats_obj as Object).has_method("get_char_sheet_texture"):
			var mv: Variant = (mats_obj as Object).call("get_char_sheet_texture", cand_key)
			if mv is Texture2D:
				var mt2d: Texture2D = mv as Texture2D
				_r40_tex_cache[species_id] = mt2d
				return mt2d

		var res_p: String = R40_MONSTER_SHEETS_DIR.path_join(cand_key + "_sheet.png")
		var abs_p: String = ProjectSettings.globalize_path(res_p)
		if FileAccess.file_exists(abs_p):
			var img: Image = Image.load_from_file(abs_p)
			if img != null and not img.is_empty():
				if img.is_compressed():
					img.decompress()
				if img.has_mipmaps():
					img.clear_mipmaps()
				if img.get_format() != Image.FORMAT_RGBA8:
					img.convert(Image.FORMAT_RGBA8)
				var clean_tex: ImageTexture = ImageTexture.create_from_image(img)
				clean_tex.set_meta("r40_tex_path", res_p)
				_r40_tex_cache[species_id] = clean_tex
				return clean_tex
	return null


func _resolve_enemy_weakness(species_id: String, edef: Dictionary) -> Dictionary:
	var wz: String = str(edef.get("weakness_zh", ""))
	var we: String = str(edef.get("weakness_elem", ""))
	if wz.is_empty() and R40_CH1_WEAKNESS.has(species_id):
		var wdef: Dictionary = R40_CH1_WEAKNESS[species_id] as Dictionary
		return {"zh": str(wdef["zh"]), "elem": str(wdef["elem"])}
	if not wz.is_empty():
		if we.is_empty() and R40_CH1_WEAKNESS.has(species_id):
			we = str((R40_CH1_WEAKNESS[species_id] as Dictionary)["elem"])
		return {"zh": wz, "elem": we}
	return super._resolve_enemy_weakness(species_id, edef)


func _get_enemy_visual_h(enemy: Dictionary) -> float:
	var sp: String = str(enemy.get("species_id", ""))
	if R40_CH1_VISUAL_HEIGHTS.has(sp):
		var h: float = float(R40_CH1_VISUAL_HEIGHTS[sp])
		var wmid: String = str(enemy.get("world_monster_id", ""))
		if not wmid.is_empty() and _monster_mgr != null and _monster_mgr.has_method("get_monster_actor"):
			var m_act: Variant = _monster_mgr.call("get_monster_actor", wmid)
			if m_act is Node and is_instance_valid(m_act as Node):
				h = float((m_act as Node).get_meta("visual_h_m", h))
		else:
			var e_act: Variant = enemy.get("actor", null)
			if e_act is Node and is_instance_valid(e_act as Node):
				h = float((e_act as Node).get_meta("visual_h_m", h))
		return h
	return super._get_enemy_visual_h(enemy)


func _spawn_enemy_sprite_actor(species_id: String, pos: Vector3, fwd: Vector3) -> R25HD2DSpriteActor:
	var actor: R25HD2DSpriteActor = super._spawn_enemy_sprite_actor(species_id, pos, fwd)
	if actor == null:
		return null

	var sh_r39: Shader = _ensure_r38_sprite_shader()
	var sm: ShaderMaterial = null
	var sprite_m: Variant = actor.get("_sprite_mesh")
	if sprite_m is MeshInstance3D and (sprite_m as MeshInstance3D).material_override is ShaderMaterial:
		sm = (sprite_m as MeshInstance3D).material_override as ShaderMaterial
		if sh_r39 != null and sm.shader != sh_r39:
			var prev_tex: Variant = sm.get_shader_parameter("sprite_tex")
			var prev_hf: Variant = sm.get_shader_parameter("hframes")
			var prev_vf: Variant = sm.get_shader_parameter("vframes")
			sm.shader = sh_r39
			if prev_tex != null:
				sm.set_shader_parameter("sprite_tex", prev_tex)
			if prev_hf != null:
				sm.set_shader_parameter("hframes", prev_hf)
			if prev_vf != null:
				sm.set_shader_parameter("vframes", prev_vf)

	if R40_CH1_VISUAL_HEIGHTS.has(species_id):
		var tex_ch1: Texture2D = _load_r40_monster_texture(species_id)
		var target_h: float = float(R40_CH1_VISUAL_HEIGHTS[species_id])
		var fb_px: int = int(R40_CH1_FALLBACK_PX_H.get(species_id, 76))
		var sh_r: float = float(R40_CH1_SHADOW_RADIUS.get(species_id, 0.54))
		var cell_px: int = 96
		var px_h: int = fb_px
		var foot_y: float = 92.0
		var cols_c: int = 8

		if tex_ch1 != null:
			var th: int = tex_ch1.get_height()
			var tw: int = tex_ch1.get_width()
			if th >= 192:
				cell_px = maxi(64, int(round(float(th) / 4.0)))
			cols_c = maxi(1, int(round(float(tw) / float(maxi(1, cell_px)))))
			foot_y = float(cell_px - 4)
			var img: Image = tex_ch1.get_image()
			if img != null and not img.is_empty():
				var cw: int = mini(cell_px, img.get_width())
				var ch: int = mini(cell_px, img.get_height())
				var min_y: int = ch
				var max_y: int = -1
				for py: int in range(ch):
					for px: int in range(cw):
						if img.get_pixel(px, py).a > 0.5:
							if py < min_y:
								min_y = py
							if py > max_y:
								max_y = py
							break
				if max_y >= min_y and (max_y - min_y + 1) >= 16:
					px_h = max_y - min_y + 1
					foot_y = float(max_y + 1)

		var px_sz: float = clampf(target_h / float(maxi(16, px_h)), 0.012, 0.048)
		if sm != null and tex_ch1 != null:
			actor.setup_character(species_id, tex_ch1, sm, {
				"cols": cols_c,
				"rows": 4,
				"cell_px": Vector2i(cell_px, cell_px),
				"enable_prompt_badge": false,
				"foot_anchor_y_px": foot_y,
				"world_pixel_size_m": px_sz,
				"shadow_radius": sh_r,
				"auto_ground_foot": true,
			})
		actor.set_meta("target_height_m", target_h)
		actor.set_meta("visual_h_m", float(px_h) * px_sz)
		_set_n3d_pos(actor, pos)
		actor.set_facing_dir(fwd)

	var is_boss_sp: bool = species_id in [
		"mon_ruin_knight",
		"mon_cliff_golem",
		"mon_tide_leviathan",
		"mon_road_bandit_boss",
		"mon_siphon_golem",
	]
	if actor.has_method("set_silhouette_config"):
		actor.call(
			"set_silhouette_config",
			is_boss_sp,
			Color(0.96, 0.32, 0.28, 0.28),
			Color(1.0, 0.56, 0.44, 0.80)
		)

	if _player_ctrl != null and is_instance_valid(_player_ctrl):
		var tilt_val: Variant = _player_ctrl.call("get_current_tilt_back_rad") if _player_ctrl.has_method("get_current_tilt_back_rad") else _player_ctrl.get("_cur_tilt_back_rad")
		if (tilt_val is float or tilt_val is int) and actor.has_method("set_tilt_back_rad"):
			actor.call("set_tilt_back_rad", float(tilt_val))

	return actor


# ============================================================================
# Encounter Setup & Chapter 1 Art Crit Bonus
# ============================================================================

func start_encounter(enemy_specs: Array[Dictionary], anchor_pos: Vector3, source_monster_id: String = "") -> bool:
	var ok: bool = super.start_encounter(enemy_specs, anchor_pos, source_monster_id)
	if not ok:
		return false

	for e_rec: Dictionary in _enemies:
		var sp_id: String = str(e_rec.get("species_id", ""))
		if sp_id == "mon_siphon_golem":
			e_rec["guard_stance_enabled"] = true
			e_rec["ring_radius"] = 1.72
		elif sp_id == "mon_road_bandit_boss":
			e_rec["guard_stance_enabled"] = true
			e_rec["ring_radius"] = 1.48
		elif sp_id == "mon_road_bandit":
			e_rec["ring_radius"] = 1.24
		elif sp_id == "mon_moss_stalker":
			e_rec["ring_radius"] = 1.26
		if bool(e_rec.get("is_unique", false)):
			_combat_has_boss = true

	_leash_radius_m = R38_BOSS_LEASH_M if _combat_has_boss else R38_NORMAL_LEASH_M
	_set_bgm_state_safe("boss" if _combat_has_boss else "battle")
	_update_vfx_rings()
	return true


func _apply_attack_to_enemy(ally: Dictionary, enemy: Dictionary, art_def: Dictionary, is_wind_cancel: bool, chain_mult: float) -> Dictionary:
	var art_crit_bonus: float = float(art_def.get("crit_bonus", 0.0))
	var temp_added: bool = false
	var buffs_arr: Array = ally.get("buffs", []) as Array
	if art_crit_bonus > 0.0:
		buffs_arr.append({
			"stat": "crit_add",
			"value": art_crit_bonus,
			"timer": 1.0,
			"_r40_temp_art_crit": true,
		})
		temp_added = true

	var res: Dictionary = super._apply_attack_to_enemy(ally, enemy, art_def, is_wind_cancel, chain_mult)

	if temp_added:
		for bi: int in range(buffs_arr.size() - 1, -1, -1):
			var bd_v: Variant = buffs_arr[bi]
			if bd_v is Dictionary and bool((bd_v as Dictionary).get("_r40_temp_art_crit", false)):
				buffs_arr.remove_at(bi)

	return res


# ============================================================================
# Fix #4: All Combat Exits Revive Downed Allies (>= 35% HP) + Defeated Species
# ============================================================================

func _get_post_combat_revive_pct() -> float:
	var cfg: Dictionary = _get_combat_cfg()
	return clampf(float(cfg.get("post_combat_revive_hp_pct", R40_POST_COMBAT_REVIVE_PCT)), 0.05, 1.0)


func _revive_downed_allies_on_exit(force_all_min_pct: bool = false) -> int:
	var min_pct: float = _get_post_combat_revive_pct()
	var revived: int = 0
	for a_rec: Dictionary in _allies:
		var hid: String = str(a_rec.get("hero_id", ""))
		var cur_hp: int = int(a_rec.get("hp", 0))
		var max_hp: int = maxi(1, int(a_rec.get("max_hp", 100)))
		var min_hp: int = clampi(int(ceil(float(max_hp) * min_pct)), 1, max_hp)
		var is_down: bool = (cur_hp <= 0) or (not bool(a_rec.get("alive", false)))
		if is_down or (force_all_min_pct and cur_hp < min_hp):
			a_rec["hp"] = min_hp
			a_rec["alive"] = true
			if _rpg_state != null and not hid.is_empty():
				_rpg_state.set_hero_hp(hid, 0 if is_down else min_hp)
			revived += 1

	if _rpg_state != null:
		if _rpg_state.has_method("ensure_post_combat_revive"):
			var st_rev: int = int(_rpg_state.call("ensure_post_combat_revive", min_pct))
			revived = maxi(revived, st_rev)
		else:
			for a_rec: Dictionary in _allies:
				var hid: String = str(a_rec.get("hero_id", ""))
				if not hid.is_empty():
					var max_hp: int = maxi(1, int(a_rec.get("max_hp", 100)))
					var min_hp: int = clampi(int(ceil(float(max_hp) * min_pct)), 1, max_hp)
					if int(a_rec.get("hp", 0)) >= min_hp:
						_rpg_state.set_hero_hp(hid, int(a_rec.get("hp", min_hp)))

	_r40_revive_exit_count += revived
	return revived


func _finish_victory() -> void:
	if _ending_guard:
		return
	_ending_guard = true

	var prev_levels: Dictionary = {}
	if _rpg_state != null:
		for a_rec: Dictionary in _allies:
			var hid: String = str(a_rec.get("hero_id", ""))
			if not hid.is_empty():
				var hrec: Dictionary = _rpg_state.get_hero_record(hid)
				prev_levels[hid] = int(hrec.get("level", 1))

	var exp_sum: int = 0
	var bonus_exp_sum: int = 0
	var wp_sum: int = 0
	var sp_sum: int = 0
	var gold_sum: int = 0
	var loot_map: Dictionary = {}
	var equip_ids: Array[String] = []
	var defeated_species: Array[String] = []

	for e_rec: Dictionary in _enemies:
		var sp_id: String = str(e_rec.get("species_id", ""))
		if not sp_id.is_empty():
			defeated_species.append(sp_id)
		var edef: Dictionary = _get_enemy_def(sp_id)
		exp_sum += maxi(1, int(edef.get("exp_reward", 36)))
		bonus_exp_sum += maxi(0, int(edef.get("bonus_exp_reward", 18)))
		wp_sum += maxi(1, int(edef.get("wp_reward", 16)))
		sp_sum += maxi(1, int(edef.get("sp_reward", 12)))
		gold_sum += maxi(1, int(edef.get("gold_reward", 24)))

		var lt_v: Variant = edef.get("loot_table", [])
		if lt_v is Array:
			for drop_v: Variant in (lt_v as Array):
				if drop_v is Dictionary:
					var dd: Dictionary = drop_v as Dictionary
					if _rng.randf() <= float(dd.get("chance", 0.0)):
						var iid: String = str(dd.get("item_id", ""))
						if not iid.is_empty():
							var q_min: int = maxi(1, int(dd.get("min_qty", 1)))
							var q_max: int = maxi(q_min, int(dd.get("max_qty", q_min)))
							var qty: int = _rng.randi_range(q_min, q_max)
							loot_map[iid] = int(loot_map.get(iid, 0)) + qty

		var eq_v: Variant = edef.get("equip_drops", [])
		if eq_v is Array:
			for edrop_v: Variant in (eq_v as Array):
				if edrop_v is Dictionary:
					var edd: Dictionary = edrop_v as Dictionary
					if _rng.randf() <= float(edd.get("chance", 0.0)):
						var eq_id: String = str(edd.get("eq_id", ""))
						if not eq_id.is_empty():
							equip_ids.append(eq_id)

	var loot_items: Array[Dictionary] = []
	for k_v: Variant in loot_map.keys():
		loot_items.append({"item_id": str(k_v), "qty": int(loot_map[k_v])})

	# Revive any downed heroes to >= 35% HP BEFORE rewards/level-up and BEFORE combat_ended signal
	_revive_downed_allies_on_exit(false)

	var reward_res: Dictionary = {}
	if _rpg_state != null:
		reward_res = _rpg_state.add_battle_rewards(exp_sum, bonus_exp_sum, wp_sum, sp_sum, gold_sum, loot_items, equip_ids)

	if _monster_mgr != null and _monster_mgr.has_method("mark_monster_defeated"):
		var resp_sec: float = float(_get_combat_cfg().get("respawn_sec", 120.0))
		for e_def: Dictionary in _enemies:
			var wmid: String = str(e_def.get("world_monster_id", ""))
			if wmid.is_empty() and int(e_def.get("idx", 0)) == 0 and not _source_monster_id.is_empty():
				if _monster_mgr.has_method("has_monster") and bool(_monster_mgr.call("has_monster", _source_monster_id)):
					wmid = _source_monster_id
			if not wmid.is_empty() and not bool(e_def.get("defeated_notified", false)):
				e_def["defeated_notified"] = true
				_monster_mgr.call("mark_monster_defeated", wmid, resp_sec)

	_teardown_combat()
	_set_bgm_state_safe("victory")

	if _rpg_state != null:
		var any_lv_up: bool = false
		for hid_k: Variant in prev_levels.keys():
			var hid_s: String = str(hid_k)
			var hrec_after: Dictionary = _rpg_state.get_hero_record(hid_s)
			if int(hrec_after.get("level", 1)) > int(prev_levels[hid_s]):
				any_lv_up = true
				break
		if any_lv_up:
			_play_audio_event("level_up", 0.02, 0.5)

	_r40_last_outcome = "victory"
	_r40_last_defeated_species = defeated_species.duplicate()

	var result: Dictionary = {
		"outcome": "victory",
		"source_monster_id": _source_monster_id,
		"defeated_species": defeated_species,
		"exp": exp_sum,
		"bonus_exp": bonus_exp_sum,
		"wp": wp_sum,
		"sp": sp_sum,
		"gold": gold_sum,
		"loot_items": loot_items,
		"equip_ids": equip_ids,
		"rewards": reward_res,
		"level_ups": reward_res.get("level_ups", []),
	}
	combat_ended.emit(result)


func _auto_disengage_leash(reason_zh: String) -> Dictionary:
	if not _in_combat or _ending_guard:
		return {"ok": false, "reason": "not_in_combat"}
	_revive_downed_allies_on_exit(false)
	_r40_last_outcome = "escape"
	_r40_last_defeated_species.clear()
	return super._auto_disengage_leash(reason_zh)


func attempt_escape() -> Dictionary:
	return _auto_disengage_leash("已成功脱离战斗")


func _finish_defeat() -> void:
	if _ending_guard:
		return
	_ending_guard = true
	_revive_downed_allies_on_exit(true)
	_teardown_combat()
	_set_bgm_state_safe("field")
	_r40_last_outcome = "defeat"
	_r40_last_defeated_species.clear()
	combat_ended.emit({
		"outcome": "defeat",
		"source_monster_id": _source_monster_id,
		"defeated_species": [],
		"rewards": {},
		"level_ups": [],
	})


# ============================================================================
# Diagnostics
# ============================================================================

func get_r40_combat_diagnostics() -> Dictionary:
	return {
		"ch1_species": R40_CH1_VISUAL_HEIGHTS.keys(),
		"ch1_visual_heights_m": R40_CH1_VISUAL_HEIGHTS.duplicate(),
		"ch1_weaknesses": R40_CH1_WEAKNESS.duplicate(true),
		"post_combat_revive_hp_pct": _get_post_combat_revive_pct(),
		"in_combat": _in_combat,
		"last_outcome": _r40_last_outcome,
		"last_defeated_species": _r40_last_defeated_species.duplicate(),
		"revive_exit_count": _r40_revive_exit_count,
		"ooc_regen_supported": (_rpg_state != null and _rpg_state.has_method("step_out_of_combat_recovery")),
	}
