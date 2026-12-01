# 《晨风镇物语》第二轮画质重做与综合技术实验最终报告（Round 2 Final Report）

> 生成时间：2026-11-18  
> 工程路径：`C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice`  
> 合规声明：全流程严格 **0 元免费资产 + 开源 AI 实跑**，未购买任何付费资源包（跳过 6 个 KayKit 付费包与 4 个 Tiny Treats 付费包），所有无法跑通的上游门禁与依赖故障均如实记录，零占位方块、零造假。

---

## 1. 验收结论与核心实测指标

| 验收项 | 目标要求 | 实测结果 | 结论 |
|---|---|---|---|
| Godot 导入校验 | `--headless --import --quit` 零报错 | Godot 4.7.2.stable `exit 0`（0 Error / 0 Warning），`Terrain3D v1.1.0-stable` 原生加载通过 | PASS |
| 1080p 城镇帧率 | RTX 3060 Laptop `1920 x 1080 >= 60 FPS` | `min = 178.6 FPS`、`avg = 322.1 FPS`、`max = 758.2 FPS`（`576` draws，`527,882` tris） | PASS |
| 1080p 战斗帧率 | RTX 3060 Laptop `1920 x 1080 >= 60 FPS` | `min = 161.0 FPS`、`avg = 227.4 FPS`、`max = 308.0 FPS`（`559` draws，`647,114` tris） | PASS |
| 完整实机流程 | `--auto-demo` 无报错无卡死 | `44.23s` 全流程 `exit 0`（草海踏草 -> 莫里斯/米娅中文对话 -> 北门出镇 -> 草原 3v3 含 AI 史莱姆 -> 极限技胜利回镇） | PASS |
| 边界状态检查 | `--verify-edge` | `exit 0`（Ether `45/45`、Defend `mp_delta = 0`、战败弹窗与北门回镇 `(0.0, 0.0165, -27.0)`） | PASS |
| 实机录像 | 30–60s 1080p60 MP4 | `deliverables/round2_final/gameplay_round2_demo.mp4`（`1920 x 1080`, `60 fps`, `2308` 帧, **`38.47s`**, `43,004,497 B`） | PASS |
| 镜头与画面规范 | 拉近镜头 `>= 2x`、独立草原、AI 接入 | 小镇镜头 `13.5m -> 6.2m`（主角屏高 **`2.53x`**，`15.27% -> 38.64%`）；独立草原战斗人形均值 **`25.29%`**（~1/4）；`ai_slime_clean.glb` 已正式接入左侧敌阵 | PASS |

- 实机录像抽帧唯一轻微瑕疵：约 `28%`（第 `645–660` 帧、约 `0.25s`）艾伦从镇长莫里斯跑向面包女孩米娅时，曾轻微贴擦东南木栅栏转角后顺滑绕出，不影响路径与功能通过。

---

## 2. 四组同机位「改前 vs 改后」对比与三项专项实验

- 4 组同机位对比大图（`2628 x 874`）：
  1. [compare_01_town_overview_before_after.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round2_final/compare_01_town_overview_before_after.png) — 晨风镇全景：方盒草板升级为 Terrain3D 四层起伏丘陵、MultiMesh 草海、KayKit/Tiny Treats 建筑与喷泉广场、SSAO + ACES + 雾效。
  2. [compare_02_grass_closeup_before_after.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round2_final/compare_02_grass_closeup_before_after.png) — 草地近景与压草：MultiMesh 六叶草根与地面颜色 1:1 对齐、向草尖渐亮，艾伦脚边形成明显圆形倒伏压草；艾伦嘴部早期穿帮缝已完全缝合。
  3. [compare_03_char_closeup_before_after.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round2_final/compare_03_char_closeup_before_after.png) — 人物特写：KayKit `~2.1` 头身主角艾伦与镇长莫里斯替代第一轮几何角色，实机跟随镜头拉近后屏高提升至 `2.53` 倍。
  4. [compare_04_battle_before_after.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round2_final/compare_04_battle_before_after.png) — 独立草原战斗地图：完全摆脱北门城镇背景，启用远山雾效与轻微远景景深；右侧我方三人（巴隆、艾伦、莉娜）面朝 `-X`，左侧骷髅战士、骷髅法师与 **Hunyuan3D-2.1 草原史莱姆** 面朝 `+X`，全套中文战斗 HUD 完整。
- 3 张专项实验并排图（`1920 x 1080`）：
  1. [exp_01_five_character_variants.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round2_final/exp_01_five_character_variants.png) — 实验一（3 种角色扩展办法做出 5 名全员替换角色）
  2. [exp_02_ai_vs_kaykit_side_by_side.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round2_final/exp_02_ai_vs_kaykit_side_by_side.png) — 实验二（Colab Hunyuan3D-2.1 四类资产清理绑骨后与 KayKit 并排对照）
  3. [exp_03_quaternius_legacy_monsters_mix.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round2_final/exp_03_quaternius_legacy_monsters_mix.png) — 实验三（Quaternius 旧版 CC0 史莱姆/蝙蝠缩放调色后与 KayKit 角色/骷髅混用对照）

---

## 3. itch.io 全免费 0 元素材库下载统计

详细清单见 [free_packs_manifest.md](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/docs/free_packs_manifest.md) 与 [master_asset_manifest_round2.md](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/docs/master_asset_manifest_round2.md)：

- **KayKit (`https://kaylousberg.itch.io/`)**：全站 `33` 个项目扫齐，下载全部 **`27` 个 0 元 CC0 1.0 包**（复用第一阶段 `5` 包 + 本轮新下 `22` 包），跳过 `6` 个纯付费包（`USD 19.95 - 150`）。
- **Tiny Treats (`https://tinytreats.itch.io/`)**：全站 `13` 个项目扫齐，下载全部 **`9` 个 0 元 CC0 1.0 包**，跳过 `4` 个纯付费包（`USD 7.95 - 19.95`）。
- **Quaternius Legacy Monster Pack**：下载 `Monster Pack Animated by Quaternius.zip`（CC0 1.0，`1,406,733 B`，含 `Bat`, `Dragon`, `Skeleton`, `Slime`）。
- **合计**：**`37` 个免费 CC0 ZIP 包**，总磁盘体积 **`339,186,480` Bytes（323.47 MB）**；其中 36 个 KayKit/Tiny Treats 解包包含 **`3,174`** 个原始模型，已按统一原点规范批处理导出 **`602` 个零外部引用 `.glb`** 至 `godot_project/assets/kaykit_library/`（`35,786,540 B` / `34.13 MB`）：`dungeon` (`79`)、`forest_nature` (`103`)、`hexagon_buildings` (`92`)、`medieval_builder` (`69`)、`tinytreats_props` (`124`)、`weapons_tools` (`135`)。

---

## 4. 角色 3 种办法扩展与重制耗时记录

数据源自 [metrics_char_expansion.json](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/docs/metrics_char_expansion.json)：

| 角色文件 | 基础素体与制作组合 | 面数 (tris) | 骨骼 / 动作数 | 自动化生成导出耗时 |
|---|---|---:|---:|---:|
| `v2_aren.glb` | Knight 去盔 + 脚本琥珀短发 + 重绘大眼笑脸 + 钴蓝银甲改色 + 1H剑 | 5,832 | 41 / 83 | `21.09s` |
| `v2_lina.glb` | Mage 去帽 + 脚本金色双马尾/红发带 + 微笑脸 + 白红长袍 + 星辉法杖/魔法书 | 6,654 | 41 / 83 | `23.39s` |
| `v2_baron.glb` | Barbarian 躯干胡须 + Knight 护肩开面盔/披风 + 森林绿青铜重甲 + 战锤圆盾 | 5,078 | 41 / 83 | `24.81s` |
| `v2_npc_morris.glb` | Mage 长袍 + 脚本蓬松白发白须 + 长者慈祥笑脸 + 橄榄绿镇长服 + 圆头手杖 | 6,490 | 41 / 83 | `20.57s` |
| `v2_npc_mia.glb` | 脚本橙棕双丸子头 + 杏黄围裙/天蓝裙 + 元气笑脸 + Tiny Treats 面包篮法棍 | 7,344 | 41 / 83 | `15.44s` |

- **每做一个新角色的耗时**：
  - 首次搭建可复用 Blender 角色扩展脚本库（调色区掩码、发型配件几何生成器、动作别名前缀转换）一次性研发耗时约 **15 分钟**；
  - 管线就位后，自动化生成一个全新差异角色的 Blender 执行与自包含导出仅需 **`15.44s - 24.81s`（均值 `21.06s`）**；若包含人为设计配色、调发型参数与目视挑错微调，人工端到端实际约 **10–25 分钟 / 名角色**。

---

## 5. Colab AI 3D 实测结果（TRELLIS.2 vs Hunyuan3D 2.1）

完整日志见 [metrics_ai_generation.json](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/docs/metrics_ai_generation.json)、[colab_benchmark_timings.json](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/third_party_packs/ai_generated_raw/colab_benchmark_timings.json) 与可复现脚本 [run_round2_ai_colab.py](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/colab/run_round2_ai_colab.py)、[round2_trellis2_hunyuan21_benchmark.ipynb](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/colab/round2_trellis2_hunyuan21_benchmark.ipynb)：

1. **TRELLIS.2 诚实阻塞记录（未成功出模）**：
   - 本地 Colab `microsoft/TRELLIS.2-4B` 强制拉取 Meta 门禁模型 `facebook/dinov3-vitl16-pretrain-lvd1689m`，在未配置用户授权 `HF_TOKEN` 时返回 **`HTTP 401 Restricted`**（已严守合规红线，未使用任何未授权镜像）。
   - 切换微软官方 HF Space `microsoft/TRELLIS.2` 后，因该 Space 申请 `120s` ZeroGPU 配额，匿名 / Colab GCP 共享 IP 在史莱姆 3 次重试（`85.41s`）与 Colab 4 资产探针（`21.38s`）均因 ZeroGPU 配额超限（`0s left`）失败。**人工前提**：若后续要跑通 TRELLIS.2，需用户亲自登录 Hugging Face 签署 Meta DINOv3 许可协议并将 `HF_TOKEN` 写入 Colab Secrets。
2. **Hunyuan3D-2.1（Colab Pro+ NVIDIA L4 `22.03 GB VRAM`, `PyTorch 2.14.1+cu130`）实测结果**：
   - HF Space 2 次尝试（`11.18s + 7.21s`）因 ZeroGPU runs limit 失败后，转向 Colab L4 本地运行。
   - **环境障碍与工程补丁**：Colab 默认 Python `3.13` + `transformers 5.22.1` 下遇到 4 处上游兼容坑——(a) `requirements.txt` 旧版 `numpy==1.24.4` 与 `basicsr==1.4.2` 无法编译轮子；(b) `SingleImageEncoder` 权重键名与 `transformers 5.x` 的 `q_proj/k_proj/v_proj/o_proj` 不匹配（通过 `load_state_dict` 键映射补丁解决）；(c) `DifferentiableRenderer` 缺少 `python3-config` 改用 `sysconfig + pybind11` 成功编译 `.so`；(d) `hy3dpaint` 存在 `mesh_utils.py` 顶层强行 `import bpy` 及 `hy3dpaint/hy3dpaint/cfgs/hunyuan-paint-pbr.yaml` 上游相对路径冲突，导致贴图阶段触发 `partial_shape_only` 回退。
   - **4 个资产实测成效与分项耗时**（由 L4 生成高精度三维网格 + Blender 5.2.1 自动化 2D 概念图前后正交投影 / De-lighting / 32 色 KayKit 调色板软量化 / 减面 / 绑骨完成）：

| AI 资产 | Colab L4 Shape 耗时 | 原始面数 -> 清理后面数 | Blender 清理/投影/绑骨 | 端到端总耗时 | 失败与回退说明 |
|---|---:|---:|---:|---:|---|
| `ai_building_clean.glb` | `46.75s` | `729,496` -> `4,199` | `24.35s` | **`71.10s`** | TRELLIS.2 失败 1 次 + hy3dpaint 失败 1 次（启用 Blender 概念投影） |
| `ai_tree_clean.glb` | `44.67s` | `436,204` -> `2,550` | `20.80s` | **`65.47s`** | TRELLIS.2 失败 1 次 + hy3dpaint 失败 1 次（启用 Blender 概念投影） |
| `ai_slime_clean.glb` | `46.70s` | `567,560` -> `2,550` | `25.40s` | **`72.10s`** | 同上 + 4 骨弹性绑骨与 5 套战斗动画，**已实机接入独立草原战斗** |
| `ai_humanoid_clean.glb` | `46.84s` | `375,234` -> `5,299` | `23.19s` | **`70.03s`** | 同上 + 41 骨 `Rig_Medium` 绑骨 (`max_anim_bbox_ratio=1.015`，无炸点) |
| **合计 / 平均** | **`184.96s`** | 平均削减 **`> 99%`** | **`93.74s`** | **`278.70s` (4 资产)** | 纯 AI 生模 + 脚本清修约 `70s/件`；外加需人工换算的 Colab 切换/补丁调试约 40 分钟 |

- **AI 产物哪一步必须人工干预**：
  1. Chrome 登录 Google AI Ultra / Colab 并切换至 L4 GPU 运行时、`HF_TOKEN`（若启用 TRELLIS.2）；
  2. 处理 Colab Python 3.13 / `transformers 5.x` / `basicsr` / `bpy` 上游依赖断裂，并决定 `hy3dpaint` 失败后改走概念图正交投影回退；
  3. 原始模型的正面朝向校验（对齐至 Godot `+Z` 前向）及人形骨骼重绑后四肢权重检查（复杂怪物/多足动物难以靠全自动脚本一次完美，通常需人工微调权重）。

---

## 6. Quaternius 旧版 CC0 怪物混用结论

- `Monster Pack Animated by Quaternius.zip` 中提取的 `quat_legacy_slime.glb`（`1,440` 面，高 `0.90m`，`0.61s` 处理）与 `quat_legacy_bat.glb`（`1,046` 面，高 `1.05m`，`1.01s` 处理）：
  - 原包材质 Alpha 混合模式有穿透问题、蝙蝠 `EyeArmature` 独立未合并、且原生尺度高达 ~4m；
  - 经脚本修复为 Opaque 材质、合并眼部骨骼到 `Face`、缩放到 KayKit 比例后套用统一 `jrpg_toon` + `#2A1E1B` 描边，在 [exp_03_quaternius_legacy_monsters_mix.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round2_final/exp_03_quaternius_legacy_monsters_mix.png) 中与 KayKit 主角和骷髅**完全可以混用**（尤其适合史莱姆、蝙蝠、龙类、虫类等非人形低模怪物）。

---

## 7. 扩展到正式游戏体量（4 城镇 + 5 迷宫、主要角色 10+、怪物 40+）产能与缺口估算

基于本次已落盘 **37 个免费包 + Colab AI 实测管道** 定量评估（严格仅计免费资源，**USD 0** 采购成本）：

1. **主要角色（目标 `>= 10` 名，且外加镇民 NPC）：100% 够用（有富余，缺口 `0`）**
   - **已验证免费底座**：仅 `KayKit Adventurers`（5 套 41 骨全身底座：`Knight`/`Mage`/`Rogue`/`Rogue_Hooded`/`Barbarian`）+ `Legacy Dungeon Pack 1.0`（另含 **`12` 个独立头型** + **`6` 套独立发型** + 4 躯体）+ `Spooktober`（`Jack`/`Witch` 2 套）+ `135` 件武器盾牌工具道具。
   - **最大免费可衍生数量**：按本次已跑通的 3 种 Blender 扩展办法（服装分色重涂 + 武器/盾/帽/披风跨包混搭 + 脚本/已有发型与五官贴图），保守可稳定产出 **`18 - 28` 名外观与剪影清晰区分的主角/关键 NPC**（共用同一套 `Rig_Medium` 76 个动画零重制），**远超 `>= 10` 人目标**。
2. **怪物种类（目标 `>= 40` 种）：免费素材严重不足，存在约 `28 - 31` 种缺口，必须靠 AI 生成 + 更多 CC0 怪物包补齐**
   - **当前已入库免费怪物底座估算**：
     - KayKit 免费包：骷髅 4 职业（`Warrior`/`Mage`/`Rogue`/`Minion`，按武器与头饰差异约折算 `4` 个主骨骼原型、最多变体出 `6-8` 种）+ 宝箱怪 `chest_mimic`（1 种）+ 书本拟态怪 `book_mimic`（1 种）+ 万圣南瓜头/幽灵（可作 `1-2` 种装饰/小怪）。
     - Quaternius Legacy Monster Pack：剔除与 KayKit 重复的 `Skeleton`，实增 **`3` 种**非人形怪（`Slime`, `Bat`, `Dragon`）。
     - **纯靠手头已验证免费包底座**：**独立物种仅约 `9 - 12` 种**（即便算上换皮变种也仅 `15 - 18` 种），距离 `>= 40` 种独立怪物**缺口 `28 - 31` 种**。
   - **如何用 AI 补齐 `28 - 31` 种缺口（实测产能评估）**：
     - 按本次 L4 实测速度（`46.7s` Shape + `25.4s` Blender 清理绑骨 = ~`72s` 脚本算力），生成 **30 种概念图与 3D 原模仅需约 35–40 分钟 GPU 计算 + 约 `8 - 15` 分钟/只的人工调参、概念图筛选、权重微调与简单怪动画调校**（合共约 **6–10 人天** 即可产齐 30 种野生魔物/元素灵/植物怪/Boss），或叠加 Quaternius 其他官网免费动物/恐龙/怪物 CC0 扩展包再降一半工作量。
   - **注意**：`TRELLIS.2` 需补 `HF_TOKEN`；若使用 `Hunyuan3D-2.1`，建议把推理环境锁在 Python 3.11 + CUDA 12.x Docker/Conda 中跑通原生 `hy3dpaint`（可避免繁琐的 2D 概念单面投影失真）。
3. **4 个城镇 + 5 个迷宫（建筑、自然、地牢道具）：主题核心组件够用约 85%，缺 15% 特色地标与换皮变体**
   - 现有 `kaykit_library/` 602 个 `.glb` 已覆盖：`medieval_builder`（`69` 个）+ `hexagon_buildings`（`92` 个含 18 种建筑 x 4 色 + 城堡教堂风车市场矿井）+ `tinytreats_props`（`124` 个含温馨小屋、公园喷泉路灯长椅、烘焙/厨房/家具室内摆件）+ `dungeon`（`79` 个地牢墙/拱门/铁闸/火炬宝箱）+ `forest_nature`（`103` 个树石灌木野花）+ 免费库待提取的 `Holiday Bits`、`Halloween Bits`、`Resource Bits`、`Space Base Bits`。
   - 可支撑 **4 镇（初始草原镇、港湾商镇、矿山木屋镇、王都石城）与 5 迷宫（古城地牢、枯木幽林、地下矿坑、遗迹书库、魔王前哨）**；唯需补充 **5–10 个独有 Boss/剧情大型地标（用 Hunyuan3D-2.1 生成）** 及 `Terrain3D` 对应地表材质组（雪地/沙砾/熔岩地牢地面贴图）。
4. **明确分工建议（KayKit 做什么 vs AI 生成做什么）**：
   - **全部用 KayKit / Tiny Treats 免费包（加 Blender 扩展）**：所有人类主角/NPC（共享 `Rig_Medium`）、所有武器盾牌道具、90% 城镇房屋/城墙/树木岩石/室内家具/地牢模块化墙体。
   - **优先用 Quaternius 免费动物/怪物 CC0 + Blender 修补材质与调色**：蝙蝠、飞龙、四足野兽等已有良好骨骼动作的基础怪。
   - **优先用 Colab AI (`TRELLIS.2` with HF_TOKEN / `Hunyuan3D-2.1`) 生成**：所有 KayKit 免费包缺失的非人形怪与精英 Boss（史莱姆、菇灵、岩石魔像、花妖、元素领主等 `25–30` 种）、以及每个城镇/迷宫最吸睛的 **1–2 个大型独有地标建筑或神像**；**不建议用 AI 直接生成主要可操作人形角色**（因为现成 `KayKit Rig_Medium` 自带 76 个无穿模动作，精度与省工度远高于 AI 重绑骨骼）。

---

## 8. 总耗时、最难步骤与需人工操作总结

- **总耗时**：Round 1 原型 (`90 min`) + Round 2 阶段一选型 (`42 min`) + Round 2 阶段二免费全库重制与双 AI 实验 (`173 min`) = **共 `305` 分钟**（其中本轮阶段二实质重制与测试约 **`173` 分钟**）。
- **最难步骤与实际失败统计**：
  1. **Colab 开源 3D 模型依赖与门禁兼容性最耗时**（共记录 `13` 次探针/阶段失败：`TRELLIS.2` 4+3 次 `dinov3` HTTP 401/ZeroGPU 限额；`Hunyuan3D-2.1` Space 2 次限额 + Colab `requirements.txt` Python 3.13 编译中断、Colab `transformers 5.22.1` 权重键名变动、上游 `hy3dpaint` `bpy/basicsr/cfgs` 冲突 `4` 次触发纹理回退）；
  2. **面部开放拓扑缝修与材质统一**：`v2_aren.glb` 口部原生开放孔洞导致近景现黑腔，通过精确缝合上下边界循环彻底根治；
  3. **跨包骨骼与朝向对齐**：KayKit (`+Z`)、Round 1 (`-Z`)、Quaternius (`-90° Z` 与双骨架眼睛) 与 AI 原模的坐标系和原点 `min_y = 0` 归一化必须有自动化断言脚本把关。
- **需要您手动参与的地方**：
  1. 若希望亲自在 Colab 跑通 `TRELLIS.2`，需人工登录 Hugging Face 同意 Meta `facebook/dinov3` 协议并将 `HF_TOKEN` 配入 Colab Secrets；
  2. Colab 浏览器 `/u/1` 账号登录及配额/运行时授权；
  3. 后续扩量制作 30 种怪物与 4 镇 5 迷宫时的概念图美术风格把关、AI 怪骨骼动画抽检及实机游戏趣味性调试（运行游戏仅需双击 [project.godot](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/project.godot) 或通过 Godot 4.7.2 启动）。
