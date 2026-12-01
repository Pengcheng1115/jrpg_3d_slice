# Round 31 Multi-Floor Functional Buildings & Dual-Camera HD-2D — Interface Contract

## Strict Global Rules (ALL Workers MUST Follow)
1. **NEVER modify any R25–R30 files or launchers.** Everything new lives in:
   - `godot_project/data/round31/r31_city_contract.json`
   - `godot_project/scripts/round31_multifloor_hd2d/`
   - `godot_project/scenes/round31_multifloor_hd2d/r31_windbell_city.tscn`
   - `tools/round31/run_r31_gate_and_board.py`
   - `启动第三十一轮多层俯视晨风镇.bat`
2. **GDScript 4.7.2 strict typing**: NEVER use `var x := expr` when `expr` comes from an untyped `for` loop, `Array`, `Dictionary`, or `Variant`. Use explicit types (`var x: float = float(...)`).
3. **ZERO wall stretching / sliding**: NEVER animate wall/roof `position` or `scale` on building enter/exit (`_apply_reveal` is abolished!). Exterior buildings are permanent static shells with openable TRUE 3D doors. Entering/exiting uses a smooth `0.22s` JRPG fade transition into isolated multi-floor interiors at `Y = -120.0`.
4. **TRUE 3D Doors & Mip-0 Sharpness**: ZERO `door_oak_arched` texture usage anywhere; reuse `R30Materials` (`r30_hd2d_sprite.gdshader` Mip-0 lock, planar XZ annulus UVs) & `R30LightingRig`.
5. **Collision, Z-Fight, Floating, Stairs**: Keep `ZF2 = 0` (`>= 0.025m` clearance on all non-adjacent faces), `COL2 = 0` (every solid visual mesh >= 0.30m has a matching `StaticBody3D` on `LAYER_SOLID` or `LAYER_WALKABLE`), `SF = 0` (`0` floating props, `0` blocked exterior OR interior stairs).
6. **NO concurrent Godot GPU runs on Windows**: Build workers may run `--headless --check-only` syntax checks only; ONLY `r31-scene-qa-board` runs live GPU Godot gate & showcase serially.

---

## Module Ownership & Exact Public Signatures

### 1. `r31_building_kit.gd` (`class_name R31BuildingKit`, owner: `r31-core-doors-kit`)
- Constants:
  - `LAYER_WALKABLE = 1`, `LAYER_SOLID = 2`, `LAYER_CAMERA_WALL = 8`
  - `DOOR_TRIGGER_DIST = 3.30`, `DOOR_RELEASE_DIST = 4.60`, `DOOR_OPEN_SEC = 0.26`, `DOOR_CLOSE_SEC = 0.32`
- **Exterior Permanent Shell API**:
  - `static func build_exterior_shell(parent: Node3D, mats: R30Materials, cfg: Dictionary) -> Dictionary`
    - Builds a **100% permanent, non-moving** exterior medieval building (`id`, `name_zh`, `center`, `face_target_xz`, `ext_size`, `wall_tex`, `plinth_tex`, `roof_tex`, `window_tex`, `door_style`, `door_width`, `door_height`, `sign_kind`, `has_chimney`, `has_dormers`, `floors_count` -> adds subtle 2F dormers / exterior upper windows / chimney matching multi-floor silhouettes!).
    - Front door uses R30's verified light-tight **TRUE 3D Double Door** (`piv_l`, `piv_r`, `swing_sign = -1.0` swinging cleanly INWARD into a warm-amber glowing doorway vestibule alcove behind the open door — NEVER showing black void or slicing walls!).
    - Returns dictionary `ext_b`:
      ```gdscript
      {
        "id": String, "name_zh": String, "root": Node3D,
        "local_to_world": Callable, "world_to_local": Callable,
        "door_world_pos": Vector3,          # exact doorway center on exterior porch
        "door_outside_spawn": Vector3,      # safe spawn pos on porch facing away from door (+Z local = D*0.5 + 2.15m)
        "door_outside_yaw_deg": float,      # world yaw facing outward away from facade
        "door_trigger_world_pos": Vector3,  # entry threshold trigger point inside doorway (D*0.5 - 0.15m)
        "door_piv_l": Node3D, "door_piv_r": Node3D,
        "door_closed_body": StaticBody3D,
        "door_is_open": bool, "door_open_ratio": float,
        "width": float, "depth": float, "wall_h": float, "roof_h": float,
        "audit_items": Array[Dictionary],
      }
      ```
  - `static func update_exterior_door(ext_b: Dictionary, player_pos: Vector3, party_pos: Array[Vector3], dt: float) -> Dictionary`
    - Smoothly swings `door_piv_l` / `door_piv_r` (`0..88°`), toggles `door_closed_body.collision_layer`, NEVER moves any wall/roof (`wall_slide_offset = 0.0`).
    - Returns `{"near_door": bool, "open_ratio": float, "entered_threshold": bool}`.
- **Isolated Enclosed Multi-Floor Interior Shell API**:
  - `static func build_isolated_interior_shell(parent: Node3D, mats: R30Materials, cfg: Dictionary) -> Dictionary`
    - `cfg` fields: `id`, `name_zh`, `pocket_origin: Vector3`, `int_size: Vector3 (W, total_H, D)`, `floors: Array[Dictionary]` (each `{idx, code, label_zh, y_local, ceil_h}`), `wall_tex`, `plinth_tex`, `floor_tex`, `floor_2f_tex`, `basement_wall_tex`, `basement_floor_tex`, `roof_rafter_tex`, `window_tex`, `door_style`, `door_width`, `door_height`, `windows: Array[Dictionary]` (`{wall, offset, y, w, h, tex, floor_idx}`), `stair_openings: Array[Dictionary]` (`{floor_idx, rect_xz: Rect2}` — floor slab cutouts so staircases pass cleanly with ZERO floor-slab occlusion or Z-fight!).
    - Builds:
      - `pocket_root` positioned at `pocket_origin`, **initially `visible = false`**.
      - Permanent floor slabs for every floor (`B1` if present at `y_local = -4.2`, `1F` at `0.0`, `2F` at `+4.2..+4.8` cleanly segmented around `stair_openings` + central atrium voids if `atrium_rect_xz` is specified!).
      - Full enclosed 4 perimeter walls (`wall_groups["north"|"south"|"east"|"west"]`) with crisp `0.45m` dark-oak base wainscoting ALWAYS visible even when a wall is hidden in overhead mode!
      - **Sunlit Sky & Distant Town Window Backdrops** mounted `0.35m` behind every exterior window on `north/east/west/south` walls (`emissive = 0.72` warm afternoon sky-gradient + golden daylight bounce) so looking through ANY window shows bright warm daylight, NEVER black void!
      - Full **Architectural Ceiling Group (`ceiling_grp`)**: vaulted/coffered dark-oak beams, rafters, stone ribs, skylight glow bays, and ceiling anchor points (so every chandelier hangs directly FROM solid ceiling beams in Free 3D mode!).
      - `floor_groups: Dictionary` mapping `floor_idx (int) -> Node3D` (holds that floor's slab, upper-floor perimeter trim, and all furniture/props/lights added to that floor!).
      - **TRUE 3D Interior Exit Double Door** on `1F` South wall (`z = +D*0.5 - 0.16`, `x = 0.0`, `y = 0.0`, matching `door_style`) with warm sunlit exit threshold mat + swing pivots (`exit_piv_l`, `exit_piv_r`).
      - Returns dictionary `hall`:
        ```gdscript
        {
          "id": String, "name_zh": String, "pocket_root": Node3D,
          "pocket_origin": Vector3, "width": float, "depth": float, "total_h": float,
          "floors": Array[Dictionary],
          "floor_groups": Dictionary,    # int floor_idx -> Node3D
          "wall_groups": Dictionary,     # "north","south","east","west" -> Node3D (upper wall above 0.45m wainscot)
          "ceiling_grp": Node3D,
          "exit_door_local": Vector3,    # (0.0, 0.0, +D*0.5 - 0.16)
          "entry_spawn_local": Vector3,  # (0.0, 0.0, +D*0.5 - 2.35) facing North (-Z, yaw=180)
          "exit_piv_l": Node3D, "exit_piv_r": Node3D,
          "exit_open_ratio": float,
          "stairs_meta": Array[Dictionary], # {name, from_floor, to_floor, bot_local, top_local, width}
          "flicker_lights": Array[Dictionary],
          "all_lights": Array[OmniLight3D],
          "audit_items": Array[Dictionary],
          "local_to_world": Callable,
          "world_to_local": Callable,
        }
        ```
  - `static func add_interior_staircase(hall: Dictionary, mats: R30Materials, sname: String, from_floor: int, to_floor: int, bot_local: Vector3, top_local: Vector3, width_m: float, steps: int, step_tex: String = "wood_oak_furniture", cheek_tex: String = "timber_beam_dark") -> void`
    - Builds a solid, walkable, gentle-slope (`<= 34°`) 3D interior staircase with real step risers, invisible smooth walkable ramp (`LAYER_WALKABLE`), side timber stringers + solid guardrails (`LAYER_SOLID`), registers in `hall["stairs_meta"]` AND places it in `floor_groups[from_floor]` (always visible when on `from_floor` OR `to_floor`!).
  - `static func add_ceiling_chandelier(hall: Dictionary, mats: R30Materials, cname: String, local_pos: Vector3, drop_h: float, radius: float, light_energy: float = 2.4, light_range: float = 16.0) -> void`
    - Attaches the wheel chandelier + vertical chain/rod **strictly to `hall["ceiling_grp"]`** (from ceiling beam down to `local_pos.y`) so in Mode B (Free 3D) it physically hangs from real ceiling rafters with ZERO floating apexes, while in Mode A (Overhead) it cleanly hides with the ceiling while warm room lighting remains bright via ambient/wall-sconce lights!
  - `static func add_floor_prop_box(hall: Dictionary, mats: R30Materials, floor_idx: int, pname: String, local_center: Vector3, size: Vector3, tex_key: String, tile_m: float = 1.6, tint: Color = Color.WHITE, yaw_deg: float = 0.0, add_col: bool = true, col_layer: int = LAYER_SOLID, emissive: float = 0.0) -> MeshInstance3D`
  - `static func add_floor_rug(hall: Dictionary, mats: R30Materials, floor_idx: int, rname: String, local_pos: Vector3, size_xz: Vector2, yaw_deg: float, tint: Color) -> void`
  - `static func add_floor_wall_sconce(hall: Dictionary, mats: R30Materials, floor_idx: int, wall_side: String, sname: String, local_pos: Vector3, yaw_deg: float, energy: float = 1.9, range_m: float = 13.0) -> void`
  - `static func update_interior_state(hall: Dictionary, active: bool, cam_mode: String, player_pos: Vector3, cam_pos: Vector3, dt: float) -> Dictionary`
    - When `not active`: `pocket_root.visible = false`, all `all_lights` disabled (`visible = false`), returns `{}`.
    - When `active`:
      - `pocket_root.visible = true`, lights enabled & flickering gently.
      - Computes `current_floor_idx` smoothly with hysteresis from `player_local.y` against `hall["floors"]`.
      - **NO WALL SLIDING / NO POSITION ANIMATION EVER**:
        - If `cam_mode == "free_3d"`: `ceiling_grp.visible = true`, ALL 4 `wall_groups` `visible = true`, ALL `floor_groups` `visible = true`! (100% enclosed multi-floor interior!)
        - If `cam_mode == "overhead"`: `ceiling_grp.visible = false`; hides ONLY perimeter wall(s) strictly facing the camera (`dot > 0.35`, max 1–2 walls); hides strictly higher floors `f_idx > current_floor_idx` (`visible = false`), while keeping `f_idx <= current_floor_idx` `visible = true`!
      - Animates interior exit 3D door swing when player is within `3.0m` of `exit_door_local`.
      - Returns `{"floor_idx": int, "floor_code": String, "floor_label_zh": String, "near_exit": bool, "exit_triggered": bool, "wall_slide_offset": 0.0}`.

### 2. `r31_tiered_terrain_builder.gd` (`class_name R31TieredTerrainBuilder extends R30TieredTerrainBuilder`, owner: `r31-core-doors-kit`)
- Calls `super.build_all()` and adds `HarborWaterwheel_WaterSluice`: a sculpted mossy-stone support pier + oak flume trough + flowing blue-white water ribbon & splash spray from the southern harbor cliff edge directly onto the top paddles of `HarborWaterwheel14Paddle` (`(52.67, 2.02, 89.67)`), with 100% `LAYER_SOLID` colliders and `0 ZF2 / 0 COL2 / 0 SF`!

### 3. `r31_mid_interiors_builder.gd` (`class_name R31MidInteriorsBuilder`, owner: `r31-interiors-mid`)
- `func setup(p_ext_parent: Node3D, p_int_parent: Node3D, p_mats: R30Materials, p_contract: Dictionary) -> void`
- `func build_all() -> void`
- Builds exterior shells + full 2–3 floor isolated interiors for:
  1. `grand_tavern` (`B1` Wine Cellar, `1F` Hearth Bar + Marta 30G Inn, `2F` 3 Guest Suites)
  2. `hawk_smithy` (`1F` Blazing Forge + Hawk Weapon/Armor Shop, `2F` Knight Armory Hall & Blueprints)
  3. `alchemy_atelier` (`1F` Traveler Item & Potion Shop, `2F` Distillation Lab & Sunlit Herb Greenhouse)
  4. `mia_bakery` (`1F` Brick Oven + Mia **LOCKED 4 ORIGINAL LINES `[1,0,2,3]`** + Bakery Shop, `2F` Sunlit Tea Salon)
- Getters: `get_exterior_shells() -> Array[Dictionary]`, `get_interior_halls() -> Array[Dictionary]`, `get_npc_anchors() -> Array[Dictionary]` (each NPC dict includes `"space": "exterior" | "<building_id>"` and `"floor_idx": int`!), `get_interact_anchors() -> Array[Dictionary]` (each includes `"space": "exterior" | "<building_id>"`, `"floor_idx": int`), `get_audit_items() -> Array[Dictionary]`, `step_animations(dt: float) -> void`.

### 4. `r31_upper_interiors_builder.gd` (`class_name R31UpperInteriorsBuilder`, owner: `r31-interiors-upper`)
- Same exact interface (`setup`, `build_all`, `get_exterior_shells`, `get_interior_halls`, `get_npc_anchors`, `get_interact_anchors`, `get_audit_items`, `step_animations`).
- Builds exterior shells + full 2-floor isolated interiors for:
  5. `guild_hall` (`1F` War-Table Sandbox + Bounty Board, `2F` Wraparound Royal Library & Archives)
  6. `windbell_chapel` (`1F` Nave Stone Pillars w/ Anchored 3D Brass Windbells, 8 Oak Pews, Stained-Glass Godrays, Altar + Clara Blessing, `2F` Pipe Organ Choir Loft & Rose Window Balcony)
  7. `mayor_manor` (`1F` Red-Carpet Municipal Council Hall + Fiona Chronicle, `2F` Mayor Morris Study, Fireplace & History Archives)

### 5. `r31_player_controller.gd` & `r31_ui_hud.gd` (owner: `r31-camera-hud-transition`)
- `R31PlayerController extends R30PlayerController`:
  - `signal camera_mode_changed(mode_name: String, label_zh: String)`
  - `func get_camera_mode() -> String` (`"overhead"` or `"free_3d"`)
  - `func set_camera_mode(mode_name: String, instant: bool = false) -> void`
  - `func toggle_camera_mode() -> String` (bound to `KEY_V`!)
  - `func set_inside_isolated_hall(hall_id: String, floor_label: String, is_inside: bool) -> void`
  - `func teleport_clean_with_party(world_pos: Vector3, player_yaw_deg: float, cam_yaw_deg: float, instant_cam: bool = true) -> void`
  - **Camera specs**:
    - `"overhead"` (default): `FOV 26°` ext / `28°` int, pitch `-42°` (`clamp -56°..-30°` ext, `-55°..-32°` int), dist `19.5m` (`13..28m`) ext / `15.5m` (`11..21m`) int; `KEY_Q` = smooth `-45°` yaw, `KEY_R` = smooth `+45°` yaw, `KEY_C` = align behind player, RMB drag = smooth 360° orbit + pitch adjust.
    - `"free_3d"` (`[V]`): **UNIFIED `FOV 45.0°` ext & int**, pitch **`-45.0° .. +22.0°`** ext / **`-38.0° .. +22.0°`** int (FULL upward gaze!), dist `8.5m` (`4.5..16m`) ext / `6.2m` (`3.5..10.5m`) int; RMB drag freely looks UP to `+22°`!
    - Clean SpringArm collision: active in `"free_3d"` (keeps camera strictly inside walls & below ceiling indoors!) and gentle/clear in `"overhead"` (never snaps camera into player's head when looking down from above!).
    - Gentle HD-2D sprite pitch tilt (`~15°` in `"overhead"` mode, `0°` in `"free_3d"` mode) so character faces stay tall, crisp, and non-squashed at `-42°`!
- `R31UIHud extends R30UIHud`:
  - `func play_fade_transition(mid_callback: Callable, fade_out_sec: float = 0.18, hold_sec: float = 0.05, fade_in_sec: float = 0.22) -> void` (or awaitable `fade_to_dark(sec)` / `fade_to_clear(sec)` for synchronous await in scene!)
  - `func set_camera_mode_badge(mode_name: String, label_zh: String) -> void`
  - `func set_space_floor_badge(space_title: String, floor_label: String) -> void`
  - `func set_door_prompt(visible_flag: bool, text: String) -> void`

### 6. `r31_windbell_city_scene.gd` + `r31_windbell_city.tscn` + `tools/round31/run_r31_gate_and_board.py` + `启动第三十一轮多层俯视晨风镇.bat` (owner: `r31-scene-qa-board`)
- Wires all modules, space-scoped NPC/interact visibility (`exterior` vs active `<building_id>`), `0.22s` JRPG door transition (walk-through open doorway OR `[E]` at door, with `1.6s` exit cooldown), `9/9` strict gate `r31_multifloor_hd2d_strict_v3`, `18` 1080p showcase captures, perf curve, and 2 root boards.
