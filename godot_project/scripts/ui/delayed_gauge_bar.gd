extends Control
class_name DelayedGaugeBar

## Round 5 Nine-Slice Gauge Bar with authentic delayed-damage trailing bar (HP/MP)
## plus nested LimitGaugeBar with diagonal shimmer shader and pulsing sun emblem.

enum Mode { HP, MP }

const TRACK_TEX_PATH := "res://assets/ui_round5/kit/bar_track_9slice.png"
const HP_FILL_TEX_PATH := "res://assets/ui_round5/kit/bar_hp_fill_9slice.png"
const HP_DELAY_TEX_PATH := "res://assets/ui_round5/kit/bar_hp_delay_fill_9slice.png"
const MP_FILL_TEX_PATH := "res://assets/ui_round5/kit/bar_mp_fill_9slice.png"
const LIMIT_TRACK_TEX_PATH := "res://assets/ui_round5/kit/bar_limit_track_9slice.png"
const LIMIT_FILL_TEX_PATH := "res://assets/ui_round5/kit/bar_limit_fill_9slice.png"
const LIMIT_SHIMMER_SHADER_PATH := "res://shaders/ui_limit_shimmer.gdshader"

@export var mode: Mode = Mode.HP
@export var max_value: float = 100.0
@export var value: float = 100.0
@export var delay_hold_sec: float = 0.22
@export var delay_tween_sec: float = 0.55
@export var heal_tween_sec: float = 0.35
@export var mp_tween_sec: float = 0.28

var _built: bool = false
var _initialized_value: bool = false
var _target_value: float = 100.0
var _main_ratio: float = 1.0
var _delay_ratio: float = 1.0

var _track: NinePatchRect = null
var _delay_clip: Control = null
var _delay_fill: NinePatchRect = null
var _main_clip: Control = null
var _main_fill: NinePatchRect = null
var _active_tween: Tween = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ensure_built()
	_sync_clip_rects()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _built:
		_sync_clip_rects()


func setup(p_mode: Mode, p_max: float, p_val: float) -> void:
	mode = p_mode
	_ensure_built()
	_apply_mode_textures()
	set_value_immediate(p_val, p_max)


func set_value_immediate(new_val: float, new_max: float = -1.0) -> void:
	_ensure_built()
	if new_max > 0.0:
		max_value = new_max
	var safe_max := maxf(max_value, 1.0)
	var clamped := clampf(new_val, 0.0, safe_max)
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
		_active_tween = null
	value = clamped
	_target_value = clamped
	var ratio := clamped / safe_max
	_main_ratio = ratio
	_delay_ratio = ratio
	_initialized_value = true
	if _delay_fill != null:
		_delay_fill.modulate = Color.WHITE
	_sync_clip_rects()


func set_gauge_value(new_val: float, new_max: float = -1.0) -> void:
	_ensure_built()
	if not _initialized_value or not is_inside_tree():
		set_value_immediate(new_val, new_max)
		return
	if new_max > 0.0:
		max_value = new_max
	var safe_max := maxf(max_value, 1.0)
	var clamped := clampf(new_val, 0.0, safe_max)
	var target_ratio := clamped / safe_max
	var prev_target := _target_value
	value = clamped
	_target_value = clamped

	if is_equal_approx(clamped, prev_target) and is_equal_approx(_main_ratio, target_ratio) and (mode == Mode.MP or is_equal_approx(_delay_ratio, target_ratio)):
		return

	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
		_active_tween = null

	if mode == Mode.HP:
		if clamped < prev_target:
			# Damage: green main bar drops immediately; red delayed fill holds bright for ~0.22s then eases down
			_delay_ratio = maxf(_delay_ratio, _main_ratio)
			_main_ratio = target_ratio
			_sync_clip_rects()

			_active_tween = create_tween()
			if _delay_fill != null:
				_delay_fill.modulate = Color(1.25, 1.08, 1.08, 1.0)
				_active_tween.tween_property(_delay_fill, "modulate", Color.WHITE, delay_hold_sec)
			else:
				_active_tween.tween_interval(delay_hold_sec)
			var start_delay := _delay_ratio
			_active_tween.tween_method(
				func(r: float) -> void:
					_delay_ratio = r
					_sync_clip_rects(),
				start_delay,
				target_ratio,
				delay_tween_sec
			).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			# Heal: green main bar and red backing rise smoothly together
			var start_main := _main_ratio
			var start_delay := maxf(_delay_ratio, start_main)
			_active_tween = create_tween()
			_active_tween.tween_method(
				func(t: float) -> void:
					_main_ratio = lerpf(start_main, target_ratio, t)
					_delay_ratio = maxf(_main_ratio, lerpf(start_delay, target_ratio, t))
					_sync_clip_rects(),
				0.0,
				1.0,
				heal_tween_sec
			).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		var start_mp := _main_ratio
		_active_tween = create_tween()
		_active_tween.tween_method(
			func(r: float) -> void:
				_main_ratio = r
				_delay_ratio = r
				_sync_clip_rects(),
			start_mp,
			target_ratio,
			mp_tween_sec
		).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func get_main_ratio() -> float:
	return _main_ratio


func get_delay_ratio() -> float:
	return _delay_ratio


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	if custom_minimum_size.y <= 0.0:
		custom_minimum_size = Vector2(160.0, 24.0)

	_track = NinePatchRect.new()
	_track.name = "BarTrack"
	_track.set_anchors_preset(Control.PRESET_FULL_RECT)
	_track.patch_margin_left = 18
	_track.patch_margin_top = 10
	_track.patch_margin_right = 18
	_track.patch_margin_bottom = 10
	_track.texture = _load_tex(TRACK_TEX_PATH)
	_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_track)

	_delay_clip = Control.new()
	_delay_clip.name = "DelayFillClip"
	_delay_clip.clip_contents = true
	_delay_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_delay_clip)

	_delay_fill = NinePatchRect.new()
	_delay_fill.name = "DelayFill"
	_delay_fill.patch_margin_left = 16
	_delay_fill.patch_margin_top = 8
	_delay_fill.patch_margin_right = 16
	_delay_fill.patch_margin_bottom = 8
	_delay_fill.texture = _load_tex(HP_DELAY_TEX_PATH)
	_delay_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_delay_clip.add_child(_delay_fill)

	_main_clip = Control.new()
	_main_clip.name = "MainFillClip"
	_main_clip.clip_contents = true
	_main_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_main_clip)

	_main_fill = NinePatchRect.new()
	_main_fill.name = "MainFill"
	_main_fill.patch_margin_left = 16
	_main_fill.patch_margin_top = 8
	_main_fill.patch_margin_right = 16
	_main_fill.patch_margin_bottom = 8
	_main_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_clip.add_child(_main_fill)

	_apply_mode_textures()


func _apply_mode_textures() -> void:
	if _main_fill != null:
		_main_fill.texture = _load_tex(HP_FILL_TEX_PATH if mode == Mode.HP else MP_FILL_TEX_PATH)
	if _delay_clip != null:
		_delay_clip.visible = (mode == Mode.HP)


func _sync_clip_rects() -> void:
	if not _built:
		return
	var w := size.x if size.x > 1.0 else custom_minimum_size.x
	var h := size.y if size.y > 1.0 else custom_minimum_size.y
	var pad_x := clampf(roundf(h * 0.22), 5.0, 9.0)
	var pad_y := clampf(roundf(h * 0.16), 3.0, 7.0)
	var inner_w := maxf(4.0, w - pad_x * 2.0)
	var inner_h := maxf(4.0, h - pad_y * 2.0)

	if _delay_clip != null and _delay_fill != null:
		if mode == Mode.HP and _delay_ratio > 0.002:
			_delay_clip.visible = true
			_delay_clip.position = Vector2(pad_x, pad_y)
			_delay_clip.size = Vector2(maxf(2.0, inner_w * clampf(_delay_ratio, 0.0, 1.0)), inner_h)
			_delay_fill.position = Vector2.ZERO
			_delay_fill.size = Vector2(inner_w, inner_h)
		else:
			_delay_clip.visible = false

	if _main_clip != null and _main_fill != null:
		if _main_ratio > 0.002:
			_main_clip.visible = true
			_main_clip.position = Vector2(pad_x, pad_y)
			_main_clip.size = Vector2(maxf(2.0, inner_w * clampf(_main_ratio, 0.0, 1.0)), inner_h)
			_main_fill.position = Vector2.ZERO
			_main_fill.size = Vector2(inner_w, inner_h)
		else:
			_main_clip.visible = false


static func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return ResourceLoader.load(path) as Texture2D
	return null


class LimitGaugeBar extends Control:
	var limit_value: float = 0.0
	var _display_ratio: float = 0.0
	var _initialized: bool = false
	var _built_limit: bool = false
	var _tween: Tween = null

	var _track: NinePatchRect = null
	var _fill_clip: Control = null
	var _fill_rect: NinePatchRect = null
	var _fill_mat: ShaderMaterial = null
	var _sun_cap: TextureRect = null
	var _pct_label: Label = null
	var _ready_banner: Label = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ensure_built_limit()
		_sync_limit_geometry()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED and _built_limit:
			_sync_limit_geometry()

	func _process(_delta: float) -> void:
		if not _built_limit:
			return
		var full_ready := limit_value >= 100.0
		var t := Time.get_ticks_msec() * 0.001
		if _fill_mat != null:
			_fill_mat.set_shader_parameter("is_full", full_ready)
			_fill_mat.set_shader_parameter("fill_ratio", _display_ratio)
		if _sun_cap != null:
			if full_ready:
				var pulse := 0.5 + 0.5 * sin(t * 4.2)
				var sc := 1.0 + 0.085 * pulse
				_sun_cap.scale = Vector2(sc, sc)
				_sun_cap.modulate = Color(1.0 + 0.20 * pulse, 0.96 + 0.14 * pulse, 0.78 + 0.18 * pulse, 1.0)
			else:
				_sun_cap.scale = Vector2.ONE
				_sun_cap.modulate = Color.WHITE
		if _track != null:
			if full_ready:
				var gp := 0.5 + 0.5 * sin(t * 3.8)
				_track.self_modulate = Color(1.0 + 0.12 * gp, 0.98 + 0.08 * gp, 0.90 + 0.08 * gp, 1.0)
			else:
				_track.self_modulate = Color.WHITE
		if _ready_banner != null and _ready_banner.visible:
			var bp := 0.5 + 0.5 * sin(t * 4.6)
			_ready_banner.modulate = Color(1.0, 0.94 + 0.06 * bp, 0.72 + 0.25 * bp, 0.86 + 0.14 * bp)

	func set_limit_immediate(val: float) -> void:
		_ensure_built_limit()
		limit_value = clampf(val, 0.0, 100.0)
		_display_ratio = limit_value / 100.0
		_initialized = true
		if _tween != null and _tween.is_valid():
			_tween.kill()
			_tween = null
		_refresh_labels_and_geometry()

	func set_limit_value(val: float) -> void:
		_ensure_built_limit()
		if not _initialized or not is_inside_tree():
			set_limit_immediate(val)
			return
		var clamped := clampf(val, 0.0, 100.0)
		if is_equal_approx(clamped, limit_value):
			return
		limit_value = clamped
		if _tween != null and _tween.is_valid():
			_tween.kill()
			_tween = null
		var start_r := _display_ratio
		var end_r := clamped / 100.0
		_tween = create_tween()
		_tween.tween_method(
			func(r: float) -> void:
				_display_ratio = r
				_sync_limit_geometry(),
			start_r,
			end_r,
			0.36
		).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_refresh_labels_and_geometry()

	func is_limit_ready() -> bool:
		return limit_value >= 100.0

	func set_fonts(num_font: Font, cn_font: Font) -> void:
		_ensure_built_limit()
		if _pct_label != null and num_font != null:
			_pct_label.add_theme_font_override("font", num_font)
		if _ready_banner != null and cn_font != null:
			_ready_banner.add_theme_font_override("font", cn_font)

	func _ensure_built_limit() -> void:
		if _built_limit:
			return
		_built_limit = true
		if custom_minimum_size.y <= 0.0:
			custom_minimum_size = Vector2(320.0, 68.0)

		var track_tex: Texture2D = ResourceLoader.load(LIMIT_TRACK_TEX_PATH) as Texture2D if ResourceLoader.exists(LIMIT_TRACK_TEX_PATH) else null
		var fill_tex: Texture2D = ResourceLoader.load(LIMIT_FILL_TEX_PATH) as Texture2D if ResourceLoader.exists(LIMIT_FILL_TEX_PATH) else null

		_track = NinePatchRect.new()
		_track.name = "LimitTrack"
		_track.set_anchors_preset(Control.PRESET_FULL_RECT)
		_track.patch_margin_left = 54
		_track.patch_margin_top = 22
		_track.patch_margin_right = 68
		_track.patch_margin_bottom = 22
		_track.texture = track_tex
		_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_track)

		_fill_clip = Control.new()
		_fill_clip.name = "LimitFillClip"
		_fill_clip.clip_contents = true
		_fill_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_fill_clip)

		_fill_rect = NinePatchRect.new()
		_fill_rect.name = "LimitFill"
		_fill_rect.patch_margin_left = 16
		_fill_rect.patch_margin_top = 8
		_fill_rect.patch_margin_right = 16
		_fill_rect.patch_margin_bottom = 8
		_fill_rect.texture = fill_tex
		_fill_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if ResourceLoader.exists(LIMIT_SHIMMER_SHADER_PATH):
			var sh := ResourceLoader.load(LIMIT_SHIMMER_SHADER_PATH) as Shader
			if sh != null:
				_fill_mat = ShaderMaterial.new()
				_fill_mat.shader = sh
				_fill_rect.material = _fill_mat
		_fill_clip.add_child(_fill_rect)

		_sun_cap = TextureRect.new()
		_sun_cap.name = "LimitSunEmblem"
		_sun_cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sun_cap.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_sun_cap.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if track_tex != null:
			var atlas := AtlasTexture.new()
			atlas.atlas = track_tex
			atlas.region = Rect2(258, 0, 68, 68)
			_sun_cap.texture = atlas
		add_child(_sun_cap)

		_pct_label = Label.new()
		_pct_label.name = "LimitPercentLabel"
		_pct_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_pct_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_pct_label.add_theme_font_size_override("font_size", 18)
		_pct_label.add_theme_color_override("font_color", Color("#FFF8E6"))
		_pct_label.add_theme_color_override("font_outline_color", Color("#2A1E1B"))
		_pct_label.add_theme_constant_override("outline_size", 5)
		_pct_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_pct_label)

		_ready_banner = Label.new()
		_ready_banner.name = "LimitReadyHint"
		_ready_banner.text = "★ 极限已满 · 可发动晨风合击！"
		_ready_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_ready_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_ready_banner.add_theme_font_size_override("font_size", 15)
		_ready_banner.add_theme_color_override("font_color", Color("#FFE87A"))
		_ready_banner.add_theme_color_override("font_outline_color", Color("#3A200B"))
		_ready_banner.add_theme_constant_override("outline_size", 5)
		_ready_banner.visible = false
		_ready_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_ready_banner)

		_refresh_labels_and_geometry()

	func _refresh_labels_and_geometry() -> void:
		if _pct_label != null:
			_pct_label.text = "%d%%" % int(round(limit_value))
			_pct_label.add_theme_color_override(
				"font_color",
				Color("#FFE98A") if limit_value >= 100.0 else Color("#FFF8E6")
			)
		if _ready_banner != null:
			_ready_banner.visible = limit_value >= 100.0
		_sync_limit_geometry()

	func _sync_limit_geometry() -> void:
		if not _built_limit:
			return
		var w := size.x if size.x > 1.0 else custom_minimum_size.x
		var h := size.y if size.y > 1.0 else custom_minimum_size.y
		var sy := clampf(h / 68.0, 0.72, 1.5)
		var sun_w := 68.0 * sy
		var left_x := 44.0
		var right_x := maxf(left_x + 24.0, w - 62.0 * sy)
		var inner_w := maxf(16.0, right_x - left_x)
		var top_y := roundf(22.0 * sy)
		var bot_y := roundf(h - 22.0 * sy)
		var inner_h := maxf(10.0, bot_y - top_y)

		if _fill_clip != null and _fill_rect != null:
			if _display_ratio > 0.002:
				_fill_clip.visible = true
				_fill_clip.position = Vector2(left_x, top_y)
				_fill_clip.size = Vector2(maxf(4.0, inner_w * clampf(_display_ratio, 0.0, 1.0)), inner_h)
				_fill_rect.position = Vector2.ZERO
				_fill_rect.size = Vector2(inner_w, inner_h)
			else:
				_fill_clip.visible = false

		if _fill_mat != null:
			_fill_mat.set_shader_parameter("bar_size", Vector2(inner_w, inner_h))

		if _sun_cap != null:
			_sun_cap.position = Vector2(w - sun_w, 0.0)
			_sun_cap.size = Vector2(sun_w, h)
			_sun_cap.pivot_offset = Vector2(sun_w * 0.5, h * 0.5)

		if _pct_label != null:
			_pct_label.position = Vector2(maxf(left_x, right_x - 74.0), top_y - 2.0)
			_pct_label.size = Vector2(66.0, inner_h + 4.0)

		if _ready_banner != null:
			_ready_banner.position = Vector2(left_x, -10.0)
			_ready_banner.size = Vector2(inner_w, 22.0)
