# Windbell Hamlet (Morningwind Hamlet) — 3D JRPG Technical & Art Style Guide (v2.0 Locked)

> Version Note: v2.0 supersedes v1.1 for Round 2 visual overhaul. Asset production transitions from "procedural Blender primitive scripts" to **"KayKit + Tiny Treats Free CC0 Asset Packs + Colab AI (TRELLIS.2 / Hunyuan3D 2.1) for Missing Non-Humanoid Monsters + Quaternius Legacy CC0 Monsters + Unified Cel-Shading & Post-Processing"**. All turn-based combat stats/mechanics and Chinese NPC dialogue logic remain strictly unchanged.

---

## 1. Project Scope & Round 2 Tech Stack

- **Engine**: `Godot 4.7.2.stable` (`Forward+` renderer, GDScript)
- **Asset Pipeline**:
  1. **Primary Packs (Free CC0 1.0)**: **KayKit** free packs (`Adventurers`, `Skeletons`, `Medieval Builder`, `Medieval Hexagon`, `Forest Nature`, `Dungeon Remastered`, `Fantasy Weapons Bits`, `RPG Tools Bits`, etc.) + **Tiny Treats** free packs (`Pretty Park`, `Baked Goods`, `House Plants`, `Pleasant Picnic`, etc.).
  2. **AI Gap-Filling (TRELLIS.2 / Hunyuan3D 2.1)**: Generates missing non-humanoid monsters (Slime) and benchmark props from unified concept sheets, cleaned automatically via Blender 5.2.1 (decimation, de-lighting, KayKit palette quantization, skeletal rigging, and animation baking).
  3. **Legacy CC0 Integration**: Quaternius legacy CC0 `Slime` and `Bat` scaled to KayKit proportions, opaque-fixed, palette-aligned, and rendered through the unified toon shader.
  4. **Blender 5.2.1 Post-Processing**: Strips overlapping multi-weapons on raw KayKit characters, generates matching low-poly hair/beards/aprons, repaints eyes/outfits, and packs self-contained `.glb` files.
- **Terrain & Foliage**:
  - **Terrain3D v1.1.0-stable** GDExtension (verified compatible with Godot 4.7.2, scripted heightmap import via `import_images`, `FullGame` collision, and custom `jrpg_terrain_4layer.gdshader` override).
  - **MultiMesh Dynamic Grass**: `GrassFieldManager` + `jrpg_grass_multimesh.gdshader` with 4x4 chunk culling and distance scaling.
- **Performance Target**: Windows RTX 3060 Laptop (16GB RAM), `1920 x 1080` at `>= 60 FPS` with SSAO + Glow + ACES + Fog + Battle DoF + MultiMesh Grass enabled.

---

## 2. World Scale, Proportions & Character Pipeline

- **World Scale**: `1 Godot Unit = 1 Meter (1.0 m)`, Y-up.
- **Chibi Proportions**: Adopts KayKit's **`~2.1` head-to-body ratio** (`1.94 - 2.25` heads, rounded chunky SD stylized silhouette).
- **In-Game Scaling**: Raw KayKit humanoids (`2.18 m - 2.31 m`) normalize to `~1.65 m - 1.78 m` (`~0.74x` scale), matching human-scale `Medieval Builder` houses (door height `2.6 m - 3.2 m`), `Forest Nature` trees (`3.8 m - 5.2 m`), and `Tiny Treats` props. Non-humanoid slimes normalize to `0.85 m - 0.95 m` height.
- **3 Character Expansion Methods** (on KayKit `Rig_Medium` 41 bones):
  1. Shared atlas color remapping (recoloring armor, cloaks, robes, aprons).
  2. Modular equipment & prop swapping (`handslot.l/r`, `head`, `chest`: swords, shields, staves, spellbooks, walking canes, bread baskets, hats, capes).
  3. Scripted KayKit-style hair/beard/apron geometry + painted expressive eyes/faces on UV atlases.
- **Unified Animation Aliases**: Native 76/95 KayKit clips preserved alongside standardized lowercase aliases (`idle`, `walk`, `run`, `attack`, `cast`, `hit`, `death`) resolved seamlessly by `MaterialStylizer`.

---

## 3. Unified Master Palette, Toon Shader & Outlines

- **Color Harmony**: Warm storybook palette anchored to KayKit textures — meadow grass (`#6AB04B` - `#88CA65`), sunlit dirt (`#C29B6B`), cobble/sandstone (`#BFB6A8`, `#DECBB1`), wildflower accents (`#F5DA6B`, `#FFF7E4`, `#8ACCEE`, `#EA8370`), hero cobalt (`#2E5EAA`), madder crimson (`#C93B4B`), brass gold (`#E5AE3C`), warm umber ink (`#2A1E1B`), and cool-violet shadow tint (`#6E6278`).
- **Unified Toon Shader (`jrpg_toon.gdshader`)**:
  - Preserves each model's `albedo_tex` detail while applying subtle saturation/brightness alignment (`sat_adjust`, `val_adjust`, including de-darkened shadow lift for AI assets).
  - Enforces `Metallic = 0.0`, `Roughness >= 0.86`, `Specular = 0.10`.
  - Two-step cel lighting: `smoothstep(0.02, 0.14, ndotl) * ATTENUATION`, shadow floor `0.56` mixed `22%` with `#6E6278`, plus subtle lit-side Fresnel Rim Light.
- **Tuned Outlines (`jrpg_outline.gdshader`)**:
  - Color locked to `#2A1E1B` (Warm Umber Ink).
  - Characters & Monsters: **`0.006 m`**
  - Buildings: **`0.010 m`**
  - Props: **`0.007 m`**
  - Terrain & Grass: No outline pass.

---

## 4. Terrain3D 4-Layer Ground & MultiMesh Grass Sea

- **Terrain3D v1.1.0 + `jrpg_terrain_4layer.gdshader`**:
  - `region_size = 256`, `vertex_spacing = 0.5 m` (256m x 256m total span across 4 regions).
  - Flat playable pads for central plaza, avenues, northeast terrace, and building footprints (`y = 0.0`), smoothly transitioning into rolling perimeter hills (`0.5 m - 9.0 m` in Town; `1.5 m - 11.5 m` around Battle arena).
  - 4 stylized layers: Grass Meadow, Sunlit Dirt Trail, Cobblestone/Gravel, and Wildflower Meadow, blended with dual-frequency value noise (`0.075` and `0.24`), rotated dual-UV anti-tiling, and slope triplanar rock/dirt accents.
- **MultiMesh Grass (`GrassFieldManager` + `jrpg_grass_multimesh.gdshader`)**:
  - 6-blade crossed curved tufts in `4 x 4` spatial frustum-culled chunks; excluded strictly from stone plaza, paths, terrace, and building interiors.
  - **Root-to-Ground Match**: Blade roots sample identical `tex_grass`, `tex_flower`, macro noise `value_noise(p * 0.075)`, skyward unflipped normals (`FRONT_FACING` correction), and identical two-step `void light()` so roots fuse invisibly into the terrain, transitioning upward to sunlit green tips (`#8CD858`).
  - **Wind, Trampling & Distance Fade**: Dual-wave wind sway; `1.15 m` radial flattening + downward bend around all active `player_positions[12]` with smooth spring-back; smooth shrink/fade across `26.0 m - 36.0 m`.

---

## 5. Lighting, Post-Processing & Scene Cameras

- **Post-Processing (`SceneEnvironmentHelper`)**:
  - `DirectionalLight3D`: pitch `-46 deg`, yaw `32 deg`, `#FFF4DE`, energy `1.08`, 2048px soft 4-split shadows.
  - `WorldEnvironment`: **`SSAO`** (`enabled=true, radius=1.15, intensity=1.35`), **`Glow`** (`enabled=true, intensity=0.26, bloom=0.05, hdr_threshold=1.12`), **`ACES` Tone Mapping** (`TONE_MAPPER_ACES, exposure=1.00, white=1.25`), and **`Depth Fog`** (`FOG_MODE_DEPTH`, `#D6EEF9`, `68-185 m` town / `32-115 m` battle).
  - **Battle Camera Far DoF**: `CameraAttributesPractical` with `dof_blur_far_enabled = true`, `dof_blur_far_distance = 19.0 m`, `dof_blur_far_transition = 14.0 m`, `dof_blur_amount = 0.065`.
- **Morningwind Town Camera (Zoomed In)**:
  - `CAM_DISTANCE = 6.2 m`, `CAM_PITCH_DEG = -28.0 deg`, `CAM_FOV = 40.0 deg`, `Yaw = 0.0 deg` locked (more than `2.0x` character screen height compared to Round 1's `13.5 m`).
- **Independent Grassland Battle Map & Camera**:
  - Standalone wildflower meadow and rolling hills (zero town walls/gate/houses).
  - Right Allies (`-X` facing): `v2_baron`, `v2_aren`, `v2_lina`. Left Enemies (`+X` facing): `v2_skeleton_warrior`, `v2_skeleton_mage`, `ai_slime_clean`.
  - Battle Camera: `pos = Vector3(0.0, 2.95, 9.6)`, `look_at = Vector3(0.0, 0.85, 0.0)`, `FOV = 42.0 deg` (combatants ~1/4 screen height, full squad framed).

---

## 6. Acceptance Criteria

- `1920 x 1080` real-time `>= 60 FPS` in both Town and Grassland Battle on RTX 3060 Laptop.
- Town protagonist screen height at least `2x` Round 1; battle characters `~1/4` screen height on standalone grassland.
- Zero purple/missing textures, zero inverted normals, zero floating/sinking assets, zero grass clipping inside buildings/plaza, and 100% intact combat + Chinese dialogue flow.
