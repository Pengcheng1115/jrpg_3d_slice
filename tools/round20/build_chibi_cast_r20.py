#!/usr/bin/env python3
"""Build Round 20 Stage 2 Chibi Modular Volumetric Voxel Characters (2.5~3 Head-Body Ratio).

Produces 3 adorable chibi sample characters (WITHOUT modifying Round 19 assets):
  - aren (voxel_aren_chibi_rigged.glb): 39 vox = 1.56m, 15-vox head dome (ratio 2.60), 7 GLTF anims + 2-bone IK
  - lina (voxel_lina_chibi.glb): 37 vox = 1.48m, 14-vox head dome (ratio 2.64), crystal staff Part_weapon_l
  - mia  (voxel_mia_chibi.glb): 37 vox = 1.48m, 14-vox head dome (ratio 2.64), bread basket Part_weapon_l

Outputs:
  - Specs (.vox + rig_spec.json): assets/voxel_r11_specs/<id>_chibi/
  - GLBs & .meta.json: godot_project/assets/round20_stage2/chars_chibi/
"""

from __future__ import annotations

import argparse
import json
import math
import sys
import time
from pathlib import Path
from typing import Any

TOOLS_R20_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = TOOLS_R20_DIR.parent.parent
TOOLS_R11_DIR = PROJECT_ROOT / "tools" / "voxel_r11"
if str(TOOLS_R11_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_R11_DIR))

from modular_voxel_builder import (  # noqa: E402
    ModularVoxelCharacter,
    VoxelPart,
    _quat_from_euler_xyz,
    build_aren_gltf_animations,
    check_6_connected_dict,
)
from voxel_mesh_core import PaletteV5, VOXEL_SIZE_M, load_palette  # noqa: E402


SPECS_ROOT = PROJECT_ROOT / "assets" / "voxel_r11_specs"
DEFAULT_OUT_DIR = PROJECT_ROOT / "godot_project" / "assets" / "round20_stage2" / "chars_chibi"

REQUIRED_HUMANOID_PARTS = [
    "Part_torso",
    "Part_head",
    "Part_upper_arm_l",
    "Part_lower_arm_l",
    "Part_upper_arm_r",
    "Part_lower_arm_r",
    "Part_upper_leg_l",
    "Part_lower_leg_l",
    "Part_upper_leg_r",
    "Part_lower_leg_r",
]
REQUIRED_AREN_ANIMS = ["idle", "walk", "attack", "hit", "jump", "climb", "glide"]
REQUIRED_COMPANION_ANIMS = ["idle", "walk", "run", "attack", "hit", "jump", "glide"]

CHIBI_STRIDE_SPEC: dict[str, Any] = {
    "step_length_m": 0.44,
    "run_step_length_m": 0.56,
    "step_height_m": 0.10,
    "run_step_height_m": 0.15,
    "stance_half_width_m": 0.12,
    "rest_hip_y_m": 0.38,
}


def _add_chibi_humanoid_skeleton(
    char: ModularVoxelCharacter,
    *,
    hip_x: int = 3,
    hip_y: float = 9.5,
    knee_y: float = 5.0,
    arm_x: int = 6,
    shoulder_y: float = 17.5,
    elbow_y: float = 13.5,
    hand_y: float = 9.5,
    neck_y: float = 19.0,
) -> dict[str, VoxelPart]:
    """Create compact 2.5~3 head-body humanoid Part_* hierarchy with exact joint pivots."""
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


def sculpt_chibi_v2_head(
    head: VoxelPart,
    *,
    y_neck: int = 19,
    y_chin: int = 20,
    y_crown: int = 33,
    half_w: int = 7,
    half_d: int = 6,
    skin_main: str = "skin_warm",
    skin_hi: str = "skin_base",
    skin_shd: str = "skin_shadow",
    blush: str | None = "cheek_blush",
    eye_y: int = 23,
    iris_dark: str = "chestnut_dark",
    iris_bright: str = "brass_gold",
    iris_bottom_edge: str = "chestnut_dark",
    brow_col: str = "chestnut_dark",
    curved_lash_tip: bool = False,
) -> None:
    """Sculpt a round-cheeked 15w x 14-15h x 13d chibi head with crisp 3x4 glossy anime eyes."""
    # Neck & overlapping chest socket plug
    head.fill_chamfer_box(-1, 1, y_neck, y_chin, -1, 1, skin_shd, bevel_xz=False)
    head.add_plug_sphere(0.0, float(y_neck) - 0.5, 0.0, 1.5, skin_shd)

    # 1. Soft rounded ellipsoid base skull
    y_mid = 0.5 * (y_chin + y_crown)
    ry = 0.5 * (y_crown - y_chin) + 0.35
    head.fill_ellipsoid(
        0.0,
        y_mid,
        -0.25,
        float(half_w) + 0.2,
        ry,
        float(half_d) + 0.1,
        skin_main,
        y_min_clip=y_chin,
        y_max_clip=y_crown,
    )

    # 2. Plump rounded cheeks & contoured chin-to-forehead front profile
    head.carve_box(-half_w, y_chin, -half_d, half_w, y_chin + 1, half_d)
    head.fill_chamfer_box(-3, 3, y_chin, y_chin, -2, 4, skin_shd, bevel_xz=True)
    head.fill_box(-2, y_chin, -1, 2, y_chin, 4, skin_main)
    head.fill_chamfer_box(-5, 5, y_chin + 1, y_chin + 1, -4, 5, skin_main, bevel_xz=True)
    for dx in (-4, -3, 3, 4):
        head.set(dx, y_chin + 1, 4, skin_shd)

    # Smooth plump cheeks (x=+/-7) + coplanar face plane (z=+6 across x=-4..+4, y=22..28)
    for y in range(y_chin + 2, eye_y + 6):
        head.fill_chamfer_box(-half_w, half_w, y, y, -5, 5, skin_main, bevel_xz=True)
        head.fill_box(-4, y, 5, 4, y, half_d, skin_main)
        head.fill_box(-6, y, -4, 6, y, 4, skin_main)

    # Slightly recess upper forehead (y >= 29) so sculpted bangs drape cleanly over brow
    for y in range(eye_y + 6, y_crown + 1):
        head.carve_box(-half_w, y, 5, half_w, y, half_d)
        if y <= y_crown - 2:
            head.fill_box(-5, y, 4, 5, y, 5, skin_main)

    # Nose tip highlight (kept cleanly away from inner eye borders so eyes pop!) + gentle smile
    head.set(0, eye_y - 1, half_d, skin_hi)
    head.set(0, y_chin + 1, 5, skin_shd)

    # 3. Cute rounded ears at x = +/-(half_w + 1) = +/-8
    ear_y = eye_y
    for ey_cur in range(ear_y, ear_y + 3):
        for ez in (-1, 0):
            col = skin_shd if (ey_cur == ear_y or (ez == 0 and ey_cur == ear_y + 1)) else skin_main
            head.set_sym(half_w + 1, ey_cur, ez, col)
    head.set_sym(half_w + 1, ear_y + 2, 0, skin_main)

    # 4. Big Moe 3x4 Eyes (facing +Z: viewer's left = -X, viewer's right = +X)
    #    Columns: x = +/-2, +/-3, +/-4
    #    Bottom corners use iris_bottom_edge so warm amber/gold eyes never bleed into cheek skin!
    for eye_cols in ((-4, -3, -2), (2, 3, 4)):
        c_left, c_mid, c_right = eye_cols
        # Row eye_y + 3: bold dark upper eyelash
        head.set(c_left, eye_y + 3, half_d, "roast_ink")
        head.set(c_mid, eye_y + 3, half_d, "roast_ink")
        head.set(c_right, eye_y + 3, half_d, "roast_ink")
        # Row eye_y + 2: top-left ivory_bone specular glint + pupil + dark upper iris
        head.set(c_left, eye_y + 2, half_d, "ivory_bone")
        head.set(c_mid, eye_y + 2, half_d, "roast_ink")
        head.set(c_right, eye_y + 2, half_d, iris_dark)
        # Row eye_y + 1: dark mid iris + deep pupil
        head.set(c_left, eye_y + 1, half_d, iris_dark)
        head.set(c_mid, eye_y + 1, half_d, "roast_ink")
        head.set(c_right, eye_y + 1, half_d, iris_dark)
        # Row eye_y + 0: glowing bright center iris framed by crisp dark iris bottom corners
        head.set(c_left, eye_y, half_d, iris_bottom_edge)
        head.set(c_mid, eye_y, half_d, iris_bright)
        head.set(c_right, eye_y, half_d, iris_bottom_edge)

    if curved_lash_tip:
        head.set_sym(5, eye_y + 3, 5, "roast_ink")

    # 5. Soft rosy cheek blush below outer eye corners
    if blush is not None:
        head.set_sym(4, eye_y - 1, half_d, blush)
        head.set_sym(5, eye_y - 1, 5, blush)

    # 6. Gentle arched brows (2 voxels centered above each eye so bangs frame smoothly)
    for bx in (2, 3):
        head.set_sym(bx, eye_y + 5, half_d, brow_col)


def _sculpt_rounded_hair_back(
    head: VoxelPart,
    *,
    y_bottom: int = 22,
    y_top: int = 35,
    main_col: str,
    back_col: str,
) -> None:
    """Create a smooth rounded volumetric rear/crown hair dome (zero flat rectangular back slab)."""
    # Rear hair shell wrapping smoothly behind ears (-Z hemisphere)
    head.fill_ellipsoid(
        0.0,
        0.5 * (y_bottom + y_top) - 0.5,
        -2.3,
        7.5,
        0.5 * (y_top - y_bottom) + 0.3,
        4.8,
        back_col,
        y_min_clip=y_bottom,
        y_max_clip=y_top - 2,
    )
    # Upper crown dome blending cleanly into forehead & sides
    head.fill_ellipsoid(
        0.0,
        float(y_top) - 3.2,
        -0.5,
        7.7,
        3.9,
        6.5,
        main_col,
        y_min_clip=y_top - 6,
        y_max_clip=y_top,
    )
    # Carve any rear-ellipsoid spill forward of z=0 on face sides so cheeks & ears stay clean
    head.carve_box(-8, y_bottom, 0, -6, y_bottom + 4, 2)
    head.carve_box(6, y_bottom, 0, 8, y_bottom + 4, 2)
    # Restore cute ears (which sit at x=+/-8, y=23..25, z=-1..0) if touched
    # (Done after hair dome in character builders if needed, or keep carve limited to x=+/-7)


def sculpt_chibi_leg_pair(
    upper_l: VoxelPart,
    lower_l: VoxelPart,
    upper_r: VoxelPart,
    lower_r: VoxelPart,
    *,
    hip_x: int = 3,
    hip_y: float = 9.5,
    knee_y: float = 5.0,
    boot_h: int = 4,
    thigh_col: str = "steel_dark",
    shin_col: str = "steel_dark",
    boot_col: str = "oak_mid",
    cuff_col: str = "oak_light",
    sole_col: str = "umber_shadow",
    toe_strap_col: str | None = None,
    knee_pad_col: str | None = None,
    slim_leg: bool = False,
) -> None:
    """Sculpt compact chibi legs with knee (y=5.0) & hip (y=9.5) joint plugs for clean 2-bone IK."""
    x_lo = hip_x - 1
    x_hi = hip_x if slim_leg else hip_x + 1
    knee_yi = int(round(knee_y))
    hip_yi = int(round(hip_y))

    # Upper leg: y = 5..9
    upper_l.fill_box(x_lo, knee_yi, -1, x_hi, hip_yi, 1, thigh_col)
    upper_l.add_plug_sphere(float(hip_x), float(hip_y), 0.0, 1.45, thigh_col)
    upper_l.add_plug_sphere(float(hip_x), float(knee_y), 0.0, 1.35, knee_pad_col or thigh_col)
    if knee_pad_col is not None:
        for dx in range(x_lo, x_hi + 1):
            upper_l.set(dx, knee_yi, 2, knee_pad_col)
            upper_l.set(dx, knee_yi + 1, 2, knee_pad_col)

    # Lower leg + rounded chibi boot: y = 0..4
    lower_l.add_plug_sphere(float(hip_x), float(knee_y), 0.0, 1.35, shin_col)
    for y in range(0, knee_yi):
        if y < boot_h:
            col = sole_col if y == 0 else (cuff_col if y == boot_h - 1 else boot_col)
            z_front = 2 if y <= 2 else 1
            for dx in range(hip_x - 1, hip_x + 2):
                for dz in range(-1, z_front + 1):
                    c_use = col
                    if toe_strap_col is not None and y == 1 and dz == 2:
                        c_use = toe_strap_col
                    lower_l.set(dx, y, dz, c_use)
            if y == boot_h - 1:
                lower_l.set(hip_x, y, 2, cuff_col)
                if not slim_leg:
                    lower_l.set(hip_x - 1, y, 2, cuff_col)
                    lower_l.set(hip_x + 1, y, 2, cuff_col)
        else:
            for dx in range(x_lo, x_hi + 1):
                for dz in range(-1, 2):
                    lower_l.set(dx, y, dz, shin_col)

    upper_r.mirror_part_from(upper_l)
    lower_r.mirror_part_from(lower_l)


def sculpt_chibi_arm_pair(
    upper_l: VoxelPart,
    lower_l: VoxelPart,
    upper_r: VoxelPart,
    lower_r: VoxelPart,
    *,
    arm_x: int = 6,
    shoulder_y: float = 17.5,
    elbow_y: float = 13.5,
    hand_y: float = 9.5,
    sleeve_col: str = "royal_navy",
    pauldron_col: str | None = None,
    pauldron_trim_col: str | None = None,
    forearm_col: str = "ivory_bone",
    cuff_col: str | None = "walnut_timber",
    bracer_col: str | None = None,
    hand_col: str = "skin_warm",
    short_sleeve_y: int | None = None,
) -> None:
    """Sculpt compact chibi arms with shoulder (y=17.5) & elbow (y=13.5) overlapping joint plugs."""
    ax_c = float(arm_x) - 0.5
    sh_yi = int(math.floor(shoulder_y))  # 17
    el_yi = int(math.ceil(elbow_y))      # 14
    ha_yi = int(math.floor(hand_y))      # 9

    for y in range(el_yi, sh_yi + 1):
        col = sleeve_col if (short_sleeve_y is None or y >= short_sleeve_y) else hand_col
        upper_l.fill_box(arm_x - 1, y, -1, arm_x, y, 1, col)
    upper_l.add_plug_sphere(ax_c, float(shoulder_y), 0.0, 1.15, sleeve_col)
    upper_l.add_plug_sphere(ax_c, float(elbow_y), 0.0, 1.15, hand_col if short_sleeve_y is not None else sleeve_col)

    if pauldron_col is not None:
        upper_l.fill_chamfer_box(
            arm_x - 2,
            arm_x + 1,
            sh_yi - 1,
            sh_yi + 1,
            -2,
            2,
            pauldron_col,
            bevel_xz=True,
            bevel_top=True,
        )
        if pauldron_trim_col is not None:
            for dz in (-1, 0, 1):
                upper_l.set(arm_x + 1, sh_yi - 1, dz, pauldron_trim_col)
            upper_l.set(arm_x, sh_yi - 1, 2, pauldron_trim_col)
            upper_l.set(arm_x, sh_yi - 1, -2, pauldron_trim_col)

    lower_l.add_plug_sphere(ax_c, float(elbow_y), 0.0, 1.15, forearm_col)
    for y in range(ha_yi, el_yi):
        if y <= ha_yi + 1:
            col = hand_col
        elif cuff_col is not None and y == ha_yi + 2:
            col = cuff_col
        elif bracer_col is not None and y == ha_yi + 3:
            col = bracer_col
        else:
            col = forearm_col
        lower_l.fill_box(arm_x - 1, y, -1, arm_x, y, 1, col)

    upper_r.mirror_part_from(upper_l)
    lower_r.mirror_part_from(lower_l)


# ---------------------------------------------------------------------------
# 1. Aren Chibi (艾伦) — 39 vox = 1.56m, 15-vox head dome (ratio 2.60)
# ---------------------------------------------------------------------------
def build_aren_chibi(pal: PaletteV5) -> ModularVoxelCharacter:
    char = ModularVoxelCharacter(
        "aren_chibi",
        rig_type="humanoid",
        palette=pal,
        root_node_name="voxel_aren_chibi_rigged",
        stride_spec=dict(CHIBI_STRIDE_SPEC),
        glider_grip={
            "attach_local_pos": [0.0, 0.95, 0.22],
            "hand_targets_local": [[-0.30, 0.95, 0.22], [0.30, 0.95, 0.22]],
        },
    )
    p = _add_chibi_humanoid_skeleton(char)

    sculpt_chibi_leg_pair(
        p["upper_leg_l"],
        p["lower_leg_l"],
        p["upper_leg_r"],
        p["lower_leg_r"],
        hip_x=3,
        hip_y=9.5,
        knee_y=5.0,
        boot_h=4,
        thigh_col="steel_dark",
        shin_col="steel_dark",
        boot_col="oak_mid",
        cuff_col="oak_light",
        sole_col="umber_shadow",
        toe_strap_col="royal_navy",
        knee_pad_col="slate_charcoal",
        slim_leg=False,
    )

    # Compact heroic torso: blue tunic + silver chestplate + blue collar scarf w/ gold clasp + belt + front tabard
    t = p["torso"]
    t.fill_chamfer_box(-4, 4, 9, 18, -2, 2, "royal_navy", bevel_xz=True)
    t.fill_box(-2, 8, 2, 2, 11, 3, "royal_navy")
    for y in range(8, 12):
        t.set_sym(2, y, 3, "brass_gold")
    for dx in range(-4, 5):
        for dz in (-2, -1, 0, 1, 2):
            if abs(dx) == 4 and abs(dz) == 2:
                continue
            t.set(dx, 11, dz, "walnut_timber")
    t.fill_box(-1, 11, 3, 1, 12, 3, "brass_gold")
    for y in range(12, 14):
        t.set_sym(2, y, 3, "brass_gold")
    t.fill_chamfer_box(-3, 3, 13, 17, 1, 3, "silver_steel_hi", bevel_xz=True)
    t.fill_box(-2, 14, 3, 2, 17, 3, "silver_steel_hi")
    t.fill_box(-3, 13, 2, 3, 13, 3, "steel_mid")
    t.fill_box(-3, 12, -3, 3, 17, -2, "steel_mid")
    t.fill_chamfer_box(-4, 4, 17, 18, -3, 3, "royal_navy", bevel_xz=True)
    t.fill_box(-2, 17, 3, 2, 18, 3, "sky_dress_blue")
    t.set(2, 17, 3, "brass_gold")
    t.set(2, 18, 3, "brass_gold")
    t.fill_box(-3, 18, -2, 3, 19, -1, "royal_navy")

    sculpt_chibi_arm_pair(
        p["upper_arm_l"],
        p["lower_arm_l"],
        p["upper_arm_r"],
        p["lower_arm_r"],
        arm_x=6,
        shoulder_y=17.5,
        elbow_y=13.5,
        hand_y=9.5,
        sleeve_col="royal_navy",
        pauldron_col="silver_steel_hi",
        pauldron_trim_col="steel_mid",
        forearm_col="ivory_bone",
        cuff_col="walnut_timber",
        bracer_col="silver_steel_hi",
        hand_col="skin_warm",
    )

    # Sword in right hand (Part_weapon_r) angled forward & outward so it never clips Aren's big chibi head
    sw = char.add_part("Part_weapon_r", "Part_lower_arm_r", (-6.0, 9.5, 1.0), role="weapon_r")
    sw.fill_box(-7, 9, 0, -6, 10, 1, "walnut_timber")
    sw.fill_box(-7, 9, -1, -6, 9, -1, "brass_gold")
    sw.fill_box(-9, 9, 2, -5, 10, 2, "brass_gold")
    sw.draw_line_6conn((-7.0, 10.0, 3.0), (-9.5, 17.5, 8.0), "silver_steel_hi", radius=0.45)
    sw.draw_line_6conn((-7.0, 9.5, 3.0), (-9.0, 16.5, 7.5), "steel_mid", radius=0.0)

    # Big cute chibi head (y_chin=20..y_crown=34 -> 15 vox dome, spikes up to y=38 -> 39 vox = 1.56m)
    h = p["head"]
    sculpt_chibi_v2_head(
        h,
        y_neck=19,
        y_chin=20,
        y_crown=34,
        half_w=7,
        half_d=6,
        skin_main="skin_warm",
        skin_hi="skin_base",
        skin_shd="skin_shadow",
        blush="cheek_blush",
        eye_y=23,
        iris_dark="chestnut_dark",
        iris_bright="brass_gold",
        iris_bottom_edge="chestnut_dark",
        brow_col="chestnut_dark",
    )
    # Lush rounded chestnut hair dome + smooth ellipsoid rear nape
    _sculpt_rounded_hair_back(h, y_bottom=22, y_top=35, main_col="chestnut_mid", back_col="chestnut_dark")
    # Re-ensure cute ears clear any rear hair overlap
    for ey_cur in range(23, 26):
        h.set_sym(8, ey_cur, 0, "skin_shadow" if ey_cur == 23 else "skin_warm")
        h.set_sym(8, ey_cur, -1, "skin_shadow" if ey_cur == 23 else "skin_warm")
    # Tapered temple sideburn locks framing the front of the ears
    for side in (-1, 1):
        h.fill_box(side * 7, 26, -1, side * 7, 32, 2, "chestnut_mid")
        h.fill_box(side * 6, 25, 3, side * 6, 31, 4, "chestnut_mid")
        h.set(side * 6, 24, 4, "chestnut_bright")

    # Sculpted natural spiky anime bangs (no symmetric holes or flat ruler bar)
    h.fill_box(-5, 31, 4, 5, 34, 6, "chestnut_mid")
    h.fill_box(-6, 31, 3, 6, 33, 5, "chestnut_mid")
    for dx in (-5, -4, -3, -1, 0, 1, 4, 5):
        h.set(dx, 30, 6, "chestnut_bright" if dx in (-1, 1) else "chestnut_mid")
    for dx in (-5, 0, 5):
        h.set(dx, 29, 6, "chestnut_bright" if dx == 0 else "chestnut_mid")
    h.set(0, 28, 6, "chestnut_bright")
    h.set(-5, 28, 5, "chestnut_mid")
    h.set(5, 28, 5, "chestnut_mid")

    # Chunky sculpted hero anime crown tufts sweeping upward & outward (reaching y=38 -> 39 vox = 1.56m)
    h.fill_ellipsoid(0.0, 34.5, -0.3, 5.5, 2.0, 4.5, "chestnut_mid", y_min_clip=33, y_max_clip=36)
    chunky_tufts = [
        ((-1.5, 35.0, 0.5), (-3.0, 36.8, 1.0), 1.35, "chestnut_mid"),
        ((-3.0, 36.8, 1.0), (-4.0, 38.0, 1.0), 0.75, "chestnut_bright"),
        ((1.5, 35.0, -0.5), (2.5, 36.5, -0.8), 1.25, "chestnut_mid"),
        ((2.5, 36.5, -0.8), (3.5, 37.8, -1.0), 0.70, "chestnut_bright"),
        ((0.0, 35.0, 1.5), (0.0, 36.8, 3.2), 1.15, "chestnut_bright"),
        ((-5.5, 32.5, -0.5), (-8.5, 34.8, -0.5), 1.15, "chestnut_mid"),
        ((5.5, 32.5, -0.5), (8.5, 34.8, -0.5), 1.15, "chestnut_mid"),
        ((-6.0, 29.8, -1.5), (-8.5, 31.2, -1.5), 0.95, "chestnut_dark"),
        ((6.0, 29.8, -1.5), (8.5, 31.2, -1.5), 0.95, "chestnut_dark"),
        ((0.0, 34.0, -3.5), (-1.5, 36.5, -5.8), 1.35, "chestnut_dark"),
        ((1.5, 33.8, -3.2), (2.5, 35.8, -5.2), 1.10, "chestnut_dark"),
    ]
    for p0, p1, rad, col in chunky_tufts:
        h.draw_line_6conn(p0, p1, col, radius=rad)

    char.animations = build_aren_gltf_animations(char)
    return char


# ---------------------------------------------------------------------------
# 2. Lina Chibi (莉娜) — 37 vox = 1.48m, 14-vox head dome (ratio 2.64) + crystal staff Part_weapon_l
# ---------------------------------------------------------------------------
def build_lina_chibi(pal: PaletteV5) -> ModularVoxelCharacter:
    char = ModularVoxelCharacter(
        "lina_chibi",
        rig_type="humanoid",
        palette=pal,
        root_node_name="voxel_lina_chibi",
        stride_spec=dict(CHIBI_STRIDE_SPEC),
    )
    p = _add_chibi_humanoid_skeleton(char)

    sculpt_chibi_leg_pair(
        p["upper_leg_l"],
        p["lower_leg_l"],
        p["upper_leg_r"],
        p["lower_leg_r"],
        hip_x=3,
        hip_y=9.5,
        knee_y=5.0,
        boot_h=4,
        thigh_col="skin_warm",
        shin_col="skin_warm",
        boot_col="oak_mid",
        cuff_col="oak_light",
        sole_col="umber_shadow",
        slim_leg=True,
    )

    # Compact cute mage robe + flared skirt + crimson hooded capelet
    t = p["torso"]
    t.fill_chamfer_box(-4, 4, 11, 18, -2, 2, "plaster_cream", bevel_xz=True)
    for y in range(7, 11):
        hw = 5 if y <= 8 else 4
        hd = 3 if y <= 8 else 2
        t.fill_chamfer_box(-hw, hw, y, y, -hd, hd, "plaster_cream", bevel_xz=True)
    for dx in range(-4, 5):
        t.set(dx, 7, 3, "brass_gold")
        t.set(dx, 7, -3, "brass_gold")
    for y in range(8, 16):
        hw_p = 1 if y <= 9 else 2
        z_p = 3 if y <= 9 else 2
        for dx in range(-hw_p, hw_p + 1):
            t.set(dx, y, z_p, "crimson_ribbon")
    t.set(0, 8, 3, "brass_gold")
    t.set_sym(1, 9, 3, "brass_gold")
    t.set_sym(2, 10, 2, "brass_gold")
    for y in range(11, 16):
        t.set_sym(2, y, 2, "brass_gold")
    t.fill_chamfer_box(-4, 4, 11, 12, -2, 2, "walnut_timber", bevel_xz=True)
    t.fill_chamfer_box(-5, 5, 16, 18, -3, 3, "crimson_ribbon", bevel_xz=True)
    for dx in range(-4, 5):
        t.set(dx, 16, 3, "brass_gold")
        t.set(dx, 16, -3, "brass_gold")
    t.set(0, 17, 3, "plaster_cream")
    t.set(0, 16, 3, "brass_gold")
    t.fill_box(-3, 18, -3, 3, 19, -1, "crimson_ribbon")

    sculpt_chibi_arm_pair(
        p["upper_arm_l"],
        p["lower_arm_l"],
        p["upper_arm_r"],
        p["lower_arm_r"],
        arm_x=6,
        shoulder_y=17.5,
        elbow_y=13.5,
        hand_y=9.5,
        sleeve_col="plaster_cream",
        pauldron_col="crimson_ribbon",
        pauldron_trim_col="brass_gold",
        forearm_col="plaster_cream",
        cuff_col="crimson_ribbon",
        bracer_col="brass_gold",
        hand_col="skin_warm",
    )

    # Crystal staff in LEFT hand (Part_weapon_l) cleanly upright & forward
    st = char.add_part("Part_weapon_l", "Part_lower_arm_l", (6.0, 9.5, 1.5), role="weapon_l")
    st.fill_box(6, 2, 3, 7, 2, 4, "brass_gold")
    st.draw_line_6conn((7.0, 3.0, 3.5), (7.5, 19.0, 4.5), "oak_light", radius=0.0)
    st.fill_box(6, 19, 3, 8, 20, 5, "brass_gold")
    st.fill_box(7, 20, 3, 7, 23, 5, "wind_cyan_bright")
    st.fill_box(6, 21, 4, 8, 22, 4, "wind_cyan_bright")
    st.set(7, 21, 4, "ivory_bone")

    # Big cute chibi head (y_chin=20..y_crown=33 -> 14 vox dome, twin-tails top y=36 -> 37 vox = 1.48m)
    h = p["head"]
    sculpt_chibi_v2_head(
        h,
        y_neck=19,
        y_chin=20,
        y_crown=33,
        half_w=7,
        half_d=6,
        skin_main="skin_warm",
        skin_hi="skin_base",
        skin_shd="skin_shadow",
        blush="cheek_blush",
        eye_y=23,
        iris_dark="royal_navy",
        iris_bright="wind_cyan_bright",
        iris_bottom_edge="sky_dress_blue",
        brow_col="blonde_shadow",
        curved_lash_tip=True,
    )
    # Smooth rounded golden blonde crown & curved rear dome
    _sculpt_rounded_hair_back(h, y_bottom=22, y_top=35, main_col="blonde_gold", back_col="blonde_shadow")
    for ey_cur in range(23, 26):
        h.set_sym(8, ey_cur, 0, "skin_shadow" if ey_cur == 23 else "skin_warm")
        h.set_sym(8, ey_cur, -1, "skin_shadow" if ey_cur == 23 else "skin_warm")

    # Soft center-parted bangs flowing cleanly down into central V-strand
    h.fill_box(-5, 32, 4, 5, 34, 5, "blonde_gold")
    h.fill_box(-5, 31, 5, 5, 33, 6, "blonde_gold")
    for dx in (-5, -4, -3, -2, 0, 2, 3, 4, 5):
        h.set(dx, 30, 6, "blonde_gold")
    for dx in (-5, -4, 0, 4, 5):
        h.set(dx, 29, 6, "blonde_gold")
    h.set(0, 28, 6, "blonde_gold")
    h.set(-5, 28, 5, "blonde_gold")
    h.set(5, 28, 5, "blonde_gold")

    # Cheek-framing front side locks (tapered softly down to y=20)
    for side in (-1, 1):
        h.fill_box(side * 6, 22, 3, side * 6, 31, 4, "blonde_gold")
        h.set(side * 6, 21, 4, "blonde_gold")
        h.set(side * 5, 20, 4, "blonde_shadow")

    # Bold crimson ribbon ties + lush, smooth, S-curved volumetric twin-tails (y=19..36 -> 37 vox!)
    for side in (-1, 1):
        # Twin crimson hair tie + hanging ribbon tails
        rx0, rx1 = (6, 8) if side > 0 else (-8, -6)
        h.fill_box(rx0, 32, -1, rx1, 34, 1, "crimson_ribbon")
        h.set(side * 7, 31, 1, "crimson_ribbon")
        h.set(side * 8, 30, 1, "crimson_ribbon")
        # Plush overlapping ellipsoid puffs along smooth twin-tail arc (6-connected solid volume!)
        puffs = [
            (side * 9.0, 33.8, -0.6, 2.3, 2.2, 2.0, "blonde_gold"),
            (side * 10.6, 31.8, -1.0, 2.4, 2.5, 2.1, "blonde_gold"),
            (side * 11.2, 28.2, -1.2, 2.3, 2.7, 2.1, "blonde_gold"),
            (side * 11.0, 24.6, -1.0, 2.1, 2.5, 1.9, "blonde_gold"),
            (side * 11.2, 21.5, -0.4, 1.9, 2.0, 1.8, "blonde_shadow"),
            (side * 12.2, 19.8, 0.2, 1.5, 1.4, 1.5, "blonde_shadow"),
        ]
        for px, py, pz, rx, ry, rz, col in puffs:
            h.fill_ellipsoid(px, py, pz, rx, ry, rz, col, y_max_clip=36)
        # Ensure crimson ribbon ties stay clearly visible on front/top of twin-tail root
        h.fill_box(rx0, 32, 0, rx1, 34, 1, "crimson_ribbon")
        h.set(side * 7, 35, 0, "crimson_ribbon")
        h.set(side * 8, 31, 1, "crimson_ribbon")

    char.animations = build_lina_gltf_animations(char)
    return char


# ---------------------------------------------------------------------------
# 3. Mia Chibi (米娅) — 37 vox = 1.48m, 14-vox head dome (ratio 2.64) + bread basket Part_weapon_l
# ---------------------------------------------------------------------------
def build_mia_chibi(pal: PaletteV5) -> ModularVoxelCharacter:
    char = ModularVoxelCharacter(
        "mia_chibi",
        rig_type="humanoid",
        palette=pal,
        root_node_name="voxel_mia_chibi",
        stride_spec=dict(CHIBI_STRIDE_SPEC),
    )
    p = _add_chibi_humanoid_skeleton(char)

    sculpt_chibi_leg_pair(
        p["upper_leg_l"],
        p["lower_leg_l"],
        p["upper_leg_r"],
        p["lower_leg_r"],
        hip_x=3,
        hip_y=9.5,
        knee_y=5.0,
        boot_h=4,
        thigh_col="skin_warm",
        shin_col="skin_warm",
        boot_col="oak_mid",
        cuff_col="oak_light",
        sole_col="umber_shadow",
        slim_leg=True,
    )

    # Sky-blue dress + golden bakery apron + unmistakable horizontal cream waist bow + Peter Pan collar
    t = p["torso"]
    t.fill_chamfer_box(-4, 4, 11, 18, -2, 2, "sky_dress_blue", bevel_xz=True)
    for y in range(7, 11):
        hw = 5 if y <= 8 else 4
        hd = 3 if y <= 8 else 2
        t.fill_chamfer_box(-hw, hw, y, y, -hd, hd, "sky_dress_blue", bevel_xz=True)
    t.fill_box(-3, 8, 2, 3, 16, 3, "bakery_amber")
    for y in range(8, 11):
        t.fill_box(-3, y, 3, 3, y, 3, "bakery_amber")
    # Cream sash + clear horizontal ribbon bow (loops left/right, knot center, dangling tails!)
    for dx in range(-4, 5):
        t.set(dx, 12, 3 if abs(dx) <= 3 else 2, "plaster_cream")
    t.set(0, 12, 4, "plaster_cream")
    t.set_sym(1, 12, 4, "plaster_cream")
    t.set_sym(2, 12, 4, "plaster_cream")
    t.set_sym(2, 13, 4, "plaster_cream")
    t.set_sym(1, 11, 4, "plaster_cream")
    t.set_sym(1, 10, 3, "plaster_cream")
    # Cream Peter Pan collar
    t.fill_box(-3, 17, 2, 3, 18, 3, "plaster_cream")
    t.set(0, 17, 3, "sky_dress_blue")
    t.fill_box(-3, 18, -2, 3, 19, -1, "sky_dress_blue")

    sculpt_chibi_arm_pair(
        p["upper_arm_l"],
        p["lower_arm_l"],
        p["upper_arm_r"],
        p["lower_arm_r"],
        arm_x=6,
        shoulder_y=17.5,
        elbow_y=13.5,
        hand_y=9.5,
        sleeve_col="sky_dress_blue",
        pauldron_col="sky_dress_blue",
        pauldron_trim_col="plaster_cream",
        forearm_col="skin_warm",
        cuff_col=None,
        bracer_col=None,
        hand_col="skin_warm",
        short_sleeve_y=15,
    )

    # Woven bread basket in LEFT hand (Part_weapon_l) brimming with golden loaves
    bk = char.add_part("Part_weapon_l", "Part_lower_arm_l", (6.0, 9.5, 1.0), role="weapon_l")
    bk.fill_chamfer_box(6, 10, 7, 10, 0, 4, "oak_mid", bevel_xz=True)
    for dx in range(7, 10):
        bk.set(dx, 10, 1, "oak_light")
        bk.set(dx, 10, 3, "oak_light")
    bk.draw_line_6conn((8.0, 10.0, 0.0), (8.0, 13.5, 2.0), "oak_light", radius=0.0)
    bk.draw_line_6conn((8.0, 13.5, 2.0), (8.0, 10.0, 4.0), "oak_light", radius=0.0)
    bk.fill_box(7, 11, 1, 9, 12, 3, "bakery_amber")
    bk.set(7, 12, 2, "terracotta_bright")
    bk.set(9, 12, 2, "terracotta_bright")
    bk.set(8, 12, 1, "bakery_amber")

    # Big cute chibi head (y_chin=20..y_crown=33 -> 14 vox dome, twin hair buns reach y=36 -> 37 vox = 1.48m)
    h = p["head"]
    sculpt_chibi_v2_head(
        h,
        y_neck=19,
        y_chin=20,
        y_crown=33,
        half_w=7,
        half_d=6,
        skin_main="skin_warm",
        skin_hi="skin_base",
        skin_shd="skin_shadow",
        blush="cheek_blush",
        eye_y=23,
        iris_dark="chestnut_dark",
        iris_bright="bakery_amber",
        iris_bottom_edge="chestnut_dark",
        brow_col="auburn_mia",
        curved_lash_tip=True,
    )
    # Smooth rounded auburn crown & curved rear dome
    _sculpt_rounded_hair_back(h, y_bottom=22, y_top=35, main_col="auburn_mia", back_col="terracotta_dark")
    for ey_cur in range(23, 26):
        h.set_sym(8, ey_cur, 0, "skin_shadow" if ey_cur == 23 else "skin_warm")
        h.set_sym(8, ey_cur, -1, "skin_shadow" if ey_cur == 23 else "skin_warm")

    # Diagonal side-swept bangs matching mia_front.png with soft fluffy dome curve on top edge
    h.fill_box(-4, 32, 4, 4, 33, 5, "auburn_mia")
    h.fill_box(-3, 34, 4, 3, 34, 5, "auburn_mia")
    h.fill_box(-5, 31, 5, 5, 31, 6, "auburn_mia")
    h.fill_box(-4, 32, 6, 4, 32, 6, "auburn_mia")
    h.fill_box(-5, 32, 5, 5, 32, 5, "auburn_mia")
    h.fill_box(-2, 33, 6, 2, 33, 6, "auburn_mia")
    for dx in (-5, -4, -3, -2, -1, 0, 1, 2, 4, 5):
        h.set(dx, 30, 6, "auburn_mia")
    for dx in (-5, -4, -1, 0, 4, 5):
        h.set(dx, 29, 6, "auburn_mia")
    h.set(-1, 28, 6, "auburn_mia")
    h.set(0, 28, 6, "auburn_mia")
    h.set(-5, 28, 5, "auburn_mia")
    h.set(5, 28, 5, "auburn_mia")

    # Cute cheek-framing locks (y=20..31)
    for side in (-1, 1):
        h.fill_box(side * 6, 22, 3, side * 6, 31, 4, "auburn_mia")
        h.set(side * 6, 21, 4, "auburn_mia")
        h.set(side * 5, 20, 4, "terracotta_dark")

    # Plump high-set twin hair buns + bold cream scrunchies visible from front, 3/4, and back (y<=36)
    for side in (-1, 1):
        bx = side * 7.8
        h.fill_ellipsoid(bx, 33.4, -0.2, 3.1, 3.0, 2.8, "auburn_mia", y_max_clip=36)
        h.set(side * 8, 36, 0, "terracotta_bright")
        h.set(side * 9, 35, 1, "terracotta_bright")
        # Thick visible cream hairband wrapping the front & top base of each bun
        rx = side * 6
        h.fill_box(rx, 31, -2, rx, 35, 3, "plaster_cream")
        h.set(side * 5, 33, 3, "plaster_cream")
        h.set(side * 5, 34, 2, "plaster_cream")
        h.set(side * 5, 35, 1, "plaster_cream")

    char.animations = build_mia_gltf_animations(char)
    return char


def _q(rx: float = 0.0, ry: float = 0.0, rz: float = 0.0) -> list[float]:
    return _quat_from_euler_xyz(rx, ry, rz)


def _make_anim_clip(
    char: ModularVoxelCharacter,
    name: str,
    times: list[float],
    keyframes: dict[str, list[list[float]]],
    y_z_offsets: list[tuple[float, float]] | None = None,
) -> dict[str, Any]:
    tracks: list[dict[str, Any]] = []
    for pname, rots in keyframes.items():
        tracks.append({"part": pname, "path": "rotation", "times": times, "values": rots})
    if y_z_offsets is not None:
        base_y = char.parts["Part_torso"].pivot_vox[1] * char.voxel_size_m
        trans = [[0.0, round(base_y + dy, 6), round(dz, 6)] for dy, dz in y_z_offsets]
        tracks.append({"part": "Part_torso", "path": "translation", "times": times, "values": trans})
    return {"name": name, "tracks": tracks}


def _shared_companion_locomotion(
    char: ModularVoxelCharacter,
    *,
    is_lina: bool,
) -> list[dict[str, Any]]:
    """Build idle/walk/run/hit/jump/glide shared locomotion tuned for left-hand staff (Lina) vs basket (Mia)."""
    q = _q
    # Staff (Lina) tilts slightly forward (+rx) when forearm bends; basket (Mia) counter-tilts more to keep loaves level
    wp_idle = q(8, 0, 0) if is_lina else q(30, 0, 0)
    wp_walk = [q(14, 0, 0), q(18, 0, 0), q(14, 0, 0), q(18, 0, 0), q(14, 0, 0)] if is_lina else [
        q(34, 0, 0), q(36, 0, 0), q(34, 0, 0), q(36, 0, 0), q(34, 0, 0)
    ]
    wp_run = q(28, 0, 0) if is_lina else q(46, 0, 0)

    idle_t = [0.0, 0.55, 1.10]
    idle = _make_anim_clip(
        char,
        "idle",
        idle_t,
        {
            "Part_torso": [q(2, 0, 0), q(4, 0, 0), q(2, 0, 0)],
            "Part_head": [q(-2, 0, -2 if not is_lina else 0), q(1, 0, 3 if not is_lina else 0), q(-2, 0, -2 if not is_lina else 0)],
            "Part_upper_arm_l": [q(-12, 0, 14), q(-16, 0, 16), q(-12, 0, 14)],
            "Part_lower_arm_l": [q(-34 if is_lina else -44, 0, 0), q(-38 if is_lina else -48, 0, 0), q(-34 if is_lina else -44, 0, 0)],
            "Part_weapon_l": [wp_idle, wp_idle, wp_idle],
            "Part_upper_arm_r": [q(4, 0, -10), q(8, 0, -12), q(4, 0, -10)],
            "Part_lower_arm_r": [q(-16, 0, 0), q(-22, 0, 0), q(-16, 0, 0)],
            "Part_upper_leg_l": [q(-2, 0, 0), q(-2, 0, 0), q(-2, 0, 0)],
            "Part_lower_leg_l": [q(4, 0, 0), q(4, 0, 0), q(4, 0, 0)],
            "Part_upper_leg_r": [q(2, 0, 0), q(2, 0, 0), q(2, 0, 0)],
            "Part_lower_leg_r": [q(4, 0, 0), q(4, 0, 0), q(4, 0, 0)],
        },
        [(0.0, 0.0), (0.016, 0.0), (0.0, 0.0)],
    )

    walk_t = [0.0, 0.25, 0.50, 0.75, 1.00]
    walk = _make_anim_clip(
        char,
        "walk",
        walk_t,
        {
            "Part_torso": [q(6, -4, 0), q(7, 0, 0), q(6, 4, 0), q(7, 0, 0), q(6, -4, 0)],
            "Part_head": [q(-4, 4, 0), q(-4, 0, 0), q(-4, -4, 0), q(-4, 0, 0), q(-4, 4, 0)],
            "Part_upper_leg_l": [q(-30, 0, 0), q(0, 0, 0), q(26, 0, 0), q(-16, 0, 0), q(-30, 0, 0)],
            "Part_lower_leg_l": [q(16, 0, 0), q(8, 0, 0), q(22, 0, 0), q(52, 0, 0), q(16, 0, 0)],
            "Part_upper_leg_r": [q(26, 0, 0), q(-16, 0, 0), q(-30, 0, 0), q(0, 0, 0), q(26, 0, 0)],
            "Part_lower_leg_r": [q(22, 0, 0), q(52, 0, 0), q(16, 0, 0), q(8, 0, 0), q(22, 0, 0)],
            "Part_upper_arm_l": [q(-10, 0, 14), q(-14, 0, 14), q(-18, 0, 14), q(-14, 0, 14), q(-10, 0, 14)],
            "Part_lower_arm_l": [q(-38 if is_lina else -48, 0, 0), q(-42 if is_lina else -50, 0, 0), q(-46 if is_lina else -52, 0, 0), q(-42 if is_lina else -50, 0, 0), q(-38 if is_lina else -48, 0, 0)],
            "Part_weapon_l": wp_walk,
            "Part_upper_arm_r": [q(-28, 0, -10), q(0, 0, -10), q(26, 0, -10), q(0, 0, -10), q(-28, 0, -10)],
            "Part_lower_arm_r": [q(-44, 0, 0), q(-28, 0, 0), q(-18, 0, 0), q(-28, 0, 0), q(-44, 0, 0)],
        },
        [(-0.02, 0.0), (0.02, 0.0), (-0.02, 0.0), (0.02, 0.0), (-0.02, 0.0)],
    )

    run_t = [0.0, 0.16, 0.32, 0.48, 0.64]
    run = _make_anim_clip(
        char,
        "run",
        run_t,
        {
            "Part_torso": [q(15, -7, 0), q(16, 0, 0), q(15, 7, 0), q(16, 0, 0), q(15, -7, 0)],
            "Part_head": [q(-11, 6, 0), q(-12, 0, 0), q(-11, -6, 0), q(-12, 0, 0), q(-11, 6, 0)],
            "Part_upper_leg_l": [q(-48, 0, 0), q(2, 0, 0), q(40, 0, 0), q(-28, 0, 0), q(-48, 0, 0)],
            "Part_lower_leg_l": [q(22, 0, 0), q(14, 0, 0), q(36, 0, 0), q(80, 0, 0), q(22, 0, 0)],
            "Part_upper_leg_r": [q(40, 0, 0), q(-28, 0, 0), q(-48, 0, 0), q(2, 0, 0), q(40, 0, 0)],
            "Part_lower_leg_r": [q(36, 0, 0), q(80, 0, 0), q(22, 0, 0), q(14, 0, 0), q(36, 0, 0)],
            "Part_upper_arm_l": [q(-16, 0, 18), q(-22, 0, 18), q(-26, 0, 18), q(-22, 0, 18), q(-16, 0, 18)],
            "Part_lower_arm_l": [q(-46 if is_lina else -60, 0, 0), q(-50 if is_lina else -62, 0, 0), q(-54 if is_lina else -64, 0, 0), q(-50 if is_lina else -62, 0, 0), q(-46 if is_lina else -60, 0, 0)],
            "Part_weapon_l": [wp_run, wp_run, wp_run, wp_run, wp_run],
            "Part_upper_arm_r": [q(-46, 0, -14), q(0, 0, -14), q(40, 0, -14), q(0, 0, -14), q(-46, 0, -14)],
            "Part_lower_arm_r": [q(-68, 0, 0), q(-46, 0, 0), q(-28, 0, 0), q(-46, 0, 0), q(-68, 0, 0)],
        },
        [(-0.03, 0.0), (0.03, 0.0), (-0.03, 0.0), (0.03, 0.0), (-0.03, 0.0)],
    )

    hit_t = [0.0, 0.16, 0.55]
    hit = _make_anim_clip(
        char,
        "hit",
        hit_t,
        {
            "Part_torso": [q(0, 0, 0), q(-20, -10 if is_lina else 10, 6 if is_lina else -6), q(0, 0, 0)],
            "Part_head": [q(0, 0, 0), q(-16, 8 if is_lina else -8, -4 if is_lina else 4), q(0, 0, 0)],
            "Part_upper_arm_l": [q(-10, 0, 14), q(-24, 0, 28), q(-10, 0, 14)],
            "Part_lower_arm_l": [q(-34 if is_lina else -44, 0, 0), q(-56 if is_lina else -70, 0, 0), q(-34 if is_lina else -44, 0, 0)],
            "Part_weapon_l": [wp_idle, q(-10, 0, 0) if is_lina else q(38, 0, 0), wp_idle],
            "Part_upper_arm_r": [q(4, 0, -10), q(-32, 0, -34), q(4, 0, -10)],
            "Part_lower_arm_r": [q(-18, 0, 0), q(-48, 0, 0), q(-18, 0, 0)],
        },
        [(0.0, 0.0), (-0.03, -0.07), (0.0, 0.0)],
    )

    jump_t = [0.0, 0.28, 0.65]
    jump = _make_anim_clip(
        char,
        "jump",
        jump_t,
        {
            "Part_torso": [q(14, 0, 0), q(10, 0, -5), q(6, 0, 0)],
            "Part_head": [q(-10, 0, 0), q(-8, 0, 4), q(-5, 0, 0)],
            "Part_upper_leg_l": [q(-32, 0, 0), q(-74, 0, 0), q(-38, 0, 0)],
            "Part_lower_leg_l": [q(58, 0, 0), q(96, 0, 0), q(52, 0, 0)],
            "Part_upper_leg_r": [q(-26, 0, 0), q(24, 0, 0), q(10, 0, 0)],
            "Part_lower_leg_r": [q(50, 0, 0), q(46, 0, 0), q(30, 0, 0)],
            "Part_upper_arm_l": [q(12, 0, 16), q(-116 if is_lina else -34, 0, 22), q(-68 if is_lina else -20, 0, 18)],
            "Part_lower_arm_l": [q(-32 if is_lina else -52, 0, 0), q(-24 if is_lina else -62, 0, 0), q(-28 if is_lina else -50, 0, 0)],
            "Part_weapon_l": [wp_idle, q(16, 0, 0) if is_lina else q(44, 0, 0), wp_idle],
            "Part_upper_arm_r": [q(22, 0, -14), q(-124, 0, -24) if not is_lina else q(44, 0, -24), q(-64, 0, -18) if not is_lina else q(24, 0, -16)],
            "Part_lower_arm_r": [q(-28, 0, 0), q(-22, 0, 0), q(-24, 0, 0)],
        },
        [(-0.06, 0.0), (0.08, 0.0), (0.02, 0.0)],
    )

    glide_t = [0.0, 0.50, 1.00]
    glide = _make_anim_clip(
        char,
        "glide",
        glide_t,
        {
            "Part_torso": [q(18, 0, 0), q(20, 0, 0), q(18, 0, 0)],
            "Part_head": [q(-13, 0, 0), q(-15, 0, 0), q(-13, 0, 0)],
            "Part_upper_arm_l": [q(-124, 0, 20), q(-126, 0, 22), q(-124, 0, 20)],
            "Part_lower_arm_l": [q(-24 if is_lina else -36, 0, 0), q(-24 if is_lina else -36, 0, 0), q(-24 if is_lina else -36, 0, 0)],
            "Part_weapon_l": [q(20, 0, 0) if is_lina else q(44, 0, 0)] * 3,
            "Part_upper_arm_r": [q(-128, 0, -20), q(-130, 0, -22), q(-128, 0, -20)],
            "Part_lower_arm_r": [q(-24, 0, 0), q(-24, 0, 0), q(-24, 0, 0)],
            "Part_upper_leg_l": [q(22, 0, 0), q(30, 0, 0), q(22, 0, 0)],
            "Part_lower_leg_l": [q(36, 0, 0), q(48, 0, 0), q(36, 0, 0)],
            "Part_upper_leg_r": [q(30, 0, 0), q(22, 0, 0), q(30, 0, 0)],
            "Part_lower_leg_r": [q(48, 0, 0), q(36, 0, 0), q(48, 0, 0)],
        },
        [(0.0, 0.0), (0.012, 0.0), (0.0, 0.0)],
    )
    return [idle, walk, run, hit, jump, glide]


def build_lina_gltf_animations(char: ModularVoxelCharacter) -> list[dict[str, Any]]:
    """Build 7 character-specific animations for Lina (crystal staff Part_weapon_l spellcast)."""
    q = _q
    base_clips = {c["name"]: c for c in _shared_companion_locomotion(char, is_lina=True)}
    atk_t = [0.0, 0.24, 0.50, 0.74, 1.00]
    attack = _make_anim_clip(
        char,
        "attack",
        atk_t,
        {
            "Part_torso": [q(2, 0, 0), q(-8, 12, 0), q(18, -14, 0), q(12, -8, 0), q(2, 0, 0)],
            "Part_head": [q(-2, 0, 0), q(4, -8, 0), q(-12, 10, 0), q(-8, 6, 0), q(-2, 0, 0)],
            "Part_upper_arm_l": [q(-12, 0, 14), q(-116, 10, 20), q(-64, -8, 16), q(-74, -4, 16), q(-12, 0, 14)],
            "Part_lower_arm_l": [q(-34, 0, 0), q(-30, 0, 0), q(-18, 0, 0), q(-22, 0, 0), q(-34, 0, 0)],
            "Part_weapon_l": [q(8, 0, 0), q(16, 0, 0), q(50, 0, 0), q(42, 0, 0), q(8, 0, 0)],
            "Part_upper_arm_r": [q(4, 0, -10), q(-56, 0, -24), q(-40, -18, -36), q(-24, -10, -24), q(4, 0, -10)],
            "Part_lower_arm_r": [q(-16, 0, 0), q(-62, 0, 0), q(-20, 0, 0), q(-26, 0, 0), q(-16, 0, 0)],
            "Part_upper_leg_l": [q(-2, 0, 0), q(-10, 0, 0), q(-24, 0, 0), q(-16, 0, 0), q(-2, 0, 0)],
            "Part_lower_leg_l": [q(4, 0, 0), q(18, 0, 0), q(36, 0, 0), q(24, 0, 0), q(4, 0, 0)],
            "Part_upper_leg_r": [q(2, 0, 0), q(12, 0, 0), q(24, 0, 0), q(16, 0, 0), q(2, 0, 0)],
            "Part_lower_leg_r": [q(4, 0, 0), q(14, 0, 0), q(22, 0, 0), q(16, 0, 0), q(4, 0, 0)],
        },
        [(0.0, 0.0), (0.025, -0.02), (-0.02, 0.08), (0.0, 0.04), (0.0, 0.0)],
    )
    return [
        base_clips["idle"],
        base_clips["walk"],
        base_clips["run"],
        attack,
        base_clips["hit"],
        base_clips["jump"],
        base_clips["glide"],
    ]


def build_mia_gltf_animations(char: ModularVoxelCharacter) -> list[dict[str, Any]]:
    """Build 7 character-specific animations for Mia (protective bread-basket Part_weapon_l + cheerful wave/bash)."""
    q = _q
    base_clips = {c["name"]: c for c in _shared_companion_locomotion(char, is_lina=False)}
    atk_t = [0.0, 0.22, 0.48, 0.74, 1.00]
    attack = _make_anim_clip(
        char,
        "attack",
        atk_t,
        {
            "Part_torso": [q(2, 0, 0), q(-8, -20, 0), q(20, 22, 0), q(12, 12, 0), q(2, 0, 0)],
            "Part_head": [q(-2, 0, 0), q(2, 12, -4), q(-10, -14, 6), q(-6, -8, 4), q(-2, 0, 0)],
            "Part_upper_arm_l": [q(-12, 0, 14), q(12, 16, 22), q(16, 18, 24), q(8, 12, 20), q(-12, 0, 14)],
            "Part_lower_arm_l": [q(-44, 0, 0), q(-72, 0, 0), q(-68, 0, 0), q(-58, 0, 0), q(-44, 0, 0)],
            "Part_weapon_l": [q(30, 0, 0), q(44, 0, 0), q(42, 0, 0), q(38, 0, 0), q(30, 0, 0)],
            "Part_upper_arm_r": [q(4, 0, -10), q(-62, 0, -26), q(-114, 24, -32), q(-126, 10, -40), q(4, 0, -10)],
            "Part_lower_arm_r": [q(-16, 0, 0), q(-54, 0, 0), q(-18, 0, 0), q(-26, 0, 0), q(-16, 0, 0)],
            "Part_upper_leg_l": [q(-2, 0, 0), q(12, 0, 0), q(26, 0, 0), q(14, 0, 0), q(-2, 0, 0)],
            "Part_lower_leg_l": [q(4, 0, 0), q(16, 0, 0), q(22, 0, 0), q(14, 0, 0), q(4, 0, 0)],
            "Part_upper_leg_r": [q(2, 0, 0), q(-14, 0, 0), q(-32, 0, 0), q(-18, 0, 0), q(2, 0, 0)],
            "Part_lower_leg_r": [q(4, 0, 0), q(22, 0, 0), q(44, 0, 0), q(24, 0, 0), q(4, 0, 0)],
        },
        [(0.0, 0.0), (-0.02, -0.03), (-0.02, 0.11), (0.01, 0.05), (0.0, 0.0)],
    )
    return [
        base_clips["idle"],
        base_clips["walk"],
        base_clips["run"],
        attack,
        base_clips["hit"],
        base_clips["jump"],
        base_clips["glide"],
    ]


CHIBI_SPECS: list[dict[str, Any]] = [
    {
        "id": "aren",
        "spec_sub": "aren_chibi",
        "fname": "voxel_aren_chibi_rigged.glb",
        "fn": build_aren_chibi,
        "head_chin_y": 20,
        "head_crown_y": 34,  # 15 vox head dome
        "expected_total_h": 39,
        "expected_weapon": "Part_weapon_r",
    },
    {
        "id": "lina",
        "spec_sub": "lina_chibi",
        "fname": "voxel_lina_chibi.glb",
        "fn": build_lina_chibi,
        "head_chin_y": 20,
        "head_crown_y": 33,  # 14 vox head dome
        "expected_total_h": 37,
        "expected_weapon": "Part_weapon_l",
    },
    {
        "id": "mia",
        "spec_sub": "mia_chibi",
        "fname": "voxel_mia_chibi.glb",
        "fn": build_mia_chibi,
        "head_chin_y": 20,
        "head_crown_y": 33,  # 14 vox head dome
        "expected_total_h": 37,
        "expected_weapon": "Part_weapon_l",
    },
]


def validate_chibi_build(char: ModularVoxelCharacter, meta: dict[str, Any], spec: dict[str, Any]) -> dict[str, Any]:
    """Verify height, head-body ratio, palette purity, Part_* nodes, 6-connectivity, grounding, and Aren anims."""
    aid = spec["id"]
    total_h_vox = int(meta["grid_dims"][1])
    head_h_vox = int(spec["head_crown_y"]) - int(spec["head_chin_y"]) + 1
    head_body_ratio = round(total_h_vox / float(head_h_vox), 3)
    head_share_pct = round(100.0 * head_h_vox / float(total_h_vox), 1)

    if not (36 <= total_h_vox <= 39):
        raise RuntimeError(f"[{aid}] Total height {total_h_vox} vox outside 36..39!")
    if not (14 <= head_h_vox <= 15):
        raise RuntimeError(f"[{aid}] Head height {head_h_vox} vox outside 14..15!")
    if not (2.50 <= head_body_ratio <= 2.95):
        raise RuntimeError(f"[{aid}] Head-body ratio {head_body_ratio} outside [2.50, 2.95]!")

    oop = int(meta["mesh_stats"]["out_of_palette"])
    if oop != 0:
        raise RuntimeError(f"[{aid}] out_of_palette={oop} != 0!")

    min_y = float(meta["aabb_min"][1])
    if abs(min_y) > 1e-4:
        raise RuntimeError(f"[{aid}] Not grounded at y=0: min_y={min_y}!")

    parts = meta["modular_rig"]["parts"]
    missing_parts = [pn for pn in REQUIRED_HUMANOID_PARTS if pn not in parts]
    if missing_parts:
        raise RuntimeError(f"[{aid}] Missing humanoid parts: {missing_parts}")
    exp_wp = spec["expected_weapon"]
    if exp_wp not in parts:
        raise RuntimeError(f"[{aid}] Missing expected weapon part '{exp_wp}'!")

    for pname, part_obj in char.parts.items():
        n_comp, comp_sizes = check_6_connected_dict(part_obj.voxels)
        if n_comp != 1:
            raise RuntimeError(f"[{aid}] Part '{pname}' has {n_comp} components ({comp_sizes}); expected 1!")

    anims = meta.get("animations", [])
    anim_details = meta.get("animation_details", {})
    req_anims = REQUIRED_AREN_ANIMS if aid == "aren" else REQUIRED_COMPANION_ANIMS
    missing_anims = [a for a in req_anims if a not in anims]
    if missing_anims:
        raise RuntimeError(f"[{aid}] Missing animations: {missing_anims}")
    if len(anims) != 7:
        raise RuntimeError(f"[{aid}] Expected 7 animations, got {len(anims)}: {anims}")
    for aname in req_anims:
        det = anim_details.get(aname) or {}
        if int(det.get("channels", 0) or 0) <= 0 or float(det.get("duration_sec", 0.0) or 0.0) <= 0.0:
            raise RuntimeError(f"[{aid}] Animation '{aname}' has empty channels/duration: {det}")

    return {
        "id": aid,
        "glb_file": meta["glb_file"],
        "total_h_vox": total_h_vox,
        "total_h_m": meta["size_m"][1],
        "head_h_vox": head_h_vox,
        "head_share_pct": head_share_pct,
        "head_body_ratio": head_body_ratio,
        "out_of_palette": oop,
        "min_y": min_y,
        "part_count": len(parts),
        "weapon_part": exp_wp,
        "animations": anims,
        "triangles": meta["mesh_stats"]["triangles"],
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="Build Round 20 Stage 2 Chibi Character Sample Pack (3 chars)")
    parser.add_argument("--out-dir", type=str, default=str(DEFAULT_OUT_DIR))
    parser.add_argument("--only", type=str, default="")
    args = parser.parse_args()

    out_dir = Path(args.out_dir).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)
    pal = load_palette()

    t0 = time.perf_counter()
    reports: list[dict[str, Any]] = []
    for spec in CHIBI_SPECS:
        aid = spec["id"]
        if args.only and aid != args.only:
            continue
        ts = time.perf_counter()
        char = spec["fn"](pal)
        out_glb = out_dir / spec["fname"]
        spec_dir = SPECS_ROOT / spec["spec_sub"]
        extra_meta: dict[str, Any] = {
            "category": "chars_chibi",
            "build_pipeline": "round20_stage2_chibi_v2",
            "head_height_vox": int(spec["head_crown_y"]) - int(spec["head_chin_y"]) + 1,
        }
        if aid == "aren":
            extra_meta["glider_attach_local_pos"] = [0.0, 0.95, 0.22]
            extra_meta["glider_grip_height_m"] = 0.95

        meta = char.export(out_glb, spec_dir=spec_dir, extra_meta=extra_meta)
        rep = validate_chibi_build(char, meta, spec)
        reports.append(rep)
        dt = time.perf_counter() - ts
        print(
            f"[CHIBI-R20] {aid:6s} | grid={meta['grid_dims']} | total_h={rep['total_h_vox']} vox ({rep['total_h_m']:.2f}m) "
            f"| head={rep['head_h_vox']} vox ({rep['head_share_pct']:.1f}%) | ratio={rep['head_body_ratio']:.3f} "
            f"| oop={rep['out_of_palette']} | min_y={rep['min_y']:.4f} | parts={rep['part_count']} "
            f"| anims={len(rep['animations'])} | tris={rep['triangles']} | {dt:.2f}s -> {out_glb.relative_to(PROJECT_ROOT)}"
        )

    summary_path = out_dir / "chibi_build_summary.json"
    if args.only and summary_path.exists():
        prev_doc = json.loads(summary_path.read_text(encoding="utf-8"))
        by_id = {c["id"]: c for c in prev_doc.get("characters", []) if isinstance(c, dict) and "id" in c}
        for r in reports:
            by_id[r["id"]] = r
        order_ids = [s["id"] for s in CHIBI_SPECS]
        merged = [by_id[cid] for cid in order_ids if cid in by_id]
    else:
        merged = reports
    summary_path.write_text(
        json.dumps({"total_sec": round(time.perf_counter() - t0, 3), "characters": merged}, indent=2, ensure_ascii=False),
        encoding="utf-8",
    )
    print(f"[CHIBI-R20] PASS ({len(reports)}/{len(merged)} characters verified) -> {out_dir}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
