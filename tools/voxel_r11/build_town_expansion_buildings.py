#!/usr/bin/env python3
"""Round 12 Landmark Voxel Buildings Builder for Full Windbell Hamlet.

Generates 7 new landmark buildings at unified VOXEL_SIZE_M = 0.04m using
voxel_mesh_core.py (Greedy Meshing + 4-level Cavity AO + 56-color Palette v5),
writes companion .meta.json files, and renders a 3/4 overhead Blender 5.2.1 audit sheet.

Owned buildings (all facing +Z):
  1. tavern_inn_vox.glb
  2. blacksmith_forge_vox.glb
  3. mayor_manor_vox.glb
  4. herbalist_shop_vox.glb
  5. south_gate_vox.glb
  6. city_wall_seg_vox.glb
  7. corner_watchtower_vox.glb

Usage:
    python tools/voxel_r11/build_town_expansion_buildings.py --audit-render
    python tools/voxel_r11/build_town_expansion_buildings.py --only south_gate_vox city_wall_seg_vox
"""

from __future__ import annotations

import argparse
import json
import math
import subprocess
import sys
import time
from pathlib import Path
from typing import TYPE_CHECKING, Any, Callable

import numpy as np

TOOLS_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = TOOLS_DIR.parent.parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

from build_voxel_architecture import VoxelCanvas, _clamp_slice, _hash_3d, verify_srgb_cap  # noqa: E402

if TYPE_CHECKING:
    from voxel_mesh_core import PaletteV5

VOXEL_SIZE_M = 0.04
BUILDINGS_OUT_DIR = PROJECT_ROOT / "godot_project" / "assets" / "voxel_r11" / "buildings"
AUDIT_PNG_PATH = PROJECT_ROOT / "deliverables" / "round12_full_voxel_town" / "expansion_buildings_audit.png"
PALETTE_PATH = TOOLS_DIR / "palette_v5.json"
SRGB_CAP_MAX = 230


class ExpansionVoxelCanvas(VoxelCanvas):
    """Extended VoxelCanvas with rich miniature architectural relief helpers."""

    def fill_stone_wrap(
        self,
        x0: int,
        y0: int,
        z0: int,
        x1: int,
        y1: int,
        z1: int,
        palette_names: list[str],
        *,
        block_w: int = 8,
        block_h: int = 4,
        grout_name: str | None = "stone_grout_dark",
        grout_prob: float = 0.35,
        wrap_x: int = 0,
    ) -> None:
        """Staggered ashlar stone masonry with optional periodic X wrapping for seamless wall tiling."""
        ax0, ax1 = _clamp_slice(x0, x1, self.w)
        ay0, ay1 = _clamp_slice(y0, y1, self.h)
        az0, az1 = _clamp_slice(z0, z1, self.d)
        if not (ax0 < ax1 and ay0 < ay1 and az0 < az1):
            return
        xs, ys, zs = np.ogrid[ax0:ax1, ay0:ay1, az0:az1]
        by = (ys - ay0) // max(1, block_h)
        shift = (by % 2) * (block_w // 2)
        if wrap_x > 0:
            x_eff = (xs + shift) % wrap_x
            bx = x_eff // max(1, block_w)
            in_x = x_eff % block_w
        else:
            bx = (xs + shift) // max(1, block_w)
            in_x = (xs + shift) % block_w
        bz = (zs + shift) // max(1, block_w)
        hval = _hash_3d(bx, by, bz, self.seed)
        pids = np.array([self.c(n) for n in palette_names], dtype=np.int16)
        chosen = pids[hval % len(pids)]

        if grout_name is not None and grout_prob > 0.0:
            grout_id = self.c(grout_name)
            in_y = (ys - ay0) % block_h
            in_z = (zs + shift) % block_w
            seam = (in_y == 0) | ((in_x == 0) & (in_z == 0))
            v_hash = _hash_3d(xs % wrap_x if wrap_x > 0 else xs, ys, zs, self.seed + 17)
            use_grout = seam & ((v_hash % 100) < int(grout_prob * 100))
            chosen = np.where(use_grout, grout_id, chosen)

        self.grid[ax0:ax1, ay0:ay1, az0:az1] = chosen

    def stamp_lit_or_dark_window_z(
        self,
        cx: int,
        y0: int,
        wall_z: int,
        out_dir: int,
        width: int = 12,
        height: int = 14,
        *,
        lit: bool = False,
        shutters: bool = True,
        flower_box: bool = False,
        frame_col: str = "walnut_timber",
        mullion_col: str = "oak_mid",
    ) -> None:
        """Stamp recessed latticed window (dark reflective or warm-lit tavern glass) on a Z-facing wall."""
        if not lit:
            self.stamp_window_z(
                cx,
                y0,
                wall_z,
                out_dir,
                width=width,
                height=height,
                shutters=shutters,
                flower_box=flower_box,
                frame_col=frame_col,
                mullion_col=mullion_col,
            )
            return

        x0 = cx - width // 2
        x1 = x0 + width
        y1 = y0 + height
        fz_out = wall_z + out_dir
        fz_in = wall_z - out_dir
        fz_back = wall_z - 2 * out_dir

        # Proud timber frame (+1 voxel)
        self.fill_box(x0 - 1, y0 - 1, min(wall_z, fz_out), x1 + 1, y1 + 1, max(wall_z, fz_out) + 1, frame_col)
        self.carve_box(x0 + 1, y0 + 1, min(wall_z, fz_out), x1 - 1, y1 - 1, max(wall_z, fz_out) + 1)

        # Warm glowing interior glass panes (bakery_amber outer glow + sunflower_yellow bright core)
        self.fill_box(x0 + 1, y0 + 1, fz_in, x1 - 1, y1 - 1, fz_in + 1, "bakery_amber")
        if width >= 10 and height >= 10:
            self.fill_box(x0 + 3, y0 + 3, fz_in, x1 - 3, y1 - 3, fz_in + 1, "sunflower_yellow")
        self.fill_box(x0, y0, fz_back, x1, y1, fz_back + 1, "chestnut_dark")

        # Cross & double mullions recessed 1 voxel inside frame
        mx = (x0 + x1) // 2
        my = (y0 + y1) // 2
        self.fill_box(mx, y0 + 1, wall_z, mx + 1, y1 - 1, wall_z + 1, mullion_col)
        self.fill_box(x0 + 1, my, wall_z, x1 - 1, my + 1, wall_z + 1, mullion_col)
        if width >= 16:
            q1 = x0 + width // 4
            q3 = x1 - width // 4
            self.fill_box(q1, y0 + 1, wall_z, q1 + 1, y1 - 1, wall_z + 1, mullion_col)
            self.fill_box(q3, y0 + 1, wall_z, q3 + 1, y1 - 1, wall_z + 1, mullion_col)

        # Proud windowsill (+2 voxels)
        sz0 = min(wall_z, wall_z + 2 * out_dir)
        sz1 = max(wall_z, wall_z + 2 * out_dir) + 1
        self.fill_box(x0 - 2, y0 - 2, sz0, x1 + 2, y0, sz1, "oak_light")

        if shutters:
            sh_w = max(4, width // 3)
            for sx0 in (x0 - 1 - sh_w, x1 + 1):
                sx1 = sx0 + sh_w
                self.fill_box(sx0, y0, fz_out, sx1, y1, fz_out + 1, "oak_mid")
                for ly in range(y0 + 2, y1 - 1, 3):
                    self.fill_box(sx0 + 1, ly, fz_out, sx1 - 1, ly + 1, fz_out + 1, "walnut_timber")

        if flower_box:
            bz0 = min(wall_z + out_dir, wall_z + 3 * out_dir)
            bz1 = max(wall_z + out_dir, wall_z + 3 * out_dir) + 1
            self.fill_box(x0 - 2, y0 - 4, bz0, x1 + 2, y0 - 1, bz1, "oak_mid")
            self.fill_box(x0 - 1, y0 - 2, bz0, x1 + 1, y0 - 1, bz1, "walnut_timber")
            for fx in range(x0 - 1, x1 + 1):
                for fz in range(bz0, bz1):
                    h = int(_hash_3d(np.array([fx]), np.array([y0]), np.array([fz]), self.seed + 91)[0])
                    if (h % 3) != 0:
                        self.fill_box(fx, y0 - 1, fz, fx + 1, y0 + 1 + (h % 2), fz + 1, "meadow_mid" if h % 2 == 0 else "leaf_forest")
                    if (h % 5) == 0:
                        bcol = "flower_pink" if (h % 10) < 5 else "sunflower_yellow"
                        self.fill_box(fx, y0 + 1, fz, fx + 1, y0 + 2, fz + 1, bcol)

    def stamp_lit_or_dark_window_x(
        self,
        cz: int,
        y0: int,
        wall_x: int,
        out_dir: int,
        width: int = 12,
        height: int = 14,
        *,
        lit: bool = False,
        shutters: bool = True,
        frame_col: str = "walnut_timber",
        mullion_col: str = "oak_mid",
    ) -> None:
        if not lit:
            self.stamp_window_x(
                cz,
                y0,
                wall_x,
                out_dir,
                width=width,
                height=height,
                shutters=shutters,
                frame_col=frame_col,
                mullion_col=mullion_col,
            )
            return
        z0 = cz - width // 2
        z1 = z0 + width
        y1 = y0 + height
        fx_out = wall_x + out_dir
        fx_in = wall_x - out_dir
        fx_back = wall_x - 2 * out_dir
        self.fill_box(min(wall_x, fx_out), y0 - 1, z0 - 1, max(wall_x, fx_out) + 1, y1 + 1, z1 + 1, frame_col)
        self.carve_box(min(wall_x, fx_out), y0 + 1, z0 + 1, max(wall_x, fx_out) + 1, y1 - 1, z1 - 1)
        self.fill_box(fx_in, y0 + 1, z0 + 1, fx_in + 1, y1 - 1, z1 - 1, "bakery_amber")
        if width >= 10 and height >= 10:
            self.fill_box(fx_in, y0 + 3, z0 + 3, fx_in + 1, y1 - 3, z1 - 3, "sunflower_yellow")
        self.fill_box(fx_back, y0, z0, fx_back + 1, y1, z1, "chestnut_dark")
        mz = (z0 + z1) // 2
        my = (y0 + y1) // 2
        self.fill_box(wall_x, y0 + 1, mz, wall_x + 1, y1 - 1, mz + 1, mullion_col)
        self.fill_box(wall_x, my, z0 + 1, wall_x + 1, my + 1, z1 - 1, mullion_col)
        sx0 = min(wall_x, wall_x + 2 * out_dir)
        sx1 = max(wall_x, wall_x + 2 * out_dir) + 1
        self.fill_box(sx0, y0 - 2, z0 - 2, sx1, y0, z1 + 2, "oak_light")
        if shutters:
            sh_w = max(4, width // 3)
            for sz0 in (z0 - 1 - sh_w, z1 + 1):
                sz1 = sz0 + sh_w
                self.fill_box(fx_out, y0, sz0, fx_out + 1, y1, sz1, "oak_mid")
                for ly in range(y0 + 2, y1 - 1, 3):
                    self.fill_box(fx_out, ly, sz0 + 1, fx_out + 1, ly + 1, sz1 - 1, "walnut_timber")

    def stamp_double_door_z(
        self,
        cx: int,
        y0: int,
        wall_z: int,
        out_dir: int,
        width: int = 24,
        height: int = 44,
        *,
        arched: bool = True,
        frame_col: str = "walnut_timber",
        arch_col_a: str = "paver_light",
        arch_col_b: str = "sandstone_warm",
        wood_steps: bool = False,
        stone_steps: bool = False,
    ) -> None:
        """Stamp wide recessed double plank door with voussoir stone arch, iron hinges, brass knobs, and steps."""
        x0 = cx - width // 2
        x1 = x0 + width
        y1 = y0 + height
        fz_out = wall_z + out_dir
        fz_in = wall_z - out_dir
        fz_back = wall_z - 2 * out_dir

        if wood_steps and y0 > 0:
            step_h = y0
            n_treads = max(2, step_h // 2 + 1)
            for s in range(n_treads):
                sy_top = max(1, step_h - s * 2)
                sz_f = wall_z + out_dir * (2 + s * 3)
                sz_b = wall_z + out_dir * (5 + s * 3)
                self.fill_box(x0 - 3, 0, min(sz_f, sz_b), x1 + 3, sy_top, max(sz_f, sz_b) + 1, "walnut_timber")
                self.fill_box(x0 - 3, max(0, sy_top - 1), min(sz_f, sz_b), x1 + 3, sy_top, max(sz_f, sz_b) + 1, "oak_light" if s % 2 == 0 else "oak_mid")
        elif stone_steps and y0 > 0:
            step_h = y0
            n_treads = max(2, step_h // 2 + 1)
            for s in range(n_treads):
                sy_top = max(1, step_h - s * 2)
                sz_f = wall_z + out_dir * (2 + s * 3)
                sz_b = wall_z + out_dir * (5 + s * 3)
                self.fill_box(x0 - 4, 0, min(sz_f, sz_b), x1 + 4, sy_top, max(sz_f, sz_b) + 1, "paver_mid")
                self.fill_box(x0 - 4, max(0, sy_top - 1), min(sz_f, sz_b), x1 + 4, sy_top, max(sz_f, sz_b) + 1, "paver_light")

        # Frame
        self.fill_box(x0 - 2, y0, min(wall_z, fz_out), x1 + 2, y1 + 2, max(wall_z, fz_out) + 1, frame_col)
        self.carve_box(x0, y0, min(wall_z, fz_out), x1, y1, max(wall_z, fz_out) + 1)

        # Double plank leaves with center meeting stile
        for px in range(x0, x1):
            if abs(px - cx) <= 0:
                pcol = "walnut_timber"
            elif (px - x0) % 4 == 0:
                pcol = "walnut_timber"
            elif (px - x0) % 4 == 2:
                pcol = "oak_light"
            else:
                pcol = "oak_mid"
            self.fill_box(px, y0, fz_in, px + 1, y1, fz_in + 1, pcol)
        self.fill_box(cx - 1, y0, fz_in, cx + 1, y1, fz_in + 1, "walnut_timber")
        self.fill_box(x0 - 1, y0, fz_back, x1 + 1, y1 + 1, fz_back + 1, "umber_shadow")

        if arched:
            r_in = width * 0.5
            r_out = r_in + 3.0
            arch_cy = y1 - width // 2
            for vx in range(x0 - 4, x1 + 4):
                for vy in range(arch_cy, y1 + 5):
                    dist = math.hypot(vx + 0.5 - cx, vy + 0.5 - arch_cy)
                    if dist < r_in:
                        self.carve_box(vx, vy, min(wall_z, fz_out), vx + 1, vy + 1, max(wall_z, fz_out) + 1)
                        pcol = "walnut_timber" if abs(vx - cx) <= 0 or (vx - x0) % 4 == 0 else "oak_mid"
                        self.fill_box(vx, vy, fz_in, vx + 1, vy + 1, fz_in + 1, pcol)
                    elif dist <= r_out:
                        ang = math.atan2(vy - arch_cy, vx - cx)
                        seg = int(round(ang * 4.5))
                        acol = arch_col_a if (seg % 2 == 0) else arch_col_b
                        self.fill_box(vx, vy, min(wall_z, fz_out), vx + 1, vy + 1, max(wall_z, fz_out) + 1, acol)

        # Iron strap hinges on both sides + twin brass handles
        for hy in (y0 + 8, y1 - 14):
            self.fill_box(x0 + 1, hy, fz_in + out_dir, x0 + 6, hy + 2, fz_in + out_dir + 1, "slate_charcoal")
            self.fill_box(x1 - 6, hy, fz_in + out_dir, x1 - 1, hy + 2, fz_in + out_dir + 1, "slate_charcoal")
        self.fill_box(cx - 4, y0 + 17, fz_in + out_dir, cx - 2, y0 + 20, fz_in + out_dir + 1, "brass_gold")
        self.fill_box(cx + 2, y0 + 17, fz_in + out_dir, cx + 4, y0 + 20, fz_in + out_dir + 1, "brass_gold")

    def build_pitched_roof_z(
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
    ) -> None:
        """Build a pitched terracotta roof with ridge along Z, stepped tiles, rafters, and timbered gables."""
        x_mid = (x0 + x1) * 0.5
        half_span = max(1.0, (x1 - x0) * 0.5)
        slope_h = max(1, ridge_y - eave_y)

        if fill_gables:
            for x in range(x0, x1):
                frac = 1.0 - abs((x + 0.5) - x_mid) / half_span
                top_y = eave_y + int(round(frac * slope_h))
                if top_y > eave_y:
                    self.fill_plaster_box(x, eave_y, z0, x + 1, top_y, z1, gable_plaster)
                    if abs((x + 0.5) - x_mid) < 1.5:
                        self.fill_box(x, eave_y, z0 - 1, x + 1, top_y, z0 + 1, gable_timber)
                        self.fill_box(x, eave_y, z1 - 1, x + 1, top_y, z1 + 1, gable_timber)
            # Collar beam + diagonal trusses strictly inside gable triangle (zero roof poke-through)
            if slope_h >= 14:
                collar_y = eave_y + int(slope_h * 0.42)
                cx_span = max(3, int(half_span * 0.48))
                for gz_out in (z0 - 1, z1):
                    self.fill_box(int(x_mid) - cx_span, collar_y, gz_out, int(x_mid) + cx_span, collar_y + 2, gz_out + 1, gable_timber)
                    self.draw_line_3d((x_mid, eave_y + 1, gz_out), (x_mid - cx_span + 1, collar_y, gz_out), 0.7, gable_timber)
                    self.draw_line_3d((x_mid, eave_y + 1, gz_out), (x_mid + cx_span - 1, collar_y, gz_out), 0.7, gable_timber)

        # Exposed rafter tails along left & right eaves
        for rz in range(z0 - 1, z1 + 1, 6):
            self.fill_box(x0 - overhang_x + 1, eave_y - 2, rz, x0 + 1, eave_y, rz + 2, "walnut_timber")
            self.fill_box(x1 - 1, eave_y - 2, rz, x1 + overhang_x - 1, eave_y, rz + 2, "walnut_timber")

        rx0 = x0 - overhang_x
        rx1 = x1 + overhang_x
        rz0 = z0 - overhang_z
        rz1 = z1 + overhang_z
        c_bright = self.c("terracotta_bright")
        c_mid = self.c("terracotta_mid")
        c_dark = self.c("terracotta_dark")
        c_barge = self.c("walnut_timber")

        for x in range(rx0, rx1):
            dist_from_mid = abs((x + 0.5) - x_mid)
            frac = 1.0 - dist_from_mid / half_span
            base_y = eave_y + int(round(frac * slope_h))
            row_step = int(round(dist_from_mid)) // 3
            for z in range(rz0, rz1):
                is_edge_z = (z <= rz0 + 1) or (z >= rz1 - 2)
                rib = ((z - rz0) % 4 == 0)
                tile_h = 2 + (1 if rib else 0)
                col_id = c_dark if (row_step % 3 == 0) else (c_bright if ((z + row_step) % 5 == 0) else c_mid)
                if rib and col_id == c_mid:
                    col_id = c_bright
                if is_edge_z:
                    col_id = c_barge
                self.fill_box(x, base_y, z, x + 1, base_y + tile_h, z + 1, col_id)
                self.fill_box(x, base_y - 1, z, x + 1, base_y, z + 1, c_dark if not is_edge_z else c_barge)

        mx = int(round(x_mid))
        self.fill_box(mx - 2, ridge_y + 1, rz0, mx + 2, ridge_y + 4, rz1, "terracotta_dark")
        self.fill_box(mx - 1, ridge_y + 3, rz0, mx + 1, ridge_y + 5, rz1, "sandstone_warm")

    def build_pitched_roof_x(
        self,
        x0: int,
        x1: int,
        z0: int,
        z1: int,
        eave_y: int,
        ridge_y: int,
        *,
        overhang_x: int = 3,
        overhang_z: int = 3,
        fill_gables: bool = True,
        gable_plaster: str = "plaster_cream",
        gable_timber: str = "walnut_timber",
    ) -> None:
        """Build a pitched terracotta roof with ridge along X; keeps gable trusses cleanly inside roof slope."""
        z_mid = (z0 + z1) * 0.5
        half_span = max(1.0, (z1 - z0) * 0.5)
        slope_h = max(1, ridge_y - eave_y)

        if fill_gables:
            for z in range(z0, z1):
                frac = 1.0 - abs((z + 0.5) - z_mid) / half_span
                top_y = eave_y + int(round(frac * slope_h))
                if top_y > eave_y:
                    self.fill_plaster_box(x0, eave_y, z, x1, top_y, z + 1, gable_plaster)
                    if abs((z + 0.5) - z_mid) < 1.5:
                        self.fill_box(x0 - 1, eave_y, z, x0 + 1, top_y, z + 1, gable_timber)
                        self.fill_box(x1 - 1, eave_y, z, x1 + 1, top_y, z + 1, gable_timber)
            if slope_h >= 14:
                collar_y = eave_y + int(slope_h * 0.42)
                cz_span = max(3, int(half_span * 0.48))
                for gx_out in (x0 - 1, x1):
                    self.fill_box(gx_out, collar_y, int(z_mid) - cz_span, gx_out + 1, collar_y + 2, int(z_mid) + cz_span, gable_timber)
                    self.draw_line_3d((gx_out, eave_y + 1, z_mid), (gx_out, collar_y, z_mid - cz_span + 1), 0.7, gable_timber)
                    self.draw_line_3d((gx_out, eave_y + 1, z_mid), (gx_out, collar_y, z_mid + cz_span - 1), 0.7, gable_timber)

        for rx in range(x0 - 1, x1 + 1, 6):
            self.fill_box(rx, eave_y - 2, z0 - overhang_z + 1, rx + 2, eave_y, z0 + 1, "walnut_timber")
            self.fill_box(rx, eave_y - 2, z1 - 1, rx + 2, eave_y, z1 + overhang_z - 1, "walnut_timber")

        rx0 = x0 - overhang_x
        rx1 = x1 + overhang_x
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
            row_step = int(round(dist_from_mid)) // 3
            for x in range(rx0, rx1):
                is_edge_x = (x <= rx0 + 1) or (x >= rx1 - 2)
                rib = ((x - rx0) % 4 == 0)
                tile_h = 2 + (1 if rib else 0)
                col_id = c_dark if (row_step % 3 == 0) else (c_bright if ((x + row_step) % 5 == 0) else c_mid)
                if rib and col_id == c_mid:
                    col_id = c_bright
                if is_edge_x:
                    col_id = c_barge
                self.fill_box(x, base_y, z, x + 1, base_y + tile_h, z + 1, col_id)
                self.fill_box(x, base_y - 1, z, x + 1, base_y, z + 1, c_dark if not is_edge_x else c_barge)

        mz = int(round(z_mid))
        self.fill_box(rx0, ridge_y + 1, mz - 2, rx1, ridge_y + 4, mz + 2, "terracotta_dark")
        self.fill_box(rx0, ridge_y + 3, mz - 1, rx1, ridge_y + 5, mz + 1, "sandstone_warm")

    def build_hipped_roof(
        self,
        x0: int,
        x1: int,
        z0: int,
        z1: int,
        eave_y: int,
        ridge_y: int,
        *,
        overhang: int = 4,
    ) -> None:
        """Build a 4-slope pyramidal/hipped terracotta roof with stepped tiles and hip ribs."""
        x_mid = (x0 + x1) * 0.5
        z_mid = (z0 + z1) * 0.5
        hx = max(1.0, (x1 - x0) * 0.5)
        hz = max(1.0, (z1 - z0) * 0.5)
        slope_h = max(1, ridge_y - eave_y)

        rx0, rx1 = x0 - overhang, x1 + overhang
        rz0, rz1 = z0 - overhang, z1 + overhang

        # Exposed rafter tails on all 4 sides
        for rx in range(x0 + 2, x1 - 1, 6):
            self.fill_box(rx, eave_y - 2, rz0 + 1, rx + 2, eave_y, z0 + 1, "walnut_timber")
            self.fill_box(rx, eave_y - 2, z1 - 1, rx + 2, eave_y, rz1 - 1, "walnut_timber")
        for rz in range(z0 + 2, z1 - 1, 6):
            self.fill_box(rx0 + 1, eave_y - 2, rz, x0 + 1, eave_y, rz + 2, "walnut_timber")
            self.fill_box(x1 - 1, eave_y - 2, rz, rx1 - 1, eave_y, rz + 2, "walnut_timber")

        c_bright = self.c("terracotta_bright")
        c_mid = self.c("terracotta_mid")
        c_dark = self.c("terracotta_dark")
        c_ridge = self.c("sandstone_warm")

        for x in range(rx0, rx1):
            dx = abs((x + 0.5) - x_mid)
            fx = dx / hx
            for z in range(rz0, rz1):
                dz = abs((z + 0.5) - z_mid)
                fz = dz / hz
                f_max = max(fx, fz)
                frac = 1.0 - f_max
                base_y = eave_y + int(round(frac * slope_h))
                # Solid inner pyramid core down to eave_y so steep hipped roof is airtight
                if base_y > eave_y:
                    self.fill_box(x, eave_y, z, x + 1, base_y, z + 1, c_dark)
                is_hip = abs(fx - fz) < 0.08
                step_band = int(round(f_max * max(hx, hz))) // 3
                rib = ((x if fz >= fx else z) % 4 == 0)
                tile_h = 2 + (1 if (rib or is_hip) else 0)
                if is_hip:
                    col_id = c_ridge if base_y >= ridge_y - 2 else c_dark
                elif step_band % 3 == 0:
                    col_id = c_dark
                elif (x + z + step_band) % 5 == 0 or rib:
                    col_id = c_bright
                else:
                    col_id = c_mid
                self.fill_box(x, base_y, z, x + 1, base_y + tile_h, z + 1, col_id)

    def build_dormer_z(
        self,
        cx: int,
        base_y: int,
        front_z: int,
        back_z: int,
        *,
        width: int = 16,
        wall_h: int = 13,
        roof_h: int = 8,
    ) -> None:
        """Build a miniature roof dormer facing +Z emerging cleanly from a pitched roof slope."""
        x0 = cx - width // 2
        x1 = x0 + width
        top_y = base_y + wall_h
        self.fill_plaster_box(x0, base_y, back_z, x1, top_y, front_z, "plaster_cream")
        self.fill_box(x0 - 1, base_y, front_z - 1, x0 + 1, top_y, front_z + 1, "walnut_timber")
        self.fill_box(x1 - 1, base_y, front_z - 1, x1 + 1, top_y, front_z + 1, "walnut_timber")
        self.stamp_lit_or_dark_window_z(cx, base_y + 2, front_z - 1, +1, width=width - 6, height=wall_h - 4, shutters=False, flower_box=False)
        self.build_pitched_roof_z(
            x0,
            x1,
            back_z,
            front_z,
            eave_y=top_y - 1,
            ridge_y=top_y + roof_h,
            overhang_x=2,
            overhang_z=2,
            fill_gables=True,
        )

    def build_chimney(
        self,
        x0: int,
        z0: int,
        x1: int,
        z1: int,
        top_y: int,
        *,
        base_y: int = 0,
    ) -> list[float]:
        """Build a coarse stone masonry chimney with corbelled lip and dark flue, returning chimney_top_pos."""
        self.fill_stone_box(
            x0, base_y, z0, x1, top_y - 4, z1,
            ["stone_cool_mid", "paver_mid", "sandstone_warm", "stone_grout_dark"],
            block_w=4, block_h=3, grout_prob=0.42,
        )
        # Stepped stone corbel collar & rim
        self.fill_box(x0 - 1, top_y - 5, z0 - 1, x1 + 1, top_y - 3, z1 + 1, "paver_light")
        self.fill_box(x0 - 1, top_y - 3, z0 - 1, x1 + 1, top_y - 1, z1 + 1, "stone_cool_mid")
        self.fill_box(x0, top_y - 1, z0, x1, top_y, z1, "paver_mid")
        # Carve dark flue cavity
        if (x1 - x0) >= 8 and (z1 - z0) >= 8:
            self.carve_box(x0 + 3, top_y - 4, z0 + 3, x1 - 3, top_y, z1 - 3)
            self.fill_box(x0 + 3, top_y - 5, z0 + 3, x1 - 3, top_y - 4, z1 - 3, "roast_ink")
        return self.to_meters((x0 + x1) * 0.5, float(top_y), (z0 + z1) * 0.5)

    def stamp_banner_z(
        self,
        cx: int,
        top_y: int,
        z_pos: int,
        out_dir: int = +1,
        *,
        half_w: int = 6,
        length: int = 38,
    ) -> None:
        """Stamp hanging Windbell blue-gold swallowtail banner on Z-facing stone pier."""
        bz = z_pos + out_dir
        # Crossbar & brass finials
        self.fill_box(cx - half_w - 2, top_y, bz - 1, cx + half_w + 3, top_y + 2, bz + 1, "walnut_timber")
        self.fill_box(cx - half_w - 3, top_y, bz, cx - half_w - 2, top_y + 2, bz + 1, "brass_gold")
        self.fill_box(cx + half_w + 3, top_y, bz, cx + half_w + 4, top_y + 2, bz + 1, "brass_gold")

        y_bot = top_y - length
        notch = 8
        for by in range(y_bot, top_y):
            for bx in range(cx - half_w, cx + half_w + 1):
                dx_b = abs(bx - cx)
                if by < y_bot + notch and dx_b < (y_bot + notch - by):
                    continue
                is_border = (dx_b == half_w) or (by == top_y - 1) or (by <= y_bot + notch and dx_b == (y_bot + notch - by))
                col = "brass_gold" if is_border else ("royal_navy" if dx_b >= half_w - 2 else "sky_dress_blue")
                self.fill_box(bx, by, bz, bx + 1, by + 1, bz + 1, col)

        # Golden Windbell pixel emblem in middle of banner
        em_y = top_y - length // 2 + 4
        self.fill_box(cx - 2, em_y - 3, bz + out_dir, cx + 3, em_y + 5, bz + out_dir + 1, "brass_gold")
        self.fill_box(cx - 4, em_y - 5, bz + out_dir, cx + 5, em_y - 2, bz + out_dir + 1, "sunflower_yellow")
        self.fill_box(cx - 1, em_y + 5, bz + out_dir, cx + 2, em_y + 7, bz + out_dir + 1, "brass_gold")
        self.fill_box(cx, em_y - 7, bz + out_dir, cx + 1, em_y - 5, bz + out_dir + 1, "bakery_amber")

    def stamp_windbell_shield_z(self, cx: int, cy: int, wall_z: int, out_dir: int = +1) -> None:
        """Carved raised Windbell crest shield for South Gate lintel / Manor pediment."""
        z0 = wall_z + out_dir
        for dx in range(-8, 9):
            for dy in range(-8, 8):
                # Classic heraldic shield silhouette
                if dy >= 0:
                    in_shield = abs(dx) <= 7
                    is_rim = abs(dx) >= 6 or dy >= 6
                else:
                    max_x = max(0, int(round(7.5 * (1.0 + dy / 9.0))))
                    in_shield = abs(dx) <= max_x
                    is_rim = abs(dx) >= max(0, max_x - 1) or dy <= -7
                if not in_shield:
                    continue
                col = "brass_gold" if is_rim else "royal_navy"
                self.fill_box(cx + dx, cy + dy, z0, cx + dx + 1, cy + dy + 1, z0 + 2, col)
        # Raised Windbell emblem on shield face
        bz = z0 + 2 * out_dir if out_dir > 0 else z0 - 1
        self.fill_box(cx - 2, cy - 2, bz, cx + 3, cy + 4, bz + 1, "sunflower_yellow")
        self.fill_box(cx - 4, cy - 4, bz, cx + 5, cy - 2, bz + 1, "bakery_amber")
        self.fill_box(cx - 1, cy + 4, bz, cx + 2, cy + 5, bz + 1, "brass_gold")
        self.fill_box(cx, cy - 5, bz, cx + 1, cy - 4, bz + 1, "brass_gold")

    def stamp_arrow_slit_z(self, cx: int, y0: int, y1: int, wall_z: int, out_dir: int) -> None:
        """Deeply recessed dark arrow slit with splayed dressed stone surround."""
        # Splayed stone frame
        self.fill_box(cx - 3, y0 - 1, wall_z, cx + 4, y1 + 1, wall_z + 1, "paver_light")
        # Carve recessed slit & dark backing
        z_carve0 = min(wall_z, wall_z - 2 * out_dir)
        z_carve1 = max(wall_z, wall_z - 2 * out_dir) + 1
        self.carve_box(cx - 1, y0 + 2, z_carve0, cx + 2, y1 - 2, wall_z + 2)
        self.fill_box(cx - 2, y0 + 1, wall_z - 3 * out_dir, cx + 3, y1 - 1, wall_z - 2 * out_dir, "roast_ink")
        # Crosslet horizontal slit
        ym = (y0 + y1) // 2 + 2
        self.carve_box(cx - 3, ym - 1, z_carve0, cx + 4, ym + 1, wall_z + 2)

    def stamp_arrow_slit_x(self, cz: int, y0: int, y1: int, wall_x: int, out_dir: int) -> None:
        self.fill_box(wall_x, y0 - 1, cz - 3, wall_x + 1, y1 + 1, cz + 4, "paver_light")
        x_carve0 = min(wall_x, wall_x - 2 * out_dir)
        self.carve_box(x_carve0, y0 + 2, cz - 1, wall_x + 2, y1 - 2, cz + 2)
        self.fill_box(wall_x - 3 * out_dir, y0 + 1, cz - 2, wall_x - 2 * out_dir, y1 - 1, cz + 3, "roast_ink")
        ym = (y0 + y1) // 2 + 2
        self.carve_box(x_carve0, ym - 1, cz - 3, wall_x + 2, ym + 1, cz + 4)


# ---------------------------------------------------------------------------
# 1. Tavern & Inn (tavern_inn_vox) — ~7.6m x 5.4m x 5.2m (190 x 135 x 130)
# ---------------------------------------------------------------------------

def build_tavern_inn(palette: PaletteV5) -> tuple[ExpansionVoxelCanvas, dict[str, Any]]:
    w, h, d = 190, 135, 130
    vc = ExpansionVoxelCanvas(w, h, d, palette, seed=1211, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # Left Wing (Main Tavern Hall + 2F Jetted Guest Wing)
    lx0, lx1 = 16, 112   # 96 vox = 3.84m
    lz0, lz1 = 16, 106   # 90 vox = 3.60m
    plinth_h = 16
    gf_h = 54
    wall_top = 87

    vc.fill_stone_box(lx0, 0, lz0, lx1, plinth_h, lz1, ["stone_cool_mid", "sandstone_warm", "paver_mid", "stone_grout_dark"], block_w=7, block_h=4, grout_prob=0.38)
    vc.fill_box(lx0 - 1, plinth_h - 1, lz0 - 1, lx1 + 1, plinth_h + 1, lz1 + 1, "paver_light")
    vc.fill_plaster_box(lx0, plinth_h + 1, lz0, lx1, gf_h, lz1, "plaster_cream", "plaster_warm")

    # 2F Jetted Guest Rooms (+2 vox overhang forward on +Z & -Z)
    jz0, jz1 = lz0 - 2, lz1 + 2  # [14, 108]
    vc.fill_plaster_box(lx0 - 1, gf_h, jz0, lx1 + 1, wall_top, jz1, "plaster_cream", "plaster_warm")
    # Corbel brackets under 2F jetted overhang
    for cx_b in range(lx0 + 4, lx1 - 3, 14):
        vc.fill_box(cx_b, gf_h - 4, lz1, cx_b + 3, gf_h, jz1, "walnut_timber")
        vc.fill_box(cx_b, gf_h - 4, jz0, cx_b + 3, gf_h, lz0, "walnut_timber")

    # Half-timber framing on Left Wing
    for y in (plinth_h + 1, gf_h - 1, gf_h, wall_top - 2, wall_top - 1):
        z_a = lz0 - 1 if y < gf_h else jz0 - 1
        z_b = lz1 + 1 if y < gf_h else jz1 + 1
        vc.fill_box(lx0 - 2, y, z_a, lx1 + 2, y + 1, z_b, "walnut_timber")
    # Vertical corner & bay timber posts
    for vx in (lx0 - 1, lx0 + 30, lx0 + 62, lx1 - 2):
        vc.fill_box(vx, plinth_h, lz0 - 1, vx + 3, gf_h, lz0 + 1, "walnut_timber")
        vc.fill_box(vx, plinth_h, lz1 - 1, vx + 3, gf_h, lz1 + 1, "walnut_timber")
        vc.fill_box(vx - 1 if vx == lx0 - 1 else vx, gf_h, jz0 - 1, vx + 3, wall_top, jz0 + 1, "walnut_timber")
        vc.fill_box(vx - 1 if vx == lx0 - 1 else vx, gf_h, jz1 - 1, vx + 3, wall_top, jz1 + 1, "walnut_timber")
    # Side wall posts & diagonal braces on -X and +X
    for vz in (lz0 + 22, lz0 + 54, lz1 - 14):
        vc.fill_box(lx0 - 2, plinth_h, vz, lx0 + 1, wall_top, vz + 3, "walnut_timber")
        vc.fill_box(lx1 - 1, plinth_h, vz, lx1 + 2, wall_top, vz + 3, "walnut_timber")
    for z_f in (jz0 - 1, jz1):
        vc.draw_line_3d((lx0 + 2, gf_h + 1, z_f), (lx0 + 16, wall_top - 2, z_f), 0.75, "walnut_timber")
        vc.draw_line_3d((lx1 - 3, gf_h + 1, z_f), (lx1 - 17, wall_top - 2, z_f), 0.75, "walnut_timber")

    # Right Wing (Recessed Courtyard Wing)
    rx0, rx1 = 108, 178  # 70 vox = 2.80m
    rz0, rz1 = 18, 76    # 58 vox = 2.32m
    rgf_h = 50
    rwall_top = 81
    vc.fill_stone_box(rx0, 0, rz0, rx1, plinth_h, rz1, ["stone_cool_mid", "sandstone_warm", "paver_mid", "stone_grout_dark"], block_w=7, block_h=4, grout_prob=0.38)
    vc.fill_box(rx0, plinth_h - 1, rz0 - 1, rx1 + 1, plinth_h + 1, rz1 + 1, "paver_light")
    vc.fill_plaster_box(rx0, plinth_h + 1, rz0, rx1, rwall_top, rz1, "plaster_cream", "plaster_warm")
    for y in (plinth_h + 1, rgf_h - 1, rgf_h, rwall_top - 2):
        vc.fill_box(rx0, y, rz0 - 1, rx1 + 1, y + 1, rz1 + 1, "walnut_timber")
    for vx in (rx0 + 22, rx0 + 46, rx1 - 2):
        vc.fill_box(vx, plinth_h, rz0 - 1, vx + 3, rwall_top, rz0 + 1, "walnut_timber")
        vc.fill_box(vx, plinth_h, rz1 - 1, vx + 3, rwall_top, rz1 + 1, "walnut_timber")
    vc.fill_box(rx1 - 1, plinth_h, (rz0 + rz1) // 2 - 1, rx1 + 2, rwall_top, (rz0 + rz1) // 2 + 2, "walnut_timber")
    vc.draw_line_3d((rx1 - 2, rgf_h, rz1), (rx1 - 16, rwall_top - 2, rz1), 0.75, "walnut_timber")
    vc.draw_line_3d((rx1, rgf_h, rz0 + 4), (rx1, rwall_top - 2, rz0 + 18), 0.75, "walnut_timber")

    # Open Wooden 2F Balcony on Left Wing Front (z = 108..123, x = 22..106)
    bal_x0, bal_x1 = 22, 106
    bal_z0, bal_z1 = jz1, 123
    # Floor joists + plank deck at y = 51..54
    for jx in range(bal_x0 + 2, bal_x1, 10):
        vc.fill_box(jx, 50, bal_z0 - 2, jx + 3, 52, bal_z1, "walnut_timber")
    for px in range(bal_x0, bal_x1):
        pcol = "oak_light" if (px % 4 < 2) else "oak_mid"
        vc.fill_box(px, 52, bal_z0, px + 1, 54, bal_z1, pcol)
    # 4 Stout Timber Balcony Posts with stone plinth bases
    for p_x in (bal_x0 + 1, 46, 78, bal_x1 - 4):
        vc.fill_stone_box(p_x - 1, 0, bal_z1 - 4, p_x + 4, 4, bal_z1 + 1, ["paver_mid", "sandstone_warm"], block_w=4, block_h=2)
        vc.fill_box(p_x, 4, bal_z1 - 3, p_x + 3, 52, bal_z1, "walnut_timber")
        # Knee braces at top of posts
        vc.draw_line_3d((p_x + 1.5, 42, bal_z1 - 2), (p_x + 1.5, 51, bal_z0 + 3), 0.75, "walnut_timber")
    # Open Wooden Balustrade along front & sides of balcony (y = 54..67)
    for bx in range(bal_x0, bal_x1, 4):
        vc.fill_box(bx, 54, bal_z1 - 3, bx + 2, 65, bal_z1 - 1, "oak_mid")
    for bz in range(bal_z0, bal_z1 - 2, 4):
        vc.fill_box(bal_x0, 54, bz, bal_x0 + 2, 65, bz + 2, "oak_mid")
        vc.fill_box(bal_x1 - 2, 54, bz, bal_x1, 65, bz + 2, "oak_mid")
    # Corner newel posts + continuous top handrail
    for nx in (bal_x0, bal_x1 - 3):
        vc.fill_box(nx, 54, bal_z1 - 3, nx + 3, 68, bal_z1, "walnut_timber")
    vc.fill_box(bal_x0, 65, bal_z1 - 3, bal_x1, 67, bal_z1, "walnut_timber")
    vc.fill_box(bal_x0, 65, bal_z0, bal_x0 + 3, 67, bal_z1, "walnut_timber")
    vc.fill_box(bal_x1 - 3, 65, bal_z0, bal_x1, 67, bal_z1, "walnut_timber")

    # Roofs: Left Wing Z-ridge + Right Wing X-ridge + Dormer
    vc.build_pitched_roof_x(rx0 - 2, rx1, rz0, rz1, eave_y=rwall_top - 1, ridge_y=114, overhang_x=4, overhang_z=4)
    vc.build_pitched_roof_z(lx0 - 1, lx1 + 1, jz0, jz1, eave_y=wall_top - 1, ridge_y=126, overhang_x=4, overhang_z=4)
    # Dormer on Right Wing roof facing +Z courtyard
    vc.build_dormer_z(142, base_y=84, front_z=72, back_z=52, width=16, wall_h=13, roof_h=8)

    # 1F Grand Arched Tavern Double Door under Balcony Porch + Wooden Steps
    vc.stamp_double_door_z(62, 5, lz1 - 1, +1, width=22, height=42, arched=True, wood_steps=True)
    # 1F Courtyard Entrance Door on Recessed Right Wing + Wooden Steps
    vc.stamp_door_z(134, 4, rz1 - 1, +1, width=16, height=38, arched=True, frame_col="walnut_timber", step=False)
    for s in range(2):
        vc.fill_box(124, 0, rz1 + s * 3, 144, 4 - s * 2, rz1 + 3 + s * 3, "oak_light" if s == 0 else "oak_mid")

    # Warm-lit Glowing Latticed Tavern Windows (1F & 2F)
    vc.stamp_lit_or_dark_window_z(34, 21, lz1 - 1, +1, width=14, height=16, lit=True, shutters=True, flower_box=False)
    vc.stamp_lit_or_dark_window_z(92, 21, lz1 - 1, +1, width=12, height=16, lit=True, shutters=True, flower_box=False)
    # 2F Balcony French Door + Guest Room Windows
    vc.stamp_lit_or_dark_window_z(62, 56, jz1 - 1, +1, width=14, height=22, lit=True, shutters=False, flower_box=False)
    vc.stamp_lit_or_dark_window_z(34, 60, jz1 - 1, +1, width=12, height=14, lit=True, shutters=True, flower_box=True)
    vc.stamp_lit_or_dark_window_z(90, 60, jz1 - 1, +1, width=12, height=14, lit=True, shutters=True, flower_box=True)
    # Front Gable Loft Window
    vc.stamp_lit_or_dark_window_z(64, 96, jz1 - 1, +1, width=10, height=12, lit=True, shutters=False, flower_box=False)
    # Right Wing Courtyard Windows (1F lit + 2F flower boxes)
    vc.stamp_lit_or_dark_window_z(160, 20, rz1 - 1, +1, width=14, height=15, lit=True, shutters=True, flower_box=False)
    vc.stamp_lit_or_dark_window_z(152, 56, rz1 - 1, +1, width=14, height=14, lit=True, shutters=True, flower_box=True)
    # Left (-X) & Right (+X) Side Wall Windows
    vc.stamp_lit_or_dark_window_x(34, 21, lx0, -1, width=12, height=15, lit=True, shutters=True)
    vc.stamp_lit_or_dark_window_x(78, 21, lx0, -1, width=12, height=15, lit=True, shutters=True)
    vc.stamp_lit_or_dark_window_x(34, 60, lx0 - 1, -1, width=12, height=13, lit=True, shutters=True)
    vc.stamp_lit_or_dark_window_x(78, 60, lx0 - 1, -1, width=12, height=13, lit=True, shutters=True)
    vc.stamp_lit_or_dark_window_x(46, 20, rx1 - 1, +1, width=12, height=14, lit=True, shutters=True)
    vc.stamp_lit_or_dark_window_x(46, 56, rx1 - 1, +1, width=12, height=13, lit=True, shutters=True)

    # Cantilevered Wrought-Iron & Foaming Tankard Hanging Sign (+Z protruding past balcony!)
    sx = 104
    # Iron wall bracket + diagonal scroll arm protruding out to z = 128
    vc.fill_box(sx - 1, 56, bal_z1 - 2, sx + 2, 70, bal_z1, "slate_charcoal")
    vc.fill_box(sx - 1, 68, bal_z1, sx + 2, 71, 129, "slate_charcoal")
    vc.fill_box(sx - 1, 70, 126, sx + 2, 72, 128, "brass_gold")
    vc.draw_line_3d((sx, 57, bal_z1), (sx, 68, 120), 0.7, "slate_charcoal")
    # Hanging iron chains
    vc.fill_box(sx, 59, 114, sx + 1, 68, 116, "steel_dark")
    vc.fill_box(sx, 59, 125, sx + 1, 68, 127, "steel_dark")
    # Framed signboard (x=99..110, y=42..59, z=112..128)
    vc.fill_box(sx - 2, 41, 112, sx + 3, 60, 129, "walnut_timber")
    vc.fill_box(sx - 1, 43, 114, sx + 2, 58, 127, "plaster_warm")
    # Sculpted 3D Foaming Oak-and-Brass Beer Tankard on sign faces (+X and -X)
    for s_off in (-2, 2):
        # Oak mug body
        vc.fill_box(sx + s_off, 45, 117, sx + s_off + 1, 54, 124, "oak_mid")
        # Brass barrel bands
        vc.fill_box(sx + s_off, 46, 117, sx + s_off + 1, 47, 124, "brass_gold")
        vc.fill_box(sx + s_off, 52, 117, sx + s_off + 1, 53, 124, "brass_gold")
        # Mug C-handle
        vc.fill_box(sx + s_off, 47, 115, sx + s_off + 1, 52, 117, "oak_light")
        # Frothy cream foam crown
        vc.fill_box(sx + s_off, 54, 116, sx + s_off + 1, 57, 125, "plaster_cream")
        vc.fill_box(sx + s_off, 53, 122, sx + s_off + 1, 55, 124, "plaster_cream")

    # Courtyard Oak Kegs & Stone Planter flanking right wing edge (also fills out target footprint cleanly)
    vc.fill_stone_box(164, 0, rz1, 184, 7, rz1 + 10, ["paver_mid", "sandstone_warm"], block_w=5, block_h=3)
    vc.fill_sphere_blob(174, 10, rz1 + 5, 7.5, 4.0, 4.0, ["leaf_forest", "meadow_mid", "meadow_light"], noise_amp=0.18)
    vc.fill_box(170, 12, rz1 + 4, 172, 14, rz1 + 6, "flower_pink")
    vc.fill_box(177, 12, rz1 + 6, 179, 14, rz1 + 8, "sunflower_yellow")
    # Oak beer keg beside tavern porch
    for ky in range(0, 18):
        bulge = 1.2 * math.sin((ky / 17.0) * math.pi)
        kr = 5.0 + bulge
        for dx in range(-6, 7):
            for dz in range(-6, 7):
                if dx * dx + dz * dz <= kr * kr:
                    col = "slate_charcoal" if ky in (4, 13) and (dx * dx + dz * dz >= (kr - 1.0) ** 2) else "oak_mid"
                    vc.fill_box(116 + dx, ky, rz1 + 7 + dz, 117 + dx, ky + 1, rz1 + 8 + dz, col)

    # Tall Coarse Masonry Chimney on Left Exterior (rising to y = 135 = 5.40m)
    chimney_top_pos = vc.build_chimney(2, 48, 16, 62, top_y=135, base_y=0)

    colliders = [
        vc.box_to_collider("tavern_left_wing", lx0, 0, lz0, lx1, wall_top, lz1, "solid"),
        vc.box_to_collider("tavern_right_wing", rx0, 0, rz0, rx1, rwall_top, rz1, "solid"),
        vc.box_to_collider("tavern_porch_left", bal_x0, 0, lz1, 50, 54, bal_z1, "solid"),
        vc.box_to_collider("tavern_porch_right", 76, 0, lz1, bal_x1, 54, bal_z1, "solid"),
        vc.box_to_collider("tavern_chimney", 2, 0, 48, 16, 135, 62, "solid"),
    ]
    return vc, {
        "hub_local_pos": None,
        "chimney_top_pos": chimney_top_pos,
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# 2. Blacksmith Forge (blacksmith_forge_vox) — ~6.4m x 4.6m x 4.8m (160 x 115 x 120)
# ---------------------------------------------------------------------------

def build_blacksmith_forge(palette: PaletteV5) -> tuple[ExpansionVoxelCanvas, dict[str, Any]]:
    w, h, d = 160, 115, 120
    vc = ExpansionVoxelCanvas(w, h, d, palette, seed=1212, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # Main Heavy Stone Workshop House (Left-Back)
    mx0, mx1 = 14, 96   # 82 vox = 3.28m
    mz0, mz1 = 14, 78   # 64 vox = 2.56m
    stone_top = 54
    eave_y = 66
    ridge_y = 98

    # Thick staggered ashlar stone walls up to stone_top
    vc.fill_stone_box(mx0, 0, mz0, mx1, stone_top, mz1, ["stone_cool_mid", "paver_mid", "sandstone_warm", "stone_grout_dark"], block_w=7, block_h=4, grout_prob=0.38)
    vc.fill_box(mx0 - 1, 0, mz0 - 1, mx1 + 1, 10, mz1 + 1, "stone_cool_mid")
    vc.fill_box(mx0 - 1, 9, mz0 - 1, mx1 + 1, 11, mz1 + 1, "paver_light")
    # Dressed stone corner quoins on front corners
    for qy in range(12, stone_top, 6):
        if (qy // 6) % 2 == 0:
            vc.fill_box(mx0 - 1, qy, mz1 - 3, mx0 + 3, qy + 4, mz1 + 1, "paver_light")
            vc.fill_box(mx1 - 3, qy, mz1 - 3, mx1 + 1, qy + 4, mz1 + 1, "paver_light")

    # Upper half-timbered loft band (y = 54..66) + pitched terracotta roof along X
    vc.fill_plaster_box(mx0, stone_top, mz0, mx1, eave_y, mz1, "plaster_warm", "plaster_cream")
    vc.fill_box(mx0 - 1, stone_top, mz0 - 1, mx1 + 1, stone_top + 2, mz1 + 1, "walnut_timber")
    vc.fill_box(mx0 - 1, eave_y - 2, mz0 - 1, mx1 + 1, eave_y, mz1 + 1, "walnut_timber")
    for vx in (mx0 - 1, 54, mx1 - 2):
        vc.fill_box(vx, stone_top, mz1 - 1, vx + 3, eave_y, mz1 + 1, "walnut_timber")
        vc.fill_box(vx, stone_top, mz0 - 1, vx + 3, eave_y, mz0 + 1, "walnut_timber")
    vc.build_pitched_roof_x(mx0, mx1, mz0, mz1, eave_y=eave_y - 1, ridge_y=ridge_y, overhang_x=4, overhang_z=4, gable_plaster="plaster_warm")

    # Heavy studded oak shop door + front workshop window
    vc.stamp_door_z(46, 3, mz1 - 1, +1, width=18, height=38, arched=True, frame_col="walnut_timber", step=True)
    vc.stamp_lit_or_dark_window_z(76, 22, mz1 - 1, +1, width=12, height=14, lit=True, shutters=True)
    vc.stamp_lit_or_dark_window_z(55, 56, mz1 - 1, +1, width=10, height=8, lit=False, shutters=False)

    # Flat -X Stone Wall Waterwheel Mount Pier & Axle Spindle (at x = 14, z = 46, y = 26 -> 1.04m)
    wheel_cz = 46
    wheel_cy = 26
    # Stone bearing plinth pad on flat -X wall
    vc.fill_stone_box(mx0 - 3, 0, wheel_cz - 6, mx0 + 1, wheel_cy + 5, wheel_cz + 6, ["paver_mid", "stone_cool_mid"], block_w=4, block_h=3)
    vc.fill_box(mx0 - 4, wheel_cy - 4, wheel_cz - 4, mx0, wheel_cy + 4, wheel_cz + 4, "slate_charcoal")
    # Iron axle shaft protruding out to vx = 5.0 (-3.00m local, 0.36m from wall face)
    vc.fill_box(6, wheel_cy - 2, wheel_cz - 2, mx0 - 1, wheel_cy + 2, wheel_cz + 2, "steel_dark")
    vc.fill_box(5, wheel_cy - 1, wheel_cz - 1, 7, wheel_cy + 1, wheel_cz + 1, "slate_charcoal")
    wheel_mount_pos = vc.to_meters(5.0, float(wheel_cy), float(wheel_cz))

    # Open Timber-Post Lean-To Forge Shed (Right Side x=96..152, z=20..108 + Front Covered Eave)
    sh_x0, sh_x1 = 96, 152
    sh_z0, sh_z1 = 20, 108
    # Stone workshop floor slab under forge shed (y = 0..2)
    vc.fill_stone_box(sh_x0, 0, sh_z0, sh_x1, 2, sh_z1, ["stone_cool_mid", "stone_grout_dark", "paver_mid"], block_w=6, block_h=2, grout_prob=0.3)

    # Timber shed columns resting on stone pads
    post_spots = [(147, 22), (147, 62), (147, 102), (100, 102), (24, 100), (64, 100)]
    for px, pz in post_spots:
        top_p = 57 if px >= 140 else 50
        vc.fill_stone_box(px - 1, 0, pz - 1, px + 4, 4, pz + 4, ["paver_mid", "sandstone_warm"], block_w=4, block_h=2)
        vc.fill_box(px, 4, pz, px + 3, top_p, pz + 3, "walnut_timber")
    # Timber eaves beams + knee braces
    vc.fill_box(147, 55, sh_z0, 150, 59, sh_z1, "walnut_timber")
    vc.fill_box(24, 48, 100, 150, 52, 103, "walnut_timber")
    for pz in (24, 62, 100):
        vc.draw_line_3d((148, 44, pz + 1.5), (148, 56, pz + (8 if pz < 60 else -8)), 0.75, "walnut_timber")

    # Sloped terracotta shed roof on Right Forge Workshop (x = 94..155, z = 18..110)
    for x in range(94, 156):
        t = (x - 94) / 61.0
        ry = int(round(78 - t * 21.0))
        for z in range(18, 111):
            rib = (z % 4 == 0)
            is_edge = (z <= 19) or (z >= 109) or (x >= 154)
            col = "walnut_timber" if is_edge else ("terracotta_bright" if (x + z) % 5 == 0 or rib else ("terracotta_dark" if (x // 3) % 3 == 0 else "terracotta_mid"))
            vc.fill_box(x, ry - 1, z, x + 1, ry + (2 if rib else 1), z + 1, col)
    # Front Porch Sloped Canopy (x = 20..96, z = 78..106)
    for z in range(78, 107):
        t = (z - 78) / 28.0
        ry = int(round(59 - t * 9.0))
        for x in range(20, 96):
            rib = (x % 4 == 0)
            is_edge = (x <= 21) or (z >= 105)
            col = "walnut_timber" if is_edge else ("terracotta_bright" if (x + z) % 5 == 0 or rib else "terracotta_mid")
            vc.fill_box(x, ry - 1, z, x + 1, ry + (2 if rib else 1), z + 1, col)

    # 1) Masonry Red-Coal Forge Hearth + Hood + Tall Chimney (x=96..122, z=22..50)
    fx0, fx1 = 96, 122
    fz0, fz1 = 22, 50
    vc.fill_stone_box(fx0, 2, fz0, fx1, 20, fz1, ["stone_cool_mid", "paver_mid", "stone_grout_dark"], block_w=5, block_h=3, grout_prob=0.45)
    # Side hearth piers & arched hood (leaving +X/+Z front open so glowing embers shine brightly!)
    vc.fill_stone_box(fx0, 20, fz0, fx0 + 6, 42, fz1 - 4, ["stone_cool_mid", "stone_grout_dark"], block_w=4, block_h=3)
    vc.fill_stone_box(fx1 - 6, 20, fz0, fx1 - 1, 42, fz0 + 8, ["stone_cool_mid", "stone_grout_dark"], block_w=4, block_h=3)
    vc.fill_stone_box(fx0, 20, fz0, fx1 - 1, 42, fz0 + 5, ["stone_cool_mid", "stone_grout_dark"], block_w=4, block_h=3)
    # Tapered stone hood (y = 40..62)
    for dy in range(0, 22):
        shrink = min(5, dy // 4)
        vc.fill_stone_box(fx0 + shrink // 2, 40 + dy, fz0 + shrink // 2, fx1 - shrink - 2, 41 + dy, fz1 - shrink - 4, ["stone_cool_mid", "paver_mid"], block_w=4, block_h=3)
    # Recessed firebox bed + protruding stone hearth tray filled with glowing embers
    vc.carve_box(fx0 + 5, 20, fz0 + 5, fx1 + 1, 39, fz1 + 1)
    vc.fill_box(fx0 + 5, 19, fz0 + 5, fx1 - 1, 21, fz1 - 1, "roast_ink")
    vc.fill_box(fx0 + 4, 19, fz1 - 2, fx1, 21, fz1, "paver_mid")
    vc.fill_box(fx1 - 2, 19, fz0 + 6, fx1, 21, fz1, "paver_mid")
    for gx in range(fx0 + 6, fx1 - 2):
        for gz in range(fz0 + 6, fz1 - 2):
            dist_c = math.hypot(gx - (fx0 + 13), gz - (fz0 + 16))
            if dist_c <= 3.0:
                vc.fill_box(gx, 21, gz, gx + 1, 26, gz + 1, "sunflower_yellow")
            elif dist_c <= 5.2:
                vc.fill_box(gx, 21, gz, gx + 1, 24, gz + 1, "bakery_amber" if (gx + gz) % 2 == 0 else "terracotta_bright")
            elif dist_c <= 7.5:
                vc.fill_box(gx, 21, gz, gx + 1, 23, gz + 1, "terracotta_bright" if (gx + gz) % 2 == 0 else "crimson_ribbon")
    forge_fire_pos = vc.to_meters(float(fx0 + 13), 25.0, float(fz0 + 16))

    # Tall Coarse Stone Chimney rising straight out of forge hood to y = 115 (4.60m)
    chimney_top_pos = vc.build_chimney(fx0 + 2, fz0 + 1, fx0 + 15, fz0 + 14, top_y=115, base_y=60)

    # Bellows beside hearth (x=124..132, z=24..34)
    vc.fill_box(124, 2, 26, 131, 16, 33, "walnut_timber")
    vc.fill_box(123, 16, 25, 132, 23, 34, "chestnut_dark")
    vc.fill_box(120, 18, 28, 124, 21, 31, "steel_dark")

    # 2) Black Iron Anvil on Heavy Oak Tree Stump (x=122..135, z=60..73)
    ax, az = 128, 66
    for dy in range(2, 15):
        for dx in range(-5, 6):
            for dz in range(-5, 6):
                if dx * dx + dz * dz <= 22:
                    vc.fill_box(ax + dx, dy, az + dz, ax + dx + 1, dy + 1, az + dz + 1, "walnut_timber" if (dx + dy) % 3 == 0 else "oak_mid")
    # Iron anvil base, waist, face, and pointed horn
    vc.fill_box(ax - 4, 15, az - 4, ax + 4, 17, az + 4, "roast_ink")
    vc.fill_box(ax - 2, 17, az - 2, ax + 2, 21, az + 2, "slate_charcoal")
    vc.fill_box(ax - 5, 21, az - 3, ax + 4, 24, az + 3, "slate_charcoal")
    vc.fill_box(ax - 5, 24, az - 3, ax + 4, 25, az + 3, "steel_dark")
    # Pointed horn toward +X
    vc.fill_box(ax + 4, 22, az - 2, ax + 7, 24, az + 2, "slate_charcoal")
    vc.fill_box(ax + 7, 23, az - 1, ax + 10, 24, az + 1, "steel_mid")
    # Blacksmith hammer resting on anvil
    vc.fill_box(ax - 2, 25, az - 1, ax + 2, 26, az + 1, "oak_light")
    vc.fill_box(ax - 3, 25, az - 2, ax - 1, 27, az + 2, "steel_dark")

    # 3) Teal/Cyan Quench Water Trough (x=132..145, z=38..54)
    tx0, tx1, tz0, tz1 = 132, 145, 38, 54
    vc.fill_stone_box(tx0, 2, tz0, tx1, 14, tz1, ["stone_cool_mid", "paver_mid"], block_w=4, block_h=3)
    vc.fill_box(tx0, 12, tz0, tx1, 14, tz1, "walnut_timber")
    vc.carve_box(tx0 + 2, 10, tz0 + 2, tx1 - 2, 15, tz1 - 2)
    vc.fill_box(tx0 + 2, 8, tz0 + 2, tx1 - 2, 11, tz1 - 2, "slime_teal_dark")
    vc.fill_box(tx0 + 2, 11, tz0 + 2, tx1 - 2, 13, tz1 - 2, "slime_teal")
    vc.fill_box(tx0 + 3, 12, tz0 + 3, tx1 - 3, 13, tz1 - 3, "wind_cyan_bright")

    # 4) Weapon Display Rack (x=114..142, z=84..96) with Voxel Iron Swords & Green-Gold Round Shields
    rx_a, rx_b = 114, 142
    rz_c = 89
    for px in (rx_a, rx_b - 2):
        vc.draw_line_3d((px + 1, 2, rz_c - 5), (px + 1, 32, rz_c), 1.0, "walnut_timber")
        vc.draw_line_3d((px + 1, 2, rz_c + 5), (px + 1, 32, rz_c), 1.0, "walnut_timber")
    vc.fill_box(rx_a - 1, 28, rz_c - 1, rx_b + 1, 31, rz_c + 1, "oak_mid")
    vc.fill_box(rx_a, 10, rz_c - 2, rx_b, 12, rz_c + 2, "oak_mid")
    # 2 Iron Broadswords leaning on left half of rack
    for sw_x in (119, 125):
        vc.fill_box(sw_x, 11, rz_c + 2, sw_x + 2, 26, rz_c + 3, "silver_steel_hi")
        vc.fill_box(sw_x, 11, rz_c + 1, sw_x + 2, 26, rz_c + 2, "steel_mid")
        vc.fill_box(sw_x - 2, 26, rz_c + 1, sw_x + 4, 28, rz_c + 3, "brass_gold")
        vc.fill_box(sw_x, 28, rz_c + 1, sw_x + 2, 32, rz_c + 3, "walnut_timber")
        vc.fill_box(sw_x, 32, rz_c + 1, sw_x + 2, 34, rz_c + 3, "brass_gold")
    # Green-and-gold round shields hung on right half of rack
    for sh_cx, sh_cy in ((135, 22),):
        for dx in range(-5, 6):
            for dy in range(-5, 6):
                dist = math.hypot(dx, dy)
                if dist <= 5.2:
                    scol = "brass_gold" if (dist >= 4.0 or dist <= 1.5) else ("morris_coat_green" if (dx + dy) % 2 == 0 else "leaf_forest")
                    vc.fill_box(sh_cx + dx, sh_cy + dy, rz_c + 2, sh_cx + dx + 1, sh_cy + dy + 1, rz_c + 4, scol)
                    if dist <= 1.5:
                        vc.fill_box(sh_cx + dx, sh_cy + dy, rz_c + 4, sh_cx + dx + 1, sh_cy + dy + 1, rz_c + 5, "sunflower_yellow")

    colliders = [
        vc.box_to_collider("blacksmith_stone_house", mx0, 0, mz0, mx1, eave_y, mz1, "solid"),
        vc.box_to_collider("blacksmith_forge_hearth", fx0, 0, fz0, fx1, 62, fz1, "solid"),
        vc.box_to_collider("blacksmith_anvil_trough", 123, 0, 26, 146, 26, 74, "solid"),
        vc.box_to_collider("blacksmith_weapon_rack", rx_a - 1, 0, rz_c - 5, rx_b + 1, 34, rz_c + 5, "solid"),
        vc.box_to_collider("blacksmith_shed_posts_east", 146, 0, 20, 151, 57, 108, "solid"),
    ]
    return vc, {
        "hub_local_pos": None,
        "chimney_top_pos": chimney_top_pos,
        "forge_fire_pos": forge_fire_pos,
        "wheel_mount_pos": wheel_mount_pos,
        "wheel_mount_normal": [-1.0, 0.0, 0.0],
        "wheel_mount_axis": "x",
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# 3. Mayor Manor (mayor_manor_vox) — ~7.4m x 5.8m x 4.8m (185 x 145 x 120)
# ---------------------------------------------------------------------------

def build_mayor_manor(palette: PaletteV5) -> tuple[ExpansionVoxelCanvas, dict[str, Any]]:
    w, h, d = 185, 145, 120
    vc = ExpansionVoxelCanvas(w, h, d, palette, seed=1213, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # Main Symmetrical Wings (x=10..175, z=20..88)
    wx0, wx1 = 10, 175    # 165 vox = 6.60m
    wz0, wz1 = 20, 88     # 68 vox = 2.72m
    plinth_h = 16
    gf_h = 50
    wall_top = 84
    cx = w // 2  # 92

    vc.fill_stone_box(wx0, 0, wz0, wx1, plinth_h, wz1, ["paver_mid", "sandstone_warm", "stone_cool_mid", "paver_light"], block_w=7, block_h=4, grout_prob=0.35)
    vc.fill_box(wx0 - 1, plinth_h - 1, wz0 - 1, wx1 + 1, plinth_h + 1, wz1 + 1, "paver_light")
    vc.fill_plaster_box(wx0, plinth_h + 1, wz0, wx1, wall_top, wz1, "plaster_cream", "plaster_warm")

    # Noble Half-Timber & Dressed Stone Corner Quoins
    for y in (plinth_h + 1, gf_h - 1, gf_h, wall_top - 2, wall_top - 1):
        vc.fill_box(wx0 - 1, y, wz0 - 1, wx1 + 1, y + 1, wz1 + 1, "walnut_timber" if y != gf_h - 1 else "oak_mid")
    for vx in (wx0 - 1, 38, 65, 118, 145, wx1 - 2):
        vc.fill_box(vx, plinth_h, wz0 - 1, vx + 3, wall_top, wz0 + 1, "walnut_timber")
        vc.fill_box(vx, plinth_h, wz1 - 1, vx + 3, wall_top, wz1 + 1, "walnut_timber")
    # Corner stone quoins on ground floor
    for qy in range(18, gf_h, 6):
        if (qy // 6) % 2 == 0:
            vc.fill_box(wx0 - 1, qy, wz1 - 3, wx0 + 3, qy + 4, wz1 + 1, "paver_light")
            vc.fill_box(wx1 - 3, qy, wz1 - 3, wx1 + 1, qy + 4, wz1 + 1, "paver_light")
    # Side wall posts & diagonal braces
    vc.fill_box(wx0 - 1, plinth_h, (wz0 + wz1) // 2 - 1, wx0 + 1, wall_top, (wz0 + wz1) // 2 + 2, "walnut_timber")
    vc.fill_box(wx1 - 1, plinth_h, (wz0 + wz1) // 2 - 1, wx1 + 1, wall_top, (wz0 + wz1) // 2 + 2, "walnut_timber")
    for z_f in (wz0 - 1, wz1):
        vc.draw_line_3d((wx0 + 2, gf_h, z_f), (wx0 + 14, wall_top - 2, z_f), 0.7, "walnut_timber")
        vc.draw_line_3d((wx1 - 3, gf_h, z_f), (wx1 - 15, wall_top - 2, z_f), 0.7, "walnut_timber")

    # Main Wings Terracotta Pitched Roof along X + 2 Symmetrical Front Dormers
    vc.build_pitched_roof_x(wx0, wx1, wz0, wz1, eave_y=wall_top - 1, ridge_y=114, overhang_x=4, overhang_z=4)
    vc.build_dormer_z(40, base_y=86, front_z=86, back_z=66, width=16, wall_h=13, roof_h=8)
    vc.build_dormer_z(145, base_y=86, front_z=86, back_z=66, width=16, wall_h=13, roof_h=8)

    # Central 2.5-Story Projecting Gable Portico (x = 67..118, z = 18..108)
    px0, px1 = 67, 118   # 51 vox = 2.04m
    pz0, pz1 = 18, 94    # recessed portico wall at z = 94, projecting pillars/balcony out to z = 112
    vc.fill_stone_box(px0, 0, pz0, px1, plinth_h, pz1, ["paver_mid", "sandstone_warm", "paver_light"], block_w=7, block_h=4)
    vc.fill_plaster_box(px0, plinth_h, pz0, px1, 88, pz1, "plaster_cream", "plaster_warm")
    for y in (plinth_h, gf_h, 86, 87):
        vc.fill_box(px0 - 1, y, pz0 - 1, px1 + 1, y + 1, pz1 + 1, "walnut_timber")
    vc.fill_box(px0 - 1, plinth_h, pz1 - 1, px0 + 2, 88, pz1 + 1, "walnut_timber")
    vc.fill_box(px1 - 2, plinth_h, pz1 - 1, px1 + 1, 88, pz1 + 1, "walnut_timber")

    # Portico Triangular Gable Pitched Roof along Z
    vc.build_pitched_roof_z(px0, px1, pz0, pz1 + 6, eave_y=87, ridge_y=120, overhang_x=4, overhang_z=4)
    # Windbell crest emblem in front gable peak
    vc.stamp_windbell_shield_z(cx, 99, pz1 + 5, +1)

    # Grand Tall Arched Oak Double Door + Wide Stone Steps + Twin Warm Stone Portico Columns
    vc.stamp_double_door_z(cx, 5, pz1 - 1, +1, width=22, height=42, arched=True, stone_steps=True)
    # Wide stone portico landing + twin warm stone pillars (x=71..77 and x=108..114, z=102..108)
    vc.fill_stone_box(px0, 0, pz1, px1, 5, 112, ["paver_mid", "paver_light"], block_w=6, block_h=3)
    vc.fill_box(px0 - 2, 0, 112, px1 + 2, 3, 115, "paver_light")
    vc.fill_box(px0 - 3, 0, 115, px1 + 3, 1, 118, "sandstone_warm")
    for col_x0 in (70, 109):
        vc.fill_box(col_x0 - 1, 5, 101, col_x0 + 7, 9, 109, "paver_light")
        vc.fill_stone_box(col_x0, 9, 102, col_x0 + 6, 46, 108, ["paver_light", "sandstone_warm", "paver_mid"], block_w=4, block_h=4, grout_prob=0.25)
        vc.fill_box(col_x0 - 1, 46, 101, col_x0 + 7, 50, 109, "paver_light")

    # 2F Curved Semicircular Balcony over Portico (centered at cx=92.5, z_base=94, radius=20 -> reaches z=114)
    bal_r = 19.5
    bal_cz = 94.0
    for vx in range(px0 - 2, px1 + 3):
        for vz in range(94, 115):
            dist = math.hypot(vx + 0.5 - cx, vz + 0.5 - bal_cz)
            if dist <= bal_r + 1.0:
                vc.fill_box(vx, 49, vz, vx + 1, 52, vz + 1, "paver_light" if dist > bal_r - 1.5 else "paver_mid")
                if dist >= bal_r - 2.0 and dist <= bal_r + 0.5:
                    ang = math.atan2(vz + 0.5 - bal_cz, vx + 0.5 - cx)
                    is_baluster = (int(round(ang * 14.0)) % 2 == 0)
                    if is_baluster:
                        vc.fill_box(vx, 52, vz, vx + 1, 61, vz + 1, "paver_light")
                    vc.fill_box(vx, 61, vz, vx + 1, 63, vz + 1, "sandstone_warm")
                    vc.fill_box(vx, 63, vz, vx + 1, 64, vz + 1, "brass_gold")
    # 2F Tall Balcony French Window (lit warmly)
    vc.stamp_lit_or_dark_window_z(cx, 54, pz1 - 1, +1, width=16, height=24, lit=True, shutters=False, flower_box=False)

    # Symmetrical Two Tiers of Recessed Louvered Windows + Flower Boxes on Left & Right Wings
    for wx_c in (25, 51, 134, 160):
        vc.stamp_lit_or_dark_window_z(wx_c, 22, wz1 - 1, +1, width=12, height=16, lit=False, shutters=True, flower_box=True)
        vc.stamp_lit_or_dark_window_z(wx_c, 56, wz1 - 1, +1, width=12, height=15, lit=True, shutters=True, flower_box=True)
    # Side windows (-X and +X)
    vc.stamp_lit_or_dark_window_x(54, 22, wx0, -1, width=12, height=16, lit=False, shutters=True)
    vc.stamp_lit_or_dark_window_x(54, 56, wx0, -1, width=12, height=15, lit=False, shutters=True)
    vc.stamp_lit_or_dark_window_x(54, 22, wx1 - 1, +1, width=12, height=16, lit=False, shutters=True)
    vc.stamp_lit_or_dark_window_x(54, 56, wx1 - 1, +1, width=12, height=15, lit=False, shutters=True)

    # Central Roof Ornate Bell Cupola (x = 80..105, z = 42..67, y = 108..145 = 5.80m!)
    bx0, bx1 = 80, 105
    bz0, bz1 = 42, 67
    # Base plinth emerging cleanly from roof intersection
    vc.fill_stone_box(bx0, 108, bz0, bx1, 117, bz1, ["paver_mid", "paver_light"], block_w=5, block_h=3)
    vc.fill_box(bx0 - 1, 116, bz0 - 1, bx1 + 1, 118, bz1 + 1, "paver_light")
    # 4 corner belfry piers (open arches on all 4 sides!)
    for px in (bx0 + 1, bx1 - 5):
        for pz in (bz0 + 1, bz1 - 5):
            vc.fill_box(px, 118, pz, px + 4, 134, pz + 4, "walnut_timber" if (px == bx0 + 1 and pz == bz0 + 1) else "oak_mid")
    # Solid belfry top frieze & floor
    vc.fill_box(bx0 + 1, 118, bz0 + 1, bx1 - 1, 119, bz1 - 1, "walnut_timber")
    vc.fill_box(bx0, 132, bz0, bx1, 135, bz1, "walnut_timber")
    # Sculpted Brass-Gold Windbell hanging inside open belfry!
    bell_cx, bell_cz = (bx0 + bx1) // 2, (bz0 + bz1) // 2
    vc.fill_box(bell_cx - 1, 129, bell_cz - 1, bell_cx + 1, 133, bell_cz + 1, "walnut_timber")
    vc.fill_box(bell_cx - 2, 125, bell_cz - 2, bell_cx + 3, 130, bell_cz + 3, "brass_gold")
    vc.fill_box(bell_cx - 3, 122, bell_cz - 3, bell_cx + 4, 126, bell_cz + 4, "bakery_amber")
    vc.fill_box(bell_cx, 120, bell_cz, bell_cx + 1, 122, bell_cz + 1, "sunflower_yellow")
    # Steep 4-slope hipped rooflet + golden Windbell finial spire to y = 145
    vc.build_hipped_roof(bx0, bx1, bz0, bz1, eave_y=134, ridge_y=142, overhang=3)
    vc.fill_box(bell_cx - 1, 141, bell_cz - 1, bell_cx + 2, 143, bell_cz + 2, "brass_gold")
    vc.fill_box(bell_cx, 143, bell_cz, bell_cx + 1, 145, bell_cz + 1, "sunflower_yellow")

    # Tall Masonry Chimney on Rear-Left Wing (rising to y = 132)
    chimney_top_pos = vc.build_chimney(22, 10, 34, 22, top_y=132, base_y=0)

    colliders = [
        vc.box_to_collider("manor_wings_body", wx0, 0, wz0, wx1, wall_top, wz1, "solid"),
        vc.box_to_collider("manor_front_portico", px0, 0, pz1, px1, 88, 114, "solid"),
        vc.box_to_collider("manor_chimney", 22, 0, 10, 34, 132, 22, "solid"),
    ]
    return vc, {
        "hub_local_pos": None,
        "chimney_top_pos": chimney_top_pos,
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# 4. Herbalist Shop (herbalist_shop_vox) — ~4.4m x 4.2m x 3.4m (110 x 105 x 85)
# ---------------------------------------------------------------------------

def build_herbalist_shop(palette: PaletteV5) -> tuple[ExpansionVoxelCanvas, dict[str, Any]]:
    w, h, d = 110, 105, 85
    vc = ExpansionVoxelCanvas(w, h, d, palette, seed=1214, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    bx0, bx1 = 10, 102   # 92 vox = 3.68m
    bz0, bz1 = 10, 68    # 58 vox = 2.32m
    plinth_h = 10
    gf_h = 50
    wall_top = 75
    ridge_y = 101

    # Stone plinth + cream plaster + proud half-timber framing (commercial twin of bakery_vox!)
    vc.fill_stone_box(bx0, 0, bz0, bx1, plinth_h, bz1, ["stone_cool_mid", "sandstone_warm", "paver_mid"], block_w=6, block_h=4, grout_prob=0.35)
    vc.fill_box(bx0 - 1, plinth_h - 1, bz0 - 1, bx1 + 1, plinth_h + 1, bz1 + 1, "paver_light")
    vc.fill_plaster_box(bx0, plinth_h + 1, bz0, bx1, wall_top, bz1, "plaster_cream", "plaster_warm")

    for y in (plinth_h + 1, gf_h - 2, gf_h - 1, wall_top - 2, wall_top - 1):
        vc.fill_box(bx0 - 1, y, bz0 - 1, bx1 + 1, y + 1, bz1 + 1, "walnut_timber" if y != gf_h - 2 else "oak_mid")
    for cz_p in (bz0 - 1, bz1 - 2):
        vc.fill_box(bx0 - 1, plinth_h, cz_p, bx0 + 2, wall_top, cz_p + 3, "walnut_timber")
        vc.fill_box(bx1 - 2, plinth_h, cz_p, bx1 + 1, wall_top, cz_p + 3, "walnut_timber")
    mid_post_x = 71
    vc.fill_box(mid_post_x - 1, plinth_h, bz0 - 1, mid_post_x + 2, wall_top, bz0 + 1, "walnut_timber")
    vc.fill_box(mid_post_x - 1, plinth_h, bz1 - 1, mid_post_x + 2, wall_top, bz1 + 1, "walnut_timber")
    mid_side_z = (bz0 + bz1) // 2
    vc.fill_box(bx0 - 1, plinth_h, mid_side_z - 1, bx0 + 1, wall_top, mid_side_z + 2, "walnut_timber")
    vc.fill_box(bx1 - 1, plinth_h, mid_side_z - 1, bx1 + 1, wall_top, mid_side_z + 2, "walnut_timber")
    for z_f in (bz0 - 1, bz1):
        vc.draw_line_3d((bx0 + 1, gf_h, z_f), (bx0 + 11, wall_top - 2, z_f), 0.7, "walnut_timber")
        vc.draw_line_3d((bx1 - 2, gf_h, z_f), (bx1 - 12, wall_top - 2, z_f), 0.7, "walnut_timber")

    # Left-Front Herbalist Display Window & Wooden Counter Stall (x=15..68)
    shop_x0, shop_x1 = 15, 68
    vc.carve_box(shop_x0, 2, bz1 - 11, shop_x1, 40, bz1 + 1)
    vc.fill_box(shop_x0 - 1, 2, bz1 - 13, shop_x1 + 1, 41, bz1 - 11, "umber_shadow")
    vc.fill_box(shop_x0, 2, bz1 - 11, shop_x0 + 2, 40, bz1, "walnut_timber")
    vc.fill_box(shop_x1 - 2, 2, bz1 - 11, shop_x1, 40, bz1, "walnut_timber")
    # Wooden counter front & counter slab
    for cx in range(shop_x0, shop_x1):
        vc.fill_box(cx, 0, bz1 - 3, cx + 1, 18, bz1 + 1, "walnut_timber" if cx % 4 == 0 else "oak_mid")
    vc.fill_box(shop_x0 - 1, 18, bz1 - 4, shop_x1 + 1, 20, bz1 + 3, "oak_light")

    # Tiered inside shelves + Cyan/Pink/Amber Apothecary Herb Jars + Hanging Dried Herbs!
    for sy in (26, 33):
        vc.fill_box(shop_x0 + 2, sy, bz1 - 10, shop_x1 - 2, sy + 2, bz1 - 4, "oak_mid")
    jar_cols = ["wind_cyan_bright", "flower_pink", "bakery_amber", "slime_teal", "sunflower_yellow"]
    for idx_j, jx in enumerate(range(shop_x0 + 4, shop_x1 - 5, 7)):
        jcol = jar_cols[idx_j % len(jar_cols)]
        # Counter herb jars & mortar
        vc.fill_box(jx, 20, bz1 - 1, jx + 4, 24, bz1 + 2, jcol)
        vc.fill_box(jx + 1, 24, bz1, jx + 3, 25, bz1 + 1, "walnut_timber")
        # Shelf jars
        vc.fill_box(jx + 1, 28, bz1 - 8, jx + 4, 32, bz1 - 5, jar_cols[(idx_j + 2) % len(jar_cols)])
        vc.fill_box(jx + 2, 32, bz1 - 7, jx + 3, 33, bz1 - 6, "paver_light")
        # Dried herb bundles hanging under top beam (y=35..40)
        vc.fill_box(jx + 1, 35, bz1 - 4, jx + 3, 40, bz1 - 2, "leaf_forest" if idx_j % 2 == 0 else "meadow_mid")
        vc.fill_box(jx + 1, 35, bz1 - 3, jx + 2, 36, bz1 - 2, "sunflower_yellow" if idx_j % 2 == 0 else "flower_pink")

    # Sky-Blue & Cream Wavy Sloped Awning (sky_dress_blue + plaster_cream, z = bz1..bz1+14)
    stripe_w = 6
    proj = 14
    for dz in range(0, proj):
        z = bz1 + dz
        drop = int(round((dz / max(1, proj - 1)) * 9.0))
        ay = 49 - drop
        for x in range(shop_x0 - 3, shop_x1 + 3):
            stripe = ((x - (shop_x0 - 3)) // stripe_w) % 2 == 0
            col = "sky_dress_blue" if stripe else "plaster_cream"
            wave_y = ay + (1 if ((x - (shop_x0 - 3)) % stripe_w) in (2, 3) else 0)
            vc.fill_box(x, wave_y, z, x + 1, wave_y + 2, z + 1, col)
            if dz == proj - 1:
                scallop = 3 + (1 if ((x - (shop_x0 - 3)) % stripe_w) in (1, 2, 3, 4) else 0)
                val_col = "royal_navy" if stripe else "plaster_warm"
                vc.fill_box(x, wave_y - scallop, z, x + 1, wave_y, z + 1, val_col)
    for br_x in (shop_x0 - 2, shop_x1 + 1):
        vc.draw_line_3d((br_x, 35, bz1), (br_x, 40, bz1 + proj - 3), 0.7, "walnut_timber")

    # Right-Front Shop Door + Crate of Fresh Herbs
    vc.stamp_door_z(86, 2, bz1 - 1, +1, width=16, height=38, arched=False, frame_col="walnut_timber", step=True)
    vc.fill_box(97, 0, bz1, 107, 9, bz1 + 9, "oak_mid")
    vc.fill_box(97, 0, bz1, 107, 2, bz1 + 9, "walnut_timber")
    vc.fill_box(98, 9, bz1 + 1, 106, 12, bz1 + 8, "meadow_mid")
    vc.fill_box(100, 12, bz1 + 3, 103, 14, bz1 + 6, "flower_pink")

    # 2F Loft Windows with Flower Boxes + Side Windows
    vc.stamp_lit_or_dark_window_z(34, 54, bz1 - 1, +1, width=13, height=13, lit=True, shutters=True, flower_box=True)
    vc.stamp_lit_or_dark_window_z(82, 54, bz1 - 1, +1, width=13, height=13, lit=False, shutters=True, flower_box=True)
    vc.stamp_lit_or_dark_window_x(39, 22, bx1 - 1, +1, width=12, height=14, lit=False, shutters=True)
    vc.stamp_lit_or_dark_window_x(39, 54, bx1 - 1, +1, width=12, height=12, lit=False, shutters=True)

    # Pitched Terracotta Roof along X
    vc.build_pitched_roof_x(bx0, bx1, bz0, bz1, eave_y=wall_top - 1, ridge_y=ridge_y, overhang_x=4, overhang_z=4)

    # Small Left Exterior Stone Chimney rising to y = 105 (4.20m)
    chimney_top_pos = vc.build_chimney(1, 32, 11, 43, top_y=105, base_y=0)

    colliders = [
        vc.box_to_collider("herbalist_main", bx0, 0, bz0, bx1, wall_top, bz1, "solid"),
        vc.box_to_collider("herbalist_counter", shop_x0 - 1, 0, bz1, shop_x1 + 1, 20, bz1 + 3, "solid"),
        vc.box_to_collider("herbalist_chimney", 1, 0, 32, 11, 105, 43, "solid"),
    ]
    return vc, {
        "hub_local_pos": None,
        "chimney_top_pos": chimney_top_pos,
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# 5. South Gate (south_gate_vox) — 8.4m x 5.4m x 2.2m (210 x 135 x 55)
# ---------------------------------------------------------------------------

def build_south_gate(palette: PaletteV5) -> tuple[ExpansionVoxelCanvas, dict[str, Any]]:
    w, h, d = 210, 135, 55
    vc = ExpansionVoxelCanvas(w, h, d, palette, seed=1215, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    cx, cz = w // 2, d // 2  # 105, 27
    # Outer curtain wall interface matches city_wall_seg_vox (depth=35 -> z in [10, 45), deck_y=82, top=100)
    wall_d = 35
    wz0 = cz - wall_d // 2    # 10
    wz1 = wz0 + wall_d        # 45
    # Central flanking gatehouse tower piers (depth=45 -> z in [5, 50))
    pz0, pz1 = 5, 50

    arch_w = 90   # 3.60m exact clear width
    arch_h = 90   # 3.60m exact clear height
    arch_r = arch_w * 0.5     # 45
    spring_y = 45             # 45 + 45 = 90!

    open_x0 = cx - arch_w // 2  # 60
    open_x1 = open_x0 + arch_w  # 150
    pier_l0, pier_l1 = 14, open_x0   # [14, 60)
    pier_r0, pier_r1 = open_x1, 196  # [150, 196)
    wall_deck_y = 82
    gate_deck_y = 114

    # 1. Outer Wing Connectors (x=0..14 and x=196..210) matching city_wall_seg_vox exact cross-section!
    for seg_x0, seg_x1 in ((0, pier_l0), (pier_r1, w)):
        vc.fill_stone_box(seg_x0, 0, wz0, seg_x1, 10, wz1, ["stone_cool_mid", "sandstone_warm", "paver_mid"], block_w=8, block_h=4)
        vc.fill_box(seg_x0, 9, wz0, seg_x1, 10, wz1, "paver_light")
        vc.fill_stone_box(seg_x0, 10, wz0 + 2, seg_x1, wall_deck_y, wz1 - 2, ["paver_mid", "sandstone_warm", "paver_light", "stone_cool_mid"], block_w=8, block_h=5, grout_prob=0.35)
        vc.fill_box(seg_x0, 78, wz0, seg_x1, wall_deck_y, wz1, "paver_light")
        # Rear patrol walkway & low rear safety curb
        vc.fill_stone_box(seg_x0, wall_deck_y, wz0 + 2, seg_x1, wall_deck_y + 6, wz0 + 6, ["paver_mid", "sandstone_warm"], block_w=6, block_h=3)
        # Front parapet & merlon cap
        vc.fill_stone_box(seg_x0, wall_deck_y, wz1 - 8, seg_x1, 98, wz1 - 1, ["paver_light", "paver_mid"], block_w=6, block_h=4)
        vc.fill_box(seg_x0, 98, wz1 - 9, seg_x1, 100, wz1, "paver_light")

    # 2. Twin Massive Gatehouse Towers & Central Lintel Block (x = 14..196, z = 5..50)
    vc.fill_stone_box(pier_l0, 0, pz0, pier_r1, gate_deck_y, pz1, ["paver_light", "paver_mid", "sandstone_warm", "stone_cool_mid"], block_w=8, block_h=5, grout_prob=0.32)
    vc.fill_stone_box(pier_l0 - 1, 0, pz0 - 1, pier_r1 + 1, 12, pz1 + 1, ["stone_cool_mid", "sandstone_warm"], block_w=7, block_h=4)
    vc.fill_box(pier_l0 - 1, 11, pz0 - 1, pier_r1 + 1, 13, pz1 + 1, "paver_light")
    vc.fill_box(pier_l0 - 1, 108, pz0 - 1, pier_r1 + 1, 114, pz1 + 1, "paver_light")

    # Dressed stone corner quoins on towers
    for qy in range(14, 106, 8):
        if (qy // 8) % 2 == 0:
            for qx in (pier_l0 - 1, pier_l1 - 4, pier_r0, pier_r1 - 4):
                vc.fill_box(qx, qy, pz0 - 1, qx + 5, qy + 5, pz1 + 1, "paver_light")

    # 3. Carve TRUE Passable 3.60m x 3.60m Semicircular Stone Arch Opening (90 x 90 voxels)
    vc.carve_box(open_x0, 0, 0, open_x1, spring_y, d)
    for vx in range(open_x0 - 9, open_x1 + 9):
        for vy in range(spring_y, arch_h + 10):
            dx = (vx + 0.5) - cx
            dy = (vy + 0.5) - spring_y
            dist = math.hypot(dx, dy)
            if dist < arch_r:
                vc.carve_box(vx, vy, 0, vx + 1, vy + 1, d)
            elif dist <= arch_r + 6.0 and vy >= spring_y:
                ang = math.atan2(dy, dx)
                seg = int(round(ang * 5.0))
                vcol = "paver_light" if (seg % 2 == 0) else "sandstone_warm"
                if abs(dx) <= 4.5 and vy >= arch_h:
                    vc.fill_box(vx, vy, pz0 - 2, vx + 1, vy + 1, pz1 + 2, "paver_light")
                else:
                    vc.fill_box(vx, vy, pz0 - 1, vx + 1, vy + 1, pz1 + 1, vcol)

    # 4. Crenellated Battlements & Patrol Walkway across Gatehouse Top (y = 114..135)
    mer_w, emb_w = 16, 12
    period = mer_w + emb_w
    for x in range(pier_l0, pier_r1):
        # Rear low guard parapet (z = pz0..pz0+6)
        vc.fill_stone_box(x, gate_deck_y, pz0, x + 1, gate_deck_y + 7, pz0 + 6, ["paver_mid", "sandstone_warm"], block_w=6, block_h=3)
        # Front parapet base
        vc.fill_stone_box(x, gate_deck_y, pz1 - 7, x + 1, gate_deck_y + 6, pz1, ["paver_mid", "sandstone_warm"], block_w=6, block_h=3)
        phase = abs(x - cx) % period
        is_merlon = (phase < mer_w // 2) or (phase >= period - mer_w // 2)
        if is_merlon:
            vc.fill_stone_box(x, gate_deck_y + 6, pz1 - 8, x + 1, h - 2, pz1, ["paver_light", "paver_mid"], block_w=6, block_h=4)
            vc.fill_box(x, h - 2, pz1 - 9, x + 1, h, pz1 + 1, "paver_light")
            vc.fill_stone_box(x, gate_deck_y + 7, pz0, x + 1, h - 4, pz0 + 6, ["paver_light", "paver_mid"], block_w=6, block_h=4)
            vc.fill_box(x, h - 4, pz0 - 1, x + 1, h - 2, pz0 + 7, "paver_light")

    # Arrow-slit loopholes on both flanking gatehouse towers
    vc.stamp_arrow_slit_z(24, 54, 82, pz1 - 1, +1)
    vc.stamp_arrow_slit_z(186, 54, 82, pz1 - 1, +1)

    # 5. Twin Blue-Gold Windbell Long Banners on Both Flanking Piers (+Z)
    vc.stamp_banner_z(37, 86, pz1 - 1, +1, half_w=6, length=38)
    vc.stamp_banner_z(173, 86, pz1 - 1, +1, half_w=6, length=38)

    # 6. Carved Golden Windbell Crest Shield on Central Arch Lintel (+Z)
    vc.stamp_windbell_shield_z(cx, 101, pz1 - 1, +1)

    # Twin Iron Torch Sconces flanking archway (+Z)
    for tx in (53, 157):
        vc.fill_box(tx - 1, 44, pz1, tx + 1, 56, pz1 + 3, "slate_charcoal")
        vc.fill_box(tx - 2, 56, pz1 + 1, tx + 2, 58, pz1 + 4, "slate_charcoal")
        vc.fill_box(tx - 1, 58, pz1 + 2, tx + 1, 61, pz1 + 4, "bakery_amber")
        vc.fill_box(tx, 60, pz1 + 2, tx + 1, 63, pz1 + 3, "sunflower_yellow")

    # Programmatic Verification: 3.60m x 3.60m Archway Clearance strictly unobstructed!
    for vx in range(open_x0, open_x1):
        for vy in range(0, arch_h):
            if vy < spring_y:
                assert np.all(vc.grid[vx, vy, :] == -1), f"SouthGate blocked at vx={vx}, vy={vy}"
            else:
                dx = (vx + 0.5) - cx
                dy = (vy + 0.5) - spring_y
                if math.hypot(dx, dy) < (arch_r - 0.5):
                    assert np.all(vc.grid[vx, vy, :] == -1), f"SouthGate arch curve blocked at vx={vx}, vy={vy}"

    # Strictly split colliders: left_wing / right_wing / arch_lintel (never blocking center passage!)
    colliders = [
        vc.box_to_collider("left_wing", 0, 0, pz0, open_x0, h, pz1, "left_wing"),
        vc.box_to_collider("right_wing", open_x1, 0, pz0, w, h, pz1, "right_wing"),
        vc.box_to_collider("arch_lintel", open_x0, arch_h, pz0, open_x1, h, pz1, "arch_lintel"),
    ]
    return vc, {
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "arch_clear_width_m": round(arch_w * VOXEL_SIZE_M, 4),
        "arch_clear_height_m": round(arch_h * VOXEL_SIZE_M, 4),
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# 6. City Wall Segment (city_wall_seg_vox) — Exact 6.40m x 4.00m x 1.40m (160 x 100 x 35)
# ---------------------------------------------------------------------------

def build_city_wall_seg(palette: PaletteV5) -> tuple[ExpansionVoxelCanvas, dict[str, Any]]:
    w, h, d = 160, 100, 35
    vc = ExpansionVoxelCanvas(w, h, d, palette, seed=1216, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    deck_y = 82  # 3.28m patrol walkway height

    # 1. Bottom Flared Stone Plinth (y=0..10, full 35-voxel depth z=0..35)
    vc.fill_stone_wrap(0, 0, 0, w, 10, d, ["stone_cool_mid", "sandstone_warm", "paver_mid", "stone_grout_dark"], block_w=8, block_h=4, grout_prob=0.35, wrap_x=w)
    vc.fill_box(0, 9, 0, w, 10, d, "paver_light")

    # 2. Main Ashlar Sandstone Wall Body (y=10..82, z=2..33) with seamless X-wrapping
    vc.fill_stone_wrap(0, 10, 2, w, deck_y, d - 2, ["paver_mid", "sandstone_warm", "paver_light", "stone_cool_mid"], block_w=8, block_h=5, grout_prob=0.38, wrap_x=w)

    # Front (+Z) projecting stone cornice & corbel brackets under battlements (y=77..82)
    vc.fill_box(0, 79, d - 3, w, deck_y, d, "paver_light")
    for cx_c in range(4, w, 16):
        vc.fill_box(cx_c, 75, d - 3, cx_c + 4, 79, d, "sandstone_warm")

    # Back (-Z) stepped corbelled patrol walkway overhang & stone curb (y=75..88)
    vc.fill_box(0, 79, 0, w, deck_y, 3, "paver_light")
    for cx_c in range(4, w, 16):
        vc.fill_box(cx_c, 75, 1, cx_c + 4, 79, 3, "sandstone_warm")
    # Patrol deck flagstone paving (y=81..82)
    vc.fill_stone_wrap(0, deck_y - 1, 2, w, deck_y, d - 7, ["paver_light", "paver_mid"], block_w=8, block_h=2, grout_prob=0.25, wrap_x=w)
    # Rear low safety parapet curb (y=82..88, z=2..6)
    vc.fill_stone_wrap(0, deck_y, 2, w, deck_y + 6, 6, ["paver_mid", "sandstone_warm"], block_w=8, block_h=3, wrap_x=w)
    vc.fill_box(0, deck_y + 5, 1, w, deck_y + 7, 6, "paver_light")

    # 3. Front (+Z) Sawtooth Crenellated Battlements (16/15 vox merlons, 11 vox embrasures, symmetric 8-vox end half-merlons!)
    # Pattern across 160 voxels: 8M + 11E + 16M + 11E + 15M + 11E + 16M + 11E + 15M + 11E + 16M + 11E + 8M = 160
    merlon_spans = [(0, 8), (19, 35), (46, 61), (72, 88), (99, 114), (125, 141), (152, 160)]
    # Low sill across all embrasures (y=82..88, z=27..33)
    vc.fill_stone_wrap(0, deck_y, d - 8, w, deck_y + 6, d - 2, ["paver_mid", "sandstone_warm"], block_w=8, block_h=3, wrap_x=w)
    for mx0, mx1 in merlon_spans:
        vc.fill_stone_wrap(mx0, deck_y + 6, d - 8, mx1, h - 2, d - 1, ["paver_light", "paver_mid", "sandstone_warm"], block_w=8, block_h=4, wrap_x=w)
        vc.fill_box(mx0, h - 2, d - 9, mx1, h, d, "paver_light")

    # 4. Two Recessed Arrow-Slit Loopholes on Front Wall (+Z)
    for ax in (40, 120):
        vc.stamp_arrow_slit_z(ax, 34, 58, d - 3, +1)

    # Assert exact 6.40m length & no protrusion beyond [0, 160)
    assert np.any(vc.grid[0, :, :] >= 0) and np.any(vc.grid[w - 1, :, :] >= 0)

    colliders = [
        vc.box_to_collider("city_wall_body", 0, 0, 0, w, h, d, "solid"),
    ]
    return vc, {
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# 7. Corner Watchtower (corner_watchtower_vox) — 3.8m x 6.4m x 3.8m (95 x 160 x 95)
# ---------------------------------------------------------------------------

def build_corner_watchtower(palette: PaletteV5) -> tuple[ExpansionVoxelCanvas, dict[str, Any]]:
    w, h, d = 95, 160, 95
    vc = ExpansionVoxelCanvas(w, h, d, palette, seed=1217, origin_voxel=(w * 0.5, 0.0, d * 0.5))
    cx, cz = w // 2, d // 2  # 47, 47

    xs, zs = np.ogrid[0:w, 0:d]
    dx = np.abs(xs - cx).astype(np.float32)
    dz = np.abs(zs - cz).astype(np.float32)
    roct = np.maximum(np.maximum(dx, dz), (dx + dz) * 0.72)

    wall_pids = np.array([vc.c(n) for n in ["paver_mid", "sandstone_warm", "paver_light", "stone_cool_mid"]], dtype=np.int16)
    plinth_pids = np.array([vc.c(n) for n in ["stone_cool_mid", "sandstone_warm", "paver_mid", "stone_grout_dark"]], dtype=np.int16)

    shaft_top = 102
    plinth_h = 16

    # 1. Thick Chamfered-Octagon Battered Stone Tower Shaft (y = 0..102)
    for y in range(0, shaft_top):
        if y < plinth_h:
            r_cur = 39.5 - (y / plinth_h) * 4.5
            if y == plinth_h - 1:
                r_cur += 1.0  # proud beveled stone water-table ledge
        else:
            r_cur = 34.0
            if y in (56, 57, 99, 100, 101):
                r_cur += 1.0  # proud stone belt courses

        mask = roct <= r_cur
        course = y // 4
        # Azimuthal bin around perimeter for staggered stone blocks
        perim_bin = np.floor((np.arctan2(zs - cz, xs - cx) + math.pi) / (2.0 * math.pi) * 20.0 + (course % 2) * 0.5).astype(np.int32)
        hstone = _hash_3d(perim_bin, np.array([[course]]), np.array([[0]]), vc.seed)
        if y < plinth_h:
            cols = plinth_pids[hstone % len(plinth_pids)]
            if y == plinth_h - 1:
                cols = np.full_like(cols, vc.c("paver_light"))
        else:
            cols = wall_pids[hstone % len(wall_pids)]
            if y in (56, 57, 100, 101):
                cols = np.full_like(cols, vc.c("paver_light"))
            elif y % 4 == 0:
                cols = np.where((hstone % 3 == 0) & (roct >= r_cur - 1.2), vc.c("stone_grout_dark"), cols)
            # Corner dressed quoins on chamfered diagonals
            diag_corner = (np.abs(dx - dz) <= 3.5) & (roct >= r_cur - 2.0) & ((y // 5) % 2 == 0)
            cols = np.where(diag_corner, vc.c("paver_light"), cols)

        vc.grid[:, y, :][mask] = cols[mask]

    # 2. Ground Guard Door on +Z Face + Deeply Recessed 4-Direction Arrow-Slit Windows
    wall_f = cz + 34  # 81
    wall_b = cz - 34  # 13
    wall_r = cx + 34  # 81
    wall_l = cx - 34  # 13
    vc.stamp_door_z(cx, 2, wall_f, +1, width=16, height=34, arched=True, frame_col="walnut_timber", step=True)
    # Upper tier arrow slits (all 4 sides)
    vc.stamp_arrow_slit_z(cx, 66, 86, wall_f, +1)
    vc.stamp_arrow_slit_z(cx, 66, 86, wall_b, -1)
    vc.stamp_arrow_slit_x(cz, 66, 86, wall_r, +1)
    vc.stamp_arrow_slit_x(cz, 66, 86, wall_l, -1)
    # Lower tier arrow slits (-Z, +X, -X)
    vc.stamp_arrow_slit_z(cx, 28, 48, wall_b, -1)
    vc.stamp_arrow_slit_x(cz, 28, 48, wall_r, +1)
    vc.stamp_arrow_slit_x(cz, 28, 48, wall_l, -1)

    # 3. Overhanging Half-Timbered Watch Gallery / Hoarding (y = 102..126, width 85x85 -> x,z in [5, 90))
    gx0, gx1 = 5, 90
    gz0, gz1 = 5, 90
    # Diagonal timber knee-brace struts supporting gallery overhang
    for offset in (-20, 0, 20):
        vc.draw_line_3d((cx + offset, 91, wall_f), (cx + offset, 102, gz1 - 2), 0.9, "walnut_timber")
        vc.draw_line_3d((cx + offset, 91, wall_b), (cx + offset, 102, gz0 + 2), 0.9, "walnut_timber")
        vc.draw_line_3d((wall_r, 91, cz + offset), (gx1 - 2, 102, cz + offset), 0.9, "walnut_timber")
        vc.draw_line_3d((wall_l, 91, cz + offset), (gx0 + 2, 102, cz + offset), 0.9, "walnut_timber")

    # Gallery timber floor deck (y=102..105) + dark inner core + timber siding balustrade (y=105..116)
    vc.fill_box(gx0, 102, gz0, gx1, 105, gz1, "walnut_timber")
    vc.fill_box(gx0 + 1, 104, gz0 + 1, gx1 - 1, 105, gz1 - 1, "oak_mid")
    # Dark inner shadow block behind lookout openings
    vc.fill_box(gx0 + 3, 105, gz0 + 3, gx1 - 3, 125, gz1 - 3, "roast_ink")
    # Half-timbered gallery railing (y = 105..116) with plank ribbing & plaster panels
    for x in range(gx0, gx1):
        pcol = "oak_light" if (x % 4 == 0) else "oak_mid"
        vc.fill_box(x, 105, gz0, x + 1, 115, gz0 + 2, pcol)
        vc.fill_box(x, 105, gz1 - 2, x + 1, 115, gz1, pcol)
    for z in range(gz0, gz1):
        pcol = "oak_light" if (z % 4 == 0) else "oak_mid"
        vc.fill_box(gx0, 105, z, gx0 + 2, 115, z + 1, pcol)
        vc.fill_box(gx1 - 2, 105, z, gx1, 115, z + 1, pcol)
    # Gallery railing cap + top eaves beam (y=115..117 and y=124..126) + corner & mid timber posts (y=105..126)
    vc.fill_box(gx0 - 1, 115, gz0 - 1, gx1 + 1, 117, gz1 + 1, "walnut_timber")
    vc.fill_box(gx0 + 2, 115, gz0 + 2, gx1 - 2, 117, gz1 - 2, "roast_ink")
    vc.fill_box(gx0 - 1, 123, gz0 - 1, gx1 + 1, 126, gz1 + 1, "walnut_timber")
    for px in (gx0, cx - 18, cx + 16, gx1 - 3):
        vc.fill_box(px, 105, gz0, px + 3, 125, gz0 + 3, "walnut_timber")
        vc.fill_box(px, 105, gz1 - 3, px + 3, 125, gz1, "walnut_timber")
    for pz in (gz0, cz - 18, cz + 16, gz1 - 3):
        vc.fill_box(gx0, 105, pz, gx0 + 3, 125, pz + 3, "walnut_timber")
        vc.fill_box(gx1 - 3, 105, pz, gx1, 125, pz + 3, "walnut_timber")

    # 4. 4-Slope Hipped / Pyramidal Terracotta Roof (y = 125..151) with overhanging eaves (95x95)
    vc.build_hipped_roof(gx0, gx1, gz0, gz1, eave_y=125, ridge_y=151, overhang=5)

    # 5. Brass-Gold Weathervane Spire to y = 160 (6.40m)
    vc.fill_box(cx - 2, 149, cz - 2, cx + 3, 153, cz + 3, "brass_gold")
    vc.fill_box(cx - 1, 153, cz - 1, cx + 2, 156, cz + 2, "bakery_amber")
    vc.fill_box(cx, 155, cz, cx + 1, 160, cz + 1, "brass_gold")
    # Cardinal crossbars
    vc.fill_box(cx - 6, 155, cz, cx + 7, 156, cz + 1, "slate_charcoal")
    vc.fill_box(cx, 155, cz - 6, cx + 1, 156, cz + 7, "slate_charcoal")
    # Gold weathervane arrow flag pointing +X / -X
    vc.fill_box(cx - 6, 157, cz, cx + 6, 159, cz + 1, "sunflower_yellow")
    vc.fill_box(cx - 7, 157, cz, cx - 5, 160, cz + 1, "bakery_amber")
    vc.fill_box(cx + 5, 157, cz, cx + 7, 158, cz + 1, "brass_gold")

    colliders = [
        vc.box_to_collider("watchtower_shaft", 11, 0, 11, 84, shaft_top, 84, "solid"),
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
    {"id": "tavern_inn_vox", "display_name": "晨风老酒馆 & 旅店", "builder": build_tavern_inn},
    {"id": "blacksmith_forge_vox", "display_name": "霍克铁匠铺", "builder": build_blacksmith_forge},
    {"id": "mayor_manor_vox", "display_name": "镇长官邸", "builder": build_mayor_manor},
    {"id": "herbalist_shop_vox", "display_name": "药草杂货铺", "builder": build_herbalist_shop},
    {"id": "south_gate_vox", "display_name": "迎宾石拱城门", "builder": build_south_gate},
    {"id": "city_wall_seg_vox", "display_name": "环城暖砂岩城墙段", "builder": build_city_wall_seg},
    {"id": "corner_watchtower_vox", "display_name": "四角石砌箭楼瞭望塔", "builder": build_corner_watchtower},
]


def build_expansion_buildings(only_ids: set[str] | None = None) -> list[dict[str, Any]]:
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
        if aid == "city_wall_seg_vox":
            assert abs(meta["size_m"][0] - 6.40) < 1e-4, f"city_wall_seg_vox length {meta['size_m'][0]} != 6.40"

        # Update meta JSON with max_srgb and build_time_s so manifest merging gets exact numbers
        meta["max_srgb"] = max_srgb
        meta["build_time_s"] = elapsed
        out_glb.with_suffix(".meta.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")

        results.append(meta)
        print(
            f"[OK] {aid:<24} | vox={meta['voxel_count']:>7} | tris={meta['mesh_stats']['triangles']:>6} "
            f"| size={meta['size_m']} | srgb<={max_srgb} | {elapsed:.3f}s"
        )

    print(f"\nBuilt {len(results)} buildings in {time.perf_counter() - t_total:.3f}s")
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
        scene.render.resolution_x = 760
        scene.render.resolution_y = 580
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

    def frame_camera(bmin: Vector, bmax: Vector, view_dir: Vector, zoom_factor: float = 1.15) -> None:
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

    # Render the 7 individual buildings (3/4 front-right overhead view)
    for idx, spec in enumerate(BUILDING_SPECS):
        aid = spec["id"]
        glb_path = BUILDINGS_OUT_DIR / f"{aid}.glb"
        reset_scene()
        bmin, bmax = import_glb_and_bbox(glb_path)
        fix_materials()
        span = max(4.0, (bmax - bmin).length * 4.5)
        add_ground_plane(bmin.z - 0.002, span)
        if aid == "south_gate_vox":
            vdir = Vector((0.52, -1.0, 0.45))
        elif aid == "city_wall_seg_vox":
            vdir = Vector((0.55, -1.0, 0.50))
        elif aid == "blacksmith_forge_vox":
            vdir = Vector((0.78, -1.0, 0.60))
        else:
            vdir = Vector((0.72, -1.0, 0.62))
        frame_camera(bmin, bmax, vdir, zoom_factor=1.12)
        bpy.context.scene.render.filepath = str(tiles_dir / f"{idx:02d}_{aid}.png")
        bpy.ops.render.render(write_still=True)

    # 8th panel: Wall + South Gate + Watchtower seamless assembly check
    reset_scene()
    b0_min, b0_max = import_glb_and_bbox(BUILDINGS_OUT_DIR / "south_gate_vox.glb", (0.0, 0.0, 0.0))
    b1_min, b1_max = import_glb_and_bbox(BUILDINGS_OUT_DIR / "city_wall_seg_vox.glb", (-7.40, 0.0, 0.0))
    b2_min, b2_max = import_glb_and_bbox(BUILDINGS_OUT_DIR / "city_wall_seg_vox.glb", (7.40, 0.0, 0.0))
    b3_min, b3_max = import_glb_and_bbox(BUILDINGS_OUT_DIR / "corner_watchtower_vox.glb", (11.96, 0.0, 0.0))
    all_min = Vector((min(b0_min.x, b1_min.x, b2_min.x, b3_min.x), min(b0_min.y, b1_min.y, b2_min.y, b3_min.y), 0.0))
    all_max = Vector((max(b0_max.x, b1_max.x, b2_max.x, b3_max.x), max(b0_max.y, b1_max.y, b2_max.y, b3_max.y), 6.4))
    fix_materials()
    add_ground_plane(-0.002, 80.0)
    frame_camera(all_min, all_max, Vector((0.38, -1.0, 0.42)), zoom_factor=0.92)
    bpy.context.scene.render.filepath = str(tiles_dir / "07_wall_gate_assembly_check.png")
    bpy.ops.render.render(write_still=True)


def run_audit_render(blender_exe: Path) -> Path:
    from PIL import Image, ImageDraw, ImageFont  # type: ignore

    AUDIT_PNG_PATH.parent.mkdir(parents=True, exist_ok=True)
    tiles_dir = AUDIT_PNG_PATH.parent / "_tmp_exp_bldg_tiles"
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

    cols, rows = 4, 2
    tw, th = 760, 580
    header_h = 74
    sheet = Image.new("RGB", (cols * tw, header_h + rows * th), (30, 32, 36))
    draw = ImageDraw.Draw(sheet)

    try:
        font_title = ImageFont.truetype("C:/Windows/Fonts/msyh.ttc", 28)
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
        f"Windbell Hamlet Round 12 Landmark Buildings Audit | 7 Buildings | {total_tris:,} Tris | {total_vox:,} Voxels | VOXEL_SIZE=0.04m",
        fill=(242, 232, 210),
        font=font_title,
    )

    keys = [s["id"] for s in BUILDING_SPECS] + ["wall_gate_assembly_check"]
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
        if key == "wall_gate_assembly_check":
            lbl = "wall_gate_assembly_check (城墙 + 南门 + 角塔无缝拼接)"
            sub = "city_wall_seg(-7.4m) + south_gate(0m) + city_wall_seg(+7.4m) + corner_watchtower(+11.96m)"
        else:
            m = metas[idx]
            lbl = f"{key} ({m['display_name']})"
            sub = f"size={m['size_m']} | tris={m['mesh_stats']['triangles']:,} | vox={m['voxel_count']:,} | srgb<={m.get('max_srgb', '?')}"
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
    parser = argparse.ArgumentParser(description="Build Round 12 Windbell Hamlet landmark voxel buildings.")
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
        build_expansion_buildings(only_set)
    if args.audit_render:
        run_audit_render(args.blender_exe)


if __name__ == "__main__":
    main()
