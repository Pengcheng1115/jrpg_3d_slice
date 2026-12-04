extends RefCounted

## Combat overlays for UIHud (R35..R38):
## - Pooled 3D-projected floating callouts + R38 framed ally skill bubbles
## - Left-bottom compact ally tactical feed (max 3 lines)
## - Time-stop Concert Chain Attack overlay
## - R36 slanted Cinema Cut-in banner
## - Non-blocking auto-fading Battle Result Banner

const CALLOUT_POOL_SIZE: int = 26
const R38_MAX_FEED_LINES: int = 3
const R38_ALLY_BUBBLE_START_IDX: int = 20
const R38_ALLY_SKILL_DURATION_SEC: float = 2.05

const R36_CUTIN_DIR: String = "res://assets/round36_battle_cinema/cutins"
const R36_CUTIN_HOLD_SEC: float = 1.05
const R36_CUTIN_SLIDE_IN_SEC: float = 0.16
const R36_CUTIN_SLIDE_OUT_SEC: float = 0.20

const RESULT_BANNER_NORMAL_SEC: float = 4.5
const RESULT_BANNER_SPECIAL_SEC: float = 5.8
const RESULT_BANNER_FADE_SEC: float = 0.55

const ART_KEY_LABELS: Array[String] = ["J", "K", "L", "U"]
const COMBO_STAGE_BADGE_MAP: Dictionary = {
	"break": "破衡",
	"topple": "倾覆",
	"gale_shatter": "终结",
}
const ELEMENT_LABELS_ZH: Dictionary = {
	"wind": "风",
	"flame": "火",
	"holy": "圣",
	"earth": "岩",
	"phys": "斩",
}


class _R36CutinCanvas extends Control:
	var elem_color: Color = Color("#64F5C8")
	var slant_px: float = 54.0

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 8.0 or h <= 8.0:
			return
		var sk: float = clampf(slant_px, 24.0, w * 0.14)

		var shadow_pts: PackedVector2Array = PackedVector2Array([
			Vector2(sk + 10.0, 10.0),
			Vector2(w - 2.0, 10.0),
			Vector2(w - sk - 4.0, h + 8.0),
			Vector2(6.0, h + 8.0),
		])
		draw_colored_polygon(shadow_pts, Color(0.04, 0.03, 0.02, 0.56))

		var body_pts: PackedVector2Array = PackedVector2Array([
			Vector2(sk, 0.0),
			Vector2(w, 0.0),
			Vector2(w - sk, h),
			Vector2(0.0, h),
		])
		draw_colored_polygon(body_pts, Color(0.090, 0.075, 0.060, 0.90))

		var sheen_pts: PackedVector2Array = PackedVector2Array([
			Vector2(w * 0.38, 4.0),
			Vector2(w - 18.0, 4.0),
			Vector2(w - sk - 18.0, h - 4.0),
			Vector2(w * 0.38 - sk, h - 4.0),
		])
		var sheen_col: Color = elem_color.lerp(Color(0.847, 0.678, 0.353, 1.0), 0.42)
		sheen_col.a = 0.22
		draw_colored_polygon(sheen_pts, sheen_col)

		for i: int in range(4):
			var y_off: float = h * (0.18 + 0.20 * float(i))
			var x_start: float = w * (0.44 + 0.04 * float(i % 2))
			var x_end: float = w - sk * (y_off / h) - (26.0 + 18.0 * float((i + 1) % 2))
			var streak_col: Color = elem_color.lerp(Color(0.95, 0.82, 0.48, 1.0), 0.40)
			streak_col.a = 0.28 - 0.04 * float(i)
			draw_line(Vector2(x_start, y_off), Vector2(x_end, y_off), streak_col, 2.5 if i % 2 == 0 else 1.5, true)

		var left_bar: PackedVector2Array = PackedVector2Array([
			Vector2(sk, 0.0),
			Vector2(sk + 14.0, 0.0),
			Vector2(14.0, h),
			Vector2(0.0, h),
		])
		draw_colored_polygon(left_bar, Color(0.847, 0.678, 0.353, 0.96))

		var gold_rail: Color = Color(0.847, 0.678, 0.353, 0.96)
		var celadon_rail: Color = Color(0.420, 0.722, 0.769, 0.92)
		draw_line(Vector2(sk, 1.5), Vector2(w, 1.5), gold_rail, 3.0, true)
		draw_line(Vector2(0.0, h - 1.5), Vector2(w - sk, h - 1.5), gold_rail, 3.0, true)
		draw_line(Vector2(sk + 8.0, 6.0), Vector2(w - 8.0, 6.0), celadon_rail, 1.4, true)
		draw_line(Vector2(8.0, h - 6.0), Vector2(w - sk - 8.0, h - 6.0), celadon_rail, 1.4, true)


var hud: UIHud = null


func _init(owner_hud: UIHud = null) -> void:
	hud = owner_hud


func init_callout_fonts() -> void:
	if hud._font_num_extra_r35 != null and hud._font_ui != null:
		var fv_crit: FontVariation = FontVariation.new()
		fv_crit.base_font = hud._font_num_extra_r35
		fv_crit.fallbacks = [hud._font_ui]
		hud._font_callout_crit = fv_crit
	else:
		hud._font_callout_crit = hud._font_ui

	if hud._font_num != null and hud._font_ui != null:
		var fv_norm: FontVariation = FontVariation.new()
		fv_norm.base_font = hud._font_num
		fv_norm.fallbacks = [hud._font_ui]
		hud._font_callout_norm = fv_norm
	else:
		hud._font_callout_norm = hud._font_ui


# ---------------------------------------------------------------------------
# Pooled 3D-Projected Floating Callouts + Framed Ally Skill Bubbles
# ---------------------------------------------------------------------------
func build_callout_pool() -> void:
	hud._r35_callout_layer = Control.new()
	hud._r35_callout_layer.name = "R35FloatingCalloutsLayer"
	hud._r35_callout_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud._r35_callout_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._r35_callout_layer.z_index = 25
	hud._root.add_child(hud._r35_callout_layer)

	hud._callout_pool.clear()
	for _i: int in range(CALLOUT_POOL_SIZE):
		var lbl: Label = Label.new()
		lbl.visible = false
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud._r35_callout_layer.add_child(lbl)
		hud._callout_pool.append({
			"lbl": lbl,
			"active": false,
			"world_pos": Vector3.ZERO,
			"has_world_pos": false,
			"base_screen": Vector2(960.0, 420.0),
			"offset_xy": Vector2.ZERO,
			"age": 0.0,
			"duration": 1.15,
			"rise_px": 54.0,
		})
	build_ally_skill_bubbles()


func build_ally_skill_bubbles() -> void:
	if hud._r38_bubbles_built or hud._r35_callout_layer == null or hud._callout_pool.is_empty():
		return
	hud._r38_bubbles_built = true
	for i: int in range(R38_ALLY_BUBBLE_START_IDX, hud._callout_pool.size()):
		var slot: Dictionary = hud._callout_pool[i] as Dictionary
		var bp: PanelContainer = PanelContainer.new()
		bp.name = "AllySkillBubble_%d" % i
		bp.visible = false
		bp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bp.add_theme_stylebox_override("panel", hud._sb_r38_bubble_map["default"] as StyleBoxFlat)
		hud._r35_callout_layer.add_child(bp)

		var hb: HBoxContainer = HBoxContainer.new()
		hb.name = "BubbleHBox_%d" % i
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_theme_constant_override("separation", 6)
		bp.add_child(hb)

		var bar: ColorRect = ColorRect.new()
		bar.name = "BubbleAccentBar_%d" % i
		bar.custom_minimum_size = Vector2(4.0, 16.0)
		bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
		bar.color = UIHud.COL_BORDER_GOLD
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(bar)

		var bl: Label = Label.new()
		bl.text = ""
		bl.autowrap_mode = TextServer.AUTOWRAP_OFF
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(bl)

		slot["bubble_panel"] = bp
		slot["bubble_bar"] = bar
		slot["bubble_lbl"] = bl
		slot["_bubble_elem"] = "default"


func configure_callout_buckets(s: float) -> void:
	if hud._callout_pool.is_empty() or is_equal_approx(hud._callout_bucket_scale, s):
		return
	if not hud._r38_styles_ready:
		hud._init_r38_styleboxes()
	hud._callout_bucket_scale = s

	var fixed_sz: Vector2 = Vector2(roundf(420.0 * s), roundf(62.0 * s))
	var crit_font: Font = hud._font_callout_crit if hud._font_callout_crit != null else hud._font_ui
	var norm_font: Font = hud._font_callout_norm if hud._font_callout_norm != null else hud._font_ui

	for i: int in range(hud._callout_pool.size()):
		var slot: Dictionary = hud._callout_pool[i] as Dictionary
		var lbl: Label = slot.get("lbl", null) as Label
		if lbl == null:
			continue

		if i >= R38_ALLY_BUBBLE_START_IDX:
			lbl.visible = false
			lbl.modulate.a = 0.0
			slot["_bucket"] = "ally_skill"
			var bp: PanelContainer = slot.get("bubble_panel", null) as PanelContainer
			var bl: Label = slot.get("bubble_lbl", null) as Label
			var bbar: ColorRect = slot.get("bubble_bar", null) as ColorRect
			if bbar != null:
				bbar.custom_minimum_size = Vector2(maxf(4.0, roundf(4.0 * s)), roundf(16.0 * s))
			if bl != null:
				hud._apply_lbl(bl, hud._font_ui, roundi(15.5 * s), UIHud.COL_INK_WALNUT, false)
			if bp != null and not bool(slot.get("active", false)):
				bp.visible = false
				bp.modulate.a = 0.0
			slot["_style_col"] = UIHud.COL_INK_WALNUT
			slot["_style_ocol"] = Color(0.16, 0.11, 0.07, 0.96)
			slot["_est_sz"] = Vector2(192.0 * s, 38.0 * s)
			continue

		var b_name: String = "skill"
		var b_font: Font = hud._font_ui
		var b_size: int = roundi(25.5 * s)
		var b_osz: int = maxi(6, roundi(6.0 * s))
		var b_col: Color = Color("#FF9E3D")
		var b_ocol: Color = Color(0.14, 0.09, 0.05, 0.98)
		if i < 5:
			b_name = "crit"
			b_font = crit_font
			b_size = roundi(44.0 * s)
			b_osz = maxi(6, roundi(6.5 * s))
			b_col = Color("#FFD65A")
			b_ocol = Color(0.14, 0.09, 0.05, 0.98)
		elif i < 10:
			b_name = "bonus"
			b_font = crit_font
			b_size = roundi(34.0 * s)
			b_osz = maxi(6, roundi(6.0 * s))
			b_col = Color("#7CE8FF")
			b_ocol = Color(0.14, 0.09, 0.05, 0.98)
		elif i < 16:
			b_name = "norm"
			b_font = norm_font
			b_size = roundi(30.0 * s)
			b_osz = maxi(6, roundi(6.0 * s))
			b_col = Color("#FFE484")
			b_ocol = Color(0.14, 0.09, 0.05, 0.98)

		lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.size = fixed_sz
		lbl.pivot_offset = fixed_sz * 0.5
		hud._apply_lbl(lbl, b_font, b_size, b_col, true)
		lbl.add_theme_color_override("font_outline_color", b_ocol)
		lbl.add_theme_constant_override("outline_size", b_osz)
		lbl.add_theme_color_override("font_shadow_color", Color(0.05, 0.03, 0.01, 0.96))
		lbl.add_theme_constant_override("shadow_offset_x", maxi(2, roundi(2.5 * s)))
		lbl.add_theme_constant_override("shadow_offset_y", maxi(2, roundi(2.5 * s)))
		lbl.add_theme_constant_override("shadow_outline_size", maxi(4, roundi(4.0 * s)))
		lbl.visible = true
		if not bool(slot.get("active", false)):
			lbl.modulate.a = 0.0
		slot["_bucket"] = b_name
		slot["_style_col"] = b_col
		slot["_style_ocol"] = b_ocol
		slot["_est_sz"] = Vector2(124.0 * s, float(b_size) * 1.40)


func push_combat_callout(event: Dictionary, cam_3d: Camera3D = null) -> void:
	if hud._r35_callout_layer == null or hud._callout_pool.is_empty():
		return
	if cam_3d != null:
		hud._cam_3d_ref = cam_3d
	var txt: String = str(event.get("text", "")).strip_edges()
	var kind: String = str(event.get("kind", "damage")).to_lower()
	if txt.is_empty() or txt.begins_with("切换主控"):
		return
	if hud._cinema_mode_active and (kind == "skill" or kind == "ally_skill"):
		return

	var vp: Vector2 = hud._get_viewport_size_safe()
	var s: float = hud._scale_factor(vp)
	if not is_equal_approx(hud._callout_bucket_scale, s):
		configure_callout_buckets(s)
	if not hud._r38_bubbles_built:
		build_ally_skill_bubbles()

	var is_bonus_hit: bool = (
		kind in ["flank", "back", "rear", "weakness", "weak", "positional", "cancel", "dodge"]
		or bool(event.get("is_flank", false))
		or bool(event.get("is_back", false))
		or bool(event.get("is_rear", false))
		or bool(event.get("is_weakness", false))
		or bool(event.get("weakness", false))
		or str(event.get("sector", "")) in ["flank", "rear"]
		or txt.contains("侧击")
		or txt.contains("背击")
		or txt.contains("弱点")
	)

	var want_bucket: String = "norm"
	if kind == "ally_skill":
		want_bucket = "ally_skill"
	elif kind in ["crit", "chain", "parry", "combo", "resonance"]:
		want_bucket = "crit"
	elif is_bonus_hit:
		want_bucket = "bonus"
	elif kind == "skill" or txt.begins_with("⚠"):
		want_bucket = "skill"

	var bucket_slots: Array[Dictionary] = []
	var slot: Dictionary = {}
	for cand: Dictionary in hud._callout_pool:
		if str(cand.get("_bucket", "")) == want_bucket:
			bucket_slots.append(cand)
			if slot.is_empty() and not bool(cand["active"]):
				slot = cand
	if slot.is_empty():
		if not bucket_slots.is_empty():
			slot = bucket_slots[hud._callout_next_idx % bucket_slots.size()]
		else:
			slot = hud._callout_pool[hud._callout_next_idx % hud._callout_pool.size()]

	if want_bucket != "ally_skill":
		var active_center: Array[Dictionary] = []
		for ac: Dictionary in hud._callout_pool:
			if bool(ac.get("active", false)) and str(ac.get("_bucket", "")) != "ally_skill" and ac != slot:
				active_center.append(ac)
		if active_center.size() >= 3:
			active_center.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return float(a.get("age", 0.0)) > float(b.get("age", 0.0))
			)
			for ei: int in range(active_center.size() - 2):
				var old_sl: Dictionary = active_center[ei]
				if ei < active_center.size() - 3:
					old_sl["active"] = false
					var old_lbl: Label = old_sl.get("lbl", null) as Label
					if old_lbl != null:
						old_lbl.visible = false
						old_lbl.modulate.a = 0.0
				else:
					old_sl["duration"] = minf(float(old_sl.get("duration", 1.0)), float(old_sl.get("age", 0.0)) + 0.12)

	var hex_str: String = str(event.get("color_hex", ""))
	var has_custom_hex: bool = hex_str.begins_with("#") and (hex_str.length() == 7 or hex_str.length() == 9)
	var custom_col: Color = Color(hex_str) if has_custom_hex else Color("#FFFDF4")

	var col: Color = Color("#FFFDF4")
	var outline_col: Color = Color("#0B1E30")
	var fsize: int = roundi(26.0 * s)
	var dur: float = 1.00
	var rise: float = 44.0 * s
	var pop_peak: float = 1.26
	var settle_scale: float = 1.0
	var bounce_mode: int = 0
	var hold_ratio: float = 0.72

	if want_bucket == "ally_skill":
		fsize = roundi(15.5 * s)
		dur = 1.65
		rise = 0.0
		pop_peak = 1.0
		settle_scale = 1.0
		hold_ratio = maxf(0.84, (dur - 0.22) / dur)
		var elem_key: String = UIHud._resolve_skill_tone(str(event.get("element", "")), str(event.get("skill_kind", "")), txt)
		col = UIHud.COL_INK_WALNUT
		var bar_col: Color = UIHud.COL_BORDER_GOLD
		match elem_key:
			"wind", "ice":
				bar_col = UIHud.COL_RESONANCE_TEAL_LIGHT
			"fire":
				bar_col = UIHud.COL_BREAK_CORAL_LIGHT
			"heal":
				bar_col = UIHud.COL_HP_EMERALD_LIGHT
			"gold":
				bar_col = UIHud.COL_BORDER_GOLD
			_:
				bar_col = UIHud.COL_BORDER_CHAMPAGNE
		var bp: PanelContainer = slot.get("bubble_panel", null) as PanelContainer
		var bl: Label = slot.get("bubble_lbl", null) as Label
		var bbar: ColorRect = slot.get("bubble_bar", null) as ColorRect
		if bbar != null:
			bbar.color = bar_col
		if bp != null and bl != null:
			if str(slot.get("_bubble_elem", "")) != elem_key:
				slot["_bubble_elem"] = elem_key
				bp.add_theme_stylebox_override("panel", hud._sb_r38_bubble_map.get(elem_key, hud._sb_r38_bubble_map["default"]) as StyleBoxFlat)
			bl.text = txt
			bl.add_theme_color_override("font_color", UIHud.COL_INK_WALNUT)
			bl.add_theme_constant_override("outline_size", 0)
			slot["_style_col"] = UIHud.COL_INK_WALNUT
			bp.reset_size()
			var bmin: Vector2 = bp.get_combined_minimum_size()
			bp.size = bmin
			bp.pivot_offset = bmin * 0.5
			slot["_est_sz"] = bmin
	else:
		var is_break_callout: bool = txt.contains("破衡")
		var is_crit_callout: bool = txt.contains("暴击")
		var is_topple_callout: bool = txt.contains("倾覆")
		outline_col = Color(0.14, 0.09, 0.05, 0.98)
		match want_bucket:
			"crit":
				fsize = roundi(44.0 * s)
				dur = 1.38
				rise = 56.0 * s
				pop_peak = 1.48
				settle_scale = 1.04
				bounce_mode = 1
				hold_ratio = 0.76
				if is_break_callout:
					col = Color("#FF9E3D")
				elif kind == "resonance":
					col = Color("#6BEFFF")
				elif kind == "combo":
					col = Color("#FFAE42")
				else:
					col = Color("#FFD65A") if (is_crit_callout or not has_custom_hex or (custom_col.get_luminance() > 0.80 and custom_col.s < 0.30)) else custom_col.lerp(Color("#FFD65A"), 0.40)
			"bonus":
				fsize = roundi(34.0 * s)
				dur = 1.24
				rise = 48.0 * s
				pop_peak = 1.32
				settle_scale = 1.02
				hold_ratio = 0.74
				if is_break_callout:
					col = Color("#FF9E3D")
				elif is_crit_callout:
					col = Color("#FFD65A")
				elif kind == "cancel" or kind == "back" or kind == "rear" or txt.contains("背击"):
					col = Color("#FFD65A")
				elif kind == "dodge":
					col = Color("#6EEBFF")
				else:
					col = Color("#6EEBFF") if (not has_custom_hex or (custom_col.get_luminance() > 0.80 and custom_col.s < 0.30)) else custom_col.lerp(Color("#B8F6FF"), 0.18)
			"skill":
				fsize = roundi(25.5 * s)
				dur = 2.08 if txt.begins_with("⚠") else 1.28
				rise = 46.0 * s
				pop_peak = 1.22
				hold_ratio = 0.85 if txt.begins_with("⚠") else 0.74
				if txt.begins_with("⚠"):
					col = Color("#FF9E3D")
				elif is_break_callout:
					col = Color("#FF9E3D")
				elif is_crit_callout:
					col = Color("#FFD65A")
				elif is_topple_callout:
					col = Color("#FFB84C")
				else:
					col = Color("#FFAE42") if (not has_custom_hex or (custom_col.get_luminance() > 0.78 and custom_col.s < 0.32)) else custom_col.lerp(Color("#FFD65A"), 0.25)
			_:
				fsize = roundi(30.0 * s)
				dur = 1.12
				rise = 44.0 * s
				pop_peak = 1.26
				hold_ratio = 0.72
				if kind == "heal":
					col = Color("#5CE09B")
				elif is_break_callout:
					col = Color("#FF9E3D")
				elif is_crit_callout:
					col = Color("#FFD65A")
				else:
					col = Color("#FFE484") if (not has_custom_hex or (custom_col.get_luminance() > 0.78 and custom_col.s < 0.32)) else custom_col

		var lbl: Label = slot["lbl"] as Label
		lbl.text = txt
		if slot.get("_style_col", Color.TRANSPARENT) != col:
			slot["_style_col"] = col
			lbl.add_theme_color_override("font_color", col)
		if slot.get("_style_ocol", Color.TRANSPARENT) != outline_col:
			slot["_style_ocol"] = outline_col
			lbl.add_theme_color_override("font_outline_color", outline_col)
		var char_w: float = float(fsize) * (1.02 if txt.length() > 3 else 0.80)
		slot["_est_sz"] = Vector2(clampf(float(txt.length()) * char_w, 68.0 * s, 430.0 * s), float(fsize) * 1.44)

	var is_ally_banner: bool = (want_bucket == "ally_skill")
	var pin_role: String = ""
	if not is_ally_banner:
		if txt.begins_with("⚠"):
			pin_role = "telegraph"
			rise = 14.0 * s
		elif txt.contains("风鸣接技") or kind == "cancel":
			pin_role = "wind_cancel"
			rise = 18.0 * s
	slot["_pin_role"] = pin_role

	var est_sz: Vector2 = slot.get("_est_sz", Vector2(120.0 * s, 36.0 * s)) as Vector2
	var wp_v: Variant = event.get("world_pos", null)
	var has_wp: bool = wp_v is Vector3
	var wp: Vector3 = (wp_v as Vector3) if has_wp else Vector3.ZERO
	var base_pt: Vector2 = Vector2(vp.x * 0.50, vp.y * 0.45)
	if has_wp and hud._cam_3d_ref != null and is_instance_valid(hud._cam_3d_ref):
		if not hud._cam_3d_ref.is_position_behind(wp):
			base_pt = hud._cam_3d_ref.unproject_position(wp)

	var top_plate_bottom: float = 152.0 * s
	if not hud._cinema_mode_active and hud._cmb_enemy_wrap != null and hud._cmb_enemy_wrap.visible and hud._cmb_enemy_wrap.size.y > 10.0:
		top_plate_bottom = maxf(138.0 * s, hud._cmb_enemy_wrap.position.y + hud._cmb_enemy_wrap.size.y + 14.0 * s)

	if pin_role == "telegraph":
		base_pt.y = maxf(top_plate_bottom + est_sz.y * 0.5 + 8.0 * s, roundf(vp.y * 0.255))
	elif pin_role == "wind_cancel":
		base_pt.y = clampf(base_pt.y + 78.0 * s, vp.y * 0.59, maxf(vp.y * 0.59, vp.y - 236.0 * s - est_sz.y * 0.5))

	var best_offset: Vector2 = Vector2.ZERO
	if not is_ally_banner:
		var min_cx: float = ((180.0 * s) if hud._cinema_mode_active else (340.0 * s)) + est_sz.x * 0.5
		var max_cx: float = maxf(min_cx, vp.x - ((180.0 * s) if hud._cinema_mode_active else (330.0 * s)) - est_sz.x * 0.5)
		var min_cy: float = (roundf(vp.y * 0.258) if (hud._cinema_mode_active and hud._cutin_active) else top_plate_bottom) + est_sz.y * 0.5
		var max_cy: float = maxf(min_cy, vp.y - 236.0 * s - est_sz.y * 0.5)

		var lane_sign: float = -1.0 if ((hud._callout_next_idx % 2) == 0) else 1.0
		var burst_fan_x: float = float((hud._callout_next_idx % 4) - 1.5) * 28.0 * s
		var burst_fan_y: float = float(((hud._callout_next_idx / 2) % 3) - 1) * 18.0 * s
		var lane_xs: Array[float] = [
			burst_fan_x * 0.5, 108.0 * s * lane_sign, -108.0 * s * lane_sign,
			196.0 * s * lane_sign, -196.0 * s * lane_sign, 276.0 * s * lane_sign, -276.0 * s * lane_sign,
		]
		var row_ys: Array[float] = [
			-28.0 * s + burst_fan_y * 0.5, -88.0 * s, 32.0 * s, -144.0 * s, 90.0 * s, -196.0 * s, 144.0 * s,
		]
		if pin_role == "telegraph":
			lane_xs = [0.0, -90.0 * s, 90.0 * s]
			row_ys = [0.0, -46.0 * s, 46.0 * s]
		elif pin_role == "wind_cancel":
			lane_xs = [0.0, 96.0 * s * lane_sign, -96.0 * s * lane_sign]
			row_ys = [0.0, 46.0 * s, -46.0 * s]
		elif want_bucket == "crit":
			lane_xs = [48.0 * s * lane_sign, -68.0 * s * lane_sign, 136.0 * s * lane_sign, -148.0 * s * lane_sign, 0.0, 224.0 * s * lane_sign, -224.0 * s * lane_sign]
			row_ys = [-34.0 * s, -92.0 * s, 28.0 * s, -148.0 * s, 86.0 * s]
		elif want_bucket == "bonus":
			lane_xs = [110.0 * s * lane_sign, -110.0 * s * lane_sign, 196.0 * s * lane_sign, -196.0 * s * lane_sign, 0.0, 268.0 * s * lane_sign]
			row_ys = [-24.0 * s, -82.0 * s, 32.0 * s, -138.0 * s, 88.0 * s]

		var lock_rect: Rect2 = Rect2()
		var has_lock_rect: bool = (hud._cmb_lock_marker != null and hud._cmb_lock_marker.visible and hud._cmb_lock_marker.size.x > 4.0)
		if has_lock_rect:
			lock_rect = Rect2(hud._cmb_lock_marker.position - Vector2(14.0 * s, 10.0 * s), hud._cmb_lock_marker.size + Vector2(28.0 * s, 20.0 * s))

		best_offset = Vector2(lane_xs[0], row_ys[0])
		var best_score: float = -1e9
		var found_clear: bool = false
		for dy: float in row_ys:
			if found_clear:
				break
			for dx: float in lane_xs:
				var cx_mid: float = clampf(base_pt.x + dx, min_cx, max_cx)
				var cy_mid: float = clampf(base_pt.y + dy, min_cy, max_cy)
				var has_hit: bool = false
				var min_clear_dist: float = 1e6
				var cand_rect: Rect2 = Rect2(Vector2(cx_mid - est_sz.x * 0.5, cy_mid - est_sz.y * 0.5), est_sz)
				if has_lock_rect and cand_rect.intersects(lock_rect):
					has_hit = true
					min_clear_dist = minf(min_clear_dist, -28.0 * s)
				for other: Dictionary in hud._callout_pool:
					if other == slot or not bool(other["active"]) or str(other.get("_bucket", "")) == "ally_skill":
						continue
					var octrl: Control = other.get("lbl", null) as Control
					if octrl == null:
						continue
					var osz: Vector2 = other.get("_est_sz", octrl.size) as Vector2
					var ox_mid: float = octrl.position.x + octrl.size.x * 0.5
					var oy_mid: float = octrl.position.y + octrl.size.y * 0.5
					var pad_x: float = (28.0 * s) if (want_bucket == "norm" or want_bucket == "crit") else (18.0 * s)
					var pad_y: float = (20.0 * s) if (want_bucket == "norm" or want_bucket == "crit") else (14.0 * s)
					var req_x: float = maxf(72.0 * s, (est_sz.x + osz.x) * 0.5 + pad_x)
					var req_y: float = maxf(46.0, maxf(50.0 * s, (est_sz.y + osz.y) * 0.5 + pad_y))
					var ddx: float = absf(cx_mid - ox_mid)
					var ddy_cur: float = absf(cy_mid - oy_mid)
					var ddy_fut: float = absf((cy_mid - 20.0 * s) - (oy_mid - 20.0 * s))
					var ddy: float = minf(ddy_cur, ddy_fut)
					if ddx < req_x and ddy < req_y:
						has_hit = true
						min_clear_dist = minf(min_clear_dist, ddy - req_y)
					else:
						min_clear_dist = minf(min_clear_dist, maxf(ddx - req_x, ddy - req_y))
				if not has_hit:
					best_offset = Vector2(dx, dy)
					found_clear = true
					break
				if min_clear_dist > best_score:
					best_score = min_clear_dist
					best_offset = Vector2(dx, dy)

	hud._callout_next_idx = (hud._callout_next_idx + 1) % hud._callout_pool.size()

	slot["active"] = true
	slot["world_pos"] = wp
	slot["has_world_pos"] = has_wp
	slot["base_screen"] = base_pt
	slot["offset_xy"] = best_offset
	slot["age"] = 0.0
	slot["duration"] = dur
	slot["rise_px"] = rise
	slot["hold_ratio"] = hold_ratio
	slot["pop_peak"] = pop_peak
	slot["settle_scale"] = settle_scale
	slot["bounce_mode"] = bounce_mode

	var show_vis: bool = hud._hud_visible and hud._in_combat_hud and (not hud._victory_open) and (not hud._r41_seal_cutscene_active)
	if is_ally_banner:
		var bp_show: PanelContainer = slot.get("bubble_panel", null) as PanelContainer
		if bp_show != null:
			bp_show.visible = show_vis
			bp_show.modulate.a = 1.0 if show_vis else 0.0
		var lbl_hide: Label = slot.get("lbl", null) as Label
		if lbl_hide != null:
			lbl_hide.visible = false
			lbl_hide.modulate.a = 0.0
		_layout_active_ally_bubbles()
	else:
		var lbl_show: Label = slot["lbl"] as Label
		lbl_show.visible = true
		lbl_show.modulate.a = 1.0 if show_vis else 0.0
		position_callout_slot(slot, 0.0)


func position_callout_slot(slot: Dictionary, age: float) -> void:
	var is_bubble: bool = (str(slot.get("_bucket", "")) == "ally_skill")
	if is_bubble:
		return
	var ctrl: Control = slot.get("lbl", null) as Control
	if ctrl == null:
		return

	var vp: Vector2 = hud._get_viewport_size_safe()
	var s: float = hud._scale_factor(vp)
	var dur: float = maxf(0.2, float(slot["duration"]))
	var t: float = clampf(age / dur, 0.0, 1.0)

	var base_pt: Vector2 = slot["base_screen"] as Vector2
	if bool(slot["has_world_pos"]) and hud._cam_3d_ref != null and is_instance_valid(hud._cam_3d_ref):
		var wp: Vector3 = slot["world_pos"] as Vector3
		if not hud._cam_3d_ref.is_position_behind(wp):
			base_pt = hud._cam_3d_ref.unproject_position(wp)
	base_pt += slot["offset_xy"] as Vector2
	base_pt.y -= float(slot["rise_px"]) * (1.0 - pow(1.0 - t, 2.0))

	var sz: Vector2 = ctrl.size
	var est_sz: Vector2 = slot.get("_est_sz", sz) as Vector2
	var top_plate_bottom: float = 152.0 * s
	if not hud._cinema_mode_active and hud._cmb_enemy_wrap != null and hud._cmb_enemy_wrap.visible and hud._cmb_enemy_wrap.size.y > 10.0:
		top_plate_bottom = maxf(138.0 * s, hud._cmb_enemy_wrap.position.y + hud._cmb_enemy_wrap.size.y + 14.0 * s)

	var pin_role: String = str(slot.get("_pin_role", ""))
	var off_xy: Vector2 = slot["offset_xy"] as Vector2
	var rise_off: float = float(slot["rise_px"]) * (1.0 - pow(1.0 - t, 2.0))
	if pin_role == "telegraph":
		base_pt.y = maxf(top_plate_bottom + est_sz.y * 0.5 + 8.0 * s, roundf(vp.y * 0.255)) + off_xy.y - rise_off
	elif pin_role == "wind_cancel":
		base_pt.y = clampf(base_pt.y + 78.0 * s, vp.y * 0.59, maxf(vp.y * 0.59, vp.y - 236.0 * s - est_sz.y * 0.5))

	var min_cx: float = ((180.0 * s) if hud._cinema_mode_active else (340.0 * s)) + est_sz.x * 0.5
	var max_cx: float = maxf(min_cx, vp.x - ((180.0 * s) if hud._cinema_mode_active else (330.0 * s)) - est_sz.x * 0.5)
	var min_cy: float = (roundf(vp.y * 0.258) if (hud._cinema_mode_active and hud._cutin_active) else top_plate_bottom) + est_sz.y * 0.5
	var bottom_guard_px: float = (330.0 * s) if hud._cinema_mode_active else (246.0 * s)
	var max_cy: float = maxf(min_cy, vp.y - bottom_guard_px - est_sz.y * 0.5)
	var px: float = clampf(base_pt.x, min_cx, max_cx) - sz.x * 0.5
	var py: float = clampf(base_pt.y, min_cy, max_cy) - sz.y * 0.5

	if not hud._cinema_mode_active and hud._cmb_lock_marker != null and hud._cmb_lock_marker.visible and hud._cmb_lock_marker.size.x > 4.0:
		var l_pad: Rect2 = Rect2(hud._cmb_lock_marker.position - Vector2(10.0 * s, 6.0 * s), hud._cmb_lock_marker.size + Vector2(20.0 * s, 12.0 * s))
		var c_rect: Rect2 = Rect2(Vector2(px + (sz.x - est_sz.x) * 0.5, py + (sz.y - est_sz.y) * 0.5), est_sz)
		if c_rect.intersects(l_pad):
			py = clampf(l_pad.end.y + 8.0 * s - (sz.y - est_sz.y) * 0.5, top_plate_bottom, maxf(top_plate_bottom, vp.y - bottom_guard_px - sz.y))
	ctrl.position = Vector2(px, py)

	var hold_ratio: float = maxf(0.72, float(slot.get("hold_ratio", 0.72)))
	var alpha: float = 1.0
	if t > hold_ratio:
		alpha = clampf((1.0 - t) / maxf(0.05, 1.0 - hold_ratio), 0.0, 1.0)
	ctrl.modulate.a = alpha

	var peak: float = float(slot.get("pop_peak", 1.26))
	var settle: float = float(slot.get("settle_scale", 1.0))
	var bmode: int = int(slot.get("bounce_mode", 0))
	var pop_s: float = settle
	if bmode == 1:
		if t < 0.07:
			pop_s = lerpf(0.86, peak, 1.0 - pow(1.0 - (t / 0.07), 2.0))
		elif t < 0.20:
			pop_s = lerpf(peak, settle - 0.06, 1.0 - pow(1.0 - ((t - 0.07) / 0.13), 2.0))
		elif t < 0.30:
			pop_s = lerpf(settle - 0.06, settle, (t - 0.20) / 0.10)
	else:
		if t < 0.055:
			pop_s = lerpf(0.90, peak, t / 0.055)
		elif t < 0.175:
			pop_s = lerpf(peak, settle, 1.0 - pow(1.0 - ((t - 0.055) / 0.12), 2.2))
	ctrl.scale = Vector2(pop_s, pop_s)


func _layout_active_ally_bubbles() -> void:
	var active_bubbles: Array[Dictionary] = []
	for slot: Dictionary in hud._callout_pool:
		if not bool(slot["active"]) or str(slot.get("_bucket", "")) != "ally_skill":
			continue
		if slot.get("bubble_panel", null) == null:
			continue
		active_bubbles.append(slot)
	if active_bubbles.is_empty():
		return

	active_bubbles.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["age"]) < float(b["age"])
	)

	var vp: Vector2 = hud._get_viewport_size_safe()
	var s: float = hud._scale_factor(vp)
	var show_vis: bool = hud._hud_visible and hud._in_combat_hud and (not hud._victory_open) and (not hud._r41_seal_cutscene_active) and (not hud._cinema_mode_active)
	var lane_x0: float = vp.x - 246.0 * s
	var lane_x1: float = vp.x - 14.0 * s
	var start_y: float = 108.0 * s

	for idx: int in range(active_bubbles.size()):
		var sl: Dictionary = active_bubbles[idx]
		var bp: PanelContainer = sl["bubble_panel"] as PanelContainer
		if idx >= 2:
			sl["active"] = false
			bp.visible = false
			bp.modulate.a = 0.0
			continue
		var dur: float = maxf(0.3, float(sl["duration"]))
		var rem: float = maxf(0.0, dur - float(sl["age"]))
		var fade_a: float = clampf(rem / 0.11, 0.0, 1.0) if rem < 0.11 else 1.0
		if fade_a < 0.45:
			sl["active"] = false
			bp.visible = false
			bp.modulate.a = 0.0
			continue
		var bsz: Vector2 = bp.size
		if bsz.x < 10.0:
			bp.reset_size()
			bsz = bp.get_combined_minimum_size()
			bp.size = bsz
		var bx: float = clampf(lane_x1 - bsz.x, lane_x0, maxf(lane_x0, lane_x1 - bsz.x))
		var by: float = roundf(start_y + float(idx) * 38.0 * s)
		bp.position = Vector2(roundf(bx), by)
		bp.scale = Vector2.ONE
		bp.visible = show_vis
		bp.modulate.a = fade_a if show_vis else 0.0


func step_callout_pool(dt: float) -> void:
	var active_nums: Array[Dictionary] = []
	var has_bubbles: bool = false
	for slot: Dictionary in hud._callout_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		var is_bubble: bool = (str(slot.get("_bucket", "")) == "ally_skill")
		if age >= dur:
			slot["active"] = false
			if is_bubble:
				var bp: PanelContainer = slot.get("bubble_panel", null) as PanelContainer
				if bp != null:
					bp.visible = false
					bp.modulate.a = 0.0
			else:
				var lbl: Label = slot.get("lbl", null) as Label
				if lbl != null:
					lbl.visible = false
					lbl.modulate.a = 0.0
		else:
			slot["age"] = age
			if is_bubble:
				has_bubbles = true
			else:
				position_callout_slot(slot, age)
				active_nums.append(slot)

	if has_bubbles:
		_layout_active_ally_bubbles()

	if active_nums.size() > 1:
		var vp: Vector2 = hud._get_viewport_size_safe()
		var s: float = hud._scale_factor(vp)
		var min_y: float = 136.0 * s
		var max_y: float = vp.y - ((330.0 * s) if hud._cinema_mode_active else (246.0 * s))
		var min_x: float = 340.0 * s
		var max_x: float = vp.x - 330.0 * s
		active_nums.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["age"]) > float(b["age"])
		)
		for _pass: int in range(2):
			for i: int in range(1, active_nums.size()):
				var sl_i: Dictionary = active_nums[i]
				var li: Control = sl_i.get("lbl", null) as Control
				if li == null:
					continue
				var est_i: Vector2 = sl_i.get("_est_sz", Vector2(100.0 * s, 32.0 * s)) as Vector2
				var c_i: Vector2 = li.position + li.size * 0.5
				for j: int in range(i):
					var sl_j: Dictionary = active_nums[j]
					var lj: Control = sl_j.get("lbl", null) as Control
					if lj == null:
						continue
					var est_j: Vector2 = sl_j.get("_est_sz", Vector2(100.0 * s, 32.0 * s)) as Vector2
					var c_j: Vector2 = lj.position + lj.size * 0.5
					var req_x: float = maxf(64.0 * s, (est_i.x + est_j.x) * 0.5 + 18.0 * s)
					var req_y: float = maxf(46.0, maxf(48.0 * s, (est_i.y + est_j.y) * 0.5 + 12.0 * s))
					var dx_ij: float = absf(c_i.x - c_j.x)
					var dy_ij: float = absf(c_i.y - c_j.y)
					if dx_ij < req_x and dy_ij < req_y:
						var push_dir: float = 1.0 if (c_i.y >= c_j.y) else -1.0
						var target_cy: float = c_j.y + push_dir * req_y
						if target_cy > max_y - est_i.y * 0.5 or target_cy < min_y + est_i.y * 0.5:
							target_cy = c_j.y - push_dir * req_y
						c_i.y = clampf(target_cy, min_y, max_y)
						if absf(c_i.y - c_j.y) < req_y - 2.0:
							var push_x: float = 1.0 if (c_i.x >= c_j.x) else -1.0
							c_i.x = clampf(c_j.x + push_x * req_x, min_x, max_x)
							li.position.x = c_i.x - li.size.x * 0.5
						li.position.y = c_i.y - li.size.y * 0.5


func clear_combat_callouts() -> void:
	for slot: Dictionary in hud._callout_pool:
		slot["active"] = false
		var lbl: Label = slot.get("lbl", null) as Label
		if lbl != null:
			lbl.visible = true
			lbl.modulate.a = 0.0
			lbl.scale = Vector2.ONE
		var bp: PanelContainer = slot.get("bubble_panel", null) as PanelContainer
		if bp != null:
			bp.visible = false
			bp.modulate.a = 0.0
			bp.scale = Vector2.ONE


# ---------------------------------------------------------------------------
# Left-Bottom Compact Ally Tactical Feed (Max 3 Lines)
# ---------------------------------------------------------------------------
func build_ally_feed() -> void:
	if hud._r35_combat_root == null:
		return
	hud._cmb_ally_feed_panel = PanelContainer.new()
	hud._cmb_ally_feed_panel.name = "CombatAllyTacticalFeed"
	hud._cmb_ally_feed_panel.visible = false
	hud._cmb_ally_feed_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_ally_feed_panel.add_theme_stylebox_override("panel", hud._sb_r38_feed_card)
	hud._r35_combat_root.add_child(hud._cmb_ally_feed_panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.name = "AllyFeedVBox"
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_ally_feed_panel.add_child(vb)

	var hdr_hb: HBoxContainer = HBoxContainer.new()
	hdr_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(hdr_hb)

	hud._cmb_ally_feed_hdr_dot = ColorRect.new()
	hud._cmb_ally_feed_hdr_dot.color = Color("#FFE278")
	hud._cmb_ally_feed_hdr_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hud._cmb_ally_feed_hdr_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr_hb.add_child(hud._cmb_ally_feed_hdr_dot)

	hud._cmb_ally_feed_hdr_lbl = Label.new()
	hud._cmb_ally_feed_hdr_lbl.text = "队友战况"
	hud._cmb_ally_feed_hdr_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr_hb.add_child(hud._cmb_ally_feed_hdr_lbl)

	hud._cmb_ally_feed_lines.clear()
	for li: int in range(R38_MAX_FEED_LINES):
		var line_lbl: Label = Label.new()
		line_lbl.name = "AllyFeedLine_%d" % li
		line_lbl.text = ""
		line_lbl.visible = false
		line_lbl.clip_text = true
		line_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		line_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(line_lbl)
		hud._cmb_ally_feed_lines.append(line_lbl)


func update_ally_feed(snapshot: Dictionary) -> void:
	if hud._cmb_ally_feed_panel == null:
		return
	var ev_v: Variant = snapshot.get("recent_ally_events", null)
	var ev_arr: Array = (ev_v as Array) if (ev_v is Array) else []
	var formatted: Array[String] = []
	var tones: Array[String] = []

	var take_n: int = mini(R38_MAX_FEED_LINES, ev_arr.size())
	for i: int in range(take_n):
		var item: Variant = ev_arr[i]
		var line_txt: String = ""
		var tone: String = "default"
		if item is String:
			line_txt = (item as String).strip_edges()
			tone = UIHud._resolve_skill_tone("", "", line_txt)
		elif item is Dictionary:
			var ed: Dictionary = item as Dictionary
			line_txt = str(ed.get("text", ed.get("summary_zh", ed.get("message_zh", "")))).strip_edges()
			if line_txt.is_empty():
				var h_id: String = str(ed.get("hero_id", ""))
				var h_nm: String = hud._resolve_hero_zh(h_id, str(ed.get("hero_name_zh", h_id)))
				var a_nm: String = str(ed.get("art_name_zh", ed.get("name_zh", "战技"))).strip_edges()
				var ef: String = str(ed.get("effect_zh", ed.get("detail_zh", ""))).strip_edges()
				line_txt = ("%s 释放【%s】· %s" % [h_nm, a_nm, ef]) if not ef.is_empty() else ("%s 释放【%s】" % [h_nm, a_nm])
			tone = UIHud._resolve_skill_tone(str(ed.get("element", "")), str(ed.get("kind", "")), line_txt)
		if not line_txt.is_empty():
			formatted.append(line_txt)
			tones.append(tone)

	var feed_key: String = "|".join(formatted)
	if feed_key == hud._prev_feed_key:
		var want_vis: bool = hud._hud_visible and hud._in_combat_hud and (not hud._cinema_mode_active) and (hud._r38_feed_line_count > 0)
		hud._cmb_ally_feed_panel.modulate.a = 1.0 if want_vis else 0.0
		if hud._cmb_ally_feed_panel.visible != want_vis:
			hud._cmb_ally_feed_panel.visible = want_vis
		return

	var prev_n: int = hud._r38_feed_line_count
	hud._prev_feed_key = feed_key
	hud._r38_feed_line_count = formatted.size()
	var n: int = formatted.size()
	for li: int in range(hud._cmb_ally_feed_lines.size()):
		var lbl: Label = hud._cmb_ally_feed_lines[li]
		if li < n:
			lbl.text = formatted[li]
			lbl.visible = true
			var is_latest: bool = (li == 0)
			var base_col: Color = UIHud._tone_text_color(tones[li])
			lbl.add_theme_color_override("font_color", base_col if is_latest else base_col.lerp(UIHud.COL_INK_WALNUT_MUTED, 0.35))
			lbl.modulate.a = 1.0 if is_latest else (0.86 if li == 1 else 0.72)
		else:
			lbl.visible = false

	var show_now: bool = hud._hud_visible and hud._in_combat_hud and (not hud._cinema_mode_active) and (n > 0)
	hud._cmb_ally_feed_panel.modulate.a = 1.0 if show_now else 0.0
	hud._cmb_ally_feed_panel.visible = show_now
	if show_now and n != prev_n:
		var vp: Vector2 = hud._get_viewport_size_safe()
		var s: float = hud._scale_factor(vp)
		layout_ally_feed(vp, s, roundf(24.0 * s))


func layout_ally_feed(vp: Vector2, s: float, margin: float) -> void:
	if hud._cmb_ally_feed_panel == null:
		return
	var fw: float = roundf(340.0 * s)
	var vb: VBoxContainer = hud._cmb_ally_feed_panel.get_node_or_null("AllyFeedVBox") as VBoxContainer
	if vb != null:
		vb.add_theme_constant_override("separation", roundi(3.0 * s))
	if hud._cmb_ally_feed_hdr_dot != null:
		hud._cmb_ally_feed_hdr_dot.custom_minimum_size = Vector2(roundf(4.0 * s), roundf(12.0 * s))
	if hud._cmb_ally_feed_hdr_lbl != null:
		hud._apply_lbl(hud._cmb_ally_feed_hdr_lbl, hud._font_ui, roundi(11.5 * s), UIHud.COL_CELADON_INK)
	for line_lbl: Label in hud._cmb_ally_feed_lines:
		hud._apply_lbl(line_lbl, hud._font_ui, roundi(12.0 * s), UIHud.COL_INK_WALNUT)
		line_lbl.custom_minimum_size = Vector2(fw - roundf(22.0 * s), 0.0)
	hud._cmb_ally_feed_panel.custom_minimum_size = Vector2(fw, 0.0)
	hud._cmb_ally_feed_panel.reset_size()
	var fmin: Vector2 = hud._cmb_ally_feed_panel.get_combined_minimum_size()
	hud._cmb_ally_feed_panel.size = Vector2(fw, fmin.y)
	hud._cmb_ally_feed_panel.position = Vector2(margin, vp.y - fmin.y - margin)


# ---------------------------------------------------------------------------
# Time-Stop Chain Attack Overlay + Slanted Cinema Cut-in Banner
# ---------------------------------------------------------------------------
func build_chain_overlay() -> void:
	hud._cmb_chain_overlay = Control.new()
	hud._cmb_chain_overlay.name = "ConcertChainAttackOverlay"
	hud._cmb_chain_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud._cmb_chain_overlay.visible = false
	hud._cmb_chain_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._r35_combat_root.add_child(hud._cmb_chain_overlay)

	hud._cmb_chain_top_panel = PanelContainer.new()
	hud._cmb_chain_top_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_chain_top_panel.add_theme_stylebox_override("panel", hud._sb_glass_gold)
	hud._cmb_chain_overlay.add_child(hud._cmb_chain_top_panel)

	var ct_vb: VBoxContainer = VBoxContainer.new()
	ct_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_chain_top_panel.add_child(ct_vb)

	var ct_top: HBoxContainer = HBoxContainer.new()
	ct_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ct_vb.add_child(ct_top)

	hud._cmb_chain_title_lbl = Label.new()
	hud._cmb_chain_title_lbl.text = "晨风合奏 · 时停连携爆发"
	hud._cmb_chain_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._cmb_chain_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ct_top.add_child(hud._cmb_chain_title_lbl)

	hud._cmb_chain_dmg_lbl = Label.new()
	hud._cmb_chain_dmg_lbl.text = "累计伤害 0"
	hud._cmb_chain_dmg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud._cmb_chain_dmg_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ct_top.add_child(hud._cmb_chain_dmg_lbl)

	var mult_hb: HBoxContainer = HBoxContainer.new()
	mult_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	mult_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ct_vb.add_child(mult_hb)

	hud._cmb_chain_mult_pills.clear()
	var mult_texts: Array[String] = ["第 1 奏  1.5x", "第 2 奏  2.3x", "第 3 奏  3.4x"]
	for mi: int in range(3):
		if mi > 0:
			var sep_l: Label = Label.new()
			sep_l.text = "→"
			sep_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hud._apply_lbl(sep_l, hud._font_ui, 15, UIHud.COL_GOLD_INK_LIGHT)
			mult_hb.add_child(sep_l)
		var mp: PanelContainer = PanelContainer.new()
		mp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mp.add_theme_stylebox_override("panel", hud._sb_glass_sub)
		mult_hb.add_child(mp)
		var ml: Label = Label.new()
		ml.text = mult_texts[mi]
		ml.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mp.add_child(ml)
		hud._cmb_chain_mult_pills.append({"pill": mp, "lbl": ml, "text": mult_texts[mi]})

	hud._cmb_chain_picker_panel = PanelContainer.new()
	hud._cmb_chain_picker_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	hud._cmb_chain_picker_panel.add_theme_stylebox_override("panel", hud._sb_glass_gold)
	hud._cmb_chain_overlay.add_child(hud._cmb_chain_picker_panel)

	var cp_hb: HBoxContainer = HBoxContainer.new()
	cp_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_chain_picker_panel.add_child(cp_hb)

	var hero_vb: VBoxContainer = VBoxContainer.new()
	hero_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	hero_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cp_hb.add_child(hero_vb)

	hud._cmb_chain_portrait = TextureRect.new()
	hud._cmb_chain_portrait.texture = hud._theme.resolve_portrait("aren")
	hud._cmb_chain_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hud._cmb_chain_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hud._cmb_chain_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hud._cmb_chain_portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hud._cmb_chain_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_vb.add_child(hud._cmb_chain_portrait)

	hud._cmb_chain_actor_lbl = Label.new()
	hud._cmb_chain_actor_lbl.text = "艾伦"
	hud._cmb_chain_actor_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud._cmb_chain_actor_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_vb.add_child(hud._cmb_chain_actor_lbl)

	hud._cmb_chain_step_lbl = Label.new()
	hud._cmb_chain_step_lbl.text = "选择战技出招"
	hud._cmb_chain_step_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud._cmb_chain_step_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_vb.add_child(hud._cmb_chain_step_lbl)

	var pick_hb: HBoxContainer = HBoxContainer.new()
	pick_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	pick_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cp_hb.add_child(pick_hb)

	hud._cmb_chain_art_btns.clear()
	for ci: int in range(4):
		var cbtn: Button = Button.new()
		cbtn.name = "ChainArtBtn_%d" % ci
		hud._style_btn_glass(cbtn, false)
		var cap_c: int = ci
		cbtn.pressed.connect(func() -> void: hud.combat_chain_art_selected.emit(cap_c))
		pick_hb.add_child(cbtn)

		var cvb: VBoxContainer = VBoxContainer.new()
		cvb.set_anchors_preset(Control.PRESET_FULL_RECT)
		cvb.alignment = BoxContainer.ALIGNMENT_CENTER
		cvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cbtn.add_child(cvb)

		var k_lbl: Label = Label.new()
		k_lbl.text = "[%s]" % ART_KEY_LABELS[ci]
		k_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		k_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(k_lbl)

		var ic: TextureRect = TextureRect.new()
		ic.texture = hud._theme.get_icon("art_slash")
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(ic)

		var nm: Label = Label.new()
		nm.text = "战技"
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.clip_text = true
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(nm)

		var tg: Label = Label.new()
		tg.text = "连携"
		tg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(tg)

		hud._cmb_chain_art_btns.append({
			"btn": cbtn, "key_lbl": k_lbl, "icon": ic, "name_lbl": nm, "tag_lbl": tg,
		})


func update_chain_attack_overlay(chain: Dictionary) -> void:
	var step_idx: int = int(chain.get("step_idx", 0))
	var total_steps: int = maxi(1, int(chain.get("total_steps", 3)))
	var cur_hid: String = str(chain.get("current_hero_id", "aren"))
	var total_dmg: int = int(chain.get("total_damage", 0))
	var chain_key: String = "%d|%d|%s|%d" % [step_idx, total_steps, cur_hid, total_dmg]
	if chain_key == hud._prev_chain_key:
		return
	hud._prev_chain_key = chain_key

	if hud._cmb_chain_dmg_lbl != null:
		hud._cmb_chain_dmg_lbl.text = "连携累计 %d" % total_dmg
	if hud._cmb_chain_portrait != null:
		hud._cmb_chain_portrait.texture = hud._theme.resolve_portrait(cur_hid)
	if hud._cmb_chain_actor_lbl != null:
		hud._cmb_chain_actor_lbl.text = hud._resolve_hero_zh(cur_hid)
	if hud._cmb_chain_step_lbl != null:
		hud._cmb_chain_step_lbl.text = "第 %d / %d 奏" % [mini(step_idx + 1, total_steps), total_steps]

	for mi: int in range(hud._cmb_chain_mult_pills.size()):
		var mp: Dictionary = hud._cmb_chain_mult_pills[mi]
		var pill: PanelContainer = mp["pill"] as PanelContainer
		var lbl: Label = mp["lbl"] as Label
		var mstate: int = 2 if mi == step_idx else (1 if mi < step_idx else 0)
		if int(mp.get("_state", -1)) != mstate:
			mp["_state"] = mstate
			if mstate == 2:
				pill.add_theme_stylebox_override("panel", hud._sb_chain_cur)
				lbl.add_theme_color_override("font_color", UIHud.COL_INK_WALNUT)
			elif mstate == 1:
				pill.add_theme_stylebox_override("panel", hud._sb_chain_done)
				lbl.add_theme_color_override("font_color", UIHud.COL_CELADON_INK)
			else:
				pill.add_theme_stylebox_override("panel", hud._sb_glass_sub)
				lbl.add_theme_color_override("font_color", UIHud.COL_INK_WALNUT_MUTED)

	if hud._rpg_state != null:
		var arts_st: Dictionary = hud._rpg_state.get_hero_arts_state(cur_hid)
		var active_slots: Array = arts_st.get("active_slots", []) as Array
		for bi: int in range(hud._cmb_chain_art_btns.size()):
			var bdict: Dictionary = hud._cmb_chain_art_btns[bi]
			var btn: Button = bdict["btn"] as Button
			if bi >= active_slots.size():
				btn.visible = false
				continue
			btn.visible = true
			var aid: String = str(active_slots[bi])
			var c_key: String = "%s|%s" % [cur_hid, aid]
			if str(bdict.get("_ckey", "")) == c_key:
				continue
			bdict["_ckey"] = c_key
			var adef: Dictionary = hud._rpg_state.get_art_effective_data(cur_hid, aid)
			(bdict["icon"] as TextureRect).texture = hud._theme.resolve_art_icon(adef)
			(bdict["name_lbl"] as Label).text = str(adef.get("name_zh", aid))
			var combo_t: String = str(adef.get("combo_apply", ""))
			var elem_t: String = str(ELEMENT_LABELS_ZH.get(str(adef.get("element", "phys")), "斩"))
			(bdict["tag_lbl"] as Label).text = str(COMBO_STAGE_BADGE_MAP.get(combo_t, elem_t + "系"))


func build_cutin_banner() -> void:
	if hud._root == null:
		return
	hud._cutin_layer = Control.new()
	hud._cutin_layer.name = "R36CinemaCutinLayer"
	hud._cutin_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud._cutin_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cutin_layer.z_index = 10
	hud._cutin_layer.visible = true
	hud._cutin_layer.modulate.a = 0.0
	hud._root.add_child(hud._cutin_layer)

	var cpanel: _R36CutinCanvas = _R36CutinCanvas.new()
	cpanel.name = "R36CutinSlantedStrip"
	cpanel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cutin_layer.add_child(cpanel)
	hud._cutin_panel = cpanel

	hud._cutin_art_rect = TextureRect.new()
	hud._cutin_art_rect.name = "CutinHeroArt"
	hud._cutin_art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hud._cutin_art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hud._cutin_art_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cutin_art_rect.visible = false
	hud._cutin_panel.add_child(hud._cutin_art_rect)

	hud._cutin_art_rects.clear()
	for pre_hid_rect: String in ["aren", "baron", "lina", "mia"]:
		var tr_hero: TextureRect = TextureRect.new()
		tr_hero.name = "CutinHeroArt_%s" % pre_hid_rect
		tr_hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr_hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr_hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pre_info: Dictionary = resolve_cutin_texture(pre_hid_rect)
		tr_hero.texture = pre_info.get("tex", null) as Texture2D
		tr_hero.set_meta("is_wide", bool(pre_info.get("is_wide", false)))
		tr_hero.visible = true
		tr_hero.modulate.a = 0.0
		hud._cutin_panel.add_child(tr_hero)
		hud._cutin_art_rects[pre_hid_rect] = tr_hero

	hud._cutin_step_pill = PanelContainer.new()
	hud._cutin_step_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb_badge: StyleBoxFlat = UIHud._make_flat_box(Color(0.14, 0.11, 0.085, 0.94), UIHud.COL_BORDER_GOLD, 2, 8, 14.0, 4.0)
	sb_badge.shadow_size = 0
	hud._cutin_step_pill.add_theme_stylebox_override("panel", sb_badge)
	hud._cutin_panel.add_child(hud._cutin_step_pill)

	hud._cutin_step_lbl = Label.new()
	hud._cutin_step_lbl.text = "第 1 奏 · 1.5x"
	hud._cutin_step_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cutin_step_pill.add_child(hud._cutin_step_lbl)

	hud._cutin_hero_lbl = Label.new()
	hud._cutin_hero_lbl.text = "艾伦 · 疾风连携"
	hud._cutin_hero_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cutin_panel.add_child(hud._cutin_hero_lbl)

	hud._cutin_art_lbl = Label.new()
	hud._cutin_art_lbl.text = "苍风疾斩"
	hud._cutin_art_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cutin_panel.add_child(hud._cutin_art_lbl)

	hud._cutin_accent_bar = ColorRect.new()
	hud._cutin_accent_bar.color = Color("#FFE270")
	hud._cutin_accent_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cutin_panel.add_child(hud._cutin_accent_bar)

	if hud._theme != null:
		for pk: String in ["aren", "baron", "lina", "mia", "mon_slime", "mon_wolf", "mon_skeleton", "mon_ruin_knight"]:
			hud._theme.resolve_portrait(pk)
		var icon_seen: Dictionary = {}
		for map_d: Dictionary in [UITheme.ART_ICON_MAP, UITheme.ROLE_ICON_MAP]:
			for iv: Variant in map_d.values():
				var ik: String = str(iv)
				if not icon_seen.has(ik):
					icon_seen[ik] = true
					hud._theme.get_icon(ik)
		for extra_ik: String in ["art_heal", "art_taunt", "art_buff", "art_shield", "art_burst", "art_pierce", "art_slash", "art_whirl", "ui_windbell"]:
			if not icon_seen.has(extra_ik):
				icon_seen[extra_ik] = true
				hud._theme.get_icon(extra_ik)


func resolve_cutin_texture(hero_id: String) -> Dictionary:
	var clean_h: String = hero_id.strip_edges().to_lower()
	if clean_h.is_empty():
		clean_h = "aren"
	if hud._cutin_tex_cache.has(clean_h):
		return hud._cutin_tex_cache[clean_h] as Dictionary

	var res_cutin: String = R36_CUTIN_DIR.path_join("cutin_%s.png" % clean_h)
	var abs_cutin: String = ProjectSettings.globalize_path(res_cutin)
	var tex: Texture2D = null
	var is_wide_cutin: bool = false

	if ResourceLoader.exists(res_cutin):
		var r_v: Resource = ResourceLoader.load(res_cutin)
		if r_v is Texture2D:
			tex = r_v as Texture2D
			is_wide_cutin = tex.get_width() >= 700
	elif FileAccess.file_exists(abs_cutin):
		var img: Image = Image.load_from_file(abs_cutin)
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
			is_wide_cutin = tex.get_width() >= 700

	if tex == null:
		var fb_p: String = "res://assets/portraits/%s_3.png" % clean_h
		var abs_fb: String = ProjectSettings.globalize_path(fb_p)
		var fb_img: Image = null
		if FileAccess.file_exists(abs_fb):
			fb_img = Image.load_from_file(abs_fb)
		elif ResourceLoader.exists(fb_p):
			var r_fb: Resource = ResourceLoader.load(fb_p)
			if r_fb is Texture2D:
				fb_img = (r_fb as Texture2D).get_image()
		if fb_img != null and not fb_img.is_empty():
			tex = ImageTexture.create_from_image(_apply_diagonal_feather_mask(fb_img))
			is_wide_cutin = false

	if tex == null and hud._theme != null:
		tex = hud._theme.resolve_portrait(clean_h)
		is_wide_cutin = false

	var out: Dictionary = {"tex": tex, "is_wide": is_wide_cutin}
	hud._cutin_tex_cache[clean_h] = out
	return out


static func _apply_diagonal_feather_mask(src: Image) -> Image:
	var img: Image = src.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var w: int = img.get_width()
	var h: int = img.get_height()
	for y: int in range(h):
		var ny: float = float(y) / float(maxi(1, h - 1))
		var left_edge: float = (1.0 - ny) * 0.16
		var right_edge: float = 1.0 - ny * 0.16
		for x: int in range(w):
			var nx: float = float(x) / float(maxi(1, w - 1))
			var a_left: float = smoothstep(left_edge, left_edge + 0.08, nx)
			var a_right: float = smoothstep(right_edge, right_edge - 0.08, nx)
			var c: Color = img.get_pixel(x, y)
			c.a *= a_left * a_right
			img.set_pixel(x, y, c)
	return img


func show_cinema_cutin(hero_id: String, art_name: String, step_idx: int, mult: float, elem_hex: String) -> void:
	if hud._r41_seal_cutscene_active:
		hide_cinema_cutin()
		if hud._cutin_layer != null:
			hud._cutin_layer.visible = false
		return
	if hud._cutin_layer == null or hud._cutin_panel == null:
		return
	var clean_h: String = hero_id.strip_edges().to_lower()
	if clean_h.is_empty():
		clean_h = "aren"
	var elem_col: Color = Color(elem_hex) if (elem_hex.begins_with("#") and (elem_hex.length() == 7 or elem_hex.length() == 9)) else Color("#64F5C8")

	hud._cutin_last_hero = clean_h
	hud._cutin_last_art = art_name
	var cpanel: _R36CutinCanvas = hud._cutin_panel as _R36CutinCanvas
	if cpanel != null and not cpanel.elem_color.is_equal_approx(elem_col):
		cpanel.elem_color = elem_col
		cpanel.queue_redraw()

	if hud._cutin_art_rects.has(clean_h):
		if hud._cutin_art_rect != null:
			hud._cutin_art_rect.visible = false
		for hk: String in hud._cutin_art_rects.keys():
			var tr_h: TextureRect = hud._cutin_art_rects[hk] as TextureRect
			if tr_h != null:
				tr_h.visible = true
				tr_h.modulate.a = 1.0 if (hk == clean_h) else 0.0
	elif hud._cutin_art_rect != null:
		for hk2: String in hud._cutin_art_rects.keys():
			var tr_h2: TextureRect = hud._cutin_art_rects[hk2] as TextureRect
			if tr_h2 != null:
				tr_h2.modulate.a = 0.0
		var art_info: Dictionary = resolve_cutin_texture(clean_h)
		hud._cutin_art_rect.texture = art_info.get("tex", null) as Texture2D
		hud._cutin_art_rect.set_meta("is_wide", bool(art_info.get("is_wide", false)))
		hud._cutin_art_rect.visible = true

	if hud._cutin_step_lbl != null:
		hud._cutin_step_lbl.text = "第 %d 奏 · %.1fx" % [maxi(1, step_idx), mult]
	if hud._cutin_hero_lbl != null:
		hud._cutin_hero_lbl.text = "%s · 疾风共鸣" % hud._resolve_hero_zh(clean_h)
	if hud._cutin_art_lbl != null:
		hud._cutin_art_lbl.text = "晨风合奏 · %s" % (art_name if not art_name.is_empty() else "疾风连携")
	if hud._cutin_accent_bar != null:
		hud._cutin_accent_bar.color = elem_col.lerp(Color("#FFE47A"), 0.50)

	hud._cutin_active = true
	hud._cutin_elapsed = 0.0
	hud._cutin_layer.visible = true
	hud._cutin_layer.modulate.a = 1.0 if hud._hud_visible else 0.0
	if hud._cutin_layout_scale < 0.0:
		var vp: Vector2 = hud._get_viewport_size_safe()
		layout_cutin(vp, hud._scale_factor(vp))
	update_cutin_anim(0.0)


func hide_cinema_cutin() -> void:
	hud._cutin_active = false
	hud._cutin_elapsed = 0.0
	if hud._cutin_layer != null:
		hud._cutin_layer.modulate.a = 0.0


func update_cutin_anim(real_dt: float) -> void:
	if hud._r41_seal_cutscene_active:
		hide_cinema_cutin()
		if hud._cutin_layer != null:
			hud._cutin_layer.visible = false
		return
	if not hud._cutin_active or hud._cutin_layer == null or hud._cutin_panel == null:
		return
	var vp: Vector2 = hud._get_viewport_size_safe()
	var s: float = hud._scale_factor(vp)
	var pw: float = hud._cutin_panel.size.x
	var target_x: float = (vp.x - pw) * 0.5
	var target_y: float = roundf(vp.y * 0.120)

	if hud._cutin_showcase_pinned:
		hud._cutin_panel.position = Vector2(target_x, target_y)
		hud._cutin_panel.modulate.a = 1.0
		hud._cutin_layer.visible = hud._hud_visible
		return

	hud._cutin_elapsed += real_dt
	var total_dur: float = R36_CUTIN_SLIDE_IN_SEC + R36_CUTIN_HOLD_SEC + R36_CUTIN_SLIDE_OUT_SEC
	if hud._cutin_elapsed >= total_dur:
		hide_cinema_cutin()
		return

	var slide_x: float = 0.0
	var alpha: float = 1.0
	if hud._cutin_elapsed < R36_CUTIN_SLIDE_IN_SEC:
		var t_in: float = clampf(hud._cutin_elapsed / R36_CUTIN_SLIDE_IN_SEC, 0.0, 1.0)
		var ease_in: float = 1.0 - pow(1.0 - t_in, 3.0)
		slide_x = lerpf(-280.0 * s, 0.0, ease_in)
		alpha = clampf(t_in * 1.4, 0.0, 1.0)
	elif hud._cutin_elapsed > R36_CUTIN_SLIDE_IN_SEC + R36_CUTIN_HOLD_SEC:
		var t_out: float = clampf((hud._cutin_elapsed - (R36_CUTIN_SLIDE_IN_SEC + R36_CUTIN_HOLD_SEC)) / R36_CUTIN_SLIDE_OUT_SEC, 0.0, 1.0)
		slide_x = lerpf(0.0, 220.0 * s, t_out * t_out)
		alpha = 1.0 - t_out

	hud._cutin_panel.position = Vector2(target_x + slide_x, target_y)
	hud._cutin_panel.modulate.a = alpha
	hud._cutin_layer.visible = hud._hud_visible


func layout_cutin(vp: Vector2, s: float) -> void:
	if hud._cutin_panel == null:
		return
	var pw: float = roundf(minf(1160.0 * s, vp.x - 180.0 * s))
	var ph: float = roundf(clampf(vp.y * 0.122, 126.0 * s, 136.0 * s))
	var layout_sig: float = s + vp.x * 0.0001 + vp.y * 0.00001
	var need_style: bool = absf(layout_sig - hud._cutin_layout_scale) > 0.00005
	if need_style:
		hud._cutin_layout_scale = layout_sig
		var cpanel: _R36CutinCanvas = hud._cutin_panel as _R36CutinCanvas
		if cpanel != null:
			cpanel.slant_px = roundf(42.0 * s)
		hud._cutin_panel.size = Vector2(pw, ph)
		hud._cutin_panel.position = Vector2((vp.x - pw) * 0.5, roundf(vp.y * 0.120))
		hud._cutin_panel.queue_redraw()
		for tr_entry: Variant in hud._cutin_art_rects.values():
			var tr_e: TextureRect = tr_entry as TextureRect
			if tr_e != null:
				if bool(tr_e.get_meta("is_wide", false)):
					tr_e.position = Vector2(roundf(18.0 * s), roundf(3.0 * s))
					tr_e.size = Vector2(roundf((ph - 6.0 * s) * 3.85), ph - roundf(6.0 * s))
				else:
					tr_e.position = Vector2(roundf(48.0 * s), roundf(4.0 * s))
					tr_e.size = Vector2(roundf(ph * 1.45), ph - roundf(8.0 * s))
		if hud._cutin_art_rect != null:
			hud._cutin_art_rect.position = Vector2(roundf(18.0 * s), roundf(3.0 * s))
			hud._cutin_art_rect.size = Vector2(roundf((ph - 6.0 * s) * 3.85), ph - roundf(6.0 * s))

		var text_x: float = roundf(pw * 0.34)
		if hud._cutin_step_pill != null:
			hud._apply_lbl(hud._cutin_step_lbl, hud._font_callout_crit if hud._font_callout_crit != null else hud._font_ui, roundi(21.0 * s), Color("#FFE47A"), true)
			hud._cutin_step_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			hud._cutin_step_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			var pill_sz: Vector2 = Vector2(roundf(166.0 * s), roundf(36.0 * s))
			hud._cutin_step_pill.custom_minimum_size = pill_sz
			hud._cutin_step_pill.size = pill_sz
			hud._cutin_step_pill.position = Vector2(pw - pill_sz.x - roundf(62.0 * s), roundf((ph - pill_sz.y) * 0.5))
		if hud._cutin_hero_lbl != null:
			hud._apply_lbl(hud._cutin_hero_lbl, hud._font_ui, roundi(16.0 * s), Color("#9AE9F5"), true)
			hud._cutin_hero_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
			hud._cutin_hero_lbl.position = Vector2(text_x, roundf(18.0 * s))
			hud._cutin_hero_lbl.size = Vector2(roundf(pw * 0.36), roundf(24.0 * s))
		if hud._cutin_art_lbl != null:
			hud._apply_lbl(hud._cutin_art_lbl, hud._font_ui, roundi(34.0 * s), UIHud.COL_INK_ON_DEEP, true)
			hud._cutin_art_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
			hud._cutin_art_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03, 0.96))
			hud._cutin_art_lbl.add_theme_constant_override("outline_size", 7)
			hud._cutin_art_lbl.position = Vector2(text_x, roundf(44.0 * s))
			hud._cutin_art_lbl.size = Vector2(roundf(pw * 0.44), roundf(48.0 * s))
		if hud._cutin_accent_bar != null:
			hud._cutin_accent_bar.position = Vector2(text_x, roundf(98.0 * s))
			hud._cutin_accent_bar.size = Vector2(roundf(pw * 0.38), roundf(4.0 * s))
		configure_callout_buckets(s)


# ---------------------------------------------------------------------------
# Non-Blocking Auto-Fading Battle Result Banner
# ---------------------------------------------------------------------------
static func _set_mouse_ignore_recursive(root_node: Node) -> void:
	if root_node == null:
		return
	if root_node is Control:
		(root_node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for ch: Node in root_node.get_children():
		_set_mouse_ignore_recursive(ch)


func build_victory_modal() -> void:
	hud._r35_victory_backdrop = ColorRect.new()
	hud._r35_victory_backdrop.name = "R35VictoryBackdrop"
	hud._r35_victory_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud._r35_victory_backdrop.color = Color(0.847, 0.925, 0.980, 0.0)
	hud._r35_victory_backdrop.visible = false
	hud._r35_victory_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._r35_victory_backdrop.z_index = 10
	hud._root.add_child(hud._r35_victory_backdrop)

	hud._r35_victory_panel = PanelContainer.new()
	hud._r35_victory_panel.name = "R35VictoryResultBanner"
	hud._r35_victory_panel.visible = false
	hud._r35_victory_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._r35_victory_panel.z_index = 11
	hud._r35_victory_panel.add_theme_stylebox_override("panel", hud._sb_banner_bright_victory)
	hud._root.add_child(hud._r35_victory_panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.name = "ResultBannerVBox"
	hud._r35_victory_panel.add_child(vb)

	var top_hb: HBoxContainer = HBoxContainer.new()
	top_hb.name = "ResultHeaderRow"
	vb.add_child(top_hb)

	hud._vic_title_lbl = Label.new()
	hud._vic_title_lbl.name = "ResultTitleLabel"
	hud._vic_title_lbl.text = "战斗胜利 · 晨风凯旋"
	top_hb.add_child(hud._vic_title_lbl)

	var hdr_sp: Control = Control.new()
	hdr_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hb.add_child(hdr_sp)

	hud._vic_sub_lbl = Label.new()
	hud._vic_sub_lbl.name = "ResultStatusLabel"
	hud._vic_sub_lbl.text = "奖励已自动入账"
	hud._vic_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top_hb.add_child(hud._vic_sub_lbl)

	var stats_hb: HBoxContainer = HBoxContainer.new()
	stats_hb.name = "ResultStatBadgesRow"
	stats_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(stats_hb)

	hud._vic_stat_prefixes.clear()
	hud._vic_stat_vals.clear()
	var stat_prefixes: Array[String] = ["EXP", "宿营", "WP", "SP", ""]
	for bi: int in range(stat_prefixes.size()):
		var card: PanelContainer = PanelContainer.new()
		card.name = "ResultBadge_%d" % bi
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", hud._sb_banner_badge_bright)
		stats_hb.add_child(card)

		var chb: HBoxContainer = HBoxContainer.new()
		chb.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(chb)

		var plbl: Label = Label.new()
		plbl.text = stat_prefixes[bi]
		plbl.visible = not stat_prefixes[bi].is_empty()
		chb.add_child(plbl)
		hud._vic_stat_prefixes.append(plbl)

		var vlbl: Label = Label.new()
		vlbl.text = "+0 G" if bi == 4 else "+0"
		chb.add_child(vlbl)
		hud._vic_stat_vals.append(vlbl)

	hud._vic_levelup_lbl = Label.new()
	hud._vic_levelup_lbl.name = "ResultLevelUpLabel"
	hud._vic_levelup_lbl.text = ""
	hud._vic_levelup_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud._vic_levelup_lbl.clip_text = true
	hud._vic_levelup_lbl.visible = false
	vb.add_child(hud._vic_levelup_lbl)

	hud._vic_loot_hbox = HBoxContainer.new()
	hud._vic_loot_hbox.name = "ResultLootRow"
	hud._vic_loot_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hud._vic_loot_hbox.visible = false
	vb.add_child(hud._vic_loot_hbox)

	hud._vic_loot_slots.clear()
	for _li: int in range(6):
		var lpanel: PanelContainer = PanelContainer.new()
		lpanel.name = "ResultLootPill_%d" % _li
		lpanel.visible = false
		lpanel.add_theme_stylebox_override("panel", hud._sb_loot_rarity_cache.get("rare", hud._sb_banner_badge_bright) as StyleBoxFlat)
		hud._vic_loot_hbox.add_child(lpanel)

		var lhb: HBoxContainer = HBoxContainer.new()
		lhb.alignment = BoxContainer.ALIGNMENT_CENTER
		lpanel.add_child(lhb)

		var lic: TextureRect = TextureRect.new()
		lic.texture = hud._theme.get_icon("ui_bag")
		lic.custom_minimum_size = Vector2(32.0, 32.0)
		lic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		lic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lhb.add_child(lic)

		var lnm: Label = Label.new()
		lnm.text = ""
		lhb.add_child(lnm)
		hud._vic_loot_slots.append({"panel": lpanel, "hbox": lhb, "icon": lic, "lbl": lnm})

	hud._vic_timer_bar = ProgressBar.new()
	hud._vic_timer_bar.name = "ResultCountdownBar"
	hud._vic_timer_bar.show_percentage = false
	hud._vic_timer_bar.max_value = 1.0
	hud._vic_timer_bar.value = 1.0
	hud._vic_timer_bar.custom_minimum_size = Vector2(0.0, 3.0)
	hud._vic_timer_bar.add_theme_stylebox_override("background", hud._sb_banner_timer_bg)
	hud._vic_timer_bar.add_theme_stylebox_override("fill", hud._sb_banner_timer_fill)
	vb.add_child(hud._vic_timer_bar)

	_set_mouse_ignore_recursive(hud._r35_victory_panel)


func show_battle_result_banner(result: Dictionary) -> void:
	if hud._r35_victory_panel == null:
		return
	clear_combat_callouts()
	var outcome: String = str(result.get("outcome", "victory")).to_lower()
	var is_vic: bool = (outcome == "victory")
	var is_escape: bool = (outcome in ["escape", "fled", "flee"])
	hud._victory_open = false
	hud._result_banner_visible = true
	hud._result_banner_elapsed = 0.0

	hud._r35_victory_panel.add_theme_stylebox_override("panel", hud._sb_banner_bright_victory if is_vic else hud._sb_banner_bright_retreat)
	hud._r35_victory_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)

	var s: float = hud._scale_factor(hud._get_viewport_size_safe())
	if hud._vic_title_lbl != null:
		if is_vic:
			hud._vic_title_lbl.text = "战斗胜利 · 晨风凯旋"
			hud._apply_lbl(hud._vic_title_lbl, hud._font_ui, roundi(18.0 * s), UIHud.COL_CELADON_INK)
		elif is_escape:
			hud._vic_title_lbl.text = "脱离战斗"
			hud._apply_lbl(hud._vic_title_lbl, hud._font_ui, roundi(18.0 * s), UIHud.COL_INK_WALNUT_MUTED)
		else:
			hud._vic_title_lbl.text = "战线撤退 · 重整旗鼓"
			hud._apply_lbl(hud._vic_title_lbl, hud._font_ui, roundi(18.0 * s), UIHud.COL_DANGER_CRIMSON_LIGHT)
	if hud._vic_sub_lbl != null:
		hud._vic_sub_lbl.text = "奖励已自动入账" if is_vic else ("已脱离当前遭遇" if is_escape else "全员已安全整备")

	var vals: Array[String] = [
		"+%d" % int(result.get("exp", 0)),
		"+%d" % int(result.get("bonus_exp", 0)),
		"+%d" % int(result.get("wp", 0)),
		"+%d" % int(result.get("sp", 0)),
		"+%d G" % int(result.get("gold", 0)),
	]
	for vi: int in range(mini(vals.size(), hud._vic_stat_vals.size())):
		hud._vic_stat_vals[vi].text = vals[vi]

	var lv_ups_v: Variant = result.get("level_ups", [])
	var lv_texts: Array[String] = []
	if lv_ups_v is Array:
		for luv: Variant in (lv_ups_v as Array):
			if luv is Dictionary:
				var lud: Dictionary = luv as Dictionary
				var hid: String = str(lud.get("hero_id", ""))
				var hnm: String = str(lud.get("name_zh", hid))
				if hnm.is_empty() and hud._rpg_state != null:
					hnm = str(hud._rpg_state.get_hero_record(hid).get("name_zh", hid))
				lv_texts.append("%s 升级至 Lv.%d" % [hnm, int(lud.get("new_level", lud.get("level", 2)))])
	if hud._vic_levelup_lbl != null:
		hud._vic_levelup_lbl.visible = not lv_texts.is_empty()
		hud._vic_levelup_lbl.text = "等级提升：" + "  ·  ".join(lv_texts)

	var entries: Array[Dictionary] = []
	var has_equip_drop: bool = false
	var eqs_v: Variant = result.get("equip_ids", [])
	if eqs_v is Array:
		for eq_v: Variant in (eqs_v as Array):
			var eq_id: String = str(eq_v)
			if eq_id.is_empty():
				continue
			has_equip_drop = true
			var eq_def: Dictionary = hud._rpg_state.get_equipment_def(eq_id) if hud._rpg_state != null else {"id": eq_id, "name_zh": eq_id}
			entries.append({
				"tex": hud._theme.resolve_equipment_icon(eq_def),
				"text": str(eq_def.get("name_zh", eq_id)),
				"rarity": str(eq_def.get("rarity", "rare")),
			})
	var loot_v: Variant = result.get("loot_items", [])
	if loot_v is Array:
		for lv_item: Variant in (loot_v as Array):
			if lv_item is Dictionary:
				var ld: Dictionary = lv_item as Dictionary
				var iid: String = str(ld.get("item_id", ""))
				if iid.is_empty():
					continue
				var idef: Dictionary = hud._rpg_state.get_item_def(iid) if hud._rpg_state != null else {"id": iid, "name_zh": iid}
				var qty: int = maxi(1, int(ld.get("qty", 1)))
				entries.append({
					"tex": hud._theme.resolve_item_icon(idef),
					"text": "%s x%d" % [str(idef.get("name_zh", iid)), qty],
					"rarity": str(idef.get("rarity", "common")),
				})

	for si: int in range(hud._vic_loot_slots.size()):
		var slot: Dictionary = hud._vic_loot_slots[si]
		var lp: PanelContainer = slot["panel"] as PanelContainer
		if si < entries.size():
			var ent: Dictionary = entries[si]
			var rkey: String = str(ent["rarity"]).to_lower()
			var r_sb: StyleBoxFlat = hud._sb_loot_rarity_cache.get(rkey, null) as StyleBoxFlat
			if r_sb == null:
				r_sb = hud._theme.make_menu_slot_style(rkey, false)
				r_sb.content_margin_left = 7.0
				r_sb.content_margin_right = 7.0
				r_sb.content_margin_top = 3.0
				r_sb.content_margin_bottom = 3.0
				hud._sb_loot_rarity_cache[rkey] = r_sb
			lp.visible = true
			lp.add_theme_stylebox_override("panel", r_sb)
			(slot["icon"] as TextureRect).texture = ent["tex"] as Texture2D
			(slot["lbl"] as Label).text = str(ent["text"])
		else:
			lp.visible = false

	if hud._vic_loot_hbox != null:
		hud._vic_loot_hbox.visible = not entries.is_empty()

	hud._result_banner_duration = RESULT_BANNER_SPECIAL_SEC if (not lv_texts.is_empty() or has_equip_drop) else RESULT_BANNER_NORMAL_SEC
	if hud._vic_timer_bar != null:
		hud._vic_timer_bar.value = 1.0

	_set_mouse_ignore_recursive(hud._r35_victory_panel)
	hud._apply_layout()
	hud._sync_component_visibility()


func hide_battle_result_banner() -> void:
	hud._victory_open = false
	hud._result_banner_visible = false
	hud._result_banner_elapsed = 0.0
	if hud._r35_victory_panel != null:
		hud._r35_victory_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)
	hud._sync_component_visibility()


func step_result_banner(delta: float) -> void:
	if hud._result_banner_visible and hud._r35_victory_panel != null:
		hud._result_banner_elapsed += maxf(0.0, delta)
		var rem: float = maxf(0.0, hud._result_banner_duration - hud._result_banner_elapsed)
		if hud._vic_timer_bar != null:
			hud._vic_timer_bar.value = clampf(rem / maxf(0.1, hud._result_banner_duration), 0.0, 1.0)
		if rem <= RESULT_BANNER_FADE_SEC:
			hud._r35_victory_panel.modulate.a = clampf(rem / RESULT_BANNER_FADE_SEC, 0.0, 1.0)
		else:
			hud._r35_victory_panel.modulate.a = 1.0
		if hud._result_banner_elapsed >= hud._result_banner_duration:
			hide_battle_result_banner()


func layout_victory_banner(vp: Vector2, s: float, margin: float) -> void:
	if hud._r35_victory_panel == null:
		return
	var vw: float = roundf(660.0 * s)
	var vb: VBoxContainer = hud._r35_victory_panel.get_node_or_null("ResultBannerVBox") as VBoxContainer
	if vb != null:
		vb.add_theme_constant_override("separation", roundi(6.0 * s))
		var stats_hb: HBoxContainer = vb.get_node_or_null("ResultStatBadgesRow") as HBoxContainer
		if stats_hb != null:
			stats_hb.add_theme_constant_override("separation", roundi(8.0 * s))
	if hud._vic_title_lbl != null:
		if hud._font_ui != null:
			hud._vic_title_lbl.add_theme_font_override("font", hud._font_ui)
		hud._vic_title_lbl.add_theme_font_size_override("font_size", roundi(18.0 * s))
		if not hud._vic_title_lbl.has_theme_color_override("font_color"):
			hud._vic_title_lbl.add_theme_color_override("font_color", UIHud.COL_CELADON_INK)
	hud._apply_lbl(hud._vic_sub_lbl, hud._font_ui, roundi(12.5 * s), UIHud.COL_INK_WALNUT_MUTED)
	for bi: int in range(hud._vic_stat_vals.size()):
		if bi < hud._vic_stat_prefixes.size():
			hud._apply_lbl(hud._vic_stat_prefixes[bi], hud._font_ui, roundi(12.0 * s), UIHud.COL_INK_WALNUT_MUTED)
		var val_col: Color = UIHud.COL_GOLD_INK_LIGHT if bi == 4 else UIHud.COL_CELADON_INK
		hud._apply_lbl(hud._vic_stat_vals[bi], hud._font_num_extra_r35, roundi(15.0 * s), val_col)
		var chb: HBoxContainer = hud._vic_stat_vals[bi].get_parent() as HBoxContainer
		if chb != null:
			chb.add_theme_constant_override("separation", roundi(4.0 * s))
	hud._apply_lbl(hud._vic_levelup_lbl, hud._font_ui, roundi(13.0 * s), Color("#176B46"))
	if hud._vic_loot_hbox != null:
		hud._vic_loot_hbox.add_theme_constant_override("separation", roundi(8.0 * s))
	for slot: Dictionary in hud._vic_loot_slots:
		(slot["icon"] as TextureRect).custom_minimum_size = Vector2(roundf(32.0 * s), roundf(32.0 * s))
		(slot["hbox"] as HBoxContainer).add_theme_constant_override("separation", roundi(5.0 * s))
		hud._apply_lbl(slot["lbl"] as Label, hud._font_ui, roundi(12.5 * s), UIHud.COL_INK_WALNUT)
	if hud._vic_timer_bar != null:
		hud._vic_timer_bar.custom_minimum_size = Vector2(0.0, maxf(3.0, roundf(3.0 * s)))
	hud._r35_victory_panel.custom_minimum_size = Vector2(vw, roundf(122.0 * s))
	hud._r35_victory_panel.reset_size()
	var vmin: Vector2 = hud._r35_victory_panel.get_combined_minimum_size()
	var bw: float = clampf(maxf(vw, vmin.x), vw, vp.x - margin * 2.0)
	hud._r35_victory_panel.size = Vector2(bw, maxf(vmin.y, roundf(122.0 * s)))
	hud._r35_victory_panel.position = Vector2(roundf((vp.x - hud._r35_victory_panel.size.x) * 0.5), roundf(22.0 * s))
