extends Node
class_name BattleCameraDirector

## Original Morningwind Hamlet Battle Camera Director
## Drives opening sweep (skippable), subtle attack push-ins, hero-distinct skill choreography,
## 3-stage Limit Break sequence, victory party framing, and non-drifting post-offset screen shake.

signal move_finished

const DEFAULT_HOME_POS := Vector3(0.0, 2.85, 11.25)
const DEFAULT_HOME_LOOK := Vector3(0.0, 0.10, 0.25)
const DEFAULT_HOME_FOV := 44.5

var _cam: Camera3D = null
var _home_pos: Vector3 = DEFAULT_HOME_POS
var _home_look: Vector3 = DEFAULT_HOME_LOOK
var _home_fov: float = DEFAULT_HOME_FOV

var _base_pos: Vector3 = DEFAULT_HOME_POS
var _base_look: Vector3 = DEFAULT_HOME_LOOK
var _base_fov: float = DEFAULT_HOME_FOV

var _active_tween: Tween = null
var _opening_playing: bool = false
var _camera_dirty: bool = false

# Real-clock shake state (applies as post-offset without altering _base_pos/_base_look)
var _shake_active: bool = false
var _shake_intensity: float = 0.0
var _shake_start_usec: int = 0
var _shake_end_usec: int = 0
var _shake_seed: float = 0.0


func _process(_delta: float) -> void:
	if _cam == null or not is_instance_valid(_cam):
		return

	var shake_off := Vector2.ZERO
	if _shake_active:
		var now_usec := Time.get_ticks_usec()
		if now_usec >= _shake_end_usec:
			_shake_active = false
			_shake_intensity = 0.0
			_camera_dirty = true
		else:
			var total_us := float(maxi(1, _shake_end_usec - _shake_start_usec))
			var t := clampf(float(now_usec - _shake_start_usec) / total_us, 0.0, 1.0)
			var decay := (1.0 - t) * (1.0 - t)
			var elapsed_s := float(now_usec - _shake_start_usec) * 0.000001
			var amp := _shake_intensity * decay
			shake_off.x = (sin(elapsed_s * 54.0 + _shake_seed) + 0.5 * cos(elapsed_s * 91.0)) * amp * 0.68
			shake_off.y = (cos(elapsed_s * 62.0 + _shake_seed * 1.7) + 0.45 * sin(elapsed_s * 107.0)) * amp * 0.68
			_camera_dirty = true

	var tween_running := (_active_tween != null and _active_tween.is_valid() and _active_tween.is_running())
	if _camera_dirty or tween_running or _opening_playing or _shake_active:
		_apply_camera_state(shake_off)
		if not tween_running and not _opening_playing and not _shake_active:
			_camera_dirty = false


## Initializes the camera director with the scene Camera3D and home framing (which keeps units above 1.25x bottom HUD).
func setup(cam: Camera3D, home_pos: Vector3 = DEFAULT_HOME_POS, home_look: Vector3 = DEFAULT_HOME_LOOK, home_fov: float = DEFAULT_HOME_FOV) -> void:
	_cam = cam
	_home_pos = home_pos
	_home_look = home_look
	_home_fov = home_fov
	_base_pos = _home_pos
	_base_look = _home_look
	_base_fov = _home_fov
	_opening_playing = false
	_kill_active_tween()
	_apply_camera_state(Vector2.ZERO)
	_camera_dirty = false


## Sweeps gracefully from the left enemy flank across the center meadow to the right ally heroes, then settles at home.
func play_opening_sweep(duration_sec: float = 2.5) -> void:
	if _cam == null or not is_instance_valid(_cam):
		return
	_kill_active_tween()
	_opening_playing = true
	_camera_dirty = true

	var dur := maxf(duration_sec, 0.35)
	_eval_opening_sweep(0.0)
	_apply_camera_state(Vector2.ZERO)

	_active_tween = create_tween()
	_active_tween.tween_method(_eval_opening_sweep, 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_active_tween.finished.connect(func():
		_opening_playing = false
		_base_pos = _home_pos
		_base_look = _home_look
		_base_fov = _home_fov
		_camera_dirty = true
		move_finished.emit()
	)


func _eval_opening_sweep(t: float) -> void:
	var u := clampf(t, 0.0, 1.0)
	# Smooth 4-point Bezier sweep: enemy left flank -> meadow center -> hero right flank -> home
	var p0 := Vector3(-5.65, 2.15, 4.75)
	var p1 := Vector3(-1.35, 2.38, 7.35)
	var p2 := Vector3(5.15, 2.28, 6.25)
	var p3 := _home_pos

	var l0 := Vector3(-2.85, 0.88, -0.35)
	var l1 := Vector3(0.45, 0.90, 0.05)
	var l2 := Vector3(3.35, 0.92, 0.20)
	var l3 := _home_look

	_base_pos = _cubic_bezier(p0, p1, p2, p3, u)
	_base_look = _cubic_bezier(l0, l1, l2, l3, u)
	_base_fov = lerpf(44.0, _home_fov, smoothstep(0.45, 1.0, u))


## Immediately cancels the opening sweep and lands at clean battle home framing.
func skip_opening_sweep() -> void:
	if not _opening_playing:
		return
	_kill_active_tween()
	_opening_playing = false
	_base_pos = _home_pos
	_base_look = _home_look
	_base_fov = _home_fov
	_apply_camera_state(Vector2.ZERO)
	_camera_dirty = false
	move_finished.emit()


func is_opening_playing() -> bool:
	return _opening_playing


func is_moving() -> bool:
	return _opening_playing or (_active_tween != null and _active_tween.is_valid() and _active_tween.is_running())


## Subtle push-in & tighter FOV (42 -> 39.2) for normal attacks without losing spatial clarity.
func focus_normal_attack(attacker_pos: Vector3, target_pos: Vector3) -> void:
	var mid := attacker_pos.lerp(target_pos, 0.52) + Vector3(0.0, 0.72, 0.0)
	var focus_pos := _home_pos.lerp(mid + Vector3(0.0, 1.85, 6.45), 0.34)
	var focus_look := _home_look.lerp(mid, 0.65)
	_tween_to(focus_pos, focus_look, 39.2, 0.28, Tween.TRANS_CUBIC, Tween.EASE_OUT)


## Hero-specific skill choreography:
## - Aren: agile side arc across wind slash trajectory
## - Baron: low heroic smash angle emphasizing heavy axe impact
## - Lina: graceful orbit across the right-side hero party
func focus_skill(uid: String, attacker_pos: Vector3, target_pos: Vector3) -> void:
	var mid := attacker_pos.lerp(target_pos, 0.56) + Vector3(0.0, 0.78, 0.0)
	match uid.to_lower():
		"aren":
			var pos := Vector3(mid.x + 1.15, 2.05, 6.15)
			var look := mid + Vector3(-0.35, 0.12, 0.0)
			_tween_to(pos, look, 38.0, 0.32, Tween.TRANS_CUBIC, Tween.EASE_OUT)
		"baron":
			var pos := Vector3(target_pos.x + 3.45, 1.48, 5.15)
			var look := target_pos.lerp(attacker_pos, 0.28) + Vector3(0.0, 0.96, 0.0)
			_tween_to(pos, look, 37.5, 0.34, Tween.TRANS_CUBIC, Tween.EASE_OUT)
		"lina":
			_play_lina_party_orbit(attacker_pos)
		_:
			var pos := _home_pos.lerp(mid + Vector3(0.0, 1.95, 5.85), 0.45)
			_tween_to(pos, mid, 38.5, 0.32, Tween.TRANS_CUBIC, Tween.EASE_OUT)


func _play_lina_party_orbit(caster_pos: Vector3) -> void:
	if _cam == null or not is_instance_valid(_cam):
		return
	_kill_active_tween()
	_opening_playing = false
	_camera_dirty = true

	var start_pos := _base_pos
	var start_look := _base_look
	var start_fov := _base_fov
	var mid_pos := Vector3(1.85, 2.55, 6.45)
	var end_pos := Vector3(5.35, 2.32, 5.55)
	var target_look := Vector3(clampf(caster_pos.x - 0.35, 2.2, 4.4), 0.92, 0.10)

	_active_tween = create_tween()
	_active_tween.tween_method(func(t: float):
		var u := clampf(t, 0.0, 1.0)
		var q0 := start_pos.lerp(mid_pos, u)
		var q1 := mid_pos.lerp(end_pos, u)
		_base_pos = q0.lerp(q1, u)
		_base_look = start_look.lerp(target_look, smoothstep(0.0, 0.65, u))
		_base_fov = lerpf(start_fov, 39.0, smoothstep(0.0, 0.55, u))
	, 0.0, 1.0, 0.68).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_active_tween.finished.connect(func():
		_camera_dirty = true
		move_finished.emit()
	)


## Limit Sequence Stage 1: tight heroic trio close-up before / alongside Limit Break cut-in.
func play_limit_sequence_pre_cutin() -> void:
	_tween_to(Vector3(1.45, 1.72, 4.65), Vector3(3.75, 0.96, 0.05), 36.0, 0.32, Tween.TRANS_CUBIC, Tween.EASE_OUT)


## Limit Sequence Stage 2: curved orbit sweeping from the hero trio across to the enemy side.
func play_limit_sequence_orbit() -> void:
	if _cam == null or not is_instance_valid(_cam):
		return
	_kill_active_tween()
	_opening_playing = false
	_camera_dirty = true

	var p0 := _base_pos
	var p1 := Vector3(-0.35, 2.48, 6.35)
	var p2 := Vector3(-1.35, 2.18, 5.15)
	var l0 := _base_look
	var l1 := Vector3(-0.20, 0.90, -0.05)
	var l2 := Vector3(-3.25, 0.85, -0.10)
	var f0 := _base_fov

	_active_tween = create_tween()
	_active_tween.tween_method(func(t: float):
		var u := clampf(t, 0.0, 1.0)
		_base_pos = p0.lerp(p1, u).lerp(p1.lerp(p2, u), u)
		_base_look = l0.lerp(l1, u).lerp(l1.lerp(l2, u), u)
		_base_fov = lerpf(f0, 38.5, u)
	, 0.0, 1.0, 0.46).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_active_tween.finished.connect(func():
		_camera_dirty = true
		move_finished.emit()
	)


## Limit Sequence Stage 3: dramatic wide pull-back framing the full enemy impact + Morningwind burst.
func play_limit_sequence_impact_wide() -> void:
	_tween_to(Vector3(-0.45, 3.25, 10.65), Vector3(-0.85, 0.62, -0.10), 46.5, 0.26, Tween.TRANS_EXPO, Tween.EASE_OUT)


## Frames the right-side hero trio cleanly at a 3/4 heroic front angle for victory poses.
func focus_victory_party(allies_center: Vector3) -> void:
	var pos := allies_center + Vector3(-4.20, 1.85, 4.65)
	var look := allies_center + Vector3(0.0, 0.90, -0.10)
	_tween_to(pos, look, 38.0, 0.62, Tween.TRANS_CUBIC, Tween.EASE_OUT)


## Smoothly returns to the home battle framing (or snaps immediately when duration_sec <= 0.001).
func return_home(duration_sec: float = 0.35) -> void:
	if duration_sec <= 0.001:
		_kill_active_tween()
		_opening_playing = false
		_base_pos = _home_pos
		_base_look = _home_look
		_base_fov = _home_fov
		_apply_camera_state(Vector2.ZERO)
		_camera_dirty = false
		move_finished.emit()
		return
	_tween_to(_home_pos, _home_look, _home_fov, duration_sec, Tween.TRANS_CUBIC, Tween.EASE_OUT)


## Applies non-drifting post-offset screen shake in real wall-clock time without corrupting base camera transform.
func trigger_shake(intensity_m: float = 0.16, duration_sec: float = 0.32) -> void:
	var dur := clampf(duration_sec, 0.04, 1.2)
	var inten := clampf(intensity_m, 0.01, 0.85)
	var now_usec := Time.get_ticks_usec()
	_shake_active = true
	_shake_intensity = maxf(_shake_intensity, inten)
	_shake_start_usec = now_usec
	_shake_end_usec = maxi(_shake_end_usec, now_usec + int(round(dur * 1_000_000.0)))
	_shake_seed = fmod(float(now_usec) * 0.001, 100.0)
	_camera_dirty = true


func _tween_to(target_pos: Vector3, target_look: Vector3, target_fov: float, duration_sec: float, trans: Tween.TransitionType, ease_type: Tween.EaseType) -> void:
	if _cam == null or not is_instance_valid(_cam):
		return
	_kill_active_tween()
	_opening_playing = false
	_camera_dirty = true

	var dur := maxf(duration_sec, 0.05)
	_active_tween = create_tween()
	_active_tween.set_trans(trans).set_ease(ease_type)
	_active_tween.tween_property(self, "_base_pos", target_pos, dur)
	_active_tween.parallel().tween_property(self, "_base_look", target_look, dur)
	_active_tween.parallel().tween_property(self, "_base_fov", target_fov, dur)
	_active_tween.finished.connect(func():
		_camera_dirty = true
		move_finished.emit()
	)


func _kill_active_tween() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = null


func _apply_camera_state(shake_off: Vector2) -> void:
	if _cam == null or not is_instance_valid(_cam):
		return
	_cam.fov = _base_fov
	_cam.global_position = _base_pos
	if (_base_look - _base_pos).length_squared() > 0.0001:
		_cam.look_at(_base_look, Vector3.UP)
	if shake_off.length_squared() > 0.000001:
		_cam.global_position += _cam.global_basis.x * shake_off.x + _cam.global_basis.y * shake_off.y


func _cubic_bezier(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var inv := 1.0 - t
	return (inv * inv * inv) * p0 + (3.0 * inv * inv * t) * p1 + (3.0 * inv * t * t) * p2 + (t * t * t) * p3
