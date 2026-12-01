extends Node2D
class_name PaperPuppet2D

## Plan A 2D Paper Puppet Character/Monster Node
## Origin (0, 0) strictly represents the grounded foot contact center.

signal attack_hit_peak

const PAPER_SPRITE_SHADER_PATH := "res://shaders/paper_sprite_2d.gdshader"

static var _tex_cache: Dictionary = {}
static var _bbox_cache: Dictionary = {}
static var _paper_shader: Shader = null

var actor_id: String = ""
var visual_height_px: float = 256.0
var visual_width_px: float = 132.0
var facing_right: bool = true
var sprite_faces_right_natively: bool = true

var _shadow_poly: Polygon2D = null
var _pivot: Node2D = null
var _sprite: Sprite2D = null
var _sprite_mat: ShaderMaterial = null

var _flip_scale_x: float = 1.0
var _is_moving: bool = false
var _is_running: bool = false
var _move_blend: float = 0.0
var _stride_phase: float = 0.0
var _breath_phase: float = 0.0
var _guarding: bool = false
var _dissolve_amount: float = 0.0
var _action_override: bool = false

var _action_offset: Vector2 = Vector2.ZERO
var _action_rot_deg: float = 0.0
var _action_scale: Vector2 = Vector2.ONE
var _guard_offset_y: float = 0.0
var _guard_scale: Vector2 = Vector2.ONE

var _flip_tween: Tween = null
var _action_tween: Tween = null
var _flash_tween: Tween = null
var _guard_tween: Tween = null
var _dissolve_tween: Tween = null


func _init() -> void:
	_ensure_nodes()


func _ready() -> void:
	_ensure_nodes()
	_breath_phase = float(abs(actor_id.hash()) % 628) * 0.01
	_apply_transform_state(0.0)


func _ensure_nodes() -> void:
	if _shadow_poly == null:
		_shadow_poly = get_node_or_null("ShadowPolygon") as Polygon2D
	if _shadow_poly == null:
		_shadow_poly = Polygon2D.new()
		_shadow_poly.name = "ShadowPolygon"
		_shadow_poly.color = Color.WHITE
		add_child(_shadow_poly)
		_rebuild_shadow_ellipse()

	if _pivot == null:
		_pivot = get_node_or_null("Pivot") as Node2D
	if _pivot == null:
		_pivot = Node2D.new()
		_pivot.name = "Pivot"
		add_child(_pivot)

	if _sprite == null:
		_sprite = _pivot.get_node_or_null("Sprite") as Sprite2D
	if _sprite == null:
		_sprite = Sprite2D.new()
		_sprite.name = "Sprite"
		_sprite.centered = false
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_pivot.add_child(_sprite)

	_ensure_shader_material()


func _ensure_shader_material() -> void:
	if _sprite == null:
		return
	if _sprite_mat != null:
		if _sprite.material != _sprite_mat:
			_sprite.material = _sprite_mat
		return
	if _paper_shader == null:
		if ResourceLoader.exists(PAPER_SPRITE_SHADER_PATH):
			_paper_shader = ResourceLoader.load(PAPER_SPRITE_SHADER_PATH) as Shader
	if _paper_shader != null:
		_sprite_mat = ShaderMaterial.new()
		_sprite_mat.shader = _paper_shader
		_sprite_mat.set_shader_parameter("u_outline_color", Color("#FFD970"))
		_sprite_mat.set_shader_parameter("u_outline_width", 0.0)
		_sprite_mat.set_shader_parameter("u_flash_color", Color(1.0, 0.98, 0.90, 1.0))
		_sprite_mat.set_shader_parameter("u_flash_amount", 0.0)
		_sprite_mat.set_shader_parameter("u_dissolve", 0.0)
		_sprite_mat.set_shader_parameter("u_dissolve_edge_color", Color("#5EE6B5"))
		_sprite.material = _sprite_mat


func _rebuild_shadow_ellipse() -> void:
	if _shadow_poly == null:
		return
	var rx := clampf(visual_width_px * 0.44, 38.0, 96.0)
	var ry := clampf(rx * 0.26, 12.0, 26.0)
	var segs := 24
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var polys: Array = []

	var center_col := Color(0.22, 0.14, 0.10, 0.36)
	var mid_col := Color(0.22, 0.14, 0.10, 0.22)
	var edge_col := Color(0.22, 0.14, 0.10, 0.0)

	pts.append(Vector2.ZERO)
	cols.append(center_col)

	for i in range(segs):
		var a := float(i) * TAU / float(segs)
		pts.append(Vector2(cos(a) * rx * 0.56, sin(a) * ry * 0.56))
		cols.append(mid_col)
	for i in range(segs):
		var a := float(i) * TAU / float(segs)
		pts.append(Vector2(cos(a) * rx, sin(a) * ry))
		cols.append(edge_col)

	for i in range(segs):
		var next_i := (i + 1) % segs
		var inner_a := 1 + i
		var inner_b := 1 + next_i
		var outer_a := 1 + segs + i
		var outer_b := 1 + segs + next_i
		polys.append(PackedInt32Array([0, inner_a, inner_b]))
		polys.append(PackedInt32Array([inner_a, outer_a, outer_b, inner_b]))

	_shadow_poly.polygon = pts
	_shadow_poly.vertex_colors = cols
	_shadow_poly.polygons = polys


func setup_puppet(p_actor_id: String, tex_path: String, target_height_px: float = 258.0, native_faces_right: bool = true) -> void:
	_ensure_nodes()
	actor_id = p_actor_id
	visual_height_px = maxf(16.0, target_height_px)
	sprite_faces_right_natively = native_faces_right
	_breath_phase = float(abs(actor_id.hash()) % 628) * 0.01

	var loaded := _load_texture_and_bbox(tex_path)
	var tex: Texture2D = loaded.get("texture") as Texture2D
	var bbox: Rect2i = loaded.get("bbox", Rect2i())

	if tex == null:
		push_warning("[PaperPuppet2D] Failed to load texture '%s' for actor '%s'; using fallback silhouette." % [tex_path, p_actor_id])
		tex = _build_fallback_texture(p_actor_id)
		bbox = Rect2i(0, 0, tex.get_width(), tex.get_height())

	_sprite.texture = tex
	var bbox_w := float(maxi(bbox.size.x, 1))
	var bbox_h := float(maxi(bbox.size.y, 1))
	var scale_f := visual_height_px / bbox_h

	_sprite.centered = false
	_sprite.scale = Vector2(scale_f, scale_f)
	_sprite.offset = Vector2(
		-0.5 * float(bbox.position.x + bbox.end.x),
		-float(bbox.end.y)
	)

	visual_width_px = maxf(24.0, bbox_w * scale_f)
	_rebuild_shadow_ellipse()

	_dissolve_amount = 0.0
	if _sprite_mat != null:
		_sprite_mat.set_shader_parameter("u_dissolve", 0.0)
		_sprite_mat.set_shader_parameter("u_outline_width", 0.0)
		_sprite_mat.set_shader_parameter("u_flash_amount", 0.0)
	visible = true
	modulate = Color.WHITE

	set_facing_right(facing_right, true)


func _load_texture_and_bbox(tex_path: String) -> Dictionary:
	if tex_path.is_empty():
		return {}

	var tex: Texture2D = null
	if _tex_cache.has(tex_path):
		tex = _tex_cache[tex_path] as Texture2D

	var abs_path := ProjectSettings.globalize_path(tex_path)
	var img: Image = null

	if tex == null:
		if ResourceLoader.exists(tex_path):
			tex = ResourceLoader.load(tex_path) as Texture2D
		if tex == null:
			var disk_path := abs_path if FileAccess.file_exists(abs_path) else (tex_path if FileAccess.file_exists(tex_path) else "")
			if not disk_path.is_empty():
				img = Image.load_from_file(disk_path)
				if img != null and not img.is_empty():
					tex = ImageTexture.create_from_image(img)
		if tex != null:
			_tex_cache[tex_path] = tex

	if tex == null:
		return {}

	if _bbox_cache.has(tex_path):
		return {"texture": tex, "bbox": _bbox_cache[tex_path]}

	if img == null:
		img = tex.get_image()
		if (img == null or img.is_empty() or img.is_compressed()) and FileAccess.file_exists(abs_path):
			img = Image.load_from_file(abs_path)

	var bbox := Rect2i(0, 0, tex.get_width(), tex.get_height())
	if img != null and not img.is_empty():
		if img.is_compressed():
			img.decompress()
		bbox = _scan_alpha_bbox(img)
	_bbox_cache[tex_path] = bbox
	return {"texture": tex, "bbox": bbox}


static func _scan_alpha_bbox(img: Image) -> Rect2i:
	var w := img.get_width()
	var h := img.get_height()
	if w <= 0 or h <= 0:
		return Rect2i(0, 0, 1, 1)

	var used := img.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		return Rect2i(0, 0, w, h)

	const ALPHA_THRESH := 0.08
	var min_y := used.position.y
	var max_y := used.end.y - 1
	var min_x := used.position.x
	var max_x := used.end.x - 1

	while min_y <= max_y:
		var found := false
		for x in range(min_x, max_x + 1):
			if img.get_pixel(x, min_y).a >= ALPHA_THRESH:
				found = true
				break
		if found:
			break
		min_y += 1

	while max_y >= min_y:
		var found := false
		for x in range(min_x, max_x + 1):
			if img.get_pixel(x, max_y).a >= ALPHA_THRESH:
				found = true
				break
		if found:
			break
		max_y -= 1

	if min_y > max_y:
		return used

	while min_x <= max_x:
		var found := false
		for y in range(min_y, max_y + 1):
			if img.get_pixel(min_x, y).a >= ALPHA_THRESH:
				found = true
				break
		if found:
			break
		min_x += 1

	while max_x >= min_x:
		var found := false
		for y in range(min_y, max_y + 1):
			if img.get_pixel(max_x, y).a >= ALPHA_THRESH:
				found = true
				break
		if found:
			break
		max_x -= 1

	if min_x > max_x:
		return used

	return Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)


static func _build_fallback_texture(p_actor_id: String) -> ImageTexture:
	var col := Color("#5A9B8E")
	if "baron" in p_actor_id:
		col = Color("#6C8E58")
	elif "lina" in p_actor_id:
		col = Color("#E0B866")
	elif "aren" in p_actor_id:
		col = Color("#4678A8")
	elif "mon_" in p_actor_id:
		col = Color("#A85858")
	var img := Image.create(64, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(8, 120):
		for x in range(12, 52):
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func _desired_flip_sign() -> float:
	return 1.0 if (facing_right == sprite_faces_right_natively) else -1.0


func set_facing_right(face_r: bool, instant: bool = false) -> void:
	_ensure_nodes()
	facing_right = face_r
	var target_sx := _desired_flip_sign()

	if instant or not is_inside_tree():
		if _flip_tween != null and _flip_tween.is_valid():
			_flip_tween.kill()
		_flip_scale_x = target_sx
		_apply_transform_state(0.0)
		return

	if is_equal_approx(_flip_scale_x, target_sx):
		return

	if _flip_tween != null and _flip_tween.is_valid():
		_flip_tween.kill()
	var mid_sign := signf(_flip_scale_x)
	if mid_sign == 0.0:
		mid_sign = target_sx
	_flip_tween = create_tween()
	_flip_tween.tween_property(self, "_flip_scale_x", mid_sign * 0.06, 0.045).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_flip_tween.tween_callback(func() -> void: _flip_scale_x = target_sx * 0.06)
	_flip_tween.tween_property(self, "_flip_scale_x", target_sx, 0.045).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func set_move_state(moving: bool, running: bool = false) -> void:
	_is_moving = moving
	_is_running = moving and running


func set_highlighted(active: bool, col: Color = Color("#FFD970")) -> void:
	_ensure_nodes()
	if _sprite_mat == null:
		return
	if active:
		var sc_y := maxf(absf(_sprite.scale.y), 0.16)
		var width_texels := clampf(2.4 / sc_y, 2.8, 7.5)
		_sprite_mat.set_shader_parameter("u_outline_color", col)
		_sprite_mat.set_shader_parameter("u_outline_width", width_texels)
	else:
		_sprite_mat.set_shader_parameter("u_outline_width", 0.0)


func play_lunge_attack(target_global_pos: Vector2, return_sec: float = 0.22) -> void:
	_ensure_nodes()
	if not is_inside_tree():
		attack_hit_peak.emit()
		return

	if _action_tween != null and _action_tween.is_valid():
		_action_tween.kill()

	var orig_facing := facing_right
	var home_pos := global_position
	var dx := target_global_pos.x - home_pos.x
	var face_to_target := (dx >= 0.0) if absf(dx) > 1.0 else orig_facing
	var dir_sign := 1.0 if face_to_target else -1.0
	set_facing_right(face_to_target, true)

	var strike_pos := target_global_pos
	if home_pos.distance_to(target_global_pos) > 36.0:
		var standoff := clampf(visual_width_px * 0.62, 66.0, 114.0)
		strike_pos = target_global_pos + Vector2(-dir_sign * standoff, 0.0)

	_action_override = true

	# 1. Brief wind-up crouch
	var wind_tw := create_tween().set_parallel(true)
	wind_tw.tween_property(self, "_action_offset", Vector2(-dir_sign * 14.0, 4.0), 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	wind_tw.tween_property(self, "_action_rot_deg", -6.5 * dir_sign, 0.06)
	wind_tw.tween_property(self, "_action_scale", Vector2(1.04, 0.94), 0.06)
	await wind_tw.finished
	if not is_inside_tree():
		_action_override = false
		return

	# 2. Rapid dash with 3 short afterimage ghosts
	var ghost_stage := 0
	var dash_tw := create_tween()
	dash_tw.tween_method(
		func(t: float) -> void:
			global_position = home_pos.lerp(strike_pos, t)
			_action_offset = Vector2(0.0, -sin(t * PI) * 22.0)
			_action_rot_deg = lerpf(-5.0 * dir_sign, 9.0 * dir_sign, t)
			_action_scale = Vector2(lerpf(1.06, 1.02, t), lerpf(0.95, 1.03, t))
			if ghost_stage == 0 and t >= 0.22:
				ghost_stage = 1
				_spawn_afterimage_ghost()
			elif ghost_stage == 1 and t >= 0.48:
				ghost_stage = 2
				_spawn_afterimage_ghost()
			elif ghost_stage == 2 and t >= 0.74:
				ghost_stage = 3
				_spawn_afterimage_ghost(),
		0.0,
		1.0,
		0.15
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await dash_tw.finished
	if not is_inside_tree():
		_action_override = false
		return

	_action_offset = Vector2.ZERO
	_action_rot_deg = 9.0 * dir_sign
	_action_scale = Vector2(1.06, 0.96)
	attack_hit_peak.emit()

	await get_tree().create_timer(0.08).timeout
	if not is_inside_tree():
		_action_override = false
		return

	# 3. Return cleanly to home position
	var ret_dur := maxf(0.10, return_sec)
	var start_scale := _action_scale
	var back_tw := create_tween()
	back_tw.tween_method(
		func(t: float) -> void:
			global_position = strike_pos.lerp(home_pos, t)
			_action_offset = Vector2(0.0, -sin(t * PI) * 12.0)
			_action_rot_deg = lerpf(9.0 * dir_sign, 0.0, t)
			_action_scale = start_scale.lerp(Vector2.ONE, t),
		0.0,
		1.0,
		ret_dur
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	await back_tw.finished

	global_position = home_pos
	_action_offset = Vector2.ZERO
	_action_rot_deg = 0.0
	_action_scale = Vector2.ONE
	_action_override = false
	set_facing_right(orig_facing, true)


func _spawn_afterimage_ghost() -> void:
	if not is_inside_tree() or _sprite == null or _sprite.texture == null:
		return
	var host := get_parent()
	if host == null:
		return
	var ghost := Sprite2D.new()
	ghost.texture = _sprite.texture
	ghost.centered = _sprite.centered
	ghost.offset = _sprite.offset
	ghost.texture_filter = _sprite.texture_filter
	ghost.global_transform = _sprite.global_transform
	ghost.z_index = z_index
	ghost.modulate = Color(0.56, 0.92, 0.85, 0.44)
	host.add_child(ghost)
	host.move_child(ghost, 0)

	var tw := ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(ghost.queue_free)


func play_cast_motion(accent_col: Color = Color("#5EE6B5")) -> void:
	_ensure_nodes()
	if not is_inside_tree():
		return
	if _action_tween != null and _action_tween.is_valid():
		_action_tween.kill()

	_action_override = true
	_trigger_shader_flash(accent_col, 0.46, 0.36)

	var dir_sign := 1.0 if facing_right else -1.0
	_action_tween = create_tween()
	_action_tween.set_parallel(true)
	_action_tween.tween_property(self, "_action_offset", Vector2(0.0, -18.0), 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_action_tween.tween_property(self, "_action_rot_deg", -4.5 * dir_sign, 0.16)
	_action_tween.tween_property(self, "_action_scale", Vector2(0.96, 1.07), 0.16)
	_action_tween.chain().set_parallel(true)
	_action_tween.tween_property(self, "_action_offset", Vector2.ZERO, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_action_tween.tween_property(self, "_action_rot_deg", 0.0, 0.24)
	_action_tween.tween_property(self, "_action_scale", Vector2.ONE, 0.24)
	await _action_tween.finished

	_action_offset = Vector2.ZERO
	_action_rot_deg = 0.0
	_action_scale = Vector2.ONE
	_action_override = false


func play_hurt_recoil(dir_x: float = 1.0) -> void:
	_ensure_nodes()
	if not is_inside_tree():
		return
	if _action_tween != null and _action_tween.is_valid():
		_action_tween.kill()

	var k_sign := signf(dir_x)
	if is_zero_approx(k_sign):
		k_sign = -1.0 if facing_right else 1.0

	_action_override = true
	var flash_col := Color("#FFD970") if _guarding else Color(1.0, 0.98, 0.90, 1.0)
	_trigger_shader_flash(flash_col, 0.92, 0.20)

	_action_offset = Vector2(k_sign * 16.0, -5.0)
	_action_rot_deg = k_sign * 8.5
	_action_scale = Vector2(0.95, 1.05)

	_action_tween = create_tween()
	_action_tween.set_parallel(true)
	_action_tween.tween_property(self, "_action_offset", Vector2(-k_sign * 4.0, 0.0), 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_action_tween.tween_property(self, "_action_rot_deg", -k_sign * 2.5, 0.11)
	_action_tween.tween_property(self, "_action_scale", Vector2(1.03, 0.97), 0.11)
	_action_tween.chain().set_parallel(true)
	_action_tween.tween_property(self, "_action_offset", Vector2.ZERO, 0.13).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_action_tween.tween_property(self, "_action_rot_deg", 0.0, 0.13)
	_action_tween.tween_property(self, "_action_scale", Vector2.ONE, 0.13)
	await _action_tween.finished

	_action_offset = Vector2.ZERO
	_action_rot_deg = 0.0
	_action_scale = Vector2.ONE
	_action_override = false


func play_guard_stance(active: bool) -> void:
	_ensure_nodes()
	_guarding = active
	if active:
		_trigger_shader_flash(Color("#FFD970"), 0.65, 0.24)
	if not is_inside_tree():
		_guard_offset_y = 6.0 if active else 0.0
		_guard_scale = Vector2(1.05, 0.94) if active else Vector2.ONE
		return

	if _guard_tween != null and _guard_tween.is_valid():
		_guard_tween.kill()
	_guard_tween = create_tween().set_parallel(true)
	_guard_tween.tween_property(self, "_guard_offset_y", 6.0 if active else 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_guard_tween.tween_property(self, "_guard_scale", Vector2(1.05, 0.94) if active else Vector2.ONE, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func play_victory_pose() -> void:
	_ensure_nodes()
	if not is_inside_tree():
		return
	if _action_tween != null and _action_tween.is_valid():
		_action_tween.kill()

	_action_override = true
	_trigger_shader_flash(Color("#FFE896"), 0.36, 0.30)

	var dir_sign := 1.0 if facing_right else -1.0
	_action_tween = create_tween()
	_action_tween.set_parallel(true)
	_action_tween.tween_property(self, "_action_offset", Vector2(0.0, -34.0), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_action_tween.tween_property(self, "_action_rot_deg", -4.0 * dir_sign, 0.16)
	_action_tween.tween_property(self, "_action_scale", Vector2(1.04, 1.07), 0.16)
	_action_tween.chain().set_parallel(true)
	_action_tween.tween_property(self, "_action_offset", Vector2.ZERO, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_action_tween.tween_property(self, "_action_rot_deg", 2.0 * dir_sign, 0.15)
	_action_tween.tween_property(self, "_action_scale", Vector2(1.03, 0.95), 0.15)
	_action_tween.chain().set_parallel(true)
	_action_tween.tween_property(self, "_action_offset", Vector2(0.0, -16.0), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_action_tween.tween_property(self, "_action_rot_deg", 0.0, 0.12)
	_action_tween.tween_property(self, "_action_scale", Vector2.ONE, 0.12)
	_action_tween.chain().tween_property(self, "_action_offset", Vector2.ZERO, 0.12).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	await _action_tween.finished

	_action_offset = Vector2.ZERO
	_action_rot_deg = 0.0
	_action_scale = Vector2.ONE
	_action_override = false


func play_dissolve_death(duration: float = 0.52) -> void:
	_ensure_nodes()
	set_highlighted(false)
	_is_moving = false
	_guarding = false

	if not is_inside_tree() or _sprite_mat == null:
		visible = false
		return

	if _dissolve_tween != null and _dissolve_tween.is_valid():
		_dissolve_tween.kill()

	_sprite_mat.set_shader_parameter("u_dissolve_edge_color", Color("#5EE6B5"))
	var dur := maxf(0.14, duration)
	_dissolve_tween = create_tween()
	_dissolve_tween.tween_method(
		func(p: float) -> void:
			_dissolve_amount = p
			if _sprite_mat != null:
				_sprite_mat.set_shader_parameter("u_dissolve", p)
			_action_offset = Vector2(0.0, -10.0 * p),
		0.0,
		1.0,
		dur
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await _dissolve_tween.finished
	visible = false


func _trigger_shader_flash(col: Color, peak_amt: float, fade_sec: float) -> void:
	if _sprite_mat == null:
		return
	_sprite_mat.set_shader_parameter("u_flash_color", col)
	_sprite_mat.set_shader_parameter("u_flash_amount", clampf(peak_amt, 0.0, 1.0))
	if not is_inside_tree():
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_tween = create_tween()
	_flash_tween.tween_method(
		func(a: float) -> void:
			if _sprite_mat != null:
				_sprite_mat.set_shader_parameter("u_flash_amount", a),
		clampf(peak_amt, 0.0, 1.0),
		0.0,
		maxf(0.05, fade_sec)
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func get_head_global_pos() -> Vector2:
	return global_position + Vector2(0.0, -visual_height_px - 12.0)


func get_center_global_pos() -> Vector2:
	return global_position + Vector2(0.0, -visual_height_px * 0.52)


func _process(delta: float) -> void:
	_apply_transform_state(delta)


func _apply_transform_state(delta: float) -> void:
	if _pivot == null:
		return

	var target_blend := 1.0 if (_is_moving and not _action_override) else 0.0
	if delta > 0.0:
		_move_blend = move_toward(_move_blend, target_blend, delta * 12.0)
	else:
		_move_blend = target_blend

	var hop_y := 0.0
	var move_rot_deg := 0.0
	var breath_sx := 1.0
	var breath_sy := 1.0

	if not _action_override:
		if _move_blend > 0.001:
			var stride_hz := 10.6 if _is_running else 7.4
			_stride_phase += delta * stride_hz
			var hop_amp := 10.5 if _is_running else 7.0
			hop_y = -absf(sin(_stride_phase)) * hop_amp * _move_blend
			var dir_sign := 1.0 if facing_right else -1.0
			var lean_base := (4.2 if _is_running else 3.2) * dir_sign
			var sway_deg := cos(_stride_phase) * (1.6 if _is_running else 1.2)
			move_rot_deg = (lean_base + sway_deg) * _move_blend
			var step_squash := cos(_stride_phase * 2.0) * 0.022 * _move_blend
			breath_sx += step_squash
			breath_sy -= step_squash

		var idle_w := 1.0 - _move_blend
		if idle_w > 0.001:
			_breath_phase += delta * 2.35
			var b := sin(_breath_phase)
			breath_sy += 0.015 * b * idle_w
			breath_sx -= 0.008 * b * idle_w
			move_rot_deg += 0.45 * sin(_breath_phase * 0.5) * idle_w

	var guard_y := 0.0 if _action_override else _guard_offset_y
	var guard_sc := Vector2.ONE if _action_override else _guard_scale

	_pivot.position = Vector2(0.0, hop_y + guard_y) + _action_offset
	_pivot.rotation_degrees = move_rot_deg + _action_rot_deg
	_pivot.scale = Vector2(
		_flip_scale_x * breath_sx * _action_scale.x * guard_sc.x,
		breath_sy * _action_scale.y * guard_sc.y
	)

	if _shadow_poly != null:
		var lift := maxf(0.0, -_pivot.position.y)
		var lift_t := clampf(lift / 110.0, 0.0, 1.0)
		_shadow_poly.scale = Vector2.ONE * lerpf(1.0, 0.66, lift_t)
		_shadow_poly.modulate.a = lerpf(1.0, 0.42, lift_t) * (1.0 - _dissolve_amount)
