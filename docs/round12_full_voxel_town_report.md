# 第十二轮验收报告：精细体素「晨风镇 (T1)」完整扩建与实机验证

- **交付日期**：2026-11-21
- **执行路线**：放弃第 10 轮 2D 路线，锁定 `VOXEL_SIZE_M = 0.04m` 精细体素路线 + 56 色固定暖调调色板（`palette_v5.json` / `palette_v5_8x8.png`），先完成完整「晨风镇 (T1)」城镇扩建与高性能合批，保留原有全部剧情对白与角色战斗数值。
- **暂缓事项**：体素人物近景风格微调与新战斗形式留待用户亲自入镇漫步体验后再行拍板。

---

## 一、新增与合批体素资产清点

依据 [voxel_manifest.json](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/assets/voxel_r11/voxel_manifest.json) 与 `python tools/voxel_r11/audit_voxel_assets.py --skip-render` 实测结果：

- **资产总量**：共 `41` 项（全部 `PASS`），含 **14 栋建筑（809,882 tris）+ 19 类道具（248,820 tris）= 33 项建具资产（1,058,702 tris / 8,625,872 voxels）**，以及 `8` 个角色与怪物 `.glb`（`voxel_aren_rigged.glb`, `voxel_baron.glb`, `voxel_lina.glb`, `voxel_mia.glb`, `voxel_morris.glb`, `voxel_skeleton_warrior.glb`, `voxel_slime.glb`, `voxel_wolf.glb`）。
- **第 12 轮新增 7 栋地标建筑（[build_town_expansion_buildings.py](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/tools/voxel_r11/build_town_expansion_buildings.py)）**：
  - `tavern_inn_vox`（晨风老酒馆 & 旅店，120,108 tris，尺寸 7.32 × 5.40 × 4.76m）
  - `blacksmith_forge_vox`（霍克铁匠铺，93,372 tris，尺寸 6.04 × 4.60 × 4.04m）
  - `mayor_manor_vox`（镇长官邸，114,246 tris，尺寸 6.92 × 5.80 × 4.36m）
  - `herbalist_shop_vox`（药草杂货铺，57,492 tris，尺寸 4.28 × 4.20 × 3.04m）
  - `south_gate_vox`（迎宾石拱城门，19,434 tris，尺寸 8.40 × 5.40 × 2.04m）
  - `city_wall_seg_vox`（环城暖砂岩城墙段，20,002 tris，尺寸 6.40 × 4.00 × 1.40m）
  - `corner_watchtower_vox`（四角石砌箭楼瞭望塔，69,768 tris，尺寸 3.80 × 6.40 × 3.80m）
- **第 12 轮新增 9 类场景道具（[build_town_expansion_props.py](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/tools/voxel_r11/build_town_expansion_props.py)）**：
  - `market_stall_blue_vox`（21,712 tris）、`market_stall_amber_vox`（21,036 tris）、`merchant_wagon_vox`（21,588 tris）、`stone_bridge_vox`（22,526 tris）、`waterwheel_vox`（10,474 tris）、`stone_well_vox`（10,050 tris）、`tavern_table_set_vox`（1,738 tris）、`wheat_field_vox`（23,988 tris）、`banner_arch_vox`（4,818 tris）。
- **渲染合批架构（[voxel_town_builder.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/scripts/voxel_r11/voxel_town_builder.gd)）**：
  - 唯一全局共享 `StandardMaterial3D`（`palette_v5_8x8.png` + `NEAREST`，零 `.duplicate()`）。
  - 高频复用建具与地被采用 `MultiMeshInstance3D` 合批，东北高台、双段 0.04m 石阶侧帮/斜坡碰撞、引水渠石岸码头、石拱桥凸包斜坡及城北沙土牧道合并入单批 `ProceduralTerrainAndMasonryBatch`。

---

## 二、6 大街区布局与主入口切换

- **全镇格局（56m × 53m 环城内区 + 城北麦田谷地）**：
  1. `南门迎宾大道`：南门石拱与迎宾砖坪、商队篷车、集市摊位与彩旗拱门。
  2. `西南老酒馆`：二层木石结构酒馆、户外橡木桌椅、烟囱炊烟与圆石水井。
  3. `西北铁匠水渠`：引水渠石岸、跨渠暖石拱桥、旋转水车（连轴入铁匠铺）、铁匠炉火与火星。
  4. `风铃喷泉广场`：中心喷泉与市集环岛，保留莫里斯 `P0_S01` / `P0_S02` 剧情与 `>= 1.35m` 礼貌退步。
  5. `东南商业街`：米娅面包杂货铺与药草杂货铺沿街摊位，保留米娅对白与 `cg_p0_01_mia_charm`。
  6. `东北风车高台`：`+1.60m` 双阶梯高台、石砌护栏、镇长官邸与 1 号主风车。
  7. `镇北麦田牧道`（城外北谷）：穿过 `north_gate_vox` 进入金黄体素麦田、木栅栏、风车 #2/#3 与路牌提示，当前开放自由漫步、不再强制跳入旧战斗（需旧测试时通过 `--allow-legacy-battle` 触发）。
- **主入口切换与操作快捷键**：
  - [project.godot](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/project.godot)（`run/main_scene`）、[game_state.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/scripts/autoload/game_state.gd)（`TOWN_SCENE_PATH := VOXEL_TOWN_SCENE_PATH`）、[启动序章游戏.bat](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/启动序章游戏.bat)、[启动体素版验证.bat](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/启动体素版验证.bat) 均已切至 [morningwind_plaza_voxel.tscn](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/scenes/voxel_r11/morningwind_plaza_voxel.tscn)。
  - 操控：`WASD` 移动、`Shift` 奔跑、`E/空格` 交谈、`[V]` 3/4 跟拍与全镇高空俯瞰切换、`[Tab]` 羊皮纸小地图开关（[town_minimap_overlay.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/scripts/voxel_r11/town_minimap_overlay.gd)）、`[F9]` 晴日 / 第四章「风停之日」灰雪切换（[voxel_environment_rig.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/scripts/voxel_r11/voxel_environment_rig.gd)）、`[M]` 音量设置。

---

## 三、全链实测数据与视觉审片

### 1. 实机 1080p E2E（`@town-qa-verifier` 于代码定稿后执行）

来自 [qa_metrics.json](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round12_full_voxel_town/qa_metrics.json)（1920×1080 VSync OFF，生成于 `14:53:53`，总耗时 `55.0s`）：

| 验证项 | 实测结果 | 状态 |
| :--- | :--- | :--- |
| `overall_status` / `errors` | `PASS` / `[]`（`0` errors） | PASS |
| 2.5s 奔跑性能（`town_fps_2_5s`） | `min=82.3 / avg=92.1 / max=103.8 FPS`，`draw_calls=243`，`grounded_ok=true`，`cam_jitter_ok=true` | PASS |
| 3 座风车与水车动态旋转（0.45s） | 3 座风车各转 `16.52°`，水车转 `17.44°`；艾伦 `idle/walk/attack/hit` 各 18 tracks，0 unresolved | PASS |
| 跨渠石拱桥实走（`canal_bridge_walk`） | 峰值 `0.483m`，`crest_on_floor=true`，`end_y_m=0.0` | PASS |
| 东北高台攀登与下行（`ne_terrace_climb`） | 顶面 `1.602m`（`terrace_top_on_floor=true`），下行落底 `0.0m` | PASS |
| 穿过北门与北谷自由漫步 | 实走到 `z=-37.968m`，`signpost_prompt_verified=true`，`stayed_in_town_free_roam=true` | PASS |
| 7 区地名 / 对话 / CG / 小地图 | 7 区地名牌全触发；莫里斯 `0.956->1.453m`、米娅 `0.967->1.455m`；气泡重叠/出界均为 `0`；`cg_p0_01_mia_charm` 已验；`missing_exact_portraits_count=0`；`[Tab]` 小地图显隐切换正常 | PASS |
| `[V]` 鸟瞰与 `[F9]` 风停灰雪（等 4.2s） | 3 座风车与水车速度均降至 `0.0 deg/s`，后续漂移 `0.0°` | PASS |

### 2. 协调者复跑校验（于最终检查执行）

- `启动序章游戏.bat --check` & `启动体素版验证.bat --check`：均返回 `BAT_OK`，场景 `res://scenes/voxel_r11/morningwind_plaza_voxel.tscn`。
- `python tools/dialogue/lint_dialogue.py`：`PASS`，`blocking_errors=0`，检查 56 scenes / 1674 nodes / 1327 lines。
- `python tools/verify_prologue_glyphs.py`：`PASS`，1083 个唯一非空字符在 `LXGWWenKaiGB-Regular.ttf` 与 `MaShanZheng-Regular.ttf` 中 `missing_glyphs=0`。
- 第 12 轮新增/修改脚本静态字库扫描：覆盖 6 个新增/改写脚本共 `401` 个唯一非 ASCII 字符，`missing_glyphs=0`。
- `python tools/voxel_r11/audit_voxel_assets.py --skip-render`：`checked=41, all_passed=True`。
- `Get-Process -Name "*Godot*"`：`godot_process_count=0`（无残留后台进程）。

### 3. 逐张视觉审片结论

协调者逐张 `read_file` 审查 `01`~`09` 全部 1080p 实机截图及 2 张总览拼图：
- 全镇 6 大街区建筑比例协调、环城石墙/四角箭楼/南北双门/水渠桥梁/高台双段石阶贴合紧密无裂缝或浮空，东北高台风车 #1 与城北麦田风车 #2/#3 均可辨识，右上角羊皮纸小地图边框与地名文字清晰无裁切，`[F9]` 灰雪暮色粒子与全镇点光源氛围感统一。
- 如实注记：在 `05_se_bakery_shop_row.png` 中，因艾伦从西侧靠近米娅触发对话，前景的跨街彩旗木拱门轻微遮挡艾伦侧身（米娅站位、对话气泡与立绘均完全清晰），属机位角度偶发遮挡，不影响可玩性，未阻断本轮交付。

---

## 四、交付物链接

- 8 宫格全镇实机导览图：[town_expansion_showcase.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round12_full_voxel_town/town_expansion_showcase.png)
- 全镇鸟瞰晴日 vs `[F9]` 灰雪对比图：[overview_sunny_vs_ash.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round12_full_voxel_town/overview_sunny_vs_ash.png)
- E2E 指标 JSON：[qa_metrics.json](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round12_full_voxel_town/qa_metrics.json)
- 9 张 1080p 单区截图目录：[deliverables/round12_full_voxel_town](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round12_full_voxel_town)
- 一键启动游戏：[启动序章游戏.bat](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/启动序章游戏.bat)
- 第 11 轮全量备份：[backups/pre_round12_full_voxel_town_backup](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/backups/pre_round12_full_voxel_town_backup)
