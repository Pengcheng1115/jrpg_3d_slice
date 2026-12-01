#!/usr/bin/env python3
"""Procedural High-Detail Voxel Interior Furniture Builder — Worker A (Round 15).

Generates 6 high-recognizability architectural interior props at unified
VOXEL_SIZE_M = 0.04m using voxel_mesh_core.py (Greedy Meshing + 4-level Cavity AO
+ fixed 56-color Palette v5), verifies strict 6-connectivity & grounding, sRGB <= 230,
out_of_palette == 0, and triangles <= 45,000, writes companion .meta.json files into
godot_project/assets/voxel_r11/interiors/, and renders a 3x2 Blender 5.2.1 EEVEE
3/4 overhead audit contact sheet at:
  deliverables/round15_mondstadt_town/r15_int_props_a_audit.png

Owned assets (all bottom y=0.0, facing +Z, single main mesh, <= 45,000 tris):
  1. int_chandelier_vox              (~1.60 x 1.28 x 1.60m, hang_offset_y=1.28, collider_boxes=[])
  2. int_wine_rack_casks_vox         (~2.80 x 2.40 x 0.88m)
  3. int_armor_stand_vox             (~1.12 x 2.04 x 0.88m)
  4. int_alchemy_cauldron_orrery_vox (~2.20 x 2.60 x 2.20m, magic_local_pos=[0.0, 1.36, 0.0])
  5. int_pipe_organ_vox              (~3.20 x 3.40 x 1.20m)
  6. int_pastry_table_vox            (~2.20 x 1.44 x 1.12m)

Usage:
    python tools/voxel_r11/build_interior_r15_props_a.py --audit-render
    python tools/voxel_r11/build_interior_r15_props_a.py --only int_chandelier_vox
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

from build_town_expansion_buildings import ExpansionVoxelCanvas  # noqa: E402
from build_voxel_architecture import _clamp_slice, verify_srgb_cap  # noqa: E402

if TYPE_CHECKING:
    from voxel_mesh_core import PaletteV5

VOXEL_SIZE_M = 0.04
SRGB_CAP_MAX = 230
MAX_TRIS_LIMIT = 45000
PALETTE_JSON_PATH = TOOLS_DIR / "palette_v5.json"
INTERIORS_OUT_DIR = PROJECT_ROOT / "godot_project" / "assets" / "voxel_r11" / "interiors"
AUDIT_PNG_PATH = PROJECT_ROOT / "deliverables" / "round15_mondstadt_town" / "r15_int_props_a_audit.png"
TMP_WORK_ROOT = PROJECT_ROOT / "_tmp_r15_int_props_a"
DEFAULT_BLENDER_EXE = Path(r"E:\Blender\blender-5.2.1-windows-x64\blender.exe")


class R15InteriorCanvas(ExpansionVoxelCanvas):
    """Specialized voxel sculptor with guaranteed 6-connected curves, rings, casks, and bottles."""

    def set_vox(self, x: int, y: int, z: int, color: str | int) -> None:
        if 0 <= x < self.w and 0 <= y < self.h and 0 <= z < self.d:
            self.grid[x, y, z] = self.c(color) if isinstance(color, str) else int(color)

    def _stamp_ball(self, cx: int, cy: int, cz: int, radius: float, pid: int) -> None:
        if radius <= 0.55:
            if 0 <= cx < self.w and 0 <= cy < self.h and 0 <= cz < self.d:
                self.grid[cx, cy, cz] = pid
            return
        ir = int(math.ceil(radius))
        r2 = radius * radius + 0.2
        for dx in range(-ir, ir + 1):
            for dy in range(-ir, ir + 1):
                for dz in range(-ir, ir + 1):
                    if dx * dx + dy * dy + dz * dz <= r2:
                        self.set_vox(cx + dx, cy + dy, cz + dz, pid)

    def draw_curve_6conn(
        self,
        points: list[tuple[float, float, float]],
        radius: float,
        color_fn: str | int | Callable[[int, tuple[int, int, int]], str | int],
    ) -> None:
        """Rasterize a 3D polyline with guaranteed 6-connected integer bridge steps."""
        if not points:
            return
        prev: tuple[int, int, int] | None = None
        for idx, pt in enumerate(points):
            cur = (int(round(pt[0])), int(round(pt[1])), int(round(pt[2])))
            steps_to_stamp: list[tuple[int, int, int]] = []
            if prev is None:
                steps_to_stamp.append(cur)
            else:
                x, y, z = prev
                tx, ty, tz = cur
                while (x, y, z) != (tx, ty, tz):
                    if x != tx:
                        x += 1 if tx > x else -1
                        steps_to_stamp.append((x, y, z))
                    if y != ty:
                        y += 1 if ty > y else -1
                        steps_to_stamp.append((x, y, z))
                    if z != tz:
                        z += 1 if tz > z else -1
                        steps_to_stamp.append((x, y, z))
            for pos in steps_to_stamp:
                col_spec = color_fn(idx, pos) if callable(color_fn) else color_fn
                pid = self.c(col_spec) if isinstance(col_spec, str) else int(col_spec)
                self._stamp_ball(pos[0], pos[1], pos[2], radius, pid)
            prev = cur

    def draw_line_6conn(
        self,
        p0: tuple[float, float, float],
        p1: tuple[float, float, float],
        radius: float,
        color_fn: str | int | Callable[[int, tuple[int, int, int]], str | int],
    ) -> None:
        dist = math.sqrt((p1[0] - p0[0]) ** 2 + (p1[1] - p0[1]) ** 2 + (p1[2] - p0[2]) ** 2)
        n = max(2, int(math.ceil(dist * 2.5)) + 1)
        pts = [
            (
                p0[0] + (p1[0] - p0[0]) * (i / (n - 1)),
                p0[1] + (p1[1] - p0[1]) * (i / (n - 1)),
                p0[2] + (p1[2] - p0[2]) * (i / (n - 1)),
            )
            for i in range(n)
        ]
        self.draw_curve_6conn(pts, radius, color_fn)

    def draw_ring_3d(
        self,
        center: tuple[float, float, float],
        normal: tuple[float, float, float],
        major_r: float,
        minor_r: float,
        color_fn: str | int | Callable[[int, tuple[int, int, int]], str | int],
        *,
        segments: int = 160,
    ) -> None:
        """Draw a closed 3D ring perpendicular to `normal` with guaranteed 6-connectivity."""
        nx, ny, nz = normal
        nlen = math.sqrt(nx * nx + ny * ny + nz * nz)
        nv = (nx / nlen, ny / nlen, nz / nlen)
        ref = (1.0, 0.0, 0.0) if abs(nv[0]) < 0.8 else (0.0, 1.0, 0.0)
        # u = normalize(cross(nv, ref))
        ux = nv[1] * ref[2] - nv[2] * ref[1]
        uy = nv[2] * ref[0] - nv[0] * ref[2]
        uz = nv[0] * ref[1] - nv[1] * ref[0]
        ulen = math.sqrt(ux * ux + uy * uy + uz * uz)
        u = (ux / ulen, uy / ulen, uz / ulen)
        # v = cross(nv, u)
        v = (
            nv[1] * u[2] - nv[2] * u[1],
            nv[2] * u[0] - nv[0] * u[2],
            nv[0] * u[1] - nv[1] * u[0],
        )
        cx, cy, cz = center
        pts: list[tuple[float, float, float]] = []
        for i in range(segments + 1):
            ang = 2.0 * math.pi * (i % segments) / segments
            ca, sa = math.cos(ang), math.sin(ang)
            pts.append(
                (
                    cx + major_r * (ca * u[0] + sa * v[0]),
                    cy + major_r * (ca * u[1] + sa * v[1]),
                    cz + major_r * (ca * u[2] + sa * v[2]),
                )
            )
        self.draw_curve_6conn(pts, minor_r, color_fn)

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
        mask = r2 <= radius * radius + 0.20
        if hollow_radius >= 0.0:
            mask &= r2 >= hollow_radius * hollow_radius
        sub = self.grid[ax0:ax1, ay0:ay1, az0:az1]
        sub[np.broadcast_to(mask, sub.shape)] = pid

    def fill_barrel_z(
        self,
        cx: float,
        cy: float,
        z0: int,
        length: int,
        radius: float,
        *,
        hoop_col: str = "slate_charcoal",
        rivet_col: str = "steel_mid",
        stave_a: str = "oak_mid",
        stave_b: str = "oak_light",
        stave_c: str = "dirt_road_warm",
        head_col: str = "walnut_timber",
        head_seam_col: str = "deep_espresso",
        tap_col: str = "brass_gold",
    ) -> None:
        """Sculpt a hooped bulging horizontal oak cask along +Z with recessed heads and brass spigot."""
        ir = int(math.ceil(radius + 2.0))
        hoop_zs = {1, 2, 5, length - 6, length - 3, length - 2}
        for dz in range(length):
            t = (dz + 0.5) / max(1, length)
            bulge = 1.0 + 0.14 * math.sin(t * math.pi)
            r_cur = radius * bulge
            is_hoop = dz in hoop_zs
            is_head_recess = dz in (0, length - 1)
            is_head_face = dz in (1, length - 2)
            for dx in range(-ir, ir + 1):
                for dy in range(-ir, ir + 1):
                    d = math.hypot(dx, dy)
                    if is_hoop and (r_cur - 0.8) <= d <= (r_cur + 0.65):
                        ang = math.atan2(dy, dx)
                        is_rivet = abs((ang % (math.pi / 4.0)) - math.pi / 8.0) < 0.12 and dz in (1, length - 2)
                        col = rivet_col if is_rivet else hoop_col
                    elif d <= r_cur + 0.12:
                        if is_head_recess and d < r_cur - 1.15:
                            continue  # recessed head depth
                        if is_head_face and d < r_cur - 1.15:
                            col = head_seam_col if (dx % 3 == 0) else head_col
                        else:
                            ang = math.atan2(dy, dx)
                            seg = int(math.floor((ang + math.pi) / (2.0 * math.pi) * 14.0))
                            col = (stave_a, stave_b, stave_c)[seg % 3]
                    else:
                        continue
                    self.set_vox(int(round(cx)) + dx, int(round(cy)) + dy, z0 + dz, col)

        # Front brass tap spigot (+Z)
        tx = int(round(cx))
        ty = int(round(cy)) - int(round(radius * 0.48))
        tz = z0 + length - 1
        self.fill_box(tx - 1, ty - 1, tz - 1, tx + 2, ty + 2, tz + 1, head_col)
        self.fill_box(tx, ty, tz, tx + 1, ty + 1, tz + 3, tap_col)
        self.set_vox(tx, ty - 1, tz + 2, tap_col)
        self.fill_box(tx - 1, ty + 1, tz + 1, tx + 2, ty + 2, tz + 2, "blonde_gold")
        # Top wooden bung cork
        bx, by, bz = tx, int(round(cy + radius * 1.12)), z0 + length // 2
        self.fill_box(bx, by - 1, bz, bx + 1, by + 1, bz + 1, head_col)
        self.set_vox(bx, by + 1, bz, "oak_light")

    def draw_angled_wine_bottle_z(
        self,
        bx: int,
        by: int,
        z_back: int,
        z_front: int,
        *,
        rise_y: int = 2,
        body_col: str,
        hi_col: str,
        seal_col: str = "crimson_ribbon",
        cork_col: str = "plaster_cream",
    ) -> None:
        """Draw a 2x2-bodied angled wine bottle sloping slightly upward toward +Z."""
        mid_z = (z_back + z_front) // 2
        # Back resting half
        self.fill_box(bx, by, z_back, bx + 2, by + 2, mid_z + 1, body_col)
        # Front angled shoulder & body
        self.fill_box(bx, by + 1, mid_z, bx + 2, by + 3, z_front - 2, body_col)
        self.set_vox(bx + 1, by + 2, z_front - 3, hi_col)
        # Narrow bottle neck sloping up
        ny = by + rise_y
        self.set_vox(bx, ny, z_front - 2, body_col)
        self.set_vox(bx + 1, ny, z_front - 2, body_col)
        self.set_vox(bx, ny, z_front - 1, seal_col)
        self.set_vox(bx, ny, z_front, cork_col)


def assert_connected_and_grounded(
    grid: np.ndarray,
    asset_id: str,
    *,
    require_single_component: bool = True,
) -> None:
    """Verify every occupied voxel has a 6-connected path to y=0 and forms a single connected component."""
    occ = grid >= 0
    total = int(np.sum(occ))
    if total == 0:
        raise ValueError(f"{asset_id}: grid has 0 occupied voxels")

    # 1. Groundedness check via 6-connected flood from y=0
    grounded = np.zeros_like(occ, dtype=bool)
    grounded[:, 0, :] = occ[:, 0, :]
    if not np.any(grounded):
        raise AssertionError(f"{asset_id}: no voxels touching y=0")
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
        sample = list(zip(xs[:10].tolist(), ys[:10].tolist(), zs[:10].tolist()))
        raise AssertionError(f"{asset_id}: found {floating} floating voxels! sample={sample}")

    # 2. Single 6-connected component check
    if require_single_component:
        w, h, d = grid.shape
        xs0, ys0, zs0 = np.where(occ)
        start = (int(xs0[0]), int(ys0[0]), int(zs0[0]))
        visited = np.zeros_like(occ, dtype=bool)
        visited[start] = True
        q = deque([start])
        count = 0
        while q:
            x, y, z = q.popleft()
            count += 1
            for nx, ny, nz in (
                (x + 1, y, z),
                (x - 1, y, z),
                (x, y + 1, z),
                (x, y - 1, z),
                (x, y, z + 1),
                (x, y, z - 1),
            ):
                if 0 <= nx < w and 0 <= ny < h and 0 <= nz < d and occ[nx, ny, nz] and not visited[nx, ny, nz]:
                    visited[nx, ny, nz] = True
                    q.append((nx, ny, nz))
        if count != total:
            ux, uy, uz = np.where(occ & (~visited))
            sample = list(zip(ux[:10].tolist(), uy[:10].tolist(), uz[:10].tolist()))
            raise AssertionError(
                f"{asset_id}: expected 1 connected component, visited {count}/{total} voxels; unvisited sample={sample}"
            )


# ---------------------------------------------------------------------------
# 1. int_chandelier_vox (~1.60 x 1.28 x 1.60m)
# ---------------------------------------------------------------------------

def build_int_chandelier(palette: PaletteV5) -> tuple[R15InteriorCanvas, dict[str, Any]]:
    w, h, d = 44, 32, 44  # ~1.60m x 1.28m x 1.60m
    vc = R15InteriorCanvas(w, h, d, palette, seed=5101, origin_voxel=(w * 0.5, 0.0, d * 0.5))
    cx, cz = 21.5, 21.5

    # 1. Wrought-iron wide circular wheel frame (y=0..4, centered around cx=21.5, cz=21.5)
    r_mid = 18.6
    for x in range(w):
        for z in range(d):
            dist = math.hypot(x - cx, z - cz)
            if 17.1 <= dist <= 19.9:
                for y in range(0, 5):
                    if y == 2 and dist >= 18.8:
                        col = "brass_gold"
                    elif y == 4:
                        col = "steel_dark"
                    elif y == 0:
                        col = "slate_charcoal"
                    else:
                        col = "steel_dark" if (x + z) % 4 == 0 else "slate_charcoal"
                    vc.set_vox(x, y, z, col)
            elif 6.8 <= dist <= 8.6:
                # Inner concentric forged ring
                for y in range(1, 4):
                    vc.set_vox(x, y, z, "brass_gold" if y == 3 else "slate_charcoal")

    # 2. Central bottom hub & long central forged iron rod (y=0..27)
    vc.fill_cylinder_y(cx + 0.5, cz + 0.5, 1, 5, 3.2, "slate_charcoal")
    vc.fill_cylinder_y(cx + 0.5, cz + 0.5, 2, 4, 3.4, "brass_gold")
    vc.fill_box(21, 0, 21, 23, 2, 23, "brass_gold")  # central bottom finial touches y=0

    # 8 radial wrought-iron wheel spokes connecting hub -> inner ring -> outer wheel (y=1..3)
    for k in range(8):
        ang = k * math.pi / 4.0
        ca, sa = math.cos(ang), math.sin(ang)
        p_in = (cx + 1.5 * ca, 2.0, cz + 1.5 * sa)
        p_out = (cx + r_mid * ca, 2.0, cz + r_mid * sa)
        vc.draw_line_6conn(p_in, p_out, 0.80, "slate_charcoal")
        # Brass joint collar mid-spoke
        mx, mz = int(round(cx + 12.8 * ca)), int(round(cz + 12.8 * sa))
        vc.fill_box(mx, 1, mz, mx + 2, 4, mz + 2, "brass_gold")

    # Central vertical hanging rod (2x2 core, y=4..27) + ornamental brass collars
    vc.fill_box(21, 4, 21, 23, 27, 23, "slate_charcoal")
    vc.fill_box(22, 4, 22, 23, 27, 23, "steel_dark")
    for cy_collar in (11, 18, 24):
        vc.fill_cylinder_y(cx + 0.5, cz + 0.5, cy_collar, cy_collar + 2, 2.1, "brass_gold")
        vc.fill_cylinder_y(cx + 0.5, cz + 0.5, cy_collar + 1, cy_collar + 2, 2.4, "blonde_gold")

    # 3. 4 Sleek diagonal wrought-iron chains linking upper rod collar (y=25) down to wheel rim (y=4)
    for k in range(4):
        ang = k * math.pi / 2.0 + math.pi / 4.0
        ca, sa = math.cos(ang), math.sin(ang)
        p_top = (cx + 1.6 * ca, 25.0, cz + 1.6 * sa)
        p_bot = (cx + (r_mid - 0.3) * ca, 4.0, cz + (r_mid - 0.3) * sa)

        def chain_color(idx: int, pos: tuple[int, int, int]) -> str:
            band = (pos[1] + idx) % 3
            if band == 0:
                return "steel_mid"
            if band == 1:
                return "slate_charcoal"
            return "steel_dark"

        vc.draw_line_6conn(p_top, p_bot, 0.52, chain_color)
        # Top & bottom brass clevis shackles
        tx, tz = int(round(cx + 2.2 * ca)), int(round(cz + 2.2 * sa))
        bx, bz = int(round(cx + (r_mid - 0.5) * ca)), int(round(cz + (r_mid - 0.5) * sa))
        vc.fill_box(tx, 24, tz, tx + 2, 26, tz + 2, "brass_gold")
        vc.fill_box(bx, 3, bz, bx + 2, 5, bz + 2, "brass_gold")

    # 4. 8 Tall White Candles + Brass Drip Saucers + Orange-Yellow Flames on outer rim
    for k in range(8):
        ang = k * math.pi / 4.0 + math.pi / 8.0
        ca, sa = math.cos(ang), math.sin(ang)
        cdx = int(round(cx + r_mid * ca))
        cdz = int(round(cz + r_mid * sa))
        # Brass drip pan saucer sitting cleanly on y=4 rim
        vc.fill_box(cdx - 1, 4, cdz - 1, cdx + 2, 5, cdz + 2, "brass_gold")
        vc.set_vox(cdx, 5, cdz, "blonde_gold")
        # 2x2 tall cream-white candle body (y=5..10/11) with subtle height variation
        top_y = 10 if (k % 2 == 0) else 11
        vc.fill_box(cdx, 5, cdz, cdx + 2, top_y, cdz + 2, "plaster_cream")
        vc.fill_box(cdx, 5, cdz, cdx + 1, top_y - 1, cdz + 1, "ivory_bone")
        # Melted wax drip detail on side
        vc.set_vox(cdx + 1, 6, cdz + 1, "plaster_warm")
        # Glowing orange-yellow flame (y=top_y .. top_y+3)
        vc.set_vox(cdx, top_y, cdz, "sunflower_yellow")
        vc.set_vox(cdx + 1, top_y, cdz + 1, "sunflower_yellow")
        vc.set_vox(cdx, top_y + 1, cdz, "bakery_amber")
        vc.set_vox(cdx, top_y + 2, cdz, "terracotta_bright")

    # 5. Top cross wrought-iron hanging ring (y=26..31, top reaches 32*0.04 = 1.28m)
    vc.fill_box(19, 26, 21, 25, 27, 23, "slate_charcoal")
    vc.fill_box(21, 26, 19, 23, 27, 25, "slate_charcoal")
    vc.fill_box(20, 26, 20, 24, 27, 24, "brass_gold")
    vc.draw_ring_3d((cx + 0.5, 29.0, cz + 0.5), (1.0, 0.0, 0.0), 2.5, 0.52, "slate_charcoal", segments=48)
    vc.draw_ring_3d((cx + 0.5, 29.0, cz + 0.5), (0.0, 0.0, 1.0), 2.5, 0.52, "steel_dark", segments=48)
    vc.set_vox(21, 31, 21, "brass_gold")
    vc.set_vox(22, 31, 22, "brass_gold")

    return vc, {
        "display_name": "铁艺轮式蜡烛吊灯",
        "facing": "+Z",
        "hang_offset_y": 1.28,
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": [],
    }


# ---------------------------------------------------------------------------
# 2. int_wine_rack_casks_vox (~2.80 x 2.40 x 0.88m)
# ---------------------------------------------------------------------------

def build_int_wine_rack_casks(palette: PaletteV5) -> tuple[R15InteriorCanvas, dict[str, Any]]:
    w, h, d = 70, 60, 22  # 2.80m x 2.40m x 0.88m
    vc = R15InteriorCanvas(w, h, d, palette, seed=5102, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # 1. Grounded floor frame, solid walnut back wall & lower barrel cradles (y=0..27)
    vc.fill_box(1, 0, 1, w - 1, 3, 20, "walnut_timber")
    vc.fill_box(2, 0, 1, w - 2, 2, 19, "deep_espresso")
    vc.fill_box(1, 0, 1, w - 1, 57, 3, "deep_espresso")  # solid cabinet back
    vc.fill_box(2, 2, 2, w - 2, 56, 3, "walnut_timber")

    # Outer & bay vertical pilasters
    for px0, px1 in ((1, 4), (23, 25), (45, 47), (w - 4, w - 1)):
        vc.fill_box(px0, 0, 1, px1, 57, 19, "walnut_timber")
        vc.fill_box(px0, 0, 18, px1, 57, 20, "chestnut_dark")

    # Notched timber barrel cradles resting at y=2..8
    cask_xs = (13.5, 35.0, 56.5)
    for cx in cask_xs:
        ix = int(round(cx))
        vc.fill_box(ix - 8, 2, 4, ix + 8, 8, 17, "walnut_timber")
        # Carve semicircular saddle notch for barrel belly
        for x in range(ix - 8, ix + 9):
            for y in range(4, 9):
                if math.hypot(x - cx, y - 14.0) < 7.8:
                    vc.carve_box(x, y, 4, x + 1, y + 1, 17)
        # Re-anchor floor plinth underneath notch
        vc.fill_box(ix - 8, 0, 3, ix + 8, 4, 18, "walnut_timber")

    # 2. Three large horizontal hooped oak casks facing +Z (y=5..23)
    for idx, cx in enumerate(cask_xs):
        staves = ("oak_mid", "oak_light", "dirt_road_warm") if idx != 1 else ("oak_light", "oak_mid", "dirt_road_warm")
        vc.fill_barrel_z(
            cx,
            14.0,
            2,
            17,
            7.8,
            hoop_col="slate_charcoal",
            rivet_col="steel_mid",
            stave_a=staves[0],
            stave_b=staves[1],
            stave_c=staves[2],
            head_col="walnut_timber",
            head_seam_col="deep_espresso",
            tap_col="brass_gold",
        )
        # Brass cellar medallion tag on barrel front head
        ix = int(round(cx))
        vc.fill_box(ix - 1, 15, 17, ix + 2, 17, 18, "brass_gold")

    # Middle counter ledge separating barrels & upper wine rack (y=24..27)
    vc.fill_box(0, 24, 1, w, 27, 20, "walnut_timber")
    vc.fill_box(0, 25, 19, w, 27, 21, "oak_mid")
    vc.fill_box(1, 24, 19, w - 1, 25, 21, "brass_gold")

    # 3. Upper deep walnut 3x3 wine cubbies (y=27..56)
    # Horizontal shelf dividers
    for sy in (36, 46):
        vc.fill_box(4, sy, 2, w - 4, sy + 2, 19, "walnut_timber")
        vc.fill_box(4, sy + 1, 18, w - 4, sy + 2, 20, "chestnut_dark")

    # 9 Cubby interior spans: cols (4..23), (25..45), (47..66); rows (27..36), (38..46), (48..56)
    col_spans = [(4, 23), (25, 45), (47, 66)]
    row_spans = [(27, 36), (38, 46), (48, 56)]
    bottle_palettes = [
        ("crimson_ribbon", "flower_pink", "crimson_ribbon"),     # Ruby red wine
        ("leaf_forest", "meadow_light", "brass_gold"),         # Emerald dry white
        ("bakery_amber", "sunflower_yellow", "terracotta_dark"),  # Amber brandy
        ("royal_navy", "wind_cyan_bright", "brass_gold"),      # Sapphire icewine
        ("terracotta_dark", "terracotta_bright", "plaster_cream"),
        ("morris_coat_green", "wind_cyan_bright", "crimson_ribbon"),
    ]

    for r_idx, (y0, y1) in enumerate(row_spans):
        for c_idx, (x0, x1) in enumerate(col_spans):
            # Center-top and center-bottom cubbies feature upright ceramic flagons + wine jugs
            if (r_idx, c_idx) in ((1, 1), (2, 1)):
                # Upright wine decanters & ceramic flagons positioned forward for clear readability
                cx_mid = (x0 + x1) // 2
                # Left tall amber carafe + brass goblet
                vc.fill_box(x0 + 2, y0, 12, x0 + 6, y0 + 5, 16, "bakery_amber")
                vc.fill_box(x0 + 3, y0 + 5, 13, x0 + 5, y0 + 7, 15, "sunflower_yellow")
                vc.set_vox(x0 + 5, y0 + 4, 14, "brass_gold")
                vc.fill_box(x0 + 6, y0, 14, x0 + 8, y0 + 3, 16, "brass_gold")
                # Center stout tavern ceramic flagon with handle
                vc.fill_cylinder_y(cx_mid, 14.0, y0, y0 + 5, 2.8, "terracotta_mid")
                vc.fill_cylinder_y(cx_mid, 14.0, y0 + 5, y0 + 7, 1.4, "plaster_warm")
                vc.fill_box(cx_mid + 2, y0 + 2, 13, cx_mid + 4, y0 + 5, 15, "brass_gold")
                vc.set_vox(cx_mid, y0 + 7, 14, "oak_light")
                # Right tall emerald bottle + blue ceramic jug
                vc.fill_box(x1 - 5, y0, 11, x1 - 2, y0 + 6, 14, "leaf_forest")
                vc.fill_box(x1 - 4, y0 + 6, 12, x1 - 3, y0 + 8, 13, "crimson_ribbon")
                vc.fill_box(x1 - 8, y0, 14, x1 - 4, y0 + 4, 18, "royal_navy")
                vc.set_vox(x1 - 6, y0 + 4, 16, "brass_gold")
                continue

            # Slanted wooden cradle rail at front & back of cubby to support tilted bottles
            vc.fill_box(x0, y0, 4, x1, y0 + 1, 7, "oak_mid")
            vc.fill_box(x0, y0, 13, x1, y0 + 2, 16, "oak_mid")

            # Diagonal X-cross lattice in outer upper cubbies
            if r_idx == 2 and c_idx in (0, 2):
                vc.draw_line_6conn((x0 + 1, y0 + 1, 15.0), (x1 - 2, y1 - 1, 15.0), 0.45, "oak_mid")
                vc.draw_line_6conn((x1 - 2, y0 + 1, 15.0), (x0 + 1, y1 - 1, 15.0), 0.45, "oak_mid")

            # Lower row of tightly packed tilted bottles
            bx = x0 + 1
            b_step = 0
            while bx + 2 <= x1 - 1:
                bcol, hcol, scol = bottle_palettes[(r_idx * 5 + c_idx * 3 + b_step) % len(bottle_palettes)]
                vc.draw_angled_wine_bottle_z(
                    bx, y0, 4, 18 + (b_step % 2), rise_y=2, body_col=bcol, hi_col=hcol, seal_col=scol
                )
                bx += 3
                b_step += 1

            # Slanted wooden cradle rail supporting the second staggered bottle row
            vc.fill_box(x0, y0 + 2, 5, x1, y0 + 3, 7, "walnut_timber")
            vc.fill_box(x0, y0 + 3, 12, x1, y0 + 4, 14, "walnut_timber")

            # Second staggered row nested on cradle rails
            bx2 = x0 + 2
            while bx2 + 2 <= x1 - 2:
                bcol, hcol, scol = bottle_palettes[(r_idx * 3 + c_idx * 7 + bx2) % len(bottle_palettes)]
                vc.draw_angled_wine_bottle_z(
                    bx2, y0 + 3, 4, 17 + ((bx2 + r_idx) % 2), rise_y=2, body_col=bcol, hi_col=hcol, seal_col=scol
                )
                bx2 += 4

    # 4. Ornate walnut & brass top cornice crown (y=56..60)
    vc.fill_box(0, 56, 1, w, 59, 20, "walnut_timber")
    vc.fill_box(0, 58, 1, w, 60, 21, "chestnut_dark")
    vc.fill_box(1, 57, 19, w - 1, 58, 21, "brass_gold")
    # Center Windbell tavern crest badge
    vc.fill_box(31, 56, 19, 39, 60, 22, "brass_gold")
    vc.fill_box(33, 57, 20, 37, 59, 22, "crimson_ribbon")

    colliders = [vc.box_to_collider("wine_rack_casks_body", 0, 0, 1, w, 58, 20, "solid")]
    return vc, {
        "display_name": "老酒馆双层橡木酒桶与藏酒格架",
        "facing": "+Z",
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# 3. int_armor_stand_vox (~1.12 x 2.04 x 0.88m)
# ---------------------------------------------------------------------------

def build_int_armor_stand(palette: PaletteV5) -> tuple[R15InteriorCanvas, dict[str, Any]]:
    w, h, d = 30, 51, 22  # ~1.12m x 2.04m x 0.88m
    vc = R15InteriorCanvas(w, h, d, palette, seed=5103, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # 1. Sturdy octagonal wooden pedestal base & T-stand (y=0..4)
    vc.fill_box(4, 0, 4, 26, 2, 18, "walnut_timber")
    vc.fill_box(5, 2, 5, 25, 4, 17, "oak_mid")
    # Chamfered plinth corners & brass corner studs
    for cx_b in (4, 24):
        for cz_b in (4, 16):
            vc.carve_box(cx_b, 0, cz_b, cx_b + 2, 2, cz_b + 2)
            vc.set_vox(cx_b + (1 if cx_b == 4 else 0), 2, cz_b + (1 if cz_b == 4 else 0), "brass_gold")
    # Extended right plinth butt socket for the halberd shaft
    vc.fill_box(22, 0, 9, 28, 4, 15, "walnut_timber")
    vc.fill_box(23, 2, 10, 27, 4, 14, "oak_mid")
    vc.fill_box(23, 3, 11, 26, 5, 14, "brass_gold")

    # Central wooden T-stand pole & shoulder cross-arm inside torso
    vc.fill_box(14, 4, 9, 16, 40, 11, "walnut_timber")
    vc.fill_box(8, 33, 9, 22, 35, 11, "oak_mid")

    # 2. Sabaton boots, greaves, knee poleyns & thigh cuisses (y=4..22)
    for lx0 in (9, 17):
        vc.fill_box(lx0, 4, 8, lx0 + 4, 7, 15, "steel_dark")
        vc.fill_box(lx0 + 1, 5, 12, lx0 + 3, 6, 16, "silver_steel_hi")
        vc.fill_box(lx0 + 1, 7, 9, lx0 + 3, 13, 13, "steel_mid")
        vc.fill_box(lx0 + 1, 7, 12, lx0 + 3, 13, 14, "silver_steel_hi")
        vc.fill_box(lx0, 13, 9, lx0 + 4, 16, 14, "silver_steel_hi")
        vc.set_vox(lx0 + 1, 14, 14, "brass_gold")
        vc.fill_box(lx0 + 1, 16, 9, lx0 + 3, 22, 13, "steel_mid")
        vc.fill_box(lx0 + 1, 16, 12, lx0 + 3, 22, 14, "silver_steel_hi")

    # 3. Tassets, leather/brass belt & sculpted gold-trimmed breastplate (y=21..36)
    vc.fill_box(9, 21, 8, 21, 25, 14, "steel_mid")
    vc.fill_box(9, 21, 13, 21, 22, 15, "brass_gold")
    vc.fill_box(10, 24, 8, 20, 26, 15, "walnut_timber")
    vc.fill_box(13, 24, 14, 17, 26, 16, "brass_gold")

    # Breastplate & backplate
    vc.fill_box(10, 26, 7, 20, 36, 14, "steel_mid")
    vc.fill_box(11, 27, 13, 19, 35, 15, "silver_steel_hi")
    vc.fill_box(13, 28, 14, 17, 34, 16, "silver_steel_hi")
    # Windbell gold filigree chest crest & blue jewel
    vc.fill_box(12, 31, 15, 18, 34, 16, "brass_gold")
    vc.fill_box(14, 29, 15, 16, 35, 16, "brass_gold")
    vc.set_vox(15, 32, 16, "sky_dress_blue")
    vc.fill_box(11, 35, 9, 19, 37, 14, "brass_gold")

    # 4. Pauldrons, left arm & right arm gripping halberd (y=22..37)
    vc.fill_box(6, 32, 8, 11, 37, 14, "silver_steel_hi")
    vc.fill_box(6, 32, 8, 11, 33, 14, "brass_gold")
    vc.fill_box(6, 25, 9, 9, 32, 13, "steel_mid")
    vc.fill_box(6, 22, 9, 9, 25, 13, "silver_steel_hi")
    # Right pauldron & arm reaching out to grip halberd at x=23..25, z=11..13
    vc.fill_box(19, 32, 8, 24, 37, 14, "silver_steel_hi")
    vc.fill_box(19, 32, 8, 24, 33, 14, "brass_gold")
    vc.fill_box(20, 27, 10, 23, 32, 13, "steel_mid")
    vc.fill_box(21, 25, 10, 26, 29, 14, "silver_steel_hi")
    vc.fill_box(22, 26, 13, 25, 28, 14, "brass_gold")

    # 5. Sleek pointed knight armet helmet with V-beak visor & blue plume (y=36..50)
    vc.fill_box(12, 36, 9, 18, 38, 13, "steel_dark")
    vc.fill_box(11, 38, 7, 19, 45, 14, "silver_steel_hi")
    vc.fill_box(12, 45, 8, 18, 47, 13, "silver_steel_hi")
    # Chivalric pointed visor V-beak & gleaming silver bevor (no snout dark gap)
    vc.fill_box(12, 39, 13, 18, 43, 15, "silver_steel_hi")
    vc.fill_box(13, 40, 15, 17, 43, 16, "silver_steel_hi")
    vc.set_vox(15, 41, 16, "steel_mid")
    vc.fill_box(12, 43, 14, 18, 44, 16, "roast_ink")  # crisp narrow dark eye slit
    vc.set_vox(15, 43, 15, "silver_steel_hi")  # central nasal guard dividing eye slit!
    vc.fill_box(12, 44, 13, 18, 45, 15, "brass_gold")  # golden brow band
    # Helmet crest & Windbell-blue trailing plume
    vc.fill_box(14, 46, 8, 16, 48, 13, "brass_gold")
    vc.fill_box(14, 47, 6, 16, 50, 11, "sky_dress_blue")
    vc.fill_box(14, 44, 4, 16, 48, 8, "royal_navy")
    vc.fill_box(14, 41, 4, 16, 45, 6, "sky_dress_blue")

    # 6. Flowing Windbell-blue cape flaring wide around back & sides (y=6..36, z=2..8)
    for y in range(6, 36):
        t = (35 - y) / 29.0
        half_w = 5.5 + 5.0 * t  # flares out to x=4..26 so cape frames silhouette from 3/4 view!
        z_back = int(round(6.8 - 3.4 * math.sin(t * math.pi * 0.72)))
        for x in range(int(round(15 - half_w)), int(round(15 + half_w)) + 1):
            wave = int(round(math.sin((x - 15) * 0.72) * 0.9))
            zc = max(2, min(8, z_back + wave))
            for dz in range(2):
                if y <= 7:
                    col = "brass_gold"
                elif wave < 0:
                    col = "royal_navy"
                elif wave > 0:
                    col = "sky_dress_blue"
                else:
                    col = "deep_indigo" if (x + y) % 5 == 0 else "royal_navy"
                vc.set_vox(x, y, zc + dz, col)
    vc.fill_box(8, 33, 6, 22, 36, 9, "royal_navy")
    vc.fill_box(9, 34, 8, 11, 36, 10, "brass_gold")
    vc.fill_box(19, 34, 8, 21, 36, 10, "brass_gold")

    # 7. Bright silver long-shafted halberd held upright on right (x=23..29, y=3..51)
    vc.fill_box(23, 3, 11, 25, 40, 13, "walnut_timber")
    vc.fill_box(23, 3, 12, 24, 40, 13, "oak_mid")
    vc.fill_box(23, 37, 11, 25, 40, 13, "brass_gold")
    vc.fill_box(23, 40, 11, 25, 47, 13, "steel_mid")
    vc.fill_box(24, 40, 11, 25, 51, 13, "silver_steel_hi")
    # Crescent axe blade extending toward +X
    vc.fill_box(25, 39, 11, 28, 46, 13, "steel_mid")
    vc.fill_box(27, 38, 11, 29, 47, 13, "silver_steel_hi")
    vc.carve_box(28, 38, 11, 29, 39, 13)
    vc.carve_box(28, 46, 11, 29, 47, 13)
    # Rear armor-piercing fluke hook
    vc.fill_box(21, 41, 11, 23, 44, 13, "silver_steel_hi")
    vc.set_vox(20, 43, 12, "steel_mid")

    colliders = [vc.box_to_collider("armor_stand_body", 4, 0, 4, 28, 48, 18, "solid")]
    return vc, {
        "display_name": "全身骑士亮银板甲与披风展示架",
        "facing": "+Z",
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# 4. int_alchemy_cauldron_orrery_vox (~2.20 x 2.60 x 2.20m)
# ---------------------------------------------------------------------------

def build_int_alchemy_cauldron_orrery(palette: PaletteV5) -> tuple[R15InteriorCanvas, dict[str, Any]]:
    w, h, d = 55, 65, 55  # 2.20m x 2.60m x 2.20m
    vc = R15InteriorCanvas(w, h, d, palette, seed=5104, origin_voxel=(w * 0.5, 0.0, d * 0.5))
    cx, cz = 27.0, 27.0  # voxel center 27.5

    # 1. Stepped stone magic-circle dais (y=0..7)
    stone_cols = ("paver_mid", "stone_cool_mid", "sandstone_warm", "stone_grout_dark")
    for x in range(w):
        for z in range(d):
            dist = math.hypot(x - cx, z - cz)
            if dist <= 23.0:
                col = stone_cols[(x * 3 + z * 5) % len(stone_cols)]
                for y in range(0, 3):
                    vc.set_vox(x, y, z, "stone_grout_dark" if y == 0 and dist > 21.8 else col)
            if dist <= 19.0:
                for y in range(3, 6):
                    if 16.0 <= dist <= 17.3 and y == 5:
                        ang = math.atan2(z - cz, x - cx)
                        is_card = abs((ang % (math.pi / 4.0))) < 0.14
                        rc = "brass_gold" if is_card else ("wind_cyan_bright" if (x + z) % 2 == 0 else "slime_teal")
                    else:
                        rc = "paver_light" if (x // 3 + z // 3) % 2 == 0 else "paver_mid"
                    vc.set_vox(x, y, z, rc)
            # Central sunken glowing coal brazier bed (y=4..7)
            if dist <= 9.2:
                vc.set_vox(x, 4, z, "roast_ink")
                if dist <= 7.8:
                    ember = (
                        "sunflower_yellow"
                        if dist < 3.5 and (x + z) % 3 == 0
                        else ("bakery_amber" if (x + z) % 2 == 0 else "terracotta_bright")
                    )
                    vc.set_vox(x, 5, z, ember)
                    if dist < 5.2 and (x * 7 + z * 3) % 5 == 0:
                        vc.set_vox(x, 6, z, "terracotta_dark")

    # 4 bronze & iron tripod feet supporting cauldron above embers (y=5..11)
    for k in range(4):
        ang = k * math.pi / 2.0 + math.pi / 4.0
        fx = int(round(cx + 8.8 * math.cos(ang)))
        fz = int(round(cz + 8.8 * math.sin(ang)))
        vc.fill_box(fx - 1, 5, fz - 1, fx + 2, 11, fz + 2, "walnut_timber")
        vc.fill_box(fx, 6, fz, fx + 1, 10, fz + 1, "brass_gold")

    # 2. Large Bronze Alchemy Cauldron (y=8..26)
    for y in range(8, 26):
        if y < 17:
            t = (y - 8) / 8.0
            r_out = 7.0 + 6.5 * math.sin(t * math.pi * 0.5)
        elif y < 23:
            t = (y - 17) / 6.0
            r_out = 13.5 - 1.8 * t
        else:
            # Rolled flared rim
            r_out = 12.8
        r_in = max(0.0, r_out - 2.3) if y >= 12 else 0.0
        for x in range(11, 44):
            for z in range(11, 44):
                dist = math.hypot(x - cx, z - cz)
                if r_in <= dist <= r_out:
                    if y >= 23 or y in (16, 17):
                        col = "brass_gold" if (x + z + y) % 5 != 0 else "blonde_shadow"
                    elif (x * 5 + y * 3 + z * 7) % 17 == 0:
                        col = "slime_teal_dark"  # subtle aged bronze verdigris patina
                    elif (x + z) % 4 == 0:
                        col = "chestnut_dark"
                    else:
                        col = "terracotta_dark" if y > 13 else "walnut_timber"
                    vc.set_vox(x, y, z, col)

    # Twin bronze ring handles on cauldron sides (±X)
    for sx in (13, 41):
        vc.fill_box(sx - 1, 18, 25, sx + 2, 21, 30, "brass_gold")
        vc.fill_box(sx, 16, 26, sx + 1, 18, 29, "terracotta_dark")

    # Emerald/cyan glowing bubbling magic potion inside cauldron (y=19..28)
    for y in range(19, 25):
        for x in range(16, 39):
            for z in range(16, 39):
                dist = math.hypot(x - cx, z - cz)
                if dist <= 10.6:
                    swirl = math.sin(dist * 0.8 + math.atan2(z - cz, x - cx) * 2.0)
                    if dist < 4.5 or swirl > 0.45:
                        pcol = "wind_cyan_bright"
                    elif swirl > -0.2:
                        pcol = "slime_teal"
                    else:
                        pcol = "slime_teal_dark"
                    if y == 24 and (x * 7 + z * 11) % 13 == 0:
                        pcol = "meadow_light"
                    vc.set_vox(x, y, z, pcol)

    # Raised 3D potion bubbles connected to liquid surface (y=24..28)
    bubbles = [
        (25, 25, 29, 1.8, "wind_cyan_bright"),
        (30, 25, 25, 1.6, "slime_teal"),
        (27, 25, 31, 1.4, "meadow_light"),
        (23, 25, 25, 1.3, "wind_cyan_bright"),
        (31, 25, 30, 1.2, "meadow_light"),
    ]
    for bx, by, bz, br, bcol in bubbles:
        for dx in range(-2, 3):
            for dy in range(0, 3):
                for dz in range(-2, 3):
                    if dx * dx + dy * dy + dz * dz <= br * br:
                        vc.set_vox(bx + dx, by + dy, bz + dz, bcol)

    # 3. Heavy stone & wrought-bronze rear gantry column + sweeping C-arch bracket (y=2..63, -Z side)
    vc.fill_box(24, 2, 3, 31, 25, 10, "stone_cool_mid")
    vc.fill_box(25, 2, 4, 30, 24, 9, "paver_mid")
    vc.fill_box(23, 5, 2, 32, 8, 11, "brass_gold")
    vc.fill_box(23, 22, 2, 32, 26, 11, "brass_gold")

    # Sweeping dark-bronze C-arch spine with brass trim rising behind & over the orrery
    arch_pts: list[tuple[float, float, float]] = [
        (27.5, 24.0, 6.5),
        (27.5, 34.0, 4.0),
        (27.5, 45.0, 3.5),
        (27.5, 55.0, 6.5),
        (27.5, 61.0, 14.0),
        (27.5, 63.0, 23.0),
        (27.5, 63.0, 27.5),
    ]
    vc.draw_curve_6conn(
        arch_pts,
        1.10,
        lambda idx, pos: "brass_gold" if idx % 6 == 0 else "walnut_timber",
    )
    # Rear horizontal bronze/brass cradle arm & top hanging pivot pin into outer orrery ring
    vc.draw_line_6conn((27.5, 45.0, 4.0), (27.5, 45.0, 13.0), 0.90, "walnut_timber")
    vc.draw_line_6conn((27.5, 45.0, 10.5), (27.5, 45.0, 13.5), 0.85, "brass_gold")
    vc.draw_line_6conn((27.5, 63.0, 27.5), (27.5, 58.5, 27.5), 0.85, "brass_gold")

    # 4. Three-tier crisp gilded brass armillary rings + center blue crystal star core
    orr_c = (27.5, 45.0, 27.5)

    def brass_ring_col(idx: int, pos: tuple[int, int, int]) -> str:
        if (idx // 8) % 2 == 0:
            return "blonde_gold" if (pos[1] + pos[0]) % 3 == 0 else "brass_gold"
        return "sunflower_yellow" if idx % 5 == 0 else "brass_gold"

    n1 = (1.0, 0.0, 0.0)
    n2_raw = (0.45, 0.78, 0.43)
    n3_raw = (-0.52, 0.68, 0.52)

    def _norm(v: tuple[float, float, float]) -> tuple[float, float, float]:
        l = math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])
        return (v[0] / l, v[1] / l, v[2] / l)

    def _cross(a: tuple[float, float, float], b: tuple[float, float, float]) -> tuple[float, float, float]:
        return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])

    n2 = _norm(n2_raw)
    n3 = _norm(n3_raw)

    r1, r2, r3 = 14.5, 11.0, 7.6
    vc.draw_ring_3d(orr_c, n1, r1, 0.70, brass_ring_col, segments=160)
    vc.draw_ring_3d(orr_c, n2, r2, 0.62, brass_ring_col, segments=140)
    vc.draw_ring_3d(orr_c, n3, r3, 0.56, brass_ring_col, segments=120)

    # Gimbal pivot pins connecting Ring 1 <-> Ring 2 and Ring 2 <-> Ring 3
    ax12 = _norm(_cross(n1, n2))
    ax23 = _norm(_cross(n2, n3))
    for sgn in (-1.0, 1.0):
        vc.draw_line_6conn(
            (orr_c[0] + sgn * r2 * ax12[0], orr_c[1] + sgn * r2 * ax12[1], orr_c[2] + sgn * r2 * ax12[2]),
            (orr_c[0] + sgn * r1 * ax12[0], orr_c[1] + sgn * r1 * ax12[1], orr_c[2] + sgn * r1 * ax12[2]),
            0.55,
            "blonde_gold",
        )
        vc.draw_line_6conn(
            (orr_c[0] + sgn * r3 * ax23[0], orr_c[1] + sgn * r3 * ax23[1], orr_c[2] + sgn * r3 * ax23[2]),
            (orr_c[0] + sgn * r2 * ax23[0], orr_c[1] + sgn * r2 * ax23[1], orr_c[2] + sgn * r2 * ax23[2]),
            0.55,
            "blonde_gold",
        )

    # Central brass spindle crossing Ring 3 straight through Blue Crystal Star Core
    sp_dir = _norm(_cross(n3, (0.0, 1.0, 0.0)))
    vc.draw_line_6conn(
        (orr_c[0] - r3 * sp_dir[0], orr_c[1] - r3 * sp_dir[1], orr_c[2] - r3 * sp_dir[2]),
        (orr_c[0] + r3 * sp_dir[0], orr_c[1] + r3 * sp_dir[1], orr_c[2] + r3 * sp_dir[2]),
        0.52,
        "brass_gold",
    )

    # Faceted Blue Crystal Star Core at center (27.5, 45.0, 27.5)
    for dx in range(-3, 4):
        for dy in range(-4, 5):
            for dz in range(-3, 4):
                md = abs(dx) / 3.2 + abs(dy) / 3.8 + abs(dz) / 3.2
                if md <= 1.05:
                    if md < 0.45 or (dx + dy + dz >= 2):
                        ccol = "wind_cyan_bright"
                    elif dy >= 0:
                        ccol = "sky_dress_blue"
                    else:
                        ccol = "royal_navy"
                    vc.set_vox(int(round(cx)) + dx, 45 + dy, int(round(cz)) + dz, ccol)

    # Orbiting brass planetoid & moonlet mounted on Ring 2
    pl_dir = _norm(_cross(n2, ax12))
    px = orr_c[0] + r2 * pl_dir[0]
    py = orr_c[1] + r2 * pl_dir[1]
    pz = orr_c[2] + r2 * pl_dir[2]
    vc._stamp_ball(int(round(px)), int(round(py)), int(round(pz)), 1.5, vc.c("sunflower_yellow"))

    colliders = [
        vc.box_to_collider("alchemy_dais_cauldron", 5, 0, 5, 50, 27, 50, "solid"),
        vc.box_to_collider("alchemy_orrery_arch", 23, 0, 4, 32, 64, 13, "solid"),
    ]
    return vc, {
        "display_name": "青铜冒泡炼金坩埚与星象仪台",
        "facing": "+Z",
        "magic_local_pos": [0.0, 1.36, 0.0],
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# 5. int_pipe_organ_vox (~3.20 x 3.40 x 1.20m)
# ---------------------------------------------------------------------------

def build_int_pipe_organ(palette: PaletteV5) -> tuple[R15InteriorCanvas, dict[str, Any]]:
    w, h, d = 80, 85, 30  # 3.20m x 3.40m x 1.20m
    vc = R15InteriorCanvas(w, h, d, palette, seed=5105, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # 1. Lower mahogany soundbox cabinet (y=0..34, x=4..76, z=2..19)
    vc.fill_box(3, 0, 2, w - 3, 4, 20, "deep_espresso")
    vc.fill_box(4, 4, 2, w - 4, 31, 19, "chestnut_dark")
    # Recessed gothic mahogany relief panels on lower case
    for px0 in (11, 21, 51, 61):
        vc.fill_box(px0, 7, 18, px0 + 8, 27, 20, "chestnut_mid")
        vc.fill_box(px0 + 1, 8, 19, px0 + 7, 26, 20, "walnut_timber")
        vc.fill_box(px0 + 2, 10, 18, px0 + 6, 24, 19, "chestnut_dark")
    # Flanking fluted mahogany corner pilasters
    for px0 in (4, w - 9):
        vc.fill_box(px0, 3, 2, px0 + 5, 33, 20, "chestnut_dark")
        vc.fill_box(px0 + 1, 5, 19, px0 + 4, 30, 21, "chestnut_mid")
        vc.fill_box(px0, 30, 18, px0 + 5, 33, 21, "brass_gold")

    # 2. Pedalboard (y=0..3, z=19..28) & Double-Manual Ivory/Ebony Keyboard Console (y=16..29)
    vc.fill_box(23, 0, 19, 57, 2, 28, "walnut_timber")
    for px in range(25, 56, 2):
        pcol = "oak_light" if ((px - 25) // 2) % 2 == 0 else "dirt_road_warm"
        vc.fill_box(px, 1, 20, px + 1, 3, 27, pcol)
    vc.fill_box(38, 2, 20, 42, 4, 23, "brass_gold")  # expression swell pedals

    # Console side cheeks & support brackets
    vc.fill_box(18, 4, 18, 62, 19, 25, "chestnut_dark")
    vc.fill_box(18, 16, 18, 22, 25, 29, "chestnut_mid")
    vc.fill_box(58, 16, 18, 62, 25, 29, "chestnut_mid")
    vc.fill_box(22, 17, 19, 58, 19, 29, "walnut_timber")

    # Lower keyboard manual (y=19..21, x=22..58, z=24..29)
    vc.fill_box(22, 19, 24, 58, 20, 29, "ivory_bone")
    for kx in range(22, 58):
        if kx % 2 == 1:
            vc.set_vox(kx, 19, 28, "plaster_cream")
        # Raised ebony sharps in 2-3 pattern
        oct_pos = (kx - 22) % 7
        if oct_pos in (1, 2, 4, 5, 6) and kx < 57:
            vc.fill_box(kx, 20, 24, kx + 1, 21, 27, "roast_ink")

    # Upper keyboard manual (y=22..24, x=22..58, z=21..25)
    vc.fill_box(22, 21, 20, 58, 23, 25, "ivory_bone")
    for kx in range(22, 58):
        oct_pos = (kx - 22) % 7
        if oct_pos in (1, 2, 4, 5, 6) and kx < 57:
            vc.fill_box(kx, 23, 21, kx + 1, 24, 23, "roast_ink")

    # Stop jamb knobs & angled music desk with open hymnal
    for sy in (20, 22, 24):
        vc.set_vox(19, sy, 26, "ivory_bone")
        vc.set_vox(20, sy, 25, "brass_gold")
        vc.set_vox(59, sy, 25, "brass_gold")
        vc.set_vox(60, sy, 26, "ivory_bone")
    vc.fill_box(30, 24, 19, 50, 29, 22, "chestnut_mid")
    vc.fill_box(32, 25, 21, 48, 29, 23, "plaster_cream")
    vc.fill_box(33, 26, 22, 39, 28, 23, "ivory_bone")
    vc.fill_box(41, 26, 22, 47, 28, 23, "ivory_bone")
    vc.set_vox(35, 27, 22, "umber_shadow")
    vc.set_vox(44, 27, 22, "umber_shadow")

    # 3. Windchest cornice ledge & V-stepped upper backing case (y=30..75)
    vc.fill_box(2, 30, 2, w - 2, 34, 21, "chestnut_dark")
    vc.fill_box(2, 32, 19, w - 2, 34, 22, "brass_gold")
    # V-shaped backing wall follows the pipe top heights cleanly so the V-pipe silhouette pops!
    for bx in range(5, w - 5):
        dist_c = abs(bx - 39.5) / 30.0
        back_top = int(round(47 + 25 * dist_c))
        vc.fill_box(bx, 34, 2, bx + 1, back_top, 7, "deep_espresso")
        vc.fill_box(bx, 34, 6, bx + 1, max(35, back_top - 3), 8, "chestnut_dark")

    # Flanking gothic mahogany towers & golden spire pinnacles (x=3..8, 72..77)
    for tx0 in (3, w - 8):
        vc.fill_box(tx0, 34, 4, tx0 + 5, 76, 17, "chestnut_dark")
        vc.fill_box(tx0 + 1, 35, 16, tx0 + 4, 74, 18, "chestnut_mid")
        vc.fill_box(tx0 + 1, 75, 5, tx0 + 4, 80, 15, "brass_gold")
        vc.fill_box(tx0 + 2, 79, 9, tx0 + 3, 83, 11, "blonde_gold")

    # 4. V-Symmetrical Shining Brass Pipe Array (17 main pipes + back rank)
    pipe_centers = list(range(11, 70, 4))  # 15 crisp pipes: x=11, 15, ..., 67
    for px in pipe_centers:
        dist_center = abs(px - 39.0) / 28.0  # 0 at center, 1 at outer towers
        top_y = int(round(53 + 28 * (dist_center ** 1.08)))  # crisp symmetric V-profile: 53 -> 81
        r_pipe = 1.65 if dist_center > 0.65 else (1.35 if dist_center > 0.30 else 1.15)
        cz_pipe = 13.0 + (1.2 if dist_center > 0.55 else 0.0)

        # Conical brass pipe foot (y=34..38) resting on windchest
        vc.fill_cylinder_y(px + 0.5, cz_pipe, 34, 36, max(0.85, r_pipe - 0.55), "blonde_shadow")
        vc.fill_cylinder_y(px + 0.5, cz_pipe, 36, 39, r_pipe, "brass_gold")
        # Pipe shaft (y=39..top_y)
        vc.fill_cylinder_y(px + 0.5, cz_pipe, 39, top_y, r_pipe, "brass_gold")
        # Highlight & shadow strip along front and recessed pipe mouth
        for py in range(39, top_y):
            vc.set_vox(px, py, int(round(cz_pipe + r_pipe * 0.7)), "blonde_gold")
            vc.set_vox(px + 1, py, int(round(cz_pipe)), "blonde_shadow")
        # Dark acoustic pipe mouth labium at y=39..41
        vc.fill_box(px, 39, int(round(cz_pipe + r_pipe * 0.45)), px + 1, 41, int(round(cz_pipe + r_pipe + 0.8)), "umber_shadow")
        # Top cap rim
        vc.fill_cylinder_y(px + 0.5, cz_pipe, top_y - 1, top_y + 1, r_pipe + 0.25, "blonde_gold")

    # Secondary staggered back rank pipes filling between main pipes (y=34..50..74)
    for bx in range(13, 68, 4):
        dist_c = abs(bx - 39.0) / 26.0
        b_top = int(round(48 + 24 * dist_c))
        vc.fill_box(bx, 34, 8, bx + 2, b_top, 10, "blonde_shadow")
        vc.fill_box(bx, 38, 9, bx + 1, b_top, 10, "brass_gold")

    # 5. Golden Windbell Crown Crest above center V-valley (x=27..53, y=45..85)
    # Central gothic mahogany arch backdrop connecting solidly into backing case
    for ax in range(28, 52):
        dx = abs(ax - 39.5)
        arch_top = int(round(78 - (dx * dx) * 0.14))
        vc.fill_box(ax, 45, 4, ax + 1, arch_top, 9, "chestnut_dark")
        vc.fill_box(ax, arch_top - 2, 6, ax + 1, arch_top + 1, 10, "brass_gold")

    # Sculpted 3D Golden Windbell emblem centered at x=39.5, y=64..79, z=9..15
    for y in range(64, 78):
        t = (y - 64) / 13.0
        bell_r = 5.2 * (1.0 - 0.58 * t) + (1.2 if y <= 66 else 0.0)
        for x in range(33, 47):
            for z in range(8, 16):
                if math.hypot(x - 39.5, z - 11.5) <= bell_r:
                    col = "blonde_gold" if z >= 12 or y >= 74 else "brass_gold"
                    if y in (65, 71):
                        col = "sunflower_yellow"
                    vc.set_vox(x, y, z, col)
    # Bell clapper & golden spire finial up to y=84
    vc.fill_box(39, 62, 11, 41, 65, 13, "sunflower_yellow")
    vc.fill_box(38, 77, 10, 42, 81, 13, "brass_gold")
    vc.fill_box(39, 80, 11, 41, 85, 12, "blonde_gold")
    # Winged scrollwork arms flanking the Windbell crest
    vc.draw_line_6conn((36.0, 68.0, 10.5), (27.0, 74.0, 9.5), 0.9, "brass_gold")
    vc.draw_line_6conn((43.0, 68.0, 10.5), (52.0, 74.0, 9.5), 0.9, "brass_gold")

    colliders = [
        vc.box_to_collider("pipe_organ_case", 2, 0, 2, w - 2, 84, 20, "solid"),
        vc.box_to_collider("pipe_organ_console", 18, 0, 19, 62, 28, 29, "solid"),
    ]
    return vc, {
        "display_name": "大圣堂金色巨型管风琴",
        "facing": "+Z",
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


# ---------------------------------------------------------------------------
# 6. int_pastry_table_vox (~2.20 x 1.44 x 1.12m)
# ---------------------------------------------------------------------------

def build_int_pastry_table(palette: PaletteV5) -> tuple[R15InteriorCanvas, dict[str, Any]]:
    w, h, d = 55, 36, 28  # 2.20m x 1.44m x 1.12m
    vc = R15InteriorCanvas(w, h, d, palette, seed=5106, origin_voxel=(w * 0.5, 0.0, d * 0.5))

    # 1. Sturdy oak baker's worktable & lower slatted storage shelf (y=0..20)
    for lx in (3, w - 7):
        for lz in (3, d - 7):
            vc.fill_box(lx, 0, lz, lx + 4, 3, lz + 4, "walnut_timber")
            vc.fill_box(lx, 3, lz, lx + 4, 18, lz + 4, "oak_mid")
    # Stretcher rails & lower slatted oak shelf (y=5..8)
    vc.fill_box(4, 5, 4, w - 4, 7, d - 4, "walnut_timber")
    for sx in range(6, w - 5, 3):
        vc.fill_box(sx, 7, 5, sx + 2, 8, d - 5, "oak_light")

    # Under-shelf flour sacks & copper pans
    vc.fill_box(9, 8, 8, 17, 13, 18, "plaster_warm")
    vc.fill_box(11, 11, 8, 15, 12, 18, "walnut_timber")
    vc.fill_box(18, 8, 9, 25, 12, 17, "paver_mid")
    vc.fill_box(36, 8, 9, 45, 10, 18, "terracotta_bright")
    vc.fill_box(37, 10, 10, 44, 11, 17, "brass_gold")

    # Upper apron & twin bakery drawers facing +Z
    vc.fill_box(4, 14, 4, w - 4, 18, d - 4, "oak_mid")
    for dx0 in (10, 32):
        vc.fill_box(dx0, 14, d - 5, dx0 + 13, 18, d - 3, "oak_light")
        vc.fill_box(dx0 + 5, 15, d - 3, dx0 + 8, 17, d - 2, "brass_gold")

    # Thick butcher-block oak tabletop (y=18..20, x=1..54, z=1..27)
    vc.fill_box(1, 18, 1, w - 1, 20, d - 1, "oak_mid")
    for px in range(1, w - 1):
        for pz in range(1, d - 1):
            tcol = "oak_light" if (pz // 2 + px // 11) % 2 == 0 else "dirt_road_warm"
            vc.set_vox(px, 19, pz, tcol)

    # 2. Flour-dusted left kneading zone + raw dough + wooden rolling pin + mixing bowl
    for fx in range(4, 22):
        for fz in range(5, 24):
            dist_dough = math.hypot(fx - 12.5, fz - 15.0)
            if dist_dough < 8.5 and ((fx * 7 + fz * 11) % 3 != 0 or dist_dough < 5.0):
                vc.set_vox(fx, 19, fz, "plaster_cream" if (fx + fz) % 2 == 0 else "ivory_bone")
    # Small dusted flour mound
    vc.fill_box(5, 20, 7, 8, 21, 10, "plaster_cream")

    # Plump kneaded raw bread dough mound (x=8..16, z=13..20, y=20..24)
    for dx in range(-4, 5):
        for dz in range(-4, 5):
            for dy in range(0, 4):
                if (dx / 4.2) ** 2 + (dz / 3.8) ** 2 + (dy / 3.2) ** 2 <= 1.0:
                    dcol = "plaster_warm" if (dy == 2 and abs(dx) <= 1) else "plaster_cream"
                    vc.set_vox(12 + dx, 20 + dy, 16 + dz, dcol)

    # Wooden rolling pin beside dough (x=5..19, z=7..10, y=20..22)
    vc.fill_box(8, 20, 7, 17, 22, 10, "oak_mid")
    vc.fill_box(9, 21, 8, 16, 22, 9, "oak_light")
    vc.fill_box(5, 20, 8, 8, 21, 9, "walnut_timber")
    vc.fill_box(17, 20, 8, 20, 21, 9, "walnut_timber")

    # Ceramic batter bowl in front-left (x=4..10, z=20..26)
    vc.fill_cylinder_y(7.0, 22.5, 20, 23, 2.8, "sky_dress_blue")
    vc.fill_cylinder_y(7.0, 22.5, 22, 23, 2.0, "sunflower_yellow")

    # 3. Baking tray of 4 curved golden croissants (center-front, x=20..35, z=15..25)
    vc.fill_box(20, 20, 15, 35, 21, 25, "steel_dark")
    vc.fill_box(21, 20, 16, 34, 21, 24, "plaster_cream")
    for cx_c in (24, 31):
        for cz_c in (18, 22):
            # Crescent croissant silhouette
            vc.fill_box(cx_c - 1, 21, cz_c - 1, cx_c + 2, 23, cz_c + 1, "bakery_amber")
            vc.set_vox(cx_c, 23, cz_c, "blonde_gold")
            vc.set_vox(cx_c - 2, 21, cz_c, "chestnut_bright")
            vc.set_vox(cx_c + 2, 21, cz_c, "chestnut_bright")
            vc.set_vox(cx_c - 2, 21, cz_c + 1, "bakery_amber")
            vc.set_vox(cx_c + 2, 21, cz_c + 1, "bakery_amber")

    # 4. Two glass jam jars (strawberry & honey-apricot, x=21..33, z=4..11)
    # Berry jam jar
    vc.fill_box(22, 20, 5, 26, 25, 9, "crimson_ribbon")
    vc.set_vox(25, 22, 8, "silver_steel_hi")
    vc.set_vox(25, 23, 8, "silver_steel_hi")
    vc.fill_box(22, 24, 5, 26, 26, 9, "plaster_cream")
    vc.fill_box(22, 24, 5, 26, 25, 9, "crimson_ribbon")
    # Honey/apricot jam jar
    vc.fill_box(28, 20, 6, 32, 24, 10, "bakery_amber")
    vc.set_vox(31, 22, 9, "silver_steel_hi")
    vc.fill_box(28, 24, 6, 32, 25, 10, "sky_dress_blue")
    vc.set_vox(29, 25, 7, "plaster_cream")
    vc.set_vox(30, 25, 8, "plaster_cream")

    # 5. Exquisite 3-tier cream berry honey cake tower (x=37..52, z=6..21, y=20..36)
    cake_cx, cake_cz = 44.5, 13.5
    vc.fill_cylinder_y(cake_cx, cake_cz, 20, 22, 2.8, "brass_gold")
    vc.fill_cylinder_y(cake_cx, cake_cz, 22, 23, 7.2, "ivory_bone")
    vc.fill_cylinder_y(cake_cx, cake_cz, 22, 23, 7.2, "brass_gold", hollow_radius=6.3)

    # Tier 1 (y=23..27, r=6.0)
    vc.fill_cylinder_y(cake_cx, cake_cz, 23, 27, 5.9, "bakery_amber")
    vc.fill_cylinder_y(cake_cx, cake_cz, 24, 27, 6.2, "plaster_cream", hollow_radius=5.0)
    vc.fill_cylinder_y(cake_cx, cake_cz, 26, 27, 6.1, "ivory_bone")
    # Tier 2 (y=27..31, r=4.3)
    vc.fill_cylinder_y(cake_cx, cake_cz, 27, 31, 4.2, "bakery_amber")
    vc.fill_cylinder_y(cake_cx, cake_cz, 28, 31, 4.4, "plaster_cream", hollow_radius=3.5)
    vc.fill_cylinder_y(cake_cx, cake_cz, 30, 31, 4.3, "ivory_bone")
    # Tier 3 (y=31..34, r=2.6)
    vc.fill_cylinder_y(cake_cx, cake_cz, 31, 34, 2.5, "plaster_cream")
    vc.fill_cylinder_y(cake_cx, cake_cz, 33, 34, 2.7, "ivory_bone")

    # Golden honey drips & alternating berries around Tier 1 and Tier 2 rims
    for k in range(10):
        ang = k * (2.0 * math.pi / 10.0)
        bx1 = int(round(44.0 + 5.6 * math.cos(ang)))
        bz1 = int(round(13.0 + 5.6 * math.sin(ang)))
        vc.set_vox(bx1, 27, bz1, "crimson_ribbon" if k % 2 == 0 else "flower_pink")
        if k % 3 == 0:
            vc.set_vox(bx1, 25, bz1, "sunflower_yellow")
            vc.set_vox(bx1, 26, bz1, "bakery_amber")
    for k in range(6):
        ang = k * (2.0 * math.pi / 6.0) + 0.3
        bx2 = int(round(44.0 + 3.8 * math.cos(ang)))
        bz2 = int(round(13.0 + 3.8 * math.sin(ang)))
        vc.set_vox(bx2, 31, bz2, "crimson_ribbon" if k % 2 == 0 else "royal_navy")
        vc.set_vox(bx2, 29, bz2, "bakery_amber")

    # Top berry, honeycomb & fresh mint leaf crown (y=34..36)
    vc.fill_box(43, 34, 12, 46, 35, 15, "crimson_ribbon")
    vc.set_vox(44, 35, 13, "flower_pink")
    vc.set_vox(45, 34, 14, "sunflower_yellow")
    vc.set_vox(43, 35, 14, "meadow_light")
    vc.set_vox(44, 34, 12, "leaf_forest")

    colliders = [vc.box_to_collider("pastry_table_body", 1, 0, 1, w - 1, 20, d - 1, "solid")]
    return vc, {
        "display_name": "烘焙揉面长桌与三层蜂蜜蛋糕塔",
        "facing": "+Z",
        "hub_local_pos": None,
        "chimney_top_pos": None,
        "collider_boxes": colliders,
    }


R15_PROPS_A_BUILDERS: dict[str, Callable[[PaletteV5], tuple[R15InteriorCanvas, dict[str, Any]]]] = {
    "int_chandelier_vox": build_int_chandelier,
    "int_wine_rack_casks_vox": build_int_wine_rack_casks,
    "int_armor_stand_vox": build_int_armor_stand,
    "int_alchemy_cauldron_orrery_vox": build_int_alchemy_cauldron_orrery,
    "int_pipe_organ_vox": build_int_pipe_organ,
    "int_pastry_table_vox": build_int_pastry_table,
}


def build_interiors_r15_a(only_ids: set[str] | None = None) -> dict[str, Any]:
    from voxel_mesh_core import build_and_export_voxel_glb, load_palette  # noqa: E402

    palette = load_palette(PALETTE_JSON_PATH)
    INTERIORS_OUT_DIR.mkdir(parents=True, exist_ok=True)
    results: dict[str, Any] = {}
    t_all = time.perf_counter()

    for aid, builder in R15_PROPS_A_BUILDERS.items():
        if only_ids and aid not in only_ids:
            continue
        t0 = time.perf_counter()
        vc, extra = builder(palette)
        assert_connected_and_grounded(vc.grid, aid, require_single_component=True)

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
            f"[OK] {aid:<32} | vox={meta['voxel_count']:>6} | tris={tris:>5} "
            f"| size={meta['size_m']} | srgb<={max_srgb} | oop=0 | {elapsed:.3f}s"
        )

    print(f"\nBuilt {len(results)} Round 15 Worker-A interior props in {time.perf_counter() - t_all:.3f}s")
    return results


# ---------------------------------------------------------------------------
# Blender 5.2.1 Audit Contact Sheet Renderer (3x2 3/4 Overhead)
# ---------------------------------------------------------------------------

def _blender_audit_worker(tiles_dir: Path) -> None:
    import bpy  # type: ignore
    from mathutils import Vector  # type: ignore

    tiles_dir.mkdir(parents=True, exist_ok=True)

    def reset_scene() -> None:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        scene = bpy.context.scene
        scene.render.engine = "BLENDER_EEVEE"
        scene.render.resolution_x = 820
        scene.render.resolution_y = 640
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
        sun_data.energy = 2.50
        sun_data.color = (1.0, 0.95, 0.87)
        sun_data.angle = math.radians(2.2)
        sun_obj = bpy.data.objects.new("WarmSun", sun_data)
        scene.collection.objects.link(sun_obj)
        sun_obj.rotation_euler = (math.radians(42.0), math.radians(16.0), math.radians(32.0))

        fill_data = bpy.data.lights.new("SkyFill", type="SUN")
        fill_data.energy = 0.78
        fill_data.color = (0.78, 0.88, 1.0)
        fill_obj = bpy.data.objects.new("SkyFill", fill_data)
        scene.collection.objects.link(fill_obj)
        fill_obj.rotation_euler = (math.radians(65.0), math.radians(-16.0), math.radians(-132.0))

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
            bsdf.inputs["Base Color"].default_value = (0.64, 0.61, 0.56, 1.0)
            bsdf.inputs["Roughness"].default_value = 0.94
        plane.data.materials.append(mat)

    def frame_camera(bmin: Vector, bmax: Vector, view_dir: Vector, zoom_factor: float = 1.14) -> None:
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
        "int_chandelier_vox": (Vector((0.64, -1.0, 0.56)), 1.12),
        "int_wine_rack_casks_vox": (Vector((0.52, -1.0, 0.44)), 1.10),
        "int_armor_stand_vox": (Vector((0.66, -1.0, 0.44)), 1.12),
        "int_alchemy_cauldron_orrery_vox": (Vector((0.66, -1.0, 0.52)), 1.12),
        "int_pipe_organ_vox": (Vector((0.54, -1.0, 0.44)), 1.12),
        "int_pastry_table_vox": (Vector((0.58, -1.0, 0.68)), 1.12),
    }

    for idx, aid in enumerate(R15_PROPS_A_BUILDERS.keys()):
        reset_scene()
        glb_path = INTERIORS_OUT_DIR / f"{aid}.glb"
        bmin, bmax = import_glb_and_bbox(glb_path)
        fix_materials()
        span = max(3.0, (bmax - bmin).length * 4.2)
        add_ground_plane(bmin.z - 0.002, span)
        vdir, zf = view_dirs.get(aid, (Vector((0.62, -1.0, 0.55)), 1.12))
        frame_camera(bmin, bmax, vdir, zoom_factor=zf)
        out_png = tiles_dir / f"{idx:02d}_{aid}.png"
        bpy.context.scene.render.filepath = str(out_png)
        bpy.ops.render.render(write_still=True)


def run_audit_render(blender_exe: Path) -> Path:
    from PIL import Image, ImageDraw, ImageFont  # type: ignore

    AUDIT_PNG_PATH.parent.mkdir(parents=True, exist_ok=True)
    TMP_WORK_ROOT.mkdir(parents=True, exist_ok=True)
    tiles_dir = TMP_WORK_ROOT / "tiles"
    if tiles_dir.exists():
        shutil.rmtree(tiles_dir, ignore_errors=True)
    tiles_dir.mkdir(parents=True, exist_ok=True)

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
        print("Launching Blender 5.2.1 R15 interior props A audit render:", " ".join(cmd))
        subprocess.run(cmd, check=True)

        cols, rows = 3, 2
        tw, th = 820, 640
        header_h = 78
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

        metas = [
            json.loads((INTERIORS_OUT_DIR / f"{aid}.meta.json").read_text(encoding="utf-8"))
            for aid in R15_PROPS_A_BUILDERS.keys()
        ]
        total_tris = sum(int(m["mesh_stats"]["triangles"]) for m in metas)
        total_vox = sum(int(m["voxel_count"]) for m in metas)
        title_txt = (
            f"Windbell Hamlet R15 Interior Props Audit (Worker A) | 6 Hero Props | "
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
            draw.rectangle([x0 + 2, y0 + 2, x0 + tw - 3, y0 + 56], fill=(22, 24, 28))
            lbl = f"{aid} ({m.get('display_name', '')})"
            extra_s = ""
            if "hang_offset_y" in m:
                extra_s = f" | hang_y={m['hang_offset_y']}"
            elif "magic_local_pos" in m:
                extra_s = f" | magic={m['magic_local_pos']}"
            sub = (
                f"size={m['size_m']} | tris={m['mesh_stats']['triangles']:,} | vox={m['voxel_count']:,} "
                f"| srgb<={m.get('max_srgb', '?')} | oop={m['mesh_stats']['out_of_palette']}{extra_s}"
            )
            draw.text((x0 + 10, y0 + 6), lbl, fill=(248, 224, 150), font=font_label)
            draw.text((x0 + 10, y0 + 31), sub, fill=(205, 215, 225), font=font_sub)

        sheet.save(AUDIT_PNG_PATH, "PNG")
        print(f"R15 interior props A audit contact sheet saved -> {AUDIT_PNG_PATH}")
        return AUDIT_PNG_PATH
    finally:
        shutil.rmtree(TMP_WORK_ROOT, ignore_errors=True)


def main() -> None:
    argv = sys.argv[1:]
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    parser = argparse.ArgumentParser(description="Build Round 15 Windbell Hamlet hero interior props (Worker A).")
    parser.add_argument("--only", nargs="*", default=None, help="Optional subset of prop IDs to rebuild.")
    parser.add_argument("--audit-render", action="store_true", help="Render 3x2 Blender audit contact sheet.")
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
        build_interiors_r15_a(only_set)
    if args.audit_render or args.render_only:
        run_audit_render(args.blender_exe)


if __name__ == "__main__":
    main()
