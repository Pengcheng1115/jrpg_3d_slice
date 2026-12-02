# R41 废弃资源审计与归档报告

## 1. 审计范围与判定规则
- 扫描目标：`godot_project/assets/` 下全部 **39** 个一级子目录（一级散文件：0 个）。
- 扫描源码与配置：**307** 个活跃/R24+ 文件（覆盖 `scenes/round24*..round40*`、`scripts/round24*..round40*`、`scripts/autoload/`、`data/round*`、`shaders/`、`resources/`、`project.godot`、`default_bus_layout.tres`）。
- **硬性零破坏规则**：仅当目录在全部上述文件中**引用计数严格为 0**（含文件名交叉复核无引用）时才归档移出至项目外 `C:\Users\82362\.gemini\antigravity\scratch\archive_assets\jrpg_3d_slice\<dir>`；只要存在 `>= 1` 次引用（例如 `scripts/round24_grand/` 或 `data/round21..24/` 仍引用的 `voxel_r11`、`round20_*`、`round21_expanded`、`round22_*`、`round23_seamless`）一律原样保留，确保旧轮次启动器零回归。

## 2. 汇总统计
- 保留目录数：**27** 个（共 **859.53 MB**）
- 归档目录数：**12** 个（共回收 **789.84 MB**）

## 3. 全量目录逐项清单

| 目录 (`godot_project/assets/<dir>`) | 文件数 | 体积 (MB) | 引用文件数 | 处理状态 | 保留示例引用 / 归档目标路径 |
| :--- | ---: | ---: | ---: | :---: | :--- |
| `ai_v2` | 16 | 5.85 | 0 | 已归档 | `C:\Users\82362\.gemini\antigravity\scratch\archive_assets\jrpg_3d_slice\ai_v2` |
| `anims_round6` | 2 | 1.07 | 0 | 已归档 | `C:\Users\82362\.gemini\antigravity\scratch\archive_assets\jrpg_3d_slice\anims_round6` |
| `audio` | 106 | 96.63 | 2 | 保留 | `scripts/autoload/audio_manager.gd` |
| `backgrounds` | 16 | 30.02 | 0 | 已归档 | `C:\Users\82362\.gemini\antigravity\scratch\archive_assets\jrpg_3d_slice\backgrounds` |
| `cg` | 12 | 14.16 | 0 | 已归档 | `C:\Users\82362\.gemini\antigravity\scratch\archive_assets\jrpg_3d_slice\cg` |
| `chars_v2` | 34 | 28.32 | 0 | 已归档 | `C:\Users\82362\.gemini\antigravity\scratch\archive_assets\jrpg_3d_slice\chars_v2` |
| `chars_v3` | 36 | 52.41 | 0 | 已归档 | `C:\Users\82362\.gemini\antigravity\scratch\archive_assets\jrpg_3d_slice\chars_v3` |
| `fonts` | 16 | 72.76 | 9 | 保留 | `data/round35/r35_ui_theme_tokens.json` |
| `kaykit_library` | 2322 | 48.26 | 0 | 已归档 | `C:\Users\82362\.gemini\antigravity\scratch\archive_assets\jrpg_3d_slice\kaykit_library` |
| `models` | 94 | 18.98 | 1 | 保留 | `scripts/autoload/game_state.gd` |
| `monsters_v2` | 12 | 8.58 | 0 | 已归档 | `C:\Users\82362\.gemini\antigravity\scratch\archive_assets\jrpg_3d_slice\monsters_v2` |
| `monsters_v3` | 28 | 43.33 | 0 | 已归档 | `C:\Users\82362\.gemini\antigravity\scratch\archive_assets\jrpg_3d_slice\monsters_v3` |
| `pack_compare` | 378 | 516.61 | 0 | 已归档 | `C:\Users\82362\.gemini\antigravity\scratch\archive_assets\jrpg_3d_slice\pack_compare` |
| `plan_a_2d` | 49 | 30.14 | 0 | 已归档 | `C:\Users\82362\.gemini\antigravity\scratch\archive_assets\jrpg_3d_slice\plan_a_2d` |
| `portraits` | 74 | 11.26 | 3 | 保留 | `scripts/round24_grand/r24_ui_style_a_hud.gd` |
| `round20_stage2` | 31 | 19.13 | 3 | 保留 | `scripts/round24_grand/r24_player_traversal_controller.gd` |
| `round20_stage25` | 73 | 53.36 | 5 | 保留 | `scripts/round24_grand/r24_layout_helpers.gd` |
| `round20_stage3` | 32 | 53.82 | 1 | 保留 | `scripts/round24_grand/r24_plaza_and_horizon_builder.gd` |
| `round21_expanded` | 60 | 130.60 | 1 | 保留 | `data/round21/layout_spec_r21.json` |
| `round22_polish` | 100 | 56.94 | 4 | 保留 | `scripts/round24_grand/r24_layout_helpers.gd` |
| `round22_ui` | 26 | 0.45 | 1 | 保留 | `scripts/round24_grand/r24_ui_style_a_hud.gd` |
| `round23_seamless` | 155 | 17.51 | 2 | 保留 | `data/round23/hollow_geometry_spec.json` |
| `round24_grand` | 80 | 15.82 | 2 | 保留 | `data/round24/hollow_geometry_spec_r24.json` |
| `round25_hd2d_xc2` | 240 | 1.98 | 11 | 保留 | `data/round25/r25_contract.json` |
| `round26_hd2d_full` | 48 | 0.43 | 7 | 保留 | `data/round26/r26_city_contract.json` |
| `round27_nextgen` | 243 | 3.08 | 3 | 保留 | `data/round28/r28_city_contract.json` |
| `round28_expanded_city` | 89 | 2.79 | 6 | 保留 | `data/round28/r28_city_contract.json` |
| `round32_seamless_xc2` | 6 | 0.25 | 4 | 保留 | `scripts/round32_seamless_xc2/r32_materials.gd` |
| `round33_craft_relief` | 36 | 0.49 | 1 | 保留 | `scripts/round33_craft_relief/r33_materials.gd` |
| `round34_harbor_outskirts` | 8 | 0.09 | 5 | 保留 | `scripts/round34_harbor_outskirts/r34_materials.gd` |
| `round35_xc_systems` | 190 | 0.48 | 6 | 保留 | `scripts/round35_xc_systems/r35_materials.gd` |
| `round36_battle_cinema` | 63 | 39.26 | 8 | 保留 | `scripts/round36_battle_cinema/r36_combat_vfx.gd` |
| `round37_emerald_highlands` | 6 | 0.14 | 3 | 保留 | `scripts/round37_emerald_highlands/r37_highlands_monster_manager.gd` |
| `round38_heroes` | 16 | 2.19 | 4 | 保留 | `scripts/round38_polish/r38_materials.gd` |
| `round38_south_bay` | 8 | 0.29 | 2 | 保留 | `scripts/round38_polish/r38_materials.gd` |
| `round40_polish_ch1` | 32 | 0.87 | 6 | 保留 | `scripts/round40_polish_ch1/r40_combat_engine.gd` |
| `textures` | 52 | 11.11 | 0 | 已归档 | `C:\Users\82362\.gemini\antigravity\scratch\archive_assets\jrpg_3d_slice\textures` |
| `ui_round5` | 113 | 4.97 | 2 | 保留 | `scripts/autoload/game_state.gd` |
| `voxel_r11` | 441 | 254.97 | 5 | 保留 | `scripts/round24_grand/r24_harbor_lower_builder.gd` |

## 4. 说明与备注
- `voxel_r11` (254.97 MB)、`round20_stage2/25/3`、`round21_expanded` (130.60 MB)、`round22_polish/ui`、`round23_seamless` 在 `scripts/round24_grand/`、`data/round21/`、`data/round23/`、`data/round24/` 及归档前 `project.godot` 中存在直接引用，按规则严格保留，确保 R24–R40 所有历史启动器均可正常运行。
- 已归档的 12 个目录已同步加入 `.gitignore` 并移至仓库外，因此 `git diff --stat r40-baseline` 保持零污染。
