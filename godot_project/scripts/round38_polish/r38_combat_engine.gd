extends R37CombatEngine
class_name R38CombatEngine

## Round 38 Combat Engine — Audio, Impact Feel, Ally Tactical Telemetry, Aggro Decay & Field Leash:
## - Spawns combat enemy actors with `R38BattleSpriteActor` + `r38_hd2d_sprite.gdshader`,
##   subtle coral-red occlusion silhouette, and synced `tilt_back_rad`.
## - FIX #4A: Real field leash (22m normal / 28m boss, 2.0s out-of-bounds disengage) +
##   town safe-zone bridge retreat (`anchor.z < -152` & `leader.z > -152`, 0.6s disengage) +
##   unrestricted manual escape (including bosses) with 35% HP downed-ally revive & clean monster reset.
## - FIX #4B: Dynamic in-combat exponential aggro decay (7%/s base, 16%/s idle >=2.2s, +6%/s >8m,
##   halved during 6.0s taunt lock) + taunt-priority aggro targeting with mild 1.06 hysteresis.
## - FIX #3A: Crisp 3-tier combat impact feel (enemy horizontal hit-shake, 0.055s/0.095s real hit-stop,
##   camera trauma, weakness/flank/rear callouts) & full pooled combat SFX via `bind_combat_audio`.
## - FIX #3B: Rich ally tactical telemetry (`last_art`, `_recent_ally_events`, `ally_skill` framed
##   callouts, `tactical_readiness`, `active_buffs`, `aggro_ratio`, `synergy_recommended` + `synergy_tag`).

signal combat_audio_event(event_key: String)

const R38_ACTOR_SCRIPT_PATH: String = "res://scripts/round38_polish/r38_battle_sprite_actor.gd"
const R38_SPRITE_SHADER_PATH: String = "res://shaders/round38_polish/r38_hd2d_sprite.gdshader"

const R38_NORMAL_LEASH_M: float = 22.0
const R38_BOSS_LEASH_M: float = 28.0
const R38_LEASH_WARN_RATIO: float = 0.82
const R38_LEASH_DISENGAGE_SEC: float = 2.0
const R38_SAFE_ZONE_Z: float = -152.0
const R38_SOUTH_SAFE_ZONE_Z: float = 127.0
const R38_SAFE_ZONE_DISENGAGE_SEC: float = 0.6

const R38_SOUTH_SPECIES_HEIGHT_M: Dictionary = {
	"mon_coral_crab": 1.05,
	"mon_tide_jelly": 1.38,
	"mon_reef_siren": 1.72,
	"mon_tide_leviathan": 3.15,
}

const R38_AGGRO_FLOOR: float = 5.0
const R38_AGGRO_BASE_DECAY: float = 0.07
const R38_AGGRO_IDLE_SEC: float = 2.2
const R38_AGGRO_IDLE_DECAY: float = 0.16
const R38_AGGRO_FAR_DIST_M: float = 8.0
const R38_AGGRO_FAR_DECAY_ADD: float = 0.06
const R38_TAUNT_LOCK_SEC: float = 6.0
const R38_TAUNT_DECAY_MULT: float = 0.45
const R38_AGGRO_HYSTERESIS: float = 1.06

const R38_HITSTOP_ART_SEC: float = 0.055
const R38_HITSTOP_ART_SCALE: float = 0.16
const R38_HITSTOP_PEAK_SEC: float = 0.095
const R38_HITSTOP_PEAK_SCALE: float = 0.10

const R38_ALLY_LAST_ART_SEC: float = 2.6
const R38_ALLY_EVENT_LIFETIME_SEC: float = 4.5
const R38_ALLY_EVENT_MAX: int = 3

var _r38_actor_script_loaded: bool = false
var _r38_actor_script: GDScript = null
var _r38_sprite_shader_loaded: bool = false
var _r38_sprite_shader: Shader = null

var _combat_audio: Node = null

var _combat_has_boss: bool = false
var _leash_radius_m: float = R38_NORMAL_LEASH_M
var _leash_dist_m: float = 0.0
var _leash_enemy_dist_m: float = 0.0
var _leash_out_timer: float = 0.0
var _safe_zone_timer: float = 0.0
var _leash_warning: bool = false
var _leash_in_safe_zone: bool = false
var _leash_warn_callout_cd: float = 0.0

var _recent_ally_events: Array[Dictionary] = []

var _in_auto_attack_context: bool = false
var _auto_attack_step_idx: int = 0
var _r38_art_exec_non_leader: bool = false
var _r38_art_exec_ally_name: String = ""
var _r38_callout_dmg_ctx_active: bool = false
var _r38_callout_is_weakness: bool = false
var _r38_callout_sector: String = "front"
var _r38_callout_is_art: bool = false


func bind_combat_audio(audio_node: Node) -> void:
	_combat_audio = audio_node


func is_audio_muted() -> bool:
	if _combat_audio != null and is_instance_valid(_combat_audio) and _combat_audio.has_method("is_muted"):
		return bool(_combat_audio.call("is_muted"))
	return false


func _play_audio_event(event_key: String, pitch_jitter: float = 0.06, vol_db: float = 0.0) -> void:
	if event_key.is_empty():
		return
	combat_audio_event.emit(event_key)
	if _combat_audio != null and is_instance_valid(_combat_audio) and _combat_audio.has_method("play_sfx"):
		_combat_audio.call("play_sfx", event_key, pitch_jitter, vol_db)


func _set_bgm_state_safe(state_name: String) -> void:
	if _combat_audio != null and is_instance_valid(_combat_audio) and _combat_audio.has_method("set_bgm_state"):
		_combat_audio.call("set_bgm_state", state_name)


func _add_camera_trauma(amount: float) -> void:
	if amount <= 0.0:
		return
	if _player_ctrl != null and is_instance_valid(_player_ctrl) and _player_ctrl.has_method("add_combat_trauma"):
		_player_ctrl.call("add_combat_trauma", amount)


func _ensure_r36_actor_script() -> GDScript:
	if not _r38_actor_script_loaded:
		_r38_actor_script_loaded = true
		if ResourceLoader.exists(R38_ACTOR_SCRIPT_PATH):
			_r38_actor_script = ResourceLoader.load(R38_ACTOR_SCRIPT_PATH) as GDScript
	if _r38_actor_script != null:
		return _r38_actor_script
	return super._ensure_r36_actor_script()


func _ensure_r38_sprite_shader() -> Shader:
	if not _r38_sprite_shader_loaded:
		_r38_sprite_shader_loaded = true
		if ResourceLoader.exists(R38_SPRITE_SHADER_PATH):
			_r38_sprite_shader = ResourceLoader.load(R38_SPRITE_SHADER_PATH) as Shader
	return _r38_sprite_shader


func _get_enemy_visual_h(enemy: Dictionary) -> float:
	var sp: String = str(enemy.get("species_id", ""))
	if R38_SOUTH_SPECIES_HEIGHT_M.has(sp):
		var h: float = float(R38_SOUTH_SPECIES_HEIGHT_M[sp])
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

	var sh_r38: Shader = _ensure_r38_sprite_shader()
	var sm: ShaderMaterial = null
	if sh_r38 != null:
		var sprite_m: Variant = actor.get("_sprite_mesh")
		if sprite_m is MeshInstance3D and (sprite_m as MeshInstance3D).material_override is ShaderMaterial:
			sm = (sprite_m as MeshInstance3D).material_override as ShaderMaterial
			if sm.shader != sh_r38:
				var prev_tex: Variant = sm.get_shader_parameter("sprite_tex")
				var prev_hf: Variant = sm.get_shader_parameter("hframes")
				var prev_vf: Variant = sm.get_shader_parameter("vframes")
				sm.shader = sh_r38
				if prev_tex != null:
					sm.set_shader_parameter("sprite_tex", prev_tex)
				if prev_hf != null:
					sm.set_shader_parameter("hframes", prev_hf)
				if prev_vf != null:
					sm.set_shader_parameter("vframes", prev_vf)

	if R38_SOUTH_SPECIES_HEIGHT_M.has(species_id):
		var tex_sb: Texture2D = null
		if _player_ctrl != null and _player_ctrl.has_method("_resolve_char_sheet_tex"):
			tex_sb = _player_ctrl.call("_resolve_char_sheet_tex", species_id) as Texture2D
		var mats_obj: Variant = _player_ctrl.get("_mats") if _player_ctrl != null else null
		if tex_sb == null and mats_obj is Object and (mats_obj as Object).has_method("get_char_sheet_texture"):
			tex_sb = (mats_obj as Object).call("get_char_sheet_texture", species_id) as Texture2D
		var target_h: float = float(R38_SOUTH_SPECIES_HEIGHT_M[species_id])
		var fb_px: int = 58 if species_id == "mon_coral_crab" else (70 if species_id == "mon_tide_jelly" else (78 if species_id == "mon_reef_siren" else 88))
		var sh_r: float = 0.56 if species_id == "mon_coral_crab" else (0.50 if species_id == "mon_tide_jelly" else (0.54 if species_id == "mon_reef_siren" else 1.05))
		var px_h: int = fb_px
		var foot_y: float = 92.0
		if tex_sb != null:
			var img: Image = tex_sb.get_image()
			if img != null and not img.is_empty():
				var cw: int = mini(96, img.get_width())
				var ch: int = mini(96, img.get_height())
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
					foot_y = float(max_y + 1) if species_id != "mon_tide_jelly" else 92.0
		var cols_c: int = 8 if (tex_sb != null and tex_sb.get_width() >= 700) else 6
		var px_sz: float = clampf(target_h / float(maxi(16, px_h)), 0.013, 0.044)
		if sm != null and tex_sb != null:
			actor.setup_character(species_id, tex_sb, sm, {
				"cols": cols_c,
				"rows": 4,
				"cell_px": Vector2i(96, 96),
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

	var is_boss_sp: bool = species_id in ["mon_ruin_knight", "mon_cliff_golem", "mon_tide_leviathan"]
	if actor.has_method("set_silhouette_config"):
		actor.call(
			"set_silhouette_config",
			is_boss_sp,
			Color(0.96, 0.32, 0.28, 0.28),
			Color(1.0, 0.56, 0.44, 0.80)
		)

	if _player_ctrl != null and is_instance_valid(_player_ctrl):
		if _player_ctrl.has_method("register_external_tilt_actor"):
			_player_ctrl.call("register_external_tilt_actor", actor)
		var tilt_val: Variant = null
		if _player_ctrl.has_method("get_current_tilt_back_rad"):
			tilt_val = _player_ctrl.call("get_current_tilt_back_rad")
		else:
			tilt_val = _player_ctrl.get("_cur_tilt_back_rad")
		if (tilt_val is float or tilt_val is int) and actor.has_method("set_tilt_back_rad"):
			actor.call("set_tilt_back_rad", float(tilt_val))

	return actor


func _init_r38_ally_fields(ally: Dictionary) -> void:
	ally["last_aggro_gain_time"] = _combat_time_sec
	ally["taunt_lock_timer"] = 0.0
	ally["aggro_decaying"] = false
	ally["last_art_id"] = ""
	ally["last_art_name_zh"] = ""
	ally["last_art_effect_zh"] = ""
	ally["last_art_kind"] = ""
	ally["last_art_elem"] = "phys"
	ally["last_art_timer"] = 0.0
	ally["last_art_max"] = R38_ALLY_LAST_ART_SEC


func start_encounter(enemy_specs: Array[Dictionary], anchor_pos: Vector3, source_monster_id: String = "") -> bool:
	_recent_ally_events.clear()
	_leash_out_timer = 0.0
	_safe_zone_timer = 0.0
	_leash_dist_m = 0.0
	_leash_enemy_dist_m = 0.0
	_leash_warning = false
	_leash_in_safe_zone = false
	_leash_warn_callout_cd = 0.0
	_combat_has_boss = false
	_in_auto_attack_context = false
	_r38_art_exec_non_leader = false
	_r38_callout_dmg_ctx_active = false

	var ok: bool = super.start_encounter(enemy_specs, anchor_pos, source_monster_id)
	if not ok:
		return false

	for ally: Dictionary in _allies:
		_init_r38_ally_fields(ally)

	for e_rec: Dictionary in _enemies:
		var sp_id: String = str(e_rec.get("species_id", ""))
		if sp_id == "mon_tide_leviathan":
			e_rec["guard_stance_enabled"] = true
			e_rec["ring_radius"] = 1.95
		elif sp_id == "mon_coral_crab":
			e_rec["guard_stance_enabled"] = true
			e_rec["ring_radius"] = 1.26
		elif sp_id == "mon_tide_jelly":
			e_rec["ring_radius"] = 1.22
		elif sp_id == "mon_reef_siren":
			e_rec["ring_radius"] = 1.28
		if bool(e_rec.get("is_unique", false)):
			_combat_has_boss = true
	_update_vfx_rings()

	_leash_radius_m = R38_BOSS_LEASH_M if _combat_has_boss else R38_NORMAL_LEASH_M
	_play_audio_event("battle_start", 0.02, 0.0)
	_set_bgm_state_safe("boss" if _combat_has_boss else "battle")
	return true


func _sync_squad_roster_with_rpg_state() -> void:
	var prev_ids: Array[String] = []
	for a: Dictionary in _allies:
		prev_ids.append(str(a.get("hero_id", "")))
	super._sync_squad_roster_with_rpg_state()
	for i: int in range(_allies.size()):
		var ally: Dictionary = _allies[i]
		var prev_id: String = prev_ids[i] if i < prev_ids.size() else ""
		if str(ally.get("hero_id", "")) != prev_id or not ally.has("last_aggro_gain_time"):
			_init_r38_ally_fields(ally)


func step(dt: float) -> void:
	var safe_dt: float = clampf(dt, 0.0, 0.1)
	super.step(dt)
	if not _in_combat or _ending_guard or _chain_attack_active:
		return

	_step_recent_ally_events(safe_dt)
	_step_leash_and_safe_zone(safe_dt)


func _step_recent_ally_events(dt: float) -> void:
	for i: int in range(_recent_ally_events.size() - 1, -1, -1):
		var ev: Dictionary = _recent_ally_events[i]
		var rem: float = float(ev.get("remaining_sec", 0.0)) - dt
		if rem <= 0.0:
			_recent_ally_events.remove_at(i)
		else:
			ev["remaining_sec"] = rem


func _step_leash_and_safe_zone(dt: float) -> void:
	if _allies.is_empty() or _leader_slot < 0 or _leader_slot >= _allies.size():
		return

	var leader: Dictionary = _allies[_leader_slot]
	var lpos: Vector3 = leader.get("pos", Vector3.ZERO) as Vector3
	var tgt_e: Dictionary = _get_locked_enemy()
	var epos: Vector3 = (tgt_e["pos"] as Vector3) if not tgt_e.is_empty() else _encounter_anchor

	var dist_anchor: float = Vector2(lpos.x - _encounter_anchor.x, lpos.z - _encounter_anchor.z).length()
	var dist_enemy: float = Vector2(lpos.x - epos.x, lpos.z - epos.z).length()
	_leash_dist_m = dist_anchor
	_leash_enemy_dist_m = dist_enemy

	var crossed_north_safe: bool = (_encounter_anchor.z < R38_SAFE_ZONE_Z) and (lpos.z > R38_SAFE_ZONE_Z)
	var crossed_south_safe: bool = (_encounter_anchor.z > 132.0) and (lpos.z < R38_SOUTH_SAFE_ZONE_Z)
	var crossed_safe_zone: bool = crossed_north_safe or crossed_south_safe
	_leash_in_safe_zone = crossed_safe_zone
	_leash_warning = (dist_anchor >= _leash_radius_m * R38_LEASH_WARN_RATIO) or crossed_safe_zone
	_leash_warn_callout_cd = maxf(0.0, _leash_warn_callout_cd - dt)

	if crossed_safe_zone:
		_safe_zone_timer += dt
		if _safe_zone_timer >= R38_SAFE_ZONE_DISENGAGE_SEC:
			var safe_msg: String = "退回南港码头安全区，海怪已放弃追击" if crossed_south_safe else "退入城镇安全区，敌人已放弃追击"
			_auto_disengage_leash(safe_msg)
			return
	else:
		_safe_zone_timer = maxf(0.0, _safe_zone_timer - dt * 2.0)

	if dist_anchor >= _leash_radius_m:
		_leash_out_timer += dt
		if _leash_out_timer >= R38_LEASH_DISENGAGE_SEC:
			_auto_disengage_leash("超出警戒范围，已脱离战斗")
			return
	else:
		_leash_out_timer = maxf(0.0, _leash_out_timer - dt * 2.0)


func _auto_disengage_leash(reason_zh: String) -> Dictionary:
	if not _in_combat or _ending_guard:
		return {"ok": false, "reason": "not_in_combat"}
	_ending_guard = true

	var leader_pos: Vector3 = _encounter_anchor
	if _leader_slot >= 0 and _leader_slot < _allies.size():
		leader_pos = _allies[_leader_slot].get("pos", _encounter_anchor) as Vector3

	# Revive any downed party members to 35% max HP (min 1) so player is never stranded
	if _rpg_state != null:
		for a_rec: Dictionary in _allies:
			var cur_hp: int = int(a_rec.get("hp", 0))
			var max_hp: int = maxi(1, int(a_rec.get("max_hp", 100)))
			if cur_hp <= 0 or not bool(a_rec.get("alive", false)):
				var rev_hp: int = maxi(1, int(round(float(max_hp) * 0.35)))
				a_rec["hp"] = rev_hp
				a_rec["alive"] = true
				_rpg_state.set_hero_hp(str(a_rec["hero_id"]), rev_hp)

	var src_id: String = _source_monster_id
	var engaged_ids: Array[String] = []
	if not src_id.is_empty():
		engaged_ids.append(src_id)
	for e_rec: Dictionary in _enemies:
		var wmid: String = str(e_rec.get("world_monster_id", ""))
		if not wmid.is_empty() and not (wmid in engaged_ids):
			engaged_ids.append(wmid)

	if _monster_mgr != null and is_instance_valid(_monster_mgr):
		if _monster_mgr.has_method("reset_monster_after_escape"):
			if engaged_ids.is_empty():
				_monster_mgr.call("reset_monster_after_escape", "")
			else:
				for eid: String in engaged_ids:
					_monster_mgr.call("reset_monster_after_escape", eid)
		elif _monster_mgr.has_method("clear_combat_engaged_monsters"):
			_monster_mgr.call("clear_combat_engaged_monsters")

	_play_audio_event("escape", 0.03, 0.0)
	_emit_callout(leader_pos + Vector3(0.0, 1.85, 0.0), reason_zh, "cancel", "#9BE8FF")
	_teardown_combat()
	_set_bgm_state_safe("town" if (leader_pos.z > R38_SAFE_ZONE_Z and leader_pos.z < 132.0) else "field")

	var result: Dictionary = {
		"outcome": "escape",
		"reason": reason_zh,
		"source_monster_id": src_id,
		"rewards": {},
		"level_ups": [],
	}
	combat_ended.emit(result)
	return {"ok": true, "outcome": "escape", "reason": reason_zh}


func attempt_escape() -> Dictionary:
	# Allow escaping all encounters (including Lv.13 Boss) so players are never soft-locked.
	return _auto_disengage_leash("已成功脱离战斗")


func _step_ally_timers(ally: Dictionary, dt: float) -> void:
	super._step_ally_timers(ally, dt)

	var taunt_rem: float = maxf(0.0, float(ally.get("taunt_lock_timer", 0.0)) - dt)
	ally["taunt_lock_timer"] = taunt_rem
	ally["last_art_timer"] = maxf(0.0, float(ally.get("last_art_timer", 0.0)) - dt)

	if not bool(ally.get("alive", false)):
		ally["aggro_decaying"] = false
		ally["taunt_lock_timer"] = 0.0
		return

	var last_gain: float = float(ally.get("last_aggro_gain_time", 0.0))
	var idle_sec: float = maxf(0.0, _combat_time_sec - last_gain)
	var decay_rate: float = R38_AGGRO_BASE_DECAY
	var is_decaying: bool = false

	if idle_sec >= R38_AGGRO_IDLE_SEC:
		decay_rate = R38_AGGRO_IDLE_DECAY
		is_decaying = true

	var tgt_e: Dictionary = _get_locked_enemy()
	if not tgt_e.is_empty():
		var apos: Vector3 = ally.get("pos", Vector3.ZERO) as Vector3
		var epos: Vector3 = tgt_e.get("pos", Vector3.ZERO) as Vector3
		var d_xz: float = Vector2(apos.x - epos.x, apos.z - epos.z).length()
		if d_xz > R38_AGGRO_FAR_DIST_M:
			decay_rate += R38_AGGRO_FAR_DECAY_ADD
			is_decaying = true

	if taunt_rem > 0.0:
		decay_rate *= R38_TAUNT_DECAY_MULT
		is_decaying = false

	ally["aggro_decaying"] = is_decaying
	ally["aggro"] = maxf(R38_AGGRO_FLOOR, float(ally.get("aggro", R38_AGGRO_FLOOR)) * exp(-decay_rate * dt))


func _pick_aggro_target_slot(current_slot: int) -> int:
	# Prefer any alive ally holding an active taunt lock; otherwise highest aggro with 1.06 hysteresis.
	var taunt_best_slot: int = -1
	var taunt_best_aggro: float = -1.0
	for a_rec: Dictionary in _allies:
		if not bool(a_rec.get("alive", false)):
			continue
		if float(a_rec.get("taunt_lock_timer", 0.0)) > 0.0:
			var s_t: int = int(a_rec["slot"])
			var ag_t: float = float(a_rec["aggro"])
			if s_t == current_slot:
				ag_t *= R38_AGGRO_HYSTERESIS
			if ag_t > taunt_best_aggro:
				taunt_best_aggro = ag_t
				taunt_best_slot = s_t
	if taunt_best_slot >= 0:
		return taunt_best_slot

	var best_slot: int = -1
	var best_aggro: float = -1.0
	for a_rec: Dictionary in _allies:
		if not bool(a_rec.get("alive", false)):
			continue
		var s: int = int(a_rec["slot"])
		var ag: float = float(a_rec["aggro"])
		if s == current_slot:
			ag *= R38_AGGRO_HYSTERESIS
		if ag > best_aggro:
			best_aggro = ag
			best_slot = s
	return best_slot


func _start_hit_stop(duration_real_sec: float, scale_val: float) -> void:
	var prev_active: bool = _slowmo_active
	var prev_scale: float = Engine.time_scale
	super._start_hit_stop(duration_real_sec, scale_val)
	if prev_active and prev_scale < Engine.time_scale:
		Engine.time_scale = clampf(prev_scale, 0.05, 1.0)


func _trigger_enemy_hit_shake(enemy: Dictionary, amplitude_m: float, duration: float) -> void:
	var wmid: String = str(enemy.get("world_monster_id", ""))
	if not wmid.is_empty() and _monster_mgr != null and is_instance_valid(_monster_mgr):
		if _monster_mgr.has_method("trigger_monster_hit_shake"):
			_monster_mgr.call("trigger_monster_hit_shake", wmid, amplitude_m, duration)
			return
		if _monster_mgr.has_method("get_monster_actor"):
			var m_act: Variant = _monster_mgr.call("get_monster_actor", wmid)
			if m_act is Object and is_instance_valid(m_act as Object) and (m_act as Object).has_method("trigger_hit_shake"):
				(m_act as Object).call("trigger_hit_shake", amplitude_m, duration)
				return
	var act_v: Variant = enemy.get("actor", null)
	if act_v is Object and is_instance_valid(act_v as Object) and (act_v as Object).has_method("trigger_hit_shake"):
		(act_v as Object).call("trigger_hit_shake", amplitude_m, duration)


func _trigger_ally_hit_shake(ally: Dictionary, amplitude_m: float, duration: float) -> void:
	var actor: R25HD2DSpriteActor = _get_ally_actor(ally)
	if actor != null and actor.has_method("trigger_hit_shake"):
		actor.call("trigger_hit_shake", amplitude_m, duration)


func _step_ally_auto_attack(ally: Dictionary, dt: float) -> void:
	var prev_step: int = int(ally.get("auto_step", 0))
	_in_auto_attack_context = true
	_auto_attack_step_idx = prev_step
	super._step_ally_auto_attack(ally, dt)
	_in_auto_attack_context = false

	if int(ally.get("auto_step", 0)) != prev_step:
		var role: String = str(ally.get("role", "attacker"))
		var hid: String = str(ally.get("hero_id", "aren"))
		if hid == "lina" or role == "healer":
			_play_audio_event("swing_staff", 0.06, -3.0)
		elif prev_step == 2 or hid == "baron":
			_play_audio_event("swing_heavy", 0.06, -2.5)
		else:
			_play_audio_event("swing_light", 0.06, -3.5)


func _execute_art_for_ally(ally: Dictionary, slot_idx: int, art_id: String, ignore_cd: bool, chain_mult: float) -> Dictionary:
	var hid: String = str(ally.get("hero_id", "aren"))
	var adef: Dictionary = _rpg_state.get_art_effective_data(hid, art_id) if _rpg_state != null else {}
	var is_leader: bool = (int(ally.get("slot", -1)) == _leader_slot)
	var is_cinema_stroke: bool = _chain_attack_active and (chain_mult > 1.01)

	var prev_non_leader: bool = _r38_art_exec_non_leader
	var prev_ally_name: String = _r38_art_exec_ally_name
	_r38_art_exec_non_leader = (not is_leader) and (not is_cinema_stroke)
	_r38_art_exec_ally_name = str(ally.get("name_zh", hid))

	var res: Dictionary = super._execute_art_for_ally(ally, slot_idx, art_id, ignore_cd, chain_mult)

	_r38_art_exec_non_leader = prev_non_leader
	_r38_art_exec_ally_name = prev_ally_name

	if not bool(res.get("ok", false)):
		return res

	var kind: String = str(adef.get("kind", "attack"))
	var elem: String = str(adef.get("element", "phys"))
	var art_name: String = str(res.get("art_name_zh", adef.get("name_zh", art_id)))
	var is_heavy: bool = (slot_idx == 4) or (float(adef.get("power_mult", 1.0)) >= 1.60) or (not str(adef.get("combo_apply", "")).is_empty())

	# Update aggro gain timestamp & taunt lock cleanly
	if kind == "taunt":
		ally["last_aggro_gain_time"] = _combat_time_sec
		ally["taunt_lock_timer"] = R38_TAUNT_LOCK_SEC
		ally["aggro_decaying"] = false
		var max_other: float = 0.0
		for oa: Dictionary in _allies:
			if int(oa["slot"]) != int(ally["slot"]) and bool(oa.get("alive", false)):
				max_other = maxf(max_other, float(oa["aggro"]))
		ally["aggro"] = maxf(float(ally["aggro"]), max_other + 280.0)
	elif kind == "heal" and int(res.get("heal", 0)) > 0:
		ally["last_aggro_gain_time"] = _combat_time_sec
		ally["aggro_decaying"] = false
	elif int(res.get("damage", 0)) > 0:
		ally["last_aggro_gain_time"] = _combat_time_sec
		ally["aggro_decaying"] = false

	# Play art execution SFX by kind & element
	if is_cinema_stroke:
		_play_audio_event("limit_burst", 0.03, 0.5)
	else:
		match kind:
			"heal":
				_play_audio_event("heal", 0.04, -1.0)
			"buff":
				_play_audio_event("buff", 0.04, -1.5)
			"taunt":
				_play_audio_event("guard", 0.04, 0.0)
			_:
				match elem:
					"wind":
						_play_audio_event("magic_wind", 0.06, -1.5)
					"flame":
						_play_audio_event("magic_flame", 0.06, -1.5)
					"holy":
						_play_audio_event("magic_holy", 0.06, -1.5)
					"earth":
						_play_audio_event("magic_earth", 0.06, -1.0)
					_:
						_play_audio_event("swing_heavy" if is_heavy else "swing_light", 0.06, -1.5)

	if bool(res.get("wind_cancel", false)):
		_play_audio_event("combo", 0.04, -1.0)

	# Record ally skill telemetry on every ally + recent non-leader teammate feed
	var effect_zh: String = _build_art_effect_tag(hid, adef, res)
	ally["last_art_id"] = art_id
	ally["last_art_name_zh"] = art_name
	ally["last_art_effect_zh"] = effect_zh
	ally["last_art_kind"] = kind
	ally["last_art_elem"] = elem
	ally["last_art_timer"] = R38_ALLY_LAST_ART_SEC
	ally["last_art_max"] = R38_ALLY_LAST_ART_SEC

	if not is_leader:
		_push_recent_ally_event({
			"hero_id": hid,
			"hero_name_zh": str(ally.get("name_zh", hid)),
			"art_id": art_id,
			"art_name_zh": art_name,
			"effect_zh": effect_zh,
			"kind": kind,
			"element": elem,
			"color_hex": _element_hex(elem),
			"remaining_sec": R38_ALLY_EVENT_LIFETIME_SEC,
			"max_sec": R38_ALLY_EVENT_LIFETIME_SEC,
		})

	return res


func _push_recent_ally_event(ev: Dictionary) -> void:
	_recent_ally_events.push_front(ev)
	while _recent_ally_events.size() > R38_ALLY_EVENT_MAX:
		_recent_ally_events.pop_back()


func _build_art_effect_tag(hid: String, adef: Dictionary, res: Dictionary) -> String:
	var wb: String = str(res.get("windburst", ""))
	if not wb.is_empty():
		return "%s!" % wb
	var combo_s: String = str(res.get("combo", ""))
	if combo_s == "gale_shatter":
		return "风碎终结!"
	if combo_s == "topple":
		return "触发倾覆!"
	if combo_s == "break":
		return "触发破衡!"

	var kind: String = str(adef.get("kind", "attack"))
	var elem: String = str(adef.get("element", "phys"))
	if kind == "taunt":
		return "拉稳仇恨 +25%防"
	if kind == "heal":
		var h_amt: int = int(res.get("heal", 0))
		var aid: String = str(adef.get("id", res.get("art_id", "")))
		var is_aoe: bool = float(adef.get("aoe_radius_m", 0.0)) > 0.5 or aid.find("prayer") >= 0 or aid.find("heal") >= 0
		if h_amt > 0:
			return "%s +%d" % ["全队回复" if is_aoe else "单体回复", h_amt]
		return "全队回复" if is_aoe else "治愈光环"
	if kind == "buff":
		var p_mult: float = float(adef.get("power_mult", 0.25))
		var b_val: float = clampf(0.18 + p_mult * 0.12, 0.15, 0.45) * (1.2 if bool(res.get("wind_cancel", false)) else 1.0)
		return "全队 +%d%%攻防" % int(round(b_val * 100.0))

	var dmg: int = int(res.get("damage", 0))
	var elem_zh: String = _element_label_zh(elem)
	var verb: String = "弱化" if kind == "debuff" else ("射击" if hid == "mia" else ("重击" if hid == "baron" else "斩击"))
	if dmg > 0:
		return "%s%s %d" % [elem_zh, verb, dmg]
	return "%s%s" % [elem_zh, verb]


func _element_label_zh(elem: String) -> String:
	match elem:
		"wind":
			return "风系"
		"flame":
			return "烈焰"
		"holy":
			return "圣光"
		"earth":
			return "岩土"
		_:
			return "物理"


func _apply_attack_to_enemy(ally: Dictionary, enemy: Dictionary, art_def: Dictionary, is_wind_cancel: bool, chain_mult: float) -> Dictionary:
	var elem: String = str(art_def.get("element", "phys"))
	var weak_elem: String = str(enemy.get("weakness_elem", ""))
	var is_weakness_hit: bool = (not weak_elem.is_empty()) and (elem == weak_elem)
	var pre_sector: String = _compute_positional_sector(ally.get("pos", Vector3.ZERO) as Vector3, enemy)

	_r38_callout_dmg_ctx_active = true
	_r38_callout_is_weakness = is_weakness_hit
	_r38_callout_sector = pre_sector
	_r38_callout_is_art = not _in_auto_attack_context

	var res: Dictionary = super._apply_attack_to_enemy(ally, enemy, art_def, is_wind_cancel, chain_mult)

	_r38_callout_dmg_ctx_active = false

	var dmg: int = int(res.get("damage", 0))
	if dmg <= 0:
		return res

	# Refresh aggro gain timestamp whenever an ally deals damage
	ally["last_aggro_gain_time"] = _combat_time_sec
	ally["aggro_decaying"] = false

	var is_leader: bool = (int(ally.get("slot", -1)) == _leader_slot)
	var is_crit: bool = bool(res.get("crit", false))
	var combo_s: String = str(res.get("combo", ""))
	var windburst_s: String = str(res.get("windburst", ""))
	var sector: String = str(res.get("sector", pre_sector))
	var is_chain_hit: bool = _chain_attack_active and (chain_mult > 1.01)

	if is_crit or not combo_s.is_empty() or not windburst_s.is_empty() or is_chain_hit:
		_trigger_enemy_hit_shake(enemy, 0.16, 0.22)
		_impact_flash = maxf(_impact_flash, 0.72)
		if is_leader and not _chain_attack_active:
			_trigger_r36_hit_stop(R38_HITSTOP_PEAK_SEC, R38_HITSTOP_PEAK_SCALE)
			_add_camera_trauma(0.46)
		if not windburst_s.is_empty():
			_play_audio_event("resonance", 0.05, 0.5)
		if not combo_s.is_empty():
			_play_audio_event("combo", 0.04, 0.0)
		if is_crit:
			_play_audio_event("hit_crit", 0.05, 0.0)
		else:
			_play_audio_event("hit_heavy", 0.06, 0.0)
	elif (not _in_auto_attack_context) or is_weakness_hit:
		_trigger_enemy_hit_shake(enemy, 0.12, 0.17)
		_impact_flash = maxf(_impact_flash, 0.50 if (sector == "rear" or is_weakness_hit) else 0.44)
		if is_leader and not _chain_attack_active:
			_trigger_r36_hit_stop(R38_HITSTOP_ART_SEC, R38_HITSTOP_ART_SCALE)
			_add_camera_trauma(0.28)
		_play_audio_event("hit_heavy", 0.06, -0.5)
	else:
		var is_finisher_auto: bool = (_auto_attack_step_idx == 2)
		_trigger_enemy_hit_shake(enemy, 0.085 if is_finisher_auto else 0.07, 0.14 if is_finisher_auto else 0.12)
		if is_leader and not _chain_attack_active:
			_add_camera_trauma(0.11 if is_finisher_auto else 0.09)
		if _vfx != null and is_leader:
			var epos_sp: Vector3 = enemy.get("pos", Vector3.ZERO) as Vector3
			_vfx.spawn_hit_burst(epos_sp + Vector3(0.0, 0.92, 0.0), _element_color(elem), 0.88 if is_finisher_auto else 0.78)
		_play_audio_event("hit_light", 0.06, -1.5 if is_finisher_auto else -2.0)

	return res


func _apply_damage_to_enemy(enemy: Dictionary, dmg: int, allow_lethal: bool = true) -> void:
	var was_alive: bool = bool(enemy.get("alive", false))
	super._apply_damage_to_enemy(enemy, dmg, allow_lethal)
	if was_alive and not bool(enemy.get("alive", false)):
		_play_audio_event("monster_die", 0.05, 0.0)


func _emit_callout(world_pos: Vector3, text: String, kind: String, color_hex: String) -> void:
	var out_pos: Vector3 = world_pos
	var out_text: String = text
	var out_kind: String = kind
	var out_col: String = color_hex

	if out_text.begins_with("嘲讽护盾!"):
		out_text = out_text.replace("嘲讽护盾! ", "嘲讽护盾 · ").replace("嘲讽护盾!", "嘲讽护盾 · ")

	if _r38_art_exec_non_leader and kind == "skill":
		out_kind = "ally_skill"
		out_text = "%s · %s" % [_r38_art_exec_ally_name, text]
		out_pos = world_pos + Vector3(0.0, 0.16, 0.0)
	elif _r38_callout_dmg_ctx_active and (kind == "damage" or kind == "crit"):
		if _r38_callout_is_weakness and out_text.find("弱点") < 0:
			out_text = "弱点 %s" % out_text
			if out_kind == "damage":
				out_col = "#FFE67A"
		elif _r38_callout_is_art and _r38_callout_sector == "rear" and out_text.find("背击") < 0:
			out_text = "背击 %s" % out_text
		elif _r38_callout_is_art and _r38_callout_sector == "flank" and out_text.find("侧击") < 0:
			out_text = "侧击 %s" % out_text

	super._emit_callout(out_pos, out_text, out_kind, out_col)


func trigger_dodge() -> Dictionary:
	var res: Dictionary = super.trigger_dodge()
	if bool(res.get("ok", false)):
		_play_audio_event("dodge", 0.06, -1.0)
	return res


func trigger_guard() -> Dictionary:
	var res: Dictionary = super.trigger_guard()
	if bool(res.get("ok", false)):
		_play_audio_event("guard", 0.04, -1.0)
	return res


func _execute_perfect_parry(enemy: Dictionary, leader: Dictionary) -> void:
	super._execute_perfect_parry(enemy, leader)
	_play_audio_event("parry", 0.03, 1.0)
	_trigger_enemy_hit_shake(enemy, 0.16, 0.22)
	_impact_flash = maxf(_impact_flash, 0.84)
	_trigger_r36_hit_stop(R38_HITSTOP_PEAK_SEC, R38_HITSTOP_PEAK_SCALE)
	_add_camera_trauma(0.46)


func _execute_perfect_evasion(enemy: Dictionary, leader: Dictionary) -> void:
	super._execute_perfect_evasion(enemy, leader)
	_play_audio_event("combo", 0.04, 0.5)


func _interrupt_enemy_telegraph(ally: Dictionary, enemy: Dictionary) -> void:
	super._interrupt_enemy_telegraph(ally, enemy)
	_play_audio_event("combo", 0.04, 0.5)
	_trigger_enemy_hit_shake(enemy, 0.15, 0.22)


func _shatter_enemy_guard_stance(ally: Dictionary, enemy: Dictionary) -> void:
	super._shatter_enemy_guard_stance(ally, enemy)
	_play_audio_event("combo", 0.04, 0.5)
	_trigger_enemy_hit_shake(enemy, 0.15, 0.22)


func _execute_enemy_telegraph_impact(enemy: Dictionary) -> void:
	_play_audio_event("hit_heavy", 0.05, 0.5)
	super._execute_enemy_telegraph_impact(enemy)


func _apply_damage_to_ally(ally: Dictionary, dmg: int, is_leader: bool) -> void:
	super._apply_damage_to_ally(ally, dmg, is_leader)
	if dmg > 0:
		_play_audio_event("hit_enemy", 0.06, -1.0)
		_trigger_ally_hit_shake(ally, 0.09, 0.15)


func trigger_assist_or_revive(ally_slot: int) -> Dictionary:
	var res: Dictionary = super.trigger_assist_or_revive(ally_slot)
	if bool(res.get("ok", false)):
		_play_audio_event("heal", 0.04, 0.0)
	return res


func trigger_concert_chain_attack() -> Dictionary:
	var res: Dictionary = super.trigger_concert_chain_attack()
	if bool(res.get("ok", false)):
		_play_audio_event("limit_burst", 0.02, 0.5)
	return res


func select_chain_attack_art(art_slot_idx: int) -> Dictionary:
	var res: Dictionary = super.select_chain_attack_art(art_slot_idx)
	if bool(res.get("ok", false)) and bool(res.get("finished", false)) and int(res.get("finale_damage", 0)) > 0:
		_play_audio_event("resonance", 0.03, 1.0)
	return res


func use_combat_quick_item(quick_slot: int) -> Dictionary:
	var res: Dictionary = super.use_combat_quick_item(quick_slot)
	if bool(res.get("ok", false)):
		if int(res.get("damage", 0)) > 0:
			_play_audio_event("hit_heavy", 0.05, 0.0)
		else:
			_play_audio_event("heal", 0.04, -0.5)
	return res


func switch_leader_slot(slot_idx: int) -> bool:
	var ok: bool = super.switch_leader_slot(slot_idx)
	if ok:
		_play_audio_event("ui_click", 0.04, -1.5)
	return ok


func _finish_victory() -> void:
	var prev_levels: Dictionary = {}
	if _rpg_state != null:
		for a_rec: Dictionary in _allies:
			var hid: String = str(a_rec.get("hero_id", ""))
			if not hid.is_empty():
				var hrec: Dictionary = _rpg_state.get_hero_record(hid)
				prev_levels[hid] = int(hrec.get("level", 1))

	super._finish_victory()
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


func _teardown_combat() -> void:
	_leash_out_timer = 0.0
	_safe_zone_timer = 0.0
	_leash_dist_m = 0.0
	_leash_enemy_dist_m = 0.0
	_leash_warning = false
	_leash_in_safe_zone = false
	_leash_warn_callout_cd = 0.0
	_recent_ally_events.clear()
	_in_auto_attack_context = false
	_r38_art_exec_non_leader = false
	_r38_callout_dmg_ctx_active = false
	super._teardown_combat()


func _build_ally_tactical_readiness(ally: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _rpg_state == null:
		return out

	var hid: String = str(ally.get("hero_id", ""))
	if hid.is_empty():
		return out

	var arts_state: Dictionary = _rpg_state.get_hero_arts_state(hid)
	var active_slots: Array = arts_state.get("active_slots", []) as Array
	var cds: Array = ally.get("art_cds", []) as Array
	var alive: bool = bool(ally.get("alive", false))

	var by_role: Dictionary = {}
	for idx: int in range(mini(4, active_slots.size())):
		var aid: String = str(active_slots[idx])
		if aid.is_empty():
			continue
		var adef: Dictionary = _rpg_state.get_art_effective_data(hid, aid)
		if adef.is_empty():
			continue
		var kind: String = str(adef.get("kind", "attack"))
		var c_apply: String = str(adef.get("combo_apply", ""))
		var role_key: String = ""
		var label_zh: String = ""
		var prio: int = 99

		if kind == "taunt":
			role_key = "taunt"
			label_zh = "嘲讽"
			prio = 1
		elif kind == "heal":
			role_key = "heal"
			label_zh = "治疗"
			prio = 2
		elif c_apply == "break":
			role_key = "break"
			label_zh = "破衡"
			prio = 3
		elif c_apply == "topple":
			role_key = "topple"
			label_zh = "倾覆"
			prio = 4
		elif c_apply == "gale_shatter":
			role_key = "gale_shatter"
			label_zh = "终结"
			prio = 5
		elif kind == "buff":
			role_key = "buff"
			label_zh = "增益"
			prio = 6
		else:
			continue

		var cd_val: float = float(cds[idx]) if idx < cds.size() else 0.0
		var is_ready: bool = alive and cd_val <= 0.01
		var cand: Dictionary = {
			"role_key": role_key,
			"label_zh": label_zh,
			"art_id": aid,
			"art_name_zh": str(adef.get("name_zh", "")),
			"ready": is_ready,
			"cd_sec": snappedf(maxf(0.0, cd_val), 0.1),
			"slot_idx": idx,
			"_prio": prio,
		}
		if not by_role.has(role_key):
			by_role[role_key] = cand
		else:
			var prev: Dictionary = by_role[role_key] as Dictionary
			var prev_cd: float = float(prev.get("cd_sec", 99.0))
			if (is_ready and not bool(prev.get("ready", false))) or (cd_val < prev_cd):
				by_role[role_key] = cand

	var collected: Array[Dictionary] = []
	for rk_v: Variant in by_role.keys():
		collected.append(by_role[rk_v] as Dictionary)

	collected.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("_prio", 99)) < int(b.get("_prio", 99))
	)

	for i: int in range(mini(3, collected.size())):
		var item: Dictionary = collected[i].duplicate()
		item.erase("_prio")
		out.append(item)

	return out


func _build_ally_active_buffs(ally: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var buffs_v: Variant = ally.get("buffs", [])
	if not (buffs_v is Array):
		return out

	var merged: Dictionary = {}
	for b_v: Variant in (buffs_v as Array):
		if not (b_v is Dictionary):
			continue
		var bd: Dictionary = b_v as Dictionary
		var st: String = str(bd.get("stat", ""))
		if st.is_empty():
			continue
		var val: float = float(bd.get("value", 0.0))
		var tmr: float = float(bd.get("timer", 0.0))
		if not merged.has(st):
			merged[st] = {"stat": st, "value": val, "timer": tmr}
		else:
			var prev: Dictionary = merged[st] as Dictionary
			prev["value"] = float(prev["value"]) + val
			prev["timer"] = maxf(float(prev["timer"]), tmr)

	for st_v: Variant in merged.keys():
		var m: Dictionary = merged[st_v] as Dictionary
		var st_s: String = str(m["stat"])
		var pct: int = int(round(float(m["value"]) * 100.0))
		var lbl: String = ""
		match st_s:
			"atk_pct":
				lbl = "+%d%%攻" % pct
			"def_pct":
				lbl = "+%d%%防" % pct
			"mag_pct":
				lbl = "+%d%%魔" % pct
			"crit_add":
				lbl = "+%d%%暴" % pct
			_:
				lbl = "+%d%%" % pct
		out.append({
			"stat": st_s,
			"label_zh": lbl,
			"value": snappedf(float(m["value"]), 0.01),
			"timer": snappedf(float(m["timer"]), 0.1),
		})
	return out


func _evaluate_leader_art_synergy(art_snap: Dictionary, tgt_e: Dictionary) -> String:
	if tgt_e.is_empty():
		return ""
	var kind: String = str(art_snap.get("kind", "attack"))
	if kind == "heal" or kind == "buff":
		return ""

	var c_apply: String = str(art_snap.get("combo_apply", ""))
	var elem: String = str(art_snap.get("element", "phys"))
	var combo_now: String = str(tgt_e.get("combo_stage", ""))
	var prime_now: String = str(tgt_e.get("element_prime", ""))
	var guard_stance: bool = bool(tgt_e.get("guard_stance_active", false))
	var tel_active: bool = bool(tgt_e.get("telegraph_active", false))

	if guard_stance and c_apply == "break":
		return "破盾破衡"
	if tel_active and (c_apply == "break" or c_apply == "topple"):
		return "打断蓄力"
	if combo_now == "topple" and c_apply == "gale_shatter":
		return "连携终结"
	if combo_now == "break" and c_apply == "topple":
		return "连携倾覆"
	if combo_now == "topple" and elem == "earth":
		return "碎岩震波"
	if (prime_now == "wind" and elem == "flame") or (prime_now == "flame" and elem == "wind"):
		return "烈风灼爆"
	if (prime_now == "wind" and elem == "holy") or (prime_now == "holy" and elem == "wind"):
		return "澄风愈浪"
	return ""


func get_combat_hud_snapshot() -> Dictionary:
	var snap: Dictionary = super.get_combat_hud_snapshot()
	snap["audio_muted"] = is_audio_muted()
	if not bool(snap.get("in_combat", false)):
		return snap

	var tgt_e: Dictionary = _get_locked_enemy()

	# Enrich party array with R38 aggro ratio, decay state, taunt lock, last_art, tactical_readiness, active_buffs
	var max_aggro: float = 1.0
	for a_rec: Dictionary in _allies:
		if bool(a_rec.get("alive", false)):
			max_aggro = maxf(max_aggro, float(a_rec.get("aggro", 0.0)))

	var party_v: Variant = snap.get("party", [])
	if party_v is Array:
		var party_arr: Array = party_v as Array
		for i: int in range(mini(party_arr.size(), _allies.size())):
			var p_item: Variant = party_arr[i]
			if not (p_item is Dictionary):
				continue
			var pd: Dictionary = p_item as Dictionary
			var a_rec: Dictionary = _allies[i]
			var alive_a: bool = bool(a_rec.get("alive", false))
			var ag_ratio: float = clampf(float(a_rec.get("aggro", 0.0)) / max_aggro, 0.0, 1.0) if alive_a else 0.0
			var last_t: float = float(a_rec.get("last_art_timer", 0.0))
			var last_elem: String = str(a_rec.get("last_art_elem", "phys"))
			pd["aggro_ratio"] = snappedf(ag_ratio, 0.01)
			pd["aggro_decaying"] = bool(a_rec.get("aggro_decaying", false))
			pd["taunt_lock_timer"] = snappedf(float(a_rec.get("taunt_lock_timer", 0.0)), 0.05)
			pd["last_art"] = {
				"active": last_t > 0.0,
				"art_id": str(a_rec.get("last_art_id", "")),
				"name_zh": str(a_rec.get("last_art_name_zh", "")),
				"effect_zh": str(a_rec.get("last_art_effect_zh", "")),
				"kind": str(a_rec.get("last_art_kind", "")),
				"element": last_elem,
				"color_hex": _element_hex(last_elem),
				"timer": snappedf(last_t, 0.05),
				"max_timer": snappedf(float(a_rec.get("last_art_max", R38_ALLY_LAST_ART_SEC)), 0.05),
			}
			pd["tactical_readiness"] = _build_ally_tactical_readiness(a_rec)
			pd["active_buffs"] = _build_ally_active_buffs(a_rec)

	# Enrich leader_arts with synergy_recommended & synergy_tag
	var larts_v: Variant = snap.get("leader_arts", [])
	if larts_v is Array:
		for la_v: Variant in (larts_v as Array):
			if not (la_v is Dictionary):
				continue
			var lad: Dictionary = la_v as Dictionary
			var is_ready: bool = bool(lad.get("ready", false))
			var raw_tag: String = _evaluate_leader_art_synergy(lad, tgt_e)
			var rec_now: bool = is_ready and (not raw_tag.is_empty())
			lad["synergy_recommended"] = rec_now
			lad["synergy_tag"] = raw_tag if rec_now else ""

	# Field leash & safe-zone state
	var leash_prog: float = 0.0
	var leash_status_zh: String = ""
	if _leash_in_safe_zone:
		leash_prog = clampf(_safe_zone_timer / R38_SAFE_ZONE_DISENGAGE_SEC, 0.0, 1.0)
		leash_status_zh = "城镇安全区 · 即将脱战"
	elif _leash_dist_m >= _leash_radius_m:
		leash_prog = clampf(_leash_out_timer / R38_LEASH_DISENGAGE_SEC, 0.0, 1.0)
		leash_status_zh = "超出警戒范围 · 脱离战斗中"
	elif _leash_warning:
		leash_status_zh = "接近警戒边界 · 继续远离将脱战"

	snap["leash"] = {
		"dist_m": snappedf(_leash_dist_m, 0.1),
		"enemy_dist_m": snappedf(_leash_enemy_dist_m, 0.1),
		"radius_m": snappedf(_leash_radius_m, 0.1),
		"warning": _leash_warning,
		"in_safe_zone": _leash_in_safe_zone,
		"out_timer": snappedf(_leash_out_timer, 0.05),
		"out_max_sec": R38_LEASH_DISENGAGE_SEC,
		"safe_zone_timer": snappedf(_safe_zone_timer, 0.05),
		"safe_zone_max_sec": R38_SAFE_ZONE_DISENGAGE_SEC,
		"progress": snappedf(leash_prog, 0.02),
		"status_zh": leash_status_zh,
	}

	var recent_copy: Array[Dictionary] = []
	for ev: Dictionary in _recent_ally_events:
		recent_copy.append(ev.duplicate())
	snap["recent_ally_events"] = recent_copy

	return snap
