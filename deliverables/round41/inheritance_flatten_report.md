# R41 继承链拍平交付报告（`inheritance_flatten_report.md`）

> 对应任务：Task C（Wave 2–Wave 3B 收口） · 基准标签：`r40-baseline`  
> 目标场景：[r41_windbell_city.tscn](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/scenes/round41/r41_windbell_city.tscn)  
> 等价验收产物目录：`deliverables/round41/r41_c4_equivalence/`

---

## 1. 总览与结构硬门禁校验

| 校验项 | 拍平前（R40 继承链） | 拍平后（R41 `core/`） | 结果 |
| --- | --- | --- | --- |
| 纳管链路数 | 29 条（14 主系统 + 4 辅助 + 11 世界构建） | 对应全部 29 条链路完全脱离 RXX 继承 | PASS |
| `.gd` 脚本文件数 | 110 个 R24–R40 层级脚本 | 57 个扁平模块（37 主模块 + 20 `core/world/` 模块） | PASS |
| 总代码行数 | 122,079 行 | 90,281 行（含 Wave 4 新增特性，较 R40 净变化 `-31,798` 行 / `-26.05%`） | PASS |
| 单文件最大行数 | `r33_building_kit.gd` = 5,492 行 | [ch1_world_builder.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/core/ch1_world_builder.gd) = 2,490 行（`< 2,500`） | PASS |
| `extends R\d+` 残留数 | 81 处跨代继承 | **0** | PASS |
| `res://scripts/round*` 引用残留 | 全链互指 `scripts/round*` | **0**（全部自足于 `res://core/`） | PASS |
| Godot `--headless --check-only`（全 57 脚本） | — | `57/57` 通过（`CHECK_ONLY_FAILS=0`） | PASS |
| Godot `--headless --import --quit` | — | `import_r41 rc=0`（`elapsed=7.88s, script_errors=0`） | PASS |
| 冻结文件不可变性（vs `r40-baseline`） | — | `git_immutability.ok=true, violating_count=0` | PASS |
| 运行日志 `[R39 GATE FAIL]` 告警数 | 存在历史 `[R39 GATE FAIL]` 输出 | **0**（仅 `windbell_city_scene.gd:7` 注释提及该词条，运行日志 5 份均为 0） | PASS |

---

## 2. 29 条 R40 继承链 -> 57 个 `godot_project/core/` 扁平文件对照表

### 2.1 14 条主系统链路（86 层 / 82,430 行 -> 32 个文件 / 51,911 行）

| 链路 | R40 原始层数（起止文件） | 原始行数 | `godot_project/core/` 目标文件（行数） | 扁平文件数 | 扁平行数 | 行数变化 | 单文件上限 |
| --- | --- | ---: | --- | ---: | ---: | ---: | ---: |
| `WindbellCityScene` | 8 (`r33_windbell_city_scene.gd` .. `r40_windbell_city_scene.gd`) | 19,688 | `windbell_city_scene.gd` (2458), `world_bootstrap.gd` (1489), `scene_batching.gd` (1328) | 3 | 5,275 | -14,413 | 2,458 |
| `UIHud` | 13 (`r24_ui_style_a_hud.gd` .. `r40_ui_hud.gd`) | 16,271 | `ui_hud.gd` (1963), `ui_hud_explore.gd` (1881), `ui_hud_minimap.gd` (1608), `ui_hud_dialogue.gd` (672), `ui_hud_combat.gd` (2293), `ui_hud_combat_overlays.gd` (1667) | 6 | 10,084 | -6,187 | 2,293 |
| `PlayerController` | 12 (`r26_player_controller.gd` .. `r40_player_controller.gd`) | 9,336 | `player_controller.gd` (2481), `player_camera.gd` (1931), `player_party_visuals.gd` (1730) | 3 | 6,142 | -3,194 | 2,481 |
| `CombatEngine` | 5 (`r35_combat_engine.gd` .. `r40_combat_engine.gd`) | 5,717 | `combat_engine.gd` (2073), `combat_actions.gd` (1989), `combat_enemies.gd` (903) | 3 | 4,965 | -752 | 2,073 |
| `Materials` | 12 (`r27_hd2d_materials.gd` .. `r40_materials.gd`) | 4,813 | `materials.gd` (2179), `materials_batcher.gd` (2180) | 2 | 4,359 | -454 | 2,180 |
| `GrowthMenuUI` | 3 (`r35_growth_menu_ui.gd` .. `r40_growth_menu_ui.gd`) | 4,584 | `growth_menu_ui.gd` (2401), `growth_menu_tabs.gd` (1212) | 2 | 3,613 | -971 | 2,401 |
| `MonsterManager` | 6 (`r34_outskirts_monster_manager.gd` .. `r40_monster_manager.gd`) | 4,477 | `monster_manager.gd` (1783), `monster_spawns.gd` (840) | 2 | 2,623 | -1,854 | 1,783 |
| `RPGState` | 5 (`r35_rpg_state.gd` .. `r40_rpg_state.gd`) | 4,400 | `rpg_state.gd` (1841), `rpg_inventory_economy.gd` (1251), `rpg_quests_save.gd` (1098) | 3 | 4,190 | -210 | 1,841 |
| `TownServicesUI` | 3 (`r35_town_services_ui.gd` .. `r40_town_services_ui.gd`) | 4,243 | `town_services_ui.gd` (1465), `town_services_panels.gd` (974) | 2 | 2,439 | -1,804 | 1,465 |
| `LightingRig` | 9 (`r28_hd2d_lighting_rig.gd` .. `r40_lighting_rig.gd`) | 3,021 | `lighting_rig.gd` (792), `lighting_backdrop.gd` (1257) | 2 | 2,049 | -972 | 1,257 |
| `BattleSpriteActor` | 5 (`r25_hd2d_sprite_actor.gd` .. `r40_battle_sprite_actor.gd`) | 1,966 | `battle_sprite_actor.gd` (1761) | 1 | 1,761 | -205 | 1,761 |
| `InteractionManager` | 2 (`r26_interaction_manager.gd` .. `r40_interaction_manager.gd`) | 1,460 | `interaction_manager.gd` (1321) | 1 | 1,321 | -139 | 1,321 |
| `GatherManager` | 2 (`r39_gather_manager.gd` .. `r40_gather_manager.gd`) | 546 | `gather_manager.gd` (600) | 1 | 600 | +54 | 600 |
| `Ch1WorldBuilder` | 1 (`r40_ch1_world_builder.gd`) | 1,908 | `ch1_world_builder.gd` (2490) | 1 | 2,490 | +582 | 2,490 |

### 2.2 4 条共享视觉/音频/UI 主题辅助链路（6 层 / 6,206 行 -> 5 个文件 / 4,152 行）

| 链路 | R40 原始层数（起止文件） | 原始行数 | `godot_project/core/` 目标文件（行数） | 扁平文件数 | 扁平行数 | 行数变化 | 单文件上限 |
| --- | --- | ---: | --- | ---: | ---: | ---: | ---: |
| `CombatVfx` | 2 (`r35_combat_vfx.gd` .. `r36_combat_vfx.gd`) | 4,723 | `combat_vfx.gd` (2116), `combat_vfx_meshes.gd` (569) | 2 | 2,685 | -2,038 | 2,116 |
| `CombatAudio` | 1 (`r38_combat_audio.gd`) | 403 | `combat_audio.gd` (403) | 1 | 403 | 0 | 403 |
| `QuestNpcMarkers` | 1 (`r39_quest_npc_markers.gd`) | 209 | `quest_npc_markers.gd` (211) | 1 | 211 | +2 | 211 |
| `UITheme` | 2 (`r35_ui_theme.gd` .. `r38_ui_theme.gd`) | 871 | `ui_theme.gd` (853) | 1 | 853 | -18 | 853 |

### 2.3 11 条世界构建器链路（18 层 / 33,443 行 -> 20 个 `core/world/` 文件 / 34,218 行）

| 链路 | R40 原始层数（起止文件） | 原始行数 | `godot_project/core/` 目标文件（行数） | 扁平文件数 | 扁平行数 | 行数变化 | 单文件上限 |
| --- | --- | ---: | --- | ---: | ---: | ---: | ---: |
| `TieredTerrainBuilder` | 6 (`r30_tiered_terrain_builder.gd` .. `r39_tiered_terrain_builder.gd`) | 7,413 | `world/tiered_terrain_builder.gd` (2407), `world/tiered_terrain_city.gd` (2405), `world/tiered_terrain_harbor.gd` (2229) | 3 | 7,041 | -372 | 2,407 |
| `HighlandsBuilder` | 3 (`r34_outskirts_builder.gd` .. `r37_highlands_builder.gd`) | 5,560 | `world/highlands_builder.gd` (2288), `world/highlands_outskirts.gd` (1961), `world/highlands_foliage.gd` (1428) | 3 | 5,677 | +117 | 2,288 |
| `MidInteriorsBuilder` | 1 (`r33_mid_interiors_builder.gd`) | 2,460 | `world/mid_interiors_builder.gd` (1503), `world/mid_interiors_shops.gd` (974) | 2 | 2,477 | +17 | 1,503 |
| `UpperInteriorsBuilder` | 1 (`r33_upper_interiors_builder.gd`) | 2,453 | `world/upper_interiors_builder.gd` (1417), `world/upper_interiors_chapel.gd` (1052) | 2 | 2,469 | +16 | 1,417 |
| `HarborMarketBuilder` | 1 (`r34_harbor_market_builder.gd`) | 1,351 | `world/harbor_market_builder.gd` (1463) | 1 | 1,463 | +112 | 1,463 |
| `SouthBayBuilder` | 1 (`r38_south_bay_builder.gd`) | 2,811 | `world/south_bay_builder.gd` (1415), `world/south_bay_props.gd` (1605) | 2 | 3,020 | +209 | 1,605 |
| `WorldRoadsBuilder` | 1 (`r39_world_roads_builder.gd`) | 1,810 | `world/world_roads_builder.gd` (2316) | 1 | 2,316 | +506 | 2,316 |
| `BuildingKitR30` | 1 (`r30_building_kit.gd`) | 2,124 | `world/building_kit_r30.gd` (2124) | 1 | 2,124 | 0 | 2,124 |
| `BuildingKitR33` | 1 (`r33_building_kit.gd`) | 5,492 | `world/building_kit_r33.gd` (1966), `world/building_kit_r33_facades.gd` (1659), `world/building_kit_r33_stairs.gd` (2039) | 3 | 5,664 | +172 | 2,039 |
| `Prop3DLibrary` | 1 (`r27_prop_3d_library.gd`) | 1,437 | `world/prop_3d_library.gd` (1435) | 1 | 1,435 | -2 | 1,435 |
| `Tree3DLibrary` | 1 (`r28_tree_3d_library.gd`) | 532 | `world/tree_3d_library.gd` (532) | 1 | 532 | 0 | 532 |
| **总计（29 条链）** | **110 层** | **122,079** | **57 个 `core/` 文件** | **57** | **90,281** | **-31,798 (-26.05%)** | **2,490** |

---

## 3. Wave 3B 集成期关键修复记录（`core/` 零报错收敛）

1. **解析/静态类型修复（`--check-only` `57/57` PASS）**：
   - [materials.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/core/materials.gd) & [materials_batcher.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/core/materials_batcher.gd)：修复 `_sp_float/_sp_bool/_sp_int` 委托、补齐 `SHADER_WATER_EMERALD`/`SHADER_R28_WATER_EMERALD`/`SHADER_WATERFALL`/`SHADER_GODRAY` 常量及显式 `: ShaderMaterial` / `: bool` 类型标注。
   - [player_party_visuals.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/core/player_party_visuals.gd)：补全循环/字典变量显式类型标注，并用 `.assign(...)` 写入 `Array[String]`。
   - [building_kit_r33_facades.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/core/world/building_kit_r33_facades.gd) & [building_kit_r33.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/core/world/building_kit_r33.gd)：补齐物理层/建筑常数并对齐全部 `Stairs` / `Facades` 静态转发函数签名。
   - [interaction_manager.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/core/interaction_manager.gd)：`ui_hud.set_active_town_refs(...)` 改为单参数 `Dictionary` 契约，并在 `_start_dialogue_sequence` 中兼容非类型化 `Array` 入参。
2. **实机装配与类型化数组契约修复（Godot 运行期 0 错误）**：
   - [windbell_city_scene.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/core/windbell_city_scene.gd) & [world_bootstrap.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/core/world_bootstrap.gd)：修复 `player_ctrl` 声明与转型（`PlayerController extends Node`，原 `as Node3D` 导致挂载时变 `null`）；对齐 `_collect_unique_materials` / `_collect_unique_vfx_pipeline_materials` / `_collect_gpu_particle_emitters` 转发签名；`start_encounter` 与 `_show_r39_npc_dialogue` 对齐类型化数组参数。
   - [ui_hud.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/core/ui_hud.gd)：修复 `bind_r35_systems` 参数、`Control` 类型标注，并恢复 R40 原版 `set_camera_mode_badge(mode_name, label_zh)`、`set_space_floor_badge(space_title, floor_label)`、`set_auto_3d_interior_badge(enabled: bool)` 与 `set_door_prompt(visible_flag, text)` 签名。
   - [combat_engine.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/core/combat_engine.gd)：`start_encounter(enemy_specs: Array, ...)` 与 `_effect_val(fx, keys: Array, ...)` 兼容跨模块非类型化数组字面量入参。
   - [scene_batching.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/core/scene_batching.gd)、[tiered_terrain_city.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/core/world/tiered_terrain_city.gd)、[highlands_outskirts.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/core/world/highlands_outskirts.gd)、[mid_interiors_builder.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/core/world/mid_interiors_builder.gd)、[upper_interiors_builder.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/core/world/upper_interiors_builder.gd)：统一使用 `.assign([...])` 更新宿主 `Array[T]` 属性，并将跨模块传入数组字面量的参数改为 `Array` 后内部转强类型。

---

## 4. Task C.4 R41 等价性门禁验证结果（对比 R40 基线）

验收命令：
```bash
python tools/round41/run_r41_true_play_gate.py --target-scene=res://scenes/round41/r41_windbell_city.tscn --out-dir=deliverables/round41/r41_c4_equivalence --tasks=fixed_cams,e2e,perf --perf-runs=1 --pixel-diff-against=deliverables/round41/r40_baseline/fixed_cams --pixel-diff-max-mae=5.0
```

### 4.1 固定 8 机位渲染与像素等价性（`fixed_cams` + `pixel_diff`）

- 执行状态：`rc=0`，`elapsed=31.15s`，`script_errors=0`，`r39_gate_fail=0`，`saved_count=8/8`。
- 像素对比结果：`all_pass=true`（阈值 `<= 5.0%`），最差单机位 `worst_mean_abs_diff_pct = 1.8545%`：

| 机位 | R41 Draw Calls | Mean Abs Diff (%) | RMSE | Pass |
| --- | ---: | ---: | ---: | --- |
| `cam01_town_plaza.png` | 300 | 1.1095% | 7.3106 | true |
| `cam02_hero_npc_lineup.png` | 914 | 1.4669% | 9.5611 | true |
| `cam03_harbor_market.png` | 546 | 0.6813% | 5.0823 | true |
| `cam04_north_outskirts.png` | 282 | 1.0101% | 5.9591 | true |
| `cam05_east_road_camp.png` | 167 | 1.5542% | 7.7545 | true |
| `cam06_west_gate_mill.png` | 141 | 1.0400% | 7.2649 | true |
| `cam07_organ_stele_shot09.png` | 181 | 1.8545% | 11.0645 | true |
| `cam08_boss_clearing_shot10.png` | 104 | 1.5503% | 9.0396 | true |

### 4.2 端到端真机玩法闭环（`e2e`）

- 执行状态：`rc=0`，`elapsed=61.7s`，`script_errors=0`，`r39_gate_fail=0`，`all_pass=true`（见 [e2e_report.json](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round41/r41_c4_equivalence/e2e/e2e_report.json)）。
- 关键指标：
  - 古碑寻路与剧情推进：`nav_to_organ` 3 段路点全部 `reached=true`，`organ_dialogue_opened=true`，`organ_quest_updated=true`。
  - 第一章 Boss 实战：`boss_engaged=true`（`mon_siphon_golem`），耗时 `18.65s`（`arts_pressed=46, chains_pressed=8, guards_pressed=2, dodges_pressed=1`）胜利结束，`wind_seal_after_boss=1`，`wind_seal_banner_visible=true`。
  - 成长菜单 4 英雄装备图标：`all_heroes_equip_ok=true`（`aren/baron/lina/mia` 全部满足 `equip_slot_icon_count=8, gem_slot_icon_count=2, offscreen_count=0, tiny_label_count=0`）。
  - 绝招解锁与存读档持久化：`gale_flash_unlocked=true`，`clicked_equip_art=true`，`gale_flash_equipped=true`，`clicked_save=true`，`clicked_load=true`，`reload_persisted=true`（读档后 `wind_seal=1` 且 `aren_active_slots` 首槽保持 `art_aren_gale_flash`）。

### 4.3 性能基线对比（`perf_r41_run1` vs `perf_r40_run1`）

| 指标 | R40 基线（`perf_r40_summary.json`） | R41 拍平版（`r41_gate_summary_r41.json`） | 变化说明 |
| --- | --- | --- | --- |
| 脚本错误 / `[R39 GATE FAIL]` | `0` / `0` | `0` / `0` | 运行完全干净 |
| `avg_fps` | 89.1 | 80.6 | -8.5 fps（未达 90.0 硬门限，留待 Wave 4 优化） |
| `low_1pct_fps` | 55.2 | 57.2 | +2.0 fps（未达 60.0 硬门限，留待 Wave 4 优化） |
| `low_01pct_fps` | 51.9 | 45.6 | -6.3 fps（`r40_east_bandit_camp` 24.36ms 抖动导致） |
| `spikes_over_33ms` | 0 | 0 | 0 个 >33ms 帧卡顿 |
| `draw_calls_avg` | 772 | 611 | **-161**（-20.9%） |
| `draw_calls_max` | 2,649 | 2,377 | **-272**（-10.3%，仍高于 2,000 门限） |
| `dc_peak_pose` | `sb_s2_village_free3d`（`objects=3269, primitives=869334`） | `sb_s2_village_free3d`（`objects=3005, primitives=747154`） | 同峰值机位，R41 对象数 `-264`、三角面 `-122,180` |
| `perf.pass` | `false`（同未达 90fps / <=2000dc） | `false`（Wave 4 专项性能优化接手） | 等价迁移阶段已知非阻断项 |

- 各环节日志检查（`log_import_r41.txt`、`log_check_harness_r41.txt`、`log_fixed_cams_r41.txt`、`log_e2e_r41.txt`、`log_perf_r41_run1.txt`）：**`script_errors=0`、`parse_errors=0`、`r39_gate_fail=0`**。

---

---

---

---

---

---

---

---

## 5. Wave 4 全量改造后 57 文件门禁复核与交付清点

> 复核时间：2026-12-02 04:09 · 审计脚本：[build_r41_showcase_and_launcher.py](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/tools/round41/build_r41_showcase_and_launcher.py)

| 门禁指标 | 实测值 | 阈值 / 要求 | 结果 |
| --- | --- | --- | --- |
| `godot_project/core/` `.gd` 文件总数 | 57 个 | == 57 个 | PASS |
| 57 文件总代码行数 | 90,281 行 | 直接修改 `core/`，零继承叠加 | PASS |
| 单文件最大行数（`ch1_world_builder.gd`） | 2,490 行（超限 0 个） | 全部 `< 2,500` 行 | PASS |
| `extends R\d+` 跨代继承残留 | 0 处 | == 0 | PASS |
| `res://scripts/round*` 残留引用 | 0 处 | == 0 | PASS |
| `LXGWWenKaiGB-Medium.ttf` 字形覆盖 | 1534 个去重非 ASCII 字符，缺字 0 个 | == 0 缺字方框 | PASS |
| 一键启动器纯 ASCII + CRLF 校验 | [启动第四十一轮工程还债与画面专项.bat](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/启动第四十一轮工程还债与画面专项.bat) `--check` PASS | 纯 ASCII / CRLF / 可启动 | PASS |

