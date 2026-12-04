extends Node
class_name RPGState

## Flattened RPG Progression, 8-Slot Equipment, Arts/Skills, 5-Category
## Inventory/Pouch, Bidirectional Economy, Quest State Machine, OOC Recovery,
## Wind-Seal Awakening, 7-Hub Waystones & Crash-Safe Atomic Save/Load Engine.

const InventoryEconomyHelper := preload("res://core/rpg_inventory_economy.gd")
const QuestsSaveHelper := preload("res://core/rpg_quests_save.gd")

signal state_changed(section: String)
signal hero_leveled_up(hero_id: String, new_level: int, gains: Dictionary)
signal toast_requested(text: String, kind: String)
signal quest_updated(quest_id: String, new_status: String)
signal tracked_quest_changed(snapshot: Dictionary)
signal wind_seal_awakened(stage: int, info: Dictionary)
signal party_auto_recovered(info: Dictionary)

const SAVE_VERSION: int = 3
const R39_SAVE_VERSION: int = 2
const R40_SAVE_VERSION: int = 3
const DEFAULT_DB_PATH: String = "res://data/round40/r40_rpg_database.json"
const R40_DB_PATH: String = "res://data/round40/r40_rpg_database.json"

const DEFAULT_EQUIP_SLOTS: Array[String] = [
	"weapon", "offhand", "head", "body", "hands", "feet", "acc1", "acc2"
]
const CORE_STATS: Array[String] = [
	"max_hp", "atk", "mag", "def", "agi", "crit"
]
const POTENTIAL_STATS: Array[String] = [
	"max_hp", "atk", "mag", "def", "agi"
]
const ITEM_CATEGORIES: Array[String] = [
	"consumable", "tactical", "pouch", "material", "key"
]
const DEFAULT_POTENTIAL_GAINS: Dictionary = {
	"max_hp": 14.0,
	"atk": 2.0,
	"mag": 2.0,
	"def": 2.0,
	"agi": 1.0,
}
const POTENTIAL_PTS_PER_LEVEL: int = 2
const MAX_ACTIVE_SQUAD: int = 3
const MAX_GEM_SLOTS: int = 2
const MAX_ACTIVE_ARTS: int = 4
const MAX_POUCH_SLOTS: int = 3
const MAX_QUICK_ITEMS: int = 4
const SURPLUS_MATERIAL_KEEP_QTY: int = 3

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

var _inv_eco: RefCounted = null
var _quests_save: RefCounted = null

# Loaded database tables (read-only after setup)
var _db: Dictionary = {}
var _db_path: String = DEFAULT_DB_PATH
var _level_cap: int = 30
var _xp_table: Array[int] = []
var _combat_config: Dictionary = {}
var _heroes_db: Dictionary = {}
var _hero_order: Array[String] = []
var _equip_slots: Array[String] = DEFAULT_EQUIP_SLOTS.duplicate()
var _equip_slot_labels_zh: Dictionary = {}
var _equipment_db: Dictionary = {}
var _equipment_sets_db: Dictionary = {}
var _chime_gems_db: Dictionary = {}
var _arts_db: Dictionary = {}
var _items_db: Dictionary = {}
var _alchemy_recipes_db: Array[Dictionary] = []
var _forge_enhance_costs_db: Array[Dictionary] = []
var _enemies_db: Dictionary = {}
var _potential_gains: Dictionary = DEFAULT_POTENTIAL_GAINS.duplicate()
var _crit_is_ratio: bool = true
var _chest_rewards_db: Dictionary = {}
var _quests_db: Dictionary = {}
var _quest_order: Array[String] = []
var _waystones_db: Dictionary = {}
var _waystone_order: Array[String] = []

# Authoritative mutable game state
var _gold: int = 680
var _bonus_exp_pool: int = 0
var _active_squad: Array[String] = []
var _leader_id: String = "aren"
var _heroes: Dictionary = {}
var _hero_mods: Dictionary = {}
var _owned_equipment: Dictionary = {}
var _owned_gems: Dictionary = {}
var _inventory: Dictionary = {}
var _pouch_slots: Array[Dictionary] = []
var _quick_items: Array[String] = []
var _opened_chests: Dictionary = {}
var _quest_states: Dictionary = {}
var _quest_progress: Dictionary = {}
var _tracked_quest_id: String = ""
var _gather_stats: Dictionary = {"total": 0, "items_total": 0, "by_kind": {}, "by_item": {}}
var _visited_world_gates: Array[String] = []
var _wind_seal_stage: int = 0
var _discovered_waystones: Dictionary = {}

# R43 Chapter 1 Story State (Proposal X + Warm-Night/Dawn Lighting)
const R43_RUNTIME_KEY_ITEMS: Dictionary = {
	"item_key_pressure_gauge": {
		"id": "item_key_pressure_gauge",
		"name_zh": "破损联邦压力表",
		"category": "key",
		"rarity": "rare",
		"price": 0,
		"sell_price": 0,
		"shop_id": "",
		"icon_key": "item_key",
		"usable_in_field": false,
		"usable_in_combat": false,
		"target_scope": "none",
		"effect": {},
		"source_zh": "第一章 · 西境古磨坊风道焊口",
		"desc_zh": "卡在西境古磨坊风闸门焊口旁侧的半块联邦制式压力表，内部双簧减压芯刻有铁砧关市军工暗记。",
	},
	"item_key_canal_bronze": {
		"id": "item_key_canal_bronze",
		"name_zh": "旧水渠铜匙",
		"category": "key",
		"rarity": "epic",
		"price": 0,
		"sell_price": 0,
		"shop_id": "",
		"icon_key": "item_key",
		"usable_in_field": false,
		"usable_in_combat": false,
		"target_scope": "none",
		"effect": {},
		"source_zh": "第一章 · 莫里斯官邸夜议交付",
		"desc_zh": "莫里斯镇长暗藏多年的方孔青铜暗道钥匙，可开启通往西山灰烬走私竖井的旧水渠暗门。",
	},
}

var _ch1_stage: int = 0
var _ch1_flags: Dictionary = {}
var _ch1_choices: Dictionary = {}
var _ch1_completed: bool = false
var _ch1_atmosphere_override: String = ""
var _kai_companion_active: bool = false

# Out-of-combat auto-recovery tracking
var _ooc_idle_sec: float = 0.0
var _ooc_hp_frac: Dictionary = {}
var _ooc_recovering: bool = false
var _ooc_was_not_full: bool = false
var _cached_full_hp: bool = true
var _full_hp_dirty: bool = true
var _ooc_idle_snap: Dictionary = {}
var _ooc_idle_snap_delay: float = -1.0
var _ooc_idle_snap_rate: float = -1.0


func _init() -> void:
	_ensure_helpers()


func _ensure_helpers() -> void:
	if _inv_eco == null:
		_inv_eco = InventoryEconomyHelper.new(self)
	if _quests_save == null:
		_quests_save = QuestsSaveHelper.new(self)


# ============================================================================
# Lifecycle & Database Loading
# ============================================================================

func setup(db_path: String = R40_DB_PATH) -> bool:
	_ensure_helpers()
	var target_path: String = db_path
	if (
		target_path.is_empty()
		or target_path == "res://data/round35/r35_rpg_database.json"
		or target_path == "res://data/round37/r37_rpg_database.json"
		or target_path == "res://data/round38/r38_rpg_database.json"
		or target_path == "res://data/round39/r39_rpg_database.json"
	):
		if FileAccess.file_exists(R40_DB_PATH) or FileAccess.file_exists(ProjectSettings.globalize_path(R40_DB_PATH)):
			target_path = R40_DB_PATH

	_db_path = target_path
	if not FileAccess.file_exists(target_path):
		push_error("RPGState: database file not found: %s" % target_path)
		_quests_save.clear_tables()
		return false
	var raw: String = FileAccess.get_file_as_string(target_path)
	if raw.is_empty():
		push_error("RPGState: database file is empty: %s" % target_path)
		_quests_save.clear_tables()
		return false
	var json: JSON = JSON.new()
	var parse_err: Error = json.parse(raw)
	if parse_err != OK or not (json.data is Dictionary):
		push_error("RPGState: failed to parse JSON (%s): %s" % [target_path, json.get_error_message()])
		_quests_save.clear_tables()
		return false

	_db = json.data as Dictionary
	_level_cap = maxi(1, int(_db.get("level_cap", 30)))
	_xp_table = _to_int_array(_db.get("xp_table", []))
	_combat_config = _db.get("combat_config", {}) as Dictionary
	_heroes_db = _db.get("heroes", {}) as Dictionary

	var raw_slots: Array[String] = _to_string_array(_db.get("equip_slots", DEFAULT_EQUIP_SLOTS))
	_equip_slots = raw_slots if raw_slots.size() == 8 else DEFAULT_EQUIP_SLOTS.duplicate()
	_equip_slot_labels_zh = _db.get("equip_slot_labels_zh", {}) as Dictionary
	_equipment_db = (_db.get("equipment", {}) as Dictionary).duplicate(true)
	for eq_v: Variant in _equipment_db.values():
		if eq_v is Dictionary:
			var eq_d: Dictionary = eq_v as Dictionary
			for k_str: String in ["desc_zh", "name_zh"]:
				if eq_d.has(k_str):
					eq_d[k_str] = _sanitize_zh_display_text(String(eq_d[k_str]))
	_equipment_sets_db = (_db.get("equipment_sets", {}) as Dictionary).duplicate(true)
	_sanitize_dict_zh_fields(_equipment_sets_db, ["name_zh", "desc_zh", "bonus_2_zh", "bonus_4_zh"])
	_chime_gems_db = (_db.get("chime_gems", {}) as Dictionary).duplicate(true)
	_sanitize_dict_zh_fields(_chime_gems_db, ["name_zh", "desc_zh", "source_zh"])
	_arts_db = (_db.get("arts", {}) as Dictionary).duplicate(true)
	_sanitize_dict_zh_fields(_arts_db, ["name_zh", "desc_zh"])
	_items_db = (_db.get("items", {}) as Dictionary).duplicate(true)
	_sanitize_dict_zh_fields(_items_db, ["name_zh", "desc_zh", "source_zh"])
	_inject_r43_runtime_items()
	_alchemy_recipes_db = _to_dict_array(_db.get("alchemy_recipes", []))
	_forge_enhance_costs_db = _to_dict_array(_db.get("forge_enhance_costs", []))
	_enemies_db = _db.get("enemies", {}) as Dictionary

	var custom_pot: Variant = _db.get("potential_gains", null)
	if custom_pot is Dictionary:
		_potential_gains = (custom_pot as Dictionary).duplicate(true)
	else:
		_potential_gains = DEFAULT_POTENTIAL_GAINS.duplicate()

	_hero_order.clear()
	for preferred_id: String in ["aren", "baron", "lina", "mia"]:
		if _heroes_db.has(preferred_id):
			_hero_order.append(preferred_id)
	for any_key: Variant in _heroes_db.keys():
		var hid: String = String(any_key)
		if not _hero_order.has(hid):
			_hero_order.append(hid)

	_crit_is_ratio = false
	for hid: String in _hero_order:
		var hcfg: Dictionary = _heroes_db.get(hid, {}) as Dictionary
		var bstats: Dictionary = hcfg.get("base_stats", {}) as Dictionary
		var cval: float = float(bstats.get("crit", 0.0))
		if cval > 0.0 and cval < 1.0:
			_crit_is_ratio = true
			break

	_quests_save.load_tables()
	reset_new_game()
	return true


func reset_new_game() -> void:
	_ensure_helpers()
	_wind_seal_stage = 0
	_ch1_stage = 0
	_ch1_flags.clear()
	_ch1_choices.clear()
	_ch1_completed = false
	_ch1_atmosphere_override = ""
	_kai_companion_active = false
	_ooc_idle_sec = 0.0
	_ooc_hp_frac.clear()
	_ooc_recovering = false
	_ooc_was_not_full = false
	_full_hp_dirty = true

	_gold = int(_db.get("starting_gold", 680))
	_bonus_exp_pool = int(_db.get("starting_bonus_exp", 160))
	_heroes.clear()
	_hero_mods.clear()
	_owned_equipment.clear()
	_owned_gems.clear()
	_inventory.clear()
	_opened_chests.clear()

	_pouch_slots.clear()
	for _i: int in range(MAX_POUCH_SLOTS):
		_pouch_slots.append({
			"item_id": "",
			"name_zh": "",
			"remaining_sec": 0.0,
			"duration_sec": 0.0,
			"mods": [],
		})

	_quick_items.clear()
	for _i: int in range(MAX_QUICK_ITEMS):
		_quick_items.append("")

	for hid: String in _hero_order:
		var hcfg: Dictionary = _heroes_db.get(hid, {}) as Dictionary
		var start_lv: int = clampi(int(hcfg.get("start_level", 1)), 1, _level_cap)
		var equipped_map: Dictionary = {}
		var def_eq: Dictionary = hcfg.get("default_equipment", {}) as Dictionary
		for slot: String in _equip_slots:
			var eq_id: String = String(def_eq.get(slot, ""))
			if eq_id != "" and _equipment_db.has(eq_id):
				equipped_map[slot] = eq_id
				_inv_eco.grant_owned_equipment(eq_id, 1)
			else:
				equipped_map[slot] = ""

		var gem_arr: Array[String] = ["", ""]
		var def_gems: Array[String] = _to_string_array(hcfg.get("default_gems", []))
		for g_idx: int in range(mini(MAX_GEM_SLOTS, def_gems.size())):
			var gem_id: String = def_gems[g_idx]
			if gem_id != "" and _chime_gems_db.has(gem_id):
				gem_arr[g_idx] = gem_id
				_owned_gems[gem_id] = int(_owned_gems.get(gem_id, 0)) + 1

		var def_arts: Array[String] = _to_string_array(hcfg.get("default_active_arts", []))
		var active_arts: Array[String] = ["", "", "", ""]
		for a_idx: int in range(mini(MAX_ACTIVE_ARTS, def_arts.size())):
			if _arts_db.has(def_arts[a_idx]):
				active_arts[a_idx] = def_arts[a_idx]

		var talent_art: String = str(hcfg.get("talent_art_id", ""))
		if talent_art != "" and not _arts_db.has(talent_art):
			talent_art = ""

		var unlocked_arts: Array[String] = []
		var art_levels: Dictionary = {}
		for a_id: String in active_arts:
			if a_id != "" and not unlocked_arts.has(a_id):
				unlocked_arts.append(a_id)
				art_levels[a_id] = 1
		if talent_art != "":
			art_levels[talent_art] = 1

		var unlockable: Array[String] = _to_string_array(hcfg.get("unlockable_arts", []))
		for u_id: String in unlockable:
			if not _arts_db.has(u_id):
				continue
			var adef: Dictionary = _arts_db[u_id] as Dictionary
			var req_lv: int = int(adef.get("unlock_level", 1))
			if req_lv <= start_lv and not unlocked_arts.has(u_id):
				unlocked_arts.append(u_id)
			if not art_levels.has(u_id):
				art_levels[u_id] = 1

		var pot_alloc: Dictionary = {}
		for pstat: String in POTENTIAL_STATS:
			pot_alloc[pstat] = 0

		_heroes[hid] = {
			"id": hid,
			"level": start_lv,
			"exp": 0,
			"wp": int(hcfg.get("start_wp", 80)),
			"sp": int(hcfg.get("start_sp", 4)),
			"hp": 1,
			"free_potential_pts": int(hcfg.get("start_potential_pts", 2)),
			"allocated_potential": pot_alloc,
			"equipped": equipped_map,
			"gems": gem_arr,
			"active_arts": active_arts,
			"talent_art": talent_art,
			"unlocked_arts": unlocked_arts,
			"art_levels": art_levels,
			"unlocked_passives": [],
		}

	var def_squad: Array[String] = _to_string_array(_db.get("default_active_squad", []))
	_active_squad.clear()
	for sid: String in def_squad:
		if _heroes.has(sid) and not _active_squad.has(sid) and _active_squad.size() < MAX_ACTIVE_SQUAD:
			_active_squad.append(sid)
	for hid: String in _hero_order:
		if _active_squad.size() >= MAX_ACTIVE_SQUAD:
			break
		if not _active_squad.has(hid):
			_active_squad.append(hid)
	_leader_id = _active_squad[0] if not _active_squad.is_empty() else ""

	_inv_eco.seed_starter_inventory()
	_inject_r43_runtime_items()
	for r43_key_id: String in R43_RUNTIME_KEY_ITEMS.keys():
		_inventory.erase(r43_key_id)

	for hid: String in _hero_order:
		_rebuild_hero_modifiers(hid)
		var max_hp: int = _compute_stat_int(hid, "max_hp")
		var hero: Dictionary = _heroes[hid] as Dictionary
		hero["hp"] = max_hp

	state_changed.emit("reset")
	_quests_save.init_r40_state_for_new_game()


# ============================================================================
# Squad & Leader
# ============================================================================

func get_active_squad() -> Array[String]:
	return _active_squad.duplicate()


func get_reserve_heroes() -> Array[String]:
	var out: Array[String] = []
	for hid: String in _hero_order:
		if not _active_squad.has(hid):
			out.append(hid)
	return out


func get_leader_id() -> String:
	return _leader_id


func set_leader(hero_id: String) -> bool:
	if not _heroes.has(hero_id):
		return false
	if not _active_squad.has(hero_id):
		return false
	if _leader_id == hero_id:
		return true
	_leader_id = hero_id
	state_changed.emit("party")
	return true


func set_active_squad(hero_ids: Array[String]) -> bool:
	if hero_ids.size() != MAX_ACTIVE_SQUAD:
		return false
	var seen: Dictionary = {}
	for hid: String in hero_ids:
		if not _heroes.has(hid) or seen.has(hid):
			return false
		seen[hid] = true
	_active_squad = hero_ids.duplicate()
	if not _active_squad.has(_leader_id):
		_leader_id = _active_squad[0]
	state_changed.emit("party")
	return true


func swap_squad_member(active_slot: int, reserve_hero_id: String) -> bool:
	if active_slot < 0 or active_slot >= _active_squad.size():
		return false
	if not _heroes.has(reserve_hero_id):
		return false
	if _active_squad.has(reserve_hero_id):
		return false
	var old_id: String = _active_squad[active_slot]
	_active_squad[active_slot] = reserve_hero_id
	if _leader_id == old_id:
		_leader_id = reserve_hero_id
	state_changed.emit("party")
	return true


# ============================================================================
# Stats, HP & Source-Tagged Modifier Stack
# ============================================================================

func get_hero_record(hero_id: String) -> Dictionary:
	if not _heroes.has(hero_id):
		return {}
	return (_heroes[hero_id] as Dictionary).duplicate(true)


func get_hero_stats(hero_id: String) -> Dictionary:
	if not _heroes.has(hero_id):
		return {}
	var hero: Dictionary = _heroes[hero_id] as Dictionary
	var hcfg: Dictionary = _heroes_db.get(hero_id, {}) as Dictionary
	var lv: int = int(hero.get("level", 1))
	var exp_val: int = int(hero.get("exp", 0))
	var exp_next: int = _get_xp_for_next_level(lv)
	var max_hp: int = _compute_stat_int(hero_id, "max_hp")
	var hp_val: int = clampi(int(hero.get("hp", max_hp)), 0, max_hp)
	var active_sets: Array[Dictionary] = get_active_sets(hero_id)
	var active_pouch: Array[Dictionary] = _inv_eco.get_active_pouch_buffs()
	var combat_effects: Dictionary = _compute_combat_effects(hero_id)
	var crit_val: Variant = _compute_stat_crit(hero_id)

	return {
		"id": hero_id,
		"name_zh": String(hcfg.get("name_zh", hero_id)),
		"title_zh": String(hcfg.get("title_zh", "")),
		"role": String(hcfg.get("role", "attacker")),
		"role_zh": String(hcfg.get("role_zh", "")),
		"level": lv,
		"exp": exp_val,
		"exp_next": exp_next,
		"hp": hp_val,
		"max_hp": max_hp,
		"atk": _compute_stat_int(hero_id, "atk"),
		"mag": _compute_stat_int(hero_id, "mag"),
		"def": _compute_stat_int(hero_id, "def"),
		"agi": _compute_stat_int(hero_id, "agi"),
		"crit": crit_val,
		"wp": int(hero.get("wp", 0)),
		"sp": int(hero.get("sp", 0)),
		"free_potential_pts": int(hero.get("free_potential_pts", 0)),
		"allocated_potential": (hero.get("allocated_potential", {}) as Dictionary).duplicate(true),
		"active_sets": active_sets,
		"pouch_buffs_active": active_pouch,
		"combat_effects": combat_effects,
	}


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
	if not _heroes.has(hero_id):
		return
	var max_hp: int = _compute_stat_int(hero_id, "max_hp")
	var hero: Dictionary = _heroes[hero_id] as Dictionary
	hero["hp"] = clampi(new_hp, 0, max_hp)
	_full_hp_dirty = true
	state_changed.emit("stats")


func heal_hero(hero_id: String, amount: int, allow_revive: bool = false) -> int:
	if not _heroes.has(hero_id) or amount <= 0:
		return 0
	var hero: Dictionary = _heroes[hero_id] as Dictionary
	var prev_hp: int = int(hero.get("hp", 0))
	if prev_hp <= 0 and not allow_revive:
		return 0
	var max_hp: int = _compute_stat_int(hero_id, "max_hp")
	var next_hp: int = clampi(prev_hp + amount, 0, max_hp)
	hero["hp"] = next_hp
	var gained: int = next_hp - prev_hp
	if next_hp != prev_hp:
		_full_hp_dirty = true
		state_changed.emit("stats")
	return gained


func full_restore_party() -> void:
	for hid: String in _hero_order:
		var hero: Dictionary = _heroes[hid] as Dictionary
		hero["hp"] = _compute_stat_int(hid, "max_hp")
	_cached_full_hp = true
	_full_hp_dirty = false
	_ooc_idle_sec = 0.0
	_ooc_hp_frac.clear()
	_ooc_recovering = false
	_ooc_was_not_full = false
	state_changed.emit("stats")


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


func _rebuild_hero_modifiers(hero_id: String) -> void:
	if not _heroes.has(hero_id):
		return
	var hero: Dictionary = _heroes[hero_id] as Dictionary
	var mods: Array[Dictionary] = []

	var alloc: Dictionary = hero.get("allocated_potential", {}) as Dictionary
	for pstat: String in POTENTIAL_STATS:
		var pts: int = int(alloc.get(pstat, 0))
		if pts > 0:
			var per_pt: float = float(_potential_gains.get(pstat, 0.0))
			if per_pt != 0.0:
				mods.append({
					"source": "potential:" + pstat,
					"stat": pstat,
					"kind": "flat",
					"value": per_pt * float(pts),
				})

	var equipped: Dictionary = hero.get("equipped", {}) as Dictionary
	for slot: String in _equip_slots:
		var eq_id: String = String(equipped.get(slot, ""))
		if eq_id == "" or not _equipment_db.has(eq_id):
			continue
		var eq_def: Dictionary = _equipment_db[eq_id] as Dictionary
		var eq_mods: Array[Dictionary] = _to_dict_array(eq_def.get("mods", []))
		for m: Dictionary in eq_mods:
			mods.append({
				"source": "equip:" + slot + ":" + eq_id,
				"stat": String(m.get("stat", "")),
				"kind": String(m.get("kind", "flat")),
				"value": float(m.get("value", 0.0)),
			})
		var owned_entry: Dictionary = _owned_equipment.get(eq_id, {}) as Dictionary
		var enh_lv: int = int(owned_entry.get("enhance_lv", 0))
		if enh_lv > 0:
			var enh_per: Dictionary = eq_def.get("enhance_per_level", {}) as Dictionary
			for stat_var: Variant in enh_per.keys():
				var stat_key: String = String(stat_var)
				var per_lv_val: float = float(enh_per[stat_var])
				if per_lv_val != 0.0:
					mods.append({
						"source": "enhance:" + slot + ":" + eq_id,
						"stat": stat_key,
						"kind": "flat",
						"value": per_lv_val * float(enh_lv),
					})

	var active_sets: Array[Dictionary] = get_active_sets(hero_id)
	for s_info: Dictionary in active_sets:
		var set_id: String = str(s_info.get("set_id", ""))
		var bonuses: Array[Dictionary] = _to_dict_array(s_info.get("bonuses", []))
		for b: Dictionary in bonuses:
			var tier_str: String = str(b.get("tier", 2))
			var s_mods: Array[Dictionary] = _to_dict_array(b.get("mods", []))
			for m: Dictionary in s_mods:
				mods.append({
					"source": "set:" + set_id + ":" + tier_str,
					"stat": str(m.get("stat", "")),
					"kind": str(m.get("kind", "flat")),
					"value": float(m.get("value", 0.0)),
				})

	var gems: Array[String] = _to_string_array(hero.get("gems", []))
	for g_idx: int in range(mini(MAX_GEM_SLOTS, gems.size())):
		var gem_id: String = gems[g_idx]
		if gem_id == "" or not _chime_gems_db.has(gem_id):
			continue
		var gdef: Dictionary = _chime_gems_db[gem_id] as Dictionary
		var g_mods: Array[Dictionary] = _to_dict_array(gdef.get("mods", []))
		for m: Dictionary in g_mods:
			mods.append({
				"source": "gem:" + str(g_idx) + ":" + gem_id,
				"stat": String(m.get("stat", "")),
				"kind": String(m.get("kind", "flat")),
				"value": float(m.get("value", 0.0)),
			})

	var unlocked_passives: Array[String] = _to_string_array(hero.get("unlocked_passives", []))
	for node_id: String in unlocked_passives:
		var node_def: Dictionary = _find_passive_node(hero_id, node_id)
		if node_def.is_empty():
			continue
		var n_mods: Array[Dictionary] = _to_dict_array(node_def.get("mods", []))
		for m: Dictionary in n_mods:
			mods.append({
				"source": "passive:" + node_id,
				"stat": String(m.get("stat", "")),
				"kind": String(m.get("kind", "flat")),
				"value": float(m.get("value", 0.0)),
			})

	for p_idx: int in range(_pouch_slots.size()):
		var pslot: Dictionary = _pouch_slots[p_idx] as Dictionary
		var p_item_id: String = String(pslot.get("item_id", ""))
		if p_item_id == "" or float(pslot.get("remaining_sec", 0.0)) <= 0.0:
			continue
		var p_mods: Array[Dictionary] = _to_dict_array(pslot.get("mods", []))
		for m: Dictionary in p_mods:
			mods.append({
				"source": "pouch:" + str(p_idx) + ":" + p_item_id,
				"stat": String(m.get("stat", "")),
				"kind": String(m.get("kind", "flat")),
				"value": float(m.get("value", 0.0)),
			})

	if hero_id == "aren" and _wind_seal_stage >= 1:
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
	_full_hp_dirty = true


func _compute_base_stat(hero_id: String, stat_name: String) -> float:
	var hero: Dictionary = _heroes.get(hero_id, {}) as Dictionary
	var hcfg: Dictionary = _heroes_db.get(hero_id, {}) as Dictionary
	var lv: int = maxi(1, int(hero.get("level", 1)))
	var bstats: Dictionary = hcfg.get("base_stats", {}) as Dictionary
	var growth: Dictionary = hcfg.get("growth_per_level", {}) as Dictionary
	return float(bstats.get(stat_name, 0.0)) + float(growth.get(stat_name, 0.0)) * float(lv - 1)


func _compute_stat_raw(hero_id: String, stat_name: String) -> float:
	var base_val: float = _compute_base_stat(hero_id, stat_name)
	var flat_sum: float = 0.0
	var pct_sum: float = 0.0
	var more_mult: float = 1.0
	var mods: Array[Dictionary] = _to_dict_array(_hero_mods.get(hero_id, []))
	for m: Dictionary in mods:
		if String(m.get("stat", "")) != stat_name:
			continue
		var kind: String = String(m.get("kind", "flat"))
		var val: float = float(m.get("value", 0.0))
		if kind == "flat":
			flat_sum += val
		elif kind == "pct":
			pct_sum += val
		elif kind == "more":
			more_mult *= maxf(0.0, 1.0 + val)
	return (base_val + flat_sum) * maxf(0.0, 1.0 + pct_sum) * more_mult


func _compute_stat_int(hero_id: String, stat_name: String) -> int:
	var raw: float = _compute_stat_raw(hero_id, stat_name)
	var min_val: int = 10 if stat_name == "max_hp" else 1
	return maxi(min_val, roundi(raw))


func _compute_stat_crit(hero_id: String) -> Variant:
	var raw: float = _compute_stat_raw(hero_id, "crit")
	if _crit_is_ratio:
		return snappedf(clampf(raw, 0.0, 0.95), 0.0001)
	return clampi(roundi(raw), 0, 95)


func _compute_combat_effects(hero_id: String) -> Dictionary:
	var out: Dictionary = {}
	var hero: Dictionary = _heroes.get(hero_id, {}) as Dictionary
	var gems: Array[String] = _to_string_array(hero.get("gems", []))
	for g_idx: int in range(mini(MAX_GEM_SLOTS, gems.size())):
		var gem_id: String = gems[g_idx]
		if gem_id == "" or not _chime_gems_db.has(gem_id):
			continue
		var gdef: Dictionary = _chime_gems_db[gem_id] as Dictionary
		var ce: Dictionary = gdef.get("combat_effect", {}) as Dictionary
		_merge_combat_effect_dict(out, ce)

	var mods: Array[Dictionary] = _to_dict_array(_hero_mods.get(hero_id, []))
	for m: Dictionary in mods:
		var stat_name: String = String(m.get("stat", ""))
		if CORE_STATS.has(stat_name) or stat_name == "":
			continue
		var kind: String = String(m.get("kind", "flat"))
		var val: float = float(m.get("value", 0.0))
		if kind == "more" or stat_name.ends_with("_mult"):
			out[stat_name] = float(out.get(stat_name, 1.0)) * (1.0 + val if kind == "more" else val)
		else:
			out[stat_name] = float(out.get(stat_name, 0.0)) + val
	return out


func _merge_combat_effect_dict(target: Dictionary, source: Dictionary) -> void:
	if source.is_empty():
		return
	if source.has("type") and source.has("value"):
		var tkey: String = String(source.get("type", ""))
		if tkey != "":
			var tval: Variant = source.get("value", 0.0)
			if tval is int or tval is float:
				target[tkey] = float(target.get(tkey, 0.0)) + float(tval)
			else:
				target[tkey] = tval
		return
	for k_var: Variant in source.keys():
		var k: String = String(k_var)
		var v: Variant = source[k_var]
		if v is int or v is float:
			if k.ends_with("_mult"):
				target[k] = float(target.get(k, 1.0)) * float(v)
			else:
				target[k] = float(target.get(k, 0.0)) + float(v)
		elif v is bool:
			target[k] = bool(target.get(k, false)) or bool(v)
		else:
			target[k] = v


func _apply_hp_ratio_after_stat_change(hero_id: String, old_hp: int, old_max_hp: int) -> void:
	var new_max_hp: int = _compute_stat_int(hero_id, "max_hp")
	var hero: Dictionary = _heroes[hero_id] as Dictionary
	if old_hp <= 0:
		hero["hp"] = 0
	elif old_max_hp <= 0 or old_hp >= old_max_hp:
		hero["hp"] = new_max_hp
	else:
		var ratio: float = float(old_hp) / float(old_max_hp)
		hero["hp"] = clampi(roundi(ratio * float(new_max_hp)), 1, new_max_hp)


func _capture_all_hero_hp_snapshots() -> Dictionary:
	var snap: Dictionary = {}
	for hid: String in _hero_order:
		var hero: Dictionary = _heroes[hid] as Dictionary
		snap[hid] = {
			"hp": int(hero.get("hp", 1)),
			"max_hp": _compute_stat_int(hid, "max_hp"),
		}
	return snap


func _restore_all_hero_hp_ratios(snap: Dictionary) -> void:
	for hid: String in _hero_order:
		_rebuild_hero_modifiers(hid)
		var entry: Dictionary = snap.get(hid, {}) as Dictionary
		_apply_hp_ratio_after_stat_change(hid, int(entry.get("hp", 1)), int(entry.get("max_hp", 1)))


# ============================================================================
# Wind-Seal Awakening
# ============================================================================

func get_wind_seal_stage() -> int:
	return _wind_seal_stage


func awaken_wind_seal_stage_1() -> Dictionary:
	return unlock_wind_seal_stage(1)


# ============================================================================
# R43 Chapter 1 Story State & Companion Tracking
# ============================================================================

func _inject_r43_runtime_items() -> void:
	for k_v: Variant in R43_RUNTIME_KEY_ITEMS.keys():
		var iid: String = String(k_v)
		_items_db[iid] = (R43_RUNTIME_KEY_ITEMS[k_v] as Dictionary).duplicate(true)


func _sanitize_dict_zh_fields(table: Dictionary, fields: Array[String]) -> void:
	for entry_v: Variant in table.values():
		if entry_v is Dictionary:
			var ed: Dictionary = entry_v as Dictionary
			for fn: String in fields:
				if ed.has(fn) and ed[fn] is String:
					ed[fn] = _sanitize_zh_display_text(String(ed[fn]))


func get_ch1_stage() -> int:
	return _ch1_stage


func set_ch1_stage(s: int) -> void:
	var clamped: int = clampi(s, 0, 8)
	_ch1_stage = clamped
	if _ch1_stage >= 8:
		_ch1_completed = true
	state_changed.emit("ch1_story")
	state_changed.emit("quests")
	tracked_quest_changed.emit(get_tracked_quest_snapshot())


func get_ch1_flag(k: String, default_val: Variant = false) -> Variant:
	return _ch1_flags.get(k, default_val)


func set_ch1_flag(k: String, v: Variant = true) -> void:
	if k.is_empty():
		return
	_ch1_flags[k] = v
	state_changed.emit("ch1_story")


func get_ch1_flags() -> Dictionary:
	return _ch1_flags.duplicate(true)


func set_ch1_choice(scene_id: String, idx: int, flag: String = "") -> void:
	if not scene_id.is_empty():
		_ch1_choices[scene_id] = {"idx": idx, "flag": flag}
	if not flag.is_empty():
		_ch1_flags[flag] = true
	state_changed.emit("ch1_story")


func get_ch1_choices() -> Dictionary:
	return _ch1_choices.duplicate(true)


func is_ch1_completed() -> bool:
	return _ch1_completed


func set_ch1_completed(v: bool) -> void:
	_ch1_completed = v
	if v and _ch1_stage < 8:
		_ch1_stage = 8
	state_changed.emit("ch1_story")
	state_changed.emit("quests")
	tracked_quest_changed.emit(get_tracked_quest_snapshot())


func is_kai_companion_active() -> bool:
	return _kai_companion_active


func set_kai_companion_active(v: bool) -> void:
	if _kai_companion_active == v:
		return
	_kai_companion_active = v
	state_changed.emit("ch1_story")
	state_changed.emit("party")


func get_ch1_atmosphere_override() -> String:
	return _ch1_atmosphere_override


func set_ch1_atmosphere_override(mode: String) -> void:
	var norm: String = mode.strip_edges().to_lower()
	if not (norm in ["", "day", "warm_night", "dawn_mist"]):
		norm = ""
	_ch1_atmosphere_override = norm
	state_changed.emit("atmosphere")


func get_ch1_objective_hint() -> Dictionary:
	if _ch1_completed or _ch1_stage >= 8:
		return {
			"stage": 8,
			"scene_id": "",
			"title": "第一章已完结 · 迈向铁砧关市",
			"summary": "穿过西山竖井前往铁砧关市寻找老霍克（按 [F7] 可切换天光昼夜）",
			"zone": "西境通世林门",
			"target_pos": Vector3(-232.0, 9.03, 0.0),
		}
	match _ch1_stage:
		0:
			return {
				"stage": 0,
				"scene_id": "C1_S01",
				"title": "第一章(1/8) · 三色风道拉杆",
				"summary": "前往西境古磨坊入口检查三色风闸门与联邦焊口",
				"zone": "西境古磨坊入口",
				"target_pos": Vector3(-259.0, 9.03, 0.0),
			}
		1:
			return {
				"stage": 1,
				"scene_id": "C1_S02",
				"title": "第一章(2/8) · 井口汲风魔像",
				"summary": "深入西境古磨坊圆环广场阻止北境青年并击破汲风魔像",
				"zone": "西境古磨坊圆环广场",
				"target_pos": Vector3(-304.0, 9.03, 0.0),
			}
		2:
			return {
				"stage": 2,
				"scene_id": "C1_S03",
				"title": "第一章(3/8) · 五管风琴石碑",
				"summary": "调查西境古磨坊五管风琴石碑，听取凯伊的真实来意",
				"zone": "西境古磨坊石碑",
				"target_pos": Vector3(-284.0, 9.0, -13.5),
			}
		3:
			return {
				"stage": 3,
				"scene_id": "C1_S04",
				"title": "第一章(4/8) · 夜返东港对峙",
				"summary": "入夜返回晨风镇海港东段码头关卡，应对联邦与教国封关",
				"zone": "海港东段关卡广场",
				"target_pos": Vector3(81.5, 0.05, 63.5),
			}
		4:
			return {
				"stage": 4,
				"scene_id": "C1_S05",
				"title": "第一章(5/8) · 暗巷交锋觉醒",
				"summary": "夜探霍克铁匠铺旁暗巷迎击洛恩，唤醒源初风印第一阶",
				"zone": "铁匠铺暗巷",
				"target_pos": Vector3(-64.2, 9.03, -19.5),
			}
		5:
			return {
				"stage": 5,
				"scene_id": "C1_S06",
				"title": "第一章(6/8) · 官邸夜议同行",
				"summary": "前往莫里斯官邸一楼议事厅接过旧水渠铜匙，与凯伊同行",
				"zone": "莫里斯官邸 1F",
				"target_pos": Vector3(-45.0, 18.0, 12.0),
			}
		6:
			return {
				"stage": 6,
				"scene_id": "C1_S07",
				"title": "第一章(7/8) · 西山渠口营火",
				"summary": "前往西境古磨坊营地篝火夜营休整，整备行装",
				"zone": "西境古磨坊营火",
				"target_pos": Vector3(-252.0, 9.03, 11.0),
			}
		_:
			return {
				"stage": 7,
				"scene_id": "C1_S08",
				"title": "第一章(8/8) · 黎明启程竖井",
				"summary": "黎明前登临西境古磨坊崖口与走私竖井入口，启程前往铁砧关市",
				"zone": "西境古磨坊崖口",
				"target_pos": Vector3(-270.0, 9.03, -21.5),
			}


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
# Level, EXP, Bonus EXP Pool & Potential Points
# ============================================================================

func add_battle_rewards(
	exp_gain: int,
	bonus_exp_gain: int,
	wp_gain: int,
	sp_gain: int,
	gold_gain: int,
	loot_items: Array[Dictionary],
	equip_ids: Array[String]
) -> Dictionary:
	_gold += maxi(0, gold_gain)
	_bonus_exp_pool += maxi(0, bonus_exp_gain)

	var added_items: Array[Dictionary] = []
	for entry: Dictionary in loot_items:
		var iid: String = String(entry.get("item_id", entry.get("id", "")))
		var qty: int = int(entry.get("qty", entry.get("count", 1)))
		if iid != "" and qty > 0 and _items_db.has(iid):
			add_item(iid, qty)
			added_items.append({"item_id": iid, "qty": qty})

	var added_equips: Array[String] = []
	for eq_id: String in equip_ids:
		if eq_id != "" and _equipment_db.has(eq_id):
			_inv_eco.grant_owned_equipment(eq_id, 1)
			added_equips.append(eq_id)

	var level_ups: Array[Dictionary] = []
	for hid: String in _hero_order:
		var hero: Dictionary = _heroes[hid] as Dictionary
		hero["wp"] = int(hero.get("wp", 0)) + maxi(0, wp_gain)
		hero["sp"] = int(hero.get("sp", 0)) + maxi(0, sp_gain)
		var lv_events: Array[Dictionary] = _grant_hero_exp_and_level_up(hid, maxi(0, exp_gain))
		for ev: Dictionary in lv_events:
			level_ups.append(ev)

	state_changed.emit("economy")
	state_changed.emit("stats")
	return {
		"gold_gain": maxi(0, gold_gain),
		"exp_gain": maxi(0, exp_gain),
		"bonus_exp_gain": maxi(0, bonus_exp_gain),
		"wp_gain": maxi(0, wp_gain),
		"sp_gain": maxi(0, sp_gain),
		"loot_items": added_items,
		"equip_ids": added_equips,
		"level_ups": level_ups,
	}


func get_bonus_exp_pool() -> int:
	return _bonus_exp_pool


func add_bonus_exp(amount: int) -> int:
	if amount <= 0:
		return _bonus_exp_pool
	_bonus_exp_pool += amount
	state_changed.emit("economy")
	return _bonus_exp_pool


func redeem_bonus_exp(hero_id: String, amount: int) -> Dictionary:
	if not _heroes.has(hero_id):
		return {"ok": false, "reason": "unknown_hero"}
	if amount <= 0 or _bonus_exp_pool <= 0:
		return {"ok": false, "reason": "no_bonus_exp"}
	var hero: Dictionary = _heroes[hero_id] as Dictionary
	var old_lv: int = int(hero.get("level", 1))
	if old_lv >= _level_cap:
		return {"ok": false, "reason": "already_max_level", "level": old_lv}

	var spend: int = mini(amount, _bonus_exp_pool)
	_bonus_exp_pool -= spend
	var lv_events: Array[Dictionary] = _grant_hero_exp_and_level_up(hero_id, spend)
	var new_lv: int = int(hero.get("level", old_lv))

	state_changed.emit("stats")
	state_changed.emit("economy")
	if new_lv > old_lv:
		var hname: String = String((_heroes_db[hero_id] as Dictionary).get("name_zh", hero_id))
		toast_requested.emit("%s 宿屋修整升至 Lv.%d！" % [hname, new_lv], "level_up")

	return {
		"ok": true,
		"hero_id": hero_id,
		"used_exp": spend,
		"remaining_pool": _bonus_exp_pool,
		"old_level": old_lv,
		"new_level": new_lv,
		"level_ups": lv_events,
	}


func allocate_potential(hero_id: String, stat_key: String, pts: int = 1) -> bool:
	if not _heroes.has(hero_id) or not POTENTIAL_STATS.has(stat_key) or pts <= 0:
		return false
	var hero: Dictionary = _heroes[hero_id] as Dictionary
	var free_pts: int = int(hero.get("free_potential_pts", 0))
	if free_pts < pts:
		return false

	var old_hp: int = int(hero.get("hp", 1))
	var old_max_hp: int = _compute_stat_int(hero_id, "max_hp")

	hero["free_potential_pts"] = free_pts - pts
	var alloc: Dictionary = hero.get("allocated_potential", {}) as Dictionary
	alloc[stat_key] = int(alloc.get(stat_key, 0)) + pts
	hero["allocated_potential"] = alloc

	_rebuild_hero_modifiers(hero_id)
	_apply_hp_ratio_after_stat_change(hero_id, old_hp, old_max_hp)
	state_changed.emit("stats")
	return true


func reset_potential(hero_id: String) -> bool:
	if not _heroes.has(hero_id):
		return false
	var hero: Dictionary = _heroes[hero_id] as Dictionary
	var old_hp: int = int(hero.get("hp", 1))
	var old_max_hp: int = _compute_stat_int(hero_id, "max_hp")

	var alloc: Dictionary = hero.get("allocated_potential", {}) as Dictionary
	var refunded: int = 0
	for pstat: String in POTENTIAL_STATS:
		refunded += int(alloc.get(pstat, 0))
		alloc[pstat] = 0
	hero["allocated_potential"] = alloc
	hero["free_potential_pts"] = int(hero.get("free_potential_pts", 0)) + refunded

	_rebuild_hero_modifiers(hero_id)
	_apply_hp_ratio_after_stat_change(hero_id, old_hp, old_max_hp)
	state_changed.emit("stats")
	return true


func _get_xp_for_next_level(level: int) -> int:
	if level >= _level_cap:
		return 0
	if level >= 0 and level < _xp_table.size():
		return maxi(10, _xp_table[level])
	return 110 * level * level


func _grant_hero_exp_and_level_up(hero_id: String, exp_gain: int) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if not _heroes.has(hero_id) or exp_gain <= 0:
		return events

	var hero: Dictionary = _heroes[hero_id] as Dictionary
	var cur_lv: int = int(hero.get("level", 1))
	if cur_lv >= _level_cap:
		hero["exp"] = 0
		return events

	hero["exp"] = int(hero.get("exp", 0)) + exp_gain
	while int(hero["level"]) < _level_cap:
		var lv: int = int(hero["level"])
		var needed: int = _get_xp_for_next_level(lv)
		if int(hero["exp"]) < needed:
			break
		hero["exp"] = int(hero["exp"]) - needed

		var old_stats: Dictionary = get_hero_stats(hero_id)
		var old_max_hp: int = int(old_stats["max_hp"])
		var old_hp: int = int(hero.get("hp", old_max_hp))

		var next_lv: int = lv + 1
		hero["level"] = next_lv
		var pot_gain: int = int(_db.get("potential_pts_per_level", POTENTIAL_PTS_PER_LEVEL))
		hero["free_potential_pts"] = int(hero.get("free_potential_pts", 0)) + pot_gain

		var newly_unlocked_arts: Array[String] = []
		var hcfg: Dictionary = _heroes_db.get(hero_id, {}) as Dictionary
		var unlockable: Array[String] = _to_string_array(hcfg.get("unlockable_arts", []))
		var unlocked_list: Array[String] = _to_string_array(hero.get("unlocked_arts", []))
		var art_levels: Dictionary = hero.get("art_levels", {}) as Dictionary
		for u_id: String in unlockable:
			if not _arts_db.has(u_id):
				continue
			var adef: Dictionary = _arts_db[u_id] as Dictionary
			if int(adef.get("unlock_level", 1)) <= next_lv and not unlocked_list.has(u_id):
				unlocked_list.append(u_id)
				if not art_levels.has(u_id):
					art_levels[u_id] = 1
				newly_unlocked_arts.append(u_id)
		hero["unlocked_arts"] = unlocked_list
		hero["art_levels"] = art_levels

		_rebuild_hero_modifiers(hero_id)
		var new_max_hp: int = _compute_stat_int(hero_id, "max_hp")
		var hp_delta: int = maxi(0, new_max_hp - old_max_hp)
		if old_hp > 0:
			hero["hp"] = clampi(old_hp + hp_delta, 1, new_max_hp)
		else:
			hero["hp"] = 0

		var new_stats: Dictionary = get_hero_stats(hero_id)
		var gains: Dictionary = {
			"hero_id": hero_id,
			"old_level": lv,
			"new_level": next_lv,
			"max_hp": int(new_stats["max_hp"]) - int(old_stats["max_hp"]),
			"atk": int(new_stats["atk"]) - int(old_stats["atk"]),
			"mag": int(new_stats["mag"]) - int(old_stats["mag"]),
			"def": int(new_stats["def"]) - int(old_stats["def"]),
			"agi": int(new_stats["agi"]) - int(old_stats["agi"]),
			"potential_pts": pot_gain,
			"unlocked_arts": newly_unlocked_arts,
		}
		events.append(gains)
		hero_leveled_up.emit(hero_id, next_lv, gains)

	if int(hero["level"]) >= _level_cap:
		hero["exp"] = 0
	return events


# ============================================================================
# Active Arts, Talent Art & 3-Branch Passive Skill Tree
# ============================================================================

func get_hero_arts_state(hero_id: String) -> Dictionary:
	if not _heroes.has(hero_id):
		return {}
	var hero: Dictionary = _heroes[hero_id] as Dictionary
	return {
		"active_slots": _to_string_array(hero.get("active_arts", ["", "", "", ""])),
		"talent_art": String(hero.get("talent_art", "")),
		"unlocked": _to_string_array(hero.get("unlocked_arts", [])),
		"levels": (hero.get("art_levels", {}) as Dictionary).duplicate(true),
		"unlocked_passives": _to_string_array(hero.get("unlocked_passives", [])),
	}


func equip_art(hero_id: String, slot_idx: int, art_id: String) -> bool:
	if not _heroes.has(hero_id):
		return false
	if slot_idx < 0 or slot_idx >= MAX_ACTIVE_ARTS:
		return false
	if not _arts_db.has(art_id):
		return false
	var adef: Dictionary = _arts_db[art_id] as Dictionary
	if String(adef.get("hero_id", "")) != hero_id or bool(adef.get("is_talent", false)):
		return false

	var hero: Dictionary = _heroes[hero_id] as Dictionary
	var unlocked: Array[String] = _to_string_array(hero.get("unlocked_arts", []))
	if not unlocked.has(art_id):
		return false

	var slots: Array[String] = _to_string_array(hero.get("active_arts", ["", "", "", ""]))
	while slots.size() < MAX_ACTIVE_ARTS:
		slots.append("")

	var existing_idx: int = slots.find(art_id)
	if existing_idx == slot_idx:
		return true
	if existing_idx >= 0:
		slots[existing_idx] = slots[slot_idx]
	slots[slot_idx] = art_id
	hero["active_arts"] = slots
	state_changed.emit("arts")
	return true


func upgrade_art(hero_id: String, art_id: String) -> Dictionary:
	if not _heroes.has(hero_id):
		return {"ok": false, "reason": "unknown_hero"}
	if not _arts_db.has(art_id):
		return {"ok": false, "reason": "unknown_art"}
	var adef: Dictionary = _arts_db[art_id] as Dictionary
	if String(adef.get("hero_id", "")) != hero_id:
		return {"ok": false, "reason": "wrong_hero_art"}

	var hero: Dictionary = _heroes[hero_id] as Dictionary
	var unlocked: Array[String] = _to_string_array(hero.get("unlocked_arts", []))
	if not unlocked.has(art_id) and str(hero.get("talent_art", "")) != art_id:
		return {"ok": false, "reason": "art_locked"}

	var art_levels: Dictionary = hero.get("art_levels", {}) as Dictionary
	var cur_lv: int = maxi(1, int(art_levels.get(art_id, 1)))
	var costs: Array[int] = _to_int_array(adef.get("upgrade_wp_costs", [0, 30, 60, 100, 150]))
	var max_lv: int = costs.size() if (not costs.is_empty() and costs[0] == 0) else costs.size() + 1
	if cur_lv >= max_lv:
		return {"ok": false, "reason": "already_max_level", "level": cur_lv}

	var wp_cost: int = costs[cur_lv] if (not costs.is_empty() and costs[0] == 0) else costs[cur_lv - 1]
	var have_wp: int = int(hero.get("wp", 0))
	if have_wp < wp_cost:
		return {"ok": false, "reason": "insufficient_wp", "need_wp": wp_cost, "have_wp": have_wp}

	hero["wp"] = have_wp - wp_cost
	var new_lv: int = cur_lv + 1
	art_levels[art_id] = new_lv
	hero["art_levels"] = art_levels

	state_changed.emit("arts")
	state_changed.emit("stats")
	return {"ok": true, "hero_id": hero_id, "art_id": art_id, "old_level": cur_lv, "new_level": new_lv, "wp_spent": wp_cost}


func unlock_passive_node(hero_id: String, node_id: String) -> Dictionary:
	if not _heroes.has(hero_id):
		return {"ok": false, "reason": "unknown_hero"}
	var branch_info: Dictionary = _find_passive_branch_and_node(hero_id, node_id)
	if branch_info.is_empty():
		return {"ok": false, "reason": "unknown_node"}

	var hero: Dictionary = _heroes[hero_id] as Dictionary
	var unlocked_passives: Array[String] = _to_string_array(hero.get("unlocked_passives", []))
	if unlocked_passives.has(node_id):
		return {"ok": false, "reason": "already_unlocked"}

	var node_def: Dictionary = branch_info["node"] as Dictionary
	var branch_nodes: Array[Dictionary] = _to_dict_array(branch_info["branch_nodes"])
	var tier: int = int(node_def.get("tier", 1))
	if tier > 1:
		var prereq_met: bool = false
		for bn: Dictionary in branch_nodes:
			if int(bn.get("tier", 0)) == tier - 1:
				if unlocked_passives.has(String(bn.get("id", ""))):
					prereq_met = true
				break
		if not prereq_met:
			return {"ok": false, "reason": "prerequisite_locked", "required_tier": tier - 1}

	var sp_cost: int = int(node_def.get("sp_cost", 1))
	var have_sp: int = int(hero.get("sp", 0))
	if have_sp < sp_cost:
		return {"ok": false, "reason": "insufficient_sp", "need_sp": sp_cost, "have_sp": have_sp}

	var old_hp: int = int(hero.get("hp", 1))
	var old_max_hp: int = _compute_stat_int(hero_id, "max_hp")

	hero["sp"] = have_sp - sp_cost
	unlocked_passives.append(node_id)
	hero["unlocked_passives"] = unlocked_passives

	_rebuild_hero_modifiers(hero_id)
	_apply_hp_ratio_after_stat_change(hero_id, old_hp, old_max_hp)
	state_changed.emit("passives")
	state_changed.emit("stats")

	return {
		"ok": true,
		"hero_id": hero_id,
		"node_id": node_id,
		"tier": tier,
		"sp_spent": sp_cost,
	}


func get_art_effective_data(hero_id: String, art_id: String) -> Dictionary:
	if not _arts_db.has(art_id):
		return {}
	var adef: Dictionary = _arts_db[art_id] as Dictionary
	var lv: int = 1
	var is_unlocked: bool = false
	var is_equipped: bool = false
	if _heroes.has(hero_id):
		var hero: Dictionary = _heroes[hero_id] as Dictionary
		var art_levels: Dictionary = hero.get("art_levels", {}) as Dictionary
		lv = maxi(1, int(art_levels.get(art_id, 1)))
		var talent_str: String = str(hero.get("talent_art", ""))
		is_unlocked = _to_string_array(hero.get("unlocked_arts", [])).has(art_id) or talent_str == art_id
		var active_slots: Array[String] = _to_string_array(hero.get("active_arts", []))
		is_equipped = active_slots.has(art_id) or talent_str == art_id

	var base_power: float = float(adef.get("power_mult", 1.0))
	var power_step: float = float(adef.get("level_power_step", 0.12))
	var eff_power: float = snappedf(base_power + float(lv - 1) * power_step, 0.001)

	var base_cd: float = float(adef.get("cd_sec", 8.0))
	var cd_step: float = absf(float(adef.get("level_cd_step", 0.35)))
	var eff_cd: float = snappedf(maxf(1.5, base_cd - float(lv - 1) * cd_step), 0.01)

	var costs: Array[int] = _to_int_array(adef.get("upgrade_wp_costs", [0, 30, 60, 100, 150]))
	var max_lv: int = costs.size() if (not costs.is_empty() and costs[0] == 0) else costs.size() + 1
	var next_wp: int = -1
	if lv < max_lv:
		next_wp = costs[lv] if (not costs.is_empty() and costs[0] == 0) else costs[lv - 1]

	var out: Dictionary = adef.duplicate(true)
	out["level"] = lv
	out["max_level"] = max_lv
	out["next_wp_cost"] = next_wp
	out["power_mult"] = eff_power
	out["cd_sec"] = eff_cd
	out["is_unlocked"] = is_unlocked
	out["is_equipped"] = is_equipped
	return out


func _find_passive_node(hero_id: String, node_id: String) -> Dictionary:
	var info: Dictionary = _find_passive_branch_and_node(hero_id, node_id)
	return info.get("node", {}) as Dictionary


func _find_passive_branch_and_node(hero_id: String, node_id: String) -> Dictionary:
	if not _heroes_db.has(hero_id):
		return {}
	var hcfg: Dictionary = _heroes_db[hero_id] as Dictionary
	var branches: Array[Dictionary] = _to_dict_array(hcfg.get("passive_branches", []))
	for branch: Dictionary in branches:
		var nodes: Array[Dictionary] = _to_dict_array(branch.get("nodes", []))
		for node: Dictionary in nodes:
			if String(node.get("id", "")) == node_id:
				return {
					"branch": branch,
					"branch_nodes": nodes,
					"node": node,
				}
	return {}


# ============================================================================
# Delegated Equipment, Inventory, Economy, Quests & Save Public API
# ============================================================================

func get_owned_equipment() -> Dictionary:
	return _owned_equipment.duplicate(true)


func get_equipped_map(hero_id: String) -> Dictionary:
	if not _heroes.has(hero_id):
		return {}
	return ((_heroes[hero_id] as Dictionary).get("equipped", {}) as Dictionary).duplicate(true)


func equip_item(hero_id: String, slot: String, eq_id: String) -> Dictionary:
	return _inv_eco.equip_item(hero_id, slot, eq_id)


func unequip_item(hero_id: String, slot: String) -> Dictionary:
	return _inv_eco.unequip_item(hero_id, slot)


func preview_equip_delta(hero_id: String, slot: String, eq_id: String) -> Dictionary:
	return _inv_eco.preview_equip_delta(hero_id, slot, eq_id)


func auto_equip_best(hero_id: String) -> Dictionary:
	return _inv_eco.auto_equip_best(hero_id)


func get_active_sets(hero_id: String) -> Array[Dictionary]:
	return _inv_eco.get_active_sets(hero_id)


func socket_gem(hero_id: String, gem_slot: int, gem_id: String) -> Dictionary:
	return _inv_eco.socket_gem(hero_id, gem_slot, gem_id)


func unsocket_gem(hero_id: String, gem_slot: int) -> Dictionary:
	return _inv_eco.unsocket_gem(hero_id, gem_slot)


func enhance_equipment(eq_id: String) -> Dictionary:
	return _inv_eco.enhance_equipment(eq_id)


func get_item_count(item_id: String) -> int:
	return int(_inventory.get(item_id, 0))


func get_items_by_category(cat: String) -> Array[Dictionary]:
	return _inv_eco.get_items_by_category(cat)


func add_item(item_id: String, qty: int = 1) -> void:
	if qty <= 0 or not _items_db.has(item_id):
		return
	_inventory[item_id] = int(_inventory.get(item_id, 0)) + qty
	state_changed.emit("inventory")


func consume_item(item_id: String, qty: int = 1) -> bool:
	if qty <= 0:
		return false
	var cur: int = get_item_count(item_id)
	if cur < qty:
		return false
	var next_qty: int = cur - qty
	if next_qty <= 0:
		_inventory.erase(item_id)
	else:
		_inventory[item_id] = next_qty
	state_changed.emit("inventory")
	return true


func use_item(item_id: String, target_hero_id: String = "", in_combat: bool = false) -> Dictionary:
	return _inv_eco.use_item(item_id, target_hero_id, in_combat)


func equip_pouch_item(pouch_slot: int, item_id: String) -> Dictionary:
	return _inv_eco.equip_pouch_item(pouch_slot, item_id)


func tick_pouch_buffs(dt: float) -> void:
	_inv_eco.tick_pouch_buffs(dt)


func get_pouch_slots() -> Array[Dictionary]:
	return _inv_eco.get_pouch_slots()


func get_quick_items() -> Array[String]:
	return _quick_items.duplicate()


func set_quick_item(slot_idx: int, item_id: String) -> bool:
	if slot_idx < 0 or slot_idx >= MAX_QUICK_ITEMS:
		return false
	if item_id != "" and not _items_db.has(item_id):
		return false
	_quick_items[slot_idx] = item_id
	state_changed.emit("quickbar")
	return true


func set_quick_item_slot(slot_idx: int, item_id: String) -> bool:
	return set_quick_item(slot_idx, item_id)


func get_shop_catalog(shop_id: String) -> Array[Dictionary]:
	return _inv_eco.get_shop_catalog(shop_id)


func buy_from_shop(shop_id: String, entry_id: String, entry_type: String = "auto") -> Dictionary:
	return _inv_eco.buy_from_shop(shop_id, entry_id, entry_type)


func get_sell_price(entry_type: String, entry_id: String) -> int:
	return _inv_eco.get_sell_price(entry_type, entry_id)


func get_sellable_entries(filter_cat: String = "all") -> Array[Dictionary]:
	return _inv_eco.get_sellable_entries(filter_cat)


func sell_entry(entry_type: String, entry_id: String, qty: int = 1) -> Dictionary:
	return _inv_eco.sell_entry_internal(entry_type, entry_id, qty, true)


func sell_all_surplus_loot() -> Dictionary:
	return _inv_eco.sell_all_surplus_loot()


func get_all_recipes() -> Array[Dictionary]:
	return get_alchemy_recipes()


func synthesize_recipe(recipe_id: String) -> Dictionary:
	return _inv_eco.synthesize_recipe(recipe_id)


func craft_alchemy_recipe(recipe_id: String) -> Dictionary:
	return _inv_eco.synthesize_recipe(recipe_id)


func get_chest_reward_def(chest_id: String) -> Dictionary:
	return (_chest_rewards_db.get(chest_id, {}) as Dictionary).duplicate(true)


func get_all_chest_rewards() -> Dictionary:
	return _chest_rewards_db.duplicate(true)


func claim_chest_reward(chest_id: String, gold_amt: int, item_id: String = "", eq_id: String = "") -> Dictionary:
	return _inv_eco.claim_chest_reward(chest_id, gold_amt, item_id, eq_id)


func get_quest_def(qid: String) -> Dictionary:
	return _quests_save.get_quest_def(qid)


func get_quest_status(qid: String) -> String:
	return _quests_save.get_quest_status(qid)


func get_quest_progress(qid: String) -> Dictionary:
	return _quests_save.get_quest_progress(qid)


func get_all_quests_grouped() -> Dictionary:
	return _quests_save.get_all_quests_grouped()


func accept_quest(qid: String) -> Dictionary:
	return _quests_save.accept_quest(qid)


func turnin_quest(qid: String) -> Dictionary:
	return _quests_save.turnin_quest(qid)


func set_tracked_quest(qid: String) -> bool:
	return _quests_save.set_tracked_quest(qid)


func get_tracked_quest_id() -> String:
	return _tracked_quest_id


func get_tracked_quest_snapshot() -> Dictionary:
	return _quests_save.get_tracked_quest_snapshot()


func notify_quest_event(event_kind: String, key: String = "", amount: int = 1) -> Array[String]:
	return _quests_save.notify_quest_event(event_kind, key, amount)


func inspect_landmark(landmark_id: String) -> Array[String]:
	if landmark_id.is_empty():
		return []
	return notify_quest_event("inspect_landmark", landmark_id, 1)


func get_npc_quest_status(npc_id: String) -> Dictionary:
	return _quests_save.get_npc_quest_status(npc_id)


func record_gather_stat(kind: String, item_id: String, qty: int) -> void:
	_quests_save.record_gather_stat(kind, item_id, qty)


func get_gather_stats() -> Dictionary:
	return _gather_stats.duplicate(true)


func record_monster_defeated(species_id: String, count: int = 1) -> Array[String]:
	return _quests_save.record_monster_defeated(species_id, count)


func get_waystones() -> Array[Dictionary]:
	return _quests_save.get_waystones()


func discover_waystone(wid: String) -> bool:
	return _quests_save.discover_waystone(wid)


func capture_state() -> Dictionary:
	return _quests_save.capture_state()


func apply_state(data: Dictionary) -> bool:
	return _quests_save.apply_state(data)


func save_atomic(path: String = "user://windbell_r35_save_0.json") -> Error:
	return _quests_save.save_atomic(path)


func load_save(path: String = "user://windbell_r35_save_0.json") -> Dictionary:
	return _quests_save.load_save(path)


func get_r40_state_diagnostics() -> Dictionary:
	return _quests_save.get_r40_state_diagnostics()


# ============================================================================
# Read-Only Database & State Accessors
# ============================================================================

func get_database() -> Dictionary:
	return _db


func get_combat_config() -> Dictionary:
	return _combat_config.duplicate(true)


func get_enemy_spec(species_id: String) -> Dictionary:
	return (_enemies_db.get(species_id, {}) as Dictionary).duplicate(true)


func get_enemy_def(species_id: String) -> Dictionary:
	return get_enemy_spec(species_id)


func get_equipment_def(eq_id: String) -> Dictionary:
	return (_equipment_db.get(eq_id, {}) as Dictionary).duplicate(true)


func get_item_def(item_id: String) -> Dictionary:
	return (_items_db.get(item_id, {}) as Dictionary).duplicate(true)


func get_gem_def(gem_id: String) -> Dictionary:
	return (_chime_gems_db.get(gem_id, {}) as Dictionary).duplicate(true)


func get_art_def(art_id: String) -> Dictionary:
	return (_arts_db.get(art_id, {}) as Dictionary).duplicate(true)


func get_gold() -> int:
	return _gold


func get_hero_order() -> Array[String]:
	return _hero_order.duplicate()


func get_equip_slot_labels() -> Dictionary:
	return _equip_slot_labels_zh.duplicate(true)


func get_alchemy_recipes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: Dictionary in _alchemy_recipes_db:
		out.append(r.duplicate(true))
	return out


func get_forge_enhance_costs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: Dictionary in _forge_enhance_costs_db:
		out.append(c.duplicate(true))
	return out


func get_owned_gems() -> Dictionary:
	return _owned_gems.duplicate(true)


func get_opened_chests() -> Dictionary:
	return _opened_chests.duplicate(true)


func get_hero_passive_branches(hero_id: String) -> Array[Dictionary]:
	if not _heroes_db.has(hero_id):
		return []
	var hcfg: Dictionary = _heroes_db[hero_id] as Dictionary
	return _to_dict_array(hcfg.get("passive_branches", []))


# ============================================================================
# Internal Typed Conversion & Utility Helpers
# ============================================================================

func _resolve_fs_path(path: String) -> String:
	if path.begins_with("user://") or path.begins_with("res://"):
		return ProjectSettings.globalize_path(path)
	return path


func _to_string_array(raw: Variant) -> Array[String]:
	var out: Array[String] = []
	if raw is Array:
		for item: Variant in (raw as Array):
			out.append(str(item))
	return out


func _to_int_array(raw: Variant) -> Array[int]:
	var out: Array[int] = []
	if raw is Array:
		for item: Variant in (raw as Array):
			out.append(int(item))
	return out


func _to_dict_array(raw: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if raw is Array:
		for item: Variant in (raw as Array):
			if item is Dictionary:
				out.append((item as Dictionary).duplicate(true))
	return out


func _sorted_dict_keys(d: Dictionary) -> Array[String]:
	var keys: Array[String] = []
	for k: Variant in d.keys():
		keys.append(str(k))
	keys.sort()
	return keys


func _sanitize_zh_display_text(text: String) -> String:
	var out: String = text
	out = out.replace("「Orph-...」", "「古老风篆」")
	out = out.replace("Orph-...", "古老风篆")
	out = out.replace("Zone 6 · ", "北高地第六域 · ")
	out = out.replace("Zone 7 · ", "北高地第七域 · ")
	out = out.replace("Zone 8 · ", "北高地第八域 · ")
	out = out.replace("Zone 9 · ", "北高地第九域 · ")
	out = out.replace("魔攻", "魔力")
	return out
