#!/usr/bin/env python3
"""Round 13 Grand Voxel Town Landmark Buildings Builder (Worker A).

Generates 3 European-fantasy landmark buildings at unified VOXEL_SIZE_M = 0.04m
using voxel_mesh_core.py (Greedy Meshing + 4-level Cavity AO + 56-color Palette v5),
writes companion .meta.json files, and renders a 3/4 overhead Blender 5.2.1 audit sheet.

Owned buildings (all bottom y=0, front facing +Z, single main mesh):
  1. clock_tower_vox     (~4.2 x 10.4 x 4.2m | 105 x 260 x 105 vox)
  2. windbell_chapel_vox (~7.6 x  7.8 x 5.4m | 190 x 195 x 135 vox)
  3. guild_hall_vox      (~8.0 x  5.8 x 5.2m | 200 x 145 x 130 vox)

Usage:
    python tools/voxel_r11/build_town_r13_landmarks_a.py --audit-render
    python tools/voxel_r11/build_town_r13_landmarks_a.py --only clock_tower_vox
"""

from __future__ import annotations

import argparse
import json
import math
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path
from typing import TYPE_CHECKING, Any

import numpy as np

TOOLS_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = TOOLS_DIR.parent.parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

from build_town_expansion_buildings import ExpansionVoxelCanvas  # noqa: E402
from build_voxel_architecture import _hash_3d, verify_srgb_cap  # noqa: E402

if TYPE_CHECKING:
    from voxel_mesh_core import PaletteV5

VOXEL_SIZE_M = 0.04
BUILDINGS_OUT_DIR = PROJECT_ROOT / "godot_project" / "assets" / "voxel_r11" / "buildings"
AUDIT_PNG_PATH = PROJECT_ROOT / "deliverables" / "round13_grand_voxel_town" / "r13_landmarks_a_audit.png"
PALETTE_PATH = TOOLS_DIR / "palette_v5.json"
SRGB_CAP_MAX = 230


class LandmarkCanvas(ExpansionVoxelCanvas):
    """Architectural sculptor helpers specialized for Round 13 civic & sacred landmarks."""

    def _set_vox(self, x: int, y: int, z: int, color: str | int) -> None:
        if 0 <= x < self.w and 0 <= y < self.h and 0 <= z < self.d:
            self.grid[x, y, z] = self.c(color) if isinstance(color, str) else int(color)

    def _face_uv_to_xyz(
        self, axis: str, wall_pos: int, out_dir: int, u: int, y: int, depth_off: int
    ) -> tuple[int, int, int]:
        """Map local face coordinates (u right-from-viewer, y up, depth_off outward) to grid XYZ."""
        w_coord = wall_pos + depth_off * out_dir
        if axis == "z":
            # Looking from +Z: right is +X; looking from -Z: right is -X
            x = u if out_dir > 0 else -u
            return (x, y, w_coord)
        if axis == "x":
            # Looking from +X: right is -Z; looking from -X: right is +Z
            z = -u if out_dir > 0 else u
            return (w_coord, y, z)
        raise ValueError(f"Unsupported axis: {axis}")

    def stamp_arched_window(
        self,
        axis: str,
        center_a: int,
        y0: int,
        wall_pos: int,
        out_dir: int,
        *,
        width: int = 12,
        height: int = 24,
        lit: bool = False,
        stained_glass: bool = False,
        flower_box: bool = False,
        frame_col: str = "walnut_timber",
        arch_col_a: str = "paver_light",
        arch_col_b: str = "sandstone_warm",
        sill_col: str = "oak_light",
        mullion_col: str = "oak_mid",
    ) -> None:
        """Stamp an arched recessed window on a Z or X wall (dark, warm-lit, or stained-glass)."""
        half_w = width // 2
        r_in = float(half_w)
        r_out = r_in + 2.2
        spring_y = y0 + max(4, height - half_w)
        # Convert world center_a into signed u space matching _face_uv_to_xyz
        if axis == "z":
            cu = center_a if out_dir > 0 else -center_a
        else:
            cu = -center_a if out_dir > 0 else center_a

        u0, u1 = cu - half_w, cu + half_w
        # Rectangular lower frame + backing
        for du in range(-half_w - 2, half_w + 3):
            for vy in range(y0 - 1, spring_y + 1):
                inside_pane = (-half_w + 1 <= du < half_w) and (vy >= y0 + 1)
                if inside_pane:
                    for d_off in (0, 1):
                        px, py, pz = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, vy, d_off)
                        if 0 <= px < self.w and 0 <= py < self.h and 0 <= pz < self.d:
                            self.grid[px, py, pz] = -1
                    self._fill_pane_pixel(axis, wall_pos, out_dir, cu + du, vy, du, vy - y0, width, height, lit, stained_glass, mullion_col)
                else:
                    is_border = abs(du) >= half_w or vy < y0 + 1
                    if is_border:
                        for d_off in (0, 1):
                            px, py, pz = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, vy, d_off)
                            self._set_vox(px, py, pz, frame_col)
                px_b, py_b, pz_b = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, vy, -2)
                self._set_vox(px_b, py_b, pz_b, "umber_shadow")

        # Semicircular arched head (voussoirs + glazed tympanum)
        max_dy = int(math.ceil(r_out)) + 1
        for du in range(-half_w - 3, half_w + 4):
            for dy in range(0, max_dy):
                vy = spring_y + dy
                dist = math.hypot(du + 0.5, dy + 0.5)
                if dist < r_in - 0.5:
                    for d_off in (0, 1):
                        px, py, pz = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, vy, d_off)
                        if 0 <= px < self.w and 0 <= py < self.h and 0 <= pz < self.d:
                            self.grid[px, py, pz] = -1
                    self._fill_pane_pixel(axis, wall_pos, out_dir, cu + du, vy, du, vy - y0, width, height, lit, stained_glass, mullion_col)
                    px_b, py_b, pz_b = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, vy, -2)
                    self._set_vox(px_b, py_b, pz_b, "umber_shadow")
                elif dist <= r_out:
                    ang = math.atan2(dy + 0.5, du + 0.5)
                    seg = int(round(ang * 4.5))
                    acol = arch_col_a if (seg % 2 == 0) else arch_col_b
                    for d_off in (0, 1):
                        px, py, pz = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, vy, d_off)
                        self._set_vox(px, py, pz, acol)
                    px_b, py_b, pz_b = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, vy, -2)
                    self._set_vox(px_b, py_b, pz_b, "umber_shadow")

        # Proud windowsill (+2 voxels)
        for du in range(-half_w - 2, half_w + 3):
            for vy in (y0 - 2, y0 - 1):
                for d_off in (0, 1, 2):
                    px, py, pz = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, vy, d_off)
                    self._set_vox(px, py, pz, sill_col)

        # Optional colorful flower box
        if flower_box:
            for du in range(-half_w - 2, half_w + 3):
                for d_off in (1, 2, 3):
                    for vy in range(y0 - 4, y0 - 1):
                        col = "walnut_timber" if vy == y0 - 2 else "oak_mid"
                        px, py, pz = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, vy, d_off)
                        self._set_vox(px, py, pz, col)
                    if -half_w - 1 <= du <= half_w + 1:
                        px_h, _, pz_h = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, y0, d_off)
                        h = int(_hash_3d(np.array([px_h]), np.array([y0]), np.array([pz_h]), self.seed + 91)[0])
                        if (h % 3) != 0:
                            leaf_col = "meadow_mid" if (h % 2 == 0) else "leaf_forest"
                            for fy in range(y0 - 1, y0 + 1 + (h % 2)):
                                px_f, py_f, pz_f = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, fy, d_off)
                                self._set_vox(px_f, py_f, pz_f, leaf_col)
                        if (h % 5) == 0:
                            bcol = "flower_pink" if (h % 10) < 5 else "sunflower_yellow"
                            px_f, py_f, pz_f = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, y0 + 1, d_off)
                            self._set_vox(px_f, py_f, pz_f, bcol)

    def _fill_pane_pixel(
        self,
        axis: str,
        wall_pos: int,
        out_dir: int,
        u: int,
        vy: int,
        du: int,
        rel_y: int,
        width: int,
        height: int,
        lit: bool,
        stained_glass: bool,
        mullion_col: str,
    ) -> None:
        is_mullion = (du == 0) or (rel_y % 10 == 0 and rel_y > 4)
        if stained_glass:
            # Bright jewel-toned cathedral stained glass mosaic (warm, luminous, never gloomy)
            diamond_d = abs(du) + abs(rel_y - height // 2)
            if is_mullion:
                gcol = mullion_col
            elif diamond_d <= 3:
                gcol = "sunflower_yellow"
            elif diamond_d <= 5:
                gcol = "bakery_amber"
            elif ((abs(du) // 3 + rel_y // 5) % 4) == 0:
                gcol = "flower_pink"
            elif ((abs(du) // 3 + rel_y // 5) % 4) == 1:
                gcol = "wind_cyan_bright"
            elif ((abs(du) // 3 + rel_y // 5) % 4) == 2:
                gcol = "sky_dress_blue"
            else:
                gcol = "bakery_amber"
            px, py, pz = self._face_uv_to_xyz(axis, wall_pos, out_dir, u, vy, -1)
            self._set_vox(px, py, pz, gcol)
            if is_mullion:
                px_m, py_m, pz_m = self._face_uv_to_xyz(axis, wall_pos, out_dir, u, vy, 0)
                self._set_vox(px_m, py_m, pz_m, mullion_col)
            return

        if lit:
            inner = abs(du) <= max(1, width // 4) and (4 <= rel_y <= height - 5)
            gcol = "sunflower_yellow" if inner else "bakery_amber"
        else:
            gcol = "sky_dress_blue" if (rel_y >= height - 6 and du < 0) else "slate_charcoal"
        px, py, pz = self._face_uv_to_xyz(axis, wall_pos, out_dir, u, vy, -1)
        self._set_vox(px, py, pz, gcol)
        if is_mullion:
            px_m, py_m, pz_m = self._face_uv_to_xyz(axis, wall_pos, out_dir, u, vy, 0)
            self._set_vox(px_m, py_m, pz_m, mullion_col)

    def stamp_clock_dial(
        self,
        axis: str,
        center_a: int,
        center_y: int,
        wall_pos: int,
        out_dir: int,
        *,
        radius: int = 15,
    ) -> None:
        """Stamp high-contrast European clock dial (dark wood bezel + ivory face + gilded 10:10 hands)."""
        cu = (center_a if out_dir > 0 else -center_a) if axis == "z" else (-center_a if out_dir > 0 else center_a)
        r_face = radius - 2.5
        r_bezel_out = radius + 1.5
        pad = radius + 3

        # Square dark-wood clock housing + circular bezel + warm ivory face
        for du in range(-pad, pad + 1):
            for dy in range(-pad, pad + 1):
                dist = math.hypot(du, dy)
                u = cu + du
                y = center_y + dy
                # Backing plate (+1)
                if abs(du) <= radius + 2 and abs(dy) <= radius + 2:
                    px, py, pz = self._face_uv_to_xyz(axis, wall_pos, out_dir, u, y, 1)
                    self._set_vox(px, py, pz, "walnut_timber")

                if r_face <= dist <= r_bezel_out:
                    # Proud circular dark wood bezel (+2 & +3)
                    bcol = "umber_shadow" if dist < r_face + 1.2 else "walnut_timber"
                    for d_off in (1, 2, 3):
                        px, py, pz = self._face_uv_to_xyz(axis, wall_pos, out_dir, u, y, d_off)
                        self._set_vox(px, py, pz, bcol)
                elif dist < r_face:
                    # Recessed ivory dial face at +1 (carve +2/+3 just in case)
                    for d_off in (2, 3):
                        px_c, py_c, pz_c = self._face_uv_to_xyz(axis, wall_pos, out_dir, u, y, d_off)
                        if 0 <= px_c < self.w and 0 <= py_c < self.h and 0 <= pz_c < self.d:
                            self.grid[px_c, py_c, pz_c] = -1
                    if dist >= r_face - 1.5:
                        fcol = "bone_shadow"
                    elif abs(dist - (r_face - 4.2)) < 0.7:
                        fcol = "bone_shadow"
                    elif dist < r_face - 4.8:
                        fcol = "plaster_cream"
                    else:
                        fcol = "ivory_bone"
                    px, py, pz = self._face_uv_to_xyz(axis, wall_pos, out_dir, u, y, 1)
                    self._set_vox(px, py, pz, fcol)

        # Corner brass mounting studs on the square dark-wood frame
        for su in (-radius - 1, radius + 1):
            for sy in (-radius - 1, radius + 1):
                for d_off in (1, 2):
                    px, py, pz = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + su, center_y + sy, d_off)
                    self._set_vox(px, py, pz, "brass_gold")

        # 12 crisp radial hour markers (12, 3, 6, 9 longer + brass dot)
        for h_idx in range(12):
            ang = math.radians(h_idx * 30.0)
            sin_a = math.sin(ang)
            cos_a = math.cos(ang)
            is_cardinal = (h_idx % 3 == 0)
            t_start = r_face - (4.2 if is_cardinal else 3.0)
            t_end = r_face - 1.0
            for step in range(8):
                rad = t_start + (t_end - t_start) * (step / 7.0)
                du = int(round(sin_a * rad))
                dy = int(round(cos_a * rad))
                px, py, pz = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, center_y + dy, 1)
                self._set_vox(px, py, pz, "roast_ink" if is_cardinal else "walnut_timber")
            if is_cardinal:
                du_dot = int(round(sin_a * (r_bezel_out - 0.8)))
                dy_dot = int(round(cos_a * (r_bezel_out - 0.8)))
                px, py, pz = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du_dot, center_y + dy_dot, 3)
                self._set_vox(px, py, pz, "brass_gold")

        # Gilded 10:10 clock hands (+2 outward with subtle dark bezel backing at +1 for razor-sharp contrast)
        def draw_hand(clock_deg: float, length: float, half_thick: float, col: str) -> None:
            rad_a = math.radians(clock_deg)
            ux, uy = math.sin(rad_a), math.cos(rad_a)
            steps = int(length * 2.5) + 1
            for s in range(steps):
                t = (s / max(1, steps - 1)) * length
                fx, fy = ux * t, uy * t
                for du in range(int(math.floor(fx - half_thick - 1)), int(math.ceil(fx + half_thick + 1)) + 1):
                    for dy in range(int(math.floor(fy - half_thick - 1)), int(math.ceil(fy + half_thick + 1)) + 1):
                        d_pt = math.hypot(du - fx, dy - fy)
                        if d_pt <= half_thick + 0.18:
                            px, py, pz = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, center_y + dy, 2)
                            self._set_vox(px, py, pz, col)
                        if d_pt <= half_thick + 0.85:
                            px_s, py_s, pz_s = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, center_y + dy, 1)
                            self._set_vox(px_s, py_s, pz_s, "walnut_timber")

        draw_hand(-58.0, r_face * 0.56, 0.95, "bakery_amber")     # Hour hand (~10 o'clock)
        draw_hand(+60.0, r_face * 0.84, 0.72, "brass_gold")       # Minute hand (~2 o'clock)

        # Raised gilded center boss (+2 and +3)
        for du in range(-2, 3):
            for dy in range(-2, 3):
                d2 = math.hypot(du, dy)
                if d2 <= 2.2:
                    px, py, pz = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, center_y + dy, 2)
                    self._set_vox(px, py, pz, "brass_gold")
                if d2 <= 1.2:
                    px, py, pz = self._face_uv_to_xyz(axis, wall_pos, out_dir, cu + du, center_y + dy, 3)
                    self._set_vox(px, py, pz, "sunflower_yellow")

    def stamp_rose_window_z(self, cx: int, cy: int, wall_z: int, out_dir: int = +1, r_outer: int = 16) -> None:
        """Carve a molded sandstone circular Rose Window with stained-glass petals and tracery."""
        r_glass = r_outer - 3.6
        for dx in range(-r_outer - 2, r_outer + 3):
            for dy in range(-r_outer - 2, r_outer + 3):
                dist = math.hypot(dx, dy)
                vx, vy = cx + dx, cy + dy
                if dist <= r_outer + 0.5:
                    # Solid shadow backing
                    self._set_vox(vx, vy, wall_z - out_dir, "umber_shadow")
                if r_glass < dist <= r_outer + 0.5:
                    # Molded outer stone ring
                    ring_col = "paver_light" if dist >= r_outer - 1.6 else "sandstone_warm"
                    self._set_vox(vx, vy, wall_z, ring_col)
                    self._set_vox(vx, vy, wall_z + out_dir, ring_col)
                    if dist >= r_outer - 1.4:
                        self._set_vox(vx, vy, wall_z + 2 * out_dir, "paver_light")
                elif dist <= r_glass:
                    # Clear outer recess + render stained glass & stone wheel tracery
                    for d_off in (1, 2):
                        gz = wall_z + d_off * out_dir
                        if 0 <= vx < self.w and 0 <= vy < self.h and 0 <= gz < self.d:
                            self.grid[vx, vy, gz] = -1
                    ang = (math.atan2(dy, dx) + math.pi) / (2.0 * math.pi)  # [0, 1)
                    spoke_dist = min(abs((ang * 8.0) - round(ang * 8.0)) * dist * (2.0 * math.pi / 8.0), 9.0)
                    is_tracery = (spoke_dist < 0.85) or (abs(dist - r_glass * 0.52) < 0.85)
                    if dist <= 3.0:
                        col = "sunflower_yellow" if dist <= 1.8 else "brass_gold"
                        self._set_vox(vx, vy, wall_z + out_dir, col)
                        self._set_vox(vx, vy, wall_z, col)
                    elif is_tracery:
                        self._set_vox(vx, vy, wall_z, "ivory_bone")
                        self._set_vox(vx, vy, wall_z + out_dir, "paver_light")
                    else:
                        sector = int(ang * 8.0) % 4
                        if dist < r_glass * 0.52:
                            col = "bakery_amber" if sector % 2 == 0 else "sunflower_yellow"
                        else:
                            col = ("sky_dress_blue", "wind_cyan_bright", "flower_pink", "bakery_amber")[sector]
                        self._set_vox(vx, vy, wall_z, col)

    def build_stepped_buttress(
        self, x0: int, z0: int, x1: int, z1: int, top_y: int, axis_dir: tuple[int, int]
    ) -> None:
        """Build a 3-tier tapering warm sandstone buttress with sloped coping stones."""
        dx_out, dz_out = axis_dir
        t1_y = int(top_y * 0.34)
        t2_y = int(top_y * 0.68)
        tiers = [(0, t1_y, 0), (t1_y, t2_y, 2), (t2_y, top_y, 4)]
        for y_a, y_b, inset in tiers:
            bx0 = x0 + (inset if dx_out < 0 else 0)
            bx1 = x1 - (inset if dx_out > 0 else 0)
            bz0 = z0 + (inset if dz_out < 0 else 0)
            bz1 = z1 - (inset if dz_out > 0 else 0)
            if bx0 < bx1 and bz0 < bz1:
                self.fill_stone_box(
                    bx0, y_a, bz0, bx1, y_b, bz1,
                    ["paver_mid", "sandstone_warm", "paver_light"],
                    block_w=5, block_h=4, grout_prob=0.22,
                )
                self.fill_box(bx0, max(y_a, y_b - 2), bz0, bx1, y_b, bz1, "paver_light")

    def build_hanging_windbell(self, cx: int, cz: int, top_y: int) -> None:
        """Sculpt a golden Windbell suspended inside an open belfry or finial."""
        self.fill_box(cx - 1, top_y - 3, cz - 1, cx + 2, top_y + 1, cz + 2, "walnut_timber")
        self.fill_box(cx - 2, top_y - 7, cz - 2, cx + 3, top_y - 2, cz + 3, "brass_gold")
        self.fill_box(cx - 3, top_y - 10, cz - 3, cx + 4, top_y - 6, cz + 4, "bakery_amber")
        self.fill_box(cx - 4, top_y - 12, cz - 4, cx + 5, top_y - 10, cz + 5, "sunflower_yellow")
        self.fill_box(cx, top_y - 15, cz, cx + 1, top_y - 12, cz + 1, "brass_gold")
        self.fill_box(cx - 1, top_y - 18, cz, cx + 2, top_y - 15, cz + 1, "sky_dress_blue")

    def build_windbell_spire_crown(self, cx: int, cz: int, base_y: int, top_y: int, *, cross_span: int = 6) -> None:
        """Build ornate golden Windbell spire finial with sculpted bell emblem, wind-arms, and chimes."""
        self.fill_box(cx - 3, base_y, cz - 3, cx + 4, base_y + 3, cz + 4, "brass_gold")
        self.fill_box(cx - 2, base_y + 3, cz - 2, cx + 3, base_y + 7, cz + 3, "bakery_amber")
        self.fill_box(cx, base_y + 6, cz, cx + 1, top_y, cz + 1, "brass_gold")
        # Sculpted miniature golden Windbell emblem seated above finial pedestal
        bell_y = base_y + 8
        if top_y - base_y >= 16:
            self.fill_box(cx - 2, bell_y, cz - 2, cx + 3, bell_y + 2, cz + 3, "sunflower_yellow")
            self.fill_box(cx - 1, bell_y + 2, cz - 1, cx + 2, bell_y + 6, cz + 2, "bakery_amber")
            self.fill_box(cx - 1, bell_y - 2, cz - 1, cx + 2, bell_y, cz + 2, "brass_gold")
        arm_y = max(base_y + 8, top_y - 7)
        self.fill_box(cx - cross_span, arm_y, cz, cx + cross_span + 1, arm_y + 1, cz + 1, "slate_charcoal")
        self.fill_box(cx, arm_y, cz - cross_span, cx + 1, arm_y + 1, cz + cross_span + 1, "slate_charcoal")
        # Hanging mini windbell chimes on crossbar ends + top orb
        for sx in (cx - cross_span, cx + cross_span):
            self.fill_box(sx, arm_y - 4, cz, sx + 1, arm_y, cz + 1, "sunflower_yellow")
            self.fill_box(sx, arm_y - 5, cz, sx + 1, arm_y - 4, cz + 1, "brass_gold")
        for sz in (cz - cross_span, cz + cross_span):
            self.fill_box(cx, arm_y - 4, sz, cx + 1, arm_y, sz + 1, "wind_cyan_bright")
            self.fill_box(cx, arm_y - 5, sz, cx + 1, arm_y - 4, sz + 1, "sky_dress_blue")
        self.fill_box(cx - 1, top_y - 4, cz - 1, cx + 2, top_y - 1, cz + 2, "sunflower_yellow")
        self.fill_box(cx, top_y - 1, cz, cx + 1, top_y, cz + 1, "brass_gold")

    def build_quest_notice_board_z(self, x0: int, x1: int, z_front: int, *, base_y: int = 0) -> None:
        """Build an Adventurer's Guild wooden notice board with shingled shelter & colorful flyers."""
        cx = (x0 + x1) // 2
        z_board = z_front - 3
        # Twin stone post pads + sturdy walnut upright posts
        for px in (x0 + 1, x1 - 4):
            self.fill_stone_box(px - 1, base_y, z_board - 2, px + 4, base_y + 4, z_board + 4, ["paver_mid", "sandstone_warm"], block_w=3, block_h=2)
            self.fill_box(px, base_y + 4, z_board - 1, px + 3, base_y + 39, z_board + 2, "walnut_timber")
        # Recessed oak corkboard frame & panel
        self.fill_box(x0 + 3, base_y + 12, z_board - 1, x1 - 3, base_y + 36, z_board + 2, "walnut_timber")
        self.fill_box(x0 + 5, base_y + 14, z_board, x1 - 5, base_y + 34, z_board + 2, "oak_mid")

        # Colorful parchment quest slips & wax seals pinned on board face (z_board + 2)
        notes = [
            (x0 + 7, base_y + 25, 5, 6, "plaster_cream", "crimson_ribbon"),
            (x0 + 14, base_y + 24, 6, 7, "ivory_bone", "sky_dress_blue"),
            (x0 + 22, base_y + 26, 5, 5, "sunflower_yellow", "crimson_ribbon"),
            (x0 + 29, base_y + 24, 5, 7, "plaster_cream", "flower_pink"),
            (x0 + 8, base_y + 16, 6, 6, "bakery_amber", "royal_navy"),
            (x0 + 16, base_y + 16, 5, 5, "plaster_cream", "crimson_ribbon"),
            (x0 + 23, base_y + 15, 7, 6, "ivory_bone", "leaf_forest"),
        ]
        fz = z_board + 2
        for nx, ny, nw, nh, paper_col, seal_col in notes:
            if nx + nw <= x1 - 5:
                self.fill_box(nx, ny, fz, nx + nw, ny + nh, fz + 1, paper_col)
                # Tiny handwritten ink bar & wax seal pin
                self.fill_box(nx + 1, ny + nh // 2, fz, nx + nw - 1, ny + nh // 2 + 1, fz + 1, "oak_light")
                self.fill_box(nx + nw // 2, ny + nh - 2, fz + 1, nx + nw // 2 + 1, ny + nh - 1, fz + 2, seal_col)

        # Miniature terracotta gable shelter rooflet over the notice board
        self.build_pitched_roof_x(
            x0, x1, z_board - 4, z_board + 5,
            eave_y=base_y + 37, ridge_y=base_y + 44,
            overhang_x=2, overhang_z=2, fill_gables=True,
            gable_plaster="oak_mid", gable_timber="walnut_timber",
        )


# ---------------------------------------------------------------------------
# 1. Clock Tower (clock_tower_vox) — ~4.2m x 10.4m x 4.2m (105 x 260 x 105)
# ---------------------------------------------------------------------------

def build_clock_tower(palette: PaletteV5) -> tuple[LandmarkCanvas, dict[str, Any]]:
    w, h, d = 105, 260, 105
    vc = LandmarkCanvas(w, h, d, palette, seed=1301, origin_voxel=(w * 0.5, 0.0, d * 0.5))
    cx, cz = w // 2, d // 2  # 52, 52

    # 1. Ground Stone Plinth & Dressed Ashlar Tower Base (y = 0..66)
    vc.fill_stone_box(9, 0, 9, w - 9, 8, d - 9, ["stone_cool_mid", "sandstone_warm", "paver_mid", "stone_grout_dark"], block_w=7, block_h=4, grout_prob=0.35)
    vc.fill_stone_box(12, 8, 12, w - 12, 15, d - 12, ["paver_mid", "sandstone_warm", "paver_light", "stone_cool_mid"], block_w=7, block_h=4, grout_prob=0.30)
    vc.fill_box(11, 14, 11, w - 11, 16, d - 11, "paver_light")

    sx0, sx1 = 15, w - 15  # 15..90 (75 vox = 3.0m)
    sz0, sz1 = 15, d - 15
    vc.fill_stone_box(sx0, 16, sz0, sx1, 66, sz1, ["paver_mid", "sandstone_warm", "paver_light", "stone_cool_mid"], block_w=7, block_h=4, grout_prob=0.28)

    # Heavy Corner Stone Buttress Pilasters with Alternating Quoins (y = 0..66)
    for px0 in (11, w - 19):
        for pz0 in (11, d - 19):
            vc.fill_stone_box(px0, 0, pz0, px0 + 8, 64, pz0 + 8, ["paver_mid", "sandstone_warm", "paver_light"], block_w=4, block_h=5, grout_prob=0.20)
            for qy in range(6, 62, 10):
                vc.fill_box(px0 - 1, qy, pz0 - 1, px0 + 9, qy + 5, pz0 + 9, "paver_light")
            # Sloped coping stone cap at top of corner pilaster
            vc.fill_box(px0 + 1, 64, pz0 + 1, px0 + 7, 67, pz0 + 7, "paver_light")

    # Projecting Stone Cornice Belt & Corbels (y = 63..68)
    vc.fill_box(13, 64, 13, w - 13, 67, d - 13, "paver_light")
    vc.fill_box(14, 67, 14, w - 14, 68, d - 14, "sandstone_warm")
    for c_pos in range(24, w - 22, 12):
        vc.fill_box(c_pos, 61, sz1, c_pos + 3, 64, sz1 + 2, "sandstone_warm")
        vc.fill_box(c_pos, 61, sz0 - 2, c_pos + 3, 64, sz0, "sandstone_warm")
        vc.fill_box(sx1, 61, c_pos, sx1 + 2, 64, c_pos + 3, "sandstone_warm")
        vc.fill_box(sx0 - 2, 61, c_pos, sx0, 64, c_pos + 3, "sandstone_warm")

    # +Z Front Arched Double Oak Door + Stone Porch Frame + Lanterns
    vc.stamp_double_door_z(cx, 5, sz1 - 1, +1, width=22, height=40, arched=True, stone_steps=True)
    # Side and rear arched stone lancet windows on lower tier (y = 26..50)
    vc.stamp_arched_window("z", cx, 26, sz0, -1, width=12, height=24, lit=False)
    vc.stamp_arched_window("x", cz, 26, sx1 - 1, +1, width=12, height=24, lit=False)
    vc.stamp_arched_window("x", cz, 26, sx0, -1, width=12, height=24, lit=False)

    # 2. Middle Half-Timbered Cream Plaster Shaft (y = 68..146)
    mx0, mx1 = 17, w - 17  # 17..88 (71 vox = 2.84m)
    mz0, mz1 = 17, d - 17
    vc.fill_plaster_box(mx0, 68, mz0, mx1, 146, mz1, "plaster_cream", "plaster_warm")

    # Timber Frame Posts, Floor Bands & Diagonal Braces
    for ty in (68, 105, 107, 144):
        vc.fill_box(mx0 - 1, ty, mz0 - 1, mx1 + 1, ty + 2, mz1 + 1, "walnut_timber")
    for px in (mx0 - 1, cx - 1, mx1 - 2):
        vc.fill_box(px, 68, mz0 - 1, px + 3, 146, mz0 + 1, "walnut_timber")
        vc.fill_box(px, 68, mz1 - 1, px + 3, 146, mz1 + 1, "walnut_timber")
    for pz in (mz0 - 1, cz - 1, mz1 - 2):
        vc.fill_box(mx0 - 1, 68, pz, mx0 + 1, 146, pz + 3, "walnut_timber")
        vc.fill_box(mx1 - 1, 68, pz, mx1 + 1, 146, pz + 3, "walnut_timber")

    # Diagonal X/chevron timber bracing inside middle bays
    for y_lo, y_hi in ((70, 104), (109, 143)):
        for z_face in (mz0 - 1, mz1):
            vc.draw_line_3d((mx0 + 2, y_lo, z_face), (cx - 2, y_hi, z_face), 0.7, "walnut_timber")
            vc.draw_line_3d((mx1 - 3, y_lo, z_face), (cx + 2, y_hi, z_face), 0.7, "walnut_timber")
        for x_face in (mx0 - 1, mx1):
            vc.draw_line_3d((x_face, y_lo, mz0 + 2), (x_face, y_hi, cz - 2), 0.7, "walnut_timber")
            vc.draw_line_3d((x_face, y_lo, mz1 - 3), (x_face, y_hi, cz + 2), 0.7, "walnut_timber")

    # Narrow Arched Windows with Flower Boxes (lower mid) & Warm Lit Arched Windows (upper mid)
    for ax_c in (cx - 16, cx + 16):
        vc.stamp_arched_window("z", ax_c, 76, mz1 - 1, +1, width=10, height=20, lit=False, flower_box=True)
        vc.stamp_arched_window("z", ax_c, 76, mz0, -1, width=10, height=20, lit=False, flower_box=True)
        vc.stamp_arched_window("z", ax_c, 115, mz1 - 1, +1, width=10, height=20, lit=True, flower_box=False)
        vc.stamp_arched_window("z", ax_c, 115, mz0, -1, width=10, height=20, lit=True, flower_box=False)
    for az_c in (cz - 16, cz + 16):
        vc.stamp_arched_window("x", az_c, 76, mx1 - 1, +1, width=10, height=20, lit=False, flower_box=True)
        vc.stamp_arched_window("x", az_c, 76, mx0, -1, width=10, height=20, lit=False, flower_box=True)
        vc.stamp_arched_window("x", az_c, 115, mx1 - 1, +1, width=10, height=20, lit=True, flower_box=False)
        vc.stamp_arched_window("x", az_c, 115, mx0, -1, width=10, height=20, lit=True, flower_box=False)

    # Civic Windbell Shield Emblem centered on +Z middle belt
    vc.stamp_windbell_shield_z(cx, 106, mz1, +1)

    # 3. Overhanging Timber Belfry & 4-Faced Clock Chamber (y = 146..202)
    bx0, bx1 = 10, w - 10  # 10..95 (85 vox = 3.40m)
    bz0, bz1 = 10, d - 10
    # Heavy diagonal timber knee-braces supporting jetty overhang
    for off in (-24, -8, 8, 24):
        vc.draw_line_3d((cx + off, 136, mz1 - 1), (cx + off, 148, bz1 - 2), 0.9, "walnut_timber")
        vc.draw_line_3d((cx + off, 136, mz0 + 1), (cx + off, 148, bz0 + 2), 0.9, "walnut_timber")
        vc.draw_line_3d((mx1 - 1, 136, cz + off), (bx1 - 2, 148, cz + off), 0.9, "walnut_timber")
        vc.draw_line_3d((mx0 + 1, 136, cz + off), (bx0 + 2, 148, cz + off), 0.9, "walnut_timber")

    # Overhanging timber floor deck & dark inner core
    vc.fill_box(bx0, 146, bz0, bx1, 150, bz1, "walnut_timber")
    vc.fill_box(bx0 + 1, 149, bz0 + 1, bx1 - 1, 151, bz1 - 1, "oak_light")

    # Belfry Sound-Louver Gallery Skirt (y = 151..164)
    vc.fill_box(bx0 + 1, 151, bz0 + 1, bx1 - 1, 164, bz1 - 1, "oak_mid")
    vc.fill_box(bx0 + 4, 152, bz0 + 4, bx1 - 4, 163, bz1 - 4, "roast_ink")
    for px in (bx0, cx - 2, bx1 - 4):
        vc.fill_box(px, 151, bz0, px + 4, 164, bz0 + 4, "walnut_timber")
        vc.fill_box(px, 151, bz1 - 4, px + 4, 164, bz1, "walnut_timber")
    for pz in (bz0, cz - 2, bz1 - 4):
        vc.fill_box(bx0, 151, pz, bx0 + 4, 164, pz + 4, "walnut_timber")
        vc.fill_box(bx1 - 4, 151, pz, bx1, 164, pz + 4, "walnut_timber")
    # Slatted belfry louver openings (left/right bays on all 4 sides)
    for off in (-20, 20):
        for ly in range(153, 162, 3):
            vc.fill_box(cx + off - 10, ly, bz1 - 2, cx + off + 10, ly + 1, bz1, "oak_light")
            vc.fill_box(cx + off - 10, ly, bz0, cx + off + 10, ly + 1, bz0 + 2, "oak_light")
            vc.fill_box(bx1 - 2, ly, cz + off - 10, bx1, ly + 1, cz + off + 10, "oak_light")
            vc.fill_box(bx0, ly, cz + off - 10, bx0 + 2, ly + 1, cz + off + 10, "oak_light")

    # Clock Chamber Box (y = 164..202)
    vc.fill_box(bx0 - 1, 163, bz0 - 1, bx1 + 1, 166, bz1 + 1, "walnut_timber")
    vc.fill_plaster_box(bx0 + 1, 166, bz0 + 1, bx1 - 1, 202, bz1 - 1, "oak_mid", "oak_light")
    # Corner timber pilasters & top cornice
    for px in (bx0, bx1 - 5):
        for pz in (bz0, bz1 - 5):
            vc.fill_box(px, 166, pz, px + 5, 202, pz + 5, "walnut_timber")
    vc.fill_box(bx0 - 2, 199, bz0 - 2, bx1 + 2, 203, bz1 + 2, "walnut_timber")

    # Four Grand Clock Dials (+Z, -Z, +X, -X) at cy = 183, radius = 15
    vc.stamp_clock_dial("z", cx, 183, bz1 - 1, +1, radius=15)
    vc.stamp_clock_dial("z", cx, 183, bz0, -1, radius=15)
    vc.stamp_clock_dial("x", cz, 183, bx1 - 1, +1, radius=15)
    vc.stamp_clock_dial("x", cz, 183, bx0, -1, radius=15)

    # 4. Steep Flared Pyramidal Terracotta Spire Roof (y = 202..244, eaves span [1..104))
    overhang = 9
    rx0, rx1 = bx0 - overhang, bx1 + overhang  # 1..104 -> 103 vox = 4.12m (with 0..105 skirt/eaves ~4.2m)
    rz0, rz1 = bz0 - overhang, bz1 + overhang
    # Exposed rafter tails
    for rx in range(bx0 + 2, bx1 - 1, 6):
        vc.fill_box(rx, 200, rz0 + 2, rx + 2, 202, bz0 + 1, "walnut_timber")
        vc.fill_box(rx, 200, bz1 - 1, rx + 2, 202, rz1 - 2, "walnut_timber")
    for rz in range(bz0 + 2, bz1 - 1, 6):
        vc.fill_box(rx0 + 2, 200, rz, bx0 + 1, 202, rz + 2, "walnut_timber")
        vc.fill_box(bx1 - 1, 200, rz, rx1 - 2, 202, rz + 2, "walnut_timber")

    x_mid = (bx0 + bx1) * 0.5
    z_mid = (bz0 + bz1) * 0.5
    hx = (bx1 - bx0) * 0.5
    hz = (bz1 - bz0) * 0.5
    slope_h = 238 - 202
    c_bright = vc.c("terracotta_bright")
    c_mid = vc.c("terracotta_mid")
    c_dark = vc.c("terracotta_dark")
    c_ridge = vc.c("sandstone_warm")

    for x in range(rx0, rx1):
        fx = abs((x + 0.5) - x_mid) / hx
        for z in range(rz0, rz1):
            fz = abs((z + 0.5) - z_mid) / hz
            f_max = max(fx, fz)
            # Gentle bell-cast European spire profile
            frac = max(0.0, 1.0 - f_max) ** 1.16
            base_y = 202 + int(round(frac * slope_h))
            if base_y > 202:
                vc.fill_box(x, 202, z, x + 1, base_y, z + 1, c_dark)
            is_hip = abs(fx - fz) < 0.08
            step_band = int(round(f_max * hx)) // 3
            rib = ((x if fz >= fx else z) % 4 == 0)
            tile_h = 2 + (1 if (rib or is_hip) else 0)
            if is_hip:
                col_id = c_ridge if base_y >= 228 else c_dark
            elif step_band % 3 == 0:
                col_id = c_dark
            elif (x + z + step_band) % 5 == 0 or rib:
                col_id = c_bright
            else:
                col_id = c_mid
            vc.fill_box(x, base_y, z, x + 1, base_y + tile_h, z + 1, col_id)

    # 5. Golden Windbell Crest Spire Crown (y = 236..260 -> exact 10.40m!)
    vc.build_windbell_spire_crown(cx, cz, base_y=236, top_y=260, cross_span=8)

    colliders = [
        vc.box_to_collider("clock_tower_base", 11, 0, 11, w - 11, 68, d - 11, "solid"),
        vc.box_to_collider("clock_tower_shaft", mx0, 68, mz0, mx1, 203, mz1, "solid"),
    ]
    return vc, {
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# 2. Windbell Chapel (windbell_chapel_vox) — ~7.6m x 7.8m x 5.4m (190 x 195 x 135)
# ---------------------------------------------------------------------------

def build_windbell_chapel(palette: PaletteV5) -> tuple[LandmarkCanvas, dict[str, Any]]:
    w, h, d = 190, 195, 135
    vc = LandmarkCanvas(w, h, d, palette, seed=1302, origin_voxel=(w * 0.5, 0.0, d * 0.5))
    cx = w // 2  # 95

    # 1. Warm Sandstone Sanctuary Wings (X-axis main hall: x=8..182, z=14..84)
    wx0, wx1 = 8, 182   # 174 vox = 6.96m (buttresses/eaves reach 1..189 = 7.52m)
    wz0, wz1 = 14, 84   # 70 vox = 2.80m
    plinth_h = 16
    wall_top = 86

    # Warm sandstone plinth (avoid heavy dark grout so chapel feels warm & luminous)
    vc.fill_stone_box(wx0 - 2, 0, wz0 - 2, wx1 + 2, plinth_h, wz1 + 2, ["sandstone_warm", "paver_mid", "paver_light"], block_w=7, block_h=4, grout_prob=0.14)
    vc.fill_box(wx0 - 3, plinth_h - 2, wz0 - 3, wx1 + 3, plinth_h + 1, wz1 + 3, "paver_light")

    # Warm bright dressed limestone/plaster upper sanctuary walls
    vc.fill_plaster_box(wx0, plinth_h + 1, wz0, wx1, wall_top, wz1, "plaster_cream", "ivory_bone")
    # Horizontal molded sandstone stringcourses & eaves cornice
    for sy in (46, wall_top - 3, wall_top - 2):
        vc.fill_box(wx0 - 1, sy, wz0 - 1, wx1 + 1, sy + 2, wz1 + 1, "paver_light")

    # Stepped Warm Sandstone Buttresses around Nave & Side Walls
    for bx in (wx0, 39, 145, wx1 - 6):
        vc.build_stepped_buttress(bx, wz1, bx + 6, wz1 + 7, wall_top - 4, (0, +1))
    for bx in (wx0, 42, 74, 110, 142, wx1 - 6):
        vc.build_stepped_buttress(bx, wz0 - 7, bx + 6, wz0, wall_top - 4, (0, -1))
    for bz in (wz0, 46, wz1 - 6):
        vc.build_stepped_buttress(wx0 - 7, bz, wx0, bz + 6, wall_top - 4, (-1, 0))
        vc.build_stepped_buttress(wx1, bz, wx1 + 7, bz + 6, wall_top - 4, (+1, 0))

    # Main Nave Terracotta Pitched Roof along X (eave_y=85, ridge_y=124)
    vc.build_pitched_roof_x(
        wx0, wx1, wz0, wz1,
        eave_y=wall_top - 1, ridge_y=124,
        overhang_x=5, overhang_z=4,
        fill_gables=True, gable_plaster="plaster_cream", gable_timber="sandstone_warm",
    )

    # 2. Central Projecting +Z Sanctuary Front Gable & Stepped Porch (x=58..132, z=14..114)
    px0, px1 = 58, 132   # 74 vox = 2.96m
    pz0, pz1 = 14, 114
    vc.fill_stone_box(px0 - 2, 0, pz0, px1 + 2, plinth_h, pz1 + 2, ["sandstone_warm", "paver_mid", "paver_light"], block_w=7, block_h=4, grout_prob=0.14)
    vc.fill_box(px0 - 3, plinth_h - 2, pz0, px1 + 3, plinth_h + 1, pz1 + 3, "paver_light")
    vc.fill_plaster_box(px0, plinth_h + 1, pz0, px1, 92, pz1, "plaster_cream", "ivory_bone")
    # Front corner sandstone pilasters
    for qx in (px0 - 1, px1 - 5):
        vc.fill_stone_box(qx, plinth_h, pz1 - 5, qx + 6, 92, pz1 + 2, ["paver_light", "paver_mid", "sandstone_warm"], block_w=4, block_h=4, grout_prob=0.10)
    vc.fill_box(px0 - 1, 90, pz0, px1 + 1, 92, pz1 + 1, "paver_light")

    # Front Pitched Terracotta Gable Roof along Z (eave_y=91, ridge_y=132)
    vc.build_pitched_roof_z(
        px0, px1, pz0, pz1,
        eave_y=91, ridge_y=132,
        overhang_x=4, overhang_z=4,
        fill_gables=True, gable_plaster="plaster_cream", gable_timber="sandstone_warm",
    )

    # Stepped Sandstone Entrance Porch Terrace & Cheek Lantern Piers (z=114..135)
    vc.fill_stone_box(66, 0, 114, 124, 6, 127, ["paver_mid", "sandstone_warm", "paver_light"], block_w=6, block_h=3, grout_prob=0.12)
    vc.fill_box(66, 4, 127, 124, 5, 130, "paver_light")
    vc.fill_box(64, 0, 127, 126, 4, 130, "paver_mid")
    vc.fill_box(64, 2, 130, 126, 3, 132, "paver_light")
    vc.fill_box(62, 0, 130, 128, 2, 135, "sandstone_warm")

    # Projecting Stone Porch Hood + Round-Arched Sanctuary Double Doors (z=113..122, y=6..66)
    vc.fill_stone_box(70, 6, 113, 120, 56, 122, ["paver_light", "paver_mid", "sandstone_warm"], block_w=5, block_h=4, grout_prob=0.10)
    vc.build_pitched_roof_z(70, 120, 110, 122, eave_y=55, ridge_y=67, overhang_x=3, overhang_z=2, fill_gables=True, gable_plaster="ivory_bone", gable_timber="sandstone_warm")
    # Carve deep arched portal alcove + stamp arched oak double doors
    vc.stamp_double_door_z(cx, 6, 121, +1, width=24, height=44, arched=True, frame_col="paver_light", arch_col_a="ivory_bone", arch_col_b="sandstone_warm", stone_steps=False)
    # Flanking warm brass porch lanterns on sandstone cheek piers
    for lx in (67, 120):
        vc.fill_stone_box(lx, 6, 123, lx + 4, 16, 127, ["paver_light", "sandstone_warm"], block_w=3, block_h=3, grout_prob=0.0)
        vc.fill_box(lx + 1, 16, 124, lx + 3, 21, 126, "sunflower_yellow")
        vc.fill_box(lx, 21, 123, lx + 4, 23, 127, "walnut_timber")

    # Front Rose Window Relief centered cleanly above porch hood (cx=95, cy=88, wall_z=113)
    vc.stamp_rose_window_z(cx, 88, pz1 - 1, +1, r_outer=15)

    # Tall Stained-Glass Lancet Windows (Front wings, Rear, & Side Gables)
    vc.stamp_arched_window("z", 26, 26, wz1 - 1, +1, width=12, height=42, stained_glass=True, frame_col="paver_light", mullion_col="ivory_bone")
    vc.stamp_arched_window("z", 164, 26, wz1 - 1, +1, width=12, height=42, stained_glass=True, frame_col="paver_light", mullion_col="ivory_bone")
    for rx_w in (29, 61, cx, 129, 161):
        vc.stamp_arched_window("z", rx_w, 26, wz0, -1, width=12, height=42, stained_glass=True, frame_col="paver_light", mullion_col="ivory_bone")
    for sz_w in (32, 64):
        vc.stamp_arched_window("x", sz_w, 26, wx0, -1, width=12, height=40, stained_glass=True, frame_col="paver_light", mullion_col="ivory_bone")
        vc.stamp_arched_window("x", sz_w, 26, wx1 - 1, +1, width=12, height=40, stained_glass=True, frame_col="paver_light", mullion_col="ivory_bone")
    # Side gable attic stained lancets
    vc.stamp_arched_window("x", 49, 90, wx0, -1, width=10, height=18, stained_glass=True, frame_col="paver_light", mullion_col="ivory_bone")
    vc.stamp_arched_window("x", 49, 90, wx1 - 1, +1, width=10, height=18, stained_glass=True, frame_col="paver_light", mullion_col="ivory_bone")

    # 3. Rear / Crossing Ridge Small Windbell Bell Turret (x=77..113, z=28..64, y=102..195)
    tx0, tx1 = cx - 18, cx + 18  # 77..113 (36 vox = 1.44m)
    tz0, tz1 = 28, 64            # 28..64
    t_cz = (tz0 + tz1) // 2      # 46
    # Stone turret shaft emerging solidly through roof intersection
    vc.fill_stone_box(tx0, 102, tz0, tx1, 136, tz1, ["paver_light", "sandstone_warm", "paver_mid"], block_w=5, block_h=4, grout_prob=0.14)
    vc.fill_box(tx0 - 1, 134, tz0 - 1, tx1 + 1, 137, tz1 + 1, "paver_light")

    # Open 4-Way Arched Belfry Arcade (y = 137..162) with Hanging Golden Windbell inside!
    for px in (tx0, tx1 - 6):
        for pz in (tz0, tz1 - 6):
            vc.fill_stone_box(px, 137, pz, px + 6, 160, pz + 6, ["paver_light", "sandstone_warm"], block_w=3, block_h=3, grout_prob=0.10)
    # Arched stone spandrel heads between corner piers
    for ay in range(152, 162):
        arch_inset = max(0, (160 - ay) // 2)
        vc.fill_box(tx0 + 6, ay, tz0, tx0 + 6 + arch_inset, ay + 1, tz0 + 4, "paver_light")
        vc.fill_box(tx1 - 6 - arch_inset, ay, tz0, tx1 - 6, ay + 1, tz0 + 4, "paver_light")
        vc.fill_box(tx0 + 6, ay, tz1 - 4, tx0 + 6 + arch_inset, ay + 1, tz1, "paver_light")
        vc.fill_box(tx1 - 6 - arch_inset, ay, tz1 - 4, tx1 - 6, ay + 1, tz1, "paver_light")
    vc.fill_box(tx0 - 1, 159, tz0 - 1, tx1 + 1, 163, tz1 + 1, "paver_light")
    # Hanging Golden Windbell inside open belfry
    vc.build_hanging_windbell(cx, t_cz, top_y=159)

    # Turret Pyramidal Terracotta Spire & Brass Windbell Finial (y=163..195 -> exact 7.80m)
    vc.build_hipped_roof(tx0, tx1, tz0, tz1, eave_y=163, ridge_y=183, overhang=4)
    vc.build_windbell_spire_crown(cx, t_cz, base_y=182, top_y=195, cross_span=5)
    # Front gable crest finial
    vc.fill_box(cx - 1, 134, pz1 - 1, cx + 2, 141, pz1 + 1, "brass_gold")
    vc.fill_box(cx - 3, 138, pz1 - 1, cx + 4, 139, pz1 + 1, "brass_gold")

    colliders = [
        vc.box_to_collider("chapel_nave_wings", wx0, 0, wz0, wx1, wall_top, wz1, "solid"),
        vc.box_to_collider("chapel_front_portico", px0, 0, wz1, px1, 92, 122, "solid"),
    ]
    return vc, {
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# 3. Adventurer's Guild Hall (guild_hall_vox) — ~8.0m x 5.8m x 5.2m (200 x 145 x 130)
# ---------------------------------------------------------------------------

def build_guild_hall(palette: PaletteV5) -> tuple[LandmarkCanvas, dict[str, Any]]:
    w, h, d = 200, 145, 130
    vc = LandmarkCanvas(w, h, d, palette, seed=1303, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # Twin-Gable European Hall Footprint (Main Hall x=8..192, Rear Bay z=10..52, Front Bay z=50..92)
    hx0, hx1 = 8, 192     # 184 vox = 7.36m (with eaves/gable framing ~7.84m)
    rz0, rz1 = 10, 52     # Rear wing
    fz0, fz1 = 50, 92     # Front wing
    plinth_h = 16
    gf_h = 52
    wall_top = 87

    # 1. Ground-Floor Stone Plinth & Dressed Timber-Stone Hall Masonry (y = 0..52)
    vc.fill_stone_box(hx0 - 1, 0, rz0 - 1, hx1 + 1, plinth_h, fz1 + 1, ["stone_cool_mid", "sandstone_warm", "paver_mid", "stone_grout_dark"], block_w=7, block_h=4, grout_prob=0.32)
    vc.fill_box(hx0 - 2, plinth_h - 1, rz0 - 2, hx1 + 2, plinth_h + 1, fz1 + 2, "paver_light")
    vc.fill_stone_box(hx0, plinth_h + 1, rz0, hx1, gf_h, fz1, ["paver_mid", "sandstone_warm", "paver_light"], block_w=7, block_h=4, grout_prob=0.22)
    # 1F Heavy Corner Stone Quoins
    for qy in range(18, gf_h, 6):
        if (qy // 6) % 2 == 0:
            vc.fill_box(hx0 - 1, qy, fz1 - 3, hx0 + 3, qy + 4, fz1 + 1, "paver_light")
            vc.fill_box(hx1 - 3, qy, fz1 - 3, hx1 + 1, qy + 4, fz1 + 1, "paver_light")
            vc.fill_box(hx0 - 1, qy, rz0 - 1, hx0 + 3, qy + 4, rz0 + 3, "paver_light")
            vc.fill_box(hx1 - 3, qy, rz0 - 1, hx1 + 1, qy + 4, rz0 + 3, "paver_light")

    # 2. Jetted 2nd Floor Half-Timber Cream Plaster Gallery (y = 52..87, +2 vox overhang)
    jx0, jx1 = hx0 - 2, hx1 + 2
    jrz0, jfz1 = rz0 - 2, fz1 + 2  # 8..94
    vc.fill_plaster_box(jx0, gf_h, jrz0, jx1, wall_top, jfz1, "plaster_cream", "plaster_warm")
    # Corbel brackets under 2F jetty overhang
    for bx in range(hx0 + 4, hx1 - 2, 14):
        vc.fill_box(bx, gf_h - 4, fz1, bx + 3, gf_h, jfz1, "walnut_timber")
        vc.fill_box(bx, gf_h - 4, jrz0, bx + 3, gf_h, rz0, "walnut_timber")
    for bz in range(rz0 + 4, fz1 - 2, 14):
        vc.fill_box(jx0, gf_h - 4, bz, hx0, gf_h, bz + 3, "walnut_timber")
        vc.fill_box(hx1, gf_h - 4, bz, jx1, gf_h, bz + 3, "walnut_timber")

    # Timber floor bands & vertical bay posts across wide hall
    for ty in (gf_h, gf_h + 1, wall_top - 2, wall_top - 1):
        vc.fill_box(jx0 - 1, ty, jrz0 - 1, jx1 + 1, ty + 1, jfz1 + 1, "walnut_timber")
    for px in (jx0 - 1, 34, 58, 112, 138, 164, jx1 - 2):
        vc.fill_box(px, gf_h, jrz0 - 1, px + 3, wall_top, jrz0 + 1, "walnut_timber")
        vc.fill_box(px, gf_h, jfz1 - 1, px + 3, wall_top, jfz1 + 1, "walnut_timber")
    # Center side post separating Twin Gables on -X and +X walls (z = 50..52)
    for px in (jx0 - 1, jx1 - 1):
        for pz in (jrz0 - 1, 50, jfz1 - 2):
            vc.fill_box(px, gf_h, pz, px + 2, wall_top, pz + 3, "walnut_timber")

    # 3. Twin Parallel Terracotta Pitched Roofs (creating Double Side Gables on -X & +X) + 3 Front Dormers
    vc.build_pitched_roof_x(
        jx0, jx1, jrz0, 52,
        eave_y=wall_top - 1, ridge_y=127,
        overhang_x=5, overhang_z=4,
        fill_gables=True, gable_plaster="plaster_cream", gable_timber="walnut_timber",
    )
    vc.build_pitched_roof_x(
        jx0, jx1, 50, jfz1,
        eave_y=wall_top - 1, ridge_y=127,
        overhang_x=5, overhang_z=4,
        fill_gables=True, gable_plaster="plaster_cream", gable_timber="walnut_timber",
    )
    # 3 Symmetrical Front Roof Dormers (老虎窗) emerging cleanly from the front roof slope
    for dx in (35, 100, 165):
        vc.build_dormer_z(dx, base_y=90, front_z=91, back_z=72, width=18, wall_h=14, roof_h=9)

    # 4. Central-Left Projecting Stone & Timber Entrance Porch (x=58..112, z=92..120, cx=85)
    pcx = 85
    px0, px1 = 58, 112
    pz0, pz1 = fz1, 118
    # Porch stone terrace & 3 broad descending steps (z=114..128)
    vc.fill_stone_box(px0 - 2, 0, pz0, px1 + 2, 5, pz1 + 3, ["paver_mid", "sandstone_warm", "paver_light"], block_w=6, block_h=3, grout_prob=0.18)
    vc.fill_box(px0 - 3, 0, pz1 + 3, px1 + 3, 3, pz1 + 6, "paver_light")
    vc.fill_box(px0 - 4, 0, pz1 + 6, px1 + 4, 1, pz1 + 9, "sandstone_warm")

    # Heavy Stone Porch Corner Piers + Open Timber Arch Framing + Gabled Porch Roof
    for pier_x in (px0, px1 - 8):
        vc.fill_stone_box(pier_x, 5, pz1 - 7, pier_x + 8, 42, pz1 + 1, ["paver_light", "paver_mid", "sandstone_warm"], block_w=4, block_h=4, grout_prob=0.18)
        vc.fill_box(pier_x - 1, 42, pz1 - 8, pier_x + 9, 45, pz1 + 2, "paver_light")
    # Timber porch arch lintel & side beams
    vc.fill_box(px0, 45, pz0, px1, 50, pz1 + 1, "walnut_timber")
    vc.draw_line_3d((px0 + 7, 36, pz1 - 2), (px0 + 17, 45, pz1 - 2), 0.9, "walnut_timber")
    vc.draw_line_3d((px1 - 8, 36, pz1 - 2), (px1 - 18, 45, pz1 - 2), 0.9, "walnut_timber")
    # Porch Gable Roof (y = 49..72) with Windbell Crest Shield mounted prominently on gable face!
    vc.build_pitched_roof_z(
        px0, px1, pz0, pz1 + 2,
        eave_y=49, ridge_y=72,
        overhang_x=4, overhang_z=3,
        fill_gables=True, gable_plaster="plaster_cream", gable_timber="walnut_timber",
    )
    vc.stamp_windbell_shield_z(pcx, 58, pz1 + 1, +1)

    # Grand Recessed Double Oak Entrance Doors behind Porch
    vc.stamp_double_door_z(pcx, 5, fz1, +1, width=26, height=40, arched=True, stone_steps=False)
    # Warm golden porch lanterns flanking doorway
    for lx in (px0 + 10, px1 - 12):
        vc.fill_box(lx, 24, pz1 + 1, lx + 2, 29, pz1 + 3, "sunflower_yellow")
        vc.fill_box(lx - 1, 29, pz1, lx + 3, 31, pz1 + 4, "walnut_timber")

    # 5. Right-of-Porch Adventurer Quest Notice Board (x=118..158, z=95..106) + Oak Keg/Bench Accent
    vc.build_quest_notice_board_z(118, 158, 105, base_y=0)
    # Oak guild supply barrel beside far-right wall (x=166..178, z=96..108)
    for ky in range(0, 17):
        kr = 5.0 + 1.1 * math.sin((ky / 16.0) * math.pi)
        for dx in range(-6, 7):
            for dz in range(-6, 7):
                if dx * dx + dz * dz <= kr * kr:
                    col = "slate_charcoal" if ky in (4, 12) and (dx * dx + dz * dz >= (kr - 1.0) ** 2) else "oak_mid"
                    vc._set_vox(172 + dx, ky, 102 + dz, col)

    # 6. Horizontal Row of 2F Latticed Windows + 1F Hall & Twin-Gable Side Windows
    for wx_c in (21, 45, 125, 151, 176):
        vc.stamp_lit_or_dark_window_z(wx_c, 58, jfz1 - 1, +1, width=14, height=19, lit=True, shutters=True, flower_box=True)
    for wx_c in (23, 45, 173):
        vc.stamp_lit_or_dark_window_z(wx_c, 22, fz1 - 1, +1, width=13, height=17, lit=True, shutters=True, flower_box=False)
    # Rear facade windows
    for wx_c in (34, 72, 128, 166):
        vc.stamp_lit_or_dark_window_z(wx_c, 22, rz0, -1, width=13, height=16, lit=False, shutters=True, flower_box=False)
        vc.stamp_lit_or_dark_window_z(wx_c, 58, jrz0, -1, width=13, height=18, lit=True, shutters=True, flower_box=False)
    # Side windows on Twin Gables (-X and +X)
    for sz_c in (30, 72):
        vc.stamp_lit_or_dark_window_x(sz_c, 22, hx0, -1, width=13, height=16, lit=False, shutters=True)
        vc.stamp_lit_or_dark_window_x(sz_c, 58, jx0, -1, width=13, height=18, lit=True, shutters=True)
        vc.stamp_lit_or_dark_window_x(sz_c, 92, jx0, -1, width=10, height=14, lit=True, shutters=False)
        vc.stamp_lit_or_dark_window_x(sz_c, 22, hx1 - 1, +1, width=13, height=16, lit=False, shutters=True)
        vc.stamp_lit_or_dark_window_x(sz_c, 58, jx1 - 1, +1, width=13, height=18, lit=True, shutters=True)
        vc.stamp_lit_or_dark_window_x(sz_c, 92, jx1 - 1, +1, width=10, height=14, lit=True, shutters=False)

    # 7. Tall Stone Masonry Chimney rising through rear-right roof to y = 145 (5.80m!)
    chimney_top_pos = vc.build_chimney(142, 18, 156, 32, top_y=145, base_y=0)

    colliders = [
        vc.box_to_collider("guild_main_hall", hx0, 0, rz0, hx1, wall_top, fz1, "solid"),
        vc.box_to_collider("guild_front_portico", px0, 0, fz1, px1, 72, pz1 + 2, "solid"),
        vc.box_to_collider("guild_notice_board", 118, 0, 99, 158, 44, 108, "solid"),
        vc.box_to_collider("guild_chimney", 142, 0, 18, 156, 145, 32, "solid"),
    ]
    return vc, {
        "hub_local_pos": None,
        "chimney_top_pos": chimney_top_pos,
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# Registry & Build Driver
# ---------------------------------------------------------------------------

BUILDING_SPECS: list[dict[str, Any]] = [
    {"id": "clock_tower_vox", "display_name": "晨风镇风铃钟楼", "builder": build_clock_tower},
    {"id": "windbell_chapel_vox", "display_name": "风铃礼拜堂", "builder": build_windbell_chapel},
    {"id": "guild_hall_vox", "display_name": "晨风冒险者行会大厅", "builder": build_guild_hall},
]


def build_landmarks_a(only_ids: set[str] | None = None) -> list[dict[str, Any]]:
    from voxel_mesh_core import VOXEL_SIZE_M as CORE_VOXEL_SIZE, build_and_export_voxel_glb, load_palette  # noqa: E402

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

        meta["max_srgb"] = max_srgb
        meta["build_time_s"] = elapsed
        out_glb.with_suffix(".meta.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")

        results.append(meta)
        print(
            f"[OK] {aid:<22} | vox={meta['voxel_count']:>7} | tris={meta['mesh_stats']['triangles']:>6} "
            f"| size={meta['size_m']} | srgb<={max_srgb} | oop={meta['mesh_stats']['out_of_palette']} | {elapsed:.3f}s"
        )

    print(f"\nBuilt {len(results)} Round 13 landmarks (Worker A) in {time.perf_counter() - t_total:.3f}s")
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
        sun_data.energy = 2.75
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
            bsdf.inputs["Base Color"].default_value = (0.62, 0.67, 0.59, 1.0)
            bsdf.inputs["Roughness"].default_value = 0.95
        plane.data.materials.append(mat)

    def frame_camera(bmin: Vector, bmax: Vector, view_dir: Vector, zoom_factor: float = 1.10) -> None:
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

    view_dirs = {
        "clock_tower_vox": (Vector((0.68, -1.0, 0.42)), 1.08),
        "windbell_chapel_vox": (Vector((0.62, -1.0, 0.56)), 1.06),
        "guild_hall_vox": (Vector((0.58, -1.0, 0.58)), 1.06),
    }

    for idx, spec in enumerate(BUILDING_SPECS):
        aid = spec["id"]
        glb_path = BUILDINGS_OUT_DIR / f"{aid}.glb"
        reset_scene()
        bmin, bmax = import_glb_and_bbox(glb_path)
        fix_materials()
        span = max(6.0, (bmax - bmin).length * 4.0)
        add_ground_plane(bmin.z - 0.002, span)
        vdir, zf = view_dirs[aid]
        frame_camera(bmin, bmax, vdir, zoom_factor=zf)
        bpy.context.scene.render.filepath = str(tiles_dir / f"{idx:02d}_{aid}.png")
        bpy.ops.render.render(write_still=True)

    # 4th panel: True 1:1 Scale Skyline & Grounding Comparison
    reset_scene()
    b0_min, b0_max = import_glb_and_bbox(BUILDINGS_OUT_DIR / "guild_hall_vox.glb", (-7.0, 0.0, 0.0))
    b1_min, b1_max = import_glb_and_bbox(BUILDINGS_OUT_DIR / "clock_tower_vox.glb", (0.0, 0.0, 0.0))
    b2_min, b2_max = import_glb_and_bbox(BUILDINGS_OUT_DIR / "windbell_chapel_vox.glb", (6.8, 0.0, 0.0))
    all_min = Vector((min(b0_min.x, b1_min.x, b2_min.x), min(b0_min.y, b1_min.y, b2_min.y), 0.0))
    all_max = Vector((max(b0_max.x, b1_max.x, b2_max.x), max(b0_max.y, b1_max.y, b2_max.y), max(b0_max.z, b1_max.z, b2_max.z)))
    fix_materials()
    add_ground_plane(-0.002, 80.0)
    frame_camera(all_min, all_max, Vector((0.36, -1.0, 0.34)), zoom_factor=0.92)
    bpy.context.scene.render.filepath = str(tiles_dir / "03_skyline_scale_check.png")
    bpy.ops.render.render(write_still=True)


def run_audit_render(blender_exe: Path) -> Path:
    from PIL import Image, ImageDraw, ImageFont  # type: ignore

    AUDIT_PNG_PATH.parent.mkdir(parents=True, exist_ok=True)
    tiles_dir = Path(tempfile.mkdtemp(prefix="r13_landmarks_a_"))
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
            str(tiles_dir),
        ]
        print("Launching Blender 5.2.1 audit render:", " ".join(cmd))
        subprocess.run(cmd, check=True)

        cols, rows = 2, 2
        tw, th = 900, 700
        header_h = 80
        sheet = Image.new("RGB", (cols * tw, header_h + rows * th), (30, 32, 36))
        draw = ImageDraw.Draw(sheet)

        try:
            font_title = ImageFont.truetype("C:/Windows/Fonts/msyh.ttc", 28)
            font_label = ImageFont.truetype("C:/Windows/Fonts/msyh.ttc", 20)
            font_sub = ImageFont.truetype("C:/Windows/Fonts/consola.ttf", 15)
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
            f"Windbell Hamlet R13 Civic & Sacred Landmarks (Worker A) | 3 Buildings | {total_tris:,} Tris | {total_vox:,} Voxels | VOXEL=0.04m",
            fill=(242, 232, 210),
            font=font_title,
        )

        keys = [s["id"] for s in BUILDING_SPECS] + ["skyline_scale_check"]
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
            draw.rectangle([x0 + 2, y0 + 2, x0 + tw - 3, y0 + 62], fill=(24, 24, 28))
            if key == "skyline_scale_check":
                lbl = "skyline_scale_check (1:1 真实比例天际线 & 落地对比)"
                sub = "Left: guild_hall(5.8m) | Center: clock_tower(10.4m skyline anchor) | Right: windbell_chapel(7.8m)"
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
        shutil.rmtree(tiles_dir, ignore_errors=True)


def main() -> None:
    argv = sys.argv[1:]
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    parser = argparse.ArgumentParser(description="Build Round 13 Windbell Hamlet landmark buildings (Worker A).")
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
        build_landmarks_a(only_set)
    if args.audit_render:
        run_audit_render(args.blender_exe)


if __name__ == "__main__":
    main()
