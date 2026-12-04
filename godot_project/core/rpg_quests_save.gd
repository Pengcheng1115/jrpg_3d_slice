extends RefCounted

## Helper for RPGState: chest_rewards/quests/waystones DB loading,
## quest state machine, gather/monster quest hooks, waystone registry,
## v1/v2/v3 save/load with atomic .tmp -> .bak -> target writes, and diagnostics.

var _s: Node = null


func _init(owner_state: Node) -> void:
	_s = owner_state


# ============================================================================
# Quest / Chest / Waystone Table Initialization
# ============================================================================

func load_tables() -> void:
	var raw_chests: Variant = _s._db.get("chest_rewards", {})
	_s._chest_rewards_db = (raw_chests as Dictionary).duplicate(true) if (raw_chests is Dictionary) else {}
	for ch_v: Variant in _s._chest_rewards_db.values():
		if ch_v is Dictionary:
			var ch_d: Dictionary = ch_v as Dictionary
			if ch_d.has("zone_zh"):
				ch_d["zone_zh"] = _s._sanitize_zh_display_text(String(ch_d["zone_zh"]))

	var raw_quests: Variant = _s._db.get("quests", {})
	_s._quests_db = (raw_quests as Dictionary).duplicate(true) if (raw_quests is Dictionary) else {}
	for q_v: Variant in _s._quests_db.values():
		if q_v is Dictionary:
			var q_d: Dictionary = q_v as Dictionary
			for k_q: String in ["desc_zh", "title_zh"]:
				if q_d.has(k_q):
					q_d[k_q] = _s._sanitize_zh_display_text(String(q_d[k_q]))
			var objs_v: Variant = q_d.get("objectives", null)
			if objs_v is Array:
				for obj_item: Variant in (objs_v as Array):
					if obj_item is Dictionary:
						var od: Dictionary = obj_item as Dictionary
						if od.has("label_zh"):
							od["label_zh"] = _s._sanitize_zh_display_text(String(od["label_zh"]))

	var new_order: Array[String] = []
	for mq_id: String in _s.R40_MAIN_CHAIN_ORDER:
		if _s._quests_db.has(mq_id) and not new_order.has(mq_id):
			new_order.append(mq_id)
	var extra_mains: Array[String] = []
	var side_keys: Array[String] = []
	for q_var: Variant in _s._quests_db.keys():
		var qid: String = str(q_var)
		if new_order.has(qid):
			continue
		var qdef: Dictionary = _s._quests_db[qid] as Dictionary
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
	_s._quest_order = new_order

	var raw_ws: Variant = _s._db.get("waystones", {})
	_s._waystones_db = (raw_ws as Dictionary).duplicate(true) if (raw_ws is Dictionary) else {}
	_s._waystone_order.clear()
	for wid: String in _s.R40_WAYSTONE_ORDER:
		if _s._waystones_db.has(wid):
			_s._waystone_order.append(wid)
	var extra_ws: Array[String] = _s._sorted_dict_keys(_s._waystones_db)
	for ewid: String in extra_ws:
		if not _s._waystone_order.has(ewid):
			_s._waystone_order.append(ewid)


func clear_tables() -> void:
	_s._chest_rewards_db.clear()
	_s._quests_db.clear()
	_s._quest_order.clear()
	_s._waystones_db.clear()
	_s._waystone_order.clear()
	_s._discovered_waystones.clear()


func init_quest_state_for_new_game() -> void:
	_s._quest_states.clear()
	_s._quest_progress.clear()
	_s._tracked_quest_id = ""
	_s._gather_stats = {"total": 0, "items_total": 0, "by_kind": {}, "by_item": {}}
	_s._visited_world_gates.clear()

	if _s._quests_db.is_empty():
		return

	for qid: String in _s._quest_order:
		var qdef: Dictionary = _s._quests_db[qid] as Dictionary
		var prereq: String = String(qdef.get("prereq_quest_id", ""))
		if not prereq.is_empty():
			_s._quest_states[qid] = "locked"
		elif bool(qdef.get("auto_accept", false)):
			_s._quest_states[qid] = "active"
			_s._quest_progress[qid] = _make_blank_progress(qdef)
			if _s._tracked_quest_id.is_empty():
				_s._tracked_quest_id = qid
		else:
			_s._quest_states[qid] = "available"

	if _s._tracked_quest_id.is_empty() and _s._quests_db.has("q_main_windbell_journey"):
		var main_def: Dictionary = _s._quests_db["q_main_windbell_journey"] as Dictionary
		if String(main_def.get("prereq_quest_id", "")).is_empty():
			_s._quest_states["q_main_windbell_journey"] = "active"
			_s._quest_progress["q_main_windbell_journey"] = _make_blank_progress(main_def)
			_s._tracked_quest_id = "q_main_windbell_journey"

	_s.state_changed.emit("quests")
	_s.tracked_quest_changed.emit(get_tracked_quest_snapshot())


func init_r40_state_for_new_game() -> void:
	_s._wind_seal_stage = 0
	_s._ch1_stage = 0
	_s._ch1_flags.clear()
	_s._ch1_choices.clear()
	_s._ch1_completed = false
	_s._ch1_atmosphere_override = ""
	_s._kai_companion_active = false
	_s._ooc_idle_sec = 0.0
	_s._ooc_hp_frac.clear()
	_s._ooc_recovering = false
	_s._ooc_was_not_full = false

	_s._discovered_waystones.clear()
	for wid: String in _s._waystone_order:
		var wdef: Dictionary = _s._waystones_db[wid] as Dictionary
		_s._discovered_waystones[wid] = bool(wdef.get("unlocked_by_default", true))

	if _s._heroes.has("aren"):
		var aren: Dictionary = _s._heroes["aren"] as Dictionary
		var unl: Array[String] = _s._to_string_array(aren.get("unlocked_arts", []))
		if unl.has("art_aren_gale_flash"):
			unl.erase("art_aren_gale_flash")
			aren["unlocked_arts"] = unl
		var active: Array[String] = _s._to_string_array(aren.get("active_arts", ["", "", "", ""]))
		for i: int in range(active.size()):
			if active[i] == "art_aren_gale_flash":
				active[i] = ""
		aren["active_arts"] = active
		_s._rebuild_hero_modifiers("aren")
		var max_hp: int = _s._compute_stat_int("aren", "max_hp")
		aren["hp"] = clampi(int(aren.get("hp", max_hp)), 0, max_hp)

	init_quest_state_for_new_game()
	_s._full_hp_dirty = true
	_s.state_changed.emit("waystones")


# ============================================================================
# Quests & Landmarks
# ============================================================================

func get_quest_def(qid: String) -> Dictionary:
	return (_s._quests_db.get(qid, {}) as Dictionary).duplicate(true)


func get_quest_status(qid: String) -> String:
	if not _s._quests_db.has(qid):
		return ""
	return String(_s._quest_states.get(qid, "available"))


func get_quest_progress(qid: String) -> Dictionary:
	if not _s._quests_db.has(qid):
		return {}
	var qdef: Dictionary = _s._quests_db[qid] as Dictionary
	var st: String = String(_s._quest_states.get(qid, "available"))
	var prog_map: Dictionary = _s._quest_progress.get(qid, {}) as Dictionary
	var raw_objs: Array[Dictionary] = _s._to_dict_array(qdef.get("objectives", []))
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
				cur = maxi(cur, mini(tgt, _s._opened_chests.size()))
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

	var prereq: String = String(qdef.get("prereq_quest_id", ""))
	var prereq_title_zh: String = ""
	if not prereq.is_empty() and _s._quests_db.has(prereq):
		prereq_title_zh = String((_s._quests_db[prereq] as Dictionary).get("title_zh", prereq))
		if st == "locked":
			prog_label = "需先完成：%s" % prereq_title_zh

	var snap: Dictionary = {
		"quest_id": qid,
		"id": qid,
		"title_zh": String(qdef.get("title_zh", qid)),
		"quest_type": String(qdef.get("quest_type", "side")),
		"status": st,
		"is_tracked": (_s._tracked_quest_id == qid),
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
		"prereq_quest_id": prereq,
		"locked": (st == "locked"),
	}
	if not prereq_title_zh.is_empty():
		snap["prereq_title_zh"] = prereq_title_zh
	return snap


func get_all_quests_grouped() -> Dictionary:
	var ready_arr: Array[Dictionary] = []
	var active_arr: Array[Dictionary] = []
	var avail_arr: Array[Dictionary] = []
	var comp_arr: Array[Dictionary] = []

	for qid: String in _s._quest_order:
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
	if not _s._quests_db.has(qid):
		return {"ok": false, "reason": "unknown_quest", "quest_id": qid}
	var cur_st: String = get_quest_status(qid)
	if cur_st == "locked":
		var qdef_l: Dictionary = _s._quests_db[qid] as Dictionary
		var prereq: String = String(qdef_l.get("prereq_quest_id", ""))
		if not prereq.is_empty() and get_quest_status(prereq) != "completed":
			return {
				"ok": false,
				"reason": "prereq_locked",
				"quest_id": qid,
				"prereq_quest_id": prereq,
			}
		_s._quest_states[qid] = "available"
		cur_st = "available"
	if cur_st == "active" or cur_st == "ready":
		return {"ok": false, "reason": "already_active", "quest_id": qid, "status": cur_st}
	if cur_st == "completed":
		return {"ok": false, "reason": "already_completed", "quest_id": qid, "status": cur_st}

	var qdef: Dictionary = _s._quests_db[qid] as Dictionary
	var prog: Dictionary = _make_blank_progress(qdef)
	for obj: Dictionary in _s._to_dict_array(qdef.get("objectives", [])):
		if String(obj.get("kind", "")) == "open_chests":
			var oid: String = String(obj.get("id", ""))
			var tgt: int = maxi(1, int(obj.get("target_count", 1)))
			prog[oid] = mini(tgt, _s._opened_chests.size())

	_s._quest_states[qid] = "active"
	_s._quest_progress[qid] = prog
	_evaluate_quest_readiness(qid)

	var final_st: String = String(_s._quest_states[qid])
	if _s._tracked_quest_id.is_empty() or get_quest_status(_s._tracked_quest_id) == "completed":
		_s._tracked_quest_id = qid

	var title_zh: String = String(qdef.get("title_zh", qid))
	_s.quest_updated.emit(qid, final_st)
	_s.state_changed.emit("quests")
	if _s._tracked_quest_id == qid:
		_s.tracked_quest_changed.emit(get_tracked_quest_snapshot())
	_s.toast_requested.emit("接取任务：%s" % title_zh, "quest")

	return {
		"ok": true,
		"quest_id": qid,
		"status": final_st,
		"title_zh": title_zh,
		"progress": get_quest_progress(qid),
	}


func turnin_quest(qid: String) -> Dictionary:
	if not _s._quests_db.has(qid):
		return {"ok": false, "reason": "unknown_quest", "quest_id": qid}
	if String(_s._quest_states.get(qid, "")) == "active":
		_evaluate_quest_readiness(qid)

	var cur_st: String = get_quest_status(qid)
	if cur_st != "ready":
		var reason: String = "not_ready" if cur_st == "active" else ("already_completed" if cur_st == "completed" else "not_accepted")
		return {"ok": false, "reason": reason, "quest_id": qid, "status": cur_st}

	var qdef: Dictionary = _s._quests_db[qid] as Dictionary
	var rew: Dictionary = qdef.get("rewards", {}) as Dictionary
	var r_gold: int = maxi(0, int(rew.get("gold", 0)))
	var r_bexp: int = maxi(0, int(rew.get("bonus_exp", 0)))
	var granted_items: Array[Dictionary] = []
	var granted_equips: Array[String] = []
	var granted_gems: Array[String] = []

	if r_gold > 0:
		_s._gold += r_gold
	if r_bexp > 0:
		_s._bonus_exp_pool += r_bexp

	for ri: Dictionary in _s._to_dict_array(rew.get("items", [])):
		var iid: String = String(ri.get("item_id", ""))
		var iqty: int = maxi(1, int(ri.get("qty", 1)))
		if iid != "" and _s._items_db.has(iid):
			_s.add_item(iid, iqty)
			granted_items.append({"item_id": iid, "qty": iqty})

	for eq_v: Variant in (rew.get("equips", []) as Array):
		var eq_id: String = str(eq_v)
		if eq_id != "" and _s._equipment_db.has(eq_id):
			_s._inv_eco.grant_owned_equipment(eq_id, 1)
			granted_equips.append(eq_id)
	if not granted_equips.is_empty():
		_s.state_changed.emit("equipment")

	for gem_v: Variant in (rew.get("gems", []) as Array):
		var gid: String = str(gem_v)
		if gid != "" and _s._chime_gems_db.has(gid):
			_s._owned_gems[gid] = int(_s._owned_gems.get(gid, 0)) + 1
			granted_gems.append(gid)
	if not granted_gems.is_empty():
		_s.state_changed.emit("gems")

	_s._quest_states[qid] = "completed"
	if _s._tracked_quest_id == qid:
		_s._tracked_quest_id = _pick_next_tracked_quest(qid)

	var title_zh: String = String(qdef.get("title_zh", qid))
	_s.state_changed.emit("economy")
	_s.quest_updated.emit(qid, "completed")
	_s.state_changed.emit("quests")
	_s.tracked_quest_changed.emit(get_tracked_quest_snapshot())
	_s.toast_requested.emit("完成任务【%s】！获得 %dG" % [title_zh, r_gold], "quest")

	var res: Dictionary = {
		"ok": true,
		"quest_id": qid,
		"status": "completed",
		"title_zh": title_zh,
		"gold": r_gold,
		"bonus_exp": r_bexp,
		"items": granted_items,
		"equips": granted_equips,
		"gems": granted_gems,
		"next_tracked_quest_id": _s._tracked_quest_id,
	}

	var seal_stage: int = int(rew.get("wind_seal_stage", 0))
	if seal_stage > _s._wind_seal_stage:
		res["wind_seal_info"] = _s.unlock_wind_seal_stage(seal_stage)

	var activated_quests: Array[String] = []
	for dep_qid: String in _s._quest_order:
		var dep_def: Dictionary = _s._quests_db.get(dep_qid, {}) as Dictionary
		if String(dep_def.get("prereq_quest_id", "")) != qid:
			continue
		var dep_st: String = get_quest_status(dep_qid)
		if dep_st == "locked" or dep_st == "available":
			_s._quest_states[dep_qid] = "active"
			_s._quest_progress[dep_qid] = _make_blank_progress(dep_def)
			_evaluate_quest_readiness(dep_qid)
			var final_dep_st: String = String(_s._quest_states[dep_qid])
			activated_quests.append(dep_qid)
			_s._tracked_quest_id = dep_qid
			_s.quest_updated.emit(dep_qid, final_dep_st)
			_s.toast_requested.emit("开启主线任务：%s" % String(dep_def.get("title_zh", dep_qid)), "quest")

	if not activated_quests.is_empty():
		_s.state_changed.emit("quests")
		_s.tracked_quest_changed.emit(get_tracked_quest_snapshot())

	res["activated_quests"] = activated_quests
	res["next_tracked_quest_id"] = _s._tracked_quest_id
	return res


func set_tracked_quest(qid: String) -> bool:
	if qid != "":
		if not _s._quests_db.has(qid) or get_quest_status(qid) == "completed":
			return false
	if _s._tracked_quest_id == qid:
		return true
	_s._tracked_quest_id = qid
	_s.state_changed.emit("quests")
	_s.tracked_quest_changed.emit(get_tracked_quest_snapshot())
	return true


func get_tracked_quest_snapshot() -> Dictionary:
	var use_ch1_tracker: bool = (
		not _s._ch1_completed
		and (_s._tracked_quest_id.is_empty() or _s._tracked_quest_id.begins_with("q_main_"))
	) or (_s._ch1_completed and _s._tracked_quest_id.is_empty())
	if use_ch1_tracker and _s.has_method("get_ch1_objective_hint"):
		var hint: Dictionary = _s.get_ch1_objective_hint()
		var tpos: Vector3 = hint.get("target_pos", Vector3.ZERO) as Vector3
		var zone_zh: String = String(hint.get("zone", ""))
		var wp_xz: Array = [tpos.x, tpos.z]
		var obj_cur: int = clampi(_s._ch1_stage, 0, 8)
		var qid_out: String = _s._tracked_quest_id if not _s._tracked_quest_id.is_empty() else "q_main_ch1_story"
		return {
			"has_quest": true,
			"quest_id": qid_out,
			"id": qid_out,
			"title_zh": String(hint.get("title", "第一章主线")),
			"quest_type": "main",
			"is_main": true,
			"status": "completed" if _s._ch1_completed else "active",
			"is_tracked": true,
			"desc_zh": String(hint.get("summary", "")),
			"location_zh": zone_zh,
			"progress_label": "%s · 已完结" % zone_zh if _s._ch1_completed else zone_zh,
			"waypoint_xz": wp_xz,
			"waypoint_label_zh": zone_zh,
			"objectives": [{
				"id": String(hint.get("scene_id", "C1_DONE")),
				"kind": "story",
				"cur": obj_cur,
				"target": 8,
				"done": _s._ch1_completed,
				"label_zh": String(hint.get("summary", "")),
				"waypoint_xz": wp_xz,
				"waypoint_label_zh": zone_zh,
			}],
			"completed_objectives": obj_cur,
			"total_objectives": 8,
			"turnin_npc_id": "",
			"turnin_name_zh": "",
			"ch1_stage": _s._ch1_stage,
			"ch1_scene_id": String(hint.get("scene_id", "")),
		}

	if _s._tracked_quest_id.is_empty() or not _s._quests_db.has(_s._tracked_quest_id):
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
	var snap: Dictionary = get_quest_progress(_s._tracked_quest_id)
	snap["has_quest"] = true
	return snap


func notify_quest_event(event_kind: String, key: String = "", amount: int = 1) -> Array[String]:
	var newly_ready: Array[String] = []
	if amount <= 0 or event_kind.is_empty():
		return newly_ready

	if event_kind == "visit_world_gate" and not key.is_empty() and not _s._visited_world_gates.has(key):
		_s._visited_world_gates.append(key)

	var any_changed: bool = false
	var tracked_changed: bool = false

	for qid: String in _s._quest_order:
		if String(_s._quest_states.get(qid, "available")) != "active":
			continue
		var qdef: Dictionary = _s._quests_db[qid] as Dictionary
		var prog: Dictionary = _s._quest_progress.get(qid, {}) as Dictionary
		var objs: Array[Dictionary] = _s._to_dict_array(qdef.get("objectives", []))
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
					next_val = mini(tgt, maxi(next_val, _s._opened_chests.size()))
				if next_val != cur:
					prog[oid] = next_val
					q_progressed = true

		if q_progressed:
			_s._quest_progress[qid] = prog
			any_changed = true
			if _evaluate_quest_readiness(qid):
				newly_ready.append(qid)
				_s.quest_updated.emit(qid, "ready")
				_s.toast_requested.emit("任务达成可交付：%s" % String(qdef.get("title_zh", qid)), "quest")
			else:
				_s.quest_updated.emit(qid, "active")
			if _s._tracked_quest_id == qid:
				tracked_changed = true

	if any_changed:
		_s.state_changed.emit("quests")
	if tracked_changed:
		_s.tracked_quest_changed.emit(get_tracked_quest_snapshot())

	return newly_ready


func get_npc_quest_status(npc_id: String) -> Dictionary:
	if npc_id.is_empty():
		return {"badge": "none", "quest_id": "", "title_zh": ""}

	for qid: String in _s._quest_order:
		var qdef: Dictionary = _s._quests_db[qid] as Dictionary
		if String(qdef.get("turnin_npc_id", "")) == npc_id and get_quest_status(qid) == "ready":
			return {"badge": "turnin", "quest_id": qid, "title_zh": String(qdef.get("title_zh", qid))}

	for qid: String in _s._quest_order:
		var qdef: Dictionary = _s._quests_db[qid] as Dictionary
		if String(qdef.get("giver_npc_id", "")) == npc_id and get_quest_status(qid) == "available":
			return {"badge": "accept", "quest_id": qid, "title_zh": String(qdef.get("title_zh", qid))}

	for qid: String in _s._quest_order:
		var qdef: Dictionary = _s._quests_db[qid] as Dictionary
		if (String(qdef.get("turnin_npc_id", "")) == npc_id or String(qdef.get("giver_npc_id", "")) == npc_id) and get_quest_status(qid) == "active":
			return {"badge": "progress", "quest_id": qid, "title_zh": String(qdef.get("title_zh", qid))}

	return {"badge": "none", "quest_id": "", "title_zh": ""}


func record_gather_stat(kind: String, item_id: String, qty: int) -> void:
	var eff_qty: int = maxi(1, qty)
	_s._gather_stats["total"] = int(_s._gather_stats.get("total", 0)) + 1
	_s._gather_stats["items_total"] = int(_s._gather_stats.get("items_total", 0)) + eff_qty

	var by_kind: Dictionary = _s._gather_stats.get("by_kind", {}) as Dictionary
	if not kind.is_empty():
		by_kind[kind] = int(by_kind.get(kind, 0)) + 1
	_s._gather_stats["by_kind"] = by_kind

	var by_item: Dictionary = _s._gather_stats.get("by_item", {}) as Dictionary
	if not item_id.is_empty():
		by_item[item_id] = int(by_item.get(item_id, 0)) + eff_qty
	_s._gather_stats["by_item"] = by_item

	notify_quest_event("gather_any", kind, 1)
	if not kind.is_empty():
		notify_quest_event("gather_kind", kind, 1)
	if not item_id.is_empty():
		notify_quest_event("gather_item", item_id, eff_qty)
	_s.state_changed.emit("gather")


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
# 7-Hub Waystone Fast-Travel Registry
# ============================================================================

func get_waystones() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for wid: String in _s._waystone_order:
		var wdef: Dictionary = (_s._waystones_db.get(wid, {}) as Dictionary).duplicate(true)
		if wdef.is_empty():
			continue
		var unlocked: bool = bool(_s._discovered_waystones.get(wid, bool(wdef.get("unlocked_by_default", true))))
		wdef["id"] = wid
		wdef["unlocked"] = unlocked
		wdef["discovered"] = unlocked
		out.append(wdef)
	return out


func discover_waystone(wid: String) -> bool:
	if not _s._waystones_db.has(wid):
		return false
	if not bool(_s._discovered_waystones.get(wid, false)):
		_s._discovered_waystones[wid] = true
		var wdef: Dictionary = _s._waystones_db[wid] as Dictionary
		_s.toast_requested.emit("发现传世路碑：%s" % String(wdef.get("name_zh", wid)), "waystone")
		_s.state_changed.emit("waystones")
	return true


# ============================================================================
# Crash-Safe Atomic Save / Load (Supports v1, v2, and v3)
# ============================================================================

func capture_state() -> Dictionary:
	var heroes_out: Dictionary = {}
	for hid: String in _s._hero_order:
		var hero: Dictionary = _s._heroes[hid] as Dictionary
		heroes_out[hid] = {
			"level": int(hero.get("level", 1)),
			"exp": int(hero.get("exp", 0)),
			"wp": int(hero.get("wp", 0)),
			"sp": int(hero.get("sp", 0)),
			"hp": int(hero.get("hp", 1)),
			"free_potential_pts": int(hero.get("free_potential_pts", 0)),
			"allocated_potential": (hero.get("allocated_potential", {}) as Dictionary).duplicate(true),
			"equipped": (hero.get("equipped", {}) as Dictionary).duplicate(true),
			"gems": _s._to_string_array(hero.get("gems", ["", ""])),
			"active_arts": _s._to_string_array(hero.get("active_arts", ["", "", "", ""])),
			"talent_art": String(hero.get("talent_art", "")),
			"unlocked_arts": _s._to_string_array(hero.get("unlocked_arts", [])),
			"art_levels": (hero.get("art_levels", {}) as Dictionary).duplicate(true),
			"unlocked_passives": _s._to_string_array(hero.get("unlocked_passives", [])),
		}

	var pouch_out: Array[Dictionary] = []
	for ps: Dictionary in _s._pouch_slots:
		pouch_out.append({
			"item_id": String(ps.get("item_id", "")),
			"remaining_sec": float(ps.get("remaining_sec", 0.0)),
			"duration_sec": float(ps.get("duration_sec", 0.0)),
		})

	return {
		"version": _s.R40_SAVE_VERSION,
		"gold": _s._gold,
		"bonus_exp_pool": _s._bonus_exp_pool,
		"active_squad": _s._active_squad.duplicate(),
		"leader_id": _s._leader_id,
		"heroes": heroes_out,
		"owned_equipment": _s._owned_equipment.duplicate(true),
		"owned_gems": _s._owned_gems.duplicate(true),
		"inventory": _s._inventory.duplicate(true),
		"pouch_slots": pouch_out,
		"quick_items": _s._quick_items.duplicate(),
		"opened_chests": _s._opened_chests.duplicate(true),
		"saved_at_unix": int(Time.get_unix_time_from_system()),
		"quest_states": _s._quest_states.duplicate(true),
		"quest_progress": _s._quest_progress.duplicate(true),
		"tracked_quest_id": _s._tracked_quest_id,
		"gather_stats": _s._gather_stats.duplicate(true),
		"visited_world_gates": _s._visited_world_gates.duplicate(),
		"wind_seal_stage": _s._wind_seal_stage,
		"discovered_waystones": _s._discovered_waystones.duplicate(true),
		"ch1_stage": _s._ch1_stage,
		"ch1_flags": _s._ch1_flags.duplicate(true),
		"ch1_choices": _s._ch1_choices.duplicate(true),
		"ch1_completed": _s._ch1_completed,
		"ch1_atmosphere_override": _s._ch1_atmosphere_override,
		"kai_companion_active": _s._kai_companion_active,
	}


func apply_state(data: Dictionary) -> bool:
	if data.is_empty():
		return false
	var ver: int = int(data.get("version", 0))
	if ver <= 0 or ver > _s.R40_SAVE_VERSION:
		return false
	if not (data.get("heroes", null) is Dictionary):
		return false

	_s.reset_new_game()

	_s._gold = maxi(0, int(data.get("gold", _s._gold)))
	_s._bonus_exp_pool = maxi(0, int(data.get("bonus_exp_pool", 0)))

	_s._owned_equipment.clear()
	var saved_owned_eq: Dictionary = data.get("owned_equipment", {}) as Dictionary
	for eq_var: Variant in saved_owned_eq.keys():
		var eq_id: String = String(eq_var)
		if not _s._equipment_db.has(eq_id):
			continue
		var entry: Dictionary = saved_owned_eq[eq_var] as Dictionary
		var cnt: int = maxi(0, int(entry.get("count", 0)))
		var max_enh: int = int((_s._equipment_db[eq_id] as Dictionary).get("max_enhance", 5))
		var enh: int = clampi(int(entry.get("enhance_lv", 0)), 0, max_enh)
		if cnt > 0:
			_s._owned_equipment[eq_id] = {"count": cnt, "enhance_lv": enh}

	_s._owned_gems.clear()
	var saved_gems: Dictionary = data.get("owned_gems", {}) as Dictionary
	for g_var: Variant in saved_gems.keys():
		var gid: String = String(g_var)
		if _s._chime_gems_db.has(gid):
			var gcnt: int = maxi(0, int(saved_gems[g_var]))
			if gcnt > 0:
				_s._owned_gems[gid] = gcnt

	_s._inventory.clear()
	var saved_inv: Dictionary = data.get("inventory", {}) as Dictionary
	for i_var: Variant in saved_inv.keys():
		var iid: String = String(i_var)
		if _s._items_db.has(iid):
			var icnt: int = maxi(0, int(saved_inv[i_var]))
			if icnt > 0:
				_s._inventory[iid] = icnt

	_s._opened_chests.clear()
	var saved_chests: Dictionary = data.get("opened_chests", {}) as Dictionary
	for c_var: Variant in saved_chests.keys():
		if bool(saved_chests[c_var]):
			_s._opened_chests[String(c_var)] = true

	var saved_pouch: Array[Dictionary] = _s._to_dict_array(data.get("pouch_slots", []))
	for idx: int in range(_s.MAX_POUCH_SLOTS):
		if idx < saved_pouch.size():
			var sp_entry: Dictionary = saved_pouch[idx] as Dictionary
			var iid: String = String(sp_entry.get("item_id", ""))
			var rem: float = float(sp_entry.get("remaining_sec", 0.0))
			if iid != "" and rem > 0.0 and _s._items_db.has(iid):
				var idef: Dictionary = _s._items_db[iid] as Dictionary
				_s._pouch_slots[idx] = {
					"item_id": iid,
					"name_zh": String(idef.get("name_zh", iid)),
					"remaining_sec": rem,
					"duration_sec": maxf(rem, float(sp_entry.get("duration_sec", rem))),
					"mods": _s._to_dict_array(idef.get("pouch_mods", [])),
				}
				continue
		_s._pouch_slots[idx] = {"item_id": "", "name_zh": "", "remaining_sec": 0.0, "duration_sec": 0.0, "mods": []}

	var saved_quick: Array[String] = _s._to_string_array(data.get("quick_items", []))
	for idx: int in range(_s.MAX_QUICK_ITEMS):
		var qid: String = saved_quick[idx] if idx < saved_quick.size() else ""
		_s._quick_items[idx] = qid if (qid == "" or _s._items_db.has(qid)) else ""

	var saved_heroes: Dictionary = data.get("heroes", {}) as Dictionary
	for hid: String in _s._hero_order:
		if not saved_heroes.has(hid):
			continue
		var sh: Dictionary = saved_heroes[hid] as Dictionary
		var hero: Dictionary = _s._heroes[hid] as Dictionary
		hero["level"] = clampi(int(sh.get("level", 1)), 1, _s._level_cap)
		hero["exp"] = maxi(0, int(sh.get("exp", 0)))
		hero["wp"] = maxi(0, int(sh.get("wp", 0)))
		hero["sp"] = maxi(0, int(sh.get("sp", 0)))
		hero["free_potential_pts"] = maxi(0, int(sh.get("free_potential_pts", 0)))

		var pot: Dictionary = {}
		var sh_pot: Dictionary = sh.get("allocated_potential", {}) as Dictionary
		for pstat: String in _s.POTENTIAL_STATS:
			pot[pstat] = maxi(0, int(sh_pot.get(pstat, 0)))
		hero["allocated_potential"] = pot

		var eq_map: Dictionary = {}
		var sh_eq: Dictionary = sh.get("equipped", {}) as Dictionary
		for slot: String in _s._equip_slots:
			var eq_id: String = String(sh_eq.get(slot, ""))
			if eq_id != "" and _s._equipment_db.has(eq_id) and _s._owned_equipment.has(eq_id):
				eq_map[slot] = eq_id
			else:
				eq_map[slot] = ""
		hero["equipped"] = eq_map

		var gem_arr: Array[String] = ["", ""]
		var sh_gems: Array[String] = _s._to_string_array(sh.get("gems", []))
		for g_idx: int in range(mini(_s.MAX_GEM_SLOTS, sh_gems.size())):
			var gid: String = sh_gems[g_idx]
			if gid != "" and _s._chime_gems_db.has(gid) and int(_s._owned_gems.get(gid, 0)) > 0:
				gem_arr[g_idx] = gid
		hero["gems"] = gem_arr

		var sh_arts: Array[String] = _s._to_string_array(sh.get("active_arts", []))
		var arts_arr: Array[String] = ["", "", "", ""]
		for a_idx: int in range(mini(_s.MAX_ACTIVE_ARTS, sh_arts.size())):
			var aid: String = sh_arts[a_idx]
			if aid != "" and _s._arts_db.has(aid):
				arts_arr[a_idx] = aid
		hero["active_arts"] = arts_arr

		var talent_id: String = String(sh.get("talent_art", hero.get("talent_art", "")))
		if talent_id != "" and _s._arts_db.has(talent_id):
			hero["talent_art"] = talent_id

		var unlocked_arts: Array[String] = []
		for aid: String in _s._to_string_array(sh.get("unlocked_arts", [])):
			if _s._arts_db.has(aid) and not unlocked_arts.has(aid):
				unlocked_arts.append(aid)
		hero["unlocked_arts"] = unlocked_arts

		var art_lvs: Dictionary = {}
		var sh_art_lvs: Dictionary = sh.get("art_levels", {}) as Dictionary
		for a_var: Variant in sh_art_lvs.keys():
			var aid: String = String(a_var)
			if _s._arts_db.has(aid):
				art_lvs[aid] = clampi(int(sh_art_lvs[a_var]), 1, 5)
		hero["art_levels"] = art_lvs

		var unlocked_passives: Array[String] = []
		for nid: String in _s._to_string_array(sh.get("unlocked_passives", [])):
			if not _s._find_passive_node(hid, nid).is_empty() and not unlocked_passives.has(nid):
				unlocked_passives.append(nid)
		hero["unlocked_passives"] = unlocked_passives

		_s._rebuild_hero_modifiers(hid)
		var max_hp: int = _s._compute_stat_int(hid, "max_hp")
		hero["hp"] = clampi(int(sh.get("hp", max_hp)), 0, max_hp)

	var saved_squad: Array[String] = _s._to_string_array(data.get("active_squad", []))
	if saved_squad.size() == _s.MAX_ACTIVE_SQUAD:
		_s.set_active_squad(saved_squad)
	var saved_leader: String = String(data.get("leader_id", _s._leader_id))
	if _s._active_squad.has(saved_leader):
		_s._leader_id = saved_leader

	_s.state_changed.emit("save")

	if data.has("quest_states") and (data.get("quest_states") is Dictionary):
		var saved_qs: Dictionary = data.get("quest_states", {}) as Dictionary
		var saved_qp: Dictionary = data.get("quest_progress", {}) as Dictionary
		_s._quest_states.clear()
		_s._quest_progress.clear()
		for qid: String in _s._quest_order:
			var qdef: Dictionary = _s._quests_db[qid] as Dictionary
			var st: String = str(saved_qs.get(qid, "available"))
			if not (st in ["available", "active", "ready", "completed", "locked"]):
				st = "available"
			_s._quest_states[qid] = st
			if st == "active" or st == "ready":
				var blank: Dictionary = _make_blank_progress(qdef)
				var raw_p: Variant = saved_qp.get(qid, {})
				if raw_p is Dictionary:
					var sp_dict: Dictionary = raw_p as Dictionary
					for oid_v: Variant in blank.keys():
						var oid: String = str(oid_v)
						blank[oid] = maxi(0, int(sp_dict.get(oid, 0)))
				_s._quest_progress[qid] = blank
				if st == "active":
					_evaluate_quest_readiness(qid)

		for qid: String in _s._quest_order:
			var qdef: Dictionary = _s._quests_db[qid] as Dictionary
			var prereq: String = String(qdef.get("prereq_quest_id", ""))
			if saved_qs.has(qid):
				if str(saved_qs[qid]) == "locked":
					_s._quest_states[qid] = "locked"
					_s._quest_progress.erase(qid)
			elif not prereq.is_empty():
				if get_quest_status(prereq) == "completed" and String(qdef.get("quest_type", "side")) == "main":
					_s._quest_states[qid] = "active"
					_s._quest_progress[qid] = _make_blank_progress(qdef)
				else:
					_s._quest_states[qid] = "locked"
					_s._quest_progress.erase(qid)

		var saved_tracked: String = str(data.get("tracked_quest_id", ""))
		if not saved_tracked.is_empty() and _s._quests_db.has(saved_tracked) and not (get_quest_status(saved_tracked) in ["completed", "locked"]):
			_s._tracked_quest_id = saved_tracked
		else:
			_s._tracked_quest_id = _pick_next_tracked_quest("")
	else:
		init_quest_state_for_new_game()

	var raw_gs: Variant = data.get("gather_stats", null)
	if raw_gs is Dictionary:
		var gs_d: Dictionary = raw_gs as Dictionary
		_s._gather_stats = {
			"total": maxi(0, int(gs_d.get("total", 0))),
			"items_total": maxi(0, int(gs_d.get("items_total", 0))),
			"by_kind": (gs_d.get("by_kind", {}) as Dictionary).duplicate(true) if (gs_d.get("by_kind") is Dictionary) else {},
			"by_item": (gs_d.get("by_item", {}) as Dictionary).duplicate(true) if (gs_d.get("by_item") is Dictionary) else {},
		}

	_s._visited_world_gates = _s._to_string_array(data.get("visited_world_gates", []))
	_s._wind_seal_stage = maxi(0, int(data.get("wind_seal_stage", 0)))

	# Backward-compatible R43 Chapter 1 Story State (safe defaults for R41/R42 saves)
	_s._ch1_stage = clampi(int(data.get("ch1_stage", 0)), 0, 8)
	var raw_ch1_flags: Variant = data.get("ch1_flags", {})
	_s._ch1_flags = (raw_ch1_flags as Dictionary).duplicate(true) if (raw_ch1_flags is Dictionary) else {}
	var raw_ch1_choices: Variant = data.get("ch1_choices", {})
	_s._ch1_choices = (raw_ch1_choices as Dictionary).duplicate(true) if (raw_ch1_choices is Dictionary) else {}
	_s._ch1_completed = bool(data.get("ch1_completed", _s._ch1_stage >= 8))
	if _s._ch1_completed and _s._ch1_stage < 8:
		_s._ch1_stage = 8
	var raw_atmo: String = str(data.get("ch1_atmosphere_override", "")).strip_edges().to_lower()
	_s._ch1_atmosphere_override = raw_atmo if (raw_atmo in ["", "day", "warm_night", "dawn_mist"]) else ""
	_s._kai_companion_active = bool(data.get("kai_companion_active", false))

	_s._discovered_waystones.clear()
	var saved_ws: Variant = data.get("discovered_waystones", {})
	var saved_ws_dict: Dictionary = saved_ws as Dictionary if (saved_ws is Dictionary) else {}
	for wid: String in _s._waystone_order:
		var wdef: Dictionary = _s._waystones_db[wid] as Dictionary
		var def_unl: bool = bool(wdef.get("unlocked_by_default", true))
		_s._discovered_waystones[wid] = def_unl or bool(saved_ws_dict.get(wid, false))

	if _s._heroes.has("aren"):
		var aren: Dictionary = _s._heroes["aren"] as Dictionary
		var old_hp: int = int(aren.get("hp", 1))
		var unl: Array[String] = _s._to_string_array(aren.get("unlocked_arts", []))
		if _s._wind_seal_stage >= 1 and _s._arts_db.has("art_aren_gale_flash"):
			if not unl.has("art_aren_gale_flash"):
				unl.append("art_aren_gale_flash")
				aren["unlocked_arts"] = unl
			var art_lvs: Dictionary = aren.get("art_levels", {}) as Dictionary
			if not art_lvs.has("art_aren_gale_flash"):
				art_lvs["art_aren_gale_flash"] = 1
				aren["art_levels"] = art_lvs
		elif _s._wind_seal_stage < 1 and unl.has("art_aren_gale_flash"):
			unl.erase("art_aren_gale_flash")
			aren["unlocked_arts"] = unl
		_s._rebuild_hero_modifiers("aren")
		var max_hp: int = _s._compute_stat_int("aren", "max_hp")
		aren["hp"] = clampi(old_hp, 0, max_hp)

	_s._ooc_idle_sec = 0.0
	_s._ooc_hp_frac.clear()
	_s._ooc_recovering = false
	_s._full_hp_dirty = true
	_s._ooc_was_not_full = not _s.is_party_full_hp()

	_s.state_changed.emit("quests")
	_s.state_changed.emit("waystones")
	_s.state_changed.emit("wind_seal")
	_s.state_changed.emit("ch1_story")
	_s.state_changed.emit("atmosphere")
	_s.state_changed.emit("save")
	_s.tracked_quest_changed.emit(get_tracked_quest_snapshot())
	return true


func save_atomic(path: String = "user://windbell_r35_save_0.json") -> Error:
	var abs_path: String = _s._resolve_fs_path(path)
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
		var abs_p: String = _s._resolve_fs_path(candidates[idx])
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
		if ver <= 0 or ver > _s.R40_SAVE_VERSION:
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
# Internal Quest Helpers & Diagnostics
# ============================================================================

func _make_blank_progress(qdef: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for obj: Dictionary in _s._to_dict_array(qdef.get("objectives", [])):
		var oid: String = String(obj.get("id", ""))
		if not oid.is_empty():
			out[oid] = 0
	return out


func _does_objective_match(obj: Dictionary, event_kind: String, key: String) -> bool:
	if _match_kind_and_target(String(obj.get("kind", "")), String(obj.get("target_id", "")), event_kind, key):
		return true
	var alt_v: Variant = obj.get("alt_event", null)
	if alt_v is Dictionary:
		var alt_d: Dictionary = alt_v as Dictionary
		return _match_kind_and_target(String(alt_d.get("kind", "")), String(alt_d.get("target_id", "")), event_kind, key)
	return false


func _match_kind_and_target(kind_str: String, tgt: String, event_kind: String, key: String) -> bool:
	if kind_str != event_kind:
		return false
	if tgt.is_empty():
		return true
	if tgt.contains("|"):
		for part: String in tgt.split("|"):
			if part == key:
				return true
		return false
	return tgt == key


func _evaluate_quest_readiness(qid: String) -> bool:
	if not _s._quests_db.has(qid) or String(_s._quest_states.get(qid, "")) != "active":
		return false
	var qdef: Dictionary = _s._quests_db[qid] as Dictionary
	var prog: Dictionary = _s._quest_progress.get(qid, {}) as Dictionary
	var objs: Array[Dictionary] = _s._to_dict_array(qdef.get("objectives", []))
	if objs.is_empty():
		return false
	for obj: Dictionary in objs:
		var oid: String = String(obj.get("id", ""))
		var tgt: int = maxi(1, int(obj.get("target_count", 1)))
		var cur: int = int(prog.get(oid, 0))
		if String(obj.get("kind", "")) == "open_chests":
			cur = maxi(cur, mini(tgt, _s._opened_chests.size()))
		if cur < tgt:
			return false
	_s._quest_states[qid] = "ready"
	return true


func _pick_next_tracked_quest(exclude_qid: String) -> String:
	for st_target: String in ["ready", "active"]:
		for qid: String in _s._quest_order:
			if qid == exclude_qid:
				continue
			if String(_s._quest_states.get(qid, "")) == st_target:
				return qid
	return ""


func get_r40_state_diagnostics() -> Dictionary:
	var grouped: Dictionary = get_all_quests_grouped()
	var locked_cnt: int = 0
	for qid: String in _s._quest_order:
		if get_quest_status(qid) == "locked":
			locked_cnt += 1
	var unlocked_ws: int = 0
	for wid: String in _s._waystone_order:
		if bool(_s._discovered_waystones.get(wid, false)):
			unlocked_ws += 1
	return {
		"schema_version": String(_s._db.get("schema_version", "")),
		"save_version": _s.R40_SAVE_VERSION,
		"items_count": _s._items_db.size(),
		"equipment_count": _s._equipment_db.size(),
		"gems_count": _s._chime_gems_db.size(),
		"recipes_count": _s._alchemy_recipes_db.size(),
		"chests_count": _s._chest_rewards_db.size(),
		"enemies_count": _s._enemies_db.size(),
		"quests_count": _s._quests_db.size(),
		"quests_locked": locked_cnt,
		"quests_active": (grouped.get("active", []) as Array).size(),
		"quests_ready": (grouped.get("ready", []) as Array).size(),
		"quests_completed": (grouped.get("completed", []) as Array).size(),
		"waystones_total": _s._waystone_order.size(),
		"waystones_unlocked": unlocked_ws,
		"wind_seal_stage": _s._wind_seal_stage,
		"aren_gale_flash_unlocked": _s._to_string_array((_s._heroes.get("aren", {}) as Dictionary).get("unlocked_arts", [])).has("art_aren_gale_flash"),
		"ch1_stage": _s._ch1_stage,
		"ch1_completed": _s._ch1_completed,
		"kai_companion_active": _s._kai_companion_active,
		"ch1_atmosphere_override": _s._ch1_atmosphere_override,
		"ch1_flags_count": _s._ch1_flags.size(),
		"ch1_choices_count": _s._ch1_choices.size(),
		"party_full_hp": _s.is_party_full_hp(),
		"ooc_recovering": _s._ooc_recovering,
		"ooc_idle_sec": snappedf(_s._ooc_idle_sec, 0.01),
		"ooc_delay_sec": float(_s._combat_config.get("out_of_combat_regen_delay_sec", _s.R40_OOC_DEFAULT_DELAY_SEC)),
		"ooc_hp_pct_per_sec": float(_s._combat_config.get("out_of_combat_hp_pct_per_sec", _s.R40_OOC_DEFAULT_HP_PCT_PER_SEC)),
		"post_combat_revive_hp_pct": float(_s._combat_config.get("post_combat_revive_hp_pct", _s.R40_POST_COMBAT_REVIVE_PCT)),
	}
