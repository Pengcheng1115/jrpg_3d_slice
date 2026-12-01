#!/usr/bin/env python3
"""Procedural Fine Voxel Interior Furniture Builder — Worker A (Round 14).

Generates 8 interior furniture assets at unified VOXEL_SIZE_M = 0.04m using
voxel_mesh_core.py (Greedy Meshing + 4-level Cavity AO + fixed 56-color Palette v5),
writes companion .meta.json files into godot_project/assets/voxel_r11/interiors/,
and renders a 4x2 Blender 5.2.1 EEVEE 3/4 overhead audit sheet at
deliverables/round14_voxel_interiors/r14_furniture_a_audit.png.

Owned assets (all bottom y=0.0, facing +Z, single main mesh, <= 45,000 tris):
  1. int_hearth_fireplace_vox (~2.00 x 2.60 x 1.00m)
  2. int_tavern_bar_vox       (~3.40 x 1.28 x 1.20m)
  3. int_bakery_oven_vox      (~2.20 x 2.40 x 1.40m)
  4. int_display_counter_vox  (~2.60 x 1.16 x 1.00m)
  5. int_alchemy_shelf_vox    (~2.20 x 2.40 x 0.72m)
  6. int_wooden_bed_vox       (~1.40 x 1.12 x 2.12m)
  7. int_bookshelf_vox        (~2.00 x 2.40 x 0.64m)
  8. int_study_desk_vox       (~1.80 x 1.08 x 1.00m)

Usage:
    python tools/voxel_r11/build_interior_props_a.py --audit-render
    python tools/voxel_r11/build_interior_props_a.py --only int_hearth_fireplace_vox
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

from build_town_expansion_buildings import ExpansionVoxelCanvas  # noqa: E402
from build_voxel_architecture import _clamp_slice, _hash_3d, verify_srgb_cap  # noqa: E402

if TYPE_CHECKING:
    from voxel_mesh_core import PaletteV5

VOXEL_SIZE_M = 0.04
SRGB_CAP_MAX = 230
MAX_TRIS_LIMIT = 45000
PALETTE_JSON_PATH = TOOLS_DIR / "palette_v5.json"
INTERIORS_OUT_DIR = PROJECT_ROOT / "godot_project" / "assets" / "voxel_r11" / "interiors"
AUDIT_PNG_PATH = PROJECT_ROOT / "deliverables" / "round14_voxel_interiors" / "r14_furniture_a_audit.png"
DEFAULT_BLENDER_EXE = Path(r"E:\Blender\blender-5.2.1-windows-x64\blender.exe")


class InteriorCanvas(ExpansionVoxelCanvas):
    """Specialized voxel sculptor for detailed 0.04m indoor furniture & props."""

    def set_vox(self, x: int, y: int, z: int, color: str | int) -> None:
        if 0 <= x < self.w and 0 <= y < self.h and 0 <= z < self.d:
            self.grid[x, y, z] = self.c(color) if isinstance(color, str) else int(color)

    def fill_cylinder_y(
        self,
        cx: float,
        cz: float,
        y0: int,
        y1: int,
        radius: float,
        color: str | int,
    ) -> None:
        pid = self.c(color) if isinstance(color, str) else int(color)
        ay0, ay1 = _clamp_slice(y0, y1, self.h)
        ix0, ix1 = _clamp_slice(int(math.floor(cx - radius - 1)), int(math.ceil(cx + radius + 1)), self.w)
        iz0, iz1 = _clamp_slice(int(math.floor(cz - radius - 1)), int(math.ceil(cz + radius + 1)), self.d)
        r2 = radius * radius + 0.15
        for x in range(ix0, ix1):
            dx = (x + 0.5) - cx
            for z in range(iz0, iz1):
                dz = (z + 0.5) - cz
                if dx * dx + dz * dz <= r2:
                    self.grid[x, ay0:ay1, z] = pid

    def fill_barrel(
        self,
        cx: float,
        cy: float,
        cz: float,
        radius: float,
        length: int,
        *,
        axis: str = "y",
        hoop_col: str = "brass_gold",
        stave_a: str = "oak_mid",
        stave_b: str = "oak_light",
        end_col: str = "walnut_timber",
        tap_dir: str | None = None,
    ) -> None:
        """Build a slightly bulging hooped oak barrel along Y (standing) or Z/X (horizontal)."""
        half_l = length * 0.5
        ir = int(math.ceil(radius + 1.5))
        il = int(math.ceil(half_l))
        if axis == "y":
            y0 = int(round(cy))
            for dy in range(length):
                t = (dy + 0.5) / max(1, length)
                bulge = 1.0 + 0.14 * math.sin(t * math.pi)
                r_cur = radius * bulge
                is_hoop = dy in (1, 2, length - 3, length - 2)
                is_end = dy in (0, length - 1)
                for dx in range(-ir, ir + 1):
                    for dz in range(-ir, ir + 1):
                        d2 = dx * dx + dz * dz
                        if d2 <= r_cur * r_cur + 0.15:
                            if is_hoop and d2 >= (r_cur - 1.15) ** 2:
                                col = hoop_col
                            elif is_end and d2 < (r_cur - 1.0) ** 2:
                                col = end_col
                            else:
                                ang = math.atan2(dz, dx)
                                seg = int(round((ang + math.pi) * 3.0))
                                col = stave_b if (seg % 2 == 0) else stave_a
                            self.set_vox(int(round(cx)) + dx, y0 + dy, int(round(cz)) + dz, col)
            if tap_dir == "+z":
                tx, ty, tz = int(round(cx)), y0 + 2, int(round(cz + radius))
                self.fill_box(tx, ty, tz, tx + 1, ty + 2, tz + 2, hoop_col)
                self.set_vox(tx, ty - 1, tz + 1, hoop_col)
        elif axis == "z":
            z0 = int(round(cz - half_l))
            for dz in range(length):
                t = (dz + 0.5) / max(1, length)
                bulge = 1.0 + 0.14 * math.sin(t * math.pi)
                r_cur = radius * bulge
                is_hoop = dz in (1, 2, length - 3, length - 2)
                is_end = dz in (0, length - 1)
                for dx in range(-ir, ir + 1):
                    for dy in range(-ir, ir + 1):
                        d2 = dx * dx + dy * dy
                        if d2 <= r_cur * r_cur + 0.15:
                            if is_hoop and d2 >= (r_cur - 1.15) ** 2:
                                col = hoop_col
                            elif is_end and d2 < (r_cur - 1.0) ** 2:
                                col = end_col
                            else:
                                ang = math.atan2(dy, dx)
                                seg = int(round((ang + math.pi) * 3.0))
                                col = stave_b if (seg % 2 == 0) else stave_a
                            self.set_vox(int(round(cx)) + dx, int(round(cy)) + dy, z0 + dz, col)
            if tap_dir == "+z":
                tx, ty, tz = int(round(cx)), int(round(cy)) - 1, z0 + length
                self.fill_box(tx, ty, tz, tx + 1, ty + 1, tz + 2, hoop_col)
                self.set_vox(tx, ty - 1, tz + 1, hoop_col)

    def draw_tankard(self, x: int, y: int, z: int, *, body_col: str = "oak_mid", foam: bool = True) -> None:
        self.fill_box(x, y, z, x + 3, y + 3, z + 3, body_col)
        self.fill_box(x, y + 1, z, x + 3, y + 2, z + 3, "brass_gold")
        self.fill_box(x + 3, y + 1, z + 1, x + 4, y + 3, z + 2, "walnut_timber")
        if foam:
            self.fill_box(x + 1, y + 3, z + 1, x + 2, y + 4, z + 2, "plaster_cream")

    def draw_candlestick(self, x: int, y: int, z: int, *, height: int = 5) -> None:
        self.fill_box(x - 1, y, z - 1, x + 2, y + 1, z + 2, "brass_gold")
        self.set_vox(x, y + 1, z, "brass_gold")
        candle_top = y + max(3, height - 1)
        self.fill_box(x, y + 2, z, x + 1, candle_top, z + 1, "plaster_cream")
        self.set_vox(x, candle_top, z, "sunflower_yellow")
        self.set_vox(x, candle_top + 1, z, "terracotta_bright")

    def draw_potion_bottle(
        self,
        x: int,
        y: int,
        z: int,
        body_col: str,
        hi_col: str,
        *,
        tall: bool = False,
        wide: bool = False,
    ) -> None:
        if wide:
            self.fill_box(x, y, z, x + 4, y + 3, z + 3, body_col)
            self.set_vox(x + 1, y + 2, z + 2, hi_col)
            self.fill_box(x + 1, y + 3, z + 1, x + 3, y + 4, z + 2, "steel_mid")
            self.fill_box(x + 1, y + 4, z + 1, x + 3, y + 5, z + 2, "oak_light")
        elif tall:
            self.fill_box(x, y, z, x + 3, y + 5, z + 3, body_col)
            self.fill_box(x + 1, y + 2, z + 2, x + 2, y + 4, z + 3, hi_col)
            self.set_vox(x + 1, y + 5, z + 1, "steel_mid")
            self.set_vox(x + 1, y + 6, z + 1, "oak_light")
        else:
            self.fill_box(x, y, z, x + 3, y + 3, z + 3, body_col)
            self.set_vox(x + 1, y + 2, z + 2, hi_col)
            self.set_vox(x + 1, y + 3, z + 1, "steel_mid")
            self.set_vox(x + 1, y + 4, z + 1, "oak_light")

    def draw_flame_cluster(
        self,
        cx: int,
        y0: int,
        cz: int,
        half_w: int = 4,
        height: int = 8,
    ) -> None:
        for dx in range(-half_w, half_w + 1):
            for dz in range(-2, 3):
                dist = abs(dx) / max(1.0, half_w) + abs(dz) * 0.35
                if dist > 1.15:
                    continue
                h_val = int(_hash_3d(np.array([cx + dx]), np.array([y0]), np.array([cz + dz]), self.seed + 77)[0])
                col_h = max(2, int(round(height * (1.05 - dist * 0.65))) + (h_val % 3) - 1)
                for dy in range(col_h):
                    if dy <= 1 and abs(dx) <= 2:
                        col = "sunflower_yellow"
                    elif dy < col_h * 0.45 and abs(dx) <= 2:
                        col = "bakery_amber"
                    elif dy < col_h * 0.78:
                        col = "terracotta_bright"
                    else:
                        col = "crimson_ribbon"
                    self.set_vox(cx + dx, y0 + dy, cz + dz, col)


# ---------------------------------------------------------------------------
# 8 Interior Furniture Builders (VOXEL_SIZE_M = 0.04m, facing +Z, bottom y=0)
# ---------------------------------------------------------------------------

def build_int_hearth_fireplace(palette: PaletteV5) -> tuple[InteriorCanvas, dict[str, Any]]:
    w, h, d = 50, 65, 25  # 2.00m x 2.60m x 1.00m
    vc = InteriorCanvas(w, h, d, palette, seed=3101, origin_voxel=(w * 0.5, 0.0, d * 0.5))
    stone_pal = ["paver_light", "paver_mid", "sandstone_warm", "stone_cool_mid"]

    # 1. Hearth floor slab & raised front apron (y=0..3, z=2..25 -> rests firmly on y=0)
    vc.fill_stone_box(2, 0, 2, w - 2, 3, d, stone_pal, block_w=5, block_h=3, grout_prob=0.25)
    vc.fill_box(2, 2, d - 1, w - 2, 3, d, "paver_light")

    # 2. Stone fireplace surround, back wall & arched firebox (y=3..34, z=2..20)
    vc.fill_stone_box(4, 3, 2, w - 4, 34, 20, stone_pal, block_w=6, block_h=4, grout_prob=0.35)
    # Stone quoins on outer front corners
    for qy in range(4, 32, 6):
        vc.fill_box(4, qy, 17, 7, qy + 3, 21, "paver_light")
        vc.fill_box(w - 7, qy, 17, w - 4, qy + 3, 21, "paver_light")

    # Carve semicircular arched firebox cavity (x=14..36, y=3..25, z=8..21)
    cx = w // 2  # 25
    arch_spring_y = 15
    arch_r = 10.5
    for x in range(13, 37):
        for y in range(3, 28):
            in_rect = 14 <= x < 36 and y < arch_spring_y
            dist = math.hypot((x + 0.5) - cx, (y + 0.5) - arch_spring_y)
            in_arch = y >= arch_spring_y and dist <= arch_r - 0.5
            if in_rect or in_arch:
                # Carve outer recess + line charcoal inner walls
                vc.carve_box(x, y, 10, x + 1, y + 1, 21)
                vc.set_vox(x, y, 8, "roast_ink")
                vc.set_vox(x, y, 9, "slate_charcoal" if (x + y) % 3 else "umber_shadow")
            elif arch_r - 0.5 < dist <= arch_r + 2.4 and y >= arch_spring_y - 1:
                ang = math.atan2((y + 0.5) - arch_spring_y, (x + 0.5) - cx)
                seg = int(round(ang * 5.0))
                acol = "paver_light" if seg % 2 == 0 else "sandstone_warm"
                if abs(x + 0.5 - cx) <= 1.5 and y >= arch_spring_y + 9:
                    acol = "paver_light"
                vc.fill_box(x, y, 18, x + 1, y + 1, 21, acol)

    # Dark inner charcoal firebox side cheeks & back hearth floor
    vc.fill_box(13, 3, 9, 14, arch_spring_y, 20, "roast_ink")
    vc.fill_box(36, 3, 9, 37, arch_spring_y, 20, "roast_ink")
    vc.fill_box(14, 2, 9, 36, 3, 20, "slate_charcoal")

    # 3. Iron grate, ember bed, oak firewood logs & amber/red-orange flames
    # Center of flame around vx=25.0, vy=11.0, vz=17.5 -> [0.0, 0.44, 0.20]
    for gx in range(18, 33, 3):
        vc.fill_box(gx, 4, 14, gx + 1, 5, 19, "slate_charcoal")
    vc.fill_box(17, 4, 15, 33, 5, 18, "steel_dark")
    # Glowing coals underneath
    for ex in range(19, 31):
        for ez in range(14, 19):
            ecol = "crimson_ribbon" if (ex + ez) % 2 == 0 else "terracotta_dark"
            vc.set_vox(ex, 4, ez, ecol)
            if 21 <= ex <= 29 and 15 <= ez <= 18:
                vc.set_vox(ex, 5, ez, "terracotta_bright")
    # Stacked oak firewood logs
    vc.fill_box(18, 5, 14, 32, 7, 16, "walnut_timber")
    vc.fill_box(19, 6, 16, 31, 8, 18, "oak_mid")
    vc.fill_box(20, 7, 15, 30, 9, 17, "walnut_timber")
    for lx in (18, 31):
        vc.fill_box(lx, 5, 14, lx + 1, 8, 18, "roast_ink")
    # Voxel flames
    vc.draw_flame_cluster(cx, 8, 17, half_w=5, height=9)

    # 4. Left hearth firewood rack & right wrought-iron tool stand (y=3..18, resting on hearth)
    # Left firewood stack (x=4..11, z=19..24, y=3..10)
    vc.fill_box(4, 3, 19, 5, 10, 24, "slate_charcoal")
    vc.fill_box(10, 3, 19, 11, 10, 24, "slate_charcoal")
    for ly in range(4, 9, 2):
        for lx in range(5, 10, 2):
            lcol = "oak_light" if (lx + ly) % 3 else "oak_mid"
            vc.fill_box(lx, ly, 19, lx + 2, ly + 2, 24, lcol)
            vc.fill_box(lx, ly, 23, lx + 2, ly + 2, 24, "oak_light")
    # Right wrought-iron poker stand (x=40..45, z=20..24, y=3..19)
    vc.fill_box(40, 3, 20, 45, 4, 24, "slate_charcoal")
    vc.fill_box(42, 4, 21, 43, 18, 22, "steel_dark")
    vc.fill_box(40, 16, 21, 45, 17, 22, "slate_charcoal")
    vc.fill_box(40, 5, 22, 41, 17, 23, "steel_mid")
    vc.fill_box(44, 5, 22, 45, 17, 23, "steel_mid")

    # 5. Thick wooden mantelpiece + corbels + copper kettle & candlesticks (y=30..45)
    for bx0 in (6, w - 11):
        vc.fill_box(bx0, 30, 19, bx0 + 5, 34, 22, "walnut_timber")
        vc.fill_box(bx0 + 1, 32, 20, bx0 + 4, 34, 23, "oak_mid")
    vc.fill_box(2, 34, 2, w - 2, 37, 23, "walnut_timber")
    vc.fill_box(2, 36, 2, w - 2, 37, 23, "oak_mid")
    vc.fill_box(3, 36, 22, w - 3, 37, 23, "oak_light")

    # Copper kettle on mantel left (x=11..18, z=16..21, y=37..44)
    vc.fill_cylinder_y(14.5, 18.5, 37, 41, 2.7, "chestnut_bright")
    vc.fill_cylinder_y(14.5, 18.5, 41, 42, 1.8, "brass_gold")
    vc.set_vox(14, 42, 18, "brass_gold")
    vc.fill_box(17, 39, 18, 19, 41, 19, "brass_gold")  # spout
    vc.fill_box(12, 41, 18, 13, 44, 19, "slate_charcoal")
    vc.fill_box(16, 41, 18, 17, 44, 19, "slate_charcoal")
    vc.fill_box(12, 43, 18, 17, 44, 19, "walnut_timber")  # kettle bail handle

    # Twin brass candlesticks on mantel right (x=34 & x=41, z=18)
    vc.draw_candlestick(34, 37, 19, height=6)
    vc.draw_candlestick(41, 37, 19, height=5)
    # Ceramic pitcher center-left (x=21..24)
    vc.fill_box(22, 37, 18, 25, 41, 21, "plaster_cream")
    vc.fill_box(22, 39, 18, 25, 40, 21, "slime_teal")

    # 6. Tapered stone chimney breast & cap (y=37..65)
    for y in range(37, 56):
        t = (y - 37) / 18.0
        inset_x = int(round(6 + t * 9))
        max_z = int(round(19 - t * 6))
        vc.fill_stone_box(inset_x, y, 2, w - inset_x, y + 1, max_z, stone_pal, block_w=5, block_h=4, grout_prob=0.0)
    vc.fill_stone_box(15, 56, 2, w - 15, 62, 13, stone_pal, block_w=5, block_h=3, grout_prob=0.15)
    # Decorative brass windbell crest plaque centered on lower chimney breast (y=41..47)
    vc.fill_box(22, 41, 16, 28, 47, 19, "walnut_timber")
    vc.fill_box(23, 42, 18, 27, 46, 19, "brass_gold")
    vc.set_vox(25, 43, 19, "wind_cyan_bright")
    # Chimney crown cap (y=62..65)
    vc.fill_box(13, 62, 1, w - 13, 64, 14, "paver_mid")
    vc.fill_box(14, 64, 2, w - 14, 65, 13, "paver_light")

    fire_local = vc.to_meters(25.0, 11.0, 17.5)
    colliders = [
        vc.box_to_collider("hearth_apron", 2, 0, 2, w - 2, 3, d, "solid"),
        vc.box_to_collider("fireplace_body", 4, 0, 2, w - 4, 65, 21, "solid"),
    ]
    return vc, {
        "display_name": "暖石壁炉与柴火",
        "facing": "+Z",
        "fire_local_pos": fire_local,
        "hub_local_pos": None,
        "chimney_top_pos": vc.to_meters(25.0, 65.0, 7.5),
        "collider_boxes": colliders,
    }


def build_int_tavern_bar(palette: PaletteV5) -> tuple[InteriorCanvas, dict[str, Any]]:
    w, h, d = 85, 32, 30  # 3.40m x 1.28m x 1.20m
    vc = InteriorCanvas(w, h, d, palette, seed=3102, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # 1. Back low liquor shelf / bottle rack (z=0..8, x=24..83, y=0..32)
    vc.fill_box(24, 0, 1, 83, 14, 8, "walnut_timber")
    vc.fill_box(25, 2, 7, 82, 12, 8, "oak_mid")
    for px in range(38, 82, 14):
        vc.fill_box(px, 2, 7, px + 2, 13, 8, "walnut_timber")
    vc.fill_box(23, 13, 0, 84, 15, 9, "oak_light")  # lower rack ledge
    # Open upper bottle rack back & shelves (y=15..32)
    for x in range(24, 83):
        bcol = "walnut_timber" if x % 4 == 0 else "oak_mid"
        vc.fill_box(x, 15, 1, x + 1, 31, 3, bcol)
    for rx in (24, 52, 81):
        vc.fill_box(rx, 15, 1, rx + 2, 31, 8, "walnut_timber")
    vc.fill_box(24, 22, 2, 83, 24, 8, "oak_mid")
    vc.fill_box(23, 30, 1, 84, 32, 9, "walnut_timber")

    # Bottle collection on both back rack tiers
    bot_cols = [
        ("morris_coat_green", "meadow_light"),
        ("slime_teal", "wind_cyan_bright"),
        ("crimson_ribbon", "flower_pink"),
        ("royal_navy", "sky_dress_blue"),
        ("bakery_amber", "sunflower_yellow"),
        ("terracotta_bright", "bakery_amber"),
    ]
    for tier_y in (15, 24):
        idx = tier_y
        for bx in range(27, 80, 4):
            if 51 <= bx <= 54:
                continue
            bcol, hcol = bot_cols[idx % len(bot_cols)]
            tall = (idx % 2) == 0
            vc.draw_potion_bottle(bx, tier_y, 4, bcol, hcol, tall=tall)
            if idx % 3 == 0:
                vc.set_vox(bx + 1, tier_y + 2, 6, "plaster_cream")  # bottle label
            idx += 1

    # 2. L-shaped dark oak bar counter:
    #    Main front counter: x=2..72, z=17..28, y=0..22
    #    Left L-wing return: x=2..18, z=2..28, y=0..22
    vc.fill_box(2, 0, 17, 72, 22, 28, "walnut_timber")
    vc.fill_box(2, 0, 2, 18, 22, 28, "walnut_timber")
    # Dark espresso base plinth
    vc.fill_box(2, 0, 17, 72, 3, 28, "deep_espresso")
    vc.fill_box(2, 0, 2, 18, 3, 28, "deep_espresso")

    # Recessed front wood paneling + brass studs on +Z facade (z=27..28)
    bay_w = 13
    for bx in range(4, 68, bay_w):
        vc.fill_box(bx + 2, 5, 27, bx + bay_w - 2, 19, 28, "oak_mid")
        vc.fill_box(bx + 3, 6, 26, bx + bay_w - 3, 18, 27, "oak_light")
        vc.set_vox(bx, 20, 28, "brass_gold")
    # Left end paneling (-X face)
    for bz in range(5, 25, 10):
        vc.fill_box(2, 5, bz + 1, 3, 19, bz + 8, "oak_mid")

    # Brass footrail along front of main counter (y=2, z=29..30)
    vc.fill_box(4, 2, 29, 71, 3, 30, "brass_gold")
    for fx in range(6, 72, 13):
        vc.fill_box(fx, 1, 28, fx + 1, 3, 30, "slate_charcoal")

    # Overhanging dark/mid oak slab countertop (y=22..25)
    vc.fill_box(1, 22, 16, 73, 25, 29, "walnut_timber")
    vc.fill_box(1, 22, 1, 19, 25, 29, "walnut_timber")
    vc.fill_box(2, 24, 17, 72, 25, 28, "oak_mid")
    vc.fill_box(2, 24, 2, 18, 25, 28, "oak_mid")
    vc.fill_box(1, 23, 28, 73, 25, 29, "oak_light")

    # 3. Copper-hooped oak barrels:
    #    (a) Horizontal keg on wooden cradle atop left L-wing (x=4..16, z=4..14, y=25..32)
    vc.fill_box(6, 25, 5, 14, 26, 13, "walnut_timber")
    vc.fill_barrel(10.0, 28.5, 9.0, 3.2, 9, axis="z", hoop_col="brass_gold", tap_dir="+z")
    #    (b) Standing copper-hooped barrel on low stand right beside the counter end (x=73..84, z=18..28, y=0..22)
    vc.fill_box(74, 0, 19, 82, 3, 27, "deep_espresso")
    vc.fill_barrel(78.0, 3.0, 23.0, 4.4, 18, axis="y", hoop_col="brass_gold", tap_dir="+z")

    # 4. Countertop pottery pitchers, foamy beer tankards & serving board (y=25..31)
    for tx, tz, col in ((24, 22, "oak_mid"), (30, 20, "terracotta_mid"), (47, 23, "oak_mid"), (63, 21, "terracotta_bright")):
        vc.draw_tankard(tx, 25, tz, body_col=col, foam=True)
    # Terracotta ale pitcher
    vc.fill_cylinder_y(39.5, 22.5, 25, 30, 2.1, "terracotta_mid")
    vc.fill_cylinder_y(39.5, 22.5, 30, 31, 1.4, "terracotta_bright")
    vc.fill_box(41, 26, 22, 43, 29, 23, "terracotta_dark")  # pitcher handle
    # Cheese & bread board
    vc.fill_box(53, 25, 19, 60, 26, 25, "oak_light")
    vc.fill_box(54, 26, 20, 58, 28, 24, "sunflower_yellow")
    vc.fill_box(58, 26, 21, 60, 28, 24, "bakery_amber")

    colliders = [
        vc.box_to_collider("bar_front_counter", 1, 0, 16, 73, 25, 29, "solid"),
        vc.box_to_collider("bar_right_barrel", 73, 0, 18, 83, 21, 28, "solid"),
        vc.box_to_collider("bar_left_wing", 1, 0, 1, 19, 25, 29, "solid"),
        vc.box_to_collider("bar_back_rack", 23, 0, 0, 84, 32, 9, "solid"),
    ]
    return vc, {
        "display_name": "老酒馆橡木吧台与酒桶瓶架",
        "facing": "+Z",
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


def build_int_bakery_oven(palette: PaletteV5) -> tuple[InteriorCanvas, dict[str, Any]]:
    w, h, d = 55, 60, 35  # 2.20m x 2.40m x 1.40m
    vc = InteriorCanvas(w, h, d, palette, seed=3103, origin_voxel=(w * 0.5, 0.0, d * 0.5))
    stone_pal = ["sandstone_warm", "paver_mid", "paver_light", "stone_cool_mid"]
    cx = w // 2  # 27

    # 1. Warm sandstone base plinth & firewood alcove (y=0..18, x=5..50, z=2..28)
    vc.fill_stone_box(5, 0, 2, w - 5, 18, 28, stone_pal, block_w=6, block_h=4, grout_prob=0.35)
    # Recessed lower arched firewood compartment (x=14..41, y=2..14, z=17..28)
    for x in range(14, 41):
        for y in range(2, 14):
            if y < 9 or math.hypot((x + 0.5) - 27.5, (y + 0.5) - 9.0) <= 13.5:
                vc.carve_box(x, y, 18, x + 1, y + 1, 29)
                vc.set_vox(x, y, 17, "umber_shadow")
    # Stacked split oak logs inside lower niche
    for ly in range(2, 10, 2):
        for lx in range(16, 39, 3):
            if math.hypot(lx + 1.5 - 27.5, ly + 1 - 9.0) <= 11.5:
                lcol = "oak_light" if (lx + ly) % 2 == 0 else "oak_mid"
                vc.fill_box(lx, ly, 19, lx + 2, ly + 2, 27, lcol)
                vc.fill_box(lx, ly, 26, lx + 2, ly + 2, 27, "oak_light")

    # 2. Protruding brick/stone hearth shelf in front (y=16..20, x=11..44, z=26..35)
    vc.fill_stone_box(11, 16, 26, 44, 19, d, ["terracotta_mid", "terracotta_dark", "sandstone_warm"], block_w=4, block_h=2, grout_prob=0.2)
    vc.fill_box(11, 19, 26, 44, 20, d, "sandstone_warm")
    vc.fill_box(13, 19, 28, 42, 20, d - 1, "terracotta_dark")

    # 3. Warm sandstone arched/domed kiln body (y=20..47, x=6..49, z=2..29)
    for y in range(20, 47):
        t = (y - 20) / 26.0
        # Dome curves smoothly inward above y=27
        dome_t = max(0.0, (y - 26) / 20.0)
        rx = 21.5 * math.sqrt(max(0.04, 1.0 - 0.72 * dome_t * dome_t))
        rz = 13.5 * math.sqrt(max(0.04, 1.0 - 0.65 * dome_t * dome_t))
        zc = 15.5
        for x in range(5, w - 5):
            for z in range(2, 30):
                dx = ((x + 0.5) - 27.5) / rx
                dz = ((z + 0.5) - zc) / rz
                if dx * dx + dz * dz <= 1.04:
                    hval = int(_hash_3d(np.array([x // 4]), np.array([y // 3]), np.array([z // 4]), vc.seed)[0])
                    col = stone_pal[hval % len(stone_pal)]
                    if (y % 4 == 0) and (hval % 5 == 0):
                        col = "stone_grout_dark"
                    vc.set_vox(x, y, z, col)

    # 4. Semicircular oven mouth opening + brick voussoirs + glowing embers inside
    # Mouth opening centered at x=27.5, y=20..30, facing +Z at z=27..29
    mouth_cy = 21
    mouth_r = 7.5
    for x in range(17, 38):
        for y in range(20, 32):
            dist = math.hypot((x + 0.5) - 27.5, (y + 0.5) - mouth_cy)
            if dist <= mouth_r - 0.5:
                vc.carve_box(x, y, 16, x + 1, y + 1, 31)
                vc.set_vox(x, y, 15, "roast_ink")
                vc.set_vox(x, y, 16, "slate_charcoal")
            elif mouth_r - 0.5 < dist <= mouth_r + 2.2:
                ang = math.atan2((y + 0.5) - mouth_cy, (x + 0.5) - 27.5)
                seg = int(round(ang * 5.0))
                bcol = "terracotta_bright" if seg % 2 == 0 else "paver_light"
                if y >= 27 and abs(x - 27) <= 2:
                    bcol = "roast_ink"  # subtle baking soot smudge at top of mouth
                vc.fill_box(x, y, 27, x + 1, y + 1, 30, bcol)

    # Glowing charcoal fire inside oven mouth (fire_local_pos ~ [0.0, 0.84, 0.48])
    vc.fill_box(20, 19, 17, 35, 20, 29, "slate_charcoal")
    for fx in range(21, 34):
        for fz in range(19, 28):
            fcol = "crimson_ribbon" if (fx + fz) % 2 == 0 else "terracotta_bright"
            vc.set_vox(fx, 20, fz, fcol)
            if 24 <= fx <= 31 and 22 <= fz <= 27:
                vc.set_vox(fx, 21, fz, "bakery_amber")
    vc.draw_flame_cluster(cx, 21, 25, half_w=3, height=5)

    # 5. Stone chimney stack rising from rear crown (y=42..60, x=21..34, z=5..16)
    vc.fill_stone_box(21, 42, 5, 34, 57, 16, stone_pal, block_w=4, block_h=3, grout_prob=0.3)
    vc.fill_box(20, 56, 4, 35, 58, 17, "terracotta_dark")
    vc.fill_box(19, 58, 3, 36, 60, 18, "paver_light")

    # 6. Tray of freshly baked golden honey loaves on the protruding shelf (y=20..24, z=29..35)
    vc.fill_box(19, 20, 29, 36, 21, 35, "walnut_timber")
    vc.fill_box(20, 20, 30, 35, 21, 34, "oak_light")
    for lx in (21, 26, 31):
        vc.fill_box(lx, 21, 30, lx + 4, 23, 34, "bakery_amber")
        vc.fill_box(lx + 1, 23, 31, lx + 3, 24, 33, "blonde_gold")
        vc.set_vox(lx + 2, 23, 32, "chestnut_bright")

    # 7. Long-handled wooden bread peel leaning against the right side (x=47..55)
    # Flat peel paddle resting squarely on floor y=0..10 with clean separation from dome wall
    vc.fill_box(50, 0, 20, 54, 10, 26, "oak_light")
    vc.fill_box(49, 0, 21, 50, 9, 25, "oak_mid")
    vc.fill_box(51, 1, 20, 53, 8, 21, "bakery_amber")  # toasted paddle surface
    vc.draw_line_3d((51.5, 9.0, 23.0), (47.0, 48.0, 19.0), 0.72, "walnut_timber")
    vc.fill_box(46, 47, 18, 48, 49, 20, "oak_light")  # handle knob

    fire_local = vc.to_meters(27.5, 21.0, 29.5)
    colliders = [
        vc.box_to_collider("bakery_oven_body", 5, 0, 2, w - 5, 60, 29, "solid"),
        vc.box_to_collider("bakery_oven_shelf", 11, 0, 26, 44, 20, d, "solid"),
    ]
    return vc, {
        "display_name": "石砌拱顶面包烤炉",
        "facing": "+Z",
        "fire_local_pos": fire_local,
        "hub_local_pos": None,
        "chimney_top_pos": vc.to_meters(27.5, 60.0, 10.5),
        "collider_boxes": colliders,
    }


def build_int_display_counter(palette: PaletteV5) -> tuple[InteriorCanvas, dict[str, Any]]:
    w, h, d = 65, 29, 25  # 2.60m x 1.16m x 1.00m
    vc = InteriorCanvas(w, h, d, palette, seed=3104, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # 1. Warm wooden counter base (y=0..19, x=2..63, z=3..22)
    vc.fill_box(2, 0, 3, w - 2, 18, 22, "walnut_timber")
    vc.fill_box(2, 0, 3, w - 2, 2, 22, "deep_espresso")
    # Front decorative recessed panels (+Z face)
    for bx in range(4, 54, 14):
        vc.fill_box(bx + 1, 4, 21, bx + 12, 16, 22, "oak_mid")
        vc.fill_box(bx + 2, 5, 20, bx + 11, 15, 21, "oak_light")
    # Shopkeeper back drawers (-Z face)
    for dx in range(6, 56, 16):
        vc.fill_box(dx, 9, 3, dx + 13, 15, 4, "oak_mid")
        vc.fill_box(dx + 5, 11, 2, dx + 8, 13, 3, "brass_gold")
    # Overhanging warm oak slab (y=17..19)
    vc.fill_box(1, 17, 2, w - 1, 19, 23, "oak_light")
    vc.fill_box(2, 17, 22, w - 2, 18, 23, "oak_mid")

    # 2. Multi-tiered display rack + cyan-silver framed glass dome/case (x=3..46, y=19..29, z=5..21)
    # Interior stepped wooden shelves (stay open at front so breads are 100% readable)
    vc.fill_box(5, 19, 12, 44, 20, 20, "oak_mid")   # lower deck
    vc.fill_box(5, 19, 6, 44, 23, 12, "walnut_timber")
    vc.fill_box(5, 23, 6, 44, 24, 13, "oak_light")   # upper deck

    # Baguettes in woven basket (upper left: x=7..20, y=24..28, z=7..12)
    vc.fill_box(7, 24, 7, 20, 26, 12, "dirt_road_warm")
    for bgx in range(8, 19, 3):
        vc.draw_line_3d((bgx, 25, 11), (bgx + 2, 27, 7), 0.72, "bakery_amber")
        vc.set_vox(bgx + 1, 27, 9, "chestnut_bright")

    # Round crusty boules & braided loaves (upper right: x=23..42, y=24..27, z=7..12)
    for bx in (25, 32, 38):
        vc.fill_box(bx, 24, 7, bx + 5, 26, 12, "bakery_amber")
        vc.fill_box(bx + 1, 26, 8, bx + 4, 27, 11, "blonde_gold")
        vc.set_vox(bx + 2, 26, 9, "chestnut_bright")

    # Honey pies & berry tarts on lower deck (y=20..22, z=14..19)
    for px, fill_col in ((8, "sunflower_yellow"), (17, "crimson_ribbon"), (26, "sunflower_yellow"), (35, "flower_pink")):
        vc.fill_cylinder_y(px + 2.5, 16.5, 20, 22, 2.7, "bakery_amber")
        vc.fill_cylinder_y(px + 2.5, 16.5, 21, 22, 1.8, fill_col)
        # Small wooden price-tag sign in front of each pie!
        vc.fill_box(px + 1, 20, 20, px + 4, 22, 21, "plaster_cream")
        vc.set_vox(px + 2, 21, 20, "roast_ink")

    # Cyan-silver glass vitrine frame & crystal-clear showcase canopy
    # (Open front-top viewing bays so baguettes, boules, honey pies & price tags shine clearly inside!)
    for vx in (3, 23, 44):
        vc.fill_box(vx, 19, 19, vx + 2, 26, 21, "walnut_timber")
        vc.fill_box(vx, 19, 5, vx + 2, 29, 7, "walnut_timber")
        # Slanted walnut-and-brass upper rafters connecting back to front posts
        vc.draw_line_3d((vx + 0.5, 28.0, 6.5), (vx + 0.5, 25.5, 19.5), 0.65, "walnut_timber")
    # Back cyan-silver glass wall (z=5..6) & upper rear glass canopy strip (z=6..10, y=27..28)
    vc.fill_box(5, 24, 5, 44, 29, 6, "slime_teal")
    vc.fill_box(8, 25, 5, 41, 28, 6, "wind_cyan_bright")
    for x in range(5, 45):
        for z in range(6, 10):
            col = "silver_steel_hi" if (x + z) % 7 == 0 else "wind_cyan_bright"
            vc.set_vox(x, 28, z, col)
    # Thin front glass top brow (z=18..20, y=26..27) + bottom glass lip (z=20, y=19..21)
    vc.fill_box(5, 26, 18, 44, 27, 20, "wind_cyan_bright")
    vc.fill_box(8, 26, 19, 20, 27, 20, "silver_steel_hi")
    vc.fill_box(27, 26, 19, 39, 27, 20, "silver_steel_hi")
    vc.fill_box(5, 19, 20, 44, 21, 21, "slime_teal")
    vc.fill_box(8, 20, 20, 20, 21, 21, "silver_steel_hi")
    vc.fill_box(28, 20, 20, 40, 21, 21, "wind_cyan_bright")
    # Glass side panels (left x=4, right x=45) with diagonal specular reflection stripe
    for sx in (4, 45):
        vc.fill_box(sx, 20, 7, sx + 1, 26, 19, "slime_teal")
        vc.fill_box(sx, 21, 8, sx + 1, 25, 18, "wind_cyan_bright")
        vc.draw_line_3d((sx, 21, 18), (sx, 26, 9), 0.55, "silver_steel_hi")

    # 3. Open right counter top: stacked jam & honey jars + angled wooden menu easel (x=48..62, y=19..28)
    vc.fill_box(48, 19, 6, 62, 21, 14, "oak_mid")  # stepped wooden stand
    jars = [
        (50, 21, 8, "flower_pink", "crimson_ribbon"),
        (55, 21, 8, "bakery_amber", "sunflower_yellow"),
        (59, 21, 8, "meadow_mid", "meadow_light"),
        (50, 19, 16, "terracotta_bright", "bakery_amber"),
        (55, 19, 16, "bakery_amber", "sunflower_yellow"),
    ]
    for jx, jy, jz, jcol, jcap in jars:
        vc.fill_box(jx, jy, jz, jx + 3, jy + 4, jz + 3, jcol)
        vc.set_vox(jx + 1, jy + 2, jz + 2, jcap)
        vc.fill_box(jx, jy + 4, jz, jx + 3, jy + 5, jz + 3, "plaster_cream")  # cloth lid
        vc.set_vox(jx + 1, jy + 3, jz + 2, "crimson_ribbon")
    # Small wooden tabletop menu / price-tag easel (x=59..63, z=16..20)
    vc.fill_box(60, 19, 16, 61, 24, 17, "walnut_timber")
    vc.fill_box(62, 19, 16, 63, 24, 17, "walnut_timber")
    vc.fill_box(59, 20, 18, 64, 24, 19, "oak_light")
    vc.fill_box(60, 21, 19, 63, 23, 20, "slate_charcoal")
    vc.fill_box(60, 22, 19, 62, 23, 20, "plaster_cream")

    colliders = [
        vc.box_to_collider("display_counter_base", 1, 0, 2, w - 1, 19, 23, "solid"),
        vc.box_to_collider("display_glass_case", 3, 19, 5, 46, 29, 21, "solid"),
    ]
    return vc, {
        "display_name": "蜂蜜面包陈列柜台",
        "facing": "+Z",
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


def build_int_alchemy_shelf(palette: PaletteV5) -> tuple[InteriorCanvas, dict[str, Any]]:
    w, h, d = 55, 60, 18  # 2.20m x 2.40m x 0.72m
    vc = InteriorCanvas(w, h, d, palette, seed=3105, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # 1. Deep walnut cabinet frame, lower drawers & cornice (y=0..60, x=2..53, z=1..16)
    vc.fill_box(2, 0, 2, w - 2, 3, 16, "deep_espresso")  # plinth
    vc.fill_box(3, 2, 2, w - 3, 13, 15, "walnut_timber")  # lower drawer cabinet
    for dx in range(6, 46, 15):
        vc.fill_box(dx, 4, 14, dx + 13, 11, 16, "oak_mid")
        vc.fill_box(dx + 5, 7, 15, dx + 8, 8, 16, "brass_gold")
    # Back plank wall & side uprights (warm walnut/oak contrast so shelf items pop)
    for x in range(3, w - 3):
        bcol = "walnut_timber" if x % 4 == 0 else "oak_mid"
        vc.fill_box(x, 13, 1, x + 1, 56, 3, bcol)
    vc.fill_box(2, 3, 2, 5, 57, 16, "walnut_timber")
    vc.fill_box(w - 5, 3, 2, w - 2, 57, 16, "walnut_timber")
    # 4 horizontal walnut shelves
    shelf_ys = (13, 25, 36, 47)
    for sy in shelf_ys:
        vc.fill_box(4, sy, 2, w - 4, sy + 2, 15, "walnut_timber")
        vc.fill_box(4, sy + 1, 14, w - 4, sy + 2, 16, "oak_mid")
    # Crown cornice at top (y=56..60)
    vc.fill_box(1, 56, 1, w - 1, 59, 17, "walnut_timber")
    vc.fill_box(2, 58, 1, w - 2, 60, 17, "oak_mid")
    vc.fill_box(25, 56, 16, 30, 60, 18, "brass_gold")  # alchemical crest

    # 2. Tier 1 (y=15..24): Stone mortar & pestle + ceramic jars + herb packets
    # Stone mortar (cx=12, cz=9)
    vc.fill_cylinder_y(12.0, 9.5, 15, 19, 3.0, "wolf_fur_light")
    vc.fill_cylinder_y(12.0, 9.5, 18, 20, 2.0, "meadow_light")  # crushed herb inside
    vc.draw_line_3d((12.0, 19.0, 9.5), (15.0, 23.0, 10.5), 0.65, "oak_light")  # pestle
    # Herb parchment packets (x=19..28)
    vc.fill_box(19, 15, 6, 27, 18, 13, "ivory_bone")
    vc.fill_box(20, 18, 7, 26, 21, 12, "plaster_cream")
    vc.fill_box(22, 16, 12, 24, 21, 13, "crimson_ribbon")
    # Terracotta apothecary jars (x=32..48)
    for jx, jh, jcol in ((32, 7, "terracotta_bright"), (39, 8, "terracotta_mid"), (45, 6, "plaster_cream")):
        vc.fill_box(jx, 15, 6, jx + 5, 15 + jh, 12, jcol)
        vc.fill_box(jx + 1, 15 + jh, 7, jx + 4, 16 + jh, 11, "walnut_timber")
        vc.fill_box(jx + 1, 17, 11, jx + 4, 19, 12, "ivory_bone")

    # 3. Tier 2 (y=27..35): Colorful Red / Blue / Green / Gold Potion Bottles
    potions = [
        (7, "crimson_ribbon", "flower_pink", True, False),
        (12, "crimson_ribbon", "flower_pink", False, True),
        (18, "sky_dress_blue", "wind_cyan_bright", True, False),
        (23, "royal_navy", "sky_dress_blue", False, False),
        (28, "meadow_light", "sunflower_yellow", False, True),
        (34, "slime_teal", "wind_cyan_bright", True, False),
        (39, "sunflower_yellow", "blonde_gold", False, True),
        (45, "bakery_amber", "sunflower_yellow", True, False),
    ]
    for px, pcol, phigh, tall, wide in potions:
        vc.draw_potion_bottle(px, 27, 8, pcol, phigh, tall=tall, wide=wide)

    # 4. Tier 3 (y=38..46): Emerald herb bundles, ceramic jugs & brass balance scale
    # Lush herb bundles left (x=7..22)
    for hx, col_a, col_b in ((8, "meadow_light", "meadow_mid"), (14, "leaf_forest", "meadow_mid"), (19, "pine_deep", "leaf_forest")):
        vc.fill_box(hx, 38, 6, hx + 4, 42, 13, col_a)
        vc.fill_box(hx + 1, 41, 7, hx + 3, 44, 12, col_b)
        vc.fill_box(hx, 39, 9, hx + 4, 40, 13, "oak_light")  # twine tie
    # Brass balance scale center (x=26..37, y=38..46)
    vc.fill_box(29, 38, 8, 34, 39, 11, "brass_gold")
    vc.fill_box(31, 39, 9, 32, 45, 10, "brass_gold")
    vc.fill_box(26, 44, 9, 37, 45, 10, "brass_gold")
    vc.fill_box(26, 40, 8, 28, 41, 11, "sunflower_yellow")
    vc.fill_box(35, 40, 8, 37, 41, 11, "sunflower_yellow")
    # Glazed ceramic flasks right (x=40..49)
    vc.fill_box(40, 38, 7, 44, 45, 12, "plaster_cream")
    vc.fill_box(40, 41, 7, 44, 43, 12, "royal_navy")
    vc.fill_box(45, 38, 8, 49, 44, 12, "slime_teal")

    # 5. Tier 4 (y=49..56): Carboys, grimoires & hanging dried herbs/flowers!
    vc.draw_potion_bottle(7, 49, 7, "wind_cyan_bright", "silver_steel_hi", wide=True)
    vc.draw_potion_bottle(13, 49, 7, "slime_teal", "wind_cyan_bright", tall=True)
    # Grimoires (x=19..29)
    vc.fill_box(19, 49, 5, 22, 55, 13, "royal_navy")
    vc.fill_box(22, 49, 5, 25, 56, 13, "terracotta_dark")
    vc.fill_box(25, 49, 5, 28, 54, 13, "morris_coat_green")
    # Hanging dried herb & flower bundles dangling visibly under front cornice (x=31..49, y=49..56)
    for bx, fcol, bcol in (
        (32, "meadow_mid", "flower_pink"),
        (37, "leaf_forest", "sunflower_yellow"),
        (42, "meadow_light", "flower_pink"),
        (47, "baron_olive_armor", "bakery_amber"),
    ):
        vc.fill_box(bx, 54, 13, bx + 2, 56, 15, "oak_light")
        vc.fill_box(bx - 1, 51, 12, bx + 3, 55, 16, fcol)
        vc.fill_box(bx, 49, 13, bx + 2, 52, 15, bcol)

    colliders = [vc.box_to_collider("alchemy_shelf_body", 2, 0, 1, w - 2, 60, 17, "solid")]
    return vc, {
        "display_name": "魔药与药草高架柜",
        "facing": "+Z",
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


def build_int_wooden_bed(palette: PaletteV5) -> tuple[InteriorCanvas, dict[str, Any]]:
    w, h, d = 35, 28, 53  # 1.40m x 1.12m x 2.12m
    vc = InteriorCanvas(w, h, d, palette, seed=3106, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # 1. Carved European wooden bedframe (headboard at -Z, footboard at +Z)
    # Four corner bedposts resting cleanly on y=0
    for px0, px1 in ((2, 5), (w - 5, w - 2)):
        # Tall headboard posts (z=1..5, y=0..26) + finials to y=28
        vc.fill_box(px0, 0, 1, px1, 26, 5, "walnut_timber")
        vc.fill_box(px0 + 1, 2, 2, px1 - 1, 25, 4, "oak_mid")
        vc.fill_box(px0, 26, 2, px1, 27, 4, "oak_light")
        vc.set_vox(px0 + 1, 27, 2, "brass_gold")
        vc.set_vox(px0 + 1, 27, 3, "brass_gold")
        # Footboard posts (z=48..52, y=0..18) + finials to y=20
        vc.fill_box(px0, 0, d - 5, px1, 18, d - 1, "walnut_timber")
        vc.fill_box(px0 + 1, 2, d - 4, px1 - 1, 17, d - 2, "oak_mid")
        vc.fill_box(px0, 18, d - 4, px1, 19, d - 2, "oak_light")
        vc.set_vox(px0 + 1, 19, d - 4, "brass_gold")
        vc.set_vox(px0 + 1, 19, d - 3, "brass_gold")

    # Carved arched headboard panel (x=5..30, z=2..4, y=8..25)
    vc.fill_box(5, 8, 2, w - 5, 22, 4, "walnut_timber")
    vc.fill_box(7, 10, 3, w - 7, 20, 5, "oak_mid")
    vc.fill_box(9, 22, 2, w - 9, 24, 4, "walnut_timber")
    vc.fill_box(13, 24, 2, w - 13, 25, 4, "oak_light")
    vc.fill_box(15, 14, 4, 20, 17, 5, "oak_light")
    vc.set_vox(17, 15, 4, "brass_gold")

    # Carved footboard panel (x=5..30, z=49..51, y=5..16)
    vc.fill_box(5, 5, d - 4, w - 5, 16, d - 2, "walnut_timber")
    vc.fill_box(7, 7, d - 3, w - 7, 14, d - 1, "oak_mid")
    vc.fill_box(6, 15, d - 4, w - 6, 16, d - 2, "oak_light")

    # Side bedrails & deck (y=6..10, leaving airy under-bed clearance y=0..6)
    vc.fill_box(3, 6, 4, 5, 10, d - 4, "walnut_timber")
    vc.fill_box(w - 5, 6, 4, w - 3, 10, d - 4, "walnut_timber")
    vc.fill_box(5, 8, 4, w - 5, 10, d - 4, "oak_mid")

    # 2. Light linen mattress & rounded plump pillows (y=10..17)
    vc.fill_box(5, 10, 5, w - 5, 14, d - 5, "plaster_cream")
    vc.fill_box(5, 10, 5, w - 5, 11, d - 5, "bone_shadow")
    vc.fill_box(6, 13, 6, w - 6, 14, d - 6, "ivory_bone")
    # Two pillows at headboard (z=6..14, y=14..17)
    for px0, px1 in ((6, 16), (19, 29)):
        vc.fill_box(px0, 14, 6, px1, 16, 14, "plaster_cream")
        vc.fill_box(px0 + 1, 16, 7, px1 - 1, 17, 13, "plaster_warm")

    # 3. Folded warm ochre-red & amber plaid quilt (z=16..48, y=12..16)
    # Crisp folded-back linen top cuff (z=16..20)
    vc.fill_box(5, 14, 16, w - 5, 16, 20, "plaster_cream")
    vc.fill_box(5, 12, 16, 6, 15, 20, "ivory_bone")
    vc.fill_box(w - 6, 12, 16, w - 5, 15, 20, "ivory_bone")
    # Plaid blanket across lower mattress & draped over sides
    for x in range(4, w - 4):
        for z in range(20, d - 4):
            y_top = 16 if (5 <= x < w - 5) else 14
            y_bot = 14 if (5 <= x < w - 5) else 11
            is_stripe_x = (x % 6) in (0, 1)
            is_stripe_z = (z % 6) in (0, 1)
            if is_stripe_x and is_stripe_z:
                col = "blonde_gold"
            elif is_stripe_x or is_stripe_z:
                col = "bakery_amber"
            elif ((x // 6) + (z // 6)) % 2 == 0:
                col = "terracotta_mid"
            else:
                col = "auburn_mia"
            vc.fill_box(x, y_bot, z, x + 1, y_top, z + 1, col)
    # Soft folded throw bolster near foot of bed (z=41..46, y=16..17)
    vc.fill_box(6, 16, 41, w - 6, 17, 46, "terracotta_dark")
    vc.fill_box(7, 16, 42, w - 7, 17, 45, "crimson_ribbon")

    colliders = [vc.box_to_collider("wooden_bed_body", 2, 0, 1, w - 2, 20, d - 1, "solid")]
    return vc, {
        "display_name": "欧式木框暖被单人床",
        "facing": "+Z",
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


def build_int_bookshelf(palette: PaletteV5) -> tuple[InteriorCanvas, dict[str, Any]]:
    w, h, d = 50, 60, 16  # 2.00m x 2.40m x 0.64m
    vc = InteriorCanvas(w, h, d, palette, seed=3107, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # 1. Rich mahogany cabinet frame & crown cornice (y=0..60, x=1..49, z=1..15)
    vc.fill_box(2, 0, 2, w - 2, 5, 15, "chestnut_dark")   # plinth resting cleanly at y=0
    vc.fill_box(2, 4, 2, w - 2, 5, 15, "chestnut_mid")
    # Back plank panel
    for x in range(3, w - 3):
        bcol = "umber_shadow" if x % 5 == 0 else "chestnut_dark"
        vc.fill_box(x, 5, 1, x + 1, 55, 3, bcol)
    # Side cheeks
    vc.fill_box(2, 5, 2, 5, 56, 14, "chestnut_dark")
    vc.fill_box(w - 5, 5, 2, w - 2, 56, 14, "chestnut_dark")
    vc.fill_box(3, 7, 13, 4, 54, 14, "chestnut_mid")
    vc.fill_box(w - 4, 7, 13, w - 3, 54, 14, "chestnut_mid")
    # 4 sturdy shelves (creating 4 bays: y=6..17, 19..30, 32..43, 45..55)
    for sy in (5, 17, 30, 43):
        vc.fill_box(4, sy, 2, w - 4, sy + 2, 14, "chestnut_dark")
        vc.fill_box(4, sy + 1, 13, w - 4, sy + 2, 15, "chestnut_mid")
    # Crown cornice molding (y=55..60)
    vc.fill_box(1, 55, 1, w - 1, 58, 15, "chestnut_dark")
    vc.fill_box(1, 58, 1, w - 1, 60, 16, "chestnut_mid")
    vc.fill_box(22, 56, 15, 28, 59, 16, "brass_gold")

    # 2. Packed hardcover tomes & rolled scroll cylinders across all 4 shelves
    book_cols = [
        "royal_navy",
        "crimson_ribbon",
        "leaf_forest",
        "plaster_cream",
        "sky_dress_blue",
        "terracotta_dark",
        "morris_coat_green",
        "ivory_bone",
        "auburn_mia",
        "deep_indigo",
    ]
    bay_ys = [7, 19, 32, 45]
    for b_idx, y0 in enumerate(bay_ys):
        x = 5
        limit_x = w - 5
        # Bay 1 (y=19): reserve right side for diagonal leaning books + brass bookend
        if b_idx == 1:
            limit_x = 34
        # Bay 2 (y=32): reserve right side for horizontal book stack & rolled scroll
        elif b_idx == 2:
            limit_x = 32
        # Bay 3 (y=45): reserve left side for rounded wooden scroll cylinder cubby
        elif b_idx == 3:
            # Chamfered scroll cylinders (x=5..17, y=45..54)
            vc.fill_box(16, 45, 4, 18, 54, 14, "chestnut_dark")
            for sx, sy in ((6, 46), (11, 46), (8, 50)):
                vc.fill_box(sx + 1, sy, 5, sx + 3, sy + 4, 14, "ivory_bone")
                vc.fill_box(sx, sy + 1, 5, sx + 4, sy + 3, 14, "ivory_bone")
                vc.fill_box(sx + 1, sy + 1, 13, sx + 3, sy + 3, 14, "plaster_warm")
                vc.fill_box(sx + 1, sy, 10, sx + 3, sy + 4, 11, "crimson_ribbon")
                vc.fill_box(sx, sy + 1, 10, sx + 4, sy + 3, 11, "crimson_ribbon")
            x = 18

        slot = b_idx * 7
        while x < limit_x - 2:
            hv = int(_hash_3d(np.array([x]), np.array([y0]), np.array([b_idx]), vc.seed)[0])
            bw = 2 if (hv % 3 != 0) else 3
            if x + bw > limit_x:
                bw = limit_x - x
            bh = 7 + (hv % 4)  # 7..10 voxels tall
            z_front = 13 + (hv % 2)  # staggered 13 or 14
            bcol = book_cols[(slot + hv) % len(book_cols)]
            vc.fill_box(x, y0, 5, x + bw, y0 + bh, z_front, bcol)
            # Cream pages visible at top edge & gold spine bands on front
            vc.fill_box(x, y0 + bh - 1, 6, x + bw, y0 + bh, z_front - 1, "plaster_cream")
            if bh >= 8:
                vc.fill_box(x, y0 + 2, z_front - 1, x + bw, y0 + 3, z_front, "brass_gold")
                vc.fill_box(x, y0 + bh - 3, z_front - 1, x + bw, y0 + bh - 2, z_front, "brass_gold")
            x += bw
            slot += 1

    # Bay 1 clean stepped leaning diagonal books (x=34..45, y=19..28)
    for dy in range(8):
        lx = 40 - dy // 2
        vc.fill_box(lx, 19 + dy, 6, lx + 2, 20 + dy, 13, "crimson_ribbon")
        vc.fill_box(lx + 2, 19 + dy, 6, lx + 4, 20 + dy, 13, "royal_navy")
    vc.fill_box(43, 19, 6, 45, 24, 12, "brass_gold")  # brass bookend

    # Bay 2 horizontal stacked folios + scroll (x=33..45, y=32..41)
    vc.fill_box(33, 32, 5, 44, 34, 13, "terracotta_dark")
    vc.fill_box(34, 34, 5, 44, 36, 13, "royal_navy")
    vc.fill_box(34, 36, 6, 43, 38, 12, "leaf_forest")
    vc.fill_box(35, 38, 5, 42, 40, 14, "plaster_cream")
    vc.fill_box(38, 38, 9, 39, 40, 11, "brass_gold")

    colliders = [vc.box_to_collider("bookshelf_body", 1, 0, 1, w - 1, 60, 16, "solid")]
    return vc, {
        "display_name": "红木精装满格书架",
        "facing": "+Z",
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


def build_int_study_desk(palette: PaletteV5) -> tuple[InteriorCanvas, dict[str, Any]]:
    w, h, d = 45, 27, 25  # 1.80m x 1.08m x 1.00m
    vc = InteriorCanvas(w, h, d, palette, seed=3108, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # 1. Mahogany pedestal desk (x=2..43, z=0..15, y=0..20)
    # Left & right drawer pedestals resting squarely at y=0
    for px0, px1 in ((3, 13), (w - 13, w - 3)):
        # Corner feet at y=0..2
        for fx in (px0, px1 - 2):
            for fz in (1, 12):
                vc.fill_box(fx, 0, fz, fx + 2, 2, fz + 2, "chestnut_dark")
        vc.fill_box(px0, 2, 1, px1, 18, 14, "chestnut_dark")
        # 3 drawers facing +Z
        for dy in (3, 8, 13):
            vc.fill_box(px0 + 1, dy, 13, px1 - 1, dy + 4, 15, "chestnut_mid")
            vc.fill_box(px0 + 4, dy + 1, 14, px1 - 4, dy + 2, 15, "brass_gold")
    # Center top knee-well apron drawer (x=13..32, y=14..18, z=1..14)
    vc.fill_box(13, 14, 1, w - 13, 18, 14, "chestnut_dark")
    vc.fill_box(15, 15, 13, w - 15, 17, 15, "chestnut_mid")
    vc.fill_box(21, 15, 14, 24, 16, 15, "brass_gold")
    # Desktop slab (y=18..20, x=1..44, z=0..16) + green leather writing blotter
    vc.fill_box(1, 18, 0, w - 1, 20, 16, "chestnut_dark")
    vc.fill_box(2, 19, 1, w - 2, 20, 15, "chestnut_mid")
    vc.fill_box(11, 19, 3, 34, 20, 13, "morris_coat_green")

    # 2. Half-pulled-out wooden backrest chair (x=18..30, z=16..25, y=0..24)
    cx0, cx1 = 18, 30
    cz0, cz1 = 16, 25
    for lx in (cx0, cx1 - 2):
        for lz in (cz0, cz1 - 2):
            vc.fill_box(lx, 0, lz, lx + 2, 10, lz + 2, "walnut_timber")
    vc.fill_box(cx0, 9, cz0, cx1, 11, cz1, "oak_mid")
    vc.fill_box(cx0 + 1, 11, cz0 + 1, cx1 - 1, 12, cz1 - 1, "terracotta_mid")  # seat cushion
    # Slatted backrest at +Z edge of chair (z=23..25, y=11..24)
    vc.fill_box(cx0, 11, cz1 - 2, cx0 + 2, 24, cz1, "walnut_timber")
    vc.fill_box(cx1 - 2, 11, cz1 - 2, cx1, 24, cz1, "walnut_timber")
    vc.fill_box(cx0, 22, cz1 - 2, cx1, 24, cz1, "oak_mid")
    for sx in (cx0 + 3, cx0 + 5, cx0 + 7):
        vc.fill_box(sx, 12, cz1 - 2, sx + 1, 22, cz1 - 1, "oak_light")

    # 3. Desktop props (y=20..27):
    #    (a) Brass candlestick & lit wax candle on left (x=7, z=5)
    vc.draw_candlestick(7, 20, 5, height=6)

    #    (b) Unrolled parchment map with organic river & terrain markings (x=13..29, z=4..13, y=20..21)
    vc.fill_box(13, 20, 5, 29, 21, 12, "plaster_cream")
    vc.fill_box(13, 20, 4, 29, 22, 5, "ivory_bone")   # top rolled edge
    vc.fill_box(13, 20, 12, 29, 22, 13, "ivory_bone")  # bottom rolled edge
    vc.fill_box(12, 21, 4, 30, 22, 5, "oak_light")     # scroll wooden rod
    # Organic coastline & winding river + terrain dots + red X marker
    for mx, mz in ((14, 9), (15, 9), (16, 8), (17, 8), (18, 7), (19, 7), (20, 8), (21, 9)):
        vc.set_vox(mx, 20, mz, "sky_dress_blue")
    for mx, mz in ((21, 6), (22, 6), (23, 7), (24, 7), (25, 8)):
        vc.set_vox(mx, 20, mz, "meadow_mid")
    vc.set_vox(26, 20, 10, "crimson_ribbon")
    vc.set_vox(27, 20, 9, "crimson_ribbon")

    #    (c) Blue porcelain inkwell & white feather quill (x=32..36, z=6..9, y=20..27)
    vc.fill_box(32, 20, 6, 35, 22, 9, "sky_dress_blue")
    vc.fill_box(32, 20, 6, 35, 21, 9, "royal_navy")
    vc.set_vox(33, 22, 7, "brass_gold")
    vc.draw_line_3d((33.5, 22.0, 7.5), (37.5, 26.5, 5.5), 0.55, "ivory_bone")
    vc.set_vox(37, 26, 5, "plaster_cream")

    #    (d) Leather ledger & rolled scroll tube on right (x=36..42)
    vc.fill_box(36, 20, 2, 42, 22, 7, "terracotta_dark")
    vc.fill_box(37, 22, 3, 42, 24, 7, "royal_navy")
    vc.fill_box(36, 20, 10, 42, 22, 13, "plaster_warm")
    vc.fill_box(38, 20, 10, 40, 22, 13, "crimson_ribbon")

    colliders = [
        vc.box_to_collider("study_desk_body", 1, 0, 0, w - 1, 20, 16, "solid"),
        vc.box_to_collider("study_chair_body", cx0, 0, cz0, cx1, 24, cz1, "solid"),
    ]
    return vc, {
        "display_name": "书桌与烛台卷轴",
        "facing": "+Z",
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


FURNITURE_BUILDERS: dict[str, Callable[[PaletteV5], tuple[InteriorCanvas, dict[str, Any]]]] = {
    "int_hearth_fireplace_vox": build_int_hearth_fireplace,
    "int_tavern_bar_vox": build_int_tavern_bar,
    "int_bakery_oven_vox": build_int_bakery_oven,
    "int_display_counter_vox": build_int_display_counter,
    "int_alchemy_shelf_vox": build_int_alchemy_shelf,
    "int_wooden_bed_vox": build_int_wooden_bed,
    "int_bookshelf_vox": build_int_bookshelf,
    "int_study_desk_vox": build_int_study_desk,
}


def build_interiors_a(only_ids: set[str] | None = None) -> dict[str, Any]:
    from voxel_mesh_core import build_and_export_voxel_glb, load_palette  # noqa: E402

    palette = load_palette(PALETTE_JSON_PATH)
    INTERIORS_OUT_DIR.mkdir(parents=True, exist_ok=True)
    results: dict[str, Any] = {}
    t_all = time.perf_counter()

    for aid, builder in FURNITURE_BUILDERS.items():
        if only_ids and aid not in only_ids:
            continue
        t0 = time.perf_counter()
        vc, extra = builder(palette)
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
        assert meta["mesh_stats"]["out_of_palette"] == 0, f"{aid}: out_of_palette != 0"
        assert abs(meta["aabb_min"][1]) < 1e-4, f"{aid}: bottom not resting on y=0 ({meta['aabb_min'][1]})"
        tris = int(meta["mesh_stats"]["triangles"])
        assert tris <= MAX_TRIS_LIMIT, f"{aid}: tris={tris} exceeds limit {MAX_TRIS_LIMIT}"

        meta["max_srgb"] = max_srgb
        meta["build_time_s"] = elapsed
        out_glb.with_suffix(".meta.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")

        results[aid] = meta
        print(
            f"[OK] {aid:<26} | vox={meta['voxel_count']:>6} | tris={tris:>5} "
            f"| size={meta['size_m']} | srgb<={max_srgb} | oop={meta['mesh_stats']['out_of_palette']} | {elapsed:.3f}s"
        )

    print(f"\nBuilt {len(results)} interior furniture assets in {time.perf_counter() - t_all:.3f}s")
    return results


# ---------------------------------------------------------------------------
# Blender 5.2.1 Audit Contact Sheet Renderer (4x2 3/4 Overhead)
# ---------------------------------------------------------------------------

def _blender_audit_worker(tiles_dir: Path) -> None:
    import bpy  # type: ignore
    from mathutils import Vector  # type: ignore

    tiles_dir.mkdir(parents=True, exist_ok=True)

    def reset_scene() -> None:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        scene = bpy.context.scene
        scene.render.engine = "BLENDER_EEVEE"
        scene.render.resolution_x = 640
        scene.render.resolution_y = 520
        scene.render.resolution_percentage = 100
        scene.render.image_settings.file_format = "PNG"
        scene.view_settings.view_transform = "Standard"
        scene.view_settings.exposure = -0.05

        world = bpy.data.worlds.new("AuditWorld")
        scene.world = world
        world.use_nodes = True
        bg = world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs[0].default_value = (0.76, 0.84, 0.92, 1.0)
            bg.inputs[1].default_value = 0.50

        sun_data = bpy.data.lights.new("WarmSun", type="SUN")
        sun_data.energy = 2.55
        sun_data.color = (1.0, 0.95, 0.87)
        sun_data.angle = math.radians(2.2)
        sun_obj = bpy.data.objects.new("WarmSun", sun_data)
        scene.collection.objects.link(sun_obj)
        sun_obj.rotation_euler = (math.radians(42.0), math.radians(16.0), math.radians(30.0))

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
        mat = bpy.data.materials.new("FloorMat")
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        if bsdf:
            bsdf.inputs["Base Color"].default_value = (0.66, 0.63, 0.57, 1.0)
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

    view_dirs: dict[str, tuple[Vector, float]] = {
        "int_hearth_fireplace_vox": (Vector((0.58, -1.0, 0.48)), 1.12),
        "int_tavern_bar_vox": (Vector((0.56, -1.0, 0.72)), 1.14),
        "int_bakery_oven_vox": (Vector((0.72, -1.0, 0.54)), 1.12),
        "int_display_counter_vox": (Vector((0.58, -1.0, 0.66)), 1.14),
        "int_alchemy_shelf_vox": (Vector((0.52, -1.0, 0.42)), 1.12),
        "int_wooden_bed_vox": (Vector((0.76, -1.0, 0.64)), 1.12),
        "int_bookshelf_vox": (Vector((0.52, -1.0, 0.42)), 1.12),
        "int_study_desk_vox": (Vector((0.68, -1.0, 0.72)), 1.14),
    }

    for idx, aid in enumerate(FURNITURE_BUILDERS.keys()):
        reset_scene()
        glb_path = INTERIORS_OUT_DIR / f"{aid}.glb"
        bmin, bmax = import_glb_and_bbox(glb_path)
        fix_materials()
        span = max(3.0, (bmax - bmin).length * 4.2)
        add_ground_plane(bmin.z - 0.002, span)
        vdir, zf = view_dirs.get(aid, (Vector((0.62, -1.0, 0.55)), 1.14))
        frame_camera(bmin, bmax, vdir, zoom_factor=zf)
        out_png = tiles_dir / f"{idx:02d}_{aid}.png"
        bpy.context.scene.render.filepath = str(out_png)
        bpy.ops.render.render(write_still=True)


def run_audit_render(blender_exe: Path) -> Path:
    from PIL import Image, ImageDraw, ImageFont  # type: ignore

    AUDIT_PNG_PATH.parent.mkdir(parents=True, exist_ok=True)
    tiles_dir = Path(tempfile.mkdtemp(prefix="r14_furniture_a_"))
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
        print("Launching Blender 5.2.1 interior props audit render:", " ".join(cmd))
        subprocess.run(cmd, check=True)

        cols, rows = 4, 2
        tw, th = 640, 520
        header_h = 74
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

        metas = [
            json.loads((INTERIORS_OUT_DIR / f"{aid}.meta.json").read_text(encoding="utf-8"))
            for aid in FURNITURE_BUILDERS.keys()
        ]
        total_tris = sum(int(m["mesh_stats"]["triangles"]) for m in metas)
        total_vox = sum(int(m["voxel_count"]) for m in metas)
        title_txt = (
            f"Windbell Hamlet R14 Interior Furniture Audit (Worker A) | 8 Assets | "
            f"{total_tris:,} Tris | {total_vox:,} Voxels | VOXEL=0.04m"
        )
        draw.text((22, 22), title_txt, fill=(242, 232, 210), font=font_title)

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
            draw.rectangle([x0 + 2, y0 + 2, x0 + tw - 3, y0 + 54], fill=(24, 24, 28))
            lbl = f"{aid} ({m.get('display_name', '')})"
            sub = (
                f"size={m['size_m']} | tris={m['mesh_stats']['triangles']:,} | vox={m['voxel_count']:,} "
                f"| srgb<={m.get('max_srgb', '?')} | oop={m['mesh_stats']['out_of_palette']}"
            )
            draw.text((x0 + 10, y0 + 6), lbl, fill=(248, 224, 150), font=font_label)
            draw.text((x0 + 10, y0 + 30), sub, fill=(205, 215, 225), font=font_sub)

        sheet.save(AUDIT_PNG_PATH, "PNG")
        print(f"Interior props audit contact sheet saved -> {AUDIT_PNG_PATH}")
        return AUDIT_PNG_PATH
    finally:
        shutil.rmtree(tiles_dir, ignore_errors=True)


def main() -> None:
    argv = sys.argv[1:]
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    parser = argparse.ArgumentParser(description="Build Round 14 Windbell Hamlet interior furniture (Worker A).")
    parser.add_argument("--only", nargs="*", default=None, help="Optional subset of furniture IDs to rebuild.")
    parser.add_argument("--audit-render", action="store_true", help="Render 4x2 Blender audit contact sheet.")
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
        build_interiors_a(only_set)
    if args.audit_render or args.render_only:
        run_audit_render(args.blender_exe)


if __name__ == "__main__":
    main()
