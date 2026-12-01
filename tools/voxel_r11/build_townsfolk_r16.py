#!/usr/bin/env python3
"""Procedural Fine Voxel Townsfolk Pack Builder for Windbell Hamlet (Round 16, Phase 1A).

Generates 6 lightweight, high-recognizability 0.04m voxel townsfolk NPCs using
voxel_mesh_core.py (Greedy Meshing + 4-level Cavity AO + fixed 56-color Palette v5),
strictly enforcing:
  - VOXEL_SIZE_M = 0.04
  - out_of_palette == 0
  - max_srgb <= 230 (uses skin_warm/skin_shadow/cheek_blush instead of >230 skin tones)
  - triangles <= 6,500 per NPC
  - facing +Z in Godot (-Y in Blender), bottom grounded at y = 0.0, X/Z centered on body axis
  - single 6-connected voxel component (no floating pixels), clearly separated left/right legs & arms
  - companion .meta.json files in godot_project/assets/voxel_r11/npcs/
  - Blender 5.2.1 EEVEE bright-studio audit sheet at:
      deliverables/round16_free_cam_mondstadt/r16_townsfolk_audit.png

Usage:
    python tools/voxel_r11/build_townsfolk_r16.py --audit-render
    python tools/voxel_r11/build_townsfolk_r16.py --only npc_guard_vox
"""

from __future__ import annotations

import argparse
import json
import math
import shutil
import subprocess
import sys
import time
from collections import deque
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
MAX_TRIS_LIMIT = 6500
PALETTE_JSON_PATH = TOOLS_DIR / "palette_v5.json"
NPCS_OUT_DIR = PROJECT_ROOT / "godot_project" / "assets" / "voxel_r11" / "npcs"
AUDIT_PNG_PATH = PROJECT_ROOT / "deliverables" / "round16_free_cam_mondstadt" / "r16_townsfolk_audit.png"
TMP_WORK_ROOT = PROJECT_ROOT / "_tmp_r16_townsfolk"
DEFAULT_BLENDER_EXE = Path(r"E:\Blender\blender-5.2.1-windows-x64\blender.exe")


def _clamp_slice(a: int, b: int, limit: int) -> tuple[int, int]:
    lo = max(0, int(a))
    hi = min(limit, int(b))
    return lo, max(lo, hi)


class TownNPCVoxelCanvas:
    """NumPy-backed 0.04m JRPG character sculptor with symmetry, chamfering, and 6-connectivity checks."""

    def __init__(self, w: int, h: int, d: int, palette: PaletteV5, *, cx: int | None = None, cz: int | None = None) -> None:
        self.w = int(w)
        self.h = int(h)
        self.d = int(d)
        self.palette = palette
        self.grid = np.full((self.w, self.h, self.d), -1, dtype=np.int16)
        self.cx = int(cx if cx is not None else self.w // 2)
        self.cz = int(cz if cz is not None else self.d // 2)

    def c(self, name: str | int) -> int:
        if isinstance(name, int):
            return name
        return self.palette.id_of(name)

    def set(self, dx: int, y: int, dz: int, color: str | int) -> None:
        x = self.cx + int(dx)
        z = self.cz + int(dz)
        yy = int(y)
        if 0 <= x < self.w and 0 <= yy < self.h and 0 <= z < self.d:
            self.grid[x, yy, z] = self.c(color)

    def set_sym(self, dx: int, y: int, dz: int, color: str | int) -> None:
        self.set(dx, y, dz, color)
        if dx != 0:
            self.set(-dx, y, dz, color)

    def get(self, dx: int, y: int, dz: int) -> int:
        x = self.cx + int(dx)
        z = self.cz + int(dz)
        yy = int(y)
        if 0 <= x < self.w and 0 <= yy < self.h and 0 <= z < self.d:
            return int(self.grid[x, yy, z])
        return -1

    def fill_rel(self, dx0: int, y0: int, dz0: int, dx1: int, y1: int, dz1: int, color: str | int) -> None:
        """Inclusive-exclusive box in center-relative coordinates (dx0..dx1, y0..y1, dz0..dz1)."""
        pid = self.c(color)
        ax0, ax1 = _clamp_slice(self.cx + dx0, self.cx + dx1, self.w)
        ay0, ay1 = _clamp_slice(y0, y1, self.h)
        az0, az1 = _clamp_slice(self.cz + dz0, self.cz + dz1, self.d)
        if ax0 < ax1 and ay0 < ay1 and az0 < az1:
            self.grid[ax0:ax1, ay0:ay1, az0:az1] = pid

    def carve_rel(self, dx0: int, y0: int, dz0: int, dx1: int, y1: int, dz1: int) -> None:
        self.fill_rel(dx0, y0, dz0, dx1, y1, dz1, -1)

    def fill_chamfer_box(
        self,
        dx_min: int,
        dx_max: int,
        y0: int,
        y1: int,
        dz_min: int,
        dz_max: int,
        color: str | int,
        *,
        bevel_xz: bool = True,
        bevel_top: bool = False,
        bevel_bottom: bool = False,
    ) -> None:
        """Fill inclusive [dx_min..dx_max] x [y0..y1) x [dz_min..dz_max] with optional edge chamfering."""
        pid = self.c(color)
        for y in range(y0, y1):
            for dx in range(dx_min, dx_max + 1):
                for dz in range(dz_min, dz_max + 1):
                    on_x = dx in (dx_min, dx_max)
                    on_z = dz in (dz_min, dz_max)
                    if bevel_xz and on_x and on_z:
                        continue
                    if bevel_top and y == y1 - 1 and (on_x or on_z):
                        continue
                    if bevel_bottom and y == y0 and (on_x or on_z):
                        continue
                    self.set(dx, y, dz, pid)

    def draw_line_6conn(
        self,
        p0: tuple[float, float, float],
        p1: tuple[float, float, float],
        color: str | int,
        *,
        radius: float = 0.0,
    ) -> None:
        """Draw a guaranteed 6-connected line in center-relative voxel coordinates."""
        pid = self.c(color)
        dist = math.sqrt((p1[0] - p0[0]) ** 2 + (p1[1] - p0[1]) ** 2 + (p1[2] - p0[2]) ** 2)
        steps = max(2, int(math.ceil(dist * 3.0)) + 1)
        prev: tuple[int, int, int] | None = None
        ir = int(math.ceil(radius))

        def stamp(cx0: int, cy0: int, cz0: int) -> None:
            if radius <= 0.4:
                self.set(cx0, cy0, cz0, pid)
                return
            for ox in range(-ir, ir + 1):
                for oy in range(-ir, ir + 1):
                    for oz in range(-ir, ir + 1):
                        if ox * ox + oy * oy + oz * oz <= radius * radius + 0.2:
                            self.set(cx0 + ox, cy0 + oy, cz0 + oz, pid)

        for i in range(steps):
            t = i / (steps - 1)
            cur = (
                int(round(p0[0] + (p1[0] - p0[0]) * t)),
                int(round(p0[1] + (p1[1] - p0[1]) * t)),
                int(round(p0[2] + (p1[2] - p0[2]) * t)),
            )
            if prev is None:
                stamp(*cur)
            else:
                x, y, z = prev
                tx, ty, tz = cur
                while (x, y, z) != (tx, ty, tz):
                    if x != tx:
                        x += 1 if tx > x else -1
                        stamp(x, y, z)
                    if y != ty:
                        y += 1 if ty > y else -1
                        stamp(x, y, z)
                    if z != tz:
                        z += 1 if tz > z else -1
                        stamp(x, y, z)
            prev = cur

    def sculpt_head_jrpg(
        self,
        y_neck: int,
        y_head_bot: int,
        y_head_top: int,
        *,
        half_w: int = 5,
        half_d: int = 4,
        skin_main: str = "skin_warm",
        skin_shd: str = "skin_shadow",
        blush: str | None = "cheek_blush",
        eye_y: int | None = None,
        eye_h: int = 2,
        iris_col: str = "roast_ink",
        brow_col: str | None = None,
        ear_y: int | None = None,
        nose_hint: bool = False,
    ) -> None:
        """Build 11-wide JRPG voxel head with chamfered jawline, neck shadow, ears, and expressive eyes."""
        # Neck
        self.fill_chamfer_box(-1, 1, y_neck, y_head_bot + 1, -1, 1, skin_shd, bevel_xz=False)
        # Main head volume (11x11x9 default)
        self.fill_chamfer_box(
            -half_w,
            half_w,
            y_head_bot,
            y_head_top,
            -half_d,
            half_d,
            skin_main,
            bevel_xz=True,
            bevel_top=True,
            bevel_bottom=True,
        )
        # Tapered chin/jawline shading at bottom row
        for dx in range(-half_w + 1, half_w):
            self.set(dx, y_head_bot, half_d - 1, skin_shd)
            if abs(dx) <= 1:
                self.set(dx, y_head_bot, half_d, skin_shd)

        # Ears protruding slightly on sides
        ey_ear = ear_y if ear_y is not None else (y_head_bot + 3)
        for y in range(ey_ear, ey_ear + 3):
            self.set_sym(half_w + 1, y, 0, skin_shd if y == ey_ear else skin_main)

        # Expressive eyes at dz = half_d (spaced cleanly across dx=±2..±3 with 3-vox nose bridge)
        ey = eye_y if eye_y is not None else (y_head_bot + 3)
        for dy in range(eye_h):
            self.set_sym(3, ey + dy, half_d, "ivory_bone")
            self.set_sym(2, ey + dy, half_d, iris_col)
        if eye_h >= 2:
            self.set_sym(3, ey + eye_h - 1, half_d, "umber_shadow")
            self.set_sym(2, ey + eye_h - 1, half_d, "roast_ink")
            self.set_sym(2, ey, half_d, iris_col)

        if nose_hint:
            self.set(0, ey, half_d, skin_shd)

        if blush is not None:
            self.set_sym(4, ey - 1, half_d, blush)

        if brow_col is not None:
            brow_y = ey + eye_h
            self.set_sym(3, brow_y, half_d, brow_col)
            self.set_sym(2, brow_y, half_d, brow_col)

    def sculpt_separated_legs(
        self,
        *,
        hip_y: int,
        boot_h: int,
        leg_col: str,
        boot_col: str,
        sole_col: str = "umber_shadow",
        cuff_col: str | None = None,
        thigh_col: str | None = None,
        knee_y: int | None = None,
        connect_pelvis: bool = True,
    ) -> None:
        """Build clearly separated left and right legs (3-vox air gap between boots & shins!)."""
        ky = knee_y if knee_y is not None else max(boot_h + 2, hip_y - 2)
        for y in range(0, hip_y):
            if y < boot_h:
                col = sole_col if y == 0 else (cuff_col if (cuff_col and y == boot_h - 1) else boot_col)
                # Boots span dx = ±2..±4 (3-vox wide each, leaving dx = -1, 0, +1 open air!)
                for dx in range(2, 5):
                    z_end = 3 if y <= 2 else 2
                    for dz in range(-1, z_end):
                        self.set_sym(dx, y, dz, col)
            else:
                # Legs span dx = ±2..±3 (leaving 3-vox = 12cm air gap at dx = -1, 0, +1!)
                col = thigh_col if (thigh_col and y >= ky) else leg_col
                for dx in range(2, 4):
                    for dz in range(-1, 2):
                        self.set_sym(dx, y, dz, col)

        if connect_pelvis:
            self.fill_chamfer_box(-3, 3, hip_y, hip_y + 2, -2, 2, thigh_col or leg_col, bevel_xz=True)

    def sculpt_arm_with_gap(
        self,
        side: int,
        *,
        shoulder_dx: int,
        arm_dx: int,
        shoulder_y: int,
        hand_y: int,
        upper_col: str,
        cuff_y: int | None = None,
        cuff_col: str | None = None,
        forearm_col: str = "skin_warm",
        hand_col: str = "skin_warm",
        forward_z: int = 0,
    ) -> None:
        """Attach shoulder cleanly at upper torso while leaving a 1-voxel daylight gap along torso waist."""
        # Shoulder joint bridge (connects torso to arm_dx only at top 3 rows)
        sx0 = min(side * shoulder_dx, side * arm_dx)
        sx1 = max(side * shoulder_dx, side * arm_dx) + 1
        self.fill_rel(sx0, shoulder_y - 2, -1, sx1, shoulder_y + 1, 2, upper_col)

        # Vertical arm column outside torso (dx = side * arm_dx .. side * (arm_dx+1))
        ax_lo = min(side * arm_dx, side * (arm_dx + 1))
        ax_hi = max(side * arm_dx, side * (arm_dx + 1)) + 1
        for y in range(hand_y, shoulder_y):
            if cuff_y is not None and y == cuff_y:
                col = cuff_col or upper_col
            elif cuff_y is not None and y > cuff_y:
                col = upper_col
            elif y >= shoulder_y - 4:
                col = upper_col
            elif y == hand_y:
                col = hand_col
            else:
                col = forearm_col
            z0 = -1 + (forward_z if y <= hand_y + 2 else 0)
            z1 = 2 + (forward_z if y <= hand_y + 2 else 0)
            self.fill_rel(ax_lo, y, z0, ax_hi, y + 1, z1, col)

    def cropped_grid_and_origin(self) -> tuple[np.ndarray, tuple[float, float, float]]:
        """Tightly crop empty outer X/Z/top margins while keeping y=0 grounded and body center at (0, 0, 0)."""
        occ = self.grid >= 0
        xs, ys, zs = np.where(occ)
        if xs.size == 0:
            raise RuntimeError("Empty voxel grid")
        x0, x1 = int(xs.min()), int(xs.max()) + 1
        y1 = int(ys.max()) + 1
        z0, z1 = int(zs.min()), int(zs.max()) + 1
        sub = self.grid[x0:x1, 0:y1, z0:z1].copy()
        ox = (self.cx + 0.5) - x0
        oy = 0.0
        oz = (self.cz + 0.5) - z0
        return sub, (ox, oy, oz)


def check_6_connected(grid: np.ndarray) -> tuple[int, list[int]]:
    """Verify the entire NPC voxel model forms a single 6-connected component (zero floating voxels)."""
    occ = grid >= 0
    total = int(np.sum(occ))
    if total == 0:
        return 0, []
    w, h, d = grid.shape
    visited = np.zeros_like(occ, dtype=bool)
    comp_sizes: list[int] = []
    dirs = ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1))
    xs, ys, zs = np.where(occ)
    for sx, sy, sz in zip(xs.tolist(), ys.tolist(), zs.tolist()):
        if visited[sx, sy, sz]:
            continue
        q = deque([(sx, sy, sz)])
        visited[sx, sy, sz] = True
        cnt = 0
        while q:
            cx0, cy0, cz0 = q.popleft()
            cnt += 1
            for dx, dy, dz in dirs:
                nx, ny, nz = cx0 + dx, cy0 + dy, cz0 + dz
                if 0 <= nx < w and 0 <= ny < h and 0 <= nz < d:
                    if occ[nx, ny, nz] and not visited[nx, ny, nz]:
                        visited[nx, ny, nz] = True
                        q.append((nx, ny, nz))
        comp_sizes.append(cnt)
    return len(comp_sizes), sorted(comp_sizes, reverse=True)


# ---------------------------------------------------------------------------
# 1. npc_guard_vox — 城镇守卫 (~1.76m / 44 vox)
# ---------------------------------------------------------------------------

def build_npc_guard(palette: PaletteV5) -> tuple[TownNPCVoxelCanvas, dict[str, Any]]:
    """Town Guard: slate steel breastplate/pauldrons, crimson/teal cape, open plumed helmet, pouch, spear."""
    vc = TownNPCVoxelCanvas(29, 46, 23, palette, cx=14, cz=11)

    # Separated boots & greaves (y=0..14)
    vc.sculpt_separated_legs(
        hip_y=13,
        boot_h=5,
        leg_col="royal_navy",
        boot_col="walnut_timber",
        sole_col="umber_shadow",
        cuff_col="steel_dark",
        knee_y=9,
    )
    for y in range(5, 10):
        vc.set_sym(3, y, 2, "steel_mid")
        vc.set_sym(2, y, 2, "steel_dark")

    # Armored waist & belt (y=13..16, torso width dx=-4..+4)
    vc.fill_chamfer_box(-4, 4, 13, 15, -2, 2, "royal_navy", bevel_xz=True)
    vc.fill_chamfer_box(-4, 4, 15, 17, -2, 2, "deep_espresso", bevel_xz=True)
    vc.set(0, 15, 2, "brass_gold")
    vc.set(0, 16, 2, "brass_gold")
    # Waist pouch on left hip (+X)
    vc.fill_rel(4, 13, 0, 6, 16, 3, "oak_mid")
    vc.set(5, 15, 2, "brass_gold")

    # Slate-blue-gray breastplate (y=17..26, dx=-4..+4)
    vc.fill_chamfer_box(-4, 4, 17, 26, -2, 2, "steel_mid", bevel_xz=True)
    vc.fill_rel(-2, 18, 2, 3, 25, 4, "steel_mid")
    vc.fill_rel(-1, 19, 3, 2, 24, 4, "silver_steel_hi")
    vc.set(0, 22, 3, "brass_gold")
    vc.set(0, 21, 3, "brass_gold")
    vc.fill_chamfer_box(-3, 3, 25, 27, -2, 2, "steel_dark", bevel_xz=True)

    # Crimson & teal cape draped across shoulders & flowing down back (-Z)
    vc.fill_rel(-4, 24, 2, 5, 26, 3, "crimson_ribbon")
    vc.set(-2, 25, 3, "brass_gold")
    vc.set(2, 25, 3, "brass_gold")
    vc.set(0, 25, 3, "slime_teal")
    for y in range(10, 26):
        w_half = 5 if y < 18 else 4
        z_back = -4 if y < 17 else -3
        for dx in range(-w_half, w_half + 1):
            if y == 10 and abs(dx) == w_half:
                continue
            col = "terracotta_dark" if (dx % 3 == 0 or y == 10) else "crimson_ribbon"
            vc.set(dx, y, z_back, col)
            if y >= 17:
                vc.set(dx, y, -3, col)
            if y == 17:
                vc.set(dx, y, -4, col)
    for dx in range(-4, 5):
        vc.set(dx, 11, -4, "brass_gold" if abs(dx) % 2 == 0 else "crimson_ribbon")

    # Left arm (+X) with clear 1-vox armpit gap (dx=+6..+7 below shoulder!)
    vc.sculpt_arm_with_gap(
        1,
        shoulder_dx=4,
        arm_dx=6,
        shoulder_y=25,
        hand_y=13,
        upper_col="steel_mid",
        cuff_y=16,
        cuff_col="steel_dark",
        forearm_col="steel_mid",
        hand_col="deep_espresso",
    )
    # Pauldron caps
    vc.fill_chamfer_box(5, 7, 23, 26, -2, 2, "steel_mid", bevel_xz=True)
    vc.set(6, 25, 0, "silver_steel_hi")
    vc.set(6, 24, 2, "brass_gold")
    vc.fill_chamfer_box(-7, -5, 23, 26, -2, 2, "steel_mid", bevel_xz=True)
    vc.set(-6, 25, 0, "silver_steel_hi")
    vc.set(-6, 24, 2, "brass_gold")

    # Right arm (-X) reaching forward to grip upright spear at dx=-7, dz=+3
    vc.sculpt_arm_with_gap(
        -1,
        shoulder_dx=4,
        arm_dx=6,
        shoulder_y=25,
        hand_y=17,
        upper_col="steel_mid",
        cuff_y=20,
        cuff_col="steel_dark",
        forearm_col="steel_mid",
        hand_col="deep_espresso",
        forward_z=2,
    )
    vc.set(-7, 18, 3, "deep_espresso")

    # Upright wooden-shaft iron spear held in right hand (dx=-7, dz=+3, y=1..43)
    for y in range(1, 36):
        col = "steel_dark" if y <= 2 else ("oak_mid" if y % 3 == 0 else "oak_light")
        vc.set(-7, y, 3, col)
    vc.fill_rel(-8, 35, 2, -5, 37, 4, "brass_gold")
    vc.set(-7, 34, 2, "crimson_ribbon")
    vc.set(-7, 33, 2, "crimson_ribbon")
    vc.set(-7, 32, 2, "terracotta_dark")
    vc.fill_rel(-8, 37, 3, -5, 40, 4, "steel_mid")
    for y in range(37, 44):
        vc.set(-7, y, 3, "silver_steel_hi")
    vc.set(-8, 38, 3, "steel_dark")
    vc.set(-6, 38, 3, "silver_steel_hi")

    # Head & open-faced plumed helmet (y=26..43 -> 44 vox = 1.76m)
    vc.sculpt_head_jrpg(
        y_neck=26,
        y_head_bot=28,
        y_head_top=38,
        half_w=5,
        half_d=4,
        skin_main="skin_warm",
        skin_shd="skin_shadow",
        blush=None,
        eye_y=31,
        eye_h=2,
        iris_col="royal_navy",
        brow_col="chestnut_dark",
        ear_y=31,
        nose_hint=True,
    )
    vc.fill_rel(-4, 34, 3, 5, 36, 5, "chestnut_dark")
    # Helmet dome framing open face (dx=-5..+5, y=35..41)
    vc.fill_chamfer_box(-5, 5, 35, 41, -5, 4, "steel_mid", bevel_xz=True, bevel_top=True)
    # Re-open crisp front face window (dx=-4..+4, y=29..34, dz=+4)
    vc.fill_rel(-4, 29, 3, 5, 35, 5, "skin_warm")
    vc.set_sym(3, 31, 4, "ivory_bone")
    vc.set_sym(2, 31, 4, "royal_navy")
    vc.set_sym(3, 32, 4, "umber_shadow")
    vc.set_sym(2, 32, 4, "roast_ink")
    vc.set_sym(3, 33, 4, "chestnut_dark")
    vc.set_sym(2, 33, 4, "chestnut_dark")
    vc.set(0, 31, 4, "skin_shadow")
    vc.set(0, 29, 4, "skin_shadow")
    # Silver brow guard & gold centerpiece + cheek guards
    vc.fill_rel(-4, 35, 4, 5, 36, 6, "silver_steel_hi")
    vc.set(0, 35, 5, "brass_gold")
    for y in range(29, 36):
        vc.set_sym(5, y, 2, "steel_mid")
        vc.set_sym(5, y, 1, "steel_dark")
        vc.set_sym(4, y, 3, "steel_mid")
    vc.fill_rel(-4, 29, -5, 5, 35, -3, "steel_dark")
    # Crimson crest plume (y=40..43)
    vc.fill_rel(-1, 40, -2, 2, 42, 3, "brass_gold")
    for dz in range(-4, 3):
        top_y = 44 if dz >= -1 else 43
        bot_y = 41 if dz >= -2 else 39
        for y in range(bot_y, top_y):
            vc.set(0, y, dz, "crimson_ribbon" if (y + dz) % 2 == 0 else "terracotta_bright")
            if dz <= 0 and y >= 41:
                vc.set_sym(1, y, dz, "crimson_ribbon")

    return vc, {
        "display_name": "晨风镇城防卫兵",
        "role": "城镇守卫",
        "target_height_voxels": 44,
    }


# ---------------------------------------------------------------------------
# 2. npc_villager_m_vox — 男工匠/船工 (~1.72m / 43 vox)
# ---------------------------------------------------------------------------

def build_npc_villager_m(palette: PaletteV5) -> tuple[TownNPCVoxelCanvas, dict[str, Any]]:
    """Craftsman / Boatman: rolled-sleeve cream linen shirt, dark leather apron, work boots, flat cap."""
    vc = TownNPCVoxelCanvas(27, 45, 21, palette, cx=13, cz=10)

    # Separated heavy boots & dark work trousers (y=0..13)
    vc.sculpt_separated_legs(
        hip_y=13,
        boot_h=5,
        leg_col="wolf_fur_dark",
        boot_col="walnut_timber",
        sole_col="umber_shadow",
        cuff_col="oak_mid",
        knee_y=9,
    )

    # Slimmer 7-wide cream linen shirt torso (dx=-3..+3, y=13..25)
    vc.fill_chamfer_box(-3, 3, 13, 25, -2, 2, "plaster_cream", bevel_xz=True)
    vc.set(0, 23, 2, "skin_warm")
    vc.set(0, 22, 2, "skin_shadow")
    vc.set_sym(1, 24, 2, "plaster_warm")

    # Thick dark brown leather apron & X-harness (deep_espresso + walnut_timber)
    vc.fill_rel(-2, 15, 2, 3, 22, 4, "deep_espresso")
    vc.fill_rel(-3, 10, 2, 4, 15, 4, "walnut_timber")
    vc.fill_rel(-1, 16, 3, 2, 21, 4, "walnut_timber")
    for y in range(21, 25):
        vc.set_sym(2, y, 2, "deep_espresso")
        vc.set_sym(2, y, -2, "deep_espresso")
    vc.set_sym(2, 21, 3, "brass_gold")
    # Leather belt & brass buckle + hammer on left hip (+X)
    vc.fill_rel(-3, 13, -2, 4, 15, 4, "oak_mid")
    vc.set(0, 14, 3, "brass_gold")
    vc.draw_line_6conn((-2, 24, -2), (2, 15, -2), "deep_espresso")
    vc.draw_line_6conn((2, 24, -2), (-2, 15, -2), "deep_espresso")
    vc.fill_rel(4, 11, 0, 5, 16, 2, "oak_light")
    vc.fill_rel(3, 15, -1, 6, 17, 3, "steel_mid")

    # Rolled-sleeve arms with crisp 1-vox armpit air gap (arm_dx=5, shoulder_dx=3!)
    for side in (-1, 1):
        vc.sculpt_arm_with_gap(
            side,
            shoulder_dx=3,
            arm_dx=5,
            shoulder_y=24,
            hand_y=12,
            upper_col="plaster_cream",
            cuff_y=19,
            cuff_col="plaster_warm",
            forearm_col="skin_warm",
            hand_col="skin_shadow",
        )

    # Expressive 11-wide JRPG head (y=25..37) with clear forehead strip below cap
    vc.sculpt_head_jrpg(
        y_neck=25,
        y_head_bot=27,
        y_head_top=37,
        half_w=5,
        half_d=4,
        skin_main="skin_warm",
        skin_shd="skin_shadow",
        blush="cheek_blush",
        eye_y=30,
        eye_h=2,
        iris_col="umber_shadow",
        brow_col="chestnut_dark",
        ear_y=30,
        nose_hint=True,
    )
    # Mustache & goatee
    vc.fill_rel(-2, 28, 4, 3, 29, 5, "chestnut_mid")
    vc.set(0, 27, 4, "chestnut_dark")
    vc.set_sym(1, 27, 4, "chestnut_dark")
    # Side & back chestnut hair (leaving y=34 forehead visible above brows at y=32!)
    vc.fill_chamfer_box(-5, 5, 31, 37, -5, -2, "chestnut_dark", bevel_xz=True)
    vc.fill_rel(-5, 31, -1, -4, 36, 3, "chestnut_mid")
    vc.fill_rel(5, 31, -1, 6, 36, 3, "chestnut_mid")
    vc.fill_rel(-4, 35, 3, 5, 37, 5, "chestnut_mid")

    # Flat-top craftsman cap (y=36..42 -> 43 vox = 1.72m!)
    vc.fill_chamfer_box(-6, 6, 36, 43, -5, 4, "royal_navy", bevel_xz=True, bevel_top=False)
    vc.fill_chamfer_box(-6, 6, 36, 38, -5, 5, "oak_mid", bevel_xz=True)
    vc.fill_rel(-4, 36, 4, 5, 37, 7, "walnut_timber")
    vc.fill_rel(-3, 37, 4, 4, 38, 6, "oak_mid")
    vc.fill_chamfer_box(-5, 5, 42, 43, -4, 3, "steel_mid", bevel_xz=True)

    return vc, {
        "display_name": "晨风镇工匠船工",
        "role": "男工匠/船工",
        "target_height_voxels": 43,
    }


# ---------------------------------------------------------------------------
# 3. npc_villager_f_vox — 女居民/花店糕点姑娘 (~1.60m / 40 vox)
# ---------------------------------------------------------------------------

def build_npc_villager_f(palette: PaletteV5) -> tuple[TownNPCVoxelCanvas, dict[str, Any]]:
    """Flower/Bakery Maiden: sage-green corset bodice, warm flared apron skirt, twin braids, flower basket."""
    vc = TownNPCVoxelCanvas(29, 42, 23, palette, cx=14, cz=11)

    # Clearly separated feet, ankles & laced boots under hollow flared skirt (y=0..8)
    vc.sculpt_separated_legs(
        hip_y=8,
        boot_h=4,
        leg_col="plaster_cream",
        boot_col="oak_mid",
        sole_col="walnut_timber",
        cuff_col="plaster_warm",
        knee_y=8,
        connect_pelvis=False,
    )

    # Flared warm apron skirt (y=7..15, hollow underside y=7..9, connects cleanly at waist y=10..15)
    for y in range(7, 15):
        w_half = 5 if y <= 9 else (4 if y <= 12 else 3)
        d_half = 4 if y <= 9 else (3 if y <= 12 else 2)
        for dx in range(-w_half, w_half + 1):
            for dz in range(-d_half, d_half + 1):
                if abs(dx) == w_half and abs(dz) == d_half:
                    continue
                if y <= 9 and abs(dx) <= 3 and abs(dz) <= 2:
                    continue
                if dz >= d_half - 1 and abs(dx) <= 2:
                    col = "plaster_warm" if y == 7 else "plaster_cream"
                else:
                    if y == 7:
                        col = "terracotta_mid"
                    elif (dx + dz) % 2 == 0:
                        col = "bakery_amber"
                    else:
                        col = "terracotta_bright"
                vc.set(dx, y, dz, col)

    # Waist sash & crimson apron bow at back (-Z)
    vc.fill_chamfer_box(-3, 3, 14, 16, -2, 2, "plaster_cream", bevel_xz=True)
    vc.set(0, 14, -3, "crimson_ribbon")
    vc.set_sym(1, 15, -3, "crimson_ribbon")
    vc.set_sym(1, 13, -3, "terracotta_dark")

    # Slim 7-wide sage-green laced bodice (baron_olive_armor) & cream collar (y=16..23)
    vc.fill_chamfer_box(-3, 3, 16, 21, -2, 2, "baron_olive_armor", bevel_xz=True)
    vc.fill_rel(-1, 17, 2, 2, 22, 3, "plaster_cream")
    vc.set(0, 18, 2, "oak_light")
    vc.set(0, 20, 2, "oak_light")
    vc.fill_chamfer_box(-3, 3, 21, 23, -2, 2, "plaster_cream", bevel_xz=True)
    vc.set_sym(2, 21, 2, "baron_olive_armor")

    # Right arm (-X) hanging gracefully clear of waist/skirt (1-vox gap!)
    vc.sculpt_arm_with_gap(
        -1,
        shoulder_dx=3,
        arm_dx=5,
        shoulder_y=22,
        hand_y=12,
        upper_col="plaster_cream",
        cuff_y=18,
        cuff_col="plaster_warm",
        forearm_col="skin_warm",
        hand_col="skin_warm",
    )

    # Left arm (+X) bent forward holding vibrant woven flower & pastry basket
    vc.sculpt_arm_with_gap(
        1,
        shoulder_dx=3,
        arm_dx=5,
        shoulder_y=22,
        hand_y=15,
        upper_col="plaster_cream",
        cuff_y=18,
        cuff_col="plaster_warm",
        forearm_col="skin_warm",
        hand_col="skin_warm",
        forward_z=2,
    )
    # Basket hung on left forearm (dx=+4..+8, y=11..16, dz=+2..+6) in darker woven oak so flowers pop!
    vc.fill_chamfer_box(4, 8, 11, 15, 2, 6, "oak_mid", bevel_xz=True)
    vc.fill_rel(5, 14, 3, 8, 15, 6, "walnut_timber")
    vc.fill_rel(5, 12, 3, 8, 14, 6, "oak_light")
    vc.draw_line_6conn((6, 15, 2), (6, 20, 4), "walnut_timber")
    vc.draw_line_6conn((6, 20, 4), (6, 15, 6), "walnut_timber")
    vc.set(5, 15, 4, "meadow_light")
    vc.set(7, 15, 4, "meadow_mid")
    vc.set(6, 15, 3, "flower_pink")
    vc.set(6, 16, 4, "crimson_ribbon")
    vc.set(6, 17, 4, "flower_pink")
    vc.set(7, 15, 5, "sunflower_yellow")
    vc.set(7, 16, 5, "sunflower_yellow")
    vc.set(5, 15, 5, "bakery_amber")
    vc.set(5, 16, 3, "meadow_light")

    # 11-wide JRPG head (y=23..36)
    vc.sculpt_head_jrpg(
        y_neck=23,
        y_head_bot=25,
        y_head_top=36,
        half_w=5,
        half_d=4,
        skin_main="skin_warm",
        skin_shd="skin_shadow",
        blush="cheek_blush",
        eye_y=28,
        eye_h=2,
        iris_col="slime_teal_dark",
        brow_col="blonde_shadow",
        ear_y=28,
    )

    # Honey-blonde hair, parted bangs, sage headband & flower (reaches y=39 -> 40 vox = 1.60m!)
    vc.fill_chamfer_box(-6, 6, 33, 38, -5, 4, "blonde_gold", bevel_xz=True, bevel_top=True)
    vc.fill_rel(-5, 31, 4, -1, 35, 5, "blonde_gold")
    vc.fill_rel(2, 31, 4, 6, 35, 5, "blonde_gold")
    vc.set_sym(4, 30, 4, "blonde_shadow")
    vc.set_sym(5, 29, 4, "blonde_gold")
    vc.fill_chamfer_box(-6, 6, 26, 35, -5, -2, "blonde_gold", bevel_xz=True)
    vc.fill_rel(-4, 27, -5, 5, 33, -4, "blonde_shadow")
    # Headband & blossom crown
    vc.fill_chamfer_box(-6, 6, 36, 38, -3, 3, "baron_olive_armor", bevel_xz=True)
    vc.fill_rel(-3, 38, -2, 4, 40, 2, "blonde_gold")
    vc.fill_rel(-4, 37, 1, -2, 39, 3, "flower_pink")
    vc.set(-3, 38, 2, "sunflower_yellow")

    # Twin textured braided pigtails (麻花辫) hanging down on left/right back (dx=±6, dz=-3..-1, y=17..32)
    for y in range(17, 32):
        bz = -2 if y >= 24 else -3
        weave = "blonde_shadow" if (y % 2 == 0) else "blonde_gold"
        vc.set_sym(6, y, bz, weave)
        vc.set_sym(6, y, bz + 1, "blonde_gold" if y % 2 == 0 else "blonde_shadow")
        if y == 24:
            vc.set_sym(6, y, -3, weave)
    vc.set_sym(6, 18, -3, "crimson_ribbon")
    vc.set_sym(6, 18, -2, "crimson_ribbon")
    vc.set_sym(6, 17, -3, "blonde_gold")

    return vc, {
        "display_name": "晨风镇花糕姑娘",
        "role": "女居民/花店糕点姑娘",
        "target_height_voxels": 40,
    }


# ---------------------------------------------------------------------------
# 4. npc_merchant_vox — 行商/摊贩 (~1.68m / 42 vox)
# ---------------------------------------------------------------------------

def build_npc_merchant(palette: PaletteV5) -> tuple[TownNPCVoxelCanvas, dict[str, Any]]:
    """Traveling Merchant: plum-burgundy vest with gold trim, feathered beret, copper glasses, scroll/spice pack."""
    vc = TownNPCVoxelCanvas(29, 44, 27, palette, cx=14, cz=14)

    # Separated tailored indigo trousers & buckled travel boots (y=0..13)
    vc.sculpt_separated_legs(
        hip_y=13,
        boot_h=5,
        leg_col="deep_indigo",
        boot_col="walnut_timber",
        sole_col="umber_shadow",
        cuff_col="oak_mid",
        knee_y=9,
    )

    # Slim 7-wide rich plum-claret vest with gold trim & cream cravat (y=13..25)
    vc.fill_chamfer_box(-3, 3, 13, 25, -2, 2, "deep_indigo", bevel_xz=True)
    vc.fill_rel(-3, 15, 1, 4, 24, 3, "terracotta_dark")
    vc.fill_rel(-2, 14, 2, 3, 15, 3, "brass_gold")
    vc.fill_rel(-1, 20, 2, 2, 25, 3, "plaster_cream")
    vc.set(0, 21, 3, "brass_gold")
    for y in range(16, 24):
        vc.set_sym(2, y, 2, "flower_pink" if y >= 19 else "brass_gold")
    vc.set(0, 17, 2, "brass_gold")
    vc.set(0, 19, 2, "brass_gold")

    # Wide merchant belt & prominent waist coin pouch on right front hip (-X)
    vc.fill_chamfer_box(-3, 3, 13, 15, -2, 2, "deep_espresso", bevel_xz=True)
    vc.set(0, 14, 2, "brass_gold")
    vc.fill_rel(-4, 11, 1, -2, 15, 5, "oak_mid")
    vc.set(-3, 13, 4, "brass_gold")
    vc.set(-3, 12, 4, "oak_light")

    # Arms with crisp 1-vox armpit air gap
    for side in (-1, 1):
        vc.sculpt_arm_with_gap(
            side,
            shoulder_dx=3,
            arm_dx=5,
            shoulder_y=24,
            hand_y=13,
            upper_col="deep_indigo",
            cuff_y=15,
            cuff_col="plaster_cream",
            forearm_col="deep_indigo",
            hand_col="skin_warm",
        )

    # Bulging Merchant Backpack loaded with scrolls & spice pouches (z = -9..-3, y = 12..30)
    vc.fill_chamfer_box(-4, 4, 14, 24, -8, -3, "oak_mid", bevel_xz=True)
    vc.fill_chamfer_box(-4, 4, 16, 22, -8, -4, "dirt_road_warm", bevel_xz=True)
    vc.fill_rel(-4, 18, -9, 5, 20, -7, "deep_espresso")
    vc.set_sym(2, 19, -9, "brass_gold")
    vc.set_sym(2, 24, -2, "deep_espresso")
    vc.set_sym(2, 24, 1, "deep_espresso")
    # Hanging spice pouches
    vc.fill_rel(-5, 12, -7, -2, 16, -4, "bakery_amber")
    vc.set(-4, 15, -6, "brass_gold")
    vc.fill_rel(3, 12, -7, 6, 16, -4, "slime_teal")
    vc.set(4, 15, -6, "brass_gold")
    vc.fill_rel(-1, 12, -8, 2, 15, -5, "terracotta_bright")
    # Rolled parchment scrolls sticking up above pack
    vc.draw_line_6conn((-3, 23, -6), (-5, 30, -6), "plaster_cream", radius=0.6)
    vc.set(-5, 30, -6, "oak_light")
    vc.set(-4, 27, -6, "crimson_ribbon")
    vc.draw_line_6conn((2, 23, -6), (5, 29, -5), "plaster_warm", radius=0.6)
    vc.set(5, 29, -5, "oak_light")
    vc.set(4, 26, -5, "crimson_ribbon")
    vc.fill_rel(-3, 23, -8, 4, 26, -5, "royal_navy")
    vc.set_sym(2, 24, -8, "oak_light")

    # 11-wide JRPG head + sleek copper-rimmed spectacles (y=25..37)
    vc.sculpt_head_jrpg(
        y_neck=25,
        y_head_bot=27,
        y_head_top=37,
        half_w=5,
        half_d=4,
        skin_main="skin_warm",
        skin_shd="skin_shadow",
        blush=None,
        eye_y=30,
        eye_h=2,
        iris_col="deep_indigo",
        brow_col="chestnut_dark",
        ear_y=30,
        nose_hint=True,
    )
    # Mustache & merchant goatee
    vc.fill_rel(-2, 28, 4, 3, 29, 5, "chestnut_dark")
    vc.set(0, 27, 4, "chestnut_mid")
    # Crisp copper-gold browline spectacles at dz=+5 (1-vox bridge + brow rims over eyes)
    vc.set(0, 31, 5, "terracotta_bright")
    vc.set_sym(2, 32, 5, "brass_gold")
    vc.set_sym(3, 32, 5, "brass_gold")
    vc.set_sym(4, 31, 5, "terracotta_bright")
    vc.set_sym(4, 30, 5, "brass_gold")
    # Side & back hair
    vc.fill_chamfer_box(-5, 5, 30, 37, -5, -2, "chestnut_dark", bevel_xz=True)
    vc.set_sym(5, 32, 3, "chestnut_mid")

    # Feathered Merchant Beret (y=36..41 -> 42 vox = 1.68m exact!)
    vc.fill_chamfer_box(-6, 6, 36, 38, -5, 4, "deep_indigo", bevel_xz=True)
    vc.fill_chamfer_box(-6, 7, 37, 40, -5, 4, "terracotta_dark", bevel_xz=True, bevel_top=True)
    vc.set(5, 38, 4, "brass_gold")
    vc.draw_line_6conn((5, 38, 3), (8, 41, 0), "plaster_cream")
    vc.set(7, 40, 1, "wind_cyan_bright")
    vc.set(8, 41, 0, "sunflower_yellow")

    return vc, {
        "display_name": "晨风镇行商旅贩",
        "role": "行商/摊贩",
        "target_height_voxels": 42,
    }


# ---------------------------------------------------------------------------
# 5. npc_scholar_nun_vox — 修女/图书学者 (~1.64m / 41 vox)
# ---------------------------------------------------------------------------

def build_npc_scholar_nun(palette: PaletteV5) -> tuple[TownNPCVoxelCanvas, dict[str, Any]]:
    """Cathedral Sister / Scholar: ivory & sky-blue long robe with golden stole, layered veil, thick tome."""
    vc = TownNPCVoxelCanvas(29, 43, 23, palette, cx=14, cz=11)

    # Clearly separated feet & ankles emerging below flared robe hem (y=0..8)
    vc.sculpt_separated_legs(
        hip_y=8,
        boot_h=3,
        leg_col="ivory_bone",
        boot_col="deep_espresso",
        sole_col="umber_shadow",
        cuff_col="bone_shadow",
        knee_y=8,
        connect_pelvis=False,
    )

    # Ivory & sky-blue long robe (y=7..23, hollow hem y=7..9, slim waist y=13..19)
    for y in range(7, 20):
        w_half = 5 if y <= 9 else (4 if y <= 12 else 3)
        d_half = 4 if y <= 9 else (3 if y <= 12 else 2)
        for dx in range(-w_half, w_half + 1):
            for dz in range(-d_half, d_half + 1):
                if abs(dx) == w_half and abs(dz) == d_half:
                    continue
                if y <= 9 and abs(dx) <= 3 and abs(dz) <= 2:
                    continue
                if dz >= d_half - 1 and abs(dx) <= 2:
                    col = "royal_navy" if y == 7 else "sky_dress_blue"
                else:
                    col = "bone_shadow" if (abs(dx) == w_half or y == 7) else "ivory_bone"
                vc.set(dx, y, dz, col)

    # Golden liturgical stole (金色圣带) down center-front
    for y in range(9, 24):
        z_st = 3 if y <= 11 else 2
        vc.set_sym(2, y, z_st, "brass_gold" if y <= 18 else "sunflower_yellow")
    vc.set(0, 20, 2, "brass_gold")
    vc.set(0, 19, 2, "sunflower_yellow")

    # Sky-blue shoulder mantle / collar (y=19..24)
    vc.fill_chamfer_box(-3, 3, 19, 24, -2, 2, "sky_dress_blue", bevel_xz=True)
    vc.fill_rel(-1, 20, 2, 2, 24, 3, "ivory_bone")
    vc.set(0, 21, 3, "brass_gold")

    # Right arm (-X) in graceful ivory/sky sleeve with 1-vox armpit air gap
    vc.sculpt_arm_with_gap(
        -1,
        shoulder_dx=3,
        arm_dx=5,
        shoulder_y=23,
        hand_y=13,
        upper_col="ivory_bone",
        cuff_y=15,
        cuff_col="sky_dress_blue",
        forearm_col="ivory_bone",
        hand_col="skin_warm",
    )

    # Left arm (+X) cradling thick leather-bound tome (厚皮典籍)
    vc.sculpt_arm_with_gap(
        1,
        shoulder_dx=3,
        arm_dx=5,
        shoulder_y=23,
        hand_y=15,
        upper_col="ivory_bone",
        cuff_y=18,
        cuff_col="sky_dress_blue",
        forearm_col="ivory_bone",
        hand_col="skin_warm",
        forward_z=2,
    )
    # Thick leather tome held securely on left arm (dx=+4..+7, y=13..20, dz=+2..+5)
    vc.fill_rel(4, 13, 2, 8, 20, 6, "terracotta_dark")
    vc.fill_rel(4, 14, 2, 7, 19, 5, "plaster_cream")
    vc.fill_rel(4, 13, 5, 8, 20, 6, "terracotta_dark")
    vc.fill_rel(7, 13, 2, 8, 20, 6, "walnut_timber")
    vc.set(4, 19, 5, "brass_gold")
    vc.set(4, 13, 5, "brass_gold")
    vc.set(6, 16, 5, "brass_gold")
    vc.set(5, 12, 4, "crimson_ribbon")

    # 11-wide serene JRPG head (y=24..36)
    vc.sculpt_head_jrpg(
        y_neck=24,
        y_head_bot=26,
        y_head_top=36,
        half_w=5,
        half_d=4,
        skin_main="skin_warm",
        skin_shd="skin_shadow",
        blush="cheek_blush",
        eye_y=29,
        eye_h=2,
        iris_col="royal_navy",
        brow_col="chestnut_dark",
        ear_y=29,
    )
    vc.fill_rel(-3, 33, 4, 4, 35, 5, "chestnut_dark")

    # Ivory wimple & flowing sky-blue/navy veil (y=15..40 -> 41 vox = 1.64m exact!)
    vc.fill_chamfer_box(-6, 6, 34, 37, -5, 4, "ivory_bone", bevel_xz=True)
    for y in range(26, 35):
        vc.set_sym(5, y, 2, "ivory_bone")
    vc.fill_chamfer_box(-6, 6, 36, 41, -5, 4, "sky_dress_blue", bevel_xz=True, bevel_top=True)
    vc.fill_chamfer_box(-5, 5, 38, 41, -4, 3, "royal_navy", bevel_xz=True)
    vc.set(0, 37, 4, "brass_gold")
    vc.set_sym(1, 37, 4, "brass_gold")
    # Veil cascading cleanly down back
    for y in range(15, 37):
        w_v = 5 if y >= 24 else 4
        for dx in range(-w_v, w_v + 1):
            col = "royal_navy" if (abs(dx) == w_v or y == 15) else "sky_dress_blue"
            vc.set(dx, y, -4, col)
            if y >= 27:
                vc.set(dx, y, -5, col)

    return vc, {
        "display_name": "晨风大圣堂修女学者",
        "role": "修女/图书学者",
        "target_height_voxels": 41,
    }


# ---------------------------------------------------------------------------
# 6. npc_bard_child_vox — 少年吟游诗人/孩童 (~1.36m / 34 vox)
# ---------------------------------------------------------------------------

def build_npc_bard_child(palette: PaletteV5) -> tuple[TownNPCVoxelCanvas, dict[str, Any]]:
    """Young Bard: teal windbell winged beret, short breezy cape, shorts & cuffed boots, slung wooden lute."""
    vc = TownNPCVoxelCanvas(27, 36, 21, palette, cx=13, cz=10)

    # Separated boyish legs: cuffed boots (y=0..4), bare knees (y=5..7), navy shorts (y=7..10)
    vc.sculpt_separated_legs(
        hip_y=10,
        boot_h=4,
        leg_col="skin_warm",
        boot_col="oak_mid",
        sole_col="walnut_timber",
        cuff_col="plaster_cream",
        thigh_col="royal_navy",
        knee_y=7,
    )

    # Slim 7-wide cream shirt + teal vest (y=10..18)
    vc.fill_chamfer_box(-3, 3, 10, 18, -2, 2, "plaster_cream", bevel_xz=True)
    vc.fill_rel(-2, 11, 2, 3, 17, 3, "slime_teal")
    vc.fill_rel(-1, 14, 2, 2, 18, 3, "plaster_cream")
    vc.set(0, 16, 2, "brass_gold")
    vc.fill_chamfer_box(-3, 3, 10, 12, -2, 2, "deep_espresso", bevel_xz=True)

    # Short breezy Windbell teal cape on back (y=10..18, dz=-4..-3)
    for y in range(10, 19):
        w_c = 4 if y >= 15 else 5
        for dx in range(-w_c, w_c + 1):
            col = "wind_cyan_bright" if y == 10 else ("slime_teal_dark" if abs(dx) >= 3 else "slime_teal")
            vc.set(dx, y, -3 if y >= 15 else -4, col)
            if y == 15:
                vc.set(dx, y, -4, col)
    vc.set_sym(2, 17, 2, "slime_teal")
    vc.set_sym(2, 17, -2, "slime_teal")

    # Compact arms with 1-vox armpit gap
    for side in (-1, 1):
        vc.sculpt_arm_with_gap(
            side,
            shoulder_dx=3,
            arm_dx=5,
            shoulder_y=17,
            hand_y=11,
            upper_col="plaster_cream",
            cuff_y=14,
            cuff_col="plaster_warm",
            forearm_col="skin_warm",
            hand_col="skin_warm",
        )

    # Small wooden lute slung diagonally across chest (front dz=+3..+4)
    vc.draw_line_6conn((-2, 17, 2), (2, 10, 2), "deep_espresso")
    vc.draw_line_6conn((-2, 17, -2), (2, 10, -2), "deep_espresso")
    vc.fill_rel(-2, 10, 3, 2, 14, 5, "oak_light")
    vc.fill_rel(-1, 9, 3, 2, 11, 5, "oak_mid")
    vc.set(-1, 12, 4, "roast_ink")
    vc.set(0, 10, 4, "brass_gold")
    vc.draw_line_6conn((0, 13, 3), (4, 18, 3), "walnut_timber")
    vc.set(4, 19, 3, "oak_light")
    vc.set(4, 19, 2, "brass_gold")

    # Oversized expressive 11-wide JRPG head (y=18..29)
    vc.sculpt_head_jrpg(
        y_neck=18,
        y_head_bot=19,
        y_head_top=29,
        half_w=5,
        half_d=4,
        skin_main="skin_warm",
        skin_shd="skin_shadow",
        blush="cheek_blush",
        eye_y=22,
        eye_h=2,
        iris_col="slime_teal",
        brow_col="blonde_shadow",
        ear_y=22,
    )
    # Fluffy blonde hair
    vc.fill_chamfer_box(-6, 6, 26, 29, -5, 4, "blonde_gold", bevel_xz=True)
    vc.fill_rel(-5, 25, 4, 6, 28, 5, "blonde_gold")
    vc.set(0, 24, 4, "blonde_gold")
    vc.set_sym(3, 25, 4, "blonde_shadow")
    vc.fill_chamfer_box(-6, 6, 20, 27, -5, -2, "blonde_gold", bevel_xz=True)
    vc.set_sym(5, 23, 3, "blonde_shadow")

    # Iconic Windbell Teal Winged Beret (y=28..33 -> exact 34 vox = 1.36m!)
    vc.fill_chamfer_box(-6, 6, 28, 30, -5, 4, "slime_teal_dark", bevel_xz=True)
    vc.fill_chamfer_box(-6, 7, 29, 33, -5, 4, "slime_teal", bevel_xz=True, bevel_top=True)
    vc.fill_rel(-4, 32, -3, 5, 33, 2, "wind_cyan_bright")
    # Distinct white-cyan Windbell wing badge on beret side (+X)
    vc.set(5, 30, 3, "sunflower_yellow")
    vc.set(5, 30, 4, "sunflower_yellow")
    vc.draw_line_6conn((5, 30, 3), (8, 33, 1), "plaster_cream")
    vc.draw_line_6conn((5, 31, 2), (7, 33, 0), "plaster_cream")
    vc.set(7, 32, 1, "wind_cyan_bright")
    vc.set(8, 33, 1, "plaster_cream")

    return vc, {
        "display_name": "晨风镇少年吟游诗人",
        "role": "少年吟游诗人/孩童",
        "target_height_voxels": 34,
    }


NPC_BUILDERS: dict[str, Callable[[PaletteV5], tuple[TownNPCVoxelCanvas, dict[str, Any]]]] = {
    "npc_guard_vox": build_npc_guard,
    "npc_villager_m_vox": build_npc_villager_m,
    "npc_villager_f_vox": build_npc_villager_f,
    "npc_merchant_vox": build_npc_merchant,
    "npc_scholar_nun_vox": build_npc_scholar_nun,
    "npc_bard_child_vox": build_npc_bard_child,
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


def build_townsfolk(only_ids: set[str] | None = None) -> dict[str, Any]:
    from voxel_mesh_core import build_and_export_voxel_glb, load_palette  # noqa: E402

    palette = load_palette(PALETTE_JSON_PATH)
    NPCS_OUT_DIR.mkdir(parents=True, exist_ok=True)
    results: dict[str, Any] = {}
    t_all = time.perf_counter()

    for aid, builder in NPC_BUILDERS.items():
        if only_ids and aid not in only_ids:
            continue
        t0 = time.perf_counter()
        vc, extra = builder(palette)
        cropped_grid, origin_voxel = vc.cropped_grid_and_origin()

        # Self-check 1: single 6-connected component (no floating pixels)
        n_comp, comp_sizes = check_6_connected(cropped_grid)
        assert n_comp == 1, f"{aid}: expected 1 6-connected component, got {n_comp} ({comp_sizes})"

        # Self-check 2: separated legs at ankle/shin level (dx=-1,0,+1 empty across y=1..5)
        for check_y in (1, 2, 3, 4, 5):
            assert vc.get(0, check_y, 0) < 0 and vc.get(0, check_y, 1) < 0, (
                f"{aid}: legs fused at center y={check_y}!"
            )

        out_glb = NPCS_OUT_DIR / f"{aid}.glb"
        res_glb_path = f"res://assets/voxel_r11/npcs/{aid}.glb"
        res_meta_path = f"res://assets/voxel_r11/npcs/{aid}.meta.json"

        meta = build_and_export_voxel_glb(
            cropped_grid,
            out_glb,
            aid,
            palette=palette,
            voxel_size_m=VOXEL_SIZE_M,
            origin_voxel=origin_voxel,
            greedy=True,
            extra_meta={
                "category": "npcs",
                "glb_path": res_glb_path,
                "meta_path": res_meta_path,
                "facing": "+Z",
                "rigged": False,
                "collider_boxes": [
                    {
                        "name": "npc_body",
                        "role": "solid",
                        "center": [0.0, round(cropped_grid.shape[1] * VOXEL_SIZE_M * 0.5, 4), 0.0],
                        "size": [0.52, round(cropped_grid.shape[1] * VOXEL_SIZE_M, 4), 0.44],
                        "min": [-0.26, 0.0, -0.22],
                        "max": [0.26, round(cropped_grid.shape[1] * VOXEL_SIZE_M, 4), 0.22],
                    }
                ],
                **extra,
            },
        )
        elapsed = round(time.perf_counter() - t0, 4)

        max_srgb = verify_srgb_cap(meta["used_palette_indices"], palette, SRGB_CAP_MAX, aid)
        assert meta["mesh_stats"]["out_of_palette"] == 0, f"{aid}: out_of_palette != 0"
        assert abs(meta["aabb_min"][1]) < 1e-4, f"{aid}: not grounded at y=0 ({meta['aabb_min'][1]})"
        tris = int(meta["mesh_stats"]["triangles"])
        assert tris <= MAX_TRIS_LIMIT, f"{aid}: triangles={tris} > {MAX_TRIS_LIMIT}"

        meta["max_srgb"] = max_srgb
        meta["build_time_s"] = elapsed
        out_glb.with_suffix(".meta.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")

        results[aid] = meta
        print(
            f"[OK] {aid:<20} | dims={meta['grid_dims']} | vox={meta['voxel_count']:>4} "
            f"| tris={tris:>4} (<= {MAX_TRIS_LIMIT}) | size={meta['size_m']} | srgb<={max_srgb} | {elapsed:.3f}s"
        )

    print(f"\nBuilt {len(results)} townsfolk NPCs in {time.perf_counter() - t_all:.3f}s")
    return results


# ---------------------------------------------------------------------------
# Blender 5.2.1 EEVEE Bright Studio Audit Renderer
# ---------------------------------------------------------------------------

AUDIT_ORDER: list[tuple[str, str, float]] = [
    ("npc_guard_vox", "城镇守卫", -2.50),
    ("npc_villager_m_vox", "男工匠/船工", -1.50),
    ("npc_merchant_vox", "行商/摊贩", -0.50),
    ("npc_scholar_nun_vox", "修女/图书学者", 0.50),
    ("npc_villager_f_vox", "花店糕点姑娘", 1.50),
    ("npc_bard_child_vox", "少年吟游诗人", 2.50),
]


def _blender_audit_worker(tmp_dir: Path) -> None:
    import bmesh  # type: ignore
    import bpy  # type: ignore
    from bpy_extras.object_utils import world_to_camera_view  # type: ignore
    from mathutils import Euler, Vector  # type: ignore

    tmp_dir.mkdir(parents=True, exist_ok=True)

    def setup_scene(res_x: int, res_y: int) -> tuple[Any, Any]:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        scene = bpy.context.scene
        scene.render.engine = "BLENDER_EEVEE"
        scene.render.resolution_x = res_x
        scene.render.resolution_y = res_y
        scene.render.resolution_percentage = 100
        scene.render.image_settings.file_format = "PNG"
        scene.view_settings.view_transform = "Standard"
        scene.view_settings.exposure = 0.05

        world = bpy.data.worlds.new("TownsfolkAuditWorld")
        scene.world = world
        world.use_nodes = True
        bg = world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs[0].default_value = (0.91, 0.89, 0.85, 1.0)
            bg.inputs[1].default_value = 0.90

        sun_key = bpy.data.lights.new("WarmSunKey", type="SUN")
        sun_key.energy = 2.35
        sun_key.color = (1.0, 0.97, 0.92)
        sun_key.angle = math.radians(4.0)
        kobj = bpy.data.objects.new("WarmSunKey", sun_key)
        scene.collection.objects.link(kobj)
        kobj.rotation_euler = Euler((math.radians(42), 0.0, math.radians(-28)), "XYZ")

        sun_fill = bpy.data.lights.new("SkyFill", type="SUN")
        sun_fill.energy = 1.25
        sun_fill.color = (0.90, 0.94, 1.0)
        fobj = bpy.data.objects.new("SkyFill", sun_fill)
        scene.collection.objects.link(fobj)
        fobj.rotation_euler = Euler((math.radians(-26), 0.0, math.radians(145)), "XYZ")

        sun_back = bpy.data.lights.new("RimBounce", type="SUN")
        sun_back.energy = 0.95
        sun_back.color = (1.0, 0.96, 0.90)
        bobj = bpy.data.objects.new("RimBounce", sun_back)
        scene.collection.objects.link(bobj)
        bobj.rotation_euler = Euler((math.radians(-48), 0.0, math.radians(20)), "XYZ")

        target = bpy.data.objects.new("CamTarget", None)
        scene.collection.objects.link(target)

        cam_data = bpy.data.cameras.new("AuditCam")
        cam_data.lens = 52.0
        cam_data.sensor_width = 36.0
        cam_data.clip_start = 0.05
        cam_data.clip_end = 200.0
        cam_obj = bpy.data.objects.new("AuditCam", cam_data)
        scene.collection.objects.link(cam_obj)
        cns = cam_obj.constraints.new(type="TRACK_TO")
        cns.target = target
        cns.track_axis = "TRACK_NEGATIVE_Z"
        cns.up_axis = "UP_Y"
        scene.camera = cam_obj
        return cam_obj, target

    def fix_materials() -> None:
        for mat in bpy.data.materials:
            if mat and mat.use_nodes and mat.node_tree:
                for node in mat.node_tree.nodes:
                    if node.type == "TEX_IMAGE":
                        node.interpolation = "Closest"
                        node.extension = "EXTEND"
                    elif node.type == "BSDF_PRINCIPLED":
                        if "Roughness" in node.inputs:
                            node.inputs["Roughness"].default_value = 0.88
                        if "Specular IOR Level" in node.inputs:
                            node.inputs["Specular IOR Level"].default_value = 0.12

    def make_mat(name: str, rgba: tuple[float, float, float, float]) -> Any:
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        if bsdf:
            bsdf.inputs["Base Color"].default_value = rgba
            bsdf.inputs["Roughness"].default_value = 0.92
            if "Specular IOR Level" in bsdf.inputs:
                bsdf.inputs["Specular IOR Level"].default_value = 0.05
        return mat

    def add_studio_floor_and_rulers(*, with_height_wall: bool) -> None:
        bm = bmesh.new()
        bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=10.0)
        me = bpy.data.meshes.new("StudioFloorMesh")
        bm.to_mesh(me)
        bm.free()
        floor_obj = bpy.data.objects.new("StudioFloor", me)
        floor_obj.location = (0.0, 0.0, -0.001)
        bpy.context.scene.collection.objects.link(floor_obj)
        floor_obj.data.materials.append(make_mat("StudioFloorMat", (0.64, 0.60, 0.54, 1.0)))

        # Crisp ground scale tick lines
        tick_mat = make_mat("GroundTickMat", (0.36, 0.33, 0.29, 1.0))
        for gx in (-3.0, -2.5, -2.0, -1.5, -1.0, -0.5, 0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0):
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=(gx, 0.0, 0.001))
            bar = bpy.context.active_object
            bar.scale = (0.010, 1.8, 0.002)
            bar.data.materials.append(tick_mat)
        for gy in (-0.4, 0.0, 0.4):
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, gy, 0.001))
            bar = bpy.context.active_object
            bar.scale = (7.2, 0.010, 0.002)
            bar.data.materials.append(tick_mat)

        if with_height_wall:
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.38, 1.15))
            wall = bpy.context.active_object
            wall.scale = (7.4, 0.02, 2.3)
            wall.data.materials.append(make_mat("RulerWallMat", (0.86, 0.83, 0.78, 1.0)))

            ruler_major = make_mat("RulerMajorMat", (0.38, 0.35, 0.31, 1.0))
            ruler_accent = make_mat("RulerAccentMat", (0.14, 0.50, 0.52, 1.0))
            for h_m, is_accent in ((0.40, False), (0.80, False), (1.20, False), (1.36, True), (1.60, True), (1.76, True)):
                bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.365, h_m))
                line = bpy.context.active_object
                line.scale = (7.0, 0.008, 0.012 if is_accent else 0.007)
                line.data.materials.append(ruler_accent if is_accent else ruler_major)

    # Pass 1: Front 1:1 lineup with full headroom & ground visibility
    cam_obj, target = setup_scene(2240, 740)
    add_studio_floor_and_rulers(with_height_wall=True)
    for aid, _, x_pos in AUDIT_ORDER:
        glb_path = NPCS_OUT_DIR / f"{aid}.glb"
        pre = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=str(glb_path))
        for obj in bpy.data.objects:
            if obj not in pre and obj.parent is None:
                obj.location.x += x_pos
    fix_materials()

    # Orthographic level front view so 1:1 meter ruler lines behind NPCs have ZERO perspective parallax!
    cam_obj.data.type = "ORTHO"
    cam_obj.data.ortho_scale = 6.35
    target.location = Vector((0.0, 0.0, 0.90))
    cam_obj.location = Vector((0.0, -10.8, 0.90))
    bpy.context.view_layer.update()

    front_x_fracs: dict[str, float] = {}
    for aid, _, x_pos in AUDIT_ORDER:
        uv = world_to_camera_view(bpy.context.scene, cam_obj, Vector((x_pos, 0.0, 0.0)))
        front_x_fracs[aid] = float(uv.x)

    front_raw = tmp_dir / "front_lineup_raw.png"
    bpy.context.scene.render.filepath = str(front_raw)
    bpy.ops.render.render(write_still=True)

    # Pass 2: 3/4 Elevated Rear Row (MUST switch rotation_mode='XYZ' on glTF roots!)
    cam_obj, target = setup_scene(2240, 740)
    add_studio_floor_and_rulers(with_height_wall=False)
    for aid, _, x_pos in AUDIT_ORDER:
        glb_path = NPCS_OUT_DIR / f"{aid}.glb"
        pre = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=str(glb_path))
        for obj in bpy.data.objects:
            if obj not in pre and obj.parent is None:
                obj.location.x += x_pos
                obj.rotation_mode = "XYZ"
                # Rotate 148 deg around Blender Z so camera at -Y sees 3/4 back + prop silhouette cleanly!
                obj.rotation_euler.z += math.radians(148.0)
    fix_materials()

    cam_obj.data.lens = 58.0
    target.location = Vector((0.0, 0.0, 0.82))
    cam_obj.location = Vector((0.0, -10.4, 4.25))
    bpy.context.view_layer.update()

    rear_x_fracs: dict[str, float] = {}
    for aid, _, x_pos in AUDIT_ORDER:
        uv = world_to_camera_view(bpy.context.scene, cam_obj, Vector((x_pos, 0.0, 0.0)))
        rear_x_fracs[aid] = float(uv.x)

    rear_raw = tmp_dir / "rear_lineup_raw.png"
    bpy.context.scene.render.filepath = str(rear_raw)
    bpy.ops.render.render(write_still=True)

    (tmp_dir / "render_info.json").write_text(
        json.dumps(
            {
                "front_raw": str(front_raw),
                "rear_raw": str(rear_raw),
                "front_x_fracs": front_x_fracs,
                "rear_x_fracs": rear_x_fracs,
            },
            indent=2,
        ),
        encoding="utf-8",
    )


def _load_cjk_font(size: int) -> Any:
    from PIL import ImageFont  # type: ignore

    for fp in (
        PROJECT_ROOT / "godot_project" / "assets" / "fonts" / "LXGWWenKaiGB-Medium.ttf",
        Path(r"C:\Windows\Fonts\msyhbd.ttc"),
        Path(r"C:\Windows\Fonts\msyh.ttc"),
    ):
        if fp.exists():
            try:
                return ImageFont.truetype(str(fp), size)
            except OSError:
                continue
    return ImageFont.load_default()


def run_audit_render(blender_exe: Path) -> Path:
    from PIL import Image, ImageDraw  # type: ignore

    if not blender_exe.exists():
        raise FileNotFoundError(f"Blender not found: {blender_exe}")

    AUDIT_PNG_PATH.parent.mkdir(parents=True, exist_ok=True)
    if TMP_WORK_ROOT.exists():
        shutil.rmtree(TMP_WORK_ROOT)
    TMP_WORK_ROOT.mkdir(parents=True, exist_ok=True)

    cmd = [
        str(blender_exe),
        "-b",
        "--python-exit-code",
        "1",
        "--python",
        str(Path(__file__).resolve()),
        "--",
        "--blender-audit-worker",
        "--tmp-dir",
        str(TMP_WORK_ROOT),
    ]
    print("Launching Blender townsfolk audit render:", " ".join(cmd))
    subprocess.run(cmd, check=True)

    info = json.loads((TMP_WORK_ROOT / "render_info.json").read_text(encoding="utf-8"))
    front_im = Image.open(info["front_raw"]).convert("RGB")
    rear_im = Image.open(info["rear_raw"]).convert("RGB")
    front_fracs: dict[str, float] = info["front_x_fracs"]
    rear_fracs: dict[str, float] = info["rear_x_fracs"]

    metas: dict[str, dict[str, Any]] = {}
    for aid, _, _ in AUDIT_ORDER:
        metas[aid] = json.loads((NPCS_OUT_DIR / f"{aid}.meta.json").read_text(encoding="utf-8"))

    total_tris = sum(int(m["mesh_stats"]["triangles"]) for m in metas.values())
    max_tris = max(int(m["mesh_stats"]["triangles"]) for m in metas.values())
    total_vox = sum(int(m["voxel_count"]) for m in metas.values())

    f_title = _load_cjk_font(30)
    f_sub = _load_cjk_font(18)
    f_card = _load_cjk_font(18)
    f_small = _load_cjk_font(14)

    hdr_h = 84
    row_hdr = 42
    lbl_h = 82
    W = front_im.width
    H = hdr_h + row_hdr + front_im.height + lbl_h + row_hdr + rear_im.height + 24

    sheet = Image.new("RGB", (W, H), (242, 237, 228))
    draw = ImageDraw.Draw(sheet)

    draw.rectangle([0, 0, W, hdr_h], fill=(34, 32, 30))
    draw.text(
        (28, 12),
        "Round 16 Stage 1 城镇活体居民资产包 (6款 0.04m 精细体素 NPC) 同框审图",
        fill=(252, 246, 232),
        font=f_title,
    )
    draw.text(
        (28, 50),
        f"VOXEL_SIZE=0.04m | 合计 {total_tris:,} Tris (单件峰值 {max_tris:,} <= 6,500) | {total_vox:,} Voxels | out_of_palette=0 | max_srgb<=230",
        fill=(215, 206, 190),
        font=f_small,
    )

    y_cur = hdr_h
    draw.rectangle([0, y_cur, W, y_cur + row_hdr], fill=(224, 217, 204))
    draw.text(
        (28, y_cur + 9),
        "正面正交 1:1 身高梯度立排 (+Z 朝向) — 背景实尺标线 (零透视误差): 0.40m / 0.80m / 1.20m / 1.36m(青) / 1.60m(青) / 1.76m(青)",
        fill=(44, 38, 32),
        font=f_sub,
    )
    y_cur += row_hdr
    sheet.paste(front_im, (0, y_cur))

    draw.rectangle([16, y_cur + 14, 218, y_cur + 52], fill=(38, 36, 34))
    draw.text((26, y_cur + 22), "1.36m ~ 1.76m 正交标线", fill=(160, 230, 220), font=f_small)
    y_cur += front_im.height

    for aid, zh_name, _ in AUDIT_ORDER:
        m = metas[aid]
        px = int(round(front_fracs.get(aid, 0.5) * W))
        dims = m["grid_dims"]
        tris = m["mesh_stats"]["triangles"]
        h_m = m["size_m"][1]
        l1 = f"{zh_name}"
        l2 = f"{aid}"
        l3 = f"{dims[1]}体素 ({h_m:.2f}m) | {tris:,} tris | sRGB<={m['max_srgb']}"
        w1 = draw.textlength(l1, font=f_card)
        w2 = draw.textlength(l2, font=f_small)
        w3 = draw.textlength(l3, font=f_small)
        draw.text((px - int(w1 * 0.5), y_cur + 6), l1, fill=(32, 28, 24), font=f_card)
        draw.text((px - int(w2 * 0.5), y_cur + 32), l2, fill=(58, 86, 118), font=f_small)
        draw.text((px - int(w3 * 0.5), y_cur + 52), l3, fill=(92, 78, 66), font=f_small)
    y_cur += lbl_h

    draw.rectangle([0, y_cur, W, y_cur + row_hdr], fill=(224, 217, 204))
    draw.text(
        (28, y_cur + 9),
        "3/4 俯视背面排 (旋转 148° 检查背包、披肩、麻花辫、头纱、衣摆开口与双腿分离)",
        fill=(44, 38, 32),
        font=f_sub,
    )
    y_cur += row_hdr
    sheet.paste(rear_im, (0, y_cur))
    for aid, zh_name, _ in AUDIT_ORDER:
        px = int(round(rear_fracs.get(aid, 0.5) * W))
        lbl = f"{zh_name} · 3/4背面"
        wl = draw.textlength(lbl, font=f_small)
        draw.rectangle([px - int(wl * 0.5) - 8, y_cur + rear_im.height - 34, px + int(wl * 0.5) + 8, y_cur + rear_im.height - 8], fill=(38, 34, 30))
        draw.text((px - int(wl * 0.5), y_cur + rear_im.height - 30), lbl, fill=(246, 240, 228), font=f_small)

    sheet.save(AUDIT_PNG_PATH, "PNG")
    shutil.rmtree(TMP_WORK_ROOT, ignore_errors=True)
    print(f"Townsfolk audit PNG saved -> {AUDIT_PNG_PATH}")
    return AUDIT_PNG_PATH


def main() -> None:
    argv = sys.argv[1:]
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    parser = argparse.ArgumentParser(description="Build Round 16 townsfolk voxel NPC pack.")
    parser.add_argument("--only", nargs="*", default=None, help="Optional subset of NPC IDs to rebuild.")
    parser.add_argument("--audit-render", action="store_true", help="Render Blender 5.2.1 EEVEE audit sheet.")
    parser.add_argument("--render-only", action="store_true", help="Only render audit sheet.")
    parser.add_argument("--blender-exe", type=Path, default=DEFAULT_BLENDER_EXE)
    parser.add_argument("--blender-audit-worker", action="store_true", help=argparse.SUPPRESS)
    parser.add_argument("--tmp-dir", type=Path, default=None, help=argparse.SUPPRESS)
    args = parser.parse_args(argv)

    if args.blender_audit_worker:
        _blender_audit_worker(args.tmp_dir)
        return

    only_set = set(args.only) if args.only else None
    if not args.render_only:
        build_townsfolk(only_set)
    if args.audit_render or args.render_only:
        run_audit_render(args.blender_exe)


if __name__ == "__main__":
    main()
