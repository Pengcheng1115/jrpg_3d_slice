# Round 34 Aren Eye Fix, 0m Harbor Arcade Grand Bazaar, Cross-Sea Bridge & North Outskirts Ecosystem Contract

> **Single Source of Truth** for all R34 Swarm workers.
> **HARD RULE**: NEVER edit ANY R25–R33 file or launcher! All R34 code/assets live strictly under:
> - `godot_project/data/round34/`
> - `godot_project/assets/round34_harbor_outskirts/`
> - `godot_project/shaders/round34_harbor_outskirts/`
> - `godot_project/scripts/round34_harbor_outskirts/`
> - `godot_project/scenes/round34_harbor_outskirts/`
> - `tools/round34/`
> - `deliverables/round34/`

---

## 0. Non-Negotiable Architecture & Quality Laws

1. **Aren Eye Spacing Precision Fix (`AREN_EYE_R34`)**:
   - In R32 `aren_sheet.png`, Row 0 (Front) had 3px eyes at `x=42..44` & `x=51..53` -> `6px` inner gap (2.0x eye width, visibly wide-set).
   - R34 shifts Aren's Row 0 eyes inward by `1px` each (`left = x43..45`, `right = x50..52`, inner gap = **`4px`**, pupil center distance = **`7px`**, matching Lina's 4px gap!).
   - Adjust outer lash corner (`E` at `x42`, `x53`), warm cheek blush, catchlights, and skin shading cleanly across all 6 Row 0 frames while keeping head/shoulder silhouette 100% locked across frames and keeping Rows 1/2/3 intact.
   - Output to `res://assets/round34_harbor_outskirts/sprites/chars/aren_sheet.png` (Mip-0, `576x384`, 96x96 cells).

2. **3 Crisp HD-2D Pixel Field Monster Sprite Sheets (`576x384`, 4 rows x 6 cols, 96x96 cells, Mip-0)**:
   - Generated deterministically by `tools/round34/build_r34_sprites.py` with warm sel-out borders matching Aren/Lina/Mia/NPC palette:
     - `mon_slime_sheet.png`: **草原绿芽史莱姆** (round translucent emerald slime + upright leaf sprout on crown + bright highlights + expressive eyes; Row 0 Front, Row 1 Back, Row 2 Right, Row 3 Left; 6 cols: idle0, idle1, hop1, pass1, hop2, pass2).
     - `mon_wolf_sheet.png`: **晨风灰鬃野狼** (sleek four-legged silver-grey wolf, cream neck ruff, amber eyes, pointed ears, bushy tail; clear 4-dir prowl/trot cycle).
     - `mon_skeleton_sheet.png`: **古遗迹哨兵骷髅** (clear ivory skull with hollow dark eye sockets & jaw, exposed ribcage, tattered slate-blue cape, iron shortsword & buckler; 4-dir patrol march).
   - Output to `res://assets/round34_harbor_outskirts/sprites/chars/{mon_slime,mon_wolf,mon_skeleton}_sheet.png` + 4x comparison QA sheet `deliverables/round34/qa/r34_aren_and_monsters_sheet.png`.

3. **0m Harbor Arcade Grand Bazaar (`HARBOR_MARKET_R34`)**:
   - Built on existing `0m` Harbor Quay (`r = 92.0..112.0m`, `+32..+148 deg`) with **ZERO overlap** with:
     - `HarborStair_E` (`+40.5..+47.5 deg, r=88..104m`),
     - `Harbor_WaterwheelFishMarket` (`+56..+65 deg, r=96..106m`),
     - `HarborStair_S` (`+92.2..+99.8 deg, r=85.5..101.5m`),
     - `Bridge_HarborLagoon` (`pts` along `r=101.9..107.0m`, `ang=+65.7..+116.8 deg`, half-width `1.8m` + Gazebo at `(0, 1.2, 104.5)` `r=3.45m` + piers),
     - `CargoPier_East/Center/West` mouths (`+72.6..+77.4`, `+93.4..+98.6`, `+111.6..+116.4 deg`),
     - `HarborLighthouse` (`(-54, 0, 86)` & `parkour_harbor_lighthouse` at `x=-47..-57, z=77..82`).
   - **Cliffside Stone-Timber Arcade (`r = 92.5..95.4m`, depth `2.9m`, clear of `91.55m` cliff & pilasters)**:
     - **East Wing** (`7` vaulted arcade booths at `ang = 50.2, 54.0, 67.8, 72.6, 77.4, 82.2, 87.0 deg`): stone piers, dark timber crossbeams, pitched colored awnings, hanging brass lanterns, oak shop counters, rich 3D goods (spice sacks, fish trays, honey breads, rolled silk bolts, ceramics, herbs, nautical compasses).
     - **West Wing** (`4` vaulted arcade booths at `ang = 103.5, 107.8, 112.1, 116.0 deg`): maritime ropes & charts, harbor forge/anchor repair, windbell & lantern curios, harbor skewer hearth stall.
   - **Seaside Promenade Stalls (`5` booths at `r = 106.8..109.0m` strictly clear of piers & lagoon bridge)**:
     - `51.8 deg (r=107.4)`, `69.2 deg (r=108.8)`, `82.6 deg (r=108.8)`, `104.8 deg (r=109.0)`, `127.8 deg (r=106.8)`.
   - **Promenade Clearance Law**: Unobstructed walking avenue `>= 4.6m` wide between cliffside arcade (`r=95.4m`) and lagoon bridge/seaside stalls; `>= 1.2m` around every stall; zero `<0.9m` pinch traps; all solid props grounded at `y=0.0` (`0 SF`) and collided (`0 COL2`), `>= 0.03m` separation (`0 ZF2`).
   - **Overhead Market Gates & Garlands**: 2 timber market entrance arches (`ang = 48.2 deg` & `ang = 118.4 deg`, spanning `r=93.2..100.2m`, clearance `>= 3.8m` overhead) + festive overhead pennant lines & warm hanging lanterns (`<= 8` extra OmniLights, `shadow_enabled = false`, distance-culled).
   - **Lively Harbor NPCs (6) + 2 Shop Anchors + 1 Harbor Awning Parkour Route + 2 New Treasure Chests + South Harbor Sea-Voyage Reserved Exit**:
     - Sea-voyage reserved exit at `CargoPier_Center` tip (`[-12.9, 0.0, 123.3]`) with Captain Vance NPC & Harbor Route Signpost (`[E] 乘「晨风号」扬帆出海（预留远航切图出口）`).

4. **Open North Gate + Cross-Sea 4-Arch Stone Bridge + North Outskirts Box-Garden Ecosystem (`OUTSKIRTS_BRIDGE_MON_R34`)**:
   - **Open North Gate**: `R34TieredTerrainBuilder` overrides `_build_north_twin_gatehouse` so the twin heavy iron-strapped oak gate doors swing wide open `74°`, clearing a `>= 5.4m`-wide walkable gate arch at `(0, 9.0, -89.5)`!
   - **Cross-Sea 4-Arch Stone Bridge (`z = -91.5 -> -153.8m`, `x = -4.0..+4.0m`, width `8.0m`)**:
     - Smooth arched deck rising from `Y = 9.025m` at both ends to `Y = 9.85m` at mid-span `z = -122.65m` (max slope `< 2.8°`, `LAYER_WALKABLE`, continuous segments with `0` gaps and `0 ZF2`).
     - 4 stone seabed piers (`z = -104, -116.5, -129, -141.5m`) reaching down to `Y = -4.25m` (strictly grounded below seabed `-4.0m`, `0 SF`), 3D arch ribs/spandrels, `1.08m` stone parapet walls (`LAYER_SOLID | LAYER_GUARDRAIL`), 8 lamp-pillars + crimson-gold banners + North Bridge Guardhouse Checkpoint.
   - **North Outskirts Sculpted 5-Zone Ecosystem (`x = -88..+88m, z = -153.5..-290.0m`, grounded down to `Y = -4.25m` with coastal rocky cliffs along the southern shoreline)**:
     - **Zone 1 — Bridgehead Caravan Waystation (`x=-30..+30, z=-153.5..-192, Y=+9.0m`)**: `6.4m` cobble highway (`Y=9.025m`) + East Caravan Camp (3D covered merchant wagon, 2 canvas tents, crackling campfire, log benches, crates) + West Wayfarer Shelter & Town Signboard + 2 NPCs.
     - **Zone 2 — West Golden Wheat Terraces & Countryside Windmill (`x=-86..-24, z=-162..-248, Y=+9.0 -> +10.8 -> +12.2m`)**: 3 wide agricultural terraces joined by `>= 5.2m`-wide gentle ramps (`slope <= 13°`), `~3,200` chunked 3D swaying golden wheat stalks (`MultiMeshInstance3D`, `cast_shadow = OFF`), oak rail fences, hay bales, Countryside Stone Windmill (`(-58, 10.8, -208)`) with spinning 4-sail rotor, farmer NPC, 1 chest.
     - **Zone 3 — East Birch-Pine Brook Woods, Timber Bridge & Cliff Panorama Overlook (`x=+24..+86, z=-158..-252, Y=+9.0m` & overlook `+10.6m`)**: Emerald mountain brook (`Y=+7.9m`) running from northern hillside spring rock `(+64, 11.6, -242)` to coastal cliff cascade `(+56, -0.7, -154)`, walkable arched timber footbridge (`(+52, 9.0, -196)`), 22+ well-spaced R28 3D pines/oaks, `~2,800` chunked 3D meadow grass & wildflower tufts, cantilevered **Cliff Panorama Overlook (`(+58, 10.6, -158)`)** with brass spyglass & interactive plaque looking straight south across the Cross-Sea Bridge to Windbell City!
     - **Zone 4 — North Ancient Wind-Carved Ruins (`x=-34..+34, z=-236..-276, Y=+12.0m`, reached by wide stone steps `z=-222..-236`)**: Weathered stone terrace, fluted broken columns, stone ruin archway, glowing cyan-gold Rune Obelisk (`[E]` lore inscription), cliff vines, 1 Ancient Ruin Chest!
     - **Zone 5 — North Pass Reserved World-Exit (`x=-18..+18, z=-276..-290, Y=+12.5m`, joined by short ramp)**: Twin canyon cliffs, weathered stone boundary pillars, timber frontier archway & world signpost at `(0, 12.5, -284)` (`[E] 晨风北方山口 · 通往远方大陆（预留切图出口）`), plus continuous rock/fence perimeter guardrails so player can NEVER fall into the sea or void!
   - **Outskirts Horizon Cleanup (`R34LightingRig`)**: Moves northern `OuterRollingHill` backdrops (`214..326 deg`) out to `r = 345..395m` so ZERO decorative hills clip into the playable North Outskirts!

5. **9 Patrolling HD-2D Field Monsters (`R34OutskirtsMonsterManager`)**:
   - 4 groups outside the safe bridgehead camp (`z <= -184m`):
     - `slime_west_1..3` (West Wheat Verge, Lv.2 草原绿芽史莱姆)
     - `wolf_east_1..2` (East Brook Woods, Lv.4 晨风灰鬃野狼)
     - `slime_terrace_1..2` (NW High Terrace Trail, Lv.3 草原绿芽史莱姆)
     - `skeleton_ruin_1..2` (North Ancient Ruins Ring, Lv.6 古遗迹哨兵骷髅)
   - Patrol waypoints, smooth 4-dir animation, terrain-snapped Y, floating `!` (alert/chase within `8.5m`, leash at `13.5m`) & `?` (returning) badges, non-blocking interactive encounter (`[E]` or close proximity `<= 1.65m` with `4.0s` cooldown + gentle recoil) routed through standard hook `trigger_outskirts_encounter(monster_id: String) -> Dictionary` so turn-based combat can plug in cleanly later!
   - Monsters NEVER collide-trap the player (use soft separation / non-blocking trigger, NEVER added to `LAYER_SOLID`).

6. **Locked Red Lines & Performance Budget**:
   - Preserve ALL R33 guarantees: Morris (`[1,0,2,1]`) & Mia (`[1,0,2,3]`) exact 8 Chinese lines, all 7 buildings / 15 seamless floors / 3C dual camera (`[I]`/`[V]`), `[U]` unstuck, all 15 original chests + 5 new chests (`20` total), all 5 original bridges + North Cross-Sea Bridge (`6` total), `ZF2 = 0`, `COL2 = 0`, `SF = 0`, `DM = 0`, `NBV = 0`.
   - 1080p RTX 3060 performance gate (covering BOTH town AND bridge + outskirts): `avg_fps >= 60`, `1% Low >= 55` (target `>= 60`), `spikes_over_33ms == 0`.
   - Dynamic distance visibility culling: Outskirts 3D grass/wheat chunks & lights auto-hide when player is deep in town (`z > -30m`); indoor lights remain culled when outside.

---

## 1. Exact Module Interfaces

### A. `r34_materials.gd` (`class_name R34Materials extends R33Materials`) & `r34_lighting_rig.gd` (`class_name R34LightingRig extends R30LightingRig`) — owner: `r34-sprites-mats`
- `const R34_CHARS_DIR: String = "res://assets/round34_harbor_outskirts/sprites/chars"`
- `const SHADER_R34_WHEAT_BLADES: String = "res://shaders/round34_harbor_outskirts/r34_wheat_blades_3d.gdshader"`
- `R34Materials.get_char_sheet_texture(char_key: String) -> Texture2D`: checks `R34_CHARS_DIR + "/" + char_key + "_sheet.png"` first (`want_mipmaps = false`), then falls back to `super.get_char_sheet_texture(char_key)`.
- `R34Materials.get_wheat_blades_3d_mat() -> ShaderMaterial`: golden swaying 3D wheat blades material (`cull_disabled`, wind sway, root-to-tip warm gold shading, smooth alpha distance fade `36..62m`, zero fragment tex sampling).
- `R34LightingRig`: overrides `_build_horizon_backdrop` (or repositions `OuterRollingHill_*` whose `z < -120` & `abs(x) < 155` in `setup_rig`) to push north hills to `r = 355..405m`, and sets `fog_depth_begin = 190.0`, `fog_depth_end = 780.0`.

### B. `r34_harbor_market_builder.gd` (`class_name R34HarborMarketBuilder extends Node`) — owner: `r34-harbor-market`
- `func setup(world_root: Node3D, mats: R33Materials, contract: Dictionary) -> void`
- `func build_all() -> void`
- `func step_animations(dt: float, elapsed: float) -> void`
- `func get_npc_anchors() -> Array[Dictionary]`
- `func get_shop_anchors() -> Array[Dictionary]`
- `func get_interact_anchors() -> Array[Dictionary]`
- `func get_audit_items() -> Array[Dictionary]`
- `func get_treasure_chests() -> Array[Dictionary]` (same schema as R32 chests: `id`, `name_zh`, `pos`, `gold`, `item`, `lid_node`, `glow_node`, `opened`, `root_node` so scene unifies all 20 chests seamlessly!)
- `func open_treasure_chest(cid: String) -> Dictionary` & `func force_open_instant(cid: String) -> void`
- `func get_harbor_market_stats() -> Dictionary` (`cliff_arcade_booths`, `seaside_stalls`, `gate_arches`, `market_npcs`, `market_chests`, `has_sea_voyage_exit`, `min_promenade_width_m`)
- `func get_market_lights() -> Array[OmniLight3D]`

### C. `r34_tiered_terrain_builder.gd` (`class_name R34TieredTerrainBuilder extends R33TieredTerrainBuilder`) & `r34_outskirts_builder.gd` (`class_name R34OutskirtsBuilder extends Node`) — owner: `r34-outskirts-world`
- `R34TieredTerrainBuilder`:
  - Overrides `_build_north_twin_gatehouse(parent: Node3D) -> void`: keeps identical twin towers/piers/lintel/battlements/windbell, but replaces closed `NorthGate3DDoor` with two solid 3D oak-and-iron gate leaves swung wide open `74°` against the inner cheeks (zero collider blocking `x = -2.7..+2.7, z = -92..-87`!), and updates `guard_rain` dialogue to mention the newly opened North Sea Bridge & Outskirts.
- `R34OutskirtsBuilder`:
  - `func setup(world_root: Node3D, mats: R34Materials, contract: Dictionary) -> void`
  - `func build_all() -> void`
  - `func step_animations(dt: float, elapsed: float) -> void` (rotates countryside windmill blades, animates brook water & campfire flicker!)
  - `func update_distance_culling(player_pos: Vector3) -> void` (hides outskirts 3D grass/wheat MultiMesh chunks when `player_pos.z > -35.0` for zero town-side GPU cost!)
  - `func sample_ground_y(x: float, z: float) -> float` (analytic ground Y lookup for monsters/props on any outskirts terrace/ramp/bridge!)
  - `func get_npc_anchors() -> Array[Dictionary]`
  - `func get_shop_anchors() -> Array[Dictionary]`
  - `func get_interact_anchors() -> Array[Dictionary]` (includes Vista Overlook plaque, Rune Obelisk, and **North Pass Reserved World-Exit**!)
  - `func get_audit_items() -> Array[Dictionary]`
  - `func get_treasure_chests() -> Array[Dictionary]` (3 outskirts chests: Wheat Mill Terrace, East Brook Clearing, North Ancient Ruins!)
  - `func open_treasure_chest(cid: String) -> Dictionary` & `func force_open_instant(cid: String) -> void`
  - `func get_outskirts_stats() -> Dictionary` (`bridge_length_m`, `bridge_piers`, `wheat_tufts`, `grass_tufts`, `trees`, `outskirts_npcs`, `outskirts_chests`, `has_north_pass_exit`, `zones_built`)
  - `func get_outskirts_lights() -> Array[OmniLight3D]`

### D. `r34_outskirts_monster_manager.gd` (`class_name R34OutskirtsMonsterManager extends Node`) — owner: `r34-monster-ecology`
- `signal encounter_triggered(info: Dictionary)`
- `func setup(actors_root: Node3D, mats: R34Materials, player_ctrl: Node, outskirts_builder: Node, ui_hud: Node) -> void`
- `func step(dt: float, elapsed: float, player_pos: Vector3, modal_busy: bool) -> void`
- `func find_nearest_interactable_monster(player_pos: Vector3, max_dist: float = 3.2) -> Dictionary`
- `func trigger_outskirts_encounter(monster_id: String, reason: String = "interact") -> Dictionary`
- `func get_monster_markers() -> Array[Dictionary]` (`[{id, name_zh, kind, pos, state}]` for minimap!)
- `func get_monster_diagnostics() -> Dictionary` (`total_monsters`, `kinds`, `alert_count`, `encounter_count`, `active_states`, `positions`)

### E. `r34_player_controller.gd` (`class_name R34PlayerController extends R33PlayerController`) & `r34_ui_hud.gd` (`class_name R34UIHud extends R33UIHud`) — owner: `r34-ctrl-hud`
- `R34PlayerController`:
  - Loads `res://data/round34/r34_city_contract.json` (`schema_version == "r34_harbor_outskirts_v1"`).
  - Expands MMB free-pan clamp from `[-118..118]` to `x in [-120..120]`, `z in [-298..128]` (reads `world_bounds` from contract).
  - Supports R34 10 teleport spots (`1..0`) covering town, Harbor Arcade Bazaar, Open North Gate + Sea Bridge, Outskirts Vista Overlook, and Ancient Ruins/Pass.
- `R34UIHud`:
  - Loads `res://data/round34/r34_city_contract.json`.
  - Upgrades `_draw_minimap_contents` for **Dual-Domain / Follow Mode**:
    - When `player.z > -105.0`: circular Windbell City map + golden Harbor Arcade Bazaar arc (`0m`) + North Sea Bridge stub at north edge.
    - When `player.z <= -105.0`: player-centered/outskirts-framed map rendering the North Sea Bridge, North Gate rim, Cobble Highway, West Wheat Terraces, East Emerald Brook & Wood Bridge, Vista Overlook, Ancient Ruins Ring, North Pass Gate, Outskirts Chests, and pulsing orange-red Monster Blips!
  - Exposes `func set_monster_markers(markers: Array[Dictionary]) -> void`.
  - Dynamic Chinese zone banner for Harbor Market & all 5 North Outskirts zones.

### F. `r34_windbell_city_scene.gd`, `r34_windbell_city.tscn`, `tools/round34/run_r34_gate_and_board.py`, `启动第三十四轮海港市集与北郊.bat` — owner: `r34-scene-qa-board`
- CLI args: `--r34-mode=play | capture_showcase | verify_gate`.
- Integrates `R34Materials`, `R34LightingRig`, `R34TieredTerrainBuilder`, `R34HarborMarketBuilder`, `R34OutskirtsBuilder`, `R33MidInteriorsBuilder`, `R33UpperInteriorsBuilder`, `R34PlayerController`, `R34UIHud`, `R26InteractionManager` (passing all builders so ALL NPCs/shops/interactables work seamlessly!), and `R34OutskirtsMonsterManager`.
- Runs all 17 strict gates (14 inherited R33 gates + `AREN_EYE_R34` + `HARBOR_MARKET_R34` + `OUTSKIRTS_BRIDGE_MON_R34`) -> outputs:
  - `deliverables/round34/real_play_gate_r34.json`
  - `deliverables/round34/r34_perf_curve.png`
  - `deliverables/round34/showcase/01..24.png`
  - `第三十四轮验收展板.png`
  - `第三十四轮主角眼距与重构对比展板.png`
  - `启动第三十四轮海港市集与北郊.bat`
