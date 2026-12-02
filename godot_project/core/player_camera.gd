extends RefCounted

## Camera, Combat Framing, Cinema Camera & Fine Foreground Occlusion Helpers for PlayerController.
## Pure static helpers operating on `host` (PlayerController) with zero circular preloads.

const LAYER_WALKABLE: int = 1
const LAYER_SOLID: int = 2
const LAYER_CAMERA_WALL: int = 128

const EXTERIOR_DEFAULT_DIST: float = 9.0
const EXTERIOR_DEFAULT_PITCH: float = -20.0
const EXTERIOR_DEFAULT_FOV: float = 48.0
const EXTERIOR_PIVOT_Y: float = 1.05
const INTERIOR_PIVOT_Y: float = 1.05

const R30_CAM_NEAR: float = 0.45
const R30_CAM_FAR: float = 1350.0
const R31_INT_CAM_NEAR: float = 0.28
const MODE_BLEND_SEC: float = 0.16

const R32_CAM_NEAR_EXT_OVERHEAD: float = 0.38
const R32_CAM_NEAR_CLOSE: float = 0.24
const R32_CAM_TERRAIN_CLEARANCE: float = 1.15
const R32_INTERIOR_BLEND_SEC: float = 0.28

const R33_ROOM_CENTER_BIAS: float = 0.45
const R33_ROOM_CENTER_MAX_M: float = 4.2

const COMBAT_CAM_FOV: float = 48.0
const COMBAT_CAM_PITCH_DEG: float = -15.0
const COMBAT_CAM_DIST: float = 7.6
const COMBAT_FREE3D_SHOULDER_YAW_DEG: float = 18.0
const COMBAT_TRAUMA_DECAY: float = 2.2
const COMBAT_SHAKE_MAX_OFFSET: Vector2 = Vector2(0.24, 0.16)
const COMBAT_SHAKE_MAX_ROLL_RAD: float = 0.024

const R36_COMBAT_OVERHEAD_PITCH_DEG: float = -26.8
const R36_COMBAT_OVERHEAD_DIST_MIN: float = 12.6
const R36_COMBAT_OVERHEAD_DIST_MAX: float = 14.8
const R36_COMBAT_OVERHEAD_DIST_DEFAULT: float = 13.8
const R36_COMBAT_FREE3D_PITCH_DEG: float = -14.2
const R36_COMBAT_FREE3D_DIST: float = 8.6
const R36_COMBAT_FOCUS_BIAS: float = 0.36
const R36_COMBAT_FOCUS_MAX_M: float = 4.2

const R42_BOSS_EXTRA_DIST_TALL: float = 1.4
const R42_BOSS_EXTRA_DIST_UNIQUE: float = 0.6
const R42_BOSS_PITCH_LIFT_TALL: float = 1.4
const R42_BOSS_PITCH_LIFT_UNIQUE: float = 0.6
const R42_BOSS_LOOK_Y_TALL: float = 0.60
const R42_BOSS_LOOK_Y_UNIQUE: float = 0.25

const R36_CINEMA_PITCH_DEG: float = -9.5
const R36_CINEMA_FOV: float = 40.0
const R36_CINEMA_DIST_MIN: float = 5.0
const R36_CINEMA_DIST_MAX: float = 5.8

const R38_OVERHEAD_EXT_PITCH_MIN: float = -56.0
const R38_OVERHEAD_INT_PITCH_MIN: float = -56.0
const R38_COMBAT_OVERHEAD_PITCH_MIN: float = -44.0
const R38_COMBAT_OVERHEAD_PITCH_MAX: float = -24.0

const R39_OVERHEAD_EXT_ZOOM_MIN: float = 6.8
const R39_OVERHEAD_INT_ZOOM_MIN: float = 6.5

const R38_FOLIAGE_FADE_SHADER_PATH: String = "res://shaders/round38_polish/r38_foliage_fade.gdshader"
const R38_FINE_OCC_TARGET_TR: float = 0.64
const R38_FINE_OCC_FADE_IN_SPEED: float = 3.6
const R38_FINE_OCC_FADE_OUT_SPEED: float = 2.8
const R38_FINE_OCC_SCAN_INTERVAL: float = 0.052

const R38_FINE_OCC_INCLUDE_KEYS: Array[String] = [
	"tree", "canopy", "crown", "foliage", "leaf", "leaves", "oak", "pine", "cypress",
	"trunk", "branch", "bush", "shrub", "hedge",
	"lamp", "lantern", "streetlamp", "lamppost", "lightpost", "post", "pole",
	"banner", "pennant", "flag", "bunting", "garland",
	"sign", "signboard", "awning", "pergola", "trellis", "umbrella",
]

const R38_FINE_OCC_EXEMPT_SOLID_KEYS: Array[String] = [
	"lantern", "lamp", "banner", "pennant", "flag", "sign", "awning", "canopy", "pergola",
]

const R38_FINE_OCC_EXCLUDE_KEYS: Array[String] = [
	"wall", "tower", "building", "house", "facade", "roof", "gable", "floor", "ceiling",
	"foundation", "terrain", "cliff", "bridge", "stair", "ramp", "plaza", "cobble", "road",
	"pier", "dock", "water", "ocean", "lake", "megabatch", "worldbatch", "cutaway",
	"interior", "spritequad", "silhouettequad", "contactshadow", "prebind", "cathedral",
	"windmill", "bazaar", "tavern", "guild", "bakery", "library", "inn", "keep", "citadel",
	"gatehouse", "buttress", "altar", "monolith", "statue",
]


static func normalize_mode_name(mode_name: String) -> String:
	var clean: String = mode_name.strip_edges().to_lower()
	if clean in ["free_3d", "free3d", "free", "3d"]:
		return "free_3d"
	return "overhead"


static func ensure_default_mode_cfg(host: Node) -> void:
	if not host._mode_cfg.is_empty():
		return
	host._mode_cfg = {
		"overhead": {
			"label_zh": "HD-2D 广域俯视角",
			"interior_label_zh": "HD-2D 舞台剖切",
			"zoom_factor": 0.88,
			"exterior": {
				"fov": 34.0, "dist": 24.0, "pitch": -45.0,
				"pitch_min": -72.0, "pitch_max": -16.0,
				"zoom_min": 10.0, "zoom_max": 58.0,
			},
			"interior": {
				"fov": 38.0, "dist": 17.6, "pitch": -40.0,
				"pitch_min": -64.0, "pitch_max": -20.0,
				"zoom_min": 8.5, "zoom_max": 28.0,
			},
		},
		"free_3d": {
			"label_zh": "自由 3D 实墙",
			"interior_label_zh": "自由 3D 实墙室内",
			"zoom_factor": 0.88,
			"exterior": {
				"fov": 48.0, "dist": 9.0, "pitch": -14.0,
				"pitch_min": -65.0, "pitch_max": 38.0,
				"zoom_min": 4.0, "zoom_max": 32.0,
			},
			"interior": {
				"fov": 48.0, "dist": 6.2, "pitch": -12.0,
				"pitch_min": -58.0, "pitch_max": 32.0,
				"zoom_min": 3.5, "zoom_max": 14.0,
			},
		},
	}
	clamp_r38_overhead_mode_cfg(host)
	apply_r39_overhead_zoom_cfg(host)
	reset_mode_user_states(host)


static func clamp_r38_overhead_mode_cfg(host: Node) -> void:
	if not host._mode_cfg.has("overhead"):
		return
	var oh: Dictionary = host._mode_cfg["overhead"] as Dictionary
	if oh.has("exterior") and oh["exterior"] is Dictionary:
		var ext: Dictionary = oh["exterior"] as Dictionary
		ext["pitch_min"] = maxf(float(ext.get("pitch_min", R38_OVERHEAD_EXT_PITCH_MIN)), R38_OVERHEAD_EXT_PITCH_MIN)
		ext["pitch"] = clampf(float(ext.get("pitch", -45.0)), float(ext["pitch_min"]), float(ext.get("pitch_max", -16.0)))
		oh["exterior"] = ext
	if oh.has("interior") and oh["interior"] is Dictionary:
		var intr: Dictionary = oh["interior"] as Dictionary
		intr["pitch_min"] = maxf(float(intr.get("pitch_min", R38_OVERHEAD_INT_PITCH_MIN)), R38_OVERHEAD_INT_PITCH_MIN)
		intr["pitch"] = clampf(float(intr.get("pitch", -40.0)), float(intr["pitch_min"]), float(intr.get("pitch_max", -20.0)))
		oh["interior"] = intr
	host._mode_cfg["overhead"] = oh


static func apply_r39_overhead_zoom_cfg(host: Node) -> void:
	var ov_v: Variant = host._mode_cfg.get("overhead", null)
	if not (ov_v is Dictionary):
		return
	var ov: Dictionary = ov_v as Dictionary
	for sp_key: String in ["exterior", "interior"]:
		var slot_v: Variant = ov.get(sp_key, null)
		if not (slot_v is Dictionary):
			continue
		var slot: Dictionary = slot_v as Dictionary
		var z_min: float = R39_OVERHEAD_INT_ZOOM_MIN if sp_key == "interior" else R39_OVERHEAD_EXT_ZOOM_MIN
		var z_max: float = maxf(z_min, float(slot.get("zoom_max", 45.0)))
		slot["zoom_min"] = z_min
		slot["zoom_max"] = z_max
		if slot.has("dist"):
			slot["dist"] = clampf(float(slot.get("dist", 24.0)), z_min, z_max)
		var uk: String = "overhead:%s" % sp_key
		var u_v: Variant = host._mode_user_state.get(uk, null)
		if u_v is Dictionary:
			var u: Dictionary = u_v as Dictionary
			if u.has("dist"):
				u["dist"] = clampf(float(u.get("dist", slot.get("dist", 24.0))), z_min, z_max)


static func reset_mode_user_states(host: Node, space_filter: String = "") -> void:
	for mode_k: String in ["overhead", "free_3d"]:
		var mdict: Dictionary = host._mode_cfg.get(mode_k, {}) as Dictionary
		for space_k: String in ["exterior", "interior"]:
			if not space_filter.is_empty() and space_k != space_filter:
				continue
			var sdict: Dictionary = mdict.get(space_k, {}) as Dictionary
			var skey: String = "%s|%s" % [mode_k, space_k]
			host._mode_user_state[skey] = {
				"pitch": float(sdict.get("pitch", -42.0)),
				"dist": float(sdict.get("dist", 19.5)),
			}


static func get_slot_key(host: Node, mode_name: String = "", space_name: String = "") -> String:
	var m: String = normalize_mode_name(host._camera_mode if mode_name.is_empty() else mode_name)
	var sp: String = ("interior" if host._is_interior_space() else "exterior") if space_name.is_empty() else space_name
	return "%s|%s" % [m, sp]


static func get_active_cam_slot(host: Node, mode_name: String = "", force_space: String = "") -> Dictionary:
	ensure_default_mode_cfg(host)
	var m: String = normalize_mode_name(host._camera_mode if mode_name.is_empty() else mode_name)
	var sp: String = ("interior" if host._is_interior_space() else "exterior") if force_space.is_empty() else force_space
	var mdict: Dictionary = host._mode_cfg.get(m, host._mode_cfg["overhead"]) as Dictionary
	return mdict.get(sp, mdict.get("exterior", {})) as Dictionary


static func save_current_slot_user_state(host: Node) -> void:
	var skey: String = get_slot_key(host)
	var slot: Dictionary = get_active_cam_slot(host)
	host._mode_user_state[skey] = {
		"pitch": clampf(host._cam_pitch_deg, float(slot.get("pitch_min", -56.0)), float(slot.get("pitch_max", 22.0))),
		"dist": clampf(host._cam_dist, float(slot.get("zoom_min", 3.5)), float(slot.get("zoom_max", 28.0))),
	}


static func load_slot_user_state_into_targets(host: Node) -> void:
	var skey: String = get_slot_key(host)
	var slot: Dictionary = get_active_cam_slot(host)
	var saved: Dictionary = host._mode_user_state.get(skey, {}) as Dictionary
	var p_min: float = float(slot.get("pitch_min", -56.0))
	var p_max: float = float(slot.get("pitch_max", 22.0))
	var z_min: float = float(slot.get("zoom_min", 3.5))
	var z_max: float = float(slot.get("zoom_max", 28.0))
	var raw_p: float = float(saved.get("pitch", slot.get("pitch", -42.0)))
	var raw_d: float = float(saved.get("dist", slot.get("dist", 19.5)))
	host._cam_pitch_deg = clampf(raw_p, p_min, p_max)
	host._cam_dist = clampf(raw_d, z_min, z_max)


static func ensure_cam_attrs(host: Node) -> CameraAttributesPractical:
	if host._cam_attrs == null:
		host._cam_attrs = CameraAttributesPractical.new()
		host._cam_attrs.exposure_multiplier = 1.0
		host._cam_attrs.auto_exposure_enabled = false
	return host._cam_attrs


static func sync_camera_dof_and_tilt_shift(host: Node) -> void:
	var ca: CameraAttributesPractical = ensure_cam_attrs(host)
	if host._camera_mode == "free_3d":
		ca.dof_blur_near_enabled = false
		ca.dof_blur_near_distance = 1.0
		if host._is_interior_space():
			ca.dof_blur_far_enabled = false
		else:
			ca.dof_blur_far_enabled = true
			ca.dof_blur_far_distance = 120.0
			ca.dof_blur_far_transition = 60.0
			ca.dof_blur_amount = 0.04
		if host._lighting_rig != null and host._lighting_rig.has_method("set_tilt_shift_enabled"):
			host._lighting_rig.call("set_tilt_shift_enabled", false)
	else:
		ca.dof_blur_near_enabled = false
		ca.dof_blur_near_distance = maxf(2.0, host._effective_dist - 7.5)
		ca.dof_blur_near_transition = 1.5
		ca.dof_blur_far_enabled = false
		if host._lighting_rig != null and host._lighting_rig.has_method("set_tilt_shift_enabled"):
			host._lighting_rig.call("set_tilt_shift_enabled", host._user_tilt_shift_pref)

	if host.player_cam != null and host.player_cam.attributes != ca:
		host.player_cam.attributes = ca
	if host._lighting_rig != null:
		var hcam_v: Variant = host._lighting_rig.get("hero_cam")
		if hcam_v is Camera3D and (hcam_v as Camera3D).attributes != ca:
			(hcam_v as Camera3D).attributes = ca


static func set_camera_mode_base(host: Node, mode_name: String, instant: bool = false) -> void:
	var target_mode: String = normalize_mode_name(mode_name)
	var prev_mode: String = host._camera_mode
	if not host._auto_3d_transitioning:
		if host._in_interior and prev_mode != target_mode:
			host._auto_3d_engaged = false
		if target_mode != "overhead":
			host._indoor_align_active = false

	var backup_key: String = get_slot_key(host, prev_mode)
	var has_backup: bool = host._auto_3d_transitioning and host._mode_user_state.has(backup_key)
	var backup_val: Dictionary = (host._mode_user_state.get(backup_key, {}) as Dictionary).duplicate(true) if has_backup else {}

	if prev_mode != target_mode:
		save_current_slot_user_state(host)

	host._camera_mode = target_mode
	load_slot_user_state_into_targets(host)

	var slot: Dictionary = get_active_cam_slot(host)
	var target_fov: float = float(slot.get("fov", 26.0))
	var target_sprite_b: float = 0.0 if host._camera_mode == "overhead" else 1.0

	host._instant_spring_snap = true
	probe_camera_spring_arm(host)
	host._instant_spring_snap = false

	if instant or not host._has_cam_smooth or host.player_cam == null:
		host._mode_blend_active = false
		host._mode_blend_t = 1.0
		host._cam_smooth_dist = host._cam_target_dist
		host._visual_fov = target_fov
		host._visual_pitch = host._cam_pitch_deg
		host._visual_dist = host._cam_target_dist
		host._sprite_comp_blend = target_sprite_b
		update_camera_transform(host, 1.0, true)
		if host.player_cam != null:
			host.player_cam.reset_physics_interpolation()
	else:
		host._blend_from_fov = host._visual_fov
		host._blend_from_pitch = host._visual_pitch
		host._blend_from_dist = host._visual_dist
		host._blend_from_sprite = host._sprite_comp_blend
		host._mode_blend_t = 0.0
		host._mode_blend_active = true

	var lbl: String = host.get_camera_mode_label(host._camera_mode)
	sync_camera_dof_and_tilt_shift(host)
	host._sync_hud_camera_badge()
	if prev_mode != host._camera_mode:
		host.camera_mode_changed.emit(host._camera_mode, lbl)

	if has_backup:
		host._mode_user_state[backup_key] = backup_val

	var hr_tune: Dictionary = _get_combat_headroom_tuning(host)
	var extra_dist_now: float = float(hr_tune.get("extra_dist", 0.0))
	if host._camera_mode == "overhead":
		host._cam_target_dist = host._cam_dist + extra_dist_now
		host._indoor_align_active = host._indoor_align_active and host._is_interior_space()
	else:
		host._room_center_offset = Vector3.ZERO
	host._sync_hud_vignette()


static func set_camera_mode(host: Node, mode_name: String, instant: bool = false) -> void:
	set_camera_mode_base(host, mode_name, instant)
	if host._combat_camera_active:
		apply_combat_framing_for_current_mode(host, host._combat_target_world_pos, instant)


static func set_seamless_building_state(
	host: Node,
	bid: String,
	floor_idx: int,
	floor_label: String,
	is_inside: bool,
	bld_yaw_deg: float = NAN,
	room_center_world: Vector3 = Vector3.ZERO
) -> void:
	if host._r33_building_state_guard:
		return
	host._r33_building_state_guard = true

	var was_inside: bool = host._in_interior
	if was_inside != is_inside:
		save_current_slot_user_state(host)

	host._in_isolated_hall = false
	host._isolated_hall_id = ""
	host._isolated_floor_label = ""
	host._in_interior = is_inside

	if is_inside:
		host._interior_building_id = bid
		host._interior_floor_idx = floor_idx
		host._interior_room_title = floor_label
		if room_center_world != Vector3.ZERO:
			host._room_center_world = room_center_world
			host._has_room_center = true
		else:
			host._has_room_center = false
	else:
		host._interior_building_id = ""
		host._interior_floor_idx = -1
		host._interior_room_title = floor_label
		host._room_center_world = Vector3.ZERO
		host._has_room_center = false
		if host._indoor_align_active:
			host._indoor_align_active = false
			host._cam_yaw_target = host._cam_yaw_deg

	if not was_inside and is_inside:
		if host._auto_3d_interior and host._camera_mode == "overhead":
			host._auto_3d_prev_mode = "overhead"
			host._auto_3d_engaged = true
			host._auto_3d_transitioning = true
			set_camera_mode(host, "free_3d", false)
			host._auto_3d_transitioning = false
		else:
			load_slot_user_state_into_targets(host)
			if host._camera_mode == "overhead":
				host._cam_target_dist = host._cam_dist
				if host._r33_auto_align_yaw and not is_nan(bld_yaw_deg):
					var delta: float = wrapf(bld_yaw_deg - host._cam_yaw_deg, -180.0, 180.0)
					host._cam_yaw_target = host._cam_yaw_deg + delta
					host._indoor_align_active = true
			else:
				probe_camera_spring_arm(host)
			sync_camera_dof_and_tilt_shift(host)
			host._sync_hud_camera_badge()
			host.camera_mode_changed.emit(host._camera_mode, host.get_camera_mode_label(host._camera_mode))
	elif was_inside and not is_inside:
		host._indoor_align_active = false
		if host._auto_3d_engaged:
			var restore_mode: String = host._auto_3d_prev_mode if not host._auto_3d_prev_mode.is_empty() else "overhead"
			host._auto_3d_engaged = false
			host._auto_3d_transitioning = true
			set_camera_mode(host, restore_mode, false)
			host._auto_3d_transitioning = false
		else:
			load_slot_user_state_into_targets(host)
			if host._camera_mode == "overhead":
				host._cam_target_dist = host._cam_dist
			else:
				probe_camera_spring_arm(host)
			sync_camera_dof_and_tilt_shift(host)
			host._sync_hud_camera_badge()
			host.camera_mode_changed.emit(host._camera_mode, host.get_camera_mode_label(host._camera_mode))

	host._r33_building_state_guard = false


static func set_inside_isolated_hall(host: Node, hall_id: String, floor_label: String, is_inside: bool) -> void:
	set_seamless_building_state(host, hall_id, 0 if is_inside else -1, floor_label, is_inside)


static func set_active_interior_state(host: Node, state: Dictionary) -> void:
	if state.is_empty():
		set_seamless_building_state(host, "", -1, "", false)
		return
	var in_int: bool = bool(state.get("in_seamless_interior", state.get("in_tavern", state.get("in_guild", false))))
	var bid: String = str(state.get("building_id", ""))
	var fidx: int = int(state.get("floor_idx", 0 if in_int else -1))
	var rtitle: String = str(state.get("room_title", ""))
	var byaw: float = float(state.get("bld_yaw_deg", state.get("yaw_deg", NAN)))
	var rc_v: Variant = state.get("room_center_world", Vector3.ZERO)
	var rc: Vector3 = rc_v as Vector3 if (rc_v is Vector3) else Vector3.ZERO
	set_seamless_building_state(host, bid, fidx, rtitle, in_int, byaw, rc)


static func set_seamless_interior_state(host: Node, primary_state: Dictionary, secondary_state: Dictionary = {}) -> void:
	if bool(primary_state.get("in_seamless_interior", primary_state.get("in_tavern", false))):
		set_active_interior_state(host, primary_state)
	elif bool(secondary_state.get("in_seamless_interior", secondary_state.get("in_guild_hall", secondary_state.get("in_guild", false)))):
		set_active_interior_state(host, secondary_state)
	else:
		var fallback_title: String = str(primary_state.get("room_title", secondary_state.get("room_title", "")))
		set_seamless_building_state(host, "", -1, fallback_title, false)


static func compute_combat_ideal_yaw(host: Node, target_world_pos: Vector3, prefer_nearest_shoulder: bool) -> float:
	if host.player_body == null:
		return host._cam_yaw_deg
	var origin: Vector3 = host._get_n3d_pos(host.player_body)
	var delta_xz: Vector2 = Vector2(target_world_pos.x - origin.x, target_world_pos.z - origin.z)
	if delta_xz.length_squared() < 0.04:
		return host._cam_yaw_deg
	var base_yaw: float = rad_to_deg(atan2(-delta_xz.x, -delta_xz.y))
	if not prefer_nearest_shoulder:
		return host._cam_yaw_deg + wrapf((base_yaw + COMBAT_FREE3D_SHOULDER_YAW_DEG) - host._cam_yaw_deg, -180.0, 180.0)
	var cand_pos: float = host._cam_yaw_deg + wrapf((base_yaw + COMBAT_FREE3D_SHOULDER_YAW_DEG) - host._cam_yaw_deg, -180.0, 180.0)
	var cand_neg: float = host._cam_yaw_deg + wrapf((base_yaw - COMBAT_FREE3D_SHOULDER_YAW_DEG) - host._cam_yaw_deg, -180.0, 180.0)
	return cand_pos if absf(cand_pos - host._cam_yaw_deg) <= absf(cand_neg - host._cam_yaw_deg) else cand_neg


static func apply_combat_framing_for_current_mode(host: Node, target_world_pos: Vector3, instant: bool) -> void:
	if host._camera_mode == "free_3d":
		host._cam_pitch_deg = R36_COMBAT_FREE3D_PITCH_DEG
		host._cam_dist = R36_COMBAT_FREE3D_DIST
		host._cam_target_dist = R36_COMBAT_FREE3D_DIST
		var ideal_yaw: float = compute_combat_ideal_yaw(host, target_world_pos, false)
		host._cam_yaw_target = ideal_yaw
		if instant or host.player_body == null or host.player_cam == null:
			host._cam_yaw_deg = ideal_yaw
			host._cam_yaw_vel = 0.0
			host._cam_smooth_dist = R36_COMBAT_FREE3D_DIST
			host._visual_fov = COMBAT_CAM_FOV
			host._visual_pitch = R36_COMBAT_FREE3D_PITCH_DEG
			host._visual_dist = R36_COMBAT_FREE3D_DIST
			host._effective_fov = COMBAT_CAM_FOV
			host._effective_pitch = R36_COMBAT_FREE3D_PITCH_DEG
			host._effective_dist = R36_COMBAT_FREE3D_DIST
			host._sprite_comp_blend = 1.0
			host._mode_blend_active = false
		else:
			host._instant_spring_snap = false
			probe_camera_spring_arm(host)
	else:
		var use_d: float = clampf(host._cam_dist, R36_COMBAT_OVERHEAD_DIST_MIN, R36_COMBAT_OVERHEAD_DIST_MAX)
		if host._cam_dist > R36_COMBAT_OVERHEAD_DIST_MAX + 0.4 or host._pre_combat_dist > 14.5:
			use_d = R36_COMBAT_OVERHEAD_DIST_DEFAULT
		host._cam_dist = use_d
		host._cam_target_dist = use_d
		host._cam_pitch_deg = R36_COMBAT_OVERHEAD_PITCH_DEG
		if instant or host.player_body == null or host.player_cam == null:
			var slot: Dictionary = get_active_cam_slot(host, "overhead")
			var oh_fov: float = float(slot.get("fov", 34.0))
			host._cam_smooth_dist = use_d
			host._visual_fov = oh_fov
			host._visual_pitch = R36_COMBAT_OVERHEAD_PITCH_DEG
			host._visual_dist = use_d
			host._effective_fov = oh_fov
			host._effective_pitch = R36_COMBAT_OVERHEAD_PITCH_DEG
			host._effective_dist = use_d
			host._sprite_comp_blend = 0.0
			host._mode_blend_active = false

	if (instant or host.player_body == null or host.player_cam == null) and host.player_body != null and host.player_cam != null and host.player_body.is_inside_tree() and host.player_cam.is_inside_tree():
		update_camera_transform(host, 1.0, true)
		host.player_cam.reset_physics_interpolation()


static func enter_combat_camera(host: Node, target_world_pos: Vector3, instant: bool = false) -> void:
	if not host._combat_camera_active:
		host._pre_combat_camera_mode = host._camera_mode
		host._pre_combat_yaw_deg = host._cam_yaw_deg
		host._pre_combat_pitch_deg = host._cam_pitch_deg
		host._pre_combat_dist = host._cam_dist
		host._pre_combat_pan_offset = host._cam_pan_offset
		host._pre_combat_pan_y = host._pan_y_offset
		host._pre_combat_slot_backup.clear()
		for m_name: String in ["overhead", "free_3d"]:
			var sk: String = get_slot_key(host, m_name)
			if host._mode_user_state.has(sk):
				host._pre_combat_slot_backup[sk] = (host._mode_user_state[sk] as Dictionary).duplicate(true)

	host._combat_camera_active = true
	host._combat_suppress_jump = true
	host._combat_target_world_pos = target_world_pos
	host._has_combat_target_pos = true
	host._combat_manual_orbit_cooldown = 0.0
	host._cam_pan_offset = Vector3.ZERO
	host._pan_y_offset = 0.0
	host._pan_recentering = false
	host._indoor_align_active = false

	if host.force_3d_on_combat and host._camera_mode != "free_3d":
		set_camera_mode_base(host, "free_3d", instant)

	apply_combat_framing_for_current_mode(host, target_world_pos, instant)


static func update_combat_camera_target(host: Node, target_world_pos: Vector3, dt: float) -> void:
	host._combat_target_world_pos = target_world_pos
	host._has_combat_target_pos = true
	if not host._combat_camera_active:
		return

	var c_dt: float = clampf(dt, 0.0, 0.05)
	if host._combat_manual_orbit_cooldown > 0.0:
		host._combat_manual_orbit_cooldown = maxf(0.0, host._combat_manual_orbit_cooldown - c_dt)
		return

	if host._rmb_dragging or host._mouse_captured:
		host._combat_manual_orbit_cooldown = 1.4
		return

	if host.player_body == null or host._camera_mode != "free_3d":
		return

	var ideal_yaw: float = compute_combat_ideal_yaw(host, target_world_pos, false)
	var diff: float = wrapf(ideal_yaw - host._cam_yaw_target, -180.0, 180.0)
	if absf(diff) > 3.5:
		var max_step: float = 34.0 * c_dt
		var step_deg: float = clampf(diff * 2.2 * c_dt, -max_step, max_step)
		host._cam_yaw_target += step_deg


static func exit_combat_camera(host: Node, instant: bool = false) -> void:
	if host._cinema_cam_active:
		host._cinema_cam_active = false
		host._cinema_blend = 0.0
	host._r36_focus_offset = Vector3.ZERO

	if not host._combat_camera_active:
		return

	var active_mode_now: String = host._camera_mode
	var restore_mode: String = host._pre_combat_camera_mode if not host._pre_combat_camera_mode.is_empty() else "overhead"
	host._combat_camera_active = false
	host._combat_suppress_jump = false
	host._combat_movement_override = false
	host._combat_dodge_vel = Vector3.ZERO
	host._has_combat_target_pos = false

	for sk_v: Variant in host._pre_combat_slot_backup.keys():
		var sk: String = str(sk_v)
		host._mode_user_state[sk] = (host._pre_combat_slot_backup[sk] as Dictionary).duplicate(true)
	host._pre_combat_slot_backup.clear()

	if host.force_3d_on_combat and active_mode_now != restore_mode:
		set_camera_mode_base(host, restore_mode, instant)
	else:
		load_slot_user_state_into_targets(host)

	if host._camera_mode == host._pre_combat_camera_mode:
		host._cam_pitch_deg = host._pre_combat_pitch_deg
		host._cam_dist = host._pre_combat_dist
		host._cam_target_dist = host._pre_combat_dist

	host._cam_pan_offset = host._pre_combat_pan_offset
	host._pan_y_offset = host._pre_combat_pan_y
	host._pan_recentering = false
	if host._camera_mode == "free_3d":
		probe_camera_spring_arm(host)
	else:
		host._cam_target_dist = host._cam_dist

	if instant:
		host._combat_focus_offset = Vector3.ZERO
		host._visual_pitch = host._cam_pitch_deg
		host._visual_dist = host._cam_target_dist
		host._cam_smooth_dist = host._cam_target_dist
		if host.player_body != null and host.player_cam != null and host.player_body.is_inside_tree() and host.player_cam.is_inside_tree():
			update_camera_transform(host, 1.0, true)
			host.player_cam.reset_physics_interpolation()


static func enter_cinema_camera(host: Node, actor_pos: Vector3, enemy_pos: Vector3, step_idx: int = 0) -> void:
	if not host._cinema_cam_active:
		host._cinema_pre_mode = host._camera_mode
		host._cinema_pre_yaw = host._cam_yaw_deg
		host._cinema_pre_yaw_target = host._cam_yaw_target
		host._cinema_pre_pitch = host._cam_pitch_deg
		host._cinema_pre_dist = host._cam_dist
		if host._camera_pivot != null:
			host._cinema_cur_look = host._get_n3d_pos(host._camera_pivot)
		else:
			host._cinema_cur_look = actor_pos.lerp(enemy_pos, 0.5) + Vector3(0.0, 1.0, 0.0)
		host._cinema_cur_yaw = host._cam_yaw_deg
		host._cinema_cur_dist = host._effective_dist if host._effective_dist > 1.0 else R36_COMBAT_OVERHEAD_DIST_DEFAULT
		host._cinema_cur_pitch = host._effective_pitch
		host._cinema_cur_fov = host._effective_fov if host._effective_fov > 10.0 else 34.0

	host._cinema_cam_active = true
	host._cinema_step_idx = step_idx
	host._cinema_target_look = actor_pos.lerp(enemy_pos, 0.50) + Vector3(0.0, 0.94, 0.0)
	host._cinema_target_dist = clampf(5.55 - 0.18 * float(step_idx % 3), R36_CINEMA_DIST_MIN, R36_CINEMA_DIST_MAX)

	var delta_xz: Vector2 = Vector2(enemy_pos.x - actor_pos.x, enemy_pos.z - actor_pos.z)
	if delta_xz.length_squared() < 0.04:
		delta_xz = Vector2(0.0, -1.0)
	else:
		delta_xz = delta_xz.normalized()
	var axis_yaw: float = rad_to_deg(atan2(-delta_xz.x, -delta_xz.y))
	var yaw_offsets: Array[float] = [44.0, -42.0, 50.0]
	var off_deg: float = yaw_offsets[posmod(step_idx, yaw_offsets.size())]
	var cand_yaw: float = _choose_clear_cinema_yaw(host, host._cinema_target_look, axis_yaw, off_deg, host._cinema_target_dist)
	host._cinema_target_yaw = host._cinema_cur_yaw + wrapf(cand_yaw - host._cinema_cur_yaw, -180.0, 180.0)


static func exit_cinema_camera(host: Node) -> void:
	if not host._cinema_cam_active:
		return
	host._cinema_cam_active = false
	if host._combat_camera_active:
		host._cam_yaw_target = host._cinema_pre_yaw_target
		host._cam_pitch_deg = host._cinema_pre_pitch
		host._cam_dist = host._cinema_pre_dist
		host._cam_target_dist = host._cinema_pre_dist


static func _choose_clear_cinema_yaw(host: Node, look_pt: Vector3, axis_yaw: float, off_deg: float, dist: float) -> float:
	var cand_a: float = axis_yaw + off_deg
	var cand_b: float = axis_yaw - off_deg
	if host.player_body == null or not host.player_body.is_inside_tree():
		return cand_a
	var w3d: World3D = host.player_body.get_world_3d()
	var space: PhysicsDirectSpaceState3D = w3d.direct_space_state if w3d != null else null
	if space == null:
		return cand_a

	var clear_a: float = _probe_cinema_ray_clear(space, look_pt, cand_a, dist)
	var clear_b: float = _probe_cinema_ray_clear(space, look_pt, cand_b, dist)
	return cand_a if clear_a >= clear_b - 0.15 else cand_b


static func _probe_cinema_ray_clear(space: PhysicsDirectSpaceState3D, look_pt: Vector3, yaw_deg: float, dist: float) -> float:
	var yr: float = deg_to_rad(yaw_deg)
	var pr: float = deg_to_rad(R36_CINEMA_PITCH_DEG)
	var back_dir: Vector3 = Vector3(sin(yr) * cos(pr), -sin(pr), cos(yr) * cos(pr)).normalized()
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(look_pt, look_pt + back_dir * dist, 2)
	q.collide_with_areas = false
	q.collide_with_bodies = true
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return dist
	var hp: Vector3 = hit.get("position", look_pt + back_dir * dist) as Vector3
	return look_pt.distance_to(hp)


static func project_world_to_uv(host: Node, pos: Vector3) -> Vector2:
	var cam: Camera3D = host.player_cam
	if cam == null or not is_instance_valid(cam):
		var vp0: Viewport = host.get_viewport()
		cam = vp0.get_camera_3d() if vp0 != null else null
	if cam == null or not is_instance_valid(cam):
		return Vector2(0.5, 0.52)
	if cam.is_position_behind(pos):
		return Vector2(0.5, 0.52)
	var vp: Viewport = cam.get_viewport()
	var vp_sz: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(1920.0, 1080.0)
	if vp_sz.x < 1.0 or vp_sz.y < 1.0:
		vp_sz = Vector2(1920.0, 1080.0)
	var scr: Vector2 = cam.unproject_position(pos)
	return Vector2(clampf(scr.x / vp_sz.x, 0.08, 0.92), clampf(scr.y / vp_sz.y, 0.08, 0.92))


static func set_free_pan_offset(host: Node, offset: Vector3) -> void:
	host._cam_pan_offset = Vector3(
		clampf(offset.x, host._world_min_x, host._world_max_x),
		0.0,
		clampf(offset.z, host._world_min_z, host._world_max_z)
	)
	host._pan_recentering = false


static func recenter_camera(host: Node, instant: bool = false) -> void:
	if instant:
		host._cam_pan_offset = Vector3.ZERO
		host._pan_y_offset = 0.0
		host._pan_recentering = false
		if host.player_body != null and host.player_cam != null:
			update_camera_transform(host, 0.0, true)
	else:
		host._pan_recentering = true


static func set_camera_zoom_dist(host: Node, dist_m: float, instant: bool = false) -> void:
	var slot: Dictionary = get_active_cam_slot(host)
	var z_min: float = float(slot.get("zoom_min", 3.5))
	var z_max: float = float(slot.get("zoom_max", 58.0))
	host._cam_dist = clampf(dist_m, z_min, z_max)
	save_current_slot_user_state(host)

	var hr_tune: Dictionary = _get_combat_headroom_tuning(host)
	var extra_dist_now: float = float(hr_tune.get("extra_dist", 0.0))
	if host._camera_mode == "overhead":
		host._cam_target_dist = host._cam_dist + extra_dist_now
	else:
		host._instant_spring_snap = instant
		probe_camera_spring_arm(host)
		host._instant_spring_snap = false

	if instant:
		host._mode_blend_active = false
		host._mode_blend_t = 1.0
		host._cam_smooth_dist = host._cam_target_dist
		host._visual_dist = host._cam_target_dist
		update_camera_transform(host, 0.0, true)


static func set_camera_pitch_deg(host: Node, pitch_deg: float, instant: bool = false) -> void:
	var slot: Dictionary = get_active_cam_slot(host)
	var p_min: float = float(slot.get("pitch_min", -72.0))
	var p_max: float = float(slot.get("pitch_max", 38.0))
	host._cam_pitch_deg = clampf(pitch_deg, p_min, p_max)
	save_current_slot_user_state(host)

	if instant:
		host._mode_blend_active = false
		host._mode_blend_t = 1.0
		host._visual_pitch = host._cam_pitch_deg
		host._instant_spring_snap = true
		probe_camera_spring_arm(host)
		host._instant_spring_snap = false
		host._cam_smooth_dist = host._cam_target_dist
		host._visual_dist = host._cam_target_dist
		update_camera_transform(host, 0.0, true)


static func apply_mouse_pan(host: Node, delta_px: Vector2) -> void:
	if delta_px.length_squared() < 0.0001:
		return
	var yaw_r: float = deg_to_rad(host._cam_yaw_deg)
	var cam_fwd: Vector3 = Vector3(-sin(yaw_r), 0.0, -cos(yaw_r))
	var cam_right: Vector3 = Vector3(cos(yaw_r), 0.0, -sin(yaw_r))
	var vp: Viewport = host.get_viewport()
	var vp_h: float = maxf(360.0, vp.get_visible_rect().size.y if vp != null else 1080.0)
	var fov_now: float = host._effective_fov if host._effective_fov > 1.0 else 34.0
	var dist_now: float = maxf(2.0, host._effective_dist)
	var pitch_abs: float = absf(host._effective_pitch)
	var pan_scale: float = (2.0 * tan(deg_to_rad(fov_now * 0.5)) * dist_now) / vp_h
	var pitch_comp: float = 1.0 / maxf(0.45, sin(deg_to_rad(pitch_abs)))
	var pan_world: Vector3 = (
		-cam_right * (delta_px.x * pan_scale)
		+ cam_fwd * (delta_px.y * pan_scale * pitch_comp)
	)
	host._cam_pan_offset = Vector3(
		clampf(host._cam_pan_offset.x + pan_world.x, host._world_min_x, host._world_max_x),
		0.0,
		clampf(host._cam_pan_offset.z + pan_world.z, host._world_min_z, host._world_max_z)
	)


static func sample_terrain_y_under_cam(
	space: PhysicsDirectSpaceState3D,
	cam_pos: Vector3,
	ref_y: float,
	excl: Array[RID]
) -> float:
	if space == null:
		return -999.0
	var from_p: Vector3 = Vector3(cam_pos.x, maxf(cam_pos.y + 28.0, ref_y + 42.0), cam_pos.z)
	var to_p: Vector3 = Vector3(cam_pos.x, minf(ref_y - 36.0, -16.0), cam_pos.z)
	var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from_p, to_p, LAYER_WALKABLE, excl)
	rq.collide_with_areas = false
	rq.collide_with_bodies = true
	rq.hit_from_inside = false
	var hit: Dictionary = space.intersect_ray(rq)
	if not hit.is_empty():
		return (hit["position"] as Vector3).y
	return -999.0


static func is_cam_lens_overlapping(
	host: Node,
	space: PhysicsDirectSpaceState3D,
	cam_pos: Vector3,
	excl: Array[RID]
) -> bool:
	if space == null:
		return false
	host._lens_probe_sphere.radius = 0.25
	host._lens_probe_sq.shape = host._lens_probe_sphere
	host._lens_probe_sq.transform = Transform3D(Basis.IDENTITY, cam_pos)
	host._lens_probe_sq.collision_mask = LAYER_WALKABLE | LAYER_SOLID
	host._lens_probe_sq.collide_with_areas = false
	host._lens_probe_sq.collide_with_bodies = true
	host._lens_probe_sq.exclude = excl
	return not space.intersect_shape(host._lens_probe_sq, 1).is_empty()


static func compute_overhead_safe_pitch_deg(
	host: Node,
	focus: Vector3,
	yaw_deg: float,
	user_pitch_deg: float,
	dist: float
) -> float:
	var safe_p: float = user_pitch_deg
	if host._camera_mode == "overhead" and not host._is_interior_space() and host.player_body != null and host.player_body.is_inside_tree():
		var world: World3D = host.player_body.get_world_3d()
		var space: PhysicsDirectSpaceState3D = world.direct_space_state if world != null else null
		if space != null:
			var slot: Dictionary = get_active_cam_slot(host)
			var p_min: float = float(slot.get("pitch_min", -72.0))
			var p_max: float = float(slot.get("pitch_max", -16.0))
			var excl: Array[RID] = [host.player_body.get_rid()]
			for comp: Dictionary in host.companions:
				var cb: CharacterBody3D = comp.get("body", null) as CharacterBody3D
				if cb != null:
					excl.append(cb.get_rid())
			for er: RID in host._camera_exclude_rids:
				excl.append(er)

			var yaw_r: float = deg_to_rad(yaw_deg)
			var test_pitch: float = user_pitch_deg
			for step_i: int in range(14):
				var pitch_r: float = deg_to_rad(test_pitch)
				var back_dir: Vector3 = Vector3(sin(yaw_r) * cos(pitch_r), -sin(pitch_r), cos(yaw_r) * cos(pitch_r)).normalized()
				var cam_pos: Vector3 = focus + back_dir * dist
				var ty: float = sample_terrain_y_under_cam(space, cam_pos, focus.y, excl)
				var terrain_ok: bool = (ty < -500.0) or (cam_pos.y >= ty + R32_CAM_TERRAIN_CLEARANCE)
				var lens_ok: bool = not is_cam_lens_overlapping(host, space, cam_pos, excl)
				if terrain_ok and lens_ok:
					safe_p = test_pitch
					break
				var step_deg: float = 2.5 if step_i < 4 else 5.2
				test_pitch -= step_deg
				if test_pitch <= p_min:
					safe_p = p_min
					break
				safe_p = clampf(test_pitch, p_min, p_max)

	if host._combat_camera_active and host._camera_mode == "overhead" and not host._cinema_cam_active:
		return clampf(safe_p, R38_COMBAT_OVERHEAD_PITCH_MIN, R38_COMBAT_OVERHEAD_PITCH_MAX)
	var floor_min: float = R38_OVERHEAD_INT_PITCH_MIN if host._is_interior_space() else R38_OVERHEAD_EXT_PITCH_MIN
	return maxf(safe_p, floor_min)


static func _get_combat_headroom_tuning(host: Node) -> Dictionary:
	if not bool(host.get("_combat_camera_active")) or bool(host.get("_cinema_cam_active")):
		return {"extra_dist": 0.0, "pitch_lift": 0.0, "look_y_boost": 0.0}
	var vis_h: float = 1.85
	var is_unique: bool = false
	var sp_id: String = ""
	var hud_v: Variant = host.get("_ui_hud")
	if hud_v is Object and is_instance_valid(hud_v):
		var snap_v: Variant = (hud_v as Object).get("_last_combat_snap")
		if snap_v is Dictionary and bool((snap_v as Dictionary).get("in_combat", false)):
			var tgt_v: Variant = (snap_v as Dictionary).get("target", null)
			if tgt_v is Dictionary:
				var tgt: Dictionary = tgt_v as Dictionary
				vis_h = float(tgt.get("visual_height", 1.85))
				is_unique = bool(tgt.get("is_unique", false))
				sp_id = str(tgt.get("species_id", ""))
	if vis_h >= 2.6 or sp_id == "mon_siphon_golem":
		return {
			"extra_dist": R42_BOSS_EXTRA_DIST_TALL,
			"pitch_lift": R42_BOSS_PITCH_LIFT_TALL,
			"look_y_boost": R42_BOSS_LOOK_Y_TALL,
		}
	if is_unique:
		return {
			"extra_dist": R42_BOSS_EXTRA_DIST_UNIQUE,
			"pitch_lift": R42_BOSS_PITCH_LIFT_UNIQUE,
			"look_y_boost": R42_BOSS_LOOK_Y_UNIQUE,
		}
	return {"extra_dist": 0.0, "pitch_lift": 0.0, "look_y_boost": 0.0}


static func probe_camera_spring_arm(host: Node) -> void:
	if host.player_body == null:
		return

	var hr_probe: Dictionary = _get_combat_headroom_tuning(host)
	var extra_d_probe: float = float(hr_probe.get("extra_dist", 0.0))
	var hr_tune: Dictionary = _get_combat_headroom_tuning(host)
	var extra_dist_now: float = float(hr_tune.get("extra_dist", 0.0))
	if host._camera_mode == "overhead":
		host._cam_target_dist = host._cam_dist + extra_dist_now + extra_d_probe
		return

	var ppos: Vector3 = host.player_body.global_position
	var pivot_y: float = host._cam_smooth_y if host._has_cam_smooth else (ppos.y + host._get_active_pivot_y(host._cam_pitch_deg))
	var target_pt: Vector3 = Vector3(ppos.x + host._cam_pan_offset.x, pivot_y + host._pan_y_offset, ppos.z + host._cam_pan_offset.z)
	var yaw_r: float = deg_to_rad(host._cam_yaw_deg)
	var pitch_r: float = deg_to_rad(host._cam_pitch_deg)
	var back_dir: Vector3 = Vector3(sin(yaw_r) * cos(pitch_r), -sin(pitch_r), cos(yaw_r) * cos(pitch_r)).normalized()
	var desired: float = host._cam_dist + extra_d_probe
	var min_pull_dist: float = 1.45 if host._is_interior_space() else 2.20

	if host.player_body.is_inside_tree():
		var world: World3D = host.player_body.get_world_3d()
		if world != null and world.direct_space_state != null:
			var space: PhysicsDirectSpaceState3D = world.direct_space_state
			var excl: Array[RID] = [host.player_body.get_rid()]
			for comp: Dictionary in host.companions:
				var cb: CharacterBody3D = comp.get("body", null) as CharacterBody3D
				if cb != null:
					excl.append(cb.get_rid())
			for er: RID in host._camera_exclude_rids:
				excl.append(er)

			host._q_cam_sphere.radius = 0.22
			host._q_cam_shape.shape = host._q_cam_sphere
			host._q_cam_shape.transform = Transform3D(Basis.IDENTITY, target_pt)
			host._q_cam_shape.motion = back_dir * host._cam_dist
			host._q_cam_shape.collision_mask = LAYER_CAMERA_WALL | LAYER_SOLID
			host._q_cam_shape.collide_with_areas = false
			host._q_cam_shape.collide_with_bodies = true
			host._q_cam_shape.exclude = excl
			var m_res: PackedFloat32Array = space.cast_motion(host._q_cam_shape)
			if m_res.size() >= 2 and float(m_res[0]) < 0.999 and float(m_res[0]) > 0.08:
				var hit_d: float = float(m_res[0]) * host._cam_dist
				desired = clampf(hit_d - 0.28, min_pull_dist, desired)

			var end_pt: Vector3 = target_pt + back_dir * desired
			var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				target_pt, end_pt, LAYER_CAMERA_WALL | LAYER_SOLID, excl
			)
			rq.collide_with_areas = false
			rq.collide_with_bodies = true
			rq.hit_from_inside = false
			var ray_hit: Dictionary = space.intersect_ray(rq)
			if not ray_hit.is_empty():
				var hit_pos: Vector3 = ray_hit.get("position", end_pt) as Vector3
				var d_enter: float = target_pt.distance_to(hit_pos)
				if d_enter > 0.75 and d_enter < desired - 0.30:
					var hit_col: Object = ray_hit.get("collider", null)
					var is_cam_wall: bool = (hit_col is CollisionObject3D) and (((hit_col as CollisionObject3D).collision_layer & LAYER_CAMERA_WALL) != 0)
					var is_thick: bool = is_cam_wall or host._is_interior_space()
					if not is_thick:
						for probe_off: float in [0.16, 0.38, 0.75]:
							var pd: float = minf(desired - 0.04, d_enter + probe_off)
							var pq: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
							pq.position = target_pt + back_dir * pd
							pq.collision_mask = LAYER_SOLID
							pq.collide_with_areas = false
							pq.collide_with_bodies = true
							pq.exclude = excl
							if not space.intersect_point(pq, 1).is_empty():
								is_thick = true
								break
					if is_thick:
						desired = clampf(d_enter - 0.32, min_pull_dist, desired)

			if back_dir.y < -0.02:
				var floor_end: Vector3 = target_pt + back_dir * desired
				var frq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
					target_pt, floor_end, LAYER_WALKABLE, excl
				)
				frq.collide_with_areas = false
				frq.collide_with_bodies = true
				frq.hit_from_inside = false
				var floor_hit: Dictionary = space.intersect_ray(frq)
				if not floor_hit.is_empty():
					var f_pos: Vector3 = floor_hit.get("position", floor_end) as Vector3
					var d_floor: float = target_pt.distance_to(f_pos)
					if d_floor > 0.60 and d_floor < desired:
						desired = clampf(d_floor - 0.36, min_pull_dist, desired)

	if host._instant_spring_snap or not host._has_cam_smooth:
		host._cam_target_dist = desired
	else:
		var dt_phys: float = clampf(host.get_physics_process_delta_time(), 0.004, 0.033)
		var max_step: float = clampf((14.0 if desired < host._cam_target_dist else 5.0) * dt_phys, 0.04, 0.38)
		host._cam_target_dist = move_toward(host._cam_target_dist, desired, max_step)


static func update_camera_transform(host: Node, dt: float, force_raw: bool = false) -> void:
	if host._camera_mode == "overhead":
		if host._combat_camera_active and not host._cinema_cam_active:
			host._cam_pitch_deg = clampf(host._cam_pitch_deg, R38_COMBAT_OVERHEAD_PITCH_MIN, R38_COMBAT_OVERHEAD_PITCH_MAX)
		else:
			var floor_min: float = R38_OVERHEAD_INT_PITCH_MIN if host._is_interior_space() else R38_OVERHEAD_EXT_PITCH_MIN
			if host._cam_pitch_deg < floor_min:
				host._cam_pitch_deg = floor_min

	var saved_target_pos: Vector3 = host._combat_target_world_pos
	var clamped_combat_target: bool = false
	if host._combat_camera_active and host._has_combat_target_pos and not host._cinema_cam_active and host.player_body != null and is_instance_valid(host.player_body):
		var b_pos: Vector3 = host._get_n3d_pos(host.player_body)
		var to_e: Vector3 = host._combat_target_world_pos - b_pos
		var d_xz: float = Vector2(to_e.x, to_e.z).length()
		if d_xz > 15.0:
			var dir_xz: Vector2 = Vector2(to_e.x, to_e.z) / d_xz
			host._combat_target_world_pos = Vector3(b_pos.x + dir_xz.x * 7.5, b_pos.y + clampf(to_e.y, -1.5, 2.0), b_pos.z + dir_xz.y * 7.5)
			clamped_combat_target = true

	_update_camera_transform_base_and_cinema(host, dt, force_raw)

	if clamped_combat_target:
		host._combat_target_world_pos = saved_target_pos

	step_fine_foreground_occluders(host, dt, force_raw)
	sync_r38_foliage_corridor_uniforms(host)


static func _update_camera_transform_base_and_cinema(host: Node, dt: float, force_raw: bool) -> void:
	if host.player_body == null or host.player_cam == null or host._camera_pivot == null:
		return

	# Base R33 transform computation
	var in_int_now: bool = host._is_interior_space()
	var target_b: float = 1.0 if in_int_now else 0.0
	if force_raw and dt >= 0.99:
		host._interior_blend_raw = target_b
	else:
		host._interior_blend_raw = move_toward(host._interior_blend_raw, target_b, clampf(dt, 0.0, 0.1) / R32_INTERIOR_BLEND_SEC)
	var tb: float = clampf(host._interior_blend_raw, 0.0, 1.0)
	host._interior_blend = tb * tb * (3.0 - 2.0 * tb)

	var hr_tune: Dictionary = _get_combat_headroom_tuning(host)
	var extra_dist_now: float = float(hr_tune.get("extra_dist", 0.0))
	var pitch_lift_now: float = float(hr_tune.get("pitch_lift", 0.0))
	var look_y_boost_now: float = float(hr_tune.get("look_y_boost", 0.0))
	if host._camera_mode == "overhead":
		host._cam_target_dist = host._cam_dist + extra_dist_now

	var slot: Dictionary = get_active_cam_slot(host)
	var target_fov: float = float(slot.get("fov", 34.0))
	var target_sprite_b: float = 0.0 if host._camera_mode == "overhead" else 1.0

	var c_dt: float = clampf(dt, 0.0, 0.05)
	if host._pan_recentering and not force_raw:
		if host._cam_pan_offset.length_squared() < 0.00001:
			host._cam_pan_offset = Vector3.ZERO
			host._pan_y_offset = 0.0
			host._pan_recentering = false
		else:
			var pan_k: float = 1.0 - exp(-14.0 * c_dt)
			host._cam_pan_offset = host._cam_pan_offset.lerp(Vector3.ZERO, pan_k)
			host._pan_y_offset = lerpf(host._pan_y_offset, 0.0, pan_k)
			if host._cam_pan_offset.length() < 0.002:
				host._cam_pan_offset = Vector3.ZERO
				host._pan_y_offset = 0.0
				host._pan_recentering = false

	var body_origin: Vector3 = host._get_n3d_pos(host.player_body) if (force_raw or not host.player_body.is_inside_tree()) else host.player_body.get_global_transform_interpolated().origin
	var pivot_off: float = host._get_active_pivot_y(host._cam_pitch_deg)
	var raw_y: float = body_origin.y + pivot_off
	if force_raw or not host._has_cam_smooth or absf(raw_y - host._cam_smooth_y) > 4.0:
		host._cam_smooth_y = raw_y
		host._has_cam_smooth = true
	else:
		var y_rate: float = 24.0 if host._riding_elevator else 18.0
		host._cam_smooth_y = lerpf(host._cam_smooth_y, raw_y, 1.0 - exp(-y_rate * c_dt))

	if not host._pan_recentering and host._cam_pan_offset.length_squared() > 0.04 and not in_int_now and host.player_body.is_inside_tree():
		var w3d: World3D = host.player_body.get_world_3d()
		var sp: PhysicsDirectSpaceState3D = w3d.direct_space_state if w3d != null else null
		if sp != null:
			var gx: float = body_origin.x + host._cam_pan_offset.x
			var gz: float = body_origin.z + host._cam_pan_offset.z
			var pan_ground_y: float = sample_terrain_y_under_cam(sp, Vector3(gx, host._cam_smooth_y, gz), body_origin.y, [host.player_body.get_rid()])
			if pan_ground_y > -500.0 and pan_ground_y <= body_origin.y + 8.0:
				var desired_py: float = clampf(pan_ground_y - body_origin.y, -24.0, 10.0)
				host._pan_y_offset = desired_py if force_raw else lerpf(host._pan_y_offset, desired_py, 1.0 - exp(-10.0 * c_dt))
	elif host._cam_pan_offset.length_squared() <= 0.04:
		host._pan_y_offset = 0.0 if force_raw else lerpf(host._pan_y_offset, 0.0, 1.0 - exp(-12.0 * c_dt))

	var desired_rc_off: Vector3 = Vector3.ZERO
	if in_int_now and host._camera_mode == "overhead" and host._has_room_center and host._r33_room_center_bias > 0.0:
		var rc_delta: Vector3 = Vector3(host._room_center_world.x - body_origin.x, 0.0, host._room_center_world.z - body_origin.z) * host._r33_room_center_bias
		var rc_len: float = Vector2(rc_delta.x, rc_delta.z).length()
		if rc_len > R33_ROOM_CENTER_MAX_M:
			rc_delta *= (R33_ROOM_CENTER_MAX_M / rc_len)
		desired_rc_off = rc_delta * host._interior_blend
	if force_raw:
		host._room_center_offset = desired_rc_off
	else:
		host._room_center_offset = host._room_center_offset.lerp(desired_rc_off, 1.0 - exp(-9.0 * c_dt))
		if desired_rc_off == Vector3.ZERO and host._room_center_offset.length_squared() < 0.000004:
			host._room_center_offset = Vector3.ZERO

	var target_pt: Vector3 = Vector3(
		body_origin.x + host._cam_pan_offset.x + host._room_center_offset.x,
		host._cam_smooth_y + host._pan_y_offset,
		body_origin.z + host._cam_pan_offset.z + host._room_center_offset.z
	)

	var desired_pitch_goal: float = host._cam_pitch_deg
	if host._combat_camera_active and not host._cinema_cam_active:
		if host._camera_mode == "overhead":
			desired_pitch_goal = clampf(host._cam_pitch_deg + pitch_lift_now, R38_COMBAT_OVERHEAD_PITCH_MIN, R38_COMBAT_OVERHEAD_PITCH_MAX)
		else:
			desired_pitch_goal = clampf(host._cam_pitch_deg + pitch_lift_now, -45.0, 28.0)
	var safe_pitch_goal: float = desired_pitch_goal
	if host._camera_mode == "overhead":
		var check_dist: float = (host._cam_dist + extra_dist_now) if force_raw else host._cam_smooth_dist
		safe_pitch_goal = compute_overhead_safe_pitch_deg(host, target_pt, host._cam_yaw_deg, desired_pitch_goal, check_dist)

	if force_raw:
		host._cam_smooth_dist = host._cam_target_dist
		host._mode_blend_active = false
		host._mode_blend_t = 1.0
		host._visual_fov = target_fov
		host._visual_pitch = safe_pitch_goal
		host._visual_dist = host._cam_target_dist
		host._sprite_comp_blend = target_sprite_b
	else:
		var d_rate: float = 12.0 if host._cam_target_dist < host._cam_smooth_dist else 8.0
		host._cam_smooth_dist = lerpf(host._cam_smooth_dist, host._cam_target_dist, 1.0 - exp(-d_rate * c_dt))
		if host._mode_blend_active:
			host._mode_blend_t = minf(1.0, host._mode_blend_t + c_dt / MODE_BLEND_SEC)
			var ms: float = host._mode_blend_t * host._mode_blend_t * (3.0 - 2.0 * host._mode_blend_t)
			host._visual_fov = lerpf(host._blend_from_fov, target_fov, ms)
			host._visual_pitch = lerpf(host._blend_from_pitch, safe_pitch_goal, ms)
			host._visual_dist = lerpf(host._blend_from_dist, host._cam_smooth_dist, ms)
			host._sprite_comp_blend = lerpf(host._blend_from_sprite, target_sprite_b, ms)
			if host._mode_blend_t >= 1.0:
				host._mode_blend_active = false
		else:
			host._visual_fov = target_fov
			var p_rate: float = 16.0 if safe_pitch_goal < host._cam_pitch_deg else 24.0
			host._visual_pitch = lerpf(host._visual_pitch, safe_pitch_goal, 1.0 - exp(-p_rate * c_dt))
			host._visual_dist = host._cam_smooth_dist
			host._sprite_comp_blend = target_sprite_b

	host._effective_fov = host._visual_fov
	host._effective_pitch = host._visual_pitch
	host._effective_dist = host._visual_dist

	host._set_n3d_pos(host._camera_pivot, target_pt)

	var base_yaw_r: float = deg_to_rad(host._cam_yaw_deg)
	var base_pitch_r: float = deg_to_rad(host._effective_pitch)
	var base_back_dir: Vector3 = Vector3(sin(base_yaw_r) * cos(base_pitch_r), -sin(base_pitch_r), cos(base_yaw_r) * cos(base_pitch_r)).normalized()
	var base_cam_pos: Vector3 = target_pt + base_back_dir * host._effective_dist

	host.player_cam.near = R32_CAM_NEAR_CLOSE if (in_int_now or host._camera_mode == "free_3d") else R32_CAM_NEAR_EXT_OVERHEAD
	host.player_cam.far = R30_CAM_FAR
	host.player_cam.fov = host._effective_fov
	host._set_n3d_pos(host.player_cam, base_cam_pos)
	if host.player_cam.is_inside_tree():
		host.player_cam.look_at(target_pt, Vector3.UP)
	else:
		var look_d0: Vector3 = target_pt - base_cam_pos
		if look_d0.length_squared() > 0.0001:
			host.player_cam.basis = Basis.looking_at(look_d0.normalized(), Vector3.UP)

	# R36 0.36 weighted combat focus + Cinema Camera + unscaled trauma shake
	var real_dt: float = clampf(dt / maxf(Engine.time_scale, 0.05), 0.0, 0.1)
	if host._combat_trauma > 0.0:
		host._combat_trauma = maxf(host._combat_trauma - COMBAT_TRAUMA_DECAY * real_dt, 0.0)
		host._combat_trauma_clock += real_dt * 30.0

	var desired_focus: Vector3 = Vector3.ZERO
	if host._combat_camera_active and host._has_combat_target_pos:
		var delta_f: Vector3 = (host._combat_target_world_pos - body_origin) * R36_COMBAT_FOCUS_BIAS
		var h_len: float = Vector2(delta_f.x, delta_f.z).length()
		if h_len > R36_COMBAT_FOCUS_MAX_M:
			var scale_k: float = R36_COMBAT_FOCUS_MAX_M / h_len
			delta_f.x *= scale_k
			delta_f.z *= scale_k
		delta_f.y = clampf(delta_f.y + look_y_boost_now, -0.9, 1.85)
		if host._camera_mode == "free_3d":
			var yaw_r_sh: float = deg_to_rad(host._cam_yaw_deg)
			var cam_right_sh: Vector3 = Vector3(cos(yaw_r_sh), 0.0, -sin(yaw_r_sh)).normalized()
			delta_f += cam_right_sh * (0.65 * clampf(host._sprite_comp_blend, 0.0, 1.0))
		desired_focus = delta_f

	if force_raw:
		host._r36_focus_offset = desired_focus
	else:
		host._r36_focus_offset = host._r36_focus_offset.lerp(desired_focus, 1.0 - exp(-9.5 * real_dt))
		if desired_focus == Vector3.ZERO and host._r36_focus_offset.length_squared() < 0.00001:
			host._r36_focus_offset = Vector3.ZERO

	var target_cb: float = 1.0 if host._cinema_cam_active else 0.0
	if force_raw:
		host._cinema_blend = target_cb
	else:
		host._cinema_blend = move_toward(host._cinema_blend, target_cb, real_dt * 5.2)
	var cb_smooth: float = host._cinema_blend * host._cinema_blend * (3.0 - 2.0 * host._cinema_blend)

	if host._cinema_cam_active:
		var ck: float = 1.0 if force_raw else (1.0 - exp(-15.0 * real_dt))
		host._cinema_cur_look = host._cinema_cur_look.lerp(host._cinema_target_look, ck)
		host._cinema_cur_yaw = lerpf(host._cinema_cur_yaw, host._cinema_target_yaw, ck)
		host._cinema_cur_dist = lerpf(host._cinema_cur_dist, host._cinema_target_dist, ck)
		host._cinema_cur_pitch = lerpf(host._cinema_cur_pitch, R36_CINEMA_PITCH_DEG, ck)
		host._cinema_cur_fov = lerpf(host._cinema_cur_fov, R36_CINEMA_FOV, ck)

	if host._combat_camera_active and host._camera_mode == "free_3d" and not host._mode_blend_active:
		host._effective_fov = COMBAT_CAM_FOV

	var final_cam_pos: Vector3 = base_cam_pos
	var final_look_pt: Vector3 = target_pt

	if host._r36_focus_offset == Vector3.ZERO and host._combat_trauma <= 0.0 and cb_smooth <= 0.0005:
		host.player_cam.fov = host._effective_fov
		host._apply_overhead_sprite_scale(host._effective_pitch, host._sprite_comp_blend)
	else:
		var base_pivot: Vector3 = host._get_n3d_pos(host._camera_pivot) + host._r36_focus_offset
		var final_pivot: Vector3 = base_pivot.lerp(host._cinema_cur_look, cb_smooth)
		var final_yaw: float = lerpf(host._cam_yaw_deg, host._cinema_cur_yaw, cb_smooth)
		var final_pitch: float = lerpf(host._effective_pitch, host._cinema_cur_pitch, cb_smooth)
		var final_dist: float = lerpf(host._effective_dist, host._cinema_cur_dist, cb_smooth)
		var final_fov: float = lerpf(host._effective_fov, host._cinema_cur_fov, cb_smooth)

		host._effective_pitch = final_pitch
		host._effective_dist = final_dist
		host._effective_fov = final_fov
		host._set_n3d_pos(host._camera_pivot, final_pivot)

		var yaw_r: float = deg_to_rad(final_yaw)
		var pitch_r: float = deg_to_rad(final_pitch)
		var back_dir: Vector3 = Vector3(sin(yaw_r) * cos(pitch_r), -sin(pitch_r), cos(yaw_r) * cos(pitch_r)).normalized()
		var cam_pos: Vector3 = final_pivot + back_dir * final_dist
		var look_pt: Vector3 = final_pivot

		var roll_rad: float = 0.0
		if host._combat_trauma > 0.0:
			var shake: float = host._combat_trauma * host._combat_trauma * host._combat_shake_strength
			var cam_right: Vector3 = Vector3(cos(yaw_r), 0.0, -sin(yaw_r)).normalized()
			var cam_up: Vector3 = back_dir.cross(cam_right).normalized()
			var off_x: float = COMBAT_SHAKE_MAX_OFFSET.x * shake * sin(host._combat_trauma_clock * 1.7)
			var off_y: float = COMBAT_SHAKE_MAX_OFFSET.y * shake * sin(host._combat_trauma_clock * 2.3)
			var shake_vec: Vector3 = cam_right * off_x + cam_up * off_y
			cam_pos += shake_vec
			look_pt += shake_vec * 0.65
			roll_rad = COMBAT_SHAKE_MAX_ROLL_RAD * shake * sin(host._combat_trauma_clock * 1.1)

		host.player_cam.fov = final_fov
		host.player_cam.near = R32_CAM_NEAR_CLOSE if (host._cinema_cam_active or in_int_now or host._camera_mode == "free_3d") else R32_CAM_NEAR_EXT_OVERHEAD
		host._set_n3d_pos(host.player_cam, cam_pos)
		if host.player_cam.is_inside_tree():
			host.player_cam.look_at(look_pt, Vector3.UP)
		else:
			var look_dir: Vector3 = look_pt - cam_pos
			if look_dir.length_squared() > 0.0001:
				host.player_cam.basis = Basis.looking_at(look_dir.normalized(), Vector3.UP)
		if absf(roll_rad) > 0.0001:
			host.player_cam.rotate_object_local(Vector3.FORWARD, roll_rad)

		final_cam_pos = cam_pos
		final_look_pt = look_pt
		host._apply_overhead_sprite_scale(final_pitch, maxf(host._sprite_comp_blend, cb_smooth))

	if host._cam_attrs != null and host._camera_mode == "overhead":
		host._cam_attrs.dof_blur_near_distance = maxf(2.0, host._effective_dist - 7.5)

	if host._lighting_rig != null:
		if host._lighting_rig.has_method("sync_sky_camera_dir"):
			host._lighting_rig.call("sync_sky_camera_dir", final_cam_pos, final_look_pt)
		if host._lighting_rig.has_method("set_indoor_blend"):
			host._lighting_rig.call("set_indoor_blend", host._interior_blend)

	host._sync_hud_vignette()


static func is_qualifying_fine_occluder(mi: MeshInstance3D) -> bool:
	if mi == null or not is_instance_valid(mi) or mi.mesh == null:
		return false
	if bool(mi.get_meta("r38_solid_occluder", false)):
		return false
	if bool(mi.get_meta("r38_fine_occluder", false)):
		return true

	var own_l: String = mi.name.to_lower()
	var par: Node = mi.get_parent()
	var par_l: String = par.name.to_lower() if par != null else ""

	if own_l in ["spritequad", "silhouettequad", "contactshadowdisc"]:
		return false
	if "megabatch" in own_l or "worldbatch" in own_l or "cutaway" in own_l:
		return false

	var matched_include: bool = false
	for inc_k: String in R38_FINE_OCC_INCLUDE_KEYS:
		if inc_k in own_l or inc_k in par_l:
			matched_include = true
			break
	if not matched_include:
		return false

	var own_exempt: bool = false
	for ex_k: String in R38_FINE_OCC_EXEMPT_SOLID_KEYS:
		if ex_k in own_l:
			own_exempt = true
			break
	if not own_exempt:
		for exc_k: String in R38_FINE_OCC_EXCLUDE_KEYS:
			if exc_k in own_l:
				return false

	var local_aabb: AABB = mi.mesh.get_aabb()
	var xform: Transform3D = mi.global_transform if mi.is_inside_tree() else mi.transform
	var world_aabb: AABB = xform * local_aabb
	var sz: Vector3 = world_aabb.size
	var max_horiz: float = maxf(sz.x, sz.z)
	var max_dim: float = maxf(max_horiz, sz.y)
	if max_dim < 0.25 or max_horiz > 12.0 or sz.y > 14.0:
		return false
	return true


static func register_fine_occluders_under(host: Node, root: Node) -> int:
	if root == null or not is_instance_valid(root):
		return 0
	var added: int = 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		if cur == null or not is_instance_valid(cur):
			continue
		if cur.name == "ActorsRoot" or cur is BattleSpriteActor:
			continue
		for ch: Node in cur.get_children():
			stack.append(ch)
		if not (cur is MeshInstance3D):
			continue
		var mi: MeshInstance3D = cur as MeshInstance3D
		var iid: int = mi.get_instance_id()
		if host._fine_occluder_ids.has(iid):
			continue
		if not is_qualifying_fine_occluder(mi):
			continue
		var in_tree: bool = mi.is_inside_tree()
		var xform: Transform3D = mi.global_transform if in_tree else mi.transform
		var world_aabb: AABB = xform * mi.mesh.get_aabb()
		var center: Vector3 = world_aabb.get_center()
		var radius: float = world_aabb.size.length() * 0.5
		host._fine_occluder_ids[iid] = true
		host._fine_occluders.append({
			"node": mi,
			"aabb": world_aabb,
			"center": center,
			"radius": radius,
			"aabb_ready": in_tree,
			"hit": false,
			"cur_tr": mi.transparency,
			"orig_tr": mi.transparency,
			"orig_mat_ov": mi.material_override,
			"fade_mat": null,
			"using_fade_mat": false,
		})
		added += 1
	upgrade_foliage_multimeshes_under(host, root)
	return added


static func upgrade_foliage_multimeshes_under(host: Node, root: Node) -> int:
	if root == null or not is_instance_valid(root):
		return 0
	if host._r38_foliage_fade_shader == null and ResourceLoader.exists(R38_FOLIAGE_FADE_SHADER_PATH):
		host._r38_foliage_fade_shader = ResourceLoader.load(R38_FOLIAGE_FADE_SHADER_PATH) as Shader
	if host._r38_foliage_fade_shader == null:
		return 0
	var upgraded: int = 0
	var seen_rids: Dictionary = {}
	for existing_m: ShaderMaterial in host._r38_foliage_fade_mats:
		if existing_m != null:
			seen_rids[existing_m.get_rid().get_id()] = true
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		if cur == null or not is_instance_valid(cur):
			continue
		if cur.name == "ActorsRoot":
			continue
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is MultiMeshInstance3D:
			var mmi: MultiMeshInstance3D = cur as MultiMeshInstance3D
			var mm: MultiMesh = mmi.multimesh
			if mm == null or mm.mesh == null:
				continue
			var m_ov: Material = mmi.material_override
			if m_ov is ShaderMaterial:
				var shm_ov: ShaderMaterial = m_ov as ShaderMaterial
				if shm_ov.shader != null and ("r29_foliage_3d" in shm_ov.shader.resource_path or "r28_foliage_3d" in shm_ov.shader.resource_path or "r38_foliage_fade" in shm_ov.shader.resource_path):
					shm_ov.shader = host._r38_foliage_fade_shader
					var rid0: int = shm_ov.get_rid().get_id()
					if not seen_rids.has(rid0):
						seen_rids[rid0] = true
						host._r38_foliage_fade_mats.append(shm_ov)
						upgraded += 1
			for si: int in range(mm.mesh.get_surface_count()):
				var sm: Material = mm.mesh.surface_get_material(si)
				if sm is ShaderMaterial:
					var shm: ShaderMaterial = sm as ShaderMaterial
					if shm.shader != null and ("r29_foliage_3d" in shm.shader.resource_path or "r28_foliage_3d" in shm.shader.resource_path or "r38_foliage_fade" in shm.shader.resource_path):
						shm.shader = host._r38_foliage_fade_shader
						var rid1: int = shm.get_rid().get_id()
						if not seen_rids.has(rid1):
							seen_rids[rid1] = true
							host._r38_foliage_fade_mats.append(shm)
							upgraded += 1
		elif cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh == null:
				continue
			for si2: int in range(mi.mesh.get_surface_count()):
				var sm2: Material = mi.get_surface_override_material(si2)
				if sm2 == null:
					sm2 = mi.mesh.surface_get_material(si2)
				if sm2 is ShaderMaterial:
					var shm2: ShaderMaterial = sm2 as ShaderMaterial
					if shm2.shader != null and ("r29_foliage_3d" in shm2.shader.resource_path or "r28_foliage_3d" in shm2.shader.resource_path):
						shm2.shader = host._r38_foliage_fade_shader
						var rid2: int = shm2.get_rid().get_id()
						if not seen_rids.has(rid2):
							seen_rids[rid2] = true
							host._r38_foliage_fade_mats.append(shm2)
							upgraded += 1
	return upgraded


static func sync_r38_foliage_corridor_uniforms(host: Node) -> void:
	if host._r38_foliage_fade_mats.is_empty():
		return
	var active: bool = (
		host._camera_mode == "overhead"
		and not host._is_interior_space()
		and not host._cinema_cam_active
		and host.player_body != null
		and is_instance_valid(host.player_body)
		and host.player_cam != null
		and is_instance_valid(host.player_cam)
	)
	var cam_p: Vector3 = host._get_n3d_pos(host.player_cam) if active else Vector3.ZERO
	var foc_p: Vector3 = (host._get_n3d_pos(host.player_body) + Vector3(0.0, 1.05, 0.0)) if active else Vector3.ZERO
	for fm: ShaderMaterial in host._r38_foliage_fade_mats:
		if fm == null:
			continue
		fm.set_shader_parameter(&"occ_fade_active", active)
		if active:
			fm.set_shader_parameter(&"occ_cam_pos", cam_p)
			fm.set_shader_parameter(&"occ_focus_pos", foc_p)
			fm.set_shader_parameter(&"occ_radius_m", 2.75)


static func ensure_fine_fade_material(entry: Dictionary, mi: MeshInstance3D) -> StandardMaterial3D:
	var cached: Variant = entry.get("fade_mat", null)
	if cached is StandardMaterial3D:
		return cached as StandardMaterial3D
	var src_mat: Material = entry.get("orig_mat_ov", null) as Material
	if src_mat == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
		src_mat = mi.get_surface_override_material(0)
		if src_mat == null:
			src_mat = mi.mesh.surface_get_material(0)
	var fm: StandardMaterial3D = StandardMaterial3D.new()
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	fm.roughness = 0.84
	fm.metallic = 0.0
	var base_col: Color = Color(0.74, 0.86, 0.68, 1.0)
	if src_mat is ShaderMaterial:
		var shm: ShaderMaterial = src_mat as ShaderMaterial
		var atex: Variant = shm.get_shader_parameter(&"albedo_tex")
		if atex is Texture2D:
			fm.albedo_texture = atex as Texture2D
		var tcol: Variant = shm.get_shader_parameter(&"tint")
		if tcol is Color:
			base_col = tcol as Color
		var ign_vc: Variant = shm.get_shader_parameter(&"ignore_vertex_color")
		fm.vertex_color_use_as_albedo = not bool(ign_vc) if (ign_vc is bool) else true
	elif src_mat is StandardMaterial3D:
		var sm: StandardMaterial3D = src_mat as StandardMaterial3D
		fm.albedo_texture = sm.albedo_texture
		base_col = sm.albedo_color
		fm.vertex_color_use_as_albedo = sm.vertex_color_use_as_albedo
	fm.albedo_color = Color(base_col.r, base_col.g, base_col.b, 1.0)
	entry["fade_base_col"] = base_col
	entry["fade_mat"] = fm
	return fm


static func apply_fine_occluder_visual_tr(entry: Dictionary, mi: MeshInstance3D, tr: float) -> void:
	var orig_tr: float = float(entry.get("orig_tr", 0.0))
	mi.transparency = tr
	if tr > orig_tr + 0.015:
		var fm: StandardMaterial3D = ensure_fine_fade_material(entry, mi)
		var bc: Color = entry.get("fade_base_col", Color.WHITE) as Color
		fm.albedo_color = Color(bc.r, bc.g, bc.b, clampf(1.0 - tr, 0.24, 1.0))
		if not bool(entry.get("using_fade_mat", false)):
			mi.material_override = fm
			entry["using_fade_mat"] = true
	else:
		if bool(entry.get("using_fade_mat", false)):
			mi.material_override = entry.get("orig_mat_ov", null) as Material
			entry["using_fade_mat"] = false


static func step_fine_foreground_occluders(host: Node, dt: float, force_raw: bool = false) -> void:
	if host._fine_occluders.is_empty():
		host._fine_occ_hit_count = 0
		host._fine_occ_active_faded_count = 0
		host._fine_occ_max_tr = 0.0
		return

	var step_dt: float = clampf(dt, 0.0, 0.1)
	var allow_fade: bool = (
		host._camera_mode == "overhead"
		and not host._is_interior_space()
		and not host._cinema_cam_active
		and host.player_body != null
		and is_instance_valid(host.player_body)
		and host.player_cam != null
		and is_instance_valid(host.player_cam)
	)

	var do_scan: bool = true
	if not force_raw and host._fine_occluders.size() > 160:
		host._fine_occ_scan_accum += step_dt
		if host._fine_occ_scan_accum < R38_FINE_OCC_SCAN_INTERVAL:
			do_scan = false
		else:
			host._fine_occ_scan_accum = 0.0
	else:
		host._fine_occ_scan_accum = 0.0

	var seg_start: Vector3 = Vector3.ZERO
	var seg_end: Vector3 = Vector3.ZERO
	var seg_dir: Vector3 = Vector3.FORWARD
	var seg_len: float = 0.0
	var seg_mid_x: float = 0.0
	var seg_mid_z: float = 0.0
	var seg_reach: float = 0.0
	if allow_fade:
		var body_origin: Vector3 = host._get_n3d_pos(host.player_body)
		var player_focus: Vector3 = body_origin + Vector3(0.0, 1.05, 0.0)
		seg_start = host._get_n3d_pos(host.player_cam)
		var ab: Vector3 = player_focus - seg_start
		seg_len = ab.length()
		if seg_len >= 1.5:
			seg_dir = ab / seg_len
			seg_end = player_focus - seg_dir * 0.45
			seg_mid_x = (seg_start.x + seg_end.x) * 0.5
			seg_mid_z = (seg_start.z + seg_end.z) * 0.5
			seg_reach = seg_len * 0.5 + 14.0
		else:
			allow_fade = false

	if not do_scan and not force_raw:
		if host._active_faded_occluders.is_empty():
			return
		var still_active: Array[Dictionary] = []
		var faded_fast: int = 0
		var max_tr_fast: float = 0.0
		var hit_fast: int = 0
		for entry_f: Dictionary in host._active_faded_occluders:
			var mi_f: MeshInstance3D = entry_f.get("node", null) as MeshInstance3D
			if mi_f == null or not is_instance_valid(mi_f):
				continue
			var hit_f: bool = bool(entry_f.get("hit", false)) and allow_fade
			if hit_f:
				hit_fast += 1
			var orig_f: float = float(entry_f.get("orig_tr", 0.0))
			var cur_f: float = float(entry_f.get("cur_tr", orig_f))
			var tgt_f: float = maxf(orig_f, R38_FINE_OCC_TARGET_TR) if hit_f else orig_f
			var next_f: float = cur_f
			if absf(tgt_f - cur_f) > 0.0001:
				var rate_f: float = R38_FINE_OCC_FADE_IN_SPEED if tgt_f > cur_f else R38_FINE_OCC_FADE_OUT_SPEED
				next_f = move_toward(cur_f, tgt_f, rate_f * step_dt)
				host._fine_occ_peak_step = maxf(host._fine_occ_peak_step, absf(next_f - cur_f))
				entry_f["cur_tr"] = next_f
				apply_fine_occluder_visual_tr(entry_f, mi_f, next_f)
			if next_f > orig_f + 0.01:
				faded_fast += 1
			if next_f > max_tr_fast:
				max_tr_fast = next_f
			if hit_f or absf(next_f - orig_f) > 0.001:
				still_active.append(entry_f)
		host._active_faded_occluders = still_active
		host._fine_occ_hit_count = hit_fast
		host._fine_occ_active_faded_count = faded_fast
		host._fine_occ_max_tr = max_tr_fast
		return

	var hit_cnt: int = 0
	var faded_cnt: int = 0
	var max_tr: float = 0.0
	var needs_prune: bool = false
	var next_active: Array[Dictionary] = []

	for entry: Dictionary in host._fine_occluders:
		var mi: MeshInstance3D = entry.get("node", null) as MeshInstance3D
		if mi == null or not is_instance_valid(mi):
			needs_prune = true
			continue

		if not bool(entry.get("aabb_ready", false)) and mi.is_inside_tree() and mi.mesh != null:
			var refreshed: AABB = mi.global_transform * mi.mesh.get_aabb()
			entry["aabb"] = refreshed
			entry["center"] = refreshed.get_center()
			entry["radius"] = refreshed.size.length() * 0.5
			entry["aabb_ready"] = true

		var orig_tr: float = float(entry.get("orig_tr", 0.0))
		var cur_tr: float = float(entry.get("cur_tr", orig_tr))
		var is_hit: bool = false
		if allow_fade and mi.visible:
			var center: Vector3 = entry["center"] as Vector3
			if absf(center.x - seg_mid_x) <= seg_reach and absf(center.z - seg_mid_z) <= seg_reach:
				var radius: float = float(entry["radius"])
				var to_c: Vector3 = center - seg_start
				var proj: float = to_c.dot(seg_dir)
				var usable_len: float = maxf(0.1, seg_len - 0.45)
				if proj >= -radius and proj <= usable_len + radius:
					var clamped_t: float = clampf(proj, 0.0, usable_len)
					var closest_pt: Vector3 = seg_start + seg_dir * clamped_t
					var pad_r: float = radius + 0.65
					if closest_pt.distance_squared_to(center) <= pad_r * pad_r:
						var occ_aabb: AABB = (entry["aabb"] as AABB).grow(0.52)
						if occ_aabb.has_point(seg_start):
							is_hit = true
						else:
							var seg_hit: Variant = occ_aabb.intersects_segment(seg_start, seg_end)
							is_hit = (seg_hit != null)
		entry["hit"] = is_hit

		var hit_now: bool = is_hit and allow_fade
		if hit_now:
			hit_cnt += 1

		var target_tr: float = maxf(orig_tr, R38_FINE_OCC_TARGET_TR) if hit_now else orig_tr
		var next_tr: float = cur_tr
		if force_raw:
			next_tr = target_tr
		elif absf(target_tr - cur_tr) > 0.0001:
			var rate: float = R38_FINE_OCC_FADE_IN_SPEED if target_tr > cur_tr else R38_FINE_OCC_FADE_OUT_SPEED
			next_tr = move_toward(cur_tr, target_tr, rate * step_dt)
			host._fine_occ_peak_step = maxf(host._fine_occ_peak_step, absf(next_tr - cur_tr))

		if absf(next_tr - cur_tr) > 0.0001 or (force_raw and (absf(mi.transparency - next_tr) > 0.0001 or (next_tr > orig_tr + 0.015 and not bool(entry.get("using_fade_mat", false))))):
			entry["cur_tr"] = next_tr
			apply_fine_occluder_visual_tr(entry, mi, next_tr)

		if next_tr > orig_tr + 0.01:
			faded_cnt += 1
		if next_tr > max_tr:
			max_tr = next_tr
		if hit_now or absf(next_tr - orig_tr) > 0.001:
			next_active.append(entry)

	host._active_faded_occluders = next_active

	if needs_prune:
		var kept: Array[Dictionary] = []
		host._fine_occluder_ids.clear()
		for e: Dictionary in host._fine_occluders:
			var n: MeshInstance3D = e.get("node", null) as MeshInstance3D
			if n != null and is_instance_valid(n):
				kept.append(e)
				host._fine_occluder_ids[n.get_instance_id()] = true
		host._fine_occluders = kept

	host._fine_occ_hit_count = hit_cnt
	host._fine_occ_active_faded_count = faded_cnt
	host._fine_occ_max_tr = max_tr


static func snap_party_and_camera_internal(
	host: Node,
	world_pos: Vector3,
	player_yaw_deg: float,
	cam_yaw_deg: float,
	pitch_override: float,
	dist_override: float,
	instant_cam: bool
) -> void:
	if host.player_body == null:
		return

	host._cam_pan_offset = Vector3.ZERO
	host._pan_y_offset = 0.0
	host._pan_recentering = false
	host._stuck_move_timer = 0.0
	host._coyote_timer = 0.0
	host._jump_buffer_timer = 0.0
	host._indoor_align_active = false
	host._npc_yield_timer = 0.0
	host._npc_yield_active_timer = 0.0
	host._npc_yield_suppressed = false
	host._watchdog_slide_cooldown = 0.0
	host._disp_ring.clear()
	host._safe_pos_history.clear()
	host._r39_safe_land_history.clear()
	apply_r39_overhead_zoom_cfg(host)

	var slot: Dictionary = get_active_cam_slot(host)
	var p_min: float = float(slot.get("pitch_min", -56.0))
	var p_max: float = float(slot.get("pitch_max", 22.0))
	var z_min: float = float(slot.get("zoom_min", 3.5))
	var z_max: float = float(slot.get("zoom_max", 28.0))
	var slot_fov: float = float(slot.get("fov", 26.0))
	var slot_pitch: float = float(slot.get("pitch", -42.0))
	var slot_dist: float = float(slot.get("dist", 19.5))

	var saved: Dictionary = host._mode_user_state.get(get_slot_key(host), {}) as Dictionary
	var use_pitch: float = float(saved.get("pitch", slot_pitch)) if is_nan(pitch_override) else pitch_override
	var use_dist: float = float(saved.get("dist", slot_dist)) if is_nan(dist_override) else dist_override
	host._cam_pitch_deg = clampf(use_pitch, p_min, p_max)
	host._cam_dist = clampf(use_dist, z_min, z_max)

	var g: Dictionary = host._probe_ground(world_pos.x, world_pos.z, world_pos.y)
	var grounded: Vector3 = world_pos
	if bool(g.get("hit", false)) and absf(float(g["y"]) - world_pos.y) <= 1.85:
		grounded = Vector3(world_pos.x, float(g["y"]), world_pos.z)

	host.player_body.velocity = Vector3.ZERO
	host.player_body.global_position = grounded
	host._last_facing_yaw_deg = player_yaw_deg
	if host.aren_actor != null:
		host.aren_actor.set_facing_yaw_deg(player_yaw_deg)
		host.aren_actor.set_motion_state("idle", Vector3.ZERO)
	host.player_body.reset_physics_interpolation()

	host._cam_yaw_target = cam_yaw_deg
	if instant_cam:
		host._cam_yaw_deg = cam_yaw_deg
		host._cam_yaw_vel = 0.0
		host._mode_blend_active = false
		host._mode_blend_t = 1.0
		host._visual_fov = slot_fov
		host._visual_pitch = host._cam_pitch_deg
		host._sprite_comp_blend = 0.0 if host._camera_mode == "overhead" else 1.0
		host._cam_smooth_y = grounded.y + host._get_active_pivot_y(host._cam_pitch_deg)
		host._has_cam_smooth = true

	host._instant_spring_snap = true
	host._cam_target_dist = host._cam_dist
	probe_camera_spring_arm(host)
	host._instant_spring_snap = false

	if instant_cam:
		host._cam_smooth_dist = host._cam_target_dist
		host._visual_dist = host._cam_target_dist

	host._seed_trail_behind(grounded, player_yaw_deg)
	host.place_party_triangle_formation(grounded, player_yaw_deg)
	host._pending_formation_recheck = true
	host._player_idle_anchor = grounded
	host._player_was_moving = false

	if instant_cam:
		update_camera_transform(host, 1.0, true)
		host.reset_actor_interpolation()
		if host.player_cam != null:
			host.player_cam.near = R32_CAM_NEAR_CLOSE if (host._in_interior or host._camera_mode == "free_3d") else R32_CAM_NEAR_EXT_OVERHEAD
			host.player_cam.far = R30_CAM_FAR

	host._enforce_player_safety_props()
	host._record_safe_pos_if_valid(true)
	if instant_cam:
		host._sync_hud_vignette()

	enforce_r39_snap_overrides(host, pitch_override, dist_override, instant_cam)
	if host.player_body != null and is_instance_valid(host.player_body):
		var cur_p: Vector3 = host._get_n3d_pos(host.player_body)
		if cur_p.y > -0.25:
			host._r39_last_valid_safe_pos = cur_p
	host._record_r39_safe_land_if_valid(true)
	host._sync_all_party_ground_shadows()


static func enforce_r39_snap_overrides(
	host: Node,
	pitch_override: float,
	dist_override: float,
	instant_cam: bool
) -> void:
	apply_r39_overhead_zoom_cfg(host)
	var slot: Dictionary = get_active_cam_slot(host)
	var z_min: float = float(slot.get("zoom_min", R39_OVERHEAD_EXT_ZOOM_MIN))
	if host._camera_mode == "overhead":
		var floor_z_min: float = R39_OVERHEAD_INT_ZOOM_MIN if host._in_interior else R39_OVERHEAD_EXT_ZOOM_MIN
		z_min = minf(z_min, floor_z_min)
	var z_max: float = maxf(z_min, float(slot.get("zoom_max", 45.0)))
	var p_min: float = float(slot.get("pitch_min", -56.0))
	var p_max: float = float(slot.get("pitch_max", -10.0))

	var changed: bool = false
	if not is_nan(dist_override):
		var d_clamped: float = clampf(dist_override, z_min, z_max)
		host._cam_dist = d_clamped
		host._cam_target_dist = d_clamped
		host._cam_smooth_dist = d_clamped
		host._visual_dist = d_clamped
		host._effective_dist = d_clamped
		host._mode_blend_active = false
		changed = true

	if not is_nan(pitch_override):
		var p_clamped: float = clampf(pitch_override, p_min, p_max)
		host._cam_pitch_deg = p_clamped
		host._visual_pitch = p_clamped
		host._effective_pitch = p_clamped
		changed = true

	if changed:
		save_current_slot_user_state(host)
		if host._camera_mode == "overhead" and not host._in_isolated_hall and not is_nan(dist_override):
			var ext_k: String = "overhead:exterior"
			var ext_u: Dictionary = host._mode_user_state.get(ext_k, {}) as Dictionary
			ext_u["dist"] = host._cam_dist
			if not is_nan(pitch_override):
				ext_u["pitch"] = host._cam_pitch_deg
			host._mode_user_state[ext_k] = ext_u
		if instant_cam and host.player_body != null and is_instance_valid(host.player_body) and host.player_body.is_inside_tree():
			update_camera_transform(host, 1.0, true)
		host._apply_overhead_sprite_scale(host._effective_pitch, host._sprite_comp_blend)


static func reset_camera_user_state(host: Node) -> void:
	host._cam_pan_offset = Vector3.ZERO
	host._pan_y_offset = 0.0
	host._pan_recentering = false
	reset_mode_user_states(host)
	load_slot_user_state_into_targets(host)
	host._mode_blend_active = false
	host._mode_blend_t = 1.0
	host._visual_pitch = host._cam_pitch_deg
	host._cam_target_dist = host._cam_dist
	host._cam_smooth_dist = host._cam_dist
	host._visual_dist = host._cam_dist
	if host.player_body != null and host.player_cam != null:
		host._instant_spring_snap = true
		probe_camera_spring_arm(host)
		host._instant_spring_snap = false
		host._cam_smooth_dist = host._cam_target_dist
		host._visual_dist = host._cam_target_dist
		update_camera_transform(host, 1.0, true)


static func get_camera_mode_label(host: Node, mode_name: String = "") -> String:
	var m: String = normalize_mode_name(host._camera_mode if mode_name.is_empty() else mode_name)
	var mdict: Dictionary = host._mode_cfg.get(m, {}) as Dictionary
	if host._is_interior_space():
		if m == "overhead":
			return str(mdict.get("interior_label_zh", "HD-2D 舞台剖切"))
		return str(mdict.get("interior_label_zh", "自由 3D 实墙室内"))
	return str(mdict.get("label_zh", "HD-2D 广域俯视角" if m == "overhead" else "自由 3D 实墙"))


static func toggle_camera_mode(host: Node) -> String:
	var next_mode: String = "free_3d" if host._camera_mode == "overhead" else "overhead"
	set_camera_mode(host, next_mode, false)
	var lbl: String = get_camera_mode_label(host, next_mode)
	if host._ui_hud != null and host._ui_hud.has_method("show_toast"):
		host._ui_hud.call("show_toast", "视角切换：%s" % lbl, 1.8)
	return next_mode


static func align_camera_behind_player(host: Node, instant: bool = false) -> void:
	var target_behind: float = host._last_facing_yaw_deg + 180.0
	var delta: float = wrapf(target_behind - host._cam_yaw_deg, -180.0, 180.0)
	host._cam_yaw_target = host._cam_yaw_deg + delta
	if instant:
		host._cam_yaw_deg = host._cam_yaw_target
		host._cam_yaw_vel = 0.0


static func compute_ideal_cam_pos(host: Node, anchor_pos: Vector3, dist_m: float) -> Vector3:
	var yaw_r: float = deg_to_rad(host._cam_yaw_deg)
	var pitch_r: float = deg_to_rad(host._cam_pitch_deg)
	var back_dir: Vector3 = Vector3(sin(yaw_r) * cos(pitch_r), -sin(pitch_r), cos(yaw_r) * cos(pitch_r)).normalized()
	return anchor_pos + Vector3(0.0, host._get_active_pivot_y(host._cam_pitch_deg), 0.0) + back_dir * dist_m


static func eval_cam_corridor(
	pt_xz: Vector2,
	cam_xz: Vector2,
	_player_xz: Vector2,
	view_dir: Vector2,
	cam_right: Vector2,
	seg_len: float
) -> Dictionary:
	var rel := pt_xz - cam_xz
	var t := rel.dot(view_dir) / maxf(0.1, seg_len)
	var perp_dist := absf(rel.dot(cam_right))
	var dist_to_cam := pt_xz.distance_to(cam_xz)
	return {
		"blocking": (perp_dist < 1.20 and t >= -0.10 and t <= 0.94) or (dist_to_cam < 1.85),
		"true_blocking": (perp_dist < 0.72 and t >= 0.05 and t <= 0.88) or (dist_to_cam < 1.50),
	}


static func get_camera_pose(host: Node) -> Dictionary:
	return {
		"cam_pos": host.player_cam.global_position if host.player_cam != null else Vector3.ZERO,
		"player_pos": host.player_body.global_position if host.player_body != null else Vector3.ZERO,
		"cam_yaw_deg": host._cam_yaw_deg,
		"cam_pitch_deg": host._effective_pitch,
		"cam_dist": host._effective_dist,
		"fov_deg": host.player_cam.fov if host.player_cam != null else EXTERIOR_DEFAULT_FOV,
		"cam_mode": host._camera_mode,
		"in_isolated_hall": host._in_isolated_hall,
		"hall_id": host._isolated_hall_id,
		"pan_offset": host._cam_pan_offset,
		"pan_y_offset": host._pan_y_offset,
		"cam_mode_label_zh": get_camera_mode_label(host, host._camera_mode),
		"auto_3d_interior": host._auto_3d_interior,
		"auto_3d_engaged": host._auto_3d_engaged,
		"indoor_align_active": host._indoor_align_active,
		"room_center_offset": host._room_center_offset,
	}


static func get_combat_camera_metrics(host: Node) -> Dictionary:
	return {
		"mode": host._camera_mode,
		"combat_active": host._combat_camera_active,
		"cinema_active": host._cinema_cam_active,
		"cinema_blend": snappedf(host._cinema_blend, 0.001),
		"effective_pitch_deg": snappedf(host._effective_pitch, 0.01),
		"effective_dist_m": snappedf(host._effective_dist, 0.01),
		"effective_fov_deg": snappedf(host._effective_fov, 0.01),
		"focus_bias": R36_COMBAT_FOCUS_BIAS,
	}


static func get_r38_camera_occlusion_metrics(host: Node) -> Dictionary:
	var ext_oh: Dictionary = ((host._mode_cfg.get("overhead", {}) as Dictionary).get("exterior", {}) as Dictionary)
	var int_oh: Dictionary = ((host._mode_cfg.get("overhead", {}) as Dictionary).get("interior", {}) as Dictionary)
	var leader_scale: Vector3 = host.aren_actor.scale if (host.aren_actor != null and is_instance_valid(host.aren_actor)) else Vector3.ONE
	var cam_interp_off: bool = (
		(host._camera_pivot == null or host._camera_pivot.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF)
		and (host.player_cam == null or host.player_cam.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF)
	)
	return {
		"mode": host._camera_mode,
		"in_interior": host._is_interior_space(),
		"combat_active": host._combat_camera_active,
		"cinema_active": host._cinema_cam_active,
		"effective_pitch_deg": snappedf(host._effective_pitch, 0.01),
		"overhead_ext_pitch_min_deg": float(ext_oh.get("pitch_min", R38_OVERHEAD_EXT_PITCH_MIN)),
		"overhead_int_pitch_min_deg": float(int_oh.get("pitch_min", R38_OVERHEAD_INT_PITCH_MIN)),
		"combat_overhead_pitch_range_deg": [R38_COMBAT_OVERHEAD_PITCH_MIN, R38_COMBAT_OVERHEAD_PITCH_MAX],
		"sprite_tilt_back_rad": snappedf(host._cur_sprite_tilt_rad, 0.0001),
		"sprite_tilt_back_deg": snappedf(rad_to_deg(host._cur_sprite_tilt_rad), 0.01),
		"leader_actor_scale": leader_scale,
		"external_tilt_actors_count": host._external_tilt_actors.size(),
		"fine_occluders_registered": host._fine_occluders.size(),
		"fine_occluders_hit": host._fine_occ_hit_count,
		"fine_occluders_active_faded": host._fine_occ_active_faded_count,
		"fine_occluders_max_transparency": snappedf(host._fine_occ_max_tr, 0.001),
		"fine_occluders_peak_step": snappedf(host._fine_occ_peak_step, 0.001),
		"camera_physics_interp_off": cam_interp_off,
	}
