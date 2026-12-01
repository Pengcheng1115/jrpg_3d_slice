extends Node

signal state_changed
signal ui_scale_changed(new_scale: float)

const THEME_PATH := "res://assets/ui_round5/windbell_parchment_theme.tres"
const FONT_PATH := "res://assets/fonts/round5_ui/LXGWWenKaiGB-Regular.ttf"
const FALLBACK_FONT_PATH := "res://assets/fonts/NotoSansSC-VF.ttf"
const LEGACY_TOWN_3D_SCENE_PATH := "res://scenes/town_ff9_plaza.tscn"
const LEGACY_BATTLE_3D_SCENE_PATH := "res://scenes/battle/battle_scene.tscn"
const TOWN_2D_SCENE_PATH := "res://scenes/town_2d/morningwind_plaza_2d.tscn"
const BATTLE_2D_SCENE_PATH := "res://scenes/battle_2d/battle_scene_2d.tscn"
const VOXEL_TOWN_SCENE_PATH := "res://scenes/voxel_r11/morningwind_plaza_voxel.tscn"
const VOXEL_BATTLE_SCENE_PATH := "res://scenes/voxel_r11/battle_scene_voxel.tscn"
const TOWN_SCENE_PATH := VOXEL_TOWN_SCENE_PATH
const BATTLE_SCENE_PATH := BATTLE_2D_SCENE_PATH
const D1_OLD_MILL_SCENE_PATH := "res://scenes/dungeon/d1_old_mill.tscn"
const BATTLE_TRANSITION_SHADER_PATH := "res://shaders/battle_wind_transition.gdshader"

# Global UI scale (1.25x default; overridable via ProjectSettings or --ui-scale=<float>)
var ui_scale: float = 1.25

# Command-line mode flags
var is_auto_demo: bool = false
var is_benchmark: bool = false
var is_verify_edge: bool = false
var is_prologue_auto: bool = false
var is_verify_3d_scenes: bool = false
var is_capture_r9_lookdev: bool = false
var is_slice_2d_e2e: bool = false
var is_benchmark_2d: bool = false
var is_voxel_r11_e2e: bool = false
var is_voxel_r11_windmill_demo: bool = false
var is_voxel_r12_town_e2e: bool = false
var is_voxel_r13_town_e2e: bool = false
var is_voxel_r14_interiors_e2e: bool = false
var is_voxel_r15_mondstadt_e2e: bool = false
var is_voxel_r16_freecam_e2e: bool = false
var is_voxel_r17_topdown_e2e: bool = false
var is_voxel_r18_xc2_e2e: bool = false
var is_voxel_r19_capture: bool = false
var r19_out_dir: String = ""
var is_voxel_r19_char_showcase: bool = false
var r19_char_out_dir: String = ""
var live_web_port: int = 0
var story_mode: bool = true
var preview_path: String = ""
var capture_dir: String = ""
var benchmark_done_town: bool = false
var benchmark_results: Dictionary = {}

# Town spawn state: "south_entrance" -> (0,0,+26) facing North, "north_return" -> (0,0,-27) facing South
var town_spawn_mode: String = "south_entrance"
var battles_won: int = 0
var talked_morris: bool = false
var talked_mia: bool = false

# Prologue story progression state (used when story_mode == true)
var prologue_stage: String = "p0_s01_morris"
var story_flags: Dictionary = {}
var key_items: Array[String] = []
var unlocked_cgs: Array[String] = []
var active_encounter_id: String = "legacy_slice"

# Shared Party & Combat State
var limit_gauge: float = 0.0 # 0.0 .. 100.0
var party: Array[Dictionary] = []
var inventory: Array[Dictionary] = []

# Round 18 Town RPG Economy, Gear, Alchemy, Bounties & Treasure Chests
var gold: int = 320
var equipped_weapons: Array[String] = ["oak_staff", "bronze_blade", "light_grimoire"]
var equipped_armors: Array[String] = ["leather_jerkin", "traveler_tunic", "cloth_robe"]
var owned_gear: Array[String] = [
	"oak_staff", "bronze_blade", "light_grimoire",
	"leather_jerkin", "traveler_tunic", "cloth_robe",
]
var opened_chests: Dictionary = {}
var accepted_bounties: Array[String] = []
var completed_bounties: Array[String] = []
var bounty_progress: Dictionary = {}
var total_inn_rests: int = 0
var total_syntheses: int = 0

const WEAPON_ARMOR_CATALOG := {
	"bronze_blade": {
		"id": "bronze_blade",
		"name": "青铜长剑",
		"slot": "weapon",
		"price": 0,
		"atk_bonus": 0,
		"def_bonus": 0,
		"hp_bonus": 0,
		"preferred_member": "aren",
		"usable_by": ["aren", "baron"],
		"shop_listed": false,
		"desc": "艾伦随身佩带的训练用青铜长剑",
	},
	"oak_staff": {
		"id": "oak_staff",
		"name": "栎木重杖",
		"slot": "weapon",
		"price": 0,
		"atk_bonus": 0,
		"def_bonus": 0,
		"hp_bonus": 0,
		"preferred_member": "baron",
		"usable_by": ["baron", "lina"],
		"shop_listed": false,
		"desc": "巴隆持有的坚韧栎木重战杖",
	},
	"light_grimoire": {
		"id": "light_grimoire",
		"name": "微光圣典",
		"slot": "weapon",
		"price": 0,
		"atk_bonus": 0,
		"def_bonus": 0,
		"hp_bonus": 0,
		"preferred_member": "lina",
		"usable_by": ["lina"],
		"shop_listed": false,
		"desc": "莉娜研习的白魔导士祈祷典籍",
	},
	"traveler_tunic": {
		"id": "traveler_tunic",
		"name": "旅者轻甲",
		"slot": "armor",
		"price": 0,
		"atk_bonus": 0,
		"def_bonus": 0,
		"hp_bonus": 0,
		"preferred_member": "aren",
		"usable_by": ["aren", "baron", "lina"],
		"shop_listed": false,
		"desc": "轻便耐穿的晨风镇旅者外套",
	},
	"leather_jerkin": {
		"id": "leather_jerkin",
		"name": "厚革胸甲",
		"slot": "armor",
		"price": 0,
		"atk_bonus": 0,
		"def_bonus": 0,
		"hp_bonus": 0,
		"preferred_member": "baron",
		"usable_by": ["baron", "aren"],
		"shop_listed": false,
		"desc": "以鞣制硬牛皮缝制的护胸皮甲",
	},
	"cloth_robe": {
		"id": "cloth_robe",
		"name": "修女布袍",
		"slot": "armor",
		"price": 0,
		"atk_bonus": 0,
		"def_bonus": 0,
		"hp_bonus": 0,
		"preferred_member": "lina",
		"usable_by": ["lina", "aren"],
		"shop_listed": false,
		"desc": "晨风圣堂织制的素雅亚麻长袍",
	},
	"windsteel_sword": {
		"id": "windsteel_sword",
		"name": "风钢骑士剑",
		"slot": "weapon",
		"price": 140,
		"atk_bonus": 12,
		"def_bonus": 0,
		"hp_bonus": 0,
		"preferred_member": "aren",
		"usable_by": ["aren", "baron"],
		"shop_listed": true,
		"desc": "锻入翠风矿的骑士长剑，攻击 +12",
	},
	"watch_spear": {
		"id": "watch_spear",
		"name": "精铁守望枪",
		"slot": "weapon",
		"price": 150,
		"atk_bonus": 15,
		"def_bonus": 4,
		"hp_bonus": 0,
		"preferred_member": "baron",
		"usable_by": ["baron", "aren"],
		"shop_listed": true,
		"desc": "城卫队制式精铁长戟，攻击 +15 防御 +4",
	},
	"starlight_wand": {
		"id": "starlight_wand",
		"name": "星辉魔杖",
		"slot": "weapon",
		"price": 180,
		"atk_bonus": 18,
		"def_bonus": 0,
		"hp_bonus": 15,
		"preferred_member": "lina",
		"usable_by": ["lina"],
		"shop_listed": true,
		"desc": "嵌有风铃水晶的法杖，攻击 +18 生命 +15",
	},
	"mythril_edge": {
		"id": "mythril_edge",
		"name": "晨风秘银刃",
		"slot": "weapon",
		"price": 280,
		"atk_bonus": 24,
		"def_bonus": 2,
		"hp_bonus": 0,
		"preferred_member": "aren",
		"usable_by": ["aren", "baron"],
		"shop_listed": true,
		"desc": "高阶秘银锻造的名剑，攻击 +24 防御 +2",
	},
	"nightwatch_leather": {
		"id": "nightwatch_leather",
		"name": "守夜人皮甲",
		"slot": "armor",
		"price": 110,
		"atk_bonus": 0,
		"def_bonus": 10,
		"hp_bonus": 30,
		"preferred_member": "aren",
		"usable_by": ["aren", "baron", "lina"],
		"shop_listed": true,
		"desc": "游侠与巡逻剑士爱用的轻甲，防御 +10 生命 +30",
	},
	"archon_robe": {
		"id": "archon_robe",
		"name": "风语圣堂法袍",
		"slot": "armor",
		"price": 165,
		"atk_bonus": 4,
		"def_bonus": 14,
		"hp_bonus": 35,
		"preferred_member": "lina",
		"usable_by": ["lina", "aren"],
		"shop_listed": true,
		"desc": "轻盈而坚韧的祈祷法袍，攻击 +4 防御 +14 生命 +35",
	},
	"windbell_plate": {
		"id": "windbell_plate",
		"name": "风铃骑士胸甲",
		"slot": "armor",
		"price": 220,
		"atk_bonus": 0,
		"def_bonus": 20,
		"hp_bonus": 55,
		"preferred_member": "baron",
		"usable_by": ["baron", "aren"],
		"shop_listed": true,
		"desc": "镌刻风铃徽记的重甲，防御 +20 生命 +55",
	},
	"windbell_crest": {
		"id": "windbell_crest",
		"name": "精工风铃徽章",
		"slot": "armor",
		"price": 0,
		"atk_bonus": 8,
		"def_bonus": 12,
		"hp_bonus": 40,
		"preferred_member": "aren",
		"usable_by": ["aren", "baron", "lina"],
		"shop_listed": false,
		"chest_exclusive": true,
		"desc": "宝箱珍藏的风铃守护护甲饰件，攻击 +8 防御 +12 生命 +40",
	},
}

const ITEM_SHOP_CATALOG := {
	"herb": {
		"id": "herb",
		"name": "治疗草药",
		"price": 40,
		"heal_hp": 85,
		"heal_mp": 0,
		"scope": "single",
		"shop_listed": true,
		"desc": "恢复单体 85 HP",
	},
	"honey_bread": {
		"id": "honey_bread",
		"name": "蜂蜜烤面包",
		"price": 55,
		"heal_hp": 70,
		"heal_mp": 0,
		"scope": "all",
		"shop_listed": true,
		"desc": "米娅招牌点心，全队恢复 70 HP",
	},
	"mint_salve": {
		"id": "mint_salve",
		"name": "蜜草药膏",
		"price": 60,
		"heal_hp": 110,
		"heal_mp": 10,
		"scope": "single",
		"shop_listed": true,
		"desc": "清凉舒缓药膏，恢复单体 110 HP 与 10 MP",
	},
	"ether": {
		"id": "ether",
		"name": "魔力以太",
		"price": 65,
		"heal_hp": 0,
		"heal_mp": 35,
		"scope": "single",
		"shop_listed": true,
		"desc": "恢复单体 35 MP",
	},
	"hi_potion": {
		"id": "hi_potion",
		"name": "高级回春药",
		"price": 95,
		"heal_hp": 200,
		"heal_mp": 0,
		"scope": "single",
		"shop_listed": true,
		"desc": "恢复单体 200 HP",
	},
	"wind_elixir": {
		"id": "wind_elixir",
		"name": "晨风圣露",
		"price": 150,
		"heal_hp": 120,
		"heal_mp": 25,
		"scope": "all",
		"shop_listed": true,
		"desc": "炼金精萃圣露，全队恢复 120 HP 与 25 MP",
	},
}

const ALCHEMY_RECIPES := {
	"recipe_mint_salve": {
		"id": "recipe_mint_salve",
		"name": "精炼蜜草药膏",
		"ingredients": {"herb": 1},
		"gold_cost": 15,
		"output_id": "mint_salve",
		"output_name": "蜜草药膏",
		"output_qty": 1,
		"desc": "1 治疗草药 + 15G -> 1 蜜草药膏（单体 110 HP + 10 MP）",
	},
	"recipe_hi_potion": {
		"id": "recipe_hi_potion",
		"name": "浓缩回春药",
		"ingredients": {"herb": 2},
		"gold_cost": 20,
		"output_id": "hi_potion",
		"output_name": "高级回春药",
		"output_qty": 1,
		"desc": "2 治疗草药 + 20G -> 1 高级回春药（单体 200 HP）",
	},
	"recipe_wind_elixir": {
		"id": "recipe_wind_elixir",
		"name": "调和晨风圣露",
		"ingredients": {"herb": 2, "ether": 1},
		"gold_cost": 30,
		"output_id": "wind_elixir",
		"output_name": "晨风圣露",
		"output_qty": 1,
		"desc": "2 治疗草药 + 1 魔力以太 + 30G -> 1 晨风圣露（全队 120 HP + 25 MP）",
	},
	"recipe_honey_bread": {
		"id": "recipe_honey_bread",
		"name": "蜂香野餐面包",
		"ingredients": {"herb": 1},
		"gold_cost": 35,
		"output_id": "honey_bread",
		"output_name": "蜂蜜烤面包",
		"output_qty": 1,
		"desc": "1 治疗草药 + 35G -> 1 蜂蜜烤面包（全队 70 HP）",
	},
}

const GUILD_BOUNTIES := {
	"bounty_patrol_decks": {
		"id": "bounty_patrol_decks",
		"title": "登高巡检五层平台",
		"event_key": "patrol_high_deck",
		"target_count": 1,
		"reward_gold": 120,
		"reward_item_id": "hi_potion",
		"reward_item_qty": 1,
		"desc": "登上晨风主城高层圣台或风车栈台完成 1 次高空巡检",
	},
	"bounty_sky_glide": {
		"id": "bounty_sky_glide",
		"title": "风铃飞翔翼试飞",
		"event_key": "sky_glide",
		"target_count": 1,
		"reward_gold": 150,
		"reward_item_id": "wind_elixir",
		"reward_item_qty": 1,
		"desc": "从高层风车起飞台张开风铃滑翔翼飞跃主城广场",
	},
	"bounty_collect_herb": {
		"id": "bounty_collect_herb",
		"title": "草药补给征集令",
		"event_key": "collect_herb",
		"target_count": 4,
		"check_item_id": "herb",
		"reward_gold": 100,
		"reward_item_id": "",
		"reward_item_qty": 0,
		"desc": "行囊内保有或收集至少 4 份治疗草药以备商队补给",
	},
	"bounty_open_chests": {
		"id": "bounty_open_chests",
		"title": "寻觅晨风秘藏宝箱",
		"event_key": "open_chest",
		"target_count": 2,
		"reward_gold": 180,
		"reward_item_id": "",
		"reward_item_qty": 0,
		"desc": "在城内外探索并开启 2 只秘藏宝箱",
	},
}

var ui_theme: Theme = null
var _fade_layer: CanvasLayer = null
var _fade_rect: ColorRect = null
var _battle_trans_rect: TextureRect = null
var _battle_trans_mat: ShaderMaterial = null
var _transitioning: bool = false
var _qa_runner: AutoDemoRunner = null
var _qa_2d_runner: Node = null
var _qa_voxel_runner: Node = null
var _trans_placeholder_tex: Texture2D = null


func _ready() -> void:
	ui_scale = clampf(float(ProjectSettings.get_setting("game/ui/global_scale", 1.25)), 0.8, 1.8)
	_parse_cmdline()
	_init_theme()
	reset_campaign_state()
	_build_fade_overlay()
	if is_slice_2d_e2e or is_benchmark_2d:
		var qa_2d_path := "res://scripts/qa/verify_plan_a_2d_slice.gd"
		var abs_qa_2d := ProjectSettings.globalize_path(qa_2d_path)
		if ResourceLoader.exists(qa_2d_path) or FileAccess.file_exists(abs_qa_2d):
			var qa_scr := load(qa_2d_path) as Script
			if qa_scr != null:
				var qa_inst: Variant = qa_scr.new()
				if qa_inst is Node:
					_qa_2d_runner = qa_inst as Node
					_qa_2d_runner.name = "PlanA2DSliceVerifier"
					add_child(_qa_2d_runner)
					if _qa_2d_runner.has_method("start"):
						_qa_2d_runner.call("start")
					elif _qa_2d_runner.has_method("run"):
						_qa_2d_runner.call("run")
		else:
			push_warning("[GameState] Missing 2D QA verifier script: " + qa_2d_path)
	elif is_voxel_r19_char_showcase:
		var qa_r19c_path := "res://scripts/qa/capture_voxel_r19_chars.gd"
		var abs_qa_r19c := ProjectSettings.globalize_path(qa_r19c_path)
		if ResourceLoader.exists(qa_r19c_path) or FileAccess.file_exists(abs_qa_r19c):
			var qa_r19c_scr := load(qa_r19c_path) as Script
			if qa_r19c_scr != null:
				var qa_r19c_inst: Variant = qa_r19c_scr.new()
				if qa_r19c_inst is Node:
					_qa_voxel_runner = qa_r19c_inst as Node
					_qa_voxel_runner.name = "VoxelR19CharShowcaseCapture"
					add_child(_qa_voxel_runner)
					if _qa_voxel_runner.has_method("start"):
						_qa_voxel_runner.call("start")
		else:
			push_warning("[GameState] Missing Voxel R19 Char Showcase script: " + qa_r19c_path)
	elif is_voxel_r19_capture:
		var qa_r19_path := "res://scripts/qa/capture_voxel_r19_art_audit.gd"
		var abs_qa_r19 := ProjectSettings.globalize_path(qa_r19_path)
		if ResourceLoader.exists(qa_r19_path) or FileAccess.file_exists(abs_qa_r19):
			var qa_r19_scr := load(qa_r19_path) as Script
			if qa_r19_scr != null:
				var qa_r19_inst: Variant = qa_r19_scr.new()
				if qa_r19_inst is Node:
					_qa_voxel_runner = qa_r19_inst as Node
					_qa_voxel_runner.name = "VoxelR19ArtAuditCapture"
					add_child(_qa_voxel_runner)
					if _qa_voxel_runner.has_method("start"):
						_qa_voxel_runner.call("start")
		else:
			push_warning("[GameState] Missing Voxel R19 Art Audit capture script: " + qa_r19_path)
	elif is_voxel_r18_xc2_e2e:
		var qa_r18_path := "res://scripts/qa/verify_voxel_r18_xc2_city.gd"
		var abs_qa_r18 := ProjectSettings.globalize_path(qa_r18_path)
		if ResourceLoader.exists(qa_r18_path) or FileAccess.file_exists(abs_qa_r18):
			var qa_r18_scr := load(qa_r18_path) as Script
			if qa_r18_scr != null:
				var qa_r18_inst: Variant = qa_r18_scr.new()
				if qa_r18_inst is Node:
					_qa_voxel_runner = qa_r18_inst as Node
					_qa_voxel_runner.name = "VoxelR18XC2CityVerifier"
					add_child(_qa_voxel_runner)
					if _qa_voxel_runner.has_method("start"):
						_qa_voxel_runner.call("start")
		else:
			push_warning("[GameState] Missing Voxel R18 XC2 City QA verifier script: " + qa_r18_path)
	elif is_voxel_r17_topdown_e2e:
		var qa_r17_path := "res://scripts/qa/verify_voxel_r17_topdown.gd"
		var abs_qa_r17 := ProjectSettings.globalize_path(qa_r17_path)
		if ResourceLoader.exists(qa_r17_path) or FileAccess.file_exists(abs_qa_r17):
			var qa_r17_scr := load(qa_r17_path) as Script
			if qa_r17_scr != null:
				var qa_r17_inst: Variant = qa_r17_scr.new()
				if qa_r17_inst is Node:
					_qa_voxel_runner = qa_r17_inst as Node
					_qa_voxel_runner.name = "VoxelR17TopdownVerifier"
					add_child(_qa_voxel_runner)
					if _qa_voxel_runner.has_method("start"):
						_qa_voxel_runner.call("start")
		else:
			push_warning("[GameState] Missing Voxel R17 Topdown QA verifier script: " + qa_r17_path)
	elif is_voxel_r16_freecam_e2e:
		var qa_r16_path := "res://scripts/qa/verify_voxel_r16_freecam.gd"
		var abs_qa_r16 := ProjectSettings.globalize_path(qa_r16_path)
		if ResourceLoader.exists(qa_r16_path) or FileAccess.file_exists(abs_qa_r16):
			var qa_r16_scr := load(qa_r16_path) as Script
			if qa_r16_scr != null:
				var qa_r16_inst: Variant = qa_r16_scr.new()
				if qa_r16_inst is Node:
					_qa_voxel_runner = qa_r16_inst as Node
					_qa_voxel_runner.name = "VoxelR16FreecamVerifier"
					add_child(_qa_voxel_runner)
					if _qa_voxel_runner.has_method("start"):
						_qa_voxel_runner.call("start")
		else:
			push_warning("[GameState] Missing Voxel R16 Free-Cam QA verifier script: " + qa_r16_path)
	elif is_voxel_r15_mondstadt_e2e:
		var qa_r15_path := "res://scripts/qa/verify_voxel_r15_mondstadt.gd"
		var abs_qa_r15 := ProjectSettings.globalize_path(qa_r15_path)
		if ResourceLoader.exists(qa_r15_path) or FileAccess.file_exists(abs_qa_r15):
			var qa_r15_scr := load(qa_r15_path) as Script
			if qa_r15_scr != null:
				var qa_r15_inst: Variant = qa_r15_scr.new()
				if qa_r15_inst is Node:
					_qa_voxel_runner = qa_r15_inst as Node
					_qa_voxel_runner.name = "VoxelR15MondstadtVerifier"
					add_child(_qa_voxel_runner)
					if _qa_voxel_runner.has_method("start"):
						_qa_voxel_runner.call("start")
		else:
			push_warning("[GameState] Missing Voxel R15 Mondstadt QA verifier script: " + qa_r15_path)
	elif is_voxel_r14_interiors_e2e:
		var qa_r14_path := "res://scripts/qa/verify_voxel_r14_interiors.gd"
		var abs_qa_r14 := ProjectSettings.globalize_path(qa_r14_path)
		if ResourceLoader.exists(qa_r14_path) or FileAccess.file_exists(abs_qa_r14):
			var qa_r14_scr := load(qa_r14_path) as Script
			if qa_r14_scr != null:
				var qa_r14_inst: Variant = qa_r14_scr.new()
				if qa_r14_inst is Node:
					_qa_voxel_runner = qa_r14_inst as Node
					_qa_voxel_runner.name = "VoxelR14InteriorsVerifier"
					add_child(_qa_voxel_runner)
					if _qa_voxel_runner.has_method("start"):
						_qa_voxel_runner.call("start")
		else:
			push_warning("[GameState] Missing Voxel R14 Interiors QA verifier script: " + qa_r14_path)
	elif is_voxel_r13_town_e2e:
		var qa_r13_path := "res://scripts/qa/verify_voxel_r13_town.gd"
		var abs_qa_r13 := ProjectSettings.globalize_path(qa_r13_path)
		if ResourceLoader.exists(qa_r13_path) or FileAccess.file_exists(abs_qa_r13):
			var qa_r13_scr := load(qa_r13_path) as Script
			if qa_r13_scr != null:
				var qa_r13_inst: Variant = qa_r13_scr.new()
				if qa_r13_inst is Node:
					_qa_voxel_runner = qa_r13_inst as Node
					_qa_voxel_runner.name = "VoxelR13TownVerifier"
					add_child(_qa_voxel_runner)
					if _qa_voxel_runner.has_method("start"):
						_qa_voxel_runner.call("start")
		else:
			push_warning("[GameState] Missing Voxel R13 Town QA verifier script: " + qa_r13_path)
	elif is_voxel_r12_town_e2e:
		var qa_r12_path := "res://scripts/qa/verify_voxel_r12_town.gd"
		var abs_qa_r12 := ProjectSettings.globalize_path(qa_r12_path)
		if ResourceLoader.exists(qa_r12_path) or FileAccess.file_exists(abs_qa_r12):
			var qa_r12_scr := load(qa_r12_path) as Script
			if qa_r12_scr != null:
				var qa_r12_inst: Variant = qa_r12_scr.new()
				if qa_r12_inst is Node:
					_qa_voxel_runner = qa_r12_inst as Node
					_qa_voxel_runner.name = "VoxelR12TownVerifier"
					add_child(_qa_voxel_runner)
					if _qa_voxel_runner.has_method("start"):
						_qa_voxel_runner.call("start")
		else:
			push_warning("[GameState] Missing Voxel R12 Town QA verifier script: " + qa_r12_path)
	elif is_voxel_r11_e2e or is_voxel_r11_windmill_demo:
		var qa_voxel_path := "res://scripts/qa/verify_voxel_r11.gd"
		var abs_qa_voxel := ProjectSettings.globalize_path(qa_voxel_path)
		if ResourceLoader.exists(qa_voxel_path) or FileAccess.file_exists(abs_qa_voxel):
			var qa_v_scr := load(qa_voxel_path) as Script
			if qa_v_scr != null:
				var qa_v_inst: Variant = qa_v_scr.new()
				if qa_v_inst is Node:
					_qa_voxel_runner = qa_v_inst as Node
					_qa_voxel_runner.name = "VoxelR11Verifier"
					add_child(_qa_voxel_runner)
					if _qa_voxel_runner.has_method("start"):
						_qa_voxel_runner.call("start")
		else:
			push_warning("[GameState] Missing Voxel R11 QA verifier script: " + qa_voxel_path)
	elif is_auto_demo or is_benchmark or is_verify_edge or is_prologue_auto or is_verify_3d_scenes or is_capture_r9_lookdev or not preview_path.is_empty():
		_qa_runner = AutoDemoRunner.new()
		_qa_runner.name = "AutoDemoRunner"
		add_child(_qa_runner)
		_qa_runner.start()
	if live_web_port > 0:
		var web_bridge := LiveWebBridge.new()
		web_bridge.name = "LiveWebBridge"
		add_child(web_bridge)
		web_bridge.setup(live_web_port)


func set_ui_scale(new_scale: float) -> void:
	var clamped := clampf(new_scale, 0.8, 1.8)
	if not is_equal_approx(ui_scale, clamped):
		ui_scale = clamped
		ui_scale_changed.emit(ui_scale)


func _parse_cmdline() -> void:
	var all_args: PackedStringArray = PackedStringArray()
	all_args.append_array(OS.get_cmdline_args())
	all_args.append_array(OS.get_cmdline_user_args())

	for i in range(all_args.size()):
		var arg := all_args[i]
		if arg == "--auto-demo":
			is_auto_demo = true
		elif arg == "--benchmark":
			is_benchmark = true
		elif arg == "--verify-edge":
			is_verify_edge = true
		elif arg == "--prologue-auto-play":
			is_prologue_auto = true
		elif arg == "--verify-3d-scenes":
			is_verify_3d_scenes = true
		elif arg == "--capture-r9-lookdev":
			is_capture_r9_lookdev = true
		elif arg == "--slice-2d-e2e":
			is_slice_2d_e2e = true
		elif arg == "--benchmark-2d":
			is_benchmark_2d = true
		elif arg == "--voxel-r11-e2e":
			is_voxel_r11_e2e = true
		elif arg == "--voxel-r11-windmill-demo":
			is_voxel_r11_windmill_demo = true
		elif arg == "--voxel-r12-town-e2e":
			is_voxel_r12_town_e2e = true
		elif arg == "--voxel-r13-town-e2e":
			is_voxel_r13_town_e2e = true
		elif arg == "--voxel-r14-interiors-e2e":
			is_voxel_r14_interiors_e2e = true
		elif arg == "--voxel-r15-mondstadt-e2e":
			is_voxel_r15_mondstadt_e2e = true
		elif arg == "--voxel-r16-freecam-e2e":
			is_voxel_r16_freecam_e2e = true
		elif arg == "--voxel-r17-topdown-e2e":
			is_voxel_r17_topdown_e2e = true
		elif arg == "--voxel-r18-xc2-e2e":
			is_voxel_r18_xc2_e2e = true
		elif arg == "--voxel-r19-capture":
			is_voxel_r19_capture = true
		elif arg.begins_with("--r19-out-dir="):
			r19_out_dir = arg.substr("--r19-out-dir=".length()).strip_edges()
		elif arg == "--r19-out-dir" and i + 1 < all_args.size():
			r19_out_dir = all_args[i + 1].strip_edges()
		elif arg == "--voxel-r19-char-showcase":
			is_voxel_r19_char_showcase = true
		elif arg.begins_with("--r19-char-out-dir="):
			r19_char_out_dir = arg.substr("--r19-char-out-dir=".length()).strip_edges()
		elif arg == "--r19-char-out-dir" and i + 1 < all_args.size():
			r19_char_out_dir = all_args[i + 1].strip_edges()
		elif arg.begins_with("--live-web-port="):
			var wp_str := arg.substr("--live-web-port=".length()).strip_edges()
			if wp_str.is_valid_int():
				live_web_port = maxi(0, int(wp_str))
		elif arg == "--live-web-port" and i + 1 < all_args.size():
			var wp_str2 := all_args[i + 1].strip_edges()
			if wp_str2.is_valid_int():
				live_web_port = maxi(0, int(wp_str2))
		elif arg.begins_with("--ui-scale="):
			var scale_str := arg.substr("--ui-scale=".length()).strip_edges()
			if scale_str.is_valid_float():
				ui_scale = clampf(float(scale_str), 0.8, 1.8)
		elif arg == "--ui-scale" and i + 1 < all_args.size():
			var scale_str2 := all_args[i + 1].strip_edges()
			if scale_str2.is_valid_float():
				ui_scale = clampf(float(scale_str2), 0.8, 1.8)
		elif arg.begins_with("--preview="):
			preview_path = arg.substr("--preview=".length()).strip_edges()
		elif arg == "--capture-screenshots":
			if capture_dir.is_empty():
				capture_dir = ProjectSettings.globalize_path("res://../deliverables/screenshots")
		elif arg.begins_with("--capture-dir="):
			capture_dir = arg.substr("--capture-dir=".length()).strip_edges()
		elif arg == "--capture-dir" and i + 1 < all_args.size():
			capture_dir = all_args[i + 1].strip_edges()

	var has_legacy_flag := false
	for legacy_flag in [
		"--dump-camera-audit",
		"--export-whitebox-passes",
		"--verify-stage-a",
		"--verify-bg-fidelity",
		"--capture-r4-stills",
		"--capture-r4-p2",
		"--r4-walk-demo",
		"--r4-full-tour",
		"--capture-after",
		"--capture-spacing-test",
		"--capture-r6",
		"--capture-r4-p2-battle",
		"--capture-r4-p2-lineup",
		"--capture-r7-before",
		"--capture-r7-preview",
	]:
		if legacy_flag in all_args:
			has_legacy_flag = true
			break

	if is_prologue_auto or is_slice_2d_e2e or is_voxel_r11_e2e or is_voxel_r12_town_e2e or is_voxel_r13_town_e2e or is_voxel_r14_interiors_e2e or is_voxel_r15_mondstadt_e2e or is_voxel_r16_freecam_e2e or is_voxel_r17_topdown_e2e or is_voxel_r18_xc2_e2e or is_voxel_r19_capture or is_voxel_r19_char_showcase:
		story_mode = true
	elif is_voxel_r11_windmill_demo or is_auto_demo or is_benchmark or is_benchmark_2d or is_verify_edge or is_verify_3d_scenes or is_capture_r9_lookdev or not preview_path.is_empty() or not capture_dir.is_empty() or has_legacy_flag:
		story_mode = false
	else:
		story_mode = true

	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)

	if is_auto_demo or is_benchmark or is_prologue_auto or is_verify_3d_scenes or is_capture_r9_lookdev or is_slice_2d_e2e or is_benchmark_2d or is_voxel_r11_e2e or is_voxel_r11_windmill_demo or is_voxel_r12_town_e2e or is_voxel_r13_town_e2e or is_voxel_r14_interiors_e2e or is_voxel_r15_mondstadt_e2e or is_voxel_r16_freecam_e2e or is_voxel_r17_topdown_e2e or is_voxel_r18_xc2_e2e or is_voxel_r19_capture or is_voxel_r19_char_showcase or not capture_dir.is_empty() or live_web_port > 0:
		if DisplayServer.window_get_size() != Vector2i(1920, 1080) and not DisplayServer.get_name().to_lower().contains("headless"):
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			DisplayServer.window_set_position(Vector2i(0, 0))
			DisplayServer.window_set_size(Vector2i(1920, 1080))

	if is_voxel_r19_char_showcase:
		print("[GameState] Mode = VOXEL-R19-CHAR-SHOWCASE | ui_scale = %.2f | r19_char_out_dir = %s" % [ui_scale, r19_char_out_dir])
	elif is_voxel_r19_capture:
		print("[GameState] Mode = VOXEL-R19-ART-AUDIT-CAPTURE | story_mode = true | ui_scale = %.2f | r19_out_dir = %s" % [ui_scale, r19_out_dir])
	elif is_voxel_r18_xc2_e2e:
		print("[GameState] Mode = VOXEL-R18-XC2-E2E | story_mode = true | ui_scale = %.2f" % ui_scale)
	elif is_voxel_r17_topdown_e2e:
		print("[GameState] Mode = VOXEL-R17-TOPDOWN-E2E | story_mode = true | ui_scale = %.2f" % ui_scale)
	elif is_voxel_r16_freecam_e2e:
		print("[GameState] Mode = VOXEL-R16-FREECAM-E2E | story_mode = true | ui_scale = %.2f" % ui_scale)
	elif is_voxel_r15_mondstadt_e2e:
		print("[GameState] Mode = VOXEL-R15-MONDSTADT-E2E | story_mode = true | ui_scale = %.2f" % ui_scale)
	elif is_voxel_r14_interiors_e2e:
		print("[GameState] Mode = VOXEL-R14-INTERIORS-E2E | story_mode = true | ui_scale = %.2f" % ui_scale)
	elif is_voxel_r13_town_e2e:
		print("[GameState] Mode = VOXEL-R13-TOWN-E2E | story_mode = true | ui_scale = %.2f" % ui_scale)
	elif is_voxel_r12_town_e2e:
		print("[GameState] Mode = VOXEL-R12-TOWN-E2E | story_mode = true | ui_scale = %.2f" % ui_scale)
	elif is_voxel_r11_e2e:
		print("[GameState] Mode = VOXEL-R11-E2E | story_mode = true | ui_scale = %.2f" % ui_scale)
	elif is_voxel_r11_windmill_demo:
		print("[GameState] Mode = VOXEL-R11-WINDMILL-DEMO | story_mode = false | ui_scale = %.2f" % ui_scale)
	elif is_slice_2d_e2e:
		print("[GameState] Mode = SLICE-2D-E2E | story_mode = true | ui_scale = %.2f | capture_dir = %s" % [ui_scale, capture_dir])
	elif is_benchmark_2d:
		print("[GameState] Mode = BENCHMARK-2D | ui_scale = %.2f" % ui_scale)
	elif is_prologue_auto:
		print("[GameState] Mode = PROLOGUE-AUTO-PLAY | story_mode = true | ui_scale = %.2f | capture_dir = %s" % [ui_scale, capture_dir])
	elif is_verify_3d_scenes:
		print("[GameState] Mode = VERIFY-3D-SCENES | ui_scale = %.2f" % ui_scale)
	elif is_capture_r9_lookdev:
		print("[GameState] Mode = CAPTURE-R9-LOOKDEV | ui_scale = %.2f" % ui_scale)
	elif is_auto_demo:
		print("[GameState] Mode = AUTO-DEMO | ui_scale = %.2f | capture_dir = %s" % [ui_scale, capture_dir])
	elif is_benchmark:
		print("[GameState] Mode = BENCHMARK | ui_scale = %.2f" % ui_scale)


func _init_theme() -> void:
	if ResourceLoader.exists(THEME_PATH):
		var loaded := ResourceLoader.load(THEME_PATH) as Theme
		if loaded != null:
			ui_theme = loaded
			return

	push_warning("[GameState] windbell_parchment_theme.tres not loaded; building runtime parchment fallback.")
	ui_theme = Theme.new()
	var font_res: Font = null
	for fpath in [FONT_PATH, FALLBACK_FONT_PATH]:
		if ResourceLoader.exists(fpath):
			var base_font := ResourceLoader.load(fpath) as FontFile
			if base_font != null:
				font_res = base_font
				break
	if font_res == null:
		var sys_f := SystemFont.new()
		sys_f.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "Noto Sans SC"])
		font_res = sys_f

	ui_theme.default_font = font_res
	ui_theme.default_font_size = 21

	var panel_sb := make_parchment_panel_style()
	ui_theme.set_stylebox("panel", "PanelContainer", panel_sb)
	ui_theme.set_stylebox("panel", "Panel", panel_sb)

	var btn_normal := make_button_style(Color("#F1E3C5"), Color("#4B3323"), 2)
	var btn_hover := make_button_style(Color("#E9B85C"), Color("#5E3415"), 2)
	var btn_pressed := make_button_style(Color("#D8A042"), Color("#4B3323"), 3)
	var btn_disabled := make_button_style(Color("#C9BDA7"), Color("#7B6F5F"), 1)

	ui_theme.set_stylebox("normal", "Button", btn_normal)
	ui_theme.set_stylebox("hover", "Button", btn_hover)
	ui_theme.set_stylebox("focus", "Button", btn_hover)
	ui_theme.set_stylebox("pressed", "Button", btn_pressed)
	ui_theme.set_stylebox("disabled", "Button", btn_disabled)
	ui_theme.set_color("font_color", "Button", Color("#2A1E1B"))
	ui_theme.set_color("font_hover_color", "Button", Color("#7D3E0A"))
	ui_theme.set_color("font_focus_color", "Button", Color("#7D3E0A"))
	ui_theme.set_color("font_pressed_color", "Button", Color("#2A1E1B"))
	ui_theme.set_color("font_disabled_color", "Button", Color("#6E6257"))
	ui_theme.set_color("font_color", "Label", Color("#2A1E1B"))


static func make_parchment_panel_style(radius: int = 8, border_col: Color = Color("#4B3323"), alpha: float = 0.98) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.945, 0.890, 0.773, alpha) # #F1E3C5 warm parchment
	sb.border_color = border_col
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	return sb


static func make_button_style(bg: Color, border: Color, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func reset_campaign_state() -> void:
	town_spawn_mode = "south_entrance"
	battles_won = 0
	talked_morris = false
	talked_mia = false
	prologue_stage = "p0_s01_morris"
	story_flags = {}
	key_items.clear()
	unlocked_cgs.clear()
	active_encounter_id = "legacy_slice"
	limit_gauge = 0.0
	party = [
		{
			"id": "baron",
			"name": "巴隆",
			"role": "重装铁卫",
			"max_hp": 230,
			"hp": 230,
			"max_mp": 30,
			"mp": 30,
			"atk": 32,
			"def": 22,
			"spd": 12,
			"model_path": "res://assets/models/chars/char_baron.glb",
			"battle_pos": Vector3(3.3, 0.0, -1.6),
			"skill_name": "铁卫震击",
			"skill_mp": 10,
			"skill_desc": "强力锤击单体并进入防御姿态"
		},
		{
			"id": "aren",
			"name": "艾伦",
			"role": "少年剑士",
			"max_hp": 180,
			"hp": 180,
			"max_mp": 45,
			"mp": 45,
			"atk": 38,
			"def": 14,
			"spd": 19,
			"model_path": "res://assets/models/chars/char_aren.glb",
			"battle_pos": Vector3(3.8, 0.0, 0.1),
			"skill_name": "烈风斩",
			"skill_mp": 12,
			"skill_desc": "风刃连斩敌方单体造成 1.85 倍伤害"
		},
		{
			"id": "lina",
			"name": "莉娜",
			"role": "白魔导士",
			"max_hp": 145,
			"hp": 145,
			"max_mp": 75,
			"mp": 75,
			"atk": 20,
			"def": 12,
			"spd": 15,
			"model_path": "res://assets/models/chars/char_lina.glb",
			"battle_pos": Vector3(4.3, 0.0, 1.8),
			"skill_name": "星辉愈疗",
			"skill_mp": 14,
			"skill_desc": "为我方全员恢复 75 点生命值"
		}
	]
	inventory = [
		{"id": "herb", "name": "治疗草药", "count": 4, "heal_hp": 85, "heal_mp": 0, "desc": "恢复单体 85 HP"},
		{"id": "ether", "name": "魔力以太", "count": 3, "heal_hp": 0, "heal_mp": 35, "desc": "恢复单体 35 MP"}
	]
	gold = 320
	equipped_weapons = ["oak_staff", "bronze_blade", "light_grimoire"]
	equipped_armors = ["leather_jerkin", "traveler_tunic", "cloth_robe"]
	owned_gear = [
		"oak_staff", "bronze_blade", "light_grimoire",
		"leather_jerkin", "traveler_tunic", "cloth_robe",
	]
	opened_chests = {}
	accepted_bounties.clear()
	completed_bounties.clear()
	bounty_progress = {}
	total_inn_rests = 0
	total_syntheses = 0
	state_changed.emit()


func restore_party_for_retry() -> void:
	for m in party:
		m["hp"] = m["max_hp"]
		m["mp"] = m["max_mp"]
	limit_gauge = clamp(limit_gauge, 0.0, 100.0)
	state_changed.emit()


func add_limit(amount: float) -> void:
	limit_gauge = clamp(limit_gauge + amount, 0.0, 100.0)
	state_changed.emit()


func consume_item(item_id: String) -> Dictionary:
	for item in inventory:
		if item["id"] == item_id and int(item["count"]) > 0:
			item["count"] = int(item["count"]) - 1
			state_changed.emit()
			return item
	return {}


func set_story_flag(flag_name: String, val: Variant = true) -> void:
	var clean := flag_name.strip_edges()
	if clean.is_empty():
		return
	story_flags[clean] = val
	state_changed.emit()


func get_story_flag(flag_name: String, default_val: Variant = false) -> Variant:
	return story_flags.get(flag_name, default_val)


func add_key_item(item_name: String) -> void:
	var clean := item_name.strip_edges()
	if clean.is_empty():
		return
	if not (clean in key_items):
		key_items.append(clean)
		state_changed.emit()


func unlock_cg(cg_id: String) -> void:
	var clean := cg_id.strip_edges()
	if clean.is_empty():
		return
	if not (clean in unlocked_cgs):
		unlocked_cgs.append(clean)
		state_changed.emit()


func save_prologue_clear(save_path: String = "user://prologue_clear_save.json") -> bool:
	var payload := {
		"act_id": "act0_prologue",
		"prologue_stage": prologue_stage,
		"story_flags": story_flags.duplicate(true),
		"key_items": Array(key_items),
		"unlocked_cgs": Array(unlocked_cgs),
		"battles_won": battles_won,
		"saved_at_unix": Time.get_unix_time_from_system(),
	}
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		push_warning("[GameState] Failed to save prologue clear state: " + save_path)
		return false
	f.store_string(JSON.stringify(payload, "  "))
	f.close()
	print("[GameState] Saved prologue clear state -> ", save_path)
	return true


func _build_fade_overlay() -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 100
	add_child(_fade_layer)
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.08, 0.06, 0.05, 0.0)
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_layer.add_child(_fade_rect)

	_battle_trans_rect = TextureRect.new()
	_battle_trans_rect.name = "BattleWindTransitionOverlay"
	_battle_trans_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_battle_trans_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_battle_trans_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_battle_trans_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_battle_trans_rect.visible = false
	_fade_layer.add_child(_battle_trans_rect)


func _ensure_battle_trans_material() -> ShaderMaterial:
	if _battle_trans_mat != null:
		return _battle_trans_mat
	if ResourceLoader.exists(BATTLE_TRANSITION_SHADER_PATH):
		var sh := ResourceLoader.load(BATTLE_TRANSITION_SHADER_PATH) as Shader
		if sh != null:
			_battle_trans_mat = ShaderMaterial.new()
			_battle_trans_mat.shader = sh
			_battle_trans_mat.set_shader_parameter("u_wind_color_a", Color("#47B89A"))
			_battle_trans_mat.set_shader_parameter("u_wind_color_b", Color("#F5C760"))
			_battle_trans_mat.set_shader_parameter("u_use_live_screen", false)
			_battle_trans_mat.set_shader_parameter("u_progress", 0.0)
	return _battle_trans_mat


func _get_trans_placeholder_texture() -> Texture2D:
	if _trans_placeholder_tex != null:
		return _trans_placeholder_tex
	var placeholder_img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	placeholder_img.fill(Color.WHITE)
	_trans_placeholder_tex = ImageTexture.create_from_image(placeholder_img)
	return _trans_placeholder_tex


func _capture_viewport_texture() -> Texture2D:
	if DisplayServer.get_name() != "headless":
		var vp := get_viewport()
		if vp != null:
			var vp_tex := vp.get_texture()
			if vp_tex != null:
				var img := vp_tex.get_image()
				if img != null and not img.is_empty():
					return ImageTexture.create_from_image(img)
	var fallback_img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	fallback_img.fill(Color("#E8DCC4"))
	return ImageTexture.create_from_image(fallback_img)


func transition_to_scene(scene_path: String, fade_time: float = 0.28) -> void:
	if _transitioning:
		return
	_transitioning = true
	if _battle_trans_rect != null:
		_battle_trans_rect.visible = false
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(_fade_rect, "color:a", 1.0, fade_time)
	await tw.finished
	var err := get_tree().change_scene_to_file(scene_path)
	if err != OK:
		push_error("[GameState] Failed to change scene to %s (err=%d)" % [scene_path, err])
	await get_tree().process_frame
	var tw_in := create_tween()
	tw_in.set_ignore_time_scale(true)
	tw_in.tween_property(_fade_rect, "color:a", 0.0, fade_time)
	await tw_in.finished
	_transitioning = false


func transition_to_battle(scene_path: String = BATTLE_SCENE_PATH, duration_sec: float = 1.02) -> void:
	if _transitioning:
		return
	_transitioning = true
	var total_dur := maxf(0.20, duration_sec)
	var phase1_dur := total_dur * 0.54
	var phase2_dur := total_dur * 0.46

	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		var battle_bgm := "battle_boss" if active_encounter_id == "p0_s05_ranger_captain" else "battle_normal"
		if am.has_method("play_sfx"):
			am.call("play_sfx", "battle_transition")
		if am.has_method("play_bgm"):
			am.call("play_bgm", battle_bgm, 0.95)
		if am.has_method("set_ambient_mode"):
			am.call("set_ambient_mode", "field", 0.95)

	var mat := _ensure_battle_trans_material()
	if mat != null and _battle_trans_rect != null:
		var is_headless := DisplayServer.get_name().to_lower().contains("headless")
		if not is_headless:
			var placeholder := _get_trans_placeholder_texture()
			_battle_trans_rect.texture = placeholder
			mat.set_shader_parameter("screen_tex", placeholder)
			mat.set_shader_parameter("u_use_live_screen", true)
		else:
			var shot_tex := _capture_viewport_texture()
			_battle_trans_rect.texture = shot_tex
			mat.set_shader_parameter("screen_tex", shot_tex)
			mat.set_shader_parameter("u_use_live_screen", false)
		mat.set_shader_parameter("u_progress", 0.0)
		_battle_trans_rect.material = mat
		_battle_trans_rect.modulate = Color.WHITE
		_battle_trans_rect.visible = true

		var tw_in := create_tween()
		tw_in.set_ignore_time_scale(true)
		tw_in.tween_method(func(p: float): mat.set_shader_parameter("u_progress", p), 0.0, 0.55, phase1_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await tw_in.finished

		var err := get_tree().change_scene_to_file(scene_path)
		if err != OK:
			push_error("[GameState] Failed to change scene to %s (err=%d)" % [scene_path, err])
		await get_tree().process_frame

		mat.set_shader_parameter("u_use_live_screen", false)
		var tw_out := create_tween()
		tw_out.set_ignore_time_scale(true)
		tw_out.tween_method(func(p: float): mat.set_shader_parameter("u_progress", p), 0.55, 1.0, phase2_dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		await tw_out.finished

		mat.set_shader_parameter("u_use_live_screen", false)
		_battle_trans_rect.visible = false
		_battle_trans_rect.texture = null
	else:
		# Graceful Morningwind turquoise-tinted fallback when battle_wind_transition.gdshader is absent
		_fade_rect.color = Color(0.18, 0.36, 0.31, 0.0)
		var tw_fb_in := create_tween()
		tw_fb_in.set_ignore_time_scale(true)
		tw_fb_in.tween_property(_fade_rect, "color:a", 1.0, phase1_dur)
		await tw_fb_in.finished
		var err := get_tree().change_scene_to_file(scene_path)
		if err != OK:
			push_error("[GameState] Failed to change scene to %s (err=%d)" % [scene_path, err])
		await get_tree().process_frame
		var tw_fb_out := create_tween()
		tw_fb_out.set_ignore_time_scale(true)
		tw_fb_out.tween_property(_fade_rect, "color:a", 0.0, phase2_dur)
		await tw_fb_out.finished
		_fade_rect.color = Color(0.08, 0.06, 0.05, 0.0)

	_transitioning = false


func preview_battle_transition(progress: float) -> void:
	if progress < 0.0:
		if _battle_trans_rect != null:
			_battle_trans_rect.visible = false
			_battle_trans_rect.texture = null
		if _fade_rect != null:
			_fade_rect.color = Color(0.08, 0.06, 0.05, 0.0)
		return

	var clamped := clampf(progress, 0.0, 1.0)
	var mat := _ensure_battle_trans_material()
	if mat != null and _battle_trans_rect != null:
		mat.set_shader_parameter("u_use_live_screen", false)
		if not _battle_trans_rect.visible or _battle_trans_rect.texture == null:
			var shot_tex := _capture_viewport_texture()
			_battle_trans_rect.texture = shot_tex
			mat.set_shader_parameter("screen_tex", shot_tex)
		_battle_trans_rect.material = mat
		_battle_trans_rect.modulate = Color.WHITE
		mat.set_shader_parameter("u_progress", clamped)
		_battle_trans_rect.visible = true
	elif _fade_rect != null:
		var alpha := 1.0 - absf(clamped - 0.52) / 0.52
		_fade_rect.color = Color(0.18, 0.36, 0.31, clampf(alpha, 0.0, 0.92))


func capture_screenshot(filename: String) -> String:
	if capture_dir.is_empty():
		return ""
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		push_warning("[GameState] Null viewport image for capture: " + filename)
		return ""
	var out_path := capture_dir.path_join(filename)
	var err := img.save_png(out_path)
	if err != OK:
		push_error("[GameState] Failed saving screenshot %s (err=%d)" % [out_path, err])
		return ""
	print("[CAPTURE] Saved 1080p screenshot: ", out_path, " (", img.get_width(), "x", img.get_height(), ")")
	return out_path


# ---------------------------------------------------------------------------
# Round 18 Town RPG System (Gold, Gear, Shops, Alchemy, Inn, Cathedral, Bounties, Chests)
# ---------------------------------------------------------------------------

func get_member_index_by_id(member_id: String) -> int:
	for i in range(party.size()):
		if str(party[i].get("id", "")) == member_id:
			return i
	return -1


func _resolve_gear_target_member_idx(gear_id: String, requested_idx: int) -> int:
	var gear: Dictionary = WEAPON_ARMOR_CATALOG.get(gear_id, {})
	if gear.is_empty() or party.is_empty():
		return -1
	var usable_by: Array = gear.get("usable_by", []) as Array
	if requested_idx >= 0 and requested_idx < party.size():
		var req_id := str(party[requested_idx].get("id", ""))
		if usable_by.is_empty() or (req_id in usable_by):
			return requested_idx
	var pref_id := str(gear.get("preferred_member", ""))
	var pref_idx := get_member_index_by_id(pref_id)
	if pref_idx >= 0:
		return pref_idx
	for uid in usable_by:
		var idx := get_member_index_by_id(str(uid))
		if idx >= 0:
			return idx
	return 0


func get_member_effective_stats(member_idx: int) -> Dictionary:
	if member_idx < 0 or member_idx >= party.size():
		return {}
	var m: Dictionary = party[member_idx]
	var weapon_id := equipped_weapons[member_idx] if member_idx < equipped_weapons.size() else ""
	var armor_id := equipped_armors[member_idx] if member_idx < equipped_armors.size() else ""
	var weapon_data: Dictionary = WEAPON_ARMOR_CATALOG.get(weapon_id, {})
	var armor_data: Dictionary = WEAPON_ARMOR_CATALOG.get(armor_id, {})

	var w_atk := int(weapon_data.get("atk_bonus", 0))
	var w_def := int(weapon_data.get("def_bonus", 0))
	var w_hp := int(weapon_data.get("hp_bonus", 0))
	var a_atk := int(armor_data.get("atk_bonus", 0))
	var a_def := int(armor_data.get("def_bonus", 0))
	var a_hp := int(armor_data.get("hp_bonus", 0))

	var atk_bonus := w_atk + a_atk
	var def_bonus := w_def + a_def
	var hp_bonus := w_hp + a_hp

	var base_max_hp := int(m.get("max_hp", 100))
	var base_hp := int(m.get("hp", base_max_hp))
	var base_max_mp := int(m.get("max_mp", 20))
	var base_mp := int(m.get("mp", base_max_mp))
	var base_atk := int(m.get("atk", 10))
	var base_def := int(m.get("def", 10))
	var base_spd := int(m.get("spd", 10))

	var eff_max_hp := base_max_hp + hp_bonus
	var eff_hp := eff_max_hp if base_hp >= base_max_hp else mini(eff_max_hp, base_hp)

	return {
		"member_idx": member_idx,
		"id": str(m.get("id", "")),
		"name": str(m.get("name", "")),
		"role": str(m.get("role", "")),
		"base_hp": base_hp,
		"base_max_hp": base_max_hp,
		"hp": eff_hp,
		"max_hp": eff_max_hp,
		"mp": base_mp,
		"max_mp": base_max_mp,
		"base_atk": base_atk,
		"base_def": base_def,
		"atk_bonus": atk_bonus,
		"def_bonus": def_bonus,
		"hp_bonus": hp_bonus,
		"atk": base_atk + atk_bonus,
		"def": base_def + def_bonus,
		"spd": base_spd,
		"weapon_id": weapon_id,
		"weapon_name": str(weapon_data.get("name", weapon_id)),
		"armor_id": armor_id,
		"armor_name": str(armor_data.get("name", armor_id)),
	}


func buy_and_equip_gear(gear_id: String, member_idx: int = -1) -> Dictionary:
	var gear: Dictionary = WEAPON_ARMOR_CATALOG.get(gear_id, {})
	if gear.is_empty():
		return {"ok": false, "msg": "未找到装备：%s" % gear_id, "gold": gold}

	var gear_name := str(gear.get("name", gear_id))
	var price := int(gear.get("price", 0))
	var target_idx := _resolve_gear_target_member_idx(gear_id, member_idx)
	if target_idx < 0:
		return {"ok": false, "msg": "队伍成员不可用", "gold": gold}

	if gear_id in owned_gear:
		var eq_res := equip_owned_gear(gear_id, target_idx)
		eq_res["already_owned"] = true
		return eq_res

	if gold < price:
		return {
			"ok": false,
			"msg": "金币不足，购买【%s】需要 %dG（当前 %dG）" % [gear_name, price, gold],
			"gold": gold,
		}

	gold -= price
	owned_gear.append(gear_id)
	var slot := str(gear.get("slot", "weapon"))
	if slot == "armor":
		if target_idx < equipped_armors.size():
			equipped_armors[target_idx] = gear_id
	else:
		if target_idx < equipped_weapons.size():
			equipped_weapons[target_idx] = gear_id
	state_changed.emit()

	var mname := str(party[target_idx].get("name", ""))
	return {
		"ok": true,
		"msg": "已花费 %dG 为 %s 购买并装备【%s】" % [price, mname, gear_name],
		"gold": gold,
		"gear_id": gear_id,
		"member_idx": target_idx,
		"member_id": str(party[target_idx].get("id", "")),
		"member_name": mname,
	}


func equip_owned_gear(gear_id: String, member_idx: int = -1) -> Dictionary:
	var gear: Dictionary = WEAPON_ARMOR_CATALOG.get(gear_id, {})
	if gear.is_empty():
		return {"ok": false, "msg": "未找到装备：%s" % gear_id, "gold": gold}
	if not (gear_id in owned_gear):
		return {"ok": false, "msg": "尚未拥有【%s】" % str(gear.get("name", gear_id)), "gold": gold}

	var target_idx := _resolve_gear_target_member_idx(gear_id, member_idx)
	if target_idx < 0:
		return {"ok": false, "msg": "队伍成员不可用", "gold": gold}

	var slot := str(gear.get("slot", "weapon"))
	if slot == "armor":
		if target_idx < equipped_armors.size():
			equipped_armors[target_idx] = gear_id
	else:
		if target_idx < equipped_weapons.size():
			equipped_weapons[target_idx] = gear_id
	state_changed.emit()

	var gear_name := str(gear.get("name", gear_id))
	var mname := str(party[target_idx].get("name", ""))
	return {
		"ok": true,
		"msg": "已为 %s 装备【%s】" % [mname, gear_name],
		"gold": gold,
		"gear_id": gear_id,
		"member_idx": target_idx,
		"member_id": str(party[target_idx].get("id", "")),
		"member_name": mname,
	}


func get_item_count(item_id: String) -> int:
	for item in inventory:
		if str(item.get("id", "")) == item_id:
			return maxi(0, int(item.get("count", 0)))
	return 0


func add_item(
	item_id: String,
	qty: int = 1,
	custom_name: String = "",
	custom_desc: String = "",
	custom_heal_hp: int = 0,
	custom_heal_mp: int = 0,
	custom_scope: String = "single"
) -> bool:
	var clean_id := item_id.strip_edges()
	if clean_id.is_empty() or qty <= 0:
		return false

	for item in inventory:
		if str(item.get("id", "")) == clean_id:
			item["count"] = int(item.get("count", 0)) + qty
			state_changed.emit()
			return true

	var cat: Dictionary = ITEM_SHOP_CATALOG.get(clean_id, {})
	var item_name := custom_name if not custom_name.is_empty() else str(cat.get("name", clean_id))
	var item_desc := custom_desc if not custom_desc.is_empty() else str(cat.get("desc", "冒险补给道具"))
	var h_hp := custom_heal_hp if cat.is_empty() else int(cat.get("heal_hp", custom_heal_hp))
	var h_mp := custom_heal_mp if cat.is_empty() else int(cat.get("heal_mp", custom_heal_mp))
	var scope := str(cat.get("scope", custom_scope)) if not cat.is_empty() else custom_scope

	inventory.append({
		"id": clean_id,
		"name": item_name,
		"count": qty,
		"heal_hp": h_hp,
		"heal_mp": h_mp,
		"scope": scope,
		"desc": item_desc,
	})
	state_changed.emit()
	return true


func buy_shop_item(item_id: String, qty: int = 1) -> Dictionary:
	if qty <= 0:
		return {"ok": false, "msg": "购买数量必须大于 0", "gold": gold}
	var cat: Dictionary = ITEM_SHOP_CATALOG.get(item_id, {})
	if cat.is_empty():
		return {"ok": false, "msg": "商店未出售该道具：%s" % item_id, "gold": gold}

	var unit_price := int(cat.get("price", 0))
	var total_cost := unit_price * qty
	var item_name := str(cat.get("name", item_id))
	if gold < total_cost:
		return {
			"ok": false,
			"msg": "金币不足，购买 %d 份【%s】需要 %dG（当前 %dG）" % [qty, item_name, total_cost, gold],
			"gold": gold,
		}

	gold -= total_cost
	add_item(item_id, qty)
	return {
		"ok": true,
		"msg": "已花费 %dG 购入 %d 份【%s】" % [total_cost, qty, item_name],
		"gold": gold,
		"item_id": item_id,
		"qty": qty,
		"count": get_item_count(item_id),
	}


func use_inventory_item(item_id: String, member_idx: int = -1) -> Dictionary:
	var inv_item: Dictionary = {}
	for item in inventory:
		if str(item.get("id", "")) == item_id:
			inv_item = item
			break
	if inv_item.is_empty() or int(inv_item.get("count", 0)) <= 0:
		return {"ok": false, "msg": "行囊中没有可用的该道具", "gold": gold}
	if party.is_empty():
		return {"ok": false, "msg": "当前没有可作用的队伍成员", "gold": gold}

	var cat: Dictionary = ITEM_SHOP_CATALOG.get(item_id, {})
	var item_name := str(inv_item.get("name", cat.get("name", item_id)))
	var heal_hp := int(inv_item.get("heal_hp", cat.get("heal_hp", 0)))
	var heal_mp := int(inv_item.get("heal_mp", cat.get("heal_mp", 0)))
	var scope := str(inv_item.get("scope", cat.get("scope", "single")))

	if heal_hp <= 0 and heal_mp <= 0:
		return {"ok": false, "msg": "【%s】无法直接在此使用" % item_name, "gold": gold}

	if scope == "all":
		var any_healed := false
		var total_hp_gain := 0
		var total_mp_gain := 0
		for m in party:
			var cur_hp := int(m.get("hp", 0))
			var max_hp := int(m.get("max_hp", 1))
			var cur_mp := int(m.get("mp", 0))
			var max_mp := int(m.get("max_mp", 0))
			if heal_hp > 0 and cur_hp < max_hp:
				var next_hp := mini(max_hp, cur_hp + heal_hp)
				total_hp_gain += (next_hp - cur_hp)
				m["hp"] = next_hp
				any_healed = true
			if heal_mp > 0 and cur_mp < max_mp:
				var next_mp := mini(max_mp, cur_mp + heal_mp)
				total_mp_gain += (next_mp - cur_mp)
				m["mp"] = next_mp
				any_healed = true
		if not any_healed:
			return {"ok": false, "msg": "全队生命与魔力均已全满，无需使用【%s】" % item_name, "gold": gold}
		inv_item["count"] = int(inv_item["count"]) - 1
		state_changed.emit()
		return {
			"ok": true,
			"msg": "全队使用了【%s】，累计恢复 %d HP / %d MP" % [item_name, total_hp_gain, total_mp_gain],
			"gold": gold,
			"item_id": item_id,
			"count": int(inv_item["count"]),
			"healed_hp": total_hp_gain,
			"healed_mp": total_mp_gain,
		}

	var target_idx := member_idx
	if target_idx < 0 or target_idx >= party.size():
		target_idx = 0
		var best_score := 999.0
		for i in range(party.size()):
			var pm: Dictionary = party[i]
			var score := 1.0
			if heal_hp > 0:
				score = minf(score, float(pm.get("hp", 0)) / maxf(1.0, float(pm.get("max_hp", 1))))
			if heal_mp > 0:
				score = minf(score, float(pm.get("mp", 0)) / maxf(1.0, float(pm.get("max_mp", 1))))
			if score < best_score:
				best_score = score
				target_idx = i

	var target: Dictionary = party[target_idx]
	var t_name := str(target.get("name", ""))
	var t_hp := int(target.get("hp", 0))
	var t_max_hp := int(target.get("max_hp", 1))
	var t_mp := int(target.get("mp", 0))
	var t_max_mp := int(target.get("max_mp", 0))

	var gained_hp := 0
	var gained_mp := 0
	if heal_hp > 0 and t_hp < t_max_hp:
		var new_hp := mini(t_max_hp, t_hp + heal_hp)
		gained_hp = new_hp - t_hp
		target["hp"] = new_hp
	if heal_mp > 0 and t_mp < t_max_mp:
		var new_mp := mini(t_max_mp, t_mp + heal_mp)
		gained_mp = new_mp - t_mp
		target["mp"] = new_mp

	if gained_hp == 0 and gained_mp == 0:
		return {"ok": false, "msg": "%s 状态已满，无需使用【%s】" % [t_name, item_name], "gold": gold}

	inv_item["count"] = int(inv_item["count"]) - 1
	state_changed.emit()
	return {
		"ok": true,
		"msg": "对 %s 使用【%s】，恢复 %d HP / %d MP" % [t_name, item_name, gained_hp, gained_mp],
		"gold": gold,
		"item_id": item_id,
		"member_idx": target_idx,
		"count": int(inv_item["count"]),
		"healed_hp": gained_hp,
		"healed_mp": gained_mp,
	}


func synthesize_recipe(recipe_id: String) -> Dictionary:
	var rec: Dictionary = ALCHEMY_RECIPES.get(recipe_id, {})
	if rec.is_empty():
		return {"ok": false, "msg": "未找到炼金配方：%s" % recipe_id, "gold": gold}

	var rec_name := str(rec.get("name", recipe_id))
	var cost := int(rec.get("gold_cost", 0))
	var ings: Dictionary = rec.get("ingredients", {}) as Dictionary

	if gold < cost:
		return {"ok": false, "msg": "金币不足，调和【%s】需要 %dG" % [rec_name, cost], "gold": gold}

	for req_id_var in ings.keys():
		var req_id := str(req_id_var)
		var req_qty := int(ings[req_id_var])
		var have_qty := get_item_count(req_id)
		if have_qty < req_qty:
			var req_name := str((ITEM_SHOP_CATALOG.get(req_id, {}) as Dictionary).get("name", req_id))
			return {
				"ok": false,
				"msg": "素材不足：需要 %s ×%d（当前 %d）" % [req_name, req_qty, have_qty],
				"gold": gold,
			}

	gold -= cost
	for req_id_var in ings.keys():
		var req_id := str(req_id_var)
		var req_qty := int(ings[req_id_var])
		for item in inventory:
			if str(item.get("id", "")) == req_id:
				item["count"] = maxi(0, int(item.get("count", 0)) - req_qty)
				break

	var out_id := str(rec.get("output_id", ""))
	var out_name := str(rec.get("output_name", out_id))
	var out_qty := maxi(1, int(rec.get("output_qty", 1)))
	add_item(out_id, out_qty, out_name)
	total_syntheses += 1
	record_bounty_event("alchemy_synth", 1)
	state_changed.emit()

	return {
		"ok": true,
		"msg": "炼金成功！获得 %d 份【%s】" % [out_qty, out_name],
		"gold": gold,
		"recipe_id": recipe_id,
		"output_id": out_id,
		"output_qty": out_qty,
		"total_syntheses": total_syntheses,
	}


func rest_at_inn(cost_gold: int = 30) -> Dictionary:
	var fee := maxi(0, cost_gold)
	if gold < fee:
		return {"ok": false, "msg": "金币不足，入住旅馆休息需要 %dG（当前 %dG）" % [fee, gold], "gold": gold}
	gold -= fee
	total_inn_rests += 1
	restore_party_for_retry()
	return {
		"ok": true,
		"msg": "花费 %dG 在晨风旅馆美美休息了一晚，全队生命与魔力已完全恢复！" % fee,
		"gold": gold,
		"total_inn_rests": total_inn_rests,
	}


func bless_at_cathedral() -> Dictionary:
	restore_party_for_retry()
	return {
		"ok": true,
		"msg": "晨风大圣堂的风铃微光温柔照拂全队，生命与魔力已完全恢复！",
		"gold": gold,
	}


func is_chest_opened(chest_id: String) -> bool:
	return bool(opened_chests.get(chest_id, false))


func claim_treasure_chest(
	chest_id: String,
	reward_gold: int = 50,
	item_id: String = "",
	item_name: String = "",
	item_qty: int = 1
) -> Dictionary:
	var clean_id := chest_id.strip_edges()
	if clean_id.is_empty():
		return {"ok": false, "already_opened": false, "msg": "无效宝箱编号", "gold": gold}
	if is_chest_opened(clean_id):
		return {"ok": false, "already_opened": true, "chest_id": clean_id, "msg": "这只宝箱已经开启过了。", "gold": gold}

	opened_chests[clean_id] = true
	var g_gain := maxi(0, reward_gold)
	gold += g_gain

	var clean_item_id := item_id.strip_edges()
	var resolved_item_name := item_name.strip_edges()
	var gained_qty := maxi(0, item_qty)
	var extra_note := ""

	if not clean_item_id.is_empty() and gained_qty > 0:
		if WEAPON_ARMOR_CATALOG.has(clean_item_id):
			var g_cat: Dictionary = WEAPON_ARMOR_CATALOG[clean_item_id]
			if resolved_item_name.is_empty():
				resolved_item_name = str(g_cat.get("name", clean_item_id))
			if not (clean_item_id in owned_gear):
				owned_gear.append(clean_item_id)
				extra_note = " 与装备【%s】" % resolved_item_name
			else:
				gold += 50
				g_gain += 50
				extra_note = "（已有【%s】，折算为 50G）" % resolved_item_name
		else:
			if resolved_item_name.is_empty():
				resolved_item_name = str((ITEM_SHOP_CATALOG.get(clean_item_id, {}) as Dictionary).get("name", clean_item_id))
			add_item(clean_item_id, gained_qty, resolved_item_name)
			extra_note = " 与【%s】×%d" % [resolved_item_name, gained_qty]

	record_bounty_event("open_chest", 1)
	state_changed.emit()

	return {
		"ok": true,
		"already_opened": false,
		"chest_id": clean_id,
		"reward_gold": g_gain,
		"item_id": clean_item_id,
		"item_name": resolved_item_name,
		"item_qty": gained_qty,
		"gold": gold,
		"msg": "开启宝箱！获得 %dG%s" % [g_gain, extra_note],
	}


func _get_bounty_progress_value(bounty_id: String) -> int:
	var b: Dictionary = GUILD_BOUNTIES.get(bounty_id, {})
	if b.is_empty():
		return 0
	var ev_key := str(b.get("event_key", ""))
	var val := int(bounty_progress.get(ev_key, 0))
	if ev_key == "open_chest":
		val = maxi(val, opened_chests.size())
	var check_item := str(b.get("check_item_id", ""))
	if not check_item.is_empty():
		val = maxi(val, get_item_count(check_item))
	return val


func is_bounty_ready(bounty_id: String) -> bool:
	var b: Dictionary = GUILD_BOUNTIES.get(bounty_id, {})
	if b.is_empty():
		return false
	var target := maxi(1, int(b.get("target_count", 1)))
	return _get_bounty_progress_value(bounty_id) >= target


func get_bounty_status(bounty_id: String) -> Dictionary:
	var b: Dictionary = GUILD_BOUNTIES.get(bounty_id, {})
	if b.is_empty():
		return {}
	var target := maxi(1, int(b.get("target_count", 1)))
	var prog := mini(target, _get_bounty_progress_value(bounty_id))
	var ready := _get_bounty_progress_value(bounty_id) >= target
	var state_str := "available"
	if bounty_id in completed_bounties:
		state_str = "completed"
		prog = target
	elif bounty_id in accepted_bounties:
		state_str = "ready" if ready else "active"
	return {
		"id": bounty_id,
		"title": str(b.get("title", bounty_id)),
		"desc": str(b.get("desc", "")),
		"state": state_str,
		"progress": prog,
		"target": target,
		"ready": ready,
		"reward_gold": int(b.get("reward_gold", 0)),
		"reward_item_id": str(b.get("reward_item_id", "")),
		"reward_item_qty": int(b.get("reward_item_qty", 0)),
	}


func accept_bounty(bounty_id: String) -> Dictionary:
	var b: Dictionary = GUILD_BOUNTIES.get(bounty_id, {})
	if b.is_empty():
		return {"ok": false, "msg": "未找到公会委托：%s" % bounty_id, "gold": gold}
	var title := str(b.get("title", bounty_id))
	if bounty_id in completed_bounties:
		return {"ok": false, "msg": "委托【%s】已完成并领过赏金" % title, "gold": gold}
	if bounty_id in accepted_bounties:
		return {"ok": true, "msg": "已接取委托【%s】" % title, "gold": gold}
	accepted_bounties.append(bounty_id)
	state_changed.emit()
	return {
		"ok": true,
		"msg": "已接取公会委托【%s】！" % title,
		"gold": gold,
		"bounty_id": bounty_id,
	}


func record_bounty_event(event_key: String, amount: int = 1) -> void:
	var clean_key := event_key.strip_edges()
	if clean_key.is_empty() or amount <= 0:
		return
	bounty_progress[clean_key] = int(bounty_progress.get(clean_key, 0)) + amount
	state_changed.emit()


func complete_bounty(bounty_id: String) -> Dictionary:
	var b: Dictionary = GUILD_BOUNTIES.get(bounty_id, {})
	if b.is_empty():
		return {"ok": false, "msg": "未找到公会委托：%s" % bounty_id, "gold": gold}
	var title := str(b.get("title", bounty_id))
	if bounty_id in completed_bounties:
		return {"ok": false, "msg": "委托【%s】已经领取过赏金" % title, "gold": gold}
	if not (bounty_id in accepted_bounties):
		return {"ok": false, "msg": "请先接取委托【%s】" % title, "gold": gold}
	if not is_bounty_ready(bounty_id):
		var cur_p := _get_bounty_progress_value(bounty_id)
		var tgt_p := maxi(1, int(b.get("target_count", 1)))
		return {
			"ok": false,
			"msg": "委托【%s】尚未完成（当前进度 %d/%d）" % [title, cur_p, tgt_p],
			"gold": gold,
		}

	var r_gold := maxi(0, int(b.get("reward_gold", 0)))
	gold += r_gold
	var r_item := str(b.get("reward_item_id", ""))
	var r_qty := maxi(0, int(b.get("reward_item_qty", 0)))
	var bonus_txt := ""
	if not r_item.is_empty() and r_qty > 0:
		add_item(r_item, r_qty)
		var r_name := str((ITEM_SHOP_CATALOG.get(r_item, {}) as Dictionary).get("name", r_item))
		bonus_txt = " + 【%s】×%d" % [r_name, r_qty]

	accepted_bounties.erase(bounty_id)
	completed_bounties.append(bounty_id)
	state_changed.emit()

	return {
		"ok": true,
		"msg": "完成委托【%s】！获得赏金 %dG%s" % [title, r_gold, bonus_txt],
		"gold": gold,
		"bounty_id": bounty_id,
		"reward_gold": r_gold,
		"reward_item_id": r_item,
		"reward_item_qty": r_qty,
	}


func get_rpg_debug_snapshot() -> Dictionary:
	var party_stats: Array[Dictionary] = []
	var aren_stats: Dictionary = {}
	for i in range(party.size()):
		var st := get_member_effective_stats(i)
		party_stats.append(st)
		if str(st.get("id", "")) == "aren":
			aren_stats = st

	var bounty_states: Dictionary = {}
	for bid in GUILD_BOUNTIES.keys():
		bounty_states[str(bid)] = get_bounty_status(str(bid))

	return {
		"gold": gold,
		"equipped_weapons": Array(equipped_weapons),
		"equipped_armors": Array(equipped_armors),
		"owned_gear": Array(owned_gear),
		"opened_chests": opened_chests.duplicate(true),
		"opened_chests_count": opened_chests.size(),
		"accepted_bounties": Array(accepted_bounties),
		"completed_bounties": Array(completed_bounties),
		"bounty_progress": bounty_progress.duplicate(true),
		"bounty_states": bounty_states,
		"total_inn_rests": total_inn_rests,
		"total_syntheses": total_syntheses,
		"party_effective_stats": party_stats,
		"aren_stats": aren_stats,
		"inventory": inventory.duplicate(true),
	}
