# 第十四轮验收报告：晨风镇 10 大建筑可进出精细体素室内系统

- **交付日期**：2026-11-21
- **执行路线**：在第十三轮 `112m × 104m` 十街区大晨风镇基础上，为 `10` 栋代表性建筑建设 **3/4 剖面微缩盒庭风格室内场景**；新增 `16` 类 `0.04m` 精细体素家具，采用 `InteriorStageRoot (0, -80, 0)` 同场景零卡顿隔离切换，完整保留 `[F9]` 灰雪、`[Tab]` 小地图与全部剧情/角色数值。
- **暂缓事项**：体素人物近景微调与新战斗形式留待用户玩测完本轮室外+室内完整版后商定。

---

## 一、新增 16 类室内家具与全库资产清点

依据 [voxel_manifest.json](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/assets/voxel_r11/voxel_manifest.json) 与 `python tools/voxel_r11/audit_voxel_assets.py --skip-render` 实测：

- **全库合规**：共 **`63` 项（`63/63 PASS`）** —— 含 `20` 栋建筑（`1,447,190` tris）+ `19` 类室外道具（`248,820` tris）+ **`16` 类室内家具（`83,024` tris / `366,251` voxels）** = **`55` 项清单资产（`1,779,034` tris / `17,413,975` voxels）**，外加 `8` 个角色与怪物 `.glb`。
- **Worker A（`38,158` tris / `219,821` vox，[build_interior_props_a.py](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/tools/voxel_r11/build_interior_props_a.py)）**：`int_hearth_fireplace_vox`（暖石壁炉，6,986 tris）、`int_tavern_bar_vox`（橡木吧台，5,902 tris）、`int_bakery_oven_vox`（拱顶面包烤炉，10,318 tris）、`int_display_counter_vox`（面包陈列柜，3,314 tris）、`int_alchemy_shelf_vox`（魔药与药草架，4,258 tris）、`int_wooden_bed_vox`（单人床，1,604 tris）、`int_bookshelf_vox`（精装书架，4,234 tris）、`int_study_desk_vox`（书桌与烛台，1,542 tris）。
- **Worker B（`44,866` tris / `146,430` vox，[build_interior_props_b.py](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/tools/voxel_r11/build_interior_props_b.py)）**：`int_forge_hearth_anvil_vox`（锻炉风箱铁砧，9,592 tris）、`int_weapon_rack_vox`（兵器盾牌架，3,898 tris）、`int_quest_board_vox`（行会委托告示板，2,970 tris）、`int_chapel_altar_vox`（风铃圣坛烛台，5,126 tris）、`int_chapel_pew_vox`（橡木长椅，3,196 tris）、`int_tactical_table_vox`（晨风镇战术沙盘桌，3,044 tris）、`int_millstone_gear_vox`（双石磨盘齿轮机，8,724 tris）、`int_grain_sacks_crates_vox`（麦袋木桶货箱堆，8,316 tris）。

---

## 二、10 间微缩盒庭室内、门口联动与隔离切换架构

- **10 处室外门口与优先级（[voxel_town_builder.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/scripts/voxel_r11/voxel_town_builder.gd)）**：在老酒馆、霍克铁匠铺、水畔磨坊谷仓、米娅面包杂货铺、药草杂货铺、冒险者行会大厅、风铃礼拜堂、东北高台镇长官邸、北门卫戍兵营及林荫巷民居门口均铺设暖金门槛垫（露出建筑碰撞体外），[morningwind_plaza_voxel_controller.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/scripts/voxel_r11/morningwind_plaza_voxel_controller.gd) 严格保持 **NPC 对话 > 进出门口 > 路牌** 交互优先级，确保米娅 `(21.8, 0, 16.0)` 对话不与面包铺门口冲突。
- **同场景隔离切换（`InteriorStageRoot @ y = -80m`）**：进屋触发约 `0.16s` 暖色淡入淡出，禁用并隐藏室外 `TownRoot`、切至 [voxel_environment_rig.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/scripts/voxel_r11/voxel_environment_rig.gd) 的 `set_interior_mode()`（`Color("#1A1614")` 盒庭深底色、近距阴影 `28m / 2 splits`、关远雾与室外灰雪花粉、点亮壁炉/锻炉/烤炉动态橙光与上升火星）并临时隐藏 [town_minimap_overlay.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/scripts/voxel_r11/town_minimap_overlay.gd)；出门无缝恢复室外坐标、灰雪停风与小地图显隐偏好。
- **10 间差异化盒庭设计（[voxel_interior_builder.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/scripts/voxel_r11/voxel_interior_builder.gd)）**：全部采用 Godot 4 顺时针 CW 绕序与共享材质（零 `.duplicate()`），北/西高墙 + 东矮墙 + 南 `0.36m` 剖面檐 + 发光出口垫，全套配备 **29 处 `[E/空格]` 羊皮纸风物调查点**。

---

## 三、全链实测数据与视觉审片

### 1. 1920×1080 VSync OFF 实机 E2E（`@r14-qa-verifier` 于最终修复后执行）

来自 [qa_metrics.json](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round14_voxel_interiors/qa_metrics.json)（总耗时 `143.45s`）：

| 验证项目 | 实测结果 | 状态 |
| :--- | :--- | :--- |
| `overall_status` / `errors` | `PASS` / `[]`（`0` errors） | PASS |
| 室外 10 处门口可达与提示 | `10/10` 实走可达（距门 `0.099m~0.219m`），`[E/空格] 进入 · <建筑名>` 全部正常 | PASS |
| 10 间室内遍历与地面碰撞 | `10/10` 全部 `entered_ok=true`, `grounded_ok=true`（`on_floor_ratio=0.999`, `max_y_drift_m=0.0`），调查弹窗 `[E]` 开关正常，出门 `return_pos_err_m = 0.0m` | PASS |
| 10 间室内帧率与 DrawCalls | 10 间室内 **平均 `245.2 FPS`（最低 `109.5`）**，**DrawCalls `42~53`**（均远低 `200` 上限） | PASS |
| 跨切状态保留（`[F9]` 灰雪 & `[Tab]`） | 带 `[F9]` 进出室内：室内零灰雪污染，出屋仍保持灰雪与 `5` 座风车 `0.0°` 停转、恢复小地图显隐 | PASS |
| 室外 2.5s 奔跑与米娅优先级回归 | 室外 **`avg 109.0 / min 94.6 FPS`**、**`DrawCalls 219`**、`cam_jitter_ok=true`；米娅处与重叠点优先触发 `P0_S02` 至 `p0_s02_north_gate` | PASS |

### 2. 协调者最终复跑与逐张审片

- **命令行静态核验**：`启动序章游戏.bat --check` & `启动体素版验证.bat --check` 均 `BAT_OK`；`python tools/dialogue/lint_dialogue.py` PASS（0 错误 / 1327 行）；`python tools/verify_prologue_glyphs.py` PASS（1083 字 0 缺字）；R14 全部 11 个新建/修改脚本 `745` 个非 ASCII 字符在 `LXGWWenKaiGB-Regular.ttf` 中 `missing_glyphs=0`；`python tools/voxel_r11/audit_voxel_assets.py --skip-render` `63/63 PASS`；`godot_process_count=0`。
- **视觉把关**：协调者亲自 `read_file` 审查两份家具 Blender 审图拼图（`r14_furniture_a_audit.png`、`r14_furniture_b_audit.png`）、全部 12 张 1080p 实机截图（`01`~`12`）与 [interiors_showcase.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round14_voxel_interiors/interiors_showcase.png)：确认已彻底消除首轮 QA 发现的东矮墙端柱共面 Z-fighting 与高墙 `0.03m` 浅色细缝，10 间室内木石暖色调、家具落地、炉火光影、调查弹窗与室外 `[F9]`/`[E]` 提示均清晰无瑕疵。

---

## 四、交付物链接

- 12 格全套室内实机总览图：[interiors_showcase.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round14_voxel_interiors/interiors_showcase.png)
- 16 类室内家具 Blender 审图：[r14_furniture_a_audit.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round14_voxel_interiors/r14_furniture_a_audit.png) | [r14_furniture_b_audit.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round14_voxel_interiors/r14_furniture_b_audit.png)
- E2E 指标 JSON：[qa_metrics.json](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round14_voxel_interiors/qa_metrics.json)
- 全部交付目录：[deliverables/round14_voxel_interiors](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round14_voxel_interiors)
- 一键启动游戏：[启动序章游戏.bat](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/启动序章游戏.bat)
- 第 13 轮全量备份：[backups/pre_round14_voxel_interiors_backup](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/backups/pre_round14_voxel_interiors_backup)
