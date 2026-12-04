extends RefCounted

## Helper for CombatEngine: ally formation spacing, timers, auto-attack,
## companion AI, art execution, damage/combo/windburst math, parry/dodge/guard,
## chain attack finale, quick items & tactical HUD sub-builders.

var _e: Node = null


func _init(engine: Node) -> void:
	_e = engine


# ============================================================================
# Hero Regen Cache & Formation Positioning
# ============================================================================

func invalidate_regen_cache_on_state(section: String) -> void:
	if section != "stats":
		_e._hero_regen_cache.clear()


func ensure_regen_cache_signal() -> void:
	if _e._rpg_state == null or not is_instance_valid(_e._rpg_state):
		return
	if _e._regen_cache_rpg_ref != _e._rpg_state:
		_e._regen_cache_rpg_ref = _e._rpg_state
		_e._hero_regen_cache.clear()
		if _e._rpg_state.has_signal("state_changed") and not _e._rpg_state.is_connected("state_changed", Callable(_e, "_invalidate_regen_cache_on_state")):
			_e._rpg_state.connect("state_changed", Callable(_e, "_invalidate_regen_cache_on_state"))


func get_cached_hero_regen(hid: String) -> float:
	ensure_regen_cache_signal()
	if _e._hero_regen_cache.has(hid):
		return float(_e._hero_regen_cache[hid])
	var regen_ps: float = 0.0
	if _e._rpg_state != null:
		var st: Dictionary = _e._rpg_state.get_hero_stats(hid)
		var fx: Dictionary = _e._extract_combat_effects(st)
		regen_ps = _e._effect_val(fx, ["regen_per_sec", "hp_regen"], 0.0)
	_e._hero_regen_cache[hid] = regen_ps
	return regen_ps


func _soften_melee_slash_color(col: Color) -> Color:
	return Color(col.r * 0.72, col.g * 0.72, col.b * 0.72, 0.72)


func compute_companion_desired_pos(ally: Dictionary, tgt_e: Dictionary) -> Vector3:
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
	var hid: String = str(ally.get("hero_id", "")).to_lower()
	var my_slot: int = int(ally.get("slot", 0))
	var slot_sign: float = -1.0 if (my_slot % 2 == 0) else 1.0

	var desired: Vector3 = epos + efwd * 2.65
	var r_min: float = 2.30
	var r_max: float = 3.00
	match role:
		"defender":
			var d_ang: float = deg_to_rad(-42.0)
			var d_dir: Vector3 = (efwd * cos(d_ang) + eright * sin(d_ang)).normalized()
			desired = epos + d_dir * 2.45
			r_min = 2.15
			r_max = 2.80
		"healer":
			var cam_ref_f: Vector3 = efwd
			var cam_ref_r: Vector3 = eright
			if _e._is_live_3d() and _e._player_ctrl != null and _e._player_ctrl.has_method("get_camera_forward_xz"):
				var cf: Vector3 = _e._player_ctrl.call("get_camera_forward_xz") as Vector3
				cf.y = 0.0
				if cf.length_squared() > 0.001:
					# Point ref_f toward the camera so Lina stays camera-side left-front, never behind the Boss.
					cam_ref_f = (-cf).normalized()
					cam_ref_r = Vector3(cam_ref_f.z, 0.0, -cam_ref_f.x).normalized()
			var h_ang: float = deg_to_rad(-58.0)
			var h_dir: Vector3 = (cam_ref_f * cos(h_ang) + cam_ref_r * sin(h_ang)).normalized()
			desired = epos + h_dir * 3.75
			r_min = 3.25
			r_max = 4.15
		"support":
			var s_ang: float = deg_to_rad(48.0)
			var s_dir: Vector3 = (efwd * cos(s_ang) + eright * sin(s_ang)).normalized()
			desired = epos + s_dir * 4.30
			r_min = 4.00
			r_max = 4.85
		_:
			var m_ang: float = deg_to_rad(36.0) if (hid == "aren" or my_slot == 0) else deg_to_rad(58.0) * slot_sign
			var m_dir: Vector3 = (efwd * cos(m_ang) + eright * sin(m_ang)).normalized()
			desired = epos + m_dir * 2.95
			r_min = 2.55
			r_max = 3.25

	var min_sep: float = maxf(_e.MIN_ALLY_SEP_M, 1.95)
	for _pass_i: int in range(6):
		var pushed: bool = false
		for oa: Dictionary in _e._allies:
			if int(oa.get("slot", -1)) == my_slot or not bool(oa.get("alive", false)):
				continue
			var opos: Vector3 = oa["pos"] as Vector3
			var dx: float = desired.x - opos.x
			var dz: float = desired.z - opos.z
			var d_xz: float = sqrt(dx * dx + dz * dz)
			if d_xz < min_sep:
				var d_vec: Vector2 = Vector2(desired.x - epos.x, desired.z - epos.z)
				var o_vec: Vector2 = Vector2(opos.x - epos.x, opos.z - epos.z)
				var cur_r: float = clampf(d_vec.length(), r_min, r_max)
				var d_ang2: float = atan2(d_vec.x, d_vec.y)
				var o_ang: float = atan2(o_vec.x, o_vec.y)
				var diff: float = wrapf(d_ang2 - o_ang, -PI, PI)
				var rot_sign: float = 1.0 if (diff > 0.02 or (absf(diff) <= 0.02 and slot_sign >= 0.0)) else -1.0
				var req_ang: float = 2.0 * asin(clampf((min_sep + 0.16) / (2.0 * maxf(cur_r, 1.4)), 0.0, 0.96))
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


func move_ally_body_to(ally: Dictionary, new_pos: Vector3, face_pos: Vector3) -> void:
	ally["pos"] = new_pos
	var fdir: Vector3 = face_pos - new_pos
	fdir.y = 0.0
	if fdir.length_squared() > 0.001:
		ally["forward"] = fdir.normalized()

	var actor: BattleSpriteActor = _e._enemies_helper.get_ally_actor(ally)
	if actor != null:
		actor.set_facing_dir(ally["forward"] as Vector3)

	if not _e._is_live_3d():
		return

	if int(ally.get("slot", -1)) == _e._leader_slot:
		var pb: CharacterBody3D = _e._player_ctrl.get("player_body") as CharacterBody3D
		if pb != null and is_instance_valid(pb):
			pb.velocity = Vector3.ZERO
			_e._set_n3d_pos(pb, new_pos)
			pb.reset_physics_interpolation()
	else:
		var cidx: int = int(ally.get("comp_ctrl_idx", -1))
		var comps: Variant = _e._player_ctrl.get("companions")
		if comps is Array and cidx >= 0 and cidx < (comps as Array).size():
			var cd: Variant = (comps as Array)[cidx]
			if cd is Dictionary:
				var cb: CharacterBody3D = (cd as Dictionary).get("body", null) as CharacterBody3D
				if cb != null and is_instance_valid(cb):
					cb.velocity = Vector3.ZERO
					_e._set_n3d_pos(cb, new_pos)
					cb.reset_physics_interpolation()


# ============================================================================
# Ally Timers, Auto-Attack & Companion AI
# ============================================================================

func step_ally_timers(ally: Dictionary, dt: float) -> void:
	ally["wind_cancel_timer"] = maxf(0.0, float(ally["wind_cancel_timer"]) - dt)
	ally["invuln_timer"] = maxf(0.0, float(ally["invuln_timer"]) - dt)
	ally["ai_art_cooldown"] = maxf(0.0, float(ally["ai_art_cooldown"]) - dt)
	ally["action_lock_timer"] = maxf(0.0, float(ally.get("action_lock_timer", 0.0)) - dt)
	ally["guard_cd"] = maxf(0.0, float(ally.get("guard_cd", 0.0)) - dt)
	ally["guard_timer"] = maxf(0.0, float(ally.get("guard_timer", 0.0)) - dt)
	ally["parry_timer"] = maxf(0.0, float(ally.get("parry_timer", 0.0)) - dt)
	ally["hit_flash_timer"] = maxf(0.0, float(ally["hit_flash_timer"]) - dt)

	if bool(ally["alive"]) and _e._rpg_state != null:
		var regen_ps: float = get_cached_hero_regen(str(ally["hero_id"]))
		if regen_ps > 0.0:
			var acc: float = float(ally.get("regen_acc", 0.0)) + regen_ps * dt
			if acc >= 1.0:
				var whole: int = int(floor(acc))
				ally["regen_acc"] = acc - float(whole)
				var new_hp: int = mini(int(ally["max_hp"]), int(ally["hp"]) + whole)
				if new_hp != int(ally["hp"]):
					ally["hp"] = new_hp
					_e._rpg_state.set_hero_hp(str(ally["hero_id"]), new_hp)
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

	var taunt_rem: float = maxf(0.0, float(ally.get("taunt_lock_timer", 0.0)) - dt)
	ally["taunt_lock_timer"] = taunt_rem
	ally["last_art_timer"] = maxf(0.0, float(ally.get("last_art_timer", 0.0)) - dt)

	if not bool(ally.get("alive", false)):
		ally["aggro_decaying"] = false
		ally["taunt_lock_timer"] = 0.0
		return

	var last_gain: float = float(ally.get("last_aggro_gain_time", 0.0))
	var idle_sec: float = maxf(0.0, _e._combat_time_sec - last_gain)
	var decay_rate: float = _e.R38_AGGRO_BASE_DECAY
	var is_decaying: bool = false

	if idle_sec >= _e.R38_AGGRO_IDLE_SEC:
		decay_rate = _e.R38_AGGRO_IDLE_DECAY
		is_decaying = true

	var tgt_e: Dictionary = _e._get_locked_enemy()
	if not tgt_e.is_empty():
		var apos: Vector3 = ally.get("pos", Vector3.ZERO) as Vector3
		var epos: Vector3 = tgt_e.get("pos", Vector3.ZERO) as Vector3
		var d_xz: float = Vector2(apos.x - epos.x, apos.z - epos.z).length()
		if d_xz > _e.R38_AGGRO_FAR_DIST_M:
			decay_rate += _e.R38_AGGRO_FAR_DECAY_ADD
			is_decaying = true

	if taunt_rem > 0.0:
		decay_rate *= _e.R38_TAUNT_DECAY_MULT
		is_decaying = false

	ally["aggro_decaying"] = is_decaying
	ally["aggro"] = maxf(_e.R38_AGGRO_FLOOR, float(ally.get("aggro", _e.R38_AGGRO_FLOOR)) * exp(-decay_rate * dt))


func step_ally_auto_attack(ally: Dictionary, dt: float) -> void:
	var tgt_e: Dictionary = _e._get_locked_enemy()
	if tgt_e.is_empty():
		return

	var role: String = str(ally["role"])
	var max_range: float = 6.2 if (role == "healer" or role == "support") else 3.25
	var pos_a: Vector3 = ally["pos"] as Vector3
	var pos_e: Vector3 = tgt_e["pos"] as Vector3
	var dist: float = Vector2(pos_a.x - pos_e.x, pos_a.z - pos_e.z).length()
	if dist > max_range:
		return

	var timer: float = float(ally["auto_timer"]) - dt
	if timer > 0.0:
		ally["auto_timer"] = timer
		return

	var hid: String = str(ally["hero_id"])
	var stats: Dictionary = _e._rpg_state.get_hero_stats(hid)
	var agi: float = float(stats.get("agi", 12))
	var base_int: float = 2.05 if role == "defender" else (2.15 if role == "healer" else 1.78)
	ally["auto_timer"] = clampf(base_int - agi * 0.008, 1.25, 2.35)

	var step_idx: int = int(ally["auto_step"])
	ally["auto_step"] = (step_idx + 1) % 3
	var cycle_mult: float = 1.0 if step_idx == 0 else (1.15 if step_idx == 1 else 1.40)

	_e._trigger_ally_speech_bounce(ally)
	if _e._vfx != null:
		var auto_col: Color = _e._element_color("wind" if role == "support" else "holy") if (role == "healer" or role == "support") else _e._element_color("phys")
		if role == "healer" or role == "support":
			if _e._vfx.has_method("spawn_pierce_lance"):
				_e._vfx.call("spawn_pierce_lance", pos_a, pos_e, auto_col, 0.72)
		elif _e._vfx.has_method("spawn_slash_arc"):
			_e._vfx.call("spawn_slash_arc", pos_a, pos_e, _soften_melee_slash_color(auto_col), 100.0, 1.95, step_idx == 2)
		if step_idx == 2 and _e._vfx.has_method("spawn_caster_target_arc"):
			_e._vfx.call("spawn_caster_target_arc", pos_a, pos_e, auto_col, 0.42)

	_e._in_auto_attack_context = true
	_e._auto_attack_step_idx = step_idx
	var cfg: Dictionary = _e._get_combat_cfg()
	var hit_res: Dictionary = apply_attack_to_enemy(ally, tgt_e, {
		"power_mult": 0.78 * cycle_mult,
		"element": "phys",
		"positional": "any",
		"positional_bonus_mult": 1.0,
		"aggro_mult": 1.0,
	}, false, 1.0)
	_e._in_auto_attack_context = false

	var concert_gain: float = 6.0 if step_idx == 0 else (7.0 if step_idx == 1 else 10.0)
	_e._add_concert_gauge(ally, concert_gain)
	ally["talent_charge"] = clampf(float(ally["talent_charge"]) + (18.0 if step_idx < 2 else 30.0), 0.0, 100.0)

	if int(ally["slot"]) == _e._leader_slot:
		ally["wind_cancel_timer"] = float(cfg.get("wind_cancel_window_sec", 0.55))
		if bool(hit_res.get("crit", false)) and _e._player_ctrl != null and _e._player_ctrl.has_method("add_combat_trauma"):
			_e._player_ctrl.call("add_combat_trauma", 0.14)

	var toward_dir: Vector3 = (tgt_e["pos"] as Vector3) - (ally["pos"] as Vector3)
	toward_dir.y = 0.0
	var act_type: String = "slash"
	if hid == "lina" or role == "healer":
		act_type = "cast"
	elif hid == "mia" or role == "support":
		act_type = "shoot"
	elif step_idx == 2 or hid == "baron":
		act_type = "heavy_slash"
	_e._enemies_helper.play_ally_action(ally, act_type, toward_dir.normalized(), 0.40)

	if hid == "lina" or role == "healer":
		_e._play_audio_event("swing_staff", 0.06, -3.0)
	elif step_idx == 2 or hid == "baron":
		_e._play_audio_event("swing_heavy", 0.06, -2.5)
	else:
		_e._play_audio_event("swing_light", 0.06, -3.5)


func step_companion_ai(_dt: float) -> void:
	var tgt_e: Dictionary = _e._get_locked_enemy()
	if tgt_e.is_empty():
		return

	var tgt_tel_active: bool = bool(tgt_e.get("telegraph_active", false))
	var tgt_tel_prog: float = (float(tgt_e.get("telegraph_elapsed", 0.0)) / maxf(0.1, float(tgt_e.get("telegraph_cast_sec", 1.9)))) if tgt_tel_active else 0.0
	var tgt_tel_soon: bool = float(tgt_e.get("telegraph_timer", 9.0)) <= 2.2
	var tgt_guard_stance: bool = bool(tgt_e.get("guard_stance_active", false))

	for ally: Dictionary in _e._allies:
		var slot: int = int(ally["slot"])
		if slot == _e._leader_slot or not bool(ally["alive"]):
			continue
		if float(ally["ai_art_cooldown"]) > 0.0:
			continue

		var hid: String = str(ally["hero_id"])
		var role: String = str(ally["role"])
		var arts_state: Dictionary = _e._rpg_state.get_hero_arts_state(hid)
		var active_slots: Array = arts_state.get("active_slots", []) as Array
		var cds: Array = ally["art_cds"] as Array

		var lowest_ratio: float = 1.0
		for a_check: Dictionary in _e._allies:
			if bool(a_check["alive"]):
				var r: float = float(a_check["hp"]) / float(maxi(1, int(a_check["max_hp"])))
				if r < lowest_ratio:
					lowest_ratio = r

		var chosen_slot: int = -1
		var combo_now: String = str(tgt_e.get("combo_stage", ""))
		var prime_now: String = str(tgt_e.get("element_prime", ""))

		if tgt_guard_stance:
			chosen_slot = find_ready_art_slot(hid, active_slots, cds, "", "break")
		if chosen_slot < 0 and tgt_tel_active and tgt_tel_prog >= 0.78:
			chosen_slot = find_ready_art_slot(hid, active_slots, cds, "", "break")
			if chosen_slot < 0:
				chosen_slot = find_ready_art_slot(hid, active_slots, cds, "", "topple")

		if chosen_slot < 0:
			if role == "healer":
				if lowest_ratio < 0.72:
					chosen_slot = find_ready_art_slot(hid, active_slots, cds, "heal", "")
				if chosen_slot < 0 and prime_now == "wind":
					chosen_slot = find_ready_art_slot_by_element(hid, active_slots, cds, "holy")
				if chosen_slot < 0:
					chosen_slot = find_ready_art_slot(hid, active_slots, cds, "buff", "")
				if chosen_slot < 0:
					chosen_slot = find_ready_art_slot(hid, active_slots, cds, "attack", "")
			elif role == "defender":
				if int(tgt_e.get("aggro_target_slot", -1)) != slot:
					chosen_slot = find_ready_art_slot(hid, active_slots, cds, "taunt", "")
				if chosen_slot < 0 and combo_now == "break":
					chosen_slot = find_ready_art_slot(hid, active_slots, cds, "", "topple")
				if chosen_slot < 0:
					chosen_slot = find_ready_art_slot(hid, active_slots, cds, "buff", "")
				if chosen_slot < 0:
					chosen_slot = find_ready_art_slot(hid, active_slots, cds, "attack", "")
			elif role == "support":
				if combo_now == "topple":
					chosen_slot = find_ready_art_slot(hid, active_slots, cds, "", "gale_shatter")
				if chosen_slot < 0 and combo_now.is_empty() and not tgt_tel_soon:
					chosen_slot = find_ready_art_slot(hid, active_slots, cds, "", "break")
				if chosen_slot < 0:
					chosen_slot = find_ready_art_slot(hid, active_slots, cds, "buff", "")
				if chosen_slot < 0:
					chosen_slot = find_ready_art_slot(hid, active_slots, cds, "attack", "")
			else:
				if combo_now.is_empty() and not tgt_tel_soon:
					chosen_slot = find_ready_art_slot(hid, active_slots, cds, "", "break")
				if chosen_slot < 0:
					chosen_slot = find_ready_art_slot(hid, active_slots, cds, "attack", "")

		if chosen_slot >= 0 and chosen_slot < active_slots.size():
			var art_id: String = str(active_slots[chosen_slot])
			execute_art_for_ally(ally, chosen_slot, art_id, false, 1.0)
			ally["ai_art_cooldown"] = 3.8 + 0.35 * float(slot)


func find_ready_art_slot(hid: String, active_slots: Array, cds: Array, want_kind: String, want_combo: String) -> int:
	for idx: int in range(mini(4, active_slots.size())):
		if idx < cds.size() and float(cds[idx]) > 0.0:
			continue
		var aid: String = str(active_slots[idx])
		if aid.is_empty():
			continue
		var adef: Dictionary = _e._rpg_state.get_art_effective_data(hid, aid)
		if adef.is_empty():
			continue
		var c_apply: String = str(adef.get("combo_apply", ""))
		if not want_combo.is_empty():
			if c_apply == want_combo:
				return idx
		elif not want_kind.is_empty() and str(adef.get("kind", "")) == want_kind:
			if want_kind == "attack" and not c_apply.is_empty():
				continue
			return idx
	return -1


func find_ready_art_slot_by_element(hid: String, active_slots: Array, cds: Array, want_elem: String) -> int:
	for idx: int in range(mini(4, active_slots.size())):
		if idx < cds.size() and float(cds[idx]) > 0.0:
			continue
		var aid: String = str(active_slots[idx])
		if aid.is_empty():
			continue
		var adef: Dictionary = _e._rpg_state.get_art_effective_data(hid, aid)
		if str(adef.get("element", "")) == want_elem and str(adef.get("kind", "")) == "attack":
			return idx
	return -1


# ============================================================================
# Art Execution, VFX Dispatch, Damage, Combos & Windbursts
# ============================================================================

func dispatch_art_vfx(ally: Dictionary, slot_idx: int, adef: Dictionary, tgt_e: Dictionary) -> void:
	if _e._vfx == null:
		return
	var hid: String = str(ally.get("hero_id", ""))
	var art_id: String = str(adef.get("id", ""))
	var kind: String = str(adef.get("kind", "attack"))
	var elem: String = str(adef.get("element", "phys"))
	var elem_col: Color = _e._element_color(elem)
	var style: String = elem if (elem in ["wind", "flame", "earth", "holy"]) else "wind"
	var aoe_r: float = float(adef.get("aoe_radius_m", 0.0))
	var range_m: float = float(adef.get("range_m", 2.8))
	var is_heavy: bool = (slot_idx == 4) or (float(adef.get("power_mult", 1.0)) >= 1.75) or (not str(adef.get("combo_apply", "")).is_empty())
	var caster_pos: Vector3 = ally["pos"] as Vector3

	if kind == "heal":
		if _e._vfx.has_method("spawn_caster_target_arc"):
			for a_tgt: Dictionary in _e._allies:
				if bool(a_tgt["alive"]):
					var tpos_h: Vector3 = a_tgt["pos"] as Vector3
					if tpos_h.distance_squared_to(caster_pos) > 0.04 or a_tgt == ally:
						_e._vfx.call("spawn_caster_target_arc", caster_pos, tpos_h, elem_col, 0.62)
		if (slot_idx == 4 or aoe_r >= 6.0) and _e._vfx.has_method("spawn_aoe_nova"):
			_e._vfx.call("spawn_aoe_nova", caster_pos, clampf(aoe_r * 0.55, 2.4, 4.2), elem_col, "holy" if elem == "holy" else "wind")
		return

	if kind == "buff":
		if _e._vfx.has_method("spawn_caster_target_arc"):
			for a_tgt: Dictionary in _e._allies:
				if bool(a_tgt["alive"]):
					_e._vfx.call("spawn_caster_target_arc", caster_pos, a_tgt["pos"] as Vector3, elem_col, 0.62)
		if _e._vfx.has_method("spawn_buff_aura"):
			for a_tgt: Dictionary in _e._allies:
				if bool(a_tgt["alive"]):
					_e._vfx.call("spawn_buff_aura", a_tgt["pos"] as Vector3, elem_col)
		else:
			for a_tgt: Dictionary in _e._allies:
				if bool(a_tgt["alive"]):
					_e._vfx.spawn_heal_pulse(a_tgt["pos"] as Vector3)
		return

	var tgt_pos: Vector3 = (tgt_e["pos"] as Vector3) if not tgt_e.is_empty() else caster_pos
	if _e._vfx.has_method("spawn_caster_target_arc") and not tgt_e.is_empty():
		_e._vfx.call("spawn_caster_target_arc", caster_pos, tgt_pos, elem_col, 0.66)
	if kind == "taunt":
		if _e._vfx.has_method("spawn_taunt_bastion"):
			_e._vfx.call("spawn_taunt_bastion", caster_pos, maxf(3.2, aoe_r), elem_col)
		if (slot_idx == 4 or aoe_r >= 4.0) and _e._vfx.has_method("spawn_aoe_nova"):
			_e._vfx.call("spawn_aoe_nova", tgt_pos, maxf(3.2, aoe_r), elem_col, "earth")
		if slot_idx == 4 and _e._vfx.has_method("spawn_slash_arc"):
			_e._vfx.call("spawn_slash_arc", caster_pos, tgt_pos, _soften_melee_slash_color(elem_col), 160.0, 2.8, true)
		return

	var is_ranged_pierce: bool = (hid == "mia") or (art_id in ["art_aren_break_thrust", "art_lina_holy_lance"])
	if is_ranged_pierce:
		if _e._vfx.has_method("spawn_pierce_lance"):
			_e._vfx.call("spawn_pierce_lance", caster_pos, tgt_pos, elem_col, 1.35 if is_heavy else 1.05)
		if aoe_r >= 2.2 and _e._vfx.has_method("spawn_aoe_nova"):
			_e._vfx.call("spawn_aoe_nova", tgt_pos, clampf(aoe_r, 2.4, 4.5), elem_col, style)
		return

	if range_m <= 4.5 and _e._vfx.has_method("spawn_slash_arc"):
		_e._vfx.call("spawn_slash_arc", caster_pos, tgt_pos, _soften_melee_slash_color(elem_col), 160.0 if is_heavy else 130.0, 2.9 if is_heavy else 2.4, is_heavy)
	if (aoe_r >= 2.2 or range_m > 4.5) and _e._vfx.has_method("spawn_aoe_nova"):
		_e._vfx.call("spawn_aoe_nova", tgt_pos, clampf(maxf(aoe_r, 2.6), 2.5, 4.5), elem_col, style)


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


func execute_art_for_ally(ally: Dictionary, slot_idx: int, art_id: String, ignore_cd: bool, chain_mult: float) -> Dictionary:
	var hid: String = str(ally["hero_id"])
	var adef: Dictionary = _e._rpg_state.get_art_effective_data(hid, art_id)
	if adef.is_empty():
		return {"ok": false, "reason": "missing_art"}

	var kind: String = str(adef.get("kind", "attack"))
	var tgt_e: Dictionary = _e._get_locked_enemy()
	if kind != "heal" and kind != "buff" and tgt_e.is_empty():
		return {"ok": false, "reason": "no_target"}

	var is_leader: bool = (int(ally.get("slot", -1)) == _e._leader_slot)
	var is_cinema_stroke: bool = _e._chain_attack_active and (chain_mult > 1.01)

	var prev_non_leader: bool = _e._art_exec_non_leader
	var prev_ally_name: String = _e._art_exec_ally_name
	_e._art_exec_non_leader = (not is_leader) and (not is_cinema_stroke)
	_e._art_exec_ally_name = str(ally.get("name_zh", hid))

	if is_cinema_stroke and not tgt_e.is_empty():
		_stage_cinema_strike(ally, hid, tgt_e)

	var cfg: Dictionary = _e._get_combat_cfg()
	var is_wind_cancel: bool = false
	if not ignore_cd and is_leader and float(ally["wind_cancel_timer"]) > 0.0:
		is_wind_cancel = true
		ally["wind_cancel_timer"] = 0.0

	var cd_sec: float = maxf(1.5, float(adef.get("cd_sec", 8.0)))
	if not ignore_cd:
		if slot_idx == 4:
			ally["talent_charge"] = 0.0
		elif slot_idx >= 0 and slot_idx < 4:
			(ally["art_cds"] as Array)[slot_idx] = cd_sec
			(ally["art_max_cds"] as Array)[slot_idx] = cd_sec
		if is_leader and _e._combat_time_sec > 0.08:
			ally["action_lock_timer"] = float(cfg.get("action_gcd_sec", _e.ACTION_GCD_SEC))

	var elem: String = str(adef.get("element", "phys"))
	var res_gain: float = float(adef.get("resonance_gain", 12.0))
	var art_name: String = str(adef.get("name_zh", art_id))
	var cancel_mult: float = float(cfg.get("wind_cancel_dmg_mult", 1.35)) if is_wind_cancel else 1.0

	_e._trigger_ally_speech_bounce(ally)
	_e._emit_callout((ally["pos"] as Vector3) + Vector3(0.0, 1.75, 0.0), art_name, "skill", _e._element_hex(elem), elem, kind)

	if is_wind_cancel:
		var cancel_bonus: float = float(cfg.get("wind_cancel_concert_bonus", 14.0))
		_e._add_concert_gauge(ally, cancel_bonus)
		ally["talent_charge"] = clampf(float(ally["talent_charge"]) + 15.0, 0.0, 100.0)
		_e._emit_callout(ally["pos"] as Vector3, "风鸣接技! %s" % art_name, "cancel", "#FFD768")
		if _e._vfx != null:
			_e._vfx.spawn_wind_cancel_ring(ally["pos"] as Vector3)
		if is_leader and _e._player_ctrl != null and _e._player_ctrl.has_method("add_combat_trauma"):
			_e._player_ctrl.call("add_combat_trauma", 0.20)

	var total_dmg: int = 0
	var total_heal: int = 0
	var combo_triggered: String = ""
	var windburst_triggered: String = ""

	if kind == "heal":
		var stats: Dictionary = _e._rpg_state.get_hero_stats(hid)
		var fx: Dictionary = _e._extract_combat_effects(stats)
		var heal_boost: float = 1.0 + _e._effect_val(fx, ["heal_boost", "heal_mult"], 0.0)
		var mag: float = float(stats.get("mag", 22))
		var p_mult: float = float(adef.get("power_mult", 1.6))
		var raw_heal: int = maxi(18, int(round(mag * p_mult * cancel_mult * chain_mult * heal_boost)))
		var aoe_r_h: float = float(adef.get("aoe_radius_m", 0.0))
		if aoe_r_h > 0.5 or str(adef.get("id", "")).find("prayer") >= 0 or str(adef.get("id", "")).find("heal") >= 0:
			for a_tgt: Dictionary in _e._allies:
				if bool(a_tgt["alive"]):
					total_heal += apply_heal_to_ally(a_tgt, raw_heal)
		else:
			var lowest_a: Dictionary = ally
			var low_r: float = 9.0
			for a_tgt: Dictionary in _e._allies:
				if bool(a_tgt["alive"]):
					var rr: float = float(a_tgt["hp"]) / float(maxi(1, int(a_tgt["max_hp"])))
					if rr < low_r:
						low_r = rr
						lowest_a = a_tgt
			total_heal += apply_heal_to_ally(lowest_a, raw_heal)
		dispatch_art_vfx(ally, slot_idx, adef, {})
		ally["aggro"] = float(ally["aggro"]) + float(total_heal) * 0.45 * float(adef.get("aggro_mult", 0.7))
		_e._add_concert_gauge(ally, res_gain)

		if chain_mult > 1.01 and not tgt_e.is_empty():
			var wave: Dictionary = apply_attack_to_enemy(ally, tgt_e, {
				"power_mult": 1.15, "element": elem, "positional": "any",
				"positional_bonus_mult": 1.0, "aggro_mult": 0.5, "combo_apply": "",
			}, is_wind_cancel, chain_mult)
			total_dmg += int(wave.get("damage", 0))

	elif kind == "buff":
		var buff_val: float = clampf(0.18 + float(adef.get("power_mult", 0.25)) * 0.12, 0.15, 0.45) * (1.2 if is_wind_cancel else 1.0)
		for a_tgt: Dictionary in _e._allies:
			if bool(a_tgt["alive"]):
				var buffs: Array = a_tgt["buffs"] as Array
				buffs.append({"id": art_id, "stat": "atk_pct", "value": buff_val, "timer": 10.0})
				buffs.append({"id": art_id + "_def", "stat": "def_pct", "value": buff_val * 0.75, "timer": 10.0})
		dispatch_art_vfx(ally, slot_idx, adef, {})
		_e._emit_callout((ally["pos"] as Vector3) + Vector3(0.0, 1.35, 0.0), "+%d%% 攻防" % int(round(buff_val * 100.0)), "heal", "#74F2CE")
		_e._add_concert_gauge(ally, res_gain)

		if chain_mult > 1.01 and not tgt_e.is_empty():
			var wave_b: Dictionary = apply_attack_to_enemy(ally, tgt_e, {
				"power_mult": 1.25, "element": elem, "positional": "any",
				"positional_bonus_mult": 1.0, "aggro_mult": 0.8, "combo_apply": "",
			}, is_wind_cancel, chain_mult)
			total_dmg += int(wave_b.get("damage", 0))

	else:
		dispatch_art_vfx(ally, slot_idx, adef, tgt_e)

		var aoe_r_a: float = float(adef.get("aoe_radius_m", 0.0))
		var targets: Array[Dictionary] = []
		if aoe_r_a > 0.5:
			var center_p: Vector3 = tgt_e["pos"] as Vector3
			for e_cand: Dictionary in _e._enemies:
				if bool(e_cand["alive"]) and (e_cand["pos"] as Vector3).distance_to(center_p) <= aoe_r_a + 1.5:
					targets.append(e_cand)
		if targets.is_empty():
			targets.append(tgt_e)

		for e_tgt: Dictionary in targets:
			var atk_res: Dictionary = apply_attack_to_enemy(ally, e_tgt, adef, is_wind_cancel, chain_mult)
			total_dmg += int(atk_res.get("damage", 0))
			if not str(atk_res.get("combo", "")).is_empty():
				combo_triggered = str(atk_res["combo"])
			if not str(atk_res.get("windburst", "")).is_empty():
				windburst_triggered = str(atk_res["windburst"])

		if kind == "taunt":
			var stats_t: Dictionary = _e._rpg_state.get_hero_stats(hid)
			var atk_t: float = float(stats_t.get("atk", 25))
			var max_other: float = 0.0
			for oa: Dictionary in _e._allies:
				if int(oa["slot"]) != int(ally["slot"]):
					max_other = maxf(max_other, float(oa["aggro"]))
			var taunt_aggro: float = maxf(120.0, atk_t * 6.5 * float(adef.get("aggro_mult", 3.5)))
			ally["aggro"] = maxf(float(ally["aggro"]) + taunt_aggro, max_other + 250.0)
			(ally["buffs"] as Array).append({"id": art_id + "_guard", "stat": "def_pct", "value": 0.25, "timer": 8.0})
			_e._emit_callout(ally["pos"] as Vector3, "嘲讽护盾! %s" % art_name, "combo", "#FFAE42")
			for e_tgt: Dictionary in targets:
				e_tgt["aggro_target_slot"] = int(ally["slot"])

		_e._add_concert_gauge(ally, res_gain)
		if is_leader and _e._player_ctrl != null and _e._player_ctrl.has_method("add_combat_trauma"):
			var t_amt: float = 0.28 if (slot_idx == 4 or not combo_triggered.is_empty()) else 0.16
			_e._player_ctrl.call("add_combat_trauma", t_amt)

	_e._art_exec_non_leader = prev_non_leader
	_e._art_exec_ally_name = prev_ally_name

	var res: Dictionary = {
		"ok": true,
		"art_id": art_id,
		"art_name_zh": art_name,
		"damage": total_dmg,
		"heal": total_heal,
		"wind_cancel": is_wind_cancel,
		"combo": combo_triggered,
		"windburst": windburst_triggered,
	}

	var act_type: String = _resolve_art_action_type(hid, adef, slot_idx, chain_mult)
	var toward: Vector3 = Vector3(ally.get("forward", Vector3(0.0, 0.0, -1.0)) as Vector3)
	if not tgt_e.is_empty():
		toward = (tgt_e["pos"] as Vector3) - (ally["pos"] as Vector3)
		toward.y = 0.0
		if toward.length_squared() > 0.001:
			toward = toward.normalized()
	var is_heavy: bool = (slot_idx == 4) or (float(adef.get("power_mult", 1.0)) >= 1.60) or (not str(adef.get("combo_apply", "")).is_empty())
	_e._enemies_helper.play_ally_action(ally, act_type, toward, 0.58 if is_cinema_stroke else (0.48 if is_heavy else 0.40))

	var aoe_r: float = float(adef.get("aoe_radius_m", 0.0))
	var elem_col: Color = _e._element_color(elem)
	if is_cinema_stroke:
		var burst_pos: Vector3 = (tgt_e["pos"] as Vector3) + Vector3(0.0, _e._get_enemy_visual_h(tgt_e) * 0.45, 0.0) if not tgt_e.is_empty() else (ally["pos"] as Vector3) + Vector3(0.0, 0.9, 0.0)
		if kind != "heal" and kind != "buff" and not tgt_e.is_empty() and _e._vfx != null and _e._vfx.has_method("spawn_ground_scorch"):
			_e._vfx.call("spawn_ground_scorch", tgt_e["pos"] as Vector3, clampf(maxf(aoe_r, 2.0), 1.6, 3.8), elem_col, 4.8)
		if _e._vfx != null and _e._vfx.has_method("spawn_cinema_burst"):
			_e._vfx.call("spawn_cinema_burst", burst_pos, elem_col, minf(chain_mult * 0.72, 1.85))
		_e._impact_flash = maxf(_e._impact_flash, 0.56)
		_e._start_hit_stop(_e.HITSTOP_CRIT_SEC, 0.14)
		_e.cinema_cutin_triggered.emit(hid, art_name, _e._chain_step_idx + 1, chain_mult, _e._element_hex(elem))
	elif not tgt_e.is_empty() and kind != "heal" and kind != "buff":
		var epos_now: Vector3 = tgt_e["pos"] as Vector3
		if (aoe_r >= 2.0 or elem == "flame" or elem == "earth") and _e._vfx != null and _e._vfx.has_method("spawn_ground_scorch"):
			_e._vfx.call("spawn_ground_scorch", epos_now, clampf(maxf(aoe_r, 2.0), 1.6, 3.8), elem_col, 4.8)
		if is_heavy and is_leader:
			_e._impact_flash = maxf(_e._impact_flash, 0.38)
			_e._start_hit_stop(_e.HITSTOP_HEAVY_SEC, 0.22)

	# Update aggro gain timestamp & taunt lock
	if kind == "taunt":
		ally["last_aggro_gain_time"] = _e._combat_time_sec
		ally["taunt_lock_timer"] = _e.R38_TAUNT_LOCK_SEC
		ally["aggro_decaying"] = false
		var max_other_t: float = 0.0
		for oa: Dictionary in _e._allies:
			if int(oa["slot"]) != int(ally["slot"]) and bool(oa.get("alive", false)):
				max_other_t = maxf(max_other_t, float(oa["aggro"]))
		ally["aggro"] = maxf(float(ally["aggro"]), max_other_t + 280.0)
	elif kind == "heal" and total_heal > 0:
		ally["last_aggro_gain_time"] = _e._combat_time_sec
		ally["aggro_decaying"] = false
	elif total_dmg > 0:
		ally["last_aggro_gain_time"] = _e._combat_time_sec
		ally["aggro_decaying"] = false

	# Play art execution SFX by kind & element
	if is_cinema_stroke:
		_e._play_audio_event("limit_burst", 0.03, 0.5)
	else:
		match kind:
			"heal":
				_e._play_audio_event("heal", 0.04, -1.0)
			"buff":
				_e._play_audio_event("buff", 0.04, -1.5)
			"taunt":
				_e._play_audio_event("guard", 0.04, 0.0)
			_:
				match elem:
					"wind":
						_e._play_audio_event("magic_wind", 0.06, -1.5)
					"flame":
						_e._play_audio_event("magic_flame", 0.06, -1.5)
					"holy":
						_e._play_audio_event("magic_holy", 0.06, -1.5)
					"earth":
						_e._play_audio_event("magic_earth", 0.06, -1.0)
					_:
						_e._play_audio_event("swing_heavy" if is_heavy else "swing_light", 0.06, -1.5)

	if is_wind_cancel:
		_e._play_audio_event("combo", 0.04, -1.0)

	var effect_zh: String = _build_art_effect_tag(hid, adef, res)
	ally["last_art_id"] = art_id
	ally["last_art_name_zh"] = art_name
	ally["last_art_effect_zh"] = effect_zh
	ally["last_art_kind"] = kind
	ally["last_art_elem"] = elem
	ally["last_art_timer"] = _e.R38_ALLY_LAST_ART_SEC
	ally["last_art_max"] = _e.R38_ALLY_LAST_ART_SEC

	if not is_leader:
		_push_recent_ally_event({
			"hero_id": hid,
			"hero_name_zh": str(ally.get("name_zh", hid)),
			"art_id": art_id,
			"art_name_zh": art_name,
			"effect_zh": effect_zh,
			"kind": kind,
			"element": elem,
			"color_hex": _e._element_hex(elem),
			"remaining_sec": _e.R38_ALLY_EVENT_LIFETIME_SEC,
			"max_sec": _e.R38_ALLY_EVENT_LIFETIME_SEC,
		})

	return res


func _stage_cinema_strike(ally: Dictionary, hid: String, tgt_e: Dictionary) -> void:
	var epos: Vector3 = tgt_e["pos"] as Vector3
	var efwd_raw: Vector3 = tgt_e.get("forward", Vector3(0.0, 0.0, 1.0)) as Vector3
	var efwd: Vector3 = Vector3(efwd_raw.x, 0.0, efwd_raw.z)
	efwd = efwd.normalized() if efwd.length_squared() > 0.001 else Vector3(0.0, 0.0, 1.0)
	var eright: Vector3 = Vector3(efwd.z, 0.0, -efwd.x).normalized()
	var arc_angles: Array[float] = [-28.0, 34.0, -18.0]
	var ang: float = deg_to_rad(arc_angles[posmod(_e._chain_step_idx, arc_angles.size())])
	var strike_dir: Vector3 = (efwd * cos(ang) + eright * sin(ang)).normalized()
	var strike_r: float = 2.45 if (hid == "lina" or hid == "mia") else 2.25
	var strike_pos: Vector3 = epos + strike_dir * strike_r
	if _e._monster_mgr != null and _e._monster_mgr.has_method("resolve_combat_ground_y"):
		strike_pos.y = float(_e._monster_mgr.call("resolve_combat_ground_y", strike_pos.x, strike_pos.z, epos.y))
	else:
		strike_pos.y = epos.y
	move_ally_body_to(ally, strike_pos, epos)
	_e._cinema_focus_world_pos = strike_pos.lerp(epos, 0.52) + Vector3(0.0, 1.0, 0.0)
	if _e._player_ctrl != null and _e._player_ctrl.has_method("enter_cinema_camera"):
		_e._player_ctrl.call("enter_cinema_camera", strike_pos, epos, _e._chain_step_idx)

	var cyaw_deg: float = float(_e._player_ctrl.get("_cinema_target_yaw")) if _e._player_ctrl != null else 0.0
	var cyr: float = deg_to_rad(cyaw_deg)
	var cam_back: Vector3 = Vector3(sin(cyr), 0.0, cos(cyr)).normalized()
	var cam_right: Vector3 = Vector3(cos(cyr), 0.0, -sin(cyr)).normalized()
	var s_rel_right: float = (strike_pos - epos).dot(cam_right)
	var wing_idx: int = 0
	for other_a: Dictionary in _e._allies:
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
		if _e._monster_mgr != null and _e._monster_mgr.has_method("resolve_combat_ground_y"):
			wing_pos.y = float(_e._monster_mgr.call("resolve_combat_ground_y", wing_pos.x, wing_pos.z, epos.y))
		else:
			wing_pos.y = epos.y
		move_ally_body_to(other_a, wing_pos, epos)


func _push_recent_ally_event(ev: Dictionary) -> void:
	_e._recent_ally_events.push_front(ev)
	while _e._recent_ally_events.size() > _e.R38_ALLY_EVENT_MAX:
		_e._recent_ally_events.pop_back()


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
	var elem_zh: String = element_label_zh(elem)
	var verb: String = "弱化" if kind == "debuff" else ("射击" if hid == "mia" else ("重击" if hid == "baron" else "斩击"))
	if dmg > 0:
		return "%s%s %d" % [elem_zh, verb, dmg]
	return "%s%s" % [elem_zh, verb]


func element_label_zh(elem: String) -> String:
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


func apply_attack_to_enemy(ally: Dictionary, enemy: Dictionary, art_def: Dictionary, is_wind_cancel: bool, chain_mult: float) -> Dictionary:
	if not bool(enemy["alive"]):
		return {"damage": 0, "crit": false, "combo": "", "windburst": ""}

	var elem: String = str(art_def.get("element", "phys"))
	var weak_elem: String = str(enemy.get("weakness_elem", ""))
	var is_weakness_hit: bool = (not weak_elem.is_empty()) and (elem == weak_elem)
	var pre_sector: String = _e._compute_positional_sector(ally.get("pos", Vector3.ZERO) as Vector3, enemy)

	var eh: float = _e._get_enemy_visual_h(enemy)
	var epos_pre: Vector3 = enemy.get("pos", Vector3.ZERO) as Vector3
	var is_chain_hit: bool = _e._chain_attack_active and (chain_mult > 1.01)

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

	_e._override_dmg_callout_pos = true
	_e._dmg_callout_pos_override = epos_pre + Vector3(0.0, eh * (0.54 if is_chain_hit else 0.58), 0.0)
	_e._dmg_callout_promote_chain = is_chain_hit
	_e._callout_dmg_ctx_active = true
	_e._callout_is_weakness = is_weakness_hit
	_e._callout_sector = pre_sector
	_e._callout_is_art = not _e._in_auto_attack_context

	var cfg: Dictionary = _e._get_combat_cfg()
	var hid: String = str(ally["hero_id"])
	var stats: Dictionary = _e._rpg_state.get_hero_stats(hid)
	var fx: Dictionary = _e._extract_combat_effects(stats)

	var atk_pct: float = 0.0
	var mag_pct: float = 0.0
	var crit_bonus: float = 0.0
	for bd_v: Variant in buffs_arr:
		var bd: Dictionary = bd_v as Dictionary
		var st: String = str(bd.get("stat", ""))
		if st == "atk_pct":
			atk_pct += float(bd.get("value", 0.0))
		elif st == "mag_pct":
			mag_pct += float(bd.get("value", 0.0))
		elif st == "crit_add":
			crit_bonus += float(bd.get("value", 0.0))

	if temp_added:
		for bi: int in range(buffs_arr.size() - 1, -1, -1):
			var bd_v: Variant = buffs_arr[bi]
			if bd_v is Dictionary and bool((bd_v as Dictionary).get("_r40_temp_art_crit", false)):
				buffs_arr.remove_at(bi)

	var atk_val: float = float(stats.get("atk", 24)) * (1.0 + atk_pct)
	var mag_val: float = float(stats.get("mag", 18)) * (1.0 + mag_pct)
	var offense: float = atk_val
	if elem == "holy":
		offense = mag_val
	elif elem == "wind" or elem == "flame":
		offense = maxf(atk_val, mag_val)

	var power_mult: float = float(art_def.get("power_mult", 1.0))
	var def_k: float = float(cfg.get("def_k", 100.0))
	var def_ratio: float = def_k / (def_k + maxf(0.0, float(enemy.get("def", 12))))

	var sector: String = _e._compute_positional_sector(ally["pos"] as Vector3, enemy)
	var pos_mult: float = 1.0
	if sector == "flank":
		pos_mult = float(cfg.get("flank_dmg_mult", 1.25)) + _e._effect_val(fx, ["flank_dmg"], 0.0)
	elif sector == "rear":
		pos_mult = float(cfg.get("rear_dmg_mult", 1.35))

	var req_pos: String = str(art_def.get("positional", "any"))
	var pos_matched: bool = (req_pos != "any" and sector == req_pos)
	if pos_matched:
		pos_mult = maxf(pos_mult, float(art_def.get("positional_bonus_mult", 1.50)))
		_e._add_concert_gauge(ally, 8.0)

	var combo_stage: String = str(enemy.get("combo_stage", ""))
	var combo_dmg_mult: float = 1.0
	if combo_stage == "break":
		combo_dmg_mult = 1.12
	elif combo_stage == "topple":
		combo_dmg_mult = 1.30
	elif combo_stage == "gale_shatter":
		combo_dmg_mult = 1.50

	var cancel_mult: float = (float(cfg.get("wind_cancel_dmg_mult", 1.35)) + _e._effect_val(fx, ["cancel_dmg", "wind_cancel_bonus"], 0.0)) if is_wind_cancel else 1.0
	var crit_chance: float = float(stats.get("crit", 0.08)) + crit_bonus
	if sector == "rear":
		crit_chance += _e._effect_val(fx, ["back_crit", "rear_crit"], 0.0)
	crit_chance = clampf(crit_chance, 0.02, 0.95)
	var is_crit: bool = (chain_mult > 1.01) or (_e._rng.randf() < crit_chance)
	var crit_mult: float = float(cfg.get("base_crit_mult", 1.60)) if is_crit else 1.0

	var variance: float = float(cfg.get("variance", 0.08))
	var var_mult: float = 1.0 if chain_mult > 1.01 else _e._rng.randf_range(1.0 - variance, 1.0 + variance)
	var vuln_mult: float = float(cfg.get("interrupt_dmg_mult", _e.INTERRUPT_DMG_MULT)) if float(enemy.get("vuln_timer", 0.0)) > 0.0 else 1.0

	var req_combo: String = str(art_def.get("combo_apply", ""))
	var guard_stance_active: bool = bool(enemy.get("guard_stance_active", false))
	var bypass_guard: bool = bool(art_def.get("bypass_guard_stance", false))
	var breaks_guard_now: bool = guard_stance_active and (not bypass_guard) and (sector == "flank" or sector == "rear" or req_combo == "break")
	var frontal_guarded: bool = guard_stance_active and (not bypass_guard) and (not breaks_guard_now)
	var guard_mult: float = 0.45 if frontal_guarded else 1.0

	var dmg: int = maxi(1, int(round(offense * power_mult * def_ratio * pos_mult * combo_dmg_mult * cancel_mult * chain_mult * crit_mult * var_mult * vuln_mult * guard_mult)))
	_e._enemies_helper.apply_damage_to_enemy(enemy, dmg, not _e._chain_attack_active)

	var aggro_mult: float = float(art_def.get("aggro_mult", 1.0)) * (1.0 + _e._effect_val(fx, ["aggro_mult", "aggro_up"], 0.0))
	ally["aggro"] = float(ally["aggro"]) + float(dmg) * maxf(0.1, aggro_mult)

	var lifesteal: float = _e._effect_val(fx, ["lifesteal"], 0.0)
	if lifesteal > 0.0 and dmg > 0:
		var ls_heal: int = maxi(1, int(round(float(dmg) * lifesteal)))
		apply_heal_to_ally(ally, ls_heal)

	var epos: Vector3 = enemy["pos"] as Vector3
	var burst_col: Color = _soften_melee_slash_color(_e._element_color(elem))
	if _e._vfx != null:
		_e._vfx.spawn_hit_burst(epos + Vector3(0.0, 0.85, 0.0), burst_col, 1.25 if is_crit else 0.95)

	var callout_kind: String = "crit" if (is_crit or pos_matched) else "damage"
	var tag: String = "!" if is_crit else ""
	if pos_matched:
		tag += (" 侧击" if sector == "flank" else (" 背击" if sector == "rear" else ""))
	_e._emit_callout(epos + Vector3(0.0, 1.35, 0.0), "%d%s" % [dmg, tag], callout_kind, "#FFE074" if is_crit else "#FFF5E0")

	if frontal_guarded and bool(enemy["alive"]):
		_e._emit_callout(epos + Vector3(0.0, 1.65, 0.0), "铁壁格挡!", "combo", "#FFD264")
		if chain_mult <= 1.01 and bool(ally["alive"]) and float(ally.get("invuln_timer", 0.0)) <= 0.0 and float(ally.get("parry_timer", 0.0)) <= 0.0:
			var reflect_dmg: int = maxi(1, int(round(float(enemy.get("atk", 30)) * 0.14)))
			_e._enemies_helper.apply_damage_to_ally(ally, reflect_dmg, int(ally["slot"]) == _e._leader_slot)

	if bool(enemy["alive"]) and breaks_guard_now:
		_e._enemies_helper.shatter_enemy_guard_stance(ally, enemy)

	if bool(enemy["alive"]) and bool(enemy.get("telegraph_active", false)) and (req_combo == "break" or req_combo == "topple"):
		_e._enemies_helper.interrupt_enemy_telegraph(ally, enemy)

	var combo_applied: String = ""
	if bool(enemy["alive"]) and not req_combo.is_empty():
		combo_applied = try_advance_combo(ally, enemy, req_combo, offense * def_ratio)

	var burst_name: String = ""
	if bool(enemy["alive"]):
		burst_name = try_elemental_windburst(ally, enemy, elem, power_mult, offense * def_ratio, combo_applied != "topple")

	_e._override_dmg_callout_pos = false
	_e._dmg_callout_promote_chain = false
	_e._callout_dmg_ctx_active = false

	if dmg <= 0:
		return {"damage": dmg, "crit": is_crit, "sector": sector, "combo": combo_applied, "windburst": burst_name}

	var flash_col: Color = _e._element_color(elem).lerp(Color(1.0, 0.94, 0.78), 0.65)
	_e._enemies_helper.trigger_enemy_hit_flash(enemy, flash_col, 0.18)

	var apos: Vector3 = ally.get("pos", Vector3.ZERO) as Vector3
	var recoil_dir: Vector3 = epos_pre - apos
	recoil_dir.y = 0.0
	recoil_dir = recoil_dir.normalized() if recoil_dir.length_squared() > 0.001 else Vector3(0.0, 0.0, -1.0)

	var in_tel: bool = bool(enemy.get("telegraph_active", false))
	var in_guard: bool = bool(enemy.get("guard_stance_active", false))
	if bool(enemy.get("alive", false)) and not in_tel and not in_guard:
		_e._enemies_helper.play_enemy_action(enemy, "hit_recoil", recoil_dir, 0.28)
		if str(enemy.get("combo_stage", "")) != "topple":
			var kb_m: float = 0.06 if bool(enemy.get("is_unique", false)) else 0.13
			var next_p: Vector3 = epos_pre + recoil_dir * kb_m
			if _e._monster_mgr != null and _e._monster_mgr.has_method("resolve_combat_ground_y"):
				next_p.y = float(_e._monster_mgr.call("resolve_combat_ground_y", next_p.x, next_p.z, epos_pre.y))
			else:
				next_p.y = epos_pre.y
			enemy["pos"] = next_p

	ally["last_aggro_gain_time"] = _e._combat_time_sec
	ally["aggro_decaying"] = false

	var is_leader: bool = (int(ally.get("slot", -1)) == _e._leader_slot)
	if is_crit or not combo_applied.is_empty() or not burst_name.is_empty() or is_chain_hit:
		_e._enemies_helper.trigger_enemy_hit_shake(enemy, 0.16, 0.22)
		_e._impact_flash = maxf(_e._impact_flash, 0.54)
		if is_leader and not _e._chain_attack_active:
			_e._start_hit_stop(_e.R38_HITSTOP_PEAK_SEC, _e.R38_HITSTOP_PEAK_SCALE)
			_e._add_camera_trauma(0.46)
		if not burst_name.is_empty():
			_e._play_audio_event("resonance", 0.05, 0.5)
		if not combo_applied.is_empty():
			_e._play_audio_event("combo", 0.04, 0.0)
		if is_crit:
			_e._play_audio_event("hit_crit", 0.05, 0.0)
		else:
			_e._play_audio_event("hit_heavy", 0.06, 0.0)
	elif (not _e._in_auto_attack_context) or is_weakness_hit:
		_e._enemies_helper.trigger_enemy_hit_shake(enemy, 0.12, 0.17)
		_e._impact_flash = maxf(_e._impact_flash, 0.44 if (sector == "rear" or is_weakness_hit) else 0.38)
		if not _e._chain_attack_active and (is_leader or not _e._slowmo_active):
			_e._start_hit_stop(_e.R38_HITSTOP_ART_SEC if is_leader else _e.HITSTOP_HEAVY_SEC, _e.R38_HITSTOP_ART_SCALE if is_leader else 0.24)
			if is_leader:
				_e._add_camera_trauma(0.28)
		_e._play_audio_event("hit_heavy", 0.06, -0.5)
	else:
		var is_finisher_auto: bool = (_e._auto_attack_step_idx == 2)
		_e._enemies_helper.trigger_enemy_hit_shake(enemy, 0.085 if is_finisher_auto else 0.07, 0.14 if is_finisher_auto else 0.12)
		if is_leader and not _e._chain_attack_active:
			_e._add_camera_trauma(0.11 if is_finisher_auto else 0.09)
		if _e._vfx != null and is_leader:
			var epos_sp: Vector3 = enemy.get("pos", Vector3.ZERO) as Vector3
			_e._vfx.spawn_hit_burst(epos_sp + Vector3(0.0, 0.92, 0.0), _soften_melee_slash_color(_e._element_color(elem)), 0.88 if is_finisher_auto else 0.78)
		_e._play_audio_event("hit_light", 0.06, -1.5 if is_finisher_auto else -2.0)

	return {
		"damage": dmg,
		"crit": is_crit,
		"sector": sector,
		"combo": combo_applied,
		"windburst": burst_name,
	}


func try_advance_combo(ally: Dictionary, enemy: Dictionary, stage_req: String, scaled_offense: float) -> String:
	var cur: String = str(enemy.get("combo_stage", ""))
	var durs: Dictionary = _e._get_combat_cfg().get("combo_stage_durations", {}) as Dictionary
	var epos: Vector3 = enemy["pos"] as Vector3
	var st: Dictionary = _e._rpg_state.get_hero_stats(str(ally["hero_id"]))
	var fx: Dictionary = _e._extract_combat_effects(st)
	var break_bonus: float = _e._effect_val(fx, ["break_rate"], 0.0)
	var shatter_bonus: float = _e._effect_val(fx, ["gale_shatter_dmg"], 0.0)

	if stage_req == "break" and (cur.is_empty() or cur == "break" or cur == "gale_shatter"):
		enemy["combo_stage"] = "break"
		var b_dur: float = float(durs.get("break", 8.0)) * (1.0 + break_bonus * 0.5)
		enemy["combo_timer"] = b_dur
		enemy["combo_max_timer"] = b_dur
		_e._emit_callout(epos + Vector3(0.0, 1.75, 0.0), "破衡！", "combo", "#66D9FF")
		if int(ally["slot"]) == _e._leader_slot:
			for oa: Dictionary in _e._allies:
				if int(oa["slot"]) != _e._leader_slot:
					oa["ai_art_cooldown"] = maxf(float(oa["ai_art_cooldown"]), 0.35)
		return "break"

	if stage_req == "topple" and cur == "break":
		enemy["combo_stage"] = "topple"
		var t_dur: float = float(durs.get("topple", 5.5))
		enemy["combo_timer"] = t_dur
		enemy["combo_max_timer"] = t_dur
		enemy["telegraph_active"] = false
		enemy["telegraph_elapsed"] = 0.0
		_e._emit_callout(epos + Vector3(0.0, 1.75, 0.0), "倾覆！", "combo", "#FFBE42")
		if _e._vfx != null:
			_e._vfx.spawn_hit_burst(epos + Vector3(0.0, 0.65, 0.0), Color(1.0, 0.74, 0.25), 1.4)
		if int(ally["slot"]) == _e._leader_slot:
			for oa: Dictionary in _e._allies:
				if int(oa["slot"]) != _e._leader_slot:
					oa["ai_art_cooldown"] = maxf(float(oa["ai_art_cooldown"]), 0.35)
		return "topple"

	if stage_req == "gale_shatter" and cur == "topple":
		enemy["combo_stage"] = "gale_shatter"
		var g_dur: float = float(durs.get("gale_shatter", 2.0))
		enemy["combo_timer"] = g_dur
		enemy["combo_max_timer"] = g_dur
		var shatter_dmg: int = maxi(15, int(round(scaled_offense * (1.65 + shatter_bonus))))
		_e._enemies_helper.apply_damage_to_enemy(enemy, shatter_dmg, not _e._chain_attack_active)
		_e._add_concert_gauge(ally, 22.0)
		_e._emit_callout(epos + Vector3(0.0, 1.95, 0.0), "风碎连携! %d" % shatter_dmg, "combo", "#5CF2D6")
		if _e._vfx != null:
			_e._vfx.spawn_wind_cancel_ring(epos)
			if _e._vfx.has_method("spawn_aoe_nova"):
				_e._vfx.call("spawn_aoe_nova", epos, 3.2, Color(0.28, 0.96, 0.82), "wind")
			else:
				_e._vfx.spawn_hit_burst(epos + Vector3(0.0, 0.9, 0.0), Color(0.32, 0.98, 0.84), 1.65)
		if _e._player_ctrl != null and _e._player_ctrl.has_method("add_combat_trauma"):
			_e._player_ctrl.call("add_combat_trauma", 0.34)
		return "gale_shatter"

	return ""


func try_elemental_windburst(ally: Dictionary, enemy: Dictionary, elem: String, power_mult: float, scaled_offense: float, allow_topple_quake: bool = true) -> String:
	var prime: String = str(enemy.get("element_prime", ""))
	var combo_now: String = str(enemy.get("combo_stage", ""))
	var epos: Vector3 = enemy["pos"] as Vector3

	if allow_topple_quake and combo_now == "topple" and float(enemy.get("quake_cd", 0.0)) <= 0.0:
		if elem == "earth" or (elem == "phys" and (power_mult >= 1.35 or prime == "earth")):
			enemy["quake_cd"] = 1.6
			enemy["element_prime"] = ""
			enemy["element_prime_timer"] = 0.0
			var q_dmg: int = maxi(16, int(round(scaled_offense * 1.35)))
			for oe: Dictionary in _e._enemies:
				if bool(oe["alive"]) and (oe["pos"] as Vector3).distance_to(epos) <= 4.5:
					_e._enemies_helper.apply_damage_to_enemy(oe, q_dmg, not _e._chain_attack_active)
			_e._add_concert_gauge(ally, 16.0)
			_record_windburst("碎岩震波", epos, "#E8B84B", Color(0.92, 0.72, 0.28), q_dmg, "earth")
			if bool(enemy["alive"]) and bool(enemy.get("guard_stance_active", false)):
				_e._enemies_helper.shatter_enemy_guard_stance(ally, enemy)
			return "碎岩震波"

	if (prime == "wind" and elem == "flame") or (prime == "flame" and elem == "wind"):
		enemy["element_prime"] = ""
		enemy["element_prime_timer"] = 0.0
		var f_dmg: int = maxi(18, int(round(scaled_offense * 1.45)))
		for oe: Dictionary in _e._enemies:
			if bool(oe["alive"]) and (oe["pos"] as Vector3).distance_to(epos) <= 4.2:
				_e._enemies_helper.apply_damage_to_enemy(oe, f_dmg, not _e._chain_attack_active)
		_e._add_concert_gauge(ally, 18.0)
		_record_windburst("烈风灼爆", epos, "#FF7A38", Color(1.0, 0.45, 0.18), f_dmg, "flame")
		if bool(enemy["alive"]) and bool(enemy.get("guard_stance_active", false)):
			_e._enemies_helper.shatter_enemy_guard_stance(ally, enemy)
		return "烈风灼爆"

	if (prime == "wind" and elem == "holy") or (prime == "holy" and elem == "wind"):
		enemy["element_prime"] = ""
		enemy["element_prime_timer"] = 0.0
		var h_dmg: int = maxi(14, int(round(scaled_offense * 1.25)))
		_e._enemies_helper.apply_damage_to_enemy(enemy, h_dmg, not _e._chain_attack_active)
		var team_heal: int = maxi(24, int(round(scaled_offense * 0.85)))
		for a_tgt: Dictionary in _e._allies:
			if bool(a_tgt["alive"]):
				apply_heal_to_ally(a_tgt, team_heal)
		_e._add_concert_gauge(ally, 18.0)
		_record_windburst("澄风愈浪", epos, "#5CF2B8", Color(0.32, 0.96, 0.74), h_dmg, "holy")
		if bool(enemy["alive"]) and bool(enemy.get("guard_stance_active", false)):
			_e._enemies_helper.shatter_enemy_guard_stance(ally, enemy)
		return "澄风愈浪"

	if elem in ["wind", "flame", "holy", "earth"]:
		enemy["element_prime"] = elem
		enemy["element_prime_timer"] = 10.0

	return ""


func _record_windburst(name_zh: String, pos: Vector3, hex_col: String, vfx_col: Color, dmg_val: int, style: String = "wind") -> void:
	_e._resonance_last_burst_zh = name_zh
	_e._resonance_burst_count += 1
	_e._emit_callout(pos + Vector3(0.0, 2.05, 0.0), "%s! %d" % [name_zh, dmg_val], "resonance", hex_col)
	if _e._vfx != null:
		_e._vfx.spawn_wind_cancel_ring(pos)
		if _e._vfx.has_method("spawn_aoe_nova"):
			_e._vfx.call("spawn_aoe_nova", pos, 3.6, vfx_col, style)
		else:
			_e._vfx.spawn_hit_burst(pos + Vector3(0.0, 0.95, 0.0), vfx_col, 1.6)
	if _e._player_ctrl != null and _e._player_ctrl.has_method("add_combat_trauma"):
		_e._player_ctrl.call("add_combat_trauma", 0.28)


func apply_heal_to_ally(ally: Dictionary, amount: int, allow_revive: bool = false) -> int:
	if amount <= 0:
		return 0
	var hid: String = str(ally["hero_id"])
	var max_hp: int = maxi(1, int(ally["max_hp"]))
	var cur_hp: int = int(ally["hp"])
	if cur_hp <= 0 and not allow_revive:
		return 0
	var new_hp: int = mini(max_hp, cur_hp + amount)
	var gained: int = new_hp - cur_hp
	ally["hp"] = new_hp
	ally["alive"] = new_hp > 0
	if _e._rpg_state != null:
		_e._rpg_state.set_hero_hp(hid, new_hp)
	if gained > 0:
		_e._emit_callout((ally["pos"] as Vector3) + Vector3(0.0, 1.4, 0.0), "+%d" % gained, "heal", "#66F2A6")
		if _e._vfx != null:
			_e._vfx.spawn_heal_pulse(ally["pos"] as Vector3)
	return gained


# ============================================================================
# Dodge, Guard, Parry, Evasion, Assist, Chain Attack & Quick Items
# ============================================================================

func trigger_dodge() -> Dictionary:
	if not _e._in_combat or _e._chain_attack_active:
		return {"ok": false, "reason": "not_ready"}
	var leader: Dictionary = _e._allies[_e._leader_slot]
	if not bool(leader["alive"]):
		return {"ok": false, "reason": "leader_down"}
	if _e._dodge_cd > 0.0:
		return {"ok": false, "reason": "cooldown", "cd_remaining": _e._dodge_cd}

	var dir: Vector3 = _compute_dodge_direction(leader)
	var st: Dictionary = _e._rpg_state.get_hero_stats(str(leader["hero_id"]))
	var fx: Dictionary = _e._extract_combat_effects(st)
	var cd_red: float = clampf(_e._effect_val(fx, ["dodge_cd_reduce"], 0.0), 0.0, 0.45)
	var cfg: Dictionary = _e._get_combat_cfg()
	var win_sec: float = float(cfg.get("perfect_dodge_window_sec", _e.DODGE_INVULN_SEC))
	var inv_sec: float = maxf(_e.DODGE_INVULN_SEC, win_sec)
	_e._dodge_vel = dir * _e.DODGE_SPEED_MPS
	_e._dodge_timer = _e.DODGE_DASH_SEC
	_e._dodge_cd = _e.DODGE_CD_SEC * (1.0 - cd_red)
	leader["action_lock_timer"] = 0.0
	leader["invuln_timer"] = inv_sec

	if _e._player_ctrl != null and _e._player_ctrl.has_method("set_combat_movement_override"):
		_e._player_ctrl.call("set_combat_movement_override", true, _e._dodge_vel)

	var perfect_hit: bool = false
	var lpos: Vector3 = leader["pos"] as Vector3

	for e_rec: Dictionary in _e._enemies:
		if not bool(e_rec["alive"]) or not bool(e_rec["telegraph_active"]) or bool(e_rec["telegraph_dodged"]):
			continue
		var cast_sec: float = float(e_rec["telegraph_cast_sec"])
		var elapsed: float = float(e_rec["telegraph_elapsed"])
		var rem: float = cast_sec - elapsed
		var dist: float = Vector2(lpos.x - (e_rec["pos"] as Vector3).x, lpos.z - (e_rec["pos"] as Vector3).z).length()
		var t_rad: float = float(e_rec["telegraph_radius"])
		if dist <= t_rad + 1.6 and rem <= maxf(win_sec, cast_sec * 0.28):
			execute_perfect_evasion(e_rec, leader)
			perfect_hit = true
			break

	var dod_dir: Vector3 = _e._dodge_vel.normalized() if _e._dodge_vel.length_squared() > 0.001 else (leader.get("forward", Vector3(0.0, 0.0, -1.0)) as Vector3)
	_e._enemies_helper.play_ally_action(leader, "dodge", dod_dir, 0.34)
	_e._play_audio_event("dodge", 0.06, -1.0)
	return {"ok": true, "perfect_evasion": perfect_hit, "perfect_dodge": perfect_hit, "invuln_sec": inv_sec}


func trigger_guard() -> Dictionary:
	if not _e._in_combat or _e._chain_attack_active:
		return {"ok": false, "reason": "not_ready"}
	var leader: Dictionary = _e._allies[_e._leader_slot]
	if not bool(leader["alive"]):
		return {"ok": false, "reason": "leader_down"}
	var g_cd: float = float(leader.get("guard_cd", 0.0))
	if g_cd > 0.0:
		return {"ok": false, "reason": "cooldown", "cd_remaining": g_cd}

	var cfg: Dictionary = _e._get_combat_cfg()
	var guard_dur: float = float(cfg.get("guard_duration_sec", _e.GUARD_DURATION_SEC))
	var parry_win: float = float(cfg.get("perfect_parry_window_sec", _e.GUARD_PARRY_WINDOW_SEC))
	var guard_cd_val: float = float(cfg.get("guard_cd_sec", _e.GUARD_CD_SEC))

	leader["action_lock_timer"] = 0.0
	leader["guard_timer"] = guard_dur
	leader["parry_timer"] = parry_win
	leader["guard_cd"] = guard_cd_val

	var lpos: Vector3 = leader["pos"] as Vector3
	var lfwd: Vector3 = leader.get("forward", Vector3(0.0, 0.0, -1.0)) as Vector3
	var tgt_e: Dictionary = _e._get_locked_enemy()
	if not tgt_e.is_empty():
		var to_e: Vector3 = (tgt_e["pos"] as Vector3) - lpos
		to_e.y = 0.0
		if to_e.length_squared() > 0.001:
			lfwd = to_e.normalized()
			leader["forward"] = lfwd
	_e._trigger_ally_speech_bounce(leader)

	if _e._vfx != null and _e._vfx.has_method("spawn_guard_shield"):
		_e._vfx.call("spawn_guard_shield", lpos, lfwd, false)

	_e._enemies_helper.play_ally_action(leader, "guard", lfwd, 0.54)
	_e._play_audio_event("guard", 0.04, -1.0)
	return {"ok": true, "guard_sec": guard_dur, "parry_window_sec": parry_win, "cd_sec": guard_cd_val}


func execute_perfect_parry(enemy: Dictionary, leader: Dictionary) -> void:
	leader["parry_timer"] = 0.0
	leader["guard_timer"] = 0.0
	leader["invuln_timer"] = maxf(float(leader["invuln_timer"]), 0.35)

	var cfg: Dictionary = _e._get_combat_cfg()
	_e._start_hit_stop(0.35, 0.22)
	_e._add_concert_gauge(leader, 28.0)
	leader["talent_charge"] = clampf(float(leader["talent_charge"]) + 20.0, 0.0, 100.0)
	leader["wind_cancel_timer"] = maxf(float(leader["wind_cancel_timer"]), float(cfg.get("wind_cancel_window_sec", 0.55)))

	var cds: Array = leader["art_cds"] as Array
	var best_idx: int = -1
	var best_cd: float = INF
	for i: int in range(cds.size()):
		var c: float = float(cds[i])
		if c > 0.01 and c < best_cd:
			best_cd = c
			best_idx = i
	if best_idx >= 0:
		cds[best_idx] = 0.0

	if bool(enemy.get("telegraph_active", false)):
		enemy["telegraph_active"] = false
		enemy["telegraph_elapsed"] = 0.0
		enemy["telegraph_timer"] = float(enemy.get("telegraph_interval", 8.0))

	var lpos: Vector3 = leader["pos"] as Vector3
	var epos: Vector3 = enemy["pos"] as Vector3
	var lfwd: Vector3 = epos - lpos
	lfwd.y = 0.0
	lfwd = lfwd.normalized() if lfwd.length_squared() > 0.001 else (leader.get("forward", Vector3(0.0, 0.0, -1.0)) as Vector3)

	_e._trigger_ally_speech_bounce(leader)
	if _e._vfx != null:
		if _e._vfx.has_method("spawn_guard_shield"):
			_e._vfx.call("spawn_guard_shield", lpos, lfwd, true)
		if _e._vfx.has_method("spawn_slash_arc"):
			_e._vfx.call("spawn_slash_arc", lpos, epos, _soften_melee_slash_color(Color(1.0, 0.88, 0.36)), 150.0, 2.7, true)

	_e._emit_callout(lpos + Vector3(0.0, 1.72, 0.0), "完美弹反! 破衡", "dodge", "#FFE066")

	apply_attack_to_enemy(leader, enemy, {
		"power_mult": 1.45,
		"element": "phys",
		"positional": "any",
		"positional_bonus_mult": 1.0,
		"aggro_mult": 1.4,
		"combo_apply": "",
		"bypass_guard_stance": true,
	}, true, 1.0)

	if bool(enemy["alive"]):
		var durs: Dictionary = cfg.get("combo_stage_durations", {}) as Dictionary
		var b_dur: float = float(durs.get("break", 8.0))
		enemy["combo_stage"] = "break"
		enemy["combo_timer"] = b_dur
		enemy["combo_max_timer"] = b_dur

	_e._enemies_helper.play_ally_action(leader, "parry", lfwd, 0.46)
	_e._enemies_helper.trigger_enemy_hit_flash(enemy, Color(1.0, 0.90, 0.42), 0.24)
	_e._enemies_helper.play_enemy_action(enemy, "hit_recoil", lfwd, 0.38)
	_e._enemies_helper.set_enemy_charge_aura(enemy, false)
	_e._play_audio_event("parry", 0.03, 1.0)
	_e._enemies_helper.trigger_enemy_hit_shake(enemy, 0.16, 0.22)
	_e._impact_flash = maxf(_e._impact_flash, 0.56)
	_e._start_hit_stop(_e.R38_HITSTOP_PEAK_SEC, _e.R38_HITSTOP_PEAK_SCALE)
	_e._add_camera_trauma(0.46)


func _compute_dodge_direction(leader: Dictionary) -> Vector3:
	var dir: Vector3 = Vector3.ZERO
	if _e._is_live_3d():
		var mx: float = (1.0 if Input.is_physical_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_A) else 0.0)
		var mz: float = (1.0 if Input.is_physical_key_pressed(KEY_S) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_W) else 0.0)
		var inp: Vector2 = Vector2(mx, mz)
		if inp.length_squared() > 0.01:
			var cam_yaw: float = float(_e._player_ctrl.get("_cam_yaw_deg"))
			dir = Basis(Vector3.UP, deg_to_rad(cam_yaw)) * Vector3(inp.x, 0.0, inp.y)
			dir.y = 0.0
	if dir.length_squared() < 0.01:
		var tgt_e: Dictionary = _e._get_locked_enemy()
		if not tgt_e.is_empty():
			var away: Vector3 = (leader["pos"] as Vector3) - (tgt_e["pos"] as Vector3)
			away.y = 0.0
			if away.length_squared() > 0.001:
				var side: Vector3 = Vector3(-away.z, 0.0, away.x).normalized()
				dir = (away.normalized() * 0.55 + side * 0.82).normalized()
	if dir.length_squared() < 0.01:
		dir = Vector3(0.0, 0.0, 1.0)
	return dir.normalized()


func execute_perfect_evasion(enemy: Dictionary, leader: Dictionary) -> void:
	enemy["telegraph_dodged"] = true
	var cfg: Dictionary = _e._get_combat_cfg()
	var bonus_concert: float = float(cfg.get("perfect_dodge_concert_bonus", 30.0))
	var slow_dur: float = float(cfg.get("perfect_dodge_slowmo_sec", 0.42))

	_e._add_concert_gauge(leader, bonus_concert)
	leader["talent_charge"] = clampf(float(leader["talent_charge"]) + 25.0, 0.0, 100.0)
	leader["wind_cancel_timer"] = float(cfg.get("wind_cancel_window_sec", 0.55))

	var cds: Array = leader["art_cds"] as Array
	var best_idx: int = -1
	var best_cd: float = INF
	for i: int in range(cds.size()):
		var c: float = float(cds[i])
		if c > 0.01 and c < best_cd:
			best_cd = c
			best_idx = i
	if best_idx >= 0:
		cds[best_idx] = 0.0

	_e._start_hit_stop(slow_dur, 0.25)
	_e._emit_callout((leader["pos"] as Vector3) + Vector3(0.0, 1.65, 0.0), "极限闪避! +30合奏", "dodge", "#66FAFF")
	if _e._vfx != null:
		_e._vfx.spawn_wind_cancel_ring(leader["pos"] as Vector3)
	if _e._player_ctrl != null and _e._player_ctrl.has_method("add_combat_trauma"):
		_e._player_ctrl.call("add_combat_trauma", 0.30)

	var lpos: Vector3 = leader.get("pos", Vector3.ZERO) as Vector3
	var epos: Vector3 = enemy.get("pos", Vector3.ZERO) as Vector3
	var dir: Vector3 = _e._dodge_vel.normalized() if _e._dodge_vel.length_squared() > 0.001 else (lpos - epos).normalized()
	_e._enemies_helper.play_ally_action(leader, "dodge", dir, 0.42)
	_e._impact_flash = maxf(_e._impact_flash, 0.55)
	_e._play_audio_event("combo", 0.04, 0.5)


func trigger_assist_or_revive(ally_slot: int) -> Dictionary:
	if not _e._in_combat or _e._chain_attack_active:
		return {"ok": false, "reason": "not_ready"}
	if ally_slot < 0 or ally_slot >= _e._allies.size():
		return {"ok": false, "reason": "bad_slot"}
	if _e._concert_gauge < _e.CONCERT_BAR_COST:
		return {"ok": false, "reason": "insufficient_concert", "gauge": _e._concert_gauge}

	_e._concert_gauge = maxf(0.0, _e._concert_gauge - _e.CONCERT_BAR_COST)
	var tgt: Dictionary = _e._allies[ally_slot]
	var max_hp: int = maxi(1, int(tgt["max_hp"]))

	if not bool(tgt["alive"]) or int(tgt["hp"]) <= 0:
		var revive_hp: int = maxi(1, int(round(float(max_hp) * 0.45)))
		tgt["hp"] = 0
		var gained: int = apply_heal_to_ally(tgt, revive_hp, true)
		tgt["invuln_timer"] = 1.5
		_e._emit_callout((tgt["pos"] as Vector3) + Vector3(0.0, 1.75, 0.0), "合奏救援! +%d" % gained, "heal", "#74FFBE")
		_e._play_audio_event("heal", 0.04, 0.0)
		return {"ok": true, "mode": "revive", "slot": ally_slot, "hp_restored": gained}

	var cds: Array = tgt["art_cds"] as Array
	for ci: int in range(cds.size()):
		cds[ci] = 0.0
	var buffs: Array = tgt["buffs"] as Array
	buffs.append({"id": "assist_order", "stat": "atk_pct", "value": 0.25, "timer": 8.0})
	buffs.append({"id": "assist_guard", "stat": "def_pct", "value": 0.25, "timer": 8.0})
	var heal_amt: int = maxi(15, int(round(float(max_hp) * 0.25)))
	var h_gained: int = apply_heal_to_ally(tgt, heal_amt, false)
	_e._emit_callout((tgt["pos"] as Vector3) + Vector3(0.0, 1.75, 0.0), "合奏援护! 全技就绪", "heal", "#FFE37A")
	_e._play_audio_event("heal", 0.04, 0.0)
	return {"ok": true, "mode": "assist", "slot": ally_slot, "hp_restored": h_gained}


func trigger_concert_chain_attack() -> Dictionary:
	if not _e._in_combat or _e._chain_attack_active:
		return {"ok": false, "reason": "not_ready"}
	if _e._concert_gauge < _e.CONCERT_MAX - 0.01:
		return {"ok": false, "reason": "need_full_concert", "gauge": _e._concert_gauge}
	var tgt_e: Dictionary = _e._get_locked_enemy()
	if tgt_e.is_empty():
		return {"ok": false, "reason": "no_target"}

	_e._chain_order.clear()
	_e._chain_order.append(_e._leader_slot)
	for si: int in range(_e._allies.size()):
		if si != _e._leader_slot and bool(_e._allies[si]["alive"]):
			_e._chain_order.append(si)
	if not bool(_e._allies[_e._leader_slot]["alive"]):
		_e._chain_order.erase(_e._leader_slot)
	if _e._chain_order.is_empty():
		return {"ok": false, "reason": "no_alive_ally"}

	_e._concert_gauge = 0.0
	_e._chain_attack_active = true
	_e._chain_step_idx = 0
	_e._chain_total_damage = 0
	_e._chain_history.clear()

	if _e._player_ctrl != null and _e._player_ctrl.has_method("set_input_locked"):
		_e._player_ctrl.call("set_input_locked", true)

	var st: Dictionary = build_chain_state()
	_e.chain_attack_state_changed.emit(true, st)

	_e._was_cinema_active = true
	if _e._vfx != null and _e._vfx.has_method("set_cinema_clean_ground"):
		_e._vfx.call("set_cinema_clean_ground", true)
	if _e._monster_mgr != null and _e._monster_mgr.has_method("set_cinema_badge_fade"):
		_e._monster_mgr.call("set_cinema_badge_fade", true)

	var first_ally: Dictionary = _e._allies[_e._chain_order[0]]
	var a_pos: Vector3 = first_ally["pos"] as Vector3
	var e_pos: Vector3 = tgt_e["pos"] as Vector3
	_e._cinema_focus_world_pos = a_pos.lerp(e_pos, 0.52) + Vector3(0.0, 1.0, 0.0)
	if _e._player_ctrl != null and _e._player_ctrl.has_method("enter_cinema_camera"):
		_e._player_ctrl.call("enter_cinema_camera", a_pos, e_pos, 0)
	_e.cinema_state_changed.emit(true, _e._cinema_focus_world_pos)
	_e._play_audio_event("limit_burst", 0.02, 0.5)
	return {"ok": true, "chain_state": st}


func select_chain_attack_art(art_slot_idx: int) -> Dictionary:
	if not _e._in_combat or not _e._chain_attack_active:
		return {"ok": false, "reason": "not_in_chain"}
	if _e._chain_step_idx < 0 or _e._chain_step_idx >= _e._chain_order.size():
		return {"ok": false, "reason": "invalid_step"}

	var actor_slot: int = _e._chain_order[_e._chain_step_idx]
	var ally: Dictionary = _e._allies[actor_slot]
	var hid: String = str(ally["hero_id"])
	var arts_state: Dictionary = _e._rpg_state.get_hero_arts_state(hid)
	var active_slots: Array = arts_state.get("active_slots", []) as Array

	var clamped_slot: int = clampi(art_slot_idx, 0, 4)
	var art_id: String = ""
	if clamped_slot == 4:
		art_id = str(arts_state.get("talent_art", ""))
	elif clamped_slot < active_slots.size():
		art_id = str(active_slots[clamped_slot])
	if art_id.is_empty() and not active_slots.is_empty():
		art_id = str(active_slots[0])

	var mult: float = _e.CHAIN_STEP_MULTS[mini(_e._chain_step_idx, _e.CHAIN_STEP_MULTS.size() - 1)]
	var exec_res: Dictionary = execute_art_for_ally(ally, clamped_slot, art_id, true, mult)
	var step_dmg: int = int(exec_res.get("damage", 0))
	_e._chain_total_damage += step_dmg
	_e._chain_history.append({
		"step": _e._chain_step_idx + 1,
		"hero_id": hid,
		"name_zh": str(ally["name_zh"]),
		"art_name_zh": str(exec_res.get("art_name_zh", art_id)),
		"mult": mult,
		"damage": step_dmg,
	})

	_e._chain_step_idx += 1
	var finale_dmg: int = 0
	var finished: bool = (_e._chain_step_idx >= _e._chain_order.size()) or _e._all_enemies_dead()
	if finished:
		if not _e._all_enemies_dead():
			finale_dmg = _trigger_chain_finale_burst()
			_e._chain_total_damage += finale_dmg
		_e._chain_attack_active = false
		if _e._player_ctrl != null and _e._player_ctrl.has_method("set_input_locked"):
			_e._player_ctrl.call("set_input_locked", false)
		_e.chain_attack_state_changed.emit(false, build_chain_state())
		if finale_dmg > 0 and _e._vfx != null and _e._vfx.has_method("spawn_cinema_burst"):
			_e._vfx.call("spawn_cinema_burst", _e._encounter_anchor + Vector3(0.0, 0.9, 0.0), Color(1.0, 0.88, 0.42), 1.18)
		end_cinema_state()
		if finale_dmg > 0:
			_e._play_audio_event("resonance", 0.03, 1.0)
		if _e._all_enemies_dead():
			_e._finish_victory()
	else:
		_e.chain_attack_state_changed.emit(true, build_chain_state())
		if _e._vfx != null and _e._vfx.has_method("set_cinema_clean_ground"):
			_e._vfx.call("set_cinema_clean_ground", true)

	return {
		"ok": true,
		"step_damage": step_dmg,
		"finale_damage": finale_dmg,
		"total_damage": _e._chain_total_damage,
		"finished": finished,
		"chain_state": build_chain_state(),
	}


func _trigger_chain_finale_burst() -> int:
	var cfg: Dictionary = _e._get_combat_cfg()
	var def_k: float = float(cfg.get("def_k", 100.0))
	var sum_atk: float = 0.0
	for s: int in _e._chain_order:
		var st: Dictionary = _e._rpg_state.get_hero_stats(str(_e._allies[s]["hero_id"]))
		sum_atk += maxf(float(st.get("atk", 24)), float(st.get("mag", 20)))

	var burst_total: int = 0
	for e_rec: Dictionary in _e._enemies:
		if not bool(e_rec["alive"]):
			continue
		var dr: float = def_k / (def_k + maxf(0.0, float(e_rec.get("def", 12))))
		var dmg: int = maxi(40, int(round(sum_atk * (1.2 + 0.35 * float(_e._chain_history.size())) * dr)))
		_e._enemies_helper.apply_damage_to_enemy(e_rec, dmg, true)
		burst_total += dmg
		var epos: Vector3 = e_rec["pos"] as Vector3
		if _e._vfx != null:
			_e._vfx.spawn_wind_cancel_ring(epos)
			if _e._vfx.has_method("spawn_aoe_nova"):
				_e._vfx.call("spawn_aoe_nova", epos, 4.0, Color(1.0, 0.88, 0.40), "wind")
			else:
				_e._vfx.spawn_hit_burst(epos + Vector3(0.0, 1.0, 0.0), Color(1.0, 0.88, 0.42), 2.0)
		_e._emit_callout(epos + Vector3(0.0, 2.2, 0.0), "晨风合奏终曲! %d" % dmg, "resonance", "#FFE47A")

	if _e._player_ctrl != null and _e._player_ctrl.has_method("add_combat_trauma"):
		_e._player_ctrl.call("add_combat_trauma", 0.55)
	return burst_total


func build_chain_state() -> Dictionary:
	var cur_slot: int = -1
	var cur_hid: String = ""
	var mult: float = 1.5
	if _e._chain_attack_active and _e._chain_step_idx < _e._chain_order.size():
		cur_slot = _e._chain_order[_e._chain_step_idx]
		cur_hid = str(_e._allies[cur_slot]["hero_id"])
		mult = _e.CHAIN_STEP_MULTS[mini(_e._chain_step_idx, _e.CHAIN_STEP_MULTS.size() - 1)]
	return {
		"active": _e._chain_attack_active,
		"step_idx": _e._chain_step_idx,
		"total_steps": _e._chain_order.size(),
		"current_actor_slot": cur_slot,
		"current_hero_id": cur_hid,
		"dmg_mult": mult,
		"total_damage": _e._chain_total_damage,
		"history": _e._chain_history.duplicate(true),
	}


func end_cinema_state() -> void:
	if _e._vfx != null and _e._vfx.has_method("set_cinema_clean_ground"):
		_e._vfx.call("set_cinema_clean_ground", false)
	if _e._monster_mgr != null and _e._monster_mgr.has_method("set_cinema_badge_fade"):
		_e._monster_mgr.call("set_cinema_badge_fade", false)
	if _e._player_ctrl != null and _e._player_ctrl.has_method("exit_cinema_camera"):
		_e._player_ctrl.call("exit_cinema_camera")
	if _e._was_cinema_active:
		_e._was_cinema_active = false
		_e.cinema_state_changed.emit(false, Vector3.ZERO)


func use_combat_quick_item(quick_slot: int) -> Dictionary:
	if not _e._in_combat or _e._rpg_state == null:
		return {"ok": false, "reason": "not_in_combat"}
	var qitems: Array[String] = _e._rpg_state.get_quick_items()
	if quick_slot < 0 or quick_slot >= qitems.size():
		return {"ok": false, "reason": "bad_slot"}
	var item_id: String = qitems[quick_slot]
	if item_id.is_empty():
		return {"ok": false, "reason": "empty_slot"}
	if _e._rpg_state.get_item_count(item_id) <= 0:
		return {"ok": false, "reason": "out_of_stock"}

	var idef: Dictionary = _e._get_item_def(item_id)
	if not bool(idef.get("usable_in_combat", true)):
		return {"ok": false, "reason": "not_usable_in_combat"}

	var scope: String = str(idef.get("target_scope", "single_ally"))
	var eff: Dictionary = idef.get("effect", {}) as Dictionary
	var leader: Dictionary = _e._allies[_e._leader_slot]

	if scope == "single_enemy" or scope == "all_enemies":
		var tgt_e: Dictionary = _e._get_locked_enemy()
		if tgt_e.is_empty():
			return {"ok": false, "reason": "no_target"}
		if not _e._rpg_state.consume_item(item_id, 1):
			return {"ok": false, "reason": "consume_failed"}

		var elem: String = str(eff.get("element", "flame"))
		var base_pwr: float = float(eff.get("damage", eff.get("power", 85.0)))
		var combo_req: String = str(eff.get("combo_apply", ""))
		var cfg: Dictionary = _e._get_combat_cfg()
		var def_k: float = float(cfg.get("def_k", 100.0))

		var targets: Array[Dictionary] = []
		if scope == "all_enemies":
			for e_rec: Dictionary in _e._enemies:
				if bool(e_rec["alive"]):
					targets.append(e_rec)
		else:
			targets.append(tgt_e)

		var total_dmg: int = 0
		var burst_name: String = ""
		for e_tgt: Dictionary in targets:
			var dr: float = def_k / (def_k + maxf(0.0, float(e_tgt.get("def", 12))))
			var dmg: int = maxi(12, int(round(base_pwr * dr)))
			_e._enemies_helper.apply_damage_to_enemy(e_tgt, dmg, true)
			total_dmg += dmg
			var epos: Vector3 = e_tgt["pos"] as Vector3
			if _e._vfx != null:
				_e._vfx.spawn_hit_burst(epos + Vector3(0.0, 0.85, 0.0), _e._element_color(elem), 1.35)
			_e._emit_callout(epos + Vector3(0.0, 1.4, 0.0), "%s %d" % [str(idef.get("name_zh", item_id)), dmg], "damage", "#FF9A4D")
			if bool(e_tgt["alive"]) and not combo_req.is_empty():
				try_advance_combo(leader, e_tgt, combo_req, base_pwr * dr)
			if bool(e_tgt["alive"]):
				var b_res: String = try_elemental_windburst(leader, e_tgt, elem, 1.4, base_pwr * dr)
				if not b_res.is_empty():
					burst_name = b_res

		_e._add_concert_gauge(leader, float(eff.get("concert_gain", 12.0)))
		_e._play_audio_event("hit_heavy", 0.05, 0.0)
		if _e._all_enemies_dead():
			_e._finish_victory()
		return {"ok": true, "item_id": item_id, "damage": total_dmg, "windburst": burst_name}

	for a_sync: Dictionary in _e._allies:
		var shid: String = str(a_sync["hero_id"])
		var sst: Dictionary = _e._rpg_state.get_hero_stats(shid)
		var shp: int = clampi(int(sst.get("hp", int(a_sync["hp"]))), 0, int(a_sync["max_hp"]))
		a_sync["hp"] = shp
		a_sync["alive"] = shp > 0

	var target_hid: String = str(leader["hero_id"])
	if eff.get("revive", false):
		for a_rec: Dictionary in _e._allies:
			if not bool(a_rec["alive"]):
				target_hid = str(a_rec["hero_id"])
				break
	else:
		var low_r: float = 2.0
		for a_rec: Dictionary in _e._allies:
			if bool(a_rec["alive"]):
				var rr: float = float(a_rec["hp"]) / float(maxi(1, int(a_rec["max_hp"])))
				if rr < low_r:
					low_r = rr
					target_hid = str(a_rec["hero_id"])

	var use_res: Dictionary = _e._rpg_state.use_item(item_id, target_hid, true)
	if not bool(use_res.get("ok", false)):
		return use_res

	for a_rec: Dictionary in _e._allies:
		var hid: String = str(a_rec["hero_id"])
		var st: Dictionary = _e._rpg_state.get_hero_stats(hid)
		var new_hp: int = clampi(int(st.get("hp", int(a_rec["hp"]))), 0, int(a_rec["max_hp"]))
		var old_hp: int = int(a_rec["hp"])
		a_rec["hp"] = new_hp
		a_rec["alive"] = new_hp > 0
		if new_hp > old_hp:
			_e._emit_callout((a_rec["pos"] as Vector3) + Vector3(0.0, 1.45, 0.0), "+%d" % (new_hp - old_hp), "heal", "#66F2A6")
			if _e._vfx != null:
				_e._vfx.spawn_heal_pulse(a_rec["pos"] as Vector3)

	var c_gain: float = float(eff.get("concert_gain", 10.0))
	if c_gain > 0.0:
		_e._add_concert_gauge(leader, c_gain)
	var atk_b: float = float(eff.get("buff_atk_pct", 0.0))
	if atk_b > 0.0:
		(leader["buffs"] as Array).append({"id": item_id, "stat": "atk_pct", "value": atk_b, "timer": 12.0})

	_e._play_audio_event("heal", 0.04, -0.5)
	return {"ok": true, "item_id": item_id, "use_result": use_res}


# ============================================================================
# HUD Tactical Readiness, Buffs & Synergy Sub-Builders
# ============================================================================

func build_ally_tactical_readiness(ally: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _e._rpg_state == null:
		return out

	var hid: String = str(ally.get("hero_id", ""))
	if hid.is_empty():
		return out

	var arts_state: Dictionary = _e._rpg_state.get_hero_arts_state(hid)
	var active_slots: Array = arts_state.get("active_slots", []) as Array
	var cds: Array = ally.get("art_cds", []) as Array
	var alive: bool = bool(ally.get("alive", false))

	var by_role: Dictionary = {}
	for idx: int in range(mini(4, active_slots.size())):
		var aid: String = str(active_slots[idx])
		if aid.is_empty():
			continue
		var adef: Dictionary = _e._rpg_state.get_art_effective_data(hid, aid)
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


func build_ally_active_buffs(ally: Dictionary) -> Array[Dictionary]:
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


func evaluate_leader_art_synergy(art_snap: Dictionary, tgt_e: Dictionary) -> String:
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


func step_guest_ally(dt: float) -> void:
	if not bool(_e.get("_guest_ally_active")):
		return
	var guest_id: String = str(_e.get("_guest_ally_id")).strip_edges().to_lower()
	if guest_id.is_empty():
		return
	var tgt_e: Dictionary = _e._get_locked_enemy()
	if tgt_e.is_empty() or not bool(tgt_e.get("alive", false)):
		return

	var cur_pos: Vector3 = _e._guest_ally_pos
	var desired: Vector3 = _e._compute_guest_ally_desired_pos(tgt_e)
	var diff_xz := Vector2(desired.x - cur_pos.x, desired.z - cur_pos.z)
	var dist_move: float = diff_xz.length()
	var moving: bool = dist_move > 0.16
	var next_pos: Vector3 = cur_pos
	if moving:
		next_pos = cur_pos.move_toward(desired, 7.8 * dt)
		if _e._monster_mgr != null and _e._monster_mgr.has_method("resolve_combat_ground_y"):
			var gy: float = float(_e._monster_mgr.call("resolve_combat_ground_y", next_pos.x, next_pos.z, desired.y))
			if absf(gy - desired.y) <= 2.2:
				next_pos.y = gy
		_e._guest_ally_pos = next_pos

	var epos: Vector3 = tgt_e["pos"] as Vector3
	var to_t: Vector3 = epos - next_pos
	to_t.y = 0.0
	var aim_dir: Vector3 = to_t.normalized() if to_t.length_squared() > 0.001 else Vector3(0.0, 0.0, -1.0)
	_e._guest_ally_forward = aim_dir

	if float(_e._guest_ally_firing_timer) > 0.0:
		_e._guest_ally_firing_timer = maxf(0.0, float(_e._guest_ally_firing_timer) - dt)
		_e._sync_guest_telemetry_snapshot()

	var actor: BattleSpriteActor = _e._guest_ally_actor
	if actor != null and is_instance_valid(actor):
		_e._set_n3d_pos(actor, next_pos)
		actor.set_facing_dir(aim_dir)
		actor.set_motion_state("walk" if moving else "idle", Vector3.ZERO)
		actor.set_silhouette_suppressed(true)

	var timer: float = float(_e._guest_ally_timer) - dt
	if timer > 0.0:
		_e._guest_ally_timer = timer
		return

	_e._guest_ally_timer = _e._rng.randf_range(3.0, 3.8)
	_e._guest_ally_firing_timer = 0.75
	_e._guest_ally_last_shot_time_sec = float(_e._combat_time_sec)
	if actor != null and is_instance_valid(actor):
		actor.set_facing_dir(aim_dir)
		actor.play_attack(aim_dir, 0.75, "shoot")
	if _e._vfx != null and _e._vfx.has_method("spawn_thunder_crossbow_bolt"):
		_e._vfx.call("spawn_thunder_crossbow_bolt", next_pos, epos, 1.05)
	_e._play_audio_event("resonance", 0.08, -3.5)

	var base_dmg: int = _e._rng.randi_range(21, 32)
	var combo_stage: String = str(tgt_e.get("combo_stage", ""))
	if combo_stage == "break":
		base_dmg = clampi(int(round(float(base_dmg) * 1.08)), 22, 34)
	elif combo_stage == "topple" or combo_stage == "gale_shatter":
		base_dmg = clampi(int(round(float(base_dmg) * 1.14)), 24, 34)
	var dmg: int = clampi(base_dmg, 20, 34)

	_e._enemies_helper.apply_damage_to_enemy(tgt_e, dmg, true)
	_e._guest_ally_shots_fired += 1
	_e._guest_ally_total_damage += dmg
	_e._sync_guest_telemetry_snapshot()

	var eh: float = _e._get_enemy_visual_h(tgt_e)
	_e._emit_callout(next_pos + Vector3(0.0, 1.92, 0.0), "凯伊 · 雷矢援护", "assist", "#55EEFF", "wind", "assist")
	_e._emit_callout(epos + Vector3(0.0, eh * 0.62, 0.0), "%d" % dmg, "damage", "#FFE866")

	if bool(tgt_e.get("alive", false)):
		_e._enemies_helper.trigger_enemy_hit_flash(tgt_e, Color(0.32, 0.92, 1.0), 0.14)
		_e._enemies_helper.trigger_enemy_hit_shake(tgt_e, 0.09, 0.14)
		# Modest break / stagger pressure
		if bool(tgt_e.get("normal_windup_active", false)):
			tgt_e["normal_windup_elapsed"] = maxf(0.0, float(tgt_e.get("normal_windup_elapsed", 0.0)) - 0.18)
		var g_break: float = float(tgt_e.get("guest_break_meter", 0.0)) + 0.42
		if combo_stage.is_empty():
			if g_break >= 1.0:
				tgt_e["guest_break_meter"] = 0.0
				var durs: Dictionary = _e._get_combat_cfg().get("combo_stage_durations", {}) as Dictionary
				var b_dur: float = float(durs.get("break", 8.0))
				tgt_e["combo_stage"] = "break"
				tgt_e["combo_timer"] = b_dur
				tgt_e["combo_max_timer"] = b_dur
				_e._emit_callout(epos + Vector3(0.0, eh * 0.80, 0.0), "凯伊 · 雷矢破衡!", "combo", "#66D9FF")
			else:
				tgt_e["guest_break_meter"] = g_break
		else:
			tgt_e["combo_timer"] = minf(float(tgt_e.get("combo_max_timer", 8.0)), float(tgt_e.get("combo_timer", 0.0)) + 0.65)
