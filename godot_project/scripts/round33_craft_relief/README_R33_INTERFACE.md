# Round 33 Architectural Relief, 3C Dual Interior Camera, 3D Grass/Brick & Anti-Stuck Interface Contract

> **Single Source of Truth** for all R33 Swarm workers.
> **HARD RULE**: NEVER edit ANY R25–R32 file or launcher! All R33 work lives strictly in `round33_craft_relief/` and `tools/round33/`.

## 0. Non-Negotiable Architecture & Quality Laws
1. **Zero Permanent Stuck Anywhere (All-Layer + Stair Geometry + Companion/NPC Safety)**:
   - `player_body.collision_mask = LAYER_WALKABLE | LAYER_SOLID | LAYER_NPC | LAYER_GUARDRAIL` (NEVER includes `LAYER_COMPANION`).
   - `StairRailsCol` on all interior/exterior staircases MUST NOT overhang the bottom step (length `slope_len - 0.08`, raised bottom clearance); every ground-based interior/exterior staircase MUST have a clean vertical solid under-stair cheek/back enclosure (`LAYER_SOLID`, `0.04m` inset inside treads/ramp) so the player capsule can NEVER wedge into an acute triangle under the sloping `RampCol`.
   - Every stair entry corner gets smooth `CylinderShape3D` newel colliders (`r = 0.14m`); narrow `< 0.90m` dead wall-stair crevices MUST be sealed cleanly or widened to `>= 1.25m`.
   - Runtime watchdog MUST query `LAYER_SOLID | LAYER_GUARDRAIL | LAYER_WALKABLE | LAYER_NPC`; NPC soft-yield prevents doorways/corridors being blocked by NPCs; companion catch-up keeps `>= 0.72m` separation from Aren and never teleports onto `ppos`; `[U]` / `[Backspace]` provides manual emergency unstuck.
2. **All 7 Flagship Buildings Upgraded to True-3D Functional Architectural Craft**:
   - Modeled on `+24m 晨风大圣堂` (`curb_stone` dressed stone craft + tall framed windows + bold structural rhythm), EVERY one of the 7 buildings gets rich, role-authentic 3D exterior relief via `R33BuildingKit.apply_building_facade_craft(bld, mats, facade_style)`.
   - **Cutaway Binding Law**: Every facade piece MUST live under `wall_groups_by_floor[fi][side]` (or `curb_groups[side]` for plinth elements `<= 0.55m`), with `>= 0.03m` Z separation from walls (`0 ZF2`) and colliders for solid ground protrusions `>= 0.30m` (`0 COL2`).
   - **Zero Floating Exterior Stairs Law**: Every 2F exterior balcony, 2F->RF exterior staircase, and rooftop stair landing MUST register in `bld["ext_floor_groups"][floor_idx]` (`0` for 1F->2F, `1` for 2F balcony & 2F->RF stair, `2` or `rooftop_grp` for rooftop landing) so entering 1F in 3A overhead cutaway smoothly fades all upper exterior stairs & balconies to `0.0`!
3. **3C Dual Interior Camera System**:
   - **Default 3A (Refined HD-2D Stage Cutaway)**:
     - Entering any building smoothly pulls camera to `dist = 12.2m` (`7.5..24.0m`), `pitch = -36.0°` (`-64°..-20°`), `FOV = 34.0°`, gently aligns `_cam_yaw_target` to the building's front-facing ideal yaw (`bld_yaw_deg`, cancelled immediately if user drags RMB or presses Q/R), and biases look-at `22%` toward `room_center_world` (max `2.2m`).
     - Cut walls preserve a `0.52m` masonry curb + `0.12m` dark slate/timber cut-section cap on active floor (`1F` or `2F`), interior staircases/columns blocking camera-to-player LOS softly fade (`transparency = 0.58`), and HUD displays a subtle warm peripheral focus vignette (`alpha <= 0.24` at screen edges only, keeping `min_outdoor_border_luma >= 0.22` & `NBV` PASS).
   - **Toggleable 3B (`[I]` hotkey: Auto-3D Real-Wall Interior)**:
     - When `auto_3d_interior` is toggled ON (`KEY_I`), walking into any building automatically transitions to `free_3d` (`dist = 6.2m`, `pitch = -12.0°`, `FOV = 48.0°`, full 4 walls + ceiling + clear glass windows showing real outdoor town), and walking out smoothly returns to `overhead`. Manual `[V]` always works too.
4. **3D Grass & Stone/Brick Relief (1080p >= 60 FPS, Zero Shimmer)**:
   - Seamless de-striped `grass_terrace_wheat.png` + height-packed `*_rough.png` (`R = roughness`, `G = height [0..1]`, `B = cavity_ao [0..1]`) + crisper `*_normal.png` in `res://assets/round33_craft_relief/textures/` (generated deterministically by `tools/round33/build_r33_relief_textures.py`).
   - `R33Materials` upgrades BOTH single-mesh (`r33_world_relief.gdshader`) AND mega-batched `Texture2DArray` shaders to read height from `rough.g` & cavity AO from `rough.b`:
     - Applies 4-step height-based parallax offset (`0.024..0.036`) on masonry/cobble/flagstone/brick with smooth distance fade (`26..52m`) so there is ZERO far shimmer!
     - Delays normal depth fade to `32..64m` (normal strength up to `0.82` at default `24m` camera distance!).
     - Applies dual-scale rotated stochastic blending on grass (detected cleanly via green-dominant or height-channel tag / dedicated layer flag) to eliminate repeating stripes!
   - `R33TieredTerrainBuilder` adds `8,000–11,000` real 3D MultiMesh grass tufts + `1,000+` wildflower clusters (2 draw calls total, `cast_shadow = OFF`, wind sway, root-to-tip lighting, distance fade), 3D irregular road curbstones, and 3D retaining-wall stone pilasters, staggered protruding ashlar blocks, overhanging coping ledges & hanging moss.
5. **Locked Red Lines**:
   - Preserve Morris (`[1,0,2,1]`) & Mia (`[1,0,2,3]`) exact 8 original Chinese lines, all 11 services, all 15 chests, all 5 XC2 bridges, all 4 rooftop gardens, Mip-0 sprites (`door_oak_arched == 0`), `ZF2 = 0`, `COL2 = 0`, `SF = 0`, `G4` 1080p `avg_fps >= 60`, `1% Low >= 55` (target `>= 60`), `spikes_over_33ms == 0`.

---

## 1. Exact Module Interfaces

### A. `r33_materials.gd` (`class_name R33Materials extends R32Materials`, owner: `r33-mats-shaders`)
- `const R33_TEX_DIR: String = "res://assets/round33_craft_relief/textures"`
- `const SHADER_R33_WORLD_RELIEF: String = "res://shaders/round33_craft_relief/r33_world_relief.gdshader"`
- `const SHADER_R33_GRASS_BLADES: String = "res://shaders/round33_craft_relief/r33_grass_blades_3d.gdshader"`
- Overrides `_resolve_world_tex_path(filename: String) -> String`: checks `R33_TEX_DIR + "/" + filename` first, then falls back to `super._resolve_world_tex_path(filename)`.
- Overrides `_ensure_single_world_shaders()` and `_ensure_batch_world_shaders()` so BOTH single and mega-batched world meshes use R33 height-in-roughG parallax + mortar AO + extended normal range (`32..64m`) + stochastic grass anti-tiling!
- NOTE on `r27_hd2d_materials.gd` Texture2DArray compatibility:
  - In `_tex_to_rgba8_image`, `rough_tex` is ALREADY stored as full `RGBA8` (`R=roughness`, `G=height`, `B=cavity_ao`, `A=relief_mask`), so `_sync_texture_arrays()` packs all 4 channels into `rough_arr` automatically with ZERO changes to R27–R32!
  - Convention for `rough_tex` channels in `build_r33_relief_textures.py`:
    - `R`: surface roughness `[0.48..0.98]`
    - `G`: height map `[0..255]` (`128` flat default on legacy textures where `R==G==B`!)
    - `B`: cavity / mortar AO `[0..255]` (`255` = exposed stone top, `95` = deep mortar groove; legacy grayscale rough textures have `G==R`, so shader detects R33-encoded relief via `relief_strength` uniform OR `alpha < 0.99` / dedicated flag!)
    - **EXACT ENCODING CONTRACT** (clean, unambiguous, 100% backward-safe with legacy textures!):
      - For R33 relief textures (`cobble_street`, `plaza_flagstone`, `stone_foundation`, `curb_stone`, `hearth_brick_stone`): `rough_tex` has `A = 200` (`~0.784`) -> shader enables **parallax + mortar AO + high normal depth (`0.82`)**!
      - For R33 de-striped grass texture (`grass_terrace_wheat`): `rough_tex` has `A = 128` (`~0.502`) -> shader enables **dual-scale rotated stochastic anti-tiling + lush macro patch variation** (no stone parallax)!
      - For all legacy textures (`A = 255`): shader uses smooth-pixel + improved normal range (`0.56`, fade `28..58m`) with zero parallax artifacts!
- Exposes:
  - `func get_grass_blades_3d_mat(is_flower: bool = false) -> ShaderMaterial`
  - `func get_cutcap_dark_mat() -> ShaderMaterial` (deep charcoal-slate architectural section cut cap)
  - `func get_r33_shader_info() -> Dictionary` (`{"relief_textures_loaded": int, "parallax_enabled": bool, "grass_stochastic_enabled": bool}`)

### B. `r33_building_kit.gd` (`class_name R33BuildingKit`, owner: `r33-building-kit`)
- Full standalone upgrade of `R32BuildingKit` (keeps ALL existing public static methods & signatures compatible!).
- Constants updated: `WAINSCOT_H = 0.52`, `CUTCAP_H = 0.12`, `DOOR_TRIGGER_DIST = 3.80`, `DOOR_RELEASE_DIST = 4.60`, `DOOR_OPEN_SEC = 0.22`.
- New keys on `bld: Dictionary`:
  - `"ext_floor_groups": Dictionary` (`floor_idx: int -> Node3D` — `0` for ground/1F exterior stairs, `1` for 2F balconies & 2F->RF exterior stairs, `2` for rooftop landings)
  - `"curb_groups_by_floor": Dictionary` (`floor_idx -> {"north","south","east","west": Node3D}` — gives BOTH 1F and 2F crisp `0.52m` + `0.12m` dark cut-section caps!)
  - `"occluder_nodes": Array[Node3D]` (interior staircases & central columns that softly fade to `transparency = 0.58` when between camera & player during 3A cutaway!)
  - `"facade_craft_count": int` (count of 3D architectural relief elements added by `apply_building_facade_craft`)
- Upgraded methods:
  - `static func add_exterior_staircase(bld, mats, sname, bot_local, top_local, width_m = 2.0, steps = 12, step_tex = "stone_foundation", cheek_tex = "timber_beam_dark", attach_floor_idx: int = -99) -> void`
    - Auto-infers `attach_floor_idx`: if `attach_floor_idx == -99`, uses `1` when `bot_local.y >= 3.2` (2F->RF stair) else `0` (1F->2F stair). Parents mesh under `bld["ext_floor_groups"][fi]` so 2F->RF stairs ALWAYS fade to `0.0` when player is inside 1F!
    - Trims `StairRailsCol` (`slope_len - 0.08`, no protruding lower beak!), adds solid vertical under-stair cheek/back collider (`LAYER_SOLID`, `0.04m` inset) for ground stairs, and adds `CylinderShape3D` newel post colliders (`r = 0.14m`) at entry!
  - `static func add_2f_balcony_and_door(bld, mats, side, floor_y, center_s, length_m, depth_m = 2.4, _door_style = "tavern", rail_open_spans = []) -> Node3D`
    - Parents `bal_root` under `bld["ext_floor_groups"][1]` so 2F balconies NEVER float during 1F cutaway!
  - `static func add_interior_staircase(...)`:
    - Trims `StairRailsCol` (`slope_len - 0.08`), adds solid vertical under-stair cheek/back collider (`LAYER_SOLID`, `0.04m` inset so players CANNOT wedge under the ramp!), adds cylindrical entry newel colliders, and appends `stair_root` to `bld["occluder_nodes"]`!
  - `static func apply_building_facade_craft(bld: Dictionary, mats: R30Materials, facade_style: String) -> int`
    - Builds rich role-specific 3D exterior architectural elements parented to `wall_groups_by_floor[fi][side]` and `curb_groups[side]` (with `>= 0.03m` wall offset, `0 ZF2`, `0 COL2`), returns element count and stores in `bld["facade_craft_count"]`.
    - Supports styles: `"chapel"`, `"guild"`, `"mayor"`, `"tavern"`, `"smithy"`, `"alchemy"`, `"bakery"`.
  - `static func seal_wall_stair_crevice(bld: Dictionary, mats: R30Materials, cname: String, local_center: Vector3, size: Vector3, tex_key: String = "stone_foundation", attach_floor_idx: int = 0) -> void`
    - Cleanly fills `< 0.90m` wall-stair dead crevices with visual masonry/timber plinth + `LAYER_SOLID` collider so player can never squeeze into a pinch trap!
  - `static func update_building_state(bld, cam_mode, player_pos, party_pts, cam_pos, dt) -> Dictionary`:
    - Fades `ext_floor_groups[fi]` to `0.0` whenever `do_overhead_cut and fi > cur_idx` (and fades `rooftop_grp` to `0.0`).
    - Smoothly fades `occluder_nodes` that intersect the 2D camera-to-player LOS corridor (`transparency = 0.58`, restored to `0.0` when clear).
    - Also returns `"yaw_deg": float(bld["yaw_deg"])`, `"room_center_world": Vector3`, `"floating_ext_stairs_hidden": bool`.

### C. `r33_mid_interiors_builder.gd` & `r33_upper_interiors_builder.gd` (owner: `r33-interiors-all`)
- `class_name R33MidInteriorsBuilder` / `class_name R33UpperInteriorsBuilder`.
- Uses `R33BuildingKit` (`const Kit = preload("res://scripts/round33_craft_relief/r33_building_kit.gd")`).
- Supports `lower_wall_tex` on 1F vs `wall_tex` on 2F (passed via `cfg["lower_wall_tex"]` in `build_in_place_building`) so `guild_hall`, `mayor_manor`, `grand_tavern`, `alchemy_atelier`, `mia_bakery` all get masonry ground floors!
- Calls `Kit.apply_building_facade_craft(bld, _mats, facade_style)` on all 7 buildings!
- Parents rooftop stair landings (`AtelierRooftopLanding`, `GuildRooftopLanding`, `ManorRooftopLanding`, etc.) into `bld["rooftop_grp"]` (or `bld["ext_floor_groups"][1]`) so ZERO exterior landings float during 1F cutaway!
- Seals every `< 0.90m` wall-stair crevice via `Kit.seal_wall_stair_crevice(...)` across all 7 buildings (`alchemy_atelier`, `guild_hall`, `mayor_manor`, `mia_bakery`, `grand_tavern`, `hawk_smithy`)!

### D. `r33_tiered_terrain_builder.gd` (`class_name R33TieredTerrainBuilder extends R32TieredTerrainBuilder`, owner: `r33-terrain-relief`)
- Calls `super.build(world_root, mats, contract)` then builds:
  1. `_build_r33_3d_grass_meadows()` -> 2 `MultiMeshInstance3D` nodes (`R33_GrassBlades3D_MMI`, `R33_Wildflowers3D_MMI`, `cast_shadow = OFF`, `gi_mode = STATIC`, `mark_no_batch`, `physics_interpolation_mode = OFF`), `>= 8,500` grass tufts + `>= 1,000` wildflower tufts strictly on grass sectors & rooftop garden turf beds (with exact radial/building/road/stair/fountain exclusion -> `0` clipping on roads/interiors!).
  2. `_build_r33_road_curbs()` -> staggered 3D low curbstones along grass-to-cobble and grass-to-flagstone edges (`LAYER_WALKABLE` or `h <= 0.08m` non-snag visual trim).
  3. `_build_r33_retaining_wall_relief()` -> 3D stepped stone pilasters (`LAYER_SOLID` collided), staggered protruding ashlar blocks (`0.12m` proud, `>= 0.03m` clear of wall seams), overhanging 3D coping ledges, hanging moss vines on retaining walls, plus outer-wall canal sluice arch at 7–8 o'clock!
- Exposes `func get_r33_relief_stats() -> Dictionary`.

### E. `r33_player_controller.gd` & `r33_ui_hud.gd` (owner: `r33-camera-antistuck-hud`)
- `R33PlayerController extends R32PlayerController`:
  - `set_seamless_building_state(bid: String, floor_idx: int, floor_label: String, is_inside: bool, bld_yaw_deg: float = NAN, room_center_world: Vector3 = Vector3.ZERO) -> void`
  - `set_auto_3d_interior(enabled: bool) -> void`, `is_auto_3d_interior() -> bool`, `toggle_auto_3d_interior() -> void` (`KEY_I`)
  - `trigger_manual_unstuck() -> bool` (`KEY_U` / `KEY_BACKSPACE`)
  - `get_antistuck_diagnostics() -> Dictionary` (`watchdog_slides`, `auto_recoveries`, `manual_unstucks`, `npc_yields`, `companion_min_sep_m`, `auto_3d_interior`, `indoor_align_active`)
  - All-layer watchdog (`LAYER_SOLID | LAYER_GUARDRAIL | LAYER_WALKABLE | LAYER_NPC`), NPC soft-yield, anti-clump companion ring catch-up (`>= 0.72m`), 3A stage zoom (`12.2m`, `-36°`, gentle yaw align + 22% room-center bias) + 3B auto-3D toggle!
- `R33UIHud extends R32UIHud`:
  - `set_indoor_focus_vignette(strength: float) -> void` (warm radial edge vignette, `max_edge_alpha <= 0.24`, zero center darkening)
  - `set_auto_3d_interior_badge(enabled: bool) -> void`
  - Updated `[H]` Help rows including `[I] 进门自动3D` and `[U] 脱离卡点`.

### F. `r33_windbell_city_scene.gd`, `r33_windbell_city.tscn`, `tools/round33/run_r33_gate_and_board.py`, `启动第三十三轮立体晨风镇.bat` (owner: `r33-scene-qa-board`)
- CLI args: `--r33-mode=play | capture_showcase | verify_gate`.
- Runs all 14 strict gates (`G1`, `G2`, `G3`, `XC2`, `ANTI`, `ANTI_R33`, `FACADE_CUT_R33`, `TERRAIN_R33`, `ZF2`, `COL2`, `SF`, `DM`, `NBV`, `G4`) -> outputs `deliverables/round33/real_play_gate_r33.json`, `r33_perf_curve.png`, `showcase/01..20.png`, `第三十三轮验收展板.png`, `第三十三轮重构前后对比展板.png`.
