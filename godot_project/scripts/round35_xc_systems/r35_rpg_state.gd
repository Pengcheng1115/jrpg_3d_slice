extends Node
class_name R35RPGState

## Round 35 Modular RPG Progression, 8-Slot Equipment, Arts/Skills,
## 5-Category Inventory/Pouch, Economy & Crash-Safe Atomic Save/Load Engine.
##
## Strictly implements README_R35_INTERFACE.md Section 3B:
## - Pattern 1 (rpg): Authoritative base attributes + source-tagged modifier stack
##   (flat summed -> pct summed -> more multiplied -> rounded once at output).
##   Zero stat drift guaranteed on any equip/unequip/gem/set/passive/pouch cycle.
## - HP Ratio Preservation Rule: When max_hp changes outside level-up, current HP
##   preserves old_hp / old_max_hp ratio (clamped >= 1 if alive, 0 if dead).
##   On true level-up, gained max_hp delta is healed cleanly.
## - Pattern 2+3 (save-systems): SAVE_VERSION = 1, JSON plain-data snapshot,
##   atomic .tmp -> .bak -> target write, automatic .bak fallback on corruption.

signal state_changed(section: String)
signal hero_leveled_up(hero_id: String, new_level: int, gains: Dictionary)
signal toast_requested(text: String, kind: String)

const SAVE_VERSION: int = 1
const DEFAULT_DB_PATH: String = "res://data/round35/r35_rpg_database.json"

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

# Authoritative mutable game state
var _gold: int = 680
var _bonus_exp_pool: int = 0
var _active_squad: Array[String] = []
var _leader_id: String = "aren"
var _heroes: Dictionary = {} # hero_id -> authoritative state dict
var _hero_mods: Dictionary = {} # hero_id -> Array[Dictionary] source-tagged mods
var _owned_equipment: Dictionary = {} # eq_id -> { "count": int, "enhance_lv": int }
var _owned_gems: Dictionary = {} # gem_id -> int
var _inventory: Dictionary = {} # item_id -> int
var _pouch_slots: Array[Dictionary] = [] # size 3
var _quick_items: Array[String] = [] # size 4
var _opened_chests: Dictionary = {} # chest_id -> bool


# ============================================================================
# Lifecycle & Database Loading
# ============================================================================

func setup(db_path: String = DEFAULT_DB_PATH) -> bool:
	_db_path = db_path
	if not FileAccess.file_exists(db_path):
		push_error("R35RPGState: database file not found: %s" % db_path)
		return false
	var raw: String = FileAccess.get_file_as_string(db_path)
	if raw.is_empty():
		push_error("R35RPGState: database file is empty: %s" % db_path)
		return false
	var json: JSON = JSON.new()
	var parse_err: Error = json.parse(raw)
	if parse_err != OK or not (json.data is Dictionary):
		push_error("R35RPGState: failed to parse JSON (%s): %s" % [db_path, json.get_error_message()])
		return false

	_db = json.data as Dictionary
	_level_cap = maxi(1, int(_db.get("level_cap", 30)))
	_xp_table = _to_int_array(_db.get("xp_table", []))
	_combat_config = _db.get("combat_config", {}) as Dictionary
	_heroes_db = _db.get("heroes", {}) as Dictionary

	var raw_slots: Array[String] = _to_string_array(_db.get("equip_slots", DEFAULT_EQUIP_SLOTS))
	_equip_slots = raw_slots if raw_slots.size() == 8 else DEFAULT_EQUIP_SLOTS.duplicate()
	_equip_slot_labels_zh = _db.get("equip_slot_labels_zh", {}) as Dictionary
	_equipment_db = _db.get("equipment", {}) as Dictionary
	_equipment_sets_db = _db.get("equipment_sets", {}) as Dictionary
	_chime_gems_db = _db.get("chime_gems", {}) as Dictionary
	_arts_db = _db.get("arts", {}) as Dictionary
	_items_db = _db.get("items", {}) as Dictionary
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

	# Detect whether crit values in DB are ratios (0.08 = 8%) or percentage points (8 = 8%)
	_crit_is_ratio = false
	for hid: String in _hero_order:
		var hcfg: Dictionary = _heroes_db.get(hid, {}) as Dictionary
		var bstats: Dictionary = hcfg.get("base_stats", {}) as Dictionary
		var cval: float = float(bstats.get("crit", 0.0))
		if cval > 0.0 and cval < 1.0:
			_crit_is_ratio = true
			break

	reset_new_game()
	return true


func reset_new_game() -> void:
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

	# Initialize all heroes from DB
	for hid: String in _hero_order:
		var hcfg: Dictionary = _heroes_db.get(hid, {}) as Dictionary
		var start_lv: int = clampi(int(hcfg.get("start_level", 1)), 1, _level_cap)
		var equipped_map: Dictionary = {}
		var def_eq: Dictionary = hcfg.get("default_equipment", {}) as Dictionary
		for slot: String in _equip_slots:
			var eq_id: String = String(def_eq.get(slot, ""))
			if eq_id != "" and _equipment_db.has(eq_id):
				equipped_map[slot] = eq_id
				_grant_owned_equipment(eq_id, 1)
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

	# Set default 3-member squad & leader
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

	# Seed starter inventory across all 5 categories, gems, and extra equipment if specified
	_seed_starter_inventory()

	# Rebuild all modifier stacks and set initial full HP
	for hid: String in _hero_order:
		_rebuild_hero_modifiers(hid)
		var max_hp: int = _compute_stat_int(hid, "max_hp")
		var hero: Dictionary = _heroes[hid] as Dictionary
		hero["hp"] = max_hp

	state_changed.emit("reset")


func _seed_starter_inventory() -> void:
	# Explicit DB starter items if present
	var start_items_raw: Variant = _db.get("starting_items", null)
	if start_items_raw is Dictionary:
		var si_dict: Dictionary = start_items_raw as Dictionary
		for key_var: Variant in si_dict.keys():
			var iid: String = String(key_var)
			var qty: int = int(si_dict[key_var])
			if _items_db.has(iid) and qty > 0:
				_inventory[iid] = int(_inventory.get(iid, 0)) + qty
	elif start_items_raw is Array:
		for entry: Dictionary in _to_dict_array(start_items_raw):
			var iid: String = String(entry.get("item_id", entry.get("id", "")))
			var qty: int = int(entry.get("qty", entry.get("count", 1)))
			if _items_db.has(iid) and qty > 0:
				_inventory[iid] = int(_inventory.get(iid, 0)) + qty

	# Guarantee all 5 categories have at least starter items
	var cat_seeded: Dictionary = {}
	for iid_var: Variant in _inventory.keys():
		var iid: String = String(iid_var)
		if int(_inventory[iid]) > 0 and _items_db.has(iid):
			var cat: String = String((_items_db[iid] as Dictionary).get("category", ""))
			cat_seeded[cat] = true

	var item_keys: Array[String] = _sorted_dict_keys(_items_db)
	for cat: String in ITEM_CATEGORIES:
		if cat_seeded.get(cat, false):
			continue
		var added_for_cat: int = 0
		for iid: String in item_keys:
			var idef: Dictionary = _items_db[iid] as Dictionary
			if String(idef.get("category", "")) == cat:
				var qty: int = 3 if cat in ["consumable", "tactical", "pouch", "material"] else 1
				_inventory[iid] = qty
				added_for_cat += 1
				if added_for_cat >= 2:
					break

	# Ensure enough starter forge materials exist to allow at least one forge test
	if not _forge_enhance_costs_db.is_empty():
		var first_tier: Dictionary = _forge_enhance_costs_db[0] as Dictionary
		var mat_id: String = String(first_tier.get("material_id", ""))
		var mat_qty: int = int(first_tier.get("material_qty", 1))
		if mat_id != "" and _items_db.has(mat_id) and get_item_count(mat_id) < mat_qty + 2:
			_inventory[mat_id] = mat_qty + 2

	# Ensure enough starter ingredients exist for the first alchemy recipe
	if not _alchemy_recipes_db.is_empty():
		var first_rec: Dictionary = _alchemy_recipes_db[0] as Dictionary
		var ings: Array[Dictionary] = _to_dict_array(first_rec.get("ingredients", []))
		for ing: Dictionary in ings:
			var mat_id: String = String(ing.get("item_id", ing.get("id", "")))
			var mat_qty: int = int(ing.get("qty", 1))
			if mat_id != "" and _items_db.has(mat_id) and get_item_count(mat_id) < mat_qty:
				_inventory[mat_id] = mat_qty

	# Seed extra unequipped starter gems if DB defines or add 1 spare common gem
	var start_gems_raw: Variant = _db.get("starting_gems", null)
	if start_gems_raw is Array:
		for gid: String in _to_string_array(start_gems_raw):
			if _chime_gems_db.has(gid):
				_owned_gems[gid] = int(_owned_gems.get(gid, 0)) + 1
	elif not _chime_gems_db.is_empty():
		var gkeys: Array[String] = _sorted_dict_keys(_chime_gems_db)
		for idx: int in range(mini(2, gkeys.size())):
			var gid: String = gkeys[idx]
			_owned_gems[gid] = int(_owned_gems.get(gid, 0)) + 1

	# Seed default 4 quick items from combat-usable consumables/tacticals
	var def_quick: Array[String] = _to_string_array(_db.get("default_quick_items", []))
	var q_idx: int = 0
	for qid: String in def_quick:
		if q_idx >= MAX_QUICK_ITEMS:
			break
		if _items_db.has(qid):
			_quick_items[q_idx] = qid
			q_idx += 1
	if q_idx < MAX_QUICK_ITEMS:
		for iid: String in item_keys:
			if q_idx >= MAX_QUICK_ITEMS:
				break
			var idef: Dictionary = _items_db[iid] as Dictionary
			var cat: String = String(idef.get("category", ""))
			if (cat == "consumable" or cat == "tactical") and bool(idef.get("usable_in_combat", false)):
				if not _quick_items.has(iid) and get_item_count(iid) > 0:
					_quick_items[q_idx] = iid
					q_idx += 1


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
# Stats & Source-Tagged Modifier Stack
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
	var active_pouch: Array[Dictionary] = _get_active_pouch_buffs()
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


func set_hero_hp(hero_id: String, new_hp: int) -> void:
	if not _heroes.has(hero_id):
		return
	var max_hp: int = _compute_stat_int(hero_id, "max_hp")
	var hero: Dictionary = _heroes[hero_id] as Dictionary
	hero["hp"] = clampi(new_hp, 0, max_hp)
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
	if next_hp != prev_hp:
		state_changed.emit("stats")
	return next_hp - prev_hp


func full_restore_party() -> void:
	for hid: String in _hero_order:
		var hero: Dictionary = _heroes[hid] as Dictionary
		hero["hp"] = _compute_stat_int(hid, "max_hp")
	state_changed.emit("stats")


func _rebuild_hero_modifiers(hero_id: String) -> void:
	if not _heroes.has(hero_id):
		return
	var hero: Dictionary = _heroes[hero_id] as Dictionary
	var mods: Array[Dictionary] = []

	# 1. Potential allocation (flat)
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

	# 2. 8-Slot Equipment + Forge Enhancements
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

	# 3. Equipment Set Bonuses (2pc / 4pc)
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

	# 4. 2 Chime Gem Slots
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

	# 5. Unlocked Passive Skill Tree Nodes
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

	# 6. Active Pouch Buffs (squad-wide)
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

	_hero_mods[hero_id] = mods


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

	# Also surface any non-core stat modifiers from passives/sets/pouch/gear (e.g. aggro_mult, heal_boost)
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
			_grant_owned_equipment(eq_id, 1)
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

		# Unlock any arts gated by level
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
# 8-Slot Equipment, Chime Gems, Set Bonuses & Hawk Smithy Enhance
# ============================================================================

func get_owned_equipment() -> Dictionary:
	return _owned_equipment.duplicate(true)


func get_equipped_map(hero_id: String) -> Dictionary:
	if not _heroes.has(hero_id):
		return {}
	return ((_heroes[hero_id] as Dictionary).get("equipped", {}) as Dictionary).duplicate(true)


func equip_item(hero_id: String, slot: String, eq_id: String) -> Dictionary:
	if not _heroes.has(hero_id):
		return {"ok": false, "reason": "unknown_hero"}
	if not _equip_slots.has(slot):
		return {"ok": false, "reason": "invalid_slot"}
	if eq_id == "":
		return unequip_item(hero_id, slot)
	if not _equipment_db.has(eq_id):
		return {"ok": false, "reason": "unknown_equipment"}
	var owned_entry: Dictionary = _owned_equipment.get(eq_id, {}) as Dictionary
	var owned_count: int = int(owned_entry.get("count", 0))
	if owned_count <= 0:
		return {"ok": false, "reason": "not_owned"}

	var eq_def: Dictionary = _equipment_db[eq_id] as Dictionary
	if not _is_eq_compatible_with_slot(eq_def, slot):
		return {"ok": false, "reason": "slot_mismatch"}

	var usable_by: Array[String] = _to_string_array(eq_def.get("usable_by", []))
	if not usable_by.is_empty() and not usable_by.has(hero_id):
		return {"ok": false, "reason": "not_usable_by_hero"}

	var hero: Dictionary = _heroes[hero_id] as Dictionary
	var req_lv: int = int(eq_def.get("level_req", 1))
	if int(hero.get("level", 1)) < req_lv:
		return {"ok": false, "reason": "level_too_low", "level_req": req_lv}

	var equipped: Dictionary = hero.get("equipped", {}) as Dictionary
	var prev_eq_id: String = String(equipped.get(slot, ""))
	if prev_eq_id == eq_id:
		return {"ok": true, "slot": slot, "eq_id": eq_id, "prev_eq_id": prev_eq_id, "already_equipped": true}

	var used_elsewhere: int = _count_equipped_copies(eq_id, hero_id, slot)
	if owned_count - used_elsewhere <= 0:
		return {"ok": false, "reason": "all_copies_equipped"}

	var old_hp: int = int(hero.get("hp", 1))
	var old_max_hp: int = _compute_stat_int(hero_id, "max_hp")

	equipped[slot] = eq_id
	hero["equipped"] = equipped
	_rebuild_hero_modifiers(hero_id)
	_apply_hp_ratio_after_stat_change(hero_id, old_hp, old_max_hp)

	state_changed.emit("equipment")
	state_changed.emit("stats")
	return {"ok": true, "slot": slot, "eq_id": eq_id, "prev_eq_id": prev_eq_id}


func unequip_item(hero_id: String, slot: String) -> Dictionary:
	if not _heroes.has(hero_id):
		return {"ok": false, "reason": "unknown_hero"}
	if not _equip_slots.has(slot):
		return {"ok": false, "reason": "invalid_slot"}

	var hero: Dictionary = _heroes[hero_id] as Dictionary
	var equipped: Dictionary = hero.get("equipped", {}) as Dictionary
	var prev_eq_id: String = String(equipped.get(slot, ""))
	if prev_eq_id == "":
		return {"ok": true, "slot": slot, "prev_eq_id": ""}

	var old_hp: int = int(hero.get("hp", 1))
	var old_max_hp: int = _compute_stat_int(hero_id, "max_hp")

	equipped[slot] = ""
	hero["equipped"] = equipped
	_rebuild_hero_modifiers(hero_id)
	_apply_hp_ratio_after_stat_change(hero_id, old_hp, old_max_hp)

	state_changed.emit("equipment")
	state_changed.emit("stats")
	return {"ok": true, "slot": slot, "prev_eq_id": prev_eq_id}


func preview_equip_delta(hero_id: String, slot: String, eq_id: String) -> Dictionary:
	var zero_delta: Dictionary = {"max_hp": 0, "atk": 0, "mag": 0, "def": 0, "agi": 0, "crit": 0.0 if _crit_is_ratio else 0}
	if not _heroes.has(hero_id) or not _equip_slots.has(slot):
		return zero_delta
	if eq_id != "" and not _equipment_db.has(eq_id):
		return zero_delta
	if eq_id != "":
		var eq_def: Dictionary = _equipment_db[eq_id] as Dictionary
		if not _is_eq_compatible_with_slot(eq_def, slot):
			return zero_delta

	var hero: Dictionary = _heroes[hero_id] as Dictionary
	var equipped: Dictionary = hero.get("equipped", {}) as Dictionary
	var original_eq: String = String(equipped.get(slot, ""))
	if original_eq == eq_id:
		return zero_delta

	var before: Dictionary = get_hero_stats(hero_id)

	# Temporarily swap in-place without touching HP or emitting signals, then restore cleanly
	equipped[slot] = eq_id
	_rebuild_hero_modifiers(hero_id)
	var after: Dictionary = get_hero_stats(hero_id)
	equipped[slot] = original_eq
	_rebuild_hero_modifiers(hero_id)

	var delta: Dictionary = {
		"max_hp": int(after["max_hp"]) - int(before["max_hp"]),
		"atk": int(after["atk"]) - int(before["atk"]),
		"mag": int(after["mag"]) - int(before["mag"]),
		"def": int(after["def"]) - int(before["def"]),
		"agi": int(after["agi"]) - int(before["agi"]),
	}
	if _crit_is_ratio:
		delta["crit"] = snappedf(float(after["crit"]) - float(before["crit"]), 0.0001)
	else:
		delta["crit"] = int(after["crit"]) - int(before["crit"])
	return delta


func auto_equip_best(hero_id: String) -> Dictionary:
	if not _heroes.has(hero_id):
		return {"ok": false, "reason": "unknown_hero"}
	var hero: Dictionary = _heroes[hero_id] as Dictionary
	var hcfg: Dictionary = _heroes_db.get(hero_id, {}) as Dictionary
	var role: String = String(hcfg.get("role", "attacker"))
	var hero_lv: int = int(hero.get("level", 1))
	var changed_slots: Dictionary = {}

	for slot: String in _equip_slots:
		var cur_eq: String = String((hero.get("equipped", {}) as Dictionary).get(slot, ""))
		var best_eq: String = cur_eq
		var best_score: float = _score_equipment_for_role(cur_eq, role) if cur_eq != "" else -1.0

		for eq_key_var: Variant in _owned_equipment.keys():
			var cand_id: String = String(eq_key_var)
			var owned_entry: Dictionary = _owned_equipment[cand_id] as Dictionary
			var owned_count: int = int(owned_entry.get("count", 0))
			if owned_count <= 0 or not _equipment_db.has(cand_id):
				continue
			var eq_def: Dictionary = _equipment_db[cand_id] as Dictionary
			if not _is_eq_compatible_with_slot(eq_def, slot):
				continue
			var usable_by: Array[String] = _to_string_array(eq_def.get("usable_by", []))
			if not usable_by.is_empty() and not usable_by.has(hero_id):
				continue
			if hero_lv < int(eq_def.get("level_req", 1)):
				continue
			if cand_id != cur_eq and owned_count - _count_equipped_copies(cand_id, hero_id, slot) <= 0:
				continue
			var score: float = _score_equipment_for_role(cand_id, role)
			if score > best_score + 0.001:
				best_score = score
				best_eq = cand_id

		if best_eq != cur_eq and best_eq != "":
			var res: Dictionary = equip_item(hero_id, slot, best_eq)
			if bool(res.get("ok", false)):
				changed_slots[slot] = best_eq

	return {"ok": true, "hero_id": hero_id, "changed_slots": changed_slots}


func get_active_sets(hero_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not _heroes.has(hero_id):
		return out
	var hero: Dictionary = _heroes[hero_id] as Dictionary
	var equipped: Dictionary = hero.get("equipped", {}) as Dictionary
	var set_counts: Dictionary = {}

	for slot: String in _equip_slots:
		var eq_id: String = String(equipped.get(slot, ""))
		if eq_id == "" or not _equipment_db.has(eq_id):
			continue
		var eq_def: Dictionary = _equipment_db[eq_id] as Dictionary
		var set_id: String = String(eq_def.get("set_id", ""))
		if set_id != "":
			set_counts[set_id] = int(set_counts.get(set_id, 0)) + 1

	for set_id: String in _sorted_dict_keys(set_counts):
		var count: int = int(set_counts[set_id])
		if not _equipment_sets_db.has(set_id):
			continue
		var sdef: Dictionary = _equipment_sets_db[set_id] as Dictionary
		var bonuses_map: Dictionary = sdef.get("bonuses", {}) as Dictionary
		var active_tiers: Array[int] = []
		var active_bonuses: Array[Dictionary] = []

		var tier_keys: Array[String] = _sorted_dict_keys(bonuses_map)
		for tkey: String in tier_keys:
			var req_pieces: int = int(tkey)
			if count >= req_pieces:
				var bdef: Dictionary = bonuses_map[tkey] as Dictionary
				active_tiers.append(req_pieces)
				active_bonuses.append({
					"tier": req_pieces,
					"desc_zh": String(bdef.get("desc_zh", "")),
					"mods": _to_dict_array(bdef.get("mods", [])),
				})

		if not active_tiers.is_empty():
			out.append({
				"set_id": set_id,
				"name_zh": String(sdef.get("name_zh", set_id)),
				"pieces": count,
				"active_tiers": active_tiers,
				"bonuses": active_bonuses,
			})
	return out


func socket_gem(hero_id: String, gem_slot: int, gem_id: String) -> Dictionary:
	if not _heroes.has(hero_id):
		return {"ok": false, "reason": "unknown_hero"}
	if gem_slot < 0 or gem_slot >= MAX_GEM_SLOTS:
		return {"ok": false, "reason": "invalid_gem_slot"}
	if gem_id == "":
		return unsocket_gem(hero_id, gem_slot)
	if not _chime_gems_db.has(gem_id):
		return {"ok": false, "reason": "unknown_gem"}

	var hero: Dictionary = _heroes[hero_id] as Dictionary
	var gems: Array[String] = _to_string_array(hero.get("gems", ["", ""]))
	while gems.size() < MAX_GEM_SLOTS:
		gems.append("")
	var prev_gem_id: String = gems[gem_slot]
	if prev_gem_id == gem_id:
		return {"ok": true, "gem_slot": gem_slot, "gem_id": gem_id, "prev_gem_id": prev_gem_id}

	var owned_count: int = int(_owned_gems.get(gem_id, 0))
	var socketed_elsewhere: int = _count_socketed_gems(gem_id, hero_id, gem_slot)
	if owned_count - socketed_elsewhere <= 0:
		return {"ok": false, "reason": "no_available_gem"}

	var old_hp: int = int(hero.get("hp", 1))
	var old_max_hp: int = _compute_stat_int(hero_id, "max_hp")

	gems[gem_slot] = gem_id
	hero["gems"] = gems
	_rebuild_hero_modifiers(hero_id)
	_apply_hp_ratio_after_stat_change(hero_id, old_hp, old_max_hp)

	state_changed.emit("gems")
	state_changed.emit("stats")
	return {"ok": true, "gem_slot": gem_slot, "gem_id": gem_id, "prev_gem_id": prev_gem_id}


func unsocket_gem(hero_id: String, gem_slot: int) -> Dictionary:
	if not _heroes.has(hero_id):
		return {"ok": false, "reason": "unknown_hero"}
	if gem_slot < 0 or gem_slot >= MAX_GEM_SLOTS:
		return {"ok": false, "reason": "invalid_gem_slot"}

	var hero: Dictionary = _heroes[hero_id] as Dictionary
	var gems: Array[String] = _to_string_array(hero.get("gems", ["", ""]))
	while gems.size() < MAX_GEM_SLOTS:
		gems.append("")
	var prev_gem_id: String = gems[gem_slot]
	if prev_gem_id == "":
		return {"ok": true, "gem_slot": gem_slot, "prev_gem_id": ""}

	var old_hp: int = int(hero.get("hp", 1))
	var old_max_hp: int = _compute_stat_int(hero_id, "max_hp")

	gems[gem_slot] = ""
	hero["gems"] = gems
	_rebuild_hero_modifiers(hero_id)
	_apply_hp_ratio_after_stat_change(hero_id, old_hp, old_max_hp)

	state_changed.emit("gems")
	state_changed.emit("stats")
	return {"ok": true, "gem_slot": gem_slot, "prev_gem_id": prev_gem_id}


func enhance_equipment(eq_id: String) -> Dictionary:
	if not _equipment_db.has(eq_id):
		return {"ok": false, "reason": "unknown_equipment"}
	if not _owned_equipment.has(eq_id):
		return {"ok": false, "reason": "not_owned"}
	var owned_entry: Dictionary = _owned_equipment[eq_id] as Dictionary
	if int(owned_entry.get("count", 0)) <= 0:
		return {"ok": false, "reason": "not_owned"}

	var eq_def: Dictionary = _equipment_db[eq_id] as Dictionary
	var cur_lv: int = int(owned_entry.get("enhance_lv", 0))
	var max_lv: int = int(eq_def.get("max_enhance", 5))
	if cur_lv >= max_lv:
		return {"ok": false, "reason": "already_max_enhance", "enhance_lv": cur_lv}
	if cur_lv >= _forge_enhance_costs_db.size():
		return {"ok": false, "reason": "missing_forge_tier", "enhance_lv": cur_lv}

	var tier_cost: Dictionary = _forge_enhance_costs_db[cur_lv] as Dictionary
	var gold_cost: int = int(tier_cost.get("gold", 0))
	var mat_id: String = String(tier_cost.get("material_id", ""))
	var mat_qty: int = int(tier_cost.get("material_qty", 0))

	if _gold < gold_cost:
		return {"ok": false, "reason": "insufficient_gold", "need_gold": gold_cost, "have_gold": _gold}
	if mat_id != "" and mat_qty > 0 and get_item_count(mat_id) < mat_qty:
		return {"ok": false, "reason": "insufficient_material", "material_id": mat_id, "need_qty": mat_qty}

	var hp_snap: Dictionary = _capture_all_hero_hp_snapshots()

	_gold -= gold_cost
	if mat_id != "" and mat_qty > 0:
		consume_item(mat_id, mat_qty)

	var new_lv: int = cur_lv + 1
	owned_entry["enhance_lv"] = new_lv
	_owned_equipment[eq_id] = owned_entry

	_restore_all_hero_hp_ratios(hp_snap)
	state_changed.emit("equipment")
	state_changed.emit("economy")
	state_changed.emit("stats")
	toast_requested.emit("%s 强化至 +%d！" % [String(eq_def.get("name_zh", eq_id)), new_lv], "forge")

	return {
		"ok": true,
		"eq_id": eq_id,
		"old_lv": cur_lv,
		"new_lv": new_lv,
		"gold_spent": gold_cost,
		"material_id": mat_id,
		"material_qty": mat_qty,
	}


func _grant_owned_equipment(eq_id: String, count_add: int) -> void:
	if eq_id == "" or count_add <= 0:
		return
	if _owned_equipment.has(eq_id):
		var entry: Dictionary = _owned_equipment[eq_id] as Dictionary
		entry["count"] = int(entry.get("count", 0)) + count_add
		_owned_equipment[eq_id] = entry
	else:
		_owned_equipment[eq_id] = {"count": count_add, "enhance_lv": 0}


func _is_eq_compatible_with_slot(eq_def: Dictionary, slot: String) -> bool:
	var eq_slot: String = String(eq_def.get("slot", ""))
	if eq_slot == slot:
		return true
	if (slot == "acc1" or slot == "acc2") and (eq_slot == "acc" or eq_slot == "acc1" or eq_slot == "acc2"):
		return true
	return false


func _count_equipped_copies(eq_id: String, exclude_hero: String, exclude_slot: String) -> int:
	var used: int = 0
	for hid: String in _hero_order:
		var hero: Dictionary = _heroes[hid] as Dictionary
		var equipped: Dictionary = hero.get("equipped", {}) as Dictionary
		for slot: String in _equip_slots:
			if hid == exclude_hero and slot == exclude_slot:
				continue
			if String(equipped.get(slot, "")) == eq_id:
				used += 1
	return used


func _count_socketed_gems(gem_id: String, exclude_hero: String, exclude_slot: int) -> int:
	var used: int = 0
	for hid: String in _hero_order:
		var hero: Dictionary = _heroes[hid] as Dictionary
		var gems: Array[String] = _to_string_array(hero.get("gems", []))
		for g_idx: int in range(mini(MAX_GEM_SLOTS, gems.size())):
			if hid == exclude_hero and g_idx == exclude_slot:
				continue
			if gems[g_idx] == gem_id:
				used += 1
	return used


func _score_equipment_for_role(eq_id: String, role: String) -> float:
	if eq_id == "" or not _equipment_db.has(eq_id):
		return 0.0
	var eq_def: Dictionary = _equipment_db[eq_id] as Dictionary
	var enh_lv: int = int((_owned_equipment.get(eq_id, {}) as Dictionary).get("enhance_lv", 0))
	var totals: Dictionary = {"max_hp": 0.0, "atk": 0.0, "mag": 0.0, "def": 0.0, "agi": 0.0, "crit": 0.0}
	for m: Dictionary in _to_dict_array(eq_def.get("mods", [])):
		var skey: String = String(m.get("stat", ""))
		if totals.has(skey):
			var val: float = float(m.get("value", 0.0))
			if String(m.get("kind", "flat")) == "pct":
				val *= 100.0
			totals[skey] = float(totals[skey]) + val
	var enh_per: Dictionary = eq_def.get("enhance_per_level", {}) as Dictionary
	for skey_var: Variant in enh_per.keys():
		var skey: String = String(skey_var)
		if totals.has(skey):
			totals[skey] = float(totals[skey]) + float(enh_per[skey_var]) * float(enh_lv)

	var crit_weight: float = 280.0 if _crit_is_ratio else 2.8
	match role:
		"defender":
			return float(totals["def"]) * 2.4 + float(totals["max_hp"]) * 0.35 + float(totals["atk"]) * 1.0 + float(totals["mag"]) * 0.4 + float(totals["agi"]) * 0.5
		"healer":
			return float(totals["mag"]) * 2.5 + float(totals["max_hp"]) * 0.25 + float(totals["def"]) * 1.1 + float(totals["agi"]) * 1.0 + float(totals["crit"]) * crit_weight * 0.5
		"support":
			return float(totals["atk"]) * 1.4 + float(totals["mag"]) * 1.3 + float(totals["agi"]) * 1.9 + float(totals["crit"]) * crit_weight + float(totals["max_hp"]) * 0.20 + float(totals["def"]) * 0.7
		_:
			return float(totals["atk"]) * 2.3 + float(totals["crit"]) * crit_weight + float(totals["agi"]) * 1.2 + float(totals["max_hp"]) * 0.16 + float(totals["def"]) * 0.7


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
# 5-Category Items, Pouch Buffs, Quickbar, Shops, Alchemy & Chests
# ============================================================================

func get_item_count(item_id: String) -> int:
	return int(_inventory.get(item_id, 0))


func get_items_by_category(cat: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for iid: String in _sorted_dict_keys(_inventory):
		var qty: int = int(_inventory[iid])
		if qty <= 0 or not _items_db.has(iid):
			continue
		var idef: Dictionary = _items_db[iid] as Dictionary
		if cat != "all" and String(idef.get("category", "")) != cat:
			continue
		var row: Dictionary = idef.duplicate(true)
		row["count"] = qty
		out.append(row)
	return out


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
	if not _items_db.has(item_id):
		return {"ok": false, "reason": "unknown_item"}
	if get_item_count(item_id) <= 0:
		return {"ok": false, "reason": "out_of_stock"}

	var idef: Dictionary = _items_db[item_id] as Dictionary
	var cat: String = String(idef.get("category", ""))
	if cat == "pouch":
		# Equip into first empty pouch slot (or slot 0)
		var slot_idx: int = 0
		for idx: int in range(_pouch_slots.size()):
			var ps: Dictionary = _pouch_slots[idx] as Dictionary
			if String(ps.get("item_id", "")) == "" or float(ps.get("remaining_sec", 0.0)) <= 0.0:
				slot_idx = idx
				break
		return equip_pouch_item(slot_idx, item_id)

	if in_combat and not bool(idef.get("usable_in_combat", false)):
		return {"ok": false, "reason": "not_usable_in_combat"}
	if not in_combat and not bool(idef.get("usable_in_field", false)):
		return {"ok": false, "reason": "not_usable_in_field"}

	var scope: String = String(idef.get("target_scope", "none"))
	var effect: Dictionary = idef.get("effect", {}) as Dictionary
	var targets: Array[String] = []
	if scope == "single_ally":
		var tid: String = target_hero_id if _heroes.has(target_hero_id) else _leader_id
		if not _heroes.has(tid):
			return {"ok": false, "reason": "invalid_target"}
		targets.append(tid)
	elif scope == "all_allies":
		targets = _active_squad.duplicate()

	var allow_revive: bool = bool(effect.get("revive", effect.get("allow_revive", false)))
	var flat_heal: int = int(effect.get("heal_hp", effect.get("heal", 0)))
	var pct_heal: float = float(effect.get("heal_pct", 0.0))
	if pct_heal > 1.0:
		pct_heal /= 100.0
	if allow_revive and flat_heal <= 0 and pct_heal <= 0.0:
		pct_heal = 0.50

	if scope == "single_ally" and targets.size() == 1 and (flat_heal > 0 or pct_heal > 0.0):
		var t_hero: Dictionary = _heroes[targets[0]] as Dictionary
		if int(t_hero.get("hp", 0)) <= 0 and not allow_revive:
			return {"ok": false, "reason": "target_ko"}

	if not consume_item(item_id, 1):
		return {"ok": false, "reason": "out_of_stock"}

	var healed_map: Dictionary = {}
	for tid: String in targets:
		var t_stats: Dictionary = get_hero_stats(tid)
		var max_hp: int = int(t_stats.get("max_hp", 1))
		var heal_amt: int = flat_heal + roundi(float(max_hp) * pct_heal)
		if heal_amt > 0:
			healed_map[tid] = heal_hero(tid, heal_amt, allow_revive)
		var wp_gain: int = int(effect.get("wp_gain", 0))
		if wp_gain > 0:
			var hdict: Dictionary = _heroes[tid] as Dictionary
			hdict["wp"] = int(hdict.get("wp", 0)) + wp_gain
		var sp_gain: int = int(effect.get("sp_gain", 0))
		if sp_gain > 0:
			var hdict2: Dictionary = _heroes[tid] as Dictionary
			hdict2["sp"] = int(hdict2.get("sp", 0)) + sp_gain

	return {
		"ok": true,
		"item_id": item_id,
		"name_zh": String(idef.get("name_zh", item_id)),
		"category": cat,
		"target_scope": scope,
		"targets": targets,
		"effect": effect.duplicate(true),
		"healed": healed_map,
	}


func equip_pouch_item(pouch_slot: int, item_id: String) -> Dictionary:
	if pouch_slot < 0 or pouch_slot >= MAX_POUCH_SLOTS:
		return {"ok": false, "reason": "invalid_pouch_slot"}
	if not _items_db.has(item_id):
		return {"ok": false, "reason": "unknown_item"}
	var idef: Dictionary = _items_db[item_id] as Dictionary
	if String(idef.get("category", "")) != "pouch":
		return {"ok": false, "reason": "not_pouch_item"}
	if not consume_item(item_id, 1):
		return {"ok": false, "reason": "out_of_stock"}

	var hp_snap: Dictionary = _capture_all_hero_hp_snapshots()
	var dur: float = maxf(10.0, float(idef.get("pouch_duration_sec", 600.0)))
	var pmods: Array[Dictionary] = _to_dict_array(idef.get("pouch_mods", []))
	_pouch_slots[pouch_slot] = {
		"item_id": item_id,
		"name_zh": String(idef.get("name_zh", item_id)),
		"remaining_sec": dur,
		"duration_sec": dur,
		"mods": pmods,
	}

	_restore_all_hero_hp_ratios(hp_snap)
	state_changed.emit("pouch")
	state_changed.emit("stats")
	toast_requested.emit("随身干粮生效：%s" % String(idef.get("name_zh", item_id)), "pouch")

	return {
		"ok": true,
		"pouch_slot": pouch_slot,
		"item_id": item_id,
		"duration_sec": dur,
	}


func tick_pouch_buffs(dt: float) -> void:
	if dt <= 0.0:
		return
	var expired_indices: Array[int] = []
	for idx: int in range(_pouch_slots.size()):
		var ps: Dictionary = _pouch_slots[idx] as Dictionary
		var item_id: String = String(ps.get("item_id", ""))
		if item_id == "":
			continue
		var rem: float = float(ps.get("remaining_sec", 0.0)) - dt
		if rem <= 0.0:
			expired_indices.append(idx)
		else:
			ps["remaining_sec"] = rem
			_pouch_slots[idx] = ps

	if not expired_indices.is_empty():
		var hp_snap: Dictionary = _capture_all_hero_hp_snapshots()
		for idx: int in expired_indices:
			_pouch_slots[idx] = {
				"item_id": "",
				"name_zh": "",
				"remaining_sec": 0.0,
				"duration_sec": 0.0,
				"mods": [],
			}
		_restore_all_hero_hp_ratios(hp_snap)
		state_changed.emit("pouch")
		state_changed.emit("stats")


func get_pouch_slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ps: Dictionary in _pouch_slots:
		out.append(ps.duplicate(true))
	return out


func _get_active_pouch_buffs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for idx: int in range(_pouch_slots.size()):
		var ps: Dictionary = _pouch_slots[idx] as Dictionary
		var iid: String = String(ps.get("item_id", ""))
		var rem: float = float(ps.get("remaining_sec", 0.0))
		if iid != "" and rem > 0.0:
			out.append({
				"slot": idx,
				"item_id": iid,
				"name_zh": String(ps.get("name_zh", iid)),
				"remaining_sec": rem,
				"duration_sec": float(ps.get("duration_sec", rem)),
				"mods": _to_dict_array(ps.get("mods", [])),
			})
	return out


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


func buy_from_shop(shop_id: String, entry_id: String, entry_type: String = "auto") -> Dictionary:
	var resolved_type: String = entry_type
	var def: Dictionary = {}
	if resolved_type == "auto":
		if _equipment_db.has(entry_id):
			resolved_type = "equipment"
		elif _chime_gems_db.has(entry_id):
			resolved_type = "gem"
		elif _items_db.has(entry_id):
			resolved_type = "item"
		else:
			return {"ok": false, "reason": "unknown_entry"}

	match resolved_type:
		"equipment":
			if not _equipment_db.has(entry_id):
				return {"ok": false, "reason": "unknown_equipment"}
			def = _equipment_db[entry_id] as Dictionary
		"gem":
			if not _chime_gems_db.has(entry_id):
				return {"ok": false, "reason": "unknown_gem"}
			def = _chime_gems_db[entry_id] as Dictionary
		"item":
			if not _items_db.has(entry_id):
				return {"ok": false, "reason": "unknown_item"}
			def = _items_db[entry_id] as Dictionary
		_:
			return {"ok": false, "reason": "invalid_entry_type"}

	var listed_shop: String = String(def.get("shop_id", ""))
	if shop_id != "" and listed_shop != "" and listed_shop != shop_id:
		return {"ok": false, "reason": "wrong_shop", "expected_shop": listed_shop}

	var price: int = int(def.get("price", 0))
	if price <= 0:
		return {"ok": false, "reason": "not_for_sale"}
	if _gold < price:
		return {"ok": false, "reason": "insufficient_gold", "need_gold": price, "have_gold": _gold}

	_gold -= price
	if resolved_type == "equipment":
		_grant_owned_equipment(entry_id, 1)
		state_changed.emit("equipment")
	elif resolved_type == "gem":
		_owned_gems[entry_id] = int(_owned_gems.get(entry_id, 0)) + 1
		state_changed.emit("gems")
	else:
		add_item(entry_id, 1)

	state_changed.emit("economy")
	toast_requested.emit("购入 %s (-%dG)" % [String(def.get("name_zh", entry_id)), price], "shop")
	return {
		"ok": true,
		"shop_id": shop_id,
		"entry_id": entry_id,
		"entry_type": resolved_type,
		"price": price,
		"gold_left": _gold,
	}


func synthesize_recipe(recipe_id: String) -> Dictionary:
	var rec: Dictionary = {}
	for r: Dictionary in _alchemy_recipes_db:
		if String(r.get("id", "")) == recipe_id:
			rec = r
			break
	if rec.is_empty():
		return {"ok": false, "reason": "unknown_recipe"}

	var gold_cost: int = int(rec.get("gold_cost", rec.get("gold", 0)))
	if _gold < gold_cost:
		return {"ok": false, "reason": "insufficient_gold", "need_gold": gold_cost, "have_gold": _gold}

	var ingredients: Array[Dictionary] = _to_dict_array(rec.get("ingredients", []))
	for ing: Dictionary in ingredients:
		var mat_id: String = String(ing.get("item_id", ing.get("id", "")))
		var mat_qty: int = int(ing.get("qty", 1))
		if mat_id == "" or get_item_count(mat_id) < mat_qty:
			return {"ok": false, "reason": "insufficient_ingredients", "missing_item_id": mat_id}

	_gold -= gold_cost
	for ing: Dictionary in ingredients:
		var mat_id: String = String(ing.get("item_id", ing.get("id", "")))
		var mat_qty: int = int(ing.get("qty", 1))
		consume_item(mat_id, mat_qty)

	var out_type: String = String(rec.get("result_type", ""))
	var out_id: String = String(rec.get("result_id", rec.get("output_id", "")))
	var out_qty: int = maxi(1, int(rec.get("result_qty", rec.get("output_qty", 1))))
	if out_type == "":
		if _chime_gems_db.has(out_id):
			out_type = "gem"
		elif _equipment_db.has(out_id):
			out_type = "equipment"
		else:
			out_type = "item"

	if out_type == "gem" and _chime_gems_db.has(out_id):
		_owned_gems[out_id] = int(_owned_gems.get(out_id, 0)) + out_qty
		state_changed.emit("gems")
	elif out_type == "equipment" and _equipment_db.has(out_id):
		_grant_owned_equipment(out_id, out_qty)
		state_changed.emit("equipment")
	elif _items_db.has(out_id):
		add_item(out_id, out_qty)

	state_changed.emit("economy")
	toast_requested.emit("炼金合成：%s x%d" % [String(rec.get("name_zh", out_id)), out_qty], "alchemy")
	return {
		"ok": true,
		"recipe_id": recipe_id,
		"result_type": out_type,
		"result_id": out_id,
		"result_qty": out_qty,
		"gold_spent": gold_cost,
	}


func claim_chest_reward(chest_id: String, gold_amt: int, item_id: String = "", eq_id: String = "") -> Dictionary:
	if chest_id == "":
		return {"ok": false, "reason": "invalid_chest_id"}
	if bool(_opened_chests.get(chest_id, false)):
		return {"ok": false, "reason": "already_opened", "chest_id": chest_id}

	_opened_chests[chest_id] = true
	if gold_amt > 0:
		_gold += gold_amt
	if item_id != "":
		if _items_db.has(item_id):
			add_item(item_id, 1)
		elif _chime_gems_db.has(item_id):
			_owned_gems[item_id] = int(_owned_gems.get(item_id, 0)) + 1
			state_changed.emit("gems")
	if eq_id != "" and _equipment_db.has(eq_id):
		_grant_owned_equipment(eq_id, 1)
		state_changed.emit("equipment")

	state_changed.emit("economy")
	toast_requested.emit("开启宝箱获得 %dG！" % gold_amt, "chest")
	return {
		"ok": true,
		"chest_id": chest_id,
		"gold": gold_amt,
		"item_id": item_id,
		"eq_id": eq_id,
	}


# ============================================================================
# Crash-Safe Atomic Versioned Save / Load (`save-systems` Pattern 2 + 3)
# ============================================================================

func capture_state() -> Dictionary:
	var heroes_out: Dictionary = {}
	for hid: String in _hero_order:
		var hero: Dictionary = _heroes[hid] as Dictionary
		heroes_out[hid] = {
			"level": int(hero.get("level", 1)),
			"exp": int(hero.get("exp", 0)),
			"wp": int(hero.get("wp", 0)),
			"sp": int(hero.get("sp", 0)),
			"hp": int(hero.get("hp", 1)),
			"free_potential_pts": int(hero.get("free_potential_pts", 0)),
			"allocated_potential": (hero.get("allocated_potential", {}) as Dictionary).duplicate(true),
			"equipped": (hero.get("equipped", {}) as Dictionary).duplicate(true),
			"gems": _to_string_array(hero.get("gems", ["", ""])),
			"active_arts": _to_string_array(hero.get("active_arts", ["", "", "", ""])),
			"talent_art": String(hero.get("talent_art", "")),
			"unlocked_arts": _to_string_array(hero.get("unlocked_arts", [])),
			"art_levels": (hero.get("art_levels", {}) as Dictionary).duplicate(true),
			"unlocked_passives": _to_string_array(hero.get("unlocked_passives", [])),
		}

	var pouch_out: Array[Dictionary] = []
	for ps: Dictionary in _pouch_slots:
		pouch_out.append({
			"item_id": String(ps.get("item_id", "")),
			"remaining_sec": float(ps.get("remaining_sec", 0.0)),
			"duration_sec": float(ps.get("duration_sec", 0.0)),
		})

	return {
		"version": SAVE_VERSION,
		"gold": _gold,
		"bonus_exp_pool": _bonus_exp_pool,
		"active_squad": _active_squad.duplicate(),
		"leader_id": _leader_id,
		"heroes": heroes_out,
		"owned_equipment": _owned_equipment.duplicate(true),
		"owned_gems": _owned_gems.duplicate(true),
		"inventory": _inventory.duplicate(true),
		"pouch_slots": pouch_out,
		"quick_items": _quick_items.duplicate(),
		"opened_chests": _opened_chests.duplicate(true),
		"saved_at_unix": int(Time.get_unix_time_from_system()),
	}


func apply_state(data: Dictionary) -> bool:
	if data.is_empty():
		return false
	var ver: int = int(data.get("version", 0))
	if ver <= 0 or ver > SAVE_VERSION:
		return false
	if not (data.get("heroes", null) is Dictionary):
		return false

	# Reset first so any fields added later or missing in save get safe defaults
	reset_new_game()

	_gold = maxi(0, int(data.get("gold", _gold)))
	_bonus_exp_pool = maxi(0, int(data.get("bonus_exp_pool", 0)))

	# Restore owned equipment first so equipped items can cross-check cleanly
	_owned_equipment.clear()
	var saved_owned_eq: Dictionary = data.get("owned_equipment", {}) as Dictionary
	for eq_var: Variant in saved_owned_eq.keys():
		var eq_id: String = String(eq_var)
		if not _equipment_db.has(eq_id):
			continue
		var entry: Dictionary = saved_owned_eq[eq_var] as Dictionary
		var cnt: int = maxi(0, int(entry.get("count", 0)))
		var max_enh: int = int((_equipment_db[eq_id] as Dictionary).get("max_enhance", 5))
		var enh: int = clampi(int(entry.get("enhance_lv", 0)), 0, max_enh)
		if cnt > 0:
			_owned_equipment[eq_id] = {"count": cnt, "enhance_lv": enh}

	# Restore owned gems
	_owned_gems.clear()
	var saved_gems: Dictionary = data.get("owned_gems", {}) as Dictionary
	for g_var: Variant in saved_gems.keys():
		var gid: String = String(g_var)
		if _chime_gems_db.has(gid):
			var gcnt: int = maxi(0, int(saved_gems[g_var]))
			if gcnt > 0:
				_owned_gems[gid] = gcnt

	# Restore inventory
	_inventory.clear()
	var saved_inv: Dictionary = data.get("inventory", {}) as Dictionary
	for i_var: Variant in saved_inv.keys():
		var iid: String = String(i_var)
		if _items_db.has(iid):
			var icnt: int = maxi(0, int(saved_inv[i_var]))
			if icnt > 0:
				_inventory[iid] = icnt

	# Restore chests
	_opened_chests.clear()
	var saved_chests: Dictionary = data.get("opened_chests", {}) as Dictionary
	for c_var: Variant in saved_chests.keys():
		if bool(saved_chests[c_var]):
			_opened_chests[String(c_var)] = true

	# Restore pouch buffs
	var saved_pouch: Array[Dictionary] = _to_dict_array(data.get("pouch_slots", []))
	for idx: int in range(MAX_POUCH_SLOTS):
		if idx < saved_pouch.size():
			var sp_entry: Dictionary = saved_pouch[idx] as Dictionary
			var iid: String = String(sp_entry.get("item_id", ""))
			var rem: float = float(sp_entry.get("remaining_sec", 0.0))
			if iid != "" and rem > 0.0 and _items_db.has(iid):
				var idef: Dictionary = _items_db[iid] as Dictionary
				_pouch_slots[idx] = {
					"item_id": iid,
					"name_zh": String(idef.get("name_zh", iid)),
					"remaining_sec": rem,
					"duration_sec": maxf(rem, float(sp_entry.get("duration_sec", rem))),
					"mods": _to_dict_array(idef.get("pouch_mods", [])),
				}
				continue
		_pouch_slots[idx] = {"item_id": "", "name_zh": "", "remaining_sec": 0.0, "duration_sec": 0.0, "mods": []}

	# Restore quick items
	var saved_quick: Array[String] = _to_string_array(data.get("quick_items", []))
	for idx: int in range(MAX_QUICK_ITEMS):
		var qid: String = saved_quick[idx] if idx < saved_quick.size() else ""
		_quick_items[idx] = qid if (qid == "" or _items_db.has(qid)) else ""

	# Restore heroes
	var saved_heroes: Dictionary = data.get("heroes", {}) as Dictionary
	for hid: String in _hero_order:
		if not saved_heroes.has(hid):
			continue
		var sh: Dictionary = saved_heroes[hid] as Dictionary
		var hero: Dictionary = _heroes[hid] as Dictionary
		hero["level"] = clampi(int(sh.get("level", 1)), 1, _level_cap)
		hero["exp"] = maxi(0, int(sh.get("exp", 0)))
		hero["wp"] = maxi(0, int(sh.get("wp", 0)))
		hero["sp"] = maxi(0, int(sh.get("sp", 0)))
		hero["free_potential_pts"] = maxi(0, int(sh.get("free_potential_pts", 0)))

		var pot: Dictionary = {}
		var sh_pot: Dictionary = sh.get("allocated_potential", {}) as Dictionary
		for pstat: String in POTENTIAL_STATS:
			pot[pstat] = maxi(0, int(sh_pot.get(pstat, 0)))
		hero["allocated_potential"] = pot

		var eq_map: Dictionary = {}
		var sh_eq: Dictionary = sh.get("equipped", {}) as Dictionary
		for slot: String in _equip_slots:
			var eq_id: String = String(sh_eq.get(slot, ""))
			if eq_id != "" and _equipment_db.has(eq_id) and _owned_equipment.has(eq_id):
				eq_map[slot] = eq_id
			else:
				eq_map[slot] = ""
		hero["equipped"] = eq_map

		var gem_arr: Array[String] = ["", ""]
		var sh_gems: Array[String] = _to_string_array(sh.get("gems", []))
		for g_idx: int in range(mini(MAX_GEM_SLOTS, sh_gems.size())):
			var gid: String = sh_gems[g_idx]
			if gid != "" and _chime_gems_db.has(gid) and int(_owned_gems.get(gid, 0)) > 0:
				gem_arr[g_idx] = gid
		hero["gems"] = gem_arr

		var sh_arts: Array[String] = _to_string_array(sh.get("active_arts", []))
		var arts_arr: Array[String] = ["", "", "", ""]
		for a_idx: int in range(mini(MAX_ACTIVE_ARTS, sh_arts.size())):
			var aid: String = sh_arts[a_idx]
			if aid != "" and _arts_db.has(aid):
				arts_arr[a_idx] = aid
		hero["active_arts"] = arts_arr

		var talent_id: String = String(sh.get("talent_art", hero.get("talent_art", "")))
		if talent_id != "" and _arts_db.has(talent_id):
			hero["talent_art"] = talent_id

		var unlocked_arts: Array[String] = []
		for aid: String in _to_string_array(sh.get("unlocked_arts", [])):
			if _arts_db.has(aid) and not unlocked_arts.has(aid):
				unlocked_arts.append(aid)
		hero["unlocked_arts"] = unlocked_arts

		var art_lvs: Dictionary = {}
		var sh_art_lvs: Dictionary = sh.get("art_levels", {}) as Dictionary
		for a_var: Variant in sh_art_lvs.keys():
			var aid: String = String(a_var)
			if _arts_db.has(aid):
				art_lvs[aid] = clampi(int(sh_art_lvs[a_var]), 1, 5)
		hero["art_levels"] = art_lvs

		var unlocked_passives: Array[String] = []
		for nid: String in _to_string_array(sh.get("unlocked_passives", [])):
			if not _find_passive_node(hid, nid).is_empty() and not unlocked_passives.has(nid):
				unlocked_passives.append(nid)
		hero["unlocked_passives"] = unlocked_passives

		_rebuild_hero_modifiers(hid)
		var max_hp: int = _compute_stat_int(hid, "max_hp")
		hero["hp"] = clampi(int(sh.get("hp", max_hp)), 0, max_hp)

	# Restore active squad & leader
	var saved_squad: Array[String] = _to_string_array(data.get("active_squad", []))
	if saved_squad.size() == MAX_ACTIVE_SQUAD:
		set_active_squad(saved_squad)
	var saved_leader: String = String(data.get("leader_id", _leader_id))
	if _active_squad.has(saved_leader):
		_leader_id = saved_leader

	state_changed.emit("save")
	return true


func save_atomic(path: String = "user://windbell_r35_save_0.json") -> Error:
	var abs_path: String = _resolve_fs_path(path)
	var abs_tmp: String = abs_path + ".tmp"
	var abs_bak: String = abs_path + ".bak"
	var parent_dir: String = abs_path.get_base_dir()
	if parent_dir != "":
		DirAccess.make_dir_recursive_absolute(parent_dir)

	var state: Dictionary = capture_state()
	var payload: String = JSON.stringify(state, "\t")
	var f: FileAccess = FileAccess.open(abs_tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	if not f.store_string(payload):
		f.close()
		return ERR_FILE_CANT_WRITE
	f.close()

	if FileAccess.file_exists(abs_path):
		var bak_err: Error = DirAccess.rename_absolute(abs_path, abs_bak)
		if bak_err != OK:
			return bak_err
	return DirAccess.rename_absolute(abs_tmp, abs_path)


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
		if ver <= 0 or ver > SAVE_VERSION:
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


# ============================================================================
# Read-Only Database & State Accessors (for R35CombatEngine & UI)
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


func get_shop_catalog(shop_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for eq_id: String in _sorted_dict_keys(_equipment_db):
		var def: Dictionary = _equipment_db[eq_id] as Dictionary
		if String(def.get("shop_id", "")) == shop_id and int(def.get("price", 0)) > 0:
			var row: Dictionary = def.duplicate(true)
			row["entry_type"] = "equipment"
			out.append(row)
	for gem_id: String in _sorted_dict_keys(_chime_gems_db):
		var def: Dictionary = _chime_gems_db[gem_id] as Dictionary
		if String(def.get("shop_id", "")) == shop_id and int(def.get("price", 0)) > 0:
			var row: Dictionary = def.duplicate(true)
			row["entry_type"] = "gem"
			out.append(row)
	for iid: String in _sorted_dict_keys(_items_db):
		var def: Dictionary = _items_db[iid] as Dictionary
		if String(def.get("shop_id", "")) == shop_id and int(def.get("price", 0)) > 0:
			var row: Dictionary = def.duplicate(true)
			row["entry_type"] = "item"
			out.append(row)
	return out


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
