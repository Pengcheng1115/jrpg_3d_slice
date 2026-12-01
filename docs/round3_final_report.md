# 《晨风镇物语 / Windbell Hamlet》第三轮总结验收报告：渲染修正、Nano Banana 四表情与高精度 AI 艾伦

> **验收结论**：**全部通过（PASS）** | **引擎**：Godot `4.7.2.stable`（Forward+，`1920 x 1080`，`4x MSAA + FXAA`） | **Blender**：`5.2.1 LTS` | **云端 AI**：Colab `NVIDIA L4`（`22.03 GB VRAM`）+ Python 3.10 独立环境 `/content/hy310` 原生 `Hunyuan3D-2.1`
> **修改边界合规性**：经独立验证员 `verifier-r3`（`docs/round3_qa_report.json`）审计，`terrain_builder.gd`、`jrpg_terrain_4layer.gdshader`、`grass_field_manager.gd`、`jrpg_grass_multimesh.gdshader`、`battle_controller.gd`、城镇 6 栋建筑布局与 NPC 位置及台词原文均**零修改**。

---

## 一、渲染与镜头修正（Before / After 对比）

### 1.1 抗锯齿 A/B 实测与锁定（1920 x 1080）

| 候选方案 | 配置 | 城镇实测 FPS (`min / avg / max`) | 战斗实测 FPS (`min / avg / max`) | 动态画面观测 | 结论 |
|---|---|---|---|---|---|
| **Candidate A（已锁定）** | `4x MSAA (msaa_3d=2) + FXAA (screen_space_aa=1), use_taa=false` | `164.7 / 326.8 / 823.0` | `144.7 / 239.9 / 292.6` | 草海摇摆与角色跑动下描边、草叶、石板缝隙锐利，零时间性残影 | **采用** |
| Candidate B | `4x MSAA + TAA (screen_space_aa=0, use_taa=true)` | `160.8 / 278.3 / 702.2` | `126.7 / 201.0 / 242.0` | 披风/靴子边缘与草叶间存在明显 TAA 运动拖影，石板和屋顶线条变糊，城镇均值低 `48.5 FPS` | 弃用 |

- 对比截图：[r3_sec1_aa_fxaa_vs_taa.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round3/r3_sec1_aa_fxaa_vs_taa.png)

### 1.2 人物 3 阶卡通着色 + 边缘光 + 细描边

- **3 阶卡通着色（`godot_project/shaders/jrpg_toon.gdshader` + `material_stylizer.gd`）**：仅对 `character` / `monster` 启用 `use_three_band=true`（高光亮部 `ndotl smoothstep 0.35..0.41`、暖中间调 `(0.79, 0.74, 0.70)`、`#6E6278` 冷阴影最小亮度 `0.58` / AI 模型 `0.60`）；建筑与小道具维持 2 阶卡通阴影不变。
- **强化边缘光与细描边**：`rim_power = 3.3`、`rim_intensity = 0.36`（`#FFF3DC`，`smoothstep 0.24..0.52`）；角色与怪物描边厚度由 `0.006m` 减细至 **`0.0032m`**（建筑 `0.010m`、道具 `0.007m`、植被 `0.005m`）。
- 锁定机位改前/改后对比图：[r3_sec1_render_before_after.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round3/r3_sec1_render_before_after.png)（单机位原图：`r3_sec1_before_closeup.png` / `r3_sec1_after_closeup.png`、`r3_sec1_before_town_cam.png` / `r3_sec1_after_town_cam.png`）。

### 1.3 晨风镇跟随镜头拉远与对话特写推入

- **城镇跟随距离**：`town_controller.gd` 将 `CAM_DISTANCE` 由 `6.2m` 调整为 **`8.0m`**（俯角 `-28.0 deg`、`FOV = 40.0 deg`、`yaw` 锁定 `0.0 deg`），平时能看到更宽阔的喷泉广场与周边街景。
- **对话特写推入与复原**：触发 NPC 对话时相机平滑插值推近至约 **`2.41m`** 正 3/4 半身特写（`fwd 1.58m`、`side 1.82m`、`height 1.35m`、`look_height 1.02m`、`FOV 34.0 deg`，含射线防穿墙检测），确保角色完整位于底部对话面板上方；结束对话平滑退回 `8.0m`。
- 镜头对比图：[r3_sec1_camera_8m_and_dialogue_pushin.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round3/r3_sec1_camera_8m_and_dialogue_pushin.png)

---

## 二、5 名现有角色脸部与四表情系统升级

采用 **Nano Banana** 生成 5 名角色的日式 Q 版 `2x2` 四表情原画（清澈大眼配高光 + 4 种可辨识嘴型：普通 / 笑 / 惊讶 / 生气），经 `tools/blender/round3_faces/build_r3_face_characters.py` 集成至全部 5 个 `chars_v2` 模型：

- **2048 x 2048 无缝图集与 Shader UV 偏移切换**：
  - 上三行（`2048 x 1536`）保持 KayKit `8x3` 服装/武器色块（纯肤色 `(0,0)` / `(7,2)` 统一刷平为 `#FAD4B8`），底行 `cy=3` 接入 `4 x 512x512` 表情贴图 `[0 普通, 1 笑, 2 惊讶, 3 生气]`，边缘经肤色采样 + `10-28px` smoothstep 羽化与四周纯肤色误差 **`0.0/255`**，彻底消除方形接缝与下颌过渡条纹。
  - `jrpg_toon.gdshader` 对 Godot `UV.y > 0.752` 且 `UV.x < 0.25` 的面部面片按 `face_expr_index * 0.25` 实时横向偏移（`textureGrad` 无 mipmap 撕裂），所有角色的 3D 鼻尖均软化收小且前脸开放边为 `0`；巴隆、莫里斯胡须/头盔与主角刘海轻微避让避免遮挡眉毛与嘴部。
- **对话逐句自动切表情**：莫里斯绑 `[1 笑, 0 普通, 2 惊讶, 1 笑]`，米娅绑 `[1 笑, 0 普通, 2 惊讶, 3 生气]`，关闭对话自动归 `0`。

| 角色 ID | 三角面数 | 骨骼数 / 动作数 | 内嵌图集分辨率 | Tile0 面部 UV 误差 | 构建耗时 |
|---|---:|---:|---|---:|---:|
| `v2_aren.glb` | `5,832` | `41 / 83` | `2048 x 2048` | `0.0/255` | `25.23 s` |
| `v2_lina.glb` | `6,590` | `41 / 83` | `2048 x 2048` | `0.0/255` | `23.23 s` |
| `v2_baron.glb` | `6,116` | `41 / 83` | `2048 x 2048` | `0.0/255` | `27.05 s` |
| `v2_npc_morris.glb` | `6,426` | `41 / 83` | `2048 x 2048` | `0.0/255` | `23.58 s` |
| `v2_npc_mia.glb` | `7,280` | `41 / 83` | `2048 x 2048` | `0.0/255` | `23.76 s` |

- 5 人正面近景特写：[r3_sec2_five_characters_face_closeups.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round3/r3_sec2_five_characters_face_closeups.png)
- 5 x 4 全表情矩阵检验图：[r3_sec2_expression_matrix_5x4.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round3/r3_sec2_expression_matrix_5x4.png)
- 晨风镇对话逐句切表情实拍：[r3_sec2_dialogue_expression_switch.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round3/r3_sec2_dialogue_expression_switch.png)

---

## 三、Colab Python 3.10 原生 AI 高模艾伦实测

### 3.1 `HF_TOKEN` 检查与环境构建记录（绝不虚假替代）

- **TRELLIS.2 状态**：在 Colab GPU（`NVIDIA L4`, `22.03 GB VRAM`）检测 `google.colab.userdata.get("HF_TOKEN")` 返回 `SecretNotFoundError`（未配置），对 `facebook/dinov3-vitl16-pretrain-lvd1689m` 发请求返回 `HTTP 401 Restricted`。按规范如实跳过 `TRELLIS.2`，仅运行 `Hunyuan3D-2.1`。
- **Python 3.10 原生 `hy3dpaint`（`/content/hy310`）**：使用 `uv venv --python 3.10` 在 Colab 建立独立环境，编译 `custom_rasterizer`（绕过 CUDA 13.0 vs `cu124` 版本检测）与 `DifferentiableRenderer/mesh_inpaint_processor.cpython-310-x86_64-linux-gnu.so`，安装 `bpy 4.0.0`、`basicsr 1.4.2`、`realesrgan 0.3.0`，写入 `sitecustomize.py` 兼容垫片，**100% 运行原生 `Hunyuan3DPaintPipeline`**（`texture_size=4096` + `save_mesh(..., downsample=True)` -> 原生 `2048 x 2048` PBR 贴图；经 `verifier-r3` 核验与原始 `hunyuan21_aren_2048_raw.glb` RGB 像素相关性为 `[1.0, 1.0, 1.0]`，**未用 Blender 2D 概念图投影顶替**）。

### 3.2 艾伦模型规格、实测耗时与排障次数统计

- **三视图设计**：[aren_3view_sheet.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/assets/concept_art/round3_aren_3view/aren_3view_sheet.png)（拆分图 `aren_front.png` / `aren_side.png` / `aren_back.png`，头发与头部/胸甲自然一体成型，对称约 `40 deg` 空手 A-pose）。
- **网格与骨骼规格（`godot_project/assets/chars_v3/v3_aren_ai.glb`）**：
  - 总三角面数：**`17,500` tris**（AI 裸身 `17,200` + KayKit 单手剑 `300`，严格位于 `15,000 - 20,000` 区间）
  - 贴图分辨率：**`2048 x 2048`** 原生 `hy3dpaint` `Aren_AI_Albedo_Native`（`4,531,622 B`）+ 单手剑 `1024 x 1024`，0 外部 URI
  - 骨架与动作：**`41` 骨 `Rig_Medium`**，`14` 条动作轨道（7 套动作 + 7 小写别名），`0` 个零权重顶点，`max_anim_bbox_ratio = 1.0102`（含剑 `1.0365`）
- **实测耗时与失败次数（完整记录，来自 `metrics_round3_ai_aren.json` 与日志）**：
  1. Colab 首次构建 `/content/hy310` 环境（含编译两个 C++/CUDA 扩展）：**`228.29 s`**（3 分 48 秒）
  2. `hy3dshape` 形状生成（`517,232` 密集面 -> `.glb`，含首次拉取权重）：**`195.85 s`**（3 分 16 秒）
  3. `pymeshlab` 去碎片与二次边坍缩简化至 `17,200` 面：**`10.60 s`**
  4. `hy3dpaint` 原生 6 视角 PBR 扩散 + ESRGAN 4x + UV 烘焙 (`2048 x 2048`)：**`126.63 s`**（2 分 07 秒）
  5. 本地 Blender 绑骨 + 配剑 + 14 轨动作烘焙 (`rig_ai_aren.py`)：**`10.67 s`**
  - **失败/排障次数**：环境搭建期共遇 **`3` 次兼容报错 + `1` 次人工传输漏字**并自动修复：① `pymeshlab` 先于 `bpy` 导入引发 `rtcIsSYCLDeviceSupported` 符号冲突（改 `bpy` 优先导入）；② `setuptools >= 82` 移除 `pkg_resources` 触发 `pytorch_lightning` 报错（固定 `setuptools==75.8.2`）；③ Colab 注入 `MPLBACKEND=module://matplotlib_inline.backend_inline`（改为 `MPLBACKEND=Agg`）；④ 一次脚本手粘缺字符改用 CORS+PNA 字节校验重传。修复完成后的执行期稳定一次通过，**人工三维建模步数 = `0`**。

### 3.3 新旧艾伦效果对比与 10 名主要角色耗时评估

- 游戏 `8.0m` 跟拍同框对比：[r3_sec3_aren_gameplay_cam_compare.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round3/r3_sec3_aren_gameplay_cam_compare.png)
- 对话特写同框对比：[r3_sec3_aren_dialogue_closeup_compare.png](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round3/r3_sec3_aren_dialogue_closeup_compare.png)
- 行走与挥剑动作演示（1920 x 1080 @ 60fps，600 帧 / 10.0s）：[r3_sec3_aren_walk_attack_demo.mp4](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round3/r3_sec3_aren_walk_attack_demo.mp4)
- **直观对比结论**：**新版 AI 艾伦明显更精致。**无论在 `8.0m` 游戏常规视角还是对话近景特写中，新版艾伦一体成型的分层短发刺梢、5 根分明的手指、立体肩甲护腕包边、金色腰带扣与衣袍褶皱剪影，均显著优于 KayKit 积木式头发与手套方块体；且行走跨步与挥剑举起/劈砍时头发与四肢贴合稳定、无顶点拉扯。唯一的视觉差异在于 `hy3dpaint` 原生贴图自带轻微暖棕肤色/烘焙暗部，显得略深于现有 `#FAD4B8` 超浅桃粉 Q 版配角。
- **按此流程制作 10 名主要角色的时间预估**：**端到端总计约 `3.5 - 5.0` 小时**：
  - **纯 GPU 与自动化算力阶段（约 `60 - 75` 分钟）**：Colab `/content/hy310` 环境一次性就绪后无需重复搭建，单人实测 `shape + 减面 + paint + 本地绑骨` ≈ `5.7` 分钟（`195.85 + 10.60 + 126.63 + 10.67 = 343.75 s`），10 名角色连续推理 + 1–2 个复杂服饰补跑重试合计约 `60 - 75` 分钟。
  - **前期生图与后期人工把关（约 `2.5 - 3.5` 小时）**：Nano Banana 三视图抽卡定稿并确保与前作头身比对齐（每人约 8–12 分钟，共约 `1.5 - 2.0` 小时）；逐个核验手指/武器挂槽角度、局部皮肤权重与白平衡统一微调（每人约 6–9 分钟，共约 `1.0 - 1.5` 小时）。

---

## 四、独立终检实测汇总（`verifier-r3`，1920 x 1080）

- **`--benchmark`（`4x MSAA + FXAA` + 3 阶卡通 + 细描边 + 新 2048 脸部）**：
  - 晨风镇：**`min 171.8 / avg 323.0 / max 668.9 FPS`**（`579` draws，`567,622` tris）
  - 独立草原战斗场景：**`min 169.2 / avg 236.5 / max 291.5 FPS`**（`565` draws，`652,958` tris）
- **`--headless --import --quit`**：退出码 `0`（0 Error / 0 Warning）
- **`--auto-demo`**：退出码 `0`（`44.47 s` 全流程通关，0 报错）
- **`--verify-edge`**：退出码 `0`（Ether `45/45`、Defend `mp_delta=0`、Defeat 弹窗、北门返回 `(0.0, 0.0165, -27.0)`）

---

## 五、关键产出文件索引

- 渲染与镜头脚本：`project.godot`、[jrpg_toon.gdshader](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/shaders/jrpg_toon.gdshader)、[jrpg_outline.gdshader](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/shaders/jrpg_outline.gdshader)、[material_stylizer.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/scripts/visual/material_stylizer.gd)、[scene_environment.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/scripts/visual/scene_environment.gd)、[town_controller.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/scripts/town/town_controller.gd)
- 4 表情升级管线与资产：[build_r3_face_characters.py](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/tools/blender/round3_faces/build_r3_face_characters.py)、`godot_project/assets/chars_v2/v2_{aren,lina,baron,npc_morris,npc_mia}.glb`
- Colab Py3.10 原生 AI 管线与对比资产：[round3_ai_aren_py310.ipynb](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/colab/round3_ai_aren_py310.ipynb)、[run_round3_ai_aren_py310.py](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/colab/run_round3_ai_aren_py310.py)、[hunyuan21_aren_2048_raw.glb](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/third_party_packs/round3_ai_raw/hunyuan21_aren_2048_raw.glb)、[rig_ai_aren.py](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/tools/blender/round3_ai_aren/rig_ai_aren.py)、[v3_aren_ai.glb](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/assets/chars_v3/v3_aren_ai.glb)
- 验收数据：`docs/metrics_r3_{render,faces,ai_aren}.json`、[round3_qa_report.json](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/docs/round3_qa_report.json)
