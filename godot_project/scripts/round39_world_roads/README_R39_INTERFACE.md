# Round 39 Interface Contract (`round39_world_roads`)

> **ZERO REGRESSION LAW**: Never edit any existing file under `round38_*`, `round37_*`, `round36_*`, `round35_*`, `round34_*`, `round33_*`, `round32_*`, `round31_*`, `round30_*`, `round26_*`, or `round25_*`. All Round 39 code lives strictly under `godot_project/scripts/round39_world_roads/`, `godot_project/shaders/round39_world_roads/`, `godot_project/data/round39/`, `godot_project/scenes/round39_world_roads/`, and `tools/round39/`.
> **LOCKED DIALOGUE LAW**: Morris (`[1,0,2,1]`) and Mia (`[1,0,2,3]`) original 8 lines stay byte-for-byte intact.
> **ZERO Z-FIGHTING & ZERO MISSING GLYPH LAW**: All adjacent slabs/walls keep >= 0.025m gap or >= 0.02m height offset; all Chinese strings use standard Simplified Chinese present in `LXGWWenKaiGB-Medium.ttf`.

---

## 1. Module Ownership & File Map

### Group A — Owner: `r39-sprite-physics` (`gemini-4-hydrogen-xhigh`)
1. `godot_project/shaders/round39_world_roads/r39_hd2d_sprite.gdshader`
   - Full superset of `r38_hd2d_sprite.gdshader` (Mip-0 locked `textureLod(..., 0.0)`, anti-distortion bounds `action_lean in [-0.04, 0.04]`, `action_squash in [0.97, 1.03]`, `hit_shake_x`, foot-anchored `tilt_back_rad`, ink-preserving `hit_flash`).
   - New uniforms:
     - `uniform float normal_relief_strength : hint_range(0.0, 1.0) = 0.58;` — procedural cylindrical & alpha-gradient 2.5D normal relief so sprites catch directional sunlight, warm rim light, and cool shaded sides instead of flat constant normals.
     - `uniform float cam_distance_m : hint_range(1.0, 80.0) = 20.0;` — live camera distance.
     - `uniform float near_outline_soften : hint_range(0.0, 1.0) = 0.42;` — softens overly harsh black silhouette ink edges at close range (`cam_distance_m < 14.0`) and gently lifts deep shadows so sprites integrate with 3D stone steps.
     - `uniform float layer_depth_offset : hint_range(-0.15, 0.15) = 0.0;` — shifts relief backing quads along `-tilted_fwd` for subtle 2.5D embossed thickness.
     - `uniform float relief_shade_mult : hint_range(0.3, 1.0) = 1.0;` — darkens backing relief layers (`0.72` / `0.56`) to simulate physical thickness bevel.
2. `godot_project/scripts/round39_world_roads/r39_battle_sprite_actor.gd` (`class_name R39BattleSpriteActor extends R38BattleSpriteActor`)
   - Binds `res://shaders/round39_world_roads/r39_hd2d_sprite.gdshader`.
   - Builds 2 lightweight 2.5D embossed thickness backing layers (`ReliefBackA` at `layer_depth_offset = -0.026`, `relief_shade_mult = 0.74`; `ReliefBackB` at `layer_depth_offset = -0.052`, `relief_shade_mult = 0.58`; `cast_shadow = OFF`, `gi_mode = DISABLED`, synced frame/flip/tilt/lean/squash/shake).
   - Upgrades `ContactShadowDisc` with a sharper-center soft-falloff elliptical grounded shadow texture and exposes:
     - `func set_camera_distance_m(dist_m: float) -> void`
     - `func set_relief_depth_enabled(enabled: bool) -> void`
     - `func is_relief_depth_enabled() -> bool`
     - `func update_ground_shadow_snap(floor_y_offset: float, floor_normal: Vector3) -> void` (tilts shadow disc to align with stair slope / terrain normal and clamps offset so it never floats or sinks into stairs).
3. `godot_project/scripts/round39_world_roads/r39_materials.gd` (`class_name R39Materials extends R38Materials`)
   - Overrides `get_battle_sprite_mat(...)` to use `res://shaders/round39_world_roads/r39_hd2d_sprite.gdshader`.
4. `godot_project/scripts/round39_world_roads/r39_player_controller.gd` (`class_name R39PlayerController extends R38PlayerController`)
   - Uses `R39BattleSpriteActor` for party heroes and `r39_hd2d_sprite.gdshader`.
   - **Close-up anti-cardboard tilt attenuation**: in `_apply_overhead_sprite_scale`, smoothly attenuates `tilt_back_rad` when `_effective_dist < 15.5m` down to `<= 0.05 rad (~2.8 deg)` at `dist <= 8.5m`, and broadcasts `set_camera_distance_m(_effective_dist)` to leader, companions, and all `_external_tilt_actors`.
   - **ZERO center-plaza fall-teleport**:
     - Maintains `_r39_safe_land_history: Array[Vector3]` (recorded whenever `player_body.is_on_floor()`, `y > -0.25`, not inside deep water, and downward ray hits `LAYER_WALKABLE`).
     - Overrides `_step_player_movement(dt)` so if `player_body.global_position.y < -1.15` (deep water/cliff drop, strictly BEFORE parent's `R32_EXT_FALL_LIMIT_Y = -12.0` can ever trigger!), immediately calls `_trigger_r39_local_safe_rescue()` which places player + companions cleanly onto the most recent safe shore/ground position `1.8..3.5m` away (preserving camera yaw/pitch/mode, emitting `r39_local_rescue_triggered(from_pos, to_pos)`, showing toast `"水深危险，已安全返回附近岸边"`). NEVER teleports back to spot `"1"`!
   - **Companion stair-snap & anti-clipping**:
     - Overrides `_step_companions(dt)`: performs downward terrain raycast (`LAYER_WALKABLE | LAYER_SOLID`) so companions stay flush on stone steps (zero floating/sinking), widens same-stair separation to `>= 0.92m`, and updates `update_ground_shadow_snap(...)` for leader & companions every tick.
   - **Expanded world bounds & teleports**:
     - Expands `_world_min_x = -265.0`, `_world_max_x = 265.0`, `_world_min_z = -545.0`, `_world_max_z = 330.0`.
     - Keeps `1..0` spots and adds API `teleport_to_named_pos(pos, yaw_deg, cam_yaw_deg)` + `get_r39_physics_diagnostics() -> Dictionary` returning `{ "local_rescue_count", "center_fall_teleports", "relief_actors_count", "cam_dist_m", "cur_tilt_deg", "world_bounds", "safe_land_history_size" }`.

---

### Group B — Owner: `r39-world-roads` (`gemini-4-hydrogen-xhigh`)
1. `godot_project/scripts/round39_world_roads/r39_tiered_terrain_builder.gd` (`class_name R39TieredTerrainBuilder extends R34TieredTerrainBuilder`)
   - **Three-Side Mainland, South-Only Harbor Outlet**:
     - Overrides `_build_tier0_harbor_and_skirts()`:
       - Keeps South Harbor Bay (`+32..+148 deg`, HarborQuay decks, Waterfall Plunge Lagoon, HarborSeabed_Bay, HarborBayWater_Main, HarborBayWater_PlungeLagoon, South piers/lighthouse/waterwheel/ships) 100% intact!
       - **Removes** W/N/E coastal ocean (`HarborBayWater_Coastal_WNE`, `CoastalFortressShelf_WNE`, `CoastalSeaReef_WNE`, `HarborSeabed_Coastal_WNE`, `CoastalCliffBoulder_*`).
       - Replaces W/N/E outer skirts (`ang = 149.2..390.8 deg`, `r = 92.04..160.0m`, top `Y = MID_Y = 9.0m`, bottom `-4.15m`) with solid walkable/grounded mainland plateau sectors (`grass_terrace_wheat`) cleanly bordered on the two sea-facing junctions (`ang ~ 149 deg` and `ang ~ 391 deg = 31 deg`) by stepped cliff masonry (`r36_outskirts_cliff_rock`) down to sea level!
       - Adds invisible `LAYER_GUARDRAIL` water-edge safety barriers (`height = 2.2m`) along harbor quay edges EXCEPT the 2 South Bay passages (`x in [-17.5, -8.5], z >= 118` for South Bridge; `x in [27.0, 42.5], z >= 115` for Low-Tide Sandbar) and pier stairs so players cannot accidentally jump into deep outer sea.
     - **Opens East Gate (`0 deg`, `x = +89.5, z = 0`) & West Gate (`180 deg`, `x = -89.5, z = 0`)**:
       - Overrides `_build_tier1_mid_ring()` & `_build_mid_perimeter_walls_and_harbor_cliff()`:
         - Splits `EastPark_S` (`349.08..366.92 deg`) around `354..366 deg` and `WestPark` (`165.08..190.92 deg`) around `174..186 deg` to lay flush `cobble_street` (`Y = MID_Y + 0.025`) East Gate Lane & West Gate Lane + threshold decks (`0 ZF2`).
         - Opens curtain wall gaps at East (`-6..+6 deg`) and West (`174..186 deg`), shifts conflicting watchtowers (`175 deg`, `357 deg`) into twin round gatehouse towers flanking both gates (`+-6.2m` lateral), and builds matching open 3D iron-strapped oak double doors (`6.18m` clear width, swung `74 deg` inward, 0 collider in passage).
2. `godot_project/scripts/round39_world_roads/r39_world_roads_builder.gd` (`class_name R39WorldRoadsBuilder extends Node3D`)
   - API:
     - `func setup(root: Node3D, mats: R34Materials, contract: Dictionary) -> void`
     - `func build_all() -> void`
     - `func step_animations(dt: float, elapsed: float = 0.0) -> void`
     - `func update_distance_culling(player_pos: Vector3) -> void`
     - `func sample_ground_y(x: float, z: float) -> float` (returns `NAN` if outside R39 new roads/lands)
     - `func get_npc_anchors() -> Array[Dictionary]`
     - `func get_shop_anchors() -> Array[Dictionary]`
     - `func get_interact_anchors() -> Array[Dictionary]`
     - `func get_audit_items() -> Array[Dictionary]`
     - `func get_world_gate_markers() -> Array[Dictionary]` (`[{"id", "label_zh", "pos": Vector3, "dir_zh"}]`)
     - `func get_roads_stats() -> Dictionary`
   - **Constructs 5 World-Class Modules (strictly disjoint, 0 ZF2, full colliders)**:
     1. **North Mainland Royal Highway Widening (`z = -91.54..-153.46m`, `Y = 9.025m`)**: converts the former narrow sea strait flanking `NorthSeaGrandBridge` into lush mainland emerald embankments + widened `14.0m` cobble royal promenade approach (`x = -7.0..+7.0` with stone curbs, windbell lanterns, banner arches, wayside benches, merchant carts, cypress & oak avenues, zero collision overlap with bridge deck/guardrails — cleanly bridges `x in [-88..-4.2]` and `[+4.2..+88]` as mainland hills/meadows beside the arch boulevard!). Note: carefully keep `x in [-4.5, +4.5], z in [-153.8, -91.5]` respecting the existing arched bridge surface (`Y = 9.025..9.85m`) by placing seamless embankment shoulders strictly outside `|x| >= 4.65m` and building wide cobble promenade flanking lanes & grand stone triumphal gateway at bridgehead!
     2. **North World Triumphal Gate & Far-World Road (`z = -456.08..-528.0m`, `x = -26..+26m`, `Y = +26.0m`)**: seamlessly connects north of R37 Cloudcliff Altar (`z = -456.0m`), adds a monumental twin-tower **「北境通世凯旋界门」**, 14m wide cobble highway extending north to `z = -524m`, departing caravan wagon, fluttering royal banners, waypost monolith, NPC `npc_r39_north_world_warden` (`北境远行关守将 凯尔`), and interact anchor `world_gate_north` (`[E] 通往世界 · 北境王都官道`).
     3. **East Royal Trade Road (`x = +91.54..+242.0m`, `z = -38..+38m`, `Y = +9.0m`)**: seamlessly connects out of the new East Gate (`x = +91.5, z = 0`), featuring a `12.0m`-wide cobble royal road (`z = -6..+6`, `Y = 9.025m`), flanked by sunlit orchards, timber fences, stone wayside pavilion, merchant rest camp, lantern posts, wildflowers, perimeter cliff/hedge guardrails (`z = +-36m, x = +242m`), NPC `npc_r39_east_gate_captain` (`东境守关队长 莱昂`), monumental East World Gatehouse at `x = +232m`, and interact anchor `world_gate_east` (`[E] 通往世界 · 东境商旅王道`).
     4. **West Emerald Forest Avenue (`x = -91.54..-242.0m`, `z = -38..+38m`, `Y = +9.0m`)**: seamlessly connects out of the new West Gate (`x = -91.5, z = 0`), featuring a `12.0m`-wide cobble woodland avenue (`z = -6..+6`, `Y = 9.025m`), birch/pine groves, lumberjack camp & stacked logs, moss-carved ancient milestones, timber shelter pavilion, wildflower meadows, perimeter cliff/hedge guardrails, NPC `npc_r39_west_forest_ranger` (`西境巡林官 席琳`), monumental West World Archway at `x = -232m`, and interact anchor `world_gate_west` (`[E] 通往世界 · 西境翡翠林道`).
     5. **Outer Zone Art Enrichment (North Outskirts + Emerald Highlands + South Bay)**:
        - Adds **25+ rich 3D art vignettes** across North Outskirts (scarecrows, fence lines, hay carts, picnic stone tables, flower beds, milestones), Emerald Highlands (ruined stone pillars, windbell cairns, highland tent outpost, pine/flower clusters), and South Bay (beached wooden skiffs, net drying racks, beach parasols, driftwood lanterns, shell-crusted reef clusters) — plus **NPC `npc_r39_south_fishmonger` (`南湾海货摊主 玛琳`)** & shop anchor `south_bay_stall` (`service = "south_bay_stall"`) at South Bay Fishing Village `(-46.5, 3.60, 212.5)`!
        - Strictly grounded, collided (`LAYER_SOLID`), outside all walkways/stairs/monster patrol centers, `0 ZF2`.
3. `godot_project/scripts/round39_world_roads/r39_gather_manager.gd` (`class_name R39GatherManager extends Node3D`)
   - Signal: `signal node_gathered(info: Dictionary)`
   - API:
     - `func setup(root: Node3D, mats: R34Materials) -> void`
     - `func build_all() -> void` — spawns **44 distinct 3D interactive gathering nodes** across all 5 exterior zones:
       - `herb` (12): North Outskirts, West Forest Avenue, Emerald Highlands -> yields `item_mat_wind_herb` / `item_mat_star_mint` / `item_mat_cloud_lotus`
       - `ore` (12): North Outskirts cliffs, East Trade Road rock ledges, Emerald Highlands -> yields `item_mat_iron_ore` / `item_mat_wind_crystal` / `item_mat_sky_amber`
       - `crop` (10): North Outskirts wheat fields, East Orchard Road, West Woods -> yields `item_mat_sun_wheat` / `item_mat_wild_berry` / `item_mat_golden_honey`
       - `sea` (10): South Bay beaches, reef ledges, shipwreck cove -> yields `item_mat_sea_pearl` / `item_mat_driftwood_spice` / `item_mat_coral_salt`
     - `func step_animations(dt: float, elapsed: float) -> void` (soft glowing pulse + respawn timer `180.0s`)
     - `func get_nearest_gather_prompt(player_pos: Vector3, max_dist: float = 2.9) -> Dictionary` (`{"id", "kind", "name_zh", "label", "pos", "dist"}` or `{}`)
     - `func try_gather(node_id: String, rpg_state: Node) -> Dictionary` (grants 1~3 items via `rpg_state.add_item(...)`, +15 bonus EXP, switches mesh to depleted state, emits `node_gathered`, returns `{"ok", "node_id", "kind", "name_zh", "items": [{"item_id", "name_zh", "qty"}], "bonus_exp"}`)
     - `func respawn_all_nodes() -> int` (called on Inn/Campfire rest)
     - `func get_gather_markers() -> Array[Dictionary]` (`[{"id", "kind", "pos": Vector3, "available": bool}]`)
     - `func get_gather_diagnostics() -> Dictionary`
4. `godot_project/scripts/round39_world_roads/r39_lighting_rig.gd` (`class_name R39LightingRig extends R38LightingRig`)
   - Preserves South ocean horizon (`z > +35m`); builds broad seamless distant green/golden mainland backdrop meadows on East, North, and West (`r = 250..1300m`, `z <= +32m`, `Y = 4.0..7.5m` sloped gently outside playable edges) so East/North/West horizons look like a boundless continent, NOT an island in ocean!
   - Pushes `OuterRollingHill_*` and `MountainPeak360_*` cleanly outside East Road (`x > 295`), West Road (`x < -295`), and North World Gate (`z < -620`), reporting counts in `get_lighting_summary()`.

---

### Group C — Owner: `r39-rpg-quest-data` (`gemini-4-hydrogen-xhigh`)
1. `tools/round39/build_r39_rpg_database.py` -> generates `godot_project/data/round39/r39_rpg_database.json`
   - Reads `godot_project/data/round38/r38_rpg_database.json` as baseline, updates `schema_version = "r39_world_roads_v1"`.
   - **New gathered materials & crafted/shop items (12+ items, strictly using verified icon keys from `assets/round35_xc_systems/icons/`)**:
     - Gathered materials (`category: "material"`): `item_mat_star_mint`, `item_mat_cloud_lotus`, `item_mat_sky_amber`, `item_mat_wild_berry`, `item_mat_golden_honey`, `item_mat_sea_pearl`, `item_mat_driftwood_spice`, `item_mat_coral_salt` (plus existing `item_mat_wind_herb`, `item_mat_iron_ore`, `item_mat_wind_crystal`, `item_mat_sun_wheat`).
     - New consumables / tactical / pouch goods: `item_sea_chowder` (pouch), `item_highland_elixir` (consumable), `item_amber_whetstone` (tactical), `item_pearl_charm_tea` (pouch), `item_honey_berry_tart` (pouch), `item_wind_tonic` (consumable).
     - Every item, equipment, and gem includes `sell_price` (integer, ~50% of buy price, or fair value for materials/loot; `0` for `key` items) and `source_zh` (concise Chinese source hint, e.g. `"北郊/西境林道采集"`).
   - **Expanded alchemy recipes (`8 -> 16` recipes)**: connects every gathered material family (herb, ore, crop, sea) into useful potions, tactical items, pouch dishes, and gems.
   - **Expanded shops (`shop_id`)**:
     - Existing: `hawk_smithy`, `alchemy_atelier`, `harbor_market` (+ bakery items)
     - New exterior specialty shops: `caravan_trader` (North Outskirts Caravan Master — field potions, bombs, travel gear, gems) & `south_bay_stall` (South Bay Fishmonger — coastal gear/accessories, sea chowder, pearl tea, hi-potions).
   - **Complete 36/36 `chest_rewards`**: explicit reward entry (`gold`, `item_id`, `eq_id`, `gem_id`, `name_zh`) for ALL 36 chests:
     - `Chest_01` .. `Chest_15` (15 town chests)
     - `chest_harbor_spice_loft`, `chest_harbor_west_pier` (2 harbor chests)
     - `chest_outskirts_wheat_mill`, `chest_outskirts_brook_glade`, `chest_outskirts_ancient_ruins` (3 outskirts chests)
     - `r37_chest_01` .. `r37_chest_08` (8 highlands chests)
     - `r38_south_chest_01` .. `r38_south_chest_08` (8 south bay chests)
   - **Complete `quests` table (11 quests: 1 Main + 10 Side)**:
     - `q_main_windbell_journey` (Main, auto-active & auto-tracked at new game; `giver_npc_id: "morris"`, `turnin_npc_id: "morris"`; 3 steps: gather 2 materials `[kind: "gather_any"]`, defeat 2 monsters `[kind: "defeat_any"]`, reach any World Gate `[kind: "visit_world_gate"]`)
     - `q_side_mia_wheat` (`giver: "mia"`, `turnin: "mia"`: gather/hold 3 `item_mat_sun_wheat` or `item_mat_wild_berry` -> `[kind: "gather_kind", target_id: "crop", target_count: 3]`)
     - `q_side_hawk_ore` (`giver: "hawk"`, `turnin: "hawk"`: gather 3 ore nodes `[kind: "gather_kind", target_id: "ore", target_count: 3]`)
     - `q_side_alchemy_herbs` (`giver: "alchemy_master"`, `turnin: "alchemy_master"`: gather 2 herb nodes + craft 1 recipe)
     - `q_side_caravan_wolves` (`giver: "outskirts_caravan_master"`, `turnin: "outskirts_caravan_master"`: defeat 2 `mon_wolf`)
     - `q_side_east_road_patrol` (`giver: "npc_r39_east_gate_captain"`, `turnin: "npc_r39_east_gate_captain"`: visit `world_gate_east` + gather 2 `ore` or `crop`)
     - `q_side_west_forest_herbs` (`giver: "npc_r39_west_forest_ranger"`, `turnin: "npc_r39_west_forest_ranger"`: gather 2 `herb` + visit `world_gate_west`)
     - `q_side_barto_pearls` (`giver: "npc_south_bay_elder"`, `turnin: "npc_south_bay_elder"`: gather 3 `sea` nodes)
     - `q_side_guild_chests` (`giver: "guild_clerk"`, `turnin: "guild_clerk"`: open 4 chests `[kind: "open_chests", target_count: 4]`)
     - `q_side_ruin_knight` (`giver: "guild_clerk"`, `turnin: "guild_clerk"`: defeat `mon_ruin_knight`)
     - `q_side_tide_leviathan` (`giver: "npc_south_bay_elder"`, `turnin: "npc_south_bay_elder"`: defeat `mon_tide_leviathan`)
2. `godot_project/scripts/round39_world_roads/r39_rpg_state.gd` (`class_name R39RPGState extends R38RPGState`)
   - Signals:
     - `signal quest_updated(quest_id: String, new_status: String)`
     - `signal tracked_quest_changed(snapshot: Dictionary)`
   - Constants: `const R39_DB_PATH: String = "res://data/round39/r39_rpg_database.json"`, `const R39_SAVE_VERSION: int = 2` (accepts v1 and v2 on load).
   - **Bidirectional Shop Economy**:
     - `func get_sell_price(entry_type: String, entry_id: String) -> int`
     - `func get_sellable_entries(filter_cat: String = "all") -> Array[Dictionary]` (`filter_cat`: `"all"|"equipment"|"item"|"gem"|"material"`; computes `sellable_qty` excluding equipped gear, socketed gems, and `key` items)
     - `func sell_entry(entry_type: String, entry_id: String, qty: int = 1) -> Dictionary`
     - `func sell_all_surplus_loot() -> Dictionary` (sells extra unequipped common/uncommon duplicates & surplus common materials safely, returns `{ "ok", "sold_count", "gold_earned" }`)
     - `func set_quick_item_slot(slot_idx: int, item_id: String) -> bool`
     - `func get_all_recipes() -> Array[Dictionary]`
   - **Persistent Quest State Machine**:
     - `func get_quest_def(qid: String) -> Dictionary`
     - `func get_quest_status(qid: String) -> String` (`"available"|"active"|"ready"|"completed"`)
     - `func get_quest_progress(qid: String) -> Dictionary` (rich snapshot with `objectives` array containing `cur`, `target`, `done`, `label_zh`, `waypoint_xz`)
     - `func get_all_quests_grouped() -> Dictionary` (`{"ready": [...], "active": [...], "available": [...], "completed": [...]}`)
     - `func accept_quest(qid: String) -> Dictionary`
     - `func turnin_quest(qid: String) -> Dictionary` (grants gold, bonus_exp, items, equips, gems; marks completed; switches tracked quest to next active/ready quest)
     - `func set_tracked_quest(qid: String) -> bool`
     - `func get_tracked_quest_id() -> String`
     - `func get_tracked_quest_snapshot() -> Dictionary`
     - `func notify_quest_event(event_kind: String, key: String = "", amount: int = 1) -> Array[String]` (handles `"gather_any"`, `"gather_kind"`, `"gather_item"`, `"defeat_monster"`, `"defeat_any"`, `"visit_zone"`, `"visit_world_gate"`, `"craft_any"`, `"open_chests"`, `"talk_npc"`; returns list of newly ready quest IDs)
     - `func get_npc_quest_status(npc_id: String) -> Dictionary` (`{"badge": "turnin"|"accept"|"progress"|"none", "quest_id": String, "title_zh": String}`)
     - `func record_gather_stat(kind: String, item_id: String, qty: int) -> void`
     - Overrides `capture_state()` / `apply_state()` / `reset_new_game()` to atomically persist `_quest_states`, `_quest_progress`, `_tracked_quest_id`, and `_gather_stats`.
     - Note: overrides `buy_from_shop` / `craft_alchemy_recipe` / `claim_chest_reward` to automatically fire `notify_quest_event("craft_any", ...)` and `notify_quest_event("open_chests", ...)`!

---

### Group D — Owner: `r39-ui-systems` (`gemini-4-hydrogen-xhigh`)
1. `godot_project/scripts/round39_world_roads/r39_town_services_ui.gd` (`class_name R39TownServicesUI extends R35TownServicesUI`)
   - Adds `SERVICE_META` entries for `"caravan_trader"` (`北郊商队行脚商`) and `"south_bay_stall"` (`南湾渔村海货珍品摊`).
   - Adds **「出售回收」(`sell`)** sub-tab to ALL shop services (`weapon_shop`, `item_shop`, `bakery`, `harbor_market`, `caravan_trader`, `south_bay_stall`) with category filter (`全部/装备/道具/晶石/素材`), single sell (`卖出`), batch sell (`卖×5`), and one-click **「一键清仓杂物」** button calling `R39RPGState.sell_entry` / `sell_all_surplus_loot`.
   - Adds **live stat delta preview + 「购买并装备」** button when buying equipment for the selected hero.
   - Upgrades `"guild_bounties"` tab to drive `R39RPGState`'s persistent quests directly (shows accept / track / turn-in buttons synced 100% with NPC quests & save files!).
   - Displays `source_zh` origin tags on alchemy ingredients & shop items.
2. `godot_project/scripts/round39_world_roads/r39_growth_menu_ui.gd` (`class_name R39GrowthMenuUI extends R35GrowthMenuUI`)
   - Adds **「任务日志」 (`quests`)** tab to the main top tab bar (accessible via `[J]` key or tab click), displaying Ready / Active / Available / Completed quests, objective progress bars, rewards preview, NPC location hint, and **「追踪此任务」** toggle button.
   - Enhances **「行囊道具」 (`items`)** tab with **F1–F4 Quick-Slot Assignment buttons** (`绑 F1 / F2 / F3 / F4`) calling `R39RPGState.set_quick_item_slot(...)`, plus `source_zh` & `sell_price` badges.
3. `godot_project/scripts/round39_world_roads/r39_ui_hud.gd` (`class_name R39UIHud extends R38UIHud`)
   - Signal: `signal open_quest_log_requested`
   - **Dynamic Objective Tracker**: binds to `R39RPGState` (`tracked_quest_changed`, `quest_updated`), updates top-left objective pill dynamically (`[主线] 四方通途的序章 · 采集 1/2`), clickable to open `[J]` Quest Log.
   - **Expanded Minimap (East / West / North World Roads + South Bay)**:
     - Adds minimap domains for East Royal Road (`x >= 96.0`) and West Forest Avenue (`x <= -96.0`), plus updates Town minimap background to render **green mainland on East/North/West and emerald sea ONLY on South (`+32..+148 deg`)** with 3 wide cobble highways radiating E/N/W!
     - Renders **Golden Quest Waypoint Star** (with directional edge indicator when target is outside current minimap radius) and **Light-Green Gather Node Diamonds** via `set_gather_markers(markers)` & `set_quest_waypoint(pos, label)`.
   - Adds `[J] 任务` quick button to bottom exploration toolbar and zone banner names for East Royal Road, East World Gate, West Emerald Forest Avenue, West World Gate, North Royal Road, North Triumphal World Gate.
4. `godot_project/scripts/round39_world_roads/r39_quest_npc_markers.gd` (`class_name R39QuestNpcMarkers extends Node3D`)
   - API:
     - `func setup(root: Node3D, rpg_state: Node) -> void`
     - `func sync_from_interaction_mgr(interaction_mgr: Node) -> int` — scans `interaction_mgr.npc_records` (or `npcs` array — inspect exact property name in `r26_interaction_manager.gd`), attaches floating crisp 3D billboard quest badges (`!` Gold for `"accept"`, `?` Gold for `"turnin"`, `?` Silver-White for `"progress"`, hidden for `"none"`) above NPC heads (`y + 2.25m`, `cast_shadow = OFF`, `gi_mode = DISABLED`, subtle sine bob).
     - `func refresh_all_markers() -> Dictionary` (returns `{ "accept": int, "turnin": int, "progress": int, "total_npcs": int }`)
     - `func step_animations(dt: float, elapsed: float) -> void`

---

## 2. Scene Assembly & Verification (Coordinator)
- `godot_project/scripts/round39_world_roads/r39_windbell_city_scene.gd` & `godot_project/scenes/round39_world_roads/r39_windbell_city.tscn`
- `godot_project/scripts/round39_world_roads/r39_headless_verify.gd`
- `tools/round39/run_r39_gate_and_boards.py`
- `启动第三十九轮通世大路与完整RPG系统.bat` (strictly ASCII + Windows CRLF)
