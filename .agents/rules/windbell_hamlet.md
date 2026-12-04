# 《晨风镇物语》(jrpg_3d_slice) 项目专属规则

> 本规则仅作用于 `jrpg_3d_slice`；通用行为、模型路由、Flow/Colab、Swarm 防死锁见全局 `GEMINI.md`；HD-2D 八大 TA 宪章见 `ai-jrpg-art-ui-pipeline/references/godot4_hd2d_nextgen_pipeline.md`，本项目锁死参数见 `.agents/rules/ta_lock.md`。

## 1. 玩法、台词与工程架构红线
- **单核主干红线（R41 起生效）**：新功能与修复一律直接修改 `godot_project/core/`，**严禁再按轮次叠继承链或复制平行目录**；旧 `round25_*` ~ `round40_*` 永久冻结只读（`r40-baseline` 不可变），备份一律走 Git 分支/Tag。
- **锁定核心系统**：保留 `godot_project/core/` 的实时动作战技（300 点协奏槽/时停连携、风鸣接技、`[Space]` 闪避、三段破衡、脱战自动回复）与 8 槽位装备/晶石/任务状态机及旧档兼容；未做平衡评审严禁改动倍率与曲线。
- **锁定原版台词**：镇长莫里斯（`LOCKED_MORRIS_EXPRS = [1,0,2,1]`）与米娅（`LOCKED_MIA_EXPRS = [1,0,2,3]`）共 8 句原台词一字不动，原 `data/dialogue/act1_chapter1.json` 零改动；NPC 对话维持 2D 表情头像 + 底部框，禁止 3D 推近特写。

## 2. 实机防雷永久硬门禁（交付前必绿）
- Windows 严禁并发多开 Godot GPU；改动 `.glb`/`.png` 必先无头 `--import --quit`；跑门禁前清 `.godot/shader_cache` 与旧 JSON；严禁 `if not _scripted_enabled:` 测试分叉。
- **主验证入口**：按当前主干真玩门禁执行（`run_r43_true_play_gate.py` 或后续主干脚本；早期 R9 `--verify-3d-scenes`/`--auto-demo` 已退役）：
  1. `dialogue lint` + `glyph_audit`（`blocking_errors == 0`, `missing_glyphs == 0`）；
  2. 双向曝光与黑屏门禁：`mean_luma >= 0.16`（室内 `>= 0.24`）、`dark_ratio(<0.04) < 0.25`、**角色/道具 ROI 高光死白 `pct(luma > 0.96) < 1.5%`**；
  3. 镜头与闪烁门禁：`Camera3D` 关闭物理插值并在 `_process` 跟踪、`camera_jerk_spikes == 0`、`coplanar_zfight_pairs == 0`、`max_flicker_pixel_pct < 0.15%`；
  4. 独占真玩性能门禁：1080p 含 HUD `avg_fps >= 60`、`1% Low >= 60`、`0.1% Low >= 45`、`spikes_over_33ms == 0`、`0` 脚本/着色器报错；
  5. 冷启独立双路盲审（含 5 张魔鬼特写图与 7 条 HD-2D 一票否决，`game-auto-review-loop`）。
