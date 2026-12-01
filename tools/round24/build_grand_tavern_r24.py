"""Round 24 Grand Morningwind Tavern (b_grand_tavern_r24) 0.04m Micro-Voxel Builder.

Builds 15 strictly disjoint multi-part GLB meshes under:
  godot_project/assets/round24_grand/buildings_hollow/b_grand_tavern_r24/
and writes the unified Round 24 spec (b_grand_tavern_r24 + unchanged Round 23 b_house_04_r23) to:
  deliverables/round24/hollow_geometry_spec_r24.json
  godot_project/data/round24/hollow_geometry_spec_r24.json
"""
from __future__ import annotations

import json
import math
import sys
from collections import deque
from pathlib import Path
from typing import Any

import numpy as np

PROJECT_ROOT = Path(__file__).resolve().parents[2]
VOXEL_CORE_DIR = PROJECT_ROOT / "tools" / "voxel_r11"
if str(VOXEL_CORE_DIR) not in sys.path:
    sys.path.insert(0, str(VOXEL_CORE_DIR))

import voxel_mesh_core as vmc  # noqa: E402

VS = 0.04  # 0.04m per voxel
OX, OY, OZ = 175, 0, 180
NX, NY, NZ = 350, 260, 360  # X: [-7.00, +7.00], Y: [0.00, +10.40], Z: [-7.20, +7.20]

# Palette v5 indices (verified against tools/voxel_r11/palette_v5.json)
PID_ROAST_INK = 0
PID_UMBER_SHADOW = 1
PID_DEEP_ESPRESSO = 2
PID_SLATE_CHARCOAL = 3
PID_PLASTER_CREAM = 17
PID_PLASTER_WARM = 18
PID_PAVER_LIGHT = 19
PID_PAVER_MID = 20
PID_SANDSTONE_WARM = 21
PID_STONE_COOL_MID = 22
PID_STONE_GROUT_DARK = 23
PID_IVORY_BONE = 24
PID_OAK_LIGHT = 26
PID_OAK_MID = 27
PID_WALNUT_TIMBER = 28
PID_TERRACOTTA_BRIGHT = 31
PID_TERRACOTTA_MID = 32
PID_TERRACOTTA_DARK = 33
PID_CRIMSON_RIBBON = 34
PID_BAKERY_AMBER = 35
PID_BRASS_GOLD = 36
PID_LEAF_FOREST = 39
PID_PINE_DEEP = 40
PID_SKY_DRESS_BLUE = 46
PID_FLOWER_PINK = 54
PID_SUNFLOWER_YELLOW = 55

PARTS_ORDER = [
    "floor_1f_base",
    "wall_1f_stub",
    "wall_1f_north",
    "wall_1f_south",
    "wall_1f_west",
    "wall_1f_east",
    "floor_2f_slab",
    "wall_2f_stub",
    "wall_2f_north",
    "wall_2f_south",
    "wall_2f_west",
    "wall_2f_east",
    "roof",
    "interior_stair",
    "exterior_porch_balcony",
]
PART_ID = {name: i for i, name in enumerate(PARTS_ORDER)}

# Structural constants (local meters)
INNER_X0, INNER_X1 = -6.28, 6.28
INNER_Z0, INNER_Z1 = -5.00, 5.00
WALL_THICK = 0.24
CORE_X0, CORE_X1 = INNER_X0 - WALL_THICK, INNER_X1 + WALL_THICK  # -6.52, +6.52
CORE_Z0, CORE_Z1 = INNER_Z0 - WALL_THICK, INNER_Z1 + WALL_THICK  # -5.24, +5.24
PIL_X0, PIL_X1 = CORE_X0 - 0.08, CORE_X1 + 0.08  # -6.60, +6.60 (13.20m)
PIL_Z0, PIL_Z1 = CORE_Z0 - 0.08, CORE_Z1 + 0.08  # -5.32, +5.32 (10.64m)

FLOOR_1F_Y = 0.12
STUB_1F_TOP_Y = 0.32
SLAB_2F_BOT_Y = 3.40
FLOOR_2F_Y = 3.64
STUB_2F_TOP_Y = 3.96
EAVE_Y = 7.08
RIDGE_Y = 9.56
CHIMNEY_TOP_LOCAL = [6.36, 9.80, 0.96]

# Stair geometry: X=[+1.96, +3.56], Z=+3.48 -> -1.32, Y=0.12 -> 3.64
STAIR_X0, STAIR_X1 = 1.96, 3.56
STAIR_Z_START, STAIR_Z_END = 3.48, -1.32  # 4.80m run
STAIR_W = 1.60
CUTOUT_X0, CUTOUT_X1 = 1.88, 3.64
CUTOUT_Z0, CUTOUT_Z1 = -1.32, 2.72

# World pose on +24m Main Plaza NW Canyon Rim
WORLD_POSE = {"x": -8.7, "y": 24.0, "z": -18.2, "yaw_deg": 44.0}

# Windows specification (all 100% open air panes with slim 0.04m wood cross-mullions)
WINDOWS_1F = [
    # -Z North Canyon panoramic windows (3 x 2.80m x 2.68m, low sill 0.36m -> top 3.04m)
    {"id": "win_1f_n1", "side": "-Z", "u0": -5.88, "u1": -3.08, "y0": 0.36, "y1": 3.04, "mullions_u": [-4.96, -4.00], "mullions_y": [1.80]},
    {"id": "win_1f_n2", "side": "-Z", "u0": -2.72, "u1":  0.08, "y0": 0.36, "y1": 3.04, "mullions_u": [-1.80, -0.84], "mullions_y": [1.80]},
    {"id": "win_1f_n3", "side": "-Z", "u0":  0.44, "u1":  3.24, "y0": 0.36, "y1": 3.04, "mullions_u": [ 1.36,  2.32], "mullions_y": [1.80]},
    # +Z South Plaza floor-to-ceiling windows (4 x 1.80m x 2.72m, low sill 0.32m -> top 3.04m)
    {"id": "win_1f_s1", "side": "+Z", "u0": -5.88, "u1": -4.08, "y0": 0.32, "y1": 3.04, "mullions_u": [-4.98], "mullions_y": [1.72]},
    {"id": "win_1f_s2", "side": "+Z", "u0": -3.56, "u1": -1.76, "y0": 0.32, "y1": 3.04, "mullions_u": [-2.66], "mullions_y": [1.72]},
    {"id": "win_1f_s3", "side": "+Z", "u0":  1.76, "u1":  3.56, "y0": 0.32, "y1": 3.04, "mullions_u": [ 2.66], "mullions_y": [1.72]},
    {"id": "win_1f_s4", "side": "+Z", "u0":  4.08, "u1":  5.88, "y0": 0.32, "y1": 3.04, "mullions_u": [ 4.98], "mullions_y": [1.72]},
    # -X West Bridge/Plaza windows (2 x 2.60m x 2.68m, low sill 0.36m -> top 3.04m)
    {"id": "win_1f_w1", "side": "-X", "u0": -3.80, "u1": -1.20, "y0": 0.36, "y1": 3.04, "mullions_u": [-2.50], "mullions_y": [1.76]},
    {"id": "win_1f_w2", "side": "-X", "u0":  1.20, "u1":  3.80, "y0": 0.36, "y1": 3.04, "mullions_u": [ 2.50], "mullions_y": [1.76]},
    # +X East Windmill windows flanking Hearth Z=[+0.04, +1.92]
    {"id": "win_1f_e1", "side": "+X", "u0": -1.16, "u1": -0.04, "y0": 0.44, "y1": 3.04, "mullions_u": [-0.60], "mullions_y": [1.76]},
    {"id": "win_1f_e2", "side": "+X", "u0":  2.00, "u1":  3.08, "y0": 0.44, "y1": 3.04, "mullions_u": [ 2.54], "mullions_y": [1.76]},
]

WINDOWS_2F = [
    # -Z North Canyon 2F windows (3 x 2.80m x 2.60m, y=4.00..6.60) + Terrace Door at [+4.16, +5.56]
    {"id": "win_2f_n1", "side": "-Z", "u0": -5.88, "u1": -3.08, "y0": 4.00, "y1": 6.60, "mullions_u": [-4.96, -4.00], "mullions_y": [5.32]},
    {"id": "win_2f_n2", "side": "-Z", "u0": -2.72, "u1":  0.08, "y0": 4.00, "y1": 6.60, "mullions_u": [-1.80, -0.84], "mullions_y": [5.32]},
    {"id": "win_2f_n3", "side": "-Z", "u0":  0.44, "u1":  3.24, "y0": 4.00, "y1": 6.60, "mullions_u": [ 1.36,  2.32], "mullions_y": [5.32]},
    # +Z South Plaza 2F windows (4 x 1.80m x 2.60m) + Balcony Door at [-1.00, +1.00]
    {"id": "win_2f_s1", "side": "+Z", "u0": -5.88, "u1": -4.08, "y0": 4.00, "y1": 6.60, "mullions_u": [-4.98], "mullions_y": [5.32]},
    {"id": "win_2f_s2", "side": "+Z", "u0": -3.56, "u1": -1.76, "y0": 4.00, "y1": 6.60, "mullions_u": [-2.66], "mullions_y": [5.32]},
    {"id": "win_2f_s3", "side": "+Z", "u0":  1.76, "u1":  3.56, "y0": 4.00, "y1": 6.60, "mullions_u": [ 2.66], "mullions_y": [5.32]},
    {"id": "win_2f_s4", "side": "+Z", "u0":  4.08, "u1":  5.88, "y0": 4.00, "y1": 6.60, "mullions_u": [ 4.98], "mullions_y": [5.32]},
    # -X West Bridge 2F windows
    {"id": "win_2f_w1", "side": "-X", "u0": -3.80, "u1": -1.20, "y0": 4.00, "y1": 6.60, "mullions_u": [-2.50], "mullions_y": [5.32]},
    {"id": "win_2f_w2", "side": "-X", "u0":  1.20, "u1":  3.80, "y0": 4.00, "y1": 6.60, "mullions_u": [ 2.50], "mullions_y": [5.32]},
    # +X East Windmill 2F windows
    {"id": "win_2f_e1", "side": "+X", "u0": -1.16, "u1": -0.04, "y0": 4.00, "y1": 6.60, "mullions_u": [-0.60], "mullions_y": [5.32]},
    {"id": "win_2f_e2", "side": "+X", "u0":  2.00, "u1":  3.08, "y0": 4.00, "y1": 6.60, "mullions_u": [ 2.54], "mullions_y": [5.32]},
]


def ix(x_m: float) -> int:
    return int(round(x_m / VS)) + OX


def iy(y_m: float) -> int:
    return int(round(y_m / VS)) + OY


def iz(z_m: float) -> int:
    return int(round(z_m / VS)) + OZ


class VoxelCanvas:
    """Disjoint voxel canvas tracking exact palette ID and exclusive part ownership."""

    def __init__(self) -> None:
        self.vox = np.full((NX, NY, NZ), -1, dtype=np.int16)
        self.owner = np.full((NX, NY, NZ), -1, dtype=np.int8)

    def fill(
        self,
        part: str,
        x0: float,
        x1: float,
        y0: float,
        y1: float,
        z0: float,
        z1: float,
        pid: int,
        *,
        overwrite: bool = True,
    ) -> None:
        a, b = max(0, ix(x0)), min(NX, ix(x1))
        c, d = max(0, iy(y0)), min(NY, iy(y1))
        e, f = max(0, iz(z0)), min(NZ, iz(z1))
        if a >= b or c >= d or e >= f:
            return
        pidx = PART_ID[part]
        if overwrite:
            self.vox[a:b, c:d, e:f] = pid
            self.owner[a:b, c:d, e:f] = pidx
        else:
            empty = self.vox[a:b, c:d, e:f] < 0
            self.vox[a:b, c:d, e:f][empty] = pid
            self.owner[a:b, c:d, e:f][empty] = pidx

    def fill_idx(
        self,
        part: str,
        a: int,
        b: int,
        c: int,
        d: int,
        e: int,
        f: int,
        pid: int,
    ) -> None:
        a, b = max(0, a), min(NX, b)
        c, d = max(0, c), min(NY, d)
        e, f = max(0, e), min(NZ, f)
        if a >= b or c >= d or e >= f:
            return
        self.vox[a:b, c:d, e:f] = pid
        self.owner[a:b, c:d, e:f] = PART_ID[part]

    def carve(self, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> None:
        a, b = max(0, ix(x0)), min(NX, ix(x1))
        c, d = max(0, iy(y0)), min(NY, iy(y1))
        e, f = max(0, iz(z0)), min(NZ, iz(z1))
        if a >= b or c >= d or e >= f:
            return
        self.vox[a:b, c:d, e:f] = -1
        self.owner[a:b, c:d, e:f] = -1

    def paint_only(
        self,
        part: str,
        x0: float,
        x1: float,
        y0: float,
        y1: float,
        z0: float,
        z1: float,
        pid: int,
    ) -> None:
        a, b = max(0, ix(x0)), min(NX, ix(x1))
        c, d = max(0, iy(y0)), min(NY, iy(y1))
        e, f = max(0, iz(z0)), min(NZ, iz(z1))
        if a >= b or c >= d or e >= f:
            return
        mask = self.owner[a:b, c:d, e:f] == PART_ID[part]
        self.vox[a:b, c:d, e:f][mask] = pid


def build_floor_1f(cv: VoxelCanvas) -> None:
    part = "floor_1f_base"
    # 1. Core perimeter stone plinth (y = 0.00..0.12m)
    cv.fill(part, CORE_X0, CORE_X1, 0.00, FLOOR_1F_Y, CORE_Z0, CORE_Z1, PID_STONE_COOL_MID)
    # Stone quoin highlights along outer perimeter edge
    for x in np.arange(CORE_X0, CORE_X1, 0.64):
        cv.fill(part, x, min(CORE_X1, x + 0.32), 0.00, FLOOR_1F_Y, CORE_Z0, CORE_Z0 + 0.24, PID_PAVER_MID)
        cv.fill(part, x, min(CORE_X1, x + 0.32), 0.00, FLOOR_1F_Y, CORE_Z1 - 0.24, CORE_Z1, PID_PAVER_MID)

    # 2. Checkered sandstone flagstone interior floor (y = 0.00..0.12m)
    a0, a1 = ix(INNER_X0), ix(INNER_X1)
    b0, b1 = iy(0.00), iy(FLOOR_1F_Y)
    c0, c1 = iz(INNER_Z0), iz(INNER_Z1)
    xs = np.arange(a0, a1)[:, None]
    zs = np.arange(c0, c1)[None, :]
    tile_x = (xs - a0) // 10
    tile_z = (zs - c0) // 10
    grout = ((xs - a0) % 10 == 0) | ((zs - c0) % 10 == 0)
    checker = (tile_x + tile_z) % 2 == 0
    tile_pid = np.where(grout, PID_STONE_GROUT_DARK, np.where(checker, PID_PAVER_LIGHT, PID_PAVER_MID))
    for y_i in range(b0, b1):
        cv.vox[a0:a1, y_i, c0:c1] = tile_pid
        cv.owner[a0:a1, y_i, c0:c1] = PART_ID[part]
    # Oak perimeter floor border strip inside walls
    cv.fill(part, INNER_X0, INNER_X1, 0.00, FLOOR_1F_Y, INNER_Z0, INNER_Z0 + 0.16, PID_OAK_MID)
    cv.fill(part, INNER_X0, INNER_X1, 0.00, FLOOR_1F_Y, INNER_Z1 - 0.16, INNER_Z1, PID_OAK_MID)
    cv.fill(part, INNER_X0, INNER_X0 + 0.16, 0.00, FLOOR_1F_Y, INNER_Z0, INNER_Z1, PID_OAK_MID)
    cv.fill(part, INNER_X1 - 0.16, INNER_X1, 0.00, FLOOR_1F_Y, INNER_Z0, INNER_Z1, PID_OAK_MID)

    # 3. Front +Z Porch Stone Apron (X=[-5.80,+5.80], Z=[+5.24,+6.28], y=0.00..0.12m)
    cv.fill(part, -5.80, 5.80, 0.00, FLOOR_1F_Y, CORE_Z1, 6.28, PID_PAVER_MID)
    cv.fill(part, -5.80, 5.80, 0.08, FLOOR_1F_Y, 6.16, 6.28, PID_PAVER_LIGHT)
    # Front stone doorstep ramp (Z=+6.28..+6.68, smooth 3-step descent to y=0.00)
    cv.fill(part, -1.44, 1.44, 0.00, 0.08, 6.28, 6.48, PID_PAVER_LIGHT)
    cv.fill(part, -1.44, 1.44, 0.00, 0.04, 6.48, 6.68, PID_PAVER_MID)
    # Grounding stone pads for porch outer columns & chimney base
    cv.fill(part, CORE_X1, 6.76, 0.00, FLOOR_1F_Y, 0.24, 1.68, PID_STONE_COOL_MID)


def _wall_part_and_bounds(side: str, floor_idx: int) -> tuple[str, float, float]:
    prefix = "wall_1f_" if floor_idx == 0 else "wall_2f_"
    name_map = {"-Z": "north", "+Z": "south", "-X": "west", "+X": "east"}
    part = prefix + name_map[side]
    y0 = STUB_1F_TOP_Y if floor_idx == 0 else STUB_2F_TOP_Y
    y1 = SLAB_2F_BOT_Y if floor_idx == 0 else EAVE_Y
    return part, y0, y1


def _build_wall_shell(cv: VoxelCanvas, floor_idx: int) -> None:
    stub_part = "wall_1f_stub" if floor_idx == 0 else "wall_2f_stub"
    y_bot = FLOOR_1F_Y if floor_idx == 0 else FLOOR_2F_Y
    y_stub = STUB_1F_TOP_Y if floor_idx == 0 else STUB_2F_TOP_Y
    y_top = SLAB_2F_BOT_Y if floor_idx == 0 else EAVE_Y

    # Stub band (carved cleanly at doorways later!)
    # North & South own corners [-6.52, +6.52]
    cv.fill(stub_part, CORE_X0, CORE_X1, y_bot, y_stub, CORE_Z0, INNER_Z0, PID_PLASTER_WARM)
    cv.fill(stub_part, CORE_X0, CORE_X1, y_bot, y_stub, INNER_Z1, CORE_Z1, PID_PLASTER_WARM)
    # West & East stop strictly at INNER_Z0..INNER_Z1 (disjoint!)
    cv.fill(stub_part, CORE_X0, INNER_X0, y_bot, y_stub, INNER_Z0, INNER_Z1, PID_PLASTER_WARM)
    cv.fill(stub_part, INNER_X1, CORE_X1, y_bot, y_stub, INNER_Z0, INNER_Z1, PID_PLASTER_WARM)

    # Interior walnut baseboard & exterior stone plinth (1F) / half-timber sill (2F)
    ext_stub_pid = PID_STONE_COOL_MID if floor_idx == 0 else PID_WALNUT_TIMBER
    cv.paint_only(stub_part, CORE_X0, CORE_X1, y_bot, y_stub, CORE_Z0, CORE_Z0 + 0.08, ext_stub_pid)
    cv.paint_only(stub_part, CORE_X0, CORE_X1, y_bot, y_stub, CORE_Z1 - 0.08, CORE_Z1, ext_stub_pid)
    cv.paint_only(stub_part, CORE_X0, CORE_X0 + 0.08, y_bot, y_stub, INNER_Z0, INNER_Z1, ext_stub_pid)
    cv.paint_only(stub_part, CORE_X1 - 0.08, CORE_X1, y_bot, y_stub, INNER_Z0, INNER_Z1, ext_stub_pid)
    # Interior face: dark walnut baseboard
    cv.paint_only(stub_part, INNER_X0, INNER_X1, y_bot, y_stub, INNER_Z0, INNER_Z0 + 0.04, PID_WALNUT_TIMBER)
    cv.paint_only(stub_part, INNER_X0, INNER_X1, y_bot, y_stub, INNER_Z1 - 0.04, INNER_Z1, PID_WALNUT_TIMBER)
    cv.paint_only(stub_part, INNER_X0, INNER_X0 + 0.04, y_bot, y_stub, INNER_Z0, INNER_Z1, PID_WALNUT_TIMBER)
    cv.paint_only(stub_part, INNER_X1 - 0.04, INNER_X1, y_bot, y_stub, INNER_Z0, INNER_Z1, PID_WALNUT_TIMBER)

    # Main wall bands (disjoint corners owned by north/south)
    n_part = "wall_1f_north" if floor_idx == 0 else "wall_2f_north"
    s_part = "wall_1f_south" if floor_idx == 0 else "wall_2f_south"
    w_part = "wall_1f_west" if floor_idx == 0 else "wall_2f_west"
    e_part = "wall_1f_east" if floor_idx == 0 else "wall_2f_east"

    # Base cream plaster core
    cv.fill(n_part, CORE_X0, CORE_X1, y_stub, y_top, CORE_Z0, INNER_Z0, PID_PLASTER_CREAM)
    cv.fill(s_part, CORE_X0, CORE_X1, y_stub, y_top, INNER_Z1, CORE_Z1, PID_PLASTER_CREAM)
    cv.fill(w_part, CORE_X0, INNER_X0, y_stub, y_top, INNER_Z0, INNER_Z1, PID_PLASTER_CREAM)
    cv.fill(e_part, INNER_X1, CORE_X1, y_stub, y_top, INNER_Z0, INNER_Z1, PID_PLASTER_CREAM)

    # Interior warm oak wainscoting (up to floor + 0.96m) & chair rail
    wain_top = y_bot + 0.96
    rail_top = y_bot + 1.04
    for part_name, x0, x1, z0, z1 in [
        (n_part, INNER_X0, INNER_X1, INNER_Z0 - 0.04, INNER_Z0),
        (s_part, INNER_X0, INNER_X1, INNER_Z1, INNER_Z1 + 0.04),
        (w_part, INNER_X0 - 0.04, INNER_X0, INNER_Z0, INNER_Z1),
        (e_part, INNER_X1, INNER_X1 + 0.04, INNER_Z0, INNER_Z1),
    ]:
        cv.paint_only(part_name, x0, x1, y_stub, wain_top, z0, z1, PID_OAK_MID)
        cv.paint_only(part_name, x0, x1, wain_top, rail_top, z0, z1, PID_WALNUT_TIMBER)

    # Exterior 1F masonry wainscot + half-timber belt beams
    if floor_idx == 0:
        for part_name, x0, x1, z0, z1 in [
            (n_part, CORE_X0, CORE_X1, CORE_Z0, CORE_Z0 + 0.08),
            (s_part, CORE_X0, CORE_X1, CORE_Z1 - 0.08, CORE_Z1),
            (w_part, CORE_X0, CORE_X0 + 0.08, INNER_Z0, INNER_Z1),
            (e_part, CORE_X1 - 0.08, CORE_X1, INNER_Z0, INNER_Z1),
        ]:
            cv.paint_only(part_name, x0, x1, y_stub, y_bot + 0.88, z0, z1, PID_STONE_COOL_MID)
            cv.paint_only(part_name, x0, x1, y_bot + 0.88, y_bot + 1.00, z0, z1, PID_WALNUT_TIMBER)
    else:
        for part_name, x0, x1, z0, z1 in [
            (n_part, CORE_X0, CORE_X1, CORE_Z0, CORE_Z0 + 0.08),
            (s_part, CORE_X0, CORE_X1, CORE_Z1 - 0.08, CORE_Z1),
            (w_part, CORE_X0, CORE_X0 + 0.08, INNER_Z0, INNER_Z1),
            (e_part, CORE_X1 - 0.08, CORE_X1, INNER_Z0, INNER_Z1),
        ]:
            cv.paint_only(part_name, x0, x1, y_bot + 0.88, y_bot + 1.00, z0, z1, PID_WALNUT_TIMBER)

    # Upper timber frieze plate beam (both inside & outside edge) + exterior proud corner pilasters
    for part_name, x0, x1, z0, z1 in [
        (n_part, CORE_X0, CORE_X1, CORE_Z0, CORE_Z0 + 0.08),
        (s_part, CORE_X0, CORE_X1, CORE_Z1 - 0.08, CORE_Z1),
        (w_part, CORE_X0, CORE_X0 + 0.08, INNER_Z0, INNER_Z1),
        (e_part, CORE_X1 - 0.08, CORE_X1, INNER_Z0, INNER_Z1),
    ]:
        cv.paint_only(part_name, x0, x1, y_top - 0.20, y_top, z0, z1, PID_WALNUT_TIMBER)

    # Proud 0.08m exterior corner timber posts & belt beams (PIL_X0..PIL_X1, PIL_Z0..PIL_Z1)
    # North owns NW & NE exterior corner posts; South owns SW & SE exterior corner posts
    for p_part, pz0, pz1 in [(n_part, PIL_Z0, CORE_Z0), (s_part, CORE_Z1, PIL_Z1)]:
        # Corner pilasters & mid pilasters
        for px0 in [PIL_X0, -3.00, 0.20, 3.36, PIL_X1 - 0.24]:
            cv.fill(p_part, px0, min(PIL_X1, px0 + 0.20), y_stub, y_top, pz0, pz1, PID_WALNUT_TIMBER)
        # Upper horizontal beam
        cv.fill(p_part, PIL_X0, PIL_X1, y_top - 0.20, y_top, pz0, pz1, PID_WALNUT_TIMBER)
        # Lower horizontal half-timber belt
        cv.fill(p_part, PIL_X0, PIL_X1, y_bot + 0.88, y_bot + 1.00 if floor_idx == 1 else y_bot + 0.96, pz0, pz1, PID_WALNUT_TIMBER)
        # Stub stone/wood corners
        cv.fill(stub_part, PIL_X0, PIL_X0 + 0.20, y_bot, y_stub, pz0, pz1, ext_stub_pid)
        cv.fill(stub_part, PIL_X1 - 0.20, PIL_X1, y_bot, y_stub, pz0, pz1, ext_stub_pid)

    # West & East proud pilasters (strictly inside INNER_Z0..INNER_Z1 so corners never touch!)
    for p_part, px0, px1 in [(w_part, PIL_X0, CORE_X0), (e_part, CORE_X1, PIL_X1)]:
        for pz0 in [-4.40, -1.16, 0.96, 3.80]:
            cv.fill(p_part, px0, px1, y_stub, y_top, pz0, pz0 + 0.20, PID_WALNUT_TIMBER)
        cv.fill(p_part, px0, px1, y_top - 0.20, y_top, INNER_Z0, INNER_Z1, PID_WALNUT_TIMBER)
        # Stub corner reinforcement
        cv.fill(stub_part, px0, px1, y_bot, y_stub, -4.40, -4.20, ext_stub_pid)
        cv.fill(stub_part, px0, px1, y_bot, y_stub, 3.80, 4.00, ext_stub_pid)

    # Diagonal half-timber X-bracing on solid wall piers
    def add_diag_brace(b_part: str, side: str, u0: float, u1: float, by0: float, by1: float) -> None:
        steps = max(8, int(round(max(u1 - u0, by1 - by0) / VS)))
        for s in range(steps + 1):
            t = s / float(steps)
            for u_val in (u0 + t * (u1 - u0), u1 - t * (u1 - u0)):
                yv = by0 + t * (by1 - by0)
                if side == "-Z":
                    cv.fill(b_part, u_val - 0.04, u_val + 0.04, yv - 0.04, yv + 0.04, PIL_Z0, CORE_Z0, PID_WALNUT_TIMBER)
                elif side == "+Z":
                    cv.fill(b_part, u_val - 0.04, u_val + 0.04, yv - 0.04, yv + 0.04, CORE_Z1, PIL_Z1, PID_WALNUT_TIMBER)
                elif side == "-X":
                    cv.fill(b_part, PIL_X0, CORE_X0, yv - 0.04, yv + 0.04, u_val - 0.04, u_val + 0.04, PID_WALNUT_TIMBER)
                elif side == "+X":
                    cv.fill(b_part, CORE_X1, PIL_X1, yv - 0.04, yv + 0.04, u_val - 0.04, u_val + 0.04, PID_WALNUT_TIMBER)

    if floor_idx == 0:
        add_diag_brace(n_part, "-Z", 3.48, 5.88, y_bot + 1.12, y_top - 0.36)
        add_diag_brace(w_part, "-X", -0.84, 0.84, y_bot + 1.12, y_top - 0.36)
        add_diag_brace(e_part, "+X", -4.60, -2.60, y_bot + 1.12, y_top - 0.36)
    else:
        add_diag_brace(n_part, "-Z", 3.40, 4.04, y_bot + 1.12, y_top - 0.36)
        add_diag_brace(w_part, "-X", -0.84, 0.84, y_bot + 1.12, y_top - 0.36)
        add_diag_brace(e_part, "+X", -4.60, -2.60, y_bot + 1.12, y_top - 0.36)

    # Exterior +X Stone Chimney Breast (X=[+6.28,+6.76], Z=[+0.24,+1.68])
    cv.fill(stub_part, CORE_X1, 6.76, y_bot, y_stub, 0.24, 1.68, PID_STONE_COOL_MID)
    cv.fill(e_part, CORE_X1, 6.76, y_stub, y_top, 0.24, 1.68, PID_STONE_COOL_MID)
    for y_band in np.arange(y_stub + 0.28, y_top - 0.16, 0.64):
        cv.fill(e_part, 6.72, 6.76, y_band, y_band + 0.12, 0.24, 1.68, PID_STONE_GROUT_DARK)
    # Stone quoins along chimney outer edges
    for z_q in (0.24, 1.56):
        cv.fill(e_part, 6.64, 6.76, y_stub, y_top, z_q, z_q + 0.12, PID_PAVER_MID)


def _carve_window_with_mullions(cv: VoxelCanvas, win: dict[str, Any], floor_idx: int) -> None:
    side = win["side"]
    u0, u1 = float(win["u0"]), float(win["u1"])
    y0, y1 = float(win["y0"]), float(win["y1"])
    part, _, _ = _wall_part_and_bounds(side, floor_idx)

    # Carve 100% open air hole cleanly through plaster + proud exterior pilasters
    if side == "-Z":
        cv.carve(u0, u1, y0, y1, PIL_Z0 - 0.04, INNER_Z0 + 0.04)
        # Outer casing frame (0.04m thick around interior perimeter of opening)
        cv.fill(part, u0, u1, y0, y0 + 0.04, CORE_Z0, INNER_Z0, PID_WALNUT_TIMBER)
        cv.fill(part, u0, u1, y1 - 0.04, y1, CORE_Z0, INNER_Z0, PID_WALNUT_TIMBER)
        cv.fill(part, u0, u0 + 0.04, y0, y1, CORE_Z0, INNER_Z0, PID_WALNUT_TIMBER)
        cv.fill(part, u1 - 0.04, u1, y0, y1, CORE_Z0, INNER_Z0, PID_WALNUT_TIMBER)
        # Slim 0.04m open-air mullions
        for mu in win["mullions_u"]:
            cv.fill(part, mu - 0.02, mu + 0.02, y0 + 0.04, y1 - 0.04, CORE_Z0 + 0.08, CORE_Z0 + 0.16, PID_WALNUT_TIMBER)
        for my in win["mullions_y"]:
            cv.fill(part, u0 + 0.04, u1 - 0.04, my - 0.02, my + 0.02, CORE_Z0 + 0.08, CORE_Z0 + 0.16, PID_WALNUT_TIMBER)
        # Exterior walnut sill
        cv.fill(part, u0 - 0.04, u1 + 0.04, max(STUB_1F_TOP_Y if floor_idx == 0 else STUB_2F_TOP_Y, y0 - 0.04), y0, PIL_Z0 - 0.08, CORE_Z0, PID_WALNUT_TIMBER)
    elif side == "+Z":
        cv.carve(u0, u1, y0, y1, INNER_Z1 - 0.04, PIL_Z1 + 0.04)
        cv.fill(part, u0, u1, y0, y0 + 0.04, INNER_Z1, CORE_Z1, PID_WALNUT_TIMBER)
        cv.fill(part, u0, u1, y1 - 0.04, y1, INNER_Z1, CORE_Z1, PID_WALNUT_TIMBER)
        cv.fill(part, u0, u0 + 0.04, y0, y1, INNER_Z1, CORE_Z1, PID_WALNUT_TIMBER)
        cv.fill(part, u1 - 0.04, u1, y0, y1, INNER_Z1, CORE_Z1, PID_WALNUT_TIMBER)
        for mu in win["mullions_u"]:
            cv.fill(part, mu - 0.02, mu + 0.02, y0 + 0.04, y1 - 0.04, INNER_Z1 + 0.08, INNER_Z1 + 0.16, PID_WALNUT_TIMBER)
        for my in win["mullions_y"]:
            cv.fill(part, u0 + 0.04, u1 - 0.04, my - 0.02, my + 0.02, INNER_Z1 + 0.08, INNER_Z1 + 0.16, PID_WALNUT_TIMBER)
        # Exterior walnut sill + shutter accents on 2F
        cv.fill(part, u0 - 0.04, u1 + 0.04, max(STUB_1F_TOP_Y if floor_idx == 0 else STUB_2F_TOP_Y, y0 - 0.04), y0, CORE_Z1, PIL_Z1 + 0.08, PID_WALNUT_TIMBER)
    elif side == "-X":
        cv.carve(PIL_X0 - 0.04, INNER_X0 + 0.04, y0, y1, u0, u1)
        cv.fill(part, CORE_X0, INNER_X0, y0, y0 + 0.04, u0, u1, PID_WALNUT_TIMBER)
        cv.fill(part, CORE_X0, INNER_X0, y1 - 0.04, y1, u0, u1, PID_WALNUT_TIMBER)
        cv.fill(part, CORE_X0, INNER_X0, y0, y1, u0, u0 + 0.04, PID_WALNUT_TIMBER)
        cv.fill(part, CORE_X0, INNER_X0, y0, y1, u1 - 0.04, u1, PID_WALNUT_TIMBER)
        for mu in win["mullions_u"]:
            cv.fill(part, CORE_X0 + 0.08, CORE_X0 + 0.16, y0 + 0.04, y1 - 0.04, mu - 0.02, mu + 0.02, PID_WALNUT_TIMBER)
        for my in win["mullions_y"]:
            cv.fill(part, CORE_X0 + 0.08, CORE_X0 + 0.16, my - 0.02, my + 0.02, u0 + 0.04, u1 - 0.04, PID_WALNUT_TIMBER)
        # Exterior sill & flower box on 1F/2F West facade
        cv.fill(part, PIL_X0 - 0.08, CORE_X0, max(STUB_1F_TOP_Y if floor_idx == 0 else STUB_2F_TOP_Y, y0 - 0.04), y0, u0 - 0.04, u1 + 0.04, PID_WALNUT_TIMBER)
        if floor_idx == 1:
            fb_u0, fb_u1 = u0 + 0.40, u1 - 0.40
            cv.fill(part, PIL_X0 - 0.16, PIL_X0, y0 - 0.16, y0 - 0.04, fb_u0, fb_u1, PID_OAK_MID)
            cv.fill(part, PIL_X0 - 0.16, PIL_X0, y0 - 0.04, y0 + 0.04, fb_u0 + 0.08, fb_u1 - 0.08, PID_LEAF_FOREST)
            for fx in np.arange(fb_u0 + 0.16, fb_u1 - 0.16, 0.36):
                cv.fill(part, PIL_X0 - 0.12, PIL_X0 - 0.04, y0, y0 + 0.08, fx, fx + 0.08, PID_FLOWER_PINK if int(round(fx * 10)) % 2 == 0 else PID_SUNFLOWER_YELLOW)
    elif side == "+X":
        cv.carve(INNER_X1 - 0.04, PIL_X1 + 0.04, y0, y1, u0, u1)
        cv.fill(part, INNER_X1, CORE_X1, y0, y0 + 0.04, u0, u1, PID_WALNUT_TIMBER)
        cv.fill(part, INNER_X1, CORE_X1, y1 - 0.04, y1, u0, u1, PID_WALNUT_TIMBER)
        cv.fill(part, INNER_X1, CORE_X1, y0, y1, u0, u0 + 0.04, PID_WALNUT_TIMBER)
        cv.fill(part, INNER_X1, CORE_X1, y0, y1, u1 - 0.04, u1, PID_WALNUT_TIMBER)
        for mu in win["mullions_u"]:
            cv.fill(part, CORE_X1 - 0.16, CORE_X1 - 0.08, y0 + 0.04, y1 - 0.04, mu - 0.02, mu + 0.02, PID_WALNUT_TIMBER)
        for my in win["mullions_y"]:
            cv.fill(part, CORE_X1 - 0.16, CORE_X1 - 0.08, my - 0.02, my + 0.02, u0 + 0.04, u1 - 0.04, PID_WALNUT_TIMBER)
        cv.fill(part, CORE_X1, PIL_X1 + 0.08, max(STUB_1F_TOP_Y if floor_idx == 0 else STUB_2F_TOP_Y, y0 - 0.04), y0, u0 - 0.04, u1 + 0.04, PID_WALNUT_TIMBER)


def _carve_doors(cv: VoxelCanvas) -> None:
    # 1. 1F Front +Z Double Doorway: X in [-1.20, +1.20], Y in [0.12, 2.64], Z in [+5.00, +5.36]
    cv.carve(-1.20, 1.20, FLOOR_1F_Y, 2.64, INNER_Z1 - 0.04, PIL_Z1 + 0.04)
    # Walnut door jambs + header lintel + brass lantern bracket above
    cv.fill("wall_1f_south", -1.32, -1.20, STUB_1F_TOP_Y, 2.76, CORE_Z1 - 0.04, PIL_Z1 + 0.04, PID_WALNUT_TIMBER)
    cv.fill("wall_1f_south", 1.20, 1.32, STUB_1F_TOP_Y, 2.76, CORE_Z1 - 0.04, PIL_Z1 + 0.04, PID_WALNUT_TIMBER)
    cv.fill("wall_1f_stub", -1.32, -1.20, FLOOR_1F_Y, STUB_1F_TOP_Y, CORE_Z1 - 0.04, PIL_Z1 + 0.04, PID_WALNUT_TIMBER)
    cv.fill("wall_1f_stub", 1.20, 1.32, FLOOR_1F_Y, STUB_1F_TOP_Y, CORE_Z1 - 0.04, PIL_Z1 + 0.04, PID_WALNUT_TIMBER)
    cv.fill("wall_1f_south", -1.32, 1.32, 2.64, 2.84, CORE_Z1 - 0.04, PIL_Z1 + 0.04, PID_WALNUT_TIMBER)
    # Hanging tavern signboard plaque over the front double door!
    cv.fill("wall_1f_south", -0.96, 0.96, 2.84, 3.24, PIL_Z1, PIL_Z1 + 0.08, PID_OAK_MID)
    cv.fill("wall_1f_south", -0.84, 0.84, 2.92, 3.16, PIL_Z1 + 0.04, PIL_Z1 + 0.12, PID_BAKERY_AMBER)

    # 2. 2F Front +Z Plaza Balcony Doorway: X in [-1.00, +1.00], Y in [3.64, 6.20], Z in [+5.00, +5.36]
    cv.carve(-1.00, 1.00, FLOOR_2F_Y, 6.20, INNER_Z1 - 0.04, PIL_Z1 + 0.04)
    cv.fill("wall_2f_south", -1.12, -1.00, STUB_2F_TOP_Y, 6.32, CORE_Z1 - 0.04, PIL_Z1 + 0.04, PID_WALNUT_TIMBER)
    cv.fill("wall_2f_south", 1.00, 1.12, STUB_2F_TOP_Y, 6.32, CORE_Z1 - 0.04, PIL_Z1 + 0.04, PID_WALNUT_TIMBER)
    cv.fill("wall_2f_stub", -1.12, -1.00, FLOOR_2F_Y, STUB_2F_TOP_Y, CORE_Z1 - 0.04, PIL_Z1 + 0.04, PID_WALNUT_TIMBER)
    cv.fill("wall_2f_stub", 1.00, 1.12, FLOOR_2F_Y, STUB_2F_TOP_Y, CORE_Z1 - 0.04, PIL_Z1 + 0.04, PID_WALNUT_TIMBER)
    cv.fill("wall_2f_south", -1.12, 1.12, 6.20, 6.36, CORE_Z1 - 0.04, PIL_Z1 + 0.04, PID_WALNUT_TIMBER)

    # 3. 2F Rear -Z Canyon Terrace Doorway: X in [+4.16, +5.56], Y in [3.64, 6.20], Z in [-5.36, -5.00]
    cv.carve(4.16, 5.56, FLOOR_2F_Y, 6.20, PIL_Z0 - 0.04, INNER_Z0 + 0.04)
    cv.fill("wall_2f_north", 4.04, 4.16, STUB_2F_TOP_Y, 6.32, PIL_Z0 - 0.04, CORE_Z0 + 0.04, PID_WALNUT_TIMBER)
    cv.fill("wall_2f_north", 5.56, 5.68, STUB_2F_TOP_Y, 6.32, PIL_Z0 - 0.04, CORE_Z0 + 0.04, PID_WALNUT_TIMBER)
    cv.fill("wall_2f_stub", 4.04, 4.16, FLOOR_2F_Y, STUB_2F_TOP_Y, PIL_Z0 - 0.04, CORE_Z0 + 0.04, PID_WALNUT_TIMBER)
    cv.fill("wall_2f_stub", 5.56, 5.68, FLOOR_2F_Y, STUB_2F_TOP_Y, PIL_Z0 - 0.04, CORE_Z0 + 0.04, PID_WALNUT_TIMBER)
    cv.fill("wall_2f_north", 4.04, 5.68, 6.20, 6.36, PIL_Z0 - 0.04, CORE_Z0 + 0.04, PID_WALNUT_TIMBER)


def build_floor_2f_slab_and_balustrade(cv: VoxelCanvas) -> None:
    part = "floor_2f_slab"
    # Solid 2F plank deck spanning [-6.52, +6.52] x [-5.24, +5.24], y=3.40..3.64m
    # Lower plaster ceiling face + structural timber joists (y=3.40..3.48), oak planks top (y=3.48..3.64)
    cv.fill(part, CORE_X0, CORE_X1, SLAB_2F_BOT_Y, 3.48, CORE_Z0, CORE_Z1, PID_PLASTER_WARM)
    # Striping oak floor planks on 2F walking surface
    a0, a1 = ix(CORE_X0), ix(CORE_X1)
    c0, c1 = iz(CORE_Z0), iz(CORE_Z1)
    xs = np.arange(a0, a1)[:, None]
    zs = np.arange(c0, c1)[None, :]
    plank_seam = ((zs - c0) % 4 == 0)
    plank_alt = ((xs + (zs // 4) * 3) % 7 < 3)
    top_pid = np.where(plank_seam, PID_WALNUT_TIMBER, np.where(plank_alt, PID_OAK_MID, PID_OAK_LIGHT))
    for y_i in range(iy(3.48), iy(FLOOR_2F_Y)):
        cv.vox[a0:a1, y_i, c0:c1] = top_pid
        cv.owner[a0:a1, y_i, c0:c1] = PART_ID[part]
    # Dark oak floor joists on 1F ceiling underside (every ~1.80m, skipping stairwell bay)
    for jx in [-4.80, -3.00, -1.20, 0.60, 4.40]:
        cv.fill(part, jx - 0.10, jx + 0.10, SLAB_2F_BOT_Y, 3.48, INNER_Z0, INNER_Z1, PID_WALNUT_TIMBER)
    # Exterior belt trim along outside edge at y=3.40..3.64 (plus proud pilasters continuous!)
    cv.fill(part, PIL_X0, PIL_X1, SLAB_2F_BOT_Y, FLOOR_2F_Y, PIL_Z0, CORE_Z0, PID_WALNUT_TIMBER)
    cv.fill(part, PIL_X0, PIL_X1, SLAB_2F_BOT_Y, FLOOR_2F_Y, CORE_Z1, PIL_Z1, PID_WALNUT_TIMBER)
    cv.fill(part, PIL_X0, CORE_X0, SLAB_2F_BOT_Y, FLOOR_2F_Y, INNER_Z0, INNER_Z1, PID_WALNUT_TIMBER)
    cv.fill(part, CORE_X1, PIL_X1, SLAB_2F_BOT_Y, FLOOR_2F_Y, INNER_Z0, INNER_Z1, PID_WALNUT_TIMBER)
    # Continuous +X stone chimney collar at y=3.40..3.64
    cv.fill(part, CORE_X1, 6.76, SLAB_2F_BOT_Y, FLOOR_2F_Y, 0.24, 1.68, PID_STONE_COOL_MID)

    # Carve clean Stairwell Cutout: X in [+1.88, +3.64], Z in [-1.32, +2.72]
    cv.carve(CUTOUT_X0, CUTOUT_X1, SLAB_2F_BOT_Y - 0.04, FLOOR_2F_Y + 0.04, CUTOUT_Z0, CUTOUT_Z1)
    # Walnut stairwell trim apron
    cv.fill(part, CUTOUT_X0 - 0.08, CUTOUT_X0, SLAB_2F_BOT_Y, FLOOR_2F_Y, CUTOUT_Z0, CUTOUT_Z1 + 0.08, PID_WALNUT_TIMBER)
    cv.fill(part, CUTOUT_X1, CUTOUT_X1 + 0.08, SLAB_2F_BOT_Y, FLOOR_2F_Y, CUTOUT_Z0, CUTOUT_Z1 + 0.08, PID_WALNUT_TIMBER)
    cv.fill(part, CUTOUT_X0 - 0.08, CUTOUT_X1 + 0.08, SLAB_2F_BOT_Y, FLOOR_2F_Y, CUTOUT_Z1, CUTOUT_Z1 + 0.08, PID_WALNUT_TIMBER)

    # Turned wooden balustrade around stairwell on 2F (y=3.64..4.56)
    rail_top = FLOOR_2F_Y + 0.92
    # Join 2F balustrade newel posts cleanly inward to stair handrail ends at Z=-1.32..-1.24
    cv.fill(part, CUTOUT_X0, STAIR_X0, rail_top - 0.08, rail_top, CUTOUT_Z0, CUTOUT_Z0 + 0.08, PID_WALNUT_TIMBER)
    cv.fill(part, STAIR_X1, CUTOUT_X1, rail_top - 0.08, rail_top, CUTOUT_Z0, CUTOUT_Z0 + 0.08, PID_WALNUT_TIMBER)
    # Corner & mid newel posts (0.12m square, rounded brass finial caps)
    for nx_c, nz_c in [
        (CUTOUT_X0 - 0.08, CUTOUT_Z0),
        (CUTOUT_X0 - 0.08, CUTOUT_Z1),
        (CUTOUT_X1, CUTOUT_Z0),
        (CUTOUT_X1, CUTOUT_Z1),
    ]:
        cv.fill(part, nx_c, nx_c + 0.08, FLOOR_2F_Y, rail_top + 0.08, nz_c, nz_c + 0.08, PID_WALNUT_TIMBER)
        cv.fill(part, nx_c, nx_c + 0.08, rail_top + 0.08, rail_top + 0.12, nz_c, nz_c + 0.08, PID_BRASS_GOLD)
    # Handrail cap beams
    cv.fill(part, CUTOUT_X0 - 0.08, CUTOUT_X0, rail_top - 0.08, rail_top, CUTOUT_Z0, CUTOUT_Z1 + 0.08, PID_WALNUT_TIMBER)
    cv.fill(part, CUTOUT_X1, CUTOUT_X1 + 0.08, rail_top - 0.08, rail_top, CUTOUT_Z0, CUTOUT_Z1 + 0.08, PID_WALNUT_TIMBER)
    cv.fill(part, CUTOUT_X0 - 0.08, CUTOUT_X1 + 0.08, rail_top - 0.08, rail_top, CUTOUT_Z1, CUTOUT_Z1 + 0.08, PID_WALNUT_TIMBER)
    # Vertical turned balusters along West & East & South
    for bz in np.arange(CUTOUT_Z0 + 0.24, CUTOUT_Z1 - 0.04, 0.24):
        cv.fill(part, CUTOUT_X0 - 0.08, CUTOUT_X0, FLOOR_2F_Y, rail_top - 0.08, bz, bz + 0.04, PID_OAK_MID)
        cv.fill(part, CUTOUT_X1, CUTOUT_X1 + 0.08, FLOOR_2F_Y, rail_top - 0.08, bz, bz + 0.04, PID_OAK_MID)
    for bx in np.arange(CUTOUT_X0 + 0.16, CUTOUT_X1 - 0.04, 0.24):
        cv.fill(part, bx, bx + 0.04, FLOOR_2F_Y, rail_top - 0.08, CUTOUT_Z1, CUTOUT_Z1 + 0.08, PID_OAK_MID)


def build_interior_stair(cv: VoxelCanvas) -> None:
    part = "interior_stair"
    # 15 steps along Z from +3.48 (bottom, y=0.12) to -1.32 (top landing edge, y=3.64)
    # Each step tread = 0.32m (8 voxels), rise = 3.52m across 15 treads (slope 36.25 deg <= 37 deg!)
    n_steps = 15
    tread_m = 0.32
    y_bot_min = FLOOR_1F_Y
    for s in range(n_steps):
        z_front = STAIR_Z_START - s * tread_m
        z_back = z_front - tread_m
        # Smooth exact rise mapping so top tread sits at 3.60..3.64 flush below 2F floor
        y_top = round((FLOOR_1F_Y + (s + 1) * (FLOOR_2F_Y - FLOOR_1F_Y) / n_steps) / VS) * VS
        y_top = min(FLOOR_2F_Y - 0.04 if s < n_steps - 1 else FLOOR_2F_Y - 0.04, max(FLOOR_1F_Y + 0.20, y_top))
        y_under = max(FLOOR_1F_Y, y_top - 0.36)
        # Solid stepped carriage & tread planks (inside X=[+2.04, +3.48], inside stringers!)
        cv.fill(part, STAIR_X0 + 0.08, STAIR_X1 - 0.08, y_under, y_top - 0.04, z_back, z_front, PID_OAK_MID)
        cv.fill(part, STAIR_X0 + 0.04, STAIR_X1 - 0.04, y_top - 0.04, y_top, z_back, z_front + 0.04, PID_OAK_LIGHT)
        # Dark walnut step nosing accent
        cv.fill(part, STAIR_X0 + 0.04, STAIR_X1 - 0.04, y_top - 0.04, y_top, z_front, z_front + 0.04, PID_WALNUT_TIMBER)
        # Solid angled stringers on BOTH sides (X=[+1.96,+2.04] and [+3.48,+3.56])
        cv.fill(part, STAIR_X0, STAIR_X0 + 0.08, y_under, y_top + 0.08, z_back, z_front, PID_WALNUT_TIMBER)
        cv.fill(part, STAIR_X1 - 0.08, STAIR_X1, y_under, y_top + 0.08, z_back, z_front, PID_WALNUT_TIMBER)
        # Turned balusters along both open edges (anchored directly into step treads!)
        rail_y0 = y_top - 0.04
        slope_y = FLOOR_1F_Y + (FLOOR_2F_Y - FLOOR_1F_Y) * ((STAIR_Z_START - (0.5 * (z_front + z_back))) / (STAIR_Z_START - STAIR_Z_END))
        rail_y1 = slope_y + 0.88
        if z_back >= CUTOUT_Z1:
            rail_y1 = min(rail_y1, SLAB_2F_BOT_Y - 0.12)
        for sx in (STAIR_X0, STAIR_X1 - 0.08):
            z_mid = 0.5 * (z_front + z_back)
            cv.fill(part, sx + 0.02, sx + 0.06, rail_y0, rail_y1, z_mid - 0.02, z_mid + 0.02, PID_OAK_MID)

    # Continuous diagonal sloped handrail from bottom newels (+3.44) to top newels (-1.28)
    rail_steps = 120
    for rs in range(rail_steps + 1):
        t = rs / float(rail_steps)
        rz = (STAIR_Z_START - 0.04) - t * ((STAIR_Z_START - 0.04) - (STAIR_Z_END + 0.04))
        ry = FLOOR_1F_Y + t * (FLOOR_2F_Y - FLOOR_1F_Y) + 0.88
        if rz >= CUTOUT_Z1 - 0.04:
            ry = min(ry, SLAB_2F_BOT_Y - 0.12)
        for sx in (STAIR_X0, STAIR_X1 - 0.08):
            cv.fill(part, sx, sx + 0.08, ry - 0.08, ry + 0.04, rz - 0.04, rz + 0.04, PID_WALNUT_TIMBER)

    # Bottom newel posts anchored cleanly to floor_1f_base (y=0.12)
    for sx in (STAIR_X0, STAIR_X1 - 0.08):
        cv.fill(part, sx, sx + 0.08, FLOOR_1F_Y, FLOOR_1F_Y + 1.04, STAIR_Z_START - 0.08, STAIR_Z_START, PID_WALNUT_TIMBER)
        cv.fill(part, sx, sx + 0.08, FLOOR_1F_Y + 1.04, FLOOR_1F_Y + 1.08, STAIR_Z_START - 0.08, STAIR_Z_START, PID_BRASS_GOLD)
    # Support post mid-carriage at Z=+0.60 so upper stair looks anchored cleanly to 1F floor!
    for sx in (STAIR_X0, STAIR_X1 - 0.08):
        cv.fill(part, sx, sx + 0.08, FLOOR_1F_Y, 2.08, 0.56, 0.68, PID_WALNUT_TIMBER)


def build_exterior_porch_and_balconies(cv: VoxelCanvas) -> None:
    part = "exterior_porch_balcony"
    # 1. Front +Z Colonnaded Timber Porch Columns (y=0.12..3.40, Z=+5.96..+6.20)
    col_xs = [-5.68, -3.76, -1.64, 1.40, 3.52, 5.44]
    for cx0 in col_xs:
        # Stone plinth base (y=0.12..0.44)
        cv.fill(part, cx0 - 0.04, cx0 + 0.28, FLOOR_1F_Y, 0.44, 5.92, 6.24, PID_STONE_COOL_MID)
        # Sturdy walnut timber column shaft (y=0.44..3.20)
        cv.fill(part, cx0, cx0 + 0.24, 0.44, 3.20, 5.96, 6.20, PID_WALNUT_TIMBER)
        # Carved capital + knee braces supporting balcony header (y=3.20..3.40)
        cv.fill(part, cx0 - 0.08, cx0 + 0.32, 3.20, SLAB_2F_BOT_Y, 5.92, 6.24, PID_OAK_MID)
    # Continuous front porch header beam (y=3.20..3.40, X=[-5.80,+5.80], Z=[+5.96,+6.24])
    cv.fill(part, -5.80, 5.80, 3.24, SLAB_2F_BOT_Y, 5.96, 6.24, PID_WALNUT_TIMBER)
    # Porch end-side walnut railings (closing only X=-5.76 and X=+5.68 sides, front wide open!)
    for sx0 in (-5.76, 5.64):
        cv.fill(part, sx0, sx0 + 0.12, 0.92, 1.00, 5.32, 5.96, PID_WALNUT_TIMBER)
        for rz in np.arange(5.40, 5.92, 0.20):
            cv.fill(part, sx0 + 0.04, sx0 + 0.08, FLOOR_1F_Y, 0.92, rz, rz + 0.04, PID_OAK_MID)

    # 2. 2F SE Plaza-Overlook Balcony (+Z: X=[-5.80,+5.80], Z=[+5.24,+6.28], y=3.40..3.64)
    cv.fill(part, -5.80, 5.80, SLAB_2F_BOT_Y, 3.48, PIL_Z1, 6.28, PID_WALNUT_TIMBER)
    cv.fill(part, -5.80, 5.80, 3.48, FLOOR_2F_Y, PIL_Z1, 6.28, PID_OAK_LIGHT)
    # Balcony end-post & turned balustrade (y=3.64..4.56)
    rail_y = FLOOR_2F_Y + 0.92
    cv.fill(part, -5.80, 5.80, rail_y - 0.08, rail_y, 6.16, 6.28, PID_WALNUT_TIMBER)
    cv.fill(part, -5.80, -5.68, rail_y - 0.08, rail_y, PIL_Z1, 6.28, PID_WALNUT_TIMBER)
    cv.fill(part, 5.68, 5.80, rail_y - 0.08, rail_y, PIL_Z1, 6.28, PID_WALNUT_TIMBER)
    for bx in np.arange(-5.60, 5.64, 0.24):
        cv.fill(part, bx, bx + 0.04, FLOOR_2F_Y, rail_y - 0.08, 6.20, 6.24, PID_OAK_MID)
    for bz in np.arange(5.40, 6.16, 0.24):
        cv.fill(part, -5.76, -5.72, FLOOR_2F_Y, rail_y - 0.08, bz, bz + 0.04, PID_OAK_MID)
        cv.fill(part, 5.72, 5.76, FLOOR_2F_Y, rail_y - 0.08, bz, bz + 0.04, PID_OAK_MID)
    # Balcony corner & center newel finials + colorful flower boxes facing plaza!
    for px0 in [-5.80, -3.76, -1.64, 1.52, 3.64, 5.68]:
        cv.fill(part, px0, px0 + 0.12, FLOOR_2F_Y, rail_y + 0.04, 6.16, 6.28, PID_WALNUT_TIMBER)
        cv.fill(part, px0, px0 + 0.12, rail_y + 0.04, rail_y + 0.08, 6.16, 6.28, PID_BRASS_GOLD)
    for fx0 in [-4.96, -2.96, 2.32, 4.32]:
        cv.fill(part, fx0, fx0 + 1.00, FLOOR_2F_Y + 0.16, FLOOR_2F_Y + 0.36, 6.28, 6.44, PID_OAK_MID)
        cv.fill(part, fx0 + 0.08, fx0 + 0.92, FLOOR_2F_Y + 0.36, FLOOR_2F_Y + 0.44, 6.28, 6.44, PID_LEAF_FOREST)
        for fl_x in np.arange(fx0 + 0.16, fx0 + 0.88, 0.24):
            cv.fill(part, fl_x, fl_x + 0.08, FLOOR_2F_Y + 0.44, FLOOR_2F_Y + 0.52, 6.32, 6.40,
                    PID_FLOWER_PINK if int(round(fl_x * 10)) % 2 == 0 else PID_SUNFLOWER_YELLOW)

    # 3. 2F NW Panoramic Canyon-Overlook Terrace (-Z: X=[-5.80,+6.00], Z=[-6.68,-5.24], 1.44m deep!)
    cv.fill(part, -5.80, 6.00, SLAB_2F_BOT_Y, 3.48, -6.68, PIL_Z0, PID_WALNUT_TIMBER)
    cv.fill(part, -5.80, 6.00, 3.48, FLOOR_2F_Y, -6.68, PIL_Z0, PID_OAK_LIGHT)
    # Heavy diagonal timber support brackets anchored into -Z pilasters (y=2.60..3.40)
    for br_x in [-5.60, -2.96, 0.24, 3.44, 5.76]:
        for s in range(18):
            t = s / 17.0
            by = 2.68 + t * (SLAB_2F_BOT_Y - 2.68)
            bz = PIL_Z0 - t * 1.12
            cv.fill(part, br_x, br_x + 0.16, by - 0.08, by + 0.08, bz - 0.08, bz + 0.08, PID_WALNUT_TIMBER)
    # Canyon terrace perimeter railing & flower boxes
    cv.fill(part, -5.80, 6.00, rail_y - 0.08, rail_y, -6.68, -6.56, PID_WALNUT_TIMBER)
    cv.fill(part, -5.80, -5.68, rail_y - 0.08, rail_y, -6.68, PIL_Z0, PID_WALNUT_TIMBER)
    cv.fill(part, 5.88, 6.00, rail_y - 0.08, rail_y, -6.68, PIL_Z0, PID_WALNUT_TIMBER)
    for bx in np.arange(-5.60, 5.84, 0.24):
        cv.fill(part, bx, bx + 0.04, FLOOR_2F_Y, rail_y - 0.08, -6.64, -6.60, PID_OAK_MID)
    for bz in np.arange(-6.56, -5.36, 0.24):
        cv.fill(part, -5.76, -5.72, FLOOR_2F_Y, rail_y - 0.08, bz, bz + 0.04, PID_OAK_MID)
        cv.fill(part, 5.92, 5.96, FLOOR_2F_Y, rail_y - 0.08, bz, bz + 0.04, PID_OAK_MID)
    for px0 in [-5.80, -2.96, 0.24, 3.44, 5.88]:
        cv.fill(part, px0, px0 + 0.12, FLOOR_2F_Y, rail_y + 0.04, -6.68, -6.56, PID_WALNUT_TIMBER)
        cv.fill(part, px0, px0 + 0.12, rail_y + 0.04, rail_y + 0.08, -6.68, -6.56, PID_BRASS_GOLD)


def build_roof_and_chimney(cv: VoxelCanvas) -> None:
    part = "roof"
    # Sweeping pitched terracotta roof (y >= 7.08 = EAVE_Y, ridge along X at Z=0.00 -> RIDGE_Y=9.56)
    eave_z = 5.84
    roof_x0, roof_x1 = -6.80, 6.80
    # Eave fascia ring & walnut ceiling cornice at y = 7.08..7.20
    cv.fill(part, PIL_X0, PIL_X1, EAVE_Y, EAVE_Y + 0.12, PIL_Z0, PIL_Z1, PID_WALNUT_TIMBER)

    # Vectorized roof slopes + gable triangle walls + half-timber gable struts!
    a0, a1 = ix(roof_x0), ix(roof_x1)
    c0, c1 = iz(-eave_z), iz(eave_z)
    b0, b1 = iy(EAVE_Y), iy(RIDGE_Y + 0.24)
    wall_ax0, wall_ax1 = ix(CORE_X0), ix(CORE_X1)
    pil_ax0, pil_ax1 = ix(PIL_X0), ix(PIL_X1)

    for z_i in range(c0, c1):
        zm = (z_i + 0.5 - OZ) * VS
        az = abs(zm)
        # Roof outer surface height vs Z
        frac = max(0.0, 1.0 - az / eave_z)
        h_top = EAVE_Y + frac * (RIDGE_Y - EAVE_Y)
        iy_top = iy(h_top)
        iy_bot = max(iy(EAVE_Y), iy_top - 6)  # 0.24m thick shingle roof deck
        # Terracotta tile shingle stripe modulation
        shingle_row = int(round(az / 0.28)) % 3
        tile_pid = (
            PID_TERRACOTTA_BRIGHT if shingle_row == 0
            else (PID_TERRACOTTA_MID if shingle_row == 1 else PID_TERRACOTTA_DARK)
        )
        # Apply roof shingle slab across X=[roof_x0..roof_x1]
        for y_i in range(iy_bot, iy_top):
            # Verge boards at -X and +X roof ends + eave edges
            cv.vox[a0:a1, y_i, z_i] = tile_pid
            cv.owner[a0:a1, y_i, z_i] = PART_ID[part]
            cv.vox[a0:a0 + 3, y_i, z_i] = PID_WALNUT_TIMBER
            cv.vox[a1 - 3:a1, y_i, z_i] = PID_WALNUT_TIMBER
        # Alternating tile rib lines along X every 0.40m for hand-crafted terracotta texture
        if iy_top < NY:
            rib_xs = [x_i for x_i in range(a0 + 3, a1 - 3) if (x_i - a0) % 10 < 2]
            if rib_xs:
                cv.vox[rib_xs, iy_top - 1, z_i] = PID_TERRACOTTA_DARK

        # Gable end plaster triangles inside [-6.52..-6.28] & [+6.28..+6.52] when inside CORE_Z0..CORE_Z1
        if iz(CORE_Z0) <= z_i < iz(CORE_Z1):
            g_top = iy_bot
            g_bot = iy(EAVE_Y)
            if g_top > g_bot:
                for gx0, gx1 in [(wall_ax0, ix(INNER_X0)), (ix(INNER_X1), wall_ax1)]:
                    cv.vox[gx0:gx1, g_bot:g_top, z_i] = PID_PLASTER_CREAM
                    cv.owner[gx0:gx1, g_bot:g_top, z_i] = PART_ID[part]
                # Vertical half-timber gable king-post & quarter-posts
                if abs(zm) < 0.10 or abs(abs(zm) - 2.20) < 0.08:
                    cv.vox[pil_ax0:wall_ax0 + 2, g_bot:g_top, z_i] = PID_WALNUT_TIMBER
                    cv.owner[pil_ax0:wall_ax0 + 2, g_bot:g_top, z_i] = PART_ID[part]
                    cv.vox[wall_ax1 - 2:pil_ax1, g_bot:g_top, z_i] = PID_WALNUT_TIMBER
                    cv.owner[wall_ax1 - 2:pil_ax1, g_bot:g_top, z_i] = PART_ID[part]

    # Walnut ridge beam + brass ridge finials along Z=0
    cv.fill(part, roof_x0, roof_x1, RIDGE_Y - 0.08, RIDGE_Y + 0.16, -0.16, 0.16, PID_WALNUT_TIMBER)
    for fx in (-6.64, 0.00, 6.64):
        cv.fill(part, fx - 0.08, fx + 0.08, RIDGE_Y + 0.16, RIDGE_Y + 0.40, -0.08, 0.08, PID_BRASS_GOLD)

    # Charming Roof Dormers (+Z 3 dormers, -Z 2 dormers)
    def add_dormer(cx: float, side_sgn: float) -> None:
        dz_in = side_sgn * 2.20
        dz_out = side_sgn * 4.40
        z_a, z_b = min(dz_in, dz_out), max(dz_in, dz_out)
        dy_base = EAVE_Y + (1.0 - abs(dz_out) / eave_z) * (RIDGE_Y - EAVE_Y)
        dy_wall_top = dy_base + 1.00
        # Dormer cheeks + warm front window box
        cv.fill(part, cx - 0.64, cx + 0.64, dy_base, dy_wall_top, z_a, z_b, PID_PLASTER_CREAM)
        # Dormer front window glow accent (terracotta/amber warm window)
        z_face0 = z_b - 0.08 if side_sgn > 0 else z_a
        z_face1 = z_b if side_sgn > 0 else z_a + 0.08
        cv.fill(part, cx - 0.36, cx + 0.36, dy_base + 0.24, dy_wall_top - 0.16, z_face0, z_face1, PID_BAKERY_AMBER)
        cv.fill(part, cx - 0.04, cx + 0.04, dy_base + 0.24, dy_wall_top - 0.16, z_face0, z_face1, PID_WALNUT_TIMBER)
        # Mini pitched dormer gable roof
        for step in range(18):
            h = step * 0.04
            w = max(0.08, 0.80 - step * 0.04)
            cv.fill(part, cx - w, cx + w, dy_wall_top + h, dy_wall_top + h + 0.08, z_a - 0.08, z_b + 0.08, PID_TERRACOTTA_MID)

    for d_cx in (-3.80, 0.00, 3.80):
        add_dormer(d_cx, +1.0)
    for d_cx in (-3.00, 3.00):
        add_dormer(d_cx, -1.0)

    # Tall Stone Chimney rising through +X roof slope (X=[+5.96,+6.76], Z=[+0.24,+1.68], y=7.08..9.80)
    cv.fill(part, 5.96, 6.76, EAVE_Y, 9.64, 0.24, 1.68, PID_STONE_COOL_MID)
    for yb in np.arange(EAVE_Y + 0.24, 9.52, 0.48):
        cv.fill(part, 5.96, 6.76, yb, yb + 0.08, 0.24, 1.68, PID_STONE_GROUT_DARK)
    # Stepped chimney cap collar + recessed dark soot flue at top (y=9.64..9.80)
    cv.fill(part, 5.88, 6.84, 9.60, 9.72, 0.16, 1.76, PID_PAVER_MID)
    cv.fill(part, 5.96, 6.76, 9.72, 9.80, 0.24, 1.68, PID_STONE_COOL_MID)
    cv.fill(part, 6.12, 6.60, 9.68, 9.80, 0.48, 1.44, PID_SLATE_CHARCOAL)


def strip_tiny_splinters(cv: VoxelCanvas, min_component_voxels: int = 16) -> int:
    """Remove any tiny disconnected voxel specks outside major structural components."""
    occ = cv.vox >= 0
    visited = np.zeros_like(occ, dtype=bool)
    stripped = 0
    sx, sy, sz = occ.shape
    coords = np.argwhere(occ)
    # Use fast numpy flood via explicit queue
    for start in coords:
        x0, y0, z0 = int(start[0]), int(start[1]), int(start[2])
        if visited[x0, y0, z0]:
            continue
        q = deque([(x0, y0, z0)])
        visited[x0, y0, z0] = True
        comp = [(x0, y0, z0)]
        while q:
            cx, cy, cz = q.popleft()
            for dx, dy, dz in ((1,0,0),(-1,0,0),(0,1,0),(0,-1,0),(0,0,1),(0,0,-1)):
                nx_, ny_, nz_ = cx + dx, cy + dy, cz + dz
                if 0 <= nx_ < sx and 0 <= ny_ < sy and 0 <= nz_ < sz:
                    if occ[nx_, ny_, nz_] and not visited[nx_, ny_, nz_]:
                        visited[nx_, ny_, nz_] = True
                        q.append((nx_, ny_, nz_))
                        comp.append((nx_, ny_, nz_))
        if len(comp) < min_component_voxels:
            for rx, ry, rz in comp:
                cv.vox[rx, ry, rz] = -1
                cv.owner[rx, ry, rz] = -1
            stripped += len(comp)
    return stripped


def verify_invariants(cv: VoxelCanvas) -> dict[str, Any]:
    """Check disjointness, grounded min_y==0.0, door walkability, window transparency, and stair headroom."""
    union_vox = int(np.sum(cv.vox >= 0))
    part_sum = 0
    for pidx in range(len(PARTS_ORDER)):
        cnt = int(np.sum(cv.owner == pidx))
        assert cnt > 0, f"Part {PARTS_ORDER[pidx]} has zero voxels!"
        part_sum += cnt
    assert part_sum == union_vox, f"Part sum {part_sum} != union {union_vox}"

    ys = np.where(cv.vox >= 0)[1]
    min_y_m = float(ys.min()) * VS
    assert abs(min_y_m) < 1e-6, f"Building min_y_m={min_y_m}, expected 0.0"

    # Door air checks (center strip clear floor-to-lintel!)
    # 1F Front Door: X in [-1.00, +1.00], Y in [0.20, 2.52], Z in [+4.80, +5.50]
    assert np.all(cv.vox[ix(-1.00):ix(1.00), iy(0.20):iy(2.52), iz(4.80):iz(5.50)] < 0), "1F Front door blocked!"
    # 2F Balcony Door: X in [-0.88, +0.88], Y in [3.72, 6.08], Z in [+4.80, +5.50]
    assert np.all(cv.vox[ix(-0.88):ix(0.88), iy(3.72):iy(6.08), iz(4.80):iz(5.50)] < 0), "2F Balcony door blocked!"
    # 2F Terrace Door: X in [+4.24, +5.48], Y in [3.72, 6.08], Z in [-5.50, -4.80]
    assert np.all(cv.vox[ix(4.24):ix(5.48), iy(3.72):iy(6.08), iz(-5.50):iz(-4.80)] < 0), "2F Terrace door blocked!"

    # Window transparency check (>= 82% pure air across every window opening!)
    for win in WINDOWS_1F + WINDOWS_2F:
        u0, u1 = win["u0"] + 0.08, win["u1"] - 0.08
        y0, y1 = win["y0"] + 0.08, win["y1"] - 0.08
        if win["side"] == "-Z":
            sl = cv.vox[ix(u0):ix(u1), iy(y0):iy(y1), iz(CORE_Z0):iz(INNER_Z0)]
        elif win["side"] == "+Z":
            sl = cv.vox[ix(u0):ix(u1), iy(y0):iy(y1), iz(INNER_Z1):iz(CORE_Z1)]
        elif win["side"] == "-X":
            sl = cv.vox[ix(CORE_X0):ix(INNER_X0), iy(y0):iy(y1), iz(u0):iz(u1)]
        else:
            sl = cv.vox[ix(INNER_X1):ix(CORE_X1), iy(y0):iy(y1), iz(u0):iz(u1)]
        air_frac = float(np.mean(sl < 0))
        assert air_frac >= 0.80, f"Window {win['id']} air_frac={air_frac:.3f} < 0.80!"

    # Stair slope & headroom check
    slope_deg = math.degrees(math.atan2(FLOOR_2F_Y - FLOOR_1F_Y, STAIR_Z_START - STAIR_Z_END))
    assert slope_deg <= 37.0, f"Stair slope {slope_deg:.2f} > 37 deg!"
    # Min headroom under floor_2f_slab at Z = CUTOUT_Z1 (2.72m)
    y_stair_at_cutout = FLOOR_1F_Y + (FLOOR_2F_Y - FLOOR_1F_Y) * ((STAIR_Z_START - CUTOUT_Z1) / (STAIR_Z_START - STAIR_Z_END))
    headroom_m = SLAB_2F_BOT_Y - y_stair_at_cutout
    assert headroom_m >= 2.60, f"Stair headroom {headroom_m:.3f}m < 2.60m!"

    return {
        "union_voxels": union_vox,
        "part_sum_voxels": part_sum,
        "disjoint_exact": True,
        "min_y_m": round(min_y_m, 4),
        "stair_slope_deg": round(slope_deg, 2),
        "stair_min_headroom_m": round(headroom_m, 3),
        "windows_verified_open_air": len(WINDOWS_1F) + len(WINDOWS_2F),
        "doors_verified_clear": 3,
    }


def _box_entry(bid: str, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, extra: dict[str, Any] | None = None) -> dict[str, Any]:
    out: dict[str, Any] = {
        "id": bid,
        "center": [round(0.5 * (x0 + x1), 4), round(0.5 * (y0 + y1), 4), round(0.5 * (z0 + z1), 4)],
        "size": [round(x1 - x0, 4), round(y1 - y0, 4), round(z1 - z0, 4)],
    }
    if extra:
        out.update(extra)
    return out


def rot_xz(lx: float, lz: float, yaw_deg: float) -> tuple[float, float]:
    r = math.radians(yaw_deg)
    return lx * math.cos(r) + lz * math.sin(r), -lx * math.sin(r) + lz * math.cos(r)


def build_tavern_spec(parts_meta: dict[str, dict[str, Any]], inv: dict[str, Any]) -> dict[str, Any]:
    yaw = WORLD_POSE["yaw_deg"]
    wx, wy, wz = WORLD_POSE["x"], WORLD_POSE["y"], WORLD_POSE["z"]
    cx_off, cz_off = rot_xz(CHIMNEY_TOP_LOCAL[0], CHIMNEY_TOP_LOCAL[2], yaw)
    chimney_world = [round(wx + cx_off, 4), round(wy + CHIMNEY_TOP_LOCAL[1], 4), round(wz + cz_off, 4)]

    # Split wall colliders around doorways (full solid walls on 1F & 2F)
    wall_colliders = [
        # 1F North (-Z) full solid X=[-6.52,+6.52]
        _box_entry("w_1f_north", CORE_X0, CORE_X1, FLOOR_1F_Y, SLAB_2F_BOT_Y, CORE_Z0, INNER_Z0),
        # 1F South (+Z) split around Front Door X=[-1.20,+1.20]
        _box_entry("w_1f_south_l", CORE_X0, -1.20, FLOOR_1F_Y, SLAB_2F_BOT_Y, INNER_Z1, CORE_Z1),
        _box_entry("w_1f_south_r", 1.20, CORE_X1, FLOOR_1F_Y, SLAB_2F_BOT_Y, INNER_Z1, CORE_Z1),
        # 1F West & East full solid Z=[-5.00,+5.00]
        _box_entry("w_1f_west", CORE_X0, INNER_X0, FLOOR_1F_Y, SLAB_2F_BOT_Y, INNER_Z0, INNER_Z1),
        _box_entry("w_1f_east", INNER_X1, CORE_X1, FLOOR_1F_Y, SLAB_2F_BOT_Y, INNER_Z0, INNER_Z1),
        # 2F North (-Z) split around Canyon Terrace Door X=[+4.16,+5.56]
        _box_entry("w_2f_north_l", CORE_X0, 4.16, FLOOR_2F_Y, EAVE_Y, CORE_Z0, INNER_Z0),
        _box_entry("w_2f_north_r", 5.56, CORE_X1, FLOOR_2F_Y, EAVE_Y, CORE_Z0, INNER_Z0),
        # 2F South (+Z) split around Balcony Door X=[-1.00,+1.00]
        _box_entry("w_2f_south_l", CORE_X0, -1.00, FLOOR_2F_Y, EAVE_Y, INNER_Z1, CORE_Z1),
        _box_entry("w_2f_south_r", 1.00, CORE_X1, FLOOR_2F_Y, EAVE_Y, INNER_Z1, CORE_Z1),
        # 2F West & East full solid Z=[-5.00,+5.00]
        _box_entry("w_2f_west", CORE_X0, INNER_X0, FLOOR_2F_Y, EAVE_Y, INNER_Z0, INNER_Z1),
        _box_entry("w_2f_east", INNER_X1, CORE_X1, FLOOR_2F_Y, EAVE_Y, INNER_Z0, INNER_Z1),
    ]

    # Floor slabs split cleanly around stairwell cutout (X=[+1.88,+3.64], Z=[-1.32,+2.72])
    floor_colliders = [
        _box_entry("floor_1f_hall", CORE_X0, CORE_X1, 0.00, FLOOR_1F_Y, CORE_Z0, CORE_Z1),
        _box_entry("floor_1f_porch", -5.80, 5.80, 0.00, FLOOR_1F_Y, CORE_Z1, 6.28),
        _box_entry("floor_2f_west", CORE_X0, CUTOUT_X0, SLAB_2F_BOT_Y, FLOOR_2F_Y, CORE_Z0, CORE_Z1),
        _box_entry("floor_2f_east", CUTOUT_X1, CORE_X1, SLAB_2F_BOT_Y, FLOOR_2F_Y, CORE_Z0, CORE_Z1),
        _box_entry("floor_2f_north", CUTOUT_X0, CUTOUT_X1, SLAB_2F_BOT_Y, FLOOR_2F_Y, CORE_Z0, CUTOUT_Z0),
        _box_entry("floor_2f_south", CUTOUT_X0, CUTOUT_X1, SLAB_2F_BOT_Y, FLOOR_2F_Y, CUTOUT_Z1, CORE_Z1),
    ]

    # Balcony walkable pads & perimeter guardrails
    balcony_pads = [
        _box_entry("balc_2f_se_plaza", -5.80, 5.80, SLAB_2F_BOT_Y, FLOOR_2F_Y, CORE_Z1, 6.28),
        _box_entry("balc_2f_nw_canyon", -5.80, 6.00, SLAB_2F_BOT_Y, FLOOR_2F_Y, -6.68, CORE_Z0),
    ]
    balcony_guardrails = [
        # SE Plaza balcony perimeter
        _box_entry("bgr_se_front", -5.80, 5.80, FLOOR_2F_Y, FLOOR_2F_Y + 1.00, 6.16, 6.28),
        _box_entry("bgr_se_west", -5.80, -5.68, FLOOR_2F_Y, FLOOR_2F_Y + 1.00, CORE_Z1, 6.28),
        _box_entry("bgr_se_east", 5.68, 5.80, FLOOR_2F_Y, FLOOR_2F_Y + 1.00, CORE_Z1, 6.28),
        # NW Canyon terrace perimeter
        _box_entry("bgr_nw_back", -5.80, 6.00, FLOOR_2F_Y, FLOOR_2F_Y + 1.00, -6.68, -6.56),
        _box_entry("bgr_nw_west", -5.80, -5.68, FLOOR_2F_Y, FLOOR_2F_Y + 1.00, -6.68, CORE_Z0),
        _box_entry("bgr_nw_east", 5.88, 6.00, FLOOR_2F_Y, FLOOR_2F_Y + 1.00, -6.68, CORE_Z0),
        # 1F Porch side railings (leave front open)
        _box_entry("bgr_1f_porch_w", -5.76, -5.64, FLOOR_1F_Y, FLOOR_1F_Y + 1.00, 5.32, 6.04),
        _box_entry("bgr_1f_porch_e", 5.64, 5.76, FLOOR_1F_Y, FLOOR_1F_Y + 1.00, 5.32, 6.04),
    ]

    # Front porch entrance ramp + exterior columns blockers (solid 1F porch columns so player walks neatly around them!)
    for idx_c, cx0 in enumerate([-5.68, -3.76, -1.64, 1.40, 3.52, 5.44]):
        wall_colliders.append(_box_entry(f"porch_col_{idx_c}", cx0, cx0 + 0.24, FLOOR_1F_Y, SLAB_2F_BOT_Y, 5.96, 6.20))

    camera_blockers = [
        _box_entry("cb_north", PIL_X0, PIL_X1, 0.00, RIDGE_Y, PIL_Z0, INNER_Z0),
        _box_entry("cb_south", PIL_X0, PIL_X1, 0.00, RIDGE_Y, INNER_Z1, PIL_Z1),
        _box_entry("cb_west", PIL_X0, INNER_X0, 0.00, RIDGE_Y, INNER_Z0, INNER_Z1),
        _box_entry("cb_east", INNER_X1, PIL_X1, 0.00, RIDGE_Y, INNER_Z0, INNER_Z1),
    ]

    return {
        "building_id": "plaza_house_02",
        "asset_id": "b_grand_tavern_r24",
        "world_pose": WORLD_POSE,
        "outer_size_m": [13.60, 9.80, 12.96],
        "wall_outer_size_m": [13.20, 9.80, 10.64],
        "inner_size_m": [12.56, 3.28, 10.00],
        "floor_1f_y_local": FLOOR_1F_Y,
        "floor_2f_y_local": FLOOR_2F_Y,
        "eave_y_local": EAVE_Y,
        "chimney_top_local": CHIMNEY_TOP_LOCAL,
        "chimney_top_world": chimney_world,
        "recommended_cam_dist": 6.2,
        "recommended_cam_pitch": -36.0,
        "recommended_cam_fov": 48.0,
        "room_titles": {
            "floor_1f": "晨风大酒馆 · 1F 大厅与吧台",
            "floor_2f": "晨风大酒馆 · 2F 客房与峡谷露台",
        },
        "inner_bounds_local": {
            "x0": INNER_X0,
            "x1": INNER_X1,
            "z0": INNER_Z0,
            "z1": INNER_Z1,
        },
        "balcony_zones_local": [
            {"id": "se_plaza", "x0": -5.80, "x1": 5.80, "y0": 3.55, "y1": 6.80, "z0": CORE_Z1, "z1": 6.28},
            {"id": "nw_canyon", "x0": -5.80, "x1": 6.00, "y0": 3.55, "y1": 6.80, "z0": -6.68, "z1": CORE_Z0},
        ],
        "stairwell_cutout_local": {
            "x0": CUTOUT_X0,
            "x1": CUTOUT_X1,
            "z0": CUTOUT_Z0,
            "z1": CUTOUT_Z1,
        },
        "parts": parts_meta,
        "floor_colliders_local": floor_colliders,
        "wall_colliders_local": wall_colliders,
        "balcony_pads_local": balcony_pads,
        "balcony_guardrails_local": balcony_guardrails,
        "exterior_ramps_local": [
            {
                "id": "front_porch_ramp",
                "p0": [0.0, 0.0, 6.68],
                "p1": [0.0, FLOOR_1F_Y, 6.24],
                "width_m": 2.60,
                "p0_lip": 0.14,
                "p1_lip": 0.14,
            }
        ],
        "interior_stair": {
            "p0_local": [2.76, FLOOR_1F_Y, STAIR_Z_START],
            "p1_local": [2.76, FLOOR_2F_Y, STAIR_Z_END],
            "width_m": STAIR_W,
            "p0_lip": 0.18,
            "p1_lip": 0.18,
            "open_rail_sides": [-1.0, 1.0],
            "guardrails_local": [
                _box_entry("sw_gr_west", CUTOUT_X0 - 0.08, CUTOUT_X0, FLOOR_2F_Y, FLOOR_2F_Y + 1.00, CUTOUT_Z0, CUTOUT_Z1 + 0.08),
                _box_entry("sw_gr_east", CUTOUT_X1, CUTOUT_X1 + 0.08, FLOOR_2F_Y, FLOOR_2F_Y + 1.00, CUTOUT_Z0, CUTOUT_Z1 + 0.08),
                _box_entry("sw_gr_south", CUTOUT_X0 - 0.08, CUTOUT_X1 + 0.08, FLOOR_2F_Y, FLOOR_2F_Y + 1.00, CUTOUT_Z1, CUTOUT_Z1 + 0.08),
            ],
        },
        "doors": [
            {
                "id": "door_1f_front",
                "floor_idx": 0,
                "side": "+Z",
                "hinge_local": [-1.20, FLOOR_1F_Y, 5.12],
                "leaf_size": [2.40, 2.52, 0.08],
                "swing_deg": 95.0,
                "trigger_center_local": [0.0, FLOOR_1F_Y + 1.26, 5.12],
                "trigger_size_local": [3.00, 2.52, 3.20],
            },
            {
                "id": "door_2f_front_balcony",
                "floor_idx": 1,
                "side": "+Z",
                "hinge_local": [-1.00, FLOOR_2F_Y, 5.12],
                "leaf_size": [2.00, 2.56, 0.08],
                "swing_deg": 95.0,
                "trigger_center_local": [0.0, FLOOR_2F_Y + 1.28, 5.12],
                "trigger_size_local": [2.60, 2.56, 3.20],
            },
            {
                "id": "door_2f_canyon_terrace",
                "floor_idx": 1,
                "side": "-Z",
                "hinge_local": [4.16, FLOOR_2F_Y, -5.12],
                "leaf_size": [1.40, 2.56, 0.08],
                "swing_deg": 95.0,
                "trigger_center_local": [4.86, FLOOR_2F_Y + 1.28, -5.12],
                "trigger_size_local": [2.10, 2.56, 3.20],
            },
        ],
        "camera_blocker_boxes_local": camera_blockers,
        "windows": WINDOWS_1F + WINDOWS_2F,
        "verified_invariants": inv,
    }


def main() -> int:
    palette = vmc.load_palette()
    cv = VoxelCanvas()

    print("[build_grand_tavern_r24] Building floor 1F base & porch...")
    build_floor_1f(cv)
    print("[build_grand_tavern_r24] Building 1F & 2F walls...")
    _build_wall_shell(cv, 0)
    _build_wall_shell(cv, 1)
    for win in WINDOWS_1F:
        _carve_window_with_mullions(cv, win, 0)
    for win in WINDOWS_2F:
        _carve_window_with_mullions(cv, win, 1)
    _carve_doors(cv)
    print("[build_grand_tavern_r24] Building 2F slab, stairwell, stairs, porches & roof...")
    build_floor_2f_slab_and_balustrade(cv)
    build_interior_stair(cv)
    build_exterior_porch_and_balconies(cv)
    build_roof_and_chimney(cv)

    stripped = strip_tiny_splinters(cv, min_component_voxels=16)
    print(f"[build_grand_tavern_r24] Stripped tiny splinters: {stripped}")

    inv = verify_invariants(cv)
    print(f"[build_grand_tavern_r24] Invariants PASSED: {inv}")

    out_dir = PROJECT_ROOT / "godot_project" / "assets" / "round24_grand" / "buildings_hollow" / "b_grand_tavern_r24"
    out_dir.mkdir(parents=True, exist_ok=True)

    parts_meta: dict[str, dict[str, Any]] = {}
    for pname in PARTS_ORDER:
        pidx = PART_ID[pname]
        part_vox = np.where(cv.owner == pidx, cv.vox, np.int16(-1))
        glb_path = out_dir / f"{pname}.glb"
        meta = vmc.build_and_export_voxel_glb(
            part_vox,
            glb_path,
            f"b_grand_tavern_r24_{pname}",
            palette=palette,
            voxel_size_m=VS,
            origin_voxel=(float(OX), float(OY), float(OZ)),
            greedy=True,
        )
        val = vmc.validate_voxel_glb(glb_path, palette)
        assert val["out_of_palette"] == 0, f"{pname}.glb out_of_palette={val['out_of_palette']}"
        parts_meta[pname] = {
            "glb_path": f"res://assets/round24_grand/buildings_hollow/b_grand_tavern_r24/{pname}.glb",
            "voxel_count": int(meta["voxel_count"]),
            "triangles": int(val["triangles"]),
            "vertices": int(val["vertices"]),
            "aabb_min": val["min"],
            "aabb_max": val["max"],
            "out_of_palette": int(val["out_of_palette"]),
        }
        print(f"  Exported {pname}.glb: vox={meta['voxel_count']}, tris={val['triangles']}, min={val['min']}, max={val['max']}")

    # Merge with unchanged Round 23 b_house_04_r23
    r23_spec_path = PROJECT_ROOT / "deliverables" / "round23" / "hollow_geometry_spec.json"
    r23_spec = json.loads(r23_spec_path.read_text(encoding="utf-8"))
    b_house_04 = r23_spec["buildings"]["b_house_04_r23"]

    spec_out = {
        "schema_version": "r24_grand_tavern_v1",
        "voxel_size_m": VS,
        "buildings": {
            "b_grand_tavern_r24": build_tavern_spec(parts_meta, inv),
            "b_house_04_r23": b_house_04,
        },
    }

    deliv_path = PROJECT_ROOT / "deliverables" / "round24" / "hollow_geometry_spec_r24.json"
    deliv_path.parent.mkdir(parents=True, exist_ok=True)
    deliv_path.write_text(json.dumps(spec_out, indent=2, ensure_ascii=False), encoding="utf-8")

    data_path = PROJECT_ROOT / "godot_project" / "data" / "round24" / "hollow_geometry_spec_r24.json"
    data_path.parent.mkdir(parents=True, exist_ok=True)
    data_path.write_text(json.dumps(spec_out, indent=2, ensure_ascii=False), encoding="utf-8")

    print(f"[build_grand_tavern_r24] Wrote specs:\n  {deliv_path}\n  {data_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
