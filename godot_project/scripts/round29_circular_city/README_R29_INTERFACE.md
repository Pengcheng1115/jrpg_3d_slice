# Round 29 Circular High-Craft Windbell Town — Shared Interface Contract

**CRITICAL RULES FOR ALL WORKERS:**
1. NEVER modify any file outside `round29_circular_city/`, `data/round29/`, `shaders/round29_circular_city/`, `scenes/round29_circular_city/`, `tools/round29/`, or `启动第二十九轮环形晨风镇.bat`. Leave all R25/R26/R27/R28 files 100% untouched!
2. ZERO COPLANAR OVERLAPS (`>= 0.03m` separation on all adjacent/trim/floor/beam surfaces; NEVER put thin `0.028m` cobble overlays on top of another horizontal floor slab! Use clean disjoint polygons/rings!).
3. 100% SOLID COLLISIONS on every wall segment, corner post, counter, table, stove, anvil, bookshelf, bed, pew, bench, barrel, crate, fountain, wall parapet, rampart, bridge rail, ship hull, and tree trunk (`LAYER_SOLID = 2`, `LAYER_WALKABLE = 1`, `LAYER_GUARDRAIL = 32`, `LAYER_CAMERA_WALL = 16`).
4. Convention for building local space (`R29BuildingKit`):
   - Every building root `Node3D` is positioned at `center` with `rotation_degrees.y = yaw_deg`.
   - **Local `-Z` is the FRONT door facade facing inward toward the town center `(0, 0, 0)`!**
   - Verify:
     - `grand_tavern` at `(-26, 0, +24)`, `yaw_deg = +43°`: local `-Z` rotated by `+43°` around Y is `(-sin(43°), 0, -cos(43°))`... WAIT! In Godot right-handed Y-up:
       `Basis(Vector3.UP, rad) * Vector3(0, 0, -1) = Vector3(-sin(rad), 0, -cos(rad))`!
       Check: for `(-26, 0, +24)`, direction toward `(0, 0, 0)` is `(+26, 0, -24)` -> normalized `(+0.735, 0, -0.678)`.
       With `-sin(rad) = +0.735, -cos(rad) = -0.678` => `sin(rad) = -0.735, cos(rad) = +0.678` => **`rad = -47.3°`**!
     - Let's verify using standard Godot formula `atan2(dir_x, dir_z)` vs `-Z`:
       If local **FRONT = `+Z`**: `Basis(Vector3.UP, rad) * Vector3(0, 0, +1) = Vector3(sin(rad), 0, cos(rad))`!
       Then `yaw_deg = rad_to_deg(atan2(to_center.x, to_center.z))` ALWAYS points local `+Z` directly toward `(0, 0, 0)`!
       Let's verify ALL 10 buildings with **LOCAL FRONT = `+Z`** so there is ZERO sign confusion:
       - `to_center = Vector2(-cx, -cz)`, `yaw_deg = rad_to_deg(atan2(-cx, -cz))`:
         1. `grand_tavern (-26, +24)`: `atan2(+26, -24) = +132.7°` -> local `+Z` points NE `(+, -)` straight to `(0,0)`!
         2. `mia_bakery (+26, +23)`: `atan2(-26, -23) = -131.5°` -> local `+Z` points NW `(-, -)` straight to `(0,0)`!
         3. `hawk_smithy (-35, -2)`: `atan2(+35, +2) = +86.7°` -> local `+Z` points E `(+, +)` straight to `(0,0)`!
         4. `guild_hall (+36, -2)`: `atan2(-36, +2) = -86.8°` -> local `+Z` points W `(-, +)` straight to `(0,0)`!
         5. `alchemy_shop (-26, -23)`: `atan2(+26, +23) = +48.5°` -> local `+Z` points SE `(+, +)` straight to `(0,0)`!
         6. `windbell_atelier (+26, -23)`: `atan2(-26, +23) = -48.5°` -> local `+Z` points SW `(-, +)` straight to `(0,0)`!
         7. `aren_home (-48, +16)`: `atan2(+48, -16) = +108.4°` -> local `+Z` points ENE `(+, -)` straight to `(0,0)`!
         8. `windbell_chapel (-21, -49)`: `atan2(+21, +49) = +23.2°` -> local `+Z` points SSE `(+, +)` straight to `(0,0)`!
         9. `mayor_manor (+21, -49)`: `atan2(-21, +49) = -23.2°` -> local `+Z` points SSW `(-, +)` straight to `(0,0)`!
         10. `harbor_warehouse (+22, +45)`: `atan2(-22, -45) = -153.9°` -> local `+Z` points NNW `(-, -)` toward the harbor quay plaza `(0, +42)`! (Or face WNW `-105°` directly onto the open quay!)
   - **GOLDEN RULE: `R29BuildingKit.create_building(...)` ALWAYS puts the main front entrance on local `+Z` (`z = +depth/2`) AND computes `yaw_deg` directly from `face_target_xz` (default `Vector2(0, 0)`) using `rad_to_deg(atan2(target.x - cx, target.y - cz))`!** That guarantees mathematically 100% of doors face the plaza/street and NEVER face backwards into a cliff!

---

## Class 1: `R29Materials` (`res://scripts/round29_circular_city/r29_materials.gd`, `extends R27HD2DMaterials`)
- Overrides `_ensure_single_world_shaders()`, `_ensure_batch_world_shaders()`, `_ensure_batch_prop_shader()` to use **Smooth-Pixel Anti-Aliased** sampling (`filter_linear_mipmap_anisotropic` + fragment-level `pixel_aa_uv` sharp-bilinear filtering using `fwidth`, distance-attenuated normals `normal_strength <= 0.50`, `SPECULAR <= 0.14`, `ROUGHNESS >= 0.48`, ZERO raw `filter_nearest` shimmer!).
- Also provides `get_cutaway_world_mat(tex_key: String, uv_scale: Vector2, tint: Color, double_sided: bool = false, emissive: float = 0.0) -> ShaderMaterial` which uses `r29_world_smooth_pixel.gdshader` with `uniform float fade_alpha = 1.0;` (or smooth vertical cutaway slide + optional alpha fade, NO binary pops, NO screen-door dither).
- Additional circular geometry helpers (all CW front-facing, `add_col` generates exact rotated `StaticBody3D` shapes!):
  - `add_annulus_sector(parent: Node3D, node_name: String, center_y: float, r_inner: float, r_outer: float, thickness: float, ang0_deg: float, ang1_deg: float, segs: int, tex_key: String, tile_m: float = 4.0, tint: Color = Color.WHITE, add_col: bool = true, col_layer: int = 1, uv_radial: bool = false) -> MeshInstance3D`
    - Note: angle convention `ang_deg = 0` is `+X`, `90` is `+Z` (South), `-90` is `-Z` (North), `180` is `-X` (West); `x = r * cos(rad)`, `z = r * sin(rad)`.
    - Top surface is at EXACT `center_y`, bottom at `center_y - thickness`!
  - `add_curved_wall(parent: Node3D, node_name: String, base_y: float, radius: float, wall_thickness: float, height: float, ang0_deg: float, ang1_deg: float, segs: int, tex_key: String, tile_m: float = 4.0, tint: Color = Color.WHITE, add_col: bool = true, col_layer: int = 2, with_cap: bool = true, cap_tex: String = "curb_stone") -> Node3D`
    - Generates clean mitered non-overlapping curved wall + exact per-segment rotated `BoxShape3D` colliders on `col_layer`!
  - `add_solid_prop_box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, rot_deg: Vector3, tex_key: String, tile_m: float = 2.5, tint: Color = Color.WHITE, col_layer: int = 2, static_batch: bool = true) -> MeshInstance3D`
    - Creates a rotated box mesh AND an identically oriented `StaticBody3D` + `BoxShape3D` collider (never axis-aligned mismatch!).
  - `add_solid_cylinder(parent: Node3D, node_name: String, base_pos: Vector3, radius: float, height: float, tex_key: String, segs: int = 10, tile_m: float = 2.5, tint: Color = Color.WHITE, col_layer: int = 2, static_batch: bool = true) -> MeshInstance3D`

## Class 2: `R29BuildingKit` (`res://scripts/round29_circular_city/r29_building_kit.gd`, `extends RefCounted`)
- Represents a single fully-enterable, arbitrarily-rotated seamless cutaway building (`R29BuildingInstance` inner class or Dictionary handle).
- Primary factory:
  ```gdscript
  static func create_building(parent: Node3D, mats: R29Materials, cfg: Dictionary) -> Dictionary
  ```
  `cfg` keys:
  - `id: String`, `name_zh: String`, `center: Vector3`, `face_target_xz: Vector2` (default `Vector2.ZERO`; or explicit `yaw_deg: float`)
  - `width: float` (local X), `depth: float` (local Z), `wall_h: float` (1F eave height, e.g. `4.2..5.0`; or `7.6` for 2F tavern), `roof_h: float` (e.g. `2.4..3.2`)
  - `wall_tex: String`, `plinth_tex: String` (default `"stone_foundation"`), `floor_tex: String`, `roof_tex: String`
  - `door_width: float` (default `2.2`), `door_height: float` (default `2.6`), `door_x: float` (default `0.0`, on local `+Z` front wall)
  - `rear_door: bool` (optional rear door on `-Z`, default `false`)
  - `windows: Array[Dictionary]` — each `{ "wall": "front"|"back"|"left"|"right", "offset": float, "y": float, "w": float, "h": float }` (real pierced openings with glass & mullions! Zero wall Z-fighting!)
  - `has_second_floor: bool` (default `false`), `floor_2f_y: float` (local Y, e.g. `4.0`)
  - `cam_dist: float`, `cam_pitch_deg: float`, `cam_fov: float`
  - `sign_kind: String` (optional 3D hanging shop sign beside front door, e.g. `"tavern"`, `"bakery"`, `"smithy"`, `"alchemy"`, `"guild"`, `"general"`)
  - `has_chimney: bool`, `chimney_local_xz: Vector2`, `has_dormers: bool`
- Returned `b: Dictionary` handle exposes:
  - `b["root"]`: `Node3D` (at `center`, rotated by `yaw_deg`)
  - `b["interior_root"]`: `Node3D` (child of `root` — put all permanent 1F/2F furniture, props, stairs, interior lights here! Automatically kept visible when cutaway opens!)
  - `b["exterior_root"]`: `Node3D` (child of `root` — exterior porch lanterns, flowerboxes, etc.)
  - `b["wall_groups"]`: `{"front": Node3D, "back": Node3D, "left": Node3D, "right": Node3D, "roof": Node3D}` (upper wall cutaway groups above `0.55m` persistent stone wainscot; smoothly slide/reveal based on camera local angle when player is inside!)
  - `b["persistent_solid_body"]`: `StaticBody3D` (`LAYER_SOLID = 2`, holds ALL wall segments, corner posts, window sills, and furniture colliders — NEVER disabled on cutaway, so player can NEVER clip out through cut-away walls!)
  - `b["persistent_walk_body"]`: `StaticBody3D` (`LAYER_WALKABLE = 1`, floor slab + porch steps + 2F deck/stairs)
  - `b["local_to_world"]`: `Callable(local_pos: Vector3) -> Vector3`
  - `b["world_to_local"]`: `Callable(world_pos: Vector3) -> Vector3`
  - `b["door_world_pos"]`: `Vector3` (front threshold world pos)
  - `b["outside_entry_pos"]`: `Vector3` (`2.6m` outside front door on the plaza/road — guaranteed walkable!)
  - `b["inside_entry_pos"]`: `Vector3` (`2.4m` inside front door — guaranteed walkable!)
  - `b["center_world"]`: `Vector3`
  - `b["yaw_deg"]`: `float`
- Furniture helper methods on `R29BuildingKit` (ALL build in building-local space under `b["interior_root"]` AND automatically add exact rotated colliders into `b["persistent_solid_body"]` so 0% clipping!):
  - `static func add_furniture_box(b: Dictionary, mats: R29Materials, fname: String, local_center: Vector3, size: Vector3, tex_key: String, tile_m: float = 2.0, tint: Color = Color.WHITE, rot_y_deg: float = 0.0, add_col: bool = true, col_layer: int = 2) -> MeshInstance3D`
  - `static func add_table_set(b: Dictionary, mats: R29Materials, tname: String, local_base: Vector3, size_xz: Vector2, yaw_deg: float = 0.0, with_benches: bool = true, with_mugs: bool = false) -> void`
  - `static func add_counter(b: Dictionary, mats: R29Materials, cname: String, local_base: Vector3, length: float, depth: float, height: float, yaw_deg: float = 0.0, tex_key: String = "wood_oak_furniture") -> void`
  - `static func add_bookshelf(b: Dictionary, mats: R29Materials, sname: String, local_base: Vector3, width: float, height: float, yaw_deg: float = 0.0) -> void`
  - `static func add_bed(b: Dictionary, mats: R29Materials, bname: String, local_base: Vector3, yaw_deg: float = 0.0, quilt_tint: Color = Color.WHITE) -> void`
  - `static func add_hearth_fireplace(b: Dictionary, mats: R29Materials, hname: String, local_base: Vector3, yaw_deg: float = 0.0, scale_f: float = 1.0) -> OmniLight3D`
  - `static func add_indoor_chandelier(b: Dictionary, mats: R29Materials, lname: String, local_pos: Vector3, energy: float = 2.4, range_m: float = 11.0) -> OmniLight3D`
  - `static func add_barrel_cluster(b: Dictionary, mats: R29Materials, cname: String, local_base: Vector3, count: int = 3, yaw_deg: float = 0.0) -> void`
  - `static func add_crate_stack(b: Dictionary, mats: R29Materials, cname: String, local_base: Vector3, yaw_deg: float = 0.0) -> void`
  - `static func add_rug(b: Dictionary, mats: R29Materials, rname: String, local_base: Vector3, size_xz: Vector2, yaw_deg: float = 0.0, tint: Color = Color(0.76, 0.24, 0.20)) -> void` (NOTE: raised cleanly by `0.025m` thick slab from `y=0.0` to `y=0.025` OR recessed cleanly — wait: to satisfy `G_ZFIGHT_V2` >= 0.03m gap, rug top is at `y = 0.035m`, bottom at `y = 0.005m`, clearly a thick woven carpet with beveled curb look and zero Z-fight!)
  - `static func add_interior_stair(b: Dictionary, mats: R29Materials, sname: String, local_start: Vector3, local_end: Vector3, width: float, steps: int = 12) -> void`
- Per-frame update:
  - `static func update_building_state(b: Dictionary, player_pos: Vector3, party_pos: Array[Vector3], cam_pos: Vector3, dt: float) -> Dictionary`
    - Smoothly opens automatic double doors when any party member is within `2.8m` (disabling door-leaf solid collider when `open_ratio >= 0.15`, re-enabling when closed).
    - Detects `in_building` in building-local space (`|lx| <= width*0.5 - 0.12`, `|lz| <= depth*0.5 - 0.12`, `ly in [-0.5, wall_h + roof_h]`) with `0.35m` hysteresis.
    - When inside, computes camera position in building-local space `(cam_lx, cam_ly, cam_lz)` and smoothly reveals **the roof + whichever 1–2 walls lie between the camera and the building center** (never hiding the back walls behind the player so the interior feels rich, cozy, and framed, while the camera NEVER gets blocked by any exterior wall!).
    - Returns standard state dict:
      `{ "in_seamless_interior": bool, "building_id": String, "room_title": String, "floor_idx": int, "recommended_cam_dist": float, "recommended_cam_pitch": float, "recommended_cam_fov": float, "indoor_blend": float, "any_near_door": bool, "active_cam_blocker_rid": RID }`

## Class 3: Builder Interface (`R29CircularTerrainBuilder`, `R29InnerBuildingsBuilder`, `R29OuterBuildingsBuilder`)
Each builder is a `Node` exposing:
- `build(world_root: Node3D, mats: R29Materials, contract: Dictionary) -> void`
- `step_animations(dt: float) -> void`
- `get_npc_anchors() -> Array[Dictionary]`
- `get_shop_anchors() -> Array[Dictionary]`
- `get_interact_anchors() -> Array[Dictionary]`
- `get_audit_items() -> Array[Dictionary]`
- (Building builders only): `get_buildings() -> Array[Dictionary]`, `update_buildings_state(player_pos: Vector3, party_pos: Array[Vector3], cam_pos: Vector3, dt: float) -> Dictionary`, `get_camera_exclude_rids() -> Array[RID]`
- (Terrain builder only): `get_pigeon_anchors() -> Array[Vector3]`, `get_windmill_blade_clearance_m() -> float`
