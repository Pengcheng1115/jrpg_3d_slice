#!/usr/bin/env python3
"""Modular Volumetric Voxel Character & Monster Builder (Round 19, Style Guide v5).

Features:
  - Structured volumetric voxel definitions at unified VOXEL_SIZE_M = 0.04m
  - 100% palette_v5.json conformance (out_of_palette == 0), grounded y = 0, facing +Z
  - Joint pivot origins at (0, 0, 0) in each Part_* node's local space
  - Overlapping 2.5mm-inset joint socket plugs so bending joints never expose hollow seams or Z-fight
  - Greedy Meshing + 4-level Cavity AO via voxel_mesh_core.extract_greedy_voxel_mesh (read-only dependency)
  - Multi-node hierarchical glTF 2.0 (.glb) + .meta.json export (plus optional node animations)
  - MagicaVoxel (.vox v150) + rig_spec.json export into assets/voxel_r11_specs/<id>/
"""

from __future__ import annotations

import json
import math
import struct
import sys
from collections import deque
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

import numpy as np

TOOLS_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = TOOLS_DIR.parent.parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

import voxel_mesh_core  # noqa: E402
from voxel_mesh_core import PaletteV5, VOXEL_SIZE_M, srgb_to_linear  # noqa: E402


def _quat_from_euler_xyz(rx_deg: float = 0.0, ry_deg: float = 0.0, rz_deg: float = 0.0) -> list[float]:
    """Return glTF quaternion [x, y, z, w] from intrinsic Y -> X -> Z Euler angles in degrees."""
    hx = math.radians(rx_deg) * 0.5
    hy = math.radians(ry_deg) * 0.5
    hz = math.radians(rz_deg) * 0.5
    cx, sx = math.cos(hx), math.sin(hx)
    cy, sy = math.cos(hy), math.sin(hy)
    cz, sz = math.cos(hz), math.sin(hz)
    # q = qy * qx * qz (yaw, pitch, roll)
    qw = cy * cx * cz + sy * sx * sz
    qx = cy * sx * cz + sy * cx * sz
    qy = sy * cx * cz - cy * sx * sz
    qz = cy * cx * sz - sy * sx * cz
    ln = math.sqrt(qx * qx + qy * qy + qz * qz + qw * qw)
    if ln < 1e-8:
        return [0.0, 0.0, 0.0, 1.0]
    return [qx / ln, qy / ln, qz / ln, qw / ln]


def check_6_connected_dict(voxels: dict[tuple[int, int, int], int]) -> tuple[int, list[int]]:
    """Verify a sparse voxel dictionary forms connected 6-neighborhood components."""
    if not voxels:
        return 0, []
    unvisited = set(voxels.keys())
    sizes: list[int] = []
    dirs = ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1))
    while unvisited:
        start = next(iter(unvisited))
        unvisited.remove(start)
        q = deque([start])
        cnt = 0
        while q:
            cx, cy, cz = q.popleft()
            cnt += 1
            for dx, dy, dz in dirs:
                nb = (cx + dx, cy + dy, cz + dz)
                if nb in unvisited:
                    unvisited.remove(nb)
                    q.append(nb)
        sizes.append(cnt)
    return len(sizes), sorted(sizes, reverse=True)


@dataclass
class VoxelPart:
    """One rigid hierarchical body/monster part defined in whole-character voxel coordinates."""

    name: str
    parent: str | None
    pivot_vox: tuple[float, float, float]
    palette: PaletteV5
    voxels: dict[tuple[int, int, int], int] = field(default_factory=dict)
    plug_voxels: dict[tuple[int, int, int], int] = field(default_factory=dict)
    role: str = "body"
    # Optional metadata for IK chains
    tip_vox: tuple[float, float, float] | None = None

    def cid(self, color: str | int) -> int:
        return self.palette.id_of(color)

    def set(self, x: int, y: int, z: int, color: str | int) -> None:
        self.voxels[(int(x), int(y), int(z))] = self.cid(color)

    def unset(self, x: int, y: int, z: int) -> None:
        self.voxels.pop((int(x), int(y), int(z)), None)

    def has(self, x: int, y: int, z: int) -> bool:
        return (int(x), int(y), int(z)) in self.voxels

    def get(self, x: int, y: int, z: int) -> int:
        return self.voxels.get((int(x), int(y), int(z)), -1)

    def set_sym(self, x: int, y: int, z: int, color: str | int) -> None:
        pid = self.cid(color)
        self.voxels[(int(x), int(y), int(z))] = pid
        if x != 0:
            self.voxels[(-int(x), int(y), int(z))] = pid

    def fill_box(
        self,
        x0: int,
        y0: int,
        z0: int,
        x1: int,
        y1: int,
        z1: int,
        color: str | int,
    ) -> None:
        """Inclusive [x0..x1] x [y0..y1] x [z0..z1] box."""
        pid = self.cid(color)
        for x in range(int(x0), int(x1) + 1):
            for y in range(int(y0), int(y1) + 1):
                for z in range(int(z0), int(z1) + 1):
                    self.voxels[(x, y, z)] = pid

    def carve_box(self, x0: int, y0: int, z0: int, x1: int, y1: int, z1: int) -> None:
        for x in range(int(x0), int(x1) + 1):
            for y in range(int(y0), int(y1) + 1):
                for z in range(int(z0), int(z1) + 1):
                    self.voxels.pop((x, y, z), None)

    def fill_chamfer_box(
        self,
        x0: int,
        x1: int,
        y0: int,
        y1: int,
        z0: int,
        z1: int,
        color: str | int,
        *,
        bevel_xz: bool = True,
        bevel_top: bool = False,
        bevel_bottom: bool = False,
    ) -> None:
        """Inclusive chamfered box [x0..x1] x [y0..y1] x [z0..z1]."""
        pid = self.cid(color)
        for y in range(int(y0), int(y1) + 1):
            for x in range(int(x0), int(x1) + 1):
                for z in range(int(z0), int(z1) + 1):
                    on_x = x in (x0, x1)
                    on_z = z in (z0, z1)
                    if bevel_xz and on_x and on_z:
                        continue
                    if bevel_top and y == y1 and (on_x or on_z):
                        continue
                    if bevel_bottom and y == y0 and (on_x or on_z):
                        continue
                    self.voxels[(x, y, z)] = pid

    def fill_ellipsoid(
        self,
        cx: float,
        cy: float,
        cz: float,
        rx: float,
        ry: float,
        rz: float,
        color: str | int,
        *,
        y_min_clip: int | None = None,
        y_max_clip: int | None = None,
    ) -> None:
        pid = self.cid(color)
        x_lo = math.floor(cx - rx - 0.5)
        x_hi = math.ceil(cx + rx + 0.5)
        y_lo = math.floor(cy - ry - 0.5)
        y_hi = math.ceil(cy + ry + 0.5)
        z_lo = math.floor(cz - rz - 0.5)
        z_hi = math.ceil(cz + rz + 0.5)
        if y_min_clip is not None:
            y_lo = max(y_lo, int(y_min_clip))
        if y_max_clip is not None:
            y_hi = min(y_hi, int(y_max_clip))
        for x in range(x_lo, x_hi + 1):
            for y in range(y_lo, y_hi + 1):
                for z in range(z_lo, z_hi + 1):
                    nx = (x - cx) / max(0.25, rx)
                    ny = (y - cy) / max(0.25, ry)
                    nz = (z - cz) / max(0.25, rz)
                    if nx * nx + ny * ny + nz * nz <= 1.04:
                        self.voxels[(x, y, z)] = pid

    def draw_line_6conn(
        self,
        p0: tuple[float, float, float],
        p1: tuple[float, float, float],
        color: str | int,
        *,
        radius: float = 0.0,
    ) -> None:
        pid = self.cid(color)
        dist = math.sqrt((p1[0] - p0[0]) ** 2 + (p1[1] - p0[1]) ** 2 + (p1[2] - p0[2]) ** 2)
        steps = max(2, int(math.ceil(dist * 3.0)) + 1)
        prev: tuple[int, int, int] | None = None
        ir = int(math.ceil(radius))

        def stamp(cx0: int, cy0: int, cz0: int) -> None:
            if radius <= 0.35:
                self.voxels[(cx0, cy0, cz0)] = pid
                return
            for ox in range(-ir, ir + 1):
                for oy in range(-ir, ir + 1):
                    for oz in range(-ir, ir + 1):
                        if ox * ox + oy * oy + oz * oz <= radius * radius + 0.25:
                            self.voxels[(cx0 + ox, cy0 + oy, cz0 + oz)] = pid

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

    def add_plug_sphere(
        self,
        cx: float,
        cy: float,
        cz: float,
        radius: float,
        color: str | int,
        *,
        y_min_clip: int | None = None,
        y_max_clip: int | None = None,
    ) -> None:
        """Add overlapping socket plug voxels (exported inset by 2.5mm so zero Z-fighting and zero bend gaps)."""
        pid = self.cid(color)
        x_lo = math.floor(cx - radius - 0.5)
        x_hi = math.ceil(cx + radius + 0.5)
        y_lo = math.floor(cy - radius - 0.5)
        y_hi = math.ceil(cy + radius + 0.5)
        z_lo = math.floor(cz - radius - 0.5)
        z_hi = math.ceil(cz + radius + 0.5)
        if y_min_clip is not None:
            y_lo = max(y_lo, int(y_min_clip))
        if y_max_clip is not None:
            y_hi = min(y_hi, int(y_max_clip))
        for x in range(x_lo, x_hi + 1):
            for y in range(y_lo, y_hi + 1):
                for z in range(z_lo, z_hi + 1):
                    d2 = (x - cx) ** 2 + (y - cy) ** 2 + (z - cz) ** 2
                    if d2 <= radius * radius + 0.35:
                        self.plug_voxels[(x, y, z)] = pid

    def add_plug_box(self, x0: int, y0: int, z0: int, x1: int, y1: int, z1: int, color: str | int) -> None:
        pid = self.cid(color)
        for x in range(int(x0), int(x1) + 1):
            for y in range(int(y0), int(y1) + 1):
                for z in range(int(z0), int(z1) + 1):
                    self.plug_voxels[(x, y, z)] = pid

    def mirror_part_from(self, other: "VoxelPart") -> None:
        """Copy mirrored voxels (x -> -x) from a symmetric counterpart part."""
        for (x, y, z), pid in other.voxels.items():
            self.voxels[(-x, y, z)] = pid
        for (x, y, z), pid in other.plug_voxels.items():
            self.plug_voxels[(-x, y, z)] = pid

    def to_grid(self, voxel_dict: dict[tuple[int, int, int], int]) -> tuple[np.ndarray, tuple[float, float, float]]:
        """Convert whole-character voxel coordinates to a tight 3D grid and local pivot origin."""
        if not voxel_dict:
            raise RuntimeError(f"Part {self.name} has empty voxel dict")
        xs = [k[0] for k in voxel_dict]
        ys = [k[1] for k in voxel_dict]
        zs = [k[2] for k in voxel_dict]
        x0, x1 = min(xs), max(xs)
        y0, y1 = min(ys), max(ys)
        z0, z1 = min(zs), max(zs)
        w = x1 - x0 + 1
        h = y1 - y0 + 1
        d = z1 - z0 + 1
        grid = np.full((w, h, d), -1, dtype=np.int16)
        for (vx, vy, vz), pid in voxel_dict.items():
            grid[vx - x0, vy - y0, vz - z0] = pid
        px, py, pz = self.pivot_vox
        # In centered convention: voxel ix spans [ix - 0.5, ix + 0.5], iy spans [iy, iy + 1.0], iz spans [iz - 0.5, iz + 0.5]
        origin_voxel = (px + 0.5 - x0, py - y0, pz + 0.5 - z0)
        return grid, origin_voxel


def write_magica_vox(
    voxels: dict[tuple[int, int, int], int],
    palette: PaletteV5,
    out_vox_path: Path,
) -> dict[str, Any]:
    """Write a MagicaVoxel v150 .vox file with exact 56-color palette_v5.json RGBA chunk."""
    if not voxels:
        raise RuntimeError("Cannot write empty .vox")
    xs = [k[0] for k in voxels]
    ys = [k[1] for k in voxels]
    zs = [k[2] for k in voxels]
    min_x, max_x = min(xs), max(xs)
    min_y, max_y = min(ys), max(ys)
    min_z, max_z = min(zs), max(zs)

    size_x = max_x - min_x + 1
    size_z = max_z - min_z + 1
    size_y = max_y - min_y + 1
    # MagicaVoxel coords: X right, Y depth (back->front flipped so -Y is front), Z up
    mv_sx = size_x
    mv_sy = size_z
    mv_sz = size_y
    if max(mv_sx, mv_sy, mv_sz) > 255:
        raise ValueError(f".vox dimensions exceed 255: {(mv_sx, mv_sy, mv_sz)}")

    def chunk(tag: bytes, content: bytes, children: bytes = b"") -> bytes:
        return tag + struct.pack("<II", len(content), len(children)) + content + children

    c_size = chunk(b"SIZE", struct.pack("<III", mv_sx, mv_sy, mv_sz))

    xyzi_buf = bytearray(struct.pack("<I", len(voxels)))
    for (vx, vy, vz), pid in sorted(voxels.items()):
        mx = vx - min_x
        my = (max_z - vz)  # +Z Godot front -> my=0 (-Y MagicaVoxel front)
        mz = vy - min_y
        c_idx = int(pid) + 1
        xyzi_buf.extend(struct.pack("<BBBB", mx, my, mz, c_idx))
    c_xyzi = chunk(b"XYZI", bytes(xyzi_buf))

    rgba_buf = bytearray(256 * 4)
    for pid in range(min(255, palette.count)):
        r, g, b = [int(v) for v in palette.rgb_u8[pid]]
        rgba_buf[pid * 4 : pid * 4 + 4] = bytes((r, g, b, 255))
    c_rgba = chunk(b"RGBA", bytes(rgba_buf))

    children = c_size + c_xyzi + c_rgba
    main_chunk = chunk(b"MAIN", b"", children)
    out_vox_path.parent.mkdir(parents=True, exist_ok=True)
    out_vox_path.write_bytes(b"VOX " + struct.pack("<I", 150) + main_chunk)
    return {
        "vox_path": str(out_vox_path),
        "mv_dims": [mv_sx, mv_sy, mv_sz],
        "voxel_count": len(voxels),
    }


def _extract_part_mesh_with_plug(part: VoxelPart, voxel_size_m: float = VOXEL_SIZE_M) -> dict[str, Any]:
    """Extract greedy mesh for part main voxels plus optional 2.5mm-inset joint socket plug."""
    main_grid, main_origin = part.to_grid(part.voxels)
    main_mesh = voxel_mesh_core.extract_greedy_voxel_mesh(
        main_grid,
        part.palette,
        voxel_size_m=voxel_size_m,
        origin_voxel=main_origin,
        greedy=True,
    )
    if not part.plug_voxels:
        return main_mesh

    plug_grid, plug_origin = part.to_grid(part.plug_voxels)
    plug_mesh = voxel_mesh_core.extract_greedy_voxel_mesh(
        plug_grid,
        part.palette,
        voxel_size_m=voxel_size_m,
        origin_voxel=plug_origin,
        greedy=True,
    )

    p_pos = plug_mesh["positions"].copy()
    p_center = 0.5 * (p_pos.min(axis=0) + p_pos.max(axis=0))
    p_span = np.maximum(p_pos.max(axis=0) - p_pos.min(axis=0), 1e-4)
    inset = min(0.0025, float(voxel_size_m) * 0.065)
    for ax in range(3):
        scale_ax = max(0.75, 1.0 - (2.0 * inset) / float(p_span[ax]))
        p_pos[:, ax] = p_center[ax] + (p_pos[:, ax] - p_center[ax]) * scale_ax

    base_v = main_mesh["positions"].shape[0]
    used_ids = sorted(set(main_mesh["used_palette_indices"]) | set(plug_mesh["used_palette_indices"]))
    return {
        "positions": np.concatenate([main_mesh["positions"], p_pos], axis=0).astype(np.float32),
        "normals": np.concatenate([main_mesh["normals"], plug_mesh["normals"]], axis=0).astype(np.float32),
        "uvs": np.concatenate([main_mesh["uvs"], plug_mesh["uvs"]], axis=0).astype(np.float32),
        "colors": np.concatenate([main_mesh["colors"], plug_mesh["colors"]], axis=0).astype(np.float32),
        "indices": np.concatenate([main_mesh["indices"], plug_mesh["indices"] + base_v], axis=0).astype(np.uint32),
        "quad_count": int(main_mesh["quad_count"]) + int(plug_mesh["quad_count"]),
        "voxel_count": int(main_mesh["voxel_count"]),
        "plug_voxel_count": int(plug_mesh["voxel_count"]),
        "used_palette_indices": used_ids,
    }


def _inspect_hierarchical_glb(glb_path: Path, expected_palette: PaletteV5) -> dict[str, Any]:
    """Validate hierarchical multi-node glTF 2.0 binary integrity, AABB, winding, and animations."""
    raw = glb_path.read_bytes()
    magic, version, total_len = struct.unpack("<III", raw[:12])
    if magic != 0x46546C67 or version != 2 or total_len != len(raw):
        raise ValueError(f"Invalid GLB header in {glb_path}")
    j_len, j_type = struct.unpack("<II", raw[12:20])
    if j_type != 0x4E4F534A:
        raise ValueError(f"Missing JSON chunk in {glb_path}")
    doc = json.loads(raw[20 : 20 + j_len].decode("utf-8"))
    b_off = 20 + j_len
    b_len, b_type = struct.unpack("<II", raw[b_off : b_off + 8])
    if b_type != 0x004E4942:
        raise ValueError(f"Missing BIN chunk in {glb_path}")
    buf = raw[b_off + 8 : b_off + 8 + b_len]

    bvs = doc["bufferViews"]
    accs = doc["accessors"]
    nodes = doc.get("nodes", [])
    parent_of: dict[int, int] = {}
    for ni, nd in enumerate(nodes):
        for ch in nd.get("children", []):
            parent_of[ch] = ni

    def node_local_mat(nd: dict[str, Any]) -> np.ndarray:
        if "matrix" in nd:
            return np.array(nd["matrix"], dtype=np.float64).reshape(4, 4).T
        t = nd.get("translation", [0.0, 0.0, 0.0])
        r = nd.get("rotation", [0.0, 0.0, 0.0, 1.0])
        s = nd.get("scale", [1.0, 1.0, 1.0])
        x, y, z, w = r
        rm = np.array(
            [
                [1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w), 0],
                [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w), 0],
                [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y), 0],
                [0, 0, 0, 1],
            ],
            dtype=np.float64,
        )
        rm = rm @ np.diag([s[0], s[1], s[2], 1.0])
        rm[:3, 3] = t
        return rm

    def node_world_mat(ni: int) -> np.ndarray:
        m = node_local_mat(nodes[ni])
        cur = ni
        while cur in parent_of:
            cur = parent_of[cur]
            m = node_local_mat(nodes[cur]) @ m
        return m

    world_pts: list[np.ndarray] = []
    total_verts = 0
    total_tris = 0
    out_of_palette = 0

    for ni, nd in enumerate(nodes):
        if "mesh" not in nd:
            continue
        wm = node_world_mat(ni)
        mesh = doc["meshes"][nd["mesh"]]
        for prim in mesh["primitives"]:
            attrs = prim["attributes"]
            a_pos = accs[attrs["POSITION"]]
            a_nrm = accs[attrs["NORMAL"]]
            a_idx = accs[prim["indices"]]
            bv_pos = bvs[a_pos["bufferView"]]
            bv_nrm = bvs[a_nrm["bufferView"]]
            bv_idx = bvs[a_idx["bufferView"]]
            pos = np.frombuffer(buf, dtype="<f4", count=a_pos["count"] * 3, offset=bv_pos["byteOffset"]).reshape(-1, 3)
            nrm = np.frombuffer(buf, dtype="<f4", count=a_nrm["count"] * 3, offset=bv_nrm["byteOffset"]).reshape(-1, 3)
            idx = np.frombuffer(buf, dtype="<u4", count=a_idx["count"], offset=bv_idx["byteOffset"])

            tris = idx.reshape(-1, 3)
            v0, v1, v2 = pos[tris[:, 0]], pos[tris[:, 1]], pos[tris[:, 2]]
            fc = np.cross(v1 - v0, v2 - v0)
            fn = fc / np.maximum(np.linalg.norm(fc, axis=1, keepdims=True), 1e-8)
            dots = np.sum(fn * nrm[tris[:, 0]], axis=1)
            if float(dots.min()) < 0.99:
                raise ValueError(f"Inverted winding in {glb_path} node={nd.get('name')}: min_dot={float(dots.min()):.4f}")

            hom = np.concatenate([pos, np.ones((pos.shape[0], 1), dtype=np.float32)], axis=1)
            world_pts.append((hom @ wm.T)[:, :3])
            total_verts += int(pos.shape[0])
            total_tris += int(tris.shape[0])

            if "TEXCOORD_0" in attrs:
                a_uv = accs[attrs["TEXCOORD_0"]]
                bv_uv = bvs[a_uv["bufferView"]]
                uv = np.frombuffer(buf, dtype="<f4", count=a_uv["count"] * 2, offset=bv_uv["byteOffset"]).reshape(-1, 2)
                cols = np.rint(uv[:, 0] * 8.0 - 0.5).astype(np.int32)
                rows = np.rint(uv[:, 1] * 8.0 - 0.5).astype(np.int32)
                pids = rows * 8 + cols
                bad = (cols < 0) | (cols >= 8) | (rows < 0) | (rows >= 8) | (pids < 0) | (pids >= expected_palette.count)
                out_of_palette += int(np.sum(bad))

    all_wp = np.concatenate(world_pts, axis=0)
    anims: dict[str, Any] = {}
    for anim in doc.get("animations", []):
        aname = anim.get("name", "")
        max_t = 0.0
        for smp in anim.get("samplers", []):
            t_acc = accs[smp["input"]]
            if "max" in t_acc and t_acc["max"]:
                max_t = max(max_t, float(t_acc["max"][0]))
        anims[aname] = {
            "channels": len(anim.get("channels", [])),
            "samplers": len(anim.get("samplers", [])),
            "duration_sec": round(max_t, 4),
        }

    return {
        "vertices": total_verts,
        "triangles": total_tris,
        "min": [round(float(x), 4) for x in all_wp.min(axis=0).tolist()],
        "max": [round(float(x), 4) for x in all_wp.max(axis=0).tolist()],
        "out_of_palette": out_of_palette,
        "animations": anims,
    }


class ModularVoxelCharacter:
    """Container for a modular voxel character/monster, hierarchy, IK metadata, and exporters."""

    def __init__(
        self,
        asset_id: str,
        *,
        rig_type: str,
        palette: PaletteV5,
        voxel_size_m: float = VOXEL_SIZE_M,
        root_node_name: str | None = None,
        stride_spec: dict[str, Any] | None = None,
        glider_grip: dict[str, Any] | None = None,
    ) -> None:
        self.asset_id = asset_id
        self.rig_type = rig_type
        self.palette = palette
        self.voxel_size_m = float(voxel_size_m)
        self.root_node_name = root_node_name or f"voxel_{asset_id}"
        self.stride_spec = stride_spec or {}
        self.glider_grip = glider_grip
        self.parts: dict[str, VoxelPart] = {}
        self.part_order: list[str] = []
        self.animations: list[dict[str, Any]] = []

    def add_part(
        self,
        name: str,
        parent: str | None,
        pivot_vox: tuple[float, float, float],
        *,
        role: str = "body",
        tip_vox: tuple[float, float, float] | None = None,
    ) -> VoxelPart:
        if name in self.parts:
            raise ValueError(f"Duplicate part '{name}' in {self.asset_id}")
        if parent is not None and parent not in self.parts:
            raise ValueError(f"Parent '{parent}' must be added before '{name}' in {self.asset_id}")
        part = VoxelPart(
            name=name,
            parent=parent,
            pivot_vox=pivot_vox,
            palette=self.palette,
            role=role,
            tip_vox=tip_vox,
        )
        self.parts[name] = part
        self.part_order.append(name)
        return part

    def assembled_voxels(self) -> dict[tuple[int, int, int], int]:
        combined: dict[tuple[int, int, int], int] = {}
        for pname in self.part_order:
            combined.update(self.parts[pname].voxels)
        return combined

    def build_modular_rig_meta(self, part_meshes: dict[str, dict[str, Any]]) -> dict[str, Any]:
        vs = self.voxel_size_m
        parts_meta: dict[str, Any] = {}
        for pname in self.part_order:
            p = self.parts[pname]
            m = part_meshes[pname]
            pos = m["positions"]
            pmin = [round(float(x), 4) for x in pos.min(axis=0).tolist()]
            pmax = [round(float(x), 4) for x in pos.max(axis=0).tolist()]
            if p.parent is None:
                rel_vox = p.pivot_vox
            else:
                pp = self.parts[p.parent].pivot_vox
                rel_vox = (p.pivot_vox[0] - pp[0], p.pivot_vox[1] - pp[1], p.pivot_vox[2] - pp[2])
            parts_meta[pname] = {
                "parent": p.parent,
                "role": p.role,
                "pivot_vox": list(p.pivot_vox),
                "pivot_rel_m": [round(rel_vox[0] * vs, 5), round(rel_vox[1] * vs, 5), round(rel_vox[2] * vs, 5)],
                "rest_world_pivot_m": [round(p.pivot_vox[0] * vs, 5), round(p.pivot_vox[1] * vs, 5), round(p.pivot_vox[2] * vs, 5)],
                "aabb_local_m": [pmin, pmax],
                "voxels": len(p.voxels),
                "plug_voxels": len(p.plug_voxels),
            }

        def chain_info(upper_name: str, lower_name: str) -> dict[str, Any] | None:
            if upper_name not in self.parts or lower_name not in self.parts:
                return None
            up = self.parts[upper_name]
            lo = self.parts[lower_name]
            up_len = math.dist(up.pivot_vox, lo.pivot_vox) * vs
            if lo.tip_vox is not None:
                lo_len = math.dist(lo.pivot_vox, lo.tip_vox) * vs
                tip_rel = [round((lo.tip_vox[i] - lo.pivot_vox[i]) * vs, 5) for i in range(3)]
            else:
                lo_len = lo.pivot_vox[1] * vs
                tip_rel = [0.0, round(-lo_len, 5), 0.0]
            return {
                "upper": upper_name,
                "lower": lower_name,
                "upper_len_m": round(up_len, 5),
                "lower_len_m": round(lo_len, 5),
                "tip_local_m": tip_rel,
            }

        ik_chains: dict[str, Any] = {}
        if self.rig_type == "humanoid":
            for key, u, l in [
                ("leg_l", "Part_upper_leg_l", "Part_lower_leg_l"),
                ("leg_r", "Part_upper_leg_r", "Part_lower_leg_r"),
                ("arm_l", "Part_upper_arm_l", "Part_lower_arm_l"),
                ("arm_r", "Part_upper_arm_r", "Part_lower_arm_r"),
            ]:
                ci = chain_info(u, l)
                if ci is not None:
                    ik_chains[key] = ci
        elif self.rig_type == "quadruped":
            for key, u, l in [
                ("leg_fl", "Part_upper_leg_fl", "Part_lower_leg_fl"),
                ("leg_fr", "Part_upper_leg_fr", "Part_lower_leg_fr"),
                ("leg_bl", "Part_upper_leg_bl", "Part_lower_leg_bl"),
                ("leg_br", "Part_upper_leg_br", "Part_lower_leg_br"),
            ]:
                ci = chain_info(u, l)
                if ci is not None:
                    ik_chains[key] = ci

        meta: dict[str, Any] = {
            "archetype": self.asset_id,
            "rig_type": self.rig_type,
            "voxel_size_m": vs,
            "parts": parts_meta,
            "ik_chains": ik_chains,
            "stride": self.stride_spec,
        }
        if self.glider_grip:
            meta["glider_grip"] = self.glider_grip
        return meta

    def export(
        self,
        out_glb_path: Path,
        *,
        spec_dir: Path | None = None,
        extra_meta: dict[str, Any] | None = None,
    ) -> dict[str, Any]:
        """Validate all parts, export .vox + rig_spec.json, and write hierarchical glTF 2.0 .glb + .meta.json."""
        # 1. Per-part connectivity check (allow weapons to have 1 part, check zero disconnected confetti)
        part_connectivity: dict[str, Any] = {}
        for pname in self.part_order:
            p = self.parts[pname]
            n_comp, comp_sizes = check_6_connected_dict(p.voxels)
            if n_comp != 1 and not pname.startswith("Part_weapon"):
                raise RuntimeError(
                    f"[{self.asset_id}] Part '{pname}' has {n_comp} 6-connected components (sizes={comp_sizes}); must be 1!"
                )
            part_connectivity[pname] = {"components": n_comp, "sizes": comp_sizes}

        # 2. Extract greedy meshes + plugs
        part_meshes: dict[str, dict[str, Any]] = {}
        used_ids: set[int] = set()
        total_voxels = 0
        total_quads = 0
        for pname in self.part_order:
            pm = _extract_part_mesh_with_plug(self.parts[pname], self.voxel_size_m)
            part_meshes[pname] = pm
            used_ids.update(int(pid) for pid in pm["used_palette_indices"])
            total_voxels += int(pm["voxel_count"])
            total_quads += int(pm["quad_count"])

        combined_vox = self.assembled_voxels()
        xs = [k[0] for k in combined_vox]
        ys = [k[1] for k in combined_vox]
        zs = [k[2] for k in combined_vox]
        grid_dims = [max(xs) - min(xs) + 1, max(ys) - min(ys) + 1, max(zs) - min(zs) + 1]
        if min(ys) != 0:
            raise RuntimeError(f"[{self.asset_id}] Character bottom min_y={min(ys)} != 0!")

        # 3. Export .vox & rig_spec.json into spec_dir if requested
        modular_rig_meta = self.build_modular_rig_meta(part_meshes)
        if spec_dir is not None:
            spec_dir.mkdir(parents=True, exist_ok=True)
            vox_info = write_magica_vox(combined_vox, self.palette, spec_dir / f"{self.asset_id}.vox")
            rig_spec_doc = {
                "id": self.asset_id,
                "vox_file": f"{self.asset_id}.vox",
                "vox_info": vox_info,
                "grid_dims": grid_dims,
                "connectivity": part_connectivity,
                "modular_rig": modular_rig_meta,
            }
            (spec_dir / "rig_spec.json").write_text(
                json.dumps(rig_spec_doc, indent=2, ensure_ascii=False),
                encoding="utf-8",
            )

        # 4. Assemble binary glTF 2.0 (.glb) with node hierarchy & animations
        bin_chunks = bytearray()
        bv_defs: list[dict[str, Any]] = []
        acc_defs: list[dict[str, Any]] = []

        def append_bv(data: bytes, target: int | None) -> int:
            offset = len(bin_chunks)
            bin_chunks.extend(data)
            pad = (-len(bin_chunks)) % 4
            if pad:
                bin_chunks.extend(b"\x00" * pad)
            bv_idx = len(bv_defs)
            entry: dict[str, Any] = {"buffer": 0, "byteOffset": offset, "byteLength": len(data)}
            if target is not None:
                entry["target"] = target
            bv_defs.append(entry)
            return bv_idx

        def add_accessor(
            arr: np.ndarray,
            comp_type: int,
            acc_type: str,
            target: int | None,
            *,
            include_minmax: bool = False,
        ) -> int:
            arr_c = np.ascontiguousarray(arr)
            bv_idx = append_bv(arr_c.tobytes(), target)
            acc: dict[str, Any] = {
                "bufferView": bv_idx,
                "componentType": comp_type,
                "count": int(arr_c.shape[0]),
                "type": acc_type,
            }
            if include_minmax:
                if arr_c.ndim == 1:
                    acc["min"] = [round(float(arr_c.min()), 6)]
                    acc["max"] = [round(float(arr_c.max()), 6)]
                else:
                    acc["min"] = [round(float(v), 6) for v in arr_c.min(axis=0).tolist()]
                    acc["max"] = [round(float(v), 6) for v in arr_c.max(axis=0).tolist()]
            idx_a = len(acc_defs)
            acc_defs.append(acc)
            return idx_a

        gltf_meshes: list[dict[str, Any]] = []
        part_mesh_idx: dict[str, int] = {}
        for pname in self.part_order:
            pm = part_meshes[pname]
            acc_pos = add_accessor(pm["positions"].astype("<f4"), 5126, "VEC3", 34962, include_minmax=True)
            acc_nrm = add_accessor(pm["normals"].astype("<f4"), 5126, "VEC3", 34962)
            acc_uv = add_accessor(pm["uvs"].astype("<f4"), 5126, "VEC2", 34962)
            acc_col = add_accessor(pm["colors"].astype("<f4"), 5126, "VEC4", 34962)
            acc_idx = add_accessor(pm["indices"].astype("<u4"), 5125, "SCALAR", 34963)
            part_mesh_idx[pname] = len(gltf_meshes)
            gltf_meshes.append(
                {
                    "name": pname,
                    "primitives": [
                        {
                            "attributes": {
                                "POSITION": acc_pos,
                                "NORMAL": acc_nrm,
                                "TEXCOORD_0": acc_uv,
                                "COLOR_0": acc_col,
                            },
                            "indices": acc_idx,
                            "material": 0,
                            "mode": 4,
                        }
                    ],
                }
            )

        png_bytes = self.palette.get_png_bytes()
        bv_img = append_bv(png_bytes, None)

        # Build nodes: node 0 is root_node_name, nodes 1..N are parts
        part_node_idx: dict[str, int] = {pname: 1 + i for i, pname in enumerate(self.part_order)}
        children_map: dict[int, list[int]] = {0: []}
        for pname in self.part_order:
            ni = part_node_idx[pname]
            children_map[ni] = []
            parent_name = self.parts[pname].parent
            p_idx = 0 if parent_name is None else part_node_idx[parent_name]
            children_map[p_idx].append(ni)

        gltf_nodes: list[dict[str, Any]] = [
            {
                "name": self.root_node_name,
                "translation": [0.0, 0.0, 0.0],
                "children": children_map[0],
                "extras": {"modular_rig": modular_rig_meta},
            }
        ]
        for pname in self.part_order:
            p = self.parts[pname]
            ni = part_node_idx[pname]
            if p.parent is None:
                rel_m = [round(c * self.voxel_size_m, 6) for c in p.pivot_vox]
            else:
                pp = self.parts[p.parent].pivot_vox
                rel_m = [round((p.pivot_vox[i] - pp[i]) * self.voxel_size_m, 6) for i in range(3)]
            nd: dict[str, Any] = {
                "name": pname,
                "mesh": part_mesh_idx[pname],
                "translation": rel_m,
                "rotation": [0.0, 0.0, 0.0, 1.0],
                "scale": [1.0, 1.0, 1.0],
            }
            if children_map[ni]:
                nd["children"] = children_map[ni]
            gltf_nodes.append(nd)

        # Optional glTF node animations (required for voxel_aren_rigged.glb compatibility)
        gltf_anims: list[dict[str, Any]] = []
        for anim_spec in self.animations:
            aname = str(anim_spec["name"])
            channels: list[dict[str, Any]] = []
            samplers: list[dict[str, Any]] = []
            for track in anim_spec["tracks"]:
                tname = str(track["part"])
                if tname not in part_node_idx:
                    continue
                target_ni = part_node_idx[tname]
                path_kind = str(track["path"])  # "rotation" or "translation"
                times = np.asarray(track["times"], dtype="<f4")
                vals = np.asarray(track["values"], dtype="<f4")
                in_acc = add_accessor(times, 5126, "SCALAR", None, include_minmax=True)
                v_type = "VEC4" if path_kind == "rotation" else "VEC3"
                out_acc = add_accessor(vals, 5126, v_type, None)
                smp_idx = len(samplers)
                samplers.append({"input": in_acc, "interpolation": "LINEAR", "output": out_acc})
                channels.append({"sampler": smp_idx, "target": {"node": target_ni, "path": path_kind}})
            if channels:
                gltf_anims.append({"name": aname, "channels": channels, "samplers": samplers})

        gltf_doc: dict[str, Any] = {
            "asset": {"version": "2.0", "generator": "modular_voxel_builder.py (Windbell R19 v5)"},
            "scene": 0,
            "scenes": [{"nodes": [0]}],
            "nodes": gltf_nodes,
            "meshes": gltf_meshes,
            "samplers": [
                {
                    "magFilter": 9728,  # NEAREST
                    "minFilter": 9728,  # NEAREST
                    "wrapS": 33071,     # CLAMP_TO_EDGE
                    "wrapT": 33071,
                }
            ],
            "images": [
                {
                    "name": "palette_v5_8x8",
                    "mimeType": "image/png",
                    "bufferView": bv_img,
                }
            ],
            "textures": [{"sampler": 0, "source": 0}],
            "materials": [
                {
                    "name": "VoxelPaletteV5Mat",
                    "pbrMetallicRoughness": {
                        "baseColorTexture": {"index": 0},
                        "baseColorFactor": [1.0, 1.0, 1.0, 1.0],
                        "metallicFactor": 0.0,
                        "roughnessFactor": 0.88,
                    },
                    "doubleSided": False,
                }
            ],
            "buffers": [{"byteLength": len(bin_chunks)}],
            "bufferViews": bv_defs,
            "accessors": acc_defs,
        }
        if gltf_anims:
            gltf_doc["animations"] = gltf_anims

        json_bytes = json.dumps(gltf_doc, separators=(",", ":"), ensure_ascii=True).encode("utf-8")
        json_pad = (-len(json_bytes)) % 4
        if json_pad:
            json_bytes += b" " * json_pad

        total_len = 12 + 8 + len(json_bytes) + 8 + len(bin_chunks)
        out_glb_path.parent.mkdir(parents=True, exist_ok=True)
        with out_glb_path.open("wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, total_len))
            f.write(struct.pack("<II", len(json_bytes), 0x4E4F534A))
            f.write(json_bytes)
            f.write(struct.pack("<II", len(bin_chunks), 0x004E4942))
            f.write(bin_chunks)

        stats = _inspect_hierarchical_glb(out_glb_path, self.palette)
        meta: dict[str, Any] = {
            "id": self.asset_id,
            "glb_file": out_glb_path.name,
            "voxel_size_m": self.voxel_size_m,
            "grid_dims": grid_dims,
            "voxel_count": total_voxels,
            "quad_count": total_quads,
            "used_palette_indices": sorted(used_ids),
            "mesh_stats": {
                "vertices": stats["vertices"],
                "triangles": stats["triangles"],
                "min": stats["min"],
                "max": stats["max"],
                "out_of_palette": stats["out_of_palette"],
            },
            "aabb_min": stats["min"],
            "aabb_max": stats["max"],
            "size_m": [
                round(stats["max"][0] - stats["min"][0], 4),
                round(stats["max"][1] - stats["min"][1], 4),
                round(stats["max"][2] - stats["min"][2], 4),
            ],
            "rigged": True,
            "modular_rig": modular_rig_meta,
        }
        if stats["animations"]:
            meta["animations"] = list(stats["animations"].keys())
            meta["animation_details"] = stats["animations"]
        if extra_meta:
            meta.update(extra_meta)

        meta_path = out_glb_path.with_suffix(".meta.json")
        meta_path.write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")
        return meta


# ---------------------------------------------------------------------------
# Reusable Volumetric Humanoid Sculpt Helpers (0.04m / Palette v5)
# ---------------------------------------------------------------------------

def sculpt_chibi_head(
    head: VoxelPart,
    *,
    y_neck: int,
    y_chin: int,
    y_crown: int,
    half_w: int = 5,
    half_d: int = 4,
    skin_main: str = "skin_warm",
    skin_hi: str = "skin_base",
    skin_shd: str = "skin_shadow",
    blush: str | None = "cheek_blush",
    eye_y: int | None = None,
    iris_col: str = "roast_ink",
    brow_col: str | None = None,
    ear_y: int | None = None,
) -> None:
    """Sculpt a clean JRPG voxel head + neck socket plug + crisp readable eyes."""
    # Neck cylinder + deep socket plug extending down into upper chest
    head.fill_chamfer_box(-1, 1, y_neck, y_chin, -1, 1, skin_shd, bevel_xz=False)
    head.add_plug_sphere(0.0, y_neck - 0.5, 0.0, 1.5, skin_shd)

    # Rounded skull/face box (11 x H x 9 default)
    head.fill_chamfer_box(
        -half_w,
        half_w,
        y_chin,
        y_crown,
        -half_d,
        half_d,
        skin_main,
        bevel_xz=True,
        bevel_top=True,
        bevel_bottom=True,
    )
    # Tapered jaw shading + nose bridge highlight
    for dx in range(-half_w + 1, half_w):
        head.set(dx, y_chin, half_d - 1, skin_shd)
        if abs(dx) <= 1:
            head.set(dx, y_chin, half_d, skin_shd)
    # Subtle forehead/cheek warmth
    head.fill_box(-2, y_chin + 2, half_d, 2, y_chin + 3, half_d, skin_hi)

    # Side ears
    ey_ear = ear_y if ear_y is not None else (y_chin + 3)
    for y in range(ey_ear, ey_ear + 3):
        head.set_sym(half_w + 1, y, 0, skin_shd if y == ey_ear else skin_main)

    # Expressive wide-awake 2x2 eyes: bright ivory sclera on outer column, iris + crisp pupil on inner column
    ey = eye_y if eye_y is not None else (y_chin + 3)
    for dy in range(2):
        head.set_sym(3, ey + dy, half_d, "ivory_bone")
        head.set_sym(2, ey + dy, half_d, iris_col)
    head.set_sym(2, ey + 1, half_d, "roast_ink")
    # Subtle smile line
    head.set(0, y_chin + 1, half_d, skin_shd)

    if blush is not None:
        head.set_sym(4, ey - 1, half_d, blush)

    if brow_col is not None:
        head.set_sym(3, ey + 2, half_d, brow_col)
        head.set_sym(2, ey + 2, half_d, brow_col)


def sculpt_humanoid_leg_pair(
    upper_l: VoxelPart,
    lower_l: VoxelPart,
    upper_r: VoxelPart,
    lower_r: VoxelPart,
    *,
    hip_x: int = 3,
    hip_y: int = 13,
    knee_y: int = 7,
    boot_h: int = 5,
    thigh_col: str = "steel_dark",
    shin_col: str = "steel_dark",
    boot_col: str = "oak_mid",
    cuff_col: str = "oak_light",
    sole_col: str = "umber_shadow",
    toe_strap_col: str | None = None,
    knee_pad_col: str | None = None,
    half_w: int = 1,
) -> None:
    """Sculpt left leg (+X) with overlapping hip & knee plugs, then mirror cleanly to right leg (-X)."""
    # Upper leg (thigh): [knee_y .. hip_y - 1], plug up into pelvis & slightly into knee
    upper_l.fill_box(hip_x - half_w, knee_y, -1, hip_x + half_w, hip_y - 1, 1, thigh_col)
    upper_l.add_plug_sphere(float(hip_x), float(hip_y), 0.0, 1.5, thigh_col)
    upper_l.add_plug_sphere(float(hip_x), float(knee_y), 0.0, 1.35, knee_pad_col or thigh_col)
    if knee_pad_col is not None:
        for dx in range(hip_x - half_w, hip_x + half_w + 1):
            upper_l.set(dx, knee_y, 2, knee_pad_col)
            upper_l.set(dx, knee_y + 1, 2, knee_pad_col)

    # Lower leg (shin + cuffed boot): [0 .. knee_y - 1], plug up into knee
    lower_l.add_plug_sphere(float(hip_x), float(knee_y), 0.0, 1.45, shin_col)
    for y in range(0, knee_y):
        if y < boot_h:
            col = sole_col if y == 0 else (cuff_col if y == boot_h - 1 else boot_col)
            z_front = 2 if y <= 2 else 1
            for dx in range(hip_x - half_w, hip_x + half_w + 1):
                for dz in range(-1, z_front + 1):
                    c_use = col
                    if toe_strap_col is not None and y == 1 and dz == 2:
                        c_use = toe_strap_col
                    lower_l.set(dx, y, dz, c_use)
            if y == boot_h - 1:
                lower_l.set(hip_x, y, 2, cuff_col)
        else:
            for dx in range(hip_x - half_w, hip_x + half_w + 1):
                for dz in range(-1, 2):
                    lower_l.set(dx, y, dz, shin_col)

    upper_r.mirror_part_from(upper_l)
    lower_r.mirror_part_from(lower_l)


def sculpt_humanoid_arm_pair(
    upper_l: VoxelPart,
    lower_l: VoxelPart,
    upper_r: VoxelPart,
    lower_r: VoxelPart,
    *,
    arm_x: int = 6,
    shoulder_y: int = 23,
    elbow_y: int = 18,
    hand_y: int = 13,
    sleeve_col: str = "royal_navy",
    pauldron_col: str | None = None,
    pauldron_trim_col: str | None = None,
    forearm_col: str = "ivory_bone",
    cuff_col: str | None = "oak_mid",
    bracer_col: str | None = None,
    hand_col: str = "skin_warm",
    arm_depth_radius: int = 1,
) -> None:
    """Sculpt left arm (+X) with shoulder & elbow overlapping joint socket plugs, then mirror to right arm (-X)."""
    # Upper arm: [elbow_y .. shoulder_y], plug at shoulder & elbow (stays inside arm outer width)
    upper_l.fill_box(arm_x - 1, elbow_y, -arm_depth_radius, arm_x, shoulder_y, arm_depth_radius, sleeve_col)
    upper_l.add_plug_sphere(float(arm_x) - 0.5, float(shoulder_y), 0.0, 1.15, sleeve_col)
    upper_l.add_plug_sphere(float(arm_x) - 0.5, float(elbow_y), 0.0, 1.15, sleeve_col)

    if pauldron_col is not None:
        upper_l.fill_chamfer_box(
            arm_x - 2,
            arm_x + 1,
            shoulder_y - 2,
            shoulder_y + 1,
            -2,
            2,
            pauldron_col,
            bevel_xz=True,
            bevel_top=True,
        )
        if pauldron_trim_col is not None:
            for dz in (-1, 0, 1):
                upper_l.set(arm_x + 1, shoulder_y - 2, dz, pauldron_trim_col)
            upper_l.set(arm_x, shoulder_y - 2, 2, pauldron_trim_col)
            upper_l.set(arm_x, shoulder_y - 2, -2, pauldron_trim_col)

    # Lower arm + wrist cuff + hand: [hand_y .. elbow_y - 1], plug up into elbow
    lower_l.add_plug_sphere(float(arm_x) - 0.5, float(elbow_y), 0.0, 1.15, forearm_col)
    for y in range(hand_y, elbow_y):
        if y <= hand_y + 1:
            col = hand_col
        elif cuff_col is not None and y == hand_y + 2:
            col = cuff_col
        elif bracer_col is not None and y <= hand_y + 3:
            col = bracer_col
        else:
            col = forearm_col
        for dx in (arm_x - 1, arm_x):
            for dz in range(-arm_depth_radius, arm_depth_radius + 1):
                lower_l.set(dx, y, dz, col)

    upper_r.mirror_part_from(upper_l)
    lower_r.mirror_part_from(lower_l)


def build_aren_gltf_animations(char: ModularVoxelCharacter) -> list[dict[str, Any]]:
    """Build 7 non-empty glTF node animations on Aren's Part_* nodes for audit_voxel_assets.py & legacy fallback."""

    def q(rx: float = 0.0, ry: float = 0.0, rz: float = 0.0) -> list[float]:
        return _quat_from_euler_xyz(rx, ry, rz)

    torso_base_y = char.parts["Part_torso"].pivot_vox[1] * char.voxel_size_m

    def t_off(dy: float = 0.0, dz: float = 0.0) -> list[float]:
        return [0.0, round(torso_base_y + dy, 6), round(dz, 6)]

    # Helper to construct clean keyframe tracks
    def make_anim(
        name: str,
        times: list[float],
        keyframes: dict[str, list[list[float]]],
        translation_keys: list[list[float]] | None = None,
    ) -> dict[str, Any]:
        tracks: list[dict[str, Any]] = []
        for pname, rots in keyframes.items():
            tracks.append({"part": pname, "path": "rotation", "times": times, "values": rots})
        if translation_keys is not None:
            tracks.append({"part": "Part_torso", "path": "translation", "times": times, "values": translation_keys})
        return {"name": name, "tracks": tracks}

    idle_t = [0.0, 0.50, 1.00]
    idle = make_anim(
        "idle",
        idle_t,
        {
            "Part_torso": [q(2, 0, 0), q(4, 0, 0), q(2, 0, 0)],
            "Part_head": [q(-2, 0, 0), q(1, 0, 0), q(-2, 0, 0)],
            "Part_upper_arm_l": [q(4, 0, 8), q(8, 0, 10), q(4, 0, 8)],
            "Part_lower_arm_l": [q(-16, 0, 0), q(-22, 0, 0), q(-16, 0, 0)],
            "Part_upper_arm_r": [q(-10, 0, -8), q(-6, 0, -10), q(-10, 0, -8)],
            "Part_lower_arm_r": [q(-28, 0, 0), q(-34, 0, 0), q(-28, 0, 0)],
            "Part_upper_leg_l": [q(-2, 0, 0), q(-2, 0, 0), q(-2, 0, 0)],
            "Part_lower_leg_l": [q(4, 0, 0), q(4, 0, 0), q(4, 0, 0)],
            "Part_upper_leg_r": [q(2, 0, 0), q(2, 0, 0), q(2, 0, 0)],
            "Part_lower_leg_r": [q(4, 0, 0), q(4, 0, 0), q(4, 0, 0)],
        },
        [t_off(0.0), t_off(0.014), t_off(0.0)],
    )

    walk_t = [0.0, 0.25, 0.50, 0.75, 1.00]
    walk = make_anim(
        "walk",
        walk_t,
        {
            "Part_torso": [q(6, -4, 0), q(7, 0, 0), q(6, 4, 0), q(7, 0, 0), q(6, -4, 0)],
            "Part_head": [q(-4, 4, 0), q(-4, 0, 0), q(-4, -4, 0), q(-4, 0, 0), q(-4, 4, 0)],
            "Part_upper_leg_l": [q(-32, 0, 0), q(0, 0, 0), q(28, 0, 0), q(-18, 0, 0), q(-32, 0, 0)],
            "Part_lower_leg_l": [q(18, 0, 0), q(8, 0, 0), q(24, 0, 0), q(56, 0, 0), q(18, 0, 0)],
            "Part_upper_leg_r": [q(28, 0, 0), q(-18, 0, 0), q(-32, 0, 0), q(0, 0, 0), q(28, 0, 0)],
            "Part_lower_leg_r": [q(24, 0, 0), q(56, 0, 0), q(18, 0, 0), q(8, 0, 0), q(24, 0, 0)],
            "Part_upper_arm_l": [q(28, 0, 8), q(0, 0, 8), q(-30, 0, 8), q(0, 0, 8), q(28, 0, 8)],
            "Part_lower_arm_l": [q(-22, 0, 0), q(-32, 0, 0), q(-48, 0, 0), q(-32, 0, 0), q(-22, 0, 0)],
            "Part_upper_arm_r": [q(-30, 0, -8), q(0, 0, -8), q(28, 0, -8), q(0, 0, -8), q(-30, 0, -8)],
            "Part_lower_arm_r": [q(-48, 0, 0), q(-32, 0, 0), q(-22, 0, 0), q(-32, 0, 0), q(-48, 0, 0)],
        },
        [t_off(-0.02), t_off(0.02), t_off(-0.02), t_off(0.02), t_off(-0.02)],
    )

    atk_t = [0.0, 0.22, 0.45, 0.85]
    attack = make_anim(
        "attack",
        atk_t,
        {
            "Part_torso": [q(4, 0, 0), q(-8, -28, 0), q(22, 26, 0), q(4, 0, 0)],
            "Part_head": [q(0, 0, 0), q(4, 18, 0), q(-10, -16, 0), q(0, 0, 0)],
            "Part_upper_arm_r": [q(-15, 0, -10), q(-125, -18, -18), q(32, 22, -10), q(-15, 0, -10)],
            "Part_lower_arm_r": [q(-28, 0, 0), q(-48, 0, 0), q(-12, 0, 0), q(-28, 0, 0)],
            "Part_weapon_r": [q(0, 0, 0), q(-20, 0, 0), q(42, 0, 0), q(0, 0, 0)],
            "Part_upper_arm_l": [q(8, 0, 10), q(25, 0, 22), q(-28, 0, 16), q(8, 0, 10)],
            "Part_lower_arm_l": [q(-20, 0, 0), q(-45, 0, 0), q(-35, 0, 0), q(-20, 0, 0)],
            "Part_upper_leg_l": [q(-6, 0, 0), q(-14, 0, 0), q(-36, 0, 0), q(-6, 0, 0)],
            "Part_lower_leg_l": [q(12, 0, 0), q(26, 0, 0), q(48, 0, 0), q(12, 0, 0)],
            "Part_upper_leg_r": [q(6, 0, 0), q(16, 0, 0), q(28, 0, 0), q(6, 0, 0)],
            "Part_lower_leg_r": [q(10, 0, 0), q(18, 0, 0), q(22, 0, 0), q(10, 0, 0)],
        },
        [t_off(0.0, 0.0), t_off(-0.02, -0.04), t_off(-0.04, 0.14), t_off(0.0, 0.0)],
    )

    hit_t = [0.0, 0.16, 0.55]
    hit = make_anim(
        "hit",
        hit_t,
        {
            "Part_torso": [q(0, 0, 0), q(-22, 10, -8), q(0, 0, 0)],
            "Part_head": [q(0, 0, 0), q(-18, -8, 6), q(0, 0, 0)],
            "Part_upper_arm_l": [q(6, 0, 8), q(-35, 0, 32), q(6, 0, 8)],
            "Part_lower_arm_l": [q(-20, 0, 0), q(-55, 0, 0), q(-20, 0, 0)],
            "Part_upper_arm_r": [q(-8, 0, -8), q(-28, 0, -34), q(-8, 0, -8)],
            "Part_lower_arm_r": [q(-24, 0, 0), q(-48, 0, 0), q(-24, 0, 0)],
        },
        [t_off(0.0, 0.0), t_off(-0.03, -0.08), t_off(0.0, 0.0)],
    )

    jump_t = [0.0, 0.30, 0.65]
    jump = make_anim(
        "jump",
        jump_t,
        {
            "Part_torso": [q(16, 0, 0), q(12, 0, -6), q(8, 0, 0)],
            "Part_head": [q(-12, 0, 0), q(-10, 0, 4), q(-6, 0, 0)],
            "Part_upper_leg_l": [q(-34, 0, 0), q(-78, 0, 0), q(-42, 0, 0)],
            "Part_lower_leg_l": [q(62, 0, 0), q(102, 0, 0), q(56, 0, 0)],
            "Part_upper_leg_r": [q(-28, 0, 0), q(26, 0, 0), q(10, 0, 0)],
            "Part_lower_leg_r": [q(54, 0, 0), q(48, 0, 0), q(32, 0, 0)],
            "Part_upper_arm_l": [q(22, 0, 14), q(-124, 0, 22), q(-76, 0, 18)],
            "Part_lower_arm_l": [q(-32, 0, 0), q(-24, 0, 0), q(-28, 0, 0)],
            "Part_upper_arm_r": [q(24, 0, -14), q(48, 0, -24), q(28, 0, -16)],
            "Part_lower_arm_r": [q(-28, 0, 0), q(-22, 0, 0), q(-24, 0, 0)],
        },
        [t_off(-0.07, 0.0), t_off(0.08, 0.0), t_off(0.02, 0.0)],
    )

    climb_t = [0.0, 0.40, 0.80]
    climb = make_anim(
        "climb",
        climb_t,
        {
            "Part_torso": [q(14, -4, 0), q(14, 4, 0), q(14, -4, 0)],
            "Part_head": [q(-22, 0, 0), q(-22, 0, 0), q(-22, 0, 0)],
            "Part_upper_arm_l": [q(-128, 0, 12), q(-36, 0, 10), q(-128, 0, 12)],
            "Part_lower_arm_l": [q(-22, 0, 0), q(-68, 0, 0), q(-22, 0, 0)],
            "Part_upper_arm_r": [q(-36, 0, -10), q(-128, 0, -12), q(-36, 0, -10)],
            "Part_lower_arm_r": [q(-68, 0, 0), q(-22, 0, 0), q(-68, 0, 0)],
            "Part_upper_leg_l": [q(-16, 0, 0), q(-92, 0, 0), q(-16, 0, 0)],
            "Part_lower_leg_l": [q(24, 0, 0), q(108, 0, 0), q(24, 0, 0)],
            "Part_upper_leg_r": [q(-92, 0, 0), q(-16, 0, 0), q(-92, 0, 0)],
            "Part_lower_leg_r": [q(108, 0, 0), q(24, 0, 0), q(108, 0, 0)],
        },
        [t_off(0.02, -0.02), t_off(0.07, -0.02), t_off(0.02, -0.02)],
    )

    glide_t = [0.0, 0.50, 1.00]
    glide = make_anim(
        "glide",
        glide_t,
        {
            "Part_torso": [q(20, 0, 0), q(22, 0, 0), q(20, 0, 0)],
            "Part_head": [q(-14, 0, 0), q(-16, 0, 0), q(-14, 0, 0)],
            "Part_upper_arm_l": [q(-136, 0, 16), q(-136, 0, 16), q(-136, 0, 16)],
            "Part_lower_arm_l": [q(-24, 0, 0), q(-24, 0, 0), q(-24, 0, 0)],
            "Part_upper_arm_r": [q(-136, 0, -16), q(-136, 0, -16), q(-136, 0, -16)],
            "Part_lower_arm_r": [q(-24, 0, 0), q(-24, 0, 0), q(-24, 0, 0)],
            "Part_upper_leg_l": [q(24, 0, 0), q(32, 0, 0), q(24, 0, 0)],
            "Part_lower_leg_l": [q(38, 0, 0), q(50, 0, 0), q(38, 0, 0)],
            "Part_upper_leg_r": [q(32, 0, 0), q(24, 0, 0), q(32, 0, 0)],
            "Part_lower_leg_r": [q(50, 0, 0), q(38, 0, 0), q(50, 0, 0)],
        },
        [t_off(0.0, 0.0), t_off(0.01, 0.0), t_off(0.0, 0.0)],
    )

    return [idle, walk, attack, hit, jump, climb, glide]
