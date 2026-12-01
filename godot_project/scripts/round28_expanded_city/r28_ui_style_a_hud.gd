extends R26UIStyleAHUD
class_name R28UIStyleAHUD

## Round 28 Style A UI HUD (Warm Oak & Parchment Storybook) for the 5.5x Grand Capital Expansion.
## - Circular minimap coordinate mapping across X in [-166, +166], Z in [-156, +160]
## - Draws footprints of ALL 5 vertical tiers & 14 districts:
##   Royal Sky-Observatory Citadel (+54m), Triple-Windmill Highlands (+46m), Chapel Sanctuary &
##   Monastery/Chime Wings (+34m), West Clocktower & Windbell Academy / East Conservatory Park &
##   Stone Amphitheater (+26.4m/+24m), West Caravan Gate / East Winery Promenade (+12m),
##   West Wheat Valley / East Customs Port & Outer Cape Sea-Fortress (0m)
## - Dynamic location banner zone resolver covering all 5 tiers & 14 districts
## - [H] help panel updated to list [1 - 9, 0] teleports

const R28_CONTRACT_PATH := "res://data/round28/r28_city_contract.json"

const R28_HELP_ROWS := [
	["WASD", "移动角色"],
	["Shift / Space", "冲刺 / 跳跃"],
	["右键 / Q·R", "旋转视角"],
	["滚轮", "缩放视野 (5.5-14m)"],
	["E", "对话 · 商店 · 升降梯"],
	["B", "行囊与装备"],
	["T", "开关边缘景深"],
	["1 - 9, 0", "快捷前往十大景点"],
	["H", "展开 / 收起帮助"],
]

const R28_BADGES := {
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
	"cloister_sister": "修女",
	"bell_keeper": "守钟",
	"highland_miller": "磨坊",
	"wind_watcher": "观风",
	"summit_bard": "诗人",
	"farmer": "农夫",
	"shipwright": "船匠",
	"lighthouse_keeper": "灯塔",
	"clockmaker": "钟匠",
	"botanist": "花匠",
	"starlight_scholar": "星光",
	"dean": "院长",
	"librarian": "司书",
	"scholar": "学者",
	"botanist_east": "温室",
	"curator": "剧场",
	"playwright": "剧作",
	"customs_officer": "海关",
	"fishmonger": "鱼贩",
	"miller_west": "风车",
	"vintner": "酿酒",
	"caravan_leader": "商队",
	"abbess": "修院",
	"chime_keeper": "编钟",
	"royal_astronomer": "观星",
	"sky_guard": "天台",
}

var _r28_min_x: float = -166.0
var _r28_max_x: float = 166.0
var _r28_min_z: float = -156.0
var _r28_max_z: float = 160.0
var _extra_windmills_xz: Array[Vector2] = []
var _lighthouse_xz: Vector2 = Vector2(86.0, 92.0)
var _clocktower_xz: Vector2 = Vector2(-66.0, -34.0)
var _starlight_tower_xz: Vector2 = Vector2(58.0, -30.0)
var _observatory_xz: Vector2 = Vector2(0.0, -132.5)
var _academy_xz: Vector2 = Vector2(-118.0, -26.0)
var _conservatory_xz: Vector2 = Vector2(74.0, -26.0)
var _amphitheater_xz: Vector2 = Vector2(116.0, -22.0)
var _outer_fort_xz: Vector2 = Vector2(146.0, 132.0)


func _ready() -> void:
	super._ready()
	_refresh_r28_help_rows()


func _refresh_r28_help_rows() -> void:
	for i in range(mini(_help_row_pairs.size(), R28_HELP_ROWS.size())):
		var pair := _help_row_pairs[i]
		(pair["key_lbl"] as Label).text = str(R28_HELP_ROWS[i][0])
		(pair["desc_lbl"] as Label).text = str(R28_HELP_ROWS[i][1])
	for j in range(R28_HELP_ROWS.size(), _help_row_pairs.size()):
		var hbox := _help_row_pairs[j]["hbox"] as Control
		if hbox != null:
			hbox.visible = false


func _tier_key_for_y(y: float) -> String:
	if y >= 50.2:
		return "+54m"
	elif y >= 41.0:
		return "+46m"
	elif y >= 31.2:
		return "+34m"
	elif y >= 18.5:
		return "+24m"
	elif y >= 6.5:
		return "+12m"
	return "0m"


func _load_layout_spec() -> void:
	_spec = {}
	_map_decks.clear()
	_map_bridges.clear()
	_map_stairs.clear()
	_map_buildings.clear()
	_map_doors.clear()
	_map_shops.clear()
	_map_npcs_static.clear()
	_extra_windmills_xz.clear()

	_r28_min_x = -166.0
	_r28_max_x = 166.0
	_r28_min_z = -156.0
	_r28_max_z = 160.0

	var abs_p := ProjectSettings.globalize_path(R28_CONTRACT_PATH)
	var raw := ""
	if FileAccess.file_exists(abs_p):
		raw = FileAccess.get_file_as_string(abs_p)
	elif FileAccess.file_exists(R28_CONTRACT_PATH):
		raw = FileAccess.get_file_as_string(R28_CONTRACT_PATH)
	if not raw.is_empty():
		var parsed: Variant = JSON.parse_string(raw)
		if parsed is Dictionary:
			_spec = parsed as Dictionary
			var mb := _spec.get("minimap_bounds", {}) as Dictionary
			_r28_min_x = float(mb.get("min_x", -166.0))
			_r28_max_x = float(mb.get("max_x", 166.0))
			_r28_min_z = float(mb.get("min_z", -156.0))
			_r28_max_z = float(mb.get("max_z", 160.0))

	_fountain_xz = Vector2(0.0, -15.0)
	_windmill_xz = Vector2(0.0, -88.0)
	_extra_windmills_xz = [Vector2(-56.0, -96.0), Vector2(56.0, -96.0), Vector2(-136.0, 96.0)]
	_elevator_xz = Vector2(22.0, 46.0)
	_lighthouse_xz = Vector2(86.0, 92.0)
	_clocktower_xz = Vector2(-66.0, -34.0)
	_starlight_tower_xz = Vector2(58.0, -30.0)
	_observatory_xz = Vector2(0.0, -132.5)
	_academy_xz = Vector2(-118.0, -26.0)
	_conservatory_xz = Vector2(74.0, -26.0)
	_amphitheater_xz = Vector2(116.0, -22.0)
	_outer_fort_xz = Vector2(146.0, 132.0)

	# 0m Harbor Central Quay, 3 Piers, West Farmstead & Wheat Valley, East Maritime Port & Outer Cape Sea-Fortress
	_map_decks.append({"kind": "rect", "tier": "0m", "x0": -36.0, "x1": 34.0, "z0": 48.0, "z1": 82.0})
	_map_decks.append({"kind": "rect", "tier": "0m", "x0": -18.0, "x1": -12.0, "z0": 82.0, "z1": 96.0})
	_map_decks.append({"kind": "rect", "tier": "0m", "x0": -3.0, "x1": 3.0, "z0": 82.0, "z1": 98.0})
	_map_decks.append({"kind": "rect", "tier": "0m", "x0": 12.0, "x1": 18.0, "z0": 82.0, "z1": 96.0})
	_map_decks.append({"kind": "rect", "tier": "0m", "x0": -96.0, "x1": -38.0, "z0": 50.0, "z1": 96.0})
	_map_decks.append({"kind": "rect", "tier": "0m", "x0": -156.0, "x1": -96.0, "z0": 54.0, "z1": 134.0})
	_map_decks.append({"kind": "rect", "tier": "0m", "x0": 38.0, "x1": 96.0, "z0": 50.0, "z1": 104.0})
	_map_decks.append({"kind": "rect", "tier": "0m", "x0": 98.0, "x1": 158.0, "z0": 54.0, "z1": 146.0})

	# +12m Mid-Cliff Promenade, West Bridgehead & Caravan Town, East Cliff Garden & Winery Promenade
	_map_decks.append({"kind": "rect", "tier": "+12m", "x0": -46.0, "x1": 38.0, "z0": 18.0, "z1": 50.0})
	_map_decks.append({"kind": "rect", "tier": "+12m", "x0": -158.0, "x1": -90.0, "z0": 14.0, "z1": 54.0})
	_map_decks.append({"kind": "rect", "tier": "+12m", "x0": 44.0, "x1": 144.0, "z0": 18.0, "z1": 54.0})

	# +24m / +26.4m Arcade Market, Fountain Plaza, West Clocktower & Windbell Academy, East Conservatory & Amphitheater
	_map_decks.append({"kind": "rect", "tier": "+24m", "x0": -13.5, "x1": 13.5, "z0": -4.0, "z1": 20.0})
	_map_decks.append({"kind": "rect", "tier": "+24m", "x0": -32.0, "x1": 32.0, "z0": -42.0, "z1": -9.0})
	_map_decks.append({"kind": "rect", "tier": "+24m", "x0": 14.0, "x1": 21.0, "z0": 16.0, "z1": 48.0})
	_map_decks.append({"kind": "rect", "tier": "+24m", "x0": -144.0, "x1": -30.0, "z0": -50.0, "z1": 16.0})
	_map_decks.append({"kind": "rect", "tier": "+24m", "x0": 30.0, "x1": 146.0, "z0": -48.0, "z1": -8.0})
	_map_decks.append({"kind": "rect", "tier": "+24m", "x0": 30.0, "x1": 144.0, "z0": -6.0, "z1": 24.0})

	# +34m Expanded Chapel Sanctuary, West Monastery Wing & East Chime Pavilion
	_map_decks.append({"kind": "rect", "tier": "+34m", "x0": -112.0, "x1": 116.0, "z0": -76.0, "z1": -42.0})
	_map_decks.append({"kind": "rect", "tier": "+34m", "x0": -108.0, "x1": -56.0, "z0": -84.0, "z1": -76.0})
	_map_decks.append({"kind": "rect", "tier": "+34m", "x0": 56.0, "x1": 112.0, "z0": -78.0, "z1": -76.0})

	# +46m Expanded Triple-Windmill Highlands
	_map_decks.append({"kind": "rect", "tier": "+46m", "x0": -96.0, "x1": 96.0, "z0": -114.0, "z1": -68.0})

	# +54m Royal Sky-Observatory Citadel
	_map_decks.append({"kind": "rect", "tier": "+54m", "x0": -36.0, "x1": 36.0, "z0": -146.0, "z1": -112.0})

	# Bridges
	_map_bridges.append({"p0": [-92.0, 12.0, 32.0], "p1": [-34.0, 12.0, 32.0], "width_m": 6.4})
	_map_bridges.append({"p0": [-43.0, 0.0, 66.0], "p1": [-35.0, 0.0, 66.0], "width_m": 6.0})
	_map_bridges.append({"p0": [-120.0, 0.0, 72.0], "p1": [-110.0, 0.0, 72.0], "width_m": 5.5})
	_map_bridges.append({"p0": [28.0, 0.0, 73.0], "p1": [44.0, 0.0, 73.0], "width_m": 6.0})
	_map_bridges.append({"p0": [90.0, 0.0, 78.0], "p1": [102.0, 0.0, 78.0], "width_m": 6.0})
	_map_bridges.append({"p0": [33.0, 12.0, 42.0], "p1": [45.0, 12.0, 42.0], "width_m": 6.0})
	_map_bridges.append({"p0": [-13.5, 28.8, 4.0], "p1": [13.5, 28.8, 4.0], "width_m": 4.0})
	_map_bridges.append({"p0": [18.5, 24.0, 46.0], "p1": [18.5, 24.0, 16.0], "width_m": 5.0})

	# Stairs
	_map_stairs.append({"p0": [-24.0, 0.0, 52.0], "p1": [-32.0, 6.0, 42.0], "width_m": 4.4})
	_map_stairs.append({"p0": [-32.0, 6.0, 42.0], "p1": [-24.0, 12.0, 34.0], "width_m": 4.4})
	_map_stairs.append({"p0": [-124.0, 12.0, 46.0], "p1": [-124.0, 0.0, 62.0], "width_m": 5.2})
	_map_stairs.append({"p0": [116.0, 12.0, 48.0], "p1": [116.0, 0.0, 64.0], "width_m": 5.2})
	_map_stairs.append({"p0": [0.0, 12.0, 36.0], "p1": [0.0, 24.0, 20.0], "width_m": 5.2})
	_map_stairs.append({"p0": [72.0, 12.0, 36.0], "p1": [72.0, 24.0, 22.0], "width_m": 5.0})
	_map_stairs.append({"p0": [-40.0, 12.0, 22.0], "p1": [-40.0, 26.4, 10.0], "width_m": 5.2})
	_map_stairs.append({"p0": [0.0, 24.0, -4.0], "p1": [0.0, 26.4, -9.0], "width_m": 12.0})
	_map_stairs.append({"p0": [48.0, 24.0, -5.0], "p1": [48.0, 26.4, -10.0], "width_m": 8.0})
	_map_stairs.append({"p0": [16.0, 26.4, -34.0], "p1": [20.0, 34.0, -48.0], "width_m": 4.6})
	_map_stairs.append({"p0": [-41.0, 26.4, -38.0], "p1": [-41.0, 34.0, -48.0], "width_m": 5.2})
	_map_stairs.append({"p0": [-4.0, 34.0, -54.0], "p1": [-10.0, 40.0, -62.0], "width_m": 4.2})
	_map_stairs.append({"p0": [-10.0, 40.0, -62.0], "p1": [-4.0, 46.0, -70.0], "width_m": 4.2})
	_map_stairs.append({"p0": [-18.0, 46.0, -102.0], "p1": [-18.0, 54.0, -114.0], "width_m": 5.2})
	_map_stairs.append({"p0": [18.0, 46.0, -102.0], "p1": [18.0, 54.0, -114.0], "width_m": 5.2})

	# Buildings & Landmarks across all 5 tiers & 14 districts
	_map_buildings.append({"x": -30.0, "z": 66.0, "w": 10.0, "d": 9.0, "yaw_deg": 0.0, "tier": "0m"})
	_map_buildings.append({"x": -66.0, "z": 64.0, "w": 9.0, "d": 7.5, "yaw_deg": 0.0, "tier": "0m"})
	_map_buildings.append({"x": -84.0, "z": 74.0, "w": 11.0, "d": 9.0, "yaw_deg": 0.0, "tier": "0m"})
	_map_buildings.append({"x": -136.0, "z": 96.0, "w": 7.5, "d": 7.5, "yaw_deg": 0.0, "tier": "0m"})
	_map_buildings.append({"x": 58.0, "z": 66.0, "w": 12.0, "d": 8.0, "yaw_deg": 0.0, "tier": "0m"})
	_map_buildings.append({"x": 86.0, "z": 92.0, "w": 6.5, "d": 6.5, "yaw_deg": 0.0, "tier": "0m"})
	_map_buildings.append({"x": 118.0, "z": 76.0, "w": 14.0, "d": 10.0, "yaw_deg": 0.0, "tier": "0m"})
	_map_buildings.append({"x": 146.0, "z": 132.0, "w": 10.0, "d": 10.0, "yaw_deg": 0.0, "tier": "0m"})
	_map_buildings.append({"x": -34.0, "z": 32.0, "w": 6.0, "d": 8.0, "yaw_deg": 0.0, "tier": "+12m"})
	_map_buildings.append({"x": -103.0, "z": 24.0, "w": 8.5, "d": 7.0, "yaw_deg": 0.0, "tier": "+12m"})
	_map_buildings.append({"x": -150.0, "z": 32.0, "w": 8.0, "d": 12.0, "yaw_deg": 0.0, "tier": "+12m"})
	_map_buildings.append({"x": 108.0, "z": 34.0, "w": 16.0, "d": 9.0, "yaw_deg": 0.0, "tier": "+12m"})
	_map_buildings.append({"x": -9.2, "z": 8.0, "w": 8.6, "d": 22.0, "yaw_deg": 0.0, "tier": "+24m"})
	_map_buildings.append({"x": 9.2, "z": 8.0, "w": 8.6, "d": 22.0, "yaw_deg": 0.0, "tier": "+24m"})
	_map_buildings.append({"x": 0.0, "z": -30.0, "w": 22.0, "d": 16.0, "yaw_deg": 0.0, "tier": "+24m"})
	_map_buildings.append({"x": 21.5, "z": -24.0, "w": 14.0, "d": 11.0, "yaw_deg": 0.0, "tier": "+24m"})
	# West Clocktower & Windbell Academy footprints
	_map_buildings.append({"x": -66.0, "z": -34.0, "w": 6.5, "d": 6.5, "yaw_deg": 0.0, "tier": "+24m"})
	_map_buildings.append({"x": -48.0, "z": -32.0, "w": 8.5, "d": 7.0, "yaw_deg": 0.0, "tier": "+24m"})
	_map_buildings.append({"x": -70.0, "z": -16.0, "w": 8.5, "d": 7.5, "yaw_deg": 90.0, "tier": "+24m"})
	_map_buildings.append({"x": -70.0, "z": -2.0, "w": 8.5, "d": 7.5, "yaw_deg": 90.0, "tier": "+24m"})
	_map_buildings.append({"x": -52.0, "z": 4.0, "w": 9.0, "d": 7.5, "yaw_deg": 0.0, "tier": "+24m"})
	_map_buildings.append({"x": -118.0, "z": -26.0, "w": 20.0, "d": 15.0, "yaw_deg": 0.0, "tier": "+24m"})
	# East Artisan, Starlight Conservatory & Stone Amphitheater footprints
	_map_buildings.append({"x": 58.0, "z": -30.0, "w": 7.5, "d": 7.5, "yaw_deg": 0.0, "tier": "+24m"})
	_map_buildings.append({"x": 74.0, "z": -26.0, "w": 16.0, "d": 12.0, "yaw_deg": 0.0, "tier": "+24m"})
	_map_buildings.append({"x": 116.0, "z": -22.0, "w": 22.0, "d": 18.0, "yaw_deg": 0.0, "tier": "+24m"})
	_map_buildings.append({"x": 46.0, "z": 6.0, "w": 8.5, "d": 7.0, "yaw_deg": 0.0, "tier": "+24m"})
	_map_buildings.append({"x": 64.0, "z": 4.0, "w": 8.5, "d": 7.0, "yaw_deg": 0.0, "tier": "+24m"})
	_map_buildings.append({"x": 46.0, "z": 16.0, "w": 8.0, "d": 6.5, "yaw_deg": 0.0, "tier": "+24m"})
	# Tier 3 Chapel, Cloister, West Monastery & East Chime Pavilion
	_map_buildings.append({"x": 18.0, "z": -58.0, "w": 18.0, "d": 13.0, "yaw_deg": 0.0, "tier": "+34m"})
	_map_buildings.append({"x": -36.0, "z": -65.0, "w": 41.0, "d": 5.0, "yaw_deg": 0.0, "tier": "+34m"})
	_map_buildings.append({"x": -88.0, "z": -60.0, "w": 18.0, "d": 14.0, "yaw_deg": 0.0, "tier": "+34m"})
	_map_buildings.append({"x": 54.0, "z": -56.0, "w": 8.5, "d": 8.5, "yaw_deg": 0.0, "tier": "+34m"})
	_map_buildings.append({"x": 94.0, "z": -60.0, "w": 13.0, "d": 13.0, "yaw_deg": 0.0, "tier": "+34m"})
	# Tier 4 Triple Windmills
	_map_buildings.append({"x": 0.0, "z": -88.0, "w": 9.5, "d": 9.5, "yaw_deg": 0.0, "tier": "+46m"})
	_map_buildings.append({"x": -56.0, "z": -96.0, "w": 6.5, "d": 6.5, "yaw_deg": 0.0, "tier": "+46m"})
	_map_buildings.append({"x": 56.0, "z": -96.0, "w": 6.5, "d": 6.5, "yaw_deg": 0.0, "tier": "+46m"})
	# Tier 5 Royal Sky-Observatory Citadel
	_map_buildings.append({"x": 0.0, "z": -132.5, "w": 19.0, "d": 19.0, "yaw_deg": 0.0, "tier": "+54m"})

	_map_doors.append({"pos": [0.0, 26.44, -22.0]})
	_map_doors.append({"pos": [14.5, 26.44, -24.0]})


func _draw_minimap_contents(canvas: Control) -> void:
	var sz := canvas.size
	if sz.x <= 4.0 or sz.y <= 4.0:
		return
	var center := sz * 0.5
	var r_inner := sz.x * 0.362
	var view_radius_m := 82.0
	var px_per_m := r_inner / view_radius_m

	var map_world_center := Vector2(_player_pos.x, _player_pos.z)
	if _showcase_preview:
		map_world_center = _fountain_xz + Vector2(-2.0, 2.0)

	# 1. Base parchment circle
	canvas.draw_circle(center, r_inner, Color("#EFE1C2"))

	# 2. Expanded Capital Parchment Mapping covering X in [-166, +166], Z in [-156, +160]
	var plaza_tex := _load_ui_texture("minimap_plaza_parchment.png")
	if plaza_tex != null:
		const N_SEG := 48
		var span_x := maxf(1.0, _r28_max_x - _r28_min_x)
		var span_z := maxf(1.0, _r28_max_z - _r28_min_z)
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var uvs := PackedVector2Array()
		for i in range(N_SEG):
			var ang := (float(i) / float(N_SEG)) * TAU
			var dir := Vector2(cos(ang), sin(ang))
			var pt := center + dir * r_inner
			var world_xz := map_world_center + dir * view_radius_m
			var uv := Vector2(
				(world_xz.x - _r28_min_x) / span_x,
				(world_xz.y - _r28_min_z) / span_z
			).clamp(Vector2(0.02, 0.02), Vector2(0.98, 0.98))
			pts.append(pt)
			cols.append(Color(1.0, 1.0, 1.0, 0.72))
			uvs.append(uv)
		canvas.draw_polygon(pts, cols, uvs, plaza_tex)

	var cur_tier := _tier_key_for_y(_player_pos.y)

	# 3. Walkable decks
	for dk in _map_decks:
		var tkey := str(dk.get("tier", "+24m"))
		var is_active_tier := (tkey == cur_tier)
		var fill_c := Color(0.87, 0.77, 0.60, 0.56 if is_active_tier else 0.24)
		var edge_c := Color(0.45, 0.31, 0.19, 0.60 if is_active_tier else 0.24)
		var poly := _deck_to_screen_poly(dk, map_world_center, center, px_per_m)
		if poly.size() >= 3 and _poly_touches_circle(poly, center, r_inner):
			var clipped := _clip_poly_to_circle(poly, center, r_inner - 1.5)
			if clipped.size() >= 3:
				canvas.draw_colored_polygon(clipped, fill_c)
				_draw_poly_outline(canvas, clipped, edge_c, 1.0)

	# 4. Bridges & stairs
	for br in _map_bridges:
		var p0a := br.get("p0", [0, 0, 0]) as Array
		var p1a := br.get("p1", [0, 0, 0]) as Array
		var w0 := Vector2(float(p0a[0]), float(p0a[2]))
		var w1 := Vector2(float(p1a[0]), float(p1a[2]))
		var bw := float(br.get("width_m", 4.5))
		var bpoly := _segment_box_to_screen_poly(w0, w1, bw, map_world_center, center, px_per_m)
		if _poly_touches_circle(bpoly, center, r_inner):
			var bc := _clip_poly_to_circle(bpoly, center, r_inner - 1.5)
			if bc.size() >= 3:
				canvas.draw_colored_polygon(bc, Color(0.84, 0.73, 0.55, 0.76))
				_draw_poly_outline(canvas, bc, Color("#5A3B22"), 1.2)

	for st in _map_stairs:
		var p0a := st.get("p0", [0, 0, 0]) as Array
		var p1a := st.get("p1", [0, 0, 0]) as Array
		var w0 := Vector2(float(p0a[0]), float(p0a[2]))
		var w1 := Vector2(float(p1a[0]), float(p1a[2]))
		var sw := float(st.get("width_m", 3.0))
		var spoly := _segment_box_to_screen_poly(w0, w1, sw, map_world_center, center, px_per_m)
		if _poly_touches_circle(spoly, center, r_inner):
			var sc_poly := _clip_poly_to_circle(spoly, center, r_inner - 1.5)
			if sc_poly.size() >= 3:
				canvas.draw_colored_polygon(sc_poly, Color("#E9D7B6"))
				_draw_poly_outline(canvas, sc_poly, Color("#6C4B2F"), 1.1)

	# 5. Landmark emblems across all 5 tiers
	var f_pt := center + (_fountain_xz - map_world_center) * px_per_m
	if f_pt.distance_to(center) < r_inner - 4.0:
		var fr := clampf(2.6 * px_per_m, 3.8, 8.5)
		canvas.draw_circle(f_pt, fr + 1.4, Color("#4B321F"))
		canvas.draw_circle(f_pt, fr, Color("#3DBCC6"))
		canvas.draw_circle(f_pt, fr * 0.42, Color("#DDFBFB"))

	var all_wms: Array[Vector2] = [_windmill_xz]
	for ew in _extra_windmills_xz:
		all_wms.append(ew)
	for wi in range(all_wms.size()):
		var w_pt := center + (all_wms[wi] - map_world_center) * px_per_m
		if w_pt.distance_to(center) < r_inner - 4.0:
			var wr := clampf((4.6 if wi == 0 else 3.2) * px_per_m, 4.0, 9.5)
			canvas.draw_circle(w_pt, wr, Color("#E7D6B6"))
			canvas.draw_arc(w_pt, wr, 0.0, TAU, 20, Color("#4B321F"), 1.4, true)
			canvas.draw_circle(w_pt, wr * 0.45, Color("#B85534"))

	var emblems: Array[Dictionary] = [
		{"xz": _elevator_xz, "c": Color("#E5B852"), "r": 4.2, "square": true},
		{"xz": _lighthouse_xz, "c": Color("#FFE288"), "r": 4.5, "square": false},
		{"xz": _clocktower_xz, "c": Color("#6085B0"), "r": 4.0, "square": false},
		{"xz": _starlight_tower_xz, "c": Color("#66B58A"), "r": 4.0, "square": false},
		{"xz": _observatory_xz, "c": Color("#F0B84D"), "r": 5.0, "square": false},
		{"xz": _academy_xz, "c": Color("#4C78A8"), "r": 4.2, "square": false},
		{"xz": _conservatory_xz, "c": Color("#55A879"), "r": 4.0, "square": false},
		{"xz": _amphitheater_xz, "c": Color("#D28B5B"), "r": 4.2, "square": false},
		{"xz": _outer_fort_xz, "c": Color("#8A735A"), "r": 4.2, "square": true},
	]
	for em in emblems:
		var pt := center + (em["xz"] as Vector2 - map_world_center) * px_per_m
		if pt.distance_to(center) < r_inner - 4.0:
			var rr := float(em["r"])
			if bool(em["square"]):
				var er := Rect2(pt - Vector2(rr, rr), Vector2(rr * 2.0, rr * 2.0))
				canvas.draw_rect(er, em["c"] as Color, true)
				canvas.draw_rect(er, Color("#3B2212"), false, 1.3)
			else:
				canvas.draw_circle(pt, rr + 1.2, Color("#3B2212"))
				canvas.draw_circle(pt, rr, em["c"] as Color)

	# 6. Buildings
	for b in _map_buildings:
		var bx := float(b.get("x", 0.0))
		var bz := float(b.get("z", 0.0))
		var bw := float(b.get("w", 6.0))
		var bd := float(b.get("d", 5.0))
		var byaw := float(b.get("yaw_deg", 0.0))
		var btier := str(b.get("tier", "+24m"))
		var bpoly := _oriented_rect_to_screen_poly(Vector2(bx, bz), bw, bd, byaw, map_world_center, center, px_per_m)
		if not _poly_touches_circle(bpoly, center, r_inner):
			continue
		var clipped_b := _clip_poly_to_circle(bpoly, center, r_inner - 1.5)
		if clipped_b.size() < 3:
			continue
		var alpha_b := 0.96 if btier == cur_tier else 0.56
		canvas.draw_colored_polygon(clipped_b, Color(0.73, 0.34, 0.21, alpha_b))
		_draw_poly_outline(canvas, clipped_b, Color(0.26, 0.14, 0.08, alpha_b), 1.3)

	# 7. Entrances & Shops
	for dr in _map_doors:
		var parr := dr.get("pos", [0, 0, 0]) as Array
		var dp := center + (Vector2(float(parr[0]), float(parr[2])) - map_world_center) * px_per_m
		if dp.distance_to(center) <= r_inner - 4.0:
			canvas.draw_circle(dp, 3.2, Color("#3B2212"))
			canvas.draw_circle(dp, 2.2, Color("#F2C249"))
	for sh in _map_shops:
		var sp := center + (Vector2(float(sh.get("x", 0.0)), float(sh.get("z", 0.0))) - map_world_center) * px_per_m
		if sp.distance_to(center) <= r_inner - 4.0:
			canvas.draw_circle(sp, 3.0, Color("#3B2212"))
			canvas.draw_circle(sp, 2.0, Color("#E59A3C"))

	# 8. NPCs
	var npcs_src := _map_npcs_live if not _map_npcs_live.is_empty() else _map_npcs_static
	for np in npcs_src:
		var npt := center + (Vector2(float(np.get("x", 0.0)), float(np.get("z", 0.0))) - map_world_center) * px_per_m
		if npt.distance_to(center) <= r_inner - 4.0:
			canvas.draw_circle(npt, 2.8, Color("#FFF6E3"))
			canvas.draw_circle(npt, 1.9, Color("#3B9C57"))

	# 9. Player live position & facing arrow
	var p_screen := center + (Vector2(_player_pos.x, _player_pos.z) - map_world_center) * px_per_m
	if p_screen.distance_to(center) <= r_inner - 3.0:
		var yaw_r := deg_to_rad(_player_yaw_deg)
		var fwd := Vector2(sin(yaw_r), cos(yaw_r)).normalized()
		var right := Vector2(fwd.y, -fwd.x)
		var arrow_r := clampf(sz.x * 0.032, 6.0, 10.0)
		var tip := p_screen + fwd * arrow_r
		var left_w := p_screen - fwd * (arrow_r * 0.65) - right * (arrow_r * 0.62)
		var notch := p_screen - fwd * (arrow_r * 0.25)
		var right_w := p_screen - fwd * (arrow_r * 0.65) + right * (arrow_r * 0.62)
		var arrow_pts := PackedVector2Array([tip, left_w, notch, right_w])
		canvas.draw_colored_polygon(arrow_pts, Color("#D63C27"))
		_draw_poly_outline(canvas, arrow_pts, Color("#FFF6E3"), 1.6)


func set_area_by_position(
	world_pos: Vector3,
	in_interior: bool = false,
	interior_title: String = "",
	_floor_tag: String = ""
) -> void:
	_in_interior = in_interior
	_interior_title = interior_title
	var key := ""
	var display := ""
	if in_interior and not interior_title.is_empty():
		key = "r28_int_%s" % interior_title
		display = interior_title if interior_title.begins_with("晨风") else ("晨风镇 · %s" % interior_title)
	elif not interior_title.is_empty() and ("露台" in interior_title or "阳台" in interior_title):
		key = "r28_deck_%s" % interior_title
		display = interior_title
	elif world_pos.y >= 50.2:
		key = "r28_tier5_citadel"
		display = "晨风镇 · +54m 皇家天空观星塔堡垒"
	elif world_pos.y >= 41.0:
		if world_pos.x < -30.0:
			key = "r28_tier4_west"
			display = "晨风镇 · +46m 西风车野花高地"
		elif world_pos.x > 30.0:
			key = "r28_tier4_east"
			display = "晨风镇 · +46m 东风车观景高地"
		else:
			key = "r28_tier4_summit"
			display = "晨风镇 · +46m 三风车峰顶高地公园"
	elif world_pos.y >= 31.2:
		if world_pos.x < -64.0:
			key = "r28_tier3_monastery"
			display = "晨风镇 · +34m 西山修道院与钟声庭园"
		elif world_pos.x < -12.0:
			key = "r28_tier3_cloister"
			display = "晨风镇 · +34m 西圣堂回廊与柏树园"
		elif world_pos.x > 72.0:
			key = "r28_tier3_chime_park"
			display = "晨风镇 · +34m 东圣堂编钟水池园"
		elif world_pos.x > 36.0:
			key = "r28_tier3_east_lawn"
			display = "晨风镇 · +34m 圣堂东礼仪草坪与石亭"
		else:
			key = "r28_tier3_chapel"
			display = "晨风镇 · +34m 晨风圣堂高台"
	elif world_pos.y >= 27.8 and world_pos.z > -6.0 and absf(world_pos.x) <= 15.0:
		key = "r28_skybridge"
		display = "晨风镇 · +28.8m 东高台风铃天桥"
	elif world_pos.y >= 25.4:
		if world_pos.x < -86.0:
			key = "r28_west_academy"
			display = "晨风镇 · +26.4m 晨风铃院学术广场"
		elif world_pos.x < -30.0:
			key = "r28_west_clocktower"
			display = "晨风镇 · +26.4m 西城钟楼住宅区"
		elif world_pos.x >= 94.0:
			key = "r28_east_amphitheater"
			display = "晨风镇 · +26.4m 东崖石构露天剧场"
		elif world_pos.x > 30.0 and world_pos.z <= -6.0:
			key = "r28_starlight_park"
			display = "晨风镇 · +26.4m 星光植物温室公园"
		elif world_pos.z <= -6.0:
			key = "r28_plaza"
			display = "晨风镇 · +26.4m 风铃喷泉主广场"
		else:
			key = "r28_market"
			display = "晨风镇 · +24m 南门拱廊集市主街"
	elif world_pos.y >= 18.5:
		if world_pos.x >= 88.0:
			key = "r28_east_spice_promenade"
			display = "晨风镇 · +24m 东商旅香料柱廊"
		elif world_pos.x > 30.0:
			key = "r28_east_artisan"
			display = "晨风镇 · +24m 东城工坊与匠人庭院"
		elif world_pos.x < -86.0:
			key = "r28_west_academy"
			display = "晨风镇 · +26.4m 晨风铃院学术广场"
		elif world_pos.x < -30.0:
			key = "r28_west_clocktower"
			display = "晨风镇 · +26.4m 西城钟楼住宅区"
		else:
			key = "r28_market"
			display = "晨风镇 · +24m 南门拱廊集市主街"
	elif world_pos.y >= 6.5:
		if world_pos.x < -126.0:
			key = "r28_west_caravan_gate"
			display = "晨风镇 · +12m 西关隘商队城门"
		elif world_pos.x < -90.0:
			key = "r28_west_bridgehead"
			display = "晨风镇 · +12m 西桥头旅人驿站"
		elif world_pos.x < -34.0:
			key = "r28_7arch_bridge"
			display = "晨风镇 · +12m 崖壁七孔石桥"
		elif world_pos.x > 84.0:
			key = "r28_east_winery"
			display = "晨风镇 · +12m 东悬崖酿酒长廊"
		elif world_pos.x > 44.0:
			key = "r28_east_cliff_garden"
			display = "晨风镇 · +12m 东悬崖瀑布花园"
		else:
			key = "r28_tier1_cliff"
			display = "晨风镇 · +12m 崖壁中城栈道"
	else:
		if world_pos.x < -96.0:
			key = "r28_west_valley"
			display = "晨风镇 · 0m 西谷风车麦田与海湾木栈"
		elif world_pos.x < -38.0:
			key = "r28_west_farmstead"
			display = "晨风镇 · 0m 西岸黄金麦田农庄"
		elif world_pos.x >= 124.0 and world_pos.z >= 106.0:
			key = "r28_east_outer_fort"
			display = "晨风镇 · 0m 外海岬角守备要塞"
		elif world_pos.x >= 98.0:
			key = "r28_east_customs_port"
			display = "晨风镇 · 0m 东港海关总署与海鲜集市"
		elif world_pos.x > 38.0:
			key = "r28_east_lighthouse"
			display = "晨风镇 · 0m 东港船坞与灯塔栈道"
		else:
			key = "r28_tier0_harbor"
			display = "晨风镇 · 0m 河港商业码头"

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
	if _dlg_emblem_wrap != null and _dlg_emblem_wrap.visible and R28_BADGES.has(portrait_id):
		_dlg_emblem_lbl.text = str(R28_BADGES[portrait_id])
