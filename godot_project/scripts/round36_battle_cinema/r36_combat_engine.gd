extends R35CombatEngine
class_name R36CombatEngine

## Round 36 Combat Choreography, Tactical Formation Spacing & Cinema Chain Engine:
## - Fixes melee crowding (`_compute_companion_desired_pos`): enforces min_ally_sep >= 1.75m
##   (tank holds front 2.15m, melee flanks +/-68 deg / 2.35m, ranged holds 4.5-5.3m back arc).
## - Drives full Col 6 / Col 7 combat actions (`slash`, `heavy_slash`, `cast`, `shoot`,
##   `taunt`, `guard`, `parry`, `dodge`, `charge`, `hit_recoil`), hit-flash, directional
##   micro-knockback, proportional real-time micro hit-stop (0.04s / 0.085s, non-blocking),
##   pulsing telegraph charge auras, and ground scorch decals on heavy Flame/Earth/AoE hits.
## - Movie-grade「晨风合奏」Chain Attack: enables Clean Ground mode, engages R36 cinema
##   camera, dashes active striker cleanly into side-front arc (~2.25m), triggers Col 6
##   pose + cinema vortex burst + Cut-in signal + impact flash + Boss-head crit anchor
##   at `enemy.pos + Vector3(0, enemy_h * 0.85, 0)`.

signal cinema_cutin_triggered(hero_id: String, art_name: String, step_idx: int, mult: float, elem_hex: String)
signal cinema_state_changed(active: bool, focus_world_pos: Vector3)

const R36_ACTOR_SCRIPT_PATH: String = "res://scripts/round36_battle_cinema/r36_battle_sprite_actor.gd"
const R36_BATTLE_SPRITE_SHADER_PATH: String = "res://shaders/round36_battle_cinema/r36_hd2d_battle_sprite.gdshader"

const R36_MIN_ALLY_SEP_M: float = 1.75
const R36_HITSTOP_HEAVY_SEC: float = 0.04
const R36_HITSTOP_CRIT_SEC: float = 0.085

const R36_SPECIES_HEIGHT_M: Dictionary = {
	"mon_slime": 0.85,
	"mon_wolf": 1.05,
	"mon_skeleton": 1.64,
	"mon_ruin_knight": 2.05,
}

var _r36_actor_script_loaded: bool = false
var _r36_actor_script: GDScript = null
var _r36_battle_shader_loaded: bool = false
var _r36_battle_shader: Shader = null

var _cinema_focus_world_pos: Vector3 = Vector3.ZERO
var _impact_flash: float = 0.0
var _was_cinema_active: bool = false

var _override_dmg_callout_pos: bool = false
var _dmg_callout_pos_override: Vector3 = Vector3.ZERO
var _dmg_callout_promote_chain: bool = false
var _hero_regen_cache: Dictionary = {}
var _regen_cache_rpg_ref: Object = null


func _invalidate_regen_cache_on_state(section: String) -> void:
	if section != "stats":
		_hero_regen_cache.clear()


func _ensure_regen_cache_signal() -> void:
	if _rpg_state == null or not is_instance_valid(_rpg_state):
		return
	if _regen_cache_rpg_ref != _rpg_state:
		_regen_cache_rpg_ref = _rpg_state
		_hero_regen_cache.clear()
		if _rpg_state.has_signal("state_changed") and not _rpg_state.is_connected("state_changed", Callable(self, "_invalidate_regen_cache_on_state")):
			_rpg_state.connect("state_changed", Callable(self, "_invalidate_regen_cache_on_state"))


func _get_cached_hero_regen(hid: String) -> float:
	_ensure_regen_cache_signal()
	if _hero_regen_cache.has(hid):
		return float(_hero_regen_cache[hid])
	var regen_ps: float = 0.0
	if _rpg_state != null:
		var st: Dictionary = _rpg_state.get_hero_stats(hid)
		var fx: Dictionary = _extract_combat_effects(st)
		regen_ps = _effect_val(fx, ["regen_per_sec", "hp_regen"], 0.0)
	_hero_regen_cache[hid] = regen_ps
	return regen_ps


func _ensure_r36_actor_script() -> GDScript:
	if not _r36_actor_script_loaded:
		_r36_actor_script_loaded = true
		if ResourceLoader.exists(R36_ACTOR_SCRIPT_PATH):
			_r36_actor_script = ResourceLoader.load(R36_ACTOR_SCRIPT_PATH) as GDScript
	return _r36_actor_script


func _get_enemy_visual_h(enemy: Dictionary) -> float:
	var sp: String = str(enemy.get("species_id", "mon_skeleton"))
	var h: float = float(R36_SPECIES_HEIGHT_M.get(sp, 1.64))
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


func _spawn_enemy_sprite_actor(species_id: String, pos: Vector3, fwd: Vector3) -> R25HD2DSpriteActor:
	if _combat_actors_root == null or not is_instance_valid(_combat_actors_root):
		return null

	var scr: GDScript = _ensure_r36_actor_script()
	var actor: R25HD2DSpriteActor = null
	if scr != null:
		var inst: Variant = scr.new()
		if inst is R25HD2DSpriteActor:
			actor = inst as R25HD2DSpriteActor
	if actor == null:
		actor = R25HD2DSpriteActor.new()
	actor.name = "CombatEnemy_%s" % species_id

	var tex: Texture2D = null
	var mat: ShaderMaterial = null
	if _player_ctrl != null and _player_ctrl.has_method("_resolve_char_sheet_tex"):
		tex = _player_ctrl.call("_resolve_char_sheet_tex", species_id) as Texture2D
	var mats_obj: Variant = _player_ctrl.get("_mats") if _player_ctrl != null else null
	if tex == null and mats_obj is Object and (mats_obj as Object).has_method("get_char_sheet_texture"):
		tex = (mats_obj as Object).call("get_char_sheet_texture", species_id) as Texture2D
	if mats_obj is Object and (mats_obj as Object).has_method("get_battle_sprite_mat"):
		mat = (mats_obj as Object).call("get_battle_sprite_mat", tex) as ShaderMaterial
	if mat == null:
		if not _r36_battle_shader_loaded:
			_r36_battle_shader_loaded = true
			if ResourceLoader.exists(R36_BATTLE_SPRITE_SHADER_PATH):
				_r36_battle_shader = ResourceLoader.load(R36_BATTLE_SPRITE_SHADER_PATH) as Shader
		if _r36_battle_shader != null:
			mat = ShaderMaterial.new()
			mat.shader = _r36_battle_shader
			if tex != null:
				mat.set_shader_parameter("sprite_tex", tex)
	var cols_cnt: int = 8 if (tex != null and tex.get_width() >= 700) else 6
	if mat == null and mats_obj is Object and (mats_obj as Object).has_method("make_sprite_shader_mat"):
		mat = (mats_obj as Object).call("make_sprite_shader_mat", tex, cols_cnt, 4, 0.0) as ShaderMaterial
	if mat == null:
		var sh: Shader = ResourceLoader.load("res://shaders/round25_hd2d_xc2/r25_hd2d_sprite.gdshader") as Shader
		mat = ShaderMaterial.new()
		if sh != null:
			mat.shader = sh

	var target_h: float = float(R36_SPECIES_HEIGHT_M.get(species_id, 1.64))
	var fallback_px_h: int = 69
	var shadow_r: float = 0.46
	if species_id == "mon_slime":
		fallback_px_h = 47
		shadow_r = 0.38
	elif species_id == "mon_wolf":
		fallback_px_h = 47
		shadow_r = 0.48
	elif species_id == "mon_ruin_knight":
		fallback_px_h = 93
		shadow_r = 0.62

	var px_h: int = fallback_px_h
	var foot_y: float = 94.0
	if tex != null:
		var img: Image = tex.get_image()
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
				foot_y = float(max_y + 1)

	var px_size: float = clampf(target_h / float(maxi(16, px_h)), 0.013, 0.034)
	actor.setup_character(species_id, tex, mat, {
		"cols": cols_cnt,
		"rows": 4,
		"cell_px": Vector2i(96, 96),
		"enable_prompt_badge": false,
		"foot_anchor_y_px": foot_y,
		"world_pixel_size_m": px_size,
		"shadow_radius": shadow_r,
		"auto_ground_foot": true,
	})
	actor.set_meta("target_height_m", target_h)
	actor.set_meta("visual_h_m", float(px_h) * px_size)
	_set_n3d_pos(actor, pos)
	actor.set_facing_dir(fwd)
	_combat_actors_root.add_child(actor)
	return actor


func start_encounter(enemy_specs: Array[Dictionary], anchor_pos: Vector3, source_monster_id: String = "") -> bool:
	_impact_flash = 0.0
	_was_cinema_active = false
	_cinema_focus_world_pos = anchor_pos
	_hero_regen_cache.clear()
	_ensure_regen_cache_signal()
	var ok: bool = super.start_encounter(enemy_specs, anchor_pos, source_monster_id)
	if not ok:
		return false

	for e_rec: Dictionary in _enemies:
		e_rec["_prev_tel_active"] = false
		e_rec["_prev_nw_active"] = false
		e_rec["_prev_guard_stance"] = false

	# Ensure initial tactical spread has zero ally crowding on frame 0
	var tgt_e: Dictionary = _get_locked_enemy()
	if not tgt_e.is_empty():
		var live_3d: bool = _is_live_3d()
		for ally: Dictionary in _allies:
			if int(ally["slot"]) == _leader_slot or not bool(ally["alive"]):
				continue
			var desired_p: Vector3 = _compute_companion_desired_pos(ally, tgt_e)
			if _monster_mgr != null and _monster_mgr.has_method("resolve_combat_ground_y"):
				desired_p.y = float(_monster_mgr.call("resolve_combat_ground_y", desired_p.x, desired_p.z, desired_p.y))
			ally["pos"] = desired_p
			var fdir: Vector3 = (tgt_e["pos"] as Vector3) - desired_p
			fdir.y = 0.0
			if fdir.length_squared() > 0.001:
				ally["forward"] = fdir.normalized()
			if live_3d:
				var cidx: int = int(ally.get("comp_ctrl_idx", -1))
				var comps_v: Variant = _player_ctrl.get("companions")
				if comps_v is Array and cidx >= 0 and cidx < (comps_v as Array).size():
					var cd: Variant = (comps_v as Array)[cidx]
					if cd is Dictionary:
						var cb: CharacterBody3D = (cd as Dictionary).get("body", null) as CharacterBody3D
						if cb != null and is_instance_valid(cb):
							_set_n3d_pos(cb, desired_p)
							cb.velocity = Vector3.ZERO
							cb.reset_physics_interpolation()
		_cinema_focus_world_pos = (_allies[_leader_slot]["pos"] as Vector3).lerp(tgt_e["pos"] as Vector3, 0.42)
	return true


func step(dt: float) -> void:
	var safe_dt: float = clampf(dt, 0.0, 0.1)
	var real_dt: float = clampf(safe_dt / maxf(Engine.time_scale, 0.05), 0.0, 0.1)
	_impact_flash = maxf(0.0, _impact_flash - real_dt * 3.8)

	if _in_combat and _chain_attack_active and _vfx != null and _vfx.has_method("set_cinema_clean_ground"):
		_vfx.call("set_cinema_clean_ground", true)

	super.step(dt)

	if _in_combat and not _chain_attack_active:
		var tgt_e: Dictionary = _get_locked_enemy()
		if not tgt_e.is_empty() and _leader_slot >= 0 and _leader_slot < _allies.size():
			_cinema_focus_world_pos = (_allies[_leader_slot]["pos"] as Vector3).lerp(tgt_e["pos"] as Vector3, 0.36)


func _step_ally_timers(ally: Dictionary, dt: float) -> void:
	ally["wind_cancel_timer"] = maxf(0.0, float(ally["wind_cancel_timer"]) - dt)
	ally["invuln_timer"] = maxf(0.0, float(ally["invuln_timer"]) - dt)
	ally["ai_art_cooldown"] = maxf(0.0, float(ally["ai_art_cooldown"]) - dt)
	ally["action_lock_timer"] = maxf(0.0, float(ally.get("action_lock_timer", 0.0)) - dt)
	ally["guard_cd"] = maxf(0.0, float(ally.get("guard_cd", 0.0)) - dt)
	ally["guard_timer"] = maxf(0.0, float(ally.get("guard_timer", 0.0)) - dt)
	ally["parry_timer"] = maxf(0.0, float(ally.get("parry_timer", 0.0)) - dt)
	ally["hit_flash_timer"] = maxf(0.0, float(ally["hit_flash_timer"]) - dt)

	if bool(ally["alive"]) and _rpg_state != null:
		var regen_ps: float = _get_cached_hero_regen(str(ally["hero_id"]))
		if regen_ps > 0.0:
			var acc: float = float(ally.get("regen_acc", 0.0)) + regen_ps * dt
			if acc >= 1.0:
				var whole: int = int(floor(acc))
				ally["regen_acc"] = acc - float(whole)
				var new_hp: int = mini(int(ally["max_hp"]), int(ally["hp"]) + whole)
				if new_hp != int(ally["hp"]):
					ally["hp"] = new_hp
					_rpg_state.set_hero_hp(str(ally["hero_id"]), new_hp)
			else:
				ally["regen_acc"] = acc

	var cds: Array = ally["art_cds"] as Array
	for ci: int in range(cds.size()):
		cds[ci] = maxf(0.0, float(cds[ci]) - dt)

	var buffs: Array = ally["buffs"] as Array
	for bi: int in range(buffs.size() - 1, -1, -1):
		var bd: Dictionary = buffs[bi] as Dictionary
		var rem: float = float(bd.get("timer", 0.0)) - dt
		if rem <= 0.0:
			buffs.remove_at(bi)
		else:
			bd["timer"] = rem


func _compute_companion_desired_pos(ally: Dictionary, tgt_e: Dictionary) -> Vector3:
	if tgt_e.is_empty():
		return ally["pos"] as Vector3

	var epos: Vector3 = tgt_e["pos"] as Vector3
	var efwd_raw: Vector3 = tgt_e.get("forward", Vector3(0.0, 0.0, 1.0)) as Vector3
	var efwd: Vector3 = Vector3(efwd_raw.x, 0.0, efwd_raw.z)
	if efwd.length_squared() < 0.0001:
		efwd = Vector3(0.0, 0.0, 1.0)
	else:
		efwd = efwd.normalized()
	var eright: Vector3 = Vector3(efwd.z, 0.0, -efwd.x).normalized()

	var role: String = str(ally.get("role", "attacker"))
	var my_slot: int = int(ally.get("slot", 0))
	var slot_sign: float = -1.0 if (my_slot % 2 == 0) else 1.0

	var desired: Vector3 = epos + efwd * 2.55
	var r_min: float = 2.15
	var r_max: float = 2.95
	match role:
		"defender":
			desired = epos + efwd * 2.20
			r_min = 2.00
			r_max = 2.55
		"healer":
			var h_ang: float = deg_to_rad(-32.0 if slot_sign < 0.0 else 32.0)
			var h_dir: Vector3 = (efwd * cos(h_ang) + eright * sin(h_ang)).normalized()
			desired = epos + h_dir * 4.75
			r_min = 4.50
			r_max = 5.30
		"support":
			var s_ang: float = deg_to_rad(40.0 if slot_sign > 0.0 else -40.0)
			var s_dir: Vector3 = (efwd * cos(s_ang) + eright * sin(s_ang)).normalized()
			desired = epos + s_dir * 5.05
			r_min = 4.50
			r_max = 5.30
		_:
			var m_ang: float = deg_to_rad(88.0) * slot_sign
			var m_dir: Vector3 = (efwd * cos(m_ang) + eright * sin(m_ang)).normalized()
			desired = epos + m_dir * 2.55
			r_min = 2.20
			r_max = 2.95

	# Enforce strict minimum ally separation (>= 1.75m) via tangential circle rotation around enemy
	# so radial [r_min, r_max] clamping NEVER collapses two collinear allies together!
	for _pass_i: int in range(6):
		var pushed: bool = false
		for oa: Dictionary in _allies:
			if int(oa.get("slot", -1)) == my_slot or not bool(oa.get("alive", false)):
				continue
			var opos: Vector3 = oa["pos"] as Vector3
			var dx: float = desired.x - opos.x
			var dz: float = desired.z - opos.z
			var d_xz: float = sqrt(dx * dx + dz * dz)
			if d_xz < R36_MIN_ALLY_SEP_M:
				var d_vec: Vector2 = Vector2(desired.x - epos.x, desired.z - epos.z)
				var o_vec: Vector2 = Vector2(opos.x - epos.x, opos.z - epos.z)
				var cur_r: float = clampf(d_vec.length(), r_min, r_max)
				var d_ang: float = atan2(d_vec.x, d_vec.y)
				var o_ang: float = atan2(o_vec.x, o_vec.y)
				var diff: float = wrapf(d_ang - o_ang, -PI, PI)
				var rot_sign: float = 1.0 if (diff > 0.02 or (absf(diff) <= 0.02 and slot_sign >= 0.0)) else -1.0
				var req_ang: float = 2.0 * asin(clampf((R36_MIN_ALLY_SEP_M + 0.16) / (2.0 * maxf(cur_r, 1.4)), 0.0, 0.96))
				var new_ang: float = o_ang + rot_sign * maxf(req_ang, absf(diff) + 0.35)
				desired.x = epos.x + sin(new_ang) * cur_r
				desired.z = epos.z + cos(new_ang) * cur_r
				pushed = true
		var from_e: Vector3 = Vector3(desired.x - epos.x, 0.0, desired.z - epos.z)
		var ed_len: float = from_e.length()
		if ed_len < 0.01:
			from_e = efwd
			ed_len = 1.0
		var clamped_r: float = clampf(ed_len, r_min, r_max)
		desired.x = epos.x + (from_e.x / ed_len) * clamped_r
		desired.z = epos.z + (from_e.z / ed_len) * clamped_r
		if not pushed:
			break

	desired.y = epos.y
	return desired


func get_ally_min_separation_m() -> float:
	var min_d: float = 999.0
	var count: int = 0
	for i: int in range(_allies.size()):
		if not bool(_allies[i].get("alive", false)):
			continue
		count += 1
		var pi: Vector3 = _allies[i]["pos"] as Vector3
		for j: int in range(i + 1, _allies.size()):
			if not bool(_allies[j].get("alive", false)):
				continue
			var pj: Vector3 = _allies[j]["pos"] as Vector3
			var d: float = Vector2(pi.x - pj.x, pi.z - pj.z).length()
			min_d = minf(min_d, d)
	return min_d if count >= 2 else 0.0


func _get_ally_actor(ally: Dictionary) -> R25HD2DSpriteActor:
	if _player_ctrl == null or not is_instance_valid(_player_ctrl):
		return null
	if int(ally.get("slot", -1)) == _leader_slot:
		var aa: Variant = _player_ctrl.get("aren_actor")
		return aa as R25HD2DSpriteActor if (aa is R25HD2DSpriteActor and is_instance_valid(aa as Object)) else null
	var cidx: int = int(ally.get("comp_ctrl_idx", -1))
	var comps: Variant = _player_ctrl.get("companions")
	if comps is Array and cidx >= 0 and cidx < (comps as Array).size():
		var cd: Variant = (comps as Array)[cidx]
		if cd is Dictionary:
			var ca: Variant = (cd as Dictionary).get("actor", null)
			return ca as R25HD2DSpriteActor if (ca is R25HD2DSpriteActor and is_instance_valid(ca as Object)) else null
	return null


func _play_ally_action(ally: Dictionary, action_type: String, toward_dir: Vector3, duration: float = 0.42) -> void:
	var actor: R25HD2DSpriteActor = _get_ally_actor(ally)
	if actor == null:
		return
	if toward_dir.length_squared() > 0.001:
		var hdir: Vector3 = Vector3(toward_dir.x, 0.0, toward_dir.z).normalized()
		ally["forward"] = hdir
		actor.set_facing_dir(hdir)
	if actor.has_method("play_combat_action"):
		actor.call("play_combat_action", action_type, toward_dir, duration)


func _trigger_ally_hit_flash(ally: Dictionary, col: Color, duration: float = 0.16) -> void:
	var actor: R25HD2DSpriteActor = _get_ally_actor(ally)
	if actor != null and actor.has_method("trigger_hit_flash"):
		actor.call("trigger_hit_flash", col, duration)


func _play_enemy_action(enemy: Dictionary, action_type: String, toward_dir: Vector3, duration: float = 0.42) -> void:
	var wmid: String = str(enemy.get("world_monster_id", ""))
	if not wmid.is_empty() and _monster_mgr != null and _monster_mgr.has_method("play_monster_combat_action"):
		_monster_mgr.call("play_monster_combat_action", wmid, action_type, toward_dir, duration)
		return
	var act_v: Variant = enemy.get("actor", null)
	if act_v is R25HD2DSpriteActor and is_instance_valid(act_v as Object):
		var act: R25HD2DSpriteActor = act_v as R25HD2DSpriteActor
		if act.has_method("play_combat_action"):
			act.call("play_combat_action", action_type, toward_dir, duration)


func _trigger_enemy_hit_flash(enemy: Dictionary, col: Color, duration: float = 0.16) -> void:
	var wmid: String = str(enemy.get("world_monster_id", ""))
	if not wmid.is_empty() and _monster_mgr != null and _monster_mgr.has_method("trigger_monster_hit_flash"):
		_monster_mgr.call("trigger_monster_hit_flash", wmid, col, duration)
		return
	var act_v: Variant = enemy.get("actor", null)
	if act_v is R25HD2DSpriteActor and is_instance_valid(act_v as Object):
		var act: R25HD2DSpriteActor = act_v as R25HD2DSpriteActor
		if act.has_method("trigger_hit_flash"):
			act.call("trigger_hit_flash", col, duration)


func _set_enemy_charge_aura(enemy: Dictionary, active: bool, col: Color = Color(0.32, 0.95, 1.0), intensity: float = 0.85) -> void:
	var wmid: String = str(enemy.get("world_monster_id", ""))
	if not wmid.is_empty() and _monster_mgr != null and _monster_mgr.has_method("set_monster_charge_aura"):
		_monster_mgr.call("set_monster_charge_aura", wmid, active, col, intensity)
		return
	var act_v: Variant = enemy.get("actor", null)
	if act_v is R25HD2DSpriteActor and is_instance_valid(act_v as Object):
		var act: R25HD2DSpriteActor = act_v as R25HD2DSpriteActor
		if act.has_method("set_charge_aura"):
			act.call("set_charge_aura", active, col, intensity)


func _step_ally_auto_attack(ally: Dictionary, dt: float) -> void:
	var prev_step: int = int(ally.get("auto_step", 0))
	var tgt_e: Dictionary = _get_locked_enemy()
	super._step_ally_auto_attack(ally, dt)
	if int(ally.get("auto_step", 0)) != prev_step and not tgt_e.is_empty():
		var role: String = str(ally.get("role", "attacker"))
		var hid: String = str(ally.get("hero_id", "aren"))
		var toward_dir: Vector3 = (tgt_e["pos"] as Vector3) - (ally["pos"] as Vector3)
		toward_dir.y = 0.0
		var act_type: String = "slash"
		if hid == "lina" or role == "healer":
			act_type = "cast"
		elif hid == "mia" or role == "support":
			act_type = "shoot"
		elif prev_step == 2 or hid == "baron":
			act_type = "heavy_slash"
		_play_ally_action(ally, act_type, toward_dir.normalized(), 0.40)


func _resolve_art_action_type(hid: String, adef: Dictionary, slot_idx: int, chain_mult: float) -> String:
	var kind: String = str(adef.get("kind", "attack"))
	if kind == "heal" or kind == "buff" or hid == "lina":
		return "cast"
	if hid == "mia":
		return "shoot"
	if kind == "taunt":
		return "taunt"
	if hid == "baron":
		return "heavy_slash"
	var pmult: float = float(adef.get("power_mult", 1.0))
	if slot_idx == 4 or pmult >= 1.60 or chain_mult > 1.01 or not str(adef.get("combo_apply", "")).is_empty():
		return "heavy_slash"
	return "slash"


func _move_ally_body_to(ally: Dictionary, new_pos: Vector3, face_pos: Vector3) -> void:
	ally["pos"] = new_pos
	var fdir: Vector3 = face_pos - new_pos
	fdir.y = 0.0
	if fdir.length_squared() > 0.001:
		ally["forward"] = fdir.normalized()

	var actor: R25HD2DSpriteActor = _get_ally_actor(ally)
	if actor != null:
		actor.set_facing_dir(ally["forward"] as Vector3)

	if not _is_live_3d():
		return

	if int(ally.get("slot", -1)) == _leader_slot:
		var pb: CharacterBody3D = _player_ctrl.get("player_body") as CharacterBody3D
		if pb != null and is_instance_valid(pb):
			pb.velocity = Vector3.ZERO
			_set_n3d_pos(pb, new_pos)
			pb.reset_physics_interpolation()
	else:
		var cidx: int = int(ally.get("comp_ctrl_idx", -1))
		var comps: Variant = _player_ctrl.get("companions")
		if comps is Array and cidx >= 0 and cidx < (comps as Array).size():
			var cd: Variant = (comps as Array)[cidx]
			if cd is Dictionary:
				var cb: CharacterBody3D = (cd as Dictionary).get("body", null) as CharacterBody3D
				if cb != null and is_instance_valid(cb):
					cb.velocity = Vector3.ZERO
					_set_n3d_pos(cb, new_pos)
					cb.reset_physics_interpolation()


func _execute_art_for_ally(ally: Dictionary, slot_idx: int, art_id: String, ignore_cd: bool, chain_mult: float) -> Dictionary:
	var hid: String = str(ally.get("hero_id", "aren"))
	var adef: Dictionary = _rpg_state.get_art_effective_data(hid, art_id) if _rpg_state != null else {}
	var tgt_e: Dictionary = _get_locked_enemy()
	var is_cinema_stroke: bool = _chain_attack_active and (chain_mult > 1.01)

	if is_cinema_stroke and not tgt_e.is_empty():
		var epos: Vector3 = tgt_e["pos"] as Vector3
		var efwd_raw: Vector3 = tgt_e.get("forward", Vector3(0.0, 0.0, 1.0)) as Vector3
		var efwd: Vector3 = Vector3(efwd_raw.x, 0.0, efwd_raw.z)
		efwd = efwd.normalized() if efwd.length_squared() > 0.001 else Vector3(0.0, 0.0, 1.0)
		var eright: Vector3 = Vector3(efwd.z, 0.0, -efwd.x).normalized()
		var arc_angles: Array[float] = [-28.0, 34.0, -18.0]
		var ang: float = deg_to_rad(arc_angles[posmod(_chain_step_idx, arc_angles.size())])
		var strike_dir: Vector3 = (efwd * cos(ang) + eright * sin(ang)).normalized()
		var strike_r: float = 2.45 if (hid == "lina" or hid == "mia") else 2.25
		var strike_pos: Vector3 = epos + strike_dir * strike_r
		if _monster_mgr != null and _monster_mgr.has_method("resolve_combat_ground_y"):
			strike_pos.y = float(_monster_mgr.call("resolve_combat_ground_y", strike_pos.x, strike_pos.z, epos.y))
		else:
			strike_pos.y = epos.y
		_move_ally_body_to(ally, strike_pos, epos)
		_cinema_focus_world_pos = strike_pos.lerp(epos, 0.52) + Vector3(0.0, 1.0, 0.0)
		if _player_ctrl != null and _player_ctrl.has_method("enter_cinema_camera"):
			_player_ctrl.call("enter_cinema_camera", strike_pos, epos, _chain_step_idx)

		# Screen-space triangular cinema staging: spread non-striking teammates wide onto
		# left/right lateral wings (>= 3.2m off camera-to-Boss axis) so heroes NEVER stack.
		var cyaw_deg: float = float(_player_ctrl.get("_cinema_target_yaw")) if _player_ctrl != null else 0.0
		var cyr: float = deg_to_rad(cyaw_deg)
		var cam_back: Vector3 = Vector3(sin(cyr), 0.0, cos(cyr)).normalized()
		var cam_right: Vector3 = Vector3(cos(cyr), 0.0, -sin(cyr)).normalized()
		var s_rel_right: float = (strike_pos - epos).dot(cam_right)
		var wing_idx: int = 0
		for other_a: Dictionary in _allies:
			if int(other_a.get("slot", -1)) == int(ally.get("slot", -1)) or not bool(other_a.get("alive", false)):
				continue
			var w_sign: float = -1.0 if (wing_idx % 2 == 0) else 1.0
			if wing_idx == 0 and absf(s_rel_right) > 0.3:
				w_sign = -signf(s_rel_right)
			elif wing_idx == 1 and absf(s_rel_right) > 0.3:
				w_sign = signf(s_rel_right)
			wing_idx += 1
			var lat_m: float = 3.55 if (signf(s_rel_right) == w_sign) else 3.25
			var wing_pos: Vector3 = epos + cam_right * (w_sign * lat_m) - cam_back * 0.35
			if wing_pos.distance_to(strike_pos) < 2.85:
				wing_pos = epos + cam_right * (w_sign * 4.05) - cam_back * 0.65
			if _monster_mgr != null and _monster_mgr.has_method("resolve_combat_ground_y"):
				wing_pos.y = float(_monster_mgr.call("resolve_combat_ground_y", wing_pos.x, wing_pos.z, epos.y))
			else:
				wing_pos.y = epos.y
			_move_ally_body_to(other_a, wing_pos, epos)

	var res: Dictionary = super._execute_art_for_ally(ally, slot_idx, art_id, ignore_cd, chain_mult)
	if not bool(res.get("ok", false)):
		return res

	var act_type: String = _resolve_art_action_type(hid, adef, slot_idx, chain_mult)
	var toward: Vector3 = Vector3(ally.get("forward", Vector3(0.0, 0.0, -1.0)) as Vector3)
	if not tgt_e.is_empty():
		toward = (tgt_e["pos"] as Vector3) - (ally["pos"] as Vector3)
		toward.y = 0.0
		if toward.length_squared() > 0.001:
			toward = toward.normalized()
	var is_heavy: bool = (slot_idx == 4) or (float(adef.get("power_mult", 1.0)) >= 1.60) or (not str(adef.get("combo_apply", "")).is_empty())
	_play_ally_action(ally, act_type, toward, 0.58 if is_cinema_stroke else (0.48 if is_heavy else 0.40))

	var kind: String = str(adef.get("kind", "attack"))
	var elem: String = str(adef.get("element", "phys"))
	var aoe_r: float = float(adef.get("aoe_radius_m", 0.0))
	var elem_col: Color = _element_color(elem)
	if is_cinema_stroke:
		var burst_pos: Vector3 = (tgt_e["pos"] as Vector3) + Vector3(0.0, _get_enemy_visual_h(tgt_e) * 0.45, 0.0) if not tgt_e.is_empty() else (ally["pos"] as Vector3) + Vector3(0.0, 0.9, 0.0)
		if kind != "heal" and kind != "buff" and not tgt_e.is_empty() and _vfx != null and _vfx.has_method("spawn_ground_scorch"):
			_vfx.call("spawn_ground_scorch", tgt_e["pos"] as Vector3, clampf(maxf(aoe_r, 2.0), 1.6, 3.8), elem_col, 4.8)
		if _vfx != null and _vfx.has_method("spawn_cinema_burst"):
			_vfx.call("spawn_cinema_burst", burst_pos, elem_col, minf(chain_mult * 0.72, 1.85))
		_impact_flash = maxf(_impact_flash, 0.85)
		_trigger_r36_hit_stop(R36_HITSTOP_CRIT_SEC, 0.14)
		cinema_cutin_triggered.emit(hid, str(res.get("art_name_zh", art_id)), _chain_step_idx + 1, chain_mult, _element_hex(elem))
	elif not tgt_e.is_empty() and kind != "heal" and kind != "buff":
		var epos_now: Vector3 = tgt_e["pos"] as Vector3
		if (aoe_r >= 2.0 or elem == "flame" or elem == "earth") and _vfx != null and _vfx.has_method("spawn_ground_scorch"):
			_vfx.call("spawn_ground_scorch", epos_now, clampf(maxf(aoe_r, 2.0), 1.6, 3.8), elem_col, 4.8)
		if is_heavy and int(ally.get("slot", -1)) == _leader_slot:
			_impact_flash = maxf(_impact_flash, 0.42)
			_trigger_r36_hit_stop(R36_HITSTOP_HEAVY_SEC, 0.22)

	return res


func _apply_attack_to_enemy(ally: Dictionary, enemy: Dictionary, art_def: Dictionary, is_wind_cancel: bool, chain_mult: float) -> Dictionary:
	var eh: float = _get_enemy_visual_h(enemy)
	var epos_pre: Vector3 = enemy.get("pos", Vector3.ZERO) as Vector3
	var is_chain_hit: bool = _chain_attack_active and (chain_mult > 1.01)
	_override_dmg_callout_pos = true
	_dmg_callout_pos_override = epos_pre + Vector3(0.0, eh * (0.54 if is_chain_hit else 0.58), 0.0)
	_dmg_callout_promote_chain = is_chain_hit

	var res: Dictionary = super._apply_attack_to_enemy(ally, enemy, art_def, is_wind_cancel, chain_mult)

	_override_dmg_callout_pos = false
	_dmg_callout_promote_chain = false

	var dmg: int = int(res.get("damage", 0))
	if dmg <= 0:
		return res

	var elem: String = str(art_def.get("element", "phys"))
	var flash_col: Color = _element_color(elem).lerp(Color(1.0, 0.94, 0.78), 0.65)
	_trigger_enemy_hit_flash(enemy, flash_col, 0.18)

	var apos: Vector3 = ally.get("pos", Vector3.ZERO) as Vector3
	var recoil_dir: Vector3 = epos_pre - apos
	recoil_dir.y = 0.0
	recoil_dir = recoil_dir.normalized() if recoil_dir.length_squared() > 0.001 else Vector3(0.0, 0.0, -1.0)

	var in_tel: bool = bool(enemy.get("telegraph_active", false))
	var in_guard: bool = bool(enemy.get("guard_stance_active", false))
	if bool(enemy.get("alive", false)) and not in_tel and not in_guard:
		_play_enemy_action(enemy, "hit_recoil", recoil_dir, 0.28)
		if str(enemy.get("combo_stage", "")) != "topple":
			var kb_m: float = 0.06 if bool(enemy.get("is_unique", false)) else 0.13
			var next_p: Vector3 = epos_pre + recoil_dir * kb_m
			if _monster_mgr != null and _monster_mgr.has_method("resolve_combat_ground_y"):
				next_p.y = float(_monster_mgr.call("resolve_combat_ground_y", next_p.x, next_p.z, epos_pre.y))
			else:
				next_p.y = epos_pre.y
			enemy["pos"] = next_p

	var is_crit: bool = bool(res.get("crit", false))
	var combo_s: String = str(res.get("combo", ""))
	if is_crit or not combo_s.is_empty():
		_impact_flash = maxf(_impact_flash, 0.55)
		if int(ally.get("slot", -1)) == _leader_slot and not _chain_attack_active:
			_trigger_r36_hit_stop(R36_HITSTOP_CRIT_SEC, 0.16)
	elif is_wind_cancel:
		_impact_flash = maxf(_impact_flash, 0.38)
		if int(ally.get("slot", -1)) == _leader_slot and not _chain_attack_active:
			_trigger_r36_hit_stop(R36_HITSTOP_HEAVY_SEC, 0.22)

	return res


func _emit_callout(world_pos: Vector3, text: String, kind: String, color_hex: String) -> void:
	var use_pos: Vector3 = world_pos
	var use_kind: String = kind
	if _override_dmg_callout_pos and (kind == "damage" or kind == "crit"):
		use_pos = _dmg_callout_pos_override
		if _dmg_callout_promote_chain:
			use_kind = "chain"
	super._emit_callout(use_pos, text, use_kind, color_hex)


func _trigger_r36_hit_stop(duration_real_sec: float, scale_val: float) -> void:
	_start_hit_stop(duration_real_sec, scale_val)


func trigger_dodge() -> Dictionary:
	var res: Dictionary = super.trigger_dodge()
	if bool(res.get("ok", false)) and _leader_slot >= 0 and _leader_slot < _allies.size():
		var leader: Dictionary = _allies[_leader_slot]
		var dir: Vector3 = _dodge_vel.normalized() if _dodge_vel.length_squared() > 0.001 else (leader.get("forward", Vector3(0.0, 0.0, -1.0)) as Vector3)
		_play_ally_action(leader, "dodge", dir, 0.34)
	return res


func trigger_guard() -> Dictionary:
	var res: Dictionary = super.trigger_guard()
	if bool(res.get("ok", false)) and _leader_slot >= 0 and _leader_slot < _allies.size():
		var leader: Dictionary = _allies[_leader_slot]
		var lfwd: Vector3 = leader.get("forward", Vector3(0.0, 0.0, -1.0)) as Vector3
		_play_ally_action(leader, "guard", lfwd, 0.54)
	return res


func _execute_perfect_parry(enemy: Dictionary, leader: Dictionary) -> void:
	super._execute_perfect_parry(enemy, leader)
	var lpos: Vector3 = leader.get("pos", Vector3.ZERO) as Vector3
	var epos: Vector3 = enemy.get("pos", Vector3.ZERO) as Vector3
	var lfwd: Vector3 = epos - lpos
	lfwd.y = 0.0
	lfwd = lfwd.normalized() if lfwd.length_squared() > 0.001 else Vector3(0.0, 0.0, -1.0)
	_play_ally_action(leader, "parry", lfwd, 0.46)
	_trigger_enemy_hit_flash(enemy, Color(1.0, 0.90, 0.42), 0.24)
	_play_enemy_action(enemy, "hit_recoil", lfwd, 0.38)
	_set_enemy_charge_aura(enemy, false)
	_impact_flash = maxf(_impact_flash, 0.78)
	_trigger_r36_hit_stop(R36_HITSTOP_CRIT_SEC, 0.14)


func _execute_perfect_evasion(enemy: Dictionary, leader: Dictionary) -> void:
	super._execute_perfect_evasion(enemy, leader)
	var lpos: Vector3 = leader.get("pos", Vector3.ZERO) as Vector3
	var epos: Vector3 = enemy.get("pos", Vector3.ZERO) as Vector3
	var dir: Vector3 = _dodge_vel.normalized() if _dodge_vel.length_squared() > 0.001 else (lpos - epos).normalized()
	_play_ally_action(leader, "dodge", dir, 0.42)
	_impact_flash = maxf(_impact_flash, 0.55)


func _step_enemies(dt: float) -> void:
	super._step_enemies(dt)
	for e_rec: Dictionary in _enemies:
		if not bool(e_rec.get("alive", false)):
			if bool(e_rec.get("_prev_tel_active", false)) or bool(e_rec.get("_prev_guard_stance", false)):
				_set_enemy_charge_aura(e_rec, false)
				e_rec["_prev_tel_active"] = false
				e_rec["_prev_guard_stance"] = false
			continue

		var tel_now: bool = bool(e_rec.get("telegraph_active", false))
		var nw_now: bool = bool(e_rec.get("normal_windup_active", false))
		var gs_now: bool = bool(e_rec.get("guard_stance_active", false))
		var tel_prev: bool = bool(e_rec.get("_prev_tel_active", false))
		var nw_prev: bool = bool(e_rec.get("_prev_nw_active", false))
		var gs_prev: bool = bool(e_rec.get("_prev_guard_stance", false))
		var efwd: Vector3 = e_rec.get("forward", Vector3(0.0, 0.0, 1.0)) as Vector3

		if tel_now and not tel_prev:
			var cast_s: float = maxf(0.4, float(e_rec.get("telegraph_cast_sec", 1.9)))
			_play_enemy_action(e_rec, "charge", efwd, cast_s)
			var aura_col: Color = Color(0.32, 0.96, 1.0) if bool(e_rec.get("is_unique", false)) else Color(1.0, 0.45, 0.22)
			_set_enemy_charge_aura(e_rec, true, aura_col, 1.15)
		elif tel_now:
			var pulse_i: float = 0.95 + 0.55 * sin(_combat_time_sec * 10.5)
			var aura_col_p: Color = Color(0.32, 0.96, 1.0) if bool(e_rec.get("is_unique", false)) else Color(1.0, 0.45, 0.22)
			_set_enemy_charge_aura(e_rec, true, aura_col_p, pulse_i)
		elif gs_now and not gs_prev:
			_play_enemy_action(e_rec, "guard", efwd, 0.55)
			_set_enemy_charge_aura(e_rec, true, Color(0.96, 0.78, 0.34), 0.78)
		elif nw_now and not nw_prev:
			var nw_dur: float = maxf(0.25, float(e_rec.get("normal_windup_duration", NORMAL_WINDUP_SEC)))
			_play_enemy_action(e_rec, "charge", efwd, nw_dur)
			_set_enemy_charge_aura(e_rec, true, Color(1.0, 0.62, 0.26), 0.58)
		elif not tel_now and not gs_now and not nw_now and (tel_prev or gs_prev or nw_prev):
			_set_enemy_charge_aura(e_rec, false)

		e_rec["_prev_tel_active"] = tel_now
		e_rec["_prev_nw_active"] = nw_now
		e_rec["_prev_guard_stance"] = gs_now


func _execute_enemy_normal_hit(enemy: Dictionary, ally: Dictionary) -> void:
	var epos: Vector3 = enemy.get("pos", Vector3.ZERO) as Vector3
	var apos: Vector3 = ally.get("pos", Vector3.ZERO) as Vector3
	var atk_dir: Vector3 = apos - epos
	atk_dir.y = 0.0
	atk_dir = atk_dir.normalized() if atk_dir.length_squared() > 0.001 else Vector3(0.0, 0.0, 1.0)
	_play_enemy_action(enemy, "slash", atk_dir, 0.38)
	_set_enemy_charge_aura(enemy, false)
	super._execute_enemy_normal_hit(enemy, ally)


func _execute_enemy_telegraph_impact(enemy: Dictionary) -> void:
	var epos: Vector3 = enemy.get("pos", Vector3.ZERO) as Vector3
	var efwd: Vector3 = enemy.get("forward", Vector3(0.0, 0.0, 1.0)) as Vector3
	var radius: float = float(enemy.get("telegraph_radius", 3.8))
	_play_enemy_action(enemy, "heavy_slash", efwd, 0.48)
	_set_enemy_charge_aura(enemy, false)
	if _vfx != null and _vfx.has_method("spawn_ground_scorch"):
		_vfx.call("spawn_ground_scorch", epos, clampf(radius * 0.65, 1.8, 3.6), Color(1.0, 0.32, 0.16), 4.2)
	_impact_flash = maxf(_impact_flash, 0.52)
	super._execute_enemy_telegraph_impact(enemy)


func _apply_damage_to_ally(ally: Dictionary, dmg: int, is_leader: bool) -> void:
	super._apply_damage_to_ally(ally, dmg, is_leader)
	if dmg > 0:
		_trigger_ally_hit_flash(ally, Color(1.0, 0.42, 0.38), 0.16)
		var tgt_e: Dictionary = _get_locked_enemy()
		var recoil_dir: Vector3 = Vector3(0.0, 0.0, 1.0)
		if not tgt_e.is_empty():
			recoil_dir = (ally["pos"] as Vector3) - (tgt_e["pos"] as Vector3)
			recoil_dir.y = 0.0
			recoil_dir = recoil_dir.normalized() if recoil_dir.length_squared() > 0.001 else Vector3(0.0, 0.0, 1.0)
		_play_ally_action(ally, "hit_recoil", recoil_dir, 0.26)


func trigger_concert_chain_attack() -> Dictionary:
	var res: Dictionary = super.trigger_concert_chain_attack()
	if not bool(res.get("ok", false)):
		return res

	_was_cinema_active = true
	if _vfx != null and _vfx.has_method("set_cinema_clean_ground"):
		_vfx.call("set_cinema_clean_ground", true)
	if _monster_mgr != null and _monster_mgr.has_method("set_cinema_badge_fade"):
		_monster_mgr.call("set_cinema_badge_fade", true)

	var tgt_e: Dictionary = _get_locked_enemy()
	if not _chain_order.is_empty() and not tgt_e.is_empty():
		var first_ally: Dictionary = _allies[_chain_order[0]]
		var a_pos: Vector3 = first_ally["pos"] as Vector3
		var e_pos: Vector3 = tgt_e["pos"] as Vector3
		_cinema_focus_world_pos = a_pos.lerp(e_pos, 0.52) + Vector3(0.0, 1.0, 0.0)
		if _player_ctrl != null and _player_ctrl.has_method("enter_cinema_camera"):
			_player_ctrl.call("enter_cinema_camera", a_pos, e_pos, 0)
	cinema_state_changed.emit(true, _cinema_focus_world_pos)
	return res


func select_chain_attack_art(art_slot_idx: int) -> Dictionary:
	var res: Dictionary = super.select_chain_attack_art(art_slot_idx)
	if not bool(res.get("ok", false)):
		return res

	if bool(res.get("finished", false)):
		if int(res.get("finale_damage", 0)) > 0 and _vfx != null and _vfx.has_method("spawn_cinema_burst"):
			_vfx.call("spawn_cinema_burst", _encounter_anchor + Vector3(0.0, 0.9, 0.0), Color(1.0, 0.88, 0.42), 1.18)
		_end_r36_cinema_state()
	elif _vfx != null and _vfx.has_method("set_cinema_clean_ground"):
		_vfx.call("set_cinema_clean_ground", true)
	return res


func _end_r36_cinema_state() -> void:
	if _vfx != null and _vfx.has_method("set_cinema_clean_ground"):
		_vfx.call("set_cinema_clean_ground", false)
	if _monster_mgr != null and _monster_mgr.has_method("set_cinema_badge_fade"):
		_monster_mgr.call("set_cinema_badge_fade", false)
	if _player_ctrl != null and _player_ctrl.has_method("exit_cinema_camera"):
		_player_ctrl.call("exit_cinema_camera")
	if _was_cinema_active:
		_was_cinema_active = false
		cinema_state_changed.emit(false, Vector3.ZERO)


func _update_vfx_rings() -> void:
	if _vfx != null and _vfx.has_method("set_cinema_clean_ground"):
		_vfx.call("set_cinema_clean_ground", _chain_attack_active)
	if _chain_attack_active:
		return
	super._update_vfx_rings()


func _teardown_combat() -> void:
	for e_rec: Dictionary in _enemies:
		_set_enemy_charge_aura(e_rec, false)
	_end_r36_cinema_state()
	_impact_flash = 0.0
	_override_dmg_callout_pos = false
	_dmg_callout_promote_chain = false
	super._teardown_combat()


func get_atmosphere_targets() -> Dictionary:
	return {
		"combat_t": 1.0 if _in_combat else 0.0,
		"cinema_t": 1.0 if _chain_attack_active else 0.0,
		"focus_world_pos": _cinema_focus_world_pos,
		"impact_flash": _impact_flash,
	}
