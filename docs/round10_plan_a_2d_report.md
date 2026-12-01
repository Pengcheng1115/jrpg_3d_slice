# 第十轮：方案 A 2D 横版完整样板验收报告

**验收日期**：2026-11-20  
**验证环境**：Windows 11 / NVIDIA GeForce RTX 3060 Laptop GPU / Godot v4.7.2.stable (Vulkan Forward+, 1920x1080, 关闭 VSync)  
**主入口配置**：`godot_project/project.godot` 已切换为 `run/main_scene="res://scenes/town_2d/morningwind_plaza_2d.tscn"`  
**验收结论**：**PASS（实机 E2E 全流程 0 引擎报错、0 脚本警告、0 缺字、视觉门禁全部达标）**

---

## 1. 门禁与自动化测试实测结果

| 检验项 | 执行命令 / 路径 | 实测结果 |
| :--- | :--- | :--- |
| 剧本一致性校验 | `python tools/dialogue/lint_dialogue.py` | **PASS**（56 场景 / 1674 节点，`blocking_errors = 0`） |
| 序章全量字形核验 | `python tools/verify_prologue_glyphs.py` | **PASS**（1083 个非空白字符，缺字 `0`） |
| 2D 专项字形核验 | 扫描 `scripts/town_2d/`、`scripts/battle_2d/`、`scripts/visual/paper_puppet_2d.gd`、`scripts/qa/verify_plan_a_2d_slice.gd`、`scenes/town_2d/`、`scenes/battle_2d/` | **PASS**（`LXGWWenKaiGB-Regular.ttf` 455 字符缺字 `0`；`MaShanZheng-Regular.ttf` 376 中文字符缺字 `0`） |
| 资源与脚本无头导入 | `Godot_v4.7.2-stable_win64_console.exe --path godot_project --headless --import --quit` | **PASS**（退出码 `0`，0 解析/导入报错） |
| 实机 1080p 全流程 E2E | `Godot_v4.7.2-stable_win64_console.exe --path godot_project -- --slice-2d-e2e` | **PASS**（总耗时 **37.22 s**，退出码 `0`，`errors = 0`，引擎 `ERROR/SCRIPT ERROR = 0`） |
| 对比板与角色审计拼图 | `python tools/plan_a_2d/build_comparison_sheets.py` | **PASS**（生成 `old_3d_vs_new_2d_compare.png` 与 `character_consistency_audit.png`） |
| 后台进程清理检查 | `Get-Process` 核查 Godot 残留 | **PASS**（残留 Godot 进程数 `0`） |

---

## 2. 性能与交互实测指标（来源：`deliverables/round10_plan_a_2d/qa_metrics.json`）

### 2.1 帧率与渲染负载（1920x1080 无 VSync）

| 场景阶段 | 采样时长 / 帧数 | min_fps | avg_fps | max_fps | 平均 Draw Calls | 平均 Primitives |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 2D 晨风镇跑图 (`morningwind_plaza_2d`) | 2.80 s / 2320 帧 | **162.5** | **828.5** | 3105.6 | 23 | 476 |
| 2D 草坡战斗静态含浮尘粒子 (`idle_with_particles`) | 2.00 s / 666 帧 | **176.8** | **332.7** | 446.6 | 286 | 3566 |
| 2D 草坡战斗含特效打击 (`combat_with_vfx`) | 1655 帧（排除截图 I/O 与顿帧） | **86.1** | **315.9** | 503.0 | 300 | 4040 |

### 2.2 城镇 -> 战斗转场耗时 (`transition_ms`)

- **全转场总耗时 (`total_transition_ms`)**：`1198.4 ms`（含 1.02 s 晨风漩涡 Shader 渐入渐出动画）
- **场景切换完成时刻 (`scene_switch_ms`)**：`1195.5 ms`
- **Phase A 首帧 GPU 着色器编译尖峰 (`phase1_peak_frame_ms`)**：`351.0 ms`（`battle_wind_transition.gdshader` 使用 `hint_screen_texture` 实时屏幕采样，未触发 CPU `get_image()` 显存回读）
- **场景同步加载单帧耗时 (`scene_load_frame_ms`)**：`325.8 ms`（`change_scene_to_file` 同步加载 `battle_scene_2d.tscn` 与 2D 纹理）

### 2.3 对话礼貌间距、风车与闭环验证

- **莫里斯礼貌退步间距**：触发前 `121.9 px` -> 退步后 `182.0 px`（退步 `+60.1 px`）
- **米娅礼貌退步间距**：触发前 `121.4 px` -> 退步后 `182.0 px`（退步 `+60.6 px`）
- **气泡遮挡与越界检查**：`bubble_overlap_count = 0`、`bubble_oob_count = 0`、`placeholder_count = 0`、`missing_exact_portraits_count = 0`
- **大风车顺时针旋转**：`WindmillBlades` 在 `0.30 s` 内旋转 `+0.108 rad`
- **全流程节点覆盖**：`visited_scenes = ["P0_S01", "P0_S02", "P0_S03"]`，`visited_cgs = ["cg_p0_01_mia_charm", "cg_p0_02_wind_resonance"]`，`cg_tab_toggle_verified = true`，`completion_overlay_verified = true`，`return_free_roam_verified = true`（最终状态 `prologue_stage = "slice_free_roam"`、`town_spawn_mode = "north_return"`）

---

## 3. 实机截图与对比大图视觉审查结论

已通过 `read_file` 逐一检查以下全部 9 张 1080p 实机截图及 2 张对比审计大图：

1. **`01_town_fountain_morris.png`**（喷泉广场与镇长莫里斯）：2D 手绘街景、远景晴空视差与斜阳花瓣层次完整；莫里斯（214 px）与艾伦（204 px）脚底精准贴合石板大道（y=1006），人物与木门/喷泉/长椅比例协调；`FF9SpeechBubble` 尾巴精准指在莫里斯头顶上方，不遮挡人物且完全居屏内；大风车扇叶精准对齐塔顶木盘且不触及屏幕顶边。
2. **`02_town_bakery_mia_bubble.png`**（面包铺与米娅礼貌退步）：艾伦自动后退至 `182.0 px` 站位，米娅（194 px）与面包杂货铺柜台、木门尺度协调，气泡框清晰不挡脸。
3. **`03_cg01_mia_charm.png`**（重绘版 CG01）：`EventCgOverlay` 无兜底、无缺字，画面中米娅与艾伦的发色、眼色、蓝围巾、银胸甲/肩甲、天蓝裙与姜黄围裙和原始头像/立绘 100% 一致，且 `[Tab]` 隐藏/恢复 UI 实测通过。
4. **`04_town_north_gate_party.png`**（北门石拱三人汇合）：艾伦、巴隆（226 px）、莉娜（192 px）三人并肩立于 `359 px` 高北门石拱前，比例统一，前景木桶花丛与背景城门层次分明。
5. **`05_battle_cmd_target.png`**（2D 草坡战斗与目标高亮）：我方右阵朝左、敌方左阵朝右站位清晰；逆流史莱姆、狂化灰狼、骸骨战士无紫边/白边；目标头顶悬浮箭头与暖金轮廓高亮清楚；经第二轮修复后右下状态栏 `巴隆 MP 30/30`、`艾伦 MP 45/45`、`莉娜 MP 75/75` 完整留白无压边。
6. **`06_battle_skill_banner.png`**（【烈风斩】卷轴与打击演出）：顶部羊皮纸卷轴毛笔字 `烈风斩` 清晰，艾伦前冲贴近骸骨战士并打出双段 `-22` 跳字与受击闪白、风属性绿色粒子火花，且 `battle_2d_vfx.gd` 刀光多边形三角化报错已清零。
7. **`07_cg02_wind_resonance.png`**（重绘版 CG02 源初共鸣）：巴隆（绿金面甲盔战锤圆盾）、莉娜（金发双马尾红披肩青晶法杖）、艾伦（风缠长剑）与圆润双芽史莱姆、灰狼同框，人设与头像、2D 立绘完全一致。
8. **`08_battle_limit_cutin.png`**（【晨风合击】裂帛金印全屏特写）：红金斜切飘带、鎏金 `极` 印章、立绘三人组特写、黑边遮幅与速度线同步呈现，冲击感饱满。
9. **`09_battle_victory.png`**（胜利姿态与羊皮纸结算面板）：经位置左移修正后，结算面板完整避开右侧三人组，巴隆、艾伦、莉娜胜利姿态全部清晰露出；后续触发 `P0_S03_019..END_SCENE`、展示「方案 A 样板试玩完成」弹窗并顺利返回 `slice_free_roam` 自由漫步。
10. **`old_3d_vs_new_2d_compare.png` 与 `character_consistency_audit.png`**：旧版第 9 轮全 3D 与新版方案 A 2D 同场景对比画风蜕变显著；7 位核心角色/怪物（艾伦/巴隆/莉娜/莫里斯/米娅/狼/史莱姆）在「原始头像 -> 黑/羊皮纸双底抠图立绘 -> 1080p 实机截图局部 -> 重绘事件 CG」四列对照下无白边、紫边或人设漂移。

---

## 4. 关键修正记录（本轮验证驱动）

- 修复 `godot_project/scripts/town_2d/morningwind_plaza_2d_controller.gd` 第 315 行未标注数组元素类型导致 Godot 4.7 `Variant` 推导失败，及 `morningwind_plaza_2d.tscn` 第 76/81 行 `PackedColorArray(Color(...))` 语法解析错误（由 `@town-2d` 修复）。
- 修复 `godot_project/scripts/battle_2d/battle_2d_controller.gd` 缺失 `_party_ui_refs` 声明（由 `@battle-2d` 修复）。
- 修复 `godot_project/scripts/battle_2d/battle_2d_vfx.gd` `_SlashArc2D._draw()` 末梢内径越界引发的 `Invalid polygon data, triangulation failed` 引擎报错，优化右下状态栏高度避免 `MP` 文字贴底边，并左移胜利结算面板避免遮挡巴隆（由 `@battle-2d` 修复并已二次全量复跑通过）。

---

## 5. 诚实边界与已知限制

1. **转场首帧着色器编译尖峰**：`battle_wind_transition.gdshader` 已改用 GPU `hint_screen_texture` 实时屏幕采样并移除 CPU 显存回读，但首次触发转场仍观测到 `351.0 ms` 单帧耗时（Shader 首帧编译）与 `325.8 ms` `change_scene_to_file` 同步场景加载耗时；如后续需消除该短峰，可在城镇预加载阶段对转场 Shader 进行 1 帧不可见预热并改用 `ResourceLoader.load_threaded_request` 异步预加载战斗场景。
2. **样板覆盖边界**：本轮仅将方案 A 垂直切片（T1 晨风镇 `morningwind_plaza_2d.tscn` 与镇外草坡战 `battle_scene_2d.tscn`，剧情 `P0_S01` ~ `P0_S03`）重建为 2D 横版；第 8/9 轮的 `D1 北风古磨坊` (`d1_old_mill.tscn`)、Boss 战 `p0_s05_ranger_captain` 及 `cg_p0_03` ~ `cg_p0_06` 未在本轮改造为 2D 场景。
3. **测试硬件与模式边界**：实机数据均在 RTX 3060 Laptop GPU（1920x1080 Vulkan Forward+，关闭 VSync）的 `--slice-2d-e2e` 剧情闭环运行中实测取得；未在核显/低端机器复测，且独立 `--benchmark-2d`（`story_mode=false`）未单独覆写 `qa_metrics.json`（但核心 FPS 与转场耗时指标均已在 `--slice-2d-e2e` 中实测记录）。
