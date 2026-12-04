extends RefCounted

## Static Species Definitions & Spawn Tables for MonsterManager (R34 -> R40 unified).
## Pure data + texture-span measurement helpers with zero scene-tree state.

const LAYER_WALKABLE: int = 1
const LAYER_SOLID: int = 2
const LAYER_GUARDRAIL: int = 32

const SAFE_CAMP_MAX_Z: float = -178.0
const ALERT_RADIUS_M: float = 8.5
const LEASH_RADIUS_M: float = 13.5
const ALERT_DURATION_SEC: float = 0.45
const RETURN_QUESTION_SEC: float = 1.0
const RETURN_GRACE_SEC: float = 0.75
const COOLDOWN_SEC: float = 4.5
const RECOIL_DIST_M: float = 1.8
const RECOIL_DURATION_SEC: float = 0.45
const PROXIMITY_ENCOUNTER_DIST_M: float = 1.55
const MAX_TERRACE_DELTA_M: float = 1.2
const BROOK_FLOOR_MIN_Y: float = 8.35
const PHYSICS_ACTIVE_MIN_Z: float = -75.0

const R35_ALERT_RADIUS_BY_KIND: Dictionary = {
	"mon_slime": 4.9,
	"mon_wolf": 5.5,
	"mon_skeleton": 5.6,
	"mon_ruin_knight": 6.2,
}
const R35_ALERT_DURATION_SEC: float = 0.90
const R35_LEASH_RADIUS_M: float = 9.5
const R35_PROXIMITY_ENCOUNTER_DIST_M: float = 1.35
const R35_POST_COMBAT_GRACE_SEC: float = 6.0
const R35_DEFAULT_RESPAWN_SEC: float = 120.0

const R37_MIN_Z_BOUND: float = -456.0
const R38_SOUTH_MIN_Z_BOUND: float = 158.0
const R38_SOUTH_MAX_Z_BOUND: float = 308.0
const R38_SOUTH_FLOOR_MIN_Y: float = 0.15

const R34_CHARS_DIR: String = "res://assets/round34_harbor_outskirts/sprites/chars"
const R35_CHARS_DIR: String = "res://assets/round35_xc_systems/sprites/chars"
const R36_CHARS_DIR: String = "res://assets/round36_battle_cinema/sprites/chars"
const R37_CHARS_DIR: String = "res://assets/round37_emerald_highlands/sprites/chars"
const R38_SOUTH_CHARS_DIR: String = "res://assets/round38_south_bay/sprites/chars"
const R40_CH1_MONSTERS_DIR: String = "res://assets/round40_polish_ch1/sprites/monsters"
const R41_MONSTERS_DIR: String = "res://assets/round41/sprites/monsters"

const SHADER_R30_SPRITE: String = "res://shaders/round30_tiered_circular_city/r30_hd2d_sprite.gdshader"
const R36_BATTLE_SPRITE_SHADER_PATH: String = "res://shaders/round36_battle_cinema/r36_hd2d_battle_sprite.gdshader"
const R38_BATTLE_SPRITE_SHADER_PATH: String = "res://shaders/round38_polish/r38_hd2d_sprite.gdshader"
const R39_SPRITE_SHADER_PATH: String = "res://shaders/round39_world_roads/r39_hd2d_sprite.gdshader"
const R40_SPRITE_SHADER_PATH: String = "res://shaders/round41/r41_hd2d_sprite.gdshader"
const FONT_BADGE_PATH: String = "res://assets/fonts/round5_ui/LXGWWenKaiGB-Medium.ttf"

const R35_SPECIES_CONFIG: Dictionary = {
	"mon_slime": {
		"name_zh": "草原绿芽史莱姆",
		"title_zh": "北郊初阶魔物",
		"is_unique": false,
		"target_height_m": 0.85,
		"fallback_px_h": 47,
		"shadow_radius": 0.38,
		"alert_radius": 4.9,
		"patrol_speed": 1.25,
		"chase_speed": 2.0,
		"return_speed": 1.95,
		"idle_min": 0.9,
		"idle_max": 1.6,
		"lore": "吸收晨风草原露水成长的半透明史莱姆，头顶嫩芽遇敌时会剧烈摇晃并弹跳冲撞。",
	},
	"mon_wolf": {
		"name_zh": "晨风灰鬃野狼",
		"title_zh": "翠溪林地巡猎者",
		"is_unique": false,
		"target_height_m": 1.05,
		"fallback_px_h": 47,
		"shadow_radius": 0.48,
		"alert_radius": 5.5,
		"patrol_speed": 1.85,
		"chase_speed": 2.6,
		"return_speed": 2.35,
		"idle_min": 0.8,
		"idle_max": 1.3,
		"lore": "活跃在翠溪松林两岸的灰鬃群狼，嗅觉敏锐，常与同伴在林间巡哨扑袭落单旅人。",
	},
	"mon_skeleton": {
		"name_zh": "古遗迹哨兵骷髅",
		"title_zh": "石环旧卫士",
		"is_unique": false,
		"target_height_m": 1.64,
		"fallback_px_h": 69,
		"shadow_radius": 0.46,
		"alert_radius": 5.6,
		"patrol_speed": 1.50,
		"chase_speed": 2.3,
		"return_speed": 2.15,
		"idle_min": 0.9,
		"idle_max": 1.5,
		"lore": "受古代风蚀符文石碑魔力牵引的残破卫士，披着石青旧袍持剑盾在石环间日夜巡行。",
	},
	"mon_ruin_knight": {
		"name_zh": "古碑疾风骑士 · 阿尔瓦",
		"title_zh": "冠名精英",
		"is_unique": true,
		"target_height_m": 2.05,
		"fallback_px_h": 93,
		"shadow_radius": 0.62,
		"alert_radius": 6.2,
		"patrol_speed": 1.65,
		"chase_speed": 2.6,
		"return_speed": 2.25,
		"idle_min": 0.9,
		"idle_max": 1.5,
		"lore": "盘踞在北郊古遗迹北环的冠名风蚀骑士，身披青铜符文重甲、手持裂空大剑守望古代石碑。",
	},
}

const R37_SPECIES_CONFIG: Dictionary = {
	"mon_boar": {
		"name_zh": "翠谷棘背岩猪",
		"title_zh": "风蚀高地猛兽",
		"is_unique": false,
		"target_height_m": 1.18,
		"fallback_px_h": 56,
		"shadow_radius": 0.50,
		"alert_radius": 5.8,
		"patrol_speed": 1.65,
		"chase_speed": 2.85,
		"return_speed": 2.25,
		"idle_min": 0.8,
		"idle_max": 1.4,
		"lore": "栖息在风蚀双峡与琥珀花海梯田的重甲岩猪，背脊生满青岩尖棘，受惊后会发出裂地冲锋。",
	},
	"mon_wind_hawk": {
		"name_zh": "风铃岚羽隼",
		"title_zh": "翠瀑云岭掠空者",
		"is_unique": false,
		"target_height_m": 1.32,
		"fallback_px_h": 60,
		"shadow_radius": 0.46,
		"alert_radius": 6.4,
		"patrol_speed": 2.05,
		"chase_speed": 3.10,
		"return_speed": 2.45,
		"idle_min": 0.6,
		"idle_max": 1.2,
		"lore": "常年盘旋于翡翠溪瀑与古风车丘上空的翠金翼猛禽，振翅可卷起高速风铃气刃。",
	},
	"mon_cliff_golem": {
		"name_zh": "古钟风神魔像·赛菲尔",
		"title_zh": "云崖风神守卫",
		"is_unique": true,
		"target_height_m": 2.45,
		"fallback_px_h": 93,
		"shadow_radius": 0.78,
		"alert_radius": 7.2,
		"patrol_speed": 1.40,
		"chase_speed": 2.35,
		"return_speed": 2.00,
		"idle_min": 1.0,
		"idle_max": 1.7,
		"lore": "镇守 +26m 云崖风神古祭坛的太古巨像，胸腹嵌有鸣钟核心，举手投足皆带山岳崩裂之势。",
	},
}

const R38_SOUTH_SPECIES_CONFIG: Dictionary = {
	"mon_coral_crab": {
		"name_zh": "珊瑚巨螯蟹",
		"title_zh": "白沙浅滩甲壳兽",
		"is_unique": false,
		"target_height_m": 1.05,
		"fallback_px_h": 58,
		"shadow_radius": 0.54,
		"alert_radius": 5.8,
		"patrol_speed": 1.55,
		"chase_speed": 2.75,
		"return_speed": 2.15,
		"idle_min": 0.8,
		"idle_max": 1.4,
		"lore": "甲壳共生赤色珊瑚枝的南湾巨螯蟹，盘踞于白沙沉船浅滩与礁石低台，重螯极具防御力。",
	},
	"mon_tide_jelly": {
		"name_zh": "潮汐星水母",
		"title_zh": "南湾荧光海灵",
		"is_unique": false,
		"target_height_m": 1.38,
		"fallback_px_h": 70,
		"shadow_radius": 0.48,
		"alert_radius": 6.2,
		"patrol_speed": 1.85,
		"chase_speed": 2.95,
		"return_speed": 2.35,
		"idle_min": 0.6,
		"idle_max": 1.2,
		"lore": "伞冠缀有金星、拖曳荧光触须的潮汐海灵，借海风悬浮巡游并释放星电脉冲。",
	},
	"mon_reef_siren": {
		"name_zh": "深礁海妖精",
		"title_zh": "珊瑚礁崖戟卫",
		"is_unique": false,
		"target_height_m": 1.72,
		"fallback_px_h": 78,
		"shadow_radius": 0.52,
		"alert_radius": 6.6,
		"patrol_speed": 2.05,
		"chase_speed": 3.15,
		"return_speed": 2.50,
		"idle_min": 0.6,
		"idle_max": 1.2,
		"lore": "手持珍珠珊瑚三叉戟的深礁守卫妖精，身法轻灵，擅长唤起碧涛浪刃击退入侵者。",
	},
	"mon_tide_leviathan": {
		"name_zh": "深渊潮汐巨兽·阿奎拉",
		"title_zh": "深礁圣殿霸主",
		"is_unique": true,
		"target_height_m": 3.15,
		"fallback_px_h": 88,
		"shadow_radius": 1.05,
		"alert_radius": 7.6,
		"patrol_speed": 1.45,
		"chase_speed": 2.45,
		"return_speed": 2.10,
		"idle_min": 0.9,
		"idle_max": 1.6,
		"lore": "镇守南湾最南端「深礁潮汐圣殿环」的 Lv.15 海域霸主，披挂珊瑚海甲、挥舞黄金海锚长戟。",
	},
}

const R40_CH1_SPECIES_CONFIG: Dictionary = {
	"mon_road_bandit": {
		"name_zh": "赤铁劫道贼",
		"title_zh": "东境商道匪徒",
		"sheet_key": "mon_road_bandit",
		"is_unique": false,
		"target_height_m": 1.74,
		"fallback_px_h": 74,
		"shadow_radius": 0.50,
		"alert_radius": 6.4,
		"patrol_speed": 1.95,
		"chase_speed": 3.05,
		"return_speed": 2.35,
		"idle_min": 0.6,
		"idle_max": 1.2,
		"lore": "活跃于东境皇家商道的赤铁团劫匪，披挂红铁肩甲并挥舞双弯刀，对过往商队强征断路税。",
	},
	"mon_road_bandit_boss": {
		"name_zh": "赤铁劫道队长·格雷",
		"title_zh": "东境商道头目",
		"sheet_key": "mon_road_bandit_boss",
		"is_unique": true,
		"target_height_m": 2.20,
		"fallback_px_h": 148,
		"shadow_radius": 0.68,
		"alert_radius": 7.0,
		"patrol_speed": 1.75,
		"chase_speed": 2.95,
		"return_speed": 2.30,
		"idle_min": 0.8,
		"idle_max": 1.4,
		"lore": "封锁东境通世关前商道的赤铁小队头目·格雷，以双刀迅猛连斩压制行旅并护送违禁风晶箱。",
	},
	"mon_moss_stalker": {
		"name_zh": "苔皮林潜行兽",
		"title_zh": "西境古林伏击者",
		"sheet_key": "mon_moss_stalker",
		"is_unique": false,
		"target_height_m": 1.58,
		"fallback_px_h": 68,
		"shadow_radius": 0.52,
		"alert_radius": 6.6,
		"patrol_speed": 2.05,
		"chase_speed": 3.15,
		"return_speed": 2.45,
		"idle_min": 0.6,
		"idle_max": 1.1,
		"lore": "隐匿在西境翡翠林道与古磨坊遗迹之间的苔衣兽类，借树荫与残垣石爪高速突袭闯入者。",
	},
	"mon_siphon_golem": {
		"name_zh": "失控汲风魔像·零号试作",
		"title_zh": "失控汲风魔像·零号试作",
		"sheet_key": "mon_siphon_golem",
		"is_unique": true,
		"target_height_m": 4.00,
		"fallback_px_h": 235,
		"shadow_radius": 1.35,
		"alert_radius": 8.2,
		"patrol_speed": 1.40,
		"chase_speed": 2.45,
		"return_speed": 2.05,
		"idle_min": 0.9,
		"idle_max": 1.6,
		"lore": "盘踞在 D1 西境古磨坊风脉石阵中央的古代风像，被帝国私设的黄铜汲风管路过载而陷入暴走。",
	},
}

const MONSTER_SPAWNS: Array[Dictionary] = [
	{
		"id": "slime_west_1",
		"kind": "mon_slime",
		"level": 2,
		"zone_zh": "麦田南坡缘地",
		"home_y": 9.0,
		"waypoints": [
			Vector3(-33.5, 9.0, -184.5),
			Vector3(-29.0, 9.0, -193.0),
			Vector3(-33.0, 9.0, -188.0),
		],
	},
	{
		"id": "slime_west_2",
		"kind": "mon_slime",
		"level": 2,
		"zone_zh": "西坡一层麦田",
		"home_y": 10.8,
		"waypoints": [
			Vector3(-44.0, 10.8, -194.0),
			Vector3(-51.0, 10.8, -189.0),
			Vector3(-46.0, 10.8, -199.0),
		],
	},
	{
		"id": "slime_west_3",
		"kind": "mon_slime",
		"level": 2,
		"zone_zh": "西坡外缘麦阶",
		"home_y": 10.8,
		"waypoints": [
			Vector3(-68.0, 10.8, -192.0),
			Vector3(-74.0, 10.8, -200.0),
			Vector3(-66.0, 10.8, -201.0),
		],
	},
	{
		"id": "wolf_east_1",
		"kind": "mon_wolf",
		"level": 4,
		"zone_zh": "翠溪西岸松林",
		"home_y": 9.0,
		"waypoints": [
			Vector3(36.0, 9.0, -188.0),
			Vector3(42.0, 9.0, -202.0),
			Vector3(34.0, 9.0, -206.0),
		],
	},
	{
		"id": "wolf_east_2",
		"kind": "mon_wolf",
		"level": 4,
		"zone_zh": "翠溪东岸松林",
		"home_y": 9.0,
		"waypoints": [
			Vector3(64.0, 9.0, -204.0),
			Vector3(72.0, 9.0, -214.0),
			Vector3(63.0, 9.0, -222.0),
		],
	},
	{
		"id": "slime_terrace_1",
		"kind": "mon_slime",
		"level": 3,
		"zone_zh": "西北二层麦田",
		"home_y": 12.2,
		"waypoints": [
			Vector3(-60.0, 12.2, -228.0),
			Vector3(-70.0, 12.2, -234.0),
			Vector3(-62.0, 12.2, -238.0),
		],
	},
	{
		"id": "slime_terrace_2",
		"kind": "mon_slime",
		"level": 3,
		"zone_zh": "北郊遗迹前道",
		"home_y": 9.0,
		"waypoints": [
			Vector3(-22.0, 9.0, -210.0),
			Vector3(-14.0, 9.0, -217.0),
			Vector3(-24.0, 9.0, -220.0),
		],
	},
	{
		"id": "skeleton_ruin_1",
		"kind": "mon_skeleton",
		"level": 6,
		"zone_zh": "古遗迹西侧石环",
		"home_y": 12.0,
		"waypoints": [
			Vector3(-13.0, 12.0, -248.0),
			Vector3(-16.0, 12.0, -258.0),
			Vector3(-10.0, 12.0, -262.0),
		],
	},
	{
		"id": "skeleton_ruin_2",
		"kind": "mon_skeleton",
		"level": 6,
		"zone_zh": "古遗迹东侧石环",
		"home_y": 12.0,
		"waypoints": [
			Vector3(13.0, 12.0, -248.0),
			Vector3(16.0, 12.0, -258.0),
			Vector3(10.0, 12.0, -262.0),
		],
	},
]

const R35_EXTRA_SPAWNS: Array[Dictionary] = [
	{
		"id": "ruin_knight_boss_1",
		"kind": "mon_ruin_knight",
		"level": 9,
		"is_unique": true,
		"zone_zh": "古遗迹北环坛",
		"home_y": 12.0,
		"waypoints": [
			Vector3(0.0, 12.0, -264.0),
			Vector3(-4.8, 12.0, -262.0),
			Vector3(4.8, 12.0, -262.0),
		],
	},
]

const R37_HIGHLANDS_SPAWNS: Array[Dictionary] = [
	{
		"id": "boar_gate_1",
		"kind": "mon_boar",
		"level": 8,
		"is_unique": false,
		"zone_zh": "风蚀石门东坡",
		"home_y": 14.0,
		"waypoints": [
			Vector3(9.5, 14.0, -316.0),
			Vector3(15.0, 14.0, -320.0),
			Vector3(9.5, 14.0, -324.5),
		],
	},
	{
		"id": "boar_terrace1_1",
		"kind": "mon_boar",
		"level": 9,
		"is_unique": false,
		"zone_zh": "琥珀花海一层",
		"home_y": 14.0,
		"waypoints": [
			Vector3(-24.5, 14.0, -354.5),
			Vector3(-17.5, 14.0, -352.0),
			Vector3(-23.5, 14.0, -361.5),
		],
	},
	{
		"id": "boar_terrace2_1",
		"kind": "mon_boar",
		"level": 10,
		"is_unique": false,
		"zone_zh": "琥珀花海二层",
		"home_y": 17.5,
		"waypoints": [
			Vector3(-46.5, 17.5, -342.0),
			Vector3(-35.5, 17.5, -344.5),
			Vector3(-52.5, 17.5, -348.0),
		],
	},
	{
		"id": "hawk_lake_west_1",
		"kind": "mon_wind_hawk",
		"level": 9,
		"is_unique": false,
		"zone_zh": "翡翠池西岸",
		"home_y": 14.0,
		"waypoints": [
			Vector3(14.2, 14.0, -351.0),
			Vector3(16.0, 14.0, -356.5),
			Vector3(13.5, 14.0, -356.0),
		],
	},
	{
		"id": "hawk_pavilion_shore_1",
		"kind": "mon_wind_hawk",
		"level": 10,
		"is_unique": false,
		"zone_zh": "翡翠飞瀑北岸",
		"home_y": 14.0,
		"waypoints": [
			Vector3(46.0, 14.0, -397.5),
			Vector3(53.0, 14.0, -399.0),
			Vector3(44.5, 14.0, -401.5),
		],
	},
	{
		"id": "hawk_windmill_ridge_1",
		"kind": "mon_wind_hawk",
		"level": 11,
		"is_unique": false,
		"zone_zh": "古风车岭高坡",
		"home_y": 17.5,
		"waypoints": [
			Vector3(-35.5, 17.5, -393.0),
			Vector3(-42.5, 17.5, -396.5),
			Vector3(-35.0, 17.5, -399.0),
		],
	},
	{
		"id": "cliff_golem_boss_1",
		"kind": "mon_cliff_golem",
		"level": 13,
		"is_unique": true,
		"zone_zh": "云崖风神古祭坛",
		"home_y": 26.0,
		"waypoints": [
			Vector3(0.0, 26.0, -430.0),
			Vector3(-4.5, 26.0, -427.0),
			Vector3(4.5, 26.0, -427.0),
			Vector3(0.0, 26.0, -434.5),
		],
	},
]

const R38_SOUTH_BAY_SPAWNS: Array[Dictionary] = [
	{
		"id": "crab_shipwreck_1",
		"kind": "mon_coral_crab",
		"level": 9,
		"is_unique": false,
		"zone_zh": "白沙沉船浅滩",
		"home_y": 0.85,
		"waypoints": [
			Vector3(14.0, 0.85, 200.0),
			Vector3(22.0, 0.85, 198.0),
			Vector3(18.0, 0.85, 206.0),
		],
	},
	{
		"id": "crab_west_cove_1",
		"kind": "mon_coral_crab",
		"level": 10,
		"is_unique": false,
		"zone_zh": "白沙湾西浅滩",
		"home_y": 0.85,
		"waypoints": [
			Vector3(-26.0, 0.85, 188.0),
			Vector3(-32.0, 0.85, 194.0),
			Vector3(-22.0, 0.85, 196.0),
		],
	},
	{
		"id": "crab_reef_lower_1",
		"kind": "mon_coral_crab",
		"level": 11,
		"is_unique": false,
		"zone_zh": "珊瑚礁崖下层",
		"home_y": 4.80,
		"waypoints": [
			Vector3(52.0, 4.80, 206.0),
			Vector3(60.0, 4.80, 204.0),
			Vector3(56.0, 4.80, 212.0),
		],
	},
	{
		"id": "jelly_south_shoal_1",
		"kind": "mon_tide_jelly",
		"level": 10,
		"is_unique": false,
		"zone_zh": "潮汐沙洲南岸",
		"home_y": 0.85,
		"waypoints": [
			Vector3(-14.0, 0.85, 206.0),
			Vector3(-20.0, 0.85, 210.0),
			Vector3(-12.0, 0.85, 212.0),
		],
	},
	{
		"id": "jelly_village_1",
		"kind": "mon_tide_jelly",
		"level": 11,
		"is_unique": false,
		"zone_zh": "翠屿渔村海畔",
		"home_y": 3.60,
		"waypoints": [
			Vector3(-60.0, 3.60, 216.0),
			Vector3(-66.0, 3.60, 218.0),
			Vector3(-56.0, 3.60, 224.0),
		],
	},
	{
		"id": "jelly_reef_mid_1",
		"kind": "mon_tide_jelly",
		"level": 12,
		"is_unique": false,
		"zone_zh": "灯塔礁崖中台",
		"home_y": 8.40,
		"waypoints": [
			Vector3(74.0, 8.40, 220.0),
			Vector3(80.0, 8.40, 224.0),
			Vector3(72.0, 8.40, 228.0),
		],
	},
	{
		"id": "siren_west_path_1",
		"kind": "mon_reef_siren",
		"level": 12,
		"is_unique": false,
		"zone_zh": "圣殿西潮道",
		"home_y": 2.40,
		"waypoints": [
			Vector3(-18.0, 2.40, 266.0),
			Vector3(-22.0, 2.40, 272.0),
			Vector3(-14.0, 2.40, 272.0),
		],
	},
	{
		"id": "siren_east_path_1",
		"kind": "mon_reef_siren",
		"level": 13,
		"is_unique": false,
		"zone_zh": "圣殿东潮道",
		"home_y": 2.40,
		"waypoints": [
			Vector3(18.0, 2.40, 266.0),
			Vector3(22.0, 2.40, 272.0),
			Vector3(14.0, 2.40, 272.0),
		],
	},
	{
		"id": "tide_leviathan_boss_1",
		"kind": "mon_tide_leviathan",
		"level": 15,
		"is_unique": true,
		"zone_zh": "深礁潮汐圣殿环",
		"home_y": 2.40,
		"waypoints": [
			Vector3(0.0, 2.40, 284.0),
			Vector3(-5.0, 2.40, 281.0),
			Vector3(5.0, 2.40, 281.0),
			Vector3(0.0, 2.40, 289.0),
		],
	},
]

const R40_CH1_SPAWNS: Array[Dictionary] = [
	{
		"id": "bandit_east_1",
		"kind": "mon_road_bandit",
		"level": 7,
		"is_unique": false,
		"zone_zh": "东境商道前段",
		"home_y": 9.025,
		"waypoints": [
			Vector3(126.0, 9.025, -2.5),
			Vector3(135.0, 9.025, 2.5),
			Vector3(128.0, 9.025, 3.0),
		],
	},
	{
		"id": "bandit_east_2",
		"kind": "mon_road_bandit",
		"level": 8,
		"is_unique": false,
		"zone_zh": "东境凉亭南坪",
		"home_y": 9.0,
		"waypoints": [
			Vector3(158.0, 9.0, 14.5),
			Vector3(150.0, 9.0, 15.5),
			Vector3(152.0, 9.0, 10.0),
		],
	},
	{
		"id": "bandit_east_3",
		"kind": "mon_road_bandit",
		"level": 8,
		"is_unique": false,
		"zone_zh": "东境果园北坪",
		"home_y": 9.0,
		"waypoints": [
			Vector3(187.0, 9.0, -14.5),
			Vector3(185.0, 9.0, -9.5),
			Vector3(179.0, 9.0, -11.5),
		],
	},
	{
		"id": "bandit_east_4",
		"kind": "mon_road_bandit",
		"level": 9,
		"is_unique": false,
		"zone_zh": "东境关道后段",
		"home_y": 9.025,
		"waypoints": [
			Vector3(195.0, 9.025, 3.2),
			Vector3(192.0, 9.025, -2.5),
			Vector3(199.0, 9.025, 2.5),
		],
	},
	{
		"id": "bandit_boss_east_1",
		"kind": "mon_road_bandit_boss",
		"level": 11,
		"is_unique": true,
		"zone_zh": "东境通世关前坪",
		"home_y": 9.0,
		"waypoints": [
			Vector3(212.0, 9.025, -2.5),
			Vector3(208.0, 9.025, 3.0),
			Vector3(214.0, 9.0, -10.0),
			Vector3(206.0, 9.0, -10.0),
		],
	},
	{
		"id": "stalker_west_1",
		"kind": "mon_moss_stalker",
		"level": 8,
		"is_unique": false,
		"zone_zh": "西境翡翠林道东段",
		"home_y": 9.025,
		"waypoints": [
			Vector3(-132.0, 9.025, 0.0),
			Vector3(-124.0, 9.025, 3.0),
			Vector3(-136.0, 9.025, -3.0),
		],
	},
	{
		"id": "stalker_west_2",
		"kind": "mon_moss_stalker",
		"level": 9,
		"is_unique": false,
		"zone_zh": "西境伐木林道中段",
		"home_y": 9.025,
		"waypoints": [
			Vector3(-164.0, 9.025, -2.5),
			Vector3(-172.0, 9.025, 2.5),
			Vector3(-160.0, 9.025, 3.0),
		],
	},
	{
		"id": "stalker_west_3",
		"kind": "mon_moss_stalker",
		"level": 9,
		"is_unique": false,
		"zone_zh": "西境巡林关前道",
		"home_y": 9.025,
		"waypoints": [
			Vector3(-206.0, 9.025, -2.0),
			Vector3(-214.0, 9.025, 2.5),
			Vector3(-202.0, 9.025, 2.8),
		],
	},
	{
		"id": "stalker_mill_4",
		"kind": "mon_moss_stalker",
		"level": 10,
		"is_unique": false,
		"zone_zh": "D1 古磨坊引道",
		"home_y": 9.025,
		"waypoints": [
			Vector3(-268.0, 9.025, -2.5),
			Vector3(-276.0, 9.025, 2.5),
			Vector3(-264.0, 9.025, 2.8),
		],
	},
	{
		"id": "siphon_golem_boss_1",
		"kind": "mon_siphon_golem",
		"level": 12,
		"is_unique": true,
		"zone_zh": "D1 西境古磨坊风脉遗迹",
		"home_y": 9.028,
		"waypoints": [
			Vector3(-307.0, 9.028, 0.0),
			Vector3(-310.2, 9.028, -3.5),
			Vector3(-304.2, 9.028, -3.5),
			Vector3(-307.0, 9.028, 3.8),
		],
	},
]


static func get_species_config(kind: String) -> Dictionary:
	if R40_CH1_SPECIES_CONFIG.has(kind):
		return R40_CH1_SPECIES_CONFIG[kind] as Dictionary
	if R38_SOUTH_SPECIES_CONFIG.has(kind):
		return R38_SOUTH_SPECIES_CONFIG[kind] as Dictionary
	if R37_SPECIES_CONFIG.has(kind):
		return R37_SPECIES_CONFIG[kind] as Dictionary
	return R35_SPECIES_CONFIG.get(kind, R35_SPECIES_CONFIG["mon_slime"]) as Dictionary


static func get_all_species_dicts() -> Array[Dictionary]:
	return [
		R35_SPECIES_CONFIG,
		R37_SPECIES_CONFIG,
		R38_SOUTH_SPECIES_CONFIG,
		R40_CH1_SPECIES_CONFIG,
	]


static func get_all_spawn_specs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in MONSTER_SPAWNS:
		out.append(s)
	for s in R35_EXTRA_SPAWNS:
		out.append(s)
	for s in R37_HIGHLANDS_SPAWNS:
		out.append(s)
	for s in R38_SOUTH_BAY_SPAWNS:
		out.append(s)
	for s in R40_CH1_SPAWNS:
		out.append(s)
	return out


static func measure_cell_visual_span(tex: Texture2D, fallback_px_h: int) -> Dictionary:
	var px_h: int = fallback_px_h
	var cell_w: int = 96
	var cell_h: int = 96
	var cols: int = 8
	var foot_y: float = 93.0
	if tex != null:
		var img: Image = tex.get_image()
		if img != null and not img.is_empty():
			var tw: int = img.get_width()
			var th: int = img.get_height()
			cell_h = maxi(48, th / 4)
			cols = maxi(1, int(round(float(tw) / float(cell_h))))
			cell_w = maxi(48, tw / cols)
			foot_y = float(cell_h) * (93.0 / 96.0)
			var cw: int = mini(cell_w, tw)
			var ch: int = mini(cell_h, th)
			var min_y: int = ch
			var max_y: int = -1
			for py: int in range(ch):
				for px: int in range(cw):
					if img.get_pixel(px, py).a > 0.5:
						if py < min_y:
							min_y = py
						if py > max_y:
							max_y = py
						break
			if max_y >= min_y and (max_y - min_y + 1) >= 16:
				px_h = max_y - min_y + 1
				foot_y = float(max_y + 1)
	return {"px_h": px_h, "foot_y": foot_y, "cell_w": cell_w, "cell_h": cell_h, "cols": cols}
