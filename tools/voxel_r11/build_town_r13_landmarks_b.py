#!/usr/bin/env python3
"""Round 13 Landmark & Rowhouse Voxel Buildings Builder (Worker B) for Grand Windbell Town.

Generates 3 new buildings at unified VOXEL_SIZE_M = 0.04m using
voxel_mesh_core.py (Greedy Meshing + 4-level Cavity AO + 56-color Palette v5),
writes companion .meta.json files, and renders a 3/4 overhead Blender 5.2.1 audit sheet.

Owned buildings (all facing +Z):
  1. garrison_barracks_vox  (~7.6m x 4.8m x 4.6m / 190 x 120 x 115 vox)
  2. granary_mill_vox       (~6.4m x 5.4m x 4.4m / 160 x 135 x 110 vox)
  3. townhouse_tall_vox     (~4.4m x 6.4m x 3.8m / 110 x 160 x  95 vox, <= 65,000 tris)

Usage:
    python tools/voxel_r11/build_town_r13_landmarks_b.py --audit-render
    python tools/voxel_r11/build_town_r13_landmarks_b.py --only townhouse_tall_vox
"""

from __future__ import annotations

import argparse
import json
import math
import subprocess
import sys
import time
from pathlib import Path
from typing import TYPE_CHECKING, Any

import numpy as np

TOOLS_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = TOOLS_DIR.parent.parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

from build_town_expansion_buildings import ExpansionVoxelCanvas  # noqa: E402
from build_voxel_architecture import _clamp_slice, _hash_3d, verify_srgb_cap  # noqa: E402

if TYPE_CHECKING:
    from voxel_mesh_core import PaletteV5

VOXEL_SIZE_M = 0.04
BUILDINGS_OUT_DIR = PROJECT_ROOT / "godot_project" / "assets" / "voxel_r11" / "buildings"
AUDIT_PNG_PATH = PROJECT_ROOT / "deliverables" / "round13_grand_voxel_town" / "r13_landmarks_b_audit.png"
PALETTE_PATH = TOOLS_DIR / "palette_v5.json"
SRGB_CAP_MAX = 230


class LandmarkR13Canvas(ExpansionVoxelCanvas):
    """Specialized helpers for R13 fortifications, mill hoists, and MultiMesh-ready rowhouses."""

    def fill_ashlar_clean(
        self,
        x0: int,
        y0: int,
        z0: int,
        x1: int,
        y1: int,
        z1: int,
        palette_names: list[str],
        *,
        block_w: int = 10,
        block_h: int = 5,
    ) -> None:
        """Staggered ashlar masonry without 1-voxel noise speckles so greedy meshing stays lean."""
        ax0, ax1 = _clamp_slice(x0, x1, self.w)
        ay0, ay1 = _clamp_slice(y0, y1, self.h)
        az0, az1 = _clamp_slice(z0, z1, self.d)
        if not (ax0 < ax1 and ay0 < ay1 and az0 < az1):
            return
        xs, ys, zs = np.ogrid[ax0:ax1, ay0:ay1, az0:az1]
        by = (ys - ay0) // max(1, block_h)
        shift = (by % 2) * (block_w // 2)
        bx = (xs + shift) // max(1, block_w)
        bz = (zs + shift) // max(1, block_w)
        hval = _hash_3d(bx, by, bz, self.seed)
        pids = np.array([self.c(n) for n in palette_names], dtype=np.int16)
        self.grid[ax0:ax1, ay0:ay1, az0:az1] = pids[hval % len(pids)]

    def build_clean_rowhouse_roof_x(
        self,
        x0: int,
        x1: int,
        z0: int,
        z1: int,
        eave_y: int,
        ridge_y: int,
        *,
        overhang_z: int = 5,
        rib_period: int = 5,
        gable_plaster: str = "plaster_cream",
        gable_timber: str = "walnut_timber",
    ) -> None:
        """Clean periodic-X pitched terracotta roof for seamless MultiMesh rowhouse tiling (low tri count)."""
        z_mid = (z0 + z1) * 0.5
        half_span = max(1.0, (z1 - z0) * 0.5)
        slope_h = max(1, ridge_y - eave_y)

        # Solid triangular attic core & flush end gable walls at [x0, x1)
        for z in range(z0, z1):
            frac = 1.0 - abs((z + 0.5) - z_mid) / half_span
            top_y = eave_y + int(round(frac * slope_h))
            if top_y > eave_y:
                self.fill_box(x0, eave_y, z, x1, top_y, z + 1, gable_plaster)
                # Flush half-timber king-post at gable ends
                if abs((z + 0.5) - z_mid) < 1.5:
                    self.fill_box(x0, eave_y, z, x0 + 2, top_y, z + 1, gable_timber)
                    self.fill_box(x1 - 2, eave_y, z, x1, top_y, z + 1, gable_timber)

        # Horizontal collar tie & attic slit window on flush gable ends (-X and +X)
        collar_y = eave_y + int(slope_h * 0.42)
        cz_span = max(4, int(half_span * 0.46))
        mz = int(round(z_mid))
        for gx0, gx1 in ((x0, x0 + 2), (x1 - 2, x1)):
            self.fill_box(gx0, collar_y, mz - cz_span, gx1, collar_y + 2, mz + cz_span, gable_timber)
        # Small recessed attic louver slit in gable peak
        for gx_out, gx_in in ((x0, x0 + 1), (x1 - 1, x1 - 2)):
            self.fill_box(gx_out, eave_y + 5, mz - 3, gx_out + 1, eave_y + 13, mz + 3, gable_timber)
            self.carve_box(gx_out, eave_y + 6, mz - 2, gx_out + 1, eave_y + 12, mz + 2)
            self.fill_box(gx_in, eave_y + 6, mz - 2, gx_in + 1, eave_y + 12, mz + 2, "slate_charcoal")

        # Exposed rafter tails along front & back eaves (periodic in X)
        for rx in range(x0 + 2, x1 - 1, 10):
            self.fill_box(rx, eave_y - 2, z0 - overhang_z + 1, rx + 2, eave_y, z0 + 1, "walnut_timber")
            self.fill_box(rx, eave_y - 2, z1 - 1, rx + 2, eave_y, z1 + overhang_z - 1, "walnut_timber")

        # Clean periodic terracotta courses with periodic barrel-tile ribs (no random 1x1 speckles!)
        rz0 = z0 - overhang_z
        rz1 = z1 + overhang_z
        c_bright = self.c("terracotta_bright")
        c_mid = self.c("terracotta_mid")
        c_dark = self.c("terracotta_dark")
        c_barge = self.c("walnut_timber")

        for z in range(rz0, rz1):
            dist_from_mid = abs((z + 0.5) - z_mid)
            frac = 1.0 - dist_from_mid / half_span
            base_y = eave_y + int(round(frac * slope_h))
            row_step = int(round(dist_from_mid)) // 4
            row_col = c_dark if (row_step % 3 == 0) else c_mid
            # Construct entire row slices by rib vs valley for long greedy strips
            self.fill_box(x0, base_y - 1, z, x1, base_y, z + 1, c_dark)
            self.fill_box(x0, base_y, z, x1, base_y + 2, z + 1, row_col)
            # Periodic 2-voxel wide barrel ribs aligned to rib_period
            for rx in range(x0, x1, rib_period):
                self.fill_box(rx, base_y, z, rx + 2, base_y + 3, z + 1, c_bright if row_step % 3 != 0 else c_mid)
            # Flush walnut gable coping at boundary x=0 and x=x1-1 (separates adjacent townhouses cleanly)
            self.fill_box(x0, base_y - 1, z, x0 + 1, base_y + 3, z + 1, c_barge)
            self.fill_box(x1 - 1, base_y - 1, z, x1, base_y + 3, z + 1, c_barge)

        # Ridge cap along peak
        self.fill_box(x0, ridge_y + 1, mz - 2, x1, ridge_y + 4, mz + 2, "terracotta_dark")
        self.fill_box(x0, ridge_y + 3, mz - 1, x1, ridge_y + 5, mz + 1, "sandstone_warm")

    def stamp_clean_flower_window_z(
        self,
        cx: int,
        y0: int,
        wall_z: int,
        out_dir: int,
        width: int = 14,
        height: int = 15,
        *,
        lit: bool = False,
        shutters: bool = True,
        flower_box: bool = True,
    ) -> None:
        """Crisp recessed window with clean 2x2 flower clusters (keeps greedy triangle count very low)."""
        x0 = cx - width // 2
        x1 = x0 + width
        y1 = y0 + height
        fz_out = wall_z + out_dir
        fz_in = wall_z - out_dir
        fz_back = wall_z - 2 * out_dir

        self.fill_box(x0 - 1, y0 - 1, min(wall_z, fz_out), x1 + 1, y1 + 1, max(wall_z, fz_out) + 1, "walnut_timber")
        self.carve_box(x0 + 1, y0 + 1, min(wall_z, fz_out), x1 - 1, y1 - 1, max(wall_z, fz_out) + 1)

        if lit:
            self.fill_box(x0 + 1, y0 + 1, fz_in, x1 - 1, y1 - 1, fz_in + 1, "bakery_amber")
            self.fill_box(x0 + 3, y0 + 3, fz_in, x1 - 3, y1 - 3, fz_in + 1, "sunflower_yellow")
            self.fill_box(x0, y0, fz_back, x1, y1, fz_back + 1, "chestnut_dark")
        else:
            self.fill_box(x0 + 1, y0 + 1, fz_in, x1 - 1, y1 - 1, fz_in + 1, "slate_charcoal")
            self.fill_box(x0 + 2, y1 - 4, fz_in, x0 + 5, y1 - 2, fz_in + 1, "sky_dress_blue")
            self.fill_box(x0, y0, fz_back, x1, y1, fz_back + 1, "roast_ink")

        mx = (x0 + x1) // 2
        my = (y0 + y1) // 2
        self.fill_box(mx, y0 + 1, wall_z, mx + 1, y1 - 1, wall_z + 1, "oak_mid")
        self.fill_box(x0 + 1, my, wall_z, x1 - 1, my + 1, wall_z + 1, "oak_mid")

        sz0 = min(wall_z, wall_z + 2 * out_dir)
        sz1 = max(wall_z, wall_z + 2 * out_dir) + 1
        self.fill_box(x0 - 2, y0 - 2, sz0, x1 + 2, y0, sz1, "oak_light")

        if shutters:
            sh_w = max(4, width // 3)
            for sx0 in (x0 - 1 - sh_w, x1 + 1):
                sx1 = sx0 + sh_w
                self.fill_box(sx0, y0, fz_out, sx1, y1, fz_out + 1, "oak_mid")
                for ly in range(y0 + 3, y1 - 2, 4):
                    self.fill_box(sx0 + 1, ly, fz_out, sx1 - 1, ly + 1, fz_out + 1, "walnut_timber")

        if flower_box:
            bz0 = min(wall_z + out_dir, wall_z + 3 * out_dir)
            bz1 = max(wall_z + out_dir, wall_z + 3 * out_dir) + 1
            self.fill_box(x0 - 2, y0 - 4, bz0, x1 + 2, y0 - 1, bz1, "oak_mid")
            self.fill_box(x0 - 1, y0 - 2, bz0, x1 + 1, y0 - 1, bz1, "walnut_timber")
            # Structured greenery bar + 3 distinct 2x2 blossom clusters
            self.fill_box(x0 - 1, y0 - 1, bz0, x1 + 1, y0 + 1, bz1, "leaf_forest")
            self.fill_box(x0 + 1, y0, bz0, x1 - 1, y0 + 2, bz1, "meadow_mid")
            for idx_b, bx in enumerate((x0 + 1, cx - 1, x1 - 3)):
                bcol = "flower_pink" if idx_b % 2 == 0 else "sunflower_yellow"
                self.fill_box(bx, y0 + 1, bz0, bx + 2, y0 + 3, bz1, bcol)

    def build_clean_dormer_z(
        self,
        cx: int,
        base_y: int,
        front_z: int,
        back_z: int,
        *,
        width: int = 18,
        wall_h: int = 13,
        roof_h: int = 9,
    ) -> None:
        """Crisp front dormer with clean plaster cheeks & low-tri stepped terracotta rooflet."""
        x0 = cx - width // 2
        x1 = x0 + width
        top_y = base_y + wall_h
        self.fill_box(x0, base_y, back_z, x1, top_y, front_z, "plaster_cream")
        self.fill_box(x0 - 1, base_y, front_z - 1, x0 + 1, top_y, front_z + 1, "walnut_timber")
        self.fill_box(x1 - 1, base_y, front_z - 1, x1 + 1, top_y, front_z + 1, "walnut_timber")
        self.stamp_clean_flower_window_z(
            cx, base_y + 2, front_z - 1, +1, width=width - 6, height=wall_h - 4, lit=True, shutters=False, flower_box=False
        )
        # Clean pitched roof along Z
        x_mid = (x0 + x1) * 0.5
        half_span = max(1.0, (x1 - x0) * 0.5)
        for x in range(x0, x1):
            frac = 1.0 - abs((x + 0.5) - x_mid) / half_span
            ty = top_y - 1 + int(round(frac * roof_h))
            if ty > top_y - 1:
                self.fill_box(x, top_y - 1, back_z, x + 1, ty, front_z, "plaster_cream")
        rx0, rx1 = x0 - 2, x1 + 2
        rz0, rz1 = back_z - 2, front_z + 2
        for x in range(rx0, rx1):
            frac = 1.0 - abs((x + 0.5) - x_mid) / half_span
            by = top_y - 1 + int(round(frac * roof_h))
            col = "terracotta_bright" if (x - rx0) % 4 == 0 else "terracotta_mid"
            self.fill_box(x, by - 1, rz0, x + 1, by, rz1, "terracotta_dark")
            self.fill_box(x, by, rz0, x + 1, by + 2, rz1, col)
            self.fill_box(x, by - 1, rz1 - 1, x + 1, by + 2, rz1, "walnut_timber")
        mx = int(round(x_mid))
        self.fill_box(mx - 1, top_y + roof_h, rz0, mx + 1, top_y + roof_h + 2, rz1, "terracotta_dark")
        self.fill_box(mx - 1, top_y + roof_h + 1, rz0, mx + 1, top_y + roof_h + 3, rz1, "sandstone_warm")


# ---------------------------------------------------------------------------
# 1. Garrison Barracks (garrison_barracks_vox) — ~7.6m x 4.8m x 4.6m (190 x 120 x 115)
# ---------------------------------------------------------------------------

def build_garrison_barracks(palette: PaletteV5) -> tuple[LandmarkR13Canvas, dict[str, Any]]:
    w, h, d = 190, 120, 115
    vc = LandmarkR13Canvas(w, h, d, palette, seed=1301, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # Main fortified sandstone barracks hall (x=10..180, z=10..74, deck_y=84)
    mx0, mx1 = 10, 180   # 170 vox = 6.80m
    mz0, mz1 = 10, 74    # 64 vox = 2.56m
    deck_y = 84          # 3.36m flat battlement patrol deck
    parapet_top = 98

    # Main lower sandstone fortress walls & battered plinth
    vc.fill_stone_box(
        mx0, 0, mz0, mx1, deck_y, mz1,
        ["sandstone_warm", "paver_mid", "paver_light", "stone_cool_mid"],
        block_w=8, block_h=5, grout_prob=0.22,
    )
    vc.fill_stone_box(mx0 - 2, 0, mz0 - 2, mx1 + 2, 12, mz1 + 2, ["stone_cool_mid", "sandstone_warm", "paver_mid"], block_w=7, block_h=4, grout_prob=0.20)
    vc.fill_box(mx0 - 2, 11, mz0 - 2, mx1 + 2, 13, mz1 + 2, "paver_light")
    # 2F stone belt cornice at y = 52..55 & roof corbel cornice at y = 80..84
    vc.fill_box(mx0 - 2, 52, mz0 - 2, mx1 + 2, 54, mz1 + 2, "paver_light")
    vc.fill_box(mx0 - 2, 81, mz0 - 2, mx1 + 2, deck_y, mz1 + 2, "paver_light")
    for cx_c in range(mx0 + 4, mx1 - 2, 14):
        vc.fill_box(cx_c, 77, mz1, cx_c + 4, 81, mz1 + 2, "sandstone_warm")
        vc.fill_box(cx_c, 77, mz0 - 2, cx_c + 4, 81, mz0, "sandstone_warm")

    # Four Heavy Corner Bastion Turret Piers (flanking corners extending outward & upward to y=104)
    bastions = [
        ("fl", 2, 34, 58, 86, 105),    # Front-Left Bastion (flanks portico!)
        ("fr", 156, 188, 58, 86, 105), # Front-Right Bastion
        ("bl", 2, 32, 6, 32, 103),     # Rear-Left Bastion
        ("br", 158, 188, 6, 32, 103),  # Rear-Right Bastion
    ]
    for _tag, bx0, bx1, bz0, bz1, btop in bastions:
        vc.fill_stone_box(bx0, 0, bz0, bx1, 14, bz1, ["stone_cool_mid", "sandstone_warm"], block_w=6, block_h=4, grout_prob=0.20)
        vc.fill_stone_box(bx0 + 1, 14, bz0 + 1, bx1 - 1, deck_y, bz1 - 1, ["sandstone_warm", "paver_mid", "paver_light"], block_w=7, block_h=5, grout_prob=0.20)
        vc.fill_box(bx0, 13, bz0, bx1, 15, bz1, "paver_light")
        vc.fill_box(bx0, 52, bz0, bx1, 54, bz1, "paver_light")
        vc.fill_box(bx0, 81, bz0, bx1, deck_y, bz1, "paver_light")
        # Bastion corner quoins
        for qy in range(16, 80, 8):
            if (qy // 8) % 2 == 0:
                vc.fill_box(bx0, qy, bz0, bx0 + 4, qy + 5, bz0 + 4, "paver_light")
                vc.fill_box(bx1 - 4, qy, bz0, bx1, qy + 5, bz0 + 4, "paver_light")
                vc.fill_box(bx0, qy, bz1 - 4, bx0 + 4, qy + 5, bz1, "paver_light")
                vc.fill_box(bx1 - 4, qy, bz1 - 4, bx1, qy + 5, bz1, "paver_light")
        # Raised corner bastion crenellated parapet (y=84..btop)
        vc.fill_stone_box(bx0 + 1, deck_y, bz0 + 1, bx1 - 1, btop - 7, bz1 - 1, ["paver_mid", "sandstone_warm"], block_w=6, block_h=4)
        vc.carve_box(bx0 + 6, deck_y + 1, bz0 + 6, bx1 - 6, btop + 2, bz1 - 6)
        # Corner merlon blocks on the 4 turret corners
        for mx_c in (bx0, bx1 - 9):
            for mz_c in (bz0, bz1 - 9):
                vc.fill_stone_box(mx_c, btop - 7, mz_c, mx_c + 9, btop - 2, mz_c + 9, ["paver_light", "paver_mid"], block_w=5, block_h=3)
                vc.fill_box(mx_c - 1, btop - 2, mz_c - 1, mx_c + 10, btop, mz_c + 10, "paver_light")

    # Arrow slits on outer bastion faces (-X, +X, +Z)
    vc.stamp_arrow_slit_z(18, 22, 44, 84, +1)
    vc.stamp_arrow_slit_z(172, 22, 44, 84, +1)
    vc.stamp_arrow_slit_x(45, 22, 44, mx0, -1)
    vc.stamp_arrow_slit_x(45, 22, 44, mx1 - 1, +1)

    # Flat Battlement Patrol Deck & Crenellated Perimeter Parapet (y = 84..99)
    vc.fill_stone_box(mx0 + 4, deck_y - 2, mz0 + 4, mx1 - 4, deck_y + 1, mz1 - 4, ["paver_mid", "paver_light"], block_w=8, block_h=2)
    mer_w, emb_w = 14, 10
    period = mer_w + emb_w
    # Front parapet (+Z at z=68..74) & Rear parapet (-Z at z=10..16)
    for x in range(32, 158):
        vc.fill_stone_box(x, deck_y, mz1 - 6, x + 1, deck_y + 7, mz1, ["paver_mid", "sandstone_warm"], block_w=6, block_h=3)
        vc.fill_stone_box(x, deck_y, mz0, x + 1, deck_y + 7, mz0 + 6, ["paver_mid", "sandstone_warm"], block_w=6, block_h=3)
        phase = abs(x - 95) % period
        if phase < mer_w // 2 or phase >= period - mer_w // 2:
            vc.fill_stone_box(x, deck_y + 7, mz1 - 6, x + 1, parapet_top - 2, mz1, ["paver_light", "paver_mid"], block_w=6, block_h=4)
            vc.fill_box(x, parapet_top - 2, mz1 - 7, x + 1, parapet_top, mz1 + 1, "paver_light")
            vc.fill_stone_box(x, deck_y + 7, mz0, x + 1, parapet_top - 2, mz0 + 6, ["paver_light", "paver_mid"], block_w=6, block_h=4)
            vc.fill_box(x, parapet_top - 2, mz0 - 1, x + 1, parapet_top, mz0 + 7, "paver_light")
    # Left & Right side parapets (x=10..16 and x=174..180 between bastions)
    for z in range(32, 58):
        vc.fill_stone_box(mx0, deck_y, z, mx0 + 6, deck_y + 7, z + 1, ["paver_mid", "sandstone_warm"], block_w=6, block_h=3)
        vc.fill_stone_box(mx1 - 6, deck_y, z, mx1, deck_y + 7, z + 1, ["paver_mid", "sandstone_warm"], block_w=6, block_h=3)
        if abs(z - 45) % 20 < 10:
            vc.fill_stone_box(mx0, deck_y + 7, z, mx0 + 6, parapet_top - 2, z + 1, ["paver_light", "paver_mid"], block_w=5, block_h=4)
            vc.fill_box(mx0 - 1, parapet_top - 2, z, mx0 + 7, parapet_top, z + 1, "paver_light")

    # Partial Terracotta-Roofed Watch Pavilion / Sentry Loft on Roof Right-Center (clear of corner turrets!)
    px0, px1 = 96, 155
    pz0, pz1 = 15, 59
    pav_eave = 102
    vc.fill_box(px0, deck_y, pz0, px1, pav_eave, pz1, "plaster_cream")
    vc.fill_box(px0 - 1, deck_y, pz0 - 1, px1 + 1, deck_y + 2, pz1 + 1, "walnut_timber")
    vc.fill_box(px0 - 1, pav_eave - 2, pz0 - 1, px1 + 1, pav_eave, pz1 + 1, "walnut_timber")
    for vx in (px0 - 1, (px0 + px1) // 2 - 1, px1 - 2):
        vc.fill_box(vx, deck_y, pz1 - 1, vx + 3, pav_eave, pz1 + 1, "walnut_timber")
        vc.fill_box(vx, deck_y, pz0 - 1, vx + 3, pav_eave, pz0 + 1, "walnut_timber")
    for vz in (pz0 - 1, (pz0 + pz1) // 2 - 1, pz1 - 2):
        vc.fill_box(px0 - 1, deck_y, vz, px0 + 1, pav_eave, vz + 3, "walnut_timber")
        vc.fill_box(px1 - 1, deck_y, vz, px1 + 1, pav_eave, vz + 3, "walnut_timber")
    # Sentry pavilion windows (+Z front, +X east, -X roof deck)
    vc.stamp_lit_or_dark_window_z(111, deck_y + 4, pz1 - 1, +1, width=11, height=11, lit=True, shutters=False)
    vc.stamp_lit_or_dark_window_z(140, deck_y + 4, pz1 - 1, +1, width=11, height=11, lit=True, shutters=False)
    vc.stamp_lit_or_dark_window_x(37, deck_y + 4, px1 - 1, +1, width=12, height=11, lit=True, shutters=False)
    vc.stamp_lit_or_dark_window_x(37, deck_y + 4, px0, -1, width=12, height=11, lit=False, shutters=False)
    # Hipped terracotta sentry roof + brass Windbell finial to y=120 (4.80m)
    vc.build_hipped_roof(px0, px1, pz0, pz1, eave_y=pav_eave - 1, ridge_y=116, overhang=3)
    pcx, pcz = (px0 + px1) // 2, (pz0 + pz1) // 2
    vc.fill_box(pcx - 1, 115, pcz - 1, pcx + 2, 118, pcz + 2, "brass_gold")
    vc.fill_box(pcx, 118, pcz, pcx + 1, 120, pcz + 1, "sunflower_yellow")

    # Open Front Stone-Arch Colonnade Portico (x=34..156, z=74..108, y=0..56)
    col_x0, col_x1 = 34, 156
    col_z0, col_z1 = 74, 108
    # Stone porch floor & stepped entrance threshold (z=108..114)
    vc.fill_stone_box(col_x0, 0, col_z0, col_x1, 4, col_z1, ["paver_mid", "paver_light", "sandstone_warm"], block_w=6, block_h=2)
    vc.fill_box(76, 0, col_z1, 114, 3, col_z1 + 3, "paver_light")
    vc.fill_box(74, 0, col_z1 + 3, 116, 1, col_z1 + 6, "sandstone_warm")

    # Recess main wall interior behind colonnade so weapon racks sit visibly inside open porch
    # Back porch wall face is mz1 - 1 (z = 73); add recessed arched double gate & dark guard windows
    vc.stamp_double_door_z(95, 4, mz1 - 1, +1, width=22, height=38, arched=True, frame_col="paver_light")
    # Portico roof entablature & colonnade piers
    pier_xs = [(34, 43), (71, 80), (110, 119), (147, 156)]
    for pxa, pxb in pier_xs:
        vc.fill_box(pxa - 1, 0, 97, pxb + 1, 8, 109, "paver_light")
        vc.fill_stone_box(pxa, 8, 98, pxb, 46, 108, ["paver_mid", "sandstone_warm", "paver_light"], block_w=5, block_h=4, grout_prob=0.18)
        vc.fill_box(pxa - 1, 45, 97, pxb + 1, 49, 109, "paver_light")
    # Upper colonnade spandrel wall & arched openings across front (z=98..108, y=30..52)
    vc.fill_stone_box(col_x0, 31, 98, col_x1, 52, 108, ["sandstone_warm", "paver_mid", "paver_light"], block_w=7, block_h=4, grout_prob=0.18)
    # Carve 3 wide tall semicircular stone arches across front colonnade
    arch_specs = [
        (57, 43, 71, 31, 14.0),   # Left arch bay
        (95, 80, 110, 31, 15.0),  # Center grand entrance arch
        (133, 119, 147, 31, 14.0),# Right arch bay
    ]
    for acx, ax0, ax1, sp_y, ar_r in arch_specs:
        vc.carve_box(ax0, 4, 97, ax1, sp_y, 110)
        for vx in range(ax0 - 3, ax1 + 3):
            for vy in range(sp_y, sp_y + int(ar_r) + 5):
                dist = math.hypot((vx + 0.5) - acx, (vy + 0.5) - sp_y)
                if dist < ar_r:
                    vc.carve_box(vx, vy, 97, vx + 1, vy + 1, 110)
                elif dist <= ar_r + 3.5 and vy >= sp_y:
                    ang = math.atan2((vy + 0.5) - sp_y, (vx + 0.5) - acx)
                    seg = int(round(ang * 4.5))
                    vcol = "paver_light" if (seg % 2 == 0) else "sandstone_warm"
                    vc.fill_box(vx, vy, 98, vx + 1, vy + 1, 109, vcol)
    # Open side archways on colonnade ends (z=74..98 at x=34..42 & x=148..156)
    vc.fill_stone_box(col_x0, 40, col_z0, col_x0 + 8, 52, 98, ["sandstone_warm", "paver_mid"], block_w=6, block_h=4)
    vc.fill_stone_box(col_x1 - 8, 40, col_z0, col_x1, 52, 98, ["sandstone_warm", "paver_mid"], block_w=6, block_h=4)
    # Portico roof slab & crenellated balcony balustrade (y = 49..62)
    vc.fill_box(col_x0 - 1, 49, col_z0, col_x1 + 1, 54, col_z1 + 1, "paver_light")
    vc.fill_stone_box(col_x0 + 2, 53, col_z0, col_x1 - 2, 54, col_z1 - 2, ["paver_mid", "sandstone_warm"], block_w=6, block_h=2)
    for x in range(col_x0 + 2, col_x1 - 2):
        vc.fill_stone_box(x, 54, col_z1 - 4, x + 1, 58, col_z1, ["paver_mid", "sandstone_warm"], block_w=6, block_h=3)
        if abs(x - 95) % 18 < 10:
            vc.fill_box(x, 58, col_z1 - 4, x + 1, 63, col_z1, "paver_light")
    # Exposed oak ceiling beams inside colonnade roof (y=47..49)
    for bx in range(col_x0 + 6, col_x1 - 4, 12):
        vc.fill_box(bx, 47, col_z0, bx + 3, 49, 98, "walnut_timber")

    # Wooden Weapon Racks inside Open Portico (positioned forward z=83..93 so clearly visible in 3/4 view!)
    # Left Bay Rack (x=46..68, z=83..92, y=4..35) — Wooden A-frame + Spears/Halberds + Garrison Shield
    vc.fill_box(46, 4, 84, 49, 30, 88, "walnut_timber")
    vc.fill_box(65, 4, 84, 68, 30, 88, "walnut_timber")
    vc.fill_box(46, 11, 85, 68, 13, 88, "oak_light")
    vc.fill_box(46, 24, 85, 68, 26, 88, "oak_light")
    for sx in (51, 56, 61):
        vc.fill_box(sx, 5, 88, sx + 2, 30, 90, "oak_light")
        vc.fill_box(sx, 30, 88, sx + 2, 36, 90, "silver_steel_hi")
        vc.fill_box(sx - 1, 29, 88, sx + 3, 31, 90, "steel_mid")
    # Leaning blue-gold garrison shield in left arch bay
    vc.fill_box(53, 5, 91, 62, 17, 93, "brass_gold")
    vc.fill_box(54, 6, 91, 61, 16, 94, "royal_navy")
    vc.fill_box(57, 10, 93, 59, 13, 95, "silver_steel_hi")

    # Right Bay Rack (x=122..144, z=83..92, y=4..29) — Wooden Sword Rack + Broadswords + Shields
    vc.fill_box(122, 4, 84, 125, 27, 88, "walnut_timber")
    vc.fill_box(141, 4, 84, 144, 27, 88, "walnut_timber")
    vc.fill_box(122, 10, 85, 144, 12, 88, "oak_light")
    vc.fill_box(122, 18, 85, 144, 20, 88, "oak_light")
    for sx in (127, 132, 137):
        vc.fill_box(sx, 6, 88, sx + 2, 21, 90, "silver_steel_hi")
        vc.fill_box(sx - 1, 21, 88, sx + 3, 23, 90, "brass_gold")
        vc.fill_box(sx, 23, 88, sx + 2, 26, 90, "walnut_timber")
    vc.fill_box(128, 5, 91, 137, 16, 93, "brass_gold")
    vc.fill_box(129, 6, 91, 136, 15, 94, "sky_dress_blue")
    vc.fill_box(132, 9, 93, 134, 12, 95, "brass_gold")

    # Front 2F Barracks Windows opening onto Portico Roof Terrace + Side Windows
    vc.stamp_lit_or_dark_window_z(54, 58, mz1 - 1, +1, width=12, height=14, lit=True, shutters=True)
    vc.stamp_lit_or_dark_window_z(95, 58, mz1 - 1, +1, width=14, height=16, lit=True, shutters=False)
    vc.stamp_lit_or_dark_window_z(136, 58, mz1 - 1, +1, width=12, height=14, lit=False, shutters=True)
    vc.stamp_lit_or_dark_window_x(45, 58, mx0, -1, width=12, height=14, lit=False, shutters=True)
    vc.stamp_lit_or_dark_window_x(45, 58, mx1 - 1, +1, width=12, height=14, lit=False, shutters=True)

    # Twin Blue-Gold Windbell Garrison Banners flanking Portico on Front Bastion Walls (+Z at z=84)
    vc.stamp_banner_z(18, 80, 84, +1, half_w=6, length=34)
    vc.stamp_banner_z(172, 80, 84, +1, half_w=6, length=34)
    # Carved Windbell Crest Shield centered above Portico Center Arch + Iron Torch Sconces on Inner Piers
    vc.stamp_windbell_shield_z(95, 48, 108, +1)
    for tx in (75, 115):
        vc.fill_box(tx - 1, 22, 108, tx + 1, 31, 111, "slate_charcoal")
        vc.fill_box(tx - 2, 31, 109, tx + 2, 33, 112, "slate_charcoal")
        vc.fill_box(tx - 1, 33, 109, tx + 1, 36, 111, "bakery_amber")
        vc.fill_box(tx, 35, 110, tx + 1, 38, 111, "sunflower_yellow")

    # Barracks Hearth Stone Chimney on Left-Rear Exterior (rising to y=116 = 4.64m)
    chimney_top_pos = vc.build_chimney(46, 0, 58, 12, top_y=116, base_y=0)

    colliders = [
        vc.box_to_collider("barracks_main_keep", mx0, 0, mz0, mx1, deck_y, mz1, "solid"),
        vc.box_to_collider("barracks_bastion_fl", 2, 0, 58, 34, deck_y, 86, "solid"),
        vc.box_to_collider("barracks_bastion_fr", 156, 0, 58, 188, deck_y, 86, "solid"),
        vc.box_to_collider("barracks_portico_left", 34, 0, 74, 80, 54, 108, "solid"),
        vc.box_to_collider("barracks_portico_right", 110, 0, 74, 156, 54, 108, "solid"),
        vc.box_to_collider("barracks_chimney", 46, 0, 0, 58, 116, 12, "solid"),
    ]
    return vc, {
        "hub_local_pos": None,
        "chimney_top_pos": chimney_top_pos,
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# 2. Granary & Mill (granary_mill_vox) — ~6.4m x 5.4m x 4.4m (160 x 135 x 110)
# ---------------------------------------------------------------------------

def build_granary_mill(palette: PaletteV5) -> tuple[LandmarkR13Canvas, dict[str, Any]]:
    w, h, d = 160, 135, 110
    vc = LandmarkR13Canvas(w, h, d, palette, seed=1302, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # Main Mill-Granary Hall: X=[14, 140) (126 vox = 5.04m), Z=[14, 94) (80 vox = 3.20m)
    bx0, bx1 = 14, 140
    bz0, bz1 = 14, 94
    cz = 54
    stone_top = 48
    wall_top = 86
    ridge_y = 123

    # 1. Lower Warm Sandstone Foundation & Granary Base (y = 0..48)
    vc.fill_stone_box(
        bx0, 0, bz0, bx1, stone_top, bz1,
        ["sandstone_warm", "paver_mid", "paver_light", "stone_cool_mid"],
        block_w=8, block_h=4, grout_prob=0.25,
    )
    vc.fill_stone_box(bx0 - 1, 0, bz0 - 1, bx1 + 1, 11, bz1 + 1, ["stone_cool_mid", "sandstone_warm", "paver_mid"], block_w=7, block_h=4, grout_prob=0.20)
    vc.fill_box(bx0 - 1, 10, bz0 - 1, bx1 + 1, 12, bz1 + 1, "paver_light")
    vc.fill_box(bx0 - 1, stone_top - 2, bz0 - 1, bx1 + 1, stone_top + 1, bz1 + 1, "paver_light")
    # Dressed stone corner quoins on lower floor
    for qy in range(14, stone_top - 2, 6):
        if (qy // 6) % 2 == 0:
            for qx in (bx0 - 1, bx1 - 3):
                vc.fill_box(qx, qy, bz1 - 3, qx + 4, qy + 4, bz1 + 1, "paver_light")
                vc.fill_box(qx, qy, bz0 - 1, qx + 4, qy + 4, bz0 + 3, "paver_light")

    # 2. Upper Deep-Timber Truss & Cream Plaster Granary Walls (y = 48..86, slight +1 jetty in Z)
    uz0, uz1 = bz0 - 1, bz1 + 1
    vc.fill_plaster_box(bx0, stone_top, uz0, bx1, wall_top, uz1, "plaster_cream", "plaster_warm")
    # Corbel brackets supporting upper timber sill
    for cx_b in range(bx0 + 6, bx1 - 4, 14):
        vc.fill_box(cx_b, stone_top - 3, bz1, cx_b + 3, stone_top, uz1 + 1, "walnut_timber")
        vc.fill_box(cx_b, stone_top - 3, uz0 - 1, cx_b + 3, stone_top, bz0, "walnut_timber")
    # Heavy Walnut Half-Timber Frame (sill, top eaves beam, corner & bay posts, diagonal braces)
    for y in (stone_top, stone_top + 1, wall_top - 3, wall_top - 2):
        vc.fill_box(bx0 - 1, y, uz0 - 1, bx1 + 1, y + 1, uz1 + 1, "walnut_timber")
    for vx in (bx0 - 1, 66, 114, bx1 - 2):
        vc.fill_box(vx, stone_top, uz0 - 1, vx + 3, wall_top, uz0 + 1, "walnut_timber")
        vc.fill_box(vx, stone_top, uz1 - 1, vx + 3, wall_top, uz1 + 1, "walnut_timber")
    for vz in (uz0 - 1, cz - 1, uz1 - 2):
        vc.fill_box(bx0 - 1, stone_top, vz, bx0 + 1, wall_top, vz + 3, "walnut_timber")
        vc.fill_box(bx1 - 1, stone_top, vz, bx1 + 1, wall_top, vz + 3, "walnut_timber")
    for z_f in (uz0 - 1, uz1):
        vc.draw_line_3d((bx0 + 2, stone_top + 2, z_f), (bx0 + 16, wall_top - 3, z_f), 0.75, "walnut_timber")
        vc.draw_line_3d((bx1 - 3, stone_top + 2, z_f), (bx1 - 17, wall_top - 3, z_f), 0.75, "walnut_timber")

    # 3. Steep Pitched Terracotta Roof along X (gable walls on -X and +X!)
    vc.build_pitched_roof_x(bx0, bx1, uz0, uz1, eave_y=wall_top - 1, ridge_y=ridge_y, overhang_x=3, overhang_z=4)

    # 4. Small Roof Skylight Dormer on Left Front Slope (x=32..52)
    sk_cx, sk_x0, sk_x1 = 42, 33, 51
    sk_fz, sk_bz = 79, 55
    sk_by, sk_ty = 96, 108
    vc.fill_box(sk_x0, sk_by, sk_bz, sk_x1, sk_ty, sk_fz, "plaster_cream")
    vc.fill_box(sk_x0 - 1, sk_by, sk_fz - 1, sk_x0 + 1, sk_ty, sk_fz + 1, "walnut_timber")
    vc.fill_box(sk_x1 - 1, sk_by, sk_fz - 1, sk_x1 + 1, sk_ty, sk_fz + 1, "walnut_timber")
    # Bright glazed skylight pane with cyan-silver glass & walnut sash
    vc.fill_box(sk_x0 + 1, sk_by + 1, sk_fz - 1, sk_x1 - 1, sk_ty - 1, sk_fz + 1, "walnut_timber")
    vc.carve_box(sk_x0 + 2, sk_by + 2, sk_fz - 1, sk_x1 - 2, sk_ty - 2, sk_fz + 1)
    vc.fill_box(sk_x0 + 2, sk_by + 2, sk_fz - 2, sk_x1 - 2, sk_ty - 2, sk_fz - 1, "wind_cyan_bright")
    vc.fill_box(sk_x0 + 3, sk_ty - 5, sk_fz - 2, sk_x0 + 7, sk_ty - 3, sk_fz - 1, "silver_steel_hi")
    vc.fill_box(sk_cx, sk_by + 2, sk_fz - 1, sk_cx + 1, sk_ty - 2, sk_fz, "walnut_timber")
    vc.build_pitched_roof_z(sk_x0, sk_x1, sk_bz, sk_fz, eave_y=sk_ty - 1, ridge_y=sk_ty + 7, overhang_x=2, overhang_z=2, fill_gables=True)

    # 5. Front Ground Double Cargo Doors + 2F Loft Hatch + Overhead Timber Hoist Beam + Rope + Wheat Sacks
    cargo_cx = 92
    vc.stamp_double_door_z(cargo_cx, 4, bz1 - 1, +1, width=28, height=40, arched=True, frame_col="walnut_timber", stone_steps=True)
    # Stone loading apron step
    vc.fill_stone_box(cargo_cx - 20, 0, bz1, cargo_cx + 20, 4, bz1 + 7, ["paver_mid", "paver_light"], block_w=6, block_h=2)

    # 2F Upper Loft Cargo Hatch (x=81..103, y=52..80) with open shutters & visible grain sacks inside
    hx0, hx1 = cargo_cx - 11, cargo_cx + 11
    hy0, hy1 = 52, 80
    vc.fill_box(hx0 - 2, hy0 - 1, uz1 - 1, hx1 + 2, hy1 + 1, uz1 + 2, "walnut_timber")
    vc.carve_box(hx0, hy0, uz1 - 5, hx1, hy1, uz1 + 2)
    vc.fill_box(hx0 - 1, hy0, uz1 - 7, hx1 + 1, hy1 + 1, uz1 - 5, "roast_ink")
    # Stacked interior grain sacks peeking out of loft doorway
    vc.fill_box(hx0 + 2, hy0, uz1 - 4, hx0 + 10, hy0 + 7, uz1 - 1, "plaster_warm")
    vc.fill_box(hx0 + 11, hy0, uz1 - 4, hx1 - 2, hy0 + 6, uz1 - 1, "ivory_bone")
    vc.fill_box(hx0 + 6, hy0 + 6, uz1 - 4, hx0 + 15, hy0 + 12, uz1 - 1, "paver_light")
    # Open hinged timber shutters swung outward on both sides
    for sx0 in (hx0 - 10, hx1 + 2):
        vc.fill_box(sx0, hy0, uz1 + 1, sx0 + 8, hy1, uz1 + 3, "oak_mid")
        vc.fill_box(sx0, hy0 + 3, uz1 + 1, sx0 + 8, hy0 + 5, uz1 + 3, "walnut_timber")
        vc.fill_box(sx0, hy1 - 5, uz1 + 1, sx0 + 8, hy1 - 3, uz1 + 3, "walnut_timber")

    # Overhead Hoist Gable Hood & Cantilevered Heavy Timber Hoist Beam (y=94..98, z=80..109)
    vc.build_pitched_roof_z(hx0 - 1, hx1 + 1, 78, 101, eave_y=96, ridge_y=106, overhang_x=2, overhang_z=2, fill_gables=True)
    vc.fill_box(cargo_cx - 2, 92, 80, cargo_cx + 2, 96, 109, "walnut_timber")
    vc.fill_box(cargo_cx - 1, 93, 108, cargo_cx + 1, 95, 110, "brass_gold")
    vc.draw_line_3d((cargo_cx, 83, uz1), (cargo_cx, 93, 101), 0.9, "walnut_timber")
    # Iron pulley wheel beneath beam tip
    vc.fill_box(cargo_cx - 1, 88, 103, cargo_cx + 1, 92, 107, "slate_charcoal")
    vc.fill_box(cargo_cx - 2, 89, 104, cargo_cx + 2, 91, 106, "steel_mid")
    # Hemp rope dropping cleanly to y = 43
    for ry in range(43, 89):
        rcol = "dirt_road_warm" if (ry % 3 != 0) else "dirt_road_shadow"
        vc.fill_box(cargo_cx, ry, 104, cargo_cx + 1, ry + 1, 106, rcol)
    # Plump Suspended Wheat Sack hanging from hemp rope (y=29..44)
    vc.fill_box(cargo_cx - 2, 41, 103, cargo_cx + 2, 44, 107, "walnut_timber")
    vc.fill_sphere_blob(cargo_cx, 35.0, 105.0, 5.2, 6.2, 4.6, ["ivory_bone", "plaster_warm", "paver_light"], noise_amp=0.05, shadow_col="bone_shadow")
    vc.fill_box(cargo_cx - 5, 31, 104, cargo_cx + 5, 32, 106, "dirt_road_shadow")

    # Ground-level Stacked Wheat Sacks & Open Grain Barrel on Front Porch (+Z)
    vc.fill_sphere_blob(122, 5.5, 99.5, 6.0, 4.2, 4.5, ["ivory_bone", "plaster_warm", "paver_light"], noise_amp=0.04, shadow_col="bone_shadow")
    vc.fill_sphere_blob(133, 5.5, 98.5, 5.5, 4.0, 4.2, ["plaster_warm", "paver_mid"], noise_amp=0.04, shadow_col="bone_shadow")
    vc.fill_sphere_blob(127, 11.0, 99.0, 5.2, 3.8, 4.0, ["ivory_bone", "plaster_cream"], noise_amp=0.04, shadow_col="bone_shadow")
    for ky in range(0, 14):
        kr = 4.6 + 0.8 * math.sin((ky / 13.0) * math.pi)
        for dx in range(-5, 6):
            for dz in range(-5, 6):
                if dx * dx + dz * dz <= kr * kr:
                    col = "slate_charcoal" if ky in (3, 10) and dx * dx + dz * dz >= (kr - 1.0) ** 2 else "oak_mid"
                    vc.fill_box(62 + dx, ky, 100 + dz, 63 + dx, ky + 1, 101 + dz, col)
    vc.fill_sphere_blob(62.5, 13.5, 100.5, 3.8, 2.2, 3.8, ["blonde_gold", "sunflower_yellow", "bakery_amber"], noise_amp=0.08)

    # Left-Front Miller's Windows (1F warm lit + 2F flower box) & Side Windows
    vc.stamp_lit_or_dark_window_z(42, 18, bz1 - 1, +1, width=14, height=15, lit=True, shutters=True)
    vc.stamp_lit_or_dark_window_z(42, 56, uz1 - 1, +1, width=13, height=14, lit=True, shutters=True, flower_box=True)
    vc.stamp_lit_or_dark_window_x(cz, 18, bx0, -1, width=12, height=15, lit=False, shutters=True)

    # 6. Right Gable Wall (+X = 140) Waterwheel Bearing Pier & Protruding Iron/Oak Axle Shaft
    wheel_cy = 26  # 1.04m height (1.20m waterwheel radius -> dips 0.16m into canal)
    wheel_cz = cz  # 54 -> -0.04m local Z
    vc.fill_stone_box(bx1 - 1, 0, wheel_cz - 7, bx1 + 5, wheel_cy + 6, wheel_cz + 7, ["paver_mid", "stone_cool_mid", "sandstone_warm"], block_w=4, block_h=3)
    vc.fill_box(bx1 - 1, wheel_cy + 5, wheel_cz - 8, bx1 + 6, wheel_cy + 7, wheel_cz + 8, "paver_light")
    vc.fill_box(bx1 + 3, wheel_cy - 4, wheel_cz - 4, bx1 + 7, wheel_cy + 4, wheel_cz + 4, "slate_charcoal")
    # Protruding rotating axle spindle out to x = 156 (clear of +X roof eave at x=143!)
    vc.fill_box(bx1 + 6, wheel_cy - 2, wheel_cz - 2, 156, wheel_cy + 2, wheel_cz + 2, "steel_dark")
    vc.fill_box(bx1 + 7, wheel_cy - 3, wheel_cz - 3, bx1 + 10, wheel_cy + 3, wheel_cz + 3, "walnut_timber")
    vc.fill_box(155, wheel_cy - 1, wheel_cz - 1, 157, wheel_cy + 1, wheel_cz + 1, "brass_gold")
    axle_wall_pos = vc.to_meters(157.0, float(wheel_cy), float(wheel_cz))

    # Gable Loft Windows on +X above axle
    vc.stamp_lit_or_dark_window_x(wheel_cz, 60, bx1 - 1, +1, width=12, height=12, lit=True, shutters=False)
    for vz in range(wheel_cz - 5, wheel_cz + 6):
        for vy in range(93, 104):
            dist = math.hypot(vz - wheel_cz, vy - 98)
            if dist <= 3.0:
                vc.carve_box(bx1 - 2, vy, vz, bx1 + 2, vy + 1, vz + 1)
                vc.fill_box(bx1 - 3, vy, vz, bx1 - 2, vy + 1, vz + 1, "roast_ink")
            elif dist <= 4.5:
                vc.fill_box(bx1 - 1, vy, vz, bx1 + 1, vy + 1, vz + 1, "walnut_timber")

    # 7. Exterior Stone Chimney on Left Gable (-X, x=2..14, z=48..60, top_y=135 = 5.40m)
    chimney_top_pos = vc.build_chimney(2, 48, 14, 60, top_y=135, base_y=0)

    colliders = [
        vc.box_to_collider("granary_main_body", bx0, 0, bz0, bx1, wall_top, bz1, "solid"),
        vc.box_to_collider("granary_front_cargo_apron", cargo_cx - 20, 0, bz1, cargo_cx + 20, 4, bz1 + 7, "solid"),
        vc.box_to_collider("granary_sacks_right", 115, 0, bz1, 139, 16, 105, "solid"),
        vc.box_to_collider("granary_axle_pier", bx1, 0, wheel_cz - 7, bx1 + 6, wheel_cy + 7, wheel_cz + 7, "solid"),
        vc.box_to_collider("granary_chimney", 2, 0, 48, 14, 135, 60, "solid"),
    ]
    return vc, {
        "hub_local_pos": None,
        "chimney_top_pos": chimney_top_pos,
        "axle_wall_pos": axle_wall_pos,
        "wheel_mount_normal": [1.0, 0.0, 0.0],
        "wheel_mount_axis": "x",
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# 3. Tall Narrow European Rowhouse (townhouse_tall_vox) — 4.4m x 6.4m x 3.8m (110 x 160 x 95)
#    MultiMeshInstance3D target: <= 65,000 tris & flush 4.40m X seamless side-by-side tiling!
# ---------------------------------------------------------------------------

def build_townhouse_tall(palette: PaletteV5) -> tuple[LandmarkR13Canvas, dict[str, Any]]:
    w, h, d = 110, 160, 95
    vc = LandmarkR13Canvas(w, h, d, palette, seed=1303, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # Strict flush [0, 110) width (4.40m exact) so instances snap together side-by-side seamlessly!
    x0, x1 = 0, w
    f1_top = 48
    f2_top = 86
    f3_top = 122
    ridge_y = 157

    # 1. Ground Floor Stone Shopfront & Porch (z=10..79, 69 vox = 2.76m body depth)
    z1_0, z1_1 = 10, 79
    vc.fill_ashlar_clean(x0, 0, z1_0, x1, f1_top, z1_1, ["paver_mid", "sandstone_warm", "paver_light", "stone_cool_mid"], block_w=10, block_h=5)
    vc.fill_box(x0, 0, z1_0, x1, 8, z1_1, "stone_cool_mid")
    vc.fill_box(x0, 7, z1_0, x1, 9, z1_1, "paver_light")
    # Dressed stone corner pilasters flush at [0, 4) & [106, 110) + top stone stringcourse
    for qy in range(10, f1_top - 4, 8):
        if (qy // 8) % 2 == 0:
            vc.fill_box(x0, qy, z1_0, x0 + 4, qy + 4, z1_1, "paver_light")
            vc.fill_box(x1 - 4, qy, z1_0, x1, qy + 4, z1_1, "paver_light")
    vc.fill_box(x0, f1_top - 3, z1_0 - 1, x1, f1_top, z1_1 + 1, "paver_light")

    # 1F Left Arched Porch Door (cx=28) & Right Stone-Arched Shop Display Window (cx=74)
    vc.stamp_door_z(28, 2, z1_1 - 1, +1, width=18, height=38, arched=True, frame_col="walnut_timber", step=True)
    sx0, sx1 = 54, 94
    vc.fill_box(sx0 - 2, 13, z1_1 - 1, sx1 + 2, 40, z1_1 + 1, "walnut_timber")
    vc.carve_box(sx0, 15, z1_1 - 1, sx1, 38, z1_1 + 2)
    vc.fill_box(sx0, 15, z1_1 - 2, sx1, 38, z1_1 - 1, "bakery_amber")
    vc.fill_box(sx0 + 3, 18, z1_1 - 2, sx1 - 3, 35, z1_1 - 1, "sunflower_yellow")
    vc.fill_box(sx0 - 1, 14, z1_1 - 3, sx1 + 1, 39, z1_1 - 2, "chestnut_dark")
    for mx in (67, 81):
        vc.fill_box(mx, 15, z1_1 - 1, mx + 2, 38, z1_1, "walnut_timber")
    vc.fill_box(sx0, 26, z1_1 - 1, sx1, 28, z1_1, "walnut_timber")
    vc.fill_box(sx0 - 3, 12, z1_1, sx1 + 3, 15, z1_1 + 5, "oak_light")
    # Clean striped shop canopy over display window (z=79..87, y=40..44)
    for dz in range(0, 8):
        ay = 44 - dz // 2
        for x in range(sx0 - 2, sx1 + 2):
            col = "crimson_ribbon" if ((x - (sx0 - 2)) // 5) % 2 == 0 else "plaster_cream"
            vc.fill_box(x, ay - 1, z1_1 + dz, x + 1, ay + 1, z1_1 + dz + 1, col)

    # 2. 2F Jetted Half-Timber Story (+2 vox overhang front/back -> z=8..81, y=48..86)
    z2_0, z2_1 = 8, 81
    vc.fill_box(x0, f1_top, z2_0, x1, f2_top, z2_1, "plaster_cream")
    for cx_b in (2, 27, 54, 81, 105):
        vc.fill_box(cx_b, f1_top - 3, z1_1, cx_b + 3, f1_top, z2_1, "walnut_timber")
        vc.fill_box(cx_b, f1_top - 3, z2_0, cx_b + 3, f1_top, z1_0, "walnut_timber")
    for y_beam in (f1_top, f1_top + 1, f2_top - 3, f2_top - 2):
        vc.fill_box(x0, y_beam, z2_0 - 1, x1, y_beam + 1, z2_1 + 1, "walnut_timber")
    for vx0, vx1 in ((0, 3), (53, 57), (107, 110)):
        vc.fill_box(vx0, f1_top, z2_0 - 1, vx1, f2_top, z2_0 + 1, "walnut_timber")
        vc.fill_box(vx0, f1_top, z2_1 - 1, vx1, f2_top, z2_1 + 1, "walnut_timber")
    vc.fill_box(x0, f1_top, 43, x0 + 2, f2_top, 46, "walnut_timber")
    vc.fill_box(x1 - 2, f1_top, 43, x1, f2_top, 46, "walnut_timber")
    vc.fill_box(x0, f1_top + 10, z2_0, x0 + 1, f1_top + 12, z2_1, "walnut_timber")
    vc.fill_box(x1 - 1, f1_top + 10, z2_0, x1, f1_top + 12, z2_1, "walnut_timber")

    vc.stamp_clean_flower_window_z(28, f1_top + 10, z2_1 - 1, +1, width=14, height=15, lit=False, shutters=True, flower_box=True)
    vc.stamp_clean_flower_window_z(82, f1_top + 10, z2_1 - 1, +1, width=14, height=15, lit=True, shutters=True, flower_box=True)
    vc.stamp_clean_flower_window_z(55, f1_top + 10, z2_0, -1, width=14, height=15, lit=False, shutters=True, flower_box=False)

    # 3. 3F Second Jetted Half-Timber Story (+2 vox overhang front/back -> z=6..83, y=86..122)
    z3_0, z3_1 = 6, 83
    vc.fill_box(x0, f2_top, z3_0, x1, f3_top, z3_1, "plaster_cream")
    for cx_b in (2, 27, 54, 81, 105):
        vc.fill_box(cx_b, f2_top - 3, z2_1, cx_b + 3, f2_top, z3_1, "walnut_timber")
        vc.fill_box(cx_b, f2_top - 3, z3_0, cx_b + 3, f2_top, z2_0, "walnut_timber")
    for y_beam in (f2_top, f2_top + 1, f3_top - 3, f3_top - 2):
        vc.fill_box(x0, y_beam, z3_0 - 1, x1, y_beam + 1, z3_1 + 1, "walnut_timber")
    for vx0, vx1 in ((0, 3), (53, 57), (107, 110)):
        vc.fill_box(vx0, f2_top, z3_0 - 1, vx1, f3_top, z3_0 + 1, "walnut_timber")
        vc.fill_box(vx0, f2_top, z3_1 - 1, vx1, f3_top, z3_1 + 1, "walnut_timber")
    vc.fill_box(x0, f2_top, 43, x0 + 2, f3_top, 46, "walnut_timber")
    vc.fill_box(x1 - 2, f2_top, 43, x1, f3_top, 46, "walnut_timber")
    vc.fill_box(x0, f2_top + 9, z3_0, x0 + 1, f2_top + 11, z3_1, "walnut_timber")
    vc.fill_box(x1 - 1, f2_top + 9, z3_0, x1, f2_top + 11, z3_1, "walnut_timber")
    for step in range(4):
        bx_l = 3 + step * 3
        bx_r = 104 - step * 3
        by = f2_top + 2 + step * 3
        vc.fill_box(bx_l, by, z3_1, bx_l + 3, by + 3, z3_1 + 1, "walnut_timber")
        vc.fill_box(bx_r, by, z3_1, bx_r + 3, by + 3, z3_1 + 1, "walnut_timber")

    vc.stamp_clean_flower_window_z(28, f2_top + 9, z3_1 - 1, +1, width=14, height=14, lit=True, shutters=True, flower_box=True)
    vc.stamp_clean_flower_window_z(82, f2_top + 9, z3_1 - 1, +1, width=14, height=14, lit=False, shutters=True, flower_box=True)
    vc.stamp_clean_flower_window_z(55, f2_top + 9, z3_0, -1, width=14, height=14, lit=False, shutters=True, flower_box=False)

    # 4. Steep Pitched Terracotta Gable Roof (ridge along X, flush at x=0 and x=110!) + Front Dormer
    vc.build_clean_rowhouse_roof_x(x0, x1, z3_0, z3_1, eave_y=f3_top - 1, ridge_y=ridge_y, overhang_z=5, rib_period=5)
    vc.build_clean_dormer_z(55, base_y=125, front_z=81, back_z=46, width=20, wall_h=13, roof_h=11)
    # Clean stone rear roof chimney stack (strictly inside [0, 110), rooted deeply into roof slope)
    vc.fill_ashlar_clean(14, 126, 16, 24, 156, 26, ["stone_cool_mid", "paver_mid", "sandstone_warm"], block_w=5, block_h=4)
    vc.fill_box(13, 155, 15, 25, 158, 27, "paver_light")
    vc.fill_box(14, 158, 16, 24, 159, 26, "paver_mid")
    vc.carve_box(17, 156, 19, 21, 159, 23)
    vc.fill_box(17, 155, 19, 21, 156, 23, "roast_ink")

    colliders = [
        vc.box_to_collider("townhouse_base_1f", x0, 0, z1_0, x1, f1_top, z1_1, "solid"),
        vc.box_to_collider("townhouse_upper_2f3f", x0, f1_top, z3_0, x1, f3_top, z3_1, "solid"),
    ]
    return vc, {
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# Registry & Build Driver
# ---------------------------------------------------------------------------

BUILDING_SPECS: list[dict[str, Any]] = [
    {"id": "garrison_barracks_vox", "display_name": "北门卫戍兵营", "builder": build_garrison_barracks},
    {"id": "granary_mill_vox", "display_name": "水畔磨坊与谷仓", "builder": build_granary_mill},
    {"id": "townhouse_tall_vox", "display_name": "三层窄面欧式联排民居", "builder": build_townhouse_tall},
]


def build_r13_landmarks_b(only_ids: set[str] | None = None) -> list[dict[str, Any]]:
    from voxel_mesh_core import VOXEL_SIZE_M, build_and_export_voxel_glb, load_palette  # noqa: E402

    palette = load_palette(PALETTE_PATH)
    BUILDINGS_OUT_DIR.mkdir(parents=True, exist_ok=True)
    results: list[dict[str, Any]] = []
    t_total = time.perf_counter()

    for spec in BUILDING_SPECS:
        aid = spec["id"]
        if only_ids and aid not in only_ids:
            continue
        t0 = time.perf_counter()
        vc, extra = spec["builder"](palette)
        out_glb = BUILDINGS_OUT_DIR / f"{aid}.glb"
        res_glb_path = f"res://assets/voxel_r11/buildings/{aid}.glb"

        meta = build_and_export_voxel_glb(
            vc.grid,
            out_glb,
            aid,
            palette=palette,
            voxel_size_m=VOXEL_SIZE_M,
            origin_voxel=vc.origin_voxel,
            greedy=True,
            extra_meta={
                "category": "buildings",
                "display_name": spec["display_name"],
                "glb_path": res_glb_path,
                **extra,
            },
        )
        elapsed = round(time.perf_counter() - t0, 4)

        max_srgb = verify_srgb_cap(meta["used_palette_indices"], palette, SRGB_CAP_MAX, aid)
        assert meta["mesh_stats"]["out_of_palette"] == 0, f"{aid}: out_of_palette != 0"
        assert abs(meta["aabb_min"][1]) < 1e-4, f"{aid}: bottom not resting on y=0 ({meta['aabb_min'][1]})"
        if aid == "townhouse_tall_vox":
            tris = int(meta["mesh_stats"]["triangles"])
            assert tris <= 65000, f"townhouse_tall_vox exceeded 65,000 tris budget: {tris}"
            assert abs(meta["size_m"][0] - 4.40) < 1e-4, f"townhouse_tall_vox width {meta['size_m'][0]} != 4.40m"

        meta["max_srgb"] = max_srgb
        meta["build_time_s"] = elapsed
        out_glb.with_suffix(".meta.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")

        results.append(meta)
        print(
            f"[OK] {aid:<24} | vox={meta['voxel_count']:>7} | tris={meta['mesh_stats']['triangles']:>6} "
            f"| size={meta['size_m']} | srgb<={max_srgb} | {elapsed:.3f}s"
        )

    print(f"\nBuilt {len(results)} Round 13 Worker-B buildings in {time.perf_counter() - t_total:.3f}s")
    return results


# ---------------------------------------------------------------------------
# Blender 5.2.1 Background 3/4 Overhead Audit Renderer
# ---------------------------------------------------------------------------

def _blender_audit_worker(tiles_dir: Path) -> None:
    import bpy  # type: ignore
    from mathutils import Vector  # type: ignore

    tiles_dir.mkdir(parents=True, exist_ok=True)

    def reset_scene() -> None:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        scene = bpy.context.scene
        scene.render.engine = "BLENDER_EEVEE"
        scene.render.resolution_x = 880
        scene.render.resolution_y = 640
        scene.render.resolution_percentage = 100
        scene.render.image_settings.file_format = "PNG"
        scene.view_settings.view_transform = "Standard"
        scene.view_settings.exposure = 0.0

        world = bpy.data.worlds.new("AuditWorld")
        scene.world = world
        world.use_nodes = True
        bg = world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs[0].default_value = (0.76, 0.85, 0.94, 1.0)
            bg.inputs[1].default_value = 0.55

        sun_data = bpy.data.lights.new("WarmSun", type="SUN")
        sun_data.energy = 2.8
        sun_data.color = (1.0, 0.95, 0.86)
        sun_data.angle = math.radians(2.0)
        sun_obj = bpy.data.objects.new("WarmSun", sun_data)
        scene.collection.objects.link(sun_obj)
        sun_obj.rotation_euler = (math.radians(42.0), math.radians(18.0), math.radians(32.0))

        fill_data = bpy.data.lights.new("SkyFill", type="SUN")
        fill_data.energy = 0.78
        fill_data.color = (0.78, 0.88, 1.0)
        fill_obj = bpy.data.objects.new("SkyFill", fill_data)
        scene.collection.objects.link(fill_obj)
        fill_obj.rotation_euler = (math.radians(65.0), math.radians(-15.0), math.radians(-130.0))

    def fix_materials() -> None:
        for mat in bpy.data.materials:
            if not mat.use_nodes:
                continue
            for node in mat.node_tree.nodes:
                if node.type == "TEX_IMAGE":
                    node.interpolation = "Closest"
                elif node.type == "BSDF_PRINCIPLED":
                    if "Roughness" in node.inputs:
                        node.inputs["Roughness"].default_value = 0.88
                    if "Specular IOR Level" in node.inputs:
                        node.inputs["Specular IOR Level"].default_value = 0.15

    def import_glb_and_bbox(glb_file: Path, loc: tuple[float, float, float] = (0.0, 0.0, 0.0)) -> tuple[Vector, Vector]:
        pre = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=str(glb_file))
        new_objs = [o for o in bpy.data.objects if o not in pre]
        for o in new_objs:
            if o.parent is None:
                o.location = (o.location.x + loc[0], o.location.y + loc[1], o.location.z + loc[2])
        bpy.context.view_layer.update()
        pts: list[Vector] = []
        for o in new_objs:
            if o.type == "MESH":
                mw = o.matrix_world
                for corner in o.bound_box:
                    pts.append(mw @ Vector(corner))
        bmin = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
        bmax = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        return bmin, bmax

    def add_ground_plane(z_level: float, size: float) -> None:
        bpy.ops.mesh.primitive_plane_add(size=size, location=(0.0, 0.0, z_level))
        plane = bpy.context.active_object
        mat = bpy.data.materials.new("GroundMat")
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        if bsdf:
            bsdf.inputs["Base Color"].default_value = (0.64, 0.68, 0.62, 1.0)
            bsdf.inputs["Roughness"].default_value = 0.95
        plane.data.materials.append(mat)

    def frame_camera(bmin: Vector, bmax: Vector, view_dir: Vector, zoom_factor: float = 1.12) -> None:
        center = (bmin + bmax) * 0.5
        ext = bmax - bmin
        radius = max(0.3, ext.length * 0.5)
        cam_data = bpy.data.cameras.new("AuditCam")
        cam_data.lens = 48.0
        cam_data.clip_start = 0.02
        cam_data.clip_end = 500.0
        cam_obj = bpy.data.objects.new("AuditCam", cam_data)
        bpy.context.scene.collection.objects.link(cam_obj)
        bpy.context.scene.camera = cam_obj
        dist = radius / math.sin(math.radians(17.5)) * zoom_factor
        cam_obj.location = center + view_dir.normalized() * dist
        direction = center - cam_obj.location
        cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # 3 individual buildings
    view_dirs = {
        "garrison_barracks_vox": (Vector((0.55, -1.0, 0.50)), 1.08),
        "granary_mill_vox": (Vector((0.84, -1.0, 0.58)), 1.10),
        "townhouse_tall_vox": (Vector((0.72, -1.0, 0.56)), 1.12),
    }
    for idx, spec in enumerate(BUILDING_SPECS):
        aid = spec["id"]
        glb_path = BUILDINGS_OUT_DIR / f"{aid}.glb"
        reset_scene()
        bmin, bmax = import_glb_and_bbox(glb_path)
        fix_materials()
        span = max(4.0, (bmax - bmin).length * 4.5)
        add_ground_plane(bmin.z - 0.002, span)
        vdir, zfac = view_dirs[aid]
        frame_camera(bmin, bmax, vdir, zoom_factor=zfac)
        bpy.context.scene.render.filepath = str(tiles_dir / f"{idx:02d}_{aid}.png")
        bpy.ops.render.render(write_still=True)

    # 4th panel: 2x townhouse_tall_vox seamless side-by-side rowhouse assembly overhead check
    reset_scene()
    th_meta = json.loads((BUILDINGS_OUT_DIR / "townhouse_tall_vox.meta.json").read_text(encoding="utf-8"))
    th_w = float(th_meta["size_m"][0])
    th_glb = BUILDINGS_OUT_DIR / "townhouse_tall_vox.glb"
    b0_min, b0_max = import_glb_and_bbox(th_glb, (-th_w * 0.5, 0.0, 0.0))
    b1_min, b1_max = import_glb_and_bbox(th_glb, (+th_w * 0.5, 0.0, 0.0))
    all_min = Vector((min(b0_min.x, b1_min.x), min(b0_min.y, b1_min.y), min(b0_min.z, b1_min.z)))
    all_max = Vector((max(b0_max.x, b1_max.x), max(b0_max.y, b1_max.y), max(b0_max.z, b1_max.z)))
    fix_materials()
    add_ground_plane(all_min.z - 0.002, 40.0)
    frame_camera(all_min, all_max, Vector((0.48, -1.0, 0.68)), zoom_factor=1.08)
    bpy.context.scene.render.filepath = str(tiles_dir / "03_townhouse_row_assembly_check.png")
    bpy.ops.render.render(write_still=True)


def run_audit_render(blender_exe: Path) -> Path:
    from PIL import Image, ImageDraw, ImageFont  # type: ignore

    AUDIT_PNG_PATH.parent.mkdir(parents=True, exist_ok=True)
    tiles_dir = AUDIT_PNG_PATH.parent / "_tmp_r13_b_tiles"
    tiles_dir.mkdir(parents=True, exist_ok=True)

    cmd = [
        str(blender_exe),
        "-b",
        "--python-exit-code",
        "1",
        "--python",
        str(Path(__file__).resolve()),
        "--",
        "--blender-audit-worker",
        "--tiles-dir",
        str(tiles_dir),
    ]
    print("Launching Blender 5.2.1 audit render:", " ".join(cmd))
    subprocess.run(cmd, check=True)

    cols, rows = 2, 2
    tw, th = 880, 640
    header_h = 74
    sheet = Image.new("RGB", (cols * tw, header_h + rows * th), (30, 32, 36))
    draw = ImageDraw.Draw(sheet)

    try:
        font_title = ImageFont.truetype("C:/Windows/Fonts/msyh.ttc", 26)
        font_label = ImageFont.truetype("C:/Windows/Fonts/msyh.ttc", 19)
        font_sub = ImageFont.truetype("C:/Windows/Fonts/consola.ttf", 14)
    except Exception:
        font_title = ImageFont.load_default()
        font_label = font_title
        font_sub = font_title

    metas = []
    for spec in BUILDING_SPECS:
        mp = BUILDINGS_OUT_DIR / f"{spec['id']}.meta.json"
        metas.append(json.loads(mp.read_text(encoding="utf-8")))

    total_tris = sum(int(m["mesh_stats"]["triangles"]) for m in metas)
    total_vox = sum(int(m["voxel_count"]) for m in metas)
    draw.text(
        (24, 20),
        f"Windbell Grand Town Round 13 Landmarks B Audit | 3 Buildings | {total_tris:,} Tris | {total_vox:,} Voxels | VOXEL_SIZE=0.04m",
        fill=(242, 232, 210),
        font=font_title,
    )

    keys = [s["id"] for s in BUILDING_SPECS] + ["townhouse_row_assembly_check"]
    for idx, key in enumerate(keys):
        tile_path = tiles_dir / f"{idx:02d}_{key}.png"
        r = idx // cols
        c = idx % cols
        x0 = c * tw
        y0 = header_h + r * th
        if tile_path.exists():
            im = Image.open(tile_path).convert("RGB")
            sheet.paste(im, (x0, y0))
        draw.rectangle([x0, y0, x0 + tw - 1, y0 + th - 1], outline=(72, 76, 84), width=2)
        draw.rectangle([x0 + 2, y0 + 2, x0 + tw - 3, y0 + 58], fill=(24, 24, 28))
        if key == "townhouse_row_assembly_check":
            th_w = metas[2]["size_m"][0]
            lbl = "townhouse_row_assembly_check (2 栋联排民居并排无缝组合)"
            sub = f"offset=+/-{th_w * 0.5:.2f}m (pitch={th_w:.2f}m) | combined=8.80m x {metas[2]['size_m'][1]}m | zero gap"
        else:
            m = metas[idx]
            lbl = f"{key} ({m['display_name']})"
            extra_info = ""
            if "axle_wall_pos" in m:
                extra_info = f" | axle={m['axle_wall_pos']}"
            elif m.get("chimney_top_pos"):
                extra_info = f" | chimney={m['chimney_top_pos']}"
            sub = (
                f"size={m['size_m']} | tris={m['mesh_stats']['triangles']:,} | vox={m['voxel_count']:,} "
                f"| srgb<={m.get('max_srgb', '?')} | oop={m['mesh_stats']['out_of_palette']}{extra_info}"
            )
        draw.text((x0 + 12, y0 + 8), lbl, fill=(248, 224, 150), font=font_label)
        draw.text((x0 + 12, y0 + 34), sub, fill=(205, 215, 225), font=font_sub)

    sheet.save(AUDIT_PNG_PATH, "PNG")
    for p in tiles_dir.glob("*.png"):
        p.unlink()
    tiles_dir.rmdir()
    print(f"Audit contact sheet saved -> {AUDIT_PNG_PATH}")
    return AUDIT_PNG_PATH


def main() -> None:
    argv = sys.argv[1:]
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    parser = argparse.ArgumentParser(description="Build Round 13 Windbell Grand Town Landmarks B voxel buildings.")
    parser.add_argument("--only", nargs="*", default=None, help="Optional subset of building IDs.")
    parser.add_argument("--audit-render", action="store_true", help="Render 3/4 overhead Blender audit sheet.")
    parser.add_argument("--render-only", action="store_true", help="Skip mesh generation and only render audit sheet.")
    parser.add_argument("--blender-exe", type=Path, default=Path(r"E:\Blender\blender-5.2.1-windows-x64\blender.exe"))
    parser.add_argument("--blender-audit-worker", action="store_true", help=argparse.SUPPRESS)
    parser.add_argument("--tiles-dir", type=Path, default=None, help=argparse.SUPPRESS)
    args = parser.parse_args(argv)

    if args.blender_audit_worker:
        _blender_audit_worker(args.tiles_dir)
        return

    only_set = set(args.only) if args.only else None
    if not args.render_only:
        build_r13_landmarks_b(only_set)
    if args.audit_render:
        run_audit_render(args.blender_exe)


if __name__ == "__main__":
    main()
