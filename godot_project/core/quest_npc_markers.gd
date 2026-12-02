extends Node3D
class_name QuestNpcMarkers

## Floating 3D Billboard Quest Badges above NPC heads.
## - Scans `interaction_mgr.spawned_npcs` (with fallback check for `npc_records` / `npcs`).
## - Queries `RPGState.get_npc_quest_status(npc_id)` and renders crisp 3D badges:
##     * "accept"   -> Gold `!` (#FFE058)
##     * "turnin"   -> Gold `?` (#FFE058)
##     * "progress" -> Silver-White `?` (#EAF3FB)
##     * "none"     -> hidden
## - Positioned cleanly at `y + 2.25m` above NPC foot origin with `cast_shadow = OFF`,
##   `gi_mode = DISABLED`, and gentle sine bob animation.

const BADGE_BASE_Y: float = 2.25
const BADGE_BOB_AMP: float = 0.065
const BADGE_BOB_SPEED: float = 3.2
const FONT_NUM_BOLD_PATH: String = "res://assets/fonts/round5_ui/Bitter-ExtraBold.ttf"
const FONT_MED_PATH: String = "res://assets/fonts/round5_ui/LXGWWenKaiGB-Medium.ttf"

const COL_GOLD_BADGE: Color = Color("#FFE058")
const COL_GOLD_OUTLINE: Color = Color("#3D2408")
const COL_SILVER_BADGE: Color = Color("#EAF4FC")
const COL_SILVER_OUTLINE: Color = Color("#1D3954")

var _root: Node3D = null
var _rpg: Node = null
var _badge_font: Font = null

var _npc_badges: Dictionary = {} # npc_id -> { "id": String, "label": Label3D, "anchor": Node3D, "phase": float, "badge": String }


func setup(root: Node3D, rpg_state: Node) -> void:
	if _rpg != null and is_instance_valid(_rpg):
		if _rpg.has_signal("quest_updated") and _rpg.is_connected("quest_updated", Callable(self, "_on_quest_updated")):
			_rpg.disconnect("quest_updated", Callable(self, "_on_quest_updated"))
		if _rpg.has_signal("state_changed") and _rpg.is_connected("state_changed", Callable(self, "_on_rpg_state_changed")):
			_rpg.disconnect("state_changed", Callable(self, "_on_rpg_state_changed"))

	_root = root
	_rpg = rpg_state
	_load_badge_font()

	if _rpg != null:
		if _rpg.has_signal("quest_updated") and not _rpg.is_connected("quest_updated", Callable(self, "_on_quest_updated")):
			_rpg.connect("quest_updated", Callable(self, "_on_quest_updated"))
		if _rpg.has_signal("state_changed") and not _rpg.is_connected("state_changed", Callable(self, "_on_rpg_state_changed")):
			_rpg.connect("state_changed", Callable(self, "_on_rpg_state_changed"))


func _load_badge_font() -> void:
	if _badge_font != null:
		return
	if ResourceLoader.exists(FONT_NUM_BOLD_PATH):
		_badge_font = ResourceLoader.load(FONT_NUM_BOLD_PATH) as Font
	elif ResourceLoader.exists(FONT_MED_PATH):
		_badge_font = ResourceLoader.load(FONT_MED_PATH) as Font


func _on_quest_updated(_quest_id: String, _new_status: String) -> void:
	refresh_all_markers()


func _on_rpg_state_changed(section: String) -> void:
	if section in ["inventory", "quests", "save", "reset", "chests"]:
		refresh_all_markers()


func sync_from_interaction_mgr(interaction_mgr: Node) -> int:
	if interaction_mgr == null:
		return 0
	var npc_list: Array = _extract_npc_records(interaction_mgr)
	var count: int = 0
	for item_v: Variant in npc_list:
		if not (item_v is Dictionary):
			continue
		var nd: Dictionary = item_v as Dictionary
		var nid: String = str(nd.get("id", "")).strip_edges()
		if nid.is_empty():
			continue

		var parent_node: Node3D = nd.get("body", null) as Node3D
		var fallback_pos: Vector3 = Vector3.ZERO
		if parent_node == null or not is_instance_valid(parent_node):
			var hp_v: Variant = nd.get("home_pos", nd.get("pos", Vector3.ZERO))
			if hp_v is Vector3:
				fallback_pos = hp_v as Vector3
			parent_node = _root if _root != null else self

		if _npc_badges.has(nid):
			var existing: Dictionary = _npc_badges[nid] as Dictionary
			var lbl_ex: Label3D = existing.get("label", null) as Label3D
			if lbl_ex != null and is_instance_valid(lbl_ex):
				count += 1
				continue

		var anchor: Node3D = null
		if parent_node != null:
			anchor = parent_node.get_node_or_null("QuestBadgeAnchor") as Node3D
			if anchor == null:
				anchor = parent_node.get_node_or_null("R39QuestBadgeAnchor") as Node3D
		if anchor == null:
			anchor = Node3D.new()
			anchor.name = "QuestBadgeAnchor"
			if parent_node == _root or parent_node == self:
				anchor.position = fallback_pos
			else:
				anchor.position = Vector3.ZERO
			if parent_node != null:
				parent_node.add_child(anchor)
			else:
				add_child(anchor)

		var lbl: Label3D = anchor.get_node_or_null("QuestBadgeLabel") as Label3D
		if lbl == null:
			lbl = Label3D.new()
			lbl.name = "QuestBadgeLabel"
			lbl.text = "!"
			lbl.font_size = 52
			lbl.pixel_size = 0.0115
			lbl.outline_size = 13
			lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			lbl.shaded = false
			lbl.double_sided = true
			lbl.no_depth_test = false
			lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			lbl.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			lbl.position = Vector3(0.0, BADGE_BASE_Y, 0.0)
			lbl.visible = false
			if _badge_font != null:
				lbl.font = _badge_font
			anchor.add_child(lbl)

		var phase: float = float(abs(nid.hash()) % 628) * 0.01
		_npc_badges[nid] = {
			"id": nid,
			"anchor": anchor,
			"label": lbl,
			"phase": phase,
			"badge": "none",
		}
		count += 1

	refresh_all_markers()
	return count


func _extract_npc_records(interaction_mgr: Node) -> Array:
	for prop_name: String in ["spawned_npcs", "npc_records", "npcs"]:
		var val: Variant = interaction_mgr.get(prop_name)
		if val is Array and not (val as Array).is_empty():
			return val as Array
	return []


func refresh_all_markers() -> Dictionary:
	var counts: Dictionary = {
		"accept": 0,
		"turnin": 0,
		"progress": 0,
		"total_npcs": _npc_badges.size(),
	}
	if _rpg == null or not _rpg.has_method("get_npc_quest_status"):
		return counts

	for nid_v: Variant in _npc_badges.keys():
		var nid: String = str(nid_v)
		var entry: Dictionary = _npc_badges[nid] as Dictionary
		var lbl: Label3D = entry.get("label", null) as Label3D
		if lbl == null or not is_instance_valid(lbl):
			continue

		var st_v: Variant = _rpg.call("get_npc_quest_status", nid)
		var st: Dictionary = st_v as Dictionary if (st_v is Dictionary) else {}
		var badge: String = str(st.get("badge", "none")).strip_edges().to_lower()
		entry["badge"] = badge

		match badge:
			"turnin":
				lbl.text = "?"
				lbl.modulate = COL_GOLD_BADGE
				lbl.outline_modulate = COL_GOLD_OUTLINE
				lbl.visible = true
				counts["turnin"] = int(counts["turnin"]) + 1
			"accept":
				lbl.text = "!"
				lbl.modulate = COL_GOLD_BADGE
				lbl.outline_modulate = COL_GOLD_OUTLINE
				lbl.visible = true
				counts["accept"] = int(counts["accept"]) + 1
			"progress":
				lbl.text = "?"
				lbl.modulate = COL_SILVER_BADGE
				lbl.outline_modulate = COL_SILVER_OUTLINE
				lbl.visible = true
				counts["progress"] = int(counts["progress"]) + 1
			_:
				lbl.visible = false

	return counts


func step_animations(_dt: float, elapsed: float) -> void:
	for nid_v: Variant in _npc_badges.keys():
		var entry: Dictionary = _npc_badges[nid_v] as Dictionary
		var lbl: Label3D = entry.get("label", null) as Label3D
		if lbl == null or not is_instance_valid(lbl) or not lbl.visible:
			continue
		var phase: float = float(entry.get("phase", 0.0))
		lbl.position.y = BADGE_BASE_Y + sin(elapsed * BADGE_BOB_SPEED + phase) * BADGE_BOB_AMP
		var pulse: float = 1.0 + 0.06 * sin(elapsed * BADGE_BOB_SPEED * 1.3 + phase)
		lbl.scale = Vector3(pulse, pulse, pulse)
