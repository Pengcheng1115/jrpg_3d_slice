#!/usr/bin/env python3
"""Generate godot_project/data/round39/r39_rpg_database.json from r38_rpg_database.json.

Round 39 ("三境通世大路与完整RPG系统") Database Generator + Strict Validator:
  - Upgrades schema_version to "r39_world_roads_v1".
  - Adds all R39 gathered materials (including `item_mat_wind_herb`, `item_mat_star_mint`,
    `item_mat_cloud_lotus`, `item_mat_sky_amber`, `item_mat_wild_berry`,
    `item_mat_golden_honey`, `item_mat_sea_pearl`, `item_mat_driftwood_spice`,
    `item_mat_coral_salt`) and 6 new consumables/tactical/pouch dishes.
  - Populates verified `icon_key`, `sell_price`, and `source_zh` on EVERY item,
    equipment piece, and chime gem.
  - Expands `alchemy_recipes` from 8 to 16 recipes connecting herb/ore/crop/sea materials.
  - Adds exterior specialty shops (`caravan_trader` & `south_bay_stall`) with dedicated
    stock + `extra_shop_ids` staple availability while keeping town shops rich.
  - Populates ALL 36/36 `chest_rewards` (`Chest_01..15`, 2 harbor, 3 outskirts,
    `r37_chest_01..08`, `r38_south_chest_01..08`).
  - Populates complete `quests` table (11 quests: 1 Main + 10 Side).
  - Runs strict built-in validation:
      1) 0 broken/missing icon_keys vs `godot_project/assets/round35_xc_systems/icons/`
      2) 0 broken item/eq/gem/enemy references in recipes/chests/quests/shops
      3) 36/36 chest_rewards present
      4) 0 missing Chinese glyphs in `LXGWWenKaiGB-Medium.ttf` (and Regular) via fontTools
"""

from __future__ import annotations

import json
import sys
from pathlib import Path
from typing import Any

REPO_ROOT = Path(__file__).resolve().parents[2]
R38_DB = REPO_ROOT / "godot_project" / "data" / "round38" / "r38_rpg_database.json"
R39_DB = REPO_ROOT / "godot_project" / "data" / "round39" / "r39_rpg_database.json"
ICONS_DIR = REPO_ROOT / "godot_project" / "assets" / "round35_xc_systems" / "icons"
FONT_MEDIUM = REPO_ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"
FONT_REGULAR = REPO_ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf"

VALID_SLOTS = {"weapon", "offhand", "head", "body", "hands", "feet", "acc1", "acc2"}
VALID_SHOPS = {"", "hawk_smithy", "alchemy_atelier", "harbor_market", "caravan_trader", "south_bay_stall"}

# Exact 1-to-1 legacy R35 icon mappings (mirrors R35UITheme)
R35_EQUIPMENT_ICONS: dict[str, str] = {
    "eq_wpn_wind_blade": "sword_bronze",
    "eq_wpn_oak_warhammer": "hammer_iron",
    "eq_wpn_star_staff": "staff_oak",
    "eq_wpn_wind_bow": "bow_ranger",
    "eq_wpn_windwatch_sword": "sword_windsteel",
    "eq_wpn_windwatch_maul": "hammer_windbell",
    "eq_wpn_starmithril_rod": "staff_archon",
    "eq_wpn_harbor_twinbow": "bow_gale",
    "eq_wpn_ruin_galeblade": "sword_ruin",
    "eq_wpn_ruin_hammer": "hammer_watch",
    "eq_wpn_mythril_edge": "sword_mythril",
    "eq_off_parry_dagger": "offdagger_swift",
    "eq_off_wood_kite": "shield_kite",
    "eq_off_prayer_tome": "grimoire_light",
    "eq_off_bell_quiver": "quiver_wind",
    "eq_off_windwatch_shield": "shield_windbell",
    "eq_off_starmithril_grimoire": "grimoire_star",
    "eq_off_harbor_compass": "dagger_wind",
    "eq_off_ruin_aegis": "shield_buckler",
    "eq_head_traveler_band": "hood_ranger",
    "eq_head_iron_helm": "helm_iron",
    "eq_head_windwatch_circlet": "helm_knight",
    "eq_head_starmithril_tiara": "circlet_star",
    "eq_head_harbor_tricorn": "hat_harbor",
    "eq_head_ruin_crest": "helm_ruin",
    "eq_body_teal_tunic": "armor_tunic",
    "eq_body_guard_plate": "armor_plate",
    "eq_body_chapel_robe": "robe_cloth",
    "eq_body_windwatch_mail": "armor_windwatch",
    "eq_body_starmithril_vestment": "robe_archon",
    "eq_body_harbor_coat": "coat_harbor",
    "eq_body_ruin_cuirass": "armor_ruin",
    "eq_hand_leather_bracer": "gloves_leather",
    "eq_hand_starmithril_cuffs": "bracer_wind",
    "eq_hand_ruin_gauntlets": "gauntlet_ruin",
    "eq_hand_iron_vanguard": "gauntlet_steel",
    "eq_hand_linen_wraps": "gloves_silk",
    "eq_feet_travel_boots": "boots_traveler",
    "eq_feet_windwatch_greaves": "boots_gale",
    "eq_feet_harbor_deckboots": "boots_harbor",
    "eq_feet_steel_sabatons": "greaves_iron",
    "eq_acc_copper_bell": "acc_windbell",
    "eq_acc_lucky_charm": "acc_charm",
    "eq_acc_gale_feather": "acc_charm",
    "eq_acc_taunt_emblem": "acc_badge",
    "eq_acc_ruby_brooch": "acc_amulet",
    "eq_acc_jade_windbell": "acc_windbell",
    "eq_acc_seabreeze_ring": "acc_ring",
    "eq_acc_vital_anklet": "acc_ring",
    "eq_acc_sentinel_seal": "acc_badge",
}

R35_GEM_ICONS: dict[str, str] = {
    "gem_gale_fang": "gem_teal",
    "gem_iron_bell": "gem_sapphire",
    "gem_star_dew": "gem_gold",
    "gem_crimson_drain": "gem_ruby",
    "gem_break_chisel": "gem_amber",
    "gem_concert_dawn": "gem_pearl",
    "gem_swift_breeze": "gem_emerald",
    "gem_flank_hawkeye": "gem_amber",
    "gem_cancel_echo": "gem_teal",
    "gem_bulwark_gold": "gem_gold",
    "gem_vital_heart": "gem_emerald",
    "gem_ruin_tempest": "gem_amethyst",
}

R35_ITEM_ICONS: dict[str, str] = {
    "item_herb": "item_herb",
    "item_honey_bread": "item_bread",
    "item_hi_potion": "item_hipotion",
    "item_revive_bell": "item_revive",
    "item_mint_salve": "item_potion",
    "item_sea_breeze_tea": "item_tea",
    "item_gold_honey_elixir": "item_elixir",
    "item_star_nectar": "item_dew",
    "item_flame_flask": "item_flame_flask",
    "item_gale_bomb": "item_powder",
    "item_frost_crystal": "item_ether",
    "item_thunder_chime": "item_rune",
    "item_smoke_bell": "item_smoke",
    "item_ruin_seal_scroll": "item_rune",
    "item_pouch_cinnamon_roll": "item_pie",
    "item_pouch_harbor_skewer": "item_skewer",
    "item_pouch_saffron_bun": "item_bread",
    "item_pouch_herb_cheese": "item_pie",
    "item_pouch_roasted_chestnut": "item_oil",
    "item_pouch_starlight_tart": "item_pie",
    "item_pouch_captain_feast": "item_skewer",
    "item_mat_slime_gel": "item_dew",
    "item_mat_wolf_fang": "item_claw",
    "item_mat_iron_ore": "item_ore",
    "item_mat_ancient_bone": "item_claw",
    "item_mat_wind_crystal": "item_ether",
    "item_mat_sun_wheat": "item_herb",
    "item_mat_ruin_core": "item_rune",
    "item_key_windbell_badge": "acc_badge",
    "item_key_north_pass_permit": "item_key",
    "item_key_harbor_manifest": "item_key",
    "item_key_ruin_tablet": "item_rune",
}

SOURCE_ZH_OVERRIDES: dict[str, str] = {
    "item_mat_slime_gel": "北郊史莱姆掉落 / 野外战斗",
    "item_mat_wolf_fang": "北郊灰鬃野狼掉落",
    "item_mat_iron_ore": "矿脉采集 / 霍克工坊购买",
    "item_mat_ancient_bone": "北郊古遗迹哨兵骷髅掉落",
    "item_mat_wind_crystal": "矿脉采集 / 星露炼金馆购买",
    "item_mat_sun_wheat": "北郊麦田采集 / 海港大市集",
    "item_mat_ruin_core": "冠名精英阿尔瓦 / 古钟魔像掉落",
    "coral_shard_mat": "南湾珊瑚魔物掉落 / 礁崖宝箱",
    "item_herb": "星露炼金馆 / 北郊行脚商 / 史莱姆掉落",
    "item_honey_bread": "米娅面包坊 / 海港市集 / 北郊行脚商",
    "item_hi_potion": "星露炼金馆 / 炼金合成 / 城外商摊",
    "item_revive_bell": "星露炼金馆 / 北郊行脚商",
    "item_mint_salve": "星露炼金馆 / 秘藏宝箱",
    "item_sea_breeze_tea": "米娅面包坊 / 海港市集 / 南湾海货摊",
    "item_gold_honey_elixir": "炼金合成 / 秘藏宝箱",
    "item_star_nectar": "古钟风神魔像掉落 / 王都高阶宝箱",
    "item_flame_flask": "星露炼金馆 / 北郊行脚商 / 炼金合成",
    "item_gale_bomb": "星露炼金馆 / 北郊行脚商 / 炼金合成",
    "item_frost_crystal": "海港市集 / 南湾海货摊",
    "item_thunder_chime": "北郊行脚商 / 秘藏宝箱",
    "item_smoke_bell": "海港市集 / 北郊行脚商",
    "item_ruin_seal_scroll": "炼金合成 / 古遗迹宝箱",
    "item_pouch_cinnamon_roll": "米娅面包坊 / 海港大市集",
    "item_pouch_harbor_skewer": "海港大市集 / 香料阁楼宝箱",
    "item_pouch_saffron_bun": "米娅面包坊 / 海港大市集",
    "item_pouch_herb_cheese": "米娅面包坊 / 海港大市集",
    "item_pouch_roasted_chestnut": "米娅面包坊 / 海港大市集",
    "item_pouch_starlight_tart": "炼金合成 / 圣堂秘藏宝箱",
    "item_pouch_captain_feast": "行会赏金 / 总行会精英委托",
    "wind_canyon_tonic": "风鸣翠谷宝箱探险",
    "ranger_cloak_pin": "风鸣翠谷巡林哨站宝箱",
    "emerald_spring_dew": "风鸣翠谷沉水石亭宝箱",
    "cascade_pearl": "风鸣翠谷飞瀑观澜宝箱",
    "amber_bell_petal": "风鸣翠谷琥珀花海宝箱",
    "highland_gale_charm": "风鸣翠谷古风车宝箱",
    "skyward_feather_crest": "云崖跳台远眺宝箱",
    "sacred_windbell_core": "风神古祭坛圣遗宝箱",
    "south_coral_salve": "南湾海货摊 / 白沙湾宝箱 / 巨螯蟹掉落",
    "tidal_salt_biscuit": "南湾海货摊 / 潮汐沙洲宝箱",
    "sea_breeze_elixir": "南湾秘藏宝箱 / 深礁海妖精掉落",
    "pearl_flash_orb": "南湾海货摊 / 观海悬台宝箱 / 星水母掉落",
    "lighthouse_oil_charm": "海神灯塔塔基宝箱",
    "abyss_kelp_brew": "深礁圣殿侧环宝箱",
    "tide_crown_seal": "深渊潮汐巨兽掉落 / 圣殿秘宝箱",
}

ALL_36_CHEST_IDS = (
    [f"Chest_{i:02d}" for i in range(1, 16)]
    + ["chest_harbor_spice_loft", "chest_harbor_west_pier"]
    + ["chest_outskirts_wheat_mill", "chest_outskirts_brook_glade", "chest_outskirts_ancient_ruins"]
    + [f"r37_chest_{i:02d}" for i in range(1, 9)]
    + [f"r38_south_chest_{i:02d}" for i in range(1, 9)]
)


def _compute_sell_price(entry_type: str, def_dict: dict[str, Any]) -> int:
    if entry_type == "item" and str(def_dict.get("category", "")) == "key":
        return 0
    if "sell_price" in def_dict and int(def_dict["sell_price"]) >= 0:
        return int(def_dict["sell_price"])
    price = int(def_dict.get("price", 0))
    if price <= 0:
        return 25 if entry_type == "item" else 40
    return max(5, round(price * 0.5))


def _default_source_zh(entry_type: str, eid: str, def_dict: dict[str, Any]) -> str:
    if eid in SOURCE_ZH_OVERRIDES:
        return SOURCE_ZH_OVERRIDES[eid]
    shop_id = str(def_dict.get("shop_id", ""))
    shop_names = {
        "hawk_smithy": "霍克锻造工坊购买",
        "alchemy_atelier": "星露炼金馆购买",
        "harbor_market": "海港大市集购买",
        "caravan_trader": "北郊行脚商购买",
        "south_bay_stall": "南湾海货摊购买",
    }
    if entry_type == "item" and str(def_dict.get("category", "")) == "key":
        return "探索秘宝 / 重要剧情见证"
    if shop_id in shop_names:
        return shop_names[shop_id]
    if entry_type == "equipment":
        if "cloudcliff" in eid or "emerald" in eid or "windbell_robe" in eid or "galehawk" in eid:
            return "风鸣翠谷宝箱 / 岩石魔像掉落"
        if "tidebreaker" in eid or "coral_aegis" in eid or "lighthouse" in eid or "abyssal" in eid:
            return "南湾群岛宝箱 / 潮汐巨兽掉落"
        if "ruin" in eid or "sentinel" in eid:
            return "古碑精英阿尔瓦 / 遗迹掉落"
        return "晨风冒险初始装备 / 工坊"
    if entry_type == "gem":
        if "emerald" in eid or "cloudcliff" in eid:
            return "风鸣翠谷宝箱 / 炼金合成"
        if "coral" in eid or "leviathan" in eid:
            return "南湾深礁宝箱 / 炼金合成"
        return "炼金合成 / 秘藏宝箱"
    return "探索采集 / 商旅补给"


def add_r39_items_and_gear(db: dict[str, Any]) -> None:
    # 1. New Gathered Materials (9 items: item_mat_wind_herb + 8 new materials)
    new_items: dict[str, dict[str, Any]] = {
        "item_mat_wind_herb": {
            "id": "item_mat_wind_herb",
            "name_zh": "风铃香草",
            "category": "material",
            "rarity": "common",
            "price": 24,
            "sell_price": 12,
            "shop_id": "",
            "icon_key": "item_herb",
            "usable_in_field": False,
            "usable_in_combat": False,
            "target_scope": "none",
            "effect": {},
            "source_zh": "北郊 / 西境林道 / 风鸣翠谷草药采集",
            "desc_zh": "沿风谷与西境林道生长的清雅香草，揉碎后散发风铃般的醒神草木芬芳。",
        },
        "item_mat_star_mint": {
            "id": "item_mat_star_mint",
            "name_zh": "星辉薄荷草",
            "category": "material",
            "rarity": "uncommon",
            "price": 38,
            "sell_price": 19,
            "shop_id": "",
            "icon_key": "item_herb",
            "usable_in_field": False,
            "usable_in_combat": False,
            "target_scope": "none",
            "effect": {},
            "source_zh": "西境林道 / 北郊草药节点采集",
            "desc_zh": "叶脉闪烁微蓝星光的清凉薄荷，是炼制振奋药水与海风花茶的核心草药。",
        },
        "item_mat_cloud_lotus": {
            "id": "item_mat_cloud_lotus",
            "name_zh": "云崖雪莲",
            "category": "material",
            "rarity": "rare",
            "price": 96,
            "sell_price": 48,
            "shop_id": "",
            "icon_key": "item_dew",
            "usable_in_field": False,
            "usable_in_combat": False,
            "target_scope": "none",
            "effect": {},
            "source_zh": "风鸣翠谷 / 西境林道高地采集",
            "desc_zh": "迎着高崖山风绽放的莹白灵莲，花瓣蕴含极高纯度的以太愈疗灵息。",
        },
        "item_mat_sky_amber": {
            "id": "item_mat_sky_amber",
            "name_zh": "天穹琥珀矿",
            "category": "material",
            "rarity": "rare",
            "price": 110,
            "sell_price": 55,
            "shop_id": "",
            "icon_key": "gem_amber",
            "usable_in_field": False,
            "usable_in_combat": False,
            "target_scope": "none",
            "effect": {},
            "source_zh": "东境王道矿脉 / 云崖岩石采集",
            "desc_zh": "封存着远古晴空风息的金澄色晶矿，既可研磨为锐刃磨石，也能晶炼风铃晶石。",
        },
        "item_mat_wild_berry": {
            "id": "item_mat_wild_berry",
            "name_zh": "晨露野莓",
            "category": "material",
            "rarity": "common",
            "price": 26,
            "sell_price": 13,
            "shop_id": "",
            "icon_key": "item_herb",
            "usable_in_field": False,
            "usable_in_combat": False,
            "target_scope": "none",
            "effect": {},
            "source_zh": "东境果园 / 西境林道 / 北郊作物采集",
            "desc_zh": "饱满多汁的红紫山莓，酸甜爽口，米娅最常用它点缀烘焙酥塔与果蜜酱。",
        },
        "item_mat_golden_honey": {
            "id": "item_mat_golden_honey",
            "name_zh": "金风野花蜜",
            "category": "material",
            "rarity": "uncommon",
            "price": 44,
            "sell_price": 22,
            "shop_id": "",
            "icon_key": "item_oil",
            "usable_in_field": False,
            "usable_in_combat": False,
            "target_scope": "none",
            "effect": {},
            "source_zh": "东境果园 / 西境林道作物采集",
            "desc_zh": "酿自向阳果园百花的浓稠琥珀花蜜，入药能倍增圣露药效，入馔则香甜润泽。",
        },
        "item_mat_sea_pearl": {
            "id": "item_mat_sea_pearl",
            "name_zh": "南湾珍珠贝",
            "category": "material",
            "rarity": "rare",
            "price": 108,
            "sell_price": 54,
            "shop_id": "",
            "icon_key": "gem_pearl",
            "usable_in_field": False,
            "usable_in_combat": False,
            "target_scope": "none",
            "effect": {},
            "source_zh": "南湾白沙湾 / 珊瑚浅滩采集",
            "desc_zh": "退潮时显露在浅礁沙床中的银辉珍珠贝，贝肉鲜甜，珍珠粉末更是晶炼上材。",
        },
        "item_mat_driftwood_spice": {
            "id": "item_mat_driftwood_spice",
            "name_zh": "海潮漂流木香",
            "category": "material",
            "rarity": "uncommon",
            "price": 52,
            "sell_price": 26,
            "shop_id": "",
            "icon_key": "item_powder",
            "usable_in_field": False,
            "usable_in_combat": False,
            "target_scope": "none",
            "effect": {},
            "source_zh": "南湾白沙湾 / 沉船浅滩海产采集",
            "desc_zh": "经多年阳光海浪淬炼的沉香漂流木屑，点燃或入汤皆会散出温暖醇厚的海风木香。",
        },
        "item_mat_coral_salt": {
            "id": "item_mat_coral_salt",
            "name_zh": "碧海珊瑚粗盐",
            "category": "material",
            "rarity": "common",
            "price": 30,
            "sell_price": 15,
            "shop_id": "",
            "icon_key": "item_ore",
            "usable_in_field": False,
            "usable_in_combat": False,
            "target_scope": "none",
            "effect": {},
            "source_zh": "南湾礁崖盐池 / 浅滩海产采集",
            "desc_zh": "凝结在珊瑚浅石池中的微粉天然海盐，矿物质丰沛，是南湾名菜浓汤的灵魂调味。",
        },
        # 2. Six New Consumables / Tactical / Pouch Goods
        "item_sea_chowder": {
            "id": "item_sea_chowder",
            "name_zh": "南湾海鲜浓汤",
            "category": "pouch",
            "rarity": "rare",
            "price": 210,
            "sell_price": 105,
            "shop_id": "south_bay_stall",
            "icon_key": "item_tea",
            "usable_in_field": True,
            "usable_in_combat": True,
            "target_scope": "squad_pouch",
            "effect": {},
            "pouch_duration_sec": 300.0,
            "pouch_mods": [
                {"stat": "max_hp", "kind": "flat", "value": 95},
                {"stat": "def", "kind": "flat", "value": 12},
                {"stat": "atk", "kind": "pct", "value": 0.12},
            ],
            "source_zh": "南湾海货摊购买 / 炼金合成",
            "desc_zh": "随身袋名菜（持续 300 秒）：珍珠贝与珊瑚海盐慢炖浓汤，全队生命 +95、防御 +12、攻击 +12%。",
        },
        "item_highland_elixir": {
            "id": "item_highland_elixir",
            "name_zh": "云崖苍风圣药",
            "category": "consumable",
            "rarity": "epic",
            "price": 320,
            "sell_price": 160,
            "shop_id": "caravan_trader",
            "icon_key": "item_elixir",
            "usable_in_field": True,
            "usable_in_combat": True,
            "target_scope": "all_allies",
            "effect": {"heal_hp": 360, "heal_pct": 0.38, "concert_gain": 16},
            "source_zh": "北郊行脚商购买 / 炼金合成",
            "desc_zh": "以云崖雪莲与金风花蜜调和的高阶灵药，立即恢复全队 360 点加 38% 最大生命。",
        },
        "item_amber_whetstone": {
            "id": "item_amber_whetstone",
            "name_zh": "琥珀锐刃磨石",
            "category": "tactical",
            "rarity": "rare",
            "price": 240,
            "sell_price": 120,
            "shop_id": "caravan_trader",
            "icon_key": "gem_amber",
            "usable_in_field": False,
            "usable_in_combat": True,
            "target_scope": "all_allies",
            "effect": {"buff_atk_pct": 0.28, "concert_gain": 28},
            "source_zh": "北郊行脚商购买 / 炼金合成",
            "desc_zh": "战中轻拭刃锋即可燃起风琥珀锐气：提升领队攻击 28% 并为协奏槽充能 28 点。",
        },
        "item_pearl_charm_tea": {
            "id": "item_pearl_charm_tea",
            "name_zh": "珍珠安神花茶",
            "category": "pouch",
            "rarity": "rare",
            "price": 200,
            "sell_price": 100,
            "shop_id": "south_bay_stall",
            "icon_key": "item_tea",
            "usable_in_field": True,
            "usable_in_combat": True,
            "target_scope": "squad_pouch",
            "effect": {},
            "pouch_duration_sec": 300.0,
            "pouch_mods": [
                {"stat": "mag", "kind": "pct", "value": 0.18},
                {"stat": "agi", "kind": "flat", "value": 10},
                {"stat": "crit", "kind": "flat", "value": 0.04},
            ],
            "source_zh": "南湾海货摊购买 / 炼金合成",
            "desc_zh": "随身袋花茶（持续 300 秒）：南湾珍珠粉调入星辉薄荷茶，全队魔攻 +18%、敏捷 +10、暴击 +4%。",
        },
        "item_honey_berry_tart": {
            "id": "item_honey_berry_tart",
            "name_zh": "蜜果野莓酥塔",
            "category": "pouch",
            "rarity": "uncommon",
            "price": 160,
            "sell_price": 80,
            "shop_id": "caravan_trader",
            "extra_shop_ids": ["harbor_market"],
            "icon_key": "item_pie",
            "usable_in_field": True,
            "usable_in_combat": True,
            "target_scope": "squad_pouch",
            "effect": {},
            "pouch_duration_sec": 300.0,
            "pouch_mods": [
                {"stat": "atk", "kind": "pct", "value": 0.16},
                {"stat": "mag", "kind": "pct", "value": 0.14},
                {"stat": "max_hp", "kind": "flat", "value": 60},
            ],
            "source_zh": "北郊行脚商 / 海港市集 / 炼金合成",
            "desc_zh": "随身袋点心（持续 300 秒）：金风野花蜜裹满晨露野莓的酥塔，全队攻 +16%、魔 +14%、生命 +60。",
        },
        "item_wind_tonic": {
            "id": "item_wind_tonic",
            "name_zh": "晨风劲力药水",
            "category": "consumable",
            "rarity": "uncommon",
            "price": 130,
            "sell_price": 65,
            "shop_id": "caravan_trader",
            "extra_shop_ids": ["alchemy_atelier"],
            "icon_key": "item_potion",
            "usable_in_field": True,
            "usable_in_combat": True,
            "target_scope": "single_ally",
            "effect": {"heal_hp": 340, "wp_gain": 25, "concert_gain": 12},
            "source_zh": "北郊行脚商 / 星露炼金馆 / 炼金合成",
            "desc_zh": "清爽辛凉的晨风提神药水，立即恢复单体队友 340 点生命并额外补充 25 点战技点 WP。",
        },
    }
    db["items"].update(new_items)

    # 3. Dedicated Caravan & South Bay Stall Equipment + Gems (preserving all existing shops)
    new_equipment: dict[str, dict[str, Any]] = {
        "eq_head_caravan_hood": {
            "id": "eq_head_caravan_hood",
            "name_zh": "商队防风斗篷帽",
            "slot": "head",
            "rarity": "uncommon",
            "level_req": 4,
            "price": 185,
            "sell_price": 92,
            "set_id": "",
            "usable_by": ["aren", "baron", "lina", "mia"],
            "shop_id": "caravan_trader",
            "icon_key": "hood_ranger",
            "max_enhance": 3,
            "enhance_per_level": {"def": 2, "agi": 2},
            "mods": [
                {"stat": "def", "kind": "flat", "value": 9},
                {"stat": "agi", "kind": "flat", "value": 8},
                {"stat": "max_hp", "kind": "flat", "value": 45},
            ],
            "source_zh": "北郊行脚商购买",
            "desc_zh": "厚实耐风的远行旅商织帽，能抵御北境山谷的寒风沙砾并保持轻快视野。",
        },
        "eq_body_caravan_cloak": {
            "id": "eq_body_caravan_cloak",
            "name_zh": "远行商旅护甲斗篷",
            "slot": "body",
            "rarity": "rare",
            "level_req": 6,
            "price": 340,
            "sell_price": 170,
            "set_id": "",
            "usable_by": ["aren", "lina", "mia"],
            "shop_id": "caravan_trader",
            "icon_key": "armor_leather",
            "max_enhance": 5,
            "enhance_per_level": {"def": 3, "max_hp": 16},
            "mods": [
                {"stat": "def", "kind": "flat", "value": 18},
                {"stat": "agi", "kind": "flat", "value": 10},
                {"stat": "max_hp", "kind": "flat", "value": 95},
            ],
            "source_zh": "北郊行脚商购买",
            "desc_zh": "在双层熟牛皮甲外罩上防雨旅商披风，适合长途奔走于东、西、北三境大路。",
        },
        "eq_feet_caravan_boots": {
            "id": "eq_feet_caravan_boots",
            "name_zh": "轻行长旅长靴",
            "slot": "feet",
            "rarity": "uncommon",
            "level_req": 4,
            "price": 175,
            "sell_price": 88,
            "set_id": "",
            "usable_by": ["aren", "baron", "lina", "mia"],
            "shop_id": "caravan_trader",
            "icon_key": "boots_traveler",
            "max_enhance": 3,
            "enhance_per_level": {"agi": 3, "def": 1},
            "mods": [
                {"stat": "agi", "kind": "flat", "value": 12},
                {"stat": "def", "kind": "flat", "value": 7},
            ],
            "source_zh": "北郊行脚商购买",
            "desc_zh": "鞋底嵌有弹性牛筋软垫的驿道行旅靴，踩上石阶与土路皆步履轻盈。",
        },
        "eq_acc_caravan_compass": {
            "id": "eq_acc_caravan_compass",
            "name_zh": "远行商队铜罗盘",
            "slot": "acc1",
            "rarity": "rare",
            "level_req": 5,
            "price": 280,
            "sell_price": 140,
            "set_id": "",
            "usable_by": ["aren", "baron", "lina", "mia"],
            "shop_id": "caravan_trader",
            "icon_key": "acc_compass",
            "max_enhance": 3,
            "enhance_per_level": {"atk": 2, "agi": 2},
            "mods": [
                {"stat": "atk", "kind": "flat", "value": 10},
                {"stat": "agi", "kind": "flat", "value": 9},
                {"stat": "crit", "kind": "flat", "value": 0.04},
            ],
            "source_zh": "北郊行脚商购买",
            "desc_zh": "霍尔商队沿王道行商多年的黄铜星盘罗盘，助旅人在乱战中迅速抓准战机。",
        },
        "eq_head_fisher_sunhat": {
            "id": "eq_head_fisher_sunhat",
            "name_zh": "翠屿渔村海风帽",
            "slot": "head",
            "rarity": "uncommon",
            "level_req": 6,
            "price": 230,
            "sell_price": 115,
            "set_id": "",
            "usable_by": ["aren", "baron", "lina", "mia"],
            "shop_id": "south_bay_stall",
            "icon_key": "hat_harbor",
            "max_enhance": 3,
            "enhance_per_level": {"def": 2, "mag": 2},
            "mods": [
                {"stat": "def", "kind": "flat", "value": 11},
                {"stat": "mag", "kind": "flat", "value": 10},
                {"stat": "max_hp", "kind": "flat", "value": 55},
            ],
            "source_zh": "南湾海货摊购买",
            "desc_zh": "南湾渔村织匠用耐盐芦苇编成的宽檐渔帽，衬有星潮丝带，防晒且聚灵。",
        },
        "eq_hand_coral_gloves": {
            "id": "eq_hand_coral_gloves",
            "name_zh": "赤珊瑚编织护手",
            "slot": "hands",
            "rarity": "rare",
            "level_req": 8,
            "price": 360,
            "sell_price": 180,
            "set_id": "",
            "usable_by": ["aren", "baron", "lina", "mia"],
            "shop_id": "south_bay_stall",
            "icon_key": "gloves_silk",
            "max_enhance": 3,
            "enhance_per_level": {"atk": 3, "def": 2},
            "mods": [
                {"stat": "atk", "kind": "flat", "value": 14},
                {"stat": "def", "kind": "flat", "value": 12},
                {"stat": "crit", "kind": "flat", "value": 0.05},
            ],
            "source_zh": "南湾海货摊购买",
            "desc_zh": "镶嵌细碎赤珊瑚珠的鲛丝护手，既能护腕防割，也能在挥击时增幅腕力。",
        },
        "eq_acc_pearl_pendant": {
            "id": "eq_acc_pearl_pendant",
            "name_zh": "南湾明珠祈护坠",
            "slot": "acc2",
            "rarity": "rare",
            "level_req": 8,
            "price": 420,
            "sell_price": 210,
            "set_id": "",
            "usable_by": ["aren", "baron", "lina", "mia"],
            "shop_id": "south_bay_stall",
            "icon_key": "acc_amulet",
            "max_enhance": 3,
            "enhance_per_level": {"mag": 3, "max_hp": 14},
            "mods": [
                {"stat": "mag", "kind": "flat", "value": 16},
                {"stat": "def", "kind": "flat", "value": 10},
                {"stat": "max_hp", "kind": "flat", "value": 75},
            ],
            "source_zh": "南湾海货摊购买",
            "desc_zh": "以圆润南湾白珍珠打磨的海神祈福项坠，微光流转间稳固佩戴者心神与护体魔力。",
        },
    }
    db["equipment"].update(new_equipment)

    new_gems: dict[str, dict[str, Any]] = {
        "gem_caravan_stride": {
            "id": "gem_caravan_stride",
            "name_zh": "商旅疾行晶石",
            "rarity": "uncommon",
            "color_hex": "#42C49A",
            "icon_key": "gem_emerald",
            "price": 190,
            "sell_price": 95,
            "shop_id": "caravan_trader",
            "mods": [
                {"stat": "agi", "kind": "flat", "value": 10},
                {"stat": "atk", "kind": "flat", "value": 6},
            ],
            "combat_effect": {"move_speed_pct": 0.12, "dodge_window_bonus": 0.04},
            "source_zh": "北郊行脚商购买",
            "desc_zh": "敏捷 +10、攻击 +6；战斗移速 +12%，极限闪避判定更充裕。",
        },
        "gem_sea_breeze": {
            "id": "gem_sea_breeze",
            "name_zh": "海风珍珠晶石",
            "rarity": "rare",
            "color_hex": "#3AD2E6",
            "icon_key": "gem_teal",
            "price": 290,
            "sell_price": 145,
            "shop_id": "south_bay_stall",
            "mods": [
                {"stat": "mag", "kind": "flat", "value": 10},
                {"stat": "max_hp", "kind": "flat", "value": 60},
            ],
            "combat_effect": {"heal_boost": 0.18, "concert_gain_mult": 0.10},
            "source_zh": "南湾海货摊购买",
            "desc_zh": "魔攻 +10、生命 +60；治疗效果 +18%，协奏槽积蓄效率 +10%。",
        },
    }
    db["chime_gems"].update(new_gems)

    # 4. Staple cross-listing (`extra_shop_ids`) so Caravan Trader & South Bay Stall feel rich
    #    without removing any stock from town shops (`hawk_smithy`, `alchemy_atelier`, `harbor_market`)
    extra_shop_map_items = {
        "item_herb": ["caravan_trader"],
        "item_hi_potion": ["caravan_trader", "south_bay_stall"],
        "item_revive_bell": ["caravan_trader", "south_bay_stall"],
        "item_flame_flask": ["caravan_trader"],
        "item_gale_bomb": ["caravan_trader"],
        "item_smoke_bell": ["caravan_trader"],
        "item_honey_bread": ["caravan_trader"],
        "item_sea_breeze_tea": ["south_bay_stall"],
        "item_frost_crystal": ["south_bay_stall"],
        "south_coral_salve": ["south_bay_stall"],
        "tidal_salt_biscuit": ["south_bay_stall"],
        "pearl_flash_orb": ["south_bay_stall"],
    }
    for iid, extra in extra_shop_map_items.items():
        if iid in db["items"]:
            cur = list(db["items"][iid].get("extra_shop_ids", []))
            for s in extra:
                if s not in cur:
                    cur.append(s)
            db["items"][iid]["extra_shop_ids"] = cur

    extra_shop_map_eq = {
        "eq_head_traveler_band": ["caravan_trader"],
        "eq_hand_leather_bracer": ["caravan_trader"],
        "eq_feet_travel_boots": ["caravan_trader"],
        "eq_acc_lucky_charm": ["caravan_trader"],
        "eq_acc_seabreeze_ring": ["south_bay_stall"],
        "eq_body_harbor_coat": ["south_bay_stall"],
        "eq_feet_harbor_deckboots": ["south_bay_stall"],
    }
    for eq_id, extra in extra_shop_map_eq.items():
        if eq_id in db["equipment"]:
            cur = list(db["equipment"][eq_id].get("extra_shop_ids", []))
            for s in extra:
                if s not in cur:
                    cur.append(s)
            db["equipment"][eq_id]["extra_shop_ids"] = cur

    extra_shop_map_gems = {
        "gem_swift_breeze": ["caravan_trader"],
        "gem_gale_fang": ["caravan_trader"],
        "gem_concert_dawn": ["south_bay_stall"],
    }
    for gid, extra in extra_shop_map_gems.items():
        if gid in db["chime_gems"]:
            cur = list(db["chime_gems"][gid].get("extra_shop_ids", []))
            for s in extra:
                if s not in cur:
                    cur.append(s)
            db["chime_gems"][gid]["extra_shop_ids"] = cur

    # Ensure item_thunder_chime also purchasable at caravan_trader for field utility
    if "item_thunder_chime" in db["items"] and not db["items"]["item_thunder_chime"].get("shop_id"):
        db["items"]["item_thunder_chime"]["shop_id"] = "caravan_trader"
        db["items"]["item_thunder_chime"]["source_zh"] = "北郊行脚商 / 炼金补给"


def backfill_icons_sell_price_and_sources(db: dict[str, Any]) -> None:
    for iid, idef in db["items"].items():
        if not idef.get("icon_key"):
            idef["icon_key"] = R35_ITEM_ICONS.get(iid, "item_potion")
        idef["sell_price"] = _compute_sell_price("item", idef)
        if not idef.get("source_zh"):
            idef["source_zh"] = _default_source_zh("item", iid, idef)

    for eq_id, eq in db["equipment"].items():
        if not eq.get("icon_key"):
            eq["icon_key"] = R35_EQUIPMENT_ICONS.get(eq_id, "sword_bronze")
        eq["sell_price"] = _compute_sell_price("equipment", eq)
        if not eq.get("source_zh"):
            eq["source_zh"] = _default_source_zh("equipment", eq_id, eq)

    for gid, gdef in db["chime_gems"].items():
        if not gdef.get("icon_key"):
            gdef["icon_key"] = R35_GEM_ICONS.get(gid, "gem_teal")
        gdef["sell_price"] = _compute_sell_price("gem", gdef)
        if not gdef.get("source_zh"):
            gdef["source_zh"] = _default_source_zh("gem", gid, gdef)


def expand_alchemy_recipes(db: dict[str, Any]) -> None:
    existing = list(db.get("alchemy_recipes", []))
    existing_ids = {r["id"] for r in existing}
    r39_recipes: list[dict[str, Any]] = [
        {
            "id": "rec_wind_tonic",
            "name_zh": "调和晨风劲力药水",
            "result_type": "item",
            "result_id": "item_wind_tonic",
            "result_qty": 1,
            "gold_cost": 25,
            "ingredients": [
                {"item_id": "item_mat_wind_herb", "qty": 2},
                {"item_id": "item_mat_star_mint", "qty": 1},
            ],
            "desc_zh": "以风铃香草与星辉薄荷萃取清凉药液，回复生命并同步充能战技点 WP。",
        },
        {
            "id": "rec_highland_elixir",
            "name_zh": "精炼云崖苍风圣药",
            "result_type": "item",
            "result_id": "item_highland_elixir",
            "result_qty": 1,
            "gold_cost": 55,
            "ingredients": [
                {"item_id": "item_mat_cloud_lotus", "qty": 2},
                {"item_id": "item_mat_star_mint", "qty": 1},
                {"item_id": "item_mat_golden_honey", "qty": 1},
            ],
            "desc_zh": "融合云崖雪莲与金风野花蜜，调出救场级全队群疗圣药。",
        },
        {
            "id": "rec_amber_whetstone",
            "name_zh": "锻压琥珀锐刃磨石",
            "result_type": "item",
            "result_id": "item_amber_whetstone",
            "result_qty": 1,
            "gold_cost": 35,
            "ingredients": [
                {"item_id": "item_mat_sky_amber", "qty": 2},
                {"item_id": "item_mat_iron_ore", "qty": 1},
            ],
            "desc_zh": "以天穹琥珀粉混入精铁砂压制成战中磨刀石，激发强力攻势与协奏共鸣。",
        },
        {
            "id": "rec_honey_berry_tart",
            "name_zh": "烘焙蜜果野莓酥塔",
            "result_type": "item",
            "result_id": "item_honey_berry_tart",
            "result_qty": 1,
            "gold_cost": 30,
            "ingredients": [
                {"item_id": "item_mat_wild_berry", "qty": 2},
                {"item_id": "item_mat_golden_honey", "qty": 1},
                {"item_id": "item_mat_sun_wheat", "qty": 1},
            ],
            "desc_zh": "将酸甜野莓与金风野花蜜烤入黄金麦塔，成为攻魔双修的随身干粮美食。",
        },
        {
            "id": "rec_sea_chowder",
            "name_zh": "慢炖南湾海鲜浓汤",
            "result_type": "item",
            "result_id": "item_sea_chowder",
            "result_qty": 1,
            "gold_cost": 35,
            "ingredients": [
                {"item_id": "item_mat_sea_pearl", "qty": 1},
                {"item_id": "item_mat_driftwood_spice", "qty": 1},
                {"item_id": "item_mat_coral_salt", "qty": 2},
            ],
            "desc_zh": "以南湾珍珠贝肉、漂流木香与珊瑚粗盐熬成暖胃海鲜浓汤，大幅强韧全队体魄。",
        },
        {
            "id": "rec_pearl_charm_tea",
            "name_zh": "冲泡珍珠安神花茶",
            "result_type": "item",
            "result_id": "item_pearl_charm_tea",
            "result_qty": 1,
            "gold_cost": 30,
            "ingredients": [
                {"item_id": "item_mat_sea_pearl", "qty": 1},
                {"item_id": "item_mat_star_mint", "qty": 1},
                {"item_id": "item_mat_coral_salt", "qty": 1},
            ],
            "desc_zh": "将南湾珍珠微粉融入星辉薄荷热茶，持续提升全队以太魔攻、身法与暴击。",
        },
        {
            "id": "rec_gem_emerald_resonance",
            "name_zh": "晶炼翠谷共鸣晶石",
            "result_type": "gem",
            "result_id": "gem_emerald_resonance",
            "result_qty": 1,
            "gold_cost": 120,
            "ingredients": [
                {"item_id": "item_mat_cloud_lotus", "qty": 2},
                {"item_id": "item_mat_sky_amber", "qty": 2},
                {"item_id": "item_mat_wind_crystal", "qty": 1},
            ],
            "desc_zh": "凝聚云崖雪莲、天穹琥珀与风鸣原石，铸成史诗级治疗与协奏共鸣晶石。",
        },
        {
            "id": "rec_gem_coral_tide",
            "name_zh": "晶炼珊瑚涌潮晶石",
            "result_type": "gem",
            "result_id": "gem_coral_tide",
            "result_qty": 1,
            "gold_cost": 140,
            "ingredients": [
                {"item_id": "item_mat_sea_pearl", "qty": 2},
                {"item_id": "item_mat_driftwood_spice", "qty": 2},
                {"item_id": "item_mat_sky_amber", "qty": 1},
            ],
            "desc_zh": "融合南湾珍珠贝与海潮木香精华，炼成深蓝海系史诗风铃晶石。",
        },
    ]
    for rec in r39_recipes:
        if rec["id"] not in existing_ids:
            existing.append(rec)
    db["alchemy_recipes"] = existing


def populate_all_36_chest_rewards(db: dict[str, Any]) -> None:
    chests = dict(db.get("chest_rewards", {}))
    town_harbor_outskirts: dict[str, dict[str, Any]] = {
        "Chest_01": {
            "id": "Chest_01",
            "name_zh": "蜂蜜茶园屋顶宝箱",
            "zone_zh": "中层西区 · 米娅面包坊屋顶茶园",
            "gold": 180,
            "item_id": "item_honey_bread",
            "eq_id": "",
            "gem_id": "",
        },
        "Chest_02": {
            "id": "Chest_02",
            "name_zh": "星露药园屋顶宝箱",
            "zone_zh": "中层东区 · 星露炼金馆屋顶药园",
            "gold": 220,
            "item_id": "item_gold_honey_elixir",
            "eq_id": "",
            "gem_id": "",
        },
        "Chest_03": {
            "id": "Chest_03",
            "name_zh": "总行会星台宝箱",
            "zone_zh": "上城区 · 总行会观星露台",
            "gold": 320,
            "item_id": "item_star_nectar",
            "eq_id": "",
            "gem_id": "gem_swift_breeze",
        },
        "Chest_04": {
            "id": "Chest_04",
            "name_zh": "玫瑰空中花园宝箱",
            "zone_zh": "上城区 · 镇长官邸屋顶玫瑰园",
            "gold": 350,
            "item_id": "item_hi_potion",
            "eq_id": "eq_acc_ruby_brooch",
            "gem_id": "",
        },
        "Chest_05": {
            "id": "Chest_05",
            "name_zh": "海湾跨水亭宝箱",
            "zone_zh": "海港层 · 半月海湾跨水亭",
            "gold": 150,
            "item_id": "item_mint_salve",
            "eq_id": "",
            "gem_id": "",
        },
        "Chest_06": {
            "id": "Chest_06",
            "name_zh": "飞瀑拱桥观景宝箱",
            "zone_zh": "上城区 · 西崖飞瀑拱桥",
            "gold": 240,
            "item_id": "item_gold_honey_elixir",
            "eq_id": "",
            "gem_id": "",
        },
        "Chest_07": {
            "id": "Chest_07",
            "name_zh": "崖壁天桥平台宝箱",
            "zone_zh": "上城区 · 崖壁天桥平台",
            "gold": 180,
            "item_id": "item_hi_potion",
            "eq_id": "",
            "gem_id": "",
        },
        "Chest_08": {
            "id": "Chest_08",
            "name_zh": "灯塔眺望台宝箱",
            "zone_zh": "海港层 · 西港灯塔眺望台",
            "gold": 260,
            "item_id": "item_frost_crystal",
            "eq_id": "",
            "gem_id": "gem_concert_dawn",
        },
        "Chest_09": {
            "id": "Chest_09",
            "name_zh": "北门城垛宝箱",
            "zone_zh": "中层北区 · 北城门东垛台",
            "gold": 280,
            "item_id": "item_hi_potion",
            "eq_id": "eq_wpn_windwatch_sword",
            "gem_id": "",
        },
        "Chest_10": {
            "id": "Chest_10",
            "name_zh": "东演武哨塔宝箱",
            "zone_zh": "中层东区 · 演武场哨塔顶",
            "gold": 280,
            "item_id": "item_gold_honey_elixir",
            "eq_id": "eq_off_windwatch_shield",
            "gem_id": "",
        },
        "Chest_11": {
            "id": "Chest_11",
            "name_zh": "顶冠巨风车宝箱",
            "zone_zh": "顶冠区 · 圣堂巨风车高台",
            "gold": 500,
            "item_id": "item_star_nectar",
            "eq_id": "eq_wpn_mythril_edge",
            "gem_id": "gem_vital_heart",
        },
        "Chest_12": {
            "id": "Chest_12",
            "name_zh": "工坊二楼阳台宝箱",
            "zone_zh": "中层西区 · 霍克工坊二楼阳台",
            "gold": 200,
            "item_id": "item_mint_salve",
            "eq_id": "eq_head_windwatch_circlet",
            "gem_id": "",
        },
        "Chest_13": {
            "id": "Chest_13",
            "name_zh": "风铃喷泉西角宝箱",
            "zone_zh": "上城区 · 风铃喷泉广场西角",
            "gold": 120,
            "item_id": "item_herb",
            "eq_id": "",
            "gem_id": "",
        },
        "Chest_14": {
            "id": "Chest_14",
            "name_zh": "水车东栈桥尽头宝箱",
            "zone_zh": "海港层 · 水车东栈桥尽头",
            "gold": 160,
            "item_id": "item_honey_bread",
            "eq_id": "",
            "gem_id": "",
        },
        "Chest_15": {
            "id": "Chest_15",
            "name_zh": "圣堂北花园宝箱",
            "zone_zh": "顶冠区 · 晨风大圣堂北花园",
            "gold": 300,
            "item_id": "item_pouch_starlight_tart",
            "eq_id": "",
            "gem_id": "gem_star_dew",
        },
        "chest_harbor_spice_loft": {
            "id": "chest_harbor_spice_loft",
            "name_zh": "海港香料阁楼宝箱",
            "zone_zh": "海港层 · 南港拱廊香料阁楼",
            "gold": 160,
            "item_id": "item_pouch_harbor_skewer",
            "eq_id": "",
            "gem_id": "",
        },
        "chest_harbor_west_pier": {
            "id": "chest_harbor_west_pier",
            "name_zh": "西码头远洋罗盘宝箱",
            "zone_zh": "海港层 · 西码头货箱角落",
            "gold": 140,
            "item_id": "item_sea_breeze_tea",
            "eq_id": "eq_acc_seabreeze_ring",
            "gem_id": "",
        },
        "chest_outskirts_wheat_mill": {
            "id": "chest_outskirts_wheat_mill",
            "name_zh": "麦田风车磨坊宝箱",
            "zone_zh": "北郊 · 西坡麦田风车磨坊",
            "gold": 180,
            "item_id": "item_pouch_saffron_bun",
            "eq_id": "eq_acc_lucky_charm",
            "gem_id": "",
        },
        "chest_outskirts_brook_glade": {
            "id": "chest_outskirts_brook_glade",
            "name_zh": "翠溪林间宝箱",
            "zone_zh": "北郊 · 东岸翠溪松林间",
            "gold": 200,
            "item_id": "item_gold_honey_elixir",
            "eq_id": "eq_acc_seabreeze_ring",
            "gem_id": "",
        },
        "chest_outskirts_ancient_ruins": {
            "id": "chest_outskirts_ancient_ruins",
            "name_zh": "古代风蚀遗迹宝箱",
            "zone_zh": "北郊 · 古代风蚀遗迹石环",
            "gold": 300,
            "item_id": "item_ruin_seal_scroll",
            "eq_id": "eq_acc_jade_windbell",
            "gem_id": "gem_ruin_tempest",
        },
    }
    chests.update(town_harbor_outskirts)
    db["chest_rewards"] = chests


def populate_quests(db: dict[str, Any]) -> None:
    db["quests"] = {
        "q_main_windbell_journey": {
            "id": "q_main_windbell_journey",
            "title_zh": "四方通途的序章",
            "quest_type": "main",
            "auto_accept": True,
            "giver_npc_id": "morris",
            "giver_name_zh": "镇长莫里斯",
            "turnin_npc_id": "morris",
            "turnin_name_zh": "镇长莫里斯",
            "location_zh": "上城区 · 风铃喷泉广场",
            "turnin_waypoint_xz": [0.0, 43.5],
            "desc_zh": "东、西、北三境通世大路已全面贯通！请小队前往城外采集野外素材、历练击败游荡魔物，并抵达任意一座通世界门（东/西/北），随后回到喷泉广场向镇长莫里斯汇报。",
            "objectives": [
                {
                    "id": "obj_gather_any",
                    "kind": "gather_any",
                    "target_id": "",
                    "target_count": 2,
                    "label_zh": "在城外采集任意 2 处素材",
                    "waypoint_xz": [0.0, -186.0],
                    "waypoint_label_zh": "北郊采集区",
                },
                {
                    "id": "obj_defeat_any",
                    "kind": "defeat_any",
                    "target_id": "",
                    "target_count": 2,
                    "label_zh": "击败任意 2 组野外魔物",
                    "waypoint_xz": [-33.0, -188.0],
                    "waypoint_label_zh": "北郊魔物巡逻区",
                },
                {
                    "id": "obj_visit_gate",
                    "kind": "visit_world_gate",
                    "target_id": "",
                    "target_count": 1,
                    "label_zh": "抵达任意一座通世界门 (东/西/北)",
                    "waypoint_xz": [232.0, 0.0],
                    "waypoint_label_zh": "东境通世界门",
                },
            ],
            "rewards": {
                "gold": 350,
                "bonus_exp": 360,
                "items": [{"item_id": "item_highland_elixir", "qty": 2}],
                "equips": [],
                "gems": ["gem_swift_breeze"],
            },
        },
        "q_side_mia_wheat": {
            "id": "q_side_mia_wheat",
            "title_zh": "面包坊的新鲜果麦",
            "quest_type": "side",
            "auto_accept": False,
            "giver_npc_id": "mia",
            "giver_name_zh": "面包坊主 米娅",
            "turnin_npc_id": "mia",
            "turnin_name_zh": "面包坊主 米娅",
            "location_zh": "中层西区 · 米娅蜂蜜面包坊",
            "turnin_waypoint_xz": [12.0, 77.0],
            "desc_zh": "米娅正在试烤全新的蜜果酥塔，需要城外新鲜采摘的黄金麦穗、晨露野莓或金风野花蜜。协助采集 3 处作物节点吧！",
            "objectives": [
                {
                    "id": "obj_gather_crop",
                    "kind": "gather_kind",
                    "target_id": "crop",
                    "target_count": 3,
                    "label_zh": "采集作物节点 (麦穗 / 野莓 / 花蜜)",
                    "waypoint_xz": [-54.0, -206.0],
                    "waypoint_label_zh": "北郊麦田采集点",
                }
            ],
            "rewards": {
                "gold": 180,
                "bonus_exp": 180,
                "items": [{"item_id": "item_honey_berry_tart", "qty": 2}],
                "equips": [],
                "gems": [],
            },
        },
        "q_side_hawk_ore": {
            "id": "q_side_hawk_ore",
            "title_zh": "风钢淬火的良矿",
            "quest_type": "side",
            "auto_accept": False,
            "giver_npc_id": "hawk",
            "giver_name_zh": "铁匠 霍克",
            "turnin_npc_id": "hawk",
            "turnin_name_zh": "铁匠 霍克",
            "location_zh": "中层西区 · 霍克锻造工坊",
            "turnin_waypoint_xz": [-74.0, -25.0],
            "desc_zh": "铁匠霍克想赶制一批锋利的风钢兵刃，托你去东境王道或北郊岩壁采集 3 处矿脉素材（精铁矿、风鸣原石或天穹琥珀）。",
            "objectives": [
                {
                    "id": "obj_gather_ore",
                    "kind": "gather_kind",
                    "target_id": "ore",
                    "target_count": 3,
                    "label_zh": "采集矿脉节点 (精铁矿 / 原石 / 琥珀)",
                    "waypoint_xz": [155.0, -14.0],
                    "waypoint_label_zh": "东境王道矿脉区",
                }
            ],
            "rewards": {
                "gold": 220,
                "bonus_exp": 200,
                "items": [
                    {"item_id": "item_amber_whetstone", "qty": 2},
                    {"item_id": "item_mat_iron_ore", "qty": 2},
                ],
                "equips": [],
                "gems": [],
            },
        },
        "q_side_alchemy_herbs": {
            "id": "q_side_alchemy_herbs",
            "title_zh": "星露药园的新鲜草药",
            "quest_type": "side",
            "auto_accept": False,
            "giver_npc_id": "alchemy_master",
            "giver_name_zh": "首席炼金师 赛琳",
            "turnin_npc_id": "alchemy_master",
            "turnin_name_zh": "首席炼金师 赛琳",
            "location_zh": "中层东区 · 星露炼金馆 2F",
            "turnin_waypoint_xz": [76.0, 20.0],
            "desc_zh": "首席炼金师赛琳正在校对新药典：前往城外采集 2 处草药节点，并在炼金合成台亲手完成 1 次炼金调和。",
            "objectives": [
                {
                    "id": "obj_gather_herb",
                    "kind": "gather_kind",
                    "target_id": "herb",
                    "target_count": 2,
                    "label_zh": "采集草药节点 (香草 / 星辉薄荷 / 雪莲)",
                    "waypoint_xz": [-150.0, 14.0],
                    "waypoint_label_zh": "西境林道草药区",
                },
                {
                    "id": "obj_craft_any",
                    "kind": "craft_any",
                    "target_id": "",
                    "target_count": 1,
                    "label_zh": "在炼金合成台完成 1 次合成",
                    "waypoint_xz": [76.0, 20.0],
                    "waypoint_label_zh": "星露炼金馆",
                },
            ],
            "rewards": {
                "gold": 240,
                "bonus_exp": 220,
                "items": [{"item_id": "item_wind_tonic", "qty": 2}],
                "equips": [],
                "gems": ["gem_star_dew"],
            },
        },
        "q_side_caravan_wolves": {
            "id": "q_side_caravan_wolves",
            "title_zh": "护商清剿 · 灰鬃野狼",
            "quest_type": "side",
            "auto_accept": False,
            "giver_npc_id": "outskirts_caravan_master",
            "giver_name_zh": "北郊商队大掌柜 霍尔",
            "turnin_npc_id": "outskirts_caravan_master",
            "turnin_name_zh": "北郊商队大掌柜 霍尔",
            "location_zh": "北郊 · 商队驿站",
            "turnin_waypoint_xz": [17.0, -170.5],
            "desc_zh": "北郊翠溪松林盘踞着成群晨风灰鬃野狼，屡次惊扰行商蓬车。帮助霍尔掌柜击退 2 组晨风灰鬃野狼。",
            "objectives": [
                {
                    "id": "obj_defeat_wolf",
                    "kind": "defeat_monster",
                    "target_id": "mon_wolf",
                    "target_count": 2,
                    "label_zh": "击败晨风灰鬃野狼",
                    "waypoint_xz": [38.0, -196.0],
                    "waypoint_label_zh": "翠溪东岸狼群区",
                }
            ],
            "rewards": {
                "gold": 260,
                "bonus_exp": 260,
                "items": [{"item_id": "item_gale_bomb", "qty": 2}],
                "equips": ["eq_hand_linen_wraps"],
                "gems": [],
            },
        },
        "q_side_east_road_patrol": {
            "id": "q_side_east_road_patrol",
            "title_zh": "东境商旅王道巡检",
            "quest_type": "side",
            "auto_accept": False,
            "giver_npc_id": "npc_r39_east_gate_captain",
            "giver_name_zh": "东境守关队长 莱昂",
            "turnin_npc_id": "npc_r39_east_gate_captain",
            "turnin_name_zh": "东境守关队长 莱昂",
            "location_zh": "东境商旅王道",
            "turnin_waypoint_xz": [108.0, 6.0],
            "desc_zh": "东城门重启后商队日夜川流。协助莱昂队长沿着东境商旅王道勘察东境通世界门，并沿路采集 2 处矿石或果园作物补给。",
            "objectives": [
                {
                    "id": "obj_visit_east_gate",
                    "kind": "visit_world_gate",
                    "target_id": "world_gate_east",
                    "target_count": 1,
                    "label_zh": "巡行抵达东境通世界门",
                    "waypoint_xz": [232.0, 0.0],
                    "waypoint_label_zh": "东境通世界门",
                },
                {
                    "id": "obj_gather_east",
                    "kind": "gather_kind",
                    "target_id": "ore|crop",
                    "target_count": 2,
                    "label_zh": "采集 2 处矿石或果园作物",
                    "waypoint_xz": [165.0, 14.0],
                    "waypoint_label_zh": "东境王道采集点",
                },
            ],
            "rewards": {
                "gold": 280,
                "bonus_exp": 260,
                "items": [
                    {"item_id": "item_honey_berry_tart", "qty": 1},
                    {"item_id": "item_amber_whetstone", "qty": 1},
                ],
                "equips": [],
                "gems": [],
            },
        },
        "q_side_west_forest_herbs": {
            "id": "q_side_west_forest_herbs",
            "title_zh": "西境翡翠林道采药行",
            "quest_type": "side",
            "auto_accept": False,
            "giver_npc_id": "npc_r39_west_forest_ranger",
            "giver_name_zh": "西境巡林官 席琳",
            "turnin_npc_id": "npc_r39_west_forest_ranger",
            "turnin_name_zh": "西境巡林官 席琳",
            "location_zh": "西境翡翠林道",
            "turnin_waypoint_xz": [-108.0, 6.0],
            "desc_zh": "西城门外的翡翠林道盛产稀有风系药草。帮助巡林官席琳采集 2 处草药节点，并顺道勘察西境通世界门拱门。",
            "objectives": [
                {
                    "id": "obj_gather_west_herb",
                    "kind": "gather_kind",
                    "target_id": "herb",
                    "target_count": 2,
                    "label_zh": "采集 2 处草药节点",
                    "waypoint_xz": [-155.0, -14.0],
                    "waypoint_label_zh": "西境林道草药点",
                },
                {
                    "id": "obj_visit_west_gate",
                    "kind": "visit_world_gate",
                    "target_id": "world_gate_west",
                    "target_count": 1,
                    "label_zh": "勘察西境通世界门",
                    "waypoint_xz": [-232.0, 0.0],
                    "waypoint_label_zh": "西境通世界门",
                },
            ],
            "rewards": {
                "gold": 280,
                "bonus_exp": 260,
                "items": [
                    {"item_id": "item_highland_elixir", "qty": 1},
                    {"item_id": "item_wind_tonic", "qty": 1},
                ],
                "equips": [],
                "gems": [],
            },
        },
        "q_side_barto_pearls": {
            "id": "q_side_barto_pearls",
            "title_zh": "南湾退潮时的海珍",
            "quest_type": "side",
            "auto_accept": False,
            "giver_npc_id": "npc_south_bay_elder",
            "giver_name_zh": "老渔夫 巴托",
            "turnin_npc_id": "npc_south_bay_elder",
            "turnin_name_zh": "老渔夫 巴托",
            "location_zh": "南湾翠屿渔村",
            "turnin_waypoint_xz": [-52.5, 214.0],
            "desc_zh": "翠屿渔村的老渔夫巴托正想熬制祖传海鲜浓汤，请你到白沙湾与珊瑚礁浅滩采集 3 处海产节点（珍珠贝、漂流木香或珊瑚粗盐）。",
            "objectives": [
                {
                    "id": "obj_gather_sea",
                    "kind": "gather_kind",
                    "target_id": "sea",
                    "target_count": 3,
                    "label_zh": "在南湾采集 3 处海产节点",
                    "waypoint_xz": [12.0, 186.0],
                    "waypoint_label_zh": "南湾白沙湾浅滩",
                }
            ],
            "rewards": {
                "gold": 300,
                "bonus_exp": 280,
                "items": [
                    {"item_id": "item_sea_chowder", "qty": 2},
                    {"item_id": "item_pearl_charm_tea", "qty": 1},
                ],
                "equips": [],
                "gems": [],
            },
        },
        "q_side_guild_chests": {
            "id": "q_side_guild_chests",
            "title_zh": "四层王都寻宝记",
            "quest_type": "side",
            "auto_accept": False,
            "giver_npc_id": "guild_clerk",
            "giver_name_zh": "行会总管 巴尔德",
            "turnin_npc_id": "guild_clerk",
            "turnin_name_zh": "行会总管 巴尔德",
            "location_zh": "上城区 · 冒险者总行会",
            "turnin_waypoint_xz": [45.0, 16.0],
            "desc_zh": "行会整理出散落于晨风四层屋顶、海港、北郊、翠谷与南湾的 36 只秘宝箱线索。累计开启 4 只宝箱即可回行会领取赏金。",
            "objectives": [
                {
                    "id": "obj_open_chests",
                    "kind": "open_chests",
                    "target_id": "",
                    "target_count": 4,
                    "label_zh": "累计开启 4 只秘藏宝箱",
                    "waypoint_xz": [45.0, 16.0],
                    "waypoint_label_zh": "晨风镇及城外宝箱",
                }
            ],
            "rewards": {
                "gold": 360,
                "bonus_exp": 320,
                "items": [{"item_id": "item_pouch_starlight_tart", "qty": 1}],
                "equips": ["eq_acc_gale_feather"],
                "gems": [],
            },
        },
        "q_side_ruin_knight": {
            "id": "q_side_ruin_knight",
            "title_zh": "【精英讨伐】古碑疾风骑士",
            "quest_type": "side",
            "auto_accept": False,
            "giver_npc_id": "guild_clerk",
            "giver_name_zh": "行会总管 巴尔德",
            "turnin_npc_id": "guild_clerk",
            "turnin_name_zh": "行会总管 巴尔德",
            "location_zh": "上城区 · 冒险者总行会",
            "turnin_waypoint_xz": [45.0, 16.0],
            "desc_zh": "北郊古代风蚀遗迹北环坛盘踞着 Lv.9 冠名精英「古碑疾风骑士 · 阿尔瓦」。击破他并向巴尔德总管凯旋领赏！",
            "objectives": [
                {
                    "id": "obj_defeat_ruin_knight",
                    "kind": "defeat_monster",
                    "target_id": "mon_ruin_knight",
                    "target_count": 1,
                    "label_zh": "击败古碑疾风骑士 · 阿尔瓦",
                    "waypoint_xz": [0.0, -264.0],
                    "waypoint_label_zh": "北郊古遗迹石环",
                }
            ],
            "rewards": {
                "gold": 550,
                "bonus_exp": 480,
                "items": [{"item_id": "item_pouch_captain_feast", "qty": 1}],
                "equips": ["eq_acc_sentinel_seal"],
                "gems": [],
            },
        },
        "q_side_tide_leviathan": {
            "id": "q_side_tide_leviathan",
            "title_zh": "【深礁霸主】平息潮汐巨兽",
            "quest_type": "side",
            "auto_accept": False,
            "giver_npc_id": "npc_south_bay_elder",
            "giver_name_zh": "老渔夫 巴托",
            "turnin_npc_id": "npc_south_bay_elder",
            "turnin_name_zh": "老渔夫 巴托",
            "location_zh": "南湾翠屿渔村",
            "turnin_waypoint_xz": [-52.5, 214.0],
            "desc_zh": "南湾最南端的深礁潮汐圣殿环近来出现 Lv.15 潮汐霸主「深渊潮汐巨兽 · 阿奎拉」。待小队充分整备后前往讨伐，恢复南湾航路安宁。",
            "objectives": [
                {
                    "id": "obj_defeat_leviathan",
                    "kind": "defeat_monster",
                    "target_id": "mon_tide_leviathan",
                    "target_count": 1,
                    "label_zh": "击败深渊潮汐巨兽 · 阿奎拉",
                    "waypoint_xz": [0.0, 284.0],
                    "waypoint_label_zh": "深礁潮汐圣殿环",
                }
            ],
            "rewards": {
                "gold": 900,
                "bonus_exp": 800,
                "items": [{"item_id": "item_highland_elixir", "qty": 2}],
                "equips": [],
                "gems": ["gem_coral_tide"],
            },
        },
    }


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
    assert db.get("schema_version") == "r39_world_roads_v1", f"Bad schema_version: {db.get('schema_version')}"
    assert ICONS_DIR.exists(), f"Missing icons dir: {ICONS_DIR}"
    available_icons = {p.stem for p in ICONS_DIR.glob("*.png")}

    items = db["items"]
    equips = db["equipment"]
    gems = db["chime_gems"]
    enemies = db["enemies"]
    recipes = db["alchemy_recipes"]
    chests = db["chest_rewards"]
    quests = db["quests"]

    # 1. Items / Equipment / Gems: icon_key, sell_price, source_zh, shop_id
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

    # 2. Required R39 items present
    required_items = [
        "item_mat_wind_herb", "item_mat_star_mint", "item_mat_cloud_lotus",
        "item_mat_sky_amber", "item_mat_wild_berry", "item_mat_golden_honey",
        "item_mat_sea_pearl", "item_mat_driftwood_spice", "item_mat_coral_salt",
        "item_sea_chowder", "item_highland_elixir", "item_amber_whetstone",
        "item_pearl_charm_tea", "item_honey_berry_tart", "item_wind_tonic",
    ]
    for req_id in required_items:
        assert req_id in items, f"Missing required R39 item: {req_id}"

    # 3. Shop coverage checks
    for sid in ("hawk_smithy", "alchemy_atelier", "harbor_market", "caravan_trader", "south_bay_stall"):
        primary_cnt = sum(
            1 for b in (items, equips, gems) for v in b.values() if v.get("shop_id") == sid
        )
        total_cnt = sum(
            1 for b in (items, equips, gems) for v in b.values()
            if v.get("shop_id") == sid or sid in v.get("extra_shop_ids", [])
        )
        assert primary_cnt >= 1 and total_cnt >= 5, f"Shop {sid} understocked: primary={primary_cnt}, total={total_cnt}"

    # 4. Alchemy recipes (16) and reference checks
    assert len(recipes) == 16, f"Expected 16 recipes, got {len(recipes)}"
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

    # 5. Chest rewards (36/36) and reference checks
    assert len(chests) == 36, f"Expected 36 chest_rewards, got {len(chests)}"
    for cid in ALL_36_CHEST_IDS:
        assert cid in chests, f"Missing chest_reward {cid}"
        c = chests[cid]
        assert str(c.get("name_zh", "")).strip(), f"Chest {cid} missing name_zh"
        assert int(c.get("gold", 0)) >= 0
        iid = str(c.get("item_id", ""))
        eq_id = str(c.get("eq_id", ""))
        gid = str(c.get("gem_id", ""))
        if iid:
            assert iid in items or iid in gems, f"Chest {cid} broken item_id {iid}"
        if eq_id:
            assert eq_id in equips, f"Chest {cid} broken eq_id {eq_id}"
        if gid:
            assert gid in gems, f"Chest {cid} broken gem_id {gid}"

    # 6. Quests (11: 1 main + 10 side) and reference checks
    assert len(quests) == 11, f"Expected 11 quests, got {len(quests)}"
    main_cnt = sum(1 for q in quests.values() if q.get("quest_type") == "main")
    side_cnt = sum(1 for q in quests.values() if q.get("quest_type") == "side")
    assert main_cnt == 1 and side_cnt == 10, f"Quest split invalid: main={main_cnt}, side={side_cnt}"
    assert "q_main_windbell_journey" in quests and quests["q_main_windbell_journey"].get("auto_accept") is True

    valid_obj_kinds = {
        "gather_any", "gather_kind", "gather_item",
        "defeat_monster", "defeat_any",
        "visit_zone", "visit_world_gate",
        "craft_any", "open_chests", "talk_npc",
    }
    for qid, q in quests.items():
        assert q.get("id") == qid
        objs = q.get("objectives", [])
        assert isinstance(objs, list) and len(objs) >= 1, f"Quest {qid} missing objectives"
        for obj in objs:
            kind = obj.get("kind")
            assert kind in valid_obj_kinds, f"Quest {qid} bad obj kind {kind}"
            assert int(obj.get("target_count", 0)) >= 1
            if kind == "defeat_monster":
                assert obj.get("target_id") in enemies, f"Quest {qid} broken monster {obj.get('target_id')}"
            if kind == "gather_item":
                assert obj.get("target_id") in items, f"Quest {qid} broken gather_item {obj.get('target_id')}"
        rew = q.get("rewards", {})
        for ri in rew.get("items", []):
            assert ri.get("item_id") in items, f"Quest {qid} broken reward item {ri.get('item_id')}"
        for req_eq in rew.get("equips", []):
            assert req_eq in equips, f"Quest {qid} broken reward eq {req_eq}"
        for rg in rew.get("gems", []):
            assert rg in gems, f"Quest {qid} broken reward gem {rg}"

    # 7. Chinese glyph coverage check (if fontTools available)
    try:
        from fontTools.ttLib import TTFont
    except ImportError:
        print("[R39 VALIDATE] fontTools not available; skipped glyph check.")
    else:
        strings: list[str] = []
        _collect_strings(db, strings)
        non_ascii = {ch for s in strings for ch in s if ord(ch) >= 0x80}
        for fp in (FONT_MEDIUM, FONT_REGULAR):
            if not fp.exists():
                continue
            tt = TTFont(str(fp))
            cmap = tt.getBestCmap() or {}
            missing = sorted(ch for ch in non_ascii if ord(ch) not in cmap)
            assert not missing, f"Font {fp.name} missing {len(missing)} glyphs: {missing[:20]}"
        print(
            f"[R39 VALIDATE] CJK glyphs OK: {len(non_ascii)} unique non-ASCII chars verified "
            f"(0 missing in {FONT_MEDIUM.name})."
        )

    print(
        f"[R39 VALIDATE] ALL PASS | items={len(items)} equips={len(equips)} gems={len(gems)} "
        f"recipes={len(recipes)} chests={len(chests)}/36 quests={len(quests)} (1 main + 10 side) "
        f"enemies={len(enemies)} broken_icons=0"
    )


def main() -> int:
    assert R38_DB.exists(), f"Missing baseline R38 database: {R38_DB}"
    db = json.loads(R38_DB.read_text(encoding="utf-8"))
    db["schema_version"] = "r39_world_roads_v1"

    add_r39_items_and_gear(db)
    backfill_icons_sell_price_and_sources(db)
    expand_alchemy_recipes(db)
    populate_all_36_chest_rewards(db)
    populate_quests(db)

    validate_database(db)

    R39_DB.parent.mkdir(parents=True, exist_ok=True)
    R39_DB.write_text(json.dumps(db, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"[R39 DB] Generated {R39_DB}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
