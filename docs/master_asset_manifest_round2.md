# Round 2 全量素材与第三方依赖总清单（Master Asset Manifest）

> 生成时间：2026-11-18T16:45:13+08:00  
> 合规声明：全程 100% 使用 CC0 / MIT / OFL 免费授权或自跑开源 AI 资产，未购买任何付费素材包。

## 一、总览汇总

- **KayKit 0 元免费包**：27 个（CC0 1.0）
- **Tiny Treats 0 元免费包**：9 个（CC0 1.0）
- **Quaternius 旧版免费怪物包**：1 个（`Monster Pack Animated by Quaternius.zip`, CC0 1.0）
- **37 个免费素材包 ZIP 总磁盘占用**：`339,186,480` Bytes（323.47 MB）
- **自包含精选库 (`godot_project/assets/kaykit_library/`)**：602 个 `.glb`（`35,786,540` Bytes / 34.13 MB）
- **第二轮自制改色/发型/绑骨角色与骷髅 (`chars_v2/` + `monsters_v2/`)**：7 个 KayKit 派生 `.glb` + 2 个 Quaternius 适配 `.glb`
- **AI 实跑生模与清理绑骨 (`ai_v2/`)**：4 个（Hunyuan3D-2.1 Colab L4 Shape + Blender 5.2.1 2D 概念投影/去光影/32色量化/绑骨）
- **引擎插件与字体**：Terrain3D v1.1.0-stable (MIT)、Noto Sans SC (SIL OFL 1.1)

## 二、核心角色、怪物与 AI 资产明细

| 类别 | 资产 ID | 本地路径 | 来源与授权 | 三角面 | 文件大小 (Bytes) |
|---|---|---|---|---:|---:|
| KayKit 定制角色/怪物 | `v2_aren` | `godot_project/assets/chars_v2/v2_aren.glb` | KayKit CC0 1.0 衍生 | 5832 | 3,229,184 |
| KayKit 定制角色/怪物 | `v2_lina` | `godot_project/assets/chars_v2/v2_lina.glb` | KayKit CC0 1.0 衍生 | 6654 | 3,250,784 |
| KayKit 定制角色/怪物 | `v2_baron` | `godot_project/assets/chars_v2/v2_baron.glb` | KayKit CC0 1.0 衍生 | 5078 | 3,223,780 |
| KayKit 定制角色/怪物 | `v2_npc_morris` | `godot_project/assets/chars_v2/v2_npc_morris.glb` | KayKit CC0 1.0 衍生 | 6490 | 3,213,952 |
| KayKit 定制角色/怪物 | `v2_npc_mia` | `godot_project/assets/chars_v2/v2_npc_mia.glb` | KayKit CC0 1.0 衍生 | 7344 | 3,279,920 |
| KayKit 定制角色/怪物 | `v2_skeleton_warrior` | `godot_project/assets/monsters_v2/v2_skeleton_warrior.glb` | KayKit CC0 1.0 衍生 | 7017 | 4,359,436 |
| KayKit 定制角色/怪物 | `v2_skeleton_mage` | `godot_project/assets/monsters_v2/v2_skeleton_mage.glb` | KayKit CC0 1.0 衍生 | 6107 | 4,266,476 |
| Quaternius 混用测试 | `quat_legacy_slime` | `godot_project/assets/monsters_v2/quat_legacy_slime.glb` | Quaternius Legacy CC0 1.0 | 1440 | 106,612 |
| Quaternius 混用测试 | `quat_legacy_bat` | `godot_project/assets/monsters_v2/quat_legacy_bat.glb` | Quaternius Legacy CC0 1.0 | 1046 | 218,820 |
| AI 实跑清理资产 | `ai_building_clean` | `godot_project/assets/ai_v2/ai_building_clean.glb` | Hunyuan3D-2.1 + 概念投影 (开源) | 4199 | 628,332 |
| AI 实跑清理资产 | `ai_tree_clean` | `godot_project/assets/ai_v2/ai_tree_clean.glb` | Hunyuan3D-2.1 + 概念投影 (开源) | 2550 | 998,152 |
| AI 实跑清理资产 | `ai_slime_clean` | `godot_project/assets/ai_v2/ai_slime_clean.glb` | Hunyuan3D-2.1 + 概念投影 (开源) | 2550 | 992,616 |
| AI 实跑清理资产 | `ai_humanoid_clean` | `godot_project/assets/ai_v2/ai_humanoid_clean.glb` | Hunyuan3D-2.1 + 概念投影 (开源) | 5299 | 1,741,528 |

## 三、引擎插件与中文字体

| 名称 | 类别 | 来源链接 | 授权协议 | 本地路径 |
|---|---|---|---|---|
| Terrain3D v1.1.0-stable | Godot GDExtension Addon | https://github.com/TokisanGames/Terrain3D/releases/download/v1.1.0-stable/Terrain3D_v1.1.0-stable.zip | MIT License | `godot_project/addons/terrain_3d/` |
| Noto Sans SC (Variable Font v2.04) | CJK Font | http://scripts.sil.org/OFL | SIL Open Font License, Version 1.1 | `godot_project/assets/fonts/NotoSansSC-VF.ttf` |

## 四、全量 37 个免费 CC0 素材包清单（36 个 KayKit/Tiny Treats + 1 个 Quaternius）

| # | 系列 | 包名 | 官方链接 | 授权 | ZIP 大小 (Bytes) |
|---:|---|---|---|---|---:|
| 1 | KayKit | KayKit - Mixed Bag 2 | https://kaylousberg.itch.io/mixed-bag-2 | Creative Commons Zero v1.0 Universal (CC0 1.0) | 5,729,611 |
| 2 | KayKit | KayKit - Mixed Bag 1 | https://kaylousberg.itch.io/mixed-bag-1 | Creative Commons Zero v1.0 Universal (CC0 1.0) | 5,692,996 |
| 3 | KayKit | KayKit - Platformer Pack | https://kaylousberg.itch.io/kaykit-platformer | Creative Commons Zero v1.0 Universal (CC0 1.0) | 23,789,539 |
| 4 | KayKit | KayKit - Forest Nature Pack | https://kaylousberg.itch.io/kaykit-forest | Creative Commons Zero v1.0 Universal (CC0 1.0) | 6,435,630 |
| 5 | KayKit | KayKit - Dungeon Pack | https://kaylousberg.itch.io/kaykit-dungeon-pack | Creative Commons Zero v1.0 Universal (CC0 1.0) | 6,312,130 |
| 6 | KayKit | KayKit - Character Pack : Adventurers | https://kaylousberg.itch.io/kaykit-adventurers | Creative Commons Zero v1.0 Universal (CC0 1.0) | 6,141,833 |
| 7 | KayKit | KayKit - Character Animations | https://kaylousberg.itch.io/kaykit-character-animations | Creative Commons Zero v1.0 Universal (CC0 1.0) | 14,858,957 |
| 8 | KayKit | KayKit - Character Pack : Skeletons | https://kaylousberg.itch.io/kaykit-skeletons | Creative Commons Zero v1.0 Universal (CC0 1.0) | 6,658,096 |
| 9 | KayKit | KayKit - Medieval Hexagon Pack | https://kaylousberg.itch.io/kaykit-medieval-hexagon | Creative Commons Zero v1.0 Universal (CC0 1.0) | 8,354,303 |
| 10 | KayKit | KayKit : Board Game Bits | https://kaylousberg.itch.io/board-game-bits | Creative Commons Zero v1.0 Universal (CC0 1.0) | 36,989,020 |
| 11 | KayKit | KayKit : Fantasy Weapons Bits | https://kaylousberg.itch.io/fantasy-weapons-bits | Creative Commons Zero v1.0 Universal (CC0 1.0) | 3,375,694 |
| 12 | KayKit | KayKit : RPG Tools Bits | https://kaylousberg.itch.io/rpg-tools-bits | Creative Commons Zero v1.0 Universal (CC0 1.0) | 3,885,168 |
| 13 | KayKit | KayKit : Holiday Bits | https://kaylousberg.itch.io/holiday-bits | Creative Commons Zero v1.0 Universal (CC0 1.0) | 13,412,946 |
| 14 | KayKit | KayKit : Resource Bits | https://kaylousberg.itch.io/resource-bits | Creative Commons Zero v1.0 Universal (CC0 1.0) | 8,520,574 |
| 15 | KayKit | KayKit : Block Bits | https://kaylousberg.itch.io/block-bits | Creative Commons Zero v1.0 Universal (CC0 1.0) | 5,557,811 |
| 16 | KayKit | KayKit : Halloween Bits | https://kaylousberg.itch.io/halloween-bits | Creative Commons Zero v1.0 Universal (CC0 1.0) | 5,646,004 |
| 17 | KayKit | KayKit : Restaurant Bits | https://kaylousberg.itch.io/restaurant-bits | Creative Commons Zero v1.0 Universal (CC0 1.0) | 11,298,866 |
| 18 | KayKit | KayKit : Prototype Bits | https://kaylousberg.itch.io/prototype-bits | Creative Commons Zero v1.0 Universal (CC0 1.0) | 5,038,024 |
| 19 | KayKit | KayKit : Furniture Bits | https://kaylousberg.itch.io/furniture-bits | Creative Commons Zero v1.0 Universal (CC0 1.0) | 3,780,559 |
| 20 | KayKit | KayKit : Space Base Bits | https://kaylousberg.itch.io/space-base-bits | Creative Commons Zero v1.0 Universal (CC0 1.0) | 5,495,833 |
| 21 | KayKit | KayKit : City Builder Bits | https://kaylousberg.itch.io/city-builder-bits | Creative Commons Zero v1.0 Universal (CC0 1.0) | 4,881,740 |
| 22 | KayKit | (Legacy) KayKit - Spooktober Seasonal Pack | https://kaylousberg.itch.io/kaykit-spooktober | Creative Commons Zero v1.0 Universal (CC0 1.0) | 6,946,078 |
| 23 | KayKit | (Legacy) KayKit - Mini Game Variety Pack | https://kaylousberg.itch.io/kay-kit-mini-game-variety-pack | Creative Commons Zero v1.0 Universal (CC0 1.0) | 16,729,802 |
| 24 | KayKit | (Legacy) KayKit - Medieval Builder Pack | https://kaylousberg.itch.io/kaykit-medieval-builder-pack | Creative Commons Zero v1.0 Universal (CC0 1.0) | 15,532,826 |
| 25 | KayKit | (Legacy) KayKit - Dungeon Pack | https://kaylousberg.itch.io/kaykit-dungeon | Creative Commons Zero v1.0 Universal (CC0 1.0) | 31,032,480 |
| 26 | KayKit | (Legacy) KayKit - Character Pack : Skeletons | https://kaylousberg.itch.io/kaykit-skeleton-pack | Creative Commons Zero v1.0 Universal (CC0 1.0) | 9,399,579 |
| 27 | KayKit | (Legacy) KayKit - Character Animations | https://kaylousberg.itch.io/kaykit-animations | Creative Commons Zero v1.0 Universal (CC0 1.0) | 7,959,257 |
| 28 | Tiny Treats | Tiny Treats - Bakery Interior set | https://tinytreats.itch.io/bakery-interior | Creative Commons Zero v1.0 Universal (CC0 1.0) | 7,734,063 |
| 29 | Tiny Treats | Tiny Treats - Fun Playground set | https://tinytreats.itch.io/fun-playground | Creative Commons Zero v1.0 Universal (CC0 1.0) | 5,061,955 |
| 30 | Tiny Treats | Tiny Treats - House Plants set | https://tinytreats.itch.io/house-plants | Creative Commons Zero v1.0 Universal (CC0 1.0) | 18,766,990 |
| 31 | Tiny Treats | Tiny Treats - Pleasant Picnic set | https://tinytreats.itch.io/pleasant-picnic | Creative Commons Zero v1.0 Universal (CC0 1.0) | 3,647,590 |
| 32 | Tiny Treats | Tiny Treats - Charming Kitchen set | https://tinytreats.itch.io/charming-kitchen | Creative Commons Zero v1.0 Universal (CC0 1.0) | 6,956,647 |
| 33 | Tiny Treats | Tiny Treats - Baked Goods set | https://tinytreats.itch.io/baked-goods | Creative Commons Zero v1.0 Universal (CC0 1.0) | 4,188,342 |
| 34 | Tiny Treats | Tiny Treats - Pretty Park set | https://tinytreats.itch.io/pretty-park | Creative Commons Zero v1.0 Universal (CC0 1.0) | 3,029,100 |
| 35 | Tiny Treats | Tiny Treats - Homely House set | https://tinytreats.itch.io/homely-house | Creative Commons Zero v1.0 Universal (CC0 1.0) | 3,270,968 |
| 36 | Tiny Treats | Tiny Treats - Bubbly Bathroom set | https://tinytreats.itch.io/bubbly-bathroom | Creative Commons Zero v1.0 Universal (CC0 1.0) | 5,668,736 |
| 37 | Quaternius | Low Poly Animated Monsters (Legacy) | https://quaternius.itch.io/lowpoly-animated-monsters | CC0 1.0 | 1,406,733 |
