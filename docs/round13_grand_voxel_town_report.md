# 第十三轮验收报告：城镇规模精细体素「晨风镇 (T1)」（112m × 104m 环城十街区）

- **交付日期**：2026-11-21
- **执行路线**：响应用户「还是太小了，扩大一点，要达到城镇的规模」要求，在第 12 轮（`56m × 53m`）基础上将城内面积扩建至约 4 倍（**`112m × 104m`** 环城内区 + 南郊迎宾道 + 城北麦田风车谷地），统一 `VOXEL_SIZE_M = 0.04m` 与 56 色固定调色板（`palette_v5.json` / `max_srgb <= 230`），保持全部原剧情对白与角色基础数值零改动。
- **暂缓事项**：体素人物近景微调与新战斗形式留待用户亲自进游戏逛大城镇后再定。

---

## 一、新增体素建筑与全量资产清点

依据 [voxel_manifest.json](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/assets/voxel_r11/voxel_manifest.json) 与 `python tools/voxel_r11/audit_voxel_assets.py --skip-render` 实测：

- **全量资产合规**：共 **`47` 项（47/47 PASS）** —— 含 **`20` 栋建筑（`1,447,190` tris）+ `19` 类道具（`248,820` tris）= `39` 项建具（`1,696,010` tris / `17,047,724` voxels）**，另加 `8` 个角色与怪物 `.glb`。
- **第 13 轮新增 6 栋地标/联排建筑**：
  - `clock_tower_vox`（晨风镇风铃钟楼，`94,900` tris，`1,327,478` vox，尺寸 `4.12 × 10.40 × 4.12m`，[build_town_r13_landmarks_a.py](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/tools/voxel_r11/build_town_r13_landmarks_a.py)）
  - `windbell_chapel_vox`（风铃礼拜堂，`148,378` tris，`1,748,330` vox，尺寸 `7.52 × 7.80 × 5.12m`）
  - `guild_hall_vox`（晨风冒险者行会大厅，`187,904` tris，`1,803,702` vox，尺寸 `7.92 × 5.80 × 4.92m`）
  - `garrison_barracks_vox`（北门卫戍兵营，`63,678` tris，`1,254,720` vox，尺寸 `7.52 × 4.80 × 4.56m`，[build_town_r13_landmarks_b.py](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/tools/voxel_r11/build_town_r13_landmarks_b.py)）
  - `granary_mill_vox`（水畔磨坊与谷仓，`91,388` tris，`1,131,878` vox，尺寸 `6.24 × 5.40 × 4.04m`，含 `+X` 侧水车连轴 `axle_wall_pos`）
  - `townhouse_tall_vox`（三层窄面欧式联排民居，`51,060` tris，`1,155,744` vox，尺寸 `4.40 × 6.40 × 3.48m`，专为 MultiMesh 成排复用控制面数）

---

## 二、10 大街区规划与高性能空间分块架构

- **空间规模与建筑数量（[voxel_town_builder.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/scripts/voxel_r11/voxel_town_builder.gd)）**：
  - 实置 **`60` 栋建筑**（含联排住宅区、四大城角+四边中段共 `8` 座箭楼 `corner_watchtower_vox` 与南北水门洞环城石墙）。
  - 贯城水渠（`X = -20.0`，宽 `4.0m`）从南水门贯穿至北水门，架设 **`3` 座跨渠石拱桥**（`z=+24 / 0 / -24`）与 **`2` 座联动旋转水车**（分别连轴霍克铁匠铺与水畔磨坊谷仓）。
  - **10 大命名街区**：`南门迎宾大道`、`西南老酒馆`、`西城铁匠水渠`、`西北民居林荫巷`、`中央风铃钟楼广场`（中心喷泉 + `10.4m` 风铃钟楼 + 莫里斯）、`东南商业街与行会`（面包杂货铺 + 药草铺 + 行会大厅 + 米娅，米娅机位前方已清出无遮挡）、`东城风铃礼拜堂`、`东北上城高台`（`+2.00m` = 50 级石阶 + 镇长官邸 + 主风车 #1）、`北门卫戍广场`（卫戍兵营 + 巴隆与莉娜）+ `镇北麦田牧道`（沙土牧道 + 金黄麦田 + 4 座坡地风车 #2~#5 + 路牌，穿过北门保持自由漫步不强跳旧战斗）。
- **高性能合批与分级阴影（[voxel_environment_rig.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/scripts/voxel_r11/voxel_environment_rig.gd)）**：
  - 保持全局唯一共享 `StandardMaterial3D`（零 `.duplicate()`）；高频建具按 **`42m × 42m` 空间网格切分为 `143` 个 `MultiMeshInstance3D` 分块**以启用视锥自动剔除，其中地面铺砖/麦田/草簇/花桶/木栅栏/石护栏（`61` 块）与草坪沙地批次关闭投射阴影（`SHADOW_CASTING_SETTING_OFF`），建筑/城墙/树木/风车/角色保留投射阴影。
  - 3/4 游玩模式使用 `SHADOW_PARALLEL_2_SPLITS (76m)`、`[V]` 鸟瞰模式动态切换为 `SHADOW_PARALLEL_4_SPLITS (240m)`，粒子发射盒同步扩大覆盖全城。
  - 步行/奔跑速度调整为 `4.4 / 8.4 m/s`，[town_minimap_overlay.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/scripts/voxel_r11/town_minimap_overlay.gd) 映射全镇 `X∈[-62,+62], Z∈[-94,+66]`。

---

## 三、全链实测结果与视觉把关

### 1. 1920×1080 VSync OFF 实机 E2E（`@town / r13-qa-verifier` 于代码定稿后执行）

来自 [qa_metrics.json](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round13_grand_voxel_town/qa_metrics.json)（生成时间 `16:09:16`，耗时 `89.96s`）：

| 验证项 | 实测结果 | 状态 |
| :--- | :--- | :--- |
| `overall_status` / `errors` | `PASS` / `[]`（`0` errors） | PASS |
| 2.5s 奔跑性能（`town_fps_2_5s`） | **`min=94.8 / avg=112.9 / max=141.7 FPS`**，**`draw_calls=221`**，`grounded_ok=true`，`cam_jitter_ok=true` | PASS |
| 5 座风车 + 2 座水车动态旋转 | 0.45s 实测 5 座风车各转 `16.46°`，2 座水车各转 `17.38°`；艾伦 4 轨动画 18 tracks 无未解析轨 | PASS |
| 3 座跨渠石拱桥实走 | 南酒馆桥（`z=24.0`, `peak=0.48m`）、中央集市桥（`z=0.0`, `peak=0.486m`）、北磨坊桥（`z=-24.0`, `peak=0.486m`）全部 `crest_on_floor=true` 且落岸 `0.0m` | PASS |
| 东北 `+2.00m` 高台攀登与下行 | 登顶 `terrace_top_y_m=2.001m`（`is_on_floor=true`），西阶梯顺畅下台回 `0.0m` | PASS |
| 穿过北门至城北麦田谷地 | 完成 `P0_S02` 后穿过北门实走至 `z=-74.388m`，路牌提示触发、留在自由漫步 | PASS |
| 10 区地名 / 对白 / CG / 小地图 | `zone_plaques_count=10/10`；莫里斯 `0.883->1.442m`、米娅 `0.904->1.445m`；气泡重叠/出界 `0`；`cg_p0_01_mia_charm` 已验；缺头像 `0`；`[Tab]` 切换正常 | PASS |
| `[V]` 鸟瞰与 `[F9]` 风停灰雪（等 4.2s） | 全镇 5 座风车与 2 座水车速度均归零 **`0.0 deg/s`**，后续 0.45s 漂移 **`0.0°`** | PASS |

### 2. 协调者复跑校验（代码最终定稿后于 16:12 执行）

- `启动序章游戏.bat --check` & `启动体素版验证.bat --check`：均返回 `BAT_OK`，场景 `res://scenes/voxel_r11/morningwind_plaza_voxel.tscn`。
- `python tools/dialogue/lint_dialogue.py`：`PASS`，`blocking_errors=0`，56 scenes / 1674 nodes / 1327 lines。
- `python tools/verify_prologue_glyphs.py`：`PASS`，1083 字 `missing_glyphs=0`。
- 第 13 轮全部 9 个新建/修改脚本非 ASCII 字符静态扫描（`LXGWWenKaiGB-Regular.ttf`）：共 `469` 个唯一字符，`missing_glyphs=0`。
- `python tools/voxel_r11/audit_voxel_assets.py --skip-render`：`checked=47, all_passed=True`。
- `Get-Process -Name "*Godot*"`：`godot_process_count=0`。

### 3. 协调者逐张视觉审片结论

协调者亲自 `read_file` 逐张审查 Blender 建筑审图（`r13_landmarks_a_audit.png`、`r13_landmarks_b_audit.png`）、全部 12 张 1080p 实机截图（`01`~`12`）与 2 张总览拼图：
- 环城城墙与南北水门衔接严密，水渠 3 桥 2 水车连轴贴合、东北高台 50 级石阶暖色明朗、礼拜堂玫瑰花窗与钟楼天际线层次清晰、米娅对话前方无任何拱门遮挡、城北麦田紧贴木栅栏且 4 座坡地风车构图饱满、`[V]` 鸟瞰与 `[F9]` 灰雪四角均无裁切或虚空缝。

---

## 四、交付物链接

- 12 宫格全镇实机导览图：[grand_town_showcase.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round13_grand_voxel_town/grand_town_showcase.png)
- 全镇鸟瞰晴日 vs `[F9]` 灰雪对比图：[overview_sunny_vs_ash.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round13_grand_voxel_town/overview_sunny_vs_ash.png)
- 新增建筑 Blender 审图：[r13_landmarks_a_audit.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round13_grand_voxel_town/r13_landmarks_a_audit.png) | [r13_landmarks_b_audit.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round13_grand_voxel_town/r13_landmarks_b_audit.png)
- E2E 指标 JSON：[qa_metrics.json](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round13_grand_voxel_town/qa_metrics.json)
- 全部交付目录：[deliverables/round13_grand_voxel_town](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round13_grand_voxel_town)
- 一键启动游戏：[启动序章游戏.bat](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/启动序章游戏.bat)
- 第 12 轮全量备份：[backups/pre_round13_grand_voxel_town_backup](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/backups/pre_round13_grand_voxel_town_backup)
