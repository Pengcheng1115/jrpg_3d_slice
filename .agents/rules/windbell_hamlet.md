# 《晨风镇物语》(Windbell Hamlet) 项目专属规则

> 本规则仅作用于 `jrpg_3d_slice` 项目目录；通用行为与多智能体防套娃约束见全局 `GEMINI.md`。

## 1. 玩法、数值与台词红线（美术与 UI 轮次不可更改）
- **战斗数值与回合机制锁定**：严禁擅自修改 `battle_controller.gd` / `game_state.gd` 中的角色/怪物 HP、MP、ATK、DEF、SPD、技能倍率、道具效果、行动条速度排序、共享极限槽机制或“我方固定站在右侧、敌方固定站在左侧”的站位规则。
- **城镇剧情台词锁定**：镇长莫里斯（`[1,0,2,1]`）与面包少女米娅（`[1,0,2,3]`）共 8 句原中文台词必须一字不动保留；城镇 NPC 对话沿用 FF9 式头顶气泡 + 2D 表情头像，保持固定机位（禁止 3D 推近特写）。

## 2. 资产与 UI 视觉基线
- **全员 3D 模型 v3**：城镇与战斗活跃场景仅加载 `res://assets/chars_v3/v3_*_ai.glb` 与 `res://assets/monsters_v3/v3_*_ai.glb`（严禁回退 `chars_v2` / `monsters_v2` / KayKit 角色怪物）；城镇（晨风镇）采用第九轮全 3D 风格化箱庭架构（`morningwind_town_3d_builder.gd` + `ff9_cloud_sky.gdshader` + 单机位平滑跟随 3D 相机，支持 `[V]` 键实时切换 `1A 暖阳卡通` / `1B 微缩箱庭`），战斗远景保留 `2560 x 1440` Real-ESRGAN 无损 PNG（`compress/mode = 0`）。
- **第五轮 UI 主题锁定**：采用已选定的 **方案 A（晨风羊皮手账）**——统一通过 `Godot Theme`（`windbell_parchment_theme.tres`）管理窗口、按钮、字体与城镇气泡/地名框；主中文字体 `霞鹜文楷 GB`（SIL OFL-1.1）+ 数字字体 `Bitter`（`tnum` 等宽）+ `马善政毛笔楷书` 等可商用开源字体及 `CC0` 音效须随包附带许可清单。

## 3. 验证与交付门槛
- 重大改动后必须在本地实机严禁并发多个 Godot GPU 进程、按顺序跑通：
  1. `python tools/dialogue/lint_dialogue.py` 与 `python tools/verify_prologue_glyphs.py`（`blocking_errors = 0`，`missing_glyphs = 0`）
  2. `E:\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe --path godot_project --headless --import --quit`
  3. `-- --verify-3d-scenes`（`docs/verify_3d_scenes_report.json`：`floating_props = 0`，`uncollided_solid_props = 0`，`camera_hard_cuts = 0`，`companion_wall_clips = 0`）
  4. `-- --benchmark`（`1920 x 1080` 与 `2560 x 1440` 下 UI 清晰不变形，RTX 3060 实机 `>= 60 FPS`）
  5. `-- --auto-demo`、`--headless --verify-edge` 与 `-- --prologue-auto-play`（`exit = 0`，`0` 报错，无缺字方框）


## 0. 模型使用规则（2026-11-21 用户指定，全项目长期生效）
- **主模型 / 编排模型**：`gemini-4-neon-xhigh`（Neon xhigh）。负责理解需求、拆分任务、美术与设计判断、汇总结论。
- **路由 / 子任务模型**：`gemini-4-hydrogen-xhigh`（Hydrogen xhigh）。`/swarm` 的各个 worker、写代码、改 bug、跑测试与验证脚本、批量处理素材等执行类工作，一律路由给它。
- 不再默认使用 Carbon（`gemini-4-carbon`）：它速度最慢（约 42 tok/s、首字约 19 秒），只有用户明确要求时才用。
- 每一轮开工时在 `项目状态.md` 里写明本轮实际使用的主模型和子任务模型；如果某个模型不可用，先换同档位模型继续，并在结论里说明，不要停下来等。


## 4. 实机防雷永久硬门禁（2026-11-24 第二十一轮试玩复盘固化，全项目长期生效）
详细规范见 `docs/实机防雷检测规范.md`。凡涉及 3D 场景、镜头、光照、交互或渲染改动的轮次，交付用户试玩前**必须**额外跑通以下真实游玩防雷门禁（严禁使用跳过运行期分支的测试后门如 `if not _scripted_enabled:`）：
1. **全入口进出与黑屏门禁**：真实 `Input.parse_input_event` 按 `E` 进出全部室内门并在室内用真实 `WASD` 走动与误按切层热键，实拍 GPU 帧断言零误瞬移、`mean_luma >= 0.16`、`dark_ratio(<0.04) < 0.25`、`rgb_std >= 0.06`。
2. **镜头 `_process` 平滑门禁**：`Camera3D` 及其 Pivot 必须关闭 `physics_interpolation_mode = OFF` 并在 `_process` 跟踪 `get_global_transform_interpolated()`；连续 300 渲染帧零冻帧、零距离突跳（`< 0.25m`）、`camera_jerk_spikes == 0`。
3. **素材闪烁与 Z-Fighting 双重门禁**：严禁使用 `SHADOWS_ONLY`/`visible` 二值切换遮挡建筑（须改平滑 `transparency` 渐变）；静态共面 Z-Fighting 对 `== 0`，真 GPU 连拍高频 `A->B->A` 像素闪烁 `< 0.15%`、`binary_visibility_pops == 0`。
4. **诚实真玩性能门禁（含 HUD、无作弊预热）**：真实 `play` 窗口含 360° 转视角与进出室内实测 `avg_fps >= 60`、`1% Low >= 60 FPS`、`0.1% Low >= 45 FPS`、`spikes_over_33ms == 0`。
5. **独立看图终审**：全部室内/外景实拍图与帧耗时曲线须由独立视觉子代理核验 PASS 后才可交付用户。


## 5. AI 生图通道规则（2026-11-25 用户指定，全项目长期生效）
- 后续凡需要 AI 生图（概念图、贴图、角色三视图/精灵母版、道具参考图、UI 效果图等），**默认统一优先调用 Google Flow 通道（优先 `flow` / `gflow` CLI 若已安装；当前本机已装 `antigravity-flow` 插件，通过内置 `browser` 子代理驱动 `https://flow.google.com/` ULTRA 账号 `Nano Banana 2.1`，0 credits 零额外扣费）**，不再默认调用按次计费的 Vertex AI API。
- 如用户后续另行安装了独立 `flow` / `gflow` 命令行工具，则直接通过该 CLI 触发 Google Flow 生图并记录产物路径。


## 6. Godot GPU 与 Swarm 防卡死硬检测规矩（2026-11-26 用户指定，长期生效）
1. **Swarm 必挂 `swarm-monitor` 防静默死锁**：本项目中凡启动 `/swarm`（>= 2 名 Worker），Coordinator 开工即同步挂载 `flash` 模型的 `swarm-monitor`（巡检间隔 `4~5` 分钟），自动检测“全员 `waiting/stopped` 假死”“`@mention` 拼错 Roster 名无人唤醒”“单 Worker 卡死 > 10 分钟”；交付前连同所有 Worker 一并 `kill` 清理。
2. **Godot 4.7.2 GPU 串行与硬超时**：
   - Windows 上严格单进程串行跑 Godot GPU（严禁双开并发锁死显卡驱动）；
   - 每次跑 `verify_gate` / `capture_showcase` 前，Runner 脚本必须先清理 `godot_project/.godot/shader_cache`、删除旧版结果 JSON，并使用控制台版 `Godot_v4.7.2-stable_win64_console.exe`；
   - Runner 内所有 `subprocess` 调用必须带硬超时（如单次 Godot 门禁 `<= 420s`、展拍 `<= 300s`），外层 `run_command` 必须带 `NotificationTimeoutSeconds`（`360~600s`），超时或非零崩溃直接杀进程报错、绝不静默卡死或读取过期 JSON 假通过。
3. **卡死自查闭环**：一旦收到超时提醒或发现看板 > 8 分钟无新消息，主代理立即用 `Get-Process` 检查 `Godot*` / `python` 存活及日志输出时间，30 秒内判定“正常长跑”还是“死锁/僵死”，僵死立即清理重启并向用户同步状态。
