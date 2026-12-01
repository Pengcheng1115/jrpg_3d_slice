# Round 32 Seamless In-Place Multi-Floor & Xenoblade-2 Verticality Interface Contract

> **Single Source of Truth** for all R32 Swarm workers. Strictly preserve R25–R31 files 100% untouched!

## 0. Non-Negotiable Architecture Rules
1. **ZERO Black-Screen Fade & ZERO Isolated `Y = -120` Pockets**:
   - Every one of the 7 buildings (`grand_tavern`, `hawk_smithy`, `alchemy_atelier`, `mia_bakery`, `guild_hall`, `windbell_chapel`, `mayor_manor`) is built **IN-PLACE** at its exact outdoor `center` and `yaw_deg` in the live town!
   - Walking near a 1F or 2F 3D double door swings both leaves smoothly open (`0..88°`) and disables its closed-door collider (`LAYER_SOLID -> 0`); the player walks directly over the threshold into the live interior with **0 black screen, 0 teleport, 0 input lock**.
2. **ZERO Wall Sliding / Stretching & Live Outdoor Visibility in HD-2D**:
   - NEVER animate `position` or `scale` of any wall, floor, or roof (`wall_slide_offsets == 0`, `wall_stretch_nodes == 0`).
   - In `overhead` (HD-2D) mode when inside a building: smoothly dissolve (`0.28s` using `GeometryInstance3D.transparency` `0.0 -> 1.0`, setting `visible = false` ONLY when `transparency >= 0.99`, and `cast_shadow = OFF` when `transparency > 0.35`) ONLY:
     - `roof_ceiling_grp` (and `rooftop_grp` when below rooftop)
     - `floor_groups[fi]` for `fi > current_floor_idx`
     - Camera-facing 1–2 `wall_groups[side]` (keeping the `0.45m` `curb_groups[side]` wainscot outline visible on 1F/2F so room footprint stays crisp!)
     - For `grand_tavern` when `current_floor_idx == -1` (B1): also smoothly dissolve `floor_groups[0]` (1F slab + 1F props) so the B1 oak wine cellar is fully open to the overhead camera while surrounding `+9m` outdoor streets, aprons, waterfall & harbor remain 100% visible!
   - **NEVER hide `_exterior_root` or backdrop** when inside any building!
   - In `free_3d` (`[V]`) mode when inside a building: smoothly restore `roof_ceiling_grp`, all 4 `wall_groups`, and all `floor_groups` (`transparency -> 0.0`, `visible = true`). All windows use **real transparent glass (`R32Materials.get_clear_window_glass_mat()`) with ZERO opaque sky backdrop box**, so the player sees the real outdoor town through every window!
3. **Anti-Stuck & Collision Laws**:
   - ALL standalone interior furniture obstacles (armor pedestals, barrels, round tables, pillars, braziers, alchemy stands) MUST use **`CylinderShape3D`** (`R32BuildingKit.add_cyl_furniture_col`) instead of sharp 90° boxes so the player capsule glides smoothly around them and NEVER snags (directly fixing Hawk Smithy 2F `Armory2FPedestal_2`!).
   - Minimum clear corridor around every furniture obstacle >= `1.20m`.
   - Every key in `R32PlayerController` MUST use **`Input.is_physical_key_pressed`** and **`event.physical_keycode`** (100% immune to Windows Microsoft Pinyin Chinese IME).
   - Keep `ZF2 = 0` (`>= 0.025m` separation on non-adjacent parallel faces), `COL2 = 0` (every solid mesh >= `0.30m` has a matching collider on `LAYER_WALKABLE=1`, `LAYER_SOLID=2`, or `LAYER_GUARDRAIL=32`), `SF = 0` (`0` floating props/bridges/crates).
4. **Locked Gameplay / Dialogue Rules**:
   - Preserve Morris (`[1,0,2,1]`) & Mia (`[1,0,2,3]`) exact 8 original Chinese lines and all 11 services (inn rest, weapon shop, item shop, Mia bakery, guild bounties, cathedral blessing, mayor lore, etc.).
   - All character sheets Mip-0 (`want_mipmaps = false`, `r30_hd2d_sprite.gdshader` `textureLod(..., 0.0)`), `door_oak_arched_meshes == 0`.

---

## 1. Module Contracts

### A. `r32_materials.gd` (`class_name R32Materials extends R30Materials`, owner: `r32-core-kit-mats`)
- Constant `R32_CHARS_DIR: String = "res://assets/round32_seamless_xc2/sprites/chars"`
- Overrides `get_char_sheet_texture(char_key: String) -> Texture2D`: checks `R32_CHARS_DIR` first (strictly `want_mipmaps = false`), then falls back to `super.get_char_sheet_texture(char_key)`.
- Provides `get_clear_window_glass_mat(tint: Color = Color(0.86, 0.94, 1.0, 0.20)) -> StandardMaterial3D`: clean transparent architectural glass (depth_draw_opaque = false, alpha transparency, subtle specular/roughness 0.12, `cast_shadow = OFF`).
- Provides `get_stained_glass_mat(tint: Color) -> StandardMaterial3D`: translucent cathedral colored glass (`alpha ~ 0.36`, slight emission `0.15`, real outdoor light/view still visible through it!).

### B. `r32_building_kit.gd` (`class_name R32BuildingKit`, owner: `r32-core-kit-mats`)
- Constants: `LAYER_WALKABLE = 1`, `LAYER_SOLID = 2`, `LAYER_NPC = 4`, `LAYER_GUARDRAIL = 32`, `LAYER_CAMERA_WALL = 128`, `FLOOR_PLINTH_Y = 0.20`, `FLOOR_SLAB_T = 0.16`, `WALL_T = 0.32`, `WAINSCOT_H = 0.45`, `CUTCAP_H = 0.09`.
- **Unified In-Place Building API**:
  - `static func build_in_place_building(parent: Node3D, mats: R32Materials, cfg: Dictionary) -> Dictionary`
    - Builds ONE unified in-place multi-floor building at `ground_center = cfg["center"]`, `floor_center = ground_center + Vector3(0, plinth_y, 0)`, rotated by `yaw_deg` toward `face_target_xz`.
    - Returns `bld: Dictionary` with keys:
      - `"id"`, `"name_zh"`, `"root": Node3D`, `"center": Vector3`, `"floor_center": Vector3`, `"yaw_deg": float`
      - `"xform": Transform3D`, `"inv_xform": Transform3D`, `"local_to_world": Callable`, `"world_to_local": Callable`
      - `"width": float`, `"depth": float`, `"total_h": float`, `"floors": Array[Dictionary]`
      - `"solid_body": StaticBody3D`, `"walk_body": StaticBody3D`, `"rail_body": StaticBody3D`, `"cam_ceil_body": StaticBody3D`
      - `"floor_groups": Dictionary` (`floor_idx -> Node3D`), `"wall_groups": Dictionary` (`north/south/east/west -> Node3D`), `"curb_groups": Dictionary` (`north/south/east/west -> Node3D`)
      - `"roof_ceiling_grp": Node3D` (gable roof + vaulted ceiling beams + chandeliers + skylight; hidden in overhead mode when inside!)
      - `"rooftop_grp": Node3D` (walkable rooftop garden terrace deck + parapets + props when `has_rooftop_garden == true`, at `y_local = total_h`!)
      - `"ext_decor_grp": Node3D` (exterior porch, chimney, shop sign, exterior staircases, 2F exterior balcony)
      - `"doors": Array[Dictionary]` (1F front 3D double door + optional 2F balcony 3D double door; each dict has `local_pos`, `width`, `floor_idx`, `piv_l`, `piv_r`, `closed_body`, `open_ratio`, `is_open`)
      - `"stairs_meta": Array[Dictionary]` (interior + exterior building staircases for `SF` audit!)
      - `"all_lights": Array[OmniLight3D]`, `"flicker_lights": Array[Dictionary]`
      - `"door_outside_spawn": Vector3`, `"door_outside_yaw_deg": float`, `"entry_spawn_local": Vector3`
      - `"has_rooftop_garden": bool`, `"rooftop_y_local": float`, `"rooftop_label_zh": String`
      - `"is_inside": bool`, `"on_rooftop": bool`, `"current_floor_idx": int`, `"cutaway_alphas": Dictionary`
  - **Key Builder Helpers** (exact signature compatibility with R31 builders + new R32 helpers):
    - `static func add_interior_staircase(bld, mats, sname, from_floor, to_floor, bot_local, top_local, width_m, steps, step_tex, cheek_tex)`
    - `static func add_exterior_staircase(bld, mats, sname, bot_local, top_local, width_m, steps, step_tex, cheek_tex)` — attaches solid walkable exterior building stair (`LAYER_WALKABLE` ramp + risers + guardrails) to `ext_decor_grp` and registers in `stairs_meta`!
    - `static func add_2f_balcony_and_door(bld, mats, side: String, floor_y: float, center_s: float, length_m: float, depth_m: float, door_style: String)` — adds exterior walkable 2F balcony + guardrails; (NOTE: for 2F door opening, pass `"door_2f"` in `cfg` so `build_in_place_building` cuts the real wall opening cleanly with 0 ZF2!).
    - `static func add_rooftop_garden_deck(bld, mats, bname, parapet_h: float = 0.95, opening_rects: Array = [])` — builds walkable rooftop terrace slab + parapets + pergola/planters on `rooftop_grp`, keeping roof opening clear for exterior stair landing and sky-bridge landings!
    - `static func add_cyl_furniture_col(bld: Dictionary, cname: String, local_center: Vector3, radius: float, height: float, col_layer: int = LAYER_SOLID)` — smooth glide collider for pedestals/barrels/tables/pillars!
    - `static func add_floor_prop_box(...)`, `add_floor_rug(...)`, `add_floor_wall_sconce(...)`, `add_ceiling_chandelier(...)`, `add_hearth_fireplace(...)`, `add_counter(...)`, `add_oak_table_set(...)`, `add_bed(...)`, `add_bookshelf(...)`, `add_barrel_cluster(...)`, `add_crate_stack(...)`, `add_pennant_banner(...)`, `add_weapon_shield_trophy(...)`, `add_shop_sign(...)`, `_get_floor_parent(bld, floor_idx)`, `_get_interior_col_body(bld, col_layer)`
  - **Runtime Seamless Cutaway & Door Updater**:
    - `static func update_building_state(bld: Dictionary, cam_mode: String, player_pos: Vector3, party_pts: Array[Vector3], cam_pos: Vector3, dt: float) -> Dictionary`
      - Automatically detects if `player_pos` is inside the building's local horizontal bounds (`abs(x) <= W*0.5 - 0.15`, `abs(z) <= D*0.5 - 0.15`) AND within vertical interior span (`min_floor_y - 0.5 <= y_local < total_h - 0.25`) -> `is_inside = true`; if `has_rooftop_garden` and `y_local >= total_h - 0.35` -> `on_rooftop = true` (`is_inside = false`, so rooftop stays 100% solid & visible under your feet!).
      - Smoothly swings ALL doors (`1F` & `2F`) whenever player or party is within `3.4m` (`door_open_sec = 0.24`), disabling `closed_body.collision_layer` when `open_ratio >= 0.25`.
      - Smoothly interpolates `GeometryInstance3D.transparency` (`fade_duration = 0.28s`) on `roof_ceiling_grp`, `rooftop_grp` (fades out ONLY when player is INSIDE below rooftop in `overhead` mode!), `floor_groups[fi]`, and `wall_groups[side]`. NEVER moves `position` or `scale`!
      - Returns `{ "is_inside": bool, "on_rooftop": bool, "floor_idx": int, "floor_code": String, "floor_label_zh": String, "near_door": bool, "door_open_max": float, "wall_slide_offset": 0.0, "cam_mode": cam_mode }`.

### C. `r32_tiered_terrain_builder.gd` (`class_name R32TieredTerrainBuilder extends R31TieredTerrainBuilder`, owner: `r32-terrain-xc2`)
- Overrides `_build_tier1_mid_ring()` (or cleanly post-replaces `Mid_Deck_TavernPad` BEFORE batching) so `grand_tavern`'s exact rotated `24 × 18m` footprint at `[-71, 9, 34]` has a **clean hollow basement cavity** surrounded by 4 grounded non-overlapping stone apron slabs (`0 ZF2`, `0 COL2`, `0` terrain collision obstructing `B1` stairs!). Also ensures `Upper_Deck_GuildPadE` reaches `+35.5°` so `24×18m` `guild_hall` sits 100% on stone (`SF = 0`).
- Builds **5 Xenoblade 2 Bridges / Sky-Walkways** (matching `r32_city_contract.json` `xc2_bridges`), **6 Jumpable Crate / Awning Parkour Routes**, and **15 Interactive 3D Hinged Treasure Chests** (`Chest_01..15`, across rooftops, sky-bridges, waterfall ledges, crate-parkour summits, harbor gazebo/lighthouse, north gate parapet, and indoor lofts!).
- Exposes:
  - `get_xc2_bridges() -> Array[Dictionary]` (`id`, `name_zh`, `waypoints: Array[Vector3]`, `width_m`)
  - `get_parkour_routes() -> Array[Dictionary]` (`id`, `name_zh`, `start_pos`, `step_tops: Array[Vector3]`, `goal_pos`)
  - `get_treasure_chests() -> Array[Dictionary]` (`id`, `name_zh`, `pos: Vector3`, `space: String`, `floor_idx: int`, `reward_gold: int`, `reward_item_id: String`, `reward_item_name: String`, `opened: bool`, `lid_pivot: Node3D`, `glow_light: OmniLight3D`)
  - `open_treasure_chest(chest_id: String) -> Dictionary` (triggers smooth lid open animation + sparkle!)
  - `step_animations(dt: float)` (animates water, sluice, open chest lids & golden sparkles!)

### D. `r32_mid_interiors_builder.gd` & `r32_upper_interiors_builder.gd` (owners: `r32-interiors-mid` & `r32-interiors-upper`)
- `setup(p_world_parent: Node3D, p_mats: R32Materials, p_contract: Dictionary)` (accepts 3 or 4 args for backwards safety: `setup(p_ext, p_int_or_mats, p_mats_or_contract, p_contract = {})`).
- `build_all()` builds all assigned in-place buildings via `R32BuildingKit.build_in_place_building(...)`.
- Getters: `get_buildings() -> Array[Dictionary]`, `get_npc_anchors() -> Array[Dictionary]` (world positions via `bld["local_to_world"]`, with `"space": bid`, `"floor_idx": int`, `"building_id": bid`), `get_shop_anchors() -> Array[Dictionary]`, `get_interact_anchors() -> Array[Dictionary]`, `get_audit_items() -> Array[Dictionary]`, `step_animations(dt: float)`.

### E. `r32_player_controller.gd` (`class_name R32PlayerController extends R31PlayerController`, owner: `r32-camera-hud`)
- **100% Physical Keycodes**: uses `Input.is_physical_key_pressed` & `event.physical_keycode` for ALL keys (immune to Chinese IME!).
- **Wide R4-Grade Camera**:
  - `overhead`: `FOV 34°`, exterior `dist 24.0m (10..58m, ×0.88/÷0.88)`, `pitch -45° (-72°..-16°)`; interior `FOV 34°`, `dist 18.5m (9..38m)`, `pitch -45° (-70°..-18°)`. ZERO spring-arm pullback in overhead mode; gentle terrain/cliff lens pitch-lift only.
  - `free_3d` (`[V]`): `FOV 48°`, exterior `dist 9.0m (4..32m)`, `pitch -14° (-65°..+38°)`; interior `FOV 48°`, `dist 6.8m (3.5..16m)`, `pitch -10° (-58°..+32°)`.
  - **MMB Drag Free-Pan** (`_cam_pan_offset: Vector3`, clamped inside `[-118..118]`); `Home` / `C` or pressing `WASD` smoothly recenters (`pan -> Vector3.ZERO`). Exposes `set_free_pan_offset(offset: Vector3)` & `get_free_pan_offset() -> Vector3` & `recenter_camera(instant: bool = false)`.
- **XC2 Jump & Anti-Stuck**:
  - `JUMP_SPEED = 7.75`, Coyote Time `0.12s`, Jump Buffer `0.14s`, `safe_margin = 0.015`, safe `_move_body_with_step_up` (only climbs `LAYER_WALKABLE` risers `<= 0.30m`), runtime depenetration anti-stuck watchdog.
  - Exposes `set_seamless_building_state(bid: String, floor_idx: int, floor_label: String, is_inside: bool)` — smoothly blends interior lighting/camera target distance WITHOUT resetting yaw or freezing!
  - Exposes `set_camera_zoom_dist(dist_m: float, instant: bool = false)` and `set_camera_pitch_deg(pitch_deg: float, instant: bool = false)` for deterministic QA gate tests.

### F. `r32_ui_hud.gd` (`class_name R32UIHud extends R31UIHud`, owner: `r32-camera-hud`)
- Top banner reads `晨风镇 · <区域/建筑>` (fixes R31's `晨风王都` mismatch).
- Circular minimap ALWAYS visible (in-place town!).
- Adds Treasure Chest Progress Pill (`set_chest_progress(opened: int, total: int)` -> `宝箱 0/15`).
- Updated `[H]` Help rows including `中键拖拽`、`Home / C`、`Space 跳跃`、`[V]` 双视角、`[E]` 开宝箱/对话.

### G. `r32_windbell_city_scene.gd`, `r32_windbell_city.tscn`, `run_r32_gate_and_board.py`, `启动第三十二轮无缝立体晨风镇.bat` (owner: `r32-scene-qa-board`)
- Scene CLI flags: `--r32-mode=play | verify_gate | capture_showcase`.
- Wires `R32Materials`, `R30LightingRig`, `R32TieredTerrainBuilder`, `R32MidInteriorsBuilder`, `R32UpperInteriorsBuilder`, `R32PlayerController`, `R32UIHud`, `R26InteractionManager`.
- Handles `[E]` chest opening (adds Gold + consumable item to player bag via `R26InteractionManager` / `GameState`, calls `terrain_builder.open_treasure_chest(id)`, updates `ui_hud.set_chest_progress(...)` + toast).
- Strictly follows `.agents/rules/windbell_hamlet.md` Section 6 (clears `.godot/shader_cache`, serial single-instance Godot 4.7.2 console, hard timeouts, deletes stale JSON before running).
