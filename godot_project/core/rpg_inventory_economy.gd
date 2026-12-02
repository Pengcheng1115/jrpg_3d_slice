extends RefCounted

## Helper for RPGState: starter inventory seeding, 8-slot equipment,
## chime gems, forge enhancements, 5-category items, pouch buffs,
## quickbar, bidirectional shops, alchemy synthesis & chest rewards.

var _s: Node = null


func _init(owner_state: Node) -> void:
	_s = owner_state


# ============================================================================
# Starter Inventory Seeding
# ============================================================================

func seed_starter_inventory() -> void:
	var start_items_raw: Variant = _s._db.get("starting_items", null)
	if start_items_raw is Dictionary:
		var si_dict: Dictionary = start_items_raw as Dictionary
		for key_var: Variant in si_dict.keys():
			var iid: String = String(key_var)
			var qty: int = int(si_dict[key_var])
			if _s._items_db.has(iid) and qty > 0:
				_s._inventory[iid] = int(_s._inventory.get(iid, 0)) + qty
	elif start_items_raw is Array:
		for entry: Dictionary in _s._to_dict_array(start_items_raw):
			var iid: String = String(entry.get("item_id", entry.get("id", "")))
			var qty: int = int(entry.get("qty", entry.get("count", 1)))
			if _s._items_db.has(iid) and qty > 0:
				_s._inventory[iid] = int(_s._inventory.get(iid, 0)) + qty

	var cat_seeded: Dictionary = {}
	for iid_var: Variant in _s._inventory.keys():
		var iid: String = String(iid_var)
		if int(_s._inventory[iid]) > 0 and _s._items_db.has(iid):
			var cat: String = String((_s._items_db[iid] as Dictionary).get("category", ""))
			cat_seeded[cat] = true

	var item_keys: Array[String] = _s._sorted_dict_keys(_s._items_db)
	for cat: String in _s.ITEM_CATEGORIES:
		if cat_seeded.get(cat, false):
			continue
		var added_for_cat: int = 0
		for iid: String in item_keys:
			var idef: Dictionary = _s._items_db[iid] as Dictionary
			if String(idef.get("category", "")) == cat:
				var qty: int = 3 if cat in ["consumable", "tactical", "pouch", "material"] else 1
				_s._inventory[iid] = qty
				added_for_cat += 1
				if added_for_cat >= 2:
					break

	if not _s._forge_enhance_costs_db.is_empty():
		var first_tier: Dictionary = _s._forge_enhance_costs_db[0] as Dictionary
		var mat_id: String = String(first_tier.get("material_id", ""))
		var mat_qty: int = int(first_tier.get("material_qty", 1))
		if mat_id != "" and _s._items_db.has(mat_id) and _s.get_item_count(mat_id) < mat_qty + 2:
			_s._inventory[mat_id] = mat_qty + 2

	if not _s._alchemy_recipes_db.is_empty():
		var first_rec: Dictionary = _s._alchemy_recipes_db[0] as Dictionary
		var ings: Array[Dictionary] = _s._to_dict_array(first_rec.get("ingredients", []))
		for ing: Dictionary in ings:
			var mat_id: String = String(ing.get("item_id", ing.get("id", "")))
			var mat_qty: int = int(ing.get("qty", 1))
			if mat_id != "" and _s._items_db.has(mat_id) and _s.get_item_count(mat_id) < mat_qty:
				_s._inventory[mat_id] = mat_qty

	var start_gems_raw: Variant = _s._db.get("starting_gems", null)
	if start_gems_raw is Array:
		for gid: String in _s._to_string_array(start_gems_raw):
			if _s._chime_gems_db.has(gid):
				_s._owned_gems[gid] = int(_s._owned_gems.get(gid, 0)) + 1
	elif not _s._chime_gems_db.is_empty():
		var gkeys: Array[String] = _s._sorted_dict_keys(_s._chime_gems_db)
		for idx: int in range(mini(2, gkeys.size())):
			var gid: String = gkeys[idx]
			_s._owned_gems[gid] = int(_s._owned_gems.get(gid, 0)) + 1

	var def_quick: Array[String] = _s._to_string_array(_s._db.get("default_quick_items", []))
	var q_idx: int = 0
	for qid: String in def_quick:
		if q_idx >= _s.MAX_QUICK_ITEMS:
			break
		if _s._items_db.has(qid):
			_s._quick_items[q_idx] = qid
			q_idx += 1
	if q_idx < _s.MAX_QUICK_ITEMS:
		for iid: String in item_keys:
			if q_idx >= _s.MAX_QUICK_ITEMS:
				break
			var idef: Dictionary = _s._items_db[iid] as Dictionary
			var cat: String = String(idef.get("category", ""))
			if (cat == "consumable" or cat == "tactical") and bool(idef.get("usable_in_combat", false)):
				if not _s._quick_items.has(iid) and _s.get_item_count(iid) > 0:
					_s._quick_items[q_idx] = iid
					q_idx += 1


# ============================================================================
# 8-Slot Equipment, Chime Gems, Set Bonuses & Forge Enhancements
# ============================================================================

func equip_item(hero_id: String, slot: String, eq_id: String) -> Dictionary:
	if not _s._heroes.has(hero_id):
		return {"ok": false, "reason": "unknown_hero"}
	if not _s._equip_slots.has(slot):
		return {"ok": false, "reason": "invalid_slot"}
	if eq_id == "":
		return unequip_item(hero_id, slot)
	if not _s._equipment_db.has(eq_id):
		return {"ok": false, "reason": "unknown_equipment"}
	var owned_entry: Dictionary = _s._owned_equipment.get(eq_id, {}) as Dictionary
	var owned_count: int = int(owned_entry.get("count", 0))
	if owned_count <= 0:
		return {"ok": false, "reason": "not_owned"}

	var eq_def: Dictionary = _s._equipment_db[eq_id] as Dictionary
	if not is_eq_compatible_with_slot(eq_def, slot):
		return {"ok": false, "reason": "slot_mismatch"}

	var usable_by: Array[String] = _s._to_string_array(eq_def.get("usable_by", []))
	if not usable_by.is_empty() and not usable_by.has(hero_id):
		return {"ok": false, "reason": "not_usable_by_hero"}

	var hero: Dictionary = _s._heroes[hero_id] as Dictionary
	var req_lv: int = int(eq_def.get("level_req", 1))
	if int(hero.get("level", 1)) < req_lv:
		return {"ok": false, "reason": "level_too_low", "level_req": req_lv}

	var equipped: Dictionary = hero.get("equipped", {}) as Dictionary
	var prev_eq_id: String = String(equipped.get(slot, ""))
	if prev_eq_id == eq_id:
		return {"ok": true, "slot": slot, "eq_id": eq_id, "prev_eq_id": prev_eq_id, "already_equipped": true}

	var used_elsewhere: int = count_equipped_copies(eq_id, hero_id, slot)
	if owned_count - used_elsewhere <= 0:
		return {"ok": false, "reason": "all_copies_equipped"}

	var old_hp: int = int(hero.get("hp", 1))
	var old_max_hp: int = _s._compute_stat_int(hero_id, "max_hp")

	equipped[slot] = eq_id
	hero["equipped"] = equipped
	_s._rebuild_hero_modifiers(hero_id)
	_s._apply_hp_ratio_after_stat_change(hero_id, old_hp, old_max_hp)

	_s.state_changed.emit("equipment")
	_s.state_changed.emit("stats")
	return {"ok": true, "slot": slot, "eq_id": eq_id, "prev_eq_id": prev_eq_id}


func unequip_item(hero_id: String, slot: String) -> Dictionary:
	if not _s._heroes.has(hero_id):
		return {"ok": false, "reason": "unknown_hero"}
	if not _s._equip_slots.has(slot):
		return {"ok": false, "reason": "invalid_slot"}

	var hero: Dictionary = _s._heroes[hero_id] as Dictionary
	var equipped: Dictionary = hero.get("equipped", {}) as Dictionary
	var prev_eq_id: String = String(equipped.get(slot, ""))
	if prev_eq_id == "":
		return {"ok": true, "slot": slot, "prev_eq_id": ""}

	var old_hp: int = int(hero.get("hp", 1))
	var old_max_hp: int = _s._compute_stat_int(hero_id, "max_hp")

	equipped[slot] = ""
	hero["equipped"] = equipped
	_s._rebuild_hero_modifiers(hero_id)
	_s._apply_hp_ratio_after_stat_change(hero_id, old_hp, old_max_hp)

	_s.state_changed.emit("equipment")
	_s.state_changed.emit("stats")
	return {"ok": true, "slot": slot, "prev_eq_id": prev_eq_id}


func preview_equip_delta(hero_id: String, slot: String, eq_id: String) -> Dictionary:
	var zero_delta: Dictionary = {"max_hp": 0, "atk": 0, "mag": 0, "def": 0, "agi": 0, "crit": 0.0 if _s._crit_is_ratio else 0}
	if not _s._heroes.has(hero_id) or not _s._equip_slots.has(slot):
		return zero_delta
	if eq_id != "" and not _s._equipment_db.has(eq_id):
		return zero_delta
	if eq_id != "":
		var eq_def: Dictionary = _s._equipment_db[eq_id] as Dictionary
		if not is_eq_compatible_with_slot(eq_def, slot):
			return zero_delta

	var hero: Dictionary = _s._heroes[hero_id] as Dictionary
	var equipped: Dictionary = hero.get("equipped", {}) as Dictionary
	var original_eq: String = String(equipped.get(slot, ""))
	if original_eq == eq_id:
		return zero_delta

	var before: Dictionary = _s.get_hero_stats(hero_id)

	equipped[slot] = eq_id
	_s._rebuild_hero_modifiers(hero_id)
	var after: Dictionary = _s.get_hero_stats(hero_id)
	equipped[slot] = original_eq
	_s._rebuild_hero_modifiers(hero_id)

	var delta: Dictionary = {
		"max_hp": int(after["max_hp"]) - int(before["max_hp"]),
		"atk": int(after["atk"]) - int(before["atk"]),
		"mag": int(after["mag"]) - int(before["mag"]),
		"def": int(after["def"]) - int(before["def"]),
		"agi": int(after["agi"]) - int(before["agi"]),
	}
	if _s._crit_is_ratio:
		delta["crit"] = snappedf(float(after["crit"]) - float(before["crit"]), 0.0001)
	else:
		delta["crit"] = int(after["crit"]) - int(before["crit"])
	return delta


func auto_equip_best(hero_id: String) -> Dictionary:
	if not _s._heroes.has(hero_id):
		return {"ok": false, "reason": "unknown_hero"}
	var hero: Dictionary = _s._heroes[hero_id] as Dictionary
	var hcfg: Dictionary = _s._heroes_db.get(hero_id, {}) as Dictionary
	var role: String = String(hcfg.get("role", "attacker"))
	var hero_lv: int = int(hero.get("level", 1))
	var changed_slots: Dictionary = {}

	for slot: String in _s._equip_slots:
		var cur_eq: String = String((hero.get("equipped", {}) as Dictionary).get(slot, ""))
		var best_eq: String = cur_eq
		var best_score: float = score_equipment_for_role(cur_eq, role) if cur_eq != "" else -1.0

		for eq_key_var: Variant in _s._owned_equipment.keys():
			var cand_id: String = String(eq_key_var)
			var owned_entry: Dictionary = _s._owned_equipment[cand_id] as Dictionary
			var owned_count: int = int(owned_entry.get("count", 0))
			if owned_count <= 0 or not _s._equipment_db.has(cand_id):
				continue
			var eq_def: Dictionary = _s._equipment_db[cand_id] as Dictionary
			if not is_eq_compatible_with_slot(eq_def, slot):
				continue
			var usable_by: Array[String] = _s._to_string_array(eq_def.get("usable_by", []))
			if not usable_by.is_empty() and not usable_by.has(hero_id):
				continue
			if hero_lv < int(eq_def.get("level_req", 1)):
				continue
			if cand_id != cur_eq and owned_count - count_equipped_copies(cand_id, hero_id, slot) <= 0:
				continue
			var score: float = score_equipment_for_role(cand_id, role)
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
	if not _s._heroes.has(hero_id):
		return out
	var hero: Dictionary = _s._heroes[hero_id] as Dictionary
	var equipped: Dictionary = hero.get("equipped", {}) as Dictionary
	var set_counts: Dictionary = {}

	for slot: String in _s._equip_slots:
		var eq_id: String = String(equipped.get(slot, ""))
		if eq_id == "" or not _s._equipment_db.has(eq_id):
			continue
		var eq_def: Dictionary = _s._equipment_db[eq_id] as Dictionary
		var set_id: String = String(eq_def.get("set_id", ""))
		if set_id != "":
			set_counts[set_id] = int(set_counts.get(set_id, 0)) + 1

	for set_id: String in _s._sorted_dict_keys(set_counts):
		var count: int = int(set_counts[set_id])
		if not _s._equipment_sets_db.has(set_id):
			continue
		var sdef: Dictionary = _s._equipment_sets_db[set_id] as Dictionary
		var bonuses_map: Dictionary = sdef.get("bonuses", {}) as Dictionary
		var active_tiers: Array[int] = []
		var active_bonuses: Array[Dictionary] = []

		var tier_keys: Array[String] = _s._sorted_dict_keys(bonuses_map)
		for tkey: String in tier_keys:
			var req_pieces: int = int(tkey)
			if count >= req_pieces:
				var bdef: Dictionary = bonuses_map[tkey] as Dictionary
				active_tiers.append(req_pieces)
				active_bonuses.append({
					"tier": req_pieces,
					"desc_zh": String(bdef.get("desc_zh", "")),
					"mods": _s._to_dict_array(bdef.get("mods", [])),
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
	if not _s._heroes.has(hero_id):
		return {"ok": false, "reason": "unknown_hero"}
	if gem_slot < 0 or gem_slot >= _s.MAX_GEM_SLOTS:
		return {"ok": false, "reason": "invalid_gem_slot"}
	if gem_id == "":
		return unsocket_gem(hero_id, gem_slot)
	if not _s._chime_gems_db.has(gem_id):
		return {"ok": false, "reason": "unknown_gem"}

	var hero: Dictionary = _s._heroes[hero_id] as Dictionary
	var gems: Array[String] = _s._to_string_array(hero.get("gems", ["", ""]))
	while gems.size() < _s.MAX_GEM_SLOTS:
		gems.append("")
	var prev_gem_id: String = gems[gem_slot]
	if prev_gem_id == gem_id:
		return {"ok": true, "gem_slot": gem_slot, "gem_id": gem_id, "prev_gem_id": prev_gem_id}

	var owned_count: int = int(_s._owned_gems.get(gem_id, 0))
	var socketed_elsewhere: int = count_socketed_gems(gem_id, hero_id, gem_slot)
	if owned_count - socketed_elsewhere <= 0:
		return {"ok": false, "reason": "no_available_gem"}

	var old_hp: int = int(hero.get("hp", 1))
	var old_max_hp: int = _s._compute_stat_int(hero_id, "max_hp")

	gems[gem_slot] = gem_id
	hero["gems"] = gems
	_s._rebuild_hero_modifiers(hero_id)
	_s._apply_hp_ratio_after_stat_change(hero_id, old_hp, old_max_hp)

	_s.state_changed.emit("gems")
	_s.state_changed.emit("stats")
	return {"ok": true, "gem_slot": gem_slot, "gem_id": gem_id, "prev_gem_id": prev_gem_id}


func unsocket_gem(hero_id: String, gem_slot: int) -> Dictionary:
	if not _s._heroes.has(hero_id):
		return {"ok": false, "reason": "unknown_hero"}
	if gem_slot < 0 or gem_slot >= _s.MAX_GEM_SLOTS:
		return {"ok": false, "reason": "invalid_gem_slot"}

	var hero: Dictionary = _s._heroes[hero_id] as Dictionary
	var gems: Array[String] = _s._to_string_array(hero.get("gems", ["", ""]))
	while gems.size() < _s.MAX_GEM_SLOTS:
		gems.append("")
	var prev_gem_id: String = gems[gem_slot]
	if prev_gem_id == "":
		return {"ok": true, "gem_slot": gem_slot, "prev_gem_id": ""}

	var old_hp: int = int(hero.get("hp", 1))
	var old_max_hp: int = _s._compute_stat_int(hero_id, "max_hp")

	gems[gem_slot] = ""
	hero["gems"] = gems
	_s._rebuild_hero_modifiers(hero_id)
	_s._apply_hp_ratio_after_stat_change(hero_id, old_hp, old_max_hp)

	_s.state_changed.emit("gems")
	_s.state_changed.emit("stats")
	return {"ok": true, "gem_slot": gem_slot, "prev_gem_id": prev_gem_id}


func enhance_equipment(eq_id: String) -> Dictionary:
	if not _s._equipment_db.has(eq_id):
		return {"ok": false, "reason": "unknown_equipment"}
	if not _s._owned_equipment.has(eq_id):
		return {"ok": false, "reason": "not_owned"}
	var owned_entry: Dictionary = _s._owned_equipment[eq_id] as Dictionary
	if int(owned_entry.get("count", 0)) <= 0:
		return {"ok": false, "reason": "not_owned"}

	var eq_def: Dictionary = _s._equipment_db[eq_id] as Dictionary
	var cur_lv: int = int(owned_entry.get("enhance_lv", 0))
	var max_lv: int = int(eq_def.get("max_enhance", 5))
	if cur_lv >= max_lv:
		return {"ok": false, "reason": "already_max_enhance", "enhance_lv": cur_lv}
	if cur_lv >= _s._forge_enhance_costs_db.size():
		return {"ok": false, "reason": "missing_forge_tier", "enhance_lv": cur_lv}

	var tier_cost: Dictionary = _s._forge_enhance_costs_db[cur_lv] as Dictionary
	var gold_cost: int = int(tier_cost.get("gold", 0))
	var mat_id: String = String(tier_cost.get("material_id", ""))
	var mat_qty: int = int(tier_cost.get("material_qty", 0))

	if _s._gold < gold_cost:
		return {"ok": false, "reason": "insufficient_gold", "need_gold": gold_cost, "have_gold": _s._gold}
	if mat_id != "" and mat_qty > 0 and _s.get_item_count(mat_id) < mat_qty:
		return {"ok": false, "reason": "insufficient_material", "material_id": mat_id, "need_qty": mat_qty}

	var hp_snap: Dictionary = _s._capture_all_hero_hp_snapshots()

	_s._gold -= gold_cost
	if mat_id != "" and mat_qty > 0:
		_s.consume_item(mat_id, mat_qty)

	var new_lv: int = cur_lv + 1
	owned_entry["enhance_lv"] = new_lv
	_s._owned_equipment[eq_id] = owned_entry

	_s._restore_all_hero_hp_ratios(hp_snap)
	_s.state_changed.emit("equipment")
	_s.state_changed.emit("economy")
	_s.state_changed.emit("stats")
	_s.toast_requested.emit("%s 强化至 +%d！" % [String(eq_def.get("name_zh", eq_id)), new_lv], "forge")

	return {
		"ok": true,
		"eq_id": eq_id,
		"old_lv": cur_lv,
		"new_lv": new_lv,
		"gold_spent": gold_cost,
		"material_id": mat_id,
		"material_qty": mat_qty,
	}


func grant_owned_equipment(eq_id: String, count_add: int) -> void:
	if eq_id == "" or count_add <= 0:
		return
	if _s._owned_equipment.has(eq_id):
		var entry: Dictionary = _s._owned_equipment[eq_id] as Dictionary
		entry["count"] = int(entry.get("count", 0)) + count_add
		_s._owned_equipment[eq_id] = entry
	else:
		_s._owned_equipment[eq_id] = {"count": count_add, "enhance_lv": 0}


func is_eq_compatible_with_slot(eq_def: Dictionary, slot: String) -> bool:
	var eq_slot: String = String(eq_def.get("slot", ""))
	if eq_slot == slot:
		return true
	if (slot == "acc1" or slot == "acc2") and (eq_slot == "acc" or eq_slot == "acc1" or eq_slot == "acc2"):
		return true
	return false


func count_equipped_copies(eq_id: String, exclude_hero: String, exclude_slot: String) -> int:
	var used: int = 0
	for hid: String in _s._hero_order:
		var hero: Dictionary = _s._heroes[hid] as Dictionary
		var equipped: Dictionary = hero.get("equipped", {}) as Dictionary
		for slot: String in _s._equip_slots:
			if hid == exclude_hero and slot == exclude_slot:
				continue
			if String(equipped.get(slot, "")) == eq_id:
				used += 1
	return used


func count_socketed_gems(gem_id: String, exclude_hero: String, exclude_slot: int) -> int:
	var used: int = 0
	for hid: String in _s._hero_order:
		var hero: Dictionary = _s._heroes[hid] as Dictionary
		var gems: Array[String] = _s._to_string_array(hero.get("gems", []))
		for g_idx: int in range(mini(_s.MAX_GEM_SLOTS, gems.size())):
			if hid == exclude_hero and g_idx == exclude_slot:
				continue
			if gems[g_idx] == gem_id:
				used += 1
	return used


func score_equipment_for_role(eq_id: String, role: String) -> float:
	if eq_id == "" or not _s._equipment_db.has(eq_id):
		return 0.0
	var eq_def: Dictionary = _s._equipment_db[eq_id] as Dictionary
	var enh_lv: int = int((_s._owned_equipment.get(eq_id, {}) as Dictionary).get("enhance_lv", 0))
	var totals: Dictionary = {"max_hp": 0.0, "atk": 0.0, "mag": 0.0, "def": 0.0, "agi": 0.0, "crit": 0.0}
	for m: Dictionary in _s._to_dict_array(eq_def.get("mods", [])):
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

	var crit_weight: float = 280.0 if _s._crit_is_ratio else 2.8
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
# 5-Category Items, Pouch Buffs, Shops, Sell/Recycle, Alchemy & Chests
# ============================================================================

func get_items_by_category(cat: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for iid: String in _s._sorted_dict_keys(_s._inventory):
		var qty: int = int(_s._inventory[iid])
		if qty <= 0 or not _s._items_db.has(iid):
			continue
		var idef: Dictionary = _s._items_db[iid] as Dictionary
		if cat != "all" and String(idef.get("category", "")) != cat:
			continue
		var row: Dictionary = idef.duplicate(true)
		row["count"] = qty
		out.append(row)
	return out


func use_item(item_id: String, target_hero_id: String = "", in_combat: bool = false) -> Dictionary:
	if not _s._items_db.has(item_id):
		return {"ok": false, "reason": "unknown_item"}
	if _s.get_item_count(item_id) <= 0:
		return {"ok": false, "reason": "out_of_stock"}

	var idef: Dictionary = _s._items_db[item_id] as Dictionary
	var cat: String = String(idef.get("category", ""))
	if cat == "pouch":
		var slot_idx: int = 0
		for idx: int in range(_s._pouch_slots.size()):
			var ps: Dictionary = _s._pouch_slots[idx] as Dictionary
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
		var tid: String = target_hero_id if _s._heroes.has(target_hero_id) else _s._leader_id
		if not _s._heroes.has(tid):
			return {"ok": false, "reason": "invalid_target"}
		targets.append(tid)
	elif scope == "all_allies":
		targets = _s._active_squad.duplicate()

	var allow_revive: bool = bool(effect.get("revive", effect.get("allow_revive", false)))
	var flat_heal: int = int(effect.get("heal_hp", effect.get("heal", 0)))
	var pct_heal: float = float(effect.get("heal_pct", 0.0))
	if pct_heal > 1.0:
		pct_heal /= 100.0
	if allow_revive and flat_heal <= 0 and pct_heal <= 0.0:
		pct_heal = 0.50

	if scope == "single_ally" and targets.size() == 1 and (flat_heal > 0 or pct_heal > 0.0):
		var t_hero: Dictionary = _s._heroes[targets[0]] as Dictionary
		if int(t_hero.get("hp", 0)) <= 0 and not allow_revive:
			return {"ok": false, "reason": "target_ko"}

	if not _s.consume_item(item_id, 1):
		return {"ok": false, "reason": "out_of_stock"}

	var healed_map: Dictionary = {}
	for tid: String in targets:
		var t_stats: Dictionary = _s.get_hero_stats(tid)
		var max_hp: int = int(t_stats.get("max_hp", 1))
		var heal_amt: int = flat_heal + roundi(float(max_hp) * pct_heal)
		if heal_amt > 0:
			healed_map[tid] = _s.heal_hero(tid, heal_amt, allow_revive)
		var wp_gain: int = int(effect.get("wp_gain", 0))
		if wp_gain > 0:
			var hdict: Dictionary = _s._heroes[tid] as Dictionary
			hdict["wp"] = int(hdict.get("wp", 0)) + wp_gain
		var sp_gain: int = int(effect.get("sp_gain", 0))
		if sp_gain > 0:
			var hdict2: Dictionary = _s._heroes[tid] as Dictionary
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
	if pouch_slot < 0 or pouch_slot >= _s.MAX_POUCH_SLOTS:
		return {"ok": false, "reason": "invalid_pouch_slot"}
	if not _s._items_db.has(item_id):
		return {"ok": false, "reason": "unknown_item"}
	var idef: Dictionary = _s._items_db[item_id] as Dictionary
	if String(idef.get("category", "")) != "pouch":
		return {"ok": false, "reason": "not_pouch_item"}
	if not _s.consume_item(item_id, 1):
		return {"ok": false, "reason": "out_of_stock"}

	var hp_snap: Dictionary = _s._capture_all_hero_hp_snapshots()
	var dur: float = maxf(10.0, float(idef.get("pouch_duration_sec", 600.0)))
	var pmods: Array[Dictionary] = _s._to_dict_array(idef.get("pouch_mods", []))
	_s._pouch_slots[pouch_slot] = {
		"item_id": item_id,
		"name_zh": String(idef.get("name_zh", item_id)),
		"remaining_sec": dur,
		"duration_sec": dur,
		"mods": pmods,
	}

	_s._restore_all_hero_hp_ratios(hp_snap)
	_s.state_changed.emit("pouch")
	_s.state_changed.emit("stats")
	_s.toast_requested.emit("随身干粮生效：%s" % String(idef.get("name_zh", item_id)), "pouch")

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
	for idx: int in range(_s._pouch_slots.size()):
		var ps: Dictionary = _s._pouch_slots[idx] as Dictionary
		var item_id: String = String(ps.get("item_id", ""))
		if item_id == "":
			continue
		var rem: float = float(ps.get("remaining_sec", 0.0)) - dt
		if rem <= 0.0:
			expired_indices.append(idx)
		else:
			ps["remaining_sec"] = rem
			_s._pouch_slots[idx] = ps

	if not expired_indices.is_empty():
		var hp_snap: Dictionary = _s._capture_all_hero_hp_snapshots()
		for idx: int in expired_indices:
			_s._pouch_slots[idx] = {
				"item_id": "",
				"name_zh": "",
				"remaining_sec": 0.0,
				"duration_sec": 0.0,
				"mods": [],
			}
		_s._restore_all_hero_hp_ratios(hp_snap)
		_s.state_changed.emit("pouch")
		_s.state_changed.emit("stats")


func get_pouch_slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ps: Dictionary in _s._pouch_slots:
		out.append(ps.duplicate(true))
	return out


func get_active_pouch_buffs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for idx: int in range(_s._pouch_slots.size()):
		var ps: Dictionary = _s._pouch_slots[idx] as Dictionary
		var iid: String = String(ps.get("item_id", ""))
		var rem: float = float(ps.get("remaining_sec", 0.0))
		if iid != "" and rem > 0.0:
			out.append({
				"slot": idx,
				"item_id": iid,
				"name_zh": String(ps.get("name_zh", iid)),
				"remaining_sec": rem,
				"duration_sec": float(ps.get("duration_sec", rem)),
				"mods": _s._to_dict_array(ps.get("mods", [])),
			})
	return out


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
	for eq_id: String in _s._sorted_dict_keys(_s._equipment_db):
		var def: Dictionary = _s._equipment_db[eq_id] as Dictionary
		if _is_entry_listed_in_shop(def, shop_id) and int(def.get("price", 0)) > 0:
			var row: Dictionary = def.duplicate(true)
			row["entry_type"] = "equipment"
			out.append(row)
	for gem_id: String in _s._sorted_dict_keys(_s._chime_gems_db):
		var def: Dictionary = _s._chime_gems_db[gem_id] as Dictionary
		if _is_entry_listed_in_shop(def, shop_id) and int(def.get("price", 0)) > 0:
			var row: Dictionary = def.duplicate(true)
			row["entry_type"] = "gem"
			out.append(row)
	for iid: String in _s._sorted_dict_keys(_s._items_db):
		var def: Dictionary = _s._items_db[iid] as Dictionary
		if _is_entry_listed_in_shop(def, shop_id) and int(def.get("price", 0)) > 0:
			var row: Dictionary = def.duplicate(true)
			row["entry_type"] = "item"
			out.append(row)
	return out


func buy_from_shop(shop_id: String, entry_id: String, entry_type: String = "auto") -> Dictionary:
	var resolved_type: String = entry_type
	var def: Dictionary = {}
	if resolved_type == "auto":
		if _s._equipment_db.has(entry_id):
			resolved_type = "equipment"
		elif _s._chime_gems_db.has(entry_id):
			resolved_type = "gem"
		elif _s._items_db.has(entry_id):
			resolved_type = "item"
		else:
			return {"ok": false, "reason": "unknown_entry"}

	match resolved_type:
		"equipment":
			if not _s._equipment_db.has(entry_id):
				return {"ok": false, "reason": "unknown_equipment"}
			def = _s._equipment_db[entry_id] as Dictionary
		"gem":
			if not _s._chime_gems_db.has(entry_id):
				return {"ok": false, "reason": "unknown_gem"}
			def = _s._chime_gems_db[entry_id] as Dictionary
		"item":
			if not _s._items_db.has(entry_id):
				return {"ok": false, "reason": "unknown_item"}
			def = _s._items_db[entry_id] as Dictionary
		_:
			return {"ok": false, "reason": "invalid_entry_type"}

	var listed_shop: String = String(def.get("shop_id", ""))
	if shop_id != "" and listed_shop != "" and listed_shop != shop_id:
		if not _is_entry_listed_in_shop(def, shop_id):
			return {"ok": false, "reason": "wrong_shop", "expected_shop": listed_shop}

	var price: int = int(def.get("price", 0))
	if price <= 0:
		return {"ok": false, "reason": "not_for_sale"}
	if _s._gold < price:
		return {"ok": false, "reason": "insufficient_gold", "need_gold": price, "have_gold": _s._gold}

	_s._gold -= price
	if resolved_type == "equipment":
		grant_owned_equipment(entry_id, 1)
		_s.state_changed.emit("equipment")
	elif resolved_type == "gem":
		_s._owned_gems[entry_id] = int(_s._owned_gems.get(entry_id, 0)) + 1
		_s.state_changed.emit("gems")
	else:
		_s.add_item(entry_id, 1)

	_s.state_changed.emit("economy")
	_s.toast_requested.emit("购入 %s (-%dG)" % [String(def.get("name_zh", entry_id)), price], "shop")
	return {
		"ok": true,
		"shop_id": shop_id,
		"entry_id": entry_id,
		"entry_type": resolved_type,
		"price": price,
		"gold_left": _s._gold,
	}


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

	if fcat == "all" or fcat == "equipment":
		for eq_id: String in _s._sorted_dict_keys(_s._owned_equipment):
			if not _s._equipment_db.has(eq_id):
				continue
			var own_entry: Dictionary = _s._owned_equipment[eq_id] as Dictionary
			var owned_cnt: int = int(own_entry.get("count", 0))
			if owned_cnt <= 0:
				continue
			var locked_cnt: int = count_equipped_copies(eq_id, "", "")
			var sellable_qty: int = maxi(0, owned_cnt - locked_cnt)
			var sell_price: int = get_sell_price("equipment", eq_id)
			if sellable_qty <= 0 or sell_price <= 0:
				continue
			var edef: Dictionary = _s._equipment_db[eq_id] as Dictionary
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

	if fcat == "all" or fcat == "gem":
		for gid: String in _s._sorted_dict_keys(_s._owned_gems):
			if not _s._chime_gems_db.has(gid):
				continue
			var owned_cnt: int = int(_s._owned_gems.get(gid, 0))
			if owned_cnt <= 0:
				continue
			var locked_cnt: int = count_socketed_gems(gid, "", -1)
			var sellable_qty: int = maxi(0, owned_cnt - locked_cnt)
			var sell_price: int = get_sell_price("gem", gid)
			if sellable_qty <= 0 or sell_price <= 0:
				continue
			var gdef: Dictionary = _s._chime_gems_db[gid] as Dictionary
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

	if fcat in ["all", "item", "material", "consumable", "tactical", "pouch"]:
		for iid: String in _s._sorted_dict_keys(_s._inventory):
			if not _s._items_db.has(iid):
				continue
			var owned_cnt: int = int(_s._inventory.get(iid, 0))
			if owned_cnt <= 0:
				continue
			var idef: Dictionary = _s._items_db[iid] as Dictionary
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


func sell_entry_internal(entry_type: String, entry_id: String, qty: int, emit_feedback: bool) -> Dictionary:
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
			var own_entry: Dictionary = _s._owned_equipment.get(entry_id, {}) as Dictionary
			var owned_cnt: int = int(own_entry.get("count", 0))
			if owned_cnt <= 0:
				return {"ok": false, "reason": "not_owned"}
			var locked_cnt: int = count_equipped_copies(entry_id, "", "")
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
				_s._owned_equipment.erase(entry_id)
			else:
				own_entry["count"] = rem_eq
				_s._owned_equipment[entry_id] = own_entry
			var gold_earned: int = unit_price * qty
			_s._gold += gold_earned
			if emit_feedback:
				_s.state_changed.emit("equipment")
				_s.state_changed.emit("economy")
				_s.toast_requested.emit("售出 %s ×%d (+%dG)" % [name_zh, qty, gold_earned], "shop")
			return {
				"ok": true,
				"entry_type": "equipment",
				"entry_id": entry_id,
				"name_zh": name_zh,
				"qty": qty,
				"unit_price": unit_price,
				"gold_earned": gold_earned,
				"gold_left": _s._gold,
			}

		"gem":
			var owned_cnt: int = int(_s._owned_gems.get(entry_id, 0))
			if owned_cnt <= 0:
				return {"ok": false, "reason": "not_owned"}
			var locked_cnt: int = count_socketed_gems(entry_id, "", -1)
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
				_s._owned_gems.erase(entry_id)
			else:
				_s._owned_gems[entry_id] = rem_gem
			var gold_earned: int = unit_price * qty
			_s._gold += gold_earned
			if emit_feedback:
				_s.state_changed.emit("gems")
				_s.state_changed.emit("economy")
				_s.toast_requested.emit("售出 %s ×%d (+%dG)" % [name_zh, qty, gold_earned], "shop")
			return {
				"ok": true,
				"entry_type": "gem",
				"entry_id": entry_id,
				"name_zh": name_zh,
				"qty": qty,
				"unit_price": unit_price,
				"gold_earned": gold_earned,
				"gold_left": _s._gold,
			}

		"item":
			if String(def.get("category", "")) == "key":
				return {"ok": false, "reason": "cannot_sell_key_item"}
			var owned_cnt: int = _s.get_item_count(entry_id)
			if owned_cnt < qty:
				return {
					"ok": false,
					"reason": "not_owned" if owned_cnt <= 0 else "insufficient_sellable_qty",
					"sellable_qty": owned_cnt,
				}
			if unit_price <= 0:
				return {"ok": false, "reason": "not_sellable"}
			if not _s.consume_item(entry_id, qty):
				return {"ok": false, "reason": "consume_failed"}
			var gold_earned: int = unit_price * qty
			_s._gold += gold_earned
			if emit_feedback:
				_s.state_changed.emit("economy")
				_s.toast_requested.emit("售出 %s ×%d (+%dG)" % [name_zh, qty, gold_earned], "shop")
			return {
				"ok": true,
				"entry_type": "item",
				"entry_id": entry_id,
				"name_zh": name_zh,
				"qty": qty,
				"unit_price": unit_price,
				"gold_earned": gold_earned,
				"gold_left": _s._gold,
			}

		_:
			return {"ok": false, "reason": "invalid_entry_type"}


func sell_all_surplus_loot() -> Dictionary:
	var sold_count: int = 0
	var gold_earned: int = 0
	var sold_entries: Array[Dictionary] = []
	var touched_eq: bool = false
	var touched_gems: bool = false

	for eq_id: String in _s._sorted_dict_keys(_s._owned_equipment):
		if not _s._equipment_db.has(eq_id):
			continue
		var edef: Dictionary = _s._equipment_db[eq_id] as Dictionary
		var rar: String = String(edef.get("rarity", "common"))
		if rar != "common" and rar != "uncommon":
			continue
		var own_entry: Dictionary = _s._owned_equipment[eq_id] as Dictionary
		var owned_cnt: int = int(own_entry.get("count", 0))
		var locked_cnt: int = count_equipped_copies(eq_id, "", "")
		var keep_cnt: int = maxi(1, locked_cnt)
		var surplus: int = owned_cnt - keep_cnt
		if surplus > 0:
			var sres: Dictionary = sell_entry_internal("equipment", eq_id, surplus, false)
			if bool(sres.get("ok", false)):
				sold_count += surplus
				gold_earned += int(sres.get("gold_earned", 0))
				sold_entries.append(sres)
				touched_eq = true

	for gid: String in _s._sorted_dict_keys(_s._owned_gems):
		if not _s._chime_gems_db.has(gid):
			continue
		var gdef: Dictionary = _s._chime_gems_db[gid] as Dictionary
		var rar: String = String(gdef.get("rarity", "common"))
		if rar != "common" and rar != "uncommon":
			continue
		var owned_cnt: int = int(_s._owned_gems.get(gid, 0))
		var locked_cnt: int = count_socketed_gems(gid, "", -1)
		var keep_cnt: int = maxi(1, locked_cnt)
		var surplus: int = owned_cnt - keep_cnt
		if surplus > 0:
			var sres: Dictionary = sell_entry_internal("gem", gid, surplus, false)
			if bool(sres.get("ok", false)):
				sold_count += surplus
				gold_earned += int(sres.get("gold_earned", 0))
				sold_entries.append(sres)
				touched_gems = true

	for iid: String in _s._sorted_dict_keys(_s._inventory):
		if not _s._items_db.has(iid):
			continue
		var idef: Dictionary = _s._items_db[iid] as Dictionary
		if String(idef.get("category", "")) != "material":
			continue
		var rar: String = String(idef.get("rarity", "common"))
		if rar != "common" and rar != "uncommon":
			continue
		var owned_cnt: int = int(_s._inventory.get(iid, 0))
		var surplus: int = owned_cnt - _s.SURPLUS_MATERIAL_KEEP_QTY
		if surplus > 0:
			var sres: Dictionary = sell_entry_internal("item", iid, surplus, false)
			if bool(sres.get("ok", false)):
				sold_count += surplus
				gold_earned += int(sres.get("gold_earned", 0))
				sold_entries.append(sres)

	if touched_eq:
		_s.state_changed.emit("equipment")
	if touched_gems:
		_s.state_changed.emit("gems")
	if sold_count > 0:
		_s.state_changed.emit("economy")
		_s.toast_requested.emit("一键清仓 %d 件多余杂物 (+%dG)" % [sold_count, gold_earned], "shop")
	return {
		"ok": true,
		"sold_count": sold_count,
		"gold_earned": gold_earned,
		"sold_entries": sold_entries,
		"gold_left": _s._gold,
	}


func synthesize_recipe(recipe_id: String) -> Dictionary:
	var rec: Dictionary = {}
	for r: Dictionary in _s._alchemy_recipes_db:
		if String(r.get("id", "")) == recipe_id:
			rec = r
			break
	if rec.is_empty():
		return {"ok": false, "reason": "unknown_recipe"}

	var gold_cost: int = int(rec.get("gold_cost", rec.get("gold", 0)))
	if _s._gold < gold_cost:
		return {"ok": false, "reason": "insufficient_gold", "need_gold": gold_cost, "have_gold": _s._gold}

	var ingredients: Array[Dictionary] = _s._to_dict_array(rec.get("ingredients", []))
	for ing: Dictionary in ingredients:
		var mat_id: String = String(ing.get("item_id", ing.get("id", "")))
		var mat_qty: int = int(ing.get("qty", 1))
		if mat_id == "" or _s.get_item_count(mat_id) < mat_qty:
			return {"ok": false, "reason": "insufficient_ingredients", "missing_item_id": mat_id}

	_s._gold -= gold_cost
	for ing: Dictionary in ingredients:
		var mat_id: String = String(ing.get("item_id", ing.get("id", "")))
		var mat_qty: int = int(ing.get("qty", 1))
		_s.consume_item(mat_id, mat_qty)

	var out_type: String = String(rec.get("result_type", ""))
	var out_id: String = String(rec.get("result_id", rec.get("output_id", "")))
	var out_qty: int = maxi(1, int(rec.get("result_qty", rec.get("output_qty", 1))))
	if out_type == "":
		if _s._chime_gems_db.has(out_id):
			out_type = "gem"
		elif _s._equipment_db.has(out_id):
			out_type = "equipment"
		else:
			out_type = "item"

	if out_type == "gem" and _s._chime_gems_db.has(out_id):
		_s._owned_gems[out_id] = int(_s._owned_gems.get(out_id, 0)) + out_qty
		_s.state_changed.emit("gems")
	elif out_type == "equipment" and _s._equipment_db.has(out_id):
		grant_owned_equipment(out_id, out_qty)
		_s.state_changed.emit("equipment")
	elif _s._items_db.has(out_id):
		_s.add_item(out_id, out_qty)

	_s.state_changed.emit("economy")
	_s.toast_requested.emit("炼金合成：%s x%d" % [String(rec.get("name_zh", out_id)), out_qty], "alchemy")
	_s.notify_quest_event("craft_any", recipe_id, 1)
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
	if bool(_s._opened_chests.get(chest_id, false)):
		return {"ok": false, "reason": "already_opened", "chest_id": chest_id}

	var cdef: Dictionary = _s._chest_rewards_db.get(chest_id, {}) as Dictionary
	var eff_gold: int = gold_amt if gold_amt > 0 else int(cdef.get("gold", 0))
	var eff_item: String = item_id if not item_id.is_empty() else str(cdef.get("item_id", ""))
	var eff_eq: String = eq_id if not eq_id.is_empty() else str(cdef.get("eq_id", ""))
	var gem_bonus: String = str(cdef.get("gem_id", ""))

	_s._opened_chests[chest_id] = true
	if eff_gold > 0:
		_s._gold += eff_gold
	if eff_item != "":
		if _s._items_db.has(eff_item):
			_s.add_item(eff_item, 1)
		elif _s._chime_gems_db.has(eff_item):
			_s._owned_gems[eff_item] = int(_s._owned_gems.get(eff_item, 0)) + 1
			_s.state_changed.emit("gems")
	if eff_eq != "" and _s._equipment_db.has(eff_eq):
		grant_owned_equipment(eff_eq, 1)
		_s.state_changed.emit("equipment")

	var out: Dictionary = {
		"ok": true,
		"chest_id": chest_id,
		"gold": eff_gold,
		"item_id": eff_item,
		"eq_id": eff_eq,
	}
	if not gem_bonus.is_empty() and _s._chime_gems_db.has(gem_bonus):
		if gem_bonus != eff_item:
			_s._owned_gems[gem_bonus] = int(_s._owned_gems.get(gem_bonus, 0)) + 1
			_s.state_changed.emit("gems")
		out["gem_id"] = gem_bonus

	_s.state_changed.emit("economy")
	_s.toast_requested.emit("开启宝箱获得 %dG！" % eff_gold, "chest")
	_s.notify_quest_event("open_chests", chest_id, 1)
	return out


func _resolve_entry_type(entry_type: String, entry_id: String) -> String:
	var clean: String = entry_type.strip_edges().to_lower()
	if clean in ["material", "consumable", "tactical", "pouch"]:
		return "item"
	if clean in ["equipment", "gem", "item"]:
		return clean
	if _s._equipment_db.has(entry_id):
		return "equipment"
	if _s._chime_gems_db.has(entry_id):
		return "gem"
	if _s._items_db.has(entry_id):
		return "item"
	return clean


func _get_entry_def_by_type(resolved_type: String, entry_id: String) -> Dictionary:
	match resolved_type:
		"equipment":
			return _s._equipment_db.get(entry_id, {}) as Dictionary
		"gem":
			return _s._chime_gems_db.get(entry_id, {}) as Dictionary
		"item":
			return _s._items_db.get(entry_id, {}) as Dictionary
		_:
			return {}
