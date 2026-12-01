extends R35PlayerController
class_name R36PlayerController

## Round 36 Tactical Combat Camera, Movie-Grade Chain Cinema Camera & 8-Col Actor Controller:
## - Spawns all 4 party heroes (`aren`, `baron`, `lina`, `mia`) as `R36BattleSpriteActor`
##   with 8-column combat action sprite sheets & `r36_hd2d_battle_sprite.gdshader`.
## - Tactical Combat Camera (A1, strictly non-forced 3D: `force_3d_on_combat = false`):
##     * HD-2D `overhead` combat shifts smoothly to heroic framing (`pitch ~ -29.5 deg`,
##       `dist ~ 11.4..13.2m`) centered on weighted midpoint `lerp(leader_pos, enemy_pos, 0.36)`.
##     * Optional `[V]` Free 3D also centers cleanly on weighted midpoint `0.36`.
## - Movie-Grade Chain Attack / Ultimate Cinema Camera (A4):
##     * `enter_cinema_camera(actor_pos, enemy_pos, step_idx)` glides smoothly to low-angle
##       close-up (`dist ~ 6.8..7.6m`, `pitch ~ -17.5 deg`, hero+enemy framed side-by-side).
##     * `exit_cinema_camera()` restores exact pre-cinema mode, yaw, pitch, and distance.
##     * Unscaled real-time camera trauma shake (`dt / max(Engine.time_scale, 0.05)`) +
##       `project_world_to_uv(pos)` for post-grade spotlight focus.

const R36_ACTOR_SCRIPT_PATH: String = "res://scripts/round36_battle_cinema/r36_battle_sprite_actor.gd"
const R36_BATTLE_SPRITE_SHADER_PATH: String = "res://shaders/round36_battle_cinema/r36_hd2d_battle_sprite.gdshader"

const R36_SPRITE_SEARCH_DIRS: Array[String] = [
	"res://assets/round36_battle_cinema/sprites/chars",
	"res://assets/round35_xc_systems/sprites/chars",
	"res://assets/round34_harbor_outskirts/sprites/chars",
	"res://assets/round32_seamless_xc2/sprites/chars",
	"res://assets/round28_city_textures/sprites/chars",
	"res://assets/round26_hd2d_full/sprites/chars",
	"res://assets/round25_hd2d_xc2/sprites/chars",
]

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

var _r36_actor_script_loaded: bool = false
var _r36_actor_script: GDScript = null
var _r36_battle_shader_loaded: bool = false
var _r36_battle_shader: Shader = null
var _r36_tex_cache: Dictionary = {}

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


func _ensure_r36_actor_script() -> GDScript:
	if not _r36_actor_script_loaded:
		_r36_actor_script_loaded = true
		if ResourceLoader.exists(R36_ACTOR_SCRIPT_PATH):
			_r36_actor_script = ResourceLoader.load(R36_ACTOR_SCRIPT_PATH) as GDScript
	return _r36_actor_script


func _make_sprite_actor(char_key: String, enable_badge: bool) -> R25HD2DSpriteActor:
	var scr: GDScript = _ensure_r36_actor_script()
	var actor: R25HD2DSpriteActor = null
	if scr != null:
		var inst: Variant = scr.new()
		if inst is R25HD2DSpriteActor:
			actor = inst as R25HD2DSpriteActor
	if actor == null:
		actor = R25HD2DSpriteActor.new()
	actor.name = "Actor_%s" % char_key
	_configure_party_sprite_actor(actor, char_key, enable_badge)
	return actor


func _resolve_char_sheet_tex(char_key: String) -> Texture2D:
	if _mats != null and _mats.has_method("get_char_sheet_texture"):
		var t_v: Variant = _mats.call("get_char_sheet_texture", char_key)
		if t_v is Texture2D:
			return t_v as Texture2D

	if _r36_tex_cache.has(char_key):
		return _r36_tex_cache[char_key] as Texture2D

	var fn: String = char_key + "_sheet.png"
	for dir_p: String in R36_SPRITE_SEARCH_DIRS:
		var res_p: String = dir_p.path_join(fn)
		var abs_p: String = ProjectSettings.globalize_path(res_p)
		if FileAccess.file_exists(abs_p):
			var img: Image = Image.load_from_file(abs_p)
			if img != null and not img.is_empty():
				if img.is_compressed():
					img.decompress()
				if img.has_mipmaps():
					img.clear_mipmaps()
				if img.get_format() != Image.FORMAT_RGBA8:
					img.convert(Image.FORMAT_RGBA8)
				var itex: ImageTexture = ImageTexture.create_from_image(img)
				itex.set_meta("r36_tex_path", res_p)
				_r36_tex_cache[char_key] = itex
				return itex
		elif ResourceLoader.exists(res_p):
			var loaded: Resource = ResourceLoader.load(res_p)
			if loaded is Texture2D:
				var tex_l: Texture2D = loaded as Texture2D
				_r36_tex_cache[char_key] = tex_l
				return tex_l
	return super._resolve_char_sheet_tex(char_key)


func _configure_party_sprite_actor(actor: R25HD2DSpriteActor, char_key: String, enable_badge: bool) -> void:
	var clean_k: String = char_key.strip_edges().to_lower()
	var tex: Texture2D = _resolve_char_sheet_tex(clean_k)
	var cols: int = 8 if (tex != null and tex.get_width() >= 700) else 6

	var mat: ShaderMaterial = null
	if _mats != null and _mats.has_method("get_battle_sprite_mat"):
		var bm_v: Variant = _mats.call("get_battle_sprite_mat", tex)
		if bm_v is ShaderMaterial:
			mat = bm_v as ShaderMaterial
	if mat == null:
		if not _r36_battle_shader_loaded:
			_r36_battle_shader_loaded = true
			if ResourceLoader.exists(R36_BATTLE_SPRITE_SHADER_PATH):
				_r36_battle_shader = ResourceLoader.load(R36_BATTLE_SPRITE_SHADER_PATH) as Shader
		if _r36_battle_shader != null:
			mat = ShaderMaterial.new()
			mat.shader = _r36_battle_shader
			if tex != null:
				mat.set_shader_parameter("sprite_tex", tex)
	if mat == null and _mats != null and _mats.has_method("make_sprite_shader_mat"):
		var m_v: Variant = _mats.call("make_sprite_shader_mat", tex, cols, 4, 0.0)
		if m_v is ShaderMaterial:
			mat = m_v as ShaderMaterial
	if mat == null:
		var sh: Shader = ResourceLoader.load("res://shaders/round25_hd2d_xc2/r25_hd2d_sprite.gdshader") as Shader
		mat = ShaderMaterial.new()
		if sh != null:
			mat.shader = sh

	var span: Dictionary = _measure_char_sheet_span(tex, 84 if clean_k == "baron" else 81)
	var px_h: int = int(span.get("px_h", 81))
	var foot_y: float = float(span.get("foot_y", 94.0))
	var target_h: float = _get_hero_target_height_m(clean_k)
	var px_size_m: float = clampf(target_h / float(maxi(16, px_h)), 0.012, 0.032)
	var shadow_r: float = 0.46 if clean_k == "baron" else 0.42

	actor.setup_character(clean_k, tex, mat, {
		"cols": cols,
		"rows": 4,
		"cell_px": Vector2i(96, 96),
		"foot_anchor_y_px": foot_y,
		"world_pixel_size_m": px_size_m,
		"shadow_radius": shadow_r,
		"auto_ground_foot": true,
		"enable_prompt_badge": enable_badge,
	})
	actor.set_meta("target_height_m", target_h)
	actor.set_meta("visual_h_m", float(px_h) * px_size_m)


func get_party_actor_by_hero_id(hero_id: String) -> R25HD2DSpriteActor:
	var clean: String = hero_id.strip_edges().to_lower()
	if aren_actor != null and is_instance_valid(aren_actor) and aren_actor.char_key == clean:
		return aren_actor
	for comp: Dictionary in companions:
		var ca: R25HD2DSpriteActor = comp.get("actor", null) as R25HD2DSpriteActor
		if ca != null and is_instance_valid(ca) and ca.char_key == clean:
			return ca
	return null


func _apply_combat_framing_for_current_mode(target_world_pos: Vector3, instant: bool) -> void:
	if _camera_mode == "free_3d":
		_cam_pitch_deg = R36_COMBAT_FREE3D_PITCH_DEG
		_cam_dist = R36_COMBAT_FREE3D_DIST
		_cam_target_dist = R36_COMBAT_FREE3D_DIST
		var ideal_yaw: float = _compute_combat_ideal_yaw(target_world_pos, false)
		_cam_yaw_target = ideal_yaw
		if instant or player_body == null or player_cam == null:
			_cam_yaw_deg = ideal_yaw
			_cam_yaw_vel = 0.0
			_cam_smooth_dist = R36_COMBAT_FREE3D_DIST
			_visual_fov = COMBAT_CAM_FOV
			_visual_pitch = R36_COMBAT_FREE3D_PITCH_DEG
			_visual_dist = R36_COMBAT_FREE3D_DIST
			_effective_fov = COMBAT_CAM_FOV
			_effective_pitch = R36_COMBAT_FREE3D_PITCH_DEG
			_effective_dist = R36_COMBAT_FREE3D_DIST
			_sprite_comp_blend = 1.0
			_mode_blend_active = false
		else:
			_instant_spring_snap = false
			_probe_camera_spring_arm()
	else:
		var use_d: float = clampf(_cam_dist, R36_COMBAT_OVERHEAD_DIST_MIN, R36_COMBAT_OVERHEAD_DIST_MAX)
		if _cam_dist > R36_COMBAT_OVERHEAD_DIST_MAX + 0.4 or _pre_combat_dist > 14.5:
			use_d = R36_COMBAT_OVERHEAD_DIST_DEFAULT
		_cam_dist = use_d
		_cam_target_dist = use_d
		_cam_pitch_deg = R36_COMBAT_OVERHEAD_PITCH_DEG
		if instant or player_body == null or player_cam == null:
			var slot: Dictionary = _get_active_cam_slot("overhead")
			var oh_fov: float = float(slot.get("fov", 34.0))
			_cam_smooth_dist = use_d
			_visual_fov = oh_fov
			_visual_pitch = R36_COMBAT_OVERHEAD_PITCH_DEG
			_visual_dist = use_d
			_effective_fov = oh_fov
			_effective_pitch = R36_COMBAT_OVERHEAD_PITCH_DEG
			_effective_dist = use_d
			_sprite_comp_blend = 0.0
			_mode_blend_active = false

	if (instant or player_body == null or player_cam == null) and player_body != null and player_cam != null and player_body.is_inside_tree() and player_cam.is_inside_tree():
		_update_camera_transform(1.0, true)
		player_cam.reset_physics_interpolation()


func exit_combat_camera(instant: bool = false) -> void:
	if _cinema_cam_active:
		_cinema_cam_active = false
		_cinema_blend = 0.0
	_r36_focus_offset = Vector3.ZERO
	super.exit_combat_camera(instant)


func enter_cinema_camera(actor_pos: Vector3, enemy_pos: Vector3, step_idx: int = 0) -> void:
	if not _cinema_cam_active:
		_cinema_pre_mode = _camera_mode
		_cinema_pre_yaw = _cam_yaw_deg
		_cinema_pre_yaw_target = _cam_yaw_target
		_cinema_pre_pitch = _cam_pitch_deg
		_cinema_pre_dist = _cam_dist
		if _camera_pivot != null:
			_cinema_cur_look = _get_n3d_pos(_camera_pivot)
		else:
			_cinema_cur_look = actor_pos.lerp(enemy_pos, 0.5) + Vector3(0.0, 1.0, 0.0)
		_cinema_cur_yaw = _cam_yaw_deg
		_cinema_cur_dist = _effective_dist if _effective_dist > 1.0 else R36_COMBAT_OVERHEAD_DIST_DEFAULT
		_cinema_cur_pitch = _effective_pitch
		_cinema_cur_fov = _effective_fov if _effective_fov > 10.0 else 34.0

	_cinema_cam_active = true
	_cinema_step_idx = step_idx
	_cinema_target_look = actor_pos.lerp(enemy_pos, 0.50) + Vector3(0.0, 0.94, 0.0)
	_cinema_target_dist = clampf(5.55 - 0.18 * float(step_idx % 3), R36_CINEMA_DIST_MIN, R36_CINEMA_DIST_MAX)

	var delta_xz: Vector2 = Vector2(enemy_pos.x - actor_pos.x, enemy_pos.z - actor_pos.z)
	if delta_xz.length_squared() < 0.04:
		delta_xz = Vector2(0.0, -1.0)
	else:
		delta_xz = delta_xz.normalized()
	var axis_yaw: float = rad_to_deg(atan2(-delta_xz.x, -delta_xz.y))
	var yaw_offsets: Array[float] = [44.0, -42.0, 50.0]
	var off_deg: float = yaw_offsets[posmod(step_idx, yaw_offsets.size())]
	var cand_yaw: float = _choose_clear_cinema_yaw(_cinema_target_look, axis_yaw, off_deg, _cinema_target_dist)
	_cinema_target_yaw = _cinema_cur_yaw + wrapf(cand_yaw - _cinema_cur_yaw, -180.0, 180.0)


func exit_cinema_camera() -> void:
	if not _cinema_cam_active:
		return
	_cinema_cam_active = false
	if _combat_camera_active:
		_cam_yaw_target = _cinema_pre_yaw_target
		_cam_pitch_deg = _cinema_pre_pitch
		_cam_dist = _cinema_pre_dist
		_cam_target_dist = _cinema_pre_dist


func is_cinema_camera_active() -> bool:
	return _cinema_cam_active


func _choose_clear_cinema_yaw(look_pt: Vector3, axis_yaw: float, off_deg: float, dist: float) -> float:
	var cand_a: float = axis_yaw + off_deg
	var cand_b: float = axis_yaw - off_deg
	if player_body == null or not player_body.is_inside_tree():
		return cand_a
	var w3d: World3D = player_body.get_world_3d()
	var space: PhysicsDirectSpaceState3D = w3d.direct_space_state if w3d != null else null
	if space == null:
		return cand_a

	var clear_a: float = _probe_cinema_ray_clear(space, look_pt, cand_a, dist)
	var clear_b: float = _probe_cinema_ray_clear(space, look_pt, cand_b, dist)
	return cand_a if clear_a >= clear_b - 0.15 else cand_b


func _probe_cinema_ray_clear(space: PhysicsDirectSpaceState3D, look_pt: Vector3, yaw_deg: float, dist: float) -> float:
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


func project_world_to_uv(pos: Vector3) -> Vector2:
	var cam: Camera3D = player_cam
	if cam == null or not is_instance_valid(cam):
		var vp0: Viewport = get_viewport()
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


func get_combat_camera_metrics() -> Dictionary:
	return {
		"mode": _camera_mode,
		"combat_active": _combat_camera_active,
		"cinema_active": _cinema_cam_active,
		"cinema_blend": snappedf(_cinema_blend, 0.001),
		"effective_pitch_deg": snappedf(_effective_pitch, 0.01),
		"effective_dist_m": snappedf(_effective_dist, 0.01),
		"effective_fov_deg": snappedf(_effective_fov, 0.01),
		"focus_bias": R36_COMBAT_FOCUS_BIAS,
	}


func _update_camera_transform(dt: float, force_raw: bool = false) -> void:
	# Bypass R35's 0.25 focus & trauma rewrite inside super so R36 applies
	# authoritative 0.36 weighted midpoint + Cinema Camera + unscaled trauma cleanly.
	var saved_has_tgt: bool = _has_combat_target_pos
	var saved_trauma: float = _combat_trauma
	_has_combat_target_pos = false
	_combat_focus_offset = Vector3.ZERO
	_combat_trauma = 0.0
	super._update_camera_transform(dt, force_raw)
	_has_combat_target_pos = saved_has_tgt
	_combat_trauma = saved_trauma

	if player_body == null or player_cam == null or _camera_pivot == null:
		return

	var real_dt: float = clampf(dt / maxf(Engine.time_scale, 0.05), 0.0, 0.1)
	if _combat_trauma > 0.0:
		_combat_trauma = maxf(_combat_trauma - COMBAT_TRAUMA_DECAY * real_dt, 0.0)
		_combat_trauma_clock += real_dt * 30.0

	var body_origin: Vector3 = _get_n3d_pos(player_body) if (force_raw or not player_body.is_inside_tree()) else player_body.get_global_transform_interpolated().origin
	var desired_focus: Vector3 = Vector3.ZERO
	if _combat_camera_active and _has_combat_target_pos:
		var delta_f: Vector3 = (_combat_target_world_pos - body_origin) * R36_COMBAT_FOCUS_BIAS
		var h_len: float = Vector2(delta_f.x, delta_f.z).length()
		if h_len > R36_COMBAT_FOCUS_MAX_M:
			var scale_k: float = R36_COMBAT_FOCUS_MAX_M / h_len
			delta_f.x *= scale_k
			delta_f.z *= scale_k
		delta_f.y = clampf(delta_f.y, -0.9, 1.2)
		if _camera_mode == "free_3d":
			var yaw_r_sh: float = deg_to_rad(_cam_yaw_deg)
			var cam_right_sh: Vector3 = Vector3(cos(yaw_r_sh), 0.0, -sin(yaw_r_sh)).normalized()
			delta_f += cam_right_sh * (0.65 * clampf(_sprite_comp_blend, 0.0, 1.0))
		desired_focus = delta_f

	if force_raw:
		_r36_focus_offset = desired_focus
	else:
		_r36_focus_offset = _r36_focus_offset.lerp(desired_focus, 1.0 - exp(-9.5 * real_dt))
		if desired_focus == Vector3.ZERO and _r36_focus_offset.length_squared() < 0.00001:
			_r36_focus_offset = Vector3.ZERO

	var target_cb: float = 1.0 if _cinema_cam_active else 0.0
	if force_raw:
		_cinema_blend = target_cb
	else:
		_cinema_blend = move_toward(_cinema_blend, target_cb, real_dt * 5.2)
	var cb_smooth: float = _cinema_blend * _cinema_blend * (3.0 - 2.0 * _cinema_blend)

	if _cinema_cam_active:
		var ck: float = 1.0 if force_raw else (1.0 - exp(-15.0 * real_dt))
		_cinema_cur_look = _cinema_cur_look.lerp(_cinema_target_look, ck)
		_cinema_cur_yaw = lerpf(_cinema_cur_yaw, _cinema_target_yaw, ck)
		_cinema_cur_dist = lerpf(_cinema_cur_dist, _cinema_target_dist, ck)
		_cinema_cur_pitch = lerpf(_cinema_cur_pitch, R36_CINEMA_PITCH_DEG, ck)
		_cinema_cur_fov = lerpf(_cinema_cur_fov, R36_CINEMA_FOV, ck)

	if _combat_camera_active and _camera_mode == "free_3d" and not _mode_blend_active:
		_effective_fov = COMBAT_CAM_FOV

	if _r36_focus_offset == Vector3.ZERO and _combat_trauma <= 0.0 and cb_smooth <= 0.0005:
		player_cam.fov = _effective_fov
		return

	var base_pivot: Vector3 = _get_n3d_pos(_camera_pivot) + _r36_focus_offset
	var final_pivot: Vector3 = base_pivot.lerp(_cinema_cur_look, cb_smooth)
	var final_yaw: float = lerpf(_cam_yaw_deg, _cinema_cur_yaw, cb_smooth)
	var final_pitch: float = lerpf(_effective_pitch, _cinema_cur_pitch, cb_smooth)
	var final_dist: float = lerpf(_effective_dist, _cinema_cur_dist, cb_smooth)
	var final_fov: float = lerpf(_effective_fov, _cinema_cur_fov, cb_smooth)

	_effective_pitch = final_pitch
	_effective_dist = final_dist
	_effective_fov = final_fov
	_set_n3d_pos(_camera_pivot, final_pivot)

	var yaw_r: float = deg_to_rad(final_yaw)
	var pitch_r: float = deg_to_rad(final_pitch)
	var back_dir: Vector3 = Vector3(sin(yaw_r) * cos(pitch_r), -sin(pitch_r), cos(yaw_r) * cos(pitch_r)).normalized()
	var cam_pos: Vector3 = final_pivot + back_dir * final_dist
	var look_pt: Vector3 = final_pivot

	var roll_rad: float = 0.0
	if _combat_trauma > 0.0:
		var shake: float = _combat_trauma * _combat_trauma * _combat_shake_strength
		var cam_right: Vector3 = Vector3(cos(yaw_r), 0.0, -sin(yaw_r)).normalized()
		var cam_up: Vector3 = back_dir.cross(cam_right).normalized()
		var off_x: float = COMBAT_SHAKE_MAX_OFFSET.x * shake * sin(_combat_trauma_clock * 1.7)
		var off_y: float = COMBAT_SHAKE_MAX_OFFSET.y * shake * sin(_combat_trauma_clock * 2.3)
		var shake_vec: Vector3 = cam_right * off_x + cam_up * off_y
		cam_pos += shake_vec
		look_pt += shake_vec * 0.65
		roll_rad = COMBAT_SHAKE_MAX_ROLL_RAD * shake * sin(_combat_trauma_clock * 1.1)

	player_cam.fov = final_fov
	player_cam.near = R32_CAM_NEAR_CLOSE if (_cinema_cam_active or _is_interior_space() or _camera_mode == "free_3d") else R32_CAM_NEAR_EXT_OVERHEAD
	_set_n3d_pos(player_cam, cam_pos)
	if player_cam.is_inside_tree():
		player_cam.look_at(look_pt, Vector3.UP)
	else:
		var look_dir: Vector3 = look_pt - cam_pos
		if look_dir.length_squared() > 0.0001:
			player_cam.basis = Basis.looking_at(look_dir.normalized(), Vector3.UP)
	if absf(roll_rad) > 0.0001:
		player_cam.rotate_object_local(Vector3.FORWARD, roll_rad)

	_apply_overhead_sprite_scale(final_pitch, maxf(_sprite_comp_blend, cb_smooth))
	if _lighting_rig != null and _lighting_rig.has_method("sync_sky_camera_dir"):
		_lighting_rig.call("sync_sky_camera_dir", cam_pos, look_pt)
