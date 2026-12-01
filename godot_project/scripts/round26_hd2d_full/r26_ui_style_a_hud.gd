extends R24UIStyleAHUD
class_name R26UIStyleAHUD

## Round 26 Style A UI HUD (Warm Oak & Parchment Storybook) for the Full 4-Tier City.
## - Dynamic Area Banners across all 4 tiers + Grand Tavern 1F/2F + Windbell Guild Hall
## - Live circular minimap spanning 0m Harbor, +12m 7-Arch Bridge & Cliff, +24m Arcade Market,
##   +26.4m Fountain Plaza / Grand Tavern / Guild Hall, +34m Chapel, and +46m Giant Windmill
## - Working Style A Elevator Floor Selector Menu (0m / +12m / +24m)

const R26_HELP_ROWS := [
	["WASD", "移动角色"],
	["Shift / Space", "冲刺 / 跳跃"],
	["右键 / Q·R", "旋转视角"],
	["滚轮", "缩放视野 (5.5-14m)"],
	["E", "对话 · 商店 · 升降梯"],
	["B", "行囊与装备"],
	["T", "开关边缘景深"],
	["1 - 6", "快捷前往六大景点"],
	["H", "展开 / 收起帮助"],
]

const R26_ELEV_LABELS := {
	2: "+24m 台地拱廊主城",
	1: "+12m 崖壁中城栈道",
	0: "0m 河港商业码头",
}

const R26_BADGES := {
	"hawk": "铁匠",
	"marta": "掌柜",
	"merchant": "行商",
	"bard": "诗人",
	"villager_f": "居民",
	"patron_a": "旅人",
	"patron_b": "食客",
	"owen": "水手",
	"clara": "圣女",
	"guard_rain": "卫兵",
	"harold": "守望",
	"guild_clerk": "行会",
}


func _ready() -> void:
	super._ready()
	_refresh_r26_help_rows()
	_refresh_r26_elev_labels()


func _refresh_r26_help_rows() -> void:
	for i in range(mini(_help_row_pairs.size(), R26_HELP_ROWS.size())):
		var pair := _help_row_pairs[i]
		(pair["key_lbl"] as Label).text = str(R26_HELP_ROWS[i][0])
		(pair["desc_lbl"] as Label).text = str(R26_HELP_ROWS[i][1])
	for j in range(R26_HELP_ROWS.size(), _help_row_pairs.size()):
		var hbox := _help_row_pairs[j]["hbox"] as Control
		if hbox != null:
			hbox.visible = false


func _refresh_r26_elev_labels() -> void:
	for row in _elev_rows:
		var s_idx := int(row.get("stop_idx", 2))
		if R26_ELEV_LABELS.has(s_idx):
			row["base_label"] = str(R26_ELEV_LABELS[s_idx])
	_refresh_elevator_rows()


func _load_layout_spec() -> void:
	_spec = {}
	_map_decks.clear()
	_map_bridges.clear()
	_map_stairs.clear()
	_map_buildings.clear()
	_map_doors.clear()
	_map_shops.clear()
	_map_npcs_static.clear()

	_fountain_xz = Vector2(0.0, -15.0)
	_windmill_xz = Vector2(0.0, -84.0)
	_elevator_xz = Vector2(22.0, 46.0)

	# 0m Harbor quay + 3 cargo piers
	_map_decks.append({"kind": "rect", "tier": "0m", "x0": -42.0, "x1": 44.0, "z0": 46.0, "z1": 74.0})
	_map_decks.append({"kind": "rect", "tier": "0m", "x0": -18.0, "x1": -12.0, "z0": 74.0, "z1": 85.0})
	_map_decks.append({"kind": "rect", "tier": "0m", "x0": -3.0, "x1": 3.0, "z0": 74.0, "z1": 86.0})
	_map_decks.append({"kind": "rect", "tier": "0m", "x0": 12.0, "x1": 18.0, "z0": 74.0, "z1": 85.0})

	# +12m Cliffside Mid-Town Promenade & East Waterfall Overlook
	_map_decks.append({"kind": "rect", "tier": "+12m", "x0": -38.0, "x1": 38.0, "z0": 24.0, "z1": 46.0})

	# +24m Covered Arcade Market, +26.4m Fountain Plaza & West Canyon Overlook, +28.8m East Overlook
	_map_decks.append({"kind": "rect", "tier": "+24m", "x0": -13.5, "x1": 13.5, "z0": -4.0, "z1": 20.0})
	_map_decks.append({"kind": "rect", "tier": "+24m", "x0": -32.0, "x1": 32.0, "z0": -42.0, "z1": -9.0})
	_map_decks.append({"kind": "rect", "tier": "+24m", "x0": 14.0, "x1": 21.0, "z0": 16.0, "z1": 48.0})

	# +34m Windbell Chapel Sanctuary
	_map_decks.append({"kind": "rect", "tier": "+34m", "x0": -12.0, "x1": 38.0, "z0": -68.0, "z1": -44.0})

	# +46m Giant Windmill Summit
	_map_decks.append({"kind": "rect", "tier": "+46m", "x0": -24.0, "x1": 24.0, "z0": -96.0, "z1": -68.0})

	# Bridges
	_map_bridges.append({"p0": [-92.0, 12.0, 32.0], "p1": [-34.0, 12.0, 32.0], "width_m": 6.4})
	_map_bridges.append({"p0": [-13.5, 28.8, 4.0], "p1": [13.5, 28.8, 4.0], "width_m": 4.0})
	_map_bridges.append({"p0": [18.5, 24.0, 46.0], "p1": [18.5, 24.0, 16.0], "width_m": 5.0})

	# Ceremonial & Switchback Stairs
	_map_stairs.append({"p0": [-24.0, 0.0, 52.0], "p1": [-32.0, 6.0, 42.0], "width_m": 4.4})
	_map_stairs.append({"p0": [-32.0, 6.0, 42.0], "p1": [-24.0, 12.0, 34.0], "width_m": 4.4})
	_map_stairs.append({"p0": [0.0, 12.0, 36.0], "p1": [0.0, 24.0, 20.0], "width_m": 5.2})
	_map_stairs.append({"p0": [0.0, 24.0, -4.0], "p1": [0.0, 26.4, -9.0], "width_m": 12.0})
	_map_stairs.append({"p0": [16.0, 26.4, -34.0], "p1": [20.0, 34.0, -48.0], "width_m": 4.6})
	_map_stairs.append({"p0": [-4.0, 34.0, -54.0], "p1": [-10.0, 40.0, -62.0], "width_m": 4.2})
	_map_stairs.append({"p0": [-10.0, 40.0, -62.0], "p1": [-4.0, 46.0, -70.0], "width_m": 4.2})

	# Landmarks & Buildings across all 4 tiers
	_map_buildings.append({"x": -30.0, "z": 66.0, "w": 10.0, "d": 9.0, "yaw_deg": 0.0, "tier": "0m"})
	_map_buildings.append({"x": -34.0, "z": 32.0, "w": 6.0, "d": 8.0, "yaw_deg": 0.0, "tier": "+12m"})
	_map_buildings.append({"x": -9.2, "z": 8.0, "w": 8.6, "d": 22.0, "yaw_deg": 0.0, "tier": "+24m"})
	_map_buildings.append({"x": 9.2, "z": 8.0, "w": 8.6, "d": 22.0, "yaw_deg": 0.0, "tier": "+24m"})
	_map_buildings.append({"x": 0.0, "z": -30.0, "w": 22.0, "d": 16.0, "yaw_deg": 0.0, "tier": "+24m"})
	_map_buildings.append({"x": 21.5, "z": -24.0, "w": 14.0, "d": 11.0, "yaw_deg": 0.0, "tier": "+24m"})
	_map_buildings.append({"x": 18.0, "z": -58.0, "w": 18.0, "d": 13.0, "yaw_deg": 0.0, "tier": "+34m"})
	_map_buildings.append({"x": 0.0, "z": -84.0, "w": 9.0, "d": 9.0, "yaw_deg": 0.0, "tier": "+46m"})

	_map_doors.append({"pos": [0.0, 26.44, -22.0]})
	_map_doors.append({"pos": [14.5, 26.44, -24.0]})


func sync_r26_markers(shops: Array[Dictionary], npcs: Array[Dictionary]) -> void:
	_map_shops.clear()
	for s in shops:
		var pos := s.get("pos", Vector3.ZERO) as Vector3
		_map_shops.append({"x": pos.x, "z": pos.z, "label": str(s.get("label", ""))})
	set_npc_markers(npcs)
	if _minimap_canvas != null:
		_minimap_canvas.queue_redraw()


func _tier_key_for_y(y: float) -> String:
	if y < 6.5:
		return "0m"
	elif y < 18.5:
		return "+12m"
	elif y < 31.2:
		return "+24m"
	elif y < 41.0:
		return "+34m"
	return "+46m"


func set_area_by_position(
	world_pos: Vector3,
	in_interior: bool = false,
	interior_title: String = "",
	_floor_tag: String = ""
) -> void:
	_in_interior = in_interior
	_interior_title = interior_title
	var key := ""
	var display := ""
	if in_interior and not interior_title.is_empty():
		key = "r26_int_%s" % interior_title
		display = interior_title if interior_title.begins_with("晨风") else ("晨风镇 · %s" % interior_title)
	elif not interior_title.is_empty() and ("露台" in interior_title or "阳台" in interior_title):
		key = "r26_deck_%s" % interior_title
		display = interior_title
	elif world_pos.y >= 41.0:
		key = "r26_tier4_summit"
		display = "晨风镇 · +46m 巨风车峰顶观景台"
	elif world_pos.y >= 31.2:
		key = "r26_tier3_chapel"
		display = "晨风镇 · +34m 晨风圣堂高台"
	elif world_pos.y >= 27.8 and world_pos.z > -6.0:
		key = "r26_skybridge"
		display = "晨风镇 · +28.8m 东高台风铃天桥"
	elif world_pos.y >= 25.4 and world_pos.z <= -6.0:
		key = "r26_plaza"
		display = "晨风镇 · +26.4m 风铃喷泉主广场"
	elif world_pos.y >= 18.5:
		key = "r26_market"
		display = "晨风镇 · +24m 南门拱廊集市主街"
	elif world_pos.y >= 6.5:
		key = "r26_tier1_cliff"
		display = "晨风镇 · +12m 崖壁中城 · 七孔石桥"
	else:
		key = "r26_tier0_harbor"
		display = "晨风镇 · 0m 河港商业码头"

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
	if _dlg_emblem_wrap != null and _dlg_emblem_wrap.visible and R26_BADGES.has(portrait_id):
		_dlg_emblem_lbl.text = str(R26_BADGES[portrait_id])


func _poll_bound_town_refs(dt: float = 0.0) -> void:
	if _player_ctrl_ref != null and is_instance_valid(_player_ctrl_ref):
		var pbody := _player_ctrl_ref.get("player_body") as Node3D
		if pbody != null and is_instance_valid(pbody):
			var in_int := false
			var room_title := ""
			if _player_ctrl_ref.has_method("get_seamless_interior_state"):
				var ss := _player_ctrl_ref.call("get_seamless_interior_state") as Dictionary
				in_int = bool(ss.get("in_seamless_interior", false))
				room_title = str(ss.get("room_title", ""))
			set_area_by_position(pbody.global_position, in_int, room_title, "")
			update_player_pose(
				pbody.global_position,
				float(_player_ctrl_ref.get("_last_facing_yaw_deg")),
				float(_player_ctrl_ref.get("_cam_yaw_deg")),
				in_int
			)

	if _links_builder_ref != null and is_instance_valid(_links_builder_ref) and _links_builder_ref.has_method("get_elevator_state"):
		var es := _links_builder_ref.call("get_elevator_state") as Dictionary
		if not es.is_empty():
			var cur_stop := int(es.get("current_stop", es.get("current_stop_idx", _elev_current_stop)))
			if cur_stop != _elev_current_stop:
				set_elevator_current_stop(cur_stop)

	var shop_busy := _shop_ui_ref != null and is_instance_valid(_shop_ui_ref) and _shop_ui_ref.has_method("is_menu_open") and bool(_shop_ui_ref.call("is_menu_open"))
	if _interaction_mgr_ref != null and is_instance_valid(_interaction_mgr_ref):
		_npc_poll_accum += dt
		if dt <= 0.0 or _npc_poll_accum >= 0.15:
			_npc_poll_accum = 0.0
			var npcs_v: Variant = _interaction_mgr_ref.get("spawned_npcs")
			if npcs_v is Array:
				set_npc_markers(npcs_v as Array)
		var ap_v: Variant = _interaction_mgr_ref.get("_active_prompt")
		if not shop_busy and ap_v is Dictionary and not (ap_v as Dictionary).is_empty() and not _elev_open and not _dlg_open:
			show_interact_prompt(str((ap_v as Dictionary).get("label", "")))
		elif not _showcase_preview:
			hide_interact_prompt()
