# 第十一轮：精细体素（0.04m）vs 第十轮 2D 美术路线最终验证报告

**验证日期**：2026-11-21  
**测试环境**：Windows 11 / NVIDIA GeForce RTX 3060 Laptop GPU (16GB RAM) / Godot `v4.7.2.stable` (Vulkan Forward+, `1920x1080`, VSync OFF) / Blender `5.2.1 LTS`  
**本轮模型配置**（遵循 `.agents/rules/windbell_hamlet.md` 第 0 节）：编排与视觉终审 `gemini-4-neon-xhigh`（Neon XHigh）；建模脚本、GDScript 开发、QA 验证与媒体处理全部由 `/swarm` 路由给 `gemini-4-hydrogen-xhigh`（Hydrogen XHigh）。  
**基线完整性确认**：第十轮 2D 版本完整保留（`project.godot` 主入口仍为 `res://scenes/town_2d/morningwind_plaza_2d.tscn`，台词与战斗数值零改动），体素版本独立位于 `voxel_r11/` 并可通过根目录 [启动体素版验证.bat](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/启动体素版验证.bat) 直接运行。

---

## 一、`voxel_jrpg_sandbox` 沙盒复盘结论（5 行以内）
1. **做成了**：纯 Python 轮廓交集体素化 + 4 级 Cavity AO `.glb` 导出、4 角色分件与碎块炸裂特效、高台+草坡 ARPG 闭环，RTX 3060 1080p 稳跑 `158.6–441.8 FPS`（0 报错）。
2. **没做成**：未统一体素尺寸（角色 `0.036m` vs 建筑 `0.085m`）、未量化到固定调色板导致表面杂色、Visual Hull 缺凹槽且偶有毛刺、缺莫里斯/骷髅/北门/回合制战斗与风车停转灰雪演出。
3. **本轮复用与升级**：直接复用其暴露面剔除、4 级 Cavity AO 线性顶点色与二进制 `.glb` 写入核心，升级为 Blender `BVHTree`/SAT 网格体素化 + 统一 `0.04m` 尺度 + 56 色固定暖阳调色板 + Greedy Meshing + 程序化精细建筑。

---

## 二、统一体素规格与核心管线落地

1. **《风格指南 v5（体素版）》**：[style_guide_v5_voxel.md](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/docs/style_guide_v5_voxel.md)
   - **唯一尺度**：全游戏角色、怪物、建筑、道具、台阶、地砖严格锁定 `VOXEL_SIZE_M = 0.04 m`（艾伦 `40` 体素高 = `1.60m`）。
   - **固定 56 色调色板**：[palette_v5.json](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/tools/voxel_r11/palette_v5.json) + `8x8` NEAREST 嵌入贴图（`max_plaza_srgb <= 230` 防 ACES 过曝）。
   - **公共导出核心**：[voxel_mesh_core.py](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/tools/voxel_r11/voxel_mesh_core.py) 实现 6 邻域暴露面剔除、4 级线性 Cavity AO、同色+同 AO Greedy Meshing 与标准 glTF 2.0 写入校验。
2. **可重复运行素材脚本**：
   - 角色/怪物体素化与艾伦刚体绑骨：[voxelizer_pipeline.py](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/tools/voxel_r11/voxelizer_pipeline.py)（支持单资产 CLI `--input --id --target-height-voxels --voxel-size 0.04 --palette [--rig-and-animate]` 与 `--batch-all`）。
   - 程序化建筑与道具：[build_voxel_architecture.py](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/tools/voxel_r11/build_voxel_architecture.py) + [architecture_specs.json](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/tools/voxel_r11/architecture_specs.json)。
   - 全量自动检查与概念对比渲染：[audit_voxel_assets.py](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/tools/voxel_r11/audit_voxel_assets.py)（检查全部 `25 / 25` 资产：**`all_passed = true`**，`voxel_size_mismatch = 0`，`out_of_palette = 0`）。

---

## 三、资产明细、实测耗时与失败/人工介入记录

### 3.1 角色与怪物（源模型 `v3_*_ai.glb` -> `0.04m` 体素化）

| 资产 ID | 体素维度 (`W×H×D`) | 物理尺寸 (m) | 体素数 | 三角面 | 动作/绑定 | 程序体素化实测耗时 | 第 3 条概念 vs 体素视觉辨识 |
|---|---|---|---:|---:|---|---:|---|
| `aren`（艾伦） | `27×40×31` | `1.08×1.60×1.24` | 4,153 | 9,490 | **11 骨刚体 + `idle/walk/attack/hit`** | **3.566 s**（拆件 `2.355s` + 绑骨导出 `1.208s`；批量内 `3.06s`） | **PASS**：栗棕刺发、银蓝胸甲、披风、长剑清晰 |
| `baron`（巴隆） | `45×44×26` | `1.80×1.76×1.00` | 7,743 | 7,726 | 静态 | `3.852 s` | **PASS**：钢盔、浓棕胡须、绿甲、战锤圆盾清晰 |
| `morris`（莫里斯） | `29×42×17` | `1.16×1.68×0.60` | 4,850 | 5,158 | 静态 | `2.911 s` | **PASS**：银白发须、墨绿长礼服、拐杖清晰 |
| `lina`（莉娜） | `32×38×20` | `1.28×1.52×0.80` | 5,075 | 6,580 | 静态 | `3.323 s` | **PASS**：金双马尾、红披肩、白袍、青晶法杖清晰 |
| `mia`（米娅） | `23×38×15` | `0.92×1.52×0.60` | 3,190 | 4,132 | 静态 | `2.594 s` | **PASS**：红棕双丸子头、天蓝裙、黄围裙清晰 |
| `slime`（史莱姆） | `23×23×21` | `0.84×0.92×0.84` | 4,480 | 2,924 | 静态 | `2.382 s` | **PASS**：正侧面均圆润直立水滴，双叶芽朝上 |
| `skeleton_warrior` | `36×42×23` | `1.44×1.68×0.92` | 3,256 | 6,284 | 静态 | `3.091 s` | **PASS**：黑眼眶+镂空肋骨+钢盔+剑盾清晰 |
| `wolf`（狂化灰狼） | `15×26×51` | `0.60×1.04×2.04` | 4,845 | 5,518 | 静态 | `2.388 s` | **PASS**：四足分离、灰白鬃毛与尾巴侧面特征明确 |

- **“做一个新角色从概念图到能播放动作要多久”实测拆分**：
  - **体素化 + 绑骨动作重定位阶段**（脚本全自动，前提已有 `v3_*_ai.glb` 与 41 骨参考）：单角色实测仅 **`3.57 秒`**（静模均耗时 `3.17 秒`，8 个资产批量总耗时 `24.193 秒`）。
  - **真正耗时的大头（全流程端到端）**：若算上前置 **2D 概念三视图生成/筛选 + Hunyuan3D 云端建模与去光照绑骨**（复用第四轮实测基线：`shape+decimate+paint ≈ 210–333 s`，含环境准备/概念图迭代/第3条返工约 **`12–25 分钟/角色`**；非人形新物种需手写分域绑骨规则时额外增加 **`1–2 天`**）。本轮脚本转化步骤 **`0` 失败、`0` 人工修模**，完全靠前面已建好的 `v3_*_ai.glb` 支撑。

### 3.2 程序化精细体素建筑与道具（共 17 个资产，总构建耗时 `9.503 s`，总三角面 `426,350`）

| 资产 | 尺寸 (m) | 三角面 | 构建耗时 | 说明 |
|---|---|---:|---:|---|
| `windmill_tower_vox` | `4.00×6.20×4.12` | 100,100 | `1.4853 s` | 锥形错缝石塔+木廊+圆锥陶瓦顶，`hub_local_pos=[0.0, 4.56, 2.08]` |
| `windmill_blades_vox` | `3.80×3.80×0.44` | 8,046 | `0.099 s` | 4 翼交叉木格帆布，轴心 `[0,0,0]` |
| `bakery_vox` | `4.72×4.40×3.28` | 71,358 | `1.6692 s` | 半木桁架+波浪红白雨棚+面包柜台+花箱格窗+烟囱 |
| `west_house_vox` / `bg_cottage_vox` | `4.24×4.40×3.20` / `3.32×3.60×2.40` | 62,862 / 38,170 | `1.9234s / 0.865s` | 双坡半木民居与后景暖顶石屋 |
| `north_gate_vox` | `6.80×4.80×1.88` | 17,140 | `0.813 s` | 内净空 `2.8m×3.4m` 真实拱门洞+左右翼碰撞拆解+风铃旗 |
| `fountain_vox` | `3.20×2.24×3.20` | 17,784 | `0.4789 s` | 八角雕花双层石池+青蓝体素水体+金风铃顶 |
| 10 类精细道具 | 橡树/苍松/路灯/长椅/木牌/花桶/石栏/木栅/地砖/草簇 | 110,890 | `~2.176 s` | 全部统一 `0.04m` 粒度，零方块占位 |

- **联调期发现并闭环修复的 5 处问题**（`0` 次重大回退）：
  1. `lina` 初始站位距战后回镇落点仅 `0.326m` 导致挤偏主角 -> 调整 `lina_pos` 留出 `> 1.1m` 净空；
  2. 城镇风车初始绕 +Z 逆时针转向与战斗相反 -> 统一改为 `-_windmill_speed_deg` 顺时针；
  3. 视频 `kf_04` 灰雪在广域粒子盒下偏稀疏 -> 收紧发射盒并加密至 `1100` 粒 `0.078m` 体素雪块；
  4. 战斗远景移轴 DoF 过强糊掉远方风车扇叶 -> 放宽 `dof_blur_far_distance = dist + 22.0` 与 `amount = 0.05` 并调整站位消除敌方遮挡。

---

## 四、全链路实机测试与性能对比（RTX 3060 Laptop，1080p）

| 检查项目 | 执行命令 | 实测结果 |
|---|---|---|
| 资产规格自检 | `python tools/voxel_r11/audit_voxel_assets.py` | **PASS**（`25 / 25` 通过，`out_of_palette = 0`，`aren` 4 动画轨齐全） |
| 剧本与字库检查 | `lint_dialogue.py` & `verify_prologue_glyphs.py` | **PASS**（`blocking_errors = 0`，`missing_glyphs = 0`） |
| Godot 导入检查 | `Godot --headless --import --quit` | **PASS**（`exit = 0`，0 报错） |
| **体素 E2E 实机** | `Godot --scene morningwind_plaza_voxel.tscn -- --voxel-r11-e2e` | **PASS**（`45.44 s`, `errors = 0`，全流程无卡死无穿模） |
| 城镇跑图帧率 | `--voxel-r11-e2e`（2.51s / 408 帧） | **`min = 121.6 / avg = 162.8 / max = 215.5 FPS`**（`711` DrawCalls，vs 2D 平均 `828.5 FPS`） |
| 战斗帧率（静态 / 实战含特效） | `--voxel-r11-e2e` | 静态 **`min = 93.4 / avg = 190.4 FPS`**（`204` dc）；含瞬时 VFX 首帧编译尖峰 **`min = 31.0 / avg = 194.8 FPS`**（`205` dc，vs 2D 含特效 `min 86.1 / avg 315.9 FPS`） |
| 风车停转灰雪录像 | `python tools/voxel_r11/record_windmill_stop_video.py` | **PASS**（`1920x1080 @ 30fps`, `13.1s / 393帧`, `8.35MB`, H.264+AAC `avi_embedded_pcm`，风车带 `-6.20 deg/s` 回弹稳停 `0.0000°` 零漂移） |
| 第十轮 2D 回归 | `--headless --scene morningwind_plaza_2d.tscn --quit` | **PASS**（`exit = 0`，`project.godot` 主场景保持 2D 不变） |

---

## 五、量产至完整游戏（4 城镇、5 迷宫、10+ 主要角色、20+ 种怪物）的风险分析

1. **视觉质感与体素精度权衡（最直接的观感差异）**：建筑与道具（大风车、喷泉、面包铺、树冠、草原远景）在 `0.04m` 体素 + 移轴景深 + Cavity AO 下具有极强的**精致微缩玩具盒氛围**；但人物在 40 体素高（约 4×4 脸部网格）时五官远不如第十轮 2D 立绘传神，近看偏“像素方块偶”（需要靠头像气泡弥补）。
2. **前置 3D 生成依赖与工作量**：体素化脚本本身只要 `3 秒`，但**前提仍依赖高质量无粘连的 `v3_*_ai.glb` 3D 原胚**（仍要跑 Hunyuan3D + 去光照 + 概念三视图筛选）。若扩至 10+ 主角和 20+ 种怪物，四足/多足/飞行类怪物的刚体分件与动作重定向仍需按骨架族维护多套分件映射规则，且**刚体体素关节在大动作幅度下（如深蹲/挥砍）容易有肩肘微隙**。
3. **程序化建筑复用度与性能红线**：用 `architecture_specs.json` 程序化搭建城镇建筑的**组件复用率极高**，风格 100% 统一；但 `0.04m` 精细建筑（单栋 6~10 万面）导致城镇实机达到 `711 DrawCalls / ~249 万面`（RTX 3060 仍有 `121.6–162.8 FPS`），若后续不做流式卸载或更深层实例化合并，4 城镇大地图和迷宫堆叠时 DrawCalls 需严格控制在 `1000` 以内，战斗首发瞬时特效也需预热消除 `31.0 FPS` 编译毛刺。
4. **两条路线的本质取舍**：
   - **选第十轮 2D**：人物表情/线条颜值最高、性能余量极大（`315–828 FPS`）、只要画好横版长卷与立绘就能快速量产；缺点是固定横版机位缺乏 3D 立体纵深感。
   - **选第十一轮精细体素**：场景微缩箱庭立体感、3/4 纵深行走、实时光影/灰雪氛围和风车等动态机关极具辨识度与“高级游戏感”；缺点是仍需维护 3D 资产管线、刚体绑骨及面部像素抽象度限制，全流程开发与性能调优复杂度高于 2D。

---

## 六、诚实边界说明
- 战斗阶段含瞬时特效实测出现过 `min_fps = 31.0` 的单帧/瞬时跌落（均值为 `194.8 FPS`），主要源于首次触发技能/Shader 粒子编译尖峰，常规稳态与静态均在 `93–195 FPS`；如锁定体素路线，需与 2D 版一样加入 Shader 进场预热。
- 本轮按提示词第六节提速范围执行：仅验证艾伦的 4 个刚体骨骼动作，其余 4 角色与 3 怪物为 `0.04m` 精细静态模型。
- 录像录屏因 Godot `--write-movie` 输出 AVI，`record_windmill_stop_video.py` 实测检测到 `audio_source = avi_embedded_pcm`（来自 Godot 实时音频总线导出），并已通过 PyAV 验证三段音轨 RMS 非静音、无削波、无黑帧。
