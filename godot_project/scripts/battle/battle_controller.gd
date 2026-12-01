extends Node3D
class_name BattleController

signal turn_ready(actor: Dictionary)
signal battle_finished(victory: bool)

# Round 2 Dedicated Grassland Battle Camera (characters ~1/4 screen height, all 6 units framed + subtle far DoF)
const BattleVisualUpgraderScript := preload("res://scripts/battle/battle_visual_upgrader.gd")
const BattleVfxManagerScript := preload("res://scripts/battle/battle_vfx_manager.gd")
const BattleCameraDirectorScript := preload("res://scripts/battle/battle_camera_director.gd")
const SkillBannerOverlayScript := preload("res://scripts/ui/skill_banner_overlay.gd")
const FALLBACK_UI_THEME_PATH := "res://assets/ui_round5/windbell_parchment_theme.tres"
const EVENT_CG_OVERLAY_PATH := "res://scripts/ui/event_cg_overlay.gd"
const DIALOGUE_RUNNER_PATH := "res://scripts/dialogue/dialogue_runner.gd"
const FF9_SPEECH_BUBBLE_PATH := "res://scripts/ui/ff9_speech_bubble.gd"
const V3_RANGER_CAPTAIN_MODEL_PATH := "res://assets/monsters_v3/v3_ranger_captain_ai.glb"
const KAYKIT_DUNGEON := "res://assets/kaykit_library/dungeon/"

const KIT_DIR := "res://assets/ui_round5/kit/"
const PORTRAITS_TURN_DIR := "res://assets/ui_round5/portraits_turn/"
const PORTRAITS_2D_DIR := "res://assets/portraits/"
const AUDIO_UI_DIR := "res://assets/audio/ui_round5/"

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
	"ranger_captain": "ranger_captain.png",
}

enum MenuState { NONE, MAIN_CMD, SUB_SKILL, SUB_ITEM, SELECT_TARGET }
enum TargetScope { NONE, ENEMY_SINGLE, ALLY_SINGLE }

const CAM_HOME_POS := Vector3(0.0, 2.85, 11.25)
const CAM_HOME_LOOK := Vector3(0.0, 0.10, 0.25)
const CAM_FOV := 44.5

const ALLY_V3_MODELS := {
	"baron": "res://assets/chars_v3/v3_baron_ai.glb",
	"aren": "res://assets/chars_v3/v3_aren_ai.glb",
	"lina": "res://assets/chars_v3/v3_lina_ai.glb",
}

const MONSTER_V3_CANDIDATE_MODELS := {
	"wolf": {
		"model_path": "res://assets/monsters_v3/v3_wolf_ai.glb",
		"is_humanoid": false,
		"target_h": 1.02,
		"tone": "default",
	},
	"slime": {
		"model_path": "res://assets/monsters_v3/v3_slime_ai.glb",
		"is_humanoid": false,
		"target_h": 0.92,
		"tone": "default",
	},
	"skeleton_mage": {
		"model_path": "res://assets/monsters_v3/v3_skeleton_mage_ai.glb",
		"is_humanoid": true,
		"target_h": 1.72,
		"tone": "default",
	},
	"skeleton_warrior": {
		"model_path": "res://assets/monsters_v3/v3_skeleton_warrior_ai.glb",
		"is_humanoid": true,
		"target_h": 1.76,
		"tone": "default",
	},
}

var battle_cam: Camera3D = null

var allies: Array[Dictionary] = []
var enemies: Array[Dictionary] = []
var turn_queue: Array[Dictionary] = []
var active_unit: Dictionary = {}
var selected_enemy_idx: int = 0
var selected_ally_idx: int = 0
var battle_over: bool = false
var awaiting_player_input: bool = false
var action_busy: bool = false

var _vfx_root: Node3D = null
var _units_root: Node3D = null
var _grass_mgr: GrassFieldManager = null
var _grass_exclusions: Array[Dictionary] = []
var _vfx_mgr: BattleVfxManager = null
var _cam_director: BattleCameraDirector = null
var _opening_sweep_active: bool = false
var _victory_ceremony_active: bool = false
var _dissolve_pending_count: int = 0
var _mage_cast_counter: int = 0
var _transient_vfx_nodes: Array[Node] = []

# Round 5 Interactive Menu & Targeting State
var _menu_state: MenuState = MenuState.NONE
var _target_scope: TargetScope = TargetScope.NONE
var _pending_action: String = ""
var _pending_item_id: String = ""
var _return_menu_state: MenuState = MenuState.MAIN_CMD
var _main_cmd_idx: int = 0
var _sub_cmd_idx: int = 0
var _result_cmd_idx: int = 0
var _last_highlighted_model: Node = null
var _last_highlighted_btn: Button = null
var _hp_alert_states: Dictionary = {}
var _recent_float_spawns: Array[Dictionary] = []
var _cached_proj_core_mesh: SphereMesh = null
var _cached_proj_halo_mesh: SphereMesh = null
var _cached_proj_trail_mesh: SphereMesh = null

# Cached Textures & Audio
var _tex_cache: Dictionary = {}
var _sfx_streams: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_rr_idx: int = 0
var _sfx_play_counts: Dictionary = {}
var _cursor_pos_initialized: bool = false
var _cursor_target_pos: Vector2 = Vector2.ZERO

# UI references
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
var _party_rows_vbox: VBoxContainer = null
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
var _party_ui_refs: Dictionary = {}
var _skill_banner_overlay = null # SkillBannerOverlay instance
var _audio_hint_btn: Button = null
var _opening_hint_panel: PanelContainer = null
var _opening_hint_lbl: Label = null

# Prologue Story Mode & Boss Battle state
var _story_speech_bubble: Control = null
var _story_cg_overlay: CanvasLayer = null
var _story_dialogue_runner: CanvasLayer = null
var _p0_s03_pre_done: bool = false
var _p0_s03_mid_done: bool = false
var _p0_s03_post_started: bool = false
var _p0_s03_ally_actions_done: int = 0
var _p0_s03_enemy_actions_done: int = 0
var _arena_gears: Array[Dictionary] = []


class _TurnTrackRibbon extends Control:
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if r.size.x < 12.0 or r.size.y < 12.0:
			return
		# Drop shadow
		draw_rect(Rect2(Vector2(2.0, 4.0), r.size), Color(0.10, 0.06, 0.04, 0.34), true)
		# Dark walnut wood backing matching Scheme A warm wood + brass trim
		draw_rect(r, Color("#2E1D14"), true)
		draw_rect(r.grow(-2.0), Color("#4A3021"), true)
		draw_rect(r.grow(-5.0), Color("#3B2519"), true)
		# Warm brass top/bottom rails and subtle inner highlight
		draw_line(Vector2(6.0, 3.0), Vector2(r.size.x - 6.0, 3.0), Color("#D29E48"), 2.0, true)
		draw_line(Vector2(6.0, r.size.y - 3.0), Vector2(r.size.x - 6.0, r.size.y - 3.0), Color("#A67532"), 2.0, true)
		draw_line(Vector2(8.0, 6.0), Vector2(r.size.x - 8.0, 6.0), Color(0.95, 0.80, 0.48, 0.25), 1.0, true)
		# Outer dark wood outline
		draw_rect(r, Color("#22140D"), false, 2.0)
		# Corner brass rivets
		for pt in [
			Vector2(10.0, r.size.y * 0.5),
			Vector2(r.size.x - 10.0, r.size.y * 0.5)
		]:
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


func _get_encounter_id() -> String:
	if not GameState.story_mode:
		return "legacy_slice"
	return GameState.active_encounter_id


func _is_boss_mill_encounter() -> bool:
	return _get_encounter_id() == "p0_s05_ranger_captain"


func _ready() -> void:
	SceneEnvironmentHelper.configure_lighting_and_sky(self, true)
	_init_audio()
	_setup_camera()
	if _is_boss_mill_encounter():
		_build_mill_gear_arena()
		_spawn_combatants()
	else:
		_build_independent_grassland()
		_spawn_combatants()
		_build_grass_sea()
		BattleVisualUpgraderScript.apply_battle_visual_upgrade(self)
		_enforce_grass_exclusions_on_upgraded_foliage()
	_init_vfx_and_camera_director()
	_build_hud()
	_init_story_battle_dialogue_systems()
	_apply_hud_ui_scale()
	_warmup_battle_ui_and_shaders()
	_init_turn_queue()
	_update_all_ui()
	_start_battle_flow()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _init_vfx_and_camera_director() -> void:
	_vfx_mgr = BattleVfxManagerScript.new()
	_vfx_mgr.name = "BattleVfxManager"
	add_child(_vfx_mgr)
	_vfx_mgr.warm_up(get_viewport())

	_cam_director = BattleCameraDirectorScript.new()
	_cam_director.name = "BattleCameraDirector"
	add_child(_cam_director)
	_cam_director.setup(battle_cam)


func _has_cmdline_flag(flag: String) -> bool:
	var all_args := PackedStringArray()
	all_args.append_array(OS.get_cmdline_args())
	all_args.append_array(OS.get_cmdline_user_args())
	return flag in all_args


func _should_skip_opening_sweep() -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	if GameState.is_benchmark or GameState.is_verify_edge:
		return true
	for f in [
		"--benchmark",
		"--verify-edge",
		"--skip-opening",
		"--capture-r4-p2-battle",
		"--capture-r4-p2-lineup",
		"--capture-r6",
	]:
		if _has_cmdline_flag(f):
			return true
	return false


func _start_battle_flow() -> void:
	if _should_skip_opening_sweep() or _cam_director == null:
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
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_cam_director.play_opening_sweep(2.4)
	while _opening_sweep_active and _cam_director != null and _cam_director.is_opening_playing() and is_inside_tree():
		await get_tree().process_frame
	_opening_sweep_active = false
	if _opening_hint_panel != null:
		_opening_hint_panel.visible = false
	if not battle_over and not _victory_ceremony_active:
		_set_combat_hud_panels_visible(true)
		_apply_hud_ui_scale()
	action_busy = false
	_begin_first_turn_or_pre_battle_dialogue()


func _begin_first_turn_or_pre_battle_dialogue() -> void:
	if _get_encounter_id() == "p0_s03_grassland" and not _p0_s03_pre_done and _story_dialogue_runner != null:
		awaiting_player_input = false
		action_busy = true
		_set_combat_hud_panels_visible(false)
		_story_dialogue_runner.call("start_scene", "P0_S03", "P0_S03_001", "P0_S03_010")
		return
	_advance_to_next_turn()


func skip_opening_sweep() -> void:
	if _cam_director != null:
		_cam_director.skip_opening_sweep()
	_opening_sweep_active = false


func is_opening_playing() -> bool:
	return _opening_sweep_active or (_cam_director != null and _cam_director.is_opening_playing())


func get_terrain_height(x: float, z: float) -> float:
	if _is_boss_mill_encounter():
		return 0.0
	return TerrainBuilder.get_height_at(x, z, 1, [])


func _build_mill_gear_arena() -> void:
	var arena := Node3D.new()
	arena.name = "MillGearArena"
	add_child(arena)

	var sun := get_node_or_null("SunLight") as DirectionalLight3D
	if sun != null:
		sun.rotation_degrees = Vector3(-44.0, 28.0, 0.0)
		sun.light_color = Color("#FFE4B8")
		sun.light_energy = 1.05
		sun.directional_shadow_max_distance = 45.0

	var fill := DirectionalLight3D.new()
	fill.name = "MillArenaFillLight"
	fill.rotation_degrees = Vector3(-28.0, -35.0, 0.0)
	fill.light_color = Color("#D2DEF5")
	fill.light_energy = 0.62
	fill.shadow_enabled = false
	arena.add_child(fill)

	var world_env := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env != null and world_env.environment != null:
		var env := world_env.environment
		var sky := Sky.new()
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color("#34435C")
		sky_mat.sky_horizon_color = Color("#657690")
		sky_mat.ground_bottom_color = Color("#282D38")
		sky_mat.ground_horizon_color = Color("#485366")
		sky.sky_material = sky_mat
		env.sky = sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("#9EAEC8")
		env.ambient_light_energy = 0.98
		env.fog_light_color = Color("#57667E")
		env.fog_density = 0.008
		env.fog_depth_begin = 26.0
		env.fog_depth_end = 80.0
		env.glow_hdr_threshold = 1.25

	# Wide flush stone floor tiles (24m x 20m, y = 0.0)
	for gx in range(-10, 14, 4):
		for gz in range(-8, 12, 4):
			var tile_path := KAYKIT_DUNGEON + "floor_tile_large.glb"
			if ResourceLoader.exists(tile_path):
				var pk := ResourceLoader.load(tile_path) as PackedScene
				if pk != null:
					var tile := pk.instantiate() as Node3D
					if tile != null:
						tile.position = Vector3(float(gx), 0.0, float(gz))
						MaterialStylizer.stylize_node(tile, "ground", false)
						arena.add_child(tile)

	# Perimeter stone walls & pillars on North/East/West sides (open South so BattleCamera is unobstructed)
	for wx in range(-10, 14, 4):
		var wpath := KAYKIT_DUNGEON + ("wall_archedwindow_gated.glb" if (wx == -2 or wx == 2) else "wall.glb")
		if ResourceLoader.exists(wpath):
			var pk := ResourceLoader.load(wpath) as PackedScene
			if pk != null:
				var w := pk.instantiate() as Node3D
				if w != null:
					w.position = Vector3(float(wx), 0.0, -9.5)
					MaterialStylizer.stylize_node(w, "building", true)
					arena.add_child(w)

	for wz in range(-8, 8, 4):
		for sx in [-11.5, 11.5]:
			var spath := KAYKIT_DUNGEON + ("wall_window_closed.glb" if (wz % 8 == 0) else "wall.glb")
			if ResourceLoader.exists(spath):
				var pk := ResourceLoader.load(spath) as PackedScene
				if pk != null:
					var sw := pk.instantiate() as Node3D
					if sw != null:
						sw.position = Vector3(sx, 0.0, float(wz))
						sw.rotation_degrees.y = 90.0 if sx < 0.0 else -90.0
						MaterialStylizer.stylize_node(sw, "building", true)
						arena.add_child(sw)

	# Giant background bronze-iron mill gears physically anchored by axles, wall brackets & floor stanchions
	_arena_gears.clear()
	var gear_mat := StandardMaterial3D.new()
	gear_mat.albedo_color = Color("#746755")
	gear_mat.metallic = 0.62
	gear_mat.roughness = 0.42

	var iron_mat := StandardMaterial3D.new()
	iron_mat.albedo_color = Color("#343A46")
	iron_mat.metallic = 0.72
	iron_mat.roughness = 0.40

	for gd in [
		{"pos": Vector3(-5.2, 3.0, -8.4), "r": 2.35, "spd": 0.45},
		{"pos": Vector3(0.0, 3.3, -8.6), "r": 2.65, "spd": -0.35},
		{"pos": Vector3(5.2, 2.9, -8.4), "r": 2.15, "spd": 0.52},
	]:
		var gpos: Vector3 = gd["pos"]
		var gear := Node3D.new()
		gear.position = gpos
		gear.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		var rim := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = float(gd["r"])
		cm.bottom_radius = float(gd["r"])
		cm.height = 0.38
		cm.radial_segments = 18
		rim.mesh = cm
		rim.material_override = gear_mat
		gear.add_child(rim)
		for t in range(12):
			var ang := TAU * float(t) / 12.0
			var tooth := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.36, 0.42, 0.48)
			tooth.mesh = bm
			tooth.material_override = gear_mat
			tooth.position = Vector3(cos(ang) * (float(gd["r"]) + 0.18), 0.0, sin(ang) * (float(gd["r"]) + 0.18))
			tooth.rotation.y = -ang
			gear.add_child(tooth)
		MaterialStylizer.stylize_node(gear, "prop", true)
		arena.add_child(gear)
		_arena_gears.append({"node": gear, "speed": float(gd["spd"])})

		# Dark-iron hub cap + horizontal axle beam anchored straight into North stone wall (z = -9.5) + floor stanchion
		var mount_root := Node3D.new()
		mount_root.name = "GearAxleMount_%d" % _arena_gears.size()
		var hub_cap := MeshInstance3D.new()
		var hc_mesh := CylinderMesh.new()
		hc_mesh.top_radius = 0.46
		hc_mesh.bottom_radius = 0.46
		hc_mesh.height = 0.52
		hc_mesh.radial_segments = 12
		hub_cap.mesh = hc_mesh
		hub_cap.material_override = iron_mat
		hub_cap.position = gpos + Vector3(0.0, 0.0, 0.08)
		hub_cap.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		mount_root.add_child(hub_cap)

		var wall_anchor_z := -9.65
		var axle_len := absf(wall_anchor_z - gpos.z)
		var axle := MeshInstance3D.new()
		var ax_mesh := CylinderMesh.new()
		ax_mesh.top_radius = 0.24
		ax_mesh.bottom_radius = 0.24
		ax_mesh.height = axle_len
		ax_mesh.radial_segments = 12
		axle.mesh = ax_mesh
		axle.material_override = iron_mat
		axle.position = Vector3(gpos.x, gpos.y, (gpos.z + wall_anchor_z) * 0.5)
		axle.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		mount_root.add_child(axle)

		var collar := MeshInstance3D.new()
		var col_mesh := BoxMesh.new()
		col_mesh.size = Vector3(0.92, 0.92, 0.36)
		collar.mesh = col_mesh
		collar.material_override = iron_mat
		collar.position = Vector3(gpos.x, gpos.y, -9.02)
		mount_root.add_child(collar)

		var stanchion := MeshInstance3D.new()
		var st_mesh := BoxMesh.new()
		st_mesh.size = Vector3(0.52, gpos.y + 0.12, 0.52)
		stanchion.mesh = st_mesh
		stanchion.material_override = iron_mat
		stanchion.position = Vector3(gpos.x, (gpos.y + 0.12) * 0.5, -8.95)
		mount_root.add_child(stanchion)

		MaterialStylizer.stylize_node(mount_root, "building", true)
		arena.add_child(mount_root)

	# Flanking stone pillars & floor-snapped corner crates/barrels framing the Boss arena
	for p_spec in [
		{"path": KAYKIT_DUNGEON + "pillar_decorated.glb", "pos": Vector3(-10.3, 0.0, -8.6), "yaw": 0.0, "scl": Vector3(1.05, 1.05, 1.05), "preset": "building"},
		{"path": KAYKIT_DUNGEON + "pillar_decorated.glb", "pos": Vector3(10.3, 0.0, -8.6), "yaw": 0.0, "scl": Vector3(1.05, 1.05, 1.05), "preset": "building"},
		{"path": KAYKIT_DUNGEON + "pillar_decorated.glb", "pos": Vector3(-10.8, 0.0, -3.2), "yaw": 90.0, "scl": Vector3(1.05, 1.05, 1.05), "preset": "building"},
		{"path": KAYKIT_DUNGEON + "pillar_decorated.glb", "pos": Vector3(10.8, 0.0, -3.2), "yaw": -90.0, "scl": Vector3(1.05, 1.05, 1.05), "preset": "building"},
		{"path": KAYKIT_DUNGEON + "crates_stacked.glb", "pos": Vector3(-9.5, 0.0, -6.2), "yaw": 18.0, "scl": Vector3.ONE, "preset": "prop"},
		{"path": KAYKIT_DUNGEON + "barrel_large.glb", "pos": Vector3(-9.9, 0.0, -4.4), "yaw": -22.0, "scl": Vector3.ONE, "preset": "prop"},
		{"path": KAYKIT_DUNGEON + "box_small.glb", "pos": Vector3(-8.4, 0.0, -5.6), "yaw": 34.0, "scl": Vector3.ONE, "preset": "prop"},
		{"path": KAYKIT_DUNGEON + "crates_stacked.glb", "pos": Vector3(9.5, 0.0, -6.2), "yaw": -16.0, "scl": Vector3.ONE, "preset": "prop"},
		{"path": KAYKIT_DUNGEON + "barrel_large.glb", "pos": Vector3(9.9, 0.0, -4.4), "yaw": 26.0, "scl": Vector3.ONE, "preset": "prop"},
		{"path": KAYKIT_DUNGEON + "box_small.glb", "pos": Vector3(8.4, 0.0, -5.6), "yaw": -28.0, "scl": Vector3.ONE, "preset": "prop"},
	]:
		_mount_floor_snapped_arena_prop(arena, p_spec["path"], p_spec["pos"], float(p_spec["yaw"]), p_spec["scl"], p_spec["preset"])

	# Wall torches placed strictly in clear stone wall bays beside/outside the rotating gears & pillars
	for td in [
		{"pos": Vector3(-8.55, 2.65, -8.92), "yaw": 0.0, "off": Vector3(0.0, 0.35, 0.65)},
		{"pos": Vector3(8.55, 2.65, -8.92), "yaw": 0.0, "off": Vector3(0.0, 0.35, 0.65)},
		{"pos": Vector3(-10.90, 2.65, -5.80), "yaw": 90.0, "off": Vector3(0.65, 0.35, 0.0)},
		{"pos": Vector3(10.90, 2.65, -5.80), "yaw": -90.0, "off": Vector3(-0.65, 0.35, 0.0)},
	]:
		var tpos: Vector3 = td["pos"]
		if ResourceLoader.exists(KAYKIT_DUNGEON + "torch_mounted.glb"):
			var pk := ResourceLoader.load(KAYKIT_DUNGEON + "torch_mounted.glb") as PackedScene
			if pk != null:
				var torch := pk.instantiate() as Node3D
				if torch != null:
					torch.position = tpos
					torch.rotation_degrees.y = float(td["yaw"])
					torch.scale = Vector3(1.15, 1.15, 1.15)
					MaterialStylizer.stylize_node(torch, "prop", true)
					arena.add_child(torch)
		var omni := OmniLight3D.new()
		omni.position = tpos + (td["off"] as Vector3)
		omni.light_color = Color("#FFBA6E")
		omni.light_energy = 1.35
		omni.omni_range = 12.5
		omni.shadow_enabled = false
		arena.add_child(omni)

	var center_warm := OmniLight3D.new()
	center_warm.position = Vector3(0.0, 2.75, -6.2)
	center_warm.light_color = Color("#FFD296")
	center_warm.light_energy = 1.05
	center_warm.omni_range = 13.0
	center_warm.shadow_enabled = false
	arena.add_child(center_warm)

	# Front shadowless fill omni lights so dark green Boss cloak & front faces read clearly
	for fpos in [Vector3(-2.8, 2.35, 2.4), Vector3(2.8, 2.35, 2.4)]:
		var front_omni := OmniLight3D.new()
		front_omni.position = fpos
		front_omni.light_color = Color("#FFEAD0")
		front_omni.light_energy = 1.55
		front_omni.omni_range = 11.5
		front_omni.shadow_enabled = false
		arena.add_child(front_omni)


func _setup_camera() -> void:
	battle_cam = get_node_or_null("BattleCamera") as Camera3D
	if battle_cam == null:
		battle_cam = Camera3D.new()
		battle_cam.name = "BattleCamera"
		add_child(battle_cam)
	battle_cam.fov = CAM_FOV
	battle_cam.near = 0.2
	battle_cam.far = 200.0
	battle_cam.global_position = CAM_HOME_POS
	battle_cam.look_at(CAM_HOME_LOOK, Vector3.UP)
	battle_cam.current = true
	SceneEnvironmentHelper.apply_battle_camera_attributes(battle_cam)


func _build_independent_grassland() -> void:
	# Pure independent rolling wildflower grassland (no town wall, no gate, no houses)
	var t_res := TerrainBuilder.build_terrain(self, 1, battle_cam, [])
	set_meta("terrain_data", t_res)
	_grass_exclusions.clear()

	var bg_root := Node3D.new()
	bg_root.name = "GrasslandScenery"
	add_child(bg_root)

	if BattleVisualUpgraderScript.get_battle_grass_mode() != "legacy":
		return

	# Legacy Round 2 foliage/props (skipped under Option A / Option B where BattleVisualUpgrader mounts custom foliage)
	var trees := [
		{"p": "res://assets/kaykit_library/forest_nature/Tree_1_A_Color1.glb", "x": -14.5, "z": -14.0, "s": 1.15},
		{"p": "res://assets/kaykit_library/forest_nature/Tree_2_A_Color1.glb", "x": -19.0, "z": -21.0, "s": 1.32},
		{"p": "res://assets/kaykit_library/forest_nature/Tree_3_A_Color1.glb", "x": -9.5, "z": -22.5, "s": 1.25},
		{"p": "res://assets/kaykit_library/forest_nature/Tree_4_A_Color1.glb", "x": -2.5, "z": -26.0, "s": 1.35},
		{"p": "res://assets/kaykit_library/forest_nature/Tree_1_A_Color1.glb", "x": 6.5, "z": -24.5, "s": 1.28},
		{"p": "res://assets/kaykit_library/forest_nature/Tree_2_A_Color1.glb", "x": 16.5, "z": -23.5, "s": 1.25},
		{"p": "res://assets/kaykit_library/forest_nature/Tree_3_A_Color1.glb", "x": 20.5, "z": -25.0, "s": 1.38},
		{"p": "res://assets/kaykit_library/forest_nature/Tree_4_A_Color1.glb", "x": 11.8, "z": -20.5, "s": 1.12},
		{"p": "res://assets/kaykit_library/tinytreats_props/park_tree_large.glb", "x": -14.2, "z": -12.5, "s": 1.05},
		# Distant forested ridge silhouettes
		{"p": "res://assets/kaykit_library/forest_nature/Tree_1_A_Color1.glb", "x": -28.0, "z": -36.0, "s": 1.55},
		{"p": "res://assets/kaykit_library/forest_nature/Tree_2_A_Color1.glb", "x": -14.0, "z": -40.0, "s": 1.65},
		{"p": "res://assets/kaykit_library/forest_nature/Tree_4_A_Color1.glb", "x": 0.0, "z": -44.0, "s": 1.6},
		{"p": "res://assets/kaykit_library/forest_nature/Tree_1_A_Color1.glb", "x": 15.0, "z": -40.0, "s": 1.6},
		{"p": "res://assets/kaykit_library/forest_nature/Tree_3_A_Color1.glb", "x": 29.0, "z": -35.0, "s": 1.5},
	]
	for idx in range(trees.size()):
		var t: Dictionary = trees[idx]
		var tx: float = t["x"]
		var tz: float = t["z"]
		var ty := get_terrain_height(tx, tz)
		var ts: float = t["s"]
		var tone := "tinytreats" if "tinytreats" in t["p"] else "default"
		_mount_scenery_prop(bg_root, t["p"], Vector3(tx, ty - 0.14, tz), float((idx * 53) % 360), Vector3.ONE * ts, tone)
		_grass_exclusions.append({"pos2": Vector2(tx, tz), "radius": 1.05})

	# Boulders, Bushes & Meadow Wildflowers grounding the battlefield (open vista center, boulders tucked on flanks)
	var details := [
		{"p": "res://assets/kaykit_library/forest_nature/Rock_3_A_Color1.glb", "x": -7.8, "z": -5.8, "s": 1.45},
		{"p": "res://assets/kaykit_library/forest_nature/Rock_1_A_Color1.glb", "x": -6.8, "z": -6.6, "s": 1.15},
		{"p": "res://assets/kaykit_library/forest_nature/Rock_3_A_Color1.glb", "x": 7.6, "z": -5.8, "s": 1.5},
		{"p": "res://assets/kaykit_library/forest_nature/Bush_3_A_Color1.glb", "x": -8.2, "z": -4.2, "s": 1.25},
		{"p": "res://assets/kaykit_library/forest_nature/Bush_3_A_Color1.glb", "x": 8.4, "z": -4.4, "s": 1.2},
		{"p": "res://assets/kaykit_library/forest_nature/Bush_3_A_Color1.glb", "x": -2.2, "z": -6.8, "s": 1.15},
		{"p": "res://assets/kaykit_library/forest_nature/Bush_3_A_Color1.glb", "x": 4.2, "z": -7.4, "s": 1.3},
		{"p": "res://assets/kaykit_library/forest_nature/flax_flower_A.glb", "x": -5.8, "z": 2.6, "s": 0.9},
		{"p": "res://assets/kaykit_library/forest_nature/flax_flower_B.glb", "x": 6.2, "z": 2.4, "s": 0.9},
		{"p": "res://assets/kaykit_library/forest_nature/flax_flower_A.glb", "x": -1.6, "z": -4.6, "s": 1.0},
		{"p": "res://assets/kaykit_library/forest_nature/flax_flower_B.glb", "x": 2.4, "z": -4.8, "s": 0.95},
		{"p": "res://assets/kaykit_library/tinytreats_props/park_flower_A.glb", "x": -2.4, "z": 2.9, "s": 1.4},
		{"p": "res://assets/kaykit_library/tinytreats_props/park_flower_B.glb", "x": 1.9, "z": 2.7, "s": 1.4},
		{"p": "res://assets/kaykit_library/tinytreats_props/park_flower_A.glb", "x": -4.8, "z": -3.2, "s": 1.5},
		{"p": "res://assets/kaykit_library/tinytreats_props/park_flower_B.glb", "x": 4.9, "z": -3.4, "s": 1.5},
	]
	for idx in range(details.size()):
		var d: Dictionary = details[idx]
		var dx: float = d["x"]
		var dz: float = d["z"]
		var dy := get_terrain_height(dx, dz)
		var ds: float = d["s"]
		var tone := "tinytreats" if "tinytreats" in d["p"] else "default"
		_mount_scenery_prop(bg_root, d["p"], Vector3(dx, dy - 0.03, dz), float((idx * 41) % 360), Vector3.ONE * ds, tone)
		if "Rock_" in d["p"]:
			_grass_exclusions.append({"pos2": Vector2(dx, dz), "radius": 0.85})


func _mount_scenery_prop(parent: Node3D, path: String, pos: Vector3, yaw_deg: float, scl: Vector3, tone: String = "default") -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var packed := ResourceLoader.load(path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return null
	inst.position = pos
	inst.rotation_degrees.y = yaw_deg
	inst.scale = scl
	parent.add_child(inst)
	MaterialStylizer.stylize_node(inst, "prop", true, tone)
	return inst


func _spawn_combatants() -> void:
	_units_root = Node3D.new()
	_units_root.name = "CombatantsRoot"
	add_child(_units_root)

	_vfx_root = Node3D.new()
	_vfx_root.name = "VFXRoot"
	add_child(_vfx_root)

	allies.clear()
	enemies.clear()

	# Allies strictly fixed on RIGHT side (+X), facing LEFT (-X -> yaw +90 deg)
	for pm in GameState.party:
		var uid: String = pm["id"]
		var bpos: Vector3 = pm["battle_pos"]
		bpos.y = get_terrain_height(bpos.x, bpos.z)
		if not _is_boss_mill_encounter():
			_append_grass_exclusion(Vector2(bpos.x, bpos.z), 0.90)

		var unit_node := Node3D.new()
		unit_node.name = "Ally_" + uid
		unit_node.position = bpos
		unit_node.rotation_degrees.y = 90.0 # Facing -X toward enemies
		_units_root.add_child(unit_node)

		var model_inst: Node3D = null
		var ap: AnimationPlayer = null
		var v3_path: String = ALLY_V3_MODELS.get(uid, "")
		var using_v3 := not v3_path.is_empty() and ResourceLoader.exists(v3_path)
		var mpath: String = v3_path if using_v3 else pm["model_path"]
		if ResourceLoader.exists(mpath):
			var packed := ResourceLoader.load(mpath) as PackedScene
			if packed != null:
				model_inst = packed.instantiate() as Node3D
				var pivot := Node3D.new()
				pivot.name = "ModelPivot"
				if using_v3:
					pivot.rotation_degrees.y = 180.0 # Rig_Medium v3 AI faces +Z -> align to -Z
				pivot.add_child(model_inst)
				unit_node.add_child(pivot)

				var aabb := _compute_body_mesh_aabb(model_inst)
				if aabb.size.y > 0.2:
					var s := 0.74 if (using_v3 and aabb.size.y > 1.95) else 1.0
					model_inst.scale = Vector3.ONE * s
					model_inst.position.y = -aabb.position.y * s

				MaterialStylizer.stylize_node(model_inst, "character", true)
				if using_v3:
					MaterialStylizer.enable_face_atlas(model_inst, false)
				ap = MaterialStylizer.setup_character_animations(model_inst, true)
				MaterialStylizer.play_anim(ap, "idle")

		var ally_top_y := 1.72
		if model_inst != null:
			var full_aabb := _compute_mesh_aabb(model_inst)
			if full_aabb.size.y > 0.2:
				ally_top_y = clampf((full_aabb.position.y + full_aabb.size.y) * model_inst.scale.y + model_inst.position.y, 1.25, 2.35)

		allies.append({
			"uid": uid,
			"name": pm["name"],
			"side": "ally",
			"is_humanoid": true,
			"max_hp": int(pm["max_hp"]),
			"hp": int(pm["hp"]),
			"max_mp": int(pm["max_mp"]),
			"mp": int(pm["mp"]),
			"atk": int(pm["atk"]),
			"def": int(pm["def"]),
			"spd": int(pm["spd"]),
			"skill_name": pm["skill_name"],
			"skill_mp": int(pm["skill_mp"]),
			"skill_desc": pm.get("skill_desc", ""),
			"defending": false,
			"visual_top_y": ally_top_y,
			"home_pos": bpos,
			"home_yaw": 90.0,
			"node": unit_node,
			"model": model_inst,
			"anim": ap,
			"party_ref": pm
		})

	# Enemies strictly fixed on LEFT side (-X), facing RIGHT (+X -> yaw -90 deg)
	# Round 4 Part 2 final v3 AI monsters (slime + exposed-rib skeleton mage & skeleton warrior)
	var enemy_defs := []
	if _is_boss_mill_encounter():
		enemy_defs = [
			{
				"uid": "ranger_captain",
				"name": "骸化巡林队长",
				"model_path": V3_RANGER_CAPTAIN_MODEL_PATH,
				"pos": Vector3(-3.65, 0.0, 0.0),
				"is_humanoid": true,
				"target_h": 2.05,
				"tone": "default",
				"max_hp": 360,
				"atk": 33,
				"def": 16,
				"spd": 15,
				"shield_active": true,
				"boss_charged": false,
			}
		]
	else:
		enemy_defs = [
			{
				"uid": "ai_slime",
				"name": "草原史莱姆",
				"model_path": "res://assets/monsters_v3/v3_slime_ai.glb",
				"pos": Vector3(-2.45, 0.0, -1.85),
				"is_humanoid": false,
				"target_h": 0.90,
				"tone": "default",
				"max_hp": 105,
				"atk": 22,
				"def": 6,
				"spd": 16
			},
			{
				"uid": "skeleton_mage",
				"name": "骸骨法师",
				"model_path": "res://assets/monsters_v3/v3_skeleton_mage_ai.glb",
				"pos": Vector3(-4.85, 0.0, -0.15),
				"is_humanoid": true,
				"target_h": 1.72,
				"tone": "default",
				"max_hp": 115,
				"atk": 24,
				"def": 6,
				"spd": 14
			},
			{
				"uid": "skeleton_warrior",
				"name": "骸骨战士",
				"model_path": "res://assets/monsters_v3/v3_skeleton_warrior_ai.glb",
				"pos": Vector3(-3.35, 0.0, 1.45),
				"is_humanoid": true,
				"target_h": 1.76,
				"tone": "default",
				"max_hp": 155,
				"atk": 29,
				"def": 9,
				"spd": 17
			}
		]
	for ed in enemy_defs:
		var epos: Vector3 = ed["pos"]
		epos.y = get_terrain_height(epos.x, epos.z)
		if not _is_boss_mill_encounter():
			_append_grass_exclusion(Vector2(epos.x, epos.z), 0.90)

		var en_node := Node3D.new()
		en_node.name = "Enemy_" + ed["uid"]
		en_node.position = epos
		en_node.rotation_degrees.y = -90.0 # Facing +X toward allies
		_units_root.add_child(en_node)

		var model_inst: Node3D = null
		var ap: AnimationPlayer = null
		var mpath: String = ed["model_path"]
		var tone: String = ed.get("tone", "default")
		if not mpath.is_empty() and ResourceLoader.exists(mpath):
			var packed := ResourceLoader.load(mpath) as PackedScene
			if packed != null:
				model_inst = packed.instantiate() as Node3D
				var pivot := Node3D.new()
				pivot.name = "ModelPivot"
				# v3 AI monsters face +Z -> rotate 180 deg to align -Z forward
				if "v3_" in mpath or "_ai" in mpath:
					pivot.rotation_degrees.y = 180.0
				pivot.add_child(model_inst)
				en_node.add_child(pivot)

				var aabb := _compute_body_mesh_aabb(model_inst)
				if str(ed.get("uid", "")) == "ranger_captain" and aabb.size.y > 0.15:
					var bs := clampf(float(ed.get("target_h", 2.05)) / aabb.size.y, 0.45, 2.2)
					model_inst.scale = Vector3.ONE * bs
					model_inst.position.y = -aabb.position.y * bs
				elif ed["is_humanoid"]:
					var s := 0.74 if aabb.size.y > 1.95 else 1.0
					model_inst.scale = Vector3.ONE * s
					model_inst.position.y = -aabb.position.y * s
				else:
					var th := float(ed.get("target_h", 0.92))
					if aabb.size.y > 0.15:
						var s := clampf(th / aabb.size.y, 0.35, 2.2)
						model_inst.scale = Vector3.ONE * s
						model_inst.position.y = -aabb.position.y * s

				MaterialStylizer.stylize_node(model_inst, "character", true, tone)
				if "v3_" in mpath or "_ai." in mpath:
					MaterialStylizer.enable_face_atlas(model_inst, false)
				ap = MaterialStylizer.setup_character_animations(model_inst, ed["is_humanoid"])
				MaterialStylizer.play_anim(ap, "idle")

		var enemy_top_y := 1.72 if bool(ed["is_humanoid"]) else 0.95
		if model_inst != null:
			var efull_aabb := _compute_mesh_aabb(model_inst)
			if efull_aabb.size.y > 0.15:
				enemy_top_y = clampf((efull_aabb.position.y + efull_aabb.size.y) * model_inst.scale.y + model_inst.position.y, 0.72, 2.35)

		enemies.append({
			"uid": ed["uid"],
			"name": ed["name"],
			"side": "enemy",
			"is_humanoid": ed["is_humanoid"],
			"max_hp": int(ed["max_hp"]),
			"hp": int(ed["max_hp"]),
			"max_mp": int(ed["max_mp"]) if ed.has("max_mp") else 0,
			"mp": 0,
			"atk": int(ed["atk"]),
			"def": int(ed["def"]),
			"spd": int(ed["spd"]),
			"defending": false,
			"shield_active": bool(ed.get("shield_active", false)),
			"boss_charged": bool(ed.get("boss_charged", false)),
			"turn_counter": 0,
			"visual_top_y": enemy_top_y,
			"home_pos": epos,
			"home_yaw": -90.0,
			"node": en_node,
			"model": model_inst,
			"anim": ap
		})


func _mount_floor_snapped_arena_prop(parent: Node3D, path: String, pos: Vector3, yaw_deg: float, scl: Vector3, preset: String) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var packed := ResourceLoader.load(path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return null
	inst.rotation_degrees.y = yaw_deg
	inst.scale = scl
	var aabb := _compute_mesh_aabb(inst)
	var snap_y := pos.y - aabb.position.y * scl.y
	inst.position = Vector3(pos.x, snap_y, pos.z)
	MaterialStylizer.stylize_node(inst, preset, true)
	parent.add_child(inst)
	return inst


func _append_grass_exclusion(pos2: Vector2, radius: float = 0.90) -> void:
	for existing in _grass_exclusions:
		var ep: Variant = existing.get("pos2", null)
		if ep is Vector2 and (ep as Vector2).distance_squared_to(pos2) < 0.01:
			existing["radius"] = maxf(float(existing.get("radius", 0.0)), radius)
			return
	_grass_exclusions.append({"pos2": pos2, "radius": radius})


func _enforce_grass_exclusions_on_upgraded_foliage() -> void:
	if _grass_exclusions.is_empty():
		return
	var upgrades := get_node_or_null("BattleVisualUpgrades")
	if upgrades == null:
		return
	var stack: Array[Node] = [upgrades]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MultiMeshInstance3D:
			var mmi := cur as MultiMeshInstance3D
			var cname := mmi.name.to_lower()
			if ("grass" in cname or "optiona" in cname or "flower" in cname) and mmi.multimesh != null:
				var mm := mmi.multimesh
				for idx in range(mm.instance_count):
					var xf := mm.get_instance_transform(idx)
					var p2 := Vector2(xf.origin.x, xf.origin.z)
					var blocked := false
					for ex in _grass_exclusions:
						var ep2 := ex.get("pos2", Vector2.ZERO) as Vector2
						var r := float(ex.get("radius", 0.90))
						if p2.distance_squared_to(ep2) < r * r:
							blocked = true
							break
					if blocked:
						xf.basis = Basis.IDENTITY.scaled(Vector3(0.0001, 0.0001, 0.0001))
						xf.origin.y -= 10.0
						mm.set_instance_transform(idx, xf)
		for ch in cur.get_children():
			stack.append(ch)


func _build_grass_sea() -> void:
	for a in allies:
		var hp_pos := Vector3(a.get("home_pos", Vector3.ZERO))
		_append_grass_exclusion(Vector2(hp_pos.x, hp_pos.z), 0.90)
	for e in enemies:
		var hp_pos := Vector3(e.get("home_pos", Vector3.ZERO))
		_append_grass_exclusion(Vector2(hp_pos.x, hp_pos.z), 0.90)

	_grass_mgr = GrassFieldManager.new()
	_grass_mgr.name = "BattleGrassSea"
	add_child(_grass_mgr)

	if BattleVisualUpgraderScript.get_battle_grass_mode() != "legacy":
		_grass_mgr.set_process(false)
		return

	var t_res: Dictionary = get_meta("terrain_data")
	var tufts := _grass_mgr.populate_grass(
		1,
		t_res["textures"],
		t_res["splat_tex"],
		[],
		_grass_exclusions,
		34.0,
		0.40,
		1.0
	)
	var actors: Array[Node3D] = []
	for a in allies:
		var n := a.get("node") as Node3D
		if n != null:
			actors.append(n)
	for e in enemies:
		var n := e.get("node") as Node3D
		if n != null:
			actors.append(n)
	_grass_mgr.set_tracked_actors(actors)
	set_meta("grass_tufts", tufts)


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
			else:
				push_warning("[BattleAudio][WARN] Failed to load audio stream: " + path)
				print("[BattleAudio][WARN] Failed to load audio stream: ", path)
		else:
			push_warning("[BattleAudio][WARN] Missing CC0 audio file: " + path)
			print("[BattleAudio][WARN] Missing CC0 audio file: ", path)

	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		var target_bgm := "battle_boss" if _is_boss_mill_encounter() else "battle_normal"
		var cur_bgm := str(am.call("get_current_bgm_key")) if am.has_method("get_current_bgm_key") else ""
		if cur_bgm != target_bgm and am.has_method("play_bgm"):
			am.call("play_bgm", target_bgm, 0.65, false)
		if am.has_method("set_ambient_mode"):
			am.call("set_ambient_mode", "field", 0.65)


func _play_sfx(key: String, pitch_jitter: float = 0.03, volume_db_offset: float = 0.0) -> void:
	_sfx_play_counts[key] = int(_sfx_play_counts.get(key, 0)) + 1
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.call("play_sfx", key, pitch_jitter, volume_db_offset)
		return
	var stream := _sfx_streams.get(key, null) as AudioStream
	if stream == null:
		print("[BattleAudio][WARN] Cannot play missing sfx key: ", key)
		return
	if _sfx_players.is_empty():
		return
	var p := _sfx_players[_sfx_rr_idx % _sfx_players.size()]
	_sfx_rr_idx += 1
	p.stream = stream
	p.play()


func _load_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	if ResourceLoader.exists(path):
		var tex := ResourceLoader.load(path) as Texture2D
		if tex != null:
			_tex_cache[path] = tex
			return tex
	push_warning("[BattleUI] Missing texture: " + path)
	return null


func _resolve_ui_theme() -> Theme:
	if GameState.ui_theme != null:
		return GameState.ui_theme
	if ResourceLoader.exists(FALLBACK_UI_THEME_PATH):
		return ResourceLoader.load(FALLBACK_UI_THEME_PATH) as Theme
	return null


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "BattleHUD"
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

	# 1. Top-Left: Walnut Ribbon + 6 Circular Portrait Turn-Order Bar
	_turn_anchor = Control.new()
	_turn_anchor.name = "TurnOrderAnchor"
	_turn_anchor.position = Vector2(24, 18)
	_turn_anchor.custom_minimum_size = Vector2(536, 132)
	_turn_anchor.size = Vector2(536, 132)
	_turn_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.add_child(_turn_anchor)

	_turn_ribbon = _TurnTrackRibbon.new()
	_turn_ribbon.name = "TurnOrderWoodRibbon"
	_turn_ribbon.position = Vector2(18, 22)
	_turn_ribbon.size = Vector2(490, 56)
	_turn_ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_turn_anchor.add_child(_turn_ribbon)

	_turn_order_hbox = HBoxContainer.new()
	_turn_order_hbox.name = "TurnOrderQueue"
	_turn_order_hbox.position = Vector2(0, 0)
	_turn_order_hbox.add_theme_constant_override("separation", 8)
	_turn_order_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_turn_anchor.add_child(_turn_order_hbox)

	# 2. Top-Center: Battle Action / Skill Banner (Scheme A ParchmentCompact interface for Item 8)
	_banner_panel = PanelContainer.new()
	_banner_panel.name = "SkillBannerPanel"
	_banner_panel.theme_type_variation = &"BannerPanel"
	_banner_panel.anchor_left = 0.5
	_banner_panel.anchor_right = 0.5
	_banner_panel.offset_left = -280
	_banner_panel.offset_right = 280
	_banner_panel.offset_top = 22
	_banner_panel.offset_bottom = 82
	_banner_panel.visible = false
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.add_child(_banner_panel)

	_banner_label = Label.new()
	_banner_label.theme_type_variation = &"TitleLabel"
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_label.add_theme_font_size_override("font_size", 24)
	_banner_panel.add_child(_banner_label)

	# 3. 3D Projected Target Overhead Arrow + Floating Parchment Nameplate (replaces legacy target list & yellow cone)
	_target_cursor_ctrl = Control.new()
	_target_cursor_ctrl.name = "TargetOverheadCursor"
	_target_cursor_ctrl.visible = false
	_target_cursor_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.add_child(_target_cursor_ctrl)

	_target_arrow_rect = TextureRect.new()
	_target_arrow_rect.name = "TargetDownFeather"
	_target_arrow_rect.texture = _load_tex(KIT_DIR + "cursor_target_down.png")
	_target_arrow_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_target_arrow_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_target_arrow_rect.size = Vector2(34, 98)
	_target_arrow_rect.position = Vector2(-17, -104)
	_target_arrow_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_target_cursor_ctrl.add_child(_target_arrow_rect)

	_target_nameplate = PanelContainer.new()
	_target_nameplate.name = "TargetNameplate"
	_target_nameplate.theme_type_variation = &"ParchmentCompact"
	_target_nameplate.custom_minimum_size = Vector2(250, 0)
	_target_nameplate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_target_cursor_ctrl.add_child(_target_nameplate)

	var np_margin := MarginContainer.new()
	np_margin.add_theme_constant_override("margin_left", 10)
	np_margin.add_theme_constant_override("margin_right", 10)
	np_margin.add_theme_constant_override("margin_top", 4)
	np_margin.add_theme_constant_override("margin_bottom", 4)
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

	# 4. Floating Damage / Heal / Crit / MISS Numbers Layer
	_float_layer = Control.new()
	_float_layer.name = "FloatingNumbersLayer"
	_float_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_float_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.add_child(_float_layer)

	# 5. Bottom-Left: Main 5-Command ParchmentWindow + Side Submenu ParchmentCompact
	_cmd_panel = PanelContainer.new()
	_cmd_panel.name = "CommandWindowPanel"
	_cmd_panel.theme_type_variation = &"ParchmentWindow"
	_cmd_panel.anchor_top = 1.0
	_cmd_panel.anchor_bottom = 1.0
	_cmd_panel.offset_left = 68
	_cmd_panel.offset_right = 292
	_cmd_panel.offset_top = -352
	_cmd_panel.offset_bottom = -26
	_root_ctrl.add_child(_cmd_panel)

	_main_cmd_vbox = VBoxContainer.new()
	_main_cmd_vbox.add_theme_constant_override("separation", 6)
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

	# Side compact submenu popup (Skill / Item)
	_sub_cmd_panel = PanelContainer.new()
	_sub_cmd_panel.name = "SubCommandPanel"
	_sub_cmd_panel.theme_type_variation = &"ParchmentWindow"
	_sub_cmd_panel.anchor_top = 1.0
	_sub_cmd_panel.anchor_bottom = 1.0
	_sub_cmd_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_sub_cmd_panel.offset_left = 322
	_sub_cmd_panel.offset_right = 686
	_sub_cmd_panel.offset_top = -236
	_sub_cmd_panel.offset_bottom = -26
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
	_sub_cmd_hint.custom_minimum_size = Vector2(316, 0)
	_sub_cmd_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_cmd_hint.add_theme_font_size_override("font_size", 15)
	sub_wrap.add_child(_sub_cmd_hint)

	# 6. Bottom-Right: Party Status Window + Shared Shimmer Limit Gauge + Delayed HP/MP Bars
	_status_panel = PanelContainer.new()
	_status_panel.name = "PartyStatusPanel"
	_status_panel.theme_type_variation = &"ParchmentWindow"
	_status_panel.anchor_left = 1.0
	_status_panel.anchor_right = 1.0
	_status_panel.anchor_top = 1.0
	_status_panel.anchor_bottom = 1.0
	_status_panel.offset_left = -644
	_status_panel.offset_right = -28
	_status_panel.offset_top = -368
	_status_panel.offset_bottom = -26
	_root_ctrl.add_child(_status_panel)

	var st_vbox := VBoxContainer.new()
	st_vbox.add_theme_constant_override("separation", 6)
	_status_panel.add_child(st_vbox)

	var lim_top_spacer := Control.new()
	lim_top_spacer.custom_minimum_size = Vector2(0, 8)
	lim_top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st_vbox.add_child(lim_top_spacer)

	var lim_hbox := HBoxContainer.new()
	lim_hbox.add_theme_constant_override("separation", 10)
	lim_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	st_vbox.add_child(lim_hbox)

	var lim_title := Label.new()
	lim_title.text = "极限槽"
	lim_title.theme_type_variation = &"TitleLabel"
	lim_title.add_theme_font_size_override("font_size", 20)
	lim_title.custom_minimum_size = Vector2(68, 0)
	lim_hbox.add_child(lim_title)

	_limit_gauge_bar = DelayedGaugeBar.LimitGaugeBar.new()
	_limit_gauge_bar.name = "SharedLimitGauge"
	_limit_gauge_bar.custom_minimum_size = Vector2(440, 62)
	_limit_gauge_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if ui_theme != null:
		_limit_gauge_bar.set_fonts(
			ui_theme.get_font("font", &"NumericLabel"),
			ui_theme.get_font("font", &"TitleLabel")
		)
	_limit_gauge_bar.set_limit_immediate(GameState.limit_gauge)
	lim_hbox.add_child(_limit_gauge_bar)

	st_vbox.add_child(HSeparator.new())

	_party_rows_vbox = VBoxContainer.new()
	_party_rows_vbox.add_theme_constant_override("separation", 6)
	st_vbox.add_child(_party_rows_vbox)

	for ally in allies:
		var uid: String = ally["uid"]
		var row_wrap := Control.new()
		row_wrap.name = "PartyRow_" + uid
		row_wrap.custom_minimum_size = Vector2(540, 62)
		row_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_party_rows_vbox.add_child(row_wrap)

		var row_hl := _ActiveRowHighlight.new()
		row_hl.set_anchors_preset(Control.PRESET_FULL_RECT)
		row_hl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_wrap.add_child(row_hl)

		var row_pad := MarginContainer.new()
		row_pad.set_anchors_preset(Control.PRESET_FULL_RECT)
		row_pad.add_theme_constant_override("margin_left", 8)
		row_pad.add_theme_constant_override("margin_right", 6)
		row_pad.add_theme_constant_override("margin_top", 3)
		row_pad.add_theme_constant_override("margin_bottom", 3)
		row_wrap.add_child(row_pad)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row_pad.add_child(row)

		var port_frame := PanelContainer.new()
		port_frame.theme_type_variation = &"PortraitFramePanel"
		port_frame.custom_minimum_size = Vector2(56, 56)
		port_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(port_frame)

		var port_tex := TextureRect.new()
		port_tex.custom_minimum_size = Vector2(48, 48)
		port_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		port_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		port_tex.texture = _load_tex(PORTRAITS_2D_DIR + uid + "_0.png")
		port_frame.add_child(port_tex)

		var name_lbl := Label.new()
		name_lbl.text = ally["name"]
		name_lbl.theme_type_variation = &"TitleLabel"
		name_lbl.custom_minimum_size = Vector2(68, 0)
		name_lbl.add_theme_font_size_override("font_size", 22)
		name_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(name_lbl)

		# HP Column
		var hp_col := VBoxContainer.new()
		hp_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hp_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hp_col.add_theme_constant_override("separation", 3)
		row.add_child(hp_col)

		var hp_head := HBoxContainer.new()
		hp_col.add_child(hp_head)
		var hp_tag := Label.new()
		hp_tag.text = "HP"
		hp_tag.theme_type_variation = &"NumericLabel"
		hp_tag.add_theme_font_size_override("font_size", 15)
		hp_tag.add_theme_color_override("font_color", Color("#4B3323"))
		hp_head.add_child(hp_tag)

		var hp_lbl := Label.new()
		hp_lbl.theme_type_variation = &"NumericLabel"
		hp_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		hp_lbl.add_theme_font_size_override("font_size", 18)
		hp_head.add_child(hp_lbl)

		var hp_bar := DelayedGaugeBar.new()
		hp_bar.custom_minimum_size = Vector2(180, 22)
		hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hp_bar.setup(DelayedGaugeBar.Mode.HP, float(ally["max_hp"]), float(ally["hp"]))
		hp_col.add_child(hp_bar)

		# MP Column
		var mp_col := VBoxContainer.new()
		mp_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mp_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mp_col.add_theme_constant_override("separation", 3)
		row.add_child(mp_col)

		var mp_head := HBoxContainer.new()
		mp_col.add_child(mp_head)
		var mp_tag := Label.new()
		mp_tag.text = "MP"
		mp_tag.theme_type_variation = &"NumericLabel"
		mp_tag.add_theme_font_size_override("font_size", 15)
		mp_tag.add_theme_color_override("font_color", Color("#264B77"))
		mp_head.add_child(mp_tag)

		var mp_lbl := Label.new()
		mp_lbl.theme_type_variation = &"NumericLabel"
		mp_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		mp_lbl.add_theme_font_size_override("font_size", 18)
		mp_head.add_child(mp_lbl)

		var mp_bar := DelayedGaugeBar.new()
		mp_bar.custom_minimum_size = Vector2(142, 22)
		mp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mp_bar.setup(DelayedGaugeBar.Mode.MP, float(ally["max_mp"]), float(ally["mp"]))
		mp_col.add_child(mp_bar)

		_party_ui_refs[uid] = {
			"row_wrap": row_wrap,
			"row_hl": row_hl,
			"port_frame": port_frame,
			"port_tex": port_tex,
			"name_lbl": name_lbl,
			"hp_bar": hp_bar,
			"hp_lbl": hp_lbl,
			"mp_bar": mp_bar,
			"mp_lbl": mp_lbl,
		}

	# 6b. Item 8 Skill Scroll & Limit Break Cut-in Overlay (Full-Rect adaptive, above battle HUD, below settlement modal)
	_skill_banner_overlay = SkillBannerOverlayScript.new()
	_skill_banner_overlay.name = "SkillBannerOverlay"
	_skill_banner_overlay.set_sfx_callback(Callable(self, "_play_sfx"))
	_root_ctrl.add_child(_skill_banner_overlay)

	# 7. Center Settlement Modal (Victory / Defeat) + Dimmer Backdrop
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
	_result_panel.anchor_left = 0.0
	_result_panel.anchor_right = 0.0
	_result_panel.anchor_top = 0.0
	_result_panel.anchor_bottom = 0.0
	_result_panel.size = Vector2(670, 460)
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
	_result_body.custom_minimum_size = Vector2(590, 0)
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
	_result_retry_btn.custom_minimum_size = Vector2(180, 48)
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
	_result_confirm_btn.text = "返回晨风镇 [Enter]"
	_result_confirm_btn.theme_type_variation = &"LimitReadyButton"
	_result_confirm_btn.focus_mode = Control.FOCUS_NONE
	_result_confirm_btn.custom_minimum_size = Vector2(220, 48)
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

	# 8. Top-Most Floating Feather Menu Cursor (follows main / sub / settlement buttons)
	_menu_cursor = TextureRect.new()
	_menu_cursor.name = "FeatherMenuCursor"
	_menu_cursor.texture = _load_tex(KIT_DIR + "cursor_menu_right.png")
	_menu_cursor.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_menu_cursor.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_menu_cursor.size = Vector2(84, 29)
	_menu_cursor.visible = false
	_menu_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.add_child(_menu_cursor)

	# 9. Subtle Top-Right Audio Settings / Credits Hint Button (toggles AudioSettingsOverlay)
	_audio_hint_btn = Button.new()
	_audio_hint_btn.name = "BattleAudioHintBtn"
	_audio_hint_btn.theme_type_variation = &"SubCommandButton"
	_audio_hint_btn.focus_mode = Control.FOCUS_NONE
	_audio_hint_btn.text = "♪ [M] 音量/署名"
	_audio_hint_btn.add_theme_font_size_override("font_size", 15)
	_audio_hint_btn.pressed.connect(_toggle_audio_settings_overlay)
	_root_ctrl.add_child(_audio_hint_btn)

	# 10. Subtle Opening Camera Sweep Skip Prompt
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


func _warmup_battle_ui_and_shaders() -> void:
	# 1. Pre-cache shared projectile SphereMeshes so Lina/Mage casts allocate minimal resources mid-turn
	_cached_proj_core_mesh = SphereMesh.new()
	_cached_proj_core_mesh.radius = 0.14
	_cached_proj_core_mesh.height = 0.28
	_cached_proj_core_mesh.radial_segments = 10
	_cached_proj_core_mesh.rings = 5

	_cached_proj_halo_mesh = SphereMesh.new()
	_cached_proj_halo_mesh.radius = 0.28
	_cached_proj_halo_mesh.height = 0.56
	_cached_proj_halo_mesh.radial_segments = 10
	_cached_proj_halo_mesh.rings = 5

	_cached_proj_trail_mesh = SphereMesh.new()
	_cached_proj_trail_mesh.radius = 0.5
	_cached_proj_trail_mesh.height = 1.0
	_cached_proj_trail_mesh.radial_segments = 6
	_cached_proj_trail_mesh.rings = 3

	# 2. Pre-rasterize PopupNumberLabel glyphs (including "暴击") & compile SkillBanner stroke reveal shader
	if _root_ctrl != null:
		var warm_ui := Control.new()
		warm_ui.name = "BattleUIWarmupHost"
		warm_ui.modulate.a = 0.004
		warm_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root_ctrl.add_child(warm_ui)

		for fsz in [[36, 9], [36, 11], [40, 9], [40, 11], [42, 9], [42, 11], [56, 11], [56, 13], [59, 11], [59, 13]]:
			var wl := Label.new()
			wl.theme_type_variation = &"PopupNumberLabel"
			wl.text = "暴击 -0123456789+! MISS HP MP 铁卫防御"
			wl.add_theme_font_size_override("font_size", int(fsz[0]))
			wl.add_theme_constant_override("outline_size", int(fsz[1]))
			wl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			warm_ui.add_child(wl)

		var settle_chars := "★战斗胜利★获得经验值晨风金币获得道具治疗草药×1击退北门草原魔物全队整装准备返回晨风镇向莫里斯复命返回晨风镇[Enter]艾伦巴隆莉娜HP/0123456789+EXPG无法战斗失败……"
		for pair in [[&"TitleLabel", 18], [&"TitleLabel", 28], [&"NumericLabel", 15], [&"NumericLabel", 20], [&"BodyLabel", 16], [&"", 20]]:
			var sl := Label.new()
			if not String(pair[0]).is_empty():
				sl.theme_type_variation = pair[0]
			sl.text = settle_chars
			sl.add_theme_font_size_override("font_size", int(pair[1]))
			sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			warm_ui.add_child(sl)

		for uid in ["aren", "baron", "lina"]:
			_load_tex(PORTRAITS_2D_DIR + uid + "_0.png")
		for k_icon in ["icon_limit.png", "icon_skill.png", "icon_item.png"]:
			_load_tex(KIT_DIR + k_icon)

		var stroke_sh: Shader = null
		if ResourceLoader.exists("res://shaders/ui_brush_stroke_reveal.gdshader"):
			stroke_sh = ResourceLoader.load("res://shaders/ui_brush_stroke_reveal.gdshader") as Shader
		for img_p in [
			"res://assets/ui_round5/skill_banners/sprites/scroll_body_9slice.png",
			"res://assets/ui_round5/skill_banners/sprites/scroll_roller_left.png",
			"res://assets/ui_round5/skill_banners/sprites/scroll_roller_right.png",
			"res://assets/ui_round5/skill_banners/sprites/limit_slash_ribbon.png",
			"res://assets/ui_round5/skill_banners/sprites/limit_trio_cutin.png",
			"res://assets/ui_round5/skill_banners/sprites/limit_seal_ji.png",
			"res://assets/ui_round5/skill_banners/calligraphy/skill_liefengzhan.png",
			"res://assets/ui_round5/skill_banners/calligraphy/skill_tieweizhenji.png",
			"res://assets/ui_round5/skill_banners/calligraphy/skill_xinghuiyuliao.png",
			"res://assets/ui_round5/skill_banners/calligraphy/skill_chenfengheji.png",
		]:
			var tex := _load_tex(img_p)
			if tex != null:
				var tr := TextureRect.new()
				tr.texture = tex
				tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				tr.size = Vector2(8, 8)
				tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
				if stroke_sh != null and "calligraphy" in img_p:
					var sm := ShaderMaterial.new()
					sm.shader = stroke_sh
					sm.set_shader_parameter("u_progress", 0.5)
					tr.material = sm
				warm_ui.add_child(tr)

		get_tree().create_timer(0.32, true, false, true).timeout.connect(func():
			if is_instance_valid(warm_ui):
				warm_ui.queue_free()
		)

	# 2b. Pre-load SkillBannerOverlay assets & run a zero-visibility 2-frame GPU texture/shader warmup
	for ogg_p in [
		"res://assets/audio/ui_round5/sfx_skill_scroll.ogg",
		"res://assets/audio/ui_round5/sfx_limit_burst.ogg",
	]:
		if ResourceLoader.exists(ogg_p):
			ResourceLoader.load(ogg_p)
	if _skill_banner_overlay != null and is_instance_valid(_skill_banner_overlay):
		for elem_k in ["wind", "fire", "ice", "lightning", "light"]:
			_skill_banner_overlay._load_tex("res://assets/ui_round5/skill_banners/sprites/elem_strip_%s.png" % elem_k)
			_skill_banner_overlay._load_tex("res://assets/ui_round5/skill_banners/sprites/elem_badge_%s.png" % elem_k)
		for cal_k in ["skill_liefengzhan.png", "skill_tieweizhenji.png", "skill_xinghuiyuliao.png", "skill_chenfengheji.png"]:
			_skill_banner_overlay._load_tex("res://assets/ui_round5/skill_banners/calligraphy/" + cal_k)
		_co_warmup_skill_banner()

	# 3. Pre-warm unshaded opaque & alpha projectile SphereMesh pipelines inside frustum
	if battle_cam != null and _vfx_root != null:
		var pw := Node3D.new()
		pw.name = "ProjWarmupRig"
		pw.position = battle_cam.global_position - battle_cam.global_basis.z * 2.5
		pw.scale = Vector3.ONE * 0.001
		_vfx_root.add_child(pw)

		var cm := StandardMaterial3D.new()
		cm.albedo_color = Color(2.0, 2.0, 1.5, 1.0)
		cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var cmi := MeshInstance3D.new()
		cmi.mesh = _cached_proj_core_mesh
		cmi.material_override = cm
		cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pw.add_child(cmi)

		var hm := StandardMaterial3D.new()
		hm.albedo_color = Color(1.5, 1.5, 1.5, 0.5)
		hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var hmi := MeshInstance3D.new()
		hmi.mesh = _cached_proj_halo_mesh
		hmi.material_override = hm
		hmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pw.add_child(hmi)

		get_tree().create_timer(0.32, true, false, true).timeout.connect(func():
			if is_instance_valid(pw):
				pw.queue_free()
		)


func _co_warmup_skill_banner() -> void:
	if _skill_banner_overlay == null or not is_instance_valid(_skill_banner_overlay):
		return
	_skill_banner_overlay.modulate.a = 0.002
	_skill_banner_overlay.preview_banner("烈风斩", "wind", false, 0.5)
	if _result_panel != null and is_instance_valid(_result_panel):
		_result_panel.modulate.a = 0.002
		_result_panel.visible = true
	if _result_dimmer != null and is_instance_valid(_result_dimmer):
		_result_dimmer.modulate.a = 0.002
		_result_dimmer.visible = true
	await get_tree().process_frame
	if _result_panel != null and is_instance_valid(_result_panel):
		_result_panel.visible = false
		_result_panel.modulate.a = 1.0
	if _result_dimmer != null and is_instance_valid(_result_dimmer):
		_result_dimmer.visible = false
		_result_dimmer.modulate.a = 1.0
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


func _on_ui_scale_changed(_new_scale: float) -> void:
	_apply_hud_ui_scale()


func _apply_hud_ui_scale() -> void:
	if _root_ctrl == null:
		return
	var sc := _get_ui_scale()
	var vp_size := _root_ctrl.size
	if vp_size.x < 100.0 or vp_size.y < 100.0:
		var vp := get_viewport()
		if vp != null:
			vp_size = vp.get_visible_rect().size
	if vp_size.x < 100.0 or vp_size.y < 100.0:
		vp_size = Vector2(1920.0, 1080.0)

	# Top-Left TurnOrderAnchor (pivot at top-left (0, 0))
	if _turn_anchor != null:
		_turn_anchor.position = Vector2(24.0, 18.0)
		_turn_anchor.pivot_offset = Vector2.ZERO
		_turn_anchor.scale = Vector2(sc, sc)

	# Top-Right Audio Hint Pill (pivot at top-right (width, 0))
	if _audio_hint_btn != null:
		var bw := 166.0
		var bh := 36.0
		_audio_hint_btn.size = Vector2(bw, bh)
		_audio_hint_btn.position = Vector2(vp_size.x - 24.0 - bw, 18.0)
		_audio_hint_btn.pivot_offset = Vector2(bw, 0.0)
		_audio_hint_btn.scale = Vector2(sc, sc)

	# Bottom-Left CommandWindowPanel (pivot at bottom-left (0, height))
	var cmd_left := roundf(62.0 * sc)
	var cmd_w := 224.0
	var cmd_h := 326.0
	var bottom_pad := 26.0
	if _cmd_panel != null:
		_cmd_panel.anchor_left = 0.0
		_cmd_panel.anchor_right = 0.0
		_cmd_panel.anchor_top = 0.0
		_cmd_panel.anchor_bottom = 0.0
		_cmd_panel.size = Vector2(cmd_w, cmd_h)
		_cmd_panel.position = Vector2(cmd_left, vp_size.y - bottom_pad - cmd_h)
		_cmd_panel.pivot_offset = Vector2(0.0, cmd_h)
		_cmd_panel.scale = Vector2(sc, sc)

	# SubCommandPanel positioned dynamically to the RIGHT of scaled CommandWindowPanel
	_position_sub_cmd_panel(sc, vp_size)

	# Bottom-Right PartyStatusPanel (pivot at bottom-right (width, height))
	var st_w := 616.0
	var st_h := 342.0
	if _status_panel != null:
		_status_panel.anchor_left = 0.0
		_status_panel.anchor_right = 0.0
		_status_panel.anchor_top = 0.0
		_status_panel.anchor_bottom = 0.0
		_status_panel.size = Vector2(st_w, st_h)
		_status_panel.position = Vector2(vp_size.x - 28.0 - st_w, vp_size.y - bottom_pad - st_h)
		_status_panel.pivot_offset = Vector2(st_w, st_h)
		_status_panel.scale = Vector2(sc, sc)

	# Center SettlementPanel (pivot at center)
	if _result_panel != null:
		_result_panel.anchor_left = 0.0
		_result_panel.anchor_right = 0.0
		_result_panel.anchor_top = 0.0
		_result_panel.anchor_bottom = 0.0
		var rmin := _result_panel.get_combined_minimum_size()
		var rsz := Vector2(clampf(maxf(670.0, rmin.x), 670.0, 740.0), clampf(rmin.y, 440.0, 500.0))
		_result_panel.size = rsz
		_result_panel.position = (vp_size - rsz) * 0.5
		_result_panel.pivot_offset = rsz * 0.5
		_result_panel.scale = Vector2(sc, sc)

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


func _position_sub_cmd_panel(sc: float = -1.0, vp_size: Vector2 = Vector2.ZERO) -> void:
	if _sub_cmd_panel == null or _cmd_panel == null:
		return
	if sc < 0.0:
		sc = _get_ui_scale()
	if vp_size.x < 100.0 or vp_size.y < 100.0:
		vp_size = _root_ctrl.size if (_root_ctrl != null and _root_ctrl.size.x > 100.0) else Vector2(1920.0, 1080.0)
	_sub_cmd_panel.anchor_left = 0.0
	_sub_cmd_panel.anchor_right = 0.0
	_sub_cmd_panel.anchor_top = 0.0
	_sub_cmd_panel.anchor_bottom = 0.0
	var min_sz := _sub_cmd_panel.get_combined_minimum_size()
	var sub_w := clampf(maxf(364.0, min_sz.x), 364.0, 410.0)
	var sub_h := clampf(min_sz.y, 196.0, 276.0)
	_sub_cmd_panel.size = Vector2(sub_w, sub_h)
	var cmd_right := _cmd_panel.position.x + _cmd_panel.size.x * sc
	var sub_x := cmd_right + 34.0 * sc
	var sub_y := vp_size.y - 26.0 - sub_h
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
	btn.custom_minimum_size = Vector2(180, 46)
	btn.icon = _load_tex(KIT_DIR + icon_file)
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
	for g in _arena_gears:
		var gn := g["node"] as Node3D
		if gn != null:
			gn.rotate_object_local(Vector3.UP, float(g["speed"]) * delta)
	var t := Time.get_ticks_msec() * 0.001
	_update_turn_slot_pulse(t)
	_update_low_hp_alerts(t)
	_update_target_overhead_cursor(t)
	_update_menu_cursor(delta, t)


func _update_turn_slot_pulse(t: float) -> void:
	if _turn_slot_zero != null and is_instance_valid(_turn_slot_zero):
		var pulse := 0.5 + 0.5 * sin(t * 3.8)
		var sc := 1.0 + 0.042 * pulse
		_turn_slot_zero.pivot_offset = _turn_slot_zero.size * 0.5
		_turn_slot_zero.scale = Vector2(sc, sc)
		_turn_slot_zero.modulate = Color(1.0 + 0.08 * pulse, 1.0 + 0.05 * pulse, 0.96 + 0.04 * pulse, 1.0)


func _update_low_hp_alerts(t: float) -> void:
	for ally in allies:
		var uid: String = ally["uid"]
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


func _update_target_overhead_cursor(t: float) -> void:
	if _target_cursor_ctrl == null:
		return
	var show_cursor := (
		awaiting_player_input
		and not action_busy
		and not battle_over
		and _menu_state == MenuState.SELECT_TARGET
		and battle_cam != null
	)
	if not show_cursor:
		_target_cursor_ctrl.visible = false
		return

	var tgt := _get_current_selected_target()
	if tgt.is_empty() or not is_instance_valid(tgt.get("node")):
		_target_cursor_ctrl.visible = false
		return

	var t_node := tgt["node"] as Node3D
	var top_y := float(tgt.get("visual_top_y", 1.65))
	var world_head := t_node.global_position + Vector3(0.0, top_y + 0.14, 0.0)
	if battle_cam.is_position_behind(world_head):
		_target_cursor_ctrl.visible = false
		return

	var head_sp := battle_cam.unproject_position(world_head)
	var vp_size := get_viewport().get_visible_rect().size
	var sc := _get_ui_scale()
	var bob := sin(t * 5.0) * 6.0 * sc
	_target_cursor_ctrl.visible = true
	_target_cursor_ctrl.scale = Vector2(sc, sc)
	_target_cursor_ctrl.position = Vector2(
		clampf(head_sp.x, 125.0 * sc, vp_size.x - 125.0 * sc),
		clampf(head_sp.y + bob, 155.0 * sc, vp_size.y - 110.0 * sc)
	)
	if _target_nameplate != null:
		var np_sz := _target_nameplate.get_combined_minimum_size()
		if _target_nameplate.size.x > np_sz.x:
			np_sz = _target_nameplate.size
		_target_nameplate.position = Vector2(-np_sz.x * 0.5, -104.0 - np_sz.y)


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
		if a["hp"] > 0:
			all_units.append(a)
	for e in enemies:
		if e["hp"] > 0:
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
	_prune_dead_from_queue()
	_ensure_valid_enemy_target()
	_ensure_valid_ally_target()
	_exit_interactive_menus()
	_update_all_ui()

	if active_unit["side"] == "ally":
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
		_limit_btn.text = "极限合击" if limit_ready else "极限"
		_limit_btn.theme_type_variation = &"LimitReadyButton" if limit_ready else &"CommandButton"

	if _skill_btn != null and not active_unit.is_empty() and active_unit["side"] == "ally":
		_skill_btn.disabled = int(active_unit["mp"]) < int(active_unit["skill_mp"])

	for ally in allies:
		var uid: String = ally["uid"]
		var ui: Dictionary = _party_ui_refs.get(uid, {})
		if ui.is_empty():
			continue
		var hp := int(ally["hp"])
		var max_hp := int(ally["max_hp"])
		var mp := int(ally["mp"])
		var max_mp := int(ally["max_mp"])
		var is_active: bool = (not active_unit.is_empty() and active_unit["uid"] == uid)

		var row_hl := ui.get("row_hl") as _ActiveRowHighlight
		if row_hl != null:
			row_hl.set_active(is_active)

		var port_frame := ui.get("port_frame") as PanelContainer
		if port_frame != null:
			port_frame.modulate = Color(1.12, 1.06, 0.90, 1.0) if is_active else (Color(0.58, 0.54, 0.52, 0.85) if hp <= 0 else Color.WHITE)

		var name_lbl := ui["name_lbl"] as Label
		name_lbl.text = ally["name"]
		name_lbl.add_theme_color_override("font_color", Color("#7D3E0A") if is_active else (Color("#7B6B5C") if hp <= 0 else Color("#2A1E1B")))

		var hp_bar := ui["hp_bar"] as DelayedGaugeBar
		if hp_bar != null:
			hp_bar.set_gauge_value(float(hp), float(max_hp))
		(ui["hp_lbl"] as Label).text = "%d/%d" % [hp, max_hp]

		var mp_bar := ui["mp_bar"] as DelayedGaugeBar
		if mp_bar != null:
			mp_bar.set_gauge_value(float(mp), float(max_mp))
		(ui["mp_lbl"] as Label).text = "%d/%d" % [mp, max_mp]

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
		var uid: String = str(u.get("uid", ""))
		var is_ally: bool = (str(u.get("side", "ally")) == "ally")
		var port_fname: String = TURN_PORTRAIT_FILES.get(uid, "aren.png")
		var port_path := PORTRAITS_TURN_DIR + port_fname
		if not ResourceLoader.exists(port_path):
			port_path = PORTRAITS_TURN_DIR + ("skeleton_warrior.png" if not is_ally else "aren.png")
		var port_tex := _load_tex(port_path)

		if idx == 0:
			# Current actor: enlarged (~1.28x portrait diameter) with golden sun frame & ally/enemy ribbon
			var slot0 := Control.new()
			slot0.name = "TurnSlot_0_Active"
			slot0.custom_minimum_size = Vector2(ACTIVE_SIZE, ACTIVE_SIZE + 8.0)
			slot0.size = Vector2(ACTIVE_SIZE, ACTIVE_SIZE + 8.0)
			slot0.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			slot0.mouse_filter = Control.MOUSE_FILTER_IGNORE

			var ribbon_src := _load_tex(KIT_DIR + ("turn_slot_ally.png" if is_ally else "turn_slot_enemy.png"))
			if ribbon_src != null:
				var ribbon_tex := AtlasTexture.new()
				ribbon_tex.atlas = ribbon_src
				ribbon_tex.region = Rect2(50, 146, 72, 50)
				var rib_rect := TextureRect.new()
				rib_rect.texture = ribbon_tex
				rib_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				rib_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				rib_rect.size = Vector2(40, 28)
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
			frame_rect.texture = _load_tex(KIT_DIR + "turn_slot_active.png")
			frame_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			frame_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			frame_rect.size = Vector2(ACTIVE_SIZE, ACTIVE_SIZE)
			frame_rect.position = Vector2.ZERO
			frame_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot0.add_child(frame_rect)

			_turn_slot_zero = slot0
			_turn_order_hbox.add_child(slot0)
		else:
			var slot_w := roundf(172.0 * NORM_SCALE) # 72px
			var slot_h := roundf(196.0 * NORM_SCALE) # 82px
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
			var p_diam := roundf(126.0 * NORM_SCALE) # 53px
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
			frame_rect.texture = _load_tex(frame_path)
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
	# Always clear previous 3D outline highlight first
	if _last_highlighted_model != null and is_instance_valid(_last_highlighted_model):
		MaterialStylizer.set_target_highlight(_last_highlighted_model, false)
		_last_highlighted_model = null

	if not awaiting_player_input or action_busy or battle_over or _menu_state != MenuState.SELECT_TARGET:
		return

	var tgt := _get_current_selected_target()
	if tgt.is_empty():
		return

	var model := tgt.get("model") as Node
	if model != null and is_instance_valid(model):
		var hl_col := Color("#88F0B4") if _target_scope == TargetScope.ALLY_SINGLE else Color("#FFD147")
		MaterialStylizer.set_target_highlight(model, true, hl_col, 0.016)
		_last_highlighted_model = model

	if _target_name_lbl != null:
		var tname := str(tgt.get("name", ""))
		if str(tgt.get("uid", "")) == "ranger_captain":
			if bool(tgt.get("shield_active", false)):
				tname += " · 护盾架势"
			elif bool(tgt.get("boss_charged", false)):
				tname += " · 黑雾蓄力"
			else:
				tname += " · 破盾失衡"
		_target_name_lbl.text = tname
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
	if _last_highlighted_model != null and is_instance_valid(_last_highlighted_model):
		MaterialStylizer.set_target_highlight(_last_highlighted_model, false)
		_last_highlighted_model = null
	for a in allies:
		var m := a.get("model") as Node
		if m != null and is_instance_valid(m):
			MaterialStylizer.set_target_highlight(m, false)
	for e in enemies:
		var m := e.get("model") as Node
		if m != null and is_instance_valid(m):
			MaterialStylizer.set_target_highlight(m, false)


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
	btn.custom_minimum_size = Vector2(280, 42)
	btn.icon = _load_tex(KIT_DIR + "icon_skill.png")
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
		var iid: String = str(item.get("id", ""))
		var cnt: int = int(item.get("count", 0))
		var desc: String = str(item.get("desc", ""))
		var cap_idx := idx

		var btn := Button.new()
		btn.text = "%s  ×%d" % [str(item.get("name", "")), cnt]
		btn.theme_type_variation = &"SubCommandButton"
		btn.focus_mode = Control.FOCUS_NONE
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.expand_icon = true
		btn.custom_minimum_size = Vector2(280, 42)
		btn.icon = _load_tex(KIT_DIR + "icon_item.png")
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
		var sx := float(i)
		var n := u.get("node") as Node3D
		if n != null and battle_cam != null:
			sx = battle_cam.unproject_position(n.global_position).x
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
	if battle_cam == null:
		return -1
	var pool: Array[Dictionary] = enemies if _target_scope == TargetScope.ENEMY_SINGLE else allies
	var best_idx := -1
	var best_dist := 999999.0
	for i in range(pool.size()):
		var u := pool[i]
		if int(u["hp"]) <= 0:
			continue
		var n := u.get("node") as Node3D
		if n == null:
			continue
		var top_y := float(u.get("visual_top_y", 1.6))
		var p_foot := battle_cam.unproject_position(n.global_position)
		var p_head := battle_cam.unproject_position(n.global_position + Vector3(0.0, top_y, 0.0))
		var min_y := minf(p_head.y, p_foot.y) - 24.0
		var max_y := maxf(p_head.y, p_foot.y) + 20.0
		var center := Vector2((p_foot.x + p_head.x) * 0.5, (min_y + max_y) * 0.5)
		if absf(screen_pos.x - center.x) <= 64.0 and screen_pos.y >= min_y and screen_pos.y <= max_y:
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
	_show_banner("%s 发起攻击！" % active_unit["name"])

	await _perform_hero_normal_attack(active_unit, target)
	_p0_s03_ally_actions_done += 1
	GameState.add_limit(20.0)
	_sync_party_to_gamestate()
	_update_all_ui()
	await get_tree().create_timer(0.24).timeout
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
	_show_banner("%s 使用了【%s】！" % [active_unit["name"], item["name"]])

	MaterialStylizer.play_anim(active_unit["anim"], "cast", 0.1, true)
	await get_tree().create_timer(0.32).timeout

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
	var t_pos := (target_ally["node"] as Node3D).global_position
	if int(item["heal_hp"]) > 0:
		var heal := int(item["heal_hp"])
		target_ally["hp"] = min(int(target_ally["max_hp"]), int(target_ally["hp"]) + heal)
		if _vfx_mgr != null:
			_vfx_mgr.spawn_heal_motes(t_pos)
		else:
			_spawn_vfx_burst(t_pos + Vector3(0, 0.9, 0), Color("#38B04A"), 16)
		_spawn_floating_text(t_pos, "+%d HP" % heal, Color("#38B04A"), 40, false, "heal")
	elif int(item["heal_mp"]) > 0:
		var m_rec := int(item["heal_mp"])
		target_ally["mp"] = min(int(target_ally["max_mp"]), int(target_ally["mp"]) + m_rec)
		if _vfx_mgr != null:
			_vfx_mgr.spawn_magic_circle(t_pos, "ice", 0.85, 0.88)
		_spawn_vfx_burst(t_pos + Vector3(0, 0.9, 0), Color("#4EA8DE"), 16)
		_spawn_floating_text(t_pos, "+%d MP" % m_rec, Color("#4EA8DE"), 40, false, "mp")

	_p0_s03_ally_actions_done += 1
	_sync_party_to_gamestate()
	_update_all_ui()
	await get_tree().create_timer(0.45).timeout
	MaterialStylizer.play_anim(active_unit["anim"], "idle", 0.15)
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
	active_unit["mp"] = min(int(active_unit["max_mp"]), int(active_unit["mp"]) + 5)
	_play_sfx("defend_guard")
	_show_banner("%s 举起武器严阵防御！(MP +5)" % active_unit["name"])
	var u_pos := (active_unit["node"] as Node3D).global_position
	if _vfx_mgr != null:
		_vfx_mgr.spawn_magic_circle(u_pos, "light", 0.78, 0.82)
	_spawn_floating_text(u_pos, "防御 +5 MP", Color("#7CC6FE"), 34, false, "mp")
	_p0_s03_ally_actions_done += 1
	_sync_party_to_gamestate()
	_update_all_ui()
	await get_tree().create_timer(0.58).timeout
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

	# Stage 1: tight heroic trio close-up right before & alongside Design 2 cut-in
	if _cam_director != null:
		_cam_director.play_limit_sequence_pre_cutin()
		await get_tree().create_timer(0.20, true, false, true).timeout

	await _play_skill_banner_await(str(active_unit.get("name", "全员")), "晨风合击", "wind", true)

	# Stage 2: camera orbits from hero trio across meadow while trio channels R6 skills + floor magic circles
	if _cam_director != null:
		_cam_director.play_limit_sequence_orbit()
	_play_sfx("cast_charge")

	var hero_elems := {"aren": "wind", "baron": "fire", "lina": "light"}
	for a in allies:
		if int(a["hp"]) > 0:
			var a_uid := str(a["uid"])
			var skill_clip := "%s_skill" % a_uid
			MaterialStylizer.play_anim(a["anim"], skill_clip, 0.08, true)
			var a_pos := (a["node"] as Node3D).global_position
			if _vfx_mgr != null:
				_vfx_mgr.spawn_magic_circle(a_pos, str(hero_elems.get(a_uid, "wind")), 1.22, 1.24)
			else:
				_spawn_vfx_burst(a_pos + Vector3(0, 1.0, 0), Color("#FFD166"), 24)

	await get_tree().create_timer(0.46, true, false, true).timeout

	# Stage 3: wide impact pull-back + simultaneous Wind/Fire/Light bursts + hit_crit + heavy shake + hitstop
	if _cam_director != null:
		_cam_director.play_limit_sequence_impact_wide()
		_cam_director.trigger_shake(0.22, 0.42)
	_play_sfx("hit_crit")
	_play_sfx("magic_wind", 0.02, -2.0)
	_play_sfx("magic_light", 0.02, -2.0)
	if _vfx_mgr != null:
		_vfx_mgr.trigger_hitstop(0.075, 0.05)

	var living_enemies: Array[Dictionary] = []
	for en in enemies:
		if int(en["hp"]) > 0:
			living_enemies.append(en)

	var impact_elems := ["wind", "fire", "light"]
	var hit_seq_idx := 0
	for idx in range(enemies.size()):
		var en := enemies[idx]
		if int(en["hp"]) > 0:
			var dmg := 175
			en["hp"] = max(0, int(en["hp"]) - dmg)
			var epos := (en["node"] as Node3D).global_position
			if _vfx_mgr != null:
				var elem_tag := str(impact_elems[idx % impact_elems.size()])
				_vfx_mgr.spawn_elemental_hit(elem_tag, epos)
				if idx == 0 and living_enemies.size() == 1:
					_vfx_mgr.spawn_elemental_hit("fire", epos + Vector3(0.35, 0.0, 0.25))
					_vfx_mgr.spawn_elemental_hit("light", epos + Vector3(-0.35, 0.0, -0.25))
				_vfx_mgr.spawn_hit_sparks(epos + Vector3(0.0, 0.9, 0.0), Color("#FFD166"), true)
			else:
				_spawn_vfx_burst(epos + Vector3(0, 0.8, 0), Color("#FF9F1C"), 34)
			_spawn_floating_text(epos, "-%d!" % dmg, Color("#FFB703"), 40, true, "crit", float(hit_seq_idx) * 0.11, hit_seq_idx)
			hit_seq_idx += 1
			_pulse_hit_flash(en["model"])
			if int(en["hp"]) <= 0:
				_handle_enemy_defeat(en)
			else:
				MaterialStylizer.play_anim(en["anim"], "hit", 0.08, true)

	_update_all_ui()
	await get_tree().create_timer(0.78).timeout

	for a in allies:
		if int(a["hp"]) > 0:
			MaterialStylizer.play_anim(a["anim"], "idle", 0.15)

	var any_enemy_left := false
	for en in enemies:
		if int(en["hp"]) > 0:
			any_enemy_left = true
			break
	if any_enemy_left and _cam_director != null:
		_cam_director.return_home(0.35)
		await get_tree().create_timer(0.35).timeout

	_hide_banner()
	action_busy = false
	_advance_to_next_turn()


func _cam_look_at(pt: Vector3) -> void:
	if battle_cam != null:
		battle_cam.look_at(pt, Vector3.UP)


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
	if en_uid == "ranger_captain":
		var tc := int(enemy.get("turn_counter", 0)) + 1
		enemy["turn_counter"] = tc
		if bool(enemy.get("boss_charged", false)):
			enemy["boss_charged"] = false
			_show_banner("%s 挥剑释放【黑雾重劈】！" % enemy["name"])
			await _perform_boss_black_mist_cleave(enemy, target)
		elif tc % 2 == 1:
			enemy["boss_charged"] = true
			var e_node := enemy["node"] as Node3D
			MaterialStylizer.play_anim(enemy["anim"], "cast", 0.08, true)
			_play_sfx("cast_charge")
			if e_node != null:
				if _vfx_mgr != null:
					_vfx_mgr.spawn_magic_circle(e_node.global_position, "fire", 1.35, 1.30)
				_spawn_floating_text(e_node.global_position, "黑雾蓄力", Color("#C77DFF"), 40, true, "skill")
			_show_banner("骸化巡林队长剑刃黑雾凝聚，准备重劈！")
			await get_tree().create_timer(0.75).timeout
			MaterialStylizer.play_anim(enemy["anim"], "idle", 0.14)
		else:
			_show_banner("%s 挥斩逼近 %s！" % [enemy["name"], target["name"]])
			await _perform_enemy_melee_strike(enemy, target)
	elif en_uid == "skeleton_mage":
		var elem := "ice" if (_mage_cast_counter % 2 == 0) else "lightning"
		_mage_cast_counter += 1
		var elem_cn := "冰晶箭" if elem == "ice" else "雷霆落击"
		_show_banner("%s 咏唱【%s】攻击 %s！" % [enemy["name"], elem_cn, target["name"]])
		await _perform_mage_ranged_spell(enemy, target, elem)
	else:
		_show_banner("%s 扑向 %s！" % [enemy["name"], target["name"]])
		await _perform_enemy_melee_strike(enemy, target)

	_p0_s03_enemy_actions_done += 1
	GameState.add_limit(22.0)
	_sync_party_to_gamestate()
	_update_all_ui()
	await get_tree().create_timer(0.24).timeout
	_hide_banner()
	action_busy = false
	_advance_to_next_turn()


func _calc_strike_damage(attacker: Dictionary, defender: Dictionary, mult: float) -> int:
	var base_atk := int(attacker["atk"])
	var def_stat := int(defender["def"])
	var raw_dmg: int = int(round(maxf(8.0, float(base_atk) * mult - float(def_stat) * 0.45)))
	if bool(defender.get("defending", false)):
		raw_dmg = max(4, int(round(float(raw_dmg) * 0.5)))
	return raw_dmg


func _face_node_toward(node: Node3D, target_pos: Vector3) -> void:
	if node == null:
		return
	var d := target_pos - node.global_position
	d.y = 0.0
	if d.length_squared() > 0.0004:
		node.rotation.y = atan2(-d.x, -d.z)


func _apply_hit_impact(defender: Dictionary, dmg: int, hit_pos: Vector3, spark_col: Color, is_heavy: bool, hitstop_sec: float, trigger_reaction: bool = true, hit_slot: int = -1, text_delay_sec: float = 0.0) -> void:
	var final_dmg := dmg
	if bool(defender.get("shield_active", false)):
		final_dmg = max(4, int(round(float(dmg) * 0.65)))
		_play_sfx("block_clink")
	defender["hp"] = max(0, int(defender["hp"]) - final_dmg)
	var def_node: Node3D = defender["node"]
	var is_enemy_target: bool = (defender["side"] == "enemy")
	var txt_col := Color("#FFF8E6") if is_enemy_target else Color("#FF4D4F")
	var f_kind := "damage_enemy" if is_enemy_target else "damage_ally"
	if _vfx_mgr != null:
		_vfx_mgr.spawn_hit_sparks(hit_pos, spark_col, is_heavy)
		if hitstop_sec > 0.005:
			_vfx_mgr.trigger_hitstop(hitstop_sec, 0.05)
	else:
		_spawn_vfx_burst(hit_pos, spark_col, 20)
	_spawn_floating_text(def_node.global_position, "-%d" % final_dmg, txt_col, 42, false, f_kind, text_delay_sec, hit_slot)
	_pulse_hit_flash(defender["model"])

	if trigger_reaction:
		if int(defender["hp"]) <= 0:
			if is_enemy_target:
				_handle_enemy_defeat(defender)
			else:
				MaterialStylizer.play_anim(defender["anim"], "death", 0.08, true)
		else:
			MaterialStylizer.play_anim(defender["anim"], "hit", 0.08, true)


func _handle_enemy_defeat(en: Dictionary) -> void:
	if bool(en.get("dissolved", false)):
		return
	en["dissolved"] = true
	MaterialStylizer.play_anim(en["anim"], "death", 0.08, true)
	_play_sfx("monster_die")
	var en_node := en.get("node") as Node3D
	var en_model := en.get("model") as Node3D
	if _vfx_mgr != null and en_node != null and is_instance_valid(en_node):
		_dissolve_pending_count += 1
		await _vfx_mgr.play_monster_dissolve(en_model, en_node.global_position, 0.72)
		if is_instance_valid(en_node):
			en_node.visible = false
		_dissolve_pending_count = maxi(0, _dissolve_pending_count - 1)
	elif en_node != null and is_instance_valid(en_node):
		en_node.visible = false


func _perform_hero_normal_attack(attacker: Dictionary, defender: Dictionary) -> void:
	var uid := str(attacker.get("uid", ""))
	var att_node: Node3D = attacker["node"]
	var def_node: Node3D = defender["node"]
	var home_pos: Vector3 = attacker["home_pos"]
	var home_yaw := float(attacker.get("home_yaw", 90.0))

	if _cam_director != null:
		_cam_director.focus_normal_attack(att_node.global_position, def_node.global_position)

	if uid == "lina":
		# Lina stays at ally formation position and casts a glowing ranged arcane orb
		_face_node_toward(att_node, def_node.global_position)
		MaterialStylizer.play_anim(attacker["anim"], "lina_attack", 0.08, true)
		if _vfx_mgr != null:
			_vfx_mgr.spawn_magic_circle(att_node.global_position, "light", 0.96, 0.90)
		_play_sfx("cast_charge")
		await get_tree().create_timer(0.36).timeout
		_play_sfx("swing_staff")
		await get_tree().create_timer(0.09).timeout
		var fwd := (def_node.global_position - att_node.global_position)
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3(-1, 0, 0)
		var start_pos := att_node.global_position + fwd * 0.45 + Vector3(0.0, 1.28, 0.0)
		var hit_pos := def_node.global_position + Vector3(0.0, 0.85, 0.0)
		await _launch_magic_projectile(start_pos, hit_pos, Color("#F5C760"), Color("#FFFCE6"), 0.25)
		var raw_dmg := _calc_strike_damage(attacker, defender, 1.0)
		_play_sfx("hit_enemy")
		_apply_hit_impact(defender, raw_dmg, hit_pos, Color("#FFE28A"), false, 0.055, true)
		await get_tree().create_timer(0.32).timeout
		if int(defender["hp"]) > 0:
			MaterialStylizer.play_anim(defender["anim"], "idle", 0.14)
		att_node.rotation_degrees.y = home_yaw
		MaterialStylizer.play_anim(attacker["anim"], "idle", 0.12)
		if _cam_director != null:
			_cam_director.return_home(0.30)
		return

	var dir_to_def := (def_node.global_position - home_pos)
	dir_to_def.y = 0.0
	var dist := dir_to_def.length()
	var fwd := dir_to_def.normalized() if dist > 0.001 else Vector3(-1, 0, 0)
	var stop_pos: Vector3 = home_pos + fwd * maxf(dist - 1.45, 0.5)
	stop_pos.y = get_terrain_height(stop_pos.x, stop_pos.z)

	_face_node_toward(att_node, def_node.global_position)
	MaterialStylizer.play_anim(attacker["anim"], "run", 0.08)
	var dash_tw := create_tween()
	dash_tw.tween_property(att_node, "global_position", stop_pos, 0.22)
	await dash_tw.finished

	var raw_dmg := _calc_strike_damage(attacker, defender, 1.0)
	var hit_pos := def_node.global_position + Vector3(0.0, 0.90, 0.0)

	if uid == "aren":
		MaterialStylizer.play_anim(attacker["anim"], "aren_attack", 0.06, true)
		await get_tree().create_timer(0.28).timeout
		var dmg1 := int(floor(float(raw_dmg) * 0.48))
		var dmg2 := raw_dmg - dmg1
		_play_sfx("swing_sword_1")
		_play_sfx("hit_slash")
		if _vfx_mgr != null:
			_vfx_mgr.spawn_slash_trail(att_node.global_position + Vector3(0.0, 0.95, 0.0), fwd, Color("#7AE5C2"), -28.0, 1.32, 0.22)
		_apply_hit_impact(defender, dmg1, hit_pos, Color("#FFE28A"), false, 0.0, false, 0, 0.0)
		MaterialStylizer.play_anim(defender["anim"], "hit", 0.06, true)
		await get_tree().create_timer(0.27).timeout
		_play_sfx("swing_sword_2")
		_play_sfx("hit_enemy")
		if _vfx_mgr != null:
			_vfx_mgr.spawn_slash_trail(att_node.global_position + Vector3(0.0, 0.92, 0.0), fwd, Color("#FFD166"), 18.0, 1.44, 0.24)
		_apply_hit_impact(defender, dmg2, hit_pos, Color("#FFD166"), true, 0.060, true, 1, 0.05)
		await get_tree().create_timer(0.36).timeout
	elif uid == "baron":
		MaterialStylizer.play_anim(attacker["anim"], "baron_attack", 0.06, true)
		await get_tree().create_timer(0.35).timeout
		_play_sfx("swing_heavy")
		await get_tree().create_timer(0.18).timeout
		_play_sfx("hit_heavy")
		if _vfx_mgr != null:
			_vfx_mgr.spawn_slash_trail(att_node.global_position + Vector3(0.0, 1.05, 0.0), fwd, Color("#FFB347"), -72.0, 1.50, 0.26)
		if _cam_director != null:
			_cam_director.trigger_shake(0.10, 0.20)
		_apply_hit_impact(defender, raw_dmg, hit_pos, Color("#FF9E2C"), true, 0.070, true)
		await get_tree().create_timer(0.42).timeout
	else:
		await _perform_melee_strike(attacker, defender, 1.0, Color("#FFD166"))

	if int(defender["hp"]) > 0:
		MaterialStylizer.play_anim(defender["anim"], "idle", 0.14)

	MaterialStylizer.play_anim(attacker["anim"], "walk", 0.1)
	var back_tw := create_tween()
	back_tw.tween_property(att_node, "global_position", home_pos, 0.22)
	await back_tw.finished
	att_node.rotation_degrees.y = home_yaw
	MaterialStylizer.play_anim(attacker["anim"], "idle", 0.12)
	if _cam_director != null:
		_cam_director.return_home(0.30)


func _perform_hero_offensive_skill(attacker: Dictionary, defender: Dictionary) -> void:
	var uid := str(attacker.get("uid", ""))
	var att_node: Node3D = attacker["node"]
	var def_node: Node3D = defender["node"]
	var home_pos: Vector3 = attacker["home_pos"]
	var home_yaw := float(attacker.get("home_yaw", 90.0))
	var elem := "wind" if uid == "aren" else "fire"
	var mult := 1.85 if uid == "aren" else 1.60

	if _cam_director != null:
		_cam_director.focus_skill(uid, home_pos, def_node.global_position)
	if _vfx_mgr != null:
		_vfx_mgr.spawn_magic_circle(att_node.global_position, elem, 1.25, 1.22)
	_play_sfx("cast_charge")
	await get_tree().create_timer(0.18).timeout

	var dir_to_def := (def_node.global_position - home_pos)
	dir_to_def.y = 0.0
	var dist := dir_to_def.length()
	var fwd := dir_to_def.normalized() if dist > 0.001 else Vector3(-1, 0, 0)
	var stop_pos: Vector3 = home_pos + fwd * maxf(dist - 1.45, 0.5)
	stop_pos.y = get_terrain_height(stop_pos.x, stop_pos.z)

	_face_node_toward(att_node, def_node.global_position)
	MaterialStylizer.play_anim(attacker["anim"], "run", 0.08)
	var dash_tw := create_tween()
	dash_tw.tween_property(att_node, "global_position", stop_pos, 0.20)
	await dash_tw.finished

	var raw_dmg := _calc_strike_damage(attacker, defender, mult)
	var hit_pos := def_node.global_position + Vector3(0.0, 0.90, 0.0)

	if uid == "aren":
		MaterialStylizer.play_anim(attacker["anim"], "aren_skill", 0.06, true)
		var d1 := raw_dmg / 3
		var d2 := raw_dmg / 3
		var d3 := raw_dmg - d1 - d2

		await get_tree().create_timer(0.26).timeout
		_play_sfx("swing_sword_1")
		if bool(defender.get("shield_active", false)):
			_break_boss_shield(defender)
		if _vfx_mgr != null:
			_vfx_mgr.spawn_slash_trail(att_node.global_position + Vector3(0.0, 0.95, 0.0), fwd, Color("#47B89A"), -26.0, 1.38, 0.22)
		_apply_hit_impact(defender, d1, hit_pos, Color("#8CE9B8"), false, 0.0, false, 0, 0.0)
		MaterialStylizer.play_anim(defender["anim"], "hit", 0.06, true)

		await get_tree().create_timer(0.27).timeout
		_play_sfx("swing_sword_2")
		_play_sfx("hit_slash")
		if _vfx_mgr != null:
			_vfx_mgr.spawn_slash_trail(att_node.global_position + Vector3(0.0, 0.98, 0.0), fwd, Color("#A8F5D4"), 24.0, 1.45, 0.22)
		_apply_hit_impact(defender, d2, hit_pos, Color("#F5E28C"), false, 0.0, false, 1, 0.05)

		await get_tree().create_timer(0.40).timeout
		_play_sfx("magic_wind")
		if _vfx_mgr != null:
			_vfx_mgr.spawn_slash_trail(att_node.global_position + Vector3(0.0, 0.90, 0.0), fwd, Color("#47B89A"), -8.0, 1.58, 0.26)
			_vfx_mgr.spawn_elemental_hit("wind", def_node.global_position)
		if _cam_director != null:
			_cam_director.trigger_shake(0.11, 0.22)
		_apply_hit_impact(defender, d3, hit_pos, Color("#47B89A"), true, 0.070, true, 2, 0.10)
		await get_tree().create_timer(0.36).timeout
	else:
		# Baron: 铁卫震击 (Fire slam + bastion shield stance)
		MaterialStylizer.play_anim(attacker["anim"], "baron_skill", 0.06, true)
		await get_tree().create_timer(0.38).timeout
		_play_sfx("swing_heavy")
		await get_tree().create_timer(0.27).timeout
		_play_sfx("magic_fire")
		_play_sfx("hit_heavy")
		if bool(defender.get("shield_active", false)):
			_break_boss_shield(defender)
		if _vfx_mgr != null:
			_vfx_mgr.spawn_slash_trail(att_node.global_position + Vector3(0.0, 1.0, 0.0), fwd, Color("#E84E27"), -80.0, 1.56, 0.28)
			_vfx_mgr.spawn_elemental_hit("fire", def_node.global_position)
		if _cam_director != null:
			_cam_director.trigger_shake(0.15, 0.28)
		_apply_hit_impact(defender, raw_dmg, hit_pos, Color("#FFC44D"), true, 0.075, true)
		await get_tree().create_timer(0.28).timeout
		_play_sfx("defend_guard")
		_spawn_floating_text(att_node.global_position, "铁卫防御", Color("#F5C760"), 30, false, "mp")
		await get_tree().create_timer(0.34).timeout

	if int(defender["hp"]) > 0:
		MaterialStylizer.play_anim(defender["anim"], "idle", 0.14)

	MaterialStylizer.play_anim(attacker["anim"], "walk", 0.1)
	var back_tw := create_tween()
	back_tw.tween_property(att_node, "global_position", home_pos, 0.22)
	await back_tw.finished
	att_node.rotation_degrees.y = home_yaw
	MaterialStylizer.play_anim(attacker["anim"], "idle", 0.12)
	if _cam_director != null:
		_cam_director.return_home(0.32)


func _perform_lina_heal_skill(caster: Dictionary) -> void:
	var caster_node: Node3D = caster["node"]
	if _cam_director != null:
		_cam_director.focus_skill("lina", caster_node.global_position, caster_node.global_position)
	if _vfx_mgr != null:
		_vfx_mgr.spawn_magic_circle(caster_node.global_position, "light", 1.38, 1.28)
	_play_sfx("cast_charge")
	MaterialStylizer.play_anim(caster["anim"], "lina_skill", 0.08, true)

	await get_tree().create_timer(0.68).timeout
	_play_sfx("magic_light")
	_play_sfx("heal_chime")

	var living_center := Vector3.ZERO
	var living_cnt := 0
	for a in allies:
		if int(a["hp"]) > 0:
			living_center += (a["node"] as Node3D).global_position
			living_cnt += 1
	if living_cnt > 0:
		living_center /= float(living_cnt)
		if _vfx_mgr != null:
			_vfx_mgr.spawn_elemental_hit("light", living_center)

	var heal_idx := 0
	for a in allies:
		if int(a["hp"]) > 0:
			var heal_amt := 75
			a["hp"] = min(int(a["max_hp"]), int(a["hp"]) + heal_amt)
			var apos := (a["node"] as Node3D).global_position
			if _vfx_mgr != null:
				_vfx_mgr.spawn_heal_motes(apos)
			else:
				_spawn_vfx_burst(apos + Vector3(0, 0.9, 0), Color("#38B04A"), 18)
			_spawn_floating_text(apos, "+%d" % heal_amt, Color("#38B04A"), 40, false, "heal", float(heal_idx) * 0.09, heal_idx)
			heal_idx += 1

	await get_tree().create_timer(0.58).timeout
	MaterialStylizer.play_anim(caster["anim"], "idle", 0.15)
	if _cam_director != null:
		_cam_director.return_home(0.32)


func _perform_mage_ranged_spell(enemy: Dictionary, defender: Dictionary, elem_tag: String) -> void:
	var att_node: Node3D = enemy["node"]
	var def_node: Node3D = defender["node"]
	var home_yaw := float(enemy.get("home_yaw", -90.0))

	_face_node_toward(att_node, def_node.global_position)
	MaterialStylizer.play_anim(enemy["anim"], "cast", 0.08, true)
	if _vfx_mgr != null:
		_vfx_mgr.spawn_magic_circle(att_node.global_position, "dark", 1.12, 1.15)
	_play_sfx("cast_charge")

	await get_tree().create_timer(0.36).timeout
	var fwd := (def_node.global_position - att_node.global_position)
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3(1, 0, 0)
	var start_pos := att_node.global_position + fwd * 0.45 + Vector3(0.0, 1.25, 0.0)
	var hit_pos := def_node.global_position + Vector3(0.0, 0.85, 0.0)
	var main_c := Color("#4AB8F2") if elem_tag == "ice" else Color("#9B6BFF")
	var acc_c := Color("#E6FAFF") if elem_tag == "ice" else Color("#FFE85C")
	await _launch_magic_projectile(start_pos, hit_pos, main_c, acc_c, 0.26)

	var raw_dmg := _calc_strike_damage(enemy, defender, 1.0)
	if _vfx_mgr != null:
		_vfx_mgr.spawn_elemental_hit(elem_tag, def_node.global_position)
	_play_sfx("magic_" + elem_tag)
	_play_sfx("block_clink" if bool(defender.get("defending", false)) else "hit_enemy")
	_apply_hit_impact(defender, raw_dmg, hit_pos, acc_c, false, 0.060, true)

	await get_tree().create_timer(0.38).timeout
	if int(defender["hp"]) > 0:
		MaterialStylizer.play_anim(defender["anim"], "idle", 0.14)
	att_node.rotation_degrees.y = home_yaw
	MaterialStylizer.play_anim(enemy["anim"], "idle", 0.12)


func _perform_enemy_melee_strike(enemy: Dictionary, defender: Dictionary) -> void:
	var att_node: Node3D = enemy["node"]
	var def_node: Node3D = defender["node"]
	var home_pos: Vector3 = enemy["home_pos"]
	var home_yaw := float(enemy.get("home_yaw", -90.0))
	var uid := str(enemy.get("uid", ""))

	var dir_to_def := (def_node.global_position - home_pos)
	dir_to_def.y = 0.0
	var dist := dir_to_def.length()
	var fwd := dir_to_def.normalized() if dist > 0.001 else Vector3(1, 0, 0)
	var stop_pos: Vector3 = home_pos + fwd * maxf(dist - 1.45, 0.5)
	stop_pos.y = get_terrain_height(stop_pos.x, stop_pos.z)

	_face_node_toward(att_node, def_node.global_position)
	MaterialStylizer.play_anim(enemy["anim"], "run", 0.08)
	var dash_tw := create_tween()
	dash_tw.tween_property(att_node, "global_position", stop_pos, 0.22)
	await dash_tw.finished

	MaterialStylizer.play_anim(enemy["anim"], "attack", 0.08, true)
	await get_tree().create_timer(0.32).timeout

	var raw_dmg := _calc_strike_damage(enemy, defender, 1.0)
	var hit_pos := def_node.global_position + Vector3(0.0, 0.85, 0.0)
	var is_defending := bool(defender.get("defending", false))
	var spark_col := Color("#56E390") if uid == "ai_slime" else Color("#D93848")

	if uid == "ai_slime":
		_play_sfx("monster_slime_atk")
	else:
		_play_sfx("swing_sword_1")
		if _vfx_mgr != null:
			_vfx_mgr.spawn_slash_trail(att_node.global_position + Vector3(0.0, 0.95, 0.0), fwd, Color("#D93848"), -28.0, 1.24, 0.22)
	_play_sfx("block_clink" if is_defending else "hit_enemy")
	_apply_hit_impact(defender, raw_dmg, hit_pos, spark_col, false, 0.055 if uid != "ai_slime" else 0.050, true)

	await get_tree().create_timer(0.32).timeout
	if int(defender["hp"]) > 0:
		MaterialStylizer.play_anim(defender["anim"], "idle", 0.14)

	MaterialStylizer.play_anim(enemy["anim"], "walk", 0.1)
	var back_tw := create_tween()
	back_tw.tween_property(att_node, "global_position", home_pos, 0.22)
	await back_tw.finished
	att_node.rotation_degrees.y = home_yaw
	MaterialStylizer.play_anim(enemy["anim"], "idle", 0.12)


func _launch_magic_projectile(from_pos: Vector3, to_pos: Vector3, main_col: Color, accent_col: Color, duration_sec: float = 0.26) -> void:
	var holder_parent: Node3D = _vfx_mgr if _vfx_mgr != null else _vfx_root
	var proj := Node3D.new()
	proj.name = "MagicProjectileVfx"
	holder_parent.add_child(proj)
	proj.global_position = from_pos

	if _cached_proj_core_mesh == null:
		_cached_proj_core_mesh = SphereMesh.new()
		_cached_proj_core_mesh.radius = 0.14
		_cached_proj_core_mesh.height = 0.28
		_cached_proj_core_mesh.radial_segments = 10
		_cached_proj_core_mesh.rings = 5
	var core_mat: Material
	if _vfx_mgr != null:
		core_mat = _vfx_mgr._make_unshaded_mat(accent_col, 2.5, 1.0)
	else:
		var cm := StandardMaterial3D.new()
		cm.albedo_color = Color(accent_col.r * 2.5, accent_col.g * 2.5, accent_col.b * 2.5, 1.0)
		cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		core_mat = cm

	var core_mi := MeshInstance3D.new()
	core_mi.mesh = _cached_proj_core_mesh
	core_mi.material_override = core_mat
	core_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	proj.add_child(core_mi)

	if _cached_proj_halo_mesh == null:
		_cached_proj_halo_mesh = SphereMesh.new()
		_cached_proj_halo_mesh.radius = 0.28
		_cached_proj_halo_mesh.height = 0.56
		_cached_proj_halo_mesh.radial_segments = 10
		_cached_proj_halo_mesh.rings = 5
	var halo_mat: Material
	if _vfx_mgr != null:
		halo_mat = _vfx_mgr._make_unshaded_mat(main_col, 1.85, 0.58)
	else:
		var hm := StandardMaterial3D.new()
		hm.albedo_color = Color(main_col.r * 1.85, main_col.g * 1.85, main_col.b * 1.85, 0.58)
		hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		halo_mat = hm

	var halo_mi := MeshInstance3D.new()
	halo_mi.mesh = _cached_proj_halo_mesh
	halo_mi.material_override = halo_mat
	halo_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	proj.add_child(halo_mi)

	var trail := CPUParticles3D.new()
	trail.amount = 16
	trail.lifetime = 0.24
	trail.explosiveness = 0.0
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trail.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	trail.emission_sphere_radius = 0.10
	trail.direction = (from_pos - to_pos).normalized()
	trail.spread = 24.0
	trail.initial_velocity_min = 1.2
	trail.initial_velocity_max = 2.6
	trail.gravity = Vector3.ZERO
	trail.scale_amount_min = 0.06
	trail.scale_amount_max = 0.14
	trail.color = Color.WHITE

	if _cached_proj_trail_mesh == null:
		_cached_proj_trail_mesh = SphereMesh.new()
		_cached_proj_trail_mesh.radius = 0.5
		_cached_proj_trail_mesh.height = 1.0
		_cached_proj_trail_mesh.radial_segments = 6
		_cached_proj_trail_mesh.rings = 3
	var tmat: Material
	if _vfx_mgr != null:
		tmat = _vfx_mgr._make_unshaded_mat(accent_col, 1.9, 0.85)
	else:
		var tm := StandardMaterial3D.new()
		tm.albedo_color = Color(accent_col.r * 1.9, accent_col.g * 1.9, accent_col.b * 1.9, 0.85)
		tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tmat = tm
	trail.material_override = tmat
	trail.mesh = _cached_proj_trail_mesh
	proj.add_child(trail)

	var mid := from_pos.lerp(to_pos, 0.5) + Vector3(0.0, 0.36, 0.0)
	var tw := create_tween()
	tw.tween_method(func(t: float):
		if not is_instance_valid(proj):
			return
		var a := from_pos.lerp(mid, t)
		var b := mid.lerp(to_pos, t)
		proj.global_position = a.lerp(b, t)
		var pulse := 1.0 + 0.16 * sin(t * 28.0)
		core_mi.scale = Vector3.ONE * pulse
		halo_mi.scale = Vector3.ONE * (1.15 - 0.15 * t)
	, 0.0, 1.0, maxf(0.10, duration_sec)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	if is_instance_valid(proj):
		trail.emitting = false
		core_mi.visible = false
		halo_mi.visible = false
		get_tree().create_timer(0.32, true, false, true).timeout.connect(func():
			if is_instance_valid(proj):
				proj.queue_free()
		)


func _perform_melee_strike(attacker: Dictionary, defender: Dictionary, mult: float, vfx_col: Color) -> void:
	var att_node: Node3D = attacker["node"]
	var def_node: Node3D = defender["node"]
	var home_pos: Vector3 = attacker["home_pos"]

	var dir_to_def := (def_node.global_position - home_pos)
	dir_to_def.y = 0.0
	var dist := dir_to_def.length()
	var stop_pos: Vector3 = home_pos + dir_to_def.normalized() * maxf(dist - 1.45, 0.5)
	stop_pos.y = get_terrain_height(stop_pos.x, stop_pos.z)

	MaterialStylizer.play_anim(attacker["anim"], "run", 0.08)
	var dash_tw := create_tween()
	dash_tw.tween_property(att_node, "global_position", stop_pos, 0.22)
	await dash_tw.finished

	MaterialStylizer.play_anim(attacker["anim"], "attack", 0.08, true)
	await get_tree().create_timer(0.36).timeout

	var raw_dmg := _calc_strike_damage(attacker, defender, mult)
	_apply_hit_impact(defender, raw_dmg, def_node.global_position + Vector3(0, 0.85, 0), vfx_col, false, 0.055, true)

	await get_tree().create_timer(0.32).timeout
	if int(defender["hp"]) > 0:
		MaterialStylizer.play_anim(defender["anim"], "idle", 0.14)

	MaterialStylizer.play_anim(attacker["anim"], "walk", 0.1)
	var back_tw := create_tween()
	back_tw.tween_property(att_node, "global_position", home_pos, 0.22)
	await back_tw.finished
	MaterialStylizer.play_anim(attacker["anim"], "idle", 0.12)


func _pulse_hit_flash(model: Node3D) -> void:
	if model == null:
		return
	var tw := create_tween()
	tw.tween_method(func(v: float): MaterialStylizer.set_hit_flash(model, v), 1.0, 0.0, 0.22)


func _spawn_vfx_burst(world_pos: Vector3, col: Color, count: int) -> void:
	var particles := CPUParticles3D.new()
	particles.amount = count
	particles.lifetime = 0.45
	particles.one_shot = true
	particles.local_coords = true
	particles.explosiveness = 0.95
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.direction = Vector3(0, 1, 0)
	particles.spread = 180.0
	particles.initial_velocity_min = 2.5
	particles.initial_velocity_max = 6.2
	particles.gravity = Vector3(0, -4.5, 0)
	particles.scale_amount_min = 0.24
	particles.scale_amount_max = 0.52
	particles.color = Color.WHITE

	if _cached_proj_trail_mesh == null:
		_cached_proj_trail_mesh = SphereMesh.new()
		_cached_proj_trail_mesh.radius = 0.5
		_cached_proj_trail_mesh.height = 1.0
		_cached_proj_trail_mesh.radial_segments = 6
		_cached_proj_trail_mesh.rings = 3
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(col.r * 1.8, col.g * 1.8, col.b * 1.8, 1.0)
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	particles.material_override = smat
	particles.mesh = _cached_proj_trail_mesh

	_vfx_root.add_child(particles)
	particles.global_position = world_pos
	particles.emitting = true
	get_tree().create_timer(1.0).timeout.connect(particles.queue_free)


func _spawn_floating_text(world_pos: Vector3, text: String, col: Color, font_size: int = 42, is_crit: bool = false, kind: String = "", delay_sec: float = 0.0, hit_slot: int = -1) -> void:
	if battle_cam == null or _float_layer == null:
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
			if display_text.begins_with("CRIT!"):
				display_text = "暴击" + display_text.substr(5)
			elif not display_text.begins_with("暴击"):
				display_text = "暴击 " + display_text
			final_size = int(round(float(maxi(font_size, 40)) * 1.40))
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
	var vp_size := get_viewport().get_visible_rect().size
	if vp_size.x < 100.0:
		vp_size = Vector2(1920.0, 1080.0)

	var raw_screen := battle_cam.unproject_position(world_pos + Vector3(0.0, 1.50, 0.0))

	# Distinct diagonal/fan offset + dynamic screen collision resolution so multi-hit numbers never stack
	var fan_presets: Array[Vector2] = [
		Vector2(-58.0, 10.0),
		Vector2(62.0, -34.0),
		Vector2(-12.0, -76.0),
		Vector2(86.0, -72.0),
		Vector2(-82.0, -52.0),
	]
	var slot_off := Vector2.ZERO
	if hit_slot >= 0:
		slot_off = fan_presets[hit_slot % fan_presets.size()] * text_sc
	else:
		slot_off = Vector2(randf_range(-20.0, 20.0), randf_range(-10.0, 10.0)) * text_sc

	var anchor := raw_screen + slot_off
	var min_sep_x := 148.0 * text_sc
	var min_sep_y := 52.0 * text_sc
	var near_simultaneous_cnt := 0

	for _pass in range(6):
		var bumped := false
		for rec in _recent_float_spawns:
			var prev_pt: Vector2 = rec.get("center", Vector2(-9999, -9999))
			var dx := anchor.x - prev_pt.x
			var dy := anchor.y - prev_pt.y
			if absf(dx) < min_sep_x and absf(dy) < min_sep_y:
				if _pass == 0 and absf(float(now_ms - int(rec.get("spawn_ms", 0)))) < 55.0:
					near_simultaneous_cnt += 1
				var push_dir := Vector2(1.0 if (_recent_float_spawns.size() % 2 == 0) else -1.0, -1.0)
				if absf(dy) < min_sep_y * 0.7:
					anchor.y = prev_pt.y - min_sep_y * 1.06
				else:
					anchor.x = prev_pt.x + push_dir.x * min_sep_x * 1.04
				bumped = true
				break
		if not bumped:
			break

	anchor.x = clampf(anchor.x, 180.0 * text_sc, vp_size.x - 180.0 * text_sc)
	anchor.y = clampf(anchor.y, 110.0 * text_sc, vp_size.y - 140.0 * text_sc)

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

	# Soft warm dark drop shadow behind main outlined label
	var shadow_lbl := Label.new()
	shadow_lbl.theme_type_variation = &"PopupNumberLabel"
	shadow_lbl.text = display_text
	shadow_lbl.position = Vector2(3, 4)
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

	var base_x := holder.position.x
	var base_y := holder.position.y
	var peak_scale := Vector2(1.30, 1.30) * text_sc if is_crit else Vector2(1.18, 1.18) * text_sc
	var rest_scale := Vector2.ONE * text_sc

	var tw := create_tween()
	if eff_delay > 0.005:
		tw.tween_interval(eff_delay)
	if resolved_kind == "miss":
		tw.tween_property(holder, "modulate:a", 1.0, 0.08)
		tw.parallel().tween_property(holder, "scale", Vector2(1.08, 1.08) * text_sc, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(holder, "position:y", base_y - 28.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(holder, "position:x", base_x - 14.0, 0.07)
		tw.parallel().tween_property(holder, "scale", rest_scale, 0.09)
		tw.tween_property(holder, "position:x", base_x + 12.0, 0.08)
		tw.tween_property(holder, "position:x", base_x - 7.0, 0.07)
		tw.tween_property(holder, "position:x", base_x, 0.07)
		tw.tween_property(holder, "position:y", base_y - 46.0, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(holder, "modulate:a", 0.0, 0.30).set_delay(0.06)
	else:
		# Bounce physics up-surge -> settle back -> hover -> fade out
		tw.tween_property(holder, "modulate:a", 1.0, 0.08)
		tw.parallel().tween_property(holder, "scale", peak_scale, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(holder, "position:y", base_y - (56.0 if is_crit else 46.0), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(holder, "scale", rest_scale, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		tw.parallel().tween_property(holder, "position:y", base_y - (42.0 if is_crit else 34.0), 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(holder, "position:y", base_y - 68.0, 0.54).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(holder, "modulate:a", 0.0, 0.32).set_delay(0.24)
	tw.finished.connect(holder.queue_free)


func spawn_showcase_number(world_pos: Vector3, kind: String, amount: int = 128, delay_sec: float = 0.0, hit_slot: int = -1) -> void:
	match kind:
		"crit":
			_spawn_floating_text(world_pos, "-%d!" % amount, Color("#FFB703"), 42, true, "crit", delay_sec, hit_slot)
		"heal":
			_spawn_floating_text(world_pos, "+%d HP" % amount, Color("#38B04A"), 40, false, "heal", delay_sec, hit_slot)
		"mp":
			_spawn_floating_text(world_pos, "+%d MP" % amount, Color("#4EA8DE"), 38, false, "mp", delay_sec, hit_slot)
		"miss":
			_spawn_floating_text(world_pos, "MISS", Color("#F1F5F9"), 40, false, "miss", delay_sec, hit_slot)
		"damage_ally":
			_spawn_floating_text(world_pos, "-%d" % amount, Color("#FF4D4F"), 42, false, "damage_ally", delay_sec, hit_slot)
		_:
			_spawn_floating_text(world_pos, "-%d" % amount, Color("#FFF8E6"), 42, false, "damage_enemy", delay_sec, hit_slot)


## Unified Item 8 Skill Banner interface: Design 1 scroll unroll (normal skills) & Design 2 Limit Break cut-in.
func play_skill_banner(unit_name: String, skill_name: String, element_tag: String = "", is_limit: bool = false) -> void:
	_hide_banner()
	if not is_limit and not battle_over:
		_set_combat_hud_panels_visible(true)
	if _skill_banner_overlay != null and is_instance_valid(_skill_banner_overlay):
		_skill_banner_overlay.play_banner(skill_name, element_tag, is_limit)
		return
	if _banner_panel == null or _banner_label == null:
		return
	_play_sfx("limit_burst" if is_limit else "skill_scroll")
	if is_limit:
		_banner_label.text = "★ 极限必杀 · %s！！" % skill_name
		_banner_label.add_theme_color_override("font_color", Color("#9A3A04"))
	else:
		_banner_label.text = "%s · 【%s】" % [unit_name, skill_name]
		_banner_label.add_theme_color_override("font_color", Color("#5E3415"))
	_banner_panel.set_meta(&"element_tag", element_tag)
	_banner_panel.set_meta(&"is_limit", is_limit)
	_banner_panel.visible = true
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_panel.pivot_offset = _banner_panel.size * 0.5
	_banner_panel.scale = Vector2(0.86, 0.86)
	_banner_panel.modulate.a = 0.0
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.parallel().tween_property(_banner_panel, "modulate:a", 1.0, 0.14)


func _set_combat_hud_panels_visible(vis: bool) -> void:
	if _turn_anchor != null:
		_turn_anchor.visible = vis
	if _cmd_panel != null:
		_cmd_panel.visible = vis
	if _status_panel != null:
		_status_panel.visible = vis
	if _audio_hint_btn != null:
		_audio_hint_btn.visible = vis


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


## Reusable QA / preview hook for capturing all 5 elements, mid-stroke brush writing, and Limit Break cut-in.
func preview_skill_banner(skill_name: String, element_tag: String = "wind", is_limit: bool = false, frozen_progress: float = -1.0) -> void:
	_hide_banner()
	_set_combat_hud_panels_visible(not is_limit)
	if _skill_banner_overlay != null and is_instance_valid(_skill_banner_overlay):
		_skill_banner_overlay.preview_banner(skill_name, element_tag, is_limit, frozen_progress)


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
	var any_enemy := false
	for e in enemies:
		if int(e["hp"]) > 0:
			any_enemy = true
			break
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


func _run_victory_ceremony() -> void:
	_victory_ceremony_active = true
	awaiting_player_input = false
	action_busy = true
	_exit_interactive_menus()

	# Wait cleanly for any ongoing enemy death dissolve shaders to finish before victory pan.
	var wait_elapsed := 0.0
	while _dissolve_pending_count > 0 and wait_elapsed < 1.35 and is_inside_tree():
		await get_tree().process_frame
		wait_elapsed += get_process_delta_time()
	if is_inside_tree():
		await get_tree().create_timer(0.28).timeout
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

	var allies_center := Vector3.ZERO
	var ally_cnt := 0
	for a in allies:
		var a_node := a.get("node") as Node3D
		if a_node != null and is_instance_valid(a_node) and int(a.get("hp", 0)) > 0:
			allies_center += a_node.global_position
			ally_cnt += 1
	if ally_cnt == 0:
		for a in allies:
			var a_node := a.get("node") as Node3D
			if a_node != null and is_instance_valid(a_node):
				allies_center += a_node.global_position
				ally_cnt += 1
	if ally_cnt > 0:
		allies_center /= float(ally_cnt)

	if _cam_director != null:
		_cam_director.focus_victory_party(allies_center)

	var victory_cam_pos := allies_center + Vector3(-4.20, 0.0, 4.65)
	for a in allies:
		if int(a.get("hp", 0)) <= 0:
			continue
		var uid := str(a.get("uid", ""))
		var a_node := a.get("node") as Node3D
		if a_node != null and is_instance_valid(a_node):
			_face_node_toward(a_node, victory_cam_pos)
		MaterialStylizer.play_anim(a.get("anim"), uid + "_victory", 0.14, true)

	await get_tree().create_timer(1.65).timeout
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
		var uid: String = str(ally["uid"])
		var hp := int(ally["hp"])
		var max_hp := int(ally["max_hp"])
		var col := VBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_theme_constant_override("separation", 4)
		_result_portraits_hbox.add_child(col)

		var p_frame := PanelContainer.new()
		p_frame.theme_type_variation = &"PortraitFramePanel"
		p_frame.custom_minimum_size = Vector2(60, 60)
		p_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(p_frame)

		var p_tex := TextureRect.new()
		p_tex.custom_minimum_size = Vector2(52, 52)
		p_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		p_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		p_tex.texture = _load_tex(PORTRAITS_2D_DIR + uid + "_0.png")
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
			_result_body.text = "击退北门草原魔物，前方草丛传来新的动静……"
			_result_confirm_btn.text = "追击进入古磨坊 [Enter]"
		elif enc_id == "p0_s05_ranger_captain":
			_result_body.text = "击倒骸化巡林队长！地面掉落了破碎的联邦高压气表……"
			_result_confirm_btn.text = "检查掉落物品 [Enter]"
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
	var vp_sz := _root_ctrl.size if (_root_ctrl != null and _root_ctrl.size.x > 100.0) else Vector2(1920.0, 1080.0)
	_result_panel.anchor_left = 0.0
	_result_panel.anchor_right = 0.0
	_result_panel.anchor_top = 0.0
	_result_panel.anchor_bottom = 0.0
	var rmin := _result_panel.get_combined_minimum_size()
	var rsz := Vector2(clampf(maxf(670.0, rmin.x), 670.0, 740.0), clampf(rmin.y, 440.0, 500.0))
	_result_panel.size = rsz
	_result_panel.position = (vp_sz - rsz) * 0.5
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
	row.custom_minimum_size = Vector2(400, 30)
	_result_rewards_vbox.add_child(row)

	var ic := TextureRect.new()
	ic.custom_minimum_size = Vector2(24, 24)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture = _load_tex(KIT_DIR + icon_file)
	row.add_child(ic)

	var key_lbl := Label.new()
	key_lbl.text = label_text
	key_lbl.custom_minimum_size = Vector2(160, 0)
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


func trigger_defeat_for_test() -> void:
	for a in allies:
		a["hp"] = 0
		MaterialStylizer.play_anim(a["anim"], "death", 0.1, true)
	_sync_party_to_gamestate()
	_update_all_ui()
	_show_settlement(false)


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
		if _story_dialogue_runner != null:
			_p0_s03_post_started = true
			if _result_dimmer != null:
				_result_dimmer.visible = false
			if _result_panel != null:
				_result_panel.visible = false
			_set_combat_hud_panels_visible(false)
			_story_dialogue_runner.call("start_scene", "P0_S03", "P0_S03_019")
			return
		GameState.restore_party_for_retry()
		GameState.prologue_stage = "p0_s04_mill_hall"
		GameState.transition_to_scene(GameState.D1_OLD_MILL_SCENE_PATH)
		return
	if is_victory and enc_id == "p0_s05_ranger_captain":
		var am_boss := get_node_or_null("/root/AudioManager")
		if am_boss != null:
			if am_boss.has_method("play_bgm"):
				am_boss.call("play_bgm", "field", 0.85, false)
			if am_boss.has_method("set_ambient_mode"):
				am_boss.call("set_ambient_mode", "field", 0.85)
		GameState.restore_party_for_retry()
		GameState.set_story_flag("p0_s05_boss_defeated", true)
		GameState.prologue_stage = "p0_s05_post_boss"
		print("[BattleController] Boss defeated; returning to D1 Old Mill (p0_s05_post_boss)")
		GameState.transition_to_scene(GameState.D1_OLD_MILL_SCENE_PATH)
		return

	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		if am.has_method("play_bgm"):
			am.call("play_bgm", "town", 0.90, true)
		if am.has_method("set_ambient_mode"):
			am.call("set_ambient_mode", "town", 0.90)
	GameState.town_spawn_mode = "north_return"
	GameState.restore_party_for_retry()
	print("[BattleController] Returning to Morningwind Hamlet north gate (0, 0, -27)")
	GameState.transition_to_scene(GameState.TOWN_SCENE_PATH)


func _on_retry_battle() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		var target_bgm := "battle_boss" if _is_boss_mill_encounter() else "battle_normal"
		if am.has_method("play_bgm"):
			am.call("play_bgm", target_bgm, 0.55, false)
		if am.has_method("set_ambient_mode"):
			am.call("set_ambient_mode", "field", 0.55)
	GameState.restore_party_for_retry()
	GameState.transition_to_scene(GameState.BATTLE_SCENE_PATH)


## Read-only UI snapshot & QA/screenshot hooks (never alters gameplay formulas or stats).
func get_ui_snapshot() -> Dictionary:
	var preview_uids: Array[String] = []
	if not active_unit.is_empty() and int(active_unit["hp"]) > 0:
		preview_uids.append(str(active_unit["uid"]))
	for u in turn_queue:
		if int(u["hp"]) > 0 and preview_uids.size() < 6:
			preview_uids.append(str(u["uid"]))

	var party_bars := {}
	for ally in allies:
		var uid: String = str(ally["uid"])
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

	var boss_shield := false
	var boss_charged := false
	for en in enemies:
		if str(en.get("uid", "")) == "ranger_captain":
			boss_shield = bool(en.get("shield_active", false))
			boss_charged = bool(en.get("boss_charged", false))
			break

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
		"banner_visible": (_banner_panel.visible if _banner_panel != null else false),
		"ui_scale": _get_ui_scale(),
		"opening_playing": is_opening_playing(),
		"victory_ceremony_active": _victory_ceremony_active,
		"encounter_id": _get_encounter_id(),
		"boss_shield_active": boss_shield,
		"boss_charged": boss_charged,
	}


func open_skill_submenu_for_test() -> void:
	if awaiting_player_input and not action_busy:
		_open_skill_submenu()


func open_item_submenu_for_test() -> void:
	if awaiting_player_input and not action_busy:
		_open_item_submenu()


func enter_target_select_for_test(scope: TargetScope = TargetScope.ENEMY_SINGLE) -> void:
	if awaiting_player_input and not action_busy:
		_enter_target_select(scope, "attack" if scope == TargetScope.ENEMY_SINGLE else "item", "herb", MenuState.MAIN_CMD)


## Computes AABB preferring skinned body MeshInstance3D so BoneAttachment3D weapons do not skew foot grounding.
func _compute_body_mesh_aabb(root: Node3D) -> AABB:
	var skinned := AABB()
	var has_skinned := false
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null and (mi.skin != null or not mi.skeleton.is_empty()):
				var aabb := mi.mesh.get_aabb()
				var xf := Transform3D.IDENTITY
				var p: Node = mi
				while p != null and p != root:
					if p is Node3D:
						xf = (p as Node3D).transform * xf
					p = p.get_parent()
				for i in range(8):
					var pt := xf * aabb.get_endpoint(i)
					if not has_skinned:
						skinned = AABB(pt, Vector3.ZERO)
						has_skinned = true
					else:
						skinned = skinned.expand(pt)
		for c in cur.get_children():
			stack.append(c)
	if has_skinned and skinned.size.y > 0.15:
		return skinned
	return _compute_mesh_aabb(root)


## Candidate v3 monster mount helper (used for quadruped wolf validation & upcoming full 4-monster swap).
func spawn_candidate_v3_monster(monster_key: String, world_pos: Vector3, yaw_deg: float = -90.0) -> Dictionary:
	var cfg: Dictionary = MONSTER_V3_CANDIDATE_MODELS.get(monster_key, {})
	if cfg.is_empty():
		return {}
	var mpath: String = cfg.get("model_path", "")
	if mpath.is_empty() or not ResourceLoader.exists(mpath):
		return {}
	var packed := ResourceLoader.load(mpath) as PackedScene
	if packed == null:
		return {}

	var pos := world_pos
	pos.y = get_terrain_height(pos.x, pos.z)
	var en_node := Node3D.new()
	en_node.name = "Candidate_" + monster_key
	en_node.position = pos
	en_node.rotation_degrees.y = yaw_deg
	if _units_root != null:
		_units_root.add_child(en_node)
	else:
		add_child(en_node)

	var model_inst := packed.instantiate() as Node3D
	var pivot := Node3D.new()
	pivot.name = "ModelPivot"
	pivot.rotation_degrees.y = 180.0 # v3 AI monsters face +Z -> align -Z forward
	pivot.add_child(model_inst)
	en_node.add_child(pivot)

	var aabb := _compute_body_mesh_aabb(model_inst)
	var is_hum := bool(cfg.get("is_humanoid", false))
	if is_hum:
		var s := 0.74 if aabb.size.y > 1.95 else 1.0
		model_inst.scale = Vector3.ONE * s
		model_inst.position.y = -aabb.position.y * s
	else:
		var th := float(cfg.get("target_h", 1.02))
		if aabb.size.y > 0.15:
			var s := clampf(th / aabb.size.y, 0.35, 2.2)
			model_inst.scale = Vector3.ONE * s
			model_inst.position.y = -aabb.position.y * s

	MaterialStylizer.stylize_node(model_inst, "character", true, str(cfg.get("tone", "default")))
	MaterialStylizer.enable_face_atlas(model_inst, false)
	var ap := MaterialStylizer.setup_character_animations(model_inst, is_hum)
	MaterialStylizer.play_anim(ap, "idle")
	return {"node": en_node, "model": model_inst, "anim": ap, "aabb": aabb}


func _compute_mesh_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var has_any := false
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				var aabb := mi.mesh.get_aabb()
				var xf := Transform3D.IDENTITY
				var p: Node = mi
				while p != null and p != root:
					if p is Node3D:
						xf = (p as Node3D).transform * xf
					p = p.get_parent()
				for i in range(8):
					var pt := xf * aabb.get_endpoint(i)
					if not has_any:
						result = AABB(pt, Vector3.ZERO)
						has_any = true
					else:
						result = result.expand(pt)
		for c in cur.get_children():
			stack.append(c)
	return result


## --- Round 6 Benchmark, Overlap Audit & Deterministic Showcase Hooks ---

func _find_ally_by_uid(uid: String) -> Dictionary:
	for a in allies:
		if str(a.get("uid", "")) == uid:
			return a
	return allies[0] if not allies.is_empty() else {}


func _seek_unit_anim(unit: Dictionary, anim_key: String, t_sec: float) -> void:
	MaterialStylizer.play_anim(unit.get("anim"), anim_key, 0.0, true)
	var ap := unit.get("anim") as AnimationPlayer
	if ap != null and is_instance_valid(ap) and not ap.current_animation.is_empty():
		ap.seek(t_sec, true)


func _scaled_control_screen_rect(ctrl: Control) -> Rect2:
	var top_left := ctrl.position + ctrl.pivot_offset * (Vector2.ONE - ctrl.scale)
	return Rect2(top_left, ctrl.size * ctrl.scale)


func trigger_all_vfx_stress_burst() -> void:
	if _vfx_mgr == null:
		return
	var elems: Array[String] = ["wind", "fire", "ice", "lightning", "light"]
	for i in range(elems.size()):
		var en_dict: Dictionary = enemies[i % enemies.size()] if not enemies.is_empty() else {}
		var e_node := en_dict.get("node") as Node3D
		var base_pos := e_node.global_position if (e_node != null and is_instance_valid(e_node)) else Vector3(-3.6, 0.0, 0.0)
		var jitter := Vector3(float(i - 2) * 0.45, 0.0, float((i % 2) * 2 - 1) * 0.35)
		var pos := base_pos + jitter
		_vfx_mgr.spawn_elemental_hit(elems[i], pos + Vector3(0.0, 0.85, 0.0))
		_vfx_mgr.spawn_magic_circle(pos, elems[i], 0.95, 1.05)
	var ally_node := (allies[0].get("node") as Node3D) if not allies.is_empty() else null
	if ally_node != null and is_instance_valid(ally_node):
		_vfx_mgr.spawn_slash_trail(ally_node.global_position + Vector3(-0.7, 1.05, 0.0), Vector3(-1, 0, 0), Color("#6AF0B8"), -24.0, 1.35, 0.28)
		_vfx_mgr.spawn_hit_sparks(ally_node.global_position + Vector3(-1.4, 0.9, 0.0), Color("#FFD275"), true)
		_vfx_mgr.spawn_heal_motes(ally_node.global_position)
	if _cam_director != null:
		_cam_director.trigger_shake(0.04, 0.14)


func get_layout_overlap_audit() -> Dictionary:
	var vp := get_viewport()
	var vp_size := vp.get_visible_rect().size if vp != null else Vector2(1920.0, 1080.0)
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
		var r := _scaled_control_screen_rect(c)
		hud_rects[k] = {
			"visible": c.visible,
			"rect": [r.position.x, r.position.y, r.size.x, r.size.y],
		}
		if c.visible:
			visible_rects.append({"name": k, "rect": r})

	var party_top_y := vp_size.y
	if hud_rects.has("PartyStatusPanel") and bool(hud_rects["PartyStatusPanel"]["visible"]):
		party_top_y = float(hud_rects["PartyStatusPanel"]["rect"][1])

	var combatants: Array[Dictionary] = []
	var overlaps: Array[Dictionary] = []
	var min_party_clearance := 9999.0

	var all_units: Array[Dictionary] = []
	all_units.append_array(allies)
	all_units.append_array(enemies)
	for u in all_units:
		var unode := u.get("node") as Node3D
		if unode == null or not is_instance_valid(unode) or not unode.visible or battle_cam == null:
			continue
		var wp := unode.global_position
		var p_feet := battle_cam.unproject_position(wp)
		var p_head := battle_cam.unproject_position(wp + Vector3(0.0, 1.55, 0.0))
		var u_top := minf(p_head.y, p_feet.y)
		var u_bot := maxf(p_head.y, p_feet.y)
		var u_cx := 0.5 * (p_head.x + p_feet.x)
		var half_w := maxf(24.0, (u_bot - u_top) * 0.24)
		var u_rect := Rect2(u_cx - half_w, u_top, half_w * 2.0, maxf(18.0, u_bot - u_top))
		combatants.append({
			"uid": str(u.get("uid", "")),
			"side": str(u.get("side", "")),
			"feet_px": [p_feet.x, p_feet.y],
			"head_px": [p_head.x, p_head.y],
			"bbox_px": [u_rect.position.x, u_rect.position.y, u_rect.size.x, u_rect.size.y],
		})
		if str(u.get("side", "")) == "ally":
			min_party_clearance = minf(min_party_clearance, party_top_y - u_bot)
		for hr in visible_rects:
			var r_hud: Rect2 = hr["rect"]
			if u_rect.intersects(r_hud):
				overlaps.append({
					"uid": str(u.get("uid", "")),
					"panel": str(hr["name"]),
				})

	return {
		"ui_scale": _get_ui_scale(),
		"vp_size": [vp_size.x, vp_size.y],
		"hud_rects": hud_rects,
		"combatants": combatants,
		"overlap_count": overlaps.size(),
		"overlaps": overlaps,
		"min_party_panel_clearance_px": min_party_clearance,
	}


func clear_showcase_state() -> void:
	_victory_ceremony_active = false
	_opening_sweep_active = false
	battle_over = false
	action_busy = false
	_dissolve_pending_count = 0
	for tn in _transient_vfx_nodes:
		if tn != null and is_instance_valid(tn):
			tn.queue_free()
	_transient_vfx_nodes.clear()
	_hide_banner()
	if _skill_banner_overlay != null and is_instance_valid(_skill_banner_overlay):
		_skill_banner_overlay.hide_banner()
	if _result_dimmer != null:
		_result_dimmer.visible = false
	if _result_panel != null:
		_result_panel.visible = false
	if _opening_hint_panel != null:
		_opening_hint_panel.visible = false
	if _float_layer != null:
		for fc in _float_layer.get_children():
			fc.queue_free()
	if _vfx_mgr != null and is_instance_valid(_vfx_mgr):
		for vc in _vfx_mgr.get_children():
			if vc.name != "VfxShaderWarmupRig" and vc is Node3D:
				(vc as Node3D).visible = false
	_exit_interactive_menus()
	for u in allies:
		var unode := u.get("node") as Node3D
		if unode != null and is_instance_valid(unode):
			unode.visible = true
			unode.global_position = u["home_pos"]
			unode.rotation_degrees.y = float(u.get("home_yaw", 90.0))
		var um := u.get("model") as Node3D
		if um != null and is_instance_valid(um):
			MaterialStylizer.set_hit_flash(um, 0.0)
			MaterialStylizer.set_dissolve(um, 0.0)
		MaterialStylizer.play_anim(u.get("anim"), "idle", 0.0, true)
	for en in enemies:
		en["dissolved"] = false
		var enode := en.get("node") as Node3D
		if enode != null and is_instance_valid(enode):
			enode.visible = true
			enode.global_position = en["home_pos"]
			enode.rotation_degrees.y = float(en.get("home_yaw", -90.0))
		var em := en.get("model") as Node3D
		if em != null and is_instance_valid(em):
			MaterialStylizer.set_hit_flash(em, 0.0)
			MaterialStylizer.set_dissolve(em, 0.0)
		MaterialStylizer.play_anim(en.get("anim"), "idle", 0.0, true)
	_set_combat_hud_panels_visible(true)
	_apply_hud_ui_scale()
	if _cam_director != null:
		_cam_director.return_home(0.0)


func showcase_hero_action_frame(uid: String, action_kind: String) -> void:
	clear_showcase_state()
	_set_combat_hud_panels_visible(false)
	var hero := _find_ally_by_uid(uid)
	# Target front-row enemy (skeleton_warrior) for melee heroes so hero stands clearly unobstructed in camera view
	var enemy: Dictionary = enemies[2] if (uid != "lina" and enemies.size() > 2) else (enemies[1] if enemies.size() > 1 else (enemies[0] if not enemies.is_empty() else {}))
	if hero.is_empty() or enemy.is_empty():
		return
	var h_node := hero["node"] as Node3D
	var e_node := enemy["node"] as Node3D
	var hit_pos := e_node.global_position + Vector3(0.0, 0.85, 0.0)
	var dir_to := (e_node.global_position - Vector3(hero["home_pos"]))
	dir_to.y = 0.0
	var strike_pos := Vector3(hero["home_pos"]) + dir_to.normalized() * maxf(dir_to.length() - 1.55, 0.6)
	strike_pos.y = get_terrain_height(strike_pos.x, strike_pos.z)
	var fwd := dir_to.normalized() if dir_to.length_squared() > 0.0001 else Vector3(-1, 0, 0)

	if uid == "aren":
		h_node.global_position = strike_pos
		_face_node_toward(h_node, e_node.global_position)
		if action_kind == "attack":
			if _cam_director != null:
				_cam_director.focus_normal_attack(h_node.global_position, e_node.global_position)
			_seek_unit_anim(hero, "aren_attack", 0.48)
			if _vfx_mgr != null:
				_vfx_mgr.spawn_slash_trail(h_node.global_position + fwd * 0.75 + Vector3(0, 1.0, 0), fwd, Color("#FFF0B8"), -24.0, 1.45, 0.55)
				_vfx_mgr.spawn_slash_trail(h_node.global_position + fwd * 0.78 + Vector3(0, 0.95, 0), fwd, Color("#FFD66B"), 26.0, 1.45, 0.55)
				_vfx_mgr.spawn_hit_sparks(hit_pos, Color("#FFD970"), false)
		else:
			if _cam_director != null:
				_cam_director.focus_skill("aren", h_node.global_position, e_node.global_position)
			_seek_unit_anim(hero, "aren_skill", 0.78)
			if _vfx_mgr != null:
				_vfx_mgr.spawn_magic_circle(h_node.global_position, "wind", 1.25, 1.22)
				_vfx_mgr.spawn_slash_trail(h_node.global_position + fwd * 0.8 + Vector3(0, 1.0, 0), fwd, Color("#5EF0AA"), -30.0, 1.60, 0.55)
				_vfx_mgr.spawn_elemental_hit("wind", hit_pos)
	elif uid == "baron":
		h_node.global_position = strike_pos
		_face_node_toward(h_node, e_node.global_position)
		if action_kind == "attack":
			if _cam_director != null:
				_cam_director.focus_normal_attack(h_node.global_position, e_node.global_position)
			_seek_unit_anim(hero, "baron_attack", 0.48)
			if _vfx_mgr != null:
				_vfx_mgr.spawn_slash_trail(h_node.global_position + fwd * 0.82 + Vector3(0, 1.05, 0), fwd, Color("#FFB04A"), -38.0, 1.65, 0.55)
				_vfx_mgr.spawn_hit_sparks(hit_pos, Color("#FFB44A"), true)
		else:
			if _cam_director != null:
				_cam_director.focus_skill("baron", h_node.global_position, e_node.global_position)
			_seek_unit_anim(hero, "baron_skill", 0.58)
			if _vfx_mgr != null:
				_vfx_mgr.spawn_magic_circle(h_node.global_position, "fire", 1.25, 1.28)
				_vfx_mgr.spawn_slash_trail(h_node.global_position + fwd * 0.85 + Vector3(0, 1.05, 0), fwd, Color("#FF6A2B"), -42.0, 1.70, 0.55)
				_vfx_mgr.spawn_elemental_hit("fire", hit_pos)
	else:
		# Lina stationary ranged cast / team heal showcase (single radiant light pillar + motes across all 3)
		_face_node_toward(h_node, e_node.global_position)
		if action_kind == "attack":
			if _cam_director != null:
				_cam_director.focus_normal_attack(h_node.global_position, e_node.global_position)
			_seek_unit_anim(hero, "lina_attack", 0.42)
			if _vfx_mgr != null:
				_vfx_mgr.spawn_magic_circle(h_node.global_position, "light", 1.25, 0.98)
				_vfx_mgr.spawn_hit_sparks(h_node.global_position + fwd * 1.15 + Vector3(0, 1.25, 0), Color("#FFE28A"), false)
				_vfx_mgr.spawn_elemental_hit("light", hit_pos)
		else:
			if _cam_director != null:
				_cam_director.focus_skill("lina", h_node.global_position, e_node.global_position)
			_seek_unit_anim(hero, "lina_skill", 0.52)
			if _vfx_mgr != null:
				_vfx_mgr.spawn_magic_circle(h_node.global_position, "light", 1.45, 1.32)
				_vfx_mgr.spawn_elemental_hit("light", h_node.global_position + Vector3(0, 0.15, 0))
				for a in allies:
					var an := a.get("node") as Node3D
					if an != null and is_instance_valid(an):
						_vfx_mgr.spawn_heal_motes(an.global_position)


func showcase_element_preview(elem_tag: String) -> void:
	clear_showcase_state()
	_set_combat_hud_panels_visible(false)
	if _vfx_mgr == null:
		return
	var target_en := enemies[1] if enemies.size() > 1 else (enemies[0] if not enemies.is_empty() else {})
	var target_pos := (target_en["node"] as Node3D).global_position if not target_en.is_empty() else Vector3(-3.6, 0.0, 0.0)
	if elem_tag == "light":
		var lina := _find_ally_by_uid("lina")
		var lnode := lina.get("node") as Node3D
		if _cam_director != null:
			_cam_director.return_home(0.0)
		if lnode != null and is_instance_valid(lnode):
			_seek_unit_anim(lina, "lina_skill", 0.52)
			_vfx_mgr.spawn_magic_circle(lnode.global_position, "light", 1.45, 1.30)
			_vfx_mgr.spawn_elemental_hit("light", lnode.global_position + Vector3(0, 0.15, 0))
		for a in allies:
			var an := a.get("node") as Node3D
			if an != null and is_instance_valid(an):
				_vfx_mgr.spawn_heal_motes(an.global_position)
	else:
		if _cam_director != null:
			_cam_director.play_limit_sequence_impact_wide()
		_vfx_mgr.spawn_showcase_element_preview(elem_tag, target_pos + Vector3(0, 0.2, 0))


func showcase_limit_stage(stage: String) -> void:
	if stage != "impact_numbers":
		clear_showcase_state()
	_set_combat_hud_panels_visible(false)
	match stage:
		"cutin":
			if _cam_director != null:
				_cam_director.play_limit_sequence_pre_cutin()
			preview_skill_banner("晨风合击", "wind", true, 1.05)
		"orbit":
			if _cam_director != null:
				_cam_director.set("_base_pos", Vector3(1.45, 1.72, 4.65))
				_cam_director.set("_base_look", Vector3(3.75, 0.96, 0.05))
				_cam_director.set("_base_fov", 36.0)
				_cam_director.play_limit_sequence_orbit()
			var elems := ["baron", "aren", "lina"]
			var etags := {"baron": "fire", "aren": "wind", "lina": "light"}
			for u_key in elems:
				var a := _find_ally_by_uid(u_key)
				if not a.is_empty():
					_seek_unit_anim(a, u_key + "_skill", 0.60)
					if _vfx_mgr != null:
						_vfx_mgr.spawn_magic_circle((a["node"] as Node3D).global_position, str(etags[u_key]), 1.25, 1.20)
		"impact":
			if _cam_director != null:
				_cam_director.play_limit_sequence_impact_wide()
			var i := 0
			var et := ["wind", "fire", "light"]
			for en in enemies:
				var en_node := en["node"] as Node3D
				var hit_p := en_node.global_position + Vector3(0.0, 0.9, 0.0)
				if _vfx_mgr != null:
					_vfx_mgr.spawn_elemental_hit(et[i % 3], hit_p)
					_vfx_mgr.spawn_hit_sparks(hit_p, Color("#FFE28A"), true)
				i += 1
		"impact_numbers":
			for idx in range(enemies.size()):
				var en_node := enemies[idx]["node"] as Node3D
				var y_off := 0.35 if idx == 0 else (2.05 if idx == 1 else 1.25)
				var hit_p := en_node.global_position + Vector3(0.0, y_off, 0.0)
				_spawn_floating_text(hit_p, "-175!", Color("#FFB703"), 44, true, "crit", 0.0, idx)
		"dissolve":
			if _cam_director != null:
				_cam_director.play_limit_sequence_impact_wide()
			for en in enemies:
				var enode := en["node"] as Node3D
				var emodel := en.get("model") as Node3D
				MaterialStylizer.play_anim(en.get("anim"), "death", 0.0, true)
				if emodel != null and is_instance_valid(emodel):
					MaterialStylizer.set_dissolve(emodel, 0.54, Color("#FFD666"))
				if _vfx_mgr != null:
					_vfx_mgr.spawn_hit_sparks(enode.global_position + Vector3(0, 0.8, 0), Color("#FFD666"), false)


func showcase_victory_poses() -> void:
	clear_showcase_state()
	_set_combat_hud_panels_visible(false)
	for en in enemies:
		var enode := en["node"] as Node3D
		if enode != null and is_instance_valid(enode):
			enode.visible = false
	var allies_center := Vector3.ZERO
	for a in allies:
		allies_center += (a["node"] as Node3D).global_position
	if not allies.is_empty():
		allies_center /= float(allies.size())
	var victory_cam_pos := allies_center + Vector3(-4.20, 0.0, 4.65)
	for a in allies:
		var uid := str(a.get("uid", ""))
		var a_node := a["node"] as Node3D
		_face_node_toward(a_node, victory_cam_pos)
		_seek_unit_anim(a, uid + "_victory", 0.72)
	if _cam_director != null:
		_cam_director.focus_victory_party(allies_center)


func showcase_victory_settlement() -> void:
	showcase_victory_poses()
	_show_settlement(true, true)
	if _result_panel != null:
		var sc := _get_ui_scale()
		_result_panel.scale = Vector2.ONE * sc
		_result_panel.modulate.a = 1.0


func _has_living_enemy() -> bool:
	for e in enemies:
		if int(e.get("hp", 0)) > 0:
			return true
	return false


func _break_boss_shield(defender: Dictionary) -> void:
	defender["shield_active"] = false
	var def_node := defender.get("node") as Node3D
	_play_sfx("block_clink")
	_play_sfx("hit_crit")
	if def_node != null:
		_spawn_floating_text(def_node.global_position + Vector3(0.0, 0.35, 0.0), "破盾失衡！", Color("#FFD166"), 46, true, "limit", 0.0)
	_show_banner("%s 护盾架势被击碎——【破盾失衡！】" % str(defender.get("name", "Boss")))
	MaterialStylizer.play_anim(defender.get("anim"), "hit", 0.06, true)
	if _cam_director != null:
		_cam_director.trigger_shake(0.14, 0.24)
	_refresh_target_nameplate_and_highlight()


func _perform_boss_black_mist_cleave(enemy: Dictionary, defender: Dictionary) -> void:
	var att_node: Node3D = enemy["node"]
	var def_node: Node3D = defender["node"]
	var home_pos: Vector3 = enemy["home_pos"]
	var home_yaw := float(enemy.get("home_yaw", -90.0))

	var dir_to_def := (def_node.global_position - home_pos)
	dir_to_def.y = 0.0
	var dist := dir_to_def.length()
	var fwd := dir_to_def.normalized() if dist > 0.001 else Vector3(1, 0, 0)
	var stop_pos: Vector3 = home_pos + fwd * maxf(dist - 1.55, 0.5)
	stop_pos.y = get_terrain_height(stop_pos.x, stop_pos.z)

	_face_node_toward(att_node, def_node.global_position)
	MaterialStylizer.play_anim(enemy["anim"], "run", 0.08)
	var dash_tw := create_tween()
	dash_tw.tween_property(att_node, "global_position", stop_pos, 0.22)
	await dash_tw.finished

	MaterialStylizer.play_anim(enemy["anim"], "attack", 0.08, true)
	await get_tree().create_timer(0.32).timeout

	var raw_dmg := _calc_strike_damage(enemy, defender, 1.55)
	var hit_pos := def_node.global_position + Vector3(0.0, 0.90, 0.0)
	_play_sfx("swing_heavy")
	_play_sfx("hit_heavy")
	if _vfx_mgr != null:
		_vfx_mgr.spawn_slash_trail(att_node.global_position + Vector3(0.0, 1.05, 0.0), fwd, Color("#9D4EDD"), -42.0, 1.55, 0.26)
	if _cam_director != null:
		_cam_director.trigger_shake(0.16, 0.28)
	_apply_hit_impact(defender, raw_dmg, hit_pos, Color("#C77DFF"), true, 0.075, true)

	await get_tree().create_timer(0.34).timeout
	if int(defender["hp"]) > 0:
		MaterialStylizer.play_anim(defender["anim"], "idle", 0.14)

	MaterialStylizer.play_anim(enemy["anim"], "walk", 0.10)
	var back_tw := create_tween()
	back_tw.tween_property(att_node, "global_position", home_pos, 0.22)
	await back_tw.finished
	att_node.rotation_degrees.y = home_yaw
	MaterialStylizer.play_anim(enemy["anim"], "idle", 0.12)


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
				var aren_node: Node3D = null
				for a in allies:
					var uid := str(a.get("uid", ""))
					var n := a.get("node") as Node3D
					if not uid.is_empty() and n != null:
						actor_map[uid] = n
						if uid == "aren":
							aren_node = n
				for en in enemies:
					var euid := str(en.get("uid", ""))
					var enode := en.get("node") as Node3D
					if not euid.is_empty() and enode != null:
						actor_map[euid] = enode
				if _story_dialogue_runner.has_method("bind_actors"):
					_story_dialogue_runner.call("bind_actors", actor_map, battle_cam, aren_node)
				if _story_dialogue_runner.has_signal("paused_at_stop_node"):
					_story_dialogue_runner.connect("paused_at_stop_node", Callable(self, "_on_story_battle_paused"))
				if _story_dialogue_runner.has_signal("scene_completed"):
					_story_dialogue_runner.connect("scene_completed", Callable(self, "_on_story_battle_completed"))
				if _story_dialogue_runner.has_signal("node_displayed"):
					_story_dialogue_runner.connect("node_displayed", Callable(self, "_on_story_battle_node_displayed"))
				if _story_dialogue_runner.has_signal("cg_state_changed"):
					_story_dialogue_runner.connect("cg_state_changed", Callable(self, "_on_story_battle_cg_state_changed"))


func _on_story_battle_node_displayed(_scene_id: String, node_data: Dictionary) -> void:
	var speaker_id := str(node_data.get("speaker_id", ""))
	var expr_idx := int(node_data.get("expr_idx", 0))
	for a in allies:
		if str(a.get("uid", "")) == speaker_id:
			var m := a.get("model") as Node
			if m != null:
				MaterialStylizer.set_face_expression(m, expr_idx)
			break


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
		_show_banner("风脉共鸣达成！Limit 槽已满——可立即发动【晨风合击】！")
		_advance_to_next_turn()


func _on_story_battle_completed(scene_id: String) -> void:
	if scene_id == "P0_S03":
		var am := get_node_or_null("/root/AudioManager")
		if am != null:
			if am.has_method("play_bgm"):
				am.call("play_bgm", "field", 0.70, false)
			if am.has_method("set_ambient_mode"):
				am.call("set_ambient_mode", "field", 0.70)
		GameState.restore_party_for_retry()
		GameState.prologue_stage = "p0_s04_mill_hall"
		print("[BattleController] P0_S03 complete -> entering D1 Old Mill")
		GameState.transition_to_scene(GameState.D1_OLD_MILL_SCENE_PATH)


func get_dialogue_runner() -> CanvasLayer:
	return _story_dialogue_runner


func get_event_cg_overlay() -> CanvasLayer:
	return _story_cg_overlay

