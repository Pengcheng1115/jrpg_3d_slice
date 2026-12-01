# Windbell Hamlet (晨风镇物语) — Style & Technical Pipeline Guide v3.0

> Version v3.0 (Round 4 Part 2 Locked Production Spec)
> Scope: Full pre-rendered FF9-style town (7 fixed cameras + 2560x1440 Real-ESRGAN backgrounds + 4 local looping animations + automated clearance/lighting audit), FF9 overhead speech bubbles + 5x4 2D expression portraits, 100% AI-generated `2048x2048` PBR characters & monsters (`v3_*_ai.glb`, 0 KayKit characters/monsters in gameplay), mandatory Rule #3 Concept-vs-3D visual recognition gate, and full 3D grassland battle upgrade (`>= 60 FPS` @ 1080p RTX 3060 Laptop).

---

## 1. Engine, Render Target & Visual Philosophy

- **Engine & Renderer**: `Godot 4.7.2.stable` (`Forward+`, `ACES` tone mapper, SSAO, Glow, depth/volumetric fog, `4x MSAA + FXAA` in 3D Battle).
- **Performance Floor**: `>= 60 FPS` sustained at `1920 x 1080` on Windows RTX 3060 Laptop (16GB RAM) across both Town and Battle scenes.
- **2-Tier Hybrid Rendering Strategy**:
  1. **Town Exploration (Morningwind Plaza — 7 Fixed Cameras)**: Hybrid FF9 pre-rendered painted backgrounds (`2560 x 1440` lossless PNG) paired with Blender-exported exact camera frustums, invisible shadow-receiving walkbox collision/proxy geometry, live 3D rotating/animated background props, and real-time lit `v3_*_ai.glb` characters (`0.74x` scale).
  2. **Grassland Battle**: Full real-time 3D scene (`Terrain3D` + ridge-trimmed `GrassFieldManager` + `210` wildflower MultiMesh clusters + foreground moss rocks/shrubs + Real-ESRGAN `2560 x 1440` distant horizon panorama dome + `ff9_cloud_sky.gdshader` + Forward+ volumetric fog). Allies stay fixed on the right (`-X` facing), enemies on the left (`+X` facing); all turn-based logic, stats, skills, items, and shared Limit Break remain intact.

---

## 2. Pre-Rendered Town Pipeline (7 Fixed Cameras + Real-ESRGAN + Local Loops)

### 2.1 Whitebox-to-AI Background Calibration & Upscaling
1. **Whitebox Reference Passes**: Export from Blender whitebox per camera (`cam_01_plaza_main` .. `cam_07_windmill_terrace_ne`):
   - `clay` (exact sun lighting direction `L_cam`), `lineart`, `depth`, and semantic `occluder` masks.
   - **Dynamic Prop Isolation (`set_whitebox_export_mode(true)`)**: Hide movable foreground elements (windmill blades, clothesline banners, particle smoke/leaves) during background export so baked paintings remain clean without double-ghosted blades or frozen cloth.
2. **Repaint & Alignment**: Nano Banana / Imagen repaint guided by `clay + lineart + target concept`, explicitly matching `L_cam` shadow/highlight side per camera (achieving `line_edge_recall_within_3px >= 0.97` and `occluder_edge_recall_within_3px >= 0.97` across `cam_01..07`).
3. **Real-ESRGAN `2560 x 1440` Lossless Upscale (`tools/upscale_realesrgan.py`)**:
   - Model: `realesrgan-x4plus-anime` on RTX 3060 Vulkan GPU (`1376x768 -> 4x 5504x3072 -> area-downsample 2560x1440` lossless PNG, Godot `compress/mode = 0`), replacing Lanczos upscaling.
   - Eliminates blocky lineart Stair-stepping (`+42%..+60%` `p95` gradient sharpness gain observed on `cam_01..04`; `+11.45%` on `grassland_panorama_bg.png`).

### 2.2 Four Local Looping Background Animations (`ff9_local_bg_anims.gd`)
1. **Water Ripples & Caustics**: `ff9_water.gdshader` animated flow & caustic highlights on central fountain basins and blacksmith quenching trough.
2. **Real-Time 3D Windmill Blades**: Actual 3D rotor node rotating at `windmill_speed_deg = 36.0 deg/s` (`rotate_z`) mounted seamlessly over blade-free `cam_01`, `cam_03`, and `cam_07` painted towers.
3. **Canopy, Leaves & Clotheslines**: Gentle oak crown cluster sway, falling leaf sprites, and swaying `ClotheslineBanners` strips across South Avenue (`cam_04`) and Inn Courtyard (`cam_05`).
4. **Chimneys & Blacksmith Hearth**: Soft rising painted chimney smoke puffs (Inn, Bakery, Blacksmith) plus pulsing forge `OmniLight3D` (`1.25 .. 2.35` energy) and rising ember particles (`cam_06`).

### 2.3 Automated Town Camera Audit (`tools/audit_town_cameras.py`)
Every camera must pass both automated checks before acceptance:
- **Check A — Walkable Corridor Clearance**: Sample walkmesh + bench/lamp/tree/wall colliders onto a `0.05 m` grid and compute Euclidean Distance Transform (`EDT`). Minimum passable width must be `>= 0.85 m` with `0` pinch traps. Verified `7 / 7 PASS` (`1.100 m .. 2.400 m`, `0` traps).
- **Check B — Lighting Direction Alignment**: Compare IRLS Lambertian surface normal shading + cast ground shadow angle against whitebox `clay` sun direction in camera space. Requires angular error `<= 22.0 deg` and horizontal `x_sign_match == true`. Verified `7 / 7 PASS` (`3.67 deg .. 21.12 deg`, all `x_sign_match = true`).

---

## 3. Dialogue UX: FF9 Overhead Speech Bubbles + 2D Expression Portraits

- **Camera Discipline**: No 3D close-up zoom/push-in during NPC conversation (`cam_stationary = true`, `cam_dist = 0.0 m`). Fixed camera frame stays anchored.
- **Overhead Speech Bubble**: Tail anchors dynamically above the speaking NPC/character's world position with crisp dark panel & warm gold border matching UI theme.
- **2D Expression Portraits (`assets/portraits/*.png`, `5 x 4 = 20`)**:
  - Characters: `aren`, `lina`, `baron`, `morris`, `mia`.
  - 4 expressions per character matching target concept art & `#F6D5BC` warm skin tone: `0` Normal (普通), `1` Smile (笑), `2` Surprised (惊讶), `3` Angry (生气).
  - Source resolution `512 x 512`, displayed at `112 x 112` inside the bubble (`placeholder = false`). All original Morris/Mia `4 + 4` Chinese dialogue lines remain verbatim.

---

## 4. Full AI 3D Character & Monster Pipeline (`v3_*_ai.glb`, 0 KayKit Units)

All 9 playable/NPC/monster characters (`aren, lina, baron, morris, mia, wolf, skeleton_warrior, skeleton_mage, slime`) are generated via `Hunyuan3D-2.1` (Colab L4 Python 3.10 `/content/hy310` native `hy3dpaint`) with embedded `2048 x 2048` PBR textures, zero external URIs, and zero Blender 2D UV projection hacks (`blender_2d_projection_used = false`).

### 4.1 De-Lighting & Palette Calibration (`delight_and_skin_fix.py`)
- Export flag strictly locks `--shadow-lift 0.0` (eliminating flat milky washed-out diffuse lifts).
- **Humanoids (`aren, lina, baron, morris, mia`)**:
  - 3D-guided domain-masked Retinex unifies sunlit & shadowed skin pixels into `#F6D5BC` (`SKIN_BASE`), `#ECC0A3` (`SKIN_WARM`), `#DFB193` (`SKIN_MIN`), strictly protecting eyes, eyebrows, lips, and hair strands (including hairline/forehead coverage up to `Z <= 2.15` on low-saturation silver/white hair so no dark orange forehead band remains).
  - Mounted onto KayKit 41-bone `Rig_Medium`, 14 lowercase/standard animation tracks, `17,200 - 17,758` tris, displayed in-world at `0.74x` (`1.67 m - 1.81 m`).
- **Skeletons (`skeleton_warrior`, `skeleton_mage`)**:
  - **Never** use humanoid flesh `#F6D5BC`. Use neutral ivory bone palette `#EFE9DB` (`BONE_BASE`) to `#CFC6B2` (`BONE_MIN`).
  - **Cavity Protection (`protect_feat`)**: Dark anatomical cavities (`v_val < 0.24`) inside skull eye sockets, nasal cavity, tooth seams, and torso intercostal ribcage/pelvic gaps are strictly protected (`protected_features_max_delta = 0.0`) so shadow-lift never turns hollow black eye sockets or rib gaps grey.
  - Steel helmets, bronze pauldrons, belts, and purple/gold mage robes are excluded from bone calibration; KayKit weapons (`Skeleton_Blade` + `Skeleton_Round_Shield` / `Skeleton_Staff`) mount cleanly on `handslot.r/l` (`18,157` / `18,719` tris, 41 bones, 14 tracks).
- **Slime (`rig_ai_slime.py`)**:
  - Concept uses a `22 deg` slightly elevated 3/4 plump dome render to avoid single-view depth stretch (`depth/height = 0.903` raw -> `0.961` rigged, zero tail, upright 2-leaf sprout pointing `+Y`).
  - Hue-preserving Retinex brighten on teal jelly (`#098970` range), eye protection mask, `13,500` tris, `TARGET_HEIGHT_M = 0.92 m`, 4-bone elastic jelly rig (`Root -> SquashBase -> BodyTop -> LeafTip`), 5 baked animations (`idle, walk, attack, hit, death`).
- **Quadruped Wolf (`rig_quadruped_wolf.py`) — Honest Benchmark**:
  - Experiment A (Blender `ARMATURE_AUTO`): failed completely on raw un-welded UV-seamed AI mesh (`11,950 / 100%` zero-weight Bone Heat fail, `94.16%` leg tear), and leaked `5.81%` (`105` verts) cross-leg weight + `435` head/tail bleed even on welded manifold geometry.
  - Experiment B (Production): Anatomical zonal separation + capsule distance fallback + `2,874` UV seam vertex weight synchronization -> **`0.0%` zero-weight, `0.0%` cross-leg leak, `0` head/tail bleed** across 23 bones & 5 animations (`17,200` tris), followed by `1.18x` grey fur midtone calibration (`fur_after = [124.0, 127.9, 138.1]`) for crisp silhouette clarity under ACES.

### 4.2 Mandatory Rule #3 Gate: Concept-vs-3D Visual Recognition Audit
- **Hard Rule (`tools/build_concept_vs_3d_visual_audit.py`)**: Technical metrics (polycount, `2048x2048` UVs, `0` non-manifold edges) NEVER suffice as pass.
- Every model must pass side-by-side human/visual inspection comparing 2D concept front art against rendered 3D `Idle` front (`+90 deg` side view included for non-humanoids) answering `"Can you recognize what character/monster it is at a single glance?"`.
- V1 skeletons (too soldier/witch-like without exposed ribs/sockets) and V1 slime (`3.228x` horizontal whale-stretch) failed this gate and were redesigned & regenerated on Colab L4 until all `9 / 9` final `v3_final_rigged` assets passed.

---

## 5. Full 3D Grassland Battle Upgrade (`battle_visual_upgrader.gd` + `battle_controller.gd`)

- **Allies (Right `-X` Facing)**: `v3_baron_ai.glb`, `v3_aren_ai.glb`, `v3_lina_ai.glb` (`0.74x`, `_compute_body_mesh_aabb()` ground alignment ignoring bone-attached weapons).
- **Enemies (Left `+X` Facing)**: `v3_slime_ai.glb`, `v3_skeleton_mage_ai.glb`, `v3_skeleton_warrior_ai.glb`, with `v3_wolf_ai.glb` supported in `MONSTER_V3_CANDIDATE_MODELS` (`spawn_candidate_v3_monster()`). Zero active `v2_*` KayKit units remain in gameplay.
- **Silhouette & Horizon Discipline**: Distant hill ridges keep clean silhouettes via `GrassFieldManager` shader height/flank/distance fade (`ridge_h_fade`, `back_fade`, `fade_start = 20.5 m`, `fade_end = 27.5 m`), paired with `Terrain3D`, `210` wildflower clusters, mossy foreground boulders, Real-ESRGAN `2560 x 1440` panorama dome, `ff9_cloud_sky.gdshader`, and `4x MSAA + FXAA`.
