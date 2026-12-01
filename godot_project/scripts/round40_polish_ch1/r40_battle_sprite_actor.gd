extends R39BattleSpriteActor
class_name R40BattleSpriteActor

## Round 40 High-Throughput 2.5D Sprite Actor (Zero-Alloc Dirty-Checked Uniforms & Idle LOD).
## - Eliminates ~2,700 redundant per-frame `set_shader_parameter()` and `basis.inverse()` calls
##   across 59 town/road NPCs + 36 monsters while keeping party heroes updating at full frame rate.
## - Skips `_process(dt)` immediately when hidden (`not is_visible_in_tree()`), and throttles
##   distant non-hero idle actors (`_cam_distance_m > 26.0m`) to ~6 Hz (`0.16s` accumulator).
## - Dirty-checks all shader state in `_sync_r36_shader_uniforms()` with zero string allocations,
##   and skips `_silhouette_mat` / `_relief_back_mats` loops completely whenever disabled.
## - Caches `_apply_ground_shadow_transform()` once oriented inside tree with a live camera
##   while non-hero actors remain idle and grounded.

var _r40_is_hero: bool = false
var _r40_idle_accum: float = 0.0
var _r40_shadow_inited: bool = false

var _r40_sync_inited: bool = false
var _r40_sync_row: int = -1
var _r40_sync_col: int = -1
var _r40_sync_flip: bool = false
var _r40_sync_cols: int = -1
var _r40_sync_tilt_q: int = -999999
var _r40_sync_shake_q: int = -999999
var _r40_sync_lean_q: int = -999999
var _r40_sync_squash_q: int = -999999
var _r40_sync_dist_q: int = -999999
var _r40_sync_flash_q: int = -999999
var _r40_sync_aura_q: int = -999999
var _r40_sync_relief: bool = true
var _r40_sync_sil_vis: int = -1


func invalidate_r40_sync() -> void:
	_r40_sync_inited = false


func setup_character(
	key: String,
	tex: Texture2D,
	base_mat: ShaderMaterial,
	opts: Dictionary = {}
) -> void:
	var clean_k: String = key.strip_edges().to_lower()
	if opts.has("r40_is_hero"):
		_r40_is_hero = bool(opts.get("r40_is_hero", false))
	elif bool(opts.get("r40_force_npc", false)):
		_r40_is_hero = false
	else:
		_r40_is_hero = clean_k in ["aren", "baron", "lina", "mia"]
	_r40_idle_accum = 0.0
	_r40_shadow_inited = false
	_r40_sync_inited = false
	super.setup_character(key, tex, base_mat, opts)


func set_camera_distance_m(dist_m: float) -> void:
	var clamped: float = clampf(dist_m, 1.0, 80.0)
	if _r40_sync_inited and absf(clamped - _cam_distance_m) < 0.05:
		return
	_cam_distance_m = clamped
	if _mat != null:
		_mat.set_shader_parameter("cam_distance_m", _cam_distance_m)
	if _relief_depth_enabled:
		for bmat: ShaderMaterial in _relief_back_mats:
			if bmat != null:
				bmat.set_shader_parameter("cam_distance_m", _cam_distance_m)
	_r40_sync_dist_q = roundi(_cam_distance_m * 10.0)


func set_tilt_back_rad(rad: float) -> void:
	var clamped: float = clampf(rad, 0.0, 0.45)
	if _r40_sync_inited and absf(clamped - _tilt_back_rad) < 0.0005:
		return
	_tilt_back_rad = clamped
	if _mat != null:
		_mat.set_shader_parameter("tilt_back_rad", _tilt_back_rad)
	if _silhouette_enabled and _silhouette_mat != null and _silhouette_mesh != null and is_instance_valid(_silhouette_mesh) and _silhouette_mesh.visible:
		_silhouette_mat.set_shader_parameter("tilt_back_rad", _tilt_back_rad)
	if _relief_depth_enabled:
		for bmat: ShaderMaterial in _relief_back_mats:
			if bmat != null:
				bmat.set_shader_parameter("tilt_back_rad", _tilt_back_rad)
	_r40_sync_tilt_q = roundi(_tilt_back_rad * 1000.0)


func set_silhouette_config(enabled: bool, fill_col: Color, rim_col: Color) -> void:
	if (
		_r40_sync_inited
		and enabled == _silhouette_enabled
		and fill_col == _silhouette_fill_color
		and rim_col == _silhouette_rim_color
	):
		return
	_r40_sync_inited = false
	super.set_silhouette_config(enabled, fill_col, rim_col)


func set_relief_depth_enabled(enabled: bool) -> void:
	if _r40_sync_inited and enabled == _relief_depth_enabled:
		return
	_r40_sync_inited = false
	super.set_relief_depth_enabled(enabled)


func set_alpha_fade(alpha: float) -> void:
	_r40_sync_inited = false
	super.set_alpha_fade(alpha)


func update_ground_shadow_snap(floor_y_offset: float, floor_normal: Vector3) -> void:
	_r40_shadow_inited = false
	super.update_ground_shadow_snap(floor_y_offset, floor_normal)


func _apply_ground_shadow_transform() -> void:
	if (
		_r40_shadow_inited
		and not _r40_is_hero
		and motion_state == "idle"
		and not _action_active
		and absf(_last_hop_offset_y) < 0.002
		and _visual_offset.length_squared() < 0.0001
	):
		return
	super._apply_ground_shadow_transform()
	if is_inside_tree():
		var vp: Viewport = get_viewport()
		if vp != null and vp.get_camera_3d() != null:
			_r40_shadow_inited = true


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	if (
		not _r40_is_hero
		and not is_pigeon_mode
		and motion_state == "idle"
		and not _action_active
		and not _charge_aura_active
		and _cam_distance_m > 26.0
		and _speech_bounce_t <= 0.0
		and _hit_shake_timer <= 0.0
		and _hit_flash_timer <= 0.0
	):
		_r40_idle_accum += dt
		if _r40_idle_accum < 0.16:
			return
		var batched_dt: float = minf(_r40_idle_accum, 0.16)
		_r40_idle_accum = 0.0
		super._process(batched_dt)
		return
	_r40_idle_accum = 0.0
	super._process(dt)


func _sync_r36_shader_uniforms() -> void:
	var sprite_ok: bool = (
		_sprite_mesh != null
		and is_instance_valid(_sprite_mesh)
		and _sprite_mesh.visible
		and _sprite_mesh.transparency < 0.95
	)
	var relief_vis: bool = _relief_depth_enabled and sprite_ok
	var sil_vis: bool = (
		_silhouette_enabled
		and sprite_ok
		and _silhouette_mat != null
		and _silhouette_mat.shader != null
	)
	var sil_vis_i: int = 1 if sil_vis else 0

	var safe_lean: float = clampf(_cur_lean, -R38_MAX_LEAN, R38_MAX_LEAN)
	var safe_squash: float = clampf(_cur_squash, R38_MIN_SQUASH, R38_MAX_SQUASH)
	var safe_shake: float = clampf(_cur_hit_shake_x, -0.35, 0.35)
	_cur_lean = safe_lean
	_cur_squash = safe_squash

	var eff_aura: float = 0.0 if _r40_is_hero else clampf(_cur_aura_strength, 0.0, 0.65)
	if not _r40_is_hero and (char_key in ["aren", "baron", "lina", "mia"]):
		eff_aura = 0.0

	var tilt_q: int = roundi(_tilt_back_rad * 1000.0)
	var shake_q: int = roundi(safe_shake * 1000.0)
	var lean_q: int = roundi(safe_lean * 1000.0)
	var squash_q: int = roundi(safe_squash * 1000.0)
	var dist_q: int = roundi(_cam_distance_m * 10.0)
	var flash_q: int = roundi(_cur_hit_flash * 1000.0)
	var aura_q: int = roundi(eff_aura * 1000.0)

	if (
		_r40_sync_inited
		and _cur_row == _r40_sync_row
		and _cur_col == _r40_sync_col
		and _cur_flip_h == _r40_sync_flip
		and _cols == _r40_sync_cols
		and tilt_q == _r40_sync_tilt_q
		and shake_q == _r40_sync_shake_q
		and lean_q == _r40_sync_lean_q
		and squash_q == _r40_sync_squash_q
		and dist_q == _r40_sync_dist_q
		and flash_q == _r40_sync_flash_q
		and aura_q == _r40_sync_aura_q
		and relief_vis == _r40_sync_relief
		and sil_vis_i == _r40_sync_sil_vis
	):
		return

	_r40_sync_inited = true
	_r40_sync_row = _cur_row
	_r40_sync_col = _cur_col
	_r40_sync_flip = _cur_flip_h
	_r40_sync_cols = _cols
	_r40_sync_tilt_q = tilt_q
	_r40_sync_shake_q = shake_q
	_r40_sync_lean_q = lean_q
	_r40_sync_squash_q = squash_q
	_r40_sync_dist_q = dist_q
	_r40_sync_flash_q = flash_q
	_r40_sync_aura_q = aura_q
	_r40_sync_relief = relief_vis
	_r40_sync_sil_vis = sil_vis_i

	if _mat != null:
		_mat.set_shader_parameter("frame_row", _cur_row)
		_mat.set_shader_parameter("frame_col", _cur_col)
		_mat.set_shader_parameter("flip_h", false)
		_mat.set_shader_parameter("hit_flash", _cur_hit_flash)
		_mat.set_shader_parameter("hit_flash_color", _hit_flash_color)
		_mat.set_shader_parameter("action_lean", safe_lean)
		_mat.set_shader_parameter("action_squash", safe_squash)
		_mat.set_shader_parameter("aura_rim_strength", eff_aura)
		_mat.set_shader_parameter("aura_rim_color", _cur_aura_color)
		_mat.set_shader_parameter("tilt_back_rad", _tilt_back_rad)
		_mat.set_shader_parameter("hit_shake_x", safe_shake)
		_mat.set_shader_parameter("normal_relief_strength", _normal_relief_strength)
		_mat.set_shader_parameter("cam_distance_m", _cam_distance_m)
		_mat.set_shader_parameter("near_outline_soften", _near_outline_soften)
		_mat.set_shader_parameter("layer_depth_offset", 0.0)
		_mat.set_shader_parameter("relief_shade_mult", 1.0)

	if _silhouette_mesh != null and is_instance_valid(_silhouette_mesh):
		if _silhouette_mesh.visible != sil_vis:
			_silhouette_mesh.visible = sil_vis
		if sil_vis and _silhouette_mat != null:
			if _sprite_mesh != null and is_instance_valid(_sprite_mesh):
				_silhouette_mesh.position = _sprite_mesh.position
			_silhouette_mat.set_shader_parameter("hframes", _cols)
			_silhouette_mat.set_shader_parameter("vframes", _rows)
			_silhouette_mat.set_shader_parameter("frame_row", _cur_row)
			_silhouette_mat.set_shader_parameter("frame_col", _cur_col)
			_silhouette_mat.set_shader_parameter("flip_h", false)
			_silhouette_mat.set_shader_parameter("tilt_back_rad", _tilt_back_rad)
			_silhouette_mat.set_shader_parameter("hit_shake_x", safe_shake)
			_silhouette_mat.set_shader_parameter("action_lean", safe_lean)
			_silhouette_mat.set_shader_parameter("action_squash", safe_squash)

	_refresh_relief_visibility()
	if not relief_vis:
		return

	for i: int in range(_relief_back_mats.size()):
		var bmat: ShaderMaterial = _relief_back_mats[i]
		if bmat == null:
			continue
		var spec: Dictionary = RELIEF_BACK_SPECS[i]
		bmat.set_shader_parameter("hframes", _cols)
		bmat.set_shader_parameter("vframes", _rows)
		bmat.set_shader_parameter("frame_row", _cur_row)
		bmat.set_shader_parameter("frame_col", _cur_col)
		bmat.set_shader_parameter("flip_h", false)
		bmat.set_shader_parameter("tilt_back_rad", _tilt_back_rad)
		bmat.set_shader_parameter("hit_shake_x", safe_shake)
		bmat.set_shader_parameter("action_lean", safe_lean)
		bmat.set_shader_parameter("action_squash", safe_squash)
		bmat.set_shader_parameter("cam_distance_m", _cam_distance_m)
		bmat.set_shader_parameter("layer_depth_offset", float(spec["offset"]))
		bmat.set_shader_parameter("relief_shade_mult", float(spec["shade"]))

	if _sprite_mesh != null and is_instance_valid(_sprite_mesh):
		for bm: MeshInstance3D in _relief_back_meshes:
			if bm != null and is_instance_valid(bm):
				bm.position = _sprite_mesh.position


func get_r40_actor_diagnostics() -> Dictionary:
	var d: Dictionary = get_r39_actor_diagnostics()
	d["r40_is_hero"] = _r40_is_hero
	d["r40_sync_inited"] = _r40_sync_inited
	d["r40_shadow_inited"] = _r40_shadow_inited
	return d
