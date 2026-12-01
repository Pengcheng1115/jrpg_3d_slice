#!/usr/bin/env python3
"""Generate godot_project/data/round38/r38_rpg_database.json from r37_rpg_database.json.

Adds Round 38 Phase 3 South Bay Archipelago content:
  - 4 sea-themed monsters (`mon_coral_crab`, `mon_tide_jelly`, `mon_reef_siren`, Lv.15 Unique Boss `mon_tide_leviathan`)
  - 4 epic South Bay coastal equipment items (using verified R35UITheme icon keys)
  - 2 epic sea Windbell crystals (`gem_coral_tide`, `gem_leviathan_heart`)
  - 8 South Bay chest items & `chest_rewards` entries (`r38_south_chest_01..08`, bringing total chests 28 -> 36)
"""

from __future__ import annotations

import json
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
R37_DB = REPO_ROOT / "godot_project" / "data" / "round37" / "r37_rpg_database.json"
R38_DB = REPO_ROOT / "godot_project" / "data" / "round38" / "r38_rpg_database.json"


def main() -> None:
    db = json.loads(R37_DB.read_text(encoding="utf-8"))
    db["schema_version"] = "r38_south_bay_v1"

    # 1. 4 Epic South Bay Coastal Equipment Items
    db["equipment"].update(
        {
            "eq_wpn_tidebreaker_trident": {
                "id": "eq_wpn_tidebreaker_trident",
                "name_zh": "破浪珊瑚长剑",
                "slot": "weapon",
                "rarity": "epic",
                "level_req": 12,
                "price": 1080,
                "set_id": "",
                "usable_by": ["aren", "baron"],
                "shop_id": "",
                "icon_key": "sword_mythril",
                "max_enhance": 5,
                "enhance_per_level": {"atk": 8},
                "mods": [
                    {"stat": "atk", "kind": "flat", "value": 54},
                    {"stat": "agi", "kind": "flat", "value": 10},
                    {"stat": "crit", "kind": "flat", "value": 0.10},
                ],
                "desc_zh": "以深礁赤珊瑚与海神秘银锻成的破浪名剑，挥斩间隐隐带起潮汐风压。",
            },
            "eq_off_coral_aegis_shield": {
                "id": "eq_off_coral_aegis_shield",
                "name_zh": "深礁珊瑚壁垒盾",
                "slot": "offhand",
                "rarity": "epic",
                "level_req": 12,
                "price": 960,
                "set_id": "",
                "usable_by": ["baron", "aren"],
                "shop_id": "",
                "icon_key": "shield_windbell",
                "max_enhance": 5,
                "enhance_per_level": {"def": 6, "max_hp": 26},
                "mods": [
                    {"stat": "def", "kind": "flat", "value": 35},
                    {"stat": "max_hp", "kind": "flat", "value": 175},
                ],
                "desc_zh": "经千年海潮冲刷凝结的赤珊瑚大盾，足以正面架住深渊潮汐巨兽的重锚劈斩。",
            },
            "eq_body_lighthouse_mantle": {
                "id": "eq_body_lighthouse_mantle",
                "name_zh": "海神灯塔星潮袍",
                "slot": "body",
                "rarity": "epic",
                "level_req": 12,
                "price": 990,
                "set_id": "",
                "usable_by": ["lina", "mia"],
                "shop_id": "",
                "icon_key": "robe_archon",
                "max_enhance": 5,
                "enhance_per_level": {"mag": 5, "def": 4, "max_hp": 22},
                "mods": [
                    {"stat": "mag", "kind": "flat", "value": 32},
                    {"stat": "def", "kind": "flat", "value": 26},
                    {"stat": "max_hp", "kind": "flat", "value": 135},
                ],
                "desc_zh": "织入南湾海神灯塔金丝与星潮秘纹的礼装长袍，令治疗与风星法术辉光倍增。",
            },
            "eq_acc_abyssal_compass": {
                "id": "eq_acc_abyssal_compass",
                "name_zh": "南湾海神罗盘",
                "slot": "acc1",
                "rarity": "epic",
                "level_req": 11,
                "price": 880,
                "set_id": "",
                "usable_by": ["aren", "baron", "lina", "mia"],
                "shop_id": "",
                "icon_key": "acc_amulet",
                "max_enhance": 5,
                "enhance_per_level": {"atk": 3, "mag": 3, "agi": 2},
                "mods": [
                    {"stat": "atk", "kind": "flat", "value": 16},
                    {"stat": "mag", "kind": "flat", "value": 16},
                    {"stat": "agi", "kind": "flat", "value": 12},
                    {"stat": "crit", "kind": "flat", "value": 0.06},
                ],
                "desc_zh": "古代南湾远航船长遗留的青铜海神罗盘，能稳住海风步法并洞悉敌人破绽。",
            },
        }
    )

    # 2. 2 Epic Sea Windbell Crystals
    db["chime_gems"].update(
        {
            "gem_coral_tide": {
                "id": "gem_coral_tide",
                "name_zh": "珊瑚涌潮晶石",
                "rarity": "epic",
                "color_hex": "#2CD8D5",
                "icon_key": "gem_teal",
                "price": 620,
                "shop_id": "",
                "mods": [
                    {"stat": "mag", "kind": "flat", "value": 14},
                    {"stat": "def", "kind": "flat", "value": 10},
                ],
                "combat_effect": {"cancel_dmg": 0.25, "heal_boost": 0.26},
                "desc_zh": "魔攻 +14、防御 +10；风鸣接技伤害额外 +25%，治疗战技回复量额外 +26%。",
            },
            "gem_leviathan_heart": {
                "id": "gem_leviathan_heart",
                "name_zh": "深渊怒涛晶石",
                "rarity": "epic",
                "color_hex": "#3C88FF",
                "icon_key": "gem_sapphire",
                "price": 680,
                "shop_id": "",
                "mods": [
                    {"stat": "atk", "kind": "flat", "value": 16},
                    {"stat": "max_hp", "kind": "flat", "value": 80},
                    {"stat": "crit", "kind": "flat", "value": 0.07},
                ],
                "combat_effect": {"gale_shatter_dmg": 0.40},
                "desc_zh": "攻击 +16、生命 +80、暴击 +7%；暴风终结连携伤害额外 +40%。",
            },
        }
    )

    # 3. 8 South Bay Chest / Drop Items
    db["items"].update(
        {
            "south_coral_salve": {
                "id": "south_coral_salve",
                "name_zh": "珊瑚舒缓药膏",
                "category": "consumable",
                "rarity": "rare",
                "price": 170,
                "shop_id": "",
                "icon_key": "item_potion",
                "usable_in_field": True,
                "usable_in_combat": True,
                "target_scope": "single_ally",
                "effect": {"heal_hp": 420},
                "desc_zh": "以白沙湾红珊瑚粉配制的海风伤药，立即恢复单体队友 420 点生命。",
            },
            "tidal_salt_biscuit": {
                "id": "tidal_salt_biscuit",
                "name_zh": "海盐干粮盒",
                "category": "pouch",
                "rarity": "rare",
                "price": 195,
                "shop_id": "",
                "icon_key": "item_bread",
                "usable_in_field": True,
                "usable_in_combat": True,
                "target_scope": "squad_pouch",
                "effect": {},
                "pouch_duration_sec": 300.0,
                "pouch_mods": [
                    {"stat": "atk", "kind": "pct", "value": 0.16},
                    {"stat": "def", "kind": "flat", "value": 10},
                ],
                "desc_zh": "随身袋干粮（持续 300 秒）：咸香耐嚼，全队攻击 +16%、防御 +10。",
            },
            "sea_breeze_elixir": {
                "id": "sea_breeze_elixir",
                "name_zh": "海风清露圣药",
                "category": "consumable",
                "rarity": "epic",
                "price": 270,
                "shop_id": "",
                "icon_key": "item_elixir",
                "usable_in_field": True,
                "usable_in_combat": True,
                "target_scope": "all_allies",
                "effect": {"heal_hp": 320, "heal_pct": 0.35},
                "desc_zh": "翠屿渔村珍藏的清冽灵露，为全队回复 320 点加 35% 最大生命。",
            },
            "pearl_flash_orb": {
                "id": "pearl_flash_orb",
                "name_zh": "明珠震潮弹",
                "category": "tactical",
                "rarity": "rare",
                "price": 235,
                "shop_id": "",
                "icon_key": "gem_pearl",
                "usable_in_field": False,
                "usable_in_combat": True,
                "target_scope": "all_enemies",
                "effect": {
                    "element": "thunder",
                    "power": 195,
                    "combo_apply": "break",
                    "concert_gain": 24,
                },
                "desc_zh": "蕴藏潮汐雷光的深海宝珠，战斗中掷出可造成雷系伤害、破衡并充能协奏。",
            },
            "coral_shard_mat": {
                "id": "coral_shard_mat",
                "name_zh": "赤珊瑚矿晶",
                "category": "material",
                "rarity": "rare",
                "price": 210,
                "shop_id": "",
                "icon_key": "item_ore",
                "usable_in_field": False,
                "usable_in_combat": False,
                "target_scope": "none",
                "effect": {},
                "desc_zh": "采自南湾珊瑚礁崖的高密度赤珊瑚矿石，是工坊锻造海系史诗装备的良材。",
            },
            "lighthouse_oil_charm": {
                "id": "lighthouse_oil_charm",
                "name_zh": "灯塔明火护符",
                "category": "tactical",
                "rarity": "epic",
                "price": 260,
                "shop_id": "",
                "icon_key": "acc_charm",
                "usable_in_field": False,
                "usable_in_combat": True,
                "target_scope": "all_allies",
                "effect": {"buff_atk_pct": 0.25, "concert_gain": 32},
                "desc_zh": "浸润海神灯塔长明圣油的护符，战中启封可提升全队攻击 25% 并大幅充能协奏。",
            },
            "abyss_kelp_brew": {
                "id": "abyss_kelp_brew",
                "name_zh": "深海昆布滋补饮",
                "category": "pouch",
                "rarity": "epic",
                "price": 225,
                "shop_id": "",
                "icon_key": "item_tea",
                "usable_in_field": True,
                "usable_in_combat": True,
                "target_scope": "squad_pouch",
                "effect": {},
                "pouch_duration_sec": 300.0,
                "pouch_mods": [
                    {"stat": "mag", "kind": "pct", "value": 0.18},
                    {"stat": "max_hp", "kind": "flat", "value": 85},
                ],
                "desc_zh": "随身袋滋补饮（持续 300 秒）：全队魔攻 +18%、生命上限 +85。",
            },
            "tide_crown_seal": {
                "id": "tide_crown_seal",
                "name_zh": "海神潮汐圣印",
                "category": "key",
                "rarity": "epic",
                "price": 500,
                "shop_id": "",
                "icon_key": "item_rune",
                "usable_in_field": False,
                "usable_in_combat": False,
                "target_scope": "none",
                "effect": {},
                "desc_zh": "深礁潮汐圣殿镇守秘宝，铭刻着晨风王都与南湾灯塔守望相助的古老誓约。",
            },
        }
    )

    # 4. 4 New South Bay Sea Monsters (Lv.9..15)
    db["enemies"].update(
        {
            "mon_coral_crab": {
                "id": "mon_coral_crab",
                "name_zh": "珊瑚巨螯蟹",
                "title_zh": "白沙浅滩甲壳兽",
                "is_unique": False,
                "sprite_key": "mon_coral_crab",
                "base_level": 9,
                "base_stats": {"max_hp": 2650, "atk": 132, "mag": 36, "def": 102, "agi": 15},
                "per_level": {"max_hp": 390, "atk": 22, "mag": 6, "def": 14},
                "weakness_elem": "thunder",
                "weakness_zh": "雷系弱点",
                "guard_stance_enabled": True,
                "exp_reward": 245,
                "bonus_exp_reward": 92,
                "wp_reward": 38,
                "sp_reward": 34,
                "gold_reward": 158,
                "attack_interval_sec": 2.90,
                "attack_range_m": 2.65,
                "telegraph_interval_sec": 8.0,
                "telegraph_cast_sec": 2.0,
                "telegraph_radius_m": 3.8,
                "telegraph_mult": 1.74,
                "telegraph_name_zh": "赤礁裂螯剪",
                "loot_table": [
                    {"item_id": "coral_shard_mat", "chance": 0.85, "min_qty": 1, "max_qty": 2},
                    {"item_id": "south_coral_salve", "chance": 0.35, "min_qty": 1, "max_qty": 1},
                ],
                "equip_drops": [
                    {"eq_id": "eq_off_coral_aegis_shield", "chance": 0.12},
                    {"eq_id": "eq_acc_abyssal_compass", "chance": 0.14},
                ],
            },
            "mon_tide_jelly": {
                "id": "mon_tide_jelly",
                "name_zh": "潮汐星水母",
                "title_zh": "南湾荧光海灵",
                "is_unique": False,
                "sprite_key": "mon_tide_jelly",
                "base_level": 10,
                "base_stats": {"max_hp": 2350, "atk": 95, "mag": 146, "def": 72, "agi": 26},
                "per_level": {"max_hp": 340, "atk": 16, "mag": 24, "def": 10},
                "weakness_elem": "wind",
                "weakness_zh": "风系弱点",
                "guard_stance_enabled": False,
                "exp_reward": 270,
                "bonus_exp_reward": 102,
                "wp_reward": 42,
                "sp_reward": 38,
                "gold_reward": 172,
                "attack_interval_sec": 2.60,
                "attack_range_m": 3.05,
                "telegraph_interval_sec": 7.6,
                "telegraph_cast_sec": 1.9,
                "telegraph_radius_m": 4.0,
                "telegraph_mult": 1.72,
                "telegraph_name_zh": "星电潮汐脉冲",
                "loot_table": [
                    {"item_id": "item_mat_wind_crystal", "chance": 0.65, "min_qty": 1, "max_qty": 2},
                    {"item_id": "pearl_flash_orb", "chance": 0.30, "min_qty": 1, "max_qty": 1},
                ],
                "equip_drops": [
                    {"eq_id": "eq_body_lighthouse_mantle", "chance": 0.10},
                ],
            },
            "mon_reef_siren": {
                "id": "mon_reef_siren",
                "name_zh": "深礁海妖精",
                "title_zh": "珊瑚礁崖戟卫",
                "is_unique": False,
                "sprite_key": "mon_reef_siren",
                "base_level": 12,
                "base_stats": {"max_hp": 3450, "atk": 156, "mag": 158, "def": 92, "agi": 30},
                "per_level": {"max_hp": 450, "atk": 24, "mag": 24, "def": 12},
                "weakness_elem": "flame",
                "weakness_zh": "火系弱点",
                "guard_stance_enabled": False,
                "exp_reward": 340,
                "bonus_exp_reward": 128,
                "wp_reward": 52,
                "sp_reward": 46,
                "gold_reward": 215,
                "attack_interval_sec": 2.45,
                "attack_range_m": 3.10,
                "telegraph_interval_sec": 7.4,
                "telegraph_cast_sec": 1.85,
                "telegraph_radius_m": 4.1,
                "telegraph_mult": 1.78,
                "telegraph_name_zh": "碧涛三叉破浪",
                "loot_table": [
                    {"item_id": "coral_shard_mat", "chance": 0.75, "min_qty": 1, "max_qty": 2},
                    {"item_id": "sea_breeze_elixir", "chance": 0.32, "min_qty": 1, "max_qty": 1},
                ],
                "equip_drops": [
                    {"eq_id": "eq_wpn_tidebreaker_trident", "chance": 0.12},
                    {"eq_id": "eq_body_lighthouse_mantle", "chance": 0.14},
                ],
            },
            "mon_tide_leviathan": {
                "id": "mon_tide_leviathan",
                "name_zh": "深渊潮汐巨兽·阿奎拉",
                "title_zh": "深礁圣殿霸主",
                "is_unique": True,
                "sprite_key": "mon_tide_leviathan",
                "base_level": 15,
                "base_stats": {"max_hp": 21800, "atk": 256, "mag": 162, "def": 156, "agi": 24},
                "per_level": {"max_hp": 1350, "atk": 32, "mag": 18, "def": 18},
                "weakness_elem": "thunder",
                "weakness_zh": "雷系弱点",
                "guard_stance_enabled": True,
                "exp_reward": 1150,
                "bonus_exp_reward": 520,
                "wp_reward": 175,
                "sp_reward": 160,
                "gold_reward": 980,
                "attack_interval_sec": 2.75,
                "attack_range_m": 3.65,
                "telegraph_interval_sec": 7.6,
                "telegraph_cast_sec": 2.25,
                "telegraph_radius_m": 5.4,
                "telegraph_mult": 1.94,
                "telegraph_name_zh": "深渊海锚断海斩",
                "loot_table": [
                    {"item_id": "coral_shard_mat", "chance": 1.0, "min_qty": 2, "max_qty": 4},
                    {"item_id": "sea_breeze_elixir", "chance": 1.0, "min_qty": 1, "max_qty": 2},
                    {"item_id": "tide_crown_seal", "chance": 1.0, "min_qty": 1, "max_qty": 1},
                ],
                "equip_drops": [
                    {"eq_id": "eq_wpn_tidebreaker_trident", "chance": 1.0},
                    {"eq_id": "eq_off_coral_aegis_shield", "chance": 0.75},
                    {"eq_id": "eq_acc_abyssal_compass", "chance": 0.80},
                ],
            },
        }
    )

    # 5. 8 South Bay Chest Rewards (`r38_south_chest_01..08`)
    db["chest_rewards"].update(
        {
            "r38_south_chest_01": {
                "id": "r38_south_chest_01",
                "name_zh": "沉船浅滩补给箱",
                "zone_zh": "南湾 S1 · 潮汐白沙湾与沉船浅滩",
                "gold": 280,
                "item_id": "south_coral_salve",
                "eq_id": "",
                "gem_id": "",
            },
            "r38_south_chest_02": {
                "id": "r38_south_chest_02",
                "name_zh": "潮汐沙洲远航箱",
                "zone_zh": "南湾 S1 · 退潮沙堤浅滩",
                "gold": 320,
                "item_id": "tidal_salt_biscuit",
                "eq_id": "eq_acc_abyssal_compass",
                "gem_id": "",
            },
            "r38_south_chest_03": {
                "id": "r38_south_chest_03",
                "name_zh": "翠屿渔村栈台箱",
                "zone_zh": "南湾 S2 · 翠屿渔村下层",
                "gold": 360,
                "item_id": "sea_breeze_elixir",
                "eq_id": "",
                "gem_id": "gem_coral_tide",
            },
            "r38_south_chest_04": {
                "id": "r38_south_chest_04",
                "name_zh": "观海悬台秘宝箱",
                "zone_zh": "南湾 S2 · 翠屿观海栈台",
                "gold": 400,
                "item_id": "pearl_flash_orb",
                "eq_id": "",
                "gem_id": "",
            },
            "r38_south_chest_05": {
                "id": "r38_south_chest_05",
                "name_zh": "珊瑚礁崖半坡箱",
                "zone_zh": "南湾 S3 · 珊瑚礁崖石阶",
                "gold": 420,
                "item_id": "coral_shard_mat",
                "eq_id": "eq_off_coral_aegis_shield",
                "gem_id": "",
            },
            "r38_south_chest_06": {
                "id": "r38_south_chest_06",
                "name_zh": "海神灯塔塔基箱",
                "zone_zh": "南湾 S3 · 海神灯塔堡垒",
                "gold": 480,
                "item_id": "lighthouse_oil_charm",
                "eq_id": "eq_body_lighthouse_mantle",
                "gem_id": "",
            },
            "r38_south_chest_07": {
                "id": "r38_south_chest_07",
                "name_zh": "深礁圣殿侧环箱",
                "zone_zh": "南湾 S4 · 深礁潮汐圣殿环",
                "gold": 540,
                "item_id": "abyss_kelp_brew",
                "eq_id": "",
                "gem_id": "gem_leviathan_heart",
            },
            "r38_south_chest_08": {
                "id": "r38_south_chest_08",
                "name_zh": "潮汐巨兽镇守秘宝箱",
                "zone_zh": "南湾 S4 · 海神拱门祭坛",
                "gold": 800,
                "item_id": "tide_crown_seal",
                "eq_id": "eq_wpn_tidebreaker_trident",
                "gem_id": "",
            },
        }
    )

    R38_DB.parent.mkdir(parents=True, exist_ok=True)
    R38_DB.write_text(json.dumps(db, ensure_ascii=False, indent=2), encoding="utf-8")
    print(
        f"[R38 DB] Wrote {R38_DB} | enemies={len(db['enemies'])} equip={len(db['equipment'])} "
        f"gems={len(db['chime_gems'])} items={len(db['items'])} chest_rewards={len(db['chest_rewards'])}"
    )


if __name__ == "__main__":
    main()
