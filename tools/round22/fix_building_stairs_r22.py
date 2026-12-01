"""Round 22 Building Voxel Stair Fixer, Footprint Deduplicator, Exterior Stair Geometry Exporter & 6-View Renderer."""

from __future__ import annotations

import argparse
import json
import math
import os
import struct
import subprocess
import sys
from collections import deque
from pathlib import Path
from typing import Any

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "voxel_r11"))
sys.path.insert(0, str(ROOT / "tools" / "round21"))

import voxel_mesh_core as vmc
import revoxelize_buildings_r21 as r21

R21_VOX_DIR = ROOT / "godot_project" / "assets" / "round21_expanded" / "buildings_vox"
R22_VOX_DIR = ROOT / "godot_project" / "assets" / "round22_polish" / "buildings_vox"
R21_FOOTPRINTS = ROOT / "godot_project" / "data" / "round21" / "building_wall_footprints.json"
R22_FOOTPRINTS = ROOT / "deliverables" / "round22" / "building_wall_footprints_r22.json"
R22_EXT_GEOM = ROOT / "deliverables" / "round22" / "exterior_stairs_geometry.json"
LAYOUT_SPEC_PATH = ROOT / "godot_project" / "data" / "round21" / "layout_spec_r21.json"
PAL_PATH = ROOT / "tools" / "voxel_r11" / "palette_v5.json"
RENDER_DIR = ROOT / "deliverables" / "round22" / "stair_audit_renders" / "after_r22"
BLENDER_EXE = Path(r"E:\Blender\blender-5.2.1-windows-x64\blender.exe")

VOX = vmc.VOXEL_SIZE_M  # 0.04m

# Palette indices from palette_v5.json (verified)
PID_INK = 0
PID_CHESTNUT_DARK = 9
PID_CHESTNUT_MID = 10
PID_CHESTNUT_BRIGHT = 11
PID_PLASTER_WARM = 18
PID_PAVER_LIGHT = 19
PID_PAVER_MID = 20
PID_SANDSTONE_WARM = 21
PID_STONE_MID = 22
PID_STONE_DARK = 23
PID_IVORY = 24
PID_OAK_LIGHT = 26
PID_OAK_MID = 27
PID_WALNUT = 28
PID_DIRT_WARM = 29
PID_DIRT_SHADOW = 30
PID_TERRA_BRIGHT = 31
PID_TERRA_MID = 32
PID_TERRA_DARK = 33


def load_glb_voxel_state(bid: str) -> tuple[np.ndarray, np.ndarray, dict[str, Any]]:
    """Decode *_r21_vox.glb back into exact (occ, surf_pid, meta) at 0.04m grid resolution."""
    meta_path = R21_VOX_DIR / f"{bid}_r21_vox.meta.json"
    glb_path = R21_VOX_DIR / f"{bid}_r21_vox.glb"
    meta = json.loads(meta_path.read_text(encoding="utf-8"))
    gw, gh, gd = [int(v) for v in meta["grid_dims"]]
    vox_size = float(meta["voxel_size_m"])
    assert abs(vox_size - VOX) < 1e-6, f"{bid}: unexpected voxel size {vox_size}"
    ox, oz = gw * 0.5, gd * 0.5

    raw = glb_path.read_bytes()
    j_len, _ = struct.unpack("<II", raw[12:20])
    doc = json.loads(raw[20:20 + j_len].decode("utf-8"))
    b_off = 20 + j_len
    b_len, _ = struct.unpack("<II", raw[b_off:b_off + 8])
    buf = raw[b_off + 8:b_off + 8 + b_len]
    bvs, accs = doc["bufferViews"], doc["accessors"]
    prim = doc["meshes"][0]["primitives"][0]
    attrs = prim["attributes"]
    pos = np.frombuffer(
        buf, dtype="<f4", count=accs[attrs["POSITION"]]["count"] * 3,
        offset=bvs[accs[attrs["POSITION"]]["bufferView"]]["byteOffset"]
    ).reshape(-1, 3)
    nrm = np.frombuffer(
        buf, dtype="<f4", count=accs[attrs["NORMAL"]]["count"] * 3,
        offset=bvs[accs[attrs["NORMAL"]]["bufferView"]]["byteOffset"]
    ).reshape(-1, 3)
    uv = np.frombuffer(
        buf, dtype="<f4", count=accs[attrs["TEXCOORD_0"]]["count"] * 2,
        offset=bvs[accs[attrs["TEXCOORD_0"]]["bufferView"]]["byteOffset"]
    ).reshape(-1, 2)

    nq = pos.shape[0] // 4
    q_pos = pos.reshape(nq, 4, 3)
    q_nrm = np.rint(nrm.reshape(nq, 4, 3)[:, 0, :]).astype(np.int32)
    q_uv = uv.reshape(nq, 4, 2)[:, 0, :]
    q_pid = (
        np.rint(q_uv[:, 1] * 8.0 - 0.5).astype(np.int32) * 8
        + np.rint(q_uv[:, 0] * 8.0 - 0.5).astype(np.int32)
    ).astype(np.int16)
    q_min = np.rint(q_pos.min(axis=1) / VOX + np.array([ox, 0.0, oz])).astype(np.int32)
    q_max = np.rint(q_pos.max(axis=1) / VOX + np.array([ox, 0.0, oz])).astype(np.int32)

    surf = np.full((gw, gh, gd), -1, dtype=np.int16)
    for qi in range(nq):
        nx, ny, nz = int(q_nrm[qi, 0]), int(q_nrm[qi, 1]), int(q_nrm[qi, 2])
        x0, y0, z0 = int(q_min[qi, 0]), int(q_min[qi, 1]), int(q_min[qi, 2])
        x1, y1, z1 = int(q_max[qi, 0]), int(q_max[qi, 1]), int(q_max[qi, 2])
        pid = int(q_pid[qi])
        if nx == 1:
            surf[x0 - 1, y0:y1, z0:z1] = pid
        elif nx == -1:
            surf[x0, y0:y1, z0:z1] = pid
        elif ny == 1:
            surf[x0:x1, y0 - 1, z0:z1] = pid
        elif ny == -1:
            surf[x0:x1, y0, z0:z1] = pid
        elif nz == 1:
            surf[x0:x1, y0:y1, z0 - 1] = pid
        elif nz == -1:
            surf[x0:x1, y0:y1, z0] = pid

    free = np.ones((gw + 2, gh + 2, gd + 2), dtype=bool)
    free[1:-1, 1:-1, 1:-1] = ~(surf >= 0)
    ext = np.zeros_like(free)
    ext |= np.logical_and.accumulate(free, 0) | np.logical_and.accumulate(free[::-1, :, :], 0)[::-1, :, :]
    ext |= np.logical_and.accumulate(free, 1) | np.logical_and.accumulate(free[:, ::-1, :], 1)[:, ::-1, :]
    ext |= np.logical_and.accumulate(free, 2) | np.logical_and.accumulate(free[:, :, ::-1], 2)[:, :, ::-1]
    for _ in range(gw + gh + gd):
        nxt = (
            ext | np.roll(ext, 1, 0) | np.roll(ext, -1, 0)
            | np.roll(ext, 1, 1) | np.roll(ext, -1, 1)
            | np.roll(ext, 1, 2) | np.roll(ext, -1, 2)
        ) & free
        if np.array_equal(nxt, ext):
            break
        ext = nxt
    occ = ~ext[1:-1, 1:-1, 1:-1]
    assert int(occ.sum()) == int(meta["voxel_count"]), f"{bid}: {occ.sum()} != {meta['voxel_count']}"
    return occ, surf, meta


def grid_coords(shape: tuple[int, int, int]) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    gw, gh, gd = shape
    xs = (np.arange(gw, dtype=np.float32) + 0.5 - gw * 0.5) * VOX
    ys = (np.arange(gh, dtype=np.float32) + 0.5) * VOX
    zs = (np.arange(gd, dtype=np.float32) + 0.5 - gd * 0.5) * VOX
    return xs, ys, zs


def x_slice_idx(xs: np.ndarray, m: float) -> np.ndarray:
    return (xs >= m[0]) & (xs < m[1])


def exposed_mask(occ: np.ndarray) -> np.ndarray:
    p = np.pad(occ, 1, mode="constant", constant_values=False)
    fully_buried = (
        p[:-2, 1:-1, 1:-1] & p[2:, 1:-1, 1:-1]
        & p[1:-1, :-2, 1:-1] & p[1:-1, 2:, 1:-1]
        & p[1:-1, 1:-1, :-2] & p[1:-1, 1:-1, 2:]
    )
    return occ & (~fully_buried)


def finalize_colors_and_repaint(
    occ: np.ndarray,
    paint_grid: np.ndarray,
    *,
    horizontal_bias_passes: int = 24,
) -> np.ndarray:
    """Repaint any newly exposed interior voxels (paint_grid < 0) without leaking black ink."""
    gw, gh, gd = occ.shape
    exp = exposed_mask(occ)
    vox = np.where(occ, paint_grid, np.int16(-1)).astype(np.int16)

    # Treat exposed voxels lacking a valid non-ink color as needing inpainting.
    missing = exp & (vox < 0)
    if np.any(missing):
        # 1. Propagate horizontally first within same Y layer so stone plinth / stucco / timber bands align cleanly
        valid_src = occ & (vox > 0)
        for _ in range(horizontal_bias_passes):
            if not np.any(missing):
                break
            filled_any = False
            for dx, dz in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                shifted_v = np.roll(vox, shift=dx, axis=0) if dx != 0 else np.roll(vox, shift=dz, axis=2)
                shifted_ok = np.roll(valid_src, shift=dx, axis=0) if dx != 0 else np.roll(valid_src, shift=dz, axis=2)
                if dx == 1:
                    shifted_ok[0, :, :] = False
                elif dx == -1:
                    shifted_ok[-1, :, :] = False
                if dz == 1:
                    shifted_ok[:, :, 0] = False
                elif dz == -1:
                    shifted_ok[:, :, -1] = False
                take = missing & shifted_ok
                if np.any(take):
                    vox[take] = shifted_v[take]
                    valid_src[take] = True
                    missing[take] = False
                    filled_any = True
            if not filled_any:
                break

        # 2. Fallback 3D 6-neighbor propagation (accepts pid >= 0 including valid dark wood/ink)
        valid_src = occ & (vox >= 0)
        for _ in range(gw + gh + gd):
            if not np.any(missing):
                break
            filled_any = False
            for axis in (0, 2, 1):
                for d in (-1, 1):
                    sv = np.roll(vox, shift=d, axis=axis)
                    sok = np.roll(valid_src, shift=d, axis=axis)
                    if axis == 0:
                        if d == 1:
                            sok[0, :, :] = False
                        else:
                            sok[-1, :, :] = False
                    elif axis == 1:
                        if d == 1:
                            sok[:, 0, :] = False
                        else:
                            sok[:, -1, :] = False
                    else:
                        if d == 1:
                            sok[:, :, 0] = False
                        else:
                            sok[:, :, -1] = False
                    take = missing & sok
                    if np.any(take):
                        vox[take] = sv[take]
                        valid_src[take] = True
                        missing[take] = False
                        filled_any = True
            if not filled_any:
                break

    # Safety fallback if any voxel still uncolored
    still = exp & (vox < 0)
    if np.any(still):
        vox[still] = np.int16(PID_OAK_LIGHT)

    # Set non-exposed solid interior to palette 0 (matches r21 canonical cavity encoding)
    vox[occ & (~exp)] = np.int16(PID_INK)
    vox[~occ] = np.int16(-1)
    return vox


def remove_small_floating_in_box(
    occ: np.ndarray,
    paint: np.ndarray,
    ix0: int, ix1: int, iy0: int, iy1: int, iz0: int, iz1: int,
    min_size: int = 80,
) -> int:
    """Remove tiny disconnected voxel splinters inside the edited region."""
    sub = occ[ix0:ix1, iy0:iy1, iz0:iz1]
    if not np.any(sub):
        return 0
    sx, sy, sz = sub.shape
    visited = np.zeros_like(sub, dtype=bool)
    removed = 0
    for x in range(sx):
        for y in range(sy):
            for z in range(sz):
                if sub[x, y, z] and not visited[x, y, z]:
                    q = deque([(x, y, z)])
                    visited[x, y, z] = True
                    comp = [(x, y, z)]
                    touches_border = False
                    while q:
                        cx, cy, cz = q.popleft()
                        if cx == sx - 1 or cy == 0 or cy == sy - 1 or cz == 0 or cz == sz - 1:
                            touches_border = True
                        for nx, ny, nz in (
                            (cx - 1, cy, cz), (cx + 1, cy, cz),
                            (cx, cy - 1, cz), (cx, cy + 1, cz),
                            (cx, cy, cz - 1), (cx, cy, cz + 1),
                        ):
                            if 0 <= nx < sx and 0 <= ny < sy and 0 <= nz < sz:
                                if sub[nx, ny, nz] and not visited[nx, ny, nz]:
                                    visited[nx, ny, nz] = True
                                    q.append((nx, ny, nz))
                                    comp.append((nx, ny, nz))
                    if (not touches_border) and len(comp) < min_size:
                        for cx, cy, cz in comp:
                            occ[ix0 + cx, iy0 + cy, iz0 + cz] = False
                            paint[ix0 + cx, iy0 + cy, iz0 + cz] = -1
                        removed += len(comp)
    return removed


# ---------------------------------------------------------------------------
# Building 1: b_house_02 (Carve dead-end left_nX stair, keep front_pZ balcony)
# ---------------------------------------------------------------------------
def edit_b_house_02() -> tuple[np.ndarray, np.ndarray, dict[str, Any], dict[str, Any]]:
    occ, surf, meta = load_glb_voxel_state("b_house_02")
    paint = np.where(occ, surf, np.int16(-1)).astype(np.int16)
    xs, ys, zs = grid_coords(occ.shape)
    X, Y, Z = xs[:, None, None], ys[None, :, None], zs[None, None, :]

    # Keep y < 0.16m base plinth pad untouched; keep front_pZ balcony at z >= 1.94 & y >= 1.84 untouched.
    # Keep 2F jetty timber beam (y >= 1.84, x >= -2.36) intact.
    carve_lower = (X < -2.12) & (Y >= 0.16) & (Y < 1.84) & (Z >= -1.16) & (Z <= 2.28)
    carve_upper_landing = (X < -2.38) & (Y >= 1.84) & (Y < 2.36) & (Z >= -1.16) & (Z <= 1.92)
    carve_upper_post = (X < -2.28) & (Y >= 1.96) & (Y < 2.36) & (Z >= -1.04) & (Z <= 1.92)
    # Trim any dark wood stair stringer glued flush against x in [-2.12, -2.06]
    carve_stringer_stub = (
        (X >= -2.14) & (X < -2.06)
        & (Y >= 0.44) & (Y < 1.80)
        & (Z >= -0.96) & (Z <= 2.12)
    )
    carve = carve_lower | carve_upper_landing | carve_upper_post | carve_stringer_stub
    carved_count = int(np.sum(occ & carve))
    occ[carve] = False
    paint[carve] = -1

    # Remove any diagonal brown stair/stringer stain embedded into the plaster wall face
    stain_mask = (
        occ
        & (X >= -2.14) & (X < -1.92)
        & (Y >= 0.24) & (Y < 1.84)
        & (Z >= -0.96) & (Z <= 2.20)
        & np.isin(paint, [PID_CHESTNUT_DARK, PID_CHESTNUT_MID, PID_CHESTNUT_BRIGHT, PID_WALNUT, PID_DIRT_SHADOW, PID_TERRA_MID, PID_TERRA_DARK])
    )
    paint[stain_mask] = -1
    # Clean base plinth pad under carved stair (copy clean left-side plinth colors from z=-1.60)
    iz_clean = int(round((-1.60 / VOX) + occ.shape[2] * 0.5))
    iz_a, iz_b = int(round((-0.96 / VOX) + occ.shape[2] * 0.5)), int(round((2.24 / VOX) + occ.shape[2] * 0.5))
    ix_end = int(round((-2.08 / VOX) + occ.shape[0] * 0.5))
    iy_plinth = int(round(0.20 / VOX))
    for iz_cur in range(max(0, iz_a), min(occ.shape[2], iz_b)):
        paint[:ix_end, :iy_plinth, iz_cur] = np.where(
            occ[:ix_end, :iy_plinth, iz_cur],
            paint[:ix_end, :iy_plinth, iz_clean],
            -1,
        )

    # Remove floating stair splinters in carved left margin
    gw, gh, gd = occ.shape
    removed_splinters = remove_small_floating_in_box(
        occ, paint,
        0, int((-2.04 / VOX) + gw * 0.5),
        int(0.16 / VOX), int(2.40 / VOX),
        int((-1.20 / VOX) + gd * 0.5), int((2.32 / VOX) + gd * 0.5),
        min_size=120,
    )

    vox = finalize_colors_and_repaint(occ, paint, horizontal_bias_passes=40)

    report = {
        "carved_dead_stair_voxels": carved_count,
        "removed_splinters": removed_splinters,
        "wall_y_slice_m": [0.40, 2.08],
    }
    return occ, vox, meta, report


# ---------------------------------------------------------------------------
# Building 2: b_mill_house (Carve dead-end left_nX stair, keep 0.44m stone base)
# ---------------------------------------------------------------------------
def edit_b_mill_house() -> tuple[np.ndarray, np.ndarray, dict[str, Any], dict[str, Any]]:
    occ, surf, meta = load_glb_voxel_state("b_mill_house")
    paint = np.where(occ, surf, np.int16(-1)).astype(np.int16)
    xs, ys, zs = grid_coords(occ.shape)
    X, Y, Z = xs[:, None, None], ys[None, :, None], zs[None, None, :]

    # Keep y < 0.44m stone base terrace untouched; keep 2F timber beam at y >= 2.32, x >= -2.84 untouched.
    carve_lower = (X < -2.72) & (Y >= 0.44) & (Y < 2.32) & (Z >= -1.12) & (Z <= 2.60)
    carve_upper = (X < -2.86) & (Y >= 2.32) & (Y < 2.48) & (Z >= -1.12) & (Z <= 2.60)
    carve_stub = (
        (X >= -2.74) & (X < -2.66)
        & (Y >= 0.68) & (Y < 2.24)
        & (Z >= -1.04) & (Z <= 2.52)
    )
    carve = carve_lower | carve_upper | carve_stub
    carved_count = int(np.sum(occ & carve))
    occ[carve] = False
    paint[carve] = -1

    # Clean embedded diagonal wood/shadow stain from left stucco wall & base terrace
    stain_mask = (
        occ
        & (X >= -2.74) & (X < -2.54)
        & (Y >= 0.44) & (Y < 2.28)
        & (Z >= -1.04) & (Z <= 2.56)
        & np.isin(paint, [PID_CHESTNUT_DARK, PID_CHESTNUT_MID, PID_CHESTNUT_BRIGHT, PID_WALNUT, PID_DIRT_SHADOW, PID_TERRA_MID, PID_TERRA_DARK])
    )
    paint[stain_mask] = -1
    iz_clean = int(round((-1.80 / VOX) + occ.shape[2] * 0.5))
    iz_a, iz_b = int(round((-1.08 / VOX) + occ.shape[2] * 0.5)), int(round((2.60 / VOX) + occ.shape[2] * 0.5))
    ix_end = int(round((-2.68 / VOX) + occ.shape[0] * 0.5))
    iy_plinth = int(round(0.48 / VOX))
    for iz_cur in range(max(0, iz_a), min(occ.shape[2], iz_b)):
        paint[:ix_end, :iy_plinth, iz_cur] = np.where(
            occ[:ix_end, :iy_plinth, iz_cur],
            paint[:ix_end, :iy_plinth, iz_clean],
            -1,
        )

    gw, gh, gd = occ.shape
    removed_splinters = remove_small_floating_in_box(
        occ, paint,
        0, int((-2.64 / VOX) + gw * 0.5),
        int(0.44 / VOX), int(2.52 / VOX),
        int((-1.16 / VOX) + gd * 0.5), int((2.64 / VOX) + gd * 0.5),
        min_size=120,
    )

    vox = finalize_colors_and_repaint(occ, paint, horizontal_bias_passes=40)
    report = {
        "carved_dead_stair_voxels": carved_count,
        "removed_splinters": removed_splinters,
        "wall_y_slice_m": [0.60, 2.08],
    }
    return occ, vox, meta, report


# ---------------------------------------------------------------------------
# Building 3: b_house_04 (Widen stair & wrap-around 2F balcony, clear headroom)
# ---------------------------------------------------------------------------
def _set_box(
    occ: np.ndarray, paint: np.ndarray,
    xs: np.ndarray, ys: np.ndarray, zs: np.ndarray,
    x0: float, x1: float, y0: float, y1: float, z0: float, z1: float,
    solid: bool, pid: int = -1,
) -> None:
    mx = (xs >= x0) & (xs < x1)
    my = (ys >= y0) & (ys < y1)
    mz = (zs >= z0) & (zs < z1)
    if not (np.any(mx) and np.any(my) and np.any(mz)):
        return
    occ[np.ix_(mx, my, mz)] = solid
    if solid and pid >= 0:
        paint[np.ix_(mx, my, mz)] = np.int16(pid)
    elif not solid:
        paint[np.ix_(mx, my, mz)] = np.int16(-1)


def edit_b_house_04() -> tuple[np.ndarray, np.ndarray, dict[str, Any], dict[str, Any]]:
    occ, surf, meta = load_glb_voxel_state("b_house_04")
    paint = np.where(occ, surf, np.int16(-1)).astype(np.int16)
    xs, ys, zs = grid_coords(occ.shape)

    # 1. Widen right_pX stair from x=[2.48, 3.04] -> [2.48, 3.36] (0.88m clear treads)
    #    and shift outer wood railing out to x=[3.36, 3.56].
    # First clear old right_pX stair & rail for x >= 2.48, z in [-1.52, +2.08], y >= 0.24
    _set_box(occ, paint, xs, ys, zs, 2.48, 3.70, 0.24, 3.60, -1.52, 2.12, False)

    # Sculpt crisp stair steps + solid timber stringer/spandrel from z=+1.84 (y=0.28) to z=-1.52 (y=2.36)
    # Run from z=+1.84 -> z=-1.52 (dz=3.36m, 14 steps of 0.24m run, 0.148m rise -> top y=2.36m at landing)
    n_steps = 14
    z_start = 1.84
    z_end = -1.52
    y_base = 0.24
    y_top = 2.36
    # Entry sill step at z=[+1.84, +2.04] stepping 0.24 -> 0.36
    _set_box(occ, paint, xs, ys, zs, 2.48, 3.36, 0.24, 0.36, 1.84, 2.04, True, PID_OAK_MID)
    for si in range(n_steps):
        sz0 = z_start - (si + 1) * ((z_start - z_end) / n_steps)
        sz1 = z_start - si * ((z_start - z_end) / n_steps)
        sy = min(y_top, round((y_base + (si + 1) * ((y_top - y_base) / n_steps)) / VOX) * VOX)
        # Warm stucco infill underneath stair + crisp dark timber sloped stringer & support posts
        if sy > 0.44:
            _set_box(occ, paint, xs, ys, zs, 2.48, 3.28, 0.24, max(0.24, sy - 0.16), sz0, sz1, True, PID_OAK_LIGHT)
        _set_box(occ, paint, xs, ys, zs, 2.48, 3.36, max(0.24, sy - 0.20), max(0.24, sy - 0.08), sz0, sz1, True, PID_CHESTNUT_DARK)
        # Walkable tread top plank
        _set_box(occ, paint, xs, ys, zs, 2.48, 3.36, max(0.24, sy - 0.08), sy, sz0, sz1, True, PID_OAK_MID)
        # Openwork outer sloped wooden rail & balusters at x in [3.36, 3.52] (leave under-stringer open!)
        _set_box(occ, paint, xs, ys, zs, 3.36, 3.52, max(0.24, sy - 0.20), sy + 0.04, sz0, sz1, True, PID_CHESTNUT_DARK)
        _set_box(occ, paint, xs, ys, zs, 3.36, 3.52, sy + 0.64, sy + 0.80, sz0, sz1, True, PID_CHESTNUT_MID)
        if si % 2 == 0 or si == n_steps - 1:
            _set_box(occ, paint, xs, ys, zs, 3.38, 3.50, sy, sy + 0.68, sz0 + 0.04, sz0 + 0.16, True, PID_WALNUT)
        if si in (4, 9, 13):
            _set_box(occ, paint, xs, ys, zs, 3.32, 3.50, 0.24, sy, sz0, sz0 + 0.16, True, PID_CHESTNUT_DARK)
    # Foot rail post at bottom outside x=[3.36..3.56], z=[+1.84..+2.04]
    _set_box(occ, paint, xs, ys, zs, 3.36, 3.56, 0.24, 1.16, 1.84, 2.04, True, PID_CHESTNUT_DARK)

    # 2. Clean rear-right corner landing (y=2.36m, x in [1.84, 3.52], z in [-2.88, -1.52])
    _set_box(occ, paint, xs, ys, zs, 1.84, 3.60, 2.40, 4.76, -2.92, -1.52, False)
    _set_box(occ, paint, xs, ys, zs, 1.84, 3.48, 2.20, 2.36, -2.88, -1.52, True, PID_OAK_MID)
    # Openwork outer guardrails around rear-right landing (right x=[3.44..3.60], back z=[-3.04..-2.88])
    _set_box(occ, paint, xs, ys, zs, 3.44, 3.60, 2.20, 2.48, -3.04, -1.52, True, PID_CHESTNUT_DARK)
    _set_box(occ, paint, xs, ys, zs, 3.44, 3.60, 2.96, 3.12, -3.04, -1.52, True, PID_CHESTNUT_MID)
    for pz in (-2.96, -2.48, -2.00, -1.56):
        _set_box(occ, paint, xs, ys, zs, 3.42, 3.60, 2.20, 3.16, pz - 0.08, pz + 0.08, True, PID_WALNUT)
    _set_box(occ, paint, xs, ys, zs, 1.84, 3.60, 2.20, 2.48, -3.04, -2.88, True, PID_CHESTNUT_DARK)
    _set_box(occ, paint, xs, ys, zs, 1.84, 3.60, 2.96, 3.12, -3.04, -2.88, True, PID_CHESTNUT_MID)
    for px in (1.92, 2.40, 2.92, 3.44):
        _set_box(occ, paint, xs, ys, zs, px - 0.08, px + 0.08, 2.48, 2.96, -3.04, -2.88, True, PID_WALNUT)
    # Corner timber support columns under landing down to ground plinth (keep tidy!)
    for (px, pz) in ((3.42, -2.92), (3.42, -1.64), (1.92, -2.92)):
        _set_box(occ, paint, xs, ys, zs, px - 0.08, px + 0.08, 0.24, 2.36, pz - 0.08, pz + 0.08, True, PID_CHESTNUT_DARK)

    # 3. Seamless 3-step stairs from rear-right landing (y=2.36) -> back_nZ balcony (y=2.96)
    _set_box(occ, paint, xs, ys, zs, 1.16, 1.84, 2.20, 4.76, -3.04, -2.16, False)
    for k, (sx0, sx1, sy) in enumerate([
        (1.60, 1.84, 2.56),
        (1.38, 1.60, 2.76),
        (1.16, 1.38, 2.96),
    ]):
        _set_box(occ, paint, xs, ys, zs, sx0, sx1, 2.20, sy, -2.88, -2.16, True, PID_OAK_MID)
        _set_box(occ, paint, xs, ys, zs, sx0, sx1, 2.20, sy + 0.12, -3.04, -2.88, True, PID_CHESTNUT_DARK)
        _set_box(occ, paint, xs, ys, zs, sx0, sx1, sy + 0.56, sy + 0.72, -3.04, -2.88, True, PID_CHESTNUT_MID)
        _set_box(occ, paint, xs, ys, zs, sx0 + 0.06, sx0 + 0.18, sy + 0.12, sy + 0.56, -3.04, -2.88, True, PID_WALNUT)

    # 4. Seamless 3-step stairs from rear-right landing (y=2.36) -> right_pX balcony (y=2.96)
    _set_box(occ, paint, xs, ys, zs, 1.92, 2.48, 2.20, 4.76, -2.04, -1.36, False)
    for sz0, sz1, sy in [
        (-1.96, -1.76, 2.56),
        (-1.76, -1.56, 2.76),
        (-1.56, -1.36, 2.96),
    ]:
        _set_box(occ, paint, xs, ys, zs, 1.92, 2.48, 2.20, sy, sz0, sz1, True, PID_OAK_MID)

    # 5. Extend & unify ALL 4 wrap-around 2F balcony decks at y=2.96m + continuous guardrails + >=1.80m headroom
    # 5a. Clear balcony air corridors (up to y=4.76m so headroom = 4.76 - 2.96 = 1.80m!)
    #     while gently trimming overhanging roof eave tips below 4.76m outside main walls (x > 2.04 on right, x < -3.08 on left)
    # Trim right roof eave overhanging balcony below y=4.76
    _set_box(occ, paint, xs, ys, zs, 2.04, 2.56, 3.80, 4.76, -2.12, 2.40, False)
    # Trim left roof eave overhanging balcony below y=4.76
    _set_box(occ, paint, xs, ys, zs, -3.70, -3.08, 3.80, 4.76, -2.20, 2.40, False)
    # Trim back eave overhang near back balcony below y=4.76
    _set_box(occ, paint, xs, ys, zs, -3.60, 1.92, 3.80, 4.76, -3.04, -2.20, False)

    # 5b. Clear old narrow inner balcony railings on back_nZ, left_nX, front_pZ before rebuilding wide perimeter
    _set_box(occ, paint, xs, ys, zs, -3.64, 1.16, 2.96, 4.76, -3.04, -2.16, False)  # back_nZ
    _set_box(occ, paint, xs, ys, zs, -3.68, -2.96, 2.96, 4.76, -2.88, 2.88, False) # left_nX
    _set_box(occ, paint, xs, ys, zs, -3.64, 2.48, 2.96, 4.76, 2.12, 2.96, False)   # front_pZ
    _set_box(occ, paint, xs, ys, zs, 1.92, 2.52, 2.96, 4.76, -1.36, 2.88, False)   # right_pX

    # 5c. Build continuous solid 2F plank deck (y=2.76..2.96m) on all 4 sides
    # back_nZ: x in [-3.56, +1.16], z in [-2.88, -2.16] (0.72m clear)
    _set_box(occ, paint, xs, ys, zs, -3.56, 1.16, 2.76, 2.96, -2.88, -2.16, True, PID_OAK_MID)
    # left_nX: x in [-3.56, -2.96], z in [-2.88, +2.80] (0.60m clear)
    _set_box(occ, paint, xs, ys, zs, -3.56, -2.96, 2.76, 2.96, -2.88, 2.80, True, PID_OAK_MID)
    # front_pZ: x in [-3.56, +2.44], z in [+2.12, +2.80] (0.68m clear)
    _set_box(occ, paint, xs, ys, zs, -3.56, 2.44, 2.76, 2.96, 2.12, 2.80, True, PID_OAK_MID)
    # right_pX: x in [+1.92, +2.44], z in [-1.36, +2.80] (0.52m clear + unobstructed stair divider)
    _set_box(occ, paint, xs, ys, zs, 1.92, 2.44, 2.76, 2.96, -1.36, 2.80, True, PID_OAK_MID)

    # 5d. Outer perimeter timber guardrails (y=2.96..3.60m) with top rail + mid balusters + corner posts
    def build_rail_x(rx0: float, rx1: float, rz0: float, rz1: float) -> None:
        _set_box(occ, paint, xs, ys, zs, rx0, rx1, 2.76, 3.08, rz0, rz1, True, PID_CHESTNUT_DARK)
        _set_box(occ, paint, xs, ys, zs, rx0, rx1, 3.44, 3.60, rz0, rz1, True, PID_CHESTNUT_MID)
        px = rx0 + 0.08
        while px <= rx1 - 0.04:
            _set_box(occ, paint, xs, ys, zs, px - 0.06, px + 0.06, 3.08, 3.44, rz0, rz1, True, PID_WALNUT)
            px += 0.44

    def build_rail_z(rx0: float, rx1: float, rz0: float, rz1: float) -> None:
        _set_box(occ, paint, xs, ys, zs, rx0, rx1, 2.76, 3.08, rz0, rz1, True, PID_CHESTNUT_DARK)
        _set_box(occ, paint, xs, ys, zs, rx0, rx1, 3.44, 3.60, rz0, rz1, True, PID_CHESTNUT_MID)
        pz = rz0 + 0.08
        while pz <= rz1 - 0.04:
            _set_box(occ, paint, xs, ys, zs, rx0, rx1, 3.08, 3.44, pz - 0.06, pz + 0.06, True, PID_WALNUT)
            pz += 0.44

    build_rail_x(-3.68, 1.16, -3.00, -2.88)   # back outer rail
    build_rail_z(-3.68, -3.56, -3.00, 2.92)   # left outer rail
    build_rail_x(-3.68, 2.52, 2.80, 2.92)     # front outer rail
    build_rail_z(2.44, 2.52, -1.36, 2.92)     # right divider rail separating right balcony from stair

    # Add neat support braces underneath widened front/back/left balconies
    for bx in (-3.20, -1.60, 0.0, 1.20):
        _set_box(occ, paint, xs, ys, zs, bx - 0.08, bx + 0.08, 2.48, 2.76, -2.60, -2.16, True, PID_CHESTNUT_DARK)
    for bx in (-3.20, -1.80, -0.40, 1.00, 2.20):
        _set_box(occ, paint, xs, ys, zs, bx - 0.08, bx + 0.08, 2.52, 2.76, 2.12, 2.68, True, PID_CHESTNUT_DARK)
    # Under rear back_nZ left corner post down to plinth for visual weight
    _set_box(occ, paint, xs, ys, zs, -3.60, -3.44, 0.24, 2.88, -2.96, -2.80, True, PID_CHESTNUT_DARK)

    vox = finalize_colors_and_repaint(occ, paint, horizontal_bias_passes=24)

    # Headroom & continuity self-check
    min_clr = 9.9
    for xm in np.arange(2.56, 3.30, 0.16):
        ix = int(round(xm / VOX + occ.shape[0] * 0.5))
        for zm in np.arange(-1.40, 1.80, 0.20):
            iz = int(round(zm / VOX + occ.shape[2] * 0.5))
            # top solid below 2.5m
            tops = np.where(occ[ix, :int(2.50 / VOX), iz])[0]
            if len(tops):
                yt = (int(tops.max()) + 1) * VOX
                ab = np.where(occ[ix, int(tops.max()) + 1:, iz])[0]
                clr = int(ab[0]) * VOX if len(ab) else 9.9
                min_clr = min(min_clr, clr)
    # Check all 4 2F balcony walkable strips at y=2.96m
    balc_samples = [
        ("right", np.arange(2.04, 2.38, 0.08), np.arange(-1.28, 2.72, 0.16)),
        ("front", np.arange(-3.40, 2.36, 0.16), np.arange(2.24, 2.72, 0.08)),
        ("left", np.arange(-3.48, -3.08, 0.08), np.arange(-2.72, 2.72, 0.16)),
        ("back", np.arange(-3.48, 1.08, 0.16), np.arange(-2.76, -2.28, 0.08)),
    ]
    balc_min_clr = {}
    for bname, x_rng, z_rng in balc_samples:
        mc = 9.9
        for xm in x_rng:
            ix = int(round(xm / VOX + occ.shape[0] * 0.5))
            for zm in z_rng:
                iz = int(round(zm / VOX + occ.shape[2] * 0.5))
                iy_floor = int(round(2.96 / VOX)) - 1
                assert occ[ix, iy_floor, iz], f"b_house_04 missing floor at {bname} ({xm:.2f}, {zm:.2f})"
                ab = np.where(occ[ix, iy_floor + 1:, iz])[0]
                clr = int(ab[0]) * VOX if len(ab) else 9.9
                mc = min(mc, clr)
        balc_min_clr[bname] = round(mc, 3)
        assert mc >= 1.75, f"b_house_04 {bname} headroom {mc:.2f}m < 1.75m"

    report = {
        "stair_min_headroom_m": round(min_clr, 3),
        "balcony_min_headroom_m": balc_min_clr,
        "stair_clear_width_m": 0.88,
        "wall_y_slice_m": [0.48, 1.52],
    }
    return occ, vox, meta, report


# ---------------------------------------------------------------------------
# Building 4: b_cliff_carved_b (Clear left_nX stair & covered 2F balcony >=1.80m)
# ---------------------------------------------------------------------------
def edit_b_cliff_carved_b() -> tuple[np.ndarray, np.ndarray, dict[str, Any], dict[str, Any]]:
    occ, surf, meta = load_glb_voxel_state("b_cliff_carved_b")
    paint = np.where(occ, surf, np.int16(-1)).astype(np.int16)
    xs, ys, zs = grid_coords(occ.shape)

    # 1. Under-balcony alcove (x in [-2.24, -1.24], z in [+0.04, +1.76], y in [0.28, 1.88]):
    #    Convert buried stair steps into warm recessed timber-framed adobe/sandstone alcove wall
    _set_box(occ, paint, xs, ys, zs, -2.28, -1.20, 0.28, 1.88, 0.04, 1.84, False)
    _set_box(occ, paint, xs, ys, zs, -2.12, -1.20, 0.28, 1.84, 0.04, 1.40, True, PID_OAK_LIGHT)
    _set_box(occ, paint, xs, ys, zs, -2.12, -1.20, 0.28, 0.52, 0.04, 1.44, True, PID_DIRT_WARM)
    _set_box(occ, paint, xs, ys, zs, -2.16, -1.20, 1.68, 1.88, 0.04, 1.64, True, PID_CHESTNUT_DARK)
    _set_box(occ, paint, xs, ys, zs, -2.24, -2.12, 0.28, 1.88, 1.56, 1.72, True, PID_WALNUT)  # front corner post

    # 2. Ensure base stone foundation pad under new outer stair (x in [-3.36, -2.28], z in [-1.04, +2.00])
    _set_box(occ, paint, xs, ys, zs, -3.36, -2.24, 0.00, 0.28, -1.04, 2.00, True, PID_DIRT_WARM)

    # 3. Clear & build outer-left open-sky stair (x in [-3.28, -2.28], width=1.00m >= 0.95m)
    #    ascending cleanly from front ground (z=+1.76, y=0.28) backward to landing (z=-0.36, y=2.04)
    _set_box(occ, paint, xs, ys, zs, -3.40, -2.24, 0.28, 4.44, -0.36, 1.96, False)
    # Gentle step-on apron from y=0.0..0.28 at z=[1.76, 1.96]
    _set_box(occ, paint, xs, ys, zs, -3.28, -2.28, 0.00, 0.20, 1.84, 1.96, True, PID_PAVER_MID)
    n_steps = 11
    z0_s, z1_s = 1.76, -0.36  # dz = 2.12m
    y0_s, y1_s = 0.28, 2.04   # dy = 1.76m (~39.7 deg slope!)
    for si in range(n_steps):
        sz0 = z0_s - (si + 1) * ((z0_s - z1_s) / n_steps)
        sz1 = z0_s - si * ((z0_s - z1_s) / n_steps)
        sy = min(y1_s, round((y0_s + (si + 1) * ((y1_s - y0_s) / n_steps)) / VOX) * VOX)
        # Warm stone under-stair wall & terracotta tread cap
        _set_box(occ, paint, xs, ys, zs, -3.28, -2.28, 0.24, max(0.24, sy - 0.12), sz0, sz1, True, PID_DIRT_WARM)
        _set_box(occ, paint, xs, ys, zs, -3.28, -2.28, max(0.24, sy - 0.12), sy, sz0, sz1, True, PID_TERRA_BRIGHT)
        # Openwork outer timber handrail (x in [-3.40, -3.28]): sloped stringer + balusters + handrail
        _set_box(occ, paint, xs, ys, zs, -3.40, -3.28, max(0.24, sy - 0.20), sy + 0.04, sz0, sz1, True, PID_CHESTNUT_DARK)
        _set_box(occ, paint, xs, ys, zs, -3.40, -3.28, sy + 0.60, sy + 0.76, sz0, sz1, True, PID_CHESTNUT_MID)
        if si % 2 == 0 or si == n_steps - 1:
            _set_box(occ, paint, xs, ys, zs, -3.40, -3.28, sy, sy + 0.64, sz0 + 0.02, sz0 + 0.14, True, PID_WALNUT)
        if si in (4, 8, 10):
            _set_box(occ, paint, xs, ys, zs, -3.40, -3.28, 0.24, sy, sz0, sz0 + 0.14, True, PID_CHESTNUT_DARK)
    _set_box(occ, paint, xs, ys, zs, -3.40, -3.28, 0.24, 1.08, 1.72, 1.88, True, PID_CHESTNUT_DARK)

    # 4. Carve generous cliff-rock 2F landing pocket (x in [-3.28, -1.24], z in [-1.04, -0.36], y in [2.04, 4.44))
    #    plus connecting transition over z in [-0.36, +0.04] into 2F covered balcony
    _set_box(occ, paint, xs, ys, zs, -3.28, -1.24, 2.04, 4.44, -1.04, 0.04, False)
    # Ensure flat walkable landing floor at exact y=2.04m
    _set_box(occ, paint, xs, ys, zs, -3.28, -1.24, 0.00, 2.04, -1.04, -0.36, True, PID_SANDSTONE_WARM)
    _set_box(occ, paint, xs, ys, zs, -3.28, -1.24, 1.88, 2.04, -1.04, -0.36, True, PID_PAVER_MID)
    # Connect landing floor under z in [-0.36, +0.04] cleanly across x in [-2.28, -1.24]
    _set_box(occ, paint, xs, ys, zs, -2.28, -1.24, 1.84, 2.04, -0.36, 0.04, True, PID_OAK_MID)
    # Protective carved cliff parapet on outer edge of landing (x in [-3.40, -3.28], z in [-1.04, -0.36])
    _set_box(occ, paint, xs, ys, zs, -3.40, -3.28, 1.88, 2.76, -1.08, -0.36, True, PID_WALNUT)
    # Solid rock wall behind z < -1.04 preserved naturally!

    # 5. Clean & open 2F covered balcony (x in [-2.24, -1.24], z in [+0.04, +1.64])
    #    Clear duplicate y=2.36..2.52 interior blocker & raise porch roof from [2.92..3.32] -> [3.88..4.24]
    _set_box(occ, paint, xs, ys, zs, -2.36, -1.24, 2.04, 4.24, 0.04, 1.80, False)
    # Floor slab at exact y=2.04m ([1.84, 2.04])
    _set_box(occ, paint, xs, ys, zs, -2.28, -1.20, 1.84, 2.04, 0.04, 1.76, True, PID_CHESTNUT_DARK)
    _set_box(occ, paint, xs, ys, zs, -2.24, -1.24, 1.96, 2.04, 0.04, 1.68, True, PID_OAK_MID)
    # Outer left balustrade (x in [-2.32, -2.24], z in [+0.04, +1.76], y=2.04..2.64)
    _set_box(occ, paint, xs, ys, zs, -2.32, -2.24, 2.04, 2.24, 0.04, 1.76, True, PID_CHESTNUT_DARK)
    _set_box(occ, paint, xs, ys, zs, -2.32, -2.24, 2.52, 2.64, 0.04, 1.76, True, PID_CHESTNUT_MID)
    for pz in (0.12, 0.56, 1.00, 1.40, 1.68):
        _set_box(occ, paint, xs, ys, zs, -2.32, -2.24, 2.24, 2.52, pz - 0.06, pz + 0.06, True, PID_WALNUT)
    # Front balustrade (z in [+1.64, +1.76], x in [-2.32, -1.20], y=2.04..2.64)
    _set_box(occ, paint, xs, ys, zs, -2.32, -1.20, 2.04, 2.24, 1.64, 1.76, True, PID_CHESTNUT_DARK)
    _set_box(occ, paint, xs, ys, zs, -2.32, -1.20, 2.52, 2.64, 1.64, 1.76, True, PID_CHESTNUT_MID)
    for px in (-2.04, -1.68, -1.36):
        _set_box(occ, paint, xs, ys, zs, px - 0.06, px + 0.06, 2.24, 2.52, 1.64, 1.76, True, PID_WALNUT)
    # Tall corner posts supporting raised porch roof at y=3.88m
    for (px, pz) in ((-2.28, 1.68), (-2.28, 0.08)):
        _set_box(occ, paint, xs, ys, zs, px - 0.06, px + 0.06, 2.04, 3.88, pz - 0.06, pz + 0.06, True, PID_WALNUT)
    # Raised covered balcony pitched roof ([3.88..4.36m], integrated seamlessly into house side gable!)
    # Ensures interior vertical clearance 3.88 - 2.04 = 1.84m >= 1.80m everywhere!
    _set_box(occ, paint, xs, ys, zs, -2.40, -1.08, 3.88, 4.00, -0.04, 1.84, True, PID_WALNUT)
    _set_box(occ, paint, xs, ys, zs, -2.44, -1.20, 4.00, 4.12, -0.08, 1.88, True, PID_TERRA_MID)
    _set_box(occ, paint, xs, ys, zs, -2.16, -1.20, 4.12, 4.24, -0.04, 1.84, True, PID_TERRA_BRIGHT)
    _set_box(occ, paint, xs, ys, zs, -1.76, -1.20, 4.24, 4.36, 0.00, 1.80, True, PID_TERRA_MID)
    # Thicken inner right-side house wall & front-right corner junction by 4 voxels (x in [-1.24, -1.08], z in [-0.04, +1.84])
    # so zero single-layer thin-wall pinholes or daylight leaks appear inside the 2F covered shelter while x <= -1.28 stays open!
    _set_box(occ, paint, xs, ys, zs, -1.24, -1.08, 2.04, 3.92, -0.04, 1.84, True, PID_OAK_LIGHT)
    _set_box(occ, paint, xs, ys, zs, -1.24, -1.12, 2.04, 2.20, -0.04, 1.84, True, PID_CHESTNUT_DARK)
    _set_box(occ, paint, xs, ys, zs, -1.24, -1.12, 2.88, 3.00, -0.04, 1.84, True, PID_CHESTNUT_DARK)
    _set_box(occ, paint, xs, ys, zs, -1.24, -1.08, 2.04, 3.92, 1.68, 1.84, True, PID_CHESTNUT_DARK)
    _set_box(occ, paint, xs, ys, zs, -1.24, -1.08, 3.76, 3.92, -0.04, 1.84, True, PID_WALNUT)

    # 6. Clean any tiny floating carved-rock splinters around the cliff doorway
    gw, gh, gd = occ.shape
    removed_splinters = remove_small_floating_in_box(
        occ, paint,
        0, int((-1.20 / VOX) + gw * 0.5),
        int(1.60 / VOX), int(4.48 / VOX),
        int((-1.16 / VOX) + gd * 0.5), int((1.92 / VOX) + gd * 0.5),
        min_size=80,
    )

    vox = finalize_colors_and_repaint(occ, paint, horizontal_bias_passes=24)

    # Assert headroom >= 1.80m & width >= 0.95m along the entire left_nX climb & 2F covered balcony
    min_stair_clr = 9.9
    for xm in np.arange(-3.24, -2.32, 0.12):
        ix = int(round(xm / VOX + gw * 0.5))
        for zm in np.arange(-0.96, 1.72, 0.12):
            iz = int(round(zm / VOX + gd * 0.5))
            # top solid below 2.5m
            tops = np.where(occ[ix, :int(2.50 / VOX), iz])[0]
            if len(tops):
                ab = np.where(occ[ix, int(tops.max()) + 1:, iz])[0]
                clr = int(ab[0]) * VOX if len(ab) else 9.9
                min_stair_clr = min(min_stair_clr, clr)
    min_balc_clr = 9.9
    for xm in np.arange(-2.20, -1.28, 0.08):
        ix = int(round(xm / VOX + gw * 0.5))
        for zm in np.arange(-0.96, 1.60, 0.12):
            iz = int(round(zm / VOX + gd * 0.5))
            iy_fl = int(round(2.04 / VOX)) - 1
            assert occ[ix, iy_fl, iz], f"b_cliff_carved_b missing floor at ({xm:.2f}, {zm:.2f})"
            ab = np.where(occ[ix, iy_fl + 1:, iz])[0]
            clr = int(ab[0]) * VOX if len(ab) else 9.9
            min_balc_clr = min(min_balc_clr, clr)
    assert min_stair_clr >= 1.80, f"stair headroom {min_stair_clr:.2f} < 1.80"
    assert min_balc_clr >= 1.80, f"balcony headroom {min_balc_clr:.2f} < 1.80"

    report = {
        "stair_min_headroom_m": round(min_stair_clr, 3),
        "balcony_min_headroom_m": round(min_balc_clr, 3),
        "stair_clear_width_m": 1.00,
        "balcony_clear_width_m": 1.00,
        "removed_splinters": removed_splinters,
        "wall_y_slice_m": [0.60, 2.08],
    }
    return occ, vox, meta, report


# ---------------------------------------------------------------------------
# Footprint & Exterior Geometry Builders
# ---------------------------------------------------------------------------
def compute_r22_footprint_entry(
    bid: str,
    occ: np.ndarray,
    meta: dict[str, Any],
    old_entry: dict[str, Any],
    *,
    wall_y_range: tuple[float, float],
    wall_exclude_mask_2d: np.ndarray | None = None,
) -> dict[str, Any]:
    gw, gh, gd = occ.shape
    ox_m = gw * 0.5 * VOX
    oz_m = gd * 0.5 * VOX

    # Base footprint [0.0, 0.24]
    iy_b = min(gh, int(round(0.24 / VOX)))
    base_2d = np.any(occ[:, 0:iy_b, :], axis=1)
    bx, bz = np.where(base_2d)
    b_min_x = round((int(bx.min()) - gw * 0.5) * VOX, 4)
    b_max_x = round((int(bx.max()) + 1 - gw * 0.5) * VOX, 4)
    b_min_z = round((int(bz.min()) - gd * 0.5) * VOX, 4)
    b_max_z = round((int(bz.max()) + 1 - gd * 0.5) * VOX, 4)
    base_bmask, base_blk = r21._quantize_blocks_2d(
        r21._clean_mask_2d(base_2d, close_r=1, open_r=1), block=6, min_fill_frac=0.30
    )
    base_rects = r21._decompose_rects_2d(base_bmask, VOX * base_blk, ox_m, oz_m, y0=0.0, y1=0.24)
    support_pts = old_entry.get("base_footprint", {}).get("support_sample_points_xz", [[0.0, 0.0]])

    # Wall collision slice strictly above floor plinth skirt!
    iy_w0 = max(1, int(round(wall_y_range[0] / VOX)))
    iy_w1 = min(gh, int(round(wall_y_range[1] / VOX)))
    wall_raw = np.any(occ[:, iy_w0:iy_w1, :], axis=1)
    wall_clean = r21._clean_mask_2d(wall_raw, close_r=1, open_r=2)
    if wall_exclude_mask_2d is not None:
        wall_clean[wall_exclude_mask_2d] = False

    wall_bmask, wall_blk = r21._quantize_blocks_2d(wall_clean, block=6, min_fill_frac=0.35)
    cell_m = VOX * wall_blk
    # Re-apply exclusion mask at quantized 0.24m cell centers so quantized cells never bleed into stair entry!
    if wall_exclude_mask_2d is not None:
        bw, bd = wall_bmask.shape
        for bix in range(bw):
            for biz in range(bd):
                if wall_bmask[bix, biz]:
                    vx = min(gw - 1, int(bix * wall_blk + wall_blk // 2))
                    vz = min(gd - 1, int(biz * wall_blk + wall_blk // 2))
                    if wall_exclude_mask_2d[vx, vz]:
                        wall_bmask[bix, biz] = False

    wall_y1_out = 2.0 if bid == "b_house_04" else 2.2
    wall_segments = r21._decompose_rects_2d(wall_bmask, cell_m, ox_m, oz_m, y0=0.0, y1=wall_y1_out)
    corners = r21._extract_corners_2d(wall_bmask, cell_m, ox_m, oz_m)

    # Recompute overhang detail cleanly
    iy_eave = min(gh - 1, int(round(2.12 / VOX)))
    eave_2d = np.any(occ[:, iy_eave:, :], axis=1)
    overhang_detail = old_entry.get("eave_overhang_detail", {})
    max_overhang_m = old_entry.get("eave_overhang_m", 0.0)
    if np.any(wall_raw) and np.any(eave_2d):
        wx_i, wz_i = np.where(wall_raw)
        ex_i, ez_i = np.where(eave_2d)
        overhang_detail = {
            "max_m": max_overhang_m,
            "x_neg_m": round(max(0.0, (int(wx_i.min()) - int(ex_i.min())) * VOX), 4),
            "x_pos_m": round(max(0.0, (int(ex_i.max()) - int(wx_i.max())) * VOX), 4),
            "z_neg_m": round(max(0.0, (int(wz_i.min()) - int(ez_i.min())) * VOX), 4),
            "z_pos_m": round(max(0.0, (int(ez_i.max()) - int(wz_i.max())) * VOX), 4),
        }

    out = dict(old_entry)
    out["full_aabb"] = {
        "min": meta["aabb_min"],
        "max": meta["aabb_max"],
        "size": meta["size_m"],
    }
    out["base_footprint"] = {
        "min_x": b_min_x,
        "max_x": b_max_x,
        "min_z": b_min_z,
        "max_z": b_max_z,
        "cx": round(0.5 * (b_min_x + b_max_x), 4),
        "cz": round(0.5 * (b_min_z + b_max_z), 4),
        "sx": round(b_max_x - b_min_x, 4),
        "sz": round(b_max_z - b_min_z, 4),
        "area_m2": round(float(np.sum(base_2d)) * VOX * VOX, 2),
        "rects": base_rects,
        "support_sample_points_xz": support_pts,
    }
    out["wall_segments"] = wall_segments
    out["corners"] = corners
    out["eave_overhang_detail"] = overhang_detail
    out["r22_stair_edited"] = True
    return out


def l2w(b: dict[str, Any], lx: float, ly: float, lz: float) -> list[float]:
    yaw = math.radians(float(b["yaw_deg"]))
    wx = float(b["x"]) + lx * math.cos(yaw) + lz * math.sin(yaw)
    wz = float(b["z"]) - lx * math.sin(yaw) + lz * math.cos(yaw)
    return [round(wx, 4), round(float(b["y"]) + ly, 4), round(wz, 4)]


def build_exterior_stairs_geometry_json(layout_spec: dict[str, Any]) -> dict[str, Any]:
    """Export precise local & world coordinates for all walkable exterior stairs, balconies & 2F doors."""
    b_by_id = {b["id"]: b for b in layout_spec["buildings"]}

    # Reusable per-asset local specs
    house04_local = {
        "asset_id": "b_house_04",
        "ramps": [
            # Smooth entry bevel from ground plinth skirt (y=0.0->0.24) + main right_pX stair flight
            {
                "id": "entry_apron",
                "p0": [2.92, 0.0, 2.24],
                "p1": [2.92, 0.24, 1.88],
                "width_m": 0.92,
                "p0_lip": 0.20,
                "p1_lip": 0.16,
                "with_rails": False,
                "needs_plinth": True,
                "plinth_color": "#9A8B76",
            },
            {
                "id": "right_main_stair",
                "p0": [2.92, 0.24, 1.84],
                "p1": [2.92, 2.36, -1.52],
                "width_m": 0.96,
                "p0_lip": 0.18,
                "p1_lip": 0.24,
                "with_rails": True,
                "rail_left": False,
                "rail_right": True,
                "rail_half_offset": 0.58,
            },
            {
                "id": "turn_back_balcony",
                "p0": [1.92, 2.36, -2.52],
                "p1": [1.10, 2.96, -2.52],
                "width_m": 0.86,
                "p0_lip": 0.18,
                "p1_lip": 0.20,
                "with_rails": False,
            },
            {
                "id": "turn_right_balcony",
                "p0": [2.08, 2.36, -2.08],
                "p1": [2.08, 2.96, -1.24],
                "width_m": 0.84,
                "p0_lip": 0.18,
                "p1_lip": 0.20,
                "with_rails": False,
            },
        ],
        "walkable_pads": [
            # Rear-right landing (y=2.36)
            {"id": "landing_rr", "cx": 2.60, "y": 2.36, "cz": -2.22, "sx": 1.78, "sy": 0.22, "sz": 1.44},
            # Back 2F balcony (y=2.96)
            {"id": "balc_back", "cx": -1.20, "y": 2.96, "cz": -2.52, "sx": 4.86, "sy": 0.22, "sz": 0.92},
            # Left 2F balcony (y=2.96)
            {"id": "balc_left", "cx": -3.26, "y": 2.96, "cz": -0.04, "sx": 0.86, "sy": 0.22, "sz": 5.84},
            # Front 2F balcony (y=2.96)
            {"id": "balc_front", "cx": -0.56, "y": 2.96, "cz": 2.46, "sx": 6.24, "sy": 0.22, "sz": 0.92},
            # Right 2F balcony (y=2.96)
            {"id": "balc_right", "cx": 2.08, "y": 2.96, "cz": 0.72, "sx": 0.88, "sy": 0.22, "sz": 4.24},
        ],
        "guardrails": [
            # Landing outer rails (y=2.36..3.60)
            {"id": "gr_land_E", "cx": 3.54, "y0": 2.30, "y1": 3.80, "cz": -2.28, "sx": 0.16, "sz": 1.56},
            {"id": "gr_land_N", "cx": 2.38, "y0": 2.30, "y1": 3.80, "cz": -3.00, "sx": 2.42, "sz": 0.16},
            # Wrap-around 2F outer rails (y=2.96..4.30) — >=0.79m clear walkway on all 4 sides for 0.64m capsule
            {"id": "gr_balc_back", "cx": -1.24, "y0": 2.90, "y1": 4.30, "cz": -3.00, "sx": 5.04, "sz": 0.14},
            {"id": "gr_balc_left", "cx": -3.72, "y0": 2.90, "y1": 4.30, "cz": -0.04, "sx": 0.14, "sz": 6.08},
            {"id": "gr_balc_front", "cx": -0.58, "y0": 2.90, "y1": 4.30, "cz": 2.92, "sx": 6.32, "sz": 0.14},
            {"id": "gr_balc_right_div", "cx": 2.52, "y0": 1.60, "y1": 4.30, "cz": 0.78, "sx": 0.08, "sz": 4.10},
            # 2F inner wall keep-out box (prevents clipping inside upper 2F room core while keeping balconies >=0.83m clear)
            {"id": "gr_2f_core", "cx": -0.60, "y0": 2.96, "y1": 5.40, "cz": -0.02, "sx": 4.52, "sz": 4.06},
            # 1F under-stair solid keep-out (below landing)
            {"id": "gr_under_land", "cx": 2.84, "y0": 0.0, "y1": 2.00, "cz": -2.24, "sx": 1.36, "sz": 1.36},
        ],
        "doors_2f": [
            {"id": "front_door_L", "local": [-1.82, 2.96, 2.42], "wall_local": [-1.82, 2.96, 2.06], "label_zh": "2F 阳台北门（行会会客厅）"},
            {"id": "front_door_R", "local": [0.68, 2.96, 2.42], "wall_local": [0.68, 2.96, 2.06], "label_zh": "2F 阳台西侧门"},
            {"id": "right_side_door", "local": [2.08, 2.96, 0.76], "wall_local": [1.80, 2.96, 0.76], "label_zh": "2F 东廊侧门"},
        ],
    }

    cliff_local = {
        "asset_id": "b_cliff_carved_b",
        "ramps": [
            {
                "id": "side_entry_apron",
                "p0": [-2.78, 0.0, 2.12],
                "p1": [-2.78, 0.28, 1.76],
                "width_m": 1.00,
                "p0_lip": 0.24,
                "p1_lip": 0.16,
                "with_rails": False,
                "needs_plinth": True,
                "plinth_color": "#9B8366",
            },
            {
                "id": "left_exterior_stair",
                "p0": [-2.78, 0.28, 1.76],
                "p1": [-2.78, 2.04, -0.36],
                "width_m": 1.00,
                "p0_lip": 0.18,
                "p1_lip": 0.24,
                "with_rails": True,
                "rail_left": True,
                "rail_right": False,
                "rail_half_offset": 0.56,
            },
            {
                "id": "front_stoop_apron",
                "p0": [0.0, 0.0, 3.04],
                "p1": [0.0, 0.28, 2.68],
                "width_m": 1.44,
                "p0_lip": 0.24,
                "p1_lip": 0.16,
                "with_rails": False,
                "needs_plinth": True,
                "plinth_color": "#9B8366",
            },
            {
                "id": "front_stoop_steps",
                "p0": [0.0, 0.28, 2.68],
                "p1": [0.0, 0.52, 1.96],
                "width_m": 1.44,
                "p0_lip": 0.18,
                "p1_lip": 0.24,
                "with_rails": False,
            },
        ],
        "walkable_pads": [
            # Top carved cliff landing (y=2.04m)
            {"id": "cliff_landing", "cx": -2.26, "y": 2.04, "cz": -0.72, "sx": 2.12, "sy": 0.22, "sz": 0.80},
            # Corridor joining landing into 2F covered balcony (y=2.04m)
            {"id": "balc_entry_neck", "cx": -1.78, "y": 2.04, "cz": -0.14, "sx": 1.12, "sy": 0.22, "sz": 0.64},
            # Covered 2F left balcony (y=2.04m)
            {"id": "balc_covered_2f", "cx": -1.76, "y": 2.04, "cz": 0.86, "sx": 1.08, "sy": 0.22, "sz": 1.66},
            # 1F front arch door threshold pad (y=0.52m)
            {"id": "stoop_threshold", "cx": 0.0, "y": 0.52, "cz": 1.88, "sx": 1.40, "sy": 0.20, "sz": 0.36},
        ],
        "guardrails": [
            # Outer rail along carved landing & balcony (wide 1.14m top turn into covered balcony)
            {"id": "gr_land_W", "cx": -3.36, "y0": 2.00, "y1": 3.40, "cz": -0.72, "sx": 0.16, "sz": 0.84},
            {"id": "gr_land_N", "cx": -2.26, "y0": 2.00, "y1": 3.40, "cz": -1.20, "sx": 2.32, "sz": 0.16},
            {"id": "gr_balc_W", "cx": -2.32, "y0": 2.00, "y1": 3.40, "cz": 0.90, "sx": 0.14, "sz": 1.72},
            {"id": "gr_balc_S", "cx": -1.76, "y0": 2.00, "y1": 3.40, "cz": 1.72, "sx": 1.18, "sz": 0.16},
            # Keep-out under 2F covered balcony at 1F (ground player cannot walk underneath!)
            {"id": "gr_under_balc_1f", "cx": -1.72, "y0": 0.0, "y1": 1.84, "cz": 0.88, "sx": 1.08, "sz": 1.72},
            # Keep-out on inner 2F house wall next to covered balcony
            {"id": "gr_2f_wall", "cx": -1.10, "y0": 2.04, "y1": 4.40, "cz": 0.40, "sx": 0.22, "sz": 2.88},
        ],
        "doors_2f": [],
    }

    chapel_local = {
        "asset_id": "b_chapel_summit",
        "ramps": [
            {
                "id": "chapel_front_plinth",
                "p0": [0.0, 0.0, 5.84],
                "p1": [0.0, 0.48, 5.16],
                "width_m": 1.80,
                "p0_lip": 0.24,
                "p1_lip": 0.24,
                "with_rails": False,
                "needs_plinth": False,
            }
        ],
        "walkable_pads": [
            {"id": "chapel_threshold", "cx": 0.0, "y": 0.48, "cz": 4.86, "sx": 1.96, "sy": 0.20, "sz": 0.64},
        ],
        "guardrails": [],
        "doors_2f": [],
    }

    # Stamp world coordinates per placed building instance
    instances: list[dict[str, Any]] = []

    def make_instance(bid: str, local_spec: dict[str, Any], stair_id: str, target_desc: str, secondary_stair_id: str | None = None) -> dict[str, Any]:
        b = b_by_id[bid]
        w_ramps = []
        for rm in local_spec["ramps"]:
            p0w = l2w(b, *rm["p0"])
            p1w = l2w(b, *rm["p1"])
            w_ramps.append({**rm, "p0_world": p0w, "p1_world": p1w})
        w_pads = []
        for pd in local_spec["walkable_pads"]:
            w_pads.append({**pd, "pos_world": l2w(b, pd["cx"], pd["y"] - pd["sy"] * 0.5, pd["cz"]), "yaw_deg": float(b["yaw_deg"])})
        w_rails = []
        for gr in local_spec["guardrails"]:
            ymid = 0.5 * (gr["y0"] + gr["y1"])
            w_rails.append({**gr, "pos_world": l2w(b, gr["cx"], ymid, gr["cz"]), "sy": gr["y1"] - gr["y0"], "yaw_deg": float(b["yaw_deg"])})
        w_doors = []
        for dr in local_spec["doors_2f"]:
            w_doors.append({
                **dr,
                "pos_world": l2w(b, *dr["local"]),
                "wall_pos_world": l2w(b, *dr["wall_local"]),
            })
        return {
            "building_id": bid,
            "asset_id": local_spec["asset_id"],
            "tier": b["tier"],
            "stair_id": stair_id,
            "secondary_stair_id": secondary_stair_id,
            "target_desc": target_desc,
            "building_pose": {"x": b["x"], "y": b["y"], "z": b["z"], "yaw_deg": b["yaw_deg"]},
            "ramps": w_ramps,
            "walkable_pads": w_pads,
            "guardrails": w_rails,
            "doors_2f": w_doors,
        }

    instances.append(make_instance(
        "plaza_house_04", house04_local, "S11",
        "主广场东侧冒险者行会外木梯 -> 整圈2F木阳台 & 2F会客厅门(door_guild_2f)"
    ))
    instances.append(make_instance(
        "harbor_west_inn", house04_local, "S12",
        "0m 西码头船员驿站外木梯 -> 整圈2F河港观景阳台"
    ))
    instances.append(make_instance(
        "mid_east_carved", cliff_local, "S13",
        "+12m 东翼凿壁商铺左侧外梯 -> 崖壁2F带顶阳台；正门石阶S14 -> 一层拱门",
        secondary_stair_id="S14"
    ))
    instances.append(make_instance(
        "summit_chapel", chapel_local, "Chapel_Plinth",
        "+34m 崖顶圣堂正门石台基平滑斜坡 -> 圣堂正门平台"
    ))

    # Attach active exterior door binding for plaza_house_04 2F door -> adventurer_guild_hq 2F
    for inst in instances:
        if inst["building_id"] == "plaza_house_04":
            d0 = inst["doors_2f"][0]
            inst["active_balcony_door"] = {
                "id": "door_guild_2f",
                "interior_id": "adventurer_guild_hq",
                "floor": "2F",
                "label_zh": "冒险者行会 2F 阳台门",
                "interact_world": d0["pos_world"],
                "entry_spawn_offset_from_interior_origin": [6.20, 3.60, -1.80],
                "exit_world": d0["pos_world"],
                "exit_yaw_deg": float(inst["building_pose"]["yaw_deg"]),
            }

    return {
        "schema": "round22_exterior_stairs_geometry_v1",
        "voxel_size_m": VOX,
        "local_specs": {
            "b_house_04": house04_local,
            "b_cliff_carved_b": cliff_local,
            "b_chapel_summit": chapel_local,
        },
        "instances": instances,
    }


# ---------------------------------------------------------------------------
# Blender 6-View After Renderer + Contact Sheet Composer
# ---------------------------------------------------------------------------
BLENDER_RENDER_CODE = r'''
import json, math, os, sys
from pathlib import Path
import bpy
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
r22_dir = Path(argv[0])
out_dir = Path(argv[1])
bids = argv[2].split(",")

VIEWS = [
    ("front_pZ", 0.0, 20.0),
    ("right_pX", 90.0, 20.0),
    ("back_nZ", 180.0, 20.0),
    ("left_nX", 270.0, 20.0),
    ("iso_FR", 40.0, 32.0),
    ("iso_BL", 220.0, 32.0),
]

def setup_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    scene.view_settings.exposure = 0.0
    world = bpy.data.worlds.new("Studio")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    bg = nt.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.76, 0.80, 0.86, 1.0)
        bg.inputs["Strength"].default_value = 0.72
    key_d = bpy.data.lights.new("KeySun", "SUN")
    key_d.energy = 2.6
    key_o = bpy.data.objects.new("KeySun", key_d)
    key_o.rotation_euler = (math.radians(48.0), math.radians(15.0), math.radians(-38.0))
    scene.collection.objects.link(key_o)
    fill_d = bpy.data.lights.new("FillSun", "SUN")
    fill_d.energy = 1.0
    fill_o = bpy.data.objects.new("FillSun", fill_d)
    fill_o.rotation_euler = (math.radians(58.0), math.radians(-10.0), math.radians(142.0))
    scene.collection.objects.link(fill_o)
    cam_d = bpy.data.cameras.new("Cam")
    cam_d.lens = 42.0
    cam_d.clip_start = 0.1
    cam_d.clip_end = 400.0
    cam_o = bpy.data.objects.new("Cam", cam_d)
    scene.collection.objects.link(cam_o)
    scene.camera = cam_o
    return scene, cam_o

for bid in bids:
    glb = r22_dir / f"{bid}_r22_vox.glb"
    scene, cam_o = setup_scene()
    bpy.ops.import_scene.gltf(filepath=str(glb))
    for mat in bpy.data.materials:
        if mat.use_nodes:
            for nd in mat.node_tree.nodes:
                if nd.type == "TEX_IMAGE":
                    nd.interpolation = "Closest"
    objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    corners = []
    for o in objs:
        for c in o.bound_box:
            corners.append(o.matrix_world @ Vector(c))
    mn = Vector((min(v.x for v in corners), min(v.y for v in corners), min(v.z for v in corners)))
    mx = Vector((max(v.x for v in corners), max(v.y for v in corners), max(v.z for v in corners)))
    center = (mn + mx) * 0.5
    radius = max(1.0, (mx - mn).length * 0.5)
    dist = radius * 2.85
    bdir = out_dir / bid
    bdir.mkdir(parents=True, exist_ok=True)
    for vname, yaw_d, elev_d in VIEWS:
        yaw = math.radians(yaw_d)
        elev = math.radians(elev_d)
        # In Blender Z-up after glTF import: front (+Z in glTF) is -Y in Blender
        dx = math.sin(yaw) * math.cos(elev)
        dy = -math.cos(yaw) * math.cos(elev)
        dz = math.sin(elev)
        cam_o.location = center + Vector((dx, dy, dz)) * dist
        direction = (center - cam_o.location).normalized()
        cam_o.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = str(bdir / f"{bid}_{vname}.png")
        bpy.ops.render.render(write_still=True)
'''


def render_after_sheets(bids: list[str]) -> list[str]:
    from PIL import Image, ImageDraw, ImageFont

    RENDER_DIR.mkdir(parents=True, exist_ok=True)
    tmp_py = RENDER_DIR / "_render_after_worker.py"
    tmp_py.write_text(BLENDER_RENDER_CODE, encoding="utf-8")
    cmd = [
        str(BLENDER_EXE), "--background", "--factory-startup",
        "--python", str(tmp_py),
        "--", str(R22_VOX_DIR), str(RENDER_DIR), ",".join(bids),
    ]
    proc = subprocess.run(cmd, capture_output=True, text=True, timeout=300)
    if proc.returncode != 0:
        raise RuntimeError(f"Blender render failed:\n{proc.stdout}\n{proc.stderr}")

    views = ["front_pZ", "right_pX", "back_nZ", "left_nX", "iso_FR", "iso_BL"]
    sheets = []
    for bid in bids:
        sheet = Image.new("RGB", (512 * 3, 512 * 2), (24, 24, 28))
        draw = ImageDraw.Draw(sheet)
        for idx, vname in enumerate(views):
            p = RENDER_DIR / bid / f"{bid}_{vname}.png"
            im = Image.open(p).convert("RGB")
            gx, gy = (idx % 3) * 512, (idx // 3) * 512
            sheet.paste(im, (gx, gy))
            draw.rectangle([gx, gy, gx + 210, gy + 26], fill=(22, 24, 29))
            draw.text((gx + 8, gy + 6), f"{bid}_r22 | {vname}", fill=(245, 245, 248))
        out_sheet = RENDER_DIR / f"sheet_{bid}_after.png"
        sheet.save(out_sheet)
        sheets.append(str(out_sheet))
    if tmp_py.exists():
        tmp_py.unlink()
    return sheets


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--render-after", action="store_true", help="Render 6-view after PNG sheets in Blender")
    parser.add_argument("--only", nargs="+", default=None, help="Optional subset of building IDs to process")
    args = parser.parse_args()

    R22_VOX_DIR.mkdir(parents=True, exist_ok=True)
    R22_FOOTPRINTS.parent.mkdir(parents=True, exist_ok=True)

    pal = vmc.load_palette(PAL_PATH)
    fp_src = R22_FOOTPRINTS if (args.only and R22_FOOTPRINTS.exists()) else R21_FOOTPRINTS
    fp_doc = json.loads(fp_src.read_text(encoding="utf-8"))
    layout_spec = json.loads(LAYOUT_SPEC_PATH.read_text(encoding="utf-8"))

    editors = {
        "b_house_02": edit_b_house_02,
        "b_mill_house": edit_b_mill_house,
        "b_house_04": edit_b_house_04,
        "b_cliff_carved_b": edit_b_cliff_carved_b,
    }
    target_ids = [b for b in (args.only or list(editors.keys())) if b in editors]

    summary: dict[str, Any] = {}
    for bid in target_ids:
        fn = editors[bid]
        occ, vox, meta, rep = fn()
        gw, gh, gd = occ.shape
        out_glb = R22_VOX_DIR / f"{bid}_r22_vox.glb"
        export_meta = vmc.build_and_export_voxel_glb(
            vox, out_glb, bid,
            palette=pal, voxel_size_m=VOX, origin_voxel=(gw * 0.5, 0.0, gd * 0.5),
            greedy=True,
            extra_meta={
                "source_r21": f"{bid}_r21_vox.glb",
                "r22_stair_report": rep,
            },
        )
        val = vmc.validate_voxel_glb(out_glb, expected_palette=pal)
        assert float(export_meta["voxel_size_m"]) == VOX
        assert int(val["out_of_palette"]) == 0, f"{bid} out_of_palette={val['out_of_palette']}"
        assert abs(float(export_meta["aabb_min"][1])) < 1e-6, f"{bid} min_y={export_meta['aabb_min'][1]}"

        # Recompute r22 wall footprints with stair-entrance deduction
        xs, ys, zs = grid_coords(occ.shape)
        X2, Z2 = xs[:, None], zs[None, :]
        excl: np.ndarray | None = None
        if bid == "b_house_04":
            # Deduct entire right_pX stair entrance, flight, and rear-right corner landing
            excl = (X2 >= 2.24) & (Z2 >= -3.04) & (Z2 <= 2.40)
        elif bid == "b_cliff_carved_b":
            # Deduct left_nX stair, top cliff landing, covered balcony area, and front_pZ stoop
            excl = ((X2 <= -1.20) & (Z2 >= -1.08) & (Z2 <= 2.40)) | ((np.abs(X2) <= 0.96) & (Z2 >= 1.72))

        old_fp = fp_doc["buildings"][bid]
        fp_doc["buildings"][bid] = compute_r22_footprint_entry(
            bid, occ, export_meta, old_fp,
            wall_y_range=tuple(rep["wall_y_slice_m"]),
            wall_exclude_mask_2d=excl,
        )
        summary[bid] = {
            "glb": str(out_glb),
            "voxel_count": int(occ.sum()),
            "out_of_palette": int(val["out_of_palette"]),
            "aabb_min": export_meta["aabb_min"],
            "aabb_max": export_meta["aabb_max"],
            "wall_segments_count": len(fp_doc["buildings"][bid]["wall_segments"]),
            **rep,
        }

    # Also clean b_chapel_summit wall_segments over its front plinth steps (|x| <= 1.15, z >= 4.52)
    chapel_fp = fp_doc["buildings"]["b_chapel_summit"]
    if not chapel_fp.get("r22_chapel_plinth_deducted", False):
        chapel_segs_out = []
        for seg in chapel_fp["wall_segments"]:
            cx, cz, sx, sz = seg["cx"], seg["cz"], seg["sx"], seg["sz"]
            z0, z1 = cz - sz * 0.5, cz + sz * 0.5
            x0, x1 = cx - sx * 0.5, cx + sx * 0.5
            # Split front plinth segment around |x| <= 1.20 for z > 4.56 so central steps & threshold remain walkable
            if z1 > 4.64 and z0 >= 4.40 and x0 < 1.20 and x1 > -1.20:
                if x0 < -1.20:
                    lsx = -1.20 - x0
                    chapel_segs_out.append({"cx": round((x0 - 1.20) * 0.5, 4), "cz": cz, "sx": round(lsx, 4), "sz": sz, "y0": 0.0, "y1": 2.4})
                if x1 > 1.20:
                    rsx = x1 - 1.20
                    chapel_segs_out.append({"cx": round((1.20 + x1) * 0.5, 4), "cz": cz, "sx": round(rsx, 4), "sz": sz, "y0": 0.0, "y1": 2.4})
            else:
                chapel_segs_out.append(seg)
        chapel_fp["wall_segments"] = chapel_segs_out
        chapel_fp["r22_chapel_plinth_deducted"] = True

    fp_doc["round22_notes"] = "Rebuilt footprints for b_house_02, b_mill_house, b_house_04, b_cliff_carved_b (stair/balcony/stoop deducted) and cleared b_chapel_summit front plinth center."
    R22_FOOTPRINTS.write_text(json.dumps(fp_doc, ensure_ascii=False, indent=2), encoding="utf-8")

    ext_geom = build_exterior_stairs_geometry_json(layout_spec)
    R22_EXT_GEOM.write_text(json.dumps(ext_geom, ensure_ascii=False, indent=2), encoding="utf-8")

    if args.render_after:
        sheets = render_after_sheets(target_ids)
        summary["after_sheets"] = sheets

    print(json.dumps(summary, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
