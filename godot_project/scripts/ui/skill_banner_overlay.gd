extends Control
class_name SkillBannerOverlay

## Item 8 Skill Banner & Limit Break Cut-in Overlay
## - Normal skills: Design 1 (Morningwind walnut parchment scroll + 5-element ink/badge + true stroke-order calligraphy)
## - Limit Break (晨风合击): Design 2 (Crimson-gold tilted slash ribbon + trio portrait cut-in + 极 seal + gold beveled calligraphy)

const SPRITES_DIR := "res://assets/ui_round5/skill_banners/sprites/"
const CALLIGRAPHY_DIR := "res://assets/ui_round5/skill_banners/calligraphy/"
const CALLIGRAPHY_MANIFEST_PATH := CALLIGRAPHY_DIR + "calligraphy_manifest.json"
const STROKE_SHADER_PATH := "res://shaders/ui_brush_stroke_reveal.gdshader"
const FALLBACK_FONT_PATH := "res://assets/fonts/round5_ui/MaShanZheng-Regular.ttf"
const SFX_SCROLL_PATH := "res://assets/audio/ui_round5/sfx_skill_scroll.ogg"
const SFX_LIMIT_PATH := "res://assets/audio/ui_round5/sfx_limit_burst.ogg"

const SUPPORTED_ELEMENTS := ["wind", "fire", "ice", "lightning", "light"]

const ELEMENT_PALETTES := {
	"wind": {
		"ink_top": Color("#1D2E22"),
		"ink_bottom": Color("#111A14"),
		"outline": Color("#F5ECDA88"),
		"outline_px": 1.6,
		"tip_glow": Color("#5EE6B5EB"),
		"tip_width": 0.052,
		"bevel": 0.22,
		"fallback_ink": Color("#182A1E"),
	},
	"fire": {
		"ink_top": Color("#45150C"),
		"ink_bottom": Color("#260A06"),
		"outline": Color("#FFBD738C"),
		"outline_px": 1.7,
		"tip_glow": Color("#FFA732EB"),
		"tip_width": 0.055,
		"bevel": 0.26,
		"fallback_ink": Color("#3E120A"),
	},
	"ice": {
		"ink_top": Color("#142C45"),
		"ink_bottom": Color("#0B1A2B"),
		"outline": Color("#DDF5FF8C"),
		"outline_px": 1.7,
		"tip_glow": Color("#8CE6FFEB"),
		"tip_width": 0.052,
		"bevel": 0.28,
		"fallback_ink": Color("#13283F"),
	},
	"lightning": {
		"ink_top": Color("#2A1846"),
		"ink_bottom": Color("#170C2A"),
		"outline": Color("#FFF08F8C"),
		"outline_px": 1.8,
		"tip_glow": Color("#FFE655F0"),
		"tip_width": 0.058,
		"bevel": 0.30,
		"fallback_ink": Color("#25153F"),
	},
	"light": {
		"ink_top": Color("#4B310A"),
		"ink_bottom": Color("#2D1C05"),
		"outline": Color("#FFF5C4A0"),
		"outline_px": 1.9,
		"tip_glow": Color("#FFE875F2"),
		"tip_width": 0.055,
		"bevel": 0.36,
		"fallback_ink": Color("#462D08"),
	},
}

const FALLBACK_SKILL_FILES := {
	"烈风斩": "skill_liefengzhan.png",
	"星辉愈疗": "skill_xinghuiyuliao.png",
	"铁卫震击": "skill_tieweizhenji.png",
	"晨风合击": "skill_chenfengheji.png",
	"火焰斩": "skill_huoyanzhan.png",
	"寒冰箭": "skill_hanbingjian.png",
	"雷霆闪": "skill_leitingshan.png",
	"圣光破": "skill_shengguangpo.png",
}

var _tex_cache: Dictionary = {}
var _calligraphy_map: Dictionary = {}
var _stroke_shader: Shader = null
var _fallback_font: Font = null
var _sfx_player: AudioStreamPlayer = null
var _sfx_callback: Callable = Callable()

var _play_token: int = 0
var _active_tweens: Array[Tween] = []
var _time_scale_active: bool = false

# Design 1 (Scroll Banner) Nodes
var _d1_root: Control = null
var _d1_scale_wrap: Control = null
var _d1_strip: TextureRect = null
var _d1_scroll_clip: Control = null
var _d1_scroll_body: NinePatchRect = null
var _d1_calligraphy: TextureRect = null
var _d1_fallback_label: Label = null
var _d1_roller_left: TextureRect = null
var _d1_roller_right: TextureRect = null
var _d1_badge: TextureRect = null
var _d1_stroke_mat: ShaderMaterial = null
var _d1_open_t: float = 0.0

# Design 2 (Limit Cut-in) Nodes
var _d2_root: Control = null
var _d2_dimmer: ColorRect = null
var _d2_speed_lines: _SpeedLinesLayer = null
var _d2_ribbon_pivot: Control = null
var _d2_ribbon: TextureRect = null
var _d2_trio: TextureRect = null
var _d2_title_pivot: Control = null
var _d2_seal: TextureRect = null
var _d2_calligraphy: TextureRect = null
var _d2_stroke_mat: ShaderMaterial = null
var _d2_top_bar: ColorRect = null
var _d2_top_trim: ColorRect = null
var _d2_bot_bar: ColorRect = null
var _d2_bot_trim: ColorRect = null
var _d2_flash: ColorRect = null

const D1_BODY_W := 880.0
const D1_BODY_H := 216.0
const D1_ROLLER_H := 256.0
const D1_ROLLER_L_W := 93.0
const D1_ROLLER_R_W := 91.0
const D1_TEXT_OFFSET_X := 72.0
const D1_TEXT_W := 810.0
const D1_TEXT_H := 222.0


class _SpeedLinesLayer extends Control:
	var line_alpha: float = 0.0
	var _phase: float = 0.0

	func _process(_delta: float) -> void:
		if not visible or line_alpha <= 0.01:
			return
		_phase = float(Time.get_ticks_msec()) * 0.0042
		queue_redraw()

	func _draw() -> void:
		if line_alpha <= 0.01 or size.x < 10.0 or size.y < 10.0:
			return
		var center := Vector2(size.x * 0.62, size.y * 0.50)
		var max_r := size.length() * 0.72
		var count := 42
		for i in range(count):
			var base_ang := float(i) * TAU / float(count)
			var ang := base_ang + sin(_phase * 0.7 + float(i) * 1.9) * 0.012
			var pulse := 0.55 + 0.45 * sin(_phase * 2.2 + float(i) * 2.7)
			var r0 := max_r * (0.20 + 0.14 * fmod(float(i) * 0.37 + _phase * 0.18, 1.0))
			var r1 := max_r * (0.68 + 0.32 * fmod(float(i) * 0.61 + _phase * 0.25, 1.0))
			var col := Color(1.0, 0.90, 0.62, line_alpha * (0.14 + 0.22 * pulse)) if (i % 3 == 0) else Color(1.0, 0.98, 0.92, line_alpha * (0.09 + 0.15 * pulse))
			var dir := Vector2(cos(ang), sin(ang))
			draw_line(center + dir * r0, center + dir * r1, col, 2.2 if (i % 4 == 0) else 1.2, true)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_load_calligraphy_manifest()
	_build_ui()
	resized.connect(_on_resized)
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_signal("ui_scale_changed"):
		if not gs.is_connected("ui_scale_changed", Callable(self, "_on_ui_scale_changed")):
			gs.connect("ui_scale_changed", Callable(self, "_on_ui_scale_changed"))


func _on_ui_scale_changed(_new_scale: float) -> void:
	_layout_all()


func _get_ui_scale() -> float:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.get("ui_scale") != null:
		return clampf(float(gs.get("ui_scale")), 0.8, 1.8)
	return 1.25


func _exit_tree() -> void:
	_restore_time_scale()
	_kill_active_tweens()


func set_sfx_callback(cb: Callable) -> void:
	_sfx_callback = cb


func _load_calligraphy_manifest() -> void:
	_calligraphy_map.clear()
	if FileAccess.file_exists(CALLIGRAPHY_MANIFEST_PATH):
		var f := FileAccess.open(CALLIGRAPHY_MANIFEST_PATH, FileAccess.READ)
		if f != null:
			var raw := f.get_as_text()
			var parsed: Variant = JSON.parse_string(raw)
			if parsed is Dictionary:
				var skills: Variant = (parsed as Dictionary).get("skills", {})
				if skills is Dictionary:
					for k in (skills as Dictionary).keys():
						var entry: Variant = (skills as Dictionary)[k]
						if entry is Dictionary:
							var rp := str((entry as Dictionary).get("godot_res_path", ""))
							if not rp.is_empty():
								_calligraphy_map[str(k)] = rp
	for k in FALLBACK_SKILL_FILES.keys():
		if not _calligraphy_map.has(k):
			_calligraphy_map[k] = CALLIGRAPHY_DIR + str(FALLBACK_SKILL_FILES[k])


func _load_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	if ResourceLoader.exists(path):
		var tex := ResourceLoader.load(path) as Texture2D
		if tex != null:
			_tex_cache[path] = tex
			return tex
	push_warning("[SkillBannerOverlay] Missing texture: " + path)
	return null


func _get_stroke_shader() -> Shader:
	if _stroke_shader == null and ResourceLoader.exists(STROKE_SHADER_PATH):
		_stroke_shader = ResourceLoader.load(STROKE_SHADER_PATH) as Shader
	return _stroke_shader


func _get_fallback_font() -> Font:
	if _fallback_font == null and ResourceLoader.exists(FALLBACK_FONT_PATH):
		_fallback_font = ResourceLoader.load(FALLBACK_FONT_PATH) as Font
	return _fallback_font


func _normalize_element(tag: String) -> String:
	var t := tag.strip_edges().to_lower()
	if t == "earth":
		return "fire"
	if SUPPORTED_ELEMENTS.has(t):
		return t
	return "wind"


func _play_sfx(key: String) -> void:
	if _sfx_callback.is_valid():
		_sfx_callback.call(key)
		return
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.call("play_sfx", key)
		return
	var path := SFX_LIMIT_PATH if key == "limit_burst" else SFX_SCROLL_PATH
	if not ResourceLoader.exists(path):
		push_warning("[SkillBannerOverlay] Missing SFX: " + path)
		return
	if _sfx_player == null:
		_sfx_player = AudioStreamPlayer.new()
		_sfx_player.bus = "Master"
		add_child(_sfx_player)
	var st := ResourceLoader.load(path) as AudioStream
	if st != null:
		_sfx_player.stream = st
		_sfx_player.play()


func _build_ui() -> void:
	# --- Design 1: Morningwind Parchment Scroll + 5 Elements ---
	_d1_root = Control.new()
	_d1_root.name = "Design1ScrollRoot"
	_d1_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_d1_root.visible = false
	add_child(_d1_root)

	_d1_scale_wrap = Control.new()
	_d1_scale_wrap.name = "ScrollScaleWrap"
	_d1_scale_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_d1_root.add_child(_d1_scale_wrap)

	_d1_strip = TextureRect.new()
	_d1_strip.name = "ElementStripAura"
	_d1_strip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_d1_strip.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_d1_strip.size = Vector2(990.0, 344.0)
	_d1_strip.position = Vector2(-495.0, -172.0)
	_d1_strip.pivot_offset = _d1_strip.size * 0.5
	_d1_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_d1_scale_wrap.add_child(_d1_strip)

	_d1_scroll_clip = Control.new()
	_d1_scroll_clip.name = "ScrollClipWindow"
	_d1_scroll_clip.clip_contents = true
	_d1_scroll_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_d1_scale_wrap.add_child(_d1_scroll_clip)

	_d1_scroll_body = NinePatchRect.new()
	_d1_scroll_body.name = "ScrollParchmentBody"
	_d1_scroll_body.texture = _load_tex(SPRITES_DIR + "scroll_body_9slice.png")
	_d1_scroll_body.patch_margin_left = 18
	_d1_scroll_body.patch_margin_top = 22
	_d1_scroll_body.patch_margin_right = 18
	_d1_scroll_body.patch_margin_bottom = 24
	_d1_scroll_body.size = Vector2(D1_BODY_W, D1_BODY_H)
	_d1_scroll_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_d1_scroll_clip.add_child(_d1_scroll_body)

	_d1_calligraphy = TextureRect.new()
	_d1_calligraphy.name = "ScrollCalligraphyTex"
	_d1_calligraphy.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_d1_calligraphy.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_d1_calligraphy.size = Vector2(D1_TEXT_W, D1_TEXT_H)
	_d1_calligraphy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := _get_stroke_shader()
	if sh != null:
		_d1_stroke_mat = ShaderMaterial.new()
		_d1_stroke_mat.shader = sh
		_d1_calligraphy.material = _d1_stroke_mat
	_d1_scroll_clip.add_child(_d1_calligraphy)

	_d1_fallback_label = Label.new()
	_d1_fallback_label.name = "ScrollFallbackCalligraphyLabel"
	_d1_fallback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_d1_fallback_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_d1_fallback_label.size = Vector2(620.0, 148.0)
	var fb_font := _get_fallback_font()
	if fb_font != null:
		_d1_fallback_label.add_theme_font_override("font", fb_font)
	_d1_fallback_label.add_theme_font_size_override("font_size", 96)
	_d1_fallback_label.visible = false
	_d1_fallback_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_d1_scroll_clip.add_child(_d1_fallback_label)

	_d1_roller_left = TextureRect.new()
	_d1_roller_left.name = "ScrollRollerLeft"
	_d1_roller_left.texture = _load_tex(SPRITES_DIR + "scroll_roller_left.png")
	_d1_roller_left.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_d1_roller_left.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_d1_roller_left.size = Vector2(D1_ROLLER_L_W, D1_ROLLER_H)
	_d1_roller_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_d1_scale_wrap.add_child(_d1_roller_left)

	_d1_roller_right = TextureRect.new()
	_d1_roller_right.name = "ScrollRollerRight"
	_d1_roller_right.texture = _load_tex(SPRITES_DIR + "scroll_roller_right.png")
	_d1_roller_right.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_d1_roller_right.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_d1_roller_right.size = Vector2(D1_ROLLER_R_W, D1_ROLLER_H)
	_d1_roller_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_d1_scale_wrap.add_child(_d1_roller_right)

	_d1_badge = TextureRect.new()
	_d1_badge.name = "ElementBadgeSeal"
	_d1_badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_d1_badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_d1_badge.size = Vector2(142.0, 142.0)
	_d1_badge.position = Vector2(-416.0, -71.0)
	_d1_badge.pivot_offset = _d1_badge.size * 0.5
	_d1_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_d1_scale_wrap.add_child(_d1_badge)

	# --- Design 2: Crimson-Gold Diagonal Slash Limit Cut-in (晨风合击) ---
	_d2_root = Control.new()
	_d2_root.name = "Design2LimitCutinRoot"
	_d2_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_d2_root.visible = false
	add_child(_d2_root)

	_d2_dimmer = ColorRect.new()
	_d2_dimmer.name = "LimitBackdropDimmer"
	_d2_dimmer.color = Color("#090C12")
	_d2_dimmer.modulate.a = 0.0
	_d2_dimmer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_d2_root.add_child(_d2_dimmer)

	_d2_speed_lines = _SpeedLinesLayer.new()
	_d2_speed_lines.name = "LimitSpeedLines"
	_d2_speed_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_d2_root.add_child(_d2_speed_lines)

	_d2_ribbon_pivot = Control.new()
	_d2_ribbon_pivot.name = "LimitSlashRibbonPivot"
	_d2_ribbon_pivot.rotation_degrees = -8.5
	_d2_ribbon_pivot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_d2_root.add_child(_d2_ribbon_pivot)

	_d2_ribbon = TextureRect.new()
	_d2_ribbon.name = "LimitSlashRibbon"
	_d2_ribbon.texture = _load_tex(SPRITES_DIR + "limit_slash_ribbon.png")
	_d2_ribbon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_d2_ribbon.stretch_mode = TextureRect.STRETCH_SCALE
	_d2_ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_d2_ribbon_pivot.add_child(_d2_ribbon)

	_d2_trio = TextureRect.new()
	_d2_trio.name = "LimitTrioCutin"
	_d2_trio.texture = _load_tex(SPRITES_DIR + "limit_trio_cutin.png")
	_d2_trio.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_d2_trio.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_d2_trio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_d2_root.add_child(_d2_trio)

	_d2_title_pivot = Control.new()
	_d2_title_pivot.name = "LimitTitlePivot"
	_d2_title_pivot.rotation_degrees = -8.5
	_d2_title_pivot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_d2_root.add_child(_d2_title_pivot)

	_d2_seal = TextureRect.new()
	_d2_seal.name = "LimitSealJi"
	_d2_seal.texture = _load_tex(SPRITES_DIR + "limit_seal_ji.png")
	_d2_seal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_d2_seal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_d2_seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_d2_title_pivot.add_child(_d2_seal)

	_d2_calligraphy = TextureRect.new()
	_d2_calligraphy.name = "LimitCalligraphyTex"
	_d2_calligraphy.texture = _load_tex(_calligraphy_map.get("晨风合击", CALLIGRAPHY_DIR + "skill_chenfengheji.png"))
	_d2_calligraphy.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_d2_calligraphy.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_d2_calligraphy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if sh != null:
		_d2_stroke_mat = ShaderMaterial.new()
		_d2_stroke_mat.shader = sh
		_d2_stroke_mat.set_shader_parameter("u_ink_color", Color("#FFF2B2"))
		_d2_stroke_mat.set_shader_parameter("u_ink_color_bottom", Color("#D48216"))
		_d2_stroke_mat.set_shader_parameter("u_outline_color", Color("#160906FA"))
		_d2_stroke_mat.set_shader_parameter("u_outline_px", 6.8)
		_d2_stroke_mat.set_shader_parameter("u_tip_glow_color", Color("#FFFAD4F0"))
		_d2_stroke_mat.set_shader_parameter("u_tip_width", 0.06)
		_d2_stroke_mat.set_shader_parameter("u_core_bevel", 0.50)
		_d2_stroke_mat.set_shader_parameter("u_softness", 0.032)
		_d2_stroke_mat.set_shader_parameter("u_progress", 0.0)
		_d2_calligraphy.material = _d2_stroke_mat
	_d2_title_pivot.add_child(_d2_calligraphy)

	# Cinematic black letterbox bars with 2px gold trim (layered ON TOP of ribbon & trio cut-in)
	_d2_top_bar = ColorRect.new()
	_d2_top_bar.name = "LetterboxTop"
	_d2_top_bar.color = Color("#08070B")
	_d2_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_d2_root.add_child(_d2_top_bar)

	_d2_top_trim = ColorRect.new()
	_d2_top_trim.color = Color("#F5C760")
	_d2_top_trim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_d2_top_bar.add_child(_d2_top_trim)

	_d2_bot_bar = ColorRect.new()
	_d2_bot_bar.name = "LetterboxBottom"
	_d2_bot_bar.color = Color("#08070B")
	_d2_bot_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_d2_root.add_child(_d2_bot_bar)

	_d2_bot_trim = ColorRect.new()
	_d2_bot_trim.color = Color("#F5C760")
	_d2_bot_trim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_d2_bot_bar.add_child(_d2_bot_trim)

	_d2_flash = ColorRect.new()
	_d2_flash.name = "LimitFlashOverlay"
	_d2_flash.color = Color(1.0, 0.96, 0.84, 1.0)
	_d2_flash.modulate.a = 0.0
	_d2_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_d2_root.add_child(_d2_flash)

	_layout_all()


func _on_resized() -> void:
	_layout_all()


func _get_viewport_size_safe() -> Vector2:
	var s := size
	if s.x < 100.0 or s.y < 100.0:
		var vp := get_viewport()
		if vp != null:
			s = vp.get_visible_rect().size
	if s.x < 100.0 or s.y < 100.0:
		s = Vector2(1920.0, 1080.0)
	return s


func _layout_all() -> void:
	_layout_design1()
	_layout_design2()


func _layout_design1() -> void:
	if _d1_scale_wrap == null:
		return
	var vp := _get_viewport_size_safe()
	if _d1_root != null:
		_d1_root.position = Vector2.ZERO
		_d1_root.size = vp
	var res_scale := clampf(vp.y / 1080.0, 0.62, 1.65)
	var ui_sc := _get_ui_scale()
	var desired_sc := res_scale * 0.54 * ui_sc

	# Dynamic horizontal clearance to the right of the scaled TurnOrder bar without clipping the right edge
	var turn_right := (24.0 + 542.0 * ui_sc) * res_scale
	var parent_node := get_parent()
	if parent_node != null:
		var turn_anchor := parent_node.get_node_or_null("TurnOrderAnchor") as Control
		if turn_anchor != null and turn_anchor.visible and turn_anchor.size.x > 10.0:
			var live_right := turn_anchor.position.x + turn_anchor.size.x * turn_anchor.scale.x + 18.0 * res_scale
			turn_right = maxf(turn_right, live_right)

	var half_span_unscaled := D1_BODY_W * 0.5 + 88.0
	var right_margin := 28.0 * res_scale
	var avail_w := maxf(260.0, (vp.x - right_margin) - turn_right)
	var sc := minf(desired_sc, avail_w / (half_span_unscaled * 2.0))
	_d1_scale_wrap.scale = Vector2(sc, sc)

	var half_w_px := half_span_unscaled * sc
	var min_cx := turn_right + half_w_px
	var max_cx := maxf(min_cx, vp.x - right_margin - half_w_px)
	var ideal_cx := clampf(maxf(vp.x * 0.52, min_cx), min_cx, max_cx)
	var cy := maxf(82.0 * res_scale * ui_sc, (D1_ROLLER_H * 0.5 + 16.0) * sc)
	_d1_scale_wrap.position = Vector2(ideal_cx, cy)
	_set_d1_open_progress(_d1_open_t)


func _set_d1_open_progress(open_t: float) -> void:
	_d1_open_t = clampf(open_t, 0.0, 1.0)
	var cur_w := lerpf(36.0, D1_BODY_W, _d1_open_t)
	if _d1_scroll_clip != null:
		_d1_scroll_clip.position = Vector2(-cur_w * 0.5, -D1_BODY_H * 0.5)
		_d1_scroll_clip.size = Vector2(cur_w, D1_BODY_H)
	if _d1_scroll_body != null:
		_d1_scroll_body.position = Vector2((cur_w - D1_BODY_W) * 0.5, 0.0)
		_d1_scroll_body.size = Vector2(D1_BODY_W, D1_BODY_H)
	if _d1_calligraphy != null:
		_d1_calligraphy.position = Vector2(cur_w * 0.5 + D1_TEXT_OFFSET_X - D1_TEXT_W * 0.5, (D1_BODY_H - D1_TEXT_H) * 0.5)
	if _d1_fallback_label != null:
		_d1_fallback_label.position = Vector2(cur_w * 0.5 + D1_TEXT_OFFSET_X - 310.0, (D1_BODY_H - 148.0) * 0.5)
	if _d1_roller_left != null:
		_d1_roller_left.position = Vector2(-cur_w * 0.5 - 70.0, -D1_ROLLER_H * 0.5)
	if _d1_roller_right != null:
		_d1_roller_right.position = Vector2(cur_w * 0.5 - 21.0, -D1_ROLLER_H * 0.5)


func _get_d2_trio_rest_rect() -> Rect2:
	var vp := _get_viewport_size_safe()
	var trio_h := vp.y * 0.74
	var trio_w := trio_h * (1240.0 / 1093.0)
	var x := vp.x - trio_w - vp.x * 0.004
	var y := vp.y * 0.165
	return Rect2(Vector2(x, y), Vector2(trio_w, trio_h))


func _layout_design2() -> void:
	if _d2_root == null:
		return
	var vp := _get_viewport_size_safe()
	var s := vp.y / 1080.0
	_d2_root.position = Vector2.ZERO
	_d2_root.size = vp
	if _d2_dimmer != null:
		_d2_dimmer.position = Vector2.ZERO
		_d2_dimmer.size = vp
	if _d2_speed_lines != null:
		_d2_speed_lines.position = Vector2.ZERO
		_d2_speed_lines.size = vp
	if _d2_flash != null:
		_d2_flash.position = Vector2.ZERO
		_d2_flash.size = vp

	if _d2_ribbon_pivot != null:
		_d2_ribbon_pivot.position = Vector2(vp.x * 0.50, vp.y * 0.515)
	if _d2_ribbon != null:
		var rw := vp.x * 1.24
		var rh := vp.y * 0.445
		_d2_ribbon.size = Vector2(rw, rh)
		_d2_ribbon.position = Vector2(-rw * 0.5, -rh * 0.5)
		_d2_ribbon.pivot_offset = Vector2(rw * 0.5, rh * 0.5)

	if _d2_trio != null:
		var tr := _get_d2_trio_rest_rect()
		_d2_trio.position = tr.position
		_d2_trio.size = tr.size

	if _d2_title_pivot != null:
		_d2_title_pivot.position = Vector2(vp.x * 0.50, vp.y * 0.515)

	if _d2_seal != null:
		var seal_sz := 196.0 * s
		_d2_seal.size = Vector2(seal_sz, seal_sz)
		_d2_seal.position = Vector2(-800.0 * s - seal_sz * 0.5, -seal_sz * 0.5)
		_d2_seal.pivot_offset = Vector2(seal_sz * 0.5, seal_sz * 0.5)

	if _d2_calligraphy != null:
		var cw := 995.0 * s
		var ch := cw * (380.0 / 1440.0)
		_d2_calligraphy.size = Vector2(cw, ch)
		_d2_calligraphy.position = Vector2(-322.0 * s - cw * 0.5, -ch * 0.5)

	var bar_h := roundf(vp.y * 0.11)
	if _d2_top_bar != null:
		_d2_top_bar.position = Vector2(0.0, 0.0)
		_d2_top_bar.size = Vector2(vp.x, bar_h)
		if _d2_top_trim != null:
			_d2_top_trim.position = Vector2(0.0, bar_h - 3.0)
			_d2_top_trim.size = Vector2(vp.x, 3.0)

	if _d2_bot_bar != null:
		_d2_bot_bar.position = Vector2(0.0, vp.y - bar_h)
		_d2_bot_bar.size = Vector2(vp.x, bar_h)
		if _d2_bot_trim != null:
			_d2_bot_trim.position = Vector2(0.0, 0.0)
			_d2_bot_trim.size = Vector2(vp.x, 3.0)


func _kill_active_tweens() -> void:
	for tw in _active_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_active_tweens.clear()


func _new_rt_tween() -> Tween:
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	_active_tweens.append(tw)
	return tw


func _restore_time_scale() -> void:
	if _time_scale_active:
		_time_scale_active = false
		Engine.time_scale = 1.0


func _configure_d1_skill(skill_name: String, element_tag: String) -> String:
	var elem := _normalize_element(element_tag)
	var pal: Dictionary = ELEMENT_PALETTES.get(elem, ELEMENT_PALETTES["wind"])

	if _d1_strip != null:
		_d1_strip.texture = _load_tex(SPRITES_DIR + "elem_strip_" + elem + ".png")
	if _d1_badge != null:
		_d1_badge.texture = _load_tex(SPRITES_DIR + "elem_badge_" + elem + ".png")

	var cal_path := str(_calligraphy_map.get(skill_name, ""))
	var cal_tex := _load_tex(cal_path) if not cal_path.is_empty() else null
	if cal_tex != null and _d1_calligraphy != null:
		_d1_calligraphy.visible = true
		_d1_calligraphy.texture = cal_tex
		if _d1_fallback_label != null:
			_d1_fallback_label.visible = false
		if _d1_stroke_mat != null:
			_d1_stroke_mat.set_shader_parameter("u_ink_color", pal["ink_top"])
			_d1_stroke_mat.set_shader_parameter("u_ink_color_bottom", pal["ink_bottom"])
			_d1_stroke_mat.set_shader_parameter("u_outline_color", pal["outline"])
			_d1_stroke_mat.set_shader_parameter("u_outline_px", float(pal["outline_px"]))
			_d1_stroke_mat.set_shader_parameter("u_tip_glow_color", pal["tip_glow"])
			_d1_stroke_mat.set_shader_parameter("u_tip_width", float(pal["tip_width"]))
			_d1_stroke_mat.set_shader_parameter("u_core_bevel", float(pal["bevel"]))
			_d1_stroke_mat.set_shader_parameter("u_softness", 0.032)
			_d1_stroke_mat.set_shader_parameter("u_progress", 0.0)
	else:
		if _d1_calligraphy != null:
			_d1_calligraphy.visible = false
		if _d1_fallback_label != null:
			_d1_fallback_label.visible = true
			_d1_fallback_label.text = skill_name
			_d1_fallback_label.add_theme_color_override("font_color", pal["fallback_ink"])
			_d1_fallback_label.add_theme_color_override("font_outline_color", Color("#FFF6DF"))
			_d1_fallback_label.add_theme_constant_override("outline_size", 4)
	return elem


func _set_d1_stroke_progress(p: float) -> void:
	if _d1_stroke_mat != null:
		_d1_stroke_mat.set_shader_parameter("u_progress", p)


func _set_d2_stroke_progress(p: float) -> void:
	if _d2_stroke_mat != null:
		_d2_stroke_mat.set_shader_parameter("u_progress", p)


func hide_banner() -> void:
	_play_token += 1
	_kill_active_tweens()
	_restore_time_scale()
	if _d1_root != null:
		_d1_root.visible = false
	if _d2_root != null:
		_d2_root.visible = false
	if _d2_speed_lines != null:
		_d2_speed_lines.line_alpha = 0.0
	visible = false


## Deterministic preview / QA screenshot hook.
## If frozen_progress >= 0.0, locks stroke shader at that exact progress; if < 0.0, locks at complete hold pose.
func preview_banner(skill_name: String, element_tag: String = "wind", is_limit: bool = false, frozen_progress: float = -1.0) -> void:
	_play_token += 1
	_kill_active_tweens()
	_restore_time_scale()
	visible = true
	_layout_all()

	var target_prog := 1.15 if frozen_progress < 0.0 else clampf(frozen_progress, 0.0, 1.25)

	if is_limit:
		_d1_root.visible = false
		_d2_root.visible = true
		_d2_root.modulate.a = 1.0
		_d2_dimmer.modulate.a = 0.60
		_d2_speed_lines.visible = true
		_d2_speed_lines.line_alpha = 1.0
		_d2_ribbon.scale = Vector2.ONE
		_d2_ribbon.modulate.a = 1.0
		var tr := _get_d2_trio_rest_rect()
		_d2_trio.position = tr.position
		_d2_trio.modulate.a = 1.0
		_d2_seal.scale = Vector2.ONE
		_d2_seal.modulate.a = 1.0
		_d2_top_bar.modulate.a = 1.0
		_d2_bot_bar.modulate.a = 1.0
		_d2_flash.modulate.a = 0.0
		_set_d2_stroke_progress(target_prog)
	else:
		_d2_root.visible = false
		_d1_root.visible = true
		_d1_root.modulate.a = 1.0
		_configure_d1_skill(skill_name, element_tag)
		_set_d1_open_progress(1.0)
		_d1_strip.modulate.a = 0.94
		_d1_strip.scale = Vector2.ONE
		_d1_badge.modulate.a = 1.0
		_d1_badge.scale = Vector2.ONE
		_d1_fallback_label.modulate.a = 1.0
		_set_d1_stroke_progress(target_prog)


func play_banner(skill_name: String, element_tag: String = "wind", is_limit: bool = false) -> void:
	_play_token += 1
	var my_token := _play_token
	_kill_active_tweens()
	_restore_time_scale()
	visible = true
	_layout_all()

	if is_limit:
		await _play_design2_limit_cutin(my_token)
	else:
		await _play_design1_scroll(my_token, skill_name, element_tag)


func _play_design1_scroll(my_token: int, skill_name: String, element_tag: String) -> void:
	_d2_root.visible = false
	_d1_root.visible = true
	_d1_root.modulate.a = 1.0
	_configure_d1_skill(skill_name, element_tag)

	_play_sfx("skill_scroll")
	_set_d1_open_progress(0.0)
	_set_d1_stroke_progress(0.0)
	_d1_strip.modulate.a = 0.0
	_d1_strip.scale = Vector2(0.84, 0.88)
	_d1_badge.modulate.a = 0.0
	_d1_badge.scale = Vector2(0.22, 0.22)
	_d1_fallback_label.modulate.a = 0.0

	# 1. Rollers unroll outward (0.22s) + element strip fade-in + left badge pop-in
	var tw_open := _new_rt_tween()
	tw_open.tween_method(_set_d1_open_progress, 0.0, 1.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_open.parallel().tween_property(_d1_strip, "modulate:a", 0.94, 0.24)
	tw_open.parallel().tween_property(_d1_strip, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	var tw_badge := _new_rt_tween()
	tw_badge.tween_interval(0.06)
	tw_badge.tween_property(_d1_badge, "modulate:a", 1.0, 0.12)
	tw_badge.parallel().tween_property(_d1_badge, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# 2. At 0.10s, stroke-order brush write (0.0 -> 1.12 over 0.45s)
	var tw_write := _new_rt_tween()
	tw_write.tween_interval(0.10)
	if _d1_calligraphy.visible:
		tw_write.tween_method(_set_d1_stroke_progress, 0.0, 1.12, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		tw_write.tween_property(_d1_fallback_label, "modulate:a", 1.0, 0.24)

	await tw_write.finished
	if my_token != _play_token or not is_inside_tree():
		return

	# 3. Hold clearly for 0.80s
	await get_tree().create_timer(0.80, true, false, true).timeout
	if my_token != _play_token or not is_inside_tree():
		return

	# 4. Collapse inward and fade cleanly (0.22s)
	var tw_close := _new_rt_tween()
	tw_close.tween_method(_set_d1_open_progress, 1.0, 0.08, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw_close.parallel().tween_property(_d1_root, "modulate:a", 0.0, 0.20)
	await tw_close.finished
	if my_token != _play_token or not is_inside_tree():
		return
	_d1_root.visible = false
	visible = false


func _play_design2_limit_cutin(my_token: int) -> void:
	_d1_root.visible = false
	_d2_root.visible = true
	_d2_root.modulate.a = 1.0

	var vp := _get_viewport_size_safe()
	var bar_h := roundf(vp.y * 0.11)
	var trio_rest := _get_d2_trio_rest_rect()

	_play_sfx("limit_burst")
	_time_scale_active = true
	Engine.time_scale = 0.06

	_d2_dimmer.modulate.a = 0.0
	_d2_speed_lines.visible = true
	_d2_speed_lines.line_alpha = 0.0
	_d2_ribbon.scale = Vector2(0.05, 0.72)
	_d2_ribbon.modulate.a = 0.0
	_d2_trio.position = Vector2(vp.x + 80.0, trio_rest.position.y)
	_d2_trio.modulate.a = 0.0
	_d2_seal.scale = Vector2(1.85, 1.85)
	_d2_seal.modulate.a = 0.0
	_d2_flash.modulate.a = 0.0
	_set_d2_stroke_progress(0.0)

	_d2_top_bar.position = Vector2(0.0, -bar_h)
	_d2_bot_bar.position = Vector2(0.0, vp.y)

	# 1. Backdrop dim + letterboxes + speed lines + diagonal slash ribbon (0.14s)
	var tw1 := _new_rt_tween()
	tw1.tween_property(_d2_dimmer, "modulate:a", 0.60, 0.14)
	tw1.parallel().tween_property(_d2_speed_lines, "line_alpha", 1.0, 0.16)
	tw1.parallel().tween_property(_d2_top_bar, "position:y", 0.0, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw1.parallel().tween_property(_d2_bot_bar, "position:y", vp.y - bar_h, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw1.parallel().tween_property(_d2_ribbon, "modulate:a", 1.0, 0.08)
	tw1.parallel().tween_property(_d2_ribbon, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

	# 2. Trio portrait fast slide-in from right edge (starts 0.06s -> 0.18s)
	var tw_trio := _new_rt_tween()
	tw_trio.tween_interval(0.06)
	tw_trio.tween_property(_d2_trio, "modulate:a", 1.0, 0.08)
	tw_trio.parallel().tween_property(_d2_trio, "position:x", trio_rest.position.x, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# 3. Left 极 seal stamp (1.85 -> 1.0) + golden calligraphy stroke write (0.48s)
	var tw_title := _new_rt_tween()
	tw_title.tween_interval(0.14)
	tw_title.tween_property(_d2_seal, "modulate:a", 1.0, 0.08)
	tw_title.parallel().tween_property(_d2_seal, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var tw_write := _new_rt_tween()
	tw_write.tween_interval(0.16)
	tw_write.tween_method(_set_d2_stroke_progress, 0.0, 1.15, 0.48).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	await tw_write.finished
	if my_token != _play_token or not is_inside_tree():
		_restore_time_scale()
		return

	# 4. Hold 0.85s for dramatic trio + golden calligraphy frame
	await get_tree().create_timer(0.85, true, false, true).timeout
	if my_token != _play_token or not is_inside_tree():
		_restore_time_scale()
		return

	# 5. Warm gold-white flash + clean fadeout, restore Engine.time_scale = 1.0
	_restore_time_scale()
	var tw_out := _new_rt_tween()
	tw_out.tween_property(_d2_flash, "modulate:a", 0.36, 0.06)
	tw_out.tween_property(_d2_root, "modulate:a", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw_out.finished
	if my_token != _play_token or not is_inside_tree():
		return
	_d2_speed_lines.line_alpha = 0.0
	_d2_root.visible = false
	visible = false
