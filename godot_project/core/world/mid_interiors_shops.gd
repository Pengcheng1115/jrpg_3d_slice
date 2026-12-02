extends RefCounted

## Mid-Ring In-Place Building Interiors (Grand Tavern, Hawk Smithy, Alchemy Atelier, Mia Bakery).

const Prop3DLib := preload("res://core/world/prop_3d_library.gd")
const BuildingKit := preload("res://core/world/building_kit_r33.gd")

const LAYER_WALKABLE: int = BuildingKit.LAYER_WALKABLE
const LAYER_SOLID: int = BuildingKit.LAYER_SOLID
const LAYER_GUARDRAIL: int = BuildingKit.LAYER_GUARDRAIL

static func build_grand_tavern(host: Node, cmap: Dictionary) -> void:
	var windows: Array[Dictionary] = [
		# 1F windows
		{"wall": "south", "offset": -7.2, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "south", "offset": -3.8, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "south", "offset":  3.8, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "south", "offset":  7.2, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "north", "offset": -7.2, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "north", "offset":  0.0, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "north", "offset":  7.2, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "west",  "offset": -4.6, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "west",  "offset":  5.6, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "east",  "offset": -5.4, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "east",  "offset":  5.6, "y": 2.05, "w": 1.80, "h": 1.55},
		# 2F windows (omitting south +2.4 & east +4.6 slots occupied by real 2F double doors!)
		{"wall": "north", "offset": -7.8, "y": 6.25, "w": 1.80, "h": 1.50},
		{"wall": "north", "offset":  0.0, "y": 6.25, "w": 1.80, "h": 1.50},
		{"wall": "north", "offset":  7.8, "y": 6.25, "w": 1.80, "h": 1.50},
		{"wall": "south", "offset": -7.2, "y": 6.25, "w": 1.75, "h": 1.50},
		{"wall": "south", "offset": -2.4, "y": 6.25, "w": 1.75, "h": 1.50},
		{"wall": "south", "offset":  7.2, "y": 6.25, "w": 1.75, "h": 1.50},
		{"wall": "west",  "offset": -5.2, "y": 6.25, "w": 1.70, "h": 1.50},
		{"wall": "west",  "offset":  0.0, "y": 6.25, "w": 1.70, "h": 1.50},
		{"wall": "west",  "offset":  5.2, "y": 6.25, "w": 1.70, "h": 1.50},
		{"wall": "east",  "offset": -5.2, "y": 6.25, "w": 1.70, "h": 1.50},
		{"wall": "east",  "offset":  0.0, "y": 6.25, "w": 1.70, "h": 1.50},
	]
	var bld: Dictionary = host._build_bld(cmap, "grand_tavern", {
		"id": "grand_tavern",
		"name_zh": "晨风旅馆与大酒馆",
		"center": Vector3(-71.0, 9.0, 34.0),
		"face_target_xz": Vector2(0.0, 0.0),
		"size": Vector3(24.0, 9.0, 18.0),
		"plinth_y": 0.20,
		"floors": [
			{"idx": -1, "code": "B1", "label_zh": "B1 橡木储酒窖", "y_local": -4.2, "ceil_h": 4.0},
			{"idx": 0,  "code": "1F", "label_zh": "1F 酒馆吧台大厅", "y_local": 0.0,  "ceil_h": 4.4},
			{"idx": 1,  "code": "2F", "label_zh": "2F 旅馆客房环廊", "y_local": 4.4,  "ceil_h": 4.6},
		],
		"has_basement_cutout": true,
		"has_rooftop_garden": false,
		"wall_tex": "plaster_timber_cream",
		"lower_wall_tex": "stone_foundation",
		"facade_style": "tavern",
		"ext_stair_side": "east",
		"plinth_tex": "stone_foundation",
		"roof_tex": "roof_terracotta",
		"floor_tex": "wood_planks_oak",
		"floor_2f_tex": "wood_planks_oak",
		"basement_wall_tex": "stone_foundation",
		"basement_floor_tex": "plaza_flagstone",
		"roof_rafter_tex": "timber_beam_dark",
		"door_style": "tavern",
		"door_width": 2.8,
		"door_height": 3.0,
		"door_x": 0.0,
		"door_2f": [
			{"side": "south", "offset": 2.25, "width": 2.40, "height": 2.70, "y": 4.4, "style": "tavern", "swing_sign": 1.0},
			{"side": "east",  "offset": 4.60, "width": 2.20, "height": 2.65, "y": 4.4, "style": "tavern", "swing_sign": 1.0},
		],
		"sign_kind": "tavern",
		"has_chimney": true,
		"chimney_local_xz": Vector2(-10.5, 2.4),
		"has_dormers": true,
		"windows": windows,
		"stair_openings": [
			{"floor_idx": 0, "rect_xz": Rect2(-7.45, -5.20, 2.90, 8.05)},
			{"floor_idx": 1, "rect_xz": Rect2(1.20, -5.65, 8.05, 2.90)},
		],
		"atrium_rects": [
			Rect2(-9.60, -2.50, 7.60, 5.00),
		],
	})

	# Interior Staircases (identical geometry to QA waypoints) + Chandeliers
	BuildingKit.add_interior_staircase(bld, host._mats, "TavernB1Stair", -1, 0, Vector3(-6.00, -4.20, 2.60), Vector3(-6.00, 0.0, -5.00), 2.40, 14, "plaza_flagstone", "stone_foundation")
	BuildingKit.add_interior_staircase(bld, host._mats, "TavernMain2FStair", 0, 1, Vector3(9.00, 0.0, -4.20), Vector3(1.40, 4.40, -4.20), 2.40, 15, "wood_oak_furniture", "timber_beam_dark")
	BuildingKit.add_ceiling_chandelier(bld, host._mats, "TavernChandelierW", Vector3(-5.80, 9.00, 0.0), 1.75, 1.35, 2.5, 16.0)
	BuildingKit.add_ceiling_chandelier(bld, host._mats, "TavernChandelierE", Vector3(4.20, 9.00, 1.50), 1.65, 1.25, 2.3, 15.0)

	# Exterior East 2F Balcony + East Timber Staircase + Cantilevered Front-East Sky-Bridge Vestibule
	BuildingKit.add_2f_balcony_and_door(bld, host._mats, "east", 4.4, -4.20, 8.40, 2.40, "tavern", [{"edge": "right", "s0": -1.2, "s1": 1.2}])
	BuildingKit.add_exterior_staircase(bld, host._mats, "TavernEastExtStair", Vector3(13.45, -0.20, -6.20), Vector3(13.45, 4.37, -0.06), 1.90, 14, "wood_oak_furniture", "timber_beam_dark", 0)
	BuildingKit.seal_wall_stair_crevice(bld, host._mats, "TavernEastCreviceSeal_Lo", Vector3(12.1825, 0.4025, -4.80), Vector3(0.235, 1.095, 2.60), "stone_foundation", 0)
	BuildingKit.seal_wall_stair_crevice(bld, host._mats, "TavernEastCreviceSeal_Hi", Vector3(12.1825, 1.1275, -1.80), Vector3(0.235, 2.545, 3.32), "stone_foundation", 0)
	var vest: Node3D = host._add_exterior_rect_deck(
		bld, "TavernCliffVestibule",
		Rect2(0.90, 9.03, 2.75, 2.47), 4.35, 0.16,
		"harbor_wood_pier", 2.2, Color(0.98, 0.94, 0.88), ["west"], 1
	)
	if vest != null:
		var vest_rail_body: StaticBody3D = bld.get("rail_body", null) as StaticBody3D
		BuildingKit._add_vis_box(vest, host._mats, "TavernCliffVestibule_RailTop_east", Vector3(3.57, 4.35 + 0.91, 9.75), Vector3(0.16, 0.10, 1.48), "wood_oak_furniture", 1.8)
		BuildingKit._add_vis_box(vest, host._mats, "TavernCliffVestibule_RailLow_east", Vector3(3.57, 4.35 + 0.08, 9.75), Vector3(0.05, 0.10, 1.14), "timber_beam_dark", 1.8)
		BuildingKit._add_vis_box(vest, host._mats, "TavernCliffVestibule_RailPost_east_0", Vector3(3.57, 4.35 + 0.43, 9.10), Vector3(0.10, 0.86, 0.10), "timber_beam_dark", 1.2)
		BuildingKit._add_vis_box(vest, host._mats, "TavernCliffVestibule_RailPost_east_1", Vector3(3.57, 4.35 + 0.43, 10.40), Vector3(0.10, 0.86, 0.10), "timber_beam_dark", 1.2)
		BuildingKit._add_col_shape(vest_rail_body, "TavernCliffVestibule_RailCol_east", Vector3(3.57, 4.35 + 0.55, 9.75), Vector3(0.24, 1.08, 1.48))
		host._add_exterior_knee_brace(vest, bld, "TavernVestibuleBrace_W", Vector3(1.22, 2.75, 9.05), Vector3(1.22, 4.19, 10.95), 0.22)
		host._add_exterior_knee_brace(vest, bld, "TavernVestibuleBrace_E", Vector3(3.32, 2.75, 9.05), Vector3(3.32, 4.19, 10.95), 0.22)
	BuildingKit.apply_building_facade_craft(bld, host._mats, str(bld.get("facade_style", "tavern")))

	# -----------------------------------------------------------------------
	# Floor B1: 橡木储酒窖 (y = -4.2m inside terrain basement cavity)
	# -----------------------------------------------------------------------
	BuildingKit.add_floor_rug(bld, host._mats, -1, "B1AisleRug", Vector3(-0.60, -4.20, 2.60), Vector2(5.40, 2.80), 0.0, Color(0.24, 0.50, 0.56))
	BuildingKit.add_floor_rug(bld, host._mats, -1, "B1TasteRug", Vector3(4.40, -4.20, 0.80), Vector2(4.40, 3.80), 0.0, Color(0.74, 0.28, 0.22))

	var cask_idx: int = 0
	for cx: float in [-8.60, -5.80, -3.00, -0.20]:
		host._add_wine_cask(bld, -1, "WineCask_N_%d" % cask_idx, Vector3(cx, 0.0, -7.20), 0.0)
		cask_idx += 1
	for cz: float in [-5.40, -2.60, 0.20, 3.00]:
		host._add_wine_cask(bld, -1, "WineCask_E_%d" % cask_idx, Vector3(10.20, 0.0, cz), -90.0)
		cask_idx += 1
	for cz2: float in [-5.40, -2.60, 0.20, 3.00]:
		host._add_wine_cask(bld, -1, "WineCask_W_%d" % cask_idx, Vector3(-10.20, 0.0, cz2), 90.0)
		cask_idx += 1

	host._add_bottle_cabinet(bld, -1, "CellarBottleRackA", Vector3(4.40, 0.0, -7.80), 3.20, 2.90, 90.0, "tavern")
	host._add_bottle_cabinet(bld, -1, "CellarBottleRackB", Vector3(8.00, 0.0, -7.80), 2.80, 2.90, 90.0, "tavern")

	BuildingKit.add_oak_table_set(bld, host._mats, -1, "CellarTastingTable", Vector3(4.40, -4.20, 0.80), Vector2(1.80, 0.96), 0.0, true, true)
	host._bld_record_audit(bld, -1, "cellar_tasting_table", "furniture", Vector3(4.40, 0.0, 0.80), Vector3(1.80, 0.80, 0.96))
	BuildingKit.add_crate_stack(bld, host._mats, -1, "CellarLoreCratesW", Vector3(-9.60, -4.20, 6.40), 16.0, "wood_oak_furniture", Color(0.86, 0.78, 0.66))
	BuildingKit.add_crate_stack(bld, host._mats, -1, "CellarLoreCratesE", Vector3(9.60, -4.20, 6.40), -18.0, "wood_oak_furniture", Color(0.86, 0.78, 0.66))
	BuildingKit.add_barrel_cluster(bld, host._mats, -1, "CellarKegsSE", Vector3(6.20, -4.20, 6.40), 4, 12.0)
	BuildingKit.add_barrel_cluster(bld, host._mats, -1, "CellarKegsSW", Vector3(-2.60, -4.20, 6.80), 3, -15.0)
	host._bld_record_audit(bld, -1, "cellar_kegs_se", "furniture", Vector3(6.20, 0.0, 6.40), Vector3(1.90, 1.00, 1.80))

	var b1_fg: Node3D = BuildingKit._get_floor_parent(bld, -1)
	Prop3DLib.add_3d_lantern(b1_fg, host._mats, "CellarCaskLamp", Vector3(-3.00, -4.20 + 1.37, -6.98), 0.28, 0.38, 1.65, false)
	Prop3DLib.add_3d_lantern(b1_fg, host._mats, "CellarTastingLamp", Vector3(5.08, -4.20 + 0.80, 0.56), 0.28, 0.38, 1.65, false)
	host._add_bld_light(bld, -1, "B1WarmFill_NW", Vector3(-3.00, 2.45, -4.60), Color("#FFD284"), 1.75, 12.5, 0.05, 4.2)
	host._add_bld_light(bld, -1, "B1WarmFill_NE", Vector3( 3.20, 2.45, -3.60), Color("#FFD284"), 1.75, 12.5, 0.05, 4.4)
	host._add_bld_light(bld, -1, "B1WarmFill_SE", Vector3( 5.08, 2.35,  1.20), Color("#FFD284"), 1.75, 12.5, 0.05, 4.0)
	host._add_bld_light(bld, -1, "B1WarmFill_SW", Vector3(-2.40, 2.45,  3.80), Color("#FFD284"), 1.75, 12.5, 0.05, 4.6)

	BuildingKit.add_floor_wall_sconce(bld, host._mats, -1, "north", "B1Sconce_N", Vector3(1.80, -4.20 + 2.35, -8.60), 0.0, 1.85, 12.5)
	BuildingKit.add_floor_wall_sconce(bld, host._mats, -1, "south", "B1Sconce_S", Vector3(1.80, -4.20 + 2.35, 8.60), 180.0, 1.85, 12.5)
	BuildingKit.add_floor_wall_sconce(bld, host._mats, -1, "west", "B1Sconce_W", Vector3(-11.60, -4.20 + 2.35, 5.20), 90.0, 1.85, 12.5)
	BuildingKit.add_floor_wall_sconce(bld, host._mats, -1, "east", "B1Sconce_E", Vector3(11.60, -4.20 + 2.35, 5.20), -90.0, 1.85, 12.5)
	BuildingKit.add_floor_wall_sconce(bld, host._mats, -1, "west", "B1Sconce_NW", Vector3(-11.60, -4.20 + 2.40, -4.00), 90.0, 1.85, 12.5)
	BuildingKit.add_floor_wall_sconce(bld, host._mats, -1, "east", "B1Sconce_NE", Vector3(11.60, -4.20 + 2.40, -4.00), -90.0, 1.85, 12.5)

	host._add_bld_npc(bld, -1, "tavern_cellar_keeper", "patron_a", "老酒窖管事 巴特", Vector3(4.40, 0.0, -3.60), 0.0, "酒窖管事", "", "", "", [
		"这十二桶十年陈酿黑橡木麦酒是晨风旅馆的镇店之宝，恒温石窖里酒香正浓呢！",
		"旁边木架上按年份归档了王都各地的葡萄佳酿，连老水手格雷都念念不忘。",
	])
	host._add_bld_interact(bld, -1, "tavern_cellar_casks", "tavern", "陈年橡木储酒桶阵", "[E] 察看十年陈酿橡木酒桶", Vector3(2.80, 0.0, -5.20), "橡木桶身刻着晨风酒馆建店年份的烙印，轻敲桶壁还能听见沉稳醇厚的回响。")

	# -----------------------------------------------------------------------
	# Floor 1F: 酒馆吧台大厅 (y = 0.0m)
	# -----------------------------------------------------------------------
	BuildingKit.add_floor_rug(bld, host._mats, 0, "TavernCenterCarpet", Vector3(0.0, 0.0, 3.60), Vector2(2.80, 6.20), 0.0, Color(0.76, 0.24, 0.20))

	host._add_balustrade_run(bld, 0, "B1StairRail_S", Vector3(-7.50, 0.0, 2.90), Vector3(-4.50, 0.0, 2.90), 0.96)
	host._add_balustrade_run(bld, 0, "B1StairRail_W", Vector3(-7.50, 0.0, -5.20), Vector3(-7.50, 0.0, 2.90), 0.96)
	host._add_balustrade_run(bld, 0, "B1StairRail_E", Vector3(-4.50, 0.0, -5.20), Vector3(-4.50, 0.0, 2.90), 0.96)

	host._add_bottle_cabinet(bld, 0, "TavernBottleCabinet", Vector3(10.95, 0.0, 1.40), 5.20, 3.00, 0.0, "tavern")
	host._add_bld_light(bld, 0, "TavernBarWarmLight", Vector3(9.40, 2.65, 1.40), Color("#FFCD74"), 1.85, 11.5, 0.05, 4.2)

	BuildingKit.add_counter(bld, host._mats, 0, "TavernBarCounterMain", Vector3(8.20, 0.0, 1.20), 5.20, 0.88, 1.06, 90.0, "wood_oak_furniture")
	BuildingKit.add_floor_prop_box(bld, host._mats, 0, "TavernBarCornerPost", Vector3(8.20, 0.57, 4.28), Vector3(0.96, 1.14, 0.96), "timber_beam_dark", 2.0, Color.WHITE, 0.0, true, LAYER_SOLID)
	BuildingKit.add_counter(bld, host._mats, 0, "TavernBarCounterReturn", Vector3(9.85, 0.0, 4.28), 1.85, 0.88, 1.06, 0.0, "wood_oak_furniture")
	host._bld_record_audit(bld, 0, "tavern_bar_counter", "furniture", Vector3(8.20, 0.0, 1.20), Vector3(1.02, 1.06, 5.34))

	var fg_1f: Node3D = BuildingKit._get_floor_parent(bld, 0)
	for mz: float in [-0.70, 1.10, 2.90]:
		Prop3DLib.add_3d_beer_mugs(fg_1f, host._mats, "BarCounterMugs_%.1f" % mz, Vector3(8.20, 1.06, mz), 0.94, 15.0)
	Prop3DLib.add_3d_food_feast(fg_1f, host._mats, "BarCounterFeastA", Vector3(8.20, 1.06, 0.20), 0.88, 90.0)
	Prop3DLib.add_3d_food_feast(fg_1f, host._mats, "BarCounterFeastB", Vector3(8.20, 1.06, 2.15), 0.88, 90.0)

	for sz: float in [-0.80, 0.40, 1.60, 2.80]:
		BuildingKit.add_floor_prop_box(bld, host._mats, 0, "BarStoolSeat_%.1f" % sz, Vector3(7.05, 0.64, sz), Vector3(0.44, 0.08, 0.44), "wood_oak_furniture", 1.5, Color.WHITE, 0.0, false)
		BuildingKit.add_floor_prop_box(bld, host._mats, 0, "BarStoolLeg_%.1f" % sz, Vector3(7.05, 0.30, sz), Vector3(0.22, 0.60, 0.22), "timber_beam_dark", 1.5, Color.WHITE, 0.0, false)
		BuildingKit.add_cyl_furniture_col(bld, "BarStoolCol_%.1f" % sz, Vector3(7.05, 0.34, sz), 0.28, 0.68, LAYER_SOLID)
	BuildingKit.add_barrel_cluster(bld, host._mats, 0, "TavernBarrelsSE", Vector3(9.80, 0.0, 6.80), 4, 18.0)

	var h_omni: OmniLight3D = BuildingKit.add_hearth_fireplace(bld, host._mats, 0, "TavernWestHearth", Vector3(-10.55, 0.0, 2.40), 90.0, 1.22, 4.06)
	if h_omni != null:
		h_omni.omni_range = 15.0
	var h_flame: Node3D = fg_1f.get_node_or_null("TavernWestHearth/HearthFire3D/FlamePlumes3D") as Node3D
	if h_flame != null:
		host._flame_plumes.append({"node": h_flame, "phase": 0.4})
	Prop3DLib.add_3d_hearth_kettle(fg_1f, host._mats, "TavernHearthKettle", Vector3(-10.22, 0.16, 2.40), false)
	BuildingKit.add_weapon_shield_trophy(bld, host._mats, "west", "TavernHearthShield", Vector3(-11.50, 2.65, -0.60), 1.05, 1.20, 90.0)
	host._bld_record_audit(bld, 0, "tavern_hearth", "furniture", Vector3(-10.55, 0.0, 2.40), Vector3(1.90, 3.60, 2.70))

	BuildingKit.add_floor_rug(bld, host._mats, 0, "TavernHearthLoungeRug", Vector3(-9.35, 0.0, 2.40), Vector2(2.00, 4.60), 0.0, Color(0.76, 0.34, 0.22))
	host._add_chair(bld, 0, "HearthLoungeChair_N", Vector3(-9.35, 0.0, 0.35), -145.0, Color(0.78, 0.28, 0.24))
	host._add_chair(bld, 0, "HearthLoungeChair_S", Vector3(-9.35, 0.0, 4.45), -35.0, Color(0.78, 0.28, 0.24))

	BuildingKit.add_floor_prop_box(bld, host._mats, 0, "BardStageDeck", Vector3(-9.80, 0.14, -6.70), Vector3(3.30, 0.28, 3.00), "wood_oak_furniture", 2.5, Color.WHITE, 0.0, true, LAYER_WALKABLE)
	BuildingKit.add_floor_rug(bld, host._mats, 0, "BardStageRug", Vector3(-9.80, 0.28, -6.70), Vector2(2.70, 2.40), 0.0, Color(0.76, 0.24, 0.20))
	BuildingKit.add_pennant_banner(bld, host._mats, "north", "BardStageBanner", Vector3(-9.80, 1.55, -8.55), 0.92, 1.75, 0.0, "crimson_gold")
	host._bld_record_audit(bld, 0, "tavern_bard_stage", "furniture", Vector3(-9.80, 0.0, -6.70), Vector3(3.30, 0.28, 3.00))

	var tav_tables: Array = [
		["TavernTable_SW", Vector3(-3.20, 0.0, 5.80)],
		["TavernTable_WS", Vector3(-8.80, 0.0, 6.40)],
		["TavernTable_NW", Vector3(-2.20, 0.0, -6.50)],
		["TavernTable_NE", Vector3( 1.80, 0.0, -7.20)],
		["TavernTable_SE", Vector3( 3.20, 0.0, 5.80)],
		["TavernTable_EC", Vector3( 4.40, 0.0, 2.60)],
	]
	for tb_v: Variant in tav_tables:
		var tb: Array = tb_v as Array
		var tname: String = str(tb[0])
		var tpos: Vector3 = tb[1] as Vector3
		BuildingKit.add_oak_table_set(bld, host._mats, 0, tname, tpos, Vector2(1.80, 0.94), 0.0, true, true)
		host._bld_record_audit(bld, 0, tname.to_lower(), "furniture", tpos, Vector3(1.80, 0.80, 0.94))

	BuildingKit.add_floor_wall_sconce(bld, host._mats, 0, "north", "Tavern1FSconce_N1", Vector3(-4.20, 2.55, -8.60), 0.0)
	BuildingKit.add_floor_wall_sconce(bld, host._mats, 0, "north", "Tavern1FSconce_N2", Vector3( 0.70, 2.55, -8.60), 0.0)
	BuildingKit.add_floor_wall_sconce(bld, host._mats, 0, "south", "Tavern1FSconce_S1", Vector3(-5.50, 2.55,  8.60), 180.0)
	BuildingKit.add_floor_wall_sconce(bld, host._mats, 0, "south", "Tavern1FSconce_S2", Vector3( 5.50, 2.55,  8.60), 180.0)
	host._add_potted_plant(bld, 0, "Tavern1FPlant_SE", Vector3(10.80, 0.0, 7.60), 0.86, -20.0)
	host._add_potted_plant(bld, 0, "Tavern1FPlant_SW", Vector3(-10.80, 0.0, 7.60), 0.86, 20.0)

	host._add_bld_npc(bld, 0, "marta", "marta", "掌柜 玛尔塔", Vector3(9.60, 0.0, 0.40), -90.0, "innkeeper", "inn_rest", "", "", [
		"欢迎来到三层晨风旅馆与大酒馆！地下橡木酒窖藏着十年黑橡麦酒，二楼三间观景客房也已铺好软床。",
		"想在二楼客房美美歇一晚吗？只要 30G 就能让全队恢复全部生命与魔力！",
	])
	host._add_bld_npc(bld, 0, "tavern_bartender", "patron_b", "酒保 雷恩", Vector3(9.60, 0.0, 2.60), -90.0, "酒保", "", "", "", [
		"刚从楼下 B1 橡木储酒窖现打的冰镇黑麦酒，配上烤肉拼盘最是解乏！",
	])
	host._add_bld_npc(bld, 0, "tavern_bard", "bard", "吟游诗人 布林", Vector3(-9.80, 0.28, -6.70), 135.0, "bard", "", "", "", [
		"♪ 环山王都四层灯火照着翡翠港湾，晨风酒馆的麦酒暖遍天涯旅人～",
		"走上东北橡木长梯来到二楼环廊，还能直接推开阳台门踏上崖壁栈桥直通山腰观景平台！",
	])
	host._add_bld_npc(bld, 0, "tavern_patron_a", "patron_a", "老水手 格雷", Vector3(-1.80, 0.0, 5.80), -90.0, "patron", "", "", "", [
		"在 0m 海湾水车码头停好船，上来喝一杯暖身麦酒，真是人生一大乐事！",
	])
	host._add_bld_interact(bld, 0, "tavern_inn_rest", "tavern_inn_rest", "晨风旅馆休息", "[E] 晨风大酒馆与旅馆休息（30G · 回复全队 HP/MP）", Vector3(6.00, 0.0, 0.40), "", 30)

	# -----------------------------------------------------------------------
	# Floor 2F: 旅馆客房环廊 (y = +4.4m)
	# -----------------------------------------------------------------------
	host._add_balustrade_run(bld, 1, "AtriumRail_N", Vector3(-9.60, 0.0, -2.50), Vector3(-2.00, 0.0, -2.50), 1.00)
	host._add_balustrade_run(bld, 1, "AtriumRail_S", Vector3(-9.60, 0.0,  2.50), Vector3(-2.00, 0.0,  2.50), 1.00)
	host._add_balustrade_run(bld, 1, "AtriumRail_W", Vector3(-9.60, 0.0, -2.50), Vector3(-9.60, 0.0,  2.50), 1.00)
	host._add_balustrade_run(bld, 1, "AtriumRail_E", Vector3(-2.00, 0.0, -2.50), Vector3(-2.00, 0.0,  2.50), 1.00)

	host._add_balustrade_run(bld, 1, "Stair2FRail_N", Vector3(1.20, 0.0, -5.70), Vector3(9.30, 0.0, -5.70), 1.00)
	host._add_balustrade_run(bld, 1, "Stair2FRail_S", Vector3(1.20, 0.0, -2.70), Vector3(9.30, 0.0, -2.70), 1.00)
	host._add_balustrade_run(bld, 1, "Stair2FRail_E", Vector3(9.30, 0.0, -5.70), Vector3(9.30, 0.0, -2.70), 1.00)

	BuildingKit.add_floor_prop_box(bld, host._mats, 1, "SuitePartition_W", Vector3(-4.00, 4.40 + 1.35, -7.25), Vector3(0.20, 2.70, 2.75), "plaster_timber_cream", 2.2, Color.WHITE, 0.0, true, LAYER_SOLID)
	BuildingKit.add_floor_prop_box(bld, host._mats, 1, "SuitePartition_E", Vector3( 4.00, 4.40 + 1.35, -7.25), Vector3(0.20, 2.70, 2.75), "plaster_timber_cream", 2.2, Color.WHITE, 0.0, true, LAYER_SOLID)

	var suite_specs: Array = [
		["Suite1", -8.00, Color(0.98, 0.90, 0.78), "crimson_gold"],
		["Suite2",  0.00, Color(0.78, 0.88, 0.98), "chapel_blue"],
		["Suite3",  8.00, Color(0.88, 0.96, 0.80), "teal_festival"],
	]
	for ss_v: Variant in suite_specs:
		var ss: Array = ss_v as Array
		var s_tag: String = str(ss[0])
		var sx: float = float(ss[1])
		var q_col: Color = ss[2] as Color
		var b_sty: String = str(ss[3])

		BuildingKit.add_floor_prop_box(bld, host._mats, 1, s_tag + "_PierL", Vector3(sx - 2.45, 4.40 + 1.35, -5.86), Vector3(2.30, 2.70, 0.20), "plaster_timber_cream", 2.2, Color.WHITE, 0.0, true, LAYER_SOLID)
		BuildingKit.add_floor_prop_box(bld, host._mats, 1, s_tag + "_PierR", Vector3(sx + 2.45, 4.40 + 1.35, -5.86), Vector3(2.30, 2.70, 0.20), "plaster_timber_cream", 2.2, Color.WHITE, 0.0, true, LAYER_SOLID)
		BuildingKit.add_floor_prop_box(bld, host._mats, 1, s_tag + "_ArchLintel", Vector3(sx, 4.40 + 2.52, -5.86), Vector3(2.60, 0.36, 0.24), "timber_beam_dark", 2.0, Color.WHITE, 0.0, true, LAYER_SOLID)

		BuildingKit.add_floor_rug(bld, host._mats, 1, s_tag + "_Rug", Vector3(sx, 4.40, -7.15), Vector2(4.40, 2.20), 0.0, q_col * 0.86)
		host._add_canopy_bed(bld, 1, s_tag + "_CanopyBed", Vector3(sx - 1.75, 0.0, -7.25), 0.0, q_col)
		host._bld_record_audit(bld, 1, s_tag.to_lower() + "_bed", "furniture", Vector3(sx - 1.75, 0.0, -7.25), Vector3(1.48, 2.30, 2.04))

		BuildingKit.add_floor_prop_box(bld, host._mats, 1, s_tag + "_Nightstand", Vector3(sx - 0.45, 4.40 + 0.28, -7.95), Vector3(0.56, 0.56, 0.56), "wood_oak_furniture", 1.5, Color.WHITE, 0.0, true, LAYER_SOLID)
		Prop3DLib.add_3d_lantern(BuildingKit._get_floor_parent(bld, 1), host._mats, s_tag + "_Lamp", Vector3(sx - 0.45, 4.40 + 0.56, -7.95), 0.30, 0.38, 1.55, false)
		BuildingKit.add_oak_table_set(bld, host._mats, 1, s_tag + "_Desk", Vector3(sx + 1.85, 4.40, -7.40), Vector2(1.45, 0.80), 0.0, false, false)
		host._add_chair(bld, 1, s_tag + "_DeskChair", Vector3(sx + 1.85, 0.0, -6.65), 180.0, Color(0.76, 0.28, 0.24))
		BuildingKit.add_floor_prop_box(bld, host._mats, 1, s_tag + "_Chest", Vector3(sx + 2.95, 4.40 + 0.28, -7.65), Vector3(0.84, 0.56, 0.52), "wood_oak_furniture", 1.4, Color(0.86, 0.72, 0.56), 0.0, true, LAYER_SOLID)
		BuildingKit.add_floor_prop_box(bld, host._mats, 1, s_tag + "_ChestStrap", Vector3(sx + 2.95, 4.40 + 0.32, -7.65), Vector3(0.14, 0.58, 0.58), "curb_stone", 0.8, Color(0.30, 0.32, 0.36), 0.0, true, LAYER_SOLID)
		BuildingKit.add_pennant_banner(bld, host._mats, "north", s_tag + "_Banner", Vector3(sx - 2.35, 4.40 + 1.45, -8.55), 0.72, 1.40, 0.0, b_sty)
		host._add_bld_light(bld, 1, s_tag + "_WarmLight", Vector3(sx, 2.30, -7.10), Color("#FFE0A4"), 1.65, 11.0, 0.04, 3.5)

	BuildingKit.add_floor_rug(bld, host._mats, 1, "Lounge2F_RugSW", Vector3(-6.20, 4.40, 5.60), Vector2(5.40, 3.20), 0.0, Color(0.76, 0.24, 0.20))
	BuildingKit.add_oak_table_set(bld, host._mats, 1, "Lounge2F_TeaTable", Vector3(-6.20, 4.40, 5.60), Vector2(1.60, 0.92), 0.0, false, true)
	host._add_chair(bld, 1, "Lounge2F_ChairL", Vector3(-7.45, 0.0, 5.60), 90.0, Color(0.78, 0.28, 0.24))
	host._add_chair(bld, 1, "Lounge2F_ChairR", Vector3(-4.95, 0.0, 5.60), -90.0, Color(0.78, 0.28, 0.24))
	host._add_potted_plant(bld, 1, "Lounge2F_PlantSW", Vector3(-10.80, 0.0, 7.60), 0.88, 25.0)
	host._add_potted_plant(bld, 1, "Lounge2F_PlantSE", Vector3(10.80, 0.0, 7.60), 0.88, -25.0)

	BuildingKit.add_floor_wall_sconce(bld, host._mats, 1, "south", "Tavern2FSconce_SL", Vector3(-4.80, 4.40 + 2.35, 8.60), 180.0)
	BuildingKit.add_floor_wall_sconce(bld, host._mats, 1, "south", "Tavern2FSconce_SR", Vector3( 4.80, 4.40 + 2.35, 8.60), 180.0)
	BuildingKit.add_floor_wall_sconce(bld, host._mats, 1, "west",  "Tavern2FSconce_W",  Vector3(-11.60, 4.40 + 2.35, 2.60), 90.0)
	BuildingKit.add_floor_wall_sconce(bld, host._mats, 1, "east",  "Tavern2FSconce_E",  Vector3(11.60, 4.40 + 2.35, 2.20), -90.0)

	host._add_bld_npc(bld, 1, "tavern_inn_guest", "villager_f", "旅馆贵客 艾琳", Vector3(-4.95, 0.0, 4.20), 160.0, "房客", "", "", "", [
		"二楼走廊的雕花木栏正好俯瞰一楼壁炉与大厅，三间大床客房宽敞又隔音呢。",
		"推开南侧二楼门就是连向山崖阶梯栈桥的前廊，直接能散步去领主庄园赏景！",
	])
	host._add_bld_interact(bld, 1, "tavern_2f_bed_inspect", "tavern", "二楼观景客房大床", "[E] 察看天鹅绒篷顶客房", Vector3(-1.40, 0.0, -5.60), "松软鹅绒被叠得整整齐齐，床头铜灯透出暖光，楼下大酒馆的琴声轻轻传上回廊。")


# ---------------------------------------------------------------------------
# 2. hawk_smithy — 霍克武器与防具工坊 (1F / 2F, 20 x 16m)
# ---------------------------------------------------------------------------
static func build_hawk_smithy(host: Node, cmap: Dictionary) -> void:
	var windows: Array[Dictionary] = [
		{"wall": "south", "offset": -5.8, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "south", "offset":  5.8, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "north", "offset":  2.4, "y": 2.05, "w": 1.75, "h": 1.50},
		{"wall": "west",  "offset":  2.2, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "east",  "offset":  2.6, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "north", "offset": -5.8, "y": 6.25, "w": 1.75, "h": 1.50},
		{"wall": "north", "offset":  0.0, "y": 6.25, "w": 1.75, "h": 1.50},
		{"wall": "north", "offset":  5.8, "y": 6.25, "w": 1.75, "h": 1.50},
		{"wall": "south", "offset": -5.8, "y": 6.25, "w": 1.75, "h": 1.50},
		{"wall": "south", "offset":  0.0, "y": 6.25, "w": 1.75, "h": 1.50},
		{"wall": "south", "offset":  5.8, "y": 6.25, "w": 1.75, "h": 1.50},
		# 2F West & East kept on South half (+3.8) so West/East 2F doors (-5.6 / -4.4) stay wide open
		{"wall": "west",  "offset":  3.8, "y": 6.25, "w": 1.75, "h": 1.50},
		{"wall": "east",  "offset":  3.8, "y": 6.25, "w": 1.75, "h": 1.50},
	]
	var bld: Dictionary = host._build_bld(cmap, "hawk_smithy", {
		"id": "hawk_smithy",
		"name_zh": "霍克武器与防具工坊",
		"center": Vector3(-74.0, 9.0, -25.0),
		"face_target_xz": Vector2(0.0, 0.0),
		"size": Vector3(20.0, 8.8, 16.0),
		"plinth_y": 0.20,
		"floors": [
			{"idx": 0, "code": "1F", "label_zh": "1F 重型锻造车间", "y_local": 0.0, "ceil_h": 4.4},
			{"idx": 1, "code": "2F", "label_zh": "2F 骑士兵甲陈列厅", "y_local": 4.4, "ceil_h": 4.4},
		],
		"has_basement_cutout": false,
		"has_rooftop_garden": false,
		"wall_tex": "stone_foundation",
		"lower_wall_tex": "stone_foundation",
		"facade_style": "smithy",
		"ext_stair_side": "west",
		"plinth_tex": "stone_foundation",
		"roof_tex": "roof_slate_blue",
		"floor_tex": "plaza_flagstone",
		"floor_2f_tex": "wood_planks_oak",
		"roof_rafter_tex": "timber_beam_dark",
		"door_style": "smithy",
		"door_width": 2.8,
		"door_height": 3.0,
		"door_x": 0.0,
		"door_2f": [
			{"side": "west", "offset": -5.60, "width": 2.00, "height": 2.55, "y": 4.4, "style": "smithy", "swing_sign": 1.0},
			{"side": "east", "offset": -4.40, "width": 2.00, "height": 2.55, "y": 4.4, "style": "smithy", "swing_sign": 1.0},
		],
		"sign_kind": "smithy",
		"has_chimney": true,
		"chimney_local_xz": Vector2(-5.5, -5.2),
		"has_dormers": true,
		"windows": windows,
		"stair_openings": [
			{"floor_idx": 1, "rect_xz": Rect2(-0.85, -6.25, 8.30, 2.90)},
		],
	})

	BuildingKit.add_interior_staircase(bld, host._mats, "SmithyIronOakStair", 0, 1, Vector3(7.20, 0.0, -4.80), Vector3(-0.60, 4.40, -4.80), 2.40, 15, "wood_oak_furniture", "timber_beam_dark")
	BuildingKit.add_ceiling_chandelier(bld, host._mats, "SmithyChandelierW", Vector3(-4.80, 8.60, 0.80), 1.65, 1.25, 2.3, 15.0)
	BuildingKit.add_ceiling_chandelier(bld, host._mats, "SmithyChandelierE", Vector3( 4.60, 8.60, 0.80), 1.65, 1.25, 2.3, 15.0)

	# West 2F Balcony + West Iron-Oak Exterior Staircase + East 2F Parkour Threshold Deck
	BuildingKit.add_2f_balcony_and_door(bld, host._mats, "west", 4.4, -5.60, 3.20, 2.40, "smithy", [{"edge": "right", "s0": -1.2, "s1": 1.2}])
	BuildingKit.add_exterior_staircase(bld, host._mats, "SmithyWestExtStair", Vector3(-11.45, -0.20, 2.20), Vector3(-11.45, 4.37, -3.94), 1.90, 14, "wood_oak_furniture", "timber_beam_dark", 0)
	BuildingKit.seal_wall_stair_crevice(bld, host._mats, "SmithyWestCreviceSeal_Lo", Vector3(-10.165, 0.4025, 0.96), Vector3(0.27, 1.095, 2.32), "stone_foundation", 0)
	BuildingKit.seal_wall_stair_crevice(bld, host._mats, "SmithyWestCreviceSeal_Hi", Vector3(-10.165, 1.1275, -2.05), Vector3(0.27, 2.545, 3.62), "stone_foundation", 0)
	var smithy_east_thresh: Node3D = host._add_exterior_rect_deck(
		bld, "SmithyEastParkourThreshold",
		Rect2(10.03, -5.60, 0.34, 2.40), 4.28, 0.18,
		"harbor_wood_pier", 1.8, Color(0.98, 0.94, 0.88), [], 1
	)
	if smithy_east_thresh != null:
		host._add_exterior_knee_brace(smithy_east_thresh, bld, "SmithyEastThreshBrace_N", Vector3(10.04, 3.60, -5.30), Vector3(10.32, 4.10, -5.30), 0.16)
		host._add_exterior_knee_brace(smithy_east_thresh, bld, "SmithyEastThreshBrace_S", Vector3(10.04, 3.60, -3.50), Vector3(10.32, 4.10, -3.50), 0.16)
	BuildingKit.apply_building_facade_craft(bld, host._mats, str(bld.get("facade_style", "smithy")))

	# -----------------------------------------------------------------------
	# Floor 1F: 重型锻造车间 (y = 0.0m)
	# -----------------------------------------------------------------------
	var fg_1f: Node3D = BuildingKit._get_floor_parent(bld, 0)
	var forge_omni: OmniLight3D = BuildingKit.add_hearth_fireplace(bld, host._mats, 0, "HawkForgeHearth", Vector3(-6.40, 0.0, -6.20), 0.0, 1.24, 4.08)
	if forge_omni != null:
		forge_omni.light_color = Color("#FF7D2A")
		forge_omni.omni_range = 14.0
	var f_flame: Node3D = fg_1f.get_node_or_null("HawkForgeHearth/HearthFire3D/FlamePlumes3D") as Node3D
	if f_flame != null:
		host._flame_plumes.append({"node": f_flame, "phase": 0.9})
	host._bld_record_audit(bld, 0, "smithy_forge_hearth", "furniture", Vector3(-6.40, 0.0, -6.20), Vector3(2.70, 3.60, 1.95))

	BuildingKit.add_floor_prop_box(bld, host._mats, 0, "ForgeBellowsFrame", Vector3(-8.55, 0.38, -4.90), Vector3(0.84, 0.76, 1.08), "timber_beam_dark", 1.8, Color.WHITE, 22.0, true, LAYER_SOLID)
	var bellows_top: MeshInstance3D = BuildingKit.add_floor_prop_box(bld, host._mats, 0, "ForgeBellowsBag", Vector3(-8.52, 0.90, -4.90), Vector3(0.68, 0.22, 0.92), "tavern_wood_wainscot", 1.5, Color(0.84, 0.56, 0.36), 22.0, true, LAYER_SOLID)
	host._bellows_boards.append({"node": bellows_top, "base_y": 0.90, "phase": 0.0})

	# Heavy Steel Anvil on Oak Stump with smooth CylinderShape3D collider
	BuildingKit.add_floor_prop_box(bld, host._mats, 0, "AnvilA_Stump", Vector3(-5.20, 0.28, -2.50), Vector3(0.68, 0.56, 0.68), "timber_beam_dark", 1.6, Color.WHITE, 14.0, false)
	BuildingKit.add_floor_prop_box(bld, host._mats, 0, "AnvilA_Body", Vector3(-5.20, 0.76, -2.50), Vector3(0.90, 0.40, 0.48), "curb_stone", 1.4, Color(0.32, 0.35, 0.40), 14.0, false)
	BuildingKit.add_floor_prop_box(bld, host._mats, 0, "AnvilA_Horn", Vector3(-4.62, 0.81, -2.64), Vector3(0.28, 0.18, 0.24), "curb_stone", 1.2, Color(0.38, 0.42, 0.48), 14.0, false)
	BuildingKit.add_cyl_furniture_col(bld, "AnvilA_CylCol", Vector3(-5.20, 0.50, -2.50), 0.50, 1.02, LAYER_SOLID)
	host._bld_record_audit(bld, 0, "smithy_anvil_a", "furniture", Vector3(-5.20, 0.0, -2.50), Vector3(0.90, 0.96, 0.68))

	BuildingKit.add_floor_prop_box(bld, host._mats, 0, "QuenchTrough_Body", Vector3(-7.80, 0.42, -2.30), Vector3(1.36, 0.84, 0.78), "wood_oak_furniture", 1.6, Color(0.82, 0.72, 0.60), 8.0, true, LAYER_SOLID)
	BuildingKit.add_floor_prop_box(bld, host._mats, 0, "QuenchTrough_Water", Vector3(-7.80, 0.86, -2.30), Vector3(1.22, 0.04, 0.64), "water_stone_moss", 1.0, Color(0.28, 0.68, 0.74), 8.0, true, LAYER_SOLID)
	BuildingKit.add_barrel_cluster(bld, host._mats, 0, "SmithyQuenchBarrel", Vector3(-8.20, 0.0, -0.50), 2, 14.0)

	BuildingKit.add_crate_stack(bld, host._mats, 0, "SmithyCoalCrates", Vector3(-8.20, 0.0, 5.20), 16.0, "timber_beam_dark", Color(0.42, 0.40, 0.42))
	BuildingKit.add_floor_prop_box(bld, host._mats, 0, "SmithyIngotPallet", Vector3(-8.20, 0.14, 2.20), Vector3(1.04, 0.28, 1.04), "wood_oak_furniture", 1.5, Color.WHITE, 0.0, true, LAYER_SOLID)
	for ii: int in range(3):
		BuildingKit.add_floor_prop_box(bld, host._mats, 0, "IronIngotLo_%d" % ii, Vector3(-8.20, 0.37, 1.92 + float(ii) * 0.28), Vector3(0.76, 0.18, 0.18), "curb_stone", 0.8, Color(0.45, 0.50, 0.58), 0.0, true, LAYER_SOLID)
	for ij: int in range(2):
		BuildingKit.add_floor_prop_box(bld, host._mats, 0, "IronIngotHi_%d" % ij, Vector3(-8.20, 0.55, 2.06 + float(ij) * 0.28), Vector3(0.72, 0.18, 0.18), "curb_stone", 0.8, Color(0.52, 0.58, 0.66), 6.0, true, LAYER_SOLID)

	BuildingKit.add_counter(bld, host._mats, 0, "SmithySalesCounter", Vector3(4.80, 0.0, 2.80), 3.60, 0.86, 1.02, 90.0, "wood_oak_furniture")
	BuildingKit.add_floor_prop_box(bld, host._mats, 0, "SmithyCounterSword", Vector3(4.80, 1.06, 2.35), Vector3(0.14, 0.08, 0.76), "curb_stone", 0.6, Color(0.95, 0.98, 1.04), 18.0, true, LAYER_SOLID)
	Prop3DLib.add_3d_lantern(fg_1f, host._mats, "SmithyCounterLamp", Vector3(4.80, 1.02, 3.65), 0.32, 0.42, 1.50, false)
	host._bld_record_audit(bld, 0, "smithy_sales_counter", "furniture", Vector3(4.80, 0.0, 2.80), Vector3(1.00, 1.02, 3.74))

	host._add_weapon_display_rack(bld, 0, "Smithy1FRackE", Vector3(8.80, 0.0, 0.0), 2.80, 0.0)
	host._add_armor_pedestal(bld, 0, "Smithy1FArmorSE", Vector3(8.50, 0.0, 5.80), -35.0, Color(0.84, 0.88, 0.96))

	BuildingKit.add_floor_wall_sconce(bld, host._mats, 0, "south", "Smithy1FSconce_SL", Vector3(-3.40, 2.55, 7.60), 180.0)
	BuildingKit.add_floor_wall_sconce(bld, host._mats, 0, "south", "Smithy1FSconce_SR", Vector3( 3.40, 2.55, 7.60), 180.0)
	BuildingKit.add_floor_wall_sconce(bld, host._mats, 0, "west",  "Smithy1FSconce_W",  Vector3(-9.60, 2.55, -1.20), 90.0)
	BuildingKit.add_floor_wall_sconce(bld, host._mats, 0, "east",  "Smithy1FSconce_E",  Vector3( 9.60, 2.55, -1.20), -90.0)

	host._add_bld_npc(bld, 0, "hawk", "hawk", "铁匠 霍克", Vector3(6.40, 0.0, 2.80), -90.0, "武器店老板", "weapon_shop", "hawk_forge", "hawk_forge_talk")
	host._add_bld_npc(bld, 0, "smithy_apprentice", "guard_rain", "锻造见习骑士 卡尔", Vector3(-4.20, 0.0, 1.00), 155.0, "见习骑士", "", "", "", [
		"风箱鼓起高炉烈焰，主铁砧上刚淬火的骑士长剑与风钢甲正泛着寒光呢！",
		"顺着北侧铁木楼梯上二楼，还有四具传世骑士甲胄和晨风神兵设计蓝图供您检阅！",
	])
	host._add_bld_shop(bld, 0, "hawk_forge", "霍克风钢锻造工坊", "霍克武器与防具工坊", "weapon_shop", "weapon", "hawk", Vector3(3.20, 0.0, 2.80), 90.0, "[E] 霍克武器与防具工坊 · 锻造装备")

	# -----------------------------------------------------------------------
	# Floor 2F: 骑士兵甲陈列厅与蓝图室 (y = +4.4m)
	# -----------------------------------------------------------------------
	host._add_balustrade_run(bld, 1, "Smithy2FRail_N", Vector3(-0.85, 0.0, -6.30), Vector3(7.50, 0.0, -6.30), 1.00)
	host._add_balustrade_run(bld, 1, "Smithy2FRail_S", Vector3(-0.85, 0.0, -3.30), Vector3(7.50, 0.0, -3.30), 1.00)
	host._add_balustrade_run(bld, 1, "Smithy2FRail_E", Vector3( 7.50, 0.0, -6.30), Vector3(7.50, 0.0, -3.30), 1.00)

	BuildingKit.add_floor_rug(bld, host._mats, 1, "ArmoryCarpetMain", Vector3(0.40, 4.40, 2.80), Vector2(9.40, 3.80), 0.0, Color(0.80, 0.22, 0.20))
	BuildingKit.add_floor_rug(bld, host._mats, 1, "ArmoryCarpetWest", Vector3(-6.40, 4.40, 0.60), Vector2(4.00, 9.20), 0.0, Color(0.80, 0.22, 0.20))

	# 4 Knight Armor Pedestals: smooth CylinderShape3D (radius=0.46) shifted to x=-7.25 for >= 1.97m West passage clearance
	host._add_armor_pedestal(bld, 1, "Armory2FPedestal_1", Vector3(-7.25, 0.0, -1.60),  90.0, Color(0.84, 0.90, 0.98))
	host._add_armor_pedestal(bld, 1, "Armory2FPedestal_2", Vector3(-7.25, 0.0,  1.40),  90.0, Color(0.94, 0.88, 0.72))
	host._add_armor_pedestal(bld, 1, "Armory2FPedestal_3", Vector3(-7.25, 0.0,  5.60),  55.0, Color(0.84, 0.90, 0.98))
	host._add_armor_pedestal(bld, 1, "Armory2FPedestal_4", Vector3( 7.60, 0.0,  5.60), -55.0, Color(0.96, 0.90, 0.68))

	BuildingKit.add_weapon_shield_trophy(bld, host._mats, "north", "Armory2FShield_NL", Vector3(-2.90, 4.40 + 2.05, -7.53), 1.05, 1.22, 0.0)
	BuildingKit.add_weapon_shield_trophy(bld, host._mats, "north", "Armory2FShield_NR", Vector3( 2.90, 4.40 + 2.05, -7.53), 1.05, 1.22, 0.0)
	BuildingKit.add_weapon_shield_trophy(bld, host._mats, "west",  "Armory2FShield_WC", Vector3(-9.53, 4.40 + 2.05,  0.00), 1.05, 1.22, 90.0)
	BuildingKit.add_pennant_banner(bld, host._mats, "south", "Armory2FBanner_SL", Vector3(-2.90, 4.40 + 1.85, 7.55), 0.82, 1.65, 180.0, "crimson_gold")
	BuildingKit.add_pennant_banner(bld, host._mats, "south", "Armory2FBanner_SR", Vector3( 2.90, 4.40 + 1.85, 7.55), 0.82, 1.65, 180.0, "crimson_gold")

	BuildingKit.add_oak_table_set(bld, host._mats, 1, "DraftingTable2F", Vector3(4.40, 4.40, 1.20), Vector2(2.30, 1.15), 0.0, false, false)
	BuildingKit.add_floor_prop_box(bld, host._mats, 1, "BlueprintParchment", Vector3(4.20, 4.40 + 0.82, 1.20), Vector3(1.16, 0.04, 0.78), "bounty_board_parchment", 1.2, Color(0.96, 0.98, 1.04), -6.0, true, LAYER_SOLID)
	BuildingKit.add_floor_prop_box(bld, host._mats, 1, "BlueprintSwordSketch", Vector3(4.20, 4.40 + 0.855, 1.20), Vector3(0.68, 0.03, 0.12), "roof_slate_blue", 0.6, Color(0.32, 0.62, 0.92), 18.0, true, LAYER_SOLID)
	BuildingKit.add_floor_prop_box(bld, host._mats, 1, "BlueprintCalipers", Vector3(4.95, 4.40 + 0.84, 1.05), Vector3(0.24, 0.06, 0.16), "wood_oak_furniture", 0.5, Color(1.22, 0.98, 0.46), 32.0, false)
	Prop3DLib.add_3d_lantern(BuildingKit._get_floor_parent(bld, 1), host._mats, "DraftingLamp2F", Vector3(5.25, 4.40 + 0.80, 1.50), 0.30, 0.38, 1.55, false)
	host._add_chair(bld, 1, "DraftingStool2F", Vector3(4.40, 0.0, 2.15), 180.0, Color(0.76, 0.28, 0.24))
	host._bld_record_audit(bld, 1, "smithy_2f_drafting_table", "furniture", Vector3(4.40, 0.0, 1.20), Vector3(2.30, 0.88, 1.15))

	host._add_weapon_display_rack(bld, 1, "Armory2FRackE", Vector3(8.80, 0.0, 0.0), 3.20, 0.0)
	host._add_weapon_display_rack(bld, 1, "Armory2FRackNW", Vector3(-3.20, 0.0, -6.90), 2.40, -90.0)

	BuildingKit.add_floor_wall_sconce(bld, host._mats, 1, "south", "Smithy2FSconce_SL", Vector3(-2.90, 4.40 + 2.35, 7.60), 180.0)
	BuildingKit.add_floor_wall_sconce(bld, host._mats, 1, "south", "Smithy2FSconce_SR", Vector3( 2.90, 4.40 + 2.35, 7.60), 180.0)

	host._add_bld_npc(bld, 1, "smithy_armorer", "patron_b", "王都甲胄匠师 格伦", Vector3(2.50, 0.0, 2.35), 45.0, "兵甲匠师", "", "", "", [
		"长红毯两侧陈列着四具风铃骑士团制式板甲，桌上铺着全新的风铃圣剑锻造蓝图呢！",
		"东侧跳台外廊正对后巷木箱攀爬线，西侧铁木外梯则可直下工坊庭院。",
	])
	host._add_bld_interact(bld, 1, "smithy_2f_blueprints", "tavern", "风铃长剑锻造蓝图桌", "[E] 察看风铃长剑锻造蓝图", Vector3(2.80, 0.0, 1.20), "蓝图上细致绘着风钢剑脊的淬火纹路与黄铜护手配重比例，旁侧还放着精密游标卡尺。")


# ---------------------------------------------------------------------------
# 3. alchemy_atelier — 星露道具与炼金杂货馆 (1F / 2F / Walkable Rooftop Herb Garden)
# ---------------------------------------------------------------------------
static func build_alchemy_atelier(host: Node, cmap: Dictionary) -> void:
	var windows: Array[Dictionary] = [
		{"wall": "south", "offset": -5.6, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "south", "offset":  5.6, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "north", "offset": -5.8, "y": 2.05, "w": 1.75, "h": 1.50},
		{"wall": "west",  "offset":  2.4, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "east",  "offset":  0.0, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "north", "offset": -5.8, "y": 6.30, "w": 1.80, "h": 1.65},
		{"wall": "north", "offset":  0.0, "y": 6.30, "w": 1.80, "h": 1.65},
		{"wall": "north", "offset":  5.8, "y": 6.30, "w": 1.80, "h": 1.65},
		{"wall": "south", "offset": -5.8, "y": 6.30, "w": 1.80, "h": 1.65},
		{"wall": "south", "offset":  0.0, "y": 6.30, "w": 1.80, "h": 1.65},
		{"wall": "south", "offset":  5.8, "y": 6.30, "w": 1.80, "h": 1.65},
		{"wall": "west",  "offset": -3.8, "y": 6.30, "w": 1.80, "h": 1.65},
		{"wall": "west",  "offset":  3.8, "y": 6.30, "w": 1.80, "h": 1.65},
		# 2F East windows placed cleanly away from East 2F balcony door at offset=+1.60
		{"wall": "east",  "offset": -3.8, "y": 6.30, "w": 1.85, "h": 1.70},
		{"wall": "east",  "offset":  5.0, "y": 6.30, "w": 1.85, "h": 1.70},
	]
	var bld: Dictionary = host._build_bld(cmap, "alchemy_atelier", {
		"id": "alchemy_atelier",
		"name_zh": "星露道具与炼金杂货馆",
		"center": Vector3(76.0, 9.0, 20.0),
		"face_target_xz": Vector2(0.0, 0.0),
		"size": Vector3(20.0, 8.8, 16.0),
		"plinth_y": 0.20,
		"floors": [
			{"idx": 0, "code": "1F", "label_zh": "1F 旅人杂货药水铺", "y_local": 0.0, "ceil_h": 4.4},
			{"idx": 1, "code": "2F", "label_zh": "2F 蒸馏实验室与温房", "y_local": 4.4, "ceil_h": 4.4},
		],
		"has_basement_cutout": false,
		"has_rooftop_garden": true,
		"rooftop_label_zh": "星露草药空中药园",
		"auto_rooftop_deck": true,
		"rooftop_openings": [
			{"side": "south", "center": 0.0, "width": 3.80},
			{"side": "east",  "center": -6.80, "width": 2.40},
		],
		"wall_tex": "plaster_sage_trim",
		"lower_wall_tex": "curb_stone",
		"facade_style": "alchemy",
		"ext_stair_side": "east",
		"plinth_tex": "stone_foundation",
		"roof_tex": "roof_slate_blue",
		"floor_tex": "wood_planks_oak",
		"floor_2f_tex": "wood_planks_oak",
		"roof_rafter_tex": "timber_beam_dark",
		"door_style": "cottage",
		"door_width": 2.6,
		"door_height": 2.8,
		"door_x": 0.0,
		"door_2f": [
			{"side": "east", "offset": 1.60, "width": 2.00, "height": 2.55, "y": 4.4, "style": "cottage", "swing_sign": 1.0},
		],
		"sign_kind": "alchemy",
		"has_chimney": true,
		"chimney_local_xz": Vector2(5.2, -5.2),
		"has_dormers": false,
		"windows": windows,
		"stair_openings": [
			{"floor_idx": 1, "rect_xz": Rect2(-0.85, -6.25, 8.30, 2.90)},
		],
	})

	BuildingKit.add_interior_staircase(bld, host._mats, "AtelierOakStair", 0, 1, Vector3(7.20, 0.0, -4.80), Vector3(-0.60, 4.40, -4.80), 2.40, 15, "wood_oak_furniture", "timber_beam_dark")
	BuildingKit.add_ceiling_chandelier(bld, host._mats, "AtelierChandelierW", Vector3(-4.80, 8.60, 0.80), 1.55, 1.25, 2.3, 15.0)
	BuildingKit.add_ceiling_chandelier(bld, host._mats, "AtelierChandelierE", Vector3( 4.80, 8.60, 0.80), 1.55, 1.25, 2.3, 15.0)

	# Exterior 2-Flight East Staircase (Ground -> 2F Balcony -> Rooftop Herb Garden)
	BuildingKit.add_2f_balcony_and_door(bld, host._mats, "east", 4.4, -1.60, 3.60, 2.40, "cottage", [
		{"edge": "left",  "s0": -1.2, "s1": 1.2},
		{"edge": "right", "s0": -1.2, "s1": 1.2},
	])
	host._notch_rooftop_bridge_mouth(bld, Rect2(-2.05, 7.20, 4.10, 1.08), 8.26)
	BuildingKit.add_exterior_staircase(bld, host._mats, "AtelierExtStair_1F2F", Vector3(11.48, -0.20, 9.40), Vector3(11.48, 4.37, 3.46), 1.90, 14, "stone_foundation", "timber_beam_dark", 0)
	BuildingKit.seal_wall_stair_crevice(bld, host._mats, "AtelierEastCreviceSeal_Lo", Vector3(10.18, 0.50, 6.65), Vector3(0.30, 1.80, 1.70), "curb_stone", 0)
	BuildingKit.seal_wall_stair_crevice(bld, host._mats, "AtelierEastCreviceSeal_Hi", Vector3(10.18, 1.225, 4.65), Vector3(0.30, 3.25, 2.22), "curb_stone", 0)
	BuildingKit.add_exterior_staircase(bld, host._mats, "AtelierExtStair_2FRoof", Vector3(11.55, 4.40, -0.20), Vector3(11.55, 8.77, -5.54), 1.90, 14, "wood_oak_furniture", "timber_beam_dark", 1)
	var al_roof_deck: Node3D = host._add_exterior_rect_deck(
		bld, "AtelierRooftopLanding",
		Rect2(10.26, -8.00, 2.50, 2.40), 8.80, 0.18,
		"harbor_wood_pier", 2.2, Color(0.98, 0.94, 0.88), ["north", "east"], 2
	)
	if al_roof_deck != null:
		host._add_exterior_knee_brace(al_roof_deck, bld, "AtelierRoofLandingBrace_N", Vector3(10.04, 7.10, -7.65), Vector3(11.85, 8.62, -7.65), 0.20)
		host._add_exterior_knee_brace(al_roof_deck, bld, "AtelierRoofLandingBrace_S", Vector3(10.04, 7.10, -5.95), Vector3(11.85, 8.62, -5.95), 0.20)
	BuildingKit.apply_building_facade_craft(bld, host._mats, str(bld.get("facade_style", "alchemy")))

	# -----------------------------------------------------------------------
	# Floor 1F: 旅人杂货药水铺 (y = 0.0m)
	# -----------------------------------------------------------------------
	var fg_1f: Node3D = BuildingKit._get_floor_parent(bld, 0)
	BuildingKit.add_floor_rug(bld, host._mats, 0, "Atelier1FRugL", Vector3(-4.80, 0.0, 1.20), Vector2(4.60, 5.40), 0.0, Color(0.22, 0.44, 0.62))
	BuildingKit.add_floor_rug(bld, host._mats, 0, "Atelier1FRugR", Vector3( 4.80, 0.0, 1.80), Vector2(4.40, 5.00), 0.0, Color(0.86, 0.44, 0.24))

	BuildingKit.add_counter(bld, host._mats, 0, "AlchemyItemCounter", Vector3(-3.80, 0.0, 1.40), 3.60, 0.86, 1.00, 90.0, "wood_oak_furniture")
	BuildingKit.add_floor_prop_box(bld, host._mats, 0, "AlchemyMortarBowl", Vector3(-3.80, 1.08, 0.60), Vector3(0.28, 0.16, 0.28), "curb_stone", 0.6, Color(0.88, 0.88, 0.86), 0.0, false)
	BuildingKit.add_floor_prop_box(bld, host._mats, 0, "AlchemyPestle", Vector3(-3.76, 1.20, 0.64), Vector3(0.07, 0.20, 0.07), "wood_oak_furniture", 0.5, Color.WHITE, 24.0, false)
	BuildingKit.add_floor_prop_box(bld, host._mats, 0, "AlchemyCounterFlaskA", Vector3(-3.80, 1.15, 1.55), Vector3(0.20, 0.30, 0.20), "plaster_sage_trim", 0.6, Color(0.42, 1.08, 0.76), 15.0, false, LAYER_SOLID, 0.85)
	BuildingKit.add_floor_prop_box(bld, host._mats, 0, "AlchemyCounterFlaskB", Vector3(-3.80, 1.13, 2.15), Vector3(0.18, 0.26, 0.18), "plaster_warm_ochre", 0.6, Color(1.18, 0.92, 0.36), -12.0, false, LAYER_SOLID, 0.75)
	Prop3DLib.add_3d_lantern(fg_1f, host._mats, "AlchemyCounterLamp", Vector3(-3.80, 1.00, 2.85), 0.30, 0.38, 1.50, false)
	host._bld_record_audit(bld, 0, "alchemy_1f_item_counter", "furniture", Vector3(-3.80, 0.0, 1.40), Vector3(1.00, 1.00, 3.74))

	BuildingKit.add_counter(bld, host._mats, 0, "AtelierCurioCounter", Vector3(4.40, 0.0, 2.20), 3.20, 0.86, 0.98, -90.0, "wood_oak_furniture")
	BuildingKit.add_floor_prop_box(bld, host._mats, 0, "CurioDisplayBellA", Vector3(4.40, 1.13, 1.50), Vector3(0.24, 0.30, 0.24), "wood_oak_furniture", 0.7, Color(1.22, 0.96, 0.44), 12.0, false)
	BuildingKit.add_floor_prop_box(bld, host._mats, 0, "CurioDisplayCharmB", Vector3(4.40, 1.12, 2.25), Vector3(0.28, 0.26, 0.28), "tapestry_windbell", 0.8, Color(0.56, 1.08, 0.92), -14.0, false)
	Prop3DLib.add_3d_lantern(fg_1f, host._mats, "CurioCounterLamp", Vector3(4.40, 0.98, 3.25), 0.30, 0.38, 1.45, false)
	host._bld_record_audit(bld, 0, "alchemy_1f_curio_counter", "furniture", Vector3(4.40, 0.0, 2.20), Vector3(1.00, 0.98, 3.34))

	host._add_bottle_cabinet(bld, 0, "Alchemy1FBottleCabW", Vector3(-8.95, 0.0, -2.80), 4.00, 2.95, 180.0, "alchemy")
	BuildingKit.add_bookshelf(bld, host._mats, 0, "Alchemy1FShelfN", Vector3(-2.40, 0.0, -7.25), 2.80, 2.60, 0.0)
	BuildingKit.add_bookshelf(bld, host._mats, 0, "Alchemy1FShelfW", Vector3(-8.95, 0.0, 5.20), 2.20, 2.50, 90.0)
	BuildingKit.add_crate_stack(bld, host._mats, 0, "Alchemy1FHerbCratesW", Vector3(-7.40, 0.0, 6.00), 14.0, "wood_oak_furniture", Color(0.84, 0.92, 0.80))
	BuildingKit.add_crate_stack(bld, host._mats, 0, "Alchemy1FPackCratesE", Vector3(8.00, 0.0, 5.80), -18.0, "wood_oak_furniture", Color(0.92, 0.84, 0.72))
	host._add_potted_plant(bld, 0, "Alchemy1FPlant_SE", Vector3(8.60, 0.0, -0.60), 0.84, -35.0)
	host._add_potted_plant(bld, 0, "Alchemy1FPlant_SW", Vector3(-8.40, 0.0, -6.40), 0.84, 25.0)

	BuildingKit.add_floor_wall_sconce(bld, host._mats, 0, "south", "Alchemy1FSconce_SL", Vector3(-3.30, 2.55, 7.60), 180.0)
	BuildingKit.add_floor_wall_sconce(bld, host._mats, 0, "south", "Alchemy1FSconce_SR", Vector3( 3.30, 2.55, 7.60), 180.0)
	BuildingKit.add_floor_wall_sconce(bld, host._mats, 0, "east",  "Alchemy1FSconce_E",  Vector3( 9.60, 2.55, -1.20), -90.0)

	host._add_bld_npc(bld, 0, "atelier_shopkeeper", "villager_f", "药水店主 芙琳", Vector3(-5.30, 0.0, 1.40), 90.0, "道具店老板", "item_shop", "item_alchemy", "alchemy_talk", [
		"欢迎来到星露道具与炼金杂货馆！一楼陈列着旅人常用的治疗草药、魔力以太与风铃护符。",
		"踏上东北橡木楼梯经过二楼温室阳台，再沿外梯直上楼顶，还能逛逛星露空中药园并过花桥直达总行会！",
	])
	host._add_bld_npc(bld, 0, "bell_artisan", "merchant", "风铃匠 露娜", Vector3(5.80, 0.0, 2.20), -90.0, "风铃奇珍馆匠师", "item_shop", "windbell_craft_shop", "craft_talk", [
		"柜台上的风铃护符和旅途补给都是晨风镇工坊现制的，带上它们冒险准没错！",
	])
	host._add_bld_shop(bld, 0, "item_alchemy", "星露旅人杂货药水铺", "星露道具与炼金杂货馆", "item_shop", "item", "atelier_shopkeeper", Vector3(-2.20, 0.0, 1.40), -90.0, "[E] 星露药水杂货铺 · 回复药水与旅人补给")
	host._add_bld_shop(bld, 0, "windbell_craft_shop", "风铃奇珍工坊", "风铃奇珍馆 · 护符与手工艺品", "item_shop", "item", "bell_artisan", Vector3(2.80, 0.0, 2.20), 90.0, "[E] 风铃奇珍馆 · 护符与旅途杂货")

	# -----------------------------------------------------------------------
	# Floor 2F: 炼金蒸馏室与阳光草药温房 (y = +4.4m)
	# -----------------------------------------------------------------------
	host._add_balustrade_run(bld, 1, "Atelier2FRail_N", Vector3(-0.85, 0.0, -6.30), Vector3(7.50, 0.0, -6.30), 1.00)
	host._add_balustrade_run(bld, 1, "Atelier2FRail_S", Vector3(-0.85, 0.0, -3.30), Vector3(7.50, 0.0, -3.30), 1.00)
	host._add_balustrade_run(bld, 1, "Atelier2FRail_E", Vector3( 7.50, 0.0, -6.30), Vector3(7.50, 0.0, -3.30), 1.00)

	BuildingKit.add_floor_rug(bld, host._mats, 1, "Atelier2FLabRug", Vector3(-5.60, 4.40, -1.60), Vector2(5.20, 6.00), 0.0, Color(0.22, 0.48, 0.56))
	BuildingKit.add_floor_rug(bld, host._mats, 1, "Atelier2FGreenRug", Vector3(5.40, 4.40, 2.20), Vector2(4.20, 6.80), 0.0, Color(0.36, 0.62, 0.34))

	BuildingKit.add_counter(bld, host._mats, 1, "Atelier2FDistillBench", Vector3(-5.80, 4.40, -3.60), 3.80, 0.96, 0.96, 0.0, "wood_oak_furniture")
	host._bld_record_audit(bld, 1, "alchemy_2f_distill_bench", "furniture", Vector3(-5.80, 0.0, -3.60), Vector3(3.94, 0.96, 1.10))

	var brass_col: Color = Color(1.22, 0.98, 0.44)
	var copper_col: Color = Color(1.06, 0.64, 0.40)
	var tow_x: float = -7.00
	var tow_z: float = -3.60
	BuildingKit.add_floor_prop_box(bld, host._mats, 1, "Alembic2F_Base", Vector3(tow_x, 4.40 + 1.20, tow_z), Vector3(0.60, 0.48, 0.60), "wood_oak_furniture", 1.0, copper_col, 0.0, false)
	BuildingKit.add_floor_prop_box(bld, host._mats, 1, "Alembic2F_Col", Vector3(tow_x, 4.40 + 1.92, tow_z), Vector3(0.28, 0.96, 0.28), "wood_oak_furniture", 0.8, brass_col, 0.0, false)
	BuildingKit.add_floor_prop_box(bld, host._mats, 1, "Alembic2F_Bulb", Vector3(tow_x, 4.40 + 2.54, tow_z), Vector3(0.46, 0.36, 0.46), "plaster_sage_trim", 0.8, Color(0.42, 1.05, 0.78), 45.0, false, LAYER_SOLID, 0.65)
	BuildingKit.add_floor_prop_box(bld, host._mats, 1, "Alembic2F_Condenser", Vector3(tow_x + 0.50, 4.40 + 2.20, tow_z), Vector3(0.72, 0.14, 0.14), "wood_oak_furniture", 0.7, brass_col, 0.0, false)
	BuildingKit.add_floor_prop_box(bld, host._mats, 1, "Alembic2F_PipeDrop", Vector3(tow_x + 0.80, 4.40 + 1.60, tow_z), Vector3(0.12, 1.06, 0.12), "wood_oak_furniture", 0.6, copper_col, 0.0, false)
	BuildingKit.add_cyl_furniture_col(bld, "Alembic2F_TowerCol", Vector3(tow_x, 4.40 + 1.85, tow_z), 0.48, 1.82, LAYER_SOLID)
	host._add_col_box(bld, "Alembic2F_CondCol", Vector3(tow_x + 0.46, 4.40 + 1.68, tow_z), Vector3(1.06, 1.40, 0.44), 0.0, LAYER_SOLID)

	var fg_2f: Node3D = BuildingKit._get_floor_parent(bld, 1)
	var crystal_specs: Array = [
		["CrystalFlask2F_Emerald", Vector3(-5.60, 4.40 + 1.24, -3.55), Color(0.36, 1.08, 0.74), "plaster_sage_trim", 0.0],
		["CrystalFlask2F_Gold",    Vector3(-4.90, 4.40 + 1.28, -3.65), Color(1.18, 0.92, 0.34), "plaster_warm_ochre", 1.6],
		["CrystalFlask2F_Teal",    Vector3(-4.20, 4.40 + 1.24, -3.52), Color(0.42, 0.95, 1.12), "rug_teal_cream", 3.1],
	]
	for cs_v: Variant in crystal_specs:
		var csa: Array = cs_v as Array
		var cname: String = str(csa[0])
		var cpos: Vector3 = csa[1] as Vector3
		var ccol: Color = csa[2] as Color
		var ctex: String = str(csa[3])
		var cph: float = float(csa[4])
		var cmi: MeshInstance3D = MeshInstance3D.new()
		cmi.name = cname
		cmi.mesh = host._mats._build_uv_box_mesh(Vector3(0.20, 0.30, 0.20), 0.6, 0.6, host._mats.get_world_mat(ctex, Vector2.ONE, ccol, false, false, 1.40, ccol))
		cmi.position = cpos
		cmi.rotation_degrees.y = cph * 30.0
		cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fg_2f.add_child(cmi)
		host._mats.mark_no_batch(cmi)
		host._floating_crystals.append({"node": cmi, "base_y": cpos.y, "phase": cph})

	host._add_bld_light(bld, 1, "Atelier2FEmeraldGlow", Vector3(-5.80, 1.85, -3.20), Color("#4BF0B4"), 1.80, 10.5, 0.10, 3.2)

	host._add_wall_hanging_herbs(bld, 1, "north", "Atelier2FHerbs_NL", Vector3(-2.90, 1.95, -7.52), 1.30, 0.80, 0.0)
	host._add_wall_hanging_herbs(bld, 1, "north", "Atelier2FHerbs_NR", Vector3( 2.90, 1.95, -7.52), 1.30, 0.80, 0.0)
	host._add_wall_hanging_herbs(bld, 1, "west",  "Atelier2FHerbs_W",  Vector3(-9.52, 1.95,  0.00), 1.40, 0.80, 90.0)

	BuildingKit.add_floor_prop_box(bld, host._mats, 1, "AlchemyLectern_Base", Vector3(-3.80, 4.40 + 0.56, 1.40), Vector3(0.74, 1.12, 0.64), "timber_beam_dark", 1.5, Color.WHITE, 0.0, true, LAYER_SOLID)
	BuildingKit.add_floor_prop_box(bld, host._mats, 1, "AlchemyLectern_Tome", Vector3(-3.80, 4.40 + 1.15, 1.40), Vector3(0.62, 0.06, 0.44), "bounty_board_parchment", 0.8, Color(1.06, 0.98, 0.86), 0.0, true, LAYER_SOLID)
	host._bld_record_audit(bld, 1, "alchemy_2f_lectern", "furniture", Vector3(-3.80, 0.0, 1.40), Vector3(0.74, 1.18, 0.64))

	# Pull GreenhousePlanter X to 5.90 so East 2F balcony door (x=9.68, z=1.60) keeps >2.3m aisle!
	for gp_idx: int in range(2):
		var gz: float = 0.20 if gp_idx == 0 else 4.40
		var gx: float = 5.90
		var gname: String = "GreenhousePlanter_%d" % gp_idx
		BuildingKit.add_floor_prop_box(bld, host._mats, 1, gname + "_Box", Vector3(gx, 4.40 + 0.44, gz), Vector3(2.80, 0.88, 1.36), "wood_oak_furniture", 2.0, Color.WHITE, 0.0, true, LAYER_SOLID)
		BuildingKit.add_floor_prop_box(bld, host._mats, 1, gname + "_Soil", Vector3(gx, 4.40 + 0.91, gz), Vector3(2.56, 0.06, 1.12), "dirt_path_moss", 1.4, Color(0.56, 0.44, 0.34), 0.0, true, LAYER_SOLID)
		for sx: float in [-1.32, 1.32]:
			for sz: float in [-0.62, 0.62]:
				BuildingKit.add_floor_prop_box(bld, host._mats, 1, "%s_FramePost_%d_%d" % [gname, int(sx * 10.0), int(sz * 10.0)], Vector3(gx + sx, 4.40 + 1.56, gz + sz), Vector3(0.08, 1.36, 0.08), "timber_beam_dark", 1.2, Color.WHITE, 0.0, true, LAYER_SOLID)
		BuildingKit.add_floor_prop_box(bld, host._mats, 1, gname + "_GlassRoof", Vector3(gx, 4.40 + 2.26, gz), Vector3(2.74, 0.06, 1.32), "window_warm_leaded", 1.6, Color(0.92, 1.02, 1.06), 0.0, true, LAYER_SOLID)
		for hx: float in [-0.85, 0.0, 0.85]:
			Prop3DLib.add_3d_potted_plant(fg_2f, host._mats, "%s_Herb_%d" % [gname, int(hx * 10.0)], Vector3(gx + hx, 4.40 + 0.94, gz), 0.72, float(gp_idx) * 24.0 + hx * 35.0)
			BuildingKit.add_cyl_furniture_col(bld, "%s_HerbCol_%d" % [gname, int(hx * 10.0)], Vector3(gx + hx, 4.40 + 1.30, gz), 0.28, 0.72, LAYER_SOLID)
		host._bld_record_audit(bld, 1, gname.to_lower(), "furniture", Vector3(gx, 0.0, gz), Vector3(2.80, 2.28, 1.36))

	host._add_potted_plant(bld, 1, "Atelier2FPlant_SW", Vector3(-8.40, 0.0, 6.20), 0.88, 22.0)
	host._add_potted_plant(bld, 1, "Atelier2FPlant_SE", Vector3( 8.40, 0.0, 6.60), 0.88, -22.0)

	BuildingKit.add_floor_wall_sconce(bld, host._mats, 1, "south", "Atelier2FSconce_SL", Vector3(-3.00, 4.40 + 2.35, 7.60), 180.0)
	BuildingKit.add_floor_wall_sconce(bld, host._mats, 1, "south", "Atelier2FSconce_SR", Vector3( 3.00, 4.40 + 2.35, 7.60), 180.0)

	host._add_bld_npc(bld, 1, "alchemy_master", "merchant", "首席炼金师 赛琳", Vector3(-5.60, 0.0, -1.50), 0.0, "炼金术大师", "alchemy_synth", "atelier_shop", "alchemy_talk", [
		"这座黄铜与紫铜打造的蒸馏高塔能同时提纯星辉以太与翡翠愈疗圣露！",
		"推开东侧门沿着阶梯登上屋顶药园，满园月光草正沐浴在晴空微风里呢。",
	])
	host._add_bld_shop(bld, 1, "atelier_shop", "星辉炼金蒸馏台", "星辉炼金蒸馏实验室", "alchemy_synth", "alchemy_synth", "alchemy_master", Vector3(-4.80, 0.0, -0.40), 180.0, "[E] 星辉炼金蒸馏台 · 调和高阶回复圣露")
	host._add_bld_interact(bld, 1, "alchemy_2f_alembic", "tavern", "炼金典籍讲台与温室", "[E] 查阅星露炼金药典", Vector3(-3.00, 0.0, 1.40), "泛黄手抄本详细记录着翡翠以太与月光草的蒸馏火候，玻璃温室里的草药散发着清雅香气。")

	# -----------------------------------------------------------------------
	# Walkable Rooftop Herb Garden (y_local = +8.8m / world +18.0m)
	# Keep walk path (0,1)->(2.2,-1.5) & Chest_02 at (-4.5,-3.5) unobstructed!
	# -----------------------------------------------------------------------
	var ry: float = 8.80
	var turf_y: float = ry + 0.035
	host._add_rooftop_flagstone_tile(bld, "AtelierBridgeApproachTile", Vector3(0.0, ry, 6.80), Vector2(2.60, 0.72), "plaza_flagstone", Color(1.03, 0.99, 0.92), 0.030)
	host._add_rooftop_flagstone_tile(bld, "AtelierEastLandingTile", Vector3(8.95, ry, -6.60), Vector2(1.10, 1.80), "plaza_flagstone", Color(1.03, 0.99, 0.92), 0.030)
	host._add_rooftop_patio_checkerboard(bld, "AtelierHerbPatio", Vector2(-2.50, 0.60), 3, 3, 0.90, 0.06, turf_y)
	host._add_rooftop_stepping_path(bld, "AtelierSouthPath", [
		Vector2(0.0, 5.45), Vector2(0.0, 4.05), Vector2(0.0, 2.65),
		Vector2(0.0, 1.25), Vector2(1.10, -0.15), Vector2(2.20, -1.55),
		Vector2(4.00, -1.55), Vector2(5.80, -1.55), Vector2(7.30, -3.20), Vector2(7.30, -5.10),
	], Vector2(1.26, 1.12), turf_y)

	host._add_rooftop_octagonal_herb_bed(bld, "AtelierCentralHerbBed", Vector3(-2.50, turf_y + 0.030, 0.60))
	host._add_rooftop_bench(bld, "AtelierConservatoryBench", Vector3(-2.50, turf_y, 2.95), 180.0)
	host._add_rooftop_lantern_post(bld, "AtelierBotanicalLamp_W", Vector3(-4.45, turf_y, 0.60))
	host._add_rooftop_lantern_post(bld, "AtelierBotanicalLamp_E", Vector3(-0.75, turf_y, -1.65))

	BuildingKit.add_rooftop_pergola(bld, host._mats, "AtelierRoofPergola", Vector3(4.20, turf_y, -3.60), Vector2(4.20, 3.00), 2.75, 0.0)
	host._add_rooftop_bench(bld, "AtelierRoofBench_Pergola", Vector3(4.20, turf_y, -3.80), 0.0)
	BuildingKit.add_rooftop_planter(bld, host._mats, "AtelierHerbBed_SW", Vector3(-5.40, turf_y, 5.10), Vector2(2.40, 0.90), 0.0, Color(0.46, 0.88, 0.66))
	BuildingKit.add_rooftop_planter(bld, host._mats, "AtelierHerbBed_SE", Vector3( 5.40, turf_y, 5.10), Vector2(2.40, 0.90), 0.0, Color(0.92, 0.68, 0.42))
	BuildingKit.add_rooftop_planter(bld, host._mats, "AtelierHerbBed_WN", Vector3(-8.95, ry,    -1.00), Vector2(0.90, 2.40), 0.0, Color(0.76, 0.56, 0.94))
	BuildingKit.add_rooftop_planter(bld, host._mats, "AtelierHerbBed_NC", Vector3(-0.20, turf_y, -5.00), Vector2(2.20, 0.86), 0.0, Color(0.56, 0.92, 0.72))
	host._add_rooftop_alembic_display(bld, "AtelierRoofAlembicDisplay", Vector3(-6.20, turf_y, 2.40))
	host._add_rooftop_lantern_post(bld, "AtelierRoofLamp_SW", Vector3(-2.60, ry, 7.10))
	host._add_rooftop_lantern_post(bld, "AtelierRoofLamp_SE", Vector3( 2.60, ry, 7.10))
	host._add_rooftop_lantern_post(bld, "AtelierRoofLamp_NW", Vector3(-8.40, ry, -6.40))
	host._add_rooftop_windbell_arch(bld, "AtelierSkyBridgeArch", Vector3(0.0, ry, 7.35), 3.60, 3.15, 0.0, "teal_festival")
	host._add_bld_interact(bld, 2, "alchemy_rooftop_herbs", "tavern", "星露空中药园炼金台", "[E] 察看星露空中药园蒸馏器", Vector3(-5.20, 0.035, 2.40), "澄净阳光穿透玻璃蒸馏瓶，与四周培育的月光草及圣露花一起散发出沁人心脾的草药清香。")
	host.add_rooftop_grass_tufts(bld, host._mats, turf_y, 330401, 52, [Rect2(-5.40, -4.40, 1.80, 1.80)], host._npc_anchors, host._interact_anchors)


# ---------------------------------------------------------------------------
# 4. mia_bakery — 米娅蜂蜜面包坊与茶室 (1F / 2F / Walkable Rooftop Tea Garden)
# ---------------------------------------------------------------------------
static func build_mia_bakery(host: Node, cmap: Dictionary) -> void:
	var windows: Array[Dictionary] = [
		{"wall": "south", "offset": -5.2, "y": 2.00, "w": 2.05, "h": 1.60},
		{"wall": "south", "offset":  5.2, "y": 2.00, "w": 2.05, "h": 1.60},
		{"wall": "north", "offset":  0.6, "y": 2.00, "w": 1.75, "h": 1.55},
		{"wall": "west",  "offset":  2.6, "y": 2.00, "w": 1.85, "h": 1.55},
		{"wall": "east",  "offset":  2.6, "y": 2.00, "w": 1.85, "h": 1.55},
		{"wall": "north", "offset": -5.0, "y": 6.00, "w": 1.95, "h": 1.65},
		{"wall": "north", "offset":  0.0, "y": 6.00, "w": 1.95, "h": 1.65},
		{"wall": "north", "offset":  5.0, "y": 6.00, "w": 1.95, "h": 1.65},
		{"wall": "south", "offset": -5.0, "y": 6.00, "w": 1.95, "h": 1.65},
		{"wall": "south", "offset":  0.0, "y": 6.00, "w": 1.95, "h": 1.65},
		{"wall": "south", "offset":  5.0, "y": 6.00, "w": 1.95, "h": 1.65},
		# 2F West & East kept clear of West door (+1.40) and East parkour door (-4.60)
		{"wall": "west",  "offset": -4.4, "y": 6.00, "w": 1.85, "h": 1.65},
		{"wall": "west",  "offset":  4.6, "y": 6.00, "w": 1.85, "h": 1.65},
		{"wall": "east",  "offset":  3.2, "y": 6.00, "w": 1.95, "h": 1.65},
	]
	var bld: Dictionary = host._build_bld(cmap, "mia_bakery", {
		"id": "mia_bakery",
		"name_zh": "米娅蜂蜜面包坊与茶室",
		"center": Vector3(12.0, 9.0, 77.0),
		"face_target_xz": Vector2(10.0, 52.0),
		"size": Vector3(18.0, 8.4, 15.0),
		"plinth_y": 0.20,
		"floors": [
			{"idx": 0, "code": "1F", "label_zh": "1F 蜂蜜烘焙烤炉坊", "y_local": 0.0, "ceil_h": 4.2},
			{"idx": 1, "code": "2F", "label_zh": "2F 阳光观景下午茶室", "y_local": 4.2, "ceil_h": 4.2},
		],
		"has_basement_cutout": false,
		"has_rooftop_garden": true,
		"rooftop_label_zh": "蜂蜜花茶屋顶茶园",
		"auto_rooftop_deck": true,
		"rooftop_openings": [
			{"side": "south", "center": 0.25, "width": 3.80},
			{"side": "west",  "center": -6.35, "width": 2.30},
		],
		"wall_tex": "plaster_timber_cream",
		"lower_wall_tex": "hearth_brick_stone",
		"facade_style": "bakery",
		"ext_stair_side": "west",
		"plinth_tex": "stone_foundation",
		"roof_tex": "roof_slate_blue",
		"floor_tex": "wood_planks_oak",
		"floor_2f_tex": "wood_planks_oak",
		"roof_rafter_tex": "timber_beam_dark",
		"door_style": "cottage",
		"door_width": 2.6,
		"door_height": 2.8,
		"door_x": 0.0,
		"door_2f": [
			{"side": "west", "offset":  1.40, "width": 2.00, "height": 2.50, "y": 4.2, "style": "cottage", "swing_sign": 1.0},
			{"side": "east", "offset": -4.60, "width": 2.00, "height": 2.50, "y": 4.2, "style": "cottage", "swing_sign": 1.0},
		],
		"sign_kind": "bakery",
		"has_chimney": true,
		"chimney_local_xz": Vector2(-4.8, -5.2),
		"has_dormers": false,
		"windows": windows,
		"stair_openings": [
			{"floor_idx": 1, "rect_xz": Rect2(-1.65, -5.95, 7.90, 2.70)},
		],
	})

	BuildingKit.add_interior_staircase(bld, host._mats, "BakeryOakStair", 0, 1, Vector3(6.00, 0.0, -4.60), Vector3(-1.40, 4.20, -4.60), 2.20, 14, "wood_oak_furniture", "timber_beam_dark")
	BuildingKit.add_ceiling_chandelier(bld, host._mats, "BakeryChandelierW", Vector3(-4.20, 8.20, 0.80), 1.50, 1.15, 2.2, 14.0)
	BuildingKit.add_ceiling_chandelier(bld, host._mats, "BakeryChandelierE", Vector3( 4.20, 8.20, 0.80), 1.50, 1.15, 2.2, 14.0)

	# Exterior 2-Flight West Staircase (Ground -> West 2F Balcony -> Rooftop Tea Garden) + East Parkour Link
	BuildingKit.add_2f_balcony_and_door(bld, host._mats, "west", 4.2, 1.40, 3.20, 2.40, "cottage", [
		{"edge": "left",  "s0": -1.2, "s1": 1.2},
		{"edge": "right", "s0": -1.2, "s1": 1.2},
	])
	host._notch_rooftop_bridge_mouth(bld, Rect2(-2.05, 7.05, 4.45, 0.75))
	BuildingKit.add_exterior_staircase(bld, host._mats, "BakeryExtStair_1F2F", Vector3(-10.50, -0.20, 8.40), Vector3(-10.50, 4.17, 3.06), 1.85, 14, "stone_foundation", "timber_beam_dark", 0)
	BuildingKit.seal_wall_stair_crevice(bld, host._mats, "BakeryWestCreviceSeal_Lo", Vector3(-9.20, 0.25, 3.77), Vector3(0.34, 1.30, 1.26), "hearth_brick_stone", 0)
	BuildingKit.seal_wall_stair_crevice(bld, host._mats, "BakeryWestCreviceSeal_Hi", Vector3(-9.20, 0.50, 5.72), Vector3(0.34, 1.80, 2.56), "hearth_brick_stone", 0)
	BuildingKit.add_exterior_staircase(bld, host._mats, "BakeryExtStair_2FRoof", Vector3(-10.55, 4.20, -0.20), Vector3(-10.55, 8.37, -5.14), 1.85, 14, "wood_oak_furniture", "timber_beam_dark", 1)
	var bk_roof_deck: Node3D = host._add_exterior_rect_deck(
		bld, "BakeryRooftopLanding",
		Rect2(-11.78, -7.50, 2.52, 2.30), 8.40, 0.18,
		"harbor_wood_pier", 2.2, Color(0.98, 0.94, 0.88), ["north", "west"], 2
	)
	if bk_roof_deck != null:
		host._add_exterior_knee_brace(bk_roof_deck, bld, "BakeryRoofLandingBrace_N", Vector3(-9.04, 6.75, -7.15), Vector3(-10.85, 8.22, -7.15), 0.20)
		host._add_exterior_knee_brace(bk_roof_deck, bld, "BakeryRoofLandingBrace_S", Vector3(-9.04, 6.75, -5.55), Vector3(-10.85, 8.22, -5.55), 0.20)

	var bk_east_thresh: Node3D = host._add_exterior_rect_deck(
		bld, "BakeryEastParkourThreshold",
		Rect2(9.03, -5.80, 0.44, 2.40), 4.17, 0.16,
		"harbor_wood_pier", 1.8, Color(0.98, 0.94, 0.88), [], 1
	)
	if bk_east_thresh != null:
		host._add_exterior_knee_brace(bk_east_thresh, bld, "BakeryEastThreshBrace_N", Vector3(9.04, 3.45, -5.50), Vector3(9.42, 4.01, -5.50), 0.16)
		host._add_exterior_knee_brace(bk_east_thresh, bld, "BakeryEastThreshBrace_S", Vector3(9.04, 3.45, -3.70), Vector3(9.42, 4.01, -3.70), 0.16)
	BuildingKit.apply_building_facade_craft(bld, host._mats, str(bld.get("facade_style", "bakery")))

	# -----------------------------------------------------------------------
	# Floor 1F: 蜂蜜烘焙烤炉坊 (y = 0.0m)
	# -----------------------------------------------------------------------
	var fg_1f: Node3D = BuildingKit._get_floor_parent(bld, 0)
	BuildingKit.add_floor_rug(bld, host._mats, 0, "Bakery1FRug", Vector3(-5.15, 0.0, 1.90), Vector2(2.60, 3.20), 0.0, Color(0.86, 0.62, 0.28))

	var ov_omni: OmniLight3D = BuildingKit.add_hearth_fireplace(bld, host._mats, 0, "BakeryBrickOven", Vector3(-4.80, 0.0, -5.40), 0.0, 0.96, 3.88)
	if ov_omni != null:
		ov_omni.omni_range = 11.5
	var ov_flame: Node3D = fg_1f.get_node_or_null("BakeryBrickOven/HearthFire3D/FlamePlumes3D") as Node3D
	if ov_flame != null:
		host._flame_plumes.append({"node": ov_flame, "phase": 1.3})
	BuildingKit.add_floor_prop_box(bld, host._mats, 0, "BakeryOvenDomeCrown", Vector3(-4.80, 2.54, -5.02), Vector3(1.96, 0.50, 0.92), "hearth_brick_stone", 2.2, Color.WHITE, 0.0, true, LAYER_SOLID)
	host._bld_record_audit(bld, 0, "bakery_1f_brick_oven", "furniture", Vector3(-4.80, 0.0, -5.40), Vector3(2.12, 2.50, 1.50))

	BuildingKit.add_oak_table_set(bld, host._mats, 0, "BakeryKneadingBench", Vector3(-6.00, 0.0, -1.80), Vector2(2.40, 1.00), 0.0, false, false)
	BuildingKit.add_floor_prop_box(bld, host._mats, 0, "BakeryDoughLoafA", Vector3(-6.45, 0.86, -1.80), Vector3(0.36, 0.12, 0.28), "plaster_warm_ochre", 0.8, Color(1.08, 0.92, 0.62), 10.0, false)
	BuildingKit.add_floor_prop_box(bld, host._mats, 0, "BakeryDoughLoafB", Vector3(-5.55, 0.86, -1.80), Vector3(0.34, 0.12, 0.26), "plaster_warm_ochre", 0.8, Color(1.10, 0.88, 0.56), -14.0, false)
	host._bld_record_audit(bld, 0, "bakery_1f_kneading_bench", "furniture", Vector3(-6.00, 0.0, -1.80), Vector3(2.40, 0.80, 1.00))

	BuildingKit.add_floor_prop_box(bld, host._mats, 0, "BakeryFlourSackA", Vector3(-7.40, 0.34, -5.10), Vector3(0.62, 0.68, 0.58), "sail_cloth_cream", 1.5, Color(0.98, 0.94, 0.84), 12.0, true, LAYER_SOLID)
	BuildingKit.add_floor_prop_box(bld, host._mats, 0, "BakeryFlourSackB", Vector3(-6.68, 0.30, -5.20), Vector3(0.56, 0.60, 0.54), "sail_cloth_cream", 1.5, Color(0.95, 0.90, 0.78), -18.0, true, LAYER_SOLID)
	Prop3DLib.add_3d_wheat_sheaf(fg_1f, host._mats, "BakeryWheatSheaf_W", Vector3(-7.50, 0.0, -3.70), 0.94, 15.0)
	BuildingKit.add_cyl_furniture_col(bld, "BakeryWheatSheaf_W_Col", Vector3(-7.50, 0.56, -3.70), 0.38, 1.12, LAYER_SOLID)

	BuildingKit.add_counter(bld, host._mats, 0, "BakeryPastryCounter", Vector3(-3.20, 0.0, 2.00), 3.40, 0.88, 1.02, 90.0, "wood_oak_furniture")
	BuildingKit.add_floor_prop_box(bld, host._mats, 0, "BakeryCounterPost", Vector3(-3.20, 0.55, 4.18), Vector3(0.92, 1.10, 0.92), "timber_beam_dark", 1.8, Color.WHITE, 0.0, true, LAYER_SOLID)
	BuildingKit.add_counter(bld, host._mats, 0, "BakeryPastryReturn", Vector3(-4.78, 0.0, 4.18), 1.76, 0.86, 1.02, 0.0, "wood_oak_furniture")
	Prop3DLib.add_3d_food_feast(fg_1f, host._mats, "BakeryLoavesFeastA", Vector3(-3.20, 1.02, 1.15), 0.86, 90.0)
	Prop3DLib.add_3d_food_feast(fg_1f, host._mats, "BakeryLoavesFeastB", Vector3(-3.20, 1.02, 2.85), 0.86, 90.0)
	BuildingKit.add_floor_prop_box(bld, host._mats, 0, "BakeryHoneyCakeTray", Vector3(-4.70, 1.08, 4.18), Vector3(0.42, 0.12, 0.38), "plaster_warm_ochre", 1.0, Color(1.14, 0.84, 0.36), 8.0, true, LAYER_SOLID)
	Prop3DLib.add_3d_lantern(fg_1f, host._mats, "BakeryCounterLamp", Vector3(-3.20, 1.02, 2.00), 0.30, 0.38, 1.50, false)
	host._bld_record_audit(bld, 0, "bakery_1f_pastry_counter", "furniture", Vector3(-3.20, 0.0, 2.00), Vector3(1.02, 1.02, 3.54))

	BuildingKit.add_bookshelf(bld, host._mats, 0, "Bakery1FSideRackE", Vector3(7.90, 0.0, 0.20), 2.10, 2.30, -90.0)
	BuildingKit.add_crate_stack(bld, host._mats, 0, "Bakery1FFruitCratesSE", Vector3(7.20, 0.0, 5.40), -18.0, "market_fruit_crates", Color.WHITE)
	host._add_potted_plant(bld, 0, "Bakery1FPlant_SE", Vector3(7.80, 0.0, 6.40), 0.82, -22.0)

	host._add_wall_hanging_herbs(bld, 0, "north", "Bakery1FHerbs_N", Vector3(-1.40, 2.55, -7.02), 1.25, 0.78, 0.0)
	BuildingKit.add_floor_wall_sconce(bld, host._mats, 0, "south", "Bakery1FSconce_SL", Vector3(-2.60, 2.50, 7.10), 180.0)
	BuildingKit.add_floor_wall_sconce(bld, host._mats, 0, "south", "Bakery1FSconce_SR", Vector3( 2.60, 2.50, 7.10), 180.0)

	# Mia NPC with ALL 4 LOCKED ORIGINAL CHINESE LINES [1,0,2,3] verbatim + mia_bakery shop
	host._add_bld_npc(bld, 0, "mia", "mia", "面包坊主 米娅", Vector3(-4.60, 0.0, 2.00), 90.0, "晨风面包坊店主", "bakery_shop", "mia_bakery", "mia_locked", host.LOCKED_MIA_LINES)
	host._add_bld_shop(bld, 0, "mia_bakery", "米娅蜂蜜面包坊", "米娅蜂蜜面包坊与茶室", "item_shop", "bakery", "mia", Vector3(-1.80, 0.0, 2.00), -90.0, "[E] 米娅蜂蜜面包坊 · 蜂蜜面包与补给")

	# -----------------------------------------------------------------------
	# Floor 2F: 阳光观景下午茶室 (y = +4.2m)
	# -----------------------------------------------------------------------
	host._add_balustrade_run(bld, 1, "Bakery2FRail_N", Vector3(-1.65, 0.0, -6.00), Vector3(6.30, 0.0, -6.00), 1.00)
	host._add_balustrade_run(bld, 1, "Bakery2FRail_S", Vector3(-1.65, 0.0, -3.20), Vector3(6.30, 0.0, -3.20), 1.00)
	host._add_balustrade_run(bld, 1, "Bakery2FRail_E", Vector3( 6.30, 0.0, -6.00), Vector3(6.30, 0.0, -3.20), 1.00)

	BuildingKit.add_floor_rug(bld, host._mats, 1, "TeaSalon2FRugW", Vector3(-5.00, 4.20, 2.00), Vector2(4.60, 6.80), 0.0, Color(0.88, 0.66, 0.34))
	BuildingKit.add_floor_rug(bld, host._mats, 1, "TeaSalon2FRugE", Vector3( 4.40, 4.20, 2.00), Vector2(4.60, 6.80), 0.0, Color(0.88, 0.66, 0.34))

	host._add_tea_cafe_table(bld, 1, "TeaTable2F_NW", Vector3(-5.40, 0.0, 0.10), 0)
	host._add_tea_cafe_table(bld, 1, "TeaTable2F_SW", Vector3(-5.40, 0.0, 4.10), 1)
	host._add_tea_cafe_table(bld, 1, "TeaTable2F_NE", Vector3( 4.40, 0.0, 0.10), 2)
	host._add_tea_cafe_table(bld, 1, "TeaTable2F_SE", Vector3( 4.40, 0.0, 4.10), 3)

	# Sideboard positioned on West pier at z = -2.00 so West 2F door (+1.40) stays wide clear!
	BuildingKit.add_counter(bld, host._mats, 1, "TeaSalonSideboardW", Vector3(-8.05, 4.20, -2.00), 2.10, 0.72, 0.94, 90.0, "wood_oak_furniture")
	Prop3DLib.add_3d_food_feast(BuildingKit._get_floor_parent(bld, 1), host._mats, "TeaSalonSideboardFeast", Vector3(-8.05, 4.20 + 0.94, -2.00), 0.80, 90.0)
	host._add_col_box(bld, "TeaSalonSideboardFeast_Col", Vector3(-8.05, 4.20 + 0.98, -2.00), Vector3(0.86, 0.16, 2.24), 0.0, LAYER_SOLID)
	host._bld_record_audit(bld, 1, "bakery_2f_sideboard", "furniture", Vector3(-8.05, 0.0, -2.00), Vector3(0.86, 0.94, 2.24))

	host._add_potted_plant(bld, 1, "TeaSalonPlant_NW", Vector3(-7.90, 0.0, -5.80), 0.86, 18.0)
	host._add_potted_plant(bld, 1, "TeaSalonPlant_SW", Vector3(-7.90, 0.0,  6.20), 0.86, 35.0)
	host._add_potted_plant(bld, 1, "TeaSalonPlant_SE", Vector3( 7.90, 0.0,  6.20), 0.86, -35.0)
	host._add_potted_plant(bld, 1, "TeaSalonPlant_NE", Vector3( 7.90, 0.0, -1.20), 0.84, -18.0)

	for fb_spec: Array in [
		["TeaWindowFlower_SL", Vector3(-5.00, 4.20 + 0.24, 6.85), 0.0],
		["TeaWindowFlower_SR", Vector3( 5.00, 4.20 + 0.24, 6.85), 0.0],
		["TeaWindowFlower_E",  Vector3( 8.32, 4.20 + 0.24, 3.20), -90.0],
	]:
		var fbn: String = str(fb_spec[0])
		var fbp: Vector3 = fb_spec[1] as Vector3
		var fby: float = float(fb_spec[2])
		BuildingKit.add_floor_prop_box(bld, host._mats, 1, fbn + "_Box", fbp, Vector3(1.50, 0.48, 0.46), "wood_oak_furniture", 1.2, Color.WHITE, fby, false)
		BuildingKit.add_floor_prop_box(bld, host._mats, 1, fbn + "_BloomA", fbp + Vector3(0.0, 0.30, 0.0), Vector3(1.30, 0.14, 0.30), "grass_terrace_wheat", 0.8, Color(0.56, 0.86, 0.42), fby, false)
		BuildingKit.add_floor_prop_box(bld, host._mats, 1, fbn + "_BloomB", fbp + Vector3(0.0, 0.40, 0.0), Vector3(0.95, 0.10, 0.22), "awning_red_cream", 0.6, Color(1.12, 0.78, 0.44), fby, false)
		host._add_col_box(bld, fbn + "_FullCol", fbp + Vector3(0.0, 0.12, 0.0), Vector3(1.54, 0.76, 0.50), fby, LAYER_SOLID)

	BuildingKit.add_floor_wall_sconce(bld, host._mats, 1, "south", "Bakery2FSconce_SL", Vector3(-2.50, 4.20 + 2.30, 7.10), 180.0)
	BuildingKit.add_floor_wall_sconce(bld, host._mats, 1, "south", "Bakery2FSconce_SR", Vector3( 2.50, 4.20 + 2.30, 7.10), 180.0)

	host._add_bld_npc(bld, 1, "bakery_tea_patron_1", "villager_f", "茶室常客 索菲", Vector3(-3.80, 0.0, 4.10), 90.0, "下午茶客", "", "", "", [
		"二楼观景茶室的蕾丝茶桌沐浴在午后阳光里，配上三层点心架上的蜂蜜酥塔真是绝妙！",
		"走出西侧阳台再往屋顶茶园去，还能穿过花棚天桥直抵星光喷泉广场呢！",
	])
	host._add_bld_npc(bld, 1, "bakery_tea_patron_2", "patron_b", "老学士 温斯顿", Vector3(2.80, 0.0, 4.10), -90.0, "茶客", "", "", "", [
		"我每天下午都会来二楼点一壶晨风红茶配蜂蜜松饼，安静得连翻书声都听得清清楚楚。",
	])

	# -----------------------------------------------------------------------
	# Walkable Rooftop Tea Garden (y_local = +8.4m / world +17.6m)
	# Keep walk path (0,1)->(2.2,-1.5) & Chest_01 at (4.5,-3.5) unobstructed!
	# -----------------------------------------------------------------------
	var ry: float = 8.40
	var turf_y: float = ry + 0.035
	host._add_rooftop_flagstone_tile(bld, "BakeryBridgeApproachTile", Vector3(0.25, ry, 6.45), Vector2(2.40, 0.90), "plaza_flagstone", Color(1.04, 0.99, 0.92), 0.030)
	host._add_rooftop_flagstone_tile(bld, "BakeryWestLandingTile", Vector3(-8.00, ry, -4.90), Vector2(1.05, 1.20), "plaza_flagstone", Color(1.04, 0.99, 0.92), 0.030)
	host._add_rooftop_patio_checkerboard(bld, "BakeryRoofTeaPatio", Vector2(-1.45, 0.50), 3, 3, 1.05, 0.05, turf_y)
	host._add_rooftop_stepping_path(bld, "BakeryTeaPath", [
		Vector2(0.25, 5.05), Vector2(0.25, 3.85), Vector2(0.25, 2.75),
		Vector2(1.25, 1.35), Vector2(1.55, 0.05), Vector2(1.95, -1.25),
		Vector2(2.35, 1.45), Vector2(3.10, 2.55),
		Vector2(-4.00, 0.50), Vector2(-5.60, 0.50),
	], Vector2(1.00, 1.02), turf_y)

	host._add_rooftop_tea_cart(bld, "BakeryRoofTeaCart", Vector3(-1.55, turf_y + 0.030, 0.45), 12.0)
	host._add_rooftop_flower_trellis(bld, "BakeryRoofFlowerTrellis", Vector3(0.40, turf_y, -2.45), 2.90, 2.60, 0.0, Color(0.98, 0.62, 0.72))

	BuildingKit.add_rooftop_pergola(bld, host._mats, "BakeryRoofPergola", Vector3(-4.20, turf_y, -3.40), Vector2(4.00, 2.80), 2.75, 0.0)
	host._add_rooftop_bench(bld, "BakeryRoofBench_Pergola", Vector3(-4.20, turf_y, -3.60), 0.0)
	BuildingKit.add_rooftop_tea_table(bld, host._mats, "BakeryRoofTea_W", Vector3(-4.80, turf_y, 2.60), 12.0, Color(0.95, 0.66, 0.36))
	host._add_rooftop_parasol(bld, "BakeryRoofParasol_W", Vector3(-4.80, turf_y, 4.20), "awning_red_cream", Color(1.04, 0.98, 0.94))
	BuildingKit.add_rooftop_tea_table(bld, host._mats, "BakeryRoofTea_E", Vector3( 5.00, turf_y, 2.60), -12.0, Color(0.86, 0.52, 0.42))
	host._add_rooftop_parasol(bld, "BakeryRoofParasol_E", Vector3( 5.00, turf_y, 4.20), "awning_teal_gold", Color(1.00, 1.02, 0.98))

	BuildingKit.add_rooftop_planter(bld, host._mats, "BakeryFlowerBed_N", Vector3(0.40, turf_y, -4.80), Vector2(2.40, 0.86), 0.0, Color(0.98, 0.62, 0.68))
	BuildingKit.add_rooftop_planter(bld, host._mats, "BakeryFlowerBed_E", Vector3(8.00, ry,     0.40), Vector2(0.90, 2.40), 0.0, Color(1.00, 0.78, 0.40))
	BuildingKit.add_rooftop_planter(bld, host._mats, "BakeryFlowerBed_W", Vector3(-8.00, ry,    2.20), Vector2(0.90, 2.20), 0.0, Color(0.96, 0.56, 0.64))
	host._add_rooftop_lantern_post(bld, "BakeryRoofLamp_SW", Vector3(-2.30, ry, 6.60))
	host._add_rooftop_lantern_post(bld, "BakeryRoofLamp_SE", Vector3( 2.80, ry, 6.60))
	host._add_rooftop_lantern_post(bld, "BakeryRoofLamp_NE", Vector3( 7.60, ry, -6.00))
	host._add_rooftop_windbell_arch(bld, "BakerySkyBridgeArch", Vector3(0.25, ry, 6.85), 3.60, 3.10, 0.0, "crimson_gold")
	host._add_bld_interact(bld, 2, "bakery_rooftop_tea", "tavern", "蜂蜜屋顶露台茶席", "[E] 品尝露台阳光花茶", Vector3(-3.40, 0.035, 2.60), "花架与双色遮阳伞下飘着刚沏好的洋甘菊蜜茶香，南侧跨街花桥直通圣光喷泉广场。")
	host.add_rooftop_grass_tufts(bld, host._mats, turf_y, 330402, 52, [Rect2(3.60, -4.40, 1.80, 1.80)], host._npc_anchors, host._interact_anchors)
