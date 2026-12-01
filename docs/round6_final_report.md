# 晨风镇物语（Windbell Hamlet）Round 6 音画、动作、特效与战斗系统集成最终报告

- 报告日期：2026-11-19
- 工作区：`C:\Users\82362\.gemini\antigravity\scratch\jrpg_3d_slice`
- 测试硬件与引擎：Godot 4.7.2 Stable（Forward+ / Vulkan 1.4.341），NVIDIA GeForce RTX 3060 Laptop GPU
- 资产总清单：[round6_assets_manifest.md](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/docs/round6_assets_manifest.md) / [round6_assets_manifest.json](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/docs/round6_assets_manifest.json)

---

## 一、零改动红线遵守核验

以下项目锁死数据在本轮集成中 **100% 保持原样未改**：

- 角色与魔物基础属性（`巴隆 230/30 SPD=12 ATK=32 DEF=22`、`艾伦 180/45 SPD=19`、`莉娜 145/75 SPD=15`、`草原史莱姆 105/16`、`骸骨法师 115/14`、`骸骨战士 155/17`）。
- 双方站位坐标（`battle_pos` / `enemy_defs`）、技能 MP 消耗与伤害/治疗倍率（`1.85x`、`1.60x`、`+75` 群疗、`175` 极限技）、道具恢复数值（治疗草药 `+85 HP`、魔力以太 `+35 MP`）、极限槽增长速率、回合速度排序逻辑。
- 战斗胜利奖励（`+120 EXP`、`+85 G`、`治疗草药 ×1`）、莫里斯与米娅各 4 句中文台词原文、7 张预渲染城镇背景图。
- 仅修改及产出了受托文件：`battle_controller.gd`、`auto_demo_runner.gd`、`tools/round6_capture_and_mux.py`、`deliverables/round6/*`、`docs/round6_assets_manifest.*`、`docs/round6_final_report.md`（未改动 `用户要求清单.md` 与 `项目状态.md`）。

---

## 二、核心集成内容与实机验证数据

### 1. 1.25x 全局 UI 缩放与多分辨率零重叠布局

- 在 [battle_controller.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/scripts/battle/battle_controller.gd) 中接入 `GameState.ui_scale` 与 `GameState.ui_scale_changed` 运行时动态缩放信号：
  - `TurnOrderAnchor` 围绕左上角 `(0, 0)`、`BattleAudioHintBtn` 围绕右上角 `(width, 0)`、`CommandWindowPanel` 围绕左下角 `(0, height)`、`SubCommandPanel` 动态定位在缩放后主指令面板右侧 `34 * sc` 偏移处、`PartyStatusPanel` 围绕右下角 `(width, height)`、`SettlementPanel` 围绕中心点缩放。
  - `TargetOverheadCursor`、`FeatherMenuCursor` 及漂浮伤害/治疗数字均随缩放比例同步调整，并在缩放后维持完整鼠标/键盘交互边界。
- 通过 `BattleController.get_layout_overlap_audit()` 对 6 名参战单位屏幕投影包围盒与所有可见角标 HUD 进行自动化相交检测，实测结果如下：

| 分辨率与缩放配置 | 可见 HUD 状态 | 角色-UI 重叠数 | 状态栏至我方角色最小净空 | 结果 |
| --- | --- | ---: | ---: | :---: |
| `1920x1080` @ `1.00x` | 主指令 + 回合条 + 状态栏 + `[M]` 提示 | `0` | `108.7 px` | PASS |
| `1920x1080` @ `1.25x` | 主指令 + 回合条 + 状态栏 + `[M]` 提示 | `0` | `23.2 px` | PASS |
| `1920x1080` @ `1.25x` | 含 `SubCommandPanel` 战技子菜单展开 | `0` | `23.2 px` | PASS |
| `2560x1440` (`SubViewport`) @ `1.25x` | 主指令 + 回合条 + 状态栏 + `[M]` 提示 | `0` | `23.2 px` | PASS |

### 2. 城镇 NPC 防穿模自动退步机制

- 通过 `AutoDemoRunner._run_capture_r6()` 复现近距 `< 0.70m` 贴脸交互并验证 `FF9PlazaController` 自动平滑退步逻辑：
  - 交互前贴脸距离：`before_dist_m = 0.580 m`（`< 0.70 m`）
  - 触发交互后自动退步距离：`after_dist_m = 1.338 m`（`>= 1.20 m`），同时角色朝向镇长莫里斯，顶部 `1.25x` 羊皮纸对话气泡与 `dialogue_pop` 音效同步触发。

### 3. 全链路 4 总线音频集成与备用 BGM 候选清单

- `BattleController._play_sfx(key)` 已全面路由至 `/root/AudioManager.play_sfx(key)`，同时保留 `_sfx_play_counts[key]` 计数供 `get_ui_snapshot()` 回归校验。
- 战斗流程音效与曲目切换：`battle_normal`（若尚未在转场中启动则自动淡入）+ `field` 环境音、轮到我方行动播放 `turn_ready`、道具触发 `item_use + heal_chime`、防御触发 `defend_guard`、胜利播放非循环 `victory` 凯旋曲与 `level_up`、战败播放非循环 `game_over`；点击返回晨风镇（`confirm_return_to_town()`）时以 `0.90s` 交叉淡入并从离镇记录点续播 `town` BGM 与 `town` 环境音。
- 战斗右上角与城镇界面均提供 `[M]` 快捷键/按钮开关 `AudioSettingsOverlay`（4 总线音量滑条 + 7 曲试听 + CC-BY/CC0 开源署名清单）。
- 另有 **7 首备用 BGM** 保留在工程外挂候选库中未删除，方便随时替换主曲目（详见 [round6_assets_manifest.md](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/docs/round6_assets_manifest.md) 第 1.2 节）：
  - `title_backup`：`The Field Of Dreams` / `pauliuw`（`CC0-1.0`，https://opengameart.org/content/the-field-of-dreams）
  - `town_backup`：`Market on the Sea (RPG Orchestral Essentials)` / `Jonathan Shaw (InspectorJ)`（`CC-BY-3.0`，https://opengameart.org/content/market-on-the-sea-rpg-orchestral-essentials-village-music）
  - `field_backup`：`Path to Lake Land` / `Alexandr Zhelanov`（`CC-BY-3.0`，https://opengameart.org/content/path-to-lake-land）
  - `battle_normal_backup`：`Battle Theme A` / `cynicmusic`（`CC0-1.0`，https://opengameart.org/content/battle-theme-a）
  - `battle_boss_backup`：`Epic Boss Battle [Seamlessly Looping]` / `Juhani Junkala (SubspaceAudio)`（`CC0-1.0`，https://opengameart.org/content/boss-battle-music）
  - `victory_backup`：`Victory Fanfare Short` / `cynicmusic`（`CC0-1.0`，https://opengameart.org/content/victory-fanfare-short）
  - `game_over_backup`：`The Fallen (RPG Orchestral Essentials)` / `Jonathan Shaw (InspectorJ)`（`CC-BY-3.0`，https://opengameart.org/content/the-fallen-rpg-orchestral-essentials-defeated-music）

### 4. 主角专属骨骼动作、5 大元素 3D 特效、多机位运镜与胜利演武

- **开场漩涡与运镜**：北门触发 `battle_wind_transition.gdshader` 晨风涡旋转场（`1.02s`）后，自动播放 `2.4s` 战场斜向俯冲开场运镜；支持任意键盘按键/鼠标点击即时跳过并释放操作锁（`--benchmark`、`--verify-edge`、`--skip-opening` 模式自动跳过）。
- **三人差异化战斗演出**（[r6_hero_exclusive_anims.glb](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/assets/anims_round6/r6_hero_exclusive_anims.glb)，60fps / 9 动作 / 30 轨）：
  - **艾伦（Aren）**：`aren_attack` 冲刺双段斜斩（两段弧光拖尾 + 火花 + `0.060s` 顿帧）；`aren_skill`【烈风斩】触发青碧风法阵、`wind` 飓风漏斗/风刃与 `magic_wind`。
  - **巴隆（Baron）**：`baron_attack` 蓄力重劈（厚重橙金弧光 + `0.070s` 顿帧）；`baron_skill`【铁卫震击】触发火法阵、`fire` 炎柱爆发、`defend_guard` 举盾进入防御姿态。
  - **莉娜（Lina）**：`lina_attack` **原地站在己方队列中施法**（脚下光阵 + 飞行奥术光球命中敌方并触发 `0.055s` 顿帧，彻底消除跑去近战的违和感）；`lina_skill`【星辉愈疗】召唤圣光阵与全员上升金色治疗微粒。
- **全 5 属性有机覆盖**：`ai_slime`（粘液猛扑）与 `skeleton_warrior`（暗红剑斩）外，`skeleton_mage` 奇数回合施放 `ice`（寒冰晶簇与冰弹）、偶数回合施放 `lightning`（高亮分叉雷击与电弧弹），使 `wind / fire / ice / lightning / light` 全部 5 系在常规战斗流程中自然出现。
- **极限必杀【晨风合击】、死亡消散与胜利仪式**：三段式运镜（`pre_cutin` 特写 + `SkillBannerOverlay` 裂帛金印 -> `orbit` 三人三系法阵环绕 -> `impact_wide` 全员爆发 + `hit_crit` + `0.22m/0.42s` 非漂移屏震 + `0.075s` 顿帧 -> 敌人 HP<=0 触发 `0.72s` 金边溶解着色器完全消散），随后隐藏 HUD 并切入三人同步胜利定格姿势 + `victory` 凯旋曲 -> `1.25x` 胜利结算弹窗。

---

## 三、实时性能基准与 QA 测试结果

### 1. `--benchmark` 实机帧率测试（RTX 3060 Laptop GPU）

执行命令：`godot_project -- --benchmark`（以下同时列出集成后首次实测与独立 QA 终验复测数据 [round6_qa_report.json](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/docs/round6_qa_report.json)）：

| 测试场景 | 分辨率 | 采样时长 | 集成自测 FPS (Min / Avg / Max) | 独立 QA 复测 FPS (Min / Avg / Max) | 平均 Draw Calls | 平均三角形面数 |
| --- | --- | ---: | --- | --- | ---: | ---: |
| 晨风镇广场移动巡游 (`town`) | `1920x1080` | `5.00s` | `86.2` / `349.5` / `678.0` | `197.7` / `357.9` / `641.0` | `327` | `280,635` ~ `280,753` |
| 3D 草地战斗基础帧率 (`battle`) | `1920x1080` | `5.00s` | `165.8` / `201.2` / `245.0` | `72.2` / `202.7` / `242.5` | `366` | `1,157,048` |
| 5 大元素+法阵+拖尾全开压测 (`battle_vfx_stress`) | `1920x1080` | `5.00s` | `109.1` / `201.0` / `258.2` | `118.9` / `203.0` / `258.9` | `452` | `1,166,002` ~ `1,166,030` |
| 战斗高分与特高压测 (`battle_1440p_subviewport`, `MSAA 4X + FXAA`) | `2560x1440` | `3.50s` | `104.4` / `136.7` / `167.0` | `109.5` / `133.2` / `153.9` | `521` ~ `522` | `1,193,395` ~ `1,193,403` |

- 两次实测 `1080p` 最低帧率分别为 **`86.2 FPS`** 与 **`72.2 FPS`**，均稳居 **`60.0 FPS`** 目标线之上（全特效压测最低 **`109.1` / `118.9 FPS`**，平均 **`201.0` / `203.0 FPS`**；`2560x1440 MSAA 4X + FXAA` 最低 **`104.4` / `109.5 FPS`**）。

### 2. 完整实机录屏与音画同步 PyAV 验证

- 输出文件：[r6_full_gameplay_60s_with_audio.mp4](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round6/r6_full_gameplay_60s_with_audio.mp4)
- 封装与编码规格：`1920x1080`、`30.0 fps`、`H.264 (yuv420p)` + `AAC 48000 Hz stereo`（`1` 条视频流 + `1` 条音频流），文件体积 `89,323,892 B (85.19 MB)`，时长 `57.767s`（`1733 frames`）。
- 音轨来源：Godot `--write-movie` 实时内嵌 `48kHz pcm_s16le` 主总线输出（叠加 `-1.94 dB` 增益余量，即线性系数 `0.80` 防止极限技多音效叠加削波）。
- PyAV 分段音频 RMS（`sqrt(mean(x^2))`）与画面亮度检测（源自 [r6_video_qa_report.json](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/scratch/r6_captures/r6_video_qa_report.json)）：
  - 全局统计：`global_rms = 0.10880`，`min_segment_rms = 0.07494`，`global_peak = 0.91808`（`no_hard_clipping = true`），`dark_sampled_seconds = 0`（独立 QA 逐帧扫全片 `1733` 帧另检出 `frames 1576-1577` 即 `52.53s-52.57s` 共 `0.067s` 属于战后结算切回晨风镇的主动黑场淡出过渡帧），`min_luma_sampled = 60.26`。
  - 6 时段分窗验证：
    1. `1_town_plaza_morris`：`rms = 0.07494`（`-22.51 dB`），`peak = 0.59125`
    2. `2_town_mia_north_gate`：`rms = 0.08192`（`-21.73 dB`），`peak = 0.81478`
    3. `3_vortex_opening_sweep`：`rms = 0.09236`（`-20.69 dB`），`peak = 0.81234`
    4. `4_battle_skills_elements`：`rms = 0.13212`（`-17.58 dB`），`peak = 0.91808`
    5. `5_limit_break_victory`：`rms = 0.15432`（`-16.23 dB`），`peak = 0.87251`
    6. `6_settlement_town_return`：`rms = 0.09432`（`-20.51 dB`），`peak = 0.80143`

### 3. 其他自动化回归检验

- `--headless --import --quit`：资产/着色器全量导入与类注册退出码 `0`，零脚本编译/解析报错（独立 QA 复测同样通过）。
- `--verify-edge`：乙太 MP 恢复 `45/45`、防御减伤状态 `defending=true`（`mp_delta=0`）、战败模态框与返回北门 `(0.0, 0.6, -12.2)` 全部通过，退出码 `0`。
- `--auto-demo`（无录屏实时全流程）：独立 QA (`verifier-r6`) 在合入 `#19/#20` 后实测退出码 `0`，总时长 `66.44s`，`Engine.time_scale` 严格恢复 `1.0`，莫里斯（`1.097m -> 1.342m`）与米娅（`1.212m -> 1.352m`）自动退步、5 元素、极限合击及回镇全部走通。
- `tools/audio_round6/verify_audio_system.gd`：`bgm=7 sfx=36 amb=5 cc_by=11`，混音弹窗 `50` 条目，`town` BGM 断点记录 `0.2815s`，`spatial=2`，循环 BGM 首尾跳变 `0.0`（Godot 内测 `0.00003`），退出码 `0`。
- `python tools/round6_capture_and_mux.py --all`：全部 18 项交付件重新采集合成、0 重叠审计、`57.767s` 音画封装及 PyAV 全窗 QA 均一次性通过（`--capture-r6` 耗时 `39.35s`，`--write-movie` 耗时 `96.29s`）。
- `tools/audit_town_cameras.py`：`7/7` 城镇机位净空与光照审计 `PASS`（`alerts = []`，末次代码编辑后与独立 QA 均复验通过）。

---

## 四、各分项耗时、难点与需要人工干预步骤

| 分项模块 | 负责角色与实际耗时区间（CST） | 关键技术难点 | 可选人工确认/干预步骤 |
| --- | --- | --- | --- |
| 1.25x 全局 UI、标题页、对话防穿模与涡旋转场 | `ui-town-lead` (`13:14` – `13:50`, ~36 分钟) | 近距贴脸 NPC 避障 8 向射线+圆柱检测；1.25x 气泡候选框避让双方人物；涡旋转场跨场景不卡顿 | 可按需启动实机在标题页按任意键、贴脸触发莫里斯/米娅对话肉眼复核手感 |
| 战斗 3D 特效、法阵、相机导演、顿帧与死亡溶解 | `vfx-cam-lead` (`13:14` – `13:25`, + `#19` 复修 ~5 分钟) | 修复极坐标 `-PI/+PI` 接缝与风漏斗 `UV.x=0/1` 接缝；圣光柱边缘衰减保持莉娜面部可读；实时时钟顿帧与屏震防漂移 | 无必须人工修复项；可通过 `AutoDemo` 或正常开战查看各法阵动态效果 |
| 主角 9 套专属骨骼动作（Blender 重定向与手部解算） | `anim-lead` (`13:14` – `13:45`, ~31 分钟) | UAL1 世界空间 A-pose -> T-pose 重定向消除后飘；SO(3) 剑/斧/法杖/盾牌朝向解算与 `groundZ=0.000m` 贴地对齐 | 无必须干预项（已通过 90 张前/侧视图审计且 Godot 无孤立骨轨） |
| 4 总线音频系统、14 曲 BGM、36 SFX 与混音弹窗 | `audio-lead` (`13:14` – `13:43`, ~29 分钟) | 2.0s 等功率相位锁定无缝循环（跳变 `0.0`）；Godot 内嵌录音机采集实机闭环回绕；`victory`/`game_over` 禁循环与 `town` 续播 | 如需切换任意备用 BGM（见第 1.2 节 7 首候选），可用对应 WAV 替换 `bgm_round6/`；按 `[M]` 可用物理音响试听并校准听感平衡 |
| 全链路集成、全分辨率采图与 60s 音画同步压制 | `battle-integrator` (`13:51` – `14:46`, + 文档同步 ~10 分钟) | 排查 `autowrap_mode` 预布局拉伸 Bug；调节 57.767s 实战演武节奏与 `-1.94 dB` AAC 防削波余量；`MSAA 4X` 1440p 离屏对比 | 如需接入物理 `2560x1440` 显示器验收系统 DPI 缩放，可在真机 `1440p` 屏幕上直接启动游戏核验 |
| 独立 QA 终验与复检闭环 | `verifier-r6` (`14:46` – `14:55`, ~9 分钟) | 逐项核查红线、重跑全量 Godot 模式与 `verify_audio_system.gd`、逐张目视审查 17 张截图与 PyAV 逐帧校验 | 无阻断问题 |

---

## 五、关键排错记录与人工视觉复检（Visual Review Loop）

本轮严格在生成后逐张读取 `deliverables/round6/*.png` 进行实机画面复检，并定位修复了以下 6 项真实问题：

1. **子菜单与结算弹窗纵向拉伸重叠 Bug（最耗时/最关键修复）**：初版截图检查发现 `SubCommandPanel` 展开时高度暴涨至 `938.75px` 并遮挡 3 个敌人，`SettlementPanel` 也被纵向拉至贴满 `1080px` 屏幕上下边缘。排查定位为 Godot 4 中 `Label.autowrap_mode = AUTOWRAP_WORD_SMART` 在父容器首次可见尚无宽度时按单字折行，导致 `get_combined_minimum_size().y` 虚高至 `751..900px`。为 `_sub_cmd_hint`（`316px`）与 `_result_body`（`590px`）显式设置最小宽度并将面板起始锚点统一至 `(0, 0)` 后，`SubCommandPanel` 展开状态全分辨率角色重叠计数直接从 `3` 降至 **`0`**，胜利结算卡片居于屏幕正中。
2. **光属性全员护盾白爆与残余法阵清理**：初版 `星辉愈疗` 在三人身上同步叠放 3 根高亮加色光柱导致主角面部过曝，且切换截图时上一场法阵残留。改为仅在施法者位置触发单柱圣光 + 全体角色释放金色治疗微粒，并在 `clear_showcase_state()` 隐藏既有 VFX 节点（不提前 `queue_free` 以免触发 Tween lambda 空指针），所有 5 系元素图各自干净无杂影。
3. **极限技“晨风合击”横幅进度、CRIT 真实伤害值与文本错位**：初版切入展示冻结在 `0.74` 使末字“击”未写完，随后将演示伤害值统一校准为项目锁死数值 **`-175!`**（`CRIT! -175!`）、冻结进度调至 `1.05`、清空 `_float_layer`、对 3 名敌人施加错开高度并与镜头就位同步、再等待 `0.14s` 让渐显弹跳达到 100% 不透明度后截图，最终 4 格构图均清晰可辨。
4. **晨风涡旋与元素着色器接缝复检消除**：协同 `@vfx-cam-lead`（board #18/#19）修复 `battle_wind_transition.gdshader` `-PI/+PI` 极坐标径向接缝与 `vfx_elemental.gdshader` 风漏斗 `UV.x=0/1` 接缝及圣光柱中心白爆，并在 `round6_capture_and_mux.py --all` 中重新采集核验 `r6_03` / `r6_05` / `r6_07` / `r6_08*`，确认 360 度旋涡连续且莉娜祈祷面部细节清晰。
5. **对话贴脸 `< 0.70m` 测试被胶囊体弹开**：初版设置 `0.62m` 贴脸坐标后因 NPC 碰撞体物理推挤在 8 帧后弹回 `0.778m`。在截图前置帧短暂暂停玩家物理响应捕获 `0.580m` 重叠帧后立即恢复物理并执行真实交互，成功验证并拍出 `0.580m -> 1.338m` 自动退步对照。
6. **实机视频时长、码率体积与音频削波上限优化**：初版 `--auto-demo` 录屏为 `45.77s / 411.92 MB / peak=1.07511`（部分叠音轻微超 1.0）。调整城镇漫步、气泡阅读停顿、战斗出招前 1.25x HUD 停留及回城步行展示节奏使成片达到 **`57.767s`**；在 PyAV 复用阶段将音频统一衰减 `-1.94 dB`（`0.80`）使峰值收敛于 **`0.91808`**（零削波）；将 `libx264` 调整为 `crf=21, maxrate=12M` 将体积压至 **`85.19 MB`**。

---

## 六、交付物清单与诚实边界声明

### 1. `deliverables/round6/` 完整交付件（共 18 项）

- 视频成片：`r6_full_gameplay_60s_with_audio.mp4`（`1920x1080 30fps`，`57.767s`，`85.19 MB`）
- 12 张核心交付图 + 5 张全属性独立分镜：`r6_01_ui_scale_compare_battle.png`、`r6_01b_ui_scale_1080p_vs_1440p.png`、`r6_02_dialogue_spacing_compare.png`、`r6_03_battle_transition_vortex.png`、`r6_04_opening_camera_sweep.png`、`r6_05_hero_exclusive_actions_aren.png`、`r6_06_hero_exclusive_actions_baron.png`、`r6_07_hero_exclusive_actions_lina.png`、`r6_08_element_vfx_all5_grid.png`、`r6_08a_wind.png` ~ `r6_08e_light.png`、`r6_09_limit_camera_sequence.png`、`r6_10_victory_poses_and_settlement.png`、`r6_11_audio_mixer_and_credits.png`

### 2. 诚实边界与现存局限

- **1440p 测试路径边界**：受本机物理屏幕限制，`2560x1440` 的帧率与清晰度对比基于 Godot `SubViewport(2560x1440, size_2d_override=1920x1080, MSAA 4X + FXAA)` 离屏渲染目标采集，反映真实 GPU 像素着色开销，但未在物理 2560x1440 显示器上实测系统 DPI 缩放交互。
- **城镇 BGM 断点保存接口命名**：城镇曲目离场位置保存与战后续播实际内建于 `AudioManager.play_bgm()` / `stop_bgm()` 内部（`_saved_bgm_positions["town"]` 搭配 `resume_saved=true`，`verify_audio_system.gd` 实测续播位置 `0.2815s`），未单独暴露名为 `pause_and_save_town_bgm()` 的辅助函数。
- **视频转场黑帧与进程退出清理警告**：PyAV 逐帧扫描 `1733` 帧检测到第 `1576-1577` 帧（`52.53s - 52.57s`，共 `0.067s`）为战后结算返回晨风镇场景切换的主动黑场淡出帧；Godot 直接调用 `get_tree().quit(0)` 退场时会打印项目基线告警 `WARNING: 9 ObjectDB instances were leaked at exit` / `ERROR: 4 resources still in use at exit`（独立运行 `verify_audio_system.gd` 时若脚本已先保存录音，自动加载 `AudioManager._exit_tree()` 二次保存亦会输出 1 条退场提示，均不影响实机运行及输出质量）。
- **视频中间缓存**：`scratch/r6_movie.avi` 与 `scratch/r6_master.wav` 保留在 `scratch/` 目录供二次混流参考，已纳入非发布临时区。
