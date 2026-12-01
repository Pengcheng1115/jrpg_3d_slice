#!/usr/bin/env python3
"""Round 15 High-Detail Interior Props Builder (Worker B).

Generates 6 high-recognizability building-specific interior props at unified
VOXEL_SIZE_M = 0.04m using voxel_mesh_core.py (Greedy Meshing + 4-level Cavity AO
+ fixed 56-color Palette v5), exports .glb + .meta.json into:
  godot_project/assets/voxel_r11/interiors/
verifies zero floating voxels (y=0 grounded or centered hub connectivity),
sRGB <= 230, out_of_palette == 0, and triangles <= 45,000, and renders a 3x2
Blender 5.2.1 EEVEE 3/4 overhead audit contact sheet at:
  deliverables/round15_mondstadt_town/r15_int_props_b_audit.png

Owned assets:
  1. int_herb_drying_planter_vox  (~2.20 x 2.20 x 0.92m, bottom y=0.0)
  2. int_stone_pillar_arch_vox    (~0.88 x 4.40 x 0.88m, bottom y=0.0)
  3. int_clockwork_gear_vox       (~2.20 x 2.20 x 0.32m, hub_centered=true around (0,0,0), XY plane)
  4. int_grandfather_clock_vox    (~1.00 x 2.60 x 0.72m, bottom y=0.0)
  5. int_kitchen_hutch_vox        (~2.00 x 2.20 x 0.72m, bottom y=0.0)
  6. int_guild_counter_vox        (~3.40 x 1.56 x 1.20m, bottom y=0.0)

Usage:
    python tools/voxel_r11/build_interior_r15_props_b.py --audit-render
    python tools/voxel_r11/build_interior_r15_props_b.py --only int_clockwork_gear_vox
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
AUDIT_PNG_PATH = PROJECT_ROOT / "deliverables" / "round15_mondstadt_town" / "r15_int_props_b_audit.png"
DEFAULT_BLENDER_EXE = Path(r"E:\Blender\blender-5.2.1-windows-x64\blender.exe")


class R15InteriorCanvas(VoxelCanvas):
    """VoxelCanvas extended with fine woodworking, masonry, botanical, and metal helpers."""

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

    def fill_octagon_y(
        self,
        cx: float,
        cz: float,
        y0: int,
        y1: int,
        half_span: float,
        chamfer_limit: float,
        color: str | int,
    ) -> None:
        pid = self.c(color) if isinstance(color, str) else int(color)
        ay0, ay1 = _clamp_slice(y0, y1, self.h)
        ax0, ax1 = _clamp_slice(int(math.floor(cx - half_span - 1)), int(math.ceil(cx + half_span + 1)), self.w)
        az0, az1 = _clamp_slice(int(math.floor(cz - half_span - 1)), int(math.ceil(cz + half_span + 1)), self.d)
        if not (ax0 < ax1 and ay0 < ay1 and az0 < az1):
            return
        xs, _, zs = np.ogrid[ax0:ax1, ay0:ay1, az0:az1]
        adx = np.abs(xs + 0.5 - cx)
        adz = np.abs(zs + 0.5 - cz)
        mask = (adx <= half_span) & (adz <= half_span) & (adx + adz <= chamfer_limit)
        sub = self.grid[ax0:ax1, ay0:ay1, az0:az1]
        sub[np.broadcast_to(mask, sub.shape)] = pid


def assert_connected(grid: np.ndarray, asset_id: str, *, hub_centered: bool = False) -> None:
    """Verify every occupied voxel is 6-connected to y=0 (grounded) or center hub (hub_centered)."""
    occ = grid >= 0
    total = int(np.sum(occ))
    if total == 0:
        raise ValueError(f"{asset_id}: grid has 0 occupied voxels")

    seeds = np.zeros_like(occ, dtype=bool)
    if hub_centered:
        w, h, d = grid.shape
        cx, cy, cz = w // 2, h // 2, d // 2
        seeds[max(0, cx - 1) : cx + 2, max(0, cy - 1) : cy + 2, max(0, cz - 1) : cz + 2] = occ[
            max(0, cx - 1) : cx + 2, max(0, cy - 1) : cy + 2, max(0, cz - 1) : cz + 2
        ]
        if not np.any(seeds):
            raise AssertionError(f"{asset_id}: hub center has no seed voxels")
    else:
        seeds[:, 0, :] = occ[:, 0, :]

    visited = seeds
    while True:
        prev = visited.copy()
        visited[1:, :, :] |= prev[:-1, :, :]
        visited[:-1, :, :] |= prev[1:, :, :]
        visited[:, 1:, :] |= prev[:, :-1, :]
        visited[:, :-1, :] |= prev[:, 1:, :]
        visited[:, :, 1:] |= prev[:, :, :-1]
        visited[:, :, :-1] |= prev[:, :, 1:]
        visited &= occ
        if np.array_equal(visited, prev):
            break

    floating = int(np.sum(occ & (~visited)))
    if floating > 0:
        xs, ys, zs = np.where(occ & (~visited))
        sample = list(zip(xs[:8].tolist(), ys[:8].tolist(), zs[:8].tolist()))
        raise AssertionError(f"{asset_id}: found {floating} disconnected voxels! sample={sample}")


# ---------------------------------------------------------------------------
# 1. int_herb_drying_planter_vox (~2.20 x 2.20 x 0.92m)
# ---------------------------------------------------------------------------

def build_herb_drying_planter(palette: PaletteV5) -> tuple[R15InteriorCanvas, dict[str, Any]]:
    w, h, d = 55, 55, 23  # 2.20m x 2.20m x 0.92m
    vc = R15InteriorCanvas(w, h, d, palette, seed=5201, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # 1. Two-tier stone-edged wooden herb planter troughs (y=0..15)
    # Stone footing slab & stepped stone coping borders (full depth z=0..23 -> 0.92m)
    vc.fill_stone_box(
        4, 0, 0, 51, 4, 11,
        ["paver_mid", "sandstone_warm", "stone_cool_mid"],
        block_w=5, block_h=2, grout_prob=0.25,
    )
    vc.fill_stone_box(
        4, 0, 11, 51, 4, 22,
        ["paver_light", "paver_mid", "sandstone_warm"],
        block_w=5, block_h=2, grout_prob=0.25,
    )
    # Corner and center stone curb pilasters framing the front & back troughs
    for px0, px1 in ((4, 7), (26, 29), (48, 51)):
        vc.fill_stone_box(
            px0, 0, 11, px1, 10, 22,
            ["paver_light", "sandstone_warm", "paver_mid"],
            block_w=3, block_h=2, grout_prob=0.2,
        )
        vc.fill_stone_box(
            px0, 0, 1, px1, 15, 11,
            ["paver_mid", "sandstone_warm", "stone_cool_mid"],
            block_w=3, block_h=3, grout_prob=0.25,
        )
    # Stone bottom trim coping along front face
    vc.fill_box(4, 0, 21, 51, 3, 23, "paver_light")
    vc.fill_box(5, 3, 21, 50, 4, 22, "sandstone_warm")

    # Back planter wooden walls & soil (z=2..10, y=4..15)
    vc.fill_wood_plank_box(6, 4, 2, 49, 15, 10, axis="y", plank_step=2, cols=("oak_mid", "oak_light"))
    vc.fill_box(5, 14, 1, 50, 15, 11, "walnut_timber")
    vc.fill_box(7, 12, 3, 26, 15, 9, "deep_espresso")
    vc.fill_box(29, 12, 3, 48, 15, 9, "deep_espresso")
    # Soil texture variation on top
    for x in range(7, 48):
        if 26 <= x <= 29:
            continue
        for z in range(3, 9):
            if (x * 5 + z * 7) % 3 == 0:
                vc.set_vox(x, 14, z, "umber_shadow")

    # Front planter wooden walls & soil (z=12..21, y=4..10)
    vc.fill_wood_plank_box(6, 4, 12, 49, 10, 21, axis="y", plank_step=2, cols=("oak_mid", "oak_light"))
    vc.fill_box(5, 9, 11, 50, 10, 21, "walnut_timber")
    vc.fill_box(7, 7, 13, 26, 10, 20, "deep_espresso")
    vc.fill_box(29, 7, 13, 48, 10, 20, "deep_espresso")
    for x in range(7, 48):
        if 26 <= x <= 29:
            continue
        for z in range(13, 20):
            if (x * 3 + z * 11) % 3 == 0:
                vc.set_vox(x, 9, z, "umber_shadow")

    # Brass corner reinforcement brackets on wooden planter fronts
    for bx in (7, 24, 29, 46):
        vc.fill_box(bx, 5, 20, bx + 2, 8, 22, "brass_gold")

    # 2. Lush tender green seedlings & red/blue/yellow medicinal herb blossoms
    def plant_herb_clump(
        cx: int,
        base_y: int,
        cz: int,
        height_h: int,
        flower_col: str | None,
        flower_hi: str | None,
        *,
        leaf_cols: tuple[str, ...] = ("leaf_forest", "meadow_mid", "meadow_light"),
        seed_off: int = 0,
    ) -> None:
        for dx in range(-2, 3):
            for dz in range(-2, 3):
                dist = math.hypot(dx, dz)
                if dist > 2.35:
                    continue
                hv = (cx * 11 + dx * 7 + dz * 13 + seed_off) % 4
                stem_h = max(2, height_h - int(round(dist * 1.1)) - (hv % 2))
                px, pz = cx + dx, cz + dz
                for dy in range(stem_h):
                    if dy <= 1:
                        lcol = leaf_cols[0]
                    elif dy < stem_h - 1:
                        lcol = leaf_cols[1] if (dy + dx) % 2 == 0 else leaf_cols[2]
                    else:
                        lcol = leaf_cols[2]
                    vc.set_vox(px, base_y + dy, pz, lcol)
                if flower_col and dist <= 1.5 and (abs(dx) + abs(dz) + seed_off) % 2 == 0:
                    top_y = base_y + stem_h
                    vc.set_vox(px, top_y, pz, flower_col)
                    if flower_hi and dx == 0 and dz == 0:
                        vc.set_vox(px, top_y + 1, pz, flower_hi)

    # Front row seedlings & bright flowers (resting on y=10)
    front_clumps = [
        (10, 10, 16, 4, "crimson_ribbon", "flower_pink", ("meadow_mid", "meadow_light", "meadow_light"), 1),
        (15, 10, 17, 5, "sky_dress_blue", "wind_cyan_bright", ("leaf_forest", "meadow_mid", "meadow_light"), 2),
        (20, 10, 15, 4, None, None, ("meadow_light", "meadow_light", "meadow_mid"), 3),
        (24, 10, 17, 5, "sunflower_yellow", "bakery_amber", ("leaf_forest", "meadow_mid", "meadow_light"), 4),
        (32, 10, 16, 5, "sunflower_yellow", "blonde_gold", ("meadow_mid", "meadow_light", "meadow_light"), 5),
        (37, 10, 17, 4, "crimson_ribbon", "terracotta_bright", ("leaf_forest", "meadow_mid", "meadow_light"), 6),
        (42, 10, 15, 5, "sky_dress_blue", "wind_cyan_bright", ("meadow_mid", "meadow_light", "meadow_light"), 7),
        (46, 10, 17, 4, None, None, ("leaf_forest", "meadow_light", "meadow_light"), 8),
    ]
    for args in front_clumps:
        plant_herb_clump(args[0], args[1], args[2], args[3], args[4], args[5], leaf_cols=args[6], seed_off=args[7])

    # Back row taller medicinal herbs & vibrant blossoms (resting on y=15, staying <= y=23)
    back_clumps = [
        (10, 15, 6, 6, "sunflower_yellow", "bakery_amber", ("pine_deep", "leaf_forest", "meadow_mid"), 11),
        (16, 15, 6, 7, "crimson_ribbon", "terracotta_bright", ("leaf_forest", "meadow_mid", "meadow_light"), 12),
        (22, 15, 6, 6, "sky_dress_blue", "wind_cyan_bright", ("morris_coat_green", "leaf_forest", "meadow_light"), 13),
        (32, 15, 6, 7, "crimson_ribbon", "flower_pink", ("leaf_forest", "meadow_mid", "meadow_light"), 14),
        (38, 15, 6, 6, "sky_dress_blue", "wind_cyan_bright", ("pine_deep", "leaf_forest", "meadow_mid"), 15),
        (44, 15, 6, 7, "sunflower_yellow", "blonde_gold", ("leaf_forest", "meadow_mid", "meadow_light"), 16),
    ]
    for args in back_clumps:
        plant_herb_clump(args[0], args[1], args[2], args[3], args[4], args[5], leaf_cols=args[6], seed_off=args[7])

    # Extra continuous lush green seedling carpet filling soil gaps cleanly
    for base_y, z0, z1 in ((10, 14, 19), (15, 4, 8)):
        for x in range(8, 47, 2):
            if 25 <= x <= 30:
                continue
            for z in range(z0, z1, 2):
                if vc.grid[x, base_y, z] < 0:
                    vc.set_vox(x, base_y, z, "meadow_light" if (x + z) % 4 == 0 else "meadow_mid")
                    if (x + z) % 6 == 0:
                        vc.set_vox(x, base_y + 1, z, "meadow_light")

    # 3. Side timber uprights & arched overhead drying beam (y=0..55)
    for px0, px1 in ((1, 5), (50, 54)):
        # Heavy stone base socket
        vc.fill_stone_box(px0 - 1, 0, 7, px1 + 1, 6, 15, ["stone_cool_mid", "paver_mid", "sandstone_warm"], block_w=3, block_h=3)
        vc.fill_box(px0, 5, 8, px1, 6, 14, "paver_light")
        # Upright timber column (y=6..49)
        vc.fill_box(px0, 6, 8, px1, 49, 13, "walnut_timber")
        vc.fill_box(px0 + 1, 7, 9, px1 - 1, 48, 12, "oak_mid")
        vc.fill_box(px0 + 1, 14, 8, px1 - 1, 46, 9, "oak_light")
        # Iron strap bands
        for iy in (15, 31, 45):
            vc.fill_box(px0, iy, 8, px1, iy + 2, 13, "slate_charcoal")

    # Knee braces connecting side columns cleanly to main overhead drying beam
    vc.draw_line_3d((4.0, 38.0, 10.5), (12.0, 46.5, 10.5), 1.35, "walnut_timber")
    vc.draw_line_3d((50.5, 38.0, 10.5), (42.5, 46.5, 10.5), 1.35, "walnut_timber")

    # Horizontal main drying beam & arched upper canopy truss (y=46..55)
    vc.fill_box(0, 46, 8, w, 49, 13, "walnut_timber")
    vc.fill_box(2, 47, 9, w - 2, 48, 12, "oak_light")
    # Decorative pitched wood canopy arch above drying beam so suspended herbs stay dry
    for x in range(2, w - 2):
        dx = abs(x - 27.0)
        arch_y = int(round(54.2 - (dx / 25.0) ** 1.6 * 5.2))
        vc.fill_box(x, 49, 9, x + 1, arch_y, 12, "oak_mid")
        vc.fill_box(x, arch_y - 1, 7, x + 1, arch_y + 1, 14, "walnut_timber")
    # Center guild brass herb-crest finial on peak
    vc.fill_box(25, 52, 7, 30, 55, 14, "brass_gold")
    vc.fill_box(26, 53, 8, 29, 55, 13, "meadow_light")

    # 4. Row of upside-down tied dried herb bundles & hanging herb bottles (y=29..46)
    def hang_dried_bundle(cx: int, cz: int, bot_y: int, col_a: str, col_b: str, stem_col: str = "baron_olive_armor") -> None:
        # Twine cord attached straight up into the y=46 overhead beam
        vc.fill_box(cx, 41, cz, cx + 1, 47, cz + 1, "dirt_road_warm")
        vc.fill_box(cx, 41, cz, cx + 1, 43, cz + 1, stem_col)
        vc.fill_box(cx - 1, 39, cz - 1, cx + 2, 41, cz + 2, "plaster_warm")  # tied rope collar
        vc.set_vox(cx + 1, 40, cz + 1, "crimson_ribbon")
        # Conical upside-down flared herb bouquet (narrow at tie y=39, wide diamond skirt y=33..36, tapered tips)
        for y in range(bot_y, 39):
            t = (39 - y) / max(1.0, 39 - bot_y)  # 0 at tie, 1 at bottom tip
            if t < 0.72:
                r = 0.9 + (t / 0.72) * 1.45
            else:
                r = 2.35 - ((t - 0.72) / 0.28) * 1.15
            for dx in range(-2, 3):
                for dz in range(-2, 3):
                    # Diamond/circular cross-section reads sharper than square blocks
                    if math.hypot(dx, dz) <= r and (abs(dx) + abs(dz) <= 3):
                        if y <= bot_y + 3:
                            col = col_a if (dx + dz + y) % 2 == 0 else col_b
                        else:
                            col = stem_col if (dx + y) % 3 != 0 else col_a
                        vc.set_vox(cx + dx, y, cz + dz, col)

    def hang_herb_bottle(cx: int, cz: int, bot_y: int, glass_col: str, hi_col: str) -> None:
        # Cord + brass hanger ring attached to y=46 beam
        vc.fill_box(cx, 41, cz, cx + 1, 47, cz + 1, "dirt_road_warm")
        vc.fill_box(cx, 42, cz - 1, cx + 1, 43, cz + 2, "brass_gold")
        # Cork stopper & slim bottleneck
        vc.fill_box(cx, 40, cz, cx + 1, 42, cz + 1, "oak_light")
        vc.fill_box(cx, 38, cz, cx + 1, 40, cz + 1, "steel_mid")
        # Rounded bulbous glass flask belly (diamond/round silhouette)
        vc.fill_box(cx - 1, bot_y + 1, cz - 1, cx + 2, 38, cz + 2, glass_col)
        vc.fill_box(cx, bot_y, cz, cx + 1, bot_y + 1, cz + 1, glass_col)
        vc.fill_box(cx, bot_y + 2, cz + 1, cx + 1, bot_y + 4, cz + 2, hi_col)
        vc.set_vox(cx, bot_y + 2, cz, "leaf_forest")
        vc.set_vox(cx + 1, bot_y + 3, cz, "meadow_light")

    hang_dried_bundle(10, 10, 31, "sky_dress_blue", "royal_navy", "baron_olive_armor")
    hang_herb_bottle(16, 11, 32, "slime_teal", "wind_cyan_bright")
    hang_dried_bundle(22, 10, 30, "crimson_ribbon", "flower_pink", "meadow_mid")
    hang_dried_bundle(27, 11, 29, "sunflower_yellow", "bakery_amber", "baron_olive_armor")
    hang_herb_bottle(33, 10, 32, "terracotta_bright", "bakery_amber")
    hang_dried_bundle(39, 11, 31, "terracotta_mid", "crimson_ribbon", "leaf_forest")
    hang_herb_bottle(45, 10, 33, "sky_dress_blue", "wind_cyan_bright")

    colliders = [
        vc.box_to_collider("planter_base_troughs", 4, 0, 1, 51, 16, 22, "solid"),
        vc.box_to_collider("planter_left_post", 1, 0, 7, 6, 55, 15, "solid"),
        vc.box_to_collider("planter_right_post", 49, 0, 7, 54, 55, 15, "solid"),
    ]
    return vc, {
        "display_name": "药草铺温室花槽与悬挂干花拱架",
        "facing": "+Z",
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# 2. int_stone_pillar_arch_vox (~0.88 x 4.40 x 0.88m)
# ---------------------------------------------------------------------------

def build_stone_pillar_arch(palette: PaletteV5) -> tuple[R15InteriorCanvas, dict[str, Any]]:
    w, h, d = 22, 110, 22  # 0.88m x 4.40m x 0.88m
    vc = R15InteriorCanvas(w, h, d, palette, seed=5202, origin_voxel=(w * 0.5, 0.0, d * 0.5))
    cx, cz = 11.0, 11.0

    # 1. Square & Octagonal Stepped Plinth Base (y=0..21)
    vc.fill_stone_box(
        0, 0, 0, w, 6, d,
        ["stone_cool_mid", "sandstone_warm", "paver_mid"],
        block_w=6, block_h=3, grout_prob=0.25,
    )
    vc.fill_octagon_y(cx, cz, 6, 8, 10.5, 15.5, "paver_light")
    vc.fill_octagon_y(cx, cz, 8, 14, 8.6, 12.6, "sandstone_warm")
    vc.fill_octagon_y(cx, cz, 12, 13, 8.6, 12.6, "stone_grout_dark")
    # Molded double-torus octagonal base rings (y=14..21)
    vc.fill_cylinder_y(cx, cz, 14, 17, 7.8, "paver_mid")
    vc.fill_cylinder_y(cx, cz, 17, 20, 6.9, "paver_light")
    vc.fill_cylinder_y(cx, cz, 20, 21, 6.4, "stone_cool_mid")

    # 2. Fluted Carved Warm Sandstone Shaft (y=21..80)
    for y in range(21, 80):
        # Mid-shaft decorative carved collar band (y=48..52) and upper necking ring (y=76..80)
        if 48 <= y < 52:
            r_outer = 6.5 if y in (49, 50) else 6.1
            col_ring = "paver_light" if y == 50 else "sandstone_warm"
            vc.fill_cylinder_y(cx, cz, y, y + 1, r_outer, col_ring)
            if y in (49, 50):
                for bx, bz in ((11, 4), (11, 17), (4, 11), (17, 11)):
                    vc.set_vox(bx, y, bz, "brass_gold")
            continue
        if 76 <= y < 80:
            r_neck = 6.7 if y in (77, 78) else 6.2
            vc.fill_cylinder_y(cx, cz, y, y + 1, r_neck, "paver_light" if y == 78 else "sandstone_warm")
            if y == 77:
                vc.fill_cylinder_y(cx, cz, y, y + 1, 6.75, "brass_gold", hollow_radius=6.0)
            continue

        # 8-flute sculpted sandstone shaft
        for x in range(4, 18):
            for z in range(4, 18):
                dx = (x + 0.5) - cx
                dz = (z + 0.5) - cz
                dist = math.hypot(dx, dz)
                ang = math.atan2(dz, dx)
                flute_wave = math.cos(8.0 * ang)  # +1 on 8 ribs, -1 in 8 deep concave flutes
                r_lim = 5.45 + 0.65 * flute_wave
                if dist <= r_lim:
                    if dist >= r_lim - 0.95 and flute_wave < -0.25:
                        col = "stone_cool_mid"
                    elif flute_wave > 0.35 and dist >= r_lim - 1.1:
                        col = "paver_light"
                    else:
                        course = (y // 4 + int(round((ang + math.pi) * 1.5))) % 3
                        col = "sandstone_warm" if course == 0 else ("paver_mid" if course == 1 else "plaster_warm")
                    vc.set_vox(x, y, z, col)

    # 3. 4-Way Cantilevered Bracketed Gothic Capital (y=80..103)
    # Flaring octagonal bell core growing smoothly out to 22x22
    for y in range(80, 103):
        t = (y - 80) / 22.0
        half_s = 6.0 + t * 5.0
        chamfer = 8.8 + t * 13.2
        col = "sandstone_warm" if (y // 3) % 2 == 0 else "paver_mid"
        vc.fill_octagon_y(cx, cz, y, y + 1, half_s, chamfer, col)

    # 4 Corner & 4 Cardinal Corbel Brackets + Carved Pointed Gothic Blind Arches (y=84..103)
    for y in range(84, 103):
        t = (y - 84) / 18.0
        reach = int(round(6.2 + t * 4.8))  # grows from 6 out to 11 (touches outer 0 & 21!)
        # 4 Corner projecting gothic ribs
        for sx in (-1, 1):
            for sz in (-1, 1):
                px = int(round(cx + sx * reach - 0.5))
                pz = int(round(cz + sz * reach - 0.5))
                for ox in (-1, 0, 1):
                    for oz in (-1, 0, 1):
                        vx = max(0, min(w - 1, px + ox))
                        vz = max(0, min(d - 1, pz + oz))
                        if abs(vx + 0.5 - cx) <= reach + 0.6 and abs(vz + 0.5 - cz) <= reach + 0.6:
                            vc.set_vox(vx, y, vz, "paver_light" if y >= 97 else "sandstone_warm")
        # 4 Cardinal cantilevered corbel brackets (N, S, E, W)
        for sign_c in (-1, 1):
            for u in range(-2, 2):
                # N/S center ribs along Z
                vz = max(0, min(d - 1, int(round(cz + sign_c * reach - 0.5))))
                vx = int(11 + u)
                vc.set_vox(vx, y, vz, "paver_light" if abs(u) <= 1 else "sandstone_warm")
                if y >= 94:
                    vc.set_vox(vx, y, max(0, min(d - 1, vz - sign_c)), "plaster_warm")
                # E/W center ribs along X
                vx2 = max(0, min(w - 1, int(round(cx + sign_c * reach - 0.5))))
                vz2 = int(11 + u)
                vc.set_vox(vx2, y, vz2, "paver_light" if abs(u) <= 1 else "sandstone_warm")
                if y >= 94:
                    vc.set_vox(max(0, min(w - 1, vx2 - sign_c)), y, vz2, "plaster_warm")

    # Carve 2 recessed pointed gothic blind-arch panels on each of the 4 cardinal capital faces (y=88..101)
    for face_sign in (-1, 1):
        z_outer = d - 1 if face_sign > 0 else 0
        z_in = z_outer - face_sign
        for bay_cx in (6, 15):
            for y in range(89, 100):
                dx_max = 1.6 if y < 95 else max(0.4, 1.6 - (y - 94) * 0.35)
                for x in range(bay_cx - 2, bay_cx + 3):
                    if abs(x - bay_cx) <= dx_max:
                        vc.carve_box(x, y, z_outer, x + 1, y + 1, z_outer + 1)
                        vc.set_vox(x, y, z_in, "stone_grout_dark")
        x_outer = w - 1 if face_sign > 0 else 0
        x_in = x_outer - face_sign
        for bay_cz in (6, 15):
            for y in range(89, 100):
                dz_max = 1.6 if y < 95 else max(0.4, 1.6 - (y - 94) * 0.35)
                for z in range(bay_cz - 2, bay_cz + 3):
                    if abs(z - bay_cz) <= dz_max:
                        vc.carve_box(x_outer, y, z, x_outer + 1, y + 1, z + 1)
                        vc.set_vox(x_in, y, z, "stone_grout_dark")

    # Decorative brass keystone bosses on the 4 cardinal corbel shields (y=94..97)
    for bx, bz in ((10, 0), (11, 0), (10, d - 1), (11, d - 1), (0, 10), (0, 11), (w - 1, 10), (w - 1, 11)):
        vc.fill_box(bx, 94, bz, bx + 1, 97, bz + 1, "brass_gold")

    # 4. Heavy Stepped Abacus Crown Cap (y=103..110, full 22x22)
    vc.fill_box(1, 102, 1, w - 1, 104, d - 1, "stone_cool_mid")
    vc.fill_box(1, 104, 1, w - 1, 106, d - 1, "paver_light")
    vc.fill_stone_box(
        0, 106, 0, w, 110, d,
        ["paver_light", "paver_mid", "sandstone_warm"],
        block_w=6, block_h=2, grout_prob=0.2,
    )
    vc.fill_box(0, 109, 0, w, 110, d, "plaster_warm")

    colliders = [
        vc.box_to_collider("pillar_base", 0, 0, 0, w, 21, d, "solid"),
        vc.box_to_collider("pillar_shaft", 5, 21, 5, 17, 82, 17, "solid"),
        vc.box_to_collider("pillar_capital", 0, 82, 0, w, h, d, "solid"),
    ]
    return vc, {
        "display_name": "雕花暖石立柱与拱券柱头",
        "facing": "+Z",
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# 3. int_clockwork_gear_vox (~2.20 x 2.20 x 0.32m, hub_centered=true around 0,0,0)
# ---------------------------------------------------------------------------

def build_clockwork_gear(palette: PaletteV5) -> tuple[R15InteriorCanvas, dict[str, Any]]:
    w, h, d = 55, 55, 8  # 2.20m diameter (r=27.5 vox) x 0.32m thick (8 vox), XY plane, Z rotation axis!
    cx, cy, cz = w * 0.5, h * 0.5, d * 0.5  # (27.5, 27.5, 4.0) -> exact symmetry around (0,0,0)
    vc = R15InteriorCanvas(w, h, d, palette, seed=5203, origin_voxel=(cx, cy, cz))

    # Build strictly quadrant-symmetric in XY and mirror-symmetric in Z so aabb_min + aabb_max == [0,0,0]
    for x in range(w):
        dx = abs((x + 0.5) - cx)
        for y in range(h):
            dy = abs((y + 0.5) - cy)
            r = math.hypot(dx, dy)
            ang = math.atan2(dy, dx)  # in [0, pi/2]

            # 1. Central Iron Axle & Brass Hub Sleeve (r <= 6.8)
            if r <= 1.65:
                vc.fill_box(x, y, 0, x + 1, y + 1, d, "slate_charcoal")
                if r <= 1.05:
                    vc.set_vox(x, y, 0, "steel_mid")
                    vc.set_vox(x, y, d - 1, "steel_mid")
                continue
            if r <= 4.4:
                col_hub = "blonde_gold" if r <= 2.9 else "brass_gold"
                vc.fill_box(x, y, 0, x + 1, y + 1, d, col_hub)
                # 4 symmetric dark iron keyway rivets on hub collar
                if 2.8 <= r <= 3.7 and abs(math.cos(ang) - math.sin(ang)) < 0.25:
                    vc.set_vox(x, y, 0, "slate_charcoal")
                    vc.set_vox(x, y, d - 1, "slate_charcoal")
                continue
            if r <= 6.6:
                vc.fill_box(x, y, 1, x + 1, y + 1, d - 1, "walnut_timber")
                if r <= 5.2:
                    vc.set_vox(x, y, 0, "brass_gold")
                    vc.set_vox(x, y, d - 1, "brass_gold")
                continue

            # 2. Brass Gear Rim & Inner Dark Oak Felloe (17.5 <= r <= 23.0)
            if 17.5 <= r <= 19.9:
                col_f = "oak_mid" if r >= 18.7 else "walnut_timber"
                vc.fill_box(x, y, 1, x + 1, y + 1, d - 1, col_f)
                continue
            if 19.9 < r <= 23.0:
                # Stepped flanged brass ring (protrudes full z=0..8 on middle flange band!)
                if 20.4 <= r <= 22.4:
                    col_b = "blonde_gold" if (20.8 <= r <= 21.8) else "brass_gold"
                    vc.fill_box(x, y, 0, x + 1, y + 1, d, col_b)
                else:
                    vc.fill_box(x, y, 1, x + 1, y + 1, d - 1, "brass_gold")
                # 16 rivets along brass rim (between tooth roots at 11.25 deg + k*22.5 deg)
                if 20.9 <= r <= 21.9:
                    nearest_mid = round((ang - math.pi / 16.0) / (math.pi / 8.0)) * (math.pi / 8.0) + math.pi / 16.0
                    if r * abs(ang - nearest_mid) <= 0.55:
                        vc.set_vox(x, y, 0, "walnut_timber")
                        vc.set_vox(x, y, d - 1, "walnut_timber")
                continue

            # 3. 16 Large Trapezoidal Wooden Gear Teeth (22.7 <= r <= 27.3)
            # In [0, pi/2], tooth centers sit at 0, pi/8, pi/4, 3*pi/8, pi/2 -> 16 exact teeth around 360 deg
            if 22.7 < r <= 27.25:
                nearest_tooth = round(ang / (math.pi / 8.0)) * (math.pi / 8.0)
                t_radial = (r - 22.7) / (27.25 - 22.7)
                # Trapezoidal angular half-width: wide base -> tapered crisp outer tip
                half_ang = 0.128 - t_radial * (0.128 - 0.064)
                da = abs(ang - nearest_tooth)
                if da <= half_ang:
                    # Sharp sunlit oak silhouette: walnut only at deep tooth socket, bright oak body & crown
                    if r <= 23.4:
                        tcol = "walnut_timber"
                    elif r >= 25.7 or da <= half_ang * 0.52:
                        tcol = "oak_light"
                    else:
                        tcol = "oak_mid"
                    vc.fill_box(x, y, 1, x + 1, y + 1, d - 1, tcol)
                    continue

            # 4. 8 Dark Oak Radial Spokes (at 0, 45, 90 deg in quadrant, r = 6.2..18.0)
            if 6.2 < r <= 18.0:
                nearest_spoke = round(ang / (math.pi / 4.0)) * (math.pi / 4.0)
                perp_dist = r * math.sin(abs(ang - nearest_spoke))
                # Flared spoke haunches near hub and rim
                flare = 0.55 if (r <= 8.5 or r >= 16.2) else 0.0
                if perp_dist <= 1.55 + flare:
                    if perp_dist <= 0.88:
                        vc.fill_box(x, y, 1, x + 1, y + 1, d - 1, "oak_mid")
                    else:
                        vc.fill_box(x, y, 2, x + 1, y + 1, d - 2, "walnut_timber")
                    # Brass spoke-clamp bolts near hub & outer rim
                    if (7.2 <= r <= 8.3 or 16.5 <= r <= 17.6) and perp_dist <= 1.1:
                        vc.set_vox(x, y, 1, "brass_gold")
                        vc.set_vox(x, y, d - 2, "brass_gold")

    # Enforce strict 3-axis mirror symmetry & full grid bounding extremes
    assert np.array_equal(vc.grid, vc.grid[::-1, :, :]), "Clockwork gear X-symmetry violated"
    assert np.array_equal(vc.grid, vc.grid[:, ::-1, :]), "Clockwork gear Y-symmetry violated"
    assert np.array_equal(vc.grid, vc.grid[:, :, ::-1]), "Clockwork gear Z-symmetry violated"

    return vc, {
        "display_name": "巨型木铜咬合钟楼大齿轮",
        "facing": "+Z",
        "hub_centered": True,
        "hub_local_pos": [0.0, 0.0, 0.0],
        "rotation_axis": "Z",
        "wheel_plane": "XY",
        "radius_m": 1.1,
        "tooth_count": 16,
        "chimney_top_pos": None,
        "collider_boxes": [],
    }


# ---------------------------------------------------------------------------
# 4. int_grandfather_clock_vox (~1.00 x 2.60 x 0.72m)
# ---------------------------------------------------------------------------

def build_grandfather_clock(palette: PaletteV5) -> tuple[R15InteriorCanvas, dict[str, Any]]:
    w, h, d = 25, 65, 18  # 1.00m x 2.60m x 0.72m
    vc = R15InteriorCanvas(w, h, d, palette, seed=5204, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # 1. Sculpted Walnut Plinth & Carved Bracket Feet (y=0..17)
    # 4 sturdy corner bracket feet on y=0 (full 1.00m x 0.72m footprint)
    for fx0, fx1 in ((0, 5), (20, 25)):
        for fz0, fz1 in ((0, 5), (13, 18)):
            vc.fill_box(fx0, 0, fz0, fx1, 3, fz1, "deep_espresso")
            vc.fill_box(fx0, 2, fz0, fx1, 4, fz1, "walnut_timber")
    # Solid lower pedestal cabinet (y=2..14)
    vc.fill_box(2, 2, 2, 23, 14, 16, "walnut_timber")
    # Recessed decorative front relief panel + brass diamond boss
    vc.fill_box(4, 4, 15, 21, 12, 16, "deep_espresso")
    vc.fill_box(6, 5, 15, 19, 11, 17, "oak_mid")
    vc.fill_box(7, 6, 16, 18, 10, 17, "oak_light")
    vc.fill_box(11, 7, 16, 14, 9, 17, "brass_gold")
    vc.set_vox(12, 8, 17, "blonde_gold")
    # Stepped waist ledge (y=14..17)
    vc.fill_box(1, 14, 1, 24, 16, 17, "walnut_timber")
    vc.fill_box(2, 16, 2, 23, 17, 16, "oak_light")

    # 2. Slender Walnut Trunk & Glass Pendulum Display Case (y=17..43)
    vc.fill_box(3, 17, 2, 22, 43, 15, "walnut_timber")
    # Carve deep showcase interior cavity (x=7..18, y=19..41, z=7..16)
    vc.carve_box(7, 19, 7, 18, 41, 16)
    # Royal navy velvet inner showcase lining (z=5..7)
    vc.fill_box(6, 18, 5, 19, 42, 7, "royal_navy")
    vc.fill_box(7, 19, 6, 18, 41, 7, "deep_indigo")
    vc.fill_box(7, 18, 7, 18, 19, 15, "walnut_timber")
    vc.fill_box(7, 40, 7, 18, 42, 15, "walnut_timber")

    # Flanking fluted walnut colonnettes + brass ring collars
    for cx0, cx1 in ((3, 6), (19, 22)):
        vc.fill_box(cx0, 17, 13, cx1, 43, 16, "walnut_timber")
        vc.fill_box(cx0 + 1, 18, 14, cx1 - 1, 42, 16, "oak_mid")
        vc.fill_box(cx0, 18, 13, cx1, 19, 16, "brass_gold")
        vc.fill_box(cx0, 41, 13, cx1, 42, 16, "brass_gold")

    # Arched glass showcase window frame + subtle corner glass glint voxels (leaves center wide open!)
    vc.fill_box(6, 18, 14, 7, 42, 16, "walnut_timber")
    vc.fill_box(18, 18, 14, 19, 42, 16, "walnut_timber")
    vc.fill_box(6, 18, 14, 19, 19, 16, "walnut_timber")
    vc.fill_box(6, 40, 14, 19, 42, 16, "walnut_timber")
    # Arched upper window spandrel
    vc.fill_box(7, 39, 14, 9, 40, 16, "oak_mid")
    vc.fill_box(16, 39, 14, 18, 40, 16, "oak_mid")
    # Tiny brass door latch + faint cyan corner glass highlights
    vc.fill_box(18, 29, 15, 19, 31, 16, "brass_gold")
    vc.set_vox(7, 38, 14, "wind_cyan_bright")
    vc.set_vox(8, 39, 14, "wind_cyan_bright")
    vc.set_vox(17, 20, 14, "wind_cyan_bright")

    # Visible Golden Pendulum & Brass Chain Weights inside showcase (z=9..12)
    # Center brass pendulum rod + circular disc bob
    vc.fill_box(12, 23, 10, 13, 41, 11, "blonde_gold")
    for px in range(10, 15):
        for py in range(21, 26):
            dist = math.hypot((px + 0.5) - 12.5, (py + 0.5) - 23.5)
            if dist <= 2.45:
                pcol = "sunflower_yellow" if dist <= 1.2 else ("blonde_gold" if dist <= 1.9 else "brass_gold")
                vc.fill_box(px, py, 9, px + 1, py + 1, 12, pcol)
    # Left & Right brass chains + cylindrical hanging weights
    for wx, wt_y0, wt_y1 in ((9, 28, 33), (15, 31, 36)):
        for cy in range(wt_y1, 41):
            ccol = "brass_gold" if cy % 2 == 0 else "steel_mid"
            vc.set_vox(wx, cy, 10, ccol)
        vc.fill_box(wx - 1, wt_y0, 9, wx + 2, wt_y1, 12, "brass_gold")
        vc.fill_box(wx, wt_y0 + 1, 11, wx + 1, wt_y1 - 1, 12, "blonde_gold")

    # 3. Upper Clock Hood & Warm Ivory Roman Dial (y=43..57)
    vc.fill_box(1, 43, 1, 24, 45, 17, "walnut_timber")
    vc.fill_box(2, 44, 2, 23, 45, 16, "oak_light")
    vc.fill_box(2, 45, 2, 23, 56, 15, "walnut_timber")
    # Hood corner pilasters
    for cx0, cx1 in ((2, 5), (20, 23)):
        vc.fill_box(cx0, 45, 13, cx1, 56, 16, "oak_mid")
        vc.fill_box(cx0, 45, 13, cx1, 46, 16, "brass_gold")
        vc.fill_box(cx0, 55, 13, cx1, 56, 16, "brass_gold")

    # Circular Brass Bezel & Warm Ivory Roman Clock Dial (cx=12.5, cy=50.5, z=14..16)
    dcx, dcy = 12.5, 50.5
    for x in range(6, 19):
        for y in range(44, 57):
            dist = math.hypot((x + 0.5) - dcx, (y + 0.5) - dcy)
            if 4.9 <= dist <= 5.95:
                vc.fill_box(x, y, 14, x + 1, y + 1, 16, "brass_gold" if dist >= 5.4 else "blonde_gold")
            elif dist < 4.9:
                vc.fill_box(x, y, 14, x + 1, y + 1, 15, "plaster_cream" if dist <= 3.7 else "ivory_bone")
    # Crisp dark Roman hour markers at 12, 3, 6, 9 (embedded in z=14 dial)
    for tx, ty in ((12, 54), (16, 50), (12, 46), (8, 50)):
        vc.set_vox(tx, ty, 14, "roast_ink")
    # Gilded Clock Hands (clean 10 o'clock & 3 o'clock style on z=15, resting directly on z=14 dial)
    for hx, hy in (
        (12, 50), (12, 51), (11, 51), (11, 52), (10, 52),
        (13, 50), (14, 50), (15, 50),
    ):
        vc.set_vox(hx, hy, 15, "brass_gold")
    vc.fill_box(12, 50, 15, 13, 51, 17, "sunflower_yellow")

    # 4. Curved Swan-Neck Pediment & Windbell Crest Crown (y=56..65)
    vc.fill_box(1, 56, 1, 24, 58, 17, "walnut_timber")
    vc.fill_box(2, 57, 2, 23, 58, 16, "oak_light")
    # Twin side brass urn finials
    for fx in (2, 21):
        vc.fill_box(fx, 58, 13, fx + 2, 60, 15, "brass_gold")
        vc.fill_box(fx, 60, 13, fx + 2, 62, 15, "blonde_gold")
    # Curved swan-neck broken-arch walnut scrolls (y=58..63)
    arch_pts = [(3, 58), (4, 59), (5, 60), (6, 61), (7, 62), (8, 62), (9, 61)]
    for ax, ay in arch_pts:
        vc.fill_box(ax, ay, 12, ax + 1, ay + 2, 15, "walnut_timber")
        vc.fill_box(w - 1 - ax, ay, 12, w - ax, ay + 2, 15, "walnut_timber")
        if ay >= 61:
            vc.set_vox(ax, ay + 1, 15, "brass_gold")
            vc.set_vox(w - 1 - ax, ay + 1, 15, "brass_gold")

    # Central Windbell Emblem Finial Crown (x=9..16, y=58..65)
    vc.fill_box(10, 58, 10, 15, 62, 14, "walnut_timber")
    vc.fill_box(11, 58, 11, 14, 62, 15, "royal_navy")
    vc.fill_box(11, 61, 13, 14, 64, 15, "blonde_gold")
    vc.fill_box(10, 59, 13, 15, 61, 15, "brass_gold")
    vc.fill_box(12, 64, 12, 13, 65, 14, "brass_gold")
    vc.set_vox(12, 59, 15, "wind_cyan_bright")

    colliders = [vc.box_to_collider("grandfather_clock_body", 1, 0, 1, w - 1, h, d - 1, "solid")]
    return vc, {
        "display_name": "贵族官邸雕花落地大摆钟",
        "facing": "+Z",
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# 5. int_kitchen_hutch_vox (~2.00 x 2.20 x 0.72m)
# ---------------------------------------------------------------------------

def build_kitchen_hutch(palette: PaletteV5) -> tuple[R15InteriorCanvas, dict[str, Any]]:
    w, h, d = 50, 55, 18  # 2.00m x 2.20m x 0.72m
    vc = R15InteriorCanvas(w, h, d, palette, seed=5205, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # 1. Lower Oak Cabinet Base with 3 Framed Doors & 2 Cutlery Drawers (y=0..22)
    # Chunky turned feet & scalloped apron
    for lx in (2, 17, 30, 45):
        vc.fill_box(lx, 0, 2, lx + 3, 3, 5, "walnut_timber")
        vc.fill_box(lx, 0, 13, lx + 3, 3, 16, "walnut_timber")
    vc.fill_box(2, 2, 2, 48, 20, 16, "walnut_timber")
    vc.fill_box(3, 3, 3, 47, 20, 15, "oak_mid")

    # 3 recessed lower cabinet doors (y=4..14, z=15..17)
    for dx0, dx1 in ((4, 16), (18, 32), (34, 46)):
        vc.fill_box(dx0, 4, 15, dx1, 14, 17, "walnut_timber")
        vc.fill_wood_plank_box(dx0 + 1, 5, 15, dx1 - 1, 13, 16, axis="x", plank_step=2, cols=("oak_light", "oak_mid"))
        knob_x = dx1 - 2 if dx0 < 20 else dx0 + 1
        vc.set_vox(knob_x, 9, 16, "brass_gold")
    # 2 upper drawers (y=15..19, z=15..17)
    for dx0, dx1 in ((4, 24), (26, 46)):
        vc.fill_box(dx0, 15, 15, dx1, 19, 17, "oak_light")
        vc.fill_box(dx0, 15, 15, dx1, 16, 17, "walnut_timber")
        mid_x = (dx0 + dx1) // 2
        vc.fill_box(mid_x - 1, 17, 16, mid_x + 1, 18, 17, "brass_gold")

    # Thick butcher-block countertop (y=20..22, z=1..18)
    vc.fill_box(0, 20, 1, w, 21, d, "walnut_timber")
    vc.fill_wood_plank_box(0, 21, 1, w, 22, d, axis="x", plank_step=4, cols=("oak_light", "paver_light"))

    # 2. Countertop Props (y=22..30, z=10..17)
    # Left: Double-Handled Copper Stew Pot (x=5..15, cx=10.0, cz=13.5)
    vc.fill_cylinder_y(10.0, 13.5, 22, 27, 4.1, "terracotta_mid")
    vc.fill_cylinder_y(10.0, 13.5, 24, 26, 4.15, "terracotta_bright")
    vc.fill_cylinder_y(10.0, 13.5, 26, 27, 4.25, "chestnut_bright")
    # Twin protruding copper/iron loop handles
    for hx in (4, 14):
        vc.fill_box(hx, 24, 12, hx + 2, 26, 15, "slate_charcoal")
        vc.set_vox(hx if hx < 10 else hx + 1, 25, 13, "brass_gold")
    # Fitted domed copper lid + brass loop knob
    vc.fill_cylinder_y(10.0, 13.5, 27, 28, 3.6, "chestnut_mid")
    vc.fill_cylinder_y(10.0, 13.5, 28, 29, 2.1, "terracotta_bright")
    vc.fill_box(9, 29, 13, 11, 30, 14, "brass_gold")

    # Center-right: Wooden Chopping Board, Scored Bread Loaf, Cut Slices & Knife (x=19..37)
    vc.fill_box(19, 22, 11, 35, 23, 17, "paver_light")
    vc.fill_box(35, 22, 13, 37, 23, 15, "oak_light")  # chopping board handle
    # Plump scored golden bread loaf (x=20..28, y=23..26, z=12..16)
    vc.fill_box(21, 23, 12, 28, 25, 16, "bakery_amber")
    vc.fill_box(22, 25, 13, 27, 26, 15, "chestnut_bright")
    vc.set_vox(23, 25, 14, "oak_light")
    vc.set_vox(25, 25, 14, "oak_light")
    # 2 fresh sliced pieces of bread showing ivory crumb
    vc.fill_box(29, 23, 12, 30, 25, 15, "plaster_cream")
    vc.fill_box(29, 25, 12, 30, 26, 15, "bakery_amber")
    vc.fill_box(31, 23, 13, 32, 25, 16, "plaster_cream")
    vc.fill_box(31, 25, 13, 32, 26, 16, "bakery_amber")
    # Small steel knife + bright red apple
    vc.fill_box(33, 23, 14, 35, 24, 15, "steel_mid")
    vc.fill_box(33, 23, 15, 34, 24, 17, "walnut_timber")
    vc.fill_box(16, 22, 13, 18, 24, 15, "crimson_ribbon")
    vc.set_vox(17, 24, 14, "leaf_forest")

    # Right countertop: Ceramic butter crock & mortar
    vc.fill_cylinder_y(42.5, 13.5, 22, 27, 2.3, "slime_teal")
    vc.fill_cylinder_y(42.5, 13.5, 27, 28, 1.5, "oak_light")

    # 3. Upper Open Plate-Rack Shelving (y=22..55, z=1..10)
    # Warm dark walnut & oak vertical beadboard backing (makes white & blue china POP!)
    vc.fill_wood_plank_box(2, 22, 1, 48, 53, 3, axis="x", plank_step=3, cols=("walnut_timber", "oak_mid"))
    # Side sculpted cheek walls
    for sx0, sx1 in ((2, 5), (45, 48)):
        vc.fill_box(sx0, 22, 2, sx1, 53, 10, "walnut_timber")
        vc.fill_box(sx0 + 1, 23, 3, sx1 - 1, 52, 9, "oak_mid")
    # Middle & Upper display shelves (lowered 1 vox to y=32 & y=42 so upper plates show 100% unobstructed!)
    for sy in (32, 42):
        vc.fill_box(4, sy, 2, 46, sy + 2, 10, "oak_mid")
        vc.fill_box(4, sy + 1, 9, 46, sy + 2, 10, "oak_light")

    # Top scalloped pelmet & overhanging cornice crown (y=51..55 -> keeps plates below y=51 crystal-clear!)
    vc.fill_box(2, 51, 9, 48, 52, 10, "oak_mid")
    for sx in range(8, 43, 6):
        vc.carve_box(sx, 51, 9, sx + 3, 52, 10)
    vc.fill_box(0, 52, 0, w, 54, 11, "walnut_timber")
    vc.fill_box(1, 54, 0, w - 1, 55, 12, "oak_light")

    # 4. Upper Open Shelves Contents: Blue-Rimmed White Plates, Earthenware Jars, Ladles & Flower Vase
    def draw_blue_rim_plate(cx_p: int, y_bot: int, z_back: int, radius: float = 2.95) -> None:
        cy_p = y_bot + radius
        for x in range(cx_p - 4, cx_p + 5):
            for y in range(y_bot, y_bot + 7):
                dist = math.hypot((x + 0.5) - (cx_p + 0.5), (y + 0.5) - cy_p)
                if dist <= radius:
                    vc.set_vox(x, y, z_back, "ivory_bone")
                    if dist >= radius - 1.1:
                        pcol = "royal_navy" if (x + y) % 2 == 0 else "sky_dress_blue"
                        vc.set_vox(x, y, z_back + 1, pcol)
                    else:
                        pcol = "sky_dress_blue" if dist <= 0.85 else "plaster_cream"
                        vc.set_vox(x, y, z_back + 1, pcol)

    # Upper shelf (y=44..51): 3 large unobstructed blue-rimmed white porcelain plates + 1 tall earthenware pitcher
    draw_blue_rim_plate(10, 44, 3, radius=2.95)
    draw_blue_rim_plate(20, 44, 3, radius=2.95)
    draw_blue_rim_plate(30, 44, 3, radius=2.95)
    # Tall earthenware pitcher on upper right (x=38..43)
    vc.fill_cylinder_y(40.5, 6.0, 44, 49, 2.2, "terracotta_mid")
    vc.fill_cylinder_y(40.5, 6.0, 49, 51, 1.4, "paver_mid")
    vc.fill_box(42, 45, 5, 44, 49, 7, "terracotta_dark")  # pitcher handle

    # Middle shelf (y=34..41): Small flower vase + stacked bowls + 1 upright plate + 2 earthenware crocks
    # Small sky-blue flower vase with pink & yellow blossoms (x=7..12)
    vc.fill_cylinder_y(9.5, 6.5, 34, 38, 1.8, "sky_dress_blue")
    vc.fill_cylinder_y(9.5, 6.5, 37, 39, 1.1, "wind_cyan_bright")
    vc.fill_box(9, 38, 6, 10, 41, 7, "leaf_forest")
    vc.set_vox(8, 39, 6, "meadow_light")
    vc.set_vox(10, 39, 6, "meadow_light")
    vc.set_vox(9, 39, 5, "meadow_light")
    vc.set_vox(8, 40, 6, "flower_pink")
    vc.set_vox(10, 40, 6, "sunflower_yellow")
    vc.set_vox(9, 40, 7, "flower_pink")
    vc.set_vox(9, 41, 6, "sunflower_yellow")

    # Nested porcelain bowl stack (x=15..20) + blue-rimmed plate (x=25)
    vc.fill_cylinder_y(17.5, 6.5, 34, 36, 2.3, "ivory_bone")
    vc.fill_cylinder_y(17.5, 6.5, 36, 37, 2.3, "sky_dress_blue")
    vc.fill_cylinder_y(17.5, 6.5, 37, 39, 2.0, "plaster_cream")
    vc.fill_cylinder_y(17.5, 6.5, 39, 40, 2.0, "royal_navy")
    draw_blue_rim_plate(25, 34, 3, radius=2.85)

    # Earthenware storage jars (x=31..44)
    vc.fill_cylinder_y(34.5, 6.5, 34, 40, 2.5, "paver_mid")
    vc.fill_cylinder_y(34.5, 6.5, 38, 40, 2.55, "sandstone_warm")
    vc.fill_cylinder_y(34.5, 6.5, 40, 41, 1.6, "oak_light")
    vc.fill_cylinder_y(41.5, 6.5, 34, 39, 2.2, "chestnut_mid")
    vc.fill_cylinder_y(41.5, 6.5, 39, 40, 1.4, "walnut_timber")

    # Hanging soup ladles & wooden spoon suspended cleanly from shelf undersides (zero overlap!)
    for lx, sy_top, lcol in ((15, 32, "steel_mid"), (26, 32, "brass_gold"), (37, 32, "oak_light")):
        vc.fill_box(lx, sy_top - 5, 8, lx + 1, sy_top, 9, lcol)
        vc.fill_box(lx - 1, sy_top - 7, 8, lx + 2, sy_top - 5, 9, "silver_steel_hi" if lcol == "steel_mid" else lcol)
    for lx, sy_top, lcol in ((29, 42, "brass_gold"), (13, 42, "steel_mid")):
        vc.fill_box(lx, sy_top - 4, 8, lx + 1, sy_top, 9, lcol)
        vc.fill_box(lx - 1, sy_top - 6, 8, lx + 2, sy_top - 4, 9, lcol)

    colliders = [
        vc.box_to_collider("kitchen_hutch_lower", 0, 0, 1, w, 22, d, "solid"),
        vc.box_to_collider("kitchen_hutch_upper", 2, 22, 1, w - 2, h, 11, "solid"),
    ]
    return vc, {
        "display_name": "民居温馨橡木餐具碗橱",
        "facing": "+Z",
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# 6. int_guild_counter_vox (~3.40 x 1.56 x 1.20m)
# ---------------------------------------------------------------------------

def build_guild_counter(palette: PaletteV5) -> tuple[R15InteriorCanvas, dict[str, Any]]:
    w, h, d = 85, 39, 30  # 3.40m x 1.56m x 1.20m
    vc = R15InteriorCanvas(w, h, d, palette, seed=5206, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # 1. Wide Curved / Crescent Stone-and-Oak Guild Reception Counter (x=10..75, z=12..29, y=0..26)
    def counter_z_bounds(x: int) -> tuple[int, int]:
        # Flat center reception front (x=24..61 -> z=15..28), wings sweep smoothly back toward -Z
        if 24 <= x <= 61:
            return 15, 28
        dist_wing = (24 - x) if x < 24 else (x - 61)
        t = dist_wing / 14.0
        zf = int(round(28 - 7.0 * (t ** 1.25)))
        zb = int(round(15 - 3.5 * (t ** 1.15)))
        return zb, zf

    for x in range(10, 75):
        zb, zf = counter_z_bounds(x)
        # Warm stone masonry plinth (y=0..9)
        vc.fill_stone_box(
            x, 0, zb, x + 1, 9, zf + 1,
            ["paver_mid", "sandstone_warm", "paver_light", "stone_cool_mid"],
            block_w=5, block_h=3, grout_prob=0.25,
        )
        vc.fill_box(x, 8, zb, x + 1, 9, zf + 1, "paver_light")

        # Deep oak counter body (y=9..23) with recessed front face for lattice grille
        vc.fill_box(x, 9, zb, x + 1, 23, zf - 1, "walnut_timber")
        vc.fill_box(x, 10, zb + 1, x + 1, 22, zf - 2, "oak_mid")

        # Front lattice wooden grille panels (crisp vertical + horizontal slats that stay clean along curved wings!)
        is_pilaster = (x in (10, 11, 23, 24, 35, 36, 48, 49, 60, 61, 73, 74))
        if is_pilaster:
            vc.fill_box(x, 9, zf - 1, x + 1, 23, zf + 1, "walnut_timber")
            vc.fill_box(x, 11, zf, x + 1, 21, zf + 1, "oak_light")
        else:
            vc.fill_box(x, 9, zf - 1, x + 1, 11, zf + 1, "walnut_timber")
            vc.fill_box(x, 21, zf - 1, x + 1, 23, zf + 1, "walnut_timber")
            vc.fill_box(x, 11, zf - 2, x + 1, 21, zf, "umber_shadow")
            for y in range(11, 21):
                if (x % 3 == 0) or (y in (14, 18)):
                    vc.set_vox(x, y, zf, "oak_light")
                    if (x % 6 == 0) and (y in (14, 18)):
                        vc.set_vox(x, y, zf, "brass_gold")

        # Wide projecting polished oak countertop slab (y=23..26)
        vc.fill_box(x, 23, zb - 1, x + 1, 25, zf + 2, "walnut_timber")
        slab_col = "oak_light" if (x % 4 != 0) else "oak_mid"
        vc.fill_box(x, 25, zb - 1, x + 1, 26, zf + 2, slab_col)

    # Side end-cap stone & lattice walls at x=10 and x=74 so curved wing ends are completely enclosed
    for ex in (10, 74):
        zb, zf = counter_z_bounds(ex)
        vc.fill_box(ex, 9, zb, ex + 1, 23, zf + 1, "walnut_timber")
        vc.fill_box(ex, 23, zb - 1, ex + 1, 26, zf + 2, "oak_light")

    # Center-front Windbell Guild Crest Plaque on counter apron (x=38..47, y=11..21, z=28..30)
    vc.fill_box(38, 11, 27, 47, 21, 29, "walnut_timber")
    vc.fill_box(39, 12, 28, 46, 20, 29, "royal_navy")
    vc.fill_box(41, 14, 29, 44, 18, 30, "blonde_gold")
    vc.fill_box(40, 14, 29, 45, 16, 30, "brass_gold")
    vc.set_vox(42, 13, 29, "wind_cyan_bright")

    # Brass counter corner trims
    for bx in (11, 24, 60, 73):
        _, zf = counter_z_bounds(bx)
        vc.fill_box(bx, 25, zf + 1, bx + 1, 26, zf + 2, "brass_gold")

    # 2. Countertop Guild Reception Props (all resting firmly on y=26)
    # (a) Left wing: Rolled bounty scrolls & wax seal (x=14..21, z=18..24)
    vc.fill_box(15, 26, 19, 20, 28, 21, "plaster_cream")
    vc.fill_box(17, 26, 19, 18, 28, 21, "crimson_ribbon")
    vc.fill_box(14, 26, 21, 19, 28, 23, "ivory_bone")
    vc.set_vox(16, 27, 22, "crimson_ribbon")

    # (b) Left-center: Copper Service Bell (铜摇铃, x=24..29, z=19..24, y=26..30)
    vc.fill_box(24, 26, 19, 29, 27, 24, "walnut_timber")
    vc.fill_box(25, 27, 20, 28, 29, 23, "brass_gold")
    vc.fill_box(25, 27, 21, 28, 28, 22, "bakery_amber")
    vc.fill_box(26, 29, 21, 27, 30, 22, "sunflower_yellow")

    # (c) Center: Thick Open Parchment Adventurer Registry Ledger (x=35..50, z=18..25, y=26..29)
    vc.fill_box(35, 26, 18, 50, 27, 25, "crimson_ribbon")
    vc.fill_box(36, 27, 19, 42, 29, 24, "ivory_bone")
    vc.fill_box(43, 27, 19, 49, 29, 24, "plaster_cream")
    vc.fill_box(42, 27, 19, 43, 28, 24, "walnut_timber")  # center spine fold
    # Dark ink ledger script lines + crimson bookmark ribbon
    for ly in (20, 22):
        vc.fill_box(37, 28, ly, 41, 29, ly + 1, "deep_espresso")
        vc.fill_box(44, 28, ly, 48, 29, ly + 1, "deep_espresso")
    vc.fill_box(44, 26, 24, 45, 28, 26, "crimson_ribbon")

    # (d) Right of ledger: Inkwell & Tall Feather Quill (x=52..57, z=18..22, y=26..34)
    vc.fill_box(52, 26, 19, 55, 28, 22, "slate_charcoal")
    vc.fill_box(53, 28, 20, 54, 29, 21, "brass_gold")
    # Slanted feather quill rising crisply from inkwell neck (100% 6-connected)
    quill_pts = [(53, 29, 20), (54, 29, 20), (54, 30, 20), (55, 30, 20), (55, 31, 20), (56, 31, 20), (56, 32, 20), (57, 32, 20), (57, 33, 20)]
    for qi, (qx, qy, qz) in enumerate(quill_pts):
        qcol = "wind_cyan_bright" if qi >= 7 else ("plaster_cream" if qi >= 2 else "ivory_bone")
        vc.set_vox(qx, qy, qz, qcol)
        if 2 <= qi <= 6:
            vc.set_vox(qx, qy + 1, qz, "plaster_cream")

    # (e) Right wing: Plump Bounty Gold Coin Pouches + Spilled Gold Coins (x=60..71, z=16..23, y=26..30)
    for px, pz, ph, pcol in ((61, 19, 4, "paver_mid"), (66, 18, 4, "chestnut_mid"), (64, 21, 3, "oak_light")):
        vc.fill_box(px, 26, pz, px + 3, 26 + ph - 1, pz + 3, pcol)
        vc.fill_box(px + 1, 26 + ph - 1, pz + 1, px + 2, 26 + ph, pz + 2, "walnut_timber")
    # Open coin pouch rim + spilling bounty gold coins on countertop
    vc.fill_box(68, 26, 19, 71, 28, 22, "paver_mid")
    vc.fill_box(69, 28, 20, 70, 29, 21, "sunflower_yellow")
    for gx, gz, gcol in ((67, 22, "sunflower_yellow"), (68, 22, "blonde_gold"), (69, 22, "brass_gold"), (70, 21, "sunflower_yellow")):
        vc.set_vox(gx, 26, gz, gcol)

    # 3. Two Tall Blue-and-Gold Windbell Guild Standing Banners Behind Counter (x=0..10 & x=75..85, z=0..8, y=0..39)
    def build_standing_banner(cx_b: int) -> None:
        cz_b = 3
        # Heavy stone & walnut stepped octagonal stand base (y=0..6)
        vc.fill_stone_box(cx_b - 4, 0, cz_b - 3, cx_b + 5, 3, cz_b + 4, ["stone_cool_mid", "paver_mid", "sandstone_warm"], block_w=3, block_h=2)
        vc.fill_box(cx_b - 3, 3, cz_b - 2, cx_b + 4, 5, cz_b + 3, "walnut_timber")
        vc.fill_box(cx_b - 2, 5, cz_b - 1, cx_b + 3, 6, cz_b + 2, "brass_gold")
        # Tall vertical wooden banner pole (y=6..36) + brass spear finial (y=36..39)
        vc.fill_box(cx_b, 6, cz_b, cx_b + 1, 36, cz_b + 1, "walnut_timber")
        vc.fill_box(cx_b - 1, 35, cz_b, cx_b + 2, 37, cz_b + 1, "brass_gold")
        vc.fill_box(cx_b, 37, cz_b, cx_b + 1, 39, cz_b + 1, "blonde_gold")
        # Horizontal crossbar (y=33..35, z=cz_b+1)
        vc.fill_box(cx_b - 4, 34, cz_b, cx_b + 5, 35, cz_b + 2, "oak_light")
        vc.fill_box(cx_b - 5, 34, cz_b + 1, cx_b - 4, 35, cz_b + 2, "brass_gold")
        vc.fill_box(cx_b + 5, 34, cz_b + 1, cx_b + 6, 35, cz_b + 2, "brass_gold")
        # Blue & Gold Windbell Guild hanging cloth banner (y=12..34, z=cz_b+1..cz_b+3)
        for bx in range(cx_b - 4, cx_b + 5):
            # Swallowtail pointed tip at bottom center
            dist_c = abs(bx - cx_b)
            bot_y = 12 + dist_c
            for y in range(bot_y, 34):
                is_border = (bx in (cx_b - 4, cx_b + 4)) or (y == bot_y) or (y == 33)
                col = "blonde_gold" if (is_border and y <= 16) else ("brass_gold" if is_border else ("sky_dress_blue" if dist_c <= 2 else "royal_navy"))
                bz = cz_b + 2 if (bx % 2 == 0) else cz_b + 1
                vc.set_vox(bx, y, bz, col)
                vc.set_vox(bx, y, cz_b + 1, col)
        # Golden Windbell emblem woven on banner front (+Z)
        vc.fill_box(cx_b - 1, 23, cz_b + 2, cx_b + 2, 27, cz_b + 3, "blonde_gold")
        vc.fill_box(cx_b - 2, 22, cz_b + 2, cx_b + 3, 24, cz_b + 3, "brass_gold")
        vc.set_vox(cx_b, 20, cz_b + 2, "wind_cyan_bright")
        vc.set_vox(cx_b, 21, cz_b + 2, "wind_cyan_bright")

    build_standing_banner(5)
    build_standing_banner(79)

    colliders = [
        vc.box_to_collider("guild_counter_center", 23, 0, 14, 62, 26, 29, "solid"),
        vc.box_to_collider("guild_counter_left_wing", 10, 0, 11, 24, 26, 28, "solid"),
        vc.box_to_collider("guild_counter_right_wing", 61, 0, 11, 75, 26, 28, "solid"),
        vc.box_to_collider("guild_banner_left", 0, 0, 0, 11, h, 7, "solid"),
        vc.box_to_collider("guild_banner_right", 74, 0, 0, 85, h, 7, "solid"),
    ]
    return vc, {
        "display_name": "冒险者行会弧面木石接待柜台与立旗",
        "facing": "+Z",
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# Registry, Build Pipeline & Blender 5.2.1 3/4 Audit Renderer
# ---------------------------------------------------------------------------

R15_B_BUILDERS: dict[str, Callable[[PaletteV5], tuple[R15InteriorCanvas, dict[str, Any]]]] = {
    "int_herb_drying_planter_vox": build_herb_drying_planter,
    "int_stone_pillar_arch_vox": build_stone_pillar_arch,
    "int_clockwork_gear_vox": build_clockwork_gear,
    "int_grandfather_clock_vox": build_grandfather_clock,
    "int_kitchen_hutch_vox": build_kitchen_hutch,
    "int_guild_counter_vox": build_guild_counter,
}


def build_r15_interiors_b(only_ids: set[str] | None = None) -> dict[str, Any]:
    from voxel_mesh_core import build_and_export_voxel_glb, load_palette  # noqa: E402

    palette = load_palette(PALETTE_JSON_PATH)
    INTERIORS_OUT_DIR.mkdir(parents=True, exist_ok=True)
    results: dict[str, Any] = {}
    t_all = time.perf_counter()

    for aid, builder in R15_B_BUILDERS.items():
        if only_ids and aid not in only_ids:
            continue
        t0 = time.perf_counter()
        vc, extra = builder(palette)
        is_hub_centered = bool(extra.get("hub_centered", False))
        assert_connected(vc.grid, aid, hub_centered=is_hub_centered)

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
        assert tris <= MAX_TRIANGLES_PER_ASSET, f"{aid}: triangles {tris} > {MAX_TRIANGLES_PER_ASSET}"

        if is_hub_centered:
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
            f"[OK] {aid:<30} | vox={meta['voxel_count']:>6} | tris={tris:>5} "
            f"| size={meta['size_m']} | aabb={meta['aabb_min']}..{meta['aabb_max']} "
            f"| srgb<={max_srgb} | oop=0 | {elapsed:.3f}s"
        )

    print(f"\nBuilt {len(results)} Round 15 Worker-B interior props in {time.perf_counter() - t_all:.3f}s")
    return results


def _blender_audit_worker(tiles_dir: Path) -> None:
    import bpy  # type: ignore
    from mathutils import Vector  # type: ignore

    tiles_dir.mkdir(parents=True, exist_ok=True)
    res_x, res_y = 820, 640

    def reset_scene() -> None:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        scene = bpy.context.scene
        scene.render.engine = "BLENDER_EEVEE"
        scene.render.resolution_x = res_x
        scene.render.resolution_y = res_y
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
        sun_data.energy = 2.60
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

    def frame_camera(bmin: Vector, bmax: Vector, view_dir: Vector, fill_ratio: float = 0.80) -> None:
        center = (bmin + bmax) * 0.5
        cam_data = bpy.data.cameras.new("AuditCam")
        cam_data.lens = 48.0
        cam_data.sensor_width = 36.0
        cam_data.clip_start = 0.02
        cam_data.clip_end = 500.0
        cam_obj = bpy.data.objects.new("AuditCam", cam_data)
        bpy.context.scene.collection.objects.link(cam_obj)
        bpy.context.scene.camera = cam_obj

        v_dir = view_dir.normalized()
        quat = (-v_dir).to_track_quat("-Z", "Y")
        cam_obj.rotation_euler = quat.to_euler()
        cam_right = quat @ Vector((1.0, 0.0, 0.0))
        cam_up = quat @ Vector((0.0, 1.0, 0.0))

        aspect = res_x / float(res_y)
        tan_hx = (cam_data.sensor_width * 0.5) / cam_data.lens
        tan_hy = tan_hx / aspect

        corners = [
            Vector((x, y, z))
            for x in (bmin.x, bmax.x)
            for y in (bmin.y, bmax.y)
            for z in (bmin.z, bmax.z)
        ]
        need_dist = 0.5
        for c in corners:
            rel = c - center
            px = abs(rel.dot(cam_right))
            py = abs(rel.dot(cam_up))
            pz = rel.dot(v_dir)  # closer to camera is positive
            need_dist = max(need_dist, pz + px / (tan_hx * fill_ratio))
            need_dist = max(need_dist, pz + py / (tan_hy * fill_ratio))

        cam_obj.location = center + v_dir * need_dist

    # Custom 3/4 overhead angles (Blender space: +X right, -Y front(+Z), +Z up(+Y))
    view_dirs = {
        "int_herb_drying_planter_vox": (Vector((0.52, -1.0, 0.44)), 0.78),
        "int_stone_pillar_arch_vox": (Vector((0.68, -1.0, 0.36)), 0.80),
        "int_clockwork_gear_vox": (Vector((0.46, -1.0, 0.36)), 0.80),
        "int_grandfather_clock_vox": (Vector((0.48, -1.0, 0.34)), 0.78),
        "int_kitchen_hutch_vox": (Vector((0.52, -1.0, 0.42)), 0.80),
        "int_guild_counter_vox": (Vector((0.54, -1.0, 0.58)), 0.80),
    }

    for idx, aid in enumerate(R15_B_BUILDERS.keys()):
        reset_scene()
        glb_path = INTERIORS_OUT_DIR / f"{aid}.glb"
        bmin, bmax = import_glb_and_bbox(glb_path)
        fix_materials()
        span = max(3.5, (bmax - bmin).length * 4.5)
        add_ground_plane(bmin.z - 0.002, span)
        vdir, fill_r = view_dirs.get(aid, (Vector((0.55, -1.0, 0.45)), 0.78))
        frame_camera(bmin, bmax, vdir, fill_ratio=fill_r)
        out_png = tiles_dir / f"{idx:02d}_{aid}.png"
        bpy.context.scene.render.filepath = str(out_png)
        bpy.ops.render.render(write_still=True)


def run_audit_render(blender_exe: Path) -> Path:
    from PIL import Image, ImageDraw, ImageFont  # type: ignore

    AUDIT_PNG_PATH.parent.mkdir(parents=True, exist_ok=True)
    tmp_dir = AUDIT_PNG_PATH.parent / "_tmp_r15_int_props_b"
    shutil.rmtree(tmp_dir, ignore_errors=True)
    tmp_dir.mkdir(parents=True, exist_ok=True)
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
        print("Launching Blender 5.2.1 R15 interior props B audit render:", " ".join(cmd))
        subprocess.run(cmd, check=True)

        cols, rows = 3, 2
        tw, th = 820, 640
        header_h = 74
        sheet = Image.new("RGB", (cols * tw, header_h + rows * th), (26, 28, 32))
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
        for aid in R15_B_BUILDERS.keys():
            mp = INTERIORS_OUT_DIR / f"{aid}.meta.json"
            metas.append(json.loads(mp.read_text(encoding="utf-8")))

        total_tris = sum(int(m["mesh_stats"]["triangles"]) for m in metas)
        total_vox = sum(int(m["voxel_count"]) for m in metas)
        title_txt = (
            f"Windbell Hamlet Round 15 Interior Props B Audit | 6 Building-Specific Props | "
            f"{total_tris:,} Tris | {total_vox:,} Voxels | VOXEL_SIZE=0.04m"
        )
        draw.text((22, 22), title_txt, fill=(242, 232, 210), font=font_title)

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
            draw.rectangle([x0 + 2, y0 + 2, x0 + tw - 3, y0 + 56], fill=(22, 24, 28))
            lbl = f"{aid} ({m.get('display_name', '')})"
            extra_s = " | hub_centered=true" if m.get("hub_centered") else ""
            sub = (
                f"size={m['size_m']} | tris={m['mesh_stats']['triangles']:,} | vox={m['voxel_count']:,} "
                f"| srgb<={m.get('max_srgb', '?')} | oop={m['mesh_stats']['out_of_palette']}{extra_s}"
            )
            draw.text((x0 + 10, y0 + 6), lbl, fill=(248, 224, 150), font=font_label)
            draw.text((x0 + 10, y0 + 31), sub, fill=(205, 215, 225), font=font_sub)

        sheet.save(AUDIT_PNG_PATH, "PNG")
        print(f"R15 interior props B audit contact sheet saved -> {AUDIT_PNG_PATH}")
    finally:
        shutil.rmtree(tmp_dir, ignore_errors=True)
    return AUDIT_PNG_PATH


def main() -> None:
    argv = sys.argv[1:]
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    parser = argparse.ArgumentParser(description="Build Windbell Hamlet Round 15 interior props (Worker B).")
    parser.add_argument("--only", nargs="*", default=None, help="Optional subset of asset IDs to rebuild.")
    parser.add_argument("--audit-render", action="store_true", help="Render 3x2 Blender 5.2.1 audit contact sheet.")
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
        build_r15_interiors_b(only_set)
    if args.audit_render or args.render_only:
        run_audit_render(args.blender_exe)


if __name__ == "__main__":
    main()
