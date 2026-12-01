extends Node
class_name C4TownInteractionManager

## Round 21 Stage C4 Town Interactions Manager
## Loads 8 NPCs, 3 Shops, 3 Enterable Doors, and 3 Elevator Call Posts from layout_spec_r21.json.

const H := preload("res://scripts/round21_expanded/c4_layout_helpers.gd")
const VoxelTownBuilderScript := preload("res://scripts/voxel_r11/voxel_town_builder.gd")
const VoxelProceduralRigScript := preload("res://scripts/voxel_r11/voxel_procedural_rig.gd")
const VoxelInteriorBuilderScript := preload("res://scripts/voxel_r11/voxel_interior_builder.gd")
const FF9SpeechBubbleScript := preload("res://scripts/ui/ff9_speech_bubble.gd")
const TownShopUIScript := preload("res://scripts/voxel_r11/town_shop_ui.gd")
const DialogueRunnerScript := preload("res://scripts/dialogue/dialogue_runner.gd")

const GLB_MIA := "res://assets/round20_stage2/chars_chibi/voxel_mia_chibi.glb"
const HERO_HEIGHT_M := 1.46
const INTERIOR_STAGE_ORIGIN := Vector3(0.0, -80.0, 0.0)

var audit_items: Array[Dictionary] = []
var spawned_npcs: Array[Dictionary] = []
var shop_ui: TownShopUI = null
var dialogue_runner: DialogueRunner = null
var speech_bubble: FF9SpeechBubble = null
var interior_builder: VoxelInteriorBuilder = null
var prompt_layer: CanvasLayer = null

var _spec: Dictionary = {}
var _sup: H.SupportRegistry = null
var _actors_root: Node3D = null
var _world_builder: Node = null
var _lighting_rig: C4GoldenLightingRig = null
var _player_ctrl: C4PlayerTraversalController = null
var _links_builder: C4SummitAndLinksBuilder = null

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
const CUTAWAY_HIDE_DOT := 0.22


func setup(
	spec: Dictionary,
	sup: H.SupportRegistry,
	actors_root: Node3D,
	world_builder: Node,
	lighting_rig: C4GoldenLightingRig,
	player_ctrl: C4PlayerTraversalController,
	links_builder: C4SummitAndLinksBuilder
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
	_spawn_npcs(inter.get("npcs", []) as Array)
	for sr in (inter.get("shops", []) as Array):
		_shops.append(sr as Dictionary)
	for dr in (inter.get("doors", []) as Array):
		_doors.append(dr as Dictionary)
	for cr in (inter.get("elevator_call_posts", []) as Array):
		_elev_calls.append(cr as Dictionary)

	_setup_ui_and_runners()
	_precache_all_interiors()


func update_npcs_and_prompts(dt: float, player_active: bool) -> void:
	if _in_interior:
		_update_interior_floor_slicing()
		_update_interior_cutaway_walls()
	else:
		_step_patrol_npcs(dt)
	if not player_active or _player_ctrl == null or _player_ctrl.player_body == null:
		if _prompt_panel != null:
			_prompt_panel.visible = false
		return

	if _ambient_toast_timer > 0.0:
		_ambient_toast_timer = maxf(0.0, _ambient_toast_timer - dt)

	var modal_busy := _is_modal_busy()
	_player_ctrl.set_input_locked(modal_busy)

	if modal_busy:
		if _prompt_panel != null:
			_prompt_panel.visible = false
		return

	_active_prompt = _find_nearest_interactable(_player_ctrl.player_body.global_position)
	if _prompt_panel != null and _prompt_lbl != null:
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


func _clear_existing() -> void:
	audit_items.clear()
	_shops.clear()
	_doors.clear()
	_elev_calls.clear()
	for nd in spawned_npcs:
		var body := nd.get("body", null) as Node
		if is_instance_valid(body):
			body.queue_free()
	spawned_npcs.clear()
	for old_name in ["R21ShopUI", "R21DialogueRunner", "R21SpeechBubble", "R21PromptLayer", "R21InteriorBuilder", "R21CachedInteriors"]:
		var prev := _actors_root.get_node_or_null(old_name)
		if prev != null:
			prev.queue_free()
	_cached_interiors.clear()
	_cached_interiors_root = null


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
		body.collision_layer = C4CollisionBuilder.LAYER_NPC
		body.collision_mask = C4CollisionBuilder.LAYER_WALKABLE | C4CollisionBuilder.LAYER_SOLID | C4CollisionBuilder.LAYER_GUARDRAIL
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

		var glb_path := _resolve_npc_glb(nid, fallback_villager)
		var vis := H.load_glb_node(glb_path)
		var rig: VoxelProceduralRig = null
		if vis != null:
			vis.name = "Visual"
			body.add_child(vis)
			VoxelTownBuilderScript.apply_voxel_material_standards(vis, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
			var ab := H.compute_node_aabb(vis)
			if ab.size.y > 0.1:
				var sc := HERO_HEIGHT_M / ab.size.y
				vis.scale = Vector3.ONE * sc
				vis.position.y -= ab.position.y * sc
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

		spawned_npcs.append({
			"id": nid,
			"name": nname,
			"title": str(nd.get("title", "")),
			"tier": tier,
			"kind": kind,
			"body": body,
			"rig": rig,
			"home_pos": pos,
			"home_yaw": yaw,
			"patrol": waypoints,
			"patrol_idx": 1 if waypoints.size() > 1 else 0,
			"speed": float(nd.get("speed", 1.4)),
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
	var prefix_map := {
		"morris": "ch_morris",
		"guard_rain": "ch_guard",
		"merchant_buck": "ch_merchant",
		"sailor_owen": "ch_sailor",
		"smith_glenn": "ch_smith",
		"sister_clara": "ch_clara",
		"watcher_harold": "ch_harold",
	}
	var p := H.find_villager_glb(str(prefix_map.get(nid, "ch_" + nid)))
	if not p.is_empty():
		return p
	return fallback_villager if not fallback_villager.is_empty() else GLB_MIA


func _setup_ui_and_runners() -> void:
	shop_ui = TownShopUIScript.new()
	shop_ui.name = "R21ShopUI"
	_actors_root.add_child(shop_ui)

	speech_bubble = FF9SpeechBubbleScript.new()
	speech_bubble.name = "R21SpeechBubble"
	_actors_root.add_child(speech_bubble)

	dialogue_runner = DialogueRunnerScript.new()
	dialogue_runner.name = "R21DialogueRunner"
	_actors_root.add_child(dialogue_runner)
	dialogue_runner.bind_speech_bubble(speech_bubble)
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
	psb.border_color = Color("#E5C470")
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
			if not dialogue_runner.start_scene("P0_S01"):
				_show_toast("%s：欢迎来到新晨风镇！" % str(nd["name"]))
		else:
			_show_toast("%s：%s" % [str(nd["name"]), _resident_line(nid)])
	elif kind == "shop":
		var sd := _active_prompt["data"] as Dictionary
		if shop_ui != null:
			shop_ui.open_service(str(sd.get("service", "item_shop")))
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
		if _elev_modal_wrap != null:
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
		if room_id.is_empty() or _cached_interiors.has(room_id):
			continue
		var slot := Node3D.new()
		slot.name = "CachedRoom_%s" % room_id
		_cached_interiors_root.add_child(slot)

		var rb := VoxelInteriorBuilderScript.new()
		rb.name = "Builder_%s" % room_id
		rb.position = INTERIOR_STAGE_ORIGIN
		slot.add_child(rb)

		var rlights := Node3D.new()
		rlights.name = "Lights_%s" % room_id
		slot.add_child(rlights)

		if _lighting_rig != null:
			_lighting_rig.clear_interior_lights()
		var meta := rb.build_interior(room_id, _lighting_rig, INTERIOR_STAGE_ORIGIN)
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
		interior_builder = entry["builder"] as VoxelInteriorBuilder
		meta = entry["meta"] as Dictionary
	else:
		if interior_builder == null:
			return
		meta = interior_builder.build_interior(room_id, _lighting_rig, INTERIOR_STAGE_ORIGIN)
		if meta.is_empty():
			_show_toast("室内场景暂不可用：%s" % room_id)
			return
		_fix_interior_collision_layers(interior_builder)
	_in_interior = true
	_current_room_id = room_id
	_current_room_title = str(meta.get("title", room_id))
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
	var rec_dist := clampf(float(meta.get("recommended_cam_dist", 15.8)) * 0.72, 8.5, 12.0)
	_player_ctrl.set_in_interior_mode(true, _current_room_title, enter_world)
	_player_ctrl.snap_player_and_camera(enter_world, 180.0, 0.0, -34.0, rec_dist)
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
	if _cached_interiors.has(prev_room_id):
		_set_cached_room_active(_cached_interiors[prev_room_id] as Dictionary, false)
	else:
		if interior_builder != null:
			interior_builder.clear_interior()
		if _lighting_rig != null:
			_lighting_rig.clear_interior_lights()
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
			nb.collision_layer = C4CollisionBuilder.LAYER_NPC if vis else 0
			if vis:
				nb.reset_physics_interpolation()


func _fix_interior_collision_layers(node: Node) -> void:
	if node == null:
		return
	if node is StaticBody3D:
		var sb := node as StaticBody3D
		if sb.name.begins_with("Walkable_"):
			sb.collision_layer = C4CollisionBuilder.LAYER_WALKABLE
		else:
			sb.collision_layer = C4CollisionBuilder.LAYER_SOLID
		sb.collision_mask = 0
	for ch in node.get_children():
		_fix_interior_collision_layers(ch)


func _update_interior_floor_slicing() -> void:
	if _active_floor_layers.is_empty() or _player_ctrl == null or _player_ctrl.player_body == null:
		return
	var rel_y := _player_ctrl.player_body.global_position.y - INTERIOR_STAGE_ORIGIN.y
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
		if ppos.distance_to(_interior_exit_pos) <= 2.6:
			return {"kind": "interior_exit", "label": "[E] 离开室内回到晨风镇"}
		return {}

	var best := {}
	var best_d := 999.0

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
			continue
		var wps: Array[Vector3] = nd["patrol"]
		if wps.size() < 2:
			continue
		if nb.global_position.distance_to(player_pos) < 1.9:
			nb.velocity = Vector3.ZERO
			if rig != null:
				rig.set_motion_state("idle", Vector3.ZERO, true)
				rig.update_rig(dt, nb.global_position, nb.rotation_degrees.y, Vector3.ZERO, true)
			continue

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
		nb.move_and_slide()
		if rig != null:
			rig.set_motion_state("walk", nb.velocity, true)
			rig.update_rig(dt, nb.global_position, nb.rotation_degrees.y, nb.velocity, true)


func _resident_line(nid: String) -> String:
	match nid:
		"guard_rain": return "七孔长桥扩到 7.6 米宽后，商队马车进出风铃广场顺畅多了！"
		"merchant_buck": return "中层悬崖栈道全线拉通，东翼观景台生意也红火起来了。"
		"sailor_owen": return "0 米码头往南扩建了三倍，三条帆船靠泊稳稳当当。"
		"smith_glenn": return "铁匠铺新打的长剑刚出炉，快去边上的露台武器铺看看。"
		"sister_clara": return "圣堂高台就在眼前，微风穿过风铃声让人格外安宁。"
		"watcher_harold": return "站在 +46m 了望台能一眼看尽新晨风镇五层阶梯全貌！"
		_: return "晨风镇的微风今天格外暖和。"


func _is_modal_busy() -> bool:
	if _elev_modal_open:
		return true
	if shop_ui != null and shop_ui.is_menu_open():
		return true
	if dialogue_runner != null and dialogue_runner.is_active():
		return true
	return false


func _show_toast(msg: String) -> void:
	if shop_ui != null:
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


func select_elevator_stop(stop_idx: int) -> void:
	_select_elevator_stop(stop_idx)


func close_active_ui() -> void:
	if _elev_modal_open:
		_close_elevator_modal()
	if shop_ui != null and shop_ui.is_menu_open():
		shop_ui.close_menu()
	if dialogue_runner != null and dialogue_runner.is_active():
		dialogue_runner.stop_dialogue(true)
	if _player_ctrl != null:
		_player_ctrl.set_input_locked(false)


func exit_interior_if_inside() -> void:
	if _in_interior:
		_exit_interior()


func get_interaction_state() -> Dictionary:
	var vis_cut := 0
	for cw in _active_cutaway_walls:
		var node: Variant = cw.get("node", null)
		if node is Node3D and is_instance_valid(node) and (node as Node3D).visible:
			vis_cut += 1
	return {
		"in_interior": _in_interior,
		"current_room_id": _current_room_id,
		"shop_open": shop_ui != null and shop_ui.is_menu_open(),
		"dialogue_active": dialogue_runner != null and dialogue_runner.is_active(),
		"elev_modal_open": _elev_modal_open,
		"active_prompt": str(_active_prompt.get("label", "")),
		"visible_cutaway_walls": vis_cut,
		"total_cutaway_walls": _active_cutaway_walls.size(),
	}
