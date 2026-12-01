#!/usr/bin/env python3
"""Procedural Fine Voxel Expansion Props Builder for Windbell Hamlet (Round 12).

Generates 9 new town expansion props at unified VOXEL_SIZE_M = 0.04m using
voxel_mesh_core.py (Greedy Meshing + 4-level Cavity AO + fixed 56-color Palette v5),
writes companion .meta.json files, and renders a 3x3 Blender 5.2.1 EEVEE audit sheet
at deliverables/round12_full_voxel_town/expansion_props_audit.png.

Usage:
    python tools/voxel_r11/build_town_expansion_props.py --audit-render
    python tools/voxel_r11/build_town_expansion_props.py --only stone_bridge_vox waterwheel_vox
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

if TYPE_CHECKING:
    from voxel_mesh_core import PaletteV5

VOXEL_SIZE_M = 0.04
SRGB_CAP_MAX = 230
PALETTE_JSON_PATH = TOOLS_DIR / "palette_v5.json"
PROPS_OUT_DIR = PROJECT_ROOT / "godot_project" / "assets" / "voxel_r11" / "props"
AUDIT_PNG_PATH = PROJECT_ROOT / "deliverables" / "round12_full_voxel_town" / "expansion_props_audit.png"
DEFAULT_BLENDER_EXE = Path(r"E:\Blender\blender-5.2.1-windows-x64\blender.exe")


def _clamp_slice(a: int, b: int, limit: int) -> tuple[int, int]:
    lo = max(0, int(a))
    hi = min(limit, int(b))
    return lo, max(lo, hi)


def _hash_3d(ix: np.ndarray, iy: np.ndarray, iz: np.ndarray, seed: int) -> np.ndarray:
    """Fast deterministic integer hash for procedural stone/wood/foliage variation."""
    h = (ix * 73856093) ^ (iy * 19349663) ^ (iz * 83492791) ^ (seed * 2654435761)
    h = (h ^ (h >> 13)) * 1274126177
    return (h ^ (h >> 16)) & 0x7FFFFFFF


class VoxelCanvas:
    """NumPy-backed 3D voxel sculptor matching Round 11 architectural style."""

    def __init__(
        self,
        w: int,
        h: int,
        d: int,
        palette: PaletteV5,
        *,
        seed: int = 2000,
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

    def set_vox(self, x: int, y: int, z: int, color: str | int) -> None:
        if 0 <= x < self.w and 0 <= y < self.h and 0 <= z < self.d:
            self.grid[x, y, z] = self.c(color) if isinstance(color, str) else int(color)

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
    ) -> None:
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

    def draw_line_3d(
        self, p0: tuple[float, float, float], p1: tuple[float, float, float], radius: float, color: str | int
    ) -> None:
        pid = self.c(color) if isinstance(color, str) else int(color)
        steps = int(max(abs(p1[0] - p0[0]), abs(p1[1] - p0[1]), abs(p1[2] - p0[2]), 1) * 3) + 1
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


# ---------------------------------------------------------------------------
# Shared Architectural Helpers for Props
# ---------------------------------------------------------------------------

def _build_stall_frame_and_awning(
    vc: VoxelCanvas,
    stripe_a: str,
    stripe_b: str,
    valance_a: str,
    valance_b: str,
) -> None:
    """Build oak four-post stall frame, wooden counter, and sloped wavy striped awning."""
    w, h, d = vc.w, vc.h, vc.d  # 70 x 62 x 45

    # 1. Four sturdy oak corner posts (back taller y=0..56, front y=0..46)
    for px0, px1 in ((3, 6), (w - 6, w - 3)):
        # Back tall posts
        vc.fill_box(px0, 0, 4, px1, 57, 7, "walnut_timber")
        vc.fill_box(px0, 0, 4, px1, 4, 8, "stone_cool_mid")
        vc.fill_box(px0 + 1, 4, 5, px1, 56, 7, "oak_mid")
        # Front shorter posts
        vc.fill_box(px0, 0, d - 8, px1, 47, d - 5, "walnut_timber")
        vc.fill_box(px0, 0, d - 9, px1, 4, d - 4, "stone_cool_mid")
        vc.fill_box(px0 + 1, 4, d - 7, px1, 46, d - 5, "oak_mid")
        # Side connecting horizontal rails & diagonal corner braces
        vc.fill_box(px0 + 1, 43, 6, px1 - 1, 46, d - 6, "walnut_timber")
        vc.draw_line_3d((px0 + 1, 38, d - 7), (px0 + 1, 44, d - 13), 0.75, "oak_mid")
        vc.draw_line_3d((px0 + 1, 46, 7), (px0 + 1, 52, 13), 0.75, "oak_mid")

    # Back upper fascia rail + brass corner finials
    vc.fill_box(3, 53, 4, w - 3, 57, 7, "walnut_timber")
    vc.fill_box(4, 57, 4, 6, 61, 6, "brass_gold")
    vc.fill_box(w - 6, 57, 4, w - 4, 61, 6, "brass_gold")

    # Front timber lintel beam + front knee braces
    vc.fill_box(3, 44, d - 8, w - 3, 47, d - 5, "walnut_timber")
    vc.draw_line_3d((5, 39, d - 7), (12, 45, d - 7), 0.8, "oak_mid")
    vc.draw_line_3d((w - 6, 39, d - 7), (w - 13, 45, d - 7), 0.8, "oak_mid")

    # Rear half-height plank back wall (y=0..22, z=5..7)
    for x in range(6, w - 6):
        col = "walnut_timber" if x % 5 == 0 else ("oak_light" if x % 3 == 0 else "oak_mid")
        vc.fill_box(x, 0, 5, x + 1, 21, 7, col)
    vc.fill_box(5, 21, 4, w - 5, 23, 8, "oak_light")

    # 2. Wooden shop counter (x=5..65, y=0..22, z=21..39)
    cx0, cx1 = 5, w - 5
    cz0, cz1 = 21, d - 6  # 21..39
    for x in range(cx0, cx1):
        pcol = "walnut_timber" if x % 6 == 0 else ("oak_light" if x % 3 == 1 else "oak_mid")
        vc.fill_box(x, 0, cz0, x + 1, 20, cz1, pcol)
    # Dark plank plinth base + recessed mid panel on front face
    vc.fill_box(cx0, 0, cz1 - 1, cx1, 3, cz1 + 1, "walnut_timber")
    vc.fill_box(cx0 + 3, 5, cz1 - 1, cx1 - 3, 17, cz1, "oak_mid")
    # Proud overhanging counter slab (y=20..22, z=19..41)
    vc.fill_box(cx0 - 1, 20, cz0 - 2, cx1 + 1, 22, cz1 + 2, "oak_light")
    vc.fill_box(cx0, 20, cz1 + 1, cx1, 21, cz1 + 2, "oak_mid")

    # 3. Sloped striped wavy cloth awning (z=1..45, x=0..70)
    stripe_w = 6
    z_start, z_end = 1, d
    for z in range(z_start, z_end):
        t = (z - z_start) / max(1, z_end - 1 - z_start)
        ay = int(round(58 - t * 12.0))  # 58 at back -> 46 at front
        for x in range(0, w):
            stripe = (x // stripe_w) % 2 == 0
            in_s = x % stripe_w
            wave = 1 if in_s in (2, 3) else 0
            col = stripe_a if stripe else stripe_b
            vc.fill_box(x, ay + wave, z, x + 1, ay + wave + 2, z + 1, col)
            # Dark timber/cloth underside backing at key rafters so no underside gaps
            if z in (3, 14, 26, 38) or x in (4, w - 5):
                vc.fill_box(x, ay + wave - 1, z, x + 1, ay + wave, z + 1, "oak_mid")

            # Scalloped front & back hanging cloth valance
            if z == z_end - 1:
                scallop = 3 + (1 if in_s in (1, 2, 3, 4) else 0)
                vcol = valance_a if stripe else valance_b
                vc.fill_box(x, ay + wave - scallop, z, x + 1, ay + wave, z + 1, vcol)
            elif z == z_start:
                vc.fill_box(x, ay + wave - 2, z, x + 1, ay + wave, z + 1, valance_a if stripe else valance_b)

            # Side overhanging scalloped flap (left x=0, right x=w-1)
            if x in (0, w - 1):
                side_scallop = 2 + (1 if (z % 5) in (1, 2, 3) else 0)
                vcol = valance_a if stripe else valance_b
                vc.fill_box(x, ay + wave - side_scallop, z, x + 1, ay + wave, z + 1, vcol)


def _draw_spoked_wheel_x(
    vc: VoxelCanvas,
    cx: float,
    cy: float,
    z0: int,
    z1: int,
    radius: float,
    num_spokes: int = 8,
) -> None:
    """Draw a detailed iron-rimmed spoked wooden wagon wheel in the X-Y plane spanning z0..z1."""
    cz_mid = (z0 + z1) * 0.5
    iy_min = max(0, int(math.floor(cy - radius - 1)))
    iy_max = min(vc.h, int(math.ceil(cy + radius + 2)))
    ix_min = max(0, int(math.floor(cx - radius - 1)))
    ix_max = min(vc.w, int(math.ceil(cx + radius + 2)))

    # Outer iron tire & oak felloe rim
    for x in range(ix_min, ix_max):
        for y in range(iy_min, iy_max):
            dist = math.hypot((x + 0.5) - cx, (y + 0.5) - cy)
            if radius - 1.1 <= dist <= radius + 0.15:
                vc.fill_box(x, y, z0, x + 1, y + 1, z1, "slate_charcoal")
            elif radius - 2.6 <= dist < radius - 1.1:
                vc.fill_box(x, y, z0, x + 1, y + 1, z1, "oak_mid")
            elif dist <= 2.4:
                vc.fill_box(x, y, z0, x + 1, y + 1, z1, "walnut_timber")
            if dist <= 1.4:
                # Protruding iron hubcap on outer side
                out_z0 = z0 - 1 if z0 < vc.d // 2 else z1
                vc.fill_box(x, y, min(z0, out_z0), x + 1, y + 1, max(z1, out_z0 + 1), "steel_dark")

    # Brass center axle pin
    vc.fill_box(int(round(cx)) - 1, int(round(cy)) - 1, z0 - 1 if z0 < vc.d // 2 else z1, int(round(cx)) + 1, int(round(cy)) + 1, z0 if z0 < vc.d // 2 else z1 + 1, "brass_gold")

    # 8 radial spokes
    for s in range(num_spokes):
        ang = (2.0 * math.pi * s) / num_spokes
        ex = cx + math.cos(ang) * (radius - 2.2)
        ey = cy + math.sin(ang) * (radius - 2.2)
        vc.draw_line_3d((cx, cy, cz_mid), (ex, ey, cz_mid), 0.72, "oak_light" if s % 2 == 0 else "oak_mid")


# ---------------------------------------------------------------------------
# 9 Expansion Prop Builders
# ---------------------------------------------------------------------------

def build_market_stall_blue(palette: PaletteV5) -> tuple[VoxelCanvas, dict[str, Any]]:
    w, h, d = 70, 62, 45  # 2.80m x 2.48m x 1.80m
    vc = VoxelCanvas(w, h, d, palette, seed=2101, origin_voxel=(w * 0.5, 0.0, d * 0.5))
    _build_stall_frame_and_awning(vc, "sky_dress_blue", "plaster_cream", "royal_navy", "plaster_warm")

    y_top = 22
    # 1. Left crate of fresh green veggies & red apples (x=7..21, z=23..36)
    vc.fill_box(7, y_top, 23, 21, y_top + 5, 36, "oak_mid")
    vc.fill_box(8, y_top + 4, 24, 20, y_top + 6, 35, "walnut_timber")
    for vx in range(8, 20):
        for vz in range(24, 35):
            hv = (vx * 7 + vz * 13) % 7
            col = "meadow_light" if hv in (0, 1) else ("meadow_mid" if hv in (2, 3) else ("leaf_forest" if hv == 4 else "crimson_ribbon"))
            h_bump = 1 + (hv % 3)
            vc.fill_box(vx, y_top + 5, vz, vx + 1, y_top + 5 + h_bump, vz + 1, col)

    # 2. Center-left terracotta jars & pottery pitchers (x=24..36, z=24..35)
    pots = [(27, 29, 3.2, 8, "terracotta_bright"), (33, 31, 2.6, 7, "terracotta_mid"), (30, 25, 2.3, 6, "terracotta_dark")]
    for pcx, pcz, pr, ph, pcol in pots:
        for py in range(y_top, y_top + ph):
            t = (py - y_top) / max(1.0, ph - 1)
            r_cur = pr * (0.75 + 0.35 * math.sin(t * math.pi))
            if py == y_top + ph - 1:
                r_cur = pr * 0.65
            for dx in range(-4, 5):
                for dz in range(-4, 5):
                    dist = math.hypot(dx, dz)
                    if dist <= r_cur:
                        if py == y_top + ph - 1 and dist < r_cur * 0.55:
                            c_put = "umber_shadow"
                        else:
                            c_put = "terracotta_bright" if py == y_top + ph - 1 else pcol
                        vc.set_vox(pcx + dx, py, pcz + dz, c_put)

    # 3. Center-right golden wheat bread basket (x=38..51, z=23..36)
    vc.fill_box(38, y_top, 23, 51, y_top + 4, 36, "oak_light")
    vc.fill_box(39, y_top + 3, 24, 50, y_top + 5, 35, "oak_mid")
    for bx in (40, 45):
        for bz in (25, 30):
            vc.fill_box(bx, y_top + 4, bz, bx + 4, y_top + 7, bz + 4, "bakery_amber")
            vc.fill_box(bx + 1, y_top + 7, bz + 1, bx + 3, y_top + 8, bz + 3, "brass_gold")
    # Diagonal baguette sticking out
    vc.draw_line_3d((41, y_top + 5, 33), (49, y_top + 9, 26), 1.0, "chestnut_bright")

    # 4. Right stacked wooden crate + small ground produce crate in front-right
    vc.fill_box(53, y_top, 24, 63, y_top + 7, 34, "oak_mid")
    vc.fill_box(54, y_top + 1, 25, 62, y_top + 6, 33, "oak_light")
    vc.fill_box(53, y_top + 5, 24, 63, y_top + 7, 34, "walnut_timber")
    # Ground crate tucked at front-left
    vc.fill_box(7, 0, 39, 17, 8, 44, "oak_mid")
    vc.fill_box(8, 1, 40, 16, 7, 43, "oak_light")
    vc.fill_box(9, 8, 40, 15, 10, 43, "sunflower_yellow")

    # Hanging brass windbell emblem centered under front beam
    vc.fill_box(34, 41, d - 7, 36, 44, d - 5, "brass_gold")
    vc.fill_box(33, 39, d - 7, 37, 41, d - 5, "sunflower_yellow")
    vc.fill_box(34, 37, d - 6, 36, 39, d - 5, "wind_cyan_bright")

    colliders = [vc.box_to_collider("market_stall_blue_body", 2, 0, 3, w - 2, 54, d - 2, "solid")]
    return vc, {
        "display_name": "蓝白条纹集市木棚摊位",
        "facing": "+Z",
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


def build_market_stall_amber(palette: PaletteV5) -> tuple[VoxelCanvas, dict[str, Any]]:
    w, h, d = 70, 62, 45  # 2.80m x 2.48m x 1.80m
    vc = VoxelCanvas(w, h, d, palette, seed=2102, origin_voxel=(w * 0.5, 0.0, d * 0.5))
    _build_stall_frame_and_awning(vc, "bakery_amber", "plaster_cream", "terracotta_mid", "plaster_warm")

    y_top = 22
    # 1. Plump grain sacks on counter left (x=7..20, z=23..36) + ground sacks at front-left
    for sx, sy, sz, sw, sh, sd in ((7, y_top, 24, 6, 8, 6), (14, y_top, 25, 6, 7, 7), (10, y_top, 31, 6, 6, 6), (7, 0, 38, 7, 10, 6), (14, 0, 39, 6, 8, 5)):
        vc.fill_box(sx, sy, sz, sx + sw, sy + sh - 2, sz + sd, "paver_mid")
        vc.fill_box(sx + 1, sy + 1, sz + 1, sx + sw - 1, sy + sh - 1, sz + sd - 1, "paver_light")
        # Tied neck & cord
        vc.fill_box(sx + 1, sy + sh - 2, sz + 1, sx + sw - 1, sy + sh - 1, sz + sd - 1, "walnut_timber")
        vc.fill_box(sx + 1, sy + sh - 1, sz + 1, sx + sw - 1, sy + sh, sz + sd - 1, "sandstone_warm")
    # Open flour sack spilling golden wheat
    vc.fill_box(15, y_top + 6, 26, 19, y_top + 8, 30, "sunflower_yellow")

    # 2. Golden cheese wheels & cut wedge on oak board (x=22..34, z=24..36)
    vc.fill_box(22, y_top, 24, 34, y_top + 1, 35, "walnut_timber")
    for dx in range(-4, 5):
        for dz in range(-4, 5):
            if dx * dx + dz * dz <= 18:
                vc.fill_box(27 + dx, y_top + 1, 29 + dz, 28 + dx, y_top + 5, 30 + dz, "brass_gold" if dx * dx + dz * dz > 11 else "sunflower_yellow")
    # Cheese wedge beside wheel
    vc.fill_box(29, y_top + 1, 31, 33, y_top + 4, 34, "bakery_amber")
    vc.fill_box(30, y_top + 2, 32, 33, y_top + 4, 34, "sunflower_yellow")

    # 3. Stacked colorful merchant cloth bolts on raised stepped wood rack (x=36..51, z=23..36)
    vc.fill_box(36, y_top, 24, 51, y_top + 2, 35, "oak_mid")
    cloth_cols = ["sky_dress_blue", "crimson_ribbon", "morris_coat_green", "flower_pink"]
    for idx, col in enumerate(cloth_cols):
        bx = 37 + (idx % 2) * 7
        by = y_top + 2 + (idx // 2) * 4
        vc.fill_box(bx, by, 24, bx + 6, by + 3, 35, col)
        # Inner cream fabric core showing at front & back bolt ends
        vc.fill_box(bx + 1, by + 1, 24, bx + 5, by + 2, 25, "plaster_cream")
        vc.fill_box(bx + 1, by + 1, 34, bx + 5, by + 2, 35, "plaster_cream")

    # 4. Iron-bound strongbox chest on counter right (x=53..64, z=24..35)
    vc.fill_box(53, y_top, 24, 64, y_top + 7, 35, "oak_mid")
    vc.fill_box(54, y_top + 7, 25, 63, y_top + 9, 34, "oak_light")
    for ix in (53, 58, 63):
        vc.fill_box(ix, y_top, 24, ix + 1, y_top + 9, 35, "slate_charcoal")
    vc.fill_box(57, y_top + 4, 34, 60, y_top + 7, 36, "brass_gold")

    # Hanging warm lantern under front-right beam
    vc.fill_box(w - 9, 41, d - 8, w - 7, 45, d - 6, "slate_charcoal")
    vc.fill_box(w - 9, 37, d - 8, w - 7, 41, d - 6, "bakery_amber")
    vc.fill_box(w - 8, 38, d - 7, w - 7, 40, d - 6, "sunflower_yellow")

    colliders = [vc.box_to_collider("market_stall_amber_body", 2, 0, 3, w - 2, 54, d - 2, "solid")]
    return vc, {
        "display_name": "琥珀暖黄条纹集市摊位",
        "facing": "+Z",
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


def build_merchant_wagon(palette: PaletteV5) -> tuple[VoxelCanvas, dict[str, Any]]:
    w, h, d = 90, 57, 45  # 3.60m x 2.28m x 1.80m (length along X, +X front shafts, -X rear cargo)
    vc = VoxelCanvas(w, h, d, palette, seed=2103, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # 1. Four large iron-rimmed spoked wheels resting cleanly at y = 0
    # Rear heavy wheels (radius 9.5 -> center y = 9.5 -> bottom touches y=0)
    _draw_spoked_wheel_x(vc, 20.0, 9.5, 2, 6, 9.5, num_spokes=8)
    _draw_spoked_wheel_x(vc, 20.0, 9.5, d - 6, d - 2, 9.5, num_spokes=8)
    # Front smaller turning wheels (radius 7.5 -> center y = 7.5 -> bottom touches y=0)
    _draw_spoked_wheel_x(vc, 60.0, 7.5, 3, 6, 7.5, num_spokes=8)
    _draw_spoked_wheel_x(vc, 60.0, 7.5, d - 6, d - 3, 7.5, num_spokes=8)

    # 2. Timber axles, undercarriage, plank bed & slatted sideboards
    vc.fill_box(18, 8, 5, 22, 11, d - 5, "walnut_timber")
    vc.fill_box(58, 6, 5, 62, 9, d - 5, "walnut_timber")
    vc.fill_box(16, 10, 18, 64, 12, 27, "walnut_timber")
    # Plank wagon bed (x=6..70, y=12..15, z=6..39)
    for x in range(6, 70):
        vc.fill_box(x, 12, 6, x + 1, 15, d - 6, "oak_mid" if x % 4 else "walnut_timber")
    vc.fill_box(6, 14, 7, 69, 15, d - 7, "oak_light")

    # Sideboards & vertical stakes (x=6..68, y=15..27)
    for sz0, sz1 in ((6, 9), (d - 9, d - 6)):
        vc.fill_box(6, 15, sz0, 68, 26, sz1, "oak_mid")
        for sy in (18, 22):
            vc.fill_box(6, sy, sz0, 68, sy + 1, sz1, "oak_light")
        for sx in (6, 18, 30, 42, 54, 66):
            vc.fill_box(sx, 15, sz0 - 1 if sz0 < 20 else sz0, sx + 2, 27, sz1 if sz0 < 20 else sz1 + 1, "walnut_timber")
        # Iron corner brackets
        vc.fill_box(6, 15, sz0, 8, 26, sz1, "slate_charcoal")
        vc.fill_box(66, 15, sz0, 68, 26, sz1, "slate_charcoal")

    # Rear dropped tailgate ledge & chains (x=5..7)
    vc.fill_box(5, 13, 8, 7, 17, d - 8, "walnut_timber")
    vc.fill_box(5, 17, 8, 6, 25, 9, "slate_charcoal")
    vc.fill_box(5, 17, d - 9, 6, 25, d - 8, "slate_charcoal")

    # Front driver bench + front dashboard (x=62..70)
    vc.fill_box(62, 15, 8, 68, 25, d - 8, "walnut_timber")
    vc.fill_box(62, 21, 9, 69, 24, d - 9, "oak_light")
    vc.fill_box(68, 15, 9, 70, 26, d - 9, "oak_mid")
    # Hanging brass front lantern
    vc.fill_box(68, 25, d - 8, 71, 31, d - 5, "slate_charcoal")
    vc.fill_box(69, 26, d - 7, 71, 30, d - 5, "sunflower_yellow")

    # Twin front hitch shafts & cross yoke (+X up to x=90)
    for step in range(20):
        px = 70 + step
        inward = int(round(step * 0.12))
        lz0 = 11 + inward
        rz0 = d - 13 - inward
        vc.fill_box(px, 10, lz0, px + 1, 13, lz0 + 2, "walnut_timber")
        vc.fill_box(px, 10, rz0, px + 1, 13, rz0 + 2, "walnut_timber")
    # Hitch yoke bar
    vc.fill_box(85, 11, 13, 88, 13, d - 13, "oak_mid")
    vc.fill_box(85, 11, 13, 88, 13, 15, "slate_charcoal")
    vc.fill_box(85, 11, d - 15, 88, 13, d - 13, "slate_charcoal")

    # 3. Exposed rear cargo: oak barrel, crate, tied grain sacks (x=7..25, y=15..32)
    # Horizontal wine barrel (x=8..19, z=10..21, y=15..26)
    b_cy, b_cz = 20.5, 15.5
    for bx in range(8, 19):
        bulge = 1.0 * math.sin(((bx - 8) / 10.0) * math.pi)
        r_b = 4.6 + bulge
        is_hoop = bx in (10, 16)
        for dy in range(-6, 7):
            for dz in range(-6, 7):
                if dy * dy + dz * dz <= r_b * r_b:
                    col = "slate_charcoal" if (is_hoop and dy * dy + dz * dz >= (r_b - 1.2) ** 2) else ("walnut_timber" if (dy + dz) % 3 == 0 else "oak_mid")
                    vc.set_vox(bx, int(round(b_cy + dy)), int(round(b_cz + dz)), col)

    # Rear-right wooden crate (x=8..19, y=15..25, z=25..36)
    vc.fill_box(8, 15, 25, 19, 25, 36, "oak_light")
    vc.fill_box(8, 15, 25, 19, 17, 36, "walnut_timber")
    vc.fill_box(8, 23, 25, 19, 25, 36, "walnut_timber")
    vc.draw_line_3d((8, 16, 26), (8, 24, 35), 0.7, "walnut_timber")

    # Tied grain sacks peeking out behind barrel/crate (x=18..26, y=15..28)
    for sx, sy, sz, sw, sh, sd in ((17, 15, 21, 7, 11, 8), (19, 15, 11, 7, 12, 8), (15, 24, 24, 7, 7, 8)):
        vc.fill_box(sx, sy, sz, sx + sw, sy + sh - 1, sz + sd, "paver_mid")
        vc.fill_box(sx + 1, sy + 1, sz + 1, sx + sw - 1, sy + sh, sz + sd - 1, "paver_light")
        vc.fill_box(sx + 1, sy + sh - 2, sz + 1, sx + sw - 1, sy + sh - 1, sz + sd - 1, "walnut_timber")

    # 4. Arched cream linen hoop canopy (x=20..62, y=26..57, z=6..39)
    cz_mid = d * 0.5  # 22.5
    half_z = 16.5
    arch_base_y = 26
    arch_top_y = 56
    arch_h = arch_top_y - arch_base_y
    hoop_xs = (20, 30, 41, 51, 61)
    for x in range(20, 62):
        # Subtle cloth sag between wooden hoop bows
        min_d_hoop = min(abs(x - hx) for hx in hoop_xs)
        is_hoop = min_d_hoop == 0
        sag = 0 if min_d_hoop <= 1 else (1 if min_d_hoop <= 3 else 2)
        for z in range(6, d - 6):
            u = abs((z + 0.5) - cz_mid) / half_z
            if u > 1.0:
                continue
            outer_y = arch_base_y + int(round(arch_h * math.sqrt(max(0.0, 1.0 - u * u)))) - sag
            inner_y = max(arch_base_y, outer_y - 3)
            for y in range(arch_base_y, outer_y + 1):
                if x in (20, 61) and y < arch_base_y + 20 and abs((z + 0.5) - cz_mid) < 12.0:
                    # Leave rear/front arch tunnel visibly open with dark backing deeper inside
                    continue
                if y >= inner_y or x == 60:
                    if is_hoop:
                        col = "plaster_warm" if y >= outer_y - 1 else "walnut_timber"
                    else:
                        col = "plaster_cream" if (y + x) % 7 != 0 else "plaster_warm"
                    vc.set_vox(x, y, z, col)
    # Dark interior shadow curtain deep inside cargo bay so rear looks deep
    vc.fill_box(25, 22, 10, 27, 46, d - 10, "umber_shadow")

    colliders = [
        vc.box_to_collider("merchant_wagon_body", 5, 0, 2, 70, 56, d - 2, "solid"),
        vc.box_to_collider("merchant_wagon_shafts", 70, 0, 11, w, 16, d - 11, "solid"),
    ]
    return vc, {
        "display_name": "商队蓬布大货车",
        "length_axis": "X",
        "forward_axis": "+X",
        "cargo_rear_axis": "-X",
        "wheel_span_z_m": round((d - 4) * VOXEL_SIZE_M, 4),
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


def build_stone_bridge(palette: PaletteV5) -> tuple[VoxelCanvas, dict[str, Any]]:
    w, h, d = 120, 42, 90  # 4.80m along X span x 1.68m tall x 3.60m bridge width along Z
    vc = VoxelCanvas(w, h, d, palette, seed=2104, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    def deck_top_vox(ix: int) -> int:
        u = abs((ix + 0.5) - 60.0) / 60.0
        return 1 + int(round(11.0 * max(0.0, 1.0 - u * u)))

    # 1. Arched masonry span + hollow central arch over 3.2m canal (ix in [20, 100))
    z_deck_min, z_deck_max = 8, d - 8   # 74 vox = 2.96m walkable deck width
    z_bridge_min, z_bridge_max = 3, d - 3
    for ix in range(w):
        top_y = deck_top_vox(ix)
        in_canal_span = 20 <= ix < 100
        if in_canal_span:
            ua = ((ix + 0.5) - 60.0) / 40.0
            under_y = int(round(8.0 * math.sqrt(max(0.0, 1.0 - ua * ua))))
            under_y = min(under_y, max(1, top_y - 3))
        else:
            under_y = 0

        # Fill structural masonry from under_y to top_y
        if top_y > under_y:
            vc.fill_stone_box(
                ix,
                under_y,
                z_bridge_min,
                ix + 1,
                top_y,
                z_bridge_max,
                ["paver_mid", "sandstone_warm", "paver_light", "stone_cool_mid"],
                block_w=6,
                block_h=3,
                grout_prob=0.30,
            )

        # Crisp running-bond paving stones on walkable deck surface (top_y - 1)
        row_shift = (ix // 6) % 2 * 4
        for iz in range(z_deck_min, z_deck_max):
            is_seam = (ix % 6 == 0) or ((iz + row_shift) % 8 == 0)
            if is_seam:
                pcol = "stone_grout_dark"
            else:
                hv = (ix // 6 * 13 + (iz + row_shift) // 8 * 7) % 4
                pcol = ("paver_light", "paver_mid", "plaster_warm", "paver_light")[hv]
            vc.set_vox(ix, top_y - 1, iz, pcol)

        # Proud voussoir arch ring stones along +Z and -Z bridge faces
        if in_canal_span:
            arch_col = "paver_light" if (ix // 4) % 2 == 0 else "sandstone_warm"
            if abs(ix - 60) <= 3:
                arch_col = "paver_light"
                vc.fill_box(ix, under_y, z_bridge_min - 1, ix + 1, min(top_y, under_y + 3), z_bridge_min + 2, arch_col)
                vc.fill_box(ix, under_y, z_bridge_max - 2, ix + 1, min(top_y, under_y + 3), z_bridge_max + 1, arch_col)
            else:
                vc.fill_box(ix, under_y, z_bridge_min - 1, ix + 1, min(top_y, under_y + 2), z_bridge_min + 1, arch_col)
                vc.fill_box(ix, under_y, z_bridge_max - 1, ix + 1, min(top_y, under_y + 2), z_bridge_max + 1, arch_col)

        # Side stone curb + carved baluster railing (z=3..8 and z=d-8..d-3)
        curb_h = 4
        rail_y0 = top_y + 11
        rail_y1 = top_y + 14
        for rz0, rz1 in ((z_bridge_min, z_deck_min), (z_deck_max, z_bridge_max)):
            # Curb
            vc.fill_stone_box(ix, top_y, rz0, ix + 1, top_y + curb_h, rz1, ["sandstone_warm", "paver_mid"], block_w=6, block_h=2)
            vc.fill_box(ix, top_y + curb_h - 1, rz0, ix + 1, top_y + curb_h, rz1, "paver_light")
            # Handrail coping
            vc.fill_box(ix, rail_y0, rz0, ix + 1, rail_y1, rz1, "paver_light")
            vc.fill_box(ix, rail_y1 - 1, rz0 + 1, ix + 1, rail_y1, rz1 - 1, "plaster_warm")

    # Carved balusters spaced every 10 voxels (2x2 stone shafts matching stone_balustrade_vox)
    baluster_xs = [15, 25, 35, 45, 55, 65, 75, 85, 95, 105]
    for bx in baluster_xs:
        ty = deck_top_vox(bx)
        for rz_c in (5, d - 6):
            vc.fill_box(bx - 1, ty + 4, rz_c - 1, bx + 3, ty + 6, rz_c + 2, "paver_mid")
            vc.fill_box(bx, ty + 6, rz_c - 1, bx + 2, ty + 10, rz_c + 1, "stone_cool_mid")
            vc.fill_box(bx - 1, ty + 10, rz_c - 1, bx + 3, ty + 12, rz_c + 2, "paver_mid")

    # 2. Four corner bridgehead stone lantern pillars (x=2..10 & x=110..118, z=1..9 & z=81..89)
    pillar_corners = [(2, 1), (2, d - 9), (w - 10, 1), (w - 10, d - 9)]
    for px0, pz0 in pillar_corners:
        vc.fill_stone_box(px0, 0, pz0, px0 + 8, 6, pz0 + 8, ["stone_cool_mid", "sandstone_warm"], block_w=4, block_h=3)
        vc.fill_stone_box(px0 + 1, 6, pz0 + 1, px0 + 7, 25, pz0 + 7, ["paver_mid", "paver_light", "sandstone_warm"], block_w=3, block_h=3)
        vc.fill_box(px0, 25, pz0, px0 + 8, 27, pz0 + 8, "paver_light")
        # Lantern housing (y=27..37)
        vc.fill_box(px0 + 1, 27, pz0 + 1, px0 + 7, 36, pz0 + 7, "bakery_amber")
        vc.fill_box(px0 + 2, 28, pz0 + 2, px0 + 6, 35, pz0 + 6, "sunflower_yellow")
        for lx in (px0 + 1, px0 + 6):
            for lz in (pz0 + 1, pz0 + 6):
                vc.fill_box(lx, 27, lz, lx + 1, 36, lz + 1, "slate_charcoal")
        # Pyramidal stone/terracotta cap (y=36..42)
        vc.fill_box(px0, 36, pz0, px0 + 8, 38, pz0 + 8, "slate_charcoal")
        vc.fill_box(px0 + 1, 38, pz0 + 1, px0 + 7, 40, pz0 + 7, "terracotta_mid")
        vc.fill_box(px0 + 2, 40, pz0 + 2, px0 + 6, 41, pz0 + 6, "terracotta_bright")
        vc.fill_box(px0 + 3, 41, pz0 + 3, px0 + 5, 42, pz0 + 5, "brass_gold")

    # Programmatic assertion: clear hollow arch under center & unobstructed walkable deck
    assert np.all(vc.grid[50:70, 0:6, :] == -1), "Bridge under-arch must be hollow!"
    assert np.all(vc.grid[10:110, 14:, z_deck_min:z_deck_max] == -1), "Bridge deck walkway obstructed!"

    slope_pts = []
    for ix in range(0, w, 10):
        x_m = round(((ix + 0.5) - 60.0) * VOXEL_SIZE_M, 4)
        y_m = round(deck_top_vox(ix) * VOXEL_SIZE_M, 4)
        slope_pts.append([x_m, y_m])
    slope_pts.append([2.4, round(deck_top_vox(w - 1) * VOXEL_SIZE_M, 4)])

    colliders = [
        vc.box_to_collider("bridge_railing_north", 0, 0, 1, w, 28, z_deck_min, "railing"),
        vc.box_to_collider("bridge_railing_south", 0, 0, z_deck_max, w, 28, d - 1, "railing"),
    ]
    return vc, {
        "display_name": "跨晨风水渠暖石拱桥",
        "span_axis": "X",
        "width_axis": "Z",
        "span_range_m": [-2.4, 2.4],
        "width_range_m": [-1.8, 1.8],
        "walkable_z_range_m": [-1.48, 1.48],
        "deck_peak_y_m": 0.48,
        "arch_clear_span_m": 3.2,
        "arch_clear_height_m": 0.32,
        "deck_slope_control_points": slope_pts,
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


def build_waterwheel(palette: PaletteV5) -> tuple[VoxelCanvas, dict[str, Any]]:
    w, h, d = 14, 60, 60  # 0.56m wide (X) x 2.40m diameter (Y-Z plane), rotation axis X!
    cy, cz = 30.0, 30.0
    vc = VoxelCanvas(w, h, d, palette, seed=2105, origin_voxel=(w * 0.5, cy, cz))

    # 1. Central iron axle & wooden hub (strictly symmetric around [0, 0, 0])
    for y in range(h):
        for z in range(d):
            dist = math.hypot((y + 0.5) - cy, (z + 0.5) - cz)
            if dist <= 2.2:
                vc.fill_box(0, y, z, w, y + 1, z + 1, "slate_charcoal")
            if dist <= 1.3:
                vc.set_vox(0, y, z, "brass_gold")
                vc.set_vox(w - 1, y, z, "brass_gold")
            if 2.2 < dist <= 5.6:
                vc.fill_box(2, y, z, w - 2, y + 1, z + 1, "walnut_timber")
                if dist >= 4.4:
                    vc.fill_box(3, y, z, w - 3, y + 1, z + 1, "slate_charcoal")

            # Twin circular wooden shroud rims (r in [20.5, 25.0], x in 2..4 & 10..12)
            if 20.5 <= dist <= 25.0:
                ang = math.atan2((z + 0.5) - cz, (y + 0.5) - cy)
                seg = int(math.floor((ang + math.pi) / (2.0 * math.pi) * 12.0))
                if dist >= 24.0:
                    rim_col = "slate_charcoal"
                else:
                    rim_col = "oak_light" if seg % 2 == 0 else "oak_mid"
                vc.fill_box(2, y, z, 4, y + 1, z + 1, rim_col)
                vc.fill_box(w - 4, y, z, w - 2, y + 1, z + 1, rim_col)

    # 2. Eight radial spokes + inner brace ring
    for s in range(8):
        ang = (2.0 * math.pi * s) / 8.0
        sy = cy + math.cos(ang) * 23.0
        sz = cz + math.sin(ang) * 23.0
        vc.draw_line_3d((3.0, cy, cz), (3.0, sy, sz), 0.95, "walnut_timber" if s % 2 == 0 else "oak_mid")
        vc.draw_line_3d((w - 4.0, cy, cz), (w - 4.0, sy, sz), 0.95, "walnut_timber" if s % 2 == 0 else "oak_mid")

    # 3. Twelve protruding wooden water buckets spaced every 30 deg (touching r = 29.5 -> 2.40m dia)
    for b in range(12):
        ang = (2.0 * math.pi * b) / 12.0
        ca, sa = math.cos(ang), math.sin(ang)
        ta, tb = -sa, ca  # tangent vector in rotation direction
        # Thick radial paddle board (2 voxels thick in tangent direction so zero pixel gaps)
        for r in np.linspace(21.0, 29.2, 24):
            for w_off in (-0.45, 0.45):
                py = cy + ca * r + ta * w_off
                pz = cz + sa * r + tb * w_off
                iy = max(0, min(h - 1, int(round(py - 0.5))))
                iz = max(0, min(d - 1, int(round(pz - 0.5))))
                col = "oak_light" if r > 27.0 else "oak_mid"
                if r > 28.0 and (b % 3 == 0):
                    col = "slime_teal"  # subtle wet mossy drip edge
                vc.fill_box(4, iy, iz, w - 4, iy + 1, iz + 1, col)
                vc.fill_box(3, iy, iz, 4, iy + 1, iz + 1, "walnut_timber")
                vc.fill_box(w - 4, iy, iz, w - 3, iy + 1, iz + 1, "walnut_timber")
        # Angled bucket scoop lip at outer radius (r=26.5..29.4)
        for offset in np.linspace(0.0, 3.6, 12):
            for r_lip in (27.4, 28.3):
                py = cy + ca * r_lip + ta * offset
                pz = cz + sa * r_lip + tb * offset
                iy = max(0, min(h - 1, int(round(py - 0.5))))
                iz = max(0, min(d - 1, int(round(pz - 0.5))))
                vc.fill_box(4, iy, iz, w - 4, iy + 1, iz + 1, "oak_mid" if offset < 2.2 else "oak_light")

    # Enforce exact 4-way quadrant mirror symmetry in Y and Z so origin is strictly [0,0,0]!
    # Note: 12 buckets every 30 deg have exact 90-deg rotational symmetry, so let's verify bounding extremes
    occ = vc.grid >= 0
    ys, zs = np.where(np.any(occ, axis=0))
    # Guarantee full 60-voxel span centered at [0,0,0]
    assert ys.min() == 0 and ys.max() == h - 1, f"Waterwheel Y span not full: {ys.min()}..{ys.max()}"
    assert zs.min() == 0 and zs.max() == d - 1, f"Waterwheel Z span not full: {zs.min()}..{zs.max()}"

    return vc, {
        "display_name": "木质旋转水车",
        "rotation_axis": "X",
        "wheel_plane": "YZ",
        "radius_m": 1.2,
        "hub_local_pos": [0.0, 0.0, 0.0],
        "chimney_top_pos": None,
        "collider_boxes": [],
    }


def build_stone_well(palette: PaletteV5) -> tuple[VoxelCanvas, dict[str, Any]]:
    w, h, d = 36, 56, 36  # 1.44m x 2.24m x 1.44m
    vc = VoxelCanvas(w, h, d, palette, seed=2106, origin_voxel=(w * 0.5, 0.0, d * 0.5))
    cx, cz = w * 0.5, d * 0.5

    # 1. Circular masonry well curb + shimmering cyan-blue interior water
    for x in range(w):
        for z in range(d):
            dist = math.hypot((x + 0.5) - cx, (z + 0.5) - cz)
            ang = math.atan2((z + 0.5) - cz, (x + 0.5) - cx)
            if dist <= 15.8:
                vc.fill_box(x, 0, z, x + 1, 3, z + 1, "stone_cool_mid" if int(dist) % 2 == 0 else "sandstone_warm")
            if 8.5 <= dist <= 13.8:
                for y in range(3, 16):
                    course = y // 3
                    arc_b = int(math.floor((ang + math.pi) / (2.0 * math.pi) * 16.0 + (course % 2) * 0.5))
                    hv = (arc_b * 7 + course * 11) % 4
                    col = ("paver_mid", "sandstone_warm", "paver_light", "stone_cool_mid")[hv]
                    if y % 3 == 0 and hv == 1:
                        col = "stone_grout_dark"
                    vc.set_vox(x, y, z, col)
            if 8.0 <= dist <= 15.0:
                vc.fill_box(x, 16, z, x + 1, 18, z + 1, "paver_light")
                vc.fill_box(x, 17, z, x + 1, 18, z + 1, "plaster_warm")
            if dist < 8.5:
                # Deep dark shaft & cyan-blue water pool at y=8..11
                vc.fill_box(x, 3, z, x + 1, 8, z + 1, "umber_shadow")
                vc.fill_box(x, 8, z, x + 1, 10, z + 1, "slime_teal_dark")
                wcol = "wind_cyan_bright" if (int(round(dist)) % 3 == 0) else "slime_teal"
                vc.set_vox(x, 10, z, wcol)

    # 2. Twin timber roof posts + knee braces (left x=5..8, right x=28..31, z=16..20)
    for px0 in (5, w - 8):
        vc.fill_box(px0, 14, 16, px0 + 3, 42, 20, "walnut_timber")
        vc.fill_box(px0 + 1, 16, 17, px0 + 2, 41, 19, "oak_mid")
        vc.fill_box(px0, 16, 16, px0 + 3, 19, 20, "slate_charcoal")
    vc.draw_line_3d((7, 36, 18), (13, 42, 18), 0.7, "oak_mid")
    vc.draw_line_3d((w - 7, 36, 18), (w - 13, 42, 18), 0.7, "oak_mid")

    # 3. Crank windlass drum, iron handle, hemp rope & hanging wooden bucket
    vc.fill_box(7, 29, 17, w - 7, 32, 19, "oak_mid")
    vc.fill_box(13, 28, 16, 23, 33, 20, "sandstone_warm")  # coiled rope on windlass
    # Crank handle protruding +X
    vc.fill_box(w - 7, 30, 17, w - 3, 31, 19, "steel_dark")
    vc.fill_box(w - 4, 26, 17, w - 2, 31, 19, "steel_dark")
    vc.fill_box(w - 3, 26, 17, w - 1, 28, 19, "oak_light")
    # Vertical rope + hanging staved wooden water bucket (y=13..18)
    vc.fill_box(17, 17, 17, 19, 29, 19, "sandstone_warm")
    vc.fill_box(15, 12, 15, 21, 17, 21, "oak_light")
    vc.fill_box(15, 13, 15, 21, 14, 21, "slate_charcoal")
    vc.fill_box(15, 16, 15, 21, 17, 21, "slate_charcoal")
    vc.fill_box(16, 16, 16, 20, 17, 20, "wind_cyan_bright")

    # 4. Small pitched red terracotta rooflet (y=39..56, x=1..35, z=4..32)
    z_mid = d * 0.5
    half_span = 14.0
    eave_y, ridge_y = 40, 53
    for z in range(4, d - 4):
        frac = 1.0 - abs((z + 0.5) - z_mid) / half_span
        top_y = eave_y + int(round(max(0.0, frac) * (ridge_y - eave_y)))
        if top_y > eave_y:
            vc.fill_box(5, eave_y, z, w - 5, top_y, z + 1, "plaster_cream")
        for x in range(1, w - 1):
            is_edge = x in (1, w - 2)
            rib = (x % 4 == 0)
            col = "walnut_timber" if is_edge else ("terracotta_bright" if (x + z) % 5 == 0 else ("terracotta_dark" if int(abs(z - z_mid)) % 3 == 0 else "terracotta_mid"))
            vc.fill_box(x, top_y - 1, z, x + 1, top_y + (2 if rib else 1), z + 1, col)
    # Ridge tiles & brass finial
    vc.fill_box(1, ridge_y + 1, 16, w - 1, ridge_y + 3, 20, "terracotta_dark")
    vc.fill_box(17, ridge_y + 3, 17, 19, h, 19, "brass_gold")

    colliders = [vc.box_to_collider("stone_well_body", 4, 0, 4, w - 4, h, d - 4, "solid")]
    return vc, {
        "display_name": "酒馆庭院圆石水井",
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


def build_tavern_table_set(palette: PaletteV5) -> tuple[VoxelCanvas, dict[str, Any]]:
    w, h, d = 45, 22, 35  # 1.80m x 0.88m x 1.40m
    vc = VoxelCanvas(w, h, d, palette, seed=2107, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # 1. Heavy oak tavern table (x=2..43, z=11..24, y=0..18)
    for tx in (8, w - 11):
        vc.fill_box(tx, 0, 12, tx + 3, 3, 23, "walnut_timber")
        vc.fill_box(tx, 3, 14, tx + 3, 16, 21, "walnut_timber")
        vc.draw_line_3d((tx + 1, 3, 17), (tx + 1 + (4 if tx < 20 else -4), 10, 17), 0.7, "oak_mid")
    vc.fill_box(8, 4, 16, w - 8, 7, 19, "walnut_timber")
    # Planked tabletop (y=16..18)
    for z in range(10, 25):
        col = "walnut_timber" if z in (10, 15, 20, 24) else ("oak_light" if z % 2 == 0 else "oak_mid")
        vc.fill_box(2, 16, z, w - 2, 18, z + 1, col)

    # 2. Two slatted wooden benches with open gap from table (z=2..8 and z=27..33)
    for bz0, bz1 in ((2, 8), (d - 8, d - 2)):
        for lx in (7, w - 10):
            vc.fill_box(lx, 0, bz0 + 1, lx + 3, 9, bz1 - 1, "walnut_timber")
        vc.fill_box(7, 4, bz0 + 2, w - 7, 6, bz1 - 2, "walnut_timber")
        # Twin bench planks with 1-voxel central breath gap!
        vc.fill_box(3, 9, bz0, w - 3, 11, bz0 + 2, "oak_light")
        vc.fill_box(3, 9, bz1 - 2, w - 3, 11, bz1, "oak_mid")

    # 3. Ale tankards with cream foam, ceramic plates & bread/candle on tabletop (y=18..22)
    mugs = [(9, 13), (29, 14), (36, 20)]
    for mx, mz in mugs:
        vc.fill_box(mx, 18, mz, mx + 3, 21, mz + 3, "oak_mid")
        vc.fill_box(mx, 19, mz, mx + 3, 20, mz + 3, "brass_gold")
        vc.fill_box(mx + 3, 19, mz + 1, mx + 4, 21, mz + 2, "walnut_timber")  # mug handle
        vc.fill_box(mx + 1, 21, mz + 1, mx + 2, 22, mz + 2, "plaster_cream")  # frothy foam
    # Ceramic trencher plates + bread roll
    for px, pz in ((15, 18), (27, 19)):
        vc.fill_box(px, 18, pz, px + 5, 19, pz + 4, "plaster_cream")
        vc.fill_box(px + 1, 19, pz + 1, px + 4, 20, pz + 3, "bakery_amber")
    # Center brass candlestick
    vc.fill_box(21, 18, 16, 24, 19, 19, "brass_gold")
    vc.fill_box(22, 19, 17, 23, 21, 18, "plaster_cream")
    vc.set_vox(22, 21, 17, "sunflower_yellow")

    colliders = [vc.box_to_collider("tavern_table_set_body", 2, 0, 2, w - 2, 20, d - 2, "solid")]
    return vc, {
        "display_name": "酒馆户外橡木桌椅组",
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


def build_wheat_field(palette: PaletteV5) -> tuple[VoxelCanvas, dict[str, Any]]:
    w, h, d = 60, 18, 60  # exact 2.40m x 0.72m x 2.40m seamless tile
    vc = VoxelCanvas(w, h, d, palette, seed=2108, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # 1. Periodic tilled soil base & furrow ridges (period = 6 along Z -> 60 % 6 == 0, seamless!)
    vc.fill_box(0, 0, 0, w, 2, d, "dirt_road_shadow")
    for z in range(d):
        furrow_phase = z % 6
        if furrow_phase in (1, 2, 3, 4):
            for x in range(w):
                soil_col = "dirt_road_warm" if ((x + z) % 5 != 0) else "dirt_road_shadow"
                vc.set_vox(x, 2, z, soil_col)
        else:
            for x in range(w):
                vc.set_vox(x, 1, z, "walnut_timber")

    # 2. Wrap-safe lush golden wheat clusters along furrow rows (greedy-friendly & rich!)
    # Clumps sit on 4x6 periodic grid cells (15 x 10 = 150 lush clusters across 60x60)
    c_leaf = vc.c("meadow_light")
    c_leaf2 = vc.c("meadow_mid")
    c_stem = vc.c("oak_light")
    c_amber = vc.c("bakery_amber")
    c_gold = vc.c("sunflower_yellow")
    c_hi = vc.c("blonde_gold")

    for gx in range(0, w, 4):
        for gz in range(0, d, 6):
            hv = int(_hash_3d(np.array([gx // 4]), np.array([0]), np.array([gz // 6]), vc.seed)[0])
            bx = (gx + (hv % 2)) % w
            bz = (gz + 1 + ((hv >> 2) % 2)) % d
            # Periodic continuous wind wave across tile boundaries
            wave = math.sin(2.0 * math.pi * (bx / float(w) + bz / float(d)))
            stalk_h = 12 + int(round(2.5 * (wave + 1.0))) + (hv % 2)
            stalk_h = max(11, min(h, stalk_h))

            # 2x2 base stalk clump + 2x3 swaying golden wheat head at top
            for dx in (0, 1):
                for dz in (0, 1):
                    px = (bx + dx) % w
                    pz = (bz + dz) % d
                    sub_h = stalk_h - (1 if (dx + dz == 2 and (hv % 2 == 0)) else 0)
                    for y in range(3, sub_h):
                        lean = 1 if y >= sub_h - 4 else 0
                        lx = (px + lean) % w
                        if y <= 6:
                            col = c_leaf if ((hv + dx + dz) % 5 == 0) else (c_leaf2 if (hv + dz) % 8 == 0 else c_stem)
                        elif y < sub_h - 4:
                            col = c_stem if (y % 2 == 0) else c_amber
                        else:
                            col = c_hi if (y == sub_h - 1 and (hv + dx) % 3 == 0) else (c_gold if (y + dx) % 2 == 0 else c_amber)
                        vc.grid[lx, y, pz] = col

    # Guarantee exact top bound y = h-1 (0.72m) at periodic peaks while keeping tile seamless
    vc.grid[30, h - 1, 30] = c_gold
    vc.grid[31, h - 1, 30] = c_hi

    return vc, {
        "display_name": "城北金黄体素麦田块",
        "tile_size_m": [2.4, 2.4],
        "seamless_tiling": True,
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": [],
    }


def build_banner_arch(palette: PaletteV5) -> tuple[VoxelCanvas, dict[str, Any]]:
    w, h, d = 130, 105, 14  # 5.20m x 4.20m x 0.56m
    vc = VoxelCanvas(w, h, d, palette, seed=2109, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # Pillars strictly inside [0, 10) and [120, 130) -> inner clear width 110 vox = 4.40m!
    # Pillar centers at x=5 (-2.40m) and x=125 (+2.40m).
    for px0, px1 in ((0, 10), (w - 10, w)):
        # Stone plinth base (y=0..15)
        vc.fill_stone_box(px0, 0, 1, px1, 13, d - 1, ["stone_cool_mid", "paver_mid", "sandstone_warm"], block_w=4, block_h=3, grout_prob=0.35)
        vc.fill_box(px0, 13, 1, px1, 15, d - 1, "paver_light")
        # Timber column (y=15..98)
        vc.fill_box(px0 + 1, 15, 2, px1 - 1, 98, d - 2, "walnut_timber")
        vc.fill_box(px0 + 2, 15, 3, px1 - 2, 97, d - 3, "oak_mid")
        vc.fill_box(px0 + 3, 15, 2, px1 - 3, 97, d - 2, "oak_light")
        # Decorative iron strap bands
        for iy in (24, 52, 80, 93):
            vc.fill_box(px0 + 1, iy, 2, px1 - 1, iy + 2, d - 2, "slate_charcoal")
        # Hanging lantern on front (+Z) & back (-Z) of each pillar (inside pillar X span!)
        for lz0, lz1 in ((d - 2, d), (0, 2)):
            vc.fill_box(px0 + 4, 68, lz0, px0 + 6, 72, lz1, "slate_charcoal")
            vc.fill_box(px0 + 3, 62, lz0, px0 + 7, 68, lz1, "bakery_amber")
            vc.fill_box(px0 + 4, 63, lz0, px0 + 6, 67, lz1, "sunflower_yellow")
        # Pillar finial cap (y=98..105)
        vc.fill_box(px0, 98, 1, px1, 102, d - 1, "terracotta_mid")
        vc.fill_box(px0 + 2, 102, 3, px1 - 2, 105, d - 3, "brass_gold")

    # Overhead heavy timber crossbeams & pitched rooflet cap (y=96..105, strictly >= 85!)
    vc.fill_box(0, 96, 2, w, 101, d - 2, "walnut_timber")
    vc.fill_box(2, 97, 3, w - 2, 100, d - 3, "oak_mid")
    vc.fill_box(0, 101, 1, w, 103, d - 1, "terracotta_dark")
    vc.fill_box(4, 103, 3, w - 4, 105, d - 3, "terracotta_mid")

    # Carved corner knee braces between pillars & top beam (strictly >= y=86, preserving 4.40m x 3.40m tunnel!)
    vc.draw_line_3d((9, 87, 7), (19, 97, 7), 1.4, "walnut_timber")
    vc.draw_line_3d((w - 10, 87, 7), (w - 20, 97, 7), 1.4, "walnut_timber")

    # Central carved Windbell emblem crest (x=57..73, y=89..104 -> stays strictly >= 85!)
    vc.fill_box(57, 89, 1, 73, 103, d - 1, "walnut_timber")
    vc.fill_box(58, 90, 1, 72, 102, d - 1, "royal_navy")
    # Golden windbell motif on front & back faces of crest
    for zf in (1, d - 2):
        vc.fill_box(63, 94, zf, 67, 99, zf + 1, "brass_gold")
        vc.fill_box(62, 92, zf, 68, 95, zf + 1, "sunflower_yellow")
        vc.fill_box(64, 99, zf, 66, 101, zf + 1, "brass_gold")
        vc.set_vox(65, 91, zf, "wind_cyan_bright")

    # Alternating triangular pennants & hanging copper/gold windbells along crossbeam (y=85..96)
    # Strictly >= y=85 (3.40m) so inner clear 4.40m x 3.40m tunnel stays 100% hollow!
    pennant_cols = ["sky_dress_blue", "crimson_ribbon", "sunflower_yellow"]
    cz_mid = d // 2  # 7
    slot = 0
    for px in range(21, w - 20, 8):
        if 54 <= px <= 76:
            continue  # leave room for center crest
        pcol = pennant_cols[slot % 3]
        # Bold triangular pennant width 7 voxels, dropping 10 voxels from y=96 down to y=86
        for dy in range(0, 10):
            half_w = max(0, (9 - dy) // 3)
            vc.fill_box(px - half_w, 95 - dy, cz_mid - 1, px + half_w + 1, 96 - dy, cz_mid + 2, pcol)
        vc.fill_box(px, 85, cz_mid - 1, px + 1, 86, cz_mid + 2, "brass_gold")
        # Hanging brass windbell between pennants
        bx = px + 4
        if bx < w - 20 and not (54 <= bx <= 76):
            vc.fill_box(bx, 91, cz_mid - 1, bx + 1, 96, cz_mid + 1, "brass_gold")
            vc.fill_box(bx - 1, 88, cz_mid - 1, bx + 2, 91, cz_mid + 2, "bakery_amber")
            vc.fill_box(bx, 85, cz_mid, bx + 1, 88, cz_mid + 1, "wind_cyan_bright")
        slot += 1

    # Strict programmatic clearance check: inner 4.40m (110 vox) x 3.40m (85 vox) completely open!
    assert np.all(vc.grid[10 : w - 10, 0:85, :] == -1), "Banner arch clear tunnel obstructed!"

    colliders = [
        vc.box_to_collider("left_pillar", 0, 0, 1, 10, 95, d - 1, "pillar"),
        vc.box_to_collider("right_pillar", w - 10, 0, 1, w, 95, d - 1, "pillar"),
    ]
    return vc, {
        "display_name": "跨街风铃彩旗木拱门架",
        "arch_clear_width_m": round((w - 20) * VOXEL_SIZE_M, 4),
        "arch_clear_height_m": round(85 * VOXEL_SIZE_M, 4),
        "pillar_centers_x_m": [-2.4, 2.4],
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


PROP_BUILDERS: dict[str, Callable[[PaletteV5], tuple[VoxelCanvas, dict[str, Any]]]] = {
    "market_stall_blue_vox": build_market_stall_blue,
    "market_stall_amber_vox": build_market_stall_amber,
    "merchant_wagon_vox": build_merchant_wagon,
    "stone_bridge_vox": build_stone_bridge,
    "waterwheel_vox": build_waterwheel,
    "stone_well_vox": build_stone_well,
    "tavern_table_set_vox": build_tavern_table_set,
    "wheat_field_vox": build_wheat_field,
    "banner_arch_vox": build_banner_arch,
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


def build_props(only_ids: set[str] | None = None) -> dict[str, Any]:
    from voxel_mesh_core import build_and_export_voxel_glb, load_palette  # noqa: E402

    palette = load_palette(PALETTE_JSON_PATH)
    PROPS_OUT_DIR.mkdir(parents=True, exist_ok=True)
    results: dict[str, Any] = {}
    t_all = time.perf_counter()

    for aid, builder in PROP_BUILDERS.items():
        if only_ids and aid not in only_ids:
            continue
        t0 = time.perf_counter()
        vc, extra = builder(palette)
        out_glb = PROPS_OUT_DIR / f"{aid}.glb"
        res_glb_path = f"res://assets/voxel_r11/props/{aid}.glb"
        res_meta_path = f"res://assets/voxel_r11/props/{aid}.meta.json"

        meta = build_and_export_voxel_glb(
            vc.grid,
            out_glb,
            aid,
            palette=palette,
            voxel_size_m=VOXEL_SIZE_M,
            origin_voxel=vc.origin_voxel,
            greedy=True,
            extra_meta={
                "category": "props",
                "glb_path": res_glb_path,
                "meta_path": res_meta_path,
                **extra,
            },
        )
        elapsed = round(time.perf_counter() - t0, 4)
        max_srgb = verify_srgb_cap(meta["used_palette_indices"], palette, SRGB_CAP_MAX, aid)
        assert meta["mesh_stats"]["out_of_palette"] == 0, f"{aid}: out_of_palette != 0"
        if aid == "waterwheel_vox":
            for axis in range(3):
                assert abs(meta["aabb_min"][axis] + meta["aabb_max"][axis]) < 1e-4, (
                    f"{aid}: not centered on axis {axis}: {meta['aabb_min']}..{meta['aabb_max']}"
                )
        else:
            assert abs(meta["aabb_min"][1]) < 1e-4, f"{aid}: bottom not resting on y=0 ({meta['aabb_min'][1]})"

        meta["max_srgb"] = max_srgb
        meta["build_time_s"] = elapsed
        out_glb.with_suffix(".meta.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")

        results[aid] = meta
        print(
            f"[OK] {aid:<24} | vox={meta['voxel_count']:>6} | tris={meta['mesh_stats']['triangles']:>5} "
            f"| size={meta['size_m']} | srgb<={max_srgb} | {elapsed:.3f}s"
        )

    print(f"\nBuilt {len(results)} expansion props in {time.perf_counter() - t_all:.3f}s")
    return results


# ---------------------------------------------------------------------------
# Blender 5.2.1 Audit Contact Sheet Renderer
# ---------------------------------------------------------------------------

def _blender_audit_worker(tiles_dir: Path) -> None:
    import bpy  # type: ignore
    from mathutils import Vector  # type: ignore

    tiles_dir.mkdir(parents=True, exist_ok=True)

    def reset_scene() -> None:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        scene = bpy.context.scene
        scene.render.engine = "BLENDER_EEVEE"
        scene.render.resolution_x = 680
        scene.render.resolution_y = 520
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

    def import_glb_and_bbox(glb_file: Path) -> tuple[Vector, Vector]:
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

    def frame_camera(bmin: Vector, bmax: Vector, view_dir: Vector, zoom_factor: float = 1.18) -> None:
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

    # Best camera angles per prop to show silhouette, relief & hollow openings cleanly
    view_dirs = {
        "market_stall_blue_vox": Vector((0.68, -1.0, 0.58)),
        "market_stall_amber_vox": Vector((0.68, -1.0, 0.58)),
        "merchant_wagon_vox": Vector((-0.82, -0.92, 0.56)),  # shows open rear cargo + spoked wheels + arched cover
        "stone_bridge_vox": Vector((0.36, -1.0, 0.25)),      # shows hollow arch opening + gentle ramp + lanterns
        "waterwheel_vox": Vector((0.88, -0.62, 0.44)),        # shows Y-Z circular face, spokes & 12 buckets
        "stone_well_vox": Vector((0.76, -1.0, 0.62)),
        "tavern_table_set_vox": Vector((0.74, -1.0, 0.72)),
        "wheat_field_vox": Vector((0.65, -0.95, 0.78)),
        "banner_arch_vox": Vector((0.42, -1.0, 0.36)),
    }

    for idx, aid in enumerate(PROP_BUILDERS.keys()):
        reset_scene()
        glb_path = PROPS_OUT_DIR / f"{aid}.glb"
        bmin, bmax = import_glb_and_bbox(glb_path)
        fix_materials()
        span = max(2.5, (bmax - bmin).length * 4.5)
        add_ground_plane(bmin.z - 0.002, span)
        frame_camera(bmin, bmax, view_dirs.get(aid, Vector((0.75, -1.0, 0.65))), zoom_factor=1.12)
        out_png = tiles_dir / f"{idx:02d}_{aid}.png"
        bpy.context.scene.render.filepath = str(out_png)
        bpy.ops.render.render(write_still=True)


def run_audit_render(blender_exe: Path) -> Path:
    from PIL import Image, ImageDraw, ImageFont  # type: ignore

    AUDIT_PNG_PATH.parent.mkdir(parents=True, exist_ok=True)
    tiles_dir = AUDIT_PNG_PATH.parent / "_tmp_props_tiles"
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
    print("Launching Blender expansion props audit render:", " ".join(cmd))
    subprocess.run(cmd, check=True)

    cols, rows = 3, 3
    tw, th = 680, 520
    header_h = 68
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

    metas = []
    for aid in PROP_BUILDERS.keys():
        mp = PROPS_OUT_DIR / f"{aid}.meta.json"
        metas.append(json.loads(mp.read_text(encoding="utf-8")))

    total_tris = sum(int(m["mesh_stats"]["triangles"]) for m in metas)
    total_vox = sum(int(m["voxel_count"]) for m in metas)
    title_txt = (
        f"Windbell Hamlet Round 12 Expansion Props Audit | 9 New Props | "
        f"{total_tris:,} Tris | {total_vox:,} Voxels | VOXEL_SIZE=0.04m"
    )
    draw.text((20, 20), title_txt, fill=(242, 232, 210), font=font_title)

    for idx, m in enumerate(metas):
        aid = m["id"]
        tile_path = tiles_dir / f"{idx:02d}_{aid}.png"
        r = idx // cols
        c = idx % cols
        x0 = c * tw
        y0 = header_h + r * th
        if tile_path.exists():
            im = Image.open(tile_path).convert("RGB")
            sheet.paste(im, (x0, y0))
        draw.rectangle([x0, y0, x0 + tw - 1, y0 + th - 1], outline=(72, 76, 84), width=2)
        draw.rectangle([x0 + 2, y0 + 2, x0 + tw - 3, y0 + 52], fill=(24, 24, 28))
        lbl = f"{aid} ({m.get('display_name', '')})"
        sub = f"size={m['size_m']} | tris={m['mesh_stats']['triangles']:,} | vox={m['voxel_count']:,} | srgb<={m.get('max_srgb', '?')}"
        draw.text((x0 + 10, y0 + 6), lbl, fill=(248, 224, 150), font=font_label)
        draw.text((x0 + 10, y0 + 29), sub, fill=(205, 215, 225), font=font_sub)

    sheet.save(AUDIT_PNG_PATH, "PNG")
    for p in tiles_dir.glob("*.png"):
        p.unlink()
    tiles_dir.rmdir()
    print(f"Expansion props audit contact sheet saved -> {AUDIT_PNG_PATH}")
    return AUDIT_PNG_PATH


def main() -> None:
    argv = sys.argv[1:]
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    parser = argparse.ArgumentParser(description="Build Windbell Hamlet Round 12 expansion props.")
    parser.add_argument("--only", nargs="*", default=None, help="Optional subset of prop IDs to rebuild.")
    parser.add_argument("--audit-render", action="store_true", help="Render 3x3 Blender audit contact sheet.")
    parser.add_argument("--render-only", action="store_true", help="Only render audit sheet.")
    parser.add_argument("--blender-exe", type=Path, default=DEFAULT_BLENDER_EXE)
    parser.add_argument("--blender-audit-worker", action="store_true", help=argparse.SUPPRESS)
    parser.add_argument("--tiles-dir", type=Path, default=None, help=argparse.SUPPRESS)
    args = parser.parse_args(argv)

    if args.blender_audit_worker:
        _blender_audit_worker(args.tiles_dir)
        return

    only_set = set(args.only) if args.only else None
    if not args.render_only:
        build_props(only_set)
    if args.audit_render or args.render_only:
        run_audit_render(args.blender_exe)


if __name__ == "__main__":
    main()
