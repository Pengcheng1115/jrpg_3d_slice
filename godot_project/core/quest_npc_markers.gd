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

const STORY_BEACON_BASE_Y: float = 2.00
const STORY_BEACON_BOB_AMP: float = 0.08
const STORY_BEACON_VIS_END_M: float = 75.0
const STORY_BEACON_ANIM_DIST_SQ: float = 85.0 * 85.0

var _root: Node3D = null
var _rpg: Node = null
var _badge_font: Font = null

var _npc_badges: Dictionary = {} # npc_id -> { "id": String, "label": Label3D, "anchor": Node3D, "phase": float, "badge": String }
var _story_beacon_root: Node3D = null
var _story_beacon_diamond: MeshInstance3D = null
var _story_beacon_ring: MeshInstance3D = null
var _story_beacon_suppressed: bool = false
var _story_beacon_eligible: bool = false
var _story_beacon_state: Dictionary = {"visible": false, "scene_id": "", "stage": -1, "title": "", "pos": [0.0, 0.0, 0.0]}


func setup(root: Node3D, rpg_state: Node) -> void:
	if _rpg != null and is_instance_valid(_rpg):
		if _rpg.has_signal("quest_updated") and _rpg.is_connected("quest_updated", Callable(self, "_on_quest_updated")):
			_rpg.disconnect("quest_updated", Callable(self, "_on_quest_updated"))
		if _rpg.has_signal("state_changed") and _rpg.is_connected("state_changed", Callable(self, "_on_rpg_state_changed")):
			_rpg.disconnect("state_changed", Callable(self, "_on_rpg_state_changed"))

	_root = root
	_rpg = rpg_state
	_load_badge_font()
	_ensure_story_beacon()

	if _rpg != null:
		if _rpg.has_signal("quest_updated") and not _rpg.is_connected("quest_updated", Callable(self, "_on_quest_updated")):
			_rpg.connect("quest_updated", Callable(self, "_on_quest_updated"))
		if _rpg.has_signal("state_changed") and not _rpg.is_connected("state_changed", Callable(self, "_on_rpg_state_changed")):
			_rpg.connect("state_changed", Callable(self, "_on_rpg_state_changed"))
	refresh_story_beacon()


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
	if section in ["inventory", "quests", "save", "reset", "chests", "ch1", "ch1_story", "story"]:
		refresh_all_markers()


func _ensure_story_beacon() -> void:
	if _story_beacon_root != null and is_instance_valid(_story_beacon_root):
		return
	var host: Node3D = _root if _root != null else self
	_story_beacon_root = Node3D.new()
	_story_beacon_root.name = "Ch1StoryBeacon"
	_story_beacon_root.visible = false
	host.add_child(_story_beacon_root)

	# Low, soft golden ground ring (~0.90m radius, alpha 0.36) with visibility range culling
	var torus := TorusMesh.new()
	torus.inner_radius = 0.72
	torus.outer_radius = 0.90
	torus.rings = 24
	torus.ring_segments = 8
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ring_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	ring_mat.albedo_color = Color(1.0, 0.86, 0.36, 0.36)
	ring_mat.render_priority = 2

	_story_beacon_ring = MeshInstance3D.new()
	_story_beacon_ring.name = "BeaconGroundRing"
	_story_beacon_ring.mesh = torus
	_story_beacon_ring.material_override = ring_mat
	_story_beacon_ring.position = Vector3(0.0, 0.06, 0.0)
	_story_beacon_ring.scale = Vector3(1.0, 0.14, 1.0)
	_story_beacon_ring.visibility_range_end = STORY_BEACON_VIS_END_M
	_story_beacon_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_story_beacon_ring.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_story_beacon_root.add_child(_story_beacon_ring)

	# Compact floating golden compass diamond at y = 2.0m (no full-screen pillar cone!)
	var hw: float = 0.17
	var hh: float = 0.25
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = [
		Vector3(hw, 0.0, 0.0),
		Vector3(0.0, 0.0, hw),
		Vector3(-hw, 0.0, 0.0),
		Vector3(0.0, 0.0, -hw),
	]
	var top_p := Vector3(0.0, hh, 0.0)
	var bot_p := Vector3(0.0, -hh, 0.0)
	for i: int in range(4):
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[(i + 1) % 4]
		var col_top := Color("#FFF3AE") if (i % 2 == 0) else Color("#FFD84D")
		var col_bot := Color("#D99A26") if (i % 2 == 0) else Color("#B57816")
		st.set_color(col_top); st.add_vertex(top_p)
		st.set_color(col_top); st.add_vertex(a)
		st.set_color(col_top); st.add_vertex(b)
		st.set_color(col_bot); st.add_vertex(bot_p)
		st.set_color(col_bot); st.add_vertex(b)
		st.set_color(col_bot); st.add_vertex(a)
	var dia_mat := StandardMaterial3D.new()
	dia_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dia_mat.vertex_color_use_as_albedo = true
	dia_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dia_mat.albedo_color = Color(1.0, 0.96, 0.80, 0.92)
	dia_mat.render_priority = 3

	_story_beacon_diamond = MeshInstance3D.new()
	_story_beacon_diamond.name = "BeaconDiamond"
	_story_beacon_diamond.mesh = st.commit()
	_story_beacon_diamond.material_override = dia_mat
	_story_beacon_diamond.position = Vector3(0.0, STORY_BEACON_BASE_Y, 0.0)
	_story_beacon_diamond.visibility_range_end = STORY_BEACON_VIS_END_M
	_story_beacon_diamond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_story_beacon_diamond.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_story_beacon_root.add_child(_story_beacon_diamond)


func set_story_beacon_suppressed(suppressed: bool) -> void:
	if _story_beacon_suppressed == suppressed:
		return
	_story_beacon_suppressed = suppressed
	var vis_now: bool = _story_beacon_eligible and (not _story_beacon_suppressed)
	if _story_beacon_root != null and is_instance_valid(_story_beacon_root):
		_story_beacon_root.visible = vis_now
	_story_beacon_state["visible"] = vis_now


func refresh_story_beacon() -> Dictionary:
	_ensure_story_beacon()
	if _story_beacon_root == null or not is_instance_valid(_story_beacon_root):
		return _story_beacon_state
	if _rpg == null or not is_instance_valid(_rpg) or not _rpg.has_method("get_ch1_objective_hint"):
		_story_beacon_eligible = false
		_story_beacon_root.visible = false
		_story_beacon_state = {"visible": false, "scene_id": "", "stage": -1, "title": "", "pos": [0.0, 0.0, 0.0]}
		return _story_beacon_state

	var hint_v: Variant = _rpg.call("get_ch1_objective_hint")
	var hint: Dictionary = hint_v as Dictionary if (hint_v is Dictionary) else {}
	var stage: int = int(hint.get("stage", 0))
	var completed: bool = bool(hint.get("completed", false))
	var scene_id: String = str(hint.get("scene_id", "")).strip_edges()
	var title: String = str(hint.get("title", "")).strip_edges()
	var tp_v: Variant = hint.get("target_pos", Vector3.ZERO)
	var tp: Vector3 = Vector3.ZERO
	var has_tp: bool = false
	if tp_v is Vector3:
		tp = tp_v as Vector3
		has_tp = tp != Vector3.ZERO
	elif tp_v is Array and (tp_v as Array).size() >= 3:
		var arr: Array = tp_v as Array
		tp = Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
		has_tp = tp != Vector3.ZERO

	_story_beacon_eligible = has_tp and (not completed) and (stage < 8) and (not scene_id.is_empty())
	var show_now: bool = _story_beacon_eligible and (not _story_beacon_suppressed)
	if _story_beacon_eligible:
		if _story_beacon_root.is_inside_tree():
			_story_beacon_root.global_position = tp
		else:
			_story_beacon_root.position = tp
	_story_beacon_root.visible = show_now
	_story_beacon_state = {
		"visible": show_now,
		"scene_id": scene_id,
		"stage": stage,
		"title": title,
		"pos": [tp.x, tp.y, tp.z],
	}
	return _story_beacon_state


func get_story_beacon_state() -> Dictionary:
	return _story_beacon_state.duplicate(true)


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

	var beacon_st: Dictionary = refresh_story_beacon()
	counts["story_beacon_visible"] = bool(beacon_st.get("visible", false))
	counts["story_scene_id"] = str(beacon_st.get("scene_id", ""))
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

	if _story_beacon_root == null or not is_instance_valid(_story_beacon_root) or not _story_beacon_root.visible:
		return
	var vp: Viewport = get_viewport() if is_inside_tree() else null
	var cam: Camera3D = vp.get_camera_3d() if vp != null else null
	if cam != null and is_instance_valid(cam) and cam.global_position.distance_squared_to(_story_beacon_root.global_position) > STORY_BEACON_ANIM_DIST_SQ:
		return
	if _story_beacon_diamond != null and is_instance_valid(_story_beacon_diamond):
		_story_beacon_diamond.position.y = STORY_BEACON_BASE_Y + sin(elapsed * 2.8) * STORY_BEACON_BOB_AMP
		_story_beacon_diamond.rotation.y = elapsed * 1.4
	if _story_beacon_ring != null and is_instance_valid(_story_beacon_ring):
		_story_beacon_ring.rotation.y = elapsed * 0.6
