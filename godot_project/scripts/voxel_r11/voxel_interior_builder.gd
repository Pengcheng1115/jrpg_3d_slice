extends Node3D
class_name VoxelInteriorBuilder

## Round 18 Functional Layered Sliced Interiors Builder (Stage 1A).
##
## Key Architectural & Gameplay Features:
##   - Zero Weird Green Border & Zero Black Void: outer meadow/trees deleted; every floor slab & wall
##     section receives a crisp 0.42m dark-walnut / blue-grey ashlar section trim against a clean warm
##     architectural drafting mist backdrop (#CFC8BC, use_warm_mist_backdrop=true, use_sky_windows=false).
##   - Strict Floor-Isolated Slicing ("floor_layers"): B1 (-3.20m), 1F (0.0m), 2F (+3.60/+3.80m), 3F (+7.20m).
##     Each floor keeps its own shell mesh, colliders, directional cutaway_walls, <= 2 non-shadowing warm
##     lights, furniture, chests, levers, seats, service counters, and indoor_npcs inside its floor_root.
##   - Exact Modular Interior Stairs (_build_exact_modular_interior_stair): integer 0.20m step counts,
##     seamless flush treads, grounded cheek stringers & piers, sloped handrails, and ConvexPolygonShape3D
##     ramp colliders passing through clean upper-floor stairwell cutouts.
##   - 6 Functional RPG Buildings matching main town door IDs:
##       1. weapon_smith_shop   (2F: 1F weapon_shop + 2F armor gallery & chest)
##       2. item_alchemy_shop   (2F: 1F item_shop + 2F alchemy_synth, astrolabe rotators & chest)
##       3. tavern_inn          (3F: B1 cellar & chest + 1F inn_service, seats & bard + 2F 3 guestrooms)
##       4. adventurer_guild_hq (2F: 1F guild_bounties & seats + 2F war council, archives & chest)
##       5. grand_cathedral     (3F: B1 crypt, cathedral_crypt_lever, gate & chest + 1F cathedral_blessing & pews + 2F pipe organ)
##       6. manor_clocktower    (3F: 1F hall + 2F 4 meshing gears & clocktower_gear_lever + 3F belfry & chest + 3-stop lift)

const VoxelTownBuilderScript := preload("res://scripts/voxel_r11/voxel_town_builder.gd")
const MaterialStylizerScript := preload("res://scripts/visual/material_stylizer.gd")
const MANIFEST_PATH := "res://assets/voxel_r11/voxel_manifest.json"
const VOXEL_SIZE_M := 0.04
const SECTION_TRIM_M := 0.42
const WALL_THICKNESS := 0.42
const CURB_HEIGHT_M := 0.55

const WARM_MIST_BG_COLOR := Color("#9C9183")
const SECTION_WALNUT_COL := Color("#5C4030")
const SECTION_WALNUT_TRIM := Color("#765540")
const SECTION_STONE_COL := Color("#4A5462")
const SECTION_STONE_TRIM := Color("#616E7E")

const DEFAULT_INTERIOR_ASSETS := {
	"int_hearth_fireplace_vox": "res://assets/voxel_r11/interiors/int_hearth_fireplace_vox.glb",
	"int_tavern_bar_vox": "res://assets/voxel_r11/interiors/int_tavern_bar_vox.glb",
	"int_bakery_oven_vox": "res://assets/voxel_r11/interiors/int_bakery_oven_vox.glb",
	"int_display_counter_vox": "res://assets/voxel_r11/interiors/int_display_counter_vox.glb",
	"int_alchemy_shelf_vox": "res://assets/voxel_r11/interiors/int_alchemy_shelf_vox.glb",
	"int_wooden_bed_vox": "res://assets/voxel_r11/interiors/int_wooden_bed_vox.glb",
	"int_bookshelf_vox": "res://assets/voxel_r11/interiors/int_bookshelf_vox.glb",
	"int_study_desk_vox": "res://assets/voxel_r11/interiors/int_study_desk_vox.glb",
	"int_forge_hearth_anvil_vox": "res://assets/voxel_r11/interiors/int_forge_hearth_anvil_vox.glb",
	"int_weapon_rack_vox": "res://assets/voxel_r11/interiors/int_weapon_rack_vox.glb",
	"int_quest_board_vox": "res://assets/voxel_r11/interiors/int_quest_board_vox.glb",
	"int_chapel_altar_vox": "res://assets/voxel_r11/interiors/int_chapel_altar_vox.glb",
	"int_chapel_pew_vox": "res://assets/voxel_r11/interiors/int_chapel_pew_vox.glb",
	"int_tactical_table_vox": "res://assets/voxel_r11/interiors/int_tactical_table_vox.glb",
	"int_millstone_gear_vox": "res://assets/voxel_r11/interiors/int_millstone_gear_vox.glb",
	"int_grain_sacks_crates_vox": "res://assets/voxel_r11/interiors/int_grain_sacks_crates_vox.glb",
	"int_chandelier_vox": "res://assets/voxel_r11/interiors/int_chandelier_vox.glb",
	"int_wine_rack_casks_vox": "res://assets/voxel_r11/interiors/int_wine_rack_casks_vox.glb",
	"int_armor_stand_vox": "res://assets/voxel_r11/interiors/int_armor_stand_vox.glb",
	"int_alchemy_cauldron_orrery_vox": "res://assets/voxel_r11/interiors/int_alchemy_cauldron_orrery_vox.glb",
	"int_pipe_organ_vox": "res://assets/voxel_r11/interiors/int_pipe_organ_vox.glb",
	"int_pastry_table_vox": "res://assets/voxel_r11/interiors/int_pastry_table_vox.glb",
	"int_herb_drying_planter_vox": "res://assets/voxel_r11/interiors/int_herb_drying_planter_vox.glb",
	"int_stone_pillar_arch_vox": "res://assets/voxel_r11/interiors/int_stone_pillar_arch_vox.glb",
	"int_clockwork_gear_vox": "res://assets/voxel_r11/interiors/int_clockwork_gear_vox.glb",
	"int_grandfather_clock_vox": "res://assets/voxel_r11/interiors/int_grandfather_clock_vox.glb",
	"int_kitchen_hutch_vox": "res://assets/voxel_r11/interiors/int_kitchen_hutch_vox.glb",
	"int_guild_counter_vox": "res://assets/voxel_r11/interiors/int_guild_counter_vox.glb",
	"tavern_table_set_vox": "res://assets/voxel_r11/props/tavern_table_set_vox.glb",
	"bench_vox": "res://assets/voxel_r11/props/bench_vox.glb",
	"barrel_flowers_vox": "res://assets/voxel_r11/props/barrel_flowers_vox.glb",
	"stone_balustrade_vox": "res://assets/voxel_r11/props/stone_balustrade_vox.glb",
	"wood_fence_vox": "res://assets/voxel_r11/props/wood_fence_vox.glb",
	"street_lamp_vox": "res://assets/voxel_r11/props/street_lamp_vox.glb",
}

const DEFAULT_NPC_ASSETS := {
	"npc_guard_vox": "res://assets/voxel_r11/npcs/npc_guard_vox.glb",
	"npc_villager_m_vox": "res://assets/voxel_r11/npcs/npc_villager_m_vox.glb",
	"npc_villager_f_vox": "res://assets/voxel_r11/npcs/npc_villager_f_vox.glb",
	"npc_merchant_vox": "res://assets/voxel_r11/npcs/npc_merchant_vox.glb",
	"npc_scholar_nun_vox": "res://assets/voxel_r11/npcs/npc_scholar_nun_vox.glb",
	"npc_bard_child_vox": "res://assets/voxel_r11/npcs/npc_bard_child_vox.glb",
}

const WALL_STYLE_COLORS := {
	"chapel_stone": {
		"lower": Color("#A99474"), "rail": Color("#B6A68A"), "upper": Color("#C8BA9E"),
		"beam": Color("#756B60"), "cap": Color("#4A5462"),
	},
	"walnut_luxury": {
		"lower": Color("#63402A"), "rail": Color("#B4814C"), "upper": Color("#E5D8C0"),
		"beam": Color("#5C4030"), "cap": Color("#5C4030"),
	},
	"stone_heavy": {
		"lower": Color("#636D7A"), "rail": Color("#8B95A1"), "upper": Color("#D4C5AA"),
		"beam": Color("#4A5462"), "cap": Color("#38404B"),
	},
	"oak_warm": {
		"lower": Color("#8D5F38"), "rail": Color("#B88652"), "upper": Color("#E6DAC2"),
		"beam": Color("#704930"), "cap": Color("#5C4030"),
	},
	"sandstone_timber": {
		"lower": Color("#AE946F"), "rail": Color("#875933"), "upper": Color("#DDD0B8"),
		"beam": Color("#5D3A24"), "cap": Color("#3B261C"),
	},
}

const ROOM_SPECS := {
	"weapon_smith_shop": {
		"title": "武器锻造铺",
		"archetype": "two_story_forge_armory",
		"floors": 2.0,
		"story_count": 2,
		"has_stairs": true,
		"has_upper_floor": true,
		"size": Vector2(14.4, 12.8),
		"ceiling_height_m": 6.8,
		"floor_sfx": "stone",
		"section_style": "stone",
		"recommended_cam_dist": 15.8,
		"cam_focus_local": Vector3(0.0, 0.90, 0.0),
		"spawn_local_pos": Vector3(0.0, 0.0, 4.30),
		"exit_local_pos": Vector3(0.0, 0.0, 5.75),
		"env_cfg": {
			"use_warm_mist_backdrop": true,
			"bg_color": Color("#9C9183"),
			"use_sky_windows": false,
			"ambient_color": Color("#ABA092"),
			"ambient_energy": 0.50,
			"key_color": Color("#FFE0B5"),
			"key_energy": 0.58,
		},
		"layers": [
			{
				"floor_id": "1F",
				"label": "1F 锻造工坊",
				"y_base": 0.0,
				"y_min": -0.50,
				"y_max": 3.20,
				"floor_slabs": [
					{"min": Vector2(-7.20, -6.40), "max": Vector2(7.20, 6.40), "top_y": 0.0, "thick": 0.42, "style": "slate_stone", "trim": "stone"},
				],
				"section_border": {"min": Vector2(-7.20, -6.40), "max": Vector2(7.20, 6.40), "y": 0.0, "style": "stone"},
				"rugs": [
					{"center": Vector2(0.10, -0.60), "size": Vector2(3.60, 4.40), "border": "#D7A94A", "fill": "#8F3B2E", "y": 0.0},
				],
				"water_pools": [
					{"center": Vector3(-5.50, 0.0, -0.50), "size": Vector2(1.50, 1.30), "rim_h": 0.44, "col": Color("#5C98C9")},
				],
				"wall_segments": [
					{"p0": Vector2(7.20, 6.40), "p1": Vector2(-7.20, 6.40), "outward": Vector2(0.0, 1.0), "base_y": 0.0, "wall_h": 3.18, "style": "stone_heavy", "has_door": true, "windows": [
						{"u": 2.30, "y0": 1.05, "w": 1.50, "h": 1.55},
						{"u": 12.10, "y0": 1.05, "w": 1.50, "h": 1.55},
					]},
					{"p0": Vector2(-7.20, 6.40), "p1": Vector2(-7.20, -6.40), "outward": Vector2(-1.0, 0.0), "base_y": 0.0, "wall_h": 3.18, "style": "stone_heavy", "windows": [
						{"u": 2.80, "y0": 1.05, "w": 1.60, "h": 1.55},
					]},
					{"p0": Vector2(-7.20, -6.40), "p1": Vector2(7.20, -6.40), "outward": Vector2(0.0, -1.0), "base_y": 0.0, "wall_h": 3.18, "style": "stone_heavy", "windows": [
						{"u": 3.40, "y0": 1.05, "w": 1.70, "h": 1.55},
						{"u": 11.00, "y0": 1.05, "w": 1.70, "h": 1.55},
					]},
					{"p0": Vector2(7.20, -6.40), "p1": Vector2(7.20, 6.40), "outward": Vector2(1.0, 0.0), "base_y": 0.0, "wall_h": 3.18, "style": "stone_heavy", "windows": [
						{"u": 3.00, "y0": 1.05, "w": 1.55, "h": 1.55},
						{"u": 9.80, "y0": 1.05, "w": 1.55, "h": 1.55},
					]},
				],
				"stairs": [
					{"p_bottom": Vector3(5.40, 0.0, 3.20), "p_top": Vector3(5.40, 3.60, -2.20), "width": 1.90, "step_rise": 0.20, "style": "stone_oak", "guard_left": true, "guard_right": false, "solid_under": true},
				],
				"furniture": [
					{"id": "int_forge_hearth_anvil_vox", "pos": Vector3(-5.00, 0.0, -3.20), "yaw": 90.0, "has_fire": true, "fire_color": Color("#FF7526"), "fire_energy": 3.0},
					{"id": "int_display_counter_vox", "pos": Vector3(0.10, 0.0, -3.40), "yaw": 0.0},
					{"id": "int_weapon_rack_vox", "pos": Vector3(-1.60, 0.0, -5.65), "yaw": 0.0},
					{"id": "int_weapon_rack_vox", "pos": Vector3(1.80, 0.0, -5.65), "yaw": 0.0},
					{"id": "int_grain_sacks_crates_vox", "pos": Vector3(-5.60, 0.0, 2.20), "yaw": 15.0},
					{"id": "int_armor_stand_vox", "pos": Vector3(3.10, 0.0, -5.55), "yaw": 0.0},
				],
				"service_points": [
					{"id": "svc_weapon_shop", "service_type": "weapon_shop", "label": "[F] 武器防具商店", "pos": Vector3(0.10, 0.0, -2.00), "radius": 2.20},
				],
				"lights": [
					{"name": "SmithForgeLight1F", "pos": Vector3(-3.80, 2.35, -2.40), "color": Color("#FF9D4A"), "energy": 2.30, "range": 9.4},
					{"name": "SmithHallLight1F", "pos": Vector3(1.40, 2.55, 1.50), "color": Color("#FFE0A8"), "energy": 1.90, "range": 9.6},
				],
				"indoor_npcs": [
					{"id": "smith_master", "name": "锻造大师罗兰", "model_id": "npc_villager_m_vox", "local_pos": Vector3(-2.15, 0.0, -1.90), "facing_deg": 25.0, "line": "楼下铸剑锻甲，二楼陈列着精工骑士甲胄。挑选好称手的兵刃再出发吧！"},
				],
				"inspect_points": [
					{"id": "smith_forge_hearth", "title": "炽火锻造炉与淬火池", "pos": Vector3(-3.60, 0.0, -2.60), "desc": "高炉炭火昼夜不熄，锻锤与冷水淬火池将晨风镇精选的风钢百炼成剑。"},
				],
			},
			{
				"floor_id": "2F",
				"label": "2F 甲胄陈列阁",
				"y_base": 3.60,
				"y_min": 3.20,
				"y_max": 8.00,
				"floor_slabs": [
					{"min": Vector2(-7.20, -6.40), "max": Vector2(4.25, 6.40), "top_y": 3.60, "thick": 0.42, "style": "warm_oak", "trim": "walnut"},
					{"min": Vector2(4.25, -6.40), "max": Vector2(7.20, -2.20), "top_y": 3.60, "thick": 0.42, "style": "warm_oak", "trim": "walnut"},
					{"min": Vector2(4.25, 3.60), "max": Vector2(7.20, 6.40), "top_y": 3.60, "thick": 0.42, "style": "warm_oak", "trim": "walnut"},
				],
				"section_border": {"min": Vector2(-7.20, -6.40), "max": Vector2(7.20, 6.40), "y": 3.60, "style": "walnut"},
				"rugs": [
					{"center": Vector2(-0.80, -0.40), "size": Vector2(4.80, 5.20), "border": "#D7A94A", "fill": "#304C78", "y": 3.60},
				],
				"railings": [
					{"p0": Vector2(4.25, -2.20), "p1": Vector2(4.25, 3.60), "y": 3.60, "h": 0.84},
					{"p0": Vector2(4.25, 3.60), "p1": Vector2(7.10, 3.60), "y": 3.60, "h": 0.84},
				],
				"wall_segments": [
					{"p0": Vector2(7.20, 6.40), "p1": Vector2(-7.20, 6.40), "outward": Vector2(0.0, 1.0), "base_y": 3.60, "wall_h": 3.05, "style": "oak_warm", "windows": [
						{"u": 3.40, "y0": 1.00, "w": 1.80, "h": 1.50},
						{"u": 11.00, "y0": 1.00, "w": 1.80, "h": 1.50},
					]},
					{"p0": Vector2(-7.20, 6.40), "p1": Vector2(-7.20, -6.40), "outward": Vector2(-1.0, 0.0), "base_y": 3.60, "wall_h": 3.05, "style": "oak_warm", "windows": [
						{"u": 3.20, "y0": 1.00, "w": 1.60, "h": 1.50},
						{"u": 9.60, "y0": 1.00, "w": 1.60, "h": 1.50},
					]},
					{"p0": Vector2(-7.20, -6.40), "p1": Vector2(7.20, -6.40), "outward": Vector2(0.0, -1.0), "base_y": 3.60, "wall_h": 3.05, "style": "oak_warm", "windows": [
						{"u": 3.60, "y0": 1.00, "w": 1.80, "h": 1.50},
						{"u": 10.80, "y0": 1.00, "w": 1.80, "h": 1.50},
					]},
					{"p0": Vector2(7.20, -6.40), "p1": Vector2(7.20, 6.40), "outward": Vector2(1.0, 0.0), "base_y": 3.60, "wall_h": 3.05, "style": "oak_warm", "windows": [
						{"u": 3.20, "y0": 1.00, "w": 1.60, "h": 1.50},
						{"u": 9.60, "y0": 1.00, "w": 1.60, "h": 1.50},
					]},
				],
				"furniture": [
					{"id": "int_armor_stand_vox", "pos": Vector3(-5.60, 3.60, -4.40), "yaw": 90.0},
					{"id": "int_armor_stand_vox", "pos": Vector3(-5.60, 3.60, -0.40), "yaw": 90.0},
					{"id": "int_armor_stand_vox", "pos": Vector3(-5.60, 3.60, 3.40), "yaw": 90.0},
					{"id": "int_weapon_rack_vox", "pos": Vector3(-1.60, 3.60, -5.65), "yaw": 0.0},
					{"id": "int_weapon_rack_vox", "pos": Vector3(1.40, 3.60, -5.65), "yaw": 0.0},
					{"id": "int_tactical_table_vox", "pos": Vector3(-0.80, 3.60, -0.80), "yaw": 0.0},
					{"id": "bench_vox", "pos": Vector3(1.60, 3.60, 5.20), "yaw": 180.0},
				],
				"chests": [
					{"id": "chest_weapon_smith_2f", "title": "精钢护手礼箱", "pos": Vector3(-5.50, 3.60, 5.20), "yaw": 135.0, "reward_gold": 120, "reward_item_id": "hi_potion", "reward_item_name": "高级回春药", "reward_item_count": 1},
				],
				"seats": [
					{"id": "smith_bench_2f", "label": "[F] 坐下歇脚", "pos": Vector3(1.60, 3.60, 4.45), "facing_yaw_deg": 180.0},
				],
				"lights": [
					{"name": "SmithGalleryLight2F_A", "pos": Vector3(-2.60, 6.10, -1.60), "color": Color("#FFE3A8"), "energy": 2.00, "range": 8.4},
					{"name": "SmithGalleryLight2F_B", "pos": Vector3(2.40, 6.10, 2.20), "color": Color("#FFDBA0"), "energy": 1.85, "range": 8.2},
				],
				"indoor_npcs": [
					{"id": "smith_apprentice", "name": "护甲学徒卡尔", "model_id": "npc_guard_vox", "local_pos": Vector3(-2.20, 3.60, 3.40), "facing_deg": 35.0, "line": "二楼陈列的风铃骑士胸甲每片甲叶都经过二次回火，角落里还备着试装宝箱呢。"},
				],
				"inspect_points": [
					{"id": "smith_armor_gallery", "title": "二楼精工甲胄陈列台", "pos": Vector3(-3.80, 3.60, -0.60), "desc": "整齐排开的西风骑士礼甲与设计图桌，展现晨风工匠对轻量化防护的执着。"},
				],
			},
		],
		"zone_targets": [
			{"zone_label": "1F 炽火锻造工坊与柜台", "pos_local": Vector3(0.10, 0.0, -2.00)},
			{"zone_label": "2F 精工甲胄陈列阁", "pos_local": Vector3(-2.20, 3.60, 2.00)},
		],
		"stair_climb_waypoints": [
			Vector3(0.0, 0.0, 4.30),
			Vector3(3.20, 0.0, 4.20),
			Vector3(5.40, 0.0, 4.20),
			Vector3(5.40, 0.0, 3.20),
			Vector3(5.40, 1.80, 0.50),
			Vector3(5.40, 3.60, -2.20),
			Vector3(5.40, 3.60, -4.00),
		],
		"explore_waypoints": [
			Vector3(0.0, 0.0, 4.30),
			Vector3(0.10, 0.0, -2.00),
			Vector3(-3.00, 0.0, -1.60),
			Vector3(-2.80, 0.0, 3.20),
			Vector3(3.20, 0.0, 4.35),
			Vector3(5.40, 0.0, 4.35),
			Vector3(5.40, 0.0, 3.20),
			Vector3(5.40, 3.60, -2.20),
			Vector3(5.40, 3.60, -4.20),
			Vector3(2.20, 3.60, -3.40),
			Vector3(-3.20, 3.60, -3.20),
			Vector3(-3.20, 3.60, 2.20),
			Vector3(1.60, 3.60, 3.60),
			Vector3(2.20, 3.60, -3.40),
			Vector3(5.40, 3.60, -3.40),
			Vector3(5.40, 3.60, -2.20),
			Vector3(5.40, 0.0, 3.20),
			Vector3(5.40, 0.0, 4.35),
			Vector3(0.0, 0.0, 4.30),
		],
	},

	"item_alchemy_shop": {
		"title": "道具炼金坊",
		"archetype": "two_story_supply_alchemy_lab",
		"floors": 2.0,
		"story_count": 2,
		"has_stairs": true,
		"has_upper_floor": true,
		"size": Vector2(14.4, 13.6),
		"ceiling_height_m": 6.8,
		"floor_sfx": "wood",
		"section_style": "walnut",
		"recommended_cam_dist": 16.0,
		"cam_focus_local": Vector3(0.0, 0.90, 0.0),
		"spawn_local_pos": Vector3(0.0, 0.0, 4.65),
		"exit_local_pos": Vector3(0.0, 0.0, 6.10),
		"env_cfg": {
			"use_warm_mist_backdrop": true,
			"bg_color": Color("#9C9183"),
			"use_sky_windows": false,
			"ambient_color": Color("#ABA092"),
			"ambient_energy": 0.48,
			"key_color": Color("#FFE0B5"),
			"key_energy": 0.56,
		},
		"layers": [
			{
				"floor_id": "1F",
				"label": "1F 道具补给店",
				"y_base": 0.0,
				"y_min": -0.50,
				"y_max": 3.20,
				"floor_slabs": [
					{"min": Vector2(-7.20, -6.80), "max": Vector2(7.20, 6.80), "top_y": 0.0, "thick": 0.42, "style": "warm_oak", "trim": "walnut"},
				],
				"section_border": {"min": Vector2(-7.20, -6.80), "max": Vector2(7.20, 6.80), "y": 0.0, "style": "walnut"},
				"rugs": [
					{"center": Vector2(-1.40, 0.80), "size": Vector2(4.20, 4.60), "border": "#D7A94A", "fill": "#2E6F4E", "y": 0.0},
				],
				"wall_segments": [
					{"p0": Vector2(7.20, 6.80), "p1": Vector2(-7.20, 6.80), "outward": Vector2(0.0, 1.0), "base_y": 0.0, "wall_h": 3.18, "style": "oak_warm", "has_door": true, "windows": [
						{"u": 2.40, "y0": 1.05, "w": 1.60, "h": 1.55},
						{"u": 12.00, "y0": 1.05, "w": 1.60, "h": 1.55},
					]},
					{"p0": Vector2(-7.20, 6.80), "p1": Vector2(-7.20, -6.80), "outward": Vector2(-1.0, 0.0), "base_y": 0.0, "wall_h": 3.18, "style": "oak_warm", "windows": [
						{"u": 3.20, "y0": 1.05, "w": 1.65, "h": 1.55},
						{"u": 10.40, "y0": 1.05, "w": 1.65, "h": 1.55},
					]},
					{"p0": Vector2(-7.20, -6.80), "p1": Vector2(7.20, -6.80), "outward": Vector2(0.0, -1.0), "base_y": 0.0, "wall_h": 3.18, "style": "oak_warm", "windows": [
						{"u": 3.60, "y0": 1.05, "w": 1.75, "h": 1.55},
						{"u": 10.80, "y0": 1.05, "w": 1.75, "h": 1.55},
					]},
					{"p0": Vector2(7.20, -6.80), "p1": Vector2(7.20, 6.80), "outward": Vector2(1.0, 0.0), "base_y": 0.0, "wall_h": 3.18, "style": "oak_warm", "windows": [
						{"u": 3.20, "y0": 1.05, "w": 1.65, "h": 1.55},
						{"u": 10.40, "y0": 1.05, "w": 1.65, "h": 1.55},
					]},
				],
				"stairs": [
					{"p_bottom": Vector3(5.40, 0.0, 3.40), "p_top": Vector3(5.40, 3.60, -2.00), "width": 1.90, "step_rise": 0.20, "style": "oak_walnut", "guard_left": true, "guard_right": false, "solid_under": true},
				],
				"furniture": [
					{"id": "int_display_counter_vox", "pos": Vector3(-1.40, 0.0, -3.50), "yaw": 0.0},
					{"id": "int_alchemy_shelf_vox", "pos": Vector3(-6.35, 0.0, -2.20), "yaw": 90.0},
					{"id": "int_alchemy_shelf_vox", "pos": Vector3(-6.35, 0.0, 1.50), "yaw": 90.0},
					{"id": "int_alchemy_shelf_vox", "pos": Vector3(-1.60, 0.0, -6.05), "yaw": 0.0},
					{"id": "int_herb_drying_planter_vox", "pos": Vector3(1.60, 0.0, -5.60), "yaw": 0.0},
					{"id": "int_herb_drying_planter_vox", "pos": Vector3(-5.60, 0.0, 4.80), "yaw": 45.0},
					{"id": "int_pastry_table_vox", "pos": Vector3(2.00, 0.0, 1.20), "yaw": 0.0},
					{"id": "bench_vox", "pos": Vector3(1.80, 0.0, 5.20), "yaw": 180.0},
				],
				"service_points": [
					{"id": "svc_item_shop", "service_type": "item_shop", "label": "[F] 道具补给商店", "pos": Vector3(-1.40, 0.0, -2.05), "radius": 2.20},
				],
				"seats": [
					{"id": "alchemy_bench_1f", "label": "[F] 坐下歇脚", "pos": Vector3(1.80, 0.0, 4.45), "facing_yaw_deg": 180.0},
				],
				"lights": [
					{"name": "ItemShopWarm1F_A", "pos": Vector3(-2.40, 2.55, -2.20), "color": Color("#FFE0A2"), "energy": 2.05, "range": 8.5},
					{"name": "ItemShopWarm1F_B", "pos": Vector3(1.80, 2.55, 2.20), "color": Color("#FFDBA0"), "energy": 1.85, "range": 8.0},
				],
				"indoor_npcs": [
					{"id": "alchemy_clerk", "name": "药草店员露娜", "model_id": "npc_merchant_vox", "local_pos": Vector3(1.30, 0.0, -2.20), "facing_deg": -20.0, "line": "治疗草药、魔力以太与蜂蜜烤面包随时有货，需要现场炼制药剂请沿东侧木梯上二楼！"},
				],
				"inspect_points": [
					{"id": "item_herb_rack", "title": "晨风草药阴干架与补给柜台", "pos": Vector3(-4.20, 0.0, 0.80), "desc": "来自东区农庄与西区溪谷的新鲜草药在架上散发清香，是冒险者出门必备的补给来源。"},
				],
			},
			{
				"floor_id": "2F",
				"label": "2F 魔导炼金阵",
				"y_base": 3.60,
				"y_min": 3.20,
				"y_max": 8.00,
				"floor_slabs": [
					{"min": Vector2(-7.20, -6.80), "max": Vector2(4.25, 6.80), "top_y": 3.60, "thick": 0.42, "style": "slate_stone", "trim": "stone"},
					{"min": Vector2(4.25, -6.80), "max": Vector2(7.20, -2.00), "top_y": 3.60, "thick": 0.42, "style": "slate_stone", "trim": "stone"},
					{"min": Vector2(4.25, 3.80), "max": Vector2(7.20, 6.80), "top_y": 3.60, "thick": 0.42, "style": "slate_stone", "trim": "stone"},
				],
				"section_border": {"min": Vector2(-7.20, -6.80), "max": Vector2(7.20, 6.80), "y": 3.60, "style": "stone"},
				"magic_circles": [
					{"center": Vector2(-1.40, -0.60), "radius": 2.05, "y": 3.60},
				],
				"railings": [
					{"p0": Vector2(4.25, -2.00), "p1": Vector2(4.25, 3.80), "y": 3.60, "h": 0.84},
					{"p0": Vector2(4.25, 3.80), "p1": Vector2(7.10, 3.80), "y": 3.60, "h": 0.84},
				],
				"wall_segments": [
					{"p0": Vector2(7.20, 6.80), "p1": Vector2(-7.20, 6.80), "outward": Vector2(0.0, 1.0), "base_y": 3.60, "wall_h": 3.05, "style": "stone_heavy", "windows": [
						{"u": 3.60, "y0": 1.00, "w": 1.80, "h": 1.50},
						{"u": 10.80, "y0": 1.00, "w": 1.80, "h": 1.50},
					]},
					{"p0": Vector2(-7.20, 6.80), "p1": Vector2(-7.20, -6.80), "outward": Vector2(-1.0, 0.0), "base_y": 3.60, "wall_h": 3.05, "style": "stone_heavy", "windows": [
						{"u": 3.40, "y0": 1.00, "w": 1.70, "h": 1.50},
						{"u": 10.20, "y0": 1.00, "w": 1.70, "h": 1.50},
					]},
					{"p0": Vector2(-7.20, -6.80), "p1": Vector2(7.20, -6.80), "outward": Vector2(0.0, -1.0), "base_y": 3.60, "wall_h": 3.05, "style": "stone_heavy", "windows": [
						{"u": 3.60, "y0": 1.00, "w": 1.80, "h": 1.50},
						{"u": 10.80, "y0": 1.00, "w": 1.80, "h": 1.50},
					]},
					{"p0": Vector2(7.20, -6.80), "p1": Vector2(7.20, 6.80), "outward": Vector2(1.0, 0.0), "base_y": 3.60, "wall_h": 3.05, "style": "stone_heavy", "windows": [
						{"u": 3.40, "y0": 1.00, "w": 1.70, "h": 1.50},
						{"u": 10.20, "y0": 1.00, "w": 1.70, "h": 1.50},
					]},
				],
				"furniture": [
					{"id": "int_alchemy_cauldron_orrery_vox", "pos": Vector3(-1.40, 3.60, -0.60), "yaw": 0.0, "has_local_magic": true},
					{"id": "int_study_desk_vox", "pos": Vector3(-4.80, 3.60, -3.80), "yaw": 45.0},
					{"id": "int_alchemy_shelf_vox", "pos": Vector3(-6.35, 3.60, -0.40), "yaw": 90.0},
					{"id": "int_alchemy_shelf_vox", "pos": Vector3(-1.40, 3.60, -6.05), "yaw": 0.0},
					{"id": "int_bookshelf_vox", "pos": Vector3(1.60, 3.60, -6.05), "yaw": 0.0},
				],
				"service_points": [
					{"id": "svc_alchemy_synth", "service_type": "alchemy_synth", "label": "[F] 炼金合成台", "pos": Vector3(-3.55, 3.60, -2.55), "radius": 2.20},
				],
				"chests": [
					{"id": "chest_alchemy_lab_2f", "title": "星辉秘药宝箱", "pos": Vector3(-5.60, 3.60, 5.20), "yaw": 135.0, "reward_gold": 100, "reward_item_id": "wind_elixir", "reward_item_name": "晨风圣露", "reward_item_count": 1},
				],
				"custom_features": ["alchemy_lab_orrery_rings"],
				"lights": [
					{"name": "AlchemyLabCyan2F", "pos": Vector3(-1.40, 6.20, -0.60), "color": Color("#5ED2C6"), "energy": 1.95, "range": 8.2},
					{"name": "AlchemyLabWarm2F", "pos": Vector3(-4.40, 6.10, -3.20), "color": Color("#FFE0A6"), "energy": 1.90, "range": 8.0},
				],
				"indoor_npcs": [
					{"id": "alchemy_master", "name": "首席炼金师希尔达", "model_id": "npc_scholar_nun_vox", "local_pos": Vector3(1.60, 3.60, -3.50), "facing_deg": -140.0, "line": "中央翠青炼金阵上的星象环持续调和风以太，把草药与以太放上西北合成台就能提炼圣露。"},
				],
				"inspect_points": [
					{"id": "alchemy_orrery_2f", "title": "翠青魔导炼金阵与星象环", "pos": Vector3(-1.40, 3.60, 1.80), "desc": "旋转的黄金星象环将风脉能量导入铜釜，令药剂效力成倍提升。"},
				],
			},
		],
		"zone_targets": [
			{"zone_label": "1F 道具补给商店", "pos_local": Vector3(-1.40, 0.0, -2.05)},
			{"zone_label": "2F 翠青魔导炼金室", "pos_local": Vector3(-3.55, 3.60, -2.55)},
		],
		"stair_climb_waypoints": [
			Vector3(0.0, 0.0, 4.65),
			Vector3(3.40, 0.0, 4.20),
			Vector3(5.40, 0.0, 4.20),
			Vector3(5.40, 0.0, 3.40),
			Vector3(5.40, 1.80, 0.70),
			Vector3(5.40, 3.60, -2.00),
			Vector3(5.40, 3.60, -4.00),
		],
		"explore_waypoints": [
			Vector3(0.0, 0.0, 4.65),
			Vector3(-1.40, 0.0, -2.05),
			Vector3(0.20, 0.0, -0.40),
			Vector3(0.20, 0.0, 4.35),
			Vector3(5.40, 0.0, 4.35),
			Vector3(5.40, 0.0, 3.40),
			Vector3(5.40, 3.60, -2.00),
			Vector3(5.40, 3.60, -4.00),
			Vector3(1.80, 3.60, -2.40),
			Vector3(-3.55, 3.60, -2.55),
			Vector3(-4.00, 3.60, 2.20),
			Vector3(1.80, 3.60, 3.20),
			Vector3(1.80, 3.60, -2.60),
			Vector3(5.40, 3.60, -2.60),
			Vector3(5.40, 3.60, -2.00),
			Vector3(5.40, 0.0, 3.40),
			Vector3(5.40, 0.0, 4.50),
			Vector3(0.0, 0.0, 4.65),
		],
	},

	"tavern_inn": {
		"title": "晨风酒馆与旅馆",
		"archetype": "three_story_cellar_tavern_inn",
		"floors": 3.0,
		"story_count": 3,
		"has_stairs": true,
		"has_upper_floor": true,
		"size": Vector2(17.6, 15.2),
		"ceiling_height_m": 7.0,
		"floor_sfx": "wood",
		"section_style": "walnut",
		"recommended_cam_dist": 16.8,
		"cam_focus_local": Vector3(0.0, 0.90, 0.0),
		"spawn_local_pos": Vector3(-1.20, 0.0, 5.45),
		"exit_local_pos": Vector3(-1.20, 0.0, 6.90),
		"env_cfg": {
			"use_warm_mist_backdrop": true,
			"bg_color": Color("#9C9183"),
			"use_sky_windows": false,
			"ambient_color": Color("#ABA092"),
			"ambient_energy": 0.44,
			"key_color": Color("#FFE0B5"),
			"key_energy": 0.54,
		},
		"layers": [
			{
				"floor_id": "B1",
				"label": "B1 地下酒窖",
				"y_base": -3.20,
				"y_min": -3.80,
				"y_max": -0.50,
				"floor_slabs": [
					{"min": Vector2(-4.00, -6.80), "max": Vector2(8.80, 7.60), "top_y": -3.20, "thick": 0.42, "style": "slate_stone", "trim": "stone"},
				],
				"section_border": {"min": Vector2(-4.00, -6.80), "max": Vector2(8.80, 7.60), "y": -3.20, "style": "stone"},
				"wall_segments": [
					{"p0": Vector2(8.80, 7.60), "p1": Vector2(-4.00, 7.60), "outward": Vector2(0.0, 1.0), "base_y": -3.20, "wall_h": 2.78, "style": "stone_heavy", "windows": []},
					{"p0": Vector2(-4.00, 7.60), "p1": Vector2(-4.00, -6.80), "outward": Vector2(-1.0, 0.0), "base_y": -3.20, "wall_h": 2.78, "style": "stone_heavy", "windows": []},
					{"p0": Vector2(-4.00, -6.80), "p1": Vector2(8.80, -6.80), "outward": Vector2(0.0, -1.0), "base_y": -3.20, "wall_h": 2.78, "style": "stone_heavy", "windows": []},
					{"p0": Vector2(8.80, -6.80), "p1": Vector2(8.80, 7.60), "outward": Vector2(1.0, 0.0), "base_y": -3.20, "wall_h": 2.78, "style": "stone_heavy", "windows": []},
				],
				"stairs": [
					{"p_bottom": Vector3(6.80, -3.20, 5.00), "p_top": Vector3(6.80, 0.0, 0.20), "width": 1.90, "step_rise": 0.20, "style": "stone_oak", "guard_left": true, "guard_right": false, "solid_under": true},
				],
				"furniture": [
					{"id": "int_wine_rack_casks_vox", "pos": Vector3(-3.00, -3.20, -1.80), "yaw": 90.0},
					{"id": "int_wine_rack_casks_vox", "pos": Vector3(-3.00, -3.20, 2.20), "yaw": 90.0},
					{"id": "int_wine_rack_casks_vox", "pos": Vector3(1.20, -3.20, -6.00), "yaw": 0.0},
					{"id": "int_grain_sacks_crates_vox", "pos": Vector3(0.50, -3.20, 5.20), "yaw": 20.0},
				],
				"chests": [
					{"id": "chest_tavern_cellar_b1", "title": "百年陈酿秘窖箱", "pos": Vector3(-2.00, -3.20, -5.20), "yaw": 30.0, "reward_gold": 150, "reward_item_id": "honey_bread", "reward_item_name": "蜂蜜烤面包", "reward_item_count": 2},
				],
				"custom_features": ["tavern_cellar_vault_ribs"],
				"lights": [
					{"name": "TavernCellarAmberB1_A", "pos": Vector3(-0.60, -0.90, -2.40), "color": Color("#FFC970"), "energy": 2.20, "range": 8.0},
					{"name": "TavernCellarAmberB1_B", "pos": Vector3(3.80, -0.90, 2.40), "color": Color("#FFCD7A"), "energy": 1.95, "range": 7.8},
					{"name": "TavernCellarCoolStairB1", "pos": Vector3(6.60, -0.80, 1.20), "color": Color("#9AC2E8"), "energy": 1.15, "range": 6.5},
				],
				"inspect_points": [
					{"id": "tavern_cellar_casks", "title": "地下拱顶陈酿酒窖", "pos": Vector3(0.60, -3.20, -1.00), "desc": "恒温阴凉的石拱酒窖陈列着晨风果酒与橡木桶，深处还封存着老板娘珍藏的好酒礼箱。"},
				],
			},
			{
				"floor_id": "1F",
				"label": "1F 酒馆正厅",
				"y_base": 0.0,
				"y_min": -0.50,
				"y_max": 3.20,
				"floor_slabs": [
					{"min": Vector2(-8.80, -7.60), "max": Vector2(5.65, 7.60), "top_y": 0.0, "thick": 0.42, "style": "warm_oak", "trim": "walnut"},
					{"min": Vector2(5.65, -7.60), "max": Vector2(8.80, 0.20), "top_y": 0.0, "thick": 0.42, "style": "warm_oak", "trim": "walnut"},
					{"min": Vector2(8.00, 0.20), "max": Vector2(8.80, 5.40), "top_y": 0.0, "thick": 0.42, "style": "warm_oak", "trim": "walnut"},
					{"min": Vector2(5.65, 5.40), "max": Vector2(8.80, 7.60), "top_y": 0.0, "thick": 0.42, "style": "warm_oak", "trim": "walnut"},
				],
				"section_border": {"min": Vector2(-8.80, -7.60), "max": Vector2(8.80, 7.60), "y": 0.0, "style": "walnut"},
				"dais_platforms": [
					{"min": Vector2(-8.40, -7.00), "max": Vector2(-5.00, -4.20), "top_y": 0.36, "style": "oak", "stair_side": "south", "stair_range": Vector2(-7.50, -5.90), "stair_run": 0.90},
				],
				"rugs": [
					{"center": Vector2(-4.80, 0.20), "size": Vector2(4.40, 5.80), "border": "#D7A94A", "fill": "#8E312B", "y": 0.0},
					{"center": Vector2(-1.20, 5.40), "size": Vector2(2.40, 2.10), "border": "#D7A94A", "fill": "#8A3A28", "y": 0.0},
				],
				"railings": [
					{"p0": Vector2(5.65, 0.20), "p1": Vector2(5.65, 5.40), "y": 0.0, "h": 0.78},
					{"p0": Vector2(5.65, 5.40), "p1": Vector2(8.00, 5.40), "y": 0.0, "h": 0.78},
					{"p0": Vector2(8.00, 0.20), "p1": Vector2(8.00, 5.40), "y": 0.0, "h": 0.78},
				],
				"wall_segments": [
					{"p0": Vector2(8.80, 7.60), "p1": Vector2(-8.80, 7.60), "outward": Vector2(0.0, 1.0), "base_y": 0.0, "wall_h": 3.18, "style": "oak_warm", "has_door": true, "door_u": 10.00, "windows": [
						{"u": 3.00, "y0": 1.05, "w": 1.60, "h": 1.55},
						{"u": 14.50, "y0": 1.05, "w": 1.60, "h": 1.55},
					]},
					{"p0": Vector2(-8.80, 7.60), "p1": Vector2(-8.80, -7.60), "outward": Vector2(-1.0, 0.0), "base_y": 0.0, "wall_h": 3.18, "style": "oak_warm", "windows": [
						{"u": 3.40, "y0": 1.05, "w": 1.70, "h": 1.55},
						{"u": 12.00, "y0": 1.05, "w": 1.70, "h": 1.55},
					]},
					{"p0": Vector2(-8.80, -7.60), "p1": Vector2(8.80, -7.60), "outward": Vector2(0.0, -1.0), "base_y": 0.0, "wall_h": 3.18, "style": "oak_warm", "windows": [
						{"u": 4.20, "y0": 1.05, "w": 1.80, "h": 1.55},
						{"u": 12.60, "y0": 1.05, "w": 1.80, "h": 1.55},
					]},
					{"p0": Vector2(8.80, -7.60), "p1": Vector2(8.80, 7.60), "outward": Vector2(1.0, 0.0), "base_y": 0.0, "wall_h": 3.18, "style": "oak_warm", "windows": [
						{"u": 3.60, "y0": 1.05, "w": 1.70, "h": 1.55},
						{"u": 11.40, "y0": 1.05, "w": 1.70, "h": 1.55},
					]},
				],
				"stairs": [
					{"p_bottom": Vector3(7.40, 0.0, -5.60), "p_top": Vector3(2.00, 3.60, -5.60), "width": 1.90, "step_rise": 0.20, "style": "oak_walnut", "guard_left": true, "guard_right": false, "solid_under": true},
				],
				"furniture": [
					{"id": "int_hearth_fireplace_vox", "pos": Vector3(-7.95, 0.0, -0.50), "yaw": 90.0, "has_fire": true, "fire_color": Color("#FF8636"), "fire_energy": 3.4},
					{"id": "tavern_table_set_vox", "pos": Vector3(-4.80, 0.0, -1.80), "yaw": 0.0},
					{"id": "tavern_table_set_vox", "pos": Vector3(-4.80, 0.0, 2.00), "yaw": 0.0},
					{"id": "int_tavern_bar_vox", "pos": Vector3(-0.20, 0.0, -4.40), "yaw": 0.0},
					{"id": "int_wine_rack_casks_vox", "pos": Vector3(-0.20, 0.0, -6.75), "yaw": 0.0},
					{"id": "barrel_flowers_vox", "pos": Vector3(2.80, 0.0, 6.20), "yaw": 0.0},
				],
				"custom_features": ["tavern_dining_chairs_1f"],
				"service_points": [
					{"id": "svc_tavern_inn_1f", "service_type": "inn_service", "label": "[F] 酒馆食宿休息", "pos": Vector3(-0.20, 0.0, -2.85), "radius": 2.25},
				],
				"seats": [
					{"id": "tavern_chair_nw", "label": "[F] 坐下就餐", "pos": Vector3(-3.45, 0.0, -1.80), "facing_yaw_deg": -90.0},
					{"id": "tavern_chair_sw", "label": "[F] 坐下就餐", "pos": Vector3(-3.45, 0.0, 2.00), "facing_yaw_deg": -90.0},
					{"id": "tavern_chair_ne", "label": "[F] 坐下就餐", "pos": Vector3(-6.15, 0.0, -1.80), "facing_yaw_deg": 90.0},
					{"id": "tavern_chair_se", "label": "[F] 坐下就餐", "pos": Vector3(-6.15, 0.0, 2.00), "facing_yaw_deg": 90.0},
				],
				"lights": [
					{"name": "TavernHearth1F", "pos": Vector3(-5.60, 2.35, -0.80), "color": Color("#FF9D4E"), "energy": 2.85, "range": 9.5},
					{"name": "TavernBar1F", "pos": Vector3(0.20, 2.50, -3.20), "color": Color("#FFC972"), "energy": 2.55, "range": 9.8},
					{"name": "TavernStairLantern1F", "pos": Vector3(4.80, 2.55, 2.40), "color": Color("#FFD48A"), "energy": 2.30, "range": 9.8},
				],
				"indoor_npcs": [
					{"id": "tavern_innkeeper", "name": "酒馆老板娘玛格丽", "model_id": "npc_villager_f_vox", "local_pos": Vector3(2.40, 0.0, -2.90), "facing_deg": -20.0, "line": "楼下酒窖冰着果酒，吧台随时能点热餐休息；二楼还备了三间安静的旅馆客房呢。"},
					{"id": "tavern_bard", "name": "小吟游诗人帕克", "model_id": "npc_bard_child_vox", "local_pos": Vector3(-6.70, 0.36, -5.40), "facing_deg": 20.0, "line": "壁炉边这张木舞台最聚音了！累了就坐在餐椅上听我弹一曲晨风谣吧！"},
				],
				"inspect_points": [
					{"id": "tavern_hearth_bar", "title": "壁炉盛宴厅与酒馆吧台", "pos": Vector3(-1.40, 0.0, -1.80), "desc": "暖意融融的壁炉餐桌、吟游诗人舞台与橡木长吧台构成旅人们最爱逗留的温暖港湾。"},
				],
			},
			{
				"floor_id": "2F",
				"label": "2F 旅馆客房",
				"y_base": 3.60,
				"y_min": 3.20,
				"y_max": 8.00,
				"floor_slabs": [
					{"min": Vector2(-8.80, -7.60), "max": Vector2(2.00, 7.60), "top_y": 3.60, "thick": 0.42, "style": "manor_parquet", "trim": "walnut"},
					{"min": Vector2(2.00, -7.60), "max": Vector2(8.80, -6.75), "top_y": 3.60, "thick": 0.42, "style": "manor_parquet", "trim": "walnut"},
					{"min": Vector2(7.80, -6.75), "max": Vector2(8.80, -4.45), "top_y": 3.60, "thick": 0.42, "style": "manor_parquet", "trim": "walnut"},
					{"min": Vector2(2.00, -4.45), "max": Vector2(8.80, 7.60), "top_y": 3.60, "thick": 0.42, "style": "manor_parquet", "trim": "walnut"},
				],
				"section_border": {"min": Vector2(-8.80, -7.60), "max": Vector2(8.80, 7.60), "y": 3.60, "style": "walnut"},
				"rugs": [
					{"center": Vector2(-5.40, -3.80), "size": Vector2(4.20, 4.40), "border": "#D7A94A", "fill": "#8E312B", "y": 3.60},
					{"center": Vector2(-4.40, 3.60), "size": Vector2(5.20, 5.00), "border": "#D7A94A", "fill": "#304C78", "y": 3.60},
					{"center": Vector2(4.40, 3.60), "size": Vector2(5.20, 5.00), "border": "#D7A94A", "fill": "#2E6F4E", "y": 3.60},
				],
				"railings": [
					{"p0": Vector2(2.00, -4.45), "p1": Vector2(7.80, -4.45), "y": 3.60, "h": 0.84},
					{"p0": Vector2(7.80, -6.75), "p1": Vector2(7.80, -4.45), "y": 3.60, "h": 0.84},
				],
				"partition_walls": [
					# 3 Independent Walled Guestrooms: NW, SW, SE
					{"p0": Vector2(-2.20, -7.60), "p1": Vector2(-2.20, -0.40), "base_y": 3.60, "h": 1.90, "thick": 0.34, "style": "oak_warm", "arch_doors": [{"u0": 4.20, "u1": 6.20}]},
					{"p0": Vector2(-8.80, -0.40), "p1": Vector2(8.80, -0.40), "base_y": 3.60, "h": 1.90, "thick": 0.34, "style": "oak_warm", "arch_doors": [{"u0": 6.60, "u1": 8.60}, {"u0": 12.20, "u1": 14.20}]},
					{"p0": Vector2(0.00, -0.40), "p1": Vector2(0.00, 7.60), "base_y": 3.60, "h": 1.90, "thick": 0.34, "style": "oak_warm", "arch_doors": []},
				],
				"wall_segments": [
					{"p0": Vector2(8.80, 7.60), "p1": Vector2(-8.80, 7.60), "outward": Vector2(0.0, 1.0), "base_y": 3.60, "wall_h": 3.05, "style": "oak_warm", "windows": [
						{"u": 4.20, "y0": 1.00, "w": 1.80, "h": 1.50},
						{"u": 13.40, "y0": 1.00, "w": 1.80, "h": 1.50},
					]},
					{"p0": Vector2(-8.80, 7.60), "p1": Vector2(-8.80, -7.60), "outward": Vector2(-1.0, 0.0), "base_y": 3.60, "wall_h": 3.05, "style": "oak_warm", "windows": [
						{"u": 3.60, "y0": 1.00, "w": 1.70, "h": 1.50},
						{"u": 11.40, "y0": 1.00, "w": 1.70, "h": 1.50},
					]},
					{"p0": Vector2(-8.80, -7.60), "p1": Vector2(8.80, -7.60), "outward": Vector2(0.0, -1.0), "base_y": 3.60, "wall_h": 3.05, "style": "oak_warm", "windows": [
						{"u": 4.20, "y0": 1.00, "w": 1.80, "h": 1.50},
						{"u": 13.40, "y0": 1.00, "w": 1.80, "h": 1.50},
					]},
					{"p0": Vector2(8.80, -7.60), "p1": Vector2(8.80, 7.60), "outward": Vector2(1.0, 0.0), "base_y": 3.60, "wall_h": 3.05, "style": "oak_warm", "windows": [
						{"u": 3.60, "y0": 1.00, "w": 1.70, "h": 1.50},
						{"u": 11.40, "y0": 1.00, "w": 1.70, "h": 1.50},
					]},
				],
				"furniture": [
					# NW Room
					{"id": "int_wooden_bed_vox", "pos": Vector3(-7.40, 3.60, -5.60), "yaw": 0.0},
					{"id": "int_study_desk_vox", "pos": Vector3(-4.20, 3.60, -6.40), "yaw": 0.0},
					# SW Room
					{"id": "int_wooden_bed_vox", "pos": Vector3(-7.40, 3.60, 5.40), "yaw": 0.0},
					{"id": "int_bookshelf_vox", "pos": Vector3(-4.20, 3.60, 6.85), "yaw": 180.0},
					{"id": "tavern_table_set_vox", "pos": Vector3(-4.60, 3.60, 2.80), "yaw": 0.0},
					# SE Room
					{"id": "int_wooden_bed_vox", "pos": Vector3(7.40, 3.60, 5.40), "yaw": 0.0},
					{"id": "int_study_desk_vox", "pos": Vector3(2.20, 3.60, 6.20), "yaw": 180.0},
					{"id": "barrel_flowers_vox", "pos": Vector3(7.40, 3.60, 0.80), "yaw": 0.0},
				],
				"service_points": [
					{"id": "svc_tavern_inn_2f", "service_type": "inn_service", "label": "[F] 客房休息恢复", "pos": Vector3(4.80, 3.60, 4.20), "radius": 2.20},
				],
				"lights": [
					{"name": "TavernRooms2F_W", "pos": Vector3(-4.60, 6.10, 1.20), "color": Color("#FFE2A8"), "energy": 2.00, "range": 8.4},
					{"name": "TavernRooms2F_E", "pos": Vector3(4.60, 6.10, 1.80), "color": Color("#FFDBA0"), "energy": 1.95, "range": 8.4},
				],
				"inspect_points": [
					{"id": "tavern_guestrooms_2f", "title": "二楼旅馆三间独立客房", "pos": Vector3(4.80, 3.60, 1.20), "desc": "实墙隔断出西北、西南、东南三间温馨套房，铺着厚实羊毛地毯与松木床榻。"},
				],
			},
		],
		"zone_targets": [
			{"zone_label": "B1 地下陈酿酒窖", "pos_local": Vector3(0.40, -3.20, -1.60)},
			{"zone_label": "1F 酒馆盛宴厅与吧台", "pos_local": Vector3(-0.20, 0.0, -2.85)},
			{"zone_label": "2F 旅馆独立客房区", "pos_local": Vector3(4.40, 3.60, 2.60)},
		],
		"stair_climb_waypoints": [
			Vector3(-1.20, 0.0, 5.45),
			Vector3(4.20, 0.0, 5.45),
			Vector3(4.20, 0.0, -1.20),
			Vector3(6.80, 0.0, -1.20),
			Vector3(6.80, 0.0, 0.20),
			Vector3(6.80, -3.20, 5.00),
			Vector3(6.80, 0.0, 0.20),
			Vector3(6.80, 0.0, -1.20),
			Vector3(8.10, 0.0, -3.20),
			Vector3(8.10, 0.0, -5.60),
			Vector3(7.40, 0.0, -5.60),
			Vector3(2.00, 3.60, -5.60),
			Vector3(0.40, 3.60, -5.60),
		],
		"explore_waypoints": [
			Vector3(-1.20, 0.0, 5.45),
			Vector3(-0.20, 0.0, -2.85),
			Vector3(-3.00, 0.0, -2.40),
			Vector3(-3.00, 0.0, 3.20),
			Vector3(4.20, 0.0, 3.20),
			Vector3(4.20, 0.0, -1.20),
			Vector3(6.80, 0.0, -1.20),
			Vector3(6.80, 0.0, 0.20),
			Vector3(6.80, -3.20, 5.00),
			Vector3(6.80, -3.20, 5.95),
			Vector3(3.20, -3.20, 5.95),
			Vector3(3.20, -3.20, 1.20),
			Vector3(0.40, -3.20, -1.60),
			Vector3(3.20, -3.20, 1.20),
			Vector3(3.20, -3.20, 5.95),
			Vector3(6.80, -3.20, 5.95),
			Vector3(6.80, -3.20, 5.00),
			Vector3(6.80, 0.0, 0.20),
			Vector3(6.80, 0.0, -1.20),
			Vector3(8.10, 0.0, -3.60),
			Vector3(8.10, 0.0, -5.60),
			Vector3(7.40, 0.0, -5.60),
			Vector3(2.00, 3.60, -5.60),
			Vector3(0.00, 3.60, -5.60),
			Vector3(0.00, 3.60, -2.40),
			Vector3(-3.80, 3.60, -2.40),
			Vector3(-1.20, 3.60, -2.40),
			Vector3(-1.20, 3.60, 2.20),
			Vector3(-1.20, 3.60, -2.40),
			Vector3(4.40, 3.60, -2.40),
			Vector3(4.40, 3.60, 2.60),
			Vector3(4.40, 3.60, -2.40),
			Vector3(0.40, 3.60, -5.60),
			Vector3(2.00, 3.60, -5.60),
			Vector3(7.40, 0.0, -5.60),
			Vector3(8.10, 0.0, -5.60),
			Vector3(8.10, 0.0, -2.40),
			Vector3(4.20, 0.0, -1.20),
			Vector3(-1.20, 0.0, 5.45),
		],
	},

	"adventurer_guild_hq": {
		"title": "冒险者公会总部",
		"archetype": "two_story_bounty_council_hall",
		"floors": 2.0,
		"story_count": 2,
		"has_stairs": true,
		"has_upper_floor": true,
		"size": Vector2(16.4, 14.8),
		"ceiling_height_m": 6.8,
		"floor_sfx": "wood",
		"section_style": "walnut",
		"recommended_cam_dist": 16.2,
		"cam_focus_local": Vector3(0.0, 0.90, 0.0),
		"spawn_local_pos": Vector3(0.0, 0.0, 5.05),
		"exit_local_pos": Vector3(0.0, 0.0, 6.55),
		"env_cfg": {
			"use_warm_mist_backdrop": true,
			"bg_color": Color("#9C9183"),
			"use_sky_windows": false,
			"ambient_color": Color("#ABA092"),
			"ambient_energy": 0.48,
			"key_color": Color("#FFE0B5"),
			"key_energy": 0.56,
		},
		"layers": [
			{
				"floor_id": "1F",
				"label": "1F 委托大厅",
				"y_base": 0.0,
				"y_min": -0.50,
				"y_max": 3.20,
				"floor_slabs": [
					{"min": Vector2(-8.20, -7.40), "max": Vector2(8.20, 7.40), "top_y": 0.0, "thick": 0.42, "style": "warm_oak", "trim": "walnut"},
				],
				"section_border": {"min": Vector2(-8.20, -7.40), "max": Vector2(8.20, 7.40), "y": 0.0, "style": "walnut"},
				"rugs": [
					{"center": Vector2(-0.60, 0.80), "size": Vector2(4.40, 6.20), "border": "#D7A94A", "fill": "#8E312B", "y": 0.0},
				],
				"wall_segments": [
					{"p0": Vector2(8.20, 7.40), "p1": Vector2(-8.20, 7.40), "outward": Vector2(0.0, 1.0), "base_y": 0.0, "wall_h": 3.18, "style": "walnut_luxury", "has_door": true, "windows": [
						{"u": 2.80, "y0": 1.05, "w": 1.65, "h": 1.55},
						{"u": 13.60, "y0": 1.05, "w": 1.65, "h": 1.55},
					]},
					{"p0": Vector2(-8.20, 7.40), "p1": Vector2(-8.20, -7.40), "outward": Vector2(-1.0, 0.0), "base_y": 0.0, "wall_h": 3.18, "style": "walnut_luxury", "windows": [
						{"u": 3.60, "y0": 1.05, "w": 1.70, "h": 1.55},
						{"u": 11.20, "y0": 1.05, "w": 1.70, "h": 1.55},
					]},
					{"p0": Vector2(-8.20, -7.40), "p1": Vector2(8.20, -7.40), "outward": Vector2(0.0, -1.0), "base_y": 0.0, "wall_h": 3.18, "style": "walnut_luxury", "windows": [
						{"u": 4.20, "y0": 1.05, "w": 1.70, "h": 1.55},
						{"u": 12.20, "y0": 1.05, "w": 1.70, "h": 1.55},
					]},
					{"p0": Vector2(8.20, -7.40), "p1": Vector2(8.20, 7.40), "outward": Vector2(1.0, 0.0), "base_y": 0.0, "wall_h": 3.18, "style": "walnut_luxury", "windows": [
						{"u": 3.60, "y0": 1.05, "w": 1.70, "h": 1.55},
						{"u": 11.20, "y0": 1.05, "w": 1.70, "h": 1.55},
					]},
				],
				"stairs": [
					{"p_bottom": Vector3(6.20, 0.0, 3.60), "p_top": Vector3(6.20, 3.60, -1.80), "width": 2.00, "step_rise": 0.20, "style": "oak_walnut", "guard_left": true, "guard_right": false, "solid_under": true},
				],
				"furniture": [
					{"id": "int_quest_board_vox", "pos": Vector3(-3.20, 0.0, -6.30), "yaw": 0.0},
					{"id": "int_guild_counter_vox", "pos": Vector3(1.00, 0.0, -4.40), "yaw": 0.0},
					{"id": "int_weapon_rack_vox", "pos": Vector3(-7.20, 0.0, -5.20), "yaw": 90.0},
					{"id": "int_armor_stand_vox", "pos": Vector3(-7.35, 0.0, -2.00), "yaw": 90.0},
					{"id": "bench_vox", "pos": Vector3(-5.80, 0.0, 1.40), "yaw": 90.0},
					{"id": "bench_vox", "pos": Vector3(-5.80, 0.0, 4.20), "yaw": 90.0},
					{"id": "barrel_flowers_vox", "pos": Vector3(-3.20, 0.0, 6.40), "yaw": 0.0},
				],
				"service_points": [
					{"id": "svc_guild_bounties", "service_type": "guild_bounties", "label": "[F] 公会委托公告板", "pos": Vector3(-1.20, 0.0, -2.75), "radius": 2.35},
				],
				"seats": [
					{"id": "guild_bench_n", "label": "[F] 坐下候客", "pos": Vector3(-4.95, 0.0, 1.40), "facing_yaw_deg": 90.0},
					{"id": "guild_bench_s", "label": "[F] 坐下候客", "pos": Vector3(-4.95, 0.0, 4.20), "facing_yaw_deg": 90.0},
				],
				"lights": [
					{"name": "GuildHallLight1F_N", "pos": Vector3(-1.20, 2.60, -3.00), "color": Color("#FFE2A6"), "energy": 2.15, "range": 8.5},
					{"name": "GuildHallLight1F_S", "pos": Vector3(0.40, 2.60, 2.80), "color": Color("#FFDBA0"), "energy": 1.90, "range": 8.2},
				],
				"indoor_npcs": [
					{"id": "guild_receptionist", "name": "公会接待员安娜", "model_id": "npc_villager_f_vox", "local_pos": Vector3(2.90, 0.0, -2.60), "facing_deg": -25.0, "line": "今天公告板上挂着四项镇域探索与补给委托，完成后记得回来这里直接领取赏金哦！"},
				],
				"inspect_points": [
					{"id": "guild_bounty_board", "title": "晨风冒险者委托公告板", "pos": Vector3(-3.20, 0.0, -4.80), "desc": "木牌与羊皮纸委托单贴满公告墙，记录着登高巡检、滑翔航道与物资筹措赏金。"},
				],
			},
			{
				"floor_id": "2F",
				"label": "2F 战略议事厅",
				"y_base": 3.60,
				"y_min": 3.20,
				"y_max": 8.00,
				"floor_slabs": [
					{"min": Vector2(-8.20, -7.40), "max": Vector2(5.00, 7.40), "top_y": 3.60, "thick": 0.42, "style": "manor_parquet", "trim": "walnut"},
					{"min": Vector2(5.00, -7.40), "max": Vector2(8.20, -1.80), "top_y": 3.60, "thick": 0.42, "style": "manor_parquet", "trim": "walnut"},
					{"min": Vector2(5.00, 4.00), "max": Vector2(8.20, 7.40), "top_y": 3.60, "thick": 0.42, "style": "manor_parquet", "trim": "walnut"},
				],
				"section_border": {"min": Vector2(-8.20, -7.40), "max": Vector2(8.20, 7.40), "y": 3.60, "style": "walnut"},
				"rugs": [
					{"center": Vector2(-0.80, -0.40), "size": Vector2(5.40, 4.80), "border": "#D7A94A", "fill": "#304C78", "y": 3.60},
				],
				"railings": [
					{"p0": Vector2(5.00, -1.80), "p1": Vector2(5.00, 4.00), "y": 3.60, "h": 0.84},
					{"p0": Vector2(5.00, 4.00), "p1": Vector2(8.10, 4.00), "y": 3.60, "h": 0.84},
				],
				"wall_segments": [
					{"p0": Vector2(8.20, 7.40), "p1": Vector2(-8.20, 7.40), "outward": Vector2(0.0, 1.0), "base_y": 3.60, "wall_h": 3.05, "style": "walnut_luxury", "windows": [
						{"u": 3.80, "y0": 1.00, "w": 1.80, "h": 1.50},
						{"u": 12.60, "y0": 1.00, "w": 1.80, "h": 1.50},
					]},
					{"p0": Vector2(-8.20, 7.40), "p1": Vector2(-8.20, -7.40), "outward": Vector2(-1.0, 0.0), "base_y": 3.60, "wall_h": 3.05, "style": "walnut_luxury", "windows": [
						{"u": 3.60, "y0": 1.00, "w": 1.75, "h": 1.50},
						{"u": 11.20, "y0": 1.00, "w": 1.75, "h": 1.50},
					]},
					{"p0": Vector2(-8.20, -7.40), "p1": Vector2(8.20, -7.40), "outward": Vector2(0.0, -1.0), "base_y": 3.60, "wall_h": 3.05, "style": "walnut_luxury", "windows": [
						{"u": 4.00, "y0": 1.00, "w": 1.80, "h": 1.50},
						{"u": 12.40, "y0": 1.00, "w": 1.80, "h": 1.50},
					]},
					{"p0": Vector2(8.20, -7.40), "p1": Vector2(8.20, 7.40), "outward": Vector2(1.0, 0.0), "base_y": 3.60, "wall_h": 3.05, "style": "walnut_luxury", "windows": [
						{"u": 3.60, "y0": 1.00, "w": 1.75, "h": 1.50},
						{"u": 11.20, "y0": 1.00, "w": 1.75, "h": 1.50},
					]},
				],
				"furniture": [
					{"id": "int_tactical_table_vox", "pos": Vector3(-0.80, 3.60, -0.40), "yaw": 0.0},
					{"id": "int_bookshelf_vox", "pos": Vector3(-5.20, 3.60, -6.65), "yaw": 0.0},
					{"id": "int_bookshelf_vox", "pos": Vector3(-2.80, 3.60, -6.65), "yaw": 0.0},
					{"id": "int_bookshelf_vox", "pos": Vector3(-0.40, 3.60, -6.65), "yaw": 0.0},
					{"id": "int_bookshelf_vox", "pos": Vector3(-7.45, 3.60, -3.40), "yaw": 90.0},
					{"id": "int_grandfather_clock_vox", "pos": Vector3(2.20, 3.60, -6.55), "yaw": 0.0},
				],
				"chests": [
					{"id": "chest_guild_hq_2f", "title": "公会战备补给箱", "pos": Vector3(-6.60, 3.60, 5.40), "yaw": 135.0, "reward_gold": 160, "reward_item_id": "herb", "reward_item_name": "治疗草药", "reward_item_count": 3},
				],
				"lights": [
					{"name": "GuildCouncilLight2F_A", "pos": Vector3(-1.40, 6.10, -1.20), "color": Color("#FFE4AA"), "energy": 2.05, "range": 8.5},
					{"name": "GuildCouncilLight2F_B", "pos": Vector3(2.40, 6.10, 2.20), "color": Color("#FFDBA0"), "energy": 1.85, "range": 8.0},
				],
				"indoor_npcs": [
					{"id": "guild_elder", "name": "公会支会长老加雷斯", "model_id": "npc_guard_vox", "local_pos": Vector3(-3.40, 3.60, -0.40), "facing_deg": 90.0, "line": "二楼的风铃档案壁记载着历代巡林骑士的地形图，东西南北四区外郭的巡逻路线全标在沙盘上。"},
				],
				"inspect_points": [
					{"id": "guild_sandtable_2f", "title": "二楼战略沙盘与风铃档案墙", "pos": Vector3(-0.80, 3.60, 1.80), "desc": "巨幅晨风五层立体防务沙盘与历代风铃冒险者档案书墙静静矗立于二楼议事厅。"},
				],
			},
		],
		"zone_targets": [
			{"zone_label": "1F 委托公告大厅", "pos_local": Vector3(-1.20, 0.0, -2.75)},
			{"zone_label": "2F 战略沙盘议事厅", "pos_local": Vector3(-0.80, 3.60, 2.00)},
		],
		"stair_climb_waypoints": [
			Vector3(0.0, 0.0, 5.05),
			Vector3(4.00, 0.0, 4.40),
			Vector3(6.20, 0.0, 4.40),
			Vector3(6.20, 0.0, 3.60),
			Vector3(6.20, 1.80, 0.90),
			Vector3(6.20, 3.60, -1.80),
			Vector3(6.20, 3.60, -4.00),
		],
		"explore_waypoints": [
			Vector3(0.0, 0.0, 5.05),
			Vector3(-1.20, 0.0, -2.75),
			Vector3(-3.60, 0.0, 1.80),
			Vector3(3.60, 0.0, 4.80),
			Vector3(6.20, 0.0, 4.80),
			Vector3(6.20, 0.0, 3.60),
			Vector3(6.20, 3.60, -1.80),
			Vector3(6.20, 3.60, -4.00),
			Vector3(2.40, 3.60, -3.20),
			Vector3(-0.80, 3.60, 2.00),
			Vector3(-4.20, 3.60, 3.80),
			Vector3(2.40, 3.60, -3.20),
			Vector3(6.20, 3.60, -3.20),
			Vector3(6.20, 3.60, -1.80),
			Vector3(6.20, 0.0, 3.60),
			Vector3(6.20, 0.0, 4.80),
			Vector3(0.0, 0.0, 5.05),
		],
	},

	"grand_cathedral": {
		"title": "晨风大圣堂",
		"archetype": "three_story_crypt_nave_organ_loft",
		"floors": 3.0,
		"story_count": 3,
		"has_stairs": true,
		"has_upper_floor": true,
		"size": Vector2(18.8, 21.2),
		"ceiling_height_m": 8.0,
		"floor_sfx": "stone",
		"section_style": "stone",
		"recommended_cam_dist": 17.2,
		"cam_focus_local": Vector3(0.0, 0.90, 0.0),
		"spawn_local_pos": Vector3(0.0, 0.0, 8.20),
		"exit_local_pos": Vector3(0.0, 0.0, 9.75),
		"env_cfg": {
			"use_warm_mist_backdrop": true,
			"bg_color": Color("#9C9183"),
			"use_sky_windows": false,
			"ambient_color": Color("#ABA092"),
			"ambient_energy": 0.46,
			"key_color": Color("#FFE0B5"),
			"key_energy": 0.56,
		},
		"layers": [
			{
				"floor_id": "B1",
				"label": "B1 地下圣墓",
				"y_base": -3.20,
				"y_min": -3.80,
				"y_max": -0.50,
				"floor_slabs": [
					{"min": Vector2(-4.80, -7.20), "max": Vector2(4.80, 4.40), "top_y": -3.20, "thick": 0.42, "style": "crypt_mosaic", "trim": "stone"},
				],
				"section_border": {"min": Vector2(-4.80, -7.20), "max": Vector2(4.80, 4.40), "y": -3.20, "style": "stone"},
				"rugs": [
					{"center": Vector2(0.0, -3.50), "size": Vector2(2.60, 2.20), "border": "#7CB8F2", "fill": "#304C78", "y": -3.20},
				],
				"wall_segments": [
					{"p0": Vector2(4.80, 4.40), "p1": Vector2(-4.80, 4.40), "outward": Vector2(0.0, 1.0), "base_y": -3.20, "wall_h": 2.78, "style": "chapel_stone", "windows": []},
					{"p0": Vector2(-4.80, 4.40), "p1": Vector2(-4.80, -7.20), "outward": Vector2(-1.0, 0.0), "base_y": -3.20, "wall_h": 2.78, "style": "chapel_stone", "windows": []},
					{"p0": Vector2(-4.80, -7.20), "p1": Vector2(4.80, -7.20), "outward": Vector2(0.0, -1.0), "base_y": -3.20, "wall_h": 2.78, "style": "chapel_stone", "windows": []},
					{"p0": Vector2(4.80, -7.20), "p1": Vector2(4.80, 4.40), "outward": Vector2(1.0, 0.0), "base_y": -3.20, "wall_h": 2.78, "style": "chapel_stone", "windows": []},
				],
				"stairs": [
					{"p_bottom": Vector3(-2.60, -3.20, -2.80), "p_top": Vector3(-2.60, 0.0, 3.60), "width": 1.50, "step_rise": 0.20, "style": "stone_oak", "guard_left": true, "guard_right": true, "solid_under": true},
					{"p_bottom": Vector3(2.60, -3.20, -2.80), "p_top": Vector3(2.60, 0.0, 3.60), "width": 1.50, "step_rise": 0.20, "style": "stone_oak", "guard_left": true, "guard_right": true, "solid_under": true},
				],
				"custom_features": ["cathedral_crypt_sanctum"],
				"chests": [
					{"id": "chest_cathedral_crypt_b1", "title": "先贤风铃圣龛宝箱", "pos": Vector3(3.10, -3.20, -5.60), "yaw": 0.0, "reward_gold": 200, "reward_item_id": "wind_elixir", "reward_item_name": "晨风圣露", "reward_item_count": 2, "requires_lever": "cathedral_crypt_lever"},
				],
				"levers": [
					{"id": "cathedral_crypt_lever", "label": "[F] 拉动机关", "pos": Vector3(-3.30, -3.20, -3.80), "yaw": 90.0},
				],
				"lights": [
					{"name": "CathedralCryptCyanB1_A", "pos": Vector3(0.0, -0.90, -4.40), "color": Color("#6EB6F2"), "energy": 1.75, "range": 8.8},
					{"name": "CathedralCryptWarmB1_B", "pos": Vector3(0.0, -0.90, 0.60), "color": Color("#FFD694"), "energy": 1.90, "range": 8.0},
				],
				"indoor_npcs": [
					{"id": "cathedral_warden", "name": "守墓骑士洛克", "model_id": "npc_guard_vox", "local_pos": Vector3(0.65, -3.20, -1.30), "facing_deg": -135.0, "line": "西侧立柱旁设有圣龛机关拉杆，拉动后就能升起东北圣龛栅门，取出先贤留下的圣露宝箱。"},
				],
				"inspect_points": [
					{"id": "cathedral_crypt_sarcophagus", "title": "地下发光风铃圣墓", "pos": Vector3(0.0, -3.20, -3.20), "desc": "四座青蓝魔导发光柱守护着先贤石棺与悬空光轮，西侧石台上还留着古老的石龛拉杆。"},
				],
			},
			{
				"floor_id": "1F",
				"label": "1F 大礼拜堂",
				"y_base": 0.0,
				"y_min": -0.50,
				"y_max": 3.30,
				"floor_slabs": [
					{"min": Vector2(-9.40, 3.60), "max": Vector2(9.40, 10.60), "top_y": 0.0, "thick": 0.42, "style": "chapel_marble", "trim": "stone"},
					{"min": Vector2(-9.40, -3.80), "max": Vector2(-3.60, 3.60), "top_y": 0.0, "thick": 0.42, "style": "chapel_marble", "trim": "stone"},
					{"min": Vector2(3.60, -3.80), "max": Vector2(9.40, 3.60), "top_y": 0.0, "thick": 0.42, "style": "chapel_marble", "trim": "stone"},
					{"min": Vector2(-9.40, -10.60), "max": Vector2(9.40, -3.80), "top_y": 0.0, "thick": 0.42, "style": "chapel_marble", "trim": "stone"},
				],
				"section_border": {"min": Vector2(-9.40, -10.60), "max": Vector2(9.40, 10.60), "y": 0.0, "style": "stone"},
				"dais_platforms": [
					{"min": Vector2(-3.40, -10.00), "max": Vector2(3.40, -7.20), "top_y": 0.48, "style": "marble", "stair_side": "south", "stair_range": Vector2(-2.00, 2.00), "stair_run": 1.20},
				],
				"rugs": [
					{"center": Vector2(0.0, 6.80), "size": Vector2(2.40, 4.80), "border": "#D7A94A", "fill": "#8E312B", "y": 0.0},
					{"center": Vector2(0.0, -5.20), "size": Vector2(2.40, 1.80), "border": "#D7A94A", "fill": "#8E312B", "y": 0.0},
					{"center": Vector2(0.0, -8.50), "size": Vector2(4.20, 2.00), "border": "#D7A94A", "fill": "#8E312B", "y": 0.48},
				],
				"railings": [
					{"p0": Vector2(-3.60, -3.80), "p1": Vector2(-3.60, 3.60), "y": 0.0, "h": 0.78},
					{"p0": Vector2(3.60, -3.80), "p1": Vector2(3.60, 3.60), "y": 0.0, "h": 0.78},
					{"p0": Vector2(-3.60, -3.80), "p1": Vector2(3.60, -3.80), "y": 0.0, "h": 0.78},
					{"p0": Vector2(-1.75, 3.60), "p1": Vector2(1.75, 3.60), "y": 0.0, "h": 0.78},
				],
				"wall_segments": [
					{"p0": Vector2(9.40, 10.60), "p1": Vector2(-9.40, 10.60), "outward": Vector2(0.0, 1.0), "base_y": 0.0, "wall_h": 3.40, "style": "chapel_stone", "has_door": true, "windows": [
						{"u": 3.60, "y0": 1.05, "w": 1.75, "h": 1.80, "stained": true},
						{"u": 15.20, "y0": 1.05, "w": 1.75, "h": 1.80, "stained": true},
					]},
					{"p0": Vector2(-9.40, 10.60), "p1": Vector2(-9.40, -10.60), "outward": Vector2(-1.0, 0.0), "base_y": 0.0, "wall_h": 3.40, "style": "chapel_stone", "windows": [
						{"u": 4.20, "y0": 1.05, "w": 1.80, "h": 1.80, "stained": true},
						{"u": 10.60, "y0": 1.05, "w": 1.80, "h": 1.80, "stained": false},
						{"u": 17.00, "y0": 1.05, "w": 1.80, "h": 1.80, "stained": true},
					]},
					{"p0": Vector2(-9.40, -10.60), "p1": Vector2(9.40, -10.60), "outward": Vector2(0.0, -1.0), "base_y": 0.0, "wall_h": 3.40, "style": "chapel_stone", "windows": [
						{"u": 4.40, "y0": 1.05, "w": 1.80, "h": 1.80, "stained": true},
						{"u": 9.40, "y0": 1.05, "w": 2.20, "h": 1.85, "stained": true},
						{"u": 14.40, "y0": 1.05, "w": 1.80, "h": 1.80, "stained": true},
					]},
					{"p0": Vector2(9.40, -10.60), "p1": Vector2(9.40, 10.60), "outward": Vector2(1.0, 0.0), "base_y": 0.0, "wall_h": 3.40, "style": "chapel_stone", "windows": [
						{"u": 4.20, "y0": 1.05, "w": 1.80, "h": 1.80, "stained": true},
						{"u": 10.60, "y0": 1.05, "w": 1.80, "h": 1.80, "stained": false},
						{"u": 17.00, "y0": 1.05, "w": 1.80, "h": 1.80, "stained": true},
					]},
				],
				"stairs": [
					# Dual Symmetric Stone Stairs 1F -> 2F (+3.80m, 19 exact 0.20m steps!)
					{"p_bottom": Vector3(-7.40, 0.0, 3.40), "p_top": Vector3(-7.40, 3.80, -2.40), "width": 1.80, "step_rise": 0.20, "style": "stone_oak", "guard_left": false, "guard_right": true, "solid_under": true},
					{"p_bottom": Vector3(7.40, 0.0, 3.40), "p_top": Vector3(7.40, 3.80, -2.40), "width": 1.80, "step_rise": 0.20, "style": "stone_oak", "guard_left": true, "guard_right": false, "solid_under": true},
				],
				"furniture": [
					{"id": "int_chapel_altar_vox", "pos": Vector3(0.0, 0.48, -9.15), "yaw": 0.0},
					{"id": "int_chapel_pew_vox", "pos": Vector3(-4.00, 0.0, 5.40), "yaw": 0.0},
					{"id": "int_chapel_pew_vox", "pos": Vector3(4.00, 0.0, 5.40), "yaw": 0.0},
					{"id": "int_chapel_pew_vox", "pos": Vector3(-4.00, 0.0, 7.60), "yaw": 0.0},
					{"id": "int_chapel_pew_vox", "pos": Vector3(4.00, 0.0, 7.60), "yaw": 0.0},
					{"id": "barrel_flowers_vox", "pos": Vector3(-4.20, 0.0, 9.75), "yaw": 0.0},
					{"id": "barrel_flowers_vox", "pos": Vector3(4.20, 0.0, 9.75), "yaw": 0.0},
				],
				"service_points": [
					{"id": "svc_cathedral_blessing", "service_type": "cathedral_blessing", "label": "[F] 圣堂免费祈福恢复", "pos": Vector3(0.0, 0.48, -7.75), "radius": 2.35},
				],
				"seats": [
					{"id": "cathedral_pew_nw", "label": "[F] 坐下静祷", "pos": Vector3(-4.00, 0.0, 6.18), "facing_yaw_deg": 180.0},
					{"id": "cathedral_pew_ne", "label": "[F] 坐下静祷", "pos": Vector3(4.00, 0.0, 6.18), "facing_yaw_deg": 180.0},
					{"id": "cathedral_pew_sw", "label": "[F] 坐下静祷", "pos": Vector3(-4.00, 0.0, 8.38), "facing_yaw_deg": 180.0},
					{"id": "cathedral_pew_se", "label": "[F] 坐下静祷", "pos": Vector3(4.00, 0.0, 8.38), "facing_yaw_deg": 180.0},
				],
				"lights": [
					{"name": "CathedralAltar1F", "pos": Vector3(0.0, 2.45, -8.30), "color": Color("#FFC968"), "energy": 2.65, "range": 8.2},
					{"name": "CathedralCandle1F_W", "pos": Vector3(-4.20, 2.40, -6.40), "color": Color("#FFD27C"), "energy": 1.85, "range": 7.0},
					{"name": "CathedralCandle1F_E", "pos": Vector3(4.20, 2.40, -6.40), "color": Color("#FFD27C"), "energy": 1.85, "range": 7.0},
					{"name": "CathedralNave1F", "pos": Vector3(0.0, 2.75, 5.60), "color": Color("#FFDA94"), "energy": 2.10, "range": 8.5},
					{"name": "CathedralClerestoryCool1F", "pos": Vector3(0.0, 3.10, -0.50), "color": Color("#8EBCEB"), "energy": 1.35, "range": 8.5},
				],
				"indoor_npcs": [
					{"id": "cathedral_sister", "name": "祈祷修女艾琳", "model_id": "npc_scholar_nun_vox", "local_pos": Vector3(-4.20, 0.0, -5.80), "facing_deg": 25.0, "line": "主圣坛前随时可以为冒险者免费祈福恢复全队状态；东西两侧对称石梯可登上管风琴唱诗坛。"},
				],
				"inspect_points": [
					{"id": "cathedral_high_altar", "title": "拉丁十字大礼拜堂与红毯圣坛", "pos": Vector3(0.0, 0.0, -5.20), "desc": "高台白石圣坛面向阳光五拱窗，长木跪凳可供路过的镇民与旅人静坐祈祷。"},
				],
			},
			{
				"floor_id": "2F",
				"label": "2F 管风琴乐坛",
				"y_base": 3.80,
				"y_min": 3.30,
				"y_max": 9.00,
				"floor_slabs": [
					{"min": Vector2(-9.40, -10.60), "max": Vector2(9.40, -2.40), "top_y": 3.80, "thick": 0.42, "style": "chapel_marble", "trim": "stone"},
				],
				"section_border": {"min": Vector2(-9.40, -10.60), "max": Vector2(9.40, -2.40), "y": 3.80, "style": "stone"},
				"rugs": [
					{"center": Vector2(0.0, -6.50), "size": Vector2(6.20, 4.60), "border": "#D7A94A", "fill": "#8E312B", "y": 3.80},
				],
				"railings": [
					{"p0": Vector2(-6.35, -2.45), "p1": Vector2(6.35, -2.45), "y": 3.80, "h": 0.86},
				],
				"wall_segments": [
					{"p0": Vector2(-9.40, -2.40), "p1": Vector2(-9.40, -10.60), "outward": Vector2(-1.0, 0.0), "base_y": 3.80, "wall_h": 3.60, "style": "chapel_stone", "windows": [
						{"u": 4.10, "y0": 1.10, "w": 1.90, "h": 1.85, "stained": true},
					]},
					{"p0": Vector2(-9.40, -10.60), "p1": Vector2(9.40, -10.60), "outward": Vector2(0.0, -1.0), "base_y": 3.80, "wall_h": 3.60, "style": "chapel_stone", "windows": [
						{"u": 4.40, "y0": 1.10, "w": 1.95, "h": 1.90, "stained": true},
						{"u": 14.40, "y0": 1.10, "w": 1.95, "h": 1.90, "stained": true},
					]},
					{"p0": Vector2(9.40, -10.60), "p1": Vector2(9.40, -2.40), "outward": Vector2(1.0, 0.0), "base_y": 3.80, "wall_h": 3.60, "style": "chapel_stone", "windows": [
						{"u": 4.10, "y0": 1.10, "w": 1.90, "h": 1.85, "stained": true},
					]},
				],
				"furniture": [
					{"id": "int_pipe_organ_vox", "pos": Vector3(0.0, 3.80, -9.35), "yaw": 0.0},
					{"id": "int_chapel_pew_vox", "pos": Vector3(-3.80, 3.80, -5.80), "yaw": 0.0},
					{"id": "int_chapel_pew_vox", "pos": Vector3(3.80, 3.80, -5.80), "yaw": 0.0},
					{"id": "int_armor_stand_vox", "pos": Vector3(-6.40, 3.80, -9.20), "yaw": 0.0},
					{"id": "int_armor_stand_vox", "pos": Vector3(6.40, 3.80, -9.20), "yaw": 0.0},
				],
				"seats": [
					{"id": "cathedral_choir_l", "label": "[F] 坐下聆听圣歌", "pos": Vector3(-3.80, 3.80, -5.02), "facing_yaw_deg": 180.0},
					{"id": "cathedral_choir_r", "label": "[F] 坐下聆听圣歌", "pos": Vector3(3.80, 3.80, -5.02), "facing_yaw_deg": 180.0},
				],
				"lights": [
					{"name": "CathedralOrganLight2F_W", "pos": Vector3(-3.20, 6.60, -6.80), "color": Color("#FFE09C"), "energy": 2.20, "range": 8.5},
					{"name": "CathedralOrganLight2F_E", "pos": Vector3(3.20, 6.60, -6.80), "color": Color("#FFE09C"), "energy": 2.20, "range": 8.5},
				],
				"inspect_points": [
					{"id": "cathedral_pipe_organ_2f", "title": "二楼金色管风琴唱诗坛", "pos": Vector3(0.0, 3.80, -6.50), "desc": "宏伟的黄铜管风琴耸立在圣坛上方的唱诗高台，俯瞰整座大礼拜堂与地下圣墓光辉。"},
				],
			},
		],
		"zone_targets": [
			{"zone_label": "B1 发光风铃地下圣墓", "pos_local": Vector3(0.0, -3.20, -2.50)},
			{"zone_label": "1F 拉丁十字大礼拜堂", "pos_local": Vector3(0.0, 0.48, -7.75)},
			{"zone_label": "2F 金色管风琴唱诗坛", "pos_local": Vector3(0.0, 3.80, -4.40)},
		],
		"stair_climb_waypoints": [
			Vector3(0.0, 0.0, 8.20),
			Vector3(0.0, 0.0, 4.40),
			Vector3(2.60, 0.0, 4.40),
			Vector3(2.60, 0.0, 3.60),
			Vector3(2.60, -3.20, -2.80),
			Vector3(2.60, -3.20, -3.55),
			Vector3(1.10, -3.20, -3.55),
			Vector3(0.0, -3.20, -2.50),
			Vector3(-1.10, -3.20, -3.55),
			Vector3(-2.60, -3.20, -3.55),
			Vector3(-2.60, -3.20, -2.80),
			Vector3(-2.60, 0.0, 3.60),
			Vector3(-5.00, 0.0, 4.40),
			Vector3(-7.40, 0.0, 4.40),
			Vector3(-7.40, 0.0, 3.40),
			Vector3(-7.40, 3.80, -2.40),
			Vector3(-7.40, 3.80, -4.20),
			Vector3(0.0, 3.80, -4.40),
			Vector3(7.40, 3.80, -4.20),
			Vector3(7.40, 3.80, -2.40),
			Vector3(7.40, 0.0, 3.40),
		],
		"explore_waypoints": [
			Vector3(0.0, 0.0, 8.20),
			Vector3(0.0, 0.0, 4.40),
			Vector3(2.60, 0.0, 4.40),
			Vector3(2.60, 0.0, 3.60),
			Vector3(2.60, -3.20, -2.80),
			Vector3(2.60, -3.20, -3.55),
			Vector3(1.10, -3.20, -3.55),
			Vector3(0.0, -3.20, -2.50),
			Vector3(-2.50, -3.20, -3.60),
			Vector3(-2.60, -3.20, -3.60),
			Vector3(-2.60, -3.20, -2.80),
			Vector3(-2.60, 0.0, 3.60),
			Vector3(-4.80, 0.0, 4.40),
			Vector3(-4.80, 0.0, -4.80),
			Vector3(0.0, 0.0, -5.60),
			Vector3(0.0, 0.48, -7.75),
			Vector3(0.0, 0.0, -5.60),
			Vector3(-4.80, 0.0, -4.80),
			Vector3(-4.80, 0.0, 4.40),
			Vector3(-7.40, 0.0, 4.40),
			Vector3(-7.40, 0.0, 3.40),
			Vector3(-7.40, 3.80, -2.40),
			Vector3(-7.40, 3.80, -4.20),
			Vector3(0.0, 3.80, -4.40),
			Vector3(7.40, 3.80, -4.20),
			Vector3(7.40, 3.80, -2.40),
			Vector3(7.40, 0.0, 3.40),
			Vector3(7.40, 0.0, 4.40),
			Vector3(0.0, 0.0, 8.20),
		],
	},

	"manor_clocktower": {
		"title": "城主官邸与钟楼机芯塔",
		"archetype": "three_story_manor_lift_gears_belfry",
		"floors": 3.0,
		"story_count": 3,
		"has_stairs": true,
		"has_upper_floor": true,
		"size": Vector2(17.6, 15.6),
		"ceiling_height_m": 10.6,
		"floor_sfx": "wood",
		"section_style": "walnut",
		"recommended_cam_dist": 17.2,
		"cam_focus_local": Vector3(0.0, 1.00, 0.0),
		"spawn_local_pos": Vector3(0.0, 0.0, 5.30),
		"exit_local_pos": Vector3(0.0, 0.0, 6.85),
		"env_cfg": {
			"use_warm_mist_backdrop": true,
			"bg_color": Color("#9C9183"),
			"use_sky_windows": false,
			"ambient_color": Color("#ABA092"),
			"ambient_energy": 0.50,
			"key_color": Color("#FFE0B5"),
			"key_energy": 0.58,
		},
		"interactive_lifts": [
			{
				"id": "manor_clocktower_lift",
				"title": "三层机械升降梯",
				"stops_y": [0.0, 3.60, 7.20],
				"pad_bottom_local": Vector3(-5.80, 0.0, -4.40),
				"pad_top_local": Vector3(-5.80, 7.20, -4.40),
				"trigger_radius": 1.65,
			},
		],
		"layers": [
			{
				"floor_id": "1F",
				"label": "1F 迎宾政厅",
				"y_base": 0.0,
				"y_min": -0.50,
				"y_max": 3.20,
				"floor_slabs": [
					{"min": Vector2(-8.80, -7.80), "max": Vector2(8.80, 7.80), "top_y": 0.0, "thick": 0.42, "style": "chapel_marble", "trim": "walnut"},
				],
				"section_border": {"min": Vector2(-8.80, -7.80), "max": Vector2(8.80, 7.80), "y": 0.0, "style": "walnut"},
				"rugs": [
					{"center": Vector2(0.0, 1.60), "size": Vector2(3.20, 7.20), "border": "#D7A94A", "fill": "#8E312B", "y": 0.0},
				],
				"wall_segments": [
					{"p0": Vector2(8.80, 7.80), "p1": Vector2(-8.80, 7.80), "outward": Vector2(0.0, 1.0), "base_y": 0.0, "wall_h": 3.18, "style": "walnut_luxury", "has_door": true, "windows": [
						{"u": 3.00, "y0": 1.05, "w": 1.70, "h": 1.55},
						{"u": 14.60, "y0": 1.05, "w": 1.70, "h": 1.55},
					]},
					{"p0": Vector2(-8.80, 7.80), "p1": Vector2(-8.80, -7.80), "outward": Vector2(-1.0, 0.0), "base_y": 0.0, "wall_h": 3.18, "style": "walnut_luxury", "windows": [
						{"u": 3.60, "y0": 1.05, "w": 1.70, "h": 1.55},
						{"u": 12.00, "y0": 1.05, "w": 1.70, "h": 1.55},
					]},
					{"p0": Vector2(-8.80, -7.80), "p1": Vector2(8.80, -7.80), "outward": Vector2(0.0, -1.0), "base_y": 0.0, "wall_h": 3.18, "style": "walnut_luxury", "windows": [
						{"u": 4.20, "y0": 1.05, "w": 1.75, "h": 1.55},
						{"u": 13.40, "y0": 1.05, "w": 1.75, "h": 1.55},
					]},
					{"p0": Vector2(8.80, -7.80), "p1": Vector2(8.80, 7.80), "outward": Vector2(1.0, 0.0), "base_y": 0.0, "wall_h": 3.18, "style": "walnut_luxury", "windows": [
						{"u": 3.60, "y0": 1.05, "w": 1.70, "h": 1.55},
						{"u": 12.00, "y0": 1.05, "w": 1.70, "h": 1.55},
					]},
				],
				"stairs": [
					# Switchback 1F -> 2F (0.0 -> 1.80 -> 3.60, exact 9+9 steps of 0.20m)
					{"p_bottom": Vector3(5.60, 0.0, 4.60), "p_top": Vector3(5.60, 1.80, 1.90), "width": 1.48, "step_rise": 0.20, "style": "oak_walnut", "guard_left": true, "guard_right": true, "solid_under": false},
					{"p_bottom": Vector3(7.40, 1.80, 1.90), "p_top": Vector3(7.40, 3.60, 4.60), "width": 1.48, "step_rise": 0.20, "style": "oak_walnut", "guard_left": true, "guard_right": false, "solid_under": false},
				],
				"stair_landings": [
					{"min": Vector2(4.80, 0.10), "max": Vector2(8.30, 1.90), "top_y": 1.80, "thick": 0.24, "style": "oak_walnut"},
				],
				"furniture": [
					{"id": "int_hearth_fireplace_vox", "pos": Vector3(0.0, 0.0, -6.95), "yaw": 0.0, "has_fire": true, "fire_color": Color("#FF7D2E"), "fire_energy": 2.9},
					{"id": "int_tactical_table_vox", "pos": Vector3(0.20, 0.0, -1.20), "yaw": 0.0},
					{"id": "bench_vox", "pos": Vector3(-4.00, 0.0, 2.80), "yaw": 90.0},
					{"id": "bench_vox", "pos": Vector3(3.00, 0.0, 2.80), "yaw": -90.0},
					{"id": "barrel_flowers_vox", "pos": Vector3(-3.20, 0.0, 6.40), "yaw": 0.0},
					{"id": "barrel_flowers_vox", "pos": Vector3(3.20, 0.0, 6.40), "yaw": 0.0},
				],
				"seats": [
					{"id": "manor_hall_bench_w", "label": "[F] 坐下候见", "pos": Vector3(-3.25, 0.0, 2.80), "facing_yaw_deg": 90.0},
					{"id": "manor_hall_bench_e", "label": "[F] 坐下候见", "pos": Vector3(2.25, 0.0, 2.80), "facing_yaw_deg": -90.0},
				],
				"lights": [
					{"name": "ManorHallLight1F_N", "pos": Vector3(0.0, 2.60, -3.40), "color": Color("#FFE0A2"), "energy": 2.10, "range": 8.5},
					{"name": "ManorHallLight1F_S", "pos": Vector3(0.0, 2.60, 3.20), "color": Color("#FFE4AA"), "energy": 1.95, "range": 8.4},
				],
				"indoor_npcs": [
					{"id": "manor_steward", "name": "官邸管家维克多", "model_id": "npc_merchant_vox", "local_pos": Vector3(-2.50, 0.0, -0.50), "facing_deg": 40.0, "line": "官邸西北角的三层机械升降梯可以直达二楼齿轮机芯室与三楼钟楼鸣钟台，走东侧楼梯也行。"},
				],
				"inspect_points": [
					{"id": "manor_lobby_1f", "title": "大理石迎宾政厅与三层升降梯", "pos": Vector3(-3.60, 0.0, -4.40), "desc": "政厅正中摆着晨风域防务长桌，西北角的青铜机械升降梯连通官邸全部三层楼阁。"},
				],
			},
			{
				"floor_id": "2F",
				"label": "2F 书房与齿轮室",
				"y_base": 3.60,
				"y_min": 3.20,
				"y_max": 6.70,
				"floor_slabs": [
					# Leaving Lift Shaft [-7.40, -4.20] x [-6.00, -2.80] and 1F->2F Stair Hole [4.70, 8.40] x [0.00, 4.60] cleanly open!
					{"min": Vector2(-8.80, -7.80), "max": Vector2(8.80, -6.00), "top_y": 3.60, "thick": 0.42, "style": "manor_parquet", "trim": "walnut"},
					{"min": Vector2(-8.80, -6.00), "max": Vector2(-7.40, -2.80), "top_y": 3.60, "thick": 0.42, "style": "manor_parquet", "trim": "walnut"},
					{"min": Vector2(-4.20, -6.00), "max": Vector2(8.80, -2.80), "top_y": 3.60, "thick": 0.42, "style": "manor_parquet", "trim": "walnut"},
					{"min": Vector2(-8.80, -2.80), "max": Vector2(8.80, 0.00), "top_y": 3.60, "thick": 0.42, "style": "manor_parquet", "trim": "walnut"},
					{"min": Vector2(-8.80, 0.00), "max": Vector2(4.70, 4.60), "top_y": 3.60, "thick": 0.42, "style": "manor_parquet", "trim": "walnut"},
					{"min": Vector2(8.40, 0.00), "max": Vector2(8.80, 4.60), "top_y": 3.60, "thick": 0.42, "style": "manor_parquet", "trim": "walnut"},
					{"min": Vector2(-8.80, 4.60), "max": Vector2(8.80, 7.80), "top_y": 3.60, "thick": 0.42, "style": "manor_parquet", "trim": "walnut"},
				],
				"section_border": {"min": Vector2(-8.80, -7.80), "max": Vector2(8.80, 7.80), "y": 3.60, "style": "walnut"},
				"rugs": [
					{"center": Vector2(-2.20, 2.20), "size": Vector2(4.20, 4.40), "border": "#D7A94A", "fill": "#304C78", "y": 3.60},
				],
				"railings": [
					# Lift Shaft Rails (North & West closed, East & South open to step off!)
					{"p0": Vector2(-7.40, -6.00), "p1": Vector2(-4.20, -6.00), "y": 3.60, "h": 0.84},
					{"p0": Vector2(-7.40, -6.00), "p1": Vector2(-7.40, -2.80), "y": 3.60, "h": 0.84},
					# 1F->2F Stair Cutout Rails (open at South z=+4.60 where stair lands!)
					{"p0": Vector2(4.70, 0.00), "p1": Vector2(4.70, 4.60), "y": 3.60, "h": 0.84},
					{"p0": Vector2(4.70, 0.00), "p1": Vector2(8.40, 0.00), "y": 3.60, "h": 0.84},
				],
				"wall_segments": [
					{"p0": Vector2(8.80, 7.80), "p1": Vector2(-8.80, 7.80), "outward": Vector2(0.0, 1.0), "base_y": 3.60, "wall_h": 3.18, "style": "walnut_luxury", "windows": [
						{"u": 3.60, "y0": 1.05, "w": 1.75, "h": 1.55},
						{"u": 14.00, "y0": 1.05, "w": 1.75, "h": 1.55},
					]},
					{"p0": Vector2(-8.80, 7.80), "p1": Vector2(-8.80, -7.80), "outward": Vector2(-1.0, 0.0), "base_y": 3.60, "wall_h": 3.18, "style": "walnut_luxury", "windows": [
						{"u": 3.60, "y0": 1.05, "w": 1.70, "h": 1.55},
						{"u": 12.00, "y0": 1.05, "w": 1.70, "h": 1.55},
					]},
					{"p0": Vector2(-8.80, -7.80), "p1": Vector2(8.80, -7.80), "outward": Vector2(0.0, -1.0), "base_y": 3.60, "wall_h": 3.18, "style": "stone_heavy", "windows": [
						{"u": 2.40, "y0": 1.05, "w": 1.40, "h": 1.55},
						{"u": 15.20, "y0": 1.05, "w": 1.40, "h": 1.55},
					]},
					{"p0": Vector2(8.80, -7.80), "p1": Vector2(8.80, 7.80), "outward": Vector2(1.0, 0.0), "base_y": 3.60, "wall_h": 3.18, "style": "walnut_luxury", "windows": [
						{"u": 3.60, "y0": 1.05, "w": 1.70, "h": 1.55},
						{"u": 12.00, "y0": 1.05, "w": 1.70, "h": 1.55},
					]},
				],
				"stairs": [
					# Switchback 2F -> 3F (3.60 -> 5.40 -> 7.20, exact 9+9 steps of 0.20m)
					{"p_bottom": Vector3(7.40, 3.60, -2.00), "p_top": Vector3(7.40, 5.40, -4.70), "width": 1.48, "step_rise": 0.20, "style": "iron_oak", "guard_left": true, "guard_right": false, "solid_under": false},
					{"p_bottom": Vector3(5.60, 5.40, -4.70), "p_top": Vector3(5.60, 7.20, -2.00), "width": 1.48, "step_rise": 0.20, "style": "iron_oak", "guard_left": true, "guard_right": true, "solid_under": false},
				],
				"stair_landings": [
					{"min": Vector2(4.80, -6.50), "max": Vector2(8.30, -4.70), "top_y": 5.40, "thick": 0.24, "style": "iron_oak"},
				],
				"furniture": [
					# 4 Giant Interlocking Clockwork Gears (+24 / -24 / +18 / -18 deg/s)
					{"id": "int_clockwork_gear_vox", "pos": Vector3(-2.65, 5.10, -5.80), "yaw": 0.0, "rot_z": 0.0, "hub_centered": true, "rotate_axis": Vector3.BACK, "rotate_speed_deg": 24.0, "axle_to_wall_z": -7.80, "gear_group": "clocktower_gears"},
					{"id": "int_clockwork_gear_vox", "pos": Vector3(-0.88, 6.00, -5.80), "yaw": 0.0, "rot_z": 11.25, "hub_centered": true, "rotate_axis": Vector3.BACK, "rotate_speed_deg": -24.0, "axle_to_wall_z": -7.80, "gear_group": "clocktower_gears"},
					{"id": "int_clockwork_gear_vox", "pos": Vector3(1.08, 6.00, -5.80), "yaw": 0.0, "rot_z": 0.0, "hub_centered": true, "rotate_axis": Vector3.BACK, "rotate_speed_deg": 18.0, "axle_to_wall_z": -7.80, "gear_group": "clocktower_gears"},
					{"id": "int_clockwork_gear_vox", "pos": Vector3(2.84, 6.90, -5.80), "yaw": 0.0, "rot_z": 11.25, "hub_centered": true, "rotate_axis": Vector3.BACK, "rotate_speed_deg": -18.0, "axle_to_wall_z": -7.80, "gear_group": "clocktower_gears"},
					# Study Desk, Bookshelves & Grandfather Clock
					{"id": "int_study_desk_vox", "pos": Vector3(-2.20, 3.60, 2.20), "yaw": 0.0},
					{"id": "int_bookshelf_vox", "pos": Vector3(-7.95, 3.60, 0.80), "yaw": 90.0},
					{"id": "int_bookshelf_vox", "pos": Vector3(-7.95, 3.60, 3.80), "yaw": 90.0},
					{"id": "int_grandfather_clock_vox", "pos": Vector3(2.40, 3.60, 5.60), "yaw": 180.0},
				],
				"levers": [
					{"id": "clocktower_gear_lever", "label": "[F] 拉动调速机关", "pos": Vector3(0.40, 3.60, -2.80), "yaw": 0.0},
				],
				"custom_features": ["manor_clock_hands_2f"],
				"lights": [
					{"name": "ClockGearsLight2F", "pos": Vector3(0.0, 6.20, -4.00), "color": Color("#FFD98E"), "energy": 2.15, "range": 9.8},
					{"name": "ManorStudyLight2F", "pos": Vector3(-2.60, 6.10, 2.40), "color": Color("#FFE4AA"), "energy": 1.95, "range": 9.6},
				],
				"indoor_npcs": [
					{"id": "clock_master", "name": "老钟表匠托马斯", "model_id": "npc_villager_m_vox", "local_pos": Vector3(-2.10, 3.60, -2.60), "facing_deg": 175.0, "line": "这四枚咬合巨齿正驱动整座钟楼报时！拉动我身旁的调速拉杆就能让齿轮提速并点亮楼顶金光。"},
				],
				"inspect_points": [
					{"id": "manor_study_gears_2f", "title": "城主红木书房与四连咬合巨齿", "pos": Vector3(0.0, 3.60, -1.80), "desc": "红木书案、铜制大摆钟与四枚正反咬合的巨型齿轮机芯共处二楼，滴答运转不息。"},
				],
			},
			{
				"floor_id": "3F",
				"label": "3F 鸣钟眺望室",
				"y_base": 7.20,
				"y_min": 6.70,
				"y_max": 12.00,
				"floor_slabs": [
					# Leaves Lift Shaft [-7.40, -4.20]x[-6.00, -2.80], Gear Shaft [-3.80, 4.00]x[-7.80, -4.40], and 2F->3F Stair Hole [4.70, 8.40]x[-6.60, -2.00] open!
					{"min": Vector2(-8.80, -7.80), "max": Vector2(-3.80, -6.00), "top_y": 7.20, "thick": 0.42, "style": "slate_stone", "trim": "stone"},
					{"min": Vector2(-8.80, -6.00), "max": Vector2(-7.40, -2.80), "top_y": 7.20, "thick": 0.42, "style": "slate_stone", "trim": "stone"},
					{"min": Vector2(-4.20, -4.40), "max": Vector2(4.70, -2.80), "top_y": 7.20, "thick": 0.42, "style": "slate_stone", "trim": "stone"},
					{"min": Vector2(4.00, -7.80), "max": Vector2(8.80, -6.60), "top_y": 7.20, "thick": 0.42, "style": "slate_stone", "trim": "stone"},
					{"min": Vector2(4.00, -6.60), "max": Vector2(4.70, -2.00), "top_y": 7.20, "thick": 0.42, "style": "slate_stone", "trim": "stone"},
					{"min": Vector2(8.40, -6.60), "max": Vector2(8.80, -2.00), "top_y": 7.20, "thick": 0.42, "style": "slate_stone", "trim": "stone"},
					{"min": Vector2(-8.80, -2.80), "max": Vector2(4.70, 7.80), "top_y": 7.20, "thick": 0.42, "style": "slate_stone", "trim": "stone"},
					{"min": Vector2(4.70, -2.00), "max": Vector2(8.80, 7.80), "top_y": 7.20, "thick": 0.42, "style": "slate_stone", "trim": "stone"},
				],
				"section_border": {"min": Vector2(-8.80, -7.80), "max": Vector2(8.80, 7.80), "y": 7.20, "style": "stone"},
				"rugs": [
					{"center": Vector2(0.0, 2.20), "size": Vector2(4.20, 4.20), "border": "#D7A94A", "fill": "#304C78", "y": 7.20},
				],
				"railings": [
					# Lift Shaft Rails (North & West closed, East & South open)
					{"p0": Vector2(-7.40, -6.00), "p1": Vector2(-4.20, -6.00), "y": 7.20, "h": 0.86},
					{"p0": Vector2(-7.40, -6.00), "p1": Vector2(-7.40, -2.80), "y": 7.20, "h": 0.86},
					# Gear Shaft Overlook Rails
					{"p0": Vector2(-3.80, -7.80), "p1": Vector2(-3.80, -4.40), "y": 7.20, "h": 0.86},
					{"p0": Vector2(-3.80, -4.40), "p1": Vector2(4.00, -4.40), "y": 7.20, "h": 0.86},
					{"p0": Vector2(4.00, -7.80), "p1": Vector2(4.00, -4.40), "y": 7.20, "h": 0.86},
					# 2F->3F Stair Cutout Rails (open at South z=-2.00)
					{"p0": Vector2(4.70, -6.60), "p1": Vector2(4.70, -2.00), "y": 7.20, "h": 0.86},
					{"p0": Vector2(4.70, -6.60), "p1": Vector2(8.40, -6.60), "y": 7.20, "h": 0.86},
				],
				"wall_segments": [
					{"p0": Vector2(8.80, 7.80), "p1": Vector2(-8.80, 7.80), "outward": Vector2(0.0, 1.0), "base_y": 7.20, "wall_h": 3.00, "style": "sandstone_timber", "windows": [
						{"u": 3.60, "y0": 0.90, "w": 2.40, "h": 1.65},
						{"u": 8.80, "y0": 0.90, "w": 2.40, "h": 1.65},
						{"u": 14.00, "y0": 0.90, "w": 2.40, "h": 1.65},
					]},
					{"p0": Vector2(-8.80, 7.80), "p1": Vector2(-8.80, -7.80), "outward": Vector2(-1.0, 0.0), "base_y": 7.20, "wall_h": 3.00, "style": "sandstone_timber", "windows": [
						{"u": 3.80, "y0": 0.90, "w": 2.20, "h": 1.65},
						{"u": 11.80, "y0": 0.90, "w": 2.20, "h": 1.65},
					]},
					{"p0": Vector2(-8.80, -7.80), "p1": Vector2(8.80, -7.80), "outward": Vector2(0.0, -1.0), "base_y": 7.20, "wall_h": 3.00, "style": "sandstone_timber", "windows": [
						{"u": 8.80, "y0": 0.90, "w": 3.20, "h": 1.65},
					]},
					{"p0": Vector2(8.80, -7.80), "p1": Vector2(8.80, 7.80), "outward": Vector2(1.0, 0.0), "base_y": 7.20, "wall_h": 3.00, "style": "sandstone_timber", "windows": [
						{"u": 3.80, "y0": 0.90, "w": 2.20, "h": 1.65},
						{"u": 11.80, "y0": 0.90, "w": 2.20, "h": 1.65},
					]},
				],
				"furniture": [
					{"id": "int_millstone_gear_vox", "pos": Vector3(-2.60, 7.20, 4.40), "yaw": 0.0},
					{"id": "bench_vox", "pos": Vector3(2.40, 7.20, 5.60), "yaw": 180.0},
				],
				"chests": [
					{"id": "chest_manor_belfry_3f", "title": "城主秘藏宝箱", "pos": Vector3(-6.40, 7.20, 5.60), "yaw": 135.0, "reward_gold": 250, "reward_item_id": "wind_elixir", "reward_item_name": "晨风圣露", "reward_item_count": 1},
				],
				"seats": [
					{"id": "belfry_bench_3f", "label": "[F] 坐下眺望", "pos": Vector3(2.40, 7.20, 4.85), "facing_yaw_deg": 180.0},
				],
				"custom_features": ["clocktower_belfry_bell_3f"],
				"lights": [
					{"name": "ClockBelfryGoldLight3F", "pos": Vector3(0.0, 9.70, 1.40), "color": Color("#FFD984"), "energy": 2.25, "range": 10.0},
					{"name": "ClockBelfryRimLight3F", "pos": Vector3(-3.60, 9.40, 3.80), "color": Color("#FFE6B2"), "energy": 1.90, "range": 9.8},
				],
				"inspect_points": [
					{"id": "clocktower_belfry_3f", "title": "三楼高空报时鸣钟眺望室", "pos": Vector3(0.0, 7.20, 2.80), "desc": "硕大的金色报时风铃钟悬于三楼高空，俯瞰齿轮机芯井与城主秘藏宝箱。"},
				],
			},
		],
		"zone_targets": [
			{"zone_label": "1F 官邸迎宾政厅", "pos_local": Vector3(0.0, 0.0, 3.40)},
			{"zone_label": "2F 红木书房与齿轮机芯", "pos_local": Vector3(0.0, 3.60, -1.80)},
			{"zone_label": "3F 高空报时鸣钟室", "pos_local": Vector3(0.0, 7.20, 2.80)},
		],
		"stair_climb_waypoints": [
			Vector3(0.0, 0.0, 5.30),
			Vector3(4.00, 0.0, 5.50),
			Vector3(5.60, 0.0, 5.50),
			Vector3(5.60, 0.0, 4.60),
			Vector3(5.60, 1.80, 1.90),
			Vector3(5.60, 1.80, 1.00),
			Vector3(7.40, 1.80, 1.00),
			Vector3(7.40, 1.80, 1.90),
			Vector3(7.40, 3.60, 4.60),
			Vector3(7.40, 3.60, 5.80),
			Vector3(3.80, 3.60, 5.80),
			Vector3(3.80, 3.60, -0.80),
			Vector3(7.40, 3.60, -0.80),
			Vector3(7.40, 3.60, -2.00),
			Vector3(7.40, 5.40, -4.70),
			Vector3(7.40, 5.40, -5.60),
			Vector3(5.60, 5.40, -5.60),
			Vector3(5.60, 5.40, -4.70),
			Vector3(5.60, 7.20, -2.00),
			Vector3(5.60, 7.20, 0.00),
		],
		"explore_waypoints": [
			Vector3(0.0, 0.0, 5.30),
			Vector3(0.0, 0.0, 3.40),
			Vector3(-1.80, 0.0, 2.20),
			Vector3(-4.20, 0.0, -1.20),
			Vector3(-3.60, 0.0, -4.40),
			Vector3(-5.80, 0.0, -4.40),
			Vector3(-3.60, 0.0, -4.40),
			Vector3(-4.20, 0.0, -1.20),
			Vector3(-1.60, 0.0, 4.80),
			Vector3(4.00, 0.0, 5.50),
			Vector3(5.60, 0.0, 5.50),
			Vector3(5.60, 0.0, 4.60),
			Vector3(5.60, 1.80, 1.90),
			Vector3(5.60, 1.80, 1.00),
			Vector3(7.40, 1.80, 1.00),
			Vector3(7.40, 1.80, 1.90),
			Vector3(7.40, 3.60, 4.60),
			Vector3(7.40, 3.60, 5.80),
			Vector3(3.80, 3.60, 5.80),
			Vector3(3.80, 3.60, -0.80),
			Vector3(0.0, 3.60, -1.80),
			Vector3(-2.20, 3.60, 0.20),
			Vector3(0.0, 3.60, -1.80),
			Vector3(3.80, 3.60, -0.80),
			Vector3(7.40, 3.60, -0.80),
			Vector3(7.40, 3.60, -2.00),
			Vector3(7.40, 5.40, -4.70),
			Vector3(7.40, 5.40, -5.60),
			Vector3(5.60, 5.40, -5.60),
			Vector3(5.60, 5.40, -4.70),
			Vector3(5.60, 7.20, -2.00),
			Vector3(5.60, 7.20, 1.20),
			Vector3(0.0, 7.20, 2.80),
			Vector3(-4.20, 7.20, 2.80),
			Vector3(0.0, 7.20, 2.80),
			Vector3(5.60, 7.20, 1.20),
			Vector3(5.60, 7.20, -2.00),
			Vector3(5.60, 5.40, -4.70),
			Vector3(5.60, 5.40, -5.60),
			Vector3(7.40, 5.40, -5.60),
			Vector3(7.40, 5.40, -4.70),
			Vector3(7.40, 3.60, -2.00),
			Vector3(7.40, 3.60, -0.80),
			Vector3(3.80, 3.60, -0.80),
			Vector3(3.80, 3.60, 5.80),
			Vector3(7.40, 3.60, 5.80),
			Vector3(7.40, 3.60, 4.60),
			Vector3(7.40, 1.80, 1.90),
			Vector3(7.40, 1.80, 1.00),
			Vector3(5.60, 1.80, 1.00),
			Vector3(5.60, 1.80, 1.90),
			Vector3(5.60, 0.0, 4.60),
			Vector3(5.60, 0.0, 5.50),
			Vector3(0.0, 0.0, 5.30),
		],
	},
}

static var _shared_sky_glass_mat: Material = null
static var _shared_magic_spark_mesh: BoxMesh = null


func _exit_tree() -> void:
	_shared_sky_glass_mat = null
	_shared_magic_spark_mesh = null

var _assets_by_id: Dictionary = {}
var _proc_boxes: Array[Dictionary] = []
var _proc_prisms: Array[Dictionary] = []
var _cutaway_buckets: Dictionary = {}
var _cutaway_walls: Array[Dictionary] = []
var _built_nodes: Array[Node] = []
var _last_meta: Dictionary = {}
var _animated_rotators: Array[Dictionary] = []
var _magic_world_positions: Array[Vector3] = []
var _magic_local_positions: Array[Vector3] = []
var _interior_lights_info: Array[Dictionary] = []
var _hearth_world_positions: Array[Vector3] = []
var _indoor_chests: Array[Dictionary] = []
var _indoor_levers: Array[Dictionary] = []
var _indoor_seats: Array[Dictionary] = []
var _service_points: Array[Dictionary] = []
var _inspect_points: Array[Dictionary] = []
var _floor_layers: Array[Dictionary] = []
var _named_nodes: Dictionary = {}


static func _get_shared_sky_glass_material() -> Material:
	if _shared_sky_glass_mat == null:
		var sh := load("res://shaders/interior_stained_glass.gdshader") as Shader
		if sh != null:
			var sm := ShaderMaterial.new()
			sm.resource_name = "VoxelSharedStainedGlassMat"
			sm.shader = sh
			_shared_sky_glass_mat = sm
		else:
			var fallback := StandardMaterial3D.new()
			fallback.resource_name = "VoxelSharedWarmMistGlassMat"
			fallback.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			fallback.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
			fallback.cull_mode = BaseMaterial3D.CULL_DISABLED
			fallback.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			fallback.vertex_color_use_as_albedo = true
			fallback.vertex_color_is_srgb = false
			fallback.roughness = 0.12
			fallback.metallic = 0.04
			fallback.metallic_specular = 0.72
			_shared_sky_glass_mat = fallback
	return _shared_sky_glass_mat


static func _get_shared_magic_spark_mesh() -> BoxMesh:
	if _shared_magic_spark_mesh == null:
		_shared_magic_spark_mesh = BoxMesh.new()
		_shared_magic_spark_mesh.size = Vector3(0.048, 0.048, 0.048)
		var mat := StandardMaterial3D.new()
		mat.resource_name = "VoxelMagicSparkMat"
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.vertex_color_use_as_albedo = true
		mat.albedo_color = Color.WHITE
		_shared_magic_spark_mesh.material = mat
	return _shared_magic_spark_mesh


func set_manifest_cache(assets_dict: Dictionary) -> void:
	_assets_by_id = assets_dict.duplicate(true)


func has_interior(interior_id: String) -> bool:
	return ROOM_SPECS.has(interior_id)


func get_interior_ids() -> Array[String]:
	var out: Array[String] = []
	for k in ROOM_SPECS.keys():
		out.append(str(k))
	return out


func get_room_spec(interior_id: String) -> Dictionary:
	if not ROOM_SPECS.has(interior_id):
		return {}
	return (ROOM_SPECS[interior_id] as Dictionary).duplicate(true)


func get_last_meta() -> Dictionary:
	return _last_meta.duplicate(true)


func clear_interior() -> void:
	for bn in _built_nodes:
		if is_instance_valid(bn):
			if bn.get_parent() != null:
				bn.get_parent().remove_child(bn)
			bn.queue_free()
	_built_nodes.clear()
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	_proc_boxes.clear()
	_proc_prisms.clear()
	_cutaway_buckets.clear()
	_cutaway_walls.clear()
	_last_meta.clear()
	_animated_rotators.clear()
	_magic_world_positions.clear()
	_magic_local_positions.clear()
	_interior_lights_info.clear()
	_hearth_world_positions.clear()
	_indoor_chests.clear()
	_indoor_levers.clear()
	_indoor_seats.clear()
	_service_points.clear()
	_inspect_points.clear()
	_floor_layers.clear()
	_named_nodes.clear()


func build_interior(
	room_id: String,
	parent_or_env: Node = null,
	stage_origin: Vector3 = Vector3(0.0, -80.0, 0.0)
) -> Dictionary:
	clear_interior()
	if not ROOM_SPECS.has(room_id):
		push_warning("[VoxelInteriorBuilder] Unknown room_id: " + room_id)
		return {}

	var env_rig: Node = null
	var target_root: Node3D = self
	var resolved_origin := stage_origin

	if parent_or_env != null:
		if parent_or_env.has_method("attach_interior_warm_light"):
			env_rig = parent_or_env
			target_root = self
		elif parent_or_env is Node3D:
			var p3 := parent_or_env as Node3D
			if p3 == self or p3 == get_parent():
				target_root = self
			else:
				target_root = p3
			if p3.is_inside_tree():
				resolved_origin = p3.global_position
			elif p3.position != Vector3.ZERO:
				resolved_origin = p3.position
			elif is_inside_tree():
				resolved_origin = global_position
			else:
				resolved_origin = Vector3.ZERO

	_ensure_manifest_loaded()
	var spec: Dictionary = ROOM_SPECS[room_id] as Dictionary
	var room_sz: Vector2 = spec["size"] as Vector2
	var layers_cfg: Array = spec.get("layers", []) as Array

	var furniture_count := 0
	var gear_count := 0
	var all_indoor_npcs: Array[Dictionary] = []

	# Build multi-floor lift shaft frame & movable platform (manor_clocktower)
	var interactive_lifts := _build_interactive_lifts(spec, target_root, resolved_origin)

	# Build each floor layer strictly isolated inside its own visual_root (floor_root)
	for l_idx in range(layers_cfg.size()):
		var l_cfg := layers_cfg[l_idx] as Dictionary
		var floor_id := str(l_cfg["floor_id"])
		var floor_label := str(l_cfg["label"])
		var y_base := float(l_cfg["y_base"])
		var y_min := float(l_cfg["y_min"])
		var y_max := float(l_cfg["y_max"])

		var floor_root := Node3D.new()
		floor_root.name = "Floor_" + floor_id
		floor_root.position = Vector3.ZERO
		_attach_built(target_root, floor_root)

		var phys_root := StaticBody3D.new()
		phys_root.name = "Walkable_" + floor_id
		phys_root.set_meta("audit_kind", "walkable")
		phys_root.set_meta("audit_semantic", "interior_floor_" + floor_id)
		floor_root.add_child(phys_root)

		var rail_root := StaticBody3D.new()
		rail_root.name = "Obstacles_" + floor_id
		rail_root.set_meta("audit_kind", "obstacle")
		rail_root.set_meta("audit_semantic", "interior_walls_" + floor_id)
		floor_root.add_child(rail_root)

		_proc_boxes.clear()
		_proc_prisms.clear()
		_cutaway_buckets.clear()

		# 1. Floor slabs, 0.42m architectural section border trim, dais, rugs, pools & magic circles
		_build_floor_layer_geometry(l_cfg, spec, phys_root, rail_root, floor_id == "1F")

		# 2. Directional cutaway perimeter walls (with 0.55m base curb + 0.42m section endcaps)
		_build_layer_perimeter_walls(l_cfg, rail_root)

		# 3. Solid interior partition walls & stone/oak arched doorways
		_build_layer_partition_walls(l_cfg, rail_root)

		# 4. Balustrade railings & intermediate stair landings
		for land_v in (l_cfg.get("stair_landings", []) as Array):
			_build_stair_landing_slab(land_v as Dictionary, phys_root)
		for rl_var in (l_cfg.get("railings", []) as Array):
			var rl := rl_var as Dictionary
			_build_open_balustrade_segment(
				rl["p0"] as Vector2, rl["p1"] as Vector2,
				float(rl["y"]), float(rl.get("h", 0.84)),
				Color("#B88450"), Color("#3B261C"), rail_root
			)

		# 5. Exact modular staircases anchored on this floor
		for st_var in (l_cfg.get("stairs", []) as Array):
			var st := st_var as Dictionary
			_build_exact_modular_interior_stair(
				st["p_bottom"] as Vector3,
				st["p_top"] as Vector3,
				float(st.get("width", 1.80)),
				float(st.get("step_rise", 0.20)),
				phys_root,
				rail_root,
				str(st.get("style", "stone_oak")),
				bool(st.get("guard_left", true)),
				bool(st.get("guard_right", true)),
				bool(st.get("solid_under", false))
			)

		# 6. Lift shaft visual corner posts on this floor (if manor_clocktower)
		if not interactive_lifts.is_empty():
			_build_lift_shaft_frame_for_floor(interactive_lifts[0], y_base, 3.18, rail_root)

		# 7. Furniture GLBs in this floor_root
		var furn_root := Node3D.new()
		furn_root.name = "Furniture_" + floor_id
		floor_root.add_child(furn_root)
		var furn_list: Array = l_cfg.get("furniture", []) as Array
		for fi in range(furn_list.size()):
			var fspec := furn_list[fi] as Dictionary
			var aid := str(fspec["id"])
			var fpos: Vector3 = fspec["pos"] as Vector3
			var fyaw := float(fspec.get("yaw", 0.0))
			var rot_z := float(fspec.get("rot_z", 0.0))
			var is_hub_centered := bool(fspec.get("hub_centered", false)) or aid == "int_clockwork_gear_vox"

			var inst := _instantiate_asset_glb(aid, "%s_%s_%d" % [floor_id, aid, fi], fpos, fyaw, rot_z, is_hub_centered, furn_root, true)
			if inst != null:
				furniture_count += 1

			if fspec.has("axle_to_wall_z"):
				_build_gear_axle_mount(fpos, float(fspec["axle_to_wall_z"]))

			if fspec.has("rotate_speed_deg") and inst != null:
				_animated_rotators.append({
					"node": inst,
					"axis": fspec.get("rotate_axis", Vector3.BACK) as Vector3,
					"speed_deg": float(fspec["rotate_speed_deg"]),
					"group_tag": str(fspec.get("gear_group", "")),
				})
				gear_count += 1

			if bool(fspec.get("has_fire", false)):
				var f_local := _resolve_fire_local_pos(aid)
				var f_room := fpos + f_local.rotated(Vector3.UP, deg_to_rad(fyaw))
				var f_world := resolved_origin + f_room
				_hearth_world_positions.append(f_world)
				_spawn_hearth_sparks(f_room, floor_root, "HearthSparks_%s_%d" % [floor_id, fi])
				if env_rig != null and env_rig.has_method("attach_interior_hearth_fire"):
					env_rig.call(
						"attach_interior_hearth_fire",
						f_world,
						"HearthFire_%s_%s_%d" % [room_id, floor_id, fi],
						fspec.get("fire_color", Color("#FF7A28")) as Color,
						float(fspec.get("fire_energy", 1.60)),
						8.5
					)

			if bool(fspec.get("has_local_magic", false)):
				var m_local := _resolve_magic_local_pos(aid)
				var m_room := fpos + m_local.rotated(Vector3.UP, deg_to_rad(fyaw))
				_spawn_magic_particles(m_room, floor_root, "MagicLocal_%s_%d" % [floor_id, fi])

		# 8. Custom hero features, chests, levers, seats, service markers
		_build_custom_floor_features(l_cfg, floor_id, y_base, floor_root, rail_root, resolved_origin)
		_build_floor_chests(l_cfg.get("chests", []) as Array, floor_id, y_base, floor_root, resolved_origin)
		_build_floor_levers(l_cfg.get("levers", []) as Array, floor_id, y_base, floor_root, resolved_origin)
		_register_floor_seats(l_cfg.get("seats", []) as Array, floor_id, y_base, floor_root, resolved_origin)
		_register_floor_services(l_cfg.get("service_points", []) as Array, floor_id, y_base, floor_root, resolved_origin)

		for ip_var in (l_cfg.get("inspect_points", []) as Array):
			var ipd := ip_var as Dictionary
			var ip_local := ipd["pos"] as Vector3
			_inspect_points.append({
				"id": str(ipd["id"]),
				"title": str(ipd["title"]),
				"description": str(ipd["desc"]),
				"floor_id": floor_id,
				"floor_y": y_base,
				"local_pos": ip_local,
				"world_pos": resolved_origin + ip_local,
			})

		# 9. Flush floor shell batch & floor cutaway walls into floor_root
		_flush_floor_shell("FloorShell_" + floor_id, floor_root)
		var layer_cutaways := _flush_floor_cutaway_walls(floor_id, floor_root)
		for cw_entry in layer_cutaways:
			_cutaway_walls.append(cw_entry)

		# 10. <= 2 Non-Shadowing Warm OmniLight3Ds inside floor_root
		var layer_lights := _setup_floor_lights(room_id, floor_id, l_cfg.get("lights", []) as Array, floor_root, resolved_origin)

		# 11. Grounded Indoor NPCs inside floor_root
		var npcs_root := Node3D.new()
		npcs_root.name = "NPCs_" + floor_id
		floor_root.add_child(npcs_root)
		var layer_npcs := _spawn_indoor_npcs(l_cfg.get("indoor_npcs", []) as Array, floor_id, y_base, npcs_root, resolved_origin)
		var layer_npc_nodes: Array[Node3D] = []
		for np_d in layer_npcs:
			all_indoor_npcs.append(np_d)
			var nn := np_d.get("node", null) as Node3D
			if nn != null:
				layer_npc_nodes.append(nn)

		_floor_layers.append({
			"floor_id": floor_id,
			"label": floor_label,
			"y_base": y_base,
			"y_min": y_min,
			"y_max": y_max,
			"visual_root": floor_root,
			"npc_nodes": layer_npc_nodes,
			"cutaway_walls": layer_cutaways,
			"lights": layer_lights,
		})

	# Link levers to target nodes (crypt gate / clocktower gears & beacon light)
	_wire_lever_links(room_id)

	# 12. Return Contracts
	var spawn_local: Vector3 = spec["spawn_local_pos"] as Vector3
	var exit_local: Vector3 = spec["exit_local_pos"] as Vector3
	var cam_focus_local: Vector3 = spec.get("cam_focus_local", Vector3(0.0, 0.90, 0.0)) as Vector3
	var rec_cam_dist := clampf(float(spec.get("recommended_cam_dist", 16.5)), 14.5, 17.5)

	var zone_targets: Array[Dictionary] = []
	var floor_targets: Array[Dictionary] = []
	var highest_y := 0.0
	for zt_var in (spec.get("zone_targets", []) as Array):
		var ztd := zt_var as Dictionary
		var pos_loc: Vector3 = ztd["pos_local"] as Vector3
		var lbl := str(ztd.get("zone_label", ztd.get("floor_label", "")))
		highest_y = maxf(highest_y, pos_loc.y)
		var entry := {
			"zone_label": lbl,
			"floor_label": lbl,
			"pos_local": pos_loc,
			"pos_world": resolved_origin + pos_loc,
		}
		zone_targets.append(entry)
		floor_targets.append(entry.duplicate())

	var explore_waypoints: Array[Vector3] = []
	var explore_waypoints_world: Array[Vector3] = []
	for wp_var in (spec.get("explore_waypoints", []) as Array):
		var wpv := wp_var as Vector3
		explore_waypoints.append(wpv)
		explore_waypoints_world.append(resolved_origin + wpv)

	var stair_wps: Array[Vector3] = []
	var stair_wps_world: Array[Vector3] = []
	for sw_var in (spec.get("stair_climb_waypoints", spec.get("explore_waypoints", [])) as Array):
		var swv := sw_var as Vector3
		stair_wps.append(swv)
		stair_wps_world.append(resolved_origin + swv)

	var ceil_h := float(spec.get("ceiling_height_m", 6.8))
	var archetype := str(spec.get("archetype", "functional_interior"))
	var has_stairs := bool(spec.get("has_stairs", true))
	var has_upper := bool(spec.get("has_upper_floor", true))
	var env_cfg: Dictionary = (spec.get("env_cfg", {}) as Dictionary).duplicate(true)
	env_cfg["use_warm_mist_backdrop"] = true
	env_cfg["bg_color"] = WARM_MIST_BG_COLOR
	env_cfg["use_sky_windows"] = false

	var room_info := {
		"id": room_id,
		"interior_id": room_id,
		"title": str(spec["title"]),
		"display_name": str(spec["title"]),
		"archetype": archetype,
		"floors": float(spec["floors"]),
		"story_count": int(spec.get("story_count", _floor_layers.size())),
		"ceiling_height_m": ceil_h,
		"wall_h": ceil_h,
		"use_sky_windows": false,
		"use_warm_mist_backdrop": true,
		"bg_color": WARM_MIST_BG_COLOR,
		"env_cfg": env_cfg.duplicate(true),
		"size": room_sz,
		"spawn_local_pos": spawn_local,
		"exit_local_pos": exit_local,
		"cam_focus_local": cam_focus_local,
		"recommended_cam_dist": rec_cam_dist,
		"floor_layers": _floor_layers.duplicate(),
		"indoor_chests": _indoor_chests.duplicate(),
		"indoor_levers": _indoor_levers.duplicate(),
		"indoor_seats": _indoor_seats.duplicate(),
		"service_points": _service_points.duplicate(),
		"interactive_lifts": interactive_lifts.duplicate(),
		"cutaway_walls": _cutaway_walls.duplicate(),
		"animated_rotators": _animated_rotators.duplicate(),
		"magic_world_positions": _magic_world_positions.duplicate(),
		"inspect_points": _inspect_points.duplicate(),
		"indoor_npcs": all_indoor_npcs.duplicate(),
		"floor_targets": floor_targets,
		"zone_targets": zone_targets,
		"explore_waypoints": explore_waypoints,
		"explore_waypoints_world": explore_waypoints_world,
		"stair_climb_waypoints": stair_wps,
		"stair_climb_waypoints_world": stair_wps_world,
		"stair_waypoints_local": stair_wps,
		"stair_waypoints_world": stair_wps_world,
		"interior_lights": _interior_lights_info.duplicate(true),
		"has_upper_floor": has_upper,
		"has_stairs": has_stairs,
		"upper_floor_y": highest_y,
		"upper_floor_world_y": resolved_origin.y + highest_y,
		"floor_layer_count": _floor_layers.size(),
		"cutaway_wall_count": _cutaway_walls.size(),
		"chest_count": _indoor_chests.size(),
		"lever_count": _indoor_levers.size(),
		"seat_count": _indoor_seats.size(),
		"service_point_count": _service_points.size(),
		"furniture_count": furniture_count,
		"gear_count": gear_count,
		"rotator_count": _animated_rotators.size(),
		"inspect_count": _inspect_points.size(),
		"hearth_count": _hearth_world_positions.size(),
		"magic_count": _magic_world_positions.size(),
		"npc_count": all_indoor_npcs.size(),
	}

	_last_meta = {
		"id": room_id,
		"interior_id": room_id,
		"title": str(spec["title"]),
		"display_name": str(spec["title"]),
		"archetype": archetype,
		"size": room_sz,
		"wall_h": ceil_h,
		"ceiling_height_m": ceil_h,
		"use_sky_windows": false,
		"use_warm_mist_backdrop": true,
		"bg_color": WARM_MIST_BG_COLOR,
		"floor_sfx": str(spec.get("floor_sfx", "wood")),
		"env_cfg": env_cfg,
		"spawn_local_pos": spawn_local,
		"spawn_world_pos": resolved_origin + spawn_local,
		"spawn_yaw_rad": PI,
		"exit_local_pos": exit_local,
		"exit_world_pos": resolved_origin + exit_local,
		"cam_focus_local": cam_focus_local,
		"cam_focus_world": resolved_origin + cam_focus_local,
		"cam_distance": rec_cam_dist,
		"recommended_cam_dist": rec_cam_dist,
		"floor_layers": _floor_layers.duplicate(),
		"indoor_chests": _indoor_chests.duplicate(),
		"indoor_levers": _indoor_levers.duplicate(),
		"indoor_seats": _indoor_seats.duplicate(),
		"service_points": _service_points.duplicate(),
		"cutaway_walls": _cutaway_walls.duplicate(),
		"interactive_lifts": interactive_lifts,
		"furniture_count": furniture_count,
		"inspect_points": _inspect_points.duplicate(),
		"hearth_world_positions": _hearth_world_positions.duplicate(),
		"magic_local_positions": _magic_local_positions.duplicate(),
		"magic_world_positions": _magic_world_positions.duplicate(),
		"animated_rotators": _animated_rotators.duplicate(),
		"indoor_npcs": all_indoor_npcs,
		"zone_targets": zone_targets,
		"floor_targets": floor_targets,
		"explore_waypoints": explore_waypoints,
		"explore_waypoints_world": explore_waypoints_world,
		"stair_climb_waypoints": stair_wps,
		"stair_climb_waypoints_world": stair_wps_world,
		"upper_floor_y": highest_y,
		"room_info": room_info,
	}
	return _last_meta


func _attach_built(target_root: Node3D, node: Node) -> void:
	target_root.add_child(node)
	_built_nodes.append(node)


# ---------------------------------------------------------------------------
# 1. Floor Layer Slabs, 0.42m Section Borders, Dais & Rugs
# ---------------------------------------------------------------------------
func _build_floor_layer_geometry(
	l_cfg: Dictionary,
	spec: Dictionary,
	phys_root: StaticBody3D,
	rail_root: StaticBody3D,
	is_entry_floor: bool
) -> void:
	for sl_var in (l_cfg.get("floor_slabs", []) as Array):
		_build_disjoint_floor_slab(sl_var as Dictionary, phys_root)

	if l_cfg.has("section_border"):
		_build_section_border_frame(l_cfg["section_border"] as Dictionary)

	for mc_var in (l_cfg.get("magic_circles", []) as Array):
		var mc := mc_var as Dictionary
		_build_inlaid_magic_circle(mc.get("center", Vector2.ZERO) as Vector2, float(mc.get("radius", 2.0)), float(mc.get("y", 0.0)))

	for wp_var in (l_cfg.get("water_pools", []) as Array):
		_build_water_pool(wp_var as Dictionary, rail_root)

	for dais_var in (l_cfg.get("dais_platforms", []) as Array):
		_build_floor_dais_platform(dais_var as Dictionary, phys_root)

	for rg_var in (l_cfg.get("rugs", []) as Array):
		var rgd := rg_var as Dictionary
		var rs: Vector2 = rgd["size"] as Vector2
		if rs.x <= 0.1 or rs.y <= 0.1:
			continue
		var rc: Vector2 = rgd["center"] as Vector2
		var ry := float(rgd.get("y", 0.0))
		_queue_box(Vector3(rs.x, 0.010, rs.y), Vector3(rc.x, ry + 0.006, rc.y), Color(str(rgd.get("border", "#D7A94A"))))
		_queue_box(Vector3(maxf(0.4, rs.x - 0.24), 0.008, maxf(0.4, rs.y - 0.24)), Vector3(rc.x, ry + 0.015, rc.y), Color(str(rgd.get("fill", "#8E312B"))))

	if is_entry_floor:
		var exit_pos: Vector3 = spec.get("exit_local_pos", Vector3(0.0, 0.0, 6.0)) as Vector3
		_queue_box(Vector3(1.68, 0.018, 0.78), Vector3(exit_pos.x, exit_pos.y + 0.010, exit_pos.z), Color("#643F27"))
		_queue_box(Vector3(1.48, 0.012, 0.62), Vector3(exit_pos.x, exit_pos.y + 0.025, exit_pos.z), Color("#D7A94A"))
		_queue_box(Vector3(1.18, 0.008, 0.42), Vector3(exit_pos.x, exit_pos.y + 0.035, exit_pos.z), Color("#E6BD5A"))
		_queue_box(Vector3(0.76, 0.006, 0.22), Vector3(exit_pos.x, exit_pos.y + 0.042, exit_pos.z), Color("#F8DFC9"))


func _build_disjoint_floor_slab(sl: Dictionary, phys_root: StaticBody3D) -> void:
	var mn: Vector2 = sl["min"] as Vector2
	var mx: Vector2 = sl["max"] as Vector2
	var top_y := float(sl.get("top_y", 0.0))
	var thick := float(sl.get("thick", SECTION_TRIM_M))
	var style := str(sl.get("style", "warm_oak"))
	var trim_style := str(sl.get("trim", "walnut"))
	var sz_x := mx.x - mn.x
	var sz_z := mx.y - mn.y
	if sz_x <= 0.05 or sz_z <= 0.05:
		return
	var cx := (mn.x + mx.x) * 0.5
	var cz := (mn.y + mx.y) * 0.5

	var body_col := SECTION_WALNUT_COL if trim_style == "walnut" else SECTION_STONE_COL
	var body_h := maxf(0.10, thick - 0.08)
	_queue_box(Vector3(sz_x, body_h, sz_z), Vector3(cx, top_y - 0.08 - body_h * 0.5, cz), body_col)
	_add_col_box(phys_root, Vector3(sz_x, thick, sz_z), Vector3(cx, top_y - thick * 0.5, cz))

	if style in ["slate_stone", "chapel_marble", "crypt_mosaic"]:
		var cols := maxi(2, roundi(sz_x / 1.05))
		var rows := maxi(2, roundi(sz_z / 1.05))
		var cw := sz_x / float(cols)
		var cd := sz_z / float(rows)
		var pal: Array[Color] = [Color("#7A6A5A"), Color("#9B8C7B"), Color("#627082")]
		if style == "chapel_marble":
			pal = [Color("#C8BA9E"), Color("#B6A68A"), Color("#A59376")]
		elif style == "crypt_mosaic":
			pal = [Color("#36465C"), Color("#4D5E74"), Color("#9B8E7B")]
		for r in range(rows):
			for c in range(cols):
				var tx := mn.x + (float(c) + 0.5) * cw
				var tz := mn.y + (float(r) + 0.5) * cd
				_queue_box(Vector3(cw, 0.08, cd), Vector3(tx, top_y - 0.04, tz), pal[(r + c * 2) % pal.size()])
	else:
		var pal: Array[Color] = [Color("#A87544"), Color("#8F643D"), Color("#7E512E")]
		if style == "manor_parquet":
			pal = [Color("#A67446"), Color("#845632"), Color("#B48C5E")]
		var n_planks := maxi(4, roundi(sz_x / 0.28))
		var pw := sz_x / float(n_planks)
		for pi in range(n_planks):
			var px := mn.x + (float(pi) + 0.5) * pw
			var segs := maxi(2, roundi(sz_z / 1.4))
			var sd := sz_z / float(segs)
			for si in range(segs):
				var pz := mn.y + (float(si) + 0.5) * sd
				_queue_box(Vector3(pw, 0.08, sd), Vector3(px, top_y - 0.04, pz), pal[(pi * 3 + si) % pal.size()])


func _build_section_border_frame(sb: Dictionary) -> void:
	## 0.42m architectural cross-section plinth trim around outer slab boundary (zero green border!)
	var mn: Vector2 = sb["min"] as Vector2
	var mx: Vector2 = sb["max"] as Vector2
	var top_y := float(sb.get("y", 0.0))
	var style := str(sb.get("style", "walnut"))
	var t := SECTION_TRIM_M
	var col_main := SECTION_WALNUT_COL if style == "walnut" else SECTION_STONE_COL
	var col_bevel := SECTION_WALNUT_TRIM if style == "walnut" else SECTION_STONE_TRIM
	var y_mid := top_y - t * 0.5
	var full_w := (mx.x - mn.x) + t * 2.0
	var inner_d := mx.y - mn.y
	var cx := (mn.x + mx.x) * 0.5
	var cz := (mn.y + mx.y) * 0.5

	# North & South 0.42m outer section bands
	_queue_box(Vector3(full_w, t, t), Vector3(cx, y_mid, mn.y - t * 0.5), col_main)
	_queue_box(Vector3(full_w, t, t), Vector3(cx, y_mid, mx.y + t * 0.5), col_main)
	# West & East 0.42m outer section bands
	_queue_box(Vector3(t, t, inner_d), Vector3(mn.x - t * 0.5, y_mid, cz), col_main)
	_queue_box(Vector3(t, t, inner_d), Vector3(mx.x + t * 0.5, y_mid, cz), col_main)
	# Crisp bottom chamfer trim line
	_queue_box(Vector3(full_w + 0.04, 0.06, t + 0.04), Vector3(cx, top_y - t + 0.03, mn.y - t * 0.5), col_bevel)
	_queue_box(Vector3(full_w + 0.04, 0.06, t + 0.04), Vector3(cx, top_y - t + 0.03, mx.y + t * 0.5), col_bevel)
	_queue_box(Vector3(t + 0.04, 0.06, inner_d), Vector3(mn.x - t * 0.5, top_y - t + 0.03, cz), col_bevel)
	_queue_box(Vector3(t + 0.04, 0.06, inner_d), Vector3(mx.x + t * 0.5, top_y - t + 0.03, cz), col_bevel)


func _build_stair_landing_slab(ld: Dictionary, phys_root: StaticBody3D) -> void:
	var mn: Vector2 = ld["min"] as Vector2
	var mx: Vector2 = ld["max"] as Vector2
	var top_y := float(ld["top_y"])
	var thick := float(ld.get("thick", 0.24))
	var style := str(ld.get("style", "oak_walnut"))
	var sz_x := mx.x - mn.x
	var sz_z := mx.y - mn.y
	var cx := (mn.x + mx.x) * 0.5
	var cz := (mn.y + mx.y) * 0.5
	var top_col := Color("#C8B18E") if style == "stone_oak" else Color("#B88450")
	var base_col := SECTION_STONE_COL if style == "iron_oak" else SECTION_WALNUT_COL
	_queue_box(Vector3(sz_x, thick - 0.06, sz_z), Vector3(cx, top_y - 0.06 - (thick - 0.06) * 0.5, cz), base_col)
	_queue_box(Vector3(sz_x, 0.06, sz_z), Vector3(cx, top_y - 0.03, cz), top_col)
	_add_col_box(phys_root, Vector3(sz_x, thick, sz_z), Vector3(cx, top_y - thick * 0.5, cz))


func _build_inlaid_magic_circle(center: Vector2, radius: float, y: float) -> void:
	var cx := center.x
	var cz := center.y
	for i in range(24):
		var ang := (float(i) / 24.0) * TAU
		var px := cx + cos(ang) * radius
		var pz := cz + sin(ang) * radius
		var col := Color("#D7A94A") if (i % 3 == 0) else Color("#304C78")
		_queue_box_rot(Vector3(0.32, 0.012, 0.16), Vector3(px, y + 0.006, pz), Vector3(0.0, rad_to_deg(-ang) + 90.0, 0.0), col)
	var r_in := radius * 0.64
	for j in range(16):
		var ang2 := (float(j) / 16.0) * TAU
		var px2 := cx + cos(ang2) * r_in
		var pz2 := cz + sin(ang2) * r_in
		var col2 := Color("#7AD8D3") if (j % 2 == 0) else Color("#3FA89A")
		_queue_box_rot(Vector3(0.28, 0.014, 0.13), Vector3(px2, y + 0.008, pz2), Vector3(0.0, rad_to_deg(-ang2) + 90.0, 0.0), col2)
	for k in range(2):
		var yaw_deg := float(k) * 45.0
		var side := radius * 1.32
		var half := side * 0.5
		var thick := 0.09
		var col_star := Color("#D7A94A") if k == 0 else Color("#7AD8D3")
		var b_y := y + 0.012 + float(k) * 0.004
		var rot := Vector3(0.0, yaw_deg, 0.0)
		var r_rad := deg_to_rad(yaw_deg)
		for s_dir in [-1.0, 1.0]:
			var off_z := Vector3(0.0, 0.0, float(s_dir) * half).rotated(Vector3.UP, r_rad)
			_queue_box_rot(Vector3(side, 0.008, thick), Vector3(cx, b_y, cz) + off_z, rot, col_star)
			var off_x := Vector3(float(s_dir) * half, 0.0, 0.0).rotated(Vector3.UP, r_rad)
			_queue_box_rot(Vector3(thick, 0.008, side - thick * 2.0), Vector3(cx, b_y, cz) + off_x, rot, col_star)


func _build_water_pool(wp: Dictionary, rail_root: StaticBody3D) -> void:
	var c: Vector3 = wp["center"] as Vector3
	var sz: Vector2 = wp["size"] as Vector2
	var rim_h := float(wp.get("rim_h", 0.44))
	var w_col := wp.get("col", Color("#5C98C9")) as Color
	var hw := sz.x * 0.5
	var hd := sz.y * 0.5
	var rt := 0.20
	_queue_box(Vector3(sz.x, rim_h, rt), Vector3(c.x, c.y + rim_h * 0.5, c.z - hd + rt * 0.5), Color("#616E7E"))
	_queue_box(Vector3(sz.x, rim_h, rt), Vector3(c.x, c.y + rim_h * 0.5, c.z + hd - rt * 0.5), Color("#616E7E"))
	_queue_box(Vector3(rt, rim_h, sz.y - rt * 2.0), Vector3(c.x - hw + rt * 0.5, c.y + rim_h * 0.5, c.z), Color("#4A5462"))
	_queue_box(Vector3(rt, rim_h, sz.y - rt * 2.0), Vector3(c.x + hw - rt * 0.5, c.y + rim_h * 0.5, c.z), Color("#4A5462"))
	_queue_box(Vector3(sz.x - rt * 2.0, rim_h - 0.10, sz.y - rt * 2.0), Vector3(c.x, c.y + (rim_h - 0.10) * 0.5, c.z), w_col)
	_add_col_box(rail_root, Vector3(sz.x, rim_h + 0.40, sz.y), Vector3(c.x, c.y + (rim_h + 0.40) * 0.5, c.z))


func _build_floor_dais_platform(dais: Dictionary, phys_root: StaticBody3D) -> void:
	var mn: Vector2 = dais["min"] as Vector2
	var mx: Vector2 = dais["max"] as Vector2
	var top_y := float(dais.get("top_y", 0.48))
	var style := str(dais.get("style", "marble"))
	var sz_x := mx.x - mn.x
	var sz_z := mx.y - mn.y
	var cx := (mn.x + mx.x) * 0.5
	var cz := (mn.y + mx.y) * 0.5
	var base_col := Color("#8F5E36") if style == "oak" else Color("#C8B18E")
	var trim_col := Color("#B88450") if style == "oak" else Color("#E6DAC2")

	_queue_box(Vector3(sz_x, maxf(0.06, top_y - 0.06), sz_z), Vector3(cx, (top_y - 0.06) * 0.5, cz), base_col)
	_queue_box(Vector3(sz_x + 0.04, 0.06, sz_z + 0.04), Vector3(cx, top_y - 0.03, cz), trim_col)
	_add_col_box(phys_root, Vector3(sz_x, top_y, sz_z), Vector3(cx, top_y * 0.5, cz))

	var s_run := float(dais.get("stair_run", 1.20))
	var steps := maxi(3, roundi(top_y / 0.12))
	var step_h := top_y / float(steps)
	var tread_run := s_run / float(steps)
	var sr: Vector2 = dais["stair_range"] as Vector2
	var sw := sr.y - sr.x
	var scx := (sr.x + sr.y) * 0.5
	for si in range(steps):
		var sh := top_y - float(si) * step_h
		var sz_c := mx.y + (float(si) + 0.5) * tread_run
		_queue_box(Vector3(sw, sh, tread_run), Vector3(scx, sh * 0.5, sz_c), trim_col if si % 2 == 0 else base_col)
	_add_smooth_ramp_z_col(phys_root, sr.x, sr.y, mx.y + s_run + 0.04, 0.0, mx.y, top_y, mx.y - 0.25)


# ---------------------------------------------------------------------------
# 2. Directional Cutaway Perimeter Walls (0.42m Section Caps + Permanent Collision)
# ---------------------------------------------------------------------------
func _build_layer_perimeter_walls(l_cfg: Dictionary, rail_root: StaticBody3D) -> void:
	for ws_var in (l_cfg.get("wall_segments", []) as Array):
		var ws := ws_var as Dictionary
		_build_single_perimeter_wall_segment(
			ws["p0"] as Vector2,
			ws["p1"] as Vector2,
			(ws["outward"] as Vector2).normalized(),
			float(ws.get("base_y", 0.0)),
			float(ws.get("wall_h", 3.18)),
			str(ws.get("style", "oak_warm")),
			ws.get("windows", []) as Array,
			bool(ws.get("has_door", false)),
			float(ws.get("door_u", -1.0)),
			rail_root
		)


func _build_single_perimeter_wall_segment(
	p0: Vector2,
	p1: Vector2,
	outward: Vector2,
	base_y: float,
	wall_h: float,
	style_key: String,
	windows: Array,
	has_door: bool,
	door_u_center: float,
	rail_root: StaticBody3D
) -> void:
	var seg_vec := p1 - p0
	var full_len := seg_vec.length()
	if full_len < 0.25:
		return
	var tan2 := seg_vec / full_len
	var out2 := outward.normalized()
	var out3 := Vector3(out2.x, 0.0, out2.y)
	var wt := WALL_THICKNESS
	var pal: Dictionary = WALL_STYLE_COLORS.get(style_key, WALL_STYLE_COLORS["oak_warm"]) as Dictionary
	var lower_col: Color = pal["lower"] as Color
	var rail_col: Color = pal["rail"] as Color
	var upper_col: Color = pal["upper"] as Color
	var beam_col: Color = pal["beam"] as Color
	var cap_col: Color = pal["cap"] as Color

	var mid_p2 := p0.lerp(p1, 0.5) + out2 * (wt * 0.5)
	var yaw_deg := rad_to_deg(atan2(-tan2.y, tan2.x))

	# 1. Permanent FULL-HEIGHT collision along this perimeter wall
	var col_h := maxf(2.75, wall_h)
	_add_col_box(rail_root, Vector3(full_len + wt * 2.0, col_h, wt), Vector3(mid_p2.x, base_y + col_h * 0.5, mid_p2.y), Vector3(0.0, yaw_deg, 0.0))

	# 2. Permanent 0.55m Base Curb + 0.42m Section Corner Endcaps (always visible!)
	var curb_h := minf(CURB_HEIGHT_M, wall_h * 0.55)
	var curb_top := base_y + curb_h
	_queue_box_rot(Vector3(full_len, curb_h, wt), Vector3(mid_p2.x, base_y + curb_h * 0.5, mid_p2.y), Vector3(0.0, yaw_deg, 0.0), lower_col)
	# Corner masonry/walnut 0.42m section post at p0 corner
	var corner_p := p0 + out2 * (wt * 0.5) - tan2 * (wt * 0.5)
	_queue_box_rot(Vector3(wt, curb_h + 0.06, wt), Vector3(corner_p.x, base_y + (curb_h + 0.06) * 0.5, corner_p.y), Vector3(0.0, yaw_deg, 0.0), cap_col)

	var door_u0 := (door_u_center if door_u_center >= 0.0 else full_len * 0.5) - 1.32
	var door_u1 := (door_u_center if door_u_center >= 0.0 else full_len * 0.5) + 1.32
	if not has_door:
		_queue_box_rot(Vector3(full_len, 0.06, wt + 0.04), Vector3(mid_p2.x, curb_top - 0.03, mid_p2.y), Vector3(0.0, yaw_deg, 0.0), cap_col)
	else:
		if door_u0 > 0.15:
			var lp := p0 + tan2 * (door_u0 * 0.5) + out2 * (wt * 0.5)
			_queue_box_rot(Vector3(door_u0, 0.06, wt + 0.04), Vector3(lp.x, curb_top - 0.03, lp.y), Vector3(0.0, yaw_deg, 0.0), cap_col)
		if full_len - door_u1 > 0.15:
			var rp := p0 + tan2 * ((door_u1 + full_len) * 0.5) + out2 * (wt * 0.5)
			_queue_box_rot(Vector3(full_len - door_u1, 0.06, wt + 0.04), Vector3(rp.x, curb_top - 0.03, rp.y), Vector3(0.0, yaw_deg, 0.0), cap_col)

	# 3. Upper Cutaway Wall Geometry bucketed by outward direction
	var top_y := base_y + wall_h
	if top_y <= curb_top + 0.05:
		return
	var eave_bot := top_y - 0.22
	var wainscot_top := minf(eave_bot - 0.10, maxf(curb_top + 0.30, base_y + 0.98))
	var bucket_key := _get_cutaway_bucket_key(out2)

	var u_cuts: Array[float] = [0.0, full_len]
	var y_cuts: Array[float] = [curb_top, wainscot_top, eave_bot, top_y]
	var door_h := base_y + 2.75

	if has_door:
		u_cuts.append(clampf(door_u0, 0.15, full_len - 0.45))
		u_cuts.append(clampf(door_u1, 0.45, full_len - 0.15))
		y_cuts.append(minf(door_h, eave_bot - 0.05))

	var win_rects: Array[Dictionary] = []
	for wv in windows:
		var wd := wv as Dictionary
		var wc := float(wd.get("u", full_len * 0.5))
		var ww := float(wd.get("w", 1.50))
		var wy0 := clampf(base_y + float(wd.get("y0", 1.05)), curb_top + 0.12, eave_bot - 0.35)
		var wy1 := clampf(wy0 + float(wd.get("h", 1.55)), wy0 + 0.35, eave_bot - 0.08)
		var wu0 := clampf(wc - ww * 0.5, 0.20, full_len - 0.20)
		var wu1 := clampf(wc + ww * 0.5, wu0 + 0.30, full_len - 0.20)
		if has_door and wu1 > door_u0 - 0.10 and wu0 < door_u1 + 0.10:
			continue
		win_rects.append({"u0": wu0, "u1": wu1, "y0": wy0, "y1": wy1, "stained": bool(wd.get("stained", false))})
		u_cuts.append(wu0)
		u_cuts.append(wu1)
		y_cuts.append(wy0)
		y_cuts.append(wy1)

	var sorted_u := _dedupe_sorted_floats(u_cuts, 0.015)
	var sorted_y := _dedupe_sorted_floats(y_cuts, 0.015)

	for ui in range(sorted_u.size() - 1):
		var u0 := sorted_u[ui]
		var u1 := sorted_u[ui + 1]
		var u_len := u1 - u0
		if u_len <= 0.02:
			continue
		var u_mid := (u0 + u1) * 0.5
		for yi in range(sorted_y.size() - 1):
			var y0 := sorted_y[yi]
			var y1 := sorted_y[yi + 1]
			if y1 - y0 <= 0.02:
				continue
			var y_mid := (y0 + y1) * 0.5
			if has_door and u_mid > door_u0 and u_mid < door_u1 and y_mid < door_h:
				continue
			var in_win := false
			for wr in win_rects:
				if u_mid > float(wr["u0"]) and u_mid < float(wr["u1"]) and y_mid > float(wr["y0"]) and y_mid < float(wr["y1"]):
					in_win = true
					break
			if in_win:
				continue
			var cell_col := upper_col
			if y1 <= wainscot_top + 0.01:
				cell_col = lower_col
			elif y0 >= eave_bot - 0.01:
				cell_col = beam_col
			var cp2 := p0 + tan2 * u_mid + out2 * (wt * 0.5)
			_queue_cutaway_box(bucket_key, out2, Vector3(u_len, y1 - y0, wt), Vector3(cp2.x, y_mid, cp2.y), Vector3(0.0, yaw_deg, 0.0), cell_col)

	# 0.42m architectural top section cap & corner pier inside cutaway bucket
	_queue_cutaway_box(bucket_key, out2, Vector3(wt, top_y - curb_top, wt), Vector3(corner_p.x, (curb_top + top_y) * 0.5, corner_p.y), Vector3(0.0, yaw_deg, 0.0), cap_col)

	for wr in win_rects:
		var wu0 := float(wr["u0"])
		var wu1 := float(wr["u1"])
		var wy0 := float(wr["y0"])
		var wy1 := float(wr["y1"])
		var wuc := (wu0 + wu1) * 0.5
		var ww := wu1 - wu0
		var wh := wy1 - wy0
		var jamb_t := 0.08
		var wp_mid := p0 + tan2 * wuc + out2 * (wt * 0.5)
		var wp_l := p0 + tan2 * (wu0 + jamb_t * 0.5) + out2 * (wt * 0.5)
		var wp_r := p0 + tan2 * (wu1 - jamb_t * 0.5) + out2 * (wt * 0.5)
		_queue_cutaway_box(bucket_key, out2, Vector3(jamb_t, wh, wt + 0.04), Vector3(wp_l.x, (wy0 + wy1) * 0.5, wp_l.y), Vector3(0.0, yaw_deg, 0.0), cap_col)
		_queue_cutaway_box(bucket_key, out2, Vector3(jamb_t, wh, wt + 0.04), Vector3(wp_r.x, (wy0 + wy1) * 0.5, wp_r.y), Vector3(0.0, yaw_deg, 0.0), cap_col)
		_queue_cutaway_box(bucket_key, out2, Vector3(ww, 0.09, wt + 0.04), Vector3(wp_mid.x, wy1 - 0.045, wp_mid.y), Vector3(0.0, yaw_deg, 0.0), cap_col)
		_queue_cutaway_box(bucket_key, out2, Vector3(ww + 0.14, 0.10, wt + 0.10), Vector3(wp_mid.x, wy0 + 0.02, wp_mid.y), Vector3(0.0, yaw_deg, 0.0), rail_col)

		var inner_u0 := wu0 + jamb_t
		var inner_u1 := wu1 - jamb_t
		var inner_y0 := wy0 + 0.07
		var inner_y1 := wy1 - 0.09
		_queue_cutaway_box(bucket_key, out2, Vector3(0.06, inner_y1 - inner_y0, 0.07), Vector3(wp_mid.x, (inner_y0 + inner_y1) * 0.5, wp_mid.y), Vector3(0.0, yaw_deg, 0.0), cap_col)
		_queue_cutaway_box(bucket_key, out2, Vector3(inner_u1 - inner_u0, 0.06, 0.07), Vector3(wp_mid.x, (inner_y0 + inner_y1) * 0.5, wp_mid.y), Vector3(0.0, yaw_deg, 0.0), cap_col)

		var gp0 := p0 + tan2 * inner_u0 + out2 * (wt * 0.5)
		var gp1 := p0 + tan2 * inner_u1 + out2 * (wt * 0.5)
		var glass_col := Color(0.55, 0.72, 0.90, 0.36)
		if bool(wr["stained"]):
			glass_col = Color(0.86, 0.78, 0.62, 0.85)
		_queue_cutaway_glass_quad(bucket_key, Vector3(gp0.x, inner_y0, gp0.y), Vector3(gp1.x, inner_y0, gp1.y), Vector3(gp1.x, inner_y1, gp1.y), Vector3(gp0.x, inner_y1, gp0.y), out3, glass_col)

	if has_door:
		var dc := (door_u0 + door_u1) * 0.5
		var dw := door_u1 - door_u0
		var dp_mid := p0 + tan2 * dc + out2 * (wt * 0.5)
		var frame_t := 0.14
		var d_h_cut := maxf(0.4, door_h - curb_top)
		var d_y_mid := curb_top + d_h_cut * 0.5
		_queue_cutaway_box(bucket_key, out2, Vector3(frame_t, d_h_cut, wt + 0.06), Vector3((p0 + tan2 * (door_u0 + frame_t * 0.5) + out2 * (wt * 0.5)).x, d_y_mid, (p0 + tan2 * (door_u0 + frame_t * 0.5) + out2 * (wt * 0.5)).y), Vector3(0.0, yaw_deg, 0.0), cap_col)
		_queue_cutaway_box(bucket_key, out2, Vector3(frame_t, d_h_cut, wt + 0.06), Vector3((p0 + tan2 * (door_u1 - frame_t * 0.5) + out2 * (wt * 0.5)).x, d_y_mid, (p0 + tan2 * (door_u1 - frame_t * 0.5) + out2 * (wt * 0.5)).y), Vector3(0.0, yaw_deg, 0.0), cap_col)
		_queue_cutaway_box(bucket_key, out2, Vector3(dw, 0.18, wt + 0.08), Vector3(dp_mid.x, door_h - 0.09, dp_mid.y), Vector3(0.0, yaw_deg, 0.0), cap_col)
		var leaf_w := (dw - frame_t * 2.0) * 0.5
		for s_dir in [-1.0, 1.0]:
			var l_u: float = dc + float(s_dir) * (leaf_w * 0.5)
			var lp: Vector2 = p0 + tan2 * l_u + out2 * (wt * 0.55)
			_queue_box_rot(Vector3(leaf_w, curb_h, 0.14), Vector3(lp.x, base_y + curb_h * 0.5, lp.y), Vector3(0.0, yaw_deg, 0.0), beam_col)
			_queue_cutaway_box(bucket_key, out2, Vector3(leaf_w, d_h_cut - 0.18, 0.14), Vector3(lp.x, curb_top + (d_h_cut - 0.18) * 0.5, lp.y), Vector3(0.0, yaw_deg, 0.0), beam_col)
			var hp: Vector2 = p0 + tan2 * (dc + float(s_dir) * 0.16) + out2 * (wt * 0.44)
			_queue_cutaway_box(bucket_key, out2, Vector3(0.08, 0.24, 0.06), Vector3(hp.x, base_y + 1.12, hp.y), Vector3(0.0, yaw_deg, 0.0), Color("#E6BD5A"))


func _get_cutaway_bucket_key(outward: Vector2) -> String:
	var n := outward.normalized()
	var ang := rad_to_deg(atan2(n.y, n.x))
	var oct_idx := posmod(roundi(ang / 45.0), 8)
	const NAMES := ["E", "SE", "S", "SW", "W", "NW", "N", "NE"]
	return NAMES[oct_idx]


func _queue_cutaway_box(bucket_key: String, outward: Vector2, sz: Vector3, pos: Vector3, rot_deg: Vector3, col: Color) -> void:
	if not _cutaway_buckets.has(bucket_key):
		_cutaway_buckets[bucket_key] = {"outward": outward.normalized(), "boxes": [], "glass": []}
	((_cutaway_buckets[bucket_key] as Dictionary)["boxes"] as Array).append({
		"size": sz, "pos": pos, "rot": rot_deg, "col": col,
	})


func _queue_cutaway_glass_quad(bucket_key: String, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, nrm: Vector3, col: Color) -> void:
	if not _cutaway_buckets.has(bucket_key):
		_cutaway_buckets[bucket_key] = {"outward": Vector2(nrm.x, nrm.z).normalized(), "boxes": [], "glass": []}
	((_cutaway_buckets[bucket_key] as Dictionary)["glass"] as Array).append({
		"p0": p0, "p1": p1, "p2": p2, "p3": p3, "nrm": nrm, "col": col,
	})


func _flush_floor_cutaway_walls(floor_id: String, floor_root: Node3D) -> Array[Dictionary]:
	var cw_root := Node3D.new()
	cw_root.name = "InteriorCutawayWalls_" + floor_id
	floor_root.add_child(cw_root)

	var out_list: Array[Dictionary] = []
	for key in _cutaway_buckets.keys():
		var bk := _cutaway_buckets[key] as Dictionary
		var boxes: Array = bk["boxes"] as Array
		var glass: Array = bk["glass"] as Array
		if boxes.is_empty():
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for b in boxes:
			_emit_box_to_st(st, b["size"] as Vector3, b["pos"] as Vector3, b["rot"] as Vector3, (b["col"] as Color).srgb_to_linear())
		var mi := MeshInstance3D.new()
		mi.name = "CutawayWall_%s_%s" % [floor_id, str(key)]
		mi.mesh = st.commit()
		mi.material_override = VoxelTownBuilderScript.get_shared_procedural_vc_material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		cw_root.add_child(mi)

		if not glass.is_empty():
			var st_g := SurfaceTool.new()
			st_g.begin(Mesh.PRIMITIVE_TRIANGLES)
			for gp in glass:
				var gc: Color = gp["col"] as Color
				var lin := Color(gc.srgb_to_linear().r, gc.srgb_to_linear().g, gc.srgb_to_linear().b, gc.a)
				_emit_glass_quad_uv(st_g, gp["p0"] as Vector3, gp["p1"] as Vector3, gp["p2"] as Vector3, gp["p3"] as Vector3, gp["nrm"] as Vector3, lin)
			var g_mi := MeshInstance3D.new()
			g_mi.name = "CutawayGlass_%s_%s" % [floor_id, str(key)]
			g_mi.mesh = st_g.commit()
			g_mi.material_override = _get_shared_sky_glass_material()
			g_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.add_child(g_mi)

		out_list.append({
			"floor_id": floor_id,
			"node": mi,
			"outward_dir": (bk["outward"] as Vector2).normalized(),
		})
	_cutaway_buckets.clear()
	return out_list


# ---------------------------------------------------------------------------
# 3. Solid Partition Walls & Balustrades
# ---------------------------------------------------------------------------
func _build_layer_partition_walls(l_cfg: Dictionary, rail_root: StaticBody3D) -> void:
	for pw_var in (l_cfg.get("partition_walls", []) as Array):
		var pw := pw_var as Dictionary
		var p0: Vector2 = pw["p0"] as Vector2
		var p1: Vector2 = pw["p1"] as Vector2
		var base_y := float(pw.get("base_y", 0.0))
		var h := float(pw.get("h", 1.90))
		var thick := float(pw.get("thick", 0.34))
		var style_key := str(pw.get("style", "oak_warm"))
		var arch_doors: Array = pw.get("arch_doors", []) as Array
		var pal: Dictionary = WALL_STYLE_COLORS.get(style_key, WALL_STYLE_COLORS["oak_warm"]) as Dictionary
		var lower_col: Color = pal["lower"] as Color
		var upper_col: Color = pal["upper"] as Color
		var cap_col: Color = pal["cap"] as Color

		var seg_vec := p1 - p0
		var full_len := seg_vec.length()
		if full_len < 0.20:
			continue
		var tan2 := seg_vec / full_len
		var yaw_deg := rad_to_deg(atan2(-tan2.y, tan2.x))

		var u_cuts: Array[float] = [0.0, full_len]
		var door_spans: Array[Vector2] = []
		for ad_var in arch_doors:
			var ad := ad_var as Dictionary
			var du0 := clampf(float(ad["u0"]), 0.25, full_len - 0.50)
			var du1 := clampf(float(ad["u1"]), du0 + 0.50, full_len - 0.25)
			door_spans.append(Vector2(du0, du1))
			u_cuts.append(du0)
			u_cuts.append(du1)

		var sorted_u := _dedupe_sorted_floats(u_cuts, 0.02)
		for ui in range(sorted_u.size() - 1):
			var u0 := sorted_u[ui]
			var u1 := sorted_u[ui + 1]
			var slen := u1 - u0
			if slen <= 0.04:
				continue
			var umid := (u0 + u1) * 0.5
			var is_door := false
			for ds in door_spans:
				if umid > ds.x and umid < ds.y:
					is_door = true
					break
			if is_door:
				for end_u in [u0 + 0.14, u1 - 0.14]:
					var jp := p0 + tan2 * float(end_u)
					_queue_box_rot(Vector3(0.28, h + 0.24, thick + 0.08), Vector3(jp.x, base_y + (h + 0.24) * 0.5, jp.y), Vector3(0.0, yaw_deg, 0.0), cap_col)
					_queue_box_rot(Vector3(0.34, 0.14, thick + 0.14), Vector3(jp.x, base_y + h + 0.20, jp.y), Vector3(0.0, yaw_deg, 0.0), Color("#D7A94A"))
				continue

			var mid_p := p0 + tan2 * umid
			var low_h := minf(0.85, h * 0.48)
			_queue_box_rot(Vector3(slen, low_h, thick), Vector3(mid_p.x, base_y + low_h * 0.5, mid_p.y), Vector3(0.0, yaw_deg, 0.0), lower_col)
			_queue_box_rot(Vector3(slen, h - low_h - 0.10, thick), Vector3(mid_p.x, base_y + low_h + (h - low_h - 0.10) * 0.5, mid_p.y), Vector3(0.0, yaw_deg, 0.0), upper_col)
			_queue_box_rot(Vector3(slen + 0.04, 0.10, thick + 0.06), Vector3(mid_p.x, base_y + h - 0.05, mid_p.y), Vector3(0.0, yaw_deg, 0.0), cap_col)
			_add_col_box(rail_root, Vector3(slen, maxf(2.20, h), thick), Vector3(mid_p.x, base_y + maxf(2.20, h) * 0.5, mid_p.y), Vector3(0.0, yaw_deg, 0.0))


func _build_open_balustrade_segment(
	p0: Vector2,
	p1: Vector2,
	base_y: float,
	height: float,
	rail_col: Color,
	post_col: Color,
	rail_root: StaticBody3D
) -> void:
	var seg_vec := p1 - p0
	var length := seg_vec.length()
	if length < 0.18:
		return
	var mid := (p0 + p1) * 0.5
	var along_x := absf(seg_vec.x) >= absf(seg_vec.y)

	if along_x:
		_queue_box(Vector3(length, 0.08, 0.10), Vector3(mid.x, base_y + 0.04, mid.y), post_col)
		_queue_box(Vector3(length + 0.04, 0.08, 0.12), Vector3(mid.x, base_y + height - 0.04, mid.y), rail_col)
		_add_col_box(rail_root, Vector3(length, height + 0.35, 0.14), Vector3(mid.x, base_y + (height + 0.35) * 0.5, mid.y))
	else:
		_queue_box(Vector3(0.10, 0.08, length), Vector3(mid.x, base_y + 0.04, mid.y), post_col)
		_queue_box(Vector3(0.12, 0.08, length + 0.04), Vector3(mid.x, base_y + height - 0.04, mid.y), rail_col)
		_add_col_box(rail_root, Vector3(0.14, height + 0.35, length), Vector3(mid.x, base_y + (height + 0.35) * 0.5, mid.y))

	var n_posts := maxi(2, roundi(length / 0.55) + 1)
	for pi in range(n_posts):
		var t := float(pi) / float(maxi(1, n_posts - 1))
		var pt := p0.lerp(p1, t)
		var is_newel := (pi == 0 or pi == n_posts - 1 or pi % 3 == 0)
		var pw := 0.11 if is_newel else 0.06
		var ph := height + 0.04 if is_newel else (height - 0.14)
		_queue_box(Vector3(pw, ph, pw), Vector3(pt.x, base_y + 0.08 + ph * 0.5, pt.y), post_col if is_newel else rail_col)


# ---------------------------------------------------------------------------
# 4. Exact Modular Interior Staircase Generator
# ---------------------------------------------------------------------------
func _build_exact_modular_interior_stair(
	p_bottom: Vector3,
	p_top: Vector3,
	width_m: float,
	step_rise: float,
	phys_root: StaticBody3D,
	rail_root: StaticBody3D,
	style: String = "stone_oak",
	guard_left: bool = true,
	guard_right: bool = true,
	solid_under: bool = false
) -> void:
	var bot := p_bottom
	var top := p_top
	if top.y < bot.y:
		var tmp := bot
		bot = top
		top = tmp

	var dy := top.y - bot.y
	var horiz := Vector2(top.x - bot.x, top.z - bot.z)
	var total_run := horiz.length()
	if dy < 0.05 or total_run < 0.20:
		return

	var steps := maxi(2, roundi(dy / maxf(0.10, step_rise)))
	var actual_rise := dy / float(steps)
	var step_run := total_run / float(steps)
	var dir2 := horiz / total_run
	var right2 := Vector2(-dir2.y, dir2.x)
	var yaw_deg := rad_to_deg(atan2(-dir2.y, dir2.x))

	var riser_col := Color("#968168") if style == "stone_oak" else Color("#2E3440")
	var tread_col := Color("#B59E7E") if style == "stone_oak" else Color("#A87544")
	var stringer_col := Color("#6E655D") if style == "stone_oak" else Color("#3B261C")
	var rail_col := Color("#D7A94A") if style == "iron_oak" else Color("#B88450")
	if style == "oak_walnut":
		riser_col = Color("#5D3A24")
		tread_col = Color("#C29260")
		stringer_col = Color("#3B261C")
		rail_col = Color("#B88450")

	var tread_t := 0.055
	for s in range(steps):
		var u_mid := (float(s) + 0.5) * step_run
		var y_top := bot.y + float(s + 1) * actual_rise
		var p2 := Vector2(bot.x, bot.z) + dir2 * u_mid
		var y_bot := bot.y if solid_under else maxf(bot.y, y_top - actual_rise - 0.14)
		var body_h := maxf(0.06, (y_top - tread_t) - y_bot)
		var b_col := riser_col if (s % 2 == 0) else stringer_col
		var t_col := tread_col if (s % 2 == 0) else tread_col.darkened(0.06)

		_queue_box_rot(Vector3(step_run + 0.03, body_h, width_m - 0.02), Vector3(p2.x, y_bot + body_h * 0.5, p2.y), Vector3(0.0, yaw_deg, 0.0), b_col)
		_queue_box_rot(Vector3(step_run + 0.03, tread_t, width_m), Vector3(p2.x, y_top - tread_t * 0.5, p2.y), Vector3(0.0, yaw_deg, 0.0), t_col)

	var fwd3 := Vector3(dir2.x, 0.0, dir2.y)
	var right3 := Vector3(right2.x, 0.0, right2.y)
	var slope_vec := (fwd3 * total_run + Vector3.UP * dy).normalized()
	var slope_up := right3.cross(slope_vec).normalized()
	var slope_basis := Basis(slope_vec, slope_up, right3)
	var slope_len := sqrt(total_run * total_run + dy * dy)
	var stringer_w := 0.14

	for side_val in [-1.0, 1.0]:
		var side := float(side_val)
		var side_off := right2 * (side * (width_m * 0.5 + stringer_w * 0.5))
		var mid_s := (bot + top) * 0.5 + Vector3(side_off.x, 0.0, side_off.y) - slope_up * 0.08
		_queue_prism(Vector3(slope_len + 0.08, 0.22, stringer_w), mid_s, slope_basis, stringer_col)

		if not solid_under:
			for u_t in [0.10, 0.50, 0.90]:
				var t := float(u_t)
				var col_top_y := bot.y + t * dy - 0.08
				var col_h := maxf(0.16, col_top_y - bot.y)
				var cp2 := Vector2(bot.x, bot.z) + dir2 * (t * total_run) + side_off
				_queue_box_rot(Vector3(0.16, col_h, 0.16), Vector3(cp2.x, bot.y + col_h * 0.5, cp2.y), Vector3(0.0, yaw_deg, 0.0), stringer_col)

		var want_guard := (side < 0.0 and guard_left) or (side > 0.0 and guard_right)
		if want_guard:
			var n_posts := maxi(3, roundi(total_run / 0.85) + 1)
			for pi in range(n_posts):
				var t := float(pi) / float(maxi(1, n_posts - 1))
				var y_p := bot.y + t * dy
				var pp := Vector2(bot.x, bot.z) + dir2 * (t * total_run) + side_off
				var post_h := 0.84
				_queue_box_rot(Vector3(0.10, post_h, 0.10), Vector3(pp.x, y_p + post_h * 0.5, pp.y), Vector3(0.0, yaw_deg, 0.0), stringer_col)
			var rail_mid := (bot + top) * 0.5 + Vector3(side_off.x, 0.84, side_off.y)
			_queue_prism(Vector3(slope_len + 0.10, 0.08, 0.14), rail_mid, slope_basis, rail_col)
			# Vertical-ended guardrail prism strictly bounded within [bot, top] in XZ so ends never protrude
			var rail_c0 := bot + Vector3(side_off.x, 0.0, side_off.y)
			var rail_c1 := top + Vector3(side_off.x, 0.0, side_off.y)
			var rail_hw := right3 * 0.08
			var rail_pts := PackedVector3Array([
				rail_c0 - rail_hw + Vector3(0.0, 0.02, 0.0),
				rail_c0 + rail_hw + Vector3(0.0, 0.02, 0.0),
				rail_c0 - rail_hw + Vector3(0.0, 1.25, 0.0),
				rail_c0 + rail_hw + Vector3(0.0, 1.25, 0.0),
				rail_c1 - rail_hw + Vector3(0.0, 0.02, 0.0),
				rail_c1 + rail_hw + Vector3(0.0, 0.02, 0.0),
				rail_c1 - rail_hw + Vector3(0.0, 1.25, 0.0),
				rail_c1 + rail_hw + Vector3(0.0, 1.25, 0.0),
			])
			var rail_shp := ConvexPolygonShape3D.new()
			rail_shp.points = rail_pts
			var rail_cs := CollisionShape3D.new()
			rail_cs.shape = rail_shp
			rail_root.add_child(rail_cs)

	# Seamless ConvexPolygonShape3D walkable ramp strictly connecting bot (u=0) -> top (u=total_run)
	var hw := width_m * 0.5
	var ramp_pts := PackedVector3Array([
		bot - right3 * hw,
		bot + right3 * hw,
		bot - right3 * hw + Vector3(0.0, -0.18, 0.0),
		bot + right3 * hw + Vector3(0.0, -0.18, 0.0),
		top - right3 * hw,
		top + right3 * hw,
		top - right3 * hw + Vector3(0.0, -0.18, 0.0),
		top + right3 * hw + Vector3(0.0, -0.18, 0.0),
	])
	var shp := ConvexPolygonShape3D.new()
	shp.points = ramp_pts
	var cs := CollisionShape3D.new()
	cs.shape = shp
	phys_root.add_child(cs)


# ---------------------------------------------------------------------------
# 5. Interactive Lifts, Chests, Levers, Seats, Service Points & Custom Features
# ---------------------------------------------------------------------------
func _build_interactive_lifts(spec: Dictionary, target_root: Node3D, resolved_origin: Vector3) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for l_var in (spec.get("interactive_lifts", []) as Array):
		var ld := l_var as Dictionary
		var bot_l: Vector3 = ld["pad_bottom_local"] as Vector3
		var top_l: Vector3 = ld["pad_top_local"] as Vector3
		var stops_raw: Array = ld.get("stops_y", [bot_l.y, top_l.y]) as Array
		var stops_y: Array[float] = []
		var stops_local: Array[Vector3] = []
		var stops_world: Array[Vector3] = []
		for sy_v in stops_raw:
			var sy := float(sy_v)
			stops_y.append(sy)
			var sl := Vector3(bot_l.x, sy, bot_l.z)
			stops_local.append(sl)
			stops_world.append(resolved_origin + sl)

		var plat := Node3D.new()
		plat.name = "LiftPlatform_" + str(ld["id"])
		plat.position = bot_l
		_attach_built(target_root, plat)

		var plat_boxes: Array[Dictionary] = [
			{"size": Vector3(2.50, 0.16, 2.50), "pos": Vector3(0.0, -0.08, 0.0), "rot": Vector3.ZERO, "col": Color("#B88450")},
			{"size": Vector3(2.64, 0.10, 2.64), "pos": Vector3(0.0, -0.19, 0.0), "rot": Vector3.ZERO, "col": Color("#4A5462")},
			{"size": Vector3(1.60, 0.02, 1.60), "pos": Vector3(0.0, 0.01, 0.0), "rot": Vector3.ZERO, "col": Color("#7AD8D3")},
		]
		_commit_boxes_to_node(plat, "LiftDeckMesh", plat_boxes)

		var sb := StaticBody3D.new()
		sb.name = "LiftDeckCol"
		sb.set_meta("audit_kind", "walkable")
		sb.set_meta("audit_semantic", "interactive_lift_deck")
		_add_col_box(sb, Vector3(2.54, 0.24, 2.54), Vector3(0.0, -0.12, 0.0))
		plat.add_child(sb)

		out.append({
			"id": str(ld["id"]),
			"title": str(ld["title"]),
			"stops_y": stops_y,
			"stops_local": stops_local,
			"stops_world": stops_world,
			"pos_local": bot_l,
			"world_pos": resolved_origin + bot_l,
			"pad_bottom_local": bot_l,
			"pad_top_local": top_l,
			"pad_bottom_world": resolved_origin + bot_l,
			"pad_top_world": resolved_origin + top_l,
			"trigger_radius": float(ld.get("trigger_radius", 1.65)),
			"platform_node": plat,
		})
	return out


func _build_lift_shaft_frame_for_floor(lift_info: Dictionary, y_base: float, height: float, _rail_root: StaticBody3D) -> void:
	var c: Vector3 = lift_info["pad_bottom_local"] as Vector3
	var hw := 1.48
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var px := c.x + float(sx) * hw
			var pz := c.z + float(sz) * hw
			_queue_box(Vector3(0.16, height, 0.16), Vector3(px, y_base + height * 0.5, pz), Color("#4A5462"))
			_queue_box(Vector3(0.22, 0.14, 0.22), Vector3(px, y_base + 0.07, pz), Color("#D7A94A"))


func _build_floor_chests(
	chests_cfg: Array,
	floor_id: String,
	y_base: float,
	floor_root: Node3D,
	resolved_origin: Vector3
) -> void:
	for i in range(chests_cfg.size()):
		var cd := chests_cfg[i] as Dictionary
		var cid := str(cd["id"])
		var title := str(cd["title"])
		var pos: Vector3 = cd["pos"] as Vector3
		var yaw := float(cd.get("yaw", 0.0))

		var chest_root := Node3D.new()
		chest_root.name = "Chest_" + cid
		chest_root.position = pos
		chest_root.rotation_degrees = Vector3(0.0, yaw, 0.0)
		floor_root.add_child(chest_root)

		var body_boxes: Array[Dictionary] = [
			{"size": Vector3(0.84, 0.36, 0.56), "pos": Vector3(0.0, 0.18, 0.0), "rot": Vector3.ZERO, "col": Color("#5C341E")},
			{"size": Vector3(0.88, 0.08, 0.60), "pos": Vector3(0.0, 0.04, 0.0), "rot": Vector3.ZERO, "col": Color("#D7A94A")},
			{"size": Vector3(0.10, 0.36, 0.60), "pos": Vector3(-0.34, 0.18, 0.0), "rot": Vector3.ZERO, "col": Color("#D7A94A")},
			{"size": Vector3(0.10, 0.36, 0.60), "pos": Vector3(0.34, 0.18, 0.0), "rot": Vector3.ZERO, "col": Color("#D7A94A")},
			{"size": Vector3(0.18, 0.18, 0.08), "pos": Vector3(0.0, 0.32, 0.28), "rot": Vector3.ZERO, "col": Color("#F2C96B")},
		]
		_commit_boxes_to_node(chest_root, "ChestBody", body_boxes)

		var lid_pivot := Node3D.new()
		lid_pivot.name = "LidPivot"
		lid_pivot.position = Vector3(0.0, 0.36, -0.28)
		chest_root.add_child(lid_pivot)
		var lid_boxes: Array[Dictionary] = [
			{"size": Vector3(0.86, 0.18, 0.58), "pos": Vector3(0.0, 0.09, 0.28), "rot": Vector3.ZERO, "col": Color("#754226")},
			{"size": Vector3(0.76, 0.08, 0.48), "pos": Vector3(0.0, 0.20, 0.28), "rot": Vector3.ZERO, "col": Color("#8A5130")},
			{"size": Vector3(0.10, 0.22, 0.60), "pos": Vector3(-0.34, 0.11, 0.28), "rot": Vector3.ZERO, "col": Color("#D7A94A")},
			{"size": Vector3(0.10, 0.22, 0.60), "pos": Vector3(0.34, 0.11, 0.28), "rot": Vector3.ZERO, "col": Color("#D7A94A")},
		]
		_commit_boxes_to_node(lid_pivot, "ChestLid", lid_boxes)

		var sb := StaticBody3D.new()
		sb.name = "ChestCol"
		sb.set_meta("audit_kind", "obstacle")
		sb.set_meta("audit_semantic", "indoor_chest")
		_add_col_box(sb, Vector3(0.90, 0.72, 0.64), Vector3(0.0, 0.36, 0.0))
		chest_root.add_child(sb)

		_indoor_chests.append({
			"id": cid,
			"title": title,
			"floor_id": floor_id,
			"floor_y": y_base,
			"pos_local": pos,
			"world_pos": resolved_origin + pos,
			"reward_gold": int(cd.get("reward_gold", 100)),
			"reward_item_id": str(cd.get("reward_item_id", "herb")),
			"reward_item_name": str(cd.get("reward_item_name", "治疗草药")),
			"reward_item_count": int(cd.get("reward_item_count", 1)),
			"requires_lever": str(cd.get("requires_lever", "")),
			"chest_node": chest_root,
			"lid_node": lid_pivot,
			"collider_rid": sb.get_rid(),
		})


func _build_floor_levers(
	levers_cfg: Array,
	floor_id: String,
	y_base: float,
	floor_root: Node3D,
	resolved_origin: Vector3
) -> void:
	for ld_v in levers_cfg:
		var ld := ld_v as Dictionary
		var lid := str(ld["id"])
		var label := str(ld.get("label", "[F] 拉动机关"))
		var pos: Vector3 = ld["pos"] as Vector3
		var yaw := float(ld.get("yaw", 0.0))

		var lever_root := Node3D.new()
		lever_root.name = "Lever_" + lid
		lever_root.position = pos
		lever_root.rotation_degrees = Vector3(0.0, yaw, 0.0)
		floor_root.add_child(lever_root)

		_commit_boxes_to_node(lever_root, "LeverPedestal", [
			{"size": Vector3(0.56, 0.24, 0.56), "pos": Vector3(0.0, 0.12, 0.0), "rot": Vector3.ZERO, "col": Color("#4A5462")},
			{"size": Vector3(0.42, 0.44, 0.42), "pos": Vector3(0.0, 0.46, 0.0), "rot": Vector3.ZERO, "col": Color("#616E7E")},
			{"size": Vector3(0.24, 0.14, 0.28), "pos": Vector3(0.0, 0.72, 0.0), "rot": Vector3.ZERO, "col": Color("#D7A94A")},
		])

		var handle_pivot := Node3D.new()
		handle_pivot.name = "HandlePivot"
		handle_pivot.position = Vector3(0.0, 0.74, 0.0)
		handle_pivot.rotation_degrees = Vector3(-28.0, 0.0, 0.0)
		lever_root.add_child(handle_pivot)
		_commit_boxes_to_node(handle_pivot, "LeverArm", [
			{"size": Vector3(0.08, 0.62, 0.08), "pos": Vector3(0.0, 0.30, 0.0), "rot": Vector3.ZERO, "col": Color("#5D3A24")},
			{"size": Vector3(0.18, 0.18, 0.18), "pos": Vector3(0.0, 0.64, 0.0), "rot": Vector3.ZERO, "col": Color("#7AD8D3")},
		])

		var sb := StaticBody3D.new()
		sb.name = "LeverCol"
		sb.set_meta("audit_kind", "obstacle")
		sb.set_meta("audit_semantic", "indoor_lever")
		_add_col_box(sb, Vector3(0.58, 1.10, 0.58), Vector3(0.0, 0.55, 0.0))
		lever_root.add_child(sb)

		_indoor_levers.append({
			"id": lid,
			"label": label,
			"floor_id": floor_id,
			"floor_y": y_base,
			"pos_local": pos,
			"world_pos": resolved_origin + pos,
			"handle_node": handle_pivot,
			"linked_nodes": [],
			"collider_rid": sb.get_rid(),
		})


func _register_floor_seats(
	seats_cfg: Array,
	floor_id: String,
	y_base: float,
	floor_root: Node3D,
	resolved_origin: Vector3
) -> void:
	for sd_v in seats_cfg:
		var sd := sd_v as Dictionary
		var sid := str(sd["id"])
		var label := str(sd.get("label", "[F] 坐下休息"))
		var pos: Vector3 = sd["pos"] as Vector3
		var yaw := float(sd.get("facing_yaw_deg", 0.0))

		var marker := Node3D.new()
		marker.name = "Seat_" + sid
		marker.position = pos
		marker.rotation_degrees = Vector3(0.0, yaw, 0.0)
		floor_root.add_child(marker)

		_indoor_seats.append({
			"id": sid,
			"label": label,
			"floor_id": floor_id,
			"floor_y": y_base,
			"pos_local": pos,
			"world_pos": resolved_origin + pos,
			"sit_pos": resolved_origin + pos,
			"sit_local_pos": pos,
			"sit_world_pos": resolved_origin + pos,
			"facing_yaw_deg": yaw,
			"seat_node": marker,
		})


func _register_floor_services(
	svcs_cfg: Array,
	floor_id: String,
	y_base: float,
	floor_root: Node3D,
	resolved_origin: Vector3
) -> void:
	for sv_v in svcs_cfg:
		var sv := sv_v as Dictionary
		var pos: Vector3 = sv["pos"] as Vector3
		var marker := Node3D.new()
		marker.name = "Service_" + str(sv["id"])
		marker.position = pos
		floor_root.add_child(marker)

		# Subtle golden floor medallion beneath service counter point
		_queue_box(Vector3(0.92, 0.014, 0.92), Vector3(pos.x, pos.y + 0.008, pos.z), Color("#D7A94A"))
		_queue_box(Vector3(0.68, 0.010, 0.68), Vector3(pos.x, pos.y + 0.016, pos.z), Color("#F2C96B"))

		_service_points.append({
			"id": str(sv["id"]),
			"service_type": str(sv["service_type"]),
			"label": str(sv["label"]),
			"floor_id": floor_id,
			"floor_y": y_base,
			"pos_local": pos,
			"world_pos": resolved_origin + pos,
			"trigger_radius": float(sv.get("radius", 2.25)),
		})


func _build_custom_floor_features(
	l_cfg: Dictionary,
	_floor_id: String,
	_y_base: float,
	floor_root: Node3D,
	rail_root: StaticBody3D,
	resolved_origin: Vector3
) -> void:
	var features: Array = l_cfg.get("custom_features", []) as Array

	if "alchemy_lab_orrery_rings" in features:
		var arm_center := Vector3(-1.40, 5.85, -0.60)
		var ring_specs := [
			{"r": 0.96, "axis": Vector3(0.25, 1.0, 0.15).normalized(), "speed": 22.0, "col": Color("#D7A94A")},
			{"r": 0.72, "axis": Vector3(-0.35, 0.85, 0.40).normalized(), "speed": -28.0, "col": Color("#E6BD5A")},
			{"r": 0.48, "axis": Vector3(0.0, 1.0, 0.0), "speed": 20.0, "col": Color("#7AD8D3")},
		]
		for ri in range(ring_specs.size()):
			var rs := ring_specs[ri] as Dictionary
			var r_node := _make_rotator_node("AlchemyLabRing_%d" % ri, arm_center, floor_root)
			var rad := float(rs["r"])
			var boxes: Array[Dictionary] = []
			for si in range(12):
				var ang := (float(si) / 12.0) * TAU
				boxes.append({
					"size": Vector3(rad * 0.50, 0.09, 0.09),
					"pos": Vector3(cos(ang) * rad, 0.0, sin(ang) * rad),
					"rot": Vector3(0.0, rad_to_deg(-ang) + 90.0, 0.0),
					"col": rs["col"] as Color,
				})
			_commit_boxes_to_node(r_node, "RingMesh_%d" % ri, boxes)
			_animated_rotators.append({"node": r_node, "axis": rs["axis"] as Vector3, "speed_deg": float(rs["speed"]), "group_tag": "alchemy_orrery"})

		var crys_node := _make_rotator_node("AlchemyLabCrystal", arm_center, floor_root)
		_commit_boxes_to_node(crys_node, "CrystalMesh", [
			{"size": Vector3(0.24, 0.64, 0.24), "pos": Vector3.ZERO, "rot": Vector3(0.0, 45.0, 0.0), "col": Color("#7AD8D3")},
		])
		_animated_rotators.append({"node": crys_node, "axis": Vector3.UP, "speed_deg": 28.0, "group_tag": "alchemy_orrery"})

	if "tavern_cellar_vault_ribs" in features:
		for rz in [-4.00, 0.00, 4.00]:
			_queue_box(Vector3(0.28, 2.50, 0.34), Vector3(-3.84, -1.95, float(rz)), Color("#7A6A5A"))
			_queue_box(Vector3(0.28, 2.50, 0.34), Vector3(8.64, -1.95, float(rz)), Color("#7A6A5A"))

	if "tavern_dining_chairs_1f" in features:
		var chairs := [
			{"pos": Vector3(-3.45, 0.0, -1.80), "yaw": -90.0},
			{"pos": Vector3(-3.45, 0.0, 2.00), "yaw": -90.0},
			{"pos": Vector3(-6.15, 0.0, -1.80), "yaw": 90.0},
			{"pos": Vector3(-6.15, 0.0, 2.00), "yaw": 90.0},
		]
		for ch in chairs:
			var cp: Vector3 = ch["pos"] as Vector3
			var cyaw := float(ch["yaw"])
			var cyaw_r := deg_to_rad(cyaw)
			var rot_d := Vector3(0.0, cyaw, 0.0)
			# Multi-part wooden dining chair (4 legs + beveled oak seat + backrest)
			_queue_box_rot(Vector3(0.42, 0.06, 0.40), cp + Vector3(0.0, 0.39, 0.0), rot_d, Color("#8A5834"))
			for lx in [-0.15, 0.15]:
				for lz in [-0.14, 0.14]:
					var leg_off := Vector3(lx, 0.18, lz).rotated(Vector3.UP, cyaw_r)
					_queue_box_rot(Vector3(0.06, 0.36, 0.06), cp + leg_off, rot_d, Color("#5A361F"))
			var back_off := Vector3(0.0, 0.62, -0.16).rotated(Vector3.UP, cyaw_r)
			_queue_box_rot(Vector3(0.42, 0.42, 0.06), cp + back_off, rot_d, Color("#6E4528"))

	if "cathedral_crypt_sanctum" in features:
		# Ancestral Sarcophagus
		var sar_p := Vector3(0.0, -3.20, -4.80)
		_queue_box(Vector3(1.80, 0.22, 1.05), sar_p + Vector3(0.0, 0.11, 0.0), Color("#616E7E"))
		_queue_box(Vector3(1.52, 0.44, 0.82), sar_p + Vector3(0.0, 0.44, 0.0), Color("#C8B18E"))
		_queue_box(Vector3(1.62, 0.16, 0.90), sar_p + Vector3(0.0, 0.74, 0.0), Color("#DECBB0"))
		_queue_box(Vector3(0.40, 0.10, 0.56), sar_p + Vector3(0.0, 0.86, 0.0), Color("#D7A94A"))
		_add_col_box(rail_root, Vector3(1.82, 1.10, 1.08), sar_p + Vector3(0.0, 0.55, 0.0))

		# 4 Cyan Crystal Pillars (magic_world_positions!)
		var crystal_pts: Array[Vector3] = [
			Vector3(-3.70, -3.20, -5.80),
			Vector3(4.20, -3.20, -6.45),
			Vector3(-3.70, -3.20, 1.20),
			Vector3(3.70, -3.20, 1.20),
		]
		for ci in range(crystal_pts.size()):
			var cp := crystal_pts[ci]
			_queue_box(Vector3(0.54, 0.22, 0.54), cp + Vector3(0.0, 0.11, 0.0), Color("#4A5462"))
			_queue_box(Vector3(0.32, 1.60, 0.32), cp + Vector3(0.0, 1.02, 0.0), Color("#4E8EC4"))
			_queue_box_rot(Vector3(0.26, 0.52, 0.26), cp + Vector3(0.0, 1.98, 0.0), Vector3(0.0, 45.0, 0.0), Color("#7CB8F2"))
			_add_col_box(rail_root, Vector3(0.56, 2.25, 0.56), cp + Vector3(0.0, 1.125, 0.0))
			var mp_loc := cp + Vector3(0.0, 2.05, 0.0)
			_magic_local_positions.append(mp_loc)
			_magic_world_positions.append(resolved_origin + mp_loc)
			_spawn_magic_particles(mp_loc, floor_root, "CryptCrystalMotes_%d" % ci)

		# Sanctuary Alcove Wall & Movable Iron/Gold Gate (linked to cathedral_crypt_lever!)
		_queue_box(Vector3(0.24, 2.40, 2.75), Vector3(2.10, -2.00, -5.825), Color("#616E7E"))
		_add_col_box(rail_root, Vector3(0.28, 2.40, 2.75), Vector3(2.10, -2.00, -5.825))
		var gate_node := Node3D.new()
		gate_node.name = "CryptSanctuaryGate"
		gate_node.position = Vector3(3.45, -3.20, -4.45)
		floor_root.add_child(gate_node)
		var gate_boxes: Array[Dictionary] = [
			{"size": Vector3(2.50, 0.14, 0.16), "pos": Vector3(0.0, 2.15, 0.0), "rot": Vector3.ZERO, "col": Color("#D7A94A")},
			{"size": Vector3(2.50, 0.12, 0.16), "pos": Vector3(0.0, 0.15, 0.0), "rot": Vector3.ZERO, "col": Color("#4A5462")},
		]
		for bi in range(6):
			var bx := -1.00 + float(bi) * 0.40
			gate_boxes.append({"size": Vector3(0.10, 2.10, 0.10), "pos": Vector3(bx, 1.15, 0.0), "rot": Vector3.ZERO, "col": Color("#2E3440")})
		_commit_boxes_to_node(gate_node, "GateBarsMesh", gate_boxes)
		var gate_sb := StaticBody3D.new()
		gate_sb.name = "GateCol"
		gate_sb.set_meta("audit_kind", "obstacle")
		gate_sb.set_meta("audit_semantic", "lever_gate")
		_add_col_box(gate_sb, Vector3(2.56, 2.30, 0.24), Vector3(0.0, 1.15, 0.0))
		gate_node.add_child(gate_sb)
		_named_nodes["CryptSanctuaryGate"] = gate_node

		# Floating Sanctuary Halo Wheel
		var halo_pos := Vector3(0.0, -0.75, -4.40)
		var halo_root := _make_rotator_node("CathedralCryptHaloWheel", halo_pos, floor_root)
		var halo_boxes: Array[Dictionary] = []
		for i in range(12):
			var ang := (float(i) / 12.0) * TAU
			halo_boxes.append({
				"size": Vector3(0.30, 0.14, 0.12),
				"pos": Vector3(cos(ang) * 0.90, 0.0, sin(ang) * 0.90),
				"rot": Vector3(0.0, rad_to_deg(-ang) + 90.0, 0.0),
				"col": Color("#D7A94A") if (i % 2 == 0) else Color("#7AD8D3"),
			})
		halo_boxes.append({"size": Vector3(1.65, 0.12, 0.12), "pos": Vector3.ZERO, "rot": Vector3.ZERO, "col": Color("#E6BD5A")})
		halo_boxes.append({"size": Vector3(0.12, 0.12, 1.65), "pos": Vector3.ZERO, "rot": Vector3.ZERO, "col": Color("#E6BD5A")})
		_commit_boxes_to_node(halo_root, "HaloMesh", halo_boxes)
		_animated_rotators.append({"node": halo_root, "axis": Vector3.UP, "speed_deg": 18.0, "group_tag": "cathedral_halo"})

	if "manor_clock_hands_2f" in features:
		var clk_face := Vector3(2.40, 5.45, 5.20)
		var hand_node := _make_rotator_node("ManorClockHands", clk_face, floor_root)
		_commit_boxes_to_node(hand_node, "ClockHandMesh", [
			{"size": Vector3(0.06, 0.34, 0.04), "pos": Vector3(0.0, 0.13, 0.0), "rot": Vector3.ZERO, "col": Color("#D7A94A")},
			{"size": Vector3(0.14, 0.14, 0.06), "pos": Vector3.ZERO, "rot": Vector3.ZERO, "col": Color("#E6BD5A")},
		])
		_animated_rotators.append({"node": hand_node, "axis": Vector3.BACK, "speed_deg": -24.0, "group_tag": "clock_hands"})

	if "clocktower_belfry_bell_3f" in features:
		var belfry_pos := Vector3(0.0, 9.65, 1.40)
		_queue_box(Vector3(7.20, 0.24, 0.24), Vector3(0.0, 10.65, 1.40), Color("#3B261C"))
		_queue_box(Vector3(0.24, 0.24, 7.20), Vector3(0.0, 10.65, 1.40), Color("#3B261C"))
		_queue_box(Vector3(0.12, 1.00, 0.12), belfry_pos + Vector3(0.0, 0.50, 0.0), Color("#4A5462"))
		var belfry_node := _make_rotator_node("ClockTowerGoldenBell", belfry_pos, floor_root)
		_commit_boxes_to_node(belfry_node, "GoldenBellMesh", [
			{"size": Vector3(0.76, 0.58, 0.76), "pos": Vector3(0.0, 0.12, 0.0), "rot": Vector3.ZERO, "col": Color("#D7A94A")},
			{"size": Vector3(1.10, 0.38, 1.10), "pos": Vector3(0.0, -0.32, 0.0), "rot": Vector3.ZERO, "col": Color("#E6BD5A")},
			{"size": Vector3(0.26, 0.34, 0.26), "pos": Vector3(0.0, -0.60, 0.0), "rot": Vector3.ZERO, "col": Color("#3B261C")},
		])
		_animated_rotators.append({"node": belfry_node, "axis": Vector3.UP, "speed_deg": 15.0, "group_tag": "belfry_bell"})


func _wire_lever_links(room_id: String) -> void:
	for lv in _indoor_levers:
		var lid := str(lv.get("id", ""))
		var linked: Array = []
		if room_id == "grand_cathedral" and lid == "cathedral_crypt_lever":
			if _named_nodes.has("CryptSanctuaryGate"):
				linked.append(_named_nodes["CryptSanctuaryGate"])
		elif room_id == "manor_clocktower" and lid == "clocktower_gear_lever":
			for rot in _animated_rotators:
				if str(rot.get("group_tag", "")) == "clocktower_gears":
					linked.append(rot["node"])
			if _named_nodes.has("ClockBelfryGoldLight3F"):
				linked.append(_named_nodes["ClockBelfryGoldLight3F"])
			if _named_nodes.has("ClockGearsLight2F"):
				linked.append(_named_nodes["ClockGearsLight2F"])
		lv["linked_nodes"] = linked


func _setup_floor_lights(
	room_id: String,
	floor_id: String,
	lights_cfg: Array,
	floor_root: Node3D,
	resolved_origin: Vector3
) -> Array[OmniLight3D]:
	var lights_holder := Node3D.new()
	lights_holder.name = "Lights_" + floor_id
	floor_root.add_child(lights_holder)

	var out_nodes: Array[OmniLight3D] = []
	var count := mini(lights_cfg.size(), 5) # Up to 5 tight non-shadowing GrimKill OmniLight3Ds per floor
	for li in range(count):
		var ld := lights_cfg[li] as Dictionary
		var lname := str(ld.get("name", "Light_%s_%s_%d" % [room_id, floor_id, li]))
		var lpos_local: Vector3 = ld["pos"] as Vector3
		var lpos_world := resolved_origin + lpos_local
		var lcol: Color = ld.get("color", Color("#FFD98E")) as Color
		var lenergy := float(ld.get("energy", 1.20))
		var lrange := float(ld.get("range", 8.0))
		var latten := float(ld.get("attenuation", 1.65))

		var lt := OmniLight3D.new()
		lt.name = lname
		lt.position = lpos_local
		lt.light_color = lcol
		lt.light_energy = lenergy
		lt.omni_range = lrange
		lt.omni_attenuation = latten
		lt.shadow_enabled = false
		lights_holder.add_child(lt)
		_named_nodes[lname] = lt
		out_nodes.append(lt)

		_interior_lights_info.append({
			"floor_id": floor_id,
			"name": lname,
			"pos_local": lpos_local,
			"pos_world": lpos_world,
			"color": lcol,
			"energy": lenergy,
			"range": lrange,
			"light_node": lt,
		})
	return out_nodes


func _spawn_indoor_npcs(
	npc_specs: Array,
	floor_id: String,
	y_base: float,
	npcs_root: Node3D,
	resolved_origin: Vector3
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in range(npc_specs.size()):
		var ns := npc_specs[i] as Dictionary
		var npc_id := str(ns["id"])
		var npc_name := str(ns["name"])
		var model_id := str(ns["model_id"])
		var local_pos: Vector3 = ns["local_pos"] as Vector3
		var facing_deg := float(ns.get("facing_deg", 0.0))
		var line := str(ns.get("line", ""))

		var npc_node := Node3D.new()
		npc_node.name = "IndoorNPC_" + npc_id
		npc_node.position = local_pos
		npc_node.rotation_degrees = Vector3(0.0, facing_deg, 0.0)
		npcs_root.add_child(npc_node)

		var glb_path := _resolve_asset_glb_path(model_id)
		var model_inst := _instantiate_glb_scene(glb_path, model_id)
		if model_inst != null:
			model_inst.name = "VoxelModel"
			npc_node.add_child(model_inst)
			VoxelTownBuilderScript.apply_voxel_material_standards(model_inst, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
			var aabb := _compute_mesh_aabb(model_inst)
			if aabb.size.y > 0.05:
				model_inst.position.y = -aabb.position.y
			MaterialStylizerScript.attach_contact_shadow_disc(npc_node, 0.38, 0.32)

		var sb := StaticBody3D.new()
		sb.name = "IndoorNPCCol_" + npc_id
		sb.set_meta("audit_kind", "obstacle")
		sb.set_meta("audit_semantic", "indoor_npc")
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.36
		cyl.height = 1.60
		cs.shape = cyl
		cs.position = Vector3(0.0, 0.80, 0.0)
		sb.add_child(cs)
		npc_node.add_child(sb)

		out.append({
			"id": npc_id,
			"name": npc_name,
			"model_id": model_id,
			"glb_path": glb_path,
			"floor_id": floor_id,
			"floor_y": y_base,
			"local_pos": local_pos,
			"world_pos": resolved_origin + local_pos,
			"facing_deg": facing_deg,
			"line": line,
			"node": npc_node,
			"collider_rid": sb.get_rid(),
		})
	return out


func _make_rotator_node(node_name: String, pos: Vector3, parent: Node3D) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	n.position = pos
	parent.add_child(n)
	return n


func _commit_boxes_to_node(parent: Node3D, mesh_name: String, boxes: Array[Dictionary]) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in boxes:
		_emit_box_to_st(st, b["size"] as Vector3, b["pos"] as Vector3, b.get("rot", Vector3.ZERO) as Vector3, (b["col"] as Color).srgb_to_linear())
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	mi.mesh = st.commit()
	mi.material_override = VoxelTownBuilderScript.get_shared_procedural_vc_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)


func _build_gear_axle_mount(gear_pos: Vector3, wall_z: float) -> void:
	var span := absf(gear_pos.z - wall_z)
	var mid_z := (gear_pos.z + wall_z) * 0.5
	_queue_box(Vector3(0.24, 0.24, span + 0.14), Vector3(gear_pos.x, gear_pos.y, mid_z), Color("#3B261C"))
	_queue_box(Vector3(0.46, 0.46, 0.20), Vector3(gear_pos.x, gear_pos.y, wall_z + 0.10), Color("#4A5462"))


func _spawn_hearth_sparks(local_pos: Vector3, floor_root: Node3D, node_name: String) -> void:
	var sparks := CPUParticles3D.new()
	sparks.name = node_name
	sparks.position = local_pos + Vector3(0.0, 0.06, 0.0)
	sparks.amount = 18
	sparks.lifetime = 0.85
	sparks.preprocess = 0.5
	sparks.mesh = _get_shared_magic_spark_mesh()
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 0.16
	sparks.direction = Vector3(0.0, 1.0, 0.04)
	sparks.spread = 28.0
	sparks.gravity = Vector3(0.0, -2.2, 0.0)
	sparks.initial_velocity_min = 0.70
	sparks.initial_velocity_max = 1.45
	sparks.scale_amount_min = 0.45
	sparks.scale_amount_max = 0.90
	var grad := Gradient.new()
	grad.set_color(0, Color("#FFF3A6", 0.0))
	grad.add_point(0.16, Color("#FFB338", 0.95))
	grad.add_point(0.70, Color("#E85322", 0.80))
	grad.set_color(grad.get_point_count() - 1, Color("#8E2514", 0.0))
	sparks.color_ramp = grad
	sparks.emitting = true
	floor_root.add_child(sparks)


func _spawn_magic_particles(local_pos: Vector3, floor_root: Node3D, node_name: String) -> void:
	var particles := CPUParticles3D.new()
	particles.name = node_name
	particles.position = local_pos + Vector3(0.0, 0.05, 0.0)
	particles.amount = 20
	particles.lifetime = 1.45
	particles.preprocess = 0.6
	particles.mesh = _get_shared_magic_spark_mesh()
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.36
	particles.direction = Vector3(0.0, 1.0, 0.0)
	particles.spread = 24.0
	particles.gravity = Vector3(0.0, 0.25, 0.0)
	particles.initial_velocity_min = 0.45
	particles.initial_velocity_max = 0.95
	particles.angular_velocity_min = -65.0
	particles.angular_velocity_max = 65.0
	particles.scale_amount_min = 0.60
	particles.scale_amount_max = 1.15
	var grad := Gradient.new()
	grad.set_color(0, Color("#7CB8F2", 0.0))
	grad.add_point(0.18, Color("#7CB8F2", 0.92))
	grad.add_point(0.70, Color("#E3C14F", 0.85))
	grad.set_color(grad.get_point_count() - 1, Color("#E3C14F", 0.0))
	particles.color_ramp = grad
	particles.emitting = true
	floor_root.add_child(particles)


# ---------------------------------------------------------------------------
# Procedural CW Mesh Queue & SurfaceTool Emitters
# ---------------------------------------------------------------------------
func _queue_box(size: Vector3, pos: Vector3, srgb_col: Color) -> void:
	_proc_boxes.append({"size": size, "pos": pos, "rot": Vector3.ZERO, "col": srgb_col})


func _queue_box_rot(size: Vector3, pos: Vector3, rot_deg: Vector3, srgb_col: Color) -> void:
	_proc_boxes.append({"size": size, "pos": pos, "rot": rot_deg, "col": srgb_col})


func _queue_prism(size: Vector3, pos: Vector3, basis: Basis, srgb_col: Color) -> void:
	_proc_prisms.append({"size": size, "pos": pos, "basis": basis, "col": srgb_col})


func _emit_box_to_st(
	st: SurfaceTool,
	sz: Vector3,
	pos: Vector3,
	rot_d: Vector3,
	lin_col: Color,
	basis_override: Basis = Basis.IDENTITY,
	use_override: bool = false
) -> void:
	const CORNERS := [
		Vector3(-0.5, -0.5, -0.5), Vector3(0.5, -0.5, -0.5),
		Vector3(0.5,  0.5, -0.5),  Vector3(-0.5,  0.5, -0.5),
		Vector3(-0.5, -0.5,  0.5), Vector3(0.5, -0.5,  0.5),
		Vector3(0.5,  0.5,  0.5),  Vector3(-0.5,  0.5,  0.5),
	]
	const QUADS := [
		[5, 6, 2, 1, Vector3(1, 0, 0)],
		[0, 3, 7, 4, Vector3(-1, 0, 0)],
		[3, 2, 6, 7, Vector3(0, 1, 0)],
		[4, 5, 1, 0, Vector3(0, -1, 0)],
		[4, 7, 6, 5, Vector3(0, 0, 1)],
		[0, 1, 2, 3, Vector3(0, 0, -1)],
	]
	var basis := basis_override if use_override else Basis.IDENTITY
	if not use_override and rot_d != Vector3.ZERO:
		basis = Basis.from_euler(Vector3(deg_to_rad(rot_d.x), deg_to_rad(rot_d.y), deg_to_rad(rot_d.z)))
	var xf := Transform3D(basis, pos)

	for q in QUADS:
		var nrm: Vector3 = basis * (q[4] as Vector3)
		var v0: Vector3 = xf * ((CORNERS[int(q[0])] as Vector3) * sz)
		var v1: Vector3 = xf * ((CORNERS[int(q[1])] as Vector3) * sz)
		var v2: Vector3 = xf * ((CORNERS[int(q[2])] as Vector3) * sz)
		var v3: Vector3 = xf * ((CORNERS[int(q[3])] as Vector3) * sz)
		_emit_quad_cw(st, v0, v1, v2, v3, nrm, lin_col)


func _emit_quad_cw(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, outward_n: Vector3, lin_col: Color) -> void:
	var a := p0
	var b := p1
	var c := p2
	var d := p3
	var cross_dir := (b - a).cross(c - a)
	if cross_dir.length_squared() < 1e-8:
		cross_dir = (c - a).cross(d - a)
	if cross_dir.dot(outward_n) > 0.0:
		var tmp := b
		b = d
		d = tmp
	st.set_color(lin_col)
	st.set_normal(outward_n)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(d)


func _emit_glass_quad_uv(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, outward_n: Vector3, lin_col: Color) -> void:
	var a := p0
	var b := p1
	var c := p2
	var d := p3
	var ua := Vector2(0.0, 0.0)
	var ub := Vector2(1.0, 0.0)
	var uc := Vector2(1.0, 1.0)
	var ud := Vector2(0.0, 1.0)
	var cross_dir := (b - a).cross(c - a)
	if cross_dir.length_squared() < 1e-8:
		cross_dir = (c - a).cross(d - a)
	if cross_dir.dot(outward_n) > 0.0:
		var tmp := b
		b = d
		d = tmp
		var utmp := ub
		ub = ud
		ud = utmp
	st.set_color(lin_col)
	st.set_normal(outward_n)
	st.set_uv(ua); st.add_vertex(a)
	st.set_uv(ub); st.add_vertex(b)
	st.set_uv(uc); st.add_vertex(c)
	st.set_uv(ua); st.add_vertex(a)
	st.set_uv(uc); st.add_vertex(c)
	st.set_uv(ud); st.add_vertex(d)


func _flush_floor_shell(node_name: String, floor_root: Node3D) -> void:
	if _proc_boxes.is_empty() and _proc_prisms.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in _proc_boxes:
		_emit_box_to_st(st, b["size"] as Vector3, b["pos"] as Vector3, b.get("rot", Vector3.ZERO) as Vector3, (b["col"] as Color).srgb_to_linear())
	for pr in _proc_prisms:
		_emit_box_to_st(st, pr["size"] as Vector3, pr["pos"] as Vector3, Vector3.ZERO, (pr["col"] as Color).srgb_to_linear(), pr["basis"] as Basis, true)
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = VoxelTownBuilderScript.get_shared_procedural_vc_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	floor_root.add_child(mi)
	_proc_boxes.clear()
	_proc_prisms.clear()


# ---------------------------------------------------------------------------
# Colliders & Asset Instantiation
# ---------------------------------------------------------------------------
func _add_col_box(sb: StaticBody3D, size: Vector3, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	cs.rotation_degrees = rot_deg
	sb.add_child(cs)


func _add_col_box_basis(sb: StaticBody3D, size: Vector3, pos: Vector3, basis: Basis) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = Transform3D(basis, pos)
	sb.add_child(cs)


func _add_smooth_ramp_z_col(sb: StaticBody3D, min_x: float, max_x: float, z_low: float, y_low: float, z_high: float, y_high: float, z_flat_end: float) -> void:
	var pts := PackedVector3Array([
		Vector3(min_x, y_low, z_low), Vector3(max_x, y_low, z_low),
		Vector3(min_x, y_low - 0.14, z_low), Vector3(max_x, y_low - 0.14, z_low),
		Vector3(min_x, y_high, z_high), Vector3(max_x, y_high, z_high),
		Vector3(min_x, y_high, z_flat_end), Vector3(max_x, y_high, z_flat_end),
		Vector3(min_x, y_low - 0.14, z_flat_end), Vector3(max_x, y_low - 0.14, z_flat_end),
	])
	var shp := ConvexPolygonShape3D.new()
	shp.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = shp
	sb.add_child(cs)


func _instantiate_asset_glb(
	asset_id: String,
	node_name: String,
	pos: Vector3,
	yaw_deg: float,
	rot_z_deg: float,
	hub_centered: bool,
	parent: Node3D,
	with_collision: bool
) -> Node3D:
	var meta: Dictionary = _assets_by_id.get(asset_id, {}) as Dictionary
	var glb_path := _resolve_asset_glb_path(asset_id)
	if glb_path.is_empty():
		push_warning("[VoxelInteriorBuilder] Empty GLB path for '%s'" % asset_id)
		return null
	var inst := _instantiate_glb_scene(glb_path, asset_id)
	if inst == null:
		return null

	inst.name = node_name
	inst.position = pos
	inst.rotation_degrees = Vector3(0.0, yaw_deg, rot_z_deg)
	parent.add_child(inst)

	VoxelTownBuilderScript.apply_voxel_material_standards(inst, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)

	var aabb := _compute_mesh_aabb(inst)
	if not hub_centered and not bool(meta.get("hub_centered", false)):
		if aabb.size.y > 0.01:
			inst.position.y = pos.y - aabb.position.y

	if not with_collision or asset_id in ["int_chandelier_vox", "int_clockwork_gear_vox"]:
		return inst

	var has_explicit_col := meta.has("collider_boxes") and (meta.get("collider_boxes") is Array)
	var col_boxes: Array = meta.get("collider_boxes", []) as Array
	if has_explicit_col and col_boxes.is_empty():
		return inst

	var sb := StaticBody3D.new()
	sb.name = node_name + "_Col"
	sb.set_meta("audit_kind", "obstacle")
	sb.set_meta("audit_semantic", asset_id)
	parent.add_child(sb)

	if not col_boxes.is_empty():
		var yaw_r := deg_to_rad(yaw_deg)
		for cb in col_boxes:
			if cb is Dictionary:
				var cbd := cb as Dictionary
				var c_arr: Variant = cbd.get("center", cbd.get("pos", [0.0, 0.5, 0.0]))
				var s_arr: Variant = cbd.get("size", [1.0, 1.0, 1.0])
				if c_arr is Array and s_arr is Array and (c_arr as Array).size() >= 3 and (s_arr as Array).size() >= 3:
					var ca := c_arr as Array
					var sa := s_arr as Array
					var lc := Vector3(float(ca[0]), float(ca[1]), float(ca[2]))
					var sz := Vector3(maxf(0.1, float(sa[0])), maxf(0.1, float(sa[1])), maxf(0.1, float(sa[2])))
					_add_col_box(sb, sz, pos + lc.rotated(Vector3.UP, yaw_r), Vector3(0.0, yaw_deg, 0.0))
	elif aabb.size.x > 0.05 and aabb.size.z > 0.05:
		var csz := Vector3(maxf(aabb.size.x * 0.92, 0.36), maxf(aabb.size.y, 1.0), maxf(aabb.size.z * 0.92, 0.36))
		var lc2 := aabb.position + aabb.size * 0.5
		var world_off := Vector3(lc2.x, csz.y * 0.5, lc2.z).rotated(Vector3.UP, deg_to_rad(yaw_deg))
		_add_col_box(sb, csz, pos + world_off, Vector3(0.0, yaw_deg, 0.0))

	return inst


func _resolve_asset_glb_path(asset_id: String) -> String:
	var meta: Dictionary = _assets_by_id.get(asset_id, {}) as Dictionary
	if meta.has("glb_path"):
		return str(meta["glb_path"])
	if DEFAULT_INTERIOR_ASSETS.has(asset_id):
		return str(DEFAULT_INTERIOR_ASSETS[asset_id])
	if DEFAULT_NPC_ASSETS.has(asset_id):
		return str(DEFAULT_NPC_ASSETS[asset_id])
	return ""


func _instantiate_glb_scene(glb_path: String, asset_id: String) -> Node3D:
	if ResourceLoader.exists(glb_path):
		var packed := ResourceLoader.load(glb_path) as PackedScene
		if packed != null:
			var inst := packed.instantiate() as Node3D
			if inst != null:
				return inst
	var abs_p := ProjectSettings.globalize_path(glb_path)
	if FileAccess.file_exists(abs_p):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var err := doc.append_from_file(abs_p, state)
		if err == OK:
			var gen := doc.generate_scene(state)
			if gen is Node3D:
				return gen as Node3D
	push_warning("[VoxelInteriorBuilder] Missing interior GLB '%s': %s" % [asset_id, glb_path])
	return null


func _resolve_fire_local_pos(asset_id: String) -> Vector3:
	var meta: Dictionary = _assets_by_id.get(asset_id, {}) as Dictionary
	var fp: Variant = meta.get("fire_local_pos", null)
	if fp is Array and (fp as Array).size() >= 3:
		var fa := fp as Array
		return Vector3(float(fa[0]), float(fa[1]), float(fa[2]))
	if asset_id == "int_bakery_oven_vox":
		return Vector3(0.0, 0.84, 0.48)
	if asset_id == "int_forge_hearth_anvil_vox":
		return Vector3(-0.36, 0.88, 0.28)
	return Vector3(0.0, 0.44, 0.20)


func _resolve_magic_local_pos(asset_id: String) -> Vector3:
	var meta: Dictionary = _assets_by_id.get(asset_id, {}) as Dictionary
	var mp: Variant = meta.get("magic_local_pos", null)
	if mp is Array and (mp as Array).size() >= 3:
		var ma := mp as Array
		return Vector3(float(ma[0]), float(ma[1]), float(ma[2]))
	return Vector3(0.0, 1.36, 0.0)


func _ensure_manifest_loaded() -> void:
	for k in DEFAULT_INTERIOR_ASSETS.keys():
		if not _assets_by_id.has(k):
			_assets_by_id[k] = {"id": k, "glb_path": DEFAULT_INTERIOR_ASSETS[k]}
	for k2 in DEFAULT_NPC_ASSETS.keys():
		if not _assets_by_id.has(k2):
			_assets_by_id[k2] = {"id": k2, "glb_path": DEFAULT_NPC_ASSETS[k2]}

	var abs_p := ProjectSettings.globalize_path(MANIFEST_PATH)
	var raw := ""
	if FileAccess.file_exists(abs_p):
		raw = FileAccess.get_file_as_string(abs_p)
	elif FileAccess.file_exists(MANIFEST_PATH):
		raw = FileAccess.get_file_as_string(MANIFEST_PATH)
	if not raw.is_empty():
		var parsed: Variant = JSON.parse_string(raw)
		if parsed is Dictionary and (parsed as Dictionary).get("assets") is Dictionary:
			var assets := (parsed as Dictionary)["assets"] as Dictionary
			for k in assets.keys():
				if assets[k] is Dictionary:
					_assets_by_id[str(k)] = (assets[k] as Dictionary).duplicate(true)


func _dedupe_sorted_floats(vals: Array[float], eps: float) -> Array[float]:
	var sorted := vals.duplicate()
	sorted.sort()
	var out: Array[float] = []
	for v in sorted:
		if out.is_empty() or absf(v - out[out.size() - 1]) > eps:
			out.append(v)
	return out


func _compute_mesh_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var has_any := false
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				var aabb := mi.mesh.get_aabb()
				var xf := Transform3D.IDENTITY
				var p: Node = mi
				while p != null and p != root:
					if p is Node3D:
						xf = (p as Node3D).transform * xf
					p = p.get_parent()
				for i in range(8):
					var pt := xf * aabb.get_endpoint(i)
					if not has_any:
						result = AABB(pt, Vector3.ZERO)
						has_any = true
					else:
						result = result.expand(pt)
		for c in cur.get_children():
			stack.append(c)
	return result
