extends Node3D
class_name FF9PlazaController

const MorningwindTown3DBuilderScript := preload("res://scripts/town/morningwind_town_3d_builder.gd")
const FF9LocalBgAnimsScript := preload("res://scripts/town/ff9_local_bg_anims.gd")
const FF9SpeechBubbleScript := preload("res://scripts/ui/ff9_speech_bubble.gd")
const TitleOverlayScript := preload("res://scripts/ui/title_overlay.gd")

const CLOUD_SKY_SHADER_PATH := "res://shaders/ff9_cloud_sky.gdshader"
const AUDIO_SETTINGS_OVERLAY_PATH := "res://scripts/ui/audio_settings_overlay.gd"
const EVENT_CG_OVERLAY_PATH := "res://scripts/ui/event_cg_overlay.gd"
const DIALOGUE_RUNNER_PATH := "res://scripts/dialogue/dialogue_runner.gd"
const V3_BARON_MODEL_PATH := "res://assets/chars_v3/v3_baron_ai.glb"
const V3_LINA_MODEL_PATH := "res://assets/chars_v3/v3_lina_ai.glb"
const CAMERA_AUDIT_JSON_PATH := "res://../docs/camera_audit_inputs.json"

const CAM_DAMP_SPEED := 8.5
const CAM_PRESET_LERP_SPEED := 5.8

const LOOKDEV_PRESETS := {
	"1a_sunlit_cel": {
		"label": "1A 暖阳卡通",
		"pitch_deg": -21.5,
		"distance": 11.4,
		"fov": 41.0,
		"focus_offset": Vector3(0.0, 1.80, -1.25),
		"sun_color": Color("#FFE8C2"),
		"sun_energy": 1.08,
		"sun_rot": Vector3(-46.0, 32.0, 0.0),
		"ambient_contrib": 0.48,
		"fill_color": Color("#B4A4D4"),
		"fill_energy": 0.26,
		"sky_zenith": Color("#2878B0"),
		"sky_mid": Color("#55ABD6"),
		"sky_horizon": Color("#BBE3E8"),
		"sky_sun_glow": Color("#FFF0C0"),
		"fog_color": Color("#D6EEF9"),
		"glow_intensity": 0.24,
		"use_dof": false,
	},
	"1b_tiltshift_diorama": {
		"label": "1B 微缩箱庭",
		"pitch_deg": -27.5,
		"distance": 13.2,
		"fov": 31.5,
		"focus_offset": Vector3(0.0, 1.65, -1.10),
		"sun_color": Color("#FFB668"),
		"sun_energy": 1.22,
		"sun_rot": Vector3(-32.0, 44.0, 0.0),
		"ambient_contrib": 0.48,
		"fill_color": Color("#B4A4D4"),
		"fill_energy": 0.28,
		"sky_zenith": Color("#2B4870"),
		"sky_mid": Color("#5E738B"),
		"sky_horizon": Color("#F2B87E"),
		"sky_sun_glow": Color("#FFD996"),
		"fog_color": Color("#F4CFA4"),
		"glow_intensity": 0.40,
		"use_dof": true,
	},
}

const ZONE_LABELS := {
	"cam_01_plaza_main": "主广场喷泉",
	"cam_02_bakery_east": "东侧面包杂货铺",
	"cam_03_north_gate": "北门石阶高台",
	"cam_04_south_avenue": "南入口迎宾大道",
	"cam_05_inn_courtyard_sw": "西南酒馆庭院",
	"cam_06_blacksmith_alley_nw": "西北铁匠工坊",
	"cam_07_windmill_terrace_ne": "东北风车高台",
}

const DIALOGUE_MIN_DIST := 1.22
const DIALOGUE_SAFE_DIST := 1.38
const DOORWAY_THRESHOLDS := [
	{"name": "inn", "pos": Vector3(-7.8, 0.0, 4.1), "radius": 1.15},
	{"name": "bakery", "pos": Vector3(10.1, 0.0, 6.1), "radius": 1.15},
	{"name": "mayor_manor", "pos": Vector3(6.6, 0.6, -11.3), "radius": 1.15},
	{"name": "windmill", "pos": Vector3(13.9, 0.6, -11.3), "radius": 1.15},
]

const BG_SEARCH_DIRS := [
	"res://assets/backgrounds/ff9_plaza",
	"res://../deliverables/round4_part2/backgrounds",
	"res://../deliverables/round4_part1/backgrounds",
]

# 7 Fixed FF9-Style Cameras covering all of Morningwind Town with Hysteresis Zones
const CAMERA_DEFS := [
	{
		"id": "cam_01_plaza_main",
		"short": "cam_01",
		"label": "晨风镇主广场",
		"pos": Vector3(0.0, 6.8, 15.2),
		"target": Vector3(0.0, 1.1, 0.2),
		"fov": 38.0,
		"depth_near": 8.0,
		"depth_far": 37.0,
		"zone_aabb": {"min": [-5.6, 0.0, -4.8], "max": [5.4, 3.0, 8.8], "min_x": -5.6, "max_x": 5.4, "min_z": -4.8, "max_z": 8.8, "elevation_y": 0.0},
		"hysteresis_rule": "Default center plaza: x in [-5.6, 5.4], z in [-4.8, 8.8]",
	},
	{
		"id": "cam_02_bakery_east",
		"short": "cam_02",
		"label": "东侧面包杂货铺",
		"pos": Vector3(-2.6, 5.6, 13.0),
		"target": Vector3(7.6, 1.2, 4.2),
		"fov": 38.0,
		"depth_near": 7.5,
		"depth_far": 34.0,
		"zone_aabb": {"min": [5.4, 0.0, -4.8], "max": [17.3, 3.0, 10.8], "min_x": 5.4, "max_x": 17.3, "min_z": -4.8, "max_z": 10.8, "elevation_y": 0.0},
		"hysteresis_rule": "Enter x > 5.4 (z >= -4.8), exit x < 4.4 or z < -4.8",
	},
	{
		"id": "cam_03_north_gate",
		"short": "cam_03",
		"label": "北门石阶高台",
		"pos": Vector3(-4.2, 6.4, 2.6),
		"target": Vector3(1.2, 1.6, -9.2),
		"fov": 40.0,
		"depth_near": 6.0,
		"depth_far": 29.0,
		"zone_aabb": {"min": [-5.6, 0.0, -14.8], "max": [4.8, 3.6, -4.8], "min_x": -5.6, "max_x": 4.8, "min_z": -14.8, "max_z": -4.8, "elevation_y": 0.6},
		"hysteresis_rule": "Enter z < -4.8 (x in [-5.6, 4.8]), exit z > -3.8 or x < -5.6 or x > 4.8",
	},
	{
		"id": "cam_04_south_avenue",
		"short": "cam_04",
		"label": "南入口迎宾大道",
		"pos": Vector3(4.6, 5.6, 23.4),
		"target": Vector3(-0.2, 1.4, 11.4),
		"fov": 42.0,
		"depth_near": 5.5,
		"depth_far": 36.0,
		"zone_aabb": {"min": [-4.4, 0.0, 8.8], "max": [4.4, 3.2, 17.0], "min_x": -4.4, "max_x": 4.4, "min_z": 8.8, "max_z": 17.0, "elevation_y": 0.16},
		"hysteresis_rule": "Enter z > 8.8 (x >= -5.6), exit z < 7.8 or x < -5.6",
	},
	{
		"id": "cam_05_inn_courtyard_sw",
		"short": "cam_05",
		"label": "西南酒馆庭院",
		"pos": Vector3(-1.6, 6.4, 17.0),
		"target": Vector3(-10.0, 2.5, 6.2),
		"fov": 46.0,
		"depth_near": 4.5,
		"depth_far": 32.0,
		"zone_aabb": {"min": [-15.5, 0.0, 1.2], "max": [-5.6, 3.2, 13.8], "min_x": -15.5, "max_x": -5.6, "min_z": 1.2, "max_z": 13.8, "elevation_y": 0.0},
		"hysteresis_rule": "Enter x < -5.6 and z > 1.2, exit x > -4.6 or z <= 0.4",
	},
	{
		"id": "cam_06_blacksmith_alley_nw",
		"short": "cam_06",
		"label": "西北铁匠铺工坊",
		"pos": Vector3(-1.6, 6.2, 4.4),
		"target": Vector3(-10.6, 1.8, -6.2),
		"fov": 45.0,
		"depth_near": 4.5,
		"depth_far": 32.0,
		"zone_aabb": {"min": [-15.5, 0.0, -14.1], "max": [-5.6, 3.6, 1.2], "min_x": -15.5, "max_x": -5.6, "min_z": -14.1, "max_z": 1.2, "elevation_y": 0.0},
		"hysteresis_rule": "Enter x < -5.6 and z <= 1.2, exit x > -4.6 or z > 2.0",
	},
	{
		"id": "cam_07_windmill_terrace_ne",
		"short": "cam_07",
		"label": "东北风车与镇长高台",
		"pos": Vector3(1.6, 6.4, 0.2),
		"target": Vector3(11.6, 3.0, -11.6),
		"fov": 46.0,
		"depth_near": 4.5,
		"depth_far": 34.0,
		"zone_aabb": {"min": [4.8, 0.0, -14.1], "max": [17.7, 3.6, -4.8], "min_x": 4.8, "max_x": 17.7, "min_z": -14.1, "max_z": -4.8, "elevation_y": 0.6},
		"hysteresis_rule": "Enter x > 4.8 and z < -4.8, exit x < 3.8 or z > -3.8",
	},
]

# Exact dialogue lines preserved verbatim from Round 3
const NPC_DEFS := [
	{
		"id": "morris",
		"name": "镇长莫里斯",
		"title": "晨风镇镇长",
		"model": "res://assets/chars_v3/v3_morris_ai.glb",
		"fallback_model": "res://assets/models/chars/npc_morris.glb",
		"pos": Vector3(2.4, 0.0, 1.4),
		"yaw_deg": 160.0,
		"expressions": [1, 0, 2, 1],
		"lines": [
			"欢迎回到晨风镇，艾伦！最近北门外聚集了不少魔物，镇里的商队都暂时停下来了。",
			"你看广场周围——西南边是老酒馆，东北石阶高台上的镇长官邸与风车磨坊今天也在迎风运转呢。",
			"你的同伴莉娜和巴隆已经在北门外先一步侦察了，出发前可以去东南角的面包杂货铺找米娅问问补给。",
			"沿着中央喷泉往北直走穿过石城门就能迎战魔物，祝你们凯旋！"
		]
	},
	{
		"id": "mia",
		"name": "少女米娅",
		"title": "面包杂货铺",
		"model": "res://assets/chars_v3/v3_mia_ai.glb",
		"fallback_model": "res://assets/models/chars/npc_mia.glb",
		"pos": Vector3(7.8, 0.0, 5.6),
		"yaw_deg": 135.0,
		"expressions": [1, 0, 2, 3],
		"lines": [
			"早安，艾伦！刚出炉的蜂蜜面包香气飘满整条街呢，你准备出北门巡逻吗？",
			"我往你的行囊里放好了 4 份治疗草药和 3 瓶魔力以太，战斗中按【道具】就能立刻使用哦。",
			"还有个小诀窍：战斗中全队共享一条【极限槽】，攻击和受伤都会攒满它，100% 时能发动金色合击必杀！",
			"巴隆会用重盾守住前排，莉娜的星辉愈疗能同时治疗全队，快去北门外和他们汇合吧！"
		]
	}
]

var whitebox: MorningwindTown3DBuilderScript = null
var local_anims: Node3D = null
var player: TownPlayer = null
var active_cam: Camera3D = null
var active_cam_id: String = "cam_01_plaza_main"
var follow_cam: Camera3D = null # Single smooth-follow 3D diorama camera

var demo_camera_override: bool = false
var manual_cam_lock: bool = false

var _cam_defs_by_id: Dictionary = {}
var _lookdev_preset: String = "1a_sunlit_cel"
var _cloud_sky_mat: ShaderMaterial = null
var _tiltshift_attrs: CameraAttributesPractical = null

var _cam_focus_cur: Vector3 = Vector3.ZERO
var _cam_initialized: bool = false
var _cam_pitch_cur: float = -21.5
var _cam_pitch_target: float = -21.5
var _cam_dist_cur: float = 11.4
var _cam_dist_target: float = 11.4
var _cam_fov_cur: float = 41.0
var _cam_fov_target: float = 41.0
var _cam_focus_offset_cur: Vector3 = Vector3(0.0, 1.80, -1.25)
var _cam_focus_offset_target: Vector3 = Vector3(0.0, 1.80, -1.25)
var _cam_guard_pitch_extra: float = 0.0
var _cam_guard_dist_pull: float = 0.0

var _npcs_root: Node3D = null
var _npc_records: Array[Dictionary] = []

var _dialogue_active: bool = false
var _dialogue_starting: bool = false
var _dialogue_session_id: int = 0
var _npc_turn_tween: Tween = null
var _active_npc: Dictionary = {}
var _dialogue_idx: int = 0
var _nearby_npc: Dictionary = {}
var _exit_triggered: bool = false
var _export_running: bool = false
var _title_active: bool = false
var _audio_overlay_was_open: bool = false
var _doorway_cooldowns: Dictionary = {}

# HUD nodes
var _hud_layer: CanvasLayer = null
var _hud_root: Control = null
var _top_panel: PanelContainer = null
var _top_vbox: VBoxContainer = null
var _title_lbl: Label = null
var _lookdev_btn: Button = null
var _audio_hint_btn: Button = null
var _prompt_panel: PanelContainer = null
var _prompt_label: Label = null
var _speech_bubble: Control = null
var _title_overlay: TitleOverlay = null
var _audio_overlay: Node = null
var _status_label: Label = null
var _cam_badge_label: Label = null

# Prologue Story Mode runtime nodes & state
var _event_cg_overlay: CanvasLayer = null
var _dialogue_runner: CanvasLayer = null
var _story_actor_map: Dictionary = {}
var _baron_npc_node: Node3D = null
var _lina_npc_node: Node3D = null
var _story_beat_active: String = ""
var _story_dialogue_busy: bool = false
var _story_interact_cooldown: float = 0.0
var _north_gate_guard_cooldown: float = 0.0


func _ready() -> void:
	_configure_environment()
	_setup_cameras()
	_build_whitebox()
	_setup_local_animations()
	_spawn_player()
	_mount_npcs()
	_sync_tracked_grass_actors()
	_build_hud()
	_mount_audio_settings_overlay()
	_init_story_prologue_systems()

	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_signal("ui_scale_changed"):
		if not gs.is_connected("ui_scale_changed", Callable(self, "_on_ui_scale_changed")):
			gs.connect("ui_scale_changed", Callable(self, "_on_ui_scale_changed"))

	set_lookdev_preset("1a_sunlit_cel", false)
	var initial_cam := "cam_03_north_gate" if GameState.town_spawn_mode == "north_return" else "cam_01_plaza_main"
	switch_camera(initial_cam, false)

	if _has_cmdline_flag("--dump-camera-audit"):
		_export_running = true
		_dump_camera_audit.call_deferred()
	elif _has_cmdline_flag("--r4-walk-demo"):
		_init_town_audio_and_title(true)
		_run_r4_walk_demo.call_deferred()
	elif _has_cmdline_flag("--capture-spacing-test"):
		_run_capture_spacing_cli.call_deferred()
	else:
		_init_town_audio_and_title(false)


func _has_cmdline_flag(flag: String) -> bool:
	var all_args := PackedStringArray()
	all_args.append_array(OS.get_cmdline_args())
	all_args.append_array(OS.get_cmdline_user_args())
	return flag in all_args


func _configure_environment() -> void:
	SceneEnvironmentHelper.configure_lighting_and_sky(self, false)
	var sun := get_node_or_null("SunLight") as DirectionalLight3D
	if sun != null:
		sun.rotation_degrees = Vector3(-46.0, 32.0, 0.0)
		sun.light_color = Color("#FFE8C2")
		sun.light_energy = 1.08
		sun.shadow_bias = 0.018
		sun.shadow_normal_bias = 0.65
		sun.shadow_blur = 1.6
		sun.light_cull_mask = 0xFFFFFFFF

	var fill := get_node_or_null("LavenderFillLight") as DirectionalLight3D
	if fill == null:
		fill = DirectionalLight3D.new()
		fill.name = "LavenderFillLight"
		add_child(fill)
	fill.rotation_degrees = Vector3(-28.0, -142.0, 0.0)
	fill.light_color = Color("#B4A4D4")
	fill.light_energy = 0.26
	fill.shadow_enabled = false
	fill.light_cull_mask = 2

	var world_env := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env != null and world_env.environment != null:
		var env := world_env.environment
		env.ambient_light_sky_contribution = 0.48
		env.glow_hdr_threshold = 1.45
		var sky_sh := ResourceLoader.load(CLOUD_SKY_SHADER_PATH) as Shader
		if sky_sh != null:
			var smat := ShaderMaterial.new()
			smat.shader = sky_sh
			smat.set_shader_parameter("cloud_coverage", 0.44)
			smat.set_shader_parameter("cloud_drift_speed", 0.011)
			smat.set_shader_parameter("sunbeam_strength", 0.16)
			smat.set_shader_parameter("cloud_lit_color", Color("#FFF8E0"))
			smat.set_shader_parameter("cloud_mid_color", Color("#EED19F"))
			smat.set_shader_parameter("cloud_shadow_color", Color("#8A9EB0"))
			var sky := Sky.new()
			sky.sky_material = smat
			env.sky = sky
			_cloud_sky_mat = smat

	_tiltshift_attrs = CameraAttributesPractical.new()
	_tiltshift_attrs.dof_blur_far_enabled = true
	_tiltshift_attrs.dof_blur_far_distance = 15.5
	_tiltshift_attrs.dof_blur_far_transition = 6.5
	_tiltshift_attrs.dof_blur_near_enabled = true
	_tiltshift_attrs.dof_blur_near_distance = 6.8
	_tiltshift_attrs.dof_blur_near_transition = 2.8
	_tiltshift_attrs.dof_blur_amount = 0.14


func _build_whitebox() -> void:
	whitebox = MorningwindTown3DBuilderScript.new()
	whitebox.name = "MorningwindTown3D"
	add_child(whitebox)
	whitebox.build_town(follow_cam)
	if whitebox.north_exit_area != null:
		whitebox.north_exit_area.body_entered.connect(_on_north_exit_entered)


func get_terrain_height(x: float, z: float) -> float:
	if whitebox != null and whitebox.has_method("get_terrain_height"):
		return float(whitebox.get_terrain_height(x, z))
	return 0.0


func _setup_local_animations() -> void:
	local_anims = FF9LocalBgAnimsScript.new()
	local_anims.name = "LocalBgAnims"
	add_child(local_anims)
	local_anims.setup(whitebox.anim_anchors, whitebox.windmill_blades)


func _setup_cameras() -> void:
	_cam_defs_by_id.clear()
	for cdef in CAMERA_DEFS:
		_cam_defs_by_id[str(cdef["id"])] = cdef

	follow_cam = get_node_or_null("FollowCamera") as Camera3D
	if follow_cam == null:
		follow_cam = Camera3D.new()
		follow_cam.name = "FollowCamera"
		add_child(follow_cam)
	follow_cam.fov = 41.0
	follow_cam.near = 0.2
	follow_cam.far = 220.0
	follow_cam.current = true
	active_cam = follow_cam


func set_lookdev_preset(preset_id: String, smooth: bool = true) -> void:
	var resolved_id := preset_id if LOOKDEV_PRESETS.has(preset_id) else "1a_sunlit_cel"
	_lookdev_preset = resolved_id
	var cfg: Dictionary = LOOKDEV_PRESETS[resolved_id]

	_cam_pitch_target = float(cfg["pitch_deg"])
	_cam_dist_target = float(cfg["distance"])
	_cam_fov_target = float(cfg["fov"])
	_cam_focus_offset_target = cfg["focus_offset"]

	var sun := get_node_or_null("SunLight") as DirectionalLight3D
	if sun != null:
		sun.light_color = cfg["sun_color"]
		sun.light_energy = float(cfg["sun_energy"])
		sun.rotation_degrees = cfg["sun_rot"]

	var fill := get_node_or_null("LavenderFillLight") as DirectionalLight3D
	if fill != null:
		fill.light_color = cfg["fill_color"]
		fill.light_energy = float(cfg["fill_energy"])

	var world_env := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env != null and world_env.environment != null:
		var env := world_env.environment
		env.ambient_light_sky_contribution = float(cfg["ambient_contrib"])
		env.fog_light_color = cfg["fog_color"]
		env.glow_intensity = float(cfg["glow_intensity"])

	if _cloud_sky_mat != null:
		_cloud_sky_mat.set_shader_parameter("sky_zenith_color", cfg["sky_zenith"])
		_cloud_sky_mat.set_shader_parameter("sky_mid_color", cfg["sky_mid"])
		_cloud_sky_mat.set_shader_parameter("sky_horizon_color", cfg["sky_horizon"])
		_cloud_sky_mat.set_shader_parameter("sky_sun_glow_color", cfg["sky_sun_glow"])

	if follow_cam != null:
		follow_cam.attributes = _tiltshift_attrs if bool(cfg["use_dof"]) else null

	if whitebox != null:
		for fg_node in whitebox.preset_1b_hide_fg:
			if is_instance_valid(fg_node):
				fg_node.visible = (resolved_id != "1b_tiltshift_diorama")

	if not smooth:
		_cam_pitch_cur = _cam_pitch_target
		_cam_dist_cur = _cam_dist_target
		_cam_fov_cur = _cam_fov_target
		_cam_focus_offset_cur = _cam_focus_offset_target
		_cam_guard_pitch_extra = 0.0
		_cam_guard_dist_pull = 0.0
		_update_follow_camera(0.0, true)

	if _lookdev_btn != null:
		_lookdev_btn.text = "[V] 画风: %s" % str(cfg["label"])
	_refresh_cam_badge()


func toggle_lookdev_preset() -> void:
	var next_id := "1b_tiltshift_diorama" if _lookdev_preset == "1a_sunlit_cel" else "1a_sunlit_cel"
	set_lookdev_preset(next_id, true)


func get_lookdev_preset() -> String:
	return _lookdev_preset


func _update_follow_camera(delta: float, snap_immediate: bool = false) -> void:
	if follow_cam == null or demo_camera_override:
		return
	var p_pos := Vector3(0.0, 0.0, 5.8)
	if player != null and is_instance_valid(player):
		if player.has_method("get_smooth_position"):
			p_pos = player.get_smooth_position()
		else:
			p_pos = player.global_position
	var do_snap := snap_immediate or not _cam_initialized or delta >= 0.99 or (p_pos + _cam_focus_offset_target).distance_squared_to(_cam_focus_cur) > 12.25
	if do_snap:
		_cam_focus_offset_cur = _cam_focus_offset_target
		_cam_pitch_cur = _cam_pitch_target
		_cam_dist_cur = _cam_dist_target
		_cam_fov_cur = _cam_fov_target
		_cam_focus_cur = p_pos + _cam_focus_offset_cur
		_cam_initialized = true
	else:
		var t_pos := 1.0 - exp(-CAM_DAMP_SPEED * delta)
		var t_pre := 1.0 - exp(-CAM_PRESET_LERP_SPEED * delta)
		_cam_focus_offset_cur = _cam_focus_offset_cur.lerp(_cam_focus_offset_target, t_pre)
		_cam_focus_cur = _cam_focus_cur.lerp(p_pos + _cam_focus_offset_cur, t_pos)
		_cam_pitch_cur = lerpf(_cam_pitch_cur, _cam_pitch_target, t_pre)
		_cam_dist_cur = lerpf(_cam_dist_cur, _cam_dist_target, t_pre)
		_cam_fov_cur = lerpf(_cam_fov_cur, _cam_fov_target, t_pre)

	# Sightline Guard: smoothly lift pitch / pull distance slightly if a solid building/wall blocks Aren
	var desired_guard_pitch := 0.0
	var desired_guard_dist := 0.0
	var world3d := get_world_3d()
	if world3d != null and world3d.direct_space_state != null:
		var space := world3d.direct_space_state
		var chest := p_pos + Vector3(0.0, 1.20, 0.0)
		var base_pitch_rad := deg_to_rad(-_cam_pitch_cur)
		var base_offset := Vector3(0.0, sin(base_pitch_rad) * _cam_dist_cur, cos(base_pitch_rad) * _cam_dist_cur)
		var cand_cam := _cam_focus_cur + base_offset
		var rq := PhysicsRayQueryParameters3D.create(chest, cand_cam)
		rq.collision_mask = 1
		if player != null and is_instance_valid(player):
			rq.exclude = [player.get_rid()]
		rq.collide_with_bodies = true
		rq.collide_with_areas = false
		var hit := space.intersect_ray(rq)
		if not hit.is_empty():
			var col_node := hit.get("collider") as Node
			var cname := col_node.name.to_lower() if col_node != null else ""
			if ("building_" in cname) or ("wall" in cname) or ("bound" in cname) or ("gate" in cname):
				var hit_dist := chest.distance_to(hit["position"] as Vector3)
				desired_guard_pitch = clampf(-28.0 - _cam_pitch_cur, -6.5, 0.0)
				desired_guard_dist = clampf(_cam_dist_cur - maxf(8.8, hit_dist * 0.92), 0.0, 2.6)

	if do_snap:
		_cam_guard_pitch_extra = desired_guard_pitch
		_cam_guard_dist_pull = desired_guard_dist
	else:
		var t_guard := 1.0 - exp(-6.5 * delta)
		_cam_guard_pitch_extra = lerpf(_cam_guard_pitch_extra, desired_guard_pitch, t_guard)
		_cam_guard_dist_pull = lerpf(_cam_guard_dist_pull, desired_guard_dist, t_guard)

	var eff_pitch := clampf(_cam_pitch_cur + _cam_guard_pitch_extra, -34.0, -16.0)
	var eff_dist := maxf(8.8, _cam_dist_cur - _cam_guard_dist_pull)
	var pitch_rad := deg_to_rad(-eff_pitch)
	var offset := Vector3(0.0, sin(pitch_rad) * eff_dist, cos(pitch_rad) * eff_dist)
	follow_cam.global_position = _cam_focus_cur + offset
	follow_cam.look_at(_cam_focus_cur, Vector3.UP)
	follow_cam.fov = _cam_fov_cur


func switch_camera(cam_id: String, _allow_latch: bool = true) -> void:
	if not _cam_defs_by_id.has(cam_id):
		return
	active_cam_id = cam_id
	if follow_cam != null:
		active_cam = follow_cam
		follow_cam.current = true
		if demo_camera_override:
			var cdef: Dictionary = _cam_defs_by_id[cam_id]
			follow_cam.fov = float(cdef["fov"])
			follow_cam.global_position = cdef["pos"]
			follow_cam.look_at(cdef["target"], Vector3.UP)
	if player != null:
		player.set_active_camera(follow_cam, false)
	if _speech_bubble != null:
		_speech_bubble.update_camera(follow_cam)
	if _dialogue_runner != null and _dialogue_runner.has_method("bind_actors"):
		_dialogue_runner.call("bind_actors", _story_actor_map, follow_cam, player)
	_refresh_cam_badge()


func _refresh_cam_badge() -> void:
	if _cam_badge_label == null:
		return
	var zone_cn: String = str(ZONE_LABELS.get(active_cam_id, "主广场喷泉"))
	var cfg: Dictionary = LOOKDEV_PRESETS.get(_lookdev_preset, LOOKDEV_PRESETS["1a_sunlit_cel"])
	var preset_cn: String = str(cfg.get("label", "1A 暖阳卡通"))
	_cam_badge_label.text = "晨风镇3D · %s · %s" % [zone_cn, preset_cn]


func _sync_tracked_grass_actors() -> void:
	if whitebox == null or not whitebox.has_method("set_tracked_grass_actors"):
		return
	var actors: Array[Node3D] = []
	if player != null and is_instance_valid(player):
		actors.append(player)
	for rec in _npc_records:
		var n := rec.get("node") as Node3D
		if n != null and is_instance_valid(n):
			actors.append(n)
	whitebox.set_tracked_grass_actors(actors)


func _spawn_player() -> void:
	player = get_node_or_null("Player") as TownPlayer
	if player == null:
		player = TownPlayer.new()
		player.name = "Player"
		add_child(player)

	if GameState.town_spawn_mode == "north_return":
		player.global_position = Vector3(0.0, 0.60, -12.2)
		player.set_facing_yaw(PI)
	else:
		player.global_position = Vector3(0.0, 0.0, 5.8)
		player.set_facing_yaw(0.0)
	_set_render_layers_recursive(player, 3)


func _set_render_layers_recursive(node: Node, mask: int) -> void:
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = mask
	for ch in node.get_children():
		_set_render_layers_recursive(ch, mask)


func _mount_npcs() -> void:
	_npcs_root = get_node_or_null("NPCsRoot") as Node3D
	if _npcs_root == null:
		_npcs_root = Node3D.new()
		_npcs_root.name = "NPCsRoot"
		add_child(_npcs_root)

	_npc_records.clear()
	for ndef in NPC_DEFS:
		var npc_node := Node3D.new()
		npc_node.name = "NPC_" + ndef["id"]
		npc_node.position = ndef["pos"]
		npc_node.rotation_degrees.y = ndef["yaw_deg"]
		_npcs_root.add_child(npc_node)

		var ap: AnimationPlayer = null
		var model_path: String = ndef["model"]
		var using_v3_ai := ResourceLoader.exists(model_path)
		if not using_v3_ai:
			model_path = ndef.get("fallback_model", "")
		if not model_path.is_empty() and ResourceLoader.exists(model_path):
			var packed := ResourceLoader.load(model_path) as PackedScene
			if packed != null:
				var inst := packed.instantiate() as Node3D
				var pivot := Node3D.new()
				pivot.name = "ModelPivot"
				# v3 AI Rig_Medium NPCs face +Z; flip 180 inside pivot so NPC node -Z matches dialogue look yaw
				if using_v3_ai:
					pivot.rotation_degrees.y = 180.0
				pivot.add_child(inst)
				npc_node.add_child(pivot)

				var aabb := _compute_mesh_aabb(inst)
				var applied_scale := 1.0
				if aabb.size.y > 0.2:
					applied_scale = 0.74 if (using_v3_ai and aabb.size.y > 1.95) else 1.0
					inst.scale = Vector3.ONE * applied_scale
					inst.position.y = -aabb.position.y * applied_scale

				MaterialStylizer.stylize_node(inst, "character", true)
				if using_v3_ai:
					MaterialStylizer.enable_face_atlas(inst, false)
				ap = MaterialStylizer.setup_character_animations(inst, true)
				_apply_relaxed_npc_idle(inst, ap)
				MaterialStylizer.play_anim(ap, "idle", 0.0, true)
				if ap != null:
					ap.advance(0.22)
				MaterialStylizer.attach_contact_shadow_disc(npc_node, 0.42, 0.36)
				print("[FF9Plaza] Mounted NPC %s -> %s (scale=%.2f, raw_h=%.3f, world_h=%.3f)" % [
					ndef["id"], model_path, applied_scale, aabb.size.y, aabb.size.y * applied_scale
				])

		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.42
		cyl.height = 1.65
		cs.shape = cyl
		cs.position = Vector3(0.0, 0.82, 0.0)
		sb.add_child(cs)
		npc_node.add_child(sb)

		var rec: Dictionary = ndef.duplicate(true)
		rec["node"] = npc_node
		rec["anim_player"] = ap
		rec["collider_rid"] = sb.get_rid()
		_npc_records.append(rec)
	_set_render_layers_recursive(_npcs_root, 3)


func _apply_relaxed_npc_idle(inst: Node3D, ap: AnimationPlayer) -> void:
	if inst == null or ap == null:
		return
	var sk := inst.find_child("Skeleton3D", true, false) as Skeleton3D
	if sk == null:
		return
	var src_name := MaterialStylizer.resolve_anim_name(ap, "idle")
	if src_name.is_empty():
		return
	var src_anim := ap.get_animation(src_name)
	if src_anim == null:
		return

	ap.play(src_name, 0.0)
	ap.seek(0.0, true)
	sk.force_update_all_bone_transforms()

	var relaxed := src_anim.duplicate() as Animation
	relaxed.loop_mode = Animation.LOOP_LINEAR

	var arm_targets := [
		{"bone": "upperarm.l", "dir": Vector3(0.22, -0.96, 0.16).normalized()},
		{"bone": "upperarm.r", "dir": Vector3(-0.22, -0.96, 0.16).normalized()},
		{"bone": "lowerarm.l", "dir": Vector3(0.09, -0.92, 0.38).normalized()},
		{"bone": "lowerarm.r", "dir": Vector3(-0.09, -0.92, 0.38).normalized()},
	]
	for item in arm_targets:
		_retarget_arm_track_to_dir(sk, relaxed, str(item["bone"]), item["dir"] as Vector3)

	var lib_name := ""
	if "/" in src_name:
		lib_name = src_name.get_slice("/", 0)
	var def_lib: AnimationLibrary = ap.get_animation_library("") if ap.has_animation_library("") else ap.get_animation_library(lib_name)
	if def_lib == null:
		def_lib = AnimationLibrary.new()
		ap.add_animation_library("", def_lib)
	for alias in ["idle", "Idle"]:
		if def_lib.has_animation(alias):
			def_lib.remove_animation(alias)
	def_lib.add_animation("idle", relaxed)


func _retarget_arm_track_to_dir(sk: Skeleton3D, anim: Animation, bone_name: String, desired_dir: Vector3) -> void:
	var bi := sk.find_bone(bone_name)
	if bi < 0:
		return
	var target_ti := -1
	var suffix := ":" + bone_name
	for ti in range(anim.get_track_count()):
		if anim.track_get_type(ti) != Animation.TYPE_ROTATION_3D:
			continue
		var p := str(anim.track_get_path(ti))
		if p == bone_name or p.ends_with(suffix):
			target_ti = ti
			break
	if target_ti < 0:
		return

	var parent_idx := sk.get_bone_parent(bi)
	var parent_basis := sk.get_bone_global_pose(parent_idx).basis if parent_idx >= 0 else Basis.IDENTITY
	var cur_basis := sk.get_bone_global_pose(bi).basis
	var cur_dir := cur_basis.y.normalized()
	var dot_val := clampf(cur_dir.dot(desired_dir), -1.0, 1.0)
	var q_delta_world := Quaternion.IDENTITY
	if dot_val < -0.999:
		q_delta_world = Quaternion(Vector3.FORWARD, PI)
	elif dot_val < 0.9999:
		q_delta_world = Quaternion(cur_dir, desired_dir)

	var new_global_basis := (Basis(q_delta_world) * cur_basis).orthonormalized()
	var new_local_q := (parent_basis.inverse() * new_global_basis).orthonormalized().get_rotation_quaternion()

	var key_cnt := anim.track_get_key_count(target_ti)
	if key_cnt > 0:
		var q0_val: Variant = anim.track_get_key_value(target_ti, 0)
		var q0: Quaternion = q0_val if (q0_val is Quaternion) else sk.get_bone_pose_rotation(bi)
		var q0_inv := q0.inverse()
		for ki in range(key_cnt):
			var qk_val: Variant = anim.track_get_key_value(target_ti, ki)
			if qk_val is Quaternion:
				var q_rel := q0_inv * (qk_val as Quaternion)
				anim.track_set_key_value(target_ti, ki, (new_local_q * q_rel).normalized())
	sk.set_bone_pose_rotation(bi, new_local_q)
	sk.force_update_all_bone_transforms()


func _get_ui_scale() -> float:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.get("ui_scale") != null:
		return clampf(float(gs.get("ui_scale")), 0.8, 1.8)
	return 1.25


func _on_ui_scale_changed(_new_scale: float) -> void:
	_apply_hud_ui_scale()


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "TownHUD"
	add_child(_hud_layer)

	_hud_root = Control.new()
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.theme = GameState.ui_theme
	_hud_layer.add_child(_hud_root)

	_top_panel = PanelContainer.new()
	_top_panel.name = "LocationPanel"
	_top_panel.position = Vector2(28, 22)
	_top_panel.custom_minimum_size = Vector2(640, 0)
	_top_panel.theme_type_variation = &"LocationPanel"
	_hud_root.add_child(_top_panel)

	_top_vbox = VBoxContainer.new()
	_top_vbox.add_theme_constant_override("separation", 5)
	_top_panel.add_child(_top_vbox)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 12)
	_top_vbox.add_child(title_row)

	_title_lbl = Label.new()
	_title_lbl.theme_type_variation = &"TitleLabel"
	_title_lbl.text = "晨风镇广场  ·  Morningwind"
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(_title_lbl)

	_lookdev_btn = Button.new()
	_lookdev_btn.name = "LookdevPresetBtn"
	_lookdev_btn.theme_type_variation = &"SubCommandButton"
	_lookdev_btn.focus_mode = Control.FOCUS_NONE
	_lookdev_btn.text = "[V] 画风: 1A 暖阳卡通"
	_lookdev_btn.pressed.connect(toggle_lookdev_preset)
	title_row.add_child(_lookdev_btn)

	_audio_hint_btn = Button.new()
	_audio_hint_btn.name = "AudioSettingsHintBtn"
	_audio_hint_btn.theme_type_variation = &"SubCommandButton"
	_audio_hint_btn.focus_mode = Control.FOCUS_NONE
	_audio_hint_btn.text = "♪ [M] 音量/署名"
	_audio_hint_btn.pressed.connect(_toggle_audio_settings_overlay)
	title_row.add_child(_audio_hint_btn)

	_status_label = Label.new()
	_status_label.add_theme_color_override("font_color", Color("#2A1E1B"))
	_top_vbox.add_child(_status_label)
	_refresh_status_text()

	_cam_badge_label = Label.new()
	_cam_badge_label.theme_type_variation = &"HintLabel"
	_cam_badge_label.add_theme_color_override("font_color", Color("#7A4B1E"))
	_top_vbox.add_child(_cam_badge_label)
	_refresh_cam_badge()

	_prompt_panel = PanelContainer.new()
	_prompt_panel.name = "InteractPromptPanel"
	_prompt_panel.theme_type_variation = &"ParchmentCompact"
	_prompt_panel.anchor_left = 0.5
	_prompt_panel.anchor_right = 0.5
	_prompt_panel.anchor_top = 1.0
	_prompt_panel.anchor_bottom = 1.0
	_prompt_panel.visible = false
	_hud_root.add_child(_prompt_panel)

	_prompt_label = Label.new()
	_prompt_label.theme_type_variation = &"TitleLabel"
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_color_override("font_color", Color("#5E3415"))
	_prompt_panel.add_child(_prompt_label)

	# FF9 Overhead Speech Bubble + 2D Portrait UI (replaces old 3D dialogue close-up bar)
	_speech_bubble = FF9SpeechBubbleScript.new()
	_speech_bubble.name = "FF9SpeechBubble"
	if _speech_bubble.has_method("set_player_node"):
		_speech_bubble.set_player_node(player)
	_hud_root.add_child(_speech_bubble)

	_title_overlay = TitleOverlayScript.new()
	_title_overlay.name = "TitleOverlay"
	_title_overlay.start_requested.connect(_on_title_start_requested)
	_title_overlay.title_dismissed.connect(_on_title_dismissed)
	_title_overlay.audio_settings_requested.connect(_toggle_audio_settings_overlay)
	_hud_root.add_child(_title_overlay)

	_apply_hud_ui_scale()


func _apply_hud_ui_scale() -> void:
	var sc := _get_ui_scale()
	if _top_panel != null:
		_top_panel.position = Vector2(28.0, 22.0)
		_top_panel.custom_minimum_size = Vector2(700.0 * sc, 0.0)
	if _top_vbox != null:
		_top_vbox.add_theme_constant_override("separation", roundi(5.0 * sc))
	if _title_lbl != null:
		_title_lbl.add_theme_font_size_override("font_size", roundi(22.0 * sc))
	if _lookdev_btn != null:
		_lookdev_btn.add_theme_font_size_override("font_size", roundi(14.0 * sc))
		_lookdev_btn.custom_minimum_size = Vector2(0.0, roundi(30.0 * sc))
	if _audio_hint_btn != null:
		_audio_hint_btn.add_theme_font_size_override("font_size", roundi(14.0 * sc))
		_audio_hint_btn.custom_minimum_size = Vector2(0.0, roundi(30.0 * sc))
	if _status_label != null:
		_status_label.add_theme_font_size_override("font_size", roundi(18.0 * sc))
	if _cam_badge_label != null:
		_cam_badge_label.add_theme_font_size_override("font_size", roundi(16.0 * sc))
	if _prompt_panel != null:
		var half_w := 240.0 * sc
		var bot_gap := 64.0 * sc
		var box_h := 68.0 * sc
		_prompt_panel.offset_left = -half_w
		_prompt_panel.offset_right = half_w
		_prompt_panel.offset_bottom = -bot_gap
		_prompt_panel.offset_top = -(bot_gap + box_h)
	if _prompt_label != null:
		_prompt_label.add_theme_font_size_override("font_size", roundi(21.0 * sc))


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


func _should_skip_title_overlay() -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	if GameState.is_auto_demo or GameState.is_benchmark or GameState.is_verify_edge:
		return true
	if not GameState.preview_path.is_empty() or not GameState.capture_dir.is_empty():
		return true
	if GameState.town_spawn_mode == "north_return":
		return true
	if GameState.story_mode and GameState.prologue_stage != "p0_s01_morris":
		return true
	for flag in [
		"--dump-camera-audit",
		"--export-whitebox-passes",
		"--verify-stage-a",
		"--verify-bg-fidelity",
		"--capture-r4-stills",
		"--capture-r4-p2",
		"--r4-walk-demo",
		"--r4-full-tour",
		"--capture-after",
		"--capture-spacing-test",
		"--skip-title",
	]:
		if _has_cmdline_flag(flag):
			return true
	return false


func _init_town_audio_and_title(force_skip_title: bool = false) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		var fountain_node := whitebox.get_node_or_null("CentralFountain") as Node3D if whitebox != null else null
		var trough_info: Dictionary = whitebox.anim_anchors.get("blacksmith_trough", {}) if whitebox != null else {}
		var trough_pos: Vector3 = trough_info.get("pos", Vector3(-7.3, 0.69, -4.2))
		if am.has_method("attach_town_spatial_sources"):
			am.call("attach_town_spatial_sources", fountain_node, trough_pos)
		if am.has_method("set_ambient_mode"):
			am.call("set_ambient_mode", "town", 0.8)

	var skip_title := force_skip_title or _should_skip_title_overlay()
	if skip_title:
		_title_active = false
		if _title_overlay != null:
			_title_overlay.close_title_immediate()
		if _top_panel != null:
			_top_panel.visible = true
		if am != null and am.has_method("play_bgm"):
			var resume_town := (GameState.town_spawn_mode == "north_return")
			var fade_t := 0.90 if resume_town else 0.40
			am.call("play_bgm", "town", fade_t, resume_town)
	else:
		_title_active = true
		if player != null:
			player.input_locked = true
		if _top_panel != null:
			_top_panel.visible = false
		if _prompt_panel != null:
			_prompt_panel.visible = false
		if am != null and am.has_method("play_bgm"):
			am.call("play_bgm", "title", 0.65, false)
		if _title_overlay != null:
			_title_overlay.open_title()


func _on_title_start_requested() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_bgm"):
		am.call("play_bgm", "town", 0.85, false)


func _on_title_dismissed() -> void:
	_title_active = false
	if _top_panel != null:
		_top_panel.visible = true
	if player != null and not _is_any_dialogue_active() and not _exit_triggered and not _is_audio_overlay_open():
		player.input_locked = false


func _refresh_status_text() -> void:
	if _status_label == null:
		return
	if GameState.story_mode:
		match GameState.prologue_stage:
			"p0_s01_morris":
				_status_label.text = "序章 · 与喷泉旁的镇长莫里斯交谈 · [WASD/Shift] 移动  [E/空格] 对话"
			"p0_s01_mia":
				_status_label.text = "序章 · 前往东南角面包杂货铺找米娅领取补给 · [WASD/Shift] 移动  [E/空格] 对话"
			"p0_s02_north_gate":
				_status_label.text = "序章 · 登上北阶高台，与巴隆和莉娜汇合 · [WASD/Shift] 移动"
			"p0_s03_grassland":
				_status_label.text = "序章 · 穿过北门石城门，前往镇北草原迎战魔物"
			"prologue_cleared":
				_status_label.text = "序章已通关 · 晨风镇自由探索中（胜场：%d） · [WASD/Shift/E]" % GameState.battles_won
			_:
				_status_label.text = "序章进行中 · [WASD/Shift] 移动  [E/空格] 对话"
		return
	if GameState.battles_won > 0:
		_status_label.text = "北门魔物已击退（胜场：%d） · [WASD] 移动  [Shift] 奔跑  [E/空格] 对话" % GameState.battles_won
	else:
		_status_label.text = "目标：与镇长莫里斯、少女米娅交谈，登上北阶穿城门出镇迎战 · [WASD/Shift/E]"


func _process(delta: float) -> void:
	if _export_running:
		return
	if _story_interact_cooldown > 0.0:
		_story_interact_cooldown = maxf(0.0, _story_interact_cooldown - delta)
	if _north_gate_guard_cooldown > 0.0:
		_north_gate_guard_cooldown = maxf(0.0, _north_gate_guard_cooldown - delta)

	var audio_open := _is_audio_overlay_open()
	if _title_overlay != null and _title_overlay.visible:
		_title_overlay.set_input_blocked(audio_open)
	if audio_open != _audio_overlay_was_open:
		_audio_overlay_was_open = audio_open
		if player != null:
			if audio_open:
				player.input_locked = true
				player.demo_move_dir = Vector2.ZERO
			elif not _title_active and not _is_any_dialogue_active() and not _exit_triggered:
				player.input_locked = false

	_update_follow_camera(delta, false)
	_update_camera_zones()
	_check_story_north_gate_trigger()
	_update_nearby_npc()
	_update_doorway_chimes(delta)


func _update_doorway_chimes(delta: float) -> void:
	for k in _doorway_cooldowns.keys():
		var rem := float(_doorway_cooldowns[k]) - delta
		if rem <= 0.0:
			_doorway_cooldowns.erase(k)
		else:
			_doorway_cooldowns[k] = rem
	if player == null or _title_active or _dialogue_active or _exit_triggered:
		return
	var p := player.global_position
	for dw in DOORWAY_THRESHOLDS:
		var dname := str(dw["name"])
		if _doorway_cooldowns.has(dname):
			continue
		var dpos: Vector3 = dw["pos"]
		var rad: float = float(dw["radius"])
		var hdist := Vector2(p.x - dpos.x, p.z - dpos.z).length()
		if hdist <= rad and absf(p.y - dpos.y) <= 0.65:
			_doorway_cooldowns[dname] = 4.5
			_play_town_sfx("door_open")


func _play_town_sfx(sfx_key: String, pitch_jitter: float = 0.03, volume_db_offset: float = 0.0) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.call("play_sfx", sfx_key, pitch_jitter, volume_db_offset)


func _update_contact_shadow_uniforms() -> void:
	# Contact shadow discs are attached directly to Player and NPCs via MaterialStylizer.attach_contact_shadow_disc.
	pass


func _update_camera_zones() -> void:
	if demo_camera_override or manual_cam_lock or _is_any_dialogue_active() or player == null:
		return
	var p := player.global_position
	var next_cam := active_cam_id

	match active_cam_id:
		"cam_01_plaza_main":
			if p.z > 8.8 and p.x >= -5.6:
				next_cam = "cam_04_south_avenue"
			elif p.x < -5.6 and p.z > 1.2:
				next_cam = "cam_05_inn_courtyard_sw"
			elif p.x < -5.6 and p.z <= 1.2:
				next_cam = "cam_06_blacksmith_alley_nw"
			elif p.z < -4.8 and p.x > 4.8:
				next_cam = "cam_07_windmill_terrace_ne"
			elif p.z < -4.8:
				next_cam = "cam_03_north_gate"
			elif p.x > 5.4:
				next_cam = "cam_02_bakery_east"
		"cam_02_bakery_east":
			if p.z < -4.8 and p.x > 4.8:
				next_cam = "cam_07_windmill_terrace_ne"
			elif p.z < -4.8:
				next_cam = "cam_03_north_gate"
			elif p.z > 8.8 and p.x < 4.8:
				next_cam = "cam_04_south_avenue"
			elif p.x < 4.4:
				next_cam = "cam_01_plaza_main"
		"cam_03_north_gate":
			if p.x < -5.6:
				next_cam = "cam_06_blacksmith_alley_nw"
			elif p.x > 4.8:
				next_cam = "cam_07_windmill_terrace_ne"
			elif p.z > -3.8:
				if p.x > 5.4:
					next_cam = "cam_02_bakery_east"
				else:
					next_cam = "cam_01_plaza_main"
		"cam_04_south_avenue":
			if p.x < -5.6:
				next_cam = "cam_05_inn_courtyard_sw"
			elif p.z < 7.8:
				if p.x > 5.4:
					next_cam = "cam_02_bakery_east"
				else:
					next_cam = "cam_01_plaza_main"
		"cam_05_inn_courtyard_sw":
			if p.z <= 0.4:
				next_cam = "cam_06_blacksmith_alley_nw"
			elif p.x > -4.6:
				if p.z > 8.8:
					next_cam = "cam_04_south_avenue"
				elif p.z < -4.8:
					next_cam = "cam_03_north_gate"
				else:
					next_cam = "cam_01_plaza_main"
		"cam_06_blacksmith_alley_nw":
			if p.z > 2.0:
				next_cam = "cam_05_inn_courtyard_sw"
			elif p.x > -4.6:
				if p.z < -4.8:
					next_cam = "cam_03_north_gate"
				else:
					next_cam = "cam_01_plaza_main"
		"cam_07_windmill_terrace_ne":
			if p.x < 3.8:
				if p.z < -3.8:
					next_cam = "cam_03_north_gate"
				else:
					next_cam = "cam_01_plaza_main"
			elif p.z > -3.8:
				if p.x > 4.4:
					next_cam = "cam_02_bakery_east"
				else:
					next_cam = "cam_01_plaza_main"

	if next_cam != active_cam_id:
		switch_camera(next_cam, false)


func _update_nearby_npc() -> void:
	if player == null or _is_any_dialogue_active() or _title_active:
		if _prompt_panel != null:
			_prompt_panel.visible = false
		return

	var best_npc: Dictionary = {}
	var best_dist := 3.25
	for rec in _npc_records:
		var npc_node: Node3D = rec["node"]
		var d := player.global_position.distance_to(npc_node.global_position)
		if d < best_dist:
			best_dist = d
			best_npc = rec

	_nearby_npc = best_npc
	if _prompt_panel != null:
		if not best_npc.is_empty():
			_prompt_label.text = "[E / 空格] 与 %s 对话" % best_npc["name"]
			_prompt_panel.visible = true
		else:
			_prompt_panel.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if _export_running or _title_active or _is_audio_overlay_open():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kev := event as InputEventKey
		if kev.keycode == KEY_V:
			toggle_lookdev_preset()
			return
		if demo_camera_override:
			var key_map := {
				KEY_F1: "cam_01_plaza_main",
				KEY_F2: "cam_02_bakery_east",
				KEY_F3: "cam_03_north_gate",
				KEY_F4: "cam_04_south_avenue",
				KEY_F5: "cam_05_inn_courtyard_sw",
				KEY_F6: "cam_06_blacksmith_alley_nw",
				KEY_F7: "cam_07_windmill_terrace_ne",
			}
			if key_map.has(kev.keycode):
				manual_cam_lock = true
				switch_camera(key_map[kev.keycode], false)
				return
			elif kev.keycode == KEY_F8:
				manual_cam_lock = false
				return
	if _is_story_dialogue_active():
		return
	if event.is_action_pressed("interact"):
		if _story_interact_cooldown > 0.0:
			return
		trigger_interact()


func trigger_interact() -> void:
	if _exit_triggered or _title_active or _is_audio_overlay_open():
		return
	if _is_story_dialogue_active():
		if _dialogue_runner != null and _dialogue_runner.has_method("advance_or_confirm"):
			_dialogue_runner.call("advance_or_confirm")
		return
	if _dialogue_active:
		advance_dialogue()
	elif not _nearby_npc.is_empty():
		start_dialogue(_nearby_npc)


func start_dialogue_by_id(npc_id: String) -> bool:
	for rec in _npc_records:
		if rec["id"] == npc_id:
			start_dialogue(rec)
			return true
	return false


func start_dialogue(npc_rec: Dictionary) -> void:
	if _exit_triggered or _title_active:
		return
	_dialogue_session_id += 1
	var my_session := _dialogue_session_id

	_active_npc = npc_rec
	_dialogue_idx = 0
	_dialogue_active = true
	_dialogue_starting = true

	if npc_rec["id"] == "morris":
		GameState.talked_morris = true
	elif npc_rec["id"] == "mia":
		GameState.talked_mia = true

	if _prompt_panel != null:
		_prompt_panel.visible = false

	var npc_node := npc_rec.get("node") as Node3D
	var npc_rid: RID = npc_rec.get("collider_rid", RID())
	if player == null or npc_node == null:
		_dialogue_starting = false
		_play_town_sfx("dialogue_pop")
		_show_dialogue_line()
		return

	player.input_locked = true
	player.demo_move_dir = Vector2.ZERO
	player.demo_sprint = false

	var p_xz := Vector2(player.global_position.x, player.global_position.z)
	var n_xz := Vector2(npc_node.global_position.x, npc_node.global_position.z)
	var dist_before := p_xz.distance_to(n_xz)

	var target_spot := player.global_position
	var needs_step_back := dist_before < DIALOGUE_MIN_DIST
	if needs_step_back:
		target_spot = _find_safe_dialogue_spot(npc_node, npc_rid, player)

	# Smoothly rotate NPC over ~0.18s toward player's target position
	var dir_to_p := target_spot - npc_node.global_position
	dir_to_p.y = 0.0
	if dir_to_p.length_squared() > 0.0004:
		var start_yaw := npc_node.rotation.y
		var target_yaw := atan2(-dir_to_p.x, -dir_to_p.z)
		if _npc_turn_tween != null and _npc_turn_tween.is_valid():
			_npc_turn_tween.kill()
		_npc_turn_tween = create_tween()
		_npc_turn_tween.tween_method(
			func(t: float):
				if is_instance_valid(npc_node):
					npc_node.rotation.y = lerp_angle(start_yaw, target_yaw, t),
			0.0, 1.0, 0.18
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	if needs_step_back:
		player.start_scripted_dialogue_step(target_spot, npc_node.global_position, 0.26)
		var wait_s := 0.0
		while player.is_scripted_move_active() and wait_s < 0.42:
			if my_session != _dialogue_session_id or not is_inside_tree() or not _dialogue_active:
				return
			await get_tree().physics_frame
			wait_s += get_physics_process_delta_time()
		# Ensure NPC turn tween finishes too if slightly behind
		if _npc_turn_tween != null and _npc_turn_tween.is_valid() and _npc_turn_tween.is_running():
			await _npc_turn_tween.finished
	else:
		player.face_toward_point(npc_node.global_position)
		if _npc_turn_tween != null and _npc_turn_tween.is_valid() and _npc_turn_tween.is_running():
			await _npc_turn_tween.finished

	if my_session != _dialogue_session_id or not is_inside_tree() or not _dialogue_active:
		return

	player.face_toward_point(npc_node.global_position)
	var final_dir := player.global_position - npc_node.global_position
	final_dir.y = 0.0
	if final_dir.length_squared() > 0.0004:
		npc_node.rotation.y = atan2(-final_dir.x, -final_dir.z)

	var dist_after := Vector2(player.global_position.x, player.global_position.z).distance_to(
		Vector2(npc_node.global_position.x, npc_node.global_position.z)
	)
	print("[DIALOGUE-SPACING] before=%.3fm after=%.3fm (npc=%s)" % [dist_before, dist_after, str(npc_rec.get("id", ""))])

	_dialogue_starting = false
	_play_town_sfx("dialogue_pop")
	if GameState.story_mode and _dialogue_runner != null:
		if _dispatch_story_npc_dialogue(npc_rec):
			return
	# Keep current fixed camera & pre-rendered painting untouched (no 3D close-up zoom!)
	_show_dialogue_line()


func _find_safe_dialogue_spot(npc_node: Node3D, npc_rid: RID, p_node: TownPlayer) -> Vector3:
	var npc_pos := npc_node.global_position
	var p_pos := p_node.global_position
	var base_dir := Vector3(p_pos.x - npc_pos.x, 0.0, p_pos.z - npc_pos.z)
	if base_dir.length_squared() < 0.0004:
		# Fallback to NPC's current facing (-Z)
		base_dir = Vector3(-npc_node.global_basis.z.x, 0.0, -npc_node.global_basis.z.z)
	if base_dir.length_squared() < 0.0004:
		base_dir = Vector3(0.0, 0.0, 1.0)
	base_dir = base_dir.normalized()

	var world_3d := get_world_3d()
	if world_3d == null:
		return Vector3(npc_pos.x + base_dir.x * DIALOGUE_SAFE_DIST, p_pos.y, npc_pos.z + base_dir.z * DIALOGUE_SAFE_DIST)
	var space := world_3d.direct_space_state
	if space == null:
		return Vector3(npc_pos.x + base_dir.x * DIALOGUE_SAFE_DIST, p_pos.y, npc_pos.z + base_dir.z * DIALOGUE_SAFE_DIST)

	var test_cyl := CylinderShape3D.new()
	test_cyl.radius = 0.39
	test_cyl.height = 1.25

	var shape_exclude: Array[RID] = [p_node.get_rid()]
	var ray_exclude: Array[RID] = [p_node.get_rid()]
	if npc_rid.is_valid():
		ray_exclude.append(npc_rid)

	var angle_offsets_deg := [0.0, 45.0, -45.0, 90.0, -90.0, 135.0, -135.0, 180.0]
	for target_dist in [DIALOGUE_SAFE_DIST, 1.28, 1.22]:
		for ang_deg in angle_offsets_deg:
			var cand_dir := base_dir.rotated(Vector3.UP, deg_to_rad(ang_deg))
			var cand_xz := Vector3(npc_pos.x + cand_dir.x * target_dist, p_pos.y, npc_pos.z + cand_dir.z * target_dist)

			# 1. Verify walkable floor near NPC elevation
			var floor_q := PhysicsRayQueryParameters3D.create(
				cand_xz + Vector3(0.0, 1.2, 0.0),
				cand_xz + Vector3(0.0, -0.8, 0.0)
			)
			floor_q.exclude = shape_exclude
			var floor_hit := space.intersect_ray(floor_q)
			if floor_hit.is_empty():
				continue
			var hit_y: float = (floor_hit["position"] as Vector3).y
			if absf(hit_y - npc_pos.y) > 0.35:
				continue
			var cand_pos := Vector3(cand_xz.x, hit_y, cand_xz.z)

			# 2. Verify player cylinder clearance at destination (no Fountain/OakTree/Bench/Bakery/Wall overlap)
			var sq := PhysicsShapeQueryParameters3D.new()
			sq.shape = test_cyl
			sq.transform = Transform3D(Basis.IDENTITY, cand_pos + Vector3(0.0, 0.90, 0.0))
			sq.exclude = shape_exclude
			var hits := space.intersect_shape(sq, 4)
			if not hits.is_empty():
				continue

			# 3. Verify path from player to candidate is unobstructed by environment colliders
			var path_q := PhysicsRayQueryParameters3D.create(
				p_pos + Vector3(0.0, 0.85, 0.0),
				cand_pos + Vector3(0.0, 0.85, 0.0)
			)
			path_q.exclude = ray_exclude
			var path_hit := space.intersect_ray(path_q)
			if not path_hit.is_empty():
				continue

			return cand_pos

	return Vector3(npc_pos.x + base_dir.x * DIALOGUE_SAFE_DIST, p_pos.y, npc_pos.z + base_dir.z * DIALOGUE_SAFE_DIST)


func _show_dialogue_line() -> void:
	if _speech_bubble == null or _active_npc.is_empty():
		return
	var lines: Array = _active_npc["lines"]
	if _dialogue_idx >= lines.size():
		close_dialogue()
		return
	var exprs: Array = _active_npc.get("expressions", [])
	var expr_idx: int = int(exprs[_dialogue_idx]) if _dialogue_idx < exprs.size() else 0
	var npc_node := _active_npc.get("node") as Node3D
	MaterialStylizer.set_face_expression(npc_node, expr_idx)
	_speech_bubble.show_line(
		npc_node,
		active_cam,
		str(_active_npc["id"]),
		str(_active_npc["name"]),
		str(_active_npc["title"]),
		str(lines[_dialogue_idx]),
		expr_idx,
		_dialogue_idx,
		lines.size(),
		player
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
	if _npc_turn_tween != null and _npc_turn_tween.is_valid():
		_npc_turn_tween.kill()
	if player != null and player.has_method("cancel_scripted_dialogue_step"):
		player.cancel_scripted_dialogue_step()
	if not _active_npc.is_empty():
		MaterialStylizer.set_face_expression(_active_npc.get("node") as Node, 0)
	_dialogue_active = false
	_active_npc = {}
	_story_interact_cooldown = 0.16
	if _speech_bubble != null:
		_speech_bubble.hide_bubble()
	if player != null and not _title_active and not _exit_triggered and not _is_audio_overlay_open() and not _is_story_dialogue_active():
		player.input_locked = false


func is_dialogue_active() -> bool:
	return _dialogue_active or _is_story_dialogue_active()


func is_dialogue_ready() -> bool:
	return (_dialogue_active and not _dialogue_starting) or (_is_story_dialogue_active() and not _dialogue_starting)


func get_dialogue_runner() -> CanvasLayer:
	return _dialogue_runner


func get_event_cg_overlay() -> CanvasLayer:
	return _event_cg_overlay


func test_dialogue_spacing_snap_check(npc_id: String = "morris") -> Dictionary:
	var target_rec: Dictionary = {}
	for rec in _npc_records:
		if str(rec.get("id", "")) == npc_id:
			target_rec = rec
			break
	if target_rec.is_empty() or player == null:
		return {"passed": false, "error": "missing_npc_or_player"}

	var npc_node := target_rec["node"] as Node3D
	var close_dir := Vector3(-0.7, 0.0, 0.7).normalized()
	player.global_position = npc_node.global_position + close_dir * 0.86
	player.face_toward_point(npc_node.global_position)
	await _wait_frames(2)

	var before_d := Vector2(player.global_position.x, player.global_position.z).distance_to(
		Vector2(npc_node.global_position.x, npc_node.global_position.z)
	)
	start_dialogue(target_rec)
	while _dialogue_starting and is_inside_tree():
		await get_tree().process_frame
	await _wait_frames(4)

	var after_d := Vector2(player.global_position.x, player.global_position.z).distance_to(
		Vector2(npc_node.global_position.x, npc_node.global_position.z)
	)
	var bubble_rects: Dictionary = _speech_bubble.call("get_bubble_debug_rects") if (_speech_bubble != null and _speech_bubble.has_method("get_bubble_debug_rects")) else {}
	var res := {
		"npc_id": npc_id,
		"before_dist_m": snappedf(before_d, 0.001),
		"after_dist_m": snappedf(after_d, 0.001),
		"passed": after_d >= 1.20,
		"bubble_rects": bubble_rects,
	}
	close_dialogue()
	await _wait_frames(2)
	return res


func capture_dialogue_spacing_comparison(out_dir: String = "", npc_id: String = "morris") -> Dictionary:
	if out_dir.is_empty():
		out_dir = ProjectSettings.globalize_path("res://../deliverables/round6_qa")
	DirAccess.make_dir_recursive_absolute(out_dir)

	var target_rec: Dictionary = {}
	for rec in _npc_records:
		if str(rec.get("id", "")) == npc_id:
			target_rec = rec
			break
	if target_rec.is_empty() or player == null:
		return {"passed": false, "error": "missing_npc_or_player"}

	var prev_override := demo_camera_override
	demo_camera_override = true
	var cam_id := "cam_01_plaza_main" if npc_id == "morris" else "cam_02_bakery_east"
	switch_camera(cam_id, false)

	var npc_node := target_rec["node"] as Node3D
	var close_dir := Vector3(-0.72, 0.0, 0.69).normalized()
	player.input_locked = true
	player.global_position = npc_node.global_position + close_dir * 0.84
	player.face_toward_point(npc_node.global_position)
	_update_contact_shadow_uniforms()
	await _wait_frames(6)

	var before_d := Vector2(player.global_position.x, player.global_position.z).distance_to(
		Vector2(npc_node.global_position.x, npc_node.global_position.z)
	)
	var before_path := out_dir.path_join("dialogue_spacing_before.png")
	(await _capture_viewport_image()).save_png(before_path)

	start_dialogue(target_rec)
	while _dialogue_starting and is_inside_tree():
		await get_tree().process_frame
	_update_contact_shadow_uniforms()
	await _wait_frames(8)

	var after_d := Vector2(player.global_position.x, player.global_position.z).distance_to(
		Vector2(npc_node.global_position.x, npc_node.global_position.z)
	)
	var after_path := out_dir.path_join("dialogue_spacing_after.png")
	(await _capture_viewport_image()).save_png(after_path)

	close_dialogue()
	await _wait_frames(3)
	demo_camera_override = prev_override
	return {
		"npc_id": npc_id,
		"before_dist_m": snappedf(before_d, 0.001),
		"after_dist_m": snappedf(after_d, 0.001),
		"before_path": before_path,
		"after_path": after_path,
		"passed": after_d >= 1.20,
	}


func _on_north_exit_entered(body: Node3D) -> void:
	if _exit_triggered or _export_running or body != player:
		return
	if GameState.story_mode:
		if not _is_north_gate_unlocked():
			if player != null:
				player.global_position = Vector3(clampf(player.global_position.x, -1.4, 1.4), 0.60, -13.2)
			if _north_gate_guard_cooldown <= 0.0 and not _is_any_dialogue_active():
				_north_gate_guard_cooldown = 1.25
				var guard_msg := "还没向莫里斯爷爷报到呢，先回广场喷泉旁和镇长聊聊再出发。"
				if GameState.prologue_stage == "p0_s01_mia":
					guard_msg = "出发巡逻前先去东南角的面包杂货铺，找米娅拿上防风护符和补给吧！"
				elif GameState.prologue_stage == "p0_s02_north_gate":
					guard_msg = "巴隆大叔和莉娜就在北门高台上等着，先和他们汇合吧！"
				_show_quick_player_bubble("艾伦", "晨风镇巡逻", guard_msg, 6)
			return
		if GameState.prologue_stage == "prologue_cleared":
			if player != null:
				player.global_position = Vector3(clampf(player.global_position.x, -1.4, 1.4), 0.60, -13.2)
			if _north_gate_guard_cooldown <= 0.0 and not _is_any_dialogue_active():
				_north_gate_guard_cooldown = 1.5
				_show_quick_player_bubble("艾伦", "晨风镇自由探索", "序章巡逻已圆满完成，现在可以在晨风镇里自由逛逛，或者从标题重新开启序章。", 1)
			return
		GameState.active_encounter_id = "p0_s03_grassland"

	_exit_triggered = true
	if player != null:
		player.input_locked = true
		player.demo_move_dir = Vector2.ZERO
	_play_town_sfx("door_open")
	print("[FF9Plaza] North Gate exit triggered -> entering Grassland Battle Scene (encounter=", GameState.active_encounter_id, ")")
	GameState.transition_to_battle(GameState.BATTLE_SCENE_PATH)


# ---------------------------------------------------------------------------
# Prologue Story Mode Integration (P0_S01..P0_S02 + North Gate Companions)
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

	if GameState.prologue_stage in ["p0_s02_north_gate", "p0_s03_grassland", "prologue_cleared"]:
		_ensure_north_gate_companions_spawned()

	_rebuild_story_actor_map()
	_refresh_status_text()


func _rebuild_story_actor_map() -> void:
	_story_actor_map.clear()
	if player != null and is_instance_valid(player):
		_story_actor_map["aren"] = player
	for rec in _npc_records:
		var nid := str(rec.get("id", ""))
		var nnode := rec.get("node") as Node3D
		if not nid.is_empty() and nnode != null and is_instance_valid(nnode):
			_story_actor_map[nid] = nnode
	if _dialogue_runner != null and _dialogue_runner.has_method("bind_actors"):
		_dialogue_runner.call("bind_actors", _story_actor_map, active_cam, player)


func _is_story_dialogue_active() -> bool:
	if _story_dialogue_busy:
		return true
	if _dialogue_runner != null and _dialogue_runner.has_method("is_active"):
		return bool(_dialogue_runner.call("is_active"))
	return false


func _is_any_dialogue_active() -> bool:
	return _dialogue_active or _is_story_dialogue_active()


func _is_north_gate_unlocked() -> bool:
	if not GameState.story_mode:
		return true
	return GameState.prologue_stage in ["p0_s03_grassland", "p0_s04_mill_hall", "p0_s05_gear_hall", "p0_s05_post_boss", "p0_s06_shaft", "prologue_cleared"]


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
			_show_quick_npc_reply(npc_rec, "米娅就在东南角的面包杂货铺，出发前快去她那儿领好补给吧！", 1)
			return true

	elif stage == "p0_s02_north_gate":
		if nid == "baron" or nid == "lina":
			_dialogue_active = false
			_start_story_p0_s02()
			return true
		elif nid == "morris":
			_show_quick_npc_reply(npc_rec, "巴隆和莉娜已经在北门石阶高台等你了，快沿中央石阶上去汇合吧！", 1)
			return true
		elif nid == "mia":
			_show_quick_npc_reply(npc_rec, "护符扣牢了吧？巴隆大叔和莉娜姐就在北门高台上，一路小心呀！", 1)
			return true

	elif stage == "p0_s03_grassland":
		var hint_map := {
			"baron": ["人在盾在，穿过北门就能迎敌了，走吧。", 5],
			"lina": ["北风里的以太杂音越来越清晰了，我们出北门查探吧！", 5],
			"morris": ["沿着中央喷泉往北直走穿过石城门就能迎战魔物，祝你们凯旋！", 1],
			"mia": ["战斗中随时能按【道具】用治疗草药和魔力以太，加油呀艾伦！", 1],
		}
		var pair: Array = hint_map.get(nid, ["北门外就是镇北草原，快去吧！", 0])
		_show_quick_npc_reply(npc_rec, str(pair[0]), int(pair[1]))
		return true

	elif stage == "prologue_cleared":
		var clear_map := {
			"morris": ["听说北风古磨坊里藏着旧式风琴雕壁和联邦高压表……晨风镇这次多亏你们守住了。", 1],
			"mia": ["平安回来就好！刚烤出炉的蜂蜜面包还温着，想吃随时来拿！", 1],
			"baron": ["那块「4-09」联邦压力表我贴身收着，等镇长查清风脉再往深井泵室探去。", 6],
			"lina": ["凯伊虽然甩烟雾弹撤走了，但那句提醒不像是敌人……大伙先休整一阵吧。", 5],
		}
		var c_pair: Array = clear_map.get(nid, ["微风轻轻吹过晨风镇广场。", 0])
		_show_quick_npc_reply(npc_rec, str(c_pair[0]), int(c_pair[1]))
		return true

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
	if player == null:
		return
	var quick_rec := {
		"id": "aren",
		"name": speaker_name,
		"title": title_txt,
		"node": player,
		"lines": [text],
		"expressions": [expr_idx],
	}
	_active_npc = quick_rec
	_dialogue_idx = 0
	_dialogue_active = true
	_dialogue_starting = false
	player.input_locked = true
	player.demo_move_dir = Vector2.ZERO
	_play_town_sfx("dialogue_pop")
	_show_dialogue_line()


func _ensure_north_gate_companions_spawned() -> void:
	if _npcs_root == null:
		return
	if not is_instance_valid(_baron_npc_node):
		_baron_npc_node = _spawn_story_companion("baron", "巴隆", "重装铁卫", V3_BARON_MODEL_PATH, Vector3(-2.15, 0.60, -10.6), Vector3(0.0, 0.60, -8.8))
	if not is_instance_valid(_lina_npc_node):
		_lina_npc_node = _spawn_story_companion("lina", "莉娜", "白魔导士", V3_LINA_MODEL_PATH, Vector3(2.15, 0.60, -10.6), Vector3(0.0, 0.60, -8.8))
	_set_render_layers_recursive(_npcs_root, 3)
	_rebuild_story_actor_map()
	_sync_tracked_grass_actors()


func _spawn_story_companion(uid: String, cname: String, ctitle: String, model_path: String, spawn_pos: Vector3, look_pt: Vector3) -> Node3D:
	var npc_node := Node3D.new()
	npc_node.name = "NPC_" + uid
	npc_node.position = spawn_pos
	var d := look_pt - spawn_pos
	d.y = 0.0
	if d.length_squared() > 0.001:
		npc_node.rotation.y = atan2(-d.x, -d.z)
	_npcs_root.add_child(npc_node)

	var ap: AnimationPlayer = null
	if ResourceLoader.exists(model_path):
		var packed := ResourceLoader.load(model_path) as PackedScene
		if packed != null:
			var inst := packed.instantiate() as Node3D
			var pivot := Node3D.new()
			pivot.name = "ModelPivot"
			pivot.rotation_degrees.y = 180.0 # v3 AI faces +Z -> align -Z forward
			pivot.add_child(inst)
			npc_node.add_child(pivot)

			var aabb := _compute_mesh_aabb(inst)
			if aabb.size.y > 0.2:
				var s := 0.74 if aabb.size.y > 1.95 else 1.0
				inst.scale = Vector3.ONE * s
				inst.position.y = -aabb.position.y * s

			MaterialStylizer.stylize_node(inst, "character", true)
			MaterialStylizer.enable_face_atlas(inst, false)
			ap = MaterialStylizer.setup_character_animations(inst, true)
			_apply_relaxed_npc_idle(inst, ap)
			MaterialStylizer.play_anim(ap, "idle", 0.0, true)
			if ap != null:
				ap.advance(0.22)
			MaterialStylizer.attach_contact_shadow_disc(npc_node, 0.42, 0.36)

	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.42
	cyl.height = 1.65
	cs.shape = cyl
	cs.position = Vector3(0.0, 0.82, 0.0)
	sb.add_child(cs)
	npc_node.add_child(sb)

	_npc_records.append({
		"id": uid,
		"name": cname,
		"title": ctitle,
		"model": model_path,
		"pos": spawn_pos,
		"yaw_deg": npc_node.rotation_degrees.y,
		"expressions": [0],
		"lines": ["……"],
		"node": npc_node,
		"anim_player": ap,
		"collider_rid": sb.get_rid(),
	})
	print("[FF9Plaza] Spawned story companion %s at %s" % [uid, str(spawn_pos)])
	return npc_node


func _check_story_north_gate_trigger() -> void:
	if not GameState.story_mode or GameState.prologue_stage != "p0_s02_north_gate":
		return
	if _title_active or _export_running or _exit_triggered or _is_any_dialogue_active() or _is_audio_overlay_open():
		return
	if player == null:
		return
	var p := player.global_position
	if p.z <= -8.8 and p.y >= 0.40 and p.x >= -4.8 and p.x <= 4.8:
		_start_story_p0_s02()


func _start_story_p0_s02() -> void:
	if _is_any_dialogue_active() or _exit_triggered:
		return
	_ensure_north_gate_companions_spawned()
	_story_dialogue_busy = true
	_story_beat_active = "p0_s02_north_gate"
	if _prompt_panel != null:
		_prompt_panel.visible = false
	if player != null:
		player.input_locked = true
		player.demo_move_dir = Vector2.ZERO
		player.demo_sprint = false
		player.face_toward_point(Vector3(0.0, 0.60, -10.6))
		if is_instance_valid(_baron_npc_node):
			var bd := player.global_position - _baron_npc_node.global_position
			bd.y = 0.0
			if bd.length_squared() > 0.001:
				_baron_npc_node.rotation.y = atan2(-bd.x, -bd.z)
		if is_instance_valid(_lina_npc_node):
			var ld := player.global_position - _lina_npc_node.global_position
			ld.y = 0.0
			if ld.length_squared() > 0.001:
				_lina_npc_node.rotation.y = atan2(-ld.x, -ld.z)
	switch_camera("cam_03_north_gate", false)
	_rebuild_story_actor_map()
	if _dialogue_runner != null:
		_dialogue_runner.call("start_scene", "P0_S02", "P0_S02_001", "")
	else:
		GameState.prologue_stage = "p0_s03_grassland"
		_finish_story_dialogue()


func _on_story_node_displayed(_scene_id: String, node_data: Dictionary) -> void:
	var sp_id := str(node_data.get("speaker_id", ""))
	var expr_idx := int(node_data.get("expr_idx", 0))
	var actor := _story_actor_map.get(sp_id, null) as Node
	if actor != null and is_instance_valid(actor):
		MaterialStylizer.set_face_expression(actor, expr_idx)


func _on_story_cg_state_changed(cg_id: String, active: bool) -> void:
	if active and not cg_id.is_empty():
		GameState.unlock_cg(cg_id)
	if _top_panel != null:
		_top_panel.visible = (not active) and (not _title_active)


func _on_story_cg_hud_toggled(hidden: bool) -> void:
	if _top_panel != null:
		_top_panel.visible = (not hidden) and (not _title_active) and not (_event_cg_overlay != null and _event_cg_overlay.has_method("is_cg_visible") and bool(_event_cg_overlay.call("is_cg_visible")))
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
		_ensure_north_gate_companions_spawned()
		_refresh_status_text()
	elif scene_id == "P0_S02" and GameState.prologue_stage == "p0_s02_north_gate":
		GameState.prologue_stage = "p0_s03_grassland"
		_refresh_status_text()
	_finish_story_dialogue()


func _finish_story_dialogue() -> void:
	_story_dialogue_busy = false
	_story_beat_active = ""
	_story_interact_cooldown = 0.18
	if _top_panel != null and not _title_active:
		_top_panel.visible = true
	for nid in _story_actor_map.keys():
		var n := _story_actor_map[nid] as Node
		if n != null and is_instance_valid(n):
			MaterialStylizer.set_face_expression(n, 0)
	if player != null and not _title_active and not _exit_triggered and not _is_audio_overlay_open() and not _dialogue_active:
		player.input_locked = false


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
		"scene": "town_ff9_plaza",
		"story_mode": GameState.story_mode,
		"prologue_stage": GameState.prologue_stage,
		"active_encounter_id": GameState.active_encounter_id,
		"story_flags": GameState.story_flags.duplicate(true),
		"key_items": Array(GameState.key_items),
		"unlocked_cgs": Array(GameState.unlocked_cgs),
		"north_gate_unlocked": _is_north_gate_unlocked(),
		"baron_spawned": is_instance_valid(_baron_npc_node),
		"lina_spawned": is_instance_valid(_lina_npc_node),
		"dialogue_active": _is_any_dialogue_active(),
		"dialogue_runner": runner_snap,
		"cg_visible": cg_vis,
		"active_cg_id": cg_id,
		"active_cam_id": active_cam_id,
		"lookdev_preset": _lookdev_preset,
		"player_pos": [player.global_position.x, player.global_position.y, player.global_position.z] if player != null else [0.0, 0.0, 0.0],
	}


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


# ---------------------------------------------------------------------------
# Audit Dump Interface (--dump-camera-audit) -> docs/camera_audit_inputs.json
# ---------------------------------------------------------------------------
func _vec3_arr(v: Vector3) -> Array:
	return [snappedf(v.x, 0.0001), snappedf(v.y, 0.0001), snappedf(v.z, 0.0001)]


func _dump_camera_audit() -> void:
	await _wait_frames(2)

	var sun := get_node_or_null("SunLight") as DirectionalLight3D
	var to_light_world := sun.global_basis.z.normalized() if sun != null else Vector3(-0.45, 0.67, 0.58).normalized()
	var ray_dir_world := -to_light_world

	var route_defs := _build_audit_routes_by_camera()
	var cam_records: Array = []

	for cdef in CAMERA_DEFS:
		var cid: String = cdef["id"]
		var c_pos: Vector3 = cdef["pos"]
		var c_tgt: Vector3 = cdef["target"]
		var c_xf := Transform3D(Basis.IDENTITY, c_pos).looking_at(c_tgt, Vector3.UP)
		var cam_fwd := (-c_xf.basis.z).normalized()
		var cam_right := c_xf.basis.x.normalized()
		var cam_up := c_xf.basis.y.normalized()
		var to_light_view := (c_xf.basis.inverse() * to_light_world).normalized()
		var rdata: Dictionary = route_defs.get(cid, {})
		var formatted_routes: Array = []
		for rt in rdata.get("routes", []):
			var wps: Array = rt.get("waypoints", [])
			if wps.size() >= 2:
				formatted_routes.append({
					"name": rt["name"],
					"label": rt["name"],
					"start": wps[0],
					"end": wps[wps.size() - 1],
					"waypoints": wps,
				})
		var cb_mat := [
			_vec3_arr(Vector3(c_xf.basis.x.x, c_xf.basis.y.x, c_xf.basis.z.x)),
			_vec3_arr(Vector3(c_xf.basis.x.y, c_xf.basis.y.y, c_xf.basis.z.y)),
			_vec3_arr(Vector3(c_xf.basis.x.z, c_xf.basis.y.z, c_xf.basis.z.z)),
		]

		cam_records.append({
			"id": cid,
			"short": cdef["short"],
			"label": cdef["label"],
			"pos": _vec3_arr(c_pos),
			"target": _vec3_arr(cdef["target"]),
			"fov": float(cdef["fov"]),
			"fov_deg": float(cdef["fov"]),
			"width": 1920,
			"height": 1080,
			"depth_near": float(cdef["depth_near"]),
			"depth_far": float(cdef["depth_far"]),
			"basis": cb_mat,
			"forward_world": _vec3_arr(cam_fwd),
			"right_world": _vec3_arr(cam_right),
			"up_world": _vec3_arr(cam_up),
			"to_light_dir_view": _vec3_arr(to_light_view),
			"zone_aabb": cdef["zone_aabb"],
			"hysteresis_rule": cdef["hysteresis_rule"],
			"key_points_dict": rdata.get("key_points", {}),
			"routes": formatted_routes,
		})

	var obstacle_list: Array = []
	for obs in whitebox.registered_obstacles:
		var sb := obs["node"] as StaticBody3D
		if sb == null:
			continue
		var xf := sb.global_transform
		var shape_t: String = obs["shape"]
		if shape_t == "cylinder":
			var r: float = float(obs["radius"])
			var h: float = float(obs["height"])
			obstacle_list.append({
				"name": sb.name,
				"semantic_id": obs["semantic_id"],
				"is_boundary": bool(obs.get("is_boundary", false)),
				"shape": "cylinder",
				"center": _vec3_arr(xf.origin),
				"radius": snappedf(r, 0.001),
				"height": snappedf(h, 0.001),
				"min_y": snappedf(xf.origin.y - h * 0.5, 0.001),
				"max_y": snappedf(xf.origin.y + h * 0.5, 0.001),
			})
		else:
			var sz: Vector3 = obs["size"]
			var hx := sz.x * 0.5
			var hy := sz.y * 0.5
			var hz := sz.z * 0.5
			var corners_local: Array[Vector3] = [
				Vector3(-hx, 0.0, -hz),
				Vector3(hx, 0.0, -hz),
				Vector3(hx, 0.0, hz),
				Vector3(-hx, 0.0, hz),
			]
			var fp_xz: Array = []
			for cl: Vector3 in corners_local:
				var cw: Vector3 = xf * cl
				fp_xz.append([snappedf(cw.x, 0.0001), snappedf(cw.z, 0.0001)])
			var ob_basis := [
				_vec3_arr(Vector3(xf.basis.x.x, xf.basis.y.x, xf.basis.z.x)),
				_vec3_arr(Vector3(xf.basis.x.y, xf.basis.y.y, xf.basis.z.y)),
				_vec3_arr(Vector3(xf.basis.x.z, xf.basis.y.z, xf.basis.z.z)),
			]
			obstacle_list.append({
				"name": sb.name,
				"semantic_id": obs["semantic_id"],
				"is_boundary": bool(obs.get("is_boundary", false)),
				"shape": "box",
				"kind": "box",
				"center": _vec3_arr(xf.origin),
				"size": _vec3_arr(sz),
				"basis": ob_basis,
				"yaw_deg": snappedf(rad_to_deg(atan2(xf.basis.z.x, xf.basis.z.z)), 0.01),
				"min_y": snappedf(xf.origin.y - hy, 0.001),
				"max_y": snappedf(xf.origin.y + hy, 0.001),
				"footprint_xz": fp_xz,
			})

	var walkable_list: Array = []
	for wk in whitebox.registered_walkables:
		var sb := wk["node"] as StaticBody3D
		if sb == null:
			continue
		var xf := sb.global_transform
		var shape_t: String = wk["shape"]
		if shape_t == "box":
			var sz: Vector3 = wk["size"]
			var hx := sz.x * 0.5
			var hy := sz.y * 0.5
			var hz := sz.z * 0.5
			var min_x := INF
			var max_x := -INF
			var min_z := INF
			var max_z := -INF
			var fp_xz: Array = []
			var wk_corners: Array[Vector3] = [
				Vector3(-hx, 0.0, -hz),
				Vector3(hx, 0.0, -hz),
				Vector3(hx, 0.0, hz),
				Vector3(-hx, 0.0, hz),
			]
			for cl: Vector3 in wk_corners:
				var cw: Vector3 = xf * cl
				min_x = minf(min_x, cw.x)
				max_x = maxf(max_x, cw.x)
				min_z = minf(min_z, cw.z)
				max_z = maxf(max_z, cw.z)
				fp_xz.append([snappedf(cw.x, 0.0001), snappedf(cw.z, 0.0001)])
			walkable_list.append({
				"name": sb.name,
				"shape": "box",
				"min_x": snappedf(min_x, 0.001),
				"max_x": snappedf(max_x, 0.001),
				"min_z": snappedf(min_z, 0.001),
				"max_z": snappedf(max_z, 0.001),
				"top_y": snappedf(xf.origin.y + hy, 0.001),
				"footprint_xz": fp_xz,
			})
		else:
			var entry: Dictionary = wk.duplicate(true)
			entry.erase("node")
			entry["name"] = sb.name
			walkable_list.append(entry)

	var npc_list: Array = []
	for rec in _npc_records:
		var np: Vector3 = rec["pos"]
		var interact_pt := np + (Vector3(0.4, 0.0, 1.15) if rec["id"] == "morris" else Vector3(-1.1, 0.0, 0.0))
		npc_list.append({
			"id": rec["id"],
			"name": rec["name"],
			"pos": _vec3_arr(np),
			"radius": 0.42,
			"height": 1.65,
			"interact_point": _vec3_arr(interact_pt),
		})

	var payload := {
		"schema_version": 1,
		"scene": "res://scenes/town_ff9_plaza.tscn",
		"whitebox_passes_dir": "deliverables/round4_part2/whitebox_passes",
		"player_capsule_radius_m": 0.36,
		"player_capsule_diameter_m": 0.72,
		"min_clearance_required_m": 0.85,
		"npc_collider_radius_m": 0.42,
		"sun_light": {
			"name": "SunLight",
			"rotation_degrees": _vec3_arr(sun.rotation_degrees if sun != null else Vector3(-42.0, -38.0, 0.0)),
			"light_color_hex": "#FFE5B8",
			"light_energy": snappedf(sun.light_energy if sun != null else 0.98, 0.001),
			"dir_toward_sun": _vec3_arr(to_light_world),
			"to_light_dir_world": _vec3_arr(to_light_world),
			"light_ray_dir_world": _vec3_arr(ray_dir_world),
		},
		"cameras": cam_records,
		"walkable_surfaces": walkable_list,
		"colliders": obstacle_list,
		"npcs": npc_list,
		"portals": {
			"north_exit": {
				"center": _vec3_arr(whitebox.north_exit_area.global_position if whitebox.north_exit_area != null else Vector3(0.0, 1.8, -14.9)),
				"size": [3.2, 2.4, 2.0],
			}
		},
	}

	var out_abs := ProjectSettings.globalize_path(CAMERA_AUDIT_JSON_PATH)
	DirAccess.make_dir_recursive_absolute(out_abs.get_base_dir())
	var f := FileAccess.open(out_abs, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "  "))
		f.close()
		print("[CAMERA-AUDIT-DUMP] Exported %d cameras, %d colliders, %d npcs -> %s" % [cam_records.size(), obstacle_list.size(), npc_list.size(), out_abs])
	else:
		push_error("[CAMERA-AUDIT-DUMP] Failed to open output file: " + out_abs)
	get_tree().quit(0)


func _build_audit_routes_by_camera() -> Dictionary:
	return {
		"cam_01_plaza_main": {
			"key_points": {
				"plaza_spawn": [0.8, 0.0, 5.8],
				"morris_interact": [2.8, 0.0, 2.55],
				"portal_east_bakery": [5.4, 0.0, 4.6],
				"portal_north_west_arc": [-2.0, 0.0, -4.8],
				"portal_north_east_arc": [2.4, 0.0, -4.8],
				"portal_south_ave": [0.0, 0.0, 8.8],
				"portal_sw_inn": [-5.6, 0.0, 2.2],
				"portal_nw_smithy": [-5.6, 0.0, -1.8],
				"fg_lamp_w_behind": [-3.2, 0.0, 6.4],
				"fg_lamp_e_behind": [3.6, 0.0, 6.2],
			},
			"routes": [
				{"name": "spawn_to_south_ave", "waypoints": [[0.8, 0.0, 5.8], [0.0, 0.0, 8.8]]},
				{"name": "spawn_to_morris", "waypoints": [[0.8, 0.0, 5.8], [2.8, 0.0, 2.55]]},
				{"name": "spawn_to_bakery_portal", "waypoints": [[0.8, 0.0, 5.8], [5.4, 0.0, 4.6]]},
				{"name": "plaza_to_north_west_arc", "waypoints": [[0.8, 0.0, 5.8], [-2.8, 0.0, 1.5], [-2.6, 0.0, -2.2], [-2.0, 0.0, -4.8]]},
				{"name": "plaza_to_north_east_arc", "waypoints": [[2.8, 0.0, 2.55], [3.6, 0.0, 1.2], [3.0, 0.0, -1.2], [2.4, 0.0, -4.8]]},
				{"name": "plaza_to_sw_inn", "waypoints": [[0.8, 0.0, 5.8], [-3.0, 0.0, 5.8], [-3.2, 0.0, 3.2], [-5.6, 0.0, 2.2]]},
				{"name": "plaza_to_nw_smithy", "waypoints": [[-2.6, 0.0, -1.8], [-5.6, 0.0, -1.8]]},
			],
		},
		"cam_02_bakery_east": {
			"key_points": {
				"portal_west_plaza": [5.4, 0.0, 4.6],
				"bench_bakery_gap": [7.7, 0.0, 3.45],
				"mia_interact": [6.8, 0.0, 5.6],
				"north_east_corridor": [9.6, 0.0, -2.0],
				"portal_ne_terrace": [16.1, 0.0, -4.8],
			},
			"routes": [
				{"name": "west_entry_to_mia", "waypoints": [[5.4, 0.0, 4.6], [6.8, 0.0, 5.6]]},
				{"name": "mia_through_bench_bakery_aisle", "waypoints": [[6.8, 0.0, 5.6], [7.7, 0.0, 3.45], [7.2, 0.0, -1.5]]},
				{"name": "bakery_to_east_terrace_stairs", "waypoints": [[7.7, 0.0, 3.45], [9.6, 0.0, -2.0], [16.1, 0.0, -4.8]]},
			],
		},
		"cam_03_north_gate": {
			"key_points": {
				"portal_south_plaza": [0.0, 0.0, -4.8],
				"central_stairs_mid": [0.0, 0.3, -7.5],
				"upper_terrace_hub": [0.0, 0.6, -10.0],
				"north_gate_exit": [0.0, 0.6, -14.6],
				"portal_ne_terrace": [4.8, 0.6, -10.0],
				"portal_nw_terrace": [-5.6, 0.6, -10.0],
			},
			"routes": [
				{"name": "plaza_up_stairs_to_gate", "waypoints": [[0.0, 0.0, -4.8], [0.0, 0.3, -7.5], [0.0, 0.6, -10.0], [0.0, 0.6, -14.6]]},
				{"name": "terrace_hub_to_ne", "waypoints": [[0.0, 0.6, -10.0], [4.8, 0.6, -10.0]]},
				{"name": "terrace_hub_to_nw", "waypoints": [[0.0, 0.6, -10.0], [-5.6, 0.6, -10.0]]},
			],
		},
		"cam_04_south_avenue": {
			"key_points": {
				"portal_north_plaza": [0.0, 0.0, 8.8],
				"boardwalk_entry": [0.0, 0.16, 10.6],
				"welcome_arch_center": [0.0, 0.16, 15.0],
				"fg_pillar_behind_w": [-1.4, 0.16, 16.2],
				"fg_pillar_behind_e": [1.4, 0.16, 16.2],
			},
			"routes": [
				{"name": "south_ave_main_walkway", "waypoints": [[0.0, 0.0, 8.8], [0.0, 0.16, 10.6], [0.0, 0.16, 15.0], [1.4, 0.16, 16.2]]},
				{"name": "south_ave_west_arc", "waypoints": [[0.0, 0.16, 12.6], [0.0, 0.16, 15.0], [-1.4, 0.16, 16.2]]},
			],
		},
		"cam_05_inn_courtyard_sw": {
			"key_points": {
				"portal_east_plaza": [-5.6, 0.0, 2.2],
				"inn_porch_front": [-6.7, 0.0, 4.6],
				"courtyard_south_behind_fg": [-7.0, 0.0, 11.2],
				"deck_stairs_base": [-9.3, 0.0, 10.6],
				"deck_east_edge": [-10.6, 0.24, 10.6],
				"deck_south_corner": [-11.5, 0.24, 12.6],
				"deck_north_corner": [-12.2, 0.24, 8.8],
			},
			"routes": [
				{"name": "plaza_to_inn_courtyard_south", "waypoints": [[-5.6, 0.0, 2.2], [-6.6, 0.0, 4.6], [-6.8, 0.0, 8.2], [-7.0, 0.0, 11.2]]},
				{"name": "courtyard_up_wooden_deck", "waypoints": [[-7.0, 0.0, 11.2], [-9.3, 0.0, 10.6], [-10.6, 0.24, 10.6], [-11.5, 0.24, 12.6]]},
				{"name": "deck_around_table", "waypoints": [[-10.6, 0.24, 10.6], [-11.2, 0.24, 9.2], [-12.2, 0.24, 8.8]]},
			],
		},
		"cam_06_blacksmith_alley_nw": {
			"key_points": {
				"portal_east_plaza": [-5.6, 0.0, -1.8],
				"fg_rack_behind": [-8.2, 0.0, -2.8],
				"trough_west_aisle": [-9.6, 0.0, -4.8],
				"anvil_work_spot": [-12.0, 0.0, -4.8],
				"weapon_rack_front": [-13.2, 0.0, -7.2],
				"west_stairs_mid": [-9.7, 0.3, -7.5],
				"blacksmith_porch": [-9.7, 0.6, -9.6],
				"portal_ne_gate_terrace": [-5.6, 0.6, -10.0],
			},
			"routes": [
				{"name": "plaza_into_smithy_yard", "waypoints": [[-5.6, 0.0, -2.2], [-9.2, 0.0, -2.8], [-9.6, 0.0, -4.8], [-9.6, 0.0, -3.5], [-12.0, 0.0, -3.6], [-12.0, 0.0, -4.8]]},
				{"name": "smithy_to_weapon_rack", "waypoints": [[-12.0, 0.0, -4.8], [-12.1, 0.0, -6.2], [-13.2, 0.0, -7.2]]},
				{"name": "smithy_up_west_stairs_to_terrace", "waypoints": [[-9.6, 0.0, -4.8], [-9.7, 0.3, -7.5], [-9.7, 0.6, -9.6], [-5.6, 0.6, -10.0]]},
			],
		},
		"cam_07_windmill_terrace_ne": {
			"key_points": {
				"portal_west_terrace": [4.8, 0.6, -10.0],
				"mayor_manor_front": [7.2, 0.6, -10.0],
				"pergola_behind": [9.9, 0.6, -10.0],
				"windmill_door_front": [13.2, 0.6, -10.2],
				"overlook_balustrade": [15.5, 0.6, -9.8],
				"east_stairs_base": [16.1, 0.0, -5.8],
				"portal_south_bakery": [8.0, 0.0, -4.8],
			},
			"routes": [
				{"name": "terrace_manor_to_windmill_overlook", "waypoints": [[4.8, 0.6, -10.0], [7.2, 0.6, -10.0], [9.9, 0.6, -10.0], [13.2, 0.6, -10.2], [15.5, 0.6, -9.8]]},
				{"name": "lower_east_up_stairs_to_overlook", "waypoints": [[8.0, 0.0, -4.8], [16.1, 0.0, -5.8], [16.1, 0.3, -7.5], [15.8, 0.6, -9.6]]},
			],
		},
	}


func _capture_viewport_image() -> Image:
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run_r4_walk_demo() -> void:
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_position(Vector2i(0, 0))
		DisplayServer.window_set_size(Vector2i(1920, 1080))
	get_viewport().size = Vector2i(1920, 1080)

	player.input_locked = false
	player.global_position = Vector3(0.8, 0.0, 5.0)
	player.set_facing_yaw(deg_to_rad(155.0))
	switch_camera("cam_01_plaza_main", false)
	await _wait_frames(20)

	# Full 7-camera tour test route
	var waypoints := [
		{"pos": Vector3(0.0, 0.16, 14.5), "sprint": true, "max_s": 3.0, "pause_frames": 18},   # cam_04 south ave
		{"pos": Vector3(0.8, 0.0, 5.8), "sprint": true, "max_s": 2.6, "pause_frames": 8},      # back cam_01
		{"pos": Vector3(-5.8, 0.0, 3.0), "sprint": true, "max_s": 2.6, "pause_frames": 12},    # cam_05 inn courtyard
		{"pos": Vector3(-7.2, 0.0, 11.2), "sprint": false, "max_s": 2.6, "pause_frames": 15},  # behind inn fg pillar
		{"pos": Vector3(-6.2, 0.0, 3.0), "sprint": true, "max_s": 2.6, "pause_frames": 6},     # back up
		{"pos": Vector3(-6.2, 0.0, -2.2), "sprint": false, "max_s": 2.0, "pause_frames": 12},  # cam_06 smithy alley
		{"pos": Vector3(-9.7, 0.0, -5.2), "sprint": false, "max_s": 2.0, "pause_frames": 12},  # smithy anvil/trough
		{"pos": Vector3(-9.7, 0.6, -9.8), "sprint": false, "max_s": 2.6, "pause_frames": 10},  # up west stairs
		{"pos": Vector3(0.0, 0.6, -10.2), "sprint": true, "max_s": 3.0, "pause_frames": 15},   # cam_03 north gate
		{"pos": Vector3(9.9, 0.6, -10.2), "sprint": true, "max_s": 3.0, "pause_frames": 18},   # cam_07 windmill terrace
		{"pos": Vector3(16.1, 0.6, -10.0), "sprint": false, "max_s": 2.0, "pause_frames": 8},  # east stairs top
		{"pos": Vector3(16.1, 0.0, -5.2), "sprint": false, "max_s": 2.6, "pause_frames": 8},   # down east stairs
		{"pos": Vector3(9.6, 0.0, -1.5), "sprint": true, "max_s": 2.4, "pause_frames": 4},     # NE bakery approach
		{"pos": Vector3(7.6, 0.0, 3.3), "sprint": true, "max_s": 2.6, "pause_frames": 18},     # cam_02 bench-bakery gap
		{"pos": Vector3(6.7, 0.0, 5.6), "sprint": false, "max_s": 1.6, "pause_frames": 15},    # Mia front
	]

	for wp in waypoints:
		await _walk_demo_to(wp["pos"], bool(wp["sprint"]), float(wp["max_s"]))
		var pf := int(wp.get("pause_frames", 0))
		if pf > 0:
			await _wait_frames(pf)

	print("[R4-WALK-DEMO] 7-camera tour complete at pos=", player.global_position, " cam=", active_cam_id)
	get_tree().quit(0)


func _walk_demo_to(target: Vector3, sprint: bool, max_time: float) -> void:
	var elapsed := 0.0
	while elapsed < max_time and is_instance_valid(player):
		var pos := player.global_position
		var diff := Vector2(target.x - pos.x, target.z - pos.z)
		if diff.length() < 0.42:
			break
		player.demo_move_dir = diff.normalized()
		player.demo_sprint = sprint
		await get_tree().physics_frame
		elapsed += get_physics_process_delta_time()
	player.demo_move_dir = Vector2.ZERO
	player.demo_sprint = false


func _run_capture_spacing_cli() -> void:
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_position(Vector2i(0, 0))
		DisplayServer.window_set_size(Vector2i(1920, 1080))
	get_viewport().size = Vector2i(1920, 1080)

	await _wait_frames(8)
	var out_dir := GameState.capture_dir if not GameState.capture_dir.is_empty() else ProjectSettings.globalize_path("res://../deliverables/round6_qa")
	var snap_res := await test_dialogue_spacing_snap_check("morris")
	print("[SPACING-CLI-TEST] morris snap check = ", JSON.stringify(snap_res))
	var cmp_res := await capture_dialogue_spacing_comparison(out_dir, "morris")
	print("[SPACING-CLI-TEST] comparison = ", JSON.stringify(cmp_res))
	get_tree().quit(0)
