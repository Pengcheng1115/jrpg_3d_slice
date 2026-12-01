extends R38RPGState
class_name R39RPGState

## Round 39 World Roads & Complete RPG Systems State Engine.
## - Loads `res://data/round39/r39_rpg_database.json` (63 items, 65 equips, 18 gems,
##   16 alchemy recipes, 36/36 chest_rewards, 11 quests: 1 main + 10 side).
## - Implements full bidirectional shop economy (`get_sell_price`,
##   `get_sellable_entries`, `sell_entry`, `sell_all_surplus_loot`,
##   `extra_shop_ids` cross-listing for `caravan_trader` & `south_bay_stall`).
## - Implements persistent Quest State Machine with Main + Side quests, live
##   tracking, NPC quest badges, gather stats, and v1/v2 atomic save/load.

signal quest_updated(quest_id: String, new_status: String)
signal tracked_quest_changed(snapshot: Dictionary)

const R39_DB_PATH: String = "res://data/round39/r39_rpg_database.json"
const R39_SAVE_VERSION: int = 2

const SURPLUS_MATERIAL_KEEP_QTY: int = 3

var _quests_db: Dictionary = {}
var _quest_order: Array[String] = []
var _quest_states: Dictionary = {} # quest_id -> "available"|"active"|"ready"|"completed"
var _quest_progress: Dictionary = {} # quest_id -> { obj_id: int }
var _tracked_quest_id: String = ""
var _gather_stats: Dictionary = {"total": 0, "items_total": 0, "by_kind": {}, "by_item": {}}
var _visited_world_gates: Array[String] = []


# ============================================================================
# Lifecycle & Database Loading
# ============================================================================

func setup(db_path: String = R39_DB_PATH) -> bool:
	var target_path: String = db_path
	if target_path.is_empty() or target_path == DEFAULT_DB_PATH or target_path == R37_DB_PATH or target_path == R38_DB_PATH:
		if FileAccess.file_exists(R39_DB_PATH) or FileAccess.file_exists(ProjectSettings.globalize_path(R39_DB_PATH)):
			target_path = R39_DB_PATH

	var ok: bool = super.setup(target_path)
	if ok:
		_load_r39_tables()
		_init_quest_state_for_new_game()
	else:
		_quests_db.clear()
		_quest_order.clear()
	return ok


func _load_r39_tables() -> void:
	var raw_chests: Variant = _db.get("chest_rewards", {})
	_chest_rewards_db = (raw_chests as Dictionary).duplicate(true) if (raw_chests is Dictionary) else {}

	var raw_quests: Variant = _db.get("quests", {})
	_quests_db = (raw_quests as Dictionary).duplicate(true) if (raw_quests is Dictionary) else {}
	_quest_order.clear()
	if _quests_db.has("q_main_windbell_journey"):
		_quest_order.append("q_main_windbell_journey")
	var side_keys: Array[String] = []
	for q_var: Variant in _quests_db.keys():
		var qid: String = str(q_var)
		if qid == "q_main_windbell_journey":
			continue
		var qdef: Dictionary = _quests_db[qid] as Dictionary
		if String(qdef.get("quest_type", "side")) == "main":
			_quest_order.append(qid)
		else:
			side_keys.append(qid)
	side_keys.sort()
	for skid: String in side_keys:
		_quest_order.append(skid)


func reset_new_game() -> void:
	super.reset_new_game()
	_init_quest_state_for_new_game()


func _init_quest_state_for_new_game() -> void:
	_quest_states.clear()
	_quest_progress.clear()
	_tracked_quest_id = ""
	_gather_stats = {"total": 0, "items_total": 0, "by_kind": {}, "by_item": {}}
	_visited_world_gates.clear()

	if _quests_db.is_empty():
		return

	for qid: String in _quest_order:
		var qdef: Dictionary = _quests_db[qid] as Dictionary
		if bool(qdef.get("auto_accept", false)):
			_quest_states[qid] = "active"
			_quest_progress[qid] = _make_blank_progress(qdef)
			if _tracked_quest_id.is_empty():
				_tracked_quest_id = qid
		else:
			_quest_states[qid] = "available"

	if _tracked_quest_id.is_empty() and _quests_db.has("q_main_windbell_journey"):
		var main_def: Dictionary = _quests_db["q_main_windbell_journey"] as Dictionary
		_quest_states["q_main_windbell_journey"] = "active"
		_quest_progress["q_main_windbell_journey"] = _make_blank_progress(main_def)
		_tracked_quest_id = "q_main_windbell_journey"

	state_changed.emit("quests")
	tracked_quest_changed.emit(get_tracked_quest_snapshot())


# ============================================================================
# Bidirectional Shop Economy, Quickbar & Alchemy Overrides
# ============================================================================

func _is_entry_listed_in_shop(def_dict: Dictionary, shop_id: String) -> bool:
	if shop_id.is_empty():
		return true
	if String(def_dict.get("shop_id", "")) == shop_id:
		return true
	var extra_v: Variant = def_dict.get("extra_shop_ids", [])
	if extra_v is Array:
		for s_v: Variant in (extra_v as Array):
			if str(s_v) == shop_id:
				return true
	return false


func get_shop_catalog(shop_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for eq_id: String in _sorted_dict_keys(_equipment_db):
		var def: Dictionary = _equipment_db[eq_id] as Dictionary
		if _is_entry_listed_in_shop(def, shop_id) and int(def.get("price", 0)) > 0:
			var row: Dictionary = def.duplicate(true)
			row["entry_type"] = "equipment"
			out.append(row)
	for gem_id: String in _sorted_dict_keys(_chime_gems_db):
		var def: Dictionary = _chime_gems_db[gem_id] as Dictionary
		if _is_entry_listed_in_shop(def, shop_id) and int(def.get("price", 0)) > 0:
			var row: Dictionary = def.duplicate(true)
			row["entry_type"] = "gem"
			out.append(row)
	for iid: String in _sorted_dict_keys(_items_db):
		var def: Dictionary = _items_db[iid] as Dictionary
		if _is_entry_listed_in_shop(def, shop_id) and int(def.get("price", 0)) > 0:
			var row: Dictionary = def.duplicate(true)
			row["entry_type"] = "item"
			out.append(row)
	return out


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
		if _is_entry_listed_in_shop(def, shop_id):
			var res: Dictionary = super.buy_from_shop("", entry_id, resolved_type)
			if bool(res.get("ok", false)):
				res["shop_id"] = shop_id
			return res
		return {"ok": false, "reason": "wrong_shop", "expected_shop": listed_shop}

	return super.buy_from_shop(shop_id, entry_id, resolved_type)


func get_sell_price(entry_type: String, entry_id: String) -> int:
	var resolved: String = _resolve_entry_type(entry_type, entry_id)
	var def: Dictionary = _get_entry_def_by_type(resolved, entry_id)
	if def.is_empty():
		return 0
	if resolved == "item" and String(def.get("category", "")) == "key":
		return 0
	if def.has("sell_price"):
		var sp: int = int(def.get("sell_price", 0))
		if sp >= 0:
			return sp
	var price: int = int(def.get("price", 0))
	return maxi(1, roundi(float(price) * 0.5)) if price > 0 else 0


func get_sellable_entries(filter_cat: String = "all") -> Array[Dictionary]:
	var fcat: String = filter_cat.strip_edges().to_lower()
	if fcat.is_empty():
		fcat = "all"
	var out: Array[Dictionary] = []

	# 1. Equipment
	if fcat == "all" or fcat == "equipment":
		for eq_id: String in _sorted_dict_keys(_owned_equipment):
			if not _equipment_db.has(eq_id):
				continue
			var own_entry: Dictionary = _owned_equipment[eq_id] as Dictionary
			var owned_cnt: int = int(own_entry.get("count", 0))
			if owned_cnt <= 0:
				continue
			var locked_cnt: int = _count_equipped_copies(eq_id, "", "")
			var sellable_qty: int = maxi(0, owned_cnt - locked_cnt)
			var sell_price: int = get_sell_price("equipment", eq_id)
			if sellable_qty <= 0 or sell_price <= 0:
				continue
			var edef: Dictionary = _equipment_db[eq_id] as Dictionary
			out.append({
				"entry_type": "equipment",
				"id": eq_id,
				"entry_id": eq_id,
				"name_zh": String(edef.get("name_zh", eq_id)),
				"rarity": String(edef.get("rarity", "common")),
				"category": "equipment",
				"slot": String(edef.get("slot", "")),
				"icon_key": String(edef.get("icon_key", "")),
				"color_hex": "",
				"desc_zh": String(edef.get("desc_zh", "")),
				"source_zh": String(edef.get("source_zh", "")),
				"owned_qty": owned_cnt,
				"locked_qty": locked_cnt,
				"sellable_qty": sellable_qty,
				"sell_price": sell_price,
				"price": int(edef.get("price", 0)),
				"enhance_lv": int(own_entry.get("enhance_lv", 0)),
				"def": edef.duplicate(true),
			})

	# 2. Chime Gems
	if fcat == "all" or fcat == "gem":
		for gid: String in _sorted_dict_keys(_owned_gems):
			if not _chime_gems_db.has(gid):
				continue
			var owned_cnt: int = int(_owned_gems.get(gid, 0))
			if owned_cnt <= 0:
				continue
			var locked_cnt: int = _count_socketed_gems(gid, "", -1)
			var sellable_qty: int = maxi(0, owned_cnt - locked_cnt)
			var sell_price: int = get_sell_price("gem", gid)
			if sellable_qty <= 0 or sell_price <= 0:
				continue
			var gdef: Dictionary = _chime_gems_db[gid] as Dictionary
			out.append({
				"entry_type": "gem",
				"id": gid,
				"entry_id": gid,
				"name_zh": String(gdef.get("name_zh", gid)),
				"rarity": String(gdef.get("rarity", "common")),
				"category": "gem",
				"slot": "",
				"icon_key": String(gdef.get("icon_key", "")),
				"color_hex": String(gdef.get("color_hex", "")),
				"desc_zh": String(gdef.get("desc_zh", "")),
				"source_zh": String(gdef.get("source_zh", "")),
				"owned_qty": owned_cnt,
				"locked_qty": locked_cnt,
				"sellable_qty": sellable_qty,
				"sell_price": sell_price,
				"price": int(gdef.get("price", 0)),
				"enhance_lv": 0,
				"def": gdef.duplicate(true),
			})

	# 3. Inventory Items (consumable / tactical / pouch / material; strictly excludes key items)
	if fcat in ["all", "item", "material", "consumable", "tactical", "pouch"]:
		for iid: String in _sorted_dict_keys(_inventory):
			if not _items_db.has(iid):
				continue
			var owned_cnt: int = int(_inventory.get(iid, 0))
			if owned_cnt <= 0:
				continue
			var idef: Dictionary = _items_db[iid] as Dictionary
			var icat: String = String(idef.get("category", ""))
			if icat == "key":
				continue
			if fcat == "material" and icat != "material":
				continue
			elif fcat == "item" and icat == "material":
				continue
			elif fcat in ["consumable", "tactical", "pouch"] and icat != fcat:
				continue
			var sell_price: int = get_sell_price("item", iid)
			if sell_price <= 0:
				continue
			out.append({
				"entry_type": "item",
				"id": iid,
				"entry_id": iid,
				"name_zh": String(idef.get("name_zh", iid)),
				"rarity": String(idef.get("rarity", "common")),
				"category": icat,
				"slot": "",
				"icon_key": String(idef.get("icon_key", "")),
				"color_hex": "",
				"desc_zh": String(idef.get("desc_zh", "")),
				"source_zh": String(idef.get("source_zh", "")),
				"owned_qty": owned_cnt,
				"locked_qty": 0,
				"sellable_qty": owned_cnt,
				"sell_price": sell_price,
				"price": int(idef.get("price", 0)),
				"enhance_lv": 0,
				"def": idef.duplicate(true),
			})

	return out


func add_bonus_exp(amount: int) -> int:
	if amount <= 0:
		return _bonus_exp_pool
	_bonus_exp_pool += amount
	state_changed.emit("economy")
	return _bonus_exp_pool


func sell_entry(entry_type: String, entry_id: String, qty: int = 1) -> Dictionary:
	return _sell_entry_internal(entry_type, entry_id, qty, true)


func _sell_entry_internal(entry_type: String, entry_id: String, qty: int, emit_feedback: bool) -> Dictionary:
	if qty <= 0:
		return {"ok": false, "reason": "invalid_qty"}
	var resolved: String = _resolve_entry_type(entry_type, entry_id)
	var def: Dictionary = _get_entry_def_by_type(resolved, entry_id)
	if def.is_empty():
		return {"ok": false, "reason": "unknown_entry"}

	var unit_price: int = get_sell_price(resolved, entry_id)
	var name_zh: String = String(def.get("name_zh", entry_id))

	match resolved:
		"equipment":
			var own_entry: Dictionary = _owned_equipment.get(entry_id, {}) as Dictionary
			var owned_cnt: int = int(own_entry.get("count", 0))
			if owned_cnt <= 0:
				return {"ok": false, "reason": "not_owned"}
			var locked_cnt: int = _count_equipped_copies(entry_id, "", "")
			var sellable: int = maxi(0, owned_cnt - locked_cnt)
			if sellable < qty:
				return {
					"ok": false,
					"reason": "all_copies_equipped" if sellable == 0 else "insufficient_sellable_qty",
					"sellable_qty": sellable,
				}
			if unit_price <= 0:
				return {"ok": false, "reason": "not_sellable"}
			var rem_eq: int = owned_cnt - qty
			if rem_eq <= 0:
				_owned_equipment.erase(entry_id)
			else:
				own_entry["count"] = rem_eq
				_owned_equipment[entry_id] = own_entry
			var gold_earned: int = unit_price * qty
			_gold += gold_earned
			if emit_feedback:
				state_changed.emit("equipment")
				state_changed.emit("economy")
				toast_requested.emit("售出 %s ×%d (+%dG)" % [name_zh, qty, gold_earned], "shop")
			return {
				"ok": true,
				"entry_type": "equipment",
				"entry_id": entry_id,
				"name_zh": name_zh,
				"qty": qty,
				"unit_price": unit_price,
				"gold_earned": gold_earned,
				"gold_left": _gold,
			}

		"gem":
			var owned_cnt: int = int(_owned_gems.get(entry_id, 0))
			if owned_cnt <= 0:
				return {"ok": false, "reason": "not_owned"}
			var locked_cnt: int = _count_socketed_gems(entry_id, "", -1)
			var sellable: int = maxi(0, owned_cnt - locked_cnt)
			if sellable < qty:
				return {
					"ok": false,
					"reason": "all_copies_socketed" if sellable == 0 else "insufficient_sellable_qty",
					"sellable_qty": sellable,
				}
			if unit_price <= 0:
				return {"ok": false, "reason": "not_sellable"}
			var rem_gem: int = owned_cnt - qty
			if rem_gem <= 0:
				_owned_gems.erase(entry_id)
			else:
				_owned_gems[entry_id] = rem_gem
			var gold_earned: int = unit_price * qty
			_gold += gold_earned
			if emit_feedback:
				state_changed.emit("gems")
				state_changed.emit("economy")
				toast_requested.emit("售出 %s ×%d (+%dG)" % [name_zh, qty, gold_earned], "shop")
			return {
				"ok": true,
				"entry_type": "gem",
				"entry_id": entry_id,
				"name_zh": name_zh,
				"qty": qty,
				"unit_price": unit_price,
				"gold_earned": gold_earned,
				"gold_left": _gold,
			}

		"item":
			if String(def.get("category", "")) == "key":
				return {"ok": false, "reason": "cannot_sell_key_item"}
			var owned_cnt: int = get_item_count(entry_id)
			if owned_cnt < qty:
				return {
					"ok": false,
					"reason": "not_owned" if owned_cnt <= 0 else "insufficient_sellable_qty",
					"sellable_qty": owned_cnt,
				}
			if unit_price <= 0:
				return {"ok": false, "reason": "not_sellable"}
			if not consume_item(entry_id, qty):
				return {"ok": false, "reason": "consume_failed"}
			var gold_earned: int = unit_price * qty
			_gold += gold_earned
			if emit_feedback:
				state_changed.emit("economy")
				toast_requested.emit("售出 %s ×%d (+%dG)" % [name_zh, qty, gold_earned], "shop")
			return {
				"ok": true,
				"entry_type": "item",
				"entry_id": entry_id,
				"name_zh": name_zh,
				"qty": qty,
				"unit_price": unit_price,
				"gold_earned": gold_earned,
				"gold_left": _gold,
			}

		_:
			return {"ok": false, "reason": "invalid_entry_type"}


func sell_all_surplus_loot() -> Dictionary:
	var sold_count: int = 0
	var gold_earned: int = 0
	var sold_entries: Array[Dictionary] = []
	var touched_eq: bool = false
	var touched_gems: bool = false

	# 1. Extra unequipped common/uncommon duplicate equipment (keep >= 1 copy)
	for eq_id: String in _sorted_dict_keys(_owned_equipment):
		if not _equipment_db.has(eq_id):
			continue
		var edef: Dictionary = _equipment_db[eq_id] as Dictionary
		var rar: String = String(edef.get("rarity", "common"))
		if rar != "common" and rar != "uncommon":
			continue
		var own_entry: Dictionary = _owned_equipment[eq_id] as Dictionary
		var owned_cnt: int = int(own_entry.get("count", 0))
		var locked_cnt: int = _count_equipped_copies(eq_id, "", "")
		var keep_cnt: int = maxi(1, locked_cnt)
		var surplus: int = owned_cnt - keep_cnt
		if surplus > 0:
			var sres: Dictionary = _sell_entry_internal("equipment", eq_id, surplus, false)
			if bool(sres.get("ok", false)):
				sold_count += surplus
				gold_earned += int(sres.get("gold_earned", 0))
				sold_entries.append(sres)
				touched_eq = true

	# 2. Extra unsocketed common/uncommon duplicate gems (keep >= 1 copy)
	for gid: String in _sorted_dict_keys(_owned_gems):
		if not _chime_gems_db.has(gid):
			continue
		var gdef: Dictionary = _chime_gems_db[gid] as Dictionary
		var rar: String = String(gdef.get("rarity", "common"))
		if rar != "common" and rar != "uncommon":
			continue
		var owned_cnt: int = int(_owned_gems.get(gid, 0))
		var locked_cnt: int = _count_socketed_gems(gid, "", -1)
		var keep_cnt: int = maxi(1, locked_cnt)
		var surplus: int = owned_cnt - keep_cnt
		if surplus > 0:
			var sres: Dictionary = _sell_entry_internal("gem", gid, surplus, false)
			if bool(sres.get("ok", false)):
				sold_count += surplus
				gold_earned += int(sres.get("gold_earned", 0))
				sold_entries.append(sres)
				touched_gems = true

	# 3. Surplus common/uncommon materials beyond safe crafting reserve
	for iid: String in _sorted_dict_keys(_inventory):
		if not _items_db.has(iid):
			continue
		var idef: Dictionary = _items_db[iid] as Dictionary
		if String(idef.get("category", "")) != "material":
			continue
		var rar: String = String(idef.get("rarity", "common"))
		if rar != "common" and rar != "uncommon":
			continue
		var owned_cnt: int = int(_inventory.get(iid, 0))
		var surplus: int = owned_cnt - SURPLUS_MATERIAL_KEEP_QTY
		if surplus > 0:
			var sres: Dictionary = _sell_entry_internal("item", iid, surplus, false)
			if bool(sres.get("ok", false)):
				sold_count += surplus
				gold_earned += int(sres.get("gold_earned", 0))
				sold_entries.append(sres)

	if touched_eq:
		state_changed.emit("equipment")
	if touched_gems:
		state_changed.emit("gems")
	if sold_count > 0:
		state_changed.emit("economy")
		toast_requested.emit("一键清仓 %d 件多余杂物 (+%dG)" % [sold_count, gold_earned], "shop")
	return {
		"ok": true,
		"sold_count": sold_count,
		"gold_earned": gold_earned,
		"sold_entries": sold_entries,
		"gold_left": _gold,
	}


func set_quick_item_slot(slot_idx: int, item_id: String) -> bool:
	return set_quick_item(slot_idx, item_id)


func get_all_recipes() -> Array[Dictionary]:
	return get_alchemy_recipes()


func synthesize_recipe(recipe_id: String) -> Dictionary:
	var res: Dictionary = super.synthesize_recipe(recipe_id)
	if bool(res.get("ok", false)):
		notify_quest_event("craft_any", recipe_id, 1)
	return res


func craft_alchemy_recipe(recipe_id: String) -> Dictionary:
	return synthesize_recipe(recipe_id)


func claim_chest_reward(chest_id: String, gold_amt: int, item_id: String = "", eq_id: String = "") -> Dictionary:
	var cdef: Dictionary = _chest_rewards_db.get(chest_id, {}) as Dictionary
	var res: Dictionary = super.claim_chest_reward(chest_id, gold_amt, item_id, eq_id)
	if bool(res.get("ok", false)):
		var gem_bonus: String = str(cdef.get("gem_id", ""))
		if not gem_bonus.is_empty() and _chime_gems_db.has(gem_bonus) and not res.has("gem_id"):
			res["gem_id"] = gem_bonus
		notify_quest_event("open_chests", chest_id, 1)
	return res


# ============================================================================
# Persistent Quest State Machine & Gather Stats
# ============================================================================

func get_quest_def(qid: String) -> Dictionary:
	return (_quests_db.get(qid, {}) as Dictionary).duplicate(true)


func get_quest_status(qid: String) -> String:
	if not _quests_db.has(qid):
		return ""
	return String(_quest_states.get(qid, "available"))


func get_quest_progress(qid: String) -> Dictionary:
	if not _quests_db.has(qid):
		return {}
	var qdef: Dictionary = _quests_db[qid] as Dictionary
	var st: String = String(_quest_states.get(qid, "available"))
	var prog_map: Dictionary = _quest_progress.get(qid, {}) as Dictionary
	var raw_objs: Array[Dictionary] = _to_dict_array(qdef.get("objectives", []))
	var objs_out: Array[Dictionary] = []
	var done_cnt: int = 0
	var first_pending_wp: Array = []
	var first_pending_wp_lbl: String = ""
	var first_pending_label: String = ""
	var first_pending_cur: int = 0
	var first_pending_tgt: int = 1

	for obj: Dictionary in raw_objs:
		var oid: String = String(obj.get("id", ""))
		var okind: String = String(obj.get("kind", ""))
		var tgt: int = maxi(1, int(obj.get("target_count", 1)))
		var cur: int = 0
		if st == "completed":
			cur = tgt
		elif st == "active" or st == "ready":
			cur = clampi(int(prog_map.get(oid, 0)), 0, tgt)
			if okind == "open_chests":
				cur = maxi(cur, mini(tgt, _opened_chests.size()))
		var is_done: bool = (cur >= tgt) or (st == "completed") or (st == "ready")
		if is_done:
			done_cnt += 1
		var wp_raw: Variant = obj.get("waypoint_xz", [])
		var wp_arr: Array = (wp_raw as Array).duplicate() if (wp_raw is Array) else []
		var wp_lbl: String = String(obj.get("waypoint_label_zh", ""))
		var lbl_zh: String = String(obj.get("label_zh", oid))
		if not is_done and first_pending_label.is_empty():
			first_pending_label = lbl_zh
			first_pending_cur = cur
			first_pending_tgt = tgt
			first_pending_wp = wp_arr
			first_pending_wp_lbl = wp_lbl
		objs_out.append({
			"id": oid,
			"kind": okind,
			"target_id": String(obj.get("target_id", "")),
			"cur": cur,
			"target": tgt,
			"done": is_done,
			"label_zh": lbl_zh,
			"waypoint_xz": wp_arr,
			"waypoint_label_zh": wp_lbl,
		})

	var turnin_wp_raw: Variant = qdef.get("turnin_waypoint_xz", [])
	var turnin_wp: Array = (turnin_wp_raw as Array).duplicate() if (turnin_wp_raw is Array) else []
	var turnin_name: String = String(qdef.get("turnin_name_zh", qdef.get("turnin_npc_id", "")))
	var giver_name: String = String(qdef.get("giver_name_zh", qdef.get("giver_npc_id", "")))

	var active_wp: Array = turnin_wp
	var active_wp_lbl: String = turnin_name
	var prog_label: String = ""
	match st:
		"ready":
			prog_label = "已达成 · 向%s交付" % turnin_name
			active_wp = turnin_wp
			active_wp_lbl = turnin_name
		"completed":
			prog_label = "已完成"
			active_wp = []
			active_wp_lbl = ""
		"available":
			prog_label = "可向 %s 接取" % giver_name
			active_wp = turnin_wp
			active_wp_lbl = giver_name
		_:
			if not first_pending_label.is_empty():
				prog_label = "%s %d/%d" % [first_pending_label, first_pending_cur, first_pending_tgt]
				active_wp = first_pending_wp if not first_pending_wp.is_empty() else turnin_wp
				active_wp_lbl = first_pending_wp_lbl if not first_pending_wp_lbl.is_empty() else turnin_name
			else:
				prog_label = "进行中 %d/%d" % [done_cnt, maxi(1, objs_out.size())]

	return {
		"quest_id": qid,
		"id": qid,
		"title_zh": String(qdef.get("title_zh", qid)),
		"quest_type": String(qdef.get("quest_type", "side")),
		"status": st,
		"is_tracked": (_tracked_quest_id == qid),
		"desc_zh": String(qdef.get("desc_zh", "")),
		"location_zh": String(qdef.get("location_zh", "")),
		"giver_npc_id": String(qdef.get("giver_npc_id", "")),
		"giver_name_zh": giver_name,
		"turnin_npc_id": String(qdef.get("turnin_npc_id", "")),
		"turnin_name_zh": turnin_name,
		"turnin_waypoint_xz": turnin_wp,
		"objectives": objs_out,
		"completed_objectives": done_cnt,
		"total_objectives": objs_out.size(),
		"progress_label": prog_label,
		"waypoint_xz": active_wp,
		"waypoint_label_zh": active_wp_lbl,
		"rewards": (qdef.get("rewards", {}) as Dictionary).duplicate(true),
	}


func get_all_quests_grouped() -> Dictionary:
	var ready_arr: Array[Dictionary] = []
	var active_arr: Array[Dictionary] = []
	var avail_arr: Array[Dictionary] = []
	var comp_arr: Array[Dictionary] = []

	for qid: String in _quest_order:
		var snap: Dictionary = get_quest_progress(qid)
		match String(snap.get("status", "available")):
			"ready":
				ready_arr.append(snap)
			"active":
				active_arr.append(snap)
			"completed":
				comp_arr.append(snap)
			_:
				avail_arr.append(snap)

	return {
		"ready": ready_arr,
		"active": active_arr,
		"available": avail_arr,
		"completed": comp_arr,
	}


func accept_quest(qid: String) -> Dictionary:
	if not _quests_db.has(qid):
		return {"ok": false, "reason": "unknown_quest", "quest_id": qid}
	var cur_st: String = get_quest_status(qid)
	if cur_st == "active" or cur_st == "ready":
		return {"ok": false, "reason": "already_active", "quest_id": qid, "status": cur_st}
	if cur_st == "completed":
		return {"ok": false, "reason": "already_completed", "quest_id": qid, "status": cur_st}

	var qdef: Dictionary = _quests_db[qid] as Dictionary
	var prog: Dictionary = _make_blank_progress(qdef)
	# Sync permanently opened chests for open_chests objectives
	for obj: Dictionary in _to_dict_array(qdef.get("objectives", [])):
		if String(obj.get("kind", "")) == "open_chests":
			var oid: String = String(obj.get("id", ""))
			var tgt: int = maxi(1, int(obj.get("target_count", 1)))
			prog[oid] = mini(tgt, _opened_chests.size())

	_quest_states[qid] = "active"
	_quest_progress[qid] = prog
	_evaluate_quest_readiness(qid)

	var final_st: String = String(_quest_states[qid])
	if _tracked_quest_id.is_empty() or get_quest_status(_tracked_quest_id) == "completed":
		_tracked_quest_id = qid

	var title_zh: String = String(qdef.get("title_zh", qid))
	quest_updated.emit(qid, final_st)
	state_changed.emit("quests")
	if _tracked_quest_id == qid:
		tracked_quest_changed.emit(get_tracked_quest_snapshot())
	toast_requested.emit("接取任务：%s" % title_zh, "quest")

	return {
		"ok": true,
		"quest_id": qid,
		"status": final_st,
		"title_zh": title_zh,
		"progress": get_quest_progress(qid),
	}


func turnin_quest(qid: String) -> Dictionary:
	if not _quests_db.has(qid):
		return {"ok": false, "reason": "unknown_quest", "quest_id": qid}
	if String(_quest_states.get(qid, "")) == "active":
		_evaluate_quest_readiness(qid)

	var cur_st: String = get_quest_status(qid)
	if cur_st != "ready":
		var reason: String = "not_ready" if cur_st == "active" else ("already_completed" if cur_st == "completed" else "not_accepted")
		return {"ok": false, "reason": reason, "quest_id": qid, "status": cur_st}

	var qdef: Dictionary = _quests_db[qid] as Dictionary
	var rew: Dictionary = qdef.get("rewards", {}) as Dictionary
	var r_gold: int = maxi(0, int(rew.get("gold", 0)))
	var r_bexp: int = maxi(0, int(rew.get("bonus_exp", 0)))
	var granted_items: Array[Dictionary] = []
	var granted_equips: Array[String] = []
	var granted_gems: Array[String] = []

	if r_gold > 0:
		_gold += r_gold
	if r_bexp > 0:
		_bonus_exp_pool += r_bexp

	for ri: Dictionary in _to_dict_array(rew.get("items", [])):
		var iid: String = String(ri.get("item_id", ""))
		var iqty: int = maxi(1, int(ri.get("qty", 1)))
		if iid != "" and _items_db.has(iid):
			add_item(iid, iqty)
			granted_items.append({"item_id": iid, "qty": iqty})

	for eq_v: Variant in (rew.get("equips", []) as Array):
		var eq_id: String = str(eq_v)
		if eq_id != "" and _equipment_db.has(eq_id):
			_grant_owned_equipment(eq_id, 1)
			granted_equips.append(eq_id)
	if not granted_equips.is_empty():
		state_changed.emit("equipment")

	for gem_v: Variant in (rew.get("gems", []) as Array):
		var gid: String = str(gem_v)
		if gid != "" and _chime_gems_db.has(gid):
			_owned_gems[gid] = int(_owned_gems.get(gid, 0)) + 1
			granted_gems.append(gid)
	if not granted_gems.is_empty():
		state_changed.emit("gems")

	_quest_states[qid] = "completed"
	if _tracked_quest_id == qid:
		_tracked_quest_id = _pick_next_tracked_quest(qid)

	var title_zh: String = String(qdef.get("title_zh", qid))
	state_changed.emit("economy")
	quest_updated.emit(qid, "completed")
	state_changed.emit("quests")
	tracked_quest_changed.emit(get_tracked_quest_snapshot())
	toast_requested.emit("完成任务【%s】！获得 %dG" % [title_zh, r_gold], "quest")

	return {
		"ok": true,
		"quest_id": qid,
		"status": "completed",
		"title_zh": title_zh,
		"gold": r_gold,
		"bonus_exp": r_bexp,
		"items": granted_items,
		"equips": granted_equips,
		"gems": granted_gems,
		"next_tracked_quest_id": _tracked_quest_id,
	}


func set_tracked_quest(qid: String) -> bool:
	if qid != "":
		if not _quests_db.has(qid) or get_quest_status(qid) == "completed":
			return false
	if _tracked_quest_id == qid:
		return true
	_tracked_quest_id = qid
	state_changed.emit("quests")
	tracked_quest_changed.emit(get_tracked_quest_snapshot())
	return true


func get_tracked_quest_id() -> String:
	return _tracked_quest_id


func get_tracked_quest_snapshot() -> Dictionary:
	if _tracked_quest_id.is_empty() or not _quests_db.has(_tracked_quest_id):
		return {
			"has_quest": false,
			"quest_id": "",
			"id": "",
			"title_zh": "自由探索晨风世界",
			"quest_type": "",
			"status": "none",
			"progress_label": "探索三境通世大路与南湾群岛",
			"waypoint_xz": [],
			"waypoint_label_zh": "",
			"objectives": [],
			"completed_objectives": 0,
			"total_objectives": 0,
			"turnin_npc_id": "",
			"turnin_name_zh": "",
		}
	var snap: Dictionary = get_quest_progress(_tracked_quest_id)
	snap["has_quest"] = true
	return snap


func notify_quest_event(event_kind: String, key: String = "", amount: int = 1) -> Array[String]:
	var newly_ready: Array[String] = []
	if amount <= 0 or event_kind.is_empty():
		return newly_ready

	if event_kind == "visit_world_gate" and not key.is_empty() and not _visited_world_gates.has(key):
		_visited_world_gates.append(key)

	var any_changed: bool = false
	var tracked_changed: bool = false

	for qid: String in _quest_order:
		if String(_quest_states.get(qid, "available")) != "active":
			continue
		var qdef: Dictionary = _quests_db[qid] as Dictionary
		var prog: Dictionary = _quest_progress.get(qid, {}) as Dictionary
		var objs: Array[Dictionary] = _to_dict_array(qdef.get("objectives", []))
		var q_progressed: bool = false

		for obj: Dictionary in objs:
			var oid: String = String(obj.get("id", ""))
			var tgt: int = maxi(1, int(obj.get("target_count", 1)))
			var cur: int = int(prog.get(oid, 0))
			if cur >= tgt:
				continue
			if _does_objective_match(obj, event_kind, key):
				var next_val: int = mini(tgt, cur + amount)
				if String(obj.get("kind", "")) == "open_chests":
					next_val = mini(tgt, maxi(next_val, _opened_chests.size()))
				if next_val != cur:
					prog[oid] = next_val
					q_progressed = true

		if q_progressed:
			_quest_progress[qid] = prog
			any_changed = true
			if _evaluate_quest_readiness(qid):
				newly_ready.append(qid)
				quest_updated.emit(qid, "ready")
				toast_requested.emit("任务达成可交付：%s" % String(qdef.get("title_zh", qid)), "quest")
			else:
				quest_updated.emit(qid, "active")
			if _tracked_quest_id == qid:
				tracked_changed = true

	if any_changed:
		state_changed.emit("quests")
	if tracked_changed:
		tracked_quest_changed.emit(get_tracked_quest_snapshot())

	return newly_ready


func get_npc_quest_status(npc_id: String) -> Dictionary:
	if npc_id.is_empty():
		return {"badge": "none", "quest_id": "", "title_zh": ""}

	# Priority 1: Turn-in ready quests
	for qid: String in _quest_order:
		var qdef: Dictionary = _quests_db[qid] as Dictionary
		if String(qdef.get("turnin_npc_id", "")) == npc_id and get_quest_status(qid) == "ready":
			return {"badge": "turnin", "quest_id": qid, "title_zh": String(qdef.get("title_zh", qid))}

	# Priority 2: Available quests to accept
	for qid: String in _quest_order:
		var qdef: Dictionary = _quests_db[qid] as Dictionary
		if String(qdef.get("giver_npc_id", "")) == npc_id and get_quest_status(qid) == "available":
			return {"badge": "accept", "quest_id": qid, "title_zh": String(qdef.get("title_zh", qid))}

	# Priority 3: Active in-progress quests
	for qid: String in _quest_order:
		var qdef: Dictionary = _quests_db[qid] as Dictionary
		if (String(qdef.get("turnin_npc_id", "")) == npc_id or String(qdef.get("giver_npc_id", "")) == npc_id) and get_quest_status(qid) == "active":
			return {"badge": "progress", "quest_id": qid, "title_zh": String(qdef.get("title_zh", qid))}

	return {"badge": "none", "quest_id": "", "title_zh": ""}


func record_gather_stat(kind: String, item_id: String, qty: int) -> void:
	var eff_qty: int = maxi(1, qty)
	_gather_stats["total"] = int(_gather_stats.get("total", 0)) + 1
	_gather_stats["items_total"] = int(_gather_stats.get("items_total", 0)) + eff_qty

	var by_kind: Dictionary = _gather_stats.get("by_kind", {}) as Dictionary
	if not kind.is_empty():
		by_kind[kind] = int(by_kind.get(kind, 0)) + 1
	_gather_stats["by_kind"] = by_kind

	var by_item: Dictionary = _gather_stats.get("by_item", {}) as Dictionary
	if not item_id.is_empty():
		by_item[item_id] = int(by_item.get(item_id, 0)) + eff_qty
	_gather_stats["by_item"] = by_item

	notify_quest_event("gather_any", kind, 1)
	if not kind.is_empty():
		notify_quest_event("gather_kind", kind, 1)
	if not item_id.is_empty():
		notify_quest_event("gather_item", item_id, eff_qty)
	state_changed.emit("gather")


func get_gather_stats() -> Dictionary:
	return _gather_stats.duplicate(true)


func record_monster_defeated(species_id: String, count: int = 1) -> Array[String]:
	var ready_all: Array[String] = []
	for qid: String in notify_quest_event("defeat_monster", species_id, count):
		if not ready_all.has(qid):
			ready_all.append(qid)
	for qid: String in notify_quest_event("defeat_any", species_id, count):
		if not ready_all.has(qid):
			ready_all.append(qid)
	return ready_all


# ============================================================================
# Atomic Save / Load (Supports R35 v1 & R39 v2)
# ============================================================================

func capture_state() -> Dictionary:
	var state: Dictionary = super.capture_state()
	state["version"] = R39_SAVE_VERSION
	state["quest_states"] = _quest_states.duplicate(true)
	state["quest_progress"] = _quest_progress.duplicate(true)
	state["tracked_quest_id"] = _tracked_quest_id
	state["gather_stats"] = _gather_stats.duplicate(true)
	state["visited_world_gates"] = _visited_world_gates.duplicate()
	return state


func apply_state(data: Dictionary) -> bool:
	if data.is_empty():
		return false
	var ver: int = int(data.get("version", 0))
	if ver <= 0 or ver > R39_SAVE_VERSION:
		return false
	if not (data.get("heroes", null) is Dictionary):
		return false

	var base_data: Dictionary = data.duplicate(false)
	base_data["version"] = mini(ver, SAVE_VERSION)
	if not super.apply_state(base_data):
		return false

	if data.has("quest_states") and (data.get("quest_states") is Dictionary):
		var saved_qs: Dictionary = data.get("quest_states", {}) as Dictionary
		var saved_qp: Dictionary = data.get("quest_progress", {}) as Dictionary
		_quest_states.clear()
		_quest_progress.clear()
		for qid: String in _quest_order:
			var qdef: Dictionary = _quests_db[qid] as Dictionary
			var st: String = str(saved_qs.get(qid, "available"))
			if not (st in ["available", "active", "ready", "completed"]):
				st = "available"
			_quest_states[qid] = st
			if st == "active" or st == "ready":
				var blank: Dictionary = _make_blank_progress(qdef)
				var raw_p: Variant = saved_qp.get(qid, {})
				if raw_p is Dictionary:
					var sp_dict: Dictionary = raw_p as Dictionary
					for oid_v: Variant in blank.keys():
						var oid: String = str(oid_v)
						blank[oid] = maxi(0, int(sp_dict.get(oid, 0)))
				_quest_progress[qid] = blank
				if st == "active":
					_evaluate_quest_readiness(qid)

		var saved_tracked: String = str(data.get("tracked_quest_id", ""))
		if not saved_tracked.is_empty() and _quests_db.has(saved_tracked) and get_quest_status(saved_tracked) != "completed":
			_tracked_quest_id = saved_tracked
		else:
			_tracked_quest_id = _pick_next_tracked_quest("")
	else:
		# Upgrading from v1 save: keep main quest active & sync chest progress
		_init_quest_state_for_new_game()

	var raw_gs: Variant = data.get("gather_stats", null)
	if raw_gs is Dictionary:
		var gs_d: Dictionary = raw_gs as Dictionary
		_gather_stats = {
			"total": maxi(0, int(gs_d.get("total", 0))),
			"items_total": maxi(0, int(gs_d.get("items_total", 0))),
			"by_kind": (gs_d.get("by_kind", {}) as Dictionary).duplicate(true) if (gs_d.get("by_kind") is Dictionary) else {},
			"by_item": (gs_d.get("by_item", {}) as Dictionary).duplicate(true) if (gs_d.get("by_item") is Dictionary) else {},
		}

	_visited_world_gates = _to_string_array(data.get("visited_world_gates", []))

	state_changed.emit("quests")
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
		if ver <= 0 or ver > R39_SAVE_VERSION:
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
# Internal Quest & Economy Helpers
# ============================================================================

func _resolve_entry_type(entry_type: String, entry_id: String) -> String:
	var clean: String = entry_type.strip_edges().to_lower()
	if clean in ["material", "consumable", "tactical", "pouch"]:
		return "item"
	if clean in ["equipment", "gem", "item"]:
		return clean
	if _equipment_db.has(entry_id):
		return "equipment"
	if _chime_gems_db.has(entry_id):
		return "gem"
	if _items_db.has(entry_id):
		return "item"
	return clean


func _get_entry_def_by_type(resolved_type: String, entry_id: String) -> Dictionary:
	match resolved_type:
		"equipment":
			return _equipment_db.get(entry_id, {}) as Dictionary
		"gem":
			return _chime_gems_db.get(entry_id, {}) as Dictionary
		"item":
			return _items_db.get(entry_id, {}) as Dictionary
		_:
			return {}


func _make_blank_progress(qdef: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for obj: Dictionary in _to_dict_array(qdef.get("objectives", [])):
		var oid: String = String(obj.get("id", ""))
		if not oid.is_empty():
			out[oid] = 0
	return out


func _does_objective_match(obj: Dictionary, event_kind: String, key: String) -> bool:
	if String(obj.get("kind", "")) != event_kind:
		return false
	var tgt: String = String(obj.get("target_id", ""))
	if tgt.is_empty():
		return true
	if tgt.contains("|"):
		for part: String in tgt.split("|"):
			if part == key:
				return true
		return false
	return tgt == key


func _evaluate_quest_readiness(qid: String) -> bool:
	if not _quests_db.has(qid) or String(_quest_states.get(qid, "")) != "active":
		return false
	var qdef: Dictionary = _quests_db[qid] as Dictionary
	var prog: Dictionary = _quest_progress.get(qid, {}) as Dictionary
	var objs: Array[Dictionary] = _to_dict_array(qdef.get("objectives", []))
	if objs.is_empty():
		return false
	for obj: Dictionary in objs:
		var oid: String = String(obj.get("id", ""))
		var tgt: int = maxi(1, int(obj.get("target_count", 1)))
		var cur: int = int(prog.get(oid, 0))
		if String(obj.get("kind", "")) == "open_chests":
			cur = maxi(cur, mini(tgt, _opened_chests.size()))
		if cur < tgt:
			return false
	_quest_states[qid] = "ready"
	return true


func _pick_next_tracked_quest(exclude_qid: String) -> String:
	for st_target: String in ["ready", "active"]:
		for qid: String in _quest_order:
			if qid == exclude_qid:
				continue
			if String(_quest_states.get(qid, "")) == st_target:
				return qid
	return ""
