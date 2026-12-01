# 第十八轮 `/goal` 交付报告：《异度之刃2》5 级立体主城、四向方形扩展大区、背墙透视防遮挡、完整 RPG 商店系统与 6 座逐层切片零绿边室内

- **交付状态**：`PASS`（1920x1080 VSync OFF 实机 E2E `overall_status=PASS`, `errors=[]`, `FINAL_GODOT_PROCS=0`）
- **基线备份**：`backups/pre_round18_xc2_vertical_city_backup/`（15 份核心脚本与场景备份）
- **对白与主线数值隔离**：未改动任何 `data/dialogue/*.json` 对白，保留既有主角队伍原始基线属性（`230/180/145 HP`），仅增量扩展金币、装备加成、商品、炼金、委托、宝箱状态与 `--voxel-r18-xc2-e2e` 启动标记。

---

## 1. 六大核心痛点改造与实测闭环结果（A1–A4 + `/goal`）

| 痛点 | 改造方案 | 实机 1920x1080 VSync OFF 验证结果 |
|---|---|---|
| **1. 楼梯错位 + 6. Z轴过矮（借鉴异度2）** | 统一参数化模数阶梯 `_build_exact_modular_stair()`（踏步精确整除 0.25m、首尾 0.03m 搭接、抵地实心斜梁、齐斜率扶手 + `ConvexPolygonShape3D` 斜坡碰撞）；融合《异度之刃2》阿尔巴·马格与阿伐利缇亚打造 **`0 -> +5 -> +10 -> +16 -> +22m` 5 级 Z 轴立体主城**（十字拱廊底街、跨街天桥、2 座风场升降梯、`+22m` 滑翔台）。 | `20/20` 主城阶梯航点无跳跃全 `on_floor=true` 登顶 `22.0m`；`city_lift_lower (0/5/10m)` 与 `city_lift_upper (10/16/22m)` 各停靠层 `on_floor=true`；`+22m` 风铃滑翔水平距离 **`55.92m`**；`Space` 地面跳 `+1.17m`，`climbing_removed=true`。 |
| **2. 阴影糊暗 + 人物背面遮挡** | 主光升级 `SHADOW_PARALLEL_4_SPLITS`（`115m` 跟随 / `320m` 全景 / `48m` 室内）、`shadow_opacity=0.62`、暖补光 `0.38` + 主角局部暖补光；双保险防遮挡：**Reverse-Z 深度失败主角 X 光轮廓剪影 Shader**（`min_occlude_depth_m=0.65`，日光广场零泛白）+ **射线遮挡高层平滑半透 (`transparency=0.62`)**。 | 背墙/酒馆遮挡下 `occlusion_silhouette_active=true`, `faded_occluder_count=1`（`MorningwindTavernInn`），`sunny_open_plaza_no_false_occlusion=true`；底街拱廊畅通且阴影明晰柔和。 |
| **3. 商店/武器/道具/旅馆等完整系统** | 在 `game_state.gd` 增量建立金币（`320G` 起步）、8 套装备 `WEAPON_ARMOR_CATALOG`、6 种道具、4 项炼金配方、4 项公会赏金委托与宝箱状态，新建羊皮纸交互系统 [town_shop_ui.gd](file:///C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/godot_project/scripts/voxel_r11/town_shop_ui.gd)（含右上金币状态条、`[B]` 行囊/装备窗口、楼层指示胶囊）。 | 武器铺实购并穿戴风钢骑士剑+守夜人皮甲：艾伦 **`ATK 38->50`、`DEF 14->24`、`HP +30`**；道具坊购草药 `x2` 并在 2F 炼金合成晨风圣露（`total_syntheses=1`）；酒馆 `30G` 投宿全队 3 人 **100% 回满 HP/MP**；公会交单 3 项赏金实领 `450G`；`8` 室外 + `6` 室内宝箱可开启、`[B]` 行囊使用道具正常。 |
| **4. 室内按功能分层 + 逐层切片 + 彻底消绿边** | 按武器铺(2F)/道具炼金坊(2F)/酒馆旅馆(3F)/公会总部(2F)/大圣堂(3F)/官邸钟楼(3F) 重新构筑；按 `floor_layers` 自动隐藏头顶上层并更新 `[ B1 / 1F / 2F / 3F ]` 楼层胶囊；取消一切亮绿草坪围边，改用柔和暖灰景深 `#CFC8BC` + 胡桃木/青灰石剖面边。 | `6/6` 座室内全楼层 `upper_hidden_ok=true`, `pill_ok=true`, `cutaway_walls_qe_adapted=true`；**`max_edge_black_ratio=0.0`**、**`max_edge_neon_green_ratio=0.0172 (< 0.02)`**（`int_14_clocktower_gears_2f.png = 0.0`）；`min_fps >= 159.3`、Draw Calls `119..138`；出屋误差 `0.145..0.28m`。 |
| **5. 主城以外四向方形扩展 + 小地图** | 取消环形湖，建设 `X, Z in [-128, +128]` 规整方形五大区域：东阶梯麦田农庄(`0->+5m`)、西古林瀑布遗迹(`0->+6m`)、南商道驼队与正南石砌海港木码头、北高地牧场(`+11.5m` 哨所瞭望台)；重绘 `town_minimap_overlay.gd` 方形分层版图。 | 四区 `all_on_floor=true` 全部实走到达并截图；室外 2.5s 奔跑实测平均 **`141.2 FPS` / 最低 `91.4 FPS`**（`>=60`）、**Draw Calls `184`**（`<350`）、`hitches=[]`。 |

---

## 2. 六座功能化逐层切片室内实测明细

| 建筑 ID | 名称 | 层级与亮点功能 | 最低 / 平均 FPS | Draw Calls | 出屋误差 |
|---|---|---|---|---|---|
| `weapon_smith_shop` | 武器锻造铺 | `1F` 炽火锻造铺 (`weapon_shop`) + `2F` 骑士甲胄阁 & 宝箱 | `159.3 / 283.5` | `120` | `0.24m` |
| `item_alchemy_shop` | 道具炼金坊 | `1F` 药剂补给铺 (`item_shop`) + `2F` 4 转子星象炼金阵 (`alchemy_synth`) & 宝箱 | `177.1 / 286.3` | `128` | `0.23m` |
| `tavern_inn` | 晨风酒馆与旅馆 | `B1 (-3.2m)` 酒窖宝箱 + `1F` 吧台投宿(`30G`)与餐椅 + `2F` 3 间客房 | `183.0 / 269.4` | `129` | `0.145m` |
| `adventurer_guild_hq` | 冒险者公会总部 | `1F` 委托公告板 (`guild_bounties`) + `2F` 五层立体防务沙盘 & 宝箱 | `183.1 / 279.1` | `119` | `0.28m` |
| `grand_cathedral` | 晨风大圣堂 | `B1 (-3.2m)` 圣墓拉杆机关升栅解锁宝箱 + `1F` 祈福 (`cathedral_blessing`) + `2F` 管风琴 | `182.3 / 272.8` | `137` | `0.20m` |
| `manor_clocktower` | 城主官邸与钟楼 | `1F` 政厅 + `2F` 书房 4 齿轮与 `2x` 变速拉杆 + `3F (+7.2m)` 鸣钟宝箱与 3 层电梯 | `165.4 / 277.9` | `138` | `0.175m` |

---

## 3. 人群、剧情零回归与键位指南
- **活体 NPC 与气泡**：户外 `30` 名（`26` 名 1s 实走巡逻，覆全 6 款 `npc_*_vox` 模型，悬空 `0`）；室内 `12` 名（`12/12` 贴地且 `[F]` 对话正常）；`placeholder_hits_count=0`、`bubble_oob_count=0`、`bubble_overlap_count=0`。
- **序章零回归与 `[F9]`**：`P0_S01`（莫里斯 `+10m` 广场 `1.448m` 退步、米娅面包铺 `1.472m` 第一优先级不抢门 + `cg_p0_01_mia_charm`）、`P0_S02`（北门巴隆/莉娜）无回归；`[F9]` 灰雪风停使全城 `6` 风车 + `3` 水车转速清零 `0.0 deg/s` 且跨室内保持。
- **操作键位**：`WASD` 移动、`Shift` 奔跑、`[Q]/[E]` 45° 平滑转向（锁定 `-38.0°` 俯角）、`[R]/[C]` 复位、`滚轮` 缩放、`Space` 跳跃/空中风铃滑翔、`[F]`（`Enter`）交谈/商店/乘升降梯/开宝箱/拉机关/坐椅/进出门、`[B]` 行囊与装备、`[V]` `285m` 全景、`[Tab]` 方形小地图、`[F9]` 灰雪停风。

---

## 4. 主控台最终复检结果（均退出码 `0`）
- `启动序章游戏.bat --check` & `启动体素版验证.bat --check`：`PASS`（指向 `res://scenes/voxel_r11/morningwind_plaza_voxel.tscn`）
- `python tools/dialogue/lint_dialogue.py`：`PASS`（`blocking_errors=0`，56 场景 / 1674 节点 / 1327 行）
- `python tools/verify_prologue_glyphs.py`：`PASS`（`missing_glyphs=0`，`1171/1171`）
- `python tools/voxel_r11/audit_voxel_assets.py --skip-render`：`checked=86, all_passed=True`
- Round 18 全 `11` 份脚本/工具/场景文件（`1017` 个独立汉字）对 `LXGWWenKaiGB-Regular.ttf` 与 `LXGWWenKaiGB-Medium.ttf` 扫描：`MISSING_COUNT=0`
- 残留进程检查：`GODOT_PROCS=0`、`BLENDER_PROCS=0`
