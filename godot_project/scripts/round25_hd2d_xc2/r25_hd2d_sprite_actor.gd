extends Node3D
class_name R25HD2DSpriteActor

## Round 25 HD-2D 3D Character & Critter Sprite Actor.
## Renders crisp nearest-neighbor pixel sprite sheets (6x4 x 96x96 default) via
## r25_hd2d_sprite.gdshader, dynamically picks camera-relative 4-direction row
## (0=Front/Down, 1=Back/Up, 2=Right, 3=Left), runs idle/walk/sprint/jump state
## machine with 3cm hop accent, casts 3D shadow + grounded contact shadow disc,
## and supports optional floating [E] prompt badge & speech bounce.

const ROW_DOWN := 0
const ROW_UP := 1
const ROW_RIGHT := 2
const ROW_LEFT := 3

const WALK_FRAMES: Array[int] = [2, 3, 4, 5]

var char_key: String = "aren"
var facing_dir: Vector3 = Vector3(0.0, 0.0, 1.0)
var motion_state: String = "idle"
var vertical_vel: float = 0.0
var horizontal_speed: float = 0.0
var is_pigeon_mode: bool = false

var _cols: int = 6
var _rows: int = 4
var _cell_px: Vector2i = Vector2i(96, 96)
var _foot_anchor_y_px: float = 92.0
var _pixel_size_m: float = 0.0225
var _base_mesh_y: float = 0.99

var _sprite_mesh: MeshInstance3D = null
var _shadow_disc: MeshInstance3D = null
var _prompt_badge: Label3D = null
var _mat: ShaderMaterial = null

var _anim_timer: float = 0.0
var _walk_cycle_phase: float = 0.0
var _walk_idx: int = 0
var _idle_idx: int = 0
var _dir_hold_timer: float = 0.0
var _cur_row: int = ROW_DOWN
var _cur_col: int = 0
var _cur_flip_h: bool = false

var _interact_highlighted: bool = false
var _badge_bob_t: float = 0.0
var _speech_bounce_t: float = 0.0
var _pigeon_flap_mode: bool = false

static var _shared_shadow_tex: Texture2D = null
static var _shared_shadow_mat: StandardMaterial3D = null


func setup_character(
	key: String,
	tex: Texture2D,
	base_mat: ShaderMaterial,
	opts: Dictionary = {}
) -> void:
	char_key = key
	is_pigeon_mode = false
	_cols = int(opts.get("cols", 6))
	_rows = int(opts.get("rows", 4))
	_cell_px = opts.get("cell_px", Vector2i(96, 96)) as Vector2i
	_foot_anchor_y_px = float(opts.get("foot_anchor_y_px", 92.0))
	_pixel_size_m = float(opts.get("world_pixel_size_m", 0.0225))
	var shadow_radius := float(opts.get("shadow_radius", 0.42))
	var seed_phase := float(abs(key.hash()) % 1000) / 1000.0
	_anim_timer = seed_phase * 0.55
	_idle_idx = int(seed_phase * 2.0) % 2
	_rebuild_visuals(tex, base_mat, shadow_radius, opts)


func setup_pigeon(
	key: String,
	tex: Texture2D,
	base_mat: ShaderMaterial,
	opts: Dictionary = {}
) -> void:
	char_key = key
	is_pigeon_mode = true
	_cols = int(opts.get("cols", 4))
	_rows = int(opts.get("rows", 2))
	_cell_px = opts.get("cell_px", Vector2i(48, 48)) as Vector2i
	_foot_anchor_y_px = float(opts.get("foot_anchor_y_px", 45.0))
	_pixel_size_m = float(opts.get("world_pixel_size_m", 0.0115))
	var shadow_radius := float(opts.get("shadow_radius", 0.19))
	_anim_timer = (float(abs(key.hash()) % 1000) / 1000.0) * 0.4
	_rebuild_visuals(tex, base_mat, shadow_radius, opts)


func _rebuild_visuals(
	tex: Texture2D,
	base_mat: ShaderMaterial,
	shadow_radius: float,
	opts: Dictionary
) -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()

	var quad_w := float(_cell_px.x) * _pixel_size_m
	var quad_h := float(_cell_px.y) * _pixel_size_m
	if tex != null and bool(opts.get("auto_ground_foot", true)):
		var img := tex.get_image()
		if img != null and not img.is_empty():
			var cw := mini(_cell_px.x, img.get_width())
			var ch := mini(_cell_px.y, img.get_height())
			var found_y := -1
			for py in range(ch - 1, -1, -1):
				for px in range(cw):
					if img.get_pixel(px, py).a > 0.5:
						found_y = py + 1
						break
				if found_y >= 0:
					break
			if found_y >= 16:
				_foot_anchor_y_px = float(found_y)
	var foot_margin_px := maxf(0.0, float(_cell_px.y) - _foot_anchor_y_px)
	_base_mesh_y = quad_h * 0.5 - foot_margin_px * _pixel_size_m

	_mat = base_mat.duplicate() as ShaderMaterial
	if tex != null:
		_mat.set_shader_parameter("sprite_tex", tex)
	_mat.set_shader_parameter("hframes", _cols)
	_mat.set_shader_parameter("vframes", _rows)
	_mat.set_shader_parameter("frame_col", 0)
	_mat.set_shader_parameter("frame_row", 0)
	_mat.set_shader_parameter("flip_h", false)
	_mat.set_shader_parameter("billboard_y", bool(opts.get("billboard_y", true)))

	var qm := QuadMesh.new()
	qm.size = Vector2(quad_w, quad_h)

	_sprite_mesh = MeshInstance3D.new()
	_sprite_mesh.name = "SpriteQuad"
	_sprite_mesh.mesh = qm
	_sprite_mesh.material_override = _mat
	_sprite_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_sprite_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_sprite_mesh.position = Vector3(0.0, _base_mesh_y, 0.0)
	add_child(_sprite_mesh)

	_ensure_shared_shadow_resources()
	var pm := PlaneMesh.new()
	pm.size = Vector2(shadow_radius * 2.0, shadow_radius * 2.0)
	_shadow_disc = MeshInstance3D.new()
	_shadow_disc.name = "ContactShadowDisc"
	_shadow_disc.mesh = pm
	_shadow_disc.material_override = _shared_shadow_mat
	_shadow_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow_disc.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_shadow_disc.position = Vector3(0.0, 0.015, 0.0)
	add_child(_shadow_disc)

	if not is_pigeon_mode and bool(opts.get("enable_prompt_badge", true)):
		_prompt_badge = Label3D.new()
		_prompt_badge.name = "PromptBadge"
		_prompt_badge.text = "[E]"
		_prompt_badge.font_size = 24
		_prompt_badge.pixel_size = 0.0105
		_prompt_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_prompt_badge.modulate = Color("#FFE69A")
		_prompt_badge.outline_modulate = Color("#24150B")
		_prompt_badge.outline_size = 8
		_prompt_badge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_prompt_badge.position = Vector3(0.0, quad_h * 0.88 + 0.16, 0.0)
		_prompt_badge.visible = false
		add_child(_prompt_badge)


static func _ensure_shared_shadow_resources() -> void:
	if _shared_shadow_mat != null:
		return
	var sz := 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz - 1) * 0.5
	for y in range(sz):
		for x in range(sz):
			var dx := (float(x) - half) / half
			var dy := (float(y) - half) / half
			var r := sqrt(dx * dx + dy * dy)
			var a := clampf(1.0 - smoothstep(0.18, 0.96, r), 0.0, 1.0)
			img.set_pixel(x, y, Color(0.12, 0.07, 0.04, a * 0.48))
	_shared_shadow_tex = ImageTexture.create_from_image(img)
	_shared_shadow_mat = StandardMaterial3D.new()
	_shared_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shared_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shared_shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_shared_shadow_mat.albedo_texture = _shared_shadow_tex
	_shared_shadow_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_shared_shadow_mat.no_depth_test = false


func set_facing_dir(dir: Vector3) -> void:
	var h := Vector3(dir.x, 0.0, dir.z)
	if h.length_squared() > 0.0001:
		facing_dir = h.normalized()


func set_facing_yaw_deg(yaw_deg: float) -> void:
	var r := deg_to_rad(yaw_deg)
	facing_dir = Vector3(sin(r), 0.0, cos(r)).normalized()


func set_motion_state(state_name: String, vel: Vector3 = Vector3.ZERO) -> void:
	var clean := state_name.strip_edges().to_lower()
	if clean == "run":
		clean = "sprint"
	var was_moving := (motion_state == "walk" or motion_state == "sprint")
	var now_moving := (clean == "walk" or clean == "sprint")
	if clean != motion_state:
		motion_state = clean
		if now_moving and not was_moving:
			# Start smoothly on first stride contact frame without snapping phase mid-walk
			_walk_cycle_phase = 0.0
			_walk_idx = 0
		elif not now_moving and was_moving:
			_anim_timer = 0.0
	vertical_vel = vel.y
	horizontal_speed = Vector2(vel.x, vel.z).length()


func set_pigeon_flapping(flap: bool) -> void:
	_pigeon_flap_mode = flap


func set_interact_highlight(active: bool) -> void:
	_interact_highlighted = active
	if _prompt_badge != null:
		_prompt_badge.visible = active


func trigger_speech_bounce() -> void:
	_speech_bounce_t = 0.28


func set_alpha_fade(alpha: float) -> void:
	var a := clampf(alpha, 0.0, 1.0)
	if _sprite_mesh != null:
		_sprite_mesh.transparency = 1.0 - a
	if _shadow_disc != null:
		_shadow_disc.transparency = 1.0 - a


func get_current_frame_info() -> Dictionary:
	return {
		"char_key": char_key,
		"row": _cur_row,
		"col": _cur_col,
		"flip_h": _cur_flip_h,
		"state": motion_state,
	}


func _process(dt: float) -> void:
	if _mat == null or _sprite_mesh == null:
		return
	var step_dt := clampf(dt, 0.0, 0.1)

	if is_pigeon_mode:
		_update_pigeon_frame(step_dt)
		return

	_update_camera_relative_row(step_dt)
	var hop_offset_y := _update_char_anim(step_dt)

	if _speech_bounce_t > 0.0:
		_speech_bounce_t = maxf(0.0, _speech_bounce_t - step_dt)
		var bt := 1.0 - (_speech_bounce_t / 0.28)
		hop_offset_y += sin(bt * PI) * 0.075

	_sprite_mesh.position.y = _base_mesh_y + hop_offset_y

	if _prompt_badge != null and _interact_highlighted:
		_badge_bob_t += step_dt
		var quad_h := float(_cell_px.y) * _pixel_size_m
		_prompt_badge.position.y = quad_h * 0.88 + 0.16 + sin(_badge_bob_t * 4.5) * 0.035

	_mat.set_shader_parameter("frame_row", _cur_row)
	_mat.set_shader_parameter("frame_col", _cur_col)
	_mat.set_shader_parameter("flip_h", false)


func _update_camera_relative_row(step_dt: float = 0.016) -> void:
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp != null else null
	if cam == null:
		return
	var cb := cam.global_transform.basis
	var cam_fwd := Vector3(-cb.z.x, 0.0, -cb.z.z)
	if cam_fwd.length_squared() < 0.0001:
		cam_fwd = Vector3(0.0, 0.0, -1.0)
	else:
		cam_fwd = cam_fwd.normalized()
	var cam_right := Vector3(cb.x.x, 0.0, cb.x.z)
	if cam_right.length_squared() < 0.0001:
		cam_right = Vector3(1.0, 0.0, 0.0)
	else:
		cam_right = cam_right.normalized()

	var fdir := facing_dir
	if fdir.length_squared() < 0.0001:
		fdir = Vector3(0.0, 0.0, 1.0)
	else:
		fdir = fdir.normalized()

	var dot_fwd := fdir.dot(cam_fwd)
	var dot_right := fdir.dot(cam_right)
	var af := absf(dot_fwd)
	var ar := absf(dot_right)

	# Generous hysteresis (0.16) + 0.09s hold prevents diagonal-walk flicker between front/side rows
	var was_fb := (_cur_row == ROW_DOWN or _cur_row == ROW_UP)
	var pick_fb := (af >= ar - 0.16) if was_fb else (af > ar + 0.16)
	var want_row := (ROW_UP if dot_fwd > 0.0 else ROW_DOWN) if pick_fb else (ROW_RIGHT if dot_right >= 0.0 else ROW_LEFT)

	if _dir_hold_timer > 0.0:
		_dir_hold_timer = maxf(0.0, _dir_hold_timer - step_dt)
	if want_row != _cur_row:
		# Allow immediate switch on clear >0.35 axis change; throttle tiny diagonal jitter
		var clear_margin := absf(af - ar) > 0.35 or ((want_row == ROW_UP and _cur_row == ROW_DOWN) or (want_row == ROW_DOWN and _cur_row == ROW_UP) or (want_row == ROW_LEFT and _cur_row == ROW_RIGHT) or (want_row == ROW_RIGHT and _cur_row == ROW_LEFT))
		if clear_margin or _dir_hold_timer <= 0.0:
			_cur_row = want_row
			_dir_hold_timer = 0.09


func _update_char_anim(step_dt: float) -> float:
	if motion_state == "jump":
		_cur_col = 2 if vertical_vel >= 0.0 else 4
		return 0.0

	if motion_state == "walk" or motion_state == "sprint":
		# Distance-driven Octopath stride cadence: feet match true world travel speed with zero skating!
		var eff_spd := horizontal_speed if horizontal_speed > 0.35 else (9.0 if motion_state == "sprint" else 5.8)
		var meters_per_cycle := 2.90 if motion_state == "sprint" else 2.45
		var cycles_per_sec := clampf(eff_spd / meters_per_cycle, 1.35, 3.25)
		_walk_cycle_phase = fposmod(_walk_cycle_phase + step_dt * cycles_per_sec, 1.0)
		_walk_idx = int(floor(_walk_cycle_phase * 4.0)) % WALK_FRAMES.size()
		_cur_col = WALK_FRAMES[_walk_idx]
		# Two smooth gentle footsteps per full cycle (peaks cleanly on passing poses cols 3 & 5)
		var hop_amp := 0.022 if motion_state == "sprint" else 0.015
		var hop := pow(maxf(0.0, sin(_walk_cycle_phase * TAU * 2.0 - PI * 0.5) * 0.5 + 0.5), 1.35) * hop_amp
		return hop

	# Idle breathing: alternates cols 0 <-> 1 every 0.58s
	_anim_timer += step_dt
	while _anim_timer >= 0.58:
		_anim_timer -= 0.58
		_idle_idx = 1 - _idle_idx
	_cur_col = _idle_idx
	return 0.0


func _update_pigeon_frame(step_dt: float) -> void:
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp != null else null
	if cam != null:
		var cb := cam.global_transform.basis
		var cam_right := Vector3(cb.x.x, 0.0, cb.x.z).normalized()
		_cur_flip_h = facing_dir.dot(cam_right) < 0.0

	var dur := 0.11 if _pigeon_flap_mode else 0.34
	_anim_timer += step_dt
	while _anim_timer >= dur:
		_anim_timer -= dur
		_cur_col = (_cur_col + 1) % maxi(1, _cols)
	_cur_row = 1 if (_pigeon_flap_mode and _rows > 1) else 0

	var hop := absf(sin(_anim_timer / dur * PI)) * (0.04 if _pigeon_flap_mode else 0.01)
	_sprite_mesh.position.y = _base_mesh_y + hop
	_mat.set_shader_parameter("frame_row", _cur_row)
	_mat.set_shader_parameter("frame_col", _cur_col)
	_mat.set_shader_parameter("flip_h", _cur_flip_h)
