#!/usr/bin/env python3
"""Automated Per-Camera Walkable Clearance & Lighting Direction Alignment Audit.

Checks across all town cameras (cam_01..07, or Part 1 cam_01..03 in unit-test mode):
  Check A — Per-Camera Walkable Clearance (0.05m grid):
    * Rasterizes all 3D static obstacle colliders + NPCs (r=0.42m), excluding walkable floors/ramps.
    * Computes exact 2D Euclidean Distance Transform -> clearance = 2 * dist_to_obstacle (m).
    * Evaluates widest-corridor shortest paths between key entry/exit/portal/NPC waypoints,
      plus scans for navigable pinch traps (< 0.85m) with exact world (x, z) bottleneck alerts.
  Check B — Per-Camera Lighting Direction Alignment:
    * Uses view-space normal.png, occluder.png, clay.png (3D baseline), and 2D painted bg.png.
    * Clusters by (semantic occluder ID, chromaticity bucket), bins by normal orientation, solves
      IRLS-robust Lambertian shading L_est + confidence-gated ground cast-shadow azimuth.
    * Compares L_painted against Godot SunLight projected into each camera space (<= 22.0 deg
      and matching left/right X-sign).

Outputs:
  - docs/camera_clearance_and_lighting_audit.json
  - docs/camera_clearance_and_lighting_audit.md
  - deliverables/round4_part2/r4_p2_clearance_lighting_audit.png
"""

from __future__ import annotations

import argparse
import heapq
import json
import math
import os
import sys
from pathlib import Path
from typing import Any

os.environ.setdefault("MPLBACKEND", "Agg")
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.patches as mpatches
import numpy as np
from PIL import Image

PROJECT_ROOT = Path("C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice")
DEFAULT_INPUTS_JSON = PROJECT_ROOT / "docs" / "camera_audit_inputs.json"
DEFAULT_PASSES_DIR = PROJECT_ROOT / "deliverables" / "round4_part2" / "whitebox_passes"
DEFAULT_BG_DIRS = [
    PROJECT_ROOT / "godot_project" / "assets" / "backgrounds" / "ff9_plaza",
    PROJECT_ROOT / "deliverables" / "round4_part2" / "backgrounds",
]
DEFAULT_OUT_JSON = PROJECT_ROOT / "docs" / "camera_clearance_and_lighting_audit.json"
DEFAULT_OUT_MD = PROJECT_ROOT / "docs" / "camera_clearance_and_lighting_audit.md"
DEFAULT_OUT_COLLAGE = PROJECT_ROOT / "deliverables" / "round4_part2" / "r4_p2_clearance_lighting_audit.png"


# ---------------------------------------------------------------------------
# 3D Math Helpers (Godot Y-up, Euler YXZ, Camera look_at)
# ---------------------------------------------------------------------------
def basis_from_euler_yxz(rx_deg: float, ry_deg: float, rz_deg: float = 0.0) -> np.ndarray:
    rx, ry, rz = np.radians([rx_deg, ry_deg, rz_deg])
    Rx = np.array([[1.0, 0.0, 0.0], [0.0, np.cos(rx), -np.sin(rx)], [0.0, np.sin(rx), np.cos(rx)]])
    Ry = np.array([[np.cos(ry), 0.0, np.sin(ry)], [0.0, 1.0, 0.0], [-np.sin(ry), 0.0, np.cos(ry)]])
    Rz = np.array([[np.cos(rz), -np.sin(rz), 0.0], [np.sin(rz), np.cos(rz), 0.0], [0.0, 0.0, 1.0]])
    return Ry @ Rx @ Rz


def cam_basis_look_at(pos: list[float] | np.ndarray, target: list[float] | np.ndarray) -> np.ndarray:
    fwd = np.asarray(target, dtype=np.float64) - np.asarray(pos, dtype=np.float64)
    fwd /= max(np.linalg.norm(fwd), 1e-9)
    z_axis = -fwd  # Godot Camera3D looks down -Z; +Z points toward viewer
    up = np.array([0.0, 1.0, 0.0], dtype=np.float64)
    if abs(float(np.dot(z_axis, up))) > 0.995:
        up = np.array([0.0, 0.0, -1.0], dtype=np.float64)
    x_axis = np.cross(up, z_axis)
    x_axis /= max(np.linalg.norm(x_axis), 1e-9)
    y_axis = np.cross(z_axis, x_axis)
    return np.column_stack([x_axis, y_axis, z_axis])


def extract_cam_basis(cam: dict[str, Any]) -> np.ndarray:
    if "basis" in cam and isinstance(cam["basis"], list) and len(cam["basis"]) == 3:
        arr = np.asarray(cam["basis"], dtype=np.float64)
        if arr.shape == (3, 3):
            return arr
    if "basis_x" in cam and "basis_y" in cam and "basis_z" in cam:
        return np.column_stack([
            np.asarray(cam["basis_x"], dtype=np.float64),
            np.asarray(cam["basis_y"], dtype=np.float64),
            np.asarray(cam["basis_z"], dtype=np.float64),
        ])
    if "rotation_degrees" in cam:
        rx, ry, rz = cam["rotation_degrees"]
        return basis_from_euler_yxz(float(rx), float(ry), float(rz))
    return cam_basis_look_at(cam["pos"], cam["target"])


def extract_sun_world_dir(data: dict[str, Any]) -> tuple[np.ndarray, dict[str, Any]]:
    sun = data.get("sun_light") or data.get("sun") or {}
    for key in ("dir_toward_sun", "world_dir_toward_light", "light_dir_world", "world_dir", "basis_z"):
        if key in sun and isinstance(sun[key], (list, tuple)) and len(sun[key]) == 3:
            v = np.asarray(sun[key], dtype=np.float64)
            # If user accidentally exported ray travel dir (y < 0), flip toward sky
            if key == "ray_travel_dir" or (key == "world_dir" and v[1] < -0.05):
                v = -v
            v /= max(np.linalg.norm(v), 1e-9)
            return v, sun
    if "rotation_degrees" in sun:
        rx, ry, rz = sun["rotation_degrees"]
        b = basis_from_euler_yxz(float(rx), float(ry), float(rz))
        v = b[:, 2]
        v /= max(np.linalg.norm(v), 1e-9)
        return v, sun
    # Default Morningwind Plaza SunLight
    b = basis_from_euler_yxz(-42.0, -38.0, 0.0)
    return b[:, 2], {"rotation_degrees": [-42.0, -38.0, 0.0]}


def project_points(
    pts3d: np.ndarray, cam_pos: np.ndarray, cb: np.ndarray, fov_deg: float, w: int = 1920, h: int = 1080
) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    rel = (pts3d - cam_pos[None, :]) @ cb
    cz = -rel[:, 2]
    valid = cz > 0.2
    f_y = (h * 0.5) / math.tan(math.radians(fov_deg * 0.5))
    u = w * 0.5 + (rel[:, 0] / np.maximum(cz, 1e-6)) * f_y
    v = h * 0.5 - (rel[:, 1] / np.maximum(cz, 1e-6)) * f_y
    valid &= (u >= 2.0) & (u < w - 2.0) & (v >= 2.0) & (v < h - 2.0)
    return u, v, valid


def angle_deg(a: np.ndarray, b: np.ndarray) -> float:
    na = a / max(np.linalg.norm(a), 1e-9)
    nb = b / max(np.linalg.norm(b), 1e-9)
    return float(np.degrees(np.arccos(np.clip(float(np.dot(na, nb)), -1.0, 1.0))))


# ---------------------------------------------------------------------------
# Exact 2D Euclidean Distance Transform (Felzenszwalb & Huttenlocher)
# ---------------------------------------------------------------------------
def _edt_1d(f: np.ndarray) -> np.ndarray:
    n = len(f)
    v = np.zeros(n, dtype=np.int32)
    z = np.zeros(n + 1, dtype=np.float64)
    k = 0
    v[0] = 0
    z[0] = -1e18
    z[1] = 1e18
    for q in range(1, n):
        fq = float(f[q])
        while True:
            r = int(v[k])
            s = ((fq + q * q) - (float(f[r]) + r * r)) / (2.0 * q - 2.0 * r)
            if s <= z[k]:
                k -= 1
            else:
                break
        k += 1
        v[k] = q
        z[k] = s
        z[k + 1] = 1e18
    d = np.empty(n, dtype=np.float64)
    k = 0
    for q in range(n):
        while z[k + 1] < q:
            k += 1
        r = int(v[k])
        dq = q - r
        d[q] = dq * dq + f[r]
    return d


def edt_2d_meters(free_mask: np.ndarray, res: float) -> np.ndarray:
    h, w = free_mask.shape
    f = np.where(free_mask, 1e12, 0.0)
    g = np.empty_like(f)
    for x in range(w):
        g[:, x] = _edt_1d(f[:, x])
    d2 = np.empty_like(f)
    for y in range(h):
        d2[y, :] = _edt_1d(g[y, :])
    return np.sqrt(d2) * res


# ---------------------------------------------------------------------------
# Check A — 0.05m Obstacle Rasterization, Pairwise Gaps & Widest-Corridor Path
# ---------------------------------------------------------------------------
def normalize_colliders(data: dict[str, Any]) -> list[dict[str, Any]]:
    """Normalize static colliders and NPCs into clean 2D obstacle shapes."""
    raw_list: list[dict[str, Any]] = []
    for c in data.get("static_colliders", data.get("colliders", [])):
        item = dict(c)
        item.setdefault("is_npc", False)
        raw_list.append(item)
    for n in data.get("npcs", []):
        pos = n.get("pos", n.get("center", [0.0, 0.0, 0.0]))
        raw_list.append({
            "name": f"NPC_{n.get('id', n.get('name', 'npc'))}",
            "kind": "cylinder",
            "center": pos,
            "radius": float(n.get("radius", 0.42)),
            "height": float(n.get("height", 1.65)),
            "is_npc": True,
        })

    obstacles: list[dict[str, Any]] = []
    for idx, c in enumerate(raw_list):
        name = str(c.get("name", f"col_{idx}"))
        lname = name.lower()
        if c.get("is_walkable_floor") or c.get("is_floor") or c.get("role") == "floor":
            continue
        if any(tok in lname for tok in ("floor", "deck", "ramp", "stair_ramp", "boardwalk", "walkable", "walkway")):
            continue

        kind_raw = str(c.get("kind", c.get("shape", "box"))).lower()
        center = c.get("center", c.get("pos", [0.0, 0.0, 0.0]))
        cx, cy, cz = float(center[0]), float(center[1]), float(center[2])

        # Vertical filter: ignore flat slabs below y<=0.15 or high overhead clotheslines/canopies (y_min >= 1.85)
        if "cyl" in kind_raw or "cap" in kind_raw or "sphere" in kind_raw:
            r = float(c.get("radius", 0.42))
            h = float(c.get("height", 1.8))
            y_min, y_max = cy - h * 0.5, cy + h * 0.5
            if not c.get("is_npc", False) and (y_max <= 0.18 or y_min >= 2.05):
                continue
            obstacles.append({
                "name": name,
                "kind": "cyl",
                "cx": cx,
                "cy": cy,
                "cz": cz,
                "r": r,
                "is_npc": bool(c.get("is_npc", False)),
            })
        elif "box" in kind_raw:
            size = c.get("size", c.get("extents", [1.0, 1.0, 1.0]))
            if "half_extents" in c:
                he = c["half_extents"]
                size = [he[0] * 2.0, he[1] * 2.0, he[2] * 2.0]
            sx, sy, sz = float(size[0]), float(size[1]), float(size[2])
            y_min, y_max = cy - sy * 0.5, cy + sy * 0.5
            # Skip wide horizontal floor decks & low walkable boardwalks
            if sx > 10.0 and sz > 10.0 and y_max <= 0.85:
                continue
            if sy <= 0.32 and min(sx, sz) >= 1.8 and y_max <= 0.45:
                continue
            if y_max <= 0.22 or y_min >= 2.05:
                continue
            yaw_deg = float(c.get("yaw_deg", c.get("rotation_y_deg", 0.0)))
            if "rotation_degrees" in c and isinstance(c["rotation_degrees"], (list, tuple)):
                yaw_deg = float(c["rotation_degrees"][1])
            elif "basis" in c and isinstance(c["basis"], list) and len(c["basis"]) == 3:
                b = c["basis"]
                # In Godot Y-up basis columns [x_axis, y_axis, z_axis], local +Z is (z_x, z_y, z_z)
                zx = float(b[0][2]) if isinstance(b[0], list) else 0.0
                zz = float(b[2][2]) if isinstance(b[2], list) else 1.0
                yaw_deg = math.degrees(math.atan2(zx, zz))
            obstacles.append({
                "name": name,
                "kind": "box",
                "cx": cx,
                "cy": cy,
                "cz": cz,
                "sx": sx,
                "sy": sy,
                "sz": sz,
                "yaw": yaw_deg,
                "is_npc": False,
            })
    return obstacles


def rasterize_obstacles(
    obstacles: list[dict[str, Any]], gx: np.ndarray, gz: np.ndarray
) -> np.ndarray:
    occ = np.zeros(gx.shape, dtype=bool)
    for o in obstacles:
        if o["kind"] == "cyl":
            occ |= ((gx - o["cx"]) ** 2 + (gz - o["cz"]) ** 2) <= (o["r"] ** 2)
        else:
            th = math.radians(o["yaw"])
            dx = gx - o["cx"]
            dz = gz - o["cz"]
            c, s = math.cos(th), math.sin(th)
            lx = dx * c - dz * s
            lz = dx * s + dz * c
            occ |= (np.abs(lx) <= o["sx"] * 0.5) & (np.abs(lz) <= o["sz"] * 0.5)
    return occ


def _box_verts(cx: float, cz: float, sx: float, sz: float, yaw_deg: float) -> np.ndarray:
    th = math.radians(yaw_deg)
    c, s = math.cos(th), math.sin(th)
    hx, hz = sx * 0.5, sz * 0.5
    pts = []
    for lx, lz in ((-hx, -hz), (hx, -hz), (hx, hz), (-hx, hz)):
        pts.append((cx + lx * c + lz * s, cz - lx * s + lz * c))
    return np.asarray(pts, dtype=np.float64)


def _seg_pt_dist(a: np.ndarray, b: np.ndarray, p: np.ndarray) -> tuple[float, np.ndarray]:
    ab = b - a
    l2 = float(np.dot(ab, ab))
    if l2 < 1e-12:
        return float(np.linalg.norm(p - a)), a
    t = float(np.clip(np.dot(p - a, ab) / l2, 0.0, 1.0))
    proj = a + t * ab
    return float(np.linalg.norm(p - proj)), proj


def _poly_pt_dist(poly: np.ndarray, p: np.ndarray) -> tuple[float, np.ndarray]:
    n = len(poly)
    inside = True
    sign = True
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        cross = (b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0])
        if i == 0:
            sign = cross >= 0.0
        elif (cross >= 0.0) != sign:
            inside = False
            break
    if inside:
        return 0.0, p
    best_d = 1e9
    best_q = poly[0]
    for i in range(n):
        d, q = _seg_pt_dist(poly[i], poly[(i + 1) % n], p)
        if d < best_d:
            best_d, best_q = d, q
    return best_d, best_q


def obstacle_pair_gap(a: dict[str, Any], b: dict[str, Any]) -> tuple[float, float, float, tuple[float, float]]:
    """Return (gap_m, mid_x, mid_z, normal_ab_unit)."""
    if a["kind"] == "cyl" and b["kind"] == "cyl":
        dx = b["cx"] - a["cx"]
        dz = b["cz"] - a["cz"]
        dist = math.hypot(dx, dz)
        gap = max(0.0, dist - a["r"] - b["r"])
        ux, uz = (dx / dist, dz / dist) if dist > 1e-6 else (1.0, 0.0)
        p1 = (a["cx"] + ux * a["r"], a["cz"] + uz * a["r"])
        p2 = (b["cx"] - ux * b["r"], b["cz"] - uz * b["r"])
        return gap, 0.5 * (p1[0] + p2[0]), 0.5 * (p1[1] + p2[1]), (ux, uz)
    if a["kind"] == "cyl" and b["kind"] == "box":
        poly = _box_verts(b["cx"], b["cz"], b["sx"], b["sz"], b["yaw"])
        ca = np.array([a["cx"], a["cz"]], dtype=np.float64)
        d, q = _poly_pt_dist(poly, ca)
        gap = max(0.0, d - a["r"])
        dv = q - ca
        nrm = float(np.linalg.norm(dv))
        ux, uz = (float(dv[0] / nrm), float(dv[1] / nrm)) if nrm > 1e-6 else (1.0, 0.0)
        p1 = ca + np.array([ux, uz]) * a["r"]
        return gap, float(0.5 * (p1[0] + q[0])), float(0.5 * (p1[1] + q[1])), (ux, uz)
    if a["kind"] == "box" and b["kind"] == "cyl":
        g, mx, mz, (ux, uz) = obstacle_pair_gap(b, a)
        return g, mx, mz, (-ux, -uz)

    pa = _box_verts(a["cx"], a["cz"], a["sx"], a["sz"], a["yaw"])
    pb = _box_verts(b["cx"], b["cz"], b["sx"], b["sz"], b["yaw"])
    best_d = 1e9
    best_p = pa[0]
    best_q = pb[0]
    for poly1, poly2, flip in ((pa, pb, False), (pb, pa, True)):
        for i in range(len(poly1)):
            e0, e1 = poly1[i], poly1[(i + 1) % len(poly1)]
            for t in (0.0, 0.25, 0.5, 0.75):
                p = e0 * (1.0 - t) + e1 * t
                d, q = _poly_pt_dist(poly2, p)
                if d < best_d:
                    best_d = d
                    best_p, best_q = (q, p) if flip else (p, q)
    dv = best_q - best_p
    nrm = float(np.linalg.norm(dv))
    ux, uz = (float(dv[0] / nrm), float(dv[1] / nrm)) if nrm > 1e-6 else (1.0, 0.0)
    return float(best_d), float(0.5 * (best_p[0] + best_q[0])), float(0.5 * (best_p[1] + best_q[1])), (ux, uz)


def widest_corridor_shortest_path(
    clearance: np.ndarray,
    xs: np.ndarray,
    zs: np.ndarray,
    res: float,
    start_xz: tuple[float, float],
    end_xz: tuple[float, float],
) -> dict[str, Any]:
    """Find max-bottleneck-clearance path, breaking ties by shortest Euclidean length."""
    h, w = clearance.shape

    def to_rc(pt: tuple[float, float]) -> tuple[int, int]:
        c = int(np.clip(round((pt[0] - xs[0]) / res), 0, w - 1))
        r = int(np.clip(round((pt[1] - zs[0]) / res), 0, h - 1))
        if clearance[r, c] < 0.15:
            # Snap to nearest open point within 1.5m (handles points right next to NPC or wall)
            rad = int(round(1.5 / res))
            r0, r1 = max(0, r - rad), min(h, r + rad + 1)
            c0, c1 = max(0, c - rad), min(w, c + rad + 1)
            sub = clearance[r0:r1, c0:c1]
            if sub.max() > 0.15:
                yy, xx = np.mgrid[r0:r1, c0:c1]
                dist2 = (yy - r) ** 2 + (xx - c) ** 2
                valid = sub >= 0.85
                if not valid.any():
                    valid = sub >= 0.25
                if valid.any():
                    cand_d = np.where(valid, dist2, 1e12)
                    br, bc = np.unravel_index(int(np.argmin(cand_d)), cand_d.shape)
                    return int(r0 + br), int(c0 + bc)
        return r, c

    r0, c0 = to_rc(start_xz)
    r1, c1 = to_rc(end_xz)

    # Pass 1: Maximin Dijkstra (negated bottleneck clearance -> exact widest possible passage T_max)
    best_cap = np.zeros((h, w), dtype=np.float64)
    start_cap = float(clearance[r0, c0])
    best_cap[r0, c0] = start_cap
    pq: list[tuple[float, int, int]] = [(-start_cap, r0, c0)]
    nbrs = ((-1, 0, 1.0), (1, 0, 1.0), (0, -1, 1.0), (0, 1, 1.0),
            (-1, -1, 1.41421356), (-1, 1, 1.41421356), (1, -1, 1.41421356), (1, 1, 1.41421356))
    t_max = 0.0
    while pq:
        neg_c, r, c = heapq.heappop(pq)
        cap = -neg_c
        if cap < best_cap[r, c] - 1e-9:
            continue
        if (r, c) == (r1, c1):
            t_max = cap
            break
        for dr, dc, _step in nbrs:
            nr, nc = r + dr, c + dc
            if 0 <= nr < h and 0 <= nc < w:
                ncap = min(cap, float(clearance[nr, nc]))
                if ncap > best_cap[nr, nc] + 1e-9:
                    best_cap[nr, nc] = ncap
                    heapq.heappush(pq, (-ncap, nr, nc))

    if t_max <= 1e-4:
        return {
            "start_xz": [round(start_xz[0], 3), round(start_xz[1], 3)],
            "end_xz": [round(end_xz[0], 3), round(end_xz[1], 3)],
            "reachable": False,
            "min_clearance_m": 0.0,
            "bottleneck_xz": [round(start_xz[0], 3), round(start_xz[1], 3)],
            "path_length_m": None,
            "path_xz": [],
        }

    # Pass 2: Shortest A* path constrained to cells with clearance >= min(t_max, 1.20) or exact t_max
    # Use exact t_max when t_max < 0.90 so we measure the true tightest bottleneck; if t_max >= 0.90,
    # keep >= max(0.85, min(t_max - 1e-4, 1.15)) so paths take natural direct routes instead of hugging far edges!
    thresh = (t_max - 1e-4) if t_max < 0.90 else max(0.85, min(t_max - 1e-4, 1.10))
    passable = clearance >= thresh
    g_cost = np.full((h, w), 1e12, dtype=np.float64)
    g_cost[r0, c0] = 0.0
    parent: dict[tuple[int, int], tuple[int, int]] = {}
    astar: list[tuple[float, float, int, int]] = [(math.hypot(r1 - r0, c1 - c0), 0.0, r0, c0)]
    found = False
    while astar:
        _f, g, r, c = heapq.heappop(astar)
        if (r, c) == (r1, c1):
            found = True
            break
        if g > g_cost[r, c] + 1e-9:
            continue
        for dr, dc, step in nbrs:
            nr, nc = r + dr, c + dc
            if 0 <= nr < h and 0 <= nc < w and passable[nr, nc]:
                ng = g + step
                if ng < g_cost[nr, nc] - 1e-9:
                    g_cost[nr, nc] = ng
                    parent[(nr, nc)] = (r, c)
                    heapq.heappush(astar, (ng + math.hypot(r1 - nr, c1 - nc), ng, nr, nc))

    if not found:
        return {
            "start_xz": [round(start_xz[0], 3), round(start_xz[1], 3)],
            "end_xz": [round(end_xz[0], 3), round(end_xz[1], 3)],
            "reachable": False,
            "min_clearance_m": round(t_max, 4),
            "bottleneck_xz": [round(float(xs[c0]), 3), round(float(zs[r0]), 3)],
            "path_length_m": None,
            "path_xz": [],
        }

    path_rc: list[tuple[int, int]] = []
    cur = (r1, c1)
    while cur != (r0, c0):
        path_rc.append(cur)
        cur = parent[cur]
    path_rc.append((r0, c0))
    path_rc.reverse()

    cl_vals = [float(clearance[r, c]) for r, c in path_rc]
    bi = int(np.argmin(cl_vals))
    br, bc = path_rc[bi]
    step_stride = max(1, len(path_rc) // 48)
    sampled_xz = [[round(float(xs[c]), 3), round(float(zs[r]), 3)] for r, c in path_rc[::step_stride]]
    if sampled_xz[-1] != [round(float(xs[c1]), 3), round(float(zs[r1]), 3)]:
        sampled_xz.append([round(float(xs[c1]), 3), round(float(zs[r1]), 3)])

    return {
        "start_xz": [round(float(xs[c0]), 3), round(float(zs[r0]), 3)],
        "end_xz": [round(float(xs[c1]), 3), round(float(zs[r1]), 3)],
        "reachable": True,
        "min_clearance_m": round(float(cl_vals[bi]), 4),
        "bottleneck_xz": [round(float(xs[bc]), 3), round(float(zs[br]), 3)],
        "path_length_m": round(float(g_cost[r1, c1] * res), 3),
        "path_xz": sampled_xz,
    }


def _cam_zone_bounds(cam: dict[str, Any], world_bounds: tuple[float, float, float, float]) -> tuple[float, float, float, float]:
    """Return [xmin, xmax, zmin, zmax] for a camera's walkable coverage area."""
    if "zone_aabb" in cam:
        za = cam["zone_aabb"]
        if isinstance(za, dict):
            mn = za.get("min", [world_bounds[0], 0.0, world_bounds[2]])
            mx = za.get("max", [world_bounds[1], 0.0, world_bounds[3]])
            return float(mn[0]), float(mx[0]), float(mn[2]), float(mx[2])
        if isinstance(za, (list, tuple)) and len(za) == 4:
            return float(za[0]), float(za[1]), float(za[2]), float(za[3])
    if "walkable_bounds" in cam:
        wb = cam["walkable_bounds"]
        return float(wb[0]), float(wb[1]), float(wb[2]), float(wb[3])
    return world_bounds


def _default_routes_for_camera(
    cam: dict[str, Any],
    zbox: tuple[float, float, float, float],
    npcs: list[dict[str, Any]],
    clearance: np.ndarray,
    xs: np.ndarray,
    zs: np.ndarray,
    res: float,
) -> list[dict[str, Any]]:
    """Use explicit routes if provided in JSON; otherwise synthesize portal/center/NPC routes inside zone."""
    if cam.get("routes"):
        out = []
        for rt in cam["routes"]:
            s = rt.get("start", rt.get("from"))
            e = rt.get("end", rt.get("to"))
            out.append({
                "label": str(rt.get("label", rt.get("name", "route"))),
                "start": (float(s[0]), float(s[-1])),
                "end": (float(e[0]), float(e[-1])),
            })
        return out

    x0, x1, z0, z1 = zbox
    # Find open anchor near center of zone
    cx, cz = 0.5 * (x0 + x1), 0.5 * (z0 + z1)
    gx, gz = np.meshgrid(xs, zs)
    in_zone = (gx >= x0) & (gx <= x1) & (gz >= z0) & (gz <= z1) & (clearance >= 0.85)
    if not in_zone.any():
        in_zone = (gx >= x0) & (gx <= x1) & (gz >= z0) & (gz <= z1) & (clearance > 0.1)

    anchors: list[tuple[str, tuple[float, float]]] = []
    for kpt in cam.get("key_points", []):
        pt = kpt.get("pos", kpt.get("xz", [cx, cz]))
        anchors.append((str(kpt.get("name", "keypoint")), (float(pt[0]), float(pt[-1]))))

    if not anchors and in_zone.any():
        # Pick up to 3 well-separated open points across zone (west/east/north/south edges + center)
        dist_center = (gx - cx) ** 2 + (gz - cz) ** 2
        idx_c = np.argmin(np.where(in_zone, dist_center, 1e12))
        rc = np.unravel_index(int(idx_c), gx.shape)
        center_pt = (float(xs[rc[1]]), float(zs[rc[0]]))
        anchors.append(("zone_center", center_pt))

        for label, edge_score in [
            ("west_entry", gx),
            ("east_entry", -gx),
            ("north_entry", gz),
            ("south_entry", -gz),
        ]:
            # Only pick edge anchor if zone has good open pixels near that edge
            sub = np.where(in_zone, edge_score, 1e12)
            idx_e = int(np.argmin(sub))
            re, ce = np.unravel_index(idx_e, gx.shape)
            pt = (float(xs[ce]), float(zs[re]))
            if math.hypot(pt[0] - center_pt[0], pt[1] - center_pt[1]) >= 2.2:
                anchors.append((label, pt))

    # Add NPC approach points inside zone
    for npc in npcs:
        np_pos = npc.get("pos", npc.get("center", [0.0, 0.0, 0.0]))
        nx, nz = float(np_pos[0]), float(np_pos[-1])
        if x0 - 1.0 <= nx <= x1 + 1.0 and z0 - 1.0 <= nz <= z1 + 1.0:
            # Find nearest clear spot ~1.0m from NPC center
            ring = (gx - nx) ** 2 + (gz - nz) ** 2
            cand = in_zone & (ring >= 0.75 ** 2) & (ring <= 1.8 ** 2)
            if cand.any():
                idx_n = int(np.argmin(np.where(cand, ring, 1e12)))
                rn, cn = np.unravel_index(idx_n, gx.shape)
                anchors.append((f"npc_{npc.get('id', 'npc')}", (float(xs[cn]), float(zs[rn]))))

    routes = []
    if len(anchors) >= 2:
        hub_name, hub_pt = anchors[0]
        for aname, apt in anchors[1:]:
            routes.append({"label": f"{hub_name} -> {aname}", "start": hub_pt, "end": apt})
    return routes


def scan_pinch_gaps(
    obstacles: list[dict[str, Any]],
    zbox: tuple[float, float, float, float],
    clearance: np.ndarray,
    xs: np.ndarray,
    zs: np.ndarray,
    res: float,
    threshold_m: float = 0.85,
) -> list[dict[str, Any]]:
    """Find obstacle pairs forming narrow walkable-looking pinch traps (< 0.85m) inside camera zone."""
    x0, x1, z0, z1 = zbox
    h, w = clearance.shape
    pinches: list[dict[str, Any]] = []
    for i in range(len(obstacles)):
        for j in range(i + 1, len(obstacles)):
            oa, ob = obstacles[i], obstacles[j]
            # Ignore NPC-to-prop gap (dynamic/companion proximity) unless blocking; wait: include NPC vs prop too if pinch?
            # Ignore tiny <0.08m intentional architectural contact/joints
            gap, mx, mz, (ux, uz) = obstacle_pair_gap(oa, ob)
            if not (0.08 <= gap < threshold_m):
                continue
            if not (x0 <= mx <= x1 and z0 <= mz <= z1):
                continue
            # Check perpendicular sides (+perp, -perp at +-1.1m) to distinguish genuine corridor pinch
            # between two open walkable regions vs dead-end outer perimeter seam behind buildings!
            px, pz = -uz, ux
            side_ok = []
            for sign in (-1.0, 1.0):
                sx = mx + sign * 1.15 * px
                sz = mz + sign * 1.15 * pz
                ci = int(np.clip(round((sx - xs[0]) / res), 0, w - 1))
                ri = int(np.clip(round((sz - zs[0]) / res), 0, h - 1))
                side_ok.append(float(clearance[ri, ci]) >= threshold_m)
            is_npc_pair = bool(oa.get("is_npc") or ob.get("is_npc"))
            is_navigable_trap = all(side_ok) and (not is_npc_pair)
            pinches.append({
                "obs_a": oa["name"],
                "obs_b": ob["name"],
                "gap_m": round(gap, 4),
                "midpoint_xz": [round(mx, 3), round(mz, 3)],
                "is_npc_pair": is_npc_pair,
                "navigable_pinch_trap": bool(is_navigable_trap),
            })
    pinches.sort(key=lambda p: p["gap_m"])
    return pinches


# ---------------------------------------------------------------------------
# Check B — Per-Camera Lighting Direction Estimation (Normal + Occluder + BG + Clay)
# ---------------------------------------------------------------------------
_FIB_DIRS_CACHE: np.ndarray | None = None


def _get_upper_hemisphere_dirs(n_samples: int = 4000, min_world_y: float = 0.28) -> np.ndarray:
    global _FIB_DIRS_CACHE
    if _FIB_DIRS_CACHE is None:
        idx = np.arange(0, n_samples, dtype=np.float64) + 0.5
        phi = np.arccos(1.0 - 2.0 * idx / n_samples)
        theta = np.pi * (1.0 + 5.0 ** 0.5) * idx
        d = np.column_stack([np.sin(phi) * np.cos(theta), np.cos(phi), np.sin(phi) * np.sin(theta)])
        _FIB_DIRS_CACHE = d[d[:, 1] >= min_world_y]
    return _FIB_DIRS_CACHE


def estimate_light_direction(
    occ_rgb: np.ndarray,
    nrm_cam: np.ndarray,
    img_rgb: np.ndarray,
    cb: np.ndarray,
    cam_pos: np.ndarray,
    fov_deg: float,
    isolated_casters: list[tuple[float, float, float, float, float]] | None = None,
) -> dict[str, Any]:
    """Recover dominant light direction L_est in camera & world space from surface shading + shadows."""
    h, w = img_rgb.shape[:2]
    luma = 0.2126 * img_rgb[:, :, 0] + 0.7152 * img_rgb[:, :, 1] + 0.0722 * img_rgb[:, :, 2]
    rgb_sum = np.maximum(img_rgb.sum(axis=2, keepdims=True), 0.05)
    chroma = img_rgb / rgb_sum
    c_bin = (
        np.clip((chroma[:, :, 0] * 12.0).astype(np.int32), 0, 11) * 12
        + np.clip((chroma[:, :, 1] * 12.0).astype(np.int32), 0, 11)
    )

    nrm_world = nrm_cam @ cb.T
    grad_n = np.zeros((h, w), dtype=bool)
    grad_n[:, 1:] |= np.linalg.norm(nrm_cam[:, 1:] - nrm_cam[:, :-1], axis=2) > 0.12
    grad_n[1:, :] |= np.linalg.norm(nrm_cam[1:, :] - nrm_cam[:-1, :], axis=2) > 0.12

    occ_code = (
        (occ_rgb[:, :, 0].astype(np.int32) << 16)
        | (occ_rgb[:, :, 1].astype(np.int32) << 8)
        | occ_rgb[:, :, 2].astype(np.int32)
    )
    flat_mask = (occ_rgb.sum(axis=2) > 15) & (nrm_world[:, :, 1] > 0.94)
    ground_code = None
    if flat_mask.any():
        fcodes, fcnts = np.unique(occ_code[flat_mask], return_counts=True)
        ground_code = int(fcodes[int(np.argmax(fcnts))])

    non_sky = (
        (occ_rgb.sum(axis=2) > 15)
        & (~grad_n)
        & (np.linalg.norm(nrm_cam, axis=2) > 0.85)
        & (luma > 0.22)
        & (nrm_world[:, :, 1] > -0.15)
        & (occ_code != ground_code)
    )

    nq = np.round(nrm_cam * 6.0).astype(np.int32) + 8
    n_key = nq[:, :, 0] * 256 + nq[:, :, 1] * 16 + nq[:, :, 2]

    clusters: list[tuple[np.ndarray, np.ndarray, np.ndarray]] = []
    codes, counts = np.unique(occ_code[non_sky], return_counts=True)
    for code, cnt in zip(codes, counts):
        if int(cnt) < 900:
            continue
        m_obj = (occ_code == code) & non_sky
        cb_vals, cb_cnts = np.unique(c_bin[m_obj], return_counts=True)
        for cbv, ccnt in zip(cb_vals, cb_cnts):
            if int(ccnt) < 450:
                continue
            m = m_obj & (c_bin == cbv)
            keys = n_key[m]
            ukeys, inv, kcnts = np.unique(keys, return_inverse=True, return_counts=True)
            bin_N, bin_Y, bin_W = [], [], []
            N_m, Y_m = nrm_cam[m], luma[m]
            for bi in range(len(ukeys)):
                if int(kcnts[bi]) < 18:
                    continue
                bm = inv == bi
                n_mean = N_m[bm].mean(axis=0)
                n_mean /= max(float(np.linalg.norm(n_mean)), 1e-6)
                bin_N.append(n_mean)
                bin_Y.append(float(np.percentile(Y_m[bm], 65)))
                bin_W.append(math.sqrt(float(kcnts[bi])))
            if len(bin_N) >= 2:
                bN = np.asarray(bin_N, dtype=np.float64)
                if float(bN.std(axis=0).sum()) >= 0.12:
                    bW = np.asarray(bin_W, dtype=np.float64)
                    w_tot = float(bW.sum())
                    if w_tot > 80.0:
                        bW = bW * (80.0 / w_tot)
                    clusters.append((bN, np.asarray(bin_Y, dtype=np.float64), bW))

    dirs_world = _get_upper_hemisphere_dirs()
    dirs_cam = (cb.T @ dirs_world.T).T

    if clusters:
        cl_losses = []
        for bN, bY, bW in clusters:
            X = np.clip(dirs_cam @ bN.T, -0.2, 1.0)
            wsum = float(bW.sum())
            xm = (X * bW[None, :]).sum(axis=1, keepdims=True) / wsum
            ym = float((bY * bW).sum() / wsum)
            dx = X - xm
            dy = bY - ym
            denom = np.maximum((dx * dx * bW[None, :]).sum(axis=1), 1e-9)
            b = np.maximum(0.0, (dx * (dy * bW)[None, :]).sum(axis=1) / denom)
            res = dy[None, :] - b[:, None] * dx
            cl_losses.append((res * res * bW[None, :]).sum(axis=1))
        cl_mat = np.asarray(cl_losses, dtype=np.float64)
        cw = np.ones(len(clusters), dtype=np.float64)
        for _ in range(3):
            total = (cl_mat * cw[:, None]).sum(axis=0)
            best = int(np.argmin(total))
            excess = cl_mat[:, best] - cl_mat.min(axis=1)
            scale = max(float(np.median(excess)), 1e-4)
            cw = np.where(excess <= 2.0 * scale, 1.0, (2.0 * scale) / np.maximum(excess, 1e-9))
        shading_loss = (cl_mat * cw[:, None]).sum(axis=0)
        s_min, s_med = float(shading_loss.min()), float(np.median(shading_loss))
        shading_norm = (shading_loss - s_min) / max(s_med - s_min, 1e-6)
    else:
        shading_norm = np.zeros(len(dirs_world), dtype=np.float64)

    # Optional confidence-gated ground cast-shadow azimuth cue from isolated vertical obstacles
    shadow_xz: np.ndarray | None = None
    shadow_conf = 0.0
    if isolated_casters and ground_code is not None:
        is_ground = (occ_code == ground_code) & (nrm_world[:, :, 1] > 0.92)
        if int(is_ground.sum()) > 5000:
            lit_ref = float(np.percentile(luma[is_ground], 72))
            smap = np.where(
                is_ground & (luma < lit_ref * 0.87),
                np.clip((lit_ref - luma) / max(lit_ref, 0.1), 0.0, 1.0),
                0.0,
            )
            thetas = np.linspace(0.0, 2.0 * np.pi, 72, endpoint=False)
            az_votes = np.zeros(72, dtype=np.float64)
            used = 0
            for cx, cy, cz, r0, r1 in isolated_casters:
                rs = np.linspace(r0, r1, 10)
                pts = np.array(
                    [[cx + rr * math.cos(th), cy, cz + rr * math.sin(th)] for th in thetas for rr in rs],
                    dtype=np.float64,
                )
                u, v, val = project_points(pts, cam_pos, cb, fov_deg, w, h)
                ui = np.clip(np.round(u).astype(int), 0, w - 1)
                vi = np.clip(np.round(v).astype(int), 0, h - 1)
                g_ok = val & is_ground[vi, ui]
                if int(g_ok.sum()) < 70:
                    continue
                sc = np.where(g_ok, smap[vi, ui], 0.0).reshape(72, 10)
                cnt = g_ok.reshape(72, 10).sum(axis=1)
                ok_ang = cnt >= 4
                if int(ok_ang.sum()) < 14:
                    continue
                ray_mean = np.where(ok_ang, sc.sum(axis=1) / np.maximum(cnt, 1), 0.0)
                sunlit_frac = float((ray_mean[ok_ang] < 0.04).mean())
                sharpness = float(ray_mean.max() / max(float(np.percentile(ray_mean[ok_ang], 70)), 1e-4))
                if sunlit_frac >= 0.35 and sharpness > 2.0:
                    az_votes += ray_mean / max(float(ray_mean.max()), 1e-4)
                    used += 1
            if used > 0 and float(az_votes.max()) > 0.0:
                peak_th = float(thetas[int(np.argmax(az_votes))])
                shadow_xz = np.array([-math.cos(peak_th), -math.sin(peak_th)], dtype=np.float64)
                shadow_conf = float(min(1.0, used / 2.0))

    total_loss = shading_norm.copy()
    if shadow_xz is not None and shadow_conf > 0.30:
        d_xz = dirs_world[:, [0, 2]]
        d_xz_unit = d_xz / np.maximum(np.linalg.norm(d_xz, axis=1, keepdims=True), 1e-6)
        az_align_err = 0.5 * (1.0 - (d_xz_unit @ shadow_xz))
        total_loss += 0.9 * shadow_conf * az_align_err

    best_idx = int(np.argmin(total_loss))
    l_cam = dirs_cam[best_idx]
    l_cam /= max(float(np.linalg.norm(l_cam)), 1e-9)
    l_world = dirs_world[best_idx]
    l_world /= max(float(np.linalg.norm(l_world)), 1e-9)
    return {
        "L_cam": [round(float(x), 4) for x in l_cam],
        "L_world": [round(float(x), 4) for x in l_world],
        "cluster_count": len(clusters),
        "shadow_azimuth_xz": [round(float(x), 4) for x in shadow_xz] if shadow_xz is not None else None,
        "shadow_conf": round(shadow_conf, 3),
    }


def find_bg_file(short_name: str, cam_id: str, bg_dirs: list[Path]) -> Path | None:
    for d in bg_dirs:
        if not d.exists():
            continue
        for fname in (f"{short_name}_bg.png", f"{cam_id}_bg.png"):
            cand = d / fname
            if cand.exists():
                return cand
    return None


def find_isolated_casters(obstacles: list[dict[str, Any]]) -> list[tuple[float, float, float, float, float]]:
    """Select small/medium isolated vertical casters (> 2.5m from large building walls)."""
    large_boxes = [o for o in obstacles if o["kind"] == "box" and max(o["sx"], o["sz"]) >= 3.0]
    casters = []
    for o in obstacles:
        if o["is_npc"]:
            continue
        if o["kind"] == "cyl" and 0.15 <= o["r"] <= 2.1:
            cx, cy, cz, r = o["cx"], max(0.0, o["cy"] - 1.2), o["cz"], o["r"]
            if "fountain" in o["name"].lower():
                cy = 0.0
            near_wall = any(
                math.hypot(cx - b["cx"], cz - b["cz"]) < (max(b["sx"], b["sz"]) * 0.5 + r + 2.0)
                for b in large_boxes
            )
            if not near_wall:
                casters.append((cx, cy, cz, r + 0.25, r + 2.6))
    return casters


# ---------------------------------------------------------------------------
# Visualization Collage Builder (Matplotlib Agg)
# ---------------------------------------------------------------------------
def build_audit_collage(
    cam_reports: list[dict[str, Any]],
    clearance_grid: np.ndarray,
    xs: np.ndarray,
    zs: np.ndarray,
    obstacles: list[dict[str, Any]],
    passes_dir: Path,
    bg_dirs: list[Path],
    out_png: Path,
    threshold_m: float,
    angle_threshold_deg: float,
) -> None:
    n_cams = len(cam_reports)
    fig, axes = plt.subplots(n_cams, 3, figsize=(18, 3.6 * n_cams), dpi=130)
    if n_cams == 1:
        axes = np.expand_dims(axes, axis=0)
    fig.patch.set_facecolor("#121318")

    for r_idx, rep in enumerate(cam_reports):
        cid = rep["id"]
        short = rep["short"]
        ca = rep["check_a_clearance"]
        cb_res = rep["check_b_lighting"]
        x0, x1, z0, z1 = ca["zone_bounds_xz"]

        # --- Col 0: Walkable Clearance Heatmap (0.05m grid) ---
        ax0 = axes[r_idx, 0]
        ax0.set_facecolor("#1B1D24")
        # Crop grid cleanly around zone (+1.2m margin)
        pad = 1.2
        c0 = max(0, int(np.searchsorted(xs, x0 - pad)))
        c1 = min(len(xs), int(np.searchsorted(xs, x1 + pad)))
        r0 = max(0, int(np.searchsorted(zs, z0 - pad)))
        r1 = min(len(zs), int(np.searchsorted(zs, z1 + pad)))
        sub_cl = clearance_grid[r0:r1, c0:c1]

        # Color-mapped RGB image: obstacle=dark charcoal, <0.85=red/orange, 0.85..1.5=amber-lime, >=1.5=teal-green
        rgb = np.zeros((*sub_cl.shape, 3), dtype=np.float32)
        obs_m = sub_cl <= 0.01
        bad_m = (~obs_m) & (sub_cl < threshold_m)
        tight_m = (sub_cl >= threshold_m) & (sub_cl < 1.50)
        wide_m = sub_cl >= 1.50
        rgb[obs_m] = [0.16, 0.17, 0.21]
        rgb[bad_m] = [0.88, 0.22, 0.22]
        t_val = np.clip((sub_cl[tight_m] - threshold_m) / (1.50 - threshold_m), 0.0, 1.0)
        rgb[tight_m] = np.column_stack([0.92 - 0.55 * t_val, 0.65 + 0.20 * t_val, 0.20 + 0.25 * t_val])
        w_val = np.clip((sub_cl[wide_m] - 1.50) / 3.0, 0.0, 1.0)
        rgb[wide_m] = np.column_stack([0.22 - 0.10 * w_val, 0.72 + 0.14 * w_val, 0.56 + 0.24 * w_val])

        ax0.imshow(
            rgb,
            origin="upper",
            extent=[xs[c0], xs[c1 - 1], zs[r1 - 1], zs[r0]],
            aspect="equal",
        )
        # Zone box
        rect = mpatches.Rectangle((x0, z0), x1 - x0, z1 - z0, fill=False, edgecolor="#7EE8E5", lw=1.4, ls="--")
        ax0.add_patch(rect)
        # Draw widest routes
        for rt in ca["routes"]:
            pts = rt.get("path_xz", [])
            if pts:
                px = [p[0] for p in pts]
                pz = [p[1] for p in pts]
                col = "#00F5FF" if rt["min_clearance_m"] >= threshold_m else "#FF4466"
                ax0.plot(px, pz, color=col, lw=1.8, alpha=0.9)
            if rt["min_clearance_m"] < threshold_m and rt.get("bottleneck_xz"):
                bx, bz = rt["bottleneck_xz"]
                ax0.scatter([bx], [bz], color="#FF1133", s=70, marker="x", zorder=6)
                ax0.text(bx, bz - 0.35, f"{rt['min_clearance_m']:.2f}m", color="#FFE0E0", fontsize=7, ha="center")
        for pg in ca.get("pinch_gaps", []):
            if pg.get("navigable_pinch_trap"):
                mx, mz = pg["midpoint_xz"]
                ax0.scatter([mx], [mz], color="#FFD166", s=55, marker="^", zorder=6)
                ax0.text(mx, mz - 0.35, f"pinch {pg['gap_m']:.2f}m", color="#FFE89E", fontsize=7, ha="center")

        status_a = "PASS" if ca["passed"] else "FAIL"
        col_a = "#5CE68A" if ca["passed"] else "#FF6B6B"
        ax0.set_title(
            f"{cid} | Check A Clearance [{status_a}] min={ca['min_route_clearance_m']:.2f}m",
            color=col_a,
            fontsize=10,
            fontweight="bold",
        )
        ax0.set_xlabel("World X (m)", color="#B8C0CC", fontsize=8)
        ax0.set_ylabel("World Z (m)", color="#B8C0CC", fontsize=8)
        ax0.tick_params(colors="#9AA3B2", labelsize=7)

        # --- Col 1: Painted BG + Camera-Space Light Vectors ---
        ax1 = axes[r_idx, 1]
        bg_path = find_bg_file(short, cid, bg_dirs)
        if bg_path and bg_path.exists():
            bg_thumb = Image.open(bg_path).convert("RGB").resize((640, 360), Image.Resampling.BOX)
            ax1.imshow(np.asarray(bg_thumb))
        else:
            clay_path = passes_dir / f"{short}_clay.png"
            if clay_path.exists():
                ax1.imshow(np.asarray(Image.open(clay_path).convert("RGB").resize((640, 360), Image.Resampling.BOX)))
            else:
                ax1.set_facecolor("#22242C")

        # Draw light source compass in upper-right corner of BG thumbnail (screen-plane X, Y)
        cx_box, cy_box = 540.0, 82.0
        rad = 54.0
        circ = mpatches.Circle((cx_box, cy_box), rad, facecolor=(0.06, 0.07, 0.10, 0.84), edgecolor="#E5AE3C", lw=1.2)
        ax1.add_patch(circ)
        ax1.text(
            cx_box,
            cy_box + rad + 15,
            "Cam-Space L (to Sun)",
            color="#F3E9D2",
            fontsize=7,
            ha="center",
            bbox=dict(facecolor="#0E1015", alpha=0.85, edgecolor="none", pad=1.5),
        )
        vec_specs = [
            ("Godot", cb_res["L_godot_cam"], "#FFD166", 2.4),
            ("Clay", cb_res["clay_baseline"]["L_clay_cam"] if cb_res.get("clay_baseline") else None, "#4DEEEA", 1.8),
            ("Painted", cb_res["painted"]["L_painted_cam"] if cb_res.get("painted") else None, "#FF5DA2", 2.2),
        ]
        for vname, vec, vcol, lw in vec_specs:
            if vec is None:
                continue
            # Camera +X is right (+u), Camera +Y is up (-v in image coordinates!)
            dx = float(vec[0]) * rad * 0.88
            dy = -float(vec[1]) * rad * 0.88
            ax1.annotate(
                "",
                xy=(cx_box + dx, cy_box + dy),
                xytext=(cx_box, cy_box),
                arrowprops=dict(arrowstyle="-|>", color=vcol, lw=lw, mutation_scale=11),
            )
        ax1.legend(
            handles=[
                mpatches.Patch(color="#FFD166", label="Godot Sun"),
                mpatches.Patch(color="#4DEEEA", label="Clay 3D"),
                mpatches.Patch(color="#FF5DA2", label="Painted BG"),
            ],
            loc="lower right",
            fontsize=7,
            framealpha=0.75,
            facecolor="#161820",
            labelcolor="#F3E9D2",
        )
        ang_err = cb_res.get("angle_err_deg")
        status_b = "PASS" if cb_res["passed"] else ("NO_BG" if ang_err is None else "FAIL")
        col_b = "#5CE68A" if cb_res["passed"] else "#FF6B6B"
        err_txt = f"{ang_err:.1f}°" if ang_err is not None else "N/A"
        ax1.set_title(
            f"{short} | Check B Lighting [{status_b}] err={err_txt} (limit {angle_threshold_deg:.0f}°)",
            color=col_b,
            fontsize=10,
            fontweight="bold",
        )
        ax1.axis("off")

        # --- Col 2: Normal Pass + World XZ Sun Azimuth Polar ---
        ax2 = axes[r_idx, 2]
        norm_path = passes_dir / f"{short}_normal.png"
        if norm_path.exists():
            n_thumb = Image.open(norm_path).convert("RGB").resize((640, 360), Image.Resampling.BOX)
            ax2.imshow(np.asarray(n_thumb))
        else:
            ax2.set_facecolor("#22242C")

        # World XZ top-down sun azimuth inset in lower-left of normal panel
        wx0, wy0, wr = 95.0, 270.0, 56.0
        wcirc = mpatches.Circle((wx0, wy0), wr, facecolor=(0.06, 0.07, 0.10, 0.86), edgecolor="#7EE8E5", lw=1.2)
        ax2.add_patch(wcirc)
        ax2.text(
            wx0,
            wy0 - wr - 12,
            "World XZ Sun Azimuth",
            color="#7EE8E5",
            fontsize=7,
            ha="center",
            bbox=dict(facecolor="#0E1015", alpha=0.85, edgecolor="none", pad=1.5),
        )
        wvecs = [
            (cb_res.get("L_godot_world"), "#FFD166", 2.4),
            (cb_res["clay_baseline"]["L_clay_world"] if cb_res.get("clay_baseline") else None, "#4DEEEA", 1.8),
            (cb_res["painted"]["L_painted_world"] if cb_res.get("painted") else None, "#FF5DA2", 2.2),
        ]
        for wv, wcol, lw in wvecs:
            if wv is None:
                continue
            xz_n = max(math.hypot(float(wv[0]), float(wv[2])), 1e-6)
            dx = (float(wv[0]) / xz_n) * wr * 0.85
            dy = (float(wv[2]) / xz_n) * wr * 0.85  # +Z is toward viewer (down on top-down map)
            ax2.annotate(
                "",
                xy=(wx0 + dx, wy0 + dy),
                xytext=(wx0, wy0),
                arrowprops=dict(arrowstyle="-|>", color=wcol, lw=lw, mutation_scale=11),
            )
        ax2.set_title(
            f"{short} | Normal + World XZ Sun Dir (X-sign ok={cb_res.get('x_sign_match')})",
            color="#D6DFEB",
            fontsize=10,
        )
        ax2.axis("off")

    plt.tight_layout(pad=1.2)
    out_png.parent.mkdir(parents=True, exist_ok=True)
    fig.savefig(out_png, facecolor=fig.get_facecolor())
    plt.close(fig)


# ---------------------------------------------------------------------------
# Unit-Test Fixture for Part 1 (cam_01..03)
# ---------------------------------------------------------------------------
def build_part1_unit_test_inputs() -> dict[str, Any]:
    def local_box(name: str, px: float, pz: float, pyaw: float, lx: float, lz: float, sx: float, sy: float, sz: float) -> dict[str, Any]:
        th = math.radians(pyaw)
        return {
            "name": name,
            "kind": "box",
            "center": [px + lx * math.cos(th) + lz * math.sin(th), sy * 0.5, pz - lx * math.sin(th) + lz * math.cos(th)],
            "size": [sx, sy, sz],
            "yaw_deg": pyaw,
        }

    return {
        "scene": "town_ff9_plaza_part1_unittest",
        "sun_light": {"rotation_degrees": [-42.0, -38.0, 0.0]},
        "world_bounds": [-16.0, 16.0, -17.0, 12.0],
        "cameras": [
            {
                "id": "cam_01_plaza_main",
                "short": "cam_01",
                "pos": [0.0, 6.8, 15.2],
                "target": [0.0, 1.1, 0.2],
                "fov": 38.0,
                "zone_aabb": [-10.0, 6.5, -5.2, 9.5],
                "routes": [
                    {"label": "spawn -> Morris", "start": [0.8, 5.0], "end": [2.4, 2.5]},
                    {"label": "spawn -> east_cam02", "start": [0.8, 5.0], "end": [5.6, 4.75]},
                    {"label": "spawn -> north_cam03", "start": [0.8, 5.0], "end": [0.0, -5.2]},
                ],
            },
            {
                "id": "cam_02_bakery_east",
                "short": "cam_02",
                "pos": [-2.6, 5.6, 13.0],
                "target": [7.2, 1.2, 4.0],
                "fov": 38.0,
                "zone_aabb": [3.5, 13.0, -3.5, 8.8],
                "routes": [
                    {"label": "west_entry -> Mia", "start": [4.5, 4.2], "end": [6.8, 5.4]},
                    {"label": "west_entry -> bakery_front", "start": [4.5, 4.2], "end": [7.2, 4.6]},
                ],
            },
            {
                "id": "cam_03_north_gate",
                "short": "cam_03",
                "pos": [-4.2, 6.4, 2.6],
                "target": [1.2, 1.6, -9.2],
                "fov": 40.0,
                "zone_aabb": [-7.5, 7.5, -15.0, -3.5],
                "routes": [
                    {"label": "plaza_entry -> north_gate_exit", "start": [0.0, -4.5], "end": [0.0, -13.5]},
                ],
            },
        ],
        "static_colliders": [
            {"name": "Balustrade_L", "kind": "box", "center": [-10.6, 1.0, -8.55], "size": [14.2, 1.4, 0.5]},
            {"name": "Balustrade_R", "kind": "box", "center": [10.6, 1.0, -8.55], "size": [14.2, 1.4, 0.5]},
            {"name": "StairCheek_L", "kind": "box", "center": [-3.38, 0.8, -7.45], "size": [0.46, 1.6, 2.45]},
            {"name": "StairCheek_R", "kind": "box", "center": [3.38, 0.8, -7.45], "size": [0.46, 1.6, 2.45]},
            {"name": "GateWall_W", "kind": "box", "center": [-8.6, 2.85, -14.8], "size": [14.0, 4.5, 1.5]},
            {"name": "GateWall_E", "kind": "box", "center": [8.6, 2.85, -14.8], "size": [14.0, 4.5, 1.5]},
            {"name": "Bound_W", "kind": "box", "center": [-15.5, 2.5, -1.0], "size": [1.0, 5.0, 32.0]},
            {"name": "Bound_E", "kind": "box", "center": [15.5, 2.5, -1.0], "size": [1.0, 5.0, 32.0]},
            {"name": "Bound_S", "kind": "box", "center": [0.0, 2.5, 11.2], "size": [32.0, 5.0, 1.0]},
            {"name": "Bound_N", "kind": "box", "center": [0.0, 2.5, -16.8], "size": [6.0, 5.0, 1.0]},
            {"name": "CentralFountain", "kind": "cylinder", "center": [0.0, 1.2, 0.5], "radius": 1.88, "height": 2.4},
            {"name": "SW_OakTree", "kind": "cylinder", "center": [-4.8, 1.3, 4.6], "radius": 0.55, "height": 2.6},
            {"name": "EastBakeryShadeTree", "kind": "cylinder", "center": [5.2, 1.25, 2.0], "radius": 0.42, "height": 2.5},
            {"name": "PlazaBench_East", "kind": "box", "center": [6.35, 0.48, 2.85], "size": [1.50, 0.95, 0.48], "yaw_deg": -32.0},
            {"name": "PlazaBench_NW", "kind": "box", "center": [-4.6, 0.48, -3.2], "size": [1.50, 0.95, 0.48], "yaw_deg": 18.0},
            {"name": "ForegroundLamp_W_Pole", "kind": "cylinder", "center": [-2.8, 1.3, 8.2], "radius": 0.20, "height": 2.6},
            local_box("ForegroundLamp_W_Planter", -2.8, 8.2, 10.0, -1.05, 0.0, 1.65, 1.2, 0.48),
            {"name": "ForegroundLamp_E_Pole", "kind": "cylinder", "center": [3.5, 1.3, 8.0], "radius": 0.20, "height": 2.6},
            local_box("ForegroundLamp_E_Planter", 3.5, 8.0, -12.0, 1.05, 0.0, 1.65, 1.2, 0.48),
            local_box("Building_Inn", -9.5, 2.4, 66.0, 0.0, 0.2, 6.2, 5.0, 5.4),
            local_box("Building_Blacksmith", -11.2, -9.5, 42.0, -0.2, 0.4, 6.2, 4.5, 5.8),
            local_box("Building_Bakery", 11.6, 5.0, -68.0, -0.2, 0.7, 6.6, 4.8, 5.8),
            local_box("Building_MayorManor", 8.0, -13.6, -24.0, 0.0, 0.2, 7.0, 5.2, 5.8),
            {"name": "Building_Windmill", "kind": "cylinder", "center": [14.0, 3.6, -11.4], "radius": 2.4, "height": 6.0},
        ],
        "npcs": [
            {"id": "morris", "pos": [2.4, 0.0, 1.4], "radius": 0.42},
            {"id": "mia", "pos": [7.8, 0.0, 5.6], "radius": 0.42},
        ],
    }


# ---------------------------------------------------------------------------
# Main Audit Pipeline
# ---------------------------------------------------------------------------
def run_audit(
    inputs_data: dict[str, Any],
    passes_dir: Path,
    bg_dirs: list[Path],
    out_json: Path,
    out_md: Path,
    out_collage: Path,
    res: float = 0.05,
    clearance_threshold: float = 0.85,
    angle_threshold: float = 22.0,
) -> dict[str, Any]:
    wb = inputs_data.get("world_bounds")
    if isinstance(wb, list) and len(wb) == 4:
        wx0, wx1, wz0, wz1 = [float(v) for v in wb]
    else:
        wx0, wx1, wz0, wz1 = -18.0, 18.0, -18.0, 16.0

    xs = np.arange(wx0, wx1 + 1e-9, res)
    zs = np.arange(wz0, wz1 + 1e-9, res)
    gx, gz = np.meshgrid(xs, zs)

    obstacles = normalize_colliders(inputs_data)
    occ_grid = rasterize_obstacles(obstacles, gx, gz)
    dist_to_obs = edt_2d_meters(~occ_grid, res)
    clearance_grid = 2.0 * dist_to_obs

    sun_world, sun_meta = extract_sun_world_dir(inputs_data)
    isolated_casters = find_isolated_casters(obstacles)
    npcs = inputs_data.get("npcs", [])

    cams_raw = inputs_data.get("cameras", [])
    if isinstance(cams_raw, dict):
        cam_list = [{"id": k, **v} for k, v in cams_raw.items()]
    else:
        cam_list = list(cams_raw)

    cam_reports: list[dict[str, Any]] = []
    all_alerts: list[str] = []

    for cam in cam_list:
        cid = str(cam.get("id", cam.get("name", "cam")))
        short = str(cam.get("short", cid[:6]))
        cpos = np.asarray(cam["pos"], dtype=np.float64)
        fov = float(cam.get("fov", 38.0))
        cb = extract_cam_basis(cam)
        zbox = _cam_zone_bounds(cam, (wx0, wx1, wz0, wz1))

        # --- Check A ---
        routes_spec = _default_routes_for_camera(cam, zbox, npcs, clearance_grid, xs, zs, res)
        route_results = [
            {"label": rt["label"], **widest_corridor_shortest_path(clearance_grid, xs, zs, res, rt["start"], rt["end"])}
            for rt in routes_spec
        ]
        pinches = scan_pinch_gaps(obstacles, zbox, clearance_grid, xs, zs, res, clearance_threshold)
        nav_pinches = [p for p in pinches if p["navigable_pinch_trap"]]

        min_route_cl = min((r["min_clearance_m"] for r in route_results), default=99.0)
        check_a_pass = all(r["reachable"] and r["min_clearance_m"] >= clearance_threshold for r in route_results) and (len(nav_pinches) == 0)

        for r in route_results:
            if not r["reachable"] or r["min_clearance_m"] < clearance_threshold:
                all_alerts.append(
                    f"[CLEARANCE-FAIL] {cid} route '{r['label']}': min_clearance={r['min_clearance_m']:.3f}m (< {clearance_threshold}m) at world XZ={r['bottleneck_xz']}"
                )
        for p in nav_pinches:
            all_alerts.append(
                f"[PINCH-ALERT] {cid} navigable pinch {p['obs_a']} <-> {p['obs_b']}: gap={p['gap_m']:.3f}m (< {clearance_threshold}m) at world XZ={p['midpoint_xz']}"
            )

        # --- Check B ---
        L_godot_cam = cb.T @ sun_world
        L_godot_cam /= max(float(np.linalg.norm(L_godot_cam)), 1e-9)

        occ_path = passes_dir / f"{short}_occluder.png"
        nrm_path = passes_dir / f"{short}_normal.png"
        clay_path = passes_dir / f"{short}_clay.png"
        bg_path = find_bg_file(short, cid, bg_dirs)

        clay_res = None
        painted_res = None
        ang_err = None
        x_sign_match = None
        check_b_pass = False

        if occ_path.exists() and nrm_path.exists():
            occ_rgb = np.asarray(Image.open(occ_path).convert("RGB"))
            w_px, h_px = occ_rgb.shape[1], occ_rgb.shape[0]
            nrm_arr = np.asarray(Image.open(nrm_path).convert("RGB"), dtype=np.float32) / 255.0 * 2.0 - 1.0
            nlen = np.linalg.norm(nrm_arr, axis=2, keepdims=True)
            nrm_arr = np.where(nlen > 0.1, nrm_arr / np.maximum(nlen, 1e-6), 0.0)

            if clay_path.exists():
                clay_rgb = np.asarray(Image.open(clay_path).convert("RGB").resize((w_px, h_px), Image.Resampling.BOX), dtype=np.float32) / 255.0
                c_est = estimate_light_direction(occ_rgb, nrm_arr, clay_rgb, cb, cpos, fov, isolated_casters)
                clay_ang = angle_deg(np.asarray(c_est["L_cam"]), L_godot_cam)
                clay_res = {
                    "L_clay_cam": c_est["L_cam"],
                    "L_clay_world": c_est["L_world"],
                    "angle_vs_godot_deg": round(clay_ang, 2),
                    "cluster_count": c_est["cluster_count"],
                }

            if bg_path and bg_path.exists():
                bg_rgb = np.asarray(Image.open(bg_path).convert("RGB").resize((w_px, h_px), Image.Resampling.BOX), dtype=np.float32) / 255.0
                p_est = estimate_light_direction(occ_rgb, nrm_arr, bg_rgb, cb, cpos, fov, isolated_casters)
                L_p_cam = np.asarray(p_est["L_cam"], dtype=np.float64)
                ang_err = round(angle_deg(L_p_cam, L_godot_cam), 2)
                if abs(float(L_godot_cam[0])) > 0.08:
                    x_sign_match = bool((L_p_cam[0] >= 0.0) == (L_godot_cam[0] >= 0.0))
                else:
                    x_sign_match = True
                check_b_pass = bool(ang_err <= angle_threshold and x_sign_match)
                painted_res = {
                    "bg_path": str(bg_path).replace("\\", "/"),
                    "L_painted_cam": p_est["L_cam"],
                    "L_painted_world": p_est["L_world"],
                    "cluster_count": p_est["cluster_count"],
                    "shadow_azimuth_xz": p_est["shadow_azimuth_xz"],
                    "shadow_conf": p_est["shadow_conf"],
                }
                if not check_b_pass:
                    all_alerts.append(
                        f"[LIGHTING-FAIL] {cid}: angle_err={ang_err:.2f} deg (limit {angle_threshold} deg), x_sign_match={x_sign_match} | L_painted_cam={p_est['L_cam']} vs L_godot_cam={[round(float(x),4) for x in L_godot_cam]}"
                    )
            else:
                all_alerts.append(f"[LIGHTING-PENDING] {cid}: painted bg PNG not found yet")
        else:
            all_alerts.append(f"[LIGHTING-PENDING] {cid}: normal/occluder passes missing in {passes_dir}")

        cam_reports.append({
            "id": cid,
            "short": short,
            "cam_pos": [round(float(x), 3) for x in cpos],
            "fov": fov,
            "check_a_clearance": {
                "passed": check_a_pass,
                "grid_resolution_m": res,
                "required_min_clearance_m": clearance_threshold,
                "zone_bounds_xz": [round(v, 3) for v in zbox],
                "min_route_clearance_m": round(min_route_cl, 4),
                "routes": route_results,
                "pinch_gaps": pinches,
            },
            "check_b_lighting": {
                "passed": check_b_pass,
                "angle_threshold_deg": angle_threshold,
                "L_godot_world": [round(float(x), 4) for x in sun_world],
                "L_godot_cam": [round(float(x), 4) for x in L_godot_cam],
                "angle_err_deg": ang_err,
                "x_sign_match": x_sign_match,
                "clay_baseline": clay_res,
                "painted": painted_res,
            },
            "overall_camera_pass": bool(check_a_pass and check_b_pass),
        })

    overall_pass = all(c["overall_camera_pass"] for c in cam_reports) if cam_reports else False
    report = {
        "scene": inputs_data.get("scene", "town_ff9_plaza"),
        "camera_count": len(cam_reports),
        "grid_resolution_m": res,
        "clearance_threshold_m": clearance_threshold,
        "angle_threshold_deg": angle_threshold,
        "sun_light": {
            "meta": sun_meta,
            "L_world_toward_sun": [round(float(x), 4) for x in sun_world],
        },
        "obstacle_count": len(obstacles),
        "overall_status": "PASS" if overall_pass else "FAIL_OR_PENDING",
        "alerts": all_alerts,
        "cameras": cam_reports,
        "collage_path": str(out_collage).replace("\\", "/"),
    }

    out_json.parent.mkdir(parents=True, exist_ok=True)
    out_json.write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding="utf-8")

    # Build Markdown summary table
    md_lines = [
        "# 晨风镇全镜头行走通道净空与光照方向对齐审计报告",
        "",
        f"- **总判定**：`{report['overall_status']}`（镜头数 `{len(cam_reports)}`，净空分辨率 `{res}m`，通道阈值 `>= {clearance_threshold}m`，光照阈值 `<= {angle_threshold}°` 且左右符号一致）",
        f"- **Godot SunLight 世界方向（指向太阳）**：`{report['sun_light']['L_world_toward_sun']}`",
        f"- **诊断拼图**：`{report['collage_path']}`",
        "",
        "## 各镜头汇总结果表",
        "",
        "| 镜头 ID | Check A 最低通道净宽 (m) | 最紧瓶颈坐标 (x, z) | 可走窄缝陷阱数 | Check A | Check B 光向夹角误差 | 左右来光符号一致 | Check B | 综合 |",
        "| --- | ---: | --- | ---: | :---: | ---: | :---: | :---: | :---: |",
    ]
    for c in cam_reports:
        ca = c["check_a_clearance"]
        cb_r = c["check_b_lighting"]
        tight_rt = min(ca["routes"], key=lambda r: r["min_clearance_m"], default=None)
        b_coord = tight_rt["bottleneck_xz"] if tight_rt else "-"
        nav_cnt = sum(1 for p in ca["pinch_gaps"] if p["navigable_pinch_trap"])
        ang_s = f"{cb_r['angle_err_deg']:.2f}°" if cb_r["angle_err_deg"] is not None else "PENDING"
        xs_s = str(cb_r["x_sign_match"]) if cb_r["x_sign_match"] is not None else "PENDING"
        md_lines.append(
            f"| `{c['id']}` | `{ca['min_route_clearance_m']:.3f}` | `{b_coord}` | `{nav_cnt}` | "
            f"{'PASS' if ca['passed'] else 'FAIL'} | `{ang_s}` | `{xs_s}` | "
            f"{'PASS' if cb_r['passed'] else 'FAIL'} | **{'PASS' if c['overall_camera_pass'] else 'FAIL'}** |"
        )
    if all_alerts:
        md_lines.extend(["", "## 报警与瓶颈坐标详情", ""])
        for al in all_alerts:
            md_lines.append(f"- {al}")

    out_md.parent.mkdir(parents=True, exist_ok=True)
    out_md.write_text("\n".join(md_lines) + "\n", encoding="utf-8")

    build_audit_collage(
        cam_reports,
        clearance_grid,
        xs,
        zs,
        obstacles,
        passes_dir,
        bg_dirs,
        out_collage,
        clearance_threshold,
        angle_threshold,
    )
    return report


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Audit town cameras for walkable clearance and lighting alignment.")
    parser.add_argument("--inputs-json", type=Path, default=DEFAULT_INPUTS_JSON)
    parser.add_argument("--passes-dir", type=Path, default=DEFAULT_PASSES_DIR)
    parser.add_argument("--bg-dir", type=Path, action="append", default=None)
    parser.add_argument("--out-json", type=Path, default=DEFAULT_OUT_JSON)
    parser.add_argument("--out-md", type=Path, default=DEFAULT_OUT_MD)
    parser.add_argument("--out-collage", type=Path, default=DEFAULT_OUT_COLLAGE)
    parser.add_argument("--grid-res", type=float, default=0.05)
    parser.add_argument("--clearance-threshold", type=float, default=0.85)
    parser.add_argument("--angle-threshold", type=float, default=22.0)
    parser.add_argument(
        "--unit-test-part1",
        action="store_true",
        help="Run end-to-end unit test against Part 1 cam_01..03 into scratch/r4_p2_audit_unit_test/",
    )
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    if args.unit_test_part1:
        ut_dir = PROJECT_ROOT / "scratch" / "r4_p2_audit_unit_test"
        inputs_data = build_part1_unit_test_inputs()
        passes_dir = PROJECT_ROOT / "deliverables" / "round4_part1" / "whitebox_passes"
        bg_dirs = [PROJECT_ROOT / "deliverables" / "round4_part1" / "backgrounds"]
        report = run_audit(
            inputs_data,
            passes_dir,
            bg_dirs,
            ut_dir / "part1_audit_test.json",
            ut_dir / "part1_audit_test.md",
            ut_dir / "part1_audit_collage.png",
            res=args.grid_res,
            clearance_threshold=args.clearance_threshold,
            angle_threshold=args.angle_threshold,
        )
        print(json.dumps({
            "unit_test_status": report["overall_status"],
            "alerts": report["alerts"],
            "cameras": [
                {
                    "id": c["id"],
                    "min_route_clearance_m": c["check_a_clearance"]["min_route_clearance_m"],
                    "nav_pinches": [p for p in c["check_a_clearance"]["pinch_gaps"] if p["navigable_pinch_trap"]],
                    "angle_err_deg": c["check_b_lighting"]["angle_err_deg"],
                    "x_sign_match": c["check_b_lighting"]["x_sign_match"],
                    "clay_err_deg": c["check_b_lighting"]["clay_baseline"]["angle_vs_godot_deg"] if c["check_b_lighting"]["clay_baseline"] else None,
                }
                for c in report["cameras"]
            ],
        }, indent=2, ensure_ascii=False))
        return 0

    if not args.inputs_json.exists():
        raise FileNotFoundError(f"Missing camera audit inputs JSON: {args.inputs_json}")
    inputs_data = json.loads(args.inputs_json.read_text(encoding="utf-8"))
    bg_dirs = args.bg_dir if args.bg_dir else DEFAULT_BG_DIRS
    report = run_audit(
        inputs_data,
        args.passes_dir,
        bg_dirs,
        args.out_json,
        args.out_md,
        args.out_collage,
        res=args.grid_res,
        clearance_threshold=args.clearance_threshold,
        angle_threshold=args.angle_threshold,
    )
    print(json.dumps({
        "overall_status": report["overall_status"],
        "camera_count": report["camera_count"],
        "alerts": report["alerts"],
        "out_json": str(args.out_json).replace("\\", "/"),
        "out_md": str(args.out_md).replace("\\", "/"),
        "out_collage": str(args.out_collage).replace("\\", "/"),
    }, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
