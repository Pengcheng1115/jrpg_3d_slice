extends R36UIHud
class_name R37UIHud

## Round 37 Windchime Emerald Valley & Cloudcliff Highlands HUD:
## - Extends chest progress bar/label to 28 total chests (20 town/harbor/outskirts + 8 highlands).
## - Recognizes Emerald Highlands Zones 6..9 in `set_area_by_position` & dynamic objective banner.
## - Renders a cached 3rd minimap domain (`z <= -290.5`) showing Twin-Canyon Campfire,
##   Emerald Cascade Pool & Lakeside Pavilion, 3-step Sunset Amber Terraces & Windmill,
##   and +26m Cloudcliff Grand Stairway & Sacred Windbell Altar with live chest/NPC/monster blips.

const R37_HIGHLANDS_SWITCH_Z: float = -290.5
const R37_HIGHLANDS_VIEW_CENTER: Vector2 = Vector2(0.0, -374.0)
const R37_HIGHLANDS_VIEW_RADIUS_M: float = 96.0

var _highlands_static_vp: SubViewport = null
var _highlands_static_canvas: _R37HighlandsStaticControl = null
var _highlands_static_sz: Vector2i = Vector2i.ZERO
var _highlands_static_drawn: bool = false


class _R37HighlandsStaticControl extends Control:
	var hud: R37UIHud = null

	func _draw() -> void:
		if hud != null:
			hud._draw_highlands_static_drawn(self)


func _ready() -> void:
	super._ready()
	_chests_total = 28
	set_chest_progress(_chests_opened, 28)
	refresh_r35_explore_hud()


func _build_ui() -> void:
	super._build_ui()
	_init_r37_highlands_static_vp()


func _init_r37_highlands_static_vp() -> void:
	if _highlands_static_vp != null:
		return
	_highlands_static_vp = SubViewport.new()
	_highlands_static_vp.name = "R37MinimapHighlandsStaticVP"
	_highlands_static_vp.transparent_bg = true
	_highlands_static_vp.disable_3d = true
	_highlands_static_vp.gui_disable_input = true
	_highlands_static_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	_highlands_static_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_highlands_static_vp.size = Vector2i(256, 256)
	add_child(_highlands_static_vp)

	_highlands_static_canvas = _R37HighlandsStaticControl.new()
	_highlands_static_canvas.name = "HighlandsStaticBaseCanvas"
	_highlands_static_canvas.hud = self
	_highlands_static_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_highlands_static_canvas.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_highlands_static_canvas.position = Vector2.ZERO
	_highlands_static_canvas.size = Vector2(256.0, 256.0)
	_highlands_static_vp.add_child(_highlands_static_canvas)


func _get_minimap_domain(z_pos: float) -> int:
	if z_pos <= R37_HIGHLANDS_SWITCH_Z:
		return 2
	if z_pos <= R34_OUTSKIRTS_SWITCH_Z:
		return 1
	return 0


func _draw_highlands_static_drawn(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	if sz.x <= 4.0 or sz.y <= 4.0:
		return
	_highlands_static_drawn = true
	_draw_highlands_static_base(canvas)


func _sync_static_minimap_caches(force_sz: Vector2i = Vector2i.ZERO) -> void:
	super._sync_static_minimap_caches(force_sz)
	var target_sz: Vector2i = force_sz
	if target_sz.x < 32 or target_sz.y < 32:
		if _minimap_wrap != null and _minimap_wrap.size.x >= 32.0 and _minimap_wrap.size.y >= 32.0:
			target_sz = Vector2i(int(round(_minimap_wrap.size.x)), int(round(_minimap_wrap.size.y)))
		else:
			return
	if _highlands_static_vp != null and _highlands_static_canvas != null and _highlands_static_sz != target_sz:
		_highlands_static_sz = target_sz
		_highlands_static_drawn = false
		_highlands_static_vp.size = target_sz
		_highlands_static_canvas.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_highlands_static_canvas.position = Vector2.ZERO
		_highlands_static_canvas.size = Vector2(target_sz)
		_highlands_static_canvas.queue_redraw()
		_highlands_static_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func set_area_by_position(
	world_pos: Vector3,
	in_interior: bool = false,
	interior_title: String = "",
	floor_tag: String = ""
) -> void:
	var is_explicit_ext_floor: bool = (not interior_title.is_empty() and ("顶楼" in interior_title or "露台" in interior_title or "花园" in interior_title or "茶园" in interior_title))
	if (not in_interior) and (not is_explicit_ext_floor) and world_pos.z <= R37_HIGHLANDS_SWITCH_Z:
		_in_isolated_pocket = false
		var key: String = ""
		var display: String = ""
		var pill_space: String = "翡翠高地"
		var pill_floor: String = ""
		if world_pos.z <= -396.0 or (world_pos.z <= -382.0 and absf(world_pos.x) <= 22.0):
			key = "r37_cloudcliff_altar"
			display = "翡翠高地 · +26m 云崖风神巨铃祭坛"
			pill_floor = "+26m 云崖风神祭坛"
		elif world_pos.x <= -18.0 and world_pos.z <= -328.0:
			key = "r37_amber_terraces"
			display = "翡翠高地 · +21m 落日琥珀花田与风车"
			pill_floor = "+21m 落日琥珀花田"
		elif world_pos.x >= 20.0 and world_pos.z <= -328.0:
			key = "r37_emerald_cascade"
			display = "翡翠高地 · +12m 翡翠溪瀑与沉水石亭"
			pill_floor = "+12m 翡翠溪瀑水亭"
		else:
			key = "r37_windchime_canyon"
			display = "翡翠高地 · +14m 风鸣双峡与哨站篝火"
			pill_floor = "+14m 风鸣双峡哨站"

		_in_interior = false
		_interior_title = ""
		if key != _current_area_key:
			var should_anim: bool = not _current_area_key.is_empty()
			_current_area_key = key
			show_area_banner(display, should_anim)
		if not _has_explicit_space_floor and _space_floor_lbl != null:
			_space_title_text = pill_space
			_floor_label_text = pill_floor
			var next_txt: String = "%s · %s" % [pill_space, pill_floor]
			if _space_floor_lbl.text != next_txt:
				_space_floor_lbl.text = next_txt
				var vp: Vector2 = _get_viewport_size_safe()
				var s: float = _scale_factor(vp)
				_layout_r31_pills(s, roundf(24.0 * s))
				_sync_component_visibility()
		if _space_floor_panel != null and _space_floor_panel.visible:
			_space_floor_panel.visible = false
		if _banner_panel != null and _banner_panel.visible:
			_banner_panel.visible = false
		if _banner_lbl != null:
			_sync_zone_ribbon_from_banner(display)
		_update_objective_label()
		if _minimap_wrap != null and _minimap_wrap.visible != (_hud_visible and (not _in_combat_hud) and (not _cinema_mode_active)):
			_minimap_wrap.visible = _hud_visible and (not _in_combat_hud) and (not _cinema_mode_active)
		return

	super.set_area_by_position(world_pos, in_interior, interior_title, floor_tag)


func _update_objective_label() -> void:
	if _obj_lbl == null:
		return
	if _objective_override.is_empty():
		if _player_pos.z <= -396.0:
			var alt_txt: String = "目标 · 挑战云崖巨像 · 瞻仰风神巨铃 [R]"
			if alt_txt != _prev_obj_txt:
				_prev_obj_txt = alt_txt
				_obj_lbl.text = alt_txt
			return
		elif _player_pos.z <= R37_HIGHLANDS_SWITCH_Z:
			var hl_txt: String = "目标 · 探索风鸣翠谷 · 攀登云崖祭坛"
			if hl_txt != _prev_obj_txt:
				_prev_obj_txt = hl_txt
				_obj_lbl.text = hl_txt
			return
	super._update_objective_label()


func update_player_pose(
	world_pos: Vector3,
	player_yaw_deg: float,
	cam_yaw_deg: float = 0.0,
	in_interior: bool = false
) -> void:
	var prev_dom: int = _get_minimap_domain(_player_pos.z)
	var next_dom: int = _get_minimap_domain(world_pos.z)
	super.update_player_pose(world_pos, player_yaw_deg, cam_yaw_deg, in_interior)
	if prev_dom != next_dom:
		var in_subvp: bool = _minimap_canvas != null and (_minimap_canvas.get_parent() is SubViewport)
		if _minimap_arrow_overlay != null:
			_minimap_arrow_overlay.queue_redraw()
		if not in_subvp and _minimap_canvas != null:
			_minimap_canvas.queue_redraw()


func _draw_minimap_arrow_overlay(canvas: Control) -> void:
	if _player_pos.z <= R37_HIGHLANDS_SWITCH_Z:
		var sz: Vector2 = canvas.size
		if sz.x <= 4.0 or sz.y <= 4.0:
			return
		var center: Vector2 = sz * 0.5
		var r_inner: float = sz.x * 0.362
		var px_per_m: float = r_inner / R37_HIGHLANDS_VIEW_RADIUS_M
		_draw_player_arrow(canvas, R37_HIGHLANDS_VIEW_CENTER, center, r_inner, px_per_m, sz)
		return
	super._draw_minimap_arrow_overlay(canvas)


func _draw_minimap_contents(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	if sz.x <= 4.0 or sz.y <= 4.0:
		return
	if _player_pos.z <= R37_HIGHLANDS_SWITCH_Z:
		_draw_highlands_minimap(canvas)
		return
	super._draw_minimap_contents(canvas)


func _draw_highlands_minimap(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	var center: Vector2 = sz * 0.5
	var r_inner: float = sz.x * 0.362
	var map_wc: Vector2 = R37_HIGHLANDS_VIEW_CENTER
	var view_r: float = R37_HIGHLANDS_VIEW_RADIUS_M
	var px_per_m: float = r_inner / view_r
	var target_sz: Vector2i = Vector2i(maxi(64, int(round(sz.x))), maxi(64, int(round(sz.y))))

	if _highlands_static_sz != target_sz:
		_sync_static_minimap_caches(target_sz)

	if _highlands_static_vp != null and _highlands_static_drawn and _highlands_static_sz == target_sz and _highlands_static_vp.render_target_update_mode == SubViewport.UPDATE_DISABLED:
		canvas.draw_texture_rect(_highlands_static_vp.get_texture(), Rect2(Vector2.ZERO, sz), false)
	else:
		_draw_highlands_static_base(canvas)

	_draw_chest_dots(canvas, map_wc, center, r_inner, px_per_m)
	_draw_npc_dots(canvas, map_wc, center, r_inner, px_per_m)
	_draw_monster_blips(canvas, map_wc, center, r_inner, px_per_m)
	if not _uses_arrow_overlay():
		_draw_player_arrow(canvas, map_wc, center, r_inner, px_per_m, sz)


func _draw_highlands_static_base(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	var center: Vector2 = sz * 0.5
	var r_inner: float = sz.x * 0.362
	var map_wc: Vector2 = R37_HIGHLANDS_VIEW_CENTER
	var px_per_m: float = r_inner / R37_HIGHLANDS_VIEW_RADIUS_M

	# 1. Surrounding misty mountain abyss backdrop & highland emerald plateau
	canvas.draw_circle(center, r_inner, Color("#6D7F6B"))
	var hl_poly: PackedVector2Array = _rect_xz_to_screen_poly(-86.0, 86.0, -456.0, -294.0, map_wc, center, px_per_m)
	var hl_c: PackedVector2Array = _clip_poly_to_circle(hl_poly, center, r_inner - 1.2)
	if hl_c.size() >= 3:
		canvas.draw_colored_polygon(hl_c, Color("#99BA7C"))
		_draw_poly_outline(canvas, hl_c, Color("#566D43"), 1.2)

	# Outskirts south pass corridor link
	var pass_poly: PackedVector2Array = _rect_xz_to_screen_poly(-14.0, 14.0, -296.0, -276.0, map_wc, center, px_per_m)
	var pass_c: PackedVector2Array = _clip_poly_to_circle(pass_poly, center, r_inner - 1.2)
	if pass_c.size() >= 3:
		canvas.draw_colored_polygon(pass_c, Color("#E3D3B2"))
		_draw_poly_outline(canvas, pass_c, Color("#6C5135"), 1.0)

	# 2. Zone 7 Emerald Pool, Waterfall (72,-376), Timber Bridge & Lakeside Pavilion
	var pool_poly: PackedVector2Array = _rect_xz_to_screen_poly(28.0, 78.0, -394.0, -340.0, map_wc, center, px_per_m)
	var pool_c: PackedVector2Array = _clip_poly_to_circle(pool_poly, center, r_inner - 1.2)
	if pool_c.size() >= 3:
		canvas.draw_colored_polygon(pool_c, Color("#2FA6B8"))
		_draw_poly_outline(canvas, pool_c, Color("#1A6674"), 1.1)

	var wf_pt: Vector2 = center + (Vector2(72.0, -376.0) - map_wc) * px_per_m
	if wf_pt.distance_to(center) <= r_inner - 2.5:
		canvas.draw_circle(wf_pt, maxf(3.2, 4.5 * px_per_m), Color("#9CF6FF"))

	var pav_poly: PackedVector2Array = _rect_xz_to_screen_poly(42.0, 54.0, -370.0, -358.0, map_wc, center, px_per_m)
	var pav_c: PackedVector2Array = _clip_poly_to_circle(pav_poly, center, r_inner - 1.2)
	if pav_c.size() >= 3:
		canvas.draw_colored_polygon(pav_c, Color("#EAE0C8"))
		_draw_poly_outline(canvas, pav_c, Color("#6D5337"), 1.0)

	var tb_poly: PackedVector2Array = _segment_box_to_screen_poly(Vector2(28.0, -364.0), Vector2(42.4, -364.0), 4.0, map_wc, center, px_per_m)
	var tb_c: PackedVector2Array = _clip_poly_to_circle(tb_poly, center, r_inner - 1.2)
	if tb_c.size() >= 3:
		canvas.draw_colored_polygon(tb_c, Color("#B97A42"))
		_draw_poly_outline(canvas, tb_c, Color("#4D2F18"), 1.0)

	# 3. Zone 8 Three-step Sunset Amber Flower Terraces & Windmill (-56,-382)
	var tiers: Array = [
		[-78.0, -24.0, -396.0, -330.0, Color("#DFA347")],
		[-76.0, -34.0, -394.0, -344.0, Color("#EBBE5B")],
		[-72.0, -44.0, -392.0, -362.0, Color("#F5D576")],
	]
	for t_v: Variant in tiers:
		var ta: Array = t_v as Array
		var tp: PackedVector2Array = _rect_xz_to_screen_poly(float(ta[0]), float(ta[1]), float(ta[2]), float(ta[3]), map_wc, center, px_per_m)
		var tc: PackedVector2Array = _clip_poly_to_circle(tp, center, r_inner - 1.2)
		if tc.size() >= 3:
			canvas.draw_colored_polygon(tc, ta[4] as Color)
			_draw_poly_outline(canvas, tc, Color("#8D6D34"), 0.9)

	var wm_pt: Vector2 = center + (Vector2(-56.0, -382.0) - map_wc) * px_per_m
	var wm_r: float = clampf(4.6 * px_per_m, 4.0, 7.2)
	if wm_pt.distance_to(center) + wm_r <= r_inner - 1.5:
		canvas.draw_circle(wm_pt, wm_r, Color("#EFE0C0"))
		canvas.draw_arc(wm_pt, wm_r, 0.0, TAU, 16, Color("#4B321F"), 1.2, true)
		canvas.draw_circle(wm_pt, wm_r * 0.42, Color("#C45A36"))

	# 4. Central Cobble Road, Zone 9 Grand Stairway & +26m Cloudcliff Altar Arena
	var road_poly: PackedVector2Array = _segment_box_to_screen_poly(Vector2(0.0, -296.0), Vector2(0.0, -382.0), 7.2, map_wc, center, px_per_m)
	var road_c: PackedVector2Array = _clip_poly_to_circle(road_poly, center, r_inner - 1.2)
	if road_c.size() >= 3:
		canvas.draw_colored_polygon(road_c, Color("#EAE0C5"))
		_draw_poly_outline(canvas, road_c, Color("#7A5E3E"), 1.0)

	var stair_poly: PackedVector2Array = _rect_xz_to_screen_poly(-8.0, 8.0, -408.0, -382.0, map_wc, center, px_per_m)
	var stair_c: PackedVector2Array = _clip_poly_to_circle(stair_poly, center, r_inner - 1.2)
	if stair_c.size() >= 3:
		canvas.draw_colored_polygon(stair_c, Color("#DFD1B4"))
		_draw_poly_outline(canvas, stair_c, Color("#73593D"), 1.0)

	var arena_c: Vector2 = center + (Vector2(0.0, -430.0) - map_wc) * px_per_m
	var arena_r: float = 22.0 * px_per_m
	if arena_c.distance_to(center) - arena_r <= r_inner:
		canvas.draw_circle(arena_c, arena_r, Color("#EDE0C4"))
		canvas.draw_arc(arena_c, arena_r, 0.0, TAU, 28, Color("#75583B"), 1.3, true)
		canvas.draw_arc(arena_c, arena_r * 0.52, 0.0, TAU, 20, Color("#B48C48"), 1.0, true)

	# 5. Zone 6 Campfire + Windbell Altar Landmarks
	var camp_pt: Vector2 = center + (Vector2(-10.5, -314.0) - map_wc) * px_per_m
	if camp_pt.distance_to(center) <= r_inner - 3.0:
		canvas.draw_circle(camp_pt, 3.2, Color("#4A2210"))
		canvas.draw_circle(camp_pt, 2.2, Color("#FF8826"))
		canvas.draw_circle(camp_pt, 1.0, Color("#FFE875"))

	var arch_pt: Vector2 = center + (Vector2(0.0, -448.0) - map_wc) * px_per_m
	if arch_pt.distance_to(center) <= r_inner - 3.0:
		_draw_star_marker(canvas, arch_pt, clampf(5.4 * px_per_m, 4.8, 7.2), Color("#FFE169"), Color("#4A2B12"), Color("#3BD9E8"))


func get_r37_hud_diagnostics() -> Dictionary:
	var d: Dictionary = get_r36_hud_diagnostics()
	d["highlands_domain"] = (_player_pos.z <= R37_HIGHLANDS_SWITCH_Z)
	d["highlands_static_drawn"] = _highlands_static_drawn
	d["chests_opened"] = _chests_opened
	d["chests_total"] = _chests_total
	return d
