# `.agents/rules/windbell_hamlet.md` 第 1、2 节更新前后对照表（R41）

> 本对照表在修改 `.agents/rules/windbell_hamlet.md` 前输出，记录从早期第 5/9 轮过时规则同步至 R40–R41 真实工程架构与美术/UI 现状的逐条变更。第 0、3、4、5、6 节完整保留不变。

## 逐条变更对照表

| 条目 | 更新前（过时内容） | 更新后（真实架构与 R41 永久规则） | 变更依据 |
| :--- | :--- | :--- | :--- |
| 第 1 节标题 | `## 1. 玩法、数值与台词红线（美术与 UI 轮次不可更改）` | `## 1. 玩法、数值、台词与工程架构红线` | 纳入 R41 永久架构约束（禁止再按轮次叠继承链） |
| 战斗与数值基线 | 锁定早期回合制 `battle_controller.gd` / `game_state.gd`（MP、行动条速度排序、100% 共享极限槽、右方/左方固定站位） | 明确当前主线为 **R35+ 实时动作战技与模块化 8 槽位养成/任务架构**（`CombatEngine` + `RPGState`，`300` 协奏槽、风鸣接技、`[Space]` 闪避、三段破衡连击、`weapon/offhand/head/body/hands/feet/acc1/acc2` 8 装备槽、晶石槽、脱战自动回复、7 域传世路碑传送与 v1/v2/v3 存档兼容）；禁止未做数值评审擅自破坏核心战斗倍率与存档兼容 | `r35_combat_engine.gd`、`r35_rpg_state.gd`、`r40_combat_engine.gd`、`r40_rpg_state.gd`、`r40_rpg_database.json`；旧 `battle_controller.gd` 已退役 |
| 城镇剧情台词锁定 | 莫里斯 `[1,0,2,1]` 与米娅 `[1,0,2,3]` 共 8 句保留；写为“FF9 式头顶气泡 + 2D 表情头像，保持固定机位（禁止 3D 推近特写）” | 保留莫里斯（`LOCKED_MORRIS_EXPRS = [1,0,2,1]`）与米娅（`LOCKED_MIA_EXPRS = [1,0,2,3]`）共 8 句原中文台词逐字不动；说明现行对话采用 **2D 表情立绘 + 底部对话框（单通道 `physical_keycode` 防抖）**，保持平稳跟随机位（禁止 3D 推近特写） | `r26_interaction_manager.gd`、`r40_interaction_manager.gd`、`r40_ui_hud.gd` |
| 工程架构永久规则（新增） | 无（历史各轮持续 `extends RXX...` 叠继承链，并复制 `backups/`） | **新增永久红线**：**以后新功能与修复直接修改 `godot_project/core/`，严禁再按轮次叠继承链；旧 `round25_*` ~ `round40_*` 永久冻结只读。** 备份一律使用 Git 分支与 `tag`，严禁再复制 `backups/` 目录 | `给Antigravity_第四十一轮交接.md` 第 3、5 节；`r40-baseline` Git 基线已建立 |
| 角色/怪物/世界渲染基线（第 2 节第 1 条） | “全员 3D 模型 v3：仅加载 `chars_v3/v3_*_ai.glb` 与 `monsters_v3/v3_*_ai.glb`……城镇采用第九轮 `morningwind_town_3d_builder.gd` + `[V]` 切 1A/1B + 战斗远景 `2560x1440`” | 更新为当前真实管线：**HD-2D `128x128` 单元格 Mip-0 精灵表**（`6x4` / `8x4`、`filter_nearest`、`r39_hd2d_sprite.gdshader` 2.5D 法线浮雕与 `BattleSpriteActor`，按 `1.56m–1.80m` 实高与 Boss 缩放校准 `world_pixel_size_m`）+ **多层级立体晨风镇与无缝大陆大地图**（海港/崖壁/主城/北郊/翡翠高地/南湾群岛/东境商道/西境古磨坊，保留 `ff9_cloud_sky.gdshader` / `ff9_water.gdshader` 与平滑跟随 3D 相机）；严禁回退已归档的 `chars_v3` glb / `chars_v2` / `monsters_v2` / `monsters_v3` / KayKit 旧模型 | `r40_materials.gd`、`r40_battle_sprite_actor.gd`、`r40_interaction_manager.gd`、`r39_hd2d_sprite.gdshader`；`chars_v3` 等 0 引用目录已在 R41 归档至仓库外 |
| UI 主题与字体基线（第 2 节第 2 条） | “第五轮 UI 主题锁定：方案 A（晨风羊皮手账）`windbell_parchment_theme.tres`” | 更新为当前真实现状：**当前运行期采用明亮地中海基调（晴空海风琉璃 `R35UITheme` / `R38UITheme` `design_B_bright`，最小字号 `>= 14px`、方形稀有度框），已废止第五轮羊皮手账锁死；正待 R41 两版奇幻质感原创 UI 设计稿审定换皮**；保留可商用开源字体 `霞鹜文楷 GB`（SIL OFL-1.1）+ `Bitter`（`tnum` 等宽）+ `马善政毛笔楷书` 与随包 `CC0` 音效清单要求 | `r35_ui_theme.gd`、`r38_ui_theme.gd`、`r40_town_services_ui.gd`、`r40_growth_menu_ui.gd`、`给Antigravity_第四十一轮交接.md` 第 7 节 |
| 第 0、3、4、5、6 节 | 原文保留 | **原封不动保留**（第 3 节中早期的 `verify-3d-scenes` / `benchmark` / `auto-demo` 等旧指令为 R9 遗留表述，本轮按要求暂不动原文，后续可在 R41/R42 验收体系切换完成后再统一修订第 3 节） | 任务 A 第 6 步约束 |
