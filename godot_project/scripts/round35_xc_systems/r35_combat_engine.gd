extends Node
class_name R35CombatEngine

## Round 35 Windbell Resonance Combat Engine.
## - Original real-time action-RPG battle engine supporting BOTH live 3D scene
##   execution (`R35PlayerController` + `R35CombatVfx`) AND pure headless simulation.
## - Implements:
##   1. 3-hit rhythmic auto-attack cycle + live dot-product Front / Flank / Rear checks
##   2. Wind-Cancel (`风鸣接技`): Art within 0.40s of auto-hit or telegraph -> +35% dmg, +14 Concert
##   3. [Space] Dodge-Roll & Perfect Evasion Counter: 0.30s i-frame, 0.42s real-time slow-mo,
##      damage negation, +30 Concert Gauge, shortest Art CD reset
##   4. 3-Stage Wind-Pressure Combo (`break` -> `topple` -> `gale_shatter`)
##      + Elemental Windbursts (`烈风灼爆`, `澄风愈浪`, `碎岩震波`)
##   5. Dynamic Aggro + Tank/Healer/Attacker/Support Companion AI + Mid-Combat Leader Switch
##   6. 3-Bar Concert Gauge (100 = Assist/Revive, 300 = [Q] Time-Stop Chain Attack)
##   7. Combat Quick-Items (Consumables + Tactical Elemental Flasks)

signal combat_started(snapshot: Dictionary)
signal combat_ended(result: Dictionary)
signal combat_callout(event: Dictionary)
signal chain_attack_state_changed(active: bool, state: Dictionary)

const CONCERT_MAX: float = 300.0
const CONCERT_BAR_COST: float = 100.0
const DODGE_INVULN_SEC: float = 0.34
const DODGE_DASH_SEC: float = 0.24
const DODGE_CD_SEC: float = 1.20
const DODGE_SPEED_MPS: float = 13.5
const ACTION_GCD_SEC: float = 0.68
const GUARD_DURATION_SEC: float = 0.58
const GUARD_PARRY_WINDOW_SEC: float = 0.28
const GUARD_CD_SEC: float = 1.45
const NORMAL_WINDUP_SEC: float = 0.55
const GUARD_STANCE_DURATION_SEC: float = 4.5
const GUARD_STANCE_CD_SEC: float = 13.5
const INTERRUPT_VULN_SEC: float = 4.5
const GUARD_BREAK_VULN_SEC: float = 4.0
const INTERRUPT_DMG_MULT: float = 1.40
const CHAIN_STEP_MULTS: Array[float] = [1.5, 2.3, 3.4]

const DEFAULT_SPECIES_FALLBACK: Dictionary = {
	"mon_slime": {
		"id": "mon_slime", "name_zh": "草原绿芽史莱姆", "title_zh": "北郊初阶魔物", "is_unique": false,
		"sprite_key": "mon_slime", "base_level": 2,
		"base_stats": {"max_hp": 820, "atk": 30, "mag": 18, "def": 22, "agi": 10},
		"per_level": {"max_hp": 185, "atk": 7, "mag": 5, "def": 4},
		"exp_reward": 42, "bonus_exp_reward": 18, "wp_reward": 10, "sp_reward": 8, "gold_reward": 28,
		"attack_interval_sec": 3.1, "attack_range_m": 2.1,
		"telegraph_interval_sec": 9.0, "telegraph_cast_sec": 1.95, "telegraph_radius_m": 2.8,
		"telegraph_mult": 1.45, "telegraph_name_zh": "嫩芽弹跳撞击",
		"loot_table": [], "equip_drops": [],
	},
	"mon_wolf": {
		"id": "mon_wolf", "name_zh": "晨风灰鬃野狼", "title_zh": "翠溪林地巡猎者", "is_unique": false,
		"sprite_key": "mon_wolf", "base_level": 4,
		"base_stats": {"max_hp": 1850, "atk": 56, "mag": 18, "def": 40, "agi": 18},
		"per_level": {"max_hp": 310, "atk": 11, "mag": 4, "def": 6},
		"exp_reward": 84, "bonus_exp_reward": 32, "wp_reward": 16, "sp_reward": 14, "gold_reward": 54,
		"attack_interval_sec": 2.8, "attack_range_m": 2.4,
		"telegraph_interval_sec": 8.5, "telegraph_cast_sec": 1.90, "telegraph_radius_m": 3.2,
		"telegraph_mult": 1.60, "telegraph_name_zh": "狂风扑袭撕咬",
		"loot_table": [], "equip_drops": [],
	},
	"mon_skeleton": {
		"id": "mon_skeleton", "name_zh": "古遗迹哨兵骷髅", "title_zh": "石环旧卫士", "is_unique": false,
		"sprite_key": "mon_skeleton", "base_level": 6,
		"base_stats": {"max_hp": 3600, "atk": 90, "mag": 28, "def": 64, "agi": 16},
		"per_level": {"max_hp": 520, "atk": 18, "mag": 6, "def": 10},
		"exp_reward": 155, "bonus_exp_reward": 58, "wp_reward": 24, "sp_reward": 22, "gold_reward": 96,
		"attack_interval_sec": 3.0, "attack_range_m": 2.6,
		"telegraph_interval_sec": 8.5, "telegraph_cast_sec": 2.00, "telegraph_radius_m": 3.4,
		"telegraph_mult": 1.65, "telegraph_name_zh": "哨兵重剑横扫",
		"loot_table": [], "equip_drops": [],
	},
	"mon_ruin_knight": {
		"id": "mon_ruin_knight", "name_zh": "古碑疾风骑士 · 阿尔瓦", "title_zh": "冠名精英", "is_unique": true,
		"sprite_key": "mon_ruin_knight", "base_level": 9,
		"base_stats": {"max_hp": 10800, "atk": 160, "mag": 75, "def": 96, "agi": 22},
		"per_level": {"max_hp": 980, "atk": 22, "mag": 10, "def": 12},
		"exp_reward": 380, "bonus_exp_reward": 170, "wp_reward": 65, "sp_reward": 60, "gold_reward": 320,
		"attack_interval_sec": 2.75, "attack_range_m": 3.2,
		"telegraph_interval_sec": 8.0, "telegraph_cast_sec": 2.20, "telegraph_radius_m": 4.5,
		"telegraph_mult": 1.75, "telegraph_name_zh": "古碑狂岚断罪斩",
		"loot_table": [], "equip_drops": [],
	},
}

var _rpg_state: R35RPGState = null
var _player_ctrl: Node = null
var _vfx: R35CombatVfx = null
var _world_root: Node3D = null
var _monster_mgr: Node = null
var _combat_actors_root: Node3D = null
var _fallback_db: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _in_combat: bool = false
var _source_monster_id: String = ""
var _encounter_anchor: Vector3 = Vector3.ZERO
var _combat_time_sec: float = 0.0

var _allies: Array[Dictionary] = []
var _enemies: Array[Dictionary] = []
var _leader_slot: int = 0
var _locked_target_idx: int = 0

var _concert_gauge: float = 0.0
var _dodge_cd: float = 0.0
var _dodge_timer: float = 0.0
var _dodge_vel: Vector3 = Vector3.ZERO

var _slowmo_id: int = 0
var _slowmo_active: bool = false
var _slowmo_remaining_real: float = 0.0

var _chain_attack_active: bool = false
var _chain_order: Array[int] = []
var _chain_step_idx: int = 0
var _chain_total_damage: int = 0
var _chain_history: Array[Dictionary] = []

var _resonance_last_burst_zh: String = ""
var _resonance_burst_count: int = 0
var _ending_guard: bool = false


func _init() -> void:
	_rng.randomize()


func _exit_tree() -> void:
	if _slowmo_active or Engine.time_scale != 1.0:
		Engine.time_scale = 1.0
	_slowmo_active = false
	_free_combat_actors_root()


func setup(rpg_state: R35RPGState, player_ctrl: Node, vfx: R35CombatVfx, world_root: Node3D) -> void:
	_rpg_state = rpg_state
	_player_ctrl = player_ctrl
	_vfx = vfx
	_world_root = world_root


func set_monster_manager(mgr: Node) -> void:
	_monster_mgr = mgr


func _resolve_enemy_weakness(species_id: String, edef: Dictionary) -> Dictionary:
	var wz: String = str(edef.get("weakness_zh", ""))
	var we: String = str(edef.get("weakness_elem", ""))
	if wz.is_empty():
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


func is_in_combat() -> bool:
	return _in_combat


func _get_db() -> Dictionary:
	if _rpg_state != null:
		if _rpg_state.has_method("get_database"):
			var db_v: Variant = _rpg_state.call("get_database")
			if db_v is Dictionary and not (db_v as Dictionary).is_empty():
				return db_v as Dictionary
		var prop_v: Variant = _rpg_state.get("_db")
		if prop_v is Dictionary and not (prop_v as Dictionary).is_empty():
			return prop_v as Dictionary

	if _fallback_db.is_empty():
		var path_try: String = "res://data/round35/r35_rpg_database.json"
		var abs_p: String = ProjectSettings.globalize_path(path_try)
		var raw: String = ""
		if FileAccess.file_exists(abs_p):
			raw = FileAccess.get_file_as_string(abs_p)
		elif FileAccess.file_exists(path_try):
			raw = FileAccess.get_file_as_string(path_try)
		if not raw.is_empty():
			var parsed: Variant = JSON.parse_string(raw)
			if parsed is Dictionary:
				_fallback_db = parsed as Dictionary
	return _fallback_db


func _get_combat_cfg() -> Dictionary:
	var cfg: Dictionary = {
		"def_k": 100.0,
		"variance": 0.08,
		"base_crit_mult": 1.60,
		"wind_cancel_window_sec": 0.55,
		"wind_cancel_dmg_mult": 1.35,
		"wind_cancel_concert_bonus": 14.0,
		"perfect_dodge_window_sec": 0.34,
		"perfect_dodge_slowmo_sec": 0.42,
		"perfect_dodge_concert_bonus": 30.0,
		"action_gcd_sec": ACTION_GCD_SEC,
		"guard_duration_sec": GUARD_DURATION_SEC,
		"perfect_parry_window_sec": GUARD_PARRY_WINDOW_SEC,
		"guard_cd_sec": GUARD_CD_SEC,
		"interrupt_vuln_sec": INTERRUPT_VULN_SEC,
		"interrupt_dmg_mult": INTERRUPT_DMG_MULT,
		"flank_dmg_mult": 1.25,
		"rear_dmg_mult": 1.35,
		"combo_stage_durations": {"break": 8.0, "topple": 5.5, "gale_shatter": 2.0},
		"leash_radius_m": 18.0,
		"respawn_sec": 120.0,
	}
	if _rpg_state != null and _rpg_state.has_method("get_combat_config"):
		var ov_v: Variant = _rpg_state.call("get_combat_config")
		if ov_v is Dictionary:
			for k: Variant in (ov_v as Dictionary).keys():
				cfg[k] = (ov_v as Dictionary)[k]
			return cfg
	var db_cfg_v: Variant = _get_db().get("combat_config", {})
	if db_cfg_v is Dictionary:
		for k: Variant in (db_cfg_v as Dictionary).keys():
			cfg[k] = (db_cfg_v as Dictionary)[k]
	return cfg


func _get_enemy_def(species_id: String) -> Dictionary:
	if _rpg_state != null and _rpg_state.has_method("get_enemy_def"):
		var ev: Variant = _rpg_state.call("get_enemy_def", species_id)
		if ev is Dictionary and not (ev as Dictionary).is_empty():
			return ev as Dictionary
	var enemies_v: Variant = _get_db().get("enemies", {})
	if enemies_v is Dictionary and (enemies_v as Dictionary).has(species_id):
		var d: Variant = (enemies_v as Dictionary)[species_id]
		if d is Dictionary:
			return d as Dictionary
	return (DEFAULT_SPECIES_FALLBACK.get(species_id, DEFAULT_SPECIES_FALLBACK["mon_slime"]) as Dictionary).duplicate(true)


func _get_item_def(item_id: String) -> Dictionary:
	if _rpg_state != null and _rpg_state.has_method("get_item_def"):
		var iv: Variant = _rpg_state.call("get_item_def", item_id)
		if iv is Dictionary and not (iv as Dictionary).is_empty():
			return iv as Dictionary
	var items_v: Variant = _get_db().get("items", {})
	if items_v is Dictionary and (items_v as Dictionary).has(item_id):
		var d: Variant = (items_v as Dictionary)[item_id]
		if d is Dictionary:
			return d as Dictionary
	return {}


func _extract_combat_effects(stats: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var raw: Variant = stats.get("combat_effects", {})
	if raw is Dictionary:
		for k: Variant in (raw as Dictionary).keys():
			out[str(k)] = (raw as Dictionary)[k]
	elif raw is Array:
		for entry_v: Variant in (raw as Array):
			if entry_v is Dictionary:
				var ed: Dictionary = entry_v as Dictionary
				var k_str: String = str(ed.get("kind", ed.get("effect", ed.get("id", ""))))
				if not k_str.is_empty():
					var prev_v: float = float(out.get(k_str, 0.0))
					out[k_str] = prev_v + float(ed.get("value", 0.0))
	return out


func _effect_val(fx: Dictionary, keys: Array[String], default_val: float = 0.0) -> float:
	for k: String in keys:
		if fx.has(k):
			return float(fx[k])
	return default_val


func _get_n3d_pos(n: Node3D) -> Vector3:
	if n == null:
		return Vector3.ZERO
	return n.global_position if n.is_inside_tree() else n.position


func _set_n3d_pos(n: Node3D, p: Vector3) -> void:
	if n == null:
		return
	if n.is_inside_tree():
		n.global_position = p
	else:
		n.position = p


func _is_live_3d() -> bool:
	if _player_ctrl == null or not is_instance_valid(_player_ctrl):
		return false
	var pb: Variant = _player_ctrl.get("player_body")
	return pb is CharacterBody3D and is_instance_valid(pb as Object)


func start_encounter(enemy_specs: Array[Dictionary], anchor_pos: Vector3, source_monster_id: String = "") -> bool:
	if _in_combat or _rpg_state == null or enemy_specs.is_empty():
		return false

	Engine.time_scale = 1.0
	_slowmo_active = false
	_slowmo_remaining_real = 0.0
	_chain_attack_active = false
	_chain_order.clear()
	_chain_history.clear()
	_chain_step_idx = 0
	_chain_total_damage = 0
	_dodge_cd = 0.0
	_dodge_timer = 0.0
	_dodge_vel = Vector3.ZERO
	_combat_time_sec = 0.0
	_resonance_last_burst_zh = ""
	_resonance_burst_count = 0
	_ending_guard = false

	_source_monster_id = source_monster_id
	_encounter_anchor = anchor_pos

	var squad: Array[String] = _rpg_state.get_active_squad()
	if squad.is_empty():
		squad = ["aren", "baron", "lina"]
	var leader_id: String = _rpg_state.get_leader_id()
	_leader_slot = squad.find(leader_id)
	if _leader_slot < 0:
		_leader_slot = 0
		leader_id = squad[0]
		_rpg_state.set_leader(leader_id)

	var live_3d: bool = _is_live_3d()
	var comp_ids: Array[String] = []
	for si: int in range(squad.size()):
		if si != _leader_slot:
			comp_ids.append(squad[si])

	if _player_ctrl != null and _player_ctrl.has_method("sync_active_party_visuals"):
		_player_ctrl.call("sync_active_party_visuals", leader_id, comp_ids)
	if live_3d and _player_ctrl.has_method("set_combat_companion_override"):
		_player_ctrl.call("set_combat_companion_override", true)

	_allies.clear()
	var start_concert_bonus: float = 0.0
	var comp_cursor: int = 0
	for si: int in range(squad.size()):
		var hid: String = squad[si]
		var rec: Dictionary = _rpg_state.get_hero_record(hid)
		var stats: Dictionary = _rpg_state.get_hero_stats(hid)
		var max_hp: int = maxi(1, int(stats.get("max_hp", 180)))
		var hp_now: int = clampi(int(stats.get("hp", max_hp)), 0, max_hp)
		if si == _leader_slot and hp_now <= 0:
			hp_now = maxi(1, int(round(float(max_hp) * 0.25)))
			_rpg_state.set_hero_hp(hid, hp_now)

		var fx: Dictionary = _extract_combat_effects(stats)
		start_concert_bonus += _effect_val(fx, ["start_concert", "start_concert_bonus"], 0.0)

		var pos: Vector3 = anchor_pos + Vector3(0.0, 0.0, 3.0)
		var comp_idx: int = -1
		if si == _leader_slot:
			if live_3d:
				var pb: CharacterBody3D = _player_ctrl.get("player_body") as CharacterBody3D
				pos = _get_n3d_pos(pb)
		else:
			comp_idx = comp_cursor
			comp_cursor += 1
			if live_3d and _player_ctrl.has_method("get_companion_world_pos"):
				var cpos: Vector3 = _player_ctrl.call("get_companion_world_pos", comp_idx) as Vector3
				if cpos != Vector3.ZERO:
					pos = cpos
			else:
				var x_off: float = -2.1 if comp_idx == 0 else 2.1
				pos = anchor_pos + Vector3(x_off, 0.0, 3.3)

		var role: String = str(stats.get("role", rec.get("role", "attacker")))
		if live_3d and pos.distance_to(anchor_pos) > 10.0:
			if si == _leader_slot:
				pos = anchor_pos + Vector3(0.0, 0.0, 2.4)
				var pb_snap: CharacterBody3D = _player_ctrl.get("player_body") as CharacterBody3D
				_set_n3d_pos(pb_snap, pos)
				pb_snap.reset_physics_interpolation()
			else:
				var x_off: float = -1.9 if comp_idx == 0 else 1.9
				pos = anchor_pos + Vector3(x_off, 0.0, 2.6)
				var comps_arr: Variant = _player_ctrl.get("companions")
				if comps_arr is Array and comp_idx >= 0 and comp_idx < (comps_arr as Array).size():
					var cd_v: Variant = (comps_arr as Array)[comp_idx]
					if cd_v is Dictionary:
						var cb_snap: CharacterBody3D = (cd_v as Dictionary).get("body", null) as CharacterBody3D
						if cb_snap != null:
							_set_n3d_pos(cb_snap, pos)
							cb_snap.reset_physics_interpolation()

		var fwd_v: Vector3 = anchor_pos - pos
		fwd_v.y = 0.0
		var fwd_n: Vector3 = fwd_v.normalized() if fwd_v.length_squared() > 0.001 else Vector3(0.0, 0.0, -1.0)

		_allies.append({
			"slot": si,
			"comp_ctrl_idx": comp_idx,
			"hero_id": hid,
			"name_zh": str(stats.get("name_zh", rec.get("name_zh", hid))),
			"role": role,
			"pos": pos,
			"forward": fwd_n,
			"hp": hp_now,
			"max_hp": max_hp,
			"alive": hp_now > 0,
			"aggro": 15.0 if role == "defender" else 8.0,
			"auto_timer": 0.45 + 0.18 * float(si),
			"auto_step": 0,
			"wind_cancel_timer": 0.0,
			"art_cds": [0.0, 0.0, 0.0, 0.0],
			"art_max_cds": [1.0, 1.0, 1.0, 1.0],
			"talent_charge": 0.0,
			"ai_art_cooldown": 1.4 + 0.5 * float(si),
			"action_lock_timer": 0.0,
			"guard_cd": 0.0,
			"guard_timer": 0.0,
			"parry_timer": 0.0,
			"buffs": [],
			"invuln_timer": 0.0,
			"hit_flash_timer": 0.0,
		})

	_concert_gauge = clampf(start_concert_bonus, 0.0, CONCERT_MAX)

	_enemies.clear()
	_free_combat_actors_root()
	if _world_root != null and is_instance_valid(_world_root):
		_combat_actors_root = Node3D.new()
		_combat_actors_root.name = "R35CombatEnemyActors"
		_world_root.add_child(_combat_actors_root)

	var leader_pos: Vector3 = _allies[_leader_slot]["pos"] as Vector3
	var n_en: int = enemy_specs.size()
	var engaged_world_ids: Array[String] = []
	for ei: int in range(n_en):
		var spec: Dictionary = enemy_specs[ei]
		var sp_id: String = str(spec.get("species_id", spec.get("kind", "mon_slime")))
		var edef: Dictionary = _get_enemy_def(sp_id)
		var base_lv: int = maxi(1, int(edef.get("base_level", 2)))
		var lv: int = maxi(1, int(spec.get("level", base_lv)))
		var lv_diff: int = maxi(0, lv - base_lv)

		var bs: Dictionary = edef.get("base_stats", {}) as Dictionary
		var pl: Dictionary = edef.get("per_level", {}) as Dictionary
		var max_hp: int = maxi(30, int(round(float(bs.get("max_hp", 180)) + float(pl.get("max_hp", 40)) * float(lv_diff))))
		var atk: int = maxi(5, int(round(float(bs.get("atk", 18)) + float(pl.get("atk", 4)) * float(lv_diff))))
		var mag: int = maxi(5, int(round(float(bs.get("mag", 12)) + float(pl.get("mag", 3)) * float(lv_diff))))
		var edef_stat: int = maxi(1, int(round(float(bs.get("def", 10)) + float(pl.get("def", 2)) * float(lv_diff))))
		var agi: int = maxi(4, int(bs.get("agi", 10)))

		var world_mon_id: String = str(spec.get("world_monster_id", spec.get("monster_id", "")))
		if world_mon_id.is_empty() and ei == 0 and not source_monster_id.is_empty() and _monster_mgr != null:
			if _monster_mgr.has_method("has_monster") and bool(_monster_mgr.call("has_monster", source_monster_id)):
				world_mon_id = source_monster_id

		var use_world_monster: bool = false
		if not world_mon_id.is_empty() and _monster_mgr != null and _monster_mgr.has_method("set_monster_combat_pose"):
			if _monster_mgr.has_method("has_monster") and bool(_monster_mgr.call("has_monster", world_mon_id)):
				use_world_monster = true
			elif _monster_mgr.has_method("get_monster_node_pos"):
				var check_p: Vector3 = _monster_mgr.call("get_monster_node_pos", world_mon_id) as Vector3
				if check_p != Vector3.ZERO:
					use_world_monster = true

		var epos: Vector3 = anchor_pos
		if spec.has("pos") and spec["pos"] is Vector3:
			epos = spec["pos"] as Vector3
		elif use_world_monster and _monster_mgr.has_method("get_monster_node_pos"):
			epos = _monster_mgr.call("get_monster_node_pos", world_mon_id) as Vector3
		elif n_en > 1:
			var spread: float = (float(ei) - float(n_en - 1) * 0.5) * 2.6
			epos = anchor_pos + Vector3(spread, 0.0, -0.4 * absf(spread))

		var to_l: Vector3 = leader_pos - epos
		to_l.y = 0.0
		var efwd: Vector3 = to_l.normalized() if to_l.length_squared() > 0.001 else Vector3(0.0, 0.0, 1.0)
		var is_unique: bool = bool(spec.get("is_unique", edef.get("is_unique", false)))
		var w_info: Dictionary = _resolve_enemy_weakness(sp_id, edef)

		var enemy_actor: R25HD2DSpriteActor = null
		if use_world_monster:
			engaged_world_ids.append(world_mon_id)
		else:
			world_mon_id = ""
			enemy_actor = _spawn_enemy_sprite_actor(sp_id, epos, efwd)

		var enemy_rec: Dictionary = {
			"idx": ei,
			"world_monster_id": world_mon_id,
			"species_id": sp_id,
			"name_zh": str(spec.get("name_zh", edef.get("name_zh", sp_id))),
			"title_zh": str(spec.get("title_zh", edef.get("title_zh", ""))),
			"is_unique": is_unique,
			"weakness_zh": str(w_info["zh"]),
			"weakness_elem": str(w_info["elem"]),
			"no_escape": bool(spec.get("no_escape", false)),
			"level": lv,
			"pos": epos,
			"forward": efwd,
			"hp": max_hp,
			"max_hp": max_hp,
			"atk": atk,
			"mag": mag,
			"def": edef_stat,
			"agi": agi,
			"alive": true,
			"defeated_notified": false,
			"combo_stage": "",
			"combo_timer": 0.0,
			"combo_max_timer": 1.0,
			"element_prime": "",
			"element_prime_timer": 0.0,
			"quake_cd": 0.0,
			"aggro_target_slot": _leader_slot,
			"attack_timer": 1.4 + 0.35 * float(ei),
			"attack_interval": float(edef.get("attack_interval_sec", 2.8)),
			"attack_range": float(edef.get("attack_range_m", 2.6)),
			"normal_windup_active": false,
			"normal_windup_elapsed": 0.0,
			"normal_windup_duration": NORMAL_WINDUP_SEC,
			"normal_windup_target_slot": _leader_slot,
			"telegraph_timer": float(edef.get("telegraph_interval_sec", 8.0)) * 0.48 + 1.0 * float(ei),
			"telegraph_interval": float(edef.get("telegraph_interval_sec", 8.0)),
			"telegraph_cast_sec": float(edef.get("telegraph_cast_sec", 1.95)),
			"telegraph_radius": float(edef.get("telegraph_radius_m", 3.8)),
			"telegraph_mult": float(edef.get("telegraph_mult", 1.8)),
			"telegraph_name_zh": str(edef.get("telegraph_name_zh", "强袭蓄力")),
			"telegraph_active": false,
			"telegraph_elapsed": 0.0,
			"telegraph_wind_cancel_granted": false,
			"telegraph_dodged": false,
			"guard_stance_enabled": (sp_id in ["mon_wolf", "mon_skeleton", "mon_ruin_knight"]),
			"guard_stance_active": false,
			"guard_stance_timer": 0.0,
			"guard_stance_cd": 9.5 + 1.5 * float(ei),
			"guard_stance_hp_triggered": false,
			"vuln_timer": 0.0,
			"hit_flash_timer": 0.0,
			"ring_radius": 1.55 if is_unique else 1.15,
			"actor": enemy_actor,
		}
		_enemies.append(enemy_rec)

	if _monster_mgr != null and not engaged_world_ids.is_empty() and _monster_mgr.has_method("set_combat_engaged_monsters"):
		_monster_mgr.call("set_combat_engaged_monsters", engaged_world_ids)
	for e_init: Dictionary in _enemies:
		_sync_enemy_actor_visual(e_init, false)

	_locked_target_idx = 0
	_in_combat = true

	if _player_ctrl != null and _player_ctrl.has_method("enter_combat_camera"):
		_player_ctrl.call("enter_combat_camera", _enemies[0]["pos"] as Vector3, false)

	_update_vfx_rings()
	var snap: Dictionary = get_combat_hud_snapshot()
	combat_started.emit(snap)
	return true


func _spawn_enemy_sprite_actor(species_id: String, pos: Vector3, fwd: Vector3) -> R25HD2DSpriteActor:
	if _combat_actors_root == null or not is_instance_valid(_combat_actors_root):
		return null
	var actor: R25HD2DSpriteActor = R25HD2DSpriteActor.new()
	actor.name = "CombatEnemy_%s" % species_id
	var tex: Texture2D = null
	var mat: ShaderMaterial = null
	if _player_ctrl != null and _player_ctrl.has_method("_resolve_char_sheet_tex"):
		tex = _player_ctrl.call("_resolve_char_sheet_tex", species_id) as Texture2D
	var mats_obj: Variant = _player_ctrl.get("_mats") if _player_ctrl != null else null
	if tex == null and mats_obj is Object and (mats_obj as Object).has_method("get_char_sheet_texture"):
		tex = (mats_obj as Object).call("get_char_sheet_texture", species_id) as Texture2D
	if mats_obj is Object and (mats_obj as Object).has_method("make_sprite_shader_mat"):
		mat = (mats_obj as Object).call("make_sprite_shader_mat", tex, 6, 4, 0.0) as ShaderMaterial
	if mat == null:
		var sh: Shader = ResourceLoader.load("res://shaders/round25_hd2d_xc2/r25_hd2d_sprite.gdshader") as Shader
		mat = ShaderMaterial.new()
		if sh != null:
			mat.shader = sh

	var target_h: float = 1.64
	var fallback_px_h: int = 69
	var shadow_r: float = 0.46
	if species_id == "mon_slime":
		target_h = 0.85
		fallback_px_h = 47
		shadow_r = 0.38
	elif species_id == "mon_wolf":
		target_h = 1.05
		fallback_px_h = 47
		shadow_r = 0.48
	elif species_id == "mon_ruin_knight":
		target_h = 2.05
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
		"enable_prompt_badge": false,
		"foot_anchor_y_px": foot_y,
		"world_pixel_size_m": px_size,
		"shadow_radius": shadow_r,
		"auto_ground_foot": true,
	})
	_set_n3d_pos(actor, pos)
	actor.set_facing_dir(fwd)
	_combat_actors_root.add_child(actor)
	return actor


func _free_combat_actors_root() -> void:
	if _combat_actors_root != null and is_instance_valid(_combat_actors_root):
		_combat_actors_root.queue_free()
	_combat_actors_root = null


func step(dt: float) -> void:
	if not _in_combat or _ending_guard:
		return

	var safe_dt: float = clampf(dt, 0.0, 0.1)
	var real_dt: float = clampf(safe_dt / maxf(Engine.time_scale, 0.0001), 0.0, 0.1)

	if _slowmo_active:
		_slowmo_remaining_real -= real_dt
		if _slowmo_remaining_real <= 0.0:
			_slowmo_active = false
			_slowmo_remaining_real = 0.0
			Engine.time_scale = 1.0

	if _vfx != null:
		_vfx.step(real_dt)

	if _chain_attack_active:
		_update_vfx_rings()
		return

	_combat_time_sec += safe_dt
	if _rpg_state != null:
		_rpg_state.tick_pouch_buffs(safe_dt)

	_dodge_cd = maxf(0.0, _dodge_cd - safe_dt)
	if _dodge_timer > 0.0:
		_dodge_timer = maxf(0.0, _dodge_timer - safe_dt)
		if _dodge_timer <= 0.0:
			if _player_ctrl != null and _player_ctrl.has_method("set_combat_movement_override"):
				_player_ctrl.call("set_combat_movement_override", false, Vector3.ZERO)
		elif not _is_live_3d():
			var l_ally: Dictionary = _allies[_leader_slot]
			l_ally["pos"] = (l_ally["pos"] as Vector3) + _dodge_vel * safe_dt

	_sync_squad_roster_with_rpg_state()
	_sync_leader_and_party_positions(safe_dt)
	_ensure_valid_locked_target()

	for ally: Dictionary in _allies:
		_step_ally_timers(ally, safe_dt)

	for ally: Dictionary in _allies:
		if not bool(ally["alive"]):
			continue
		_step_ally_auto_attack(ally, safe_dt)

	_step_companion_ai(safe_dt)
	_step_enemies(safe_dt)
	_update_vfx_rings()

	if _player_ctrl != null and _player_ctrl.has_method("update_combat_camera_target"):
		var tgt_e: Dictionary = _get_locked_enemy()
		if not tgt_e.is_empty():
			_player_ctrl.call("update_combat_camera_target", tgt_e["pos"] as Vector3, safe_dt)

	if _all_enemies_dead():
		_finish_victory()
	elif _all_allies_dead():
		_finish_defeat()


func _sync_leader_and_party_positions(dt: float) -> void:
	var live_3d: bool = _is_live_3d()
	var tgt_e: Dictionary = _get_locked_enemy()
	var target_pos: Vector3 = tgt_e.get("pos", _encounter_anchor) as Vector3

	for ally: Dictionary in _allies:
		var slot: int = int(ally["slot"])
		if slot == _leader_slot:
			if live_3d:
				var pb: CharacterBody3D = _player_ctrl.get("player_body") as CharacterBody3D
				ally["pos"] = _get_n3d_pos(pb)
				var aa: Variant = _player_ctrl.get("aren_actor")
				if aa is R25HD2DSpriteActor:
					ally["forward"] = (aa as R25HD2DSpriteActor).facing_dir
			elif _dodge_timer <= 0.0 and bool(ally["alive"]) and not tgt_e.is_empty():
				var cur_p: Vector3 = ally["pos"] as Vector3
				var to_e: Vector3 = target_pos - cur_p
				to_e.y = 0.0
				var dist: float = to_e.length()
				if dist > 2.35:
					var dir: Vector3 = to_e / dist
					var step_m: float = minf(dist - 2.10, 5.8 * dt)
					ally["pos"] = cur_p + dir * step_m
					ally["forward"] = dir
				elif dist > 0.01:
					ally["forward"] = to_e / dist
		else:
			if not bool(ally["alive"]):
				continue
			var desired_pos: Vector3 = _compute_companion_desired_pos(ally, tgt_e)
			if live_3d:
				var comp_idx: int = int(ally["comp_ctrl_idx"])
				if _player_ctrl.has_method("steer_companion_to"):
					_player_ctrl.call("steer_companion_to", comp_idx, desired_pos, 5.8, target_pos, dt)
				if _player_ctrl.has_method("get_companion_world_pos"):
					var cpos: Vector3 = _player_ctrl.call("get_companion_world_pos", comp_idx) as Vector3
					if cpos != Vector3.ZERO:
						ally["pos"] = cpos
			else:
				var cur_cp: Vector3 = ally["pos"] as Vector3
				var next_cp: Vector3 = cur_cp.move_toward(desired_pos, 5.4 * dt)
				ally["pos"] = next_cp
				var fdir: Vector3 = target_pos - next_cp
				fdir.y = 0.0
				if fdir.length_squared() > 0.001:
					ally["forward"] = fdir.normalized()


func _compute_companion_desired_pos(ally: Dictionary, tgt_e: Dictionary) -> Vector3:
	if tgt_e.is_empty():
		return ally["pos"] as Vector3
	var epos: Vector3 = tgt_e["pos"] as Vector3
	var efwd: Vector3 = tgt_e["forward"] as Vector3
	var eright: Vector3 = Vector3(efwd.z, 0.0, -efwd.x).normalized()
	var role: String = str(ally["role"])
	var slot_sign: float = -1.0 if (int(ally["slot"]) % 2 == 0) else 1.0
	match role:
		"defender":
			return epos + efwd * 2.15 + eright * (0.35 * slot_sign)
		"healer":
			return epos - efwd * 4.5 + eright * (1.8 * slot_sign)
		"support":
			return epos + eright * (2.25 * slot_sign) - efwd * 0.4
		_:
			return epos - efwd * 2.15 + eright * (0.45 * slot_sign)


func _sync_squad_roster_with_rpg_state() -> void:
	if _rpg_state == null or _allies.is_empty():
		return
	var squad: Array[String] = _rpg_state.get_active_squad()
	var changed: bool = false
	for si: int in range(mini(squad.size(), _allies.size())):
		var want_hid: String = squad[si]
		var ally: Dictionary = _allies[si]
		if str(ally["hero_id"]) == want_hid:
			continue
		changed = true
		var rec: Dictionary = _rpg_state.get_hero_record(want_hid)
		var stats: Dictionary = _rpg_state.get_hero_stats(want_hid)
		var max_hp: int = maxi(1, int(stats.get("max_hp", 180)))
		var hp_now: int = clampi(int(stats.get("hp", max_hp)), 0, max_hp)
		ally["hero_id"] = want_hid
		ally["name_zh"] = str(stats.get("name_zh", rec.get("name_zh", want_hid)))
		ally["role"] = str(stats.get("role", rec.get("role", "attacker")))
		ally["max_hp"] = max_hp
		ally["hp"] = hp_now
		ally["alive"] = hp_now > 0
		ally["art_cds"] = [0.0, 0.0, 0.0, 0.0]
		ally["art_max_cds"] = [1.0, 1.0, 1.0, 1.0]
		ally["ai_art_cooldown"] = 1.4 + 0.5 * float(si)
		ally["action_lock_timer"] = 0.0
		ally["guard_cd"] = 0.0
		ally["guard_timer"] = 0.0
		ally["parry_timer"] = 0.0
		ally["buffs"] = []
	if changed and _player_ctrl != null and _player_ctrl.has_method("sync_active_party_visuals"):
		var leader_hid: String = str(_allies[_leader_slot]["hero_id"])
		var comp_ids: Array[String] = ["", ""]
		for a_rec: Dictionary in _allies:
			var cidx: int = int(a_rec["comp_ctrl_idx"])
			if cidx >= 0 and cidx < 2:
				comp_ids[cidx] = str(a_rec["hero_id"])
		_player_ctrl.call("sync_active_party_visuals", leader_hid, comp_ids)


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
		var st: Dictionary = _rpg_state.get_hero_stats(str(ally["hero_id"]))
		var fx: Dictionary = _extract_combat_effects(st)
		var regen_ps: float = _effect_val(fx, ["regen_per_sec", "hp_regen"], 0.0)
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


func _step_ally_auto_attack(ally: Dictionary, dt: float) -> void:
	var tgt_e: Dictionary = _get_locked_enemy()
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
	var stats: Dictionary = _rpg_state.get_hero_stats(hid)
	var agi: float = float(stats.get("agi", 12))
	var base_int: float = 2.05 if role == "defender" else (2.15 if role == "healer" else 1.78)
	ally["auto_timer"] = clampf(base_int - agi * 0.008, 1.25, 2.35)

	var step_idx: int = int(ally["auto_step"])
	ally["auto_step"] = (step_idx + 1) % 3
	var cycle_mult: float = 1.0 if step_idx == 0 else (1.15 if step_idx == 1 else 1.40)

	_trigger_ally_speech_bounce(ally)
	if _vfx != null:
		if role == "healer" or role == "support":
			if _vfx.has_method("spawn_pierce_lance"):
				_vfx.call("spawn_pierce_lance", pos_a, pos_e, _element_color("wind" if role == "support" else "holy"), 0.72)
		elif _vfx.has_method("spawn_slash_arc"):
			_vfx.call("spawn_slash_arc", pos_a, pos_e, _element_color("phys"), 100.0, 1.95, step_idx == 2)

	var cfg: Dictionary = _get_combat_cfg()
	var hit_res: Dictionary = _apply_attack_to_enemy(ally, tgt_e, {
		"power_mult": 0.78 * cycle_mult,
		"element": "phys",
		"positional": "any",
		"positional_bonus_mult": 1.0,
		"aggro_mult": 1.0,
	}, false, 1.0)

	var concert_gain: float = 6.0 if step_idx == 0 else (7.0 if step_idx == 1 else 10.0)
	_add_concert_gauge(ally, concert_gain)
	ally["talent_charge"] = clampf(float(ally["talent_charge"]) + (18.0 if step_idx < 2 else 30.0), 0.0, 100.0)

	if int(ally["slot"]) == _leader_slot:
		ally["wind_cancel_timer"] = float(cfg.get("wind_cancel_window_sec", 0.55))
		if bool(hit_res.get("crit", false)) and _player_ctrl != null and _player_ctrl.has_method("add_combat_trauma"):
			_player_ctrl.call("add_combat_trauma", 0.14)


func _step_companion_ai(dt: float) -> void:
	var tgt_e: Dictionary = _get_locked_enemy()
	if tgt_e.is_empty():
		return

	var tgt_tel_active: bool = bool(tgt_e.get("telegraph_active", false))
	var tgt_tel_prog: float = (float(tgt_e.get("telegraph_elapsed", 0.0)) / maxf(0.1, float(tgt_e.get("telegraph_cast_sec", 1.9)))) if tgt_tel_active else 0.0
	var tgt_tel_soon: bool = float(tgt_e.get("telegraph_timer", 9.0)) <= 2.2
	var tgt_guard_stance: bool = bool(tgt_e.get("guard_stance_active", false))

	for ally: Dictionary in _allies:
		var slot: int = int(ally["slot"])
		if slot == _leader_slot or not bool(ally["alive"]):
			continue
		if float(ally["ai_art_cooldown"]) > 0.0:
			continue

		var hid: String = str(ally["hero_id"])
		var role: String = str(ally["role"])
		var arts_state: Dictionary = _rpg_state.get_hero_arts_state(hid)
		var active_slots: Array = arts_state.get("active_slots", []) as Array
		var cds: Array = ally["art_cds"] as Array

		var lowest_ratio: float = 1.0
		for a_check: Dictionary in _allies:
			if bool(a_check["alive"]):
				var r: float = float(a_check["hp"]) / float(maxi(1, int(a_check["max_hp"])))
				if r < lowest_ratio:
					lowest_ratio = r

		var chosen_slot: int = -1
		var combo_now: String = str(tgt_e.get("combo_stage", ""))
		var prime_now: String = str(tgt_e.get("element_prime", ""))

		# Tactical priority 1: Shatter enemy Guard Stance or clutch-interrupt heavy telegraph
		if tgt_guard_stance:
			chosen_slot = _find_ready_art_slot(hid, active_slots, cds, "", "break")
		if chosen_slot < 0 and tgt_tel_active and tgt_tel_prog >= 0.78:
			chosen_slot = _find_ready_art_slot(hid, active_slots, cds, "", "break")
			if chosen_slot < 0:
				chosen_slot = _find_ready_art_slot(hid, active_slots, cds, "", "topple")

		if chosen_slot < 0:
			if role == "healer":
				if lowest_ratio < 0.72:
					chosen_slot = _find_ready_art_slot(hid, active_slots, cds, "heal", "")
				if chosen_slot < 0 and prime_now == "wind":
					chosen_slot = _find_ready_art_slot_by_element(hid, active_slots, cds, "holy")
				if chosen_slot < 0:
					chosen_slot = _find_ready_art_slot(hid, active_slots, cds, "buff", "")
				if chosen_slot < 0:
					chosen_slot = _find_ready_art_slot(hid, active_slots, cds, "attack", "")
			elif role == "defender":
				if int(tgt_e.get("aggro_target_slot", -1)) != slot:
					chosen_slot = _find_ready_art_slot(hid, active_slots, cds, "taunt", "")
				if chosen_slot < 0 and combo_now == "break":
					chosen_slot = _find_ready_art_slot(hid, active_slots, cds, "", "topple")
				if chosen_slot < 0:
					chosen_slot = _find_ready_art_slot(hid, active_slots, cds, "buff", "")
				if chosen_slot < 0:
					chosen_slot = _find_ready_art_slot(hid, active_slots, cds, "attack", "")
			elif role == "support":
				if combo_now == "topple":
					chosen_slot = _find_ready_art_slot(hid, active_slots, cds, "", "gale_shatter")
				if chosen_slot < 0 and combo_now.is_empty() and not tgt_tel_soon:
					chosen_slot = _find_ready_art_slot(hid, active_slots, cds, "", "break")
				if chosen_slot < 0:
					chosen_slot = _find_ready_art_slot(hid, active_slots, cds, "buff", "")
				if chosen_slot < 0:
					chosen_slot = _find_ready_art_slot(hid, active_slots, cds, "attack", "")
			else:
				if combo_now.is_empty() and not tgt_tel_soon:
					chosen_slot = _find_ready_art_slot(hid, active_slots, cds, "", "break")
				if chosen_slot < 0:
					chosen_slot = _find_ready_art_slot(hid, active_slots, cds, "attack", "")

		if chosen_slot >= 0 and chosen_slot < active_slots.size():
			var art_id: String = str(active_slots[chosen_slot])
			_execute_art_for_ally(ally, chosen_slot, art_id, false, 1.0)
			ally["ai_art_cooldown"] = 3.8 + 0.35 * float(slot)


func _find_ready_art_slot(hid: String, active_slots: Array, cds: Array, want_kind: String, want_combo: String) -> int:
	for idx: int in range(mini(4, active_slots.size())):
		if idx < cds.size() and float(cds[idx]) > 0.0:
			continue
		var aid: String = str(active_slots[idx])
		if aid.is_empty():
			continue
		var adef: Dictionary = _rpg_state.get_art_effective_data(hid, aid)
		if adef.is_empty():
			continue
		var c_apply: String = str(adef.get("combo_apply", ""))
		if not want_combo.is_empty():
			if c_apply == want_combo:
				return idx
		elif not want_kind.is_empty() and str(adef.get("kind", "")) == want_kind:
			# Reserve combo finishers (break/topple/gale_shatter) for their proper combo windows
			if want_kind == "attack" and not c_apply.is_empty():
				continue
			return idx
	return -1


func _find_ready_art_slot_by_element(hid: String, active_slots: Array, cds: Array, want_elem: String) -> int:
	for idx: int in range(mini(4, active_slots.size())):
		if idx < cds.size() and float(cds[idx]) > 0.0:
			continue
		var aid: String = str(active_slots[idx])
		if aid.is_empty():
			continue
		var adef: Dictionary = _rpg_state.get_art_effective_data(hid, aid)
		if str(adef.get("element", "")) == want_elem and str(adef.get("kind", "")) == "attack":
			return idx
	return -1


func trigger_art(slot_idx: int) -> Dictionary:
	if not _in_combat or _chain_attack_active:
		return {"ok": false, "reason": "not_ready"}
	_sync_squad_roster_with_rpg_state()
	if slot_idx < 0 or slot_idx > 4:
		return {"ok": false, "reason": "bad_slot"}

	var leader: Dictionary = _allies[_leader_slot]
	if not bool(leader["alive"]):
		return {"ok": false, "reason": "leader_down"}

	var gcd_rem: float = float(leader.get("action_lock_timer", 0.0))
	if _combat_time_sec > 0.08 and gcd_rem > 0.0:
		return {"ok": false, "reason": "action_gcd", "cd_remaining": gcd_rem}

	var hid: String = str(leader["hero_id"])
	var arts_state: Dictionary = _rpg_state.get_hero_arts_state(hid)
	var art_id: String = ""
	if slot_idx == 4:
		if float(leader["talent_charge"]) < 99.9:
			return {"ok": false, "reason": "talent_not_charged"}
		art_id = str(arts_state.get("talent_art", ""))
	else:
		var active_slots: Array = arts_state.get("active_slots", []) as Array
		if slot_idx >= active_slots.size():
			return {"ok": false, "reason": "empty_slot"}
		art_id = str(active_slots[slot_idx])
		var cds: Array = leader["art_cds"] as Array
		if float(cds[slot_idx]) > 0.0:
			return {"ok": false, "reason": "cooldown"}

	if art_id.is_empty():
		return {"ok": false, "reason": "empty_art"}

	return _execute_art_for_ally(leader, slot_idx, art_id, false, 1.0)


func _trigger_ally_speech_bounce(ally: Dictionary) -> void:
	if _player_ctrl == null or not is_instance_valid(_player_ctrl):
		return
	if int(ally.get("slot", -1)) == _leader_slot:
		var aa: Variant = _player_ctrl.get("aren_actor")
		if aa is R25HD2DSpriteActor and is_instance_valid(aa as Object):
			(aa as R25HD2DSpriteActor).trigger_speech_bounce()
	else:
		var cidx: int = int(ally.get("comp_ctrl_idx", -1))
		var comps: Variant = _player_ctrl.get("companions")
		if comps is Array and cidx >= 0 and cidx < (comps as Array).size():
			var cd: Variant = (comps as Array)[cidx]
			if cd is Dictionary:
				var ca: Variant = (cd as Dictionary).get("actor", null)
				if ca is R25HD2DSpriteActor and is_instance_valid(ca as Object):
					(ca as R25HD2DSpriteActor).trigger_speech_bounce()


func _dispatch_art_vfx(ally: Dictionary, slot_idx: int, adef: Dictionary, tgt_e: Dictionary) -> void:
	if _vfx == null:
		return
	var hid: String = str(ally.get("hero_id", ""))
	var art_id: String = str(adef.get("id", ""))
	var kind: String = str(adef.get("kind", "attack"))
	var elem: String = str(adef.get("element", "phys"))
	var elem_col: Color = _element_color(elem)
	var style: String = elem if (elem in ["wind", "flame", "earth", "holy"]) else "wind"
	var aoe_r: float = float(adef.get("aoe_radius_m", 0.0))
	var range_m: float = float(adef.get("range_m", 2.8))
	var is_heavy: bool = (slot_idx == 4) or (float(adef.get("power_mult", 1.0)) >= 1.75) or (not str(adef.get("combo_apply", "")).is_empty())
	var caster_pos: Vector3 = ally["pos"] as Vector3

	if kind == "heal":
		if (slot_idx == 4 or aoe_r >= 6.0) and _vfx.has_method("spawn_aoe_nova"):
			_vfx.call("spawn_aoe_nova", caster_pos, clampf(aoe_r * 0.55, 2.4, 4.2), elem_col, "holy" if elem == "holy" else "wind")
		return

	if kind == "buff":
		if _vfx.has_method("spawn_buff_aura"):
			for a_tgt: Dictionary in _allies:
				if bool(a_tgt["alive"]):
					_vfx.call("spawn_buff_aura", a_tgt["pos"] as Vector3, elem_col)
		else:
			for a_tgt: Dictionary in _allies:
				if bool(a_tgt["alive"]):
					_vfx.spawn_heal_pulse(a_tgt["pos"] as Vector3)
		return

	var tgt_pos: Vector3 = (tgt_e["pos"] as Vector3) if not tgt_e.is_empty() else caster_pos
	if kind == "taunt":
		if _vfx.has_method("spawn_taunt_bastion"):
			_vfx.call("spawn_taunt_bastion", caster_pos, maxf(3.2, aoe_r), elem_col)
		if (slot_idx == 4 or aoe_r >= 4.0) and _vfx.has_method("spawn_aoe_nova"):
			_vfx.call("spawn_aoe_nova", tgt_pos, maxf(3.2, aoe_r), elem_col, "earth")
		if slot_idx == 4 and _vfx.has_method("spawn_slash_arc"):
			_vfx.call("spawn_slash_arc", caster_pos, tgt_pos, elem_col, 160.0, 2.8, true)
		return

	var is_ranged_pierce: bool = (hid == "mia") or (art_id in ["art_aren_break_thrust", "art_lina_holy_lance"])
	if is_ranged_pierce:
		if _vfx.has_method("spawn_pierce_lance"):
			_vfx.call("spawn_pierce_lance", caster_pos, tgt_pos, elem_col, 1.35 if is_heavy else 1.05)
		if aoe_r >= 2.2 and _vfx.has_method("spawn_aoe_nova"):
			_vfx.call("spawn_aoe_nova", tgt_pos, clampf(aoe_r, 2.4, 4.5), elem_col, style)
		return

	if range_m <= 4.5 and _vfx.has_method("spawn_slash_arc"):
		_vfx.call("spawn_slash_arc", caster_pos, tgt_pos, elem_col, 160.0 if is_heavy else 130.0, 2.9 if is_heavy else 2.4, is_heavy)
	if (aoe_r >= 2.2 or range_m > 4.5) and _vfx.has_method("spawn_aoe_nova"):
		_vfx.call("spawn_aoe_nova", tgt_pos, clampf(maxf(aoe_r, 2.6), 2.5, 4.5), elem_col, style)


func _execute_art_for_ally(ally: Dictionary, slot_idx: int, art_id: String, ignore_cd: bool, chain_mult: float) -> Dictionary:
	var hid: String = str(ally["hero_id"])
	var adef: Dictionary = _rpg_state.get_art_effective_data(hid, art_id)
	if adef.is_empty():
		return {"ok": false, "reason": "missing_art"}

	var kind: String = str(adef.get("kind", "attack"))
	var tgt_e_pre: Dictionary = {}
	if kind != "heal" and kind != "buff":
		tgt_e_pre = _get_locked_enemy()
		if tgt_e_pre.is_empty():
			return {"ok": false, "reason": "no_target"}

	var cfg: Dictionary = _get_combat_cfg()
	var is_leader: bool = (int(ally["slot"]) == _leader_slot)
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
		if is_leader and _combat_time_sec > 0.08:
			ally["action_lock_timer"] = float(cfg.get("action_gcd_sec", ACTION_GCD_SEC))

	var elem: String = str(adef.get("element", "phys"))
	var res_gain: float = float(adef.get("resonance_gain", 12.0))
	var art_name: String = str(adef.get("name_zh", art_id))
	var cancel_mult: float = float(cfg.get("wind_cancel_dmg_mult", 1.35)) if is_wind_cancel else 1.0

	_trigger_ally_speech_bounce(ally)
	_emit_callout((ally["pos"] as Vector3) + Vector3(0.0, 1.75, 0.0), art_name, "skill", _element_hex(elem))

	if is_wind_cancel:
		var cancel_bonus: float = float(cfg.get("wind_cancel_concert_bonus", 14.0))
		_add_concert_gauge(ally, cancel_bonus)
		ally["talent_charge"] = clampf(float(ally["talent_charge"]) + 15.0, 0.0, 100.0)
		_emit_callout(ally["pos"] as Vector3, "风鸣接技! %s" % art_name, "cancel", "#FFD768")
		if _vfx != null:
			_vfx.spawn_wind_cancel_ring(ally["pos"] as Vector3)
		if is_leader and _player_ctrl != null and _player_ctrl.has_method("add_combat_trauma"):
			_player_ctrl.call("add_combat_trauma", 0.20)

	var total_dmg: int = 0
	var total_heal: int = 0
	var combo_triggered: String = ""
	var windburst_triggered: String = ""

	if kind == "heal":
		var stats: Dictionary = _rpg_state.get_hero_stats(hid)
		var fx: Dictionary = _extract_combat_effects(stats)
		var heal_boost: float = 1.0 + _effect_val(fx, ["heal_boost", "heal_mult"], 0.0)
		var mag: float = float(stats.get("mag", 22))
		var p_mult: float = float(adef.get("power_mult", 1.6))
		var raw_heal: int = maxi(18, int(round(mag * p_mult * cancel_mult * chain_mult * heal_boost)))
		var aoe_r: float = float(adef.get("aoe_radius_m", 0.0))
		if aoe_r > 0.5 or str(adef.get("id", "")).find("prayer") >= 0 or str(adef.get("id", "")).find("heal") >= 0:
			for a_tgt: Dictionary in _allies:
				if bool(a_tgt["alive"]):
					total_heal += _apply_heal_to_ally(a_tgt, raw_heal)
		else:
			var lowest_a: Dictionary = ally
			var low_r: float = 9.0
			for a_tgt: Dictionary in _allies:
				if bool(a_tgt["alive"]):
					var rr: float = float(a_tgt["hp"]) / float(maxi(1, int(a_tgt["max_hp"])))
					if rr < low_r:
						low_r = rr
						lowest_a = a_tgt
			total_heal += _apply_heal_to_ally(lowest_a, raw_heal)
		_dispatch_art_vfx(ally, slot_idx, adef, {})
		ally["aggro"] = float(ally["aggro"]) + float(total_heal) * 0.45 * float(adef.get("aggro_mult", 0.7))
		_add_concert_gauge(ally, res_gain)

		if chain_mult > 1.01:
			var tgt_e: Dictionary = _get_locked_enemy()
			if not tgt_e.is_empty():
				var wave: Dictionary = _apply_attack_to_enemy(ally, tgt_e, {
					"power_mult": 1.15, "element": elem, "positional": "any",
					"positional_bonus_mult": 1.0, "aggro_mult": 0.5, "combo_apply": "",
				}, is_wind_cancel, chain_mult)
				total_dmg += int(wave.get("damage", 0))

	elif kind == "buff":
		var buff_val: float = clampf(0.18 + float(adef.get("power_mult", 0.25)) * 0.12, 0.15, 0.45) * (1.2 if is_wind_cancel else 1.0)
		for a_tgt: Dictionary in _allies:
			if bool(a_tgt["alive"]):
				var buffs: Array = a_tgt["buffs"] as Array
				buffs.append({"id": art_id, "stat": "atk_pct", "value": buff_val, "timer": 10.0})
				buffs.append({"id": art_id + "_def", "stat": "def_pct", "value": buff_val * 0.75, "timer": 10.0})
		_dispatch_art_vfx(ally, slot_idx, adef, {})
		_emit_callout((ally["pos"] as Vector3) + Vector3(0.0, 1.35, 0.0), "+%d%% 攻防" % int(round(buff_val * 100.0)), "heal", "#74F2CE")
		_add_concert_gauge(ally, res_gain)

		if chain_mult > 1.01:
			var tgt_e: Dictionary = _get_locked_enemy()
			if not tgt_e.is_empty():
				var wave_b: Dictionary = _apply_attack_to_enemy(ally, tgt_e, {
					"power_mult": 1.25, "element": elem, "positional": "any",
					"positional_bonus_mult": 1.0, "aggro_mult": 0.8, "combo_apply": "",
				}, is_wind_cancel, chain_mult)
				total_dmg += int(wave_b.get("damage", 0))

	else:
		# attack / taunt / debuff
		var tgt_e: Dictionary = tgt_e_pre
		_dispatch_art_vfx(ally, slot_idx, adef, tgt_e)

		var aoe_r: float = float(adef.get("aoe_radius_m", 0.0))
		var targets: Array[Dictionary] = []
		if aoe_r > 0.5:
			var center_p: Vector3 = tgt_e["pos"] as Vector3
			for e_cand: Dictionary in _enemies:
				if bool(e_cand["alive"]) and (e_cand["pos"] as Vector3).distance_to(center_p) <= aoe_r + 1.5:
					targets.append(e_cand)
		if targets.is_empty():
			targets.append(tgt_e)

		for e_tgt: Dictionary in targets:
			var res: Dictionary = _apply_attack_to_enemy(ally, e_tgt, adef, is_wind_cancel, chain_mult)
			total_dmg += int(res.get("damage", 0))
			if not str(res.get("combo", "")).is_empty():
				combo_triggered = str(res["combo"])
			if not str(res.get("windburst", "")).is_empty():
				windburst_triggered = str(res["windburst"])

		if kind == "taunt":
			var stats_t: Dictionary = _rpg_state.get_hero_stats(hid)
			var atk_t: float = float(stats_t.get("atk", 25))
			var max_other: float = 0.0
			for oa: Dictionary in _allies:
				if int(oa["slot"]) != int(ally["slot"]):
					max_other = maxf(max_other, float(oa["aggro"]))
			var taunt_aggro: float = maxf(120.0, atk_t * 6.5 * float(adef.get("aggro_mult", 3.5)))
			ally["aggro"] = maxf(float(ally["aggro"]) + taunt_aggro, max_other + 250.0)
			(ally["buffs"] as Array).append({"id": art_id + "_guard", "stat": "def_pct", "value": 0.25, "timer": 8.0})
			_emit_callout(ally["pos"] as Vector3, "嘲讽护盾! %s" % art_name, "combo", "#FFAE42")
			for e_tgt: Dictionary in targets:
				e_tgt["aggro_target_slot"] = int(ally["slot"])

		_add_concert_gauge(ally, res_gain)
		if is_leader and _player_ctrl != null and _player_ctrl.has_method("add_combat_trauma"):
			var t_amt: float = 0.28 if (slot_idx == 4 or not combo_triggered.is_empty()) else 0.16
			_player_ctrl.call("add_combat_trauma", t_amt)

	return {
		"ok": true,
		"art_id": art_id,
		"art_name_zh": art_name,
		"damage": total_dmg,
		"heal": total_heal,
		"wind_cancel": is_wind_cancel,
		"combo": combo_triggered,
		"windburst": windburst_triggered,
	}


func _apply_attack_to_enemy(ally: Dictionary, enemy: Dictionary, art_def: Dictionary, is_wind_cancel: bool, chain_mult: float) -> Dictionary:
	if not bool(enemy["alive"]):
		return {"damage": 0, "crit": false, "combo": "", "windburst": ""}

	var cfg: Dictionary = _get_combat_cfg()
	var hid: String = str(ally["hero_id"])
	var stats: Dictionary = _rpg_state.get_hero_stats(hid)
	var fx: Dictionary = _extract_combat_effects(stats)

	var atk_pct: float = 0.0
	var mag_pct: float = 0.0
	var crit_bonus: float = 0.0
	for bd_v: Variant in (ally["buffs"] as Array):
		var bd: Dictionary = bd_v as Dictionary
		var st: String = str(bd.get("stat", ""))
		if st == "atk_pct":
			atk_pct += float(bd.get("value", 0.0))
		elif st == "mag_pct":
			mag_pct += float(bd.get("value", 0.0))
		elif st == "crit_add":
			crit_bonus += float(bd.get("value", 0.0))

	var atk_val: float = float(stats.get("atk", 24)) * (1.0 + atk_pct)
	var mag_val: float = float(stats.get("mag", 18)) * (1.0 + mag_pct)
	var elem: String = str(art_def.get("element", "phys"))
	var offense: float = atk_val
	if elem == "holy":
		offense = mag_val
	elif elem == "wind" or elem == "flame":
		offense = maxf(atk_val, mag_val)

	var power_mult: float = float(art_def.get("power_mult", 1.0))
	var def_k: float = float(cfg.get("def_k", 100.0))
	var def_ratio: float = def_k / (def_k + maxf(0.0, float(enemy.get("def", 12))))

	var sector: String = _compute_positional_sector(ally["pos"] as Vector3, enemy)
	var pos_mult: float = 1.0
	if sector == "flank":
		pos_mult = float(cfg.get("flank_dmg_mult", 1.25)) + _effect_val(fx, ["flank_dmg"], 0.0)
	elif sector == "rear":
		pos_mult = float(cfg.get("rear_dmg_mult", 1.35))

	var req_pos: String = str(art_def.get("positional", "any"))
	var pos_matched: bool = (req_pos != "any" and sector == req_pos)
	if pos_matched:
		pos_mult = maxf(pos_mult, float(art_def.get("positional_bonus_mult", 1.50)))
		_add_concert_gauge(ally, 8.0)

	var combo_stage: String = str(enemy.get("combo_stage", ""))
	var combo_dmg_mult: float = 1.0
	if combo_stage == "break":
		combo_dmg_mult = 1.12
	elif combo_stage == "topple":
		combo_dmg_mult = 1.30
	elif combo_stage == "gale_shatter":
		combo_dmg_mult = 1.50

	var cancel_mult: float = (float(cfg.get("wind_cancel_dmg_mult", 1.35)) + _effect_val(fx, ["cancel_dmg", "wind_cancel_bonus"], 0.0)) if is_wind_cancel else 1.0
	var crit_chance: float = float(stats.get("crit", 0.08)) + crit_bonus
	if sector == "rear":
		crit_chance += _effect_val(fx, ["back_crit", "rear_crit"], 0.0)
	crit_chance = clampf(crit_chance, 0.02, 0.95)
	var is_crit: bool = (chain_mult > 1.01) or (_rng.randf() < crit_chance)
	var crit_mult: float = float(cfg.get("base_crit_mult", 1.60)) if is_crit else 1.0

	var variance: float = float(cfg.get("variance", 0.08))
	var var_mult: float = 1.0 if chain_mult > 1.01 else _rng.randf_range(1.0 - variance, 1.0 + variance)
	var vuln_mult: float = float(cfg.get("interrupt_dmg_mult", INTERRUPT_DMG_MULT)) if float(enemy.get("vuln_timer", 0.0)) > 0.0 else 1.0

	var req_combo: String = str(art_def.get("combo_apply", ""))
	var guard_stance_active: bool = bool(enemy.get("guard_stance_active", false))
	var bypass_guard: bool = bool(art_def.get("bypass_guard_stance", false))
	var breaks_guard_now: bool = guard_stance_active and (not bypass_guard) and (sector == "flank" or sector == "rear" or req_combo == "break")
	var frontal_guarded: bool = guard_stance_active and (not bypass_guard) and (not breaks_guard_now)
	var guard_mult: float = 0.45 if frontal_guarded else 1.0

	var dmg: int = maxi(1, int(round(offense * power_mult * def_ratio * pos_mult * combo_dmg_mult * cancel_mult * chain_mult * crit_mult * var_mult * vuln_mult * guard_mult)))
	_apply_damage_to_enemy(enemy, dmg, not _chain_attack_active)

	var aggro_mult: float = float(art_def.get("aggro_mult", 1.0)) * (1.0 + _effect_val(fx, ["aggro_mult", "aggro_up"], 0.0))
	ally["aggro"] = float(ally["aggro"]) + float(dmg) * maxf(0.1, aggro_mult)

	var lifesteal: float = _effect_val(fx, ["lifesteal"], 0.0)
	if lifesteal > 0.0 and dmg > 0:
		var ls_heal: int = maxi(1, int(round(float(dmg) * lifesteal)))
		_apply_heal_to_ally(ally, ls_heal)

	var epos: Vector3 = enemy["pos"] as Vector3
	var burst_col: Color = _element_color(elem)
	if _vfx != null:
		_vfx.spawn_hit_burst(epos + Vector3(0.0, 0.85, 0.0), burst_col, 1.25 if is_crit else 0.95)

	var callout_kind: String = "crit" if (is_crit or pos_matched) else "damage"
	var tag: String = "!" if is_crit else ""
	if pos_matched:
		tag += (" 侧击" if sector == "flank" else (" 背击" if sector == "rear" else ""))
	_emit_callout(epos + Vector3(0.0, 1.35, 0.0), "%d%s" % [dmg, tag], callout_kind, "#FFE074" if is_crit else "#FFF5E0")

	if frontal_guarded and bool(enemy["alive"]):
		_emit_callout(epos + Vector3(0.0, 1.65, 0.0), "铁壁格挡!", "combo", "#FFD264")
		if chain_mult <= 1.01 and bool(ally["alive"]) and float(ally.get("invuln_timer", 0.0)) <= 0.0 and float(ally.get("parry_timer", 0.0)) <= 0.0:
			var reflect_dmg: int = maxi(1, int(round(float(enemy.get("atk", 30)) * 0.14)))
			_apply_damage_to_ally(ally, reflect_dmg, int(ally["slot"]) == _leader_slot)

	if bool(enemy["alive"]) and breaks_guard_now:
		_shatter_enemy_guard_stance(ally, enemy)

	if bool(enemy["alive"]) and bool(enemy.get("telegraph_active", false)) and (req_combo == "break" or req_combo == "topple"):
		_interrupt_enemy_telegraph(ally, enemy)

	var combo_applied: String = ""
	if bool(enemy["alive"]) and not req_combo.is_empty():
		combo_applied = _try_advance_combo(ally, enemy, req_combo, offense * def_ratio)

	var burst_name: String = ""
	if bool(enemy["alive"]):
		burst_name = _try_elemental_windburst(ally, enemy, elem, power_mult, offense * def_ratio, combo_applied != "topple")

	return {
		"damage": dmg,
		"crit": is_crit,
		"sector": sector,
		"combo": combo_applied,
		"windburst": burst_name,
	}


func _interrupt_enemy_telegraph(ally: Dictionary, enemy: Dictionary) -> void:
	var cfg: Dictionary = _get_combat_cfg()
	var epos: Vector3 = enemy["pos"] as Vector3
	enemy["telegraph_active"] = false
	enemy["telegraph_elapsed"] = 0.0
	enemy["telegraph_timer"] = float(enemy.get("telegraph_interval", 8.0))
	var vuln_sec: float = float(cfg.get("interrupt_vuln_sec", INTERRUPT_VULN_SEC))
	enemy["vuln_timer"] = maxf(float(enemy.get("vuln_timer", 0.0)), vuln_sec)
	_add_concert_gauge(ally, 24.0)
	_emit_callout(epos + Vector3(0.0, 2.0, 0.0), "打断破防! 易伤+40%", "combo", "#4BF2E4")
	if _vfx != null:
		_vfx.spawn_wind_cancel_ring(epos)
		if _vfx.has_method("spawn_aoe_nova"):
			_vfx.call("spawn_aoe_nova", epos, 2.8, Color(0.28, 0.96, 0.84), "wind")
		else:
			_vfx.spawn_hit_burst(epos + Vector3(0.0, 0.9, 0.0), Color(0.28, 0.96, 0.84), 1.6)
	if _player_ctrl != null and _player_ctrl.has_method("add_combat_trauma"):
		_player_ctrl.call("add_combat_trauma", 0.28)


func _shatter_enemy_guard_stance(ally: Dictionary, enemy: Dictionary) -> void:
	if not bool(enemy.get("guard_stance_active", false)) or not bool(enemy.get("alive", false)):
		return
	var epos: Vector3 = enemy["pos"] as Vector3
	enemy["guard_stance_active"] = false
	enemy["guard_stance_timer"] = 0.0
	enemy["guard_stance_cd"] = GUARD_STANCE_CD_SEC
	enemy["vuln_timer"] = maxf(float(enemy.get("vuln_timer", 0.0)), GUARD_BREAK_VULN_SEC)
	if str(enemy.get("combo_stage", "")) != "topple":
		var durs: Dictionary = _get_combat_cfg().get("combo_stage_durations", {}) as Dictionary
		var b_dur: float = float(durs.get("break", 8.0))
		enemy["combo_stage"] = "break"
		enemy["combo_timer"] = maxf(float(enemy.get("combo_timer", 0.0)), b_dur)
		enemy["combo_max_timer"] = maxf(float(enemy.get("combo_max_timer", 1.0)), b_dur)
	_add_concert_gauge(ally, 25.0)
	_emit_callout(epos + Vector3(0.0, 2.05, 0.0), "破盾崩解! 易伤+40%", "combo", "#45F2D6")
	if _vfx != null:
		_vfx.spawn_wind_cancel_ring(epos)
		if _vfx.has_method("spawn_aoe_nova"):
			_vfx.call("spawn_aoe_nova", epos, 2.9, Color(1.0, 0.78, 0.28), "earth")
		else:
			_vfx.spawn_hit_burst(epos + Vector3(0.0, 0.9, 0.0), Color(1.0, 0.78, 0.28), 1.6)
	if _player_ctrl != null and _player_ctrl.has_method("add_combat_trauma"):
		_player_ctrl.call("add_combat_trauma", 0.28)


func _apply_damage_to_enemy(enemy: Dictionary, dmg: int, allow_lethal: bool = true) -> void:
	if dmg <= 0 or not bool(enemy["alive"]):
		return
	var next_hp: int = int(enemy["hp"]) - dmg
	if not allow_lethal:
		var alive_cnt: int = 0
		for e_check: Dictionary in _enemies:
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
		if not wmid.is_empty() and not bool(enemy.get("defeated_notified", false)) and _monster_mgr != null and _monster_mgr.has_method("mark_monster_defeated"):
			enemy["defeated_notified"] = true
			var resp_s: float = float(_get_combat_cfg().get("respawn_sec", 120.0))
			_monster_mgr.call("mark_monster_defeated", wmid, resp_s)
		var actor_v: Variant = enemy.get("actor", null)
		if actor_v is R25HD2DSpriteActor and is_instance_valid(actor_v as R25HD2DSpriteActor):
			(actor_v as R25HD2DSpriteActor).visible = false


func _try_advance_combo(ally: Dictionary, enemy: Dictionary, stage_req: String, scaled_offense: float) -> String:
	var cur: String = str(enemy.get("combo_stage", ""))
	var durs: Dictionary = _get_combat_cfg().get("combo_stage_durations", {}) as Dictionary
	var epos: Vector3 = enemy["pos"] as Vector3
	var st: Dictionary = _rpg_state.get_hero_stats(str(ally["hero_id"]))
	var fx: Dictionary = _extract_combat_effects(st)
	var break_bonus: float = _effect_val(fx, ["break_rate"], 0.0)
	var shatter_bonus: float = _effect_val(fx, ["gale_shatter_dmg"], 0.0)

	if stage_req == "break" and (cur.is_empty() or cur == "break" or cur == "gale_shatter"):
		enemy["combo_stage"] = "break"
		var b_dur: float = float(durs.get("break", 8.0)) * (1.0 + break_bonus * 0.5)
		enemy["combo_timer"] = b_dur
		enemy["combo_max_timer"] = b_dur
		_emit_callout(epos + Vector3(0.0, 1.75, 0.0), "破衡 BREAK!", "combo", "#66D9FF")
		if int(ally["slot"]) == _leader_slot:
			for oa: Dictionary in _allies:
				if int(oa["slot"]) != _leader_slot:
					oa["ai_art_cooldown"] = maxf(float(oa["ai_art_cooldown"]), 0.35)
		return "break"

	if stage_req == "topple" and cur == "break":
		enemy["combo_stage"] = "topple"
		var t_dur: float = float(durs.get("topple", 5.5))
		enemy["combo_timer"] = t_dur
		enemy["combo_max_timer"] = t_dur
		enemy["telegraph_active"] = false
		enemy["telegraph_elapsed"] = 0.0
		_emit_callout(epos + Vector3(0.0, 1.75, 0.0), "倾覆 TOPPLE!", "combo", "#FFBE42")
		if _vfx != null:
			_vfx.spawn_hit_burst(epos + Vector3(0.0, 0.65, 0.0), Color(1.0, 0.74, 0.25), 1.4)
		if int(ally["slot"]) == _leader_slot:
			for oa: Dictionary in _allies:
				if int(oa["slot"]) != _leader_slot:
					oa["ai_art_cooldown"] = maxf(float(oa["ai_art_cooldown"]), 0.35)
		return "topple"

	if stage_req == "gale_shatter" and cur == "topple":
		enemy["combo_stage"] = "gale_shatter"
		var g_dur: float = float(durs.get("gale_shatter", 2.0))
		enemy["combo_timer"] = g_dur
		enemy["combo_max_timer"] = g_dur
		var shatter_dmg: int = maxi(15, int(round(scaled_offense * (1.65 + shatter_bonus))))
		_apply_damage_to_enemy(enemy, shatter_dmg, not _chain_attack_active)
		_add_concert_gauge(ally, 22.0)
		_emit_callout(epos + Vector3(0.0, 1.95, 0.0), "风碎连携! %d" % shatter_dmg, "combo", "#5CF2D6")
		if _vfx != null:
			_vfx.spawn_wind_cancel_ring(epos)
			if _vfx.has_method("spawn_aoe_nova"):
				_vfx.call("spawn_aoe_nova", epos, 3.2, Color(0.28, 0.96, 0.82), "wind")
			else:
				_vfx.spawn_hit_burst(epos + Vector3(0.0, 0.9, 0.0), Color(0.32, 0.98, 0.84), 1.65)
		if _player_ctrl != null and _player_ctrl.has_method("add_combat_trauma"):
			_player_ctrl.call("add_combat_trauma", 0.34)
		return "gale_shatter"

	return ""


func _try_elemental_windburst(ally: Dictionary, enemy: Dictionary, elem: String, power_mult: float, scaled_offense: float, allow_topple_quake: bool = true) -> String:
	var prime: String = str(enemy.get("element_prime", ""))
	var combo_now: String = str(enemy.get("combo_stage", ""))
	var epos: Vector3 = enemy["pos"] as Vector3

	# 1. earth (or heavy phys) + existing topple -> 碎岩震波
	if allow_topple_quake and combo_now == "topple" and float(enemy.get("quake_cd", 0.0)) <= 0.0:
		if elem == "earth" or (elem == "phys" and (power_mult >= 1.35 or prime == "earth")):
			enemy["quake_cd"] = 1.6
			enemy["element_prime"] = ""
			enemy["element_prime_timer"] = 0.0
			var q_dmg: int = maxi(16, int(round(scaled_offense * 1.35)))
			for oe: Dictionary in _enemies:
				if bool(oe["alive"]) and (oe["pos"] as Vector3).distance_to(epos) <= 4.5:
					_apply_damage_to_enemy(oe, q_dmg, not _chain_attack_active)
			_add_concert_gauge(ally, 16.0)
			_record_windburst("碎岩震波", epos, "#E8B84B", Color(0.92, 0.72, 0.28), q_dmg, "earth")
			if bool(enemy["alive"]) and bool(enemy.get("guard_stance_active", false)):
				_shatter_enemy_guard_stance(ally, enemy)
			return "碎岩震波"

	# 2. wind + flame -> 烈风灼爆
	if (prime == "wind" and elem == "flame") or (prime == "flame" and elem == "wind"):
		enemy["element_prime"] = ""
		enemy["element_prime_timer"] = 0.0
		var f_dmg: int = maxi(18, int(round(scaled_offense * 1.45)))
		for oe: Dictionary in _enemies:
			if bool(oe["alive"]) and (oe["pos"] as Vector3).distance_to(epos) <= 4.2:
				_apply_damage_to_enemy(oe, f_dmg, not _chain_attack_active)
		_add_concert_gauge(ally, 18.0)
		_record_windburst("烈风灼爆", epos, "#FF7A38", Color(1.0, 0.45, 0.18), f_dmg, "flame")
		if bool(enemy["alive"]) and bool(enemy.get("guard_stance_active", false)):
			_shatter_enemy_guard_stance(ally, enemy)
		return "烈风灼爆"

	# 3. wind + holy -> 澄风愈浪
	if (prime == "wind" and elem == "holy") or (prime == "holy" and elem == "wind"):
		enemy["element_prime"] = ""
		enemy["element_prime_timer"] = 0.0
		var h_dmg: int = maxi(14, int(round(scaled_offense * 1.25)))
		_apply_damage_to_enemy(enemy, h_dmg, not _chain_attack_active)
		var team_heal: int = maxi(24, int(round(scaled_offense * 0.85)))
		for a_tgt: Dictionary in _allies:
			if bool(a_tgt["alive"]):
				_apply_heal_to_ally(a_tgt, team_heal)
		_add_concert_gauge(ally, 18.0)
		_record_windburst("澄风愈浪", epos, "#5CF2B8", Color(0.32, 0.96, 0.74), h_dmg, "holy")
		if bool(enemy["alive"]) and bool(enemy.get("guard_stance_active", false)):
			_shatter_enemy_guard_stance(ally, enemy)
		return "澄风愈浪"

	if elem in ["wind", "flame", "holy", "earth"]:
		enemy["element_prime"] = elem
		enemy["element_prime_timer"] = 10.0

	return ""


func _record_windburst(name_zh: String, pos: Vector3, hex_col: String, vfx_col: Color, dmg_val: int, style: String = "wind") -> void:
	_resonance_last_burst_zh = name_zh
	_resonance_burst_count += 1
	_emit_callout(pos + Vector3(0.0, 2.05, 0.0), "%s! %d" % [name_zh, dmg_val], "resonance", hex_col)
	if _vfx != null:
		_vfx.spawn_wind_cancel_ring(pos)
		if _vfx.has_method("spawn_aoe_nova"):
			_vfx.call("spawn_aoe_nova", pos, 3.6, vfx_col, style)
		else:
			_vfx.spawn_hit_burst(pos + Vector3(0.0, 0.95, 0.0), vfx_col, 1.6)
	if _player_ctrl != null and _player_ctrl.has_method("add_combat_trauma"):
		_player_ctrl.call("add_combat_trauma", 0.28)


func _apply_heal_to_ally(ally: Dictionary, amount: int, allow_revive: bool = false) -> int:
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
	if _rpg_state != null:
		_rpg_state.set_hero_hp(hid, new_hp)
	if gained > 0:
		_emit_callout((ally["pos"] as Vector3) + Vector3(0.0, 1.4, 0.0), "+%d" % gained, "heal", "#66F2A6")
		if _vfx != null:
			_vfx.spawn_heal_pulse(ally["pos"] as Vector3)
	return gained


func trigger_dodge() -> Dictionary:
	if not _in_combat or _chain_attack_active:
		return {"ok": false, "reason": "not_ready"}
	var leader: Dictionary = _allies[_leader_slot]
	if not bool(leader["alive"]):
		return {"ok": false, "reason": "leader_down"}
	if _dodge_cd > 0.0:
		return {"ok": false, "reason": "cooldown", "cd_remaining": _dodge_cd}

	var dir: Vector3 = _compute_dodge_direction(leader)
	var st: Dictionary = _rpg_state.get_hero_stats(str(leader["hero_id"]))
	var fx: Dictionary = _extract_combat_effects(st)
	var cd_red: float = clampf(_effect_val(fx, ["dodge_cd_reduce"], 0.0), 0.0, 0.45)
	var cfg: Dictionary = _get_combat_cfg()
	var win_sec: float = float(cfg.get("perfect_dodge_window_sec", DODGE_INVULN_SEC))
	var inv_sec: float = maxf(DODGE_INVULN_SEC, win_sec)
	_dodge_vel = dir * DODGE_SPEED_MPS
	_dodge_timer = DODGE_DASH_SEC
	_dodge_cd = DODGE_CD_SEC * (1.0 - cd_red)
	leader["action_lock_timer"] = 0.0
	leader["invuln_timer"] = inv_sec

	if _player_ctrl != null and _player_ctrl.has_method("set_combat_movement_override"):
		_player_ctrl.call("set_combat_movement_override", true, _dodge_vel)

	var perfect_hit: bool = false
	var lpos: Vector3 = leader["pos"] as Vector3

	for e_rec: Dictionary in _enemies:
		if not bool(e_rec["alive"]) or not bool(e_rec["telegraph_active"]) or bool(e_rec["telegraph_dodged"]):
			continue
		var cast_sec: float = float(e_rec["telegraph_cast_sec"])
		var elapsed: float = float(e_rec["telegraph_elapsed"])
		var rem: float = cast_sec - elapsed
		var dist: float = Vector2(lpos.x - (e_rec["pos"] as Vector3).x, lpos.z - (e_rec["pos"] as Vector3).z).length()
		var t_rad: float = float(e_rec["telegraph_radius"])
		if dist <= t_rad + 1.6 and rem <= maxf(win_sec, cast_sec * 0.28):
			_execute_perfect_evasion(e_rec, leader)
			perfect_hit = true
			break

	return {"ok": true, "perfect_evasion": perfect_hit, "perfect_dodge": perfect_hit, "invuln_sec": inv_sec}


func trigger_guard() -> Dictionary:
	if not _in_combat or _chain_attack_active:
		return {"ok": false, "reason": "not_ready"}
	var leader: Dictionary = _allies[_leader_slot]
	if not bool(leader["alive"]):
		return {"ok": false, "reason": "leader_down"}
	var g_cd: float = float(leader.get("guard_cd", 0.0))
	if g_cd > 0.0:
		return {"ok": false, "reason": "cooldown", "cd_remaining": g_cd}

	var cfg: Dictionary = _get_combat_cfg()
	var guard_dur: float = float(cfg.get("guard_duration_sec", GUARD_DURATION_SEC))
	var parry_win: float = float(cfg.get("perfect_parry_window_sec", GUARD_PARRY_WINDOW_SEC))
	var guard_cd_val: float = float(cfg.get("guard_cd_sec", GUARD_CD_SEC))

	leader["action_lock_timer"] = 0.0
	leader["guard_timer"] = guard_dur
	leader["parry_timer"] = parry_win
	leader["guard_cd"] = guard_cd_val

	var lpos: Vector3 = leader["pos"] as Vector3
	var lfwd: Vector3 = leader.get("forward", Vector3(0.0, 0.0, -1.0)) as Vector3
	var tgt_e: Dictionary = _get_locked_enemy()
	if not tgt_e.is_empty():
		var to_e: Vector3 = (tgt_e["pos"] as Vector3) - lpos
		to_e.y = 0.0
		if to_e.length_squared() > 0.001:
			lfwd = to_e.normalized()
			leader["forward"] = lfwd
	_trigger_ally_speech_bounce(leader)

	if _vfx != null and _vfx.has_method("spawn_guard_shield"):
		_vfx.call("spawn_guard_shield", lpos, lfwd, false)

	return {"ok": true, "guard_sec": guard_dur, "parry_window_sec": parry_win, "cd_sec": guard_cd_val}


func _execute_perfect_parry(enemy: Dictionary, leader: Dictionary) -> void:
	leader["parry_timer"] = 0.0
	leader["guard_timer"] = 0.0
	leader["invuln_timer"] = maxf(float(leader["invuln_timer"]), 0.35)

	var cfg: Dictionary = _get_combat_cfg()
	_start_hit_stop(0.35, 0.22)
	_add_concert_gauge(leader, 28.0)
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

	_trigger_ally_speech_bounce(leader)
	if _vfx != null:
		if _vfx.has_method("spawn_guard_shield"):
			_vfx.call("spawn_guard_shield", lpos, lfwd, true)
		if _vfx.has_method("spawn_slash_arc"):
			_vfx.call("spawn_slash_arc", lpos, epos, Color(1.0, 0.88, 0.36), 150.0, 2.7, true)

	_emit_callout(lpos + Vector3(0.0, 1.72, 0.0), "完美弹反! 破衡", "dodge", "#FFE066")

	_apply_attack_to_enemy(leader, enemy, {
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

	if _player_ctrl != null and _player_ctrl.has_method("add_combat_trauma"):
		_player_ctrl.call("add_combat_trauma", 0.32)


func _compute_dodge_direction(leader: Dictionary) -> Vector3:
	var dir: Vector3 = Vector3.ZERO
	if _is_live_3d():
		var mx: float = (1.0 if Input.is_physical_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_A) else 0.0)
		var mz: float = (1.0 if Input.is_physical_key_pressed(KEY_S) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_W) else 0.0)
		var inp: Vector2 = Vector2(mx, mz)
		if inp.length_squared() > 0.01:
			var cam_yaw: float = float(_player_ctrl.get("_cam_yaw_deg"))
			dir = Basis(Vector3.UP, deg_to_rad(cam_yaw)) * Vector3(inp.x, 0.0, inp.y)
			dir.y = 0.0
	if dir.length_squared() < 0.01:
		var tgt_e: Dictionary = _get_locked_enemy()
		if not tgt_e.is_empty():
			var away: Vector3 = (leader["pos"] as Vector3) - (tgt_e["pos"] as Vector3)
			away.y = 0.0
			if away.length_squared() > 0.001:
				var side: Vector3 = Vector3(-away.z, 0.0, away.x).normalized()
				dir = (away.normalized() * 0.55 + side * 0.82).normalized()
	if dir.length_squared() < 0.01:
		dir = Vector3(0.0, 0.0, 1.0)
	return dir.normalized()


func _execute_perfect_evasion(enemy: Dictionary, leader: Dictionary) -> void:
	enemy["telegraph_dodged"] = true
	var cfg: Dictionary = _get_combat_cfg()
	var bonus_concert: float = float(cfg.get("perfect_dodge_concert_bonus", 30.0))
	var slow_dur: float = float(cfg.get("perfect_dodge_slowmo_sec", 0.42))

	_add_concert_gauge(leader, bonus_concert)
	leader["talent_charge"] = clampf(float(leader["talent_charge"]) + 25.0, 0.0, 100.0)
	leader["wind_cancel_timer"] = float(cfg.get("wind_cancel_window_sec", 0.55))

	# Reset shortest remaining Art cooldown on leader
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

	_start_hit_stop(slow_dur, 0.25)
	_emit_callout((leader["pos"] as Vector3) + Vector3(0.0, 1.65, 0.0), "极限闪避! +30合奏", "dodge", "#66FAFF")
	if _vfx != null:
		_vfx.spawn_wind_cancel_ring(leader["pos"] as Vector3)
	if _player_ctrl != null and _player_ctrl.has_method("add_combat_trauma"):
		_player_ctrl.call("add_combat_trauma", 0.30)


func _start_hit_stop(duration_real_sec: float, scale_val: float) -> void:
	_slowmo_id += 1
	_slowmo_active = true
	_slowmo_remaining_real = maxf(_slowmo_remaining_real, duration_real_sec)
	Engine.time_scale = clampf(scale_val, 0.05, 1.0)


func trigger_assist_or_revive(ally_slot: int) -> Dictionary:
	if not _in_combat or _chain_attack_active:
		return {"ok": false, "reason": "not_ready"}
	if ally_slot < 0 or ally_slot >= _allies.size():
		return {"ok": false, "reason": "bad_slot"}
	if _concert_gauge < CONCERT_BAR_COST:
		return {"ok": false, "reason": "insufficient_concert", "gauge": _concert_gauge}

	_concert_gauge = maxf(0.0, _concert_gauge - CONCERT_BAR_COST)
	var tgt: Dictionary = _allies[ally_slot]
	var max_hp: int = maxi(1, int(tgt["max_hp"]))

	if not bool(tgt["alive"]) or int(tgt["hp"]) <= 0:
		var revive_hp: int = maxi(1, int(round(float(max_hp) * 0.45)))
		tgt["hp"] = 0
		var gained: int = _apply_heal_to_ally(tgt, revive_hp, true)
		tgt["invuln_timer"] = 1.5
		_emit_callout((tgt["pos"] as Vector3) + Vector3(0.0, 1.75, 0.0), "合奏救援! +%d" % gained, "heal", "#74FFBE")
		return {"ok": true, "mode": "revive", "slot": ally_slot, "hp_restored": gained}

	var cds: Array = tgt["art_cds"] as Array
	for ci: int in range(cds.size()):
		cds[ci] = 0.0
	var buffs: Array = tgt["buffs"] as Array
	buffs.append({"id": "assist_order", "stat": "atk_pct", "value": 0.25, "timer": 8.0})
	buffs.append({"id": "assist_guard", "stat": "def_pct", "value": 0.25, "timer": 8.0})
	var heal_amt: int = maxi(15, int(round(float(max_hp) * 0.25)))
	var h_gained: int = _apply_heal_to_ally(tgt, heal_amt, false)
	_emit_callout((tgt["pos"] as Vector3) + Vector3(0.0, 1.75, 0.0), "合奏援护! 全技就绪", "heal", "#FFE37A")
	return {"ok": true, "mode": "assist", "slot": ally_slot, "hp_restored": h_gained}


func trigger_concert_chain_attack() -> Dictionary:
	if not _in_combat or _chain_attack_active:
		return {"ok": false, "reason": "not_ready"}
	if _concert_gauge < CONCERT_MAX - 0.01:
		return {"ok": false, "reason": "need_full_concert", "gauge": _concert_gauge}
	if _get_locked_enemy().is_empty():
		return {"ok": false, "reason": "no_target"}

	_chain_order.clear()
	_chain_order.append(_leader_slot)
	for si: int in range(_allies.size()):
		if si != _leader_slot and bool(_allies[si]["alive"]):
			_chain_order.append(si)
	if not bool(_allies[_leader_slot]["alive"]):
		_chain_order.erase(_leader_slot)
	if _chain_order.is_empty():
		return {"ok": false, "reason": "no_alive_ally"}

	_concert_gauge = 0.0
	_chain_attack_active = true
	_chain_step_idx = 0
	_chain_total_damage = 0
	_chain_history.clear()

	if _player_ctrl != null and _player_ctrl.has_method("set_input_locked"):
		_player_ctrl.call("set_input_locked", true)

	var st: Dictionary = _build_chain_state()
	chain_attack_state_changed.emit(true, st)
	return {"ok": true, "chain_state": st}


func select_chain_attack_art(art_slot_idx: int) -> Dictionary:
	if not _in_combat or not _chain_attack_active:
		return {"ok": false, "reason": "not_in_chain"}
	if _chain_step_idx < 0 or _chain_step_idx >= _chain_order.size():
		return {"ok": false, "reason": "invalid_step"}

	var actor_slot: int = _chain_order[_chain_step_idx]
	var ally: Dictionary = _allies[actor_slot]
	var hid: String = str(ally["hero_id"])
	var arts_state: Dictionary = _rpg_state.get_hero_arts_state(hid)
	var active_slots: Array = arts_state.get("active_slots", []) as Array

	var clamped_slot: int = clampi(art_slot_idx, 0, 4)
	var art_id: String = ""
	if clamped_slot == 4:
		art_id = str(arts_state.get("talent_art", ""))
	elif clamped_slot < active_slots.size():
		art_id = str(active_slots[clamped_slot])
	if art_id.is_empty() and not active_slots.is_empty():
		art_id = str(active_slots[0])

	var mult: float = CHAIN_STEP_MULTS[mini(_chain_step_idx, CHAIN_STEP_MULTS.size() - 1)]
	var exec_res: Dictionary = _execute_art_for_ally(ally, clamped_slot, art_id, true, mult)
	var step_dmg: int = int(exec_res.get("damage", 0))
	_chain_total_damage += step_dmg
	_chain_history.append({
		"step": _chain_step_idx + 1,
		"hero_id": hid,
		"name_zh": str(ally["name_zh"]),
		"art_name_zh": str(exec_res.get("art_name_zh", art_id)),
		"mult": mult,
		"damage": step_dmg,
	})

	_chain_step_idx += 1
	var finale_dmg: int = 0
	var finished: bool = (_chain_step_idx >= _chain_order.size()) or _all_enemies_dead()
	if finished:
		if not _all_enemies_dead():
			finale_dmg = _trigger_chain_finale_burst()
			_chain_total_damage += finale_dmg
		_chain_attack_active = false
		if _player_ctrl != null and _player_ctrl.has_method("set_input_locked"):
			_player_ctrl.call("set_input_locked", false)
		chain_attack_state_changed.emit(false, _build_chain_state())
		if _all_enemies_dead():
			_finish_victory()
	else:
		chain_attack_state_changed.emit(true, _build_chain_state())

	return {
		"ok": true,
		"step_damage": step_dmg,
		"finale_damage": finale_dmg,
		"total_damage": _chain_total_damage,
		"finished": finished,
		"chain_state": _build_chain_state(),
	}


func _trigger_chain_finale_burst() -> int:
	var cfg: Dictionary = _get_combat_cfg()
	var def_k: float = float(cfg.get("def_k", 100.0))
	var sum_atk: float = 0.0
	for s: int in _chain_order:
		var st: Dictionary = _rpg_state.get_hero_stats(str(_allies[s]["hero_id"]))
		sum_atk += maxf(float(st.get("atk", 24)), float(st.get("mag", 20)))

	var burst_total: int = 0
	for e_rec: Dictionary in _enemies:
		if not bool(e_rec["alive"]):
			continue
		var dr: float = def_k / (def_k + maxf(0.0, float(e_rec.get("def", 12))))
		var dmg: int = maxi(40, int(round(sum_atk * (1.2 + 0.35 * float(_chain_history.size())) * dr)))
		_apply_damage_to_enemy(e_rec, dmg, true)
		burst_total += dmg
		var epos: Vector3 = e_rec["pos"] as Vector3
		if _vfx != null:
			_vfx.spawn_wind_cancel_ring(epos)
			if _vfx.has_method("spawn_aoe_nova"):
				_vfx.call("spawn_aoe_nova", epos, 4.0, Color(1.0, 0.88, 0.40), "wind")
			else:
				_vfx.spawn_hit_burst(epos + Vector3(0.0, 1.0, 0.0), Color(1.0, 0.88, 0.42), 2.0)
		_emit_callout(epos + Vector3(0.0, 2.2, 0.0), "晨风合奏终曲! %d" % dmg, "resonance", "#FFE47A")

	if _player_ctrl != null and _player_ctrl.has_method("add_combat_trauma"):
		_player_ctrl.call("add_combat_trauma", 0.55)
	return burst_total


func _build_chain_state() -> Dictionary:
	var cur_slot: int = -1
	var cur_hid: String = ""
	var mult: float = 1.5
	if _chain_attack_active and _chain_step_idx < _chain_order.size():
		cur_slot = _chain_order[_chain_step_idx]
		cur_hid = str(_allies[cur_slot]["hero_id"])
		mult = CHAIN_STEP_MULTS[mini(_chain_step_idx, CHAIN_STEP_MULTS.size() - 1)]
	return {
		"active": _chain_attack_active,
		"step_idx": _chain_step_idx,
		"total_steps": _chain_order.size(),
		"current_actor_slot": cur_slot,
		"current_hero_id": cur_hid,
		"dmg_mult": mult,
		"total_damage": _chain_total_damage,
		"history": _chain_history.duplicate(true),
	}


func use_combat_quick_item(quick_slot: int) -> Dictionary:
	if not _in_combat or _rpg_state == null:
		return {"ok": false, "reason": "not_in_combat"}
	var qitems: Array[String] = _rpg_state.get_quick_items()
	if quick_slot < 0 or quick_slot >= qitems.size():
		return {"ok": false, "reason": "bad_slot"}
	var item_id: String = qitems[quick_slot]
	if item_id.is_empty():
		return {"ok": false, "reason": "empty_slot"}
	if _rpg_state.get_item_count(item_id) <= 0:
		return {"ok": false, "reason": "out_of_stock"}

	var idef: Dictionary = _get_item_def(item_id)
	if not bool(idef.get("usable_in_combat", true)):
		return {"ok": false, "reason": "not_usable_in_combat"}

	var scope: String = str(idef.get("target_scope", "single_ally"))
	var eff: Dictionary = idef.get("effect", {}) as Dictionary
	var leader: Dictionary = _allies[_leader_slot]

	if scope == "single_enemy" or scope == "all_enemies":
		var tgt_e: Dictionary = _get_locked_enemy()
		if tgt_e.is_empty():
			return {"ok": false, "reason": "no_target"}
		if not _rpg_state.consume_item(item_id, 1):
			return {"ok": false, "reason": "consume_failed"}

		var elem: String = str(eff.get("element", "flame"))
		var base_pwr: float = float(eff.get("damage", eff.get("power", 85.0)))
		var combo_req: String = str(eff.get("combo_apply", ""))
		var cfg: Dictionary = _get_combat_cfg()
		var def_k: float = float(cfg.get("def_k", 100.0))

		var targets: Array[Dictionary] = []
		if scope == "all_enemies":
			for e_rec: Dictionary in _enemies:
				if bool(e_rec["alive"]):
					targets.append(e_rec)
		else:
			targets.append(tgt_e)

		var total_dmg: int = 0
		var burst_name: String = ""
		for e_tgt: Dictionary in targets:
			var dr: float = def_k / (def_k + maxf(0.0, float(e_tgt.get("def", 12))))
			var dmg: int = maxi(12, int(round(base_pwr * dr)))
			_apply_damage_to_enemy(e_tgt, dmg, true)
			total_dmg += dmg
			var epos: Vector3 = e_tgt["pos"] as Vector3
			if _vfx != null:
				_vfx.spawn_hit_burst(epos + Vector3(0.0, 0.85, 0.0), _element_color(elem), 1.35)
			_emit_callout(epos + Vector3(0.0, 1.4, 0.0), "%s %d" % [str(idef.get("name_zh", item_id)), dmg], "damage", "#FF9A4D")
			if bool(e_tgt["alive"]) and not combo_req.is_empty():
				_try_advance_combo(leader, e_tgt, combo_req, base_pwr * dr)
			if bool(e_tgt["alive"]):
				var b_res: String = _try_elemental_windburst(leader, e_tgt, elem, 1.4, base_pwr * dr)
				if not b_res.is_empty():
					burst_name = b_res

		_add_concert_gauge(leader, float(eff.get("concert_gain", 12.0)))
		if _all_enemies_dead():
			_finish_victory()
		return {"ok": true, "item_id": item_id, "damage": total_dmg, "windburst": burst_name}

	# Ally consumable — first sync current HP from RPG state in case caller updated HP externally
	for a_sync: Dictionary in _allies:
		var shid: String = str(a_sync["hero_id"])
		var sst: Dictionary = _rpg_state.get_hero_stats(shid)
		var shp: int = clampi(int(sst.get("hp", int(a_sync["hp"]))), 0, int(a_sync["max_hp"]))
		a_sync["hp"] = shp
		a_sync["alive"] = shp > 0

	var target_hid: String = str(leader["hero_id"])
	if eff.get("revive", false):
		for a_rec: Dictionary in _allies:
			if not bool(a_rec["alive"]):
				target_hid = str(a_rec["hero_id"])
				break
	else:
		var low_r: float = 2.0
		for a_rec: Dictionary in _allies:
			if bool(a_rec["alive"]):
				var rr: float = float(a_rec["hp"]) / float(maxi(1, int(a_rec["max_hp"])))
				if rr < low_r:
					low_r = rr
					target_hid = str(a_rec["hero_id"])

	var use_res: Dictionary = _rpg_state.use_item(item_id, target_hid, true)
	if not bool(use_res.get("ok", false)):
		return use_res

	for a_rec: Dictionary in _allies:
		var hid: String = str(a_rec["hero_id"])
		var st: Dictionary = _rpg_state.get_hero_stats(hid)
		var new_hp: int = clampi(int(st.get("hp", int(a_rec["hp"]))), 0, int(a_rec["max_hp"]))
		var old_hp: int = int(a_rec["hp"])
		a_rec["hp"] = new_hp
		a_rec["alive"] = new_hp > 0
		if new_hp > old_hp:
			_emit_callout((a_rec["pos"] as Vector3) + Vector3(0.0, 1.45, 0.0), "+%d" % (new_hp - old_hp), "heal", "#66F2A6")
			if _vfx != null:
				_vfx.spawn_heal_pulse(a_rec["pos"] as Vector3)

	var c_gain: float = float(eff.get("concert_gain", 10.0))
	if c_gain > 0.0:
		_add_concert_gauge(leader, c_gain)
	var atk_b: float = float(eff.get("buff_atk_pct", 0.0))
	if atk_b > 0.0:
		(leader["buffs"] as Array).append({"id": item_id, "stat": "atk_pct", "value": atk_b, "timer": 12.0})

	return {"ok": true, "item_id": item_id, "use_result": use_res}


func switch_leader_slot(slot_idx: int) -> bool:
	if not _in_combat or _chain_attack_active:
		return false
	_sync_squad_roster_with_rpg_state()
	if slot_idx < 0 or slot_idx >= _allies.size():
		return false
	if not bool(_allies[slot_idx]["alive"]):
		return false
	if slot_idx == _leader_slot:
		return true

	var prev_slot: int = _leader_slot
	_allies[prev_slot]["ai_art_cooldown"] = maxf(float(_allies[prev_slot]["ai_art_cooldown"]), 1.4)
	var new_leader_id: String = str(_allies[slot_idx]["hero_id"])
	var swapped_comp_idx: int = int(_allies[slot_idx]["comp_ctrl_idx"])

	_allies[prev_slot]["comp_ctrl_idx"] = swapped_comp_idx
	_allies[slot_idx]["comp_ctrl_idx"] = -1
	_leader_slot = slot_idx
	_dodge_timer = 0.0
	_dodge_vel = Vector3.ZERO
	if _rpg_state != null:
		_rpg_state.set_leader(new_leader_id)

	var new_comp_ids: Array[String] = ["", ""]
	for a_rec: Dictionary in _allies:
		var cidx: int = int(a_rec["comp_ctrl_idx"])
		if cidx >= 0 and cidx < 2:
			new_comp_ids[cidx] = str(a_rec["hero_id"])

	if _player_ctrl != null:
		if _player_ctrl.has_method("set_combat_movement_override"):
			_player_ctrl.call("set_combat_movement_override", false, Vector3.ZERO)
		if _player_ctrl.has_method("swap_live_leader_with_companion_slot") and swapped_comp_idx >= 0:
			_player_ctrl.call("swap_live_leader_with_companion_slot", swapped_comp_idx, new_leader_id, new_comp_ids)
		elif _player_ctrl.has_method("sync_active_party_visuals"):
			_player_ctrl.call("sync_active_party_visuals", new_leader_id, new_comp_ids)

	_emit_callout((_allies[_leader_slot]["pos"] as Vector3) + Vector3(0.0, 1.5, 0.0), "切换主控: %s" % str(_allies[_leader_slot]["name_zh"]), "cancel", "#8CE0FF")
	return true


func cycle_target() -> void:
	if not _in_combat or _enemies.is_empty():
		return
	var n: int = _enemies.size()
	for offset: int in range(1, n + 1):
		var cand: int = (_locked_target_idx + offset) % n
		if bool(_enemies[cand]["alive"]):
			_locked_target_idx = cand
			return


func attempt_escape() -> Dictionary:
	if not _in_combat or _ending_guard:
		return {"ok": false, "reason": "not_in_combat"}
	var tgt: Dictionary = _get_locked_enemy()
	if not tgt.is_empty() and bool(tgt.get("no_escape", false)):
		return {"ok": false, "reason": "cannot_escape"}

	var res: Dictionary = {"outcome": "escape", "source_monster_id": _source_monster_id, "rewards": {}, "level_ups": []}
	_teardown_combat()
	combat_ended.emit(res)
	return {"ok": true, "outcome": "escape"}


func _step_enemies(dt: float) -> void:
	var cfg: Dictionary = _get_combat_cfg()
	var wc_win: float = float(cfg.get("wind_cancel_window_sec", 0.55))

	for e_rec: Dictionary in _enemies:
		if not bool(e_rec["alive"]):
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

		var target_slot: int = _pick_aggro_target_slot(int(e_rec["aggro_target_slot"]))
		e_rec["aggro_target_slot"] = target_slot
		if target_slot < 0:
			continue

		var target_ally: Dictionary = _allies[target_slot]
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
			_sync_enemy_actor_visual(e_rec, false)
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
				if _monster_mgr != null and _monster_mgr.has_method("resolve_combat_ground_y"):
					next_epos.y = float(_monster_mgr.call("resolve_combat_ground_y", next_epos.x, next_epos.z, next_epos.y))
				e_rec["pos"] = next_epos
				epos = next_epos
				moving = true

		# Guard Stance state machine (wolf / skeleton / ruin_knight)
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
						e_rec["guard_stance_cd"] = GUARD_STANCE_CD_SEC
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
						e_rec["guard_stance_timer"] = GUARD_STANCE_DURATION_SEC
						_emit_callout(epos + Vector3(0.0, 1.9, 0.0), "铁壁架势! 绕背/破衡击碎", "combo", "#FFCC4D")

		# Telegraph + Normal Attack Windup state machine
		if bool(e_rec["telegraph_active"]):
			e_rec["normal_windup_active"] = false
			e_rec["normal_windup_elapsed"] = 0.0
			var elapsed: float = float(e_rec["telegraph_elapsed"]) + dt
			e_rec["telegraph_elapsed"] = elapsed
			var cast_sec: float = maxf(0.4, float(e_rec["telegraph_cast_sec"]))
			var prog: float = elapsed / cast_sec
			if prog >= 0.72 and not bool(e_rec["telegraph_wind_cancel_granted"]):
				e_rec["telegraph_wind_cancel_granted"] = true
				var l_ally: Dictionary = _allies[_leader_slot]
				l_ally["wind_cancel_timer"] = maxf(float(l_ally["wind_cancel_timer"]), wc_win)

			if elapsed >= cast_sec:
				_execute_enemy_telegraph_impact(e_rec)
				e_rec["telegraph_active"] = false
				e_rec["telegraph_elapsed"] = 0.0
				e_rec["telegraph_timer"] = float(e_rec["telegraph_interval"])
		elif bool(e_rec.get("normal_windup_active", false)):
			var nw_el: float = float(e_rec.get("normal_windup_elapsed", 0.0)) + dt
			var nw_dur: float = maxf(0.25, float(e_rec.get("normal_windup_duration", NORMAL_WINDUP_SEC)))
			if nw_el >= nw_dur:
				e_rec["normal_windup_active"] = false
				e_rec["normal_windup_elapsed"] = 0.0
				e_rec["attack_timer"] = float(e_rec["attack_interval"])
				var hit_slot: int = int(e_rec.get("normal_windup_target_slot", target_slot))
				if hit_slot < 0 or hit_slot >= _allies.size() or not bool(_allies[hit_slot]["alive"]):
					hit_slot = target_slot
				if hit_slot >= 0 and hit_slot < _allies.size():
					var h_ally: Dictionary = _allies[hit_slot]
					var h_dist: float = Vector2((h_ally["pos"] as Vector3).x - epos.x, (h_ally["pos"] as Vector3).z - epos.z).length()
					if h_dist <= float(e_rec["attack_range"]) + 1.0:
						_execute_enemy_normal_hit(e_rec, h_ally)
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
				var l_ally: Dictionary = _allies[_leader_slot]
				l_ally["wind_cancel_timer"] = maxf(float(l_ally["wind_cancel_timer"]), wc_win)
				_emit_callout(epos + Vector3(0.0, 1.85, 0.0), "⚠ %s" % str(e_rec["telegraph_name_zh"]), "combo", "#FF6844")
			else:
				var atk_t: float = float(e_rec["attack_timer"]) - dt
				if atk_t <= 0.0 and dist <= float(e_rec["attack_range"]) + 0.6:
					e_rec["normal_windup_active"] = true
					e_rec["normal_windup_elapsed"] = 0.0
					e_rec["normal_windup_target_slot"] = target_slot
					e_rec["attack_timer"] = 0.0
				else:
					e_rec["attack_timer"] = maxf(0.0, atk_t)

		_sync_enemy_actor_visual(e_rec, moving)


func _pick_aggro_target_slot(current_slot: int) -> int:
	var best_slot: int = -1
	var best_aggro: float = -1.0
	for a_rec: Dictionary in _allies:
		if not bool(a_rec["alive"]):
			continue
		var s: int = int(a_rec["slot"])
		var ag: float = float(a_rec["aggro"])
		if s == current_slot:
			ag *= 1.08
		if ag > best_aggro:
			best_aggro = ag
			best_slot = s
	return best_slot


func _execute_enemy_normal_hit(enemy: Dictionary, ally: Dictionary) -> void:
	if not bool(ally["alive"]):
		return
	var slot: int = int(ally["slot"])
	if float(ally.get("parry_timer", 0.0)) > 0.0:
		_execute_perfect_parry(enemy, ally)
		return
	if float(ally["invuln_timer"]) > 0.0:
		_emit_callout((ally["pos"] as Vector3) + Vector3(0.0, 1.45, 0.0), "闪避!", "dodge", "#66FAFF")
		return

	if _vfx != null and _vfx.has_method("spawn_slash_arc"):
		_vfx.call("spawn_slash_arc", enemy["pos"] as Vector3, ally["pos"] as Vector3, Color(1.0, 0.38, 0.24), 120.0, 2.2, false)

	var dmg: int = _compute_enemy_damage_to_ally(float(enemy["atk"]), ally)
	if float(ally.get("guard_timer", 0.0)) > 0.0:
		dmg = maxi(1, int(round(float(dmg) * 0.30)))
		_add_concert_gauge(ally, 10.0)
		_emit_callout((ally["pos"] as Vector3) + Vector3(0.0, 1.55, 0.0), "稳态格挡 -70%", "cancel", "#7AD8FF")
	_apply_damage_to_ally(ally, dmg, slot == _leader_slot)


func _execute_enemy_telegraph_impact(enemy: Dictionary) -> void:
	var epos: Vector3 = enemy["pos"] as Vector3
	var radius: float = float(enemy["telegraph_radius"])
	var t_mult: float = float(enemy["telegraph_mult"])

	if _vfx != null:
		if _vfx.has_method("spawn_aoe_nova"):
			_vfx.call("spawn_aoe_nova", epos, clampf(radius, 2.5, 4.8), Color(1.0, 0.30, 0.16), "flame" if bool(enemy.get("is_unique", false)) else "earth")
		else:
			_vfx.spawn_hit_burst(epos + Vector3(0.0, 0.5, 0.0), Color(1.0, 0.28, 0.16), clampf(radius * 0.55, 1.1, 2.4))

	if _leader_slot >= 0 and _leader_slot < _allies.size():
		var leader_a: Dictionary = _allies[_leader_slot]
		if bool(leader_a["alive"]) and float(leader_a.get("parry_timer", 0.0)) > 0.0:
			var lpos: Vector3 = leader_a["pos"] as Vector3
			var ldist: float = Vector2(lpos.x - epos.x, lpos.z - epos.z).length()
			if ldist <= radius + 0.5:
				_execute_perfect_parry(enemy, leader_a)
				return

	for ally: Dictionary in _allies:
		if not bool(ally["alive"]):
			continue
		var apos: Vector3 = ally["pos"] as Vector3
		var dist: float = Vector2(apos.x - epos.x, apos.z - epos.z).length()
		if dist > radius:
			continue

		var slot: int = int(ally["slot"])
		if float(ally.get("parry_timer", 0.0)) > 0.0:
			_execute_perfect_parry(enemy, ally)
			continue
		if float(ally["invuln_timer"]) > 0.0:
			if slot == _leader_slot and not bool(enemy["telegraph_dodged"]):
				_execute_perfect_evasion(enemy, ally)
			else:
				_emit_callout(apos + Vector3(0.0, 1.45, 0.0), "闪避!", "dodge", "#66FAFF")
			continue

		var dmg: int = _compute_enemy_damage_to_ally(float(enemy["atk"]) * t_mult, ally)
		if float(ally.get("guard_timer", 0.0)) > 0.0:
			dmg = maxi(1, int(round(float(dmg) * 0.30)))
			_add_concert_gauge(ally, 10.0)
			_emit_callout(apos + Vector3(0.0, 1.55, 0.0), "稳态格挡 -70%", "cancel", "#7AD8FF")
		_apply_damage_to_ally(ally, dmg, slot == _leader_slot)


func _compute_enemy_damage_to_ally(raw_atk: float, ally: Dictionary) -> int:
	var cfg: Dictionary = _get_combat_cfg()
	var def_k: float = float(cfg.get("def_k", 100.0))
	var hid: String = str(ally["hero_id"])
	var stats: Dictionary = _rpg_state.get_hero_stats(hid)
	var def_pct: float = 0.0
	for bd_v: Variant in (ally["buffs"] as Array):
		var bd: Dictionary = bd_v as Dictionary
		if str(bd.get("stat", "")) == "def_pct":
			def_pct += float(bd.get("value", 0.0))
	var eff_def: float = float(stats.get("def", 14)) * (1.0 + def_pct)
	var def_ratio: float = def_k / (def_k + maxf(0.0, eff_def))
	var fx: Dictionary = _extract_combat_effects(stats)
	var dmg_red: float = clampf(_effect_val(fx, ["dmg_taken_reduce"], 0.0), 0.0, 0.5)
	return maxi(1, int(round(raw_atk * def_ratio * (1.0 - dmg_red))))


func _apply_damage_to_ally(ally: Dictionary, dmg: int, is_leader: bool) -> void:
	var hid: String = str(ally["hero_id"])
	var new_hp: int = maxi(0, int(ally["hp"]) - dmg)
	ally["hp"] = new_hp
	ally["hit_flash_timer"] = 0.14
	if new_hp <= 0:
		ally["alive"] = false
		ally["aggro"] = 0.0
	if _rpg_state != null:
		_rpg_state.set_hero_hp(hid, new_hp)

	var apos: Vector3 = ally["pos"] as Vector3
	_emit_callout(apos + Vector3(0.0, 1.35, 0.0), "-%d" % dmg, "damage", "#FF6464")
	if _vfx != null:
		_vfx.spawn_hit_burst(apos + Vector3(0.0, 0.8, 0.0), Color(1.0, 0.32, 0.30), 0.95)
	if is_leader and _player_ctrl != null and _player_ctrl.has_method("add_combat_trauma"):
		_player_ctrl.call("add_combat_trauma", 0.24)


func _sync_enemy_actor_visual(enemy: Dictionary, moving: bool) -> void:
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
	if not wmid.is_empty() and _monster_mgr != null and _monster_mgr.has_method("set_monster_combat_pose"):
		_monster_mgr.call("set_monster_combat_pose", wmid, enemy["pos"] as Vector3, enemy["forward"] as Vector3, anim_mode, tint)
		return

	var actor_v: Variant = enemy.get("actor", null)
	if not (actor_v is R25HD2DSpriteActor):
		return
	var actor: R25HD2DSpriteActor = actor_v as R25HD2DSpriteActor
	if not is_instance_valid(actor):
		return
	_set_n3d_pos(actor, enemy["pos"] as Vector3)
	actor.set_facing_dir(enemy["forward"] as Vector3)
	actor.set_motion_state(anim_mode, Vector3.ZERO)
	var mat_v: Variant = actor.get("_mat")
	if mat_v is ShaderMaterial:
		(mat_v as ShaderMaterial).set_shader_parameter("tint", tint)


func _update_vfx_rings() -> void:
	if _vfx == null:
		return
	var tgt_e: Dictionary = _get_locked_enemy()
	if tgt_e.is_empty():
		_vfx.clear_all()
		return

	var l_ally: Dictionary = _allies[_leader_slot]
	var sector: String = _compute_positional_sector(l_ally["pos"] as Vector3, tgt_e)
	var epos: Vector3 = tgt_e["pos"] as Vector3
	_vfx.update_target_ring(epos, tgt_e["forward"] as Vector3, float(tgt_e.get("ring_radius", 1.2)), true, sector)

	var aggro_slot: int = int(tgt_e.get("aggro_target_slot", -1))
	if aggro_slot >= 0 and aggro_slot < _allies.size() and bool(_allies[aggro_slot]["alive"]):
		var hpos: Vector3 = _allies[aggro_slot]["pos"] as Vector3
		_vfx.update_aggro_ring(hpos, true)
		_vfx.update_aggro_tether(epos, hpos, true)
	else:
		_vfx.update_aggro_ring(Vector3.ZERO, false)
		_vfx.update_aggro_tether(Vector3.ZERO, Vector3.ZERO, false)

	var t_active: bool = bool(tgt_e.get("telegraph_active", false))
	var t_prog: float = 0.0
	if t_active:
		t_prog = clampf(float(tgt_e["telegraph_elapsed"]) / maxf(0.1, float(tgt_e["telegraph_cast_sec"])), 0.0, 1.0)
	_vfx.update_enemy_telegraph(epos, float(tgt_e.get("telegraph_radius", 3.8)), t_prog, t_active)

	var gs_active: bool = bool(tgt_e.get("guard_stance_active", false))
	if _vfx.has_method("update_enemy_guard_stance"):
		_vfx.call("update_enemy_guard_stance", epos, float(tgt_e.get("ring_radius", 1.2)) + 0.15, gs_active)

	var nw_active: bool = bool(tgt_e.get("normal_windup_active", false))
	var nw_prog: float = 0.0
	if nw_active:
		nw_prog = clampf(float(tgt_e.get("normal_windup_elapsed", 0.0)) / maxf(0.1, float(tgt_e.get("normal_windup_duration", NORMAL_WINDUP_SEC))), 0.0, 1.0)
	if _vfx.has_method("update_enemy_normal_windup"):
		_vfx.call("update_enemy_normal_windup", epos, nw_prog, nw_active)


func _compute_positional_sector(attacker_pos: Vector3, enemy: Dictionary) -> String:
	var epos: Vector3 = enemy.get("pos", Vector3.ZERO) as Vector3
	var efwd: Vector3 = enemy.get("forward", Vector3(0.0, 0.0, 1.0)) as Vector3
	var to_att: Vector3 = attacker_pos - epos
	to_att.y = 0.0
	if to_att.length_squared() < 0.0001:
		return "front"
	var dir: Vector3 = to_att.normalized()
	var fwd_xz: Vector3 = Vector3(efwd.x, 0.0, efwd.z).normalized()
	if fwd_xz.length_squared() < 0.0001:
		fwd_xz = Vector3(0.0, 0.0, 1.0)
	var d: float = dir.dot(fwd_xz)
	if d >= 0.5:
		return "front"
	if d <= -0.5:
		return "rear"
	return "flank"


func _add_concert_gauge(ally: Dictionary, base_amount: float) -> void:
	if base_amount <= 0.0:
		return
	var stats: Dictionary = _rpg_state.get_hero_stats(str(ally["hero_id"]))
	var fx: Dictionary = _extract_combat_effects(stats)
	var mult: float = 1.0 + _effect_val(fx, ["concert_gain_mult", "concert_mult"], 0.0)
	_concert_gauge = clampf(_concert_gauge + base_amount * mult, 0.0, CONCERT_MAX)


func _ensure_valid_locked_target() -> void:
	if _enemies.is_empty():
		_locked_target_idx = -1
		return
	if _locked_target_idx >= 0 and _locked_target_idx < _enemies.size() and bool(_enemies[_locked_target_idx]["alive"]):
		return
	for i: int in range(_enemies.size()):
		if bool(_enemies[i]["alive"]):
			_locked_target_idx = i
			return
	_locked_target_idx = -1


func _get_locked_enemy() -> Dictionary:
	if _locked_target_idx < 0 or _locked_target_idx >= _enemies.size():
		return {}
	var e: Dictionary = _enemies[_locked_target_idx]
	if bool(e["alive"]):
		return e
	return {}


func _all_enemies_dead() -> bool:
	for e: Dictionary in _enemies:
		if bool(e["alive"]):
			return false
	return true


func _all_allies_dead() -> bool:
	for a: Dictionary in _allies:
		if bool(a["alive"]):
			return false
	return true


func _finish_victory() -> void:
	if _ending_guard:
		return
	_ending_guard = true

	var exp_sum: int = 0
	var bonus_exp_sum: int = 0
	var wp_sum: int = 0
	var sp_sum: int = 0
	var gold_sum: int = 0
	var loot_map: Dictionary = {}
	var equip_ids: Array[String] = []

	for e_rec: Dictionary in _enemies:
		var sp_id: String = str(e_rec["species_id"])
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

	# Ensure downed allies revive at 1 HP cleanly post-victory
	if _rpg_state != null:
		for a_rec: Dictionary in _allies:
			if int(a_rec["hp"]) <= 0:
				_rpg_state.set_hero_hp(str(a_rec["hero_id"]), 1)

	var reward_res: Dictionary = {}
	if _rpg_state != null:
		reward_res = _rpg_state.add_battle_rewards(exp_sum, bonus_exp_sum, wp_sum, sp_sum, gold_sum, loot_items, equip_ids)

	if _monster_mgr != null and _monster_mgr.has_method("mark_monster_defeated"):
		var resp_sec: float = float(_get_combat_cfg().get("respawn_sec", 120.0))
		for e_def: Dictionary in _enemies:
			var wmid: String = str(e_def.get("world_monster_id", ""))
			if wmid.is_empty() and int(e_def["idx"]) == 0 and not _source_monster_id.is_empty():
				if _monster_mgr.has_method("has_monster") and bool(_monster_mgr.call("has_monster", _source_monster_id)):
					wmid = _source_monster_id
			if not wmid.is_empty() and not bool(e_def.get("defeated_notified", false)):
				e_def["defeated_notified"] = true
				_monster_mgr.call("mark_monster_defeated", wmid, resp_sec)

	_teardown_combat()
	var result: Dictionary = {
		"outcome": "victory",
		"source_monster_id": _source_monster_id,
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


func _finish_defeat() -> void:
	if _ending_guard:
		return
	_ending_guard = true
	if _rpg_state != null:
		for a_rec: Dictionary in _allies:
			var safe_hp: int = maxi(1, int(round(float(a_rec["max_hp"]) * 0.25)))
			_rpg_state.set_hero_hp(str(a_rec["hero_id"]), safe_hp)
	_teardown_combat()
	combat_ended.emit({
		"outcome": "defeat",
		"source_monster_id": _source_monster_id,
		"rewards": {},
		"level_ups": [],
	})


func _teardown_combat() -> void:
	_in_combat = false
	_chain_attack_active = false
	_slowmo_active = false
	_slowmo_remaining_real = 0.0
	Engine.time_scale = 1.0

	if _player_ctrl != null and is_instance_valid(_player_ctrl):
		if _player_ctrl.has_method("set_combat_movement_override"):
			_player_ctrl.call("set_combat_movement_override", false, Vector3.ZERO)
		if _player_ctrl.has_method("set_combat_companion_override"):
			_player_ctrl.call("set_combat_companion_override", false)
		if _player_ctrl.has_method("set_input_locked"):
			_player_ctrl.call("set_input_locked", false)
		if _player_ctrl.has_method("exit_combat_camera"):
			_player_ctrl.call("exit_combat_camera", false)

	if _vfx != null:
		_vfx.clear_all()
	if _monster_mgr != null and _monster_mgr.has_method("clear_combat_engaged_monsters"):
		_monster_mgr.call("clear_combat_engaged_monsters")
	_free_combat_actors_root()


func get_leader_positional_sector() -> String:
	if not _in_combat or _leader_slot < 0 or _leader_slot >= _allies.size():
		return "front"
	var tgt_e: Dictionary = _get_locked_enemy()
	if tgt_e.is_empty():
		return "front"
	return _compute_positional_sector(_allies[_leader_slot]["pos"] as Vector3, tgt_e)


func set_leader_world_pos(pos: Vector3) -> void:
	if not _in_combat or _leader_slot < 0 or _leader_slot >= _allies.size():
		return
	_allies[_leader_slot]["pos"] = pos
	if _is_live_3d():
		var pb: CharacterBody3D = _player_ctrl.get("player_body") as CharacterBody3D
		_set_n3d_pos(pb, pos)
		pb.reset_physics_interpolation()


func get_combat_hud_snapshot() -> Dictionary:
	if not _in_combat:
		return {"in_combat": false, "chain_attack_active": false, "chain_attack": {"active": false}}
	_sync_squad_roster_with_rpg_state()

	var leader: Dictionary = _allies[_leader_slot]
	var tgt_e: Dictionary = _get_locked_enemy()
	var leader_sector: String = _compute_positional_sector(leader["pos"] as Vector3, tgt_e) if not tgt_e.is_empty() else "front"
	var wc_rem: float = float(leader["wind_cancel_timer"])

	var target_snap: Dictionary = {}
	var aggro_holder_id_top: String = ""
	if not tgt_e.is_empty():
		var ag_slot: int = int(tgt_e.get("aggro_target_slot", -1))
		var ag_name: String = str(_allies[ag_slot]["name_zh"]) if (ag_slot >= 0 and ag_slot < _allies.size()) else ""
		aggro_holder_id_top = str(_allies[ag_slot]["hero_id"]) if (ag_slot >= 0 and ag_slot < _allies.size()) else ""
		var t_active: bool = bool(tgt_e.get("telegraph_active", false))
		var t_prog: float = (float(tgt_e["telegraph_elapsed"]) / maxf(0.1, float(tgt_e["telegraph_cast_sec"]))) if t_active else 0.0
		var nw_active: bool = bool(tgt_e.get("normal_windup_active", false))
		var nw_prog: float = (float(tgt_e.get("normal_windup_elapsed", 0.0)) / maxf(0.1, float(tgt_e.get("normal_windup_duration", NORMAL_WINDUP_SEC)))) if nw_active else 0.0
		var v_timer: float = float(tgt_e.get("vuln_timer", 0.0))
		target_snap = {
			"idx": int(tgt_e["idx"]),
			"world_monster_id": str(tgt_e.get("world_monster_id", "")),
			"species_id": str(tgt_e["species_id"]),
			"name_zh": str(tgt_e["name_zh"]),
			"title_zh": str(tgt_e["title_zh"]),
			"level": int(tgt_e["level"]),
			"is_unique": bool(tgt_e["is_unique"]),
			"weakness_zh": str(tgt_e.get("weakness_zh", "风系弱点")),
			"weakness_elem": str(tgt_e.get("weakness_elem", "wind")),
			"hp": int(tgt_e["hp"]),
			"max_hp": int(tgt_e["max_hp"]),
			"hp_ratio": clampf(float(tgt_e["hp"]) / float(maxi(1, int(tgt_e["max_hp"]))), 0.0, 1.0),
			"combo_stage": str(tgt_e["combo_stage"]),
			"combo_timer": float(tgt_e["combo_timer"]),
			"combo_max_timer": float(tgt_e["combo_max_timer"]),
			"element_prime": str(tgt_e["element_prime"]),
			"element_prime_timer": float(tgt_e["element_prime_timer"]),
			"aggro_target_slot": ag_slot,
			"aggro_holder_id": aggro_holder_id_top,
			"aggro_holder_name_zh": ag_name,
			"telegraph_active": t_active,
			"telegraph_name_zh": str(tgt_e["telegraph_name_zh"]),
			"telegraph_progress": clampf(t_prog, 0.0, 1.0),
			"telegraph_radius": float(tgt_e["telegraph_radius"]),
			"telegraph_interruptible": true,
			"guard_stance_active": bool(tgt_e.get("guard_stance_active", false)),
			"guard_stance_timer": float(tgt_e.get("guard_stance_timer", 0.0)),
			"vuln_active": v_timer > 0.0,
			"vuln_timer": v_timer,
			"normal_windup_active": nw_active,
			"normal_windup_progress": clampf(nw_prog, 0.0, 1.0),
			"pos": tgt_e["pos"] as Vector3,
			"world_pos": tgt_e["pos"] as Vector3,
			"forward": tgt_e["forward"] as Vector3,
		}

	var enemies_arr: Array[Dictionary] = []
	for e_rec: Dictionary in _enemies:
		enemies_arr.append({
			"idx": int(e_rec["idx"]),
			"world_monster_id": str(e_rec.get("world_monster_id", "")),
			"species_id": str(e_rec["species_id"]),
			"name_zh": str(e_rec["name_zh"]),
			"title_zh": str(e_rec["title_zh"]),
			"is_unique": bool(e_rec["is_unique"]),
			"weakness_zh": str(e_rec.get("weakness_zh", "风系弱点")),
			"weakness_elem": str(e_rec.get("weakness_elem", "wind")),
			"level": int(e_rec["level"]),
			"hp": int(e_rec["hp"]),
			"max_hp": int(e_rec["max_hp"]),
			"alive": bool(e_rec["alive"]),
			"combo_stage": str(e_rec["combo_stage"]),
			"element_prime": str(e_rec["element_prime"]),
			"pos": e_rec["pos"] as Vector3,
			"world_pos": e_rec["pos"] as Vector3,
		})

	var locked_aggro_slot: int = int(tgt_e.get("aggro_target_slot", -1)) if not tgt_e.is_empty() else -1
	var party_arr: Array[Dictionary] = []
	for a_rec: Dictionary in _allies:
		var s_idx: int = int(a_rec["slot"])
		var cds_copy: Array[float] = []
		for c_v: Variant in (a_rec["art_cds"] as Array):
			cds_copy.append(float(c_v))
		party_arr.append({
			"slot": s_idx,
			"hero_id": str(a_rec["hero_id"]),
			"name_zh": str(a_rec["name_zh"]),
			"role": str(a_rec["role"]),
			"hp": int(a_rec["hp"]),
			"max_hp": int(a_rec["max_hp"]),
			"hp_ratio": clampf(float(a_rec["hp"]) / float(maxi(1, int(a_rec["max_hp"]))), 0.0, 1.0),
			"alive": bool(a_rec["alive"]),
			"is_leader": s_idx == _leader_slot,
			"has_aggro": s_idx == locked_aggro_slot,
			"aggro": float(a_rec["aggro"]),
			"art_cds": cds_copy,
			"talent_charge": float(a_rec["talent_charge"]),
			"pos": a_rec["pos"] as Vector3,
			"world_pos": a_rec["pos"] as Vector3,
		})

	var l_hid: String = str(leader["hero_id"])
	var l_arts_state: Dictionary = _rpg_state.get_hero_arts_state(l_hid)
	var active_slots: Array = l_arts_state.get("active_slots", []) as Array
	var l_cds: Array = leader["art_cds"] as Array
	var l_max_cds: Array = leader["art_max_cds"] as Array
	var leader_arts_arr: Array[Dictionary] = []

	for idx: int in range(4):
		var aid: String = str(active_slots[idx]) if idx < active_slots.size() else ""
		var adef: Dictionary = _rpg_state.get_art_effective_data(l_hid, aid) if not aid.is_empty() else {}
		var cd_r: float = float(l_cds[idx]) if idx < l_cds.size() else 0.0
		var cd_m: float = float(l_max_cds[idx]) if idx < l_max_cds.size() else 1.0
		var pos_req: String = str(adef.get("positional", "any"))
		leader_arts_arr.append({
			"slot_idx": idx,
			"art_id": aid,
			"name_zh": str(adef.get("name_zh", "")),
			"is_talent": false,
			"element": str(adef.get("element", "phys")),
			"kind": str(adef.get("kind", "attack")),
			"positional": pos_req,
			"positional_match": (pos_req != "any" and pos_req == leader_sector),
			"combo_apply": str(adef.get("combo_apply", "")),
			"cd_remaining": cd_r,
			"cd_max": cd_m,
			"ready": (not aid.is_empty()) and cd_r <= 0.0 and bool(leader["alive"]),
			"wind_cancel_lit": wc_rem > 0.0 and cd_r <= 0.0,
			"desc_zh": str(adef.get("desc_zh", "")),
		})

	var t_aid: String = str(l_arts_state.get("talent_art", ""))
	var t_def: Dictionary = _rpg_state.get_art_effective_data(l_hid, t_aid) if not t_aid.is_empty() else {}
	var t_pos_req: String = str(t_def.get("positional", "any"))
	leader_arts_arr.append({
		"slot_idx": 4,
		"art_id": t_aid,
		"name_zh": str(t_def.get("name_zh", "")),
		"is_talent": true,
		"element": str(t_def.get("element", "wind")),
		"kind": str(t_def.get("kind", "attack")),
		"positional": t_pos_req,
		"positional_match": (t_pos_req != "any" and t_pos_req == leader_sector),
		"combo_apply": str(t_def.get("combo_apply", "")),
		"cd_remaining": maxf(0.0, 100.0 - float(leader["talent_charge"])),
		"cd_max": 100.0,
		"ready": float(leader["talent_charge"]) >= 99.9 and bool(leader["alive"]),
		"wind_cancel_lit": wc_rem > 0.0 and float(leader["talent_charge"]) >= 99.9,
		"desc_zh": str(t_def.get("desc_zh", "")),
	})

	var q_snaps: Array[Dictionary] = []
	var q_ids: Array[String] = _rpg_state.get_quick_items()
	for qi: int in range(q_ids.size()):
		var qid: String = q_ids[qi]
		var idef: Dictionary = _get_item_def(qid) if not qid.is_empty() else {}
		var cnt: int = _rpg_state.get_item_count(qid) if not qid.is_empty() else 0
		q_snaps.append({
			"slot_idx": qi,
			"item_id": qid,
			"name_zh": str(idef.get("name_zh", qid)),
			"count": cnt,
			"category": str(idef.get("category", "")),
			"usable_now": (not qid.is_empty()) and cnt > 0 and bool(idef.get("usable_in_combat", true)),
		})

	var cfg_snap: Dictionary = _get_combat_cfg()
	var g_cd_val: float = float(leader.get("guard_cd", 0.0))
	var g_max_cd_val: float = float(cfg_snap.get("guard_cd_sec", GUARD_CD_SEC))
	return {
		"in_combat": true,
		"source_monster_id": _source_monster_id,
		"combat_time_sec": _combat_time_sec,
		"leader_slot": _leader_slot,
		"leader_id": l_hid,
		"leader_sector": leader_sector,
		"player_sector": leader_sector,
		"aggro_holder_id": aggro_holder_id_top,
		"wind_cancel_active": wc_rem > 0.0,
		"wind_cancel_ready": wc_rem > 0.0,
		"wind_cancel_remaining": wc_rem,
		"dodge_cd": _dodge_cd,
		"dodge_max_cd": DODGE_CD_SEC,
		"dodge_ready": _dodge_cd <= 0.0 and bool(leader["alive"]),
		"guard_cd": g_cd_val,
		"guard_max_cd": g_max_cd_val,
		"guard_ready": g_cd_val <= 0.0 and bool(leader["alive"]),
		"guard_active": float(leader.get("guard_timer", 0.0)) > 0.0,
		"action_gcd": float(leader.get("action_lock_timer", 0.0)),
		"concert_gauge": _concert_gauge,
		"concert_bars": int(floor(_concert_gauge / CONCERT_BAR_COST)),
		"chain_attack_active": _chain_attack_active,
		"chain_attack": _build_chain_state(),
		"target": target_snap,
		"enemies": enemies_arr,
		"party": party_arr,
		"leader_arts": leader_arts_arr,
		"resonance": {
			"last_burst_zh": _resonance_last_burst_zh,
			"active_prime": str(tgt_e.get("element_prime", "")) if not tgt_e.is_empty() else "",
			"burst_count": _resonance_burst_count,
		},
		"quick_items": q_snaps,
	}


func _emit_callout(world_pos: Vector3, text: String, kind: String, color_hex: String) -> void:
	combat_callout.emit({
		"world_pos": world_pos,
		"text": text,
		"kind": kind,
		"color_hex": color_hex,
	})


func _element_color(elem: String) -> Color:
	match elem:
		"wind":
			return Color(0.32, 0.96, 0.78)
		"flame":
			return Color(1.0, 0.48, 0.20)
		"holy":
			return Color(1.0, 0.94, 0.56)
		"earth":
			return Color(0.90, 0.72, 0.30)
		_:
			return Color(1.0, 0.96, 0.84)


func _element_hex(elem: String) -> String:
	match elem:
		"wind":
			return "#64F5C8"
		"flame":
			return "#FF8B42"
		"holy":
			return "#FFE97A"
		"earth":
			return "#E8C054"
		_:
			return "#F2F7FF"
