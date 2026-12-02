class_name PlayerController
extends Node

## Flattened player, party formation, physics anti-stuck, shore water rescue,
## elevator riding, input routing, and camera orchestrator for Windbell City.
## Consolidates the R26..R40 player controller chain into a standalone class_name
## module delegating camera math/occlusion to CamHelper and party visuals/trail
## steering/rescue to PartyHelper.

const CamHelper := preload("res://core/player_camera.gd")
const PartyHelper := preload("res://core/player_party_visuals.gd")

signal interact_pressed()
signal bag_pressed()
signal landmark_teleported(spot_id: String, label: String)
signal camera_mode_changed(mode_name: String, label_zh: String)
signal exterior_teleport_requested(spot_id: String)
signal r39_local_rescue_triggered(from_pos: Vector3, to_pos: Vector3)

const LAYER_WALKABLE := 1
const LAYER_SOLID := 2
const LAYER_NPC := 4
const LAYER_PLAYER := 8
const LAYER_COMPANION := 16
const LAYER_GUARDRAIL := 32
const LAYER_CAMERA_WALL := 128

const CHAR_HEIGHT_M := 1.62
const MOVE_ACCEL := 34.0
const MOVE_DECEL := 26.0
const TRAIL_STEP_M := 0.14
const TRAIL_MAX_PTS := 160
const COMP_ARC_DISTS := [1.35, 2.55]

const EXTERIOR_DEFAULT_DIST := 9.0
const EXTERIOR_DEFAULT_PITCH := -20.0
const EXTERIOR_DEFAULT_FOV := 48.0
const EXTERIOR_PIVOT_Y := 1.05
const TAVERN_DEFAULT_DIST := 8.4
const TAVERN_DEFAULT_PITCH := -18.5
const TAVERN_DEFAULT_FOV := 52.0
const INTERIOR_PIVOT_Y := 1.05
const ELEV_SHAFT_XZ := Vector2(22.0, 46.0)
const ELEV_DECK_HALF_M := 1.80

const R30_EXTERIOR_FOV := 38.0
const R30_EXTERIOR_DEFAULT_DIST := 9.8
const R30_EXTERIOR_DEFAULT_PITCH := -21.0
const R30_MIN_ZOOM_DIST := 5.5
const R30_MAX_ZOOM_DIST := 17.5
const R30_CAM_NEAR := 0.45
const R30_CAM_FAR := 1350.0
const R31_INT_CAM_NEAR: float = 0.28
const MODE_BLEND_SEC: float = 0.16

const R32_EXT_FALL_LIMIT_Y: float = -12.0
const R32_CAM_NEAR_EXT_OVERHEAD: float = 0.38
const R32_CAM_NEAR_CLOSE: float = 0.24
const R32_CAM_TERRAIN_CLEARANCE: float = 1.15
const R32_INTERIOR_BLEND_SEC: float = 0.28
const R32_WALK_SPEED: float = 4.8
const R32_SPRINT_SPEED: float = 11.4
const R32_INT_SPRINT_SPEED: float = 8.6
const R32_JUMP_SPEED: float = 7.75
const R32_GRAVITY: float = 24.0
const R32_COYOTE_SEC: float = 0.12
const R32_JUMP_BUFFER_SEC: float = 0.14
const R32_SAFE_MARGIN: float = 0.015

const R33_PLAYER_COLLISION_MASK: int = LAYER_WALKABLE | LAYER_SOLID | LAYER_NPC | LAYER_GUARDRAIL
const R33_WATCHDOG_MASK: int = LAYER_SOLID | LAYER_GUARDRAIL | LAYER_WALKABLE | LAYER_NPC
const R33_MAX_SLIDES: int = 6
const R33_SAFE_MARGIN: float = 0.015
const R33_NPC_YIELD_TRIGGER_SEC: float = 0.22
const R33_NPC_YIELD_DURATION_SEC: float = 0.65
const R33_WATCHDOG_SLIDE_SEC: float = 0.28
const R33_WATCHDOG_RECOVER_SEC: float = 0.85
const R33_COMP_MIN_SEP_M: float = 0.72
const R33_COMP_OTHER_SEP_M: float = 0.65
const R33_COMP_SPREAD_TRIGGER_M: float = 0.64
const R33_COMP_SPREAD_TARGET_M: float = 0.95
const R33_COMP_REPEL_AREN_M: float = 0.78
const R33_COMP_REPEL_PEER_M: float = 0.68
const R33_SAFE_HIST_STEP_M: float = 0.45
const R33_SAFE_HIST_MAX: int = 36
const R33_ROOM_CENTER_BIAS: float = 0.45
const R33_ROOM_CENTER_MAX_M: float = 4.2

const R34_CONTRACT_PATH: String = "res://data/round34/r34_city_contract.json"
const R34_SCHEMA_VERSION: String = "r34_harbor_outskirts_v1"

const COMBAT_CAM_FOV: float = 48.0
const COMBAT_CAM_PITCH_DEG: float = -15.0
const COMBAT_CAM_DIST: float = 7.6
const COMBAT_FREE3D_SHOULDER_YAW_DEG: float = 18.0
const COMBAT_TRAUMA_DECAY: float = 2.2
const COMBAT_SHAKE_MAX_OFFSET: Vector2 = Vector2(0.24, 0.16)
const COMBAT_SHAKE_MAX_ROLL_RAD: float = 0.024

const R36_COMBAT_OVERHEAD_PITCH_DEG: float = -29.5
const R36_COMBAT_OVERHEAD_DIST_MIN: float = 11.4
const R36_COMBAT_OVERHEAD_DIST_MAX: float = 13.2
const R36_COMBAT_OVERHEAD_DIST_DEFAULT: float = 12.2
const R36_COMBAT_FREE3D_PITCH_DEG: float = -15.5
const R36_COMBAT_FREE3D_DIST: float = 7.8
const R36_COMBAT_FOCUS_BIAS: float = 0.36
const R36_COMBAT_FOCUS_MAX_M: float = 4.2
const R36_CINEMA_PITCH_DEG: float = -9.5
const R36_CINEMA_FOV: float = 40.0
const R36_CINEMA_DIST_MIN: float = 5.0
const R36_CINEMA_DIST_MAX: float = 5.8

const R38_CHARS_DIR: String = "res://assets/round38_heroes/sprites/chars"
const R38_OVERHEAD_EXT_PITCH_MIN: float = -56.0
const R38_OVERHEAD_INT_PITCH_MIN: float = -56.0
const R38_COMBAT_OVERHEAD_PITCH_MIN: float = -44.0
const R38_COMBAT_OVERHEAD_PITCH_MAX: float = -24.0

const R39_WORLD_MIN_X: float = -265.0
const R39_WORLD_MAX_X: float = 265.0
const R39_WORLD_MIN_Z: float = -545.0
const R39_WORLD_MAX_Z: float = 330.0
const R39_SAFE_LAND_MIN_Y: float = -0.25
const R39_WATER_RESCUE_Y: float = -1.15
const R39_SAFE_HIST_STEP_M: float = 0.55
const R39_SAFE_HIST_MAX: int = 48
const R39_RESCUE_MIN_DIST_M: float = 1.8
const R39_RESCUE_MAX_DIST_M: float = 3.5
const R39_COMP_STAIR_MIN_SEP_M: float = 0.92
const R39_OVERHEAD_EXT_ZOOM_MIN: float = 6.8
const R39_OVERHEAD_INT_ZOOM_MIN: float = 6.5
const R40_WORLD_MIN_X: float = -342.0

var player_body: CharacterBody3D = null
var player_cam: Camera3D = null
var aren_actor: BattleSpriteActor = null
var companions: Array[Dictionary] = []

var _actors_root: Node3D = null
var _mats: Object = null
var _lighting_rig: Object = null
var _ui_hud: Node = null
var _elevator_builder: Node = null
var _camera_exclude_rids: Array[RID] = []
var _teleport_spots: Dictionary = {}
var _default_spawn: Dictionary = {}

var _camera_pivot: Node3D = null
var _cam_yaw_deg: float = 0.0
var _cam_yaw_vel: float = 0.0
var _cam_pitch_deg: float = EXTERIOR_DEFAULT_PITCH
var _cam_dist: float = EXTERIOR_DEFAULT_DIST
var _cam_target_dist: float = EXTERIOR_DEFAULT_DIST
var _cam_smooth_dist: float = EXTERIOR_DEFAULT_DIST
var _cam_smooth_y: float = 25.05
var _has_cam_smooth: bool = false

var _in_interior: bool = false
var _interior_building_id: String = ""
var _interior_floor_idx: int = -1
var _interior_room_title: String = ""
var _interior_rec_dist: float = TAVERN_DEFAULT_DIST
var _interior_rec_pitch: float = TAVERN_DEFAULT_PITCH
var _interior_rec_fov: float = TAVERN_DEFAULT_FOV
var _interior_blend_raw: float = 0.0
var _interior_blend: float = 0.0
var _effective_dist: float = EXTERIOR_DEFAULT_DIST
var _effective_pitch: float = EXTERIOR_DEFAULT_PITCH
var _effective_fov: float = EXTERIOR_DEFAULT_FOV

var _riding_elevator: bool = false
var _last_elev_y: float = 0.0
var _elev_shaft_center: Vector2 = ELEV_SHAFT_XZ

var _active: bool = false
var _input_locked: bool = false
var _rmb_dragging: bool = false
var _mouse_captured: bool = false

var _breadcrumbs: Array[Vector3] = []
var _last_facing_yaw_deg: float = 180.0
var _pending_formation_recheck: bool = false
var _player_idle_anchor: Vector3 = Vector3.ZERO
var _player_was_moving: bool = false

var _scripted_enabled: bool = false
var _scripted_keys: Dictionary = {
	"W": false, "A": false, "S": false, "D": false,
	"Q": false, "R": false, "Shift": false, "Space": false, "E": false,
}
var _scripted_world_dir: Vector3 = Vector3.ZERO
var _scripted_use_world_dir: bool = false
var _scripted_speed_override: float = -1.0

var _q_motion0: PhysicsTestMotionParameters3D = PhysicsTestMotionParameters3D.new()
var _r_motion0: PhysicsTestMotionResult3D = PhysicsTestMotionResult3D.new()
var _q_motion_up: PhysicsTestMotionParameters3D = PhysicsTestMotionParameters3D.new()
var _r_motion_up: PhysicsTestMotionResult3D = PhysicsTestMotionResult3D.new()
var _q_motion_fwd: PhysicsTestMotionParameters3D = PhysicsTestMotionParameters3D.new()
var _r_motion_fwd: PhysicsTestMotionResult3D = PhysicsTestMotionResult3D.new()
var _q_motion_down: PhysicsTestMotionParameters3D = PhysicsTestMotionParameters3D.new()
var _r_motion_down: PhysicsTestMotionResult3D = PhysicsTestMotionResult3D.new()
var _q_shape: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _q_cap: CapsuleShape3D = CapsuleShape3D.new()
var _q_ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _q_cam_shape: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _q_cam_sphere: SphereShape3D = SphereShape3D.new()

var _instant_spring_snap: bool = false
var _r30_ext_fov: float = R30_EXTERIOR_FOV
var _r30_ext_dist: float = R30_EXTERIOR_DEFAULT_DIST
var _r30_ext_pitch: float = R30_EXTERIOR_DEFAULT_PITCH
var _r30_zoom_min: float = R30_MIN_ZOOM_DIST
var _r30_zoom_max: float = R30_MAX_ZOOM_DIST

var _camera_mode: String = "overhead"
var _default_camera_mode: String = "overhead"
var _mode_cfg: Dictionary = {}
var _mode_user_state: Dictionary = {}
var _cam_yaw_target: float = 0.0
var _in_isolated_hall: bool = false
var _isolated_hall_id: String = ""
var _isolated_floor_label: String = ""
var _mode_blend_active: bool = false
var _mode_blend_t: float = 1.0
var _blend_from_fov: float = 26.0
var _blend_from_pitch: float = -42.0
var _blend_from_dist: float = 19.5
var _blend_from_sprite: float = 0.0
var _visual_fov: float = 26.0
var _visual_pitch: float = -42.0
var _visual_dist: float = 19.5
var _sprite_comp_blend: float = 0.0
var _cam_attrs: CameraAttributesPractical = null
var _user_tilt_shift_pref: bool = true

var _r32_walk_speed: float = R32_WALK_SPEED
var _r32_sprint_speed: float = R32_SPRINT_SPEED
var _r32_int_sprint_speed: float = R32_INT_SPRINT_SPEED
var _r32_jump_speed: float = R32_JUMP_SPEED
var _r32_gravity: float = R32_GRAVITY
var _r32_coyote_sec: float = R32_COYOTE_SEC
var _r32_jump_buffer_sec: float = R32_JUMP_BUFFER_SEC
var _r32_safe_margin: float = R32_SAFE_MARGIN
var _r32_zoom_factor: float = 0.88
var _mmb_dragging: bool = false
var _cam_pan_offset: Vector3 = Vector3.ZERO
var _pan_y_offset: float = 0.0
var _pan_recentering: bool = false
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _prev_jump_down: bool = false
var _stuck_move_timer: float = 0.0
var _r41_stuck_anchor_pos: Vector3 = Vector3.ZERO
var _r41_stuck_anchor_timer: float = 0.0
var _r41_stuck_anchor_inited: bool = false
var _r41_escape_slide_dir: Vector3 = Vector3.ZERO
var _r41_escape_slide_timer: float = 0.0
var _r41_render_frame_start_pos: Vector3 = Vector3.ZERO
var _r41_render_frame_start_valid: bool = false
var _r41_phys_step_start_pos: Vector3 = Vector3.ZERO
var _r41_phys_step_start_valid: bool = false
var _watchdog_cap: CapsuleShape3D = CapsuleShape3D.new()
var _watchdog_sq: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _lens_probe_sphere: SphereShape3D = SphereShape3D.new()
var _lens_probe_sq: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()

var _r33_max_slides: int = R33_MAX_SLIDES
var _r33_watchdog_slide_sec: float = R33_WATCHDOG_SLIDE_SEC
var _r33_watchdog_recover_sec: float = R33_WATCHDOG_RECOVER_SEC
var _r33_npc_yield_sec: float = R33_NPC_YIELD_TRIGGER_SEC
var _r33_comp_min_sep: float = R33_COMP_MIN_SEP_M
var _r33_room_center_bias: float = R33_ROOM_CENTER_BIAS
var _r33_auto_align_yaw: bool = true
var _auto_3d_interior: bool = false
var _auto_3d_engaged: bool = false
var _auto_3d_prev_mode: String = "overhead"
var _auto_3d_transitioning: bool = false
var _indoor_align_active: bool = false
var _room_center_world: Vector3 = Vector3.ZERO
var _has_room_center: bool = false
var _room_center_offset: Vector3 = Vector3.ZERO
var _r33_building_state_guard: bool = false
var _safe_pos_history: Array[Vector3] = []
var _disp_ring: Array[Dictionary] = []
var _sim_time_sec: float = 0.0
var _watchdog_slide_cooldown: float = 0.0
var _npc_yield_timer: float = 0.0
var _npc_yield_active_timer: float = 0.0
var _npc_yield_suppressed: bool = false
var _diag_watchdog_slides: int = 0
var _diag_auto_recoveries: int = 0
var _diag_manual_unstucks: int = 0
var _diag_npc_yields: int = 0
var _npc_probe_cap: CapsuleShape3D = CapsuleShape3D.new()
var _npc_probe_sq: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _safe_cap: CapsuleShape3D = CapsuleShape3D.new()
var _safe_sq: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()

var _world_min_x: float = R40_WORLD_MIN_X
var _world_max_x: float = R39_WORLD_MAX_X
var _world_min_z: float = R39_WORLD_MIN_Z
var _world_max_z: float = R39_WORLD_MAX_Z
var _r34_contract: Dictionary = {}

var force_3d_on_combat: bool = false
var _combat_camera_active: bool = false
var _pre_combat_camera_mode: String = "overhead"
var _pre_combat_yaw_deg: float = 0.0
var _pre_combat_pitch_deg: float = -45.0
var _pre_combat_dist: float = 24.0
var _pre_combat_pan_offset: Vector3 = Vector3.ZERO
var _pre_combat_pan_y: float = 0.0
var _pre_combat_slot_backup: Dictionary = {}
var _combat_target_world_pos: Vector3 = Vector3.ZERO
var _has_combat_target_pos: bool = false
var _combat_focus_offset: Vector3 = Vector3.ZERO
var _combat_manual_orbit_cooldown: float = 0.0
var _combat_trauma: float = 0.0
var _combat_trauma_clock: float = 0.0
var _combat_shake_strength: float = 1.0
var _combat_movement_override: bool = false
var _combat_dodge_vel: Vector3 = Vector3.ZERO
var _combat_suppress_jump: bool = false
var _combat_companion_override: bool = false
var _companion_combat_targets: Array[Dictionary] = []
var _active_leader_id: String = "aren"
var _active_companion_ids: Array[String] = ["lina", "mia"]

var _r36_focus_offset: Vector3 = Vector3.ZERO
var _cinema_cam_active: bool = false
var _cinema_blend: float = 0.0
var _cinema_pre_mode: String = "overhead"
var _cinema_pre_yaw: float = 0.0
var _cinema_pre_yaw_target: float = 0.0
var _cinema_pre_pitch: float = -29.5
var _cinema_pre_dist: float = 12.2
var _cinema_target_look: Vector3 = Vector3.ZERO
var _cinema_cur_look: Vector3 = Vector3.ZERO
var _cinema_target_yaw: float = 0.0
var _cinema_cur_yaw: float = 0.0
var _cinema_target_dist: float = 7.1
var _cinema_cur_dist: float = 7.1
var _cinema_cur_pitch: float = R36_CINEMA_PITCH_DEG
var _cinema_cur_fov: float = R36_CINEMA_FOV
var _cinema_step_idx: int = 0

var _r38_sprite_shader_loaded: bool = false
var _r38_sprite_shader: Shader = null
var _r38_tex_cache: Dictionary = {}
var _cur_sprite_tilt_rad: float = 0.0
var _cur_tilt_back_rad: float = 0.0
var _external_tilt_actors: Array[Node] = []
var _fine_occluders: Array[Dictionary] = []
var _fine_occluder_ids: Dictionary = {}
var _active_faded_occluders: Array[Dictionary] = []
var _r38_foliage_fade_mats: Array[ShaderMaterial] = []
var _r38_foliage_fade_shader: Shader = null
var _fine_occ_scan_accum: float = 0.0
var _fine_occ_hit_count: int = 0
var _fine_occ_active_faded_count: int = 0
var _fine_occ_max_tr: float = 0.0
var _fine_occ_peak_step: float = 0.0
var showcase_freeze_companions: bool = false

var _r39_sprite_shader_loaded: bool = false
var _r39_sprite_shader: Shader = null
var _r39_safe_land_history: Array[Vector3] = []
var _r39_last_valid_safe_pos: Vector3 = Vector3(0.0, 18.0, 44.5)
var _r39_in_fall_guarded_step: bool = false
var _r39_rescue_toast_cooldown: float = 0.0
var _r39_local_rescue_count: int = 0
var _r39_center_fall_teleports: int = 0

var _r40_ext_lod_tick: int = 0
var _r40_ext_force_sync: bool = true
var _r40_last_ext_sync_pos: Vector3 = Vector3(1e6, 0.0, 1e6)
var _r40_ext_relief_cache: Dictionary = {}


func _init() -> void:
	_mode_cfg.clear()
	_ensure_default_mode_cfg()
	_world_min_x = R40_WORLD_MIN_X
	_world_max_x = R39_WORLD_MAX_X
	_world_min_z = R39_WORLD_MIN_Z
	_world_max_z = R39_WORLD_MAX_Z
	_r33_comp_min_sep = maxf(_r33_comp_min_sep, R39_COMP_STAIR_MIN_SEP_M)

func setup(
	actors_root: Node3D,
	mats: Object,
	lighting_rig: Object = null,
	contract: Dictionary = {}
) -> void:
	_actors_root = actors_root
	_mats = mats
	_lighting_rig = lighting_rig
	_parse_contract(contract)
	_clear_existing()
	PartyHelper.spawn_party(self)

func _load_r34_contract_from_disk() -> Dictionary:
	var abs_p: String = ProjectSettings.globalize_path(R34_CONTRACT_PATH)
	var raw: String = ""
	if FileAccess.file_exists(abs_p):
		raw = FileAccess.get_file_as_string(abs_p)
	elif FileAccess.file_exists(R34_CONTRACT_PATH):
		raw = FileAccess.get_file_as_string(R34_CONTRACT_PATH)
	if raw.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}

func _parse_contract(contract: Dictionary) -> void:
	var disk_contract: Dictionary = _load_r34_contract_from_disk()
	var use_contract: Dictionary = disk_contract if not disk_contract.is_empty() else contract
	var schema_str: String = str(contract.get("schema_version", ""))
	if not contract.is_empty():
		if schema_str == R34_SCHEMA_VERSION or schema_str.begins_with("r39") or schema_str.begins_with("r40") or schema_str.begins_with("r41"):
			use_contract = contract
		elif not disk_contract.is_empty() and contract.has("default_spawn"):
			use_contract = disk_contract.duplicate(true)
			use_contract["default_spawn"] = contract["default_spawn"]

	_mode_cfg.clear()
	_ensure_default_mode_cfg()

	var cam_defs: Variant = use_contract.get("camera_defaults", {})
	if cam_defs is Dictionary:
		var cd: Dictionary = cam_defs as Dictionary
		_r30_ext_fov = clampf(float(cd.get("exterior_fov", R30_EXTERIOR_FOV)), 32.0, 54.0)
		_r30_ext_dist = clampf(float(cd.get("exterior_dist", R30_EXTERIOR_DEFAULT_DIST)), 5.5, 17.5)
		_r30_ext_pitch = clampf(float(cd.get("exterior_pitch_deg", R30_EXTERIOR_DEFAULT_PITCH)), -38.0, -8.0)
		_r30_zoom_min = clampf(float(cd.get("zoom_min", R30_MIN_ZOOM_DIST)), 4.0, 9.0)
		_r30_zoom_max = clampf(float(cd.get("zoom_max", R30_MAX_ZOOM_DIST)), 12.0, 22.0)

	_teleport_spots.clear()
	var spots_v: Variant = use_contract.get("teleport_spots", {})
	if spots_v is Dictionary:
		var spots: Dictionary = spots_v as Dictionary
		for k_v: Variant in spots.keys():
			var sd_v: Variant = spots[k_v]
			if not (sd_v is Dictionary):
				continue
			var sd: Dictionary = sd_v as Dictionary
			var p: Array = sd.get("pos", [0.0, 18.0, 44.5]) as Array
			if p.size() >= 3:
				_teleport_spots[str(k_v)] = {
					"label": str(sd.get("label", "Landmark %s" % str(k_v))),
					"pos": Vector3(float(p[0]), float(p[1]), float(p[2])),
					"yaw": float(sd.get("yaw", 180.0)),
					"cam_yaw": float(sd.get("cam_yaw", 0.0)),
				}

	var ds: Variant = use_contract.get("default_spawn", {})
	if ds is Dictionary and not (ds as Dictionary).is_empty():
		var dsd: Dictionary = ds as Dictionary
		var dp: Array = dsd.get("pos", [0.0, 18.0, 44.5]) as Array
		_default_spawn = {
			"pos": Vector3(float(dp[0]), float(dp[1]), float(dp[2])),
			"yaw": float(dsd.get("yaw", 180.0)),
			"cam_yaw": float(dsd.get("cam_yaw", 0.0)),
		}
	else:
		_default_spawn = {"pos": Vector3(0.0, 18.0, 44.5), "yaw": 180.0, "cam_yaw": 0.0}

	var eshaft: Variant = use_contract.get("elevator_shaft", {})
	if eshaft is Dictionary and not (eshaft as Dictionary).is_empty():
		var esd: Dictionary = eshaft as Dictionary
		_elev_shaft_center = Vector2(float(esd.get("x", 22.0)), float(esd.get("z", 46.0)))

	_r32_walk_speed = R32_WALK_SPEED
	_r32_sprint_speed = R32_SPRINT_SPEED
	_r32_int_sprint_speed = R32_INT_SPRINT_SPEED
	_r32_jump_speed = R32_JUMP_SPEED
	_r32_gravity = R32_GRAVITY
	_r32_coyote_sec = R32_COYOTE_SEC
	_r32_jump_buffer_sec = R32_JUMP_BUFFER_SEC
	_r32_safe_margin = R33_SAFE_MARGIN
	_r33_max_slides = R33_MAX_SLIDES
	_r33_watchdog_slide_sec = R33_WATCHDOG_SLIDE_SEC
	_r33_watchdog_recover_sec = R33_WATCHDOG_RECOVER_SEC
	_r33_npc_yield_sec = R33_NPC_YIELD_TRIGGER_SEC
	_r33_comp_min_sep = R33_COMP_MIN_SEP_M
	_r33_room_center_bias = R33_ROOM_CENTER_BIAS
	_r33_auto_align_yaw = true
	_auto_3d_interior = false

	var mv_v: Variant = use_contract.get("movement", {})
	if mv_v is Dictionary and not (mv_v as Dictionary).is_empty():
		var mv: Dictionary = mv_v as Dictionary
		_r32_walk_speed = float(mv.get("walk_speed", R32_WALK_SPEED))
		_r32_sprint_speed = float(mv.get("sprint_speed", R32_SPRINT_SPEED))
		_r32_int_sprint_speed = float(mv.get("interior_sprint_speed", R32_INT_SPRINT_SPEED))
		_r32_jump_speed = float(mv.get("jump_speed", R32_JUMP_SPEED))
		_r32_gravity = float(mv.get("gravity", R32_GRAVITY))
		_r32_coyote_sec = float(mv.get("coyote_time_sec", R32_COYOTE_SEC))
		_r32_jump_buffer_sec = float(mv.get("jump_buffer_sec", R32_JUMP_BUFFER_SEC))
		_r32_safe_margin = float(mv.get("safe_margin", R33_SAFE_MARGIN))
		_r33_max_slides = maxi(4, int(mv.get("max_slides", R33_MAX_SLIDES)))
		_r33_watchdog_slide_sec = clampf(float(mv.get("watchdog_slide_sec", R33_WATCHDOG_SLIDE_SEC)), 0.12, 0.60)
		_r33_watchdog_recover_sec = clampf(float(mv.get("watchdog_recover_sec", R33_WATCHDOG_RECOVER_SEC)), 0.45, 1.80)
		_r33_npc_yield_sec = clampf(float(mv.get("npc_yield_sec", R33_NPC_YIELD_TRIGGER_SEC)), 0.12, R33_NPC_YIELD_TRIGGER_SEC)
		_r33_comp_min_sep = clampf(float(mv.get("companion_min_sep_m", R33_COMP_MIN_SEP_M)), 0.50, 1.50)

	var cm_v: Variant = use_contract.get("camera_modes", {})
	if cm_v is Dictionary and not (cm_v as Dictionary).is_empty():
		var cm: Dictionary = cm_v as Dictionary
		_default_camera_mode = _normalize_mode_name(str(cm.get("default_mode", "overhead")))
		_auto_3d_interior = bool(cm.get("auto_3d_interior_default", false))
		for mode_k: String in ["overhead", "free_3d"]:
			var src_v: Variant = cm.get(mode_k, null)
			if not (src_v is Dictionary):
				continue
			var src: Dictionary = src_v as Dictionary
			var dst_m: Dictionary = (_mode_cfg.get(mode_k, {}) as Dictionary).duplicate(true)
			if src.has("label_zh"):
				dst_m["label_zh"] = str(src["label_zh"])
			if src.has("interior_label_zh"):
				dst_m["interior_label_zh"] = str(src["interior_label_zh"])
			if src.has("zoom_factor"):
				var zf: float = clampf(float(src["zoom_factor"]), 0.70, 0.96)
				dst_m["zoom_factor"] = zf
				if mode_k == "overhead":
					_r32_zoom_factor = zf
			if mode_k == "overhead":
				_r33_room_center_bias = clampf(float(src.get("interior_room_center_bias", R33_ROOM_CENTER_BIAS)), 0.0, 0.75)
				_r33_auto_align_yaw = bool(src.get("interior_auto_align_yaw", true))
			for sp_k: String in ["exterior", "interior"]:
				var dst_sp: Dictionary = (dst_m.get(sp_k, {}) as Dictionary).duplicate(true)
				var pfx: String = sp_k + "_"
				for prop_k: String in ["fov", "dist", "pitch_min", "pitch_max", "zoom_min", "zoom_max"]:
					if src.has(pfx + prop_k):
						dst_sp[prop_k] = float(src[pfx + prop_k])
				if src.has(pfx + "pitch_deg"):
					dst_sp["pitch"] = float(src[pfx + "pitch_deg"])
				dst_m[sp_k] = dst_sp
			_mode_cfg[mode_k] = dst_m

	_r34_contract = use_contract
	_ensure_r34_teleport_fallbacks(use_contract)

	var min_x: float = R39_WORLD_MIN_X
	var max_x: float = R39_WORLD_MAX_X
	var min_z: float = R39_WORLD_MIN_Z
	var max_z: float = R39_WORLD_MAX_Z
	if schema_str.begins_with("r39") or schema_str.begins_with("r40") or schema_str.begins_with("r41"):
		var wb_v: Variant = contract.get("world_bounds", {})
		if wb_v is Dictionary and not (wb_v as Dictionary).is_empty():
			var wb: Dictionary = wb_v as Dictionary
			min_x = minf(min_x, float(wb.get("min_x", R40_WORLD_MIN_X)))
			max_x = maxf(max_x, float(wb.get("max_x", R39_WORLD_MAX_X)))
			min_z = minf(min_z, float(wb.get("min_z", R39_WORLD_MIN_Z)))
			max_z = maxf(max_z, float(wb.get("max_z", R39_WORLD_MAX_Z)))
	_world_min_x = minf(min_x, R40_WORLD_MIN_X)
	_world_max_x = max_x
	_world_min_z = min_z
	_world_max_z = max_z

	_r33_comp_min_sep = maxf(_r33_comp_min_sep, R39_COMP_STAIR_MIN_SEP_M)
	_clamp_r38_overhead_mode_cfg()
	_apply_r39_overhead_zoom_cfg()
	_camera_mode = _default_camera_mode
	_reset_mode_user_states()

func _ensure_r34_teleport_fallbacks(use_contract: Dictionary) -> void:
	var spots_v: Variant = use_contract.get("teleport_spots", {})
	if spots_v is Dictionary:
		var spots: Dictionary = spots_v as Dictionary
		for k_v: Variant in spots.keys():
			var sd_v: Variant = spots[k_v]
			if not (sd_v is Dictionary):
				continue
			var sd: Dictionary = sd_v as Dictionary
			var pa: Array = sd.get("pos", [0.0, 18.0, 44.5]) as Array
			if pa.size() >= 3:
				_teleport_spots[str(k_v)] = {
					"label": str(sd.get("label", "Landmark %s" % str(k_v))),
					"pos": Vector3(float(pa[0]), float(pa[1]), float(pa[2])),
					"yaw": float(sd.get("yaw", 180.0)),
					"cam_yaw": float(sd.get("cam_yaw", 0.0)),
				}

	var r34_fallbacks: Dictionary = {
		"1": {"label": "+18m 中央风铃喷泉大广场", "pos": Vector3(0.0, 18.0, 44.5), "yaw": 0.0, "cam_yaw": 0.0},
		"2": {"label": "+24m 顶冠大圣堂与巨风车", "pos": Vector3(0.0, 24.0, 12.0), "yaw": 180.0, "cam_yaw": 0.0},
		"3": {"label": "+18m 冒险者总行会与图书馆门前", "pos": Vector3(35.5, 18.0, 26.5), "yaw": 45.0, "cam_yaw": -45.0},
		"4": {"label": "+9m 晨风旅馆与大酒馆门前", "pos": Vector3(-59.0, 9.0, 28.5), "yaw": -115.0, "cam_yaw": 65.0},
		"5": {"label": "+9m 米娅蜂蜜面包坊门前", "pos": Vector3(11.5, 9.0, 66.5), "yaw": 0.0, "cam_yaw": 180.0},
		"6": {"label": "0m 海港拱廊大市集东段", "pos": Vector3(26.0, 0.0, 94.0), "yaw": -85.0, "cam_yaw": 12.0},
		"7": {"label": "0m 海港大市集西段与远航码头", "pos": Vector3(-18.5, 0.0, 96.5), "yaw": 80.0, "cam_yaw": -18.0},
		"8": {"label": "+9m 敞开北城门与跨海四拱石桥", "pos": Vector3(0.0, 9.03, -84.0), "yaw": 180.0, "cam_yaw": 0.0},
		"9": {"label": "晨风北郊 · 商队驿站与悬崖观景台", "pos": Vector3(55.0, 10.6, -161.0), "yaw": 0.0, "cam_yaw": 180.0},
		"0": {"label": "晨风北郊 · 古代石遗迹与远行山口", "pos": Vector3(0.0, 12.0, -242.0), "yaw": 180.0, "cam_yaw": 0.0},
	}
	for fk: String in r34_fallbacks.keys():
		if not _teleport_spots.has(fk):
			_teleport_spots[fk] = r34_fallbacks[fk]

func bind_ui_hud(hud: Node) -> void:
	_ui_hud = hud
	_sync_hud_camera_badge()
	if _ui_hud != null and _ui_hud.has_method("set_isolated_pocket_mode"):
		_ui_hud.call("set_isolated_pocket_mode", _in_isolated_hall)
	_sync_hud_auto_3d_badge()
	_sync_hud_vignette()

func bind_elevator_builder(builder: Node) -> void:
	_elevator_builder = builder

func set_camera_exclude_rids(rids: Array[RID]) -> void:
	_camera_exclude_rids = rids.duplicate()

func set_active(enabled: bool) -> void:
	_active = enabled
	if enabled and player_cam != null:
		player_cam.current = true

func set_input_locked(locked: bool) -> void:
	_input_locked = locked
	if locked and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		_mouse_captured = false

func is_input_locked() -> bool:
	return _input_locked

func set_scripted_input(
	enabled: bool,
	keys: Dictionary = {},
	world_dir: Vector3 = Vector3.ZERO,
	use_world_dir: bool = false,
	speed_override: float = -1.0
) -> void:
	_scripted_enabled = enabled
	_scripted_use_world_dir = use_world_dir
	_scripted_world_dir = Vector3(world_dir.x, 0.0, world_dir.z)
	if _scripted_world_dir.length_squared() > 0.0001:
		_scripted_world_dir = _scripted_world_dir.normalized()
	_scripted_speed_override = speed_override
	for k in _scripted_keys.keys():
		_scripted_keys[k] = bool(keys.get(k, false))

func _clear_existing() -> void:
	for c in companions:
		var cb := c.get("body", null) as Node
		if is_instance_valid(cb):
			cb.queue_free()
	companions.clear()
	if is_instance_valid(player_body):
		player_body.queue_free()
	player_body = null
	aren_actor = null
	if is_instance_valid(_camera_pivot):
		_camera_pivot.queue_free()
	_camera_pivot = null
	player_cam = null

func _configure_body(body: CharacterBody3D) -> void:
	body.wall_min_slide_angle = 0.0
	body.floor_max_angle = deg_to_rad(52.0)
	body.floor_snap_length = 0.35
	body.safe_margin = _r32_safe_margin
	body.max_slides = _r33_max_slides
	body.floor_stop_on_slope = true
	body.floor_block_on_wall = false

func _enforce_player_safety_props() -> void:
	if player_body == null:
		return
	var want_mask: int = (R33_PLAYER_COLLISION_MASK & (~LAYER_NPC)) if _npc_yield_suppressed else R33_PLAYER_COLLISION_MASK
	if player_body.collision_mask != want_mask:
		player_body.collision_mask = want_mask
	player_body.max_slides = _r33_max_slides
	player_body.wall_min_slide_angle = 0.0
	player_body.floor_block_on_wall = false
	player_body.safe_margin = _r32_safe_margin

func _spawn_party() -> void:
	PartyHelper.spawn_party(self)

func reset_actor_interpolation() -> void:
	PartyHelper.reset_actor_interpolation(self)

func _reset_r41_stuck_baseline(world_pos: Vector3) -> void:
	_r41_stuck_anchor_inited = false
	_r41_stuck_anchor_timer = 0.0
	_r41_escape_slide_dir = Vector3.ZERO
	_r41_escape_slide_timer = 0.0
	_r41_render_frame_start_pos = world_pos
	_r41_render_frame_start_valid = true
	_r41_phys_step_start_pos = world_pos
	_r41_phys_step_start_valid = true

func _snap_party_and_camera_internal(
	world_pos: Vector3,
	player_yaw_deg: float,
	cam_yaw_deg: float,
	pitch_override: float,
	dist_override: float,
	instant_cam: bool
) -> void:
	_reset_r41_stuck_baseline(world_pos)
	CamHelper.snap_party_and_camera_internal(self, world_pos, player_yaw_deg, cam_yaw_deg, pitch_override, dist_override, instant_cam)

func snap_player_and_camera(
	world_pos: Vector3,
	player_yaw_deg: float,
	cam_yaw_deg: float,
	cam_pitch_deg: float = NAN,
	cam_dist: float = NAN
) -> void:
	_r40_ext_force_sync = true
	_apply_r39_overhead_zoom_cfg()
	_reset_r41_stuck_baseline(world_pos)
	CamHelper.snap_party_and_camera_internal(self, world_pos, player_yaw_deg, cam_yaw_deg, cam_pitch_deg, cam_dist, true)

func teleport_clean_with_party(
	world_pos: Vector3,
	player_yaw_deg: float,
	cam_yaw_deg: float,
	instant_cam: bool = true
) -> void:
	_reset_r41_stuck_baseline(world_pos)
	CamHelper.snap_party_and_camera_internal(self, world_pos, player_yaw_deg, cam_yaw_deg, NAN, NAN, instant_cam)

func teleport_to_spot(spot_id: String) -> void:
	if _r39_in_fall_guarded_step and spot_id == "1":
		_trigger_r39_local_safe_rescue()
		return
	if not _teleport_spots.has(spot_id):
		return
	if _in_interior:
		set_seamless_building_state("", -1, "", false)
	var sp: Dictionary = _teleport_spots[spot_id] as Dictionary
	_riding_elevator = false
	teleport_clean_with_party(sp["pos"] as Vector3, float(sp["yaw"]), float(sp["cam_yaw"]), true)
	landmark_teleported.emit(spot_id, str(sp["label"]))
	if _ui_hud != null and _ui_hud.has_method("show_toast"):
		_ui_hud.call("show_toast", "已前往：%s" % str(sp["label"]), 2.0)

func teleport_to_named_pos(
	pos: Vector3,
	yaw_deg: float = 180.0,
	cam_yaw_deg: float = 0.0
) -> void:
	if _in_interior:
		set_seamless_building_state("", -1, "", false)
	_riding_elevator = false
	teleport_clean_with_party(pos, yaw_deg, cam_yaw_deg, true)

func _spot_id_for_keycode(kc: Key) -> String:
	match kc:
		KEY_1: return "1"
		KEY_2: return "2"
		KEY_3: return "3"
		KEY_4: return "4"
		KEY_5: return "5"
		KEY_6: return "6"
		KEY_7: return "7"
		KEY_8: return "8"
		KEY_9: return "9"
		KEY_0: return "0"
		_: return "1"

func _align_camera_behind_player(instant: bool = false) -> void:
	CamHelper.align_camera_behind_player(self, instant)


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	_handle_unhandled_input_body(event)
	if _camera_mode == "overhead":
		if _combat_camera_active and not _cinema_cam_active:
			_cam_pitch_deg = clampf(_cam_pitch_deg, R38_COMBAT_OVERHEAD_PITCH_MIN, R38_COMBAT_OVERHEAD_PITCH_MAX)
		else:
			var floor_min: float = R38_OVERHEAD_INT_PITCH_MIN if _is_interior_space() else R38_OVERHEAD_EXT_PITCH_MIN
			if _cam_pitch_deg < floor_min:
				_cam_pitch_deg = floor_min


func _handle_unhandled_input_body(event: InputEvent) -> void:
	if _combat_camera_active and not _input_locked:
		if event is InputEventKey:
			var ke_c: InputEventKey = event as InputEventKey
			var kc_c: Key = ke_c.physical_keycode if ke_c.physical_keycode != KEY_NONE else ke_c.keycode
			if kc_c in [KEY_Q, KEY_R, KEY_I, KEY_U, KEY_BACKSPACE, KEY_SPACE, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0]:
				return
		elif event is InputEventMouseButton:
			var mb_c: InputEventMouseButton = event as InputEventMouseButton
			if mb_c.button_index == MOUSE_BUTTON_RIGHT and mb_c.pressed:
				_combat_manual_orbit_cooldown = 1.6
		elif event is InputEventMouseMotion:
			var mm_c: InputEventMouseMotion = event as InputEventMouseMotion
			if (_mouse_captured or _rmb_dragging) and mm_c.relative.length_squared() > 0.25:
				_combat_manual_orbit_cooldown = 1.6

	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		var kc: Key = ke.physical_keycode if ke.physical_keycode != KEY_NONE else ke.keycode
		var vp: Viewport = get_viewport()

		if not _input_locked:
			match kc:
				KEY_I:
					toggle_auto_3d_interior()
					if vp != null:
						vp.set_input_as_handled()
					return
				KEY_U, KEY_BACKSPACE:
					trigger_manual_unstuck()
					if vp != null:
						vp.set_input_as_handled()
					return
				KEY_Q:
					_cam_yaw_target = (_cam_yaw_deg - 45.0) if _indoor_align_active else (_cam_yaw_target - 45.0)
					_indoor_align_active = false
					if vp != null:
						vp.set_input_as_handled()
					return
				KEY_R:
					_cam_yaw_target = (_cam_yaw_deg + 45.0) if _indoor_align_active else (_cam_yaw_target + 45.0)
					_indoor_align_active = false
					if vp != null:
						vp.set_input_as_handled()
					return

		if kc == KEY_H:
			if _ui_hud != null and _ui_hud.has_method("toggle_controls_help"):
				_ui_hud.call("toggle_controls_help")
			if vp != null:
				vp.set_input_as_handled()
			return
		if kc == KEY_ESCAPE:
			if _mouse_captured or not _input_locked:
				_mouse_captured = not _mouse_captured
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED if _mouse_captured else Input.MOUSE_MODE_VISIBLE)
			if vp != null:
				vp.set_input_as_handled()
			return
		if kc == KEY_E:
			if not _input_locked or ke.keycode == KEY_NONE:
				interact_pressed.emit()
				if vp != null:
					vp.set_input_as_handled()
			return
		if _input_locked:
			if ke.keycode == KEY_NONE and kc in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
				interact_pressed.emit()
				if vp != null:
					vp.set_input_as_handled()
			return

		match kc:
			KEY_V:
				toggle_camera_mode()
				if vp != null:
					vp.set_input_as_handled()
				return
			KEY_C:
				recenter_camera(false)
				_align_camera_behind_player(false)
				if vp != null:
					vp.set_input_as_handled()
				return
			KEY_HOME:
				recenter_camera(false)
				if vp != null:
					vp.set_input_as_handled()
				return
			KEY_B:
				bag_pressed.emit()
				if vp != null:
					vp.set_input_as_handled()
				return
			KEY_T:
				_user_tilt_shift_pref = not _user_tilt_shift_pref
				_sync_camera_dof_and_tilt_shift()
				if _ui_hud != null and _ui_hud.has_method("show_toast"):
					var ts_txt: String = "已开启" if _user_tilt_shift_pref else "已关闭"
					if _camera_mode == "free_3d":
						ts_txt = "自由视角全屏清晰"
					_ui_hud.call("show_toast", "移轴边缘景深：%s" % ts_txt, 2.2)
				if vp != null:
					vp.set_input_as_handled()
				return
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0:
				teleport_to_spot(_spot_id_for_keycode(kc))
				if vp != null:
					vp.set_input_as_handled()
				return
		return

	if _input_locked:
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed and _indoor_align_active:
				_indoor_align_active = false
				_cam_yaw_target = _cam_yaw_deg
			_rmb_dragging = mb.pressed
			return
		if mb.button_index == MOUSE_BUTTON_MIDDLE:
			_mmb_dragging = mb.pressed
			if _mmb_dragging:
				_pan_recentering = false
			return
		var slot: Dictionary = _get_active_cam_slot()
		var z_min: float = float(slot.get("zoom_min", 4.0))
		var z_max: float = float(slot.get("zoom_max", 58.0))
		var zf: float = _get_active_zoom_factor()
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_cam_dist = clampf(_cam_dist * zf, z_min, z_max)
			_save_current_slot_user_state()
			return
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_cam_dist = clampf(_cam_dist / zf, z_min, z_max)
			_save_current_slot_user_state()
			return
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var delta_px: Vector2 = mm.screen_relative if mm.screen_relative.length_squared() > 0.0001 else mm.relative
		var shift_held: bool = mm.shift_pressed or Input.is_physical_key_pressed(KEY_SHIFT)
		var doing_pan: bool = _mmb_dragging or (_rmb_dragging and shift_held)
		if doing_pan:
			_pan_recentering = false
			_apply_mouse_pan(delta_px)
			return
		if _mouse_captured or _rmb_dragging:
			if _indoor_align_active:
				_indoor_align_active = false
				_cam_yaw_target = _cam_yaw_deg
			var slot_m: Dictionary = _get_active_cam_slot()
			var p_min: float = float(slot_m.get("pitch_min", -72.0))
			var p_max: float = float(slot_m.get("pitch_max", 38.0))
			_cam_yaw_target -= delta_px.x * 0.24
			_cam_pitch_deg = clampf(_cam_pitch_deg - delta_px.y * 0.16, p_min, p_max)
			_save_current_slot_user_state()


func _process(dt: float) -> void:
	if not _active:
		if player_body != null and aren_actor != null:
			var vp: Viewport = get_viewport()
			var vp_cam: Camera3D = vp.get_camera_3d() if vp != null else null
			if vp_cam != null and vp_cam != player_cam and is_instance_valid(vp_cam):
				var bz_y: float = clampf(vp_cam.global_transform.basis.z.y, -1.0, 1.0)
				var cam_pitch_deg: float = -rad_to_deg(asin(bz_y))
				var use_blend: float = 0.0 if (_camera_mode == "overhead" and cam_pitch_deg < -10.0) else 1.0
				_apply_overhead_sprite_scale(cam_pitch_deg, use_blend)
		if _combat_camera_active and player_body != null:
			_update_camera_transform(dt, false)
		elif _combat_trauma > 0.0:
			var real_dt: float = clampf(dt / maxf(Engine.time_scale, 0.0001), 0.0, 0.1)
			_combat_trauma = maxf(_combat_trauma - COMBAT_TRAUMA_DECAY * real_dt, 0.0)
			_combat_trauma_clock += real_dt * 30.0
		return

	if player_body == null:
		if _combat_trauma > 0.0:
			var real_dt2: float = clampf(dt / maxf(Engine.time_scale, 0.0001), 0.0, 0.1)
			_combat_trauma = maxf(_combat_trauma - COMBAT_TRAUMA_DECAY * real_dt2, 0.0)
			_combat_trauma_clock += real_dt2 * 30.0
		return

	if _r41_render_frame_start_valid and player_body.global_position.distance_to(_r41_render_frame_start_pos) < 3.45:
		_guard_body_no_solid_pierce(player_body, _r41_render_frame_start_pos, true, _r41_render_frame_start_pos)

	if not _input_locked and _scripted_enabled:
		if bool(_scripted_keys.get("Q", false)) or bool(_scripted_keys.get("R", false)):
			if _indoor_align_active:
				_indoor_align_active = false

	var step_dt: float = clampf(dt, 0.001, 0.05)

	if not _input_locked and _scripted_enabled:
		if bool(_scripted_keys.get("Q", false)):
			_cam_yaw_target -= 85.0 * step_dt
		if bool(_scripted_keys.get("R", false)):
			_cam_yaw_target += 85.0 * step_dt

	var diff: float = _cam_yaw_target - _cam_yaw_deg
	var rmb_active: bool = _rmb_dragging or _mouse_captured
	if rmb_active:
		var desired_vel: float = clampf(diff * 10.0, -360.0, 360.0)
		if absf(diff) < 0.03 and absf(_cam_yaw_vel) < 0.5:
			_cam_yaw_deg = _cam_yaw_target
			_cam_yaw_vel = 0.0
		else:
			_cam_yaw_vel = move_toward(_cam_yaw_vel, desired_vel, 2400.0 * step_dt)
			var next_yaw: float = _cam_yaw_deg + _cam_yaw_vel * step_dt
			if (diff > 0.0 and next_yaw > _cam_yaw_target) or (diff < 0.0 and next_yaw < _cam_yaw_target):
				_cam_yaw_deg = _cam_yaw_target
				_cam_yaw_vel = 0.0
			else:
				_cam_yaw_deg = next_yaw
	else:
		var desired_v: float = clampf(diff * 5.0, -66.0, 66.0)
		_cam_yaw_vel = lerpf(_cam_yaw_vel, desired_v, 1.0 - exp(-10.5 * step_dt))
		if absf(diff) < 0.04 and absf(_cam_yaw_vel) < 0.4:
			_cam_yaw_deg = _cam_yaw_target
			_cam_yaw_vel = 0.0
		else:
			_cam_yaw_deg += _cam_yaw_vel * step_dt

	_update_camera_transform(dt, false)

	if _indoor_align_active:
		if absf(_cam_yaw_target - _cam_yaw_deg) < 0.08 and absf(_cam_yaw_vel) < 0.5:
			_indoor_align_active = false

	if player_body != null and player_body.is_inside_tree():
		_r41_render_frame_start_pos = player_body.global_position
		_r41_render_frame_start_valid = true


func _physics_process(dt: float) -> void:
	if not _active or player_body == null:
		return
	_r41_phys_step_start_pos = player_body.global_position
	_r41_phys_step_start_valid = true
	_sim_time_sec += dt
	_enforce_player_safety_props()
	_tick_npc_yield_recovery(dt)
	if _input_locked:
		player_body.floor_stop_on_slope = true

	if _pending_formation_recheck:
		_recheck_formation_after_physics_sync()
		_pending_formation_recheck = false

	if PartyHelper.step_elevator_riding(self, dt):
		_probe_camera_spring_arm()
		return

	if not _input_locked:
		_step_player_movement(dt)
	else:
		player_body.velocity.x = 0.0
		player_body.velocity.z = 0.0
		if aren_actor != null:
			aren_actor.set_motion_state("idle", Vector3.ZERO)
	_step_companions(dt)
	if _r41_phys_step_start_valid and player_body != null and player_body.is_inside_tree():
		if player_body.global_position.distance_to(_r41_phys_step_start_pos) < 3.45:
			_guard_body_no_solid_pierce(player_body, _r41_phys_step_start_pos, true, _r41_phys_step_start_pos)
	_probe_camera_spring_arm()


func _tick_npc_yield_recovery(dt: float) -> void:
	if not _npc_yield_suppressed or player_body == null:
		return
	_npc_yield_active_timer -= dt
	if _npc_yield_active_timer <= 0.0 and _is_npc_capsule_clear(player_body.global_position):
		_npc_yield_suppressed = false
		_npc_yield_active_timer = 0.0
		player_body.collision_mask = R33_PLAYER_COLLISION_MASK

func _step_elevator_riding(dt: float) -> bool:
	return PartyHelper.step_elevator_riding(self, dt)


func _step_player_movement(dt: float) -> void:
	if player_body == null:
		return
	if _r39_rescue_toast_cooldown > 0.0:
		_r39_rescue_toast_cooldown = maxf(0.0, _r39_rescue_toast_cooldown - dt)

	if not _in_isolated_hall and player_body.global_position.y < R39_WATER_RESCUE_Y:
		_trigger_r39_local_safe_rescue()
		return

	_r39_in_fall_guarded_step = true
	_step_player_movement_combat_dispatch(dt)
	_r39_in_fall_guarded_step = false

	if player_body == null:
		return
	if not _in_isolated_hall and player_body.global_position.y < R39_WATER_RESCUE_Y:
		_trigger_r39_local_safe_rescue()
		return

	_record_r39_safe_land_if_valid(false)
	_update_r39_actor_ground_shadow(player_body, aren_actor)


func _step_player_movement_combat_dispatch(dt: float) -> void:
	if _combat_movement_override and player_body != null:
		_step_combat_dodge_movement(dt)
		return

	if _combat_suppress_jump and not _scripted_enabled:
		var prev_scripted: bool = _scripted_enabled
		var saved_keys: Dictionary = _scripted_keys.duplicate()
		var saved_world_use: bool = _scripted_use_world_dir
		var saved_world_dir: Vector3 = _scripted_world_dir
		var saved_spd: float = _scripted_speed_override

		var mx: float = (1.0 if (Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) else 0.0) - (1.0 if (Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)) else 0.0)
		var mz: float = (1.0 if (Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) else 0.0) - (1.0 if (Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)) else 0.0)
		var inp: Vector2 = Vector2(mx, mz)
		if inp.length_squared() > 1.0:
			inp = inp.normalized()
		var wish: Vector3 = Basis(Vector3.UP, deg_to_rad(_cam_yaw_deg)) * Vector3(inp.x, 0.0, inp.y)
		wish.y = 0.0

		_scripted_enabled = true
		_scripted_use_world_dir = true
		_scripted_world_dir = wish
		_scripted_speed_override = -1.0
		_scripted_keys["Shift"] = Input.is_physical_key_pressed(KEY_SHIFT)
		_scripted_keys["Space"] = false
		_step_player_movement_body(dt)

		_scripted_enabled = prev_scripted
		_scripted_keys = saved_keys
		_scripted_use_world_dir = saved_world_use
		_scripted_world_dir = saved_world_dir
		_scripted_speed_override = saved_spd
		return

	_step_player_movement_body(dt)


func _step_combat_dodge_movement(dt: float) -> void:
	var before_pos: Vector3 = _get_n3d_pos(player_body)
	var h_vel: Vector3 = Vector3(_combat_dodge_vel.x, 0.0, _combat_dodge_vel.z)
	player_body.velocity.x = h_vel.x
	player_body.velocity.z = h_vel.z
	if player_body.is_on_floor():
		player_body.velocity.y = 0.0
	else:
		player_body.velocity.y -= _r32_gravity * dt
	player_body.floor_stop_on_slope = false

	_move_body_with_step_up(player_body, dt)
	_guard_body_no_solid_pierce(player_body, before_pos)
	var after_pos: Vector3 = _get_n3d_pos(player_body)
	if after_pos.y < R32_EXT_FALL_LIMIT_Y:
		teleport_to_spot("1")
		return

	_record_safe_pos_if_valid(false)
	if h_vel.length_squared() > 0.01:
		var dir: Vector3 = h_vel.normalized()
		_last_facing_yaw_deg = rad_to_deg(atan2(dir.x, dir.z))
		if aren_actor != null:
			aren_actor.set_facing_dir(dir)
	if aren_actor != null:
		var actual_vel: Vector3 = Vector3(
			(after_pos.x - before_pos.x) / maxf(dt, 0.001),
			player_body.velocity.y,
			(after_pos.z - before_pos.z) / maxf(dt, 0.001)
		)
		aren_actor.set_motion_state("sprint", actual_vel)


func _step_player_movement_body(dt: float) -> void:
	var wish_dir: Vector3 = Vector3.ZERO
	var sprinting: bool = false
	var jump_down: bool = false

	if _scripted_enabled:
		sprinting = bool(_scripted_keys.get("Shift", false))
		jump_down = bool(_scripted_keys.get("Space", false))
		if _scripted_use_world_dir:
			wish_dir = _scripted_world_dir
		else:
			var mx: float = (1.0 if bool(_scripted_keys.get("D", false)) else 0.0) - (1.0 if bool(_scripted_keys.get("A", false)) else 0.0)
			var mz: float = (1.0 if bool(_scripted_keys.get("S", false)) else 0.0) - (1.0 if bool(_scripted_keys.get("W", false)) else 0.0)
			var inp: Vector2 = Vector2(mx, mz)
			if inp.length_squared() > 1.0:
				inp = inp.normalized()
			wish_dir = Basis(Vector3.UP, deg_to_rad(_cam_yaw_deg)) * Vector3(inp.x, 0.0, inp.y)
			wish_dir.y = 0.0
	else:
		var mx: float = (1.0 if (Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) else 0.0) - (1.0 if (Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)) else 0.0)
		var mz: float = (1.0 if (Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) else 0.0) - (1.0 if (Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)) else 0.0)
		var inp: Vector2 = Vector2(mx, mz)
		if inp.length_squared() > 1.0:
			inp = inp.normalized()
		wish_dir = Basis(Vector3.UP, deg_to_rad(_cam_yaw_deg)) * Vector3(inp.x, 0.0, inp.y)
		wish_dir.y = 0.0
		sprinting = Input.is_physical_key_pressed(KEY_SHIFT)
		jump_down = Input.is_physical_key_pressed(KEY_SPACE)

	var jump_just_pressed: bool = jump_down and not _prev_jump_down
	_prev_jump_down = jump_down

	var has_wish: bool = wish_dir.length_squared() > 0.001
	var sliding_escape: bool = false
	if has_wish:
		wish_dir = wish_dir.normalized()
		if _r41_escape_slide_timer > 0.0:
			_r41_escape_slide_timer = maxf(0.0, _r41_escape_slide_timer - dt)
			if _r41_escape_slide_dir.length_squared() > 0.001:
				var slide_w: float = clampf(_r41_escape_slide_timer / 0.75, 0.45, 0.92)
				var blended: Vector3 = wish_dir.lerp(_r41_escape_slide_dir, slide_w)
				blended.y = 0.0
				wish_dir = blended.normalized() if blended.length_squared() > 0.001 else _r41_escape_slide_dir
				sliding_escape = true
		if not _mmb_dragging and _cam_pan_offset.length_squared() > 0.0001:
			_pan_recentering = true
		var target_yaw: float = rad_to_deg(atan2(wish_dir.x, wish_dir.z))
		_last_facing_yaw_deg = _lerp_angle_deg(_last_facing_yaw_deg, target_yaw, minf(1.0, dt * 16.0))
		if aren_actor != null:
			aren_actor.set_facing_dir(wish_dir)
	else:
		_r41_escape_slide_timer = 0.0

	var max_sprint: float = _r32_int_sprint_speed if _is_interior_space() else _r32_sprint_speed
	var spd: float = _scripted_speed_override if (_scripted_enabled and _scripted_speed_override > 0.0) else (max_sprint if sprinting else _r32_walk_speed)
	if sliding_escape:
		spd = maxf(spd, 4.0)
	var cur_h: Vector2 = Vector2(player_body.velocity.x, player_body.velocity.z)
	var tgt_h: Vector2 = Vector2(wish_dir.x * spd, wish_dir.z * spd)
	var on_floor_now: bool = player_body.is_on_floor()
	var rate: float = (MOVE_ACCEL if on_floor_now else MOVE_ACCEL * 0.88) if tgt_h.length_squared() > 0.01 else (MOVE_DECEL if on_floor_now else 14.0)
	var next_h: Vector2 = cur_h.move_toward(tgt_h, rate * dt)
	player_body.velocity.x = next_h.x
	player_body.velocity.z = next_h.y

	if on_floor_now:
		_coyote_timer = _r32_coyote_sec
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - dt)

	if jump_just_pressed or (_scripted_enabled and jump_down and on_floor_now):
		_jump_buffer_timer = _r32_jump_buffer_sec
	else:
		_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - dt)

	if _coyote_timer > 0.0 and _jump_buffer_timer > 0.0:
		player_body.velocity.y = _r32_jump_speed
		_coyote_timer = 0.0
		_jump_buffer_timer = 0.0
	elif on_floor_now:
		player_body.velocity.y = 0.0
	else:
		player_body.velocity.y -= _r32_gravity * dt

	player_body.floor_stop_on_slope = (wish_dir.length_squared() < 0.001)

	var before_pos: Vector3 = player_body.global_position
	_move_body_with_step_up(player_body, dt)
	_guard_body_no_solid_pierce(player_body, before_pos)

	if player_body.global_position.y < R32_EXT_FALL_LIMIT_Y:
		teleport_to_spot("1")
		return

	var pre_watchdog_hspd: float = Vector2(player_body.global_position.x - before_pos.x, player_body.global_position.z - before_pos.z).length() / maxf(dt, 0.001)

	_step_soft_npc_yield(dt, wish_dir, pre_watchdog_hspd)

	var cur_p: Vector3 = player_body.global_position
	if not _r41_stuck_anchor_inited or cur_p.distance_to(_r41_stuck_anchor_pos) > 3.5:
		_r41_stuck_anchor_pos = cur_p
		_r41_stuck_anchor_timer = 0.0
		_r41_stuck_anchor_inited = true
	if not _r41_render_frame_start_valid or cur_p.distance_to(_r41_render_frame_start_pos) > 3.5:
		_r41_render_frame_start_pos = cur_p
		_r41_render_frame_start_valid = true

	_disp_ring.append({"t": _sim_time_sec, "pos": cur_p})
	while _disp_ring.size() > 2 and (_sim_time_sec - float(_disp_ring[1]["t"])) > 1.65:
		_disp_ring.pop_front()
	var net_disp_recover: float = 999.0
	var disp_span_ok: bool = false
	if not _disp_ring.is_empty():
		var oldest_t: float = float(_disp_ring[0]["t"])
		if (_sim_time_sec - oldest_t) >= (_r33_watchdog_recover_sec - 0.04):
			disp_span_ok = true
			net_disp_recover = cur_p.distance_to(_disp_ring[0]["pos"] as Vector3)

	if _watchdog_slide_cooldown > 0.0:
		_watchdog_slide_cooldown = maxf(0.0, _watchdog_slide_cooldown - dt)

	if wish_dir.length() > 0.01:
		if cur_p.distance_to(_r41_stuck_anchor_pos) >= 0.22:
			_r41_stuck_anchor_pos = cur_p
			_r41_stuck_anchor_timer = 0.0
		else:
			_r41_stuck_anchor_timer += dt

		if pre_watchdog_hspd < 0.12 or _r41_stuck_anchor_timer >= 0.45:
			_stuck_move_timer += dt
		elif pre_watchdog_hspd < 0.45 and disp_span_ok and net_disp_recover < 0.15:
			_stuck_move_timer += dt
		elif pre_watchdog_hspd >= 0.45 and (not disp_span_ok or net_disp_recover >= 0.18):
			_stuck_move_timer = 0.0
		else:
			_stuck_move_timer = maxf(0.0, _stuck_move_timer - dt * 2.0)

		if _r41_stuck_anchor_timer >= 1.00:
			if _try_r41_radial_stuck_escape(wish_dir):
				_stuck_move_timer = 0.0
				_r41_stuck_anchor_timer = 0.0
				_r41_stuck_anchor_pos = player_body.global_position
				_watchdog_slide_cooldown = 0.0
			elif _r41_stuck_anchor_timer >= 1.40 and _apply_r33_stage2_safe_recovery():
				_stuck_move_timer = 0.0
				_r41_stuck_anchor_timer = 0.0
				_r41_stuck_anchor_pos = player_body.global_position
				_watchdog_slide_cooldown = 0.0
			elif _watchdog_slide_cooldown <= 0.0 and _apply_r33_all_layer_watchdog_slide(wish_dir):
				_watchdog_slide_cooldown = 0.14
		elif _stuck_move_timer > _r33_watchdog_recover_sec and disp_span_ok and net_disp_recover < 0.15:
			if _apply_r33_stage2_safe_recovery():
				_stuck_move_timer = 0.0
				_r41_stuck_anchor_timer = 0.0
				_r41_stuck_anchor_pos = player_body.global_position
				_watchdog_slide_cooldown = 0.0
			elif _watchdog_slide_cooldown <= 0.0 and _apply_r33_all_layer_watchdog_slide(wish_dir):
				_watchdog_slide_cooldown = 0.14
		elif (_stuck_move_timer > _r33_watchdog_slide_sec or _r41_stuck_anchor_timer >= 0.55) and _watchdog_slide_cooldown <= 0.0:
			if _apply_r33_all_layer_watchdog_slide(wish_dir):
				_watchdog_slide_cooldown = 0.14
	else:
		_stuck_move_timer = 0.0
		_r41_stuck_anchor_pos = cur_p
		_r41_stuck_anchor_timer = 0.0

	_guard_body_no_solid_pierce(player_body, before_pos)
	if _r41_render_frame_start_valid and player_body.global_position.distance_to(_r41_render_frame_start_pos) < 3.45:
		if not _is_los_clear_solid(_r41_render_frame_start_pos, player_body.global_position):
			_guard_body_no_solid_pierce(player_body, before_pos, true, _r41_render_frame_start_pos)

	_record_safe_pos_if_valid(false)

	var moved_step: float = player_body.global_position.distance_to(before_pos)
	var prev_crumb: Vector3 = _breadcrumbs[0] if not _breadcrumbs.is_empty() else player_body.global_position
	if _breadcrumbs.is_empty() or player_body.global_position.distance_to(prev_crumb) >= TRAIL_STEP_M:
		_breadcrumbs.push_front(player_body.global_position)
		if _breadcrumbs.size() > TRAIL_MAX_PTS:
			_breadcrumbs.pop_back()

	var actual_hspd: float = Vector2(player_body.global_position.x - before_pos.x, player_body.global_position.z - before_pos.z).length() / maxf(dt, 0.001)
	var want_moving: bool = has_wish and actual_hspd > 0.35
	if want_moving:
		_player_was_moving = true
		_player_idle_anchor = player_body.global_position
	elif _player_was_moving and moved_step < 0.005:
		_player_was_moving = false
		_player_idle_anchor = player_body.global_position

	if aren_actor != null:
		var anim_vel: Vector3 = Vector3(
			(player_body.global_position.x - before_pos.x) / maxf(dt, 0.001),
			player_body.velocity.y,
			(player_body.global_position.z - before_pos.z) / maxf(dt, 0.001)
		)
		var hspd: float = Vector2(anim_vel.x, anim_vel.z).length()
		if not player_body.is_on_floor():
			aren_actor.set_motion_state("jump", anim_vel)
		elif hspd > _r32_walk_speed + 0.9:
			aren_actor.set_motion_state("sprint", anim_vel)
		elif hspd > 0.35:
			aren_actor.set_motion_state("walk", anim_vel)
		else:
			aren_actor.set_motion_state("idle", Vector3.ZERO)


func _step_soft_npc_yield(dt: float, wish_dir: Vector3, actual_hspd: float) -> void:
	if player_body == null or _npc_yield_suppressed:
		return
	if wish_dir.length() <= 0.01 or actual_hspd >= 0.35:
		_npc_yield_timer = 0.0
		return

	var hit_npc: bool = false
	for ci: int in range(player_body.get_slide_collision_count()):
		var kcol: KinematicCollision3D = player_body.get_slide_collision(ci)
		if kcol != null:
			var col_obj: Object = kcol.get_collider()
			if col_obj is CollisionObject3D and (((col_obj as CollisionObject3D).collision_layer & LAYER_NPC) != 0):
				hit_npc = true
				break

	if not hit_npc and player_body.is_inside_tree():
		var world: World3D = player_body.get_world_3d()
		if world != null and world.direct_space_state != null:
			_npc_probe_cap.radius = 0.32
			_npc_probe_cap.height = CHAR_HEIGHT_M - 0.04
			_npc_probe_sq.shape = _npc_probe_cap
			_npc_probe_sq.transform = Transform3D(Basis.IDENTITY, player_body.global_position + wish_dir * 0.14 + Vector3(0.0, CHAR_HEIGHT_M * 0.5 + 0.02, 0.0))
			_npc_probe_sq.collision_mask = LAYER_NPC
			_npc_probe_sq.collide_with_areas = false
			_npc_probe_sq.collide_with_bodies = true
			_npc_probe_sq.exclude = [player_body.get_rid()]
			if not world.direct_space_state.intersect_shape(_npc_probe_sq, 1).is_empty():
				hit_npc = true

	if hit_npc:
		_npc_yield_timer += dt
		if _npc_yield_timer >= _r33_npc_yield_sec:
			player_body.collision_mask = R33_PLAYER_COLLISION_MASK & (~LAYER_NPC)
			_npc_yield_suppressed = true
			_npc_yield_active_timer = R33_NPC_YIELD_DURATION_SEC
			_npc_yield_timer = 0.0
			_diag_npc_yields += 1
	else:
		_npc_yield_timer = 0.0


func _move_body_with_step_up(body: CharacterBody3D, dt: float) -> void:
	var step_start: Vector3 = body.global_position
	var hvel: Vector3 = Vector3(body.velocity.x, 0.0, body.velocity.z)
	if not body.is_on_floor() or body.velocity.y > 0.25 or hvel.length_squared() < 0.01:
		body.move_and_slide()
		_guard_body_no_solid_pierce(body, step_start)
		return

	var orig_tf: Transform3D = body.global_transform
	var orig_vel: Vector3 = body.velocity
	_q_motion0.from = orig_tf
	_q_motion0.motion = hvel * dt
	_q_motion0.margin = body.safe_margin
	if not PhysicsServer3D.body_test_motion(body.get_rid(), _q_motion0, _r_motion0):
		body.move_and_slide()
		_guard_body_no_solid_pierce(body, step_start)
		return

	var n0: Vector3 = _r_motion0.get_collision_normal(0)
	if n0.y >= 0.72:
		body.move_and_slide()
		_guard_body_no_solid_pierce(body, step_start)
		return

	var col0: Object = _r_motion0.get_collider(0)
	var is_walkable_hit: bool = (col0 is CollisionObject3D) and (((col0 as CollisionObject3D).collision_layer & LAYER_WALKABLE) != 0)
	if not is_walkable_hit:
		body.move_and_slide()
		_guard_body_no_solid_pierce(body, step_start)
		return

	if _try_safe_step_up_r32(body, orig_tf, hvel.normalized(), hvel.length() * dt, _r_motion0.get_travel()):
		body.velocity = Vector3(orig_vel.x, 0.0, orig_vel.z)
		body.move_and_slide()
		_guard_body_no_solid_pierce(body, step_start)
		return

	body.move_and_slide()
	_guard_body_no_solid_pierce(body, step_start)


func _try_safe_step_up_r32(
	body: CharacterBody3D,
	orig_tf: Transform3D,
	cand_dir: Vector3,
	horiz_dist: float,
	base_travel: Vector3
) -> bool:
	_q_motion_up.from = orig_tf
	_q_motion_up.motion = Vector3(0.0, 0.32, 0.0)
	_q_motion_up.margin = body.safe_margin
	var hit_up: bool = PhysicsServer3D.body_test_motion(body.get_rid(), _q_motion_up, _r_motion_up)
	var up_avail: float = _r_motion_up.get_travel().y if hit_up else 0.32
	if up_avail < 0.08:
		return false
	var up_tf: Transform3D = orig_tf.translated(Vector3(0.0, up_avail, 0.0))

	var probe_dist: float = maxf(horiz_dist + 0.04, 0.14)
	_q_motion_fwd.from = up_tf
	_q_motion_fwd.motion = cand_dir * probe_dist
	_q_motion_fwd.margin = body.safe_margin
	var hit_fwd: bool = PhysicsServer3D.body_test_motion(body.get_rid(), _q_motion_fwd, _r_motion_fwd)
	if hit_fwd:
		var fwd_moved: float = _r_motion_fwd.get_travel().dot(cand_dir)
		if _r_motion_fwd.get_collision_normal(0).y < 0.60 and fwd_moved <= base_travel.dot(cand_dir) + 0.03:
			return false
		if fwd_moved < 0.04:
			return false
	var fwd_travel: Vector3 = _r_motion_fwd.get_travel() if hit_fwd else (cand_dir * probe_dist)
	var top_tf: Transform3D = up_tf.translated(fwd_travel)

	_q_motion_down.from = top_tf
	_q_motion_down.motion = Vector3(0.0, -(up_avail + 0.04), 0.0)
	_q_motion_down.margin = body.safe_margin
	if not PhysicsServer3D.body_test_motion(body.get_rid(), _q_motion_down, _r_motion_down):
		return false
	if _r_motion_down.get_collision_normal(0).y < 0.72:
		return false
	var col_down: Object = _r_motion_down.get_collider(0)
	if not (col_down is CollisionObject3D) or (((col_down as CollisionObject3D).collision_layer) & LAYER_WALKABLE) == 0:
		return false
	var landing_y: float = top_tf.origin.y + _r_motion_down.get_travel().y
	var dy: float = landing_y - orig_tf.origin.y
	if dy <= 0.015 or dy > 0.305:
		return false
	var check_end: Vector3 = Vector3(top_tf.origin.x, landing_y + 0.004, top_tf.origin.z)
	if not _is_los_clear_solid(orig_tf.origin, check_end):
		return false
	body.global_position.y = landing_y + 0.004
	return true


func _apply_r33_all_layer_watchdog_slide(wish_dir: Vector3) -> bool:
	if player_body == null or not player_body.is_inside_tree():
		return false
	var world: World3D = player_body.get_world_3d()
	if world == null or world.direct_space_state == null:
		return false
	var space: PhysicsDirectSpaceState3D = world.direct_space_state
	var excl: Array[RID] = [player_body.get_rid()]
	var ppos: Vector3 = player_body.global_position

	_watchdog_cap.radius = 0.34
	_watchdog_cap.height = CHAR_HEIGHT_M - 0.02
	_watchdog_sq.shape = _watchdog_cap
	_watchdog_sq.transform = Transform3D(Basis.IDENTITY, ppos + Vector3(0.0, CHAR_HEIGHT_M * 0.5 + 0.01, 0.0))
	_watchdog_sq.collision_mask = R33_WATCHDOG_MASK
	_watchdog_sq.collide_with_areas = false
	_watchdog_sq.collide_with_bodies = true
	_watchdog_sq.exclude = excl

	var rest_n: Vector3 = Vector3.ZERO
	var rest: Dictionary = space.get_rest_info(_watchdog_sq)
	if not rest.is_empty():
		var rn: Vector3 = rest.get("normal", Vector3.ZERO) as Vector3
		rest_n = Vector3(rn.x, 0.0, rn.z)
		if rest_n.length_squared() > 0.0001:
			rest_n = rest_n.normalized()

	if rest_n.length_squared() < 0.0001:
		var slide_sum: Vector3 = Vector3.ZERO
		for ci: int in range(player_body.get_slide_collision_count()):
			var sc: KinematicCollision3D = player_body.get_slide_collision(ci)
			if sc != null:
				var sn: Vector3 = sc.get_normal()
				if sn.y < 0.65:
					slide_sum += Vector3(sn.x, 0.0, sn.z)
		if slide_sum.length_squared() > 0.0001:
			rest_n = slide_sum.normalized()

	var waist: Vector3 = ppos + Vector3(0.0, 0.88, 0.0)
	var ankle: Vector3 = ppos + Vector3(0.0, 0.34, 0.0)
	var shin: Vector3 = ppos + Vector3(0.0, 0.16, 0.0)
	var ray_len: float = 0.78
	var best_dir: Vector3 = Vector3.ZERO
	var best_score: float = -1e9
	var found_open: bool = false

	for ai: int in range(12):
		var ang: float = float(ai) * (TAU / 12.0)
		var dir: Vector3 = Vector3(cos(ang), 0.0, sin(ang))
		var min_frac: float = 1.0
		for orig_idx: int in range(3):
			var orig: Vector3 = waist if orig_idx == 0 else (ankle if orig_idx == 1 else shin)
			var mask_use: int = (LAYER_SOLID | LAYER_GUARDRAIL | LAYER_NPC) if orig_idx == 2 else R33_WATCHDOG_MASK
			var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(orig, orig + dir * ray_len, mask_use, excl)
			rq.collide_with_areas = false
			rq.collide_with_bodies = true
			rq.hit_from_inside = true
			var rh: Dictionary = space.intersect_ray(rq)
			if not rh.is_empty():
				var col_obj: Object = rh.get("collider", null)
				var is_walk_only: bool = (col_obj is CollisionObject3D) and (((col_obj as CollisionObject3D).collision_layer & (LAYER_SOLID | LAYER_GUARDRAIL | LAYER_NPC)) == 0)
				var hn: Vector3 = rh.get("normal", Vector3.ZERO) as Vector3
				if is_walk_only and hn.y >= 0.65:
					continue
				var hp: Vector3 = rh.get("position", orig + dir * ray_len) as Vector3
				min_frac = minf(min_frac, clampf(orig.distance_to(hp) / ray_len, 0.0, 1.0))

		var floor_ok: bool = _has_solid_floor_underfoot(ppos + dir * 0.48)
		var score: float = dir.dot(wish_dir) * 0.65 + (dir.dot(rest_n) * 0.55 if rest_n.length_squared() > 0.001 else 0.0)
		if min_frac >= 0.94 and floor_ok:
			score += 2.2
			found_open = true
		else:
			score += min_frac * 1.2 - 1.5
		if not floor_ok:
			score -= 1.8

		if score > best_score:
			best_score = score
			best_dir = dir

	var escape: Vector3 = best_dir if (found_open or rest_n.length_squared() < 0.001) else rest_n
	if escape.length_squared() < 0.0001:
		return false
	escape = escape.normalized()

	var pre_p: Vector3 = player_body.global_position
	if rest_n.length_squared() > 0.001:
		player_body.move_and_collide(rest_n * 0.06)
	player_body.move_and_collide(escape * 0.14)
	var post_p: Vector3 = player_body.global_position
	if (
		not _is_los_clear_solid(pre_p, post_p)
		or not _is_capsule_clear_solid(player_body, post_p)
		or not _has_solid_floor_underfoot(post_p)
	):
		player_body.global_position = pre_p
		return false
	_diag_watchdog_slides += 1
	return true


func _find_best_recovery_spot(ppos: Vector3, min_dist: float, max_dist: float, prefer_recent: bool) -> Dictionary:
	var best_pt: Vector3 = Vector3.ZERO
	var best_d: float = 1e9
	var found: bool = false

	for pass_idx: int in range(2):
		var use_min: float = min_dist if pass_idx == 0 else minf(min_dist, 0.42)
		for cand: Vector3 in _safe_pos_history:
			if absf(cand.y - ppos.y) >= 1.2:
				continue
			var d: float = cand.distance_to(ppos)
			if d < use_min or d > max_dist:
				continue
			if not _is_capsule_clear_solid(player_body, cand):
				continue
			if not _has_solid_floor_underfoot(cand):
				continue
			if not _is_los_clear_solid(ppos, cand):
				continue
			if prefer_recent:
				return {"found": true, "pos": cand}
			if d < best_d:
				best_d = d
				best_pt = cand
				found = true
		if found:
			return {"found": true, "pos": best_pt}

	for r: float in [0.8, 1.2, 1.6, 2.1, 2.6]:
		if r < min_dist or r > max_dist:
			continue
		for ai: int in range(16):
			var ang: float = float(ai) * (TAU / 16.0)
			var wx: float = ppos.x + cos(ang) * r
			var wz: float = ppos.z + sin(ang) * r
			var g: Dictionary = _probe_ground(wx, wz, ppos.y)
			if not bool(g.get("hit", false)):
				continue
			var gy: float = float(g["y"])
			if absf(gy - ppos.y) >= 1.2:
				continue
			var cand: Vector3 = Vector3(wx, gy, wz)
			if not _is_capsule_clear_solid(player_body, cand):
				continue
			if not _has_solid_floor_underfoot(cand):
				continue
			if not _is_npc_capsule_clear(cand):
				continue
			if not _is_los_clear_solid(ppos, cand):
				continue
			var d: float = cand.distance_to(ppos)
			if d < best_d:
				best_d = d
				best_pt = cand
				found = true
		if found:
			return {"found": true, "pos": best_pt}

	return {"found": found, "pos": best_pt}


func _apply_r33_stage2_safe_recovery() -> bool:
	if player_body == null or not player_body.is_inside_tree():
		return false
	var ppos: Vector3 = player_body.global_position
	var res: Dictionary = _find_best_recovery_spot(ppos, 0.6, 3.2, true)
	if not bool(res.get("found", false)):
		res = _find_best_recovery_spot(ppos, 0.35, 3.2, false)
	if not bool(res.get("found", false)):
		return false
	var target: Vector3 = res["pos"] as Vector3
	player_body.velocity = Vector3.ZERO
	player_body.global_position = target
	player_body.reset_physics_interpolation()
	_disp_ring.clear()
	_r41_stuck_anchor_pos = target
	_r41_stuck_anchor_timer = 0.0
	_breadcrumbs.push_front(target)
	if _breadcrumbs.size() > TRAIL_MAX_PTS:
		_breadcrumbs.pop_back()
	_reposition_companions_clear(target, 0.85)
	_diag_auto_recoveries += 1
	return true


func trigger_manual_unstuck() -> bool:
	if player_body == null or not player_body.is_inside_tree():
		return false
	var ppos: Vector3 = player_body.global_position
	var res: Dictionary = _find_best_recovery_spot(ppos, 0.5, 3.2, false)
	if not bool(res.get("found", false)):
		res = _find_best_recovery_spot(ppos, 0.05, 3.6, false)

	var target: Vector3 = (res["pos"] as Vector3) if bool(res.get("found", false)) else ppos
	if not bool(res.get("found", false)):
		var g: Dictionary = _probe_ground(ppos.x, ppos.z, ppos.y)
		if bool(g.get("hit", false)) and absf(float(g["y"]) - ppos.y) < 1.2:
			target = Vector3(ppos.x, float(g["y"]), ppos.z)

	player_body.velocity = Vector3.ZERO
	player_body.global_position = target
	player_body.reset_physics_interpolation()
	_stuck_move_timer = 0.0
	_npc_yield_timer = 0.0
	_disp_ring.clear()
	if _npc_yield_suppressed and _is_npc_capsule_clear(target):
		_npc_yield_suppressed = false
		_npc_yield_active_timer = 0.0
		player_body.collision_mask = R33_PLAYER_COLLISION_MASK

	_seed_trail_behind(target, _last_facing_yaw_deg)
	_reposition_companions_clear(target, 0.85)
	_record_safe_pos_if_valid(true)
	_diag_manual_unstucks += 1

	if _ui_hud != null and is_instance_valid(_ui_hud) and _ui_hud.has_method("show_toast"):
		_ui_hud.call("show_toast", "已自动脱离卡点", 2.4)
	return true


func _is_npc_capsule_clear(foot_pos: Vector3) -> bool:
	if player_body == null or not player_body.is_inside_tree():
		return true
	var world: World3D = player_body.get_world_3d()
	if world == null or world.direct_space_state == null:
		return true
	_npc_probe_cap.radius = 0.31
	_npc_probe_cap.height = CHAR_HEIGHT_M - 0.04
	_npc_probe_sq.shape = _npc_probe_cap
	_npc_probe_sq.transform = Transform3D(Basis.IDENTITY, foot_pos + Vector3(0.0, CHAR_HEIGHT_M * 0.5 + 0.02, 0.0))
	_npc_probe_sq.collision_mask = LAYER_NPC
	_npc_probe_sq.collide_with_areas = false
	_npc_probe_sq.collide_with_bodies = true
	_npc_probe_sq.exclude = [player_body.get_rid()]
	return world.direct_space_state.intersect_shape(_npc_probe_sq, 1).is_empty()

func _is_capsule_clear(body: CharacterBody3D, foot_pos: Vector3) -> bool:
	var world := body.get_world_3d()
	if world == null or world.direct_space_state == null:
		return true
	_q_cap.radius = 0.26
	_q_cap.height = CHAR_HEIGHT_M - 0.06
	_q_shape.shape = _q_cap
	_q_shape.transform = Transform3D(Basis.IDENTITY, foot_pos + Vector3(0.0, CHAR_HEIGHT_M * 0.5 + 0.02, 0.0))
	_q_shape.collision_mask = LAYER_SOLID | LAYER_GUARDRAIL
	_q_shape.exclude = [body.get_rid()]
	return world.direct_space_state.intersect_shape(_q_shape, 1).is_empty()

func _is_capsule_clear_solid(body: CharacterBody3D, foot_pos: Vector3) -> bool:
	if body == null or not body.is_inside_tree():
		return true
	var world: World3D = body.get_world_3d()
	if world == null or world.direct_space_state == null:
		return true
	_safe_cap.radius = 0.295
	_safe_cap.height = CHAR_HEIGHT_M - 0.04
	_safe_sq.shape = _safe_cap
	_safe_sq.transform = Transform3D(Basis.IDENTITY, foot_pos + Vector3(0.0, CHAR_HEIGHT_M * 0.5 + 0.02, 0.0))
	_safe_sq.collision_mask = LAYER_SOLID | LAYER_GUARDRAIL
	_safe_sq.collide_with_areas = false
	_safe_sq.collide_with_bodies = true
	_safe_sq.exclude = [body.get_rid()]
	return world.direct_space_state.intersect_shape(_safe_sq, 1).is_empty()

func _has_solid_floor_underfoot(foot_pos: Vector3) -> bool:
	if player_body == null or not player_body.is_inside_tree():
		return true
	var world: World3D = player_body.get_world_3d()
	if world == null or world.direct_space_state == null:
		return false
	var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		foot_pos + Vector3(0.0, 0.28, 0.0),
		foot_pos - Vector3(0.0, 0.30, 0.0),
		LAYER_WALKABLE | LAYER_SOLID,
		[player_body.get_rid()]
	)
	rq.collide_with_areas = false
	rq.collide_with_bodies = true
	rq.hit_from_inside = false
	var hit: Dictionary = world.direct_space_state.intersect_ray(rq)
	if hit.is_empty():
		return false
	return (hit.get("normal", Vector3.UP) as Vector3).y >= 0.65

func _find_solid_pierce_hit(from_foot: Vector3, to_foot: Vector3) -> Dictionary:
	if player_body == null or not player_body.is_inside_tree():
		return {"hit": false}
	var world: World3D = player_body.get_world_3d()
	if world == null or world.direct_space_state == null:
		return {"hit": false}
	var seg_len: float = from_foot.distance_to(to_foot)
	if seg_len < 0.015:
		return {"hit": false}
	var mask_sg: int = LAYER_SOLID | LAYER_GUARDRAIL
	var excl: Array[RID] = [player_body.get_rid()]
	var space: PhysicsDirectSpaceState3D = world.direct_space_state
	for h_off: float in [0.25, 0.75, 0.92, 1.15, 1.55]:
		var off_v: Vector3 = Vector3(0.0, h_off, 0.0)
		var p_a: Vector3 = from_foot + off_v
		var p_b: Vector3 = to_foot + off_v
		var rq_ab: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(p_a, p_b, mask_sg, excl)
		rq_ab.collide_with_areas = false
		rq_ab.collide_with_bodies = true
		rq_ab.hit_from_inside = true
		var hit_ab: Dictionary = space.intersect_ray(rq_ab)
		if not hit_ab.is_empty():
			var hn_ab: Vector3 = hit_ab.get("normal", Vector3.ZERO) as Vector3
			var col_ab: Object = hit_ab.get("collider", null)
			var walkable_top_ab: bool = (h_off < 0.5) and (col_ab is CollisionObject3D) and (((col_ab as CollisionObject3D).collision_layer & LAYER_WALKABLE) != 0) and hn_ab.y >= 0.55
			if not walkable_top_ab:
				return {"hit": true, "pos": hit_ab.get("position", p_b), "normal": hn_ab}
		var rq_ba: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(p_b, p_a, mask_sg, excl)
		rq_ba.collide_with_areas = false
		rq_ba.collide_with_bodies = true
		rq_ba.hit_from_inside = true
		var hit_ba: Dictionary = space.intersect_ray(rq_ba)
		if not hit_ba.is_empty():
			var hn_ba: Vector3 = hit_ba.get("normal", Vector3.ZERO) as Vector3
			var col_ba: Object = hit_ba.get("collider", null)
			var walkable_top_ba: bool = (h_off < 0.5) and (col_ba is CollisionObject3D) and (((col_ba as CollisionObject3D).collision_layer & LAYER_WALKABLE) != 0) and hn_ba.y >= 0.55
			if not walkable_top_ba:
				return {"hit": true, "pos": hit_ba.get("position", p_a), "normal": hn_ba}
	if seg_len > 0.35:
		var mid_pos: Vector3 = (from_foot + to_foot) * 0.5
		if not _is_capsule_clear_solid(player_body, mid_pos):
			return {"hit": true, "pos": mid_pos, "normal": (from_foot - to_foot).normalized()}
	return {"hit": false}


func _guard_body_no_solid_pierce(
	body: CharacterBody3D,
	start_pos: Vector3,
	use_chord: bool = false,
	chord_anchor: Vector3 = Vector3.ZERO
) -> void:
	if body == null or not body.is_inside_tree():
		return
	var cur_p: Vector3 = body.global_position
	var anchor_from: Vector3 = chord_anchor if use_chord else start_pos
	var pierce: Dictionary = _find_solid_pierce_hit(anchor_from, cur_p)
	if not bool(pierce.get("hit", false)) and use_chord:
		pierce = _find_solid_pierce_hit(start_pos, cur_p)
	if not bool(pierce.get("hit", false)):
		return

	var hit_n: Vector3 = pierce.get("normal", Vector3.ZERO) as Vector3
	var hn_xz: Vector3 = Vector3(hit_n.x, 0.0, hit_n.z)
	if hn_xz.length_squared() < 0.0001:
		hn_xz = Vector3(start_pos.x - cur_p.x, 0.0, start_pos.z - cur_p.z)
	if hn_xz.length_squared() > 0.0001:
		hn_xz = hn_xz.normalized()

	var move_xz: Vector3 = Vector3(cur_p.x - start_pos.x, 0.0, cur_p.z - start_pos.z)
	var slid_ok: bool = false
	if hn_xz.length_squared() > 0.0001 and move_xz.length_squared() > 0.0004:
		var tang: Vector3 = Vector3(-hn_xz.z, 0.0, hn_xz.x)
		if move_xz.dot(tang) < 0.0:
			tang = -tang
		var tang_dist: float = clampf(move_xz.dot(tang), 0.0, 0.25)
		if tang_dist >= 0.015:
			var slide_y: float = cur_p.y if absf(cur_p.y - start_pos.y) <= 0.25 else start_pos.y
			var cand_slide: Vector3 = Vector3(start_pos.x + tang.x * tang_dist, slide_y, start_pos.z + tang.z * tang_dist)
			if (
				_is_los_clear_solid(anchor_from, cand_slide)
				and _is_los_clear_solid(start_pos, cand_slide)
				and _is_capsule_clear_solid(body, cand_slide)
				and _has_solid_floor_underfoot(cand_slide)
			):
				body.global_position = cand_slide
				body.reset_physics_interpolation()
				slid_ok = true
	if not slid_ok:
		body.global_position = start_pos
		body.reset_physics_interpolation()

	if hn_xz.length_squared() > 0.0001:
		var vn: float = Vector3(body.velocity.x, 0.0, body.velocity.z).dot(hn_xz)
		if vn < 0.0:
			body.velocity.x -= hn_xz.x * vn
			body.velocity.z -= hn_xz.z * vn


func _try_r41_radial_stuck_escape(wish_dir: Vector3) -> bool:
	if player_body == null or not player_body.is_inside_tree():
		return false
	var world: World3D = player_body.get_world_3d()
	if world == null or world.direct_space_state == null:
		return false
	var space: PhysicsDirectSpaceState3D = world.direct_space_state
	var excl: Array[RID] = [player_body.get_rid()]
	var ppos: Vector3 = player_body.global_position
	var dirs: Array[Vector3] = []
	for ai: int in range(16):
		var rad: float = deg_to_rad(float(ai) * 22.5)
		dirs.append(Vector3(cos(rad), 0.0, sin(rad)))
	var w_xz: Vector3 = Vector3(wish_dir.x, 0.0, wish_dir.z)
	if w_xz.length_squared() > 0.001:
		w_xz = w_xz.normalized()
		dirs.sort_custom(func(a: Vector3, b: Vector3) -> bool:
			var da: float = a.dot(w_xz)
			var db: float = b.dot(w_xz)
			var sa: float = absf(da) + (0.0 if da <= 0.05 else 0.18)
			var sb: float = absf(db) + (0.0 if db <= 0.05 else 0.18)
			return sa < sb
		)
	else:
		w_xz = Vector3(0.0, 0.0, 1.0)

	for pass_idx: int in range(2):
		var require_npc_clear: bool = (pass_idx == 0)
		for dist_m: float in [0.38, 0.72, 1.20, 1.75]:
			for dvec: Vector3 in dirs:
				var wx: float = ppos.x + dvec.x * dist_m
				var wz: float = ppos.z + dvec.z * dist_m
				var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
					Vector3(wx, ppos.y + 1.05, wz),
					Vector3(wx, ppos.y - 1.10, wz),
					LAYER_WALKABLE,
					excl
				)
				rq.collide_with_areas = false
				rq.collide_with_bodies = true
				rq.hit_from_inside = false
				var hit: Dictionary = space.intersect_ray(rq)
				if hit.is_empty():
					continue
				var hn: Vector3 = hit.get("normal", Vector3.UP) as Vector3
				if hn.y < 0.65:
					continue
				var floor_y: float = (hit.get("position", Vector3(wx, ppos.y, wz)) as Vector3).y
				if floor_y <= R39_SAFE_LAND_MIN_Y or absf(floor_y - ppos.y) > 0.95:
					continue
				var cand: Vector3 = Vector3(wx, floor_y + 0.01, wz)
				if not _is_los_clear_solid(ppos, cand):
					continue
				if _r41_render_frame_start_valid and _r41_render_frame_start_pos.distance_to(cand) < 3.45:
					if not _is_los_clear_solid(_r41_render_frame_start_pos, cand):
						continue
				if _r41_phys_step_start_valid and _r41_phys_step_start_pos.distance_to(cand) < 3.45:
					if not _is_los_clear_solid(_r41_phys_step_start_pos, cand):
						continue
				if not _is_capsule_clear_solid(player_body, cand) or not _is_capsule_clear(player_body, cand):
					continue
				if require_npc_clear and not _is_npc_capsule_clear(cand):
					continue
				player_body.velocity.y = minf(player_body.velocity.y, 0.0)
				player_body.global_position = cand
				player_body.reset_physics_interpolation()
				_r41_escape_slide_dir = dvec
				_r41_escape_slide_timer = 0.75
				_disp_ring.clear()
				_breadcrumbs.push_front(cand)
				if _breadcrumbs.size() > TRAIL_MAX_PTS:
					_breadcrumbs.pop_back()
				_diag_auto_recoveries += 1
				return true

	for hist_src: Array[Vector3] in [_r39_safe_land_history, _safe_pos_history]:
		for cand_h: Vector3 in hist_src:
			var dist_h: float = ppos.distance_to(cand_h)
			if dist_h < 0.75 or dist_h > 3.50 or absf(cand_h.y - ppos.y) > 1.35:
				continue
			var back_vec: Vector3 = Vector3(cand_h.x - ppos.x, 0.0, cand_h.z - ppos.z)
			if back_vec.length_squared() < 0.001:
				continue
			var back_xz: Vector3 = back_vec.normalized()
			var use_cand: Vector3 = cand_h
			if dist_h > 1.85 or not _is_los_clear_solid(ppos, cand_h):
				var sx: float = ppos.x + back_xz.x * 0.85
				var sz: float = ppos.z + back_xz.z * 0.85
				var srq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(sx, ppos.y + 1.05, sz), Vector3(sx, ppos.y - 1.10, sz), LAYER_WALKABLE, excl)
				srq.collide_with_areas = false
				srq.collide_with_bodies = true
				var shit: Dictionary = space.intersect_ray(srq)
				if shit.is_empty() or (shit.get("normal", Vector3.UP) as Vector3).y < 0.65:
					continue
				var sy_f: float = (shit.get("position", Vector3(sx, ppos.y, sz)) as Vector3).y
				if sy_f <= R39_SAFE_LAND_MIN_Y or absf(sy_f - ppos.y) > 0.95:
					continue
				use_cand = Vector3(sx, sy_f + 0.01, sz)
			if not _is_los_clear_solid(ppos, use_cand):
				continue
			if _r41_render_frame_start_valid and _r41_render_frame_start_pos.distance_to(use_cand) < 3.45 and not _is_los_clear_solid(_r41_render_frame_start_pos, use_cand):
				continue
			if _r41_phys_step_start_valid and _r41_phys_step_start_pos.distance_to(use_cand) < 3.45 and not _is_los_clear_solid(_r41_phys_step_start_pos, use_cand):
				continue
			if not _is_capsule_clear_solid(player_body, use_cand) or not _is_capsule_clear(player_body, use_cand) or not _has_solid_floor_underfoot(use_cand):
				continue
			var tang: Vector3 = Vector3(-w_xz.z, 0.0, w_xz.x)
			if tang.dot(back_xz) < 0.0:
				tang = -tang
			var slide_v: Vector3 = back_xz.lerp(tang, 0.65)
			slide_v.y = 0.0
			player_body.velocity.y = minf(player_body.velocity.y, 0.0)
			player_body.global_position = use_cand
			player_body.reset_physics_interpolation()
			_r41_escape_slide_dir = slide_v.normalized() if slide_v.length_squared() > 0.001 else tang
			_r41_escape_slide_timer = 0.75
			_disp_ring.clear()
			_breadcrumbs.push_front(use_cand)
			if _breadcrumbs.size() > TRAIL_MAX_PTS:
				_breadcrumbs.pop_back()
			_diag_auto_recoveries += 1
			return true
	return false


func _is_los_clear_solid(from_foot: Vector3, to_foot: Vector3) -> bool:
	return not bool(_find_solid_pierce_hit(from_foot, to_foot).get("hit", false))

func _record_safe_pos_if_valid(force: bool = false) -> void:
	if player_body == null or not player_body.is_inside_tree():
		return
	var ppos: Vector3 = player_body.global_position
	if not force and not _safe_pos_history.is_empty() and ppos.distance_to(_safe_pos_history[0]) < R33_SAFE_HIST_STEP_M:
		return
	if not player_body.is_on_floor() and not _has_solid_floor_underfoot(ppos):
		return
	if not _is_capsule_clear_solid(player_body, ppos) or not _has_solid_floor_underfoot(ppos):
		return
	_safe_pos_history.push_front(ppos)
	if _safe_pos_history.size() > R33_SAFE_HIST_MAX:
		_safe_pos_history.pop_back()

func _probe_ground(wx: float, wz: float, ref_y: float) -> Dictionary:
	if player_body == null or not player_body.is_inside_tree():
		return {"hit": false, "y": ref_y}
	var world := player_body.get_world_3d()
	if world == null or world.direct_space_state == null:
		return {"hit": false, "y": ref_y}
	_q_ray.from = Vector3(wx, ref_y + 1.2, wz)
	_q_ray.to = Vector3(wx, ref_y - 2.6, wz)
	_q_ray.collision_mask = LAYER_WALKABLE | LAYER_SOLID
	_q_ray.collide_with_areas = false
	_q_ray.collide_with_bodies = true
	_q_ray.hit_from_inside = false
	_q_ray.exclude = []
	var hit := world.direct_space_state.intersect_ray(_q_ray)
	if hit.is_empty():
		return {"hit": false, "y": ref_y}
	return {"hit": true, "y": (hit["position"] as Vector3).y}


# --- Geometry & Interior Helpers ---

func _is_interior_space() -> bool:
	return _in_interior

func _get_active_pivot_y(pitch_deg: float) -> float:
	if _camera_mode == "overhead":
		return EXTERIOR_PIVOT_Y
	return lerpf(1.15, 1.38, clampf(pitch_deg / 38.0, 0.0, 1.0))

func _get_active_zoom_factor() -> float:
	var mdict: Dictionary = _mode_cfg.get(_normalize_mode_name(_camera_mode), {}) as Dictionary
	return clampf(float(mdict.get("zoom_factor", _r32_zoom_factor)), 0.70, 0.96)

func _get_n3d_pos(n: Node3D) -> Vector3:
	if n == null:
		return Vector3.ZERO
	return n.global_position if n.is_inside_tree() else n.position

func _set_n3d_pos(n: Node3D, p: Vector3) -> void:
	if n == null:
		return
	if n.is_inside_tree():
		n.global_position = p
	else:
		n.position = p

func _get_r39_effective_cam_dist_m() -> float:
	return PartyHelper.get_effective_cam_dist_m(self)

func _compute_ideal_cam_pos(anchor_pos: Vector3, dist_m: float) -> Vector3:
	return CamHelper.compute_ideal_cam_pos(self, anchor_pos, dist_m)

func _eval_cam_corridor(
	pt_xz: Vector2,
	cam_xz: Vector2,
	_player_xz: Vector2,
	view_dir: Vector2,
	cam_right: Vector2,
	seg_len: float
) -> Dictionary:
	return CamHelper.eval_cam_corridor(pt_xz, cam_xz, _player_xz, view_dir, cam_right, seg_len)

static func _lerp_angle_deg(from_deg: float, to_deg: float, weight: float) -> float:
	return rad_to_deg(lerp_angle(deg_to_rad(from_deg), deg_to_rad(to_deg), clampf(weight, 0.0, 1.0)))


# --- HUD Sync & State Getters / Setters ---

func _sync_hud_auto_3d_badge() -> void:
	if _ui_hud != null and is_instance_valid(_ui_hud) and _ui_hud.has_method("set_auto_3d_interior_badge"):
		_ui_hud.call("set_auto_3d_interior_badge", _auto_3d_interior)

func _sync_hud_camera_badge() -> void:
	if _ui_hud != null and is_instance_valid(_ui_hud) and _ui_hud.has_method("set_camera_mode_badge"):
		_ui_hud.call("set_camera_mode_badge", _camera_mode, get_camera_mode_label(_camera_mode))

func _sync_hud_vignette() -> void:
	var vig_t: float = _interior_blend if (_camera_mode == "overhead") else 0.0
	if _ui_hud != null and is_instance_valid(_ui_hud) and _ui_hud.has_method("set_indoor_focus_vignette"):
		_ui_hud.call("set_indoor_focus_vignette", vig_t)

func set_auto_3d_interior(enabled: bool) -> void:
	_auto_3d_interior = enabled
	_sync_hud_auto_3d_badge()

func is_auto_3d_interior() -> bool:
	return _auto_3d_interior

func toggle_auto_3d_interior() -> void:
	set_auto_3d_interior(not _auto_3d_interior)
	if _ui_hud != null and is_instance_valid(_ui_hud) and _ui_hud.has_method("show_toast"):
		var state_txt: String = "已开启" if _auto_3d_interior else "已关闭"
		_ui_hud.call("show_toast", "进门自动3D室内：%s" % state_txt, 2.0)

func toggle_camera_mode() -> String:
	return CamHelper.toggle_camera_mode(self)

func get_camera_mode() -> String:
	return _camera_mode

func get_camera_mode_label(mode_name: String = "") -> String:
	return CamHelper.get_camera_mode_label(self, mode_name)

func reset_camera_user_state() -> void:
	CamHelper.reset_camera_user_state(self)

func add_combat_trauma(amount: float) -> void:
	_combat_trauma = clampf(_combat_trauma + amount, 0.0, 1.0)

func set_combat_shake_strength(strength: float) -> void:
	_combat_shake_strength = clampf(strength, 0.0, 1.0)

func get_combat_trauma() -> float:
	return _combat_trauma

func is_combat_camera_active() -> bool:
	return _combat_camera_active

func get_pre_combat_camera_mode() -> String:
	return _pre_combat_camera_mode

func is_cinema_camera_active() -> bool:
	return _cinema_cam_active

func is_inside_isolated_hall() -> bool:
	return _in_isolated_hall

func is_riding_elevator() -> bool:
	return _riding_elevator

func set_combat_movement_override(active: bool, dodge_vel: Vector3 = Vector3.ZERO) -> void:
	_combat_movement_override = active
	_combat_dodge_vel = dodge_vel if active else Vector3.ZERO

func set_combat_suppress_jump(suppress: bool) -> void:
	_combat_suppress_jump = suppress

func set_combat_companion_override(active: bool) -> void:
	_combat_companion_override = active
	if not active:
		_companion_combat_targets.clear()
		if player_body != null and is_instance_valid(player_body):
			_seed_trail_behind(_get_n3d_pos(player_body), _last_facing_yaw_deg)
		for comp: Dictionary in companions:
			comp["settled"] = false
			comp["still_ticks"] = 0

func set_tavern_state(state: Dictionary) -> void:
	set_seamless_interior_state(state, {})

func get_tavern_state() -> Dictionary:
	return get_seamless_interior_state()

func get_seamless_interior_state() -> Dictionary:
	return {
		"in_tavern": _in_interior and _interior_building_id == "grand_tavern",
		"in_guild": _in_interior and _interior_building_id == "guild_hall",
		"in_seamless_interior": _in_interior,
		"building_id": _interior_building_id,
		"floor_idx": _interior_floor_idx,
		"room_title": _interior_room_title,
		"blend": _interior_blend,
		"effective_dist": _effective_dist,
		"effective_pitch_deg": _effective_pitch,
		"effective_fov_deg": _effective_fov,
	}

func get_free_pan_offset() -> Vector3:
	return _cam_pan_offset

func get_free_pan_bounds() -> Dictionary:
	return get_world_bounds()

func get_world_bounds() -> Dictionary:
	return {"min_x": _world_min_x, "max_x": _world_max_x, "min_z": _world_min_z, "max_z": _world_max_z}

func get_camera_forward_xz() -> Vector3:
	if player_cam == null:
		return Vector3(0.0, 0.0, -1.0)
	var b := player_cam.global_transform.basis
	var f := Vector3(-b.z.x, 0.0, -b.z.z)
	return f.normalized() if f.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)

func get_camera_pose() -> Dictionary:
	return CamHelper.get_camera_pose(self)

func get_combat_camera_metrics() -> Dictionary:
	return CamHelper.get_combat_camera_metrics(self)

func get_active_party_visual_ids() -> Dictionary:
	return {"leader": _active_leader_id, "companions": _active_companion_ids.duplicate()}

func get_companion_world_pos(comp_slot: int) -> Vector3:
	return PartyHelper.get_companion_world_pos(self, comp_slot)

func get_party_positions() -> Array[Vector3]:
	return PartyHelper.get_party_positions(self)

func get_party_diagnostics() -> Dictionary:
	return PartyHelper.get_party_diagnostics(self)

func get_antistuck_diagnostics() -> Dictionary:
	return {
		"watchdog_slides": _diag_watchdog_slides,
		"auto_recoveries": _diag_auto_recoveries,
		"manual_unstucks": _diag_manual_unstucks,
		"npc_yields": _diag_npc_yields,
		"companion_min_sep_m": _compute_live_companion_min_sep_m(),
		"auto_3d_interior": _auto_3d_interior,
		"indoor_align_active": _indoor_align_active,
		"safe_history_count": _safe_pos_history.size(),
		"npc_yield_suppressed": _npc_yield_suppressed,
		"world_bounds": get_world_bounds(),
		"ext_fall_limit_y": R32_EXT_FALL_LIMIT_Y,
		"r34_schema_version": str(_r34_contract.get("schema_version", R34_SCHEMA_VERSION)),
	}

func get_current_sprite_tilt_rad() -> float:
	return _cur_sprite_tilt_rad

func get_current_tilt_back_rad() -> float:
	return get_current_sprite_tilt_rad()

func register_external_tilt_actor(actor: Node) -> void:
	PartyHelper.register_external_tilt_actor(self, actor)

func unregister_external_tilt_actor(actor: Node) -> void:
	if actor != null:
		_external_tilt_actors.erase(actor)

func get_r38_camera_occlusion_metrics() -> Dictionary:
	return CamHelper.get_r38_camera_occlusion_metrics(self)

func get_r39_physics_diagnostics() -> Dictionary:
	return PartyHelper.get_r39_physics_diagnostics(self)

func get_r40_physics_diagnostics() -> Dictionary:
	var d: Dictionary = PartyHelper.get_r39_physics_diagnostics(self)
	d["r40_world_min_x"] = _world_min_x
	return d


# --- CamHelper Delegations ---

func _normalize_mode_name(mode_name: String) -> String:
	return CamHelper.normalize_mode_name(mode_name)

func _ensure_default_mode_cfg() -> void:
	CamHelper.ensure_default_mode_cfg(self)

func _clamp_r38_overhead_mode_cfg() -> void:
	CamHelper.clamp_r38_overhead_mode_cfg(self)

func _apply_r39_overhead_zoom_cfg() -> void:
	CamHelper.apply_r39_overhead_zoom_cfg(self)

func _reset_mode_user_states(space_filter: String = "") -> void:
	CamHelper.reset_mode_user_states(self, space_filter)

func _get_slot_key(mode_name: String = "", space_name: String = "") -> String:
	return CamHelper.get_slot_key(self, mode_name, space_name)

func _get_active_cam_slot(mode_name: String = "", force_space: String = "") -> Dictionary:
	return CamHelper.get_active_cam_slot(self, mode_name, force_space)

func _save_current_slot_user_state() -> void:
	CamHelper.save_current_slot_user_state(self)

func _load_slot_user_state_into_targets() -> void:
	CamHelper.load_slot_user_state_into_targets(self)

func _sync_camera_dof_and_tilt_shift() -> void:
	CamHelper.sync_camera_dof_and_tilt_shift(self)

func set_camera_mode(mode_name: String, instant: bool = false) -> void:
	CamHelper.set_camera_mode(self, mode_name, instant)

func set_seamless_building_state(
	bid: String, floor_idx: int, floor_label: String, is_inside: bool,
	bld_yaw_deg: float = NAN, room_center_world: Vector3 = Vector3.ZERO
) -> void:
	CamHelper.set_seamless_building_state(self, bid, floor_idx, floor_label, is_inside, bld_yaw_deg, room_center_world)

func set_inside_isolated_hall(hall_id: String, floor_label: String, is_inside: bool) -> void:
	CamHelper.set_inside_isolated_hall(self, hall_id, floor_label, is_inside)

func set_active_interior_state(state: Dictionary) -> void:
	CamHelper.set_active_interior_state(self, state)

func set_seamless_interior_state(primary_state: Dictionary, secondary_state: Dictionary = {}) -> void:
	CamHelper.set_seamless_interior_state(self, primary_state, secondary_state)

func enter_combat_camera(target_world_pos: Vector3, instant: bool = false) -> void:
	CamHelper.enter_combat_camera(self, target_world_pos, instant)

func update_combat_camera_target(target_world_pos: Vector3, dt: float) -> void:
	CamHelper.update_combat_camera_target(self, target_world_pos, dt)

func exit_combat_camera(instant: bool = false) -> void:
	CamHelper.exit_combat_camera(self, instant)

func enter_cinema_camera(actor_pos: Vector3, enemy_pos: Vector3, step_idx: int = 0) -> void:
	CamHelper.enter_cinema_camera(self, actor_pos, enemy_pos, step_idx)

func exit_cinema_camera() -> void:
	CamHelper.exit_cinema_camera(self)

func project_world_to_uv(pos: Vector3) -> Vector2:
	return CamHelper.project_world_to_uv(self, pos)

func set_free_pan_offset(offset: Vector3) -> void:
	CamHelper.set_free_pan_offset(self, offset)

func recenter_camera(instant: bool = false) -> void:
	CamHelper.recenter_camera(self, instant)

func set_camera_zoom_dist(dist_m: float, instant: bool = false) -> void:
	CamHelper.set_camera_zoom_dist(self, dist_m, instant)

func set_camera_pitch_deg(pitch_deg: float, instant: bool = false) -> void:
	CamHelper.set_camera_pitch_deg(self, pitch_deg, instant)

func _apply_mouse_pan(delta_px: Vector2) -> void:
	CamHelper.apply_mouse_pan(self, delta_px)

func _compute_overhead_safe_pitch_deg(focus: Vector3, yaw_deg: float, user_pitch_deg: float, dist: float) -> float:
	return CamHelper.compute_overhead_safe_pitch_deg(self, focus, yaw_deg, user_pitch_deg, dist)

func _probe_camera_spring_arm() -> void:
	CamHelper.probe_camera_spring_arm(self)

func _update_camera_transform(dt: float, force_raw: bool = false) -> void:
	CamHelper.update_camera_transform(self, dt, force_raw)

func register_fine_occluders_under(root: Node) -> int:
	return CamHelper.register_fine_occluders_under(self, root)

func _step_fine_foreground_occluders(dt: float, force_raw: bool = false) -> void:
	CamHelper.step_fine_foreground_occluders(self, dt, force_raw)

func _sync_r38_foliage_corridor_uniforms() -> void:
	CamHelper.sync_r38_foliage_corridor_uniforms(self)


# --- PartyHelper & R39 Shore Rescue Delegations ---

func _resolve_char_sheet_tex(char_key: String) -> Texture2D:
	return PartyHelper.resolve_char_sheet_tex(self, char_key)

func get_hero_target_height_m(char_key: String) -> float:
	return PartyHelper.get_hero_target_height_m(char_key)

func _get_hero_target_height_m(char_key: String) -> float:
	return PartyHelper.get_hero_target_height_m(char_key)

func _measure_char_sheet_span(tex: Texture2D, fallback_px_h: int = 81) -> Dictionary:
	return PartyHelper.measure_char_sheet_span(tex, fallback_px_h)

func _configure_party_sprite_actor(actor: BattleSpriteActor, char_key: String, enable_badge: bool) -> void:
	PartyHelper.configure_party_sprite_actor(self, actor, char_key, enable_badge)

func _make_sprite_actor(char_key: String, enable_badge: bool) -> BattleSpriteActor:
	return PartyHelper.make_sprite_actor(self, char_key, enable_badge)

func _swap_sprite_actor_identity(actor: BattleSpriteActor, char_key: String) -> void:
	PartyHelper.swap_sprite_actor_identity(self, actor, char_key)

func _apply_party_silhouette_configs() -> void:
	PartyHelper.apply_party_silhouette_configs(self)

func sync_active_party_visuals(leader_id: String, companion_ids: Array[String]) -> void:
	PartyHelper.sync_active_party_visuals(self, leader_id, companion_ids)

func get_calibrated_party_heights() -> Dictionary:
	return PartyHelper.get_calibrated_party_heights(self)

func get_party_actor_by_hero_id(hero_id: String) -> BattleSpriteActor:
	return PartyHelper.get_party_actor_by_hero_id(self, hero_id)

func _sync_actor_tilt_and_dist(actor: Node, tilt_rad: float, dist_m: float) -> void:
	PartyHelper.sync_actor_tilt_and_dist(actor, tilt_rad, dist_m)

func _apply_overhead_sprite_scale(pitch_deg: float, sprite_blend: float) -> void:
	PartyHelper.apply_overhead_sprite_scale(self, pitch_deg, sprite_blend)
	_cur_tilt_back_rad = _cur_sprite_tilt_rad

func _collect_party_rids() -> Array[RID]:
	return PartyHelper.collect_party_rids(self)

func _update_r39_actor_ground_shadow(body: CharacterBody3D, actor: Node) -> void:
	PartyHelper.update_actor_ground_shadow(self, body, actor)

func _sync_all_party_ground_shadows() -> void:
	PartyHelper.sync_all_party_ground_shadows(self)

func _seed_trail_behind(anchor: Vector3, facing_yaw_deg: float, clamp_box_xz: Rect2 = Rect2()) -> void:
	PartyHelper.seed_trail_behind(self, anchor, facing_yaw_deg, clamp_box_xz)

func _sample_trail_at_arc_dist(target_arc_m: float) -> Dictionary:
	return PartyHelper.sample_trail_at_arc_dist(self, target_arc_m)

func place_party_triangle_formation(anchor_pos: Vector3, facing_yaw_deg: float) -> void:
	PartyHelper.place_party_triangle_formation(self, anchor_pos, facing_yaw_deg)

func _find_companion_catchup_spot(cb: CharacterBody3D, ppos: Vector3, arc_dist: float) -> Vector3:
	return PartyHelper.find_companion_catchup_spot(self, cb, ppos, arc_dist)

func _find_companion_spread_slot(cb: CharacterBody3D, ci: int, ppos: Vector3, min_p_sep: float = 0.85) -> Dictionary:
	return PartyHelper.find_companion_spread_slot(self, cb, ci, ppos, min_p_sep)

func _reposition_companions_clear(anchor: Vector3, min_p_sep: float) -> void:
	PartyHelper.reposition_companions_clear(self, anchor, min_p_sep)

func _step_companions(dt: float) -> void:
	PartyHelper.step_companions(self, dt)

func _compute_live_companion_min_sep_m() -> float:
	return PartyHelper.compute_live_companion_min_sep_m(self)

func _recheck_formation_after_physics_sync() -> void:
	PartyHelper.recheck_formation_after_physics_sync(self)

func steer_companion_to(comp_slot: int, target_pos: Vector3, max_speed: float, face_pos: Vector3, dt: float) -> void:
	PartyHelper.steer_companion_to(self, comp_slot, target_pos, max_speed, face_pos, dt)

func swap_live_leader_with_companion_slot(comp_slot: int, new_leader_id: String, new_companion_ids: Array[String]) -> void:
	PartyHelper.swap_live_leader_with_companion_slot(self, comp_slot, new_leader_id, new_companion_ids)

func _probe_r39_floor_ray(
	wx: float, wz: float, from_y: float, to_y: float, mask: int, exclude_rids: Array[RID] = []
) -> Dictionary:
	return PartyHelper.probe_r39_floor_ray(self, wx, wz, from_y, to_y, mask, exclude_rids)

func _has_r39_walkable_floor_underfoot(foot_pos: Vector3) -> bool:
	return PartyHelper.has_r39_walkable_floor_underfoot(self, foot_pos)

func _is_r39_safe_land_spot(cand: Vector3) -> bool:
	return PartyHelper.is_r39_safe_land_spot(self, cand)

func _record_r39_safe_land_if_valid(force: bool = false) -> void:
	PartyHelper.record_r39_safe_land_if_valid(self, force)

func _probe_rings_for_safe_shore(from_pos: Vector3, rings: Array[float], scan_top_y: float) -> Dictionary:
	return PartyHelper.probe_rings_for_safe_shore(self, from_pos, rings, scan_top_y)

func _find_r39_rescue_shore_pos(from_pos: Vector3) -> Vector3:
	return PartyHelper.find_r39_rescue_shore_pos(self, from_pos)

func _trigger_r39_local_safe_rescue() -> void:
	PartyHelper.trigger_r39_local_safe_rescue(self)
