# 《晨风镇物语》(Windbell Hamlet) 第九轮工程与验收报告：序章全 3D 箱庭场景重构

> 生成时间：2026-11-20  
> 目标指令：`/goal 按照1做出序章的场景`（采用方案 1：将序章场景彻底升级为全 3D 风格化箱庭环境 + 单机位平滑跟随相机 + 双视觉预设实时切换，彻底根治 2D 贴图背景带来的穿模与视角抖动）

---

## 一、之前穿模与视角抖动的根本原因及根治方案

| 问题现象（第八轮实机反馈） | 根本原因诊断 | 第九轮（方案 1 全 3D 箱庭）根治实现 | 实机核验结果 |
|---|---|---|---|
| **城镇建筑/喷泉/楼梯穿模** | 旧版采用 `SCREEN_UV` 2D 预渲染背景贴图，图片像素无真实逐像素深度缓冲，仅靠简化透明代理盒粗略挡路，角色走近建筑边缘即发生遮挡错位与穿模 | 新建 [morningwind_town_3d_builder.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/scripts/town/morningwind_town_3d_builder.gd)，用真实 3D 建筑、喷泉、石阶、城门与围栏拼装完整晨风镇，具备硬件级深度遮挡与 `57` 个精确物理碰撞体 + `3` 组 `ConvexPolygonShape3D` 石阶斜坡 | `83` 个地面单元 `0` 悬空；`43` 个实体模型 `0` 漏碰撞；`30 / 30` 路点无阻滞通行 |
| **跨区硬切镜头与转向跳变** | 旧版按 7 个固定机位分区（`cam_01..07`）硬切镜头，且切换瞬间方向锁存（Direction Latch）与新相机坐标系冲突 | 升级 [ff9_plaza_controller.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/scripts/town/ff9_plaza_controller.gd) 为**单一连续平滑跟随 3D 相机**（固定 `yaw = 0 deg`，指数阻尼 `CAM_DAMP_SPEED = 8.5` + 物理射线防遮挡），保留 `ZONE_LABELS` 仅作地名横幅触发 | `5,174` 帧采样 `camera_hard_cuts = 0`、`direction_latch_snaps = 0`（最大单帧位移 `0.114 m`、角速度差 `0.189 deg`） |
| **高刷屏角色移动微抖动与脚底飘浮** | `CharacterBody3D` 默认按 60Hz 物理帧步进，在高于 60Hz 的渲染帧率下产生肉眼可见的微步进抖动 | 升级 [town_player.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/scripts/town/town_player.gd) 引入 `_visual_root` 60Hz -> 渲染帧率子帧插值（`Engine.get_physics_interpolation_fraction()`）与 `get_smooth_position()`，并在 [material_stylizer.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/scripts/visual/material_stylizer.gd) 为全员挂载柔和脚底接触阴影圆盘 | 移动与跟拍丝滑连续，全员脚底贴地扎实 |
| **旧风车底层副本同伴卡墙、道具穿模与 Zone 3 镜头跳变** | [d1_old_mill_controller.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/scripts/dungeon/d1_old_mill_controller.gd) 部分地面木桶/齿轮散件未挂碰撞盒，窄门处同伴直线跟随易擦墙，Zone 3 凯伏击演出焦点未做阻尼过渡 | 为全部实体地面道具补齐 AABB 碰撞体 + 壁画/Boss 护栏碰撞，重写 `_update_party_follow()` 门洞导流滑动逻辑，并对 `_cam_focus_cur` 施加平滑阻尼过渡 | `17` 处地面道具 `0` 漏碰撞；`7 / 7` 路点 `companion_wall_clips = 0`；Zone 3 `0` 硬切（最大角差 `0.084 deg`） |
| **Boss 齿轮战场火把与草丛穿模** | [battle_controller.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/scripts/battle/battle_controller.gd) 巨型齿轮缺少轴承底座、墙面火把靠近齿圈、草丛偶有穿靴底 | 新增 `GearAxleMount_1..3` 钢铁轴承支座，火把外移至 `(+-8.55, 2.65, -8.92)` 与 `(+-10.90, 2.65, -5.80)` 彻底避开齿圈，全员战斗单位绑定 `0.90 m` 半径草丛剔除区 | 视觉审查 `ALL PASS`，无悬空齿轮或穿模草叶 |

---

## 二、序章四大全 3D 场景与双风格实时切换（`[V]` 键）

### 1. 序章四幕全 3D 实机场景覆盖
1. **晨风镇全 3D 箱庭（`P0_S01`–`P0_S02`）**：中央双层砂岩喷泉 + 黄铜风铃尖塔、东侧黄棚面包铺（`building_market_yellow.glb` + 烘焙柜台与多层面包篮）、西南红顶酒馆庭院、西北蓝顶铁匠工坊、镇长宅邸（`building_home_A_blue.glb`）、东北高台红顶大风车（`scale = 3.55`，正面四叶实时旋转帆翼 + 低矮观景石栏）以及北门城垣拱门（`mod_stone_wall_door.glb` + 两侧石柱火炬与迎风旗帜）。同时为城镇 NPC 实装自然垂臂待机姿态（`_apply_relaxed_npc_idle`），彻底告别僵硬 T-pose。
2. **镇外草原 3D 战场（`P0_S03`）**：`Terrain3D` 起伏草坡 + 远景山脊渐隐草海 + 野花簇 + 脚底 `0.90 m` 草丛剔除圈，巴隆/亚伦/莉娜右侧迎战狂化灰狼与硬面包史莱姆。
3. **旧风车底层 3D 地牢（`P0_S04`–`P0_S06` Zones 1–3）**：Zone 1 入口大厅（左侧 `(-3.95, 0.0, 4.60)` 砂岩浮雕 + 5 根凸出黄铜风琴管 + 斜向局部青苔的奥菲斯壁画，避开石柱盾饰）、Zone 2 齿轮中庭（Boss 战前对峙）、Zone 3 深处凯雷光伏击与烟雾弹撤离现场。
4. **旧风车齿轮 3D Boss 战场（`P0_S05`）**：三组带钢铁轴承支座的实时旋转巨型齿轮、双层侧墙暖光火炬与石砖地面，迎战带护盾破防机制的 `骸化巡林队长`。

### 2. 双 3D 视觉预设实时对比（游戏内按 `[V]` 键或点击右上角按钮即时切换）
- **默认预设 `1A 暖阳卡通`（`1a_sunlit_cel`）**：`pitch = -21.5 deg`、`distance = 11.4 m`、`FOV = 41.0 deg`，清透蓝天白云与暖白日光（`#FFE8C2`，强度 `1.08`），无景深模糊，视野开阔清晰，适合日常跑图探索。
- **备选预设 `1B 微缩箱庭`（`1b_tiltshift_diorama`）**：`pitch = -27.5 deg`、`distance = 13.2 m`、`FOV = 31.5 deg`，黄昏琥珀斜阳（`#FFB668`，强度 `1.22`）配微缩移轴景深（`DoF blur = 0.14`），呈现精致手工模型质感。
- 新旧 2D vs 3D `1A`/`1B` 并排对比大图见：[lookdev_old_vs_3d_ab_compare.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round9_3d_prologue/lookdev_old_vs_3d_ab_compare.png)；序章全场景 3D 总览图见：[prologue_all_3d_scenes_sheet.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round9_3d_prologue/prologue_all_3d_scenes_sheet.png)。

---

## 三、锁定契约保持与开源商用授权核验

- **玩法与数值零改动**：战斗数值、技能倍率、道具效果、行动条速度排序、共享极限槽、我方右侧/敌方左侧站位规则、`act0_prologue.json`（`P0_S01`–`P0_S06`、6 张事件 CG、8 槽表情头像）以及非剧情模式下莫里斯/米娅原版 8 句中文台词 100% 原样保留。
- **角色与怪物模型（`v3_*_ai.glb`）**：活跃场景 100% 使用 `res://assets/chars_v3/` 与 `res://assets/monsters_v3/` 下的 `v3_*_ai.glb` 模型（`0` 处 `chars_v2` / `monsters_v2` 回退）。
- **环境模型与字体音效授权**：
  - 3D 建筑与场景道具全部来自 `res://assets/kaykit_library/*` 自包含 `.glb` 库，源自 **KayKit**（https://kaylousberg.itch.io/ ）与 **Tiny Treats**（https://tinytreats.itch.io/ ）共 36 个 **CC0 1.0** 免费可商用资产包（详见 [free_packs_manifest.md](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/docs/free_packs_manifest.md)）。
  - UI 主题沿用第五轮锁定的 **方案 A（晨风羊皮手账）**（`windbell_parchment_theme.tres`），字体采用 `霞鹜文楷 GB` + `Bitter`（`tnum` 等宽数字）+ `马善政毛笔楷书`（均为 **SIL OFL-1.1**），经 [verify_prologue_glyphs.py](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/tools/verify_prologue_glyphs.py) 全量扫描 11 份脚本与词库实现 **`0` 缺字方框**（文楷 `1083 / 1083`、马善政中文与 ASCII `1059 / 1059`）。

---

## 四、十道实机自动化门禁与视觉审计结果（单进程串行实测）

> 硬件环境：Windows + NVIDIA GeForce RTX 3060 Laptop GPU（全程严格保证同一时刻仅运行 1 个 Godot 进程，汇总 JSON 见 [round9_3d_prologue_qa_report.json](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/docs/round9_3d_prologue_qa_report.json)）

1. **视觉资产独立审计（`Visual Asset Auditor`）**：**`ALL PASS`** — 逐张核验新旧对比板、全场景总览板与全部 12 张 1080p 原始实机截图，确认一眼可辨识喷泉广场、面包铺柜台、北门城楼、大风车、奥菲斯砂岩风琴壁画与齿轮 Boss 战场，无穿模、无悬空、无 T-pose、无缺字。
2. **Gate 1 对话脚本静态校验（`lint_dialogue.py`）**：`exit 0`（`8` 文件、`56` 场景、`1674` 节点、`1327` 行，`blocking_errors = 0`，新增单句最长 `36 <= 45` 字）。
3. **Gate 2 全量字形覆盖核验（`verify_prologue_glyphs.py`）**：`exit 0`（`missing_glyphs = 0`）。
4. **Gate 3 代码静态卫生扫描**：`0` 残留调试脚本、`0` 处 `chars_v2` / `monsters_v2` / `proxy` 活跃引用。
5. **Gate 4 Godot 资源导入（`--headless --import --quit`）**：`exit 0`。
6. **Gate 5 全 3D 场景物理与镜头专项核验（`-- --verify-3d-scenes`，[verify_3d_scenes_report.json](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/docs/verify_3d_scenes_report.json)）**：`exit 0`（耗时 `35.4s`）— 城镇 `floating_props = 0/83`、`uncollided_solid_props = 0/43`、`30/30` 路点可达、`camera_hard_cuts = 0`、`direction_latch_snaps = 0`、`[V]` 双预设往返切换 `PASS`；D1 旧风车 `uncollided_solid_props = 0/17`、`7/7` 路点可达、`companion_wall_clips = 0`、`camera_hard_cuts = 0`、Zone 3 `zone3_camera_hard_cuts = 0`。
7. **Gate 6 战斗边界回归（`--headless --verify-edge`）**：`exit 0`（以太药水 `45/45`、防御 `0 MP`、战败判定与返回北门坐标 `(0.0, 0.6, -12.2)` 全部通过）。
8. **Gate 7 传统模式自动演示回归（`-- --auto-demo`）**：`exit 0`（`67.43s`，莫里斯/米娅原版 8 句气泡对话与安全退步 `1.097 -> 1.342 m` / `1.212 -> 1.352 m` 全部正常）。
9. **Gate 8 RTX 3060 实机性能基准（`-- --benchmark`）**：`exit 0` — 1080p 最低帧率 **`108.4 FPS`**（远超 `>= 60 FPS` 红线）：
   - 3D 城镇（1080p）：`min = 137.0 / avg = 231.9 / max = 448.4 FPS`（`1093` draw calls，`769,936` tris）
   - 草原战斗（1080p）：`min = 140.9 / avg = 212.6 / max = 273.4 FPS`
   - 战斗特效高压（1080p）：`min = 108.4 / avg = 208.8 / max = 272.3 FPS`
   - 1440p SubViewport 战斗：`min = 100.7 / avg = 128.8 / max = 156.5 FPS`
10. **Gate 9 序章端到端自动通关（`-- --prologue-auto-play`）** & **Gate 10 音画同步全程录像（`record_and_mux_round9_video.py`）**：双双 `exit 0` — `P0_S01`–`P0_S06` 全 6 幕跑通、6 张 CG 全解锁、6 处分支选项触发、5 件关键道具入包、通关存档落盘；产出 1080p 30fps H.264+AAC 全程实机录像 [prologue_3d_full_run_video.mp4](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round9_3d_prologue/prologue_3d_full_run_video.mp4)（`69.967s`、`2,099` 帧、`102.95 MB`，`dark_sampled_seconds = 0`、最低分段音频 `RMS = 0.08745`、峰值 `0.88807` 无削波）。

---

## 五、诚实边界说明

1. **城镇房屋室内边界**：序章剧本（`P0_S01`–`P0_S02`）全部发生在晨风镇户外广场、面包摊与北门高台，因此酒馆、面包铺、镇长宅邸与风车塔当前为高精度户外 3D 建筑外观 + 门口交互阈值（`DOORWAY_THRESHOLDS`），尚未制作独立推门进入的室内房间地图（后续章节若需室内戏可按同一 3D 箱庭管线扩展）。
2. **剧情特写事件 CG 形式**：序章 6 幕高潮瞬间（米娅递护符、风铃共鸣、硬面包砸史莱姆、奥菲斯壁画特写、联邦爆表压力表、凯雷光登场）保留高精度 2D 手绘事件 CG 全屏演出（支持按 `Tab` 键隐藏文字框欣赏纯画），与全 3D 跑图/地牢/战斗无缝衔接。
3. **网页预览台与原生桌面端差异**：浏览器遥控预览台（http://127.0.0.1:8878/ ）通过 WebSocket 实时推流 Godot 画面以便在 Chrome 内直接点击试玩，画面帧率受浏览器推流编码间隔限制；如需体验原生 `130+ FPS` 丝滑帧率与无损立体声音效，双击运行根目录 [启动序章游戏.bat](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/启动序章游戏.bat) 即可。

---

## 六、关键交付物索引

- **新旧 2D vs 全 3D（1A/1B）对比展板**：[lookdev_old_vs_3d_ab_compare.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round9_3d_prologue/lookdev_old_vs_3d_ab_compare.png)
- **序章四大 3D 场景实机总览图**：[prologue_all_3d_scenes_sheet.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round9_3d_prologue/prologue_all_3d_scenes_sheet.png)
- **1080p 音画同步全 3D 序章实机通关录像**：[prologue_3d_full_run_video.mp4](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round9_3d_prologue/prologue_3d_full_run_video.mp4)
- **v4.0 全 3D 箱庭美术与技术管线规范**：[style_guide_v4_3d_diorama.md](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/docs/style_guide_v4_3d_diorama.md)
- **第九轮十道门禁机器可读报告**：[round9_3d_prologue_qa_report.json](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/docs/round9_3d_prologue_qa_report.json)
- **原生桌面一键启动脚本**：[启动序章游戏.bat](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/启动序章游戏.bat)
