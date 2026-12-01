#!/usr/bin/env python3
"""Generate godot_project/data/round40/r40_rpg_database.json from r39_rpg_database.json.

Round 40 ("比例对话UI修复与第一章：断路之税与古磨坊异动") Database Generator + Strict Validator:
  - Upgrades schema_version to "r40_ch1_wind_seal_v1".
  - Adds Xenoblade-style out-of-combat auto-recovery & post-combat revive config to `combat_config`.
  - Adds 4 Chapter 1 Monsters (`mon_road_bandit`, `mon_road_bandit_boss`, `mon_moss_stalker`,
    `mon_siphon_golem`), bringing `enemies` from 11 to 15.
  - Adds 7 Chapter 1 Items (key/material/consumable/tactical/pouch, 63 -> 70),
    8 Chapter 1 Equipment pieces (65 -> 73), 4 Chime Gems (18 -> 22), and
    4 Alchemy Recipes (16 -> 20).
  - Expands `chest_rewards` from 36 to 44 (`r40_east_chest_01..04` + `r40_west_chest_01..04`).
  - Adds Aren's Wind-Seal Awakening Art `art_aren_gale_flash` ("朔风一闪").
  - Adds 7 regional Fast-Travel `waystones`.
  - Expands `quests` from 11 to 18 (5 Main + 13 Side), with prerequisite chaining and
    `inspect_landmark` support.
  - Strictly validates 0 broken icon_keys against `godot_project/assets/round35_xc_systems/icons/`,
    0 broken references across recipes/chests/quests/enemies/heroes, 44/44 chest rewards,
    18 quests (5 main + 13 side), 7 waystones, and 0 missing glyphs in LXGWWenKaiGB-Medium/Regular.ttf.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path
from typing import Any

REPO_ROOT = Path(__file__).resolve().parents[2]
R39_DB = REPO_ROOT / "godot_project" / "data" / "round39" / "r39_rpg_database.json"
R40_DB = REPO_ROOT / "godot_project" / "data" / "round40" / "r40_rpg_database.json"
ICONS_DIR = REPO_ROOT / "godot_project" / "assets" / "round35_xc_systems" / "icons"
FONT_MEDIUM = REPO_ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"
FONT_REGULAR = REPO_ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf"

VALID_SLOTS = {"weapon", "offhand", "head", "body", "hands", "feet", "acc1", "acc2"}
VALID_SHOPS = {"", "hawk_smithy", "alchemy_atelier", "harbor_market", "caravan_trader", "south_bay_stall"}

ALL_44_CHEST_IDS = (
    [f"Chest_{i:02d}" for i in range(1, 16)]
    + ["chest_harbor_spice_loft", "chest_harbor_west_pier"]
    + ["chest_outskirts_wheat_mill", "chest_outskirts_brook_glade", "chest_outskirts_ancient_ruins"]
    + [f"r37_chest_{i:02d}" for i in range(1, 9)]
    + [f"r38_south_chest_{i:02d}" for i in range(1, 9)]
    + [f"r40_east_chest_{i:02d}" for i in range(1, 5)]
    + [f"r40_west_chest_{i:02d}" for i in range(1, 5)]
)

WAYSTONE_IDS = [
    "waystone_town_plaza",
    "waystone_harbor_market",
    "waystone_north_outskirts",
    "waystone_east_gate",
    "waystone_west_mill",
    "waystone_emerald_highlands",
    "waystone_south_bay",
]


def configure_ooc_recovery(db: dict[str, Any]) -> None:
    cfg = dict(db.get("combat_config", {}))
    cfg["out_of_combat_regen_delay_sec"] = 0.50
    cfg["out_of_combat_hp_pct_per_sec"] = 0.24
    cfg["post_combat_revive_hp_pct"] = 0.35
    db["combat_config"] = cfg


def add_ch1_items_gear_gems_arts(db: dict[str, Any]) -> None:
    # 1. Chapter 1 Items (7 new items -> 70 total)
    new_items: dict[str, dict[str, Any]] = {
        "item_key_tax_seal": {
            "id": "item_key_tax_seal",
            "name_zh": "赤铁私掠路税印信",
            "category": "key",
            "rarity": "rare",
            "price": 0,
            "sell_price": 0,
            "shop_id": "",
            "icon_key": "item_key",
            "usable_in_field": False,
            "usable_in_combat": False,
            "target_scope": "none",
            "effect": {},
            "source_zh": "东境劫道佣兵 / 赤铁劫道队长·格雷掉落",
            "desc_zh": "东境王道私掠团用来强征断路税的赤铁火漆印信，可呈交东境守关队长莱昂作证。",
        },
        "item_key_siphon_core": {
            "id": "item_key_siphon_core",
            "name_zh": "零号试作汲风核心",
            "category": "key",
            "rarity": "epic",
            "price": 0,
            "sell_price": 0,
            "shop_id": "",
            "icon_key": "item_rune",
            "usable_in_field": False,
            "usable_in_combat": False,
            "target_scope": "none",
            "effect": {},
            "source_zh": "第一章关底首领「失控汲风魔像 · 零号试作」掉落",
            "desc_zh": "从古磨坊遗迹失控汲风魔像体内回收的高压风脉核心，正隐隐与艾伦掌心的源初风印共鸣。",
        },
        "item_mat_moss_resin": {
            "id": "item_mat_moss_resin",
            "name_zh": "古林苔藓晶脂",
            "category": "material",
            "rarity": "uncommon",
            "price": 56,
            "sell_price": 28,
            "shop_id": "caravan_trader",
            "extra_shop_ids": ["alchemy_atelier"],
            "icon_key": "item_dew",
            "usable_in_field": False,
            "usable_in_combat": False,
            "target_scope": "none",
            "effect": {},
            "source_zh": "翡翠林道苔藓巡猎者掉落 / 西境采集",
            "desc_zh": "渗自西境古林百年青苔的翠绿树晶脂液，炼制风脉灵药与共鸣晶石的良材。",
        },
        "item_mat_siphon_alloy": {
            "id": "item_mat_siphon_alloy",
            "name_zh": "汲风青铜残片",
            "category": "material",
            "rarity": "rare",
            "price": 88,
            "sell_price": 44,
            "shop_id": "",
            "icon_key": "item_ore",
            "usable_in_field": False,
            "usable_in_combat": False,
            "target_scope": "none",
            "effect": {},
            "source_zh": "失控汲风魔像掉落 / 东境与古磨坊宝箱",
            "desc_zh": "刻有风脉导流暗纹的古老青铜机件残片，能承受极高风压。",
        },
        "item_ch1_gale_draught": {
            "id": "item_ch1_gale_draught",
            "name_zh": "古磨坊风脉合剂",
            "category": "consumable",
            "rarity": "rare",
            "price": 260,
            "sell_price": 130,
            "shop_id": "alchemy_atelier",
            "extra_shop_ids": ["caravan_trader"],
            "icon_key": "item_elixir",
            "usable_in_field": True,
            "usable_in_combat": True,
            "target_scope": "all_allies",
            "effect": {"heal_hp": 280, "heal_pct": 0.30, "concert_gain": 22},
            "source_zh": "星露炼金馆 / 北郊行脚商 / 炼金合成",
            "desc_zh": "以古林苔藓晶脂与风铃香草调成的合剂，恢复全队 280 点加 30% 最大生命并充能 22 点协奏。",
        },
        "item_ch1_wind_pastry": {
            "id": "item_ch1_wind_pastry",
            "name_zh": "磨坊风麦酥饼",
            "category": "pouch",
            "rarity": "rare",
            "price": 190,
            "sell_price": 95,
            "shop_id": "harbor_market",
            "extra_shop_ids": ["caravan_trader"],
            "icon_key": "item_pie",
            "usable_in_field": True,
            "usable_in_combat": True,
            "target_scope": "squad_pouch",
            "effect": {},
            "pouch_duration_sec": 300.0,
            "pouch_mods": [
                {"stat": "atk", "kind": "pct", "value": 0.14},
                {"stat": "agi", "kind": "flat", "value": 12},
                {"stat": "crit", "kind": "flat", "value": 0.05},
            ],
            "source_zh": "海港大市集 / 北郊行脚商 / 炼金合成",
            "desc_zh": "随身袋点心（持续 300 秒）：磨坊石碾细麦烤制的酥饼，全队攻击 +14%、敏捷 +12、暴击 +5%。",
        },
        "item_ch1_siphon_bomb": {
            "id": "item_ch1_siphon_bomb",
            "name_zh": "风脉震爆晶瓶",
            "category": "tactical",
            "rarity": "rare",
            "price": 220,
            "sell_price": 110,
            "shop_id": "alchemy_atelier",
            "extra_shop_ids": ["caravan_trader"],
            "icon_key": "item_powder",
            "usable_in_field": False,
            "usable_in_combat": True,
            "target_scope": "all_enemies",
            "effect": {"element": "wind", "power": 135, "combo_apply": "break", "concert_gain": 22},
            "source_zh": "星露炼金馆 / 北郊行脚商 / 炼金合成",
            "desc_zh": "封存压缩风压的战术晶瓶，战中投掷对全场敌人造成风系震爆伤害并触发【破衡】。",
        },
    }
    db["items"].update(new_items)

    # 2. Chapter 1 Equipment (8 new pieces -> 73 total)
    new_equipment: dict[str, dict[str, Any]] = {
        "eq_weapon_red_iron_blade": {
            "id": "eq_weapon_red_iron_blade",
            "name_zh": "赤铁劫锋重剑",
            "slot": "weapon",
            "rarity": "epic",
            "level_req": 9,
            "price": 540,
            "sell_price": 270,
            "set_id": "",
            "usable_by": ["aren", "baron"],
            "shop_id": "",
            "icon_key": "sword_ruin",
            "max_enhance": 5,
            "enhance_per_level": {"atk": 5, "crit": 0.01},
            "mods": [
                {"stat": "atk", "kind": "flat", "value": 34},
                {"stat": "agi", "kind": "flat", "value": 6},
                {"stat": "crit", "kind": "flat", "value": 0.06},
            ],
            "source_zh": "东境冠名精英「赤铁劫道队长 · 格雷」掉落 / 东境宝箱",
            "desc_zh": "赤铁私掠队长格雷佩用的红铁厚刃斩剑，劈砍沉猛凌厉，擅长撕开重甲防线。",
        },
        "eq_weapon_gale_edge": {
            "id": "eq_weapon_gale_edge",
            "name_zh": "听风朔纹圣剑",
            "slot": "weapon",
            "rarity": "epic",
            "level_req": 10,
            "price": 760,
            "sell_price": 380,
            "set_id": "",
            "usable_by": ["aren"],
            "shop_id": "",
            "icon_key": "sword_mythril",
            "max_enhance": 5,
            "enhance_per_level": {"atk": 6, "agi": 2},
            "mods": [
                {"stat": "atk", "kind": "flat", "value": 42},
                {"stat": "agi", "kind": "flat", "value": 14},
                {"stat": "crit", "kind": "flat", "value": 0.09},
            ],
            "source_zh": "第一章关底首领「失控汲风魔像 · 零号试作」掉落",
            "desc_zh": "以古磨坊风脉核心共鸣锻出的流风长剑，剑身流转青岚光纹，极度契合艾伦的风印剑技。",
        },
        "eq_off_siphon_buckler": {
            "id": "eq_off_siphon_buckler",
            "name_zh": "风脉导流圆盾",
            "slot": "offhand",
            "rarity": "rare",
            "level_req": 8,
            "price": 380,
            "sell_price": 190,
            "set_id": "",
            "usable_by": ["aren", "baron"],
            "shop_id": "hawk_smithy",
            "extra_shop_ids": ["caravan_trader"],
            "icon_key": "shield_windbell",
            "max_enhance": 5,
            "enhance_per_level": {"def": 3, "max_hp": 18},
            "mods": [
                {"stat": "def", "kind": "flat", "value": 22},
                {"stat": "max_hp", "kind": "flat", "value": 110},
                {"stat": "agi", "kind": "flat", "value": 5},
            ],
            "source_zh": "霍克锻造工坊 / 北郊行脚商 / 第一章终章奖励",
            "desc_zh": "嵌有风脉导流青铜环的精钢副手圆盾，能偏折狂风冲击并稳固前排阵型。",
        },
        "eq_head_bandit_hood": {
            "id": "eq_head_bandit_hood",
            "name_zh": "东境猎风护额帽",
            "slot": "head",
            "rarity": "uncommon",
            "level_req": 7,
            "price": 240,
            "sell_price": 120,
            "set_id": "",
            "usable_by": ["aren", "baron", "lina", "mia"],
            "shop_id": "caravan_trader",
            "icon_key": "hood_ranger",
            "max_enhance": 4,
            "enhance_per_level": {"def": 2, "agi": 2},
            "mods": [
                {"stat": "def", "kind": "flat", "value": 13},
                {"stat": "agi", "kind": "flat", "value": 9},
                {"stat": "crit", "kind": "flat", "value": 0.03},
            ],
            "source_zh": "北郊行脚商购买 / 第一章东境主线奖励",
            "desc_zh": "东境斥候与游侠常戴的挡风护额兜帽，兼顾视野清晰与身法敏捷。",
        },
        "eq_body_moss_mantle": {
            "id": "eq_body_moss_mantle",
            "name_zh": "翡翠苔纹旅袍",
            "slot": "body",
            "rarity": "rare",
            "level_req": 8,
            "price": 390,
            "sell_price": 195,
            "set_id": "",
            "usable_by": ["aren", "lina", "mia"],
            "shop_id": "harbor_market",
            "extra_shop_ids": ["caravan_trader"],
            "icon_key": "robe_archon",
            "max_enhance": 5,
            "enhance_per_level": {"def": 3, "mag": 3},
            "mods": [
                {"stat": "def", "kind": "flat", "value": 20},
                {"stat": "mag", "kind": "flat", "value": 18},
                {"stat": "max_hp", "kind": "flat", "value": 120},
            ],
            "source_zh": "海港大市集 / 北郊行脚商 / 第一章支线奖励",
            "desc_zh": "染有西境翡翠苔藓晶脂光泽的轻量战袍，大幅强化以太传导与护体韧性。",
        },
        "eq_hand_red_iron_gauntlets": {
            "id": "eq_hand_red_iron_gauntlets",
            "name_zh": "赤铁锻钢护手",
            "slot": "hands",
            "rarity": "rare",
            "level_req": 8,
            "price": 310,
            "sell_price": 155,
            "set_id": "",
            "usable_by": ["aren", "baron"],
            "shop_id": "hawk_smithy",
            "icon_key": "gauntlet_steel",
            "max_enhance": 4,
            "enhance_per_level": {"atk": 3, "def": 2},
            "mods": [
                {"stat": "atk", "kind": "flat", "value": 16},
                {"stat": "def", "kind": "flat", "value": 14},
                {"stat": "crit", "kind": "flat", "value": 0.04},
            ],
            "source_zh": "霍克锻造工坊购买 / 磨坊账房支线奖励",
            "desc_zh": "用赤铁矿砂混炼加固的关节战手甲，握剑出拳更为稳重有力。",
        },
        "eq_feet_mill_windboots": {
            "id": "eq_feet_mill_windboots",
            "name_zh": "古磨坊疾行战靴",
            "slot": "feet",
            "rarity": "rare",
            "level_req": 9,
            "price": 340,
            "sell_price": 170,
            "set_id": "",
            "usable_by": ["aren", "baron", "lina", "mia"],
            "shop_id": "caravan_trader",
            "icon_key": "boots_gale",
            "max_enhance": 4,
            "enhance_per_level": {"agi": 3, "def": 2},
            "mods": [
                {"stat": "agi", "kind": "flat", "value": 16},
                {"stat": "def", "kind": "flat", "value": 12},
                {"stat": "max_hp", "kind": "flat", "value": 65},
            ],
            "source_zh": "北郊行脚商购买 / 第一章古磨坊主线奖励",
            "desc_zh": "鞋跟镶嵌轻风银羽扣的遗址探险战靴，奔袭闪避皆快人一步。",
        },
        "eq_acc_wind_seal_crest": {
            "id": "eq_acc_wind_seal_crest",
            "name_zh": "听风初印徽记",
            "slot": "acc1",
            "rarity": "epic",
            "level_req": 9,
            "price": 520,
            "sell_price": 260,
            "set_id": "",
            "usable_by": ["aren", "baron", "lina", "mia"],
            "shop_id": "",
            "icon_key": "acc_windbell",
            "max_enhance": 5,
            "enhance_per_level": {"atk": 3, "agi": 2},
            "mods": [
                {"stat": "atk", "kind": "flat", "value": 18},
                {"stat": "mag", "kind": "flat", "value": 14},
                {"stat": "agi", "kind": "flat", "value": 12},
                {"stat": "crit", "kind": "flat", "value": 0.06},
            ],
            "source_zh": "第一章讨伐汲风魔像主线奖励 / 古磨坊秘宝箱",
            "desc_zh": "铭刻「Orph-...」五管风琴古纹的青铜圣印，令佩戴者敏锐捕捉每一缕战意风向。",
        },
    }
    db["equipment"].update(new_equipment)

    # 3. Chapter 1 Chime Gems (4 new -> 22 total)
    new_gems: dict[str, dict[str, Any]] = {
        "gem_wind_seal_spark": {
            "id": "gem_wind_seal_spark",
            "name_zh": "听风初印晶石",
            "rarity": "epic",
            "color_hex": "#4CE8D0",
            "price": 360,
            "sell_price": 180,
            "shop_id": "",
            "icon_key": "gem_teal",
            "mods": [
                {"stat": "agi", "kind": "flat", "value": 10},
                {"stat": "crit", "kind": "flat", "value": 0.06},
            ],
            "combat_effect": {"cancel_dmg": 0.14},
            "source_zh": "炼金合成 / 第一章讨伐汲风魔像奖励",
            "desc_zh": "敏捷 +10、暴击率 +6%；风鸣接技伤害额外 +14%。",
        },
        "gem_red_iron_edge": {
            "id": "gem_red_iron_edge",
            "name_zh": "赤铁破阵晶石",
            "rarity": "rare",
            "color_hex": "#E85D4A",
            "price": 260,
            "sell_price": 130,
            "shop_id": "hawk_smithy",
            "extra_shop_ids": ["caravan_trader"],
            "icon_key": "gem_ruby",
            "mods": [
                {"stat": "atk", "kind": "flat", "value": 12},
                {"stat": "max_hp", "kind": "flat", "value": 45},
            ],
            "combat_effect": {"flank_dmg": 0.12},
            "source_zh": "霍克锻造工坊 / 北郊行脚商 / 东境悬赏奖励",
            "desc_zh": "攻击 +12、最大生命 +45；侧击敌人时伤害额外 +12%。",
        },
        "gem_moss_ward": {
            "id": "gem_moss_ward",
            "name_zh": "翡翠苔护晶石",
            "rarity": "rare",
            "color_hex": "#58C87A",
            "price": 250,
            "sell_price": 125,
            "shop_id": "alchemy_atelier",
            "extra_shop_ids": ["caravan_trader"],
            "icon_key": "gem_emerald",
            "mods": [
                {"stat": "def", "kind": "flat", "value": 12},
                {"stat": "max_hp", "kind": "flat", "value": 90},
            ],
            "combat_effect": {"regen_per_sec": 6.0},
            "source_zh": "星露炼金馆 / 北郊行脚商 / 古磨坊宝箱",
            "desc_zh": "防御 +12、最大生命 +90；战斗中每秒恢复 6 点生命。",
        },
        "gem_siphon_harmony": {
            "id": "gem_siphon_harmony",
            "name_zh": "风琴协奏晶石",
            "rarity": "epic",
            "color_hex": "#9B74F2",
            "price": 340,
            "sell_price": 170,
            "shop_id": "",
            "icon_key": "gem_amethyst",
            "mods": [
                {"stat": "mag", "kind": "flat", "value": 12},
                {"stat": "agi", "kind": "flat", "value": 8},
            ],
            "combat_effect": {"start_concert": 25.0},
            "source_zh": "第一章终章奖励 / 古磨坊秘宝箱",
            "desc_zh": "魔攻 +12、敏捷 +8；进入战斗立即获得 25 点协奏能量。",
        },
    }
    db["chime_gems"].update(new_gems)

    # 4. Aren's Wind-Seal Stage 1 Awakening Art: art_aren_gale_flash
    db["arts"]["art_aren_gale_flash"] = {
        "id": "art_aren_gale_flash",
        "hero_id": "aren",
        "name_zh": "朔风一闪",
        "is_talent": False,
        "element": "wind",
        "kind": "attack",
        "power_mult": 1.88,
        "cd_sec": 6.0,
        "range_m": 3.2,
        "aoe_radius_m": 0.0,
        "positional": "any",
        "positional_bonus_mult": 1.0,
        "combo_apply": "break",
        "crit_bonus": 0.35,
        "aggro_mult": 1.05,
        "resonance_gain": 18.0,
        "requires_wind_seal_stage": 1,
        "unlock_level": 99,
        "upgrade_wp_costs": [0, 30, 60, 100, 150],
        "level_power_step": 0.16,
        "level_cd_step": 0.25,
        "desc_zh": "【源初风印 · 一阶觉醒技】凝聚朔风极速突刺并施加【破衡】，附带 +35% 高暴击加成与极短 6.0 秒冷却。",
    }
    aren_unlockable = list(db["heroes"]["aren"].get("unlockable_arts", []))
    if "art_aren_gale_flash" not in aren_unlockable:
        aren_unlockable.append("art_aren_gale_flash")
    db["heroes"]["aren"]["unlockable_arts"] = aren_unlockable


def add_ch1_enemies(db: dict[str, Any]) -> None:
    new_enemies: dict[str, dict[str, Any]] = {
        "mon_road_bandit": {
            "id": "mon_road_bandit",
            "name_zh": "东境劫道佣兵",
            "title_zh": "东境王道私掠团",
            "is_unique": False,
            "sprite_key": "mon_road_bandit",
            "base_level": 8,
            "base_stats": {"max_hp": 3400, "atk": 86, "mag": 34, "def": 58, "agi": 22},
            "per_level": {"max_hp": 420, "atk": 14, "mag": 6, "def": 8},
            "weakness_elem": "wind",
            "weakness_zh": "风系弱点",
            "guard_stance_enabled": False,
            "exp_reward": 210,
            "bonus_exp_reward": 82,
            "wp_reward": 34,
            "sp_reward": 30,
            "gold_reward": 148,
            "attack_interval_sec": 2.65,
            "attack_range_m": 2.55,
            "telegraph_interval_sec": 7.8,
            "telegraph_cast_sec": 1.85,
            "telegraph_radius_m": 3.4,
            "telegraph_mult": 1.65,
            "telegraph_name_zh": "赤铁劫掠重斩",
            "loot_table": [
                {"item_id": "item_mat_iron_ore", "chance": 0.80, "min_qty": 1, "max_qty": 2},
                {"item_id": "item_key_tax_seal", "chance": 0.45, "min_qty": 1, "max_qty": 1},
                {"item_id": "item_hi_potion", "chance": 0.28, "min_qty": 1, "max_qty": 1},
            ],
            "equip_drops": [
                {"eq_id": "eq_head_bandit_hood", "chance": 0.16},
                {"eq_id": "eq_hand_red_iron_gauntlets", "chance": 0.10},
            ],
        },
        "mon_road_bandit_boss": {
            "id": "mon_road_bandit_boss",
            "name_zh": "赤铁劫道队长 · 格雷",
            "title_zh": "东境冠名精英",
            "is_unique": True,
            "sprite_key": "mon_road_bandit_boss",
            "base_level": 11,
            "base_stats": {"max_hp": 11600, "atk": 142, "mag": 48, "def": 88, "agi": 24},
            "per_level": {"max_hp": 860, "atk": 20, "mag": 8, "def": 12},
            "weakness_elem": "wind",
            "weakness_zh": "风系弱点",
            "guard_stance_enabled": True,
            "exp_reward": 540,
            "bonus_exp_reward": 260,
            "wp_reward": 90,
            "sp_reward": 82,
            "gold_reward": 480,
            "attack_interval_sec": 2.65,
            "attack_range_m": 3.10,
            "telegraph_interval_sec": 7.4,
            "telegraph_cast_sec": 2.10,
            "telegraph_radius_m": 4.5,
            "telegraph_mult": 1.84,
            "telegraph_name_zh": "赤铁断路裂空斩",
            "loot_table": [
                {"item_id": "item_key_tax_seal", "chance": 1.0, "min_qty": 1, "max_qty": 1},
                {"item_id": "item_mat_iron_ore", "chance": 1.0, "min_qty": 2, "max_qty": 3},
                {"item_id": "item_mat_siphon_alloy", "chance": 0.85, "min_qty": 1, "max_qty": 2},
            ],
            "equip_drops": [
                {"eq_id": "eq_weapon_red_iron_blade", "chance": 1.0},
                {"eq_id": "eq_hand_red_iron_gauntlets", "chance": 0.55},
            ],
        },
        "mon_moss_stalker": {
            "id": "mon_moss_stalker",
            "name_zh": "翡翠林道苔藓巡猎者",
            "title_zh": "西境古林伪装猎手",
            "is_unique": False,
            "sprite_key": "mon_moss_stalker",
            "base_level": 9,
            "base_stats": {"max_hp": 4100, "atk": 98, "mag": 52, "def": 66, "agi": 26},
            "per_level": {"max_hp": 460, "atk": 16, "mag": 10, "def": 9},
            "weakness_elem": "flame",
            "weakness_zh": "火系弱点",
            "guard_stance_enabled": False,
            "exp_reward": 245,
            "bonus_exp_reward": 96,
            "wp_reward": 40,
            "sp_reward": 36,
            "gold_reward": 175,
            "attack_interval_sec": 2.55,
            "attack_range_m": 2.75,
            "telegraph_interval_sec": 7.6,
            "telegraph_cast_sec": 1.85,
            "telegraph_radius_m": 3.7,
            "telegraph_mult": 1.70,
            "telegraph_name_zh": "蔓棘突袭扑杀",
            "loot_table": [
                {"item_id": "item_mat_moss_resin", "chance": 0.85, "min_qty": 1, "max_qty": 2},
                {"item_id": "item_mat_wind_herb", "chance": 0.65, "min_qty": 1, "max_qty": 2},
                {"item_id": "item_ch1_gale_draught", "chance": 0.25, "min_qty": 1, "max_qty": 1},
            ],
            "equip_drops": [
                {"eq_id": "eq_body_moss_mantle", "chance": 0.14},
                {"eq_id": "eq_feet_mill_windboots", "chance": 0.12},
            ],
        },
        "mon_siphon_golem": {
            "id": "mon_siphon_golem",
            "name_zh": "失控汲风魔像 · 零号试作",
            "title_zh": "第一章关底首领",
            "is_unique": True,
            "sprite_key": "mon_siphon_golem",
            "base_level": 12,
            "base_stats": {"max_hp": 14800, "atk": 168, "mag": 112, "def": 104, "agi": 20},
            "per_level": {"max_hp": 1050, "atk": 24, "mag": 16, "def": 14},
            "weakness_elem": "wind",
            "weakness_zh": "风系弱点",
            "guard_stance_enabled": True,
            "exp_reward": 720,
            "bonus_exp_reward": 360,
            "wp_reward": 115,
            "sp_reward": 105,
            "gold_reward": 640,
            "attack_interval_sec": 2.70,
            "attack_range_m": 3.35,
            "telegraph_interval_sec": 7.4,
            "telegraph_cast_sec": 2.15,
            "telegraph_radius_m": 4.9,
            "telegraph_mult": 1.88,
            "telegraph_name_zh": "汲风过载暴岚轰击",
            "loot_table": [
                {"item_id": "item_key_siphon_core", "chance": 1.0, "min_qty": 1, "max_qty": 1},
                {"item_id": "item_mat_siphon_alloy", "chance": 1.0, "min_qty": 2, "max_qty": 3},
                {"item_id": "item_star_nectar", "chance": 1.0, "min_qty": 1, "max_qty": 2},
            ],
            "equip_drops": [
                {"eq_id": "eq_weapon_gale_edge", "chance": 1.0},
                {"eq_id": "eq_off_siphon_buckler", "chance": 0.65},
            ],
        },
    }
    db["enemies"].update(new_enemies)


def expand_ch1_recipes(db: dict[str, Any]) -> None:
    existing = list(db.get("alchemy_recipes", []))
    existing_ids = {r["id"] for r in existing}
    ch1_recipes: list[dict[str, Any]] = [
        {
            "id": "rec_ch1_gale_draught",
            "name_zh": "调和古磨坊风脉合剂",
            "result_type": "item",
            "result_id": "item_ch1_gale_draught",
            "result_qty": 1,
            "gold_cost": 40,
            "ingredients": [
                {"item_id": "item_mat_moss_resin", "qty": 2},
                {"item_id": "item_mat_wind_herb", "qty": 1},
                {"item_id": "item_mat_golden_honey", "qty": 1},
            ],
            "desc_zh": "将古林苔藓晶脂与风铃香草、金风花蜜调和，制成全队群疗与协奏充能合剂。",
        },
        {
            "id": "rec_ch1_wind_pastry",
            "name_zh": "烘焙磨坊风麦酥饼",
            "result_type": "item",
            "result_id": "item_ch1_wind_pastry",
            "result_qty": 1,
            "gold_cost": 35,
            "ingredients": [
                {"item_id": "item_mat_sun_wheat", "qty": 2},
                {"item_id": "item_mat_wild_berry", "qty": 1},
                {"item_id": "item_mat_moss_resin", "qty": 1},
            ],
            "desc_zh": "用古磨坊黄金麦粉裹入野生酸莓与苔藓清蜜烘烤，成为高暴击攻速随身袋干粮。",
        },
        {
            "id": "rec_ch1_siphon_bomb",
            "name_zh": "装填风脉震爆晶瓶",
            "result_type": "item",
            "result_id": "item_ch1_siphon_bomb",
            "result_qty": 1,
            "gold_cost": 55,
            "ingredients": [
                {"item_id": "item_mat_siphon_alloy", "qty": 1},
                {"item_id": "item_mat_wind_crystal", "qty": 2},
            ],
            "desc_zh": "将汲风青铜残片与风鸣原石封入炼金晶瓶，可在战斗中引爆破衡风浪。",
        },
        {
            "id": "rec_gem_wind_seal_spark",
            "name_zh": "晶炼听风初印晶石",
            "result_type": "gem",
            "result_id": "gem_wind_seal_spark",
            "result_qty": 1,
            "gold_cost": 150,
            "ingredients": [
                {"item_id": "item_mat_siphon_alloy", "qty": 2},
                {"item_id": "item_mat_moss_resin", "qty": 2},
                {"item_id": "item_mat_wind_crystal", "qty": 1},
            ],
            "desc_zh": "融合汲风青铜残片、苔藓晶脂与风鸣原石，炼成高敏高暴击与接技增伤史诗晶石。",
        },
    ]
    for rec in ch1_recipes:
        if rec["id"] not in existing_ids:
            existing.append(rec)
    db["alchemy_recipes"] = existing


def add_ch1_chest_rewards(db: dict[str, Any]) -> None:
    chests = dict(db.get("chest_rewards", {}))
    ch1_chests: dict[str, dict[str, Any]] = {
        "r40_east_chest_01": {
            "id": "r40_east_chest_01",
            "name_zh": "东境果园木桥宝箱",
            "zone_zh": "东境商旅王道 · 果园坡",
            "gold": 220,
            "item_id": "item_ch1_gale_draught",
            "eq_id": "eq_head_bandit_hood",
            "gem_id": "",
        },
        "r40_east_chest_02": {
            "id": "r40_east_chest_02",
            "name_zh": "东境商旅驿亭宝箱",
            "zone_zh": "东境商旅王道 · 驿亭南侧",
            "gold": 240,
            "item_id": "item_ch1_wind_pastry",
            "eq_id": "",
            "gem_id": "gem_red_iron_edge",
        },
        "r40_east_chest_03": {
            "id": "r40_east_chest_03",
            "name_zh": "赤铁伏击营地宝箱",
            "zone_zh": "东境商旅王道 · 赤铁营地",
            "gold": 300,
            "item_id": "item_mat_siphon_alloy",
            "eq_id": "eq_hand_red_iron_gauntlets",
            "gem_id": "",
        },
        "r40_east_chest_04": {
            "id": "r40_east_chest_04",
            "name_zh": "东境关城瞭望宝箱",
            "zone_zh": "东境商旅王道 · 关城石台",
            "gold": 360,
            "item_id": "item_ch1_siphon_bomb",
            "eq_id": "eq_weapon_red_iron_blade",
            "gem_id": "",
        },
        "r40_west_chest_01": {
            "id": "r40_west_chest_01",
            "name_zh": "西境伐木营地宝箱",
            "zone_zh": "西境翡翠林道 · 伐木营",
            "gold": 240,
            "item_id": "item_mat_moss_resin",
            "eq_id": "eq_body_moss_mantle",
            "gem_id": "",
        },
        "r40_west_chest_02": {
            "id": "r40_west_chest_02",
            "name_zh": "翡翠林间古碑宝箱",
            "zone_zh": "西境翡翠林道 · 古苔路碑",
            "gold": 280,
            "item_id": "item_ch1_gale_draught",
            "eq_id": "",
            "gem_id": "gem_moss_ward",
        },
        "r40_west_chest_03": {
            "id": "r40_west_chest_03",
            "name_zh": "古磨坊水渠秘宝箱",
            "zone_zh": "西境古磨坊风脉遗迹 · 水渠北侧",
            "gold": 360,
            "item_id": "item_mat_siphon_alloy",
            "eq_id": "eq_feet_mill_windboots",
            "gem_id": "",
        },
        "r40_west_chest_04": {
            "id": "r40_west_chest_04",
            "name_zh": "汲风祭坛镇印宝箱",
            "zone_zh": "西境古磨坊风脉遗迹 · 圆环广场",
            "gold": 480,
            "item_id": "item_star_nectar",
            "eq_id": "eq_acc_wind_seal_crest",
            "gem_id": "gem_siphon_harmony",
        },
    }
    chests.update(ch1_chests)
    db["chest_rewards"] = chests


def populate_waystones(db: dict[str, Any]) -> None:
    db["waystones"] = {
        "waystone_town_plaza": {
            "id": "waystone_town_plaza",
            "name_zh": "晨风镇 · 中央喷泉广场",
            "region_zh": "晨风镇上城区",
            "pos": [2.8, 18.0, 44.5],
            "yaw_deg": 180.0,
            "unlocked_by_default": True,
            "desc_zh": "风铃喷泉广场中央的镇标传世路碑，直通镇长官邸与冒险者总行会。",
        },
        "waystone_harbor_market": {
            "id": "waystone_harbor_market",
            "name_zh": "晨风镇 · 海港拱廊大市集",
            "region_zh": "晨风镇海港层",
            "pos": [0.0, 0.0, 74.0],
            "yaw_deg": 180.0,
            "unlocked_by_default": True,
            "desc_zh": "南港拱廊商船泊位旁的海风路碑，方便迅速采买海鲜、工坊货品与乘船赴南湾。",
        },
        "waystone_north_outskirts": {
            "id": "waystone_north_outskirts",
            "name_zh": "北郊驿站 · 商队营地",
            "region_zh": "晨风北郊",
            "pos": [0.0, 9.0, -182.0],
            "yaw_deg": 180.0,
            "unlocked_by_default": True,
            "desc_zh": "北郊麦田与霍尔商队营地旁的石碑，是前往北郊古遗迹与翠谷的枢纽。",
        },
        "waystone_east_gate": {
            "id": "waystone_east_gate",
            "name_zh": "东境王道 · 商旅驿亭",
            "region_zh": "东境商旅王道",
            "pos": [172.0, 9.0, 0.0],
            "yaw_deg": -90.0,
            "unlocked_by_default": True,
            "desc_zh": "矗立于东境王道商旅驿亭旁的传世风碑，紧邻东境营地篝火与赤铁匪帮据点。",
        },
        "waystone_west_mill": {
            "id": "waystone_west_mill",
            "name_zh": "西境古磨坊 · 风脉遗迹入口",
            "region_zh": "西境古磨坊风脉遗迹",
            "pos": [-248.0, 9.0, 0.0],
            "yaw_deg": 90.0,
            "unlocked_by_default": True,
            "desc_zh": "西境古磨坊风脉遗迹东口风碑，旁设探险营火，可随时整备挑战汲风魔像。",
        },
        "waystone_emerald_highlands": {
            "id": "waystone_emerald_highlands",
            "name_zh": "翡翠高地 · 风鸣石阶营地",
            "region_zh": "风鸣翠谷高地",
            "pos": [0.0, 18.0, -322.0],
            "yaw_deg": 180.0,
            "unlocked_by_default": True,
            "desc_zh": "风鸣翠谷石阶营地旁的云崖风碑，通往云崖大圣堂遗迹与北境凯旋界门。",
        },
        "waystone_south_bay": {
            "id": "waystone_south_bay",
            "name_zh": "南湾群岛 · 渔村篝火营地",
            "region_zh": "南湾翠屿群岛",
            "pos": [-36.0, 3.6, 206.0],
            "yaw_deg": 0.0,
            "unlocked_by_default": True,
            "desc_zh": "南湾翠屿渔村海风篝火旁的路碑，直达海货珍品摊与深礁圣殿群岛。",
        },
    }


def add_ch1_quests(db: dict[str, Any]) -> None:
    quests = dict(db.get("quests", {}))
    ch1_quests: dict[str, dict[str, Any]] = {
        "q_main_ch1_east_escort": {
            "id": "q_main_ch1_east_escort",
            "title_zh": "第一章 · 东境商道的断路之税",
            "quest_type": "main",
            "auto_accept": False,
            "prereq_quest_id": "q_main_windbell_journey",
            "giver_npc_id": "npc_r39_east_gate_captain",
            "giver_name_zh": "东境守关队长 莱昂",
            "turnin_npc_id": "npc_r39_east_gate_captain",
            "turnin_name_zh": "东境守关队长 莱昂",
            "location_zh": "东境商旅王道",
            "turnin_waypoint_xz": [108.0, 6.0],
            "desc_zh": "商队回报东境商旅王道遭到赤铁私掠团强征断路税而阻塞！请沿着东境大道击退 2 组东境劫道佣兵（或队长格雷），清通商路后回报莱昂队长。",
            "objectives": [
                {
                    "id": "obj_ch1_east_bandits",
                    "kind": "defeat_monster",
                    "target_id": "mon_road_bandit|mon_road_bandit_boss",
                    "target_count": 2,
                    "label_zh": "击败东境劫道佣兵或赤铁队长",
                    "waypoint_xz": [168.0, 0.0],
                    "waypoint_label_zh": "东境王道劫道据点",
                }
            ],
            "rewards": {
                "gold": 320,
                "bonus_exp": 300,
                "items": [{"item_id": "item_ch1_gale_draught", "qty": 2}],
                "equips": ["eq_head_bandit_hood"],
                "gems": [],
            },
        },
        "q_main_ch1_west_mill_ruin": {
            "id": "q_main_ch1_west_mill_ruin",
            "title_zh": "第一章 · 古磨坊遗迹与风琴残雕",
            "quest_type": "main",
            "auto_accept": False,
            "prereq_quest_id": "q_main_ch1_east_escort",
            "giver_npc_id": "npc_r39_west_forest_ranger",
            "giver_name_zh": "西境巡林官 席琳",
            "turnin_npc_id": "npc_r39_west_forest_ranger",
            "turnin_name_zh": "西境巡林官 席琳",
            "location_zh": "西境翡翠林道 · 古磨坊风脉遗迹",
            "turnin_waypoint_xz": [-108.0, 6.0],
            "desc_zh": "巡林官席琳侦测到西境翡翠林道尽头的古磨坊传出异常风脉嗡鸣！穿过西境关门深入古磨坊遗迹，调查刻有「Orph-...」的五管风琴石碑，并清除沿途 2 组翡翠苔藓巡猎者。",
            "objectives": [
                {
                    "id": "obj_ch1_inspect_organ",
                    "kind": "inspect_landmark",
                    "target_id": "r40_orph_organ_relief",
                    "target_count": 1,
                    "label_zh": "调查古磨坊残雕「Orph-...」五管风琴石碑",
                    "waypoint_xz": [-284.0, -13.5],
                    "waypoint_label_zh": "古磨坊五管风琴石碑",
                },
                {
                    "id": "obj_ch1_moss_stalkers",
                    "kind": "defeat_monster",
                    "target_id": "mon_moss_stalker",
                    "target_count": 2,
                    "label_zh": "击败翡翠林道苔藓巡猎者",
                    "waypoint_xz": [-208.0, 0.0],
                    "waypoint_label_zh": "西境古林深处",
                },
            ],
            "rewards": {
                "gold": 380,
                "bonus_exp": 340,
                "items": [{"item_id": "item_ch1_siphon_bomb", "qty": 2}],
                "equips": ["eq_feet_mill_windboots"],
                "gems": [],
            },
        },
        "q_main_ch1_siphon_boss": {
            "id": "q_main_ch1_siphon_boss",
            "title_zh": "第一章 · 击破失控汲风魔像",
            "quest_type": "main",
            "auto_accept": False,
            "prereq_quest_id": "q_main_ch1_west_mill_ruin",
            "giver_npc_id": "npc_r39_west_forest_ranger",
            "giver_name_zh": "西境巡林官 席琳",
            "turnin_npc_id": "morris",
            "turnin_name_zh": "镇长莫里斯",
            "location_zh": "西境古磨坊风脉遗迹 · 圆环广场",
            "turnin_waypoint_xz": [0.0, 43.5],
            "desc_zh": "非法汲风管道已令遗迹中心暴走！前往古磨坊圆环广场讨伐 Lv.12 第一章关底首领「失控汲风魔像 · 零号试作」，唤醒源初风印第一阶，随后返回广场向镇长莫里斯复命。",
            "objectives": [
                {
                    "id": "obj_ch1_siphon_golem",
                    "kind": "defeat_monster",
                    "target_id": "mon_siphon_golem",
                    "target_count": 1,
                    "label_zh": "讨伐「失控汲风魔像 · 零号试作」",
                    "waypoint_xz": [-304.0, 0.0],
                    "waypoint_label_zh": "古磨坊遗迹圆环广场",
                }
            ],
            "rewards": {
                "gold": 600,
                "bonus_exp": 520,
                "wind_seal_stage": 1,
                "items": [
                    {"item_id": "item_ch1_gale_draught", "qty": 2},
                    {"item_id": "item_ch1_wind_pastry", "qty": 1},
                ],
                "equips": ["eq_acc_wind_seal_crest"],
                "gems": ["gem_wind_seal_spark"],
            },
        },
        "q_main_ch1_report_morris": {
            "id": "q_main_ch1_report_morris",
            "title_zh": "第一章终章 · 北境凯旋远行前奏",
            "quest_type": "main",
            "auto_accept": False,
            "prereq_quest_id": "q_main_ch1_siphon_boss",
            "giver_npc_id": "morris",
            "giver_name_zh": "镇长莫里斯",
            "turnin_npc_id": "morris",
            "turnin_name_zh": "镇长莫里斯",
            "location_zh": "上城区 · 风铃喷泉广场 / 北境通世凯旋界门",
            "turnin_waypoint_xz": [0.0, 43.5],
            "desc_zh": "源初风印一阶已然觉醒！在喷泉广场与镇长莫里斯共商王都线索，或亲赴云崖高地尽头的北境通世凯旋界门眺望远行之路，随后向莫里斯完成第一章汇报。",
            "objectives": [
                {
                    "id": "obj_ch1_epilogue",
                    "kind": "visit_world_gate",
                    "target_id": "world_gate_north",
                    "target_count": 1,
                    "alt_event": {"kind": "talk_npc", "target_id": "morris"},
                    "label_zh": "与镇长莫里斯交谈 或 抵达北境通世凯旋界门",
                    "waypoint_xz": [0.0, -496.0],
                    "waypoint_label_zh": "北境通世凯旋界门 / 喷泉广场",
                }
            ],
            "rewards": {
                "gold": 500,
                "bonus_exp": 450,
                "items": [{"item_id": "item_star_nectar", "qty": 1}],
                "equips": ["eq_off_siphon_buckler"],
                "gems": ["gem_siphon_harmony"],
            },
        },
        "q_side_ch1_mill_gear": {
            "id": "q_side_ch1_mill_gear",
            "title_zh": "磨坊账房的旧齿轮",
            "quest_type": "side",
            "auto_accept": False,
            "giver_npc_id": "hawk",
            "giver_name_zh": "铁匠 霍克",
            "turnin_npc_id": "hawk",
            "turnin_name_zh": "铁匠 霍克",
            "location_zh": "中层西区 · 霍克锻造工坊",
            "turnin_waypoint_xz": [-74.0, -25.0],
            "desc_zh": "霍克年轻时曾帮西境古磨坊修过主风轮，托你顺道采集 2 处矿脉补充锻钢料，并在西境古磨坊附近累计开启 2 只秘藏宝箱寻回旧账房铸件。",
            "objectives": [
                {
                    "id": "obj_ch1_mill_ore",
                    "kind": "gather_kind",
                    "target_id": "ore",
                    "target_count": 2,
                    "label_zh": "采集 2 处矿脉素材",
                    "waypoint_xz": [-268.0, 12.0],
                    "waypoint_label_zh": "古磨坊周边矿脉",
                },
                {
                    "id": "obj_ch1_mill_chests",
                    "kind": "open_chests",
                    "target_id": "",
                    "target_count": 2,
                    "label_zh": "探索并累计开启 2 只秘藏宝箱",
                    "waypoint_xz": [-268.0, 19.5],
                    "waypoint_label_zh": "古磨坊秘藏宝箱",
                },
            ],
            "rewards": {
                "gold": 320,
                "bonus_exp": 280,
                "items": [{"item_id": "item_mat_siphon_alloy", "qty": 2}],
                "equips": ["eq_hand_red_iron_gauntlets"],
                "gems": [],
            },
        },
        "q_side_ch1_morning_herb": {
            "id": "q_side_ch1_morning_herb",
            "title_zh": "药罐里的晨风草",
            "quest_type": "side",
            "auto_accept": False,
            "giver_npc_id": "mia",
            "giver_name_zh": "面包坊主 米娅",
            "turnin_npc_id": "mia",
            "turnin_name_zh": "面包坊主 米娅",
            "location_zh": "中层西区 · 米娅蜂蜜面包坊",
            "turnin_waypoint_xz": [12.0, 77.0],
            "desc_zh": "米娅想用西境林道与古磨坊旁清晨带露的草药调一罐暖胃安神香茶，帮她采集 3 处草药节点带回面包坊吧。",
            "objectives": [
                {
                    "id": "obj_ch1_morning_herb",
                    "kind": "gather_kind",
                    "target_id": "herb",
                    "target_count": 3,
                    "label_zh": "采集 3 处草药节点 (晨风草 / 星辉薄荷)",
                    "waypoint_xz": [-276.0, -18.0],
                    "waypoint_label_zh": "古磨坊林间草药",
                }
            ],
            "rewards": {
                "gold": 260,
                "bonus_exp": 240,
                "items": [{"item_id": "item_ch1_wind_pastry", "qty": 2}],
                "equips": ["eq_body_moss_mantle"],
                "gems": [],
            },
        },
        "q_side_ch1_road_captain": {
            "id": "q_side_ch1_road_captain",
            "title_zh": "东境悬赏 · 赤铁劫道队长格雷",
            "quest_type": "side",
            "auto_accept": False,
            "giver_npc_id": "npc_r39_east_gate_captain",
            "giver_name_zh": "东境守关队长 莱昂",
            "turnin_npc_id": "npc_r39_east_gate_captain",
            "turnin_name_zh": "东境守关队长 莱昂",
            "location_zh": "东境商旅王道",
            "turnin_waypoint_xz": [108.0, 6.0],
            "desc_zh": "Lv.11 冠名精英「赤铁劫道队长 · 格雷」仍率残部驻守东境王道东段营地。前往将其正面击溃，彻底瓦解断路私税团伙！",
            "objectives": [
                {
                    "id": "obj_ch1_road_captain",
                    "kind": "defeat_monster",
                    "target_id": "mon_road_bandit_boss",
                    "target_count": 1,
                    "label_zh": "击败冠名精英「赤铁劫道队长 · 格雷」",
                    "waypoint_xz": [206.0, -10.0],
                    "waypoint_label_zh": "东境王道赤铁营地",
                }
            ],
            "rewards": {
                "gold": 480,
                "bonus_exp": 420,
                "items": [{"item_id": "item_ch1_gale_draught", "qty": 2}],
                "equips": [],
                "gems": ["gem_red_iron_edge"],
            },
        },
    }
    quests.update(ch1_quests)
    db["quests"] = quests


def _collect_strings(obj: Any, out: list[str]) -> None:
    if isinstance(obj, str):
        out.append(obj)
    elif isinstance(obj, list):
        for v in obj:
            _collect_strings(v, out)
    elif isinstance(obj, dict):
        for v in obj.values():
            _collect_strings(v, out)


def validate_database(db: dict[str, Any]) -> None:
    assert db.get("schema_version") == "r40_ch1_wind_seal_v1", f"Bad schema_version: {db.get('schema_version')}"
    assert ICONS_DIR.exists(), f"Missing icons dir: {ICONS_DIR}"
    available_icons = {p.stem for p in ICONS_DIR.glob("*.png")}
    assert len(available_icons) > 0, "No icons found!"

    cfg = db.get("combat_config", {})
    assert abs(float(cfg.get("out_of_combat_regen_delay_sec", -1.0)) - 0.50) < 1e-6
    assert abs(float(cfg.get("out_of_combat_hp_pct_per_sec", -1.0)) - 0.24) < 1e-6
    assert abs(float(cfg.get("post_combat_revive_hp_pct", -1.0)) - 0.35) < 1e-6

    items = db["items"]
    equips = db["equipment"]
    gems = db["chime_gems"]
    arts = db["arts"]
    heroes = db["heroes"]
    enemies = db["enemies"]
    recipes = db["alchemy_recipes"]
    chests = db["chest_rewards"]
    quests = db["quests"]
    waystones = db["waystones"]

    assert len(items) >= 67, f"Expected >= 67 items, got {len(items)}"
    assert len(equips) >= 73, f"Expected >= 73 equips, got {len(equips)}"
    assert len(gems) >= 22, f"Expected >= 22 gems, got {len(gems)}"
    assert len(recipes) == 20, f"Expected 20 recipes, got {len(recipes)}"
    assert len(enemies) == 15, f"Expected 15 enemies, got {len(enemies)}"
    assert len(chests) == 44, f"Expected 44 chest_rewards, got {len(chests)}"
    assert len(quests) == 18, f"Expected 18 quests, got {len(quests)}"
    assert len(waystones) == 7, f"Expected 7 waystones, got {len(waystones)}"

    # 1. Verify EVERY icon_key exists on disk
    broken_icons: list[str] = []
    for bucket_name, bucket in [("item", items), ("equipment", equips), ("gem", gems)]:
        for eid, entry in bucket.items():
            ik = str(entry.get("icon_key", "")).strip()
            if not ik or ik not in available_icons:
                broken_icons.append(f"{bucket_name}:{eid} -> {ik!r}")
            assert "sell_price" in entry and isinstance(entry["sell_price"], int), f"{eid} missing int sell_price"
            if bucket_name == "item" and entry.get("category") == "key":
                assert entry["sell_price"] == 0, f"key item {eid} sell_price != 0"
            else:
                assert entry["sell_price"] > 0, f"{eid} sell_price <= 0"
            assert str(entry.get("source_zh", "")).strip(), f"{eid} missing source_zh"
            assert str(entry.get("shop_id", "")) in VALID_SHOPS, f"{eid} invalid shop_id {entry.get('shop_id')!r}"
            for ex_s in entry.get("extra_shop_ids", []):
                assert ex_s in VALID_SHOPS and ex_s != "", f"{eid} invalid extra_shop_id {ex_s!r}"
            if bucket_name == "equipment":
                assert entry.get("slot") in VALID_SLOTS, f"{eid} bad slot {entry.get('slot')}"
    assert not broken_icons, f"Broken icon_keys: {broken_icons}"

    # 2. Verify Ch1 Monsters, Awakening Art, Equipment, Waystones
    for mon_id in ("mon_road_bandit", "mon_road_bandit_boss", "mon_moss_stalker", "mon_siphon_golem"):
        assert mon_id in enemies, f"Missing Ch1 enemy {mon_id}"
        ed = enemies[mon_id]
        for drop in ed.get("loot_table", []):
            assert drop["item_id"] in items, f"Enemy {mon_id} broken loot {drop['item_id']}"
        for eq_drop in ed.get("equip_drops", []):
            assert eq_drop["eq_id"] in equips, f"Enemy {mon_id} broken eq_drop {eq_drop['eq_id']}"

    assert "art_aren_gale_flash" in arts
    assert arts["art_aren_gale_flash"].get("requires_wind_seal_stage") == 1
    assert "art_aren_gale_flash" in heroes["aren"]["unlockable_arts"]
    assert "eq_weapon_red_iron_blade" in equips and "eq_weapon_gale_edge" in equips

    for wid in WAYSTONE_IDS:
        assert wid in waystones, f"Missing waystone {wid}"
        ws = waystones[wid]
        assert isinstance(ws.get("pos"), list) and len(ws["pos"]) == 3

    # 3. Verify Recipes (20)
    for rec in recipes:
        rtype = rec.get("result_type", "item")
        rid = rec.get("result_id", "")
        if rtype == "gem":
            assert rid in gems, f"Recipe {rec['id']} broken gem {rid}"
        elif rtype == "equipment":
            assert rid in equips, f"Recipe {rec['id']} broken eq {rid}"
        else:
            assert rid in items, f"Recipe {rec['id']} broken item {rid}"
        for ing in rec.get("ingredients", []):
            iid = ing.get("item_id", "")
            assert iid in items, f"Recipe {rec['id']} broken ingredient {iid}"
            assert int(ing.get("qty", 0)) >= 1

    # 4. Verify Chests (44/44)
    for cid in ALL_44_CHEST_IDS:
        assert cid in chests, f"Missing chest_reward {cid}"
        c = chests[cid]
        assert str(c.get("name_zh", "")).strip(), f"Chest {cid} missing name_zh"
        iid = str(c.get("item_id", ""))
        eq_id = str(c.get("eq_id", ""))
        gid = str(c.get("gem_id", ""))
        if iid:
            assert iid in items or iid in gems, f"Chest {cid} broken item_id {iid}"
        if eq_id:
            assert eq_id in equips, f"Chest {cid} broken eq_id {eq_id}"
        if gid:
            assert gid in gems, f"Chest {cid} broken gem_id {gid}"

    # 5. Verify Quests (18: 5 main + 13 side)
    main_cnt = sum(1 for q in quests.values() if q.get("quest_type") == "main")
    side_cnt = sum(1 for q in quests.values() if q.get("quest_type") == "side")
    assert main_cnt == 5 and side_cnt == 13, f"Quest split invalid: main={main_cnt}, side={side_cnt}"

    valid_obj_kinds = {
        "gather_any", "gather_kind", "gather_item",
        "defeat_monster", "defeat_any",
        "visit_zone", "visit_world_gate",
        "craft_any", "open_chests", "talk_npc",
        "inspect_landmark",
    }
    for qid, q in quests.items():
        assert q.get("id") == qid
        prereq = str(q.get("prereq_quest_id", ""))
        if prereq:
            assert prereq in quests, f"Quest {qid} broken prereq {prereq}"
        objs = q.get("objectives", [])
        assert isinstance(objs, list) and len(objs) >= 1
        for obj in objs:
            kind = obj.get("kind")
            assert kind in valid_obj_kinds, f"Quest {qid} bad obj kind {kind}"
            assert int(obj.get("target_count", 0)) >= 1
            if kind == "defeat_monster":
                for part in str(obj.get("target_id", "")).split("|"):
                    assert part in enemies, f"Quest {qid} broken monster {part}"
            if kind == "gather_item":
                assert obj.get("target_id") in items, f"Quest {qid} broken gather_item {obj.get('target_id')}"
        rew = q.get("rewards", {})
        for ri in rew.get("items", []):
            assert ri.get("item_id") in items, f"Quest {qid} broken reward item {ri.get('item_id')}"
        for req_eq in rew.get("equips", []):
            assert req_eq in equips, f"Quest {qid} broken reward eq {req_eq}"
        for rg in rew.get("gems", []):
            assert rg in gems, f"Quest {qid} broken reward gem {rg}"

    # 6. Chinese glyph coverage check
    try:
        from fontTools.ttLib import TTFont
    except ImportError as exc:
        raise RuntimeError("fontTools is required to verify 0 missing Chinese glyphs!") from exc

    strings: list[str] = []
    _collect_strings(db, strings)
    non_ascii = {ch for s in strings for ch in s if ord(ch) >= 0x80}
    for fp in (FONT_MEDIUM, FONT_REGULAR):
        assert fp.exists(), f"Missing font file: {fp}"
        tt = TTFont(str(fp))
        cmap = tt.getBestCmap() or {}
        missing = sorted(ch for ch in non_ascii if ord(ch) not in cmap)
        assert not missing, f"Font {fp.name} missing {len(missing)} glyphs: {missing[:20]}"

    print(
        f"[R40 VALIDATE] ALL PASS | items={len(items)} equips={len(equips)} gems={len(gems)} "
        f"recipes={len(recipes)} chests={len(chests)}/44 quests={len(quests)} (5 main + 13 side) "
        f"enemies={len(enemies)} waystones={len(waystones)} broken_icons=0 "
        f"glyphs={len(non_ascii)} (0 missing in {FONT_MEDIUM.name})"
    )


def main() -> int:
    assert R39_DB.exists(), f"Missing baseline R39 database: {R39_DB}"
    db = json.loads(R39_DB.read_text(encoding="utf-8"))
    db["schema_version"] = "r40_ch1_wind_seal_v1"

    configure_ooc_recovery(db)
    add_ch1_items_gear_gems_arts(db)
    add_ch1_enemies(db)
    expand_ch1_recipes(db)
    add_ch1_chest_rewards(db)
    populate_waystones(db)
    add_ch1_quests(db)

    validate_database(db)

    R40_DB.parent.mkdir(parents=True, exist_ok=True)
    R40_DB.write_text(json.dumps(db, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"[R40 DB] Generated {R40_DB}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
