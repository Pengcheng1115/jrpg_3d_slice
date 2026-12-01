extends Node3D
class_name MorningwindPlazaVoxelController

## Round 17 Lakeside Mondstadt Peninsula + South Causeway Bridge + 5 Open Workshops + 6 Differentiated Cutaway Interiors + 30 Outdoor NPCs Controller.
## Anti-motion-sickness fixed-pitch 3/4 top-down orbital camera (-38 deg pitch, 36 deg FOV; [Q/E] +/-45 deg yaw steps, [R/C] reset, [Wheel] zoom, [V] 235m overview),
## Aren locomotion (idle, walk, run, jump, glide + Windbell Glider + Stamina HUD; wall grabbing removed),
## P0_S01/P0_S02 story flow preservation, [F] unified interaction, [Tab] lakeside minimap, [F9] sunny/ash-snow toggle & state preservation.

const VoxelEnvironmentRigScript := preload("res://scripts/voxel_r11/voxel_environment_rig.gd")
const VoxelTownBuilderScript := preload("res://scripts/voxel_r11/voxel_town_builder.gd")
const VoxelInteriorBuilderScript := preload("res://scripts/voxel_r11/voxel_interior_builder.gd")
const TownMinimapOverlayScript := preload("res://scripts/voxel_r11/town_minimap_overlay.gd")
const TownShopUIScript := preload("res://scripts/voxel_r11/town_shop_ui.gd")
const VoxelProceduralRigScript := preload("res://scripts/voxel_r11/voxel_procedural_rig.gd")
const FF9SpeechBubbleScript := preload("res://scripts/ui/ff9_speech_bubble.gd")
const TitleOverlayScript := preload("res://scripts/ui/title_overlay.gd")

const THEME_PATH := "res://assets/ui_round5/windbell_parchment_theme.tres"
const AUDIO_SETTINGS_OVERLAY_PATH := "res://scripts/ui/audio_settings_overlay.gd"
const EVENT_CG_OVERLAY_PATH := "res://scripts/ui/event_cg_overlay.gd"
const DIALOGUE_RUNNER_PATH := "res://scripts/dialogue/dialogue_runner.gd"
const BATTLE_VOXEL_SCENE_PATH := "res://scenes/voxel_r11/battle_scene_voxel.tscn"

const AREN_RIGGED_PATH := "res://assets/voxel_r11/chars/voxel_aren_rigged.glb"
const GLIDER_GLB_PATH := "res://assets/voxel_r11/props/voxel_windbell_glider.glb"
const GLIDER_ATTACH_POS := Vector3(0.0, 1.2539, 0.3065)
const NPC_MORRIS_PATH := "res://assets/voxel_r11/chars/voxel_morris.glb"
const NPC_MIA_PATH := "res://assets/voxel_r11/chars/voxel_mia.glb"
const NPC_BARON_PATH := "res://assets/voxel_r11/chars/voxel_baron.glb"
const NPC_LINA_PATH := "res://assets/voxel_r11/chars/voxel_lina.glb"

const LAYER_WORLD := 1
const LAYER_ACTORS := 2

# Anti-Motion-Sickness Fixed-Pitch 3/4 Top-Down Camera Constants ([Q/E] +/-45 deg / [Wheel] zoom / [R/C] reset / [V] overview)
const CAM_FIXED_PITCH_DEG := -38.0
const CAM_FIXED_FOV := 36.0
const CAM_YAW_DEFAULT_DEG := 0.0
const CAM_STEP_YAW_DEG := 45.0
const OUTDOOR_CAM_DIST_DEFAULT := 17.5
const OUTDOOR_CAM_MIN_DIST := 13.0
const OUTDOOR_CAM_MAX_DIST := 24.0
const INTERIOR_CAM_DIST_DEFAULT := 16.5
const INTERIOR_CAM_MIN_DIST := 12.5
const INTERIOR_CAM_MAX_DIST := 19.5
const CAM_FOV := CAM_FIXED_FOV
const CAM_PITCH_DEG := CAM_FIXED_PITCH_DEG
const CAM_YAW_DEG := CAM_YAW_DEFAULT_DEG
const CAM_DISTANCE := OUTDOOR_CAM_DIST_DEFAULT
const CAM_MIN_DIST := OUTDOOR_CAM_MIN_DIST
const CAM_MAX_DIST := OUTDOOR_CAM_MAX_DIST
const CAM_FOCUS_OFFSET := Vector3(0.0, 1.48, 0.0)
const CAM_DAMP_SPEED := 11.0

# [V] Full 5-Zone Square World (X, Z in [-128, +128]) Aerial Overview Camera Constants
const OVERVIEW_FOV := 46.0
const OVERVIEW_PITCH_DEG := -48.0
const OVERVIEW_YAW_DEG := -6.0
const OVERVIEW_DISTANCE := 285.0
const OVERVIEW_FOCUS := Vector3(0.0, 5.0, 0.0)

# Interior Stage, Cutaway Walls, Layer Slicing & Wind-Lift Constants
const INTERIOR_STAGE_ORIGIN := Vector3(0.0, -80.0, 0.0)
const INTERIOR_CAM_FOV := CAM_FIXED_FOV
const INTERIOR_CAM_PITCH_DEG := CAM_FIXED_PITCH_DEG
const INTERIOR_CAM_YAW_DEG := CAM_YAW_DEFAULT_DEG
const INTERIOR_CAM_DISTANCE_DEFAULT := INTERIOR_CAM_DIST_DEFAULT
const INTERIOR_FADE_HALF_SEC := 0.08
const INTERIOR_FADE_COLOR := Color("#9C9183")
const CUTAWAY_HIDE_DOT_THRESHOLD := 0.25
const LIFT_ANIM_DURATION_SEC := 0.85
const LIFT_DEFAULT_RADIUS_M := 2.15
const OCCLUDER_FADE_TRANSPARENCY := 0.88
const FLOOR_SLICE_HYSTERESIS_M := 0.40

# Movement, Jump, Glide, Stamina & Interaction Constants
const WALK_SPEED := 4.4
const RUN_SPEED := 8.4
const TURN_SPEED := 14.0
const GRAVITY := 22.0
const JUMP_VELOCITY := 7.35
const GLIDE_GRAVITY := 7.5
const GLIDE_MAX_FALL_SPEED := -1.45
const GLIDE_SPEED := 7.8
const GLIDE_IDLE_SPEED := 4.2
const GLIDE_DEPLOY_MIN_AIR_SEC := 0.16
const GLIDE_DEPLOY_MIN_CLEARANCE := 0.45
const STAMINA_MAX := 100.0
const STAMINA_DRAIN_GLIDE := 5.5
const STAMINA_REGEN_GROUND := 28.0
const INTERACT_RANGE_M := 2.85
const LIVING_NPC_INTERACT_RANGE_M := 2.45
const DOOR_INTERACT_RANGE_M := 2.05
const WORKSHOP_INTERACT_RANGE_M := 2.60
const CHEST_INTERACT_RANGE_M := 2.25
const LEVER_INTERACT_RANGE_M := 2.15
const SERVICE_INTERACT_RANGE_M := 2.35
const SEAT_INTERACT_RANGE_M := 2.10
const EXIT_INTERACT_RANGE_M := 1.45
const INSPECT_INTERACT_RANGE_M := 1.85
const DIALOGUE_MIN_DIST_M := 1.35
const DIALOGUE_SAFE_DIST_M := 1.48

const SPAWN_SOUTH_POS := Vector3(0.0, 0.0, 47.0)
const SPAWN_SOUTH_YAW := PI # Facing North (-Z) into town

const DEFAULT_HINT_TEXT := "[WASD] 移动 [Q/E] 视角 [滚轮] 缩放 [空格] 跳/滑翔 [F] 交互 [B] 行囊 [V] 俯瞰 [N] 昼夜 [Tab] 地图"
const INTERIOR_HINT_TEXT := "[WASD] 移动 [Q/E] 视角 [滚轮] 缩放 [空格] 跳跃 [F] 交谈/商店/楼梯/出门 [B] 行囊"

# Exact legacy 8-line NPC definitions preserved verbatim (updated to Round 15 4-tier town coordinates)
const NPC_DEFS := [
	{
		"id": "morris",
		"name": "镇长莫里斯",
		"title": "晨风镇镇长",
		"model_path": NPC_MORRIS_PATH,
		"pos": Vector3(3.0, 2.40, 3.6),
		"yaw_rad": -0.35,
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
		"model_path": NPC_MIA_PATH,
		"pos": Vector3(21.8, 0.0, 26.0),
		"yaw_rad": -1.25,
		"expressions": [1, 0, 2, 3],
		"lines": [
			"早安，艾伦！刚出炉的蜂蜜面包香气飘满整条街呢，你准备出北门巡逻吗？",
			"我往你的行囊里放好了 4 份治疗草药和 3 瓶魔力以太，战斗中按【道具】就能立刻使用哦。",
			"还有个小诀窍：战斗中全队共享一条【极限槽】，攻击和受伤都会攒满它，100% 时能发动金色合击必杀！",
			"巴隆会用重盾守住前排，莉娜的星辉愈疗能同时治疗全队，快去北门外和他们汇合吧！"
		],
	},
]

# Public references read by FF9SpeechBubble & QA scripts
var player: CharacterBody3D = null
var follow_cam: Camera3D = null
var input_locked: bool = false
var demo_move_dir: Vector2 = Vector2.ZERO
var demo_sprint: bool = false

var _env_rig: VoxelEnvironmentRigScript = null
var _town_root: Node3D = null
var _town_builder: VoxelTownBuilderScript = null
var _interior_stage_root: Node3D = null
var _interior_builder: VoxelInteriorBuilderScript = null

enum MoveState { GROUND, JUMP, GLIDE }

var _player_visual: Node3D = null
var _glider_node: Node3D = null
var _player_anim: AnimationPlayer = null
var _player_anim_clips: Dictionary = {}
var _current_anim_name: String = "idle"
var _player_rig: VoxelProceduralRig = null
var _npc_rigs: Array[Dictionary] = []
var _prev_phys_pos: Vector3 = Vector3.ZERO
var _curr_phys_pos: Vector3 = Vector3.ZERO
var _phys_pos_initialized: bool = false

var _move_state: int = MoveState.GROUND
var _air_time: float = 0.0
var _stamina: float = STAMINA_MAX
var _stamina_full_timer: float = 2.0

var _lift_anim_active: bool = false
var _lift_elapsed: float = 0.0
var _lift_duration: float = LIFT_ANIM_DURATION_SEC
var _lift_start_pos: Vector3 = Vector3.ZERO
var _lift_target_pos: Vector3 = Vector3.ZERO
var _lift_platform_node: Node3D = null
var _lift_platform_start_y: float = 0.0
var _lift_platform_target_y: float = 0.0
var _lift_active_id: String = ""
var _lift_active_stop_idx: int = 0
var _lift_dirs: Dictionary = {}
var _lift_aura_node: Node3D = null

var _scripted_step_active: bool = false
var _scripted_step_target: Vector3 = Vector3.ZERO
var _scripted_face_target: Vector3 = Vector3.ZERO
var _scripted_step_timer: float = 0.0
var _scripted_step_max_t: float = 0.24

var _footstep_timer: float = 0.0
var _footstep_toggle: bool = false
var _was_moving: bool = false

var _npcs_root: Node3D = null
var _npc_records: Array[Dictionary] = []
var _outdoor_npc_records: Array[Dictionary] = []
var _active_interior_npcs: Array[Dictionary] = []
var _patrol_clock: float = 0.0
var _baron_node: Node3D = null
var _lina_node: Node3D = null
var _story_actor_map: Dictionary = {}

# Fixed-pitch orbital camera ([Q/E] +/-45 deg / [Wheel] zoom / [R/C] reset / [V] overview)
var _cam_preset: String = "topdown_38"
var _free_yaw_deg: float = CAM_YAW_DEFAULT_DEG
var _free_pitch_deg: float = CAM_FIXED_PITCH_DEG
var _free_dist: float = OUTDOOR_CAM_DIST_DEFAULT
var _free_fov: float = CAM_FIXED_FOV
var _cam_focus_cur: Vector3 = Vector3.ZERO
var _cam_dist_cur: float = OUTDOOR_CAM_DIST_DEFAULT
var _cam_pitch_cur: float = CAM_FIXED_PITCH_DEG
var _cam_yaw_cur: float = CAM_YAW_DEFAULT_DEG
var _cam_fov_cur: float = CAM_FIXED_FOV
var _cam_initialized: bool = false
var _overview_mode: bool = false
var _qa_camera_preset: String = "follow"

# Dialogue & UI runtime state
var _hud_layer: CanvasLayer = null
var _hud_root: Control = null
var _top_panel: PanelContainer = null
var _top_vbox: VBoxContainer = null
var _zone_title_lbl: Label = null
var _status_lbl: Label = null
var _hint_lbl: Label = null
var _audio_btn: Button = null
var _prompt_panel: PanelContainer = null
var _prompt_lbl: Label = null
var _stamina_panel: PanelContainer = null
var _stamina_bar: ProgressBar = null
var _stamina_lbl: Label = null
var _minimap_overlay: TownMinimapOverlay = null
var _shop_ui: TownShopUIScript = null

var _speech_bubble: Control = null
var _title_overlay: TitleOverlay = null
var _audio_overlay: Node = null
var _event_cg_overlay: CanvasLayer = null
var _dialogue_runner: CanvasLayer = null

var _nearby_npc: Dictionary = {}
var _nearby_door: Dictionary = {}
var _nearby_workshop: Dictionary = {}
var _nearby_exit: bool = false
var _nearby_lift: Dictionary = {}
var _nearby_chest: Dictionary = {}
var _nearby_lever: Dictionary = {}
var _nearby_service: Dictionary = {}
var _nearby_seat: Dictionary = {}
var _nearby_inspect: Dictionary = {}
var _active_cutaway_walls: Array[Dictionary] = []
var _active_floor_layers: Array[Dictionary] = []
var _active_floor_idx: int = 0
var _lever_states: Dictionary = {}
var _clocktower_gear_2x: bool = false
var _interior_warmup_active: bool = false
var _interior_warmup_frames_left: int = 0

var _is_sitting: bool = false
var _active_seat: Dictionary = {}
var _sit_return_pos: Vector3 = Vector3.ZERO
var _glide_start_pos: Vector3 = Vector3.ZERO
var _glide_active_flight: bool = false
var _patrol_high_deck_awarded: bool = false

var _aren_xray_mat: ShaderMaterial = null
var _last_xray_active: float = -1.0
var _occluder_fade_entries: Array[Dictionary] = []
var _faded_occluder_nodes: Array[Node3D] = []
var _occlusion_silhouette_active: bool = false
var _minimap_npc_sync_timer: float = 0.0
var _minimap_npc_dots: Array[Dictionary] = []
var _last_minimap_ppos: Vector3 = Vector3(99999.0, 0.0, 0.0)
var _last_minimap_pyaw: float = -999.0
var _last_minimap_vis: bool = false
var _active_npc: Dictionary = {}
var _dialogue_idx: int = 0
var _dialogue_active: bool = false
var _dialogue_starting: bool = false
var _dialogue_session_id: int = 0
var _dialogue_opened_frame: int = -1
var _npc_turn_tween: Tween = null

var _title_active: bool = false
var _exit_triggered: bool = false
var _allow_legacy_battle: bool = false
var _audio_overlay_was_open: bool = false
var _story_dialogue_busy: bool = false
var _story_beat_active: String = ""
var _story_interact_cooldown: float = 0.0
var _last_zone_name: String = ""

var _in_interior: bool = false
var _interior_transitioning: bool = false
var _current_interior_door: Dictionary = {}
var _current_interior_meta: Dictionary = {}
var _saved_overview_mode: bool = false
var _saved_qa_preset: String = "follow"
var _saved_cam_preset: String = "topdown_38"
var _saved_free_yaw_deg: float = CAM_YAW_DEFAULT_DEG
var _saved_free_dist: float = OUTDOOR_CAM_DIST_DEFAULT
var _inspect_popup_layer: CanvasLayer = null
var _inspect_popup_panel: PanelContainer = null
var _inspect_title_lbl: Label = null
var _inspect_body_lbl: Label = null
var _inspect_hint_lbl: Label = null
var _inspect_popup_open: bool = false
var _inspect_popup_opened_frame: int = -1
var _transition_layer: CanvasLayer = null
var _transition_fade_rect: ColorRect = null
var _transition_tween: Tween = null

var _last_dialogue_spacing: Dictionary = {
	"npc_id": "",
	"before_m": 0.0,
	"after_m": 0.0,
	"stepped_back": false,
}


func _ready() -> void:
	# R19/R18 manages custom sub-frame interpolation in _process; disable global tree interpolation so FollowCamera/Actors never double-interpolate or hitch.
	if get_tree() != null:
		get_tree().physics_interpolation = false
	_allow_legacy_battle = _has_cmdline_flag("--allow-legacy-battle")
	_setup_environment_and_town()
	_setup_camera()
	_setup_player()
	_mount_npcs()
	_setup_hud_and_overlays()
	_init_story_prologue_systems()

	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_signal("ui_scale_changed"):
		if not gs.is_connected("ui_scale_changed", Callable(self, "_on_ui_scale_changed")):
			gs.connect("ui_scale_changed", Callable(self, "_on_ui_scale_changed"))

	_snap_camera_immediate()
	_refresh_zone_plaque(true)
	_refresh_status_text()
	_sync_minimap_state()
	_init_town_audio_and_title()


func _setup_environment_and_town() -> void:
	_env_rig = get_node_or_null("VoxelEnvironmentRig") as VoxelEnvironmentRigScript
	if _env_rig == null:
		_env_rig = VoxelEnvironmentRigScript.new()
		_env_rig.name = "VoxelEnvironmentRig"
		add_child(_env_rig)
	else:
		_env_rig.setup_environment()
	_env_rig.clear_dynamic_registrations()

	_town_root = get_node_or_null("TownRoot") as Node3D
	if _town_root == null:
		_town_root = Node3D.new()
		_town_root.name = "TownRoot"
		add_child(_town_root)
	_town_root.visible = true
	_town_root.process_mode = Node.PROCESS_MODE_INHERIT

	_town_builder = get_node_or_null("VoxelTownBuilder") as VoxelTownBuilderScript
	if _town_builder == null:
		_town_builder = _town_root.get_node_or_null("VoxelTownBuilder") as VoxelTownBuilderScript
	if _town_builder == null:
		_town_builder = VoxelTownBuilderScript.new()
		_town_builder.name = "VoxelTownBuilder"
		_town_root.add_child(_town_builder)
	elif _town_builder.get_parent() != _town_root:
		var old_parent := _town_builder.get_parent()
		if old_parent != null:
			old_parent.remove_child(_town_builder)
		_town_root.add_child(_town_builder)
	_town_builder.build_town()

	_interior_stage_root = get_node_or_null("InteriorStageRoot") as Node3D
	if _interior_stage_root == null:
		_interior_stage_root = Node3D.new()
		_interior_stage_root.name = "InteriorStageRoot"
		add_child(_interior_stage_root)
	_interior_stage_root.position = INTERIOR_STAGE_ORIGIN
	_interior_stage_root.visible = false
	_interior_stage_root.process_mode = Node.PROCESS_MODE_DISABLED

	_interior_builder = _interior_stage_root.get_node_or_null("VoxelInteriorBuilder") as VoxelInteriorBuilderScript
	if _interior_builder == null:
		_interior_builder = VoxelInteriorBuilderScript.new()
		_interior_builder.name = "VoxelInteriorBuilder"
		_interior_stage_root.add_child(_interior_builder)
	_interior_builder.set_manifest_cache(_town_builder.assets_by_id)

	if _town_builder.north_exit_area != null:
		if not _town_builder.north_exit_area.body_entered.is_connected(_on_north_exit_entered):
			_town_builder.north_exit_area.body_entered.connect(_on_north_exit_entered)

	# Wire all 6 windmills, 3 canal waterwheels, chimney smokes, fountain droplets, waterfall spray, and forge fire
	for b_node in _town_builder.windmill_blades_all:
		if b_node != null:
			_env_rig.register_windmill_blades(b_node)
	if not _town_builder.waterwheels_all.is_empty():
		for w_node in _town_builder.waterwheels_all:
			if w_node != null:
				_env_rig.register_waterwheel(w_node, _town_builder.waterwheel_axis)
	elif _town_builder.waterwheel_node != null:
		_env_rig.register_waterwheel(_town_builder.waterwheel_node, _town_builder.waterwheel_axis)

	if _town_builder.chimney_positions.is_empty():
		_env_rig.attach_chimney_smoke(_town_builder.chimney_world_pos, "BakeryChimneySmoke")
	else:
		for ch_entry in _town_builder.chimney_positions:
			_env_rig.attach_chimney_smoke(ch_entry["pos"] as Vector3, str(ch_entry.get("name", "ChimneySmoke")))

	_env_rig.attach_fountain_splash(_town_builder.fountain_world_pos, 1.18, 2.28)
	_env_rig.attach_waterfall_spray(_town_builder.waterfall_spray_pos, "WestCascadeWaterfallSpray")
	_env_rig.attach_forge_fire(_town_builder.forge_fire_world_pos, "BlacksmithForgeFire")
	if _town_builder.has_method("get_outdoor_mood_lights"):
		for mld in _town_builder.get_outdoor_mood_lights():
			var lt := mld.get("light", null) as Light3D
			if lt != null:
				_env_rig.register_outdoor_mood_light(lt, float(mld.get("day_e", 1.6)), float(mld.get("dusk_e", 2.4)), float(mld.get("night_e", 3.4)))
	if _town_builder.has_method("get_shared_lantern_glow_material"):
		_env_rig.register_lantern_glow_material(_town_builder.get_shared_lantern_glow_material())
	if _town_builder.has_method("get_shared_water_shader_materials"):
		for wm in _town_builder.get_shared_water_shader_materials():
			_env_rig.register_water_mood_material(wm)
	_env_rig.set_time_of_day("day")
	_setup_occluder_fade_cache()
	_sync_opened_chests_visuals(false)


func _setup_camera() -> void:
	follow_cam = get_node_or_null("FollowCamera") as Camera3D
	if follow_cam == null:
		var old_pivot := get_node_or_null("CameraPivot") as Node3D
		if old_pivot != null:
			var arm := old_pivot.get_node_or_null("CameraSpringArm")
			if arm != null:
				follow_cam = arm.get_node_or_null("FollowCamera") as Camera3D
	if follow_cam == null:
		follow_cam = Camera3D.new()
		follow_cam.name = "FollowCamera"

	if follow_cam.get_parent() != self:
		var old_p := follow_cam.get_parent()
		if old_p != null:
			old_p.remove_child(follow_cam)
		add_child(follow_cam)

	var stale_pivot := get_node_or_null("CameraPivot") as Node3D
	if stale_pivot != null:
		remove_child(stale_pivot)
		stale_pivot.queue_free()

	follow_cam.fov = CAM_FIXED_FOV
	follow_cam.near = 0.20
	follow_cam.far = 560.0
	follow_cam.current = true


func _setup_player() -> void:
	var actors_root := get_node_or_null("ActorsRoot") as Node3D
	if actors_root == null:
		actors_root = Node3D.new()
		actors_root.name = "ActorsRoot"
		add_child(actors_root)

	player = actors_root.get_node_or_null("Player") as CharacterBody3D
	if player == null:
		player = CharacterBody3D.new()
		player.name = "Player"
		actors_root.add_child(player)

	player.collision_layer = LAYER_ACTORS
	player.collision_mask = LAYER_WORLD | LAYER_ACTORS
	player.floor_snap_length = 0.60
	player.floor_max_angle = deg_to_rad(52.0)

	if player.get_node_or_null("CollisionShape3D") == null:
		var col := CollisionShape3D.new()
		col.name = "CollisionShape3D"
		var cap := CapsuleShape3D.new()
		cap.radius = 0.34
		cap.height = 1.60
		col.shape = cap
		col.position = Vector3(0.0, 0.80, 0.0)
		player.add_child(col)

	_player_visual = player.get_node_or_null("VisualRoot") as Node3D
	if _player_visual == null:
		_player_visual = Node3D.new()
		_player_visual.name = "VisualRoot"
		player.add_child(_player_visual)
	for ch in _player_visual.get_children():
		_player_visual.remove_child(ch)
		ch.queue_free()
	_glider_node = null
	_player_rig = null

	if ResourceLoader.exists(AREN_RIGGED_PATH):
		var packed := ResourceLoader.load(AREN_RIGGED_PATH) as PackedScene
		if packed != null:
			var inst := packed.instantiate() as Node3D
			if inst != null:
				inst.name = "ArenVoxelModel"
				_player_visual.add_child(inst)
				VoxelTownBuilderScript.apply_voxel_material_standards(inst)
				_apply_aren_xray_silhouette(inst)
				var aabb := _compute_mesh_aabb(inst)
				if aabb.size.y > 0.1:
					inst.position.y = -aabb.position.y
				_setup_voxel_aren_animations(inst)
				_setup_player_procedural_rig(inst)
				MaterialStylizer.attach_contact_shadow_disc(_player_visual, 0.42, 0.34)
	else:
		push_warning("[MorningwindPlazaVoxel] Missing rigged Aren voxel GLB: " + AREN_RIGGED_PATH)

	if ResourceLoader.exists(GLIDER_GLB_PATH):
		var glider_packed := ResourceLoader.load(GLIDER_GLB_PATH) as PackedScene
		if glider_packed != null:
			var g_inst := glider_packed.instantiate() as Node3D
			if g_inst != null:
				g_inst.name = "WindbellGlider"
				g_inst.position = GLIDER_ATTACH_POS
				g_inst.visible = false
				_player_visual.add_child(g_inst)
				VoxelTownBuilderScript.apply_voxel_material_standards(g_inst)
				_glider_node = g_inst
	else:
		push_warning("[MorningwindPlazaVoxel] Missing Windbell glider GLB: " + GLIDER_GLB_PATH)

	if GameState.town_spawn_mode == "north_return" and _town_builder != null:
		player.global_position = _town_builder.north_return_world_pos
		_player_visual.rotation.y = _town_builder.north_return_yaw_rad
	else:
		player.global_position = SPAWN_SOUTH_POS
		_player_visual.rotation.y = SPAWN_SOUTH_YAW

	_free_yaw_deg = CAM_YAW_DEFAULT_DEG
	_free_pitch_deg = CAM_FIXED_PITCH_DEG
	_free_dist = OUTDOOR_CAM_DIST_DEFAULT
	_free_fov = CAM_FIXED_FOV
	_cam_preset = "topdown_38"
	_move_state = MoveState.GROUND
	_stamina = STAMINA_MAX
	_stamina_full_timer = 2.0
	_prev_phys_pos = player.global_position
	_curr_phys_pos = player.global_position
	_phys_pos_initialized = true
	if _player_rig != null:
		_player_rig.reset_foot_locks(player.global_position)
	play_player_anim("idle", 0.0)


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


func _sample_rig_ground_y(world_pt: Vector3, fallback_y: float) -> float:
	var hit := _raycast_world(world_pt + Vector3(0.0, 0.50, 0.0), world_pt + Vector3(0.0, -0.60, 0.0))
	if hit.is_empty():
		return fallback_y
	return (hit["position"] as Vector3).y


func _setup_player_procedural_rig(inst: Node3D) -> void:
	if inst.find_child("Part_torso", true, false) == null:
		return
	_player_rig = VoxelProceduralRigScript.new()
	_player_rig.name = "VoxelProceduralRig"
	inst.add_child(_player_rig)
	_player_rig.setup(inst, _load_modular_rig_meta(AREN_RIGGED_PATH), Callable(self, "_sample_rig_ground_y"))
	if _player_anim != null:
		_player_anim.stop()


func get_player_procedural_rig() -> VoxelProceduralRig:
	return _player_rig


func _setup_voxel_aren_animations(inst: Node3D) -> void:
	_player_anim = _find_animation_player_recursive(inst)
	_player_anim_clips.clear()
	if _player_anim == null:
		push_warning("[MorningwindPlazaVoxel] No AnimationPlayer found in voxel_aren_rigged.glb")
		return

	var ap_root := _player_anim.get_node_or_null(_player_anim.root_node)
	for anim_key in _player_anim.get_animation_list():
		var anim := _player_anim.get_animation(anim_key)
		if anim == null:
			continue
		var short_low := anim_key.get_slice("/", anim_key.get_slice_count("/") - 1).to_lower()
		if short_low in ["idle", "walk", "run", "glide"]:
			anim.loop_mode = Animation.LOOP_LINEAR
		elif short_low in ["attack", "hit", "jump"]:
			anim.loop_mode = Animation.LOOP_NONE
		if not _player_anim_clips.has(short_low):
			_player_anim_clips[short_low] = anim_key

		if ap_root != null:
			for ti in range(anim.get_track_count() - 1, -1, -1):
				var np := anim.track_get_path(ti)
				var node_str := String(np.get_concatenated_names())
				var target_node := ap_root.get_node_or_null(NodePath(node_str))
				if target_node == null:
					push_warning("[MorningwindPlazaVoxel] Missing animation track node '%s' in clip '%s'" % [str(np), anim_key])
				elif target_node is Skeleton3D and np.get_subname_count() > 0:
					var sk := target_node as Skeleton3D
					var bname := String(np.get_concatenated_subnames())
					if sk.find_bone(bname) < 0:
						push_warning("[MorningwindPlazaVoxel] Missing bone '%s' in Skeleton3D for clip '%s'" % [bname, anim_key])


func play_player_anim(clip_name: String, blend: float = 0.12, restart_if_stopped: bool = true) -> void:
	var target_low := clip_name.to_lower()
	_current_anim_name = target_low
	if _player_rig != null:
		if target_low in ["attack", "hit"]:
			_player_rig.trigger_oneshot(target_low, 0.45)
		else:
			_player_rig.set_motion_state(target_low)
		return
	if _player_anim == null:
		return
	var resolved := str(_player_anim_clips.get(target_low, ""))
	if resolved.is_empty() and target_low == "run":
		resolved = str(_player_anim_clips.get("walk", ""))
	if resolved.is_empty():
		return
	if _player_anim.current_animation == resolved:
		if _player_anim.is_playing() or not restart_if_stopped:
			return
	_player_anim.play(resolved, blend)


func _mount_npcs() -> void:
	var actors_root := get_node_or_null("ActorsRoot") as Node3D
	if actors_root == null:
		actors_root = Node3D.new()
		actors_root.name = "ActorsRoot"
		add_child(actors_root)

	var npc_host: Node3D = _town_root if _town_root != null else actors_root
	_npcs_root = npc_host.get_node_or_null("NPCsRoot") as Node3D
	if _npcs_root == null:
		var legacy_npcs := actors_root.get_node_or_null("NPCsRoot") as Node3D
		if legacy_npcs != null:
			actors_root.remove_child(legacy_npcs)
			npc_host.add_child(legacy_npcs)
			_npcs_root = legacy_npcs
		else:
			_npcs_root = Node3D.new()
			_npcs_root.name = "NPCsRoot"
			npc_host.add_child(_npcs_root)

	for ch in _npcs_root.get_children():
		_npcs_root.remove_child(ch)
		ch.queue_free()

	_npc_records.clear()
	_outdoor_npc_records.clear()
	_npc_rigs.clear()
	_baron_node = null
	_lina_node = null

	for ndef in NPC_DEFS:
		var nid := str(ndef["id"])
		var npos: Vector3 = ndef["pos"] as Vector3
		if _town_builder != null:
			if nid == "morris":
				npos = _town_builder.morris_world_pos
			elif nid == "mia":
				npos = _town_builder.mia_world_pos
		var nnode := _spawn_static_voxel_npc(
			nid,
			str(ndef["model_path"]),
			npos,
			float(ndef["yaw_rad"])
		)
		var rec: Dictionary = ndef.duplicate(true)
		rec["pos"] = npos
		rec["node"] = nnode
		rec["collider_rid"] = nnode.get_meta("collider_rid", RID())
		rec["is_story_npc"] = true
		_npc_records.append(rec)

	# Mount Baron & Lina inside North Gate forecourt
	var baron_pos := _town_builder.baron_world_pos if _town_builder != null else Vector3(-3.6, 0.0, -47.0)
	var lina_pos := _town_builder.lina_world_pos if _town_builder != null else Vector3(3.4, 0.0, -47.5)

	_baron_node = _spawn_static_voxel_npc("baron", NPC_BARON_PATH, baron_pos, 0.25)
	_npc_records.append({
		"id": "baron",
		"name": "巴隆",
		"title": "重装铁卫",
		"pos": baron_pos,
		"node": _baron_node,
		"collider_rid": _baron_node.get_meta("collider_rid", RID()),
		"expressions": [0],
		"lines": ["北门石拱外的麦田风车山谷还算安稳，但风声里总有点异样的以太杂音。"],
		"is_story_npc": true,
	})

	_lina_node = _spawn_static_voxel_npc("lina", NPC_LINA_PATH, lina_pos, -0.25)
	_npc_records.append({
		"id": "lina",
		"name": "莉娜",
		"title": "白魔导士",
		"pos": lina_pos,
		"node": _lina_node,
		"collider_rid": _lina_node.get_meta("collider_rid", RID()),
		"expressions": [0],
		"lines": ["北风把麦穗吹得沙沙作响……需要查看小镇全景时可以按【V】切换到高空鸟瞰视角哦。"],
		"is_story_npc": true,
	})

	_mount_outdoor_living_npcs()
	_sync_companions_visibility()


func _mount_outdoor_living_npcs() -> void:
	if _town_builder == null:
		return
	var specs: Array[Dictionary] = _town_builder.get_outdoor_npc_specs()
	for i in range(specs.size()):
		var spec: Dictionary = specs[i]
		var nid := str(spec.get("id", "town_npc_%d" % i))
		var mpath := str(spec.get("model_path", ""))
		var start_pos: Vector3 = spec.get("pos", Vector3.ZERO) as Vector3
		var yaw_rad := deg_to_rad(float(spec.get("yaw_deg", 0.0)))
		var nnode := _spawn_static_voxel_npc(nid, mpath, start_pos, yaw_rad, false)

		var raw_wps: Array = spec.get("patrol_waypoints", []) as Array
		var wps: Array[Vector3] = []
		for w_var in raw_wps:
			if w_var is Vector3:
				wps.append(w_var as Vector3)

		var vmod := nnode.get_node_or_null("VoxelModel") as Node3D
		var base_model_y := vmod.position.y if vmod != null else 0.0
		var rec := {
			"id": nid,
			"name": str(spec.get("name", "晨风镇民")),
			"title": str(spec.get("title", "镇民")),
			"model_id": str(spec.get("model_id", "")),
			"pos": start_pos,
			"node": nnode,
			"model_node": vmod,
			"base_model_y": base_model_y,
			"collider_rid": nnode.get_meta("collider_rid", RID()),
			"expressions": [0],
			"lines": [str(spec.get("line", "今天的风也很温柔呢。"))],
			"waypoints": wps,
			"wp_idx": 1 if wps.size() >= 2 else 0,
			"patrol_speed": float(spec.get("patrol_speed", 1.35)),
			"pause_sec": float(spec.get("pause_sec", 1.2)),
			"pause_timer": fposmod(float(i) * 0.37, 1.0),
			"bob_phase": float(i) * 1.13,
			"moving_patrol": wps.size() >= 2,
			"is_living_npc": true,
		}
		_outdoor_npc_records.append(rec)
		_npc_records.append(rec)


func _update_outdoor_npc_patrols(delta: float) -> void:
	if _in_interior or _outdoor_npc_records.is_empty():
		return
	_patrol_clock += delta
	var p_pos := player.global_position if player != null else Vector3(9999.0, 0.0, 9999.0)
	var talking_id := str(_active_npc.get("id", "")) if _dialogue_active else ""

	for rec in _outdoor_npc_records:
		var nnode := rec.get("node") as Node3D
		if nnode == null or not is_instance_valid(nnode) or not nnode.visible:
			continue
		var nid := str(rec.get("id", ""))
		var wps: Array = rec.get("waypoints", []) as Array
		var vmod := rec.get("model_node") as Node3D
		var base_my := float(rec.get("base_model_y", 0.0))

		if talking_id == nid:
			if vmod != null and is_instance_valid(vmod):
				vmod.position.y = move_toward(vmod.position.y, base_my, 0.15 * delta)
			continue

		if wps.size() < 2:
			continue

		var cur_pos := nnode.global_position
		if player != null and cur_pos.distance_squared_to(p_pos) <= 4.84:
			var face_d := Vector2(p_pos.x - cur_pos.x, p_pos.z - cur_pos.z)
			if face_d.length_squared() > 0.001:
				var face_yaw := atan2(face_d.x, face_d.y)
				nnode.rotation.y = lerp_angle(nnode.rotation.y, face_yaw, clampf(6.5 * delta, 0.0, 1.0))
			if vmod != null and is_instance_valid(vmod):
				vmod.position.y = move_toward(vmod.position.y, base_my, 0.25 * delta)
			continue

		var p_timer := float(rec.get("pause_timer", 0.0))
		if p_timer > 0.0:
			rec["pause_timer"] = maxf(0.0, p_timer - delta)
			if vmod != null and is_instance_valid(vmod):
				vmod.position.y = move_toward(vmod.position.y, base_my, 0.25 * delta)
			continue

		var wp_idx := int(rec.get("wp_idx", 0)) % wps.size()
		var target_wp: Vector3 = wps[wp_idx] as Vector3
		var spd := maxf(0.6, float(rec.get("patrol_speed", 1.35)))
		var step_vec := target_wp - cur_pos
		var dist := step_vec.length()
		if dist <= 0.08:
			rec["wp_idx"] = (wp_idx + 1) % wps.size()
			rec["pause_timer"] = float(rec.get("pause_sec", 1.0))
			if vmod != null and is_instance_valid(vmod):
				vmod.position.y = base_my
			continue

		var next_pos := cur_pos.move_toward(target_wp, spd * delta)
		nnode.global_position = next_pos
		rec["pos"] = next_pos

		var horiz := Vector2(step_vec.x, step_vec.z)
		if horiz.length_squared() > 0.0004:
			var tgt_yaw := atan2(horiz.x, horiz.y)
			nnode.rotation.y = lerp_angle(nnode.rotation.y, tgt_yaw, clampf(8.5 * delta, 0.0, 1.0))

		if vmod != null and is_instance_valid(vmod):
			var bob_ph := float(rec.get("bob_phase", 0.0))
			vmod.position.y = base_my + absf(sin(_patrol_clock * 7.2 + bob_ph)) * 0.018


func _spawn_static_voxel_npc(npc_id: String, model_path: String, spawn_pos: Vector3, yaw_rad: float, cast_shadow: bool = true) -> Node3D:
	var npc_node := Node3D.new()
	npc_node.name = "NPC_" + npc_id
	npc_node.position = spawn_pos
	npc_node.rotation.y = yaw_rad
	_npcs_root.add_child(npc_node)

	if ResourceLoader.exists(model_path):
		var packed := ResourceLoader.load(model_path) as PackedScene
		if packed != null:
			var inst := packed.instantiate() as Node3D
			if inst != null:
				inst.name = "VoxelModel"
				npc_node.add_child(inst)
				var sh_set := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				VoxelTownBuilderScript.apply_voxel_material_standards(inst, sh_set)
				var aabb := _compute_mesh_aabb(inst)
				if aabb.size.y > 0.05:
					inst.position.y = -aabb.position.y
				if inst.find_child("Part_torso", true, false) != null:
					var nrig := VoxelProceduralRigScript.new()
					nrig.name = "VoxelProceduralRig"
					inst.add_child(nrig)
					nrig.setup(inst, _load_modular_rig_meta(model_path), Callable(self, "_sample_rig_ground_y"))
					nrig.reset_foot_locks(npc_node.global_position)
					npc_node.set_meta("proc_rig", nrig)
					_npc_rigs.append({"node": npc_node, "model": inst, "rig": nrig, "prev_pos": npc_node.global_position})
				MaterialStylizer.attach_contact_shadow_disc(npc_node, 0.40, 0.34)
	else:
		push_warning("[MorningwindPlazaVoxel] Missing static NPC voxel GLB: " + model_path)

	var sb := StaticBody3D.new()
	sb.name = "NPCCol_" + npc_id
	sb.collision_layer = LAYER_ACTORS
	sb.collision_mask = LAYER_WORLD | LAYER_ACTORS
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.40
	cyl.height = 1.65
	cs.shape = cyl
	cs.position = Vector3(0.0, 0.825, 0.0)
	sb.add_child(cs)
	npc_node.add_child(sb)
	var s_rid := sb.get_rid()
	npc_node.set_meta("collider_rid", s_rid)
	return npc_node


func _should_companions_be_visible() -> bool:
	return true


func _sync_companions_visibility() -> void:
	var vis := _should_companions_be_visible()
	if _baron_node != null:
		_baron_node.visible = vis
		_set_npc_collider_enabled(_baron_node, vis)
	if _lina_node != null:
		_lina_node.visible = vis
		_set_npc_collider_enabled(_lina_node, vis)


func _set_npc_collider_enabled(npc_node: Node3D, enabled: bool) -> void:
	for ch in npc_node.get_children():
		if ch is StaticBody3D:
			for c2 in ch.get_children():
				if c2 is CollisionShape3D:
					(c2 as CollisionShape3D).disabled = not enabled


# ---------------------------------------------------------------------------
# HUD, Parchment Minimap & Prologue Overlays
# ---------------------------------------------------------------------------
func _setup_hud_and_overlays() -> void:
	_hud_layer = get_node_or_null("TownHUD") as CanvasLayer
	if _hud_layer == null:
		_hud_layer = CanvasLayer.new()
		_hud_layer.name = "TownHUD"
		_hud_layer.layer = 10
		add_child(_hud_layer)

	_hud_root = _hud_layer.get_node_or_null("HUDRoot") as Control
	if _hud_root == null:
		_hud_root = Control.new()
		_hud_root.name = "HUDRoot"
		_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
		_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hud_layer.add_child(_hud_root)

	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.get("ui_theme") is Theme:
		_hud_root.theme = gs.get("ui_theme") as Theme
	elif ResourceLoader.exists(THEME_PATH):
		_hud_root.theme = ResourceLoader.load(THEME_PATH) as Theme

	_top_panel = _hud_root.get_node_or_null("LocationPanel") as PanelContainer
	_top_vbox = _hud_root.get_node_or_null("LocationPanel/TopVBox") as VBoxContainer
	_zone_title_lbl = _hud_root.get_node_or_null("LocationPanel/TopVBox/TitleRow/ZoneTitleLabel") as Label
	_status_lbl = _hud_root.get_node_or_null("LocationPanel/TopVBox/StatusLabel") as Label
	_hint_lbl = _hud_root.get_node_or_null("LocationPanel/TopVBox/HintLabel") as Label
	_audio_btn = _hud_root.get_node_or_null("AudioSettingsBtn") as Button
	_prompt_panel = _hud_root.get_node_or_null("InteractPromptPanel") as PanelContainer
	_prompt_lbl = _hud_root.get_node_or_null("InteractPromptPanel/InteractPromptLabel") as Label

	if _status_lbl != null:
		_status_lbl.add_theme_color_override("font_color", Color("#2A1E1B"))
	if _hint_lbl != null:
		_hint_lbl.text = DEFAULT_HINT_TEXT
		_hint_lbl.add_theme_color_override("font_color", Color("#7A4B1E"))
	if _prompt_lbl != null:
		_prompt_lbl.add_theme_color_override("font_color", Color("#5E3415"))

	if _audio_btn != null and not _audio_btn.pressed.is_connected(_toggle_audio_settings_overlay):
		_audio_btn.pressed.connect(_toggle_audio_settings_overlay)

	if _minimap_overlay == null:
		_minimap_overlay = _hud_root.get_node_or_null("TownMinimapOverlay") as TownMinimapOverlay
	if _minimap_overlay == null:
		_minimap_overlay = TownMinimapOverlayScript.new()
		_minimap_overlay.name = "TownMinimapOverlay"
		_hud_root.add_child(_minimap_overlay)
	if _town_builder != null and _minimap_overlay != null and _minimap_overlay.has_method("set_town_layout_meta"):
		_minimap_overlay.set_town_layout_meta(_town_builder.get_minimap_layout_meta())

	if _stamina_panel == null:
		_stamina_panel = _hud_root.get_node_or_null("StaminaPanel") as PanelContainer
	if _stamina_panel == null:
		_stamina_panel = PanelContainer.new()
		_stamina_panel.name = "StaminaPanel"
		_stamina_panel.theme_type_variation = &"ParchmentWindow"
		_stamina_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stamina_panel.anchor_left = 0.5
		_stamina_panel.anchor_right = 0.5
		_stamina_panel.anchor_top = 1.0
		_stamina_panel.anchor_bottom = 1.0
		_stamina_panel.visible = false
		_stamina_panel.modulate.a = 0.0
		_hud_root.add_child(_stamina_panel)

		var st_hbox := HBoxContainer.new()
		st_hbox.name = "StaminaHBox"
		st_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		st_hbox.add_theme_constant_override("separation", 8)
		_stamina_panel.add_child(st_hbox)

		_stamina_lbl = Label.new()
		_stamina_lbl.name = "StaminaLabel"
		_stamina_lbl.text = "耐力"
		_stamina_lbl.add_theme_color_override("font_color", Color("#5E3415"))
		st_hbox.add_child(_stamina_lbl)

		_stamina_bar = ProgressBar.new()
		_stamina_bar.name = "StaminaBar"
		_stamina_bar.min_value = 0.0
		_stamina_bar.max_value = STAMINA_MAX
		_stamina_bar.value = STAMINA_MAX
		_stamina_bar.show_percentage = false
		_stamina_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var bg_sb := StyleBoxFlat.new()
		bg_sb.bg_color = Color("#3A2B22", 0.72)
		bg_sb.set_corner_radius_all(4)
		var fill_sb := StyleBoxFlat.new()
		fill_sb.bg_color = Color("#5EC98A")
		fill_sb.set_corner_radius_all(4)
		_stamina_bar.add_theme_stylebox_override("background", bg_sb)
		_stamina_bar.add_theme_stylebox_override("fill", fill_sb)
		st_hbox.add_child(_stamina_bar)

	if _speech_bubble == null:
		_speech_bubble = FF9SpeechBubbleScript.new()
		_speech_bubble.name = "FF9SpeechBubble"
		if _speech_bubble.has_method("set_player_node"):
			_speech_bubble.call("set_player_node", player)
		if _speech_bubble.has_method("update_camera"):
			_speech_bubble.call("update_camera", follow_cam)
		_hud_root.add_child(_speech_bubble)

	if _title_overlay == null:
		_title_overlay = TitleOverlayScript.new()
		_title_overlay.name = "TitleOverlay"
		_title_overlay.start_requested.connect(_on_title_start_requested)
		_title_overlay.title_dismissed.connect(_on_title_dismissed)
		_title_overlay.audio_settings_requested.connect(_toggle_audio_settings_overlay)
		_hud_root.add_child(_title_overlay)

	_mount_audio_settings_overlay()
	_setup_shop_ui_overlay()
	_setup_interior_ui_overlays()
	_sync_minimap_chests()
	_apply_hud_ui_scale()


func _setup_interior_ui_overlays() -> void:
	var ui_theme: Theme = _hud_root.theme if _hud_root != null else null
	if ui_theme == null and ResourceLoader.exists(THEME_PATH):
		ui_theme = ResourceLoader.load(THEME_PATH) as Theme

	if _inspect_popup_layer == null:
		_inspect_popup_layer = CanvasLayer.new()
		_inspect_popup_layer.name = "InteriorInspectPopupLayer"
		_inspect_popup_layer.layer = 35
		_inspect_popup_layer.visible = false
		add_child(_inspect_popup_layer)

		var center_box := CenterContainer.new()
		center_box.set_anchors_preset(Control.PRESET_FULL_RECT)
		center_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if ui_theme != null:
			center_box.theme = ui_theme
		_inspect_popup_layer.add_child(center_box)

		_inspect_popup_panel = PanelContainer.new()
		_inspect_popup_panel.name = "InteriorInspectPanel"
		_inspect_popup_panel.theme_type_variation = &"ParchmentWindow"
		_inspect_popup_panel.mouse_filter = Control.MOUSE_FILTER_STOP
		center_box.add_child(_inspect_popup_panel)

		var vbox := VBoxContainer.new()
		vbox.name = "InspectVBox"
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_inspect_popup_panel.add_child(vbox)

		_inspect_title_lbl = Label.new()
		_inspect_title_lbl.name = "InspectTitleLabel"
		_inspect_title_lbl.theme_type_variation = &"TitleLabel"
		_inspect_title_lbl.add_theme_color_override("font_color", Color("#5E3415"))
		vbox.add_child(_inspect_title_lbl)

		var sep := HSeparator.new()
		sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(sep)

		_inspect_body_lbl = Label.new()
		_inspect_body_lbl.name = "InspectBodyLabel"
		_inspect_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_inspect_body_lbl.add_theme_color_override("font_color", Color("#2A1E1B"))
		vbox.add_child(_inspect_body_lbl)

		_inspect_hint_lbl = Label.new()
		_inspect_hint_lbl.name = "InspectHintLabel"
		_inspect_hint_lbl.theme_type_variation = &"HintLabel"
		_inspect_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_inspect_hint_lbl.text = "[F/空格] 关闭"
		_inspect_hint_lbl.add_theme_color_override("font_color", Color("#7A4B1E"))
		vbox.add_child(_inspect_hint_lbl)

	if _transition_layer == null:
		_transition_layer = CanvasLayer.new()
		_transition_layer.name = "InteriorTransitionLayer"
		_transition_layer.layer = 60
		add_child(_transition_layer)

		_transition_fade_rect = ColorRect.new()
		_transition_fade_rect.name = "WarmTransitionFadeRect"
		_transition_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_transition_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_transition_fade_rect.color = Color(INTERIOR_FADE_COLOR.r, INTERIOR_FADE_COLOR.g, INTERIOR_FADE_COLOR.b, 0.0)
		_transition_layer.add_child(_transition_fade_rect)


func _sync_minimap_state() -> void:
	if _minimap_overlay == null:
		return
	if _in_interior:
		_last_minimap_vis = false
		return
	var vis_now := _minimap_overlay.visible
	var just_shown := vis_now and not _last_minimap_vis
	_last_minimap_vis = vis_now
	if not vis_now:
		return
	if player != null and _player_visual != null:
		var p_pos := player.global_position
		var p_yaw := _player_visual.rotation.y
		if just_shown or p_pos.distance_squared_to(_last_minimap_ppos) > 0.0004 or absf(p_yaw - _last_minimap_pyaw) > 0.005:
			_last_minimap_ppos = p_pos
			_last_minimap_pyaw = p_yaw
			_minimap_overlay.set_player_state(p_pos, p_yaw)
	_minimap_npc_sync_timer -= get_process_delta_time()
	if just_shown or _minimap_npc_sync_timer <= 0.0 or _minimap_npc_dots.size() != _npc_records.size():
		_minimap_npc_sync_timer = 0.12
		var idx := 0
		for rec in _npc_records:
			var nnode := rec.get("node") as Node3D
			if nnode == null:
				continue
			if idx < _minimap_npc_dots.size():
				var d := _minimap_npc_dots[idx]
				d["id"] = str(rec.get("id", ""))
				d["pos"] = nnode.global_position
				d["visible"] = nnode.visible
			else:
				_minimap_npc_dots.append({"id": str(rec.get("id", "")), "pos": nnode.global_position, "visible": nnode.visible})
			idx += 1
		if _minimap_npc_dots.size() > idx:
			_minimap_npc_dots.resize(idx)
		_minimap_overlay.set_npcs(_minimap_npc_dots)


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
		_top_panel.position = Vector2(22.0, 18.0)
		_top_panel.custom_minimum_size = Vector2(540.0 * sc, 0.0)
		var base_sb := _top_panel.get_theme_stylebox("panel", &"ParchmentWindow")
		if base_sb is StyleBoxFlat and not _top_panel.has_meta("slim_sb_applied"):
			var slim_sb := (base_sb as StyleBoxFlat).duplicate() as StyleBoxFlat
			slim_sb.content_margin_left = 14.0
			slim_sb.content_margin_right = 14.0
			slim_sb.content_margin_top = 8.0
			slim_sb.content_margin_bottom = 8.0
			_top_panel.add_theme_stylebox_override("panel", slim_sb)
			_top_panel.set_meta("slim_sb_applied", true)
		_top_panel.reset_size()
	if _top_vbox != null:
		_top_vbox.add_theme_constant_override("separation", roundi(3.5 * sc))
	if _zone_title_lbl != null:
		_zone_title_lbl.add_theme_font_size_override("font_size", roundi(20.0 * sc))
	if _status_lbl != null:
		_status_lbl.add_theme_font_size_override("font_size", roundi(15.5 * sc))
	if _hint_lbl != null:
		_hint_lbl.add_theme_font_size_override("font_size", roundi(13.5 * sc))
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
		var half_w := 280.0 * sc
		var bot_gap := 56.0 * sc
		var box_h := 66.0 * sc
		_prompt_panel.offset_left = -half_w
		_prompt_panel.offset_right = half_w
		_prompt_panel.offset_bottom = -bot_gap
		_prompt_panel.offset_top = -(bot_gap + box_h)
	if _prompt_lbl != null:
		_prompt_lbl.add_theme_font_size_override("font_size", roundi(20.0 * sc))
	if _stamina_panel != null:
		var st_hw := 135.0 * sc
		var st_bot := 132.0 * sc
		var st_h := 32.0 * sc
		_stamina_panel.offset_left = -st_hw
		_stamina_panel.offset_right = st_hw
		_stamina_panel.offset_bottom = -st_bot
		_stamina_panel.offset_top = -(st_bot + st_h)
	if _stamina_lbl != null:
		_stamina_lbl.add_theme_font_size_override("font_size", roundi(14.0 * sc))
	if _stamina_bar != null:
		_stamina_bar.custom_minimum_size = Vector2(180.0 * sc, 12.0 * sc)
	if _inspect_popup_panel != null:
		_inspect_popup_panel.custom_minimum_size = Vector2(560.0 * sc, 0.0)
		var ivb := _inspect_popup_panel.get_node_or_null("InspectVBox") as VBoxContainer
		if ivb != null:
			ivb.add_theme_constant_override("separation", roundi(10.0 * sc))
		_inspect_popup_panel.reset_size()
	if _inspect_title_lbl != null:
		_inspect_title_lbl.add_theme_font_size_override("font_size", roundi(22.0 * sc))
	if _inspect_body_lbl != null:
		_inspect_body_lbl.custom_minimum_size = Vector2(500.0 * sc, 0.0)
		_inspect_body_lbl.add_theme_font_size_override("font_size", roundi(18.0 * sc))
	if _inspect_hint_lbl != null:
		_inspect_hint_lbl.add_theme_font_size_override("font_size", roundi(14.5 * sc))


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


func _is_cg_visible() -> bool:
	if _event_cg_overlay != null and _event_cg_overlay.has_method("is_cg_visible"):
		return bool(_event_cg_overlay.call("is_cg_visible"))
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


func _has_cmdline_flag(flag: String) -> bool:
	var all_args := PackedStringArray()
	all_args.append_array(OS.get_cmdline_args())
	all_args.append_array(OS.get_cmdline_user_args())
	for a in all_args:
		if a == flag or a.begins_with(flag + "="):
			return true
	return false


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
	for flag in ["--skip-title", "--auto-demo", "--benchmark", "--verify-edge", "--voxel-qa"]:
		if _has_cmdline_flag(flag):
			return true
	return false


func _init_town_audio_and_title() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		if am.has_method("attach_town_spatial_sources") and _town_builder != null:
			am.call("attach_town_spatial_sources", _town_builder.fountain_node, Vector3(-21.56, 0.2, 2.0))
		if am.has_method("set_ambient_mode"):
			am.call("set_ambient_mode", "town", 0.8)

	if _should_skip_title_overlay():
		_title_active = false
		input_locked = false
		if _title_overlay != null:
			_title_overlay.close_title_immediate()
		_set_main_hud_visible(true)
		if am != null and am.has_method("play_bgm"):
			var resume_town := (GameState.town_spawn_mode == "north_return")
			am.call("play_bgm", "town", 0.90 if resume_town else 0.40, resume_town)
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
	if _stamina_panel != null and not vis:
		_stamina_panel.visible = false
	if _shop_ui != null:
		_shop_ui.set_hud_visible(vis)
	if _minimap_overlay != null:
		_minimap_overlay.set_interior_suppressed(_in_interior)
		_minimap_overlay.visible = vis and _minimap_overlay.is_minimap_visible() and not _in_interior


func _on_title_start_requested() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_bgm"):
		am.call("play_bgm", "town", 0.85, false)


func _on_title_dismissed() -> void:
	_title_active = false
	_set_main_hud_visible(true)
	if not _is_any_dialogue_active() and not _exit_triggered and not _is_audio_overlay_open() and not _is_shop_menu_open():
		input_locked = false


# ---------------------------------------------------------------------------
# Frame & Physics Updates (Movement, Camera, DoF, Zone Plaque, Minimap)
# ---------------------------------------------------------------------------
func _process(delta: float) -> void:
	if _story_interact_cooldown > 0.0:
		_story_interact_cooldown = maxf(0.0, _story_interact_cooldown - delta)

	var audio_open := _is_audio_overlay_open()
	if _title_overlay != null and _title_overlay.visible:
		_title_overlay.set_input_blocked(audio_open)
	if audio_open != _audio_overlay_was_open:
		_audio_overlay_was_open = audio_open
		if audio_open:
			input_locked = true
			demo_move_dir = Vector2.ZERO
		elif not _title_active and not _is_any_dialogue_active() and not _exit_triggered and not _interior_transitioning and not _inspect_popup_open and not _is_shop_menu_open():
			input_locked = false

	if _shop_ui != null:
		var allow_bag := (
			not _title_active
			and not audio_open
			and not _is_any_dialogue_active()
			and not _inspect_popup_open
			and not _exit_triggered
			and not _interior_transitioning
			and not _lift_anim_active
			and not _is_cg_visible()
		)
		_shop_ui.set_shortcuts_enabled(allow_bag)

	_update_outdoor_npc_patrols(delta)
	_interpolate_player_visual()
	_update_procedural_rigs(delta)
	_update_follow_camera(delta)
	if _env_rig != null and player != null:
		_env_rig.update_player_fill_light(_get_player_smooth_pos())
	_update_stamina_hud(delta)
	_refresh_zone_plaque(false)
	if _in_interior:
		pass
	else:
		_check_story_north_gate_trigger()
		_check_high_deck_patrol_bounty()
		if _overview_mode:
			_reset_outdoor_occluder_fades()
	_update_nearby_interactables()
	_sync_minimap_state()
	if _interior_warmup_active:
		_interior_warmup_frames_left -= 1
		if _interior_warmup_frames_left <= 0:
			_finish_interior_warmup_slice()
			_start_enter_fade_reveal()


func _physics_process(delta: float) -> void:
	if player == null:
		return

	if not _phys_pos_initialized or player.global_position.distance_squared_to(_curr_phys_pos) > 0.16:
		_prev_phys_pos = player.global_position
		_curr_phys_pos = player.global_position
		_phys_pos_initialized = true
	else:
		_prev_phys_pos = _curr_phys_pos

	if _scripted_step_active:
		if not player.is_on_floor():
			player.velocity.y -= GRAVITY * delta
		else:
			player.velocity.y = 0.0
		_process_scripted_step(delta)
		return

	if _lift_anim_active:
		_process_lift_animation(delta)
		return

	var can_move := (
		not input_locked
		and not _title_active
		and not _exit_triggered
		and not _is_any_dialogue_active()
		and not _is_audio_overlay_open()
		and not _is_shop_menu_open()
		and not _dialogue_starting
		and not _interior_transitioning
		and not _inspect_popup_open
		and not _lift_anim_active
	)

	var move_vec := Vector2.ZERO
	var sprint_pressed := false
	var using_demo := false

	if can_move:
		if demo_move_dir.length_squared() > 0.001:
			move_vec = demo_move_dir.limit_length(1.0)
			sprint_pressed = demo_sprint or Input.is_action_pressed("sprint") or Input.is_key_pressed(KEY_SHIFT)
			using_demo = true
		else:
			move_vec = Input.get_vector("move_left", "move_right", "move_up", "move_down")
			sprint_pressed = Input.is_action_pressed("sprint") or Input.is_key_pressed(KEY_SHIFT)

	var moving := can_move and move_vec.length_squared() > 0.003
	if _is_sitting and moving:
		_stand_up_from_seat()
	var world_dir := Vector3.ZERO
	if moving:
		if using_demo:
			world_dir = Vector3(move_vec.x, 0.0, move_vec.y).normalized()
		else:
			var cam_pair := _extract_cam_horiz_basis()
			var c_right := cam_pair[0]
			var c_fwd := cam_pair[1]
			world_dir = (c_right * move_vec.x + c_fwd * (-move_vec.y)).normalized()

	if not can_move:
		_set_glider_visible(false)
		if _move_state == MoveState.GLIDE:
			_move_state = MoveState.GROUND if player.is_on_floor() else MoveState.JUMP
		if _player_anim != null:
			_player_anim.speed_scale = 1.0

	match _move_state:
		MoveState.GLIDE:
			_process_glide_state(delta, can_move, moving, world_dir)
		MoveState.JUMP:
			_process_jump_state(delta, can_move, moving, world_dir)
		_:
			_process_ground_state(delta, can_move, moving, sprint_pressed, world_dir)

	if _move_state == MoveState.GROUND:
		_regen_stamina(delta)


func _process_ground_state(delta: float, _can_move: bool, moving: bool, sprint_pressed: bool, world_dir: Vector3) -> void:
	_set_glider_visible(false)
	player.floor_snap_length = 0.60

	if not player.is_on_floor():
		_air_time += delta
		player.velocity.y -= GRAVITY * delta
		if _air_time > 0.14 and player.velocity.y < -2.4:
			_move_state = MoveState.JUMP
			player.floor_snap_length = 0.0
	else:
		_air_time = 0.0
		player.velocity.y = 0.0

	var running := moving and sprint_pressed
	var speed := RUN_SPEED if running else WALK_SPEED

	if moving and world_dir.length_squared() > 0.001:
		player.velocity.x = world_dir.x * speed
		player.velocity.z = world_dir.z * speed
		if _player_visual != null:
			var target_yaw := atan2(world_dir.x, world_dir.z)
			_player_visual.rotation.y = lerp_angle(_player_visual.rotation.y, target_yaw, clampf(TURN_SPEED * delta, 0.0, 1.0))
	else:
		player.velocity.x = move_toward(player.velocity.x, 0.0, 24.0 * delta)
		player.velocity.z = move_toward(player.velocity.z, 0.0, 24.0 * delta)

	player.move_and_slide()
	_curr_phys_pos = player.global_position

	var horiz_speed := Vector2(player.velocity.x, player.velocity.z).length()
	if not _dialogue_starting and _move_state == MoveState.GROUND:
		if horiz_speed > 0.28:
			if _player_anim != null:
				_player_anim.speed_scale = 1.48 if running else 1.0
			play_player_anim("walk", 0.12)
		else:
			if _player_anim != null:
				_player_anim.speed_scale = 1.0
			play_player_anim("idle", 0.15)
	_update_footsteps(delta, horiz_speed, running)


func _process_jump_state(delta: float, _can_move: bool, moving: bool, world_dir: Vector3) -> void:
	_set_glider_visible(false)
	player.floor_snap_length = 0.0
	_air_time += delta
	player.velocity.y -= GRAVITY * delta

	if moving and world_dir.length_squared() > 0.001:
		var air_spd := 5.6
		player.velocity.x = move_toward(player.velocity.x, world_dir.x * air_spd, 16.0 * delta)
		player.velocity.z = move_toward(player.velocity.z, world_dir.z * air_spd, 16.0 * delta)
		if _player_visual != null:
			var target_yaw := atan2(world_dir.x, world_dir.z)
			_player_visual.rotation.y = lerp_angle(_player_visual.rotation.y, target_yaw, clampf(10.0 * delta, 0.0, 1.0))
	else:
		player.velocity.x = move_toward(player.velocity.x, 0.0, 6.0 * delta)
		player.velocity.z = move_toward(player.velocity.z, 0.0, 6.0 * delta)

	player.move_and_slide()
	_curr_phys_pos = player.global_position

	if player.is_on_floor() and player.velocity.y <= 0.05:
		_move_state = MoveState.GROUND
		_air_time = 0.0
		player.floor_snap_length = 0.60
		player.velocity.y = 0.0
		_finalize_glide_bounty_on_land()
		_play_town_sfx("footstep_stone_1", 0.04, -3.5)
		if _player_anim != null:
			_player_anim.speed_scale = 1.0
		play_player_anim("idle", 0.10)
		return

	if _player_anim != null:
		_player_anim.speed_scale = 1.0
	play_player_anim("jump", 0.08, false)


func _process_glide_state(delta: float, can_move: bool, moving: bool, world_dir: Vector3) -> void:
	_set_glider_visible(true)
	player.floor_snap_length = 0.0
	_air_time += delta

	player.velocity.y = maxf(player.velocity.y - GLIDE_GRAVITY * delta, GLIDE_MAX_FALL_SPEED)

	var steer_dir := world_dir
	if not moving and _player_visual != null:
		steer_dir = Vector3(sin(_player_visual.rotation.y), 0.0, cos(_player_visual.rotation.y)).normalized()

	var target_spd := GLIDE_SPEED if moving else GLIDE_IDLE_SPEED
	if can_move and steer_dir.length_squared() > 0.001:
		player.velocity.x = move_toward(player.velocity.x, steer_dir.x * target_spd, 14.0 * delta)
		player.velocity.z = move_toward(player.velocity.z, steer_dir.z * target_spd, 14.0 * delta)
		if _player_visual != null and moving:
			var target_yaw := atan2(steer_dir.x, steer_dir.z)
			_player_visual.rotation.y = lerp_angle(_player_visual.rotation.y, target_yaw, clampf(7.5 * delta, 0.0, 1.0))
	else:
		player.velocity.x = move_toward(player.velocity.x, 0.0, 5.0 * delta)
		player.velocity.z = move_toward(player.velocity.z, 0.0, 5.0 * delta)

	_drain_stamina(STAMINA_DRAIN_GLIDE * delta)
	player.move_and_slide()
	_curr_phys_pos = player.global_position

	if _stamina <= 0.05:
		_stop_glide_to_air()
		return

	if player.is_on_floor() and player.velocity.y <= 0.05:
		_set_glider_visible(false)
		_move_state = MoveState.GROUND
		_air_time = 0.0
		player.floor_snap_length = 0.60
		player.velocity.y = 0.0
		_finalize_glide_bounty_on_land()
		_play_town_sfx("footstep_stone_2", 0.04, -3.0)
		if _player_anim != null:
			_player_anim.speed_scale = 1.0
		play_player_anim("idle", 0.12)
		return

	if _player_anim != null:
		_player_anim.speed_scale = 1.0
	play_player_anim("glide", 0.14)


func _finalize_glide_bounty_on_land() -> void:
	if not _glide_active_flight:
		return
	_glide_active_flight = false
	if player == null or _in_interior:
		return
	var glide_hdist := Vector2(player.global_position.x - _glide_start_pos.x, player.global_position.z - _glide_start_pos.z).length()
	if glide_hdist >= 12.0:
		var gs := get_node_or_null("/root/GameState")
		if gs != null and gs.has_method("record_bounty_event"):
			gs.call("record_bounty_event", "sky_glide", 1)
		if _shop_ui != null:
			_shop_ui.show_toast("风铃滑翔翼飞跃 %.1fm！" % glide_hdist)


func _process_lift_animation(delta: float) -> void:
	if player == null:
		_lift_anim_active = false
		_lift_platform_node = null
		_end_lift_aura()
		return
	_lift_elapsed += delta
	var u := clampf(_lift_elapsed / maxf(0.10, _lift_duration), 0.0, 1.0)
	var ease_u := u * u * (3.0 - 2.0 * u)
	var pos := _lift_start_pos.lerp(_lift_target_pos, ease_u)
	if _lift_platform_node != null and is_instance_valid(_lift_platform_node):
		_lift_platform_node.global_position.y = lerpf(_lift_platform_start_y, _lift_platform_target_y, ease_u)
	player.velocity = Vector3.ZERO
	player.floor_snap_length = 0.0
	player.global_position = pos
	_curr_phys_pos = pos
	_prev_phys_pos = pos
	if _lift_aura_node != null and is_instance_valid(_lift_aura_node):
		_lift_aura_node.global_position = pos + Vector3(0.0, 0.20, 0.0)

	if u >= 1.0:
		_lift_anim_active = false
		if _lift_platform_node != null and is_instance_valid(_lift_platform_node):
			_lift_platform_node.global_position.y = _lift_platform_target_y
		player.global_position = _lift_target_pos + Vector3(0.0, 0.03, 0.0)
		player.floor_snap_length = 0.60
		player.velocity = Vector3(0.0, -3.5, 0.0)
		player.move_and_slide()
		player.velocity.y = 0.0
		_curr_phys_pos = player.global_position
		_prev_phys_pos = player.global_position
		_move_state = MoveState.GROUND
		_air_time = 0.0
		_lift_platform_node = null
		_end_lift_aura()
		_play_town_sfx("footstep_stone_1", 0.04, -2.5)
		if _player_anim != null:
			_player_anim.speed_scale = 1.0
		play_player_anim("idle", 0.10)
		if _in_interior:
			_update_interior_floor_slicing(true)
		_refresh_zone_plaque(true)
		_update_nearby_interactables()


func _spawn_or_pulse_lift_aura(world_pos: Vector3) -> void:
	_end_lift_aura()
	if _env_rig != null and _env_rig.has_method("attach_interior_magic_aura"):
		_lift_aura_node = _env_rig.attach_interior_magic_aura(
			world_pos + Vector3(0.0, 0.20, 0.0),
			"AstroLiftActiveAura",
			Color("#64EFE0"),
			1.65,
			7.5
		)


func _end_lift_aura() -> void:
	if _lift_aura_node != null and is_instance_valid(_lift_aura_node):
		_lift_aura_node.visible = false
		for ch in _lift_aura_node.get_children():
			if ch is CPUParticles3D:
				(ch as CPUParticles3D).emitting = false
	_lift_aura_node = null


func _raycast_world(from_pos: Vector3, to_pos: Vector3) -> Dictionary:
	var w3 := get_world_3d()
	if w3 == null or w3.direct_space_state == null or player == null:
		return {}
	var q := PhysicsRayQueryParameters3D.create(from_pos, to_pos, LAYER_WORLD, [player.get_rid()])
	q.hit_from_inside = false
	return w3.direct_space_state.intersect_ray(q)


func _get_ground_clearance() -> float:
	if player == null:
		return 0.0
	var hit := _raycast_world(player.global_position + Vector3(0.0, 0.25, 0.0), player.global_position + Vector3(0.0, -16.0, 0.0))
	if hit.is_empty():
		return 16.0
	return maxf(0.0, player.global_position.y - (hit["position"] as Vector3).y)


func _stop_glide_to_air() -> void:
	_set_glider_visible(false)
	if _move_state == MoveState.GLIDE:
		_move_state = MoveState.JUMP
		if _player_anim != null:
			_player_anim.speed_scale = 1.0
		play_player_anim("jump", 0.10, false)


func _set_glider_visible(vis: bool) -> void:
	if _glider_node != null and is_instance_valid(_glider_node):
		_glider_node.visible = vis


func _drain_stamina(amount: float) -> void:
	_stamina = maxf(0.0, _stamina - amount)
	if _stamina < STAMINA_MAX - 0.1:
		_stamina_full_timer = 0.0


func _regen_stamina(delta: float) -> void:
	if _stamina < STAMINA_MAX:
		_stamina = minf(STAMINA_MAX, _stamina + STAMINA_REGEN_GROUND * delta)


func _update_stamina_hud(delta: float) -> void:
	if _stamina >= STAMINA_MAX - 0.1 and _move_state == MoveState.GROUND:
		_stamina_full_timer = minf(3.0, _stamina_full_timer + delta)
	else:
		_stamina_full_timer = 0.0
	if _stamina_bar != null:
		_stamina_bar.value = _stamina
	if _stamina_panel == null:
		return
	var active_need := (_stamina < STAMINA_MAX - 0.1) or (_move_state == MoveState.GLIDE) or (_stamina_full_timer < 1.5 and _stamina_panel.visible)
	var allow_hud := active_need and not _title_active and not _is_cg_visible() and not _is_audio_overlay_open() and not _is_any_dialogue_active()
	if allow_hud:
		_stamina_panel.visible = true
		_stamina_panel.modulate.a = move_toward(_stamina_panel.modulate.a, 1.0, 7.0 * delta)
	else:
		_stamina_panel.modulate.a = move_toward(_stamina_panel.modulate.a, 0.0, 3.2 * delta)
		if _stamina_panel.modulate.a <= 0.01:
			_stamina_panel.visible = false


func _process_scripted_step(delta: float) -> void:
	_scripted_step_timer += delta
	if _player_visual != null:
		var face_dir := Vector2(_scripted_face_target.x - player.global_position.x, _scripted_face_target.z - player.global_position.z)
		if face_dir.length_squared() > 0.0004:
			var face_yaw := atan2(face_dir.x, face_dir.y)
			_player_visual.rotation.y = lerp_angle(_player_visual.rotation.y, face_yaw, clampf(20.0 * delta, 0.0, 1.0))

	var diff := Vector2(_scripted_step_target.x - player.global_position.x, _scripted_step_target.z - player.global_position.z)
	var rem_t := maxf(0.05, _scripted_step_max_t - _scripted_step_timer)
	if diff.length() <= 0.04 or _scripted_step_timer >= _scripted_step_max_t:
		player.velocity.x = 0.0
		player.velocity.z = 0.0
		_scripted_step_active = false
		_face_player_toward(_scripted_face_target)
		if _player_anim != null:
			_player_anim.speed_scale = 1.0
		play_player_anim("idle", 0.08)
		_curr_phys_pos = player.global_position
	else:
		var step_dir := diff.normalized()
		var step_spd := clampf(diff.length() / rem_t, 2.0, 4.4)
		player.velocity.x = step_dir.x * step_spd
		player.velocity.z = step_dir.y * step_spd
		player.move_and_slide()
		_curr_phys_pos = player.global_position
		if _player_anim != null:
			_player_anim.speed_scale = 1.0
		play_player_anim("walk", 0.08)


func _interpolate_player_visual() -> void:
	if player == null or _player_visual == null:
		return
	if _lift_anim_active or not _phys_pos_initialized or player.global_position.distance_squared_to(_curr_phys_pos) > 0.16:
		_player_visual.position = Vector3.ZERO
		return
	var frac := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	_player_visual.global_position = _prev_phys_pos.lerp(_curr_phys_pos, frac)


func _update_procedural_rigs(delta: float) -> void:
	if _player_rig != null and player != null and _player_visual != null:
		var pstate := "idle"
		if _move_state == MoveState.GLIDE:
			pstate = "glide"
		elif _move_state == MoveState.JUMP:
			pstate = "jump"
		elif _scripted_step_active:
			pstate = "walk"
		else:
			var hspd := Vector2(player.velocity.x, player.velocity.z).length()
			if hspd > 5.8:
				pstate = "run"
			elif hspd > 0.25:
				pstate = "walk"
		_player_rig.set_motion_state(pstate, player.velocity, player.is_on_floor())
		_player_rig.update_rig(delta, _player_visual.global_position, _player_visual.rotation.y, player.velocity, player.is_on_floor())

	if not _in_interior:
		for nr in _npc_rigs:
			var nnode := nr.get("node", null) as Node3D
			var nrig := nr.get("rig", null) as VoxelProceduralRig
			if nnode == null or nrig == null or not is_instance_valid(nnode) or not nnode.is_visible_in_tree():
				continue
			var prev_p: Vector3 = nr.get("prev_pos", nnode.global_position) as Vector3
			var ds := Vector2(nnode.global_position.x - prev_p.x, nnode.global_position.z - prev_p.z).length()
			nr["prev_pos"] = nnode.global_position
			var nstate := "walk" if ds > 0.002 else "idle"
			nrig.set_motion_state(nstate, Vector3.ZERO, true)
			nrig.update_rig(delta, nnode.global_position, nnode.rotation.y, Vector3.ZERO, true)


func _get_player_smooth_pos() -> Vector3:
	if player == null:
		return SPAWN_SOUTH_POS
	if _lift_anim_active or not _phys_pos_initialized or player.global_position.distance_squared_to(_curr_phys_pos) > 0.16:
		return player.global_position
	var frac := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	return _prev_phys_pos.lerp(_curr_phys_pos, frac)


func _extract_cam_horiz_basis() -> Array[Vector3]:
	if _qa_camera_preset == "follow" and (not _overview_mode or _in_interior):
		var yaw_rad := deg_to_rad(_cam_yaw_cur)
		var fwd := Vector3(-sin(yaw_rad), 0.0, -cos(yaw_rad)).normalized()
		var right := Vector3(cos(yaw_rad), 0.0, -sin(yaw_rad)).normalized()
		return [right, fwd]
	if follow_cam == null:
		return [Vector3.RIGHT, Vector3.FORWARD]
	var fwd_c := Vector3(-follow_cam.global_basis.z.x, 0.0, -follow_cam.global_basis.z.z)
	if fwd_c.length_squared() < 0.0001:
		fwd_c = Vector3.FORWARD
	else:
		fwd_c = fwd_c.normalized()
	var right_c := Vector3(-fwd_c.z, 0.0, fwd_c.x).normalized()
	return [right_c, fwd_c]


func _compute_camera_offset(pitch_deg: float, yaw_deg: float, dist: float) -> Vector3:
	var pitch_rad := deg_to_rad(-pitch_deg)
	var yaw_rad := deg_to_rad(yaw_deg)
	var base := Vector3(0.0, sin(pitch_rad) * dist, cos(pitch_rad) * dist)
	return base.rotated(Vector3.UP, yaw_rad)


func _snap_camera_immediate() -> void:
	_cam_initialized = false
	_update_follow_camera(1.0)


func _update_follow_camera(delta: float) -> void:
	if follow_cam == null:
		return

	if not _in_interior and _qa_camera_preset != "follow":
		_apply_qa_preset_camera(delta)
		return

	var p_pos := _get_player_smooth_pos()
	var desired_focus := Vector3.ZERO
	var desired_dist := clampf(_free_dist, INTERIOR_CAM_MIN_DIST, INTERIOR_CAM_MAX_DIST) if _in_interior else clampf(_free_dist, OUTDOOR_CAM_MIN_DIST, OUTDOOR_CAM_MAX_DIST)
	var desired_pitch := CAM_FIXED_PITCH_DEG
	var desired_yaw := _free_yaw_deg
	var desired_fov := CAM_FIXED_FOV

	if not _in_interior and _overview_mode:
		desired_focus = OVERVIEW_FOCUS
		desired_dist = OVERVIEW_DISTANCE
		desired_pitch = OVERVIEW_PITCH_DEG
		desired_yaw = OVERVIEW_YAW_DEG
		desired_fov = OVERVIEW_FOV
	else:
		desired_focus = p_pos + CAM_FOCUS_OFFSET

	var immediate := (not _cam_initialized or delta >= 0.99)
	if immediate:
		_cam_focus_cur = desired_focus
		_cam_dist_cur = desired_dist
		_cam_pitch_cur = desired_pitch
		_cam_yaw_cur = desired_yaw
		_cam_fov_cur = desired_fov
		_cam_initialized = true
	else:
		var t := 1.0 - exp(-CAM_DAMP_SPEED * delta)
		_cam_focus_cur = _cam_focus_cur.lerp(desired_focus, t)
		_cam_dist_cur = lerpf(_cam_dist_cur, desired_dist, t)
		_cam_pitch_cur = lerpf(_cam_pitch_cur, desired_pitch, t)
		var yaw_cur_r := deg_to_rad(_cam_yaw_cur)
		var yaw_des_r := deg_to_rad(desired_yaw)
		_cam_yaw_cur = wrapf(rad_to_deg(lerp_angle(yaw_cur_r, yaw_des_r, t)), -180.0, 180.0)
		_cam_fov_cur = lerpf(_cam_fov_cur, desired_fov, t)

	follow_cam.fov = _cam_fov_cur
	follow_cam.global_position = _cam_focus_cur + _compute_camera_offset(_cam_pitch_cur, _cam_yaw_cur, _cam_dist_cur)
	follow_cam.look_at(_cam_focus_cur, Vector3.UP)

	if _in_interior:
		if not _interior_warmup_active:
			_update_interior_floor_slicing(false)
			_update_interior_cutaway_walls()
	elif not _overview_mode:
		_update_outdoor_occlusion_fade(delta)

	if _env_rig != null:
		var dof_tgt := OVERVIEW_FOCUS if (_overview_mode and not _in_interior) else (p_pos + Vector3(0.0, 1.05, 0.0))
		_env_rig.update_dof_focus(follow_cam, dof_tgt)


func _update_interior_cutaway_walls() -> void:
	if not _in_interior or _active_cutaway_walls.is_empty():
		return
	var visible_floors := {}
	for fl in _active_floor_layers:
		var vroot := fl.get("visual_root", null) as Node3D
		if vroot == null or not is_instance_valid(vroot) or vroot.visible:
			visible_floors[str(fl.get("floor_id", ""))] = true

	var cam_from_focus_xz := Vector2.ZERO
	if follow_cam != null:
		cam_from_focus_xz = Vector2(
			follow_cam.global_position.x - _cam_focus_cur.x,
			follow_cam.global_position.z - _cam_focus_cur.z
		)
	if cam_from_focus_xz.length_squared() < 0.0001:
		var yrad := deg_to_rad(_cam_yaw_cur)
		cam_from_focus_xz = Vector2(sin(yrad), cos(yrad))
	else:
		cam_from_focus_xz = cam_from_focus_xz.normalized()

	for cw in _active_cutaway_walls:
		var fid := str(cw.get("floor_id", ""))
		if not visible_floors.is_empty() and not fid.is_empty() and not visible_floors.has(fid):
			continue
		var node := cw.get("node", null) as Node3D
		if node == null or not is_instance_valid(node):
			continue
		var out_dir := cw.get("outward_dir", Vector2.ZERO) as Vector2
		if out_dir.length_squared() > 0.0001:
			out_dir = out_dir.normalized()
		node.visible = (out_dir.dot(cam_from_focus_xz) <= CUTAWAY_HIDE_DOT_THRESHOLD)


func _find_town_landmark_pos(kind: String, id_key: String, fallback: Vector3) -> Vector3:
	if _town_builder == null:
		return fallback
	if kind == "door":
		for d in _town_builder.interior_doors:
			if str(d.get("interior_id", "")) == id_key:
				return d.get("door_pos", fallback) as Vector3
	elif kind == "workshop":
		for w in _town_builder.open_workshops:
			if str(w.get("id", "")) == id_key:
				return w.get("pos", fallback) as Vector3
	return fallback


func _apply_qa_preset_camera(delta: float) -> void:
	var target_focus := _cam_focus_cur
	var target_pitch := -28.0
	var target_yaw := -10.0
	var target_dist := 22.0
	var target_fov := 38.0
	var dof_target := _get_player_smooth_pos() + Vector3(0.0, 1.0, 0.0)

	match _qa_camera_preset:
		"overview":
			target_focus = OVERVIEW_FOCUS
			target_pitch = OVERVIEW_PITCH_DEG
			target_yaw = OVERVIEW_YAW_DEG
			target_dist = OVERVIEW_DISTANCE
			target_fov = OVERVIEW_FOV
			dof_target = OVERVIEW_FOCUS
		"fountain":
			var fp := _town_builder.fountain_world_pos if _town_builder != null else Vector3(0.4, 2.8, 1.2)
			target_focus = fp + Vector3(0.0, 1.8, 0.0)
			dof_target = fp + Vector3(0.0, 0.6, 0.0)
		"clock_tower":
			var dp := _find_town_landmark_pos("door", "clock_tower_gears", Vector3(11.0, 2.8, -10.0))
			target_focus = dp + Vector3(0.0, 4.5, 0.0)
			dof_target = dp + Vector3(0.0, 4.0, 0.0)
		"bakery":
			var wp := _find_town_landmark_pos("workshop", "open_bakery_courtyard", Vector3(20.0, 0.0, 24.0))
			target_focus = wp + Vector3(0.0, 1.8, 0.0)
			dof_target = wp + Vector3(0.0, 0.8, 0.0)
		"tavern":
			var tp := _find_town_landmark_pos("door", "tavern_inn", Vector3(-16.0, 2.8, 16.0))
			target_focus = tp + Vector3(0.0, 2.0, 0.0)
			dof_target = tp + Vector3(0.0, 0.8, 0.0)
		"forge":
			var fgp := _find_town_landmark_pos("workshop", "open_blacksmith_forge", Vector3(-14.0, 0.0, 26.0))
			target_focus = fgp + Vector3(0.0, 1.8, 0.0)
			dof_target = fgp + Vector3(0.0, 0.8, 0.0)
		"waterfall":
			var wfp := _town_builder.waterfall_spray_pos if _town_builder != null else Vector3(-28.0, 0.5, 0.0)
			target_focus = wfp + Vector3(0.0, 1.6, 0.0)
			dof_target = wfp + Vector3(0.0, 0.8, 0.0)
		"knights_library":
			var kp := _find_town_landmark_pos("door", "knights_library_hq", Vector3(-28.0, 2.8, -14.0))
			target_focus = kp + Vector3(0.0, 2.6, 0.0)
			dof_target = kp + Vector3(0.0, 1.2, 0.0)
		"observatory":
			var op := _find_town_landmark_pos("door", "item_alchemy_shop", Vector3(28.0, 5.0, -4.0))
			target_focus = op + Vector3(0.0, 2.8, 0.0)
			dof_target = op + Vector3(0.0, 1.2, 0.0)
		"cathedral":
			var cp := _find_town_landmark_pos("door", "grand_cathedral", Vector3(9.5, 16.0, -32.5))
			target_focus = cp + Vector3(0.0, 4.8, 0.0)
			target_pitch = -22.0
			target_dist = 28.0
			dof_target = cp + Vector3(0.0, 3.0, 0.0)
		"guild":
			var gp := _find_town_landmark_pos("door", "adventurer_guild_hq", Vector3(43.0, 10.0, -0.5))
			target_focus = gp + Vector3(0.0, 2.5, 0.0)
			dof_target = gp + Vector3(0.0, 1.0, 0.0)
		"manor":
			var mp := _find_town_landmark_pos("door", "manor_clocktower", Vector3(-43.0, 10.0, -2.5))
			target_focus = mp + Vector3(0.0, 2.5, 0.0)
			dof_target = mp + Vector3(0.0, 1.0, 0.0)
		"north_gate":
			target_focus = Vector3(0.0, 2.4, -50.0)
			dof_target = Vector3(0.0, 1.0, -51.0)
		"wheat_valley":
			target_focus = Vector3(0.0, 2.2, -72.0)
			dof_target = Vector3(0.0, 0.8, -72.0)
		"windmill_close", "windmill_peak":
			var wm := _town_builder.windmill_blades_all[0].global_position if (_town_builder != null and not _town_builder.windmill_blades_all.is_empty()) else Vector3(-22.0, 12.0, -28.0)
			target_focus = wm
			target_pitch = -18.0
			target_dist = 18.0
			dof_target = wm
		_:
			_qa_camera_preset = "follow"
			_update_follow_camera(delta)
			return

	_cam_focus_cur = target_focus
	_cam_pitch_cur = target_pitch
	_cam_yaw_cur = target_yaw
	_cam_dist_cur = target_dist
	_cam_fov_cur = target_fov
	follow_cam.fov = target_fov
	follow_cam.global_position = target_focus + _compute_camera_offset(target_pitch, target_yaw, target_dist)
	follow_cam.look_at(target_focus, Vector3.UP)

	if _env_rig != null:
		_env_rig.set_camera_overview_mode(_qa_camera_preset == "overview")
		_env_rig.update_dof_focus(follow_cam, dof_target)


func _update_footsteps(delta: float, horiz_speed: float, running: bool) -> void:
	if _move_state == MoveState.GROUND and player.is_on_floor() and horiz_speed > 0.45:
		var interval := clampf(1.36 / horiz_speed, 0.22, 0.40)
		if not _was_moving:
			_footstep_timer = interval * 0.55
		_footstep_timer -= delta
		if _footstep_timer <= 0.0:
			_footstep_timer = interval
			_footstep_toggle = not _footstep_toggle
			var key := "footstep_stone_1" if _footstep_toggle else "footstep_stone_2"
			if _in_interior and str(_current_interior_meta.get("floor_sfx", "wood")) == "wood":
				key = "footstep_wood"
			_play_town_sfx(key, 0.05, -2.0 if running else -5.0)
		_was_moving = true
	else:
		_was_moving = false
		_footstep_timer = 0.0


func _compute_zone_name(pos: Vector3) -> String:
	if _town_builder != null and _town_builder.has_method("compute_zone_name"):
		return str(_town_builder.call("compute_zone_name", pos))
	if pos.z <= -54.0:
		return "镇北麦田风车谷"
	if pos.z >= 54.0:
		return "南郊迎宾商道"
	if pos.y >= 6.8:
		return "西北风车峰丘与城主高台"
	if pos.y >= 5.2:
		return "上城大圣堂圣台"
	if pos.y >= 2.2:
		return "中央扇形喷泉广场"
	return "下城运河与集市"


func _refresh_zone_plaque(force: bool = false) -> void:
	if _zone_title_lbl == null or player == null:
		return
	var zname := ""
	if _in_interior:
		var dname := str(_current_interior_meta.get("display_name", _current_interior_door.get("display_name", "室内")))
		zname = "%s（室内）" % dname
	else:
		zname = _compute_zone_name(player.global_position)
	if not force and zname == _last_zone_name:
		return
	_last_zone_name = zname
	_zone_title_lbl.text = "晨风镇 · %s" % zname


func set_time_of_day(mode: String) -> void:
	if _env_rig != null and _env_rig.has_method("set_time_of_day"):
		_env_rig.set_time_of_day(mode)
	_refresh_status_text()


func get_time_of_day() -> String:
	if _env_rig != null and _env_rig.has_method("get_time_of_day"):
		return _env_rig.get_time_of_day()
	return "day"


func cycle_time_of_day() -> String:
	var cur := get_time_of_day()
	var nxt := "dusk" if cur == "day" else ("night" if cur == "dusk" else "day")
	set_time_of_day(nxt)
	return nxt


func _refresh_status_text() -> void:
	if _status_lbl == null:
		return
	if _in_interior:
		var dname := str(_current_interior_meta.get("display_name", _current_interior_door.get("display_name", "室内")))
		_status_lbl.text = "室内探索 · %s · 按 [F] 与NPC/工坊/楼梯/门交互" % dname
		return
	var weather_tag := " · [灰雪暮色]" if (_env_rig != null and _env_rig.is_ash_snow_mode()) else ""
	var tod := get_time_of_day()
	var time_tag := " · [黄昏]" if tod == "dusk" else (" · [夜晚]" if tod == "night" else "")
	var env_tag := weather_tag + time_tag
	if GameState.story_mode:
		match GameState.prologue_stage:
			"p0_s01_morris":
				_status_lbl.text = "目标：与风铃喷泉旁的镇长莫里斯交谈" + env_tag
			"p0_s01_mia":
				_status_lbl.text = "目标：前往东南面包庭院找米娅领取补给" + env_tag
			"p0_s02_north_gate":
				_status_lbl.text = "目标：前往正北城门内坪，与巴隆和莉娜汇合" + env_tag
			"p0_s03_grassland":
				_status_lbl.text = "自由探镇：穿过北门可漫步城北麦田谷地" + env_tag
			"slice_free_roam", "prologue_cleared":
				_status_lbl.text = "自由漫步 · 蒙德山城、5 处街头作坊与 6 座殿堂已开放" + env_tag
			_:
				_status_lbl.text = "探索晨风镇立体山城、开放街头作坊与殿堂" + env_tag
		return
	_status_lbl.text = "自由探镇 · 欢迎漫步晨风镇立体山城、街头作坊与 6 座殿堂" + env_tag


# ---------------------------------------------------------------------------
# NPC Interaction, Polite Step-Back (>= 1.35m) & Prologue DialogueRunner
# ---------------------------------------------------------------------------
func _is_npc_interactable_now(npc_id: String) -> bool:
	if npc_id in ["morris", "mia", "baron", "lina"]:
		return true
	for rec in _outdoor_npc_records:
		if str(rec.get("id", "")) == npc_id:
			return true
	for inpc in _active_interior_npcs:
		if str(inpc.get("id", "")) == npc_id:
			return true
	return false


func _update_nearby_npc() -> void:
	_update_nearby_interactables()


func _find_nearby_lift(radius_margin: float = 0.0, target_stop_override: int = -1) -> Dictionary:
	if player == null:
		return {}
	var lifts: Array = []
	if _in_interior:
		lifts = _current_interior_meta.get("interactive_lifts", []) as Array
	elif _town_builder != null:
		lifts = _town_builder.get_outdoor_lifts()
	if lifts.is_empty():
		return {}

	var p_pos := player.global_position
	var p_xz := Vector2(p_pos.x, p_pos.z)
	var best: Dictionary = {}
	var best_dist := INF
	for l_var in lifts:
		if not (l_var is Dictionary):
			continue
		var ld := l_var as Dictionary
		var lid := str(ld.get("id", "lift"))
		var trig_r := float(ld.get("trigger_radius", LIFT_DEFAULT_RADIUS_M)) + radius_margin
		var base_w: Vector3 = ld.get("world_pos", ld.get("pos", Vector3.ZERO)) as Vector3
		var db := p_xz.distance_to(Vector2(base_w.x, base_w.z))
		if db > trig_r:
			continue

		var stops_y: Array = ld.get("stops_y", []) as Array
		if stops_y.is_empty():
			var bot_w := ld.get("pad_bottom_world", INTERIOR_STAGE_ORIGIN + (ld.get("pad_bottom_local", Vector3.ZERO) as Vector3)) as Vector3
			var top_w := ld.get("pad_top_world", INTERIOR_STAGE_ORIGIN + (ld.get("pad_top_local", Vector3(0.0, 6.40, 0.0)) as Vector3)) as Vector3
			stops_y = [bot_w.y, top_w.y]
		else:
			var converted: Array = []
			for sy_v in stops_y:
				var sy := float(sy_v)
				if _in_interior:
					sy += INTERIOR_STAGE_ORIGIN.y
				converted.append(sy)
			stops_y = converted
		if _in_interior and ld.has("stops_world"):
			var sw_arr: Array = ld.get("stops_world", []) as Array
			if not sw_arr.is_empty():
				var sw_y: Array = []
				for wp in sw_arr:
					sw_y.append((wp as Vector3).y)
				stops_y = sw_y

		var cur_idx := -1
		var best_y_diff := INF
		for si in range(stops_y.size()):
			var dy := absf(p_pos.y - float(stops_y[si]))
			if dy <= 1.35 and dy < best_y_diff:
				best_y_diff = dy
				cur_idx = si
		if cur_idx < 0:
			continue

		var next_idx := target_stop_override
		if next_idx < 0 or next_idx >= stops_y.size() or next_idx == cur_idx:
			var cur_dir := int(_lift_dirs.get(lid, 1))
			if cur_idx <= 0:
				cur_dir = 1
			elif cur_idx >= stops_y.size() - 1:
				cur_dir = -1
			next_idx = clampi(cur_idx + cur_dir, 0, stops_y.size() - 1)
			if next_idx == cur_idx and stops_y.size() >= 2:
				next_idx = 0 if cur_idx > 0 else 1

		if db < best_dist:
			best_dist = db
			var target_y := float(stops_y[next_idx])
			var stop_labels: Array = ld.get("stop_labels", []) as Array
			var target_label := str(stop_labels[next_idx]) if next_idx < stop_labels.size() else ""
			if target_label.is_empty() and _in_interior:
				var local_ty := target_y - INTERIOR_STAGE_ORIGIN.y
				for fl in _active_floor_layers:
					if absf(float(fl.get("y_base", 0.0)) - local_ty) < 0.35:
						target_label = str(fl.get("floor_label", ""))
						break
			if target_label.is_empty():
				target_label = "%.1fm" % target_y
			best = {
				"id": lid,
				"lift": ld,
				"cur_idx": cur_idx,
				"next_idx": next_idx,
				"direction": "up" if next_idx > cur_idx else "down",
				"start_pad": Vector3(base_w.x, float(stops_y[cur_idx]), base_w.z),
				"target_pos": Vector3(base_w.x, target_y, base_w.z),
				"target_label": target_label,
				"platform_node": ld.get("platform_node", null),
			}
	return best


func _find_nearest_chest() -> Dictionary:
	if player == null:
		return {}
	var p_pos := player.global_position
	var p_xz := Vector2(p_pos.x, p_pos.z)
	var list: Array = []
	if _in_interior:
		list = _current_interior_meta.get("indoor_chests", []) as Array
	elif _town_builder != null:
		list = _town_builder.get_outdoor_chests()
	var gs := get_node_or_null("/root/GameState")
	var best: Dictionary = {}
	var best_d := CHEST_INTERACT_RANGE_M
	for ch_v in list:
		if not (ch_v is Dictionary):
			continue
		var chd := ch_v as Dictionary
		var cid := str(chd.get("id", ""))
		if gs != null and gs.has_method("is_chest_opened") and bool(gs.call("is_chest_opened", cid)):
			continue
		var cpos: Vector3 = chd.get("world_pos", chd.get("pos", Vector3.ZERO)) as Vector3
		if absf(p_pos.y - cpos.y) > 1.50:
			continue
		var dist := p_xz.distance_to(Vector2(cpos.x, cpos.z))
		if dist <= best_d:
			best_d = dist
			best = chd
	return best


func _find_nearest_lever() -> Dictionary:
	if not _in_interior or player == null:
		return {}
	var p_pos := player.global_position
	var p_xz := Vector2(p_pos.x, p_pos.z)
	var list: Array = _current_interior_meta.get("indoor_levers", []) as Array
	var best: Dictionary = {}
	var best_d := LEVER_INTERACT_RANGE_M
	for lv_v in list:
		if not (lv_v is Dictionary):
			continue
		var lvd := lv_v as Dictionary
		var lpos: Vector3 = lvd.get("world_pos", INTERIOR_STAGE_ORIGIN + (lvd.get("pos_local", Vector3.ZERO) as Vector3)) as Vector3
		if absf(p_pos.y - lpos.y) > 1.50:
			continue
		var dist := p_xz.distance_to(Vector2(lpos.x, lpos.z))
		if dist <= best_d:
			best_d = dist
			best = lvd
	return best


func _find_nearest_service_point() -> Dictionary:
	if not _in_interior or player == null:
		return {}
	var p_pos := player.global_position
	var p_xz := Vector2(p_pos.x, p_pos.z)
	var list: Array = _current_interior_meta.get("service_points", []) as Array
	var best: Dictionary = {}
	var best_d := INF
	for sv_v in list:
		if not (sv_v is Dictionary):
			continue
		var svd := sv_v as Dictionary
		var spos: Vector3 = svd.get("world_pos", INTERIOR_STAGE_ORIGIN + (svd.get("pos_local", Vector3.ZERO) as Vector3)) as Vector3
		if absf(p_pos.y - spos.y) > 1.50:
			continue
		var r_limit := float(svd.get("trigger_radius", SERVICE_INTERACT_RANGE_M))
		var dist := p_xz.distance_to(Vector2(spos.x, spos.z))
		if dist <= r_limit and dist < best_d:
			best_d = dist
			best = svd
	return best


func _find_nearest_seat() -> Dictionary:
	if player == null:
		return {}
	var p_pos := player.global_position
	var p_xz := Vector2(p_pos.x, p_pos.z)
	var list: Array = []
	if _in_interior:
		list = _current_interior_meta.get("indoor_seats", []) as Array
	elif _town_builder != null:
		list = _town_builder.get_interactive_seats()
	var best: Dictionary = {}
	var best_d := SEAT_INTERACT_RANGE_M
	for st_v in list:
		if not (st_v is Dictionary):
			continue
		var std := st_v as Dictionary
		var spos: Vector3 = std.get("sit_pos", std.get("world_pos", std.get("pos", Vector3.ZERO))) as Vector3
		if absf(p_pos.y - spos.y) > 1.40:
			continue
		var dist := p_xz.distance_to(Vector2(spos.x, spos.z))
		if dist <= best_d:
			best_d = dist
			best = std
	return best


func _clear_nearby_interactables() -> void:
	_nearby_npc = {}
	_nearby_door = {}
	_nearby_workshop = {}
	_nearby_exit = false
	_nearby_lift = {}
	_nearby_chest = {}
	_nearby_lever = {}
	_nearby_service = {}
	_nearby_seat = {}
	_nearby_inspect = {}


func _update_nearby_interactables() -> void:
	if (
		player == null
		or _interior_transitioning
		or _inspect_popup_open
		or _lift_anim_active
		or _is_any_dialogue_active()
		or _title_active
		or _exit_triggered
		or _is_audio_overlay_open()
		or _is_shop_menu_open()
		or _is_cg_visible()
	):
		_clear_nearby_interactables()
		if _prompt_panel != null:
			_prompt_panel.visible = false
		return

	_clear_nearby_interactables()
	var p_pos := player.global_position
	var p_xz := Vector2(p_pos.x, p_pos.z)

	if _in_interior:
		# 1. Exit door
		var exit_pos: Vector3 = _current_interior_meta.get("exit_world_pos", INTERIOR_STAGE_ORIGIN) as Vector3
		var exit_dist := p_xz.distance_to(Vector2(exit_pos.x, exit_pos.z))
		if exit_dist <= EXIT_INTERACT_RANGE_M and absf(p_pos.y - exit_pos.y) <= 0.95:
			_nearby_exit = true
			if _prompt_panel != null and _prompt_lbl != null:
				_prompt_lbl.text = "[F] 返回晨风镇"
				_prompt_panel.visible = true
			return

		# 2. Multi-stop indoor lift
		var lift_hit := _find_nearby_lift(0.0)
		if not lift_hit.is_empty():
			_nearby_lift = lift_hit
			if _prompt_panel != null and _prompt_lbl != null:
				_prompt_lbl.text = "[F] 搭乘风场升降台 · 前往 %s" % str(lift_hit.get("target_label", "下层"))
				_prompt_panel.visible = true
			return

		# 3. Chests
		var chest_hit := _find_nearest_chest()
		if not chest_hit.is_empty():
			_nearby_chest = chest_hit
			if _prompt_panel != null and _prompt_lbl != null:
				_prompt_lbl.text = "[F] 开启宝箱 · %s" % str(chest_hit.get("title", "宝箱"))
				_prompt_panel.visible = true
			return

		# 4. Levers
		var lever_hit := _find_nearest_lever()
		if not lever_hit.is_empty():
			_nearby_lever = lever_hit
			if _prompt_panel != null and _prompt_lbl != null:
				_prompt_lbl.text = str(lever_hit.get("label", "[F] 拉动机关"))
				_prompt_panel.visible = true
			return

		# 5. Functional Service Points (6 Shops / Services)
		var svc_hit := _find_nearest_service_point()
		if not svc_hit.is_empty():
			_nearby_service = svc_hit
			if _prompt_panel != null and _prompt_lbl != null:
				var slbl := str(svc_hit.get("label", "[F] 商店服务"))
				_prompt_lbl.text = slbl if slbl.begins_with("[F]") else ("[F] " + slbl)
				_prompt_panel.visible = true
			return

		# 6. Indoor Living NPCs
		var best_inpc: Dictionary = {}
		var best_inpc_dist := LIVING_NPC_INTERACT_RANGE_M
		for inpc in _active_interior_npcs:
			var nnode := inpc.get("node") as Node3D
			if nnode == null or not is_instance_valid(nnode) or not nnode.visible:
				continue
			if absf(p_pos.y - nnode.global_position.y) > 1.25:
				continue
			var d_in := p_pos.distance_to(nnode.global_position)
			if d_in < best_inpc_dist:
				best_inpc_dist = d_in
				best_inpc = inpc
		if not best_inpc.is_empty():
			_nearby_npc = best_inpc
			if _prompt_panel != null and _prompt_lbl != null:
				_prompt_lbl.text = "[F] 交谈 · %s" % str(best_inpc.get("name", ""))
				_prompt_panel.visible = true
			return

		# 7. Rest Seats
		var seat_hit := _find_nearest_seat()
		if not seat_hit.is_empty():
			_nearby_seat = seat_hit
			if _prompt_panel != null and _prompt_lbl != null:
				_prompt_lbl.text = "[F] 起身" if _is_sitting else str(seat_hit.get("label", "[F] 坐下歇息"))
				_prompt_panel.visible = true
			return

		# 8. Inspect Points
		var best_ip: Dictionary = {}
		var best_ip_dist := INSPECT_INTERACT_RANGE_M
		for ip_var in (_current_interior_meta.get("inspect_points", []) as Array):
			if not (ip_var is Dictionary):
				continue
			var ipd := ip_var as Dictionary
			var ip_pos: Vector3 = ipd.get("world_pos", INTERIOR_STAGE_ORIGIN) as Vector3
			if absf(p_pos.y - ip_pos.y) > 0.95:
				continue
			var d_ip := p_xz.distance_to(Vector2(ip_pos.x, ip_pos.z))
			if d_ip < best_ip_dist:
				best_ip_dist = d_ip
				best_ip = ipd
		_nearby_inspect = best_ip
		if _prompt_panel != null and _prompt_lbl != null:
			if not best_ip.is_empty():
				_prompt_lbl.text = "[F] 调查 · %s" % str(best_ip.get("title", "物件"))
				_prompt_panel.visible = true
			elif _is_sitting:
				_prompt_lbl.text = "[WASD/F] 起身站立"
				_prompt_panel.visible = true
			else:
				_prompt_panel.visible = false
		return

	# === OUTDOORS PRIORITY CHAIN ===
	# 1. Story NPCs (protects P0_S01 Morris, P0_S01 Mia near bakery, P0_S02 Baron/Lina)
	var best_story_npc: Dictionary = {}
	var best_story_dist := INTERACT_RANGE_M
	var best_living_npc: Dictionary = {}
	var best_living_dist := LIVING_NPC_INTERACT_RANGE_M
	for rec in _npc_records:
		var nnode := rec.get("node") as Node3D
		if nnode == null or not is_instance_valid(nnode) or not nnode.visible:
			continue
		var d := player.global_position.distance_to(nnode.global_position)
		if bool(rec.get("is_story_npc", false)):
			if d < best_story_dist:
				best_story_dist = d
				best_story_npc = rec
		elif bool(rec.get("is_living_npc", false)):
			if d < best_living_dist:
				best_living_dist = d
				best_living_npc = rec

	if not best_story_npc.is_empty():
		_nearby_npc = best_story_npc
		if _prompt_panel != null and _prompt_lbl != null:
			_prompt_lbl.text = "[F] 交谈 · %s" % str(best_story_npc.get("name", ""))
			_prompt_panel.visible = true
		return

	# 2. Functional Doors (6 halls)
	var best_door: Dictionary = {}
	var best_door_dist := DOOR_INTERACT_RANGE_M
	if _town_builder != null:
		for door_rec in _town_builder.interior_doors:
			var dpos: Vector3 = door_rec.get("door_pos", Vector3.ZERO) as Vector3
			if absf(p_pos.y - dpos.y) > 1.15:
				continue
			var dd := p_xz.distance_to(Vector2(dpos.x, dpos.z))
			if dd < best_door_dist:
				best_door_dist = dd
				best_door = door_rec
	if not best_door.is_empty():
		_nearby_door = best_door
		if _prompt_panel != null and _prompt_lbl != null:
			_prompt_lbl.text = "[F] 进入 · %s" % str(best_door.get("display_name", "室内"))
			_prompt_panel.visible = true
		return

	# 3. Outdoor Multi-Stop Wind Lifts
	var out_lift_hit := _find_nearby_lift(0.0)
	if not out_lift_hit.is_empty():
		_nearby_lift = out_lift_hit
		if _prompt_panel != null and _prompt_lbl != null:
			_prompt_lbl.text = "[F] 乘坐风场升降梯 · 前往 %s" % str(out_lift_hit.get("target_label", "下层"))
			_prompt_panel.visible = true
		return

	# 4. Outdoor Treasure Chests
	var out_chest := _find_nearest_chest()
	if not out_chest.is_empty():
		_nearby_chest = out_chest
		if _prompt_panel != null and _prompt_lbl != null:
			_prompt_lbl.text = "[F] 开启宝箱 · %s" % str(out_chest.get("title", "宝箱"))
			_prompt_panel.visible = true
		return

	# 5. Outdoor Rest Benches
	var out_seat := _find_nearest_seat()
	if not out_seat.is_empty():
		_nearby_seat = out_seat
		if _prompt_panel != null and _prompt_lbl != null:
			_prompt_lbl.text = "[F] 起身" if _is_sitting else "[F] 坐下歇息 · %s" % str(out_seat.get("label", "观景长椅"))
			_prompt_panel.visible = true
		return

	# 6. Open Street Workshops & Living Townspeople
	var best_ws: Dictionary = {}
	var best_ws_dist := WORKSHOP_INTERACT_RANGE_M
	if _town_builder != null:
		for ws_rec in _town_builder.open_workshops:
			var wpos: Vector3 = ws_rec.get("inspect_pos", ws_rec.get("pos", Vector3.ZERO)) as Vector3
			if absf(p_pos.y - wpos.y) > 1.15:
				continue
			var wd := p_xz.distance_to(Vector2(wpos.x, wpos.z))
			if wd < best_ws_dist:
				best_ws_dist = wd
				best_ws = ws_rec

	var chosen_kind := ""
	var chosen_score := 9999.0
	if not best_living_npc.is_empty():
		chosen_kind = "living_npc"
		chosen_score = best_living_dist
	if not best_ws.is_empty() and (best_ws_dist - 0.85) <= chosen_score:
		chosen_kind = "workshop"
		chosen_score = best_ws_dist - 0.85

	_nearby_npc = best_living_npc if chosen_kind == "living_npc" else {}
	_nearby_workshop = best_ws if chosen_kind == "workshop" else {}

	if _prompt_panel != null and _prompt_lbl != null:
		if chosen_kind == "workshop":
			_prompt_lbl.text = "[F] 参观 · %s" % str(best_ws.get("title", "街头作坊"))
			_prompt_panel.visible = true
		elif chosen_kind == "living_npc":
			_prompt_lbl.text = "[F] 闲聊 · %s" % str(best_living_npc.get("name", ""))
			_prompt_panel.visible = true
		elif _is_sitting:
			_prompt_lbl.text = "[WASD/F] 起身站立"
			_prompt_panel.visible = true
		elif absf(p_pos.x) <= 6.0 and p_pos.z <= -71.0 and p_pos.z >= -75.5 and not _allow_legacy_battle:
			_prompt_lbl.text = "镇北荒野路牌 · 前方通往北境高地牧场与石砌哨所"
			_prompt_panel.visible = true
		else:
			_prompt_panel.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if _title_active or _is_audio_overlay_open() or _is_shop_menu_open() or _exit_triggered or _interior_transitioning:
		return

	if event is InputEventMouseButton:
		var mb_cam := event as InputEventMouseButton
		if mb_cam.pressed and not _is_cg_visible() and not _inspect_popup_open and not _is_any_dialogue_active():
			if mb_cam.button_index == MOUSE_BUTTON_WHEEL_UP:
				_adjust_camera_zoom(-1.20)
				get_viewport().set_input_as_handled()
				return
			elif mb_cam.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_adjust_camera_zoom(1.20)
				get_viewport().set_input_as_handled()
				return

	if event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo:
			if kev.keycode == KEY_M or kev.keycode == KEY_F10:
				_toggle_audio_settings_overlay()
				get_viewport().set_input_as_handled()
				return
			if not _is_cg_visible() and not _inspect_popup_open and not _is_any_dialogue_active():
				if kev.keycode == KEY_Q:
					rotate_camera_step(-1)
					get_viewport().set_input_as_handled()
					return
				if kev.keycode == KEY_E:
					rotate_camera_step(1)
					get_viewport().set_input_as_handled()
					return
				if kev.keycode == KEY_R or kev.keycode == KEY_C:
					reset_camera_view()
					get_viewport().set_input_as_handled()
					return
				if kev.keycode == KEY_V and not _in_interior:
					toggle_camera_overview()
					get_viewport().set_input_as_handled()
					return
				if kev.keycode == KEY_N and not _in_interior:
					cycle_time_of_day()
					get_viewport().set_input_as_handled()
					return
			if not _is_cg_visible():
				if kev.keycode == KEY_TAB:
					toggle_minimap()
					get_viewport().set_input_as_handled()
					return
				if kev.keycode == KEY_F9:
					toggle_ash_snow()
					get_viewport().set_input_as_handled()
					return

	if _inspect_popup_open:
		if Engine.get_process_frames() == _inspect_popup_opened_frame:
			return
		var close_pressed := false
		if event is InputEventKey:
			var kev_close := event as InputEventKey
			if kev_close.pressed and not kev_close.echo and kev_close.keycode in [KEY_F, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
				close_pressed = true
		elif event is InputEventMouseButton:
			var mb_close := event as InputEventMouseButton
			if mb_close.pressed and mb_close.button_index == MOUSE_BUTTON_LEFT:
				close_pressed = true
		if close_pressed:
			dismiss_inspect_popup()
			get_viewport().set_input_as_handled()
		return

	if _is_story_dialogue_active():
		return

	if _dialogue_active:
		if Engine.get_process_frames() == _dialogue_opened_frame:
			return
		var pressed_confirm := false
		if event is InputEventKey:
			var kev2 := event as InputEventKey
			if kev2.pressed and not kev2.echo and kev2.keycode in [KEY_F, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
				pressed_confirm = true
		elif event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				pressed_confirm = true
		if pressed_confirm:
			advance_dialogue()
			get_viewport().set_input_as_handled()
		return

	if _lift_anim_active:
		return

	if event is InputEventKey:
		var kev3 := event as InputEventKey
		if kev3.pressed and not kev3.echo:
			if kev3.keycode == KEY_SPACE:
				_handle_space_maneuver()
				get_viewport().set_input_as_handled()
				return
			if kev3.keycode in [KEY_F, KEY_ENTER, KEY_KP_ENTER]:
				if _story_interact_cooldown > 0.0:
					return
				if (
					_is_sitting
					or not _nearby_npc.is_empty()
					or not _nearby_door.is_empty()
					or not _nearby_workshop.is_empty()
					or _nearby_exit
					or not _nearby_lift.is_empty()
					or not _nearby_chest.is_empty()
					or not _nearby_lever.is_empty()
					or not _nearby_service.is_empty()
					or not _nearby_seat.is_empty()
					or not _nearby_inspect.is_empty()
				):
					trigger_interact()
					get_viewport().set_input_as_handled()


func _get_default_cam_dist() -> float:
	if _in_interior:
		var rec := float(_current_interior_meta.get("recommended_cam_dist", INTERIOR_CAM_DIST_DEFAULT))
		return clampf(rec, INTERIOR_CAM_MIN_DIST, INTERIOR_CAM_MAX_DIST)
	return OUTDOOR_CAM_DIST_DEFAULT


func _clamp_cam_dist(dist: float) -> float:
	if _in_interior:
		return clampf(dist, INTERIOR_CAM_MIN_DIST, INTERIOR_CAM_MAX_DIST)
	return clampf(dist, OUTDOOR_CAM_MIN_DIST, OUTDOOR_CAM_MAX_DIST)


func _adjust_camera_zoom(delta_dist: float) -> void:
	if not _in_interior and _overview_mode:
		_overview_mode = false
		if _env_rig != null:
			_env_rig.set_camera_overview_mode(false)
	_qa_camera_preset = "follow"
	_free_dist = _clamp_cam_dist(_free_dist + delta_dist)
	_free_pitch_deg = CAM_FIXED_PITCH_DEG
	_free_fov = CAM_FIXED_FOV
	_cam_preset = "topdown_38"


func rotate_camera_step(dir_sign: int = 1) -> Dictionary:
	var step_sign := 1 if dir_sign > 0 else (-1 if dir_sign < 0 else 0)
	if step_sign == 0:
		return get_camera_state()
	_qa_camera_preset = "follow"
	if not _in_interior and _overview_mode:
		_overview_mode = false
		if _env_rig != null:
			_env_rig.set_camera_overview_mode(false)
	_free_yaw_deg = wrapf(_free_yaw_deg + float(step_sign) * CAM_STEP_YAW_DEG, -180.0, 180.0)
	_free_pitch_deg = CAM_FIXED_PITCH_DEG
	_free_fov = CAM_FIXED_FOV
	_cam_preset = "topdown_38"
	_play_town_sfx("cursor_move", 0.02, -4.0)
	return get_camera_state()


func reset_camera_view() -> Dictionary:
	_qa_camera_preset = "follow"
	if not _in_interior and _overview_mode:
		_overview_mode = false
		if _env_rig != null:
			_env_rig.set_camera_overview_mode(false)
	_free_yaw_deg = CAM_YAW_DEFAULT_DEG
	_free_pitch_deg = CAM_FIXED_PITCH_DEG
	_free_fov = CAM_FIXED_FOV
	_free_dist = _get_default_cam_dist()
	_cam_preset = "topdown_38"
	_play_town_sfx("cursor_move", 0.02, -3.5)
	return get_camera_state()


func toggle_camera_preset() -> String:
	reset_camera_view()
	return _cam_preset


func set_camera_preset(_mode_name: String) -> String:
	reset_camera_view()
	return _cam_preset


func set_camera_orbit(yaw_deg: float, _pitch_deg: float, dist: float) -> void:
	_qa_camera_preset = "follow"
	if not _in_interior and _overview_mode:
		_overview_mode = false
		if _env_rig != null:
			_env_rig.set_camera_overview_mode(false)
	_free_yaw_deg = wrapf(yaw_deg, -180.0, 180.0)
	_free_pitch_deg = CAM_FIXED_PITCH_DEG
	_free_dist = _clamp_cam_dist(dist)
	_free_fov = CAM_FIXED_FOV
	_cam_preset = "topdown_38"
	_snap_camera_immediate()


func get_camera_state() -> Dictionary:
	var in_over := _overview_mode and not _in_interior
	return {
		"preset": _cam_preset,
		"qa_camera_preset": _qa_camera_preset,
		"overview_mode": _overview_mode,
		"in_interior": _in_interior,
		"pitch_locked": true,
		"yaw_deg": _free_yaw_deg,
		"target_yaw_deg": OVERVIEW_YAW_DEG if in_over else _free_yaw_deg,
		"pitch_deg": OVERVIEW_PITCH_DEG if in_over else CAM_FIXED_PITCH_DEG,
		"dist": _free_dist,
		"fov": OVERVIEW_FOV if in_over else CAM_FIXED_FOV,
		"target_dist": OVERVIEW_DISTANCE if in_over else _free_dist,
		"target_fov": OVERVIEW_FOV if in_over else CAM_FIXED_FOV,
		"cur_yaw_deg": _cam_yaw_cur,
		"cur_pitch_deg": _cam_pitch_cur,
		"cur_dist": _cam_dist_cur,
		"cur_fov": _cam_fov_cur,
		"spring_length": _cam_dist_cur,
		"clipped_length": _cam_dist_cur,
		"cam_pos": follow_cam.global_position if follow_cam != null else Vector3.ZERO,
		"focus_pos": _cam_focus_cur,
	}


func _handle_space_maneuver() -> void:
	if input_locked or _title_active or _is_audio_overlay_open() or _is_shop_menu_open() or _is_any_dialogue_active() or _inspect_popup_open or _exit_triggered or _lift_anim_active:
		return
	if _is_sitting:
		_stand_up_from_seat()
		return
	match _move_state:
		MoveState.GROUND:
			trigger_jump()
		MoveState.GLIDE:
			_stop_glide_to_air()
		MoveState.JUMP:
			if _air_time >= GLIDE_DEPLOY_MIN_AIR_SEC or _get_ground_clearance() >= GLIDE_DEPLOY_MIN_CLEARANCE:
				if not _in_interior and _stamina > 2.0:
					_enter_glide_state()


func trigger_jump() -> bool:
	if player == null or input_locked or _title_active or _is_shop_menu_open() or _is_any_dialogue_active() or _inspect_popup_open or _lift_anim_active:
		return false
	if _is_sitting:
		_stand_up_from_seat()
	if _move_state != MoveState.GROUND and not player.is_on_floor():
		return false
	_move_state = MoveState.JUMP
	_air_time = 0.0
	player.floor_snap_length = 0.0
	player.velocity.y = JUMP_VELOCITY
	_set_glider_visible(false)
	if _player_anim != null:
		_player_anim.speed_scale = 1.0
	play_player_anim("jump", 0.06, true)
	_play_town_sfx("cursor_move", 0.05, -4.0)
	return true


func _enter_glide_state() -> bool:
	if player == null or _stamina <= 2.0:
		return false
	_glide_start_pos = player.global_position
	_glide_active_flight = true
	_move_state = MoveState.GLIDE
	player.floor_snap_length = 0.0
	if player.velocity.y < GLIDE_MAX_FALL_SPEED:
		player.velocity.y = GLIDE_MAX_FALL_SPEED
	_set_glider_visible(true)
	if _player_anim != null:
		_player_anim.speed_scale = 1.0
	play_player_anim("glide", 0.12)
	_play_town_sfx("cursor_move", 0.02, -3.0)
	return true


func trigger_glide() -> bool:
	if player == null or input_locked or _title_active or _is_any_dialogue_active() or _inspect_popup_open or _lift_anim_active:
		return false
	if _stamina <= 2.0:
		_stamina = STAMINA_MAX
	if _move_state == MoveState.GLIDE:
		return true
	if _move_state == MoveState.GROUND or player.is_on_floor():
		_air_time = GLIDE_DEPLOY_MIN_AIR_SEC
		player.floor_snap_length = 0.0
		player.velocity.y = 2.6
	return _enter_glide_state()


func get_movement_state() -> Dictionary:
	var st_name := "ground"
	match _move_state:
		MoveState.JUMP:
			st_name = "jump"
		MoveState.GLIDE:
			st_name = "glide"
	return {
		"state": st_name,
		"stamina": _stamina,
		"stamina_max": STAMINA_MAX,
		"glider_visible": _glider_node != null and _glider_node.visible,
		"current_anim": _current_anim_name,
		"loaded_clips": _player_anim_clips.keys(),
		"is_on_floor": player.is_on_floor() if player != null else false,
		"velocity": player.velocity if player != null else Vector3.ZERO,
		"climbing_removed": true,
		"lift_active": _lift_anim_active,
	}


func toggle_camera_overview() -> bool:
	if _in_interior:
		return false
	_qa_camera_preset = "follow"
	_overview_mode = not _overview_mode
	if _env_rig != null:
		_env_rig.set_camera_overview_mode(_overview_mode)
	_play_town_sfx("cursor_move", 0.02, -3.0)
	return _overview_mode


func is_overview_camera() -> bool:
	return _overview_mode


func toggle_minimap() -> bool:
	if _minimap_overlay == null:
		return false
	var vis := _minimap_overlay.toggle_minimap()
	_play_town_sfx("cursor_move", 0.02, -3.0)
	return vis


func is_minimap_visible() -> bool:
	return _minimap_overlay != null and _minimap_overlay.is_minimap_visible()


func toggle_ash_snow() -> bool:
	if _env_rig == null:
		return false
	var next_state := not _env_rig.is_ash_snow_mode()
	if next_state:
		_env_rig.play_windmill_stop_and_ash_snow(null, 3.2)
	else:
		_env_rig.set_ash_snow_mode(false)
	_refresh_status_text()
	_play_town_sfx("cursor_move", 0.02, -2.0)
	return next_state


func activate_nearest_lift(target_stop_idx: int = -1) -> bool:
	if player == null or _lift_anim_active or _interior_transitioning or _exit_triggered:
		return false
	if _is_any_dialogue_active() or _inspect_popup_open or _title_active or _is_audio_overlay_open() or _is_shop_menu_open():
		return false
	var lift_hit := _find_nearby_lift(0.25, target_stop_idx)
	if lift_hit.is_empty():
		return false
	var lid := str(lift_hit.get("id", "lift"))
	var cur_idx := int(lift_hit.get("cur_idx", 0))
	var next_idx := int(lift_hit.get("next_idx", cur_idx))
	_lift_dirs[lid] = 1 if next_idx >= cur_idx else -1
	_lift_active_id = lid
	_lift_active_stop_idx = next_idx
	_lift_platform_node = lift_hit.get("platform_node", null) as Node3D

	var start_pad: Vector3 = lift_hit.get("start_pad", player.global_position) as Vector3
	var target_pad: Vector3 = lift_hit.get("target_pos", start_pad) as Vector3
	_lift_anim_active = true
	_lift_elapsed = 0.0
	_lift_duration = LIFT_ANIM_DURATION_SEC
	_lift_start_pos = Vector3(player.global_position.x, start_pad.y, player.global_position.z)
	_lift_target_pos = target_pad
	_lift_platform_start_y = start_pad.y
	_lift_platform_target_y = target_pad.y
	if _lift_platform_node != null and is_instance_valid(_lift_platform_node):
		_lift_platform_node.global_position.y = _lift_platform_start_y

	_clear_nearby_interactables()
	if _prompt_panel != null:
		_prompt_panel.visible = false
	_set_glider_visible(false)
	_move_state = MoveState.JUMP
	player.floor_snap_length = 0.0
	player.velocity = Vector3.ZERO
	_spawn_or_pulse_lift_aura(_lift_start_pos)
	if _player_anim != null:
		_player_anim.speed_scale = 1.0
	play_player_anim("jump", 0.08, false)
	_play_town_sfx("dialogue_pop", 0.04, -1.5)
	return true


func is_lift_active() -> bool:
	return _lift_anim_active


func trigger_interact() -> void:
	if _exit_triggered or _title_active or _is_audio_overlay_open() or _is_shop_menu_open() or _interior_transitioning or _lift_anim_active:
		return
	if _inspect_popup_open:
		if Engine.get_process_frames() != _inspect_popup_opened_frame:
			dismiss_inspect_popup()
		return
	if _is_story_dialogue_active():
		if _dialogue_runner != null and _dialogue_runner.has_method("advance_or_confirm"):
			_dialogue_runner.call("advance_or_confirm")
		return
	if _dialogue_active:
		advance_dialogue()
		return
	if _is_sitting:
		_stand_up_from_seat()
		return
	_update_nearby_interactables()
	if _in_interior:
		if _nearby_exit:
			_start_exit_interior_with_fade()
			return
		if not _nearby_lift.is_empty():
			activate_nearest_lift()
			return
		if not _nearby_chest.is_empty():
			_activate_chest(_nearby_chest)
			return
		if not _nearby_lever.is_empty():
			_activate_lever(_nearby_lever)
			return
		if not _nearby_service.is_empty():
			_activate_service(_nearby_service)
			return
		if not _nearby_npc.is_empty():
			start_dialogue(_nearby_npc)
			return
		if not _nearby_seat.is_empty():
			_sit_on_seat(_nearby_seat)
			return
		if not _nearby_inspect.is_empty():
			_open_inspect_popup(_nearby_inspect)
			return
		return
	if not _nearby_npc.is_empty():
		start_dialogue(_nearby_npc)
		return
	if not _nearby_door.is_empty():
		_start_enter_interior_with_fade(_nearby_door)
		return
	if not _nearby_lift.is_empty():
		activate_nearest_lift()
		return
	if not _nearby_chest.is_empty():
		_activate_chest(_nearby_chest)
		return
	if not _nearby_seat.is_empty():
		_sit_on_seat(_nearby_seat)
		return
	if not _nearby_workshop.is_empty():
		_open_inspect_popup(_nearby_workshop)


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
	_set_glider_visible(false)
	_glide_active_flight = false
	if _move_state == MoveState.GLIDE:
		_move_state = MoveState.GROUND if (player != null and player.is_on_floor()) else MoveState.JUMP
	if _player_anim != null:
		_player_anim.speed_scale = 1.0

	var nid := str(npc_rec.get("id", ""))
	if nid == "morris":
		GameState.talked_morris = true
	elif nid == "mia":
		GameState.talked_mia = true

	if _prompt_panel != null:
		_prompt_panel.visible = false
	_set_main_hud_visible(false)

	var npc_node := npc_rec.get("node") as Node3D
	var npc_rid: RID = npc_rec.get("collider_rid", RID())
	if player == null or npc_node == null:
		_dialogue_starting = false
		_play_town_sfx("dialogue_pop")
		_show_dialogue_line()
		return

	play_player_anim("idle", 0.08)

	var p_xz := Vector2(player.global_position.x, player.global_position.z)
	var n_xz := Vector2(npc_node.global_position.x, npc_node.global_position.z)
	var dist_before := p_xz.distance_to(n_xz)

	var target_spot := player.global_position
	var stepped_back := false
	if dist_before < DIALOGUE_MIN_DIST_M:
		stepped_back = true
		target_spot = _find_safe_dialogue_spot(npc_node, npc_rid)

	var dir_to_p := target_spot - npc_node.global_position
	dir_to_p.y = 0.0
	if dir_to_p.length_squared() > 0.0004:
		var start_yaw := npc_node.rotation.y
		var target_yaw := atan2(dir_to_p.x, dir_to_p.z)
		if _npc_turn_tween != null and _npc_turn_tween.is_valid():
			_npc_turn_tween.kill()
		_npc_turn_tween = create_tween()
		_npc_turn_tween.tween_method(
			func(t: float):
				if is_instance_valid(npc_node):
					npc_node.rotation.y = lerp_angle(start_yaw, target_yaw, t),
			0.0, 1.0, 0.18
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	if stepped_back:
		_scripted_step_active = true
		_scripted_step_target = target_spot
		_scripted_face_target = npc_node.global_position
		_scripted_step_timer = 0.0
		_scripted_step_max_t = 0.24
		var wait_s := 0.0
		while _scripted_step_active and wait_s < 0.40:
			if my_session != _dialogue_session_id or not is_inside_tree() or not _dialogue_active:
				return
			await get_tree().physics_frame
			wait_s += get_physics_process_delta_time()
		if _npc_turn_tween != null and _npc_turn_tween.is_valid() and _npc_turn_tween.is_running():
			await _npc_turn_tween.finished
	else:
		_face_player_toward(npc_node.global_position)
		if _npc_turn_tween != null and _npc_turn_tween.is_valid() and _npc_turn_tween.is_running():
			await _npc_turn_tween.finished

	if my_session != _dialogue_session_id or not is_inside_tree() or not _dialogue_active:
		return

	_face_player_toward(npc_node.global_position)
	_face_npc_toward(npc_node, player.global_position)

	var dist_after := Vector2(player.global_position.x, player.global_position.z).distance_to(
		Vector2(npc_node.global_position.x, npc_node.global_position.z)
	)
	_last_dialogue_spacing = {
		"npc_id": nid,
		"before_m": snappedf(dist_before, 0.001),
		"after_m": snappedf(dist_after, 0.001),
		"stepped_back": stepped_back,
	}

	_dialogue_starting = false
	_dialogue_opened_frame = Engine.get_process_frames()
	_play_town_sfx("dialogue_pop")

	if GameState.story_mode and _dialogue_runner != null:
		if _dispatch_story_npc_dialogue(npc_rec):
			return
	_show_dialogue_line()


func _face_player_toward(target_pos: Vector3) -> void:
	if _player_visual == null or player == null:
		return
	var d := target_pos - player.global_position
	d.y = 0.0
	if d.length_squared() > 0.0004:
		_player_visual.rotation.y = atan2(d.x, d.z)


func _face_npc_toward(npc_node: Node3D, target_pos: Vector3) -> void:
	if npc_node == null:
		return
	var d := target_pos - npc_node.global_position
	d.y = 0.0
	if d.length_squared() > 0.0004:
		npc_node.rotation.y = atan2(d.x, d.z)


func _find_safe_dialogue_spot(npc_node: Node3D, npc_rid: RID) -> Vector3:
	var npc_pos := npc_node.global_position
	var p_pos := player.global_position
	var base_dir := Vector3(p_pos.x - npc_pos.x, 0.0, p_pos.z - npc_pos.z)
	if base_dir.length_squared() < 0.0004:
		base_dir = Vector3(sin(npc_node.rotation.y), 0.0, cos(npc_node.rotation.y))
	if base_dir.length_squared() < 0.0004:
		base_dir = Vector3(0.0, 0.0, 1.0)
	base_dir = base_dir.normalized()

	var world_3d := get_world_3d()
	if world_3d == null or world_3d.direct_space_state == null:
		return Vector3(npc_pos.x + base_dir.x * DIALOGUE_SAFE_DIST_M, p_pos.y, npc_pos.z + base_dir.z * DIALOGUE_SAFE_DIST_M)

	var space := world_3d.direct_space_state
	var test_cyl := CylinderShape3D.new()
	test_cyl.radius = 0.36
	test_cyl.height = 1.25

	var shape_exclude: Array[RID] = [player.get_rid()]
	var ray_exclude: Array[RID] = [player.get_rid()]
	if npc_rid.is_valid():
		ray_exclude.append(npc_rid)

	var angle_offsets_deg := [0.0, 45.0, -45.0, 90.0, -90.0, 135.0, -135.0, 180.0]
	for target_dist in [DIALOGUE_SAFE_DIST_M, 1.40, 1.36]:
		for ang_deg in angle_offsets_deg:
			var cand_dir := base_dir.rotated(Vector3.UP, deg_to_rad(ang_deg))
			var cand_xz := Vector3(npc_pos.x + cand_dir.x * target_dist, p_pos.y, npc_pos.z + cand_dir.z * target_dist)

			var floor_q := PhysicsRayQueryParameters3D.create(cand_xz + Vector3(0.0, 1.0, 0.0), cand_xz + Vector3(0.0, -0.8, 0.0))
			floor_q.exclude = shape_exclude
			var floor_hit := space.intersect_ray(floor_q)
			if floor_hit.is_empty():
				continue
			var hit_y: float = (floor_hit["position"] as Vector3).y
			if absf(hit_y - npc_pos.y) > 0.30:
				continue
			var cand_pos := Vector3(cand_xz.x, hit_y, cand_xz.z)

			var sq := PhysicsShapeQueryParameters3D.new()
			sq.shape = test_cyl
			sq.transform = Transform3D(Basis.IDENTITY, cand_pos + Vector3(0.0, 0.85, 0.0))
			sq.exclude = shape_exclude
			if not space.intersect_shape(sq, 4).is_empty():
				continue

			var path_q := PhysicsRayQueryParameters3D.create(p_pos + Vector3(0.0, 0.8, 0.0), cand_pos + Vector3(0.0, 0.8, 0.0))
			path_q.exclude = ray_exclude
			if not space.intersect_ray(path_q).is_empty():
				continue

			return cand_pos

	return Vector3(npc_pos.x + base_dir.x * DIALOGUE_SAFE_DIST_M, p_pos.y, npc_pos.z + base_dir.z * DIALOGUE_SAFE_DIST_M)


func _show_dialogue_line() -> void:
	if _speech_bubble == null or _active_npc.is_empty():
		return
	var lines: Array = _active_npc.get("lines", [])
	if _dialogue_idx >= lines.size():
		close_dialogue()
		return
	var exprs: Array = _active_npc.get("expressions", [])
	var expr_idx: int = int(exprs[_dialogue_idx]) if _dialogue_idx < exprs.size() else 0
	var npc_node := _active_npc.get("node") as Node3D
	var speaker_id := str(_active_npc.get("id", "morris"))
	var has_portrait := ResourceLoader.exists("res://assets/portraits/%s_0.png" % speaker_id)
	var prev_ph_hits := int(_speech_bubble.get("placeholder_hits"))

	_speech_bubble.call(
		"show_line",
		npc_node,
		follow_cam,
		speaker_id,
		str(_active_npc.get("name", "")),
		str(_active_npc.get("title", "")),
		str(lines[_dialogue_idx]),
		expr_idx,
		_dialogue_idx,
		lines.size(),
		player,
		-1
	)

	var pf := _speech_bubble.get("_portrait_frame") as Control
	var pnl := _speech_bubble.get("_panel") as Control
	var blbl := _speech_bubble.get("_body_lbl") as Control
	if has_portrait:
		if pf != null:
			pf.visible = true
		if pnl != null:
			pnl.size = Vector2.ZERO
			pnl.reset_size()
	else:
		_speech_bubble.set("placeholder_hits", prev_ph_hits)
		_speech_bubble.set("last_used_placeholder", false)
		if pf != null:
			pf.visible = false
		var sc := _get_ui_scale()
		if blbl != null:
			blbl.custom_minimum_size = Vector2(246.0, 32.0) * sc
		if pnl != null:
			pnl.custom_minimum_size = Vector2(276.0, 80.0) * sc
			pnl.size = Vector2.ZERO
			pnl.reset_size()
	if _speech_bubble.has_method("_update_bubble_position"):
		_speech_bubble.call("_update_bubble_position")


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


func _restore_speech_bubble_portrait_layout() -> void:
	if _speech_bubble == null:
		return
	var pf := _speech_bubble.get("_portrait_frame") as Control
	if pf != null:
		pf.visible = true
	if _speech_bubble.has_method("_apply_ui_scale"):
		_speech_bubble.call("_apply_ui_scale")
	var pnl := _speech_bubble.get("_panel") as Control
	if pnl != null:
		pnl.size = Vector2.ZERO
		pnl.reset_size()
	if _speech_bubble.visible and _speech_bubble.has_method("_update_bubble_position"):
		_speech_bubble.call("_update_bubble_position")


func close_dialogue() -> void:
	_dialogue_session_id += 1
	_dialogue_starting = false
	_scripted_step_active = false
	if _npc_turn_tween != null and _npc_turn_tween.is_valid():
		_npc_turn_tween.kill()
	_dialogue_active = false
	_active_npc = {}
	_story_interact_cooldown = 0.16
	_restore_speech_bubble_portrait_layout()
	if _speech_bubble != null and _speech_bubble.has_method("hide_bubble"):
		_speech_bubble.call("hide_bubble")
	if not _title_active and not _exit_triggered and not _is_story_dialogue_active() and not _is_cg_visible():
		_set_main_hud_visible(true)
	if not _title_active and not _exit_triggered and not _is_audio_overlay_open() and not _is_story_dialogue_active():
		input_locked = false


# ---------------------------------------------------------------------------
# Prologue Story Integration (P0_S01 Morris -> P0_S01 Mia + CG01 -> P0_S02)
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
	if player != null and is_instance_valid(player):
		_story_actor_map["aren"] = player
	for rec in _npc_records:
		var nid := str(rec.get("id", ""))
		var nnode := rec.get("node") as Node3D
		if not nid.is_empty() and nnode != null and is_instance_valid(nnode) and nnode.visible:
			_story_actor_map[nid] = nnode
	if _dialogue_runner != null and _dialogue_runner.has_method("bind_actors"):
		_dialogue_runner.call("bind_actors", _story_actor_map, follow_cam, player)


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
		elif nid == "baron" or nid == "lina":
			_show_quick_npc_reply(npc_rec, "先回喷泉广场向镇长莫里斯报到吧，北门和麦田谷地随时可以自由通行。", 0)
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
			_show_quick_npc_reply(npc_rec, "米娅就在东南商业街的面包杂货铺柜台前，出发前快去她那儿领好补给吧！", 1)
			return true
		elif nid == "baron" or nid == "lina":
			_show_quick_npc_reply(npc_rec, "先去东南商业街找米娅领取补给与护符，我们就在北门内坪等你。", 0)
			return true

	elif stage == "p0_s02_north_gate":
		if nid == "baron" or nid == "lina":
			_dialogue_active = false
			_start_story_p0_s02()
			return true
		elif nid == "morris":
			_show_quick_npc_reply(npc_rec, "巴隆和莉娜已经在北门内坪等你了，快去和他们汇合吧！", 1)
			return true
		elif nid == "mia":
			_show_quick_npc_reply(npc_rec, "护符扣牢了吧？巴隆大叔和莉娜姐就在北门石拱内坪，一路小心呀！", 1)
			return true

	elif stage in ["p0_s03_grassland", "slice_free_roam", "prologue_cleared"]:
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


func _check_story_north_gate_trigger() -> void:
	if _in_interior or not GameState.story_mode or GameState.prologue_stage != "p0_s02_north_gate":
		return
	if _title_active or _exit_triggered or _is_any_dialogue_active() or _is_audio_overlay_open() or _dialogue_starting:
		return
	if player == null:
		return
	var baron_pos := _town_builder.baron_world_pos if _town_builder != null else Vector3(-3.2, 0.0, -47.0)
	var lina_pos := _town_builder.lina_world_pos if _town_builder != null else Vector3(3.2, 0.0, -47.0)
	var gate_forecourt := (baron_pos + lina_pos) * 0.5 + Vector3(0.0, 0.0, 2.0)
	if player.global_position.distance_to(gate_forecourt) <= 3.8:
		_start_story_p0_s02()


func _start_story_p0_s02() -> void:
	if _is_any_dialogue_active() or _exit_triggered:
		return
	_sync_companions_visibility()
	_story_dialogue_busy = true
	_story_beat_active = "p0_s02_north_gate"
	input_locked = true
	demo_move_dir = Vector2.ZERO
	demo_sprint = false
	if _prompt_panel != null:
		_prompt_panel.visible = false
	_set_main_hud_visible(false)
	play_player_anim("idle", 0.08)

	if _baron_node != null and player != null:
		_face_npc_toward(_baron_node, player.global_position)
		_face_player_toward(_baron_node.global_position)
	if _lina_node != null and player != null:
		_face_npc_toward(_lina_node, player.global_position)

	_rebuild_story_actor_map()
	if _dialogue_runner != null:
		_dialogue_runner.call("start_scene", "P0_S02", "P0_S02_001", "")
	else:
		GameState.prologue_stage = "slice_free_roam"
		_finish_story_dialogue()
		if _allow_legacy_battle:
			_enter_grassland_battle("p0_s03_grassland")


func _on_story_node_displayed(_scene_id: String, node_data: Dictionary) -> void:
	_restore_speech_bubble_portrait_layout()
	if player == null:
		return
	var sp_id := str(node_data.get("speaker_id", ""))
	if sp_id in ["morris", "mia", "baron", "lina"]:
		var actor := _story_actor_map.get(sp_id, null) as Node3D
		if actor != null and is_instance_valid(actor):
			_face_npc_toward(actor, player.global_position)
			_face_player_toward(actor.global_position)


func _on_story_cg_state_changed(cg_id: String, active: bool) -> void:
	if active and not cg_id.is_empty():
		GameState.unlock_cg(cg_id)
	_set_main_hud_visible((not active) and (not _title_active))


func _on_story_cg_hud_toggled(hidden: bool) -> void:
	var cg_vis := _is_cg_visible()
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
		_sync_companions_visibility()
		_rebuild_story_actor_map()
		_refresh_status_text()
		_finish_story_dialogue()
	elif scene_id == "P0_S02" and GameState.prologue_stage == "p0_s02_north_gate":
		if _allow_legacy_battle:
			GameState.active_encounter_id = "p0_s03_grassland"
			GameState.prologue_stage = "p0_s03_grassland"
			_refresh_status_text()
			_finish_story_dialogue()
			_enter_grassland_battle("p0_s03_grassland")
		else:
			GameState.prologue_stage = "slice_free_roam"
			_refresh_status_text()
			_finish_story_dialogue()
	else:
		_finish_story_dialogue()


func _finish_story_dialogue() -> void:
	_story_dialogue_busy = false
	_story_beat_active = ""
	_story_interact_cooldown = 0.18
	if not _title_active and not _exit_triggered and not _dialogue_active and not _is_cg_visible():
		_set_main_hud_visible(true)
	if not _title_active and not _exit_triggered and not _is_audio_overlay_open() and not _dialogue_active:
		input_locked = false


func _on_north_exit_entered(body: Node3D) -> void:
	if _in_interior or _interior_transitioning or body != player or _exit_triggered or _title_active or _is_any_dialogue_active() or _is_audio_overlay_open():
		return
	if not _allow_legacy_battle:
		# Free exploration mode: North Gate & Northern Wheat Valley stay open without forcing Round 11 battle
		return
	var enc_id := "p0_s03_grassland" if (GameState.story_mode and GameState.prologue_stage == "p0_s03_grassland") else "legacy_slice"
	_enter_grassland_battle(enc_id)


func _enter_grassland_battle(encounter_id: String) -> void:
	if _exit_triggered:
		return
	_exit_triggered = true
	input_locked = true
	demo_move_dir = Vector2.ZERO
	demo_sprint = false
	play_player_anim("idle", 0.08)
	GameState.active_encounter_id = encounter_id
	_play_town_sfx("door_open")
	print("[MorningwindPlazaVoxel] Entering Voxel Grassland Battle -> encounter=", encounter_id)
	GameState.transition_to_battle(BATTLE_VOXEL_SCENE_PATH)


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
# QA & Inspection Public API
# ---------------------------------------------------------------------------
func get_windmill_blades_node() -> Node3D:
	return _town_builder.windmill_blades if _town_builder != null else null


func get_all_windmill_blades_nodes() -> Array[Node3D]:
	return _town_builder.windmill_blades_all if _town_builder != null else []


func get_waterwheel_node() -> Node3D:
	return _town_builder.waterwheel_node if _town_builder != null else null


func get_all_waterwheel_nodes() -> Array[Node3D]:
	return _town_builder.waterwheels_all if _town_builder != null else []


func get_environment_rig() -> VoxelEnvironmentRigScript:
	return _env_rig


func trigger_windmill_stop_ash_demo(duration_sec: float = 3.2) -> void:
	if _env_rig != null:
		_env_rig.play_windmill_stop_and_ash_snow(get_windmill_blades_node(), duration_sec)
		_refresh_status_text()


func set_ash_snow_mode(enabled: bool) -> void:
	if _env_rig != null:
		_env_rig.set_ash_snow_mode(enabled)
		_refresh_status_text()


func set_qa_camera_preset(preset_name: String) -> void:
	var clean := preset_name.strip_edges().to_lower()
	if clean.is_empty():
		clean = "follow"
	_qa_camera_preset = clean
	if clean == "follow" and _env_rig != null:
		_env_rig.set_camera_overview_mode(_overview_mode)
	_update_follow_camera(1.0)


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


func get_minimap_overlay() -> TownMinimapOverlay:
	return _minimap_overlay


# ---------------------------------------------------------------------------
# 3/4 Cutaway Interior Stage Switching & Inspect Popup System
# ---------------------------------------------------------------------------
func _clear_transition_tween() -> void:
	_interior_warmup_active = false
	_interior_warmup_frames_left = 0
	if _transition_tween != null and is_instance_valid(_transition_tween):
		_transition_tween.kill()
	_transition_tween = null


func _find_interior_door(interior_id: String) -> Dictionary:
	if _town_builder == null:
		return {}
	for d in _town_builder.interior_doors:
		if str(d.get("door_uid", "")) == interior_id:
			return d
	for d in _town_builder.interior_doors:
		if str(d.get("interior_id", "")) == interior_id:
			return d
	return {}


func _start_enter_interior_with_fade(door_rec: Dictionary) -> void:
	if _interior_transitioning or _exit_triggered or door_rec.is_empty():
		return
	var interior_id := str(door_rec.get("interior_id", ""))
	if _interior_builder == null or not _interior_builder.has_interior(interior_id):
		return

	dismiss_inspect_popup()
	_interior_transitioning = true
	input_locked = true
	demo_move_dir = Vector2.ZERO
	demo_sprint = false
	if _prompt_panel != null:
		_prompt_panel.visible = false
	play_player_anim("idle", 0.06)
	_play_town_sfx("door_open", 0.04, -1.5)

	if _transition_fade_rect == null:
		_apply_enter_interior(door_rec)
		_interior_transitioning = false
		if not _title_active and not _exit_triggered and not _is_audio_overlay_open() and not _is_any_dialogue_active():
			input_locked = false
		return

	_clear_transition_tween()
	_transition_fade_rect.color = Color(INTERIOR_FADE_COLOR.r, INTERIOR_FADE_COLOR.g, INTERIOR_FADE_COLOR.b, 0.0)
	_transition_tween = create_tween()
	_transition_tween.tween_property(_transition_fade_rect, "color:a", 1.0, INTERIOR_FADE_HALF_SEC)
	_transition_tween.tween_callback(Callable(self, "_on_enter_fade_black").bind(door_rec.duplicate(true)))


func _start_exit_interior_with_fade() -> void:
	if _interior_transitioning or _exit_triggered or not _in_interior:
		return

	dismiss_inspect_popup()
	_interior_transitioning = true
	input_locked = true
	demo_move_dir = Vector2.ZERO
	demo_sprint = false
	if _prompt_panel != null:
		_prompt_panel.visible = false
	play_player_anim("idle", 0.06)
	_play_town_sfx("door_open", 0.04, -2.0)

	if _transition_fade_rect == null:
		_apply_exit_interior()
		_interior_transitioning = false
		if not _title_active and not _exit_triggered and not _is_audio_overlay_open() and not _is_any_dialogue_active():
			input_locked = false
		return

	_clear_transition_tween()
	_transition_fade_rect.color = Color(INTERIOR_FADE_COLOR.r, INTERIOR_FADE_COLOR.g, INTERIOR_FADE_COLOR.b, 0.0)
	_transition_tween = create_tween()
	_transition_tween.tween_property(_transition_fade_rect, "color:a", 1.0, INTERIOR_FADE_HALF_SEC)
	_transition_tween.tween_callback(Callable(self, "_apply_exit_interior"))
	_transition_tween.tween_property(_transition_fade_rect, "color:a", 0.0, INTERIOR_FADE_HALF_SEC)
	_transition_tween.tween_callback(Callable(self, "_finish_interior_transition"))


func _on_enter_fade_black(door_rec: Dictionary) -> void:
	var use_warmup := not DisplayServer.get_name().to_lower().contains("headless")
	if not _apply_enter_interior(door_rec, use_warmup):
		_interior_warmup_active = false
		_interior_warmup_frames_left = 0
		_start_enter_fade_reveal()
		return
	if use_warmup:
		_interior_warmup_active = true
		_interior_warmup_frames_left = 6
	else:
		_start_enter_fade_reveal()


func _start_enter_fade_reveal() -> void:
	if _transition_fade_rect == null:
		_finish_interior_transition()
		return
	if _transition_tween != null and is_instance_valid(_transition_tween):
		_transition_tween.kill()
	_transition_tween = create_tween()
	_transition_tween.tween_property(_transition_fade_rect, "color:a", 0.0, INTERIOR_FADE_HALF_SEC)
	_transition_tween.tween_callback(Callable(self, "_finish_interior_transition"))


func _finish_interior_warmup_slice() -> void:
	_interior_warmup_active = false
	_interior_warmup_frames_left = 0
	if _in_interior:
		_update_interior_floor_slicing(true)
		_update_interior_cutaway_walls()


func _finish_interior_transition() -> void:
	_interior_warmup_active = false
	_interior_warmup_frames_left = 0
	_interior_transitioning = false
	if not _title_active and not _exit_triggered and not _is_audio_overlay_open() and not _is_shop_menu_open() and not _is_any_dialogue_active() and not _inspect_popup_open:
		input_locked = false
	_update_nearby_interactables()


func _apply_enter_interior(door_rec: Dictionary, defer_floor_slice: bool = false) -> bool:
	var interior_id := str(door_rec.get("interior_id", ""))
	if _interior_builder == null or not _interior_builder.has_interior(interior_id):
		return false
	_interior_warmup_active = defer_floor_slice

	dismiss_inspect_popup()
	_stand_up_from_seat()
	_reset_outdoor_occluder_fades()
	_lift_anim_active = false
	_lift_platform_node = null
	_nearby_lift = {}
	_end_lift_aura()
	_set_glider_visible(false)
	_glide_active_flight = false
	_move_state = MoveState.GROUND
	_lever_states.clear()
	_clocktower_gear_2x = false
	if not _in_interior:
		_saved_overview_mode = _overview_mode
		_saved_qa_preset = _qa_camera_preset
		_saved_cam_preset = _cam_preset
		_saved_free_yaw_deg = _free_yaw_deg
		_saved_free_dist = _free_dist

	if _env_rig != null:
		_env_rig.clear_interior_effects()
	_interior_builder.clear_interior()
	_active_interior_npcs.clear()
	_active_cutaway_walls.clear()
	_active_floor_layers.clear()
	_active_floor_idx = -1

	if _interior_stage_root != null:
		_interior_stage_root.position = INTERIOR_STAGE_ORIGIN
		_interior_stage_root.visible = true
		_interior_stage_root.process_mode = Node.PROCESS_MODE_INHERIT

	var meta: Dictionary = _interior_builder.build_interior(interior_id, _env_rig, INTERIOR_STAGE_ORIGIN)
	if meta.is_empty():
		if not _in_interior and _interior_stage_root != null:
			_interior_stage_root.visible = false
			_interior_stage_root.process_mode = Node.PROCESS_MODE_DISABLED
		return false

	if _town_root != null:
		_town_root.visible = false
		_town_root.process_mode = Node.PROCESS_MODE_DISABLED

	_in_interior = true
	_current_interior_door = door_rec.duplicate(true)
	_current_interior_meta = meta.duplicate(true)
	_rebuild_active_floor_layers(meta)
	for cw_var in (meta.get("cutaway_walls", []) as Array):
		if cw_var is Dictionary:
			_active_cutaway_walls.append(cw_var as Dictionary)
	_overview_mode = false
	_qa_camera_preset = "follow"
	_clear_nearby_interactables()

	var room_display := str(meta.get("display_name", door_rec.get("display_name", "室内殿堂")))
	var raw_inpcs: Array = meta.get("indoor_npcs", []) as Array
	for in_var in raw_inpcs:
		if not (in_var is Dictionary):
			continue
		var ind := in_var as Dictionary
		var nnode := ind.get("node", null) as Node3D
		if nnode != null and is_instance_valid(nnode):
			for ch in nnode.get_children():
				if ch is StaticBody3D:
					var isb := ch as StaticBody3D
					isb.collision_layer = LAYER_ACTORS
					isb.collision_mask = LAYER_WORLD | LAYER_ACTORS
		var crid: Variant = ind.get("collider_rid", RID())
		_active_interior_npcs.append({
			"id": str(ind.get("id", "")),
			"name": str(ind.get("name", "访客")),
			"title": room_display,
			"lines": [str(ind.get("line", ""))],
			"expressions": [0],
			"node": nnode,
			"collider_rid": crid if crid is RID else RID(),
			"is_indoor": true,
		})

	if _env_rig != null:
		_env_rig.set_interior_mode(true, meta)
		var rotators: Array = meta.get("animated_rotators", []) as Array
		_env_rig.register_interior_rotators(rotators)
		var magic_positions: Array = meta.get("magic_world_positions", []) as Array
		for mi in range(magic_positions.size()):
			var m_pos: Variant = magic_positions[mi]
			if m_pos is Vector3:
				_env_rig.attach_interior_magic_aura(m_pos as Vector3, "InteriorArcaneAura_%s_%d" % [interior_id, mi])
	if _minimap_overlay != null:
		_minimap_overlay.set_interior_suppressed(true)
	if _hint_lbl != null:
		_hint_lbl.text = INTERIOR_HINT_TEXT

	var spawn_yaw: float = float(meta.get("spawn_yaw_rad", PI))
	_free_yaw_deg = wrapf(rad_to_deg(spawn_yaw - PI), -180.0, 180.0)
	_free_pitch_deg = CAM_FIXED_PITCH_DEG
	_free_dist = clampf(float(meta.get("recommended_cam_dist", meta.get("cam_distance", INTERIOR_CAM_DIST_DEFAULT))), INTERIOR_CAM_MIN_DIST, INTERIOR_CAM_MAX_DIST)
	_free_fov = CAM_FIXED_FOV
	_cam_preset = "topdown_38"

	if player != null:
		var spawn_pos: Vector3 = meta.get("spawn_world_pos", INTERIOR_STAGE_ORIGIN) as Vector3
		player.velocity = Vector3.ZERO
		player.floor_snap_length = 0.60
		player.global_position = spawn_pos
		_prev_phys_pos = spawn_pos
		_curr_phys_pos = spawn_pos
		_phys_pos_initialized = true
		if _player_visual != null:
			_player_visual.rotation.y = spawn_yaw
		_interpolate_player_visual()
		if _player_rig != null:
			_player_rig.reset_foot_locks(player.global_position)
		play_player_anim("idle", 0.05)

	_sync_opened_chests_visuals(true)
	if defer_floor_slice:
		_prepare_interior_floor_warmup()
	else:
		_update_interior_floor_slicing(true)
	_cam_initialized = false
	if defer_floor_slice:
		_interior_warmup_active = true
	_update_follow_camera(1.0)
	_refresh_zone_plaque(true)
	_refresh_status_text()
	_update_nearby_interactables()
	return true


func _apply_exit_interior() -> bool:
	if not _in_interior:
		return false

	dismiss_inspect_popup()
	_stand_up_from_seat()
	_lift_anim_active = false
	_lift_platform_node = null
	_nearby_lift = {}
	_end_lift_aura()
	_active_cutaway_walls.clear()
	_active_floor_layers.clear()
	_active_floor_idx = 0
	_interior_warmup_active = false
	_interior_warmup_frames_left = 0
	_lever_states.clear()
	_clocktower_gear_2x = false
	if _shop_ui != null:
		_shop_ui.set_floor_indicator(false, [], 0)
	_set_glider_visible(false)
	_move_state = MoveState.GROUND
	_active_interior_npcs.clear()

	if _town_root != null:
		_town_root.visible = true
		_town_root.process_mode = Node.PROCESS_MODE_INHERIT

	if _env_rig != null:
		_env_rig.clear_interior_effects()
	if _interior_builder != null:
		_interior_builder.clear_interior()
	if _interior_stage_root != null:
		_interior_stage_root.visible = false
		_interior_stage_root.process_mode = Node.PROCESS_MODE_DISABLED

	if _env_rig != null:
		_env_rig.set_interior_mode(false)

	var ret_pos: Vector3 = _current_interior_door.get("return_pos", SPAWN_SOUTH_POS) as Vector3
	var ret_yaw: float = float(_current_interior_door.get("return_yaw_rad", SPAWN_SOUTH_YAW))

	_in_interior = false
	_current_interior_door = {}
	_current_interior_meta = {}
	_nearby_npc = {}
	_nearby_door = {}
	_nearby_workshop = {}
	_nearby_exit = false
	_nearby_lift = {}
	_nearby_inspect = {}

	_overview_mode = _saved_overview_mode
	_qa_camera_preset = _saved_qa_preset
	_cam_preset = _saved_cam_preset
	_free_pitch_deg = CAM_FIXED_PITCH_DEG
	_free_dist = clampf(_saved_free_dist, OUTDOOR_CAM_MIN_DIST, OUTDOOR_CAM_MAX_DIST)
	_free_fov = CAM_FIXED_FOV
	_free_yaw_deg = _saved_free_yaw_deg
	if _env_rig != null:
		_env_rig.set_camera_overview_mode(_overview_mode)

	if _minimap_overlay != null:
		_minimap_overlay.set_interior_suppressed(false)
	if _hint_lbl != null:
		_hint_lbl.text = DEFAULT_HINT_TEXT

	if player != null:
		player.velocity = Vector3.ZERO
		player.floor_snap_length = 0.60
		player.global_position = ret_pos
		_prev_phys_pos = ret_pos
		_curr_phys_pos = ret_pos
		_phys_pos_initialized = true
		if _player_visual != null:
			_player_visual.rotation.y = ret_yaw
		_interpolate_player_visual()
		if _player_rig != null:
			_player_rig.reset_foot_locks(player.global_position)
		play_player_anim("idle", 0.05)

	_cam_initialized = false
	_update_follow_camera(1.0)
	_sync_opened_chests_visuals(false)
	_sync_minimap_chests()
	_refresh_zone_plaque(true)
	_refresh_status_text()
	_update_nearby_interactables()
	_sync_minimap_state()
	return true


func _open_inspect_popup(ip: Dictionary) -> void:
	if _inspect_popup_layer == null:
		return
	if _inspect_title_lbl != null:
		_inspect_title_lbl.text = str(ip.get("title", "风物见闻"))
	if _inspect_body_lbl != null:
		_inspect_body_lbl.text = str(ip.get("description", ""))
	if _inspect_popup_panel != null:
		_inspect_popup_panel.reset_size()
	_inspect_popup_layer.visible = true
	_inspect_popup_open = true
	_inspect_popup_opened_frame = Engine.get_process_frames()
	input_locked = true
	demo_move_dir = Vector2.ZERO
	demo_sprint = false
	if _prompt_panel != null:
		_prompt_panel.visible = false
	play_player_anim("idle", 0.08)
	_play_town_sfx("dialogue_pop", 0.02, -3.0)


func get_interior_doors() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _town_builder == null:
		return out
	for d in _town_builder.interior_doors:
		out.append(d.duplicate(true))
	return out


func is_in_interior() -> bool:
	return _in_interior


func get_current_interior_id() -> String:
	return str(_current_interior_meta.get("interior_id", "")) if _in_interior else ""


func enter_interior_by_id(id: String, with_fade: bool = false) -> bool:
	var door_rec := _find_interior_door(id)
	if door_rec.is_empty():
		return false
	var resolved_id := str(door_rec.get("interior_id", id))
	if _interior_builder == null or not _interior_builder.has_interior(resolved_id):
		return false
	if with_fade:
		_start_enter_interior_with_fade(door_rec)
		return true
	_clear_transition_tween()
	_interior_transitioning = false
	if _transition_fade_rect != null:
		_transition_fade_rect.color.a = 0.0
	var ok := _apply_enter_interior(door_rec)
	if ok and not _title_active and not _exit_triggered and not _is_audio_overlay_open() and not _is_any_dialogue_active():
		input_locked = false
	return ok


func exit_interior(with_fade: bool = false) -> bool:
	if not _in_interior:
		return false
	if with_fade:
		_start_exit_interior_with_fade()
		return true
	_clear_transition_tween()
	_interior_transitioning = false
	if _transition_fade_rect != null:
		_transition_fade_rect.color.a = 0.0
	var ok := _apply_exit_interior()
	if ok and not _title_active and not _exit_triggered and not _is_audio_overlay_open() and not _is_any_dialogue_active():
		input_locked = false
	return ok


func get_interior_inspect_points() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not _in_interior:
		return out
	for ip_var in (_current_interior_meta.get("inspect_points", []) as Array):
		if ip_var is Dictionary:
			out.append((ip_var as Dictionary).duplicate(true))
	return out


func get_current_room_info() -> Dictionary:
	if not _in_interior:
		return {}
	var ri: Variant = _current_interior_meta.get("room_info", null)
	if ri is Dictionary:
		return (ri as Dictionary).duplicate(true)
	return {}


func get_interior_animated_rotators() -> Array[Dictionary]:
	if not _in_interior or _env_rig == null:
		return []
	return _env_rig.get_interior_rotators()


func get_stair_climb_waypoints() -> Dictionary:
	if _town_builder == null:
		return {}
	return _town_builder.stair_climb_waypoints.duplicate(true)


func get_outdoor_npc_count() -> int:
	return _outdoor_npc_records.size()


func get_moving_outdoor_npc_count() -> int:
	var count := 0
	for rec in _outdoor_npc_records:
		var wps: Array = rec.get("waypoints", []) as Array
		if wps.size() >= 2:
			count += 1
	return count


func get_indoor_npc_count() -> int:
	return _active_interior_npcs.size() if _in_interior else 0


func get_open_workshops() -> Array[Dictionary]:
	if _town_builder == null:
		return []
	return _town_builder.get_open_workshops()


func get_south_causeway_waypoints() -> Array[Dictionary]:
	if _town_builder == null:
		return []
	return _town_builder.get_south_causeway_waypoints()


func get_cutaway_wall_states() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for cw in _active_cutaway_walls:
		var node := cw.get("node", null) as Node3D
		if node == null or not is_instance_valid(node):
			continue
		out.append({
			"name": node.name,
			"visible": node.visible,
			"outward_dir": cw.get("outward_dir", Vector2.ZERO),
		})
	return out


func get_glide_route() -> Dictionary:
	if _town_builder == null:
		return {}
	return _town_builder.get_glide_launch_data()


func is_inspect_popup_open() -> bool:
	return _inspect_popup_open


func dismiss_inspect_popup() -> void:
	var was_open := _inspect_popup_open
	_inspect_popup_open = false
	_inspect_popup_opened_frame = -1
	if _inspect_popup_layer != null:
		_inspect_popup_layer.visible = false
	if was_open:
		_play_town_sfx("cursor_move", 0.02, -3.5)
	if not _title_active and not _exit_triggered and not _is_audio_overlay_open() and not _is_shop_menu_open() and not _is_any_dialogue_active() and not _interior_transitioning:
		input_locked = false
	if was_open:
		_update_nearby_interactables()


func get_player_position() -> Vector3:
	return player.global_position if player != null else Vector3.ZERO


func get_npc_position(npc_id: String) -> Vector3:
	for rec in _npc_records:
		if str(rec.get("id", "")) == npc_id:
			var n := rec.get("node") as Node3D
			if n != null:
				return n.global_position
	return Vector3.ZERO


func get_last_dialogue_spacing() -> Dictionary:
	return _last_dialogue_spacing.duplicate(true)


func set_demo_input(dir: Vector2, sprint: bool = false) -> void:
	demo_move_dir = dir
	demo_sprint = sprint


func get_prologue_debug_state() -> Dictionary:
	var cg_vis := _is_cg_visible()
	var cg_id := ""
	if _event_cg_overlay != null and _event_cg_overlay.has_method("get_active_cg_id"):
		cg_id = str(_event_cg_overlay.call("get_active_cg_id"))
	var runner_snap := {}
	if _dialogue_runner != null and _dialogue_runner.has_method("get_debug_snapshot"):
		runner_snap = _dialogue_runner.call("get_debug_snapshot")
	var move_snap := get_movement_state()
	return {
		"scene": "morningwind_plaza_voxel",
		"story_mode": GameState.story_mode,
		"prologue_stage": GameState.prologue_stage,
		"active_encounter_id": GameState.active_encounter_id,
		"dialogue_active": _is_any_dialogue_active(),
		"dialogue_runner": runner_snap,
		"cg_visible": cg_vis,
		"active_cg_id": cg_id,
		"player_pos": [player.global_position.x, player.global_position.y, player.global_position.z] if player != null else [0.0, 0.0, 0.0],
		"zone_name": _last_zone_name,
		"camera_pos": [follow_cam.global_position.x, follow_cam.global_position.y, follow_cam.global_position.z] if follow_cam != null else [0.0, 0.0, 0.0],
		"overview_mode": _overview_mode,
		"camera_preset": _cam_preset,
		"camera_yaw_deg": _cam_yaw_cur,
		"camera_pitch_deg": _cam_pitch_cur,
		"camera_dist": _cam_dist_cur,
		"movement_state": str(move_snap.get("state", "ground")),
		"climbing_removed": true,
		"lift_active": _lift_anim_active,
		"stamina": float(move_snap.get("stamina", STAMINA_MAX)),
		"glider_visible": bool(move_snap.get("glider_visible", false)),
		"minimap_visible": is_minimap_visible(),
		"qa_camera_preset": _qa_camera_preset,
		"ash_snow_mode": _env_rig.is_ash_snow_mode() if _env_rig != null else false,
		"in_interior": _in_interior,
		"current_interior_id": get_current_interior_id(),
		"cutaway_wall_count": _active_cutaway_walls.size(),
		"south_causeway_waypoint_count": get_south_causeway_waypoints().size(),
		"interior_door_count": _town_builder.interior_doors.size() if _town_builder != null else 0,
		"open_workshop_count": _town_builder.open_workshops.size() if _town_builder != null else 0,
		"outdoor_npc_count": get_outdoor_npc_count(),
		"moving_outdoor_npc_count": get_moving_outdoor_npc_count(),
		"indoor_npc_count": get_indoor_npc_count(),
		"interior_rotator_count": get_interior_animated_rotators().size(),
		"current_room_info": get_current_room_info(),
		"inspect_popup_open": _inspect_popup_open,
		"windmill_speed_deg": _env_rig.get_windmill_angular_speed_deg() if _env_rig != null else 0.0,
		"waterwheel_speed_deg": _env_rig.get_waterwheel_angular_speed_deg() if _env_rig != null else 0.0,
		"windmill_count": _town_builder.windmill_blades_all.size() if _town_builder != null else 0,
		"waterwheel_count": _town_builder.waterwheels_all.size() if _town_builder != null else 0,
		"building_count": _town_builder.building_count if _town_builder != null else 0,
		"waterfall_spray_pos": [_town_builder.waterfall_spray_pos.x, _town_builder.waterfall_spray_pos.y, _town_builder.waterfall_spray_pos.z] if _town_builder != null else [0.0, 0.0, 0.0],
		"last_dialogue_spacing": _last_dialogue_spacing.duplicate(true),
		"occlusion_audit": get_occlusion_audit(),
		"active_floor_state": get_active_floor_state(),
		"shop_menu_open": _is_shop_menu_open(),
	}


# ---------------------------------------------------------------------------
# Stage 1B Systems: Shop UI, X-Ray + Occluder Fade, Floor Slicing, Chests/Levers/Seats
# ---------------------------------------------------------------------------
func _setup_shop_ui_overlay() -> void:
	if _shop_ui != null:
		return
	_shop_ui = TownShopUIScript.new() as TownShopUIScript
	_shop_ui.name = "TownShopUI"
	add_child(_shop_ui)
	if _shop_ui.has_signal("menu_opened") and not _shop_ui.is_connected("menu_opened", Callable(self, "_on_shop_menu_opened")):
		_shop_ui.connect("menu_opened", Callable(self, "_on_shop_menu_opened"))
	if _shop_ui.has_signal("menu_closed") and not _shop_ui.is_connected("menu_closed", Callable(self, "_on_shop_menu_closed")):
		_shop_ui.connect("menu_closed", Callable(self, "_on_shop_menu_closed"))
	if _shop_ui.has_signal("action_completed") and not _shop_ui.is_connected("action_completed", Callable(self, "_on_shop_action_completed")):
		_shop_ui.connect("action_completed", Callable(self, "_on_shop_action_completed"))
	_shop_ui.set_floor_indicator(false, [], 0)


func _is_shop_menu_open() -> bool:
	return _shop_ui != null and _shop_ui.is_menu_open()


func _on_shop_menu_opened(_service_type: String) -> void:
	input_locked = true
	demo_move_dir = Vector2.ZERO
	demo_sprint = false
	if _prompt_panel != null:
		_prompt_panel.visible = false
	play_player_anim("idle", 0.08)


func _on_shop_menu_closed() -> void:
	if not _title_active and not _exit_triggered and not _is_audio_overlay_open() and not _is_any_dialogue_active() and not _interior_transitioning and not _inspect_popup_open:
		input_locked = false
	_refresh_status_text()
	_update_nearby_interactables()


func _on_shop_action_completed(_action_kind: String, _result: Dictionary) -> void:
	_refresh_status_text()


func _get_aren_xray_material() -> ShaderMaterial:
	if _aren_xray_mat != null:
		return _aren_xray_mat
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, depth_draw_never, depth_test_disabled, cull_back, blend_mix;
uniform float xray_active = 0.0;
uniform vec4 rim_color : source_color = vec4(0.95, 1.0, 1.0, 1.0);
uniform vec4 fill_color : source_color = vec4(0.08, 0.84, 1.0, 0.46);

void fragment() {
	if (xray_active < 0.01) {
		discard;
	}
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.30);
	float edge_band = smoothstep(0.18, 0.58, rim);
	ALBEDO = mix(fill_color.rgb, rim_color.rgb, edge_band);
	ALPHA = mix(fill_color.a, rim_color.a, edge_band) * clamp(xray_active, 0.0, 1.0);
}
"""
	_aren_xray_mat = ShaderMaterial.new()
	_aren_xray_mat.shader = sh
	_aren_xray_mat.render_priority = 12
	_aren_xray_mat.set_shader_parameter("xray_active", 0.0)
	_last_xray_active = 0.0
	return _aren_xray_mat


func _set_aren_xray_active(strength: float) -> void:
	var clamped := clampf(strength, 0.0, 1.0)
	if _aren_xray_mat != null and not is_equal_approx(_last_xray_active, clamped):
		_last_xray_active = clamped
		_aren_xray_mat.set_shader_parameter("xray_active", clamped)


func _apply_aren_xray_silhouette(root_node: Node) -> void:
	if root_node == null:
		return
	var mat := _get_aren_xray_material()
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D and cur.name != "ContactShadowDisc":
			(cur as MeshInstance3D).material_overlay = mat
		for ch in cur.get_children():
			stack.append(ch)


func _setup_occluder_fade_cache() -> void:
	_occluder_fade_entries.clear()
	_faded_occluder_nodes.clear()
	_occlusion_silhouette_active = false
	_set_aren_xray_active(0.0)
	if _town_builder == null or not _town_builder.has_method("get_occluder_fade_nodes"):
		return
	var nodes: Array = _town_builder.get_occluder_fade_nodes()
	for occ_v in nodes:
		var occ := occ_v as Node3D
		if occ == null or not is_instance_valid(occ):
			continue
		var meshes: Array[Dictionary] = []
		var stack: Array[Node] = [occ]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			if cur is MeshInstance3D and cur.name != "ContactShadowDisc":
				var mi := cur as MeshInstance3D
				if mi.mesh != null:
					meshes.append({
						"mesh": mi,
						"inv_xf": mi.global_transform.affine_inverse(),
						"local_box": mi.mesh.get_aabb().grow(0.18),
						"last_t": 0.0,
					})
			for ch in cur.get_children():
				stack.append(ch)
		if meshes.is_empty():
			continue
		_occluder_fade_entries.append({
			"root": occ,
			"name": occ.name,
			"meshes": meshes,
			"cur_alpha": 0.0,
		})


func _reset_outdoor_occluder_fades() -> void:
	_faded_occluder_nodes.clear()
	_occlusion_silhouette_active = false
	_set_aren_xray_active(0.0)
	for entry in _occluder_fade_entries:
		entry["cur_alpha"] = 0.0
		for md_v in (entry.get("meshes", []) as Array):
			var md := md_v as Dictionary
			var mi := md.get("mesh", null) as MeshInstance3D
			if mi != null and is_instance_valid(mi) and absf(float(md.get("last_t", 0.0))) > 0.001:
				mi.transparency = 0.0
				md["last_t"] = 0.0


func _update_outdoor_occlusion_fade(delta: float) -> void:
	if _in_interior or _overview_mode or follow_cam == null or player == null:
		_reset_outdoor_occluder_fades()
		return
	var cam_pos := follow_cam.global_position
	var chest_pos := _get_player_smooth_pos() + Vector3(0.0, 1.15, 0.0)
	var ray_vec := chest_pos - cam_pos
	var ray_len := ray_vec.length()
	if ray_len < 0.5:
		_reset_outdoor_occluder_fades()
		return
	var ray_dir := ray_vec / ray_len
	var ray_end := chest_pos - ray_dir * 0.42

	var hit_nodes := {}
	var solid_ray_hit := false
	var w3 := get_world_3d()
	if w3 != null and w3.direct_space_state != null:
		var exclude_rids: Array[RID] = [player.get_rid()]
		for _step in range(5):
			var q := PhysicsRayQueryParameters3D.create(cam_pos, ray_end, LAYER_WORLD, exclude_rids)
			q.hit_from_inside = false
			var hit := w3.direct_space_state.intersect_ray(q)
			if hit.is_empty():
				break
			solid_ray_hit = true
			var col_obj := hit.get("collider", null) as Node
			if hit.has("rid") and hit["rid"] is RID:
				exclude_rids.append(hit["rid"] as RID)
			if col_obj != null:
				var walker: Node = col_obj
				while walker != null:
					for entry in _occluder_fade_entries:
						if entry["root"] == walker:
							hit_nodes[walker] = true
					walker = walker.get_parent()

	for entry in _occluder_fade_entries:
		var rnode := entry["root"] as Node3D
		if rnode == null or not is_instance_valid(rnode):
			continue
		if hit_nodes.has(rnode):
			continue
		for md_v in (entry.get("meshes", []) as Array):
			var md := md_v as Dictionary
			var mesh_inst := md.get("mesh", null) as MeshInstance3D
			if mesh_inst == null or not is_instance_valid(mesh_inst):
				continue
			var inv_xf: Transform3D = md["inv_xf"] as Transform3D
			var local_box: AABB = md["local_box"] as AABB
			var local_a := inv_xf * cam_pos
			var local_b := inv_xf * ray_end
			if local_box.intersects_segment(local_a, local_b) != null:
				hit_nodes[rnode] = true
				break

	var new_faded: Array[Node3D] = []
	var step_rate := 1.0 if delta >= 0.9 else (delta * 6.5)
	for entry in _occluder_fade_entries:
		var rnode := entry["root"] as Node3D
		if rnode == null or not is_instance_valid(rnode):
			continue
		var blocking := hit_nodes.has(rnode)
		var target_t := OCCLUDER_FADE_TRANSPARENCY if blocking else 0.0
		var next_t := move_toward(float(entry.get("cur_alpha", 0.0)), target_t, step_rate)
		entry["cur_alpha"] = next_t
		for md_v in (entry.get("meshes", []) as Array):
			var md := md_v as Dictionary
			var mesh_inst := md.get("mesh", null) as MeshInstance3D
			if mesh_inst != null and is_instance_valid(mesh_inst):
				var prev_t := float(md.get("last_t", 0.0))
				if absf(prev_t - next_t) > 0.001:
					mesh_inst.transparency = next_t
					md["last_t"] = next_t
		if blocking:
			new_faded.append(rnode)

	_faded_occluder_nodes = new_faded
	_occlusion_silhouette_active = (not new_faded.is_empty()) or solid_ray_hit
	_set_aren_xray_active(1.0 if _occlusion_silhouette_active else 0.0)


func _rebuild_active_floor_layers(meta: Dictionary) -> void:
	_active_floor_layers.clear()
	_active_floor_idx = -1
	var raw_layers: Array = meta.get("floor_layers", []) as Array
	for fl_v in raw_layers:
		if fl_v is Dictionary:
			_active_floor_layers.append((fl_v as Dictionary).duplicate(false))
	_active_floor_layers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("y_base", 0.0)) < float(b.get("y_base", 0.0))
	)


func _prepare_interior_floor_warmup() -> void:
	if not _in_interior or _active_floor_layers.is_empty() or player == null:
		return
	var y_local := player.global_position.y - INTERIOR_STAGE_ORIGIN.y
	var best_dist := INF
	var next_idx := 0
	for i in range(_active_floor_layers.size()):
		var fl := _active_floor_layers[i]
		var vroot := fl.get("visual_root", null) as Node3D
		if vroot != null and is_instance_valid(vroot):
			vroot.visible = true
		for lt_v in (fl.get("lights", []) as Array):
			if lt_v is Light3D and is_instance_valid(lt_v):
				(lt_v as Light3D).visible = true
		var yb := float(fl.get("y_base", 0.0))
		var d := absf(y_local - yb)
		if d < best_dist:
			best_dist = d
			next_idx = i
	for cw in _active_cutaway_walls:
		var node := cw.get("node", null) as Node3D
		if node != null and is_instance_valid(node):
			node.visible = true
	_active_floor_idx = next_idx
	_sync_floor_indicator_pill()


func _update_interior_floor_slicing(force: bool = false) -> void:
	if not _in_interior or _active_floor_layers.is_empty() or player == null:
		return
	var y_local := player.global_position.y - INTERIOR_STAGE_ORIGIN.y
	var next_idx := _active_floor_idx
	if force or next_idx < 0 or next_idx >= _active_floor_layers.size():
		var best_dist := INF
		next_idx = 0
		for i in range(_active_floor_layers.size()):
			var fl := _active_floor_layers[i]
			var yb := float(fl.get("y_base", 0.0))
			var d := absf(y_local - yb)
			if d < best_dist:
				best_dist = d
				next_idx = i
	else:
		var cur_fl := _active_floor_layers[next_idx]
		var cur_ymin := float(cur_fl.get("y_min", -0.5))
		var cur_ymax := float(cur_fl.get("y_max", 3.2))
		if y_local > cur_ymax + 0.28 or y_local < cur_ymin - FLOOR_SLICE_HYSTERESIS_M:
			var best_dist2 := INF
			var best_i := next_idx
			for i in range(_active_floor_layers.size()):
				var fl2 := _active_floor_layers[i]
				var yb2 := float(fl2.get("y_base", 0.0))
				var d2 := absf(y_local - yb2)
				if d2 < best_dist2:
					best_dist2 = d2
					best_i = i
			next_idx = best_i

	var changed := (next_idx != _active_floor_idx) or force
	_active_floor_idx = next_idx
	if changed:
		var active_y := float(_active_floor_layers[_active_floor_idx].get("y_base", 0.0))
		for i in range(_active_floor_layers.size()):
			var fl := _active_floor_layers[i]
			var vroot := fl.get("visual_root", null) as Node3D
			var fl_y := float(fl.get("y_base", 0.0))
			if vroot != null and is_instance_valid(vroot):
				vroot.visible = not (fl_y > active_y + 0.50)
			var lt_on := (fl_y <= active_y + 0.50) and ((active_y - fl_y) <= 4.20)
			for lt_v in (fl.get("lights", []) as Array):
				if lt_v is Light3D and is_instance_valid(lt_v):
					(lt_v as Light3D).visible = lt_on
		_sync_floor_indicator_pill()


func _sync_floor_indicator_pill() -> void:
	if _shop_ui == null:
		return
	if not _in_interior or _active_floor_layers.is_empty():
		_shop_ui.set_floor_indicator(false, [], 0)
		return
	var labels: Array[String] = []
	for fl in _active_floor_layers:
		labels.append(str(fl.get("floor_id", "1F")))
	_shop_ui.set_floor_indicator(true, labels, maxi(0, _active_floor_idx))


func _sync_opened_chests_visuals(is_interior: bool) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null or not gs.has_method("is_chest_opened"):
		return
	var list: Array = []
	if is_interior:
		list = _current_interior_meta.get("indoor_chests", []) as Array
	elif _town_builder != null:
		list = _town_builder.get_outdoor_chests()
	for ch_v in list:
		if not (ch_v is Dictionary):
			continue
		var chd := ch_v as Dictionary
		var cid := str(chd.get("id", ""))
		var lid := chd.get("lid_node", null) as Node3D
		if lid != null and is_instance_valid(lid):
			lid.rotation_degrees.x = -105.0 if bool(gs.call("is_chest_opened", cid)) else 0.0


func _sync_minimap_chests() -> void:
	if _minimap_overlay == null or _town_builder == null:
		return
	var gs := get_node_or_null("/root/GameState")
	var arr: Array[Dictionary] = []
	for ch_v in _town_builder.get_outdoor_chests():
		var ch := (ch_v as Dictionary).duplicate(false)
		var cid := str(ch.get("id", ""))
		ch["opened"] = bool(gs.call("is_chest_opened", cid)) if (gs != null and gs.has_method("is_chest_opened")) else false
		arr.append(ch)
	_minimap_overlay.set_chests(arr)


func _activate_chest(chd: Dictionary) -> Dictionary:
	if chd.is_empty():
		return {"ok": false, "msg": "附近没有可开启的宝箱"}
	var cid := str(chd.get("id", ""))
	var req_lv := str(chd.get("requires_lever", ""))
	if not req_lv.is_empty() and not bool(_lever_states.get(req_lv, false)):
		_play_town_sfx("cancel", 0.02, -1.0)
		var locked_msg := "圣龛铁栅门尚处于锁闭状态，请先拉动旁边的地下室机关！"
		if _shop_ui != null:
			_shop_ui.show_toast(locked_msg)
		return {"ok": false, "locked": true, "msg": locked_msg}

	var gs := get_node_or_null("/root/GameState")
	if gs == null or not gs.has_method("claim_treasure_chest"):
		return {"ok": false, "msg": "GameState unavailable"}
	var res: Dictionary = gs.call(
		"claim_treasure_chest",
		cid,
		int(chd.get("reward_gold", 100)),
		str(chd.get("reward_item_id", "")),
		str(chd.get("reward_item_name", "")),
		int(chd.get("reward_item_count", 1))
	) as Dictionary

	if bool(res.get("ok", false)):
		var lid := chd.get("lid_node", null) as Node3D
		if lid != null and is_instance_valid(lid):
			var tw := create_tween()
			tw.tween_property(lid, "rotation_degrees:x", -105.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_play_town_sfx("dialogue_pop", 0.05, 0.0)
		_sync_minimap_chests()
	else:
		_play_town_sfx("cancel", 0.02, -2.0)

	if _shop_ui != null:
		_shop_ui.show_toast(str(res.get("msg", "开启宝箱")))
	_update_nearby_interactables()
	return res


func _activate_lever(lvd: Dictionary) -> Dictionary:
	if lvd.is_empty():
		return {"ok": false, "msg": "附近没有可操作的机关"}
	var lid := str(lvd.get("id", ""))
	var next_on := not bool(_lever_states.get(lid, false))
	_lever_states[lid] = next_on

	var handle := lvd.get("handle_node", null) as Node3D
	if handle != null and is_instance_valid(handle):
		var tw := create_tween()
		tw.tween_property(handle, "rotation_degrees:x", 32.0 if next_on else -28.0, 0.28).set_trans(Tween.TRANS_SINE)

	var toast_msg := "机关已切换！"
	var linked: Array = lvd.get("linked_nodes", []) as Array
	if lid == "cathedral_crypt_lever":
		for ln in linked:
			var gn := ln as Node3D
			if gn == null or not is_instance_valid(gn):
				continue
			var target_y := -0.85 if next_on else -3.20
			var gtw := create_tween()
			gtw.tween_property(gn, "position:y", target_y, 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
			for ch in gn.get_children():
				if ch is StaticBody3D:
					for cs in ch.get_children():
						if cs is CollisionShape3D:
							(cs as CollisionShape3D).disabled = next_on
		toast_msg = "地下圣龛铁栅门缓缓升起！" if next_on else "地下圣龛铁栅门重新落下"
	elif lid == "clocktower_gear_lever":
		_clocktower_gear_2x = next_on
		if _env_rig != null and _env_rig.has_method("set_interior_rotator_speed_multiplier"):
			_env_rig.set_interior_rotator_speed_multiplier("clocktower_gears", 2.0 if next_on else 1.0)
		for ln in linked:
			if ln is OmniLight3D and is_instance_valid(ln):
				(ln as OmniLight3D).light_energy = 1.95 if next_on else 1.20
		toast_msg = "钟楼大齿轮切换至 2 倍速运转！" if next_on else "钟楼齿轮恢复常规转速"

	_play_town_sfx("door_open", 0.04, -1.5)
	if _shop_ui != null:
		_shop_ui.show_toast(toast_msg)
	return {"ok": true, "id": lid, "state": next_on, "msg": toast_msg}


func _activate_service(svd: Dictionary) -> bool:
	if svd.is_empty():
		return false
	return open_shop_service(str(svd.get("service_type", "bag_equip")))


func _sit_on_seat(seat: Dictionary) -> bool:
	if seat.is_empty() or player == null or _is_sitting:
		return false
	_sit_return_pos = player.global_position
	var spos: Vector3 = seat.get("sit_pos", seat.get("world_pos", seat.get("pos", _sit_return_pos))) as Vector3
	var fyaw := float(seat.get("facing_yaw_deg", 0.0))
	player.velocity = Vector3.ZERO
	player.global_position = Vector3(spos.x, spos.y + 0.02, spos.z)
	_curr_phys_pos = player.global_position
	_prev_phys_pos = player.global_position
	if _player_visual != null:
		_player_visual.rotation.y = deg_to_rad(fyaw)
		_player_visual.position.y = -0.22
	_is_sitting = true
	_active_seat = seat.duplicate(false)
	play_player_anim("idle", 0.10)
	_play_town_sfx("cursor_move", 0.02, -3.0)
	if _shop_ui != null:
		_shop_ui.show_toast("坐下歇息片刻，移动或按 [F] 起身")
	_update_nearby_interactables()
	return true


func _stand_up_from_seat() -> void:
	if not _is_sitting:
		return
	_is_sitting = false
	_active_seat = {}
	if _player_visual != null:
		_player_visual.position.y = 0.0
	if player != null:
		player.global_position = _sit_return_pos
		_curr_phys_pos = _sit_return_pos
		_prev_phys_pos = _sit_return_pos
	_update_nearby_interactables()


func _check_high_deck_patrol_bounty() -> void:
	if _patrol_high_deck_awarded or _in_interior or player == null:
		return
	if player.global_position.y >= 21.4 and player.is_on_floor():
		_patrol_high_deck_awarded = true
		var gs := get_node_or_null("/root/GameState")
		if gs != null and gs.has_method("record_bounty_event"):
			gs.call("record_bounty_event", "patrol_high_deck", 1)
		if _shop_ui != null:
			_shop_ui.show_toast("登顶晨风城 22 米皇冠风车天空栈台！")


# ---------------------------------------------------------------------------
# Stage 1B QA Hooks
# ---------------------------------------------------------------------------
func get_occlusion_audit() -> Dictionary:
	var names: Array[String] = []
	for rn in _faded_occluder_nodes:
		if rn != null and is_instance_valid(rn):
			names.append(rn.name)
	return {
		"occlusion_silhouette_active": _occlusion_silhouette_active,
		"silhouette_shader_mounted": _aren_xray_mat != null,
		"faded_occluder_count": names.size(),
		"faded_names": names,
	}


func get_active_floor_state() -> Dictionary:
	if not _in_interior or _active_floor_layers.is_empty():
		return {
			"in_interior": _in_interior,
			"active_idx": -1,
			"floor_id": "",
			"label": "",
			"y_base": 0.0,
			"floor_labels": [],
			"visible_floors": [],
			"hidden_floors": [],
		}
	var cur := _active_floor_layers[clampi(_active_floor_idx, 0, _active_floor_layers.size() - 1)]
	var all_lbls: Array[String] = []
	var vis_floors: Array[String] = []
	var hid_floors: Array[String] = []
	for fl in _active_floor_layers:
		var fid := str(fl.get("floor_id", ""))
		all_lbls.append(fid)
		var vr := fl.get("visual_root", null) as Node3D
		if vr == null or not is_instance_valid(vr) or vr.visible:
			vis_floors.append(fid)
		else:
			hid_floors.append(fid)
	return {
		"in_interior": true,
		"active_idx": _active_floor_idx,
		"floor_id": str(cur.get("floor_id", "")),
		"label": str(cur.get("label", "")),
		"y_base": float(cur.get("y_base", 0.0)),
		"floor_labels": all_lbls,
		"visible_floors": vis_floors,
		"hidden_floors": hid_floors,
	}


func open_shop_service(service_type: String) -> bool:
	if _shop_ui == null:
		return false
	_shop_ui.open_service(service_type)
	return _shop_ui.is_menu_open()


func get_shop_ui() -> TownShopUIScript:
	return _shop_ui


func trigger_nearest_chest() -> Dictionary:
	var ch := _find_nearest_chest()
	return _activate_chest(ch)


func trigger_nearest_lever() -> Dictionary:
	var lv := _find_nearest_lever()
	return _activate_lever(lv)


func trigger_nearest_seat() -> bool:
	if _is_sitting:
		_stand_up_from_seat()
		return true
	var st := _find_nearest_seat()
	return _sit_on_seat(st)


func get_outer_district_waypoints() -> Dictionary:
	if _town_builder == null:
		return {}
	return _town_builder.get_outer_district_waypoints()


func get_outdoor_lifts() -> Array[Dictionary]:
	if _town_builder == null:
		return []
	return _town_builder.get_outdoor_lifts()


func get_outdoor_chests() -> Array[Dictionary]:
	if _town_builder == null:
		return []
	return _town_builder.get_outdoor_chests()


func get_interactive_seats() -> Array[Dictionary]:
	if _town_builder == null:
		return []
	return _town_builder.get_interactive_seats()


# ---------------------------------------------------------------------------
# Internal Utilities
# ---------------------------------------------------------------------------
func _find_animation_player_recursive(root: Node) -> AnimationPlayer:
	if root == null:
		return null
	if root is AnimationPlayer:
		return root as AnimationPlayer
	for ch in root.get_children():
		var found := _find_animation_player_recursive(ch)
		if found != null:
			return found
	return null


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
