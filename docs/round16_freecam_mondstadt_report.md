# 第十六轮交付报告：360° 自由视角、不规则蒙德山城、攀爬滑翔、活体居民与零黑边多层室内

- **交付状态**：`PASS`（1920x1080 VSync OFF 实机 E2E `overall_status=PASS`, `errors=[]`, 耗时 `375.81s`）
- **基线备份**：`backups/pre_round16_free_cam_mondstadt_backup/`（21 份关键脚本/场景/清单备份）
- **对话与数值隔离**：未改动任何 `data/dialogue/*.json` 对白或 `game_state.gd` 队伍数值、技能、物品与主线分支；仅在 `game_state.gd` 增量挂载 `--voxel-r16-freecam-e2e` 启动标记。

---

## 1. 本轮解决的四项核心问题（对照 2026-11-21 用户拍板 A1–A4）

| 需求项 | 第十五轮问题 | 本轮（Round 16）重构方案与实测验证结果 |
|---|---|---|
| **A1 室内与切换** | 14 间切角露背室黑边严重、层数少、进门卡顿/同质化 | 改为**5 处街头 0 加载开放作坊**（露天铁匠炉/米娅面点庭院/冒险者公会亭/东翼炼金合成台/西岸水车磨坊）+ **6 座 0.1s 速切全封闭 2–4 层大型殿堂**（真屋顶/穹顶+透明玻璃天窗直望蓝天白云，进屋自动隐藏外城 `_town_root.visible = false` 防遮挡，边缘黑边比峰值 **`0.0014 < 0.02`**）。 |
| **A2 自由度与动作** | 只能平地走、不能跳/爬墙/滑翔 | 为 `voxel_aren_rigged.glb` 烘焙补齐 **`jump`、`climb`、`glide`** 共 **7 条** NLA 骨骼动作，制作 `voxel_windbell_glider.glb`；实机跑通 **`Space` 跳跃（净高 `1.146m >= 1.1m`）**、**四向贴墙攀爬+横移+自动翻越登顶（累计竖直攀爬 `4.668m`、登顶 `+2.802m`）**、**风铃滑翔翼平飞（`+7.4m` 起跳水平滑翔 `35.06m >= 15.0m`）**与体力条。 |
| **A3 自由与正面视角** | 固定斜俯角不可转、看不到正面与天际线 | 搭建 `CameraPivot -> SpringArm3D -> Camera3D`（排除角色/NPC 碰撞防闪跳）：鼠标右键 360° 旋转（归位误差 `0.0°`）、仰视 `+12.5°` 望天际云带与大圣堂尖顶、滚轮缩放 `[3.8, 24.0]m`、`[C]` 切换平视第三人称（`-14° / 7.2m / fov 48°`）与 3/4 微缩俯视（`-30° / 18.5m / fov 36°`）、`[V]` 全城全景（`195.0m`）、相机相对 `WASD`（方向点积 `0.981`）。 |
| **A4 布局与 NPC** | 方正网格像格子城、NPC 过少略空旷 | 重构为**10 边不规则斜向多边形蒙德山城**（`11.6°..40.6°` 城墙、9 座哨塔、弯折弧形石阶 `0.0 -> +2.799 -> +6.0 -> +7.401m`、扇形喷泉广场、3 座斜跨运河拱桥、360° 环绕远山与高空云带、`[Tab]` 多边形小地图）；新增 **6 款 `0.04m` 轻量 NPC**，部署 **24 名户外 NPC（20 名 1s 实走巡逻）+ 11 名室内 NPC**。 |

---

## 2. 资产管线与 Blender 审图摘要（Stage 1）

- **主角动作与风铃滑翔翼**（`tools/voxel_r11/voxelizer_pipeline.py`、`tools/voxel_r11/build_glider_r16.py`）：
  - `voxel_aren_rigged.glb`：`9,490` 三角面，`11` 根骨骼，实含 7 条小写动作 `["attack", "climb", "glide", "hit", "idle", "jump", "walk"]`（`0` 未绑定通道），`out_of_palette = 0`；
  - `voxel_windbell_glider.glb`：`4,618` 三角面，`2.24m × 0.68m × 1.04m`，握杆居中在原点，挂点 `[-0.0001, 1.2539, 0.3065]` 与头顶净空 `0.16m` 无穿模。
- **6 款轻量级城镇居民模型**（`tools/voxel_r11/build_townsfolk_r16.py`）：
  - `npc_guard_vox` (`1,976` tris)、`npc_villager_m_vox` (`1,284` tris)、`npc_merchant_vox` (`1,880` tris)、`npc_scholar_nun_vox` (`1,548` tris)、`npc_villager_f_vox` (`2,190` tris)、`npc_bard_child_vox` (`1,322` tris)，全部贴地、正面朝 `+Z`、单件均 `<= 6,500` 三角面且 `out_of_palette = 0`。
- **全量体素资产清单与合规**：`merge_voxel_manifest.py` 为 `72` 件（24 建筑 + 20 道具 + 28 室内家具），`audit_voxel_assets.py --skip-render` 为 **`86/86 PASS`**（72 manifest + 8 角色怪物 + 6 NPC）。

---

## 3. 1920×1080 VSync OFF 实机 E2E 核心实测数据

### 3.1 室外山城、运动、NPC 与剧情回归
- **性能指标（`outdoor_sprint_2_5s`）**：平均 **`80.0 FPS`**、最低 **`72.1 FPS`**（门禁 `>= 60.0`）、最高 `90.2 FPS`、**Draw Calls = `232`**（门禁 `< 350`）、`cam_jitter_ok = true`、`grounded_ok = true`。
- **立体地形爬升**：14 个 `stair_climb_waypoints` 无跳跃全程贴地走通（`0.0 -> 2.799 -> 6.0 -> 7.401m`），3 座斜桥峰值 `+0.480..+0.483m` 全部 `crest_on_floor = true`。
- **开放作坊（5 处 0 加载）**：`open_blacksmith_forge`、`open_bakery_courtyard`、`open_adventurer_guild`、`open_alchemy_bench`、`open_lakeside_mill` 均在街头通过 `[E]` 参观且零黑屋切换。
- **活体 NPC 与对话气泡质量**：室外 `24` 名 NPC 中 `20` 名实测 1.0s 持续巡逻移动（`moving_in_1_0s = 20`）；`placeholder_hits_count = 0`（无立绘居民使用紧凑纯羊皮纸气泡）、`bubble_oob_count = 0`、`bubble_overlap_count = 0`。
- **剧情零回归**：莫里斯（`P0_S01`, `1.459m` 礼貌退步）、米娅（`P0_S01 Beat 2` 第一优先级未抢占 + `1.467m` 退步 + `cg_p0_01_mia_charm`）、巴隆/莉娜（`P0_S02` + 北谷麦田最远达 `z = -74.709m`）。
- **`[F9]` 风停灰雪跨切**：`6` 座风车与 `3` 座水车在 `[F9]` 后及进出室内后角速度均为 `0.0 deg/s`（零雪污染室内，出屋维持灰雪）。

### 3.2 六座全封闭零黑边多层室内殿堂实测
| 殿堂 ID | 中文名称 | 层数 / 挑高 | 已验证高层落脚点 (`on_floor=true`) | 室内 NPC | 平均 / 最低 FPS | Draw Calls | 边缘黑边比峰值 | 特殊动态装置 |
|---|---|---|---|---|---|---|---|---|
| `grand_cathedral` | 晨风大圣堂 | `3F / 12.6m` | `2F (+3.600m)`, `3F (+6.801m)` | `2` | `223.6 / 134.9` | `58` | `0.0014` | 2 处光轮/悬铃 `0.5s` 实转 |
| `knights_library_hq` | 西风骑士团图书馆总部 | `3F / 11.8m` | `2F (+3.201m)`, `3F (+6.201m)` | `2` | `223.9 / 151.4` | `60` | `0.0004` | 中庭星纹吊灯 |
| `alchemy_observatory` | 炼金螺旋天文塔 | `4F / 14.2m` | `2F (+2.802m)`, `3F (+5.601m)`, `4F (+8.400m)` | `2` | `237.4 / 151.1` | `70` | `0.0000` | 4 环星象仪与结晶实转 |
| `tavern_inn` | 猎鹿人酒馆与旅社 | `2.5F / 9.6m` | `2F (+3.102m)`, `2.5F (+5.499m)` | `2` | `229.6 / 162.5` | `62` | `0.0000` | 壁炉吧台与阁楼茶席 |
| `mayor_manor` | 城主庄园官邸 | `2F / 8.8m` | `2F (+3.399m)` | `2` | `225.3 / 169.5` | `65` | `0.0000` | 2F 摆钟实转 |
| `clock_tower_gears` | 晨风大钟楼齿轮塔 | `3F / 12.4m` | `2F (+3.399m)`, `3F (+6.801m)` | `1` | `226.5 / 164.1` | `61` | `0.0000` | 4 咬合齿轮+擒纵/报时共 6 处实转 |

- **室内汇总（`interior_summary`）**：平均 **`227.7 FPS`**、最差最低 **`134.9 FPS`**（`>= 60`）、最大 **Draw Calls = `70`**（`< 220`）、`12/12` 高层全踏实、`11/11` 室内 NPC 贴地且 `6/6` 对话通过、出屋误差 `0.0m`。

---

## 4. 新版操作键位
- **`WASD`**：按当前相机朝向移动 / 贴墙上下左右 4 向攀爬（爬近墙顶自动翻越）；`Shift` 奔跑。
- **鼠标右键按住拖曳 / 滚轮**：360° 自由水平与俯仰旋转视角（含正面平视与仰视天际线）/ 缩放 `3.8m ~ 24.0m`。
- **`[C]`**：切换 Eye-Level 自由第三人称视角与 3/4 微缩俯视角。
- **`[Space]`**：地面跳跃 -> 空中再按展开/收起风铃滑翔翼（剧情对白界面打开时优先用于翻页）。
- **`[E]`**：与莫里斯/米娅/巴隆/莉娜/镇民交谈、进出 6 座殿堂大门、参观 5 处开放作坊与室内调查点。
- **`[V]` / `[Tab]` / `[M]` / `[F9]`**：全城全景俯瞰 / 多边形小地图 / 音量设置 / 停风灰雪实验开关。

---

## 5. 主控台直接复核的最终校验结果
- `启动序章游戏.bat --check` & `启动体素版验证.bat --check`：均指向 `res://scenes/voxel_r11/morningwind_plaza_voxel.tscn`，退出码 `0`。
- `python tools/dialogue/lint_dialogue.py`：`PASS`（`blocking_errors=0`, `56 scenes / 1674 nodes / 1327 lines`）。
- `python tools/verify_prologue_glyphs.py`：`PASS`（`missing_glyphs=0`, `1083/1083`）。
- `python tools/voxel_r11/audit_voxel_assets.py --skip-render`：`86/86 all_passed=True`。
- 第 16 轮新增/修改代码中文字库全检（9 个文件、`946` 个不重复中文字符对 `LXGWWenKaiGB-Regular.ttf` 与 `LXGWWenKaiGB-Medium.ttf`）：`MISSING_COUNT=0`。
- 残留进程核查：`GODOT_PROCS=0`、`BLENDER_PROCS=0`。
