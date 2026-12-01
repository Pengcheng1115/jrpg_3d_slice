extends R35RPGState
class_name R37RPGState

## Round 37 Windchime Emerald Valley & Cloudcliff Highlands RPG State.
## - Automatically loads `res://data/round37/r37_rpg_database.json` (complete R35 superset
##   + mon_boar, mon_wind_hawk, mon_cliff_golem, 4 epic Highland gear pieces, 2 Windbell
##   crystals, 8 chest items & Zones 6..9 `chest_rewards` entries).
## - `R36CombatEngine` reads `get_database()` / `get_enemy_def()` directly from this node.

const R37_DB_PATH: String = "res://data/round37/r37_rpg_database.json"

var _chest_rewards_db: Dictionary = {}


func setup(db_path: String = R37_DB_PATH) -> bool:
	var target_path: String = db_path
	if target_path.is_empty() or target_path == DEFAULT_DB_PATH:
		if FileAccess.file_exists(R37_DB_PATH) or FileAccess.file_exists(ProjectSettings.globalize_path(R37_DB_PATH)):
			target_path = R37_DB_PATH

	var ok: bool = super.setup(target_path)
	if ok:
		var raw_chests: Variant = _db.get("chest_rewards", {})
		_chest_rewards_db = (raw_chests as Dictionary).duplicate(true) if (raw_chests is Dictionary) else {}
	else:
		_chest_rewards_db.clear()
	return ok


func get_chest_reward_def(chest_id: String) -> Dictionary:
	return (_chest_rewards_db.get(chest_id, {}) as Dictionary).duplicate(true)


func get_all_chest_rewards() -> Dictionary:
	return _chest_rewards_db.duplicate(true)


func claim_chest_reward(chest_id: String, gold_amt: int, item_id: String = "", eq_id: String = "") -> Dictionary:
	var cdef: Dictionary = _chest_rewards_db.get(chest_id, {}) as Dictionary
	var eff_gold: int = gold_amt if gold_amt > 0 else int(cdef.get("gold", 0))
	var eff_item: String = item_id if not item_id.is_empty() else str(cdef.get("item_id", ""))
	var eff_eq: String = eq_id if not eq_id.is_empty() else str(cdef.get("eq_id", ""))
	var gem_bonus: String = str(cdef.get("gem_id", ""))

	var res: Dictionary = super.claim_chest_reward(chest_id, eff_gold, eff_item, eff_eq)
	if bool(res.get("ok", false)) and not gem_bonus.is_empty() and gem_bonus != eff_item:
		if _chime_gems_db.has(gem_bonus):
			_owned_gems[gem_bonus] = int(_owned_gems.get(gem_bonus, 0)) + 1
			state_changed.emit("gems")
			res["gem_id"] = gem_bonus
	return res
