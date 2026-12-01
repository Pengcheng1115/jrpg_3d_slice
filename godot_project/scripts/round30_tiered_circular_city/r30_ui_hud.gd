extends R26UIStyleAHUD
class_name R30UIHud

## Round 30 Style A UI HUD (Warm Oak & Parchment Storybook) for the 4-Tier Concentric Mountain Capital.
## - True 4-Tier Concentric Circular Minimap (-118..+118m):
##     0m South Harbor Bay + 3 piers + Waterwheel Fish Market + Lighthouse
##     +9m Mid Commercial Arcade Ring + North Twin-Tower Gate + East Arena
##     +18m Upper Plaza Ring + Windbell Fountain Plaza
##     +24m Summit Crown + Cathedral + Colossal Windmill
##     Plus 138-deg Cascading Waterfall blue ribbon & all 7 rotated flagship building footprints!
## - Dynamic Chinese area banner across all 4 tiers and all 7 interiors (0 missing CJK glyphs in LXGWWenKaiGB).

const R30_CONTRACT_PATH := "res://data/round30/r30_city_contract.json"

const R30_HELP_ROWS := [
	["WASD", "移动角色"],
	["Shift / Space", "冲刺 / 跳跃"],
	["右键 / Q·R", "旋转视角"],
	["滚轮", "缩放视野 (5.5-17.5m)"],
	["E", "对话 · 商店 · 调查"],
	["B", "行囊与装备"],
	["T", "开关边缘景深"],
	["1 - 9, 0", "十大景点与建筑快捷传送"],
	["H", "展开 / 收起帮助"],
]

const R30_BADGES := {
	"hawk": "铁匠",
	"marta": "掌柜",
	"mia": "烘焙",
	"morris": "镇长",
	"merchant": "药师",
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

var _r30_bound_r: float = 118.0
var _r30_crown_r: float = 29.0
var _r30_upper_r1: float = 60.0
var _r30_mid_r1: float = 92.0
var _r30_harbor_r1: float = 112.0

var _r30_north_gate_xz: Vector2 = Vector2(0.0, -89.5)
var _r30_east_arena_xz: Vector2 = Vector2(73.0, -26.0)
var _r30_waterwheel_xz: Vector2 = Vector2(50.0, 88.0)
var _r30_lighthouse_xz: Vector2 = Vector2(-54.0, 86.0)
var _r30_wf_spring_xz: Vector2 = Vector2(-18.5, 16.5)
var _r30_wf_plunge_xz: Vector2 = Vector2(-74.0, 66.5)


func _ready() -> void:
	super._ready()
	_refresh_r30_help_rows()


func _refresh_r30_help_rows() -> void:
	for i in range(mini(_help_row_pairs.size(), R30_HELP_ROWS.size())):
		var pair: Dictionary = _help_row_pairs[i] as Dictionary
		(pair["key_lbl"] as Label).text = str(R30_HELP_ROWS[i][0])
		(pair["desc_lbl"] as Label).text = str(R30_HELP_ROWS[i][1])
	for j in range(R30_HELP_ROWS.size(), _help_row_pairs.size()):
		var extra_pair: Dictionary = _help_row_pairs[j] as Dictionary
		var hbox: Control = extra_pair.get("hbox", null) as Control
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

	var abs_p := ProjectSettings.globalize_path(R30_CONTRACT_PATH)
	var raw := ""
	if FileAccess.file_exists(abs_p):
		raw = FileAccess.get_file_as_string(abs_p)
	elif FileAccess.file_exists(R30_CONTRACT_PATH):
		raw = FileAccess.get_file_as_string(R30_CONTRACT_PATH)
	if not raw.is_empty():
		var parsed: Variant = JSON.parse_string(raw)
		if parsed is Dictionary:
			_spec = parsed as Dictionary

	var mb := _spec.get("minimap_bounds", {}) as Dictionary
	var max_x := absf(float(mb.get("max_x", 118.0)))
	var max_z := absf(float(mb.get("max_z", 118.0)))
	_r30_bound_r = maxf(114.0, maxf(max_x, max_z))

	var rings := _spec.get("rings", {}) as Dictionary
	_r30_crown_r = float(rings.get("crown_r", 29.0))
	_r30_upper_r1 = float(rings.get("upper_ring_r1", 60.0))
	_r30_mid_r1 = float(rings.get("mid_ring_r1", 92.0))
	_r30_harbor_r1 = float(rings.get("harbor_r1", 112.0))

	var lms := _spec.get("landmarks", {}) as Dictionary
	_fountain_xz = _arr_to_vec2(lms.get("fountain", [0.0, 18.0, 50.5]), Vector2(0.0, 50.5))
	_windmill_xz = _arr_to_vec2(lms.get("colossal_windmill", [18.5, 24.0, -14.0]), Vector2(18.5, -14.0))
	_r30_north_gate_xz = _arr_to_vec2(lms.get("north_gate", [0.0, 9.0, -89.5]), Vector2(0.0, -89.5))
	_r30_east_arena_xz = _arr_to_vec2(lms.get("east_arena", [73.0, 9.0, -26.0]), Vector2(73.0, -26.0))
	_r30_waterwheel_xz = _arr_to_vec2(lms.get("harbor_waterwheel_market", [50.0, 0.0, 88.0]), Vector2(50.0, 88.0))
	_r30_lighthouse_xz = _arr_to_vec2(lms.get("harbor_lighthouse", [-54.0, 0.0, 86.0]), Vector2(-54.0, 86.0))
	_r30_wf_spring_xz = _arr_to_vec2(lms.get("waterfall_spring", [-18.5, 24.0, 16.5]), Vector2(-18.5, 16.5))
	_r30_wf_plunge_xz = _arr_to_vec2(lms.get("waterfall_plunge", [-74.0, -0.7, 66.5]), Vector2(-74.0, 66.5))

	# 3 Crown Stairs (+18m r=41.5 -> +24m r=29.0)
	for st_spec in [[90.0, 6.8], [-162.0, 5.0], [-18.0, 5.0]]:
		var sa := st_spec as Array
		var ar := deg_to_rad(float(sa[0]))
		var d := Vector2(cos(ar), sin(ar))
		_map_stairs.append({"p0": [d.x * 41.5, 18.0, d.y * 41.5], "p1": [d.x * 29.0, 24.0, d.y * 29.0], "width_m": float(sa[1])})

	# 4 Mid-to-Upper Stairs (+9m r=76.0 -> +18m r=60.0)
	for st_spec in [[56.0, 6.0], [114.0, 6.0], [-48.0, 5.4], [-132.0, 5.4]]:
		var sa := st_spec as Array
		var ar := deg_to_rad(float(sa[0]))
		var d := Vector2(cos(ar), sin(ar))
		_map_stairs.append({"p0": [d.x * 76.0, 9.0, d.y * 76.0], "p1": [d.x * 60.0, 18.0, d.y * 60.0], "width_m": float(sa[1])})

	# 2 Harbor Stairs (0m r=104.0 -> +9m r=88.0)
	for st_spec in [[96.0, 6.0], [44.0, 5.6]]:
		var sa := st_spec as Array
		var ar := deg_to_rad(float(sa[0]))
		var d := Vector2(cos(ar), sin(ar))
		_map_stairs.append({"p0": [d.x * 104.0, 0.0, d.y * 104.0], "p1": [d.x * 88.0, 9.0, d.y * 88.0], "width_m": float(sa[1])})

	# All 7 Flagship Buildings from R30 contract
	var bldgs := _spec.get("buildings", []) as Array
	for b_v in bldgs:
		if not (b_v is Dictionary):
			continue
		var bd := b_v as Dictionary
		var bid := str(bd.get("id", ""))
		var ca := bd.get("center", [0.0, 0.0, 0.0]) as Array
		var sa := bd.get("size", [18.0, 5.6, 14.0]) as Array
		var cx := float(ca[0])
		var cy := float(ca[1])
		var cz := float(ca[2])
		var bw := float(sa[0])
		var bd_z := float(sa[2])

		var yaw := 0.0
		if bd.has("face_target_xz"):
			var fa := bd["face_target_xz"] as Array
			if fa.size() >= 2:
				yaw = rad_to_deg(atan2(float(fa[0]) - cx, float(fa[1]) - cz))
		elif bd.has("yaw_deg"):
			yaw = float(bd["yaw_deg"])
		else:
			yaw = rad_to_deg(atan2(-cx, -cz))

		var door_lz := float(bd.get("door_local_z", bd_z * 0.5))
		var door_world := Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(float(bd.get("door_x", 0.0)), 0.0, door_lz)
		var tier_tag := str(bd.get("tier", "+24m" if cy >= 22.0 else ("+18m" if cy >= 15.0 else ("+9m" if cy >= 6.0 else "0m"))))
		var is_slate := bid in ["mia_bakery", "hawk_smithy", "alchemy_atelier", "windbell_chapel"]

		_map_buildings.append({
			"id": bid,
			"name_zh": str(bd.get("name_zh", "")),
			"x": cx,
			"z": cz,
			"w": bw,
			"d": bd_z,
			"yaw_deg": yaw,
			"door_x": cx + door_world.x,
			"door_z": cz + door_world.z,
			"tier": tier_tag,
			"slate": is_slate,
		})
		_map_doors.append({"pos": [cx + door_world.x, cy, cz + door_world.z], "id": bid})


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
	var view_radius_m := _r30_bound_r
	var px_per_m := r_inner / view_radius_m
	var map_world_center := Vector2.ZERO

	# 1. Outer countryside & sea background (-118..+118m)
	canvas.draw_circle(center, r_inner, Color("#AFC290"))

	# South emerald harbor sea beyond 0m quay (+26..+154 deg, r=92..118m)
	var sea_poly := _annulus_sector_poly(center, _r30_mid_r1, view_radius_m, 26.0, 154.0, 32, px_per_m)
	var sea_clip := _clip_poly_to_circle(sea_poly, center, r_inner - 1.0)
	if sea_clip.size() >= 3:
		canvas.draw_colored_polygon(sea_clip, Color("#2A8E99"))

	# 2. Tier 0 — Outer Half-Moon Harbor Quay (0m, r=92..112m, +32..+148 deg)
	var harbor_poly := _annulus_sector_poly(center, _r30_mid_r1, _r30_harbor_r1, 32.0, 148.0, 28, px_per_m)
	var harbor_clip := _clip_poly_to_circle(harbor_poly, center, r_inner - 1.0)
	if harbor_clip.size() >= 3:
		canvas.draw_colored_polygon(harbor_clip, Color("#D6BE95"))
		_draw_poly_outline(canvas, harbor_clip, Color("#6F5538"), 1.2)

	# 3 Wooden Cargo Piers (+75, +96, +114 deg)
	for pier_ang: float in [75.0, 96.0, 114.0]:
		var pa_r := deg_to_rad(pier_ang)
		var d_p := Vector2(cos(pa_r), sin(pa_r))
		var p_poly := _segment_box_to_screen_poly(d_p * 110.0, d_p * 117.5, 4.2, map_world_center, center, px_per_m)
		var pc := _clip_poly_to_circle(p_poly, center, r_inner - 1.5)
		if pc.size() >= 3:
			canvas.draw_colored_polygon(pc, Color("#A47043"))
			_draw_poly_outline(canvas, pc, Color("#4D2F18"), 1.0)

	# 3. Tier 1 — Mid Commercial Arcade Ring (+9m, r=60..92m)
	canvas.draw_circle(center, _r30_mid_r1 * px_per_m, Color("#E3CFA9"))
	canvas.draw_arc(center, _r30_mid_r1 * px_per_m, 0.0, TAU, 56, Color("#7A5E3E"), 1.2, true)
	# Subtle mid ring road band (r=68..76m)
	canvas.draw_arc(center, 72.0 * px_per_m, 0.0, TAU, 52, Color(0.75, 0.64, 0.46, 0.72), maxf(2.0, 4.5 * px_per_m), true)

	# Outer 360-deg curtain wall arc (W/N/E: +148..+392 deg at r=91.2m)
	var wall_pts := PackedVector2Array()
	const W_SEGS := 48
	for wi in range(W_SEGS + 1):
		var ang := deg_to_rad(lerpf(148.0, 392.0, float(wi) / float(W_SEGS)))
		wall_pts.append(center + Vector2(cos(ang), sin(ang)) * (_r30_mid_r1 * 0.991 * px_per_m))
	canvas.draw_polyline(wall_pts, Color("#57412E"), maxf(2.8, 2.5 * px_per_m), true)
	canvas.draw_polyline(wall_pts, Color("#AA967B"), maxf(1.4, 1.3 * px_per_m), true)

	# 4. Tier 2 — Upper Plaza Ring (+18m, r=29..60m)
	canvas.draw_circle(center, _r30_upper_r1 * px_per_m, Color("#EFE0C0"))
	canvas.draw_arc(center, _r30_upper_r1 * px_per_m, 0.0, TAU, 48, Color("#6C5135"), 1.5, true)
	canvas.draw_arc(center, 39.5 * px_per_m, 0.0, TAU, 44, Color(0.78, 0.68, 0.50, 0.70), maxf(1.8, 3.6 * px_per_m), true)

	# 5. Tier 3 — Summit Crown (+24m, r=0..29m)
	canvas.draw_circle(center, _r30_crown_r * px_per_m, Color("#F8EDD4"))
	canvas.draw_arc(center, _r30_crown_r * px_per_m, 0.0, TAU, 40, Color("#5E432A"), 1.8, true)

	# 6. Cascading 4-Tier Waterfall Blue Ribbon (138 deg: +24m -> +18m -> +9m -> 0m bay)
	var wf_p0 := _r30_wf_spring_xz
	var wf_p1 := _r30_wf_plunge_xz
	var wf_dir := (wf_p1 - wf_p0).normalized()
	var wf_poly := _segment_box_to_screen_poly(wf_p0, wf_p1 + wf_dir * 8.0, 5.2, map_world_center, center, px_per_m)
	var wf_clip := _clip_poly_to_circle(wf_poly, center, r_inner - 1.5)
	if wf_clip.size() >= 3:
		canvas.draw_colored_polygon(wf_clip, Color("#34AFC0"))
		_draw_poly_outline(canvas, wf_clip, Color("#1D6C78"), 1.0)
	var sp_pt := center + _r30_wf_spring_xz * px_per_m
	canvas.draw_circle(sp_pt, maxf(3.0, 3.8 * px_per_m), Color("#5CE1EA"))
	var pl_pt := center + _r30_wf_plunge_xz * px_per_m
	if pl_pt.distance_to(center) <= r_inner - 2.0:
		canvas.draw_circle(pl_pt, maxf(3.6, 5.5 * px_per_m), Color("#65EAF2"))

	# Two stone waterfall aqueduct bridges at +18m (r=45) and +9m (r=76)
	for br_r: float in [45.0, 76.0]:
		var br_ar := deg_to_rad(138.0)
		var br_c := Vector2(cos(br_ar), sin(br_ar)) * br_r
		var br_tang := Vector2(-sin(br_ar), cos(br_ar))
		var br_poly := _segment_box_to_screen_poly(br_c - br_tang * 4.2, br_c + br_tang * 4.2, 4.4, map_world_center, center, px_per_m)
		if br_poly.size() >= 3:
			canvas.draw_colored_polygon(br_poly, Color("#F3E5C8"))
			_draw_poly_outline(canvas, br_poly, Color("#6C4B2F"), 1.0)

	# 7. All 9 Radial Staircases connecting 0m <-> +9m <-> +18m <-> +24m
	for st in _map_stairs:
		var p0a := st.get("p0", [0, 0, 0]) as Array
		var p1a := st.get("p1", [0, 0, 0]) as Array
		var w0 := Vector2(float(p0a[0]), float(p0a[2]))
		var w1 := Vector2(float(p1a[0]), float(p1a[2]))
		var sw := float(st.get("width_m", 5.0))
		var spoly := _segment_box_to_screen_poly(w0, w1, sw, map_world_center, center, px_per_m)
		var sc_poly := _clip_poly_to_circle(spoly, center, r_inner - 1.5)
		if sc_poly.size() >= 3:
			canvas.draw_colored_polygon(sc_poly, Color("#FAF0D7"))
			_draw_poly_outline(canvas, sc_poly, Color("#6C4B2F"), 1.0)

	# 8. Landmarks: North Gate, East Arena, Waterwheel Market, Lighthouse, Fountain, Colossal Windmill
	for tw_xz: Vector2 in [
		_r30_north_gate_xz + Vector2(-5.0, 0.0),
		_r30_north_gate_xz + Vector2(5.0, 0.0),
		Vector2(-91.2, 0.0),
		Vector2(91.2, 0.0),
	]:
		var t_pt := center + tw_xz * px_per_m
		if t_pt.distance_to(center) <= r_inner - 2.0:
			canvas.draw_circle(t_pt, maxf(2.4, 2.6 * px_per_m), Color("#57412E"))
			canvas.draw_circle(t_pt, maxf(1.6, 1.7 * px_per_m), Color("#CDB897"))

	var ar_pt := center + _r30_east_arena_xz * px_per_m
	canvas.draw_circle(ar_pt, clampf(8.5 * px_per_m, 5.5, 11.0), Color(0.84, 0.72, 0.54, 0.88))
	canvas.draw_arc(ar_pt, clampf(8.5 * px_per_m, 5.5, 11.0), 0.0, TAU, 20, Color("#6C4B2F"), 1.1, true)

	var ww_pt := center + _r30_waterwheel_xz * px_per_m
	if ww_pt.distance_to(center) <= r_inner - 2.5:
		canvas.draw_circle(ww_pt, clampf(4.6 * px_per_m, 3.8, 7.5), Color("#C68E48"))
		canvas.draw_arc(ww_pt, clampf(4.6 * px_per_m, 3.8, 7.5), 0.0, TAU, 16, Color("#4D2F18"), 1.1, true)

	var lh_pt := center + _r30_lighthouse_xz * px_per_m
	if lh_pt.distance_to(center) <= r_inner - 2.5:
		canvas.draw_circle(lh_pt, clampf(3.6 * px_per_m, 3.4, 6.5), Color("#3B2212"))
		canvas.draw_circle(lh_pt, clampf(2.6 * px_per_m, 2.4, 5.0), Color("#FFE57F"))

	var f_pt := center + _fountain_xz * px_per_m
	var fr := clampf(4.4 * px_per_m, 3.6, 7.2)
	canvas.draw_circle(f_pt, fr + 1.2, Color("#4B321F"))
	canvas.draw_circle(f_pt, fr, Color("#3DBCC6"))
	canvas.draw_circle(f_pt, fr * 0.42, Color("#E6FCFC"))

	var wm_pt := center + _windmill_xz * px_per_m
	var wm_r := clampf(5.0 * px_per_m, 4.0, 8.0)
	canvas.draw_circle(wm_pt, wm_r, Color("#E8D6B4"))
	canvas.draw_arc(wm_pt, wm_r, 0.0, TAU, 18, Color("#4B321F"), 1.2, true)
	canvas.draw_circle(wm_pt, wm_r * 0.44, Color("#C45A36"))
	for b_ang: float in [0.6, 2.17]:
		var v_off := Vector2(cos(b_ang), sin(b_ang)) * (wm_r * 1.15)
		canvas.draw_line(wm_pt - v_off, wm_pt + v_off, Color("#4B321F"), 1.3, true)

	# 9. All 7 Huge Rotated Flagship Building Footprints with Roof Ridges & Crisp Door Markers
	for b in _map_buildings:
		var bid := str(b.get("id", ""))
		var bx := float(b.get("x", 0.0))
		var bz := float(b.get("z", 0.0))
		var bw := float(b.get("w", 18.0))
		var bd := float(b.get("d", 14.0))
		var byaw := float(b.get("yaw_deg", 0.0))
		var bpoly := _oriented_rect_to_screen_poly(Vector2(bx, bz), bw, bd, byaw, map_world_center, center, px_per_m)
		var clipped_b := _clip_poly_to_circle(bpoly, center, r_inner - 1.5)
		if clipped_b.size() < 3:
			continue

		var is_active_b := _in_interior and (str(b.get("name_zh", "")) in _interior_title or bid in _interior_title)
		var is_slate := bool(b.get("slate", false))
		var body_col := Color("#D89E38") if is_active_b else (Color("#4D6E8A") if is_slate else Color("#B85232"))
		var edge_col := Color("#FFF4C2") if is_active_b else Color("#3B2212")
		canvas.draw_colored_polygon(clipped_b, body_col)
		_draw_poly_outline(canvas, clipped_b, edge_col, 1.8 if is_active_b else 1.2)

		var rbasis := Basis(Vector3.UP, deg_to_rad(byaw))
		var p_l := rbasis * Vector3(-bw * 0.34, 0.0, 0.0)
		var p_r := rbasis * Vector3(bw * 0.34, 0.0, 0.0)
		var s_l := center + Vector2(bx + p_l.x, bz + p_l.z) * px_per_m
		var s_r := center + Vector2(bx + p_r.x, bz + p_r.z) * px_per_m
		canvas.draw_line(s_l, s_r, Color("#F6CF62"), 1.7, true)

		var dp := center + Vector2(float(b.get("door_x", bx)), float(b.get("door_z", bz))) * px_per_m
		if dp.distance_to(center) <= r_inner - 2.5:
			canvas.draw_circle(dp, 2.8, Color("#3B2212"))
			canvas.draw_circle(dp, 1.8, Color("#FFE278"))

	# 10. Live NPCs (emerald dots)
	var npcs_src := _map_npcs_live if not _map_npcs_live.is_empty() else _map_npcs_static
	for np in npcs_src:
		var npt := center + Vector2(float(np.get("x", 0.0)), float(np.get("z", 0.0))) * px_per_m
		if npt.distance_to(center) <= r_inner - 3.0:
			canvas.draw_circle(npt, 2.2, Color("#FFF6E3"))
			canvas.draw_circle(npt, 1.4, Color("#3B9C57"))

	# 11. Player live position & facing arrow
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
		key = "r30_int_%s_%s" % [interior_title, floor_tag]
		display = ("%s%s" % [interior_title, ft]) if interior_title.begins_with("晨风") else ("晨风王都 · %s%s" % [interior_title, ft])
	elif world_pos.y >= 21.5:
		if world_pos.x > 10.0 and world_pos.z < 2.0:
			key = "r30_crown_windmill"
			display = "晨风镇 · +24m 顶冠圣堂与风车 · 巨风车露台"
		else:
			key = "r30_crown"
			display = "晨风镇 · +24m 顶冠圣堂与风车"
	elif world_pos.y >= 13.0:
		if world_pos.x > 22.0:
			key = "r30_upper_guild"
			display = "晨风镇 · +18m 喷泉大广场与上城环 · 冒险者总行会"
		elif world_pos.x < -22.0 and world_pos.z < 26.0:
			key = "r30_upper_manor"
			display = "晨风镇 · +18m 喷泉大广场与上城环 · 镇长议事官邸"
		else:
			key = "r30_upper_plaza"
			display = "晨风镇 · +18m 喷泉大广场与上城环"
	elif world_pos.y >= 4.2:
		if absf(world_pos.x) <= 14.0 and world_pos.z <= -72.0:
			key = "r30_mid_gate"
			display = "晨风镇 · +9m 环山商业拱廊大道 · 北双塔城门"
		elif world_pos.x > 52.0 and world_pos.z < -4.0:
			key = "r30_mid_arena"
			display = "晨风镇 · +9m 环山商业拱廊大道 · 东演武场与花市"
		elif world_pos.x < -46.0 and world_pos.z > 12.0:
			key = "r30_mid_tavern"
			display = "晨风镇 · +9m 环山商业拱廊大道 · 晨风双层大酒馆"
		elif world_pos.x < -48.0 and world_pos.z <= 0.0:
			key = "r30_mid_smithy"
			display = "晨风镇 · +9m 环山商业拱廊大道 · 霍克重型锻造厂"
		elif world_pos.x > 52.0 and world_pos.z >= -4.0:
			key = "r30_mid_alchemy"
			display = "晨风镇 · +9m 环山商业拱廊大道 · 星露炼金奇珍馆"
		elif absf(world_pos.x - 12.0) <= 22.0 and world_pos.z >= 58.0:
			key = "r30_mid_bakery"
			display = "晨风镇 · +9m 环山商业拱廊大道 · 米娅蜂蜜面包工坊"
		else:
			key = "r30_mid_ring"
			display = "晨风镇 · +9m 环山商业拱廊大道"
	else:
		if world_pos.x < -30.0 and world_pos.z >= 62.0:
			key = "r30_harbor_lighthouse"
			display = "晨风镇 · 0m 半月翡翠海湾商港 · 瀑布与灯塔"
		elif world_pos.x > 26.0 and world_pos.z >= 68.0:
			key = "r30_harbor_waterwheel"
			display = "晨风镇 · 0m 半月翡翠海湾商港 · 水车鱼市"
		else:
			key = "r30_harbor_bay"
			display = "晨风镇 · 0m 半月翡翠海湾商港"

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
	if _dlg_emblem_wrap != null and _dlg_emblem_wrap.visible and R30_BADGES.has(portrait_id):
		_dlg_emblem_lbl.text = str(R30_BADGES[portrait_id])
