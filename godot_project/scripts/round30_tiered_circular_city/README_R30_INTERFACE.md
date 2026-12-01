# Round 30 Concentric Tiered Mountain Capital — Shared Interface Contract

**IRONCLAD RULES FOR ALL 5 WORKERS:**
1. NEVER modify any file in R25–R29 (`round25..round29`). Create ONLY under `round30_tiered_circular_city/`, `data/round30/`, `shaders/round30_tiered_circular_city/`, `scenes/round30_tiered_circular_city/`, `tools/round30/`, and `启动第三十轮阶梯环山晨风镇.bat`.
2. **NO `door_oak_arched` TILED BOXES ANYWHERE!** Every single door in the entire town (all 7 buildings + North Gate + Windmill + Lighthouse) MUST be built as a **TRUE 3D architectural timber door** via `R30BuildingKit` (solid oak plank slabs + 3D dark-iron horizontal hinge straps + 3D raised stile/rail frame molding + 3D brass pull rings + 3D arched stone/timber portal frame & keystone)! Zero stretched/tiled door textures!
3. **RAZOR-SHARP MIP-0 CHARACTER FACES**:
   - `R30Materials.get_char_sheet_texture(char_key)` MUST explicitly pass `want_mipmaps = false` (NEVER generate mipmaps on character sheets!), while world/foliage/prop textures keep Smooth-Pixel AA mipmaps.
   - `r30_hd2d_sprite.gdshader` uses `filter_nearest, repeat_disable` AND samples `textureLod(sprite_tex, uv, 0.0)` so Mip 0 is 100% locked at every camera distance.
   - `R30PlayerController` defaults to medium-telephoto `EXTERIOR_FOV = 38.0°`, `EXTERIOR_DEFAULT_DIST = 9.8m`, `EXTERIOR_PITCH = -21.0°` (scroll zoom `5.5..17.5m`), making characters ~40% larger on screen with crystal-clear pixel faces!
4. **HUGE SPACIOUS INTERIORS (7/7 = 100% ENTERABLE, 0 FAKE SHELLS)**:
   - Every building is `18×14m` to `24×18m` (`252–432 m²`) with generous `>= 2.2m` aisles, distinct sub-zones, tall ceilings (`5.6..8.8m`), and `cam_dist = 11.4..13.4m`, `cam_fov = 44°`.
   - Every wall-mounted beam (`Belt2F_Beam`), banner, tapestry, hanging herb rack, and wall shield MUST attach to `b["wall_groups"]["front"|"back"|"left"|"right"]` with `mats.mark_no_batch(...)` so ZERO props ever float when a wall cuts away!
   - NEVER block windows with bookshelves, banners, or racks; NEVER use `"market_fruit_crates"` inside Smithy or Alchemy!
5. **ZERO COPLANAR Z-FIGHTING (`<= 15mm`) & 100% SOLID COLLISIONS (`COL2 = 0`) FROM LINE 1**:
   - Disjoint stepped annulus sectors (`>= 0.04m` radial / `>= 0.08°` angular separation; step adjacent same-tier cobble/flagstone by `+0.025m` with distinct slab thicknesses).
   - `FoundationSkirt` spans local `y in [-0.36, -0.04]` (world top `+0.08m`, clear of cobble `+0.025m` and floor `0.00m`).
   - Conical turret roofs sit `+0.03m` strictly ABOVE corbel top (`height + 0.55`).
   - All retaining walls, stairs, parapets, trees, ships, boulders, furniture, and hearth chimney hoods (`_HoodCol`) have exact rotated `LAYER_SOLID` colliders.
   - Explicit GDScript 4.7.2 typing everywhere (NEVER `var x :=` from untyped `Array`/`Dictionary` elements!).

## Shared Class Names & Signatures
- `R30Materials` (`res://scripts/round30_tiered_circular_city/r30_materials.gd`, `extends R29Materials`):
  - Overrides `_load_texture_robust(res_path, fallback, want_mipmaps = false)` to RESPECT `want_mipmaps` (world/foliage/prop methods pass `true`; `get_char_sheet_texture` explicitly passes `false`!).
  - Overrides `make_sprite_shader_mat(...)` to use `res://shaders/round30_tiered_circular_city/r30_hd2d_sprite.gdshader` (`textureLod(..., 0.0)`).
  - Inherits all R29 Smooth-Pixel AA world/foliage shaders & circular helpers (`add_annulus_sector`, `add_curved_wall`, `add_solid_prop_box`, `add_solid_cylinder`, `get_cutaway_world_mat`, `get_foliage_mat`).
- `R30LightingRig` (`res://scripts/round30_tiered_circular_city/r30_lighting_rig.gd`, `extends R29LightingRig`):
  - Horizon sea at `Y = -0.70m` (`r = 155..1500m` South bay disjoint from terrain bay water `r = 112..155m`; `r = 120..1500m` W/N/E), seabed at `Y = -4.0m`, rolling outer hills strictly `r >= 124m`, 20 alpine peaks at `r = 320..480m`, shadow distance `175.0m` with `directional_shadow_blend_splits = true`, camera `near = 0.45, far = 1350.0`.
- `R30BuildingKit` (`res://scripts/round30_tiered_circular_city/r30_building_kit.gd`, `extends RefCounted`):
  - Exact same core API as `R29BuildingKit` (`create_building`, `update_building_state`, `add_walkable_deck`, `add_furniture_box`, `add_table_set`, `add_counter`, `add_bookshelf`, `add_bed`, `add_hearth_fireplace`, `add_indoor_chandelier`, `add_barrel_cluster`, `add_crate_stack`, `add_rug`, `add_interior_stair`, `add_shop_sign`, `add_pennant_banner`, `add_chapel_banner`, `add_wall_shield`), PLUS:
    - **Brand-new TRUE 3D Architectural Doors** (`door_style`: `"tavern"` | `"cathedral"` | `"smithy"` | `"cottage"`) — solid vertical plank oak leaves + 3D raised stile/rail frame + 3D dark-iron hinge straps + 3D brass pull rings + leaded warm glass panes on `"cottage"` + 3D stone/timber arched portal surround & keystone (ZERO `door_oak_arched` texture!).
    - Also exposes `static func build_3d_static_door(parent: Node3D, mats: R30Materials, dname: String, base_pos: Vector3, width_m: float, height_m: float, yaw_deg: float, door_style: String = "tavern", add_col: bool = true) -> Node3D` for North Gate, Windmill, and Lighthouse doors!
    - `Belt2F_Beam` automatically attached to `wall_groups["front"]` / `["back"]`; `add_hearth_fireplace` includes `_HoodCol`; `add_crate_stack` supports `tex_key` + `crate_tint`.
- Builders (`R30TieredTerrainBuilder`, `R30MidBuildingsBuilder`, `R30UpperBuildingsBuilder`):
  - `build(world_root: Node3D, mats: R30Materials, contract: Dictionary) -> void`
  - `step_animations(dt: float) -> void`
  - `get_npc_anchors()`, `get_shop_anchors()`, `get_interact_anchors()`, `get_audit_items()`
  - Building builders: `get_buildings()`, `update_buildings_state(player_pos, party_pos, cam_pos, dt)`, `get_camera_exclude_rids()`
  - Terrain builder: `get_pigeon_anchors()`, `get_windmill_blade_clearance_m()`, `get_elevator_call_anchors()`, `get_elevator_state()`, `call_elevator_to_stop(idx)`, `is_pos_on_elevator(pos)` (optional or smooth stair network!)
