extends Node3D
class_name BattleVoxelController

## Round 11 Fine-Voxel (0.04m) 3D Turn-Based Battle Controller
## Preserves 100% of Round 5/6/10 battle math, skills, items, shared Limit Gauge,
## turn order, Round 5 parchment HUD, SkillBannerOverlay, BattleVfxManager, AudioManager,
## and P0_S03 story/CG flow on an original 0.04m voxel grassland diorama matching 05_battle_cmd_target.png.

signal turn_ready(actor: Dictionary)
signal battle_finished(victory: bool)

const BattleVfxManagerScript := preload("res://scripts/battle/battle_vfx_manager.gd")
const BattleCameraDirectorScript := preload("res://scripts/battle/battle_camera_director.gd")
const SkillBannerOverlayScript := preload("res://scripts/ui/skill_banner_overlay.gd")
const VoxelProceduralRigScript := preload("res://scripts/voxel_r11/voxel_procedural_rig.gd")

const FALLBACK_UI_THEME_PATH := "res://assets/ui_round5/windbell_parchment_theme.tres"
const EVENT_CG_OVERLAY_PATH := "res://scripts/ui/event_cg_overlay.gd"
const DIALOGUE_RUNNER_PATH := "res://scripts/dialogue/dialogue_runner.gd"
const FF9_SPEECH_BUBBLE_PATH := "res://scripts/ui/ff9_speech_bubble.gd"
const CLOUD_SKY_SHADER_PATH := "res://shaders/ff9_cloud_sky.gdshader"
const OUTLINE_SHADER_PATH := "res://shaders/jrpg_outline.gdshader"

const VOXEL_TOWN_SCENE_PATH := "res://scenes/voxel_r11/morningwind_plaza_voxel.tscn"
const VOXEL_BATTLE_SCENE_PATH := "res://scenes/voxel_r11/battle_scene_voxel.tscn"
const VOXEL_MANIFEST_PATH := "res://assets/voxel_r11/voxel_manifest.json"
const PALETTE_TEX_PATH := "res://assets/voxel_r11/palette_v5_8x8.png"
const VOXEL_SIZE_M := 0.04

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
}

# Fixed 3/4 tilted miniature camera framing matching Round 10 2D 05_battle_cmd_target.png
const CAM_HOME_POS := Vector3(0.0, 4.35, 12.0)
const CAM_HOME_LOOK := Vector3(0.0, 1.35, -2.0)
const CAM_FOV := 34.0

const ALLY_VOXEL_MODELS := {
	"baron": {
		"model_path": "res://assets/voxel_r11/chars/voxel_baron.glb",
		"pos": Vector3(2.20, 0.0, -1.10),
		"target_h": 1.76,
		"shadow_r": 0.48,
		"rigged": false,
	},
	"aren": {
		"model_path": "res://assets/voxel_r11/chars/voxel_aren_rigged.glb",
		"pos": Vector3(3.25, 0.0, 0.15),
		"target_h": 1.60,
		"shadow_r": 0.42,
		"rigged": true,
	},
	"lina": {
		"model_path": "res://assets/voxel_r11/chars/voxel_lina.glb",
		"pos": Vector3(4.05, 0.0, 1.15),
		"target_h": 1.52,
		"shadow_r": 0.40,
		"rigged": false,
	},
}

# Primary enemy trio matching Round 10 2D 05_battle_cmd_target.png (slime + wolf + skeleton_warrior)
const PRIMARY_ENEMY_DEFS := [
	{
		"uid": "slime",
		"name": "逆流史莱姆",
		"model_path": "res://assets/voxel_r11/monsters/voxel_slime.glb",
		"pos": Vector3(-2.90, 0.0, -1.25),
		"is_humanoid": false,
		"target_h": 0.92,
		"shadow_r": 0.42,
		"max_hp": 105,
		"atk": 22,
		"def": 6,
		"spd": 16,
	},
	{
		"uid": "wolf",
		"name": "狂化灰狼",
		"model_path": "res://assets/voxel_r11/monsters/voxel_wolf.glb",
		"pos": Vector3(-3.95, 0.0, 0.35),
		"is_humanoid": false,
		"target_h": 1.04,
		"shadow_r": 0.56,
		"max_hp": 128,
		"atk": 26,
		"def": 7,
		"spd": 18,
	},
	{
		"uid": "skeleton_warrior",
		"name": "骸骨战士",
		"model_path": "res://assets/voxel_r11/monsters/voxel_skeleton_warrior.glb",
		"pos": Vector3(-1.60, 0.0, 1.05),
		"is_humanoid": true,
		"target_h": 1.68,
		"shadow_r": 0.44,
		"max_hp": 155,
		"atk": 29,
		"def": 9,
		"spd": 17,
	},
]

# Backup monster definition retained for encounter extensibility
const ENEMY_BACKUP_DEFS := {
	"skeleton_mage": {
		"uid": "skeleton_mage",
		"name": "骸骨法师",
		"model_path": "res://assets/voxel_r11/monsters/voxel_skeleton_mage.glb",
		"fallback_model_path": "res://assets/voxel_r11/monsters/voxel_skeleton_warrior.glb",
		"pos": Vector3(-3.85, 0.0, -0.15),
		"is_humanoid": true,
		"target_h": 1.68,
		"shadow_r": 0.44,
		"max_hp": 115,
		"atk": 24,
		"def": 6,
		"spd": 14,
	},
}

const VOXEL_STAGE_PROPS := {
	"wood_fence": "res://assets/voxel_r11/props/wood_fence_vox.glb",
	"pine_tree": "res://assets/voxel_r11/props/pine_tree_vox.glb",
	"oak_tree": "res://assets/voxel_r11/props/oak_tree_vox.glb",
	"grass_patch": "res://assets/voxel_r11/props/grass_patch_vox.glb",
	"windmill_tower": "res://assets/voxel_r11/buildings/windmill_tower_vox.glb",
	"windmill_blades": "res://assets/voxel_r11/buildings/windmill_blades_vox.glb",
	"north_gate": "res://assets/voxel_r11/buildings/north_gate_vox.glb",
	"bg_cottage": "res://assets/voxel_r11/buildings/bg_cottage_vox.glb",
	"west_house": "res://assets/voxel_r11/buildings/west_house_vox.glb",
}

const WINDMILL_PAD_CENTER := Vector2(-4.4, -22.0)
const WINDMILL_PAD_Y := 0.72
const TOWN_PAD_CENTER := Vector2(6.0, -21.2)
const TOWN_PAD_Y := 0.92
const WINDMILL_SPEED_DEG := 36.0

const AO_LEVELS_SRGB := [1.00, 0.87, 0.74, 0.60]

enum MenuState { NONE, MAIN_CMD, SUB_SKILL, SUB_ITEM, SELECT_TARGET }
enum TargetScope { NONE, ENEMY_SINGLE, ALLY_SINGLE }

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

var _stage_root: Node3D = null
var _units_root: Node3D = null
var _vfx_root: Node3D = null
var _vfx_mgr: BattleVfxManager = null
var _cam_director: BattleCameraDirector = null
var _cam_attrs: CameraAttributesPractical = null
var _windmill_blades_node: Node3D = null
var _pollen_particles: CPUParticles3D = null

var _voxel_manifest: Dictionary = {}
var _palette_tex: Texture2D = null
var _voxel_terrain_mat: StandardMaterial3D = null
var _outline_shader: Shader = null
var _packed_cache: Dictionary = {}

var _opening_sweep_active: bool = false
var _victory_ceremony_active: bool = false
var _dissolve_pending_count: int = 0
var _mage_cast_counter: int = 0

# Interactive Menu & Targeting State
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
var _cached_shatter_cube_mesh: BoxMesh = null

# Cached Textures & Audio
var _tex_cache: Dictionary = {}
var _sfx_streams: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_rr_idx: int = 0
var _sfx_play_counts: Dictionary = {}
var _cursor_pos_initialized: bool = false
var _cursor_target_pos: Vector2 = Vector2.ZERO

# UI References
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
var _skill_banner_overlay: SkillBannerOverlay = null
var _audio_hint_btn: Button = null
var _opening_hint_panel: PanelContainer = null
var _opening_hint_lbl: Label = null

# Prologue P0_S03 Story State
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


func _get_encounter_id() -> String:
	if not GameState.story_mode:
		return "legacy_slice"
	var cur := str(GameState.active_encounter_id)
	if str(GameState.prologue_stage) == "slice_free_roam" and cur == "legacy_slice":
		return "legacy_slice"
	if cur.is_empty() or cur == "legacy_slice":
		return "p0_s03_grassland"
	return cur


func _ready() -> void:
	_load_voxel_manifest()
	_ensure_palette_resources()
	_configure_voxel_environment()
	_init_audio()
	_setup_camera()
	_build_voxel_grassland_stage()
	_spawn_combatants()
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


func _load_voxel_manifest() -> void:
	_voxel_manifest.clear()
	var abs_p := ProjectSettings.globalize_path(VOXEL_MANIFEST_PATH)
	var raw := ""
	if FileAccess.file_exists(abs_p):
		raw = FileAccess.get_file_as_string(abs_p)
	elif FileAccess.file_exists(VOXEL_MANIFEST_PATH):
		raw = FileAccess.get_file_as_string(VOXEL_MANIFEST_PATH)
	if raw.is_empty():
		return
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		_voxel_manifest = parsed as Dictionary


func _get_manifest_entry(asset_key: String) -> Dictionary:
	if _voxel_manifest.is_empty():
		return {}
	if _voxel_manifest.has(asset_key):
		var direct: Variant = _voxel_manifest[asset_key]
		if direct is Dictionary:
			return direct as Dictionary
	var assets_v: Variant = _voxel_manifest.get("assets", null)
	if assets_v is Dictionary:
		var ad := assets_v as Dictionary
		if ad.has(asset_key) and ad[asset_key] is Dictionary:
			return ad[asset_key] as Dictionary
		for k in ad.keys():
			if str(k).contains(asset_key) and ad[k] is Dictionary:
				return ad[k] as Dictionary
	for k in _voxel_manifest.keys():
		if str(k).contains(asset_key) and _voxel_manifest[k] is Dictionary:
			return _voxel_manifest[k] as Dictionary
	return {}


func _ensure_palette_resources() -> void:
	if ResourceLoader.exists(PALETTE_TEX_PATH):
		_palette_tex = ResourceLoader.load(PALETTE_TEX_PATH) as Texture2D
	if _palette_tex == null:
		var abs_p := ProjectSettings.globalize_path(PALETTE_TEX_PATH)
		if FileAccess.file_exists(abs_p):
			var img := Image.load_from_file(abs_p)
			if img != null and not img.is_empty():
				_palette_tex = ImageTexture.create_from_image(img)
	if _palette_tex == null:
		var fb := Image.create(8, 8, false, Image.FORMAT_RGBA8)
		fb.fill(Color("#76A340"))
		_palette_tex = ImageTexture.create_from_image(fb)

	_voxel_terrain_mat = StandardMaterial3D.new()
	_voxel_terrain_mat.albedo_texture = _palette_tex
	_voxel_terrain_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_voxel_terrain_mat.roughness = 0.88
	_voxel_terrain_mat.metallic = 0.0
	_voxel_terrain_mat.metallic_specular = 0.15
	_voxel_terrain_mat.vertex_color_use_as_albedo = true
	_voxel_terrain_mat.vertex_color_is_srgb = false

	if ResourceLoader.exists(OUTLINE_SHADER_PATH):
		_outline_shader = ResourceLoader.load(OUTLINE_SHADER_PATH) as Shader


func _configure_voxel_environment() -> void:
	var vp := get_viewport()
	if vp != null:
		vp.msaa_3d = Viewport.MSAA_4X
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		vp.use_taa = false

	var sun := get_node_or_null("SunLight") as DirectionalLight3D
	if sun == null:
		sun = DirectionalLight3D.new()
		sun.name = "SunLight"
		add_child(sun)
	sun.rotation_degrees = Vector3(-42.0, 28.0, 0.0)
	sun.light_color = Color("#FFE4B8")
	sun.light_energy = 1.18
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 68.0
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.032
	sun.shadow_normal_bias = 0.88
	sun.shadow_blur = 2.0

	var fill := get_node_or_null("SkyFillLight") as DirectionalLight3D
	if fill == null:
		fill = DirectionalLight3D.new()
		fill.name = "SkyFillLight"
		add_child(fill)
	fill.rotation_degrees = Vector3(-28.0, -145.0, 0.0)
	fill.light_color = Color("#B5C4E8")
	fill.light_energy = 0.24
	fill.shadow_enabled = false

	var world_env := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env == null:
		world_env = WorldEnvironment.new()
		world_env.name = "WorldEnvironment"
		add_child(world_env)

	var env := Environment.new()
	var sky := Sky.new()
	var sky_set := false
	if ResourceLoader.exists(CLOUD_SKY_SHADER_PATH):
		var sky_sh := ResourceLoader.load(CLOUD_SKY_SHADER_PATH) as Shader
		if sky_sh != null:
			var sm := ShaderMaterial.new()
			sm.shader = sky_sh
			sm.set_shader_parameter("sky_zenith_color", Color("#5CAEE0"))
			sm.set_shader_parameter("sky_mid_color", Color("#8FC9EA"))
			sm.set_shader_parameter("sky_horizon_color", Color("#E7F3F2"))
			sm.set_shader_parameter("sky_sun_glow_color", Color("#FFF3D0"))
			sm.set_shader_parameter("ground_color", Color("#6A9648"))
			sm.set_shader_parameter("cloud_lit_color", Color("#FFF9E8"))
			sm.set_shader_parameter("cloud_mid_color", Color("#F0D9B0"))
			sm.set_shader_parameter("cloud_shadow_color", Color("#A4B5C4"))
			sm.set_shader_parameter("cloud_coverage", 0.44)
			sm.set_shader_parameter("sunbeam_strength", 0.14)
			sky.sky_material = sm
			sky.radiance_size = Sky.RADIANCE_SIZE_128
			sky_set = true
	if not sky_set:
		var psky := ProceduralSkyMaterial.new()
		psky.sky_top_color = Color("#5CAEE0")
		psky.sky_horizon_color = Color("#E7F3F2")
		psky.sky_curve = 0.14
		psky.ground_bottom_color = Color("#6A9648")
		psky.ground_horizon_color = Color("#D6E8CE")
		psky.ground_curve = 0.12
		sky.sky_material = psky

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.46
	env.ambient_light_color = Color("#92C5E8")

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.00
	env.tonemap_white = 1.25

	env.ssao_enabled = true
	env.ssao_radius = 0.65
	env.ssao_intensity = 1.45
	env.ssao_power = 1.45
	env.ssao_detail = 0.50
	env.ssao_horizon = 0.06
	env.ssao_sharpness = 0.95

	env.glow_enabled = true
	env.glow_intensity = 0.26
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.15
	env.glow_hdr_scale = 1.50

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("#DFEEF4")
	env.fog_light_energy = 0.95
	env.fog_sun_scatter = 0.22
	env.fog_density = 0.22
	env.fog_depth_curve = 1.2
	env.fog_depth_begin = 28.0
	env.fog_depth_end = 96.0
	env.fog_sky_affect = 0.10

	env.sdfgi_enabled = false
	env.ssr_enabled = false
	env.volumetric_fog_enabled = false
	world_env.environment = env


func _setup_camera() -> void:
	battle_cam = get_node_or_null("BattleCamera") as Camera3D
	if battle_cam == null:
		battle_cam = Camera3D.new()
		battle_cam.name = "BattleCamera"
		add_child(battle_cam)
	battle_cam.fov = CAM_FOV
	battle_cam.near = 0.2
	battle_cam.far = 160.0
	battle_cam.global_position = CAM_HOME_POS
	battle_cam.look_at(CAM_HOME_LOOK, Vector3.UP)
	battle_cam.current = true

	_cam_attrs = CameraAttributesPractical.new()
	_cam_attrs.dof_blur_far_enabled = true
	_cam_attrs.dof_blur_far_distance = 34.5
	_cam_attrs.dof_blur_far_transition = 14.0
	_cam_attrs.dof_blur_near_enabled = true
	_cam_attrs.dof_blur_near_distance = 7.4
	_cam_attrs.dof_blur_near_transition = 3.2
	_cam_attrs.dof_blur_amount = 0.05
	battle_cam.attributes = _cam_attrs


func _update_tilt_shift_dof() -> void:
	if battle_cam == null or _cam_attrs == null:
		return
	var focus_pt := Vector3(0.0, 0.85, 0.0)
	var dist := clampf(battle_cam.global_position.distance_to(focus_pt), 4.5, 45.0)
	_cam_attrs.dof_blur_far_distance = dist + 22.0
	_cam_attrs.dof_blur_far_transition = 14.0
	_cam_attrs.dof_blur_near_distance = maxf(2.0, dist - 4.8)


## Returns the quantized 0.04m voxel stage height at world (x, z).
func get_stage_height(x: float, z: float) -> float:
	var road_z := sin(x * 0.14) * 0.32
	var dz_road := absf(z - road_z)

	# Flat central combat lane so all 6 combatants and melee dashes sit solidly at y = 0.0
	if absf(x) <= 7.2 and dz_road <= 1.92:
		return 0.0

	var raw_h := 0.0
	if z > road_z + 1.92:
		# Gentle stepped foreground grass bank at bottom edge of frame
		var fg_t := clampf((z - (road_z + 1.92)) / 3.8, 0.0, 1.0)
		raw_h = fg_t * fg_t * 0.28
	else:
		# Grass terrace behind the road where the wooden fence sits (~+0.12m)
		var terrace := _smoothstep(road_z - 1.92, road_z - 2.65, z) * 0.12
		# Rolling grassland hills rising behind the fence
		var hill_t := _smoothstep(-5.0, -24.0, z)
		var flank_t := _smoothstep(8.2, 24.0, absf(x)) * 0.65
		var w1 := sin(x * 0.14 + 0.6) * cos(z * 0.12 - 0.4) * 0.5 + 0.5
		var w2 := sin(x * 0.28 - z * 0.19) * 0.5 + 0.5
		var ridge := _smoothstep(-13.5, -24.5, z) * 1.15
		raw_h = terrace + (w1 * 1.15 + w2 * 0.42) * maxf(hill_t, flank_t) + ridge

		# Level pad for distant left-center Windmill tower
		var d_wm := Vector2(x - WINDMILL_PAD_CENTER.x, z - WINDMILL_PAD_CENTER.y).length()
		var wm_mask := 1.0 - _smoothstep(2.4, 5.0, d_wm)
		raw_h = lerpf(raw_h, WINDMILL_PAD_Y, wm_mask)

		# Level pad for distant right-center Morningwind Town Wall & North Gate
		var dx_town := maxf(0.0, absf(x - TOWN_PAD_CENTER.x) - 3.6)
		var dz_town := maxf(0.0, absf(z - TOWN_PAD_CENTER.y) - 1.8)
		var d_town := Vector2(dx_town, dz_town).length()
		var town_mask := 1.0 - _smoothstep(0.6, 3.2, d_town)
		raw_h = lerpf(raw_h, TOWN_PAD_Y, town_mask)

	return roundf(raw_h / VOXEL_SIZE_M) * VOXEL_SIZE_M


func get_terrain_height(x: float, z: float) -> float:
	return get_stage_height(x, z)


static func _smoothstep(e0: float, e1: float, x: float) -> float:
	var t := clampf((x - e0) / maxf(absf(e1 - e0), 0.0001), 0.0, 1.0)
	if e1 < e0:
		t = clampf((e0 - x) / maxf(e0 - e1, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func _srgb_to_linear_f(c: float) -> float:
	if c <= 0.04045:
		return c / 12.92
	return pow((c + 0.055) / 1.055, 2.4)


static func _palette_uv(pid: int) -> Vector2:
	var r := pid / 8
	var c := pid % 8
	return Vector2((float(c) + 0.5) / 8.0, (float(r) + 0.5) / 8.0)


static func _hash_cell(ix: int, iz: int) -> int:
	var h := ((ix * 73856093) ^ (iz * 19349663)) & 0x7FFFFFFF
	return h


func _stage_palette_id(x: float, z: float, ix: int, iz: int, h_q: int) -> int:
	var road_z := sin(x * 0.14) * 0.32
	var dz := absf(z - road_z)
	var h_val := _hash_cell(ix, iz)

	# Central warm dirt combat road with subtle organic curb dithering
	var curb_jitter := ((h_val % 7) - 3) * 0.045
	if absf(x) <= 9.2 and dz < 1.72 + curb_jitter:
		var edge_band := dz > 1.38
		var mod_v := h_val % 19
		if mod_v == 0:
			return 20 # paver_mid pebble fleck
		if edge_band or mod_v <= 3:
			return 30 # dirt_road_shadow
		return 29 # dirt_road_warm

	# Meadow grass + subtle wildflower color variation
	var flower_mod := h_val % 97
	if dz > 2.25 and z > -14.0:
		if flower_mod == 0:
			return 55 # sunflower_yellow
		if flower_mod == 1:
			return 54 # flower_pink

	var wave := sin(x * 0.24 + 0.4) * cos(z * 0.22 - 0.5) + float(h_val % 11) * 0.04
	if h_q >= 22 or wave > 0.45:
		return 37 # meadow_light
	if wave < -0.35 or z < -12.0:
		return 39 if (h_val % 5 == 0) else 38 # leaf_forest / meadow_mid
	return 38 # meadow_mid


func _build_voxel_grassland_stage() -> void:
	_stage_root = get_node_or_null("StageRoot") as Node3D
	if _stage_root == null:
		_stage_root = Node3D.new()
		_stage_root.name = "StageRoot"
		add_child(_stage_root)
	for ch in _stage_root.get_children():
		ch.queue_free()

	# 1. Foreground & combat stage stepped voxel mesh (0.12m cell, 0.04m height step)
	var near_mesh := _build_stepped_voxel_chunk(-10.2, 10.2, -6.6, 5.4, 0.12, 0.04)
	var near_mi := MeshInstance3D.new()
	near_mi.name = "VoxelStageNear"
	near_mi.mesh = near_mesh
	near_mi.material_override = _voxel_terrain_mat
	near_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage_root.add_child(near_mi)

	# 2. Rolling background & flank hills voxel mesh (0.36m cell, 0.08m height step)
	var far_mesh := _build_stepped_voxel_chunk(-34.0, 34.0, -34.0, -6.6, 0.36, 0.08)
	var far_mi := MeshInstance3D.new()
	far_mi.name = "VoxelStageBackdropHills"
	far_mi.mesh = far_mesh
	far_mi.material_override = _voxel_terrain_mat
	far_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage_root.add_child(far_mi)

	# Left/Right flank extensions alongside foreground
	for side_bounds in [[-28.0, -10.2], [10.2, 28.0]]:
		var side_mesh := _build_stepped_voxel_chunk(float(side_bounds[0]), float(side_bounds[1]), -6.6, 5.4, 0.36, 0.08)
		var side_mi := MeshInstance3D.new()
		side_mi.name = "VoxelStageFlank_%d" % int(side_bounds[0])
		side_mi.mesh = side_mesh
		side_mi.material_override = _voxel_terrain_mat
		side_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_stage_root.add_child(side_mi)

	# 3. 0.04m fine voxel micro-pebbles & grass-edge step clusters on foreground curbs
	_build_foreground_micro_voxel_details(_stage_root)

	# 4. Midground wood fences (left & right wings, open center vista matching 05_battle_cmd_target.png)
	for fx in [-7.6, -5.2, -2.8, 3.0, 5.4, 7.8]:
		var fz := -3.15
		_mount_voxel_prop("wood_fence", Vector3(fx, get_stage_height(fx, fz), fz), 0.0, Vector3.ONE, _stage_root, "WoodFence")

	# 5. Flanking pine trees framing left and right hills
	var pine_spots := [
		{"x": -7.8, "z": -5.4, "s": 0.96, "yaw": 18.0},
		{"x": -10.8, "z": -8.2, "s": 1.12, "yaw": 105.0},
		{"x": -13.6, "z": -13.5, "s": 1.24, "yaw": 210.0},
		{"x": -15.8, "z": -19.2, "s": 1.32, "yaw": 48.0},
		{"x": 8.0, "z": -5.2, "s": 0.94, "yaw": -28.0},
		{"x": 11.2, "z": -8.4, "s": 1.10, "yaw": 74.0},
		{"x": 13.8, "z": -14.0, "s": 1.22, "yaw": -135.0},
	]
	for i in range(pine_spots.size()):
		var ps: Dictionary = pine_spots[i]
		var px: float = float(ps["x"])
		var pz: float = float(ps["z"])
		var py := get_stage_height(px, pz)
		_mount_voxel_prop("pine_tree", Vector3(px, py, pz), float(ps["yaw"]), Vector3.ONE * float(ps["s"]), _stage_root, "PineTree_%d" % i)

	# 6. Wildflower & grass clusters on slopes (strictly off combat lane & unit circles)
	var patch_spots := [
		Vector2(-5.4, 2.55), Vector2(-3.2, 2.75), Vector2(-0.8, 2.45), Vector2(1.4, 2.65),
		Vector2(3.6, 2.70), Vector2(5.8, 2.50), Vector2(-6.8, -2.50), Vector2(-4.1, -2.65),
		Vector2(-1.4, -2.85), Vector2(1.1, -2.75), Vector2(4.4, -2.55), Vector2(6.9, -2.45),
		Vector2(-4.5, -5.2), Vector2(0.4, -6.4), Vector2(4.2, -5.6), Vector2(-1.8, -8.5),
		Vector2(2.6, -9.2), Vector2(-7.2, -7.8), Vector2(7.5, -7.4),
	]
	for i in range(patch_spots.size()):
		var pt: Vector2 = patch_spots[i]
		var py := get_stage_height(pt.x, pt.y)
		var scl := 0.85 + float(i % 4) * 0.14
		var yaw := float((i * 53) % 360)
		_mount_voxel_prop("grass_patch", Vector3(pt.x, py, pt.y), yaw, Vector3.ONE * scl, _stage_root, "GrassPatch_%d" % i)

	# 7. Distant Left-Center Windmill on hill ridge (with rotating blades!)
	_mount_distant_windmill(_stage_root)

	# 8. Distant Right-Center Miniature Morningwind Town Wall, North Gate & Houses
	_mount_distant_town_skyline(_stage_root)

	# 9. Floating sunny golden voxel pollen particles
	_build_pollen_particles(_stage_root)


func _build_stepped_voxel_chunk(x_min: float, x_max: float, z_min: float, z_max: float, cell_xz: float, step_y: float) -> ArrayMesh:
	var nx := maxi(1, int(round((x_max - x_min) / cell_xz)))
	var nz := maxi(1, int(round((z_max - z_min) / cell_xz)))
	var h_grid := PackedFloat32Array()
	var hq_grid := PackedInt32Array()
	var pid_grid := PackedInt32Array()
	h_grid.resize(nx * nz)
	hq_grid.resize(nx * nz)
	pid_grid.resize(nx * nz)

	for iz in range(nz):
		var cz := z_min + (float(iz) + 0.5) * cell_xz
		for ix in range(nx):
			var cx := x_min + (float(ix) + 0.5) * cell_xz
			var raw_h := get_stage_height(cx, cz)
			var hq := int(round(raw_h / step_y))
			var idx := iz * nx + ix
			h_grid[idx] = float(hq) * step_y
			hq_grid[idx] = hq
			pid_grid[idx] = _stage_palette_id(cx, cz, ix, iz, hq)

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idxs := PackedInt32Array()

	var ao_lin := [
		_srgb_to_linear_f(AO_LEVELS_SRGB[0]),
		_srgb_to_linear_f(AO_LEVELS_SRGB[1]),
		_srgb_to_linear_f(AO_LEVELS_SRGB[2]),
		_srgb_to_linear_f(AO_LEVELS_SRGB[3]),
	]

	var base_y := -0.40
	for iz in range(nz):
		var z0 := z_min + float(iz) * cell_xz
		var z1 := z0 + cell_xz
		var ix := 0
		while ix < nx:
			var idx := iz * nx + ix
			var h := h_grid[idx]
			var hq := hq_grid[idx]
			var pid := pid_grid[idx]
			var uv := _palette_uv(pid)

			# Compute top-face corner AO counts against higher neighbors
			var h_l := hq_grid[iz * nx + (ix - 1)] if ix > 0 else hq
			var h_r := hq_grid[iz * nx + (ix + 1)] if ix + 1 < nx else hq
			var h_b := hq_grid[(iz - 1) * nx + ix] if iz > 0 else hq
			var h_f := hq_grid[(iz + 1) * nx + ix] if iz + 1 < nz else hq
			var h_lb := hq_grid[(iz - 1) * nx + (ix - 1)] if (ix > 0 and iz > 0) else hq
			var h_rb := hq_grid[(iz - 1) * nx + (ix + 1)] if (ix + 1 < nx and iz > 0) else hq
			var h_lf := hq_grid[(iz + 1) * nx + (ix - 1)] if (ix > 0 and iz + 1 < nz) else hq
			var h_rf := hq_grid[(iz + 1) * nx + (ix + 1)] if (ix + 1 < nx and iz + 1 < nz) else hq

			var ao0 := _corner_ao_level(h_l > hq, h_b > hq, h_lb > hq)
			var ao1 := _corner_ao_level(h_l > hq, h_f > hq, h_lf > hq)
			var ao2 := _corner_ao_level(h_r > hq, h_f > hq, h_rf > hq)
			var ao3 := _corner_ao_level(h_r > hq, h_b > hq, h_rb > hq)

			# 1D greedy run along +X when height, palette, and corner AO all match
			var run_len := 1
			if ao0 == ao3 and ao1 == ao2:
				while ix + run_len < nx:
					var nidx := iz * nx + (ix + run_len)
					if hq_grid[nidx] != hq or pid_grid[nidx] != pid:
						break
					var nh_b := hq_grid[(iz - 1) * nx + (ix + run_len)] if iz > 0 else hq
					var nh_f := hq_grid[(iz + 1) * nx + (ix + run_len)] if iz + 1 < nz else hq
					var nh_r := hq_grid[iz * nx + (ix + run_len + 1)] if (ix + run_len + 1 < nx) else hq
					var nh_rb := hq_grid[(iz - 1) * nx + (ix + run_len + 1)] if (ix + run_len + 1 < nx and iz > 0) else hq
					var nh_rf := hq_grid[(iz + 1) * nx + (ix + run_len + 1)] if (ix + run_len + 1 < nx and iz + 1 < nz) else hq
					var nao0 := _corner_ao_level(false, nh_b > hq, false)
					var nao1 := _corner_ao_level(false, nh_f > hq, false)
					var nao2 := _corner_ao_level(nh_r > hq, nh_f > hq, nh_rf > hq)
					var nao3 := _corner_ao_level(nh_r > hq, nh_b > hq, nh_rb > hq)
					if nao0 != ao0 or nao1 != ao1 or nao2 != ao2 or nao3 != ao3:
						break
					run_len += 1

			var x0 := x_min + float(ix) * cell_xz
			var x1 := x0 + float(run_len) * cell_xz
			var c0 := Color(ao_lin[ao0], ao_lin[ao0], ao_lin[ao0], 1.0)
			var c1 := Color(ao_lin[ao1], ao_lin[ao1], ao_lin[ao1], 1.0)
			var c2 := Color(ao_lin[ao2], ao_lin[ao2], ao_lin[ao2], 1.0)
			var c3 := Color(ao_lin[ao3], ao_lin[ao3], ao_lin[ao3], 1.0)

			_push_quad(
				verts, norms, uvs, cols, idxs,
				Vector3(x0, h, z0), Vector3(x0, h, z1), Vector3(x1, h, z1), Vector3(x1, h, z0),
				Vector3.UP, uv, c0, c1, c2, c3
			)

			# Emit exposed vertical step risers on individual cells inside the run
			for rx in range(run_len):
				var cur_ix := ix + rx
				var cx0 := x_min + float(cur_ix) * cell_xz
				var cx1 := cx0 + cell_xz
				var cidx := iz * nx + cur_ix
				var ch := h_grid[cidx]
				var riser_pid := 30 if (pid == 29 or pid == 30) else 39 # dirt_road_shadow / leaf_forest step
				var ruv := _palette_uv(riser_pid)
				var top_c := Color(ao_lin[0], ao_lin[0], ao_lin[0], 1.0)
				var bot_c := Color(ao_lin[2], ao_lin[2], ao_lin[2], 1.0)

				var nh_f := h_grid[(iz + 1) * nx + cur_ix] if iz + 1 < nz else base_y
				if ch > nh_f + 0.005:
					_push_quad(
						verts, norms, uvs, cols, idxs,
						Vector3(cx0, nh_f, z1), Vector3(cx1, nh_f, z1), Vector3(cx1, ch, z1), Vector3(cx0, ch, z1),
						Vector3(0.0, 0.0, 1.0), ruv, bot_c, bot_c, top_c, top_c
					)
				var nh_b := h_grid[(iz - 1) * nx + cur_ix] if iz > 0 else base_y
				if ch > nh_b + 0.005:
					_push_quad(
						verts, norms, uvs, cols, idxs,
						Vector3(cx1, nh_b, z0), Vector3(cx0, nh_b, z0), Vector3(cx0, ch, z0), Vector3(cx1, ch, z0),
						Vector3(0.0, 0.0, -1.0), ruv, bot_c, bot_c, top_c, top_c
					)
				var nh_r := h_grid[iz * nx + (cur_ix + 1)] if cur_ix + 1 < nx else base_y
				if ch > nh_r + 0.005:
					_push_quad(
						verts, norms, uvs, cols, idxs,
						Vector3(cx1, nh_r, z1), Vector3(cx1, nh_r, z0), Vector3(cx1, ch, z0), Vector3(cx1, ch, z1),
						Vector3(1.0, 0.0, 0.0), ruv, bot_c, bot_c, top_c, top_c
					)
				var nh_l := h_grid[iz * nx + (cur_ix - 1)] if cur_ix > 0 else base_y
				if ch > nh_l + 0.005:
					_push_quad(
						verts, norms, uvs, cols, idxs,
						Vector3(cx0, nh_l, z0), Vector3(cx0, nh_l, z1), Vector3(cx0, ch, z1), Vector3(cx0, ch, z0),
						Vector3(-1.0, 0.0, 0.0), ruv, bot_c, bot_c, top_c, top_c
					)

			ix += run_len

	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idxs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


func _corner_ao_level(s1: bool, s2: bool, corner: bool) -> int:
	if s1 and s2:
		return 3
	return int(s1) + int(s2) + int(corner)


func _push_quad(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	cols: PackedColorArray,
	idxs: PackedInt32Array,
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	p3: Vector3,
	nrm: Vector3,
	uv: Vector2,
	c0: Color,
	c1: Color,
	c2: Color,
	c3: Color
) -> void:
	var vb := verts.size()
	verts.append(p0)
	verts.append(p1)
	verts.append(p2)
	verts.append(p3)
	for _k in range(4):
		norms.append(nrm)
		uvs.append(uv)
	cols.append(c0)
	cols.append(c1)
	cols.append(c2)
	cols.append(c3)
	idxs.append(vb)
	idxs.append(vb + 2)
	idxs.append(vb + 1)
	idxs.append(vb)
	idxs.append(vb + 3)
	idxs.append(vb + 2)


func _build_foreground_micro_voxel_details(parent: Node3D) -> void:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idxs := PackedInt32Array()

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261121

	# Scatter crisp 0.04m / 0.08m pebbles & grass-curb voxel accents along road shoulders
	for i in range(110):
		var px := rng.randf_range(-8.4, 8.4)
		var road_z := sin(px * 0.14) * 0.32
		var side := 1.0 if (i % 2 == 0) else -1.0
		var pz := road_z + side * rng.randf_range(1.42, 2.45)
		var py := get_stage_height(px, pz)
		var w := VOXEL_SIZE_M * (1.0 if (i % 3 != 0) else 2.0)
		var h := VOXEL_SIZE_M * (1.0 if (i % 4 != 0) else 2.0)
		var pid := 21 if (i % 4 == 0) else (30 if absf(pz - road_z) < 1.85 else (55 if i % 17 == 0 else (54 if i % 19 == 0 else 37)))
		_push_voxel_box(verts, norms, uvs, cols, idxs, Vector3(px, py, pz), Vector3(w, h, w), pid)

	if verts.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idxs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = "VoxelMicroDetails"
	mi.mesh = mesh
	mi.material_override = _voxel_terrain_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _push_voxel_box(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	cols: PackedColorArray,
	idxs: PackedInt32Array,
	center_bottom: Vector3,
	size: Vector3,
	pid: int
) -> void:
	var x0 := center_bottom.x - size.x * 0.5
	var x1 := center_bottom.x + size.x * 0.5
	var y0 := center_bottom.y
	var y1 := center_bottom.y + size.y
	var z0 := center_bottom.z - size.z * 0.5
	var z1 := center_bottom.z + size.z * 0.5
	var uv := _palette_uv(pid)
	var c_top := Color(1.0, 1.0, 1.0, 1.0)
	var c_side := Color(0.84, 0.84, 0.84, 1.0)

	_push_quad(verts, norms, uvs, cols, idxs, Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3.UP, uv, c_top, c_top, c_top, c_top)
	_push_quad(verts, norms, uvs, cols, idxs, Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3(0, 0, 1), uv, c_side, c_side, c_top, c_top)
	_push_quad(verts, norms, uvs, cols, idxs, Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(0, 0, -1), uv, c_side, c_side, c_top, c_top)
	_push_quad(verts, norms, uvs, cols, idxs, Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(1, 0, 0), uv, c_side, c_side, c_top, c_top)
	_push_quad(verts, norms, uvs, cols, idxs, Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0), Vector3(-1, 0, 0), uv, c_side, c_side, c_top, c_top)


func _mount_distant_windmill(parent: Node3D) -> void:
	var wm_root := Node3D.new()
	wm_root.name = "DistantWindmillGroup"
	var wm_pos := Vector3(WINDMILL_PAD_CENTER.x, get_stage_height(WINDMILL_PAD_CENTER.x, WINDMILL_PAD_CENTER.y), WINDMILL_PAD_CENTER.y)
	wm_root.position = wm_pos
	wm_root.rotation_degrees.y = 14.0
	wm_root.scale = Vector3.ONE * 0.74
	parent.add_child(wm_root)

	var tower := _mount_voxel_prop("windmill_tower", Vector3.ZERO, 0.0, Vector3.ONE, wm_root, "DistantWindmillTower")
	var hub_pos := Vector3(0.0, 4.56, 2.08)
	var meta_entry := _get_manifest_entry("windmill_tower_vox")
	var hub_v: Variant = meta_entry.get("hub_local_pos", null)
	if hub_v is Array and (hub_v as Array).size() >= 3:
		var ha := hub_v as Array
		hub_pos = Vector3(float(ha[0]), float(ha[1]), float(ha[2]))
	elif tower != null:
		var taabb := _compute_mesh_aabb(tower)
		if taabb.size.y > 0.5:
			hub_pos = Vector3(0.0, taabb.position.y + taabb.size.y * 0.72, taabb.position.z + taabb.size.z * 0.98)

	_windmill_blades_node = _mount_voxel_prop("windmill_blades", hub_pos, 0.0, Vector3.ONE, wm_root, "DistantWindmillBlades", false)


func _mount_distant_town_skyline(parent: Node3D) -> void:
	var town_root := Node3D.new()
	town_root.name = "DistantMorningwindTownGroup"
	var ty := get_stage_height(TOWN_PAD_CENTER.x, TOWN_PAD_CENTER.y)
	town_root.position = Vector3(TOWN_PAD_CENTER.x, ty, TOWN_PAD_CENTER.y)
	town_root.rotation_degrees.y = -12.0
	town_root.scale = Vector3.ONE * 0.62
	parent.add_child(town_root)

	_mount_voxel_prop("north_gate", Vector3.ZERO, 0.0, Vector3.ONE, town_root, "DistantNorthGate")
	_mount_voxel_prop("bg_cottage", Vector3(-3.8, 0.0, -3.4), 10.0, Vector3.ONE * 0.92, town_root, "DistantTownCottageL")
	_mount_voxel_prop("west_house", Vector3(4.2, 0.0, -3.6), -14.0, Vector3.ONE * 0.95, town_root, "DistantTownHouseR")
	_mount_voxel_prop("oak_tree", Vector3(7.4, 0.0, -1.8), 25.0, Vector3.ONE * 1.05, town_root, "DistantTownOak")

	# Procedural voxel crenellated stone curtain walls flanking the North Gate
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idxs := PackedInt32Array()

	for wing_sign in [-1.0, 1.0]:
		var wall_cx: float = wing_sign * 5.2
		# Main sandstone wall body
		_push_voxel_box(verts, norms, uvs, cols, idxs, Vector3(wall_cx, 0.0, 0.0), Vector3(4.2, 2.72, 1.12), 20)
		# Lower stone footing
		_push_voxel_box(verts, norms, uvs, cols, idxs, Vector3(wall_cx, 0.0, 0.0), Vector3(4.36, 0.56, 1.28), 22)
		# Upper parapet trim
		_push_voxel_box(verts, norms, uvs, cols, idxs, Vector3(wall_cx, 2.60, 0.0), Vector3(4.32, 0.24, 1.24), 19)
		# Battlement merlons
		for m in range(4):
			var mx := wall_cx - 1.56 + float(m) * 1.04
			_push_voxel_box(verts, norms, uvs, cols, idxs, Vector3(mx, 2.84, 0.40), Vector3(0.56, 0.44, 0.36), 19)
			_push_voxel_box(verts, norms, uvs, cols, idxs, Vector3(mx, 2.84, -0.40), Vector3(0.56, 0.44, 0.36), 21)

	# Small flanking watch-turret on the left wall end (echoing 05_battle_cmd_target.png)
	_push_voxel_box(verts, norms, uvs, cols, idxs, Vector3(-7.4, 0.0, 0.1), Vector3(1.60, 3.60, 1.60), 17)
	_push_voxel_box(verts, norms, uvs, cols, idxs, Vector3(-7.4, 3.60, 0.1), Vector3(1.92, 0.40, 1.92), 32)
	_push_voxel_box(verts, norms, uvs, cols, idxs, Vector3(-7.4, 4.00, 0.1), Vector3(1.44, 0.48, 1.44), 31)
	_push_voxel_box(verts, norms, uvs, cols, idxs, Vector3(-7.4, 4.48, 0.1), Vector3(0.88, 0.48, 0.88), 31)
	_push_voxel_box(verts, norms, uvs, cols, idxs, Vector3(-7.4, 4.96, 0.1), Vector3(0.32, 0.40, 0.32), 36)

	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idxs
	var wall_mesh := ArrayMesh.new()
	wall_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var wall_mi := MeshInstance3D.new()
	wall_mi.name = "DistantCurtainWalls"
	wall_mi.mesh = wall_mesh
	wall_mi.material_override = _voxel_terrain_mat
	wall_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	town_root.add_child(wall_mi)


func _build_pollen_particles(parent: Node3D) -> void:
	var pollen_mesh := BoxMesh.new()
	pollen_mesh.size = Vector3(0.042, 0.042, 0.042)
	var p_mat := StandardMaterial3D.new()
	p_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	p_mat.vertex_color_use_as_albedo = true
	p_mat.albedo_color = Color.WHITE
	pollen_mesh.material = p_mat

	_pollen_particles = CPUParticles3D.new()
	_pollen_particles.name = "BattleVoxelPollen"
	_pollen_particles.position = Vector3(0.0, 2.2, 0.0)
	_pollen_particles.amount = 64
	_pollen_particles.lifetime = 6.2
	_pollen_particles.preprocess = 2.4
	_pollen_particles.mesh = pollen_mesh
	_pollen_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pollen_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_pollen_particles.emission_box_extents = Vector3(8.5, 2.2, 5.2)
	_pollen_particles.direction = Vector3(0.65, 0.16, 0.12)
	_pollen_particles.spread = 32.0
	_pollen_particles.gravity = Vector3(0.06, -0.03, 0.02)
	_pollen_particles.initial_velocity_min = 0.22
	_pollen_particles.initial_velocity_max = 0.58
	_pollen_particles.angular_velocity_min = -40.0
	_pollen_particles.angular_velocity_max = 40.0
	_pollen_particles.scale_amount_min = 0.72
	_pollen_particles.scale_amount_max = 1.28

	var grad := Gradient.new()
	grad.set_color(0, Color("#FFE78C", 0.0))
	grad.add_point(0.20, Color("#FFE278", 0.88))
	grad.add_point(0.76, Color("#FFD25A", 0.76))
	grad.set_color(grad.get_point_count() - 1, Color("#FFD25A", 0.0))
	_pollen_particles.color_ramp = grad
	_pollen_particles.emitting = true
	parent.add_child(_pollen_particles)


func _load_voxel_glb(res_path: String) -> Node3D:
	if res_path.is_empty():
		return null
	if _packed_cache.has(res_path):
		var cached_pk := _packed_cache[res_path] as PackedScene
		if cached_pk != null:
			return cached_pk.instantiate() as Node3D

	if ResourceLoader.exists(res_path):
		var pk := ResourceLoader.load(res_path) as PackedScene
		if pk != null:
			_packed_cache[res_path] = pk
			return pk.instantiate() as Node3D

	var abs_p := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var gltf := GLTFDocument.new()
		var state := GLTFState.new()
		var err := gltf.append_from_file(abs_p, state)
		if err == OK:
			var gen := gltf.generate_scene(state)
			if gen is Node3D:
				return gen as Node3D
			if gen != null:
				gen.queue_free()
	return null


func _apply_voxel_material_rules(root: Node, duplicate_for_unit: bool = false) -> void:
	if root == null:
		return
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D and cur.name != "ContactShadowDisc":
			var mi := cur as MeshInstance3D
			var mesh := mi.mesh
			if mesh != null:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				for s_idx in range(mesh.get_surface_count()):
					var orig_mat := mi.get_active_material(s_idx)
					if orig_mat == null:
						orig_mat = mesh.surface_get_material(s_idx)
					var mat: BaseMaterial3D = null
					if orig_mat is BaseMaterial3D:
						mat = (orig_mat.duplicate() as BaseMaterial3D) if duplicate_for_unit else (orig_mat as BaseMaterial3D)
					else:
						var std := StandardMaterial3D.new()
						std.albedo_texture = _palette_tex
						mat = std
					if mat != null:
						mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
						mat.roughness = 0.88
						mat.metallic = 0.0
						mat.metallic_specular = 0.15
						var arrays := mesh.surface_get_arrays(s_idx)
						if arrays.size() > Mesh.ARRAY_COLOR and arrays[Mesh.ARRAY_COLOR] != null:
							mat.vertex_color_use_as_albedo = true
							mat.vertex_color_is_srgb = false
						if duplicate_for_unit:
							mi.set_surface_override_material(s_idx, mat)
						else:
							mesh.surface_set_material(s_idx, mat)
		for ch in cur.get_children():
			stack.append(ch)


func _mount_voxel_prop(prop_key: String, pos: Vector3, yaw_deg: float, scl: Vector3, parent: Node3D, node_name: String, ground_to_y0: bool = true) -> Node3D:
	var path := str(VOXEL_STAGE_PROPS.get(prop_key, ""))
	var inst := _load_voxel_glb(path)
	if inst == null:
		return null
	inst.name = node_name
	_apply_voxel_material_rules(inst, false)
	var y_off := 0.0
	if ground_to_y0:
		var aabb := _compute_mesh_aabb(inst)
		if aabb.size.y > 0.01:
			y_off = -aabb.position.y * scl.y
	inst.position = Vector3(pos.x, pos.y + y_off, pos.z)
	inst.rotation_degrees.y = yaw_deg
	inst.scale = scl
	parent.add_child(inst)
	return inst


func _spawn_combatants() -> void:
	_units_root = get_node_or_null("CombatantsRoot") as Node3D
	if _units_root == null:
		_units_root = Node3D.new()
		_units_root.name = "CombatantsRoot"
		add_child(_units_root)
	for ch in _units_root.get_children():
		ch.queue_free()

	_vfx_root = get_node_or_null("VFXRoot") as Node3D
	if _vfx_root == null:
		_vfx_root = Node3D.new()
		_vfx_root.name = "VFXRoot"
		add_child(_vfx_root)
	for ch in _vfx_root.get_children():
		ch.queue_free()

	allies.clear()
	enemies.clear()

	# Allies fixed on RIGHT (+X), facing LEFT (-X -> unit yaw +90 deg, +Z model pivot rotated 180 deg)
	for pm in GameState.party:
		var uid := str(pm["id"])
		var cfg: Dictionary = ALLY_VOXEL_MODELS.get(uid, ALLY_VOXEL_MODELS["aren"])
		var bpos: Vector3 = cfg["pos"] as Vector3
		bpos.y = get_stage_height(bpos.x, bpos.z)

		var unit_node := Node3D.new()
		unit_node.name = "Ally_" + uid
		unit_node.position = bpos
		unit_node.rotation_degrees.y = 90.0
		_units_root.add_child(unit_node)

		var pivot := Node3D.new()
		pivot.name = "ModelPivot"
		pivot.rotation_degrees.y = 180.0
		unit_node.add_child(pivot)

		var model_inst := _load_voxel_glb(str(cfg["model_path"]))
		var ap: AnimationPlayer = null
		var proc_rig: VoxelProceduralRig = null
		var top_y := float(cfg.get("target_h", 1.60))
		if model_inst != null:
			pivot.add_child(model_inst)
			_apply_voxel_material_rules(model_inst, true)
			_ground_and_fit_voxel_model(model_inst, float(cfg.get("target_h", 1.60)), bool(cfg.get("rigged", false)))
			top_y = _measure_visual_top_y(model_inst, top_y)
			if bool(cfg.get("rigged", false)):
				ap = _setup_voxel_animations(model_inst)
				_play_anim_on_player(ap, "idle", 0.0, true)
			proc_rig = _attach_procedural_rig(model_inst, str(cfg["model_path"]), bpos, ap)

		MaterialStylizer.attach_contact_shadow_disc(unit_node, float(cfg.get("shadow_r", 0.42)), 0.36)

		allies.append({
			"uid": uid,
			"name": str(pm["name"]),
			"side": "ally",
			"is_humanoid": true,
			"is_rigged": (bool(cfg.get("rigged", false)) and ap != null) or proc_rig != null,
			"proc_rig": proc_rig,
			"proc_motion": "idle",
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
			"visual_top_y": top_y,
			"home_pos": bpos,
			"home_yaw": 90.0,
			"node": unit_node,
			"pivot": pivot,
			"model": model_inst,
			"anim": ap,
			"party_ref": pm,
			"idle_phase": float(allies.size()) * 1.4,
		})

	# Enemies fixed on LEFT (-X), facing RIGHT (+X -> unit yaw -90 deg)
	var enemy_defs := _resolve_enemy_defs()
	for ed in enemy_defs:
		var euid := str(ed["uid"])
		var epos: Vector3 = ed["pos"] as Vector3
		epos.y = get_stage_height(epos.x, epos.z)

		var en_node := Node3D.new()
		en_node.name = "Enemy_" + euid
		en_node.position = epos
		en_node.rotation_degrees.y = -90.0
		_units_root.add_child(en_node)

		var pivot := Node3D.new()
		pivot.name = "ModelPivot"
		pivot.rotation_degrees.y = 180.0
		en_node.add_child(pivot)

		var mpath := str(ed["model_path"])
		var model_inst := _load_voxel_glb(mpath)
		if model_inst == null and ed.has("fallback_model_path"):
			mpath = str(ed["fallback_model_path"])
			model_inst = _load_voxel_glb(mpath)
		var ap: AnimationPlayer = null
		var proc_rig: VoxelProceduralRig = null
		var top_y := float(ed.get("target_h", 1.2))
		if model_inst != null:
			pivot.add_child(model_inst)
			_apply_voxel_material_rules(model_inst, true)
			_ground_and_fit_voxel_model(model_inst, float(ed.get("target_h", 1.2)), false)
			top_y = _measure_visual_top_y(model_inst, top_y)
			ap = _setup_voxel_animations(model_inst)
			if ap != null:
				_play_anim_on_player(ap, "idle", 0.0, true)
			proc_rig = _attach_procedural_rig(model_inst, mpath, epos, ap)

		MaterialStylizer.attach_contact_shadow_disc(en_node, float(ed.get("shadow_r", 0.44)), 0.36)

		enemies.append({
			"uid": euid,
			"name": str(ed["name"]),
			"side": "enemy",
			"is_humanoid": bool(ed.get("is_humanoid", false)),
			"is_rigged": ap != null or proc_rig != null,
			"proc_rig": proc_rig,
			"proc_motion": "idle",
			"max_hp": int(ed["max_hp"]),
			"hp": int(ed["max_hp"]),
			"max_mp": int(ed.get("max_mp", 0)),
			"mp": 0,
			"atk": int(ed["atk"]),
			"def": int(ed["def"]),
			"spd": int(ed["spd"]),
			"defending": false,
			"dissolved": false,
			"visual_top_y": top_y,
			"home_pos": epos,
			"home_yaw": -90.0,
			"node": en_node,
			"pivot": pivot,
			"model": model_inst,
			"anim": ap,
			"idle_phase": 0.9 + float(enemies.size()) * 1.6,
		})


func _resolve_enemy_defs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var enc_id := _get_encounter_id()
	if enc_id == "legacy_with_mage" and ENEMY_BACKUP_DEFS.has("skeleton_mage"):
		out.append((PRIMARY_ENEMY_DEFS[0] as Dictionary).duplicate(true))
		out.append((ENEMY_BACKUP_DEFS["skeleton_mage"] as Dictionary).duplicate(true))
		out.append((PRIMARY_ENEMY_DEFS[2] as Dictionary).duplicate(true))
		return out
	for d in PRIMARY_ENEMY_DEFS:
		out.append((d as Dictionary).duplicate(true))
	return out


func _ground_and_fit_voxel_model(model_inst: Node3D, target_h: float, preserve_scale: bool) -> void:
	var aabb := _compute_mesh_aabb(model_inst)
	if aabb.size.y <= 0.02:
		return
	var scl := 1.0
	if not preserve_scale and absf(aabb.size.y - target_h) > 0.14:
		scl = clampf(target_h / aabb.size.y, 0.45, 2.0)
	model_inst.scale = Vector3.ONE * scl
	model_inst.position = Vector3(0.0, -aabb.position.y * scl, 0.0)


func _measure_visual_top_y(model_inst: Node3D, fallback_h: float) -> float:
	var aabb := _compute_mesh_aabb(model_inst)
	if aabb.size.y <= 0.05:
		return fallback_h
	return clampf((aabb.position.y + aabb.size.y) * model_inst.scale.y + model_inst.position.y, 0.72, 2.35)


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
		for ch in cur.get_children():
			stack.append(ch)
	return result


func _setup_voxel_animations(root: Node) -> AnimationPlayer:
	var ap := MaterialStylizer.find_animation_player(root)
	if ap == null:
		return null
	for anim_key in ap.get_animation_list():
		var anim := ap.get_animation(anim_key)
		if anim == null:
			continue
		var tail := anim_key.get_slice("/", anim_key.get_slice_count("/") - 1).to_lower()
		var should_loop := (tail == "idle" or tail == "walk" or tail == "run" or tail.begins_with("idle") or tail.begins_with("walk"))
		anim.loop_mode = Animation.LOOP_LINEAR if should_loop else Animation.LOOP_NONE
	if not ap.animation_finished.is_connected(_on_voxel_anim_finished.bind(ap)):
		ap.animation_finished.connect(_on_voxel_anim_finished.bind(ap))
	return ap


func _on_voxel_anim_finished(anim_name: StringName, ap: AnimationPlayer) -> void:
	if not is_instance_valid(ap):
		return
	var tail := String(anim_name).get_slice("/", String(anim_name).get_slice_count("/") - 1).to_lower()
	if tail == "attack" or tail == "hit":
		_play_anim_on_player(ap, "idle", 0.14, false)


func _resolve_voxel_anim_name(ap: AnimationPlayer, target: String) -> String:
	if ap == null or target.is_empty():
		return ""
	if ap.has_animation(target):
		return target
	var norm := target.to_lower()
	var cands: Array[String] = [norm]
	match norm:
		"run":
			cands = ["run", "walk"]
		"aren_attack", "aren_skill":
			cands = ["attack"]
		"cast":
			cands = ["attack", "idle"]
		"aren_victory", "victory":
			cands = ["idle"]
		"death":
			cands = ["hit"]
	var avail := ap.get_animation_list()
	for c in cands:
		for full_name in avail:
			var tail := full_name.get_slice("/", full_name.get_slice_count("/") - 1).to_lower()
			if tail == c:
				return full_name
	return ""


func _play_anim_on_player(ap: AnimationPlayer, target: String, blend: float = 0.12, force_restart: bool = false, speed_scale: float = 1.0) -> float:
	if ap == null or not is_instance_valid(ap):
		return 0.0
	var resolved := _resolve_voxel_anim_name(ap, target)
	if resolved.is_empty():
		return 0.0
	if not force_restart and ap.current_animation == resolved and ap.is_playing():
		ap.speed_scale = speed_scale
		return ap.current_animation_length
	ap.speed_scale = speed_scale
	ap.play(resolved, blend)
	var anim := ap.get_animation(resolved)
	return anim.length if anim != null else 0.55


func _load_modular_rig_meta(model_path: String) -> Dictionary:
	var meta_path := ProjectSettings.globalize_path(model_path.get_basename() + ".meta.json")
	if not FileAccess.file_exists(meta_path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
	if parsed is Dictionary:
		var mr: Variant = (parsed as Dictionary).get("modular_rig", {})
		if mr is Dictionary:
			return mr as Dictionary
	return {}


func _attach_procedural_rig(model_inst: Node3D, model_path: String, world_pos: Vector3, ap: AnimationPlayer) -> VoxelProceduralRig:
	if model_inst == null or model_inst.find_child("Part_torso", true, false) == null:
		return null
	var rig := VoxelProceduralRigScript.new()
	rig.name = "VoxelProceduralRig"
	model_inst.add_child(rig)
	rig.setup(model_inst, _load_modular_rig_meta(model_path))
	rig.reset_foot_locks(world_pos)
	if ap != null:
		ap.stop()
	return rig


func _play_unit_anim(unit: Dictionary, anim_key: String, blend: float = 0.10, force_restart: bool = false) -> float:
	var rig := unit.get("proc_rig", null) as VoxelProceduralRig
	if rig != null and is_instance_valid(rig):
		var kl := anim_key.to_lower()
		if kl in ["idle", "walk", "run"]:
			unit["proc_motion"] = kl
			rig.set_motion_state(kl)
		else:
			rig.trigger_oneshot(kl, 0.45)
		return 0.45
	var ap := unit.get("anim") as AnimationPlayer
	if ap != null:
		var spd := 1.35 if (anim_key == "run") else 1.0
		return _play_anim_on_player(ap, anim_key, blend, force_restart, spd)
	_play_static_voxel_motion(unit, anim_key)
	return 0.45


func _play_static_voxel_motion(unit: Dictionary, anim_key: String) -> void:
	var pivot := unit.get("pivot") as Node3D
	if pivot == null or not is_instance_valid(pivot):
		return
	var k := anim_key.to_lower()
	if k == "idle":
		var tw_idle := create_tween().set_parallel(true)
		tw_idle.tween_property(pivot, "position", Vector3.ZERO, 0.14)
		tw_idle.tween_property(pivot, "rotation_degrees", Vector3(0.0, 180.0, 0.0), 0.14)
		tw_idle.tween_property(pivot, "scale", Vector3.ONE, 0.14)
		return
	if k == "run" or k == "walk":
		var tw_hop := create_tween()
		tw_hop.tween_property(pivot, "position:y", 0.11, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw_hop.parallel().tween_property(pivot, "rotation_degrees:x", -8.0, 0.09)
		tw_hop.tween_property(pivot, "position:y", 0.0, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw_hop.parallel().tween_property(pivot, "rotation_degrees:x", 0.0, 0.10)
		return
	if "attack" in k or "skill" in k:
		var tw_atk := create_tween()
		tw_atk.tween_property(pivot, "rotation_degrees", Vector3(10.0, 194.0, 0.0), 0.10)
		tw_atk.tween_property(pivot, "rotation_degrees", Vector3(-20.0, 164.0, 0.0), 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw_atk.parallel().tween_property(pivot, "position:y", 0.12, 0.09)
		tw_atk.tween_property(pivot, "rotation_degrees", Vector3(0.0, 180.0, 0.0), 0.18)
		tw_atk.parallel().tween_property(pivot, "position:y", 0.0, 0.18)
		return
	if k == "cast":
		var tw_cast := create_tween()
		tw_cast.tween_property(pivot, "position:y", 0.16, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw_cast.parallel().tween_property(pivot, "scale", Vector3(1.04, 1.06, 1.04), 0.18)
		tw_cast.tween_property(pivot, "position:y", 0.0, 0.22)
		tw_cast.parallel().tween_property(pivot, "scale", Vector3.ONE, 0.22)
		return
	if k == "hit":
		var tw_hit := create_tween()
		tw_hit.tween_property(pivot, "position", Vector3(0.08, 0.06, -0.06), 0.05)
		tw_hit.parallel().tween_property(pivot, "rotation_degrees", Vector3(14.0, 180.0, 6.0), 0.05)
		tw_hit.tween_property(pivot, "position", Vector3(-0.06, 0.02, 0.04), 0.06)
		tw_hit.tween_property(pivot, "position", Vector3.ZERO, 0.14)
		tw_hit.parallel().tween_property(pivot, "rotation_degrees", Vector3(0.0, 180.0, 0.0), 0.14)
		return
	if "victory" in k:
		var tw_vic := create_tween()
		tw_vic.tween_property(pivot, "position:y", 0.24, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw_vic.tween_property(pivot, "position:y", 0.0, 0.18).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _init_vfx_and_camera_director() -> void:
	_vfx_mgr = BattleVfxManagerScript.new()
	_vfx_mgr.name = "BattleVfxManager"
	add_child(_vfx_mgr)
	_vfx_mgr.warm_up(get_viewport())

	_cam_director = BattleCameraDirectorScript.new()
	_cam_director.name = "BattleCameraDirector"
	add_child(_cam_director)
	_cam_director.setup(battle_cam, CAM_HOME_POS, CAM_HOME_LOOK, CAM_FOV)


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
	for f in ["--benchmark", "--verify-edge", "--skip-opening", "--slice-2d-e2e", "--benchmark-2d"]:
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
	_cam_director.play_opening_sweep(2.2)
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


func _init_audio() -> void:
	for i in range(4):
		var p := AudioStreamPlayer.new()
		p.name = "UISFXPlayer_%d" % i
		p.bus = &"Master"
		add_child(p)
		_sfx_players.append(p)

	for key in SFX_KEYS.keys():
		var path: String = str(SFX_KEYS[key])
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
	var hand_t := _load_tex_safe(KIT_DIR + "cursor_hand.png")
	if hand_t != null:
		return hand_t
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

	# 1. Top-Left: Walnut Ribbon + 6 Circular Portrait Turn-Order Bar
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

	# 2. Top-Center: Battle Action Banner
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

	# 3. 3D Projected Target Overhead Arrow + Floating Nameplate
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
	_target_arrow_rect.size = Vector2(34.0, 92.0)
	_target_arrow_rect.position = Vector2(-17.0, -98.0)
	_target_arrow_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_target_cursor_ctrl.add_child(_target_arrow_rect)

	_target_nameplate = PanelContainer.new()
	_target_nameplate.name = "TargetNameplate"
	_target_nameplate.theme_type_variation = &"ParchmentCompact"
	_target_nameplate.custom_minimum_size = Vector2(250.0, 0.0)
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

	# 4. Floating Damage / Heal Numbers Layer
	_float_layer = Control.new()
	_float_layer.name = "FloatingNumbersLayer"
	_float_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_float_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.add_child(_float_layer)

	# 5. Bottom-Left: Main 5-Command ParchmentWindow + Side Submenu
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

	# 6. Bottom-Right: Compact Horizontal 3-Hero Status Cards + Shared Limit Gauge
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
	var banner_inst := SkillBannerOverlayScript.new() as SkillBannerOverlay
	_skill_banner_overlay = banner_inst
	_skill_banner_overlay.name = "SkillBannerOverlay"
	_skill_banner_overlay.set_sfx_callback(Callable(self, "_play_sfx"))
	_root_ctrl.add_child(_skill_banner_overlay)

	# 7. Victory / Defeat Settlement Modal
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
	_result_confirm_btn.text = "返回晨风镇 [Enter]"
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

	# 8. Floating Feather Menu Cursor
	_menu_cursor = TextureRect.new()
	_menu_cursor.name = "FeatherMenuCursor"
	_menu_cursor.texture = _load_menu_cursor_tex()
	_menu_cursor.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_menu_cursor.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_menu_cursor.size = Vector2(84.0, 29.0)
	_menu_cursor.visible = false
	_menu_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.add_child(_menu_cursor)

	# 9. Top-Right Audio Settings Hint Button
	_audio_hint_btn = Button.new()
	_audio_hint_btn.name = "BattleAudioHintBtn"
	_audio_hint_btn.theme_type_variation = &"SubCommandButton"
	_audio_hint_btn.focus_mode = Control.FOCUS_NONE
	_audio_hint_btn.text = "♪ [M] 音量/署名"
	_audio_hint_btn.add_theme_font_size_override("font_size", 15)
	_audio_hint_btn.pressed.connect(_toggle_audio_settings_overlay)
	_root_ctrl.add_child(_audio_hint_btn)

	# 10. Opening Camera Sweep Prompt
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

	_cached_shatter_cube_mesh = BoxMesh.new()
	_cached_shatter_cube_mesh.size = Vector3(VOXEL_SIZE_M * 1.4, VOXEL_SIZE_M * 1.4, VOXEL_SIZE_M * 1.4)

	if _root_ctrl != null:
		var warm_ui := Control.new()
		warm_ui.name = "BattleVoxelUIWarmupHost"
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
		var wtw := warm_ui.create_tween()
		wtw.set_ignore_time_scale(true)
		wtw.tween_interval(0.30)
		wtw.tween_callback(warm_ui.queue_free)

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
	if _windmill_blades_node != null and is_instance_valid(_windmill_blades_node):
		_windmill_blades_node.rotate_z(deg_to_rad(-WINDMILL_SPEED_DEG) * delta)
	_update_tilt_shift_dof()
	var t := float(Time.get_ticks_msec()) * 0.001
	_update_procedural_battle_rigs(delta)
	_update_static_unit_idle_motion(t)


func _update_procedural_battle_rigs(delta: float) -> void:
	for pool in [allies, enemies]:
		for u in pool:
			if int(u.get("hp", 0)) <= 0:
				continue
			var rig := u.get("proc_rig", null) as VoxelProceduralRig
			var model := u.get("model", null) as Node3D
			var unode := u.get("node", null) as Node3D
			if rig == null or model == null or not is_instance_valid(rig) or not is_instance_valid(model):
				continue
			var mot := str(u.get("proc_motion", "idle"))
			rig.set_motion_state(mot)
			var yaw := unode.rotation.y if unode != null else 0.0
			rig.update_rig(delta, model.global_position, yaw)
	_update_turn_slot_pulse(t)
	_update_low_hp_alerts(t)
	_update_target_overhead_cursor(t)
	_update_menu_cursor(delta, t)


func _update_static_unit_idle_motion(t: float) -> void:
	if action_busy:
		return
	for pool in [allies, enemies]:
		for u in pool:
			if int(u.get("hp", 0)) <= 0 or bool(u.get("is_rigged", false)) or u.get("proc_rig", null) != null:
				continue
			var model := u.get("model") as Node3D
			if model == null or not is_instance_valid(model):
				continue
			var phase := float(u.get("idle_phase", 0.0))
			var uid := str(u.get("uid", ""))
			var bob := sin(t * 2.4 + phase)
			if uid == "slime":
				model.scale.y = 1.0 + bob * 0.045
				model.scale.x = 1.0 - bob * 0.025
				model.scale.z = 1.0 - bob * 0.025
			else:
				model.scale.y = 1.0 + bob * 0.014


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
	var vp_size := _get_viewport_size_safe()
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
		if int(a["hp"]) > 0:
			all_units.append(a)
	for e in enemies:
		if int(e["hp"]) > 0:
			all_units.append(e)
	all_units.sort_custom(func(u1: Dictionary, u2: Dictionary) -> bool: return int(u1["spd"]) > int(u2["spd"]))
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
		living.sort_custom(func(u1: Dictionary, u2: Dictionary) -> bool: return int(u1["spd"]) > int(u2["spd"]))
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
		_limit_btn.text = "极限合击" if limit_ready else "极限"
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
		var is_active := (not active_unit.is_empty() and str(active_unit["uid"]) == uid)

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
		var uid := str(u.get("uid", ""))
		var is_ally := (str(u.get("side", "ally")) == "ally")
		var port_fname := str(TURN_PORTRAIT_FILES.get(uid, "aren.png"))
		var port_path := PORTRAITS_TURN_DIR + port_fname
		if not ResourceLoader.exists(port_path):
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


func _set_voxel_target_highlight(model: Node, enabled: bool, highlight_color: Color = Color("#FFD147")) -> void:
	if model == null or not is_instance_valid(model):
		return
	var stack: Array[Node] = [model]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D and cur.name != "ContactShadowDisc":
			var mi := cur as MeshInstance3D
			var surf_cnt := mi.get_surface_override_material_count()
			if surf_cnt == 0 and mi.mesh != null:
				surf_cnt = mi.mesh.get_surface_count()
			for s_idx in range(surf_cnt):
				var mat := mi.get_surface_override_material(s_idx)
				if mat == null:
					var active_mat := mi.get_active_material(s_idx)
					if active_mat != null:
						mat = active_mat.duplicate()
						mi.set_surface_override_material(s_idx, mat)
				if mat == null:
					continue
				if enabled:
					if _outline_shader != null:
						var om := ShaderMaterial.new()
						om.shader = _outline_shader
						om.set_shader_parameter("outline_color", highlight_color)
						om.set_shader_parameter("outline_width", 0.015)
						om.set_shader_parameter("depth_bias", 0.012)
						om.set_shader_parameter("use_vertex_color_normals", false)
						mat.next_pass = om
					if mat is BaseMaterial3D:
						var bm := mat as BaseMaterial3D
						bm.emission_enabled = true
						bm.emission = highlight_color
						bm.emission_energy_multiplier = 0.14
				else:
					mat.next_pass = null
					if mat is BaseMaterial3D:
						var bm := mat as BaseMaterial3D
						bm.emission_enabled = false
						bm.emission_energy_multiplier = 0.0
		for ch in cur.get_children():
			stack.append(ch)


func _refresh_target_nameplate_and_highlight() -> void:
	if _last_highlighted_model != null and is_instance_valid(_last_highlighted_model):
		_set_voxel_target_highlight(_last_highlighted_model, false)
		_last_highlighted_model = null

	if not awaiting_player_input or action_busy or battle_over or _menu_state != MenuState.SELECT_TARGET:
		return

	var tgt := _get_current_selected_target()
	if tgt.is_empty():
		return

	var model := tgt.get("model") as Node
	if model != null and is_instance_valid(model):
		var hl_col := Color("#88F0B4") if _target_scope == TargetScope.ALLY_SINGLE else Color("#FFD147")
		_set_voxel_target_highlight(model, true, hl_col)
		_last_highlighted_model = model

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
	if _last_highlighted_model != null and is_instance_valid(_last_highlighted_model):
		_set_voxel_target_highlight(_last_highlighted_model, false)
		_last_highlighted_model = null
	for a in allies:
		var m := a.get("model") as Node
		if m != null and is_instance_valid(m):
			_set_voxel_target_highlight(m, false)
	for e in enemies:
		var m := e.get("model") as Node
		if m != null and is_instance_valid(m):
			_set_voxel_target_highlight(m, false)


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
			var mb := ev as InputEventMouseButton
			if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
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
	pairs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["sx"]) < float(b["sx"]))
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
		if absf(screen_pos.x - center.x) <= 68.0 and screen_pos.y >= min_y and screen_pos.y <= max_y:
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
	_show_banner("%s 使用了【%s】！" % [str(active_unit["name"]), str(item["name"])])

	_play_unit_anim(active_unit, "cast", 0.10, true)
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
		target_ally["hp"] = mini(int(target_ally["max_hp"]), int(target_ally["hp"]) + heal)
		if _vfx_mgr != null:
			_vfx_mgr.spawn_heal_motes(t_pos)
		_spawn_floating_text(t_pos, "+%d HP" % heal, Color("#38B04A"), 40, false, "heal")
	elif int(item["heal_mp"]) > 0:
		var m_rec := int(item["heal_mp"])
		target_ally["mp"] = mini(int(target_ally["max_mp"]), int(target_ally["mp"]) + m_rec)
		if _vfx_mgr != null:
			_vfx_mgr.spawn_magic_circle(t_pos, "ice", 0.85, 0.88)
			_vfx_mgr.spawn_heal_motes(t_pos)
		_spawn_floating_text(t_pos, "+%d MP" % m_rec, Color("#4EA8DE"), 40, false, "mp")

	_p0_s03_ally_actions_done += 1
	_sync_party_to_gamestate()
	_update_all_ui()
	await get_tree().create_timer(0.45).timeout
	_play_unit_anim(active_unit, "idle", 0.15)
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

	if _cam_director != null:
		_cam_director.play_limit_sequence_pre_cutin()
		await get_tree().create_timer(0.20, true, false, true).timeout

	await _play_skill_banner_await(str(active_unit.get("name", "全员")), "晨风合击", "wind", true)

	if _cam_director != null:
		_cam_director.play_limit_sequence_orbit()
	_play_sfx("cast_charge")

	var hero_elems := {"aren": "wind", "baron": "fire", "lina": "light"}
	for a in allies:
		if int(a["hp"]) > 0:
			var a_uid := str(a["uid"])
			_play_unit_anim(a, "attack" if a_uid == "aren" else "cast", 0.08, true)
			var a_pos := (a["node"] as Node3D).global_position
			if _vfx_mgr != null:
				_vfx_mgr.spawn_magic_circle(a_pos, str(hero_elems.get(a_uid, "wind")), 1.22, 1.24)

	await get_tree().create_timer(0.46, true, false, true).timeout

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
			en["hp"] = maxi(0, int(en["hp"]) - dmg)
			var epos := (en["node"] as Node3D).global_position
			if _vfx_mgr != null:
				var elem_tag := str(impact_elems[idx % impact_elems.size()])
				_vfx_mgr.spawn_elemental_hit(elem_tag, epos)
				if idx == 0 and living_enemies.size() == 1:
					_vfx_mgr.spawn_elemental_hit("fire", epos + Vector3(0.35, 0.0, 0.25))
					_vfx_mgr.spawn_elemental_hit("light", epos + Vector3(-0.35, 0.0, -0.25))
				_vfx_mgr.spawn_hit_sparks(epos + Vector3(0.0, 0.85, 0.0), Color("#FFD166"), true)
			_spawn_floating_text(epos, "-%d!" % dmg, Color("#FFB703"), 40, true, "crit", float(hit_seq_idx) * 0.11, hit_seq_idx)
			hit_seq_idx += 1
			_pulse_voxel_hit_flash(en["model"])
			if int(en["hp"]) <= 0:
				_handle_enemy_defeat(en)
			else:
				_play_unit_anim(en, "hit", 0.08, true)

	_p0_s03_ally_actions_done += 1
	_sync_party_to_gamestate()
	_update_all_ui()
	await get_tree().create_timer(0.78).timeout

	for a in allies:
		if int(a["hp"]) > 0:
			_play_unit_anim(a, "idle", 0.15)

	var any_enemy_left := _has_living_enemy()
	if any_enemy_left and _cam_director != null:
		_cam_director.return_home(0.35)
		await get_tree().create_timer(0.35).timeout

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

	var target: Dictionary = living_allies[randi() % living_allies.size()]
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
	await get_tree().create_timer(0.24).timeout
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


func _face_node_toward(node: Node3D, target_pos: Vector3) -> void:
	if node == null:
		return
	var d := target_pos - node.global_position
	d.y = 0.0
	if d.length_squared() > 0.0004:
		node.rotation.y = atan2(-d.x, -d.z)


func _apply_hit_impact(defender: Dictionary, dmg: int, hit_pos: Vector3, spark_col: Color, is_heavy: bool, hitstop_sec: float, trigger_reaction: bool = true, hit_slot: int = -1, text_delay_sec: float = 0.0) -> void:
	defender["hp"] = maxi(0, int(defender["hp"]) - dmg)
	var def_node := defender["node"] as Node3D
	var is_enemy_target := (str(defender["side"]) == "enemy")
	var txt_col := Color("#FFF8E6") if is_enemy_target else Color("#FF4D4F")
	var f_kind := "damage_enemy" if is_enemy_target else "damage_ally"
	if _vfx_mgr != null:
		_vfx_mgr.spawn_hit_sparks(hit_pos, spark_col, is_heavy)
		if hitstop_sec > 0.005:
			_vfx_mgr.trigger_hitstop(hitstop_sec, 0.05)
	_spawn_floating_text(def_node.global_position, "-%d" % dmg, txt_col, 42, false, f_kind, text_delay_sec, hit_slot)
	_pulse_voxel_hit_flash(defender.get("model"))

	if trigger_reaction:
		if int(defender["hp"]) <= 0:
			if is_enemy_target:
				_handle_enemy_defeat(defender)
			else:
				_play_unit_anim(defender, "hit", 0.08, true)
		else:
			_play_unit_anim(defender, "hit", 0.06, true)


func _handle_enemy_defeat(en: Dictionary) -> void:
	if bool(en.get("dissolved", false)):
		return
	en["dissolved"] = true
	_play_sfx("monster_die")
	var en_node := en.get("node") as Node3D
	var en_model := en.get("model") as Node3D
	var en_pivot := en.get("pivot") as Node3D
	if en_node == null or not is_instance_valid(en_node):
		return

	_dissolve_pending_count += 1
	_spawn_voxel_shatter_burst(en_node.global_position + Vector3(0.0, 0.52, 0.0), Color("#FF9E2C"))
	if _vfx_mgr != null:
		_vfx_mgr.spawn_hit_sparks(en_node.global_position + Vector3(0.0, 0.65, 0.0), Color("#FFD166"), true)
	_pulse_voxel_hit_flash(en_model)

	var tw := create_tween()
	var shake_target := en_pivot if en_pivot != null else en_model
	if shake_target != null and is_instance_valid(shake_target):
		for k in range(4):
			var ox := 0.09 if (k % 2 == 0) else -0.09
			tw.tween_property(shake_target, "position:x", ox, 0.05)
		tw.tween_property(shake_target, "position:x", 0.0, 0.04)
		tw.tween_property(shake_target, "scale", Vector3(1.18, 0.06, 1.18), 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	else:
		tw.tween_interval(0.38)
	await tw.finished
	if is_instance_valid(en_node):
		en_node.visible = false
	_dissolve_pending_count = maxi(0, _dissolve_pending_count - 1)


func _spawn_voxel_shatter_burst(world_pos: Vector3, col: Color) -> void:
	if _cached_shatter_cube_mesh == null:
		_cached_shatter_cube_mesh = BoxMesh.new()
		_cached_shatter_cube_mesh.size = Vector3(VOXEL_SIZE_M * 1.4, VOXEL_SIZE_M * 1.4, VOXEL_SIZE_M * 1.4)
	var burst := CPUParticles3D.new()
	burst.name = "VoxelShatterBurst"
	burst.amount = 24
	burst.lifetime = 0.65
	burst.one_shot = true
	burst.explosiveness = 0.90
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	burst.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	burst.emission_box_extents = Vector3(0.38, 0.48, 0.38)
	burst.direction = Vector3(0.0, 1.0, 0.0)
	burst.spread = 72.0
	burst.gravity = Vector3(0.0, -5.2, 0.0)
	burst.initial_velocity_min = 1.8
	burst.initial_velocity_max = 4.2
	burst.angular_velocity_min = -180.0
	burst.angular_velocity_max = 180.0
	burst.scale_amount_min = 0.6
	burst.scale_amount_max = 1.4
	burst.mesh = _cached_shatter_cube_mesh

	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = col.lerp(Color("#FFD166"), 0.45)
	burst.material_override = smat

	var parent_n := _vfx_root if _vfx_root != null else self
	parent_n.add_child(burst)
	burst.global_position = world_pos
	burst.emitting = true
	var btw := burst.create_tween()
	btw.set_ignore_time_scale(true)
	btw.tween_interval(0.95)
	btw.tween_callback(burst.queue_free)


func _pulse_voxel_hit_flash(model: Variant) -> void:
	var model_node := model as Node
	if model_node == null or not is_instance_valid(model_node):
		return
	var mats: Array[BaseMaterial3D] = []
	var stack: Array[Node] = [model_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D and cur.name != "ContactShadowDisc":
			var mi := cur as MeshInstance3D
			for s_idx in range(mi.get_surface_override_material_count()):
				var mat := mi.get_surface_override_material(s_idx)
				if mat is BaseMaterial3D:
					mats.append(mat as BaseMaterial3D)
		for ch in cur.get_children():
			stack.append(ch)
	if mats.is_empty():
		return
	var tw := create_tween()
	tw.tween_method(func(v: float):
		for bm in mats:
			if is_instance_valid(bm):
				if v > 0.02:
					bm.emission_enabled = true
					bm.emission = Color("#FFE6A8")
					bm.emission_energy_multiplier = v * 0.72
				else:
					bm.emission_enabled = false
					bm.emission_energy_multiplier = 0.0
	, 1.0, 0.0, 0.24)


func _perform_hero_normal_attack(attacker: Dictionary, defender: Dictionary) -> void:
	var uid := str(attacker.get("uid", ""))
	var att_node := attacker["node"] as Node3D
	var def_node := defender["node"] as Node3D
	var home_pos := attacker["home_pos"] as Vector3
	var home_yaw := float(attacker.get("home_yaw", 90.0))

	if _cam_director != null:
		_cam_director.focus_normal_attack(att_node.global_position, def_node.global_position)

	if uid == "lina":
		_face_node_toward(att_node, def_node.global_position)
		_play_unit_anim(attacker, "cast", 0.08, true)
		if _vfx_mgr != null:
			_vfx_mgr.spawn_magic_circle(att_node.global_position, "light", 0.96, 0.90)
		_play_sfx("cast_charge")
		await get_tree().create_timer(0.32).timeout
		_play_sfx("swing_staff")
		await get_tree().create_timer(0.08).timeout
		var fwd := def_node.global_position - att_node.global_position
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3(-1, 0, 0)
		var start_pos := att_node.global_position + fwd * 0.45 + Vector3(0.0, 1.15, 0.0)
		var hit_pos := def_node.global_position + Vector3(0.0, 0.78, 0.0)
		await _launch_magic_projectile(start_pos, hit_pos, Color("#F5C760"), Color("#FFFCE6"), 0.25)
		var raw_dmg := _calc_strike_damage(attacker, defender, 1.0)
		_play_sfx("hit_enemy")
		_apply_hit_impact(defender, raw_dmg, hit_pos, Color("#FFE28A"), false, 0.055, true)
		await get_tree().create_timer(0.32).timeout
		if int(defender["hp"]) > 0:
			_play_unit_anim(defender, "idle", 0.14)
		att_node.rotation_degrees.y = home_yaw
		_play_unit_anim(attacker, "idle", 0.12)
		if _cam_director != null:
			_cam_director.return_home(0.30)
		return

	var dir_to_def := def_node.global_position - home_pos
	dir_to_def.y = 0.0
	var dist := dir_to_def.length()
	var fwd := dir_to_def.normalized() if dist > 0.001 else Vector3(-1, 0, 0)
	var stop_pos := home_pos + fwd * maxf(dist - 1.45, 0.5)
	stop_pos.y = get_stage_height(stop_pos.x, stop_pos.z)

	_face_node_toward(att_node, def_node.global_position)
	_play_unit_anim(attacker, "run", 0.08)
	var dash_tw := create_tween()
	dash_tw.tween_property(att_node, "global_position", stop_pos, 0.24)
	await dash_tw.finished

	var raw_dmg := _calc_strike_damage(attacker, defender, 1.0)
	var hit_pos := def_node.global_position + Vector3(0.0, 0.85, 0.0)

	if uid == "aren":
		_play_unit_anim(attacker, "attack", 0.06, true)
		await get_tree().create_timer(0.24).timeout
		var dmg1 := int(floor(float(raw_dmg) * 0.48))
		var dmg2 := raw_dmg - dmg1
		_play_sfx("swing_sword_1")
		_play_sfx("hit_slash")
		if _vfx_mgr != null:
			_vfx_mgr.spawn_slash_trail(att_node.global_position + Vector3(0.0, 0.90, 0.0), fwd, Color("#7AE5C2"), -28.0, 1.32, 0.22)
		_apply_hit_impact(defender, dmg1, hit_pos, Color("#FFE28A"), false, 0.0, false, 0, 0.0)
		_play_unit_anim(defender, "hit", 0.06, true)
		await get_tree().create_timer(0.26).timeout
		_play_sfx("swing_sword_2")
		_play_sfx("hit_enemy")
		if _vfx_mgr != null:
			_vfx_mgr.spawn_slash_trail(att_node.global_position + Vector3(0.0, 0.88, 0.0), fwd, Color("#FFD166"), 18.0, 1.44, 0.24)
		_apply_hit_impact(defender, dmg2, hit_pos, Color("#FFD166"), true, 0.060, true, 1, 0.05)
		await get_tree().create_timer(0.36).timeout
	elif uid == "baron":
		_play_unit_anim(attacker, "attack", 0.06, true)
		await get_tree().create_timer(0.26).timeout
		_play_sfx("swing_heavy")
		await get_tree().create_timer(0.14).timeout
		_play_sfx("hit_heavy")
		if _vfx_mgr != null:
			_vfx_mgr.spawn_slash_trail(att_node.global_position + Vector3(0.0, 0.98, 0.0), fwd, Color("#FFB347"), -72.0, 1.50, 0.26)
		if _cam_director != null:
			_cam_director.trigger_shake(0.10, 0.20)
		_apply_hit_impact(defender, raw_dmg, hit_pos, Color("#FF9E2C"), true, 0.070, true)
		await get_tree().create_timer(0.40).timeout
	else:
		_play_unit_anim(attacker, "attack", 0.06, true)
		await get_tree().create_timer(0.30).timeout
		_play_sfx("hit_enemy")
		_apply_hit_impact(defender, raw_dmg, hit_pos, Color("#FFD166"), false, 0.055, true)
		await get_tree().create_timer(0.32).timeout

	if int(defender["hp"]) > 0:
		_play_unit_anim(defender, "idle", 0.14)

	_play_unit_anim(attacker, "walk", 0.08)
	var back_tw := create_tween()
	back_tw.tween_property(att_node, "global_position", home_pos, 0.24)
	await back_tw.finished
	att_node.rotation_degrees.y = home_yaw
	_play_unit_anim(attacker, "idle", 0.14)
	if _cam_director != null:
		_cam_director.return_home(0.30)


func _perform_hero_offensive_skill(attacker: Dictionary, defender: Dictionary) -> void:
	var uid := str(attacker.get("uid", ""))
	var att_node := attacker["node"] as Node3D
	var def_node := defender["node"] as Node3D
	var home_pos := attacker["home_pos"] as Vector3
	var home_yaw := float(attacker.get("home_yaw", 90.0))
	var elem := "wind" if uid == "aren" else "fire"
	var mult := 1.85 if uid == "aren" else 1.60

	if _cam_director != null:
		_cam_director.focus_skill(uid, home_pos, def_node.global_position)
	if _vfx_mgr != null:
		_vfx_mgr.spawn_magic_circle(att_node.global_position, elem, 1.25, 1.22)
	_play_sfx("cast_charge")
	await get_tree().create_timer(0.18).timeout

	var dir_to_def := def_node.global_position - home_pos
	dir_to_def.y = 0.0
	var dist := dir_to_def.length()
	var fwd := dir_to_def.normalized() if dist > 0.001 else Vector3(-1, 0, 0)
	var stop_pos := home_pos + fwd * maxf(dist - 1.45, 0.5)
	stop_pos.y = get_stage_height(stop_pos.x, stop_pos.z)

	_face_node_toward(att_node, def_node.global_position)
	_play_unit_anim(attacker, "run", 0.08)
	var dash_tw := create_tween()
	dash_tw.tween_property(att_node, "global_position", stop_pos, 0.22)
	await dash_tw.finished

	var raw_dmg := _calc_strike_damage(attacker, defender, mult)
	var hit_pos := def_node.global_position + Vector3(0.0, 0.85, 0.0)

	if uid == "aren":
		_play_unit_anim(attacker, "attack", 0.06, true)
		var d1 := raw_dmg / 3
		var d2 := raw_dmg / 3
		var d3 := raw_dmg - d1 - d2

		await get_tree().create_timer(0.22).timeout
		_play_sfx("swing_sword_1")
		if _vfx_mgr != null:
			_vfx_mgr.spawn_slash_trail(att_node.global_position + Vector3(0.0, 0.90, 0.0), fwd, Color("#47B89A"), -26.0, 1.38, 0.22)
		_apply_hit_impact(defender, d1, hit_pos, Color("#8CE9B8"), false, 0.0, false, 0, 0.0)
		_play_unit_anim(defender, "hit", 0.06, true)

		await get_tree().create_timer(0.24).timeout
		_play_sfx("swing_sword_2")
		_play_sfx("hit_slash")
		if _vfx_mgr != null:
			_vfx_mgr.spawn_slash_trail(att_node.global_position + Vector3(0.0, 0.94, 0.0), fwd, Color("#A8F5D4"), 24.0, 1.45, 0.22)
		_apply_hit_impact(defender, d2, hit_pos, Color("#F5E28C"), false, 0.0, false, 1, 0.05)

		await get_tree().create_timer(0.32).timeout
		_play_sfx("magic_wind")
		if _vfx_mgr != null:
			_vfx_mgr.spawn_slash_trail(att_node.global_position + Vector3(0.0, 0.88, 0.0), fwd, Color("#47B89A"), -8.0, 1.58, 0.26)
			_vfx_mgr.spawn_elemental_hit("wind", def_node.global_position)
		if _cam_director != null:
			_cam_director.trigger_shake(0.11, 0.22)
		_apply_hit_impact(defender, d3, hit_pos, Color("#47B89A"), true, 0.070, true, 2, 0.10)
		await get_tree().create_timer(0.36).timeout
	else:
		_play_unit_anim(attacker, "attack", 0.06, true)
		await get_tree().create_timer(0.30).timeout
		_play_sfx("swing_heavy")
		await get_tree().create_timer(0.20).timeout
		_play_sfx("magic_fire")
		_play_sfx("hit_heavy")
		if _vfx_mgr != null:
			_vfx_mgr.spawn_slash_trail(att_node.global_position + Vector3(0.0, 0.95, 0.0), fwd, Color("#E84E27"), -80.0, 1.56, 0.28)
			_vfx_mgr.spawn_elemental_hit("fire", def_node.global_position)
		if _cam_director != null:
			_cam_director.trigger_shake(0.15, 0.28)
		_apply_hit_impact(defender, raw_dmg, hit_pos, Color("#FFC44D"), true, 0.075, true)
		await get_tree().create_timer(0.26).timeout
		_play_sfx("defend_guard")
		_spawn_floating_text(att_node.global_position, "铁卫防御", Color("#F5C760"), 30, false, "mp")
		await get_tree().create_timer(0.32).timeout

	if int(defender["hp"]) > 0:
		_play_unit_anim(defender, "idle", 0.14)

	_play_unit_anim(attacker, "walk", 0.08)
	var back_tw := create_tween()
	back_tw.tween_property(att_node, "global_position", home_pos, 0.24)
	await back_tw.finished
	att_node.rotation_degrees.y = home_yaw
	_play_unit_anim(attacker, "idle", 0.14)
	if _cam_director != null:
		_cam_director.return_home(0.32)


func _perform_lina_heal_skill(caster: Dictionary) -> void:
	var caster_node := caster["node"] as Node3D
	if _cam_director != null:
		_cam_director.focus_skill("lina", caster_node.global_position, caster_node.global_position)
	if _vfx_mgr != null:
		_vfx_mgr.spawn_magic_circle(caster_node.global_position, "light", 1.38, 1.28)
	_play_sfx("cast_charge")
	_play_unit_anim(caster, "cast", 0.08, true)

	await get_tree().create_timer(0.62).timeout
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
			a["hp"] = mini(int(a["max_hp"]), int(a["hp"]) + heal_amt)
			var apos := (a["node"] as Node3D).global_position
			if _vfx_mgr != null:
				_vfx_mgr.spawn_heal_motes(apos)
			_spawn_floating_text(apos, "+%d" % heal_amt, Color("#38B04A"), 40, false, "heal", float(heal_idx) * 0.09, heal_idx)
			heal_idx += 1

	await get_tree().create_timer(0.56).timeout
	_play_unit_anim(caster, "idle", 0.15)
	if _cam_director != null:
		_cam_director.return_home(0.32)


func _perform_mage_ranged_spell(enemy: Dictionary, defender: Dictionary, elem_tag: String) -> void:
	var att_node := enemy["node"] as Node3D
	var def_node := defender["node"] as Node3D
	var home_yaw := float(enemy.get("home_yaw", -90.0))

	_face_node_toward(att_node, def_node.global_position)
	_play_unit_anim(enemy, "cast", 0.08, true)
	if _vfx_mgr != null:
		_vfx_mgr.spawn_magic_circle(att_node.global_position, "dark", 1.12, 1.15)
	_play_sfx("cast_charge")

	await get_tree().create_timer(0.36).timeout
	var fwd := def_node.global_position - att_node.global_position
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3(1, 0, 0)
	var start_pos := att_node.global_position + fwd * 0.45 + Vector3(0.0, 1.15, 0.0)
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
		_play_unit_anim(defender, "idle", 0.14)
	att_node.rotation_degrees.y = home_yaw
	_play_unit_anim(enemy, "idle", 0.12)


func _perform_enemy_melee_strike(enemy: Dictionary, defender: Dictionary) -> void:
	var att_node := enemy["node"] as Node3D
	var def_node := defender["node"] as Node3D
	var home_pos := enemy["home_pos"] as Vector3
	var home_yaw := float(enemy.get("home_yaw", -90.0))
	var uid := str(enemy.get("uid", ""))

	var dir_to_def := def_node.global_position - home_pos
	dir_to_def.y = 0.0
	var dist := dir_to_def.length()
	var fwd := dir_to_def.normalized() if dist > 0.001 else Vector3(1, 0, 0)
	var stop_pos := home_pos + fwd * maxf(dist - 1.45, 0.5)
	stop_pos.y = get_stage_height(stop_pos.x, stop_pos.z)

	_face_node_toward(att_node, def_node.global_position)
	_play_unit_anim(enemy, "run", 0.08)
	var dash_tw := create_tween()
	dash_tw.tween_property(att_node, "global_position", stop_pos, 0.22)
	await dash_tw.finished

	_play_unit_anim(enemy, "attack", 0.08, true)
	await get_tree().create_timer(0.28).timeout

	var raw_dmg := _calc_strike_damage(enemy, defender, 1.0)
	var hit_pos := def_node.global_position + Vector3(0.0, 0.85, 0.0)
	var is_defending := bool(defender.get("defending", false))
	var spark_col := Color("#56E390") if ("slime" in uid) else Color("#D93848")

	if "slime" in uid:
		_play_sfx("monster_slime_atk")
	else:
		_play_sfx("swing_sword_1")
		if _vfx_mgr != null:
			_vfx_mgr.spawn_slash_trail(att_node.global_position + Vector3(0.0, 0.90, 0.0), fwd, Color("#D93848"), -28.0, 1.24, 0.22)
	_play_sfx("block_clink" if is_defending else "hit_enemy")
	_apply_hit_impact(defender, raw_dmg, hit_pos, spark_col, false, 0.055 if not ("slime" in uid) else 0.048, true)

	await get_tree().create_timer(0.32).timeout
	if int(defender["hp"]) > 0:
		_play_unit_anim(defender, "idle", 0.14)

	_play_unit_anim(enemy, "walk", 0.10)
	var back_tw := create_tween()
	back_tw.tween_property(att_node, "global_position", home_pos, 0.22)
	await back_tw.finished
	att_node.rotation_degrees.y = home_yaw
	_play_unit_anim(enemy, "idle", 0.12)


func _launch_magic_projectile(from_pos: Vector3, to_pos: Vector3, main_col: Color, accent_col: Color, duration_sec: float = 0.26) -> void:
	var holder_parent: Node3D = _vfx_mgr if _vfx_mgr != null else _vfx_root
	var proj := Node3D.new()
	proj.name = "MagicProjectileVfx"
	holder_parent.add_child(proj)
	proj.global_position = from_pos

	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = Color(accent_col.r * 2.5, accent_col.g * 2.5, accent_col.b * 2.5, 1.0)
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var core_mi := MeshInstance3D.new()
	core_mi.mesh = _cached_proj_core_mesh
	core_mi.material_override = core_mat
	core_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	proj.add_child(core_mi)

	var halo_mat := StandardMaterial3D.new()
	halo_mat.albedo_color = Color(main_col.r * 1.85, main_col.g * 1.85, main_col.b * 1.85, 0.58)
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var halo_mi := MeshInstance3D.new()
	halo_mi.mesh = _cached_proj_halo_mesh
	halo_mi.material_override = halo_mat
	halo_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	proj.add_child(halo_mi)

	var mid := from_pos.lerp(to_pos, 0.5) + Vector3(0.0, 0.36, 0.0)
	var tw := proj.create_tween()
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
		proj.queue_free()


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
			if not display_text.begins_with("暴击"):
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
	var vp_size := _get_viewport_size_safe()
	var raw_screen := battle_cam.unproject_position(world_pos + Vector3(0.0, 1.45, 0.0))

	var fan_presets: Array[Vector2] = [
		Vector2(-58.0, 10.0),
		Vector2(62.0, -34.0),
		Vector2(-12.0, -76.0),
		Vector2(86.0, -72.0),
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
			var prev_pt := rec.get("center", Vector2(-9999.0, -9999.0)) as Vector2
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
		var ref := a["party_ref"] as Dictionary
		ref["hp"] = int(a["hp"])
		ref["mp"] = int(a["mp"])


func _has_living_enemy() -> bool:
	for e in enemies:
		if int(e.get("hp", 0)) > 0:
			return true
	return false


func _check_battle_end() -> bool:
	if not _has_living_enemy():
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

	var wait_elapsed := 0.0
	while _dissolve_pending_count > 0 and wait_elapsed < 1.35 and is_inside_tree():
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

	var allies_center := Vector3.ZERO
	var ally_cnt := 0
	for a in allies:
		var a_node := a.get("node") as Node3D
		if a_node != null and is_instance_valid(a_node) and int(a.get("hp", 0)) > 0:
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
		var a_node := a.get("node") as Node3D
		if a_node != null and is_instance_valid(a_node):
			_face_node_toward(a_node, victory_cam_pos)
		_play_unit_anim(a, "victory", 0.14, true)

	await get_tree().create_timer(1.45).timeout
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
			_result_body.text = "击退北门草原逆流魔物，小队整装准备返回晨风镇！"
			_result_confirm_btn.text = "查看战后剧情并返回 [Enter]"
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
	var is_cancel := (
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
	if is_victory and enc_id == "p0_s03_grassland" and not _p0_s03_post_started and _story_dialogue_runner != null:
		_p0_s03_post_started = true
		if _result_dimmer != null:
			_result_dimmer.visible = false
		if _result_panel != null:
			_result_panel.visible = false
		_set_combat_hud_panels_visible(false)
		_story_dialogue_runner.call("start_scene", "P0_S03", "P0_S03_019")
		return

	_transition_back_to_voxel_town()


func _transition_back_to_voxel_town() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		if am.has_method("play_bgm"):
			am.call("play_bgm", "town", 0.90, true)
		if am.has_method("set_ambient_mode"):
			am.call("set_ambient_mode", "town", 0.90)
	GameState.town_spawn_mode = "north_return"
	GameState.restore_party_for_retry()
	GameState.transition_to_scene(VOXEL_TOWN_SCENE_PATH)


func _on_retry_battle() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		if am.has_method("play_bgm"):
			am.call("play_bgm", "battle_normal", 0.55, false)
		if am.has_method("set_ambient_mode"):
			am.call("set_ambient_mode", "field", 0.55)
	GameState.restore_party_for_retry()
	GameState.limit_gauge = 0.0
	GameState.transition_to_scene(VOXEL_BATTLE_SCENE_PATH)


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
		GameState.prologue_stage = "slice_free_roam"
		GameState.active_encounter_id = "legacy_slice"
		_transition_back_to_voxel_town()


## Public QA & Verification Hooks
func get_dialogue_runner() -> CanvasLayer:
	return _story_dialogue_runner


func get_event_cg_overlay() -> CanvasLayer:
	return _story_cg_overlay


func get_windmill_blades_node() -> Node3D:
	return _windmill_blades_node


func open_skill_submenu_for_test() -> void:
	if awaiting_player_input and not action_busy:
		_open_skill_submenu()


func open_item_submenu_for_test() -> void:
	if awaiting_player_input and not action_busy:
		_open_item_submenu()


func enter_target_select_for_test(scope: TargetScope = TargetScope.ENEMY_SINGLE) -> void:
	if awaiting_player_input and not action_busy:
		_enter_target_select(scope, "attack" if scope == TargetScope.ENEMY_SINGLE else "item", "herb", MenuState.MAIN_CMD)


func select_target_for_test(target_idx: int, scope: TargetScope = TargetScope.ENEMY_SINGLE) -> void:
	if not awaiting_player_input or action_busy:
		return
	if scope == TargetScope.ENEMY_SINGLE:
		selected_enemy_idx = clampi(target_idx, 0, maxi(0, enemies.size() - 1))
	else:
		selected_ally_idx = clampi(target_idx, 0, maxi(0, allies.size() - 1))
	_enter_target_select(scope, "attack" if scope == TargetScope.ENEMY_SINGLE else "item", "herb", MenuState.MAIN_CMD)


func trigger_unit_hit_for_test(side: String = "ally", unit_uid: String = "aren", damage: int = 24) -> void:
	var pool := allies if side == "ally" else enemies
	for u in pool:
		if str(u.get("uid", "")) == unit_uid:
			var unode := u.get("node") as Node3D
			var hit_p := (unode.global_position + Vector3(0.0, 0.85, 0.0)) if unode != null else Vector3.ZERO
			_apply_hit_impact(u, maxi(1, damage), hit_p, Color("#FFD166"), false, 0.05, true)
			_sync_party_to_gamestate()
			_update_all_ui()
			return


func trigger_victory_for_test() -> void:
	for en in enemies:
		en["hp"] = 0
		var enode := en.get("node") as Node3D
		if enode != null and is_instance_valid(enode):
			enode.visible = false
	_update_all_ui()
	_check_battle_end()


func trigger_defeat_for_test() -> void:
	for a in allies:
		a["hp"] = 0
		_play_unit_anim(a, "hit", 0.1, true)
	_sync_party_to_gamestate()
	_update_all_ui()
	_show_settlement(false)


func trigger_all_vfx_stress_burst() -> void:
	if _vfx_mgr == null:
		return
	var elems: Array[String] = ["wind", "fire", "ice", "lightning", "light"]
	for i in range(elems.size()):
		var en_dict: Dictionary = enemies[i % enemies.size()] if not enemies.is_empty() else {}
		var e_node := en_dict.get("node") as Node3D
		var base_pos := e_node.global_position if (e_node != null and is_instance_valid(e_node)) else Vector3(-3.0, 0.0, 0.0)
		var pos := base_pos + Vector3(float(i - 2) * 0.45, 0.0, float((i % 2) * 2 - 1) * 0.35)
		_vfx_mgr.spawn_elemental_hit(elems[i], pos + Vector3(0.0, 0.85, 0.0))
		_vfx_mgr.spawn_magic_circle(pos, elems[i], 0.95, 1.05)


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

	var combatants: Array[Dictionary] = []
	var overlaps: Array[Dictionary] = []
	var all_units: Array[Dictionary] = []
	all_units.append_array(allies)
	all_units.append_array(enemies)
	for u in all_units:
		var unode := u.get("node") as Node3D
		if unode == null or not is_instance_valid(unode) or not unode.visible or battle_cam == null:
			continue
		var wp := unode.global_position
		var top_y := float(u.get("visual_top_y", 1.55))
		var p_feet := battle_cam.unproject_position(wp)
		var p_head := battle_cam.unproject_position(wp + Vector3(0.0, top_y, 0.0))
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
		for hr in visible_rects:
			var r_hud := hr["rect"] as Rect2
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
