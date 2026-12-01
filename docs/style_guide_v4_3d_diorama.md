# Windbell Hamlet (晨风镇物语) — Style & Technical Pipeline Guide v4.0

> Version v4.0 (Round 9 Full-3D Prologue Diorama Spec)
> Scope: Full stylized 3D diorama Morningwind Town (`MorningwindTown3DBuilder` + `ff9_cloud_sky.gdshader`), single smooth-follow 3D camera (`yaw = 0 deg`, `0` hard cuts, `0` direction-latch snaps), live `[V]` / HUD Look-Dev toggle (`1A 暖阳卡通` default vs `1B 微缩箱庭`), 60Hz -> RenderFPS sub-frame character interpolation + contact shadow discs, full collision/camera/visual-clarity upgrades across `D1 Old Mill` (`Zones 1-3`) and `Battle Arenas` (`Grassland` + `Boss Mill Gear Arena`), preserved `v3_*_ai.glb` character/monster pipeline, Scheme A UI (`windbell_parchment_theme.tres`), and automated `--verify-3d-scenes` + 1080p `>= 60 FPS` gates.

---

## 1. Engine, Render Target & Architecture Shift (v3.0 -> v4.0)

- **Engine & Renderer**: `Godot 4.7.2.stable` (`Forward+`, `ACES` tone mapper, SSAO, Glow, depth/volumetric fog, `4x MSAA + FXAA`).
- **Performance Floor**: `>= 60 FPS` sustained at `1920 x 1080` on Windows NVIDIA GeForce RTX 3060 Laptop GPU (16GB RAM) across Town, Dungeon, and Battle scenes (verified `min_1080p_fps = 108.4 FPS` in `--benchmark`, `town_3d_fps min = 133.1 / avg = 207.1 FPS`, `d1_old_mill_fps min = 122.0 / avg = 266.1 FPS`, `boss_battle_combat_fps min = 92.9 FPS`).
- **Why v4.0 Replaced 2D `SCREEN_UV` Town Projection**:
  - Round 8 live playtesting exposed inherent limitations of the 7-camera 2D `SCREEN_UV` projected town: baked 2D building edges could not provide real per-pixel depth occlusion against moving 3D characters (`穿模`), 7 discrete camera zones triggered abrupt hard cuts and direction-latch snaps (`视角抖动`), and uninterpolated 60Hz `CharacterBody3D` positions stepped visibly on high-refresh displays.
  - v4.0 upgrades Morningwind Town (`res://scenes/town_ff9_plaza.tscn`) to a **100% real-time stylized 3D diorama** with true 3D depth testing, physical obstacle colliders, sub-frame visual interpolation, and a single smooth-follow 3D camera, while keeping `ZONE_LABELS` (`cam_01_plaza_main` .. `cam_07_windmill_terrace_ne`) strictly as regional placard triggers.

---

## 2. Full-3D Morningwind Town Diorama (`morningwind_town_3d_builder.gd` + `ff9_plaza_controller.gd`)

### 2.1 Landmarks, Geometry & Collision Discipline
- **CC0 3D Library (`res://assets/kaykit_library/*`)**: Built from self-contained CC0 1.0 `.glb` assets (`docs/free_packs_manifest.md`: 36 free KayKit & Tiny Treats packs -> `602` curated `.glb` files, `0` broken URIs):
  - **Central Plaza**: `park_fountain.glb` surrounded by a 2-step sandstone curb, animated water shader, and central Brass Windbell spire.
  - **East Bakery**: `building_market_yellow.glb` at `(11.4, 0.0, 4.6)` paired with `bakery_counter_table.glb` and nested pastry/bread baskets.
  - **Southwest Tavern & Northwest Blacksmith**: `building_tavern_red.glb` courtyard and `building_blacksmith_blue.glb` forge alley.
  - **Northeast Windmill Terrace & Mayor Manor**: `building_home_A_blue.glb` Mayor Manor, `building_windmill_red.glb` (`scale = 3.55` at `(14.4, 0.60, -13.4)`) with forward-facing rotating 4-sail `WindmillBlades`, and a low scenic NE overlook balustrade preserving clear sightlines.
  - **North Gate (`y = 0.60 m` Terrace)**: `mod_stone_wall_door.glb` flanked by separated gate pillars, wall torches (`+-3.30 m`), and wind banners (`+-4.25 m`).
  - **Elevation & Outer Horizon**: 3 textured stone stairways equipped with smooth `ConvexPolygonShape3D` collision ramps (`0.0 m <-> 0.60 m`), `TerrainBuilder` surrounding terrain, trimmed `GrassFieldManager` outer hills, and `ff9_cloud_sky.gdshader`.
- **Zero-Clipping & Grounding Audit (`--verify-3d-scenes`)**:
  - `83` ground units audited -> `floating_props = 0`.
  - `43` solid mesh units audited against `57` obstacle colliders -> `uncollided_solid_props = 0`.
  - `30 / 30` navigation waypoints reached cleanly (`north_gate_final_y = 0.601 m`), with NPC safe-distance step-back (`DIALOGUE_MIN_DIST = 1.22 m`, `DIALOGUE_SAFE_DIST = 1.38 m`) verified on Morris (`1.031 m -> 1.336 m`) and Mia (`1.609 m -> 1.445 m`).

### 2.2 Single Smooth-Follow 3D Camera & Sub-Frame Motion Smoothness
- **Camera Tracking (`ff9_plaza_controller.gd`)**:
  - Single continuous `Camera3D` locked to `yaw = 0 deg` (`camera_hard_cuts = 0`, `direction_latch_snaps = 0` across `5,174` sampled Town frames; `max_frame_pos_delta_m = 0.114 m`, `max_frame_ang_delta_deg = 0.189 deg`).
  - Exponential damping (`CAM_DAMP_SPEED = 8.5`, `CAM_PRESET_LERP_SPEED = 5.8`) tracking `TownPlayer.get_smooth_position() + focus_offset`, guarded by a PhysicsRay sightline check so foreground roofs/trees never block the player.
- **Sub-Frame Visual Interpolation (`town_player.gd` + `material_stylizer.gd`)**:
  - `TownPlayer._visual_root` decouples render transforms from 60Hz `CharacterBody3D` ticks via `Engine.get_physics_interpolation_fraction()`, eliminating high-refresh micro-stutter.
  - `set_active_camera(..., allow_latch = false)` explicitly clears `_latch_active = false` so fixed-yaw cameras never hold stale movement latches.
  - `MaterialStylizer.attach_contact_shadow_disc()` grounds player, companions, and NPCs (`radius = 0.44 m`, `alpha = 0.36`), while `MaterialStylizer` provides dedicated `"ground"` / `"stone_floor"` (0-outline), `"building"`, `"town_bg"`, and `"prop"` shader presets.
  - Town NPCs use `_apply_relaxed_npc_idle()` to avoid stiff T-pose arms during plaza exploration and overhead bubble dialogues.

### 2.3 Live Toggleable Look-Dev Presets (`[V]` Key / Top-Right HUD Button)
Players and reviewers can toggle live in-game (`[V]` or HUD button, zero scene reload) between two calibrated 3D Look-Dev styles (`LOOKDEV_PRESETS` in `ff9_plaza_controller.gd`):

| Preset ID | UI Label | Pitch / Dist / FOV | Sun Color & Energy | Sky & Fog | DoF |
|---|---|---|---|---|---|
| `1a_sunlit_cel` (Default) | `1A 暖阳卡通` | `-21.5 deg` / `11.4 m` / `41.0 deg` | `#FFE8C2`, energy `1.08`, rot `(-46, 32, 0)` | Clear azure sky (`#2878B0 -> #BBE3E8`), fog `#D6EEF9`, glow `0.24` | Off (`false`) |
| `1b_tiltshift_diorama` | `1B 微缩箱庭` | `-27.5 deg` / `13.2 m` / `31.5 deg` | `#FFB668`, energy `1.22`, rot `(-32, 44, 0)` | Golden-hour sky (`#2B4870 -> #F2B87E`), fog `#F4CFA4`, glow `0.40` | Tilt-Shift DoF (`true`, blur `0.14`) |

---

## 3. D1 Old Mill Dungeon & 3D Battle Arenas

### 3.1 D1 Old Mill (`d1_old_mill_controller.gd`, `P0_S04`–`P0_S06`)
- **Solid Prop Colliders**: AABB static colliders cover all solid floor props (`17` floor props audited -> `uncollided_solid_props = 0`) plus `OrpheusMuralCollider` and `BossGuardCollider`.
- **Orpheus Mural Diorama (`Zone 1`)**: Positioned at `(-3.95, 0.0, 4.60)` with carved warm sandstone relief, 5 protruding brass organ pipes, and 5 compact diagonal moss clumps clear of adjacent pillar shields (`P0_S04` inspection & moss-scraping choice).
- **Companion Funneling & Zone 3 Camera Smoothness**:
  - `_update_party_follow()` funnels Baron and Lina cleanly through narrow stone doorways with collision sliding (`companion_wall_clips = 0` across `7 / 7` waypoints and `1,944` sampled frames).
  - Zone 3 (`P0_S06` Kai lightning ambush) blends `_cam_focus_cur` smoothly (`zone3_camera_hard_cuts = 0`, `zone3_max_frame_pos_delta_m = 0.020 m`, `zone3_max_frame_ang_delta_deg = 0.084 deg`).

### 3.2 Grassland & Boss Old Mill Gear Battle Arenas (`battle_controller.gd`)
- **Combat Contract Preserved**: Allies remain fixed on the right (`-X` facing), enemies on the left (`+X` facing); all HP/MP/ATK/DEF/SPD stats, skill multipliers, turn-order speed sorting, items, and shared Limit Break remain untouched.
- **Boss Mill Gear Arena (`P0_S05` vs `骸化巡林队长`)**:
  - 3 giant rotating gears are physically anchored via iron axle mounts (`GearAxleMount_1..3`).
  - Wall torches sit at `(+-8.55, 2.65, -8.92)` and `(+-10.90, 2.65, -5.80)` completely clear of rotating gear teeth.
  - All spawned combatants register `radius = 0.90 m` `_grass_exclusions` so grass blades never poke through boots or slime bodies.

---

## 4. Character/Monster Pipeline, UI Theme & Licensing

- **100% v3 AI 3D Characters & Monsters (`res://assets/chars_v3/v3_*_ai.glb`, `res://assets/monsters_v3/v3_*_ai.glb`)**:
  - Humanoids (`aren, lina, baron, morris, mia`, plus Prologue actors) and monsters (`wolf, skeleton_warrior, skeleton_mage, slime`, plus Prologue Boss `ranger_captain`) retain `2048 x 2048` de-lit PBR textures (`--shadow-lift 0.0`), `0.74x` world scale, and `0` active `chars_v2` / `monsters_v2` fallbacks.
  - Mandatory Rule #3 Concept-vs-3D visual recognition gate (`docs/visual_recognition_audit.json`) + Round 9 scene visual audit (`deliverables/round9_3d_prologue/lookdev_old_vs_3d_ab_compare.png`, `prologue_all_3d_scenes_sheet.png`) both verified `ALL PASS`.
- **Scheme A UI (`windbell_parchment_theme.tres`) & Open-Source Fonts**:
  - Unified NinePatch parchment theme (`ui/global_scale = 1.25`), FF9 overhead speech bubbles with 8-expression 2D portraits (`0..7`), 6 Prologue Event CGs (`cg_p0_01`..`cg_p0_06` with `[Tab]` HUD hide toggle), and verbatim legacy Morris (`[1,0,2,1]`) / Mia (`[1,0,2,3]`) Chinese lines when `story_mode == false`.
  - Fonts: `LXGW WenKai GB` (`SIL OFL-1.1`), `Bitter` (`SIL OFL-1.1`, `tnum` tabular numerals), and `Ma Shan Zheng` (`SIL OFL-1.1`), verified `0` missing glyphs across `11` scripts (`1,083 / 1,083` WenKai, `1,059 / 1,059` MaShanZheng CJK+ASCII).
- **Environment & Audio Licenses**:
  - 3D environment props/buildings: **CC0 1.0** (`KayKit` `https://kaylousberg.itch.io/` & `Tiny Treats` `https://tinytreats.itch.io/`, cataloged in `docs/free_packs_manifest.md`).
  - BGM & SFX: **CC0 / Open-Source** cataloged in `docs/round5_ui_assets_license_manifest.json` and `docs/round6_audio_manifest_part.json`.

---

## 5. Mandatory Automated Verification Suite (v4.0)

Every environment, camera, or scene change must pass sequentially (with **zero concurrent GPU Godot processes**):
1. `python tools/dialogue/lint_dialogue.py` (`blocking_errors == 0`)
2. `python tools/verify_prologue_glyphs.py` (`missing_glyphs == 0`)
3. `Godot --path godot_project --headless --import --quit` (`exit 0`)
4. `Godot --path godot_project -- --verify-3d-scenes` (`docs/verify_3d_scenes_report.json`: `overall_status == "PASS"`, `floating_props == 0`, `uncollided_solid_props == 0`, `camera_hard_cuts == 0`, `companion_wall_clips == 0`)
5. `Godot --path godot_project --headless --verify-edge` (`exit 0`)
6. `Godot --path godot_project -- --auto-demo` (`exit 0`, legacy 8 lines & bubbles intact)
7. `Godot --path godot_project -- --benchmark` (`min_1080p_fps >= 60.0`)
8. `Godot --path godot_project -- --prologue-auto-play` (`overall_status == "PASS"`, `6/6` scenes, `6/6` CGs, `town_3d_fps min >= 60.0`)
