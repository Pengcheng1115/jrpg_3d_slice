# Round 35 Windbell Resonance Combat, Modular Growth, Rich Equipment/Items & Original UI Contract

> **Single Source of Truth** for all R35 Swarm workers (Phase 1: Core Systems + Baron/Elite Sprites + 2 Original UI Proposals; Phase 2: Approved UI Implementation + Full Scene Integration + 1080p GPU Hard Gates).
> **HARD RULE**: NEVER edit ANY R25–R34 file, launcher, `battle_controller.gd`, or legacy `game_state.gd` numbers!
> All R35 files live strictly under:
> - `godot_project/data/round35/`
> - `godot_project/assets/round35_xc_systems/`
> - `godot_project/scripts/round35_xc_systems/`
> - `godot_project/scenes/round35_xc_systems/`
> - `tools/round35/`
> - `deliverables/round35/`
> - Project root (Phase 1): `第三十五轮UI设计方案对比展板.png`

---

## 1. Playable 4-Hero Roster & North Outskirts Unique Elite Monster

- **4 Playable Heroes (Active 3-Member Squad + 1 Swappable Reserve, Leader Switchable in Field & Combat)**:
  1. `aren` — **艾伦** (`疾风剑士`, Role: `attacker`, Weapon: 长剑/双刃, Specialty: 侧/背击输出 + 破衡 `break`, Default Active Slot 0, Leader).
  2. `baron` — **巴隆** (`晨风铁卫`, Role: `defender`, Weapon: 重锤/大盾, Specialty: 嘲讽仇恨 + 减伤护盾 + 倾覆 `topple`, Default Active Slot 1). **NEW R35 Mip-0 Sprite**: `res://assets/round35_xc_systems/sprites/chars/baron_sheet.png`.
  3. `lina` — **莉娜** (`星辉白魔`, Role: `healer`, Weapon: 圣杖/魔导典, Specialty: 群体愈疗 + 驱散护盾 + 圣风共鸣, Default Active Slot 2).
  4. `mia` — **米娅** (`风铃游侠`, Role: `support`, Weapon: 短弓/风铃匕, Specialty: 团队增益 + 快捷干粮协同 + 暴风终结 `gale_shatter`, Default Reserve Slot 3, freely swappable).
- **Enemy Species (R34 9 Field Monsters + 1 New Unique Named Elite Monster)**:
  - `mon_slime` (草原绿芽史莱姆, Lv.2–3)
  - `mon_wolf` (晨风灰鬃野狼, Lv.4)
  - `mon_skeleton` (古遗迹哨兵骷髅, Lv.6)
  - `mon_ruin_knight` (**【冠名精英】古碑疾风骑士 · 阿尔瓦**, Lv.9, patrols Ancient Ruins North Ring `(0, 12.0, -264)`). **NEW R35 Mip-0 Sprite**: `res://assets/round35_xc_systems/sprites/chars/mon_ruin_knight_sheet.png`.
- **Sprite Technical Spec (STRICT)**:
  - `576x384` RGBA PNG (`4 rows x 6 cols`, `96x96` cells, Row 0 Front / Row 1 Back / Row 2 Right / Row 3 Left = exact horizontal mirror of Row 2).
  - Grounded at `y = 93`, zero semi-transparent pixels (`alpha` strictly `0` or `255`), warm sel-out borders (`min_luma >= 44.0` on outer 1px silhouette), visual head/body height matching `aren_sheet.png` / `lina_sheet.png` / `mia_sheet.png` (Baron slightly broader/taller armored silhouette ~+3px height, unmistakable heavy kite shield + flanged warhammer + steel-blue/amber surcoat + warm beard/jaw).
  - Visual QA Sheet: `deliverables/round35/qa/r35_baron_and_elite_sheet.png` (4x nearest-neighbor lineup alongside R34 Aren, R32 Lina, R32 Mia, R34 Skeleton for instant proportion & readability audit).

---

## 2. Database Schema (`godot_project/data/round35/r35_rpg_database.json`)

Top-level JSON keys (owned by `r35-sprites-data`, read by `R35RPGState` & `R35CombatEngine`):
- `schema_version`: `"r35_xc_systems_v1"`
- `level_cap`: `30`
- `xp_table`: `Array[int]` length 31 (`xp_table[L]` = EXP needed to go from level `L` to `L+1`, Lv.1->2 ~ `110`, smooth RPG curve verified by `check_r35_balance.py`)
- `combat_config`: `{ "def_k": 100.0, "variance": 0.08, "base_crit_mult": 1.60, "wind_cancel_window_sec": 0.40, "wind_cancel_dmg_mult": 1.35, "wind_cancel_concert_bonus": 14.0, "perfect_dodge_window_sec": 0.28, "perfect_dodge_slowmo_sec": 0.42, "perfect_dodge_concert_bonus": 30.0, "flank_dmg_mult": 1.25, "rear_dmg_mult": 1.35, "combo_stage_durations": { "break": 8.0, "topple": 5.5, "gale_shatter": 2.0 }, "leash_radius_m": 18.0, "respawn_sec": 45.0 }`
- `heroes`: `Dictionary[hero_id -> { id, name_zh, title_zh, role, role_zh, sprite_key, portrait_key, start_level, base_stats: { max_hp, atk, mag, def, agi, crit }, growth_per_level: { max_hp, atk, mag, def, agi, crit }, default_equipment: { weapon, offhand, head, body, hands, feet, acc1, acc2 }, default_gems: [gem_id, gem_id], default_active_arts: [art_id x4], talent_art_id: String, unlockable_arts: [art_id x6], passive_branches: [ { id, name_zh, nodes: [ { id, name_zh, tier, sp_cost, desc_zh, mods: [...] } x3 ] } x3 ] }]`
- `equip_slots`: `["weapon", "offhand", "head", "body", "hands", "feet", "acc1", "acc2"]`
- `equip_slot_labels_zh`: `{ "weapon": "主手武器", "offhand": "副手 / 盾牌", "head": "头部护具", "body": "胸甲服饰", "hands": "护腕手套", "feet": "战靴鞋履", "acc1": "饰品槽 I", "acc2": "饰品槽 II" }`
- `equipment`: `Dictionary[eq_id -> { id, name_zh, slot, rarity, level_req, price, set_id, usable_by: Array[String], shop_id, max_enhance: int (5 for weapon/offhand/body, 3 for others), enhance_per_level: { atk?, mag?, def?, max_hp? }, mods: [ { stat, kind ("flat"|"pct"), value } ], desc_zh }]`
- `equipment_sets`: `Dictionary[set_id -> { id, name_zh, bonuses: { "2": { desc_zh, mods: [...] }, "4": { desc_zh, mods: [...] } } }]` (4 distinct sets: `set_windwatch`, `set_starmithril`, `set_harbor_trader`, `set_ruin_gale`)
- `chime_gems`: `Dictionary[gem_id -> { id, name_zh, rarity, color_hex, price, shop_id, mods: [...], combat_effect: Dictionary, desc_zh }]` (10+ distinct gems)
- `arts`: `Dictionary[art_id -> { id, hero_id, name_zh, is_talent: bool, element ("phys"|"wind"|"flame"|"holy"|"earth"), kind ("attack"|"heal"|"buff"|"taunt"|"debuff"), power_mult: float, cd_sec: float, range_m: float, aoe_radius_m: float, positional ("any"|"flank"|"rear"|"front"), positional_bonus_mult: float, combo_apply (""|"break"|"topple"|"gale_shatter"), aggro_mult: float, resonance_gain: float, upgrade_wp_costs: [0, 30, 60, 100, 150], level_power_step: float, level_cd_step: float, desc_zh }]`
- `items`: `Dictionary[item_id -> { id, name_zh, category ("consumable"|"tactical"|"pouch"|"material"|"key"), rarity, price, shop_id, usable_in_field: bool, usable_in_combat: bool, target_scope ("single_ally"|"all_allies"|"single_enemy"|"all_enemies"|"squad_pouch"|"none"), effect: Dictionary, pouch_duration_sec?: float, pouch_mods?: Array[Dictionary], desc_zh }]`
- `alchemy_recipes`: `Array[Dictionary]` (8 recipes turning wild monster drops + herbs into potions, tactical bombs, pouch feasts, and Chime Gems)
- `forge_enhance_costs`: `Array[Dictionary]` (Lv `+0->+1` .. `+4->+5`: `{ gold, material_id, material_qty }`)
- `enemies`: `Dictionary[species_id -> { id, name_zh, title_zh, is_unique: bool, sprite_key, base_level, base_stats: { max_hp, atk, mag, def, agi }, per_level: { max_hp, atk, mag, def }, exp_reward, bonus_exp_reward, wp_reward, sp_reward, gold_reward, attack_interval_sec, attack_range_m, telegraph_interval_sec, telegraph_cast_sec, telegraph_radius_m, telegraph_mult, telegraph_name_zh, loot_table: [ { item_id, chance, min_qty, max_qty } ], equip_drops: [ { eq_id, chance } ] }]`

---

## 3. Exact Module Interfaces

### A. `r35_materials.gd` (`class_name R35Materials extends R34Materials`) — owner: `r35-sprites-data`
- `const R35_CHARS_DIR: String = "res://assets/round35_xc_systems/sprites/chars"`
- Overrides `get_char_sheet_texture(char_key: String) -> Texture2D`: checks `R35_CHARS_DIR + "/" + char_key + "_sheet.png"` first (`want_mipmaps = false`), then falls back to `super.get_char_sheet_texture(char_key)`.

### B. `r35_rpg_state.gd` (`class_name R35RPGState extends Node`) — owner: `r35-rpg-state`
- Signals:
  - `signal state_changed(section: String)`
  - `signal hero_leveled_up(hero_id: String, new_level: int, gains: Dictionary)`
  - `signal toast_requested(text: String, kind: String)`
- Lifecycle:
  - `func setup(db_path: String = "res://data/round35/r35_rpg_database.json") -> bool`
  - `func reset_new_game() -> void`
- Squad & Leader:
  - `func get_active_squad() -> Array[String]` (always size 3)
  - `func get_reserve_heroes() -> Array[String]`
  - `func get_leader_id() -> String`
  - `func set_leader(hero_id: String) -> bool`
  - `func set_active_squad(hero_ids: Array[String]) -> bool`
  - `func swap_squad_member(active_slot: int, reserve_hero_id: String) -> bool`
- Stats & Modifier Stack (`rpg` Pattern 1 — strictly base + source-tagged mods, zero stat drift, HP ratio preserved when max_hp changes!):
  - `func get_hero_record(hero_id: String) -> Dictionary`
  - `func get_hero_stats(hero_id: String) -> Dictionary` -> returns `{ level, exp, exp_next, hp, max_hp, atk, mag, def, agi, crit, wp, sp, free_potential_pts, active_sets, pouch_buffs_active, combat_effects }`
  - `func set_hero_hp(hero_id: String, new_hp: int) -> void`
  - `func heal_hero(hero_id: String, amount: int, allow_revive: bool = false) -> int`
  - `func full_restore_party() -> void`
- Level, Bonus EXP & Potential:
  - `func add_battle_rewards(exp_gain: int, bonus_exp_gain: int, wp_gain: int, sp_gain: int, gold_gain: int, loot_items: Array[Dictionary], equip_ids: Array[String]) -> Dictionary`
  - `func get_bonus_exp_pool() -> int`
  - `func redeem_bonus_exp(hero_id: String, amount: int) -> Dictionary` (levels up hero at Inn/Camp!)
  - `func allocate_potential(hero_id: String, stat_key: String, pts: int = 1) -> bool` (`stat_key in ["max_hp", "atk", "mag", "def", "agi"]`)
  - `func reset_potential(hero_id: String) -> bool`
- Rich 8-Slot Equipment, Chime Gems, Sets & Smithy Forge:
  - `func get_owned_equipment() -> Dictionary` (`eq_id -> { count, enhance_lv }`)
  - `func get_equipped_map(hero_id: String) -> Dictionary` (`slot -> eq_id`)
  - `func equip_item(hero_id: String, slot: String, eq_id: String) -> Dictionary`
  - `func unequip_item(hero_id: String, slot: String) -> Dictionary`
  - `func preview_equip_delta(hero_id: String, slot: String, eq_id: String) -> Dictionary` (`stat -> delta`)
  - `func auto_equip_best(hero_id: String) -> Dictionary`
  - `func get_active_sets(hero_id: String) -> Array[Dictionary]`
  - `func socket_gem(hero_id: String, gem_slot: int, gem_id: String) -> Dictionary`
  - `func unsocket_gem(hero_id: String, gem_slot: int) -> Dictionary`
  - `func enhance_equipment(eq_id: String) -> Dictionary` (Hawk Smithy `+0..+5` using Gold + Material!)
- Arts & Passive Skill Tree:
  - `func get_hero_arts_state(hero_id: String) -> Dictionary` (`active_slots[4]`, `talent_art`, `unlocked`, `levels`)
  - `func equip_art(hero_id: String, slot_idx: int, art_id: String) -> bool`
  - `func upgrade_art(hero_id: String, art_id: String) -> Dictionary`
  - `func unlock_passive_node(hero_id: String, node_id: String) -> Dictionary`
  - `func get_art_effective_data(hero_id: String, art_id: String) -> Dictionary`
- 5-Category Items, Pouch Buffs, Quickbar, Shops, Alchemy, Chests:
  - `func get_item_count(item_id: String) -> int`
  - `func get_items_by_category(cat: String) -> Array[Dictionary]`
  - `func add_item(item_id: String, qty: int = 1) -> void`
  - `func consume_item(item_id: String, qty: int = 1) -> bool`
  - `func use_item(item_id: String, target_hero_id: String = "", in_combat: bool = false) -> Dictionary`
  - `func equip_pouch_item(pouch_slot: int, item_id: String) -> Dictionary` (`pouch_slot in 0..2`)
  - `func tick_pouch_buffs(dt: float) -> void`
  - `func get_pouch_slots() -> Array[Dictionary]`
  - `func get_quick_items() -> Array[String]` (size 4)
  - `func set_quick_item(slot_idx: int, item_id: String) -> bool`
  - `func buy_from_shop(shop_id: String, entry_id: String, entry_type: String = "auto") -> Dictionary`
  - `func synthesize_recipe(recipe_id: String) -> Dictionary`
  - `func claim_chest_reward(chest_id: String, gold_amt: int, item_id: String = "", eq_id: String = "") -> Dictionary`
- Atomic Versioned Save/Load (`save-systems` Pattern 2 + 3):
  - `const SAVE_VERSION: int = 1`
  - `func capture_state() -> Dictionary`
  - `func apply_state(data: Dictionary) -> bool`
  - `func save_atomic(path: String = "user://windbell_r35_save_0.json") -> Error`
  - `func load_save(path: String = "user://windbell_r35_save_0.json") -> Dictionary`

### C. `r35_player_controller.gd` (`class_name R35PlayerController extends R34PlayerController`) — owner: `r35-combat-core`
- Extends `R34PlayerController` while preserving 100% of R33/R34 anti-stuck, `PHYSICS_INTERPOLATION_MODE_OFF` on pivot & camera, and `[V]`/`[I]`/`[U]`/`[1..0]`!
- New R35 methods:
  - `func sync_active_party_visuals(leader_id: String, companion_ids: Array[String]) -> void` (hot-swaps `aren_actor` and the 2 `companions` sprite sheets/keys among `aren`, `baron`, `lina`, `mia` cleanly with zero physics stutter!)
  - `func enter_combat_camera(target_world_pos: Vector3, instant: bool = false) -> void` (saves pre-combat camera mode `overhead`/`free_3d`, smoothly transitions into low-angle 3D action combat view: `FOV 48.0`, pitch `-15.0`, dist `7.4`, soft target framing bias!)
  - `func update_combat_camera_target(target_world_pos: Vector3, dt: float) -> void`
  - `func exit_combat_camera(instant: bool = false) -> void` (smoothly restores exact pre-combat camera mode!)
  - `func is_combat_camera_active() -> bool`
  - `func get_pre_combat_camera_mode() -> String`
  - `func add_combat_trauma(amount: float) -> void` (decays in REAL time using `dt / maxf(Engine.time_scale, 0.0001)` per `game-feel` Pattern 1, writes camera visual offset only, never moves `CharacterBody3D`!)
  - `func set_combat_movement_override(active: bool, dodge_vel: Vector3 = Vector3.ZERO) -> void`

### D. `r35_combat_vfx.gd` (`class_name R35CombatVfx extends Node3D`) — owner: `r35-combat-core`
- Lightweight world-space 3D feedback node (zero static batching interference, zero per-frame allocations):
  - `func setup(root: Node3D) -> void`
  - `func update_target_ring(enemy_pos: Vector3, enemy_forward: Vector3, radius: float, visible_now: bool, player_sector: String) -> void` (shows front/flank/rear arcs clearly on ground!)
  - `func update_aggro_ring(holder_pos: Vector3, visible_now: bool) -> void`
  - `func update_enemy_telegraph(center: Vector3, radius: float, progress: float, visible_now: bool) -> void` (expanding red-gold warning circle!)
  - `func spawn_hit_burst(world_pos: Vector3, color: Color, scale_m: float = 1.0) -> void`
  - `func spawn_wind_cancel_ring(world_pos: Vector3) -> void`
  - `func spawn_heal_pulse(world_pos: Vector3) -> void`
  - `func step(dt: float) -> void`
  - `func clear_all() -> void`

### E. `r35_combat_engine.gd` (`class_name R35CombatEngine extends Node`) — owner: `r35-combat-core`
- Signals:
  - `signal combat_started(snapshot: Dictionary)`
  - `signal combat_ended(result: Dictionary)` (`outcome`: `"victory"|"defeat"|"escape"`, rewards, level_ups)
  - `signal combat_callout(event: Dictionary)` (`{ world_pos, text, kind ("damage"|"crit"|"heal"|"cancel"|"dodge"|"combo"|"resonance"|"miss"), color_hex }`)
  - `signal chain_attack_state_changed(active: bool, state: Dictionary)`
- Core API:
  - `func setup(rpg_state: R35RPGState, player_ctrl: Node, vfx: R35CombatVfx, world_root: Node3D) -> void`
  - `func start_encounter(enemy_specs: Array[Dictionary], anchor_pos: Vector3, source_monster_id: String = "") -> bool`
  - `func step(dt: float) -> void` (headless-safe AND live-3D safe!)
  - `func is_in_combat() -> bool`
  - `func trigger_art(slot_idx: int) -> Dictionary` (`0..3` active arts, `4` talent art; checks Wind-Cancel window automatically!)
  - `func trigger_dodge() -> Dictionary` (`[Space]` dash + Perfect Evasion Counter check!)
  - `func trigger_assist_or_revive(ally_slot: int) -> Dictionary` (consumes 1 Concert Gauge bar!)
  - `func trigger_concert_chain_attack() -> Dictionary` (`[Q]`, requires 3 Concert Gauge bars -> Time-Stop Chain Burst!)
  - `func select_chain_attack_art(art_slot_idx: int) -> Dictionary`
  - `func use_combat_quick_item(quick_slot: int) -> Dictionary`
  - `func switch_leader_slot(slot_idx: int) -> bool` (`0..2` active squad slots!)
  - `func cycle_target() -> void`
  - `func attempt_escape() -> Dictionary`
  - `func get_combat_hud_snapshot() -> Dictionary` (pure-data snapshot for UI HUD: target info, HP, combo stage & timer, aggro holder, telegraph progress, 3 active party cards with HP/role/CDs/dead/aggro, leader active 4 arts + talent art CDs + positional highlight + Wind-Cancel glow, 3-segment Concert Gauge, Wind Resonance stack/element, Chain Attack overlay state, Quick Items!)

### F. UI Design Proposals (Phase 1 Blocking Gate) — owner: `r35-ui-mockups`
- `tools/round35/build_r35_ui_mockups.py`
- `godot_project/data/round35/r35_ui_theme_tokens.json` (both `"theme_A"` and `"theme_B"` color/font/radius/spacing tokens ready for instant Phase 2 Godot implementation!)
- Outputs:
  - `deliverables/round35/ui_proposals/design_A_{explore,combat,menu}.png` & `design_A_board.png`
  - `deliverables/round35/ui_proposals/design_B_{explore,combat,menu}.png` & `design_B_board.png`
  - `deliverables/round35/ui_proposals/r35_ui_before_after_compare.png`
  - Project root: `第三十五轮UI设计方案对比展板.png`


---

## 4. Phase 2 Approved Specification (User Feedback 2026-11-30 16:34)

1. **Approved Visual Theme: Bright Sunlit B+ (`design_B_bright` — 晴空海风琉璃 · 明亮版)**:
   - Keeps Design B's clean, open, low-footprint modern architecture while **significantly brightening the color palette**:
     - Full-screen Menus (Growth / Town Services / Save): luminous sunlit pearl-sky frosted panels (`#F1F7FC` / `#FFFFFF` at `0.94` alpha, secondary `#E4F0F8`, crisp 1px azure-gold border `#8AB6D6` / `#DFA33A`, deep marine ink text `#142E46`, muted slate `#496A85`, vibrant Aegean sky accent `#2785BD`, sunlit gold `#D8992E`, emerald HP `#25A874`, sky-teal Resonance `#1FA6C9`, bright coral Break `#E8633E`).
     - In-Game Floating HUD (Explore & Combat over bright daylight 3D world): brighter, cleaner translucent Mediterranean azure glass (`#1B4161` at `0.78` alpha with bright `#66C4DC` / `#EBC36B` 1px rim & crisp `#F8FCFF` text — airy, luminous ocean-breeze feel, NEVER heavy dark navy!).
   - **`r35_ui_theme.gd` (`class_name R35UITheme extends RefCounted`)** — owner: `r35-icons-theme`:
     - Loads `res://data/round35/r35_ui_theme_tokens.json` (`design_B_bright`), open-source fonts (`LXGWWenKaiGB-Medium/Regular`, `Bitter-Bold`, `MaShanZheng-Regular`), portraits (`res://assets/portraits/{id}_0.png`), and all `64x64` PNG icons from `res://assets/round35_xc_systems/icons/`.
     - Static/instance helpers:
       - `func get_icon(icon_key: String) -> Texture2D`
       - `func resolve_equipment_icon(eq_def: Dictionary) -> Texture2D`
       - `func resolve_gem_icon(gem_def: Dictionary) -> Texture2D`
       - `func resolve_item_icon(item_def: Dictionary) -> Texture2D`
       - `func resolve_art_icon(art_def: Dictionary) -> Texture2D`
       - `func resolve_role_icon(role: String) -> Texture2D`
       - `func resolve_portrait(hero_id: String) -> Texture2D`
       - `func get_rarity_color(rarity: String) -> Color`
       - `func make_hud_glass_style(radius: int = 10, border_col: Color = Color(0.45, 0.78, 0.90, 0.65), bg_alpha: float = 0.78) -> StyleBoxFlat`
       - `func make_menu_card_style(radius: int = 12, elevated: bool = false) -> StyleBoxFlat`
       - `func make_menu_slot_style(rarity: String = "common", selected: bool = false) -> StyleBoxFlat`
       - `func make_button_style(primary: bool = false, hovered: bool = false, pressed: bool = false) -> StyleBoxFlat`
       - `func apply_global_theme(root_ctrl: Control) -> void`

2. **Graphical Icon Pack (`tools/round35/build_r35_icons.py` -> `res://assets/round35_xc_systems/icons/*.png`)** — owner: `r35-icons-theme`:
   - Every equipment piece (all 8 slots), every Chime Gem, every item across all 5 categories, every active/talent art, and role emblems MUST render with real `64x64` RGBA illustrated PNG icons (`0` emojis!).
   - Visual QA contact sheet: `deliverables/round35/qa/r35_icons_contact_sheet.png`.

3. **Calibrated 3D Monster-to-Human Scale & NON-FORCED Combat Camera** — owner: `r35-combat-camera-ecology`:
   - `R35PlayerController`:
     - `var force_3d_on_combat: bool = false` (STRICT DEFAULT `false` — NEVER forces switching from `overhead` to `free_3d` upon entering combat!).
     - `enter_combat_camera(target_world_pos, instant=false)` preserves the player's current mode (`overhead` stays `overhead`, `free_3d` stays `free_3d`), smoothly framing combat at a clear tactical zoom (`overhead`: clamps dist into `13.5..19.5m`, pitch `-38..-48 deg`, `25%` target center bias; `free_3d`: dist `7.6m`, pitch `-15 deg`), and `exit_combat_camera()` cleanly restores pre-combat zoom/pan without changing modes!
     - Supports `baron` at `1.70m` height (`aren`/`lina`/`mia` at `1.62m`).
   - `R35OutskirtsMonsterManager extends R34OutskirtsMonsterManager` (`r35_outskirts_monster_manager.gd`):
     - Calibrated species heights so party & monsters have true-to-life proportions:
       - `mon_slime`: `0.85m`
       - `mon_wolf`: `1.05m`
       - `mon_skeleton`: `1.64m`
       - `mon_ruin_knight`: `2.05m` (**NEW 10th monster** `ruin_knight_boss_1`, Lv.9 Unique Elite patrolling Ancient Ruins North Ring `(0, 12.0, -264)` with gold crown badge!)
     - Suppresses R34 placeholder dialog when `r35_live_combat_bridge == true`; exposes `get_monster_node_pos(id)`, `set_monster_combat_pose(id, world_pos, facing_vec, anim_mode, tint)`, `mark_monster_defeated(id, respawn_sec)`, `restore_all_monsters()`, and `get_nearby_lockable_monster(player_pos, max_dist = 14.0)`.

4. **Live Godot UI Modules (Bright Sunlit B+ & Graphical Icons)** — owners: `r35-hud-battle-ui` & `r35-growth-shop-ui`:
   - `R35UIHud extends R34UIHud` (`r35_ui_hud.gd`):
     - Clean Exploration HUD (hides R34 duplicate location pill, `[V]`/`[I]` debug clutter pills, and old 1-person card; displays top-left bright sunlit ribbon + objective/chest tracker, top-right cached circular minimap + `[设置]` collapsible camera/help popover, bottom-left **3-Hero Active Squad Strip** with portraits/Lv/role icons/HP/Pouch buff/Gold, bottom-right **4-Slot Graphical Quick-Item Bar** + clean key hints).
     - Live Seamless Combat HUD (`bind_r35_systems(rpg_state, combat_engine, ui_theme)` + `update_combat_hud(snapshot, cam_3d)`): top-center enemy bar + 3-stage `破衡 -> 倾覆 -> 暴风终结` + weakness + aggro + cast telegraph; left-edge 3-segment glowing Concert Gauge + 3-Hero live cards; bottom-right Bright Sunlit B+ Arc Art Deck (4 graphical Art icons + dark keycap pills `[J/K/L/U]` + cooldown overlays + positional tag + golden `风鸣接技!` glow + central Talent Art `[I]` + `[Space]` dodge pill + 4 graphical combat quick-items); 3D-projected floating damage/combo/dodge callouts; Time-Stop「晨风合奏」Chain Attack selector overlay; Battle Victory/Defeat summary modal!
     - Signals: `open_growth_menu_requested(tab_id: String)`, `quick_item_triggered(slot_idx: int)`, `combat_art_clicked(slot_idx: int)`, `combat_dodge_clicked()`, `combat_concert_clicked()`, `combat_assist_clicked(ally_slot: int)`, `combat_chain_art_selected(art_slot: int)`, `combat_leader_switch_clicked(slot_idx: int)`, `victory_dismissed()`.
   - `R35GrowthMenuUI extends CanvasLayer` (`r35_growth_menu_ui.gd`):
     - `func setup(rpg_state: R35RPGState, ui_theme: R35UITheme) -> void`
     - `func open_tab(tab_id: String = "overview") -> void` (`"overview" | "equipment" | "skills" | "items" | "party_save"`)
     - `func close_menu() -> void`
     - `func is_menu_open() -> bool`
     - `func get_active_tab() -> String`
     - `func get_ui_diagnostics() -> Dictionary` (reports tab, visible graphical icon count, off-screen control check!)
     - Signals: `menu_closed()`, `squad_changed()`, `save_loaded()`.
     - **Equipment Tab MUST display real `TextureRect` 64x64 graphical icons for ALL 8 slots, BOTH Chime Gems, and EVERY item in the picker list** (with rarity color frames, `+N` enhance tags, set resonance badges, and green/red 6-stat delta comparison!).
   - `R35TownServicesUI extends CanvasLayer` (`r35_town_services_ui.gd`):
     - `func setup(rpg_state: R35RPGState, ui_theme: R35UITheme) -> void`
     - `func open_service(service_id: String, title_zh: String = "") -> void` (`"weapon_shop" | "item_shop" | "alchemy" | "bakery" | "harbor_market" | "inn_rest" | "cathedral_bless" | "guild_bounties"`)
     - `func close_service() -> void`
     - `func is_service_open() -> bool`
     - Signals: `service_closed()`, `service_action_completed(action_info: Dictionary)`.

5. **Full Scene Integration, 1080p GPU Hard Gate & Launcher** — owner: `r35-scene-qa-launcher`:
   - `godot_project/scripts/round35_xc_systems/r35_windbell_city_scene.gd` (`class_name R35WindbellCityScene extends R34WindbellCityScene`)
   - `godot_project/scenes/round35_xc_systems/r35_windbell_city.tscn`
   - `tools/round35/run_r35_gate_and_board.py` -> `deliverables/round35/real_play_gate_r35.json`, `r35_perf_curve.png`, `showcase/01..18.png`, root `第三十五轮验收展板.png`
   - Root launcher: `启动第三十五轮异度战斗与养成系统.bat` (UTF-8 no BOM, `%*` after `-- --r35-mode=play`)
