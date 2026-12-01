extends R39RPGState
class_name R40RPGState

## Round 40 Chapter 1 ("断路之税与古磨坊异动") RPG State, Out-of-Combat Auto-Recovery,
## Wind-Seal Stage 1 Awakening & 7-Hub Waystone Registry.
## - Loads `res://data/round40/r40_rpg_database.json` (`r40_ch1_wind_seal_v1`).
## - Implements Xenoblade-style out-of-combat auto-recovery (`step_out_of_combat_recovery`,
##   `is_party_full_hp`, `ensure_post_combat_revive`) across all 4 heroes (active + reserve).
## - Implements Chapter 1 Wind-Seal Stage 1 awakening (`unlock_wind_seal_stage`,
##   `get_wind_seal_stage`) granting Aren +8% Crit, +6 AGI & Art `art_aren_gale_flash`.
## - Implements chained Main Quests (`prereq_quest_id` auto-activation on turn-in),
##   `inspect_landmark` quest tracking, 7-hub Waystone fast-travel registry, and v1/v2/v3 save/load.

signal wind_seal_awakened(stage: int, info: Dictionary)
signal party_auto_recovered(info: Dictionary)

const R40_DB_PATH: String = "res://data/round40/r40_rpg_database.json"
const R40_SAVE_VERSION: int = 3

const R40_OOC_DEFAULT_DELAY_SEC: float = 0.50
const R40_OOC_DEFAULT_HP_PCT_PER_SEC: float = 0.24
const R40_POST_COMBAT_REVIVE_PCT: float = 0.35

const R40_MAIN_CHAIN_ORDER: Array[String] = [
	"q_main_windbell_journey",
	"q_main_ch1_east_escort",
	"q_main_ch1_west_mill_ruin",
	"q_main_ch1_siphon_boss",
	"q_main_ch1_report_morris",
]

const R40_WAYSTONE_ORDER: Array[String] = [
	"waystone_town_plaza",
	"waystone_harbor_market",
	"waystone_north_outskirts",
	"waystone_east_gate",
	"waystone_west_mill",
	"waystone_emerald_highlands",
	"waystone_south_bay",
]

var _wind_seal_stage: int = 0
var _waystones_db: Dictionary = {}
var _waystone_order: Array[String] = []
var _discovered_waystones: Dictionary = {}

var _ooc_idle_sec: float = 0.0
var _ooc_hp_frac: Dictionary = {}
var _ooc_recovering: bool = false
var _ooc_was_not_full: bool = false
var _cached_full_hp: bool = true
var _full_hp_dirty: bool = true
var _ooc_idle_snap: Dictionary = {}
var _ooc_idle_snap_delay: float = -1.0
var _ooc_idle_snap_rate: float = -1.0


# ============================================================================
# Lifecycle & Database Loading
# ============================================================================

func setup(db_path: String = R40_DB_PATH) -> bool:
	var target_path: String = db_path
	if (
		target_path.is_empty()
		or target_path == DEFAULT_DB_PATH
		or target_path == R37_DB_PATH
		or target_path == R38_DB_PATH
		or target_path == R39_DB_PATH
	):
		if FileAccess.file_exists(R40_DB_PATH) or FileAccess.file_exists(ProjectSettings.globalize_path(R40_DB_PATH)):
			target_path = R40_DB_PATH

	var ok: bool = super.setup(target_path)
	if ok:
		_load_r40_tables()
		_init_r40_state_for_new_game()
	else:
		_waystones_db.clear()
		_waystone_order.clear()
		_discovered_waystones.clear()
	return ok


func _load_r40_tables() -> void:
	# Reorder _quest_order so Main Story Chain sits in canonical progression order
	var new_order: Array[String] = []
	for mq_id: String in R40_MAIN_CHAIN_ORDER:
		if _quests_db.has(mq_id) and not new_order.has(mq_id):
			new_order.append(mq_id)
	var extra_mains: Array[String] = []
	var side_keys: Array[String] = []
	for q_var: Variant in _quests_db.keys():
		var qid: String = str(q_var)
		if new_order.has(qid):
			continue
		var qdef: Dictionary = _quests_db[qid] as Dictionary
		if String(qdef.get("quest_type", "side")) == "main":
			extra_mains.append(qid)
		else:
			side_keys.append(qid)
	extra_mains.sort()
	side_keys.sort()
	for em: String in extra_mains:
		new_order.append(em)
	for sk: String in side_keys:
		new_order.append(sk)
	_quest_order = new_order

	var raw_ws: Variant = _db.get("waystones", {})
	_waystones_db = (raw_ws as Dictionary).duplicate(true) if (raw_ws is Dictionary) else {}
	_waystone_order.clear()
	for wid: String in R40_WAYSTONE_ORDER:
		if _waystones_db.has(wid):
			_waystone_order.append(wid)
	var extra_ws: Array[String] = _sorted_dict_keys(_waystones_db)
	for ewid: String in extra_ws:
		if not _waystone_order.has(ewid):
			_waystone_order.append(ewid)


func reset_new_game() -> void:
	_wind_seal_stage = 0
	_ooc_idle_sec = 0.0
	_ooc_hp_frac.clear()
	_ooc_recovering = false
	_ooc_was_not_full = false
	_full_hp_dirty = true
	super.reset_new_game()
	_init_r40_state_for_new_game()


func _init_quest_state_for_new_game() -> void:
	super._init_quest_state_for_new_game()
	for qid: String in _quest_order:
		var qdef: Dictionary = _quests_db.get(qid, {}) as Dictionary
		var prereq: String = String(qdef.get("prereq_quest_id", ""))
		if not prereq.is_empty():
			_quest_states[qid] = "locked"
			_quest_progress.erase(qid)
	state_changed.emit("quests")
	tracked_quest_changed.emit(get_tracked_quest_snapshot())


func _init_r40_state_for_new_game() -> void:
	_wind_seal_stage = 0
	_ooc_idle_sec = 0.0
	_ooc_hp_frac.clear()
	_ooc_recovering = false
	_ooc_was_not_full = false

	_discovered_waystones.clear()
	for wid: String in _waystone_order:
		var wdef: Dictionary = _waystones_db[wid] as Dictionary
		_discovered_waystones[wid] = bool(wdef.get("unlocked_by_default", true))

	# Guard against art_aren_gale_flash unlocking before Wind-Seal Stage 1
	if _heroes.has("aren"):
		var aren: Dictionary = _heroes["aren"] as Dictionary
		var unl: Array[String] = _to_string_array(aren.get("unlocked_arts", []))
		if unl.has("art_aren_gale_flash"):
			unl.erase("art_aren_gale_flash")
			aren["unlocked_arts"] = unl
		var active: Array[String] = _to_string_array(aren.get("active_arts", ["", "", "", ""]))
		for i: int in range(active.size()):
			if active[i] == "art_aren_gale_flash":
				active[i] = ""
		aren["active_arts"] = active
		_rebuild_hero_modifiers("aren")
		var max_hp: int = _compute_stat_int("aren", "max_hp")
		aren["hp"] = clampi(int(aren.get("hp", max_hp)), 0, max_hp)

	_init_quest_state_for_new_game()
	_full_hp_dirty = true
	state_changed.emit("waystones")


# ============================================================================
# Fix #4: Xenoblade-Style Out-of-Combat Auto-Recovery & Post-Combat Revive
# ============================================================================

func _recompute_party_full_hp() -> bool:
	for hid: String in _hero_order:
		var hero: Dictionary = _heroes.get(hid, {}) as Dictionary
		var max_hp: int = _compute_stat_int(hid, "max_hp")
		if int(hero.get("hp", max_hp)) < max_hp:
			return false
	return true


func is_party_full_hp() -> bool:
	if _full_hp_dirty:
		_cached_full_hp = _recompute_party_full_hp()
		_full_hp_dirty = false
	return _cached_full_hp


func set_hero_hp(hero_id: String, new_hp: int) -> void:
	super.set_hero_hp(hero_id, new_hp)
	_full_hp_dirty = true


func heal_hero(hero_id: String, amount: int, allow_revive: bool = false) -> int:
	var gained: int = super.heal_hero(hero_id, amount, allow_revive)
	if gained > 0:
		_full_hp_dirty = true
	return gained


func full_restore_party() -> void:
	super.full_restore_party()
	_cached_full_hp = true
	_full_hp_dirty = false
	_ooc_idle_sec = 0.0
	_ooc_hp_frac.clear()
	_ooc_recovering = false
	_ooc_was_not_full = false


func _compute_party_hp_ratio() -> float:
	var sum_hp: int = 0
	var sum_max: int = 0
	for hid: String in _hero_order:
		var hero: Dictionary = _heroes.get(hid, {}) as Dictionary
		var max_hp: int = _compute_stat_int(hid, "max_hp")
		var cur_hp: int = clampi(int(hero.get("hp", max_hp)), 0, max_hp)
		sum_hp += cur_hp
		sum_max += max_hp
	if sum_max <= 0:
		return 1.0
	return clampf(float(sum_hp) / float(sum_max), 0.0, 1.0)


func ensure_post_combat_revive(min_pct: float = R40_POST_COMBAT_REVIVE_PCT) -> int:
	var cfg_pct: float = float(_combat_config.get("post_combat_revive_hp_pct", min_pct))
	var eff_pct: float = clampf(min_pct if min_pct > 0.0 else cfg_pct, 0.01, 1.0)
	var revived_cnt: int = 0
	for hid: String in _hero_order:
		var hero: Dictionary = _heroes[hid] as Dictionary
		var max_hp: int = _compute_stat_int(hid, "max_hp")
		var cur_hp: int = int(hero.get("hp", 0))
		if cur_hp <= 0:
			var rev_hp: int = clampi(int(ceil(float(max_hp) * eff_pct)), 1, max_hp)
			hero["hp"] = rev_hp
			revived_cnt += 1

	_ooc_idle_sec = 0.0
	_ooc_hp_frac.clear()
	_ooc_recovering = false
	_full_hp_dirty = true
	_ooc_was_not_full = not is_party_full_hp()

	if revived_cnt > 0:
		state_changed.emit("party")
	return revived_cnt


func step_out_of_combat_recovery(dt: float, in_combat: bool) -> Dictionary:
	if not in_combat and not _ooc_recovering and not _ooc_was_not_full and is_party_full_hp():
		var idle_delay: float = maxf(0.0, float(_combat_config.get("out_of_combat_regen_delay_sec", R40_OOC_DEFAULT_DELAY_SEC)))
		var idle_rate: float = maxf(0.01, float(_combat_config.get("out_of_combat_hp_pct_per_sec", R40_OOC_DEFAULT_HP_PCT_PER_SEC)))
		if _ooc_idle_snap.is_empty() or _ooc_idle_snap_delay != idle_delay or _ooc_idle_snap_rate != idle_rate:
			_ooc_idle_snap_delay = idle_delay
			_ooc_idle_snap_rate = idle_rate
			_ooc_idle_snap = {
				"recovering": false,
				"active": false,
				"in_combat": false,
				"all_full": true,
				"idle_sec": 0.0,
				"delay_sec": idle_delay,
				"hp_pct_per_sec": idle_rate,
				"party_hp_ratio": 1.0,
				"healed_total": 0,
				"just_completed": false,
			}
		return _ooc_idle_snap

	var delay_sec: float = maxf(0.0, float(_combat_config.get("out_of_combat_regen_delay_sec", R40_OOC_DEFAULT_DELAY_SEC)))
	var rate_pct: float = maxf(0.01, float(_combat_config.get("out_of_combat_hp_pct_per_sec", R40_OOC_DEFAULT_HP_PCT_PER_SEC)))

	if in_combat:
		_ooc_idle_sec = 0.0
		_ooc_hp_frac.clear()
		_ooc_recovering = false
		_ooc_was_not_full = not is_party_full_hp()
		return {
			"recovering": false,
			"active": false,
			"in_combat": true,
			"all_full": not _ooc_was_not_full,
			"idle_sec": 0.0,
			"delay_sec": delay_sec,
			"hp_pct_per_sec": rate_pct,
			"party_hp_ratio": _compute_party_hp_ratio(),
			"healed_total": 0,
			"just_completed": false,
		}

	if is_party_full_hp():
		var just_done: bool = _ooc_recovering or _ooc_was_not_full
		_ooc_recovering = false
		_ooc_hp_frac.clear()
		_ooc_idle_sec = 0.0
		if _ooc_was_not_full:
			_ooc_was_not_full = false
			party_auto_recovered.emit({
				"all_full": true,
				"party_hp_ratio": 1.0,
				"healed_total": 0,
			})
		return {
			"recovering": false,
			"active": false,
			"in_combat": false,
			"all_full": true,
			"idle_sec": 0.0,
			"delay_sec": delay_sec,
			"hp_pct_per_sec": rate_pct,
			"party_hp_ratio": 1.0,
			"healed_total": 0,
			"just_completed": just_done,
		}

	_ooc_was_not_full = true
	var safe_dt: float = maxf(0.0, dt)
	var prev_idle: float = _ooc_idle_sec
	_ooc_idle_sec += safe_dt

	if _ooc_idle_sec < delay_sec:
		_ooc_recovering = false
		return {
			"recovering": false,
			"active": false,
			"in_combat": false,
			"all_full": false,
			"idle_sec": _ooc_idle_sec,
			"delay_sec": delay_sec,
			"hp_pct_per_sec": rate_pct,
			"party_hp_ratio": _compute_party_hp_ratio(),
			"healed_total": 0,
			"just_completed": false,
		}

	_ooc_recovering = true
	var regen_dt: float = maxf(0.0, _ooc_idle_sec - delay_sec) if prev_idle < delay_sec else safe_dt
	var any_int_hp_changed: bool = false
	var healed_total: int = 0

	for hid: String in _hero_order:
		var hero: Dictionary = _heroes[hid] as Dictionary
		var max_hp: int = _compute_stat_int(hid, "max_hp")
		var cur_hp: int = int(hero.get("hp", max_hp))
		if cur_hp >= max_hp:
			_ooc_hp_frac.erase(hid)
			continue

		if cur_hp <= 0:
			cur_hp = 1
			hero["hp"] = 1
			any_int_hp_changed = true
			healed_total += 1

		if regen_dt > 0.0:
			var acc: float = float(_ooc_hp_frac.get(hid, 0.0)) + float(max_hp) * rate_pct * regen_dt
			var int_add: int = int(floor(acc))
			acc -= float(int_add)
			if int_add > 0:
				var next_hp: int = mini(max_hp, cur_hp + int_add)
				var delta_hp: int = next_hp - cur_hp
				if delta_hp > 0:
					hero["hp"] = next_hp
					any_int_hp_changed = true
					healed_total += delta_hp
				if next_hp >= max_hp:
					acc = 0.0
			_ooc_hp_frac[hid] = acc

	if any_int_hp_changed:
		_full_hp_dirty = true
		state_changed.emit("party")

	var full_after: bool = is_party_full_hp()
	var just_completed: bool = false
	if full_after:
		_ooc_recovering = false
		_ooc_hp_frac.clear()
		if _ooc_was_not_full:
			_ooc_was_not_full = false
			just_completed = true
			party_auto_recovered.emit({
				"all_full": true,
				"party_hp_ratio": 1.0,
				"healed_total": healed_total,
			})

	return {
		"recovering": not full_after,
		"active": not full_after,
		"in_combat": false,
		"all_full": full_after,
		"idle_sec": _ooc_idle_sec,
		"delay_sec": delay_sec,
		"hp_pct_per_sec": rate_pct,
		"party_hp_ratio": _compute_party_hp_ratio(),
		"healed_total": healed_total,
		"just_completed": just_completed,
	}


# ============================================================================
# Chapter 1 Wind-Seal Stage 1 Awakening
# ============================================================================

func get_wind_seal_stage() -> int:
	return _wind_seal_stage


func _rebuild_hero_modifiers(hero_id: String) -> void:
	super._rebuild_hero_modifiers(hero_id)
	_full_hp_dirty = true
	if hero_id == "aren" and _wind_seal_stage >= 1:
		var mods: Array[Dictionary] = _to_dict_array(_hero_mods.get(hero_id, []))
		mods.append({
			"source": "wind_seal:stage_1",
			"stat": "crit",
			"kind": "flat",
			"value": 0.08,
		})
		mods.append({
			"source": "wind_seal:stage_1",
			"stat": "agi",
			"kind": "flat",
			"value": 6.0,
		})
		_hero_mods[hero_id] = mods


func unlock_wind_seal_stage(stage: int) -> Dictionary:
	var target_stage: int = maxi(0, stage)
	if target_stage <= 0:
		return {"ok": false, "reason": "invalid_stage", "stage": _wind_seal_stage}

	var prev_stage: int = _wind_seal_stage
	var newly_unlocked: bool = (target_stage > prev_stage)
	_wind_seal_stage = maxi(_wind_seal_stage, target_stage)

	var art_unlocked_now: bool = false
	var equipped_slot: int = -1
	if _wind_seal_stage >= 1 and _heroes.has("aren"):
		var aren: Dictionary = _heroes["aren"] as Dictionary
		if _arts_db.has("art_aren_gale_flash"):
			var unlocked_arts: Array[String] = _to_string_array(aren.get("unlocked_arts", []))
			if not unlocked_arts.has("art_aren_gale_flash"):
				unlocked_arts.append("art_aren_gale_flash")
				aren["unlocked_arts"] = unlocked_arts
				art_unlocked_now = true

			var art_lvs: Dictionary = aren.get("art_levels", {}) as Dictionary
			if not art_lvs.has("art_aren_gale_flash"):
				art_lvs["art_aren_gale_flash"] = 1
				aren["art_levels"] = art_lvs

			var active_slots: Array[String] = _to_string_array(aren.get("active_arts", ["", "", "", ""]))
			while active_slots.size() < MAX_ACTIVE_ARTS:
				active_slots.append("")
			if not active_slots.has("art_aren_gale_flash"):
				if active_slots[3] == "":
					active_slots[3] = "art_aren_gale_flash"
					aren["active_arts"] = active_slots
					equipped_slot = 3
				else:
					var empty_idx: int = active_slots.find("")
					if empty_idx >= 0:
						active_slots[empty_idx] = "art_aren_gale_flash"
						aren["active_arts"] = active_slots
						equipped_slot = empty_idx

		_rebuild_hero_modifiers("aren")

	var info: Dictionary = {
		"ok": true,
		"stage": _wind_seal_stage,
		"prev_stage": prev_stage,
		"newly_unlocked": newly_unlocked,
		"title_zh": "源初风印 · 一阶：听风之纹",
		"subtitle_zh": "艾伦永久暴击 +8%、敏捷 +6，解锁专属风印战技【朔风一闪】",
		"crit_bonus": 0.08 if _wind_seal_stage >= 1 else 0.0,
		"agi_bonus": 6 if _wind_seal_stage >= 1 else 0,
		"unlocked_art_id": "art_aren_gale_flash" if _wind_seal_stage >= 1 else "",
		"art_unlocked_now": art_unlocked_now,
		"equipped_slot": equipped_slot,
	}

	if newly_unlocked:
		state_changed.emit("stats")
		state_changed.emit("arts")
		state_changed.emit("wind_seal")
		wind_seal_awakened.emit(_wind_seal_stage, info)
		toast_requested.emit("觉醒【源初风印 · 一阶：听风之纹】！艾伦解锁「朔风一闪」", "quest")

	return info


# ============================================================================
# Chained Chapter 1 Quests & Landmark Inspection
# ============================================================================

func inspect_landmark(landmark_id: String) -> Array[String]:
	if landmark_id.is_empty():
		return []
	return notify_quest_event("inspect_landmark", landmark_id, 1)


func get_quest_progress(qid: String) -> Dictionary:
	var snap: Dictionary = super.get_quest_progress(qid)
	if snap.is_empty():
		return snap
	var qdef: Dictionary = _quests_db.get(qid, {}) as Dictionary
	var prereq: String = String(qdef.get("prereq_quest_id", ""))
	var st: String = String(snap.get("status", "available"))
	snap["prereq_quest_id"] = prereq
	snap["locked"] = (st == "locked")
	if not prereq.is_empty() and _quests_db.has(prereq):
		var ptitle: String = String((_quests_db[prereq] as Dictionary).get("title_zh", prereq))
		snap["prereq_title_zh"] = ptitle
		if st == "locked":
			snap["progress_label"] = "需先完成：%s" % ptitle
	return snap


func accept_quest(qid: String) -> Dictionary:
	if not _quests_db.has(qid):
		return {"ok": false, "reason": "unknown_quest", "quest_id": qid}
	if get_quest_status(qid) == "locked":
		var qdef: Dictionary = _quests_db[qid] as Dictionary
		var prereq: String = String(qdef.get("prereq_quest_id", ""))
		if not prereq.is_empty() and get_quest_status(prereq) != "completed":
			return {
				"ok": false,
				"reason": "prereq_locked",
				"quest_id": qid,
				"prereq_quest_id": prereq,
			}
		_quest_states[qid] = "available"
	return super.accept_quest(qid)


func turnin_quest(qid: String) -> Dictionary:
	var res: Dictionary = super.turnin_quest(qid)
	if not bool(res.get("ok", false)):
		return res

	var qdef: Dictionary = _quests_db.get(qid, {}) as Dictionary
	var rew: Dictionary = qdef.get("rewards", {}) as Dictionary
	var seal_stage: int = int(rew.get("wind_seal_stage", 0))
	if seal_stage > _wind_seal_stage:
		res["wind_seal_info"] = unlock_wind_seal_stage(seal_stage)

	var activated_quests: Array[String] = []
	for dep_qid: String in _quest_order:
		var dep_def: Dictionary = _quests_db.get(dep_qid, {}) as Dictionary
		if String(dep_def.get("prereq_quest_id", "")) != qid:
			continue
		var dep_st: String = get_quest_status(dep_qid)
		if dep_st == "locked" or dep_st == "available":
			_quest_states[dep_qid] = "active"
			_quest_progress[dep_qid] = _make_blank_progress(dep_def)
			_evaluate_quest_readiness(dep_qid)
			var final_dep_st: String = String(_quest_states[dep_qid])
			activated_quests.append(dep_qid)
			_tracked_quest_id = dep_qid
			quest_updated.emit(dep_qid, final_dep_st)
			toast_requested.emit("开启主线任务：%s" % String(dep_def.get("title_zh", dep_qid)), "quest")

	if not activated_quests.is_empty():
		state_changed.emit("quests")
		tracked_quest_changed.emit(get_tracked_quest_snapshot())

	res["activated_quests"] = activated_quests
	res["next_tracked_quest_id"] = _tracked_quest_id
	return res


func _does_objective_match(obj: Dictionary, event_kind: String, key: String) -> bool:
	if super._does_objective_match(obj, event_kind, key):
		return true
	var alt_v: Variant = obj.get("alt_event", null)
	if alt_v is Dictionary:
		var alt_d: Dictionary = alt_v as Dictionary
		if String(alt_d.get("kind", "")) == event_kind:
			var alt_tgt: String = String(alt_d.get("target_id", ""))
			if alt_tgt.is_empty():
				return true
			if alt_tgt.contains("|"):
				for part: String in alt_tgt.split("|"):
					if part == key:
						return true
				return false
			return alt_tgt == key
	return false


# ============================================================================
# 7-Hub Waystone Fast-Travel Registry
# ============================================================================

func get_waystones() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for wid: String in _waystone_order:
		var wdef: Dictionary = (_waystones_db.get(wid, {}) as Dictionary).duplicate(true)
		if wdef.is_empty():
			continue
		var unlocked: bool = bool(_discovered_waystones.get(wid, bool(wdef.get("unlocked_by_default", true))))
		wdef["id"] = wid
		wdef["unlocked"] = unlocked
		wdef["discovered"] = unlocked
		out.append(wdef)
	return out


func discover_waystone(wid: String) -> bool:
	if not _waystones_db.has(wid):
		return false
	if not bool(_discovered_waystones.get(wid, false)):
		_discovered_waystones[wid] = true
		var wdef: Dictionary = _waystones_db[wid] as Dictionary
		toast_requested.emit("发现传世路碑：%s" % String(wdef.get("name_zh", wid)), "waystone")
		state_changed.emit("waystones")
	return true


# ============================================================================
# Atomic Save / Load (Supports v1, v2, and R40 v3)
# ============================================================================

func capture_state() -> Dictionary:
	var state: Dictionary = super.capture_state()
	state["version"] = R40_SAVE_VERSION
	state["wind_seal_stage"] = _wind_seal_stage
	state["discovered_waystones"] = _discovered_waystones.duplicate(true)
	return state


func apply_state(data: Dictionary) -> bool:
	if data.is_empty():
		return false
	var ver: int = int(data.get("version", 0))
	if ver <= 0 or ver > R40_SAVE_VERSION:
		return false
	if not (data.get("heroes", null) is Dictionary):
		return false

	var base_data: Dictionary = data.duplicate(false)
	base_data["version"] = mini(ver, R39_SAVE_VERSION)
	if not super.apply_state(base_data):
		return false

	_wind_seal_stage = maxi(0, int(data.get("wind_seal_stage", 0)))

	# Restore waystones (defaults + saved flags)
	_discovered_waystones.clear()
	var saved_ws: Variant = data.get("discovered_waystones", {})
	var saved_ws_dict: Dictionary = saved_ws as Dictionary if (saved_ws is Dictionary) else {}
	for wid: String in _waystone_order:
		var wdef: Dictionary = _waystones_db[wid] as Dictionary
		var def_unl: bool = bool(wdef.get("unlocked_by_default", true))
		_discovered_waystones[wid] = def_unl or bool(saved_ws_dict.get(wid, false))

	# Preserve "locked" quest states & safely migrate v1/v2 saves
	if data.has("quest_states") and (data.get("quest_states") is Dictionary):
		var saved_qs: Dictionary = data.get("quest_states", {}) as Dictionary
		for qid: String in _quest_order:
			var qdef: Dictionary = _quests_db[qid] as Dictionary
			var prereq: String = String(qdef.get("prereq_quest_id", ""))
			if saved_qs.has(qid):
				if str(saved_qs[qid]) == "locked":
					_quest_states[qid] = "locked"
					_quest_progress.erase(qid)
			elif not prereq.is_empty():
				if get_quest_status(prereq) == "completed" and String(qdef.get("quest_type", "side")) == "main":
					_quest_states[qid] = "active"
					_quest_progress[qid] = _make_blank_progress(qdef)
				else:
					_quest_states[qid] = "locked"
					_quest_progress.erase(qid)

		if _tracked_quest_id.is_empty() or get_quest_status(_tracked_quest_id) in ["completed", "locked"]:
			_tracked_quest_id = _pick_next_tracked_quest("")

	# Re-apply Wind-Seal Stage 1 buffs & art unlock cleanly
	if _heroes.has("aren"):
		var aren: Dictionary = _heroes["aren"] as Dictionary
		var old_hp: int = int(aren.get("hp", 1))
		var unl: Array[String] = _to_string_array(aren.get("unlocked_arts", []))
		if _wind_seal_stage >= 1 and _arts_db.has("art_aren_gale_flash"):
			if not unl.has("art_aren_gale_flash"):
				unl.append("art_aren_gale_flash")
				aren["unlocked_arts"] = unl
			var art_lvs: Dictionary = aren.get("art_levels", {}) as Dictionary
			if not art_lvs.has("art_aren_gale_flash"):
				art_lvs["art_aren_gale_flash"] = 1
				aren["art_levels"] = art_lvs
		elif _wind_seal_stage < 1 and unl.has("art_aren_gale_flash"):
			unl.erase("art_aren_gale_flash")
			aren["unlocked_arts"] = unl
		_rebuild_hero_modifiers("aren")
		var max_hp: int = _compute_stat_int("aren", "max_hp")
		aren["hp"] = clampi(old_hp, 0, max_hp)

	_ooc_idle_sec = 0.0
	_ooc_hp_frac.clear()
	_ooc_recovering = false
	_full_hp_dirty = true
	_ooc_was_not_full = not is_party_full_hp()

	state_changed.emit("quests")
	state_changed.emit("waystones")
	state_changed.emit("wind_seal")
	tracked_quest_changed.emit(get_tracked_quest_snapshot())
	return true


func load_save(path: String = "user://windbell_r35_save_0.json") -> Dictionary:
	var candidates: Array[String] = [path, path + ".bak"]
	for idx: int in range(candidates.size()):
		var abs_p: String = _resolve_fs_path(candidates[idx])
		if not FileAccess.file_exists(abs_p):
			continue
		var raw: String = FileAccess.get_file_as_string(abs_p)
		if raw.is_empty():
			continue
		var j: JSON = JSON.new()
		if j.parse(raw) != OK or not (j.data is Dictionary):
			continue
		var data: Dictionary = j.data as Dictionary
		var ver: int = int(data.get("version", 0))
		if ver <= 0 or ver > R40_SAVE_VERSION:
			continue
		if not (data.get("heroes", null) is Dictionary):
			continue
		data["version"] = ver
		if apply_state(data):
			var out: Dictionary = data.duplicate(true)
			out["ok"] = true
			out["used_backup"] = (idx == 1)
			return out
	return {}


func _pick_next_tracked_quest(exclude_qid: String) -> String:
	for st_target: String in ["ready", "active"]:
		for qid: String in _quest_order:
			if qid == exclude_qid:
				continue
			if String(_quest_states.get(qid, "")) == st_target:
				return qid
	return ""


# ============================================================================
# Diagnostics
# ============================================================================

func get_r40_state_diagnostics() -> Dictionary:
	var grouped: Dictionary = get_all_quests_grouped()
	var locked_cnt: int = 0
	for qid: String in _quest_order:
		if get_quest_status(qid) == "locked":
			locked_cnt += 1
	var unlocked_ws: int = 0
	for wid: String in _waystone_order:
		if bool(_discovered_waystones.get(wid, false)):
			unlocked_ws += 1
	return {
		"schema_version": String(_db.get("schema_version", "")),
		"save_version": R40_SAVE_VERSION,
		"items_count": _items_db.size(),
		"equipment_count": _equipment_db.size(),
		"gems_count": _chime_gems_db.size(),
		"recipes_count": _alchemy_recipes_db.size(),
		"chests_count": _chest_rewards_db.size(),
		"enemies_count": _enemies_db.size(),
		"quests_count": _quests_db.size(),
		"quests_locked": locked_cnt,
		"quests_active": (grouped.get("active", []) as Array).size(),
		"quests_ready": (grouped.get("ready", []) as Array).size(),
		"quests_completed": (grouped.get("completed", []) as Array).size(),
		"waystones_total": _waystone_order.size(),
		"waystones_unlocked": unlocked_ws,
		"wind_seal_stage": _wind_seal_stage,
		"aren_gale_flash_unlocked": _to_string_array((_heroes.get("aren", {}) as Dictionary).get("unlocked_arts", [])).has("art_aren_gale_flash"),
		"party_full_hp": is_party_full_hp(),
		"ooc_recovering": _ooc_recovering,
		"ooc_idle_sec": snappedf(_ooc_idle_sec, 0.01),
		"ooc_delay_sec": float(_combat_config.get("out_of_combat_regen_delay_sec", R40_OOC_DEFAULT_DELAY_SEC)),
		"ooc_hp_pct_per_sec": float(_combat_config.get("out_of_combat_hp_pct_per_sec", R40_OOC_DEFAULT_HP_PCT_PER_SEC)),
		"post_combat_revive_hp_pct": float(_combat_config.get("post_combat_revive_hp_pct", R40_POST_COMBAT_REVIVE_PCT)),
	}
