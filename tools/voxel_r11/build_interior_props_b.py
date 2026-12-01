#!/usr/bin/env python3
"""Round 14 Interior Fine Voxel Furniture Builder (Worker B).

Generates 8 interior furniture / workshop / chapel / guild / mill props at
unified VOXEL_SIZE_M = 0.04m using voxel_mesh_core.py (Greedy Meshing + 4-level
Cavity AO + fixed 56-color Palette v5), writes companion .meta.json files under
godot_project/assets/voxel_r11/interiors/, verifies zero floating voxels, sRGB
<= 230, out_of_palette == 0, y=0 grounding, and triangles <= 45,000, and renders
a 3/4 overhead Blender 5.2.1 EEVEE audit contact sheet at:
  deliverables/round14_voxel_interiors/r14_furniture_b_audit.png

Owned assets (all bottom y=0, front facing +Z, single main mesh):
  1. int_forge_hearth_anvil_vox  (~2.80 x 2.20 x 1.44m)
  2. int_weapon_rack_vox         (~2.00 x 1.88 x 0.72m)
  3. int_quest_board_vox         (~2.60 x 2.12 x 0.44m)
  4. int_chapel_altar_vox        (~2.60 x 2.20 x 1.20m)
  5. int_chapel_pew_vox          (~2.60 x 1.04 x 0.76m)
  6. int_tactical_table_vox      (~2.60 x 1.04 x 1.60m)
  7. int_millstone_gear_vox      (~2.40 x 2.00 x 2.00m)
  8. int_grain_sacks_crates_vox  (~1.80 x 1.24 x 1.40m)

Usage:
    python tools/voxel_r11/build_interior_props_b.py --audit-render
    python tools/voxel_r11/build_interior_props_b.py --only int_forge_hearth_anvil_vox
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
from typing import TYPE_CHECKING, Any, Callable

import numpy as np

TOOLS_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = TOOLS_DIR.parent.parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

from build_town_expansion_props import VoxelCanvas, _clamp_slice, _hash_3d, verify_srgb_cap  # noqa: E402

if TYPE_CHECKING:
    from voxel_mesh_core import PaletteV5

VOXEL_SIZE_M = 0.04
SRGB_CAP_MAX = 230
MAX_TRIANGLES_PER_ASSET = 45000
PALETTE_JSON_PATH = TOOLS_DIR / "palette_v5.json"
INTERIORS_OUT_DIR = PROJECT_ROOT / "godot_project" / "assets" / "voxel_r11" / "interiors"
AUDIT_PNG_PATH = PROJECT_ROOT / "deliverables" / "round14_voxel_interiors" / "r14_furniture_b_audit.png"
DEFAULT_BLENDER_EXE = Path(r"E:\Blender\blender-5.2.1-windows-x64\blender.exe")


class InteriorCanvas(VoxelCanvas):
    """Extended VoxelCanvas with helpers for fine interior woodworking, stone, metal, and cloth."""

    def fill_cylinder_y(
        self,
        cx: float,
        cz: float,
        y0: int,
        y1: int,
        radius: float,
        color: str | int,
        *,
        hollow_radius: float = -1.0,
    ) -> None:
        pid = self.c(color) if isinstance(color, str) else int(color)
        ay0, ay1 = _clamp_slice(y0, y1, self.h)
        ax0, ax1 = _clamp_slice(int(math.floor(cx - radius - 1)), int(math.ceil(cx + radius + 1)), self.w)
        az0, az1 = _clamp_slice(int(math.floor(cz - radius - 1)), int(math.ceil(cz + radius + 1)), self.d)
        if not (ax0 < ax1 and ay0 < ay1 and az0 < az1):
            return
        xs, _, zs = np.ogrid[ax0:ax1, ay0:ay1, az0:az1]
        r2 = (xs + 0.5 - cx) ** 2 + (zs + 0.5 - cz) ** 2
        mask = r2 <= radius * radius + 0.25
        if hollow_radius >= 0.0:
            mask &= r2 >= hollow_radius * hollow_radius
        sub = self.grid[ax0:ax1, ay0:ay1, az0:az1]
        sub[np.broadcast_to(mask, sub.shape)] = pid

    def fill_wood_plank_box(
        self,
        x0: int,
        y0: int,
        z0: int,
        x1: int,
        y1: int,
        z1: int,
        axis: str = "x",
        plank_step: int = 3,
        cols: tuple[str, ...] = ("oak_mid", "oak_light", "oak_mid", "walnut_timber"),
    ) -> None:
        ax0, ax1 = _clamp_slice(x0, x1, self.w)
        ay0, ay1 = _clamp_slice(y0, y1, self.h)
        az0, az1 = _clamp_slice(z0, z1, self.d)
        if not (ax0 < ax1 and ay0 < ay1 and az0 < az1):
            return
        xs, ys, zs = np.ogrid[ax0:ax1, ay0:ay1, az0:az1]
        coord = xs if axis == "x" else (ys if axis == "y" else zs)
        idx = (coord // max(1, plank_step)) % len(cols)
        pids = np.array([self.c(n) for n in cols], dtype=np.int16)
        chosen = pids[idx]
        self.grid[ax0:ax1, ay0:ay1, az0:az1] = np.broadcast_to(chosen, (ax1 - ax0, ay1 - ay0, az1 - az0))

    def draw_barrel_y(
        self,
        cx: float,
        cz: float,
        y0: int,
        y1: int,
        base_r: float,
        bulge: float = 0.85,
        *,
        open_top: bool = False,
        fill_color: str | None = None,
        fill_y: int | None = None,
        hoop_ys: tuple[int, ...] = (),
        stave_a: str = "oak_mid",
        stave_b: str = "oak_light",
        hoop_col: str = "slate_charcoal",
    ) -> None:
        h_span = max(1, y1 - y0)
        pid_a = self.c(stave_a)
        pid_b = self.c(stave_b)
        pid_hoop = self.c(hoop_col)
        pid_inner = self.c("walnut_timber")
        pid_fill = self.c(fill_color) if fill_color else -1

        for y in range(max(0, y0), min(self.h, y1)):
            t = (y - y0) / max(1.0, h_span - 1)
            r = base_r + bulge * math.sin(t * math.pi)
            is_hoop = y in hoop_ys
            r_eff = r + (0.28 if is_hoop else 0.0)
            ax0 = max(0, int(math.floor(cx - r_eff - 1)))
            ax1 = min(self.w, int(math.ceil(cx + r_eff + 1)))
            az0 = max(0, int(math.floor(cz - r_eff - 1)))
            az1 = min(self.d, int(math.ceil(cz + r_eff + 1)))
            for x in range(ax0, ax1):
                for z in range(az0, az1):
                    dx = (x + 0.5) - cx
                    dz = (z + 0.5) - cz
                    dist = math.hypot(dx, dz)
                    if dist > r_eff:
                        continue
                    if open_top and y >= y1 - 4 and dist < r - 1.25:
                        if fill_y is not None and pid_fill >= 0 and y <= fill_y:
                            self.grid[x, y, z] = pid_fill
                        elif y == y1 - 4:
                            self.grid[x, y, z] = pid_inner
                        continue
                    if is_hoop and dist >= r - 0.8:
                        self.grid[x, y, z] = pid_hoop
                    elif (not open_top) and y == y1 - 1 and dist < r - 1.1:
                        self.grid[x, y, z] = pid_inner
                    else:
                        ang = math.atan2(dz, dx)
                        stave_idx = int(math.floor((ang + math.pi) / (2.0 * math.pi) * 14.0))
                        self.grid[x, y, z] = pid_a if stave_idx % 2 == 0 else pid_b


def assert_no_floating_voxels(grid: np.ndarray, asset_id: str) -> None:
    """Verify every occupied voxel has a 6-connected path down to y=0."""
    occ = grid >= 0
    total = int(np.sum(occ))
    if total == 0:
        raise ValueError(f"{asset_id}: grid has 0 occupied voxels")
    grounded = np.zeros_like(occ, dtype=bool)
    grounded[:, 0, :] = occ[:, 0, :]
    while True:
        prev = grounded.copy()
        grounded[1:, :, :] |= prev[:-1, :, :]
        grounded[:-1, :, :] |= prev[1:, :, :]
        grounded[:, 1:, :] |= prev[:, :-1, :]
        grounded[:, :-1, :] |= prev[:, 1:, :]
        grounded[:, :, 1:] |= prev[:, :, :-1]
        grounded[:, :, :-1] |= prev[:, :, 1:]
        grounded &= occ
        if np.array_equal(grounded, prev):
            break
    floating = int(np.sum(occ & (~grounded)))
    if floating > 0:
        xs, ys, zs = np.where(occ & (~grounded))
        sample = list(zip(xs[:8].tolist(), ys[:8].tolist(), zs[:8].tolist()))
        raise AssertionError(f"{asset_id}: found {floating} floating voxels! sample={sample}")


# ---------------------------------------------------------------------------
# 1. int_forge_hearth_anvil_vox (~2.80 x 2.20 x 1.44m)
# ---------------------------------------------------------------------------

def build_forge_hearth_anvil(palette: PaletteV5) -> tuple[InteriorCanvas, dict[str, Any]]:
    w, h, d = 70, 55, 36  # 2.80m x 2.20m x 1.44m
    vc = InteriorCanvas(w, h, d, palette, seed=4201, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # 1. Warm stone brick forge hearth (centered around x=26 -> -0.36m)
    # Base masonry block (x=12..40, y=0..18, z=2..27)
    vc.fill_stone_box(
        12, 0, 2, 40, 18, 27,
        ["paver_mid", "sandstone_warm", "stone_cool_mid", "paver_light"],
        block_w=6, block_h=4, grout_prob=0.35,
    )
    # Dark stone plinth trim around bottom
    vc.fill_stone_box(
        11, 0, 2, 41, 4, 28,
        ["stone_cool_mid", "stone_grout_dark", "sandstone_warm"],
        block_w=5, block_h=2, grout_prob=0.25,
    )
    # Lower storage arch under the hearth bed (x=19..33, y=1..13, z=21..28)
    vc.carve_box(19, 1, 21, 33, 13, 28)
    vc.fill_box(19, 1, 19, 33, 13, 21, "umber_shadow")
    # Arch stones around lower opening
    for ax in range(18, 34):
        dx = abs(ax - 25.5)
        arch_y = int(round(13 - (dx * dx) * 0.075))
        vc.fill_box(ax, arch_y, 26, ax + 1, 15, 28, "paver_light" if ax % 2 == 0 else "sandstone_warm")
        if arch_y < 13:
            vc.carve_box(ax, arch_y, 21, ax + 1, 13, 28)
    # Stacked steel bar ingots & firewood inside lower niche
    vc.fill_box(20, 0, 21, 32, 1, 27, "stone_cool_mid")
    for ix in (21, 24, 27):
        vc.fill_box(ix, 1, 22, ix + 2, 3, 26, "steel_mid")
        vc.fill_box(ix, 3, 23, ix + 2, 4, 25, "steel_dark")

    # Projecting stone hearth shelf / lip (y=17..20, z=2..28)
    vc.fill_stone_box(
        11, 17, 2, 41, 20, 28,
        ["paver_light", "paver_mid", "sandstone_warm"],
        block_w=6, block_h=2, grout_prob=0.2,
    )
    # Dark slate hearth border rail
    vc.fill_box(11, 19, 27, 41, 20, 28, "slate_charcoal")

    # Upper firebox walls & arched mouth (y=20..33, x=13..39, z=2..26)
    vc.fill_stone_box(
        13, 20, 2, 39, 33, 26,
        ["sandstone_warm", "paver_mid", "stone_cool_mid", "paver_light"],
        block_w=6, block_h=3, grout_prob=0.35,
    )
    # Carve firebox cavity (x=19..33, y=20..30, z=15..27)
    vc.carve_box(19, 20, 15, 33, 30, 27)
    # Soot-darkened firebrick lining inside hearth cavity
    vc.fill_box(18, 20, 13, 34, 31, 15, "roast_ink")
    vc.fill_box(18, 20, 15, 19, 30, 25, "umber_shadow")
    vc.fill_box(33, 20, 15, 34, 30, 25, "umber_shadow")
    # Rounded voussoir stone arch framing the firebox opening (z=25..27)
    for ax in range(18, 34):
        dx = (ax + 0.5) - 26.0
        arch_top = int(round(31.0 - (dx * dx) * 0.085))
        if arch_top < 31:
            vc.fill_box(ax, arch_top, 25, ax + 1, 32, 27, "terracotta_mid" if ax % 2 == 0 else "paver_light")

    # Tapering stone chimney hood & stack (y=32..55)
    for y in range(32, 55):
        t = (y - 32) / 22.0
        hx0 = int(round(13 + t * 6))
        hx1 = int(round(39 - t * 6))
        hz0 = 2 + int(round(t * 1))
        hz1 = int(round(26 - t * 10))
        vc.fill_stone_box(
            hx0, y, hz0, hx1, y + 1, hz1,
            ["paver_mid", "sandstone_warm", "stone_cool_mid"],
            block_w=6, block_h=3, grout_prob=0.3,
        )
    # Chimney crown molding
    vc.fill_box(18, 53, 2, 34, 55, 17, "stone_cool_mid")
    vc.fill_box(20, 54, 4, 32, 55, 15, "roast_ink")
    # Iron mantle brace bar across hearth front
    vc.fill_box(13, 32, 25, 39, 33, 27, "slate_charcoal")

    # Glowing charcoal fire bed & leaping flames centered at (26, 22, 25) -> [-0.36, 0.88, 0.28]
    vc.fill_box(20, 19, 17, 32, 20, 27, "slate_charcoal")  # iron fire grate
    for fx in range(20, 32):
        for fz in range(18, 27):
            dist = math.hypot((fx + 0.5) - 26.0, (fz + 0.5) - 24.0)
            if dist <= 5.8:
                coal_h = 20 + max(1, int(round(3.6 - dist * 0.55)))
                for fy in range(20, coal_h):
                    if dist < 2.2 and fy >= coal_h - 2:
                        col = "bakery_amber"
                    elif dist < 4.0:
                        col = "terracotta_bright"
                    else:
                        col = "terracotta_mid" if (fx + fz) % 2 == 0 else "terracotta_dark"
                    vc.set_vox(fx, fy, fz, col)
    # Bright flame tongues rising in firebox mouth around x=26, y=22..29, z=23..26
    flame_cols = [
        (26, 22, 25, 29, "sunflower_yellow"),
        (25, 22, 25, 28, "bakery_amber"),
        (27, 22, 25, 28, "bakery_amber"),
        (24, 22, 24, 27, "terracotta_bright"),
        (28, 22, 24, 27, "terracotta_bright"),
        (26, 22, 24, 29, "bakery_amber"),
        (26, 22, 26, 26, "sunflower_yellow"),
        (23, 22, 25, 25, "terracotta_bright"),
        (29, 22, 25, 25, "terracotta_bright"),
    ]
    for fx, fy0, fz, fy1, fcol in flame_cols:
        vc.fill_box(fx, fy0, fz, fx + 1, fy1, fz + 1, fcol)

    # 2. Side leather & timber-frame bellows (x=42..69, y=0..34, z=3..19)
    # Four corner timber frame posts & open front-right view (omit mid front rail so leather pops!)
    for bx in (46, 65):
        for bz in (4, 16):
            vc.fill_box(bx, 0, bz, bx + 2, 33, bz + 2, "walnut_timber")
    vc.fill_box(46, 30, 4, 67, 33, 18, "oak_mid")
    vc.fill_box(46, 33, 9, 67, 34, 12, "walnut_timber")
    vc.fill_box(46, 8, 4, 67, 10, 6, "oak_mid")
    vc.fill_box(46, 8, 4, 48, 10, 18, "oak_mid")
    vc.fill_box(65, 8, 4, 67, 10, 18, "oak_mid")

    # Iron tuyere blast pipe feeding into hearth side wall (x=38..47, y=19..22, z=9..12)
    vc.fill_box(38, 19, 9, 48, 22, 12, "slate_charcoal")
    vc.fill_box(39, 20, 10, 47, 21, 11, "steel_dark")
    vc.fill_box(45, 18, 8, 48, 23, 13, "brass_gold")

    # Teardrop pleated leather bellows suspended inside frame (x=47..65, z=5..17)
    for x in range(47, 65):
        t = (x - 47) / 17.0
        half_z = 2.2 + t * 3.4
        y_bot = int(round(19 - t * 3.5))
        y_top = int(round(22 + t * 5.5))
        cz_b = 11.0
        iz0 = int(round(cz_b - half_z))
        iz1 = int(round(cz_b + half_z))
        # Bottom & top wooden bellows paddles
        vc.fill_box(x, y_bot, iz0, x + 1, y_bot + 2, iz1, "walnut_timber")
        vc.fill_box(x, y_top - 1, iz0, x + 1, y_top + 1, iz1, "oak_light")
        # High-contrast russet/chestnut pleated leather accordion ribs
        if y_top - 1 > y_bot + 2:
            for y in range(y_bot + 2, y_top - 1):
                pleat_col = "auburn_mia" if x % 3 == 0 else ("chestnut_mid" if x % 3 == 1 else "chestnut_dark")
                inset = 1 if (x % 2 == 0) else 0
                vc.fill_box(x, y, iz0 + inset, x + 1, y + 1, iz1 - inset, pleat_col)
                if x % 4 == 0 and y == y_top - 2:
                    vc.set_vox(x, y_top, iz0, "brass_gold")
                    vc.set_vox(x, y_top, iz1 - 1, "brass_gold")

    # Overhead bellows pump lever arm & vertical pull handle (connected cleanly to top yoke & bellows)
    vc.fill_box(55, 24, 10, 57, 35, 12, "walnut_timber")
    vc.fill_box(51, 34, 10, 67, 36, 12, "oak_light")
    vc.fill_box(66, 31, 10, 69, 35, 12, "oak_light")
    vc.fill_box(67, 20, 10, 69, 32, 12, "walnut_timber")
    vc.fill_box(67, 18, 10, 69, 21, 12, "brass_gold")

    # 3. Independent front-right heavy oak stump & cast-iron horned anvil (x=42..65, z=23..35)
    stump_cx, stump_cz = 54.0, 29.0
    vc.fill_cylinder_y(stump_cx, stump_cz, 0, 14, 5.6, "walnut_timber")
    # Bark texture & lighter wood heartwood cap
    vc.fill_cylinder_y(stump_cx, stump_cz, 13, 14, 4.4, "oak_light")
    vc.fill_cylinder_y(stump_cx, stump_cz, 11, 13, 5.85, "slate_charcoal", hollow_radius=5.0)
    # Cast-iron anvil seated squarely on top of stump (y=14..23)
    vc.fill_box(48, 14, 26, 60, 16, 32, "slate_charcoal")  # stepped anvil feet
    vc.fill_box(50, 16, 27, 58, 19, 31, "steel_dark")      # narrowed waist
    vc.fill_box(47, 19, 26, 60, 22, 32, "steel_mid")       # main block
    vc.fill_box(47, 22, 26, 61, 23, 32, "silver_steel_hi") # polished striking face
    # Pointed conical horn extending toward the hearth (-X)
    for hx in range(42, 48):
        r_h = max(0.8, (hx - 41) * 0.36)
        hy0 = int(round(21.2 - r_h * 0.7))
        hy1 = int(round(22.2 + r_h * 0.45))
        hz0 = int(round(29.0 - r_h))
        hz1 = int(round(29.0 + r_h))
        vc.fill_box(hx, hy0, hz0, hx + 1, hy1, hz1, "steel_mid" if hx > 43 else "silver_steel_hi")
    # Heel extension (+X)
    vc.fill_box(60, 20, 27, 65, 23, 31, "steel_dark")
    vc.fill_box(60, 22, 27, 65, 23, 31, "steel_mid")
    # Forging hammer & glowing hot steel blade blank resting on top of the anvil
    vc.fill_box(55, 23, 27, 57, 24, 33, "oak_mid")
    vc.fill_box(54, 23, 27, 58, 25, 29, "slate_charcoal")
    vc.fill_box(49, 23, 28, 53, 24, 30, "terracotta_bright")
    vc.fill_box(48, 23, 28, 50, 24, 30, "bakery_amber")

    # 4. Front-left wooden quench water barrel with bright cyan-teal water (x=0..12, z=23..35)
    vc.draw_barrel_y(
        6.0, 29.0, 0, 16, 5.2, bulge=0.55,
        open_top=True, fill_color="slime_teal", fill_y=14,
        hoop_ys=(3, 4, 12, 13), stave_a="oak_mid", stave_b="oak_light", hoop_col="slate_charcoal",
    )
    # Bright cyan water shimmer on top surface
    vc.fill_cylinder_y(6.0, 29.0, 14, 15, 3.8, "wind_cyan_bright")
    vc.fill_cylinder_y(6.0, 29.0, 14, 15, 2.2, "slime_teal_dark")
    vc.set_vox(5, 14, 28, "wind_cyan_bright")

    # 5. Back-left coal supply bin (x=1..11, y=0..11, z=4..16)
    vc.fill_wood_plank_box(1, 0, 4, 11, 10, 16, axis="y", plank_step=3, cols=("walnut_timber", "oak_mid"))
    vc.fill_box(2, 8, 5, 10, 11, 15, "roast_ink")
    vc.fill_box(3, 10, 6, 9, 12, 14, "slate_charcoal")

    colliders = [
        vc.box_to_collider("forge_hearth", 11, 0, 2, 41, 55, 28, "solid"),
        vc.box_to_collider("bellows_frame", 42, 0, 3, 69, 36, 19, "solid"),
        vc.box_to_collider("anvil_stump", 42, 0, 23, 65, 25, 35, "solid"),
        vc.box_to_collider("quench_bucket", 0, 0, 23, 12, 16, 35, "solid"),
        vc.box_to_collider("coal_bin", 1, 0, 4, 11, 12, 16, "solid"),
    ]
    return vc, {
        "display_name": "铁匠室内淬火红炉与铁砧组",
        "facing": "+Z",
        "fire_local_pos": [-0.36, 0.88, 0.28],
        "hub_local_pos": None,
        "chimney_top_pos": vc.to_meters(26.0, 55.0, 9.5),
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# 2. int_weapon_rack_vox (~2.00 x 1.88 x 0.72m)
# ---------------------------------------------------------------------------

def _stamp_windbell_shield(vc: InteriorCanvas, cx: float, cy: float, z0: int) -> None:
    """Stamp a circular blue-and-gold Windbell emblem shield facing +Z at z0..z0+3."""
    r_out = 5.6
    ix0 = max(0, int(math.floor(cx - r_out - 1)))
    ix1 = min(vc.w, int(math.ceil(cx + r_out + 1)))
    iy0 = max(0, int(math.floor(cy - r_out - 1)))
    iy1 = min(vc.h, int(math.ceil(cy + r_out + 1)))
    for x in range(ix0, ix1):
        for y in range(iy0, iy1):
            dx = (x + 0.5) - cx
            dy = (y + 0.5) - cy
            dist = math.hypot(dx, dy)
            if dist <= r_out:
                vc.set_vox(x, y, z0, "walnut_timber")
                if dist >= r_out - 1.3:
                    col = "blonde_gold" if (x + y) % 3 == 0 else "brass_gold"
                    vc.set_vox(x, y, z0 + 1, col)
                    vc.set_vox(x, y, z0 + 2, col)
                else:
                    field_col = "sky_dress_blue" if (dx * dx + dy * dy <= 9.0) else "royal_navy"
                    vc.set_vox(x, y, z0 + 1, field_col)
    # Raised golden windbell emblem in center (z0+2)
    ix = int(round(cx))
    iy = int(round(cy))
    vc.fill_box(ix - 1, iy, z0 + 2, ix + 2, iy + 3, z0 + 3, "blonde_gold")
    vc.fill_box(ix - 2, iy - 1, z0 + 2, ix + 3, iy + 1, z0 + 3, "brass_gold")
    vc.set_vox(ix, iy + 3, z0 + 2, "brass_gold")
    # Cyan wind chime ribbon below bell
    vc.fill_box(ix, iy - 3, z0 + 2, ix + 1, iy - 1, z0 + 3, "wind_cyan_bright")


def build_weapon_rack(palette: PaletteV5) -> tuple[InteriorCanvas, dict[str, Any]]:
    w, h, d = 50, 47, 18  # 2.00m x 1.88m x 0.72m
    vc = InteriorCanvas(w, h, d, palette, seed=4202, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # 1. Thick oak & walnut standing trestle rack
    # Three vertical posts (left, mid-right divider, right)
    for px0, px1 in ((2, 5), (32, 35), (45, 48)):
        # Heavy floor sled feet
        vc.fill_box(px0 - 1, 0, 1, px1 + 1, 3, d - 1, "walnut_timber")
        vc.fill_box(px0, 3, 4, px1, 5, d - 4, "oak_mid")
        # Main vertical upright
        vc.fill_box(px0, 3, 7, px1, 44, 11, "walnut_timber")
        vc.fill_box(px0 + 1, 4, 8, px1 - 1, 43, 10, "oak_mid")
        # Carved top finial
        vc.fill_box(px0, 44, 7, px1, 45, 11, "oak_light")
        vc.fill_box(px0 + 1, 45, 8, px1 - 1, 47, 10, "brass_gold")

    # Lower slotted weapon base trough (y=5..8, z=5..13)
    vc.fill_box(4, 5, 5, 46, 8, 13, "oak_mid")
    vc.fill_box(4, 7, 5, 46, 8, 13, "oak_light")
    vc.fill_box(4, 5, 12, 46, 8, 13, "walnut_timber")

    # Mid notched crossbeam & upper lintel set slightly recessed (z=6..10) so weapons stand cleanly in front (z=10..12)
    vc.fill_box(4, 21, 6, 33, 24, 10, "oak_mid")
    vc.fill_box(4, 34, 6, 46, 37, 10, "walnut_timber")
    vc.fill_box(5, 35, 9, 45, 36, 11, "oak_light")
    # Back stabilizer rail + right shield-bay slats
    vc.fill_box(5, 12, 5, 45, 14, 7, "walnut_timber")
    for sx in range(35, 45, 2):
        vc.fill_box(sx, 8, 6, sx + 1, 35, 8, "oak_mid")

    # 2. Left/center weapon bay (x=7..31) — blades, hammer & spears mounted in front of rails (z=10..12) with zero clipping
    # Longsword #1 (x=9)
    vc.fill_box(9, 7, 10, 10, 27, 11, "silver_steel_hi")
    vc.fill_box(10, 7, 10, 11, 27, 11, "steel_mid")
    vc.fill_box(7, 27, 9, 13, 29, 12, "brass_gold")     # crossguard
    vc.fill_box(9, 29, 10, 11, 33, 11, "chestnut_dark") # grip
    vc.fill_box(9, 33, 10, 11, 35, 12, "blonde_gold")   # pommel

    # Greatsword #2 (x=15)
    vc.fill_box(15, 7, 10, 16, 30, 11, "silver_steel_hi")
    vc.fill_box(16, 7, 10, 17, 30, 11, "steel_mid")
    vc.fill_box(13, 30, 9, 19, 32, 12, "steel_dark")     # steel crossguard
    vc.fill_box(15, 32, 10, 17, 36, 11, "crimson_ribbon") # red wrapped grip
    vc.fill_box(15, 36, 10, 17, 38, 12, "brass_gold")

    # Heavy War Hammer (x=21)
    vc.fill_box(21, 7, 10, 22, 37, 11, "walnut_timber")
    vc.fill_box(21, 19, 10, 22, 21, 11, "brass_gold")     # grip ring
    vc.fill_box(18, 32, 8, 25, 36, 13, "slate_charcoal")  # heavy hammerhead
    vc.fill_box(18, 33, 9, 19, 35, 12, "silver_steel_hi") # left striking face
    vc.fill_box(24, 33, 9, 25, 35, 12, "steel_mid")       # right face
    vc.fill_box(21, 36, 10, 22, 39, 11, "silver_steel_hi") # top spike

    # Tall Spear #1 (x=27) — spearhead completely clear above top beam (y=38..47)
    vc.fill_box(27, 7, 10, 28, 39, 11, "oak_light")
    vc.fill_box(26, 36, 10, 28, 38, 12, "crimson_ribbon") # tassel collar
    vc.fill_box(26, 39, 10, 29, 43, 11, "steel_mid")      # spear blade base
    vc.fill_box(27, 43, 10, 28, 47, 11, "silver_steel_hi") # spear tip

    # Tall Halberd-Spear #2 (x=30) — halberd head completely clear above top beam (y=38..46)
    vc.fill_box(30, 7, 10, 31, 39, 11, "oak_mid")
    vc.fill_box(29, 38, 10, 32, 42, 11, "steel_dark")      # socket + axe cheek
    vc.fill_box(28, 39, 10, 30, 42, 11, "silver_steel_hi") # side axe edge
    vc.fill_box(30, 42, 10, 31, 46, 11, "silver_steel_hi") # top spear tip

    # 3. Right bay: Two mounted Blue-and-Gold Windbell Round Shields (upper + lower)
    for sy in (15.5, 29.5):
        vc.fill_box(39, int(round(sy)) - 1, 7, 41, int(round(sy)) + 1, 12, "walnut_timber")
        _stamp_windbell_shield(vc, 40.0, sy, 12)

    colliders = [vc.box_to_collider("weapon_rack_body", 1, 0, 1, w - 1, h, d - 1, "solid")]
    return vc, {
        "display_name": "冷兵器与风铃盾牌陈列架",
        "facing": "+Z",
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# 3. int_quest_board_vox (~2.60 x 2.12 x 0.44m)
# ---------------------------------------------------------------------------

def build_quest_board(palette: PaletteV5) -> tuple[InteriorCanvas, dict[str, Any]]:
    w, h, d = 65, 53, 11  # 2.60m x 2.12m x 0.44m
    vc = InteriorCanvas(w, h, d, palette, seed=4203, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # 1. Sturdy timber corner uprights & trestle feet
    for px0, px1 in ((4, 8), (57, 61)):
        vc.fill_box(px0 - 1, 0, 0, px1 + 1, 3, d, "walnut_timber")
        vc.fill_box(px0, 3, 2, px1, 5, d - 2, "stone_cool_mid")
        vc.fill_box(px0, 5, 3, px1, 45, 8, "walnut_timber")
        vc.fill_box(px0 + 1, 6, 4, px1 - 1, 44, 7, "oak_mid")

    # Lower cross-stretcher + sill + top header beam
    vc.fill_box(7, 6, 4, 58, 9, 7, "walnut_timber")
    vc.fill_box(6, 13, 2, 59, 16, 9, "oak_mid")
    vc.fill_box(6, 15, 2, 59, 16, 9, "oak_light")
    vc.fill_box(4, 41, 3, 61, 45, 8, "walnut_timber")

    # Solid gable fascia & rafters supporting the pitched canopy eave roof (y=45..53, z=0..11)
    vc.fill_box(4, 45, 3, 61, 49, 8, "walnut_timber")
    vc.fill_box(5, 46, 4, 60, 50, 7, "oak_mid")
    for dz in range(0, 6):
        ry = 45 + dz + (1 if dz >= 4 else 0)
        z_f = d - 1 - dz
        z_b = dz
        rcol = "walnut_timber" if dz in (0, 5) else ("oak_mid" if dz % 2 == 1 else "oak_light")
        vc.fill_box(1, ry, z_b, w - 1, ry + 3, z_b + 1, rcol)
        vc.fill_box(1, ry, z_f, w - 1, ry + 3, z_f + 1, rcol)
    vc.fill_box(0, 51, 4, w, 53, 7, "walnut_timber")
    vc.fill_box(1, 52, 5, 3, 53, 6, "brass_gold")
    vc.fill_box(w - 3, 52, 5, w - 1, 53, 6, "brass_gold")

    # Center guild plaque on top header
    vc.fill_box(27, 41, 7, 38, 46, 9, "royal_navy")
    vc.fill_box(28, 42, 8, 37, 45, 10, "brass_gold")
    vc.fill_box(31, 43, 9, 34, 44, 10, "wind_cyan_bright")

    # 2. Cork backing board (x=8..57, y=16..41, z=4..7)
    vc.fill_box(8, 16, 4, 57, 41, 5, "walnut_timber")  # back planking
    for x in range(8, 57):
        for y in range(16, 41):
            hv = (x * 13 + y * 29) % 5
            cork_col = "dirt_road_warm" if hv in (0, 1) else ("sandstone_warm" if hv in (2, 3) else "dirt_road_shadow")
            vc.fill_box(x, y, 5, x + 1, y + 1, 7, cork_col)

    # 3. Scattered bounty parchment notes (cream, amber, red) with ink lines & crimson wax seals
    notes = [
        # (x0, y0, nw, nh, paper_col, border_col, z_depth, wax_pos)
        (10, 29, 7, 9, "plaster_cream", "plaster_warm", 8, (13, 37)),
        (18, 30, 8, 9, "bakery_amber", "paver_light", 8, (22, 38)),
        (27, 28, 7, 10, "ivory_bone", "plaster_cream", 8, (30, 37)),
        (35, 30, 8, 9, "terracotta_bright", "crimson_ribbon", 8, (39, 38)),  # urgent red bounty
        (45, 29, 7, 9, "plaster_cream", "plaster_warm", 8, (48, 37)),
        (11, 18, 8, 9, "bakery_amber", "sandstone_warm", 8, (15, 26)),
        (20, 19, 7, 8, "flower_pink", "crimson_ribbon", 8, (23, 26)),        # red/pink notice
        (28, 18, 9, 9, "plaster_cream", "ivory_bone", 9, (32, 26)),          # overlapping foreground scroll
        (38, 18, 7, 9, "paver_light", "plaster_warm", 8, (41, 26)),
        (46, 18, 8, 10, "bakery_amber", "plaster_cream", 9, (50, 27)),
        (52, 26, 4, 7, "ivory_bone", "plaster_warm", 8, (53, 32)),
    ]
    for nx, ny, nw, nh, pcol, bcol, zd, (wx, wy) in notes:
        vc.fill_box(nx, ny, 7, nx + nw, ny + nh, zd, pcol)
        vc.fill_box(nx, ny + nh - 1, 7, nx + nw, ny + nh, zd, bcol)
        # Tiny ink text lines on paper face
        for ly in range(ny + 2, ny + nh - 2, 2):
            vc.fill_box(nx + 1, ly, zd - 1, nx + nw - 2, ly + 1, zd, "deep_espresso")
        # Red wax seal pin protruding 1 voxel forward
        vc.fill_box(wx, wy, zd - 1, wx + 2, wy + 2, zd + 1, "crimson_ribbon")

    # Small chalk & pinned quill cup on sill
    vc.fill_box(10, 16, 7, 16, 17, 9, "plaster_cream")

    colliders = [vc.box_to_collider("quest_board_body", 3, 0, 0, w - 3, h, d, "solid")]
    return vc, {
        "display_name": "冒险者行会委托告示板",
        "facing": "+Z",
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# 4. int_chapel_altar_vox (~2.60 x 2.20 x 1.20m)
# ---------------------------------------------------------------------------

def build_chapel_altar(palette: PaletteV5) -> tuple[InteriorCanvas, dict[str, Any]]:
    w, h, d = 65, 55, 30  # 2.60m x 2.20m x 1.20m
    vc = InteriorCanvas(w, h, d, palette, seed=4204, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # 1. Two-tier warm stone dais steps (y=0..4 & y=4..8)
    vc.fill_stone_box(
        1, 0, 1, w - 1, 4, d - 1,
        ["paver_mid", "sandstone_warm", "paver_light"],
        block_w=8, block_h=2, grout_prob=0.25,
    )
    vc.fill_box(1, 3, d - 2, w - 1, 4, d - 1, "paver_light")
    vc.fill_stone_box(
        6, 4, 2, w - 6, 8, d - 5,
        ["paver_light", "plaster_warm", "paver_mid"],
        block_w=8, block_h=2, grout_prob=0.2,
    )
    vc.fill_box(6, 7, d - 6, w - 6, 8, d - 5, "plaster_cream")

    # 2. Reredos back screen & fluted Windbell emblem pillars (y=8..55, z=2..10)
    vc.fill_stone_box(
        16, 8, 2, 49, 49, 7,
        ["plaster_warm", "paver_light", "sandstone_warm"],
        block_w=6, block_h=4, grout_prob=0.2,
    )
    # Recessed dark walnut reredos inner arch
    vc.fill_box(19, 24, 6, 46, 46, 8, "walnut_timber")
    # Flanking fluted stone columns
    for px0, px1 in ((11, 17), (48, 54)):
        vc.fill_box(px0 - 1, 8, 2, px1 + 1, 12, 10, "sandstone_warm")
        vc.fill_box(px0, 12, 3, px1, 46, 9, "ivory_bone")
        for fx in range(px0 + 1, px1, 2):
            vc.fill_box(fx, 13, 8, fx + 1, 45, 9, "bone_shadow")
        vc.fill_box(px0 - 1, 46, 2, px1 + 1, 49, 10, "brass_gold")
    # Pediment gable crest & brass cross/bell finial
    for dy in range(0, 6):
        vc.fill_box(16 + dy * 2, 49 + dy, 2, 49 - dy * 2, 50 + dy, 8, "paver_light" if dy % 2 == 0 else "sandstone_warm")
    vc.fill_box(31, 52, 4, 34, 55, 6, "brass_gold")

    # Prominent Windbell relief emblem centered on reredos (cx=32, cy=38, z=8..10)
    for dx in range(-6, 7):
        for dy in range(-6, 7):
            dist = math.hypot(dx, dy)
            if dist <= 6.4:
                if dist >= 5.1:
                    vc.set_vox(32 + dx, 38 + dy, 8, "brass_gold")
                else:
                    vc.set_vox(32 + dx, 38 + dy, 8, "royal_navy" if dist > 3.2 else "sky_dress_blue")
    # Raised golden bell relief & cyan wind ribbon inside medallion
    vc.fill_box(30, 38, 9, 35, 41, 10, "blonde_gold")
    vc.fill_box(29, 36, 9, 36, 38, 10, "brass_gold")
    vc.set_vox(32, 41, 9, "brass_gold")
    vc.fill_box(32, 33, 9, 33, 36, 10, "wind_cyan_bright")

    # 3. White stone altar table (x=12..53, y=8..27, z=11..24)
    vc.fill_box(12, 8, 11, 53, 11, 24, "bone_shadow")
    vc.fill_box(13, 11, 12, 52, 24, 23, "ivory_bone")
    # Recessed gothic niches on left & right altar front
    for nx0 in (15, 43):
        vc.fill_box(nx0, 13, 22, nx0 + 7, 22, 23, "bone_shadow")
        vc.fill_box(nx0 + 1, 14, 21, nx0 + 6, 21, 22, "plaster_warm")
    # Overhanging white marble slab tabletop (y=24..27)
    vc.fill_box(10, 24, 10, 55, 27, 25, "silver_hair_hi")
    vc.fill_box(11, 26, 11, 54, 27, 24, "ivory_bone")

    # 4. Hanging gold-trimmed red velvet altar cloth (x=24..41, y=10..27, z=13..26)
    vc.fill_box(24, 27, 13, 41, 28, 25, "crimson_ribbon")
    vc.fill_box(24, 11, 24, 41, 27, 26, "crimson_ribbon")
    # Vertical velvet folds & gold embroidered borders
    for fx in (27, 32, 37):
        vc.fill_box(fx, 12, 24, fx + 1, 26, 25, "terracotta_dark")
    vc.fill_box(24, 11, 24, 25, 27, 26, "brass_gold")
    vc.fill_box(40, 11, 24, 41, 27, 26, "brass_gold")
    vc.fill_box(24, 10, 24, 41, 12, 26, "blonde_gold")
    # Center stitched gold crest on front drape
    vc.fill_box(31, 16, 25, 34, 22, 26, "blonde_gold")
    vc.fill_box(29, 18, 25, 36, 20, 26, "blonde_gold")

    # 5. Altar tabletop Golden Chalice (center x=32, z=17, y=28..35)
    vc.fill_box(30, 28, 15, 35, 29, 20, "brass_gold")
    vc.fill_box(31, 29, 16, 34, 32, 19, "brass_gold")
    vc.fill_box(30, 32, 15, 35, 35, 20, "blonde_gold")
    vc.fill_box(31, 34, 16, 34, 35, 19, "sunflower_yellow")

    # 6. Two 3-branch copper/brass candelabras framed against dark walnut reredos (x=20 & x=44)
    for cx in (20, 44):
        vc.fill_box(cx - 2, 27, 14, cx + 3, 29, 19, "chestnut_mid")
        vc.fill_box(cx, 29, 16, cx + 1, 37, 17, "brass_gold")
        # Curved trident arms reaching cx-3 and cx+3
        vc.fill_box(cx - 3, 32, 16, cx + 4, 34, 17, "chestnut_mid")
        for bx in (cx - 3, cx, cx + 3):
            vc.fill_box(bx, 34, 16, bx + 1, 36, 17, "brass_gold")
            vc.fill_box(bx - 1, 36, 15, bx + 2, 37, 18, "blonde_gold")
            vc.fill_box(bx, 37, 16, bx + 1, 40, 17, "ivory_bone")        # wax candle
            vc.fill_box(bx, 40, 16, bx + 1, 41, 17, "bakery_amber")      # flame base
            vc.set_vox(bx, 41, 16, "sunflower_yellow")                   # flame tip

    colliders = [vc.box_to_collider("chapel_altar_body", 1, 0, 1, w - 1, 48, d - 1, "solid")]
    return vc, {
        "display_name": "风铃礼拜堂圣坛与多枝烛台",
        "facing": "+Z",
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# 5. int_chapel_pew_vox (~2.60 x 1.04 x 0.76m)
# ---------------------------------------------------------------------------

def build_chapel_pew(palette: PaletteV5) -> tuple[InteriorCanvas, dict[str, Any]]:
    w, h, d = 65, 26, 19  # 2.60m x 1.04m x 0.76m
    vc = InteriorCanvas(w, h, d, palette, seed=4205, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # 1. Sculpted end-standards & carved armrests (x=1..4 & x=61..64)
    for px0, px1 in ((1, 4), (61, 64)):
        # Ground sled foot (front z=4..19) + sculpted open rear bracket for kneeler bar (z=0..5)
        vc.fill_box(px0, 0, 4, px1, 3, d, "walnut_timber")
        vc.fill_box(px0, 0, 0, px1, 2, 5, "walnut_timber")
        # Front leg & curved armrest scroll
        vc.fill_box(px0, 3, 12, px1, 14, 17, "oak_mid")
        vc.fill_box(px0, 14, 6, px1, 16, 18, "oak_light")
        vc.fill_box(px0, 15, 16, px1, 17, 18, "walnut_timber")
        # Rear tall sculpted standard + stepped gothic finial (stops at z=4 so kneeler protrudes visibly behind)
        vc.fill_box(px0, 3, 4, px1, 23, 10, "walnut_timber")
        vc.fill_box(px0, 23, 4, px1, 25, 8, "oak_light")
        vc.fill_box(px0 + 1, 25, 5, px1 - 1, 26, 7, "brass_gold")
        # Outer carved side recess
        outer_x = px0 if px0 == 1 else px1 - 1
        vc.fill_box(outer_x, 5, 5, outer_x + 1, 13, 14, "oak_mid")

    # Intermediate bench support legs (so long 2.6m span looks sturdy)
    for lx0 in (20, 42):
        vc.fill_box(lx0, 0, 6, lx0 + 3, 10, 15, "walnut_timber")
        vc.fill_box(lx0, 0, 0, lx0 + 3, 4, 6, "walnut_timber")
    # Front horizontal stretcher beam
    vc.fill_box(4, 3, 12, 61, 5, 14, "walnut_timber")

    # 2. Oak seat plank (y=9..11, z=8..17) + crimson velvet cushion runner
    vc.fill_wood_plank_box(4, 9, 8, 61, 11, 17, axis="z", plank_step=2, cols=("oak_mid", "oak_light"))
    vc.fill_box(4, 10, 16, 61, 11, 18, "oak_light")  # rounded front bullnose edge
    vc.fill_box(5, 11, 9, 60, 12, 16, "crimson_ribbon")
    vc.fill_box(6, 11, 15, 59, 12, 16, "brass_gold")  # front gold piping

    # 3. Sloped comfortable wooden backrest (leaning backward with height, z=8 -> z=3)
    for y in range(11, 25):
        slope_z = int(round(7.5 - (y - 11) * 0.30))
        is_rail = y in (11, 12, 13, 22, 23, 24)
        for x in range(4, 61):
            # Open gothic arched cutouts between mullions (every 7 voxels) so rear kneeler peeks through!
            in_panel = (x - 4) % 8 not in (0, 1)
            if is_rail or not in_panel:
                col = "walnut_timber" if y >= 23 else ("oak_light" if (x % 4 == 0) else "oak_mid")
                vc.fill_box(x, y, slope_z, x + 1, y + 1, slope_z + 2, col)
            elif y <= 16:
                vc.fill_box(x, y, slope_z, x + 1, y + 1, slope_z + 2, "oak_mid")
    # Rolled top crest cap
    vc.fill_box(3, 24, 3, 62, 26, 6, "walnut_timber")
    vc.fill_box(4, 25, 3, 61, 26, 5, "oak_light")

    # 4. Rear padded kneeler rail (跪垫横栏, z=0..4, y=2..5) + hymnal rack
    vc.fill_box(4, 2, 0, 61, 4, 4, "oak_mid")
    vc.fill_box(5, 4, 0, 60, 6, 4, "crimson_ribbon")
    vc.fill_box(5, 4, 0, 60, 5, 1, "terracotta_dark")
    # Rear hymnal ledge + 2 small prayer books
    vc.fill_box(8, 17, 4, 57, 18, 6, "oak_light")
    vc.fill_box(16, 18, 4, 20, 21, 5, "royal_navy")
    vc.fill_box(45, 18, 4, 49, 21, 5, "terracotta_mid")

    colliders = [vc.box_to_collider("chapel_pew_body", 1, 0, 0, w - 1, h, d, "solid")]
    return vc, {
        "display_name": "礼拜堂橡木长排祈祷椅",
        "facing": "+Z",
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# 6. int_tactical_table_vox (~2.60 x 1.04 x 1.60m)
# ---------------------------------------------------------------------------

def build_tactical_table(palette: PaletteV5) -> tuple[InteriorCanvas, dict[str, Any]]:
    w, h, d = 65, 26, 40  # 2.60m x 1.04m x 1.60m
    vc = InteriorCanvas(w, h, d, palette, seed=4206, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # 1. Heavy oak map table legs, H-stretchers & apron
    for lx in (3, w - 8):
        for lz in (3, d - 8):
            vc.fill_box(lx, 0, lz, lx + 5, 3, lz + 5, "walnut_timber")
            vc.fill_box(lx + 1, 3, lz + 1, lx + 4, 17, lz + 4, "oak_mid")
            vc.fill_box(lx, 13, lz, lx + 5, 17, lz + 5, "walnut_timber")
    # H-stretchers at y=4..6
    vc.fill_box(5, 4, 4, 7, 6, d - 4, "walnut_timber")
    vc.fill_box(w - 7, 4, 4, w - 5, 6, d - 4, "walnut_timber")
    vc.fill_box(6, 4, d // 2 - 1, w - 6, 6, d // 2 + 2, "walnut_timber")
    # Apron frame (y=14..18) with front brass drawer pulls
    vc.fill_box(4, 14, 4, w - 4, 18, d - 4, "walnut_timber")
    vc.fill_box(5, 15, 5, w - 5, 17, d - 5, "oak_mid")
    for dx in (16, 44):
        vc.fill_box(dx, 15, d - 5, dx + 6, 17, d - 3, "oak_light")
        vc.fill_box(dx + 2, 16, d - 3, dx + 4, 17, d - 2, "brass_gold")

    # Wide oak sandbox table rim (x=0..65, y=18..21, z=0..40 -> 2.60 x 1.60m)
    vc.fill_wood_plank_box(0, 18, 0, w, 21, d, axis="x", plank_step=4, cols=("oak_mid", "oak_light"))
    vc.fill_box(0, 18, 0, w, 19, d, "walnut_timber")
    # Brass corner reinforcement brackets
    for cx0, cx1 in ((0, 3), (w - 3, w)):
        for cz0, cz1 in ((0, 3), (d - 3, d)):
            vc.fill_box(cx0, 19, cz0, cx1, 21, cz1, "brass_gold")

    # Carve sandbox depression (y=19..21 inside x=4..61, z=4..36)
    vc.carve_box(4, 19, 4, w - 4, 21, d - 4)

    # 2. Miniature 3D Windbell Hamlet Terrain Model inside sandbox (y=19..26)
    # Sandy earth base
    vc.fill_box(4, 18, 4, w - 4, 20, d - 4, "dirt_road_warm")
    # Plaza & crossroad pavers
    vc.fill_box(24, 19, 17, 37, 20, 27, "paver_light")
    vc.fill_box(29, 19, 6, 33, 20, 34, "paver_mid")
    vc.fill_box(8, 19, 20, 56, 20, 23, "sandstone_warm")
    # Canal water stream + miniature stone arch bridge (z=13..16)
    vc.fill_box(5, 19, 13, w - 5, 20, 16, "slime_teal")
    vc.fill_box(6, 19, 14, w - 6, 20, 15, "wind_cyan_bright")
    vc.fill_box(28, 20, 12, 34, 21, 17, "paver_light")  # mini arch bridge

    # Green hills in NE & NW corners (小绿坡)
    for x in range(5, 24):
        for z in range(5, 13):
            elev = 1 + (1 if x < 16 and z < 10 else 0)
            col = "meadow_light" if elev > 1 else "meadow_mid"
            vc.fill_box(x, 19, z, x + 1, 20 + elev, z + 1, col)
    for x in range(38, 60):
        for z in range(5, 14):
            d_hill = math.hypot(x - 50.0, z - 8.5)
            if d_hill < 10.5:
                elev = 3 if d_hill < 4.5 else (2 if d_hill < 7.5 else 1)
                col = "meadow_light" if elev >= 2 else "leaf_forest"
                vc.fill_box(x, 19, z, x + 1, 20 + elev, z + 1, col)

    # Miniature town walls along S & E/W sandbox edges (沙地城墙块)
    for x in range(10, 55):
        if 28 <= x <= 34:
            continue  # miniature south gate opening
        h_wall = 22 if x % 3 == 0 else 21
        vc.fill_box(x, 19, 32, x + 1, h_wall, 34, "stone_cool_mid")
    vc.fill_box(27, 19, 31, 29, 22, 34, "paver_mid")
    vc.fill_box(33, 19, 31, 35, 22, 34, "paver_mid")

    # Miniature Windbell Hamlet Windmill marker on NE green terrace (x=50, z=8, y=22..27)
    vc.fill_box(49, 22, 7, 52, 25, 10, "plaster_cream")
    vc.fill_box(49, 25, 7, 52, 26, 10, "terracotta_mid")
    vc.fill_box(50, 23, 10, 51, 26, 11, "oak_light")
    vc.fill_box(48, 24, 10, 53, 25, 11, "oak_light")

    # Miniature town cottages & central fountain blue dot
    vc.fill_box(29, 20, 20, 32, 21, 23, "wind_cyan_bright")
    for hx, hz, hcol in ((16, 25, "terracotta_bright"), (20, 17, "bakery_amber"), (40, 25, "terracotta_mid"), (42, 18, "terracotta_bright")):
        vc.fill_box(hx, 20, hz, hx + 4, 21, hz + 3, "plaster_cream")
        vc.fill_box(hx, 21, hz, hx + 4, 22, hz + 3, hcol)

    # 3. Colored tactical flags & turned chess piece markers
    flags = [(13, 8, "crimson_ribbon"), (31, 29, "sky_dress_blue"), (45, 20, "sunflower_yellow"), (22, 24, "flower_pink")]
    for fx, fz, fcol in flags:
        base_y = int(np.max(np.where(vc.grid[fx, :, fz] >= 0)[0])) + 1
        vc.fill_box(fx, base_y, fz, fx + 1, base_y + 4, fz + 1, "walnut_timber")
        vc.fill_box(fx + 1, base_y + 2, fz, fx + 3, base_y + 4, fz + 1, fcol)
    for px, pz, pcol in ((26, 21, "ivory_bone"), (35, 22, "slate_charcoal"), (17, 19, "ivory_bone")):
        base_y = int(np.max(np.where(vc.grid[px, :, pz] >= 0)[0])) + 1
        vc.fill_box(px, base_y, pz, px + 2, base_y + 2, pz + 2, pcol)

    # 4. Unrolled parchment scroll on front-left rim (x=7..19, z=35..39)
    vc.fill_box(8, 21, 35, 18, 22, 38, "plaster_cream")
    vc.fill_box(7, 21, 35, 9, 23, 38, "plaster_warm")
    vc.fill_box(6, 21, 36, 7, 22, 37, "brass_gold")
    vc.fill_box(18, 21, 36, 19, 22, 37, "brass_gold")
    vc.fill_box(11, 21, 36, 16, 22, 37, "deep_espresso")

    # 5. Round brass magnifying glass on front-right rim (x=47..58, z=35..40)
    vc.fill_box(48, 21, 35, 52, 22, 40, "brass_gold")
    vc.fill_box(47, 21, 36, 53, 22, 39, "brass_gold")
    vc.fill_box(48, 21, 36, 52, 22, 39, "wind_cyan_bright")  # crystal lens
    vc.fill_box(53, 21, 37, 58, 22, 38, "walnut_timber")     # handle

    colliders = [vc.box_to_collider("tactical_table_body", 0, 0, 0, w, 21, d, "solid")]
    return vc, {
        "display_name": "橡木战术沙盘桌",
        "facing": "+Z",
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# 7. int_millstone_gear_vox (~2.40 x 2.00 x 2.00m)
# ---------------------------------------------------------------------------

def build_millstone_gear(palette: PaletteV5) -> tuple[InteriorCanvas, dict[str, Any]]:
    w, h, d = 60, 50, 50  # 2.40m x 2.00m x 2.00m
    vc = InteriorCanvas(w, h, d, palette, seed=4207, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # 1. Heavy oak floor sled frame & vertical posts (2.28m x 1.76m footprint)
    # Floor sled beams (y=0..4)
    for fz in (6, 40):
        vc.fill_box(2, 0, fz, 58, 4, fz + 4, "walnut_timber")
    for fx in (5, 32, 53):
        vc.fill_box(fx, 0, 6, fx + 4, 4, 44, "walnut_timber")

    # Millstone bay corner posts (cx=20, cz=25 -> posts at x=5..8, 32..35; z=6..9, 40..43)
    for px0 in (5, 32):
        for pz0 in (6, 40):
            vc.fill_box(px0, 3, pz0, px0 + 3, 46, pz0 + 3, "oak_mid")
            vc.fill_box(px0, 3, pz0, px0 + 3, 6, pz0 + 3, "slate_charcoal")  # iron foot bracket
    # Millstone bed support crossbeams (y=14..16, leaving open lower gear view!)
    vc.fill_box(5, 14, 6, 35, 16, 9, "walnut_timber")
    vc.fill_box(5, 14, 40, 35, 16, 43, "walnut_timber")
    vc.fill_box(5, 14, 6, 9, 16, 43, "walnut_timber")
    vc.fill_box(31, 14, 6, 35, 16, 43, "walnut_timber")
    vc.fill_box(8, 15, 13, 32, 16, 37, "oak_mid")  # timber table bed supporting millstone

    # Upper gantry frame holding hopper (y=34..47)
    vc.fill_box(5, 34, 6, 35, 37, 9, "walnut_timber")
    vc.fill_box(5, 34, 40, 35, 37, 43, "walnut_timber")
    vc.fill_box(5, 35, 18, 35, 37, 20, "oak_mid")
    vc.fill_box(5, 35, 30, 35, 37, 32, "oak_mid")
    vc.fill_box(5, 44, 6, 35, 47, 9, "walnut_timber")
    vc.fill_box(5, 44, 40, 35, 47, 43, "walnut_timber")

    # Open right gear-train bearing pedestals (no front rail blocking gears!)
    vc.fill_box(32, 3, 22, 35, 17, 28, "walnut_timber")  # mid shaft pedestal rising from floor
    vc.fill_box(53, 3, 22, 57, 21, 28, "walnut_timber")  # outer shaft pedestal rising from floor
    vc.fill_box(53, 3, 6, 57, 20, 9, "oak_mid")          # outer rear stabilizing post
    vc.fill_box(35, 17, 6, 57, 20, 9, "walnut_timber")   # rear upper brace (keeps front completely open!)

    # 2. Twin stone millstones centered at (cx=20, cz=25)
    mcx, mcz = 20.0, 25.0
    # Central vertical iron/oak drive spindle (y=1..30)
    vc.fill_box(19, 1, 24, 21, 30, 26, "walnut_timber")
    vc.fill_box(18, 2, 23, 22, 4, 27, "slate_charcoal")  # bottom step bearing on floor beam
    vc.fill_box(6, 2, 23, 34, 4, 27, "walnut_timber")    # bottom spindle bridge beam

    # Lower Bedstone (y=16..20, r=11.5)
    vc.fill_cylinder_y(mcx, mcz, 16, 20, 11.5, "stone_cool_mid")
    vc.fill_cylinder_y(mcx, mcz, 19, 20, 11.5, "paver_mid")
    # Upper Runner Stone (y=21..26, r=10.8) with distinct stepped gap & grinding seams
    vc.fill_cylinder_y(mcx, mcz, 21, 26, 10.8, "paver_light")
    vc.fill_cylinder_y(mcx, mcz, 22, 24, 11.0, "slate_charcoal", hollow_radius=10.2)  # iron stone band
    vc.fill_cylinder_y(mcx, mcz, 25, 26, 4.0, "stone_grout_dark", hollow_radius=2.0)   # center hopper eye

    # 3. Intermeshing Wooden Gears (Horizontal crown gear + Vertical spur gear)
    # Horizontal gear on millstone spindle (y=9..12, r=8.8)
    vc.fill_cylinder_y(mcx, mcz, 9, 12, 8.8, "oak_mid")
    vc.fill_cylinder_y(mcx, mcz, 10, 12, 4.0, "walnut_timber")
    for t in range(12):
        ang = (2.0 * math.pi * t) / 12.0
        tx = int(round(mcx + math.cos(ang) * 9.8))
        tz = int(round(mcz + math.sin(ang) * 9.8))
        vc.fill_box(tx - 1, 9, tz - 1, tx + 1, 12, tz + 1, "oak_light")

    # Main horizontal drive axle along X (x=31..58, y=17..19, z=24..26)
    vc.fill_box(31, 17, 24, 58, 19, 26, "walnut_timber")
    vc.fill_box(31, 16, 23, 33, 20, 27, "slate_charcoal")
    vc.fill_box(56, 16, 23, 59, 20, 27, "brass_gold")

    # Large vertical wooden cogwheel in Y-Z plane (x=35..38, cy=18, cz=25, r=12) + meshing teeth!
    gcy, gcz = 18.0, 25.0
    for y in range(4, 33):
        for z in range(10, 41):
            dist = math.hypot((y + 0.5) - gcy, (z + 0.5) - gcz)
            if dist <= 3.0:
                vc.fill_box(34, y, z, 39, y + 1, z + 1, "walnut_timber")
            elif 9.0 <= dist <= 12.0:
                vc.fill_box(35, y, z, 38, y + 1, z + 1, "oak_mid")
    for s in range(6):
        ang = (2.0 * math.pi * s) / 6.0
        vc.draw_line_3d((36.5, gcy, gcz), (36.5, gcy + math.cos(ang) * 10.5, gcz + math.sin(ang) * 10.5), 1.15, "oak_light")
    # 12 protruding wooden gear teeth pointing radially + axially toward horizontal pinion
    for t in range(12):
        ang = (2.0 * math.pi * t) / 12.0
        ty = int(round(gcy + math.cos(ang) * 12.6))
        tz = int(round(gcz + math.sin(ang) * 12.6))
        vc.fill_box(32, ty - 1, tz - 1, 38, ty + 1, tz + 1, "oak_light")

    # Secondary outer wooden spoked drive wheel (x=47..50, cy=18, cz=25, r=10.5)
    for y in range(6, 31):
        for z in range(12, 39):
            dist = math.hypot((y + 0.5) - gcy, (z + 0.5) - gcz)
            if dist <= 2.6:
                vc.fill_box(46, y, z, 51, y + 1, z + 1, "walnut_timber")
            elif 8.5 <= dist <= 10.5:
                vc.fill_box(47, y, z, 50, y + 1, z + 1, "oak_mid")
    for s in range(6):
        ang = (2.0 * math.pi * s) / 6.0 + 0.25
        vc.draw_line_3d((48.5, gcy, gcz), (48.5, gcy + math.cos(ang) * 9.5, gcz + math.sin(ang) * 9.5), 1.15, "oak_light")

    # 4. Inverted Trapezoid Wooden Grain Hopper above millstones (y=27..49)
    for hy in range(27, 49):
        t = (hy - 27) / 21.0
        half_w = int(round(2.0 + t * 7.5))
        hx0, hx1 = int(mcx) - half_w, int(mcx) + half_w
        hz0, hz1 = int(mcz) - half_w, int(mcz) + half_w
        if hy >= 44:
            vc.fill_box(hx0, hy, hz0, hx1, hy + 1, hz1, "oak_light")
            vc.carve_box(hx0 + 2, hy, hz0 + 2, hx1 - 2, hy + 1, hz1 - 2)
            if hy <= 47:
                vc.fill_box(hx0 + 2, hy, hz0 + 2, hx1 - 2, hy + 1, hz1 - 2, "sunflower_yellow" if hy == 47 else "bakery_amber")
        else:
            wcol = "walnut_timber" if hy in (27, 35, 43) else ("oak_mid" if hy % 2 == 0 else "oak_light")
            vc.fill_box(hx0, hy, hz0, hx1, hy + 1, hz1, wcol)

    # 5. Front flour discharge chute & wooden flour trough filled with white flour (z=36..49)
    vc.fill_box(16, 13, 35, 24, 16, 41, "oak_light")
    vc.fill_box(17, 14, 36, 23, 17, 42, "ivory_bone")
    # Flour trough on legs (x=10..30, y=0..12, z=39..49)
    for tx in (11, 27):
        for tz in (40, 47):
            vc.fill_box(tx, 0, tz, tx + 2, 6, tz + 2, "walnut_timber")
    vc.fill_box(10, 6, 39, 30, 12, 49, "oak_mid")
    vc.fill_box(11, 10, 40, 29, 13, 48, "ivory_bone")
    vc.fill_box(13, 12, 41, 27, 14, 47, "silver_hair_hi")

    colliders = [
        vc.box_to_collider("millstone_tower", 5, 0, 8, 35, 49, 42, "solid"),
        vc.box_to_collider("mill_gear_bay", 35, 0, 8, 56, 32, 42, "solid"),
        vc.box_to_collider("flour_trough", 10, 0, 39, 30, 14, 49, "solid"),
    ]
    return vc, {
        "display_name": "水畔磨坊双石磨盘与木齿轮机",
        "facing": "+Z",
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# 8. int_grain_sacks_crates_vox (~1.80 x 1.24 x 1.40m)
# ---------------------------------------------------------------------------

def _draw_plump_sack(
    vc: InteriorCanvas,
    cx: float,
    cz: float,
    y0: int,
    height: int,
    max_r: float,
    *,
    open_grain: bool = False,
) -> None:
    """Sculpt a plump rope-tied burlap grain sack resting on y0."""
    neck_y = y0 + int(round(height * 0.72))
    for dy in range(height):
        y = y0 + dy
        t = dy / max(1.0, height - 1)
        if y < neck_y:
            tn = dy / max(1.0, neck_y - y0)
            r = max_r * (0.72 + 0.34 * math.sin(tn * math.pi * 0.85))
        elif y == neck_y:
            r = max_r * 0.48
        else:
            tr = (y - neck_y) / max(1.0, (y0 + height - 1) - neck_y)
            r = max_r * (0.50 + 0.25 * tr)

        ax0 = max(0, int(math.floor(cx - r - 1)))
        ax1 = min(vc.w, int(math.ceil(cx + r + 1)))
        az0 = max(0, int(math.floor(cz - r - 1)))
        az1 = min(vc.d, int(math.ceil(cz + r + 1)))
        for x in range(ax0, ax1):
            for z in range(az0, az1):
                dist = math.hypot((x + 0.5) - cx, (z + 0.5) - cz)
                if dist <= r:
                    if y in (neck_y, neck_y + 1):
                        col = "walnut_timber" if dist >= r - 1.0 else "paver_mid"
                    elif open_grain and y > neck_y + 1 and dist < r - 1.0:
                        col = "sunflower_yellow" if (x + z) % 2 == 0 else "bakery_amber"
                    else:
                        hv = (x * 7 + y * 11 + z * 17) % 5
                        col = "paver_mid" if hv in (0, 1) else ("plaster_warm" if hv in (2, 3) else "sandstone_warm")
                    vc.set_vox(x, y, z, col)


def _draw_strapped_crate(
    vc: InteriorCanvas, x0: int, y0: int, z0: int, x1: int, y1: int, z1: int, *, open_top: bool = False
) -> None:
    vc.fill_box(x0, y0, z0, x1, y1, z1, "oak_mid")
    vc.fill_box(x0 + 1, y0 + 1, z0 + 1, x1 - 1, y1 - 1, z1 - 1, "oak_light")
    # Outer corner framing & top/bottom rims
    for fx0, fx1 in ((x0, x0 + 2), (x1 - 2, x1)):
        vc.fill_box(fx0, y0, z0, fx1, y1, z0 + 2, "walnut_timber")
        vc.fill_box(fx0, y0, z1 - 2, fx1, y1, z1, "walnut_timber")
    vc.fill_box(x0, y0, z0, x1, y0 + 2, z1, "walnut_timber")
    if not open_top:
        vc.fill_box(x0, y1 - 2, z0, x1, y1, z1, "walnut_timber")
        # Iron corner brackets + rope cross-strapping
        for cx0, cx1 in ((x0, x0 + 2), (x1 - 2, x1)):
            for cz0, cz1 in ((z0, z0 + 2), (z1 - 2, z1)):
                vc.fill_box(cx0, y0, cz0, cx1, y0 + 2, cz1, "slate_charcoal")
                vc.fill_box(cx0, y1 - 2, cz0, cx1, y1, cz1, "slate_charcoal")
        mid_x = (x0 + x1) // 2
        vc.fill_box(mid_x - 1, y0, z0, mid_x + 1, y1, z1, "deep_espresso")
    else:
        vc.carve_box(x0 + 2, y0 + 2, z0 + 2, x1 - 2, y1, z1 - 2)


def build_grain_sacks_crates(palette: PaletteV5) -> tuple[InteriorCanvas, dict[str, Any]]:
    w, h, d = 45, 31, 35  # 1.80m x 1.24m x 1.40m
    vc = InteriorCanvas(w, h, d, palette, seed=4208, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # 1. Back-left strapped supply crates stacked on y=0
    _draw_strapped_crate(vc, 0, 0, 1, 18, 16, 19, open_top=False)
    _draw_strapped_crate(vc, 2, 16, 3, 16, 27, 17, open_top=False)
    # Folded linen tarp + coiled rope on top crate (y=27..31)
    vc.fill_box(4, 27, 5, 14, 29, 15, "plaster_warm")
    vc.fill_cylinder_y(9.0, 10.0, 29, 31, 3.0, "dirt_road_warm", hollow_radius=1.4)

    # Front-left low open provisions crate with apples & bread loaves (x=0..13, y=0..10, z=21..34)
    _draw_strapped_crate(vc, 0, 0, 21, 13, 10, 34, open_top=True)
    for vx in range(2, 11):
        for vz in range(23, 32):
            col = "bakery_amber" if vz < 27 else ("terracotta_bright" if (vx + vz) % 2 == 0 else "crimson_ribbon")
            vc.fill_box(vx, 2, vz, vx + 1, 10 + ((vx * 3 + vz) % 2), vz + 1, col)

    # 2. Right side: 1 Closed upright barrel + 1 Open grain-filled barrel
    vc.draw_barrel_y(
        37.5, 9.5, 0, 22, 5.8, bulge=0.75,
        open_top=False, hoop_ys=(3, 4, 16, 17),
        stave_a="oak_mid", stave_b="oak_light", hoop_col="slate_charcoal",
    )
    vc.set_vox(37, 21, 9, "brass_gold")  # bung stopper

    vc.draw_barrel_y(
        37.5, 25.5, 0, 17, 5.4, bulge=0.65,
        open_top=True, fill_color="sunflower_yellow", fill_y=15,
        hoop_ys=(3, 4, 12, 13),
        stave_a="oak_mid", stave_b="oak_light", hoop_col="slate_charcoal",
    )
    vc.fill_cylinder_y(37.5, 25.5, 15, 16, 4.0, "bakery_amber")
    vc.fill_box(35, 15, 24, 38, 17, 27, "oak_mid")  # wooden scoop bowl
    vc.draw_line_3d((37.0, 16.0, 26.0), (41.0, 21.0, 29.0), 0.9, "oak_light")  # wooden scoop handle

    # 3. Center cluster: 3 plump rope-tied burlap grain sacks (resting cleanly on y=0)
    _draw_plump_sack(vc, 24.0, 10.5, 0, 21, 5.4, open_grain=False)
    _draw_plump_sack(vc, 24.5, 22.5, 0, 16, 5.0, open_grain=True)

    # Horizontal fallen grain sack resting on y=0 in front-center (x=15..29, z=27..34)
    for x in range(15, 29):
        t = (x - 15) / 13.0
        r_x = 3.2 if t < 0.72 else (1.8 if t < 0.84 else 2.6)
        for dy in range(0, 7):
            for dz in range(-3, 4):
                if math.hypot(dy - 2.6, dz) <= r_x:
                    if 0.73 <= t <= 0.83:
                        col = "walnut_timber"
                    elif t > 0.88 and math.hypot(dy - 2.6, dz) <= 1.2:
                        col = "sunflower_yellow"
                    else:
                        col = "paver_mid" if (x + dy + dz) % 2 == 0 else "plaster_warm"
                    vc.set_vox(x, dy, 30 + dz, col)

    colliders = [vc.box_to_collider("grain_sacks_crates_body", 0, 0, 1, w - 1, h, d - 1, "solid")]
    return vc, {
        "display_name": "麻布麦袋铁箍木桶与补给货箱堆",
        "facing": "+Z",
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# Registry, Build Pipeline & Blender 5.2.1 3/4 Audit Renderer
# ---------------------------------------------------------------------------

INTERIOR_B_BUILDERS: dict[str, Callable[[PaletteV5], tuple[InteriorCanvas, dict[str, Any]]]] = {
    "int_forge_hearth_anvil_vox": build_forge_hearth_anvil,
    "int_weapon_rack_vox": build_weapon_rack,
    "int_quest_board_vox": build_quest_board,
    "int_chapel_altar_vox": build_chapel_altar,
    "int_chapel_pew_vox": build_chapel_pew,
    "int_tactical_table_vox": build_tactical_table,
    "int_millstone_gear_vox": build_millstone_gear,
    "int_grain_sacks_crates_vox": build_grain_sacks_crates,
}


def build_interiors_b(only_ids: set[str] | None = None) -> dict[str, Any]:
    from voxel_mesh_core import build_and_export_voxel_glb, load_palette  # noqa: E402

    palette = load_palette(PALETTE_JSON_PATH)
    INTERIORS_OUT_DIR.mkdir(parents=True, exist_ok=True)
    results: dict[str, Any] = {}
    t_all = time.perf_counter()

    for aid, builder in INTERIOR_B_BUILDERS.items():
        if only_ids and aid not in only_ids:
            continue
        t0 = time.perf_counter()
        vc, extra = builder(palette)
        assert_no_floating_voxels(vc.grid, aid)

        out_glb = INTERIORS_OUT_DIR / f"{aid}.glb"
        res_glb_path = f"res://assets/voxel_r11/interiors/{aid}.glb"
        res_meta_path = f"res://assets/voxel_r11/interiors/{aid}.meta.json"

        meta = build_and_export_voxel_glb(
            vc.grid,
            out_glb,
            aid,
            palette=palette,
            voxel_size_m=VOXEL_SIZE_M,
            origin_voxel=vc.origin_voxel,
            greedy=True,
            extra_meta={
                "category": "interiors",
                "glb_path": res_glb_path,
                "meta_path": res_meta_path,
                **extra,
            },
        )
        elapsed = round(time.perf_counter() - t0, 4)
        max_srgb = verify_srgb_cap(meta["used_palette_indices"], palette, SRGB_CAP_MAX, aid)
        tris = int(meta["mesh_stats"]["triangles"])
        assert meta["mesh_stats"]["out_of_palette"] == 0, f"{aid}: out_of_palette != 0"
        assert abs(meta["aabb_min"][1]) < 1e-4, f"{aid}: bottom not resting on y=0 ({meta['aabb_min'][1]})"
        assert tris <= MAX_TRIANGLES_PER_ASSET, f"{aid}: triangles {tris} > {MAX_TRIANGLES_PER_ASSET}"

        meta["max_srgb"] = max_srgb
        meta["build_time_s"] = elapsed
        out_glb.with_suffix(".meta.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")

        results[aid] = meta
        print(
            f"[OK] {aid:<28} | vox={meta['voxel_count']:>6} | tris={tris:>5} "
            f"| size={meta['size_m']} | srgb<={max_srgb} | oop=0 | {elapsed:.3f}s"
        )

    print(f"\nBuilt {len(results)} Round 14 Worker-B interior props in {time.perf_counter() - t_all:.3f}s")
    return results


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
            bg.inputs[1].default_value = 0.52

        sun_data = bpy.data.lights.new("WarmSun", type="SUN")
        sun_data.energy = 2.65
        sun_data.color = (1.0, 0.95, 0.87)
        sun_data.angle = math.radians(2.2)
        sun_obj = bpy.data.objects.new("WarmSun", sun_data)
        scene.collection.objects.link(sun_obj)
        sun_obj.rotation_euler = (math.radians(40.0), math.radians(16.0), math.radians(34.0))

        fill_data = bpy.data.lights.new("SkyFill", type="SUN")
        fill_data.energy = 0.82
        fill_data.color = (0.80, 0.89, 1.0)
        fill_obj = bpy.data.objects.new("SkyFill", fill_data)
        scene.collection.objects.link(fill_obj)
        fill_obj.rotation_euler = (math.radians(65.0), math.radians(-18.0), math.radians(-135.0))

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
                        node.inputs["Specular IOR Level"].default_value = 0.14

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
            bsdf.inputs["Base Color"].default_value = (0.58, 0.56, 0.52, 1.0)
            bsdf.inputs["Roughness"].default_value = 0.94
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

    # Custom 3/4 overhead angles (Blender space: +X right, -Y front(+Z), +Z up(+Y))
    view_dirs = {
        "int_forge_hearth_anvil_vox": (Vector((0.68, -1.0, 0.62)), 1.12),
        "int_weapon_rack_vox": (Vector((0.52, -1.0, 0.45)), 1.10),
        "int_quest_board_vox": (Vector((0.46, -1.0, 0.40)), 1.08),
        "int_chapel_altar_vox": (Vector((0.56, -1.0, 0.52)), 1.12),
        "int_chapel_pew_vox": (Vector((1.05, -0.78, 0.72)), 1.12),
        "int_tactical_table_vox": (Vector((0.62, -1.0, 0.85)), 1.10),
        "int_millstone_gear_vox": (Vector((0.76, -1.0, 0.56)), 1.14),
        "int_grain_sacks_crates_vox": (Vector((0.72, -1.0, 0.68)), 1.12),
    }

    for idx, aid in enumerate(INTERIOR_B_BUILDERS.keys()):
        reset_scene()
        glb_path = INTERIORS_OUT_DIR / f"{aid}.glb"
        bmin, bmax = import_glb_and_bbox(glb_path)
        fix_materials()
        span = max(2.5, (bmax - bmin).length * 4.5)
        add_ground_plane(bmin.z - 0.002, span)
        vdir, zfac = view_dirs.get(aid, (Vector((0.65, -1.0, 0.60)), 1.12))
        frame_camera(bmin, bmax, vdir, zoom_factor=zfac)
        out_png = tiles_dir / f"{idx:02d}_{aid}.png"
        bpy.context.scene.render.filepath = str(out_png)
        bpy.ops.render.render(write_still=True)


def run_audit_render(blender_exe: Path) -> Path:
    from PIL import Image, ImageDraw, ImageFont  # type: ignore

    AUDIT_PNG_PATH.parent.mkdir(parents=True, exist_ok=True)
    tmp_dir = Path(tempfile.mkdtemp(prefix="r14_b_tiles_"))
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
            str(tmp_dir),
        ]
        print("Launching Blender 5.2.1 interior props B audit render:", " ".join(cmd))
        subprocess.run(cmd, check=True)

        cols, rows = 4, 2
        tw, th = 760, 580
        header_h = 72
        sheet = Image.new("RGB", (cols * tw, header_h + rows * th), (28, 30, 34))
        draw = ImageDraw.Draw(sheet)

        try:
            font_title = ImageFont.truetype("C:/Windows/Fonts/msyh.ttc", 26)
            font_label = ImageFont.truetype("C:/Windows/Fonts/msyh.ttc", 17)
            font_sub = ImageFont.truetype("C:/Windows/Fonts/consola.ttf", 13)
        except Exception:
            font_title = ImageFont.load_default()
            font_label = font_title
            font_sub = font_title

        metas = []
        for aid in INTERIOR_B_BUILDERS.keys():
            mp = INTERIORS_OUT_DIR / f"{aid}.meta.json"
            metas.append(json.loads(mp.read_text(encoding="utf-8")))

        total_tris = sum(int(m["mesh_stats"]["triangles"]) for m in metas)
        total_vox = sum(int(m["voxel_count"]) for m in metas)
        title_txt = (
            f"Windbell Hamlet Round 14 Interior Props B Audit | 8 Furniture Assets | "
            f"{total_tris:,} Tris | {total_vox:,} Voxels | VOXEL_SIZE=0.04m"
        )
        draw.text((22, 20), title_txt, fill=(242, 232, 210), font=font_title)

        for idx, m in enumerate(metas):
            aid = m["id"]
            tile_path = tmp_dir / f"{idx:02d}_{aid}.png"
            r = idx // cols
            c = idx % cols
            x0 = c * tw
            y0 = header_h + r * th
            if tile_path.exists():
                im = Image.open(tile_path).convert("RGB")
                sheet.paste(im, (x0, y0))
            draw.rectangle([x0, y0, x0 + tw - 1, y0 + th - 1], outline=(72, 76, 84), width=2)
            draw.rectangle([x0 + 2, y0 + 2, x0 + tw - 3, y0 + 54], fill=(22, 24, 28))
            lbl = f"{aid} ({m.get('display_name', '')})"
            extra_s = f" | fire={m['fire_local_pos']}" if "fire_local_pos" in m else ""
            sub = (
                f"size={m['size_m']} | tris={m['mesh_stats']['triangles']:,} | vox={m['voxel_count']:,} "
                f"| srgb<={m.get('max_srgb', '?')} | oop={m['mesh_stats']['out_of_palette']}{extra_s}"
            )
            draw.text((x0 + 10, y0 + 6), lbl, fill=(248, 224, 150), font=font_label)
            draw.text((x0 + 10, y0 + 30), sub, fill=(205, 215, 225), font=font_sub)

        sheet.save(AUDIT_PNG_PATH, "PNG")
        print(f"Interior props B audit contact sheet saved -> {AUDIT_PNG_PATH}")
    finally:
        shutil.rmtree(tmp_dir, ignore_errors=True)
    return AUDIT_PNG_PATH


def main() -> None:
    argv = sys.argv[1:]
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    parser = argparse.ArgumentParser(description="Build Windbell Hamlet Round 14 interior props (Worker B).")
    parser.add_argument("--only", nargs="*", default=None, help="Optional subset of asset IDs to rebuild.")
    parser.add_argument("--audit-render", action="store_true", help="Render 4x2 Blender 5.2.1 audit contact sheet.")
    parser.add_argument("--render-only", action="store_true", help="Skip build and only render audit sheet.")
    parser.add_argument("--blender-exe", type=Path, default=DEFAULT_BLENDER_EXE)
    parser.add_argument("--blender-audit-worker", action="store_true", help=argparse.SUPPRESS)
    parser.add_argument("--tiles-dir", type=Path, default=None, help=argparse.SUPPRESS)
    args = parser.parse_args(argv)

    if args.blender_audit_worker:
        _blender_audit_worker(args.tiles_dir)
        return

    only_set = set(args.only) if args.only else None
    if not args.render_only:
        build_interiors_b(only_set)
    if args.audit_render or args.render_only:
        run_audit_render(args.blender_exe)


if __name__ == "__main__":
    main()
