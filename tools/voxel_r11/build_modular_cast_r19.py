#!/usr/bin/env python3
"""Build all 9 Round 19 Modular Volumetric Voxel Characters & Monsters.

Core 7 turntable cast:
  - aren (voxel_aren_rigged.glb, 40 vox = 1.60m, 7 compatibility glTF animations + Part_* nodes)
  - baron (voxel_baron.glb, 44 vox = 1.76m)
  - lina (voxel_lina.glb, 38 vox = 1.52m)
  - kai (voxel_kai.glb, 40 vox = 1.60m)
  - slime (voxel_slime.glb, 23 vox = 0.92m, upright round dome, dual green sprouts, NO tail)
  - skeleton_warrior (voxel_skeleton_warrior.glb, 42 vox = 1.68m, skull + dark eye sockets + hollow spine & 3 curved ribs + sword & shield)
  - wolf (voxel_wolf.glb, 26 vox tall x 42 vox long quadruped, 4 two-segment legs, ears, snout, fluffy tail)

Town unified upgrades:
  - mia (voxel_mia.glb, 38 vox = 1.52m, twin hair buns + bread basket Part_weapon_l)
  - morris (voxel_morris.glb, 42 vox = 1.68m, silver hair/beard, green coat + brass cane Part_weapon_r)

Outputs:
  - assets/voxel_r11_specs/<id>/<id>.vox & rig_spec.json
  - <out_root>/{chars,monsters}/voxel_<id>[_rigged].glb & .meta.json

Default --out-root writes to scratch/r19_modular_staging (safe while Stage A captures).
Pass --deploy to write directly into godot_project/assets/voxel_r11 (after moving old GLBs to _trash/round19_replaced/).
"""

from __future__ import annotations

import argparse
import json
import math
import sys
import time
from pathlib import Path
from typing import Any

TOOLS_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = TOOLS_DIR.parent.parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

from modular_voxel_builder import (  # noqa: E402
    ModularVoxelCharacter,
    VoxelPart,
    build_aren_gltf_animations,
    sculpt_chibi_head,
    sculpt_humanoid_arm_pair,
    sculpt_humanoid_leg_pair,
)
from voxel_mesh_core import PaletteV5, VOXEL_SIZE_M, load_palette  # noqa: E402


SPECS_ROOT = PROJECT_ROOT / "assets" / "voxel_r11_specs"
STAGING_OUT_ROOT = PROJECT_ROOT / "scratch" / "r19_modular_staging"
DEPLOY_OUT_ROOT = PROJECT_ROOT / "godot_project" / "assets" / "voxel_r11"


def _add_humanoid_skeleton(
    char: ModularVoxelCharacter,
    *,
    hip_x: int = 3,
    hip_y: float = 13.0,
    knee_y: float = 7.0,
    arm_x: int = 7,
    shoulder_y: float = 22.5,
    elbow_y: float = 17.5,
    hand_y: float = 12.0,
    neck_y: float = 24.0,
) -> dict[str, VoxelPart]:
    """Create standard humanoid Part_* hierarchy with exact joint pivot coordinates."""
    torso = char.add_part("Part_torso", None, (0.0, hip_y, 0.0), role="torso")
    head = char.add_part("Part_head", "Part_torso", (0.0, neck_y, 0.0), role="head")

    ax_c = float(arm_x) - 0.5
    upper_arm_l = char.add_part("Part_upper_arm_l", "Part_torso", (ax_c, shoulder_y, 0.0), role="upper_arm_l")
    lower_arm_l = char.add_part(
        "Part_lower_arm_l",
        "Part_upper_arm_l",
        (ax_c, elbow_y, 0.0),
        role="lower_arm_l",
        tip_vox=(ax_c, hand_y, 0.0),
    )
    upper_arm_r = char.add_part("Part_upper_arm_r", "Part_torso", (-ax_c, shoulder_y, 0.0), role="upper_arm_r")
    lower_arm_r = char.add_part(
        "Part_lower_arm_r",
        "Part_upper_arm_r",
        (-ax_c, elbow_y, 0.0),
        role="lower_arm_r",
        tip_vox=(-ax_c, hand_y, 0.0),
    )

    hx_c = float(hip_x)
    upper_leg_l = char.add_part("Part_upper_leg_l", "Part_torso", (hx_c, hip_y, 0.0), role="upper_leg_l")
    lower_leg_l = char.add_part(
        "Part_lower_leg_l",
        "Part_upper_leg_l",
        (hx_c, knee_y, 0.0),
        role="lower_leg_l",
        tip_vox=(hx_c, 0.0, 0.0),
    )
    upper_leg_r = char.add_part("Part_upper_leg_r", "Part_torso", (-hx_c, hip_y, 0.0), role="upper_leg_r")
    lower_leg_r = char.add_part(
        "Part_lower_leg_r",
        "Part_upper_leg_r",
        (-hx_c, knee_y, 0.0),
        role="lower_leg_r",
        tip_vox=(-hx_c, 0.0, 0.0),
    )

    return {
        "torso": torso,
        "head": head,
        "upper_arm_l": upper_arm_l,
        "lower_arm_l": lower_arm_l,
        "upper_arm_r": upper_arm_r,
        "lower_arm_r": lower_arm_r,
        "upper_leg_l": upper_leg_l,
        "lower_leg_l": lower_leg_l,
        "upper_leg_r": upper_leg_r,
        "lower_leg_r": lower_leg_r,
    }


# ---------------------------------------------------------------------------
# 1. Aren (艾伦) — 40 voxels = 1.60m
# ---------------------------------------------------------------------------
def build_aren(pal: PaletteV5) -> ModularVoxelCharacter:
    char = ModularVoxelCharacter(
        "aren",
        rig_type="humanoid",
        palette=pal,
        root_node_name="voxel_aren_rigged",
        stride_spec={
            "step_length_m": 0.56,
            "run_step_length_m": 0.72,
            "step_height_m": 0.13,
            "run_step_height_m": 0.21,
            "stance_half_width_m": 0.12,
            "rest_hip_y_m": 0.52,
        },
        glider_grip={
            "attach_local_pos": [0.0, 1.2539, 0.3065],
            "hand_targets_local": [[-0.36, 1.2539, 0.3065], [0.36, 1.2539, 0.3065]],
        },
    )
    p = _add_humanoid_skeleton(
        char,
        hip_x=3,
        hip_y=13.0,
        knee_y=7.0,
        arm_x=7,
        shoulder_y=22.5,
        elbow_y=17.5,
        hand_y=12.0,
        neck_y=24.0,
    )

    sculpt_humanoid_leg_pair(
        p["upper_leg_l"],
        p["lower_leg_l"],
        p["upper_leg_r"],
        p["lower_leg_r"],
        hip_x=3,
        hip_y=13,
        knee_y=7,
        boot_h=5,
        thigh_col="steel_dark",
        shin_col="steel_dark",
        boot_col="oak_mid",
        cuff_col="oak_light",
        sole_col="umber_shadow",
        toe_strap_col="royal_navy",
        knee_pad_col="slate_charcoal",
    )

    # Torso: blue tunic + rounded silver chestplate + blue collar scarf w/ gold clasp + brown belt w/ gold buckle + front tabard
    t = p["torso"]
    t.fill_chamfer_box(-4, 4, 13, 24, -2, 2, "royal_navy", bevel_xz=True)
    t.fill_chamfer_box(-3, 3, 12, 13, -1, 1, "royal_navy", bevel_xz=False)
    t.fill_box(-2, 11, 2, 2, 15, 3, "royal_navy")
    for y in range(11, 15):
        t.set_sym(2, y, 3, "brass_gold")
    for dx in range(-4, 5):
        for dz in (-2, -1, 0, 1, 2):
            if abs(dx) == 4 and abs(dz) == 2:
                continue
            t.set(dx, 15, dz, "walnut_timber")
    t.fill_box(-1, 15, 3, 1, 16, 3, "brass_gold")
    for y in range(16, 19):
        t.set_sym(2, y, 3, "brass_gold")
    t.fill_chamfer_box(-3, 3, 18, 22, 1, 3, "silver_steel_hi", bevel_xz=True)
    t.fill_box(-2, 19, 3, 2, 22, 3, "silver_steel_hi")
    t.fill_box(-3, 18, 2, 3, 18, 3, "steel_mid")
    t.fill_box(-3, 17, -3, 3, 22, -2, "steel_mid")
    t.fill_chamfer_box(-4, 4, 23, 24, -3, 3, "royal_navy", bevel_xz=True)
    t.fill_box(-2, 23, 3, 2, 24, 3, "sky_dress_blue")
    t.set(2, 23, 3, "brass_gold")
    t.set(2, 24, 3, "brass_gold")

    sculpt_humanoid_arm_pair(
        p["upper_arm_l"],
        p["lower_arm_l"],
        p["upper_arm_r"],
        p["lower_arm_r"],
        arm_x=7,
        shoulder_y=22,
        elbow_y=18,
        hand_y=12,
        sleeve_col="royal_navy",
        pauldron_col="silver_steel_hi",
        pauldron_trim_col="steel_mid",
        forearm_col="ivory_bone",
        cuff_col="walnut_timber",
        bracer_col="silver_steel_hi",
        hand_col="skin_warm",
    )

    # Right hand sword (Part_weapon_r) held outward & forward so clearly visible at all turntable angles
    sw = char.add_part("Part_weapon_r", "Part_lower_arm_r", (-7.0, 12.0, 1.0), role="weapon_r")
    sw.fill_box(-8, 12, 0, -7, 13, 1, "walnut_timber")
    sw.fill_box(-8, 12, -1, -7, 12, -1, "brass_gold")
    sw.fill_box(-10, 12, 2, -6, 13, 2, "brass_gold")
    sw.draw_line_6conn((-8.0, 13.0, 3.0), (-10.5, 22.0, 9.5), "silver_steel_hi", radius=0.45)
    sw.draw_line_6conn((-8.0, 12.5, 3.0), (-10.0, 21.0, 9.0), "steel_mid", radius=0.0)

    # Head + lush spiky chestnut anime hair (total height y=0..39 = 40 vox = 1.60m)
    h = p["head"]
    sculpt_chibi_head(
        h,
        y_neck=24,
        y_chin=25,
        y_crown=33,
        half_w=5,
        half_d=4,
        skin_main="skin_warm",
        skin_hi="skin_base",
        skin_shd="skin_shadow",
        blush="cheek_blush",
        eye_y=28,
        iris_col="brass_gold",
        brow_col="chestnut_dark",
    )
    # Fuller rounded hair dome + flared side tufts + bold spikes
    h.fill_chamfer_box(-6, 6, 31, 35, -5, 4, "chestnut_mid", bevel_xz=True, bevel_top=True)
    h.fill_box(-5, 27, -5, 5, 34, -4, "chestnut_dark")
    h.fill_box(-6, 29, -4, -5, 34, 1, "chestnut_mid")
    h.fill_box(5, 29, -4, 6, 34, 1, "chestnut_mid")
    h.fill_box(-5, 27, 2, -5, 32, 3, "chestnut_mid")
    h.fill_box(5, 27, 2, 5, 32, 3, "chestnut_mid")
    # Swept multi-layered bangs over forehead
    for dx in (-5, -4, -3, -2, -1, 0, 1, 2, 3, 4, 5):
        h.set(dx, 33, 5, "chestnut_mid")
    for dx in (-4, -3, -1, 0, 1, 3, 4):
        h.set(dx, 32, 5, "chestnut_bright" if dx in (-1, 1) else "chestnut_mid")
    h.set(-2, 31, 5, "chestnut_mid")
    h.set(0, 31, 5, "chestnut_bright")
    h.set(2, 31, 5, "chestnut_mid")
    h.set(0, 30, 5, "chestnut_bright")
    # Thick layered crown spikes reaching y=39
    h.fill_chamfer_box(-4, 4, 35, 37, -3, 3, "chestnut_mid", bevel_xz=True)
    spikes = [
        ((-1.0, 36.0, 0.0), (-2.5, 39.0, 1.0), "chestnut_bright"),
        ((1.0, 36.0, -1.0), (2.5, 39.0, -1.0), "chestnut_bright"),
        ((0.0, 36.0, 1.0), (0.0, 38.5, 3.0), "chestnut_mid"),
        ((-4.5, 34.0, 0.0), (-7.5, 36.5, 0.0), "chestnut_bright"),
        ((4.5, 34.0, 0.0), (7.5, 36.5, 0.0), "chestnut_bright"),
        ((-4.5, 31.5, -1.5), (-7.0, 33.0, -1.5), "chestnut_mid"),
        ((4.5, 31.5, -1.5), (7.0, 33.0, -1.5), "chestnut_mid"),
        ((0.0, 35.0, -3.0), (-1.5, 38.0, -5.0), "chestnut_dark"),
    ]
    for p0, p1, col in spikes:
        h.draw_line_6conn(p0, p1, col, radius=0.65)

    char.animations = build_aren_gltf_animations(char)
    return char


# ---------------------------------------------------------------------------
# 2. Baron (巴隆) — 44 voxels = 1.76m (wide stocky tank + big beard + slotted visor)
# ---------------------------------------------------------------------------
def build_baron(pal: PaletteV5) -> ModularVoxelCharacter:
    char = ModularVoxelCharacter(
        "baron",
        rig_type="humanoid",
        palette=pal,
        stride_spec={
            "step_length_m": 0.54,
            "run_step_length_m": 0.68,
            "step_height_m": 0.12,
            "run_step_height_m": 0.18,
            "stance_half_width_m": 0.14,
            "rest_hip_y_m": 0.48,
        },
    )
    p = _add_humanoid_skeleton(
        char,
        hip_x=3,
        hip_y=12.0,
        knee_y=6.0,
        arm_x=9,
        shoulder_y=23.5,
        elbow_y=18.0,
        hand_y=11.0,
        neck_y=26.0,
    )

    sculpt_humanoid_leg_pair(
        p["upper_leg_l"],
        p["lower_leg_l"],
        p["upper_leg_r"],
        p["lower_leg_r"],
        hip_x=3,
        hip_y=12,
        knee_y=6,
        boot_h=4,
        thigh_col="umber_shadow",
        shin_col="steel_dark",
        boot_col="walnut_timber",
        cuff_col="steel_mid",
        sole_col="umber_shadow",
        knee_pad_col="steel_mid",
    )

    # Broad heavy iron-steel armor barrel chest + muted dark olive tasset guard skirt (no checkerboard)
    t = p["torso"]
    t.fill_chamfer_box(-6, 6, 14, 25, -3, 3, "steel_dark", bevel_xz=True)
    t.fill_chamfer_box(-4, 4, 12, 14, -2, 2, "umber_shadow", bevel_xz=True)
    # Domed dark iron front breastplate + subtle brass heraldic crest + back armor detail
    t.fill_chamfer_box(-5, 5, 17, 23, 2, 4, "steel_dark", bevel_xz=True)
    t.fill_box(-4, 18, 4, 4, 22, 4, "steel_mid")
    t.fill_box(-1, 19, 4, 1, 22, 4, "brass_gold")
    # Sculpted back armor plates + diagonal brown strap + gold rivets (clear from behind in town!)
    t.fill_chamfer_box(-5, 5, 17, 23, -4, -3, "slate_charcoal", bevel_xz=True)
    t.fill_box(-3, 18, -4, 3, 22, -4, "steel_mid")
    t.draw_line_6conn((-4.0, 24.0, -4.0), (4.0, 16.0, -4.0), "walnut_timber", radius=0.0)
    t.set_sym(3, 23, -3, "brass_gold")
    # Flared muted dark-olive tasset armor skirt at y=9..14 with dark steel hem & solid slate tabard
    t.fill_chamfer_box(-6, 6, 9, 14, -3, 3, "baron_olive_armor", bevel_xz=True)
    for dx in range(-5, 6):
        t.set(dx, 9, 3, "slate_charcoal")
        t.set(dx, 9, -3, "slate_charcoal")
    # Solid dark slate center tabard strip with brass trim (replaces bright white/black checkerboard)
    for y in range(9, 15):
        t.fill_box(-2, y, 3, 2, y, 3, "slate_charcoal")
        t.fill_box(-1, y, -3, 1, y, -3, "slate_charcoal")
    t.fill_box(-1, 9, 3, 1, 10, 3, "brass_gold")
    # Broad leather belt + brass buckle
    t.fill_chamfer_box(-6, 6, 15, 16, -3, 4, "walnut_timber", bevel_xz=True)
    t.fill_box(-1, 15, 4, 1, 16, 4, "brass_gold")
    t.fill_chamfer_box(-4, 4, 24, 26, -2, 3, "steel_mid", bevel_xz=True)

    # Thick iron sleeves + massive brown leather/gold pauldrons + dark leather gauntlets
    sculpt_humanoid_arm_pair(
        p["upper_arm_l"],
        p["lower_arm_l"],
        p["upper_arm_r"],
        p["lower_arm_r"],
        arm_x=9,
        shoulder_y=23,
        elbow_y=18,
        hand_y=11,
        sleeve_col="steel_dark",
        pauldron_col="walnut_timber",
        pauldron_trim_col="brass_gold",
        forearm_col="oak_mid",
        cuff_col="walnut_timber",
        bracer_col="umber_shadow",
        hand_col="oak_mid",
    )
    # Extra bulky domed brown leather pauldron caps with brass trim
    for ua, sgn in ((p["upper_arm_l"], 1), (p["upper_arm_r"], -1)):
        for dx in (7, 8, 9, 10):
            for dy in (22, 23, 24, 25):
                for dz in (-2, -1, 0, 1, 2):
                    if dy == 25 and (dx in (7, 10) or abs(dz) == 2):
                        continue
                    col = "brass_gold" if dy == 22 else ("oak_mid" if dy == 25 or abs(dz) == 0 else "walnut_timber")
                    ua.set(sgn * dx, dy, dz, col)

    # Head: BIG broad head (half_w=6) + huge chestnut beard & mustache + dark iron visor helmet + spike (44 vox = 1.76m!)
    h = p["head"]
    sculpt_chibi_head(
        h,
        y_neck=26,
        y_chin=27,
        y_crown=36,
        half_w=6,
        half_d=4,
        skin_main="skin_warm",
        skin_hi="skin_base",
        skin_shd="skin_shadow",
        blush=None,
        eye_y=32,
        iris_col="chestnut_dark",
        brow_col="chestnut_dark",
    )
    # Full wide chestnut beard covering jaw & chest
    h.fill_chamfer_box(-5, 5, 25, 30, 1, 5, "chestnut_mid", bevel_xz=True, bevel_bottom=True)
    h.fill_box(-3, 23, 3, 3, 25, 5, "chestnut_dark")
    h.fill_box(-4, 26, 5, 4, 29, 5, "chestnut_mid")
    h.fill_box(-4, 29, 5, 4, 30, 5, "chestnut_bright")
    h.set(0, 29, 5, "chestnut_mid")
    h.fill_box(-1, 30, 5, 1, 31, 5, "skin_warm")  # broad nose
    # Fierce thick brows
    h.fill_box(-4, 34, 5, -1, 34, 5, "chestnut_dark")
    h.fill_box(1, 34, 5, 4, 34, 5, "chestnut_dark")

    # Dark iron-steel helmet dome + steel/gold brow crest + slotted grill visor + spike (y=35..43 = 44 vox)
    h.fill_chamfer_box(-6, 6, 35, 40, -5, 5, "steel_dark", bevel_xz=True, bevel_top=True)
    h.fill_box(-5, 29, -5, 5, 35, -3, "slate_charcoal")
    h.fill_box(-6, 28, -2, -6, 35, 3, "steel_dark")
    h.fill_box(6, 28, -2, 6, 35, 3, "steel_dark")
    h.fill_box(-5, 35, 5, 5, 38, 5, "steel_dark")
    for dx in range(-5, 6):
        h.set(dx, 35, 5, "brass_gold")
    for sx in (-4, -2, 2, 4):
        h.set(sx, 36, 5, "slate_charcoal")
        h.set(sx, 37, 5, "slate_charcoal")
    h.fill_box(-1, 35, 5, 1, 39, 5, "brass_gold")
    h.fill_box(-1, 37, -4, 1, 40, 4, "steel_mid")
    h.fill_box(-1, 40, -1, 1, 41, 1, "steel_mid")
    h.set(0, 42, 0, "silver_steel_hi")
    h.set(0, 43, 0, "silver_steel_hi")

    # Heavy Iron Warhammer / Greataxe held in right hand (Part_weapon_r, single 6-connected component)
    wh = char.add_part("Part_weapon_r", "Part_lower_arm_r", (-9.0, 11.0, 1.0), role="weapon_r")
    wh.draw_line_6conn((-9.0, 7.0, -0.5), (-10.5, 24.0, 5.5), "walnut_timber", radius=0.45)
    wh.fill_box(-10, 6, -1, -9, 7, 0, "brass_gold")
    wh.fill_box(-11, 21, 3, -9, 23, 5, "brass_gold")
    wh.fill_chamfer_box(-13, -8, 22, 27, 4, 8, "steel_dark", bevel_xz=False)
    wh.fill_box(-13, 23, 7, -8, 26, 9, "steel_mid")
    wh.fill_box(-12, 23, 9, -9, 26, 9, "silver_steel_hi")
    wh.fill_box(-11, 24, 3, -10, 26, 4, "steel_mid")
    return char


# ---------------------------------------------------------------------------
# 3. Lina (莉娜) — 38 voxels = 1.52m
# ---------------------------------------------------------------------------
def build_lina(pal: PaletteV5) -> ModularVoxelCharacter:
    char = ModularVoxelCharacter(
        "lina",
        rig_type="humanoid",
        palette=pal,
        stride_spec={
            "step_length_m": 0.50,
            "run_step_length_m": 0.66,
            "step_height_m": 0.12,
            "run_step_height_m": 0.19,
            "stance_half_width_m": 0.11,
            "rest_hip_y_m": 0.52,
        },
    )
    p = _add_humanoid_skeleton(
        char,
        hip_x=3,
        hip_y=13.0,
        knee_y=7.0,
        arm_x=6,
        shoulder_y=21.5,
        elbow_y=17.0,
        hand_y=12.0,
        neck_y=23.0,
    )

    sculpt_humanoid_leg_pair(
        p["upper_leg_l"],
        p["lower_leg_l"],
        p["upper_leg_r"],
        p["lower_leg_r"],
        hip_x=3,
        hip_y=13,
        knee_y=7,
        boot_h=5,
        thigh_col="skin_warm",
        shin_col="skin_warm",
        boot_col="oak_mid",
        cuff_col="oak_light",
        sole_col="umber_shadow",
        half_w=1,
    )
    for leg in (p["upper_leg_l"], p["upper_leg_r"]):
        for y in range(7, 13):
            for dx in (4, -4):
                for dz in (-1, 0, 1):
                    leg.unset(dx, y, dz)

    t = p["torso"]
    t.fill_chamfer_box(-4, 4, 15, 22, -2, 2, "plaster_cream", bevel_xz=True)
    for y in range(10, 15):
        hw = 5 if y <= 12 else 4
        t.fill_chamfer_box(-hw, hw, y, y, -3 if y <= 12 else -2, 3 if y <= 12 else 2, "plaster_cream", bevel_xz=True)
    for dx in range(-4, 5):
        t.set(dx, 10, 3, "brass_gold")
        t.set(dx, 10, -3, "brass_gold")
    for y in range(11, 21):
        hw_p = 1 if y <= 12 else 2
        for dx in range(-hw_p, hw_p + 1):
            t.set(dx, y, 3 if y <= 13 else 2, "crimson_ribbon")
    t.set(0, 11, 3, "brass_gold")
    t.set_sym(1, 12, 3, "brass_gold")
    t.set_sym(2, 13, 3, "brass_gold")
    for y in range(14, 21):
        t.set_sym(2, y, 2, "brass_gold")
    t.fill_chamfer_box(-4, 4, 15, 16, -2, 2, "walnut_timber", bevel_xz=True)
    # Flared crimson hooded capelet + gold trim
    t.fill_chamfer_box(-5, 5, 20, 23, -3, 3, "crimson_ribbon", bevel_xz=True)
    for dx in range(-4, 5):
        t.set(dx, 20, 3, "brass_gold")
        t.set(dx, 20, -3, "brass_gold")
    t.set(0, 22, 3, "plaster_cream")
    t.set(0, 21, 3, "brass_gold")

    sculpt_humanoid_arm_pair(
        p["upper_arm_l"],
        p["lower_arm_l"],
        p["upper_arm_r"],
        p["lower_arm_r"],
        arm_x=6,
        shoulder_y=21,
        elbow_y=17,
        hand_y=12,
        sleeve_col="plaster_cream",
        pauldron_col="crimson_ribbon",
        pauldron_trim_col="brass_gold",
        forearm_col="plaster_cream",
        cuff_col="crimson_ribbon",
        bracer_col="brass_gold",
        hand_col="skin_warm",
    )

    # Offset staff cleanly outward (-X) & forward (+Z) so it never clips chest/skirt at +45°/+90°
    st = char.add_part("Part_weapon_r", "Part_lower_arm_r", (-7.5, 12.5, 1.5), role="weapon_r")
    st.draw_line_6conn((-8.0, 5.0, 2.5), (-8.5, 24.0, 5.5), "oak_light", radius=0.0)
    st.fill_box(-9, 24, 4, -7, 25, 6, "brass_gold")
    st.fill_box(-8, 25, 4, -8, 27, 6, "wind_cyan_bright")
    st.set(-8, 26, 5, "plaster_cream")

    h = p["head"]
    sculpt_chibi_head(
        h,
        y_neck=23,
        y_chin=24,
        y_crown=33,
        half_w=5,
        half_d=4,
        skin_main="skin_warm",
        skin_hi="skin_base",
        skin_shd="skin_shadow",
        blush="cheek_blush",
        eye_y=27,
        iris_col="sky_dress_blue",
        brow_col="blonde_shadow",
    )
    h.fill_chamfer_box(-5, 5, 31, 36, -5, 4, "blonde_gold", bevel_xz=True, bevel_top=True)
    h.fill_box(-4, 26, -5, 4, 34, -4, "blonde_shadow")
    h.fill_box(-5, 24, 1, -5, 32, 3, "blonde_gold")
    h.fill_box(5, 24, 1, 5, 32, 3, "blonde_gold")
    for dx in (-4, -3, -2, 0, 2, 3, 4):
        h.set(dx, 32, 5, "blonde_gold")
    for dx in (-3, -1, 1, 3):
        h.set(dx, 31, 5, "blonde_gold")
    h.set(-1, 30, 5, "blonde_shadow")
    h.set(2, 30, 5, "blonde_gold")
    h.fill_box(-3, 36, -2, 3, 37, 2, "blonde_gold")

    # Crimson ribbon ties + plush sweeping curled blonde twin-tails
    for side in (-1, 1):
        if side < 0:
            h.fill_box(-7, 33, -1, -6, 35, 1, "crimson_ribbon")
        else:
            h.fill_box(6, 33, -1, 7, 35, 1, "crimson_ribbon")
        pts = [
            (side * 6.0, 34.0, 0.0),
            (side * 8.5, 35.5, -1.0),
            (side * 10.5, 32.5, -1.5),
            (side * 10.5, 27.0, -1.5),
            (side * 9.5, 22.5, -1.0),
            (side * 11.0, 20.5, 0.0),
        ]
        for idx_p in range(len(pts) - 1):
            col = "blonde_shadow" if idx_p >= len(pts) - 2 else "blonde_gold"
            h.draw_line_6conn(pts[idx_p], pts[idx_p + 1], col, radius=1.35 if idx_p < 3 else 0.95)
    return char


# ---------------------------------------------------------------------------
# 4. Kai (凯) — 40 voxels = 1.60m
# ---------------------------------------------------------------------------
def build_kai(pal: PaletteV5) -> ModularVoxelCharacter:
    char = ModularVoxelCharacter(
        "kai",
        rig_type="humanoid",
        palette=pal,
        stride_spec={
            "step_length_m": 0.56,
            "run_step_length_m": 0.72,
            "step_height_m": 0.13,
            "run_step_height_m": 0.21,
            "stance_half_width_m": 0.12,
            "rest_hip_y_m": 0.52,
        },
    )
    p = _add_humanoid_skeleton(
        char,
        hip_x=3,
        hip_y=13.0,
        knee_y=7.0,
        arm_x=7,
        shoulder_y=22.5,
        elbow_y=17.5,
        hand_y=12.0,
        neck_y=24.0,
    )

    sculpt_humanoid_leg_pair(
        p["upper_leg_l"],
        p["lower_leg_l"],
        p["upper_leg_r"],
        p["lower_leg_r"],
        hip_x=3,
        hip_y=13,
        knee_y=7,
        boot_h=5,
        thigh_col="deep_indigo",
        shin_col="deep_indigo",
        boot_col="oak_mid",
        cuff_col="oak_light",
        sole_col="umber_shadow",
        toe_strap_col="slime_teal",
    )

    t = p["torso"]
    t.fill_chamfer_box(-4, 4, 13, 24, -2, 2, "royal_navy", bevel_xz=True)
    t.fill_chamfer_box(-3, 3, 12, 13, -1, 1, "deep_indigo", bevel_xz=False)
    t.fill_box(-3, 11, 2, 3, 15, 2, "royal_navy")
    t.fill_box(-3, 11, -2, 3, 15, -2, "deep_indigo")
    t.fill_chamfer_box(-4, 4, 15, 16, -2, 2, "walnut_timber", bevel_xz=True)
    t.fill_box(-1, 15, 3, 1, 16, 3, "brass_gold")
    t.fill_chamfer_box(-5, 5, 22, 24, -3, 3, "royal_navy", bevel_xz=True)
    t.set_sym(2, 23, 3, "flower_pink")
    t.set_sym(3, 24, 2, "flower_pink")
    t.fill_box(-3, 21, -3, 3, 24, -3, "deep_indigo")

    sculpt_humanoid_arm_pair(
        p["upper_arm_l"],
        p["lower_arm_l"],
        p["upper_arm_r"],
        p["lower_arm_r"],
        arm_x=7,
        shoulder_y=22,
        elbow_y=18,
        hand_y=12,
        sleeve_col="royal_navy",
        pauldron_col=None,
        forearm_col="ivory_bone",
        cuff_col="walnut_timber",
        bracer_col="plaster_cream",
        hand_col="skin_warm",
    )

    h = p["head"]
    sculpt_chibi_head(
        h,
        y_neck=24,
        y_chin=25,
        y_crown=33,
        half_w=5,
        half_d=4,
        skin_main="skin_warm",
        skin_hi="skin_base",
        skin_shd="skin_shadow",
        blush=None,
        eye_y=28,
        iris_col="wind_cyan_bright",
        brow_col="silver_hair_mid",
    )
    h.fill_chamfer_box(-6, 6, 31, 35, -5, 4, "silver_hair_hi", bevel_xz=True, bevel_top=True)
    h.fill_box(-5, 27, -5, 5, 34, -4, "silver_hair_mid")
    h.set_sym(4, 26, -4, "wind_cyan_bright")
    h.fill_box(-6, 28, -2, -5, 33, 3, "silver_hair_mid")
    h.fill_box(5, 28, -2, 6, 33, 3, "silver_hair_mid")
    for dx in (-5, -4, -2, -1, 0, 1, 2, 4, 5):
        h.set(dx, 32, 5, "silver_hair_hi")
    h.set(0, 31, 5, "silver_hair_mid")
    h.set(-3, 31, 5, "silver_hair_hi")
    h.set(3, 31, 5, "silver_hair_hi")
    h.set(0, 30, 5, "silver_hair_hi")

    # Snug brass-and-cyan forehead goggles perched tight on brow at y=33..34, z=4..5
    h.fill_box(-5, 33, 4, 5, 34, 4, "oak_mid")
    h.fill_box(-4, 33, 5, -1, 34, 5, "brass_gold")
    h.fill_box(1, 33, 5, 4, 34, 5, "brass_gold")
    h.set(-3, 33, 5, "wind_cyan_bright")
    h.set(-2, 33, 5, "wind_cyan_bright")
    h.set(2, 33, 5, "wind_cyan_bright")
    h.set(3, 33, 5, "wind_cyan_bright")
    h.fill_box(0, 33, 5, 0, 34, 5, "roast_ink")

    # Sharper spiky silver hair tufts up to y=39 (40 vox = 1.60m)
    h.fill_chamfer_box(-4, 4, 35, 36, -3, 3, "silver_hair_hi", bevel_xz=True)
    kai_spikes = [
        ((-1.5, 36.0, 0.0), (-3.0, 39.0, 1.0), "silver_hair_hi"),
        ((1.5, 36.0, -1.0), (3.0, 39.0, -1.5), "silver_hair_hi"),
        ((0.0, 36.0, 1.0), (0.0, 39.0, 2.5), "silver_hair_hi"),
        ((0.0, 35.5, -2.5), (0.0, 38.0, -4.5), "silver_hair_mid"),
        ((-4.5, 34.0, 0.0), (-7.8, 37.0, 0.0), "silver_hair_mid"),
        ((4.5, 34.0, 0.0), (7.8, 37.0, 0.0), "silver_hair_mid"),
        ((-4.5, 31.5, -1.5), (-7.0, 33.5, -1.5), "silver_hair_mid"),
        ((4.5, 31.5, -1.5), (7.0, 33.5, -1.5), "silver_hair_mid"),
    ]
    for p0, p1, col in kai_spikes:
        h.draw_line_6conn(p0, p1, col, radius=0.45)
    h.set(0, 39, 2, "silver_hair_hi")
    h.set(-3, 39, 1, "silver_hair_hi")
    h.set(3, 39, -1, "silver_hair_hi")
    return char


# ---------------------------------------------------------------------------
# 5. Mia (米娅) — 38 voxels = 1.52m
# ---------------------------------------------------------------------------
def build_mia(pal: PaletteV5) -> ModularVoxelCharacter:
    char = ModularVoxelCharacter(
        "mia",
        rig_type="humanoid",
        palette=pal,
        stride_spec={
            "step_length_m": 0.50,
            "run_step_length_m": 0.66,
            "step_height_m": 0.12,
            "run_step_height_m": 0.19,
            "stance_half_width_m": 0.11,
            "rest_hip_y_m": 0.52,
        },
    )
    p = _add_humanoid_skeleton(
        char,
        hip_x=3,
        hip_y=13.0,
        knee_y=7.0,
        arm_x=6,
        shoulder_y=21.5,
        elbow_y=17.0,
        hand_y=12.0,
        neck_y=23.0,
    )

    sculpt_humanoid_leg_pair(
        p["upper_leg_l"],
        p["lower_leg_l"],
        p["upper_leg_r"],
        p["lower_leg_r"],
        hip_x=3,
        hip_y=13,
        knee_y=7,
        boot_h=5,
        thigh_col="skin_warm",
        shin_col="skin_warm",
        boot_col="oak_mid",
        cuff_col="oak_light",
        sole_col="umber_shadow",
        half_w=1,
    )
    for leg in (p["upper_leg_l"], p["upper_leg_r"]):
        for y in range(7, 13):
            for dx in (4, -4):
                for dz in (-1, 0, 1):
                    leg.unset(dx, y, dz)

    t = p["torso"]
    t.fill_chamfer_box(-4, 4, 15, 22, -2, 2, "sky_dress_blue", bevel_xz=True)
    for y in range(10, 15):
        hw = 5 if y <= 12 else 4
        t.fill_chamfer_box(-hw, hw, y, y, -3 if y <= 12 else -2, 3 if y <= 12 else 2, "sky_dress_blue", bevel_xz=True)
    t.fill_box(-3, 11, 2, 3, 21, 3, "bakery_amber")
    for y in range(11, 15):
        t.fill_box(-3, y, 3, 3, y, 3, "bakery_amber")
    for dx in range(-4, 5):
        t.set(dx, 16, 3 if abs(dx) <= 3 else 2, "plaster_cream")
    t.fill_box(-1, 15, 3, 1, 17, 4, "plaster_cream")
    t.set(0, 16, 4, "bakery_amber")
    t.set_sym(1, 14, 3, "plaster_cream")
    t.fill_box(-3, 22, 2, 3, 22, 3, "plaster_cream")
    t.set(0, 21, 3, "plaster_cream")

    sculpt_humanoid_arm_pair(
        p["upper_arm_l"],
        p["lower_arm_l"],
        p["upper_arm_r"],
        p["lower_arm_r"],
        arm_x=6,
        shoulder_y=21,
        elbow_y=17,
        hand_y=12,
        sleeve_col="sky_dress_blue",
        pauldron_col="sky_dress_blue",
        pauldron_trim_col="plaster_cream",
        forearm_col="skin_warm",
        cuff_col=None,
        bracer_col=None,
        hand_col="skin_warm",
    )

    # Woven bread basket in left hand (Part_weapon_l) - bigger & richer with golden loaves!
    bk = char.add_part("Part_weapon_l", "Part_lower_arm_l", (6.0, 12.5, 1.0), role="weapon_l")
    bk.fill_chamfer_box(5, 10, 10, 13, 0, 5, "oak_mid", bevel_xz=True)
    for dx in range(6, 10):
        bk.set(dx, 13, 1, "oak_light")
        bk.set(dx, 13, 4, "oak_light")
    bk.draw_line_6conn((7.5, 13.0, 0.0), (7.5, 16.5, 2.5), "oak_light", radius=0.0)
    bk.draw_line_6conn((7.5, 16.5, 2.5), (7.5, 13.0, 5.0), "oak_light", radius=0.0)
    bk.fill_box(6, 14, 1, 9, 15, 4, "bakery_amber")
    bk.set(7, 15, 2, "terracotta_bright")
    bk.set(8, 15, 3, "terracotta_bright")

    h = p["head"]
    sculpt_chibi_head(
        h,
        y_neck=23,
        y_chin=24,
        y_crown=33,
        half_w=5,
        half_d=4,
        skin_main="skin_warm",
        skin_hi="skin_base",
        skin_shd="skin_shadow",
        blush="cheek_blush",
        eye_y=27,
        iris_col="chestnut_bright",
        brow_col="auburn_mia",
    )
    h.fill_chamfer_box(-5, 5, 31, 35, -5, 4, "auburn_mia", bevel_xz=True, bevel_top=True)
    h.fill_box(-4, 26, -5, 4, 34, -4, "terracotta_dark")
    h.fill_box(-5, 24, 2, -5, 32, 3, "auburn_mia")
    h.fill_box(5, 24, 2, 5, 32, 3, "auburn_mia")
    for dx in (-4, -3, -2, -1, 0, 1, 2, 3, 4):
        h.set(dx, 32, 5, "auburn_mia")
    for dx in (-2, 0, 2):
        h.set(dx, 31, 5, "terracotta_bright" if dx == 0 else "auburn_mia")
    h.fill_box(-3, 35, -2, 3, 35, 2, "auburn_mia")
    # Bigger plumper twin hair buns + cream hairbands (y=37 -> 38 vox)
    for side in (-1, 1):
        bx = side * 7.0
        h.fill_ellipsoid(bx, 34.5, 0.0, 2.7, 2.7, 2.5, "auburn_mia")
        h.set(side * 6, 37, 0, "auburn_mia")
        h.set(side * 7, 37, 0, "terracotta_bright")
        h.fill_box(side * 5 if side > 0 else -5, 32, -2, side * 5 if side > 0 else -5, 35, 2, "plaster_cream")
        h.set(side * 4, 34, 1, "plaster_cream")
        h.set(side * 4, 35, 0, "plaster_cream")
        h.set(side * 8, 36, 1, "terracotta_bright")
    return char


# ---------------------------------------------------------------------------
# 6. Morris (莫里斯) — 42 voxels = 1.68m
# ---------------------------------------------------------------------------
def build_morris(pal: PaletteV5) -> ModularVoxelCharacter:
    char = ModularVoxelCharacter(
        "morris",
        rig_type="humanoid",
        palette=pal,
        stride_spec={
            "step_length_m": 0.52,
            "run_step_length_m": 0.66,
            "step_height_m": 0.12,
            "run_step_height_m": 0.17,
            "stance_half_width_m": 0.12,
            "rest_hip_y_m": 0.52,
        },
    )
    p = _add_humanoid_skeleton(
        char,
        hip_x=3,
        hip_y=13.0,
        knee_y=7.0,
        arm_x=7,
        shoulder_y=23.5,
        elbow_y=18.0,
        hand_y=12.0,
        neck_y=25.0,
    )

    sculpt_humanoid_leg_pair(
        p["upper_leg_l"],
        p["lower_leg_l"],
        p["upper_leg_r"],
        p["lower_leg_r"],
        hip_x=3,
        hip_y=13,
        knee_y=7,
        boot_h=5,
        thigh_col="stone_cool_mid",
        shin_col="stone_cool_mid",
        boot_col="walnut_timber",
        cuff_col="oak_mid",
        sole_col="umber_shadow",
    )

    t = p["torso"]
    t.fill_chamfer_box(-5, 5, 14, 24, -2, 2, "morris_coat_green", bevel_xz=True)
    t.fill_chamfer_box(-3, 3, 12, 14, -1, 1, "stone_cool_mid", bevel_xz=False)
    # Flared tailcoat tails
    t.fill_box(-5, 10, -3, 5, 15, -2, "morris_coat_green")
    t.fill_box(-5, 10, -1, -4, 15, 2, "morris_coat_green")
    t.fill_box(4, 10, -1, 5, 15, 2, "morris_coat_green")
    t.fill_box(-2, 16, 2, 2, 23, 3, "plaster_cream")
    t.fill_box(-1, 22, 3, 1, 24, 3, "ivory_bone")
    for y in (17, 19, 21):
        t.set(0, y, 3, "brass_gold")
        t.set(2, y, 3, "brass_gold")
    t.fill_box(-3, 14, 2, 3, 15, 3, "bakery_amber")
    t.fill_box(2, 11, 3, 3, 14, 3, "bakery_amber")
    t.set_sym(3, 23, 3, "brass_gold")
    t.set_sym(2, 24, 3, "brass_gold")
    t.fill_box(-3, 24, -2, 3, 24, 2, "morris_coat_green")

    sculpt_humanoid_arm_pair(
        p["upper_arm_l"],
        p["lower_arm_l"],
        p["upper_arm_r"],
        p["lower_arm_r"],
        arm_x=7,
        shoulder_y=23,
        elbow_y=18,
        hand_y=12,
        sleeve_col="morris_coat_green",
        pauldron_col=None,
        forearm_col="morris_coat_green",
        cuff_col="leaf_forest",
        bracer_col="morris_coat_green",
        hand_col="skin_warm",
    )

    cn = char.add_part("Part_weapon_r", "Part_lower_arm_r", (-6.5, 12.5, 1.0), role="weapon_r")
    cn.draw_line_6conn((-7.0, 0.0, 3.0), (-7.0, 12.0, 3.0), "walnut_timber", radius=0.0)
    cn.fill_box(-8, 12, 2, -6, 13, 4, "brass_gold")

    h = p["head"]
    sculpt_chibi_head(
        h,
        y_neck=25,
        y_chin=26,
        y_crown=36,
        half_w=5,
        half_d=4,
        skin_main="skin_warm",
        skin_hi="skin_base",
        skin_shd="skin_shadow",
        blush="cheek_blush",
        eye_y=30,
        iris_col="sky_dress_blue",
        brow_col="silver_hair_hi",
    )
    # Full silver beard + distinctive wide handlebar mustache
    h.fill_chamfer_box(-5, 5, 25, 28, 1, 5, "silver_hair_mid", bevel_xz=True, bevel_bottom=True)
    h.fill_box(-4, 26, 5, 4, 28, 5, "silver_hair_hi")
    h.fill_box(-3, 28, 5, 3, 29, 5, "silver_hair_hi")
    h.set_sym(4, 28, 5, "silver_hair_hi")
    h.set(0, 27, 5, "skin_warm")
    h.set(0, 29, 5, "skin_base")
    # Swept wavy silver crown & flared temple waves
    h.fill_chamfer_box(-6, 6, 34, 39, -5, 4, "silver_hair_hi", bevel_xz=True, bevel_top=True)
    h.fill_box(-5, 27, -5, 5, 35, -4, "silver_hair_mid")
    h.fill_box(-6, 30, -3, -5, 35, 2, "silver_hair_hi")
    h.fill_box(5, 30, -3, 6, 35, 2, "silver_hair_hi")
    h.fill_box(-4, 39, -3, 4, 41, 2, "silver_hair_hi")
    h.fill_box(-2, 41, -1, 2, 41, 1, "silver_hair_hi")
    return char


# ---------------------------------------------------------------------------
# 7. Slime (逆流史莱姆) — 23 voxels = 0.92m (round upright dome, dual sprouts, NO tail)
# ---------------------------------------------------------------------------
def build_slime(pal: PaletteV5) -> ModularVoxelCharacter:
    char = ModularVoxelCharacter(
        "slime",
        rig_type="slime",
        palette=pal,
        stride_spec={
            "step_length_m": 0.64,
            "run_step_length_m": 0.80,
            "step_height_m": 0.16,
            "run_step_height_m": 0.24,
        },
    )
    body = char.add_part("Part_torso", None, (0.0, 0.0, 0.0), role="torso")
    sprout = char.add_part("Part_head", "Part_torso", (0.0, 16.0, 0.0), role="sprout")

    profile = {
        0: 7.4,
        1: 8.8,
        2: 9.7,
        3: 10.3,
        4: 10.5,
        5: 10.5,
        6: 10.2,
        7: 9.7,
        8: 9.0,
        9: 8.1,
        10: 7.1,
        11: 6.0,
        12: 4.9,
        13: 3.8,
        14: 2.7,
        15: 1.8,
    }
    for y, r in profile.items():
        ir = int(math.ceil(r)) + 1
        for x in range(-ir, ir + 1):
            for z in range(-ir, ir + 1):
                d = math.sqrt(x * x + z * z)
                if d <= r:
                    col = "slime_teal_dark" if y <= 2 else "slime_teal"
                    body.set(x, y, z, col)

    # Crisp tiered glossy highlight spots on upper-left dome surface (-X, +Z) matching slime_front_ortho.png
    for x in range(-8, 0):
        for y in range(9, 15):
            front_zs = [z for z in range(0, 12) if body.has(x, y, z)]
            if not front_zs:
                continue
            fz = max(front_zs)
            # Small lower dot at (-7, 9..10) + diagonal oval sheen at (-6..-3, 11..13)
            if (x == -6 and y in (9, 10)) or (x in (-5, -4, -3) and y in (11, 12)) or (x in (-2,) and y == 13):
                body.set(x, y, fz, "wind_cyan_bright")

    # Two tall vertical oval dark eyes on +Z front dome surface (dx = +/-3..4, y = 6..9)
    for sx in (-1, 1):
        for dx_off in (3, 4):
            ex = sx * dx_off
            for ey in range(6, 10):
                front_zs = [z for z in range(0, 12) if body.has(ex, ey, z)]
                if front_zs:
                    fz = max(front_zs)
                    is_glint = (dx_off == (4 if sx < 0 else 3)) and (ey == 9)
                    body.set(ex, ey, fz, "ivory_bone" if is_glint else "deep_indigo")
                    if fz - 1 >= 0:
                        body.set(ex, ey, fz - 1, "deep_indigo")

    # Upright green sprout stem + dual symmetrical oval leaves (y=16..22 -> 23 vox = 0.92m)
    sprout.add_plug_sphere(0.0, 15.5, 0.0, 1.3, "leaf_forest")
    for y in range(16, 20):
        sprout.set(0, y, 0, "leaf_forest")
    for side in (-1, 1):
        leaf_coords = [
            (1, 19, 0, "leaf_forest"),
            (2, 19, 0, "leaf_forest"),
            (2, 20, 0, "meadow_mid"),
            (3, 20, 0, "meadow_mid"),
            (3, 20, 1, "meadow_mid"),
            (3, 20, -1, "leaf_forest"),
            (4, 21, 0, "meadow_light"),
            (4, 21, 1, "meadow_light"),
            (4, 21, -1, "meadow_mid"),
            (5, 21, 0, "meadow_light"),
            (5, 22, 0, "meadow_light"),
            (5, 22, 1, "meadow_light"),
            (6, 22, 0, "meadow_light"),
            (3, 21, 0, "meadow_light"),
            (2, 21, 0, "meadow_mid"),
        ]
        for lx, ly, lz, lcol in leaf_coords:
            sprout.set(side * lx, ly, lz, lcol)
    return char


# ---------------------------------------------------------------------------
# 8. Skeleton Warrior (骸骨战士) — 42 voxels = 1.68m
# ---------------------------------------------------------------------------
def build_skeleton_warrior(pal: PaletteV5) -> ModularVoxelCharacter:
    char = ModularVoxelCharacter(
        "skeleton_warrior",
        rig_type="humanoid",
        palette=pal,
        stride_spec={
            "step_length_m": 0.56,
            "run_step_length_m": 0.72,
            "step_height_m": 0.13,
            "run_step_height_m": 0.21,
            "stance_half_width_m": 0.12,
            "rest_hip_y_m": 0.56,
        },
    )
    p = _add_humanoid_skeleton(
        char,
        hip_x=3,
        hip_y=14.0,
        knee_y=7.0,
        arm_x=7,
        shoulder_y=24.0,
        elbow_y=18.5,
        hand_y=12.5,
        neck_y=26.0,
    )

    ul = p["upper_leg_l"]
    ll = p["lower_leg_l"]
    ur = p["upper_leg_r"]
    lr = p["lower_leg_r"]
    # Aged warm bone_shadow legs with ivory_bone front ridges + leather knee/ankle straps so legs pop against light ground
    ul.fill_box(2, 7, -1, 3, 13, 0, "bone_shadow")
    ul.fill_box(2, 9, 0, 3, 12, 0, "ivory_bone")
    ul.fill_box(2, 7, -1, 3, 8, 1, "walnut_timber")
    ul.add_plug_sphere(3.0, 14.0, 0.0, 1.35, "bone_shadow")
    ul.add_plug_sphere(3.0, 7.0, 0.0, 1.25, "walnut_timber")

    ll.add_plug_sphere(3.0, 7.0, 0.0, 1.3, "walnut_timber")
    ll.fill_box(2, 1, -1, 3, 6, 0, "bone_shadow")
    ll.fill_box(2, 3, 0, 3, 5, 0, "ivory_bone")
    ll.fill_box(2, 2, -1, 3, 2, 1, "walnut_timber")
    ll.fill_box(2, 0, -1, 4, 1, 2, "bone_shadow")
    ll.set(2, 0, 2, "umber_shadow")
    ll.set(3, 1, 2, "ivory_bone")
    ll.set(4, 0, 2, "umber_shadow")
    ur.mirror_part_from(ul)
    lr.mirror_part_from(ll)

    t = p["torso"]
    t.fill_chamfer_box(-4, 4, 13, 15, -2, 1, "bone_shadow", bevel_xz=True)
    t.fill_box(-2, 13, 1, 2, 14, 1, "ivory_bone")
    t.fill_chamfer_box(-4, 4, 15, 16, -2, 2, "walnut_timber", bevel_xz=True)
    t.fill_box(-1, 15, 2, 1, 16, 2, "brass_gold")
    t.fill_box(-2, 11, 2, 2, 14, 2, "walnut_timber")
    t.set(0, 10, 2, "umber_shadow")
    t.fill_box(-2, 12, -2, 2, 14, -2, "walnut_timber")

    for y in range(15, 27):
        col = "umber_shadow" if y % 2 == 0 else "bone_shadow"
        t.fill_box(-1, y, -2, 1, y, -1, col)

    t.fill_box(-4, 25, -2, 4, 25, 2, "bone_shadow")
    t.fill_box(-3, 25, 2, 3, 25, 2, "ivory_bone")
    t.carve_box(-2, 25, 0, 2, 25, 1)
    t.fill_box(-1, 19, 2, 1, 25, 2, "ivory_bone")

    # 3 distinct curved ribs at y=19, 21, 23 with open air gaps between ribs
    for ry in (19, 21, 23):
        hw = 3 if ry == 19 else 4
        t.fill_box(-hw, ry, 2, hw, ry, 2, "ivory_bone" if ry >= 21 else "bone_shadow")
        t.fill_box(-hw, ry, -2, -hw, ry, 2, "bone_shadow")
        t.fill_box(hw, ry, -2, hw, ry, 2, "bone_shadow")
        t.fill_box(-hw, ry, -2, hw, ry, -2, "bone_shadow")

    # Diagonal brown leather chest strap (1-vox thin, preserving open ribcage gaps)
    t.draw_line_6conn((-4.0, 25.0, 2.0), (4.0, 16.0, 2.0), "walnut_timber", radius=0.0)

    ual = p["upper_arm_l"]
    lal = p["lower_arm_l"]
    uar = p["upper_arm_r"]
    lar = p["lower_arm_r"]

    ual.fill_box(6, 19, -1, 7, 24, 0, "bone_shadow")
    ual.add_plug_sphere(6.5, 24.0, 0.0, 1.15, "bone_shadow")
    ual.add_plug_sphere(6.5, 18.5, 0.0, 1.15, "walnut_timber")
    ual.fill_chamfer_box(5, 8, 22, 25, -2, 2, "oak_mid", bevel_xz=True, bevel_top=True)
    ual.set(7, 26, 0, "silver_steel_hi")
    ual.set(9, 24, 0, "silver_steel_hi")
    ual.set(8, 25, 1, "brass_gold")

    lal.add_plug_sphere(6.5, 18.5, 0.0, 1.15, "walnut_timber")
    lal.fill_box(6, 15, -1, 7, 18, 0, "bone_shadow")
    lal.fill_box(5, 14, -1, 7, 16, 1, "walnut_timber")
    lal.fill_box(6, 12, -1, 7, 13, 1, "bone_shadow")
    lal.set(6, 12, 1, "ivory_bone")

    uar.mirror_part_from(ual)
    lar.mirror_part_from(lal)

    # Thicker chunky skeleton broadsword held outward/forward
    sw = char.add_part("Part_weapon_r", "Part_lower_arm_r", (-7.0, 12.5, 1.0), role="weapon_r")
    sw.fill_box(-8, 12, 0, -6, 13, 1, "walnut_timber")
    sw.fill_box(-9, 12, 2, -5, 13, 2, "brass_gold")
    sw.draw_line_6conn((-7.0, 13.0, 3.0), (-8.5, 20.5, 9.5), "silver_steel_hi", radius=0.55)
    sw.draw_line_6conn((-7.0, 12.5, 3.0), (-8.5, 19.5, 9.0), "steel_dark", radius=0.0)

    # Thicker 2-voxel-deep iron & wood heater shield with brass central boss
    sh = char.add_part("Part_weapon_l", "Part_lower_arm_l", (7.5, 13.5, 1.5), role="weapon_l")
    sh.fill_chamfer_box(8, 9, 9, 17, -2, 4, "steel_dark", bevel_xz=False)
    sh.fill_box(8, 10, -1, 9, 16, 3, "steel_mid")
    sh.fill_box(9, 11, 0, 9, 15, 2, "walnut_timber")
    sh.fill_box(9, 12, 0, 10, 14, 2, "brass_gold")

    h = p["head"]
    h.add_plug_sphere(0.0, 25.5, 0.0, 1.35, "bone_shadow")
    h.fill_box(-1, 26, -1, 1, 27, 0, "umber_shadow")
    h.fill_chamfer_box(-5, 5, 28, 37, -4, 4, "bone_shadow", bevel_xz=True, bevel_top=True, bevel_bottom=True)
    h.fill_box(-4, 32, 4, 4, 34, 4, "ivory_bone")
    h.fill_box(-3, 27, 1, 3, 29, 4, "bone_shadow")
    for tx in (-2, 0, 2):
        h.set(tx, 28, 4, "ivory_bone")
    for tx in (-1, 1):
        h.set(tx, 28, 4, "umber_shadow")
    for sx in (-1, 1):
        for ex in (2, 3):
            for ey in (31, 32):
                h.set(sx * ex, ey, 4, "roast_ink")
                h.set(sx * ex, ey, 3, "roast_ink")
    h.set(0, 30, 4, "roast_ink")
    h.set(0, 29, 4, "umber_shadow")
    h.fill_chamfer_box(-5, 5, 34, 39, -5, 5, "steel_mid", bevel_xz=True, bevel_top=True)
    for dx in range(-4, 5):
        h.set(dx, 34, 5, "steel_dark" if dx % 2 == 0 else "silver_steel_hi")
    h.fill_box(-5, 29, -1, -5, 34, 1, "steel_dark")
    h.fill_box(5, 29, -1, 5, 34, 1, "steel_dark")
    h.fill_box(-1, 35, -3, 1, 40, 5, "steel_dark")
    h.fill_box(0, 38, -2, 0, 41, 3, "silver_steel_hi")
    return char


# ---------------------------------------------------------------------------
# 9. Wolf (狂化灰狼) — 26 vox tall x 42 vox long quadruped (1.04m x 1.68m)
# ---------------------------------------------------------------------------
def build_wolf(pal: PaletteV5) -> ModularVoxelCharacter:
    char = ModularVoxelCharacter(
        "wolf",
        rig_type="quadruped",
        palette=pal,
        stride_spec={
            "step_length_m": 0.72,
            "run_step_length_m": 0.96,
            "step_height_m": 0.14,
            "run_step_height_m": 0.22,
            "stance_half_width_m": 0.14,
            "rest_hip_y_m": 0.48,
        },
    )

    torso = char.add_part("Part_torso", None, (0.0, 12.0, 0.0), role="torso")
    head = char.add_part("Part_head", "Part_torso", (0.0, 16.0, 8.0), role="head")
    tail = char.add_part("Part_tail", "Part_torso", (0.0, 14.0, -12.0), role="tail")

    upper_fl = char.add_part("Part_upper_leg_fl", "Part_torso", (3.5, 11.0, 5.0), role="upper_leg_fl")
    lower_fl = char.add_part("Part_lower_leg_fl", "Part_upper_leg_fl", (3.5, 5.5, 4.0), role="lower_leg_fl", tip_vox=(3.5, 0.0, 5.0))
    upper_fr = char.add_part("Part_upper_leg_fr", "Part_torso", (-3.5, 11.0, 5.0), role="upper_leg_fr")
    lower_fr = char.add_part("Part_lower_leg_fr", "Part_upper_leg_fr", (-3.5, 5.5, 4.0), role="lower_leg_fr", tip_vox=(-3.5, 0.0, 5.0))

    upper_bl = char.add_part("Part_upper_leg_bl", "Part_torso", (3.5, 12.0, -9.5), role="upper_leg_bl")
    lower_bl = char.add_part("Part_lower_leg_bl", "Part_upper_leg_bl", (3.5, 6.0, -8.5), role="lower_leg_bl", tip_vox=(3.5, 0.0, -9.5))
    upper_br = char.add_part("Part_upper_leg_br", "Part_torso", (-3.5, 12.0, -9.5), role="upper_leg_br")
    lower_br = char.add_part("Part_lower_leg_br", "Part_upper_leg_br", (-3.5, 6.0, -8.5), role="lower_leg_br", tip_vox=(-3.5, 0.0, -9.5))

    # Muscular dark charcoal-grey wolf ribcage, haunches, and spiky neck mane (NO white husky coat!)
    torso.fill_ellipsoid(0.0, 13.8, -1.5, 5.2, 4.6, 11.0, "wolf_fur_dark")
    for z in range(-12, 8):
        for x in range(-4, 5):
            for y in range(9, 19):
                if torso.has(x, y, z):
                    if y >= 17 or (abs(x) <= 1 and y >= 16):
                        torso.set(x, y, z, "slate_charcoal")
                    elif y <= 10 and abs(x) <= 2 and z >= -6:
                        torso.set(x, y, z, "wolf_fur_light")
                    elif abs(x) >= 4 and y <= 13:
                        torso.set(x, y, z, "steel_dark")
    # Heavy spiked flared wolf neck/shoulder mane (x=-7..+7, y=10..21)
    torso.fill_ellipsoid(0.0, 15.8, 5.2, 6.6, 5.0, 4.6, "slate_charcoal")
    for mx, my, mz in [
        (0, 21, 5), (-2, 21, 6), (2, 21, 6), (-4, 20, 5), (4, 20, 5), (-5, 20, 4), (5, 20, 4),
        (-6, 19, 4), (6, 19, 4), (-6, 17, 6), (6, 17, 6), (0, 20, 3), (-3, 19, 3), (3, 19, 3),
        (-7, 17, 5), (7, 17, 5), (-7, 15, 6), (7, 15, 6), (-5, 13, 7), (5, 13, 7),
    ]:
        torso.set(mx, my, mz, "steel_dark" if abs(mx) >= 6 or my >= 21 else "wolf_fur_dark")
        torso.set(mx, my - 1, mz, "wolf_fur_dark")
        if abs(mx) >= 7:
            torso.set(mx - (1 if mx > 0 else -1), my, mz, "wolf_fur_dark")
    # Dark charcoal spiky chest mane facing +Z (subtle steel_dark highlights, zero large white bib)
    torso.fill_chamfer_box(-4, 4, 8, 13, 7, 10, "wolf_fur_dark", bevel_xz=True)
    torso.fill_box(-2, 10, 9, 2, 12, 10, "slate_charcoal")
    torso.set(0, 7, 9, "steel_dark")
    torso.set_sym(2, 10, 10, "wolf_fur_light")
    torso.set_sym(1, 9, 10, "steel_dark")

    # Head: Fierce dark charcoal-grey wolf skull, flared cheek ruffs, pointed ears (y=25 -> 26 vox), snarling snout (z=+20)
    head.add_plug_sphere(0.0, 15.5, 7.5, 2.0, "slate_charcoal")
    head.fill_chamfer_box(-5, 5, 14, 20, 7, 13, "wolf_fur_dark", bevel_xz=True, bevel_top=True)
    head.fill_box(-4, 18, 7, 4, 20, 13, "slate_charcoal")
    # Flared dark-steel & subtle ash-grey cheek whiskers
    head.fill_box(-6, 14, 8, -5, 17, 11, "steel_dark")
    head.fill_box(5, 14, 8, 6, 17, 11, "steel_dark")
    head.set_sym(7, 15, 9, "wolf_fur_light")
    head.set_sym(6, 15, 9, "wolf_fur_dark")
    head.set_sym(5, 14, 11, "wolf_fur_light")
    # Fierce slanted golden predator eyes + dark heavy brows
    head.set_sym(3, 17, 13, "sunflower_yellow")
    head.set_sym(2, 17, 13, "roast_ink")
    head.set_sym(3, 18, 13, "slate_charcoal")
    head.set_sym(2, 18, 13, "slate_charcoal")
    head.set_sym(1, 18, 13, "wolf_fur_dark")
    # Protruding broad snout + black nose + crisp ivory fangs
    head.fill_chamfer_box(-2, 2, 15, 17, 14, 19, "wolf_fur_dark", bevel_xz=False)
    head.fill_box(-1, 16, 14, 1, 17, 20, "slate_charcoal")
    head.set(0, 16, 20, "roast_ink")
    head.fill_box(-2, 13, 14, 2, 14, 18, "wolf_fur_dark")
    head.fill_box(-1, 13, 14, 1, 13, 18, "wolf_fur_light")
    head.set_sym(2, 14, 18, "ivory_bone")
    head.set_sym(2, 15, 17, "ivory_bone")
    head.set(0, 14, 18, "roast_ink")
    # Tall pointed dark wolf ears up to y=25
    for side in (-1, 1):
        head.fill_box(side * 3 if side > 0 else -4, 20, 8, side * 4 if side > 0 else -3, 22, 10, "slate_charcoal")
        head.fill_box(side * 3 if side > 0 else -4, 22, 9, side * 4 if side > 0 else -3, 23, 10, "wolf_fur_dark")
        head.set(side * 3, 21, 10, "steel_dark")
        head.set(side * 3, 22, 10, "wolf_fur_light")
        head.set(side * 3, 24, 9, "slate_charcoal")
        head.set(side * 3, 25, 9, "slate_charcoal")

    # Thick curved bushy charcoal-grey tail ending at z=-20 (radius 1.0 -> z_min=-21..z_max=+20 => exact 42 vox = 1.68m!)
    tail.add_plug_sphere(0.0, 14.0, -11.5, 1.8, "wolf_fur_dark")
    tail_pts = [
        (0.0, 14.0, -12.0),
        (0.0, 12.2, -14.8),
        (0.0, 11.2, -17.2),
        (0.0, 13.0, -19.0),
        (0.0, 15.2, -20.0),
    ]
    tail_radii = [1.7, 1.85, 1.4, 1.0]
    for i in range(len(tail_pts) - 1):
        tail.draw_line_6conn(tail_pts[i], tail_pts[i + 1], "wolf_fur_dark", radius=tail_radii[i])
    for z in range(-20, -11):
        for y in range(10, 17):
            if tail.has(0, y, z) and not tail.has(0, y + 1, z):
                tail.set(0, y, z, "slate_charcoal")
            if tail.has(0, y, z) and not tail.has(0, y - 1, z):
                tail.set(0, y, z, "steel_dark")
    tail.set(0, 15, -20, "wolf_fur_light")

    # Thicker muscular front legs (+X, z=4..6) with dark claws
    upper_fl.add_plug_sphere(3.5, 11.0, 5.0, 1.55, "slate_charcoal")
    upper_fl.add_plug_sphere(3.5, 5.5, 4.0, 1.35, "wolf_fur_dark")
    upper_fl.draw_line_6conn((3.5, 11.0, 5.0), (3.5, 5.5, 4.0), "wolf_fur_dark", radius=1.55)
    lower_fl.add_plug_sphere(3.5, 5.5, 4.0, 1.35, "wolf_fur_dark")
    lower_fl.draw_line_6conn((3.5, 5.5, 4.0), (3.5, 1.0, 4.8), "steel_dark", radius=1.2)
    lower_fl.fill_box(2, 0, 3, 4, 1, 6, "wolf_fur_dark")
    lower_fl.set(2, 0, 6, "ivory_bone")
    lower_fl.set(4, 0, 6, "ivory_bone")
    upper_fr.mirror_part_from(upper_fl)
    lower_fr.mirror_part_from(lower_fl)

    # Thicker muscular back legs (+X, z=-10..-7) with wolf thigh & hock silhouette
    upper_bl.add_plug_sphere(3.5, 12.0, -9.5, 1.65, "slate_charcoal")
    upper_bl.add_plug_sphere(3.5, 6.0, -8.5, 1.35, "wolf_fur_dark")
    upper_bl.draw_line_6conn((3.5, 12.0, -9.5), (3.5, 6.0, -8.5), "wolf_fur_dark", radius=1.65)
    lower_bl.add_plug_sphere(3.5, 6.0, -8.5, 1.35, "wolf_fur_dark")
    lower_bl.draw_line_6conn((3.5, 6.0, -8.5), (3.5, 3.5, -10.5), "steel_dark", radius=1.25)
    lower_bl.draw_line_6conn((3.5, 3.5, -10.5), (3.5, 1.0, -9.2), "wolf_fur_dark", radius=1.15)
    lower_bl.fill_box(2, 0, -10, 4, 1, -7, "wolf_fur_dark")
    lower_bl.set(2, 0, -7, "ivory_bone")
    lower_bl.set(4, 0, -7, "ivory_bone")
    upper_br.mirror_part_from(upper_bl)
    lower_br.mirror_part_from(lower_bl)
    return char


CAST_BUILDERS: list[dict[str, Any]] = [
    {"id": "aren", "sub": "chars", "fname": "voxel_aren_rigged.glb", "fn": build_aren, "target_h": 40},
    {"id": "baron", "sub": "chars", "fname": "voxel_baron.glb", "fn": build_baron, "target_h": 44},
    {"id": "lina", "sub": "chars", "fname": "voxel_lina.glb", "fn": build_lina, "target_h": 38},
    {"id": "kai", "sub": "chars", "fname": "voxel_kai.glb", "fn": build_kai, "target_h": 40},
    {"id": "mia", "sub": "chars", "fname": "voxel_mia.glb", "fn": build_mia, "target_h": 38},
    {"id": "morris", "sub": "chars", "fname": "voxel_morris.glb", "fn": build_morris, "target_h": 42},
    {"id": "slime", "sub": "monsters", "fname": "voxel_slime.glb", "fn": build_slime, "target_h": 23},
    {"id": "skeleton_warrior", "sub": "monsters", "fname": "voxel_skeleton_warrior.glb", "fn": build_skeleton_warrior, "target_h": 42},
    {"id": "wolf", "sub": "monsters", "fname": "voxel_wolf.glb", "fn": build_wolf, "target_h": 26},
]


def main() -> None:
    parser = argparse.ArgumentParser(description="Build Round 19 Modular Volumetric Voxel Cast")
    parser.add_argument("--out-root", type=str, default=str(STAGING_OUT_ROOT), help="Target root for {chars,monsters}")
    parser.add_argument("--deploy", action="store_true", help="Write directly to godot_project/assets/voxel_r11")
    parser.add_argument("--only", type=str, default="", help="Optional single asset id")
    args = parser.parse_args()

    out_root = DEPLOY_OUT_ROOT if args.deploy else Path(args.out_root).resolve()
    pal = load_palette()

    results: dict[str, Any] = {}
    t0 = time.perf_counter()
    for spec in CAST_BUILDERS:
        aid = spec["id"]
        if args.only and aid != args.only:
            continue
        ts = time.perf_counter()
        char = spec["fn"](pal)
        out_glb = out_root / spec["sub"] / spec["fname"]
        spec_dir = SPECS_ROOT / aid
        extra_meta = {"category": spec["sub"], "build_pipeline": "modular_voxel_r19"}
        if aid == "aren":
            extra_meta["glider_attach_local_pos"] = [0.0, 1.2539, 0.3065]
            extra_meta["glider_grip_height_m"] = 1.2539
        meta = char.export(out_glb, spec_dir=spec_dir, extra_meta=extra_meta)
        elapsed = time.perf_counter() - ts

        expected_h_m = round(spec["target_h"] * VOXEL_SIZE_M, 4)
        actual_h_m = meta["size_m"][1]
        if abs(actual_h_m - expected_h_m) > 1e-4:
            raise RuntimeError(f"[{aid}] Height mismatch: expected {expected_h_m}m, got {actual_h_m}m")
        if meta["mesh_stats"]["out_of_palette"] != 0:
            raise RuntimeError(f"[{aid}] out_of_palette={meta['mesh_stats']['out_of_palette']}")
        if abs(meta["aabb_min"][1]) > 1e-4:
            raise RuntimeError(f"[{aid}] not grounded at y=0: min_y={meta['aabb_min'][1]}")

        results[aid] = meta
        print(
            f"[MODULAR-R19] {aid:18s} | grid={meta['grid_dims']} | vox={meta['voxel_count']:4d} | "
            f"tris={meta['mesh_stats']['triangles']:5d} | size_m={meta['size_m']} | "
            f"oop={meta['mesh_stats']['out_of_palette']} | {elapsed:.2f}s -> {out_glb.relative_to(PROJECT_ROOT)}"
        )

    summary_path = out_root / "modular_build_summary.json"
    summary_path.parent.mkdir(parents=True, exist_ok=True)
    summary_path.write_text(
        json.dumps({"total_sec": round(time.perf_counter() - t0, 3), "assets": results}, indent=2, ensure_ascii=False),
        encoding="utf-8",
    )
    print(f"[MODULAR-R19] Built {len(results)} assets in {time.perf_counter() - t0:.2f}s -> {out_root}")


if __name__ == "__main__":
    main()
