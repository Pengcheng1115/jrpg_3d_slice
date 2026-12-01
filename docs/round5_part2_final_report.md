# 第五轮 Part 2 实装与独立验收总结报告（晨风镇物语）

- **日期**：2026-11-19
- **选定美术方案**：主 UI **方案 A（晨风羊皮手账）**；普通技能横幅 **设计稿 1（古卷泼墨 · 绘本卷轴流风）**；极限必杀 `晨风合击` 全屏特写 **设计稿 2（裂帛金印 · 刀锋水墨切镜）**
- **独立 QA 终验结论**：**PASS**（`docs/round5_part2_qa_report.json`，`verification_pass = 2`，`blocking_failures = 0`，四大类全线通过）
- **零改动红线**：我方数值（巴隆 230/30、艾伦 180/45、莉娜 145/75，右侧 `x = 3.3 / 3.8 / 4.3`）、敌方数值（史莱姆 105、骷髅战士 155、骷髅法师 115，左侧 `x = -2.45 / -4.85 / -3.35`）、技能倍率与伤害公式、胜负奖励（`+120 EXP` / `+85 G` / `治疗草药 ×1`）、小镇莫里斯与米娅 8 句对白及不推近对话镜头 **100% 保持原样未改**。

---

## 一、十项实装与验收实测结果

| 验收项 | 实装内容与实测数据 | 结果 |
|---|---|---|
| 1. 统一 Godot `Theme` | `godot_project/assets/ui_round5/windbell_parchment_theme.tres`（`17,245 B`）由 `GameState._init_theme()` 全局挂载；全部窗口、按钮、字体、血蓝极限槽统一主题管理；53/53 张 UI PNG 无损导入（`compress/mode=0`），4 份核心脚本清零旧黑框 `#241D1A`/`#221B17` 与 Unicode 占位符（`⚔`/`✦`/`🛡`）。 | PASS |
| 2. 指令菜单 + 浮动光标 + CC0 音效 | 左下羊皮手账 5 项指令（攻击/技能/道具/防御/极限）配手绘透明图标 + 旁侧二级菜单；风羽叶光标平滑跟随与轻盈上下浮动；接入 6 份真实可溯源 CC0 `.ogg` 音效（移动/确认/取消/禁用告警/卷轴展开/极限爆发）。 | PASS |
| 3. 头顶光标选目标 + 3D 描边高亮 | 彻底移除敌方名字列表，在敌人/队友头顶显示下指风羽叶光标 + 紧凑羊皮名牌，`←/→` 或 `A/D` 切换（并支持鼠标悬停点击），选中目标启用 `MaterialStylizer.set_target_highlight()` 3D 金色/翠绿描边高亮，切换与取消后精准复原。 | PASS |
| 4. 头像行动顺序条 | 左上角胡桃木铜铆钉窄条 + 9 角色/怪物 `128x128` 圆形头像，敌红我绿丝带区分，当前行动者自动放大约 `1.28x` 并配太阳铜框呼吸脉动。 | PASS |
| 5. 我方状态栏 + 延迟扣血 + 低血红闪 | 3 名队友立绘框、名字、`Bitter-Bold tnum` 等宽数值、`DelayedGaugeBar`（受伤绿条瞬降、红条原地滞留 `0.22s` 后 `0.55s` 平滑缩减）；HP 低于 25% 时数字变亮绯红 `#D62828` 高频闪烁预警。 | PASS |
| 6. 极限槽流光与满槽提示 | `ui_limit_shimmer.gdshader` 顶点局部坐标斜向流光扫光；充至 100% 时双斜流光 + 太阳章脉动 + 上方独立净空提示 `★ 极限已满 · 可发动晨风合击！`。 | PASS |
| 7. 描边弹跳伤害数字 | `Bitter-ExtraBold` 粗描边（`outline_size = 9..11`）+ 物理弹跳淡出；支持普伤、暴击放大换金橙色（`CRIT!`）、治疗翠绿（`+HP`）、回蓝天蓝、未命中银白横晃（`MISS`）。 | PASS |
| 8. 毛笔技能横幅 & 极限全屏特写 | **普通技能（设计稿 1）**：胡桃木滚轴展开 `0.22s` + 5 属性手绘装饰条与圆章（风/火/冰/雷/光全套）+ `MaShanZheng-Regular.ttf` 结合标准汉字笔顺贴图真·逐笔写出 `0.45s` + 停留 `0.80s` + 收拢 `0.22s` + `sfx_skill_scroll.ogg`。<br>**极限必杀 `晨风合击`（设计稿 2）**：全屏暗场 + `Engine.time_scale = 0.06` 短暂定格（全 Tween 独立不受影响，退场与 `_exit_tree()` 强恢复 `1.0`）+ 上下金线黑墨画幅 + `-8.5°` 红金斜切裂帛带 + 艾伦/巴隆/莉娜三人立绘右侧高速切入 + `极` 字金印砸章 + 巨幅鎏金浮雕 `晨风合击` 逐笔写出 + 停留 `0.85s` + `sfx_limit_burst.ogg`。 | PASS |
| 9. 战斗胜负结算画面 | 胜利结算显示全队头像、经验 `+120 EXP`、金币 `+85 G`、道具 `治疗草药 ×1`；失败结算显示灰化头像 + `重新挑战` / `撤回晨风镇` 双按钮与光标。 | PASS |
| 10. 小镇主题统一 | `ff9_speech_bubble.gd`、`ff9_plaza_controller.gd`、`town_controller.gd` 对话气泡、交互提示与左上地名牌匾全面统一至 `windbell_parchment_theme.tres`。 | PASS |

---

## 二、性能与质量实测数据（RTX 3060 Laptop / Godot 4.7.2 Forward+）

1. **1080p 基准（`-- --benchmark`）**：
   - 小镇：`min = 163.8 / avg = 367.0 / max = 818.3 FPS`（`draw_calls = 326`, `tris = 282,324`, `0 errors`）
   - 战斗：`min = 140.0 / avg = 210.5 / max = 260.5 FPS`（`draw_calls = 354`, `tris = 1,100,350`, `0 errors`）
2. **2560x1440（1440p）实测与清晰度**：
   - 真实 `2560x1440 SubViewport`（`MSAA 4X + FXAA`，`size_2d_override = 1920x1080`）：小镇 `avg = 240.5 FPS`（`min = 67.0`）、战斗 `avg = 142.0 FPS`（`0 errors`）。
   - `r5_p2_resolution_1080p_vs_1440p.png` 2x 局部原像素实拍确认 1080p 与 1440p 下九宫格角部无拉伸畸变、中文矢量字锐利无糊边。
3. **完整自动化回归**：
   - `-- --auto-demo`：`exit = 0`，`0 errors`，`39.60s` 走完巡镇 -> 莫里斯/米娅对话 -> 出北门 -> 3v3 战斗 -> 极限技 -> 胜利回镇。
   - `-- --verify-edge`：`exit = 0`，`0 errors`，验证以太回蓝 `45/45`、防御、战败弹窗、撤回北门 `(0.0, 0.6, -12.2)`。
4. **中文零缺字与透明抠图硬门禁**：
   - `fontTools` 核验：`LXGWWenKaiGB-Regular/Medium` 覆盖全工程 `460/460` 汉字与 UI `360/360` 非 ASCII 字符（`0` 缺字）；`MaShanZheng-Regular` 覆盖全部技能与印章字 `25/25`（`0` 缺字）。
   - 全部 `20` 件套件、`9` 张行动头像、`16` 件第 8 条技能/极限透明素材在严苛公式 `(A > 20 & R > 145 & B > 135 & min(R,B) - G > 45)` 下全部 **`0 px`** 洋红残留（首轮独立验收检出 Sheet-1 的 3,343 px 残边后已全量精修、重导、重截、重录并通过二轮终验）。
5. **30 秒战斗录像核验（PyAV 全帧检测）**：
   - `deliverables/round5_part2/r5_p2_battle_ui_30s.mp4`：`1920x1080`，`H.264 (yuv420p)`，`30.0 FPS`，`929` 帧，`30.967s`，`44,436,358 B`，`0` 黑屏帧（`min_luma = 64.39`），`0` 坏帧。

---

## 三、素材与开源授权清单（详表见 `docs/round5_ui_assets_manifest.md`）

### 字体与笔顺数据（均随包保留原版许可文件于 `godot_project/assets/fonts/round5_ui/`）
| 类型 | 名称与版本 | 文件 | 来源 URL | 授权协议 |
|---|---|---|---|---|
| 正文/界面中文字体 | 霞鹜文楷 GB (`LXGW WenKai GB`) v1.530 | `LXGWWenKaiGB-Regular.ttf` / `Medium.ttf` | https://github.com/lxgw/LxgwWenkaiGB/releases/tag/v1.530 | `SIL OFL-1.1` (`LXGWWenKaiGB-OFL.txt`) |
| 数字/伤害浮字字体 | `Bitter` v3.021（原生 `tnum` 等宽） | `Bitter-Bold.ttf` / `ExtraBold.ttf` | https://github.com/google/fonts/tree/main/ofl/bitter | `SIL OFL-1.1` (`Bitter-OFL.txt`) |
| 技能毛笔书法字体 | 马善政毛笔楷书 (`Ma Shan Zheng`) v2.003 | `MaShanZheng-Regular.ttf` | https://github.com/google/fonts/tree/main/ofl/mashanzheng | `SIL OFL-1.1` (`MaShanZheng-OFL.txt`) |
| 汉字笔顺轨迹数据 | `hanzi-writer-data` v2.0.1（衍生自 Make Me a Hanzi） | 构建时读取，贴图落盘 `skill_banners/calligraphy/` | https://github.com/chanind/hanzi-writer-data | `Arphic Public License` (`HanziWriterData-ARPHICPL.txt`) |

### 音效（全部 `CC0-1.0`，随包保留原版许可文件于 `godot_project/assets/audio/ui_round5/`）
| 项目文件 | 用途 | 原始来源包与原文件名 | 来源 URL | 授权协议 |
|---|---|---|---|---|
| `sfx_cursor_move.ogg` | 指令/目标切换 | Kenney Interface Sounds v1.0 (`select_001.ogg`) | https://kenney.nl/assets/interface-sounds | `CC0-1.0` |
| `sfx_confirm.ogg` | 菜单确认点击 | Kenney Interface Sounds v1.0 (`confirmation_001.ogg`) | https://kenney.nl/assets/interface-sounds | `CC0-1.0` |
| `sfx_cancel.ogg` | 取消返回 | Kenney Interface Sounds v1.0 (`back_004.ogg`) | https://kenney.nl/assets/interface-sounds | `CC0-1.0` |
| `sfx_invalid.ogg` | 禁用/不足警告 | Kenney Interface Sounds v1.0 (`error_007.ogg`) | https://kenney.nl/assets/interface-sounds | `CC0-1.0` |
| `sfx_skill_scroll.ogg` | 技能卷轴展开 | Kenney Interface Sounds v1.0 (`open_002.ogg`) | https://kenney.nl/assets/interface-sounds | `CC0-1.0` |
| `sfx_limit_burst.ogg` | 极限技爆发 | OpenGameArt `80 CC0 RPG SFX` by rubberduck (`spell_01.ogg`) | https://opengameart.org/content/80-cc0-rpg-sfx | `CC0-1.0` |

---

## 四、如实说明的实现边界（不隐瞒、不顶替）

1. **暴击 / `MISS` 样式与确定性战斗公式**：按「战斗逻辑和数值不动」要求，未在原确定性伤害公式中注入随机暴击或随机闪避 RNG；但 `PopupNumberLabel` 与 `_spawn_floating_text()` 已完整实装普通、暴击（放大+金橙+`CRIT!`）、治疗（翠绿）、未命中（`MISS` 横晃淡出）四套样式（其中极限技/高倍率攻击直接走暴击样式，并保留 `spawn_showcase_number()` 演示接口，在 `r5_p2_battle_05_enemy_action.png` 中实机展示四态）。
2. **真·按笔顺逐笔写出的动态技能名边界**：游戏内实装技能与 5 属性展示共 8 组技能名（`烈风斩`、`星辉愈疗`、`铁卫震击`、`晨风合击`、`火焰斩`、`寒冰箭`、`雷霆闪`、`圣光破`）均使用 `hanzi-writer-data` 标准笔顺 + `MaShanZheng-Regular.ttf` 预烘焙高精度逐笔贴图实现真正的逐字逐笔书写；若未来运行时动态传入未烘焙的新技能名，自动回退至 `MaShanZheng-Regular.ttf` 柔扫动画确保无报错（若要新增技能也实现真逐笔，仅需在 `build_brush_stroke_maps.py` 列表加一行重跑即可）。
3. **30 秒实机录像为纯视频流**：Godot `--write-movie` 录屏模式在本机未输出同步音轨，因此 `r5_p2_battle_ui_30s.mp4` 为纯视频流（`audio_streams = 0`）；6 份 CC0 `.ogg` 音效在真实游玩时全部实时触发，并已由独立验收通过 PyAV 逐一解码验证有效。
4. **1440p 帧率测量条件**：本机 RTX 3060 笔记本物理显示器为 `1920x1080`，且原 `game_state.gd` 在 `--benchmark` 模式下固定窗口为 `1920x1080`；独立验收已额外使用真实 `2560x1440 SubViewport`（MSAA 4X + FXAA）离屏实测确认小镇 `240.5 FPS`、战斗 `142.0 FPS`，并在 `r5_p2_resolution_1080p_vs_1440p.png` 实拍验证清晰度。
