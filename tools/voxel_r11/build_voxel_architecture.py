#!/usr/bin/env python3
"""Data-driven Fine Voxel Architecture & Prop Builder for Windbell Hamlet (Round 11).

Generates all 7 buildings and 10 props at unified VOXEL_SIZE_M = 0.04m using
voxel_mesh_core.py (Greedy Meshing + 4-level Cavity AO + fixed 56-color Palette v5),
writes companion .meta.json files and godot_project/assets/voxel_r11/voxel_manifest.json.

Usage:
    python tools/voxel_r11/build_voxel_architecture.py
    python tools/voxel_r11/build_voxel_architecture.py --only bakery_vox north_gate_vox
"""

from __future__ import annotations

import argparse
import json
import math
import subprocess
import sys
import time
from pathlib import Path
from typing import Any, Callable

import numpy as np

TOOLS_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = TOOLS_DIR.parent.parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

VOXEL_SIZE_M = 0.04


def _clamp_slice(a: int, b: int, limit: int) -> tuple[int, int]:
    lo = max(0, int(a))
    hi = min(limit, int(b))
    return lo, max(lo, hi)


def _hash_3d(ix: np.ndarray, iy: np.ndarray, iz: np.ndarray, seed: int) -> np.ndarray:
    """Fast deterministic integer hash for procedural brick/foliage variation."""
    h = (ix * 73856093) ^ (iy * 19349663) ^ (iz * 83492791) ^ (seed * 2654435761)
    h = (h ^ (h >> 13)) * 1274126177
    return (h ^ (h >> 16)) & 0x7FFFFFFF


class VoxelCanvas:
    """NumPy-backed 3D voxel sculptor with architectural relief & detail helpers."""

    def __init__(
        self,
        w: int,
        h: int,
        d: int,
        palette: PaletteV5,
        *,
        seed: int = 1000,
        origin_voxel: tuple[float, float, float] | None = None,
    ) -> None:
        self.w = int(w)
        self.h = int(h)
        self.d = int(d)
        self.palette = palette
        self.seed = int(seed)
        self.grid = np.full((self.w, self.h, self.d), -1, dtype=np.int16)
        self.origin_voxel: tuple[float, float, float] = (
            origin_voxel if origin_voxel is not None else (self.w * 0.5, 0.0, self.d * 0.5)
        )

    def c(self, name: str) -> int:
        return self.palette.id_of(name)

    def to_meters(self, vx: float, vy: float, vz: float) -> list[float]:
        ox, oy, oz = self.origin_voxel
        return [
            round((vx - ox) * VOXEL_SIZE_M, 4),
            round((vy - oy) * VOXEL_SIZE_M, 4),
            round((vz - oz) * VOXEL_SIZE_M, 4),
        ]

    def box_to_collider(
        self, name: str, x0: int, y0: int, z0: int, x1: int, y1: int, z1: int, role: str = "solid"
    ) -> dict[str, Any]:
        pmin = self.to_meters(x0, y0, z0)
        pmax = self.to_meters(x1, y1, z1)
        return {
            "name": name,
            "role": role,
            "center": [round((pmin[i] + pmax[i]) * 0.5, 4) for i in range(3)],
            "size": [round(pmax[i] - pmin[i], 4) for i in range(3)],
            "min": pmin,
            "max": pmax,
        }

    def fill_box(self, x0: int, y0: int, z0: int, x1: int, y1: int, z1: int, color: str | int) -> None:
        pid = self.c(color) if isinstance(color, str) else int(color)
        ax0, ax1 = _clamp_slice(x0, x1, self.w)
        ay0, ay1 = _clamp_slice(y0, y1, self.h)
        az0, az1 = _clamp_slice(z0, z1, self.d)
        if ax0 < ax1 and ay0 < ay1 and az0 < az1:
            self.grid[ax0:ax1, ay0:ay1, az0:az1] = pid

    def carve_box(self, x0: int, y0: int, z0: int, x1: int, y1: int, z1: int) -> None:
        self.fill_box(x0, y0, z0, x1, y1, z1, -1)

    def fill_stone_box(
        self,
        x0: int,
        y0: int,
        z0: int,
        x1: int,
        y1: int,
        z1: int,
        palette_names: list[str],
        *,
        block_w: int = 6,
        block_h: int = 4,
        grout_name: str | None = "stone_grout_dark",
        grout_prob: float = 0.0,
        protrude_surface_mask: tuple[int, int, int] | None = None,
    ) -> None:
        """Vectorized staggered ashlar stone masonry fill with subtle color & relief."""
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
        chosen = pids[hval % len(pids)]

        # Optional subtle mortar seam along bottom of each course
        if grout_name is not None and grout_prob > 0.0:
            grout_id = self.c(grout_name)
            in_y = (ys - ay0) % block_h
            in_x = (xs + shift) % block_w
            in_z = (zs + shift) % block_w
            seam = (in_y == 0) | ((in_x == 0) & (in_z == 0))
            v_hash = _hash_3d(xs, ys, zs, self.seed + 17)
            use_grout = seam & ((v_hash % 100) < int(grout_prob * 100))
            chosen = np.where(use_grout, grout_id, chosen)

        self.grid[ax0:ax1, ay0:ay1, az0:az1] = chosen

    def fill_plaster_box(
        self, x0: int, y0: int, z0: int, x1: int, y1: int, z1: int, main_col: str = "plaster_cream", alt_col: str = "plaster_warm"
    ) -> None:
        ax0, ax1 = _clamp_slice(x0, x1, self.w)
        ay0, ay1 = _clamp_slice(y0, y1, self.h)
        az0, az1 = _clamp_slice(z0, z1, self.d)
        if not (ax0 < ax1 and ay0 < ay1 and az0 < az1):
            return
        xs, ys, zs = np.ogrid[ax0:ax1, ay0:ay1, az0:az1]
        hval = _hash_3d(xs // 2, ys // 2, zs // 2, self.seed + 53)
        c_main = self.c(main_col)
        c_alt = self.c(alt_col)
        self.grid[ax0:ax1, ay0:ay1, az0:az1] = np.where((hval % 11) == 0, c_alt, c_main).astype(np.int16)

    def fill_sphere_blob(
        self,
        cx: float,
        cy: float,
        cz: float,
        rx: float,
        ry: float,
        rz: float,
        palette_names: list[str],
        *,
        noise_amp: float = 0.14,
        sunlit_highlight: str | None = None,
        shadow_col: str | None = None,
    ) -> None:
        """Organic noisy ellipsoid blob for leafy tree canopies and flower clusters."""
        ax0, ax1 = _clamp_slice(int(math.floor(cx - rx - 2)), int(math.ceil(cx + rx + 2)), self.w)
        ay0, ay1 = _clamp_slice(int(math.floor(cy - ry - 2)), int(math.ceil(cy + ry + 2)), self.h)
        az0, az1 = _clamp_slice(int(math.floor(cz - rz - 2)), int(math.ceil(cz + rz + 2)), self.d)
        if not (ax0 < ax1 and ay0 < ay1 and az0 < az1):
            return
        xs, ys, zs = np.ogrid[ax0:ax1, ay0:ay1, az0:az1]
        dx = (xs + 0.5 - cx) / max(0.5, rx)
        dy = (ys + 0.5 - cy) / max(0.5, ry)
        dz = (zs + 0.5 - cz) / max(0.5, rz)
        dist2 = dx * dx + dy * dy + dz * dz
        hval = _hash_3d(xs, ys, zs, self.seed + int(cx * 7 + cy * 13))
        jitter = ((hval % 200) / 100.0 - 1.0) * noise_amp
        mask = dist2 <= (1.0 + jitter)
        if not np.any(mask):
            return

        pids = np.array([self.c(n) for n in palette_names], dtype=np.int16)
        # Vertical gradient from shadow at bottom to sunlit at top
        t_up = np.clip((dy + 0.9) * 0.5, 0.0, 0.999)
        idx = np.clip((t_up * len(pids) + ((hval >> 4) % 3 - 1) * 0.35).astype(np.int32), 0, len(pids) - 1)
        cols = pids[idx]

        if shadow_col is not None:
            cols = np.where(dy < -0.55, self.c(shadow_col), cols)
        if sunlit_highlight is not None:
            sun_mask = (dy > 0.55) & ((hval % 7) == 0)
            cols = np.where(sun_mask, self.c(sunlit_highlight), cols)

        sub = self.grid[ax0:ax1, ay0:ay1, az0:az1]
        sub[mask] = cols[mask]

    def draw_line_3d(
        self, p0: tuple[float, float, float], p1: tuple[float, float, float], radius: float, color: str | int
    ) -> None:
        """Thick 3D voxel line segment for timber braces, tree branches, and fences."""
        pid = self.c(color) if isinstance(color, str) else int(color)
        steps = int(max(abs(p1[0] - p0[0]), abs(p1[1] - p0[1]), abs(p1[2] - p0[2]), 1) * 2) + 1
        ts = np.linspace(0.0, 1.0, steps)
        ir = int(math.ceil(radius))
        for t in ts:
            px = int(round(p0[0] + (p1[0] - p0[0]) * t))
            py = int(round(p0[1] + (p1[1] - p0[1]) * t))
            pz = int(round(p0[2] + (p1[2] - p0[2]) * t))
            for dx in range(-ir, ir + 1):
                for dy in range(-ir, ir + 1):
                    for dz in range(-ir, ir + 1):
                        if dx * dx + dy * dy + dz * dz <= radius * radius + 0.25:
                            x, y, z = px + dx, py + dy, pz + dz
                            if 0 <= x < self.w and 0 <= y < self.h and 0 <= z < self.d:
                                self.grid[x, y, z] = pid

    def stamp_window_z(
        self,
        cx: int,
        y0: int,
        wall_z: int,
        out_dir: int,
        width: int = 12,
        height: int = 14,
        *,
        shutters: bool = True,
        flower_box: bool = False,
        frame_col: str = "walnut_timber",
        mullion_col: str = "oak_mid",
    ) -> None:
        """Stamp a 1-voxel recessed latticed window with proud frame, shutters, and optional flowerbox.

        wall_z is the outermost wall voxel index; out_dir is +1 for +Z face or -1 for -Z face.
        """
        x0 = cx - width // 2
        x1 = x0 + width
        y1 = y0 + height

        # Outer proud timber frame (+1 voxel outward)
        fz_out = wall_z + out_dir
        fz_in = wall_z - out_dir
        # Frame border
        self.fill_box(x0 - 1, y0 - 1, min(wall_z, fz_out), x1 + 1, y1 + 1, max(wall_z, fz_out) + 1, frame_col)
        # Carve recessed glass opening at wall_z and place dark glass behind it
        self.carve_box(x0 + 1, y0 + 1, min(wall_z, fz_out), x1 - 1, y1 - 1, max(wall_z, fz_out) + 1)
        self.fill_box(x0 + 1, y0 + 1, fz_in, x1 - 1, y1 - 1, fz_in + 1, "slate_charcoal")
        # Inner cavity dark backing so glass never shows hollow void
        fz_back = wall_z - 2 * out_dir
        self.fill_box(x0, y0, fz_back, x1, y1, fz_back + 1, "roast_ink")
        # Subtle sky reflection pixel in upper panes
        self.fill_box(x0 + 2, y1 - 4, fz_in, x0 + 4, y1 - 2, fz_in + 1, "sky_dress_blue")
        # Cross mullions at wall_z level (recessed 1 voxel inside frame!)
        mx = (x0 + x1) // 2
        my = (y0 + y1) // 2
        self.fill_box(mx, y0 + 1, wall_z, mx + 1, y1 - 1, wall_z + 1, mullion_col)
        self.fill_box(x0 + 1, my, wall_z, x1 - 1, my + 1, wall_z + 1, mullion_col)

        # Proud windowsill (+2 voxels)
        sz0 = min(wall_z, wall_z + 2 * out_dir)
        sz1 = max(wall_z, wall_z + 2 * out_dir) + 1
        self.fill_box(x0 - 2, y0 - 2, sz0, x1 + 2, y0, sz1, "oak_light")

        # Louvered wooden shutters
        if shutters:
            sh_w = max(4, width // 3)
            for sx0 in (x0 - 1 - sh_w, x1 + 1):
                sx1 = sx0 + sh_w
                self.fill_box(sx0, y0, fz_out, sx1, y1, fz_out + 1, "oak_mid")
                # Louver horizontal grooves
                for ly in range(y0 + 2, y1 - 1, 3):
                    self.fill_box(sx0 + 1, ly, fz_out, sx1 - 1, ly + 1, fz_out + 1, "walnut_timber")

        # Flower box with colorful blooms
        if flower_box:
            bz0 = min(wall_z + out_dir, wall_z + 3 * out_dir)
            bz1 = max(wall_z + out_dir, wall_z + 3 * out_dir) + 1
            self.fill_box(x0 - 2, y0 - 4, bz0, x1 + 2, y0 - 1, bz1, "oak_mid")
            self.fill_box(x0 - 1, y0 - 2, bz0, x1 + 1, y0 - 1, bz1, "walnut_timber")
            # Foliage & blooms
            for fx in range(x0 - 1, x1 + 1):
                for fz in range(bz0, bz1):
                    h = int(_hash_3d(np.array([fx]), np.array([y0]), np.array([fz]), self.seed + 91)[0])
                    if (h % 3) != 0:
                        self.fill_box(fx, y0 - 1, fz, fx + 1, y0 + 1 + (h % 2), fz + 1, "meadow_mid" if h % 2 == 0 else "leaf_forest")
                    if (h % 5) == 0:
                        bcol = "flower_pink" if (h % 10) < 5 else "sunflower_yellow"
                        self.fill_box(fx, y0 + 1, fz, fx + 1, y0 + 2, fz + 1, bcol)

    def stamp_window_x(
        self,
        cz: int,
        y0: int,
        wall_x: int,
        out_dir: int,
        width: int = 12,
        height: int = 14,
        *,
        shutters: bool = True,
        frame_col: str = "walnut_timber",
        mullion_col: str = "oak_mid",
    ) -> None:
        """Stamp a 1-voxel recessed latticed window on an X-facing wall."""
        z0 = cz - width // 2
        z1 = z0 + width
        y1 = y0 + height
        fx_out = wall_x + out_dir
        fx_in = wall_x - out_dir
        self.fill_box(min(wall_x, fx_out), y0 - 1, z0 - 1, max(wall_x, fx_out) + 1, y1 + 1, z1 + 1, frame_col)
        self.carve_box(min(wall_x, fx_out), y0 + 1, z0 + 1, max(wall_x, fx_out) + 1, y1 - 1, z1 - 1)
        self.fill_box(fx_in, y0 + 1, z0 + 1, fx_in + 1, y1 - 1, z1 - 1, "slate_charcoal")
        fx_back = wall_x - 2 * out_dir
        self.fill_box(fx_back, y0, z0, fx_back + 1, y1, z1, "roast_ink")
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

    def stamp_door_z(
        self,
        cx: int,
        y0: int,
        wall_z: int,
        out_dir: int,
        width: int = 18,
        height: int = 40,
        *,
        arched: bool = False,
        frame_col: str = "walnut_timber",
        step: bool = True,
    ) -> None:
        """Stamp recessed plank door with frame, iron hinges, brass knob, and threshold step."""
        x0 = cx - width // 2
        x1 = x0 + width
        y1 = y0 + height
        fz_out = wall_z + out_dir
        fz_in = wall_z - out_dir
        fz_back = wall_z - 2 * out_dir

        if step and y0 <= 4:
            sz0 = min(wall_z, wall_z + 4 * out_dir)
            sz1 = max(wall_z, wall_z + 4 * out_dir) + 1
            self.fill_box(x0 - 3, 0, sz0, x1 + 3, 2, sz1, "paver_mid")
            self.fill_box(x0 - 2, 0, sz0, x1 + 2, 3, max(wall_z, wall_z + 2 * out_dir) + 1, "paver_light")

        # Frame
        self.fill_box(x0 - 2, y0, min(wall_z, fz_out), x1 + 2, y1 + 2, max(wall_z, fz_out) + 1, frame_col)
        # Carve recessed doorway
        self.carve_box(x0, y0, min(wall_z, fz_out), x1, y1, max(wall_z, fz_out) + 1)
        # Plank door at fz_in + solid backing at fz_back
        for px in range(x0, x1):
            pcol = "oak_mid" if ((px - x0) % 4 != 0) else "walnut_timber"
            if (px - x0) % 4 == 2:
                pcol = "oak_light"
            self.fill_box(px, y0, fz_in, px + 1, y1, fz_in + 1, pcol)
        self.fill_box(x0 - 1, y0, fz_back, x1 + 1, y1 + 1, fz_back + 1, "walnut_timber")

        if arched:
            r = width // 2 + 2
            arch_cy = y1 - width // 2
            for vx in range(x0 - 3, x1 + 3):
                for vy in range(arch_cy, y1 + 4):
                    dist = math.hypot(vx + 0.5 - cx, vy + 0.5 - arch_cy)
                    if dist < width // 2:
                        self.carve_box(vx, vy, min(wall_z, fz_out), vx + 1, vy + 1, max(wall_z, fz_out) + 1)
                        self.fill_box(vx, vy, fz_in, vx + 1, vy + 1, fz_in + 1, "oak_mid" if vx % 4 else "walnut_timber")
                    elif dist <= r:
                        ang = math.atan2(vy - arch_cy, vx - cx)
                        seg = int(ang * 4.0)
                        acol = "paver_light" if (seg % 2 == 0) else "sandstone_warm"
                        self.fill_box(vx, vy, min(wall_z, fz_out), vx + 1, vy + 1, max(wall_z, fz_out) + 1, acol)

        # Iron strap hinges + brass doorknob
        self.fill_box(x0 + 1, y0 + 8, fz_in + out_dir, x0 + 6, y0 + 10, fz_in + out_dir + 1, "slate_charcoal")
        self.fill_box(x0 + 1, y1 - 12, fz_in + out_dir, x0 + 6, y1 - 10, fz_in + out_dir + 1, "slate_charcoal")
        self.fill_box(x1 - 4, y0 + 17, fz_in + out_dir, x1 - 2, y0 + 19, fz_in + out_dir + 1, "brass_gold")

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
        """Build a pitched terracotta roof with ridge along X, stepped tiles, rafters, and timbered gables."""
        z_mid = (z0 + z1) * 0.5
        half_span = max(1.0, (z1 - z0) * 0.5)
        slope_h = max(1, ridge_y - eave_y)

        # Gable triangular end walls & solid attic core inside [x0, x1) (saves hollow attic faces)
        if fill_gables:
            for z in range(z0, z1):
                frac = 1.0 - abs((z + 0.5) - z_mid) / half_span
                top_y = eave_y + int(round(frac * slope_h))
                if top_y > eave_y:
                    self.fill_plaster_box(x0, eave_y, z, x1, top_y, z + 1, gable_plaster)
                    # Center king-post & collar beam on gables (protruding 1 voxel)
                    if abs((z + 0.5) - z_mid) < 1.5:
                        self.fill_box(x0 - 1, eave_y, z, x0 + 1, top_y, z + 1, gable_timber)
                        self.fill_box(x1 - 1, eave_y, z, x1 + 1, top_y, z + 1, gable_timber)
            # Diagonal bargeboard / gable truss braces
            for gx_out, gx_in in ((x0 - 1, x0 + 1), (x1 - 1, x1 + 1)):
                self.draw_line_3d((gx_out, eave_y, z_mid), (gx_out, (eave_y + ridge_y) // 2, z0 + 6), 0.7, gable_timber)
                self.draw_line_3d((gx_out, eave_y, z_mid), (gx_out, (eave_y + ridge_y) // 2, z1 - 6), 0.7, gable_timber)

        # Exposed rafter tails along front & back eaves
        for rx in range(x0 - 1, x1 + 1, 6):
            self.fill_box(rx, eave_y - 2, z0 - overhang_z + 1, rx + 2, eave_y, z0 + 1, "walnut_timber")
            self.fill_box(rx, eave_y - 2, z1 - 1, rx + 2, eave_y, z1 + overhang_z - 1, "walnut_timber")

        # Stepped terracotta tiles across [x0 - overhang_x, x1 + overhang_x) and [z0 - overhang_z, z1 + overhang_z)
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
                # Fill underside roof backing at 1-voxel thickness so no holes from steep angles
                self.fill_box(x, base_y - 1, z, x + 1, base_y, z + 1, c_dark if not is_edge_x else c_barge)

        # Ridge cap along peak
        mz = int(round(z_mid))
        self.fill_box(rx0, ridge_y + 1, mz - 2, rx1, ridge_y + 4, mz + 2, "terracotta_dark")
        self.fill_box(rx0, ridge_y + 3, mz - 1, rx1, ridge_y + 5, mz + 1, "sandstone_warm")


# ---------------------------------------------------------------------------
# Building Generators
# ---------------------------------------------------------------------------

def build_windmill_tower(spec: dict[str, Any], palette: PaletteV5) -> tuple[VoxelCanvas, dict[str, Any]]:
    p = spec["params"]
    w = 104
    h = int(p["height_vox"]) + 1  # 156 -> max y index 154 -> 155 voxels = 6.20m
    d = 108
    vc = VoxelCanvas(w, h, d, palette, seed=spec["seed"], origin_voxel=(52.0, 0.0, 52.0))
    cx, cz = 52, 52

    r_base = p["base_diameter_vox"] * 0.5  # 50
    r_top = p["top_diameter_vox"] * 0.5    # 35
    plinth_h = p["plinth_h_vox"]           # 15
    balcony_y = p["balcony_y_vox"]         # 94
    roof_base_y = p["roof_base_y_vox"]     # 106
    roof_top_y = p["roof_top_y_vox"]       # 146
    eave_r = p["roof_eave_radius_vox"]     # 43
    hub_y = p["hub_y_vox"]                 # 114
    hub_front_z_off = p["hub_front_z_vox"] # 48 (from cx/cz)

    xs, zs = np.ogrid[0:w, 0:d]
    dx = xs + 0.5 - cx
    dz = zs + 0.5 - cz
    rad = np.hypot(dx, dz)
    ang = np.arctan2(dz, dx)  # [-pi, pi]

    wall_pids = np.array([vc.c(n) for n in ["plaster_warm", "paver_light", "paver_mid", "sandstone_warm"]], dtype=np.int16)
    plinth_pids = np.array([vc.c(n) for n in ["stone_cool_mid", "sandstone_warm", "paver_mid", "stone_grout_dark"]], dtype=np.int16)
    roof_pids = np.array([vc.c(n) for n in ["terracotta_bright", "terracotta_mid", "terracotta_dark"]], dtype=np.int16)

    # 1. Tapered circular stone tower shaft (y = 0 .. roof_base_y + 2)
    for y in range(0, roof_base_y + 2):
        if y < plinth_h:
            r_outer = r_base - (y / plinth_h) * 3.0
            if y == plinth_h - 1:
                r_outer += 1.0  # beveled stone water-table ledge
        else:
            t = (y - plinth_h) / max(1.0, roof_base_y - plinth_h)
            r_outer = (r_base - 3.0) * (1.0 - t) + r_top * t

        # Keep interior solid to avoid generating invisible interior faces (saves ~50% triangles!)
        ring_mask = rad <= r_outer

        course = y // 4
        arc_bins = np.floor((ang + math.pi) / (2.0 * math.pi) * 24.0 + (course % 2) * 0.5).astype(np.int32)
        hstone = _hash_3d(arc_bins, np.array([[course]]), np.array([[0]]), vc.seed)
        if y < plinth_h:
            cols = plinth_pids[hstone % len(plinth_pids)]
            # Relief proud stone blocks on plinth
            proud = ((hstone % 7) == 0) & (rad <= r_outer + 0.8) & (rad > r_outer - 1.5)
            ring_mask = ring_mask | proud
        else:
            cols = wall_pids[hstone % len(wall_pids)]
            # 1-voxel proud dressed stone quoins scattered naturally
            proud = ((hstone % 11) == 0) & (rad <= r_outer + 0.85) & (rad > r_outer - 1.5)
            ring_mask = ring_mask | proud
            # Mortar line at base of every 4th course on outer skin
            if y % 4 == 0:
                cols = np.where((hstone % 3 == 0) & (rad >= r_outer - 1.2), vc.c("stone_grout_dark"), cols)

        layer = vc.grid[:, y, :]
        layer[ring_mask] = cols[ring_mask]

    # 2. Wooden arched front door on +Z (center x=cx, z ~ cz + 46..51)
    door_w = p["door_width_vox"]
    door_h = p["door_height_vox"]
    door_z_face = cz + int(round(r_base - 3.5))
    # Tapered stone door surround blended smoothly along the tower curvature
    for vx in range(cx - door_w // 2 - 4, cx + door_w // 2 + 4):
        for vy in range(0, door_h - 4):
            local_r = math.hypot(vx - cx, 0.0)
            z_edge = min(door_z_face + 1, cz + int(round(math.sqrt(max(100.0, r_base * r_base - local_r * local_r)))))
            vc.fill_stone_box(vx, vy, cz + 38, vx + 1, vy + 1, z_edge, ["paver_mid", "sandstone_warm"])
    vc.stamp_door_z(cx, 2, door_z_face, +1, width=door_w, height=door_h, arched=True, frame_col="sandstone_warm", step=True)

    # 3. Circular wood-framed porthole windows on mid/upper levels
    pr = p["porthole_radius_vox"]
    portholes = [
        (0, 56, +1),     # +Z front below blade lowest arc (hub_y=114 - 48 = 66!)
        (0, 72, -1),     # -Z back
        (-1, 72, 0),     # -X left
        (+1, 72, 0),     # +X right
    ]
    for sx, wy, sz in portholes:
        t = (wy - plinth_h) / max(1.0, roof_base_y - plinth_h)
        r_at_y = (r_base - 3.0) * (1.0 - t) + r_top * t
        if sz != 0:
            wz = cz + int(round(r_at_y)) * sz
            for vx in range(cx - pr - 2, cx + pr + 3):
                for vy in range(wy - pr - 2, wy + pr + 3):
                    dist = math.hypot(vx - cx, vy - wy)
                    if dist <= pr - 1.5:
                        vc.carve_box(vx, vy, wz - 2, vx + 1, vy + 1, wz + 3)
                        vc.fill_box(vx, vy, wz - 3, vx + 1, vy + 1, wz - 2, "slate_charcoal")
                        vc.fill_box(vx, vy, wz - 4, vx + 1, vy + 1, wz - 3, "roast_ink")
                        if vx == cx or vy == wy:
                            vc.fill_box(vx, vy, wz - 1, vx + 1, vy + 1, wz, "oak_mid")
                    elif dist <= pr + 1.0:
                        vc.fill_box(vx, vy, wz - 1, vx + 1, vy + 1, wz + 2 * sz if sz > 0 else wz + 2, "walnut_timber")
                        if sz > 0:
                            vc.fill_box(vx, vy, wz - 1, vx + 1, vy + 1, wz + 2, "walnut_timber")
                        else:
                            vc.fill_box(vx, vy, wz - 2, vx + 1, vy + 1, wz + 1, "walnut_timber")
        else:
            wx = cx + int(round(r_at_y)) * sx
            for vz in range(cz - pr - 2, cz + pr + 3):
                for vy in range(wy - pr - 2, wy + pr + 3):
                    dist = math.hypot(vz - cz, vy - wy)
                    if dist <= pr - 1.5:
                        vc.carve_box(wx - 2, vy, vz, wx + 3, vy + 1, vz + 1)
                        vc.fill_box(wx - 3 if sx > 0 else wx + 2, vy, vz, wx - 2 if sx > 0 else wx + 3, vy + 1, vz + 1, "slate_charcoal")
                        vc.fill_box(wx - 4 if sx > 0 else wx + 3, vy, vz, wx - 3 if sx > 0 else wx + 4, vy + 1, vz + 1, "roast_ink")
                        if vz == cz or vy == wy:
                            vc.fill_box(wx - 1, vy, vz, wx + 1, vy + 1, vz + 1, "oak_mid")
                    elif dist <= pr + 1.0:
                        if sx > 0:
                            vc.fill_box(wx - 1, vy, vz, wx + 2, vy + 1, vz + 1, "walnut_timber")
                        else:
                            vc.fill_box(wx - 2, vy, vz, wx + 1, vy + 1, vz + 1, "walnut_timber")

    # 4. Wooden wrap-around ring balcony / gallery (y = balcony_y .. balcony_y + 12)
    r_deck_in = r_top - 2.0
    r_deck_out = r_top + 9.0  # ~44 voxels
    # Support brackets every 30 deg
    for deg in range(0, 360, 30):
        rad_a = math.radians(deg)
        ca, sa = math.cos(rad_a), math.sin(rad_a)
        vc.draw_line_3d(
            (cx + ca * (r_deck_in - 1), balcony_y - 5, cz + sa * (r_deck_in - 1)),
            (cx + ca * (r_deck_out - 1), balcony_y, cz + sa * (r_deck_out - 1)),
            0.9,
            "walnut_timber",
        )
    # Balcony floor deck
    deck_mask = (rad >= r_deck_in) & (rad <= r_deck_out)
    plank_ring = np.where((ang * 12).astype(np.int32) % 2 == 0, vc.c("oak_mid"), vc.c("oak_light")).astype(np.int16)
    for y in range(balcony_y, balcony_y + 3):
        vc.grid[:, y, :][deck_mask] = plank_ring[deck_mask] if y == balcony_y + 2 else vc.c("walnut_timber")
    # Balustrade posts every 15 deg + continuous top handrail
    for deg in range(0, 360, 15):
        rad_a = math.radians(deg)
        px = cx + math.cos(rad_a) * (r_deck_out - 1.2)
        pz = cz + math.sin(rad_a) * (r_deck_out - 1.2)
        vc.fill_box(int(round(px)) - 1, balcony_y + 3, int(round(pz)) - 1, int(round(px)) + 1, balcony_y + 11, int(round(pz)) + 1, "oak_mid")
    rail_mask = (rad >= r_deck_out - 2.2) & (rad <= r_deck_out)
    for y in range(balcony_y + 11, balcony_y + 13):
        vc.grid[:, y, :][rail_mask] = vc.c("walnut_timber")

    # 5. Conical terracotta tiled roof (y = roof_base_y .. roof_top_y)
    # Exposed rafter tails under eaves
    for deg in range(0, 360, 20):
        rad_a = math.radians(deg)
        ca, sa = math.cos(rad_a), math.sin(rad_a)
        vc.draw_line_3d(
            (cx + ca * (r_top - 2), roof_base_y - 1, cz + sa * (r_top - 2)),
            (cx + ca * (eave_r - 1), roof_base_y - 1, cz + sa * (eave_r - 1)),
            0.8,
            "walnut_timber",
        )
    for y in range(roof_base_y, roof_top_y + 1):
        t = (y - roof_base_y) / max(1.0, roof_top_y - roof_base_y)
        r_cone = eave_r * (1.0 - t) + 2.5 * t
        # Stepped horizontal shingle rim every 5 voxels
        if (y - roof_base_y) % 5 == 0 and y < roof_top_y - 2:
            r_cone += 0.9
        # Radial barrel tile ribs (24 ribs around circumference)
        rib_bump = 0.7 * (np.cos(ang * 24.0) > 0.35).astype(np.float32)
        r_eff = r_cone + rib_bump
        shell = rad <= r_eff
        tier = (y - roof_base_y) // 5
        tile_id = np.floor((ang + math.pi) / (2.0 * math.pi) * 24.0).astype(np.int32)
        htile = _hash_3d(tile_id, np.array([[tier]]), np.array([[0]]), vc.seed + 303)
        tcols = roof_pids[htile % len(roof_pids)]
        # Highlight bottom rim of each shingle tier slightly darker for stepped relief
        if (y - roof_base_y) % 5 == 0:
            tcols = np.where((htile % 2) == 0, vc.c("terracotta_dark"), tcols)
        vc.grid[:, y, :][shell] = tcols[shell]

    # 6. Golden windbell spire on top (y = roof_top_y .. 154 -> height 155 voxels = 6.20m)
    vc.fill_box(cx - 3, roof_top_y - 2, cz - 3, cx + 3, roof_top_y + 2, cz + 3, "brass_gold")
    vc.fill_box(cx - 2, roof_top_y + 2, cz - 2, cx + 2, 150, cz + 2, "brass_gold")
    vc.fill_box(cx - 1, 150, cz - 1, cx + 1, 154, cz + 1, "bakery_amber")
    vc.fill_box(cx, 154, cz, cx + 1, 155, cz + 1, "sunflower_yellow")
    # Windbell crossbar & hanging twin brass bells
    vc.fill_box(cx - 6, 149, cz - 1, cx + 7, 151, cz + 1, "brass_gold")
    for bx_bell in (cx - 5, cx + 4):
        vc.fill_box(bx_bell, 145, cz - 1, bx_bell + 3, 149, cz + 2, "bakery_amber")
        vc.fill_box(bx_bell + 1, 144, cz, bx_bell + 2, 145, cz + 1, "sunflower_yellow")

    # 7. Mechanical axle hub housing on +Z upper front (protruding past roof eaves!)
    hub_z_end = cz + hub_front_z_off  # 52 + 52 = 104
    # Dormer housing linking from inside cone (cz+24) forward to cz+48
    vc.fill_box(cx - 7, hub_y - 7, cz + 22, cx + 7, hub_y + 7, hub_z_end - 4, "walnut_timber")
    vc.fill_plaster_box(cx - 6, hub_y - 6, cz + 23, cx + 6, hub_y + 6, hub_z_end - 5, "plaster_warm")
    # Pitched small gable rooflet over hub housing
    for dy in range(0, 7):
        span_x = 8 - dy
        vc.fill_box(cx - span_x, hub_y + 7 + dy, cz + 20, cx + span_x, hub_y + 8 + dy, hub_z_end - 3, "terracotta_mid" if dy % 2 == 0 else "terracotta_dark")
    # Heavy circular iron/timber axle socket projecting to hub_z_end
    for vx in range(cx - 5, cx + 6):
        for vy in range(hub_y - 5, hub_y + 6):
            d_hub = math.hypot(vx + 0.5 - cx, vy + 0.5 - hub_y)
            if d_hub <= 4.6:
                vc.fill_box(vx, vy, hub_z_end - 5, vx + 1, vy + 1, hub_z_end, "slate_charcoal" if d_hub <= 2.5 else "walnut_timber")
    # Inner socket rim at z = hub_z_end - 1..hub_z_end
    vc.fill_box(cx - 2, hub_y - 2, hub_z_end - 2, cx + 2, hub_y + 2, hub_z_end, "roast_ink")

    hub_local_pos = vc.to_meters(float(cx), float(hub_y), float(hub_z_end))
    colliders = [
        vc.box_to_collider("tower_body", cx - 44, 0, cz - 44, cx + 44, roof_base_y, cz + 44, "solid"),
    ]
    return vc, {
        "hub_local_pos": hub_local_pos,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


def build_windmill_blades(spec: dict[str, Any], palette: PaletteV5) -> tuple[VoxelCanvas, dict[str, Any]]:
    p = spec["params"]
    diam = int(p["diameter_vox"])  # 96 -> use odd 97 so center voxel (48,48) sits exactly at [0,0]
    w = diam + 1 if diam % 2 == 0 else diam + 2  # 97
    h = w
    d = 12
    # Center pivot at (48.5, 48.5, 3.0) -> exact symmetry in X and Y around [0,0]!
    cx, cy, cz_hub = w // 2, h // 2, 3
    vc = VoxelCanvas(w, h, d, palette, seed=spec["seed"], origin_voxel=(cx + 0.5, cy + 0.5, float(cz_hub)))

    r_hub = int(p["hub_radius_vox"])  # 7
    sail_r0 = int(p["sail_start_r_vox"])  # 11
    sail_r1 = int(p["sail_end_r_vox"])    # 47 (radius 48 from center -> 96 vox diameter)
    bw = int(p["blade_width_vox"])        # 15
    half_bw = bw // 2                     # 7
    step = int(p["lattice_step_vox"])     # 6
    cap_protrude = int(p["hub_cap_protrude_vox"])

    # Rear axle peg (z = 0..3) sockets cleanly into tower hub
    for dx in range(-3, 4):
        for dy in range(-3, 4):
            if dx * dx + dy * dy <= 7.5:
                vc.fill_box(cx + dx, cy + dy, 0, cx + dx + 1, cy + dy + 1, 3, "slate_charcoal")

    # Central circular hub disc (z = 2..6) + iron rim + brass rivets + +Z hub cap (z = 6..3+cap_protrude)
    for dx in range(-r_hub - 1, r_hub + 2):
        for dy in range(-r_hub - 1, r_hub + 2):
            dist = math.hypot(dx, dy)
            if dist <= r_hub:
                vc.fill_box(cx + dx, cy + dy, 2, cx + dx + 1, cy + dy + 1, 6, "walnut_timber")
                if dist >= r_hub - 1.4:
                    vc.fill_box(cx + dx, cy + dy, 3, cx + dx + 1, cy + dy + 1, 6, "slate_charcoal")
            if dist <= 4.2:
                vc.fill_box(cx + dx, cy + dy, 6, cx + dx + 1, cy + dy + 1, 6 + cap_protrude - 2, "oak_mid")
            if dist <= 2.4:
                vc.fill_box(cx + dx, cy + dy, 6 + cap_protrude - 2, cx + dx + 1, cy + dy + 1, 6 + cap_protrude, "brass_gold")
    # Four brass rivets on hub
    for rx, ry in ((-4, -4), (4, -4), (-4, 4), (4, 4)):
        vc.fill_box(cx + rx, cy + ry, 6, cx + rx + 1, cy + ry + 1, 7, "brass_gold")

    # 4 crossed wings (+X, -X, +Y, -Y)
    dirs = [(1, 0), (-1, 0), (0, 1), (0, -1)]
    for ux, uy in dirs:
        vx, vy = -uy, ux  # perpendicular unit vector
        for r in range(4, sail_r1 + 1):
            # Main heavy central timber spar
            for off in (-1, 0, 1):
                px = cx + ux * r + vx * off
                py = cy + uy * r + vy * off
                vc.fill_box(px, py, 2, px + 1, py + 1, 6, "walnut_timber")

            if r >= sail_r0:
                is_cross_bar = ((r - sail_r0) % step == 0) or (r == sail_r1)
                for off in range(-half_bw, half_bw + 1):
                    px = cx + ux * r + vx * off
                    py = cy + uy * r + vy * off
                    is_outer_rail = abs(off) == half_bw
                    is_inner_rib = abs(off) == (half_bw // 2)
                    if is_outer_rail or is_cross_bar or is_inner_rib:
                        vc.fill_box(px, py, 2, px + 1, py + 1, 6, "oak_mid" if not is_outer_rail else "walnut_timber")
                    elif abs(off) > 1:
                        # Recessed cream canvas sail at z = 3..5 (1 voxel recessed behind timber lattice at z = 5!)
                        scol = "plaster_warm" if ((r + abs(off)) % 7 == 0) else "plaster_cream"
                        vc.fill_box(px, py, 3, px + 1, py + 1, 5, scol)

    return vc, {
        "hub_local_pos": [0.0, 0.0, 0.0],
        "chimney_top_pos": None,
        "collider_boxes": [],
    }


def build_bakery(spec: dict[str, Any], palette: PaletteV5) -> tuple[VoxelCanvas, dict[str, Any]]:
    p = spec["params"]
    w = int(p["width_vox"])   # 120 (4.80m)
    h = int(p["height_vox"])  # 110 (4.40m)
    d = int(p["depth_vox"])   # 88  (3.52m)
    vc = VoxelCanvas(w, h, d, palette, seed=spec["seed"], origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # Main body sits centered horizontally in X, shifted slightly toward -Z so +Z awning fits cleanly inside D=88
    bx0, bx1 = 6, 114     # 108 voxels wide (leaves room for chimney on left x=0..8)
    bz0, bz1 = 8, 72      # 64 voxels deep (awning extends from z=72 to z=87!)
    plinth_h = int(p["plinth_h_vox"])          # 10
    gf_h = int(p["ground_floor_h_vox"])        # 54
    wall_top = int(p["upper_wall_top_vox"])    # 80
    ridge_y = int(p["roof_ridge_y_vox"])       # 106

    # 1. Stone masonry plinth + warm plaster upper walls
    vc.fill_stone_box(bx0, 0, bz0, bx1, plinth_h, bz1, ["stone_cool_mid", "sandstone_warm", "paver_mid"], block_w=7, block_h=4, grout_prob=0.35)
    vc.fill_box(bx0 - 1, plinth_h - 1, bz0 - 1, bx1 + 1, plinth_h + 1, bz1 + 1, "paver_mid")
    vc.fill_plaster_box(bx0, plinth_h + 1, bz0, bx1, wall_top, bz1, "plaster_cream", "plaster_warm")

    # 2. Outward-protruding (+1 voxel) half-timber framing
    for y in (plinth_h + 1, gf_h - 2, gf_h - 1, wall_top - 2, wall_top - 1):
        vc.fill_box(bx0 - 1, y, bz0 - 1, bx1 + 1, y + 1, bz1 + 1, "walnut_timber" if y != gf_h - 2 else "oak_mid")
    # Vertical corner posts (only at corners!) & front/back bay posts (preserving +X/-X cream plaster walls!)
    for cz_post in (bz0 - 1, bz1 - 2):
        vc.fill_box(bx0 - 1, plinth_h, cz_post, bx0 + 2, wall_top, cz_post + 3, "walnut_timber")
        vc.fill_box(bx1 - 2, plinth_h, cz_post, bx1 + 1, wall_top, cz_post + 3, "walnut_timber")
    mid_post_x = (bx0 + bx1) // 2 + 12
    vc.fill_box(mid_post_x - 1, plinth_h, bz0 - 1, mid_post_x + 2, wall_top, bz0 + 1, "walnut_timber")
    vc.fill_box(mid_post_x - 1, plinth_h, bz1 - 1, mid_post_x + 2, wall_top, bz1 + 1, "walnut_timber")
    # Side wall center vertical timber post
    mid_side_z = (bz0 + bz1) // 2
    vc.fill_box(bx0 - 1, plinth_h, mid_side_z - 1, bx0 + 1, wall_top, mid_side_z + 2, "walnut_timber")
    vc.fill_box(bx1 - 1, plinth_h, mid_side_z - 1, bx1 + 1, wall_top, mid_side_z + 2, "walnut_timber")
    # Diagonal half-timber knee braces on upper floor + side walls
    for z_face in (bz0 - 1, bz1):
        vc.draw_line_3d((bx0 + 1, gf_h, z_face), (bx0 + 12, wall_top - 2, z_face), 0.7, "walnut_timber")
        vc.draw_line_3d((bx1 - 2, gf_h, z_face), (bx1 - 13, wall_top - 2, z_face), 0.7, "walnut_timber")
        vc.draw_line_3d((66, gf_h, z_face), (56, wall_top - 2, z_face), 0.7, "walnut_timber")
    for x_face in (bx0 - 1, bx1):
        vc.draw_line_3d((x_face, gf_h, bz0 + 1), (x_face, gf_h + 16, bz0 + 17), 0.7, "walnut_timber")
        vc.draw_line_3d((x_face, gf_h, bz1 - 2), (x_face, gf_h + 16, bz1 - 18), 0.7, "walnut_timber")

    # 3. Ground floor left: Bakery open display counter & golden baguettes/loaves under awning
    shop_x0, shop_x1 = bx0 + 5, 76
    # Carve dark cozy shop recess
    vc.carve_box(shop_x0, 2, bz1 - 12, shop_x1, 42, bz1 + 1)
    vc.fill_box(shop_x0 - 1, 2, bz1 - 14, shop_x1 + 1, 43, bz1 - 12, "umber_shadow")
    vc.fill_box(shop_x0, 2, bz1 - 12, shop_x0 + 2, 42, bz1, "walnut_timber")
    vc.fill_box(shop_x1 - 2, 2, bz1 - 12, shop_x1, 42, bz1, "walnut_timber")
    # Wooden counter front & proud counter top
    for cx in range(shop_x0, shop_x1):
        pcol = "walnut_timber" if cx % 4 == 0 else "oak_mid"
        vc.fill_box(cx, 0, bz1 - 3, cx + 1, 18, bz1 + 1, pcol)
    vc.fill_box(shop_x0 - 1, 18, bz1 - 4, shop_x1 + 1, 20, bz1 + 3, "oak_light")

    # Tiered display shelves inside bakery + golden baguettes & boules on counter and shelves!
    for sy in (26, 34):
        vc.fill_box(shop_x0 + 2, sy, bz1 - 11, shop_x1 - 2, sy + 2, bz1 - 4, "oak_mid")
    # Round golden bread loaves & crusty baguettes on counter (y=20) and shelf (y=28, 36)
    for bx_pos in range(shop_x0 + 4, shop_x1 - 6, 9):
        # Counter round loaves & wicker tray
        vc.fill_box(bx_pos, 20, bz1 - 2, bx_pos + 6, 21, bz1 + 2, "oak_mid")
        vc.fill_box(bx_pos + 1, 21, bz1 - 1, bx_pos + 5, 24, bz1 + 2, "bakery_amber")
        vc.fill_box(bx_pos + 2, 24, bz1, bx_pos + 4, 25, bz1 + 1, "brass_gold")
    # Angled crusty baguettes standing in barrel baskets on middle & upper shelves
    for bx_pos in range(shop_x0 + 5, shop_x1 - 6, 7):
        vc.draw_line_3d((bx_pos, 28, bz1 - 7), (bx_pos + 2, 33, bz1 - 5), 1.1, "bakery_amber")
        vc.draw_line_3d((bx_pos + 1, 30, bz1 - 6), (bx_pos + 2, 32, bz1 - 5), 0.7, "brass_gold")
        vc.fill_box(bx_pos - 1, 36, bz1 - 8, bx_pos + 4, 39, bz1 - 5, "chestnut_bright" if bx_pos % 2 == 0 else "bakery_amber")
        vc.fill_box(bx_pos, 39, bz1 - 7, bx_pos + 3, 40, bz1 - 6, "brass_gold")

    # 4. Wavy Red & Cream Striped Awning above bakery counter (y=42..53, z=bz1..bz1+14)
    stripe_w = int(p["awning_stripe_vox"])  # 6
    proj = int(p["awning_proj_vox"])        # 14
    for dz in range(0, proj):
        z = bz1 + dz
        drop = int(round((dz / max(1, proj - 1)) * 10.0))
        ay = 52 - drop
        for x in range(shop_x0 - 3, shop_x1 + 3):
            stripe = ((x - (shop_x0 - 3)) // stripe_w) % 2 == 0
            col = "crimson_ribbon" if stripe else "plaster_cream"
            # Subtle 1-voxel corrugated wave across awning slope
            wave_y = ay + (1 if ((x - (shop_x0 - 3)) % stripe_w) in (2, 3) else 0)
            vc.fill_box(x, wave_y, z, x + 1, wave_y + 2, z + 1, col)
            if dz == proj - 1:
                # Scalloped wavy front valance hanging 3-4 voxels
                scallop = 3 + (1 if ((x - (shop_x0 - 3)) % stripe_w) in (1, 2, 3, 4) else 0)
                val_col = "terracotta_dark" if stripe else "plaster_warm"
                vc.fill_box(x, wave_y - scallop, z, x + 1, wave_y, z + 1, val_col)
    # Timber awning support brackets
    for br_x in (shop_x0 - 2, shop_x1 + 1):
        vc.draw_line_3d((br_x, 37, bz1), (br_x, 42, bz1 + proj - 3), 0.7, "walnut_timber")

    # 5. Ground floor right: Shop door + brass knob + wooden crate
    door_cx = 95
    vc.stamp_door_z(door_cx, 2, bz1 - 1, +1, width=18, height=40, arched=False, frame_col="walnut_timber", step=True)
    # Small wooden crate to right of door
    vc.fill_box(107, 0, bz1, 117, 10, bz1 + 9, "oak_mid")
    vc.fill_box(108, 1, bz1 + 1, 116, 9, bz1 + 8, "oak_light")
    vc.fill_box(107, 0, bz1, 117, 2, bz1 + 9, "walnut_timber")
    vc.fill_box(107, 8, bz1, 117, 10, bz1 + 9, "walnut_timber")

    # 6. Second floor windows with flower boxes (pink & yellow blooms)
    vc.stamp_window_z(36, 59, bz1 - 1, +1, width=14, height=14, shutters=True, flower_box=True)
    vc.stamp_window_z(88, 59, bz1 - 1, +1, width=14, height=14, shutters=True, flower_box=True)
    # Side windows
    vc.stamp_window_x(40, 58, bx1 - 1, +1, width=12, height=13, shutters=True)
    vc.stamp_window_x(40, 24, bx1 - 1, +1, width=12, height=14, shutters=True)

    # 7. Stepped terracotta pitched roof (ridge along X)
    vc.build_pitched_roof_x(bx0, bx1, bz0, bz1, eave_y=wall_top - 1, ridge_y=ridge_y, overhang_x=4, overhang_z=4)

    # 8. Side masonry stone chimney on left (-X) rising to y = 110 (4.40m)
    ch_x0, ch_x1 = 1, 12
    ch_z0, ch_z1 = 34, 46
    ch_top = int(p["chimney_top_y_vox"])  # 110
    vc.fill_stone_box(ch_x0, 0, ch_z0, ch_x1, ch_top - 4, ch_z1, ["stone_cool_mid", "paver_mid", "sandstone_warm"], block_w=4, block_h=3, grout_prob=0.4)
    # Stepped stone corbel cap
    vc.fill_box(ch_x0 - 1, ch_top - 4, ch_z0 - 1, ch_x1 + 1, ch_top - 2, ch_z1 + 1, "paver_light")
    vc.fill_box(ch_x0, ch_top - 2, ch_z0, ch_x1, ch_top, ch_z1, "stone_cool_mid")
    # Dark hollow flue opening inside chimney top
    vc.carve_box(ch_x0 + 3, ch_top - 4, ch_z0 + 3, ch_x1 - 3, ch_top, ch_z1 - 3)
    vc.fill_box(ch_x0 + 3, ch_top - 5, ch_z0 + 3, ch_x1 - 3, ch_top - 4, ch_z1 - 3, "roast_ink")

    chimney_top_pos = vc.to_meters((ch_x0 + ch_x1) * 0.5, float(ch_top), (ch_z0 + ch_z1) * 0.5)
    colliders = [
        vc.box_to_collider("bakery_main", bx0, 0, bz0, bx1, wall_top, bz1, "solid"),
        vc.box_to_collider("bakery_counter_awning", shop_x0 - 1, 0, bz1, shop_x1 + 1, 20, bz1 + 3, "solid"),
        vc.box_to_collider("bakery_chimney", ch_x0, 0, ch_z0, ch_x1, ch_top, ch_z1, "solid"),
    ]
    return vc, {
        "hub_local_pos": None,
        "chimney_top_pos": chimney_top_pos,
        "collider_boxes": colliders,
    }


def build_west_house(spec: dict[str, Any], palette: PaletteV5) -> tuple[VoxelCanvas, dict[str, Any]]:
    p = spec["params"]
    w = int(p["width_vox"])   # 110 (4.40m)
    h = int(p["height_vox"])  # 110 (4.40m)
    d = int(p["depth_vox"])   # 85  (3.40m)
    vc = VoxelCanvas(w, h, d, palette, seed=spec["seed"], origin_voxel=(w * 0.5, 0.0, d * 0.5))

    plinth_h = int(p["plinth_h_vox"])  # 10
    eave_y = int(p["eave_y_vox"])      # 74
    ridge_y = int(p["ridge_y_vox"])    # 108

    # Main back hall [6..104] x [8..52]
    mx0, mx1, mz0, mz1 = 6, 104, 8, 52
    vc.fill_stone_box(mx0, 0, mz0, mx1, plinth_h, mz1, ["stone_cool_mid", "sandstone_warm", "paver_mid"], block_w=6, block_h=4, grout_prob=0.35)
    vc.fill_plaster_box(mx0, plinth_h, mz0, mx1, eave_y, mz1, "plaster_cream", "plaster_warm")

    # Projecting front gable wing on left-front [10..68] x [48..76]
    gx0, gx1, gz0, gz1 = 10, 68, 48, 76
    vc.fill_stone_box(gx0, 0, gz0, gx1, plinth_h, gz1, ["stone_cool_mid", "sandstone_warm", "paver_mid"], block_w=6, block_h=4, grout_prob=0.35)
    vc.fill_plaster_box(gx0, plinth_h, gz0, gx1, 52, gz1, "plaster_cream", "plaster_warm")

    # Half-timber framing on main hall & front wing (corner posts strictly on corners to keep +X/-X plaster clean!)
    for y in (plinth_h, 42, 43, eave_y - 2):
        vc.fill_box(mx0 - 1, y, mz0 - 1, mx1 + 1, y + 1, mz1 + 1, "walnut_timber")
    for y in (plinth_h, 42, 51):
        vc.fill_box(gx0 - 1, y, gz0, gx1 + 1, y + 1, gz1 + 1, "walnut_timber")
    # Corner posts on main hall & front wing
    for cz_p in (mz0 - 1, mz1 - 2):
        vc.fill_box(mx0 - 1, plinth_h, cz_p, mx0 + 2, eave_y, cz_p + 3, "walnut_timber")
        vc.fill_box(mx1 - 2, plinth_h, cz_p, mx1 + 1, eave_y, cz_p + 3, "walnut_timber")
    # Side half-timber diagonal braces on +X wall of main hall
    vc.draw_line_3d((mx1, plinth_h, mz0 + 2), (mx1, 42, mz0 + 16), 0.7, "walnut_timber")
    vc.draw_line_3d((mx1, 43, mz1 - 2), (mx1, eave_y - 2, mz1 - 16), 0.7, "walnut_timber")
    # Front wing corner posts & center divider post on +Z face only
    vc.fill_box(gx0 - 1, plinth_h, gz1 - 2, gx0 + 2, 52, gz1 + 1, "walnut_timber")
    vc.fill_box(gx1 - 2, plinth_h, gz1 - 2, gx1 + 1, 52, gz1 + 1, "walnut_timber")
    vc.fill_box((gx0 + gx1) // 2 - 1, plinth_h, gz1 - 1, (gx0 + gx1) // 2 + 2, 52, gz1 + 1, "walnut_timber")
    # Side window on main hall +X wall
    vc.stamp_window_x((mz0 + mz1) // 2, 48, mx1 - 1, +1, width=11, height=12, shutters=True)

    # Main pitched roof along X
    vc.build_pitched_roof_x(mx0, mx1, mz0, mz1, eave_y=eave_y - 1, ridge_y=ridge_y, overhang_x=4, overhang_z=4)

    # Projecting front gable pitched roof along Z (ridge running Z from gz0-12 to gz1+3!)
    g_mid_x = (gx0 + gx1) * 0.5
    g_half = (gx1 - gx0) * 0.5
    g_eave = 52
    g_ridge = 82
    g_slope = g_ridge - g_eave
    for x in range(gx0, gx1):
        frac = 1.0 - abs((x + 0.5) - g_mid_x) / g_half
        top_y = g_eave + int(round(frac * g_slope))
        if top_y > g_eave:
            vc.fill_plaster_box(x, g_eave, gz0 - 10, x + 1, top_y, gz1, "plaster_cream")
            # Timber framing inside front gable triangle
            if abs((x + 0.5) - g_mid_x) < 1.5:
                vc.fill_box(x, g_eave, gz1, x + 1, top_y, gz1 + 1, "walnut_timber")
    vc.draw_line_3d((g_mid_x, g_eave, gz1), (gx0 + 6, (g_eave + g_ridge) // 2, gz1), 0.7, "walnut_timber")
    vc.draw_line_3d((g_mid_x, g_eave, gz1), (gx1 - 6, (g_eave + g_ridge) // 2, gz1), 0.7, "walnut_timber")
    # Front gable roof tiles
    for x in range(gx0 - 4, gx1 + 4):
        dist_m = abs((x + 0.5) - g_mid_x)
        frac = 1.0 - dist_m / g_half
        by = g_eave + int(round(frac * g_slope))
        rstep = int(round(dist_m)) // 3
        for z in range(gz0 - 16, gz1 + 4):
            rib = (z % 4 == 0)
            is_front = z >= gz1 + 2
            col = "walnut_timber" if is_front else ("terracotta_bright" if (z + rstep) % 5 == 0 else ("terracotta_dark" if rstep % 3 == 0 else "terracotta_mid"))
            vc.fill_box(x, by - 1, z, x + 1, by + (3 if rib else 2), z + 1, col)
    vc.fill_box(int(g_mid_x) - 2, g_ridge + 1, gz0 - 16, int(g_mid_x) + 2, g_ridge + 4, gz1 + 4, "terracotta_dark")

    # Two square latticed windows on front gable wing
    vc.stamp_window_z(24, 20, gz1 - 1, +1, width=12, height=13, shutters=True, flower_box=False)
    vc.stamp_window_z(54, 20, gz1 - 1, +1, width=12, height=13, shutters=True, flower_box=False)
    # Side porch & wooden door on right face of front wing (+X at gx1) and front of main hall (+Z at mz1)
    vc.stamp_door_z(84, 2, mz1 - 1, +1, width=16, height=36, arched=False, frame_col="walnut_timber", step=True)
    # Small timber porch canopy over front-right doorway
    for dz in range(0, 11):
        vc.fill_box(72, 43 - dz // 2, mz1 + dz, 96, 45 - dz // 2, mz1 + dz + 1, "terracotta_mid" if dz % 2 == 0 else "terracotta_dark")
    vc.fill_box(73, 0, mz1 + 8, 75, 40, mz1 + 10, "walnut_timber")
    vc.fill_box(93, 0, mz1 + 8, 95, 40, mz1 + 10, "walnut_timber")
    # Upper window on main hall right side
    vc.stamp_window_z(84, 52, mz1 - 1, +1, width=12, height=13, shutters=True, flower_box=True)

    # Attached stone flowerbed along front-left base (z = gz1..gz1+8)
    fb_z0, fb_z1 = gz1, min(d, gz1 + 8)
    vc.fill_stone_box(gx0 - 4, 0, fb_z0, gx1 + 2, 8, fb_z1, ["paver_mid", "stone_cool_mid", "sandstone_warm"], block_w=5, block_h=3, grout_prob=0.4)
    vc.fill_box(gx0 - 3, 7, fb_z0 + 1, gx1 + 1, 9, fb_z1 - 1, "walnut_timber")
    for fx in range(gx0 - 2, gx1, 2):
        for fz in range(fb_z0 + 1, fb_z1 - 1):
            h = int(_hash_3d(np.array([fx]), np.array([8]), np.array([fz]), vc.seed + 77)[0])
            vc.fill_box(fx, 9, fz, fx + 2, 11 + (h % 3), fz + 1, "meadow_mid" if h % 2 == 0 else "leaf_forest")
            if h % 3 == 0:
                vc.fill_box(fx, 11 + (h % 3), fz, fx + 1, 12 + (h % 3), fz + 1, "flower_pink" if h % 2 == 0 else "sunflower_yellow")

    colliders = [
        vc.box_to_collider("west_house_main", mx0, 0, mz0, mx1, eave_y, mz1, "solid"),
        vc.box_to_collider("west_house_wing_flowerbed", gx0 - 4, 0, gz0, gx1 + 2, 52, fb_z1, "solid"),
    ]
    return vc, {
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


def build_bg_cottage(spec: dict[str, Any], palette: PaletteV5) -> tuple[VoxelCanvas, dict[str, Any]]:
    p = spec["params"]
    w = int(p["width_vox"])   # 90 (3.60m)
    h = int(p["height_vox"])  # 90 (3.60m)
    d = int(p["depth_vox"])   # 75 (3.00m)
    vc = VoxelCanvas(w, h, d, palette, seed=spec["seed"], origin_voxel=(w * 0.5, 0.0, d * 0.5))

    bx0, bx1, bz0, bz1 = 8, 82, 10, 62
    stone_h = int(p["stone_h_vox"])  # 32
    eave_y = int(p["eave_y_vox"])    # 60
    ridge_y = int(p["ridge_y_vox"])  # 88

    vc.fill_stone_box(bx0, 0, bz0, bx1, stone_h, bz1, ["stone_cool_mid", "sandstone_warm", "paver_mid"], block_w=6, block_h=4, grout_prob=0.35)
    vc.fill_plaster_box(bx0, stone_h, bz0, bx1, eave_y, bz1, "plaster_cream", "plaster_warm")

    for y in (stone_h, eave_y - 2):
        vc.fill_box(bx0 - 1, y, bz0 - 1, bx1 + 1, y + 1, bz1 + 1, "walnut_timber")
    for cz_p in (bz0 - 1, bz1 - 2):
        vc.fill_box(bx0 - 1, stone_h, cz_p, bx0 + 2, eave_y, cz_p + 3, "walnut_timber")
        vc.fill_box(bx1 - 2, stone_h, cz_p, bx1 + 1, eave_y, cz_p + 3, "walnut_timber")
    vc.draw_line_3d((bx1, stone_h, bz0 + 2), (bx1, eave_y - 2, bz0 + 16), 0.7, "walnut_timber")
    vc.draw_line_3d((bx1, stone_h, bz1 - 2), (bx1, eave_y - 2, bz1 - 16), 0.7, "walnut_timber")

    vc.stamp_door_z(28, 2, bz1 - 1, +1, width=15, height=34, arched=False, frame_col="walnut_timber", step=True)
    vc.stamp_window_z(60, 18, bz1 - 1, +1, width=12, height=13, shutters=True, flower_box=False)
    vc.stamp_window_z(45, 41, bz1 - 1, +1, width=12, height=12, shutters=True, flower_box=True)
    vc.build_pitched_roof_x(bx0, bx1, bz0, bz1, eave_y=eave_y - 1, ridge_y=ridge_y, overhang_x=4, overhang_z=4)

    # Small side chimney
    vc.fill_stone_box(bx1 - 4, 0, 28, bx1 + 4, ridge_y - 2, 36, ["stone_cool_mid", "paver_mid"], block_w=4, block_h=3, grout_prob=0.35)
    vc.fill_box(bx1 - 5, ridge_y - 4, 27, bx1 + 5, ridge_y - 2, 37, "paver_light")

    colliders = [vc.box_to_collider("bg_cottage_body", bx0, 0, bz0, bx1, eave_y, bz1, "solid")]
    return vc, {
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


def build_north_gate(spec: dict[str, Any], palette: PaletteV5) -> tuple[VoxelCanvas, dict[str, Any]]:
    p = spec["params"]
    w = int(p["width_vox"])               # 170 (6.80m)
    h = int(p["height_vox"])              # 120 (4.80m)
    wall_d = int(p["wall_depth_vox"])     # 35  (1.40m)
    pier_d = int(p["pier_depth_vox"])     # 41  (1.64m)
    d = pier_d + 8                        # 49  (room for +Z banner/torches & proud arch stones)
    vc = VoxelCanvas(w, h, d, palette, seed=spec["seed"], origin_voxel=(w * 0.5, 0.0, d * 0.5))

    cx, cz = w // 2, d // 2
    arch_w = int(p["arch_clear_width_vox"])    # 70 (2.80m)
    arch_h = int(p["arch_clear_height_vox"])   # 85 (3.40m)
    spring_y = int(p["arch_spring_y_vox"])     # 50 (2.00m)
    deck_y = int(p["deck_y_vox"])              # 98 (3.92m)
    arch_r = arch_w * 0.5                      # 35 (1.40m)

    wz0 = cz - wall_d // 2
    wz1 = wz0 + wall_d
    pz0 = cz - pier_d // 2
    pz1 = pz0 + pier_d

    # Gatehouse center piers flanking the 70-voxel opening:
    # Opening x in [cx - 35, cx + 35) -> [50, 120) (exact width = 70 voxels = 2.80m)
    open_x0 = cx - arch_w // 2
    open_x1 = open_x0 + arch_w
    pier_l0, pier_l1 = open_x0 - 20, open_x0
    pier_r0, pier_r1 = open_x1, open_x1 + 20

    # 1. Flanking stone curtain walls (outer wings)
    vc.fill_stone_box(0, 0, wz0, pier_l0, deck_y, wz1, ["paver_mid", "sandstone_warm", "paver_light", "stone_cool_mid"], block_w=8, block_h=5, grout_prob=0.38)
    vc.fill_stone_box(pier_r1, 0, wz0, w, deck_y, wz1, ["paver_mid", "sandstone_warm", "paver_light", "stone_cool_mid"], block_w=8, block_h=5, grout_prob=0.38)
    # Plinth base + belt course molding on wings
    vc.fill_stone_box(0, 0, wz0 - 1, pier_l0, 10, wz1 + 1, ["stone_cool_mid", "sandstone_warm"], block_w=7, block_h=4)
    vc.fill_stone_box(pier_r1, 0, wz0 - 1, w, 10, wz1 + 1, ["stone_cool_mid", "sandstone_warm"], block_w=7, block_h=4)
    vc.fill_box(0, 90, wz0 - 1, pier_l0, 93, wz1 + 1, "paver_light")
    vc.fill_box(pier_r1, 90, wz0 - 1, w, 93, wz1 + 1, "paver_light")

    # 2. Central gatehouse block (spanning pier_l0..pier_r1, thicker pier_d)
    vc.fill_stone_box(pier_l0, 0, pz0, pier_r1, deck_y + 4, pz1, ["paver_light", "paver_mid", "sandstone_warm"], block_w=8, block_h=5, grout_prob=0.32)
    vc.fill_stone_box(pier_l0, 0, pz0 - 1, pier_r1, 10, pz1 + 1, ["stone_cool_mid", "sandstone_warm"], block_w=7, block_h=4)
    vc.fill_box(pier_l0 - 1, 92, pz0 - 1, pier_r1 + 1, 95, pz1 + 1, "paver_light")

    # 3. Carve TRUE passable semicircular stone arch opening (70 vox = 2.80m wide, 85 vox = 3.40m tall!)
    vc.carve_box(open_x0, 0, 0, open_x1, spring_y, d)
    for vx in range(open_x0 - 8, open_x1 + 8):
        for vy in range(spring_y, arch_h + 10):
            dx = (vx + 0.5) - cx
            dy = (vy + 0.5) - spring_y
            dist = math.hypot(dx, dy)
            if dist < arch_r:
                # Carve complete clear pass-through along all Z!
                vc.carve_box(vx, vy, 0, vx + 1, vy + 1, d)
            elif dist <= arch_r + 5.5 and vy >= spring_y:
                # Protruding (+1 voxel) voussoir stone arch ring on both +Z and -Z faces
                ang = math.atan2(dy, dx)
                seg = int(round(ang * 5.0))
                vcol = "paver_light" if (seg % 2 == 0) else "sandstone_warm"
                if abs(dx) <= 4 and vy >= arch_h:
                    vcol = "paver_light"  # proud keystone
                    vc.fill_box(vx, vy, pz0 - 2, vx + 1, vy + 1, pz1 + 2, vcol)
                else:
                    vc.fill_box(vx, vy, pz0 - 1, vx + 1, vy + 1, pz1 + 1, vcol)

    # Side pier ashlar corner quoins (1 voxel proud)
    for qy in range(10, spring_y, 6):
        if (qy // 6) % 2 == 0:
            vc.fill_box(open_x0 - 5, qy, pz0 - 1, open_x0, qy + 4, pz1 + 1, "paver_light")
            vc.fill_box(open_x1, qy, pz0 - 1, open_x1 + 5, qy + 4, pz1 + 1, "paver_light")

    # 4. Crenellated battlements (merlons & embrasures) along top!
    mer_w = int(p["merlon_width_vox"])     # 16
    emb_w = int(p["embrasure_width_vox"])  # 12
    period = mer_w + emb_w
    # Outer wall parapets & merlons
    for x in range(0, w):
        in_gatehouse = (pier_l0 <= x < pier_r1)
        z_a = pz0 if in_gatehouse else wz0
        z_b = pz1 if in_gatehouse else wz1
        base_top = (deck_y + 4) if in_gatehouse else deck_y
        # Low parapet wall across embrasures
        vc.fill_stone_box(x, base_top, z_a, x + 1, base_top + 6, z_a + 6, ["paver_mid", "sandstone_warm"], block_w=6, block_h=3)
        vc.fill_stone_box(x, base_top, z_b - 6, x + 1, base_top + 6, z_b, ["paver_mid", "sandstone_warm"], block_w=6, block_h=3)
        # Tall merlons
        phase = abs(x - cx) % period
        is_merlon = (phase < mer_w // 2) or (phase >= period - mer_w // 2) if in_gatehouse else ((x % period) < mer_w)
        if is_merlon:
            m_top = h if in_gatehouse else (h - 6)
            vc.fill_stone_box(x, base_top + 6, z_a, x + 1, m_top - 2, z_a + 7, ["paver_light", "paver_mid"], block_w=6, block_h=4)
            vc.fill_stone_box(x, base_top + 6, z_b - 7, x + 1, m_top - 2, z_b, ["paver_light", "paver_mid"], block_w=6, block_h=4)
            # Overhanging merlon capstone
            vc.fill_box(x, m_top - 2, z_a - 1, x + 1, m_top, z_a + 8, "paver_light")
            vc.fill_box(x, m_top - 2, z_b - 8, x + 1, m_top, z_b + 1, "paver_light")

    # Arrow-slit recesses in wing walls
    for ax in (24, w - 24):
        vc.carve_box(ax - 1, 36, wz0, ax + 1, 62, wz1)
        vc.fill_box(ax - 1, 36, cz - 2, ax + 1, 62, cz + 2, "roast_ink")

    # 5. Blue-gold Windbell Vertical Banner on +Z front left pier (matching 2D ref!)
    ban_cx = pier_l0 + 10
    ban_z = pz1 + 1
    # Timber crossbar + iron mounts
    vc.fill_box(ban_cx - 8, 74, ban_z - 1, ban_cx + 9, 76, ban_z + 2, "walnut_timber")
    vc.fill_box(ban_cx - 9, 74, ban_z, ban_cx - 8, 76, ban_z + 2, "brass_gold")
    vc.fill_box(ban_cx + 9, 74, ban_z, ban_cx + 10, 76, ban_z + 2, "brass_gold")
    # Swallowtail banner cloth (y = 38..74)
    for by in range(38, 74):
        for bx in range(ban_cx - 6, ban_cx + 7):
            dx_b = abs(bx - ban_cx)
            if by < 45 and dx_b < (45 - by):
                continue  # V-shaped swallowtail notch at bottom
            is_border = (dx_b == 6) or (by == 73) or (by <= 45 and dx_b == (45 - by))
            col = "brass_gold" if is_border else ("royal_navy" if dx_b >= 4 else "sky_dress_blue")
            vc.fill_box(bx, by, ban_z, bx + 1, by + 1, ban_z + 1, col)
    # Golden windbell pixel emblem inside banner (y = 53..66)
    vc.fill_box(ban_cx - 2, 56, ban_z + 1, ban_cx + 3, 64, ban_z + 2, "brass_gold")
    vc.fill_box(ban_cx - 4, 54, ban_z + 1, ban_cx + 5, 57, ban_z + 2, "sunflower_yellow")
    vc.fill_box(ban_cx - 1, 64, ban_z + 1, ban_cx + 2, 66, ban_z + 2, "brass_gold")
    vc.fill_box(ban_cx, 52, ban_z + 1, ban_cx + 1, 54, ban_z + 2, "bakery_amber")

    # Iron torch sconce on right pier (+Z)
    tx = pier_r1 - 10
    vc.fill_box(tx - 1, 46, pz1, tx + 1, 56, pz1 + 3, "slate_charcoal")
    vc.fill_box(tx - 2, 56, pz1 + 1, tx + 2, 58, pz1 + 4, "slate_charcoal")
    vc.fill_box(tx - 1, 58, pz1 + 2, tx + 1, 61, pz1 + 4, "bakery_amber")
    vc.fill_box(tx, 60, pz1 + 2, tx + 1, 63, pz1 + 3, "sunflower_yellow")

    # Programmatic assertion: clear passable tunnel across ALL Z inside 2.8m x 3.4m arch!
    for vx in range(open_x0, open_x1):
        for vy in range(0, arch_h):
            if vy < spring_y:
                assert np.all(vc.grid[vx, vy, :] == -1), f"Blocked archway at vx={vx}, vy={vy}"
            else:
                dx = (vx + 0.5) - cx
                dy = (vy + 0.5) - spring_y
                if math.hypot(dx, dy) < (arch_r - 0.5):
                    assert np.all(vc.grid[vx, vy, :] == -1), f"Blocked arch curve at vx={vx}, vy={vy}"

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


def build_fountain(spec: dict[str, Any], palette: PaletteV5) -> tuple[VoxelCanvas, dict[str, Any]]:
    p = spec["params"]
    w = int(p["diameter_vox"])  # 80 (3.20m)
    h = int(p["height_vox"])    # 56 (2.24m)
    d = int(p["diameter_vox"])  # 80 (3.20m)
    vc = VoxelCanvas(w, h, d, palette, seed=spec["seed"], origin_voxel=(w * 0.5, 0.0, d * 0.5))
    cx, cz = w // 2, d // 2

    xs, zs = np.ogrid[0:w, 0:d]
    dx = np.abs(xs + 0.5 - cx)
    dz = np.abs(zs + 0.5 - cz)
    # Octagonal distance metric
    roct = np.maximum(np.maximum(dx, dz), (dx + dz) * 0.70710678)
    rcirc = np.hypot(dx, dz)

    def set_y(y0: int, y1: int, mask2d: np.ndarray, col: str | np.ndarray) -> None:
        val = vc.c(col) if isinstance(col, str) else col
        for yy in range(y0, y1):
            vc.grid[:, yy, :][mask2d] = val[mask2d] if isinstance(val, np.ndarray) else val

    # 1. Stepped octagonal base & sculpted outer basin curb (y = 0..14)
    set_y(0, 2, roct <= 39.5, "sandstone_warm")
    set_y(2, 4, roct <= 37.5, "paver_mid")
    # Carved basin wall (y = 4..12) with 1-voxel recessed panels on the 8 flat faces
    for y in range(4, 12):
        outer = roct <= 35.5
        inner = roct >= 31.5
        panel_recess = (y in range(6, 10)) & ((dx < 8.0) | (dz < 8.0)) & (roct > 34.4)
        wall = outer & inner & (~panel_recess)
        col = vc.c("paver_mid") if y % 3 else vc.c("sandstone_warm")
        vc.grid[:, y, :][wall] = col
    # Overhanging coping rim (y = 12..14)
    set_y(12, 14, (roct <= 37.2) & (roct >= 30.8), "paver_light")
    set_y(13, 14, (roct <= 36.2) & (roct >= 31.5), "plaster_warm")

    # Basin floor
    set_y(2, 5, roct < 32.0, "stone_cool_mid")

    # 2. Layered cyan-blue voxel water pool (y = 5..11)
    set_y(5, 8, roct < 31.5, "slime_teal_dark")
    set_y(8, 10, roct < 31.5, "slime_teal")
    # Rippled water surface at y=10..11
    ripple = (np.rint(rcirc).astype(np.int32) % 5 == 0)
    surf = roct < 31.5
    vc.grid[:, 10, :][surf] = np.where(ripple, vc.c("wind_cyan_bright"), vc.c("sky_dress_blue"))[surf]
    # White/cyan splash ring where falling water hits lower pool
    foam = (rcirc >= 17.0) & (rcirc <= 20.5) & ((np.floor(dx + dz).astype(np.int32) % 2) == 0)
    vc.grid[:, 11, :][foam] = vc.c("wind_cyan_bright")

    # 3. Central pedestal + Middle stone bowl (y = 24) + Upper stone bowl (y = 38)
    set_y(4, 24, rcirc <= 6.5, "paver_mid")
    set_y(4, 7, rcirc <= 8.5, "sandstone_warm")
    # Middle bowl (r=20)
    mid_y = int(p["mid_bowl_y_vox"])  # 24
    mid_r = int(p["mid_bowl_radius_vox"])  # 20
    for dy in range(0, 6):
        r_cur = 7.0 + (mid_r - 7.0) * (dy / 5.0)
        bowl_mask = (rcirc <= r_cur) & (rcirc >= (r_cur - 3.0 if dy >= 3 else 0.0))
        vc.grid[:, mid_y + dy, :][bowl_mask] = vc.c("paver_light" if dy >= 4 else "paver_mid")
    set_y(mid_y + 3, mid_y + 5, rcirc <= mid_r - 2.2, "slime_teal")
    set_y(mid_y + 5, mid_y + 6, rcirc <= mid_r - 2.2, "wind_cyan_bright")

    # Upper pedestal + Upper bowl (y = 38, r = 11)
    up_y = int(p["upper_bowl_y_vox"])  # 38
    up_r = int(p["upper_bowl_radius_vox"])  # 11
    set_y(mid_y + 4, up_y, rcirc <= 4.0, "paver_mid")
    for dy in range(0, 5):
        r_cur = 4.0 + (up_r - 4.0) * (dy / 4.0)
        bowl_mask = (rcirc <= r_cur) & (rcirc >= (r_cur - 2.5 if dy >= 2 else 0.0))
        vc.grid[:, up_y + dy, :][bowl_mask] = vc.c("paver_light" if dy >= 3 else "paver_mid")
    set_y(up_y + 3, up_y + 4, rcirc <= up_r - 1.8, "wind_cyan_bright")

    # Cascading water jets/streams from upper bowl -> mid bowl -> lower basin (4 cardinal streams)
    for sx, sz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        # Upper -> Mid (2 voxels wide)
        for y in range(mid_y + 5, up_y + 4):
            t = (up_y + 4 - y) / max(1.0, up_y + 4 - (mid_y + 5))
            r_drop = up_r - 1.0 + t * 3.8
            px = int(round(cx + sx * r_drop))
            pz = int(round(cz + sz * r_drop))
            vc.fill_box(px - abs(sz), y, pz - abs(sx), px + 1 + abs(sz), y + 1, pz + 1 + abs(sx), "wind_cyan_bright" if y % 2 == 0 else "slime_teal")
        # Mid -> Lower basin (3 voxels wide)
        for y in range(10, mid_y + 5):
            t = (mid_y + 5 - y) / max(1.0, mid_y + 5 - 10)
            r_drop = mid_r - 0.5 + t * 2.8
            px = int(round(cx + sx * r_drop))
            pz = int(round(cz + sz * r_drop))
            vc.fill_box(px - abs(sz) - 1 if sz else px - 1, y, pz - abs(sx) - 1 if sx else pz - 1, px + 2, y + 1, pz + 2, "wind_cyan_bright" if (y + px) % 2 == 0 else "sky_dress_blue")

    # 4. Golden Windbell finial spire at top (y = up_y + 4 .. 55)
    set_y(up_y + 4, 52, rcirc <= 2.2, "brass_gold")
    set_y(52, 56, rcirc <= 1.2, "bakery_amber")
    # Windbell crown ring + 4 hanging bells
    set_y(50, 51, (rcirc >= 4.0) & (rcirc <= 5.5), "brass_gold")
    for bx, bz in ((5, 0), (-5, 0), (0, 5), (0, -5)):
        vc.fill_box(cx + bx - 1, 47, cz + bz - 1, cx + bx + 1, 50, cz + bz + 1, "bakery_amber")

    colliders = [vc.box_to_collider("fountain_basin", 4, 0, 4, w - 4, 15, d - 4, "solid")]
    return vc, {
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# Prop Generators
# ---------------------------------------------------------------------------

def build_oak_tree(spec: dict[str, Any], palette: PaletteV5) -> tuple[VoxelCanvas, dict[str, Any]]:
    p = spec["params"]
    w = int(p["canopy_width_vox"]) + 6  # 74
    h = int(p["height_vox"])            # 105 (4.20m)
    d = int(p["canopy_width_vox"]) + 6  # 74
    vc = VoxelCanvas(w, h, d, palette, seed=spec["seed"], origin_voxel=(w * 0.5, 0.0, d * 0.5))
    cx, cz = w // 2, d // 2

    # Thick curved organic trunk + flared roots
    for y in range(0, 56):
        bend_x = math.sin(y / 18.0) * 2.5
        bend_z = math.cos(y / 22.0) * 1.5 - 1.0
        r = 6.5 - (y / 56.0) * 2.5 + (3.0 * max(0.0, 1.0 - y / 10.0))
        for dx in range(-10, 11):
            for dz in range(-10, 11):
                dist = math.hypot(dx, dz)
                # Flared root lobes at base
                root_lobe = 1.8 * max(0.0, 1.0 - y / 11.0) * math.cos(math.atan2(dz, dx) * 4.0)
                if dist <= r + root_lobe:
                    px = int(round(cx + bend_x + dx))
                    pz = int(round(cz + bend_z + dz))
                    if 0 <= px < w and 0 <= pz < d:
                        col = "walnut_timber" if ((px + y // 3) % 3 == 0) else "oak_mid"
                        vc.grid[px, y, pz] = vc.c(col)

    # Sturdy branches reaching into canopy clusters
    limbs = [
        ((cx, 48, cz), (cx - 16, 68, cz + 6)),
        ((cx, 50, cz), (cx + 16, 70, cz - 5)),
        ((cx, 52, cz), (cx + 4, 74, cz + 15)),
        ((cx, 52, cz), (cx - 4, 75, cz - 14)),
    ]
    for p0, p1 in limbs:
        vc.draw_line_3d(p0, p1, 2.2, "walnut_timber")

    # Multi-layered clustered leafy crown (dark bottom -> mid -> sunlit yellow-green tips)
    blobs = [
        (cx, 78, cz, 22, 16, 22),
        (cx - 16, 68, cz + 6, 16, 13, 16),
        (cx + 17, 70, cz - 4, 16, 13, 16),
        (cx + 5, 72, cz + 16, 15, 12, 15),
        (cx - 5, 73, cz - 15, 15, 12, 15),
        (cx - 11, 86, cz - 6, 14, 12, 14),
        (cx + 10, 88, cz + 6, 14, 12, 14),
        (cx, 95, cz, 13, 10, 13),
        (cx - 19, 60, cz - 8, 11, 9, 11),
        (cx + 18, 62, cz + 10, 11, 9, 11),
    ]
    for bx, by, bz, rx, ry, rz in blobs:
        vc.fill_sphere_blob(
            bx, by, bz, rx, ry, rz,
            ["pine_deep", "leaf_forest", "meadow_mid", "meadow_light"],
            noise_amp=0.18,
            sunlit_highlight="sunflower_yellow",
            shadow_col="pine_deep",
        )

    colliders = [vc.box_to_collider("oak_trunk", cx - 7, 0, cz - 7, cx + 7, 56, cz + 7, "trunk")]
    return vc, {"hub_local_pos": None, "chimney_top_pos": None, "collider_boxes": colliders}


def build_pine_tree(spec: dict[str, Any], palette: PaletteV5) -> tuple[VoxelCanvas, dict[str, Any]]:
    p = spec["params"]
    w = 60
    h = int(p["height_vox"])  # 110 (4.40m)
    d = 60
    vc = VoxelCanvas(w, h, d, palette, seed=spec["seed"], origin_voxel=(w * 0.5, 0.0, d * 0.5))
    cx, cz = w // 2, d // 2

    # Trunk
    for y in range(0, 84):
        r = 4.2 - (y / 84.0) * 2.5 + (2.0 * max(0.0, 1.0 - y / 8.0))
        for dx in range(-7, 8):
            for dz in range(-7, 8):
                if dx * dx + dz * dz <= r * r:
                    vc.fill_box(cx + dx, y, cz + dz, cx + dx + 1, y + 1, cz + dz + 1, "walnut_timber" if (dx + y) % 2 == 0 else "oak_mid")

    # 4 tiered sawtooth pine needle cones
    tiers = [
        (18, 48, 26.0),
        (38, 70, 21.0),
        (58, 90, 16.0),
        (78, 110, 11.0),
    ]
    xs, zs = np.ogrid[0:w, 0:d]
    dx = xs + 0.5 - cx
    dz = zs + 0.5 - cz
    rad = np.hypot(dx, dz)
    ang = np.arctan2(dz, dx)
    for y0, y1, r_max in tiers:
        span = y1 - y0
        for y in range(y0, y1):
            t = (y - y0) / max(1.0, span - 1)
            # Jagged star-bough radial modulation (8 main branch ribs!)
            star = 1.0 + 0.24 * np.cos(ang * 8.0 + y0 * 0.5) + 0.12 * np.sin(ang * 16.0)
            r_cur = r_max * (1.0 - t * 0.88) * star
            mask = rad <= r_cur
            if np.any(mask):
                hcol = _hash_3d(xs, np.array([[y]]), zs, vc.seed + y0)
                col_id = np.where(t > 0.65, vc.c("meadow_mid"), vc.c("leaf_forest"))
                col_id = np.where(t < 0.25, vc.c("pine_deep"), col_id)
                col_id = np.where((t > 0.72) & ((hcol % 6) == 0), vc.c("meadow_light"), col_id)
                vc.grid[:, y, :][mask] = col_id[mask]

    colliders = [vc.box_to_collider("pine_trunk", cx - 6, 0, cz - 6, cx + 6, 50, cz + 6, "trunk")]
    return vc, {"hub_local_pos": None, "chimney_top_pos": None, "collider_boxes": colliders}


def build_street_lamp(spec: dict[str, Any], palette: PaletteV5) -> tuple[VoxelCanvas, dict[str, Any]]:
    p = spec["params"]
    w, h, d = 22, int(p["height_vox"]), 22  # 65 -> 2.60m
    vc = VoxelCanvas(w, h, d, palette, seed=spec["seed"], origin_voxel=(w * 0.5, 0.0, d * 0.5))
    cx, cz = w // 2, d // 2

    # Fluted iron plinth base
    vc.fill_box(cx - 4, 0, cz - 4, cx + 4, 3, cz + 4, "slate_charcoal")
    vc.fill_box(cx - 3, 3, cz - 3, cx + 3, 9, cz + 3, "roast_ink")
    vc.fill_box(cx - 2, 9, cz - 2, cx + 2, 13, cz + 2, "steel_dark")
    # Post shaft
    vc.fill_box(cx - 1, 13, cz - 1, cx + 1, 47, cz + 1, "slate_charcoal")
    vc.fill_box(cx - 2, 46, cz - 2, cx + 2, 48, cz + 2, "steel_dark")
    # Small decorative wrought-iron crossbar & scroll brackets under lantern
    vc.fill_box(cx - 5, 44, cz - 1, cx + 5, 45, cz + 1, "slate_charcoal")
    for sx in (-1, 1):
        vc.fill_box(cx + sx * 2, 44, cz - 1, cx + sx * 4, 46, cz + 1, "slate_charcoal")
        vc.fill_box(cx + sx * 3, 46, cz - 1, cx + sx * 5, 48, cz + 1, "slate_charcoal")

    # Warm glowing glass lantern (y = 48..59)
    ly0 = int(p["lantern_y_vox"])  # 48
    vc.fill_box(cx - 3, ly0, cz - 3, cx + 3, ly0 + 1, cz + 3, "slate_charcoal")
    # Glowing core + glass panes
    vc.fill_box(cx - 3, ly0 + 1, cz - 3, cx + 3, ly0 + 10, cz + 3, "bakery_amber")
    vc.fill_box(cx - 2, ly0 + 2, cz - 2, cx + 2, ly0 + 9, cz + 2, "sunflower_yellow")
    # Iron corner mullions
    for dx in (-3, 2):
        for dz in (-3, 2):
            vc.fill_box(cx + dx, ly0 + 1, cz + dz, cx + dx + 1, ly0 + 10, cz + dz + 1, "roast_ink")
    # Tapered iron lantern cap & finial (y = 58..65)
    vc.fill_box(cx - 4, ly0 + 10, cz - 4, cx + 4, ly0 + 12, cz + 4, "slate_charcoal")
    vc.fill_box(cx - 3, ly0 + 12, cz - 3, cx + 3, ly0 + 14, cz + 3, "roast_ink")
    vc.fill_box(cx - 1, ly0 + 14, cz - 1, cx + 1, h, cz + 1, "brass_gold")

    colliders = [vc.box_to_collider("lamp_post", cx - 4, 0, cz - 4, cx + 4, 52, cz + 4, "solid")]
    return vc, {"hub_local_pos": None, "chimney_top_pos": None, "collider_boxes": colliders}


def build_bench(spec: dict[str, Any], palette: PaletteV5) -> tuple[VoxelCanvas, dict[str, Any]]:
    p = spec["params"]
    w, h, d = int(p["width_vox"]), int(p["height_vox"]), int(p["depth_vox"])  # 40 x 22 x 17
    vc = VoxelCanvas(w, h, d, palette, seed=spec["seed"], origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # Iron leg & armrest frames at left/right ends
    for fx in (3, w - 5):
        vc.fill_box(fx, 0, 2, fx + 2, 9, 4, "slate_charcoal")
        vc.fill_box(fx, 0, d - 4, fx + 2, 9, d - 2, "slate_charcoal")
        vc.fill_box(fx, 8, 2, fx + 2, 10, d - 2, "slate_charcoal")
        # Armrests & backrest uprights
        vc.fill_box(fx, 10, d - 4, fx + 2, 14, d - 2, "slate_charcoal")
        vc.fill_box(fx, 13, 3, fx + 2, 15, d - 2, "roast_ink")
        vc.fill_box(fx, 9, 2, fx + 2, 22, 4, "slate_charcoal")
    # Center iron support strap
    vc.fill_box(w // 2 - 1, 0, 2, w // 2 + 1, 9, 4, "slate_charcoal")
    vc.fill_box(w // 2 - 1, 0, d - 4, w // 2 + 1, 9, d - 2, "slate_charcoal")
    vc.fill_box(w // 2 - 1, 8, 2, w // 2 + 1, 10, d - 2, "slate_charcoal")

    # Wooden seat slats with 1-voxel gaps
    for sz in (3, 7, 11):
        vc.fill_box(1, 10, sz, w - 1, 12, sz + 3, "oak_light" if sz == 11 else "oak_mid")
    # Wooden backrest slats with 1-voxel gaps
    for sy in (14, 18):
        vc.fill_box(1, sy, 3, w - 1, sy + 3, 5, "oak_light" if sy == 18 else "oak_mid")

    colliders = [vc.box_to_collider("bench_body", 1, 0, 2, w - 1, h, d - 2, "solid")]
    return vc, {"hub_local_pos": None, "chimney_top_pos": None, "collider_boxes": colliders}


def build_bakery_sign(spec: dict[str, Any], palette: PaletteV5) -> tuple[VoxelCanvas, dict[str, Any]]:
    p = spec["params"]
    w, h, d = int(p["width_vox"]), int(p["height_vox"]), int(p["depth_vox"])  # 26 x 36 x 9
    vc = VoxelCanvas(w, h, d, palette, seed=spec["seed"], origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # Feet & vertical wooden posts
    for px in (2, w - 4):
        vc.fill_box(px - 1, 0, 1, px + 3, 2, d - 1, "walnut_timber")
        vc.fill_box(px, 2, 3, px + 2, h - 2, 6, "walnut_timber")
    # Top pitched timber cap & bottom crossbar
    vc.fill_box(1, h - 4, 2, w - 1, h - 2, d - 2, "oak_mid")
    vc.fill_box(2, h - 2, 3, w - 2, h, d - 3, "walnut_timber")
    vc.fill_box(4, 12, 3, w - 4, 14, 6, "walnut_timber")

    # Cream wooden board (x=4..w-4, y=14..h-4, z=3..6)
    vc.fill_box(4, 14, 3, w - 4, h - 4, 6, "plaster_cream")
    # Pixel-art golden bread loaves & croissant on +Z and -Z faces!
    for zf in (2, 6):
        # Upper round boule loaf (x=7..13, y=25..30)
        vc.fill_box(7, 25, zf, 13, 29, zf + 1, "bakery_amber")
        vc.fill_box(8, 29, zf, 12, 30, zf + 1, "brass_gold")
        vc.fill_box(9, 27, zf, 11, 28, zf + 1, "chestnut_dark")
        # Upper crescent croissant (x=15..20, y=25..30)
        vc.fill_box(15, 25, zf, 20, 27, zf + 1, "chestnut_bright")
        vc.fill_box(16, 27, zf, 19, 29, zf + 1, "bakery_amber")
        # Lower diagonal baguette (x=7..19, y=17..22)
        vc.draw_line_3d((8, 17, zf), (18, 21, zf), 1.0, "bakery_amber")
        vc.fill_box(10, 18, zf, 12, 19, zf + 1, "chestnut_dark")
        vc.fill_box(14, 20, zf, 16, 21, zf + 1, "chestnut_dark")

    colliders = [vc.box_to_collider("bakery_sign_body", 1, 0, 1, w - 1, h, d - 1, "solid")]
    return vc, {"hub_local_pos": None, "chimney_top_pos": None, "collider_boxes": colliders}


def build_barrel_flowers(spec: dict[str, Any], palette: PaletteV5) -> tuple[VoxelCanvas, dict[str, Any]]:
    p = spec["params"]
    w, h, d = int(p["width_vox"]), int(p["height_vox"]), int(p["depth_vox"])  # 36 x 25 x 24
    vc = VoxelCanvas(w, h, d, palette, seed=spec["seed"], origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # Left: Staved oak barrel (center x=9, z=12, height y=0..22)
    bcx, bcz = 9, 12
    for y in range(0, 22):
        bulge = 1.6 * math.sin((y / 21.0) * math.pi)
        r = 6.2 + bulge
        for dx in range(-9, 10):
            for dz in range(-9, 10):
                dist = math.hypot(dx, dz)
                if dist <= r:
                    if y in (4, 5, 16, 17) and dist >= r - 1.2:
                        col = "slate_charcoal"
                    elif y == 21 and dist < r - 1.2:
                        col = "oak_light"
                    elif y == 21:
                        col = "walnut_timber"
                    else:
                        ang = math.atan2(dz, dx)
                        stave = int(round((ang + math.pi) * 6.0))
                        col = "walnut_timber" if stave % 3 == 0 else ("oak_light" if stave % 3 == 1 else "oak_mid")
                    vc.fill_box(bcx + dx, y, bcz + dz, bcx + dx + 1, y + 1, bcz + dz + 1, col)

    # Right: Stone-walled planter box (x=17..35, z=3..21, y=0..9) + wildflowers (y=9..18)
    vc.fill_stone_box(17, 0, 3, 35, 9, 21, ["paver_mid", "stone_cool_mid", "sandstone_warm"], block_w=5, block_h=3, grout_prob=0.4)
    vc.fill_box(18, 8, 4, 34, 10, 20, "walnut_timber")
    vc.fill_box(17, 8, 3, 35, 9, 4, "paver_light")
    vc.fill_box(17, 8, 20, 35, 9, 21, "paver_light")
    vc.fill_box(17, 8, 3, 18, 9, 21, "paver_light")
    vc.fill_box(34, 8, 3, 35, 9, 21, "paver_light")

    # Lush foliage & pink/yellow blossoms
    vc.fill_sphere_blob(26, 12, 12, 8.0, 4.5, 7.5, ["leaf_forest", "meadow_mid", "meadow_light"], noise_amp=0.2)
    flower_spots = [(21, 14, 7), (25, 16, 11), (30, 15, 8), (23, 15, 15), (29, 16, 16), (26, 17, 13), (19, 13, 12), (32, 14, 12)]
    for idx_f, (fx, fy, fz) in enumerate(flower_spots):
        fcol = "flower_pink" if idx_f % 2 == 0 else "sunflower_yellow"
        vc.fill_box(fx, fy, fz, fx + 2, fy + 2, fz + 2, fcol)

    colliders = [vc.box_to_collider("barrel_flowers_body", 1, 0, 3, 35, 22, 21, "solid")]
    return vc, {"hub_local_pos": None, "chimney_top_pos": None, "collider_boxes": colliders}


def build_stone_balustrade(spec: dict[str, Any], palette: PaletteV5) -> tuple[VoxelCanvas, dict[str, Any]]:
    p = spec["params"]
    w, h, d = int(p["width_vox"]), int(p["height_vox"]), int(p["depth_vox"])  # 60 x 22 x 10 (2.40m x 0.88m x 0.40m)
    vc = VoxelCanvas(w, h, d, palette, seed=spec["seed"], origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # Moulded plinth base
    vc.fill_stone_box(0, 0, 1, w, 4, d - 1, ["sandstone_warm", "paver_mid"], block_w=8, block_h=2, grout_prob=0.25)
    vc.fill_box(0, 4, 1, w, 5, d - 1, "paver_light")

    # End piers (x=0..7 and x=w-7..w)
    for px0 in (0, w - 7):
        vc.fill_stone_box(px0, 0, 0, px0 + 7, h - 3, d, ["paver_mid", "paver_light", "sandstone_warm"], block_w=4, block_h=4)
        vc.fill_box(px0 - 1 if px0 > 0 else 0, h - 3, 0, min(w, px0 + 8), h - 1, d, "paver_light")
        vc.fill_box(px0 + 1, h - 1, 1, px0 + 6, h, d - 1, "plaster_warm")

    # 4 sculpted vertical balusters
    for bx in (13, 24, 35, 46):
        vc.fill_box(bx - 2, 5, 3, bx + 2, 8, 7, "paver_mid")
        vc.fill_box(bx - 1, 8, 4, bx + 1, 14, 6, "stone_cool_mid")
        vc.fill_box(bx - 2, 14, 3, bx + 2, 18, 7, "paver_mid")

    # Top coping handrail
    vc.fill_box(0, 18, 1, w, 21, d - 1, "paver_light")
    vc.fill_box(0, 20, 2, w, 21, d - 2, "plaster_warm")

    colliders = [vc.box_to_collider("balustrade_rail", 0, 0, 0, w, h, d, "solid")]
    return vc, {"hub_local_pos": None, "chimney_top_pos": None, "collider_boxes": colliders}


def build_wood_fence(spec: dict[str, Any], palette: PaletteV5) -> tuple[VoxelCanvas, dict[str, Any]]:
    p = spec["params"]
    w, h, d = int(p["width_vox"]), int(p["height_vox"]), int(p["depth_vox"])  # 60 x 25 x 7 (2.40m x 1.00m x 0.28m)
    vc = VoxelCanvas(w, h, d, palette, seed=spec["seed"], origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # 3 sturdy posts
    for px in (2, 28, 54):
        vc.fill_box(px, 0, 1, px + 4, h - 2, d - 1, "walnut_timber")
        vc.fill_box(px + 1, 0, 1, px + 3, h - 1, d - 1, "oak_mid")
        vc.fill_box(px + 1, h - 1, 2, px + 3, h, d - 2, "walnut_timber")

    # 2 horizontal rails
    vc.fill_box(0, 8, 2, w, 11, 5, "oak_mid")
    vc.fill_box(0, 17, 2, w, 20, 5, "oak_light")
    # Diagonal pasture brace (matching battle 2D background fence!)
    vc.draw_line_3d((31, 9, 3.5), (54, 19, 3.5), 1.1, "oak_mid")

    colliders = [vc.box_to_collider("wood_fence", 0, 0, 1, w, h, d - 1, "solid")]
    return vc, {"hub_local_pos": None, "chimney_top_pos": None, "collider_boxes": colliders}


def build_plaza_paver_tile(spec: dict[str, Any], palette: PaletteV5) -> tuple[VoxelCanvas, dict[str, Any]]:
    p = spec["params"]
    w, h, d = int(p["width_vox"]), int(p["height_vox"]), int(p["depth_vox"])  # 48 x 2 x 48 (1.92m x 0.08m x 1.92m)
    vc = VoxelCanvas(w, h, d, palette, seed=spec["seed"], origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # Solid bottom substrate layer y=0
    vc.fill_box(0, 0, 0, w, 1, d, "sandstone_warm")

    # Seamless staggered running-bond warm paver stone pattern at y=1
    row_h = 8   # 6 rows across 48 voxels
    blk_w = 12  # 4 stones per row across 48 voxels
    pids = [vc.c("paver_light"), vc.c("paver_mid"), vc.c("plaster_warm"), vc.c("sandstone_warm")]
    grout_col = vc.c("stone_grout_dark")

    xs, zs = np.ogrid[0:w, 0:d]
    row = zs // row_h
    shift = (row % 2) * (blk_w // 2)
    x_shifted = (xs + shift) % w
    col_idx = x_shifted // blk_w

    # Wrap-safe block coordinates so edges tile seamlessly
    hstone = _hash_3d(col_idx % 4, row % 6, np.array([[0]]), vc.seed)
    stone_colors = np.array(pids, dtype=np.int16)[hstone % len(pids)]

    # Subtle weathered center/edge pixel contrast inside each stone slab
    in_x = x_shifted % blk_w
    in_z = zs % row_h
    seam = (in_x == 0) | (in_z == 0)
    top_layer = np.where(seam, grout_col, stone_colors)
    # Subtle warm highlight along inner top-left stone bevel
    bevel = (in_x == 1) & (in_z == 1)
    top_layer = np.where(bevel & (stone_colors == vc.c("paver_mid")), vc.c("paver_light"), top_layer)
    vc.grid[:, 1, :] = top_layer.astype(np.int16)

    colliders = [vc.box_to_collider("paver_tile", 0, 0, 0, w, h, d, "floor")]
    return vc, {"hub_local_pos": None, "chimney_top_pos": None, "collider_boxes": colliders}


def build_grass_patch(spec: dict[str, Any], palette: PaletteV5) -> tuple[VoxelCanvas, dict[str, Any]]:
    p = spec["params"]
    w, h, d = int(p["width_vox"]), int(p["height_vox"]), int(p["depth_vox"])  # 20 x 12 x 20
    vc = VoxelCanvas(w, h, d, palette, seed=spec["seed"], origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # Small turf root pad at y=0 so every blade is grounded cleanly on y=0
    cx, cz = w // 2, d // 2
    for dx in range(-6, 7):
        for dz in range(-6, 7):
            if dx * dx + dz * dz <= 38:
                vc.fill_box(cx + dx, 0, cz + dz, cx + dx + 1, 1, cz + dz + 1, "leaf_forest" if (dx + dz) % 2 == 0 else "meadow_mid")

    # Individual slender leaning voxel grass blades + wildflower dots
    rng = np.random.default_rng(vc.seed)
    for _ in range(28):
        bx = int(rng.integers(3, w - 3))
        bz = int(rng.integers(3, d - 3))
        if (bx - cx) ** 2 + (bz - cz) ** 2 > 38:
            continue
        bh = int(rng.integers(4, h - 1))
        lean_x = int(rng.choice([-1, 0, 1]))
        lean_z = int(rng.choice([-1, 0, 1]))
        for y in range(1, bh):
            ox = bx + (lean_x if y > bh // 2 else 0)
            oz = bz + (lean_z if y > bh // 2 else 0)
            if 0 <= ox < w and 0 <= oz < d:
                col = "meadow_light" if y >= bh - 2 else ("meadow_mid" if y >= 3 else "leaf_forest")
                vc.grid[ox, y, oz] = vc.c(col)
        if rng.random() < 0.20:
            fx = bx + lean_x
            fz = bz + lean_z
            if 0 <= fx < w and 0 <= fz < d:
                vc.grid[fx, bh, fz] = vc.c("sunflower_yellow" if rng.random() < 0.65 else "flower_pink")

    return vc, {"hub_local_pos": None, "chimney_top_pos": None, "collider_boxes": []}


GENERATORS: dict[str, Callable[[dict[str, Any], PaletteV5], tuple[VoxelCanvas, dict[str, Any]]]] = {
    "windmill_tower": build_windmill_tower,
    "windmill_blades": build_windmill_blades,
    "bakery": build_bakery,
    "west_house": build_west_house,
    "bg_cottage": build_bg_cottage,
    "north_gate": build_north_gate,
    "fountain": build_fountain,
    "oak_tree": build_oak_tree,
    "pine_tree": build_pine_tree,
    "street_lamp": build_street_lamp,
    "bench": build_bench,
    "bakery_sign": build_bakery_sign,
    "barrel_flowers": build_barrel_flowers,
    "stone_balustrade": build_stone_balustrade,
    "wood_fence": build_wood_fence,
    "plaza_paver_tile": build_plaza_paver_tile,
    "grass_patch": build_grass_patch,
}


def verify_srgb_cap(used_ids: list[int], palette: PaletteV5, srgb_cap: int, asset_id: str) -> int:
    max_val = 0
    for pid in used_ids:
        mv = int(np.max(palette.rgb_u8[pid]))
        if mv > max_val:
            max_val = mv
        if mv > srgb_cap:
            name = palette.entries[pid]["name"]
            raise ValueError(f"Asset {asset_id} uses palette color '{name}' with sRGB={mv} > cap {srgb_cap}")
    return max_val


def build_all(specs_path: Path, only_ids: set[str] | None = None) -> dict[str, Any]:
    from voxel_mesh_core import (  # noqa: E402
        build_and_export_voxel_glb,
        load_palette,
    )

    specs = json.loads(specs_path.read_text(encoding="utf-8"))
    palette_path = PROJECT_ROOT / specs["palette_file"]
    palette = load_palette(palette_path)
    out_root = PROJECT_ROOT / specs["output_root"]
    manifest_path = PROJECT_ROOT / specs["manifest_path"]
    srgb_cap = int(specs.get("srgb_cap_max", 230))

    # Ensure 8x8 palette PNG is synced cleanly
    palette.write_palette_png(out_root / "palette_v5_8x8.png")

    existing_manifest: dict[str, Any] = {}
    if manifest_path.exists() and only_ids:
        existing_manifest = json.loads(manifest_path.read_text(encoding="utf-8")).get("assets", {})

    assets_manifest: dict[str, Any] = dict(existing_manifest)
    total_start = time.perf_counter()

    for asset_spec in specs["assets"]:
        aid = str(asset_spec["id"])
        if only_ids and aid not in only_ids:
            continue
        category = str(asset_spec["category"])
        gen_name = str(asset_spec["generator"])
        if gen_name not in GENERATORS:
            raise KeyError(f"Unknown generator '{gen_name}' for '{aid}'")

        t0 = time.perf_counter()
        vc, extra = GENERATORS[gen_name](asset_spec, palette)

        out_glb = out_root / category / f"{aid}.glb"
        res_glb_path = f"res://assets/voxel_r11/{category}/{aid}.glb"
        res_meta_path = f"res://assets/voxel_r11/{category}/{aid}.meta.json"

        meta = build_and_export_voxel_glb(
            vc.grid,
            out_glb,
            aid,
            palette=palette,
            voxel_size_m=float(specs.get("voxel_size_m", VOXEL_SIZE_M)),
            origin_voxel=vc.origin_voxel,
            greedy=True,
            extra_meta={
                "category": category,
                "display_name": asset_spec.get("display_name", aid),
                "glb_path": res_glb_path,
                **extra,
            },
        )
        elapsed = round(time.perf_counter() - t0, 4)

        max_srgb = verify_srgb_cap(meta["used_palette_indices"], palette, srgb_cap, aid)
        assert meta["mesh_stats"]["out_of_palette"] == 0, f"{aid}: out_of_palette != 0"
        if aid != "windmill_blades_vox":
            assert abs(meta["aabb_min"][1]) < 1e-4, f"{aid}: bottom not resting on y=0 ({meta['aabb_min'][1]})"
        else:
            # Verify blades centered around [0,0] in X and Y
            assert abs(meta["aabb_min"][0] + meta["aabb_max"][0]) < 1e-4, f"{aid}: not centered on X"
            assert abs(meta["aabb_min"][1] + meta["aabb_max"][1]) < 1e-4, f"{aid}: not centered on Y"

        entry: dict[str, Any] = {
            "id": aid,
            "category": category,
            "display_name": asset_spec.get("display_name", aid),
            "glb_path": res_glb_path,
            "meta_path": res_meta_path,
            "size_m": meta["size_m"],
            "aabb_min": meta["aabb_min"],
            "aabb_max": meta["aabb_max"],
            "triangles": meta["mesh_stats"]["triangles"],
            "vertices": meta["mesh_stats"]["vertices"],
            "voxel_count": meta["voxel_count"],
            "quad_count": meta["quad_count"],
            "voxel_size_m": meta["voxel_size_m"],
            "max_srgb": max_srgb,
            "collider_boxes": extra["collider_boxes"],
            "hub_local_pos": extra.get("hub_local_pos"),
            "chimney_top_pos": extra.get("chimney_top_pos"),
            "build_time_s": elapsed,
        }
        if "arch_clear_width_m" in extra:
            entry["arch_clear_width_m"] = extra["arch_clear_width_m"]
            entry["arch_clear_height_m"] = extra["arch_clear_height_m"]

        assets_manifest[aid] = entry
        print(
            f"[OK] {aid:<22} | vox={meta['voxel_count']:>6} | tris={entry['triangles']:>5} "
            f"| size={entry['size_m']} | srgb<={max_srgb} | {elapsed:.3f}s"
        )

    total_time = round(time.perf_counter() - total_start, 3)
    total_tris = sum(int(v["triangles"]) for v in assets_manifest.values())
    total_vox = sum(int(v["voxel_count"]) for v in assets_manifest.values())

    manifest_doc = {
        "version": 1,
        "palette_path": "res://assets/voxel_r11/palette_v5_8x8.png",
        "voxel_size_m": float(specs.get("voxel_size_m", VOXEL_SIZE_M)),
        "asset_count": len(assets_manifest),
        "total_build_time_s": total_time,
        "total_triangles": total_tris,
        "total_voxels": total_vox,
        "assets": assets_manifest,
    }
    manifest_path.parent.mkdir(parents=True, exist_ok=True)
    manifest_path.write_text(json.dumps(manifest_doc, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"\nManifest saved -> {manifest_path} ({len(assets_manifest)} assets, {total_tris} tris, {total_time:.3f}s)")
    return manifest_doc


def _blender_audit_worker(manifest_path: Path, tiles_dir: Path) -> None:
    """Runs inside Blender 5.2.1 background mode to render 3/4 overhead views of all GLBs."""
    import bpy  # type: ignore
    from mathutils import Vector  # type: ignore

    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    assets = manifest["assets"]
    tiles_dir.mkdir(parents=True, exist_ok=True)

    def reset_scene() -> None:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        scene = bpy.context.scene
        scene.render.engine = "BLENDER_EEVEE"
        scene.render.resolution_x = 560
        scene.render.resolution_y = 440
        scene.render.resolution_percentage = 100
        scene.render.image_settings.file_format = "PNG"
        scene.view_settings.view_transform = "Standard"
        scene.view_settings.exposure = 0.0

        # World sky fill
        world = bpy.data.worlds.new("AuditWorld")
        scene.world = world
        world.use_nodes = True
        bg = world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs[0].default_value = (0.76, 0.85, 0.94, 1.0)
            bg.inputs[1].default_value = 0.55

        # Warm Sun key light
        sun_data = bpy.data.lights.new("WarmSun", type="SUN")
        sun_data.energy = 2.8
        sun_data.color = (1.0, 0.95, 0.86)
        sun_data.angle = math.radians(2.0)
        sun_obj = bpy.data.objects.new("WarmSun", sun_data)
        scene.collection.objects.link(sun_obj)
        sun_obj.rotation_euler = (math.radians(42.0), math.radians(18.0), math.radians(32.0))

        # Soft cool bounce fill light
        fill_data = bpy.data.lights.new("SkyFill", type="SUN")
        fill_data.energy = 0.75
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

    def import_glb_and_bbox(glb_file: Path) -> tuple[list[Any], Vector, Vector]:
        bpy.ops.import_scene.gltf(filepath=str(glb_file))
        bpy.context.view_layer.update()
        meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
        pts: list[Vector] = []
        for o in meshes:
            mw = o.matrix_world
            for corner in o.bound_box:
                pts.append(mw @ Vector(corner))
        bmin = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
        bmax = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        return meshes, bmin, bmax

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

    def frame_camera(bmin: Vector, bmax: Vector, view_dir: Vector, zoom_factor: float = 1.22) -> None:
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

    render_items: list[tuple[str, list[Path], Vector]] = []
    for aid, info in assets.items():
        rel_glb = info["glb_path"].replace("res://", "")
        glb_path = PROJECT_ROOT / "godot_project" / rel_glb
        if aid == "windmill_blades_vox":
            vdir = Vector((0.35, -1.0, 0.28))
        elif aid == "north_gate_vox":
            vdir = Vector((0.52, -1.0, 0.52))
        elif aid == "plaza_paver_tile_vox":
            vdir = Vector((0.55, -0.85, 0.95))
        else:
            vdir = Vector((0.76, -1.0, 0.66))
        render_items.append((aid, [glb_path], vdir))

    # Render individual 17 tiles
    for idx, (aid, glbs, vdir) in enumerate(render_items):
        reset_scene()
        all_bmin = Vector((1e9, 1e9, 1e9))
        all_bmax = Vector((-1e9, -1e9, -1e9))
        for gp in glbs:
            _, bmin, bmax = import_glb_and_bbox(gp)
            for i in range(3):
                all_bmin[i] = min(all_bmin[i], bmin[i])
                all_bmax[i] = max(all_bmax[i], bmax[i])
        fix_materials()
        span = max(2.0, (all_bmax - all_bmin).length * 4.5)
        add_ground_plane(all_bmin.z - 0.002, span)
        frame_camera(all_bmin, all_bmax, vdir, zoom_factor=1.16)
        out_png = tiles_dir / f"{idx:02d}_{aid}.png"
        bpy.context.scene.render.filepath = str(out_png)
        bpy.ops.render.render(write_still=True)

    # 18th panel: Windmill Tower + Blades mounted at hub_local_pos (rotated 18 deg)
    reset_scene()
    tower_info = assets["windmill_tower_vox"]
    blades_info = assets["windmill_blades_vox"]
    tower_glb = PROJECT_ROOT / "godot_project" / tower_info["glb_path"].replace("res://", "")
    blades_glb = PROJECT_ROOT / "godot_project" / blades_info["glb_path"].replace("res://", "")
    _, t_min, t_max = import_glb_and_bbox(tower_glb)
    # Import blades and mount at Blender coords (hub_x, -hub_z, hub_y)
    bpy.ops.import_scene.gltf(filepath=str(blades_glb))
    bpy.context.view_layer.update()
    hub = tower_info["hub_local_pos"]  # Godot [x, y, z]
    for obj in bpy.context.scene.objects:
        if "windmill_blades" in obj.name and obj.parent is None:
            obj.location = (hub[0], -hub[2], hub[1])
            obj.rotation_euler = (0.0, math.radians(18.0), 0.0)
        elif obj.type == "MESH" and "windmill_blades" in obj.name and obj.parent is not None:
            # Ensure root parent moved if gltf created hierarchy
            root = obj
            while root.parent is not None:
                root = root.parent
            root.location = (hub[0], -hub[2], hub[1])
            root.rotation_euler = (0.0, math.radians(18.0), 0.0)
    bpy.context.view_layer.update()
    fix_materials()
    add_ground_plane(-0.002, 24.0)
    frame_camera(Vector((-2.2, -2.5, 0.0)), Vector((2.2, 2.2, 6.5)), Vector((0.72, -1.0, 0.52)), zoom_factor=1.15)
    bpy.context.scene.render.filepath = str(tiles_dir / "17_windmill_assembled_check.png")
    bpy.ops.render.render(write_still=True)


def run_audit_render(specs_path: Path, blender_exe: Path) -> Path:
    from PIL import Image, ImageDraw, ImageFont  # type: ignore

    specs = json.loads(specs_path.read_text(encoding="utf-8"))
    manifest_path = PROJECT_ROOT / specs["manifest_path"]
    audit_png = PROJECT_ROOT / specs["audit_image_path"]
    audit_png.parent.mkdir(parents=True, exist_ok=True)
    tiles_dir = audit_png.parent / "_tmp_arch_tiles"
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
        "--specs",
        str(specs_path),
        "--tiles-dir",
        str(tiles_dir),
    ]
    print("Launching Blender audit render:", " ".join(cmd))
    subprocess.run(cmd, check=True)

    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    assets = manifest["assets"]
    keys = list(assets.keys()) + ["windmill_assembled_check"]

    cols, rows = 6, 3
    tw, th = 560, 440
    header_h = 64
    sheet = Image.new("RGB", (cols * tw, header_h + rows * th), (30, 32, 36))
    draw = ImageDraw.Draw(sheet)

    try:
        font_title = ImageFont.truetype("C:/Windows/Fonts/msyh.ttc", 24)
        font_label = ImageFont.truetype("C:/Windows/Fonts/msyh.ttc", 16)
        font_sub = ImageFont.truetype("C:/Windows/Fonts/consola.ttf", 13)
    except Exception:
        font_title = ImageFont.load_default()
        font_label = font_title
        font_sub = font_title

    title_txt = (
        f"Windbell Hamlet Round 11 Voxel Architecture & Props Audit | "
        f"{manifest['asset_count']} Assets | {manifest['total_triangles']:,} Tris | "
        f"VOXEL_SIZE=0.04m | Build {manifest['total_build_time_s']}s"
    )
    draw.text((20, 18), title_txt, fill=(242, 232, 210), font=font_title)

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
        draw.rectangle([x0 + 2, y0 + 2, x0 + tw - 3, y0 + 50], fill=(24, 24, 28))
        if key == "windmill_assembled_check":
            hub = assets["windmill_tower_vox"]["hub_local_pos"]
            lbl = "windmill_assembled_check (Hub + Blades)"
            sub = f"hub_local_pos={hub}"
        else:
            info = assets[key]
            lbl = f"{key} ({info['display_name']})"
            sub = f"size={info['size_m']} | tris={info['triangles']:,} | vox={info['voxel_count']:,}"
        draw.text((x0 + 10, y0 + 6), lbl, fill=(248, 224, 150), font=font_label)
        draw.text((x0 + 10, y0 + 28), sub, fill=(205, 215, 225), font=font_sub)

    sheet.save(audit_png, "PNG")
    # Clean temporary tile PNGs so only owned deliverables remain
    for p in tiles_dir.glob("*.png"):
        p.unlink()
    tiles_dir.rmdir()
    print(f"Audit contact sheet saved -> {audit_png}")
    return audit_png


def main() -> None:
    argv = sys.argv[1:]
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    parser = argparse.ArgumentParser(description="Build Windbell Hamlet Round 11 fine voxel architecture & props.")
    parser.add_argument("--specs", type=Path, default=TOOLS_DIR / "architecture_specs.json")
    parser.add_argument("--only", nargs="*", default=None, help="Optional subset of asset IDs to rebuild.")
    parser.add_argument("--audit-render", action="store_true", help="Render 3/4 overhead Blender audit contact sheet.")
    parser.add_argument("--render-only", action="store_true", help="Skip mesh generation and only render audit sheet.")
    parser.add_argument(
        "--blender-exe",
        type=Path,
        default=Path(r"E:\Blender\blender-5.2.1-windows-x64\blender.exe"),
    )
    parser.add_argument("--blender-audit-worker", action="store_true", help=argparse.SUPPRESS)
    parser.add_argument("--tiles-dir", type=Path, default=None, help=argparse.SUPPRESS)
    args = parser.parse_args(argv)

    if args.blender_audit_worker:
        specs = json.loads(args.specs.read_text(encoding="utf-8"))
        manifest_path = PROJECT_ROOT / specs["manifest_path"]
        _blender_audit_worker(manifest_path, args.tiles_dir)
        return

    only_set = set(args.only) if args.only else None
    if not args.render_only:
        build_all(args.specs, only_set)
    if args.audit_render:
        run_audit_render(args.specs, args.blender_exe)


if __name__ == "__main__":
    main()
