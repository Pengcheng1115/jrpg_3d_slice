extends Node2D
class_name MorningwindPlaza2DController

const FF9SpeechBubbleScript := preload("res://scripts/ui/ff9_speech_bubble.gd")
const TitleOverlayScript := preload("res://scripts/ui/title_overlay.gd")
const PaperPuppet2DScript := preload("res://scripts/visual/paper_puppet_2d.gd")

const LAYOUT_COORDS_PATH := "res://assets/plan_a_2d/town/town_layout_coords.json"
const THEME_PATH := "res://assets/ui_round5/windbell_parchment_theme.tres"
const AUDIO_SETTINGS_OVERLAY_PATH := "res://scripts/ui/audio_settings_overlay.gd"
const EVENT_CG_OVERLAY_PATH := "res://scripts/ui/event_cg_overlay.gd"
const DIALOGUE_RUNNER_PATH := "res://scripts/dialogue/dialogue_runner.gd"
const FOUNTAIN_AMBIENT_WAV := "res://assets/audio/ambient_round6/amb_fountain_water.wav"

const TEX_SKY_FAR := "res://assets/plan_a_2d/town/town_sky_far.png"
const TEX_STREET_MAIN := "res://assets/plan_a_2d/town/town_street_main.png"
const TEX_WINDMILL_BLADES := "res://assets/plan_a_2d/town/windmill_blades_2d.png"
const TEX_FG_BARREL := "res://assets/plan_a_2d/town/fg_barrel_flowers.png"

const TEX_CHAR_AREN := "res://assets/plan_a_2d/sprites/char_aren.png"
const TEX_CHAR_BARON := "res://assets/plan_a_2d/sprites/char_baron.png"
const TEX_CHAR_LINA := "res://assets/plan_a_2d/sprites/char_lina.png"
const TEX_NPC_MORRIS := "res://assets/plan_a_2d/sprites/npc_morris.png"
const TEX_NPC_MIA := "res://assets/plan_a_2d/sprites/npc_mia.png"

const DEFAULT_STREET_WIDTH := 2695.0
const DEFAULT_STREET_HEIGHT := 1080.0
const DEFAULT_WALK_MIN_X := 90.0
const DEFAULT_WALK_MAX_X := 2590.0
const WALK_BAND_HALF_Y := 26.0
const WALK_SPEED_X := 265.0
const RUN_SPEED_X := 430.0
const WALK_SPEED_Y := 135.0
const RUN_SPEED_Y := 215.0
const CAM_DAMP_SPEED := 9.0
const WINDMILL_RAD_PER_SEC := 0.38

const SPAWN_SOUTH_X := 420.0

const INTERACT_RANGE_PX := 210.0
const POLITE_MIN_DIST_PX := 165.0
const POLITE_TARGET_DIST_PX := 182.0
const POLITE_STEP_SEC := 0.16

const DEFAULT_WALK_Y := 1006.0
const DEFAULT_FOUNTAIN_X := 1174.0
const DEFAULT_BAKERY_X := 1643.0
const DEFAULT_NORTH_GATE_X := 2325.0
const DEFAULT_GATE_ARCH_HEIGHT := 359.0
const DEFAULT_WINDMILL_HUB_X := 1911.0
const DEFAULT_WINDMILL_HUB_Y := 325.0
const DEFAULT_WINDMILL_HUB_RADIUS := 50.0

# Exact legacy 8 lines preserved verbatim from ff9_plaza_controller.gd
const NPC_DEFS := [
	{
		"id": "morris",
		"name": "镇长莫里斯",
		"title": "晨风镇镇长",
		"tex_path": TEX_NPC_MORRIS,
		"height_px": 214.0,
		"native_faces_right": false,
		"expressions": [1, 0, 2, 1],
		"lines": [
			"欢迎回到晨风镇，艾伦！最近北门外聚集了不少魔物，镇里的商队都暂时停下来了。",
			"你看广场周围——西南边是老酒馆，东北石阶高台上的镇长官邸与风车磨坊今天也在迎风运转呢。",
			"你的同伴莉娜和巴隆已经在北门外先一步侦察了，出发前可以去东南角的面包杂货铺找米娅问问补给。",
			"沿着中央喷泉往北直走穿过石城门就能迎战魔物，祝你们凯旋！"
		],
	},
	{
		"id": "mia",
		"name": "少女米娅",
		"title": "面包杂货铺",
		"tex_path": TEX_NPC_MIA,
		"height_px": 194.0,
		"native_faces_right": false,
		"expressions": [1, 0, 2, 3],
		"lines": [
			"早安，艾伦！刚出炉的蜂蜜面包香气飘满整条街呢，你准备出北门巡逻吗？",
			"我往你的行囊里放好了 4 份治疗草药和 3 瓶魔力以太，战斗中按【道具】就能立刻使用哦。",
			"还有个小诀窍：战斗中全队共享一条【极限槽】，攻击和受伤都会攒满它，100% 时能发动金色合击必杀！",
			"巴隆会用重盾守住前排，莉娜的星辉愈疗能同时治疗全队，快去北门外和他们汇合吧！"
		],
	},
]

# Public properties read by QA runners & FF9SpeechBubble
var player: Node2D = null
var follow_cam: Camera2D = null
var input_locked: bool = false
var demo_move_dir: Vector2 = Vector2.ZERO
var demo_sprint: bool = false

# Scene node references
@onready var _sky_sprite: Sprite2D = $FarSkyLayer/SkySprite
@onready var _street_sprite: Sprite2D = $MainStreetLayer/StreetSprite
@onready var _windmill_blades: Sprite2D = $MainStreetLayer/WindmillBlades
@onready var _fountain_glow: Sprite2D = $MainStreetLayer/FountainGlow
@onready var _sunbeam_a: Polygon2D = $MainStreetLayer/SunbeamShaftA
@onready var _sunbeam_b: Polygon2D = $MainStreetLayer/SunbeamShaftB
@onready var _petals_particles: CPUParticles2D = $MainStreetLayer/MorningwindPetals
@onready var _actors_layer: Node2D = $ActorsLayer
@onready var _player_puppet: Node2D = $ActorsLayer/PlayerPuppet
@onready var _morris_puppet: Node2D = $ActorsLayer/MorrisPuppet
@onready var _mia_puppet: Node2D = $ActorsLayer/MiaPuppet
@onready var _baron_puppet: Node2D = $ActorsLayer/BaronPuppet
@onready var _lina_puppet: Node2D = $ActorsLayer/LinaPuppet
@onready var _fg_barrel_left: Sprite2D = $ForegroundLayer/FgBarrelLeft
@onready var _fg_barrel_right: Sprite2D = $ForegroundLayer/FgBarrelRight
@onready var _camera_2d: Camera2D = $FollowCamera2D

@onready var _hud_layer: CanvasLayer = $TownHUD
@onready var _hud_root: Control = $TownHUD/HUDRoot
@onready var _top_panel: PanelContainer = $TownHUD/HUDRoot/LocationPanel
@onready var _top_vbox: VBoxContainer = $TownHUD/HUDRoot/LocationPanel/TopVBox
@onready var _zone_title_lbl: Label = $TownHUD/HUDRoot/LocationPanel/TopVBox/TitleRow/ZoneTitleLabel
@onready var _status_lbl: Label = $TownHUD/HUDRoot/LocationPanel/TopVBox/StatusLabel
@onready var _hint_lbl: Label = $TownHUD/HUDRoot/LocationPanel/TopVBox/HintLabel
@onready var _audio_btn: Button = $TownHUD/HUDRoot/AudioSettingsBtn
@onready var _prompt_panel: PanelContainer = $TownHUD/HUDRoot/InteractPromptPanel
@onready var _prompt_lbl: Label = $TownHUD/HUDRoot/InteractPromptPanel/InteractPromptLabel

# Layout coordinates (overridden by town_layout_coords.json when available; public for QA reads)
var _layout_coords: Dictionary = {}
var street_width: float = DEFAULT_STREET_WIDTH
var street_height: float = DEFAULT_STREET_HEIGHT
var walk_min_x: float = DEFAULT_WALK_MIN_X
var walk_max_x: float = DEFAULT_WALK_MAX_X
var walk_y: float = DEFAULT_WALK_Y
var fountain_x: float = DEFAULT_FOUNTAIN_X
var bakery_x: float = DEFAULT_BAKERY_X
var north_gate_x: float = DEFAULT_NORTH_GATE_X
var gate_arch_height_px: float = DEFAULT_GATE_ARCH_HEIGHT
var windmill_hub_x: float = DEFAULT_WINDMILL_HUB_X
var windmill_hub_y: float = DEFAULT_WINDMILL_HUB_Y
var windmill_hub_radius_px: float = DEFAULT_WINDMILL_HUB_RADIUS
var north_exit_x: float = DEFAULT_NORTH_GATE_X + 35.0
var north_return_x: float = DEFAULT_NORTH_GATE_X - 150.0

# Runtime actors & dialogue state
var _npc_records: Array[Dictionary] = []
var _story_actor_map: Dictionary = {}
var _speech_bubble: Control = null
var _title_overlay: TitleOverlay = null
var _audio_overlay: Node = null
var _event_cg_overlay: CanvasLayer = null
var _dialogue_runner: CanvasLayer = null
var _fountain_audio_2d: AudioStreamPlayer2D = null

var _cam_x: float = 960.0
var _anim_time: float = 0.0
var _last_zone_name: String = ""
var _nearby_npc: Dictionary = {}
var _active_npc: Dictionary = {}
var _dialogue_idx: int = 0
var _dialogue_active: bool = false
var _dialogue_starting: bool = false
var _dialogue_session_id: int = 0
var _dialogue_opened_frame: int = -1
var _step_back_tween: Tween = null

var _title_active: bool = false
var _exit_triggered: bool = false
var _audio_overlay_was_open: bool = false
var _story_dialogue_busy: bool = false
var _story_beat_active: String = ""
var _story_interact_cooldown: float = 0.0
var _north_gate_guard_cooldown: float = 0.0

var _is_moving: bool = false
var _is_running: bool = false
var _aren_facing_right: bool = true
var _trail_side_sign: float = 1.0 # +1 means player last moved right -> companions trail to left
var _footstep_timer: float = 0.0
var _footstep_toggle: bool = false
var _last_dialogue_spacing: Dictionary = {
	"npc_id": "",
	"before_px": 0.0,
	"after_px": 0.0,
	"stepped_back": false,
	"target_px": POLITE_TARGET_DIST_PX,
}


func _ready() -> void:
	_load_town_layout_coords()
	_ensure_scene_textures_loaded()
	_setup_camera()
	_setup_puppets()
	_apply_layout_positions()
	_setup_hud_and_overlays()
	_init_story_prologue_systems()
	_setup_fountain_audio_2d()

	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_signal("ui_scale_changed"):
		if not gs.is_connected("ui_scale_changed", Callable(self, "_on_ui_scale_changed")):
			gs.connect("ui_scale_changed", Callable(self, "_on_ui_scale_changed"))

	_refresh_zone_plaque(true)
	_refresh_status_text()
	_init_town_audio_and_title()


func _has_cmdline_flag(flag: String) -> bool:
	var all_args := PackedStringArray()
	all_args.append_array(OS.get_cmdline_args())
	all_args.append_array(OS.get_cmdline_user_args())
	for a in all_args:
		if a == flag or a.begins_with(flag + "="):
			return true
	return false


func _load_town_layout_coords() -> void:
	_layout_coords = {
		"street_width": DEFAULT_STREET_WIDTH,
		"street_height": DEFAULT_STREET_HEIGHT,
		"walk_min_x": DEFAULT_WALK_MIN_X,
		"walk_max_x": DEFAULT_WALK_MAX_X,
		"walk_y": DEFAULT_WALK_Y,
		"fountain_x": DEFAULT_FOUNTAIN_X,
		"bakery_x": DEFAULT_BAKERY_X,
		"north_gate_x": DEFAULT_NORTH_GATE_X,
		"gate_arch_height_px": DEFAULT_GATE_ARCH_HEIGHT,
		"windmill_hub_x": DEFAULT_WINDMILL_HUB_X,
		"windmill_hub_y": DEFAULT_WINDMILL_HUB_Y,
		"windmill_hub_radius_px": DEFAULT_WINDMILL_HUB_RADIUS,
	}

	var abs_path := ProjectSettings.globalize_path(LAYOUT_COORDS_PATH)
	var raw_txt := ""
	if FileAccess.file_exists(abs_path):
		raw_txt = FileAccess.get_file_as_string(abs_path)
	elif FileAccess.file_exists(LAYOUT_COORDS_PATH):
		raw_txt = FileAccess.get_file_as_string(LAYOUT_COORDS_PATH)

	if not raw_txt.is_empty():
		var parsed: Variant = JSON.parse_string(raw_txt)
		if parsed is Dictionary:
			var d := parsed as Dictionary
			for k in d.keys():
				_layout_coords[k] = d[k]

	street_width = maxf(1920.0, float(_layout_coords.get("street_width", DEFAULT_STREET_WIDTH)))
	street_height = maxf(1080.0, float(_layout_coords.get("street_height", DEFAULT_STREET_HEIGHT)))
	walk_min_x = clampf(float(_layout_coords.get("walk_min_x", DEFAULT_WALK_MIN_X)), 40.0, street_width * 0.4)
	walk_max_x = clampf(float(_layout_coords.get("walk_max_x", DEFAULT_WALK_MAX_X)), walk_min_x + 400.0, street_width - 40.0)
	walk_y = clampf(float(_layout_coords.get("walk_y", DEFAULT_WALK_Y)), 720.0, street_height - 40.0)
	fountain_x = float(_layout_coords.get("fountain_x", DEFAULT_FOUNTAIN_X))
	bakery_x = float(_layout_coords.get("bakery_x", DEFAULT_BAKERY_X))
	north_gate_x = float(_layout_coords.get("north_gate_x", DEFAULT_NORTH_GATE_X))
	gate_arch_height_px = float(_layout_coords.get("gate_arch_height_px", DEFAULT_GATE_ARCH_HEIGHT))
	windmill_hub_x = float(_layout_coords.get("windmill_hub_x", DEFAULT_WINDMILL_HUB_X))
	windmill_hub_y = float(_layout_coords.get("windmill_hub_y", DEFAULT_WINDMILL_HUB_Y))
	windmill_hub_radius_px = maxf(24.0, float(_layout_coords.get("windmill_hub_radius_px", DEFAULT_WINDMILL_HUB_RADIUS)))
	north_exit_x = clampf(north_gate_x + 35.0, north_gate_x + 20.0, walk_max_x - 20.0)
	north_return_x = clampf(north_gate_x - 150.0, walk_min_x + 120.0, north_exit_x - 120.0)


func _load_tex_safe(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var loaded := ResourceLoader.load(res_path) as Texture2D
		if loaded != null:
			return loaded
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _ensure_scene_textures_loaded() -> void:
	if _sky_sprite != null:
		if _sky_sprite.texture == null:
			_sky_sprite.texture = _load_tex_safe(TEX_SKY_FAR)
		if _sky_sprite.texture != null:
			var sz := _sky_sprite.texture.get_size()
			if sz.x > 0.0 and sz.y > 0.0 and (not is_equal_approx(sz.x, 2560.0) or not is_equal_approx(sz.y, street_height)):
				_sky_sprite.scale = Vector2(maxf(1.0, 2560.0 / sz.x), street_height / sz.y)

	if _street_sprite != null:
		if _street_sprite.texture == null:
			_street_sprite.texture = _load_tex_safe(TEX_STREET_MAIN)
		if _street_sprite.texture != null:
			var sz := _street_sprite.texture.get_size()
			if sz.x > 0.0 and sz.y > 0.0:
				# Preserve natural aspect ratio (do NOT stretch horizontally)
				street_width = maxf(1920.0, sz.x)
				street_height = maxf(1080.0, sz.y)
				_street_sprite.scale = Vector2.ONE

	if _windmill_blades != null:
		if _windmill_blades.texture == null:
			_windmill_blades.texture = _load_tex_safe(TEX_WINDMILL_BLADES)
		_windmill_blades.centered = true
		if _layout_coords.has("windmill_blades_scale"):
			var sc := float(_layout_coords["windmill_blades_scale"])
			_windmill_blades.scale = Vector2(sc, sc)
		elif _windmill_blades.texture != null:
			var bsz := _windmill_blades.texture.get_size()
			if bsz.y > 0.0:
				var target_blade_px := clampf(float(_layout_coords.get("windmill_blade_diameter_px", 362.0)), 340.0, 380.0)
				var s := clampf(target_blade_px / 478.0, 0.72, 0.78)
				_windmill_blades.scale = Vector2(s, s)

	var barrel_tex: Texture2D = null
	if _fg_barrel_left != null and _fg_barrel_left.texture != null:
		barrel_tex = _fg_barrel_left.texture
	else:
		barrel_tex = _load_tex_safe(TEX_FG_BARREL)

	var fg_sprites: Array[Sprite2D] = [_fg_barrel_left, _fg_barrel_right]
	for fg_sp: Sprite2D in fg_sprites:
		if fg_sp != null:
			if fg_sp.texture == null and barrel_tex != null:
				fg_sp.texture = barrel_tex
			if fg_sp.texture != null:
				var fsz: Vector2 = fg_sp.texture.get_size()
				if fsz.y > 0.0:
					var target_h: float = 170.0
					var sc: float = target_h / fsz.y
					fg_sp.scale = Vector2(sc, sc)
					fg_sp.centered = true
					fg_sp.offset = Vector2(0.0, -fsz.y * 0.5)


func _setup_camera() -> void:
	follow_cam = _camera_2d
	if follow_cam == null:
		follow_cam = Camera2D.new()
		follow_cam.name = "FollowCamera2D"
		add_child(follow_cam)
	follow_cam.limit_left = 0
	follow_cam.limit_top = 0
	follow_cam.limit_right = int(street_width)
	follow_cam.limit_bottom = int(street_height)
	follow_cam.position_smoothing_enabled = false
	follow_cam.make_current()


func _setup_puppets() -> void:
	player = _player_puppet
	_npc_records.clear()

	if _player_puppet != null:
		if _player_puppet.get_script() == null:
			_player_puppet.set_script(PaperPuppet2DScript)
		if _player_puppet.has_method("setup_puppet"):
			_player_puppet.call("setup_puppet", "aren", TEX_CHAR_AREN, 204.0, true)

	var morris_def: Dictionary = NPC_DEFS[0].duplicate(true)
	if _morris_puppet != null:
		if _morris_puppet.get_script() == null:
			_morris_puppet.set_script(PaperPuppet2DScript)
		if _morris_puppet.has_method("setup_puppet"):
			_morris_puppet.call("setup_puppet", "morris", TEX_NPC_MORRIS, float(morris_def.get("height_px", 214.0)), false)
		_morris_puppet.call("set_move_state", false, false)
	morris_def["node"] = _morris_puppet
	_npc_records.append(morris_def)

	var mia_def: Dictionary = NPC_DEFS[1].duplicate(true)
	if _mia_puppet != null:
		if _mia_puppet.get_script() == null:
			_mia_puppet.set_script(PaperPuppet2DScript)
		if _mia_puppet.has_method("setup_puppet"):
			_mia_puppet.call("setup_puppet", "mia", TEX_NPC_MIA, float(mia_def.get("height_px", 194.0)), false)
		_mia_puppet.call("set_move_state", false, false)
	mia_def["node"] = _mia_puppet
	_npc_records.append(mia_def)

	if _baron_puppet != null:
		if _baron_puppet.get_script() == null:
			_baron_puppet.set_script(PaperPuppet2DScript)
		if _baron_puppet.has_method("setup_puppet"):
			_baron_puppet.call("setup_puppet", "baron", TEX_CHAR_BARON, 226.0, true)
		_baron_puppet.call("set_move_state", false, false)
		_npc_records.append({
			"id": "baron",
			"name": "巴隆",
			"title": "重装铁卫",
			"node": _baron_puppet,
			"expressions": [0],
			"lines": ["……"],
		})

	if _lina_puppet != null:
		if _lina_puppet.get_script() == null:
			_lina_puppet.set_script(PaperPuppet2DScript)
		if _lina_puppet.has_method("setup_puppet"):
			_lina_puppet.call("setup_puppet", "lina", TEX_CHAR_LINA, 192.0, true)
		_lina_puppet.call("set_move_state", false, false)
		_npc_records.append({
			"id": "lina",
			"name": "莉娜",
			"title": "白魔导士",
			"node": _lina_puppet,
			"expressions": [0],
			"lines": ["……"],
		})


func _apply_layout_positions() -> void:
	if follow_cam != null:
		follow_cam.limit_right = int(street_width)
		follow_cam.limit_bottom = int(street_height)

	if _windmill_blades != null:
		_windmill_blades.position = Vector2(windmill_hub_x, windmill_hub_y)

	if _fountain_glow != null:
		var fy := float(_layout_coords.get("fountain_y", 755.0))
		_fountain_glow.position = Vector2(fountain_x, fy)

	if _petals_particles != null:
		_petals_particles.position = Vector2(street_width * 0.5, 110.0)
		_petals_particles.emission_rect_extents = Vector2(street_width * 0.5, 120.0)

	if _fg_barrel_left != null:
		_fg_barrel_left.position = Vector2(125.0, street_height + 10.0)
	if _fg_barrel_right != null:
		var max_cam_left := maxf(0.0, street_width - 1920.0)
		var right_fg_x := street_width + max_cam_left * 0.18 - 115.0
		_fg_barrel_right.position = Vector2(right_fg_x, street_height + 10.0)

	if _morris_puppet != null:
		_morris_puppet.position = Vector2(fountain_x + 120.0, walk_y)
		if _morris_puppet.has_method("set_facing_right"):
			_morris_puppet.call("set_facing_right", false, true)

	if _mia_puppet != null:
		_mia_puppet.position = Vector2(bakery_x, walk_y)
		if _mia_puppet.has_method("set_facing_right"):
			_mia_puppet.call("set_facing_right", false, true)

	var spawn_x := north_return_x if GameState.town_spawn_mode == "north_return" else SPAWN_SOUTH_X
	spawn_x = clampf(spawn_x, walk_min_x, walk_max_x)
	_aren_facing_right = (GameState.town_spawn_mode != "north_return")
	_trail_side_sign = 1.0 if _aren_facing_right else -1.0
	if _player_puppet != null:
		_player_puppet.position = Vector2(spawn_x, walk_y)
		if _player_puppet.has_method("set_facing_right"):
			_player_puppet.call("set_facing_right", _aren_facing_right, true)
		if _player_puppet.has_method("set_move_state"):
			_player_puppet.call("set_move_state", false, false)

	_sync_companions_initial_state()
	_snap_camera_to_player()


func _should_companions_be_visible() -> bool:
	if not GameState.story_mode:
		return false
	return GameState.prologue_stage in ["p0_s02_north_gate", "p0_s03_grassland", "slice_free_roam", "prologue_cleared"]


func _is_companion_follow_active() -> bool:
	if not GameState.story_mode:
		return false
	return GameState.prologue_stage in ["p0_s03_grassland", "slice_free_roam", "prologue_cleared"]


func _sync_companions_initial_state() -> void:
	var show_comp := _should_companions_be_visible()
	if _baron_puppet != null:
		_baron_puppet.visible = show_comp
	if _lina_puppet != null:
		_lina_puppet.visible = show_comp
	if not show_comp:
		return

	if GameState.prologue_stage == "p0_s02_north_gate":
		if _baron_puppet != null:
			_baron_puppet.position = Vector2(north_gate_x - 210.0, walk_y - 4.0)
			if _baron_puppet.has_method("set_facing_right"):
				_baron_puppet.call("set_facing_right", false, true)
		if _lina_puppet != null:
			_lina_puppet.position = Vector2(north_gate_x - 105.0, walk_y + 4.0)
			if _lina_puppet.has_method("set_facing_right"):
				_lina_puppet.call("set_facing_right", false, true)
	elif _player_puppet != null:
		var px := _player_puppet.position.x
		var py := _player_puppet.position.y
		if _baron_puppet != null:
			_baron_puppet.position = Vector2(clampf(px - _trail_side_sign * 88.0, walk_min_x, walk_max_x), clampf(py - 6.0, walk_y - WALK_BAND_HALF_Y, walk_y + WALK_BAND_HALF_Y))
			if _baron_puppet.has_method("set_facing_right"):
				_baron_puppet.call("set_facing_right", _aren_facing_right, true)
		if _lina_puppet != null:
			_lina_puppet.position = Vector2(clampf(px - _trail_side_sign * 168.0, walk_min_x, walk_max_x), clampf(py + 6.0, walk_y - WALK_BAND_HALF_Y, walk_y + WALK_BAND_HALF_Y))
			if _lina_puppet.has_method("set_facing_right"):
				_lina_puppet.call("set_facing_right", _aren_facing_right, true)


func _get_viewport_half_width() -> float:
	var vp := get_viewport()
	if vp != null:
		var sz := vp.get_visible_rect().size
		if sz.x > 100.0:
			return sz.x * 0.5
	return 960.0


func _snap_camera_to_player() -> void:
	if follow_cam == null:
		return
	var half_w := _get_viewport_half_width()
	var px := _player_puppet.position.x if _player_puppet != null else SPAWN_SOUTH_X
	_cam_x = clampf(px, half_w, maxf(half_w, street_width - half_w))
	follow_cam.position = Vector2(_cam_x, street_height * 0.5)
	follow_cam.reset_smoothing()
	follow_cam.force_update_scroll()


func _setup_hud_and_overlays() -> void:
	if _hud_root != null:
		var gs := get_node_or_null("/root/GameState")
		if gs != null and gs.get("ui_theme") is Theme:
			_hud_root.theme = gs.get("ui_theme") as Theme
		elif ResourceLoader.exists(THEME_PATH):
			_hud_root.theme = ResourceLoader.load(THEME_PATH) as Theme

	if _status_lbl != null:
		_status_lbl.add_theme_color_override("font_color", Color("#2A1E1B"))
	if _hint_lbl != null:
		_hint_lbl.add_theme_color_override("font_color", Color("#7A4B1E"))
	if _prompt_lbl != null:
		_prompt_lbl.add_theme_color_override("font_color", Color("#5E3415"))

	if _audio_btn != null and not _audio_btn.pressed.is_connected(_toggle_audio_settings_overlay):
		_audio_btn.pressed.connect(_toggle_audio_settings_overlay)

	if _hud_root != null and _speech_bubble == null:
		_speech_bubble = FF9SpeechBubbleScript.new()
		_speech_bubble.name = "FF9SpeechBubble"
		if _speech_bubble.has_method("set_player_node"):
			_speech_bubble.call("set_player_node", _player_puppet)
		if _speech_bubble.has_method("update_camera"):
			_speech_bubble.call("update_camera", follow_cam)
		_hud_root.add_child(_speech_bubble)

	if _hud_root != null and _title_overlay == null:
		_title_overlay = TitleOverlayScript.new()
		_title_overlay.name = "TitleOverlay"
		_title_overlay.start_requested.connect(_on_title_start_requested)
		_title_overlay.title_dismissed.connect(_on_title_dismissed)
		_title_overlay.audio_settings_requested.connect(_toggle_audio_settings_overlay)
		_hud_root.add_child(_title_overlay)

	_mount_audio_settings_overlay()
	_apply_hud_ui_scale()


func _get_ui_scale() -> float:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.get("ui_scale") != null:
		return clampf(float(gs.get("ui_scale")), 0.8, 1.8)
	return 1.25


func _on_ui_scale_changed(_new_scale: float) -> void:
	_apply_hud_ui_scale()


func _apply_hud_ui_scale() -> void:
	var sc := _get_ui_scale()
	if _top_panel != null:
		_top_panel.position = Vector2(28.0, 22.0)
		_top_panel.custom_minimum_size = Vector2(580.0 * sc, 0.0)
		_top_panel.reset_size()
	if _top_vbox != null:
		_top_vbox.add_theme_constant_override("separation", roundi(5.0 * sc))
	if _zone_title_lbl != null:
		_zone_title_lbl.add_theme_font_size_override("font_size", roundi(22.0 * sc))
	if _status_lbl != null:
		_status_lbl.add_theme_font_size_override("font_size", roundi(17.0 * sc))
	if _hint_lbl != null:
		_hint_lbl.add_theme_font_size_override("font_size", roundi(15.0 * sc))
	if _audio_btn != null:
		var btn_w := roundi(196.0 * sc)
		var btn_h := roundi(40.0 * sc)
		_audio_btn.add_theme_font_size_override("font_size", roundi(16.0 * sc))
		_audio_btn.custom_minimum_size = Vector2(btn_w, btn_h)
		_audio_btn.offset_right = -28.0
		_audio_btn.offset_left = -(btn_w + 28.0)
		_audio_btn.offset_top = 22.0
		_audio_btn.offset_bottom = 22.0 + btn_h
	if _prompt_panel != null:
		var half_w := 230.0 * sc
		var bot_gap := 64.0 * sc
		var box_h := 66.0 * sc
		_prompt_panel.offset_left = -half_w
		_prompt_panel.offset_right = half_w
		_prompt_panel.offset_bottom = -bot_gap
		_prompt_panel.offset_top = -(bot_gap + box_h)
	if _prompt_lbl != null:
		_prompt_lbl.add_theme_font_size_override("font_size", roundi(21.0 * sc))


func _mount_audio_settings_overlay() -> void:
	if _audio_overlay != null and is_instance_valid(_audio_overlay):
		return
	var tree := get_tree()
	if tree != null:
		for existing in tree.get_nodes_in_group("windbell_audio_overlay"):
			if is_instance_valid(existing):
				_audio_overlay = existing
				return
	if not ResourceLoader.exists(AUDIO_SETTINGS_OVERLAY_PATH):
		return
	var scr := ResourceLoader.load(AUDIO_SETTINGS_OVERLAY_PATH) as Script
	if scr == null:
		return
	var inst: Variant = scr.new()
	if not (inst is Node):
		return
	_audio_overlay = inst as Node
	_audio_overlay.name = "AudioSettingsOverlay"
	if _audio_overlay is CanvasLayer:
		(_audio_overlay as CanvasLayer).layer = maxi((_audio_overlay as CanvasLayer).layer, 45)
		add_child(_audio_overlay)
	elif _hud_root != null:
		_hud_root.add_child(_audio_overlay)
	else:
		add_child(_audio_overlay)


func _is_audio_overlay_open() -> bool:
	if _audio_overlay == null or not is_instance_valid(_audio_overlay):
		return false
	if _audio_overlay.has_method("is_open"):
		return bool(_audio_overlay.call("is_open"))
	if "visible" in _audio_overlay:
		return bool(_audio_overlay.get("visible"))
	return false


func _toggle_audio_settings_overlay() -> void:
	_mount_audio_settings_overlay()
	if _audio_overlay == null:
		return
	if _audio_overlay.has_method("toggle_panel"):
		_audio_overlay.call("toggle_panel")
	elif _is_audio_overlay_open() and _audio_overlay.has_method("close_panel"):
		_audio_overlay.call("close_panel")
	elif not _is_audio_overlay_open() and _audio_overlay.has_method("open_panel"):
		_audio_overlay.call("open_panel")
	elif "visible" in _audio_overlay:
		_audio_overlay.set("visible", not bool(_audio_overlay.get("visible")))


func _setup_fountain_audio_2d() -> void:
	if _fountain_audio_2d != null or DisplayServer.get_name() == "headless":
		return
	if not ResourceLoader.exists(FOUNTAIN_AMBIENT_WAV):
		return
	var st := ResourceLoader.load(FOUNTAIN_AMBIENT_WAV) as AudioStream
	if st == null:
		return
	if st is AudioStreamWAV:
		var wav := st as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		if wav.loop_end <= 0 and wav.mix_rate > 0:
			wav.loop_end = int(round(wav.get_length() * float(wav.mix_rate)))
	_fountain_audio_2d = AudioStreamPlayer2D.new()
	_fountain_audio_2d.name = "SpatialFountainWater2D"
	_fountain_audio_2d.bus = &"Ambient"
	_fountain_audio_2d.stream = st
	_fountain_audio_2d.position = Vector2(fountain_x, walk_y)
	_fountain_audio_2d.max_distance = 1350.0
	_fountain_audio_2d.attenuation = 1.4
	_fountain_audio_2d.volume_db = -5.5
	add_child(_fountain_audio_2d)
	_fountain_audio_2d.play()


func _should_skip_title_overlay() -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	if GameState.is_auto_demo or GameState.is_benchmark or GameState.is_verify_edge:
		return true
	if bool(GameState.get("is_slice_2d_e2e")) or bool(GameState.get("is_benchmark_2d")):
		return true
	if not GameState.preview_path.is_empty() or not GameState.capture_dir.is_empty():
		return true
	if GameState.town_spawn_mode == "north_return":
		return true
	if GameState.story_mode and GameState.prologue_stage != "p0_s01_morris":
		return true
	var skip_flags: Array[String] = ["--slice-2d-e2e", "--benchmark-2d", "--skip-title", "--auto-demo", "--benchmark", "--verify-edge"]
	for flag: String in skip_flags:
		if _has_cmdline_flag(flag):
			return true
	return false


func _init_town_audio_and_title() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("set_ambient_mode"):
		am.call("set_ambient_mode", "town", 0.8)

	var skip_title := _should_skip_title_overlay()
	if skip_title:
		_title_active = false
		input_locked = false
		if _title_overlay != null:
			_title_overlay.close_title_immediate()
		_set_main_hud_visible(true)
		if am != null and am.has_method("play_bgm"):
			var resume_town := (GameState.town_spawn_mode == "north_return")
			var fade_t := 0.90 if resume_town else 0.40
			am.call("play_bgm", "town", fade_t, resume_town)
	else:
		_title_active = true
		input_locked = true
		_set_main_hud_visible(false)
		if _prompt_panel != null:
			_prompt_panel.visible = false
		if am != null and am.has_method("play_bgm"):
			am.call("play_bgm", "title", 0.65, false)
		if _title_overlay != null:
			_title_overlay.open_title()


func _set_main_hud_visible(vis: bool) -> void:
	if _top_panel != null:
		_top_panel.visible = vis
	if _audio_btn != null:
		_audio_btn.visible = vis


func _on_title_start_requested() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_bgm"):
		am.call("play_bgm", "town", 0.85, false)


func _on_title_dismissed() -> void:
	_title_active = false
	_set_main_hud_visible(true)
	if not _is_any_dialogue_active() and not _exit_triggered and not _is_audio_overlay_open():
		input_locked = false


func _compute_zone_name(px: float) -> String:
	var west_cut := minf(fountain_x - 320.0, (SPAWN_SOUTH_X + fountain_x) * 0.5)
	var plaza_cut := (fountain_x + bakery_x) * 0.5
	var gate_cut := (bakery_x + north_gate_x) * 0.5
	if px < west_cut:
		return "迎宾西街"
	elif px < plaza_cut:
		return "风铃喷泉广场"
	elif px < gate_cut:
		return "米娅面包杂货铺"
	else:
		return "北门石拱"


func _refresh_zone_plaque(force: bool = false) -> void:
	if _zone_title_lbl == null or _player_puppet == null:
		return
	var zname := _compute_zone_name(_player_puppet.position.x)
	if not force and zname == _last_zone_name:
		return
	_last_zone_name = zname
	_zone_title_lbl.text = "晨风镇 · %s" % zname


func _refresh_status_text() -> void:
	if _status_lbl == null:
		return
	if GameState.story_mode:
		match GameState.prologue_stage:
			"p0_s01_morris":
				_status_lbl.text = "目标：与风铃喷泉旁的镇长莫里斯交谈"
			"p0_s01_mia":
				_status_lbl.text = "目标：前往米娅面包杂货铺找米娅领取补给"
			"p0_s02_north_gate":
				_status_lbl.text = "目标：前往北门石拱，与巴隆和莉娜汇合"
			"p0_s03_grassland":
				_status_lbl.text = "目标：穿过北门石拱，前往镇北草原迎战魔物"
			"slice_free_roam", "prologue_cleared":
				_status_lbl.text = "自由漫步（胜场：%d） · 莫里斯/米娅可对话，北门出口可再战" % GameState.battles_won
			_:
				_status_lbl.text = "序章进行中 · 探索晨风镇"
		return
	if GameState.battles_won > 0:
		_status_lbl.text = "北门魔物已击退（胜场：%d） · 穿过北门石拱可再战" % GameState.battles_won
	else:
		_status_lbl.text = "目标：与镇长莫里斯、少女米娅交谈，穿过北门石拱迎战"


func _process(delta: float) -> void:
	_anim_time += delta
	_update_atmosphere(delta)

	if _story_interact_cooldown > 0.0:
		_story_interact_cooldown = maxf(0.0, _story_interact_cooldown - delta)
	if _north_gate_guard_cooldown > 0.0:
		_north_gate_guard_cooldown = maxf(0.0, _north_gate_guard_cooldown - delta)

	var audio_open := _is_audio_overlay_open()
	if _title_overlay != null and _title_overlay.visible:
		_title_overlay.set_input_blocked(audio_open)
	if audio_open != _audio_overlay_was_open:
		_audio_overlay_was_open = audio_open
		if audio_open:
			input_locked = true
			demo_move_dir = Vector2.ZERO
		elif not _title_active and not _is_any_dialogue_active() and not _exit_triggered:
			input_locked = false

	_update_player_movement(delta)
	_update_companion_follow(delta)
	_update_follow_camera(delta)
	_refresh_zone_plaque(false)
	_check_story_north_gate_trigger()
	_check_north_exit_trigger()
	_update_nearby_npc()


func _update_atmosphere(delta: float) -> void:
	if _windmill_blades != null:
		_windmill_blades.rotation = wrapf(_windmill_blades.rotation + WINDMILL_RAD_PER_SEC * delta, 0.0, TAU)
	if _fountain_glow != null:
		var pulse := 0.5 + 0.5 * sin(_anim_time * 2.2)
		_fountain_glow.modulate.a = lerpf(0.28, 0.50, pulse)
		var base_sc := Vector2(1.45, 0.92)
		_fountain_glow.scale = base_sc * lerpf(0.95, 1.07, pulse)
	if _sunbeam_a != null:
		_sunbeam_a.modulate.a = lerpf(0.76, 1.0, 0.5 + 0.5 * sin(_anim_time * 0.85))
	if _sunbeam_b != null:
		_sunbeam_b.modulate.a = lerpf(0.76, 1.0, 0.5 + 0.5 * sin(_anim_time * 0.85 + 1.4))


func _update_player_movement(delta: float) -> void:
	if _player_puppet == null:
		return

	var can_move := (
		not input_locked
		and not _title_active
		and not _exit_triggered
		and not _is_any_dialogue_active()
		and not _is_audio_overlay_open()
		and not _dialogue_starting
	)

	var move_vec := Vector2.ZERO
	var sprint_pressed := false
	if can_move:
		if demo_move_dir.length_squared() > 0.001:
			move_vec = demo_move_dir.limit_length(1.0)
			sprint_pressed = demo_sprint or Input.is_action_pressed("sprint") or Input.is_key_pressed(KEY_SHIFT)
		else:
			var ax_x := Input.get_axis("move_left", "move_right")
			var ax_y := Input.get_axis("move_up", "move_down")
			move_vec = Vector2(ax_x, ax_y)
			if move_vec.length_squared() > 1.0:
				move_vec = move_vec.normalized()
			sprint_pressed = Input.is_action_pressed("sprint") or Input.is_key_pressed(KEY_SHIFT)

	var moving := can_move and move_vec.length_squared() > 0.0025
	var running := moving and sprint_pressed
	_is_moving = moving
	_is_running = running

	if moving:
		var spd_x := RUN_SPEED_X if running else WALK_SPEED_X
		var spd_y := RUN_SPEED_Y if running else WALK_SPEED_Y
		var next_pos := _player_puppet.position + Vector2(move_vec.x * spd_x * delta, move_vec.y * spd_y * delta)
		next_pos.x = clampf(next_pos.x, walk_min_x, walk_max_x)
		next_pos.y = clampf(next_pos.y, walk_y - WALK_BAND_HALF_Y, walk_y + WALK_BAND_HALF_Y)
		_player_puppet.position = next_pos

		if absf(move_vec.x) > 0.05:
			var want_right := move_vec.x > 0.0
			if want_right != _aren_facing_right:
				_aren_facing_right = want_right
				if _player_puppet.has_method("set_facing_right"):
					_player_puppet.call("set_facing_right", _aren_facing_right, false)
			_trail_side_sign = 1.0 if want_right else -1.0

		var interval := 0.23 if running else 0.34
		_footstep_timer -= delta
		if _footstep_timer <= 0.0:
			_footstep_timer = interval
			_footstep_toggle = not _footstep_toggle
			var key := "footstep_stone_1" if _footstep_toggle else "footstep_stone_2"
			_play_town_sfx(key, 0.05, -2.0 if running else -5.0)
	else:
		_footstep_timer = 0.08

	if not _dialogue_starting and _player_puppet.has_method("set_move_state"):
		_player_puppet.call("set_move_state", moving, running)


func _update_companion_follow(delta: float) -> void:
	if not _is_companion_follow_active() or _player_puppet == null:
		return
	var px := _player_puppet.position.x
	var py := _player_puppet.position.y
	var targets: Array[Dictionary] = [
		{
			"node": _baron_puppet,
			"target": Vector2(clampf(px - _trail_side_sign * 88.0, walk_min_x, walk_max_x), clampf(py - 6.0, walk_y - WALK_BAND_HALF_Y, walk_y + WALK_BAND_HALF_Y)),
		},
		{
			"node": _lina_puppet,
			"target": Vector2(clampf(px - _trail_side_sign * 168.0, walk_min_x, walk_max_x), clampf(py + 6.0, walk_y - WALK_BAND_HALF_Y, walk_y + WALK_BAND_HALF_Y)),
		},
	]

	var t_follow := 1.0 - exp(-6.8 * delta)
	for entry: Dictionary in targets:
		var comp := entry["node"] as Node2D
		if comp == null or not comp.visible:
			continue
		var tgt: Vector2 = entry["target"]
		var diff := tgt - comp.position
		var dist := diff.length()
		var comp_moving := dist > 8.0
		if comp_moving:
			comp.position = comp.position.lerp(tgt, t_follow)
			if absf(diff.x) > 3.0 and comp.has_method("set_facing_right"):
				comp.call("set_facing_right", diff.x > 0.0, false)
		elif comp.has_method("set_facing_right") and not _is_any_dialogue_active():
			comp.call("set_facing_right", _aren_facing_right, false)
		if comp.has_method("set_move_state"):
			comp.call("set_move_state", comp_moving, _is_running and dist > 45.0)


func _update_follow_camera(delta: float) -> void:
	if follow_cam == null or _player_puppet == null:
		return
	var half_w := _get_viewport_half_width()
	var target_x := clampf(_player_puppet.position.x, half_w, maxf(half_w, street_width - half_w))
	var t := 1.0 - exp(-CAM_DAMP_SPEED * delta)
	_cam_x = lerpf(_cam_x, target_x, t)
	follow_cam.position = Vector2(_cam_x, street_height * 0.5)


func _is_npc_interactable_now(npc_id: String) -> bool:
	if npc_id == "morris" or npc_id == "mia":
		return true
	if GameState.story_mode and GameState.prologue_stage == "p0_s02_north_gate":
		return npc_id == "baron" or npc_id == "lina"
	return false


func _update_nearby_npc() -> void:
	if _player_puppet == null or _is_any_dialogue_active() or _title_active or _exit_triggered or _is_audio_overlay_open():
		_nearby_npc = {}
		if _prompt_panel != null:
			_prompt_panel.visible = false
		return

	var best_npc: Dictionary = {}
	var best_dist := INTERACT_RANGE_PX
	for rec in _npc_records:
		var nid := str(rec.get("id", ""))
		if not _is_npc_interactable_now(nid):
			continue
		var nnode := rec.get("node") as Node2D
		if nnode == null or not nnode.visible:
			continue
		var hdist := absf(_player_puppet.position.x - nnode.position.x)
		if hdist < best_dist:
			best_dist = hdist
			best_npc = rec

	_nearby_npc = best_npc
	if _prompt_panel != null and _prompt_lbl != null:
		if not best_npc.is_empty():
			_prompt_lbl.text = "[E] 交谈 · %s" % str(best_npc.get("name", ""))
			_prompt_panel.visible = true
		else:
			_prompt_panel.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if _title_active or _is_audio_overlay_open() or _exit_triggered:
		return
	if _is_story_dialogue_active():
		return
	if _dialogue_active:
		if Engine.get_process_frames() == _dialogue_opened_frame:
			return
		var pressed_confirm := event.is_action_pressed("interact")
		if event is InputEventKey:
			var kev := event as InputEventKey
			if kev.pressed and not kev.echo and kev.keycode in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
				pressed_confirm = true
		elif event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				pressed_confirm = true
		if pressed_confirm:
			advance_dialogue()
			get_viewport().set_input_as_handled()
		return

	var trigger_pressed := event.is_action_pressed("interact")
	if not trigger_pressed and event is InputEventKey:
		var kev2 := event as InputEventKey
		if kev2.pressed and not kev2.echo and kev2.keycode in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			trigger_pressed = true
	if trigger_pressed:
		if _story_interact_cooldown > 0.0:
			return
		if not _nearby_npc.is_empty():
			trigger_interact()
			get_viewport().set_input_as_handled()


func trigger_interact() -> void:
	if _exit_triggered or _title_active or _is_audio_overlay_open():
		return
	if _is_story_dialogue_active():
		if _dialogue_runner != null and _dialogue_runner.has_method("advance_or_confirm"):
			_dialogue_runner.call("advance_or_confirm")
		return
	if _dialogue_active:
		advance_dialogue()
		return
	if _nearby_npc.is_empty():
		_update_nearby_npc()
	if not _nearby_npc.is_empty():
		start_dialogue(_nearby_npc)


func start_dialogue_by_id(npc_id: String) -> bool:
	for rec in _npc_records:
		if str(rec.get("id", "")) == npc_id:
			start_dialogue(rec)
			return true
	return false


func start_dialogue(npc_rec: Dictionary) -> void:
	if _exit_triggered or _title_active or _dialogue_starting:
		return
	_dialogue_session_id += 1
	var my_session := _dialogue_session_id

	_active_npc = npc_rec
	_dialogue_idx = 0
	_dialogue_active = true
	_dialogue_starting = true
	_dialogue_opened_frame = Engine.get_process_frames()
	input_locked = true
	demo_move_dir = Vector2.ZERO
	demo_sprint = false

	var nid := str(npc_rec.get("id", ""))
	if nid == "morris":
		GameState.talked_morris = true
	elif nid == "mia":
		GameState.talked_mia = true

	if _prompt_panel != null:
		_prompt_panel.visible = false

	var npc_node := npc_rec.get("node") as Node2D
	if _player_puppet == null or npc_node == null:
		_dialogue_starting = false
		_play_town_sfx("dialogue_pop")
		_show_dialogue_line()
		return

	if _player_puppet.has_method("set_move_state"):
		_player_puppet.call("set_move_state", false, false)

	var dx_signed := _player_puppet.position.x - npc_node.position.x
	var dist_before := absf(dx_signed)
	var side_sign := 1.0 if dx_signed >= 0.0 else -1.0
	if absf(dx_signed) < 2.0:
		side_sign = -1.0 if _aren_facing_right else 1.0

	var cand_x := npc_node.position.x + side_sign * POLITE_TARGET_DIST_PX
	if cand_x < walk_min_x or cand_x > walk_max_x:
		side_sign = -side_sign
		cand_x = clampf(npc_node.position.x + side_sign * POLITE_TARGET_DIST_PX, walk_min_x, walk_max_x)

	# NPC smoothly turns to face Aren, Aren faces NPC
	var npc_faces_right := side_sign > 0.0
	if npc_node.has_method("set_facing_right"):
		npc_node.call("set_facing_right", npc_faces_right, false)
	_aren_facing_right = not npc_faces_right
	if _player_puppet.has_method("set_facing_right"):
		_player_puppet.call("set_facing_right", _aren_facing_right, false)

	var stepped_back := false
	if dist_before < POLITE_MIN_DIST_PX:
		stepped_back = true
		if _step_back_tween != null and _step_back_tween.is_valid():
			_step_back_tween.kill()
		if _player_puppet.has_method("set_move_state"):
			_player_puppet.call("set_move_state", true, false)
		_step_back_tween = create_tween()
		_step_back_tween.tween_property(_player_puppet, "position:x", cand_x, POLITE_STEP_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		await _step_back_tween.finished
		if my_session != _dialogue_session_id or not is_inside_tree() or not _dialogue_active:
			return
		if _player_puppet.has_method("set_move_state"):
			_player_puppet.call("set_move_state", false, false)

	_aren_facing_right = (_player_puppet.position.x < npc_node.position.x)
	if _player_puppet.has_method("set_facing_right"):
		_player_puppet.call("set_facing_right", _aren_facing_right, true)
	if npc_node.has_method("set_facing_right"):
		npc_node.call("set_facing_right", _player_puppet.position.x > npc_node.position.x, true)

	var dist_after := absf(_player_puppet.position.x - npc_node.position.x)
	_last_dialogue_spacing = {
		"npc_id": nid,
		"before_px": snappedf(dist_before, 0.1),
		"after_px": snappedf(dist_after, 0.1),
		"stepped_back": stepped_back,
		"target_px": POLITE_TARGET_DIST_PX,
	}
	print("[DIALOGUE-SPACING-2D] npc=%s before=%.1fpx after=%.1fpx stepped_back=%s" % [nid, dist_before, dist_after, str(stepped_back)])

	_dialogue_starting = false
	_dialogue_opened_frame = Engine.get_process_frames()
	_play_town_sfx("dialogue_pop")
	if GameState.story_mode and _dialogue_runner != null:
		if _dispatch_story_npc_dialogue(npc_rec):
			return
	_show_dialogue_line()


func _show_bubble(speaker_node: Node2D, speaker_id: String, speaker_name: String, speaker_title: String, line_text: String, expr_idx: int, page_idx: int, total_pages: int) -> void:
	if _speech_bubble == null:
		return
	if _speech_bubble.has_method("show_bubble"):
		_speech_bubble.call("show_bubble", speaker_node, speaker_name, speaker_title, speaker_id, expr_idx, line_text, page_idx, total_pages, -1)
	elif _speech_bubble.has_method("show_line"):
		_speech_bubble.call("show_line", speaker_node, follow_cam, speaker_id, speaker_name, speaker_title, line_text, expr_idx, page_idx, total_pages, _player_puppet, -1)


func _show_dialogue_line() -> void:
	if _speech_bubble == null or _active_npc.is_empty():
		return
	var lines: Array = _active_npc.get("lines", [])
	if _dialogue_idx >= lines.size():
		close_dialogue()
		return
	var exprs: Array = _active_npc.get("expressions", [])
	var expr_idx: int = int(exprs[_dialogue_idx]) if _dialogue_idx < exprs.size() else 0
	var npc_node := _active_npc.get("node") as Node2D
	_show_bubble(
		npc_node,
		str(_active_npc.get("id", "morris")),
		str(_active_npc.get("name", "")),
		str(_active_npc.get("title", "")),
		str(lines[_dialogue_idx]),
		expr_idx,
		_dialogue_idx,
		lines.size()
	)


func advance_dialogue() -> void:
	if not _dialogue_active or _dialogue_starting:
		return
	_dialogue_idx += 1
	var lines: Array = _active_npc.get("lines", [])
	if _dialogue_idx >= lines.size():
		close_dialogue()
	else:
		_play_town_sfx("dialogue_pop")
		_show_dialogue_line()


func close_dialogue() -> void:
	_dialogue_session_id += 1
	_dialogue_starting = false
	if _step_back_tween != null and _step_back_tween.is_valid():
		_step_back_tween.kill()
	_dialogue_active = false
	_active_npc = {}
	_story_interact_cooldown = 0.16
	if _speech_bubble != null and _speech_bubble.has_method("hide_bubble"):
		_speech_bubble.call("hide_bubble")
	if not _title_active and not _exit_triggered and not _is_audio_overlay_open() and not _is_story_dialogue_active():
		input_locked = false


# ---------------------------------------------------------------------------
# Prologue Story Mode (P0_S01 Morris -> P0_S01 Mia + CG01 -> P0_S02 North Gate)
# ---------------------------------------------------------------------------
func _init_story_prologue_systems() -> void:
	if not GameState.story_mode:
		return

	if ResourceLoader.exists(EVENT_CG_OVERLAY_PATH):
		var cg_scr := ResourceLoader.load(EVENT_CG_OVERLAY_PATH) as Script
		if cg_scr != null:
			var cg_inst: Variant = cg_scr.new()
			if cg_inst is CanvasLayer:
				_event_cg_overlay = cg_inst as CanvasLayer
				_event_cg_overlay.name = "EventCgOverlay"
				add_child(_event_cg_overlay)
				if _event_cg_overlay.has_signal("cg_hud_toggled"):
					_event_cg_overlay.connect("cg_hud_toggled", Callable(self, "_on_story_cg_hud_toggled"))

	if ResourceLoader.exists(DIALOGUE_RUNNER_PATH):
		var dr_scr := ResourceLoader.load(DIALOGUE_RUNNER_PATH) as Script
		if dr_scr != null:
			var dr_inst: Variant = dr_scr.new()
			if dr_inst is CanvasLayer:
				_dialogue_runner = dr_inst as CanvasLayer
				_dialogue_runner.name = "DialogueRunner"
				add_child(_dialogue_runner)
				if _dialogue_runner.has_method("bind_speech_bubble") and _speech_bubble != null:
					_dialogue_runner.call("bind_speech_bubble", _speech_bubble)
				if _dialogue_runner.has_method("bind_cg_overlay") and _event_cg_overlay != null:
					_dialogue_runner.call("bind_cg_overlay", _event_cg_overlay)
				if _dialogue_runner.has_signal("paused_at_stop_node"):
					_dialogue_runner.connect("paused_at_stop_node", Callable(self, "_on_story_paused_at_stop_node"))
				if _dialogue_runner.has_signal("scene_completed"):
					_dialogue_runner.connect("scene_completed", Callable(self, "_on_story_scene_completed"))
				if _dialogue_runner.has_signal("node_displayed"):
					_dialogue_runner.connect("node_displayed", Callable(self, "_on_story_node_displayed"))
				if _dialogue_runner.has_signal("cg_state_changed"):
					_dialogue_runner.connect("cg_state_changed", Callable(self, "_on_story_cg_state_changed"))

	_rebuild_story_actor_map()


func _rebuild_story_actor_map() -> void:
	_story_actor_map.clear()
	if _player_puppet != null and is_instance_valid(_player_puppet):
		_story_actor_map["aren"] = _player_puppet
	if _morris_puppet != null and is_instance_valid(_morris_puppet):
		_story_actor_map["morris"] = _morris_puppet
	if _mia_puppet != null and is_instance_valid(_mia_puppet):
		_story_actor_map["mia"] = _mia_puppet
	if _baron_puppet != null and is_instance_valid(_baron_puppet) and _baron_puppet.visible:
		_story_actor_map["baron"] = _baron_puppet
	if _lina_puppet != null and is_instance_valid(_lina_puppet) and _lina_puppet.visible:
		_story_actor_map["lina"] = _lina_puppet
	if _dialogue_runner != null and _dialogue_runner.has_method("bind_actors"):
		_dialogue_runner.call("bind_actors", _story_actor_map, follow_cam, _player_puppet)


func _dispatch_story_npc_dialogue(npc_rec: Dictionary) -> bool:
	var nid := str(npc_rec.get("id", ""))
	var stage := GameState.prologue_stage

	if stage == "p0_s01_morris":
		if nid == "morris":
			_dialogue_active = false
			_story_dialogue_busy = true
			_story_beat_active = "p0_s01_morris"
			_rebuild_story_actor_map()
			_dialogue_runner.call("start_scene", "P0_S01", "P0_S01_001", "P0_S01_009")
			return true
		elif nid == "mia":
			_show_quick_npc_reply(npc_rec, "艾伦，莫里斯爷爷正在喷泉旁边等你呢，先去和他报个到再来我这儿拿补给吧！", 1)
			return true

	elif stage == "p0_s01_mia":
		if nid == "mia":
			_dialogue_active = false
			_story_dialogue_busy = true
			_story_beat_active = "p0_s01_mia"
			_rebuild_story_actor_map()
			_dialogue_runner.call("start_scene", "P0_S01", "P0_S01_009", "")
			return true
		elif nid == "morris":
			_show_quick_npc_reply(npc_rec, "米娅就在面包杂货铺柜台前，出发前快去她那儿领好补给吧！", 1)
			return true

	elif stage == "p0_s02_north_gate":
		if nid == "baron" or nid == "lina":
			_dialogue_active = false
			_start_story_p0_s02()
			return true
		elif nid == "morris":
			_show_quick_npc_reply(npc_rec, "巴隆和莉娜已经在北门石拱前等你了，快去和他们汇合吧！", 1)
			return true
		elif nid == "mia":
			_show_quick_npc_reply(npc_rec, "护符扣牢了吧？巴隆大叔和莉娜姐就在北门石拱前，一路小心呀！", 1)
			return true

	elif stage == "p0_s03_grassland":
		if nid == "morris":
			_show_quick_npc_reply(npc_rec, "穿过北门石拱就能迎战魔物，祝你们凯旋！", 1)
			return true
		elif nid == "mia":
			_show_quick_npc_reply(npc_rec, "战斗中随时能按【道具】用治疗草药和魔力以太，加油呀艾伦！", 1)
			return true

	elif stage == "slice_free_roam" or stage == "prologue_cleared":
		# Revisit verbatim 8-line FF9 bubbles for Morris & Mia
		return false

	return false


func _show_quick_npc_reply(npc_rec: Dictionary, text: String, expr_idx: int) -> void:
	var quick_rec := npc_rec.duplicate(true)
	quick_rec["lines"] = [text]
	quick_rec["expressions"] = [expr_idx]
	_active_npc = quick_rec
	_dialogue_idx = 0
	_dialogue_active = true
	_show_dialogue_line()


func _show_quick_player_bubble(speaker_name: String, title_txt: String, text: String, expr_idx: int) -> void:
	if _player_puppet == null:
		return
	var quick_rec := {
		"id": "aren",
		"name": speaker_name,
		"title": title_txt,
		"node": _player_puppet,
		"lines": [text],
		"expressions": [expr_idx],
	}
	_active_npc = quick_rec
	_dialogue_idx = 0
	_dialogue_active = true
	_dialogue_starting = false
	_dialogue_opened_frame = Engine.get_process_frames()
	input_locked = true
	demo_move_dir = Vector2.ZERO
	_play_town_sfx("dialogue_pop")
	_show_dialogue_line()


func _check_story_north_gate_trigger() -> void:
	if not GameState.story_mode or GameState.prologue_stage != "p0_s02_north_gate":
		return
	if _title_active or _exit_triggered or _is_any_dialogue_active() or _is_audio_overlay_open() or _dialogue_starting:
		return
	if _player_puppet == null:
		return
	if _player_puppet.position.x >= north_gate_x - 280.0:
		_start_story_p0_s02()


func _start_story_p0_s02() -> void:
	if _is_any_dialogue_active() or _exit_triggered:
		return
	_sync_companions_initial_state()
	_story_dialogue_busy = true
	_story_beat_active = "p0_s02_north_gate"
	input_locked = true
	demo_move_dir = Vector2.ZERO
	demo_sprint = false
	if _prompt_panel != null:
		_prompt_panel.visible = false
	if _player_puppet != null:
		if _player_puppet.has_method("set_move_state"):
			_player_puppet.call("set_move_state", false, false)
		_aren_facing_right = true
		if _player_puppet.has_method("set_facing_right"):
			_player_puppet.call("set_facing_right", true, false)
	if _baron_puppet != null and _player_puppet != null and _baron_puppet.has_method("set_facing_right"):
		_baron_puppet.call("set_facing_right", _player_puppet.position.x > _baron_puppet.position.x, false)
	if _lina_puppet != null and _player_puppet != null and _lina_puppet.has_method("set_facing_right"):
		_lina_puppet.call("set_facing_right", _player_puppet.position.x > _lina_puppet.position.x, false)

	_rebuild_story_actor_map()
	if _dialogue_runner != null:
		_dialogue_runner.call("start_scene", "P0_S02", "P0_S02_001", "")
	else:
		GameState.active_encounter_id = "p0_s03_grassland"
		GameState.prologue_stage = "p0_s03_grassland"
		_finish_story_dialogue()
		_enter_grassland_battle("p0_s03_grassland")


func _on_story_node_displayed(_scene_id: String, node_data: Dictionary) -> void:
	if _player_puppet == null:
		return
	var sp_id := str(node_data.get("speaker_id", ""))
	if sp_id in ["morris", "mia", "baron", "lina"]:
		var actor := _story_actor_map.get(sp_id, null) as Node2D
		if actor != null and is_instance_valid(actor):
			if actor.has_method("set_facing_right"):
				actor.call("set_facing_right", _player_puppet.position.x > actor.position.x, false)
			if _player_puppet.has_method("set_facing_right"):
				_aren_facing_right = actor.position.x > _player_puppet.position.x
				_player_puppet.call("set_facing_right", _aren_facing_right, false)


func _on_story_cg_state_changed(cg_id: String, active: bool) -> void:
	if active and not cg_id.is_empty():
		GameState.unlock_cg(cg_id)
	var show_hud := (not active) and (not _title_active)
	_set_main_hud_visible(show_hud)


func _on_story_cg_hud_toggled(hidden: bool) -> void:
	var cg_vis := _event_cg_overlay != null and _event_cg_overlay.has_method("is_cg_visible") and bool(_event_cg_overlay.call("is_cg_visible"))
	_set_main_hud_visible((not hidden) and (not _title_active) and (not cg_vis))
	if _prompt_panel != null and hidden:
		_prompt_panel.visible = false


func _on_story_paused_at_stop_node(scene_id: String, stop_node_id: String) -> void:
	if scene_id == "P0_S01" and stop_node_id == "P0_S01_009" and GameState.prologue_stage == "p0_s01_morris":
		GameState.talked_morris = true
		GameState.prologue_stage = "p0_s01_mia"
		_refresh_status_text()
	_finish_story_dialogue()


func _on_story_scene_completed(scene_id: String) -> void:
	if scene_id == "P0_S01" and GameState.prologue_stage == "p0_s01_mia":
		GameState.talked_mia = true
		GameState.add_key_item("防风护符")
		GameState.add_key_item("软白蜜饼")
		GameState.add_key_item("坚果岩盐蜂蜜包")
		GameState.prologue_stage = "p0_s02_north_gate"
		_sync_companions_initial_state()
		_rebuild_story_actor_map()
		_refresh_status_text()
		_finish_story_dialogue()
	elif scene_id == "P0_S02" and GameState.prologue_stage == "p0_s02_north_gate":
		GameState.active_encounter_id = "p0_s03_grassland"
		GameState.prologue_stage = "p0_s03_grassland"
		_refresh_status_text()
		_finish_story_dialogue()
		_enter_grassland_battle("p0_s03_grassland")
	else:
		_finish_story_dialogue()


func _finish_story_dialogue() -> void:
	_story_dialogue_busy = false
	_story_beat_active = ""
	_story_interact_cooldown = 0.18
	if not _title_active and not _exit_triggered:
		_set_main_hud_visible(true)
	if not _title_active and not _exit_triggered and not _is_audio_overlay_open() and not _dialogue_active:
		input_locked = false


func _is_north_gate_unlocked() -> bool:
	if not GameState.story_mode:
		return true
	return GameState.prologue_stage in ["p0_s03_grassland", "slice_free_roam", "prologue_cleared"]


func _check_north_exit_trigger() -> void:
	if _exit_triggered or _title_active or _is_any_dialogue_active() or _is_audio_overlay_open() or _dialogue_starting:
		return
	if _player_puppet == null:
		return
	if _player_puppet.position.x < north_exit_x:
		return

	if GameState.story_mode and not _is_north_gate_unlocked():
		_player_puppet.position.x = north_exit_x - 70.0
		if _north_gate_guard_cooldown <= 0.0:
			_north_gate_guard_cooldown = 1.25
			var msg := "还没向莫里斯爷爷报到呢，先回喷泉广场和镇长聊聊再出发。"
			if GameState.prologue_stage == "p0_s01_mia":
				msg = "出发巡逻前先去米娅面包杂货铺，拿上防风护符和补给吧！"
			elif GameState.prologue_stage == "p0_s02_north_gate":
				msg = "巴隆大叔和莉娜就在北门石拱前等着，先和他们汇合吧！"
			_show_quick_player_bubble("艾伦", "晨风镇巡逻", msg, 6)
		return

	var enc_id := "legacy_slice"
	if GameState.story_mode and GameState.prologue_stage == "p0_s03_grassland":
		enc_id = "p0_s03_grassland"
	_enter_grassland_battle(enc_id)


func _enter_grassland_battle(encounter_id: String) -> void:
	if _exit_triggered:
		return
	_exit_triggered = true
	input_locked = true
	demo_move_dir = Vector2.ZERO
	demo_sprint = false
	if _player_puppet != null and _player_puppet.has_method("set_move_state"):
		_player_puppet.call("set_move_state", false, false)
	GameState.active_encounter_id = encounter_id
	_play_town_sfx("door_open")
	print("[MorningwindPlaza2D] Entering 2D Grassland Battle -> encounter=", encounter_id)
	GameState.transition_to_battle(GameState.BATTLE_SCENE_PATH)


func _is_story_dialogue_active() -> bool:
	if _story_dialogue_busy:
		return true
	if _dialogue_runner != null and _dialogue_runner.has_method("is_active"):
		return bool(_dialogue_runner.call("is_active"))
	return false


func _is_any_dialogue_active() -> bool:
	return _dialogue_active or _is_story_dialogue_active()


func _play_town_sfx(sfx_key: String, pitch_jitter: float = 0.03, volume_db_offset: float = 0.0) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.call("play_sfx", sfx_key, pitch_jitter, volume_db_offset)


# ---------------------------------------------------------------------------
# Public Read-Only Inspection & QA Helpers
# ---------------------------------------------------------------------------
func is_dialogue_active() -> bool:
	return _is_any_dialogue_active()


func is_dialogue_ready() -> bool:
	return (_dialogue_active and not _dialogue_starting) or (_is_story_dialogue_active() and not _dialogue_starting)


func get_dialogue_runner() -> CanvasLayer:
	return _dialogue_runner


func get_event_cg_overlay() -> CanvasLayer:
	return _event_cg_overlay


func get_speech_bubble() -> Control:
	return _speech_bubble


func get_player_position() -> Vector2:
	return _player_puppet.position if _player_puppet != null else Vector2.ZERO


func get_npc_position(npc_id: String) -> Vector2:
	for rec in _npc_records:
		if str(rec.get("id", "")) == npc_id:
			var n := rec.get("node") as Node2D
			if n != null:
				return n.position
	return Vector2.ZERO


func get_npc_horizontal_distance(npc_id: String) -> float:
	if _player_puppet == null:
		return -1.0
	for rec in _npc_records:
		if str(rec.get("id", "")) == npc_id:
			var n := rec.get("node") as Node2D
			if n != null:
				return absf(_player_puppet.position.x - n.position.x)
	return -1.0


func get_last_dialogue_spacing() -> Dictionary:
	return _last_dialogue_spacing.duplicate(true)


func get_layout_coords() -> Dictionary:
	return _layout_coords.duplicate(true)


func set_demo_input(dir: Vector2, sprint: bool = false) -> void:
	demo_move_dir = dir
	demo_sprint = sprint


func get_prologue_debug_state() -> Dictionary:
	var cg_vis := false
	var cg_id := ""
	if _event_cg_overlay != null:
		if _event_cg_overlay.has_method("is_cg_visible"):
			cg_vis = bool(_event_cg_overlay.call("is_cg_visible"))
		if _event_cg_overlay.has_method("get_active_cg_id"):
			cg_id = str(_event_cg_overlay.call("get_active_cg_id"))
	var runner_snap := {}
	if _dialogue_runner != null and _dialogue_runner.has_method("get_debug_snapshot"):
		runner_snap = _dialogue_runner.call("get_debug_snapshot")
	return {
		"scene": "morningwind_plaza_2d",
		"story_mode": GameState.story_mode,
		"prologue_stage": GameState.prologue_stage,
		"active_encounter_id": GameState.active_encounter_id,
		"story_flags": GameState.story_flags.duplicate(true),
		"key_items": Array(GameState.key_items),
		"unlocked_cgs": Array(GameState.unlocked_cgs),
		"north_gate_unlocked": _is_north_gate_unlocked(),
		"baron_visible": _baron_puppet != null and _baron_puppet.visible,
		"lina_visible": _lina_puppet != null and _lina_puppet.visible,
		"dialogue_active": _is_any_dialogue_active(),
		"dialogue_runner": runner_snap,
		"cg_visible": cg_vis,
		"active_cg_id": cg_id,
		"player_pos": [_player_puppet.position.x, _player_puppet.position.y] if _player_puppet != null else [0.0, 0.0],
		"camera_pos": [follow_cam.position.x, follow_cam.position.y] if follow_cam != null else [0.0, 0.0],
		"zone_name": _last_zone_name,
		"last_dialogue_spacing": _last_dialogue_spacing.duplicate(true),
		"layout_coords": _layout_coords.duplicate(true),
	}
