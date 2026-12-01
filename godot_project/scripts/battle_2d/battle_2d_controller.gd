extends Node2D
class_name Battle2DController

## Plan A 2D Side-View Turn-Based Battle Controller (Morningwind Grass Slope)
## Preserves 100% of Round 5/6 battle math, skills, items, shared Limit Gauge,
## Round 5 parchment HUD, SkillBannerOverlay, and P0_S03 story loop using PaperPuppet2D + Battle2DVfx.

signal turn_ready(actor: Dictionary)
signal battle_finished(victory: bool)

const Battle2DVfxScript := preload("res://scripts/battle_2d/battle_2d_vfx.gd")
const PaperPuppet2DScript := preload("res://scripts/visual/paper_puppet_2d.gd")
const SkillBannerOverlayScript := preload("res://scripts/ui/skill_banner_overlay.gd")

const FALLBACK_UI_THEME_PATH := "res://assets/ui_round5/windbell_parchment_theme.tres"
const EVENT_CG_OVERLAY_PATH := "res://scripts/ui/event_cg_overlay.gd"
const DIALOGUE_RUNNER_PATH := "res://scripts/dialogue/dialogue_runner.gd"
const FF9_SPEECH_BUBBLE_PATH := "res://scripts/ui/ff9_speech_bubble.gd"

const BATTLE_BG_PATH := "res://assets/plan_a_2d/battle/battle_grassland_2d.png"
const KIT_DIR := "res://assets/ui_round5/kit/"
const PORTRAITS_TURN_DIR := "res://assets/ui_round5/portraits_turn/"
const PORTRAITS_2D_DIR := "res://assets/portraits/"
const AUDIO_UI_DIR := "res://assets/audio/ui_round5/"

const SPRITE_PATHS := {
	"baron": "res://assets/plan_a_2d/sprites/char_baron.png",
	"aren": "res://assets/plan_a_2d/sprites/char_aren.png",
	"lina": "res://assets/plan_a_2d/sprites/char_lina.png",
	"slime": "res://assets/plan_a_2d/sprites/mon_slime.png",
	"ai_slime": "res://assets/plan_a_2d/sprites/mon_slime.png",
	"wolf": "res://assets/plan_a_2d/sprites/mon_wolf.png",
	"skeleton_warrior": "res://assets/plan_a_2d/sprites/mon_skeleton_warrior.png",
	"skeleton_mage": "res://assets/plan_a_2d/sprites/mon_skeleton_mage.png",
}

const ALLY_FORMATIONS := {
	"baron": {"pos": Vector2(1330.0, 742.0), "height": 298.0},
	"aren": {"pos": Vector2(1455.0, 812.0), "height": 272.0},
	"lina": {"pos": Vector2(1585.0, 876.0), "height": 258.0},
}

const SFX_KEYS := {
	"cursor_move": AUDIO_UI_DIR + "sfx_cursor_move.ogg",
	"confirm": AUDIO_UI_DIR + "sfx_confirm.ogg",
	"cancel": AUDIO_UI_DIR + "sfx_cancel.ogg",
	"invalid": AUDIO_UI_DIR + "sfx_invalid.ogg",
	"skill_scroll": AUDIO_UI_DIR + "sfx_skill_scroll.ogg",
	"limit_burst": AUDIO_UI_DIR + "sfx_limit_burst.ogg",
}

const TURN_PORTRAIT_FILES := {
	"aren": "aren.png",
	"baron": "baron.png",
	"lina": "lina.png",
	"ai_slime": "slime.png",
	"slime": "slime.png",
	"skeleton_warrior": "skeleton_warrior.png",
	"skeleton_mage": "skeleton_mage.png",
	"wolf": "wolf.png",
}

const CAM_HOME_POS := Vector2(960.0, 540.0)
const CAM_HOME_ZOOM := Vector2.ONE

enum MenuState { NONE, MAIN_CMD, SUB_SKILL, SUB_ITEM, SELECT_TARGET }
enum TargetScope { NONE, ENEMY_SINGLE, ALLY_SINGLE }

var battle_cam: Camera2D = null

var allies: Array[Dictionary] = []
var enemies: Array[Dictionary] = []
var turn_queue: Array[Dictionary] = []
var active_unit: Dictionary = {}
var selected_enemy_idx: int = 0
var selected_ally_idx: int = 0
var battle_over: bool = false
var awaiting_player_input: bool = false
var action_busy: bool = false

var _stage_layer: Node2D = null
var _bg_sprite: Sprite2D = null
var _units_layer: Node2D = null
var _vfx_mgr: Battle2DVfx = null
var _fg_grass_layer: _ForegroundGrassSway2D = null

var _opening_sweep_active: bool = false
var _opening_tween: Tween = null
var _victory_ceremony_active: bool = false
var _dissolve_pending_count: int = 0
var _mage_cast_counter: int = 0

# Real-clock Camera2D shake state (never drifts from CAM_HOME_POS)
var _shake_active: bool = false
var _shake_intensity_px: float = 0.0
var _shake_start_usec: int = 0
var _shake_end_usec: int = 0
var _shake_seed: float = 0.0

# Interactive menu state
var _menu_state: MenuState = MenuState.NONE
var _target_scope: TargetScope = TargetScope.NONE
var _pending_action: String = ""
var _pending_item_id: String = ""
var _return_menu_state: MenuState = MenuState.MAIN_CMD
var _main_cmd_idx: int = 0
var _sub_cmd_idx: int = 0
var _result_cmd_idx: int = 0
var _comp_cmd_idx: int = 0
var _last_highlighted_puppet: Node2D = null
var _last_highlighted_btn: Button = null
var _hp_alert_states: Dictionary = {}
var _recent_float_spawns: Array[Dictionary] = []

# Caches & audio
var _tex_cache: Dictionary = {}
var _sfx_streams: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_rr_idx: int = 0
var _sfx_play_counts: Dictionary = {}
var _cursor_pos_initialized: bool = false
var _cursor_target_pos: Vector2 = Vector2.ZERO

# HUD references
var _hud_layer: CanvasLayer = null
var _root_ctrl: Control = null
var _turn_anchor: Control = null
var _turn_ribbon: Control = null
var _turn_order_hbox: HBoxContainer = null
var _turn_slot_zero: Control = null
var _banner_panel: PanelContainer = null
var _banner_label: Label = null
var _banner_tween: Tween = null
var _cmd_panel: PanelContainer = null
var _main_cmd_vbox: VBoxContainer = null
var _main_cmd_buttons: Array[Button] = []
var _sub_cmd_panel: PanelContainer = null
var _sub_cmd_title: Label = null
var _sub_cmd_vbox: VBoxContainer = null
var _sub_cmd_hint: Label = null
var _sub_cmd_buttons: Array[Button] = []
var _atk_btn: Button = null
var _skill_btn: Button = null
var _item_btn: Button = null
var _def_btn: Button = null
var _limit_btn: Button = null
var _menu_cursor: TextureRect = null

var _target_cursor_ctrl: Control = null
var _target_arrow_rect: TextureRect = null
var _target_nameplate: PanelContainer = null
var _target_name_lbl: Label = null
var _target_hp_lbl: Label = null
var _target_hint_lbl: Label = null

var _status_panel: PanelContainer = null
var _party_cards_hbox: HBoxContainer = null
var _party_ui_refs: Dictionary = {}
var _limit_gauge_bar: DelayedGaugeBar.LimitGaugeBar = null
var _float_layer: Control = null

var _result_dimmer: ColorRect = null
var _result_panel: PanelContainer = null
var _result_title: Label = null
var _result_portraits_hbox: HBoxContainer = null
var _result_rewards_vbox: VBoxContainer = null
var _result_body: Label = null
var _result_confirm_btn: Button = null
var _result_retry_btn: Button = null
var _result_buttons: Array[Button] = []

var _comp_dimmer: ColorRect = null
var _comp_panel: PanelContainer = null
var _comp_town_btn: Button = null
var _comp_retry_btn: Button = null
var _comp_buttons: Array[Button] = []

var _skill_banner_overlay = null
var _audio_hint_btn: Button = null
var _opening_hint_panel: PanelContainer = null
var _opening_hint_lbl: Label = null

# P0_S03 story state
var _story_speech_bubble: Control = null
var _story_cg_overlay: CanvasLayer = null
var _story_dialogue_runner: CanvasLayer = null
var _p0_s03_pre_done: bool = false
var _p0_s03_mid_done: bool = false
var _p0_s03_post_started: bool = false
var _p0_s03_ally_actions_done: int = 0
var _p0_s03_enemy_actions_done: int = 0


class _TurnTrackRibbon extends Control:
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if r.size.x < 12.0 or r.size.y < 12.0:
			return
		draw_rect(Rect2(Vector2(2.0, 4.0), r.size), Color(0.10, 0.06, 0.04, 0.34), true)
		draw_rect(r, Color("#2E1D14"), true)
		draw_rect(r.grow(-2.0), Color("#4A3021"), true)
		draw_rect(r.grow(-5.0), Color("#3B2519"), true)
		draw_line(Vector2(6.0, 3.0), Vector2(r.size.x - 6.0, 3.0), Color("#D29E48"), 2.0, true)
		draw_line(Vector2(6.0, r.size.y - 3.0), Vector2(r.size.x - 6.0, r.size.y - 3.0), Color("#A67532"), 2.0, true)
		draw_line(Vector2(8.0, 6.0), Vector2(r.size.x - 8.0, 6.0), Color(0.95, 0.80, 0.48, 0.25), 1.0, true)
		draw_rect(r, Color("#22140D"), false, 2.0)
		for pt in [Vector2(10.0, r.size.y * 0.5), Vector2(r.size.x - 10.0, r.size.y * 0.5)]:
			draw_circle(pt, 4.0, Color("#D7A44E"))
			draw_circle(pt, 2.0, Color("#FFF0BD"))


class _ActiveRowHighlight extends Control:
	var active: bool = false

	func set_active(p_active: bool) -> void:
		if active != p_active:
			active = p_active
			queue_redraw()

	func _draw() -> void:
		if not active or size.x < 4.0 or size.y < 4.0:
			return
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.92, 0.69, 0.24, 0.26), true)
		draw_rect(Rect2(Vector2.ZERO, Vector2(4.0, size.y)), Color("#D69224"), true)
		draw_line(Vector2(4.0, 1.0), Vector2(size.x - 2.0, 1.0), Color(0.92, 0.68, 0.22, 0.55), 1.5, true)
		draw_line(Vector2(4.0, size.y - 1.0), Vector2(size.x - 2.0, size.y - 1.0), Color(0.76, 0.52, 0.16, 0.55), 1.5, true)


class _ForegroundGrassSway2D extends Node2D:
	var _tufts: Array[Dictionary] = []
	var _time: float = 0.0

	func _ready() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 20261120
		for i in range(44):
			var x := lerpf(24.0, 1896.0, float(i) / 43.0) + rng.randf_range(-16.0, 16.0)
			# Keep low-profile silhouette along bottom strip so fighters and HUD read clearly
			var h := rng.randf_range(22.0, 42.0)
			var blades := rng.randi_range(3, 5)
			var col := Color("#2B4F28").lerp(Color("#4A7434"), rng.randf_range(0.0, 1.0))
			col.a = 0.86
			_tufts.append({
				"x": x,
				"y": 1084.0,
				"h": h,
				"blades": blades,
				"phase": rng.randf_range(0.0, TAU),
				"col": col,
				"has_flower": (i % 5 == 2),
				"flower_col": Color("#FFF0A6") if (i % 2 == 0) else Color("#F8FAFC"),
			})

	func _process(delta: float) -> void:
		_time += delta
		queue_redraw()

	func _draw() -> void:
		for t in _tufts:
			var bx: float = float(t["x"])
			var by: float = float(t["y"])
			var bh: float = float(t["h"])
			var cnt: int = int(t["blades"])
			var ph: float = float(t["phase"])
			var col: Color = t["col"]
			var sway := sin(_time * 2.1 + ph) * 7.5 + sin(_time * 4.3 + ph * 0.7) * 2.5
			for b in range(cnt):
				var frac := (float(b) / float(maxi(1, cnt - 1))) - 0.5
				var x0 := bx + frac * 14.0
				var tip_x := x0 + frac * 18.0 + sway
				var tip_y := by - bh * (0.78 + 0.22 * (1.0 - absf(frac)))
				var pts := PackedVector2Array([
					Vector2(x0 - 4.0, by),
					Vector2(x0 + 4.0, by),
					Vector2(tip_x, tip_y),
				])
				draw_colored_polygon(pts, col)
			if bool(t["has_flower"]):
				var f_pos := Vector2(bx + sway * 0.85, by - bh * 0.88)
				draw_circle(f_pos, 3.6, t["flower_col"])


func _get_encounter_id() -> String:
	if not GameState.story_mode:
		return "legacy_slice"
	var cur := str(GameState.active_encounter_id)
	if str(GameState.prologue_stage) == "slice_free_roam" and cur == "legacy_slice":
		return "legacy_slice"
	if cur.is_empty() or cur == "legacy_slice":
		return "p0_s03_grassland"
	return cur


func _get_town_2d_scene_path() -> String:
	var p: Variant = GameState.get("TOWN_2D_SCENE_PATH")
	if p != null and not str(p).is_empty():
		return str(p)
	return "res://scenes/town_2d/morningwind_plaza_2d.tscn"


func _get_battle_2d_scene_path() -> String:
	var p: Variant = GameState.get("BATTLE_2D_SCENE_PATH")
	if p != null and not str(p).is_empty():
		return str(p)
	return "res://scenes/battle_2d/battle_scene_2d.tscn"


func _ready() -> void:
	_init_audio()
	_setup_camera()
	_setup_stage_and_background()
	_spawn_combatants()
	_init_vfx_manager()
	_build_hud()
	_init_story_battle_dialogue_systems()
	_apply_hud_ui_scale()
	_warmup_battle_ui()
	_init_turn_queue()
	_update_all_ui()
	_start_battle_flow()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _setup_camera() -> void:
	battle_cam = get_node_or_null("BattleCamera2D") as Camera2D
	if battle_cam == null:
		battle_cam = Camera2D.new()
		battle_cam.name = "BattleCamera2D"
		add_child(battle_cam)
	battle_cam.position = CAM_HOME_POS
	battle_cam.zoom = CAM_HOME_ZOOM
	battle_cam.offset = Vector2.ZERO
	battle_cam.limit_left = -80
	battle_cam.limit_top = -60
	battle_cam.limit_right = 2000
	battle_cam.limit_bottom = 1140
	battle_cam.make_current()


func _setup_stage_and_background() -> void:
	_stage_layer = get_node_or_null("StageLayer") as Node2D
	if _stage_layer == null:
		_stage_layer = Node2D.new()
		_stage_layer.name = "StageLayer"
		_stage_layer.z_index = -20
		add_child(_stage_layer)

	var backdrop := _stage_layer.get_node_or_null("BackdropFill") as ColorRect
	if backdrop == null:
		backdrop = ColorRect.new()
		backdrop.name = "BackdropFill"
		backdrop.position = Vector2(-120.0, -80.0)
		backdrop.size = Vector2(2160.0, 1240.0)
		backdrop.color = Color("#749E62")
		backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stage_layer.add_child(backdrop)

	_bg_sprite = _stage_layer.get_node_or_null("BackgroundSprite") as Sprite2D
	if _bg_sprite == null:
		_bg_sprite = Sprite2D.new()
		_bg_sprite.name = "BackgroundSprite"
		_stage_layer.add_child(_bg_sprite)

	var bg_tex := _load_tex_safe(BATTLE_BG_PATH)
	if bg_tex != null:
		_bg_sprite.texture = bg_tex
		_bg_sprite.centered = true
		_bg_sprite.position = Vector2(960.0, 540.0)
		var sz := bg_tex.get_size()
		if sz.x > 1.0 and sz.y > 1.0:
			var sc := maxf(1920.0 / sz.x, 1080.0 / sz.y)
			_bg_sprite.scale = Vector2(sc, sc)

	var dust := _stage_layer.get_node_or_null("WindDustParticles") as CPUParticles2D
	if dust == null:
		dust = CPUParticles2D.new()
		dust.name = "WindDustParticles"
		_stage_layer.add_child(dust)
	dust.z_index = 2
	dust.position = Vector2(960.0, 520.0)
	dust.amount = 34
	dust.lifetime = 5.4
	dust.preprocess = 2.0
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(980.0, 440.0)
	dust.direction = Vector2(1.0, 0.14)
	dust.spread = 18.0
	dust.initial_velocity_min = 34.0
	dust.initial_velocity_max = 78.0
	dust.gravity = Vector2(8.0, -4.0)
	dust.scale_amount_min = 2.2
	dust.scale_amount_max = 4.8
	dust.color = Color(1.0, 0.96, 0.78, 0.56)
	dust.emitting = true

	_units_layer = get_node_or_null("UnitsLayer") as Node2D
	if _units_layer == null:
		_units_layer = Node2D.new()
		_units_layer.name = "UnitsLayer"
		add_child(_units_layer)
	_units_layer.y_sort_enabled = true
	_units_layer.z_index = 0

	var existing_fg := get_node_or_null("ForegroundGrassLayer")
	if existing_fg is _ForegroundGrassSway2D:
		_fg_grass_layer = existing_fg as _ForegroundGrassSway2D
	else:
		if existing_fg != null:
			existing_fg.queue_free()
		_fg_grass_layer = _ForegroundGrassSway2D.new()
		_fg_grass_layer.name = "ForegroundGrassLayer"
		_fg_grass_layer.z_index = 20
		add_child(_fg_grass_layer)


func _init_vfx_manager() -> void:
	var existing := get_node_or_null("VfxLayer")
	if existing is Battle2DVfx:
		_vfx_mgr = existing as Battle2DVfx
	else:
		if existing != null:
			existing.queue_free()
		_vfx_mgr = Battle2DVfxScript.new()
		_vfx_mgr.name = "VfxLayer"
		add_child(_vfx_mgr)
	_vfx_mgr.z_index = 12


func _spawn_combatants() -> void:
	for ch in _units_layer.get_children():
		ch.queue_free()
	allies.clear()
	enemies.clear()

	# Allies strictly fixed on RIGHT diagonal column, facing LEFT
	for pm in GameState.party:
		var uid := str(pm["id"])
		var form: Dictionary = ALLY_FORMATIONS.get(uid, {"pos": Vector2(1455.0, 812.0), "height": 270.0})
		var pos2: Vector2 = form["pos"]
		var target_h: float = float(form["height"])
		var tex_path := str(SPRITE_PATHS.get(uid, SPRITE_PATHS["aren"]))

		var puppet := PaperPuppet2DScript.new()
		puppet.name = "Ally_" + uid
		puppet.position = pos2
		_units_layer.add_child(puppet)
		puppet.setup_puppet(uid, tex_path, target_h, true)
		puppet.set_facing_right(false, true)

		allies.append({
			"uid": uid,
			"name": str(pm["name"]),
			"side": "ally",
			"max_hp": int(pm["max_hp"]),
			"hp": int(pm["hp"]),
			"max_mp": int(pm["max_mp"]),
			"mp": int(pm["mp"]),
			"atk": int(pm["atk"]),
			"def": int(pm["def"]),
			"spd": int(pm["spd"]),
			"skill_name": str(pm["skill_name"]),
			"skill_mp": int(pm["skill_mp"]),
			"skill_desc": str(pm.get("skill_desc", "")),
			"defending": false,
			"home_pos": pos2,
			"node": puppet,
			"party_ref": pm,
		})

	# Enemies strictly fixed on LEFT diagonal column, facing RIGHT
	var enc_id := _get_encounter_id()
	var enemy_defs := []
	if enc_id == "p0_s03_grassland":
		enemy_defs = [
			{
				"uid": "slime",
				"name": "逆流史莱姆",
				"tex": SPRITE_PATHS["slime"],
				"pos": Vector2(560.0, 756.0),
				"height": 146.0,
				"max_hp": 105,
				"atk": 22,
				"def": 6,
				"spd": 16,
			},
			{
				"uid": "wolf",
				"name": "狂化灰狼",
				"tex": SPRITE_PATHS["wolf"],
				"pos": Vector2(410.0, 825.0),
				"height": 176.0,
				"max_hp": 128,
				"atk": 26,
				"def": 7,
				"spd": 18,
			},
			{
				"uid": "skeleton_warrior",
				"name": "骸骨战士",
				"tex": SPRITE_PATHS["skeleton_warrior"],
				"pos": Vector2(640.0, 882.0),
				"height": 268.0,
				"max_hp": 155,
				"atk": 29,
				"def": 9,
				"spd": 17,
			},
		]
	else:
		enemy_defs = [
			{
				"uid": "ai_slime",
				"name": "草原史莱姆",
				"tex": SPRITE_PATHS["ai_slime"],
				"pos": Vector2(560.0, 756.0),
				"height": 146.0,
				"max_hp": 105,
				"atk": 22,
				"def": 6,
				"spd": 16,
			},
			{
				"uid": "skeleton_mage",
				"name": "骸骨法师",
				"tex": SPRITE_PATHS["skeleton_mage"],
				"pos": Vector2(410.0, 825.0),
				"height": 262.0,
				"max_hp": 115,
				"atk": 24,
				"def": 6,
				"spd": 14,
			},
			{
				"uid": "skeleton_warrior",
				"name": "骸骨战士",
				"tex": SPRITE_PATHS["skeleton_warrior"],
				"pos": Vector2(640.0, 882.0),
				"height": 268.0,
				"max_hp": 155,
				"atk": 29,
				"def": 9,
				"spd": 17,
			},
		]

	for ed in enemy_defs:
		var euid := str(ed["uid"])
		var epos: Vector2 = ed["pos"]
		var puppet := PaperPuppet2DScript.new()
		puppet.name = "Enemy_" + euid
		puppet.position = epos
		_units_layer.add_child(puppet)
		puppet.setup_puppet(euid, str(ed["tex"]), float(ed["height"]), true)
		puppet.set_facing_right(true, true)

		enemies.append({
			"uid": euid,
			"name": str(ed["name"]),
			"side": "enemy",
			"max_hp": int(ed["max_hp"]),
			"hp": int(ed["max_hp"]),
			"max_mp": 0,
			"mp": 0,
			"atk": int(ed["atk"]),
			"def": int(ed["def"]),
			"spd": int(ed["spd"]),
			"defending": false,
			"dissolved": false,
			"home_pos": epos,
			"node": puppet,
		})


func _has_cmdline_flag(flag: String) -> bool:
	var all_args := PackedStringArray()
	all_args.append_array(OS.get_cmdline_args())
	all_args.append_array(OS.get_cmdline_user_args())
	for a in all_args:
		if a == flag or a.begins_with(flag + "="):
			return true
	return false


func _should_skip_opening_sweep() -> bool:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return true
	if GameState.is_benchmark or GameState.is_verify_edge:
		return true
	if bool(GameState.get("is_slice_2d_e2e")) or bool(GameState.get("is_benchmark_2d")):
		return true
	for f in ["--slice-2d-e2e", "--benchmark-2d", "--benchmark", "--verify-edge", "--skip-opening"]:
		if _has_cmdline_flag(f):
			return true
	return false


func _start_battle_flow() -> void:
	if _should_skip_opening_sweep() or battle_cam == null:
		_begin_first_turn_or_pre_battle_dialogue()
		return
	_run_opening_sequence()


func _run_opening_sequence() -> void:
	_opening_sweep_active = true
	awaiting_player_input = false
	action_busy = true
	_set_combat_hud_panels_visible(false)
	if _opening_hint_panel != null:
		_opening_hint_panel.visible = true

	battle_cam.position = Vector2(825.0, 578.0)
	battle_cam.zoom = Vector2(1.16, 1.16)
	await get_tree().process_frame
	if not is_inside_tree():
		return

	if _opening_tween != null and _opening_tween.is_valid():
		_opening_tween.kill()
	_opening_tween = create_tween().set_parallel(true)
	_opening_tween.tween_property(battle_cam, "position", CAM_HOME_POS, 1.60).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_opening_tween.tween_property(battle_cam, "zoom", CAM_HOME_ZOOM, 1.60).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _opening_tween.finished

	if not is_inside_tree():
		return
	_opening_sweep_active = false
	battle_cam.position = CAM_HOME_POS
	battle_cam.zoom = CAM_HOME_ZOOM
	if _opening_hint_panel != null:
		_opening_hint_panel.visible = false
	if not battle_over and not _victory_ceremony_active:
		_set_combat_hud_panels_visible(true)
		_apply_hud_ui_scale()
	action_busy = false
	_begin_first_turn_or_pre_battle_dialogue()


func skip_opening_sweep() -> void:
	if not _opening_sweep_active:
		return
	_opening_sweep_active = false
	if _opening_tween != null and _opening_tween.is_valid():
		_opening_tween.kill()
	if battle_cam != null:
		battle_cam.position = CAM_HOME_POS
		battle_cam.zoom = CAM_HOME_ZOOM
	if _opening_hint_panel != null:
		_opening_hint_panel.visible = false
	if not battle_over and not _victory_ceremony_active:
		_set_combat_hud_panels_visible(true)
		_apply_hud_ui_scale()
	action_busy = false
	_begin_first_turn_or_pre_battle_dialogue()


func is_opening_playing() -> bool:
	return _opening_sweep_active


func _begin_first_turn_or_pre_battle_dialogue() -> void:
	if _get_encounter_id() == "p0_s03_grassland" and not _p0_s03_pre_done and _story_dialogue_runner != null:
		awaiting_player_input = false
		action_busy = true
		_set_combat_hud_panels_visible(false)
		_story_dialogue_runner.call("start_scene", "P0_S03", "P0_S03_001", "P0_S03_010")
		return
	_advance_to_next_turn()


func _init_audio() -> void:
	for i in range(4):
		var p := AudioStreamPlayer.new()
		p.name = "UISFXPlayer_%d" % i
		p.bus = &"Master"
		add_child(p)
		_sfx_players.append(p)

	for key in SFX_KEYS.keys():
		var path: String = SFX_KEYS[key]
		if ResourceLoader.exists(path):
			var stream := ResourceLoader.load(path) as AudioStream
			if stream != null:
				_sfx_streams[key] = stream

	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		var cur_bgm := str(am.call("get_current_bgm_key")) if am.has_method("get_current_bgm_key") else ""
		if cur_bgm != "battle_normal" and am.has_method("play_bgm"):
			am.call("play_bgm", "battle_normal", 0.65, false)
		if am.has_method("set_ambient_mode"):
			am.call("set_ambient_mode", "field", 0.65)


func _play_sfx(key: String, pitch_jitter: float = 0.03, volume_db_offset: float = 0.0) -> void:
	_sfx_play_counts[key] = int(_sfx_play_counts.get(key, 0)) + 1
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.call("play_sfx", key, pitch_jitter, volume_db_offset)
		return
	var stream := _sfx_streams.get(key, null) as AudioStream
	if stream == null or _sfx_players.is_empty():
		return
	var p := _sfx_players[_sfx_rr_idx % _sfx_players.size()]
	_sfx_rr_idx += 1
	p.stream = stream
	p.play()


func _load_tex_safe(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	if ResourceLoader.exists(path):
		var tex := ResourceLoader.load(path) as Texture2D
		if tex != null:
			_tex_cache[path] = tex
			return tex
	var abs_p := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_p):
		var img := Image.load_from_file(abs_p)
		if img != null and not img.is_empty():
			var itex := ImageTexture.create_from_image(img)
			_tex_cache[path] = itex
			return itex
	return null


func _load_menu_cursor_tex() -> Texture2D:
	if ResourceLoader.exists(KIT_DIR + "cursor_hand.png") or FileAccess.file_exists(ProjectSettings.globalize_path(KIT_DIR + "cursor_hand.png")):
		var t := _load_tex_safe(KIT_DIR + "cursor_hand.png")
		if t != null:
			return t
	return _load_tex_safe(KIT_DIR + "cursor_menu_right.png")


func _resolve_ui_theme() -> Theme:
	if GameState.ui_theme != null:
		return GameState.ui_theme
	if ResourceLoader.exists(FALLBACK_UI_THEME_PATH):
		return ResourceLoader.load(FALLBACK_UI_THEME_PATH) as Theme
	return null


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "BattleHUD"
	_hud_layer.layer = 5
	add_child(_hud_layer)

	_root_ctrl = Control.new()
	_root_ctrl.name = "BattleHUDRoot"
	_root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ui_theme := _resolve_ui_theme()
	if ui_theme != null:
		_root_ctrl.theme = ui_theme
	_hud_layer.add_child(_root_ctrl)
	_root_ctrl.resized.connect(_apply_hud_ui_scale)

	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_signal("ui_scale_changed"):
		if not gs.is_connected("ui_scale_changed", Callable(self, "_on_ui_scale_changed")):
			gs.connect("ui_scale_changed", Callable(self, "_on_ui_scale_changed"))

	# 1. Top-Left: Turn-Order Walnut Ribbon & Circular Portraits
	_turn_anchor = Control.new()
	_turn_anchor.name = "TurnOrderAnchor"
	_turn_anchor.position = Vector2(24.0, 18.0)
	_turn_anchor.custom_minimum_size = Vector2(536.0, 132.0)
	_turn_anchor.size = Vector2(536.0, 132.0)
	_turn_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.add_child(_turn_anchor)

	_turn_ribbon = _TurnTrackRibbon.new()
	_turn_ribbon.name = "TurnOrderWoodRibbon"
	_turn_ribbon.position = Vector2(18.0, 22.0)
	_turn_ribbon.size = Vector2(490.0, 56.0)
	_turn_ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_turn_anchor.add_child(_turn_ribbon)

	_turn_order_hbox = HBoxContainer.new()
	_turn_order_hbox.name = "TurnOrderQueue"
	_turn_order_hbox.position = Vector2.ZERO
	_turn_order_hbox.add_theme_constant_override("separation", 8)
	_turn_order_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_turn_anchor.add_child(_turn_order_hbox)

	# 2. Top-Center: Battle Action / Status Banner
	_banner_panel = PanelContainer.new()
	_banner_panel.name = "SkillBannerPanel"
	_banner_panel.theme_type_variation = &"BannerPanel"
	_banner_panel.anchor_left = 0.5
	_banner_panel.anchor_right = 0.5
	_banner_panel.offset_left = -280.0
	_banner_panel.offset_right = 280.0
	_banner_panel.offset_top = 22.0
	_banner_panel.offset_bottom = 82.0
	_banner_panel.visible = false
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.add_child(_banner_panel)

	_banner_label = Label.new()
	_banner_label.theme_type_variation = &"TitleLabel"
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_label.add_theme_font_size_override("font_size", 24)
	_banner_panel.add_child(_banner_label)

	# 3. Target Selection Overhead Feather Arrow + Nameplate
	_target_cursor_ctrl = Control.new()
	_target_cursor_ctrl.name = "TargetOverheadCursor"
	_target_cursor_ctrl.visible = false
	_target_cursor_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.add_child(_target_cursor_ctrl)

	_target_arrow_rect = TextureRect.new()
	_target_arrow_rect.name = "TargetDownFeather"
	_target_arrow_rect.texture = _load_tex_safe(KIT_DIR + "cursor_target_down.png")
	_target_arrow_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_target_arrow_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_target_arrow_rect.size = Vector2(34.0, 88.0)
	_target_arrow_rect.position = Vector2(-17.0, -94.0)
	_target_arrow_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_target_cursor_ctrl.add_child(_target_arrow_rect)

	_target_nameplate = PanelContainer.new()
	_target_nameplate.name = "TargetNameplate"
	_target_nameplate.theme_type_variation = &"ParchmentCompact"
	_target_nameplate.custom_minimum_size = Vector2(246.0, 0.0)
	_target_nameplate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_target_cursor_ctrl.add_child(_target_nameplate)

	var np_margin := MarginContainer.new()
	np_margin.add_theme_constant_override("margin_left", 8)
	np_margin.add_theme_constant_override("margin_right", 8)
	np_margin.add_theme_constant_override("margin_top", 2)
	np_margin.add_theme_constant_override("margin_bottom", 2)
	np_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_target_nameplate.add_child(np_margin)

	var np_vbox := VBoxContainer.new()
	np_vbox.add_theme_constant_override("separation", 2)
	np_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	np_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	np_margin.add_child(np_vbox)

	var np_top := HBoxContainer.new()
	np_top.add_theme_constant_override("separation", 10)
	np_top.alignment = BoxContainer.ALIGNMENT_CENTER
	np_vbox.add_child(np_top)

	_target_name_lbl = Label.new()
	_target_name_lbl.theme_type_variation = &"TitleLabel"
	_target_name_lbl.add_theme_font_size_override("font_size", 19)
	np_top.add_child(_target_name_lbl)

	_target_hp_lbl = Label.new()
	_target_hp_lbl.theme_type_variation = &"NumericLabel"
	_target_hp_lbl.add_theme_font_size_override("font_size", 16)
	_target_hp_lbl.add_theme_color_override("font_color", Color("#7A3E0A"))
	np_top.add_child(_target_hp_lbl)

	_target_hint_lbl = Label.new()
	_target_hint_lbl.theme_type_variation = &"HintLabel"
	_target_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_hint_lbl.add_theme_font_size_override("font_size", 13)
	_target_hint_lbl.text = "← / → 切换  ·  Enter/点击 确认  ·  Esc 返回"
	np_vbox.add_child(_target_hint_lbl)

	# 4. Floating Damage / Heal Numbers Layer
	_float_layer = Control.new()
	_float_layer.name = "FloatingNumbersLayer"
	_float_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_float_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.add_child(_float_layer)

	# 5. Bottom-Left: Main 5-Command ParchmentWindow (kept clear left of Wolf at x=410)
	_cmd_panel = PanelContainer.new()
	_cmd_panel.name = "CommandWindowPanel"
	_cmd_panel.theme_type_variation = &"ParchmentWindow"
	_root_ctrl.add_child(_cmd_panel)

	_main_cmd_vbox = VBoxContainer.new()
	_main_cmd_vbox.add_theme_constant_override("separation", 5)
	_main_cmd_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_cmd_panel.add_child(_main_cmd_vbox)

	_atk_btn = _make_cmd_button("攻击", "icon_attack.png", &"CommandButton", 0)
	_atk_btn.pressed.connect(_on_cmd_attack)
	_main_cmd_vbox.add_child(_atk_btn)

	_skill_btn = _make_cmd_button("技能", "icon_skill.png", &"CommandButton", 1)
	_skill_btn.pressed.connect(_on_cmd_skills)
	_main_cmd_vbox.add_child(_skill_btn)

	_item_btn = _make_cmd_button("道具", "icon_item.png", &"CommandButton", 2)
	_item_btn.pressed.connect(_on_cmd_items)
	_main_cmd_vbox.add_child(_item_btn)

	_def_btn = _make_cmd_button("防御", "icon_defend.png", &"CommandButton", 3)
	_def_btn.pressed.connect(_on_cmd_defend)
	_main_cmd_vbox.add_child(_def_btn)

	_limit_btn = _make_cmd_button("极限", "icon_limit.png", &"CommandButton", 4)
	_limit_btn.pressed.connect(_on_cmd_limit_break)
	_main_cmd_vbox.add_child(_limit_btn)

	_main_cmd_buttons = [_atk_btn, _skill_btn, _item_btn, _def_btn, _limit_btn]

	# Side Submenu (Skill / Item)
	_sub_cmd_panel = PanelContainer.new()
	_sub_cmd_panel.name = "SubCommandPanel"
	_sub_cmd_panel.theme_type_variation = &"ParchmentWindow"
	_sub_cmd_panel.visible = false
	_root_ctrl.add_child(_sub_cmd_panel)

	var sub_wrap := VBoxContainer.new()
	sub_wrap.add_theme_constant_override("separation", 8)
	_sub_cmd_panel.add_child(sub_wrap)

	_sub_cmd_title = Label.new()
	_sub_cmd_title.theme_type_variation = &"TitleLabel"
	_sub_cmd_title.add_theme_font_size_override("font_size", 19)
	sub_wrap.add_child(_sub_cmd_title)

	sub_wrap.add_child(HSeparator.new())

	_sub_cmd_vbox = VBoxContainer.new()
	_sub_cmd_vbox.add_theme_constant_override("separation", 6)
	sub_wrap.add_child(_sub_cmd_vbox)

	_sub_cmd_hint = Label.new()
	_sub_cmd_hint.theme_type_variation = &"HintLabel"
	_sub_cmd_hint.custom_minimum_size = Vector2(316.0, 0.0)
	_sub_cmd_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_cmd_hint.add_theme_font_size_override("font_size", 15)
	sub_wrap.add_child(_sub_cmd_hint)

	# 6. Bottom-Right: Compact Horizontal 3-Hero Status Dock + Shared Shimmer Limit Bar
	# Sized so top edge stays strictly below Lina's feet (y=876) & Skeleton's feet (y=882)
	_status_panel = PanelContainer.new()
	_status_panel.name = "PartyStatusPanel"
	_status_panel.theme_type_variation = &"ParchmentCompact"
	_root_ctrl.add_child(_status_panel)

	var st_vbox := VBoxContainer.new()
	st_vbox.add_theme_constant_override("separation", 4)
	_status_panel.add_child(st_vbox)

	var lim_top_spacer := Control.new()
	lim_top_spacer.custom_minimum_size = Vector2(0.0, 4.0)
	lim_top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st_vbox.add_child(lim_top_spacer)

	var lim_hbox := HBoxContainer.new()
	lim_hbox.add_theme_constant_override("separation", 10)
	lim_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	st_vbox.add_child(lim_hbox)

	var lim_title := Label.new()
	lim_title.text = "极限槽"
	lim_title.theme_type_variation = &"TitleLabel"
	lim_title.add_theme_font_size_override("font_size", 18)
	lim_title.custom_minimum_size = Vector2(62.0, 0.0)
	lim_hbox.add_child(lim_title)

	_limit_gauge_bar = DelayedGaugeBar.LimitGaugeBar.new()
	_limit_gauge_bar.name = "SharedLimitGauge"
	_limit_gauge_bar.custom_minimum_size = Vector2(660.0, 50.0)
	_limit_gauge_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if ui_theme != null:
		_limit_gauge_bar.set_fonts(
			ui_theme.get_font("font", &"NumericLabel"),
			ui_theme.get_font("font", &"TitleLabel")
		)
	_limit_gauge_bar.set_limit_immediate(GameState.limit_gauge)
	lim_hbox.add_child(_limit_gauge_bar)

	st_vbox.add_child(HSeparator.new())

	_party_cards_hbox = HBoxContainer.new()
	_party_cards_hbox.add_theme_constant_override("separation", 8)
	_party_cards_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st_vbox.add_child(_party_cards_hbox)

	_party_ui_refs.clear()
	for ally in allies:
		var uid := str(ally["uid"])
		var card_wrap := Control.new()
		card_wrap.name = "PartyCard_" + uid
		card_wrap.custom_minimum_size = Vector2(248.0, 66.0)
		card_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_party_cards_hbox.add_child(card_wrap)

		var row_hl := _ActiveRowHighlight.new()
		row_hl.set_anchors_preset(Control.PRESET_FULL_RECT)
		row_hl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_wrap.add_child(row_hl)

		var row_pad := MarginContainer.new()
		row_pad.set_anchors_preset(Control.PRESET_FULL_RECT)
		row_pad.add_theme_constant_override("margin_left", 6)
		row_pad.add_theme_constant_override("margin_right", 6)
		row_pad.add_theme_constant_override("margin_top", 3)
		row_pad.add_theme_constant_override("margin_bottom", 3)
		card_wrap.add_child(row_pad)

		var card_row := HBoxContainer.new()
		card_row.add_theme_constant_override("separation", 7)
		card_row.alignment = BoxContainer.ALIGNMENT_CENTER
		row_pad.add_child(card_row)

		var port_frame := PanelContainer.new()
		port_frame.theme_type_variation = &"PortraitFramePanel"
		port_frame.custom_minimum_size = Vector2(48.0, 48.0)
		port_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		card_row.add_child(port_frame)

		var port_tex := TextureRect.new()
		port_tex.custom_minimum_size = Vector2(40.0, 40.0)
		port_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		port_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		port_tex.texture = _load_tex_safe(PORTRAITS_2D_DIR + uid + "_0.png")
		port_frame.add_child(port_tex)

		var bars_v := VBoxContainer.new()
		bars_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bars_v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bars_v.add_theme_constant_override("separation", 2)
		card_row.add_child(bars_v)

		var top_line := HBoxContainer.new()
		bars_v.add_child(top_line)

		var name_lbl := Label.new()
		name_lbl.text = str(ally["name"])
		name_lbl.theme_type_variation = &"TitleLabel"
		name_lbl.add_theme_font_size_override("font_size", 18)
		top_line.add_child(name_lbl)

		var hp_lbl := Label.new()
		hp_lbl.theme_type_variation = &"NumericLabel"
		hp_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		hp_lbl.add_theme_font_size_override("font_size", 15)
		top_line.add_child(hp_lbl)

		var hp_bar := DelayedGaugeBar.new()
		hp_bar.custom_minimum_size = Vector2(160.0, 17.0)
		hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hp_bar.setup(DelayedGaugeBar.Mode.HP, float(ally["max_hp"]), float(ally["hp"]))
		bars_v.add_child(hp_bar)

		var mp_line := HBoxContainer.new()
		mp_line.add_theme_constant_override("separation", 6)
		bars_v.add_child(mp_line)

		var mp_lbl := Label.new()
		mp_lbl.theme_type_variation = &"NumericLabel"
		mp_lbl.add_theme_font_size_override("font_size", 13)
		mp_lbl.add_theme_color_override("font_color", Color("#264B77"))
		mp_line.add_child(mp_lbl)

		var mp_bar := DelayedGaugeBar.new()
		mp_bar.custom_minimum_size = Vector2(88.0, 14.0)
		mp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mp_bar.setup(DelayedGaugeBar.Mode.MP, float(ally["max_mp"]), float(ally["mp"]))
		mp_line.add_child(mp_bar)

		_party_ui_refs[uid] = {
			"card_wrap": card_wrap,
			"row_hl": row_hl,
			"port_frame": port_frame,
			"port_tex": port_tex,
			"name_lbl": name_lbl,
			"hp_bar": hp_bar,
			"hp_lbl": hp_lbl,
			"mp_bar": mp_bar,
			"mp_lbl": mp_lbl,
		}

	# 6b. Skill Scroll & Limit Break Cut-in Overlay
	_skill_banner_overlay = SkillBannerOverlayScript.new()
	_skill_banner_overlay.name = "SkillBannerOverlay"
	_skill_banner_overlay.set_sfx_callback(Callable(self, "_play_sfx"))
	_root_ctrl.add_child(_skill_banner_overlay)

	# 7. Battle Victory / Defeat Settlement Modal
	_result_dimmer = ColorRect.new()
	_result_dimmer.name = "SettlementDimmer"
	_result_dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result_dimmer.color = Color(0.06, 0.04, 0.03, 0.56)
	_result_dimmer.visible = false
	_result_dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	_root_ctrl.add_child(_result_dimmer)

	_result_panel = PanelContainer.new()
	_result_panel.name = "SettlementPanel"
	_result_panel.theme_type_variation = &"SettlementPanel"
	_result_panel.size = Vector2(670.0, 460.0)
	_result_panel.visible = false
	_root_ctrl.add_child(_result_panel)

	var res_v := VBoxContainer.new()
	res_v.add_theme_constant_override("separation", 12)
	res_v.alignment = BoxContainer.ALIGNMENT_CENTER
	_result_panel.add_child(res_v)

	_result_title = Label.new()
	_result_title.theme_type_variation = &"TitleLabel"
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_title.add_theme_font_size_override("font_size", 32)
	res_v.add_child(_result_title)

	res_v.add_child(HSeparator.new())

	_result_portraits_hbox = HBoxContainer.new()
	_result_portraits_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_result_portraits_hbox.add_theme_constant_override("separation", 24)
	res_v.add_child(_result_portraits_hbox)

	_result_rewards_vbox = VBoxContainer.new()
	_result_rewards_vbox.add_theme_constant_override("separation", 8)
	res_v.add_child(_result_rewards_vbox)

	_result_body = Label.new()
	_result_body.custom_minimum_size = Vector2(590.0, 0.0)
	_result_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_body.add_theme_font_size_override("font_size", 19)
	res_v.add_child(_result_body)

	var res_btns := HBoxContainer.new()
	res_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	res_btns.add_theme_constant_override("separation", 26)
	res_v.add_child(res_btns)

	_result_retry_btn = Button.new()
	_result_retry_btn.text = "重新挑战"
	_result_retry_btn.theme_type_variation = &"CommandButton"
	_result_retry_btn.focus_mode = Control.FOCUS_NONE
	_result_retry_btn.custom_minimum_size = Vector2(180.0, 48.0)
	_result_retry_btn.visible = false
	_result_retry_btn.pressed.connect(func():
		_play_sfx("confirm")
		_on_retry_battle()
	)
	_result_retry_btn.mouse_entered.connect(func():
		if _result_panel.visible and _result_retry_btn.visible:
			_set_result_cursor_idx(0)
	)
	res_btns.add_child(_result_retry_btn)

	_result_confirm_btn = Button.new()
	_result_confirm_btn.text = "确认继续 [Enter]"
	_result_confirm_btn.theme_type_variation = &"LimitReadyButton"
	_result_confirm_btn.focus_mode = Control.FOCUS_NONE
	_result_confirm_btn.custom_minimum_size = Vector2(220.0, 48.0)
	_result_confirm_btn.pressed.connect(func():
		_play_sfx("confirm")
		confirm_return_to_town()
	)
	_result_confirm_btn.mouse_entered.connect(func():
		if _result_panel.visible:
			var idx := _result_buttons.find(_result_confirm_btn)
			if idx >= 0:
				_set_result_cursor_idx(idx)
	)
	res_btns.add_child(_result_confirm_btn)

	# 7b. Plan A Slice Completion Modal (shown after P0_S03_019..END_SCENE)
	_build_plan_a_completion_modal()

	# 8. Floating Menu Cursor
	_menu_cursor = TextureRect.new()
	_menu_cursor.name = "FeatherMenuCursor"
	_menu_cursor.texture = _load_menu_cursor_tex()
	_menu_cursor.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_menu_cursor.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_menu_cursor.size = Vector2(84.0, 29.0)
	_menu_cursor.visible = false
	_menu_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.add_child(_menu_cursor)

	# 9. Top-Right Audio Settings / Credits Hint Button
	_audio_hint_btn = Button.new()
	_audio_hint_btn.name = "BattleAudioHintBtn"
	_audio_hint_btn.theme_type_variation = &"SubCommandButton"
	_audio_hint_btn.focus_mode = Control.FOCUS_NONE
	_audio_hint_btn.text = "♪ [M] 音量/署名"
	_audio_hint_btn.add_theme_font_size_override("font_size", 15)
	_audio_hint_btn.pressed.connect(_toggle_audio_settings_overlay)
	_root_ctrl.add_child(_audio_hint_btn)

	# 10. Opening Camera Sweep Skip Prompt
	_opening_hint_panel = PanelContainer.new()
	_opening_hint_panel.name = "OpeningSweepHintPanel"
	_opening_hint_panel.theme_type_variation = &"ParchmentCompact"
	_opening_hint_panel.visible = false
	_opening_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.add_child(_opening_hint_panel)

	_opening_hint_lbl = Label.new()
	_opening_hint_lbl.theme_type_variation = &"HintLabel"
	_opening_hint_lbl.text = "开场运镜中  ·  按任意键 / 点击跳过"
	_opening_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_opening_hint_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_opening_hint_lbl.add_theme_font_size_override("font_size", 16)
	_opening_hint_lbl.add_theme_color_override("font_color", Color("#5E3415"))
	_opening_hint_panel.add_child(_opening_hint_lbl)

	_apply_hud_ui_scale()


func _build_plan_a_completion_modal() -> void:
	_comp_dimmer = ColorRect.new()
	_comp_dimmer.name = "PlanACompletionDimmer"
	_comp_dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_comp_dimmer.color = Color(0.06, 0.04, 0.03, 0.64)
	_comp_dimmer.visible = false
	_comp_dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	_root_ctrl.add_child(_comp_dimmer)

	_comp_panel = PanelContainer.new()
	_comp_panel.name = "PlanACompletionPanel"
	_comp_panel.theme_type_variation = &"SettlementPanel"
	_comp_panel.size = Vector2(680.0, 420.0)
	_comp_panel.visible = false
	_root_ctrl.add_child(_comp_panel)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 14)
	cv.alignment = BoxContainer.ALIGNMENT_CENTER
	_comp_panel.add_child(cv)

	var badge := Label.new()
	badge.text = "MORNINGWIND 2D VERTICAL SLICE"
	badge.theme_type_variation = &"NumericLabel"
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override("font_size", 14)
	badge.add_theme_color_override("font_color", Color("#8A4B16"))
	cv.add_child(badge)

	var title := Label.new()
	title.text = "★  方案 A 样板试玩完成  ★"
	title.theme_type_variation = &"TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color("#6B3105"))
	cv.add_child(title)

	cv.add_child(HSeparator.new())

	var body := Label.new()
	body.custom_minimum_size = Vector2(580.0, 0.0)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 19)
	body.add_theme_color_override("font_color", Color("#2A1E1B"))
	body.text = "已完整体验晨风镇横版手绘街景探索、米娅与镇长莫里斯对话剧情、北门小队汇合，以及镇外草坡 2D 回合制战斗与【晨风合击】！\n接下来你可以返回晨风镇自由漫步，或再战一场体验战斗演出。"
	cv.add_child(body)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 24)
	cv.add_child(btns)

	_comp_town_btn = Button.new()
	_comp_town_btn.name = "PlanACompReturnTownBtn"
	_comp_town_btn.text = "返回晨风镇自由漫步 [Enter]"
	_comp_town_btn.theme_type_variation = &"LimitReadyButton"
	_comp_town_btn.focus_mode = Control.FOCUS_NONE
	_comp_town_btn.custom_minimum_size = Vector2(276.0, 50.0)
	_comp_town_btn.pressed.connect(func():
		_play_sfx("confirm")
		_return_to_town_free_roam()
	)
	_comp_town_btn.mouse_entered.connect(func():
		if _comp_panel.visible:
			_set_comp_cursor_idx(0)
	)
	btns.add_child(_comp_town_btn)

	_comp_retry_btn = Button.new()
	_comp_retry_btn.name = "PlanACompRetryBtn"
	_comp_retry_btn.text = "再战一场"
	_comp_retry_btn.theme_type_variation = &"CommandButton"
	_comp_retry_btn.focus_mode = Control.FOCUS_NONE
	_comp_retry_btn.custom_minimum_size = Vector2(180.0, 50.0)
	_comp_retry_btn.pressed.connect(func():
		_play_sfx("confirm")
		_on_retry_battle()
	)
	_comp_retry_btn.mouse_entered.connect(func():
		if _comp_panel.visible:
			_set_comp_cursor_idx(1)
	)
	btns.add_child(_comp_retry_btn)

	_comp_buttons = [_comp_town_btn, _comp_retry_btn]


func _show_plan_a_completion_modal() -> void:
	_victory_ceremony_active = false
	battle_over = true
	awaiting_player_input = false
	_exit_interactive_menus()
	_set_combat_hud_panels_visible(false)
	_hide_banner()
	if _result_dimmer != null:
		_result_dimmer.visible = false
	if _result_panel != null:
		_result_panel.visible = false
	if _skill_banner_overlay != null and is_instance_valid(_skill_banner_overlay):
		_skill_banner_overlay.hide_banner()

	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_bgm"):
		am.call("play_bgm", "victory", 0.45, false)

	var sc := _get_ui_scale()
	var vp_sz := _get_viewport_size_safe()
	_comp_panel.anchor_left = 0.0
	_comp_panel.anchor_right = 0.0
	_comp_panel.anchor_top = 0.0
	_comp_panel.anchor_bottom = 0.0
	var cmin := _comp_panel.get_combined_minimum_size()
	var csz := Vector2(clampf(maxf(680.0, cmin.x), 680.0, 740.0), clampf(maxf(380.0, cmin.y), 380.0, 460.0))
	_comp_panel.size = csz
	_comp_panel.position = (vp_sz - csz) * 0.5
	_comp_panel.pivot_offset = csz * 0.5
	_comp_cmd_idx = 0
	_cursor_pos_initialized = false

	_comp_dimmer.visible = true
	_comp_panel.visible = true
	_comp_panel.scale = Vector2(0.90, 0.90) * sc
	_comp_panel.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_comp_panel, "scale", Vector2.ONE * sc, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_comp_panel, "modulate:a", 1.0, 0.18)


func _set_comp_cursor_idx(idx: int) -> void:
	if _comp_buttons.is_empty():
		return
	var clamped := clampi(idx, 0, _comp_buttons.size() - 1)
	if _comp_cmd_idx != clamped:
		_comp_cmd_idx = clamped
		_play_sfx("cursor_move")


func _return_to_town_free_roam() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		if am.has_method("play_bgm"):
			am.call("play_bgm", "town", 0.85, true)
		if am.has_method("set_ambient_mode"):
			am.call("set_ambient_mode", "town", 0.85)
	GameState.prologue_stage = "slice_free_roam"
	GameState.town_spawn_mode = "north_return"
	GameState.active_encounter_id = "legacy_slice"
	GameState.restore_party_for_retry()
	GameState.transition_to_scene(_get_town_2d_scene_path())


func _warmup_battle_ui() -> void:
	if _root_ctrl == null:
		return
	var warm_ui := Control.new()
	warm_ui.name = "Battle2DUIWarmupHost"
	warm_ui.modulate.a = 0.004
	warm_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.add_child(warm_ui)

	for fsz in [[36, 9], [40, 9], [42, 9], [59, 11]]:
		var wl := Label.new()
		wl.theme_type_variation = &"PopupNumberLabel"
		wl.text = "暴击 -0123456789+! MISS HP MP 铁卫防御"
		wl.add_theme_font_size_override("font_size", int(fsz[0]))
		wl.add_theme_constant_override("outline_size", int(fsz[1]))
		wl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		warm_ui.add_child(wl)

	get_tree().create_timer(0.30, true, false, true).timeout.connect(func():
		if is_instance_valid(warm_ui):
			warm_ui.queue_free()
	)

	if _skill_banner_overlay != null and is_instance_valid(_skill_banner_overlay):
		for elem_k in ["wind", "fire", "ice", "lightning", "light"]:
			_skill_banner_overlay._load_tex("res://assets/ui_round5/skill_banners/sprites/elem_strip_%s.png" % elem_k)
			_skill_banner_overlay._load_tex("res://assets/ui_round5/skill_banners/sprites/elem_badge_%s.png" % elem_k)
		for cal_k in ["skill_liefengzhan.png", "skill_tieweizhenji.png", "skill_xinghuiyuliao.png", "skill_chenfengheji.png"]:
			_skill_banner_overlay._load_tex("res://assets/ui_round5/skill_banners/calligraphy/" + cal_k)
		_co_warmup_skill_banner()


func _co_warmup_skill_banner() -> void:
	if _skill_banner_overlay == null or not is_instance_valid(_skill_banner_overlay):
		return
	_skill_banner_overlay.modulate.a = 0.002
	_skill_banner_overlay.preview_banner("烈风斩", "wind", false, 0.5)
	await get_tree().process_frame
	if not is_instance_valid(_skill_banner_overlay):
		return
	_skill_banner_overlay.preview_banner("晨风合击", "wind", true, 0.5)
	await get_tree().process_frame
	if not is_instance_valid(_skill_banner_overlay):
		return
	_skill_banner_overlay.hide_banner()
	_skill_banner_overlay.modulate.a = 1.0


func _get_ui_scale() -> float:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.get("ui_scale") != null:
		return clampf(float(gs.get("ui_scale")), 0.8, 1.8)
	return 1.25


func _get_viewport_size_safe() -> Vector2:
	if _root_ctrl != null and _root_ctrl.size.x >= 100.0 and _root_ctrl.size.y >= 100.0:
		return _root_ctrl.size
	var vp := get_viewport()
	if vp != null:
		var r := vp.get_visible_rect().size
		if r.x >= 100.0 and r.y >= 100.0:
			return r
	return Vector2(1920.0, 1080.0)


func _on_ui_scale_changed(_new_scale: float) -> void:
	_apply_hud_ui_scale()


func _apply_hud_ui_scale() -> void:
	if _root_ctrl == null:
		return
	var sc := _get_ui_scale()
	var vp_size := _get_viewport_size_safe()

	if _turn_anchor != null:
		_turn_anchor.position = Vector2(24.0, 18.0)
		_turn_anchor.pivot_offset = Vector2.ZERO
		_turn_anchor.scale = Vector2(sc, sc)

	if _audio_hint_btn != null:
		var bw := 166.0
		var bh := 36.0
		_audio_hint_btn.size = Vector2(bw, bh)
		_audio_hint_btn.position = Vector2(vp_size.x - 24.0 - bw, 18.0)
		_audio_hint_btn.pivot_offset = Vector2(bw, 0.0)
		_audio_hint_btn.scale = Vector2(sc, sc)

	# Left CommandWindowPanel stays cleanly to the left of Wolf (x=410)
	var cmd_left := roundf(28.0 * sc)
	var cmd_w := 204.0
	var cmd_h := 310.0
	var bottom_pad := 18.0
	if _cmd_panel != null:
		_cmd_panel.anchor_left = 0.0
		_cmd_panel.anchor_right = 0.0
		_cmd_panel.anchor_top = 0.0
		_cmd_panel.anchor_bottom = 0.0
		_cmd_panel.size = Vector2(cmd_w, cmd_h)
		_cmd_panel.position = Vector2(cmd_left, vp_size.y - bottom_pad - cmd_h)
		_cmd_panel.pivot_offset = Vector2(0.0, cmd_h)
		_cmd_panel.scale = Vector2(sc, sc)

	_position_sub_cmd_panel(sc, vp_size)

	# Bottom-right horizontal 3-card dock stays below Lina's feet (y=876) & Skeleton's feet (y=882)
	var dock_sc := minf(sc, 1.02)
	var st_w := 816.0
	if _status_panel != null:
		_status_panel.anchor_left = 0.0
		_status_panel.anchor_right = 0.0
		_status_panel.anchor_top = 0.0
		_status_panel.anchor_bottom = 0.0
		var st_min := _status_panel.get_combined_minimum_size()
		var st_h := maxf(178.0, st_min.y + 4.0)
		_status_panel.size = Vector2(st_w, st_h)
		_status_panel.position = Vector2(vp_size.x - 22.0 - st_w, vp_size.y - 12.0 - st_h)
		_status_panel.pivot_offset = Vector2(st_w, st_h)
		_status_panel.scale = Vector2(dock_sc, dock_sc)

	if _result_panel != null:
		_result_panel.anchor_left = 0.0
		_result_panel.anchor_right = 0.0
		_result_panel.anchor_top = 0.0
		_result_panel.anchor_bottom = 0.0
		var rmin := _result_panel.get_combined_minimum_size()
		var rsz := Vector2(clampf(maxf(670.0, rmin.x), 670.0, 740.0), clampf(rmin.y, 440.0, 500.0))
		_result_panel.size = rsz
		_result_panel.position = Vector2(roundf((vp_size.x - rsz.x) * 0.31), roundf((vp_size.y - rsz.y) * 0.5))
		_result_panel.pivot_offset = rsz * 0.5
		_result_panel.scale = Vector2(sc, sc)

	if _comp_panel != null:
		_comp_panel.anchor_left = 0.0
		_comp_panel.anchor_right = 0.0
		_comp_panel.anchor_top = 0.0
		_comp_panel.anchor_bottom = 0.0
		var cmin := _comp_panel.get_combined_minimum_size()
		var csz := Vector2(clampf(maxf(680.0, cmin.x), 680.0, 740.0), clampf(maxf(380.0, cmin.y), 380.0, 460.0))
		_comp_panel.size = csz
		_comp_panel.position = (vp_sz_or(vp_size) - csz) * 0.5
		_comp_panel.pivot_offset = csz * 0.5
		_comp_panel.scale = Vector2(sc, sc)

	if _banner_panel != null:
		_banner_panel.pivot_offset = _banner_panel.size * 0.5
		_banner_panel.scale = Vector2(sc, sc)

	if _opening_hint_panel != null:
		var hmin := _opening_hint_panel.get_combined_minimum_size()
		var hsz := Vector2(maxf(290.0, hmin.x), maxf(42.0, hmin.y))
		_opening_hint_panel.size = hsz
		_opening_hint_panel.position = Vector2(vp_size.x - 28.0 - hsz.x, vp_size.y - 26.0 - hsz.y)
		_opening_hint_panel.pivot_offset = hsz
		_opening_hint_panel.scale = Vector2(sc, sc)

	if _target_cursor_ctrl != null:
		_target_cursor_ctrl.pivot_offset = Vector2.ZERO
		_target_cursor_ctrl.scale = Vector2(sc, sc)
	if _menu_cursor != null:
		_menu_cursor.size = Vector2(84.0, 29.0) * sc
	_cursor_pos_initialized = false


func vp_sz_or(v: Vector2) -> Vector2:
	return v


func _position_sub_cmd_panel(sc: float = -1.0, vp_size: Vector2 = Vector2.ZERO) -> void:
	if _sub_cmd_panel == null or _cmd_panel == null:
		return
	if sc < 0.0:
		sc = _get_ui_scale()
	if vp_size.x < 100.0 or vp_size.y < 100.0:
		vp_size = _get_viewport_size_safe()
	_sub_cmd_panel.anchor_left = 0.0
	_sub_cmd_panel.anchor_right = 0.0
	_sub_cmd_panel.anchor_top = 0.0
	_sub_cmd_panel.anchor_bottom = 0.0
	var min_sz := _sub_cmd_panel.get_combined_minimum_size()
	var sub_w := clampf(maxf(364.0, min_sz.x), 364.0, 410.0)
	var sub_h := clampf(min_sz.y, 196.0, 276.0)
	_sub_cmd_panel.size = Vector2(sub_w, sub_h)
	var cmd_right := _cmd_panel.position.x + _cmd_panel.size.x * sc
	var sub_x := cmd_right + 28.0 * sc
	var sub_y := vp_size.y - 18.0 - sub_h
	_sub_cmd_panel.position = Vector2(sub_x, sub_y)
	_sub_cmd_panel.pivot_offset = Vector2(0.0, sub_h)
	_sub_cmd_panel.scale = Vector2(sc, sc)


func _toggle_audio_settings_overlay() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("_get_or_create_audio_overlay"):
		var ov: Variant = am.call("_get_or_create_audio_overlay")
		if ov != null and ov is Node and (ov as Node).has_method("toggle_panel"):
			(ov as Node).call("toggle_panel")


func _is_audio_overlay_open() -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	for ov in tree.get_nodes_in_group("windbell_audio_overlay"):
		if is_instance_valid(ov) and ov.has_method("is_open") and bool(ov.call("is_open")):
			return true
	return false


func _make_cmd_button(label_text: String, icon_file: String, variation: StringName, cmd_idx: int) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.theme_type_variation = variation
	btn.focus_mode = Control.FOCUS_NONE
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.expand_icon = true
	btn.custom_minimum_size = Vector2(162.0, 44.0)
	btn.icon = _load_tex_safe(KIT_DIR + icon_file)
	btn.mouse_entered.connect(func():
		if awaiting_player_input and not action_busy and _menu_state == MenuState.MAIN_CMD:
			if _main_cmd_idx != cmd_idx:
				_main_cmd_idx = cmd_idx
				_play_sfx("cursor_move")
	)
	btn.gui_input.connect(func(ev: InputEvent):
		var mb := ev as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if btn.disabled and awaiting_player_input and not action_busy:
				_play_sfx("invalid")
				_nudge_button_invalid(btn)
	)
	return btn


func _nudge_button_invalid(btn: Button) -> void:
	if btn == null or not is_instance_valid(btn):
		return
	var orig_x := btn.position.x
	var tw := create_tween()
	tw.tween_property(btn, "position:x", orig_x - 5.0, 0.04)
	tw.tween_property(btn, "position:x", orig_x + 5.0, 0.05)
	tw.tween_property(btn, "position:x", orig_x, 0.04)


func _process(delta: float) -> void:
	_update_camera_shake()
	var t := Time.get_ticks_msec() * 0.001
	_update_turn_slot_pulse(t)
	_update_low_hp_alerts(t)
	_update_target_overhead_cursor(t)
	_update_menu_cursor(delta, t)


func _trigger_camera_shake(intensity_px: float = 12.0, duration_sec: float = 0.24) -> void:
	var now_usec := Time.get_ticks_usec()
	_shake_active = true
	_shake_intensity_px = maxf(_shake_intensity_px, clampf(intensity_px, 2.0, 32.0))
	_shake_start_usec = now_usec
	_shake_end_usec = maxi(_shake_end_usec, now_usec + int(round(clampf(duration_sec, 0.05, 0.8) * 1_000_000.0)))
	_shake_seed = fmod(float(now_usec) * 0.001, 100.0)


func _update_camera_shake() -> void:
	if battle_cam == null or not is_instance_valid(battle_cam) or _opening_sweep_active:
		return
	if not _shake_active:
		return
	var now_usec := Time.get_ticks_usec()
	if now_usec >= _shake_end_usec:
		_shake_active = false
		_shake_intensity_px = 0.0
		battle_cam.offset = Vector2.ZERO
		battle_cam.zoom = CAM_HOME_ZOOM
		return
	var total_us := float(maxi(1, _shake_end_usec - _shake_start_usec))
	var p := clampf(float(now_usec - _shake_start_usec) / total_us, 0.0, 1.0)
	var decay := (1.0 - p) * (1.0 - p)
	var elapsed_s := float(now_usec - _shake_start_usec) * 0.000001
	var amp := _shake_intensity_px * decay
	var sx := (sin(elapsed_s * 54.0 + _shake_seed) + 0.5 * cos(elapsed_s * 91.0)) * amp * 0.72
	var sy := (cos(elapsed_s * 62.0 + _shake_seed * 1.7) + 0.45 * sin(elapsed_s * 107.0)) * amp * 0.72
	battle_cam.offset = Vector2(sx, sy)
	# Slight micro-zoom during shake ensures 0px edge gap against 1920x1080 background
	battle_cam.zoom = Vector2(1.028, 1.028)


func _update_turn_slot_pulse(t: float) -> void:
	if _turn_slot_zero != null and is_instance_valid(_turn_slot_zero):
		var pulse := 0.5 + 0.5 * sin(t * 3.8)
		var sc := 1.0 + 0.042 * pulse
		_turn_slot_zero.pivot_offset = _turn_slot_zero.size * 0.5
		_turn_slot_zero.scale = Vector2(sc, sc)
		_turn_slot_zero.modulate = Color(1.0 + 0.08 * pulse, 1.0 + 0.05 * pulse, 0.96 + 0.04 * pulse, 1.0)


func _update_low_hp_alerts(t: float) -> void:
	for ally in allies:
		var uid := str(ally["uid"])
		var ui: Dictionary = _party_ui_refs.get(uid, {})
		if ui.is_empty():
			continue
		var hp := int(ally["hp"])
		var max_hp := maxi(1, int(ally["max_hp"]))
		var hp_lbl := ui["hp_lbl"] as Label
		if hp_lbl == null:
			continue
		var ratio := float(hp) / float(max_hp)
		var prev_state := int(_hp_alert_states.get(uid, -1))
		if hp > 0 and ratio < 0.25:
			_hp_alert_states[uid] = 2
			var flash := 0.5 + 0.5 * sin(t * 9.0)
			var col := Color("#D62828").lerp(Color("#FF5C38"), flash * 0.45)
			hp_lbl.add_theme_color_override("font_color", col)
			hp_lbl.modulate.a = 0.62 + 0.38 * flash
			hp_lbl.pivot_offset = hp_lbl.size * 0.5
			hp_lbl.scale = Vector2.ONE * (1.0 + 0.05 * flash)
		elif hp <= 0:
			if prev_state != 1:
				_hp_alert_states[uid] = 1
				hp_lbl.add_theme_color_override("font_color", Color("#8A2D2D"))
				hp_lbl.modulate.a = 0.85
				hp_lbl.scale = Vector2.ONE
		else:
			if prev_state != 0:
				_hp_alert_states[uid] = 0
				hp_lbl.add_theme_color_override("font_color", Color("#2A1E1B"))
				hp_lbl.modulate.a = 1.0
				hp_lbl.scale = Vector2.ONE


func _world_to_canvas(world_pt: Vector2) -> Vector2:
	var vp := get_viewport()
	if vp != null:
		return vp.get_canvas_transform() * world_pt
	return world_pt


func _update_target_overhead_cursor(t: float) -> void:
	if _target_cursor_ctrl == null:
		return
	var show_cursor := (
		awaiting_player_input
		and not action_busy
		and not battle_over
		and _menu_state == MenuState.SELECT_TARGET
	)
	if not show_cursor:
		_target_cursor_ctrl.visible = false
		return

	var tgt := _get_current_selected_target()
	if tgt.is_empty():
		_target_cursor_ctrl.visible = false
		return
	var puppet := tgt.get("node") as PaperPuppet2D
	if puppet == null or not is_instance_valid(puppet):
		_target_cursor_ctrl.visible = false
		return

	var head_world := puppet.get_head_global_pos()
	var head_sp := _world_to_canvas(head_world)
	var vp_size := _get_viewport_size_safe()
	var sc := _get_ui_scale()
	var bob := sin(t * 5.0) * 6.0 * sc

	_target_cursor_ctrl.visible = true
	_target_cursor_ctrl.scale = Vector2(sc, sc)
	_target_cursor_ctrl.position = Vector2(
		clampf(head_sp.x, 150.0 * sc, vp_size.x - 150.0 * sc),
		clampf(head_sp.y + bob, 165.0 * sc, vp_size.y - 120.0 * sc)
	)
	if _target_nameplate != null:
		var np_sz := _target_nameplate.get_combined_minimum_size()
		if _target_nameplate.size.x > np_sz.x:
			np_sz = _target_nameplate.size
		_target_nameplate.position = Vector2(-np_sz.x * 0.5, -94.0 - np_sz.y)


func _update_menu_cursor(delta: float, t: float) -> void:
	if _menu_cursor == null:
		return
	var active_btn: Button = _get_active_cursor_button()
	if active_btn == null or not active_btn.is_visible_in_tree():
		_menu_cursor.visible = false
		_cursor_pos_initialized = false
		_refresh_menu_button_highlights(null)
		return

	var sc := _get_ui_scale()
	var cursor_sz := Vector2(84.0, 29.0) * sc
	_menu_cursor.size = cursor_sz
	_menu_cursor.visible = true
	var brect := active_btn.get_global_rect()
	if brect.size.x < 4.0:
		return
	var target := Vector2(
		brect.position.x - cursor_sz.x + 14.0 * sc,
		brect.position.y + (brect.size.y - cursor_sz.y) * 0.5
	)
	if not _cursor_pos_initialized:
		_cursor_target_pos = target
		_cursor_pos_initialized = true
	else:
		_cursor_target_pos = _cursor_target_pos.lerp(target, clampf(delta * 18.0, 0.0, 1.0))

	var float_off := Vector2(sin(t * 5.2) * 3.5, sin(t * 3.1) * 1.6) * sc
	_menu_cursor.global_position = _cursor_target_pos + float_off
	_refresh_menu_button_highlights(active_btn)


func _refresh_menu_button_highlights(focused_btn: Button) -> void:
	if _last_highlighted_btn == focused_btn and (focused_btn == null or is_instance_valid(focused_btn)):
		return
	var th: Theme = _root_ctrl.theme if _root_ctrl != null else null
	if th == null:
		return
	var prev_btn := _last_highlighted_btn
	_last_highlighted_btn = focused_btn
	if prev_btn != null and is_instance_valid(prev_btn):
		prev_btn.remove_theme_stylebox_override("normal")
	if focused_btn != null and is_instance_valid(focused_btn) and not focused_btn.disabled:
		var var_name: StringName = focused_btn.theme_type_variation
		if var_name == &"" or not th.has_stylebox("hover", var_name):
			var_name = &"Button"
		var sel_sb: StyleBox = th.get_stylebox("hover", var_name)
		if sel_sb != null:
			focused_btn.add_theme_stylebox_override("normal", sel_sb)


func _get_active_cursor_button() -> Button:
	if _comp_panel != null and _comp_panel.visible:
		if not _comp_buttons.is_empty():
			_comp_cmd_idx = clampi(_comp_cmd_idx, 0, _comp_buttons.size() - 1)
			return _comp_buttons[_comp_cmd_idx]
		return null

	if battle_over and _result_panel != null and _result_panel.visible:
		if not _result_buttons.is_empty():
			_result_cmd_idx = clampi(_result_cmd_idx, 0, _result_buttons.size() - 1)
			return _result_buttons[_result_cmd_idx]
		return null

	if not awaiting_player_input or action_busy:
		return null

	match _menu_state:
		MenuState.MAIN_CMD:
			if not _main_cmd_buttons.is_empty():
				_main_cmd_idx = clampi(_main_cmd_idx, 0, _main_cmd_buttons.size() - 1)
				return _main_cmd_buttons[_main_cmd_idx]
		MenuState.SUB_SKILL, MenuState.SUB_ITEM:
			if not _sub_cmd_buttons.is_empty():
				_sub_cmd_idx = clampi(_sub_cmd_idx, 0, _sub_cmd_buttons.size() - 1)
				return _sub_cmd_buttons[_sub_cmd_idx]
	return null


func _init_turn_queue() -> void:
	turn_queue.clear()
	var all_units: Array[Dictionary] = []
	for a in allies:
		if int(a["hp"]) > 0:
			all_units.append(a)
	for e in enemies:
		if int(e["hp"]) > 0:
			all_units.append(e)
	all_units.sort_custom(func(u1, u2): return int(u1["spd"]) > int(u2["spd"]))
	turn_queue.append_array(all_units)
	turn_queue.append_array(all_units)


func _prune_dead_from_queue() -> void:
	var kept: Array[Dictionary] = []
	for u in turn_queue:
		if int(u["hp"]) > 0:
			kept.append(u)
	turn_queue = kept
	if turn_queue.size() < 6:
		var living: Array[Dictionary] = []
		for a in allies:
			if int(a["hp"]) > 0:
				living.append(a)
		for e in enemies:
			if int(e["hp"]) > 0:
				living.append(e)
		living.sort_custom(func(u1, u2): return int(u1["spd"]) > int(u2["spd"]))
		turn_queue.append_array(living)


func _advance_to_next_turn() -> void:
	if battle_over or _victory_ceremony_active:
		return
	if _check_battle_end():
		return
	if _get_encounter_id() == "p0_s03_grassland" and not _p0_s03_mid_done and _story_dialogue_runner != null:
		if _p0_s03_ally_actions_done >= 1 and _p0_s03_enemy_actions_done >= 1:
			_p0_s03_mid_done = true
			awaiting_player_input = false
			action_busy = true
			_exit_interactive_menus()
			_set_combat_hud_panels_visible(false)
			_story_dialogue_runner.call("start_scene", "P0_S03", "P0_S03_011", "P0_S03_019")
			return

	_prune_dead_from_queue()
	if turn_queue.is_empty():
		return

	active_unit = turn_queue.pop_front()
	active_unit["defending"] = false
	var act_puppet := active_unit.get("node") as PaperPuppet2D
	if act_puppet != null:
		act_puppet.play_guard_stance(false)

	_prune_dead_from_queue()
	_ensure_valid_enemy_target()
	_ensure_valid_ally_target()
	_exit_interactive_menus()
	_update_all_ui()

	if str(active_unit["side"]) == "ally":
		awaiting_player_input = true
		_menu_state = MenuState.MAIN_CMD
		_main_cmd_idx = 0
		_cursor_pos_initialized = false
		_cmd_panel.visible = true
		_cmd_panel.modulate = Color.WHITE
		_play_sfx("turn_ready", 0.02, -3.5)
		turn_ready.emit(active_unit)
	else:
		awaiting_player_input = false
		_menu_state = MenuState.NONE
		_cmd_panel.visible = true
		_cmd_panel.modulate = Color(0.84, 0.81, 0.77, 1.0)
		_execute_enemy_turn(active_unit)


func _ensure_valid_enemy_target() -> void:
	if selected_enemy_idx >= 0 and selected_enemy_idx < enemies.size() and int(enemies[selected_enemy_idx]["hp"]) > 0:
		return
	for i in range(enemies.size()):
		if int(enemies[i]["hp"]) > 0:
			selected_enemy_idx = i
			return


func _ensure_valid_ally_target() -> void:
	if selected_ally_idx >= 0 and selected_ally_idx < allies.size() and int(allies[selected_ally_idx]["hp"]) > 0:
		return
	for i in range(allies.size()):
		if int(allies[i]["hp"]) > 0:
			selected_ally_idx = i
			return


func _get_selected_living_enemy() -> Dictionary:
	_ensure_valid_enemy_target()
	if selected_enemy_idx >= 0 and selected_enemy_idx < enemies.size() and int(enemies[selected_enemy_idx]["hp"]) > 0:
		return enemies[selected_enemy_idx]
	return {}


func _get_selected_living_ally() -> Dictionary:
	_ensure_valid_ally_target()
	if selected_ally_idx >= 0 and selected_ally_idx < allies.size() and int(allies[selected_ally_idx]["hp"]) > 0:
		return allies[selected_ally_idx]
	return {}


func _get_current_selected_target() -> Dictionary:
	if _target_scope == TargetScope.ALLY_SINGLE:
		return _get_selected_living_ally()
	if _target_scope == TargetScope.ENEMY_SINGLE:
		return _get_selected_living_enemy()
	return {}


func _update_all_ui() -> void:
	_refresh_turn_order_ui()

	if _limit_gauge_bar != null:
		_limit_gauge_bar.set_limit_value(GameState.limit_gauge)

	var limit_ready := GameState.limit_gauge >= 100.0
	if _limit_btn != null:
		_limit_btn.disabled = not limit_ready
		_limit_btn.text = "晨风合击" if limit_ready else "极限"
		_limit_btn.theme_type_variation = &"LimitReadyButton" if limit_ready else &"CommandButton"

	if _skill_btn != null and not active_unit.is_empty() and str(active_unit["side"]) == "ally":
		_skill_btn.disabled = int(active_unit["mp"]) < int(active_unit["skill_mp"])

	for ally in allies:
		var uid := str(ally["uid"])
		var ui: Dictionary = _party_ui_refs.get(uid, {})
		if ui.is_empty():
			continue
		var hp := int(ally["hp"])
		var max_hp := int(ally["max_hp"])
		var mp := int(ally["mp"])
		var max_mp := int(ally["max_mp"])
		var is_active: bool = (not active_unit.is_empty() and str(active_unit["uid"]) == uid)

		var row_hl := ui.get("row_hl") as _ActiveRowHighlight
		if row_hl != null:
			row_hl.set_active(is_active)

		var port_frame := ui.get("port_frame") as PanelContainer
		if port_frame != null:
			port_frame.modulate = Color(1.12, 1.06, 0.90, 1.0) if is_active else (Color(0.58, 0.54, 0.52, 0.85) if hp <= 0 else Color.WHITE)

		var name_lbl := ui["name_lbl"] as Label
		name_lbl.text = str(ally["name"])
		name_lbl.add_theme_color_override("font_color", Color("#7D3E0A") if is_active else (Color("#7B6B5C") if hp <= 0 else Color("#2A1E1B")))

		var hp_bar := ui["hp_bar"] as DelayedGaugeBar
		if hp_bar != null:
			hp_bar.set_gauge_value(float(hp), float(max_hp))
		(ui["hp_lbl"] as Label).text = "%d/%d" % [hp, max_hp]

		var mp_bar := ui["mp_bar"] as DelayedGaugeBar
		if mp_bar != null:
			mp_bar.set_gauge_value(float(mp), float(max_mp))
		(ui["mp_lbl"] as Label).text = "MP %d/%d" % [mp, max_mp]

	_refresh_target_nameplate_and_highlight()


func _refresh_turn_order_ui() -> void:
	if _turn_order_hbox == null:
		return
	for ch in _turn_order_hbox.get_children():
		ch.queue_free()
	_turn_slot_zero = null

	var preview: Array[Dictionary] = []
	if not active_unit.is_empty() and int(active_unit["hp"]) > 0:
		preview.append(active_unit)
	for u in turn_queue:
		if int(u["hp"]) > 0 and preview.size() < 6:
			preview.append(u)

	const NORM_SCALE := 0.42
	const ACTIVE_SIZE := 118.0
	for idx in range(preview.size()):
		var u := preview[idx]
		var uid := str(u.get("uid", ""))
		var is_ally := (str(u.get("side", "ally")) == "ally")
		var port_fname := str(TURN_PORTRAIT_FILES.get(uid, "aren.png"))
		var port_path := PORTRAITS_TURN_DIR + port_fname
		if not ResourceLoader.exists(port_path) and not FileAccess.file_exists(ProjectSettings.globalize_path(port_path)):
			port_path = PORTRAITS_TURN_DIR + ("skeleton_warrior.png" if not is_ally else "aren.png")
		var port_tex := _load_tex_safe(port_path)

		if idx == 0:
			var slot0 := Control.new()
			slot0.name = "TurnSlot_0_Active"
			slot0.custom_minimum_size = Vector2(ACTIVE_SIZE, ACTIVE_SIZE + 8.0)
			slot0.size = Vector2(ACTIVE_SIZE, ACTIVE_SIZE + 8.0)
			slot0.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			slot0.mouse_filter = Control.MOUSE_FILTER_IGNORE

			var ribbon_src := _load_tex_safe(KIT_DIR + ("turn_slot_ally.png" if is_ally else "turn_slot_enemy.png"))
			if ribbon_src != null:
				var ribbon_tex := AtlasTexture.new()
				ribbon_tex.atlas = ribbon_src
				ribbon_tex.region = Rect2(50, 146, 72, 50)
				var rib_rect := TextureRect.new()
				rib_rect.texture = ribbon_tex
				rib_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				rib_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				rib_rect.size = Vector2(40.0, 28.0)
				rib_rect.position = Vector2((ACTIVE_SIZE - 40.0) * 0.5, ACTIVE_SIZE - 16.0)
				rib_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
				slot0.add_child(rib_rect)

			var p_diam := 68.0
			var p_rect := TextureRect.new()
			p_rect.texture = port_tex
			p_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			p_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			p_rect.size = Vector2(p_diam, p_diam)
			p_rect.position = Vector2((ACTIVE_SIZE - p_diam) * 0.5, (ACTIVE_SIZE - p_diam) * 0.5)
			p_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot0.add_child(p_rect)

			var frame_rect := TextureRect.new()
			frame_rect.texture = _load_tex_safe(KIT_DIR + "turn_slot_active.png")
			frame_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			frame_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			frame_rect.size = Vector2(ACTIVE_SIZE, ACTIVE_SIZE)
			frame_rect.position = Vector2.ZERO
			frame_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot0.add_child(frame_rect)

			_turn_slot_zero = slot0
			_turn_order_hbox.add_child(slot0)
		else:
			var slot_w := roundf(172.0 * NORM_SCALE)
			var slot_h := roundf(196.0 * NORM_SCALE)
			var wrap := Control.new()
			wrap.name = "TurnSlot_%d" % idx
			wrap.custom_minimum_size = Vector2(slot_w, slot_h + 18.0)
			wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE

			var holder := Control.new()
			holder.position = Vector2(0.0, 14.0)
			holder.size = Vector2(slot_w, slot_h)
			holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
			wrap.add_child(holder)

			var hole_cx := 85.8 * NORM_SCALE
			var hole_cy := 85.77 * NORM_SCALE
			var p_diam := roundf(126.0 * NORM_SCALE)
			var p_rect := TextureRect.new()
			p_rect.texture = port_tex
			p_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			p_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			p_rect.size = Vector2(p_diam, p_diam)
			p_rect.position = Vector2(hole_cx - p_diam * 0.5, hole_cy - p_diam * 0.5)
			p_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.add_child(p_rect)

			var frame_path := KIT_DIR + ("turn_slot_ally.png" if is_ally else "turn_slot_enemy.png")
			var frame_rect := TextureRect.new()
			frame_rect.texture = _load_tex_safe(frame_path)
			frame_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			frame_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			frame_rect.size = Vector2(slot_w, slot_h)
			frame_rect.position = Vector2.ZERO
			frame_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.add_child(frame_rect)

			_turn_order_hbox.add_child(wrap)

	var slot_count := preview.size()
	var rib_w := 100.0 + float(maxi(0, slot_count - 1)) * (72.0 + 8.0) + 18.0
	if _turn_ribbon != null:
		_turn_ribbon.size = Vector2(rib_w, 56.0)
	if _turn_anchor != null:
		_turn_anchor.size = Vector2(maxf(rib_w + 18.0, 140.0), 132.0)
		_turn_anchor.visible = (not preview.is_empty()) and not battle_over and not _victory_ceremony_active and not _opening_sweep_active


func _refresh_target_nameplate_and_highlight() -> void:
	if _last_highlighted_puppet != null and is_instance_valid(_last_highlighted_puppet):
		if _last_highlighted_puppet is PaperPuppet2D:
			(_last_highlighted_puppet as PaperPuppet2D).set_highlighted(false)
		_last_highlighted_puppet = null

	if not awaiting_player_input or action_busy or battle_over or _menu_state != MenuState.SELECT_TARGET:
		return

	var tgt := _get_current_selected_target()
	if tgt.is_empty():
		return

	var puppet := tgt.get("node") as PaperPuppet2D
	if puppet != null and is_instance_valid(puppet):
		var hl_col := Color("#88F0B4") if _target_scope == TargetScope.ALLY_SINGLE else Color("#FFD970")
		puppet.set_highlighted(true, hl_col)
		_last_highlighted_puppet = puppet

	if _target_name_lbl != null:
		_target_name_lbl.text = str(tgt.get("name", ""))
	if _target_hp_lbl != null:
		var hp := int(tgt.get("hp", 0))
		var max_hp := maxi(1, int(tgt.get("max_hp", 1)))
		var pct := int(round(100.0 * float(hp) / float(max_hp)))
		_target_hp_lbl.text = "HP %d/%d (%d%%)" % [hp, max_hp, pct]
		_target_hp_lbl.add_theme_color_override(
			"font_color",
			Color("#D62828") if float(hp) / float(max_hp) < 0.25 else Color("#7A3E0A")
		)


func _clear_all_target_highlights() -> void:
	if _last_highlighted_puppet != null and is_instance_valid(_last_highlighted_puppet):
		if _last_highlighted_puppet is PaperPuppet2D:
			(_last_highlighted_puppet as PaperPuppet2D).set_highlighted(false)
		_last_highlighted_puppet = null
	for a in allies:
		var p := a.get("node") as PaperPuppet2D
		if p != null and is_instance_valid(p):
			p.set_highlighted(false)
	for e in enemies:
		var p := e.get("node") as PaperPuppet2D
		if p != null and is_instance_valid(p):
			p.set_highlighted(false)


func _exit_interactive_menus() -> void:
	_menu_state = MenuState.NONE
	_target_scope = TargetScope.NONE
	_pending_action = ""
	_pending_item_id = ""
	_clear_sub_cmds()
	_clear_all_target_highlights()
	if _target_cursor_ctrl != null:
		_target_cursor_ctrl.visible = false
	if _menu_cursor != null:
		_menu_cursor.visible = false


func _clear_sub_cmds() -> void:
	_sub_cmd_buttons.clear()
	if _sub_cmd_vbox != null:
		for ch in _sub_cmd_vbox.get_children():
			ch.queue_free()
	if _sub_cmd_panel != null:
		_sub_cmd_panel.visible = false


func _on_cmd_attack() -> void:
	if not awaiting_player_input or action_busy:
		return
	_play_sfx("confirm")
	_enter_target_select(TargetScope.ENEMY_SINGLE, "attack", "", MenuState.MAIN_CMD)


func _on_cmd_skills() -> void:
	if not awaiting_player_input or action_busy:
		return
	var mp_cost := int(active_unit.get("skill_mp", 0))
	if int(active_unit.get("mp", 0)) < mp_cost:
		_play_sfx("invalid")
		_nudge_button_invalid(_skill_btn)
		return
	_play_sfx("confirm")
	_open_skill_submenu()


func _open_skill_submenu() -> void:
	_clear_sub_cmds()
	_menu_state = MenuState.SUB_SKILL
	_sub_cmd_idx = 0
	_cursor_pos_initialized = false
	_sub_cmd_title.text = "%s · 战技" % str(active_unit.get("name", ""))

	var s_name := str(active_unit.get("skill_name", "技能"))
	var s_mp := int(active_unit.get("skill_mp", 0))
	var s_desc := str(active_unit.get("skill_desc", ""))
	var can_cast := int(active_unit.get("mp", 0)) >= s_mp

	var btn := Button.new()
	btn.text = "%s  (%d MP)" % [s_name, s_mp]
	btn.theme_type_variation = &"SubCommandButton"
	btn.focus_mode = Control.FOCUS_NONE
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.expand_icon = true
	btn.custom_minimum_size = Vector2(280.0, 42.0)
	btn.icon = _load_tex_safe(KIT_DIR + "icon_skill.png")
	btn.disabled = not can_cast
	btn.mouse_entered.connect(func():
		if _menu_state == MenuState.SUB_SKILL:
			_sub_cmd_idx = 0
	)
	btn.pressed.connect(func():
		if not awaiting_player_input or action_busy:
			return
		_play_sfx("confirm")
		if str(active_unit.get("uid", "")) == "lina":
			execute_ally_skill()
		else:
			_enter_target_select(TargetScope.ENEMY_SINGLE, "skill", "", MenuState.SUB_SKILL)
	)
	btn.gui_input.connect(func(ev: InputEvent):
		var mb := ev as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if btn.disabled:
				_play_sfx("invalid")
				_nudge_button_invalid(btn)
	)
	_sub_cmd_vbox.add_child(btn)
	_sub_cmd_buttons.append(btn)

	_sub_cmd_hint.text = "%s\n[Esc / 右键 返回]" % (s_desc if not s_desc.is_empty() else "消耗魔力发动专属技能")
	_sub_cmd_panel.visible = true
	_position_sub_cmd_panel()
	_position_sub_cmd_panel.call_deferred()


func _on_cmd_items() -> void:
	if not awaiting_player_input or action_busy:
		return
	_play_sfx("confirm")
	_open_item_submenu()


func _open_item_submenu() -> void:
	_clear_sub_cmds()
	_menu_state = MenuState.SUB_ITEM
	_sub_cmd_idx = 0
	_cursor_pos_initialized = false
	_sub_cmd_title.text = "行囊道具"

	for idx in range(GameState.inventory.size()):
		var item: Dictionary = GameState.inventory[idx]
		var iid := str(item.get("id", ""))
		var cnt := int(item.get("count", 0))
		var desc := str(item.get("desc", ""))
		var cap_idx := idx

		var btn := Button.new()
		btn.text = "%s  ×%d" % [str(item.get("name", "")), cnt]
		btn.theme_type_variation = &"SubCommandButton"
		btn.focus_mode = Control.FOCUS_NONE
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.expand_icon = true
		btn.custom_minimum_size = Vector2(280.0, 42.0)
		btn.icon = _load_tex_safe(KIT_DIR + "icon_item.png")
		btn.disabled = (cnt <= 0)
		btn.set_meta(&"item_desc", desc)
		btn.mouse_entered.connect(func():
			if _menu_state == MenuState.SUB_ITEM:
				if _sub_cmd_idx != cap_idx:
					_sub_cmd_idx = cap_idx
					_play_sfx("cursor_move")
				_update_sub_item_hint()
		)
		btn.pressed.connect(func():
			if not awaiting_player_input or action_busy:
				return
			_play_sfx("confirm")
			_preselect_best_ally_for_item(iid)
			_enter_target_select(TargetScope.ALLY_SINGLE, "item", iid, MenuState.SUB_ITEM)
		)
		btn.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				if btn.disabled:
					_play_sfx("invalid")
					_nudge_button_invalid(btn)
		)
		_sub_cmd_vbox.add_child(btn)
		_sub_cmd_buttons.append(btn)

	_update_sub_item_hint()
	_sub_cmd_panel.visible = true
	_position_sub_cmd_panel()
	_position_sub_cmd_panel.call_deferred()


func _update_sub_item_hint() -> void:
	if _sub_cmd_hint == null:
		return
	var desc := "选择要使用的道具"
	if _sub_cmd_idx >= 0 and _sub_cmd_idx < _sub_cmd_buttons.size():
		var b := _sub_cmd_buttons[_sub_cmd_idx]
		if b.has_meta(&"item_desc"):
			desc = str(b.get_meta(&"item_desc"))
	_sub_cmd_hint.text = "%s\n[Esc / 右键 返回]" % desc


func _preselect_best_ally_for_item(item_id: String) -> void:
	var best_idx := 0
	var best_ratio := 999.0
	for i in range(allies.size()):
		var a := allies[i]
		if int(a["hp"]) <= 0:
			continue
		var r := float(a["hp"]) / float(a["max_hp"]) if item_id == "herb" else float(a["mp"]) / float(a["max_mp"])
		if r < best_ratio:
			best_ratio = r
			best_idx = i
	selected_ally_idx = best_idx


func _on_cmd_defend() -> void:
	if not awaiting_player_input or action_busy:
		return
	_play_sfx("confirm")
	execute_ally_defend()


func _on_cmd_limit_break() -> void:
	if not awaiting_player_input or action_busy:
		return
	if GameState.limit_gauge < 100.0:
		_play_sfx("invalid")
		_nudge_button_invalid(_limit_btn)
		return
	_play_sfx("confirm")
	execute_limit_break()


func _enter_target_select(scope: TargetScope, action_name: String, item_id: String, return_state: MenuState) -> void:
	_clear_sub_cmds()
	_menu_state = MenuState.SELECT_TARGET
	_target_scope = scope
	_pending_action = action_name
	_pending_item_id = item_id
	_return_menu_state = return_state
	if scope == TargetScope.ENEMY_SINGLE:
		_ensure_valid_enemy_target()
	elif scope == TargetScope.ALLY_SINGLE:
		_ensure_valid_ally_target()
	_cmd_panel.modulate = Color(0.88, 0.85, 0.80, 1.0)
	_refresh_target_nameplate_and_highlight()


func _cancel_target_select() -> void:
	_play_sfx("cancel")
	_clear_all_target_highlights()
	if _target_cursor_ctrl != null:
		_target_cursor_ctrl.visible = false
	_target_scope = TargetScope.NONE
	_pending_action = ""
	_cmd_panel.modulate = Color.WHITE
	if _return_menu_state == MenuState.SUB_SKILL:
		_open_skill_submenu()
	elif _return_menu_state == MenuState.SUB_ITEM:
		_open_item_submenu()
	else:
		_menu_state = MenuState.MAIN_CMD
	_cursor_pos_initialized = false


func _confirm_pending_target_action() -> void:
	if _menu_state != MenuState.SELECT_TARGET:
		return
	var act := _pending_action
	var iid := _pending_item_id
	var en_idx := selected_enemy_idx
	var al_idx := selected_ally_idx
	_exit_interactive_menus()
	match act:
		"attack":
			execute_ally_attack(en_idx)
		"skill":
			execute_ally_skill(en_idx)
		"item":
			execute_ally_item(iid, al_idx)


func _get_sorted_target_indices(scope: TargetScope) -> Array[int]:
	var pool: Array[Dictionary] = enemies if scope == TargetScope.ENEMY_SINGLE else allies
	var pairs: Array[Dictionary] = []
	for i in range(pool.size()):
		var u := pool[i]
		if int(u["hp"]) <= 0:
			continue
		var n := u.get("node") as Node2D
		var sx := n.global_position.x if n != null else float(i)
		pairs.append({"idx": i, "sx": sx})
	pairs.sort_custom(func(a, b): return float(a["sx"]) < float(b["sx"]))
	var res: Array[int] = []
	for p in pairs:
		res.append(int(p["idx"]))
	return res


func _step_target(step: int) -> void:
	var indices := _get_sorted_target_indices(_target_scope)
	if indices.size() <= 1:
		return
	var cur_idx := selected_enemy_idx if _target_scope == TargetScope.ENEMY_SINGLE else selected_ally_idx
	var pos := indices.find(cur_idx)
	if pos < 0:
		pos = 0
	var next_pos := posmod(pos + step, indices.size())
	var next_idx := indices[next_pos]
	if next_idx != cur_idx:
		if _target_scope == TargetScope.ENEMY_SINGLE:
			selected_enemy_idx = next_idx
		else:
			selected_ally_idx = next_idx
		_play_sfx("cursor_move")
		_refresh_target_nameplate_and_highlight()


func _pick_target_at_screen_pos(screen_pos: Vector2) -> int:
	var pool: Array[Dictionary] = enemies if _target_scope == TargetScope.ENEMY_SINGLE else allies
	var best_idx := -1
	var best_dist := 999999.0
	for i in range(pool.size()):
		var u := pool[i]
		if int(u["hp"]) <= 0:
			continue
		var p := u.get("node") as Node2D
		if p == null or not is_instance_valid(p):
			continue
		var foot_sp := _world_to_canvas(p.global_position)
		var vh_v: Variant = p.get("visual_height_px")
		var vw_v: Variant = p.get("visual_width_px")
		var vh := float(vh_v) if vh_v != null else 220.0
		var vw := float(vw_v) if vw_v != null else 130.0
		var hw := maxf(68.0, vw * 0.65)
		var rect := Rect2(foot_sp.x - hw, foot_sp.y - vh - 20.0, hw * 2.0, vh + 36.0)
		if rect.has_point(screen_pos):
			var center := Vector2(foot_sp.x, foot_sp.y - vh * 0.5)
			var d := screen_pos.distance_to(center)
			if d < best_dist:
				best_dist = d
				best_idx = i
	return best_idx


func execute_ally_attack(target_idx: int = -1) -> void:
	if battle_over or action_busy or _opening_sweep_active or _victory_ceremony_active:
		return
	if target_idx >= 0 and target_idx < enemies.size() and int(enemies[target_idx]["hp"]) > 0:
		selected_enemy_idx = target_idx
	var target := _get_selected_living_enemy()
	if target.is_empty():
		return

	_exit_interactive_menus()
	awaiting_player_input = false
	action_busy = true
	_cmd_panel.modulate = Color(0.84, 0.81, 0.77, 1.0)
	_show_banner("%s 发起攻击！" % str(active_unit["name"]))

	await _perform_hero_normal_attack(active_unit, target)
	_p0_s03_ally_actions_done += 1
	GameState.add_limit(20.0)
	_sync_party_to_gamestate()
	_update_all_ui()
	await get_tree().create_timer(0.22).timeout
	_hide_banner()
	action_busy = false
	_advance_to_next_turn()


func execute_ally_skill(target_idx: int = -1) -> void:
	if battle_over or action_busy or _opening_sweep_active or _victory_ceremony_active:
		return
	var mp_cost := int(active_unit["skill_mp"])
	if int(active_unit["mp"]) < mp_cost:
		execute_ally_attack(target_idx)
		return

	_exit_interactive_menus()
	awaiting_player_input = false
	action_busy = true
	_cmd_panel.modulate = Color(0.84, 0.81, 0.77, 1.0)
	active_unit["mp"] = int(active_unit["mp"]) - mp_cost

	var uid := str(active_unit.get("uid", ""))
	var elem_tag := "wind" if uid == "aren" else ("light" if uid == "lina" else "fire")
	play_skill_banner(str(active_unit["name"]), str(active_unit["skill_name"]), elem_tag, false)

	if uid == "lina":
		await _perform_lina_heal_skill(active_unit)
		GameState.add_limit(15.0)
	else:
		if target_idx >= 0 and target_idx < enemies.size() and int(enemies[target_idx]["hp"]) > 0:
			selected_enemy_idx = target_idx
		var target := _get_selected_living_enemy()
		if not target.is_empty():
			await _perform_hero_offensive_skill(active_unit, target)
			if uid == "baron":
				active_unit["defending"] = true
				var bp := active_unit.get("node") as PaperPuppet2D
				if bp != null:
					bp.play_guard_stance(true)
			GameState.add_limit(20.0)

	_p0_s03_ally_actions_done += 1
	_sync_party_to_gamestate()
	_update_all_ui()
	await get_tree().create_timer(0.22).timeout
	_hide_banner()
	action_busy = false
	_advance_to_next_turn()


func execute_ally_item(item_id: String, target_ally_idx: int = -1) -> void:
	if battle_over or action_busy or _opening_sweep_active or _victory_ceremony_active:
		return
	var item := GameState.consume_item(item_id)
	if item.is_empty():
		return

	_exit_interactive_menus()
	awaiting_player_input = false
	action_busy = true
	_cmd_panel.modulate = Color(0.84, 0.81, 0.77, 1.0)
	_show_banner("%s 使用了【%s】！" % [str(active_unit["name"]), str(item["name"])])

	var act_puppet := active_unit.get("node") as PaperPuppet2D
	if act_puppet != null:
		act_puppet.play_cast_motion(Color("#56E390") if int(item["heal_hp"]) > 0 else Color("#4EA8DE"))
	await get_tree().create_timer(0.24).timeout

	var target_ally: Dictionary = active_unit
	if target_ally_idx >= 0 and target_ally_idx < allies.size() and int(allies[target_ally_idx]["hp"]) > 0:
		target_ally = allies[target_ally_idx]
	else:
		var best_ratio := 999.0
		for a in allies:
			if int(a["hp"]) <= 0:
				continue
			var r := float(a["hp"]) / float(a["max_hp"]) if item_id == "herb" else float(a["mp"]) / float(a["max_mp"])
			if r < best_ratio:
				best_ratio = r
				target_ally = a

	_play_sfx("item_use")
	_play_sfx("heal_chime")
	var t_puppet := target_ally.get("node") as PaperPuppet2D
	var t_pos := t_puppet.global_position if t_puppet != null else Vector2.ZERO
	var t_head := _unit_head_pos(target_ally)
	if int(item["heal_hp"]) > 0:
		var heal := int(item["heal_hp"])
		target_ally["hp"] = mini(int(target_ally["max_hp"]), int(target_ally["hp"]) + heal)
		if _vfx_mgr != null:
			_vfx_mgr.spawn_heal_motes(t_pos)
		_spawn_floating_text(t_head, "+%d HP" % heal, Color("#38B04A"), 40, false, "heal")
	elif int(item["heal_mp"]) > 0:
		var m_rec := int(item["heal_mp"])
		target_ally["mp"] = mini(int(target_ally["max_mp"]), int(target_ally["mp"]) + m_rec)
		if _vfx_mgr != null:
			_vfx_mgr.spawn_magic_circle(t_pos, "ice", 0.85, 88.0)
			_vfx_mgr.spawn_heal_motes(t_pos)
		_spawn_floating_text(t_head, "+%d MP" % m_rec, Color("#4EA8DE"), 40, false, "mp")

	_p0_s03_ally_actions_done += 1
	_sync_party_to_gamestate()
	_update_all_ui()
	await get_tree().create_timer(0.42).timeout
	_hide_banner()
	action_busy = false
	_advance_to_next_turn()


func execute_ally_defend() -> void:
	if battle_over or action_busy or _opening_sweep_active or _victory_ceremony_active:
		return
	_exit_interactive_menus()
	awaiting_player_input = false
	action_busy = true
	_cmd_panel.modulate = Color(0.84, 0.81, 0.77, 1.0)
	active_unit["defending"] = true
	active_unit["mp"] = mini(int(active_unit["max_mp"]), int(active_unit["mp"]) + 5)
	_play_sfx("defend_guard")
	_show_banner("%s 举起武器严阵防御！(MP +5)" % str(active_unit["name"]))

	var u_puppet := active_unit.get("node") as PaperPuppet2D
	if u_puppet != null:
		u_puppet.play_guard_stance(true)
	if _vfx_mgr != null and u_puppet != null:
		_vfx_mgr.spawn_magic_circle(u_puppet.global_position, "light", 0.78, 86.0)
	_spawn_floating_text(_unit_head_pos(active_unit), "防御 +5 MP", Color("#7CC6FE"), 34, false, "mp")

	_p0_s03_ally_actions_done += 1
	_sync_party_to_gamestate()
	_update_all_ui()
	await get_tree().create_timer(0.55).timeout
	_hide_banner()
	action_busy = false
	_advance_to_next_turn()


func execute_limit_break() -> void:
	if battle_over or action_busy or _opening_sweep_active or _victory_ceremony_active or GameState.limit_gauge < 100.0:
		return
	_exit_interactive_menus()
	awaiting_player_input = false
	action_busy = true
	_cmd_panel.modulate = Color(0.84, 0.81, 0.77, 1.0)
	GameState.limit_gauge = 0.0
	_update_all_ui()

	# Design 2 full-screen Limit Break Cut-in (裂帛金印)
	await _play_skill_banner_await(str(active_unit.get("name", "全员")), "晨风合击", "wind", true)

	_play_sfx("cast_charge")
	var hero_elems := {"aren": "wind", "baron": "fire", "lina": "light"}
	for a in allies:
		if int(a["hp"]) > 0:
			var a_uid := str(a["uid"])
			var elem := str(hero_elems.get(a_uid, "wind"))
			var ap := a.get("node") as PaperPuppet2D
			if ap != null:
				var pal: Dictionary = Battle2DVfxScript.ELEMENT_COLORS.get(elem, Battle2DVfxScript.ELEMENT_COLORS["wind"])
				ap.play_cast_motion(pal["accent"])
				if _vfx_mgr != null:
					_vfx_mgr.spawn_magic_circle(ap.global_position, elem, 1.15, 118.0)

	await get_tree().create_timer(0.36, true, false, true).timeout

	_trigger_camera_shake(18.0, 0.36)
	_play_sfx("hit_crit")
	_play_sfx("magic_wind", 0.02, -2.0)
	_play_sfx("magic_light", 0.02, -2.0)
	if _vfx_mgr != null:
		_vfx_mgr.trigger_hitstop(0.072, 0.05)

	var impact_elems := ["wind", "fire", "light"]
	var hit_seq_idx := 0
	for idx in range(enemies.size()):
		var en := enemies[idx]
		if int(en["hp"]) > 0:
			var dmg := 175
			en["hp"] = maxi(0, int(en["hp"]) - dmg)
			var ep := en.get("node") as PaperPuppet2D
			var hit_c := _unit_center_pos(en)
			if _vfx_mgr != null:
				var elem_tag := str(impact_elems[idx % impact_elems.size()])
				if ep != null:
					_vfx_mgr.spawn_elemental_hit(elem_tag, ep.global_position)
				_vfx_mgr.spawn_slash_trail(hit_c + Vector2(-24.0, 0.0), true, Color("#FFD166"), -18.0 + float(idx) * 22.0, 152.0, 0.28)
				_vfx_mgr.spawn_hit_sparks(hit_c, Color("#FFD166"), true, -1.0)
			_spawn_floating_text(_unit_head_pos(en), "-%d!" % dmg, Color("#FFB703"), 42, true, "crit", float(hit_seq_idx) * 0.10, hit_seq_idx)
			hit_seq_idx += 1
			if int(en["hp"]) <= 0:
				_handle_enemy_defeat(en)
			elif ep != null:
				ep.play_hurt_recoil(-1.0)

	_p0_s03_ally_actions_done += 1
	_sync_party_to_gamestate()
	_update_all_ui()
	await get_tree().create_timer(0.72).timeout

	_hide_banner()
	action_busy = false
	_advance_to_next_turn()


func _execute_enemy_turn(enemy: Dictionary) -> void:
	action_busy = true
	var living_allies: Array[Dictionary] = []
	for a in allies:
		if int(a["hp"]) > 0:
			living_allies.append(a)
	if living_allies.is_empty():
		action_busy = false
		_check_battle_end()
		return

	var target := living_allies[randi() % living_allies.size()]
	var en_uid := str(enemy.get("uid", ""))
	if en_uid == "skeleton_mage":
		var elem := "ice" if (_mage_cast_counter % 2 == 0) else "lightning"
		_mage_cast_counter += 1
		var elem_cn := "冰晶箭" if elem == "ice" else "雷霆落击"
		_show_banner("%s 咏唱【%s】攻击 %s！" % [str(enemy["name"]), elem_cn, str(target["name"])])
		await _perform_mage_ranged_spell(enemy, target, elem)
	else:
		_show_banner("%s 扑向 %s！" % [str(enemy["name"]), str(target["name"])])
		await _perform_enemy_melee_strike(enemy, target)

	_p0_s03_enemy_actions_done += 1
	GameState.add_limit(22.0)
	_sync_party_to_gamestate()
	_update_all_ui()
	await get_tree().create_timer(0.22).timeout
	_hide_banner()
	action_busy = false
	_advance_to_next_turn()


func _calc_strike_damage(attacker: Dictionary, defender: Dictionary, mult: float) -> int:
	var base_atk := int(attacker["atk"])
	var def_stat := int(defender["def"])
	var raw_dmg := int(round(maxf(8.0, float(base_atk) * mult - float(def_stat) * 0.45)))
	if bool(defender.get("defending", false)):
		raw_dmg = maxi(4, int(round(float(raw_dmg) * 0.5)))
	return raw_dmg


func _unit_center_pos(unit: Dictionary) -> Vector2:
	var p := unit.get("node") as PaperPuppet2D
	if p == null or not is_instance_valid(p):
		var n := unit.get("node") as Node2D
		return n.global_position + Vector2(0.0, -110.0) if n != null and is_instance_valid(n) else Vector2.ZERO
	return p.get_center_global_pos()


func _unit_head_pos(unit: Dictionary) -> Vector2:
	var p := unit.get("node") as PaperPuppet2D
	if p == null or not is_instance_valid(p):
		var n := unit.get("node") as Node2D
		return n.global_position + Vector2(0.0, -220.0) if n != null and is_instance_valid(n) else Vector2.ZERO
	return p.get_head_global_pos()


func _apply_hit_impact(defender: Dictionary, dmg: int, spark_col: Color, is_heavy: bool, hitstop_sec: float, dir_x: float, trigger_reaction: bool = true, hit_slot: int = -1, text_delay_sec: float = 0.0) -> void:
	defender["hp"] = maxi(0, int(defender["hp"]) - dmg)
	var def_puppet := defender.get("node") as PaperPuppet2D
	var hit_c := _unit_center_pos(defender)
	var head_p := _unit_head_pos(defender)
	var is_enemy_target := (str(defender["side"]) == "enemy")
	var txt_col := Color("#FFF8E6") if is_enemy_target else Color("#FF4D4F")
	var f_kind := "damage_enemy" if is_enemy_target else "damage_ally"

	if _vfx_mgr != null:
		_vfx_mgr.spawn_hit_sparks(hit_c, spark_col, is_heavy, dir_x)
		if hitstop_sec > 0.005:
			_vfx_mgr.trigger_hitstop(hitstop_sec, 0.05)

	_spawn_floating_text(head_p, "-%d" % dmg, txt_col, 42, false, f_kind, text_delay_sec, hit_slot)

	if trigger_reaction:
		if int(defender["hp"]) <= 0:
			if is_enemy_target:
				_handle_enemy_defeat(defender)
			elif def_puppet != null and is_instance_valid(def_puppet):
				def_puppet.play_dissolve_death(0.52)
		elif def_puppet != null and is_instance_valid(def_puppet):
			def_puppet.play_hurt_recoil(dir_x)


func _handle_enemy_defeat(en: Dictionary) -> void:
	if bool(en.get("dissolved", false)):
		return
	en["dissolved"] = true
	_play_sfx("monster_die")
	var ep := en.get("node") as PaperPuppet2D
	if ep != null and is_instance_valid(ep):
		_dissolve_pending_count += 1
		await ep.play_dissolve_death(0.52)
		_dissolve_pending_count = maxi(0, _dissolve_pending_count - 1)


func _perform_hero_normal_attack(attacker: Dictionary, defender: Dictionary) -> void:
	var uid := str(attacker.get("uid", ""))
	var att_p := attacker["node"] as PaperPuppet2D
	var def_p := defender["node"] as PaperPuppet2D
	var hit_c := _unit_center_pos(defender)

	if uid == "lina":
		if att_p != null:
			att_p.play_cast_motion(Color("#F5C760"))
		if _vfx_mgr != null and att_p != null:
			_vfx_mgr.spawn_magic_circle(att_p.global_position, "light", 0.92, 92.0)
		_play_sfx("cast_charge")
		await get_tree().create_timer(0.28).timeout
		_play_sfx("swing_staff")
		var start_p := _unit_center_pos(attacker) + Vector2(-38.0, -24.0)
		if _vfx_mgr != null:
			await _vfx_mgr.launch_magic_projectile(start_p, hit_c, Color("#F5C760"), Color("#FFFCE6"), 0.25)
		else:
			await get_tree().create_timer(0.25).timeout
		var raw_dmg := _calc_strike_damage(attacker, defender, 1.0)
		_play_sfx("hit_enemy")
		_apply_hit_impact(defender, raw_dmg, Color("#FFE28A"), false, 0.055, -1.0, true)
		await get_tree().create_timer(0.26).timeout
		return

	var raw_dmg := _calc_strike_damage(attacker, defender, 1.0)
	if att_p != null and def_p != null:
		att_p.play_lunge_attack(def_p.global_position, 0.24)
		await att_p.attack_hit_peak
	else:
		await get_tree().create_timer(0.21).timeout

	if uid == "aren":
		var dmg1 := int(floor(float(raw_dmg) * 0.48))
		var dmg2 := raw_dmg - dmg1
		_play_sfx("swing_sword_1")
		_play_sfx("hit_slash")
		if _vfx_mgr != null:
			_vfx_mgr.spawn_slash_trail(hit_c + Vector2(18.0, -8.0), false, Color("#7AE5C2"), -26.0, 128.0, 0.22)
		_apply_hit_impact(defender, dmg1, Color("#FFE28A"), false, 0.0, -1.0, false, 0, 0.0)
		if def_p != null:
			def_p.play_hurt_recoil(-1.0)

		await get_tree().create_timer(0.11).timeout
		_play_sfx("swing_sword_2")
		_play_sfx("hit_enemy")
		if _vfx_mgr != null:
			_vfx_mgr.spawn_slash_trail(hit_c + Vector2(12.0, 4.0), false, Color("#FFD166"), 20.0, 140.0, 0.24)
		_apply_hit_impact(defender, dmg2, Color("#FFD166"), true, 0.060, -1.0, true, 1, 0.05)
		await get_tree().create_timer(0.24).timeout
	elif uid == "baron":
		_play_sfx("swing_heavy")
		_play_sfx("hit_heavy")
		if _vfx_mgr != null:
			_vfx_mgr.spawn_slash_trail(hit_c + Vector2(20.0, -12.0), false, Color("#FFB347"), -62.0, 148.0, 0.26)
		_trigger_camera_shake(9.0, 0.20)
		_apply_hit_impact(defender, raw_dmg, Color("#FF9E2C"), true, 0.065, -1.0, true)
		await get_tree().create_timer(0.34).timeout
	else:
		_play_sfx("hit_enemy")
		_apply_hit_impact(defender, raw_dmg, Color("#FFD166"), false, 0.055, -1.0, true)
		await get_tree().create_timer(0.34).timeout


func _perform_hero_offensive_skill(attacker: Dictionary, defender: Dictionary) -> void:
	var uid := str(attacker.get("uid", ""))
	var att_p := attacker["node"] as PaperPuppet2D
	var def_p := defender["node"] as PaperPuppet2D
	var hit_c := _unit_center_pos(defender)
	var elem := "wind" if uid == "aren" else "fire"
	var mult := 1.85 if uid == "aren" else 1.60

	if _vfx_mgr != null and att_p != null:
		_vfx_mgr.spawn_magic_circle(att_p.global_position, elem, 1.15, 118.0)
	_play_sfx("cast_charge")
	await get_tree().create_timer(0.14).timeout

	var raw_dmg := _calc_strike_damage(attacker, defender, mult)
	if att_p != null and def_p != null:
		att_p.play_lunge_attack(def_p.global_position, 0.38 if uid == "aren" else 0.28)
		await att_p.attack_hit_peak
	else:
		await get_tree().create_timer(0.21).timeout

	if uid == "aren":
		var d1 := raw_dmg / 3
		var d2 := raw_dmg / 3
		var d3 := raw_dmg - d1 - d2

		_play_sfx("swing_sword_1")
		_play_sfx("hit_slash")
		if _vfx_mgr != null:
			_vfx_mgr.spawn_slash_trail(hit_c + Vector2(16.0, -8.0), false, Color("#47B89A"), -28.0, 138.0, 0.24)
		_apply_hit_impact(defender, d1, Color("#8CE9B8"), false, 0.0, -1.0, false, 0, 0.0)
		if def_p != null:
			def_p.play_hurt_recoil(-1.0)

		await get_tree().create_timer(0.14).timeout
		_play_sfx("swing_sword_2")
		_play_sfx("magic_wind")
		if _vfx_mgr != null:
			_vfx_mgr.spawn_slash_trail(hit_c + Vector2(12.0, 4.0), false, Color("#A8F5D4"), 24.0, 146.0, 0.24)
			if def_p != null:
				_vfx_mgr.spawn_elemental_hit("wind", def_p.global_position)
		_apply_hit_impact(defender, d2, Color("#F5E28C"), false, 0.0, -1.0, false, 1, 0.04)

		await get_tree().create_timer(0.16).timeout
		_play_sfx("hit_crit")
		if _vfx_mgr != null:
			_vfx_mgr.spawn_slash_trail(hit_c + Vector2(6.0, -2.0), false, Color("#F5E28C"), -8.0, 160.0, 0.26)
		_trigger_camera_shake(11.0, 0.22)
		_apply_hit_impact(defender, d3, Color("#47B89A"), true, 0.065, -1.0, true, 2, 0.08)
	else:
		# Baron: 铁卫震击 (Fire slam + bastion shield stance)
		_play_sfx("swing_heavy")
		_play_sfx("magic_fire")
		_play_sfx("hit_heavy")
		if _vfx_mgr != null:
			_vfx_mgr.spawn_slash_trail(hit_c + Vector2(16.0, -14.0), false, Color("#E84E27"), -75.0, 158.0, 0.28)
			if def_p != null:
				_vfx_mgr.spawn_elemental_hit("fire", def_p.global_position)
		_trigger_camera_shake(14.0, 0.26)
		_apply_hit_impact(defender, raw_dmg, Color("#FFC44D"), true, 0.070, -1.0, true)
		await get_tree().create_timer(0.18).timeout
		_play_sfx("defend_guard")
		_spawn_floating_text(_unit_head_pos(attacker), "铁卫防御", Color("#F5C760"), 30, false, "mp")

	await get_tree().create_timer(0.32).timeout


func _perform_lina_heal_skill(caster: Dictionary) -> void:
	var caster_p := caster["node"] as PaperPuppet2D
	if _vfx_mgr != null and caster_p != null:
		_vfx_mgr.spawn_magic_circle(caster_p.global_position, "light", 1.25, 118.0)
	_play_sfx("cast_charge")
	if caster_p != null:
		caster_p.play_cast_motion(Color("#FFE875"))

	await get_tree().create_timer(0.45).timeout
	_play_sfx("magic_light")
	_play_sfx("heal_chime")

	var heal_idx := 0
	for a in allies:
		if int(a["hp"]) > 0:
			var heal_amt := 75
			a["hp"] = mini(int(a["max_hp"]), int(a["hp"]) + heal_amt)
			var ap := a["node"] as PaperPuppet2D
			if _vfx_mgr != null and ap != null:
				_vfx_mgr.spawn_elemental_hit("light", ap.global_position)
				_vfx_mgr.spawn_heal_motes(ap.global_position)
			_spawn_floating_text(_unit_head_pos(a), "+%d" % heal_amt, Color("#38B04A"), 40, false, "heal", float(heal_idx) * 0.08, heal_idx)
			heal_idx += 1

	await get_tree().create_timer(0.48).timeout


func _perform_mage_ranged_spell(enemy: Dictionary, defender: Dictionary, elem_tag: String) -> void:
	var att_p := enemy["node"] as PaperPuppet2D
	var def_p := defender["node"] as PaperPuppet2D
	var hit_c := _unit_center_pos(defender)
	if att_p != null:
		att_p.play_cast_motion(Color("#9B6BFF"))
	if _vfx_mgr != null and att_p != null:
		_vfx_mgr.spawn_magic_circle(att_p.global_position, "dark", 1.05, 108.0)
	_play_sfx("cast_charge")

	await get_tree().create_timer(0.28).timeout
	var main_c := Color("#4AB8F2") if elem_tag == "ice" else Color("#9B6BFF")
	var acc_c := Color("#E6FAFF") if elem_tag == "ice" else Color("#FFE85C")
	var start_p := _unit_center_pos(enemy) + Vector2(36.0, -24.0)
	if _vfx_mgr != null:
		await _vfx_mgr.launch_magic_projectile(start_p, hit_c, main_c, acc_c, 0.25)
	else:
		await get_tree().create_timer(0.25).timeout

	var raw_dmg := _calc_strike_damage(enemy, defender, 1.0)
	if _vfx_mgr != null and def_p != null:
		_vfx_mgr.spawn_elemental_hit(elem_tag, def_p.global_position)
	_play_sfx("magic_" + elem_tag)
	_play_sfx("block_clink" if bool(defender.get("defending", false)) else "hit_enemy")
	_apply_hit_impact(defender, raw_dmg, acc_c, false, 0.055, 1.0, true)
	await get_tree().create_timer(0.28).timeout


func _perform_enemy_melee_strike(enemy: Dictionary, defender: Dictionary) -> void:
	var att_p := enemy["node"] as PaperPuppet2D
	var def_p := defender["node"] as PaperPuppet2D
	var uid := str(enemy.get("uid", ""))
	var hit_c := _unit_center_pos(defender)

	if att_p != null and def_p != null:
		att_p.play_lunge_attack(def_p.global_position, 0.24)
		await att_p.attack_hit_peak
	else:
		await get_tree().create_timer(0.21).timeout

	var raw_dmg := _calc_strike_damage(enemy, defender, 1.0)
	var is_defending := bool(defender.get("defending", false))
	var spark_col := Color("#56E390") if ("slime" in uid) else Color("#D93848")

	if "slime" in uid:
		_play_sfx("monster_slime_atk")
	else:
		_play_sfx("swing_sword_1")
		if _vfx_mgr != null:
			_vfx_mgr.spawn_slash_trail(hit_c + Vector2(-16.0, -6.0), true, Color("#D93848"), -24.0, 126.0, 0.22)
	_play_sfx("block_clink" if is_defending else "hit_enemy")
	_apply_hit_impact(defender, raw_dmg, spark_col, false, 0.055 if not ("slime" in uid) else 0.048, 1.0, true)
	await get_tree().create_timer(0.34).timeout


func _spawn_floating_text(world_pos: Vector2, text: String, col: Color, font_size: int = 42, is_crit: bool = false, kind: String = "", delay_sec: float = 0.0, hit_slot: int = -1) -> void:
	if _float_layer == null:
		return
	var resolved_kind := kind
	if resolved_kind.is_empty():
		if "MISS" in text.to_upper():
			resolved_kind = "miss"
		elif is_crit or "CRIT" in text.to_upper() or "暴击" in text:
			resolved_kind = "crit"
		elif "MP" in text:
			resolved_kind = "mp"
		elif text.begins_with("+"):
			resolved_kind = "heal"
		else:
			resolved_kind = "damage_enemy"

	var display_text := text
	var display_col := col
	var final_size := font_size
	var outline_w := 9

	match resolved_kind:
		"crit":
			is_crit = true
			if not display_text.begins_with("暴击"):
				display_text = "暴击 " + display_text
			final_size = int(round(float(maxi(font_size, 40)) * 1.36))
			display_col = Color("#FFB703")
			outline_w = 11
		"heal":
			display_col = Color("#38B04A")
			final_size = maxi(font_size, 40)
		"mp":
			display_col = Color("#4EA8DE")
			final_size = maxi(font_size, 36)
		"miss":
			display_text = "MISS"
			display_col = Color("#F1F5F9")
			final_size = maxi(font_size, 40)
		"damage_ally":
			display_col = Color("#FF4D4F")
			final_size = maxi(font_size, 42)
		_:
			display_col = col if col != Color.BLACK else Color("#FFF8E6")
			final_size = maxi(font_size, 42)

	var now_ms := Time.get_ticks_msec()
	var pruned: Array[Dictionary] = []
	for rec in _recent_float_spawns:
		if now_ms - int(rec.get("spawn_ms", 0)) < 1100:
			pruned.append(rec)
	_recent_float_spawns = pruned

	var sc := _get_ui_scale()
	var text_sc := lerpf(1.0, sc, 0.85)
	var vp_size := _get_viewport_size_safe()
	var raw_screen := _world_to_canvas(world_pos)

	var fan_presets: Array[Vector2] = [
		Vector2(-54.0, 8.0),
		Vector2(58.0, -30.0),
		Vector2(-10.0, -70.0),
		Vector2(82.0, -68.0),
	]
	var slot_off := Vector2.ZERO
	if hit_slot >= 0:
		slot_off = fan_presets[hit_slot % fan_presets.size()] * text_sc
	else:
		slot_off = Vector2(randf_range(-18.0, 18.0), randf_range(-10.0, 10.0)) * text_sc

	var anchor := raw_screen + slot_off
	var min_sep_x := 142.0 * text_sc
	var min_sep_y := 50.0 * text_sc
	var near_simultaneous_cnt := 0

	for _pass in range(6):
		var bumped := false
		for rec in _recent_float_spawns:
			var prev_pt: Vector2 = rec.get("center", Vector2(-9999.0, -9999.0))
			var dx := anchor.x - prev_pt.x
			var dy := anchor.y - prev_pt.y
			if absf(dx) < min_sep_x and absf(dy) < min_sep_y:
				if _pass == 0 and absf(float(now_ms - int(rec.get("spawn_ms", 0)))) < 55.0:
					near_simultaneous_cnt += 1
				var push_dir := 1.0 if (_recent_float_spawns.size() % 2 == 0) else -1.0
				if absf(dy) < min_sep_y * 0.7:
					anchor.y = prev_pt.y - min_sep_y * 1.06
				else:
					anchor.x = prev_pt.x + push_dir * min_sep_x * 1.04
				bumped = true
				break
		if not bumped:
			break

	anchor.x = clampf(anchor.x, 180.0 * text_sc, vp_size.x - 180.0 * text_sc)
	anchor.y = clampf(anchor.y, 110.0 * text_sc, vp_size.y - 160.0 * text_sc)

	var eff_delay := maxf(0.0, delay_sec)
	if eff_delay <= 0.001 and near_simultaneous_cnt > 0:
		eff_delay = float(near_simultaneous_cnt) * 0.085

	_recent_float_spawns.append({
		"center": anchor,
		"spawn_ms": now_ms + int(round(eff_delay * 1000.0)),
	})

	var box_w := 340.0
	var box_h := 86.0
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.position = anchor - Vector2(box_w * 0.5, box_h * 0.5)
	holder.custom_minimum_size = Vector2(box_w, box_h)
	holder.size = Vector2(box_w, box_h)
	holder.pivot_offset = Vector2(box_w * 0.5, box_h * 0.5)
	holder.scale = Vector2(0.45, 0.45) * text_sc
	holder.modulate.a = 0.0
	_float_layer.add_child(holder)

	var shadow_lbl := Label.new()
	shadow_lbl.theme_type_variation = &"PopupNumberLabel"
	shadow_lbl.text = display_text
	shadow_lbl.position = Vector2(3.0, 4.0)
	shadow_lbl.size = Vector2(box_w, box_h)
	shadow_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shadow_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	shadow_lbl.add_theme_font_size_override("font_size", final_size)
	shadow_lbl.add_theme_color_override("font_color", Color(0.08, 0.05, 0.04, 0.72))
	shadow_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.04, 0.72))
	shadow_lbl.add_theme_constant_override("outline_size", outline_w + 2)
	shadow_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(shadow_lbl)

	var lbl := Label.new()
	lbl.theme_type_variation = &"PopupNumberLabel"
	lbl.text = display_text
	lbl.position = Vector2.ZERO
	lbl.size = Vector2(box_w, box_h)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", final_size)
	lbl.add_theme_color_override("font_color", display_col)
	lbl.add_theme_color_override("font_outline_color", Color("#2A1E1B"))
	lbl.add_theme_constant_override("outline_size", outline_w)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(lbl)

	var base_y := holder.position.y
	var peak_scale := Vector2(1.30, 1.30) * text_sc if is_crit else Vector2(1.18, 1.18) * text_sc
	var rest_scale := Vector2.ONE * text_sc

	var tw := create_tween()
	if eff_delay > 0.005:
		tw.tween_interval(eff_delay)
	tw.tween_property(holder, "modulate:a", 1.0, 0.08)
	tw.parallel().tween_property(holder, "scale", peak_scale, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(holder, "position:y", base_y - (56.0 if is_crit else 46.0), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(holder, "scale", rest_scale, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(holder, "position:y", base_y - (42.0 if is_crit else 34.0), 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(holder, "position:y", base_y - 68.0, 0.54).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(holder, "modulate:a", 0.0, 0.32).set_delay(0.24)
	tw.finished.connect(holder.queue_free)


func play_skill_banner(unit_name: String, skill_name: String, element_tag: String = "", is_limit: bool = false) -> void:
	_hide_banner()
	if not is_limit and not battle_over:
		_set_combat_hud_panels_visible(true)
	if _skill_banner_overlay != null and is_instance_valid(_skill_banner_overlay):
		_skill_banner_overlay.play_banner(skill_name, element_tag, is_limit)
		return
	_play_sfx("limit_burst" if is_limit else "skill_scroll")
	_show_banner("%s · 【%s】" % [unit_name, skill_name])


func _play_skill_banner_await(unit_name: String, skill_name: String, element_tag: String = "", is_limit: bool = false) -> void:
	_hide_banner()
	if is_limit:
		_set_combat_hud_panels_visible(false)
	if _skill_banner_overlay != null and is_instance_valid(_skill_banner_overlay):
		await _skill_banner_overlay.play_banner(skill_name, element_tag, is_limit)
		if is_limit and not battle_over and not _victory_ceremony_active:
			_set_combat_hud_panels_visible(true)
		return
	play_skill_banner(unit_name, skill_name, element_tag, is_limit)
	if is_limit and not battle_over and not _victory_ceremony_active:
		_set_combat_hud_panels_visible(true)


func preview_skill_banner(skill_name: String, element_tag: String = "wind", is_limit: bool = false, frozen_progress: float = -1.0) -> void:
	_hide_banner()
	_set_combat_hud_panels_visible(not is_limit)
	if _skill_banner_overlay != null and is_instance_valid(_skill_banner_overlay):
		_skill_banner_overlay.preview_banner(skill_name, element_tag, is_limit, frozen_progress)


func _set_combat_hud_panels_visible(vis: bool) -> void:
	if _turn_anchor != null:
		_turn_anchor.visible = vis
	if _cmd_panel != null:
		_cmd_panel.visible = vis
	if _status_panel != null:
		_status_panel.visible = vis
	if _audio_hint_btn != null:
		_audio_hint_btn.visible = vis


func _show_banner(msg: String) -> void:
	if _banner_panel != null and _banner_label != null:
		var sc := _get_ui_scale()
		_banner_label.text = msg
		_banner_label.add_theme_color_override("font_color", Color("#5E3415"))
		_banner_panel.modulate.a = 1.0
		_banner_panel.pivot_offset = _banner_panel.size * 0.5
		_banner_panel.scale = Vector2.ONE * sc
		_banner_panel.visible = true


func _hide_banner() -> void:
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
		_banner_tween = null
	if _banner_panel != null:
		_banner_panel.visible = false


func _sync_party_to_gamestate() -> void:
	for a in allies:
		var ref: Dictionary = a["party_ref"]
		ref["hp"] = int(a["hp"])
		ref["mp"] = int(a["mp"])


func _check_battle_end() -> bool:
	var any_enemy := _has_living_enemy()
	if not any_enemy:
		if not battle_over and not _victory_ceremony_active:
			_victory_ceremony_active = true
			awaiting_player_input = false
			_exit_interactive_menus()
			_run_victory_ceremony()
		return true

	var any_ally := false
	for a in allies:
		if int(a["hp"]) > 0:
			any_ally = true
			break
	if not any_ally:
		if not battle_over:
			_show_settlement(false)
		return true
	return false


func _has_living_enemy() -> bool:
	for e in enemies:
		if int(e.get("hp", 0)) > 0:
			return true
	return false


func _run_victory_ceremony() -> void:
	_victory_ceremony_active = true
	awaiting_player_input = false
	action_busy = true
	_exit_interactive_menus()

	var wait_elapsed := 0.0
	while _dissolve_pending_count > 0 and wait_elapsed < 1.25 and is_inside_tree():
		await get_tree().process_frame
		wait_elapsed += get_process_delta_time()
	if is_inside_tree():
		await get_tree().create_timer(0.24).timeout
	if not is_inside_tree():
		return

	_set_combat_hud_panels_visible(false)
	_hide_banner()
	if _opening_hint_panel != null:
		_opening_hint_panel.visible = false
	if _skill_banner_overlay != null and is_instance_valid(_skill_banner_overlay):
		_skill_banner_overlay.hide_banner()

	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_bgm"):
		am.call("play_bgm", "victory", 0.35, false)

	for a in allies:
		if int(a.get("hp", 0)) <= 0:
			continue
		var ap := a.get("node") as PaperPuppet2D
		if ap != null and is_instance_valid(ap):
			ap.play_guard_stance(false)
			ap.play_victory_pose()

	await get_tree().create_timer(0.82).timeout
	if not is_inside_tree():
		return
	_play_sfx("level_up")
	action_busy = false
	_show_settlement(true, true)


func _show_settlement(victory: bool, from_ceremony: bool = false) -> void:
	_victory_ceremony_active = false
	battle_over = true
	awaiting_player_input = false
	_exit_interactive_menus()
	_set_combat_hud_panels_visible(false)
	if _opening_hint_panel != null:
		_opening_hint_panel.visible = false
	_hide_banner()
	if _skill_banner_overlay != null and is_instance_valid(_skill_banner_overlay):
		_skill_banner_overlay.hide_banner()

	var am := get_node_or_null("/root/AudioManager")
	if victory:
		if not from_ceremony:
			if am != null and am.has_method("play_bgm"):
				am.call("play_bgm", "victory", 0.35, false)
			_play_sfx("level_up")
	else:
		if am != null and am.has_method("play_bgm"):
			am.call("play_bgm", "game_over", 0.35, false)

	for ch in _result_portraits_hbox.get_children():
		ch.queue_free()
	for ch in _result_rewards_vbox.get_children():
		ch.queue_free()

	for ally in allies:
		var uid := str(ally["uid"])
		var hp := int(ally["hp"])
		var max_hp := int(ally["max_hp"])
		var col := VBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_theme_constant_override("separation", 4)
		_result_portraits_hbox.add_child(col)

		var p_frame := PanelContainer.new()
		p_frame.theme_type_variation = &"PortraitFramePanel"
		p_frame.custom_minimum_size = Vector2(60.0, 60.0)
		p_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(p_frame)

		var p_tex := TextureRect.new()
		p_tex.custom_minimum_size = Vector2(52.0, 52.0)
		p_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		p_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		p_tex.texture = _load_tex_safe(PORTRAITS_2D_DIR + uid + "_0.png")
		if not victory or hp <= 0:
			p_tex.modulate = Color(0.55, 0.50, 0.48, 0.85)
			p_frame.modulate = Color(0.75, 0.65, 0.62, 0.90)
		p_frame.add_child(p_tex)

		var n_lbl := Label.new()
		n_lbl.text = str(ally["name"])
		n_lbl.theme_type_variation = &"TitleLabel"
		n_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n_lbl.add_theme_font_size_override("font_size", 18)
		col.add_child(n_lbl)

		var s_lbl := Label.new()
		s_lbl.theme_type_variation = &"NumericLabel"
		s_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s_lbl.add_theme_font_size_override("font_size", 15)
		if victory and hp > 0:
			s_lbl.text = "HP %d/%d" % [hp, max_hp]
			s_lbl.add_theme_color_override("font_color", Color("#227638"))
		else:
			s_lbl.text = "无法战斗"
			s_lbl.add_theme_color_override("font_color", Color("#A82424"))
		col.add_child(s_lbl)

	if victory:
		GameState.battles_won += 1
		_result_title.text = "★  战斗胜利  ★"
		_result_title.add_theme_color_override("font_color", Color("#8A4506"))

		_add_settlement_reward_row("icon_limit.png", "获得经验值", "+120 EXP", Color("#227638"))
		_add_settlement_reward_row("icon_skill.png", "晨风金币", "+85 G", Color("#9A5B0B"))
		_add_settlement_reward_row("icon_item.png", "获得道具", "治疗草药 ×1", Color("#8E2820"))

		var enc_id := _get_encounter_id()
		if enc_id == "p0_s03_grassland":
			_result_body.text = "击退北门草原逆流魔物，小队正准备查验草坡上的异变痕迹……"
			# Keep button text distinct from Plan A completion modal's '返回晨风镇自由漫步'
			_result_confirm_btn.text = "查看战后剧情 [Enter]"
		else:
			_result_body.text = "击退北门草原魔物，全队整装准备返回晨风镇向莫里斯复命。"
			_result_confirm_btn.text = "返回晨风镇 [Enter]"
		_result_body.add_theme_color_override("font_color", Color("#5B432C"))
		_result_retry_btn.visible = false
		_result_confirm_btn.theme_type_variation = &"LimitReadyButton"
		_result_buttons = [_result_confirm_btn]
		_result_cmd_idx = 0
	else:
		_result_title.text = "战斗失败……"
		_result_title.add_theme_color_override("font_color", Color("#9E2222"))
		_result_body.text = "我方全员失去战斗能力，魔物暂时守住了草原要道。\n你可以重新挑战，或暂且撤回晨风镇休整。"
		_result_body.add_theme_color_override("font_color", Color("#4A2F27"))
		_result_retry_btn.visible = true
		_result_confirm_btn.text = "撤回晨风镇"
		_result_confirm_btn.theme_type_variation = &"CommandButton"
		_result_buttons = [_result_retry_btn, _result_confirm_btn]
		_result_cmd_idx = 0

	var sc := _get_ui_scale()
	var vp_sz := _get_viewport_size_safe()
	_result_panel.anchor_left = 0.0
	_result_panel.anchor_right = 0.0
	_result_panel.anchor_top = 0.0
	_result_panel.anchor_bottom = 0.0
	var rmin := _result_panel.get_combined_minimum_size()
	var rsz := Vector2(clampf(maxf(670.0, rmin.x), 670.0, 740.0), clampf(rmin.y, 440.0, 500.0))
	_result_panel.size = rsz
	_result_panel.position = Vector2(roundf((vp_sz.x - rsz.x) * 0.31), roundf((vp_sz.y - rsz.y) * 0.5))
	_result_panel.pivot_offset = rsz * 0.5
	_result_dimmer.visible = true
	_result_panel.visible = true
	_cursor_pos_initialized = false
	_result_panel.scale = Vector2(0.90, 0.90) * sc
	_result_panel.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_result_panel, "scale", Vector2.ONE * sc, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_result_panel, "modulate:a", 1.0, 0.18)

	battle_finished.emit(victory)


func _add_settlement_reward_row(icon_file: String, label_text: String, val_text: String, val_color: Color) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.custom_minimum_size = Vector2(400.0, 30.0)
	_result_rewards_vbox.add_child(row)

	var ic := TextureRect.new()
	ic.custom_minimum_size = Vector2(24.0, 24.0)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture = _load_tex_safe(KIT_DIR + icon_file)
	row.add_child(ic)

	var key_lbl := Label.new()
	key_lbl.text = label_text
	key_lbl.custom_minimum_size = Vector2(160.0, 0.0)
	key_lbl.add_theme_font_size_override("font_size", 20)
	key_lbl.add_theme_color_override("font_color", Color("#2A1E1B"))
	row.add_child(key_lbl)

	var val_lbl := Label.new()
	val_lbl.text = val_text
	val_lbl.theme_type_variation = &"NumericLabel"
	val_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.add_theme_font_size_override("font_size", 20)
	val_lbl.add_theme_color_override("font_color", val_color)
	row.add_child(val_lbl)


func _set_result_cursor_idx(idx: int) -> void:
	if _result_buttons.is_empty():
		return
	var clamped := clampi(idx, 0, _result_buttons.size() - 1)
	if _result_cmd_idx != clamped:
		_result_cmd_idx = clamped
		_play_sfx("cursor_move")


func _input(event: InputEvent) -> void:
	if _opening_sweep_active:
		var ev_k := event as InputEventKey
		var ev_m := event as InputEventMouseButton
		if (ev_k != null and ev_k.pressed and not ev_k.echo) or (ev_m != null and ev_m.pressed):
			skip_opening_sweep()
			get_viewport().set_input_as_handled()
		return
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_M:
		_toggle_audio_settings_overlay()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _opening_sweep_active or _victory_ceremony_active or _is_audio_overlay_open():
		return

	if _comp_panel != null and _comp_panel.visible:
		if event.is_action_pressed("move_left") or event.is_action_pressed("ui_left") or event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
			_set_comp_cursor_idx(posmod(_comp_cmd_idx - 1, _comp_buttons.size()))
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("move_right") or event.is_action_pressed("ui_right") or event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
			_set_comp_cursor_idx(posmod(_comp_cmd_idx + 1, _comp_buttons.size()))
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
			_play_sfx("confirm")
			if _comp_cmd_idx == 1:
				_on_retry_battle()
			else:
				_return_to_town_free_roam()
			get_viewport().set_input_as_handled()
		return

	if battle_over and _result_panel != null and _result_panel.visible:
		if event.is_action_pressed("move_left") or event.is_action_pressed("ui_left") or event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
			if _result_buttons.size() > 1:
				_set_result_cursor_idx(posmod(_result_cmd_idx - 1, _result_buttons.size()))
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("move_right") or event.is_action_pressed("ui_right") or event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
			if _result_buttons.size() > 1:
				_set_result_cursor_idx(posmod(_result_cmd_idx + 1, _result_buttons.size()))
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
			_play_sfx("confirm")
			if _result_buttons.size() > 1 and _result_cmd_idx == 0 and _result_retry_btn.visible:
				_on_retry_battle()
			else:
				confirm_return_to_town()
			get_viewport().set_input_as_handled()
		return

	if not awaiting_player_input or action_busy or battle_over:
		return

	var ev_key := event as InputEventKey
	var ev_mb := event as InputEventMouseButton
	var is_cancel: bool = (
		event.is_action_pressed("ui_cancel")
		or (ev_key != null and ev_key.pressed and not ev_key.echo and ev_key.keycode == KEY_ESCAPE)
		or (ev_mb != null and ev_mb.pressed and ev_mb.button_index == MOUSE_BUTTON_RIGHT)
	)

	match _menu_state:
		MenuState.MAIN_CMD:
			if event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
				_main_cmd_idx = posmod(_main_cmd_idx - 1, _main_cmd_buttons.size())
				_play_sfx("cursor_move")
				get_viewport().set_input_as_handled()
			elif event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
				_main_cmd_idx = posmod(_main_cmd_idx + 1, _main_cmd_buttons.size())
				_play_sfx("cursor_move")
				get_viewport().set_input_as_handled()
			elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
				var btn := _main_cmd_buttons[_main_cmd_idx]
				if btn.disabled:
					_play_sfx("invalid")
					_nudge_button_invalid(btn)
				else:
					btn.pressed.emit()
				get_viewport().set_input_as_handled()

		MenuState.SUB_SKILL, MenuState.SUB_ITEM:
			if is_cancel:
				_play_sfx("cancel")
				_clear_sub_cmds()
				_menu_state = MenuState.MAIN_CMD
				_cursor_pos_initialized = false
				get_viewport().set_input_as_handled()
			elif event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
				if not _sub_cmd_buttons.is_empty():
					_sub_cmd_idx = posmod(_sub_cmd_idx - 1, _sub_cmd_buttons.size())
					_play_sfx("cursor_move")
					if _menu_state == MenuState.SUB_ITEM:
						_update_sub_item_hint()
				get_viewport().set_input_as_handled()
			elif event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
				if not _sub_cmd_buttons.is_empty():
					_sub_cmd_idx = posmod(_sub_cmd_idx + 1, _sub_cmd_buttons.size())
					_play_sfx("cursor_move")
					if _menu_state == MenuState.SUB_ITEM:
						_update_sub_item_hint()
				get_viewport().set_input_as_handled()
			elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
				if not _sub_cmd_buttons.is_empty():
					var btn := _sub_cmd_buttons[_sub_cmd_idx]
					if btn.disabled:
						_play_sfx("invalid")
						_nudge_button_invalid(btn)
					else:
						btn.pressed.emit()
				get_viewport().set_input_as_handled()

		MenuState.SELECT_TARGET:
			if is_cancel:
				_cancel_target_select()
				get_viewport().set_input_as_handled()
			elif event.is_action_pressed("move_left") or event.is_action_pressed("ui_left") or event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
				_step_target(-1)
				get_viewport().set_input_as_handled()
			elif event.is_action_pressed("move_right") or event.is_action_pressed("ui_right") or event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
				_step_target(1)
				get_viewport().set_input_as_handled()
			elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
				_play_sfx("confirm")
				_confirm_pending_target_action()
				get_viewport().set_input_as_handled()
			elif event is InputEventMouseMotion:
				var hit := _pick_target_at_screen_pos((event as InputEventMouseMotion).position)
				if hit >= 0:
					var cur := selected_enemy_idx if _target_scope == TargetScope.ENEMY_SINGLE else selected_ally_idx
					if hit != cur:
						if _target_scope == TargetScope.ENEMY_SINGLE:
							selected_enemy_idx = hit
						else:
							selected_ally_idx = hit
						_play_sfx("cursor_move")
						_refresh_target_nameplate_and_highlight()
			elif ev_mb != null and ev_mb.pressed and ev_mb.button_index == MOUSE_BUTTON_LEFT:
				var hit := _pick_target_at_screen_pos(ev_mb.position)
				if hit >= 0:
					if _target_scope == TargetScope.ENEMY_SINGLE:
						selected_enemy_idx = hit
					else:
						selected_ally_idx = hit
					_refresh_target_nameplate_and_highlight()
					_play_sfx("confirm")
					_confirm_pending_target_action()
					get_viewport().set_input_as_handled()


func confirm_return_to_town() -> void:
	if not battle_over:
		return
	var enc_id := _get_encounter_id()
	var is_victory := not _has_living_enemy()
	if is_victory and enc_id == "p0_s03_grassland":
		if _p0_s03_post_started:
			return
		_p0_s03_post_started = true
		if _result_dimmer != null:
			_result_dimmer.visible = false
		if _result_panel != null:
			_result_panel.visible = false
		_set_combat_hud_panels_visible(false)
		if _story_dialogue_runner != null:
			_story_dialogue_runner.call("start_scene", "P0_S03", "P0_S03_019")
		else:
			_show_plan_a_completion_modal()
		return

	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		if am.has_method("play_bgm"):
			am.call("play_bgm", "town", 0.90, true)
		if am.has_method("set_ambient_mode"):
			am.call("set_ambient_mode", "town", 0.90)
	GameState.town_spawn_mode = "north_return"
	GameState.restore_party_for_retry()
	GameState.transition_to_scene(_get_town_2d_scene_path())


func _on_retry_battle() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		if am.has_method("play_bgm"):
			am.call("play_bgm", "battle_normal", 0.55, false)
		if am.has_method("set_ambient_mode"):
			am.call("set_ambient_mode", "field", 0.55)
	GameState.restore_party_for_retry()
	GameState.limit_gauge = 0.0
	GameState.transition_to_scene(_get_battle_2d_scene_path())


func _init_story_battle_dialogue_systems() -> void:
	if _get_encounter_id() != "p0_s03_grassland":
		return
	if ResourceLoader.exists(EVENT_CG_OVERLAY_PATH):
		var cg_scr := ResourceLoader.load(EVENT_CG_OVERLAY_PATH) as Script
		if cg_scr != null:
			var cg_inst: Variant = cg_scr.new()
			if cg_inst is CanvasLayer:
				_story_cg_overlay = cg_inst as CanvasLayer
				_story_cg_overlay.name = "EventCgOverlay"
				add_child(_story_cg_overlay)
				if _story_cg_overlay.has_signal("cg_hud_toggled"):
					_story_cg_overlay.connect("cg_hud_toggled", Callable(self, "_on_story_battle_cg_hud_toggled"))

	if _hud_layer != null and ResourceLoader.exists(FF9_SPEECH_BUBBLE_PATH):
		var sb_scr := ResourceLoader.load(FF9_SPEECH_BUBBLE_PATH) as Script
		if sb_scr != null:
			var sb_inst: Variant = sb_scr.new()
			if sb_inst is Control:
				_story_speech_bubble = sb_inst as Control
				_story_speech_bubble.name = "StoryFF9SpeechBubble"
				_hud_layer.add_child(_story_speech_bubble)

	if ResourceLoader.exists(DIALOGUE_RUNNER_PATH):
		var dr_scr := ResourceLoader.load(DIALOGUE_RUNNER_PATH) as Script
		if dr_scr != null:
			var dr_inst: Variant = dr_scr.new()
			if dr_inst is CanvasLayer:
				_story_dialogue_runner = dr_inst as CanvasLayer
				_story_dialogue_runner.name = "DialogueRunner"
				add_child(_story_dialogue_runner)
				if _story_dialogue_runner.has_method("bind_speech_bubble") and _story_speech_bubble != null:
					_story_dialogue_runner.call("bind_speech_bubble", _story_speech_bubble)
				if _story_dialogue_runner.has_method("bind_cg_overlay") and _story_cg_overlay != null:
					_story_dialogue_runner.call("bind_cg_overlay", _story_cg_overlay)
				var actor_map: Dictionary = {}
				var aren_node: Node2D = null
				for a in allies:
					var uid := str(a.get("uid", ""))
					var n := a.get("node") as Node2D
					if not uid.is_empty() and n != null:
						actor_map[uid] = n
						if uid == "aren":
							aren_node = n
				for en in enemies:
					var euid := str(en.get("uid", ""))
					var enode := en.get("node") as Node2D
					if not euid.is_empty() and enode != null:
						actor_map[euid] = enode
				if _story_dialogue_runner.has_method("bind_actors"):
					_story_dialogue_runner.call("bind_actors", actor_map, battle_cam, aren_node)
				if _story_dialogue_runner.has_signal("paused_at_stop_node"):
					_story_dialogue_runner.connect("paused_at_stop_node", Callable(self, "_on_story_battle_paused"))
				if _story_dialogue_runner.has_signal("scene_completed"):
					_story_dialogue_runner.connect("scene_completed", Callable(self, "_on_story_battle_completed"))
				if _story_dialogue_runner.has_signal("cg_state_changed"):
					_story_dialogue_runner.connect("cg_state_changed", Callable(self, "_on_story_battle_cg_state_changed"))


func _on_story_battle_cg_state_changed(cg_id: String, active: bool) -> void:
	if active and not cg_id.is_empty():
		GameState.unlock_cg(cg_id)


func _on_story_battle_cg_hud_toggled(hidden: bool) -> void:
	if _story_cg_overlay != null and _story_cg_overlay.has_method("is_cg_visible") and bool(_story_cg_overlay.call("is_cg_visible")):
		_set_combat_hud_panels_visible(false)
	elif not hidden and not battle_over and not _victory_ceremony_active:
		if _story_dialogue_runner == null or not bool(_story_dialogue_runner.call("is_active")):
			_set_combat_hud_panels_visible(true)


func _on_story_battle_paused(scene_id: String, stop_node_id: String) -> void:
	if scene_id != "P0_S03":
		return
	if stop_node_id == "P0_S03_010":
		_p0_s03_pre_done = true
		action_busy = false
		if not battle_over and not _victory_ceremony_active:
			_set_combat_hud_panels_visible(true)
			_apply_hud_ui_scale()
		_advance_to_next_turn()
	elif stop_node_id == "P0_S03_019":
		_p0_s03_mid_done = true
		GameState.limit_gauge = 100.0
		GameState.state_changed.emit()
		_update_all_ui()
		action_busy = false
		if not battle_over and not _victory_ceremony_active:
			_set_combat_hud_panels_visible(true)
			_apply_hud_ui_scale()
		_show_banner("风脉共鸣达成！极限槽已满——可立即发动【晨风合击】！")
		_advance_to_next_turn()


func _on_story_battle_completed(scene_id: String) -> void:
	if scene_id == "P0_S03":
		_show_plan_a_completion_modal()


func get_dialogue_runner() -> CanvasLayer:
	return _story_dialogue_runner


func get_event_cg_overlay() -> CanvasLayer:
	return _story_cg_overlay


func open_skill_submenu_for_test() -> void:
	if awaiting_player_input and not action_busy:
		_open_skill_submenu()


func open_item_submenu_for_test() -> void:
	if awaiting_player_input and not action_busy:
		_open_item_submenu()


func enter_target_select_for_test(scope: TargetScope = TargetScope.ENEMY_SINGLE) -> void:
	if awaiting_player_input and not action_busy:
		_enter_target_select(scope, "attack" if scope == TargetScope.ENEMY_SINGLE else "item", "herb", MenuState.MAIN_CMD)


func get_ui_snapshot() -> Dictionary:
	var preview_uids: Array[String] = []
	if not active_unit.is_empty() and int(active_unit["hp"]) > 0:
		preview_uids.append(str(active_unit["uid"]))
	for u in turn_queue:
		if int(u["hp"]) > 0 and preview_uids.size() < 6:
			preview_uids.append(str(u["uid"]))

	var party_bars := {}
	for ally in allies:
		var uid := str(ally["uid"])
		var ui: Dictionary = _party_ui_refs.get(uid, {})
		var hp := int(ally["hp"])
		var max_hp := maxi(1, int(ally["max_hp"]))
		var hp_bar := ui.get("hp_bar") as DelayedGaugeBar
		party_bars[uid] = {
			"hp": hp,
			"max_hp": max_hp,
			"mp": int(ally["mp"]),
			"max_mp": int(ally["max_mp"]),
			"main_ratio": hp_bar.get_main_ratio() if hp_bar != null else 0.0,
			"delay_ratio": hp_bar.get_delay_ratio() if hp_bar != null else 0.0,
			"low_hp_alert": (hp > 0 and float(hp) / float(max_hp) < 0.25),
		}

	return {
		"menu_state": int(_menu_state),
		"target_scope": int(_target_scope),
		"selected_enemy_idx": selected_enemy_idx,
		"selected_ally_idx": selected_ally_idx,
		"limit_gauge": GameState.limit_gauge,
		"limit_ready": (_limit_gauge_bar.is_limit_ready() if _limit_gauge_bar != null else false),
		"turn_preview_uids": preview_uids,
		"sfx_play_counts": _sfx_play_counts.duplicate(),
		"party_bars": party_bars,
		"result_visible": (_result_panel.visible if _result_panel != null else false),
		"completion_visible": (_comp_panel.visible if _comp_panel != null else false),
		"banner_visible": (_banner_panel.visible if _banner_panel != null else false),
		"ui_scale": _get_ui_scale(),
		"opening_playing": is_opening_playing(),
		"victory_ceremony_active": _victory_ceremony_active,
		"encounter_id": _get_encounter_id(),
	}


func get_layout_overlap_audit() -> Dictionary:
	var vp_size := _get_viewport_size_safe()
	var hud_nodes := {
		"TurnOrderAnchor": _turn_anchor,
		"BattleAudioHintBtn": _audio_hint_btn,
		"CommandWindowPanel": _cmd_panel,
		"SubCommandPanel": _sub_cmd_panel,
		"PartyStatusPanel": _status_panel,
	}
	var hud_rects: Dictionary = {}
	var visible_rects: Array[Dictionary] = []
	for k in hud_nodes.keys():
		var c := hud_nodes[k] as Control
		if c == null or not is_instance_valid(c):
			continue
		var top_left := c.position + c.pivot_offset * (Vector2.ONE - c.scale)
		var r := Rect2(top_left, c.size * c.scale)
		hud_rects[k] = {"visible": c.visible, "rect": [r.position.x, r.position.y, r.size.x, r.size.y]}
		if c.visible:
			visible_rects.append({"name": k, "rect": r})

	var overlaps: Array[Dictionary] = []
	var combatants: Array[Dictionary] = []
	var all_units: Array[Dictionary] = []
	all_units.append_array(allies)
	all_units.append_array(enemies)
	for u in all_units:
		var p := u.get("node") as Node2D
		if p == null or not is_instance_valid(p) or not p.visible:
			continue
		var foot_sp := _world_to_canvas(p.global_position)
		var vh := float(p.get("visual_height_px")) if p.get("visual_height_px") != null else 220.0
		var vw := float(p.get("visual_width_px")) if p.get("visual_width_px") != null else 130.0
		var u_rect := Rect2(foot_sp.x - vw * 0.5, foot_sp.y - vh, vw, vh)
		combatants.append({
			"uid": str(u.get("uid", "")),
			"side": str(u.get("side", "")),
			"bbox_px": [u_rect.position.x, u_rect.position.y, u_rect.size.x, u_rect.size.y],
		})
		for hr in visible_rects:
			var r_hud: Rect2 = hr["rect"]
			if u_rect.intersects(r_hud):
				overlaps.append({"uid": str(u.get("uid", "")), "panel": str(hr["name"])})

	return {
		"ui_scale": _get_ui_scale(),
		"vp_size": [vp_size.x, vp_size.y],
		"hud_rects": hud_rects,
		"combatants": combatants,
		"overlap_count": overlaps.size(),
		"overlaps": overlaps,
	}


func trigger_all_vfx_stress_burst() -> void:
	if _vfx_mgr == null:
		return
	var elems: Array[String] = ["wind", "fire", "ice", "lightning", "light"]
	for i in range(elems.size()):
		if enemies.is_empty():
			break
		var en: Dictionary = enemies[i % enemies.size()]
		var ep := en.get("node") as Node2D
		if ep != null and is_instance_valid(ep):
			_vfx_mgr.spawn_elemental_hit(elems[i], ep.global_position)
			_vfx_mgr.spawn_magic_circle(ep.global_position, elems[i], 0.95, 108.0)
	if not allies.is_empty():
		var ap := allies[0].get("node") as Node2D
		if ap != null and is_instance_valid(ap):
			_vfx_mgr.spawn_slash_trail(ap.global_position + Vector2(-90.0, -110.0), false, Color("#6AF0B8"), -24.0, 140.0, 0.28)
			_vfx_mgr.spawn_hit_sparks(ap.global_position + Vector2(-140.0, -100.0), Color("#FFD275"), true, -1.0)
			_vfx_mgr.spawn_heal_motes(ap.global_position)
	_trigger_camera_shake(8.0, 0.16)
