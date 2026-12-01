extends Node3D
class_name C3TownInteractionManager

## Round 20 Stage 3: Full-City Interactive Gameplay System (Step B / 3.4)
##   - 8 Interactive NPCs on Layer 4 (2 R19 story NPCs w/ DialogueRunner P0_S01, 3 patrolling guards/vendors
##     w/ smooth <1.8m lateral yield & VoxelProceduralRig, 3 stationary lore residents)
##   - 3 Exterior Shop Stalls + [B] Adventure Bag/Equip via TownShopUI + GameState
##   - 3 Enterable Buildings via VoxelInteriorBuilder @ (0, -80, 0) w/ interior_warm lights & cutaway walls
##   - Real [E] Elevator Call Posts & In-Car Floor Picker Modal commanding AnimatableBody3D lift

const VoxelTownBuilderScript := preload("res://scripts/voxel_r11/voxel_town_builder.gd")
const PlazaBuilderScript := preload("res://scripts/round20_stage3/c3_plaza_and_horizon_builder.gd")
const VoxelProceduralRigScript := preload("res://scripts/voxel_r11/voxel_procedural_rig.gd")
const VoxelInteriorBuilderScript := preload("res://scripts/voxel_r11/voxel_interior_builder.gd")
const FF9SpeechBubbleScript := preload("res://scripts/ui/ff9_speech_bubble.gd")
const TownShopUIScript := preload("res://scripts/voxel_r11/town_shop_ui.gd")
const DialogueRunnerScript := preload("res://scripts/dialogue/dialogue_runner.gd")

const LAYER_WALKABLE := 1
const LAYER_SOLID := 2
const LAYER_NPC := 4
const LAYER_PLAYER := 8
const LAYER_COMPANION := 16
const LAYER_GUARDRAIL := 32

const GLB_MORRIS := "res://assets/voxel_r11/chars/voxel_morris.glb"
const GLB_BAKER := "res://assets/round20_stage25/villagers_chibi/villager_02_baker.glb"
const GLB_TRAVELER := "res://assets/round20_stage25/villagers_chibi/villager_01_traveler.glb"
const GLB_MERCHANT := "res://assets/round20_stage25/villagers_chibi/villager_03_merchant.glb"
const GLB_CRAFTSMAN := "res://assets/round20_stage25/villagers_chibi/villager_05_craftsman.glb"
const GLB_ROSE := "res://assets/round20_stage25/villagers_chibi/villager_04_woman_rose.glb"
const GLB_DINER := "res://assets/round20_stage25/villagers_chibi/villager_08_diner.glb"
const GLB_FALLBACK_AREN := "res://assets/round20_stage2/chars_chibi/voxel_aren_chibi_rigged.glb"

const FONT_REGULAR := "res://assets/fonts/round5_ui/LXGWWenKaiGB-Regular.ttf"
const FONT_MEDIUM := "res://assets/fonts/round5_ui/LXGWWenKaiGB-Medium.ttf"

const INTERIOR_STAGE_ORIGIN := Vector3(0.0, -80.0, 0.0)
const ELEVATOR_POS := Vector3(23.0, 0.0, 9.8)
const ELEVATOR_STOPS_Y := [0.28, 12.56, 24.00]
const ELEVATOR_STOP_LABELS := [
	"[1] 0m 河港下城（东码头）",
	"[2] +12m 崖壁中城（栈道东台）",
	"[3] +24m 主广场（天空栈桥）",
]
const CUTAWAY_HIDE_DOT := 0.25

var interactive_npcs: Array[Dictionary] = []
var door_triggers: Array[Dictionary] = []
var shop_triggers: Array[Dictionary] = []

var _town_builder: Node = null
var _summit_builder: Node = null
var _traversal_controller: Node = null
var _lighting_rig: Node = null
var _hero_cam: Camera3D = null
var _player_body: CharacterBody3D = null

var _npcs_root: Node3D = null
var _markers_root: Node3D = null
var _interior_stage_root: Node3D = null
var _interior_builder: Node3D = null

var _prompt_layer: CanvasLayer = null
var _prompt_panel: PanelContainer = null
var _prompt_label: Label = null

var _bubble_layer: CanvasLayer = null
var _speech_bubble: Control = null
var _dialogue_runner: CanvasLayer = null
var _shop_ui: CanvasLayer = null

var _elev_layer: CanvasLayer = null
var _elev_modal_root: Control = null
var _elev_status_label: Label = null
var _elev_buttons: Array[Button] = []

var _ui_enabled: bool = false
var _quick_bubble_active: bool = false
var _story_dialogue_active: bool = false
var _story_beat: String = ""
var _talked_morris: bool = false
var _talked_mia: bool = false
var _elev_picker_open: bool = false

var _in_interior: bool = false
var _current_room_id: String = ""
var _current_room_title: String = ""
var _saved_exterior_pos: Vector3 = Vector3(-1.0, 24.05, 4.2)
var _saved_exterior_yaw_deg: float = 16.0
var _active_interior_meta: Dictionary = {}
var _active_floor_layers: Array[Dictionary] = []
var _active_cutaway_walls: Array[Dictionary] = []
var _active_floor_idx: int = 0

var _active_target: Dictionary = {}
var _active_prompt_text: String = ""
var _dialog_count: int = 0
var _shop_open_count: int = 0
var _interior_enter_count: int = 0
var _elevator_ride_count: int = 0
var _ui_font: Font = null


func setup(
	town_builder: Node,
	summit_builder: Node,
	traversal_controller: Node,
	lighting_rig: Node = null,
	hero_cam: Camera3D = null
) -> void:
	_town_builder = town_builder
	_summit_builder = summit_builder
	_traversal_controller = traversal_controller
	_lighting_rig = lighting_rig
	_hero_cam = hero_cam
	if _traversal_controller != null:
		var pb_v: Variant = _traversal_controller.get("player_body")
		if pb_v is CharacterBody3D:
			_player_body = pb_v as CharacterBody3D

	if ResourceLoader.exists(FONT_REGULAR):
		_ui_font = ResourceLoader.load(FONT_REGULAR) as Font
	elif ResourceLoader.exists(FONT_MEDIUM):
		_ui_font = ResourceLoader.load(FONT_MEDIUM) as Font

	_clear_previous()
	_npcs_root = Node3D.new()
	_npcs_root.name = "InteractiveNPCs"
	add_child(_npcs_root)

	_markers_root = Node3D.new()
	_markers_root.name = "InteractiveDoorMarkers"
	add_child(_markers_root)

	_interior_stage_root = Node3D.new()
	_interior_stage_root.name = "Stage3_InteriorStage"
	_interior_stage_root.position = INTERIOR_STAGE_ORIGIN
	_interior_stage_root.visible = false
	_interior_stage_root.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(_interior_stage_root)

	_interior_builder = VoxelInteriorBuilderScript.new()
	_interior_builder.name = "Stage3_VoxelInteriorBuilder"
	_interior_stage_root.add_child(_interior_builder)

	_build_interactive_npcs()
	_build_shop_and_door_triggers()
	_build_ui_layers()
	_connect_traversal_signals()
	set_ui_visible(false)


func bind_runtime(lighting_rig: Node, hero_cam: Camera3D) -> void:
	_lighting_rig = lighting_rig
	_hero_cam = hero_cam
	if _traversal_controller != null:
		var pb_v: Variant = _traversal_controller.get("player_body")
		if pb_v is CharacterBody3D:
			_player_body = pb_v as CharacterBody3D
	if _speech_bubble != null and _speech_bubble.has_method("set_player_node") and _player_body != null:
		_speech_bubble.call("set_player_node", _player_body)
	_rebind_story_actors()


func set_exterior_visible_state(vis: bool) -> void:
	if _npcs_root != null and is_instance_valid(_npcs_root):
		_npcs_root.visible = vis
	if _markers_root != null and is_instance_valid(_markers_root):
		_markers_root.visible = vis


func _clear_previous() -> void:
	interactive_npcs.clear()
	door_triggers.clear()
	shop_triggers.clear()
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()


func _connect_traversal_signals() -> void:
	if _traversal_controller == null:
		return
	if _traversal_controller.has_signal("interact_pressed"):
		var cb_i := Callable(self, "_on_interact_pressed")
		if not _traversal_controller.is_connected("interact_pressed", cb_i):
			_traversal_controller.connect("interact_pressed", cb_i)
	if _traversal_controller.has_signal("bag_toggle_pressed"):
		var cb_b := Callable(self, "_on_bag_toggle_pressed")
		if not _traversal_controller.is_connected("bag_toggle_pressed", cb_b):
			_traversal_controller.connect("bag_toggle_pressed", cb_b)


func _load_npc_model(res_path: String) -> Node3D:
	var n: Node3D = PlazaBuilderScript.load_glb_node(res_path)
	if n == null:
		n = PlazaBuilderScript.load_glb_node(GLB_FALLBACK_AREN)
	if n != null:
		VoxelTownBuilderScript.apply_voxel_material_standards(n, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	return n


func _stop_animation_players(root: Node) -> void:
	if root == null:
		return
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		if cur is AnimationPlayer:
			(cur as AnimationPlayer).stop()
		for ch in cur.get_children():
			stack.append(ch)


func _sample_floor_y(pt: Vector3, fallback_y: float) -> float:
	if not is_inside_tree() or get_world_3d() == null:
		return fallback_y
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(
		pt + Vector3(0.0, 0.85, 0.0),
		pt + Vector3(0.0, -2.5, 0.0),
		LAYER_WALKABLE
	)
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		return (hit["position"] as Vector3).y
	return fallback_y


func _build_interactive_npcs() -> void:
	var specs: Array[Dictionary] = [
		{
			"id": "morris",
			"name": "镇长莫里斯",
			"title": "晨风镇长",
			"tier": "+24m",
			"kind": "story",
			"model": GLB_MORRIS,
			"pos": Vector3(-0.2, 24.0, -3.4),
			"yaw": 165.0,
			"height": 1.62,
			"lines": ["风铃的声音今日也清澈依旧。需要查看任务或补给的话，米娅就在广场东侧！"],
		},
		{
			"id": "mia",
			"name": "面包坊主·米娅",
			"title": "晨风烘焙坊",
			"tier": "+24m",
			"kind": "story",
			"model": GLB_BAKER,
			"pos": Vector3(5.4, 24.0, -1.6),
			"yaw": -110.0,
			"height": 1.50,
			"lines": ["刚出炉的岩盐蜂蜜包热乎着呢，旅途中可千万别忘了补充体力！"],
		},
		{
			"id": "guard_rain",
			"name": "风铃巡逻卫兵·莱恩",
			"title": "高台守望卫队",
			"tier": "+24m",
			"kind": "patrol",
			"model": GLB_TRAVELER,
			"pos": Vector3(-1.4, 24.0, -10.8),
			"yaw": 90.0,
			"height": 1.56,
			"patrol": [Vector3(-1.4, 24.0, -10.8), Vector3(2.8, 24.0, -10.8)],
			"speed": 1.45,
			"lines": ["北侧楼梯与西北石门已经全线疏通，巡逻一路通畅无阻！"],
		},
		{
			"id": "merchant_buck",
			"name": "崖道商贩·巴克",
			"title": "中城行商",
			"tier": "+12m",
			"kind": "patrol",
			"model": GLB_MERCHANT,
			"pos": Vector3(21.4, 12.6, 17.5),
			"yaw": 0.0,
			"height": 1.56,
			"patrol": [Vector3(21.4, 12.6, 17.5), Vector3(21.4, 12.6, 25.5)],
			"speed": 1.35,
			"lines": ["升降梯能直达河港和主广场，走南栈桥也能慢慢欣赏崖海风光。"],
		},
		{
			"id": "sailor_owen",
			"name": "河港水手·欧文",
			"title": "东码头船员",
			"tier": "0m",
			"kind": "patrol",
			"model": GLB_CRAFTSMAN,
			"pos": Vector3(-4.5, 0.25, 20.6),
			"yaw": 90.0,
			"height": 1.56,
			"patrol": [Vector3(-4.5, 0.25, 20.6), Vector3(4.5, 0.25, 20.6)],
			"speed": 1.40,
			"lines": ["潮水退下去后石阶全干爽了，东仓库炼金坊也在照常营业！"],
		},
		{
			"id": "smith_glenn",
			"name": "武器匠·格林",
			"title": "风铃铁匠铺",
			"tier": "+24m",
			"kind": "resident",
			"model": GLB_CRAFTSMAN,
			"pos": Vector3(4.8, 24.0, -13.0),
			"yaw": 180.0,
			"height": 1.56,
			"lines": ["推门就能进武器锻造铺挑选新装备，我新打好了一批青铜风刃。"],
		},
		{
			"id": "sister_clara",
			"name": "悬崖修女·克拉拉",
			"title": "圣堂守望者",
			"tier": "+34m",
			"kind": "resident",
			"model": GLB_ROSE,
			"pos": Vector3(15.3, 34.0, -31.7),
			"yaw": -135.0,
			"height": 1.52,
			"lines": ["从这处圣堂高台望去，整座晨风镇与风车叶片都在金色晨曦中呢。"],
		},
		{
			"id": "watcher_harold",
			"name": "风车守望者·哈罗德",
			"title": "+46m 了望台",
			"tier": "+46m",
			"kind": "resident",
			"model": GLB_DINER,
			"pos": Vector3(6.9, 46.0, -32.2),
			"yaw": -145.0,
			"height": 1.56,
			"lines": ["木风车叶片保持六米外净空平稳转动，整条悬崖山脊的风速刚刚好！"],
		},
	]

	var ground_cb := Callable(self, "_sample_floor_y")
	for spec in specs:
		var nid := str(spec["id"])
		var kind := str(spec["kind"])
		var pos: Vector3 = spec["pos"] as Vector3
		var yaw_deg := float(spec["yaw"])
		var target_h := float(spec["height"])

		var holder_node: Node3D = null
		if kind == "patrol":
			var body := CharacterBody3D.new()
			body.name = "InteractiveNPC_%s" % nid
			body.collision_layer = LAYER_NPC
			body.collision_mask = LAYER_WALKABLE | LAYER_SOLID | LAYER_GUARDRAIL
			body.floor_max_angle = deg_to_rad(58.0)
			body.floor_snap_length = 0.35
			body.platform_floor_layers = LAYER_WALKABLE
			holder_node = body
		else:
			var sb := StaticBody3D.new()
			sb.name = "InteractiveNPC_%s" % nid
			sb.collision_layer = LAYER_NPC
			sb.collision_mask = 0
			holder_node = sb

		holder_node.position = pos
		holder_node.rotation.y = deg_to_rad(yaw_deg)
		_npcs_root.add_child(holder_node)

		var col := CollisionShape3D.new()
		col.name = "CollisionShape"
		var cap := CapsuleShape3D.new()
		cap.radius = 0.36
		cap.height = 1.56
		col.shape = cap
		col.position = Vector3(0.0, 0.78, 0.0)
		holder_node.add_child(col)

		var model := _load_npc_model(str(spec["model"]))
		var rig: VoxelProceduralRigScript = null
		if model != null:
			model.name = "Visual_%s" % nid
			holder_node.add_child(model)
			_stop_animation_players(model)
			PlazaBuilderScript.normalize_instance_to_height_and_ground(model, target_h)
			rig = VoxelProceduralRigScript.new()
			rig.name = "%sProceduralRig" % nid.capitalize()
			model.add_child(rig)
			rig.setup(model, PlazaBuilderScript.load_rig_meta(str(spec["model"])), ground_cb)
			rig.reset_foot_locks(holder_node.global_position)
			rig.set_motion_state("idle", Vector3.ZERO, true)
			rig.update_rig(0.016, holder_node.global_position, holder_node.rotation.y, Vector3.ZERO, true)

		var rec: Dictionary = {
			"id": nid,
			"name": str(spec["name"]),
			"title": str(spec["title"]),
			"tier": str(spec["tier"]),
			"kind": kind,
			"node": holder_node,
			"model": model,
			"rig": rig,
			"home_pos": pos,
			"pos": pos,
			"radius": 0.36,
			"height": 1.56,
			"lines": spec["lines"] as Array,
			"patrol": spec.get("patrol", []) as Array,
			"patrol_idx": 1,
			"speed": float(spec.get("speed", 1.4)),
			"pause_timer": 0.0,
			"is_yielding": false,
		}
		interactive_npcs.append(rec)


func _build_shop_and_door_triggers() -> void:
	shop_triggers = [
		{
			"id": "plaza_cart7_item",
			"label": "[E] 杂货道具铺（药草 / 蜂蜜面包）",
			"service": "item_shop",
			"pos": Vector3(1.6, 24.0, 6.5),
			"radius": 2.9,
		},
		{
			"id": "plaza_stall5_weapon",
			"label": "[E] 露台武器防具铺",
			"service": "weapon_shop",
			"pos": Vector3(7.4, 24.0, 1.8),
			"radius": 2.9,
		},
		{
			"id": "harbor_awning0_item",
			"label": "[E] 河港海产补给摊",
			"service": "item_shop",
			"pos": Vector3(-1.4, 0.25, 18.4),
			"radius": 3.0,
		},
	]

	door_triggers = [
		{
			"id": "door_weapon_smith_shop",
			"room_id": "weapon_smith_shop",
			"label": "[E] 进入 武器锻造铺",
			"pos": Vector3(3.2, 24.0, -12.3),
			"exit_return": Vector3(3.2, 24.0, -11.3),
			"exit_yaw": 0.0,
			"radius": 2.6,
		},
		{
			"id": "door_tavern_inn",
			"room_id": "tavern_inn",
			"label": "[E] 进入 晨风酒馆与旅馆",
			"pos": Vector3(-1.8, 24.0, -12.8),
			"exit_return": Vector3(-1.8, 24.0, -11.6),
			"exit_yaw": 0.0,
			"radius": 2.6,
		},
		{
			"id": "door_item_alchemy_shop",
			"room_id": "item_alchemy_shop",
			"label": "[E] 进入 道具炼金坊（东仓库）",
			"pos": Vector3(-1.4, 0.25, 16.0),
			"exit_return": Vector3(-1.4, 0.25, 17.2),
			"exit_yaw": 0.0,
			"radius": 2.8,
		},
	]

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#E5B85C")
	mat.emission_enabled = true
	mat.emission = Color("#FFCA68")
	mat.emission_energy_multiplier = 0.55
	mat.roughness = 0.65

	for dt in door_triggers:
		var mi := MeshInstance3D.new()
		mi.name = "DoorMat_%s" % str(dt["id"])
		var bm := BoxMesh.new()
		bm.size = Vector3(1.5, 0.04, 0.85)
		mi.mesh = bm
		mi.material_override = mat
		var dp: Vector3 = dt["pos"] as Vector3
		mi.position = dp + Vector3(0.0, 0.02, 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_markers_root.add_child(mi)


func _build_ui_layers() -> void:
	# 1. FF9 Speech Bubble Layer
	_bubble_layer = CanvasLayer.new()
	_bubble_layer.name = "Stage3SpeechBubbleLayer"
	_bubble_layer.layer = 12
	add_child(_bubble_layer)

	var sb_inst: Variant = FF9SpeechBubbleScript.new()
	if sb_inst is Control:
		_speech_bubble = sb_inst as Control
		_speech_bubble.name = "FF9SpeechBubble"
		if _speech_bubble.has_method("set_player_node") and _player_body != null:
			_speech_bubble.call("set_player_node", _player_body)
		_bubble_layer.add_child(_speech_bubble)

	# 2. DialogueRunner Layer (R19 story dialogue)
	var dr_inst: Variant = DialogueRunnerScript.new()
	if dr_inst is CanvasLayer:
		_dialogue_runner = dr_inst as CanvasLayer
		_dialogue_runner.name = "Stage3DialogueRunner"
		_dialogue_runner.layer = 22
		add_child(_dialogue_runner)
		if _dialogue_runner.has_method("bind_speech_bubble") and _speech_bubble != null:
			_dialogue_runner.call("bind_speech_bubble", _speech_bubble)
		_rebind_story_actors()
		if _dialogue_runner.has_signal("paused_at_stop_node"):
			_dialogue_runner.connect("paused_at_stop_node", Callable(self, "_on_story_paused_at_stop_node"))
		if _dialogue_runner.has_signal("scene_completed"):
			_dialogue_runner.connect("scene_completed", Callable(self, "_on_story_scene_completed"))

	# 3. TownShopUI Layer
	var sh_inst: Variant = TownShopUIScript.new()
	if sh_inst is CanvasLayer:
		_shop_ui = sh_inst as CanvasLayer
		_shop_ui.name = "Stage3TownShopUI"
		_shop_ui.layer = 20
		add_child(_shop_ui)
		if _shop_ui.has_method("set_hud_visible"):
			_shop_ui.call("set_hud_visible", false)
		if _shop_ui.has_method("set_shortcuts_enabled"):
			_shop_ui.call("set_shortcuts_enabled", false)
		if _shop_ui.has_signal("menu_closed"):
			_shop_ui.connect("menu_closed", Callable(self, "_on_shop_menu_closed"))

	# 4. Floating [E] Prompt Layer
	_prompt_layer = CanvasLayer.new()
	_prompt_layer.name = "Stage3PromptLayer"
	_prompt_layer.layer = 14
	add_child(_prompt_layer)

	var anchor := Control.new()
	anchor.set_anchors_preset(Control.PRESET_FULL_RECT)
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_layer.add_child(anchor)

	_prompt_panel = PanelContainer.new()
	_prompt_panel.name = "InteractPromptPanel"
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.offset_left = -220
	_prompt_panel.offset_right = 220
	_prompt_panel.offset_top = -112
	_prompt_panel.offset_bottom = -64
	_prompt_panel.visible = false
	var sb_style := StyleBoxFlat.new()
	sb_style.bg_color = Color(0.96, 0.92, 0.82, 0.94)
	sb_style.border_color = Color(0.54, 0.39, 0.22, 0.95)
	sb_style.set_border_width_all(2)
	sb_style.set_corner_radius_all(8)
	sb_style.content_margin_left = 18
	sb_style.content_margin_right = 18
	sb_style.content_margin_top = 8
	sb_style.content_margin_bottom = 8
	_prompt_panel.add_theme_stylebox_override("panel", sb_style)
	anchor.add_child(_prompt_panel)

	_prompt_label = Label.new()
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_color_override("font_color", Color("#2D2118"))
	_prompt_label.add_theme_font_size_override("font_size", 18)
	if _ui_font != null:
		_prompt_label.add_theme_font_override("font", _ui_font)
	_prompt_panel.add_child(_prompt_label)

	# 5. Elevator Floor Picker Modal Layer
	_elev_layer = CanvasLayer.new()
	_elev_layer.name = "Stage3ElevatorPickerLayer"
	_elev_layer.layer = 18
	add_child(_elev_layer)

	var bg_overlay := ColorRect.new()
	bg_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_overlay.color = Color(0.05, 0.04, 0.03, 0.45)
	bg_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_elev_modal_root = bg_overlay
	_elev_modal_root.visible = false
	_elev_layer.add_child(_elev_modal_root)

	var center_box := CenterContainer.new()
	center_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_elev_modal_root.add_child(center_box)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(440, 290)
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color("#F5ECD8")
	card_style.border_color = Color("#8C6B43")
	card_style.set_border_width_all(3)
	card_style.set_corner_radius_all(12)
	card_style.content_margin_left = 24
	card_style.content_margin_right = 24
	card_style.content_margin_top = 20
	card_style.content_margin_bottom = 20
	card.add_theme_stylebox_override("panel", card_style)
	center_box.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	card.add_child(vbox)

	var title_lbl := Label.new()
	title_lbl.text = "东崖升降平台 · 请选择前往楼层"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_color_override("font_color", Color("#2D2118"))
	title_lbl.add_theme_font_size_override("font_size", 21)
	if _ui_font != null:
		title_lbl.add_theme_font_override("font", _ui_font)
	vbox.add_child(title_lbl)

	_elev_status_label = Label.new()
	_elev_status_label.text = "当前停靠：+24m 主广场"
	_elev_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_elev_status_label.add_theme_color_override("font_color", Color("#6B5035"))
	_elev_status_label.add_theme_font_size_override("font_size", 15)
	if _ui_font != null:
		_elev_status_label.add_theme_font_override("font", _ui_font)
	vbox.add_child(_elev_status_label)

	_elev_buttons.clear()
	for fi in range(ELEVATOR_STOP_LABELS.size()):
		var b := Button.new()
		b.text = str(ELEVATOR_STOP_LABELS[fi])
		b.custom_minimum_size = Vector2(360, 42)
		b.add_theme_font_size_override("font_size", 17)
		if _ui_font != null:
			b.add_theme_font_override("font", _ui_font)
		var captured_idx: int = fi
		b.pressed.connect(func(): select_elevator_floor(captured_idx))
		vbox.add_child(b)
		_elev_buttons.append(b)

	var cancel_btn := Button.new()
	cancel_btn.text = "[Esc] 取消"
	cancel_btn.custom_minimum_size = Vector2(360, 36)
	cancel_btn.add_theme_font_size_override("font_size", 15)
	if _ui_font != null:
		cancel_btn.add_theme_font_override("font", _ui_font)
	cancel_btn.pressed.connect(func(): _close_elevator_picker())
	vbox.add_child(cancel_btn)


func _rebind_story_actors() -> void:
	if _dialogue_runner == null:
		return
	var amap: Dictionary = {}
	if _player_body != null and is_instance_valid(_player_body):
		amap["aren"] = _player_body
	if _traversal_controller != null:
		var comps_v: Variant = _traversal_controller.get("companions")
		if comps_v is Dictionary:
			var comps := comps_v as Dictionary
			for cid in comps.keys():
				var cd := comps[cid] as Dictionary
				var h: Variant = cd.get("holder", null)
				if h is Node3D:
					amap[str(cid)] = h
	for rec in interactive_npcs:
		var nid := str(rec["id"])
		var nd: Variant = rec.get("node", null)
		if nd is Node3D:
			amap[nid] = nd
			if nid == "guard_rain" and not amap.has("baron"):
				amap["baron"] = nd
	if _dialogue_runner.has_method("bind_actors"):
		_dialogue_runner.call("bind_actors", amap, _hero_cam, _player_body)


func set_ui_visible(vis: bool) -> void:
	_ui_enabled = vis
	if _prompt_layer != null:
		_prompt_layer.visible = vis
	if _bubble_layer != null:
		_bubble_layer.visible = vis
	if _elev_layer != null:
		_elev_layer.visible = vis
	if _dialogue_runner != null:
		_dialogue_runner.visible = vis and _story_dialogue_active
	if _shop_ui != null:
		_shop_ui.visible = vis
		if _shop_ui.has_method("set_hud_visible"):
			_shop_ui.call("set_hud_visible", vis)
		if _shop_ui.has_method("set_shortcuts_enabled"):
			_shop_ui.call("set_shortcuts_enabled", vis and not _elev_picker_open and not _story_dialogue_active)
		if not vis and _shop_ui.has_method("close_menu"):
			_shop_ui.call("close_menu")
	if not vis:
		_close_elevator_picker()
		if _prompt_panel != null:
			_prompt_panel.visible = false


func _is_ui_blocking_movement() -> bool:
	var shop_open := false
	if _shop_ui != null and _shop_ui.has_method("is_menu_open"):
		shop_open = bool(_shop_ui.call("is_menu_open"))
	return _elev_picker_open or _story_dialogue_active or _quick_bubble_active or shop_open


func _sync_movement_lock() -> void:
	if _traversal_controller != null and _traversal_controller.has_method("set_movement_locked"):
		_traversal_controller.call("set_movement_locked", _is_ui_blocking_movement())
	if _shop_ui != null and _shop_ui.has_method("set_shortcuts_enabled"):
		var allow_b: bool = _ui_enabled and not _elev_picker_open and not _story_dialogue_active and not _quick_bubble_active
		_shop_ui.call("set_shortcuts_enabled", allow_b)


func _unhandled_input(event: InputEvent) -> void:
	if not _ui_enabled:
		return
	if event is InputEventKey:
		var kev := event as InputEventKey
		if not kev.pressed or kev.echo:
			return
		if _elev_picker_open:
			if kev.keycode == KEY_1 or kev.keycode == KEY_KP_1:
				select_elevator_floor(0)
				get_viewport().set_input_as_handled()
				return
			elif kev.keycode == KEY_2 or kev.keycode == KEY_KP_2:
				select_elevator_floor(1)
				get_viewport().set_input_as_handled()
				return
			elif kev.keycode == KEY_3 or kev.keycode == KEY_KP_3:
				select_elevator_floor(2)
				get_viewport().set_input_as_handled()
				return
			elif kev.keycode == KEY_ESCAPE:
				_close_elevator_picker()
				get_viewport().set_input_as_handled()
				return
		if _quick_bubble_active and kev.keycode in [KEY_E, KEY_F, KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
			_hide_quick_bubble()
			get_viewport().set_input_as_handled()
			return


func _on_interact_pressed() -> void:
	trigger_interact()


func _on_bag_toggle_pressed() -> void:
	if not _ui_enabled or _elev_picker_open or _story_dialogue_active or _quick_bubble_active:
		return
	if _shop_ui != null:
		if _shop_ui.has_method("is_menu_open") and bool(_shop_ui.call("is_menu_open")):
			_shop_ui.call("close_menu")
		elif _shop_ui.has_method("open_service"):
			_shop_open_count += 1
			_shop_ui.call("open_service", "bag_equip")
		_sync_movement_lock()


func step_physics(dt: float) -> void:
	var ap := _player_body.global_position if (_player_body != null and is_instance_valid(_player_body)) else Vector3(0.0, -999.0, 0.0)
	for i in range(interactive_npcs.size()):
		var rec := interactive_npcs[i]
		if str(rec["kind"]) != "patrol":
			continue
		var body := rec["node"] as CharacterBody3D
		var rig := rec.get("rig", null) as VoxelProceduralRigScript
		if body == null or not is_instance_valid(body):
			continue
		if _in_interior:
			body.velocity = Vector3.ZERO
			if rig != null:
				rig.set_motion_state("idle", Vector3.ZERO, true)
			continue

		var patrol_pts := rec["patrol"] as Array
		if patrol_pts.size() < 2:
			continue
		var p_idx := int(rec["patrol_idx"]) % patrol_pts.size()
		var target_pt := patrol_pts[p_idx] as Vector3
		var to_wp := target_pt - body.global_position
		var horiz := Vector3(to_wp.x, 0.0, to_wp.z)
		var dist_wp := horiz.length()
		if dist_wp < 0.45:
			rec["patrol_idx"] = (p_idx + 1) % patrol_pts.size()
			rec["pause_timer"] = 0.65
		var pt_timer := float(rec["pause_timer"])
		if pt_timer > 0.0:
			rec["pause_timer"] = maxf(0.0, pt_timer - dt)
			body.velocity = Vector3(0.0, clampf(body.velocity.y - 24.0 * dt, -20.0, 6.0), 0.0)
			body.move_and_slide()
			if rig != null:
				rig.set_motion_state("idle", Vector3.ZERO, body.is_on_floor())
				rig.update_rig(dt, body.global_position, body.rotation.y, Vector3.ZERO, body.is_on_floor())
			rec["pos"] = body.global_position
			continue

		var move_dir := horiz.normalized() if dist_wp > 0.001 else Vector3.ZERO
		var spd := float(rec["speed"])
		var to_player := Vector3(ap.x - body.global_position.x, 0.0, ap.z - body.global_position.z)
		var dp := to_player.length()
		var is_yielding := false
		if dp < 1.80 and absf(ap.y - body.global_position.y) < 1.8:
			is_yielding = true
			if dp < 0.85:
				spd = 0.0
			else:
				var tangent := Vector3(-to_player.z, 0.0, to_player.x).normalized()
				if tangent.dot(Vector3(-move_dir.z, 0.0, move_dir.x)) < 0.0:
					tangent = -tangent
				var yield_w := clampf((1.80 - dp) / 0.95, 0.0, 1.0)
				move_dir = (move_dir.lerp(tangent, yield_w * 0.85)).normalized()
				spd *= 0.82
		rec["is_yielding"] = is_yielding

		body.velocity.x = move_dir.x * spd
		body.velocity.z = move_dir.z * spd
		if body.is_on_floor():
			body.velocity.y = 0.0
		else:
			body.velocity.y = clampf(body.velocity.y - 24.0 * dt, -20.0, 6.0)
		body.move_and_slide()

		if spd > 0.08 and move_dir.length_squared() > 0.001:
			var tgt_yaw := atan2(move_dir.x, move_dir.z)
			body.rotation.y = lerp_angle(body.rotation.y, tgt_yaw, clampf(dt * 8.0, 0.0, 1.0))

		if rig != null:
			var hvel := Vector3(body.velocity.x, 0.0, body.velocity.z)
			var st := "walk" if hvel.length() > 0.15 else "idle"
			rig.set_motion_state(st, hvel, body.is_on_floor())
			rig.update_rig(dt, body.global_position, body.rotation.y, hvel, body.is_on_floor())
		rec["pos"] = body.global_position


func update_visual(_dt: float) -> void:
	if _player_body == null or not is_instance_valid(_player_body):
		return
	if _in_interior:
		_update_interior_floor_slicing()
		_update_interior_cutaway_walls()

	if _ui_enabled:
		_refresh_nearest_target()


func _refresh_nearest_target() -> void:
	_active_target = {}
	_active_prompt_text = ""
	if _player_body == null or _is_ui_blocking_movement():
		if _prompt_panel != null:
			_prompt_panel.visible = false
		return

	var ap := _player_body.global_position
	var best_score := 9999.0

	if _in_interior:
		var exit_pos_v: Variant = _active_interior_meta.get("exit_world_pos", Vector3.ZERO)
		if exit_pos_v is Vector3:
			var ep := exit_pos_v as Vector3
			var de := ap.distance_to(ep)
			if de < 2.6 and de < best_score:
				best_score = de
				_active_target = {"kind": "interior_exit", "pos": ep}
				_active_prompt_text = "[E] 离开 %s 返回晨风镇" % _current_room_title

		for sv_v in (_active_interior_meta.get("service_points", []) as Array):
			var sv := sv_v as Dictionary
			var sp_v: Variant = sv.get("pos", Vector3.ZERO)
			if sp_v is Vector3:
				var sp := INTERIOR_STAGE_ORIGIN + (sp_v as Vector3) if not bool(sv.get("is_world", false)) else (sp_v as Vector3)
				var rad := float(sv.get("radius", 2.2))
				var ds := ap.distance_to(sp)
				if ds < rad and ds < best_score:
					best_score = ds
					_active_target = {
						"kind": "shop",
						"service": str(sv.get("service_type", "item_shop")),
						"pos": sp,
					}
					_active_prompt_text = "[E] %s" % str(sv.get("label", "打开服务台")).replace("[F] ", "")

		for inpc_v in (_active_interior_meta.get("indoor_npcs", []) as Array):
			var inpc := inpc_v as Dictionary
			var np_v: Variant = inpc.get("world_pos", inpc.get("pos", Vector3.ZERO))
			if np_v is Vector3:
				var np_pos := np_v as Vector3
				var dn := ap.distance_to(np_pos)
				if dn < 2.5 and dn < best_score:
					best_score = dn
					_active_target = {"kind": "indoor_npc", "npc": inpc, "pos": np_pos}
					_active_prompt_text = "[E] 与 %s 对话" % str(inpc.get("name", "店主"))
	else:
		# 1. Doors
		for d in door_triggers:
			var dp: Vector3 = d["pos"] as Vector3
			var rad := float(d["radius"])
			var dist := Vector2(ap.x - dp.x, ap.z - dp.z).length()
			if dist < rad and absf(ap.y - dp.y) < 2.5 and dist < best_score:
				best_score = dist
				_active_target = {"kind": "door", "door": d}
				_active_prompt_text = str(d["label"])

		# 2. Shops
		for sh in shop_triggers:
			var sp: Vector3 = sh["pos"] as Vector3
			var rad := float(sh["radius"])
			var dist := Vector2(ap.x - sp.x, ap.z - sp.z).length()
			if dist < rad and absf(ap.y - sp.y) < 2.5 and dist < best_score:
				best_score = dist
				_active_target = {"kind": "shop", "service": str(sh["service"])}
				_active_prompt_text = str(sh["label"])

		# 3. NPCs
		for rec in interactive_npcs:
			var np_pos: Vector3 = rec["pos"] as Vector3
			var dist := Vector2(ap.x - np_pos.x, ap.z - np_pos.z).length()
			if dist < 2.75 and absf(ap.y - np_pos.y) < 2.5 and dist < best_score:
				best_score = dist
				_active_target = {"kind": "npc", "rec": rec}
				_active_prompt_text = "[E] 与 %s 对话" % str(rec["name"])

		# 4. Elevator call spots + in-car pad
		if _summit_builder != null:
			var elev_y: float = 0.28
			if _summit_builder.has_method("get_elevator_y"):
				elev_y = float(_summit_builder.call("get_elevator_y"))
			var car_dist := Vector2(ap.x - ELEVATOR_POS.x, ap.z - ELEVATOR_POS.z).length()
			if car_dist < 2.15 and absf(ap.y - elev_y) < 1.8 and car_dist < best_score:
				best_score = car_dist
				_active_target = {"kind": "elevator"}
				_active_prompt_text = "[E] 东崖升降平台 · 选择楼层 (0m / +12m / +24m)"

			var spots_v: Variant = _summit_builder.get("elevator_call_spots")
			if spots_v is Array:
				for sp_v in (spots_v as Array):
					var sp := sp_v as Dictionary
					var cpos: Vector3 = sp["pos"] as Vector3
					var cd := Vector2(ap.x - cpos.x, ap.z - cpos.z).length()
					if cd < 3.0 and absf(ap.y - cpos.y) < 2.5 and cd < best_score:
						best_score = cd
						_active_target = {"kind": "elevator", "call_spot": sp}
						_active_prompt_text = "[E] 呼叫/操作升降梯 (%s)" % str(sp.get("label", "升降平台"))

	if _prompt_panel != null and _prompt_label != null:
		if _active_target.is_empty():
			_prompt_panel.visible = false
		else:
			_prompt_label.text = _active_prompt_text
			_prompt_panel.visible = true


func trigger_interact() -> Dictionary:
	if _quick_bubble_active:
		_hide_quick_bubble()
		return {"action": "close_quick_bubble"}
	if _story_dialogue_active and _dialogue_runner != null:
		if _dialogue_runner.has_method("advance_or_confirm"):
			_dialogue_runner.call("advance_or_confirm")
		return {"action": "advance_story_dialogue"}
	if _elev_picker_open:
		return {"action": "elevator_picker_already_open"}

	_refresh_nearest_target()
	if _active_target.is_empty():
		return {"action": "none"}

	var kind := str(_active_target.get("kind", ""))
	if kind == "npc":
		var rec := _active_target["rec"] as Dictionary
		_interact_with_npc(rec)
		return {"action": "npc", "id": str(rec["id"])}
	elif kind == "indoor_npc":
		var inpc := _active_target["npc"] as Dictionary
		var line := str(inpc.get("line", "欢迎光临！请问需要些什么？"))
		_show_quick_bubble(_player_body, str(inpc.get("name", "店主")), "室内NPC", str(inpc.get("id", "shopkeeper")), line)
		return {"action": "indoor_npc"}
	elif kind == "shop":
		var svc := str(_active_target.get("service", "item_shop"))
		if _shop_ui != null and _shop_ui.has_method("open_service"):
			_shop_open_count += 1
			_shop_ui.call("open_service", svc)
			_sync_movement_lock()
		return {"action": "shop", "service": svc}
	elif kind == "door":
		var d := _active_target["door"] as Dictionary
		enter_interior(d)
		return {"action": "enter_interior", "room_id": str(d["room_id"])}
	elif kind == "interior_exit":
		exit_interior()
		return {"action": "exit_interior"}
	elif kind == "elevator":
		_open_elevator_picker()
		return {"action": "open_elevator_picker"}
	return {"action": "none"}


func _interact_with_npc(rec: Dictionary) -> void:
	_dialog_count += 1
	var nid := str(rec["id"])
	var npc_node := rec.get("node", null) as Node3D
	if _player_body != null and npc_node != null:
		var look_xz := Vector3(_player_body.global_position.x - npc_node.global_position.x, 0.0, _player_body.global_position.z - npc_node.global_position.z)
		if look_xz.length_squared() > 0.01:
			npc_node.rotation.y = atan2(look_xz.x, look_xz.z)

	if nid == "morris" and not _talked_morris and _dialogue_runner != null:
		_rebind_story_actors()
		_dialogue_runner.visible = true
		if _dialogue_runner.call("start_scene", "P0_S01", "P0_S01_001", "P0_S01_009"):
			_story_dialogue_active = true
			_story_beat = "p0_s01_morris"
			_sync_movement_lock()
			return
	elif nid == "mia" and not _talked_mia and _dialogue_runner != null:
		_rebind_story_actors()
		_dialogue_runner.visible = true
		if _dialogue_runner.call("start_scene", "P0_S01", "P0_S01_009", ""):
			_story_dialogue_active = true
			_story_beat = "p0_s01_mia"
			_sync_movement_lock()
			return

	var lines := rec["lines"] as Array
	var text := str(lines[0]) if not lines.is_empty() else "你好，旅人！"
	_show_quick_bubble(npc_node, str(rec["name"]), str(rec["title"]), nid, text)


func _show_quick_bubble(speaker_node: Node3D, s_name: String, s_title: String, s_id: String, text: String) -> void:
	if _speech_bubble == null or not _speech_bubble.has_method("show_line"):
		return
	_bubble_layer.visible = true
	_quick_bubble_active = true
	_speech_bubble.call("show_line", speaker_node, _hero_cam, s_id, s_name, s_title, text, 0, 0, 1, _player_body)
	_sync_movement_lock()


func _hide_quick_bubble() -> void:
	_quick_bubble_active = false
	if _speech_bubble != null and _speech_bubble.has_method("hide_bubble"):
		_speech_bubble.call("hide_bubble")
	_sync_movement_lock()


func _on_story_paused_at_stop_node(scene_id: String, stop_node_id: String) -> void:
	if scene_id == "P0_S01" and stop_node_id == "P0_S01_009":
		_talked_morris = true
		var gs := get_node_or_null("/root/GameState")
		if gs != null:
			gs.set("talked_morris", true)
			gs.set("prologue_stage", "p0_s01_mia")
	_finish_story_dialogue()


func _on_story_scene_completed(scene_id: String) -> void:
	if scene_id == "P0_S01":
		_talked_morris = true
		_talked_mia = true
	_finish_story_dialogue()


func _finish_story_dialogue() -> void:
	_story_dialogue_active = false
	_story_beat = ""
	if _dialogue_runner != null:
		_dialogue_runner.visible = false
	_hide_quick_bubble()
	_sync_movement_lock()


func _on_shop_menu_closed() -> void:
	_sync_movement_lock()


func _open_elevator_picker() -> void:
	_elev_picker_open = true
	if _elev_modal_root != null:
		_elev_modal_root.visible = true
	if _elev_layer != null:
		_elev_layer.visible = true
	var stop_idx := 2
	if _summit_builder != null and _summit_builder.has_method("get_current_stop_idx"):
		stop_idx = int(_summit_builder.call("get_current_stop_idx"))
	var names := ["0m 河港下城", "+12m 崖壁中城", "+24m 主广场"]
	if _elev_status_label != null:
		_elev_status_label.text = "当前停靠：%s" % names[clampi(stop_idx, 0, 2)]
	_sync_movement_lock()


func _close_elevator_picker() -> void:
	_elev_picker_open = false
	if _elev_modal_root != null:
		_elev_modal_root.visible = false
	_sync_movement_lock()


func select_elevator_floor(idx: int) -> void:
	var clamped := clampi(idx, 0, ELEVATOR_STOPS_Y.size() - 1)
	if _summit_builder != null and _summit_builder.has_method("set_elevator_target_y"):
		_summit_builder.call("set_elevator_target_y", float(ELEVATOR_STOPS_Y[clamped]))
		_elevator_ride_count += 1
	_close_elevator_picker()


func enter_interior(door_rec: Dictionary) -> void:
	if _player_body == null or _interior_builder == null:
		return
	var room_id := str(door_rec.get("room_id", "weapon_smith_shop"))
	_saved_exterior_pos = door_rec.get("exit_return", _player_body.global_position) as Vector3
	_saved_exterior_yaw_deg = float(door_rec.get("exit_yaw", 0.0))

	if _town_builder != null and _town_builder.has_method("set_exterior_only_visible"):
		_town_builder.call("set_exterior_only_visible", false)
	_interior_stage_root.position = INTERIOR_STAGE_ORIGIN
	_interior_stage_root.visible = true
	_interior_stage_root.process_mode = Node.PROCESS_MODE_INHERIT

	var meta: Dictionary = _interior_builder.call("build_interior", room_id, _lighting_rig, INTERIOR_STAGE_ORIGIN) as Dictionary
	_active_interior_meta = meta.duplicate(true)
	_current_room_id = room_id
	_current_room_title = str(meta.get("title", room_id))
	_in_interior = true
	_interior_enter_count += 1

	_active_floor_layers.clear()
	for fl_v in (meta.get("floor_layers", []) as Array):
		if fl_v is Dictionary:
			_active_floor_layers.append(fl_v as Dictionary)

	_active_cutaway_walls.clear()
	for cw_v in (meta.get("cutaway_walls", []) as Array):
		if cw_v is Dictionary:
			_active_cutaway_walls.append(cw_v as Dictionary)

	if _lighting_rig != null and _lighting_rig.has_method("apply_lighting_mode"):
		_lighting_rig.call("apply_lighting_mode", "interior_warm")

	if _traversal_controller != null:
		if _traversal_controller.has_method("set_in_interior_mode"):
			_traversal_controller.call("set_in_interior_mode", true, _current_room_title)
		var rec_dist := clampf(float(meta.get("recommended_cam_dist", 15.8)) * 0.72, 8.5, 13.5)
		if _traversal_controller.has_method("set_camera_distance"):
			_traversal_controller.call("set_camera_distance", rec_dist, 0.0)

	var spawn_world := meta.get("spawn_world_pos", INTERIOR_STAGE_ORIGIN + Vector3(0.0, 0.1, 4.0)) as Vector3
	var spawn_yaw := float(meta.get("spawn_yaw_rad", 0.0))
	_player_body.global_position = spawn_world + Vector3(0.0, 0.12, 0.0)
	_player_body.velocity = Vector3.ZERO
	_player_body.rotation.y = spawn_yaw
	if _traversal_controller != null and _traversal_controller.has_method("reset_actor_interpolation"):
		_traversal_controller.call("reset_actor_interpolation")

	_update_interior_floor_slicing()
	_update_interior_cutaway_walls()


func exit_interior() -> void:
	if not _in_interior:
		return
	if _interior_builder != null and _interior_builder.has_method("clear_interior"):
		_interior_builder.call("clear_interior")
	if _lighting_rig != null:
		if _lighting_rig.has_method("clear_interior_lights"):
			_lighting_rig.call("clear_interior_lights")
		if _lighting_rig.has_method("apply_lighting_mode"):
			_lighting_rig.call("apply_lighting_mode", "s3_golden_hour_3c")

	_interior_stage_root.visible = false
	_interior_stage_root.process_mode = Node.PROCESS_MODE_DISABLED
	if _town_builder != null and _town_builder.has_method("set_exterior_only_visible"):
		_town_builder.call("set_exterior_only_visible", true)

	_in_interior = false
	_current_room_id = ""
	_current_room_title = ""
	_active_interior_meta.clear()
	_active_floor_layers.clear()
	_active_cutaway_walls.clear()

	if _traversal_controller != null:
		if _traversal_controller.has_method("set_in_interior_mode"):
			_traversal_controller.call("set_in_interior_mode", false, "")
		if _traversal_controller.has_method("set_camera_distance"):
			_traversal_controller.call("set_camera_distance", 8.8, 0.0)
		if _traversal_controller.has_method("teleport_trio"):
			_traversal_controller.call("teleport_trio", _saved_exterior_pos, _saved_exterior_yaw_deg)


func _update_interior_floor_slicing() -> void:
	if _active_floor_layers.is_empty() or _player_body == null:
		return
	var rel_y := _player_body.global_position.y - INTERIOR_STAGE_ORIGIN.y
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
		if vroot is Node3D:
			(vroot as Node3D).visible = (fy <= cur_fy + 0.1)


func _update_interior_cutaway_walls() -> void:
	if not _in_interior or _active_cutaway_walls.is_empty() or _hero_cam == null or _player_body == null:
		return
	var focus := _player_body.global_position
	var cam_xz := Vector2(_hero_cam.global_position.x - focus.x, _hero_cam.global_position.z - focus.z)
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


# ---------------------------------------------------------------------------
# QA / Automated Demo Script Hooks
# ---------------------------------------------------------------------------
func advance_dialogue() -> void:
	if _quick_bubble_active:
		_hide_quick_bubble()
	elif _story_dialogue_active and _dialogue_runner != null and _dialogue_runner.has_method("advance_or_confirm"):
		_dialogue_runner.call("advance_or_confirm")


func buy_first_shop_item() -> Dictionary:
	if _shop_ui == null:
		return {"ok": false}
	if _shop_ui.has_method("qa_click_buy_item"):
		return _shop_ui.call("qa_click_buy_item", "herb", 1) as Dictionary
	return {"ok": false}


func open_bag_menu() -> void:
	if _shop_ui != null and _shop_ui.has_method("open_service"):
		_shop_open_count += 1
		_shop_ui.call("open_service", "bag_equip")
		_sync_movement_lock()


func close_active_ui() -> void:
	if _elev_picker_open:
		_close_elevator_picker()
	if _quick_bubble_active:
		_hide_quick_bubble()
	if _story_dialogue_active:
		_finish_story_dialogue()
	if _shop_ui != null and _shop_ui.has_method("is_menu_open") and bool(_shop_ui.call("is_menu_open")):
		_shop_ui.call("close_menu")
	_sync_movement_lock()


func get_interaction_state() -> Dictionary:
	var shop_open := false
	if _shop_ui != null and _shop_ui.has_method("is_menu_open"):
		shop_open = bool(_shop_ui.call("is_menu_open"))
	var visible_cutaways := 0
	for cw in _active_cutaway_walls:
		var node: Variant = cw.get("node", null)
		if node is Node3D and (node as Node3D).visible:
			visible_cutaways += 1
	return {
		"ui_enabled": _ui_enabled,
		"in_interior": _in_interior,
		"current_room_id": _current_room_id,
		"active_prompt": _active_prompt_text,
		"story_dialogue_active": _story_dialogue_active,
		"quick_bubble_active": _quick_bubble_active,
		"shop_open": shop_open,
		"elevator_picker_open": _elev_picker_open,
		"talked_morris": _talked_morris,
		"talked_mia": _talked_mia,
		"dialog_count": _dialog_count,
		"shop_open_count": _shop_open_count,
		"interior_enter_count": _interior_enter_count,
		"elevator_ride_count": _elevator_ride_count,
		"visible_cutaway_walls": visible_cutaways,
		"total_cutaway_walls": _active_cutaway_walls.size(),
	}
