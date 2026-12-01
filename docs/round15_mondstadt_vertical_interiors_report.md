# 第十五轮验收报告：蒙德式四级立体山城布局与 14 间双层建筑特色室内

- **交付日期**：2026-11-21
- **核心痛点回应**：
  1. **解决室内不够精细、缺少建筑特色**：打造 **`14` 间高密度差异化建筑室内**（含 **7 间真·双层可登楼夹层 + `granary_mill` `+1.40m` 平台** = 8 处实走爬梯高台），新增 `12` 类专属建筑道具（铁艺蜡烛吊灯、双层酒桶架、亮银骑士板甲、青铜冒泡炼金坩埚+星象仪、金色巨型管风琴、烘焙蛋糕长桌、温室悬花架、雕花哥特石柱、实时咬合自转齿轮、落地大摆钟、餐具碗橱、行会双旗接待台），配合圣堂斜射金色圣光柱、木梁踢脚线与实时机械齿轮转动。
  2. **解决缺少垂直高度与建筑层数感**：借鉴《原神》蒙德城依山逐级抬升空间构架，以原创风铃主题重构晨风镇为 **`0.00m -> +2.40m -> +3.60m / +5.20m -> +6.40m` 四级阶梯山城**，上城大圣堂尖顶直达 **`+18.80m`**（相对南门高差近 `19m`），西城水渠新增高山跌水支槽与 3 级叠水瀑布堰口。
  3. **解决不可进入空屋过多、代表建筑偏少**：将不可入内的空民居大幅削减至仅外围点缀，新增 **4 座宏伟地标**，全镇仅约 `30` 栋建筑即开放 **`16` 处暖金可进出门**（覆盖全部 12 栋核心地标 + 4 栋民居，映射至 `14` 间特色室内，可入室建筑占比过半）；同时保持原剧本对白与角色数值零改动。

---

## 一、新增 4 座宏伟地标与 12 类建筑专属道具

依据 [voxel_manifest.json](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/assets/voxel_r11/voxel_manifest.json) 与 `python tools/voxel_r11/audit_voxel_assets.py --skip-render` 实测：

- **全库资产合规**：共 **`79` 项（`79/79 PASS`）** —— 清单内 `71` 项（`24` 栋建筑 `1,988,822` tris + `19` 类室外道具 `248,820` tris + **`28` 类室内家具 `187,320` tris** = `2,424,962` tris / `29,057,971` voxels）+ `8` 个角色/怪物 `.glb`。
- **新增 4 座蒙德风地标（[build_town_r15_monuments.py](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/tools/voxel_r11/build_town_r15_monuments.py)，总计 `541,632` tris）**：
  - `grand_cathedral_vox`（晨风大圣堂，`237,370` tris，尺寸 `10.76 × 13.60 × 8.92m`）：哥特双尖塔、彩色玫瑰花窗、飞扶壁与后半圆圣坛耳室。
  - `windbell_monument_vox`（风铃守望纪念碑，`34,800` tris，尺寸 `5.12 × 8.80 × 5.12m`）：原创鎏金风铃拱环与展翼守望石碑（无抄袭人物神像）。
  - `knights_library_hq_vox`（晨风骑士团与大图书馆，`164,132` tris，尺寸 `10.24 × 8.00 × 5.72m`）：三拱门廊、双翼高挑书窗与铜玻采光穹顶。
  - `alchemy_observatory_vox`（炼金工坊与星象塔，`105,330` tris，尺寸 `5.60 × 9.60 × 4.56m`）：圆柱石塔、观星木廊望远镜与顶冠鎏金浑天星象仪。
- **新增 12 类建筑专属室内道具（`104,296` tris，[build_interior_r15_props_a.py](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/tools/voxel_r11/build_interior_r15_props_a.py) & [build_interior_r15_props_b.py](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/tools/voxel_r11/build_interior_r15_props_b.py)）**：`int_chandelier_vox`, `int_wine_rack_casks_vox`, `int_armor_stand_vox`, `int_alchemy_cauldron_orrery_vox`, `int_pipe_organ_vox`, `int_pastry_table_vox`, `int_herb_drying_planter_vox`, `int_stone_pillar_arch_vox`, `int_clockwork_gear_vox`（中心轴对称可实转）, `int_grandfather_clock_vox`, `int_kitchen_hutch_vox`, `int_guild_counter_vox`。

---

## 二、蒙德式 4 级山城与 14 间双层室内实机 E2E 指标

来自 [qa_metrics.json](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round15_mondstadt_town/qa_metrics.json)（1920×1080 VSync OFF，耗时 `319.25s`，`@r15-qa-verifier` 于代码定稿后实测）：

| 验证项 | 实测结果 | 状态 |
| :--- | :--- | :--- |
| `overall_status` / `errors` | `PASS` / `[]`（`0` errors） | PASS |
| **4 级山城阶梯实走攀登** | 南门 `0.0m` -> 中城 `2.40m`（莫里斯退步 `1.063->1.463m`）-> 圣堂圣台 **`5.199m`** -> 主风车峰 **`6.399m`**（全层 `on_floor=true`）；西丘 `3.60m`、东西翼 `2.40m`、3 跨渠桥（`0.483 / 0.483 / 0.480m`）与西城叠水瀑布全部畅通 | PASS |
| **室外奔跑与机关回归** | 2.5s 奔跑 **`avg 127.4 / min 94.3 FPS`**、**`DrawCalls 257`**、`cam_jitter_ok=true`；5 风车（`16.28°/0.45s`）+ 2 水车（`17.18°/0.45s`）运转及 `[F9]` 全停 `0.0°`；`13/13` 街区地名牌、`[Tab]` 地形分层小地图、米娅 `(21.8,0,26)` 优先对话与 `cg_p0_01_mia_charm`、`P0_S02` 入麦田 `z=-74.7m` 全过 | PASS |
| **16 处室外门口可达性** | `16/16` 门口全部可达（距门 `0.084m~0.222m`），`[E/空格] 进入 · <建筑名>` 提示清晰无冲突 | PASS |
| **14 间室内性能与碰撞** | `14/14` 室内 **`平均 252.4 / 最低 66.7 FPS`**、**最大 `DrawCalls 67`**、`grounded_ok=true`（`on_floor_ratio=0.999`）、调查弹窗与 `0.0m` 误差出屋全过 | PASS |
| **8 间爬梯登楼 + 室内齿轮实转** | 大圣堂（`2.802m`）、图书馆（`2.799m`）、钟楼（`2.799m`）、酒馆（`2.601m`）、行会（`2.601m`）、官邸（`2.601m`）、书香民居（`2.199m`）、磨坊平台（`1.401m`）8 处全部 `on_floor=true` 登顶；`0.5s` 齿轮实转：钟楼 2 枚反向各 `12.06°`、磨坊 1 枚 `12.06°` | PASS |
| **`[F9]` 灰雪跨切保留** | 携带灰雪进出室内零室外粒子污染，出屋后 `5` 座风车仍维持 `0.0°` 停转与小地图偏好 | PASS |

### 协调者最终复跑与逐张审片
- `启动序章游戏.bat --check` & `启动体素版验证.bat --check` 均 `BAT_OK`；`python tools/dialogue/lint_dialogue.py` PASS（0 错误 / 1327 行）；`python tools/verify_prologue_glyphs.py` PASS（1083 字 0 缺字）；R15 全部 `12` 个新增/改动脚本 `891` 非 ASCII 字符在 `LXGWWenKaiGB-Regular.ttf` 中 `missing_glyphs=0`；`python tools/voxel_r11/audit_voxel_assets.py --skip-render` `79/79 PASS`；`godot_process_count=0`。
- 协调者 `read_file` 审查了 3 张 Blender 审图（`r15_monuments_audit.png`, `r15_int_props_a_audit.png`, `r15_int_props_b_audit.png`）、双总览拼图及重点 1080p 室外与二楼室内截图，立体高差、大圣堂/纪念碑/星象塔轮廓、圣堂双层管风琴与圣光柱、图书馆 U 型二楼、钟楼双齿轮与水渠叠水瀑布效果清晰真实无破面；仅轻量注记地形分层小地图内 `纪念碑` 三字微压中城壁阶梯细线，属 UI 微间距注记，不影响辨识。

---

## 三、交付物链接

- 室外蒙德式 4 级立体山城总览：[mondstadt_town_verticality_showcase.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round15_mondstadt_town/mondstadt_town_verticality_showcase.png)
- 14 间双层精细建筑室内总览：[upgraded_interiors_showcase.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round15_mondstadt_town/upgraded_interiors_showcase.png)
- 新增地标与室内道具 Blender 审图：[r15_monuments_audit.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round15_mondstadt_town/r15_monuments_audit.png) | [r15_int_props_a_audit.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round15_mondstadt_town/r15_int_props_a_audit.png) | [r15_int_props_b_audit.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round15_mondstadt_town/r15_int_props_b_audit.png)
- E2E 指标 JSON：[qa_metrics.json](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round15_mondstadt_town/qa_metrics.json)
- 全部交付目录：[deliverables/round15_mondstadt_town](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round15_mondstadt_town)
- 一键启动游戏：[启动序章游戏.bat](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/启动序章游戏.bat)
- 第 14 轮全量备份：[backups/pre_round15_mondstadt_vertical_interiors_backup](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/backups/pre_round15_mondstadt_vertical_interiors_backup)
