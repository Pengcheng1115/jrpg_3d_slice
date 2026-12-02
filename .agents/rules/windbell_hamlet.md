# 《晨风镇物语》(Windbell Hamlet) 项目专属规则

> 本规则仅作用于 `jrpg_3d_slice` 项目目录；通用行为与多智能体防套娃约束见全局 `GEMINI.md`。

## 1. 玩法、数值、台词与工程架构红线
- **R35+ 实时动作战技与模块化养成基线**：当前主线战斗与养成系统基于 R35 起建立的实时动作战技引擎（`CombatEngine`：`R35CombatEngine` ~ `R40CombatEngine`，由 `godot_project/core/` 承接）与模块化 8 槽位成长/任务状态机（`RPGState`：`R35RPGState` ~ `R40RPGState`，涵盖 `weapon/offhand/head/body/hands/feet/acc1/acc2` 8 装备槽、晶石槽、4 人小队、300 点协奏槽/时停连携、风鸣接技、`[Space]` 闪避、三段破衡连击、脱战自动回复、任务链与 7 域传世路碑快速传送，支持存档向下兼容）；严禁在未做数值平衡评审的情况下擅自破坏核心战斗倍率、成长曲线与存档兼容性（早期回合制 `battle_controller.gd` 已退役）。
- **城镇剧情台词锁定**：镇长莫里斯（`LOCKED_MORRIS_EXPRS = [1,0,2,1]`）与面包坊主米娅（`LOCKED_MIA_EXPRS = [1,0,2,3]`）共 8 句原中文台词（`LOCKED_MORRIS_LINES` / `LOCKED_MIA_LINES`）必须一字不动保留；城镇 NPC 对话采用 2D 表情头像 + 底部对话框（单通道 `physical_keycode` 防抖），保持平稳跟随机位（禁止 3D 推近特写）。
- **永久工程架构红线（R41 起生效）**：**以后新功能与修复直接修改 `godot_project/core/`，严禁再按轮次叠继承链；旧 `round25_*` ~ `round40_*` 永久冻结只读。** 备份一律使用 Git 分支与 `tag`（基线 `r40-baseline`），严禁再复制 `backups/` 目录。

## 2. 资产与 UI 视觉基线
- **HD-2D `128x128` 精灵表与多层级立体世界管线**：城镇、野外与战斗活跃角色/NPC/怪物均使用 HD-2D `128x128` 单元格 Mip-0 精灵表（`6x4` / `8x4`、`filter_nearest`、`r39_hd2d_sprite.gdshader` 2.5D 法线浮雕与 `BattleSpriteActor`，按真实身高 `1.56m–1.80m` 及 Boss 缩放校准 `world_pixel_size_m`）；世界采用多层级立体晨风镇与无缝大陆大地图（海港、崖壁中城、主城广场/圣堂/风车、北郊、翡翠高地、南湾群岛、东境商道、西境古磨坊风脉遗迹），保留 `ff9_cloud_sky.gdshader` / `ff9_water.gdshader` 与平滑跟随 3D 相机；严禁回退已归档的 `chars_v3` glb / `chars_v2` / `monsters_v2` / `monsters_v3` / KayKit 等旧 3D 模型与 `morningwind_town_3d_builder.gd`。
- **UI 视觉基线与字体规范**：自 R42 起全游戏（探索、对话、商店、养成、战斗）统一采用 **方案 A〈风铃金箔手札 · 晴日浅光版〉**（`UITheme` `design_A_light`，独立配置于 `res://data/round42/r42_ui_theme_tokens.json`：浅暖羊皮纸 `#FCF8EE` / `#FBF6EA @ 0.88` + 轻香槟金细框 `#C2A673`/`#D8AD5A` + 浅海风青釉主按钮 `#DDF2F4` 配深海茶字 `#1B4A54` + 深胡桃墨字 `#3A2B1F`，最小字号 `>= 14px`、方形稀有度图标框，严禁回退旧蓝白 SaaS 或深蓝战斗割裂态）；全员主角与镇民 NPC 描边锁定 **方案 B（方案 2：`0.8px` 衣色 Sel-out 柔化描边，`outline_unify_mode = 2`）**；主中文字体 `霞鹜文楷 GB`（SIL OFL-1.1）+ 数字字体 `Bitter`（`tnum` 等宽）+ `马善政毛笔楷书` 等可商用开源字体及随包 `CC0` 音效须保持完整许可清单与 0 缺字。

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
