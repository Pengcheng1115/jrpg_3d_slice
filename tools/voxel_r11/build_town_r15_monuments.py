#!/usr/bin/env python3
"""Round 15 Mondstadt-Inspired Grand Voxel Town Monuments Builder (r15-monuments).

Generates 4 monumental Windbell Hamlet landmarks at unified VOXEL_SIZE_M = 0.04m
using voxel_mesh_core.py (Greedy Meshing + 4-level Cavity AO + 56-color Palette v5),
writes companion .meta.json files, and renders a 3/4 overhead Blender 5.2.1 audit sheet.

Owned monuments (all bottom y=0, front facing +Z, single main mesh):
  1. grand_cathedral_vox     (~11.6 x 13.6 x 9.2m | 290 x 340 x 230 vox, <= 240,000 tris)
  2. windbell_monument_vox   (~ 5.2 x  8.8 x 5.2m | 130 x 220 x 130 vox, <= 110,000 tris)
  3. knights_library_hq_vox  (~10.8 x  8.0 x 6.8m | 270 x 200 x 170 vox, <= 190,000 tris)
  4. alchemy_observatory_vox (~ 6.2 x  9.6 x 6.2m | 155 x 240 x 155 vox, <= 150,000 tris)

Usage:
    python tools/voxel_r11/build_town_r15_monuments.py --audit-render
    python tools/voxel_r11/build_town_r15_monuments.py --only grand_cathedral_vox
"""

from __future__ import annotations

import argparse
import json
import math
import shutil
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

from build_town_r13_landmarks_a import LandmarkCanvas  # noqa: E402
from build_voxel_architecture import _clamp_slice, _hash_3d, verify_srgb_cap  # noqa: E402

if TYPE_CHECKING:
    from voxel_mesh_core import PaletteV5

VOXEL_SIZE_M = 0.04
BUILDINGS_OUT_DIR = PROJECT_ROOT / "godot_project" / "assets" / "voxel_r11" / "buildings"
DELIVERABLES_DIR = PROJECT_ROOT / "deliverables" / "round15_mondstadt_town"
AUDIT_PNG_PATH = DELIVERABLES_DIR / "r15_monuments_audit.png"
TMP_TILES_DIR = DELIVERABLES_DIR / "_tmp_r15_monuments"
PALETTE_PATH = TOOLS_DIR / "palette_v5.json"
SRGB_CAP_MAX = 230

TRI_BUDGETS: dict[str, int] = {
    "grand_cathedral_vox": 240_000,
    "windbell_monument_vox": 110_000,
    "knights_library_hq_vox": 190_000,
    "alchemy_observatory_vox": 150_000,
}


class MonumentCanvas(LandmarkCanvas):
    """High-efficiency sculptural voxel helpers for grand Round 15 landmarks."""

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
        block_w: int = 12,
        block_h: int = 6,
    ) -> None:
        """Clean staggered ashlar stone masonry without 1x1 noise speckles for low greedy tris."""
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

    def build_clean_pitched_roof_x(
        self,
        x0: int,
        x1: int,
        z0: int,
        z1: int,
        eave_y: int,
        ridge_y: int,
        *,
        overhang_x: int = 4,
        overhang_z: int = 4,
        fill_gables: bool = True,
        gable_plaster: str = "plaster_cream",
        gable_timber: str = "walnut_timber",
        rib_period: int = 6,
        col_dark: str = "terracotta_dark",
        col_mid: str = "terracotta_mid",
        col_bright: str = "terracotta_bright",
        col_ridge: str = "sandstone_warm",
        col_barge: str = "walnut_timber",
    ) -> None:
        """Clean pitched tiled roof along X with long greedy strips and zero speckle noise."""
        z_mid = (z0 + z1) * 0.5
        half_span = max(1.0, (z1 - z0) * 0.5)
        slope_h = max(1, ridge_y - eave_y)

        if fill_gables:
            for z in range(z0, z1):
                frac = 1.0 - abs((z + 0.5) - z_mid) / half_span
                top_y = eave_y + int(round(frac * slope_h))
                if top_y > eave_y:
                    self.fill_box(x0, eave_y, z, x1, top_y, z + 1, gable_plaster)
                    if abs((z + 0.5) - z_mid) < 1.5:
                        self.fill_box(x0 - 1, eave_y, z, x0 + 1, top_y, z + 1, gable_timber)
                        self.fill_box(x1 - 1, eave_y, z, x1 + 1, top_y, z + 1, gable_timber)
            if slope_h >= 16 and gable_timber != gable_plaster:
                collar_y = eave_y + int(slope_h * 0.42)
                cz_span = max(3, int(half_span * 0.46))
                mz = int(round(z_mid))
                for gx_out in (x0 - 1, x1):
                    self.fill_box(gx_out, collar_y, mz - cz_span, gx_out + 1, collar_y + 2, mz + cz_span, gable_timber)
                    self.draw_line_3d((gx_out, eave_y + 1, z_mid), (gx_out, collar_y, z_mid - cz_span + 1), 0.7, gable_timber)
                    self.draw_line_3d((gx_out, eave_y + 1, z_mid), (gx_out, collar_y, z_mid + cz_span - 1), 0.7, gable_timber)

        for rx in range(x0 + 2, x1 - 1, 10):
            self.fill_box(rx, eave_y - 2, z0 - overhang_z + 1, rx + 2, eave_y, z0 + 1, "walnut_timber")
            self.fill_box(rx, eave_y - 2, z1 - 1, rx + 2, eave_y, z1 + overhang_z - 1, "walnut_timber")

        rx0 = x0 - overhang_x
        rx1 = x1 + overhang_x
        rz0 = z0 - overhang_z
        rz1 = z1 + overhang_z
        c_dark = self.c(col_dark)
        c_mid = self.c(col_mid)
        c_bright = self.c(col_bright)
        c_barge = self.c(col_barge)

        for z in range(rz0, rz1):
            dist_from_mid = abs((z + 0.5) - z_mid)
            frac = 1.0 - dist_from_mid / half_span
            base_y = eave_y + int(round(frac * slope_h))
            row_step = int(round(dist_from_mid)) // 10
            row_col = c_dark if (row_step % 2 == 0) else c_mid
            self.fill_box(rx0, base_y - 1, z, rx1, base_y, z + 1, c_dark)
            self.fill_box(rx0, base_y, z, rx1, base_y + 2, z + 1, row_col)
            for rx in range(rx0 + 2, rx1 - 2, rib_period):
                self.fill_box(rx, base_y, z, rx + 2, base_y + 3, z + 1, c_bright if row_step % 2 != 0 else c_mid)
            self.fill_box(rx0, base_y - 1, z, rx0 + 2, base_y + 3, z + 1, c_barge)
            self.fill_box(rx1 - 2, base_y - 1, z, rx1, base_y + 3, z + 1, c_barge)

        mz = int(round(z_mid))
        self.fill_box(rx0, ridge_y + 1, mz - 2, rx1, ridge_y + 4, mz + 2, col_dark)
        self.fill_box(rx0, ridge_y + 3, mz - 1, rx1, ridge_y + 5, mz + 1, col_ridge)

    def build_clean_pitched_roof_z(
        self,
        x0: int,
        x1: int,
        z0: int,
        z1: int,
        eave_y: int,
        ridge_y: int,
        *,
        overhang_x: int = 4,
        overhang_z: int = 4,
        fill_gables: bool = True,
        gable_plaster: str = "plaster_cream",
        gable_timber: str = "walnut_timber",
        rib_period: int = 6,
        col_dark: str = "terracotta_dark",
        col_mid: str = "terracotta_mid",
        col_bright: str = "terracotta_bright",
        col_ridge: str = "sandstone_warm",
        col_barge: str = "walnut_timber",
    ) -> None:
        """Clean pitched tiled roof along Z with long greedy strips and zero speckle noise."""
        x_mid = (x0 + x1) * 0.5
        half_span = max(1.0, (x1 - x0) * 0.5)
        slope_h = max(1, ridge_y - eave_y)

        if fill_gables:
            for x in range(x0, x1):
                frac = 1.0 - abs((x + 0.5) - x_mid) / half_span
                top_y = eave_y + int(round(frac * slope_h))
                if top_y > eave_y:
                    self.fill_box(x, eave_y, z0, x + 1, top_y, z1, gable_plaster)
                    if abs((x + 0.5) - x_mid) < 1.5:
                        self.fill_box(x, eave_y, z0 - 1, x + 1, top_y, z0 + 1, gable_timber)
                        self.fill_box(x, eave_y, z1 - 1, x + 1, top_y, z1 + 1, gable_timber)
            if slope_h >= 16 and gable_timber != gable_plaster:
                collar_y = eave_y + int(slope_h * 0.42)
                cx_span = max(3, int(half_span * 0.46))
                mx = int(round(x_mid))
                for gz_out in (z0 - 1, z1):
                    self.fill_box(mx - cx_span, collar_y, gz_out, mx + cx_span, collar_y + 2, gz_out + 1, gable_timber)
                    self.draw_line_3d((x_mid, eave_y + 1, gz_out), (x_mid - cx_span + 1, collar_y, gz_out), 0.7, gable_timber)
                    self.draw_line_3d((x_mid, eave_y + 1, gz_out), (x_mid + cx_span - 1, collar_y, gz_out), 0.7, gable_timber)

        for rz in range(z0 + 2, z1 - 1, 10):
            self.fill_box(x0 - overhang_x + 1, eave_y - 2, rz, x0 + 1, eave_y, rz + 2, "walnut_timber")
            self.fill_box(x1 - 1, eave_y - 2, rz, x1 + overhang_x - 1, eave_y, rz + 2, "walnut_timber")

        rx0 = x0 - overhang_x
        rx1 = x1 + overhang_x
        rz0 = z0 - overhang_z
        rz1 = z1 + overhang_z
        c_dark = self.c(col_dark)
        c_mid = self.c(col_mid)
        c_bright = self.c(col_bright)
        c_barge = self.c(col_barge)

        for x in range(rx0, rx1):
            dist_from_mid = abs((x + 0.5) - x_mid)
            frac = 1.0 - dist_from_mid / half_span
            base_y = eave_y + int(round(frac * slope_h))
            row_step = int(round(dist_from_mid)) // 10
            row_col = c_dark if (row_step % 2 == 0) else c_mid
            self.fill_box(x, base_y - 1, rz0, x + 1, base_y, rz1, c_dark)
            self.fill_box(x, base_y, rz0, x + 1, base_y + 2, rz1, row_col)
            for rz in range(rz0 + 2, rz1 - 2, rib_period):
                self.fill_box(x, base_y, rz, x + 1, base_y + 3, rz + 2, c_bright if row_step % 2 != 0 else c_mid)
            self.fill_box(x, base_y - 1, rz0, x + 1, base_y + 3, rz0 + 2, c_barge)
            self.fill_box(x, base_y - 1, rz1 - 2, x + 1, base_y + 3, rz1, c_barge)

        mx = int(round(x_mid))
        self.fill_box(mx - 2, ridge_y + 1, rz0, mx + 2, ridge_y + 4, rz1, col_dark)
        self.fill_box(mx - 1, ridge_y + 3, rz0, mx + 1, ridge_y + 5, rz1, col_ridge)

    def build_clean_dormer_z(
        self,
        cx: int,
        base_y: int,
        front_z: int,
        back_z: int,
        *,
        width: int = 18,
        wall_h: int = 15,
        roof_h: int = 10,
        lit: bool = True,
        gable_plaster: str = "plaster_cream",
        gable_timber: str = "walnut_timber",
        col_dark: str = "terracotta_dark",
        col_mid: str = "terracotta_mid",
        col_bright: str = "terracotta_bright",
    ) -> None:
        """Crisp front roof dormer facing +Z with clean tiled rooflet."""
        x0 = cx - width // 2
        x1 = x0 + width
        top_y = base_y + wall_h
        self.fill_box(x0, base_y, back_z, x1, top_y, front_z, gable_plaster)
        self.fill_box(x0 - 1, base_y, front_z - 1, x0 + 1, top_y, front_z + 1, gable_timber)
        self.fill_box(x1 - 1, base_y, front_z - 1, x1 + 1, top_y, front_z + 1, gable_timber)
        self.stamp_arched_window(
            "z",
            cx,
            base_y + 2,
            front_z - 1,
            +1,
            width=max(8, width - 6),
            height=max(8, wall_h - 4),
            lit=lit,
            frame_col=gable_timber,
            arch_col_a="paver_light",
            arch_col_b="sandstone_warm",
            sill_col="oak_light",
        )
        self.build_clean_pitched_roof_z(
            x0,
            x1,
            back_z,
            front_z,
            eave_y=top_y - 1,
            ridge_y=top_y + roof_h,
            overhang_x=2,
            overhang_z=2,
            fill_gables=True,
            gable_plaster=gable_plaster,
            gable_timber=gable_timber,
            rib_period=5,
            col_dark=col_dark,
            col_mid=col_mid,
            col_bright=col_bright,
        )

    def stamp_pointed_gothic_window(
        self,
        axis: str,
        center_a: int,
        y0: int,
        wall_pos: int,
        out_dir: int,
        *,
        width: int = 16,
        height: int = 44,
        arch_rise: int = 12,
        stained_glass: bool = True,
        lit: bool = False,
        mullion_div: int = 2,
        frame_col: str = "paver_light",
        arch_col_a: str = "ivory_bone",
        arch_col_b: str = "sandstone_warm",
        mullion_col: str = "paver_light",
    ) -> None:
        """Stamp a tall recessed Gothic pointed-arch lancet window with jewel stained glass."""
        half_w = width // 2
        spring_y = y0 + max(6, height - arch_rise)
        cu = (center_a if out_dir > 0 else -center_a) if axis == "z" else (-center_a if out_dir > 0 else center_a)

        # Two-centered pointed Gothic arch geometry
        # Centers at (-shift_c, spring_y) and (+shift_c, spring_y) where arc passes through (0, arch_rise) and (half_w, 0)
        shift_c = max(1.0, (arch_rise * arch_rise - half_w * half_w) / (2.0 * half_w)) if arch_rise > half_w else half_w * 0.45
        r_in = half_w + shift_c
        r_out = r_in + 2.5

        def pane_color(du: int, vy: int) -> str:
            rel_y = vy - y0
            is_mul = (abs(du) == 0 and mullion_div >= 2) or (mullion_div >= 3 and abs(abs(du) - half_w // 2) == 0)
            is_transom = (rel_y > 4 and rel_y % 16 == 0)
            if is_mul or is_transom:
                return mullion_col
            if stained_glass:
                band = (abs(du) // 4 + rel_y // 8) % 4
                if vy >= spring_y - 2 and abs(du) <= 2:
                    return "sunflower_yellow"
                return ("wind_cyan_bright", "sky_dress_blue", "flower_pink", "bakery_amber")[band]
            if lit:
                if vy >= spring_y - 2:
                    return "wind_cyan_bright" if abs(du) <= 2 else "sky_dress_blue"
                return "sunflower_yellow" if abs(du) <= half_w // 2 else "bakery_amber"
            return "slate_charcoal" if (rel_y % 10 != 0) else "sky_dress_blue"

        # Lower rectangular shaft
        for du in range(-half_w - 2, half_w + 3):
            for vy in range(y0 - 2, spring_y):
                inside = (-half_w + 1 <= du < half_w) and (vy >= y0)
                if inside:
                    for d_off in (0, 1):
                        px, py, pz = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, vy, d_off)
                        if 0 <= px < self.w and 0 <= py < self.h and 0 <= pz < self.d:
                            self.grid[px, py, pz] = -1
                    pcol = pane_color(du, vy)
                    d_pane = 0 if pcol == mullion_col else -1
                    px, py, pz = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, vy, d_pane)
                    self._set_vox(px, py, pz, pcol)
                else:
                    col = frame_col if vy >= y0 else "sandstone_warm"
                    for d_off in (0, 1, 2 if vy < y0 else 1):
                        px, py, pz = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, vy, d_off)
                        self._set_vox(px, py, pz, col)
                px_b, py_b, pz_b = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, vy, -2)
                self._set_vox(px_b, py_b, pz_b, "umber_shadow")

        # Pointed Gothic arch head
        max_dy = arch_rise + 5
        for du in range(-half_w - 3, half_w + 4):
            for dy in range(0, max_dy):
                vy = spring_y + dy
                # Distance to opposite arc center defines pointed Gothic ogive
                c_opp = -shift_c if du >= 0 else shift_c
                dist = math.hypot((du + (0.5 if du >= 0 else -0.5)) - c_opp, dy + 0.5)
                if dist < r_in - 1.2:
                    for d_off in (0, 1):
                        px, py, pz = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, vy, d_off)
                        if 0 <= px < self.w and 0 <= py < self.h and 0 <= pz < self.d:
                            self.grid[px, py, pz] = -1
                    pcol = pane_color(du, vy)
                    d_pane = 0 if pcol == mullion_col else -1
                    px, py, pz = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, vy, d_pane)
                    self._set_vox(px, py, pz, pcol)
                    px_b, py_b, pz_b = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, vy, -2)
                    self._set_vox(px_b, py_b, pz_b, "umber_shadow")
                elif dist <= r_out:
                    ang = math.atan2(dy + 0.5, abs(du) + 0.5)
                    acol = arch_col_a if (int(ang * 5.0) % 2 == 0) else arch_col_b
                    for d_off in (0, 1, 2):
                        px, py, pz = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, vy, d_off)
                        self._set_vox(px, py, pz, acol)
                    px_b, py_b, pz_b = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, vy, -2)
                    self._set_vox(px_b, py_b, pz_b, "umber_shadow")

    def stamp_pointed_louver_window(
        self,
        axis: str,
        center_a: int,
        y0: int,
        wall_pos: int,
        out_dir: int,
        *,
        width: int = 16,
        height: int = 44,
        arch_rise: int = 12,
    ) -> None:
        """Stamp tall Gothic louvered belfry window (百叶钟窗) on bell tower upper bays."""
        half_w = width // 2
        spring_y = y0 + max(6, height - arch_rise)
        cu = (center_a if out_dir > 0 else -center_a) if axis == "z" else (-center_a if out_dir > 0 else center_a)
        shift_c = max(1.0, (arch_rise * arch_rise - half_w * half_w) / (2.0 * half_w)) if arch_rise > half_w else half_w * 0.45
        r_in = half_w + shift_c
        r_out = r_in + 2.5

        for du in range(-half_w - 2, half_w + 3):
            for dy in range(-2, height + 5):
                vy = y0 + dy
                if vy < spring_y:
                    in_opening = (-half_w + 1 <= du < half_w) and (vy >= y0)
                    in_frame = not in_opening
                else:
                    ady = vy - spring_y
                    c_opp = -shift_c if du >= 0 else shift_c
                    dist = math.hypot((du + (0.5 if du >= 0 else -0.5)) - c_opp, ady + 0.5)
                    in_opening = dist < r_in - 1.2
                    in_frame = (r_in - 1.2 <= dist <= r_out)
                    if not in_opening and not in_frame:
                        continue

                if in_opening:
                    for d_off in (0, 1):
                        px, py, pz = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, vy, d_off)
                        if 0 <= px < self.w and 0 <= py < self.h and 0 <= pz < self.d:
                            self.grid[px, py, pz] = -1
                    # Central stone mullion + slanted wooden louvers
                    if abs(du) == 0:
                        px, py, pz = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, vy, 0)
                        self._set_vox(px, py, pz, "paver_light")
                    elif (vy - y0) % 6 == 0:
                        px, py, pz = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, vy, 0)
                        self._set_vox(px, py, pz, "oak_mid")
                    else:
                        px, py, pz = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, vy, -1)
                        self._set_vox(px, py, pz, "walnut_timber")
                    px_b, py_b, pz_b = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, vy, -2)
                    self._set_vox(px_b, py_b, pz_b, "roast_ink")
                elif in_frame:
                    col = "ivory_bone" if vy >= spring_y else "paver_light"
                    if vy < y0:
                        col = "sandstone_warm"
                    for d_off in (0, 1, 2 if vy < y0 else 1):
                        px, py, pz = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, vy, d_off)
                        self._set_vox(px, py, pz, col)

    def stamp_pointed_portal_z(
        self,
        cx: int,
        y0: int,
        wall_z: int,
        out_dir: int = +1,
        *,
        width: int = 34,
        height: int = 58,
        arch_rise: int = 16,
        depth: int = 6,
        tympanum_bell: bool = True,
    ) -> None:
        """Stamp a deeply recessed stepped-archivolt Gothic pointed cathedral portal on +Z."""
        half_w = width // 2
        spring_y = y0 + max(10, height - arch_rise)
        shift_c = max(1.0, (arch_rise * arch_rise - half_w * half_w) / (2.0 * half_w))
        r_inner = half_w + shift_c

        # Solid recessed stone portal porch block protruding slightly + deep stepped archivolts
        for step in range(depth):
            z_plane = wall_z - step * out_dir
            in_shrink = step * 1.4
            r_cur = r_inner - in_shrink
            hw_cur = max(4.0, half_w - in_shrink)
            rim_out = r_cur + 2.6
            hw_rim = hw_cur + 2.6
            col_stone = "ivory_bone" if step % 2 == 0 else "paver_light"
            if step == depth - 1:
                col_stone = "sandstone_warm"

            for dx in range(-half_w - 6, half_w + 7):
                for dy in range(0, height + 8):
                    vy = y0 + dy
                    if vy < spring_y:
                        in_hole = abs(dx) < hw_cur
                        in_jamb = hw_cur <= abs(dx) <= hw_rim
                    else:
                        ady = vy - spring_y
                        c_opp = -shift_c if dx >= 0 else shift_c
                        dist = math.hypot((dx + (0.5 if dx >= 0 else -0.5)) - c_opp, ady + 0.5)
                        in_hole = dist < r_cur
                        in_jamb = r_cur <= dist <= rim_out
                    if in_hole:
                        vx = cx + dx
                        if 0 <= vx < self.w and 0 <= vy < self.h and 0 <= z_plane < self.d:
                            self.grid[vx, vy, z_plane] = -1
                    elif in_jamb:
                        self._set_vox(cx + dx, vy, z_plane, col_stone)

        # Back wall doors & sculpted tympanum inside deepest recess
        z_door = wall_z - (depth - 1) * out_dir
        z_back = wall_z - depth * out_dir
        door_h = spring_y - y0
        door_hw = max(4, half_w - int(depth * 1.3))
        for dx in range(-door_hw - 2, door_hw + 3):
            for dy in range(0, height + 2):
                vy = y0 + dy
                vx = cx + dx
                self._set_vox(vx, vy, z_back, "umber_shadow")
                if vy < spring_y - 2 and abs(dx) <= door_hw:
                    if abs(dx) <= 1 or abs(dx) >= door_hw - 1:
                        dcol = "walnut_timber"
                    elif (abs(dx) % 3) == 0:
                        dcol = "walnut_timber"
                    else:
                        dcol = "oak_mid" if (dy % 8 != 0) else "oak_light"
                    self._set_vox(vx, vy, z_door, dcol)
                elif vy >= spring_y - 2:
                    # Sculpted tympanum stone panel
                    ady = vy - spring_y
                    c_opp = -shift_c if dx >= 0 else shift_c
                    dist = math.hypot((dx + (0.5 if dx >= 0 else -0.5)) - c_opp, ady + 0.5)
                    if dist <= r_inner - (depth - 1) * 1.2 + 1.0:
                        self._set_vox(vx, vy, z_door, "sandstone_warm")

        # Iron strap hinges & brass ring pulls on cathedral double doors
        for hy in (y0 + 10, y0 + door_h - 10):
            for hx_off in range(-door_hw + 1, -door_hw + 6):
                self._set_vox(cx + hx_off, hy, z_door + out_dir, "slate_charcoal")
            for hx_off in range(door_hw - 5, door_hw):
                self._set_vox(cx + hx_off, hy, z_door + out_dir, "slate_charcoal")
        self._set_vox(cx - 2, y0 + door_h // 2, z_door + out_dir, "brass_gold")
        self._set_vox(cx + 2, y0 + door_h // 2, z_door + out_dir, "brass_gold")

        # Sculpted Golden Windbell Relief on Tympanum
        if tympanum_bell and width >= 20:
            ty_c = spring_y + 4
            tz = z_door + out_dir
            self.fill_box(cx - 2, ty_c - 2, tz, cx + 3, ty_c + 4, tz + 1, "brass_gold")
            self.fill_box(cx - 4, ty_c - 4, tz, cx + 5, ty_c - 2, tz + 1, "sunflower_yellow")
            self.fill_box(cx - 1, ty_c + 4, tz, cx + 2, ty_c + 6, tz + 1, "brass_gold")
            self.fill_box(cx, ty_c - 6, tz, cx + 1, ty_c - 4, tz + 1, "wind_cyan_bright")

    def stamp_grand_rose_window_z(
        self,
        cx: int,
        cy: int,
        wall_z: int,
        out_dir: int = +1,
        r_outer: int = 30,
    ) -> None:
        """Carve a monumental multi-layered Gothic stained-glass Rose Window."""
        r_mid_ring = r_outer - 5.0
        r_glass = r_outer - 5.5
        r_inner_ring = r_glass * 0.46
        r_hub = 5.5

        for dx in range(-r_outer - 3, r_outer + 4):
            for dy in range(-r_outer - 3, r_outer + 4):
                dist = math.hypot(dx, dy)
                vx, vy = cx + dx, cy + dy
                if dist <= r_outer + 1.0:
                    self._set_vox(vx, vy, wall_z - 2 * out_dir, "roast_ink")
                    self._set_vox(vx, vy, wall_z - out_dir, "umber_shadow")
                if r_mid_ring < dist <= r_outer + 1.0:
                    # 3-step concentric carved sandstone molding around rose window
                    self._set_vox(vx, vy, wall_z, "paver_light")
                    self._set_vox(vx, vy, wall_z + out_dir, "ivory_bone" if dist >= r_outer - 2.2 else "sandstone_warm")
                    if dist >= r_outer - 2.5:
                        self._set_vox(vx, vy, wall_z + 2 * out_dir, "paver_light")
                    if r_outer - 1.8 <= dist <= r_outer - 0.5:
                        self._set_vox(vx, vy, wall_z + 3 * out_dir, "ivory_bone")
                elif dist <= r_glass:
                    # Clear outer layers for crisp deep relief
                    for d_off in (0, 1, 2, 3):
                        gz = wall_z + d_off * out_dir
                        if 0 <= vx < self.w and 0 <= vy < self.h and 0 <= gz < self.d:
                            self.grid[vx, vy, gz] = -1

                    ang = (math.atan2(dy, dx) + math.pi) / (2.0 * math.pi)  # [0, 1)
                    spoke_dist = abs((ang * 12.0) - round(ang * 12.0)) * dist * (2.0 * math.pi / 12.0)
                    is_spoke = spoke_dist < 0.95
                    is_ring = (abs(dist - r_inner_ring) < 1.15) or (abs(dist - r_glass * 0.80) < 0.85 and spoke_dist < 2.2)

                    if dist <= r_hub:
                        # Central Windbell sunburst medallion
                        col = "sunflower_yellow" if dist <= 2.4 else ("bakery_amber" if dist <= 4.0 else "brass_gold")
                        self._set_vox(vx, vy, wall_z, col)
                        self._set_vox(vx, vy, wall_z + out_dir, col)
                    elif is_spoke or is_ring:
                        self._set_vox(vx, vy, wall_z, "paver_light")
                        self._set_vox(vx, vy, wall_z + out_dir, "ivory_bone")
                    else:
                        sector = int(ang * 12.0) % 6
                        if dist < r_inner_ring:
                            gcol = ("sunflower_yellow", "bakery_amber", "wind_cyan_bright")[sector % 3]
                        elif dist < r_glass * 0.78:
                            gcol = ("wind_cyan_bright", "sky_dress_blue", "flower_pink", "bakery_amber", "royal_navy", "sunflower_yellow")[sector]
                        else:
                            gcol = ("sky_dress_blue", "flower_pink", "wind_cyan_bright")[sector % 3]
                        self._set_vox(vx, vy, wall_z - out_dir, gcol)

    def build_octagonal_spire(
        self,
        cx: int,
        cz: int,
        base_y: int,
        top_y: int,
        base_r: float,
        *,
        tip_r: float = 2.0,
        stone_cols: tuple[str, str, str] = ("paver_light", "sandstone_warm", "paver_mid"),
        rib_col: str = "ivory_bone",
        crocket_step: int = 9,
        band_col: str | None = None,
    ) -> None:
        """Build a tall solid octagonal masonry Gothic spire with crocket corner ribs."""
        h_span = max(1, top_y - base_y)
        pids = [self.c(c) for c in stone_cols]
        c_rib = self.c(rib_col)
        c_band = self.c(band_col) if band_col else c_rib

        for y in range(base_y, top_y + 1):
            t = (y - base_y) / h_span
            r_cur = base_r * (1.0 - t) + tip_r * t
            ir = int(math.ceil(r_cur)) + 2
            x0, x1 = max(0, cx - ir), min(self.w, cx + ir + 1)
            z0, z1 = max(0, cz - ir), min(self.d, cz + ir + 1)
            if x0 >= x1 or z0 >= z1:
                continue
            xs, zs = np.ogrid[x0:x1, z0:z1]
            dx = np.abs(xs - cx).astype(np.float32)
            dz = np.abs(zs - cz).astype(np.float32)
            roct = np.maximum(np.maximum(dx, dz), (dx + dz) * 0.7071)
            mask = roct <= r_cur

            tier = (y - base_y) // 16
            base_pid = pids[tier % len(pids)]
            cols = np.full((x1 - x0, z1 - z0), base_pid, dtype=np.int16)

            # Diagonal chamfer rib ridges (keeps cardinal faces clean for greedy merge)
            is_ridge = np.abs(dx - dz) <= 1.2
            cols = np.where(is_ridge & (roct >= r_cur - 1.8), c_rib, cols)

            if band_col and (y - base_y) in (2, 3, h_span // 2):
                cols = np.where(roct >= r_cur - 1.5, c_band, cols)

            # Subtle Gothic crocket lugs stepping up the 4 diagonal spire edges
            if crocket_step > 0 and (y - base_y) % crocket_step in (0, 1) and r_cur > 5.0:
                crock_mask = (np.abs(dx - dz) <= 1.5) & (roct <= r_cur + 1.3) & (roct >= r_cur - 0.8)
                self.grid[x0:x1, y, z0:z1][crock_mask] = c_rib

            self.grid[x0:x1, y, z0:z1][mask] = cols[mask]

    def build_gothic_pinnacle(self, cx: int, cz: int, base_y: int, top_y: int, half_w: int = 4) -> None:
        """Build a slender square/octagonal Gothic stone pinnacle spirelet with brass tip."""
        shaft_top = base_y + int((top_y - base_y) * 0.45)
        self.fill_box(cx - half_w, base_y, cz - half_w, cx + half_w + 1, shaft_top, cz + half_w + 1, "paver_light")
        self.fill_box(cx - half_w - 1, shaft_top - 2, cz - half_w - 1, cx + half_w + 2, shaft_top + 1, cz + half_w + 2, "ivory_bone")
        self.build_octagonal_spire(
            cx, cz, shaft_top + 1, top_y - 4, float(half_w), tip_r=1.0, crocket_step=0
        )
        self.fill_box(cx, top_y - 4, cz, cx + 1, top_y + 1, cz + 1, "brass_gold")
        self.fill_box(cx - 1, top_y - 3, cz, cx + 2, top_y - 2, cz + 1, "sunflower_yellow")

    def build_flying_buttress(
        self,
        x_pier: int,
        x_wall: int,
        z_c: int,
        *,
        pier_half_w: int = 6,
        pier_half_d: int = 5,
        pier_top_y: int = 128,
        pinnacle_top_y: int = 156,
        flyer_lo_y: tuple[int, int] = (78, 108),
        flyer_hi_y: tuple[int, int] = (106, 138),
    ) -> None:
        """Build an outer stone buttress pier with pinnacle and twin arched stone flyers into the nave wall."""
        # Outer stepped stone pier from ground y=0 up to pier_top_y
        self.fill_ashlar_clean(
            x_pier - pier_half_w - 1, 0, z_c - pier_half_d - 1,
            x_pier + pier_half_w + 2, 20, z_c + pier_half_d + 2,
            ["sandstone_warm", "paver_mid", "stone_cool_mid"], block_w=6, block_h=4,
        )
        self.fill_ashlar_clean(
            x_pier - pier_half_w, 20, z_c - pier_half_d,
            x_pier + pier_half_w + 1, pier_top_y, z_c + pier_half_d + 1,
            ["paver_light", "paver_mid", "sandstone_warm"], block_w=6, block_h=5,
        )
        self.fill_box(
            x_pier - pier_half_w - 1, pier_top_y - 3, z_c - pier_half_d - 1,
            x_pier + pier_half_w + 2, pier_top_y, z_c + pier_half_d + 2, "ivory_bone",
        )
        self.build_gothic_pinnacle(x_pier, z_c, pier_top_y, pinnacle_top_y, half_w=max(3, pier_half_w - 1))

        # Twin arched stone flyers spanning from x_pier into x_wall (overlapping solidly at both ends!)
        sign_to_wall = 1 if x_wall > x_pier else -1
        x_start = x_pier - sign_to_wall * 2
        x_end = x_wall + sign_to_wall * 3
        span_len = max(1, abs(x_end - x_start))

        for y_pier, y_wall in (flyer_lo_y, flyer_hi_y):
            steps = span_len * 2
            for s in range(steps + 1):
                t = s / max(1, steps)
                px = int(round(x_start + (x_end - x_start) * t))
                # Gentle arched rise toward upper clerestory
                arch_lift = math.sin(t * math.pi) * 4.5
                py = int(round(y_pier + (y_wall - y_pier) * t + arch_lift))
                self.fill_box(px - 1, py - 3, z_c - 2, px + 2, py + 2, z_c + 3, "paver_light")
                self.fill_box(px - 1, py + 2, z_c - 1, px + 2, py + 3, z_c + 2, "ivory_bone")
                self.fill_box(px - 1, py - 4, z_c - 1, px + 2, py - 3, z_c + 2, "sandstone_warm")


# ---------------------------------------------------------------------------
# 1. Grand Cathedral (grand_cathedral_vox) — ~11.6 x 13.6 x 9.2m (290 x 340 x 230)
# ---------------------------------------------------------------------------

def build_grand_cathedral(palette: PaletteV5) -> tuple[MonumentCanvas, dict[str, Any]]:
    w, h, d = 290, 340, 230
    vc = MonumentCanvas(w, h, d, palette, seed=1501, origin_voxel=(w * 0.5, 0.0, d * 0.5))
    cx = w // 2  # 145

    # Key coordinates (all inside [0..290, 0..340, 0..230])
    nave_x0, nave_x1 = 94, 196       # 102 vox = 4.08m wide
    nave_z0, nave_z1 = 54, 204       # 150 vox = 6.00m long
    nave_eave_y = 148                # 5.92m
    nave_ridge_y = 204               # 8.16m

    aisle_lx0, aisle_lx1 = 56, 95
    aisle_rx0, aisle_rx1 = 195, 234
    aisle_z0, aisle_z1 = 54, 158
    aisle_top_y = 84

    tr_x0, tr_x1 = 36, 254           # Transept 8.72m wide
    tr_z0, tr_z1 = 74, 118           # 1.76m deep
    tr_eave_y = 136
    tr_ridge_y = 182

    # 1. Rear Semi-Circular Choir Apse & Ambulatory Chapels (centered at cx=145, cz=54)
    apse_cz = 54
    xs, zs = np.ogrid[0:w, 0:d]
    dist_apse = np.hypot(xs - cx, zs - apse_cz)
    rear_half = zs <= apse_cz

    # Lower Ambulatory Chapel Ring (r <= 47, y = 0..76) + Half-Conical Roof (y = 76..102)
    amb_mask = rear_half & (dist_apse <= 47.0)
    amb_plinth = rear_half & (dist_apse <= 49.0)
    for y in range(0, 16):
        vc.grid[:, y, :][amb_plinth] = vc.c("sandstone_warm" if y < 14 else "paver_light")
    for y in range(16, 76):
        col = vc.c("ivory_bone" if y in (46, 47, 74, 75) else "paver_light")
        vc.grid[:, y, :][amb_mask] = col
    for y in range(76, 102):
        t = (y - 76) / 26.0
        r_cone = 49.0 * (1.0 - t) + 18.0 * t
        c_mask = rear_half & (dist_apse <= r_cone)
        rcol = vc.c("terracotta_dark" if y < 80 else "terracotta_mid")
        vc.grid[:, y, :][c_mask] = rcol

    # Upper Choir Apse Drum (r <= 36, y = 76..148) + Steep Semi-Conical Roof (y = 148..194)
    choir_mask = rear_half & (dist_apse <= 36.0)
    for y in range(76, 148):
        col = vc.c("ivory_bone" if y in (110, 111, 145, 146, 147) else "paver_light")
        vc.grid[:, y, :][choir_mask] = col
    for y in range(148, 194):
        t = (y - 148) / 46.0
        r_cone = 39.0 * (1.0 - t) + 2.0 * t
        c_mask = rear_half & (dist_apse <= r_cone)
        rcol = vc.c("terracotta_dark" if y < 152 else "terracotta_mid")
        vc.grid[:, y, :][c_mask] = rcol

    # 4 Symmetrical Radiating stone buttress piers flanking rear center stained lancets (clear at 270 deg!)
    for deg in (202, 236, 304, 338):
        rad_a = math.radians(deg)
        bx = int(round(cx + math.cos(rad_a) * 47.0))
        bz = int(round(apse_cz + math.sin(rad_a) * 47.0))
        vc.fill_ashlar_clean(bx - 4, 0, bz - 4, bx + 5, 78, bz + 5, ["paver_light", "paver_mid"], block_w=10, block_h=16)
        vc.build_gothic_pinnacle(bx, bz, 78, 102, half_w=3)
    # Rear apse center stained lancet + upper apse stained lancets
    vc.stamp_pointed_gothic_window("z", cx, 24, apse_cz - 46, -1, width=14, height=40, arch_rise=11, stained_glass=True)
    vc.stamp_pointed_gothic_window("z", cx, 92, apse_cz - 35, -1, width=14, height=42, arch_rise=12, stained_glass=True)

    # 2. Main Nave & Side Aisles
    vc.fill_ashlar_clean(nave_x0 - 2, 0, nave_z0, nave_x1 + 2, 16, nave_z1 + 2, ["sandstone_warm", "paver_mid"], block_w=24, block_h=10)
    vc.fill_ashlar_clean(nave_x0, 16, nave_z0, nave_x1, nave_eave_y, nave_z1, ["paver_light", "paver_mid"], block_w=24, block_h=14)
    # Horizontal molded sandstone cornice belts on nave
    for cy_belt in (84, 114, nave_eave_y - 3):
        vc.fill_box(nave_x0 - 1, cy_belt, nave_z0, nave_x1 + 1, cy_belt + 3, nave_z1 + 1, "ivory_bone")

    # Side Aisles + Lean-to Terracotta Roofs
    for ax0, ax1, is_left in ((aisle_lx0, aisle_lx1, True), (aisle_rx0, aisle_rx1, False)):
        vc.fill_ashlar_clean(ax0 - 2, 0, aisle_z0, ax1 + 2, 16, aisle_z1, ["sandstone_warm", "paver_mid"], block_w=22, block_h=10)
        vc.fill_ashlar_clean(ax0, 16, aisle_z0, ax1, aisle_top_y, aisle_z1, ["paver_light", "paver_mid"], block_w=22, block_h=14)
        vc.fill_box(ax0 - 1, aisle_top_y - 3, aisle_z0 - 1, ax1 + 1, aisle_top_y, aisle_z1 + 1, "ivory_bone")
        # Sloped lean-to aisle roof rising cleanly toward nave wall
        span_x = ax1 - ax0
        for x in range(ax0 - 3, ax1 + 1):
            t = ((x - ax0) / max(1, span_x)) if is_left else ((ax1 - x) / max(1, span_x))
            t_clamped = max(0.0, min(1.0, t))
            ry = aisle_top_y + int(round(t_clamped * 22))
            if ry > aisle_top_y:
                vc.fill_box(x, aisle_top_y, aisle_z0 - 2, x + 1, ry, aisle_z1 + 2, "terracotta_dark")
            band_col = "terracotta_dark" if (int(t_clamped * 20) // 10) % 2 == 0 else "terracotta_mid"
            vc.fill_box(x, ry, aisle_z0 - 2, x + 1, ry + 2, aisle_z1 + 2, band_col)
            for z in range(aisle_z0 - 2, aisle_z1 + 2, 14):
                vc.fill_box(x, ry, z, x + 1, ry + 3, z + 2, "terracotta_bright")

    # 3. Projecting Cruciform Transept Wings + Gable Rose & Lancet Facades
    vc.fill_ashlar_clean(tr_x0 - 2, 0, tr_z0 - 2, tr_x1 + 2, 16, tr_z1 + 2, ["sandstone_warm", "paver_mid"], block_w=24, block_h=10)
    vc.fill_ashlar_clean(tr_x0, 16, tr_z0, tr_x1, tr_eave_y, tr_z1, ["paver_light", "paver_mid"], block_w=24, block_h=14)
    vc.fill_box(tr_x0 - 1, tr_eave_y - 3, tr_z0 - 1, tr_x1 + 1, tr_eave_y, tr_z1 + 1, "ivory_bone")
    # Transept corner buttresses & pinnacles
    for tx in (tr_x0 - 3, tr_x1 - 3):
        for tz in (tr_z0 - 3, tr_z1 - 3):
            vc.fill_ashlar_clean(tx, 0, tz, tx + 6, tr_eave_y, tz + 6, ["paver_light", "paver_mid"], block_w=10, block_h=18)
            vc.build_gothic_pinnacle(tx + 3, tz + 3, tr_eave_y, tr_eave_y + 26, half_w=3)
    vc.build_clean_pitched_roof_x(
        tr_x0, tr_x1, tr_z0, tr_z1,
        eave_y=tr_eave_y - 1, ridge_y=tr_ridge_y,
        overhang_x=4, overhang_z=4, fill_gables=True,
        gable_plaster="paver_light", gable_timber="ivory_bone",
        rib_period=14,
        col_ridge="brass_gold", col_barge="ivory_bone",
    )
    # Tall stained-glass windows on Left & Right Transept End Facades (-X and +X)
    tr_cz = (tr_z0 + tr_z1) // 2  # 96
    for wx_pos, w_dir in ((tr_x0, -1), (tr_x1 - 1, +1)):
        vc.stamp_pointed_gothic_window("x", tr_cz, 28, wx_pos, w_dir, width=22, height=74, arch_rise=16, stained_glass=True, mullion_div=3)
        # Small rose medallion in transept gable
        for dz in range(-10, 11):
            for dy in range(-10, 11):
                dist = math.hypot(dz, dy)
                if dist <= 10.5:
                    col = "paver_light" if dist >= 7.5 else ("sunflower_yellow" if dist <= 3.0 else ("wind_cyan_bright" if (abs(dz) + abs(dy)) % 4 < 2 else "flower_pink"))
                    vc._set_vox(wx_pos + w_dir, tr_eave_y + 18 + dy, tr_cz + dz, col)
                    vc._set_vox(wx_pos, tr_eave_y + 18 + dy, tr_cz + dz, "ivory_bone" if dist >= 7.5 else col)

    # 4. Main Nave Steep Terracotta Roof + Oxidized-Copper Crossing Fleche Spirelet
    vc.build_clean_pitched_roof_z(
        nave_x0, nave_x1, nave_z0, nave_z1 + 4,
        eave_y=nave_eave_y - 1, ridge_y=nave_ridge_y,
        overhang_x=4, overhang_z=2, fill_gables=True,
        gable_plaster="paver_light", gable_timber="ivory_bone",
        rib_period=14,
        col_ridge="brass_gold", col_barge="ivory_bone",
    )
    # Nave Clerestory + Side Aisle Stained Glass Windows
    for wz_win in (64, 130, 146):
        vc.stamp_pointed_gothic_window("x", wz_win, 112, nave_x0, -1, width=10, height=28, arch_rise=8, stained_glass=True)
        vc.stamp_pointed_gothic_window("x", wz_win, 112, nave_x1 - 1, +1, width=10, height=28, arch_rise=8, stained_glass=True)
        vc.stamp_pointed_gothic_window("x", wz_win, 28, aisle_lx0, -1, width=10, height=44, arch_rise=9, stained_glass=True)
        vc.stamp_pointed_gothic_window("x", wz_win, 28, aisle_rx1 - 1, +1, width=10, height=44, arch_rise=9, stained_glass=True)

    # Central Crossing Fleche Spirelet in Oxidized Copper & Gold (cx=145, cz=96, y=194..268)
    vc.fill_box(cx - 12, 186, tr_cz - 12, cx + 13, 212, tr_cz + 13, "slime_teal_dark")
    vc.fill_box(cx - 10, 212, tr_cz - 10, cx + 11, 224, tr_cz + 11, "slime_teal")
    for sx_off in (-5, 5):
        vc.fill_box(cx + sx_off - 1, 214, tr_cz - 11, cx + sx_off + 2, 222, tr_cz + 12, "wind_cyan_bright")
        vc.fill_box(cx - 11, 214, tr_cz + sx_off - 1, cx + 12, 222, tr_cz + sx_off + 2, "wind_cyan_bright")
    vc.build_octagonal_spire(
        cx, tr_cz, 224, 256, 10.5, tip_r=1.5,
        stone_cols=("slime_teal_dark", "slime_teal", "wind_cyan_bright"),
        rib_col="brass_gold", crocket_step=8, band_col="brass_gold",
    )
    vc.build_windbell_spire_crown(cx, tr_cz, base_y=254, top_y=270, cross_span=6)

    # 5. Three Pairs of Gothic Flying Buttresses (飞扶壁) flanking Nave (z = 62, 126, 142)
    for z_fb in (62, 126, 142):
        vc.build_flying_buttress(18, nave_x0, z_fb, pier_half_w=6, pier_half_d=5, pier_top_y=128, pinnacle_top_y=154)
        vc.build_flying_buttress(w - 18, nave_x1, z_fb, pier_half_w=6, pier_half_d=5, pier_top_y=128, pinnacle_top_y=154)

    # 6. Symmetrical Twin High Bell Towers (Left x=26..94, Right x=196..264, z=156..216, top y=340 = 13.60m!)
    tw_z0, tw_z1 = 156, 214
    tower_centers = [60, 230]
    for t_cx in tower_centers:
        tx0, tx1 = t_cx - 34, t_cx + 34  # 68 vox = 2.72m wide each
        # Heavy stone plinth & main tower shaft (y = 0..164)
        vc.fill_ashlar_clean(tx0 - 3, 0, tw_z0 - 2, tx1 + 3, 18, tw_z1 + 4, ["sandstone_warm", "paver_mid"], block_w=22, block_h=10)
        vc.fill_ashlar_clean(tx0, 18, tw_z0, tx1, 164, tw_z1, ["paver_light", "paver_mid"], block_w=24, block_h=14)

        # Stepped Corner Buttress Pilasters on all 4 corners of each tower (front corners reach z=222!)
        for bx0, bx1 in ((tx0 - 6, tx0 + 6), (tx1 - 6, tx1 + 6)):
            for bz0, bz1 in ((tw_z0 - 4, tw_z0 + 8), (tw_z1 - 6, tw_z1 + 8)):
                vc.fill_ashlar_clean(bx0, 0, bz0, bx1, 76, bz1, ["paver_light", "sandstone_warm"], block_w=16, block_h=18)
                vc.fill_ashlar_clean(bx0 + 1, 76, bz0 + 1, bx1 - 1, 164, bz1 - 1, ["paver_light", "paver_mid"], block_w=16, block_h=18)
                vc.fill_ashlar_clean(bx0 + 2, 164, bz0 + 2, bx1 - 2, 224, bz1 - 2, ["ivory_bone", "paver_light"], block_w=16, block_h=18)
                # Corner tower pinnacle turrets crowning each corner (y=224..264)
                vc.build_gothic_pinnacle((bx0 + bx1) // 2, (bz0 + bz1) // 2, 224, 264, half_w=4)

        # Horizontal stringcourses separating tower tiers
        for ty in (17, 74, 112, 162, 222):
            vc.fill_box(tx0 - 3, ty, tw_z0 - 2, tx1 + 3, ty + 3, tw_z1 + 3, "ivory_bone")

        # Middle Tier Stained Lancet Windows on Tower Front (+Z) & Outer Sides
        vc.stamp_pointed_gothic_window("z", t_cx, 88, tw_z1 - 1, +1, width=16, height=56, arch_rise=13, stained_glass=True, mullion_div=2)
        side_x_wall, side_dir = (tx0, -1) if t_cx < cx else (tx1 - 1, +1)
        vc.stamp_pointed_gothic_window("x", (tw_z0 + tw_z1) // 2, 88, side_x_wall, side_dir, width=14, height=54, arch_rise=12, stained_glass=True)

        # Upper Belfry Tier (y = 164..224): Tall Paired Gothic Louvered Belfry Windows (百叶钟窗) on all 4 faces!
        vc.fill_ashlar_clean(tx0, 164, tw_z0, tx1, 224, tw_z1, ["paver_light", "paver_mid"], block_w=24, block_h=16)
        belfry_cz = (tw_z0 + tw_z1) // 2  # 185
        for bx_off in (-11, 11):
            vc.stamp_pointed_louver_window("z", t_cx + bx_off, 170, tw_z1 - 1, +1, width=14, height=46, arch_rise=11)
            vc.stamp_pointed_louver_window("z", t_cx + bx_off, 170, tw_z0, -1, width=14, height=46, arch_rise=11)
        for bz_off in (-11, 11):
            vc.stamp_pointed_louver_window("x", belfry_cz + bz_off, 170, tx1 - 1, +1, width=14, height=46, arch_rise=11)
            vc.stamp_pointed_louver_window("x", belfry_cz + bz_off, 170, tx0, -1, width=14, height=46, arch_rise=11)

        # Tower Gablets / Clock-Crest Pediments & Oxidized-Copper Collar at Spire Base (y=222..242)
        vc.fill_box(tx0 - 1, 224, tw_z0 - 1, tx1 + 1, 234, tw_z1 + 1, "slime_teal_dark")
        vc.fill_box(tx0 + 2, 230, tw_z0 + 2, tx1 - 2, 238, tw_z1 - 2, "slime_teal")
        # Front gilded tower clock/bell roundel above belfry
        for dx in range(-6, 7):
            for dy in range(-6, 7):
                if dx * dx + dy * dy <= 36:
                    col = "sunflower_yellow" if dx * dx + dy * dy <= 9 else ("brass_gold" if dx * dx + dy * dy >= 22 else "royal_navy")
                    vc._set_vox(t_cx + dx, 232 + dy, tw_z1 + 1, col)

        # Tall Soaring Octagonal Stone Masonry Spire (y = 234..318)
        vc.build_octagonal_spire(
            t_cx, belfry_cz, 234, 318, 28.0, tip_r=2.0,
            stone_cols=("paver_light", "paver_light", "paver_light"),
            rib_col="ivory_bone", crocket_step=16, band_col="brass_gold",
        )
        # Golden Windbell Weathervane Crown (y = 316..340 -> exact 13.60m!)
        vc.build_windbell_spire_crown(t_cx, belfry_cz, base_y=316, top_y=340, cross_span=10)

    # 7. Grand West Facade Central Bay (x = 94..196, z = 204): Triple Portals, King's Arcade, Giant Rose Window, Crockett Gable
    wf_z = 204
    # Fill central west front facade wall cleanly up to y=160
    vc.fill_ashlar_clean(nave_x0, 0, 194, nave_x1, 160, wf_z + 1, ["paver_light", "paver_mid"], block_w=18, block_h=12)
    vc.fill_box(nave_x0, 74, wf_z, nave_x1, 77, wf_z + 2, "ivory_bone")
    vc.fill_box(nave_x0, 92, wf_z, nave_x1, 95, wf_z + 2, "ivory_bone")
    vc.fill_box(nave_x0, 156, wf_z, nave_x1, 160, wf_z + 3, "ivory_bone")

    # Central West Gable Pediment above Rose Window (y = 158..208) with Windbell Crest
    for gy in range(158, 208):
        frac = 1.0 - (gy - 158) / 50.0
        ghw = max(2, int(round(frac * 51)))
        vc.fill_box(cx - ghw, gy, 198, cx + ghw, gy + 1, wf_z + 1, "paver_light")
        vc.fill_box(cx - ghw - 1, gy, wf_z + 1, cx - ghw + 2, gy + 1, wf_z + 3, "ivory_bone")
        vc.fill_box(cx + ghw - 2, gy, wf_z + 1, cx + ghw + 1, gy + 1, wf_z + 3, "ivory_bone")
    vc.build_gothic_pinnacle(cx, wf_z, 204, 224, half_w=3)

    # Blind Gothic Arcade Gallery (7 miniature pointed niches between portals and rose window)
    for ax in range(106, 186, 13):
        vc.stamp_pointed_gothic_window("z", ax, 77, wf_z, +1, width=8, height=13, arch_rise=4, stained_glass=False, lit=True, mullion_div=1)

    # Giant Multi-Layered Stained-Glass Rose Window (cx=145, cy=125, r_outer=28 -> 2.24m diameter!)
    vc.stamp_grand_rose_window_z(cx, 125, wf_z, +1, r_outer=28)

    # Triple Pointed Gothic Portals & Recessed Central Threshold Notch!
    # Left & Right Tower Portals (z = 214, steps descending to z = 228 flanking the center notch!)
    for t_cx in tower_centers:
        vc.fill_ashlar_clean(t_cx - 22, 0, 212, t_cx + 22, 12, 222, ["paver_mid", "sandstone_warm"], block_w=8, block_h=4)
        vc.fill_box(t_cx - 24, 0, 222, t_cx + 24, 8, 225, "paver_light")
        vc.fill_box(t_cx - 26, 0, 225, t_cx + 26, 4, 228, "sandstone_warm")
        vc.stamp_pointed_portal_z(t_cx, 12, 214, +1, width=22, height=44, arch_rise=12, depth=5, tympanum_bell=True)
        # Flanking entrance stone lantern piers at tower steps (x around t_cx +/- 24, z = 223..228)
        for lx in (t_cx - 25, t_cx + 21):
            vc.fill_box(lx, 0, 223, lx + 4, 18, 228, "paver_light")
            vc.fill_box(lx + 1, 18, 224, lx + 3, 24, 227, "sunflower_yellow")
            vc.fill_box(lx, 24, 223, lx + 4, 27, 228, "slime_teal_dark")

    # Grand Central Portal (z = 204, stepped threshold descending ONLY to z = 221 so door_local_pos [0,0,+4.7] sits cleanly in front!)
    # Central landing platform z=204..213, 3 wide steps descending to z=221 (z_local = +4.24m)
    vc.fill_ashlar_clean(cx - 26, 0, 204, cx + 26, 12, 213, ["paver_light", "paver_mid", "sandstone_warm"], block_w=8, block_h=4)
    vc.fill_box(cx - 24, 0, 213, cx + 24, 9, 216, "paver_light")
    vc.fill_box(cx - 22, 0, 216, cx + 22, 6, 219, "paver_mid")
    vc.fill_box(cx - 20, 0, 219, cx + 20, 3, 221, "sandstone_warm")
    vc.stamp_pointed_portal_z(cx, 12, wf_z, +1, width=34, height=58, arch_rise=16, depth=6, tympanum_bell=True)

    # Pointed stone gable canopy hood framing the central portal
    for gy in range(60, 82):
        frac = 1.0 - (gy - 60) / 22.0
        ghw = max(1, int(round(frac * 22)))
        vc.fill_box(cx - ghw - 2, gy, wf_z + 1, cx - ghw + 1, gy + 1, wf_z + 3, "ivory_bone")
        vc.fill_box(cx + ghw - 1, gy, wf_z + 1, cx + ghw + 2, gy + 1, wf_z + 3, "ivory_bone")
    vc.fill_box(cx - 1, 80, wf_z + 1, cx + 2, 89, wf_z + 3, "brass_gold")
    vc.fill_box(cx - 3, 84, wf_z + 2, cx + 4, 86, wf_z + 3, "brass_gold")

    # Colliders: accurately split around front central doorway threshold notch (center stops at z=221 -> +4.24m)
    colliders = [
        vc.box_to_collider("cathedral_main_nave", nave_x0, 0, nave_z0, nave_x1, nave_eave_y, nave_z1, "solid"),
        vc.box_to_collider("cathedral_rear_apse", cx - 47, 0, 7, cx + 47, 102, 54, "solid"),
        vc.box_to_collider("cathedral_transept", tr_x0, 0, tr_z0, tr_x1, tr_eave_y, tr_z1, "solid"),
        vc.box_to_collider("cathedral_left_aisle", aisle_lx0, 0, aisle_z0, aisle_lx1, aisle_top_y, aisle_z1, "solid"),
        vc.box_to_collider("cathedral_right_aisle", aisle_rx0, 0, aisle_z0, aisle_rx1, aisle_top_y, aisle_z1, "solid"),
        vc.box_to_collider("cathedral_left_tower", 22, 0, tw_z0 - 2, 98, 224, 228, "solid"),
        vc.box_to_collider("cathedral_right_tower", 192, 0, tw_z0 - 2, 268, 224, 228, "solid"),
        vc.box_to_collider("cathedral_central_steps", cx - 26, 0, wf_z, cx + 26, 12, 221, "solid"),
    ]
    return vc, {
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "door_local_pos": [0.0, 0.0, 4.7],
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# 2. Windbell Guardian Monument (windbell_monument_vox) — ~5.2 x 8.8 x 5.2m (130 x 220 x 130)
# ---------------------------------------------------------------------------

def build_windbell_monument(palette: PaletteV5) -> tuple[MonumentCanvas, dict[str, Any]]:
    w, h, d = 130, 220, 130
    vc = MonumentCanvas(w, h, d, palette, seed=1502, origin_voxel=(w * 0.5, 0.0, d * 0.5))
    cx, cz = w // 2, d // 2  # 65, 65

    xs, zs = np.ogrid[0:w, 0:d]
    dx = np.abs(xs - cx).astype(np.float32)
    dz = np.abs(zs - cz).astype(np.float32)
    roct = np.maximum(np.maximum(dx, dz), (dx + dz) * 0.7071)

    # 1. Three-Tier Octagonal/Square Stepped Plaza Base (y = 0..30)
    # Tier 1: y=0..8, r_oct=60 + 4 cardinal stairs reaching edges
    for y in range(0, 8):
        col = vc.c("paver_light" if y >= 6 else ("paver_mid" if y >= 3 else "sandstone_warm"))
        vc.grid[:, y, :][roct <= 59.5] = col
        # Teal-gold inlaid trim ring near outer rim on top of Tier 1
        if y == 7:
            ring = (roct >= 52.5) & (roct <= 55.0)
            vc.grid[:, y, :][ring] = vc.c("slime_teal")
    # 4 cardinal staircases from Tier 1 edge
    for sy_off, ext in ((0, 64), (3, 62), (6, 60)):
        vc.fill_box(cx - 18, sy_off, cz + 56, cx + 19, sy_off + 2, cz + ext, "paver_light")
        vc.fill_box(cx - 18, sy_off, cz - ext, cx + 19, sy_off + 2, cz - 56, "paver_light")
        vc.fill_box(cx + 56, sy_off, cz - 18, cx + ext, sy_off + 2, cz + 19, "paver_light")
        vc.fill_box(cx - ext, sy_off, cz - 18, cx - 56, sy_off + 2, cz + 19, "paver_light")

    # Tier 2: y=8..18, r_oct=46
    for y in range(8, 18):
        col = vc.c("ivory_bone" if y >= 16 else ("paver_light" if y % 3 == 0 else "paver_mid"))
        vc.grid[:, y, :][roct <= 46.5] = col
        if y == 14:
            vc.grid[:, y, :][(roct >= 44.5) & (roct <= 46.8)] = vc.c("brass_gold")
    # Tier 2 cardinal steps
    for sy, ext in ((8, 52), (11, 50), (14, 48)):
        vc.fill_box(cx - 14, sy, cz + 44, cx + 15, sy + 3, cz + ext, "ivory_bone")
        vc.fill_box(cx - 14, sy, cz - ext, cx + 15, sy + 3, cz - 44, "ivory_bone")
        vc.fill_box(cx + 44, sy, cz - 14, cx + ext, sy + 3, cz + 15, "ivory_bone")
        vc.fill_box(cx - ext, sy, cz - 14, cx - 44, sy + 3, cz + 15, "ivory_bone")

    # Tier 3: y=18..30, r_oct=34
    for y in range(18, 30):
        col = vc.c("ivory_bone" if y >= 27 else ("paver_light" if y % 4 == 0 else "sandstone_warm"))
        vc.grid[:, y, :][roct <= 34.5] = col
    for y in (28, 29):
        vc.grid[:, y, :][(roct >= 33.5) & (roct <= 35.5)] = vc.c("paver_light")

    # 2. Four Corner Sculpted Brazier Lantern Pillars (y = 8..50) + Windbell Base Medallions
    for sx in (-36, 36):
        for sz in (-36, 36):
            bx, bz = cx + sx, cz + sz
            vc.fill_ashlar_clean(bx - 6, 8, bz - 6, bx + 7, 16, bz + 7, ["paver_mid", "sandstone_warm"], block_w=5, block_h=4)
            vc.fill_ashlar_clean(bx - 5, 16, bz - 5, bx + 6, 34, bz + 6, ["paver_light", "ivory_bone"], block_w=4, block_h=5)
            vc.fill_box(bx - 6, 33, bz - 6, bx + 7, 36, bz + 7, "ivory_bone")
            # Brass Windbell emblem badge on outer faces of brazier pedestal
            vz_f = bz + (6 if sz > 0 else -6)
            vc.fill_box(bx - 2, 22, vz_f, bx + 3, 28, vz_f + 1, "brass_gold")
            vc.fill_box(bx - 3, 21, vz_f, bx + 4, 23, vz_f + 1, "sunflower_yellow")
            # Dark iron brazier bowl + glowing golden-amber eternal flame
            vc.fill_box(bx - 4, 36, bz - 4, bx + 5, 39, bz + 5, "slate_charcoal")
            vc.fill_box(bx - 5, 38, bz - 5, bx + 6, 41, bz + 6, "brass_gold")
            vc.fill_box(bx - 3, 40, bz - 3, bx + 4, 44, bz + 4, "terracotta_bright")
            vc.fill_box(bx - 2, 42, bz - 2, bx + 3, 47, bz + 3, "bakery_amber")
            vc.fill_box(bx - 1, 44, bz - 1, bx + 2, 50, bz + 2, "sunflower_yellow")

    # Base Windbell medallions on 4 cardinal stair cheek blocks (y=8..24)
    for sx, sz in ((0, 48), (0, -48), (48, 0), (-48, 0)):
        px, pz = cx + sx, cz + sz
        if sx == 0:
            for c_off in (-16, 16):
                vc.fill_box(px + c_off - 3, 8, pz - 3, px + c_off + 4, 20, pz + 4, "paver_light")
                vc.fill_box(px + c_off - 2, 20, pz - 2, px + c_off + 3, 23, pz + 3, "brass_gold")
                vc.fill_box(px + c_off - 1, 13, pz + (4 if sz > 0 else -4), px + c_off + 2, 18, pz + (5 if sz > 0 else -3), "wind_cyan_bright")
        else:
            for c_off in (-16, 16):
                vc.fill_box(px - 3, 8, pz + c_off - 3, px + 4, 20, pz + c_off + 4, "paver_light")
                vc.fill_box(px - 2, 20, pz + c_off - 2, px + 3, 23, pz + c_off + 3, "brass_gold")
                vc.fill_box(px + (4 if sx > 0 else -4), 13, pz + c_off - 1, px + (5 if sx > 0 else -3), 18, pz + c_off + 2, "wind_cyan_bright")

    # 3. Four-Season Carved Relief Altar Drum (y = 30..64)
    vc.fill_ashlar_clean(cx - 13, 30, cz - 13, cx + 14, 64, cz + 14, ["paver_light", "ivory_bone", "sandstone_warm"], block_w=6, block_h=5)
    vc.fill_box(cx - 14, 61, cz - 14, cx + 15, 65, cz + 15, "ivory_bone")
    # Four Season Relief Panels on +Z (Spring), +X (Summer), -Z (Autumn), -X (Winter)
    season_panels = [
        ("z", +1, ("meadow_mid", "flower_pink", "wind_cyan_bright")),        # Spring: Wind & Blossoms
        ("x", +1, ("sunflower_yellow", "bakery_amber", "terracotta_bright")), # Summer: Sunburst
        ("z", -1, ("oak_light", "terracotta_mid", "brass_gold")),            # Autumn: Harvest Leaf
        ("x", -1, ("royal_navy", "sky_dress_blue", "silver_steel_hi")),      # Winter: Ice Crystal
    ]
    for axis, out_dir, (c_rim, c_motif, c_core) in season_panels:
        wall_pos = (cz + 13) if (axis == "z" and out_dir > 0) else ((cz - 13) if axis == "z" else ((cx + 13) if out_dir > 0 else (cx - 13)))
        center_a = cx if axis == "z" else cz
        cu = (center_a if out_dir > 0 else -center_a) if axis == "z" else (-center_a if out_dir > 0 else center_a)
        for du in range(-9, 10):
            for dy in range(-11, 12):
                vy = 46 + dy
                is_border = abs(du) >= 8 or abs(dy) >= 10
                dist_m = abs(du) + abs(dy)
                if is_border:
                    col = "brass_gold" if (abs(du) == 9 or abs(dy) == 11) else "ivory_bone"
                    d_off = 2
                elif dist_m <= 2:
                    col, d_off = c_core, 2
                elif (abs(du) <= 4 and abs(dy) <= 4) or (abs(du) == abs(dy) and abs(du) <= 6) or du == 0 or dy == 0:
                    col, d_off = c_motif, 2
                else:
                    col, d_off = c_rim, 1
                px, py, pz = vc._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, vy, d_off)
                vc._set_vox(px, py, pz, col)
                if d_off == 2:
                    px1, py1, pz1 = vc._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, vy, 1)
                    vc._set_vox(px1, py1, pz1, col)

    # 4. Four Warm-White Stone Peristyle Columns (y = 30..112) + Suspended Golden Monumental Windbell inside!
    col_offsets = [(-21, -21), (21, -21), (-21, 21), (21, 21)]
    for ox, oz in col_offsets:
        col_cx, col_cz = cx + ox, cz + oz
        # Attic Square-and-Torus Base (y = 30..38)
        vc.fill_box(col_cx - 6, 30, col_cz - 6, col_cx + 7, 34, col_cz + 7, "paver_light")
        vc.fill_box(col_cx - 5, 34, col_cz - 5, col_cx + 6, 38, col_cz + 6, "ivory_bone")
        # Fluted Warm-White Cylindrical Shaft (y = 38..102)
        for y in range(38, 102):
            for dx_c in range(-5, 6):
                for dz_c in range(-5, 6):
                    r2 = dx_c * dx_c + dz_c * dz_c
                    if r2 <= 21.0:
                        is_flute = (abs(dx_c) == 2 or abs(dz_c) == 2) and r2 >= 14.0
                        vc._set_vox(col_cx + dx_c, y, col_cz + dz_c, "plaster_cream" if is_flute else "ivory_bone")
        # Molded Capital & Brass Necking Ring (y = 102..112)
        vc.fill_box(col_cx - 5, 102, col_cz - 5, col_cx + 6, 105, col_cz + 6, "brass_gold")
        vc.fill_box(col_cx - 6, 105, col_cz - 6, col_cx + 7, 109, col_cz + 7, "ivory_bone")
        vc.fill_box(col_cx - 7, 109, col_cz - 7, col_cx + 8, 112, col_cz + 8, "paver_light")

    # Central Altar Pedestal Spire & Suspended Monumental Golden Windbell inside colonnade (y = 64..112, 100% connected!)
    vc.fill_box(cx - 3, 64, cz - 3, cx + 4, 72, cz + 4, "ivory_bone")
    vc.fill_box(cx - 2, 72, cz - 2, cx + 3, 112, cz + 3, "brass_gold")  # Central bell suspension & clapper rod!
    # Sculpted Hanging Golden Windbell inside open 4-column canopy (y = 76..106)
    vc.fill_box(cx - 5, 96, cz - 5, cx + 6, 106, cz + 6, "brass_gold")
    vc.fill_box(cx - 7, 86, cz - 7, cx + 8, 96, cz + 8, "bakery_amber")
    vc.fill_box(cx - 9, 80, cz - 9, cx + 10, 86, cz + 10, "sunflower_yellow")
    vc.fill_box(cx - 10, 77, cz - 10, cx + 11, 80, cz + 11, "brass_gold")
    vc.fill_box(cx - 4, 75, cz - 4, cx + 5, 78, cz + 5, "wind_cyan_bright")

    # 5. Upper Canopy Entablature (y = 112..128)
    for y in range(112, 128):
        rad_ent = 31.0 if y < 120 else (33.5 if y < 125 else 30.5)
        ent_mask = roct <= rad_ent
        if y in (118, 119):
            col = vc.c("slime_teal")
        elif y in (122, 123):
            col = vc.c("brass_gold")
        elif y >= 124:
            col = vc.c("ivory_bone")
        else:
            col = vc.c("paver_light")
        vc.grid[:, y, :][ent_mask] = col
    # 4 Corner Pinnacle Finials on Entablature Corners (y = 128..146)
    for ox, oz in col_offsets:
        vc.build_gothic_pinnacle(cx + ox, cz + oz, 127, 148, half_w=4)

    # 6. Central Winged Guardian Relief Obelisk + Giant Gilded Windbell Arch-Ring (y = 128..220 -> exact 8.80m!)
    # Central carved tapering obelisk spine (y = 128..212) — purely geometric/architectural, zero humanoid form!
    for y in range(128, 212):
        if y < 194:
            t = (y - 128) / 66.0
            hw = 7.5 * (1.0 - t) + 3.8 * t
        else:
            t_tip = (y - 194) / 18.0
            hw = 3.8 * (1.0 - t_tip) + 0.8
        inh = int(math.ceil(hw))
        for dx_o in range(-inh, inh + 1):
            for dz_o in range(-inh, inh + 1):
                if max(abs(dx_o), abs(dz_o)) <= hw and (abs(dx_o) + abs(dz_o)) <= hw * 1.48:
                    is_edge = max(abs(dx_o), abs(dz_o)) >= hw - 1.2
                    is_center = (abs(dx_o) <= 1) or (abs(dz_o) <= 1)
                    if y >= 194:
                        col = "brass_gold" if is_edge else "sunflower_yellow"
                    elif is_center and not is_edge:
                        col = "wind_cyan_bright" if (y // 8) % 2 == 0 else "brass_gold"
                    elif is_edge:
                        col = "brass_gold" if (y % 14 in (0, 1)) else "ivory_bone"
                    else:
                        col = "plaster_cream"
                    vc._set_vox(cx + dx_o, y, cz + dz_o, col)

    # Twin Sculpted Guardian Relief Wings cradling the lower/side flanks of the Gilded Arch-Ring (y=128..172)
    # Clean unified overlapping feather-plume relief (zero spiky bars poking through ring!)
    for side_s in (-1, 1):
        for span_x in range(6, 48):
            t = (span_x - 6) / 41.0
            # Wing sweeps gently outward and upward in a graceful solid stone-and-gold fan
            y_bot = int(round(128 + 26.0 * (t ** 1.35)))
            y_top = int(round(148 + 26.0 * math.sin(t * math.pi * 0.72)))
            wx = cx + side_s * span_x
            if y_top <= y_bot:
                continue
            for vy in range(y_bot, y_top + 1):
                rel_v = (vy - y_bot) / max(1, y_top - y_bot)
                if vy >= y_top - 1:
                    wcol = "brass_gold"
                elif vy <= y_bot + 1:
                    wcol = "wind_cyan_bright"
                elif (span_x % 7 == 0) and rel_v > 0.25:
                    wcol = "brass_gold"
                else:
                    wcol = "ivory_bone" if int(rel_v * 3) % 2 == 0 else "plaster_cream"
                tz = 3 if t < 0.7 else 2
                vc.fill_box(wx, vy, cz - tz, wx + 1, vy + 1, cz + tz + 1, wcol)

    # Giant Gilded Windbell Arch-Ring (centered at cx=65, cy=168, cz=65, R_out=32, R_in=26, thick in Z = 7 vox!)
    ring_cy = 168
    for dx_r in range(-33, 34):
        for dy_r in range(-33, 34):
            dist_r = math.hypot(dx_r, dy_r)
            if 25.5 <= dist_r <= 32.5:
                vx = cx + dx_r
                vy = ring_cy + dy_r
                ang_r = math.atan2(dy_r, dx_r)
                is_gem = (abs(math.sin(ang_r * 4.0)) < 0.14) and (27.5 <= dist_r <= 30.5)
                for dz_r in range(-3, 4):
                    if is_gem and abs(dz_r) >= 2:
                        rcol = "wind_cyan_bright"
                    elif abs(dz_r) >= 3 or dist_r >= 31.2 or dist_r <= 26.6:
                        rcol = "brass_gold"
                    else:
                        rcol = "sunflower_yellow" if (int(ang_r * 8) % 2 == 0) else "bakery_amber"
                    vc._set_vox(vx, vy, cz + dz_r, rcol)

    # Sculpted Golden Windbell Crest Emblem suspended at upper ring apex (y = 178..198, attached to obelisk & ring!)
    vc.fill_box(cx - 5, 180, cz - 5, cx + 6, 188, cz + 6, "brass_gold")
    vc.fill_box(cx - 7, 176, cz - 7, cx + 8, 181, cz + 8, "sunflower_yellow")
    vc.fill_box(cx - 3, 188, cz - 3, cx + 4, 196, cz + 4, "bakery_amber")

    # Top Wind-Star Finial Crown (y = 208..220 -> exact 8.80m!)
    vc.fill_box(cx - 2, 208, cz - 2, cx + 3, 214, cz + 3, "brass_gold")
    vc.fill_box(cx, 208, cz, cx + 1, 220, cz + 1, "sunflower_yellow")
    vc.fill_box(cx - 6, 213, cz, cx + 7, 215, cz + 1, "brass_gold")
    vc.fill_box(cx, 213, cz - 6, cx + 1, 215, cz + 7, "brass_gold")
    vc.fill_box(cx - 1, 217, cz - 1, cx + 2, 219, cz + 2, "wind_cyan_bright")

    colliders = [
        vc.box_to_collider("monument_plaza_tier1", 5, 0, 5, w - 5, 8, d - 5, "solid"),
        vc.box_to_collider("monument_altar_core", cx - 35, 8, cz - 35, cx + 35, 128, cz + 35, "solid"),
        vc.box_to_collider("monument_brazier_fl", cx - 42, 8, cz + 30, cx - 30, 50, cz + 42, "solid"),
        vc.box_to_collider("monument_brazier_fr", cx + 30, 8, cz + 30, cx + 42, 50, cz + 42, "solid"),
        vc.box_to_collider("monument_brazier_bl", cx - 42, 8, cz - 42, cx - 30, 50, cz - 30, "solid"),
        vc.box_to_collider("monument_brazier_br", cx + 30, 8, cz - 42, cx + 42, 50, cz - 30, "solid"),
    ]
    return vc, {
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# 3. Knights Library HQ (knights_library_hq_vox) — ~10.8 x 8.0 x 6.8m (270 x 200 x 170)
# ---------------------------------------------------------------------------

def build_knights_library_hq(palette: PaletteV5) -> tuple[MonumentCanvas, dict[str, Any]]:
    w, h, d = 270, 200, 170
    vc = MonumentCanvas(w, h, d, palette, seed=1503, origin_voxel=(w * 0.5, 0.0, d * 0.5))
    cx = w // 2  # 135

    # Twin symmetrical 2.5-story library wings + central hall block
    wx0, wx1 = 18, 252   # 234 vox = 9.36m wingspan (with chimney & eaves ~10.4m)
    wz0, wz1 = 26, 108   # 82 vox = 3.28m depth
    plinth_h = 16
    gf_top = 54
    wall_top = 104

    # Central Grand Hall Core (x=88..182, z=20..118)
    hx0, hx1 = 88, 182
    hz0, hz1 = 20, 118

    # 1. Ground Plinth & 1F Dressed Sandstone Masonry (y = 0..54)
    vc.fill_ashlar_clean(wx0 - 2, 0, wz0 - 2, wx1 + 2, plinth_h, wz1 + 2, ["stone_cool_mid", "sandstone_warm", "paver_mid"], block_w=12, block_h=5)
    vc.fill_ashlar_clean(hx0 - 2, 0, hz0 - 2, hx1 + 2, plinth_h, hz1 + 2, ["stone_cool_mid", "sandstone_warm", "paver_mid"], block_w=12, block_h=5)
    vc.fill_box(wx0 - 3, plinth_h - 2, wz0 - 3, wx1 + 3, plinth_h + 1, wz1 + 3, "ivory_bone")

    vc.fill_ashlar_clean(wx0, plinth_h + 1, wz0, wx1, gf_top, wz1, ["paver_light", "paver_mid", "sandstone_warm"], block_w=12, block_h=6)
    vc.fill_ashlar_clean(hx0, plinth_h + 1, hz0, hx1, gf_top, hz1, ["paver_light", "paver_mid", "sandstone_warm"], block_w=12, block_h=6)
    # Corner stone quoins on wing corners
    for qy in range(18, gf_top, 10):
        vc.fill_box(wx0 - 1, qy, wz1 - 4, wx0 + 4, qy + 5, wz1 + 1, "ivory_bone")
        vc.fill_box(wx1 - 4, qy, wz1 - 4, wx1 + 1, qy + 5, wz1 + 1, "ivory_bone")
        vc.fill_box(wx0 - 1, qy, wz0 - 1, wx0 + 4, qy + 5, wz0 + 4, "ivory_bone")
        vc.fill_box(wx1 - 4, qy, wz0 - 1, wx1 + 1, qy + 5, wz0 + 4, "ivory_bone")

    # 2. Jetted 2.5F Half-Timbered Tall Library Wings (y = 54..104, +2 vox overhang)
    jx0, jx1 = wx0 - 2, wx1 + 2  # 16..254
    jz0, jz1 = wz0 - 2, wz1 + 2  # 24..110
    vc.fill_box(jx0, gf_top, jz0, jx1, wall_top, jz1, "plaster_cream")
    vc.fill_box(hx0 - 2, gf_top, hz0 - 2, hx1 + 2, 112, hz1 + 2, "plaster_cream")
    # Corbel timber brackets supporting 2F jetty
    for bx in range(wx0 + 4, wx1 - 2, 14):
        vc.fill_box(bx, gf_top - 4, wz1, bx + 3, gf_top, jz1, "walnut_timber")
        vc.fill_box(bx, gf_top - 4, jz0, bx + 3, gf_top, wz0, "walnut_timber")
    for bz in range(wz0 + 4, wz1 - 2, 14):
        vc.fill_box(jx0, gf_top - 4, bz, wx0, gf_top, bz + 3, "walnut_timber")
        vc.fill_box(wx1, gf_top - 4, bz, jx1, gf_top, bz + 3, "walnut_timber")

    # Half-Timber Beams & Vertical Bay Posts on Library Wings
    for ty in (gf_top, gf_top + 1, 80, wall_top - 2, wall_top - 1):
        vc.fill_box(jx0 - 1, ty, jz0 - 1, jx1 + 1, ty + 2, jz1 + 1, "walnut_timber")
    for px in (jx0 - 1, 50, 84, 184, 218, jx1 - 2):
        vc.fill_box(px, gf_top, jz0 - 1, px + 3, wall_top, jz0 + 1, "walnut_timber")
        vc.fill_box(px, gf_top, jz1 - 1, px + 3, wall_top, jz1 + 1, "walnut_timber")
    for pz in (jz0 - 1, 66, jz1 - 2):
        vc.fill_box(jx0 - 1, gf_top, pz, jx0 + 1, wall_top, pz + 3, "walnut_timber")
        vc.fill_box(jx1 - 1, gf_top, pz, jx1 + 1, wall_top, pz + 3, "walnut_timber")

    # Tall 2.5-Story Arched Library Hall Windows (两层半高挑花窗书库厅) + 1F Stone Arched Windows
    for wx_c in (34, 68, 202, 236):
        # 1F stone arched window
        vc.stamp_pointed_gothic_window("z", wx_c, 22, wz1 - 1, +1, width=14, height=26, arch_rise=7, stained_glass=False, lit=True)
        vc.stamp_pointed_gothic_window("z", wx_c, 22, wz0, -1, width=14, height=26, arch_rise=7, stained_glass=False, lit=False)
        # 2.5F tall high-ceiling library stained-glass lancets (spanning y=58..100!)
        vc.stamp_pointed_gothic_window("z", wx_c, 58, jz1 - 1, +1, width=16, height=40, arch_rise=11, stained_glass=True, mullion_div=2, frame_col="walnut_timber", arch_col_a="paver_light", arch_col_b="oak_light")
        vc.stamp_pointed_gothic_window("z", wx_c, 58, jz0, -1, width=16, height=40, arch_rise=11, stained_glass=True, mullion_div=2, frame_col="walnut_timber", arch_col_a="paver_light", arch_col_b="oak_light")
    # Side library end-wall tall lancets (-X & +X)
    for sz_c in (48, 86):
        vc.stamp_pointed_gothic_window("x", sz_c, 58, jx0, -1, width=14, height=38, arch_rise=10, stained_glass=True, frame_col="walnut_timber")
        vc.stamp_pointed_gothic_window("x", sz_c, 58, jx1 - 1, +1, width=14, height=38, arch_rise=10, stained_glass=True, frame_col="walnut_timber")

    # 3. Steep Terracotta Roofs + 4 Front Dormers + Central Cross-Hall Roof
    vc.build_clean_pitched_roof_x(
        jx0, jx1, jz0, jz1,
        eave_y=wall_top - 1, ridge_y=142,
        overhang_x=4, overhang_z=4, fill_gables=True,
        gable_plaster="plaster_cream", gable_timber="walnut_timber",
        col_ridge="brass_gold",
    )
    vc.build_clean_pitched_roof_z(
        hx0 - 2, hx1 + 2, hz0 - 2, hz1 + 2,
        eave_y=110, ridge_y=152,
        overhang_x=4, overhang_z=4, fill_gables=True,
        gable_plaster="plaster_cream", gable_timber="walnut_timber",
        col_ridge="brass_gold",
    )
    # 4 Symmetrical Library Roof Dormers
    for dx in (34, 68, 202, 236):
        vc.build_clean_dormer_z(dx, base_y=110, front_z=109, back_z=86, width=16, wall_h=14, roof_h=9, lit=True)

    # 4. Projecting Central Three-Arch Stone Portico, Grand Staircase & Heraldic Shield-Sword Pediment (z = 118..162)
    px0, px1 = 88, 182
    pz0, pz1 = hz1, 142
    # Terrace platform (y=0..12) + Broad 4-step stone staircase descending to z=156 (leaves z=156..170 clear for doormat!)
    vc.fill_ashlar_clean(px0, 0, pz0, px1, 12, pz1 + 2, ["paver_mid", "sandstone_warm", "paver_light"], block_w=8, block_h=4)
    vc.fill_box(px0 + 6, 0, pz1 + 2, px1 - 6, 9, pz1 + 6, "paver_light")
    vc.fill_box(px0 + 4, 0, pz1 + 6, px1 - 4, 6, pz1 + 10, "paver_mid")
    vc.fill_box(px0 + 2, 0, pz1 + 10, px1 - 2, 3, pz1 + 14, "sandstone_warm")
    # Flanking stair cheek stone piers with warm brass lanterns
    for lx in (px0, px1 - 8):
        vc.fill_ashlar_clean(lx, 0, pz1 + 2, lx + 8, 22, pz1 + 15, ["paver_light", "sandstone_warm"], block_w=5, block_h=4)
        vc.fill_box(lx + 1, 22, pz1 + 6, lx + 7, 25, pz1 + 12, "ivory_bone")
        vc.fill_box(lx + 2, 25, pz1 + 7, lx + 6, 30, pz1 + 11, "sunflower_yellow")
        vc.fill_box(lx + 1, 30, pz1 + 6, lx + 7, 33, pz1 + 12, "royal_navy")

    # Three-Arch Stone Portico Piers & Arches (z = 134..142, y = 12..62)
    # 4 solid stone columns framing Center Arch (116..154) and Side Arches (96..114 and 156..174)
    pier_xs = [(88, 96), (114, 122), (148, 156), (174, 182)]
    for ax0, ax1 in pier_xs:
        vc.fill_ashlar_clean(ax0, 12, pz1 - 8, ax1, 56, pz1, ["ivory_bone", "paver_light", "sandstone_warm"], block_w=5, block_h=5)
        vc.fill_box(ax0 - 1, 12, pz1 - 9, ax1 + 1, 17, pz1 + 1, "ivory_bone")
        vc.fill_box(ax0 - 1, 40, pz1 - 9, ax1 + 1, 44, pz1 + 1, "ivory_bone")
    # Solid upper entablature & carve 3 crisp round arches between piers
    vc.fill_ashlar_clean(px0, 42, pz1 - 8, px1, 62, pz1, ["paver_light", "ivory_bone", "sandstone_warm"], block_w=10, block_h=5)
    # Side roof slabs bridging portico back to central hall wall (z=118..134)
    vc.fill_box(px0, 56, pz0, px1, 62, pz1 + 1, "ivory_bone")
    vc.fill_box(px0, 12, pz0, px0 + 8, 56, pz1 - 6, "paver_light")
    vc.fill_box(px1 - 8, 12, pz0, px1, 56, pz1 - 6, "paver_light")

    for a_cx, a_hw in ((cx, 13.0), (105, 9.0), (165, 9.0)):
        arch_spring = 34
        for dx_a in range(-int(a_hw) - 1, int(a_hw) + 2):
            for vy in range(arch_spring, 58):
                dist_a = math.hypot(dx_a, vy - arch_spring)
                if dist_a <= a_hw:
                    vc.carve_box(a_cx + dx_a, vy, pz1 - 8, a_cx + dx_a + 1, vy + 1, pz1 + 1)
                elif dist_a <= a_hw + 2.2:
                    col = "ivory_bone" if int(math.atan2(vy - arch_spring, dx_a) * 5) % 2 == 0 else "brass_gold"
                    vc.fill_box(a_cx + dx_a, vy, pz1 - 1, a_cx + dx_a + 1, vy + 1, pz1 + 2, col)

    # Recessed Grand Double Oak Entrance Doors inside Portico (wall_z = 118)
    vc.stamp_double_door_z(cx, 12, hz1, +1, width=28, height=44, arched=True, frame_col="ivory_bone", arch_col_a="paver_light", arch_col_b="brass_gold", stone_steps=False)

    # 2F Portico Balcony Balustrade (y = 62..74) + Heraldic Pediment Gable (z = 118..138, y = 96..138)
    vc.fill_box(px0 - 1, 62, pz1 - 1, px1 + 1, 65, pz1 + 2, "ivory_bone")
    for bx in range(px0 + 4, px1 - 2, 6):
        vc.fill_box(bx, 65, pz1 - 1, bx + 2, 72, pz1 + 1, "paver_light")
    vc.fill_box(px0 - 1, 72, pz1 - 1, px1 + 1, 75, pz1 + 2, "ivory_bone")
    # Balcony tall arched portal window on z=118
    vc.stamp_pointed_gothic_window("z", cx, 66, hz1, +1, width=22, height=34, arch_rise=9, stained_glass=True, mullion_div=3, frame_col="ivory_bone")

    # Projecting Triangular Heraldic Gable Pediment above Balcony (z = 118..134, y = 100..140)
    ped_z0, ped_z1 = hz1, 134
    for py in range(100, 140):
        frac = 1.0 - (py - 100) / 40.0
        phw = max(2, int(round(frac * 44)))
        vc.fill_box(cx - phw, py, ped_z0, cx + phw, py + 1, ped_z1, "plaster_cream")
        vc.fill_box(cx - phw - 2, py, ped_z0, cx - phw + 2, py + 1, ped_z1 + 2, "terracotta_mid")
        vc.fill_box(cx + phw - 2, py, ped_z0, cx + phw + 2, py + 1, ped_z1 + 2, "terracotta_mid")
        vc.fill_box(cx - phw - 1, py, ped_z1, cx - phw + 2, py + 1, ped_z1 + 2, "ivory_bone")
        vc.fill_box(cx + phw - 2, py, ped_z1, cx + phw + 1, py + 1, ped_z1 + 2, "ivory_bone")
    vc.fill_box(cx - 46, 98, ped_z1, cx + 46, 101, ped_z1 + 2, "ivory_bone")

    # Sculpted Knights Sword + Shield + Windbell Emblem on Pediment Face (cx=135, cy=117, z=134)
    sh_cy = 117
    # Crossed/vertical Silver Greatsword behind Heraldic Shield
    vc.fill_box(cx - 2, sh_cy - 14, ped_z1, cx + 3, sh_cy + 16, ped_z1 + 2, "silver_steel_hi")
    vc.fill_box(cx - 9, sh_cy + 7, ped_z1 + 1, cx + 10, sh_cy + 9, ped_z1 + 3, "brass_gold")
    vc.fill_box(cx - 2, sh_cy + 14, ped_z1 + 1, cx + 3, sh_cy + 17, ped_z1 + 3, "brass_gold")
    # Blue-Gold Heraldic Shield & Windbell Crest in front
    for dx_s in range(-10, 11):
        for dy_s in range(-10, 9):
            if dy_s >= 0:
                in_sh = abs(dx_s) <= 9
                is_rim = abs(dx_s) >= 8 or dy_s >= 7
            else:
                max_x = max(0, int(round(9.5 * (1.0 + dy_s / 11.0))))
                in_sh = abs(dx_s) <= max_x
                is_rim = abs(dx_s) >= max(0, max_x - 1) or dy_s <= -9
            if in_sh:
                col = "brass_gold" if is_rim else "royal_navy"
                vc.fill_box(cx + dx_s, sh_cy + dy_s, ped_z1 + 2, cx + dx_s + 1, sh_cy + dy_s + 1, ped_z1 + 4, col)
    # Windbell emblem at shield center
    vc.fill_box(cx - 2, sh_cy - 2, ped_z1 + 4, cx + 3, sh_cy + 4, ped_z1 + 5, "sunflower_yellow")
    vc.fill_box(cx - 4, sh_cy - 4, ped_z1 + 4, cx + 5, sh_cy - 2, ped_z1 + 5, "bakery_amber")
    vc.fill_box(cx, sh_cy - 5, ped_z1 + 4, cx + 1, sh_cy - 4, ped_z1 + 5, "wind_cyan_bright")

    # 5. Main Ridge Large Bronze & Glass Skylight Dome Lantern Pavilion (主脊青铜/玻璃采光穹顶灯笼阁, y = 136..200)
    dom_cz = 66
    xs_d, zs_d = np.ogrid[0:w, 0:d]
    r_dom = np.hypot(xs_d - cx, zs_d - dom_cz)
    ang_d = np.arctan2(zs_d - dom_cz, xs_d - cx)
    # Octagonal/circular stone & dark-bronze drum base (y = 134..162)
    drum_mask = r_dom <= 25.0
    for y in range(134, 162):
        if y in (134, 135, 160, 161):
            col_arr = np.full((w, d), vc.c("ivory_bone"), dtype=np.int16)
        elif y < 144:
            col_arr = np.full((w, d), vc.c("paver_light"), dtype=np.int16)
        else:
            # 8 dark bronze ribs separating 8 glowing glass skylight bays!
            is_rib = np.abs(np.sin(ang_d * 4.0)) < 0.22
            col_arr = np.where(is_rib, vc.c("slime_teal_dark"), vc.c("wind_cyan_bright" if y % 5 != 0 else "sky_dress_blue")).astype(np.int16)
            if 148 <= y <= 156:
                col_arr = np.where((~is_rib) & (r_dom >= 22.0), vc.c("sunflower_yellow" if y % 2 == 0 else "wind_cyan_bright"), col_arr)
        vc.grid[:, y, :][drum_mask] = col_arr[drum_mask]

    # Ribbed Hemispherical Oxidized-Bronze & Glass Skylight Dome (y = 162..188)
    for y in range(162, 188):
        t = (y - 162) / 26.0
        r_shell = 26.5 * math.cos(t * math.pi * 0.46)
        dome_mask = r_dom <= r_shell
        is_rib = np.abs(np.sin(ang_d * 4.0)) < 0.20
        is_band = (y in (162, 163, 174, 185, 186))
        dcols = np.where(is_band, vc.c("brass_gold"), np.where(is_rib, vc.c("slime_teal_dark"), vc.c("slime_teal" if t > 0.5 else "wind_cyan_bright"))).astype(np.int16)
        vc.grid[:, y, :][dome_mask] = dcols[dome_mask]

    # Dome Crown Cupola & Golden Windbell Finial (y = 186..200 -> exact 8.00m!)
    vc.fill_box(cx - 5, 186, dom_cz - 5, cx + 6, 191, dom_cz + 6, "brass_gold")
    vc.build_windbell_spire_crown(cx, dom_cz, base_y=190, top_y=200, cross_span=6)

    # 6. Fluttering Blue-Gold Knights Banner Flags (迎风飘扬蓝金骑士团立旗)
    # Two tall balcony parapet standards + two ground terrace standards (100% solid connection to poles!)
    def build_tall_banner_standard(bx: int, bz: int, y_bot: int, y_top: int, banner_len: int, wave_dir_x: int) -> None:
        vc.fill_box(bx - 1, y_bot, bz - 1, bx + 2, y_top, bz + 2, "walnut_timber")
        vc.fill_box(bx - 2, y_top, bz - 2, bx + 3, y_top + 3, bz + 3, "brass_gold")
        vc.fill_box(bx, y_top + 3, bz, bx + 1, y_top + 7, bz + 1, "sunflower_yellow")
        # Horizontal crossbar extending in wave_dir_x
        bar_x0 = bx if wave_dir_x > 0 else bx - 16
        bar_x1 = bx + 17 if wave_dir_x > 0 else bx + 1
        vc.fill_box(bar_x0, y_top - 4, bz, bar_x1, y_top - 2, bz + 1, "brass_gold")
        # Fluttering wave-curved swallowtail banner attached continuously from crossbar & hoist edge
        for dy_b in range(banner_len):
            vy = y_top - 4 - dy_b
            # Gentle sinusoidal wind ripple in Z as it hangs down
            z_rip = int(round(math.sin(dy_b * 0.16) * 2.0))
            notch_cut = max(0, (dy_b - (banner_len - 10)))
            for u in range(1, 15):
                if notch_cut > 0 and abs(u - 7.5) < notch_cut * 0.7:
                    continue
                fx = bx + wave_dir_x * u
                fz = bz + z_rip
                is_trim = (u in (1, 14)) or (dy_b <= 1) or (notch_cut > 0 and abs(u - 7.5) <= notch_cut * 0.7 + 1.2)
                is_emblem = (10 <= dy_b <= 22) and (5 <= u <= 10)
                if is_emblem:
                    bcol = "sunflower_yellow" if (13 <= dy_b <= 19 and 6 <= u <= 9) else "brass_gold"
                elif is_trim:
                    bcol = "brass_gold"
                else:
                    bcol = "royal_navy" if (u <= 3 or u >= 12) else "sky_dress_blue"
                vc.fill_box(fx, vy, fz, fx + 1, vy + 1, fz + 2, bcol)

    # Balcony parapet tall banners (y=72..134)
    build_tall_banner_standard(px0 + 4, pz1, 72, 132, 38, -1)
    build_tall_banner_standard(px1 - 5, pz1, 72, 132, 38, +1)
    # Ground terrace flanking banners (y=0..82)
    build_tall_banner_standard(px0 - 10, pz1 + 6, 0, 82, 36, -1)
    build_tall_banner_standard(px1 + 9, pz1 + 6, 0, 82, 36, +1)

    # 7. Thick Left-Side Stone Masonry Chimney (x = 4..22, z = 54..74, top_y = 172 -> 6.88m)
    chimney_top_pos = vc.build_chimney(4, 54, 22, 74, top_y=172, base_y=0)
    # Extra battered stone shoulder anchoring chimney cleanly into left wing
    vc.fill_ashlar_clean(2, 0, 52, 22, 56, 76, ["stone_cool_mid", "sandstone_warm", "paver_mid"], block_w=6, block_h=4)

    colliders = [
        vc.box_to_collider("knights_wings", wx0, 0, wz0, wx1, wall_top, wz1, "solid"),
        vc.box_to_collider("knights_central_hall", hx0, 0, hz0, hx1, 112, hz1, "solid"),
        vc.box_to_collider("knights_portico_terrace", px0, 0, hz1, px1, 62, pz1 + 14, "solid"),
        vc.box_to_collider("knights_left_chimney", 4, 0, 54, 22, 172, 74, "solid"),
    ]
    return vc, {
        "hub_local_pos": None,
        "chimney_top_pos": chimney_top_pos,
        "door_local_pos": [0.0, 0.0, round((165.0 - d * 0.5) * VOXEL_SIZE_M, 4)],
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# 4. Alchemy Observatory (alchemy_observatory_vox) — ~6.2 x 9.6 x 6.2m (155 x 240 x 155)
# ---------------------------------------------------------------------------

def build_alchemy_observatory(palette: PaletteV5) -> tuple[MonumentCanvas, dict[str, Any]]:
    w, h, d = 155, 240, 155
    vc = MonumentCanvas(w, h, d, palette, seed=1504, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # Cylindrical main stone tower shifted slightly right (+X) so left (-X) houses 1F Alchemy Furnace & Chimney
    cx_t, cz_t = 90, 78
    xs, zs = np.ogrid[0:w, 0:d]
    dist_t = np.hypot(xs - cx_t, zs - cz_t)
    ang_t = np.arctan2(zs - cz_t, xs - cx_t)

    # 1. Cylindrical Thick Stone Main Tower (y = 0..146)
    shaft_top = 146
    plinth_h = 18
    for y in range(0, shaft_top):
        if y < plinth_h:
            r_cur = 39.0 - (y / plinth_h) * 5.0
            if y >= plinth_h - 2:
                r_cur += 1.5
        else:
            r_cur = 33.0
            if y in (62, 63, 102, 103, 143, 144, 145):
                r_cur += 1.5

        mask = dist_t <= r_cur
        course = y // 6
        az_bin = np.floor((ang_t + math.pi) / (2.0 * math.pi) * 16.0 + (course % 2) * 0.5).astype(np.int32)
        hstone = _hash_3d(az_bin, np.array([[course]]), np.array([[0]]), vc.seed)
        if y < plinth_h:
            pids = np.array([vc.c("stone_cool_mid"), vc.c("sandstone_warm"), vc.c("paver_mid")], dtype=np.int16)
            cols = np.full((w, d), vc.c("ivory_bone"), dtype=np.int16) if y >= plinth_h - 2 else pids[hstone % 3]
        elif y in (62, 63, 102, 103, 144, 145):
            cols = np.full((w, d), vc.c("ivory_bone"), dtype=np.int16)
        else:
            pids = np.array([vc.c("paver_light"), vc.c("paver_mid"), vc.c("sandstone_warm")], dtype=np.int16)
            cols = pids[hstone % 3]
        vc.grid[:, y, :][mask] = cols[mask]

    # 4 Diagonal Stone Buttress Ribs rising up cylinder shaft (y = 0..144)
    for deg in (45, 135, 225, 315):
        rad_a = math.radians(deg)
        bx = int(round(cx_t + math.cos(rad_a) * 33.5))
        bz = int(round(cz_t + math.sin(rad_a) * 33.5))
        vc.fill_ashlar_clean(bx - 3, 0, bz - 3, bx + 4, 144, bz + 4, ["paver_light", "ivory_bone"], block_w=4, block_h=6)

    # Tower Front Arched Stone Portal (+Z at cx_t=90, z=110..124) & Curved Steps
    vc.fill_ashlar_clean(cx_t - 15, 0, cz_t + 30, cx_t + 16, 48, cz_t + 40, ["paver_light", "sandstone_warm"], block_w=6, block_h=5)
    vc.build_clean_pitched_roof_z(cx_t - 15, cx_t + 16, cz_t + 30, cz_t + 40, eave_y=47, ridge_y=60, overhang_x=2, overhang_z=2, col_dark="slime_teal_dark", col_mid="slime_teal", col_bright="wind_cyan_bright", col_ridge="brass_gold")
    vc.fill_box(cx_t - 16, 0, cz_t + 40, cx_t + 17, 5, cz_t + 44, "paver_light")
    vc.fill_box(cx_t - 18, 0, cz_t + 44, cx_t + 19, 2, cz_t + 48, "sandstone_warm")
    vc.stamp_double_door_z(cx_t, 5, cz_t + 39, +1, width=18, height=34, arched=True, frame_col="ivory_bone", arch_col_a="paver_light", arch_col_b="brass_gold", stone_steps=False)

    # Arched glowing alchemy/astral windows around tower shaft
    vc.stamp_pointed_gothic_window("z", cx_t, 70, cz_t + 32, +1, width=12, height=26, arch_rise=7, stained_glass=False, lit=True)
    vc.stamp_pointed_gothic_window("z", cx_t, 70, cz_t - 32, -1, width=12, height=26, arch_rise=7, stained_glass=True)
    vc.stamp_pointed_gothic_window("x", cz_t, 70, cx_t + 32, +1, width=12, height=26, arch_rise=7, stained_glass=False, lit=True)
    vc.stamp_pointed_gothic_window("x", cz_t, 114, cx_t + 32, +1, width=10, height=22, arch_rise=6, stained_glass=True)
    vc.stamp_pointed_gothic_window("z", cx_t, 114, cz_t + 32, +1, width=10, height=22, arch_rise=6, stained_glass=True)

    # Rear Astral Herbalist Conservatory Porch (-Z wing: x=68..112, z=20..52, y=0..56) giving rich 360 silhouette
    vc.fill_ashlar_clean(68, 0, 20, 112, 14, 52, ["stone_cool_mid", "sandstone_warm", "paver_mid"], block_w=8, block_h=5)
    vc.fill_ashlar_clean(69, 14, 21, 111, 46, 52, ["paver_light", "paver_mid"], block_w=8, block_h=6)
    vc.fill_box(68, 45, 20, 112, 48, 52, "ivory_bone")
    vc.build_clean_pitched_roof_z(
        69, 111, 21, 52, eave_y=48, ridge_y=64, overhang_x=2, overhang_z=2,
        fill_gables=True, gable_plaster="paver_light", gable_timber="walnut_timber",
        col_dark="slime_teal_dark", col_mid="slime_teal", col_bright="wind_cyan_bright", col_ridge="brass_gold",
    )
    vc.stamp_pointed_gothic_window("z", cx_t, 18, 21, -1, width=16, height=24, arch_rise=6, stained_glass=True)

    # 2. 1F Alchemy Furnace & Chimney Side Hall (-X wing: x=14..70, z=48..106)
    ax0, ax1 = 14, 72
    az0, az1 = 48, 106
    vc.fill_ashlar_clean(ax0 - 1, 0, az0 - 1, ax1, 14, az1 + 1, ["stone_cool_mid", "sandstone_warm", "paver_mid"], block_w=8, block_h=5)
    vc.fill_ashlar_clean(ax0, 14, az0, ax1, 52, az1, ["paver_light", "paver_mid", "sandstone_warm"], block_w=8, block_h=6)
    vc.fill_box(ax0 - 1, 50, az0 - 1, ax1, 53, az1 + 1, "ivory_bone")
    vc.build_clean_pitched_roof_x(
        ax0, ax1, az0, az1,
        eave_y=52, ridge_y=76,
        overhang_x=3, overhang_z=3, fill_gables=True,
        gable_plaster="paver_light", gable_timber="walnut_timber",
        col_ridge="brass_gold",
    )
    # Glowing potion-lab workshop window + outdoor alchemy workbench with glowing vials & brass alembic
    vc.stamp_pointed_gothic_window("z", 46, 20, az1 - 1, +1, width=14, height=24, arch_rise=6, stained_glass=False, lit=True)
    # Outdoor timber alchemy shelf table (x=34..58, z=106..115, y=0..15)
    vc.fill_box(34, 0, 106, 37, 13, 115, "walnut_timber")
    vc.fill_box(55, 0, 106, 58, 13, 115, "walnut_timber")
    vc.fill_box(33, 13, 106, 59, 15, 116, "oak_mid")
    # Colorful potion bottles & brass alembic coil on bench
    vc.fill_box(37, 15, 108, 40, 20, 111, "wind_cyan_bright")
    vc.fill_box(38, 20, 109, 39, 22, 110, "ivory_bone")
    vc.fill_box(43, 15, 109, 46, 19, 112, "flower_pink")
    vc.fill_box(49, 15, 108, 54, 21, 113, "brass_gold")
    vc.fill_box(51, 21, 110, 52, 24, 111, "bakery_amber")

    # Built-in Exterior Stone Alchemy Furnace & Tall Chimney Stack (x=8..28, z=56..76, top_y=118)
    vc.fill_ashlar_clean(6, 0, 54, 28, 32, 78, ["stone_cool_mid", "sandstone_warm", "paver_mid"], block_w=6, block_h=4)
    vc.fill_box(5, 31, 53, 29, 34, 79, "paver_light")
    # Recessed glowing furnace firebox facing +Z (z=75..78, x=11..23, y=2..22)
    vc.carve_box(11, 4, 74, 23, 22, 79)
    vc.fill_box(11, 4, 71, 23, 22, 74, "roast_ink")
    vc.fill_box(13, 5, 73, 21, 13, 75, "terracotta_bright")
    vc.fill_box(14, 7, 74, 20, 14, 76, "bakery_amber")
    vc.fill_box(15, 9, 74, 19, 12, 76, "sunflower_yellow")
    # Iron furnace grate bars
    for gx in (13, 17, 21):
        vc.fill_box(gx, 4, 77, gx + 1, 20, 78, "slate_charcoal")
    chimney_top_pos = vc.build_chimney(9, 57, 25, 73, top_y=118, base_y=33)

    # 3. 2F Cantilevered Wood-Stone Stargazing Corridor Balcony (二层悬挑木石观星回廊阳台, y = 104..126)
    bal_y = 104
    r_bal_in = 32.0
    r_bal_out = 53.0  # Diameter ~4.24m cantilevered deck!
    # 12 radial diagonal walnut-and-stone knee-brace brackets
    for deg in range(0, 360, 30):
        rad_a = math.radians(deg)
        ca, sa = math.cos(rad_a), math.sin(rad_a)
        vc.draw_line_3d(
            (cx_t + ca * (r_bal_in - 1), bal_y - 8, cz_t + sa * (r_bal_in - 1)),
            (cx_t + ca * (r_bal_out - 2), bal_y, cz_t + sa * (r_bal_out - 2)),
            1.1, "walnut_timber",
        )
    # Balcony floor slab (wood planks framed by stone outer ring)
    deck_mask = (dist_t >= r_bal_in) & (dist_t <= r_bal_out)
    plank_ring = np.where((ang_t * 16).astype(np.int32) % 2 == 0, vc.c("oak_mid"), vc.c("oak_light")).astype(np.int16)
    stone_rim = dist_t >= r_bal_out - 3.5
    vc.grid[:, bal_y, :][deck_mask] = vc.c("walnut_timber")
    vc.grid[:, bal_y + 1, :][deck_mask] = vc.c("walnut_timber")
    vc.grid[:, bal_y + 2, :][deck_mask] = np.where(stone_rim, vc.c("ivory_bone"), plank_ring)[deck_mask]

    # Balcony posts + railing + 8 glowing cyan astral balcony lamps
    for deg in range(0, 360, 15):
        rad_a = math.radians(deg)
        px = int(round(cx_t + math.cos(rad_a) * (r_bal_out - 1.5)))
        pz = int(round(cz_t + math.sin(rad_a) * (r_bal_out - 1.5)))
        if deg % 45 == 0:
            vc.fill_box(px - 2, bal_y + 3, pz - 2, px + 3, bal_y + 14, pz + 3, "paver_light")
            vc.fill_box(px - 1, bal_y + 14, pz - 1, px + 2, bal_y + 18, pz + 2, "wind_cyan_bright")
            vc.fill_box(px - 2, bal_y + 18, pz - 2, px + 3, bal_y + 20, pz + 3, "brass_gold")
        else:
            vc.fill_box(px - 1, bal_y + 3, pz - 1, px + 2, bal_y + 11, pz + 2, "oak_mid")
    rail_mask = (dist_t >= r_bal_out - 2.6) & (dist_t <= r_bal_out)
    for y in (bal_y + 11, bal_y + 12):
        vc.grid[:, y, :][rail_mask] = vc.c("walnut_timber")

    # Prominent Brass Equatorial Telescope mounted solidly on front-right cantilevered balcony! (x=122, z=106)
    tel_x, tel_z, tel_y = 122, 108, bal_y + 3
    # Sturdy 3-leg walnut & brass tripod anchored solidly into deck planks
    vc.draw_line_3d((tel_x - 6, tel_y, tel_z - 5), (tel_x, tel_y + 13, tel_z), 0.9, "walnut_timber")
    vc.draw_line_3d((tel_x + 6, tel_y, tel_z - 3), (tel_x, tel_y + 13, tel_z), 0.9, "walnut_timber")
    vc.draw_line_3d((tel_x, tel_y, tel_z + 6), (tel_x, tel_y + 13, tel_z), 0.9, "walnut_timber")
    vc.fill_box(tel_x - 2, tel_y + 12, tel_z - 2, tel_x + 3, tel_y + 16, tel_z + 3, "brass_gold")
    # Long gleaming brass telescope barrel angled upward toward (+X, +Y, +Z)
    vc.draw_line_3d((tel_x - 7, tel_y + 11, tel_z - 7), (tel_x + 12, tel_y + 26, tel_z + 10), 2.1, "brass_gold")
    vc.draw_line_3d((tel_x + 7, tel_y + 22, tel_z + 6), (tel_x + 14, tel_y + 28, tel_z + 12), 2.6, "sunflower_yellow")
    # Glowing cyan glass objective lens at telescope aperture
    vc.fill_box(tel_x + 13, tel_y + 26, tel_z + 11, tel_x + 16, tel_y + 29, tel_z + 14, "wind_cyan_bright")

    # 4. Palette Teal / Oxidized-Copper Conical Spire Pavilion (顶部青蓝/铜绿尖顶阁, y = 146..196)
    # Rafters under spire eaves
    for deg in range(0, 360, 20):
        rad_a = math.radians(deg)
        ca, sa = math.cos(rad_a), math.sin(rad_a)
        vc.draw_line_3d((cx_t + ca * 31, 144, cz_t + sa * 31), (cx_t + ca * 41, 146, cz_t + sa * 41), 0.9, "walnut_timber")

    spire_base_y = 146
    spire_plat_y = 192
    for y in range(spire_base_y, spire_plat_y + 1):
        t = (y - spire_base_y) / (spire_plat_y - spire_base_y)
        r_cone = 42.0 * (1.0 - t) + 15.0 * t
        if (y - spire_base_y) % 6 == 0:
            r_cone += 1.0
        # 12 raised radial ribs
        is_rib = np.cos(ang_t * 12.0) > 0.55
        r_eff = r_cone + np.where(is_rib, 0.9, 0.0)
        shell = dist_t <= r_eff
        tier = (y - spire_base_y) // 6
        tile_col = vc.c("slime_teal_dark" if tier % 3 == 0 else ("slime_teal" if tier % 2 == 0 else "sky_dress_blue"))
        cols = np.where(is_rib, vc.c("royal_navy" if y < 186 else "brass_gold"), tile_col).astype(np.int16)
        if y in (146, 147, 170, 191, 192):
            cols = np.where(dist_t >= r_cone - 1.6, vc.c("brass_gold"), cols)
        vc.grid[:, y, :][shell] = cols[shell]

    # 4 Gabled Observatory Dormer Lucarnes emerging from Teal Spire (y=154..176)
    for lx, lz, dir_ax in ((cx_t, cz_t + 32, "z+"), (cx_t, cz_t - 32, "z-"), (cx_t + 32, cz_t, "x+"), (cx_t - 32, cz_t, "x-")):
        vc.fill_box(lx - 6, 154, lz - 6, lx + 7, 168, lz + 7, "ivory_bone")
        vc.fill_box(lx - 3, 156, lz - 3, lx + 4, 166, lz + 4, "wind_cyan_bright")
        vc.fill_box(lx - 7, 168, lz - 7, lx + 8, 172, lz + 8, "brass_gold")
        vc.fill_box(lx - 4, 172, lz - 4, lx + 5, 176, lz + 5, "slime_teal_dark")

    # 5. Rooftop Gilded Double-Ring Armillary Sphere (屋顶鎏金双环浑天星象仪, y = 192..240 -> exact 9.60m!)
    # Rooftop observatory terrace collar + brass parapet ring (y=192..198)
    plat_mask = dist_t <= 17.5
    for y in range(192, 195):
        vc.grid[:, y, :][plat_mask] = vc.c("brass_gold")
    rail_top = (dist_t >= 15.5) & (dist_t <= 17.5)
    for y in range(195, 198):
        vc.grid[:, y, :][rail_top] = vc.c("sunflower_yellow")

    # Heavy 4-leg bronze cradle pedestal supporting the giant double-ring armillary sphere (y=194..204)
    arm_cy = 218
    for sx_l, sz_l in ((-8, -8), (8, -8), (-8, 8), (8, 8)):
        vc.draw_line_3d((cx_t + sx_l, 194, cz_t + sz_l), (cx_t, 204, cz_t), 1.3, "brass_gold")
    vc.fill_box(cx_t - 4, 194, cz_t - 4, cx_t + 5, 201, cz_t + 5, "slime_teal_dark")

    # Outer Meridian Brass Ring (in XY plane, R=20, thickness 3 vox, reaching y=238..240!)
    r_out_ring = 20.0
    for dx_a in range(-22, 23):
        for dy_a in range(-22, 23):
            da = math.hypot(dx_a, dy_a)
            if r_out_ring - 2.6 <= da <= r_out_ring + 0.6:
                is_edge = da >= r_out_ring - 0.5 or da <= r_out_ring - 1.8
                col = "brass_gold" if is_edge else "sunflower_yellow"
                vc.fill_box(cx_t + dx_a, arm_cy + dy_a, cz_t - 1, cx_t + dx_a + 1, arm_cy + dy_a + 1, cz_t + 2, col)

    # Second Tilted Outer Ecliptic Ring (tilted ~52 deg around Y & Z so both rings clearly read in 3D!)
    steps_ring = 140
    for s in range(steps_ring):
        th = (s / steps_ring) * 2.0 * math.pi
        # Circle in XZ tilted 48 deg around X and 25 deg around Z
        rx0 = math.cos(th) * 16.5
        rz0 = math.sin(th) * 16.5
        # Tilt around X by 50 deg
        ang_x = math.radians(50.0)
        ry1 = -rz0 * math.sin(ang_x)
        rz1 = rz0 * math.cos(ang_x)
        # Tilt around Z by 28 deg
        ang_z = math.radians(28.0)
        rx2 = rx0 * math.cos(ang_z) - ry1 * math.sin(ang_z)
        ry2 = rx0 * math.sin(ang_z) + ry1 * math.cos(ang_z)
        px = int(round(cx_t + rx2))
        py = int(round(arm_cy + ry2))
        pz = int(round(cz_t + rz1))
        vc.fill_box(px - 1, py - 1, pz - 1, px + 2, py + 2, pz + 2, "bakery_amber" if s % 8 != 0 else "wind_cyan_bright")

    # Solid Polar Axis Shaft & Central Glowing Celestial Astral Orb (zero floating voxels!)
    vc.draw_line_3d((cx_t - 12, arm_cy - 16, cz_t), (cx_t + 12, arm_cy + 16, cz_t), 1.0, "brass_gold")
    for dx_c in range(-5, 6):
        for dy_c in range(-5, 6):
            for dz_c in range(-5, 6):
                dc = math.sqrt(dx_c * dx_c + dy_c * dy_c + dz_c * dz_c)
                if dc <= 4.6:
                    col = "wind_cyan_bright" if dc <= 2.8 else ("sky_dress_blue" if abs(dy_c) >= 2 else "brass_gold")
                    vc._set_vox(cx_t + dx_c, arm_cy + dy_c, cz_t + dz_c, col)
    # Top zenith finial tip on outer ring apex (y = 238..240 -> exact 9.60m!)
    vc.fill_box(cx_t - 1, 237, cz_t - 1, cx_t + 2, 240, cz_t + 2, "sunflower_yellow")

    colliders = [
        vc.box_to_collider("observatory_main_tower", cx_t - 35, 0, cz_t - 35, cx_t + 35, shaft_top, cz_t + 35, "solid"),
        vc.box_to_collider("observatory_alchemy_annex", 6, 0, az0 - 1, ax1, 53, az1 + 10, "solid"),
        vc.box_to_collider("observatory_rear_conservatory", 68, 0, 20, 112, 48, 52, "solid"),
        vc.box_to_collider("observatory_front_steps", cx_t - 18, 0, cz_t + 34, cx_t + 19, 48, cz_t + 48, "solid"),
    ]
    return vc, {
        "hub_local_pos": None,
        "chimney_top_pos": chimney_top_pos,
        "door_local_pos": [
            round((cx_t - w * 0.5) * VOXEL_SIZE_M, 4),
            0.0,
            round((cz_t + 57 - d * 0.5) * VOXEL_SIZE_M, 4),
        ],
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# Registry & Build Driver
# ---------------------------------------------------------------------------

BUILDING_SPECS: list[dict[str, Any]] = [
    {"id": "grand_cathedral_vox", "display_name": "晨风大圣堂", "builder": build_grand_cathedral},
    {"id": "windbell_monument_vox", "display_name": "风铃守望纪念碑", "builder": build_windbell_monument},
    {"id": "knights_library_hq_vox", "display_name": "晨风骑士团与大图书馆", "builder": build_knights_library_hq},
    {"id": "alchemy_observatory_vox", "display_name": "炼金工坊与星象塔", "builder": build_alchemy_observatory},
]


def build_r15_monuments(only_ids: set[str] | None = None) -> list[dict[str, Any]]:
    from voxel_mesh_core import VOXEL_SIZE_M as CORE_VOXEL_SIZE, build_and_export_voxel_glb, load_palette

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
            voxel_size_m=CORE_VOXEL_SIZE,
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

        tris = int(meta["mesh_stats"]["triangles"])
        cap = TRI_BUDGETS[aid]
        assert tris <= cap, f"{aid}: triangles {tris:,} exceeds cap {cap:,}"

        meta["max_srgb"] = max_srgb
        meta["build_time_s"] = elapsed
        out_glb.with_suffix(".meta.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")

        results.append(meta)
        print(
            f"[OK] {aid:<24} | vox={meta['voxel_count']:>9,} | tris={tris:>7,} / {cap:,} "
            f"| size={meta['size_m']} | srgb<={max_srgb} | oop={meta['mesh_stats']['out_of_palette']} | {elapsed:.3f}s"
        )

    print(f"\nBuilt {len(results)} Round 15 monuments in {time.perf_counter() - t_total:.3f}s")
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
        scene.render.resolution_x = 900
        scene.render.resolution_y = 700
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
        sun_data.energy = 2.70
        sun_data.color = (1.0, 0.95, 0.86)
        sun_data.angle = math.radians(2.0)
        sun_obj = bpy.data.objects.new("WarmSun", sun_data)
        scene.collection.objects.link(sun_obj)
        sun_obj.rotation_euler = (math.radians(42.0), math.radians(18.0), math.radians(32.0))

        fill_data = bpy.data.lights.new("SkyFill", type="SUN")
        fill_data.energy = 0.80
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
            bsdf.inputs["Base Color"].default_value = (0.62, 0.67, 0.59, 1.0)
            bsdf.inputs["Roughness"].default_value = 0.95
        plane.data.materials.append(mat)

    def frame_camera(bmin: Vector, bmax: Vector, view_dir: Vector, zoom_factor: float = 1.08) -> None:
        center = (bmin + bmax) * 0.5
        ext = bmax - bmin
        radius = max(0.3, ext.length * 0.5)
        cam_data = bpy.data.cameras.new("AuditCam")
        cam_data.lens = 48.0
        cam_data.clip_start = 0.02
        cam_data.clip_end = 600.0
        cam_obj = bpy.data.objects.new("AuditCam", cam_data)
        bpy.context.scene.collection.objects.link(cam_obj)
        bpy.context.scene.camera = cam_obj
        dist = radius / math.sin(math.radians(17.5)) * zoom_factor
        cam_obj.location = center + view_dir.normalized() * dist
        direction = center - cam_obj.location
        cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    view_dirs = {
        "grand_cathedral_vox": (Vector((0.64, -1.0, 0.48)), 1.04),
        "windbell_monument_vox": (Vector((0.58, -1.0, 0.48)), 1.05),
        "knights_library_hq_vox": (Vector((-0.62, -1.0, 0.50)), 1.04),
        "alchemy_observatory_vox": (Vector((-0.48, -1.0, 0.50)), 1.05),
    }

    for idx, spec in enumerate(BUILDING_SPECS):
        aid = spec["id"]
        glb_path = BUILDINGS_OUT_DIR / f"{aid}.glb"
        reset_scene()
        bmin, bmax = import_glb_and_bbox(glb_path)
        fix_materials()
        span = max(8.0, (bmax - bmin).length * 4.0)
        add_ground_plane(bmin.z - 0.002, span)
        vdir, zf = view_dirs[aid]
        frame_camera(bmin, bmax, vdir, zoom_factor=zf)
        bpy.context.scene.render.filepath = str(tiles_dir / f"{idx:02d}_{aid}.png")
        bpy.ops.render.render(write_still=True)

    # Panel 4: Cathedral Rear Apse & Flying Buttresses + Observatory Close-Up
    reset_scene()
    c_min, c_max = import_glb_and_bbox(BUILDINGS_OUT_DIR / "grand_cathedral_vox.glb", (0.0, 0.0, 0.0))
    fix_materials()
    add_ground_plane(-0.002, 80.0)
    frame_camera(c_min, c_max, Vector((-0.72, 1.0, 0.46)), zoom_factor=1.02)
    bpy.context.scene.render.filepath = str(tiles_dir / "04_cathedral_apse_buttresses.png")
    bpy.ops.render.render(write_still=True)

    # Panel 5: True 1:1 Scale Skyline & Grounding Comparison across all 4 Round 15 Monuments
    reset_scene()
    b0_min, b0_max = import_glb_and_bbox(BUILDINGS_OUT_DIR / "grand_cathedral_vox.glb", (-12.5, 0.0, 0.0))
    b1_min, b1_max = import_glb_and_bbox(BUILDINGS_OUT_DIR / "alchemy_observatory_vox.glb", (-1.5, 0.0, 0.0))
    b2_min, b2_max = import_glb_and_bbox(BUILDINGS_OUT_DIR / "windbell_monument_vox.glb", (6.5, 0.0, 0.0))
    b3_min, b3_max = import_glb_and_bbox(BUILDINGS_OUT_DIR / "knights_library_hq_vox.glb", (16.0, 0.0, 0.0))
    all_min = Vector((min(b0_min.x, b1_min.x, b2_min.x, b3_min.x), min(b0_min.y, b1_min.y, b2_min.y, b3_min.y), 0.0))
    all_max = Vector((max(b0_max.x, b1_max.x, b2_max.x, b3_max.x), max(b0_max.y, b1_max.y, b2_max.y, b3_max.y), max(b0_max.z, b1_max.z, b2_max.z, b3_max.z)))
    fix_materials()
    add_ground_plane(-0.002, 140.0)
    frame_camera(all_min, all_max, Vector((0.28, -1.0, 0.28)), zoom_factor=0.88)
    bpy.context.scene.render.filepath = str(tiles_dir / "05_skyline_scale_check.png")
    bpy.ops.render.render(write_still=True)


def run_audit_render(blender_exe: Path) -> Path:
    from PIL import Image, ImageDraw, ImageFont  # type: ignore

    AUDIT_PNG_PATH.parent.mkdir(parents=True, exist_ok=True)
    TMP_TILES_DIR.mkdir(parents=True, exist_ok=True)
    try:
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
            str(TMP_TILES_DIR),
        ]
        print("Launching Blender 5.2.1 audit render:", " ".join(cmd))
        subprocess.run(cmd, check=True)

        cols, rows = 3, 2
        tw, th = 900, 700
        header_h = 80
        sheet = Image.new("RGB", (cols * tw, header_h + rows * th), (30, 32, 36))
        draw = ImageDraw.Draw(sheet)

        try:
            font_title = ImageFont.truetype("C:/Windows/Fonts/msyh.ttc", 28)
            font_label = ImageFont.truetype("C:/Windows/Fonts/msyh.ttc", 20)
            font_sub = ImageFont.truetype("C:/Windows/Fonts/consola.ttf", 14)
        except Exception:
            font_title = ImageFont.load_default()
            font_label = font_title
            font_sub = font_title

        metas = [
            json.loads((BUILDINGS_OUT_DIR / f"{spec['id']}.meta.json").read_text(encoding="utf-8"))
            for spec in BUILDING_SPECS
        ]

        total_tris = sum(int(m["mesh_stats"]["triangles"]) for m in metas)
        total_vox = sum(int(m["voxel_count"]) for m in metas)
        draw.text(
            (28, 22),
            f"Windbell Hamlet R15 Grand Mondstadt-Style Monuments | 4 Landmarks | {total_tris:,} Tris | {total_vox:,} Voxels | VOXEL=0.04m",
            fill=(242, 232, 210),
            font=font_title,
        )

        keys = [s["id"] for s in BUILDING_SPECS] + ["cathedral_apse_buttresses", "skyline_scale_check"]
        for idx, key in enumerate(keys):
            tile_path = TMP_TILES_DIR / f"{idx:02d}_{key}.png"
            r = idx // cols
            c = idx % cols
            x0 = c * tw
            y0 = header_h + r * th
            if tile_path.exists():
                im = Image.open(tile_path).convert("RGB")
                sheet.paste(im, (x0, y0))
            draw.rectangle([x0, y0, x0 + tw - 1, y0 + th - 1], outline=(72, 76, 84), width=2)
            draw.rectangle([x0 + 2, y0 + 2, x0 + tw - 3, y0 + 62], fill=(24, 24, 28))
            if key == "cathedral_apse_buttresses":
                lbl = "grand_cathedral_vox (后半圆圣坛耳室 & 飞扶壁背面审图)"
                sub = "Rear 3/4 view verifying semi-circular choir apse, ambulatory, stained lancets, and flying buttresses"
            elif key == "skyline_scale_check":
                lbl = "skyline_scale_check (1:1 真实比例天际线 & 落地对比)"
                sub = "L->R: grand_cathedral(13.6m) | alchemy_observatory(9.6m) | windbell_monument(8.8m) | knights_library_hq(8.0m)"
            else:
                m = metas[idx]
                lbl = f"{key} ({m['display_name']})"
                sub = (
                    f"size={m['size_m']} | tris={m['mesh_stats']['triangles']:,} | vox={m['voxel_count']:,} "
                    f"| srgb<={m.get('max_srgb', '?')} | oop={m['mesh_stats']['out_of_palette']}"
                )
            draw.text((x0 + 14, y0 + 8), lbl, fill=(248, 224, 150), font=font_label)
            draw.text((x0 + 14, y0 + 36), sub, fill=(205, 215, 225), font=font_sub)

        sheet.save(AUDIT_PNG_PATH, "PNG")
        print(f"Audit contact sheet saved -> {AUDIT_PNG_PATH}")
        return AUDIT_PNG_PATH
    finally:
        shutil.rmtree(TMP_TILES_DIR, ignore_errors=True)


def main() -> None:
    argv = sys.argv[1:]
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    parser = argparse.ArgumentParser(description="Build Round 15 Windbell Hamlet grand monuments.")
    parser.add_argument("--only", nargs="*", default=None, help="Optional subset of monument IDs.")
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
        build_r15_monuments(only_set)
    if args.audit_render:
        run_audit_render(args.blender_exe)


if __name__ == "__main__":
    main()
