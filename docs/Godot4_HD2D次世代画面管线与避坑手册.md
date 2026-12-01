# Godot 4 次世代 HD-2D 画面管线与实机避坑手册

> 提炼自《晨风镇物语》Round 25–27 实机验证（**Godot 4.7.2 Forward+ · Blender 5.2.1 · Windows RTX 3060 笔记本**）。  
> 实机基线：**1080p HUD 开启稳态 `174.8 FPS`**（`1% Low = 101.5 FPS`，`0.1% Low = 58.6 FPS`，`Max = 18.72 ms`，`Draw Calls` 均值 `418`，`4,738` 源网格合批为 `39` 块，新增 AI 生图成本 `\$0.00 USD`）。  
> 适用于后续《永夜》《FF6 HD-2D 重制》等任何 3D 场景 + 高清像素精灵 JRPG 项目。

---

## 一、核心美术与渲染架构（为什么这一套既锐利又像次世代 HD-2D）

1. **视觉分层策略（绝不混糊）**
   - **人物 / NPC / 小动物**：高清像素精灵（`filter_nearest`，关闭 FXAA/TAA），保持《八方旅人 2》《三角战略》级锐利轮廓。
   - **建筑 / 道路 / 家具 / 道具**：**100% 真 3D 像素贴图实体网格**（零环境 2D 纸片），静态部分按 `40m` 空间分块打包进 `Texture2DArray` 超级合批，把几千个网格压到 `35–45` 个渲染块。
   - **崖壁 / 远山 / 礁石 / 松树 / 橡树 / 藤蔓 / 瀑布 / 老虎窗 / 锥顶塔**：**Blender 5.2.1 脚本雕塑 GLB**（自带烘焙顶点色缝隙 AO `COLOR_0` + 外向法线），彻底打破纯代码方块感。
   - **水面 / 雾瀑 / 丁达尔光 / 电影感调色**：5 支轻量专用 `.gdshader` + `GPUParticles3D` 柔和水雾粒子。
2. **AI 生图成本规范**
   - 优先使用 **Google Flow**（如已安装 `antigravity-flow` 插件驱动 ULTRA 0-credit `Nano Banana 2.1`，或本地 Flow CLI），常规材质做旧、法线/粗糙度生成与地形雕塑全部本地 Python + Blender 批处理完成（`\$0.00 USD`）。

---

## 二、Blender 5.2.1 雕塑套件规范（可直接复用）

参考脚本：`tools/round27/build_r27_blender_kits.py`  
导出清单：`godot_project/assets/round27_nextgen/meshes/r27_mesh_manifest.json`

### 1. 标准 16 类可复用套件与预算
| 类别 | 推荐文件名 | 面数预算 | 建模与构型硬要求 |
| :--- | :--- | :--- | :--- |
| 阶梯地质崖壁（3 款） | `cliff_strata_a/b/c.glb` | `< 1,200` tris | 背面平齐方便贴墙，正面做阶梯岩层切面 + 缝隙/底部顶点色 AO |
| 远景高山（3 款） | `mountain_peak_a/b.glb`, `mountain_ridge_c.glb` | `< 2,000` tris | **严禁做对称圆锥/金字塔**！必须做宽基底、非对称多峰脊、侵蚀冲沟、缓坡山脚裙边（`Y_base = 0`） |
| 梯田山坡 | `wheat_hill_slope.glb` | `< 1,400` tris | 弧形多阶梯田，方便表面铺设 `MultiMesh` 麦浪/花田 |
| 河岸礁石（2 款） | `river_boulder_a/b.glb` | `< 1,300` tris | 底部湿暗 AO、顶面略平，用来包边河岸与瀑布水潭 |
| 高山针叶松（2 款） | `pine_tree_tall.glb`, `pine_tree_cluster.glb` | `780–1,850` tris | 错层下垂松枝塔形轮廓，比圆球树更能立刻拉出欧洲山城/JRPG 高级感 |
| 有机多叶团橡树 | `oak_tree_organic.glb` | `< 2,000` tris | 外扩树根 + 分叉主枝 + `18–20` 个带空隙的棱面小叶簇（**不要做成光滑大泥团**） |
| 悬垂崖藤 | `cliff_vine_drape.glb` | `< 700` tris | 原点在顶部挂点（`Y <= 0`），直接挂桥墩与挡土墙上缘 |
| 弯曲弧面瀑布 | `curved_waterfall_sheet.glb` | `< 1,200` tris | 抛物线弧面，`UV.x in [0, 1]` 左右，`UV.y in [0, 1]` 严格自上而下 |
| 欧式建筑件（2 款） | `roof_dormer_euro.glb`, `conical_turret_roof.glb` | `230–650` tris | 老虎窗打破平屋顶单调；八角收腰圆锥尖塔顶 + 黄铜尖刹快速打造门楼与法师/星光塔 |

### 2. Blender -> Godot 导出铁律
- 所有网格必须导出：`POSITION`、`NORMAL`（严格朝外）、`TEXCOORD_0`、`COLOR_0`（缝隙与底部 AO，建议暗缝 `0.45–0.65` 到亮脊 `1.0`）。
- 材质槽使用稳定语义名（如 `mat_pine_bark`、`mat_pine_foliage`、`mat_dormer_wall`、`mat_dormer_roof`、`mat_dormer_glass`），进 Godot 后按材质名批量覆盖像素 PBR 材质，**着色器必须乘上 `COLOR.rgb`** 才能保留 Blender 烘焙的立体 AO。
- 每次新增或重导出 `.glb` / `.png` 后，**必须执行一次无头导入**再跑游戏或测试：
  ```powershell
  & 'E:\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe' --headless --path '<你的godot_project路径>' --import --quit
  ```

---

## 三、PBR 像素贴图做旧与防过曝管线

参考脚本：`tools/round27/master_r27_textures.py`

### 为什么早期版本看起来“塑料/泛白/花屏”？
1. **反照率过高（Albedos too bright）**：纯白石膏、浅灰石板在 `2.0+` 黄金太阳光下直接过曝成惨白死区。
   - **标准做法**：将石膏均值压在暖米/赭石 `RGB ~ [175, 155, 118]`，广场石板 `RGB ~ [162, 140, 104]`，街道圆石 `[136, 110, 71]`，草地 `[100, 102, 60]`，并加深砖缝/木缝暗沟 + 提升法线凹凸强度 `1.25x–1.35x`。
2. **岩壁贴图做成水平高对比条纹**：放大到 12m 崖壁上会变成刺眼的“橙黑斑马线”或“砌砖墙”。
   - **标准做法**：采用低饱和砂岩-板岩灰褐基调（`#4B423D` / `#6E5D50` / `#8B7460`）加斜向裂隙与微苔藓斑点，所有平铺贴图脚本内强制断言 `wrap_diff_h == 0.0` 且 `wrap_diff_v == 0.0`（零接缝）。
3. **纹理大尺度去重复（Macro Weathering）**：
   - 在世界空间着色器里叠加低频 3D 噪点（`0.84..1.14` 或 `0.91..1.08`），广场地砖和长墙立刻拥有自然风化明暗起伏，彻底消除“壁纸贴图感”。

---

## 四、5 支次世代核心着色器与黄金参数（可直接套用）

全部位于 `godot_project/shaders/round27_nextgen/`：

### 1. 世界空间三平面岩壁 + 宏观远山（`r27_hd2d_cliff_triplanar.gdshader`）
- **近景崖壁/礁石**（`macro_mountain_mode = 0.0`）：
  - `triplanar_scale = 0.17`（避免小碎砖感），仅 8 次纹理采样（主平面读粗糙度，草地用标量粗糙度 `0.88`，省 GPU 带宽）。
  - 自动按法线 `wn.y` 超过 `top_grass_threshold = 0.60` 时顶部量化混草；低于 `wet_waterline_y = 1.6` 自动变暗发亮（湿润水线）。
- **远景群山**（`macro_mountain_mode = 1.0`）：
  - **关键避坑**：远山绝不要继续贴近景岩壁纹理（一定会看出水平砖纹/条纹）！开启 `macro_mountain_mode = 1.0` 后完全绕过平铺贴图，改用多倍频程序化山脊岩色（`#5D5852`/`#7C7266`）+ 低坡深林绿（`#3A5442`）+ 高峰雪岩亮顶 + 暮色蓝灰空气透视雾（`#6E8AA8`），并乘以 Blender 顶点色 AO。

### 2. 深翡翠深度吸收水体（`r27_hd2d_water_emerald.gdshader`）
- **核心配方**：通过 `hint_depth_texture` + `INV_PROJECTION_MATRIX` + `INV_VIEW_MATRIX` 还原真实垂直水深 `water_depth = v_world_pos.y - world_bed.y`，按深度做 5 阶像素量化色带吸收：
  - 浅岸 `#2D7B72` -> 中深 `#145056` -> 深渊 `#07232C`，配金色像素波光 `#FFE298` 与深度触发岸边白沫（`foam_depth = 0.42`）。
- **三条必看水体铁律**：
  1. **河床必须挖深**：水面下河床至少低 `1.6m–2.8m`（喷泉池底至少低 `1.1m`），否则整片水面全是浅水亮青或纯白泡沫。
  2. **开阔水面严禁画 UV 边界白沫**：仅在 `radial_mode == true`（封闭喷泉/圆潭）时画 UV 边缘白沫；开阔河/港/海（`radial_mode == false`）只能由 `DEPTH_TEXTURE` 触发岸沫，并把远海无缝延展至 `±460m`（海底 `Y = -5.5m`），杜绝海面出现“90° 白色矩形框”。
  3. **多边形水池绝不用方形水面**：八角/圆形喷泉必须用同形状多边形/16 边圆盘网格（半径严格 `<= 内沿半径 - 0.10m`），防止水面四角穿出石边；街边极浅排水沟（`< 5cm`）不要套水体着色器，改用湿润苔藓石材质。

### 3. 弧面瀑布 + 真实 `GPUParticles3D` 柔和水雾（`r27_hd2d_waterfall.gdshader`）
- 用 Blender 弧面瀑布片配合双层向下滚动的翡翠/白沫噪点着色器（由 `u_anim_time` 驱动，方便录像和定格一致）。
- 落水潭与水车出水口用 `GPUParticles3D` 发射柔和喷雾（`QuadMesh` + 高斯径向衰减 Alpha 贴图，**透明度控制在 `0.35–0.42`**，不要用高不透明硬球；设 `preprocess = 1.5s` 让首帧截图即有完整雾气）。

### 4. 体积丁达尔光束（`r27_hd2d_godray.gdshader`）
- `render_mode blend_add, depth_draw_never, cull_disabled, unshaded;`
- 颜色 `#FFCA78`，核心是三重软衰减：`fade_top * fade_bot * pow(abs(dot(NORMAL, VIEW)), 1.65)`（菲涅尔边缘溶解），从任意角度看都不会出现生硬几何圆锥边。
- 推荐强度：峡谷室外光柱 `intensity = 0.14–0.16`，大酒馆斜射窗光 `intensity = 0.16–0.18`（放室内组内，切开屋顶后依然氛围拉满）。

### 5. 《八方旅人 2》级调色与微缩移轴后处理（`r27_hd2d_post_grade.gdshader`）
- **像素锐利红线**：画面竖向中部 `v in [0.18, 0.84]` 强制 **0 模糊**，仅上下边缘开启 12-tap 柔和散景（支持 `[T]` 键开关，进室内自动衰减至 `15%`）。
- **分色调色 + 阴影防压黑保护（核心踩坑修法）**：
  - 暗部偏向暮蓝 `vec3(0.94, 0.97, 1.06)`，亮部偏向暖金 `vec3(1.06, 1.01, 0.92)`。
  - **必加阴影托底（Shadow Toe）**：直接写 `(col - 0.5) * 1.07 + 0.5` 会把 `luma < 0.033` 全部截断成死黑！必须叠加冷暮蓝托底 `vec3(0.016, 0.019, 0.028) * (1.0 - smoothstep(0.0, 0.22, luma))`，且 S 曲线与暗角按 `smoothstep(0.05, 0.28, g_luma)` 保护暗部。

---

## 五、黄金时刻明暗对比（Chiaroscuro）光照参数表

参考脚本：`godot_project/scripts/round27_nextgen/r27_hd2d_lighting_rig.gd`

### 1. 抗锯齿与阴影设置（HD-2D 保锐利铁律）
- `vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED`（**禁用 FXAA**，否则像素人物糊成一团）
- `vp.msaa_3d = Viewport.MSAA_4X`
- `vp.use_taa = false`（**禁用 TAA**，避免像素精灵拖影）
- `SHADOW_QUALITY_SOFT_MEDIUM` + `ENV_SSAO_QUALITY_LOW`（半分辨率 SSAO 性能极高）

### 2. 已验证实机光照与室内外平滑切换参数
| 参数项 | 室外黄金时刻 | 室内（大酒馆/行会） | 说明 |
| :--- | :--- | :--- | :--- |
| 主光方向 `SUN_RAY_DIR` | `(0.62, -0.34, -0.71)` | 同左 | 低角度斜侧逆光，拉出长投影与建筑立体感 |
| 主光色 / 强度 | `#FFBE6E` / `2.08` | `#FFBE6E` / `1.32` | 4-split 阴影 `172m`，`shadow_opacity = 0.86` |
| 冷天光补光 `fill_light` | `#4D7AC4` / `0.54` | 同左 | 无阴影，让阴影面呈优雅冷蓝而非脏灰 |
| 暖地面反光 `bounce_light` | `#F0B268` / `0.26` | 同左 | 仰角向上补光，避免屋檐底与树底发黑 |
| 环境光 `ambient_light_energy` | `0.78` (`#5476B2`, sky `0.54`) | `0.48` | 通过 `set_indoor_blend(0..1)` 平滑过渡 |
| 色调映射 `ACES` 曝光 | `0.96` (`white = 2.5`) | `1.02` | 配合室内吊灯+壁炉火，保证室内暖暗不压黑 |
| `SSAO` | `intensity=1.48, radius=0.78, power=1.32` | 同左 | 墙角/台阶/桌椅底立刻长出微缩模型接触阴影 |
| `Bloom / Glow` | `threshold=1.08, intensity=0.28, bloom=0.06` | 同左 | 只让烛火、窗光、水波高光微泛金晕 |
| 双层雾（深度 + 高度雾） | `#9CBCD4`, `begin=68m, end=265m, density=0.26, height=6.0m, h_density=0.015` | 同左 | 低谷薄雾 + 远山空气感 |
| 室内可读性门禁 | — | `mean_luma >= 0.28`, `dark_pixel_ratio < 0.22` | 2F 夹层与背光北露台需配适量暖色无影补光点光 |

---

## 六、合批、性能与实机防雷红线（10 条血泪避坑）

1. **绝不在不透明着色器里写 `ALPHA = 1.0;`**：在 Godot 4 中只要着色器写入 `ALPHA` 就会被踢出 Early-Z 队列，大幅掉帧并产生排序错乱。`MultiMesh` 草/麦田也尽量避免 `discard` 以保 Early-Z。
2. **手写 `SurfaceTool` 三角绕序必须严格顺时针（CW）**：逆时针绕序会在 `cull_back` 下整面背面剔除隐形。
3. **纹理键名统一去后缀**：`get_world_mat(tex_key)` 内部必须 `tex_key.trim_suffix(".png")`，否则传 `"xxx.png"` 会拼成 `.png.png` 静默回退纯米色占位。
4. **静态合批与 GLB 分离**：基础方块/建筑/静态 3D 道具走 `40m` 空间分块 `Texture2DArray` 合批；多表面 Blender GLB 与三平面着色器网格设 `static_batch = false`，既保多材质又把 Draw Calls 控制在 `400` 左右（稳态 `170+ FPS`）。
5. **垂直立体城防穿模与防透天**：
   - 下层雕塑崖壁顶高必须压在上层甲板底面以下（`Y_top <= 上层高度 - 0.85m`），杜绝岩尖刺穿路面。
   - 雕塑崖壁背后必须铺连续实心暗岩挡墙，防止视角从桥下/楼间看到背后透天空洞。
   - 悬挑栈道下方用**垂直落地石墩**直抵地面/河床，严禁用悬空斜撑或半空斜梯。
6. **楼梯与通道真按键实走验证**：楼梯绝不可插入上层实体底板或栏杆；主道/门楼/电梯口全路径必须用真实 WASD 连续移动逐段跑通（不要只做坐标瞬移检查）。
7. **2D 像素精灵走路与队友防雷**：
   - 走路不要用不同裁剪框高度直接硬塞进固定 Quad（会导致人物“走路变粗变矮”），必须统一基准脚底与像素-世界比例（`px_per_m`）。
   - 队友跟随加距离滞回与静止锁态，避免原地转视角时无意义转圈。
8. **严禁并发跑两个 Godot GPU 实例**：Windows 单卡并发跑 Vulkan 极易抢占显存和失真帧率，所有 `verify_gate` / `capture_showcase` / `record_demo` 必须严格串行。
9. **视觉审查绝不能只看数字**：每次大改画质后，必须把全部实机截图 + 前后同机位对比图交给独立的视觉审查员逐图挑刺（本轮初审就是靠肉眼抓出了喷泉四角水穿模、海面矩形白边、远山砖纹、瀑布穿屋顶、前景空摊位 5 处指标测不出的硬伤）。
10. **旧版永不破坏**：新轮次画质升级一律建独立目录、独立 `.tscn` 与独立 `.bat`，方便随时同机位对比和回退。

---

## 七、新项目 10 分钟快速复用清单

### 1. 直接拷贝即可起步的最小核心文件包（来自 `jrpg_3d_slice`）
- **Blender 雕塑生成器**：`tools/round27/build_r27_blender_kits.py`
- **PBR 贴图做旧脚本**：`tools/round27/master_r27_textures.py`
- **5 支次世代着色器**：`godot_project/shaders/round27_nextgen/` 整目录
- **3 个核心运行时框架**：
  - `godot_project/scripts/round27_nextgen/r27_hd2d_materials.gd`（材质库 + GLB 加载器 + `40m` 分块合批 + God-Ray 生成器）
  - `godot_project/scripts/round27_nextgen/r27_hd2d_lighting_rig.gd`（黄金时刻光照 + 室内外渐变 + 360° 雕塑远山/无缝海/麦田/飞鸟）
  - `godot_project/scripts/round27_nextgen/r27_prop_3d_library.gd`（全套真 3D 像素道具、松/橡/礁石/藤蔓/老虎窗/尖塔、锻铁吊灯、壁炉吊锅、晾衣绳）

### 2. 下次开新项目直接发给 AI 的复用指令模板
> 请先读取 `C:\Users\82362\.gemini\antigravity\scratch\jrpg_3d_slice\docs\Godot4_HD2D次世代画面管线与避坑手册.md`（或全局技能 `ai-jrpg-art-ui-pipeline`），复用其中的 Godot 4.7.2 + Blender 5.2.1 次世代 HD-2D 渲染管线（5 支着色器、做旧 PBR 标准、黄金时刻 Chiaroscuro 光照、40m 空间分块合批与 10 条避坑红线）来搭建本项目场景，确保 RTX 3060 1080p 稳态 >= 60 FPS，并用独立视觉审查逐图验收。
