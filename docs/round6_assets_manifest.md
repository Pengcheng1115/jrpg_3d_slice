# 晨风镇物语（Windbell Hamlet）Round 6 资产与授权总清单

- 生成时间（UTC）：`2026-11-19T06:43:09Z`
- 合并来源：`docs/round6_audio_manifest_part.json`、`docs/round6_anim_manifest_part.json` 与 Round 6 着色器/集成脚本实体校验
- 合规状态：所有第三方音频与骨骼动作源均为可商用开源授权（CC0-1.0 / CC-BY-3.0 / CC-BY-4.0），CC-BY 署名已在实机 `[M]` 音频弹窗与本清单完整列出。

## 1. 音频资产总览（7 主 BGM + 7 备用 BGM + 5 环境音 + 36 音效）

- 主 BGM：7 首（循环 5 首 / 单次 2 首），最大循环首尾跳变 `0.0`
- 备用 BGM 候选库：7 首（已保留完整来源与本地路径供人工随时替换）
- 环境底噪循环：5 轨
- 音效库：36 枚（保留 Round 5 6 枚 + Round 6 新增 30 枚）

### 1.1 主 BGM（7 首）

| Key | 定位 | 曲名 / 作者 | 授权 | 时长 (s) | 循环 | 来源链接 | SHA-256 |
| --- | --- | --- | --- | ---: | :---: | --- | --- |
| `title` | 标题界面背景音乐（宏阔温暖的晨风序曲） | A Tale of Wind (RPG Orchestral Essentials) / Jonathan Shaw (InspectorJ) | `CC-BY-3.0` | 106.21 | Yes | https://opengameart.org/content/a-tale-of-wind-and-water-rpg-orchestral-essentials-peace-music | `94c571456009...` |
| `town` | 晨风镇探索背景音乐（轻快温暖的竖琴与木笛小镇旋律） | Town Theme RPG / cynicmusic (pixelsphere.org) | `CC0-1.0` | 76.02 | Yes | https://opengameart.org/content/town-theme-rpg | `56af807bcbc7...` |
| `field` | 镇外草原/原野探索背景音乐（清澈灵动的管弦原野主题） | Woodland Fantasy / Matthew Pablo | `CC-BY-3.0` | 60.49 | Yes | https://opengameart.org/content/woodland-fantasy | `3bd70595ac85...` |
| `battle_normal` | 普通战斗背景音乐（紧张明快、富有节奏感的草原遭遇战管弦乐） | A Fight in the Fields (RPG Orchestral Essentials) / Jonathan Shaw (InspectorJ) | `CC-BY-3.0` | 103.24 | Yes | https://opengameart.org/content/a-fight-in-the-fields-rpg-orchestral-essentials-combat-music | `bf6f9a9123ce...` |
| `battle_boss` | 首领战背景音乐（史诗铜管与重鼓冲击的交响 Boss 战） | Colossal Boss Battle Theme (Blackmoor Colossus) / Matthew Pablo | `CC-BY-3.0` | 105.51 | Yes | https://opengameart.org/content/colossal-boss-battle-theme | `1fc569d6e25a...` |
| `victory` | 战斗胜利凯旋号角（短促欢快、不循环） | Lively Meadow (Victory Fanfare) / Matthew Pablo | `CC-BY-3.0` | 7.11 | No | https://opengameart.org/content/lively-meadow-victory-fanfare-and-song | `4fe24d8790cd...` |
| `game_over` | 战败/全灭退场主题（短促抒情、不循环） | Game Over Theme (No Hope) / Cleyton Kauffman | `CC0-1.0` | 12.90 | No | https://opengameart.org/content/game-over-theme | `acf5ac7f7754...` |

### 1.2 备用 BGM 候选库（7 首，未删除供手动切换评估）

| 备用 Key | 对应主槽位 | 曲名 / 作者 | 授权 | 时长 (s) | 来源链接 | 本地路径 |
| --- | --- | --- | --- | ---: | --- | --- |
| `title_backup` | `title` | The Field Of Dreams / pauliuw | `CC0-1.0` | 84.64 | https://opengameart.org/content/the-field-of-dreams | `C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/tools/audio_round6/raw_downloads/bgm/the_field_of_dreams/the_field_of_dreams.mp3` |
| `town_backup` | `town` | Market on the Sea (RPG Orchestral Essentials) / Jonathan Shaw (InspectorJ) | `CC-BY-3.0` | 146.16 | https://opengameart.org/content/market-on-the-sea-rpg-orchestral-essentials-village-music | `C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/tools/audio_round6/raw_downloads/bgm/market_on_the_sea/market_on_the_sea_mp3_extracted/Market on the Sea - MP3.mp3` |
| `field_backup` | `field` | Path to Lake Land / Alexandr Zhelanov | `CC-BY-3.0` | 254.77 | https://opengameart.org/content/path-to-lake-land | `C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/tools/audio_round6/raw_downloads/bgm/path_to_lake_land/Path to Lake Land.ogg` |
| `battle_normal_backup` | `battle_normal` | Battle Theme A / cynicmusic | `CC0-1.0` | 95.85 | https://opengameart.org/content/battle-theme-a | `C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/tools/audio_round6/raw_downloads/bgm/battle_theme_a/battleThemeA.mp3` |
| `battle_boss_backup` | `battle_boss` | Epic Boss Battle [Seamlessly Looping] / Juhani Junkala (SubspaceAudio) | `CC0-1.0` | 123.43 | https://opengameart.org/content/boss-battle-music | `C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/tools/audio_round6/raw_downloads/bgm/epic_boss_junkala/Juhani Junkala - Epic Boss Battle [Seamlessly Looping].wav` |
| `victory_backup` | `victory` | Victory Fanfare Short / cynicmusic | `CC0-1.0` | 11.84 | https://opengameart.org/content/victory-fanfare-short | `C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/tools/audio_round6/raw_downloads/bgm/victory_fanfare_short/Heavy_ConceptB.wav` |
| `game_over_backup` | `game_over` | The Fallen (RPG Orchestral Essentials) / Jonathan Shaw (InspectorJ) | `CC-BY-3.0` | 77.14 | https://opengameart.org/content/the-fallen-rpg-orchestral-essentials-defeated-music | `C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/tools/audio_round6/raw_downloads/bgm/the_fallen/The Fallen MP3_0_extracted/The Fallen MP3.mp3` |

### 1.3 环境音循环（5 轨）

| Key | 场景用途 | 作品 / 作者 | 授权 | 时长 (s) | 来源链接 | SHA-256 |
| --- | --- | --- | --- | ---: | --- | --- |
| `fountain_water` | 喷泉与铁匠铺水槽 3D 空间水流循环音 | Water Loop 02 (100 CC0 SFX #2) / rubberduck | `CC0-1.0` | 13.96 | https://opengameart.org/content/100-cc0-sfx-2 | `4bdb1a1f6f2f...` |
| `town_birds` | 晨风镇白天鸟鸣环境循环音 | Ambient Bird Sounds / isaiah658 | `CC0-1.0` | 21.96 | https://opengameart.org/content/ambient-bird-sounds | `234d48677b82...` |
| `town_wind` | 晨风镇轻柔微风与风车环境循环音 | Wind 1 (PureData Wind Loop) / Luke.RUSTLTD | `CC0-1.0` | 18.03 | https://opengameart.org/content/wind1 | `504d7d88329f...` |
| `field_wind` | 草原战场开阔山风环境循环音 | Park Ambiences - Wind / Thimras | `CC0-1.0` | 19.99 | https://opengameart.org/content/park-ambiences | `87ee771a1f01...` |
| `field_grass` | 草原风吹草叶沙沙环境循环音 | Moving Leaves Stereo (Random Sounds Samples) / HaelDB | `CC0-1.0` | 11.99 | https://opengameart.org/content/random-sounds-samples | `2a03832d7d56...` |

### 1.4 战斗与界面音效库（36 枚）

| Key | 用途 | 作者 / 素材包 | 授权 | 时长 (s) | 来源链接 |
| --- | --- | --- | --- | ---: | --- |
| `cursor_move` | 光标切换 | Kenney (www.kenney.nl) (Kenney Interface Sounds) | `CC0-1.0` | 0.040 | https://kenney.nl/assets/interface-sounds |
| `confirm` | 确认点击 | Kenney (www.kenney.nl) (Kenney Interface Sounds) | `CC0-1.0` | 0.290 | https://kenney.nl/assets/interface-sounds |
| `cancel` | 取消返回 | Kenney (www.kenney.nl) (Kenney Interface Sounds) | `CC0-1.0` | 0.094 | https://kenney.nl/assets/interface-sounds |
| `invalid` | 禁用提示 | Kenney (www.kenney.nl) (Kenney Interface Sounds) | `CC0-1.0` | 0.192 | https://kenney.nl/assets/interface-sounds |
| `skill_scroll` | 技能卷轴展开 | Kenney (www.kenney.nl) (Kenney Interface Sounds) | `CC0-1.0` | 0.314 | https://kenney.nl/assets/interface-sounds |
| `limit_burst` | 极限技爆发 | rubberduck (OpenGameArt) (80 CC0 RPG SFX) | `CC0-1.0` | 0.633 | https://opengameart.org/content/80-cc0-rpg-sfx |
| `menu_open` | 打开子菜单/手账 | Kenney (Kenney RPG Audio) | `CC0-1.0` | 0.151 | https://kenney.nl/assets/rpg-audio |
| `battle_transition` | 入战漩涡转场音效 | rubberduck (80 CC0 RPG SFX) | `CC0-1.0` | 0.546 | https://opengameart.org/content/80-cc0-rpg-sfx |
| `turn_ready` | 我方回合就绪提示音 | Kenney (Kenney Interface Sounds) | `CC0-1.0` | 0.276 | https://kenney.nl/assets/interface-sounds |
| `swing_sword_1` | 剑挥舞斩击 1 | artisticdude (RPG Sound Pack) | `CC0-1.0` | 0.129 | https://opengameart.org/content/rpg-sound-pack |
| `swing_sword_2` | 剑挥舞斩击 2 | artisticdude (RPG Sound Pack) | `CC0-1.0` | 0.091 | https://opengameart.org/content/rpg-sound-pack |
| `swing_heavy` | 重斧蓄力挥砍 | artisticdude (RPG Sound Pack) | `CC0-1.0` | 0.105 | https://opengameart.org/content/rpg-sound-pack |
| `swing_staff` | 法杖轻盈挥舞 | rubberduck (100 CC0 SFX #2) | `CC0-1.0` | 0.282 | https://opengameart.org/content/100-cc0-sfx-2 |
| `hit_slash` | 利刃斩击命中 | rubberduck (80 CC0 RPG SFX) | `CC0-1.0` | 0.291 | https://opengameart.org/content/80-cc0-rpg-sfx |
| `hit_heavy` | 重武器强力打击命中 | Kenney (Kenney Impact Sounds) | `CC0-1.0` | 0.458 | https://kenney.nl/assets/impact-sounds |
| `hit_enemy` | 普通受击命中 | Kenney (Kenney Impact Sounds) | `CC0-1.0` | 0.402 | https://kenney.nl/assets/impact-sounds |
| `hit_crit` | 暴击清脆重响 | rubberduck (80 CC0 RPG SFX) | `CC0-1.0` | 0.564 | https://opengameart.org/content/80-cc0-rpg-sfx |
| `miss_whoosh` | 闪避/挥空呼啸 | Kenney (Kenney RPG Audio) | `CC0-1.0` | 0.661 | https://kenney.nl/assets/rpg-audio |
| `defend_guard` | 举盾防御姿态 | artisticdude (RPG Sound Pack) | `CC0-1.0` | 0.359 | https://opengameart.org/content/rpg-sound-pack |
| `block_clink` | 盾牌格挡铿锵 | rubberduck (80 CC0 RPG SFX) | `CC0-1.0` | 0.426 | https://opengameart.org/content/80-cc0-rpg-sfx |
| `item_use` | 使用草药/以太药水 | artisticdude (RPG Sound Pack) | `CC0-1.0` | 0.348 | https://opengameart.org/content/rpg-sound-pack |
| `monster_slime_atk` | 史莱姆弹跳攻击 | rubberduck (80 CC0 RPG SFX) | `CC0-1.0` | 0.672 | https://opengameart.org/content/80-cc0-rpg-sfx |
| `monster_die` | 魔物消散退场 | rubberduck (80 CC0 RPG SFX) | `CC0-1.0` | 1.060 | https://opengameart.org/content/80-cc0-rpg-sfx |
| `level_up` | 升级/强化提示短号 | Kenney (Kenney Music Jingles) | `CC0-1.0` | 1.387 | https://kenney.nl/assets/music-jingles |
| `cast_charge` | 魔法阵蓄力咏唱 | artisticdude (RPG Sound Pack) | `CC0-1.0` | 0.623 | https://opengameart.org/content/rpg-sound-pack |
| `magic_wind` | 风属性魔法烈风斩 | ViRiX (David McKee) (Magic SFX Sample) | `CC-BY-3.0` | 1.119 | https://opengameart.org/content/magic-sfx-sample |
| `magic_fire` | 火属性爆裂冲击 | ViRiX (David McKee) (Magic SFX Sample) | `CC-BY-3.0` | 2.200 | https://opengameart.org/content/magic-sfx-sample |
| `magic_ice` | 冰属性晶刺凝结迸裂 | ViRiX (David McKee) (Magic SFX Sample) | `CC-BY-3.0` | 1.537 | https://opengameart.org/content/magic-sfx-sample |
| `magic_lightning` | 雷属性天雷落击 | Jerimee (Thunder) | `CC-BY-3.0` | 2.600 | https://opengameart.org/content/thunder |
| `magic_light` | 光属性圣辉爆发 | Little Robot Sound Factory (www.littlerobotsoundfactory.com) (Fantasy Sound Effects Library) | `CC-BY-3.0` | 1.808 | https://opengameart.org/content/fantasy-sound-effects-library |
| `heal_chime` | 星辉愈疗回复铃音 | qubodup (Replenish Life Force Sound) | `CC-BY-3.0` | 1.159 | https://opengameart.org/content/replenish-life-force-sound |
| `footstep_stone_1` | 石板路脚步声 1 | Kenney (Kenney Impact Sounds) | `CC0-1.0` | 0.103 | https://kenney.nl/assets/impact-sounds |
| `footstep_stone_2` | 石板路脚步声 2 | Kenney (Kenney Impact Sounds) | `CC0-1.0` | 0.110 | https://kenney.nl/assets/impact-sounds |
| `footstep_wood` | 木桥/木平台脚步声 | Kenney (Kenney Impact Sounds) | `CC0-1.0` | 0.271 | https://kenney.nl/assets/impact-sounds |
| `door_open` | 建筑门廊/北门开启音效 | Kenney (Kenney RPG Audio) | `CC0-1.0` | 0.919 | https://kenney.nl/assets/rpg-audio |
| `dialogue_pop` | NPC 对话气泡弹出音 | Kenney (Kenney Interface Sounds) | `CC0-1.0` | 0.100 | https://kenney.nl/assets/interface-sounds |

## 2. 主角专属骨骼动作资产（9 动作合并导出库）

- 导出资产：`godot_project/assets/anims_round6/r6_hero_exclusive_anims.glb`（1117692 bytes，SHA-256 `6DF2C4C5BE6949AA53C74425259A5954187F4558BD46AE3C68A506849A768393`）
- 规格：60 fps，9 条动作，每条 30 轨（0 孤立轨），`LOOP_NONE (0)`
- 挂载方式：`MaterialStylizer.setup_character_animations(inst, true) -> AnimationLibrary 'r6', resolved via MaterialStylizer.resolve_anim_name(ap, '<hero>_<action>')`

### 2.1 CC0 原始动作库来源

| 来源库 ID | 名称 / 作者 | 授权 | 来源链接 |
| --- | --- | --- | --- |
| `quaternius_ual1` | Quaternius Universal Animation Library [Standard] / Quaternius | CC0 1.0 Universal | https://quaternius.itch.io/universal-animation-library |
| `kaykit_character_animations` | KayKit : Character Animations (1.1) / Kay Lousberg (www.kaylousberg.com) | Creative Commons Zero (CC0 1.0) | https://kaylousberg.itch.io/kaykit-character-animations |
| `kaykit_adventurers_knight` | KayKit : Adventurers Character Pack (1.0) / Kay Lousberg (www.kaylousberg.com) | Creative Commons Zero (CC0 1.0) | https://www.kaylousberg.com |

### 2.2 九大专属动作明细与实机接地核验

| 动作 Key | 主角 | 时长 (s) | 帧数 | 关键命中/峰值时间 (s) | 原始参考片段与改造说明 |
| --- | --- | ---: | ---: | --- | --- |
| `aren_attack` | `aren` | 1.083 | 66 | `[0.3, 0.567]` | quaternius_ual1::Sword_Attack (windup + diagonal slash 1); kaykit_character_animations::Melee_1H_Attack_Slice_Horizontal (footwork & torso base for horizontal reverse sweep 2); kaykit_adventurers_knight::Idle (start/recover blend) — Chained trimmed UAL1 Sword_Attack [0.14..0.54] diagonal slash with KayKit horizontal backhand sweep driven smoothly from low-left across center-front (-Y) to wide-right follow-through; zero UAL1 backward root drift. |
| `aren_skill` | `aren` | 1.350 | 82 | `[0.267, 0.533, 0.933]` | quaternius_ual1::Sword_Attack, Jump_Start, Jump_Land; kaykit_character_animations::Melee_1H_Attack_Slice_Horizontal, Melee_1H_Attack_Jump_Chop; kaykit_adventurers_knight::Idle — Gale Whirlwind + Aerial Leap Finisher (烈风斩): 720-degree incremental vertical spin (fr 9..40) with sword locked horizontally outward via _aim_handslot_sword, 0.428m aerial leap apex @ fr 48, crash-landed grounded gale cleave @ fr 56..57 (minZ=0.000m), and forward-cleared absorb landing. |
| `aren_victory` | `aren` | 1.483 | 90 | `['-']` | quaternius_ual1::Sword_Idle (base stance); kaykit_character_animations::Melee_1H_Attack_Slice_Horizontal (flourish arc); kaykit_adventurers_knight::Idle — Outward-up sword arc flourish (fr 0..18) drawing into proud forward right-chest upright-diagonal salute & breathing hold (fr 42..89) angled clear of chin and face. |
| `baron_attack` | `baron` | 1.150 | 70 | `[0.533]` | quaternius_ual1::Sword_Attack (windup footwork & torso twist); kaykit_character_animations::Melee_2H_Slam (Rig_Large heavy cleave inertia); kaykit_adventurers_knight::Idle — Heavy overhead battleaxe windup behind right shoulder -> diagonal forward-down cleave @ fr 32 with _aim_handslot_axe keeping the broad axe head vertical and well forward clear of legs/knees, followed by heavy rebound inertia. |
| `baron_skill` | `baron` | 1.350 | 82 | `[0.65]` | quaternius_ual1::Jump_Start, Jump_Land (leap & heavy ground slam); kaykit_character_animations::Melee_Block (Rig_Large shield bastion stance); kaykit_adventurers_knight::Idle — Iron Guard Quake (铁卫震击): aerial leap apex @ fr 26 (minZ=+0.553m), grounded earthquake axe slam @ fr 39 (minZ=0.000m), then immediate snap into upright forward-facing Baron_Round_Shield bastion guard (+boneZ solved forward via _aim_handslot_shield_face). |
| `baron_victory` | `baron` | 1.483 | 90 | `['-']` | kaykit_character_animations::Flexing (Rig_Large chest power base); quaternius_ual1::Idle_Loop (footing); kaykit_adventurers_knight::Idle — Squat gather -> double-pump wide V warcry raising broad battleaxe and red-white round shield outward-up clear of helmet with both weapon silhouettes oriented toward front/side cameras. |
| `lina_attack` | `lina` | 1.050 | 64 | `['-']` | quaternius_ual1::Spell_Simple_Enter, Spell_Simple_Shoot (X-mirrored to right staff hand); kaykit_character_animations::Ranged_Magic_Shoot (cast timing & poise); kaykit_adventurers_knight::Idle — Graceful mage spell cast (non-melee): high right-shoulder gather @ fr 16 -> forward center-aimed arcane bolt staff sweep @ fr 27 solving Lina_Staff crystal orb vector forward-up while flaring bottom shaft outward clear of hips/skirt. |
| `lina_skill` | `lina` | 1.383 | 84 | `['-']` | quaternius_ual1::Spell_Simple_Idle_Loop (channeling base); kaykit_character_animations::Ranged_Magic_Raise (skyward cast timing); kaykit_adventurers_knight::Idle — Starlight Heal (星辉愈疗): right staff raised high beside shoulder/crown with subtle skyward crystal sway & open-air shaft clearance while left hand rests in lower-chest blessing pose below chin, keeping Lina's eyes and face 100% unobstructed. |
| `lina_victory` | `lina` | 1.483 | 90 | `['-']` | quaternius_ual1::Interact (cheerful posture); kaykit_character_animations::Waving (X-mirrored cheerful left-hand wave); kaykit_adventurers_knight::Idle — Lighthearted hop (fr 0..18 via wide-right waypoint avoiding face/skirt cross) into upright right-side staff banner hold + cheerful double left-hand wave (fr 18..58) and steady cheering hold (fr 72..89). |

## 3. Round 6 原创着色器与核心脚本

| 文件路径 | 大小 (Bytes) | SHA-256 | 用途 |
| --- | ---: | --- | --- |
| `godot_project/shaders/battle_wind_transition.gdshader` | 6779 | `09E93B3B33A36878...` | Morningwind swirling turquoise-gold battle transition vortex shader |
| `godot_project/shaders/vfx_elemental.gdshader` | 5105 | `425BBD9719B62E16...` | Multi-mode 3D elemental VFX shader (0=wind, 1=fire, 2=ice, 3=lightning, 4=light) |
| `godot_project/shaders/vfx_magic_circle.gdshader` | 3251 | `9F11192A38471EF3...` | Procedural rotating concentric runes magic circle shader |
| `godot_project/shaders/vfx_slash_trail.gdshader` | 2010 | `CB55495A06261D84...` | Additive ribbon sword/axe slash arc trail shader |
| `godot_project/shaders/jrpg_toon.gdshader` | 5934 | `BA63EB8CFC3B2649...` | Stylized cel toon character/monster shader with hit-flash & golden dissolve |
| `godot_project/shaders/jrpg_outline.gdshader` | 3122 | `FFB629920A3CB69F...` | Inverted-hull ink outline shader synchronized with dissolve_amount |
| `godot_project/scripts/autoload/audio_manager.gd` | 36881 | `C2E55375282D164A...` | 4-bus AudioManager with dual-disc BGM crossfade, position memory, ambient bed & WAV recorder |
| `godot_project/scripts/ui/audio_settings_overlay.gd` | 15436 | `39EC59B5FB79F821...` | 4-bus mixer sliders, BGM audition panel & CC-BY/CC0 credits viewer |
| `godot_project/scripts/battle/battle_vfx_manager.gd` | 43487 | `E3B63F572433BCCB...` | 5-element 3D VFX, magic circles, slash trails, heal motes, hitstop & monster dissolve |
| `godot_project/scripts/battle/battle_camera_director.gd` | 11329 | `4E6CA27518E57185...` | Opening sweep, per-hero focus, 3-stage Limit Break choreography & non-drifting screen shake |
| `godot_project/scripts/battle/battle_controller.gd` | 154057 | `D1899EEA0E1E489D...` | Round 6 integrated 1.25x battle HUD, VFX, camera, hero animations, audio & victory ceremony |
| `godot_project/scripts/town/ff9_plaza_controller.gd` | 81412 | `80DFCAFE38591163...` | 1.25x town HUD, NPC proximity step-back >=1.2m, footsteps/door/dialogue audio & vortex trigger |
| `godot_project/scripts/qa/auto_demo_runner.gd` | 37114 | `3058964CB5E08A14...` | Round 6 benchmark (Town/Battle/VFX-Stress/1440p), 60s showcase & --capture-r6 suite |
