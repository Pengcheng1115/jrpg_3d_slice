extends Node
class_name R24TownInteractionManager

## Round 21 Stage C5 Town Interactions Manager
## Loads 8 NPCs, 3 Shops, 3 Enterable Doors, and 3 Elevator Call Posts from layout_spec_r21.json.

const H := preload("res://scripts/round24_grand/r24_layout_helpers.gd")
const VoxelTownBuilderScript := preload("res://scripts/voxel_r11/voxel_town_builder.gd")
const VoxelProceduralRigScript := preload("res://scripts/voxel_r11/voxel_procedural_rig.gd")
const VoxelInteriorBuilderScript := preload("res://scripts/voxel_r11/voxel_interior_builder.gd")
const R24TavernInteriorBuilderScript := preload("res://scripts/round24_grand/r24_tavern_interior_builder.gd")
const FF9SpeechBubbleScript := preload("res://scripts/ui/ff9_speech_bubble.gd")
const TownShopUIScript := preload("res://scripts/voxel_r11/town_shop_ui.gd")
const DialogueRunnerScript := preload("res://scripts/dialogue/dialogue_runner.gd")

const GLB_MIA := "res://assets/round20_stage2/chars_chibi/voxel_mia_chibi.glb"
const VILLAGER_CHIBI_DIR := "res://assets/round20_stage25/villagers_chibi"
const HERO_HEIGHT_M := 1.46
const INTERIOR_STAGE_ORIGIN := Vector3(0.0, -80.0, 0.0)

var audit_items: Array[Dictionary] = []
var spawned_npcs: Array[Dictionary] = []
var shop_ui: TownShopUI = null
var dialogue_runner: DialogueRunner = null
var speech_bubble: FF9SpeechBubble = null
var interior_builder: VoxelInteriorBuilder = null
var tavern_builder: R24TavernInteriorBuilder = null
var prompt_layer: CanvasLayer = null
var ui_hud: R24UIStyleAHUD = null

var _spec: Dictionary = {}
var _sup: H.SupportRegistry = null
var _actors_root: Node3D = null
var _world_builder: Node = null
var _lighting_rig: R24GoldenLightingRig = null
var _player_ctrl: R24PlayerTraversalController = null
var _links_builder: R24SummitAndLinksBuilder = null
var _seamless_buildings_builder: Node = null
var _locked_doors_builder: Node = null

var _shops: Array[Dictionary] = []
var _doors: Array[Dictionary] = []
var _elev_calls: Array[Dictionary] = []

var _prompt_panel: PanelContainer = null
var _prompt_lbl: Label = null
var _elev_modal_wrap: Control = null
var _elev_modal_open: bool = false
var _in_interior: bool = false
var _active_door_return: Dictionary = {}
var _interior_exit_pos: Vector3 = Vector3.ZERO
var _active_prompt: Dictionary = {}
var _ambient_toast_timer: float = 0.0
var _active_floor_layers: Array[Dictionary] = []
var _active_floor_idx: int = 0
var _active_cutaway_walls: Array[Dictionary] = []
var _current_room_id: String = ""
var _current_room_title: String = ""
var _cached_interiors_root: Node3D = null
var _cached_interiors: Dictionary = {}
var _active_interior_builder: Node = null
var _active_interior_meta: Dictionary = {}
const CUTAWAY_HIDE_DOT := 0.22


func setup(
	spec: Dictionary,
	sup: H.SupportRegistry,
	actors_root: Node3D,
	world_builder: Node,
	lighting_rig: R24GoldenLightingRig,
	player_ctrl: R24PlayerTraversalController,
	links_builder: R24SummitAndLinksBuilder
) -> void:
	_spec = spec
	_sup = sup
	_actors_root = actors_root
	_world_builder = world_builder
	_lighting_rig = lighting_rig
	_player_ctrl = player_ctrl
	_links_builder = links_builder

	_clear_existing()

	var inter: Dictionary = _spec.get("interactions", {}) as Dictionary
	var combined_npcs: Array = []
	for nr in (inter.get("npcs", []) as Array):
		combined_npcs.append(nr)
	if _world_builder != null and "plaza_builder" in _world_builder:
		var pb: Variant = _world_builder.get("plaza_builder")
		if pb != null and pb.has_method("get_extra_plaza_villagers_spec"):
			for ex_npc in (pb.call("get_extra_plaza_villagers_spec") as Array):
				combined_npcs.append(ex_npc)
	_spawn_npcs(combined_npcs)
	for sr in (inter.get("shops", []) as Array):
		_shops.append(sr as Dictionary)
	for dr in (inter.get("doors", []) as Array):
		var dd := dr as Dictionary
		var d_id := str(dd.get("id", ""))
		var d_room := str(dd.get("room_id", ""))
		if d_id == "door_tavern_inn" or d_room == "tavern_inn" or d_id == "door_guild_2f" or d_room == "adventurer_guild_hq":
			continue
		_doors.append(dd)
	if _world_builder != null and "exterior_stairs_builder" in _world_builder:
		var ext_sb: Variant = _world_builder.get("exterior_stairs_builder")
		if ext_sb != null and ext_sb.has_method("get_exterior_balcony_doors"):
			for bdr_v in (ext_sb.call("get_exterior_balcony_doors") as Array):
				var bdr := bdr_v as Dictionary
				var bid := str(bdr.get("id", "door_guild_2f"))
				var broom := str(bdr.get("interior_id", "adventurer_guild_hq"))
				if bid == "door_guild_2f" or broom == "adventurer_guild_hq" or bid == "door_tavern_inn" or broom == "tavern_inn":
					continue
				var iw := bdr.get("interact_world", Vector3.ZERO) as Vector3
				var ew := bdr.get("exit_world", iw) as Vector3
				var lbl := str(bdr.get("label_zh", "2F 阳台门"))
				var spawn_off := bdr.get("entry_spawn_offset_from_interior_origin", Vector3(6.2, 3.6, -1.8)) as Vector3
				_doors.append({
					"id": bid,
					"room_id": broom,
					"floor": str(bdr.get("floor", "2F")),
					"pos": [iw.x, iw.y, iw.z],
					"label": "[E] 进入%s" % lbl,
					"exit_return": [ew.x, ew.y, ew.z],
					"exit_yaw": float(bdr.get("exit_yaw_deg", -82.0)),
					"entry_spawn_offset": spawn_off,
					"radius": 2.6,
				})
	for cr in (inter.get("elevator_call_posts", []) as Array):
		_elev_calls.append(cr as Dictionary)

	_setup_ui_and_runners()
	_precache_all_interiors()


func bind_seamless_buildings_builder(sb: Node) -> void:
	_seamless_buildings_builder = sb


func bind_locked_doors_builder(ld: Node) -> void:
	_locked_doors_builder = ld


func bind_ui_hud(hud: R24UIStyleAHUD) -> void:
	if ui_hud != null and is_instance_valid(ui_hud) and ui_hud != hud:
		if ui_hud.is_connected("elevator_floor_selected", Callable(self, "_select_elevator_stop")):
			ui_hud.disconnect("elevator_floor_selected", Callable(self, "_select_elevator_stop"))
		if ui_hud.is_connected("elevator_menu_closed", Callable(self, "_close_elevator_modal")):
			ui_hud.disconnect("elevator_menu_closed", Callable(self, "_close_elevator_modal"))
		if ui_hud.is_connected("dialogue_advance_requested", Callable(self, "_on_ui_hud_dialogue_advance")):
			ui_hud.disconnect("dialogue_advance_requested", Callable(self, "_on_ui_hud_dialogue_advance"))
	ui_hud = hud
	if ui_hud != null:
		if not ui_hud.is_connected("elevator_floor_selected", Callable(self, "_select_elevator_stop")):
			ui_hud.connect("elevator_floor_selected", Callable(self, "_select_elevator_stop"))
		if not ui_hud.is_connected("elevator_menu_closed", Callable(self, "_close_elevator_modal")):
			ui_hud.connect("elevator_menu_closed", Callable(self, "_close_elevator_modal"))
		if not ui_hud.is_connected("dialogue_advance_requested", Callable(self, "_on_ui_hud_dialogue_advance")):
			ui_hud.connect("dialogue_advance_requested", Callable(self, "_on_ui_hud_dialogue_advance"))
		if _prompt_panel != null:
			_prompt_panel.visible = false
		if _elev_modal_wrap != null:
			_elev_modal_wrap.visible = false
		if shop_ui != null:
			shop_ui.set_hud_visible(false)
		if speech_bubble != null:
			speech_bubble.hide_bubble()
			speech_bubble.visible = false
		if dialogue_runner != null:
			dialogue_runner.bind_speech_bubble(null)
			ui_hud.bind_dialogue_runner(dialogue_runner)


func _on_ui_hud_dialogue_advance() -> void:
	advance_dialogue()


func update_npcs_and_prompts(dt: float, player_active: bool) -> void:
	if _in_interior:
		_update_interior_floor_slicing()
		_update_interior_cutaway_walls()
	else:
		_step_patrol_npcs(dt)
	if not player_active or _player_ctrl == null or _player_ctrl.player_body == null:
		if _prompt_panel != null:
			_prompt_panel.visible = false
		if ui_hud != null and not ui_hud.is_showcase_preview():
			ui_hud.hide_interact_prompt()
		return

	if _ambient_toast_timer > 0.0:
		_ambient_toast_timer = maxf(0.0, _ambient_toast_timer - dt)

	var modal_busy := _is_modal_busy()
	_player_ctrl.set_input_locked(modal_busy)

	if modal_busy:
		if _prompt_panel != null:
			_prompt_panel.visible = false
		if ui_hud != null and not ui_hud.is_showcase_preview():
			ui_hud.hide_interact_prompt()
		return

	_active_prompt = _find_nearest_interactable(_player_ctrl.player_body.global_position)
	if ui_hud != null:
		if _prompt_panel != null:
			_prompt_panel.visible = false
		if _active_prompt.is_empty():
			if not ui_hud.is_showcase_preview():
				ui_hud.hide_interact_prompt()
		else:
			ui_hud.show_interact_prompt(str(_active_prompt.get("label", "[E] 互动")))
	elif _prompt_panel != null and _prompt_lbl != null:
		if _active_prompt.is_empty():
			_prompt_panel.visible = false
		else:
			_prompt_lbl.text = str(_active_prompt.get("label", "[E] 互动"))
			_prompt_panel.visible = true


func hide_all_interaction_ui() -> void:
	if _prompt_panel != null:
		_prompt_panel.visible = false
	if _elev_modal_wrap != null:
		_elev_modal_wrap.visible = false
		_elev_modal_open = false
	if prompt_layer != null:
		prompt_layer.visible = false
	if shop_ui != null:
		shop_ui.set_hud_visible(false)
		shop_ui.visible = false
	if speech_bubble != null:
		speech_bubble.visible = false
	if ui_hud != null:
		ui_hud.close_elevator_menu()
		ui_hud.hide_dialogue()
		ui_hud.hide_interact_prompt()


func _clear_existing() -> void:
	ui_hud = null
	_seamless_buildings_builder = null
	_locked_doors_builder = null
	audit_items.clear()
	_shops.clear()
	_doors.clear()
	_elev_calls.clear()
	for nd in spawned_npcs:
		var body := nd.get("body", null) as Node
		if is_instance_valid(body):
			body.queue_free()
	spawned_npcs.clear()
	for old_name in ["R21ShopUI", "R21DialogueRunner", "R21SpeechBubble", "R21PromptLayer", "R21InteriorBuilder", "R22TavernInteriorBuilder", "R21CachedInteriors"]:
		var prev := _actors_root.get_node_or_null(old_name)
		if prev != null:
			prev.queue_free()
	_cached_interiors.clear()
	_cached_interiors_root = null
	_active_interior_builder = null
	_active_interior_meta.clear()
	interior_builder = null
	tavern_builder = null


func _spawn_npcs(npc_list: Array) -> void:
	var fallback_villager := H.find_villager_glb("ch_")
	for nr in npc_list:
		var nd := nr as Dictionary
		var nid := str(nd.get("id", "villager"))
		var nname := str(nd.get("name", nid))
		var tier := str(nd.get("tier", "+24m"))
		var kind := str(nd.get("kind", "resident"))
		var pos := Vector3(float(nd.get("x", 0.0)), float(nd.get("y", 24.0)), float(nd.get("z", 0.0)))
		if _sup != null:
			var q := _sup.query_top_y(pos.x, pos.z, pos.y + 0.4, false)
			if bool(q["hit"]):
				pos.y = float(q["y"])
		var yaw := float(nd.get("yaw_deg", 0.0))

		var body := CharacterBody3D.new()
		body.name = "NPC_%s" % nid
		body.collision_layer = R24CollisionBuilder.LAYER_NPC
		body.collision_mask = R24CollisionBuilder.LAYER_WALKABLE | R24CollisionBuilder.LAYER_SOLID | R24CollisionBuilder.LAYER_GUARDRAIL
		body.position = pos
		body.rotation_degrees.y = yaw
		_actors_root.add_child(body)

		var col := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.30
		cap.height = HERO_HEIGHT_M
		col.shape = cap
		col.position = Vector3(0.0, HERO_HEIGHT_M * 0.5, 0.0)
		body.add_child(col)

		var explicit_glb := str(nd.get("model_glb", ""))
		var glb_path := explicit_glb if (not explicit_glb.is_empty() and ResourceLoader.exists(explicit_glb)) else _resolve_npc_glb(nid, fallback_villager)
		var vis := H.load_glb_node(glb_path)
		var rig: VoxelProceduralRig = null
		var base_vis_scale := Vector3.ONE
		if vis != null:
			vis.name = "Visual"
			body.add_child(vis)
			VoxelTownBuilderScript.apply_voxel_material_standards(vis, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
			var ab := H.compute_node_aabb(vis)
			if ab.size.y > 0.1:
				var sc := HERO_HEIGHT_M / ab.size.y
				vis.scale = Vector3.ONE * sc
				vis.position.y -= ab.position.y * sc
			base_vis_scale = vis.scale
			rig = VoxelProceduralRigScript.new()
			rig.name = "NPCRig"
			vis.add_child(rig)
			if not rig.setup(vis, {}):
				rig.queue_free()
				rig = null

		var waypoints: Array[Vector3] = []
		if kind == "patrol" and nd.has("patrol"):
			for w_raw in (nd["patrol"] as Array):
				var wa := w_raw as Array
				var wp := Vector3(float(wa[0]), float(wa[1]), float(wa[2]))
				if _sup != null:
					var qw := _sup.query_top_y(wp.x, wp.z, wp.y + 0.4, false)
					if bool(qw["hit"]):
						wp.y = float(qw["y"])
				waypoints.append(wp)

		var phase_seed := float(abs(nid.hash()) % 1000) / 1000.0 * TAU
		spawned_npcs.append({
			"id": nid,
			"name": nname,
			"title": str(nd.get("title", "")),
			"tier": tier,
			"kind": kind,
			"body": body,
			"visual": vis,
			"base_vis_scale": base_vis_scale,
			"rig": rig,
			"home_pos": pos,
			"home_yaw": yaw,
			"cur_body_yaw": yaw,
			"cur_head_yaw": 0.0,
			"cur_head_pitch": 0.0,
			"idle_phase": phase_seed,
			"idle_time": 0.0,
			"patrol": waypoints,
			"patrol_idx": 1 if waypoints.size() > 1 else 0,
			"speed": float(nd.get("speed", 1.4)),
			"line": str(nd.get("line", "")),
		})
		audit_items.append({
			"id": "npc_%s" % nid,
			"category": "npc",
			"tier": tier,
			"pos": pos,
			"size": Vector3(0.6, HERO_HEIGHT_M, 0.6),
			"yaw": yaw,
			"sample_mode": "center",
			"allow_water": false,
		})


func _resolve_npc_glb(nid: String, fallback_villager: String) -> String:
	if nid == "mia":
		return GLB_MIA
	var chibi_map := {
		"plaza_traveler_elias": VILLAGER_CHIBI_DIR.path_join("villager_01_traveler.glb"),
		"plaza_florist_iris": VILLAGER_CHIBI_DIR.path_join("villager_07_florist.glb"),
		"plaza_child_timo": VILLAGER_CHIBI_DIR.path_join("villager_06_kid.glb"),
		"plaza_housewife_claire": VILLAGER_CHIBI_DIR.path_join("villager_04_woman_rose.glb"),
		"plaza_artisan_bram": VILLAGER_CHIBI_DIR.path_join("villager_05_craftsman.glb"),
		"plaza_baker_martha": VILLAGER_CHIBI_DIR.path_join("villager_02_baker.glb"),
		"plaza_vendor_hugo": VILLAGER_CHIBI_DIR.path_join("villager_03_merchant.glb"),
		"plaza_vendor_nora": VILLAGER_CHIBI_DIR.path_join("villager_07_florist.glb"),
		"plaza_viewer_finn": VILLAGER_CHIBI_DIR.path_join("villager_08_diner.glb"),
		"plaza_scholar_adele": VILLAGER_CHIBI_DIR.path_join("villager_04_woman_rose.glb"),
		"morris": VILLAGER_CHIBI_DIR.path_join("villager_03_merchant.glb"),
		"guard_rain": VILLAGER_CHIBI_DIR.path_join("villager_01_traveler.glb"),
		"merchant_buck": VILLAGER_CHIBI_DIR.path_join("villager_03_merchant.glb"),
		"sailor_owen": VILLAGER_CHIBI_DIR.path_join("villager_08_diner.glb"),
		"smith_glenn": VILLAGER_CHIBI_DIR.path_join("villager_05_craftsman.glb"),
		"sister_clara": VILLAGER_CHIBI_DIR.path_join("villager_04_woman_rose.glb"),
		"watcher_harold": VILLAGER_CHIBI_DIR.path_join("villager_01_traveler.glb"),
	}
	if chibi_map.has(nid):
		var cp := str(chibi_map[nid])
		if ResourceLoader.exists(cp):
			return cp
	var p := H.find_villager_glb("villager_")
	if not p.is_empty():
		return p
	var default_chibi := VILLAGER_CHIBI_DIR.path_join("villager_08_diner.glb")
	if ResourceLoader.exists(default_chibi):
		return default_chibi
	return fallback_villager if not fallback_villager.is_empty() else GLB_MIA


func _setup_ui_and_runners() -> void:
	shop_ui = TownShopUIScript.new()
	shop_ui.name = "R21ShopUI"
	_actors_root.add_child(shop_ui)
	shop_ui.set_hud_visible(false)

	speech_bubble = FF9SpeechBubbleScript.new()
	speech_bubble.name = "R21SpeechBubble"
	speech_bubble.visible = false
	_actors_root.add_child(speech_bubble)

	dialogue_runner = DialogueRunnerScript.new()
	dialogue_runner.name = "R21DialogueRunner"
	_actors_root.add_child(dialogue_runner)
	dialogue_runner.bind_speech_bubble(null)
	var actor_map := {}
	for nd in spawned_npcs:
		actor_map[str(nd["id"])] = nd["body"]
	if _player_ctrl != null and _player_ctrl.player_body != null:
		actor_map["aren"] = _player_ctrl.player_body
		dialogue_runner.bind_actors(actor_map, _player_ctrl.player_cam, _player_ctrl.player_body)

	interior_builder = VoxelInteriorBuilderScript.new()
	interior_builder.name = "R21InteriorBuilder"
	interior_builder.position = INTERIOR_STAGE_ORIGIN
	_actors_root.add_child(interior_builder)

	prompt_layer = CanvasLayer.new()
	prompt_layer.name = "R21PromptLayer"
	prompt_layer.layer = 14
	_actors_root.add_child(prompt_layer)

	_prompt_panel = PanelContainer.new()
	_prompt_panel.visible = false
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.offset_left = -210
	_prompt_panel.offset_right = 210
	_prompt_panel.offset_top = -112
	_prompt_panel.offset_bottom = -64
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.11, 0.08, 0.05, 0.86)
	psb.border_color = Color("#E5C570")
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(8)
	psb.set_content_margin_all(10)
	_prompt_panel.add_theme_stylebox_override("panel", psb)
	prompt_layer.add_child(_prompt_panel)

	_prompt_lbl = Label.new()
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.add_theme_color_override("font_color", Color("#FFF3D0"))
	_prompt_lbl.add_theme_font_size_override("font_size", 16)
	_prompt_panel.add_child(_prompt_lbl)

	_build_elevator_floor_picker()


func _build_elevator_floor_picker() -> void:
	_elev_modal_wrap = Control.new()
	_elev_modal_wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	_elev_modal_wrap.visible = false
	prompt_layer.add_child(_elev_modal_wrap)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_elev_modal_wrap.add_child(cc)

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.09, 0.06, 0.94)
	sb.border_color = Color("#E0BD68")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", sb)
	cc.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var hdr := Label.new()
	hdr.text = "崖壁机械升降梯 · 请选择目的楼层"
	hdr.add_theme_color_override("font_color", Color("#F8E19C"))
	hdr.add_theme_font_size_override("font_size", 18)
	vbox.add_child(hdr)

	var stop_labels := ["0m 河港商业码头", "+12m 半山崖道平台", "+24m 晨风镇主广场"]
	for si in range(stop_labels.size()):
		var btn := Button.new()
		btn.text = "[%d] 前往 %s" % [si + 1, stop_labels[si]]
		btn.custom_minimum_size = Vector2(300, 40)
		var idx := si
		btn.pressed.connect(func(): _select_elevator_stop(idx))
		vbox.add_child(btn)

	var cancel := Button.new()
	cancel.text = "[Esc] 取消"
	cancel.pressed.connect(func(): _close_elevator_modal())
	vbox.add_child(cancel)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var kc := (event as InputEventKey).keycode
	if _elev_modal_open:
		if ui_hud != null and ui_hud.is_elevator_menu_open():
			return
		if kc == KEY_1:
			_select_elevator_stop(0)
		elif kc == KEY_2:
			_select_elevator_stop(1)
		elif kc == KEY_3:
			_select_elevator_stop(2)
		elif kc == KEY_ESCAPE:
			_close_elevator_modal()
		return
	if kc == KEY_E and not _is_modal_busy():
		_trigger_active_prompt()


func _trigger_active_prompt() -> void:
	if _active_prompt.is_empty():
		return
	var kind := str(_active_prompt.get("kind", ""))
	if kind == "npc":
		var nd := _active_prompt["data"] as Dictionary
		var nid := str(nd["id"])
		if nid in ["morris", "mia"] and dialogue_runner != null:
			if ui_hud != null:
				dialogue_runner.bind_speech_bubble(null)
				ui_hud.bind_dialogue_runner(dialogue_runner)
			if not dialogue_runner.start_scene("P0_S01"):
				if ui_hud != null:
					ui_hud.show_resident_dialogue(nid, str(nd["name"]), "欢迎来到新晨风镇！", 0.0)
				else:
					_show_toast("%s：欢迎来到新晨风镇！" % str(nd["name"]))
		else:
			var rline := _resident_line(nid, str(nd.get("line", "")))
			if ui_hud != null:
				ui_hud.show_resident_dialogue(nid, str(nd["name"]), rline, 0.0)
			else:
				_show_toast("%s：%s" % [str(nd["name"]), rline])
	elif kind == "shop":
		var sd := _active_prompt["data"] as Dictionary
		if shop_ui != null:
			shop_ui.visible = true
			shop_ui.open_service(str(sd.get("service", "item_shop")))
	elif kind == "indoor_service":
		var sv := _active_prompt["data"] as Dictionary
		if shop_ui != null:
			shop_ui.visible = true
			shop_ui.open_service(str(sv.get("service_type", sv.get("service", "inn_service"))))
	elif kind == "tavern_inn_rest":
		var rd := _active_prompt["data"] as Dictionary
		var gs := get_node_or_null("/root/GameState")
		var rest_cost := int(rd.get("cost_gold", 0))
		var toast_msg := "在晨风酒馆歇脚小憩，全队 HP 与 MP 已完全回复！"
		if gs != null:
			if gs.has_method("rest_at_inn"):
				var rres := gs.call("rest_at_inn", rest_cost) as Dictionary
				if not bool(rres.get("ok", true)):
					toast_msg = str(rres.get("msg", toast_msg))
				elif rest_cost > 0:
					toast_msg = str(rres.get("msg", toast_msg))
			elif gs.has_method("restore_party_for_retry"):
				gs.call("restore_party_for_retry")
		if ui_hud != null and ui_hud.has_method("refresh_party_stats"):
			ui_hud.call("refresh_party_stats")
		_show_toast(toast_msg)
	elif kind == "indoor_npc":
		var ind := _active_prompt["data"] as Dictionary
		var nid := str(ind.get("id", "indoor_npc"))
		var portrait_id := str(ind.get("portrait_id", nid))
		var nname := str(ind.get("name", nid))
		var pages: Array[String] = []
		var lines_v: Variant = ind.get("lines", [])
		if lines_v is Array:
			for lv in (lines_v as Array):
				var s := str(lv).strip_edges()
				if not s.is_empty():
					pages.append(s)
		if pages.is_empty():
			var single := str(ind.get("line", "欢迎来到晨风酒馆！")).strip_edges()
			pages.append(single if not single.is_empty() else "欢迎来到晨风酒馆！")
		if ui_hud != null:
			if pages.size() > 1 and ui_hud.has_method("show_resident_dialogue_pages"):
				ui_hud.call("show_resident_dialogue_pages", portrait_id, nname, pages, 0.0)
			else:
				ui_hud.show_resident_dialogue(portrait_id, nname, pages[0], 0.0)
		else:
			_show_toast("%s：%s" % [nname, pages[0]])
	elif kind == "locked_door":
		_show_toast("这扇门上了锁，暂时进不去。")
	elif kind == "door":
		var dd := _active_prompt["data"] as Dictionary
		_enter_interior(dd)
	elif kind == "interior_exit":
		_exit_interior()
	elif kind == "elev_call":
		var cp := _active_prompt["data"] as Dictionary
		if _links_builder != null:
			_links_builder.move_to_stop(int(cp.get("stop_idx", 2)))
			_show_toast("升降梯正前往：%s" % str(cp.get("label", "停靠站")))
	elif kind == "elev_car":
		_elev_modal_open = true
		if ui_hud != null:
			var cur_stop := _links_builder.get_current_stop_idx() if _links_builder != null else 2
			ui_hud.open_elevator_menu(cur_stop)
			if _elev_modal_wrap != null:
				_elev_modal_wrap.visible = false
		elif _elev_modal_wrap != null:
			_elev_modal_wrap.visible = true


func _select_elevator_stop(stop_idx: int) -> void:
	_close_elevator_modal()
	if _links_builder != null:
		_links_builder.move_to_stop(stop_idx)
		_show_toast("升降梯启动 -> 第 %d 层" % [stop_idx + 1])


func _close_elevator_modal() -> void:
	_elev_modal_open = false
	if _elev_modal_wrap != null:
		_elev_modal_wrap.visible = false
	if ui_hud != null and ui_hud.is_elevator_menu_open():
		ui_hud.close_elevator_menu()


func _collect_interior_body_layers(node: Node, out: Array[Dictionary]) -> void:
	if node == null:
		return
	if node is StaticBody3D:
		var sb := node as StaticBody3D
		out.append({"body": sb, "layer": sb.collision_layer})
	for ch in node.get_children():
		_collect_interior_body_layers(ch, out)


func _set_cached_room_active(entry: Dictionary, active: bool) -> void:
	var slot := entry.get("slot", null) as Node3D
	if slot != null and is_instance_valid(slot):
		slot.visible = active
		slot.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	for bl in (entry.get("body_layers", []) as Array):
		var sb := (bl as Dictionary).get("body", null) as StaticBody3D
		if sb != null and is_instance_valid(sb):
			sb.collision_layer = int((bl as Dictionary).get("layer", 0)) if active else 0


func _precache_all_interiors() -> void:
	if _actors_root == null:
		return
	_cached_interiors_root = Node3D.new()
	_cached_interiors_root.name = "R21CachedInteriors"
	_actors_root.add_child(_cached_interiors_root)

	for dd in _doors:
		var room_id := str(dd.get("room_id", ""))
		if room_id.is_empty() or room_id in ["tavern_inn", "adventurer_guild_hq"] or _cached_interiors.has(room_id):
			continue
		var slot := Node3D.new()
		slot.name = "CachedRoom_%s" % room_id
		_cached_interiors_root.add_child(slot)

		var rb: Node = null
		if room_id == "tavern_inn":
			rb = R24TavernInteriorBuilderScript.new()
		else:
			rb = VoxelInteriorBuilderScript.new()
		rb.name = "Builder_%s" % room_id
		rb.position = INTERIOR_STAGE_ORIGIN
		slot.add_child(rb)

		var rlights := Node3D.new()
		rlights.name = "Lights_%s" % room_id
		slot.add_child(rlights)

		if _lighting_rig != null:
			_lighting_rig.clear_interior_lights()
		var meta := rb.call("build_interior", room_id, _lighting_rig, INTERIOR_STAGE_ORIGIN) as Dictionary
		if _lighting_rig != null:
			_lighting_rig.detach_interior_lights_to(rlights)
		if meta.is_empty():
			slot.queue_free()
			continue

		_fix_interior_collision_layers(rb)
		var body_layers: Array[Dictionary] = []
		_collect_interior_body_layers(rb, body_layers)
		var entry := {
			"slot": slot,
			"builder": rb,
			"meta": meta,
			"body_layers": body_layers,
		}
		_set_cached_room_active(entry, false)
		_cached_interiors[room_id] = entry


func _enter_interior(door_spec: Dictionary) -> void:
	if _player_ctrl == null or _player_ctrl.player_body == null:
		return
	var room_id := str(door_spec.get("room_id", "tavern_inn"))
	_active_door_return = door_spec
	var meta: Dictionary = {}
	if _cached_interiors.has(room_id):
		if _in_interior and _cached_interiors.has(_current_room_id):
			_set_cached_room_active(_cached_interiors[_current_room_id] as Dictionary, false)
		var entry := _cached_interiors[room_id] as Dictionary
		_set_cached_room_active(entry, true)
		var eb: Node = entry["builder"] as Node
		_active_interior_builder = eb
		if eb is R24TavernInteriorBuilder:
			tavern_builder = eb as R24TavernInteriorBuilder
		elif eb is VoxelInteriorBuilder:
			interior_builder = eb as VoxelInteriorBuilder
		meta = entry["meta"] as Dictionary
	else:
		var fb_builder: Node = null
		if room_id == "tavern_inn":
			if tavern_builder == null or not is_instance_valid(tavern_builder):
				tavern_builder = R24TavernInteriorBuilderScript.new()
				tavern_builder.name = "R22TavernInteriorBuilder"
				tavern_builder.position = INTERIOR_STAGE_ORIGIN
				_actors_root.add_child(tavern_builder)
			fb_builder = tavern_builder
		else:
			fb_builder = interior_builder
		if fb_builder == null:
			return
		_active_interior_builder = fb_builder
		meta = fb_builder.call("build_interior", room_id, _lighting_rig, INTERIOR_STAGE_ORIGIN) as Dictionary
		if meta.is_empty():
			_show_toast("室内场景暂不可用：%s" % room_id)
			return
		_fix_interior_collision_layers(fb_builder)
	_in_interior = true
	_current_room_id = room_id
	_current_room_title = str(meta.get("title", room_id))
	_active_interior_meta = meta
	_active_floor_layers.clear()
	_active_floor_idx = 0
	for fl_v in (meta.get("floor_layers", []) as Array):
		if fl_v is Dictionary:
			_active_floor_layers.append(fl_v as Dictionary)
	_active_cutaway_walls.clear()
	for cw_v in (meta.get("cutaway_walls", []) as Array):
		if cw_v is Dictionary:
			_active_cutaway_walls.append(cw_v as Dictionary)
	if _world_builder != null and _world_builder.has_method("set_world_visible"):
		_world_builder.call("set_world_visible", false)
	_set_exterior_npcs_visible(false)
	if _lighting_rig != null:
		_lighting_rig.apply_lighting_mode("interior_warm")
	var enter_world := meta.get("spawn_world_pos", INTERIOR_STAGE_ORIGIN + Vector3(0.0, 0.0, 4.5)) as Vector3
	_interior_exit_pos = meta.get("exit_world_pos", INTERIOR_STAGE_ORIGIN + Vector3(0.0, 0.0, 6.0)) as Vector3
	var custom_spawn: Variant = door_spec.get("entry_spawn_offset", door_spec.get("floor_spawn_local", null))
	var has_custom_spawn := false
	var spawn_off_v3 := Vector3.ZERO
	if custom_spawn is Vector3:
		has_custom_spawn = true
		spawn_off_v3 = custom_spawn as Vector3
	elif custom_spawn is Array and (custom_spawn as Array).size() >= 3:
		var sa := custom_spawn as Array
		has_custom_spawn = true
		spawn_off_v3 = Vector3(float(sa[0]), float(sa[1]), float(sa[2]))
	if has_custom_spawn:
		enter_world = INTERIOR_STAGE_ORIGIN + spawn_off_v3
		_interior_exit_pos = INTERIOR_STAGE_ORIGIN + Vector3(spawn_off_v3.x, spawn_off_v3.y, spawn_off_v3.z - 1.4)
	var enter_yaw := float(door_spec.get("entry_yaw", 180.0))
	var rec_dist := clampf(float(meta.get("recommended_cam_dist", 15.8)) * 0.72, 8.5, 12.0)
	_player_ctrl.set_in_interior_mode(true, _current_room_title, enter_world)
	_player_ctrl.snap_player_and_camera(enter_world, enter_yaw, 0.0, -34.0, rec_dist)
	_player_ctrl.reset_actor_interpolation()
	_update_interior_floor_slicing()
	_update_interior_cutaway_walls()


func _exit_interior() -> void:
	var prev_room_id := _current_room_id
	_in_interior = false
	_current_room_id = ""
	_current_room_title = ""
	_active_floor_layers.clear()
	_active_floor_idx = 0
	_active_cutaway_walls.clear()
	_active_interior_meta.clear()
	if _cached_interiors.has(prev_room_id):
		_set_cached_room_active(_cached_interiors[prev_room_id] as Dictionary, false)
	else:
		if _active_interior_builder != null and is_instance_valid(_active_interior_builder) and _active_interior_builder.has_method("clear_interior"):
			_active_interior_builder.call("clear_interior")
		elif interior_builder != null:
			interior_builder.clear_interior()
		if _lighting_rig != null:
			_lighting_rig.clear_interior_lights()
	_active_interior_builder = null
	if _lighting_rig != null:
		_lighting_rig.apply_lighting_mode("s3_golden_hour_3c")
	if _world_builder != null and _world_builder.has_method("set_world_visible"):
		_world_builder.call("set_world_visible", true)
	_set_exterior_npcs_visible(true)
	var ret_arr := _active_door_return.get("exit_return", [-0.5, 24.0, -20.0]) as Array
	var ret_pos := Vector3(float(ret_arr[0]), float(ret_arr[1]), float(ret_arr[2]))
	var ret_yaw := float(_active_door_return.get("exit_yaw", 0.0))
	if _player_ctrl != null:
		_player_ctrl.set_in_interior_mode(false, "")
		_player_ctrl.snap_player_and_camera(ret_pos, ret_yaw, ret_yaw, -13.5, 6.0)
		_player_ctrl.reset_actor_interpolation()


func _set_exterior_npcs_visible(vis: bool) -> void:
	for nd in spawned_npcs:
		var nb := nd.get("body", null) as CharacterBody3D
		if nb != null and is_instance_valid(nb):
			nb.visible = vis
			nb.velocity = Vector3.ZERO
			nb.collision_layer = R24CollisionBuilder.LAYER_NPC if vis else 0
			if vis:
				nb.reset_physics_interpolation()


func _fix_interior_collision_layers(node: Node) -> void:
	if node == null:
		return
	if node is StaticBody3D:
		var sb := node as StaticBody3D
		if sb.name.begins_with("Walkable_"):
			sb.collision_layer = R24CollisionBuilder.LAYER_WALKABLE
		else:
			sb.collision_layer = R24CollisionBuilder.LAYER_SOLID
		sb.collision_mask = 0
	for ch in node.get_children():
		_fix_interior_collision_layers(ch)


func _update_interior_floor_slicing() -> void:
	if _player_ctrl == null or _player_ctrl.player_body == null:
		return
	var rel_y := _player_ctrl.player_body.global_position.y - INTERIOR_STAGE_ORIGIN.y
	if _current_room_id == "tavern_inn" and _active_interior_builder != null and is_instance_valid(_active_interior_builder) and _active_interior_builder.has_method("update_floor_slicing"):
		_active_interior_builder.call("update_floor_slicing", rel_y)
		_active_floor_idx = 1 if rel_y >= 1.90 else 0
		return
	if _active_floor_layers.is_empty():
		return
	var best_idx := 0
	var best_diff := 9999.0
	for i in range(_active_floor_layers.size()):
		var fl := _active_floor_layers[i]
		var fy := float(fl.get("y_base", 0.0))
		if rel_y >= fy - 0.85:
			var diff := absf(rel_y - fy)
			if diff < best_diff:
				best_diff = diff
				best_idx = i
	_active_floor_idx = best_idx
	var cur_fy := float(_active_floor_layers[_active_floor_idx].get("y_base", 0.0))
	for i in range(_active_floor_layers.size()):
		var fl := _active_floor_layers[i]
		var fy := float(fl.get("y_base", 0.0))
		var vroot: Variant = fl.get("visual_root", null)
		if vroot is Node3D and is_instance_valid(vroot):
			(vroot as Node3D).visible = (fy <= cur_fy + 0.1)


func _find_nearest_interactable(ppos: Vector3) -> Dictionary:
	if _in_interior:
		var ibest := {}
		var ibest_d := 999.0
		var d_exit := ppos.distance_to(_interior_exit_pos)
		if d_exit <= 2.6:
			ibest_d = d_exit
			ibest = {"kind": "interior_exit", "label": "[E] 离开室内回到晨风镇"}
		if not _active_interior_meta.is_empty():
			for sv_v in (_active_interior_meta.get("service_points", []) as Array):
				if not (sv_v is Dictionary):
					continue
				var sv := sv_v as Dictionary
				var wpos := sv.get("world_pos", INTERIOR_STAGE_ORIGIN + (sv.get("pos", Vector3.ZERO) as Vector3)) as Vector3
				if absf(ppos.y - wpos.y) > 1.8:
					continue
				var rad := float(sv.get("radius", 2.35))
				var dist := ppos.distance_to(wpos)
				if dist <= rad and dist < ibest_d:
					ibest_d = dist
					ibest = {"kind": "indoor_service", "label": str(sv.get("label", "[E] 酒馆服务")), "data": sv}
			for ind_v in (_active_interior_meta.get("indoor_npcs", []) as Array):
				if not (ind_v is Dictionary):
					continue
				var ind := ind_v as Dictionary
				var npos := ind.get("world_pos", Vector3.ZERO) as Vector3
				if absf(ppos.y - npos.y) > 1.8:
					continue
				var dist := ppos.distance_to(npos)
				if dist <= 2.4 and dist < ibest_d:
					ibest_d = dist
					ibest = {"kind": "indoor_npc", "label": "[E] 与 %s 对话" % str(ind.get("name", "居民")), "data": ind}
		return ibest

	var best := {}
	var best_d := 999.0

	if _seamless_buildings_builder != null and is_instance_valid(_seamless_buildings_builder) and _seamless_buildings_builder.has_method("get_seamless_interactables"):
		var s_list: Variant = _seamless_buildings_builder.call("get_seamless_interactables")
		if s_list is Array:
			for sv_v in (s_list as Array):
				if not (sv_v is Dictionary):
					continue
				var sv := sv_v as Dictionary
				if not bool(sv.get("enabled", true)):
					continue
				var wpos := Vector3.ZERO
				var pos_v: Variant = sv.get("world_pos", sv.get("pos", Vector3.ZERO))
				if pos_v is Vector3:
					wpos = pos_v as Vector3
				elif pos_v is Array and (pos_v as Array).size() >= 3:
					var pa := pos_v as Array
					wpos = Vector3(float(pa[0]), float(pa[1]), float(pa[2]))
				if absf(ppos.y - wpos.y) > float(sv.get("max_dy", 1.8)):
					continue
				var rad := float(sv.get("radius", 2.35))
				var dist := ppos.distance_to(wpos)
				if dist <= rad and dist < best_d:
					best_d = dist
					var skind := str(sv.get("kind", "indoor_npc"))
					var slbl := str(sv.get("label", ""))
					if slbl.is_empty():
						if skind == "tavern_inn_rest":
							slbl = "[E] 旅馆休息（回复全队 HP/MP）"
						elif skind == "indoor_npc":
							slbl = "[E] 与 %s 对话" % str(sv.get("name", "居民"))
						else:
							slbl = "[E] 互动"
					best = {"kind": skind, "label": slbl, "data": sv}

	for dd in _doors:
		var parr := dd.get("pos", [0, 0, 0]) as Array
		var dp := Vector3(float(parr[0]), float(parr[1]), float(parr[2]))
		var dist := ppos.distance_to(dp)
		if dist <= float(dd.get("radius", 2.6)) and dist < best_d:
			best_d = dist
			best = {"kind": "door", "label": str(dd.get("label", "[E] 进入室内")), "data": dd}

	for sd in _shops:
		var sp := Vector3(float(sd.get("x", 0.0)), float(sd.get("y", 24.0)), float(sd.get("z", 0.0)))
		var dist := ppos.distance_to(sp)
		if dist <= 3.0 and dist < best_d:
			best_d = dist
			best = {"kind": "shop", "label": str(sd.get("label", "[E] 打开商店")), "data": sd}

	for cp in _elev_calls:
		var ca := cp.get("pos", [0, 0, 0]) as Array
		var cpos := Vector3(float(ca[0]), float(ca[1]), float(ca[2]))
		var dist := ppos.distance_to(cpos)
		if dist <= 2.4 and dist < best_d:
			best_d = dist
			best = {"kind": "elev_call", "label": "[E] 呼叫升降梯（%s）" % str(cp.get("label", "")), "data": cp}

	if _links_builder != null and not _links_builder.is_elevator_moving():
		var car_c := _links_builder.get_elevator_car_deck_center()
		if absf(ppos.x - car_c.x) < 1.9 and absf(ppos.z - car_c.z) < 1.9 and absf(ppos.y - car_c.y) < 1.2:
			return {"kind": "elev_car", "label": "[E] 升降梯选层（0m / +12m / +24m）"}

	for nd in spawned_npcs:
		var nb := nd.get("body", null) as CharacterBody3D
		if nb == null:
			continue
		var dist := ppos.distance_to(nb.global_position)
		if dist <= 2.4 and dist < best_d:
			best_d = dist
			best = {"kind": "npc", "label": "[E] 与 %s 对话" % str(nd["name"]), "data": nd}

	if _locked_doors_builder != null and is_instance_valid(_locked_doors_builder) and _locked_doors_builder.has_method("find_nearest_locked_door"):
		var ld_v: Variant = _locked_doors_builder.call("find_nearest_locked_door", ppos)
		if ld_v is Dictionary and not (ld_v as Dictionary).is_empty():
			var ld := ld_v as Dictionary
			var ld_dist := float(ld.get("dist", 999.0))
			if ld_dist <= 2.3 and ld_dist < best_d:
				best_d = ld_dist
				best = {"kind": "locked_door", "label": str(ld.get("label", "门锁着")), "data": ld}

	return best


func _step_patrol_npcs(dt: float) -> void:
	var player_pos := _player_ctrl.player_body.global_position if (_player_ctrl != null and _player_ctrl.player_body != null) else Vector3(9999, 0, 9999)
	for nd in spawned_npcs:
		var nb := nd.get("body", null) as CharacterBody3D
		if nb == null:
			continue
		var rig := nd.get("rig", null) as VoxelProceduralRig
		if str(nd["kind"]) != "patrol":
			if rig != null:
				rig.set_motion_state("idle", Vector3.ZERO, true)
				rig.update_rig(dt, nb.global_position, nb.rotation_degrees.y, Vector3.ZERO, true)
			_apply_standing_npc_idle(nd, nb, rig, dt, player_pos, float(nd.get("home_yaw", 0.0)))
			continue
		var wps: Array[Vector3] = nd["patrol"]
		if wps.size() < 2:
			if rig != null:
				rig.set_motion_state("idle", Vector3.ZERO, true)
				rig.update_rig(dt, nb.global_position, nb.rotation_degrees.y, Vector3.ZERO, true)
			_apply_standing_npc_idle(nd, nb, rig, dt, player_pos, float(nd.get("home_yaw", 0.0)))
			continue
		if nb.global_position.distance_to(player_pos) < 1.9:
			nb.velocity = Vector3.ZERO
			if rig != null:
				rig.set_motion_state("idle", Vector3.ZERO, true)
				rig.update_rig(dt, nb.global_position, nb.rotation_degrees.y, Vector3.ZERO, true)
			_apply_standing_npc_idle(nd, nb, rig, dt, player_pos, nb.rotation_degrees.y)
			continue

		if rig != null and rig.part_torso != null:
			rig.part_torso.scale = Vector3.ONE
		var idx := int(nd["patrol_idx"]) % wps.size()
		var tgt := wps[idx]
		var diff := tgt - nb.global_position
		var h := Vector2(diff.x, diff.z)
		if h.length() < 0.35:
			nd["patrol_idx"] = (idx + 1) % wps.size()
			continue
		var dir := Vector3(h.x, 0.0, h.y).normalized()
		var spd := float(nd.get("speed", 1.4))
		nb.velocity = Vector3(dir.x * spd, 0.0, dir.z * spd)
		nb.rotation_degrees.y = rad_to_deg(atan2(dir.x, dir.z))
		nd["cur_body_yaw"] = nb.rotation_degrees.y
		nb.move_and_slide()
		if rig != null:
			rig.set_motion_state("walk", nb.velocity, true)
			rig.update_rig(dt, nb.global_position, nb.rotation_degrees.y, nb.velocity, true)


func _apply_standing_npc_idle(
	nd: Dictionary,
	nb: CharacterBody3D,
	rig: VoxelProceduralRig,
	dt: float,
	player_pos: Vector3,
	anchor_yaw_deg: float
) -> void:
	var step_dt := clampf(dt, 0.0, 0.1)
	var t := float(nd.get("idle_time", 0.0)) + step_dt
	nd["idle_time"] = t
	var phase := float(nd.get("idle_phase", 0.0))

	# 1. Determine body & head glance target: smoothly look toward Aren within 4.5m,
	#    otherwise periodic natural look-around glances across the plaza.
	var to_player := player_pos - nb.global_position
	var hdist := Vector2(to_player.x, to_player.z).length()
	var player_near := (hdist <= 4.5 and absf(to_player.y) < 2.4)

	var tgt_body_yaw := anchor_yaw_deg
	var tgt_head_yaw := 0.0
	var tgt_head_pitch := 0.0

	if player_near and hdist > 0.25:
		var look_world_deg := rad_to_deg(atan2(to_player.x, to_player.z))
		var rel_deg := rad_to_deg(angle_difference(deg_to_rad(anchor_yaw_deg), deg_to_rad(look_world_deg)))
		if str(nd.get("kind", "resident")) != "patrol":
			tgt_body_yaw = anchor_yaw_deg + clampf(rel_deg * 0.45, -36.0, 36.0)
			tgt_head_yaw = clampf(rel_deg * 0.55, -48.0, 48.0)
		else:
			tgt_body_yaw = look_world_deg
			tgt_head_yaw = 0.0
		tgt_head_pitch = clampf(-rad_to_deg(atan2(to_player.y, maxf(0.8, hdist))) * 0.4, -10.0, 10.0)
	else:
		# Periodic ambient look-around cycle (4.6s..6.2s period per NPC)
		var glance_wave := sin(t * 0.62 + phase * 1.3) * 0.65 + sin(t * 1.18 + phase * 2.1) * 0.35
		tgt_head_yaw = clampf(glance_wave * 28.0, -28.0, 28.0)
		tgt_head_pitch = sin(t * 0.95 + phase) * 3.5
		if str(nd.get("kind", "resident")) != "patrol":
			tgt_body_yaw = anchor_yaw_deg + sin(t * 0.48 + phase) * 4.2

	var lerp_a := clampf(step_dt * 4.5, 0.0, 1.0)
	var cur_body_yaw := rad_to_deg(lerp_angle(deg_to_rad(float(nd.get("cur_body_yaw", anchor_yaw_deg))), deg_to_rad(tgt_body_yaw), lerp_a))
	var cur_head_yaw := lerpf(float(nd.get("cur_head_yaw", 0.0)), tgt_head_yaw, lerp_a)
	var cur_head_pitch := lerpf(float(nd.get("cur_head_pitch", 0.0)), tgt_head_pitch, lerp_a)
	nd["cur_body_yaw"] = cur_body_yaw
	nd["cur_head_yaw"] = cur_head_yaw
	nd["cur_head_pitch"] = cur_head_pitch
	if str(nd.get("kind", "resident")) != "patrol":
		nb.rotation_degrees.y = cur_body_yaw

	# 2. Gentle breathing scale/bob & conversational sway/gestures
	var breath := sin(t * 2.15 + phase)
	var gesture_gate := clampf(sin(t * 0.78 + phase * 1.9) * 1.4 - 0.15, 0.0, 1.0)
	var gesture_pulse := sin(t * 3.1 + phase * 0.8) * gesture_gate
	var sway_roll := sin(t * 1.05 + phase * 1.4) * 1.8

	if rig != null:
		if rig.part_torso != null:
			rig.part_torso.position.y += breath * 0.009
			rig.part_torso.scale = Vector3(1.0 + breath * 0.018, 1.0 - breath * 0.012, 1.0 + breath * 0.018)
			rig.part_torso.rotation_degrees.z += sway_roll
			rig.part_torso.rotation_degrees.y += sin(t * 0.7 + phase) * 2.2
		if rig.part_head != null:
			rig.part_head.rotation_degrees.y += cur_head_yaw
			rig.part_head.rotation_degrees.x += cur_head_pitch + gesture_pulse * 4.5 + breath * 0.8
		if rig.part_upper_arm_r != null:
			rig.part_upper_arm_r.rotation_degrees.x += -gesture_pulse * 12.0 - breath * 1.4
			rig.part_upper_arm_r.rotation_degrees.z += -gesture_gate * 4.5
		if rig.part_lower_arm_r != null:
			rig.part_lower_arm_r.rotation_degrees.x += -gesture_pulse * 14.0
		if rig.part_upper_arm_l != null:
			rig.part_upper_arm_l.rotation_degrees.x += gesture_pulse * 7.5 + breath * 1.2
			rig.part_upper_arm_l.rotation_degrees.z += gesture_gate * 3.5
	else:
		var vis := nd.get("visual", null) as Node3D
		if vis != null and is_instance_valid(vis):
			var bsc := nd.get("base_vis_scale", Vector3.ONE) as Vector3
			vis.scale = Vector3(bsc.x * (1.0 + breath * 0.014), bsc.y * (1.0 + breath * 0.018), bsc.z * (1.0 + breath * 0.014))
			vis.rotation_degrees.z = sway_roll * 0.6


func _resident_line(nid: String, fallback_line: String = "") -> String:
	match nid:
		"guard_rain": return "七孔长桥扩到 7.6 米宽后，商队马车进出风铃广场顺畅多了！"
		"merchant_buck": return "中层悬崖栈道全线拉通，东翼观景台生意也红火起来了。"
		"sailor_owen": return "0 米码头往南扩建了三倍，三条帆船靠泊稳稳当当。"
		"smith_glenn": return "铁匠铺新打的长剑刚出炉，快去边上的露台武器铺看看。"
		"sister_clara": return "圣堂高台就在眼前，微风穿过风铃声让人格外安宁。"
		"watcher_harold": return "站在 +46m 了望台能一眼看尽新晨风镇五层阶梯全貌！"
		"plaza_traveler_elias": return "中心喷泉周围新铺了环形石砖花纹，逛起来特别热闹。"
		"plaza_florist_iris": return "西侧栏杆旁摆满新砌石花坛，站这儿能望见整条七孔长桥和金色麦田呢！"
		"plaza_child_timo": return "快看那边的大风车和彩旗绳！我每天都要绕着喷泉跑三圈！"
		"plaza_housewife_claire": return "刚才在米娅的面包坊买了蜂蜜面包，再去杂货摊挑点鲜果。"
		"plaza_artisan_bram": return "东边行会和北面崖壁小巷的门窗全都翻新装上了花箱，走起来别有一番风味。"
		"plaza_baker_martha": return "南边集市大棚刚开张，满车面粉和甜果正好赶上早市。"
		"plaza_vendor_hugo": return "新鲜采摘的苹果柑橘和优质布匹，欢迎随时来挑一挑！"
		"plaza_vendor_nora": return "花束、奶酪和旅途干粮都摆得整整齐齐，祝你们旅途愉快！"
		"plaza_viewer_finn": return "夕阳照在西边麦田和七孔长桥上时，整个晨风镇都在发光。"
		"plaza_scholar_adele": return "告示牌上贴着圣堂庆典和商会委托，沿东北阶梯就能一路登上风铃圣堂。"
		_: return fallback_line if not fallback_line.is_empty() else "晨风镇的微风今天格外暖和。"


func _is_modal_busy() -> bool:
	if _elev_modal_open:
		return true
	if shop_ui != null and shop_ui.is_menu_open():
		return true
	if dialogue_runner != null and dialogue_runner.is_active():
		return true
	if ui_hud != null and not ui_hud.is_showcase_preview():
		if ui_hud.is_dialogue_visible() or ui_hud.is_elevator_menu_open():
			return true
	return false


func _show_toast(msg: String) -> void:
	if shop_ui != null:
		shop_ui.visible = true
		shop_ui.show_toast(msg, 2.8)


func _update_interior_cutaway_walls() -> void:
	if not _in_interior or _active_cutaway_walls.is_empty() or _player_ctrl == null or _player_ctrl.player_cam == null or _player_ctrl.player_body == null:
		return
	var focus := _player_ctrl.player_body.global_position
	var cam_pos := _player_ctrl.player_cam.global_position
	var cam_xz := Vector2(cam_pos.x - focus.x, cam_pos.z - focus.z)
	if cam_xz.length_squared() < 0.001:
		return
	cam_xz = cam_xz.normalized()
	for cw in _active_cutaway_walls:
		var node: Variant = cw.get("node", null)
		if not (node is Node3D) or not is_instance_valid(node):
			continue
		var out_dir: Vector2 = cw.get("outward_dir", Vector2.ZERO) as Vector2
		if out_dir.length_squared() > 0.001:
			out_dir = out_dir.normalized()
		(node as Node3D).visible = (out_dir.dot(cam_xz) <= CUTAWAY_HIDE_DOT)


func trigger_interact() -> Dictionary:
	if _player_ctrl == null or _player_ctrl.player_body == null:
		return {"ok": false, "action": "none"}
	_active_prompt = _find_nearest_interactable(_player_ctrl.player_body.global_position)
	if _active_prompt.is_empty():
		return {"ok": false, "action": "none"}
	var kind := str(_active_prompt.get("kind", ""))
	_trigger_active_prompt()
	return {"ok": true, "action": kind, "label": str(_active_prompt.get("label", ""))}


func advance_dialogue() -> void:
	if dialogue_runner != null and dialogue_runner.is_active():
		dialogue_runner.advance_or_confirm()
	elif ui_hud != null and ui_hud.is_dialogue_visible() and not ui_hud.is_showcase_preview():
		if ui_hud.has_method("advance_resident_dialogue"):
			ui_hud.call("advance_resident_dialogue")
		else:
			ui_hud.hide_dialogue()


func select_elevator_stop(stop_idx: int) -> void:
	_select_elevator_stop(stop_idx)


func close_active_ui() -> void:
	if _elev_modal_open:
		_close_elevator_modal()
	if shop_ui != null and shop_ui.is_menu_open():
		shop_ui.close_menu()
	if dialogue_runner != null and dialogue_runner.is_active():
		dialogue_runner.stop_dialogue(true)
	if ui_hud != null and not ui_hud.is_showcase_preview():
		if ui_hud.is_elevator_menu_open():
			ui_hud.close_elevator_menu()
		if ui_hud.is_dialogue_visible():
			ui_hud.hide_dialogue()
	if _player_ctrl != null:
		_player_ctrl.set_input_locked(false)


func exit_interior_if_inside() -> void:
	if _in_interior:
		_exit_interior()


func get_cached_interior_meta(room_id: String) -> Dictionary:
	if _cached_interiors.has(room_id):
		var entry := _cached_interiors[room_id] as Dictionary
		return (entry.get("meta", {}) as Dictionary).duplicate(true)
	return {}


func get_active_interior_meta() -> Dictionary:
	if _in_interior and not _active_interior_meta.is_empty():
		return _active_interior_meta.duplicate(true)
	return {}


func enter_interior_by_room_id(room_id: String) -> bool:
	if room_id in ["tavern_inn", "adventurer_guild_hq"]:
		return false
	for dd in _doors:
		if str(dd.get("room_id", "")) == room_id:
			_enter_interior(dd)
			return _in_interior
	if _cached_interiors.has(room_id):
		_enter_interior({"id": "direct_" + room_id, "room_id": room_id, "exit_return": [-0.5, 24.0, -20.0], "exit_yaw": 6.0})
		return _in_interior
	return false


func get_interaction_state() -> Dictionary:
	var vis_cut := 0
	for cw in _active_cutaway_walls:
		var node: Variant = cw.get("node", null)
		if node is Node3D and is_instance_valid(node) and (node as Node3D).visible:
			vis_cut += 1
	var hud_dlg := ui_hud != null and not ui_hud.is_showcase_preview() and ui_hud.is_dialogue_visible()
	var hud_elev := ui_hud != null and not ui_hud.is_showcase_preview() and ui_hud.is_elevator_menu_open()
	var in_seamless := false
	var seamless_bld := ""
	var seamless_fl := -1
	if _player_ctrl != null and is_instance_valid(_player_ctrl) and _player_ctrl.has_method("get_seamless_interior_state"):
		var ss := _player_ctrl.get_seamless_interior_state()
		in_seamless = bool(ss.get("in_seamless_interior", false))
		seamless_bld = str(ss.get("building_id", ""))
		seamless_fl = int(ss.get("floor_idx", -1))
	var nearest_locked_id := ""
	if str(_active_prompt.get("kind", "")) == "locked_door":
		var apd: Variant = _active_prompt.get("data", {})
		if apd is Dictionary:
			nearest_locked_id = str((apd as Dictionary).get("id", ""))
	elif _locked_doors_builder != null and is_instance_valid(_locked_doors_builder) and _locked_doors_builder.has_method("find_nearest_locked_door") and _player_ctrl != null and _player_ctrl.player_body != null:
		var ld_now: Variant = _locked_doors_builder.call("find_nearest_locked_door", _player_ctrl.player_body.global_position)
		if ld_now is Dictionary and not (ld_now as Dictionary).is_empty():
			nearest_locked_id = str((ld_now as Dictionary).get("id", ""))
	return {
		"in_interior": _in_interior,
		"current_room_id": _current_room_id,
		"in_seamless_interior": in_seamless,
		"seamless_building_id": seamless_bld,
		"seamless_floor_idx": seamless_fl,
		"nearest_locked_door_id": nearest_locked_id,
		"shop_open": shop_ui != null and shop_ui.is_menu_open(),
		"dialogue_active": (dialogue_runner != null and dialogue_runner.is_active()) or hud_dlg,
		"elev_modal_open": _elev_modal_open or hud_elev,
		"active_prompt": str(_active_prompt.get("label", "")),
		"visible_cutaway_walls": vis_cut,
		"total_cutaway_walls": _active_cutaway_walls.size(),
	}
