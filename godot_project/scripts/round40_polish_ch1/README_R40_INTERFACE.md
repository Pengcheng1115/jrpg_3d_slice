# Round 40 Interface Contract (`round40_polish_ch1`)

> **ZERO REGRESSION LAW**: Never edit ANY existing file under `round39_*`, `round38_*`, `round37_*`, `round36_*`, `round35_*`, `round34_*`, `round33_*`, `round32_*`, `round31_*`, `round30_*`, `round26_*`, or `round25_*`. All Round 40 files live strictly under:
> - `godot_project/scripts/round40_polish_ch1/`
> - `godot_project/assets/round40_polish_ch1/`
> - `godot_project/data/round40/`
> - `godot_project/scenes/round40_polish_ch1/`
> - `tools/round40/`
> - `deliverables/round40/`
>
> **LOCKED DIALOGUE LAW**: Morris (`[1,0,2,1]`) and Mia (`[1,0,2,3]`) original 8 Chinese lines MUST stay byte-for-byte intact.
> **ZERO Z-FIGHTING & ZERO MISSING GLYPH LAW**: All adjacent slabs/walls keep >= 0.025m gap or >= 0.02m height offset; all Chinese strings use standard Simplified Chinese present in `LXGWWenKaiGB-Medium.ttf`.
> **BRIGHT SUNLIT B+ UI LAW**: Preserve the user-approved bright Mediterranean sunlit glass & warm gold palette (NEVER switch back to dark theme), while eliminating all tiny (`< 14px`) text and elevating visual craft.

---

## 1. User Feedback Fixes + Chapter 1 Content Expansion Scope

1. **Fix #1 — NPC & Party Proportion Unification**:
   - All 13 NPC sprite keys (`morris`, `mia`, `hawk`, `marta`, `owen`, `clara`, `guard_rain`, `harold`, `bard`, `merchant`, `patron_a`, `patron_b`, `villager_f`) upgraded to `128x128` cells (Mip-0 locked, `want_mipmaps = false`) with ~4.0-4.3 head-body JRPG proportions matching R38 heroes (`aren=1.70m`, `baron=1.82m`, `lina=1.60m`, `mia=1.56m`). `mia` NPC reuses R38 `128x128` `mia_sheet.png` (8x4) directly!
   - All spawned NPCs use `R39BattleSpriteActor` + `r39_hd2d_sprite.gdshader` (cylindrical normal relief, 2.5D micro-thickness backing, near-range tilt attenuation, ground-normal contact shadow) with exact measured opaque-span `world_pixel_size_m = target_h / px_h`.
   - Target NPC heights (`R40_NPC_TARGET_HEIGHTS_M`):
     - `hawk: 1.80`, `guard_rain: 1.74`, `patron_b: 1.73`, `merchant: 1.70`, `owen: 1.69`, `morris: 1.68`, `bard: 1.68`, `harold: 1.67`, `patron_a: 1.66`, `marta: 1.62`, `clara: 1.60`, `villager_f: 1.58`, `mia: 1.56`.
2. **Fix #2 — Root-Cause Fix for NPC Dialogue Lag & Repeated-Click Bug**:
   - Single-source-of-truth dialogue input: `R40UIHud._unhandled_input` NEVER calls `advance_resident_dialogue()` or `hide_dialogue()` while `interaction_mgr._seq_active == true`; instead it delegates strictly to `interaction_mgr.request_advance_from_input("key")` (or `close_active_ui()` on Esc).
   - Both `R40InteractionManager` and `R40UIHud` use `physical_keycode if physical_keycode != KEY_NONE else keycode` (100% immune to Chinese IME `keycode == 0`).
   - Full-box click advancement (portrait, nameplate, text card, hint pill) + `80ms` anti-bounce guard -> deterministic 1 press/click = 1 line.
   - Zero per-line `StyleBoxFlat` allocations in `R40UIHud.show_dialogue()` (pre-cached StyleBoxes + cached portrait textures + single clean layout pass).
3. **Fix #3 — Larger Shop/Menu Item Info & Elevated UI Craft**:
   - Shop & Services UI (`R40TownServicesUI`):
     - Item name `19px` bold, Price `20px` gold tabular, Description `15px` (`line_spacing = 5`), Stat comparison `15px` with color-coded stat chips + `[需 Lv.N]` pill, Source `13.5px` subtle pill/caption, Buttons `14.5-15px` (`min_h = 38px`) arranged in a clean horizontal bottom-right action row (NO 3-tall cramped blue stack), Icon `60x60` vertically centered (`SIZE_SHRINK_CENTER`) inside a square rarity-bordered frame (NO tall stretched white box), Left `4px` rarity accent strip on every card.
   - Growth Menu (`R40GrowthMenuUI`):
     - Upgrades item cards, quest cards, and applies minimum readable font floor (`>= 14px` metadata, `>= 15px` descriptions, `>= 19px` titles) across all tabs, displays Wind-Seal Awakening Stage 1 badge, and integrates Waystone Fast-Travel (`fast_travel_requested(spot_id: String)`).
   - Dialogue Box (`R40UIHud`):
     - `24px` crisp body text, `22px` gold-trimmed nameplate, `15px` `[点击 / E / 空格] 继续` pill + `[Esc] 关闭` badge.
4. **Fix #4 — Xenoblade-Style Out-of-Combat Auto-Recovery**:
   - Leaving combat (Victory, Escape, Leash Disengage, or Defeat) revives any downed hero (`hp <= 0`) to `35% max_hp` immediately, and `R40RPGState.step_out_of_combat_recovery(dt, in_combat)` smoothly regenerates ALL 4 heroes (active + reserve) at `24% max_hp / sec` back to `100% max_hp` (full heal in ~4.2s) after `0.5s` delay.
   - `R40UIHud.update_out_of_combat_regen_hud(regen_snap)` renders an emerald pulsing `"脱战回复中"` badge & smooth bar shimmer while recovering.
5. **Chapter 1 Playable Content Progression (`第一章：断路之税与古磨坊异动`)**:
   - **East Royal Trade Road (`x = +92..+242`)**: populated with 5 patrolling enemies (new `mon_road_bandit` Lv.7-9 + Elite `mon_road_bandit_boss` Lv.11 赤铁劫道队长·格雷), 4 new chests (`r40_east_chest_01..04`), East Campfire (`r40_east_campfire`), and East Trade Waystone (`waystone_east_gate`).
   - **West Emerald Forest Avenue (`x = -92..-242`) + Seamless New Dungeon Clearing「D1 西境古磨坊风脉遗迹」(`x = -242..-336`)**: ancient stone-and-timber Old Windmill with rotating sails, glowing cyan wind-vein conduits, Federation illegal siphon pipes, inspectable `Orph-...` Five-Pipe Organ Stone Relief (`r40_orph_organ_relief`), 5 enemies (new `mon_moss_stalker` Lv.8-10 + Chapter 1 Boss `mon_siphon_golem` Lv.12 失控汲风魔像·零号试作), 4 new chests (`r40_west_chest_01..04`), West Campfire (`r40_west_campfire`), West Old Mill Waystone (`waystone_west_mill`), and 6 new gather nodes (`44 -> 50` total).
   - **Chapter 1 Story Chain & Wind-Seal Awakening**: 4 chained Chapter 1 Main Quests + 3 Chapter 1 Side Quests (`11 -> 18` total persistent quests); defeating `mon_siphon_golem` awakens **「源初风印 · 一阶：听风之纹」** (+8% Crit, +6 AGI permanently for Aren + unlocks Art `art_aren_gale_flash`「朔风一闪」).

---

## 2. Worker Ownership & Exact Cross-Module APIs

### Worker 1: `r40-npc-dialogue`
- `tools/round40/build_r40_npc_sheets.py`
  - Outputs: `godot_project/assets/round40_polish_ch1/sprites/chars/<key>_sheet.png` for all 13 keys (`morris`, `mia`, `hawk`, `marta`, `owen`, `clara`, `guard_rain`, `harold`, `bard`, `merchant`, `patron_a`, `patron_b`, `villager_f`), `128x128` cells, RGBA8 binary alpha, warm sel-out outline, 0 mipmaps, plus `deliverables/round40/r40_npc_sheets_manifest.json`.
  - Automatically ingests `deliverables/round40/gen_raw/npc_<key>_master.{png,jpg,jpeg,webp}` if present (5 poses on `#FF00FF` magenta background, exact R38 extraction logic); for `mia`, copies/normalizes `godot_project/assets/round38_heroes/sprites/chars/mia_sheet.png`; for remaining NPCs, anatomically re-proportions to `128x128` ~4.0-4.2 head-body ratio matching R38 heroes.
- `godot_project/scripts/round40_polish_ch1/r40_materials.gd` (`class_name R40Materials extends R39Materials`)
  - Overrides `get_char_sheet_texture(char_key: String) -> Texture2D`: checks `res://assets/round40_polish_ch1/sprites/chars/<k>_sheet.png` (for NPCs) and `res://assets/round40_polish_ch1/sprites/monsters/<k>_sheet.png` (for Ch1 monsters), strictly `clear_mipmaps()`.
- `godot_project/scripts/round40_polish_ch1/r40_interaction_manager.gd` (`class_name R40InteractionManager extends R26InteractionManager`)
  - `const R40_NPC_TARGET_HEIGHTS_M: Dictionary`
  - Overrides `_spawn_all_npcs(specs: Array[Dictionary])` using `R39BattleSpriteActor` + `r39_hd2d_sprite.gdshader` + exact opaque-span `world_pixel_size_m` calibration.
  - `func is_sequence_active() -> bool`
  - `func request_advance_from_input(source: String = "key") -> bool` (80ms anti-bounce guard + `Engine.get_process_frames() != _seq_opened_frame`; returns true if advanced/closed)
  - `func get_npc_proportion_diagnostics() -> Dictionary`
  - `func get_dialogue_diagnostics() -> Dictionary`

### Worker 2: `r40-ui-redesign`
- `godot_project/scripts/round40_polish_ch1/r40_town_services_ui.gd` (`class_name R40TownServicesUI extends R39TownServicesUI`)
  - Redesigned shop/bakery/harbor/caravan/south_bay/sell/alchemy/forge/guild/inn/cathedral panels with `>= 15px` descriptions, `19px` titles, `20px` gold prices, `60x60` centered square rarity icons, `4px` rarity left stripe, color-coded stat delta chips, clean horizontal action row, `physical_keycode` Esc handling.
  - `func get_r40_typography_diagnostics() -> Dictionary`
- `godot_project/scripts/round40_polish_ch1/r40_growth_menu_ui.gd` (`class_name R40GrowthMenuUI extends R39GrowthMenuUI`)
  - Signal: `signal fast_travel_requested(waystone_id: String)`
  - Elevated typography (`>= 14px` floor, `15px` descriptions, `19px` item titles) across all tabs, Wind-Seal Stage 1 awakening badge in Overview/Skills, Waystone Fast-Travel strip in Party/Save & Quests tabs.
  - `func get_r40_growth_typography_diagnostics() -> Dictionary`
- `godot_project/scripts/round40_polish_ch1/r40_ui_hud.gd` (`class_name R40UIHud extends R39UIHud`)
  - Signal: `signal fast_travel_menu_requested`
  - Single-handler zero-alloc dialogue box (`24px` body, `22px` nameplate, full-box click catcher, `physical_keycode` delegation to `interaction_mgr.request_advance_from_input`).
  - `func update_out_of_combat_regen_hud(regen_snap: Dictionary) -> void`
  - `func show_wind_seal_awakening_banner(title_zh: String, subtitle_zh: String) -> void`
  - `func get_r40_dialogue_ui_diagnostics() -> Dictionary`
  - Extends West minimap domain (`x in [-345, -96]`) & zone banners for `D1 西境古磨坊风脉遗迹` (`x <= -242`).

### Worker 3: `r40-combat-rpg-ch1`
- `tools/round40/build_r40_rpg_database.py` -> `godot_project/data/round40/r40_rpg_database.json`
  - 67+ items, 73+ equips, 22+ gems, 20 recipes, 44/44 chest_rewards, 18 quests (5 Main + 13 Side), 15 monster defs (adding `mon_road_bandit`, `mon_road_bandit_boss`, `mon_moss_stalker`, `mon_siphon_golem`), Aren Art `art_aren_gale_flash`, `out_of_combat_regen` config, `waystones` table (7 regional hubs).
- `godot_project/scripts/round40_polish_ch1/r40_rpg_state.gd` (`class_name R40RPGState extends R39RPGState`)
  - Signals: `signal wind_seal_awakened(stage: int, info: Dictionary)`, `signal party_auto_recovered(info: Dictionary)`
  - `const R40_DB_PATH: String = "res://data/round40/r40_rpg_database.json"`, `const R40_SAVE_VERSION: int = 3`
  - `func step_out_of_combat_recovery(dt: float, in_combat: bool) -> Dictionary`
  - `func is_party_full_hp() -> bool`
  - `func unlock_wind_seal_stage(stage: int) -> Dictionary`
  - `func get_wind_seal_stage() -> int`
  - `func get_waystones() -> Array[Dictionary]`
  - `func discover_waystone(wid: String) -> bool`
  - `func get_r40_state_diagnostics() -> Dictionary`
- `godot_project/scripts/round40_polish_ch1/r40_combat_engine.gd` (`class_name R40CombatEngine extends R38CombatEngine`)
  - Supports `mon_road_bandit`, `mon_road_bandit_boss`, `mon_moss_stalker`, `mon_siphon_golem` (heights, weaknesses, `defeated_species` in victory result).
  - Guarantees downed allies revive to `>= 35% max_hp` on ALL combat exits (victory / escape / leash / defeat) and triggers immediate out-of-combat auto-recovery readiness.
  - `func get_r40_combat_diagnostics() -> Dictionary`

### Worker 4: `r40-ch1-world-monsters`
- `tools/round40/build_r40_ch1_monsters.py` -> `godot_project/assets/round40_polish_ch1/sprites/monsters/{mon_road_bandit,mon_moss_stalker,mon_siphon_golem}_sheet.png` (`768x384`, 8x4 x `96x96`, 0 mipmaps; auto-ingests Flow masters from `deliverables/round40/gen_raw/mon_*_master.*`).
- `godot_project/scripts/round40_polish_ch1/r40_ch1_world_builder.gd` (`class_name R40Ch1WorldBuilder extends Node3D`)
  - `func setup(root: Node3D, mats: R34Materials, contract: Dictionary) -> void`
  - `func build_all() -> void`
  - `func step_animations(dt: float, elapsed: float = 0.0) -> void`
  - `func update_distance_culling(player_pos: Vector3) -> void`
  - `func sample_ground_y(x: float, z: float) -> float` (returns `NAN` outside `x in [-340, -241.5]` or `|z| > 48`)
  - `func get_chests() -> Array[Dictionary]` (8 new chests: `r40_east_chest_01..04`, `r40_west_chest_01..04`)
  - `func get_interact_anchors() -> Array[Dictionary]` (`r40_orph_organ_relief`, `r40_east_campfire`, `r40_west_campfire`, `waystone_east_gate`, `waystone_west_mill`)
  - `func get_extra_gather_specs() -> Array[Dictionary]` (6 new gather nodes on East Road & West Old Windmill Clearing)
  - `func get_all_lights() -> Array[OmniLight3D]`
  - `func get_audit_items() -> Array[Dictionary]`
  - `func get_ch1_world_stats() -> Dictionary`
- `godot_project/scripts/round40_polish_ch1/r40_monster_manager.gd` (`class_name R40MonsterManager extends R38MonsterManager`)
  - `func set_ch1_world_builder(builder: Node) -> void`
  - Spawns 10 Chapter 1 monsters across East Royal Trade Road (`x = +118..+224`) and West Forest / Old Windmill Clearing (`x = -120..-316`), including Lv.11 Elite `mon_road_bandit_boss` and Lv.12 Boss `mon_siphon_golem`.
- `godot_project/scripts/round40_polish_ch1/r40_player_controller.gd` (`class_name R40PlayerController extends R39PlayerController`)
  - Expands `_world_min_x = -342.0` for seamless entry into West Old Windmill Clearing.
- `godot_project/scripts/round40_polish_ch1/r40_lighting_rig.gd` (`class_name R40LightingRig extends R39LightingRig`)
  - Pushes West perimeter backdrop mountains/hills cleanly past `x < -385.0` so West Old Windmill Clearing (`x = -242..-336`) is 100% clear.

---

## 3. Scene Assembly & Verification (Coordinator Phase 2)
- `godot_project/scripts/round40_polish_ch1/r40_windbell_city_scene.gd` (`class_name R40WindbellCityScene extends R39WindbellCityScene`)
- `godot_project/scenes/round40_polish_ch1/r40_windbell_city.tscn`
- `godot_project/scripts/round40_polish_ch1/r40_headless_verify.gd`
- `tools/round40/run_r40_gate_and_boards.py`
- `启动第四十轮比例对话UI修复与第一章扩展.bat` (strictly ASCII + Windows CRLF)
