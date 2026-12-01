extends R33PlayerController
class_name R34PlayerController

## Round 34 Harbor Arcade Grand Bazaar, Open North Gate, Cross-Sea Bridge & North Outskirts Controller.
## - Loads res://data/round34/r34_city_contract.json (`schema_version == "r34_harbor_outskirts_v1"`).
## - Ensures R34 contract ALWAYS wins over R33's disk fallback when calling `super._parse_contract`.
## - Expands MMB / Shift+RMB free-pan clamp (`set_free_pan_offset` and `_apply_mouse_pan` via `_unhandled_input`)
##   to `world_bounds` (`x: [-120..120]`, `z: [-298..128]`) so players can inspect BOTH Windbell City and North Outskirts.
## - Supports all 10 R34 quick teleport spots (`1..9, 0`) across Town, Harbor Arcade Bazaar, Sea-Voyage Pier,
##   Open North Gate & Cross-Sea Bridge, Outskirts Vista Overlook, and Ancient Ruins / North Pass.
## - Preserves 100% of R33 4-layer anti-stuck, [I] auto-3D interior, [V] camera mode, [U] unstuck,
##   PHYSICS_INTERPOLATION_MODE_OFF on pivot & camera, and void-fall safety (`R32_EXT_FALL_LIMIT_Y = -12.0`).

const R34_CONTRACT_PATH: String = "res://data/round34/r34_city_contract.json"
const R34_SCHEMA_VERSION: String = "r34_harbor_outskirts_v1"

const R34_WORLD_MIN_X: float = -120.0
const R34_WORLD_MAX_X: float = 120.0
const R34_WORLD_MIN_Z: float = -298.0
const R34_WORLD_MAX_Z: float = 128.0

var _world_min_x: float = R34_WORLD_MIN_X
var _world_max_x: float = R34_WORLD_MAX_X
var _world_min_z: float = R34_WORLD_MIN_Z
var _world_max_z: float = R34_WORLD_MAX_Z
var _r34_contract: Dictionary = {}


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
	if not contract.is_empty():
		if str(contract.get("schema_version", "")) == R34_SCHEMA_VERSION:
			use_contract = contract
		elif not disk_contract.is_empty() and contract.has("default_spawn"):
			use_contract = disk_contract.duplicate(true)
			use_contract["default_spawn"] = contract["default_spawn"]

	_world_min_x = R34_WORLD_MIN_X
	_world_max_x = R34_WORLD_MAX_X
	_world_min_z = R34_WORLD_MIN_Z
	_world_max_z = R34_WORLD_MAX_Z
	var wb_v: Variant = use_contract.get("world_bounds", {})
	if wb_v is Dictionary and not (wb_v as Dictionary).is_empty():
		var wb: Dictionary = wb_v as Dictionary
		_world_min_x = float(wb.get("min_x", R34_WORLD_MIN_X))
		_world_max_x = float(wb.get("max_x", R34_WORLD_MAX_X))
		_world_min_z = float(wb.get("min_z", R34_WORLD_MIN_Z))
		_world_max_z = float(wb.get("max_z", R34_WORLD_MAX_Z))

	# Tag a duplicate with R33's schema_version so R33PlayerController._parse_contract
	# accepts R34's contract instead of falling back to r33_city_contract.json on disk.
	var pass_contract: Dictionary = use_contract.duplicate(true)
	if not pass_contract.is_empty():
		pass_contract["schema_version"] = "r33_craft_relief_v1"
	super._parse_contract(pass_contract)

	_r34_contract = use_contract
	_ensure_r34_teleport_fallbacks(use_contract)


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


func _spawn_party() -> void:
	super._spawn_party()
	if _camera_pivot != null:
		_camera_pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if player_cam != null:
		player_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func set_free_pan_offset(offset: Vector3) -> void:
	_cam_pan_offset = Vector3(
		clampf(offset.x, _world_min_x, _world_max_x),
		0.0,
		clampf(offset.z, _world_min_z, _world_max_z)
	)
	_pan_recentering = false


func _apply_mouse_pan(delta_px: Vector2) -> void:
	if delta_px.length_squared() < 0.0001:
		return
	var yaw_r: float = deg_to_rad(_cam_yaw_deg)
	var cam_fwd: Vector3 = Vector3(-sin(yaw_r), 0.0, -cos(yaw_r))
	var cam_right: Vector3 = Vector3(cos(yaw_r), 0.0, -sin(yaw_r))
	var vp: Viewport = get_viewport()
	var vp_h: float = maxf(360.0, vp.get_visible_rect().size.y if vp != null else 1080.0)
	var fov_now: float = _effective_fov if _effective_fov > 1.0 else 34.0
	var dist_now: float = maxf(2.0, _effective_dist)
	var pitch_abs: float = absf(_effective_pitch)
	var pan_scale: float = (2.0 * tan(deg_to_rad(fov_now * 0.5)) * dist_now) / vp_h
	var pitch_comp: float = 1.0 / maxf(0.45, sin(deg_to_rad(pitch_abs)))
	var pan_world: Vector3 = (
		-cam_right * (delta_px.x * pan_scale)
		+ cam_fwd * (delta_px.y * pan_scale * pitch_comp)
	)
	_cam_pan_offset = Vector3(
		clampf(_cam_pan_offset.x + pan_world.x, _world_min_x, _world_max_x),
		0.0,
		clampf(_cam_pan_offset.z + pan_world.z, _world_min_z, _world_max_z)
	)


func get_world_bounds() -> Dictionary:
	return {
		"min_x": _world_min_x,
		"max_x": _world_max_x,
		"min_z": _world_min_z,
		"max_z": _world_max_z,
	}


func get_free_pan_bounds() -> Dictionary:
	return get_world_bounds()


func get_antistuck_diagnostics() -> Dictionary:
	var d: Dictionary = super.get_antistuck_diagnostics()
	d["world_bounds"] = get_world_bounds()
	d["ext_fall_limit_y"] = R32_EXT_FALL_LIMIT_Y
	d["r34_schema_version"] = str(_r34_contract.get("schema_version", R34_SCHEMA_VERSION))
	return d
