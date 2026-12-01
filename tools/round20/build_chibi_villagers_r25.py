#!/usr/bin/env python3
"""Build 8 Round 20 Stage 2.5 Chibi Modular Voxel Villagers (2.5~2.9 Head-Body Ratio).

Reuses ModularVoxelCharacter, VoxelPart, sculpt_chibi_v2_head, and PaletteV5
at unified VOXEL_SIZE_M = 0.04m, facing +Z, grounded strictly at y = 0.0, with
out_of_palette == 0 and natural asymmetric arm/head rest poses & props.

Outputs:
  - Specs (.vox + rig_spec.json): assets/voxel_r11_specs/<id>/
  - GLBs, .meta.json, and villagers_summary.json:
    godot_project/assets/round20_stage25/villagers_chibi/
"""

from __future__ import annotations

import argparse
import json
import struct
import sys
import time
from pathlib import Path
from typing import Any

TOOLS_R20_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = TOOLS_R20_DIR.parent.parent
TOOLS_R11_DIR = PROJECT_ROOT / "tools" / "voxel_r11"
for _p in (str(TOOLS_R20_DIR), str(TOOLS_R11_DIR)):
    if _p not in sys.path:
        sys.path.insert(0, _p)

from build_chibi_cast_r20 import (  # noqa: E402
    CHIBI_STRIDE_SPEC,
    REQUIRED_HUMANOID_PARTS,
    _add_chibi_humanoid_skeleton,
    sculpt_chibi_arm_pair,
    sculpt_chibi_leg_pair,
    sculpt_chibi_v2_head,
)
from modular_voxel_builder import (  # noqa: E402
    ModularVoxelCharacter,
    VoxelPart,
    _inspect_hierarchical_glb,
    _quat_from_euler_xyz,
    check_6_connected_dict,
)
from voxel_mesh_core import PaletteV5, VOXEL_SIZE_M, load_palette  # noqa: E402


SPECS_ROOT = PROJECT_ROOT / "assets" / "voxel_r11_specs"
DEFAULT_OUT_DIR = PROJECT_ROOT / "godot_project" / "assets" / "round20_stage25" / "villagers_chibi"


def _sculpt_hair_dome(
    head: VoxelPart,
    *,
    y_bottom: int,
    y_top: int,
    main_col: str,
    back_col: str,
    half_w: int = 7,
    half_d: int = 6,
    ear_y: int = 23,
    skin_main: str = "skin_warm",
    skin_shd: str = "skin_shadow",
) -> None:
    """Create a smooth rounded volumetric rear/crown hair dome and keep side ears clear."""
    scale_x = half_w / 7.0
    scale_z = half_d / 6.0
    head.fill_ellipsoid(
        0.0,
        0.5 * (y_bottom + y_top) - 0.5,
        -2.3 * scale_z,
        7.5 * scale_x,
        0.5 * (y_top - y_bottom) + 0.3,
        4.8 * scale_z,
        back_col,
        y_min_clip=y_bottom,
        y_max_clip=y_top - 2,
    )
    head.fill_ellipsoid(
        0.0,
        float(y_top) - 3.2 * (half_w / 7.0),
        -0.5 * scale_z,
        7.7 * scale_x,
        3.9 * (half_w / 7.0),
        6.5 * scale_z,
        main_col,
        y_min_clip=max(y_bottom, y_top - 6),
        y_max_clip=y_top,
    )
    ear_x = half_w + 1
    head.carve_box(-ear_x, y_bottom, 0, -(half_w - 1), min(y_top - 2, y_bottom + 4), 2)
    head.carve_box(half_w - 1, y_bottom, 0, ear_x, min(y_top - 2, y_bottom + 4), 2)
    for ey_cur in range(ear_y, ear_y + 3):
        head.set_sym(ear_x, ey_cur, 0, skin_shd if ey_cur == ear_y else skin_main)
        head.set_sym(ear_x, ey_cur, -1, skin_shd if ey_cur == ear_y else skin_main)


def _sculpt_bangs_parted(
    head: VoxelPart,
    *,
    y_brow_top: int,
    z_front: int,
    half_w: int,
    col_main: str,
    col_hi: str | None = None,
    center_gap: bool = False,
) -> None:
    """Sculpt natural curved bangs framing the chibi forehead above the eyes."""
    hi = col_hi or col_main
    w_in = half_w - 2
    head.fill_box(-w_in, y_brow_top + 1, z_front - 2, w_in, y_brow_top + 3, z_front - 1, col_main)
    head.fill_box(-w_in, y_brow_top, z_front - 1, w_in, y_brow_top + 2, z_front, col_main)
    for dx in range(-w_in, w_in + 1):
        if center_gap and dx in (-1, 1):
            continue
        if not center_gap and dx in (-2, 2):
            continue
        head.set(dx, y_brow_top - 1, z_front, hi if dx == 0 else col_main)
    head.set(0, y_brow_top - 2, z_front, hi)
    head.set(-w_in, y_brow_top - 2, z_front - 1, col_main)
    head.set(w_in, y_brow_top - 2, z_front - 1, col_main)
    for side in (-1, 1):
        # Cover outer skull temple above ears (x = +/-half_w) + cheek-framing sideburn locks
        head.fill_box(side * half_w, y_brow_top - 5, -1, side * half_w, y_brow_top + 1, 2, col_main)
        head.fill_box(side * (half_w - 1), y_brow_top - 6, z_front - 3, side * (half_w - 1), y_brow_top + 1, z_front - 2, col_main)
        head.set(side * (half_w - 1), y_brow_top - 7, z_front - 2, hi)


def _sculpt_adult_skirt_torso(
    t: VoxelPart,
    *,
    bodice_col: str,
    skirt_col: str,
    skirt_hem_col: str | None = None,
    apron_col: str | None = None,
    collar_col: str = "plaster_cream",
    belt_col: str = "walnut_timber",
    skirt_bottom_y: int = 5,
    flared: bool = True,
) -> None:
    """Build a crisp tunic/dress bodice + skirt on Part_torso."""
    t.fill_chamfer_box(-4, 4, 11, 18, -2, 2, bodice_col, bevel_xz=True)
    for y in range(skirt_bottom_y, 11):
        hw = 5 if (flared and y <= skirt_bottom_y + 2) else 4
        hd = 3 if (flared and y <= skirt_bottom_y + 2) else 2
        col = skirt_hem_col if (skirt_hem_col is not None and y == skirt_bottom_y) else skirt_col
        t.fill_chamfer_box(-hw, hw, y, y, -hd, hd, col, bevel_xz=True)

    # Belt / waist sash
    t.fill_chamfer_box(-4, 4, 11, 12, -2, 2, belt_col, bevel_xz=True)

    # Optional crisp apron covering front
    if apron_col is not None:
        for y in range(skirt_bottom_y + 1, 16):
            z_a = 3 if y <= 10 else 2
            w_a = 3 if y <= 12 else 2
            t.fill_box(-w_a, y, z_a, w_a, y, z_a, apron_col)
        # Apron tie bow on back
        t.fill_box(-1, 11, -3, 1, 12, -3, apron_col)
        t.set_sym(2, 11, -3, apron_col)

    # Neat collar + neck base
    t.fill_box(-2, 17, 2, 2, 18, 3, collar_col)
    t.set(0, 17, 3, bodice_col)
    t.fill_box(-3, 18, -2, 3, 19, -1, bodice_col)


def _apply_glb_pose_rotations(
    glb_path: Path,
    rotations_deg: dict[str, tuple[float, float, float]],
    palette: PaletteV5,
) -> dict[str, Any]:
    """Patch rest node rotations in an exported GLB 2.0 and re-verify world AABB & palette."""
    raw = glb_path.read_bytes()
    j_len, j_type = struct.unpack("<II", raw[12:20])
    if j_type != 0x4E4F534A:
        raise ValueError(f"Missing JSON chunk in {glb_path}")
    doc = json.loads(raw[20 : 20 + j_len].decode("utf-8"))
    bin_chunk = raw[20 + j_len :]

    for nd in doc.get("nodes", []):
        nm = nd.get("name")
        if nm in rotations_deg:
            rx, ry, rz = rotations_deg[nm]
            nd["rotation"] = [round(v, 6) for v in _quat_from_euler_xyz(rx, ry, rz)]

    jb = json.dumps(doc, separators=(",", ":"), ensure_ascii=True).encode("utf-8")
    pad = (-len(jb)) % 4
    if pad:
        jb += b" " * pad
    total_len = 12 + 8 + len(jb) + len(bin_chunk)
    out = struct.pack("<III", 0x46546C67, 2, total_len) + struct.pack("<II", len(jb), 0x4E4F534A) + jb + bin_chunk
    glb_path.write_bytes(out)
    return _inspect_hierarchical_glb(glb_path, palette)


# ---------------------------------------------------------------------------
# 1. Villager 01: Traveler (蓝背心白袖旅人男子 — matches C2_03 foreground walker)
# ---------------------------------------------------------------------------
def build_villager_01_traveler(pal: PaletteV5) -> tuple[ModularVoxelCharacter, dict[str, tuple[float, float, float]]]:
    char = ModularVoxelCharacter(
        "villager_01_traveler",
        rig_type="humanoid",
        palette=pal,
        root_node_name="voxel_villager_01_traveler",
        stride_spec=dict(CHIBI_STRIDE_SPEC),
    )
    p = _add_chibi_humanoid_skeleton(char)

    # Staggered mid-stride trousers & cuffed boots (both firmly at y=0)
    sculpt_chibi_leg_pair(
        p["upper_leg_l"],
        p["lower_leg_l"],
        p["upper_leg_r"],
        p["lower_leg_r"],
        hip_x=3,
        hip_y=9.5,
        knee_y=5.0,
        boot_h=4,
        thigh_col="deep_espresso",
        shin_col="deep_espresso",
        boot_col="oak_mid",
        cuff_col="oak_light",
        sole_col="umber_shadow",
        slim_leg=False,
    )
    # Add natural forward/back boot stride offset in voxels while keeping y=0 grounded
    p["lower_leg_l"].fill_box(2, 0, 2, 4, 2, 3, "oak_mid")
    p["lower_leg_l"].fill_box(2, 0, 2, 4, 0, 3, "umber_shadow")
    p["lower_leg_r"].carve_box(-4, 0, 2, -2, 2, 2)
    p["lower_leg_r"].fill_box(-4, 0, -2, -2, 2, -1, "oak_mid")
    p["lower_leg_r"].fill_box(-4, 0, -2, -2, 0, -1, "umber_shadow")

    # Blue vest over white rolled shirt + satchel strap + compact travel bedroll on back
    t = p["torso"]
    t.fill_chamfer_box(-4, 4, 9, 18, -2, 2, "royal_navy", bevel_xz=True)
    t.fill_box(-1, 12, 2, 1, 18, 3, "ivory_bone")  # white shirt front
    t.fill_box(-3, 12, 3, -2, 17, 3, "sky_dress_blue")  # vest lapels
    t.fill_box(2, 12, 3, 3, 17, 3, "sky_dress_blue")
    t.fill_chamfer_box(-4, 4, 10, 11, -2, 2, "walnut_timber", bevel_xz=True)
    t.set(0, 10, 3, "brass_gold")
    t.set(0, 11, 3, "brass_gold")
    # Diagonal shoulder strap + cozy backpack/bedroll on back for rich back silhouette
    for i in range(6):
        t.set(-3 + i, 17 - i, 3, "oak_mid")
    t.fill_chamfer_box(-3, 3, 11, 17, -4, -3, "oak_mid", bevel_xz=True)
    t.fill_box(-3, 17, -4, 3, 18, -3, "baron_olive_armor")  # rolled blanket
    t.fill_box(-3, 18, -2, 3, 19, -1, "royal_navy")

    sculpt_chibi_arm_pair(
        p["upper_arm_l"],
        p["lower_arm_l"],
        p["upper_arm_r"],
        p["lower_arm_r"],
        sleeve_col="ivory_bone",
        pauldron_col="sky_dress_blue",
        pauldron_trim_col="royal_navy",
        forearm_col="ivory_bone",
        cuff_col="oak_light",
        bracer_col=None,
        hand_col="skin_warm",
    )

    h = p["head"]
    sculpt_chibi_v2_head(
        h,
        y_neck=19,
        y_chin=20,
        y_crown=34,
        half_w=7,
        half_d=6,
        iris_dark="chestnut_dark",
        iris_bright="bakery_amber",
        brow_col="chestnut_dark",
    )
    _sculpt_hair_dome(h, y_bottom=22, y_top=36, main_col="chestnut_mid", back_col="chestnut_dark")
    _sculpt_bangs_parted(h, y_brow_top=31, z_front=6, half_w=7, col_main="chestnut_mid", col_hi="chestnut_bright")
    h.draw_line_6conn((-1.0, 35.5, 0.0), (-2.5, 38.0, 0.5), "chestnut_bright", radius=0.9)
    h.draw_line_6conn((1.5, 35.5, -0.5), (2.5, 37.5, -0.8), "chestnut_mid", radius=0.8)

    poses = {
        "Part_head": (2.0, 7.0, 0.0),
        "Part_upper_arm_l": (22.0, 0.0, 8.0),
        "Part_lower_arm_l": (-18.0, 0.0, 0.0),
        "Part_upper_arm_r": (-24.0, 0.0, -8.0),
        "Part_lower_arm_r": (-28.0, 0.0, 0.0),
    }
    return char, poses


# ---------------------------------------------------------------------------
# 2. Villager 02: Baker (棕衣围裙大妈/面包师 — holds flour sack)
# ---------------------------------------------------------------------------
def build_villager_02_baker(pal: PaletteV5) -> tuple[ModularVoxelCharacter, dict[str, tuple[float, float, float]]]:
    char = ModularVoxelCharacter(
        "villager_02_baker",
        rig_type="humanoid",
        palette=pal,
        root_node_name="voxel_villager_02_baker",
        stride_spec=dict(CHIBI_STRIDE_SPEC),
    )
    p = _add_chibi_humanoid_skeleton(char)

    sculpt_chibi_leg_pair(
        p["upper_leg_l"],
        p["lower_leg_l"],
        p["upper_leg_r"],
        p["lower_leg_r"],
        thigh_col="skin_warm",
        shin_col="plaster_cream",
        boot_col="umber_shadow",
        cuff_col="oak_mid",
        sole_col="roast_ink",
        slim_leg=False,
    )
    _sculpt_adult_skirt_torso(
        p["torso"],
        bodice_col="oak_mid",
        skirt_col="terracotta_dark",
        skirt_hem_col="oak_light",
        apron_col="plaster_cream",
        collar_col="plaster_warm",
        belt_col="plaster_cream",
        skirt_bottom_y=5,
        flared=True,
    )

    sculpt_chibi_arm_pair(
        p["upper_arm_l"],
        p["lower_arm_l"],
        p["upper_arm_r"],
        p["lower_arm_r"],
        sleeve_col="plaster_warm",
        pauldron_col="oak_mid",
        pauldron_trim_col="plaster_cream",
        forearm_col="skin_warm",
        cuff_col=None,
        hand_col="skin_warm",
        short_sleeve_y=15,
    )

    # Plump flour sack in left arm (Part_weapon_l)
    fs = char.add_part("Part_weapon_l", "Part_lower_arm_l", (6.0, 9.5, 1.5), role="weapon_l")
    fs.fill_chamfer_box(6, 9, 8, 13, 1, 5, "plaster_cream", bevel_xz=True, bevel_top=True)
    fs.fill_box(7, 13, 2, 8, 13, 4, "oak_light")  # twine tie
    fs.fill_box(7, 14, 2, 8, 14, 4, "plaster_warm")  # gathered sack top

    h = p["head"]
    sculpt_chibi_v2_head(
        h,
        y_neck=19,
        y_chin=20,
        y_crown=33,
        half_w=7,
        half_d=6,
        iris_dark="deep_espresso",
        iris_bright="terracotta_mid",
        brow_col="chestnut_dark",
        curved_lash_tip=True,
    )
    _sculpt_hair_dome(h, y_bottom=22, y_top=34, main_col="chestnut_dark", back_col="deep_espresso")
    _sculpt_bangs_parted(h, y_brow_top=30, z_front=6, half_w=7, col_main="chestnut_dark", col_hi="chestnut_mid", center_gap=True)
    # Cozy hair bun & cream baker kerchief/cap reaching y=36 -> 37 vox = 1.48m
    h.fill_ellipsoid(0.0, 31.0, -7.2, 3.0, 2.8, 2.2, "chestnut_dark")
    h.fill_ellipsoid(0.0, 34.0, -1.2, 6.2, 2.5, 5.2, "plaster_cream", y_min_clip=32, y_max_clip=36)
    h.fill_box(-5, 32, 3, 5, 33, 5, "plaster_warm")

    poses = {
        "Part_head": (3.0, -10.0, 2.0),
        "Part_upper_arm_l": (-22.0, 0.0, 12.0),
        "Part_lower_arm_l": (-34.0, 12.0, 0.0),
        "Part_weapon_l": (22.0, 0.0, 0.0),
        "Part_upper_arm_r": (10.0, 0.0, -10.0),
        "Part_lower_arm_r": (-22.0, -6.0, 0.0),
    }
    return char, poses


# ---------------------------------------------------------------------------
# 3. Villager 03: Merchant (戴帽红褐马甲摊贩 — holds fruit basket/crate)
# ---------------------------------------------------------------------------
def build_villager_03_merchant(pal: PaletteV5) -> tuple[ModularVoxelCharacter, dict[str, tuple[float, float, float]]]:
    char = ModularVoxelCharacter(
        "villager_03_merchant",
        rig_type="humanoid",
        palette=pal,
        root_node_name="voxel_villager_03_merchant",
        stride_spec=dict(CHIBI_STRIDE_SPEC),
    )
    p = _add_chibi_humanoid_skeleton(char)

    sculpt_chibi_leg_pair(
        p["upper_leg_l"],
        p["lower_leg_l"],
        p["upper_leg_r"],
        p["lower_leg_r"],
        thigh_col="slate_charcoal",
        shin_col="slate_charcoal",
        boot_col="walnut_timber",
        cuff_col="oak_mid",
        sole_col="roast_ink",
        slim_leg=False,
    )

    t = p["torso"]
    t.fill_chamfer_box(-4, 4, 9, 18, -2, 2, "terracotta_mid", bevel_xz=True)
    t.fill_box(-1, 12, 2, 1, 18, 3, "plaster_cream")
    for y in (13, 15, 17):
        t.set(0, y, 3, "brass_gold")
    t.fill_chamfer_box(-4, 4, 10, 11, -2, 2, "walnut_timber", bevel_xz=True)
    t.fill_box(-4, 9, 1, -3, 11, 3, "brass_gold")  # coin pouch on hip
    t.fill_box(-3, 18, -2, 3, 19, -1, "terracotta_dark")

    sculpt_chibi_arm_pair(
        p["upper_arm_l"],
        p["lower_arm_l"],
        p["upper_arm_r"],
        p["lower_arm_r"],
        sleeve_col="plaster_cream",
        pauldron_col="terracotta_dark",
        pauldron_trim_col="oak_light",
        forearm_col="plaster_warm",
        cuff_col="walnut_timber",
        hand_col="skin_warm",
    )

    # Fruit basket in right hand (Part_weapon_r) filled with red apples & yellow pears
    fb = char.add_part("Part_weapon_r", "Part_lower_arm_r", (-6.0, 9.5, 1.5), role="weapon_r")
    fb.fill_chamfer_box(-9, -5, 9, 11, 0, 4, "oak_mid", bevel_xz=True)
    fb.fill_box(-8, 11, 1, -6, 12, 3, "crimson_ribbon")
    fb.set(-8, 13, 2, "crimson_ribbon")
    fb.set(-7, 13, 3, "sunflower_yellow")
    fb.set(-6, 12, 3, "meadow_light")
    fb.set(-6, 13, 1, "sunflower_yellow")

    h = p["head"]
    sculpt_chibi_v2_head(
        h,
        y_neck=19,
        y_chin=20,
        y_crown=34,
        half_w=7,
        half_d=6,
        iris_dark="royal_navy",
        iris_bright="sky_dress_blue",
        brow_col="chestnut_dark",
    )
    _sculpt_hair_dome(h, y_bottom=22, y_top=35, main_col="chestnut_dark", back_col="umber_shadow")
    _sculpt_bangs_parted(h, y_brow_top=31, z_front=6, half_w=7, col_main="chestnut_dark", col_hi="chestnut_mid")
    # Merchant flat cap with warm ochre band & forward brim (y=32..38 -> 39 vox = 1.56m)
    h.fill_chamfer_box(-7, 7, 33, 35, -6, 6, "walnut_timber", bevel_xz=True)
    h.fill_chamfer_box(-6, 6, 36, 38, -5, 5, "walnut_timber", bevel_xz=True, bevel_top=True)
    h.fill_box(-7, 33, -6, 7, 33, 6, "oak_light")
    h.fill_box(-5, 32, 6, 5, 33, 8, "walnut_timber")  # forward visor brim

    poses = {
        "Part_head": (-2.0, 10.0, 0.0),
        "Part_upper_arm_r": (-18.0, 0.0, -10.0),
        "Part_lower_arm_r": (-32.0, -12.0, 0.0),
        "Part_weapon_r": (28.0, 0.0, 0.0),
        "Part_upper_arm_l": (-28.0, 8.0, 16.0),
        "Part_lower_arm_l": (-42.0, 10.0, 0.0),
    }
    return char, poses


# ---------------------------------------------------------------------------
# 4. Villager 04: Woman Rose (玫瑰红长裙女子 — chatting pose)
# ---------------------------------------------------------------------------
def build_villager_04_woman_rose(pal: PaletteV5) -> tuple[ModularVoxelCharacter, dict[str, tuple[float, float, float]]]:
    char = ModularVoxelCharacter(
        "villager_04_woman_rose",
        rig_type="humanoid",
        palette=pal,
        root_node_name="voxel_villager_04_woman_rose",
        stride_spec=dict(CHIBI_STRIDE_SPEC),
    )
    p = _add_chibi_humanoid_skeleton(char)

    sculpt_chibi_leg_pair(
        p["upper_leg_l"],
        p["lower_leg_l"],
        p["upper_leg_r"],
        p["lower_leg_r"],
        thigh_col="skin_warm",
        shin_col="skin_warm",
        boot_col="terracotta_dark",
        cuff_col="flower_pink",
        sole_col="umber_shadow",
        slim_leg=True,
    )
    _sculpt_adult_skirt_torso(
        p["torso"],
        bodice_col="crimson_ribbon",
        skirt_col="crimson_ribbon",
        skirt_hem_col="plaster_cream",
        apron_col=None,
        collar_col="plaster_cream",
        belt_col="flower_pink",
        skirt_bottom_y=4,
        flared=True,
    )
    p["torso"].fill_box(-2, 13, 2, 2, 16, 3, "flower_pink")

    sculpt_chibi_arm_pair(
        p["upper_arm_l"],
        p["lower_arm_l"],
        p["upper_arm_r"],
        p["lower_arm_r"],
        sleeve_col="crimson_ribbon",
        pauldron_col="flower_pink",
        pauldron_trim_col="plaster_cream",
        forearm_col="skin_warm",
        cuff_col=None,
        hand_col="skin_warm",
        short_sleeve_y=15,
    )

    # Small woven pouch in left hand (Part_weapon_l)
    bag = char.add_part("Part_weapon_l", "Part_lower_arm_l", (6.0, 9.5, 0.5), role="weapon_l")
    bag.fill_chamfer_box(5, 7, 7, 10, 0, 2, "oak_light", bevel_xz=True)
    bag.set(6, 10, 1, "oak_mid")

    h = p["head"]
    sculpt_chibi_v2_head(
        h,
        y_neck=19,
        y_chin=20,
        y_crown=33,
        half_w=7,
        half_d=6,
        iris_dark="royal_navy",
        iris_bright="wind_cyan_bright",
        brow_col="deep_espresso",
        curved_lash_tip=True,
    )
    _sculpt_hair_dome(h, y_bottom=18, y_top=35, main_col="deep_espresso", back_col="umber_shadow")
    _sculpt_bangs_parted(h, y_brow_top=30, z_front=6, half_w=7, col_main="deep_espresso", col_hi="chestnut_dark")
    # Flowing side hair waves & rose-pink hairpin reaching y=36 -> 37 vox = 1.48m
    for side in (-1, 1):
        h.fill_box(side * 6, 19, 2, side * 7, 25, 3, "deep_espresso")
    h.fill_box(6, 31, 0, 8, 33, 2, "flower_pink")
    h.set(7, 32, 3, "plaster_cream")
    h.fill_ellipsoid(0.0, 34.2, -0.5, 4.5, 1.8, 4.0, "deep_espresso", y_min_clip=34, y_max_clip=36)

    poses = {
        "Part_head": (2.0, 14.0, -4.0),
        "Part_upper_arm_r": (-28.0, -10.0, -14.0),
        "Part_lower_arm_r": (-54.0, -18.0, 0.0),
        "Part_upper_arm_l": (8.0, 0.0, 10.0),
        "Part_lower_arm_l": (-18.0, 0.0, 0.0),
    }
    return char, poses


# ---------------------------------------------------------------------------
# 5. Villager 05: Craftsman (墨绿短衫/卡其裤工匠 — mallet + blueprint)
# ---------------------------------------------------------------------------
def build_villager_05_craftsman(pal: PaletteV5) -> tuple[ModularVoxelCharacter, dict[str, tuple[float, float, float]]]:
    char = ModularVoxelCharacter(
        "villager_05_craftsman",
        rig_type="humanoid",
        palette=pal,
        root_node_name="voxel_villager_05_craftsman",
        stride_spec=dict(CHIBI_STRIDE_SPEC),
    )
    p = _add_chibi_humanoid_skeleton(char)

    sculpt_chibi_leg_pair(
        p["upper_leg_l"],
        p["lower_leg_l"],
        p["upper_leg_r"],
        p["lower_leg_r"],
        thigh_col="sandstone_warm",
        shin_col="paver_mid",
        boot_col="walnut_timber",
        cuff_col="oak_mid",
        sole_col="roast_ink",
        knee_pad_col="walnut_timber",
        slim_leg=False,
    )

    t = p["torso"]
    t.fill_chamfer_box(-4, 4, 9, 18, -2, 2, "morris_coat_green", bevel_xz=True)
    t.fill_box(-2, 17, 2, 2, 18, 3, "plaster_warm")
    t.fill_chamfer_box(-4, 4, 10, 11, -2, 2, "walnut_timber", bevel_xz=True)
    t.fill_box(2, 9, 2, 4, 11, 3, "oak_mid")  # tool pouch
    for i in range(6):
        t.set(-3 + i, 17 - i, 2 if i in (0, 5) else 3, "walnut_timber")
    t.fill_box(-3, 18, -2, 3, 19, -1, "morris_coat_green")

    sculpt_chibi_arm_pair(
        p["upper_arm_l"],
        p["lower_arm_l"],
        p["upper_arm_r"],
        p["lower_arm_r"],
        sleeve_col="morris_coat_green",
        pauldron_col=None,
        forearm_col="skin_warm",
        cuff_col="oak_light",
        hand_col="skin_warm",
        short_sleeve_y=15,
    )

    # Carpenter mallet in right hand (Part_weapon_r) + rolled blueprint in left hand (Part_weapon_l)
    mal = char.add_part("Part_weapon_r", "Part_lower_arm_r", (-6.0, 9.5, 1.0), role="weapon_r")
    mal.fill_box(-6, 9, 0, -6, 10, 4, "oak_mid")
    mal.fill_box(-7, 9, 4, -5, 11, 6, "steel_dark")
    mal.fill_box(-7, 10, 4, -5, 10, 6, "silver_steel_hi")

    bp = char.add_part("Part_weapon_l", "Part_lower_arm_l", (6.0, 9.5, 1.0), role="weapon_l")
    bp.fill_box(6, 9, 0, 7, 10, 5, "ivory_bone")
    bp.set(6, 10, 2, "crimson_ribbon")
    bp.set(7, 10, 2, "crimson_ribbon")

    h = p["head"]
    sculpt_chibi_v2_head(
        h,
        y_neck=19,
        y_chin=20,
        y_crown=33,
        half_w=7,
        half_d=6,
        iris_dark="pine_deep",
        iris_bright="meadow_mid",
        brow_col="chestnut_dark",
    )
    _sculpt_hair_dome(h, y_bottom=22, y_top=36, main_col="chestnut_bright", back_col="chestnut_mid")
    _sculpt_bangs_parted(h, y_brow_top=30, z_front=6, half_w=7, col_main="chestnut_bright", col_hi="chestnut_mid")
    # Craftsman headband + trailing back ties (total_h = 38 vox = 1.52m, head = 14 -> ratio 2.714)
    h.fill_box(-7, 30, -6, 7, 32, 6, "terracotta_mid")
    h.carve_box(-5, 30, 6, 5, 31, 6)  # keep bangs below headband visible
    h.fill_box(-5, 31, 5, 5, 32, 6, "terracotta_mid")
    h.fill_box(-1, 29, -7, 1, 31, -7, "terracotta_bright")
    h.fill_ellipsoid(0.0, 35.0, -0.5, 5.2, 2.0, 4.4, "chestnut_bright", y_min_clip=34, y_max_clip=37)

    poses = {
        "Part_head": (0.0, -8.0, 2.0),
        "Part_upper_arm_r": (-16.0, 0.0, -10.0),
        "Part_lower_arm_r": (-26.0, 0.0, 0.0),
        "Part_upper_arm_l": (12.0, 0.0, 12.0),
        "Part_lower_arm_l": (-20.0, 8.0, 0.0),
    }
    return char, poses


# ---------------------------------------------------------------------------
# 6. Villager 06: Kid (29 vox = 1.16m, 11-vox head -> ratio 2.636, straw hat + red ribbon)
# ---------------------------------------------------------------------------
def build_villager_06_kid(pal: PaletteV5) -> tuple[ModularVoxelCharacter, dict[str, tuple[float, float, float]]]:
    char = ModularVoxelCharacter(
        "villager_06_kid",
        rig_type="humanoid",
        palette=pal,
        root_node_name="voxel_villager_06_kid",
        stride_spec={
            **CHIBI_STRIDE_SPEC,
            "step_length_m": 0.36,
            "rest_hip_y_m": 0.26,
        },
    )
    # Compact kid skeleton: y=0..28 (29 vox = 1.16m), head dome y=15..25 (11 vox) -> ratio 2.636
    p = _add_chibi_humanoid_skeleton(
        char,
        hip_x=2,
        hip_y=6.5,
        knee_y=3.5,
        arm_x=5,
        shoulder_y=13.5,
        elbow_y=10.5,
        hand_y=7.5,
        neck_y=14.5,
    )

    sculpt_chibi_leg_pair(
        p["upper_leg_l"],
        p["lower_leg_l"],
        p["upper_leg_r"],
        p["lower_leg_r"],
        hip_x=2,
        hip_y=6.5,
        knee_y=3.5,
        boot_h=3,
        thigh_col="sky_dress_blue",
        shin_col="skin_warm",
        boot_col="terracotta_bright",
        cuff_col="plaster_cream",
        sole_col="umber_shadow",
        slim_leg=True,
    )

    t = p["torso"]
    t.fill_chamfer_box(-3, 3, 6, 14, -2, 2, "plaster_cream", bevel_xz=True)
    t.fill_chamfer_box(-3, 3, 6, 10, -2, 2, "sky_dress_blue", bevel_xz=True)
    t.fill_box(-2, 10, 2, -2, 14, 2, "sky_dress_blue")  # overall straps
    t.fill_box(2, 10, 2, 2, 14, 2, "sky_dress_blue")
    t.fill_box(-1, 13, 2, 1, 13, 3, "crimson_ribbon")  # cheerful red bow
    t.set(0, 12, 3, "crimson_ribbon")
    t.fill_box(-2, 14, -2, 2, 14, -1, "plaster_cream")

    sculpt_chibi_arm_pair(
        p["upper_arm_l"],
        p["lower_arm_l"],
        p["upper_arm_r"],
        p["lower_arm_r"],
        arm_x=5,
        shoulder_y=13.5,
        elbow_y=10.5,
        hand_y=7.5,
        sleeve_col="plaster_cream",
        forearm_col="skin_warm",
        cuff_col=None,
        hand_col="skin_warm",
        short_sleeve_y=12,
    )

    # Sweet red apple in left hand (Part_weapon_l)
    ap = char.add_part("Part_weapon_l", "Part_lower_arm_l", (5.0, 7.5, 1.0), role="weapon_l")
    ap.fill_box(5, 7, 1, 6, 8, 2, "crimson_ribbon")
    ap.set(5, 9, 1, "meadow_light")

    # 11-vox chibi head (y_chin=15 .. y_crown=25), topped with blonde hair & straw hat (y=26..28)
    h = p["head"]
    sculpt_chibi_v2_head(
        h,
        y_neck=14,
        y_chin=15,
        y_crown=25,
        half_w=6,
        half_d=5,
        eye_y=18,
        iris_dark="royal_navy",
        iris_bright="wind_cyan_bright",
        brow_col="blonde_shadow",
        curved_lash_tip=True,
    )
    _sculpt_hair_dome(
        h,
        y_bottom=17,
        y_top=26,
        main_col="blonde_gold",
        back_col="blonde_shadow",
        half_w=6,
        half_d=5,
        ear_y=18,
    )
    _sculpt_bangs_parted(h, y_brow_top=23, z_front=5, half_w=6, col_main="blonde_gold", col_hi="blonde_shadow")
    # Cute cheek-framing blonde side curls under the straw hat
    for side in (-1, 1):
        h.fill_box(side * 5, 17, 2, side * 6, 22, 3, "blonde_gold")
    # Cute wide straw hat + crimson bow reaching exact y=28 -> total 29 vox = 1.16m
    h.fill_chamfer_box(-7, 7, 26, 26, -6, 6, "bakery_amber", bevel_xz=True)
    h.fill_chamfer_box(-5, 5, 27, 28, -4, 4, "bakery_amber", bevel_xz=True, bevel_top=True)
    h.fill_box(-5, 27, -4, 5, 27, 4, "crimson_ribbon")
    h.fill_box(5, 26, 1, 6, 28, 3, "crimson_ribbon")

    poses = {
        "Part_head": (-5.0, -8.0, 3.0),
        "Part_upper_arm_l": (-26.0, 0.0, 16.0),
        "Part_lower_arm_l": (-24.0, 10.0, 0.0),
        "Part_upper_arm_r": (18.0, 0.0, -14.0),
        "Part_lower_arm_r": (-16.0, 0.0, 0.0),
    }
    return char, poses


# ---------------------------------------------------------------------------
# 7. Villager 07: Florist (捧鲜花篮绿裙花农女子 — flower basket)
# ---------------------------------------------------------------------------
def build_villager_07_florist(pal: PaletteV5) -> tuple[ModularVoxelCharacter, dict[str, tuple[float, float, float]]]:
    char = ModularVoxelCharacter(
        "villager_07_florist",
        rig_type="humanoid",
        palette=pal,
        root_node_name="voxel_villager_07_florist",
        stride_spec=dict(CHIBI_STRIDE_SPEC),
    )
    p = _add_chibi_humanoid_skeleton(char)

    sculpt_chibi_leg_pair(
        p["upper_leg_l"],
        p["lower_leg_l"],
        p["upper_leg_r"],
        p["lower_leg_r"],
        thigh_col="skin_warm",
        shin_col="skin_warm",
        boot_col="oak_mid",
        cuff_col="meadow_light",
        sole_col="umber_shadow",
        slim_leg=True,
    )
    _sculpt_adult_skirt_torso(
        p["torso"],
        bodice_col="leaf_forest",
        skirt_col="leaf_forest",
        skirt_hem_col="meadow_mid",
        apron_col="plaster_cream",
        collar_col="plaster_cream",
        belt_col="sunflower_yellow",
        skirt_bottom_y=5,
        flared=True,
    )
    p["torso"].fill_box(-2, 16, 2, 2, 18, 3, "plaster_cream")

    sculpt_chibi_arm_pair(
        p["upper_arm_l"],
        p["lower_arm_l"],
        p["upper_arm_r"],
        p["lower_arm_r"],
        sleeve_col="plaster_cream",
        pauldron_col="leaf_forest",
        pauldron_trim_col="meadow_light",
        forearm_col="skin_warm",
        cuff_col=None,
        hand_col="skin_warm",
        short_sleeve_y=15,
    )

    # Lush flower basket in left hand (Part_weapon_l) brimming with pink & sunflower blossoms
    fl = char.add_part("Part_weapon_l", "Part_lower_arm_l", (6.0, 9.5, 1.5), role="weapon_l")
    fl.fill_chamfer_box(5, 9, 8, 10, 0, 4, "oak_mid", bevel_xz=True)
    fl.draw_line_6conn((7.0, 10.0, 0.0), (7.0, 13.5, 2.0), "oak_light", radius=0.0)
    fl.draw_line_6conn((7.0, 13.5, 2.0), (7.0, 10.0, 4.0), "oak_light", radius=0.0)
    fl.fill_box(6, 11, 1, 8, 12, 3, "leaf_forest")
    fl.fill_box(6, 12, 1, 7, 13, 2, "flower_pink")
    fl.fill_box(7, 12, 2, 8, 13, 3, "sunflower_yellow")
    fl.set(6, 13, 3, "crimson_ribbon")
    fl.set(8, 13, 1, "flower_pink")
    fl.set(7, 13, 2, "plaster_cream")

    h = p["head"]
    sculpt_chibi_v2_head(
        h,
        y_neck=19,
        y_chin=20,
        y_crown=33,
        half_w=7,
        half_d=6,
        iris_dark="pine_deep",
        iris_bright="meadow_light",
        brow_col="terracotta_dark",
        curved_lash_tip=True,
    )
    _sculpt_hair_dome(h, y_bottom=21, y_top=35, main_col="auburn_mia", back_col="terracotta_dark")
    _sculpt_bangs_parted(h, y_brow_top=30, z_front=6, half_w=7, col_main="auburn_mia", col_hi="terracotta_bright")
    # Cozy side braid + flower hairpin reaching y=36 -> 37 vox = 1.48m
    for y_b in range(18, 28):
        h.fill_box(6, y_b, -2, 7, y_b, 0, "auburn_mia" if y_b % 2 == 0 else "terracotta_dark")
    h.fill_box(6, 30, 1, 8, 32, 3, "flower_pink")
    h.set(7, 31, 3, "sunflower_yellow")
    h.fill_ellipsoid(0.0, 34.4, -0.5, 5.0, 1.8, 4.2, "auburn_mia", y_min_clip=34, y_max_clip=36)

    poses = {
        "Part_head": (3.0, 8.0, 2.0),
        "Part_upper_arm_l": (-26.0, 8.0, 10.0),
        "Part_lower_arm_l": (-42.0, 18.0, 0.0),
        "Part_weapon_l": (38.0, 0.0, 0.0),
        "Part_upper_arm_r": (-16.0, -6.0, -10.0),
        "Part_lower_arm_r": (-34.0, -14.0, 0.0),
    }
    return char, poses


# ---------------------------------------------------------------------------
# 8. Villager 08: Diner / Scenic Resident (蓝灰短袍石栏旁休息居民 — wooden cane)
# ---------------------------------------------------------------------------
def build_villager_08_diner(pal: PaletteV5) -> tuple[ModularVoxelCharacter, dict[str, tuple[float, float, float]]]:
    char = ModularVoxelCharacter(
        "villager_08_diner",
        rig_type="humanoid",
        palette=pal,
        root_node_name="voxel_villager_08_diner",
        stride_spec=dict(CHIBI_STRIDE_SPEC),
    )
    p = _add_chibi_humanoid_skeleton(char)

    sculpt_chibi_leg_pair(
        p["upper_leg_l"],
        p["lower_leg_l"],
        p["upper_leg_r"],
        p["lower_leg_r"],
        thigh_col="umber_shadow",
        shin_col="umber_shadow",
        boot_col="oak_mid",
        cuff_col="stone_cool_mid",
        sole_col="roast_ink",
        slim_leg=False,
    )

    t = p["torso"]
    t.fill_chamfer_box(-4, 4, 8, 18, -2, 2, "steel_dark", bevel_xz=True)
    t.fill_box(-2, 8, 2, 2, 17, 3, "royal_navy")
    t.fill_box(-2, 16, 2, 2, 18, 3, "stone_cool_mid")
    t.fill_chamfer_box(-4, 4, 11, 12, -2, 2, "walnut_timber", bevel_xz=True)
    t.set(0, 11, 3, "brass_gold")
    t.fill_box(-3, 18, -2, 3, 19, -1, "steel_dark")

    sculpt_chibi_arm_pair(
        p["upper_arm_l"],
        p["lower_arm_l"],
        p["upper_arm_r"],
        p["lower_arm_r"],
        sleeve_col="steel_dark",
        pauldron_col="royal_navy",
        pauldron_trim_col="stone_cool_mid",
        forearm_col="stone_cool_mid",
        cuff_col="walnut_timber",
        hand_col="skin_warm",
    )

    # Carved wooden walking cane in right hand (Part_weapon_r), grounded cleanly at y=0
    cane = char.add_part("Part_weapon_r", "Part_lower_arm_r", (-6.0, 9.5, 1.0), role="weapon_r")
    cane.fill_box(-7, 0, 1, -7, 10, 1, "walnut_timber")
    cane.fill_box(-7, 10, 0, -7, 11, 2, "oak_light")
    cane.set(-7, 10, -1, "oak_light")

    h = p["head"]
    sculpt_chibi_v2_head(
        h,
        y_neck=19,
        y_chin=20,
        y_crown=33,
        half_w=7,
        half_d=6,
        iris_dark="slate_charcoal",
        iris_bright="steel_mid",
        brow_col="silver_hair_mid",
    )
    _sculpt_hair_dome(h, y_bottom=22, y_top=36, main_col="silver_hair_hi", back_col="silver_hair_mid")
    _sculpt_bangs_parted(h, y_brow_top=30, z_front=6, half_w=7, col_main="silver_hair_hi", col_hi="silver_hair_mid")
    h.fill_ellipsoid(0.0, 34.8, -0.5, 5.2, 2.0, 4.4, "silver_hair_hi", y_min_clip=34, y_max_clip=37)

    # Keep right arm nearly upright with subtle outward angle so cane stays grounded & min_y == 0.0
    poses = {
        "Part_head": (-3.0, -14.0, 0.0),
        "Part_upper_arm_r": (-3.0, 0.0, -5.0),
        "Part_lower_arm_r": (-4.0, 0.0, 0.0),
        "Part_weapon_r": (7.0, 0.0, 5.0),
        "Part_upper_arm_l": (18.0, 0.0, 10.0),
        "Part_lower_arm_l": (-32.0, -12.0, 0.0),
    }
    return char, poses


VILLAGER_SPECS: list[dict[str, Any]] = [
    {
        "id": "villager_01_traveler",
        "fname": "villager_01_traveler.glb",
        "fn": build_villager_01_traveler,
        "head_chin_y": 20,
        "head_crown_y": 34,
        "role_zh": "蓝背心白袖旅人男子",
    },
    {
        "id": "villager_02_baker",
        "fname": "villager_02_baker.glb",
        "fn": build_villager_02_baker,
        "head_chin_y": 20,
        "head_crown_y": 33,
        "role_zh": "棕衣围裙大妈/面包师（持面粉袋）",
    },
    {
        "id": "villager_03_merchant",
        "fname": "villager_03_merchant.glb",
        "fn": build_villager_03_merchant,
        "head_chin_y": 20,
        "head_crown_y": 34,
        "role_zh": "戴帽红褐马甲摊贩（持果篮）",
    },
    {
        "id": "villager_04_woman_rose",
        "fname": "villager_04_woman_rose.glb",
        "fn": build_villager_04_woman_rose,
        "head_chin_y": 20,
        "head_crown_y": 33,
        "role_zh": "玫瑰红长裙女子（聊天姿态）",
    },
    {
        "id": "villager_05_craftsman",
        "fname": "villager_05_craftsman.glb",
        "fn": build_villager_05_craftsman,
        "head_chin_y": 20,
        "head_crown_y": 33,
        "role_zh": "墨绿短衫/卡其裤工匠（持木槌图纸）",
    },
    {
        "id": "villager_06_kid",
        "fname": "villager_06_kid.glb",
        "fn": build_villager_06_kid,
        "head_chin_y": 15,
        "head_crown_y": 25,
        "role_zh": "29体素金发草帽红结小童",
    },
    {
        "id": "villager_07_florist",
        "fname": "villager_07_florist.glb",
        "fn": build_villager_07_florist,
        "head_chin_y": 20,
        "head_crown_y": 33,
        "role_zh": "绿裙花农女子（捧鲜花篮）",
    },
    {
        "id": "villager_08_diner",
        "fname": "villager_08_diner.glb",
        "fn": build_villager_08_diner,
        "head_chin_y": 20,
        "head_crown_y": 33,
        "role_zh": "蓝灰短袍观景居民（持木拐）",
    },
]


def validate_villager_build(
    char: ModularVoxelCharacter,
    meta: dict[str, Any],
    spec: dict[str, Any],
    posed_stats: dict[str, Any],
    poses: dict[str, tuple[float, float, float]],
) -> dict[str, Any]:
    """Validate height, 2.5~2.9 ratio, out_of_palette=0, min_y=0.0, parts, and 6-connectivity."""
    aid = spec["id"]
    total_h_vox = int(meta["grid_dims"][1])
    head_h_vox = int(spec["head_crown_y"]) - int(spec["head_chin_y"]) + 1
    head_body_ratio = round(total_h_vox / float(head_h_vox), 3)
    head_share_pct = round(100.0 * head_h_vox / float(total_h_vox), 1)

    if aid == "villager_06_kid":
        if total_h_vox != 29:
            raise RuntimeError(f"[{aid}] Expected kid height 29 vox (1.16m), got {total_h_vox}!")
    elif not (36 <= total_h_vox <= 40):
        raise RuntimeError(f"[{aid}] Total height {total_h_vox} vox outside 36..40!")

    if not (2.50 <= head_body_ratio <= 2.90):
        raise RuntimeError(f"[{aid}] Head-body ratio {head_body_ratio} outside [2.50, 2.90]!")

    oop = int(posed_stats["out_of_palette"])
    if oop != 0:
        raise RuntimeError(f"[{aid}] out_of_palette={oop} != 0!")

    min_y = float(posed_stats["min"][1])
    if abs(min_y) > 1e-4:
        raise RuntimeError(f"[{aid}] Not grounded at y=0 after pose: min_y={min_y}!")

    parts = meta["modular_rig"]["parts"]
    missing_parts = [pn for pn in REQUIRED_HUMANOID_PARTS if pn not in parts]
    if missing_parts:
        raise RuntimeError(f"[{aid}] Missing humanoid parts: {missing_parts}")

    for pname, part_obj in char.parts.items():
        n_comp, comp_sizes = check_6_connected_dict(part_obj.voxels)
        if n_comp != 1:
            raise RuntimeError(f"[{aid}] Part '{pname}' has {n_comp} components ({comp_sizes}); expected 1!")

    weapon_parts = [pn for pn in parts if pn.startswith("Part_weapon")]
    return {
        "id": aid,
        "role_zh": spec["role_zh"],
        "glb_file": meta["glb_file"],
        "total_h_vox": total_h_vox,
        "total_h_m": round(posed_stats["max"][1] - posed_stats["min"][1], 4),
        "head_h_vox": head_h_vox,
        "head_share_pct": head_share_pct,
        "head_body_ratio": head_body_ratio,
        "out_of_palette": oop,
        "min_y": round(min_y, 6),
        "part_count": len(parts),
        "weapon_parts": weapon_parts,
        "triangles": int(posed_stats["triangles"]),
        "pose_rotations_deg": {k: list(v) for k, v in poses.items()},
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="Build 8 Round 20 Stage 2.5 Chibi Town Villagers")
    parser.add_argument("--out-dir", type=str, default=str(DEFAULT_OUT_DIR))
    parser.add_argument("--only", type=str, default="")
    args = parser.parse_args()

    out_dir = Path(args.out_dir).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)
    pal = load_palette()

    t0 = time.perf_counter()
    reports: list[dict[str, Any]] = []
    for spec in VILLAGER_SPECS:
        aid = spec["id"]
        if args.only and aid != args.only:
            continue
        ts = time.perf_counter()
        char, poses = spec["fn"](pal)
        out_glb = out_dir / spec["fname"]
        spec_dir = SPECS_ROOT / aid
        extra_meta: dict[str, Any] = {
            "category": "villagers_chibi_r25",
            "build_pipeline": "round20_stage25_chibi_villagers",
            "role_zh": spec["role_zh"],
            "head_height_vox": int(spec["head_crown_y"]) - int(spec["head_chin_y"]) + 1,
            "pose_rotations_deg": {k: list(v) for k, v in poses.items()},
        }
        meta = char.export(out_glb, spec_dir=spec_dir, extra_meta=extra_meta)
        posed_stats = _apply_glb_pose_rotations(out_glb, poses, pal)

        # Keep .meta.json synced with posed world bounds
        meta["mesh_stats"]["vertices"] = posed_stats["vertices"]
        meta["mesh_stats"]["triangles"] = posed_stats["triangles"]
        meta["mesh_stats"]["min"] = posed_stats["min"]
        meta["mesh_stats"]["max"] = posed_stats["max"]
        meta["mesh_stats"]["out_of_palette"] = posed_stats["out_of_palette"]
        meta["aabb_min"] = posed_stats["min"]
        meta["aabb_max"] = posed_stats["max"]
        meta["size_m"] = [
            round(posed_stats["max"][0] - posed_stats["min"][0], 4),
            round(posed_stats["max"][1] - posed_stats["min"][1], 4),
            round(posed_stats["max"][2] - posed_stats["min"][2], 4),
        ]
        out_glb.with_suffix(".meta.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")

        rep = validate_villager_build(char, meta, spec, posed_stats, poses)
        reports.append(rep)
        dt = time.perf_counter() - ts
        print(
            f"[CHIBI-R25] {aid:22s} | grid={meta['grid_dims']} | h={rep['total_h_vox']} vox ({rep['total_h_m']:.2f}m) "
            f"| head={rep['head_h_vox']} | ratio={rep['head_body_ratio']:.3f} | oop={rep['out_of_palette']} "
            f"| min_y={rep['min_y']:.4f} | parts={rep['part_count']} | tris={rep['triangles']} | {dt:.2f}s"
        )

    summary_path = out_dir / "villagers_summary.json"
    if args.only and summary_path.exists():
        prev_doc = json.loads(summary_path.read_text(encoding="utf-8"))
        by_id = {c["id"]: c for c in prev_doc.get("villagers", []) if isinstance(c, dict) and "id" in c}
        for r in reports:
            by_id[r["id"]] = r
        order_ids = [s["id"] for s in VILLAGER_SPECS]
        merged = [by_id[cid] for cid in order_ids if cid in by_id]
    else:
        merged = reports

    summary_doc = {
        "total_sec": round(time.perf_counter() - t0, 3),
        "voxel_size_m": VOXEL_SIZE_M,
        "count": len(merged),
        "villagers": merged,
    }
    summary_path.write_text(json.dumps(summary_doc, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"[CHIBI-R25] PASS ({len(reports)}/{len(merged)} villagers verified) -> {summary_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
