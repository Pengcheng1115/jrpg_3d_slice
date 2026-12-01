# 晨风镇物语（Windbell Hamlet）Round 8 可游玩序章（Act 0 Prologue）全链路验收报告

- 报告日期：2026-11-20
- 工作区：`C:\Users\82362\.gemini\antigravity\scratch\jrpg_3d_slice`
- 引擎与测试硬件：`Godot Engine v4.7.2.stable.official.ed1daf0bf`（Forward+ / Vulkan 1.4.341），`NVIDIA GeForce RTX 3060 Laptop GPU`
- 关联资产清单与结构化 QA 报告：[metrics_round8_colab_assets.json](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/docs/metrics_round8_colab_assets.json) / [prologue_e2e_qa_report.json](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/docs/prologue_e2e_qa_report.json)

---

## 一、9 项终版后置门禁验收汇总

以下全部 9 项门禁均已在最后一次代码修改之后实机重跑并通过（退出码均为 `0`）：

| 序号 | 检查项 / 命令 | 关键实测结果 | 状态 |
| :---: | --- | --- | :---: |
| 1 | `python tools/dialogue/lint_dialogue.py` | `overall_status = PASS`，`blocking_errors = 0`；覆盖 `8` 个剧本文件、`56` 场景、`1,674` 节点、`1,327` 句台词（`1,319` 新增句最长 `36 <= 45`，`8` 句城镇经典台词原文零改动，术语/称谓/图结构/表情违规均为 `0`） | PASS |
| 2 | `python tools/verify_prologue_glyphs.py` | `overall_status = PASS`，`missing_glyphs = 0`；`godot_project/data/dialogue/act0_prologue.json` 与 `data/dialogue/act0_prologue.json` 完全一致；`1,084` 个去重非空字符在 `LXGWWenKaiGB-Regular.ttf` 原生覆盖 `1084/1084`，`1,060` 个 CJK+ASCII 字符在 `MaShanZheng-Regular.ttf` 原生覆盖 `1060/1060`，`MaShanZheng` + `WenKai` 回退组合覆盖 `1084/1084`（`· ← → ◆ ★ ♪` 共 6 符号由 `WenKai` 兜底渲染，0 缺字方框） | PASS |
| 3 | 静态扫描 `godot_project/scripts/` 与残余检查 | 现役代码引用 `chars_v2` / `monsters_v2` 为 **`0`**（仅 3 个历史验证脚本保留 12 处：`exp_chars_runner.gd`、`r3_aren_compare.gd`、`r3_sec2_faces_runner.gd`）；临时代理模型/回退键字（`fallback_model_path`、`proxy_fallback`、`KayKit Skeleton`、`v2_hero_fallback`）命中 **`0`**；临时调试文件 `dbg_*` 为 **`0`** | PASS |
| 4 | `Godot_v4.7.2` `--path godot_project --headless --import --quit` | 退出码 `0`，全工程资源导入与 GDScript 编译解析 `0` 报错 | PASS |
| 5 | `python tools/audit_town_cameras.py` | `overall_status = PASS`，`camera_count = 7`，`alerts = []` | PASS |
| 6 | `--headless --verify-edge` | 退出码 `0`；`Ether MP restored -> 45/45`、`Defend executed on 莉娜 -> defending=true mp_delta=0`、`Defeat modal active -> battle_over=true`、`Returned to town pos=(0.0, 0.6, -12.2)` | PASS |
| 7 | `--auto-demo` | 退出码 `0`，总耗时 **`65.61s`**；莫里斯自动退步 `1.097m -> 1.342m`、米娅 `1.212m -> 1.352m`、传统 3v3 战斗 + 极限合击 + 返回晨风镇全流程通过 | PASS |
| 8 | `--benchmark`（RTX 3060 实机性能） | 退出码 `0`，`1080p` 最低帧率 **`105.2 FPS >= 60.0 FPS`**（`target_1080p_min_60fps_pass = true`），详见第三节 | PASS |
| 9 | `--prologue-auto-play`（实时 + `--write-movie` 音画录制） | 实时全通关耗时 **`99.60s`**、`status = PASS`、`placeholder_count = 0`、`errors = []`；实机成片 [prologue_full_run_video.mp4](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round8_prologue/prologue_full_run_video.mp4) 时长 **`69.5s`**（`2085 frames @ 30fps`，`102.27 MB`），PyAV 音画校验全通过 | PASS |

---

## 二、视觉资产独立审计 verdict 与 3D/2D 实机复检

### 1. `Visual Asset Auditor`（`86e18c9e`, `Model="flash"`）终审结论（来源：蜂群消息 `#49`）

- **3D 角色与 Boss 模型**（对照拼图 [concept_vs_3d_prologue_audit.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round8_prologue/concept_vs_3d_prologue_audit.png)）：
  - **凯伊** [v3_kai_ai.glb](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/assets/chars_v3/v3_kai_ai.glb)：总面数 `18,039 tris`、`41` 骨骼、内嵌 `2048x2048` Albedo；`0°` 正面图与 `+90°` 侧面图均一眼可辨银灰刺猬头、护目镜、深蓝兜帽游骑服、手弩与背箭袋，无黑脸、浮空或穿模，`0 FAIL`。
  - **骸化巡林队长** [v3_ranger_captain_ai.glb](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/assets/monsters_v3/v3_ranger_captain_ai.glb)：总面数 `18,556 tris`、`41` 骨骼、内嵌 `2048x2048` Albedo；`0°` 正面图与 `+90°` 侧面图均一眼可辨骷髅头盔、空洞眼眶、外露肋骨、破损绿斗篷、骷髅腰扣与佩剑 + 骷髅巨盾，`0 FAIL`。
- **全 25 项 2D 资产**：
  - **6 张事件 CG（`2560x1440`）**：`cg_p0_01_mia_charm`、`cg_p0_02_wind_resonance`（v8）、`cg_p0_03_rock_bread_slime`（面包清理重绘）、`cg_p0_04_orpheus_mural`（`Orph-...` 铭文清晰）、`cg_p0_05_federal_gauge`（表盘裂纹与 `4-09` 钢印清晰）、`cg_p0_06_kai_lightning_ambush`（v8）全部通过（`0 FAIL`）。
  - **17 张 8 槽位半身头像（`512x512` 羊皮纸统一色域）**：`kai_0`、`aren_5..7`、`baron_5..7`、`lina_5..7`、`mia_7`、`morris_6`、`kai_1..3`、`kai_5..6` 全部通过（`0 FAIL`）。
  - **2 张回合行动条头像（`128x128`）**：`kai.png`、`ranger_captain.png` 全部通过（`0 FAIL`）。

### 2. 独立 QA（`verifier`）视觉闭环排错与复检结论

1. **修复前发现的 3 项实机阻断缺陷（蜂群消息 `#51` -> 修复合入 `#52`/`#53`）**：
   - 齿轮大厅 `floor_tile_grate.glb` 约 `0.9m` 凸起金属框架横切参战角色腰部，且阻挡 Zone 3 视角；已由 `@scenes-and-battle` 统一替换为平齐地面 `floor_tile_large.glb` 与 `y=0.012` 扁平格栅条。
   - Boss 守卫 `v3_ranger_captain_ai.glb` 朝向背对艾伦且室内补光偏暗导致深绿披风压黑，同时 `TopLocationPanel` 右侧贴边、Zone 3 天桥机位偏高看不到凯伊；已修正 `face_neg_z = true` + 禁用面谱集、抬升 `#9EAEC8` 环境与正面 `OmniLight3D` 补光、为 `TopLocationPanel` 增加内边距并微调天桥与 Zone 3 镜头。
   - `PrologueCompleteOverlay` 初始版本在 `1920x1080` (`ui_scale=1.25`) 下 `CgThumbBtn` 标题裁切重叠，且将线索栏与底部两个按钮推至 `y=1080` 屏外，同时显示了内部流程标记；已由 `@dialogue-cg-ui` 重构为居中 `CenterContainer` 模态窗 + `PanelContainer` CG 卡片，并过滤只展示 6 条玩家剧情抉择。
2. **修复后逐张截图复检（`deliverables/round8_prologue/r8_01..r8_18` 共 19 张）**：
   - `r8_01_title_overlay.png` ~ `r8_07_cg_p0_02_wind_resonance.png`：标题面板居中清晰、莫里斯/米娅近距不穿模（`1.285m` / `1.218m -> 1.358m`）、8 表情头像（`thinking` / `awkward` / `smile` 等）加载精准、`[Tab]` 隐藏与恢复 CG HUD（`r8_05` / `r8_05b`）响应干净、北门巴隆与莉娜同行就位。
   - `r8_08` ~ `r8_11`：古磨坊 Zone 1 大堂地板平齐干净、五管风琴古雕 CG `Orph-...` 铭文清晰、Zone 2 齿轮厅 `骸化巡林队长` 正面面向艾伦（`r8_11`）。
   - `r8_12` ~ `r8_14`：Boss 战地面平齐无遮挡、技能横幅【烈风斩】书法字体锐利、结算面板完整展示 `+120 EXP`、`+85 G`、`治疗草药 ×1`。
   - `r8_15` ~ `r8_18`：爆表压力表 `4-09` 清晰、Zone 3 天桥可清楚同时看见凯伊、三发蓝电弩箭、3 选项对话窗及艾伦；终章结算面板 `_panel` 严格位于 `[P: (185.0, 46.0), S: (1550.0, 987.5)]`，6 个剧情抉择、5 项重要物品、6/6 已解锁 CG 画廊卡片及双按钮完整可见于 `1080p` 视口内。

---

## 三、性能基准与 `--prologue-auto-play` 实时全通关指标

### 1. `--benchmark` 实时帧率（RTX 3060 Laptop GPU）

| 测试场景 | 分辨率 | 采样时长 / 帧数 | 最低 FPS | 平均 FPS | 最高 FPS | Draw Calls | 三角形面数 |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| 晨风镇广场 (`town`) | `1920x1080` | `5.00s / 1409` | `160.3` | `281.8` | `619.6` | `327` | `281,318` |
| 3D 草地战斗 (`battle`) | `1920x1080` | `5.00s / 884` | `112.5` | `176.7` | `272.2` | `207` | `532,372` |
| 全元素特效压测 (`battle_vfx_stress`) | `1920x1080` | `5.01s / 863` | `105.2` | `172.4` | `273.4` | `294` | `540,767` |
| 2560x1440 离屏压测 (`battle_1440p_subviewport`) | `2560x1440` | `3.50s / 380` | `86.4` | `108.5` | `138.2` | `363` | `554,712` |

### 2. `--prologue-auto-play` 实机自动通关校验（来源：[prologue_e2e_runtime.json](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/scratch/prologue_e2e_runtime.json)）

- **剧情与状态闭环**：全 `6` 幕场景 `["P0_S01", "P0_S02", "P0_S03", "P0_S04", "P0_S05", "P0_S06"]` 与 `6` 张 CG 全部实际触发与解锁；`final_prologue_stage = "prologue_cleared"`，`user://prologue_clear_save.json` 落盘成功；`placeholder_count = 0`，`missing_exact_portraits_count = 0`，`errors = []`，总用时 `99.60s`。
- **古磨坊与 Boss 战实时帧率**：
  - **D1 古磨坊探索 (`d1_old_mill`)**：`3.00s / 641 frames`，`min = 151.7 FPS`、`avg = 213.6 FPS`、`max = 403.4 FPS`，`draw_calls = 451`，`primitives = 763,462`。
  - **Boss 战静态待机 (`boss_battle_idle`)**：`3.00s / 583 frames`，`min = 68.1 FPS`、`avg = 194.2 FPS`、`max = 441.1 FPS`，`draw_calls = 400`，`primitives = 509,274`。
  - **Boss 战实战全程 (`boss_battle_combat_fps`)**：跨 `3,454` 帧采样最低 **`87.6 FPS`**。
- **Boss 数据与护盾机制实测**：`uid = "ranger_captain"`（`骸化巡林队长`），`max_hp = 360`、`atk = 33`、`def = 16`、`spd = 15`，初始铁盾状态 `shield_initial = true`，战斗中成功破盾 `shield_broken = true`。
- **物品与分支实测**：完整收集 `5` 件重要物品（`防风护符`、`软白蜜饼`、`坚果岩盐蜂蜜包`、`风琴残雕拓片 Orph-...`、`联邦爆表压力表 4-09`），覆盖 `6` 处对话抉择分支与 `7` 个表情槽位 `["0", "1", "6", "2", "5", "7", "3"]`。

---

## 四、序章全流程音画视频交付件 PyAV QA

- 视频成片：[prologue_full_run_video.mp4](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round8_prologue/prologue_full_run_video.mp4)
- 统计源文件：[round8_video_qa_report.json](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/scratch/round8_video_qa_report.json) / [prologue_movie_runtime.json](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/scratch/prologue_movie_runtime.json)
- 封装与规格：`1920x1080`、`30.0 fps`、`H.264 (h264)` + `AAC 48000 Hz stereo`，总帧数 `2,085` 帧、时长 **`69.5s`**、体积 `107,238,381 B (102.27 MB)`；Movie 模式 E2E 运行耗时 `98.99s`（进程总壁钟 `104.25s`），`errors = 0`、`placeholders = 0`。
- 音画健康度：音频取自 Godot `--write-movie` 内嵌 PCM 流并叠加 `0.80` 增益余量防削波；`global_rms = 0.11179`，`global_peak = 0.92033`（`no_hard_clipping = true`），`min_luma_sampled = 44.29`，`dark_sampled_seconds = 0`。
- 6 分段 RMS（按 `sqrt(mean(x^2))` 计算）：
  1. `1_town_p0_s01_morris_mia`：`rms = 0.08518`（`-21.39 dB`），`peak = 0.81740`
  2. `2_town_p0_s02_north_gate`：`rms = 0.09551`（`-20.40 dB`），`peak = 0.81871`
  3. `3_p0_s03_grassland_battle_cg`：`rms = 0.12939`（`-17.76 dB`），`peak = 0.92033`
  4. `4_d1_mill_p0_s04_slime_mural`：`rms = 0.09550`（`-20.40 dB`），`peak = 0.84761`
  5. `5_p0_s05_boss_ranger_captain`：`rms = 0.12375`（`-18.15 dB`），`peak = 0.83343`
  6. `6_p0_s06_kai_ambush_complete`：`rms = 0.13203`（`-17.59 dB`），`peak = 0.85141`
- 视频抽帧肉眼复检（`frame_0030`、`frame_0300`、`frame_0750`、`frame_1200`、`frame_1750`、`frame_2060`）：城镇与音乐署名提示、北门汇合、极限合击、齿轮厅 Boss 开场/火系战技横幅与终章总结界面均无黑屏、撕裂或缺字方框。

---

## 五、诚实边界与现存已知局限

1. **悲伤表情槽位 `expr_idx = 4` 在序章未触发**：`act0_prologue.json` 剧本本身未包含 `4` 号（悲伤）台词节点，实机共遍历 `0, 1, 2, 3, 5, 6, 7` 共 7 种表情；第 1~7 章如新增 `4` 号悲伤演出台词，需另行验证对应角色 `*_4.png`。
2. **`kai_0` / `kai_3` 发丝轻微横向红纹残留**：上游 Colab `#29` 调色锁定下 `kai_0.png` 与 `kai_3.png` 局部灰发边缘保留极细微横向红纹，在 `Visual Asset Auditor` 下未判定为失败（整体白发蓝兜帽与护目镜辨识明确）。
3. **Boss 模型暗调铠甲对比度**：`v3_ranger_captain_ai.glb` 头盔与披风主色调仍属深墨绿暗调，在 Zone 2 / Boss 战抬高补光后骷髅面骨、肋骨与盾牌均可清晰分辨，但深色披风明度仍偏低。
4. **`PrologueCompleteOverlay` 开启时左上角背景板微露**：在 `r8_18` 实机截图中，处于 CanvasLayer 10 的 `TopLocationPanel` 左上角边缘微露于 CanvasLayer 30 圆角结算模态框后方，不影响模态窗内部阅读与操作。
5. **1440p 压测边界与 Godot 退场基线警告**：`2560x1440` 压测基于 `SubViewport` 离屏渲染采集，未连接物理 1440p 显示器实测；Godot 在自动化退出时仍会打印引擎基线资源告警（`--prologue-auto-play --movie-mode` 退场 `6 ObjectDB / 3 resources`，`--verify-edge` 退场 `15 ObjectDB / 7 resources`），不影响游玩、录屏与验收结果。
