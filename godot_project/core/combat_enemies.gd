extends RefCounted

## Helper for CombatEngine: enemy species tables, sprite actor spawning,
## AI step, telegraphs, normal hits, guard stance, aggro targeting,
## actor/VFX/shake synchronization and ring updates.

const ACTOR_SCRIPT_PATH: String = "res://core/battle_sprite_actor.gd"
const SPRITE_SHADER_CANDIDATES: Array[String] = [
	"res://shaders/round39_world_roads/r39_hd2d_sprite.gdshader",
	"res://shaders/round38_polish/r38_hd2d_sprite.gdshader",
	"res://shaders/round36_battle_cinema/r36_hd2d_battle_sprite.gdshader",
	"res://shaders/round25_hd2d_xc2/r25_hd2d_sprite.gdshader",
]
const CH1_MONSTER_SHEETS_DIR: String = "res://assets/round40_polish_ch1/sprites/monsters"

const SPECIES_VISUAL_SPECS: Dictionary = {
	"mon_slime": {"h": 0.85, "fb_px": 47, "shadow_r": 0.38, "px_max": 0.034},
	"mon_wolf": {"h": 1.05, "fb_px": 47, "shadow_r": 0.48, "px_max": 0.034},
	"mon_skeleton": {"h": 1.64, "fb_px": 69, "shadow_r": 0.46, "px_max": 0.034},
	"mon_ruin_knight": {"h": 2.05, "fb_px": 93, "shadow_r": 0.62, "px_max": 0.034},
	"mon_boar": {"h": 1.18, "fb_px": 64, "shadow_r": 0.58, "px_max": 0.044},
	"mon_wind_hawk": {"h": 1.32, "fb_px": 68, "shadow_r": 0.48, "px_max": 0.044},
	"mon_cliff_golem": {"h": 2.45, "fb_px": 88, "shadow_r": 0.88, "px_max": 0.044},
	"mon_coral_crab": {"h": 1.05, "fb_px": 58, "shadow_r": 0.56, "px_max": 0.044},
	"mon_tide_jelly": {"h": 1.38, "fb_px": 70, "shadow_r": 0.50, "px_max": 0.044, "fixed_foot_y": 92.0},
	"mon_reef_siren": {"h": 1.72, "fb_px": 78, "shadow_r": 0.54, "px_max": 0.044},
	"mon_tide_leviathan": {"h": 3.15, "fb_px": 88, "shadow_r": 1.05, "px_max": 0.044},
	"mon_road_bandit": {"h": 1.74, "fb_px": 76, "shadow_r": 0.50, "px_min": 0.012, "px_max": 0.048, "ch1": true},
	"mon_road_bandit_boss": {"h": 2.20, "fb_px": 82, "shadow_r": 0.68, "px_min": 0.012, "px_max": 0.048, "ch1": true},
	"mon_moss_stalker": {"h": 1.58, "fb_px": 68, "shadow_r": 0.52, "px_min": 0.012, "px_max": 0.048, "ch1": true},
	"mon_siphon_golem": {"h": 4.00, "fb_px": 90, "shadow_r": 1.35, "px_min": 0.012, "px_max": 0.048, "ch1": true},
}

const BOSS_SPECIES: Array[String] = [
	"mon_ruin_knight",
	"mon_cliff_golem",
	"mon_tide_leviathan",
	"mon_road_bandit_boss",
	"mon_siphon_golem",
]

var _e: Node = null
var _actor_script_loaded: bool = false
var _actor_script: GDScript = null
var _sprite_shader_loaded: bool = false
var _sprite_shader: Shader = null
var _tex_cache: Dictionary = {}


func _init(engine: Node) -> void:
	_e = engine


# ============================================================================
# Species Weakness, Height & Asset Resolution
# ============================================================================

func resolve_enemy_weakness(species_id: String, edef: Dictionary) -> Dictionary:
	var wz: String = str(edef.get("weakness_zh", ""))
	var we: String = str(edef.get("weakness_elem", ""))
	if wz.is_empty() and _e.R40_CH1_WEAKNESS.has(species_id):
		var wdef: Dictionary = _e.R40_CH1_WEAKNESS[species_id] as Dictionary
		return {"zh": str(wdef["zh"]), "elem": str(wdef["elem"])}
	if not wz.is_empty():
		if we.is_empty() and _e.R40_CH1_WEAKNESS.has(species_id):
			we = str((_e.R40_CH1_WEAKNESS[species_id] as Dictionary)["elem"])
		return {"zh": wz, "elem": we}

	match species_id:
		"mon_slime":
			wz = "火系弱点"
			if we.is_empty():
				we = "flame"
		"mon_wolf":
			wz = "风系弱点"
			if we.is_empty():
				we = "wind"
		"mon_skeleton":
			wz = "圣光弱点"
			if we.is_empty():
				we = "holy"
		"mon_ruin_knight":
			wz = "风系弱点"
			if we.is_empty():
				we = "wind"
		_:
			wz = "风系弱点"
			if we.is_empty():
				we = "wind"
	return {"zh": wz, "elem": we}


func get_enemy_visual_h(enemy: Dictionary) -> float:
	var sp: String = str(enemy.get("species_id", "mon_skeleton"))
	var spec: Dictionary = SPECIES_VISUAL_SPECS.get(sp, {}) as Dictionary
	var h: float = float(spec.get("h", 1.64))
	var wmid: String = str(enemy.get("world_monster_id", ""))
	if not wmid.is_empty() and _e._monster_mgr != null and _e._monster_mgr.has_method("get_monster_actor"):
		var m_act: Variant = _e._monster_mgr.call("get_monster_actor", wmid)
		if m_act is Node and is_instance_valid(m_act as Node):
			h = float((m_act as Node).get_meta("visual_h_m", h))
	else:
		var e_act: Variant = enemy.get("actor", null)
		if e_act is Node and is_instance_valid(e_act as Node):
			h = float((e_act as Node).get_meta("visual_h_m", h))
	return h


func _ensure_actor_script() -> GDScript:
	if not _actor_script_loaded:
		_actor_script_loaded = true
		if ResourceLoader.exists(ACTOR_SCRIPT_PATH):
			_actor_script = ResourceLoader.load(ACTOR_SCRIPT_PATH) as GDScript
	return _actor_script


func _ensure_sprite_shader() -> Shader:
	if not _sprite_shader_loaded:
		_sprite_shader_loaded = true
		for sh_path: String in SPRITE_SHADER_CANDIDATES:
			if ResourceLoader.exists(sh_path):
				_sprite_shader = ResourceLoader.load(sh_path) as Shader
				if _sprite_shader != null:
					break
	return _sprite_shader


func _resolve_monster_texture(species_id: String, allow_ch1_sheet: bool) -> Texture2D:
	if allow_ch1_sheet and _tex_cache.has(species_id):
		return _tex_cache[species_id] as Texture2D

	var candidates: Array[String] = [species_id]
	if species_id == "mon_road_bandit_boss":
		candidates.append("mon_road_bandit")

	var mats_obj: Variant = _e._player_ctrl.get("_mats") if _e._player_ctrl != null else null
	for cand_key: String in candidates:
		if _e._player_ctrl != null and _e._player_ctrl.has_method("_resolve_char_sheet_tex"):
			var tv: Variant = _e._player_ctrl.call("_resolve_char_sheet_tex", cand_key)
			if tv is Texture2D:
				var t2d: Texture2D = tv as Texture2D
				if allow_ch1_sheet:
					_tex_cache[species_id] = t2d
				return t2d
		if mats_obj is Object and (mats_obj as Object).has_method("get_char_sheet_texture"):
			var mv: Variant = (mats_obj as Object).call("get_char_sheet_texture", cand_key)
			if mv is Texture2D:
				var mt2d: Texture2D = mv as Texture2D
				if allow_ch1_sheet:
					_tex_cache[species_id] = mt2d
				return mt2d

		if allow_ch1_sheet:
			var res_p: String = CH1_MONSTER_SHEETS_DIR.path_join(cand_key + "_sheet.png")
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
					_tex_cache[species_id] = clean_tex
					return clean_tex
	return null


func spawn_enemy_sprite_actor(species_id: String, pos: Vector3, fwd: Vector3) -> BattleSpriteActor:
	if _e._combat_actors_root == null or not is_instance_valid(_e._combat_actors_root):
		return null

	var scr: GDScript = _ensure_actor_script()
	var actor: BattleSpriteActor = null
	if scr != null:
		var inst: Variant = scr.new()
		if inst is BattleSpriteActor:
			actor = inst as BattleSpriteActor
	if actor == null:
		actor = BattleSpriteActor.new()
	actor.name = "CombatEnemy_%s" % species_id

	var spec: Dictionary = SPECIES_VISUAL_SPECS.get(species_id, {}) as Dictionary
	var is_ch1: bool = bool(spec.get("ch1", false))
	var tex: Texture2D = _resolve_monster_texture(species_id, is_ch1)

	var mat: ShaderMaterial = null
	var sh_pref: Shader = _ensure_sprite_shader()
	var mats_obj: Variant = _e._player_ctrl.get("_mats") if _e._player_ctrl != null else null
	if mats_obj is Object and (mats_obj as Object).has_method("get_battle_sprite_mat"):
		mat = (mats_obj as Object).call("get_battle_sprite_mat", tex) as ShaderMaterial
	if mat == null and mats_obj is Object and (mats_obj as Object).has_method("make_sprite_shader_mat"):
		var cols_hint: int = 8 if (tex != null and tex.get_width() >= 700) else 6
		mat = (mats_obj as Object).call("make_sprite_shader_mat", tex, cols_hint, 4, 0.0) as ShaderMaterial
	if mat == null:
		mat = ShaderMaterial.new()
	if sh_pref != null and mat.shader != sh_pref:
		var prev_tex: Variant = mat.get_shader_parameter("sprite_tex")
		var prev_hf: Variant = mat.get_shader_parameter("hframes")
		var prev_vf: Variant = mat.get_shader_parameter("vframes")
		mat.shader = sh_pref
		if prev_tex != null:
			mat.set_shader_parameter("sprite_tex", prev_tex)
		elif tex != null:
			mat.set_shader_parameter("sprite_tex", tex)
		if prev_hf != null:
			mat.set_shader_parameter("hframes", prev_hf)
		if prev_vf != null:
			mat.set_shader_parameter("vframes", prev_vf)

	var target_h: float = float(spec.get("h", 1.64))
	var fb_px: int = int(spec.get("fb_px", 69))
	var sh_r: float = float(spec.get("shadow_r", 0.46))
	var px_min: float = float(spec.get("px_min", 0.013))
	var px_max: float = float(spec.get("px_max", 0.044))

	var cell_px: int = 96
	var px_h: int = fb_px
	var foot_y: float = 92.0 if (is_ch1 or spec.has("fixed_foot_y") or _e.R38_SOUTH_SPECIES_HEIGHT_M.has(species_id)) else 94.0
	var cols_cnt: int = 8 if (tex != null and tex.get_width() >= 700) else 6

	if tex != null:
		if is_ch1:
			var th: int = tex.get_height()
			var tw: int = tex.get_width()
			if th >= 192:
				cell_px = maxi(64, int(round(float(th) / 4.0)))
			cols_cnt = maxi(1, int(round(float(tw) / float(maxi(1, cell_px)))))
			foot_y = float(cell_px - 4)
		var img: Image = tex.get_image()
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
				foot_y = float(spec["fixed_foot_y"]) if spec.has("fixed_foot_y") else float(max_y + 1)

	var px_sz: float = clampf(target_h / float(maxi(16, px_h)), px_min, px_max)
	actor.setup_character(species_id, tex, mat, {
		"cols": cols_cnt,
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
	_e._set_n3d_pos(actor, pos)
	actor.set_facing_dir(fwd)
	_e._combat_actors_root.add_child(actor)

	var is_boss_sp: bool = species_id in BOSS_SPECIES
	if actor.has_method("set_silhouette_config"):
		actor.call(
			"set_silhouette_config",
			is_boss_sp,
			Color(0.96, 0.32, 0.28, 0.28),
			Color(1.0, 0.56, 0.44, 0.80)
		)

	if _e._player_ctrl != null and is_instance_valid(_e._player_ctrl):
		if _e._player_ctrl.has_method("register_external_tilt_actor"):
			_e._player_ctrl.call("register_external_tilt_actor", actor)
		var tilt_val: Variant = (
			_e._player_ctrl.call("get_current_tilt_back_rad")
			if _e._player_ctrl.has_method("get_current_tilt_back_rad")
			else _e._player_ctrl.get("_cur_tilt_back_rad")
		)
		if (tilt_val is float or tilt_val is int) and actor.has_method("set_tilt_back_rad"):
			actor.call("set_tilt_back_rad", float(tilt_val))

	return actor


# ============================================================================
# Enemy AI Step, Telegraphs, Attacks & Damage
# ============================================================================

func step_enemies(dt: float) -> void:
	var cfg: Dictionary = _e._get_combat_cfg()
	var wc_win: float = float(cfg.get("wind_cancel_window_sec", 0.55))

	for e_rec: Dictionary in _e._enemies:
		if not bool(e_rec["alive"]):
			if bool(e_rec.get("_prev_tel_active", false)) or bool(e_rec.get("_prev_guard_stance", false)):
				set_enemy_charge_aura(e_rec, false)
				e_rec["_prev_tel_active"] = false
				e_rec["_prev_guard_stance"] = false
			continue

		e_rec["hit_flash_timer"] = maxf(0.0, float(e_rec["hit_flash_timer"]) - dt)
		e_rec["quake_cd"] = maxf(0.0, float(e_rec["quake_cd"]) - dt)
		e_rec["vuln_timer"] = maxf(0.0, float(e_rec.get("vuln_timer", 0.0)) - dt)

		if float(e_rec["combo_timer"]) > 0.0:
			var ct: float = float(e_rec["combo_timer"]) - dt
			e_rec["combo_timer"] = maxf(0.0, ct)
			if ct <= 0.0:
				e_rec["combo_stage"] = ""

		if float(e_rec["element_prime_timer"]) > 0.0:
			var et: float = float(e_rec["element_prime_timer"]) - dt
			e_rec["element_prime_timer"] = maxf(0.0, et)
			if et <= 0.0:
				e_rec["element_prime"] = ""

		var target_slot: int = pick_aggro_target_slot(int(e_rec["aggro_target_slot"]))
		e_rec["aggro_target_slot"] = target_slot
		if target_slot < 0:
			continue

		var target_ally: Dictionary = _e._allies[target_slot]
		var target_pos: Vector3 = target_ally["pos"] as Vector3
		var epos: Vector3 = e_rec["pos"] as Vector3
		var to_t: Vector3 = target_pos - epos
		to_t.y = 0.0
		var dist: float = to_t.length()

		if str(e_rec["combo_stage"]) == "topple":
			e_rec["telegraph_active"] = false
			e_rec["telegraph_elapsed"] = 0.0
			e_rec["normal_windup_active"] = false
			e_rec["normal_windup_elapsed"] = 0.0
			e_rec["guard_stance_active"] = false
			e_rec["guard_stance_timer"] = 0.0
			sync_enemy_actor_visual(e_rec, false)
			_update_enemy_charge_aura_edges(e_rec)
			continue

		var moving: bool = false
		if dist > 0.05:
			var desired_fwd: Vector3 = to_t / dist
			var cur_fwd: Vector3 = e_rec["forward"] as Vector3
			var new_fwd: Vector3 = cur_fwd.lerp(desired_fwd, 1.0 - exp(-4.8 * dt))
			new_fwd.y = 0.0
			if new_fwd.length_squared() > 0.0001:
				e_rec["forward"] = new_fwd.normalized()

			var stop_r: float = maxf(1.85, float(e_rec["attack_range"]) * 0.85)
			if dist > stop_r and not bool(e_rec["telegraph_active"]) and not bool(e_rec.get("normal_windup_active", false)):
				var spd: float = 2.9 if bool(e_rec["is_unique"]) else 2.5
				var move_step: float = minf(dist - stop_r, spd * dt)
				var next_epos: Vector3 = epos + desired_fwd * move_step
				if _e._monster_mgr != null and _e._monster_mgr.has_method("resolve_combat_ground_y"):
					next_epos.y = float(_e._monster_mgr.call("resolve_combat_ground_y", next_epos.x, next_epos.z, next_epos.y))
				e_rec["pos"] = next_epos
				epos = next_epos
				moving = true

		if bool(e_rec.get("guard_stance_enabled", false)):
			if bool(e_rec.get("guard_stance_active", false)):
				if bool(e_rec["telegraph_active"]):
					e_rec["guard_stance_active"] = false
					e_rec["guard_stance_timer"] = 0.0
				else:
					var gs_t: float = float(e_rec.get("guard_stance_timer", 0.0)) - dt
					if gs_t <= 0.0:
						e_rec["guard_stance_active"] = false
						e_rec["guard_stance_timer"] = 0.0
						e_rec["guard_stance_cd"] = _e.GUARD_STANCE_CD_SEC
					else:
						e_rec["guard_stance_timer"] = gs_t
			else:
				e_rec["guard_stance_cd"] = maxf(0.0, float(e_rec.get("guard_stance_cd", 9.5)) - dt)
				if not bool(e_rec["telegraph_active"]) and not bool(e_rec.get("normal_windup_active", false)):
					var hp_ratio: float = float(e_rec["hp"]) / float(maxi(1, int(e_rec["max_hp"])))
					var hp_trig: bool = (not bool(e_rec.get("guard_stance_hp_triggered", false))) and (hp_ratio < 0.65)
					if float(e_rec["guard_stance_cd"]) <= 0.0 or hp_trig:
						if hp_trig:
							e_rec["guard_stance_hp_triggered"] = true
						e_rec["guard_stance_active"] = true
						e_rec["guard_stance_timer"] = _e.GUARD_STANCE_DURATION_SEC
						_e._emit_callout(epos + Vector3(0.0, 1.9, 0.0), "铁壁架势! 绕背/破衡击碎", "combo", "#FFCC4D")

		if bool(e_rec["telegraph_active"]):
			e_rec["normal_windup_active"] = false
			e_rec["normal_windup_elapsed"] = 0.0
			var elapsed: float = float(e_rec["telegraph_elapsed"]) + dt
			e_rec["telegraph_elapsed"] = elapsed
			var cast_sec: float = maxf(0.4, float(e_rec["telegraph_cast_sec"]))
			var prog: float = elapsed / cast_sec
			if prog >= 0.72 and not bool(e_rec["telegraph_wind_cancel_granted"]):
				e_rec["telegraph_wind_cancel_granted"] = true
				var l_ally: Dictionary = _e._allies[_e._leader_slot]
				l_ally["wind_cancel_timer"] = maxf(float(l_ally["wind_cancel_timer"]), wc_win)

			if elapsed >= cast_sec:
				execute_enemy_telegraph_impact(e_rec)
				e_rec["telegraph_active"] = false
				e_rec["telegraph_elapsed"] = 0.0
				e_rec["telegraph_timer"] = float(e_rec["telegraph_interval"])
		elif bool(e_rec.get("normal_windup_active", false)):
			var nw_el: float = float(e_rec.get("normal_windup_elapsed", 0.0)) + dt
			var nw_dur: float = maxf(0.25, float(e_rec.get("normal_windup_duration", _e.NORMAL_WINDUP_SEC)))
			if nw_el >= nw_dur:
				e_rec["normal_windup_active"] = false
				e_rec["normal_windup_elapsed"] = 0.0
				e_rec["attack_timer"] = float(e_rec["attack_interval"])
				var hit_slot: int = int(e_rec.get("normal_windup_target_slot", target_slot))
				if hit_slot < 0 or hit_slot >= _e._allies.size() or not bool(_e._allies[hit_slot]["alive"]):
					hit_slot = target_slot
				if hit_slot >= 0 and hit_slot < _e._allies.size():
					var h_ally: Dictionary = _e._allies[hit_slot]
					var h_dist: float = Vector2((h_ally["pos"] as Vector3).x - epos.x, (h_ally["pos"] as Vector3).z - epos.z).length()
					if h_dist <= float(e_rec["attack_range"]) + 1.0:
						execute_enemy_normal_hit(e_rec, h_ally)
			else:
				e_rec["normal_windup_elapsed"] = nw_el
		else:
			var t_timer: float = float(e_rec["telegraph_timer"]) - dt
			e_rec["telegraph_timer"] = t_timer
			var t_rad: float = float(e_rec["telegraph_radius"])
			if t_timer <= 0.0 and dist <= t_rad + 1.5:
				e_rec["telegraph_active"] = true
				e_rec["telegraph_elapsed"] = 0.0
				e_rec["telegraph_dodged"] = false
				e_rec["telegraph_wind_cancel_granted"] = false
				e_rec["guard_stance_active"] = false
				e_rec["guard_stance_timer"] = 0.0
				var l_ally: Dictionary = _e._allies[_e._leader_slot]
				l_ally["wind_cancel_timer"] = maxf(float(l_ally["wind_cancel_timer"]), wc_win)
				_e._emit_callout(epos + Vector3(0.0, 1.85, 0.0), "⚠ %s" % str(e_rec["telegraph_name_zh"]), "combo", "#FF6844")
			else:
				var atk_t: float = float(e_rec["attack_timer"]) - dt
				if atk_t <= 0.0 and dist <= float(e_rec["attack_range"]) + 0.6:
					e_rec["normal_windup_active"] = true
					e_rec["normal_windup_elapsed"] = 0.0
					e_rec["normal_windup_target_slot"] = target_slot
					e_rec["attack_timer"] = 0.0
				else:
					e_rec["attack_timer"] = maxf(0.0, atk_t)

		sync_enemy_actor_visual(e_rec, moving)
		_update_enemy_charge_aura_edges(e_rec)


func _update_enemy_charge_aura_edges(e_rec: Dictionary) -> void:
	var tel_now: bool = bool(e_rec.get("telegraph_active", false))
	var nw_now: bool = bool(e_rec.get("normal_windup_active", false))
	var gs_now: bool = bool(e_rec.get("guard_stance_active", false))
	var tel_prev: bool = bool(e_rec.get("_prev_tel_active", false))
	var nw_prev: bool = bool(e_rec.get("_prev_nw_active", false))
	var gs_prev: bool = bool(e_rec.get("_prev_guard_stance", false))
	var efwd: Vector3 = e_rec.get("forward", Vector3(0.0, 0.0, 1.0)) as Vector3

	if tel_now and not tel_prev:
		var cast_s: float = maxf(0.4, float(e_rec.get("telegraph_cast_sec", 1.9)))
		play_enemy_action(e_rec, "charge", efwd, cast_s)
		var aura_col: Color = Color(0.32, 0.96, 1.0) if bool(e_rec.get("is_unique", false)) else Color(1.0, 0.45, 0.22)
		set_enemy_charge_aura(e_rec, true, aura_col, 1.15)
	elif tel_now:
		var pulse_i: float = 0.95 + 0.55 * sin(_e._combat_time_sec * 10.5)
		var aura_col_p: Color = Color(0.32, 0.96, 1.0) if bool(e_rec.get("is_unique", false)) else Color(1.0, 0.45, 0.22)
		set_enemy_charge_aura(e_rec, true, aura_col_p, pulse_i)
	elif gs_now and not gs_prev:
		play_enemy_action(e_rec, "guard", efwd, 0.55)
		set_enemy_charge_aura(e_rec, true, Color(0.96, 0.78, 0.34), 0.78)
	elif nw_now and not nw_prev:
		var nw_dur: float = maxf(0.25, float(e_rec.get("normal_windup_duration", _e.NORMAL_WINDUP_SEC)))
		play_enemy_action(e_rec, "charge", efwd, nw_dur)
		set_enemy_charge_aura(e_rec, true, Color(1.0, 0.62, 0.26), 0.58)
	elif not tel_now and not gs_now and not nw_now and (tel_prev or gs_prev or nw_prev):
		set_enemy_charge_aura(e_rec, false)

	e_rec["_prev_tel_active"] = tel_now
	e_rec["_prev_nw_active"] = nw_now
	e_rec["_prev_guard_stance"] = gs_now


func pick_aggro_target_slot(current_slot: int) -> int:
	var taunt_best_slot: int = -1
	var taunt_best_aggro: float = -1.0
	for a_rec: Dictionary in _e._allies:
		if not bool(a_rec.get("alive", false)):
			continue
		if float(a_rec.get("taunt_lock_timer", 0.0)) > 0.0:
			var s_t: int = int(a_rec["slot"])
			var ag_t: float = float(a_rec["aggro"])
			if s_t == current_slot:
				ag_t *= _e.R38_AGGRO_HYSTERESIS
			if ag_t > taunt_best_aggro:
				taunt_best_aggro = ag_t
				taunt_best_slot = s_t
	if taunt_best_slot >= 0:
		return taunt_best_slot

	var best_slot: int = -1
	var best_aggro: float = -1.0
	for a_rec: Dictionary in _e._allies:
		if not bool(a_rec.get("alive", false)):
			continue
		var s: int = int(a_rec["slot"])
		var ag: float = float(a_rec["aggro"])
		if s == current_slot:
			ag *= _e.R38_AGGRO_HYSTERESIS
		if ag > best_aggro:
			best_aggro = ag
			best_slot = s
	return best_slot


func execute_enemy_normal_hit(enemy: Dictionary, ally: Dictionary) -> void:
	if not bool(ally["alive"]):
		return
	var epos: Vector3 = enemy.get("pos", Vector3.ZERO) as Vector3
	var apos: Vector3 = ally.get("pos", Vector3.ZERO) as Vector3
	var atk_dir: Vector3 = apos - epos
	atk_dir.y = 0.0
	atk_dir = atk_dir.normalized() if atk_dir.length_squared() > 0.001 else Vector3(0.0, 0.0, 1.0)
	play_enemy_action(enemy, "slash", atk_dir, 0.38)
	set_enemy_charge_aura(enemy, false)

	var slot: int = int(ally["slot"])
	if float(ally.get("parry_timer", 0.0)) > 0.0:
		_e._actions.execute_perfect_parry(enemy, ally)
		return
	if float(ally["invuln_timer"]) > 0.0:
		_e._emit_callout(apos + Vector3(0.0, 1.45, 0.0), "闪避!", "dodge", "#66FAFF")
		return

	if _e._vfx != null and _e._vfx.has_method("spawn_slash_arc"):
		_e._vfx.call("spawn_slash_arc", epos, apos, Color(1.0, 0.38, 0.24), 120.0, 2.2, false)

	var dmg: int = compute_enemy_damage_to_ally(float(enemy["atk"]), ally)
	if float(ally.get("guard_timer", 0.0)) > 0.0:
		dmg = maxi(1, int(round(float(dmg) * 0.30)))
		_e._add_concert_gauge(ally, 10.0)
		_e._emit_callout(apos + Vector3(0.0, 1.55, 0.0), "稳态格挡 -70%", "cancel", "#7AD8FF")
	apply_damage_to_ally(ally, dmg, slot == _e._leader_slot)


func execute_enemy_telegraph_impact(enemy: Dictionary) -> void:
	var epos: Vector3 = enemy["pos"] as Vector3
	var efwd: Vector3 = enemy.get("forward", Vector3(0.0, 0.0, 1.0)) as Vector3
	var radius: float = float(enemy["telegraph_radius"])
	var t_mult: float = float(enemy["telegraph_mult"])

	_e._play_audio_event("hit_heavy", 0.05, 0.5)
	play_enemy_action(enemy, "heavy_slash", efwd, 0.48)
	set_enemy_charge_aura(enemy, false)
	if _e._vfx != null and _e._vfx.has_method("spawn_ground_scorch"):
		_e._vfx.call("spawn_ground_scorch", epos, clampf(radius * 0.65, 1.8, 3.6), Color(1.0, 0.32, 0.16), 4.2)
	_e._impact_flash = maxf(_e._impact_flash, 0.52)

	if _e._vfx != null:
		if _e._vfx.has_method("spawn_aoe_nova"):
			_e._vfx.call("spawn_aoe_nova", epos, clampf(radius, 2.5, 4.8), Color(1.0, 0.30, 0.16), "flame" if bool(enemy.get("is_unique", false)) else "earth")
		else:
			_e._vfx.spawn_hit_burst(epos + Vector3(0.0, 0.5, 0.0), Color(1.0, 0.28, 0.16), clampf(radius * 0.55, 1.1, 2.4))

	if _e._leader_slot >= 0 and _e._leader_slot < _e._allies.size():
		var leader_a: Dictionary = _e._allies[_e._leader_slot]
		if bool(leader_a["alive"]) and float(leader_a.get("parry_timer", 0.0)) > 0.0:
			var lpos: Vector3 = leader_a["pos"] as Vector3
			var ldist: float = Vector2(lpos.x - epos.x, lpos.z - epos.z).length()
			if ldist <= radius + 0.5:
				_e._actions.execute_perfect_parry(enemy, leader_a)
				return

	for ally: Dictionary in _e._allies:
		if not bool(ally["alive"]):
			continue
		var apos: Vector3 = ally["pos"] as Vector3
		var dist: float = Vector2(apos.x - epos.x, apos.z - epos.z).length()
		if dist > radius:
			continue

		var slot: int = int(ally["slot"])
		if float(ally.get("parry_timer", 0.0)) > 0.0:
			_e._actions.execute_perfect_parry(enemy, ally)
			continue
		if float(ally["invuln_timer"]) > 0.0:
			if slot == _e._leader_slot and not bool(enemy["telegraph_dodged"]):
				_e._actions.execute_perfect_evasion(enemy, ally)
			else:
				_e._emit_callout(apos + Vector3(0.0, 1.45, 0.0), "闪避!", "dodge", "#66FAFF")
			continue

		var dmg: int = compute_enemy_damage_to_ally(float(enemy["atk"]) * t_mult, ally)
		if float(ally.get("guard_timer", 0.0)) > 0.0:
			dmg = maxi(1, int(round(float(dmg) * 0.30)))
			_e._add_concert_gauge(ally, 10.0)
			_e._emit_callout(apos + Vector3(0.0, 1.55, 0.0), "稳态格挡 -70%", "cancel", "#7AD8FF")
		apply_damage_to_ally(ally, dmg, slot == _e._leader_slot)


func compute_enemy_damage_to_ally(raw_atk: float, ally: Dictionary) -> int:
	var cfg: Dictionary = _e._get_combat_cfg()
	var def_k: float = float(cfg.get("def_k", 100.0))
	var hid: String = str(ally["hero_id"])
	var stats: Dictionary = _e._rpg_state.get_hero_stats(hid)
	var def_pct: float = 0.0
	for bd_v: Variant in (ally["buffs"] as Array):
		var bd: Dictionary = bd_v as Dictionary
		if str(bd.get("stat", "")) == "def_pct":
			def_pct += float(bd.get("value", 0.0))
	var eff_def: float = float(stats.get("def", 14)) * (1.0 + def_pct)
	var def_ratio: float = def_k / (def_k + maxf(0.0, eff_def))
	var fx: Dictionary = _e._extract_combat_effects(stats)
	var dmg_red: float = clampf(_e._effect_val(fx, ["dmg_taken_reduce"], 0.0), 0.0, 0.5)
	return maxi(1, int(round(raw_atk * def_ratio * (1.0 - dmg_red))))


func apply_damage_to_ally(ally: Dictionary, dmg: int, is_leader: bool) -> void:
	var hid: String = str(ally["hero_id"])
	var new_hp: int = maxi(0, int(ally["hp"]) - dmg)
	ally["hp"] = new_hp
	ally["hit_flash_timer"] = 0.14
	if new_hp <= 0:
		ally["alive"] = false
		ally["aggro"] = 0.0
	if _e._rpg_state != null:
		_e._rpg_state.set_hero_hp(hid, new_hp)

	var apos: Vector3 = ally["pos"] as Vector3
	_e._emit_callout(apos + Vector3(0.0, 1.35, 0.0), "-%d" % dmg, "damage", "#FF6464")
	if _e._vfx != null:
		_e._vfx.spawn_hit_burst(apos + Vector3(0.0, 0.8, 0.0), Color(1.0, 0.32, 0.30), 0.95)
	if is_leader and _e._player_ctrl != null and _e._player_ctrl.has_method("add_combat_trauma"):
		_e._player_ctrl.call("add_combat_trauma", 0.24)

	if dmg > 0:
		trigger_ally_hit_flash(ally, Color(1.0, 0.42, 0.38), 0.16)
		var tgt_e: Dictionary = _e._get_locked_enemy()
		var recoil_dir: Vector3 = Vector3(0.0, 0.0, 1.0)
		if not tgt_e.is_empty():
			recoil_dir = (ally["pos"] as Vector3) - (tgt_e["pos"] as Vector3)
			recoil_dir.y = 0.0
			recoil_dir = recoil_dir.normalized() if recoil_dir.length_squared() > 0.001 else Vector3(0.0, 0.0, 1.0)
		play_ally_action(ally, "hit_recoil", recoil_dir, 0.26)
		_e._play_audio_event("hit_enemy", 0.06, -1.0)
		trigger_ally_hit_shake(ally, 0.09, 0.15)


func apply_damage_to_enemy(enemy: Dictionary, dmg: int, allow_lethal: bool = true) -> void:
	if dmg <= 0 or not bool(enemy["alive"]):
		return
	var was_alive: bool = bool(enemy.get("alive", false))
	var next_hp: int = int(enemy["hp"]) - dmg
	if not allow_lethal:
		var alive_cnt: int = 0
		for e_check: Dictionary in _e._enemies:
			if bool(e_check["alive"]):
				alive_cnt += 1
		if alive_cnt <= 1:
			next_hp = maxi(1, next_hp)
	enemy["hp"] = maxi(0, next_hp)
	enemy["hit_flash_timer"] = 0.14
	if int(enemy["hp"]) <= 0:
		enemy["alive"] = false
		enemy["telegraph_active"] = false
		enemy["normal_windup_active"] = false
		enemy["guard_stance_active"] = false
		var wmid: String = str(enemy.get("world_monster_id", ""))
		if not wmid.is_empty() and not bool(enemy.get("defeated_notified", false)) and _e._monster_mgr != null and _e._monster_mgr.has_method("mark_monster_defeated"):
			enemy["defeated_notified"] = true
			var resp_s: float = float(_e._get_combat_cfg().get("respawn_sec", 120.0))
			_e._monster_mgr.call("mark_monster_defeated", wmid, resp_s)
		var actor_v: Variant = enemy.get("actor", null)
		if actor_v is BattleSpriteActor and is_instance_valid(actor_v as BattleSpriteActor):
			(actor_v as BattleSpriteActor).visible = false
	if was_alive and not bool(enemy.get("alive", false)):
		_e._play_audio_event("monster_die", 0.05, 0.0)


func interrupt_enemy_telegraph(ally: Dictionary, enemy: Dictionary) -> void:
	var cfg: Dictionary = _e._get_combat_cfg()
	var epos: Vector3 = enemy["pos"] as Vector3
	enemy["telegraph_active"] = false
	enemy["telegraph_elapsed"] = 0.0
	enemy["telegraph_timer"] = float(enemy.get("telegraph_interval", 8.0))
	var vuln_sec: float = float(cfg.get("interrupt_vuln_sec", _e.INTERRUPT_VULN_SEC))
	enemy["vuln_timer"] = maxf(float(enemy.get("vuln_timer", 0.0)), vuln_sec)
	_e._add_concert_gauge(ally, 24.0)
	_e._emit_callout(epos + Vector3(0.0, 2.0, 0.0), "打断破防! 易伤+40%", "combo", "#4BF2E4")
	if _e._vfx != null:
		_e._vfx.spawn_wind_cancel_ring(epos)
		if _e._vfx.has_method("spawn_aoe_nova"):
			_e._vfx.call("spawn_aoe_nova", epos, 2.8, Color(0.28, 0.96, 0.84), "wind")
		else:
			_e._vfx.spawn_hit_burst(epos + Vector3(0.0, 0.9, 0.0), Color(0.28, 0.96, 0.84), 1.6)
	if _e._player_ctrl != null and _e._player_ctrl.has_method("add_combat_trauma"):
		_e._player_ctrl.call("add_combat_trauma", 0.28)
	_e._play_audio_event("combo", 0.04, 0.5)
	trigger_enemy_hit_shake(enemy, 0.15, 0.22)


func shatter_enemy_guard_stance(ally: Dictionary, enemy: Dictionary) -> void:
	if not bool(enemy.get("guard_stance_active", false)) or not bool(enemy.get("alive", false)):
		return
	var epos: Vector3 = enemy["pos"] as Vector3
	enemy["guard_stance_active"] = false
	enemy["guard_stance_timer"] = 0.0
	enemy["guard_stance_cd"] = _e.GUARD_STANCE_CD_SEC
	enemy["vuln_timer"] = maxf(float(enemy.get("vuln_timer", 0.0)), _e.GUARD_BREAK_VULN_SEC)
	if str(enemy.get("combo_stage", "")) != "topple":
		var durs: Dictionary = _e._get_combat_cfg().get("combo_stage_durations", {}) as Dictionary
		var b_dur: float = float(durs.get("break", 8.0))
		enemy["combo_stage"] = "break"
		enemy["combo_timer"] = maxf(float(enemy.get("combo_timer", 0.0)), b_dur)
		enemy["combo_max_timer"] = maxf(float(enemy.get("combo_max_timer", 1.0)), b_dur)
	_e._add_concert_gauge(ally, 25.0)
	_e._emit_callout(epos + Vector3(0.0, 2.05, 0.0), "破盾崩解! 易伤+40%", "combo", "#45F2D6")
	if _e._vfx != null:
		_e._vfx.spawn_wind_cancel_ring(epos)
		if _e._vfx.has_method("spawn_aoe_nova"):
			_e._vfx.call("spawn_aoe_nova", epos, 2.9, Color(1.0, 0.78, 0.28), "earth")
		else:
			_e._vfx.spawn_hit_burst(epos + Vector3(0.0, 0.9, 0.0), Color(1.0, 0.78, 0.28), 1.6)
	if _e._player_ctrl != null and _e._player_ctrl.has_method("add_combat_trauma"):
		_e._player_ctrl.call("add_combat_trauma", 0.28)
	_e._play_audio_event("combo", 0.04, 0.5)
	trigger_enemy_hit_shake(enemy, 0.15, 0.22)


# ============================================================================
# Visual Sync, Hit-Shake, Actor Actions & VFX Rings
# ============================================================================

func get_ally_actor(ally: Dictionary) -> BattleSpriteActor:
	if _e._player_ctrl == null or not is_instance_valid(_e._player_ctrl):
		return null
	if int(ally.get("slot", -1)) == _e._leader_slot:
		var aa: Variant = _e._player_ctrl.get("aren_actor")
		return aa as BattleSpriteActor if (aa is BattleSpriteActor and is_instance_valid(aa as Object)) else null
	var cidx: int = int(ally.get("comp_ctrl_idx", -1))
	var comps: Variant = _e._player_ctrl.get("companions")
	if comps is Array and cidx >= 0 and cidx < (comps as Array).size():
		var cd: Variant = (comps as Array)[cidx]
		if cd is Dictionary:
			var ca: Variant = (cd as Dictionary).get("actor", null)
			return ca as BattleSpriteActor if (ca is BattleSpriteActor and is_instance_valid(ca as Object)) else null
	return null


func play_ally_action(ally: Dictionary, action_type: String, toward_dir: Vector3, duration: float = 0.42) -> void:
	var actor: BattleSpriteActor = get_ally_actor(ally)
	if actor == null:
		return
	if toward_dir.length_squared() > 0.001:
		var hdir: Vector3 = Vector3(toward_dir.x, 0.0, toward_dir.z).normalized()
		ally["forward"] = hdir
		actor.set_facing_dir(hdir)
	if actor.has_method("play_combat_action"):
		actor.call("play_combat_action", action_type, toward_dir, duration)


func trigger_ally_hit_flash(ally: Dictionary, col: Color, duration: float = 0.16) -> void:
	var actor: BattleSpriteActor = get_ally_actor(ally)
	if actor != null and actor.has_method("trigger_hit_flash"):
		actor.call("trigger_hit_flash", col, duration)


func trigger_ally_hit_shake(ally: Dictionary, amplitude_m: float, duration: float) -> void:
	var actor: BattleSpriteActor = get_ally_actor(ally)
	if actor != null and actor.has_method("trigger_hit_shake"):
		actor.call("trigger_hit_shake", amplitude_m, duration)


func play_enemy_action(enemy: Dictionary, action_type: String, toward_dir: Vector3, duration: float = 0.42) -> void:
	var wmid: String = str(enemy.get("world_monster_id", ""))
	if not wmid.is_empty() and _e._monster_mgr != null and _e._monster_mgr.has_method("play_monster_combat_action"):
		_e._monster_mgr.call("play_monster_combat_action", wmid, action_type, toward_dir, duration)
		return
	var act_v: Variant = enemy.get("actor", null)
	if act_v is BattleSpriteActor and is_instance_valid(act_v as Object):
		var act: BattleSpriteActor = act_v as BattleSpriteActor
		if act.has_method("play_combat_action"):
			act.call("play_combat_action", action_type, toward_dir, duration)


func trigger_enemy_hit_flash(enemy: Dictionary, col: Color, duration: float = 0.16) -> void:
	var wmid: String = str(enemy.get("world_monster_id", ""))
	if not wmid.is_empty() and _e._monster_mgr != null and _e._monster_mgr.has_method("trigger_monster_hit_flash"):
		_e._monster_mgr.call("trigger_monster_hit_flash", wmid, col, duration)
		return
	var act_v: Variant = enemy.get("actor", null)
	if act_v is BattleSpriteActor and is_instance_valid(act_v as Object):
		var act: BattleSpriteActor = act_v as BattleSpriteActor
		if act.has_method("trigger_hit_flash"):
			act.call("trigger_hit_flash", col, duration)


func trigger_enemy_hit_shake(enemy: Dictionary, amplitude_m: float, duration: float) -> void:
	var wmid: String = str(enemy.get("world_monster_id", ""))
	if not wmid.is_empty() and _e._monster_mgr != null and is_instance_valid(_e._monster_mgr):
		if _e._monster_mgr.has_method("trigger_monster_hit_shake"):
			_e._monster_mgr.call("trigger_monster_hit_shake", wmid, amplitude_m, duration)
			return
		if _e._monster_mgr.has_method("get_monster_actor"):
			var m_act: Variant = _e._monster_mgr.call("get_monster_actor", wmid)
			if m_act is Object and is_instance_valid(m_act as Object) and (m_act as Object).has_method("trigger_hit_shake"):
				(m_act as Object).call("trigger_hit_shake", amplitude_m, duration)
				return
	var act_v: Variant = enemy.get("actor", null)
	if act_v is Object and is_instance_valid(act_v as Object) and (act_v as Object).has_method("trigger_hit_shake"):
		(act_v as Object).call("trigger_hit_shake", amplitude_m, duration)


func set_enemy_charge_aura(enemy: Dictionary, active: bool, col: Color = Color(0.32, 0.95, 1.0), intensity: float = 0.85) -> void:
	var wmid: String = str(enemy.get("world_monster_id", ""))
	if not wmid.is_empty() and _e._monster_mgr != null and _e._monster_mgr.has_method("set_monster_charge_aura"):
		_e._monster_mgr.call("set_monster_charge_aura", wmid, active, col, intensity)
		return
	var act_v: Variant = enemy.get("actor", null)
	if act_v is BattleSpriteActor and is_instance_valid(act_v as Object):
		var act: BattleSpriteActor = act_v as BattleSpriteActor
		if act.has_method("set_charge_aura"):
			act.call("set_charge_aura", active, col, intensity)


func sync_enemy_actor_visual(enemy: Dictionary, moving: bool) -> void:
	var tint: Color = Color.WHITE
	if float(enemy.get("hit_flash_timer", 0.0)) > 0.0:
		tint = Color(1.16, 0.90, 0.84, 1.0)
	elif bool(enemy.get("normal_windup_active", false)):
		tint = Color(1.42, 0.74, 0.42, 1.0)
	elif bool(enemy.get("telegraph_active", false)):
		tint = Color(1.22, 0.92, 0.74, 1.0)
	elif bool(enemy.get("guard_stance_active", false)):
		tint = Color(1.18, 1.04, 0.70, 1.0)
	elif str(enemy.get("combo_stage", "")) == "topple":
		tint = Color(0.84, 0.88, 1.0, 1.0)

	var anim_mode: String = "walk" if moving else "idle"
	var wmid: String = str(enemy.get("world_monster_id", ""))
	if not wmid.is_empty() and _e._monster_mgr != null and _e._monster_mgr.has_method("set_monster_combat_pose"):
		_e._monster_mgr.call("set_monster_combat_pose", wmid, enemy["pos"] as Vector3, enemy["forward"] as Vector3, anim_mode, tint)
		return

	var actor_v: Variant = enemy.get("actor", null)
	if not (actor_v is BattleSpriteActor):
		return
	var actor: BattleSpriteActor = actor_v as BattleSpriteActor
	if not is_instance_valid(actor):
		return
	_e._set_n3d_pos(actor, enemy["pos"] as Vector3)
	actor.set_facing_dir(enemy["forward"] as Vector3)
	actor.set_motion_state(anim_mode, Vector3.ZERO)
	var mat_v: Variant = actor.get("_mat")
	if mat_v is ShaderMaterial:
		(mat_v as ShaderMaterial).set_shader_parameter("tint", tint)


func update_vfx_rings() -> void:
	if _e._vfx == null:
		return
	if _e._vfx.has_method("set_cinema_clean_ground"):
		_e._vfx.call("set_cinema_clean_ground", _e._chain_attack_active)
	if _e._chain_attack_active:
		return

	var tgt_e: Dictionary = _e._get_locked_enemy()
	if tgt_e.is_empty():
		_e._vfx.clear_all()
		return

	var l_ally: Dictionary = _e._allies[_e._leader_slot]
	var sector: String = _e._compute_positional_sector(l_ally["pos"] as Vector3, tgt_e)
	var epos: Vector3 = tgt_e["pos"] as Vector3
	_e._vfx.update_target_ring(epos, tgt_e["forward"] as Vector3, float(tgt_e.get("ring_radius", 1.2)), true, sector)

	var aggro_slot: int = int(tgt_e.get("aggro_target_slot", -1))
	if aggro_slot >= 0 and aggro_slot < _e._allies.size() and bool(_e._allies[aggro_slot]["alive"]):
		var hpos: Vector3 = _e._allies[aggro_slot]["pos"] as Vector3
		_e._vfx.update_aggro_ring(hpos, true)
		_e._vfx.update_aggro_tether(epos, hpos, true)
	else:
		_e._vfx.update_aggro_ring(Vector3.ZERO, false)
		_e._vfx.update_aggro_tether(Vector3.ZERO, Vector3.ZERO, false)

	var t_active: bool = bool(tgt_e.get("telegraph_active", false))
	var t_prog: float = 0.0
	if t_active:
		t_prog = clampf(float(tgt_e["telegraph_elapsed"]) / maxf(0.1, float(tgt_e["telegraph_cast_sec"])), 0.0, 1.0)
	_e._vfx.update_enemy_telegraph(epos, float(tgt_e.get("telegraph_radius", 3.8)), t_prog, t_active)

	var gs_active: bool = bool(tgt_e.get("guard_stance_active", false))
	if _e._vfx.has_method("update_enemy_guard_stance"):
		_e._vfx.call("update_enemy_guard_stance", epos, float(tgt_e.get("ring_radius", 1.2)) + 0.15, gs_active)

	var nw_active: bool = bool(tgt_e.get("normal_windup_active", false))
	var nw_prog: float = 0.0
	if nw_active:
		nw_prog = clampf(float(tgt_e.get("normal_windup_elapsed", 0.0)) / maxf(0.1, float(tgt_e.get("normal_windup_duration", _e.NORMAL_WINDUP_SEC))), 0.0, 1.0)
	if _e._vfx.has_method("update_enemy_normal_windup"):
		_e._vfx.call("update_enemy_normal_windup", epos, nw_prog, nw_active)
