# 第二轮阶段一：CC0 3D 素材包下载评估与同机位实机对比报告

> **阶段门控**：本报告严格只完成素材搜寻、官方下载、同测试舞台同机位实机渲染及优缺点客观对比；**未修改第一轮任何城镇/战斗玩法逻辑**。现停下来等你拍板选定方案。

---

## 一、三套主力免费候选包核心对比表（均基于本地实测解包数据）

| 评估维度 | **KayKit（Kay Lousberg）** | **Quaternius（Tomas Laulhe）** | **Kenney 3D（Kenney.nl）** |
|---|---|---|---|
| **官方来源与下载包** | GitHub 官方库 + itch.io：<br>• Character Pack: Adventures 1.0<br>• Character Pack: Skeletons 1.0<br>• Medieval Hexagon Pack 1.0<br>• Dungeon Remastered 1.0<br>• Forest Nature Pack 1.0 Free | Quaternius itch.io（均为免费 Standard 子集）：<br>• Universal Animation Library<br>• Universal Base Characters & Modular Outfits<br>• Characters: Fantasy Races (2026)<br>• Bestiary: Dungeon Monsters (2026)<br>• Medieval Village & Stylized Nature MegaKit<br>• 旧版 Monster Pack / Easy Enemies / Dungeon | Kenney.nl 官网：<br>• Fantasy Town Kit (v2.0)<br>• Mini Dungeon (v2.0)<br>• Mini Characters 1 (v2.0)<br>• Nature Kit (v2.1)<br>• Graveyard Kit |
| **授权类型** | **CC0 1.0**（全部 5 包，可自由商用、修改、免署名） | **混合授权**：2018–2025 8 个旧包为 **CC0 1.0**；2026 两款新包（Fantasy Races / Bestiary）已改用 **QAL v1.0**（仍免费可做商业游戏且免署名，但禁止把资源本身再打包分发） | **CC0 1.0**（全部 5 包，可自由商用、修改、免署名） |
| **下载总大小（实测）** | **32.33 MB**（5 个 ZIP，33,901,992 B） | **685.11 MB**（10 个 ZIP，718,391,899 B；仅 15 个测试 `.glb` 就占 `254 MB`） | **22.73 MB**（5 个 ZIP，23,836,627 B，含 `660` 个模型） |
| **目标风格契合度（3–4 头身 DQ11/FF9）** | **~2.1 头身圆润积木 Q 版**。虽比 3.5 头身日系略矮胖，但头盔、表情、服饰、武器质感精致讨喜 | **严重不符（6.5–7.2 头身偏写实西幻）**。体格修长写实，更像欧式写实 RPG 而非 Q 版卡通 | **~2.0 头身极简玩具方块**。方形乐高感过重、手部无握持精细造型，偏小品休闲风 |
| **人物绑骨与通用性** | **已绑骨**（`Rig_Medium` 41 骨含 IK 与左右手挂点 `handslot.l/r`，全员与骷髅通用） | **已绑骨**（UE5/Godot 65 骨），但人物原模型自带 **0 条动画**，必须用 `UAL1_Standard.glb` 做骨骼旋转差值重定向 | **已绑骨**（简易 7 骨：`root/torso/head/arm/leg`；Graveyard 角色为节点层级动画；无武器挂点骨） |
| **7 大核心动作覆盖** | **7/7 原生全齐**（共 76–95 个动作）：`Idle`、`Walking_A`、`Running_A`、`1H_Melee_Attack_Chop`、`Spellcast_Shoot`、`Hit_A`、`Death_A` | **0 原生 -> 重定向后 7/7 齐**（借助 UAL1 43 动作：`Idle_Loop`、`Walk_Loop`、`Sprint_Loop`、`Sword_Attack`、`Spell_Simple_Shoot`、`Hit_Chest`、`Death01`） | **5/7 原生齐**（共 32 条剪辑）：有 `idle`、`walk`、`sprint`、`attack-melee-right/left`、`die`；**缺少原生 `cast`（施法）与 `hit`（受击）** |
| **可用人物与换装/换发型能力** | **5 名冒险者**（Knight / Mage / Rogue / Rogue_Hooded / Barbarian）；可开关头盔/帽/披风及自由换 27 把武器盾牌；**不能换发型，缺平民村民装** | Base+Outfits 模块化可换 **6 种发型、2 眉、4 套农民/游侠服装与多部位拆件**；Fantasy Races 仅 4 个整模且免费版 `Elf_Female` 无外穿衣物 | **20+ 迷你角色**（骑士/女村民/卫兵/工人等，作城镇 NPC 丰富）；**不能换装或换发型**（服装头发焊死在贴图上） |
| **怪物种类与数量（含非人形）** | 免费版 **4 只人形骷髅**（战/法/贼/小兵）；**非人形怪 0 只**（无史莱姆/野兽） | 2026 新版仅 **2 只人形怪**（Imp, Puglin）；旧版 CC0 有 Slime/Bat/Dragon/Frog/Rat/Snake/Spider/Wasp **8 种非人形**，但旧版无贴图平涂且比例巨型（`2–5m`） | 共 **6 种人形变体**（Orc, Skeleton, Ghost, Vampire, Zombie, Alien）；**非人形怪 0 只** |
| **城镇 / 自然 / 地下城覆盖** | • **城镇**：18 类六角建筑 x 4 色（注意是 `0.99–1.46 m` 微缩战棋比例，需放大 4 倍或配合旧版模块化建筑）<br>• **自然**：105 件（树/石/灌木/草，缺花 `0`）<br>• **地下城**：203 件（门/墙/地刺/宝箱极其完整，4m 比例直接匹配人物） | • **城镇**：176 块高精度 PBR 零件（细节最细腻，但 `0` 成品屋需自己拼，且单屋 `40–50 MB`）<br>• **自然**：68 件写实树与花草（花草原生高达 `1.3–2.4m` 需大缩）<br>• **地下城**：仅 2019 年旧版 48 件无贴图低模 | • **城镇**：167 块零件（无成品屋需拼接，1:3 迷你尺寸需放大 `2.1x`）<br>• **自然**：329 件（旧版 `metallic=1` 须修复防发黑，色偏青绿）<br>• **地下城**：30 件基础迷你零件 |
| **同作者与风格一致性** | **极高**：5 套同作者、同 1024px 调色板材质、硬边倒角语言 100% 统一 | **跨年代严重割裂**：2024–2026 高清 PBR 建筑人物 vs 2018–2019 纯色块面怪物地牢像两款游戏 | **中上**：4 套新版画风一致，但 `Nature Kit` 为青绿纯色块略跳脱 |

---

## 二、补充免费 CC0 与付费参考素材（仅列出名称、链接与价格，绝未购买）

### 2.1 可用免费 CC0 补充包
- **Tiny Treats Free CC0 Sets**（Baked Goods / Pretty Park / House Plants 等）：[https://tinytreats.itch.io/](https://tinytreats.itch.io/)，CC0 1.0 免费（可选 `.blend` 源文件 USD 3.95）。由 KayKit 同工作室（Kay 与 Isa 协作）出品，画风与 KayKit 100% 无缝兼容，极适合补充城镇面包摊、公园长椅、花草盆栽。
- **KayKit Medieval Builder Pack (Legacy Free)**：[https://kaylousberg.itch.io/kaykit-medieval-builder-pack](https://kaylousberg.itch.io/kaykit-medieval-builder-pack)，CC0 1.0 免费，补充可拼装门窗城墙组件。
- **Kenney 其他 CC0 套件**：[Castle Kit](https://kenney.nl/assets/castle-kit)、[Retro Fantasy Kit](https://kenney.nl/assets/retro-fantasy-kit)、[Mini Arena](https://kenney.nl/assets/mini-arena)（均为 CC0 1.0 免费）。
- **Poly Pizza CC0 合集**：[https://poly.pizza/](https://poly.pizza/)，汇集单个可下载道具（火把、药水、木桶），适合零星补缺。

### 2.2 付费参考包清单（Strictly Research Only — 未购买）
| 付费包名称 | 平台与作者 | 参考价格（USD） | 官方链接 | 适配度与评价 |
|---|---|---|---|---|
| **The Complete KayKit** | itch.io (Kay Lousberg) | **USD 150.00**（买断含全套现有与未来更新及 `.blend`） | [kaykit-complete](https://kaylousberg.itch.io/kaykit-complete) | 若选定 KayKit，一次解锁全部拓展角色/怪物/RPG 道具源码，直接补足免费版缺怪物与平民装的问题 |
| **Tiny Treats - Collection 1 / 单包** | itch.io (Isa) | **USD 19.95**（12 套合集）/ 单主题 **USD 7.95** | [collection-1](https://tinytreats.itch.io/collection-1) | 与 KayKit 同源同材质，专精烘焙店外立面、室内家具与装饰，非常适合扩充城镇精细度 |
| **Meshtint Cute Series / Monsters Ultimate** | Unity Asset Store / Meshtint | 单包 **USD 4.99–19.99**（促销 **USD 2.49** 起）；怪物大合集 **USD 109.90–159.90**（促销 **USD 35.97–119.90**） | [Meshtint UAS](https://assetstore.unity.com/publishers/3867) | 最贴近 DQ 式日系 Q 版怪物生态（史莱姆/幼龙/宝箱怪带进化与动画），但为 Unity 包且缺城镇建筑 |
| **POLYGON - Fantasy Kingdom** | Unity Asset Store (Synty) | **USD 349.99**（常见 50% 促销 **USD 174.99**） | [POLYGON Fantasy Kingdom](https://assetstore.unity.com/packages/3d/environments/fantasy/polygon-fantasy-kingdom-pack-art-by-synty-164532) | 虽体量极大，但为 7 头身偏写实且**不带任何动作**，价格昂贵，不建议 |

---

## 三、推荐选型与原因

### 强烈推荐选择：**方案 A — 以 `KayKit` 作为核心主力 + 免费 `Tiny Treats` CC0 道具 + Colab 实跑 AI 补齐非人形怪物**

1. **视觉统一性与完成度最高（看同机位截图立判）**：在相同光影与石板地台上，`KayKit` 角色材质层次、五官、武器装备细节以及跟周边建筑/森林/地牢道具的风格融合度明显最像“同一款完整商业独立游戏”；而 `Quaternius` 人物不仅变成 7 头身偏写实且免费版女精灵无外穿衣服，与老旧平涂绿史莱姆严重串戏；`Kenney` 角色太过玩具方头、手无抓握武器动作偏生硬。
2. **省去 80% 骨骼与动作返工**：`KayKit` 原生 41 骨与 `7/7` 核心动作全齐，直接可驱动我们的战斗（攻击/施法/受击/倒地）与小镇（待机/走/跑），还带可拆换武器盾牌与帽子披风；不像 `Quaternius` 要做复杂的旋转差值重定向，也不像 `Kenney` 缺施法/受击动作。
3. **短板恰好与第二轮技术目标形成闭环**：
   - 免费 KayKit 只有骷髅、没有非人形怪——这**正好配合第二轮第 2 条要求「用 Colab 实际跑通 Hunyuan3D / TRELLIS 生成 1 只非人形怪物并套用统一卡通着色器合流」**，测试 AI 补缺能力；
   - 建筑与城镇可把 `Medieval Hexagon` 等比放大或结合 `KayKit Dungeon / Medieval Builder Legacy` 与免费 `Tiny Treats` CC0 道具装饰（木桶、摊位、盆栽、花朵），再用统一卡通描边着色器拉齐质感。
   - **唯一需你知悉的客观妥协**：KayKit 本身是 `~2.1` 头身圆润 SD 积木 Q 版而非 `3.5` 头身修长日系比例（但目前全网免费 CC0 体系中不存在完全齐备 3.5 头身 DQ11 式且带全套建筑自然地下城的作品；相比 7 头身写实或 2 头身方块，KayKit 是当下效果最稳的最优解）。
