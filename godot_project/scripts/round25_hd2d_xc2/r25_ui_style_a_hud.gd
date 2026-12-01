extends R24UIStyleAHUD
class_name R25UIStyleAHUD

## Round 25 Style A UI HUD (Warm Oak & Parchment Storybook).
## Thin subclass of R24UIStyleAHUD preserving exact fonts, portraits, parchment frames,
## and layout while mapping Area Banner titles & Minimap geometry to Round 25 HD-2D
## Windbell Arcade Market, Fountain Plaza, Grand Tavern 1F/2F, and Skybridge.

const R25_HELP_ROWS := [
	["WASD", "移动角色"],
	["Shift / Space", "冲刺 / 跳跃"],
	["右键 / Q·R", "旋转视角"],
	["滚轮", "缩放视野"],
	["E", "对话 · 商店 · 旅馆"],
	["B", "行囊与装备"],
	["T", "开关边缘景深"],
	["1 - 5", "快捷前往地标"],
	["H", "展开 / 收起帮助"],
]

const R25_BADGES := {
	"hawk": "铁匠",
	"marta": "掌柜",
	"merchant": "行商",
	"bard": "诗人",
	"villager_f": "居民",
	"patron_a": "旅人",
	"patron_b": "食客",
	"fruit_stall": "鲜果",
	"craft_stall": "工艺",
	"item_alchemy": "炼金",
}


func _ready() -> void:
	super._ready()
	_refresh_r25_help_rows()


func _refresh_r25_help_rows() -> void:
	for i in range(mini(_help_row_pairs.size(), R25_HELP_ROWS.size())):
		var pair := _help_row_pairs[i]
		(pair["key_lbl"] as Label).text = str(R25_HELP_ROWS[i][0])
		(pair["desc_lbl"] as Label).text = str(R25_HELP_ROWS[i][1])
	for j in range(R25_HELP_ROWS.size(), _help_row_pairs.size()):
		var hbox := _help_row_pairs[j]["hbox"] as Control
		if hbox != null:
			hbox.visible = false


func _load_layout_spec() -> void:
	_spec = {}
	_map_decks.clear()
	_map_bridges.clear()
	_map_stairs.clear()
	_map_buildings.clear()
	_map_doors.clear()
	_map_shops.clear()
	_map_npcs_static.clear()

	_fountain_xz = Vector2(0.0, 1.0)
	_windmill_xz = Vector2(-12.0, -42.0)
	_elevator_xz = Vector2(9999.0, 9999.0)

	# Walkable decks: South Arcade 0m, Fountain Plaza +2.4m, East Overlook +4.8m
	_map_decks.append({"kind": "rect", "tier": "0m", "x0": -13.5, "x1": 13.5, "z0": 12.0, "z1": 35.0})
	_map_decks.append({"kind": "rect", "tier": "+24m", "x0": -28.0, "x1": 28.0, "z0": -26.5, "z1": 12.0})
	_map_decks.append({"kind": "rect", "tier": "+34m", "x0": 13.5, "x1": 25.0, "z0": 2.0, "z1": 22.0})

	# Cross-Street Windbell Archway Bridge (+4.8m)
	_map_bridges.append({"p0": [-13.5, 4.8, 18.0], "p1": [13.5, 4.8, 18.0], "width_m": 4.0})

	# Grand Market Staircase & East Overlook Staircase
	_map_stairs.append({"p0": [0.0, 0.0, 12.0], "p1": [0.0, 2.4, 7.0], "width_m": 12.0})
	_map_stairs.append({"p0": [15.0, 2.4, 3.5], "p1": [15.0, 4.8, 9.0], "width_m": 3.2})

	# Buildings on minimap
	_map_buildings.append({"x": 0.0, "z": -14.0, "w": 22.0, "d": 16.0, "yaw_deg": 0.0, "tier": "+24m"})
	_map_buildings.append({"x": -9.2, "z": 22.5, "w": 8.6, "d": 19.0, "yaw_deg": 0.0, "tier": "0m"})
	_map_buildings.append({"x": 9.2, "z": 22.5, "w": 8.6, "d": 19.0, "yaw_deg": 0.0, "tier": "0m"})
	_map_buildings.append({"x": 19.5, "z": 16.0, "w": 7.0, "d": 8.0, "yaw_deg": 0.0, "tier": "+34m"})


func sync_r25_markers(shops: Array[Dictionary], npcs: Array[Dictionary]) -> void:
	_map_shops.clear()
	for s in shops:
		var pos := s.get("pos", Vector3.ZERO) as Vector3
		_map_shops.append({"x": pos.x, "z": pos.z, "label": str(s.get("label", ""))})
	set_npc_markers(npcs)
	if _minimap_canvas != null:
		_minimap_canvas.queue_redraw()


func _tier_key_for_y(y: float) -> String:
	if y < 1.4:
		return "0m"
	elif y < 4.2:
		return "+24m"
	return "+34m"


func set_area_by_position(
	world_pos: Vector3,
	in_interior: bool = false,
	interior_title: String = "",
	floor_tag: String = ""
) -> void:
	_in_interior = in_interior
	_interior_title = interior_title
	var key := ""
	var display := ""
	if in_interior and not interior_title.is_empty():
		key = "r25_tav_%s" % interior_title
		display = interior_title if interior_title.begins_with("晨风") else ("晨风镇 · %s" % interior_title)
	elif world_pos.y >= 4.0 and world_pos.z > 0.0:
		key = "r25_skybridge"
		display = "晨风镇 · 东高台风铃天桥  +4.8m"
	elif world_pos.y < 1.3 and world_pos.z > 9.5:
		key = "r25_market"
		display = "晨风镇 · 南门拱廊集市  0m"
	elif world_pos.z < -21.8:
		key = "r25_canyon_deck"
		display = "晨风大酒馆 · 峡谷观景露台"
	else:
		key = "r25_plaza"
		display = "晨风镇 · 风铃喷泉主广场  +2.4m"

	if key != _current_area_key:
		var should_anim := not _current_area_key.is_empty()
		_current_area_key = key
		show_area_banner(display, should_anim)


func show_dialogue(
	speaker_name: String,
	portrait_id: String,
	expr_idx: int,
	text: String,
	page_hint: String = ""
) -> void:
	super.show_dialogue(speaker_name, portrait_id, expr_idx, text, page_hint)
	if _dlg_emblem_wrap != null and _dlg_emblem_wrap.visible and R25_BADGES.has(portrait_id):
		_dlg_emblem_lbl.text = str(R25_BADGES[portrait_id])


func _poll_bound_town_refs(dt: float = 0.0) -> void:
	if _player_ctrl_ref != null and is_instance_valid(_player_ctrl_ref):
		var pbody := _player_ctrl_ref.get("player_body") as Node3D
		if pbody != null and is_instance_valid(pbody):
			var in_tav := false
			var room_title := ""
			if _player_ctrl_ref.has_method("get_tavern_state"):
				var ts := _player_ctrl_ref.call("get_tavern_state") as Dictionary
				in_tav = bool(ts.get("in_tavern", false))
				room_title = str(ts.get("room_title", ""))
			set_area_by_position(pbody.global_position, in_tav, room_title, "")
			update_player_pose(pbody.global_position, _player_ctrl_ref.get("_last_facing_yaw_deg"), float(_player_ctrl_ref.get("_cam_yaw_deg")), in_tav)

	var shop_busy := _shop_ui_ref != null and is_instance_valid(_shop_ui_ref) and _shop_ui_ref.has_method("is_menu_open") and bool(_shop_ui_ref.call("is_menu_open"))
	if _interaction_mgr_ref != null and is_instance_valid(_interaction_mgr_ref):
		_npc_poll_accum += dt
		if dt <= 0.0 or _npc_poll_accum >= 0.15:
			_npc_poll_accum = 0.0
			var npcs_v: Variant = _interaction_mgr_ref.get("spawned_npcs")
			if npcs_v is Array:
				set_npc_markers(npcs_v as Array)
		var ap_v: Variant = _interaction_mgr_ref.get("_active_prompt")
		if not shop_busy and ap_v is Dictionary and not (ap_v as Dictionary).is_empty() and not _dlg_open:
			show_interact_prompt(str((ap_v as Dictionary).get("label", "")))
		elif not _showcase_preview:
			hide_interact_prompt()
