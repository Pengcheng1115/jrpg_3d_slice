extends R26UIStyleAHUD
class_name R29UIHud

## Round 29 Style A UI HUD (Warm Oak & Parchment Storybook) for the Circular High-Craft Windbell Town.
## - True Circular Minimap (minimap_bounds -74..+74) drawing circular stone curtain wall,
##   concentric fountain plaza, inner ring road, north crescent terrace, south emerald harbor bay,
##   windmill, lighthouse, east arena, west clock pavilion, AND all 10 rotated building footprints
##   with distinct warm gold roof markers and door indicators.
## - Dynamic area banner resolving all circular districts, elevation terraces, and 10 interiors in Chinese
##   using LXGWWenKaiGB with zero missing glyphs.
## - Updates [H] help panel for R29 circular town controls (1-9, 0 十大景点与建筑快捷传送).

const R29_CONTRACT_PATH := "res://data/round29/r29_city_contract.json"

const R29_HELP_ROWS := [
	["WASD", "移动角色"],
	["Shift / Space", "冲刺 / 跳跃"],
	["右键 / Q·R", "旋转视角"],
	["滚轮", "缩放视野 (5.5-14m)"],
	["E", "对话 · 商店 · 调查"],
	["B", "行囊与装备"],
	["T", "开关边缘景深"],
	["1 - 9, 0", "十大景点与建筑快捷传送"],
	["H", "展开 / 收起帮助"],
]

const R29_BADGES := {
	"hawk": "铁匠",
	"marta": "掌柜",
	"mia": "烘焙",
	"morris": "镇长",
	"merchant": "行商",
	"bard": "诗人",
	"villager_f": "居民",
	"patron_a": "旅人",
	"patron_b": "食客",
	"owen": "水手",
	"clara": "圣堂",
	"guard_rain": "卫兵",
	"harold": "守望",
	"guild_clerk": "行会",
	"bell_artisan": "工坊",
	"manor_clerk": "书记",
	"alchemy_master": "药师",
	"arena_knight": "教头",
}

var _r29_bound_r: float = 74.0
var _r29_wall_r: float = 62.0
var _r29_central_plaza_r: float = 18.0
var _r29_ring_r0: float = 18.0
var _r29_ring_r1: float = 25.0
var _r29_inner_dist_r1: float = 42.5
var _r29_north_gate_xz: Vector2 = Vector2(0.0, -61.5)
var _r29_lighthouse_xz: Vector2 = Vector2(-28.0, 43.0)
var _r29_arena_xz: Vector2 = Vector2(50.0, 16.0)
var _r29_pavilion_xz: Vector2 = Vector2(-50.0, -18.0)


func _ready() -> void:
	super._ready()
	_refresh_r29_help_rows()


func _refresh_r29_help_rows() -> void:
	for i in range(mini(_help_row_pairs.size(), R29_HELP_ROWS.size())):
		var pair := _help_row_pairs[i]
		(pair["key_lbl"] as Label).text = str(R29_HELP_ROWS[i][0])
		(pair["desc_lbl"] as Label).text = str(R29_HELP_ROWS[i][1])
	for j in range(R29_HELP_ROWS.size(), _help_row_pairs.size()):
		var hbox := _help_row_pairs[j]["hbox"] as Control
		if hbox != null:
			hbox.visible = false


func _load_layout_spec() -> void:
	_spec = {}
	_map_decks.clear()
	_map_bridges.clear()
	_map_stairs.clear()
	_map_buildings.clear()
	_map_doors.clear()
	_map_shops.clear()
	_map_npcs_static.clear()

	var abs_p := ProjectSettings.globalize_path(R29_CONTRACT_PATH)
	var raw := ""
	if FileAccess.file_exists(abs_p):
		raw = FileAccess.get_file_as_string(abs_p)
	elif FileAccess.file_exists(R29_CONTRACT_PATH):
		raw = FileAccess.get_file_as_string(R29_CONTRACT_PATH)
	if not raw.is_empty():
		var parsed: Variant = JSON.parse_string(raw)
		if parsed is Dictionary:
			_spec = parsed as Dictionary

	var mb := _spec.get("minimap_bounds", {}) as Dictionary
	var max_x := absf(float(mb.get("max_x", 74.0)))
	var max_z := absf(float(mb.get("max_z", 74.0)))
	_r29_bound_r = maxf(70.0, maxf(max_x, max_z))

	var rings := _spec.get("rings", {}) as Dictionary
	_r29_central_plaza_r = float(rings.get("central_plaza_r", 18.0))
	_r29_ring_r0 = float(rings.get("inner_ring_road_r0", 18.0))
	_r29_ring_r1 = float(rings.get("inner_ring_road_r1", 25.0))
	_r29_inner_dist_r1 = float(rings.get("inner_district_r1", 42.5))
	_r29_wall_r = float(rings.get("wall_radius", 62.0))

	var lms := _spec.get("landmarks", {}) as Dictionary
	_fountain_xz = _arr_to_vec2(lms.get("fountain", [0.0, 0.0, 0.0]), Vector2.ZERO)
	_r29_north_gate_xz = _arr_to_vec2(lms.get("north_gate", [0.0, 3.6, -61.5]), Vector2(0.0, -61.5))
	_windmill_xz = _arr_to_vec2(lms.get("colossal_windmill", [43.0, 3.6, -46.0]), Vector2(43.0, -46.0))
	_r29_lighthouse_xz = _arr_to_vec2(lms.get("harbor_lighthouse", [-28.0, -2.4, 43.0]), Vector2(-28.0, 43.0))
	_r29_arena_xz = _arr_to_vec2(lms.get("east_arena", [50.0, 0.0, 16.0]), Vector2(50.0, 16.0))
	_r29_pavilion_xz = _arr_to_vec2(lms.get("west_clock_pavilion", [-50.0, 0.0, -18.0]), Vector2(-50.0, -18.0))

	# Stairs (3 North Terrace stairs + 2 South Harbor stairs)
	for ang_deg: float in [-120.0, -90.0, -60.0]:
		var ar := deg_to_rad(ang_deg)
		var d := Vector2(cos(ar), sin(ar))
		_map_stairs.append({"p0": [d.x * 35.5, 0.0, d.y * 35.5], "p1": [d.x * 42.5, 3.6, d.y * 42.5], "width_m": 4.8 if ang_deg != -90.0 else 7.0})
	for ang_deg: float in [74.0, 106.0]:
		var ar := deg_to_rad(ang_deg)
		var d := Vector2(cos(ar), sin(ar))
		_map_stairs.append({"p0": [d.x * 36.8, 0.0, d.y * 36.8], "p1": [d.x * 42.5, -2.4, d.y * 42.5], "width_m": 5.4})

	# All 10 buildings from contract
	var bldgs := _spec.get("buildings", []) as Array
	for b_v in bldgs:
		if not (b_v is Dictionary):
			continue
		var bd := b_v as Dictionary
		var ca := bd.get("center", [0.0, 0.0, 0.0]) as Array
		var sa := bd.get("size", [10.0, 4.5, 8.0]) as Array
		var cx := float(ca[0])
		var cy := float(ca[1])
		var cz := float(ca[2])
		var bw := float(sa[0])
		var bd_z := float(sa[2])
		var yaw := float(bd.get("yaw_deg", 0.0))
		var door_lz := float(bd.get("door_local_z", bd_z * 0.5))
		var door_world := Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(0.0, 0.0, door_lz)
		var tier_tag := "+3.6m" if cy >= 2.0 else ("-2.4m" if cy <= -1.2 else "0m")

		_map_buildings.append({
			"id": str(bd.get("id", "")),
			"name_zh": str(bd.get("name_zh", "")),
			"x": cx,
			"z": cz,
			"w": bw,
			"d": bd_z,
			"yaw_deg": yaw,
			"door_x": cx + door_world.x,
			"door_z": cz + door_world.z,
			"tier": tier_tag,
		})
		_map_doors.append({"pos": [cx + door_world.x, cy, cz + door_world.z], "id": str(bd.get("id", ""))})


static func _arr_to_vec2(arr_v: Variant, def_v: Vector2) -> Vector2:
	if arr_v is Array and (arr_v as Array).size() >= 3:
		var a := arr_v as Array
		return Vector2(float(a[0]), float(a[2]))
	return def_v


static func _annulus_sector_poly(
	center: Vector2,
	r0: float,
	r1: float,
	ang0_deg: float,
	ang1_deg: float,
	segs: int,
	px_per_m: float
) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var a0 := deg_to_rad(ang0_deg)
	var a1 := deg_to_rad(ang1_deg)
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var a := lerpf(a0, a1, t)
		pts.append(center + Vector2(cos(a), sin(a)) * (r1 * px_per_m))
	if r0 > 0.1:
		for i in range(segs, -1, -1):
			var t := float(i) / float(segs)
			var a := lerpf(a0, a1, t)
			pts.append(center + Vector2(cos(a), sin(a)) * (r0 * px_per_m))
	return pts


func _draw_minimap_contents(canvas: Control) -> void:
	var sz := canvas.size
	if sz.x <= 4.0 or sz.y <= 4.0:
		return
	var center := sz * 0.5
	var r_inner := sz.x * 0.362
	var view_radius_m := _r29_bound_r
	var px_per_m := r_inner / view_radius_m
	var map_world_center := Vector2.ZERO

	# 1. Outer countryside & sea background inside circular bezel (-74..+74m)
	canvas.draw_circle(center, r_inner, Color("#B4C697"))

	# South emerald harbor sea beyond quay (r=54..74m, +36..+144 deg)
	var sea_poly := _annulus_sector_poly(center, 46.0, view_radius_m, 34.0, 146.0, 28, px_per_m)
	var sea_clip := _clip_poly_to_circle(sea_poly, center, r_inner - 1.0)
	if sea_clip.size() >= 3:
		canvas.draw_colored_polygon(sea_clip, Color("#2E8F98"))

	# 2. Main circular town ground disc (r = 0..62m)
	canvas.draw_circle(center, _r29_wall_r * px_per_m, Color("#EAD9B7"))

	# 3. North Crescent Upper Terrace (+3.6m, -142..-38 deg, r = 42.5..62m)
	var n_terrace := _annulus_sector_poly(center, _r29_inner_dist_r1, _r29_wall_r, -142.0, -38.0, 26, px_per_m)
	canvas.draw_colored_polygon(n_terrace, Color("#F3E8CE"))
	_draw_poly_outline(canvas, n_terrace, Color("#8E714F"), 1.3)
	# NE Windmill Bastion lobe
	var wm_screen := center + _windmill_xz * px_per_m
	canvas.draw_circle(wm_screen, 9.0 * px_per_m, Color("#F3E8CE"))
	canvas.draw_arc(wm_screen, 9.0 * px_per_m, 0.0, TAU, 18, Color("#8E714F"), 1.2, true)

	# 4. South Crescent Harbor Quay (-2.4m, +42..+138 deg, r = 42.5..57m)
	var s_quay := _annulus_sector_poly(center, _r29_inner_dist_r1, 56.5, 42.0, 138.0, 22, px_per_m)
	canvas.draw_colored_polygon(s_quay, Color("#DECAA4"))
	_draw_poly_outline(canvas, s_quay, Color("#7A5E3E"), 1.3)
	# Two wooden cargo piers extending south into bay
	for pier_x: float in [-11.5, 9.5]:
		var p_poly := _oriented_rect_to_screen_poly(Vector2(pier_x, 60.5), 4.4, 12.0, 0.0, map_world_center, center, px_per_m)
		var pc := _clip_poly_to_circle(p_poly, center, r_inner - 1.5)
		if pc.size() >= 3:
			canvas.draw_colored_polygon(pc, Color("#A47144"))
			_draw_poly_outline(canvas, pc, Color("#4D2F18"), 1.0)

	# 5. Inner 360° Ring Boulevard (r = 18..25.5m)
	canvas.draw_circle(center, 25.5 * px_per_m, Color("#CEB68B"))
	canvas.draw_arc(center, 25.5 * px_per_m, 0.0, TAU, 48, Color("#876947"), 1.2, true)

	# 6. Central Sunburst Plaza (r = 0..18m)
	canvas.draw_circle(center, _r29_central_plaza_r * px_per_m, Color("#EDE0C5"))
	canvas.draw_arc(center, _r29_central_plaza_r * px_per_m, 0.0, TAU, 40, Color("#876947"), 1.2, true)

	# Radial stone avenues toward N/S/E/W + buildings
	for lane_ang: float in [-90.0, -45.0, 0.0, 45.0, 74.0, 106.0, 135.0, 180.0, -135.0]:
		var lr := deg_to_rad(lane_ang)
		var d := Vector2(cos(lr), sin(lr))
		var r_end := 43.0 if (lane_ang in [-90.0, 74.0, 106.0]) else 36.0
		canvas.draw_line(center + d * (18.0 * px_per_m), center + d * (r_end * px_per_m), Color(0.76, 0.65, 0.47, 0.72), maxf(2.0, 3.0 * px_per_m), true)

	# 7. Stairs markers
	for st in _map_stairs:
		var p0a := st.get("p0", [0, 0, 0]) as Array
		var p1a := st.get("p1", [0, 0, 0]) as Array
		var w0 := Vector2(float(p0a[0]), float(p0a[2]))
		var w1 := Vector2(float(p1a[0]), float(p1a[2]))
		var sw := float(st.get("width_m", 4.5))
		var spoly := _segment_box_to_screen_poly(w0, w1, sw, map_world_center, center, px_per_m)
		if spoly.size() >= 3:
			canvas.draw_colored_polygon(spoly, Color("#F6E9CE"))
			_draw_poly_outline(canvas, spoly, Color("#6C4B2F"), 1.0)

	# 8. Circular Stone Curtain Wall (West/North/East arc +38 deg .. +322 deg, leaving South Harbor Bay open)
	var wall_pts := PackedVector2Array()
	const W_SEGS := 48
	for wi in range(W_SEGS + 1):
		var ang := deg_to_rad(lerpf(142.0, 398.0, float(wi) / float(W_SEGS)))
		wall_pts.append(center + Vector2(cos(ang), sin(ang)) * (_r29_wall_r * px_per_m))
	canvas.draw_polyline(wall_pts, Color("#57412E"), maxf(3.0, 2.8 * px_per_m), true)
	canvas.draw_polyline(wall_pts, Color("#A8957C"), maxf(1.6, 1.5 * px_per_m), true)

	# North Gate twin towers & Harbor Bastion towers
	for tw_xz: Vector2 in [
		_r29_north_gate_xz + Vector2(-4.8, 0.0),
		_r29_north_gate_xz + Vector2(4.8, 0.0),
		Vector2(-42.0, 46.0),
		Vector2(42.0, 46.0),
		Vector2(-62.0, 0.0),
		Vector2(62.0, 0.0),
	]:
		var t_pt := center + tw_xz * px_per_m
		canvas.draw_circle(t_pt, maxf(2.6, 2.4 * px_per_m), Color("#57412E"))
		canvas.draw_circle(t_pt, maxf(1.8, 1.6 * px_per_m), Color("#C8B394"))

	# 9. Landmarks: Fountain, East Arena, West Clock Pavilion, Lighthouse, Colossal Windmill
	var f_pt := center + _fountain_xz * px_per_m
	var fr := clampf(3.0 * px_per_m, 3.6, 7.5)
	canvas.draw_circle(f_pt, fr + 1.2, Color("#4B321F"))
	canvas.draw_circle(f_pt, fr, Color("#3DBCC6"))
	canvas.draw_circle(f_pt, fr * 0.42, Color("#E6FCFC"))

	var ar_pt := center + _r29_arena_xz * px_per_m
	canvas.draw_circle(ar_pt, clampf(8.0 * px_per_m, 6.0, 12.0), Color(0.84, 0.72, 0.54, 0.85))
	canvas.draw_arc(ar_pt, clampf(8.0 * px_per_m, 6.0, 12.0), 0.0, TAU, 20, Color("#6C4B2F"), 1.2, true)

	var pv_pt := center + _r29_pavilion_xz * px_per_m
	canvas.draw_circle(pv_pt, clampf(5.2 * px_per_m, 4.5, 9.0), Color("#6C8CAE"))
	canvas.draw_arc(pv_pt, clampf(5.2 * px_per_m, 4.5, 9.0), 0.0, TAU, 16, Color("#3B2212"), 1.2, true)

	var lh_pt := center + _r29_lighthouse_xz * px_per_m
	canvas.draw_circle(lh_pt, clampf(3.2 * px_per_m, 3.8, 7.0), Color("#3B2212"))
	canvas.draw_circle(lh_pt, clampf(2.4 * px_per_m, 2.8, 5.5), Color("#FFE57F"))

	var wm_r := clampf(4.2 * px_per_m, 4.5, 8.5)
	canvas.draw_circle(wm_screen, wm_r, Color("#E8D6B4"))
	canvas.draw_arc(wm_screen, wm_r, 0.0, TAU, 18, Color("#4B321F"), 1.3, true)
	canvas.draw_circle(wm_screen, wm_r * 0.44, Color("#C45A36"))
	for b_ang: float in [0.6, 2.17]:
		var v_off := Vector2(cos(b_ang), sin(b_ang)) * (wm_r * 1.15)
		canvas.draw_line(wm_screen - v_off, wm_screen + v_off, Color("#4B321F"), 1.3, true)

	# 10. All 10 rotated building footprints with warm gold roof markers & door indicators
	for b in _map_buildings:
		var bid := str(b.get("id", ""))
		var bx := float(b.get("x", 0.0))
		var bz := float(b.get("z", 0.0))
		var bw := float(b.get("w", 10.0))
		var bd := float(b.get("d", 8.0))
		var byaw := float(b.get("yaw_deg", 0.0))
		var bpoly := _oriented_rect_to_screen_poly(Vector2(bx, bz), bw, bd, byaw, map_world_center, center, px_per_m)
		var clipped_b := _clip_poly_to_circle(bpoly, center, r_inner - 1.5)
		if clipped_b.size() < 3:
			continue

		var is_active_b := _in_interior and (str(b.get("name_zh", "")) in _interior_title or bid in _interior_title)
		var body_col := Color("#D89E38") if is_active_b else Color("#B85232")
		var edge_col := Color("#FFF4C2") if is_active_b else Color("#3B2212")
		canvas.draw_colored_polygon(clipped_b, body_col)
		_draw_poly_outline(canvas, clipped_b, edge_col, 1.8 if is_active_b else 1.2)

		# Warm gold roof ridge marker along local X
		var rbasis := Basis(Vector3.UP, deg_to_rad(byaw))
		var p_l := rbasis * Vector3(-bw * 0.34, 0.0, 0.0)
		var p_r := rbasis * Vector3(bw * 0.34, 0.0, 0.0)
		var s_l := center + Vector2(bx + p_l.x, bz + p_l.z) * px_per_m
		var s_r := center + Vector2(bx + p_r.x, bz + p_r.z) * px_per_m
		canvas.draw_line(s_l, s_r, Color("#F6CF62"), 1.8, true)

		# Door indicator on front facade (+Z)
		var dp := center + Vector2(float(b.get("door_x", bx)), float(b.get("door_z", bz))) * px_per_m
		if dp.distance_to(center) <= r_inner - 3.0:
			canvas.draw_circle(dp, 2.9, Color("#3B2212"))
			canvas.draw_circle(dp, 1.9, Color("#FFE278"))

	# 11. Live NPCs (emerald dots)
	var npcs_src := _map_npcs_live if not _map_npcs_live.is_empty() else _map_npcs_static
	for np in npcs_src:
		var npt := center + Vector2(float(np.get("x", 0.0)), float(np.get("z", 0.0))) * px_per_m
		if npt.distance_to(center) <= r_inner - 3.5:
			canvas.draw_circle(npt, 2.4, Color("#FFF6E3"))
			canvas.draw_circle(npt, 1.6, Color("#3B9C57"))

	# 12. Player live position & facing arrow
	var p_screen := center + Vector2(_player_pos.x, _player_pos.z) * px_per_m
	if p_screen.distance_to(center) <= r_inner - 2.5:
		var yaw_r := deg_to_rad(_player_yaw_deg)
		var fwd := Vector2(sin(yaw_r), cos(yaw_r)).normalized()
		var right := Vector2(fwd.y, -fwd.x)
		var arrow_r := clampf(sz.x * 0.032, 6.0, 9.5)
		var tip := p_screen + fwd * arrow_r
		var left_w := p_screen - fwd * (arrow_r * 0.65) - right * (arrow_r * 0.62)
		var notch := p_screen - fwd * (arrow_r * 0.25)
		var right_w := p_screen - fwd * (arrow_r * 0.65) + right * (arrow_r * 0.62)
		var arrow_pts := PackedVector2Array([tip, left_w, notch, right_w])
		canvas.draw_colored_polygon(arrow_pts, Color("#D63C27"))
		_draw_poly_outline(canvas, arrow_pts, Color("#FFF6E3"), 1.5)


func set_area_by_position(
	world_pos: Vector3,
	in_interior: bool = false,
	interior_title: String = "",
	floor_tag: String = ""
) -> void:
	_in_interior = in_interior
	_interior_title = interior_title
	var key := ""
	var display := ""

	if in_interior and not interior_title.is_empty():
		var ft := ""
		if not floor_tag.is_empty() and not (floor_tag in interior_title):
			ft = " · " + floor_tag
		key = "r29_int_%s_%s" % [interior_title, floor_tag]
		display = ("%s%s" % [interior_title, ft]) if interior_title.begins_with("晨风") else ("晨风镇 · %s%s" % [interior_title, ft])
	elif world_pos.y >= 2.2:
		if world_pos.x > 28.0:
			key = "r29_north_windmill"
			display = "晨风镇 · 东北高台巨风车观景台"
		elif absf(world_pos.x) <= 11.0 and world_pos.z <= -54.0:
			key = "r29_north_gate"
			display = "晨风镇 · 北石砌主城门楼"
		elif world_pos.x < -8.0:
			key = "r29_north_chapel"
			display = "晨风镇 · 北半月高台 · 晨风圣堂"
		elif world_pos.x > 8.0:
			key = "r29_north_manor"
			display = "晨风镇 · 北半月高台 · 镇长官邸"
		else:
			key = "r29_north_terrace"
			display = "晨风镇 · 北半月仪典高台"
	elif world_pos.y <= -1.2:
		if world_pos.x < -16.0:
			key = "r29_harbor_lighthouse"
			display = "晨风镇 · 西南港湾灯塔码头"
		elif world_pos.x > 12.0:
			key = "r29_harbor_warehouse"
			display = "晨风镇 · 翡翠海湾 · 海港商行"
		else:
			key = "r29_harbor_bay"
			display = "晨风镇 · 南半月翡翠港湾"
	else:
		var r := Vector2(world_pos.x, world_pos.z).length()
		var ang_deg := rad_to_deg(atan2(world_pos.z, world_pos.x))
		if r <= 18.0:
			key = "r29_central_plaza"
			display = "晨风镇 · 中央风铃喷泉圆形广场"
		elif r <= 25.8:
			if ang_deg >= 35.0 and ang_deg <= 145.0:
				key = "r29_ring_south"
				display = "晨风镇 · 南内环大道"
			elif ang_deg >= -145.0 and ang_deg <= -35.0:
				key = "r29_ring_north"
				display = "晨风镇 · 北内环大道"
			elif absf(ang_deg) < 35.0:
				key = "r29_ring_east"
				display = "晨风镇 · 东内环大道"
			else:
				key = "r29_ring_west"
				display = "晨风镇 · 西内环大道"
		elif world_pos.x > 34.0 and world_pos.z > -10.0:
			key = "r29_east_arena"
			display = "晨风镇 · 东外环演武圆场"
		elif world_pos.x < -34.0 and world_pos.z < 4.0:
			key = "r29_west_pavilion"
			display = "晨风镇 · 西外环钟亭果园"
		elif world_pos.x < -30.0 and world_pos.z >= 4.0:
			key = "r29_west_home"
			display = "晨风镇 · 西外环艾伦之家"
		else:
			key = "r29_outer_ring"
			display = "晨风镇 · 环形城墙外环大道"

	if key != _current_area_key:
		var should_anim := not _current_area_key.is_empty()
		_current_area_key = key
		show_area_banner(display, should_anim)


func show_dialogue(
	speaker_name: String,
	portrait_id: String,
	expr_idx: int,
	text: String,
	page_hint: String = ""
) -> void:
	super.show_dialogue(speaker_name, portrait_id, expr_idx, text, page_hint)
	if _dlg_emblem_wrap != null and _dlg_emblem_wrap.visible and R29_BADGES.has(portrait_id):
		_dlg_emblem_lbl.text = str(R29_BADGES[portrait_id])
