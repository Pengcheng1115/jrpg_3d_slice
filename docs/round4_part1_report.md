# 第四轮（修订版）第一部分（Part 1）：FF9 预渲染广场样板与 AI 艾伦去暗部交付报告

> **阶段门控状态**：Part 1 全部交付物已完成并通过独立 QA（`docs/round4_part1_qa_report.json`：`overall_status = "PASS"`），**现按要求暂停推进，等待 PengCheng 确认后再启动第二部分**。

---

## 一、版本备份与零改动基线核验

- **第三轮全量备份**：已使用 `robocopy` 排除 `.godot` 与 `__pycache__` 将第三轮可玩版本完整备份至 `backups/round3_snapshot_20261118/`（核心文件 `project.godot` 4,716 B、`town_controller.gd` 42,052 B、`battle_controller.gd` 46,021 B、`v2_aren.glb` 4,141,512 B、`v3_aren_ai.glb` 5,676,568 B 均存在）。
- **核心系统零改动**：
  - `godot_project/scripts/battle/battle_controller.gd` 与第三轮备份 SHA256 完全一致（`920fa7e2c11108e8c56b53fb8932226db4b4fe769b45f557d3ee84b24803db7c`）。
  - `godot_project/scripts/town/ff9_plaza_controller.gd` 中镇长莫里斯 4 句与少女米娅 4 句中文台词，与备份中 `town_controller.gd` 逐字完全一致。

---

## 二、原创目标效果图（Nano Banana, 1920 x 1080）

遵循 100% 原创原则（仅参考 FF9 手绘预渲染质感、暖阳光色与冷紫罗兰阴影补光，不复刻任何 FF9 角色、建筑、怪物、UI 或 logo），生成两张 `1920 x 1080` 目标标杆图：

1. **晨风镇广场目标效果图**：`deliverables/round4_part1/r4_target_01_morningwind_plaza.png`（1920 x 1080，3,518,526 B）
2. **草原战斗目标效果图**：`deliverables/round4_part1/r4_target_02_grassland_battle.png`（1920 x 1080，2,960,927 B）

---

## 三、角色风格基准与 AI 艾伦 Retinex 去暗部

- **角色风格基准规范图**：`deliverables/round4_part1/r4_char_style_spec_sheet.png`（1920 x 1080，1,077,273 B）
- **校准脚本**：`tools/blender/round4_chars/delight_and_skin_fix.py`（总耗时 62.22s，其中 Retinex 去暗部 47.76s + UV 栅格化 2.73s，严格保留原生 `2048 x 2048` UV，未做 Blender 2D 投影）。
- **统一目标色卡（sRGB）**：
  - 基础受光肤色 `SKIN_BASE`：`#F6D5BC` / `sRGB (246, 213, 188)`
  - 暖颊过渡肤色 `SKIN_WARM`：`#ECC0A3` / `sRGB (236, 192, 163)`
  - 折痕最低下限 `SKIN_MIN`：`#DFB193` / `sRGB (223, 177, 147)`
  - 栗棕发色 `HAIR_CHESTNUT`：`#B46230` / `sRGB (180, 98, 48)`
  - 银白护甲 `ARMOR_SILVER`：`#EAEEF2` / `sRGB (234, 238, 242)`
- **AI 艾伦 `godot_project/assets/chars_v3/v3_aren_ai.glb`（5,330,420 B）实测结果**：
  - 网格与骨骼：`17,500` 三角面（本体 `17,200` + 佩剑 `300`，满足 15,000–20,000 预算）、`41` 根 `KayKit Rig_Medium` 骨骼、`14` 轨动画（7 组动作 + 别名）、零权重顶点 `0`、`max_anim_bbox_ratio = 1.0102`、`body_min_y = 0.0m`。
  - 皮肤与五官保护（`sigma_skin_px = 36.0`，`feather_px = 3.0`，`uv_dilation_px = 16`）：面部肤色均值由去暗部前的 `(180.3, 140.5, 112.9)` 提升至 `(244.6, 210.1, 184.1)`（中位数 `(246.7, 211.7, 185.5)`），颈部 `(241.0, 207.7, 183.3)`、双手 `(245.3, 210.8, 185.0)`；眼白（3,142 px）、琥珀虹膜（6,903 px）、深色睫毛瞳孔（5,437 px）与唇线（204 px）像素变动幅度 `protected_features_max_delta = 0.0`。

---

## 四、晨风镇广场白模、三镜头重绘、遮挡融合与 20s 录像

### 1. 白模搭建与多通道导出（Stage A）
- 场景与白模脚本：`godot_project/scenes/town_ff9_plaza.tscn`、`godot_project/scripts/town/ff9_plaza_whitebox.gd`、`godot_project/scripts/town/ff9_plaza_controller.gd`。
- 广场划分 3 个固定机位并采用滞回区域边界防止边界抽搐：
  - `cam_01_plaza_main`（主广场：酒馆、喷泉、双橡树、双前景路灯、莫里斯交互）
  - `cam_02_bakery_east`（`x > 5.4` 切入 / `x < 4.4` 退回：面包铺、遮荫树、长椅、米娅交互）
  - `cam_03_north_gate`（`z < -4.8` 切入 / `z > -3.8` 退回：4 级石阶平滑 `ConvexPolygonShape3D` 斜坡碰撞体 `y = 0.0m -> +0.60m`、镇长官邸、风车与北城门出口触发）
- 多通道导出目录：`deliverables/round4_part1/whitebox_passes/`（15 张 `1920 x 1080`：`cam_0{1,2,3}_{clay,depth,normal,lineart,occluder}.png`）。

### 2. AI 背景重绘、对齐验证与单镜头耗时
- 重绘路线：以对应镜头的 `lineart + clay` 严格锁定结构，仅以 `r4_target_01_morningwind_plaza.png` 为风格参考，使用 **Nano Banana 三图锁定重绘**（空白背景无任何人物与 UI）；之后通过 `tools/check_bg_whitebox_alignment.py` 与目视叠加（`cam_0{1,2,3}_nb_v1_overlay.png`）核验，三镜头均直接过线，未触发 Colab SDXL Depth ControlNet 回退。
- 各镜头详细耗时与对齐指标（数据源自 `docs/metrics_r4_part1_bg.json`）：
  - **Cam 01（主广场）**：Nano Banana 耗时 `303 秒`（含 3 次内部生成自检调优），原生分辨率 `1376 x 768` -> Lanczos+UnsharpMask 升频 `1920 x 1080`；3px 线稿边沿召回率 `97.44%`、遮挡体边界召回率 `96.71%`；实机背景 sRGB 保真 `mean_err = 2.98 / 255`。
  - **Cam 02（面包铺东侧）**：Nano Banana 耗时 `141 秒`（1 次生成），原生 `1376 x 768` -> `1920 x 1080`；3px 线稿召回率 `95.27%`、遮挡体 `95.09%`；实机背景 sRGB 保真 `mean_err = 3.74 / 255`。
  - **Cam 03（北门高台与石阶）**：Nano Banana 耗时 `129 秒`（1 次生成），原生 `1376 x 768` -> `1920 x 1080`；3px 线稿召回率 `98.23%`、遮挡体 `94.91%`；实机背景 sRGB 保真 `mean_err = 3.74 / 255`。
- 成品背景目录：`godot_project/assets/backgrounds/ff9_plaza/cam_0{1,2,3}_bg.png` 与 `deliverables/round4_part1/backgrounds/cam_0{1,2,3}_bg.png`。

### 3. 遮挡、光照、脚底贴合与实机交付物
- `godot_project/shaders/ff9_occluder_catcher.gdshader` 使用 `depth_draw_always` 让隐藏白模写入硬件深度、按屏幕空间投影背景并反算 Godot ACES 曲线保持画面不灰不暗；主太阳光（`#FFE5B8` 左上方来光）投射 `#6E607A` 暖紫罗兰人物动态阴影，副补光 `LavenderFillLight` 仅作用第 2 层（人物与 NPC），不冲掉地面影子；同时传入 `foot_positions[]` 绘制脚下软接触阴影。
- **Part 1 实机与录像交付列表（`deliverables/round4_part1/`）**：
  - `r4_ingame_cam01_open.png`（Cam 01 主广场开阔站位与投射/接触阴影）
  - `r4_ingame_cam02_bakery.png`（Cam 02 东侧面包铺与米娅互动提示）
  - `r4_ingame_cam03_north_stairs.png`（Cam 03 攀登 4 级石阶中段，脚底稳贴台阶）
  - `r4_ingame_occlusion_proof.png`（三格实机深度遮挡证明：中央喷泉、西南大橡树、前景铁艺路灯与花坛）
  - `r4_compare_target_vs_ingame.png`（目标效果图 vs 白模深度线稿 vs 三镜头实机并排对照）
  - `r4_plaza_walk_demo_20s.mp4`（`1920 x 1080 @ 30fps`，共 `646` 帧、精确时长 `21.5333 秒`、文件大小 `23,485,484 B` / 22.40 MB；连续展示前景路灯/橡树/喷泉遮挡、跨东边界切 Cam 02、西返切 Cam 01、跨北边界切 Cam 03 并踏上 4 级石阶走到北城门）

---

## 五、RTX 3060 实机性能与全流程验收结果

由独立验收 worker `verifier-r4-p1` 在 `NVIDIA GeForce RTX 3060 Laptop GPU`（Godot `4.7.2.stable` Forward+，`1920 x 1080`，`4x MSAA + FXAA`）重跑实测（详见 `docs/round4_part1_qa_report.json`）：

- **1080p 帧率基准 `--benchmark`**（exit `0`，0 报错）：
  - 晨风镇广场（FF9 预渲染版）：`min = 263.4 / avg = 387.1 / max = 541.7 FPS`（`draw_calls = 257`，`tris = 192,233`）
  - 草原战斗场景：`min = 171.2 / avg = 244.1 / max = 293.4 FPS`（`draw_calls = 565`，`tris = 652,958`）
- **端到端联动 `--auto-demo`**（exit `0`，耗时 `32.53 秒`，0 报错）：广场出发 -> 莫里斯 4 句对话 -> 切 Cam 02 米娅 4 句对话 -> 切 Cam 03 上 4 级石阶出北门 -> 3D 草原战斗（艾伦/莉娜/巴隆 + 晨风合击胜利）-> 返回北阶高台。
- **边界用例 `--verify-edge`**（exit `0`，0 报错）：以太回蓝 `45/45`、防御姿态与战败结算返镇（`pos = (0.0, 0.6, -12.2)`）全部通过。

---

## 六、如实说明：需要人工介入的步骤与当前局限

### 1. 需要人工设计/确认的步骤
- **白模布局与机位构图**：各城镇区域的房屋大小、可走动边界、遮挡物位置、镜头角度及切镜滞回阈值须先由人定好构图（本次在现有场景规格基础上微调机位避免卡路与死角）。
- **语义遮挡与行走净空微调**：哪棵树/哪盏路灯/哪面围栏需要“挡住人物”或仅作地面、各碰撞体之间须保留不小于 `0.72m` 人物通道净空（本次实测即发现东侧长椅与面包铺仅 `0.17m` 净空并修正路线），需要人工走查。
- **光影方向与氛围匹配定调**：背景画好后，3D 方向光的方位角、色温与地面接触阴影半径必须人工目视对齐画面笔触与影子朝向。
- **视觉把关**：AI 背景是否存在多余人物、错位道具或镜头间调性突兀（例如 `Cam 02` 远景右侧偏淡），最终仍需人眼抽检。

### 2. 当前管线明确做不到或存在局限的地方
1. **原生分辨率限制**：Nano Banana 本次默认生成 `1376 x 768`（16:9），通过 Lanczos + 轻度锐化升频至 `1920 x 1080`；细看超高清局部笔触会略逊于原生 1080p/4K 绘稿（如需更高清母版，第二部分可在 Colab 或放大管线做一次低重绘幅度的 2K tile 精修）。
2. **背景静帧特性**：预渲染背景是静态 2D 画面，画面中画出来的喷泉水流、风车页片投影与树叶斑驳不会自己实时摇曳（Part 2 若需动态氛围，要单独叠加轻量 3D/粒子水花、可动风车或飘落光斑层）。
3. **近似白模裁剪精度**：深度遮挡依赖隐藏的简化白模轮廓（`r4_ingame_occlusion_proof.png` 中树冠为球体组合白模），因此人物走过树冠最外缘时，裁剪边界随白模弧面走，不会精确到单片手绘树叶锯齿；且 AI 贴身涂绘的小花盆若未单建小碰撞柱，视觉上需靠安全走道或局部补白模规避。
4. **对话推近特写切换**：固定视角预渲染背景是一张针对特定机位投影的 2D 画作，无法在对话特写镜头自由旋转视角（`ff9_plaza_controller.gd` 会在触发对话推近时切离静态背景；Part 2 全镇推近特写需要保留一套配套背景处理或景深虚化白模策略）。
5. **前景与背景色差风险**：如 `cam_02_bakery_east` 右侧远景围墙外天空相对 `cam_01/03` 略淡，跨多镜头保持色调严格一致在批量制作 40–90 张固定背景时需要统一色板后处理。
