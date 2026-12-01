#!/usr/bin/env python3
"""Shared Voxel Mesh Core for Windbell Hamlet Round 11 (Style Guide v5).

Provides:
  - Fixed 56-color warm miniature palette loading & perceptual quantization
  - 8x8 lossless NEAREST palette PNG generation & embedding
  - 6-neighbor exposed face culling + 4-level vertex Cavity AO (with quad diagonal flip)
  - Coplanar Greedy Meshing (merges adjacent quads sharing exact palette_id + 4 corner AO)
  - Standard glTF 2.0 binary (.glb) export with POSITION, NORMAL, TEXCOORD_0, COLOR_0, INDICES
  - .meta.json generation & binary .glb verification
"""

from __future__ import annotations

import json
import math
import struct
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image


TOOLS_DIR = Path(__file__).resolve().parent
PALETTE_JSON_PATH = TOOLS_DIR / "palette_v5.json"
VOXEL_SIZE_M = 0.04
AO_LEVELS = np.array([1.00, 0.87, 0.74, 0.60], dtype=np.float32)

# Face definitions matching Godot (+X right, +Y up, +Z front), verified CCW from outside:
# (dir_normal, u_axis_idx, v_axis_idx, w_axis_idx, u_dir, v_dir, w_sign, corner_u_signs, corner_v_signs)
# Specifically, each face has fixed (nrm, u_axis, v_axis, corner_offsets, corner_uv_signs)
# Cross product (c1 - c0) x (c2 - c0) strictly equals nrm.
FACE_DEFS: list[
    tuple[
        tuple[int, int, int],
        tuple[int, int, int],
        tuple[int, int, int],
        list[tuple[int, int, int]],
        list[tuple[int, int]],
    ]
] = [
    (
        (1, 0, 0),
        (0, 1, 0),
        (0, 0, 1),
        [(1, 0, 0), (1, 1, 0), (1, 1, 1), (1, 0, 1)],
        [(-1, -1), (1, -1), (1, 1), (-1, 1)],
    ),
    (
        (-1, 0, 0),
        (0, 1, 0),
        (0, 0, 1),
        [(0, 0, 1), (0, 1, 1), (0, 1, 0), (0, 0, 0)],
        [(-1, 1), (1, 1), (1, -1), (-1, -1)],
    ),
    (
        (0, 1, 0),
        (1, 0, 0),
        (0, 0, 1),
        [(0, 1, 0), (0, 1, 1), (1, 1, 1), (1, 1, 0)],
        [(-1, -1), (-1, 1), (1, 1), (1, -1)],
    ),
    (
        (0, -1, 0),
        (1, 0, 0),
        (0, 0, 1),
        [(0, 0, 1), (0, 0, 0), (1, 0, 0), (1, 0, 1)],
        [(-1, 1), (-1, -1), (1, -1), (1, 1)],
    ),
    (
        (0, 0, 1),
        (1, 0, 0),
        (0, 1, 0),
        [(0, 0, 1), (1, 0, 1), (1, 1, 1), (0, 1, 1)],
        [(-1, -1), (1, -1), (1, 1), (-1, 1)],
    ),
    (
        (0, 0, -1),
        (1, 0, 0),
        (0, 1, 0),
        [(1, 0, 0), (0, 0, 0), (0, 1, 0), (1, 1, 0)],
        [(1, -1), (-1, -1), (-1, 1), (1, 1)],
    ),
]


def srgb_to_linear(c: np.ndarray) -> np.ndarray:
    """Convert [0, 1] sRGB floats to linear RGB per glTF 2.0 specification."""
    c = np.clip(c, 0.0, 1.0).astype(np.float32)
    return np.where(c <= 0.04045, c / 12.92, np.power((c + 0.055) / 1.055, 2.4)).astype(np.float32)


def srgb_to_lab(rgb_u8: np.ndarray) -> np.ndarray:
    """Convert uint8 RGB (..., 3) to CIE Lab (float32) using pure NumPy."""
    rgb = np.asarray(rgb_u8, dtype=np.float32) / 255.0
    lin = srgb_to_linear(rgb)
    # sRGB D65 -> XYZ
    mat = np.array(
        [
            [0.4124564, 0.3575761, 0.1804375],
            [0.2126729, 0.7151522, 0.0721750],
            [0.0193339, 0.1191920, 0.9503041],
        ],
        dtype=np.float32,
    )
    xyz = lin @ mat.T
    xyz_ref = np.array([0.95047, 1.00000, 1.08883], dtype=np.float32)
    scaled = xyz / xyz_ref
    eps = 216.0 / 24389.0
    kappa = 24389.0 / 27.0
    f = np.where(scaled > eps, np.cbrt(np.maximum(scaled, 0.0)), (kappa * scaled + 16.0) / 116.0)
    L = 116.0 * f[..., 1] - 16.0
    a = 500.0 * (f[..., 0] - f[..., 1])
    b = 200.0 * (f[..., 1] - f[..., 2])
    return np.stack([L, a, b], axis=-1).astype(np.float32)


class PaletteV5:
    """Loaded 56-color palette with fast Lab lookup and 8x8 PNG texture bytes."""

    def __init__(self, json_path: Path = PALETTE_JSON_PATH) -> None:
        doc = json.loads(json_path.read_text(encoding="utf-8"))
        self.voxel_size_m: float = float(doc.get("voxel_size_m", VOXEL_SIZE_M))
        self.entries: list[dict[str, Any]] = doc["colors"]
        self.count: int = len(self.entries)
        self.rgb_u8 = np.array([e["rgb"] for e in self.entries], dtype=np.uint8)
        self.lab = srgb_to_lab(self.rgb_u8)
        self.name_to_id: dict[str, int] = {str(e["name"]): int(e["id"]) for e in self.entries}
        self.hex_to_id: dict[str, int] = {str(e["hex"]).upper(): int(e["id"]) for e in self.entries}

        # Build 8x8 RGBA PNG buffer (white unused cells -> dark ink fallback)
        tex = np.zeros((8, 8, 4), dtype=np.uint8)
        tex[:, :, 3] = 255
        for idx in range(64):
            r = idx // 8
            c = idx % 8
            if idx < self.count:
                tex[r, c, :3] = self.rgb_u8[idx]
            else:
                tex[r, c, :3] = self.rgb_u8[0]
        self.tex_arr = tex

    def id_of(self, name_or_id: str | int) -> int:
        if isinstance(name_or_id, int):
            if 0 <= name_or_id < self.count:
                return name_or_id
            raise KeyError(f"Palette index out of range: {name_or_id}")
        key = str(name_or_id)
        if key in self.name_to_id:
            return self.name_to_id[key]
        up = key.upper()
        if up in self.hex_to_id:
            return self.hex_to_id[up]
        raise KeyError(f"Unknown palette color: {name_or_id}")

    def uv_of(self, pid: int) -> tuple[float, float]:
        r = pid // 8
        c = pid % 8
        return ((c + 0.5) / 8.0, (r + 0.5) / 8.0)

    def quantize_rgb(self, rgb_u8: np.ndarray, *, preserve_dark_threshold: float = 0.0) -> np.ndarray:
        """Map (..., 3) uint8 RGB pixels to nearest palette indices [0..count-1] in CIE Lab."""
        flat = np.asarray(rgb_u8, dtype=np.uint8).reshape(-1, 3)
        if flat.shape[0] == 0:
            return np.zeros((0,), dtype=np.int16)
        lab_in = srgb_to_lab(flat)
        # Squared deltaE76 in Lab
        diff = lab_in[:, None, :] - self.lab[None, :, :]
        dist2 = np.sum(diff * diff, axis=2)
        if preserve_dark_threshold > 0.0:
            # Penalize bright palette candidates when input pixel is genuinely dark (eyes/cavities)
            luma_in = 0.299 * flat[:, 0] + 0.587 * flat[:, 1] + 0.114 * flat[:, 2]
            dark_mask = luma_in < preserve_dark_threshold
            if np.any(dark_mask):
                luma_pal = 0.299 * self.rgb_u8[:, 0] + 0.587 * self.rgb_u8[:, 1] + 0.114 * self.rgb_u8[:, 2]
                bright_pal = luma_pal > 95.0
                dist2[np.ix_(dark_mask, bright_pal)] += 5000.0
        idx = np.argmin(dist2, axis=1).astype(np.int16)
        return idx.reshape(rgb_u8.shape[:-1])

    def write_palette_png(self, out_path: Path) -> Path:
        out_path.parent.mkdir(parents=True, exist_ok=True)
        Image.fromarray(self.tex_arr, mode="RGBA").save(out_path, "PNG")
        return out_path

    def get_png_bytes(self) -> bytes:
        import io
        buf = io.BytesIO()
        Image.fromarray(self.tex_arr, mode="RGBA").save(buf, "PNG")
        return buf.getvalue()


def load_palette(json_path: Path = PALETTE_JSON_PATH) -> PaletteV5:
    return PaletteV5(json_path)


def extract_greedy_voxel_mesh(
    vox_idx: np.ndarray,
    palette: PaletteV5,
    *,
    voxel_size_m: float = VOXEL_SIZE_M,
    origin_voxel: tuple[float, float, float] | None = None,
    greedy: bool = True,
) -> dict[str, Any]:
    """Extract exposed faces with 4-level Cavity AO and optional coplanar Greedy Meshing.

    Args:
        vox_idx: int16/int32 array of shape (W, H, D) where < 0 is empty and 0..N-1 is palette ID.
        palette: PaletteV5 instance.
        voxel_size_m: physical voxel edge length (0.04m default).
        origin_voxel: (ox, oy, oz) in voxel coordinates mapped to (0, 0, 0) meters.
                      Defaults to (W/2, 0.0, D/2) so bottom rests cleanly at y=0.
        greedy: merge adjacent exposed quads sharing the exact same palette_id and 4-corner AO signature.
    """
    w, h, d = vox_idx.shape
    occ = vox_idx >= 0
    if not np.any(occ):
        raise RuntimeError("Cannot extract voxel mesh from empty grid.")

    if origin_voxel is None:
        origin_voxel = (w * 0.5, 0.0, d * 0.5)
    ox, oy, oz = origin_voxel

    occ_p = np.pad(occ, 1, mode="constant", constant_values=False)

    positions: list[np.ndarray] = []
    normals: list[np.ndarray] = []
    uvs: list[np.ndarray] = []
    colors_lin: list[np.ndarray] = []
    indices: list[np.ndarray] = []

    vert_base = 0
    quad_count = 0
    used_ids: set[int] = set()

    # Precompute UV LUT for palette entries
    uv_lut = np.array([palette.uv_of(i) for i in range(palette.count)], dtype=np.float32)
    rgb_lut_srgb = palette.rgb_u8.astype(np.float32) / 255.0

    # Axis indexing helper for greedy slicing
    dims = (w, h, d)

    for nrm, u_ax, v_ax, corners, uv_signs in FACE_DEFS:
        nx, ny, nz = nrm
        ux, uy, uz = u_ax
        vx, vy, vz = v_ax

        exposed = occ & (~occ_p[1 + nx : 1 + nx + w, 1 + ny : 1 + ny + h, 1 + nz : 1 + nz + d])
        if not np.any(exposed):
            continue

        xs, ys, zs = np.where(exposed)
        n_faces = int(xs.size)
        pids = vox_idx[xs, ys, zs].astype(np.int32)
        used_ids.update(int(p) for p in np.unique(pids))

        # Compute 4-level Cavity AO for each exposed voxel face (integer 0..3 per corner)
        px = xs + 1 + nx
        py = ys + 1 + ny
        pz = zs + 1 + nz
        ao_lvl = np.empty((n_faces, 4), dtype=np.uint8)
        for ci, (su, sv) in enumerate(uv_signs):
            s1 = occ_p[px + su * ux, py + su * uy, pz + su * uz].astype(np.int32)
            s2 = occ_p[px + sv * vx, py + sv * vy, pz + sv * vz].astype(np.int32)
            cr = occ_p[px + su * ux + sv * vx, py + su * uy + sv * vy, pz + su * uz + sv * vz].astype(np.int32)
            ao_lvl[:, ci] = np.where((s1 == 1) & (s2 == 1), 3, s1 + s2 + cr).astype(np.uint8)

        if not greedy:
            face_pos = np.empty((n_faces, 4, 3), dtype=np.float32)
            for ci, (cx_off, cy_off, cz_off) in enumerate(corners):
                face_pos[:, ci, 0] = (xs + cx_off - ox) * voxel_size_m
                face_pos[:, ci, 1] = (ys + cy_off - oy) * voxel_size_m
                face_pos[:, ci, 2] = (zs + cz_off - oz) * voxel_size_m

            face_ao_f = AO_LEVELS[ao_lvl]  # (N, 4)
            face_srgb = rgb_lut_srgb[pids]  # (N, 3)
            # Bake palette sRGB * AO into linear COLOR_0 so vertex color matches both textured & untextured workflows,
            # while TEXCOORD_0 points to the exact palette swatch (with AO multiplier or clean white/AO).
            # Wait: If GLTF uses baseColorTexture (palette PNG) * COLOR_0, multiplying COLOR_0 by palette color too
            # would square the color! Therefore:
            # When using TEXCOORD_0 -> baseColorTexture (palette PNG), COLOR_0 stores pure linear AO tint (ao_lin, ao_lin, ao_lin, 1.0)!
            # Let's check: Godot StandardMaterial3D multiplies albedo_texture * vertex_color.
            # So baseColorTexture = palette_v5_8x8.png (exact sRGB->linear by GPU sRGB sampler)
            # AND COLOR_0 = srgb_to_linear(AO_LEVELS[ao_lvl]) in white neutral grayscale (ao, ao, ao, 1.0)!
            # That keeps colors 100% EXACT to the 56 palette colors AND applies crisp 4-level Cavity AO!
            ao_lin = srgb_to_linear(face_ao_f)
            vert_rgba = np.stack([ao_lin, ao_lin, ao_lin, np.ones_like(ao_lin)], axis=-1).reshape(-1, 4)
            face_uv = np.repeat(uv_lut[pids][:, None, :], 4, axis=1).reshape(-1, 2)
            face_nrm = np.broadcast_to(np.array([nx, ny, nz], dtype=np.float32), (n_faces * 4, 3)).copy()

            flip_diag = (face_ao_f[:, 0] + face_ao_f[:, 2]) < (face_ao_f[:, 1] + face_ao_f[:, 3])
            base = vert_base + np.arange(n_faces, dtype=np.uint32) * 4
            tri_std = np.stack([base + 0, base + 1, base + 2, base + 0, base + 2, base + 3], axis=1)
            tri_flip = np.stack([base + 1, base + 2, base + 3, base + 1, base + 3, base + 0], axis=1)
            face_idx = np.where(flip_diag[:, None], tri_flip, tri_std).reshape(-1)

            positions.append(face_pos.reshape(-1, 3))
            normals.append(face_nrm)
            uvs.append(face_uv)
            colors_lin.append(vert_rgba)
            indices.append(face_idx)
            vert_base += n_faces * 4
            quad_count += n_faces
            continue

        # Greedy Meshing per constant-W slice along face normal axis
        w_axis = 0 if nx != 0 else (1 if ny != 0 else 2)
        u_axis = 0 if ux != 0 else (1 if uy != 0 else 2)
        v_axis = 0 if vx != 0 else (1 if vy != 0 else 2)

        nu = dims[u_axis]
        nv = dims[v_axis]
        nw = dims[w_axis]

        # Encode key = pid | (ao0<<8) | (ao1<<10) | (ao2<<12) | (ao3<<14) + 1 (0 means empty)
        keys_flat = (
            pids
            | (ao_lvl[:, 0].astype(np.int32) << 8)
            | (ao_lvl[:, 1].astype(np.int32) << 10)
            | (ao_lvl[:, 2].astype(np.int32) << 12)
            | (ao_lvl[:, 3].astype(np.int32) << 14)
        ) + 1

        coords = [xs, ys, zs]
        ws_arr = coords[w_axis]
        us_arr = coords[u_axis]
        vs_arr = coords[v_axis]

        # Group faces by w slice using sorting
        order = np.argsort(ws_arr, kind="stable")
        ws_sorted = ws_arr[order]
        us_sorted = us_arr[order]
        vs_sorted = vs_arr[order]
        keys_sorted = keys_flat[order]

        unique_w, split_idx = np.unique(ws_sorted, return_index=True)
        split_ends = list(split_idx[1:]) + [len(ws_sorted)]

        merged_rects: list[tuple[int, int, int, int, int, int]] = []  # (w_val, u0, v0, du, dv, key-1)
        slice_grid = np.zeros((nu, nv), dtype=np.int32)

        for idx_s, w_val in enumerate(unique_w.tolist()):
            i0 = int(split_idx[idx_s])
            i1 = int(split_ends[idx_s])
            slice_grid.fill(0)
            u_sub = us_sorted[i0:i1]
            v_sub = vs_sorted[i0:i1]
            k_sub = keys_sorted[i0:i1]
            slice_grid[u_sub, v_sub] = k_sub

            # Greedy 2D rectangle merge on (nu, nv)
            for iu in range(nu):
                row = slice_grid[iu]
                iv = 0
                while iv < nv:
                    k = int(row[iv])
                    if k == 0:
                        iv += 1
                        continue
                    # Expand along V
                    dv = 1
                    while iv + dv < nv and int(row[iv + dv]) == k:
                        dv += 1
                    # Expand along U while entire [iv : iv+dv] strip matches k
                    du = 1
                    while iu + du < nu:
                        if np.all(slice_grid[iu + du, iv : iv + dv] == k):
                            du += 1
                        else:
                            break
                    slice_grid[iu : iu + du, iv : iv + dv] = 0
                    merged_rects.append((w_val, iu, iv, du, dv, k - 1))
                    iv += dv

        m_n = len(merged_rects)
        if m_n == 0:
            continue

        rect_arr = np.array(merged_rects, dtype=np.int32)
        rw = rect_arr[:, 0]
        ru0 = rect_arr[:, 1]
        rv0 = rect_arr[:, 2]
        rdu = rect_arr[:, 3]
        rdv = rect_arr[:, 4]
        rkey = rect_arr[:, 5]

        m_pids = rkey & 0xFF
        m_ao0 = (rkey >> 8) & 0x3
        m_ao1 = (rkey >> 10) & 0x3
        m_ao2 = (rkey >> 12) & 0x3
        m_ao3 = (rkey >> 14) & 0x3
        m_ao_lvl = np.stack([m_ao0, m_ao1, m_ao2, m_ao3], axis=1)

        # Build corner world positions for each merged rectangle:
        # For each corner c_i with offsets (cx, cy, cz), axis w uses rw + c_w,
        # axis u uses ru0 + (rdu if c_u == 1 else 0), axis v uses rv0 + (rdv if c_v == 1 else 0).
        face_pos = np.empty((m_n, 4, 3), dtype=np.float32)
        origin_arr = (ox, oy, oz)
        for ci, corner in enumerate(corners):
            cw_off = corner[w_axis]
            cu_off = corner[u_axis]
            cv_off = corner[v_axis]

            coord_w = (rw + cw_off - origin_arr[w_axis]) * voxel_size_m
            coord_u = (ru0 + (rdu if cu_off else 0) - origin_arr[u_axis]) * voxel_size_m
            coord_v = (rv0 + (rdv if cv_off else 0) - origin_arr[v_axis]) * voxel_size_m

            face_pos[:, ci, w_axis] = coord_w
            face_pos[:, ci, u_axis] = coord_u
            face_pos[:, ci, v_axis] = coord_v

        face_ao_f = AO_LEVELS[m_ao_lvl]
        ao_lin = srgb_to_linear(face_ao_f)
        vert_rgba = np.stack([ao_lin, ao_lin, ao_lin, np.ones_like(ao_lin)], axis=-1).reshape(-1, 4)
        face_uv = np.repeat(uv_lut[m_pids][:, None, :], 4, axis=1).reshape(-1, 2)
        face_nrm = np.broadcast_to(np.array([nx, ny, nz], dtype=np.float32), (m_n * 4, 3)).copy()

        flip_diag = (face_ao_f[:, 0] + face_ao_f[:, 2]) < (face_ao_f[:, 1] + face_ao_f[:, 3])
        base = vert_base + np.arange(m_n, dtype=np.uint32) * 4
        tri_std = np.stack([base + 0, base + 1, base + 2, base + 0, base + 2, base + 3], axis=1)
        tri_flip = np.stack([base + 1, base + 2, base + 3, base + 1, base + 3, base + 0], axis=1)
        face_idx = np.where(flip_diag[:, None], tri_flip, tri_std).reshape(-1)

        positions.append(face_pos.reshape(-1, 3))
        normals.append(face_nrm)
        uvs.append(face_uv)
        colors_lin.append(vert_rgba)
        indices.append(face_idx)
        vert_base += m_n * 4
        quad_count += m_n

    if not positions:
        raise RuntimeError("Empty voxel mesh: 0 exposed faces.")

    pos_cat = np.concatenate(positions, axis=0).astype(np.float32)
    nrm_cat = np.concatenate(normals, axis=0).astype(np.float32)
    uv_cat = np.concatenate(uvs, axis=0).astype(np.float32)
    col_cat = np.concatenate(colors_lin, axis=0).astype(np.float32)
    idx_cat = np.concatenate(indices, axis=0).astype(np.uint32)

    return {
        "positions": pos_cat,
        "normals": nrm_cat,
        "uvs": uv_cat,
        "colors": col_cat,
        "indices": idx_cat,
        "quad_count": quad_count,
        "voxel_count": int(np.sum(occ)),
        "grid_dims": [int(w), int(h), int(d)],
        "voxel_size_m": float(voxel_size_m),
        "used_palette_indices": sorted(used_ids),
    }


def write_textured_voxel_glb(
    mesh_data: dict[str, Any],
    palette: PaletteV5,
    out_path: Path,
    node_name: str,
) -> dict[str, Any]:
    """Write a glTF 2.0 binary (.glb) with embedded 8x8 NEAREST palette PNG and linear AO COLOR_0."""
    pos = np.ascontiguousarray(mesh_data["positions"], dtype="<f4")
    nrm = np.ascontiguousarray(mesh_data["normals"], dtype="<f4")
    uv = np.ascontiguousarray(mesh_data["uvs"], dtype="<f4")
    col = np.ascontiguousarray(mesh_data["colors"], dtype="<f4")
    idx = np.ascontiguousarray(mesh_data["indices"], dtype="<u4")
    png_bytes = palette.get_png_bytes()

    bin_chunks = bytearray()
    bv_defs: list[dict[str, Any]] = []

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

    bv_pos = append_bv(pos.tobytes(), 34962)
    bv_nrm = append_bv(nrm.tobytes(), 34962)
    bv_uv = append_bv(uv.tobytes(), 34962)
    bv_col = append_bv(col.tobytes(), 34962)
    bv_idx = append_bv(idx.tobytes(), 34963)
    bv_img = append_bv(png_bytes, None)

    pos_min = [round(float(v), 6) for v in pos.min(axis=0).tolist()]
    pos_max = [round(float(v), 6) for v in pos.max(axis=0).tolist()]
    v_count = int(pos.shape[0])
    i_count = int(idx.shape[0])

    gltf_json: dict[str, Any] = {
        "asset": {"version": "2.0", "generator": "voxel_mesh_core.py (Windbell v5)"},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": [{"name": node_name, "mesh": 0}],
        "meshes": [
            {
                "name": node_name,
                "primitives": [
                    {
                        "attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2, "COLOR_0": 3},
                        "indices": 4,
                        "material": 0,
                        "mode": 4,
                    }
                ],
            }
        ],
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
        "textures": [
            {
                "sampler": 0,
                "source": 0,
            }
        ],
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
        "accessors": [
            {
                "bufferView": bv_pos,
                "componentType": 5126,
                "count": v_count,
                "type": "VEC3",
                "min": pos_min,
                "max": pos_max,
            },
            {
                "bufferView": bv_nrm,
                "componentType": 5126,
                "count": v_count,
                "type": "VEC3",
            },
            {
                "bufferView": bv_uv,
                "componentType": 5126,
                "count": v_count,
                "type": "VEC2",
            },
            {
                "bufferView": bv_col,
                "componentType": 5126,
                "count": v_count,
                "type": "VEC4",
            },
            {
                "bufferView": bv_idx,
                "componentType": 5125,
                "count": i_count,
                "type": "SCALAR",
            },
        ],
    }

    json_bytes = json.dumps(gltf_json, separators=(",", ":"), ensure_ascii=True).encode("utf-8")
    json_pad = (-len(json_bytes)) % 4
    if json_pad:
        json_bytes += b" " * json_pad

    total_len = 12 + 8 + len(json_bytes) + 8 + len(bin_chunks)
    header = struct.pack("<III", 0x46546C67, 2, total_len)
    json_hdr = struct.pack("<II", len(json_bytes), 0x4E4F534A)
    bin_hdr = struct.pack("<II", len(bin_chunks), 0x004E4942)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    with out_path.open("wb") as f:
        f.write(header)
        f.write(json_hdr)
        f.write(json_bytes)
        f.write(bin_hdr)
        f.write(bin_chunks)

    return validate_voxel_glb(out_path, expected_palette=palette)


def validate_voxel_glb(glb_path: Path, expected_palette: PaletteV5 | None = None) -> dict[str, Any]:
    """Verify binary glTF integrity, outward CCW normals, and palette UV conformance."""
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
    prim = doc["meshes"][0]["primitives"][0]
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

    if not (np.all(np.isfinite(pos)) and np.all(np.isfinite(nrm))):
        raise ValueError(f"Non-finite vertex attribute in {glb_path}")
    if int(idx.max()) >= pos.shape[0]:
        raise ValueError(f"Index out of range in {glb_path}")

    tris = idx.reshape(-1, 3)
    v0 = pos[tris[:, 0]]
    v1 = pos[tris[:, 1]]
    v2 = pos[tris[:, 2]]
    face_cross = np.cross(v1 - v0, v2 - v0)
    cross_norm = face_cross / np.maximum(np.linalg.norm(face_cross, axis=1, keepdims=True), 1e-8)
    tri_nrm = nrm[tris[:, 0]]
    dots = np.sum(cross_norm * tri_nrm, axis=1)
    if float(dots.min()) < 0.99:
        raise ValueError(f"Inverted winding detected in {glb_path}: min dot={float(dots.min()):.4f}")

    out_of_palette = 0
    if "TEXCOORD_0" in attrs and expected_palette is not None:
        a_uv = accs[attrs["TEXCOORD_0"]]
        bv_uv = bvs[a_uv["bufferView"]]
        uv = np.frombuffer(buf, dtype="<f4", count=a_uv["count"] * 2, offset=bv_uv["byteOffset"]).reshape(-1, 2)
        cols = np.rint(uv[:, 0] * 8.0 - 0.5).astype(np.int32)
        rows = np.rint(uv[:, 1] * 8.0 - 0.5).astype(np.int32)
        pids = rows * 8 + cols
        bad = (cols < 0) | (cols >= 8) | (rows < 0) | (rows >= 8) | (pids < 0) | (pids >= expected_palette.count)
        out_of_palette = int(np.sum(bad))

    return {
        "vertices": int(pos.shape[0]),
        "triangles": int(tris.shape[0]),
        "min": [round(float(x), 4) for x in pos.min(axis=0).tolist()],
        "max": [round(float(x), 4) for x in pos.max(axis=0).tolist()],
        "out_of_palette": out_of_palette,
    }


def build_and_export_voxel_glb(
    vox_idx: np.ndarray,
    out_glb_path: Path,
    node_name: str,
    *,
    palette: PaletteV5 | None = None,
    voxel_size_m: float = VOXEL_SIZE_M,
    origin_voxel: tuple[float, float, float] | None = None,
    greedy: bool = True,
    extra_meta: dict[str, Any] | None = None,
) -> dict[str, Any]:
    """Convenience helper: extract mesh + write GLB + write companion .meta.json."""
    if palette is None:
        palette = load_palette()
    mesh_data = extract_greedy_voxel_mesh(
        vox_idx,
        palette,
        voxel_size_m=voxel_size_m,
        origin_voxel=origin_voxel,
        greedy=greedy,
    )
    stats = write_textured_voxel_glb(mesh_data, palette, out_glb_path, node_name)
    meta = {
        "id": node_name,
        "glb_file": out_glb_path.name,
        "voxel_size_m": float(voxel_size_m),
        "grid_dims": mesh_data["grid_dims"],
        "voxel_count": mesh_data["voxel_count"],
        "quad_count": mesh_data["quad_count"],
        "used_palette_indices": mesh_data["used_palette_indices"],
        "mesh_stats": stats,
        "aabb_min": stats["min"],
        "aabb_max": stats["max"],
        "size_m": [
            round(stats["max"][0] - stats["min"][0], 4),
            round(stats["max"][1] - stats["min"][1], 4),
            round(stats["max"][2] - stats["min"][2], 4),
        ],
    }
    if extra_meta:
        meta.update(extra_meta)
    meta_path = out_glb_path.with_suffix(".meta.json")
    meta_path.write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")
    return meta
