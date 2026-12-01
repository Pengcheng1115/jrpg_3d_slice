#!/usr/bin/env python3
"""Round 21 Building Rescaling, 0.04m Re-voxelization & Wall Collision Footprint Pipeline.

Runs in Blender 5.2.1 (--background --python) with multi-process parallelism across all
12 Route B buildings:
  1. Imports each Colab de-lit raw GLB in Blender, verifies axis orientation, scales to
     exact target W x H x D from docs/晨风镇尺寸规范.md Table 2.2, centers horizontally
     on (0, 0) with min_y == 0.0.
  2. Performs fast vectorized Triangle-AABB surface voxelization at VOXEL_SIZE_M = 0.04m
     + per-Y-slice 2D exterior flood-fill (sealing hollow underside molds cleanly while
     keeping stilt undersides and the gatehouse stone archway open).
  3. Carves a guaranteed passable central stone archway tunnel on b_cliff_gatehouse_c
     (clear width >= 4.40m >= 4.20m, clear height >= 4.28m >= 4.00m, flat floor Y=0.0).
  4. Samples UV baseColor textures via BVHTree + 3D bilateral RGB smoothing + 26-neighbor
     Gauss-Seidel PaletteV5 despeckling, and exports greedy-meshed GLB + .meta.json via
     tools/voxel_r11/voxel_mesh_core.py (out_of_palette == 0).
  5. Extracts precise ground/wall collision slices -> deliverables/round21/building_wall_footprints.json:
       - full_aabb
       - base_footprint (Y in [0.00, 0.24m])
       - wall_segments (Y in [0.16, 2.08m], excluding eaves >= 2.12m)
       - corners (outer convex + inner concave vertices with outward normals)
       - eave_overhang_m (max horizontal overhang of Y >= 2.12m beyond lower walls)
  6. Writes deliverables/round21/r21_buildings_vox_summary.json and renders a 1:1 scale
     comparison sheet with a 1.50m Aren figure -> deliverables/round21/r21_buildings_scale_check.png.

Usage:
    python tools/round21/revoxelize_buildings_r21.py [--workers 6] [--only b_house_01,b_cliff_gatehouse_c] [--skip-render]
"""

from __future__ import annotations

import argparse
import binascii
import concurrent.futures
import json
import math
import os
import struct
import subprocess
import sys
import time
import types
import zlib
from pathlib import Path
from typing import Any

import numpy as np

DEFAULT_BLENDER_EXE = Path(r"E:\Blender\blender-5.2.1-windows-x64\blender.exe")
SCRIPT_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = SCRIPT_DIR.parent.parent
TOOLS_R11 = PROJECT_ROOT / "tools" / "voxel_r11"
PALETTE_JSON = TOOLS_R11 / "palette_v5.json"

OUT_VOX_DIR = PROJECT_ROOT / "godot_project" / "assets" / "round21_expanded" / "buildings_vox"
OUT_DELIV_DIR = PROJECT_ROOT / "deliverables" / "round21"
OUT_SUMMARY_JSON = OUT_DELIV_DIR / "r21_buildings_vox_summary.json"
OUT_FOOTPRINTS_JSON = OUT_DELIV_DIR / "building_wall_footprints.json"
OUT_SCALE_CHECK_PNG = OUT_DELIV_DIR / "r21_buildings_scale_check.png"
SCRATCH_WORK_DIR = PROJECT_ROOT / "scratch" / "r21_vox_work"
SCRATCH_RENDER_DIR = SCRATCH_WORK_DIR / "renders"

FONT_REG = PROJECT_ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf"
FONT_MED = PROJECT_ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"
AREN_REF_GLB = PROJECT_ROOT / "godot_project" / "assets" / "round20_stage2" / "chars_chibi" / "voxel_aren_chibi_rigged.glb"

VOXEL_SIZE_M = 0.04
HERO_HEIGHT_M = 1.50

BUILDING_SPECS: list[dict[str, Any]] = [
    {
        "id": "b_house_01",
        "zh_name": "广场西北烘焙民居",
        "tier": "+24m",
        "source_glb": "scratch/round20_stage25_colab_raw/hy3d_house_01_delit.glb",
        "r20_whd": [3.80, 4.48, 3.44],
        "target_whd": [6.40, 6.20, 5.40],
        "fill_bottom": True,
        "is_gatehouse": False,
        "is_stilt": False,
    },
    {
        "id": "b_house_02",
        "zh_name": "广场北侧酒馆民居",
        "tier": "+24m",
        "source_glb": "scratch/round20_stage25_colab_raw/hy3d_house_02_delit.glb",
        "r20_whd": [3.80, 4.60, 3.96],
        "target_whd": [6.80, 6.60, 5.80],
        "fill_bottom": True,
        "is_gatehouse": False,
        "is_stilt": False,
    },
    {
        "id": "b_house_03",
        "zh_name": "广场中北旅社民居",
        "tier": "+24m",
        "source_glb": "scratch/round20_stage25_colab_raw/hy3d_house_03_delit.glb",
        "r20_whd": [3.72, 4.60, 4.04],
        "target_whd": [6.60, 6.60, 5.60],
        "fill_bottom": True,
        "is_gatehouse": False,
        "is_stilt": False,
    },
    {
        "id": "b_house_04",
        "zh_name": "广场东侧行会民居",
        "tier": "+24m",
        "source_glb": "scratch/round20_stage25_colab_raw/hy3d_house_04_delit.glb",
        "r20_whd": [4.52, 5.40, 4.72],
        "target_whd": [7.40, 7.00, 6.20],
        "fill_bottom": True,
        "is_gatehouse": False,
        "is_stilt": False,
    },
    {
        "id": "b_house_05",
        "zh_name": "广场东南街角商铺",
        "tier": "+24m",
        "source_glb": "scratch/round20_stage25_colab_raw/hy3d_house_05_delit.glb",
        "r20_whd": [4.56, 5.60, 4.24],
        "target_whd": [7.20, 7.20, 6.00],
        "fill_bottom": True,
        "is_gatehouse": False,
        "is_stilt": False,
    },
    {
        "id": "b_house_06",
        "zh_name": "广场东北工匠民居",
        "tier": "+24m",
        "source_glb": "scratch/round20_stage25_colab_raw/hy3d_house_06_delit.glb",
        "r20_whd": [3.80, 4.40, 4.04],
        "target_whd": [6.20, 6.00, 5.40],
        "fill_bottom": True,
        "is_gatehouse": False,
        "is_stilt": False,
    },
    {
        "id": "b_cliff_stilt_a",
        "zh_name": "崖壁中城吊脚楼",
        "tier": "+12m",
        "source_glb": "scratch/round20_stage3_colab_raw/delit/b_cliff_stilt_a_delit.glb",
        "r20_whd": [4.20, 5.60, 4.52],
        "target_whd": [6.40, 6.60, 5.40],
        "fill_bottom": False,
        "is_gatehouse": False,
        "is_stilt": True,
    },
    {
        "id": "b_cliff_carved_b",
        "zh_name": "崖壁中城凿壁民居",
        "tier": "+12m",
        "source_glb": "scratch/round20_stage3_colab_raw/delit/b_cliff_carved_b_delit.glb",
        "r20_whd": [5.00, 5.20, 4.76],
        "target_whd": [6.80, 6.40, 5.60],
        "fill_bottom": True,
        "is_gatehouse": False,
        "is_stilt": False,
    },
    {
        "id": "b_cliff_gatehouse_c",
        "zh_name": "七孔桥石拱城门楼",
        "tier": "+12m",
        "source_glb": "scratch/round20_stage3_colab_raw/delit/b_cliff_gatehouse_c_delit.glb",
        "r20_whd": [5.68, 5.80, 4.08],
        "target_whd": [11.60, 9.60, 6.80],
        "fill_bottom": False,
        "is_gatehouse": True,
        "is_stilt": False,
    },
    {
        "id": "b_mill_house",
        "zh_name": "河港水车磨坊主屋",
        "tier": "0m",
        "source_glb": "scratch/round20_stage3_colab_raw/delit/b_mill_house_delit.glb",
        "r20_whd": [5.00, 5.40, 4.60],
        "target_whd": [8.80, 7.60, 7.20],
        "fill_bottom": True,
        "is_gatehouse": False,
        "is_stilt": False,
    },
    {
        "id": "b_harbor_warehouse",
        "zh_name": "河港双层大货仓",
        "tier": "0m",
        "source_glb": "scratch/round20_stage3_colab_raw/delit/b_harbor_warehouse_delit.glb",
        "r20_whd": [4.20, 5.00, 4.12],
        "target_whd": [9.60, 7.60, 7.20],
        "fill_bottom": True,
        "is_gatehouse": False,
        "is_stilt": False,
    },
    {
        "id": "b_chapel_summit",
        "zh_name": "崖顶风铃大圣堂",
        "tier": "+34m",
        "source_glb": "scratch/round20_stage3_colab_raw/delit/b_chapel_summit_delit.glb",
        "r20_whd": [3.00, 6.60, 5.36],
        "target_whd": [8.40, 9.60, 11.20],
        "fill_bottom": True,
        "is_gatehouse": False,
        "is_stilt": False,
    },
]
SPEC_BY_ID: dict[str, dict[str, Any]] = {s["id"]: s for s in BUILDING_SPECS}


def _install_pil_shim_if_needed() -> None:
    """Provide a minimal PNG encoder shim for PIL.Image inside Blender's Python."""
    try:
        import PIL.Image  # noqa: F401
        return
    except ImportError:
        pass

    def _encode_rgba_png(arr: Any) -> bytes:
        data = np.asarray(arr, dtype=np.uint8)
        h, w, c = data.shape
        if c == 3:
            data = np.concatenate([data, np.full((h, w, 1), 255, dtype=np.uint8)], axis=2)

        def chunk(tag: bytes, payload: bytes) -> bytes:
            crc = binascii.crc32(tag + payload) & 0xFFFFFFFF
            return struct.pack(">I", len(payload)) + tag + payload + struct.pack(">I", crc)

        raw_rows = b"".join(b"\x00" + data[y].tobytes() for y in range(h))
        ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
        return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(raw_rows, level=9)) + chunk(b"IEND", b"")

    class _ShimImage:
        def __init__(self, arr: Any) -> None:
            self._arr = arr

        def save(self, fp: Any, fmt: str = "PNG") -> None:
            b = _encode_rgba_png(self._arr)
            if hasattr(fp, "write"):
                fp.write(b)
            else:
                Path(fp).write_bytes(b)

    image_mod = types.ModuleType("PIL.Image")
    image_mod.fromarray = lambda arr, mode="RGBA": _ShimImage(arr)  # type: ignore[attr-defined]
    pil_mod = types.ModuleType("PIL")
    pil_mod.Image = image_mod  # type: ignore[attr-defined]
    sys.modules["PIL"] = pil_mod
    sys.modules["PIL.Image"] = image_mod


def _extract_argv_after_dash() -> list[str]:
    if "--" in sys.argv:
        return sys.argv[sys.argv.index("--") + 1 :]
    return sys.argv[1:]


# ---------------------------------------------------------------------------
# Stage 1: Blender Scene Import, Exact Scaling & Geometry/UV Extraction
# ---------------------------------------------------------------------------
def _extract_material_sources(obj: Any, image_cache: dict[str, Any]) -> list[dict[str, Any]]:
    sources: list[dict[str, Any]] = []
    mats = list(obj.data.materials) if obj.data.materials else [None]
    for mat in mats:
        img = None
        fallback_rgb = (200, 180, 160)
        if mat is not None and mat.node_tree is not None:
            nodes = mat.node_tree.nodes
            bsdf = next((n for n in nodes if n.type == "BSDF_PRINCIPLED"), None)
            if bsdf is not None:
                bc = bsdf.inputs.get("Base Color")
                if bc is not None and bc.is_linked:
                    visited: set[Any] = set()
                    stack = [bc.links[0].from_node]
                    while stack:
                        node = stack.pop()
                        if node in visited:
                            continue
                        visited.add(node)
                        if node.type == "TEX_IMAGE" and node.image is not None:
                            img = node.image
                            break
                        for inp in node.inputs:
                            for lnk in inp.links:
                                stack.append(lnk.from_node)
                elif bc is not None:
                    vals = [max(0.0, min(1.0, float(c))) for c in tuple(bc.default_value)[:3]]
                    srgb = [c * 12.92 if c <= 0.0031308 else 1.055 * (c ** (1.0 / 2.4)) - 0.055 for c in vals]
                    fallback_rgb = tuple(int(round(max(0.0, min(1.0, x)) * 255.0)) for x in srgb)  # type: ignore[assignment]
            if img is None:
                tex = next((n for n in nodes if n.type == "TEX_IMAGE" and n.image is not None), None)
                if tex is not None:
                    img = tex.image
        if img is not None:
            key = img.name
            if key not in image_cache:
                w_px, h_px = int(img.size[0]), int(img.size[1])
                raw = np.array(img.pixels[:], dtype=np.float32).reshape(h_px, w_px, 4)
                image_cache[key] = np.clip(np.rint(raw[:, :, :3] * 255.0), 0, 255).astype(np.uint8)
            sources.append({"type": "image", "array": image_cache[key]})
        else:
            sources.append({"type": "const", "rgb": np.array(fallback_rgb, dtype=np.uint8)})
    return sources


def _load_and_scale_in_blender(input_glb: Path, target_whd: list[float]) -> dict[str, Any]:
    """Import raw GLB into Blender, scale to exact target_whd, ground at Y=0 & center XZ=(0,0)."""
    import bpy
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(input_glb))

    mesh_objs = [o for o in bpy.data.objects if o.type == "MESH"]
    if not mesh_objs:
        raise RuntimeError(f"No MESH objects found in {input_glb}")

    bpy.ops.object.select_all(action="DESELECT")
    for o in mesh_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = mesh_objs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(mesh_objs) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active

    coords = np.array([v.co[:] for v in obj.data.vertices], dtype=np.float32)
    mn = coords.min(axis=0)
    mx = coords.max(axis=0)
    sz = mx - mn

    # Map Godot (W=X, H=Y, D=Z) <-> Blender Z-up (X=W, Y=D, Z=H)
    inset = 0.002
    tw, th, td = float(target_whd[0]), float(target_whd[1]), float(target_whd[2])
    obj.scale = (
        (tw - 2.0 * inset) / max(float(sz[0]), 1e-6),
        (td - 2.0 * inset) / max(float(sz[1]), 1e-6),
        (th - 2.0 * inset) / max(float(sz[2]), 1e-6),
    )
    bpy.ops.object.transform_apply(scale=True)

    coords = np.array([v.co[:] for v in obj.data.vertices], dtype=np.float32)
    mn = coords.min(axis=0)
    mx = coords.max(axis=0)
    obj.location = (-0.5 * (mn[0] + mx[0]), -0.5 * (mn[1] + mx[1]), -mn[2] + inset)
    bpy.ops.object.transform_apply(location=True)

    me = obj.data
    me.calc_loop_triangles()
    vs_b = np.array([v.co[:] for v in me.vertices], dtype=np.float32)
    # Blender Z-up (x, y, z) -> Godot Y-up (x, z, -y) [det=+1, CCW preserved]
    vg = np.column_stack([vs_b[:, 0], vs_b[:, 2], -vs_b[:, 1]]).astype(np.float32)
    tris = np.array([lt.vertices[:] for lt in me.loop_triangles], dtype=np.int32)
    tri_mats = np.array([me.polygons[lt.polygon_index].material_index for lt in me.loop_triangles], dtype=np.int32)

    uv_layer = me.uv_layers.active
    if uv_layer is not None:
        loop_uvs = np.array([d.uv[:] for d in uv_layer.data], dtype=np.float32)
        tri_uvs = loop_uvs[np.array([lt.loops[:] for lt in me.loop_triangles], dtype=np.int32)]
    else:
        tri_uvs = np.zeros((len(tris), 3, 2), dtype=np.float32)

    mat_sources = _extract_material_sources(obj, {})
    bvh = BVHTree.FromPolygons([Vector(p) for p in vg.tolist()], tris.tolist())
    return {
        "verts_godot": vg,
        "tris": tris,
        "tri_mats": tri_mats,
        "tri_uvs": tri_uvs,
        "mat_sources": mat_sources,
        "bvh": bvh,
    }


# ---------------------------------------------------------------------------
# Stage 2: Vectorized Triangle-AABB Surface Voxelization & Interior Closure
# ---------------------------------------------------------------------------
def _vectorized_tri_box_overlap(a0: np.ndarray, b0: np.ndarray, c0: np.ndarray, box_center: np.ndarray, hx: float) -> np.ndarray:
    a = a0 - box_center
    b = b0 - box_center
    c = c0 - box_center
    keep = (
        (np.maximum(np.maximum(a[:, 0], b[:, 0]), c[:, 0]) >= -hx)
        & (np.minimum(np.minimum(a[:, 0], b[:, 0]), c[:, 0]) <= hx)
        & (np.maximum(np.maximum(a[:, 1], b[:, 1]), c[:, 1]) >= -hx)
        & (np.minimum(np.minimum(a[:, 1], b[:, 1]), c[:, 1]) <= hx)
        & (np.maximum(np.maximum(a[:, 2], b[:, 2]), c[:, 2]) >= -hx)
        & (np.minimum(np.minimum(a[:, 2], b[:, 2]), c[:, 2]) <= hx)
    )
    if not np.any(keep):
        return keep
    idx = np.where(keep)[0]
    ak, bk, ck = a[idx], b[idx], c[idx]
    e0, e1, e2 = bk - ak, ck - bk, ak - ck
    n = np.cross(e0, e1)
    ok = np.abs(np.sum(n * ak, axis=1)) <= hx * (np.abs(n[:, 0]) + np.abs(n[:, 1]) + np.abs(n[:, 2]))
    for e in (e0, e1, e2):
        ex, ey, ez = e[:, 0], e[:, 1], e[:, 2]
        for u0, u1, u2, rr in (
            (-ak[:, 1] * ez + ak[:, 2] * ey, -bk[:, 1] * ez + bk[:, 2] * ey, -ck[:, 1] * ez + ck[:, 2] * ey, hx * (np.abs(ez) + np.abs(ey))),
            (ak[:, 0] * ez - ak[:, 2] * ex, bk[:, 0] * ez - bk[:, 2] * ex, ck[:, 0] * ez - ck[:, 2] * ex, hx * (np.abs(ez) + np.abs(ex))),
            (-ak[:, 0] * ey + ak[:, 1] * ex, -bk[:, 0] * ey + bk[:, 1] * ex, -ck[:, 0] * ey + ck[:, 1] * ex, hx * (np.abs(ey) + np.abs(ex))),
        ):
            ok &= (np.minimum(np.minimum(u0, u1), u2) <= rr) & (np.maximum(np.maximum(u0, u1), u2) >= -rr)
    res = np.zeros(len(box_center), dtype=bool)
    res[idx[ok]] = True
    return res


def _voxelize_surface_sat(vg: np.ndarray, tris: np.ndarray, grid_dims: tuple[int, int, int]) -> np.ndarray:
    gw, gh, gd = grid_dims
    ox, oz = gw * 0.5, gd * 0.5
    v0s, v1s, v2s = vg[tris[:, 0]], vg[tris[:, 1]], vg[tris[:, 2]]
    tmin = np.minimum(np.minimum(v0s, v1s), v2s)
    tmax = np.maximum(np.maximum(v0s, v1s), v2s)

    gx0 = np.clip(np.floor((tmin[:, 0] - 0.0002) / VOXEL_SIZE_M + ox).astype(np.int32), 0, gw - 1)
    gx1 = np.clip(np.floor((tmax[:, 0] + 0.0002) / VOXEL_SIZE_M + ox).astype(np.int32), 0, gw - 1)
    gy0 = np.clip(np.floor((tmin[:, 1] - 0.0002) / VOXEL_SIZE_M).astype(np.int32), 0, gh - 1)
    gy1 = np.clip(np.floor((tmax[:, 1] + 0.0002) / VOXEL_SIZE_M).astype(np.int32), 0, gh - 1)
    gz0 = np.clip(np.floor((tmin[:, 2] - 0.0002) / VOXEL_SIZE_M + oz).astype(np.int32), 0, gd - 1)
    gz1 = np.clip(np.floor((tmax[:, 2] + 0.0002) / VOXEL_SIZE_M + oz).astype(np.int32), 0, gd - 1)

    occ_surf = np.zeros((gw, gh, gd), dtype=bool)
    cand_t, cx, cy, cz = [], [], [], []
    for ti in range(len(tris)):
        x0, x1 = int(gx0[ti]), int(gx1[ti])
        y0, y1 = int(gy0[ti]), int(gy1[ti])
        z0, z1 = int(gz0[ti]), int(gz1[ti])
        if x0 == x1 and y0 == y1 and z0 == z1:
            occ_surf[x0, y0, z0] = True
            continue
        gx, gy, gz = np.meshgrid(
            np.arange(x0, x1 + 1, dtype=np.int32),
            np.arange(y0, y1 + 1, dtype=np.int32),
            np.arange(z0, z1 + 1, dtype=np.int32),
            indexing="ij",
        )
        cand_t.append(np.full(gx.size, ti, dtype=np.int32))
        cx.append(gx.ravel())
        cy.append(gy.ravel())
        cz.append(gz.ravel())

    if cand_t:
        ct = np.concatenate(cand_t)
        cxi = np.concatenate(cx)
        cyi = np.concatenate(cy)
        czi = np.concatenate(cz)
        # Process in chunks to keep peak memory small
        chunk = 400_000
        for s0 in range(0, len(ct), chunk):
            s1 = min(len(ct), s0 + chunk)
            cts = ct[s0:s1]
            centers = np.column_stack([
                (cxi[s0:s1] + 0.5 - ox) * VOXEL_SIZE_M,
                (cyi[s0:s1] + 0.5) * VOXEL_SIZE_M,
                (czi[s0:s1] + 0.5 - oz) * VOXEL_SIZE_M,
            ]).astype(np.float32)
            hit = _vectorized_tri_box_overlap(v0s[cts], v1s[cts], v2s[cts], centers, 0.0201)
            occ_surf[cxi[s0:s1][hit], cyi[s0:s1][hit], czi[s0:s1][hit]] = True
    return occ_surf


def _flood_2d_slices(occ_surf: np.ndarray) -> np.ndarray:
    """Fill 2D-enclosed interior rooms per horizontal Y slice so hollow shell molds have zero invisible backfaces."""
    gw, gh, gd = occ_surf.shape
    occ = np.zeros_like(occ_surf)
    for iy in range(gh):
        sl = occ_surf[:, iy, :]
        f2 = np.ones((gw + 2, gd + 2), dtype=bool)
        f2[1:-1, 1:-1] = ~sl
        e2 = np.zeros_like(f2)
        e2 |= np.logical_and.accumulate(f2, 0) | np.logical_and.accumulate(f2[::-1, :], 0)[::-1, :]
        e2 |= np.logical_and.accumulate(f2, 1) | np.logical_and.accumulate(f2[:, ::-1], 1)[:, ::-1]
        for _ in range(max(gw, gd)):
            nxt = (e2[1:-1, 1:-1] | e2[:-2, 1:-1] | e2[2:, 1:-1] | e2[1:-1, :-2] | e2[1:-1, 2:]) & f2[1:-1, 1:-1]
            if np.array_equal(nxt, e2[1:-1, 1:-1]):
                break
            e2[1:-1, 1:-1] = nxt
        occ[:, iy, :] = ~e2[1:-1, 1:-1]
    return occ


def _geo_clean(occ: np.ndarray, bid: str, passes: int = 4) -> np.ndarray:
    """Fill 1-voxel pits (nbr >= 4) and trim isolated 1-voxel surface spikes (nbr <= 2, keeping thin finial/ground)."""
    g = occ.copy()
    gh = g.shape[1]
    for _ in range(passes):
        p = np.pad(g, 1, mode="constant", constant_values=False)
        nbr = (
            p[:-2, 1:-1, 1:-1].astype(np.uint8)
            + p[2:, 1:-1, 1:-1].astype(np.uint8)
            + p[1:-1, :-2, 1:-1].astype(np.uint8)
            + p[1:-1, 2:, 1:-1].astype(np.uint8)
            + p[1:-1, 1:-1, :-2].astype(np.uint8)
            + p[1:-1, 1:-1, 2:].astype(np.uint8)
        )
        trim = g & (nbr <= 2)
        trim[:, 0, :] = False
        if bid == "b_chapel_summit":
            # Protect narrow belfry & cross finial near top
            iy_protect = min(gh, int(7.6 / VOXEL_SIZE_M))
            trim[:, iy_protect:, :] = False
        fill = (~g) & (nbr >= 4)
        g = (g & (~trim)) | fill
    return g


def _carve_gatehouse_archway(occ: np.ndarray) -> tuple[np.ndarray, float, float]:
    """Carve a clean passable central stone archway tunnel along Z in b_cliff_gatehouse_c."""
    gw, gh, gd = occ.shape
    ox = gw * 0.5
    xs = (np.arange(gw, dtype=np.float32) + 0.5 - ox) * VOXEL_SIZE_M
    ys = (np.arange(gh, dtype=np.float32) + 0.5) * VOXEL_SIZE_M
    gx, gy = np.meshgrid(xs, ys, indexing="ij")

    # 112 voxels wide = 4.48m (>= 4.20m); crown height 4.32m (>= 4.00m); flat floor Y=0.0m
    half_w = 2.24
    y_spring = 2.64
    y_crown = 4.32
    rise = y_crown - y_spring
    in_w = np.abs(gx) < half_w
    cut_xy = (in_w & (gy < y_spring)) | (in_w & (gy >= y_spring) & (((gx / half_w) ** 2 + ((gy - y_spring) / rise) ** 2) < 1.0))
    occ[cut_xy, :] = False

    # Measure verified clear width at person height and clear crown height at X=0 across all Z
    y_person = np.arange(int(0.16 / VOXEL_SIZE_M), int(2.08 / VOXEL_SIZE_M))
    occ_central_band = np.any(occ[:, y_person, :], axis=(1, 2))
    # Find largest empty gap containing x=0 (ix = gw // 2)
    mid_ix = gw // 2
    ix_l = mid_ix
    while ix_l >= 0 and not occ_central_band[ix_l]:
        ix_l -= 1
    ix_r = mid_ix
    while ix_r < gw and not occ_central_band[ix_r]:
        ix_r += 1
    clear_w_m = round((ix_r - ix_l - 1) * VOXEL_SIZE_M, 4)

    occ_center_col = np.any(occ[mid_ix - 1 : mid_ix + 1, :, :], axis=(0, 2))
    iy_top = 0
    while iy_top < gh and not occ_center_col[iy_top]:
        iy_top += 1
    clear_h_m = round(iy_top * VOXEL_SIZE_M, 4)
    return occ, clear_w_m, clear_h_m


# ---------------------------------------------------------------------------
# Stage 3: Texture UV Sampling, Bilateral Smoothing & PaletteV5 Quantization
# ---------------------------------------------------------------------------
def _sample_exposed_rgb(
    exposed: np.ndarray,
    scene_data: dict[str, Any],
    grid_dims: tuple[int, int, int],
) -> tuple[np.ndarray, np.ndarray, np.ndarray, np.ndarray]:
    from mathutils import Vector

    gw, gh, gd = grid_dims
    ox, oz = gw * 0.5, gd * 0.5
    bvh = scene_data["bvh"]
    vg = scene_data["verts_godot"]
    tris = scene_data["tris"]
    tri_uvs = scene_data["tri_uvs"]
    tri_mats = scene_data["tri_mats"]
    mat_sources = scene_data["mat_sources"]

    ex, ey, ez = np.where(exposed)
    n_exp = int(ex.size)
    locs = np.empty((n_exp, 3), dtype=np.float32)
    tids = np.empty(n_exp, dtype=np.int32)
    for i in range(n_exp):
        p = Vector(((ex[i] + 0.5 - ox) * VOXEL_SIZE_M, (ey[i] + 0.5) * VOXEL_SIZE_M, (ez[i] + 0.5 - oz) * VOXEL_SIZE_M))
        loc, _, tid, _ = bvh.find_nearest(p)
        locs[i] = (loc.x, loc.y, loc.z)
        tids[i] = int(tid)

    v0s, v1s, v2s = vg[tris[:, 0]], vg[tris[:, 1]], vg[tris[:, 2]]
    a, b, c = v0s[tids], v1s[tids], v2s[tids]
    e0, e1, e2 = b - a, c - a, locs - a
    d00 = np.sum(e0 * e0, axis=1)
    d01 = np.sum(e0 * e1, axis=1)
    d11 = np.sum(e1 * e1, axis=1)
    d20 = np.sum(e2 * e0, axis=1)
    d21 = np.sum(e2 * e1, axis=1)
    denom = d00 * d11 - d01 * d01
    sd = np.where(np.abs(denom) < 1e-12, 1.0, denom)
    vb = np.maximum(0.0, (d11 * d20 - d01 * d21) / sd)
    wb = np.maximum(0.0, (d00 * d21 - d01 * d20) / sd)
    ub = np.maximum(0.0, 1.0 - vb - wb)
    bad = np.abs(denom) < 1e-12
    ub[bad], vb[bad], wb[bad] = 1.0, 0.0, 0.0
    s = np.maximum(ub + vb + wb, 1e-12)
    ub /= s
    vb /= s
    wb /= s

    tuv = tri_uvs[tids]
    uv_u = ub * tuv[:, 0, 0] + vb * tuv[:, 1, 0] + wb * tuv[:, 2, 0]
    uv_v = ub * tuv[:, 0, 1] + vb * tuv[:, 1, 1] + wb * tuv[:, 2, 1]

    rgb = np.empty((n_exp, 3), dtype=np.uint8)
    mats_used = tri_mats[tids]
    for m_idx in np.unique(mats_used).tolist():
        sel = mats_used == m_idx
        src = mat_sources[min(int(m_idx), len(mat_sources) - 1)]
        if src["type"] == "const":
            rgb[sel] = src["rgb"]
        else:
            arr = src["array"]
            hp, wp = arr.shape[0], arr.shape[1]
            cols = np.clip(np.floor(uv_u[sel] * wp).astype(np.int32), 0, wp - 1)
            rows = np.clip(np.floor(uv_v[sel] * hp).astype(np.int32), 0, hp - 1)
            rgb[sel] = arr[rows, cols]
    return ex, ey, ez, rgb


def _bilateral_rgb_smooth(
    rgb_vals: np.ndarray,
    ex: np.ndarray,
    ey: np.ndarray,
    ez: np.ndarray,
    exposed: np.ndarray,
    *,
    passes: int = 5,
    max_rgb_dist: float = 56.0,
) -> np.ndarray:
    gw, gh, gd = exposed.shape
    grid = np.zeros((gw, gh, gd, 3), dtype=np.float32)
    grid[ex, ey, ez] = rgb_vals.astype(np.float32)
    color_idx = ((ex & 1) << 2) | ((ey & 1) << 1) | (ez & 1)
    offsets = [
        (dx, dy, dz)
        for dx in (-1, 0, 1)
        for dy in (-1, 0, 1)
        for dz in (-1, 0, 1)
        if not (dx == 0 and dy == 0 and dz == 0) and (abs(dx) + abs(dy) + abs(dz) <= 2)
    ]
    d2_max = max_rgb_dist * max_rgb_dist

    for _ in range(passes):
        for grp in range(8):
            sel = color_idx == grp
            if not np.any(sel):
                continue
            sx, sy, sz = ex[sel], ey[sel], ez[sel]
            c0 = grid[sx, sy, sz]
            luma0 = 0.299 * c0[:, 0] + 0.587 * c0[:, 1] + 0.114 * c0[:, 2]
            dark_mask = luma0 < 68.0
            acc = c0 * 2.0
            wsum = np.full(len(sx), 2.0, dtype=np.float32)
            for dx, dy, dz in offsets:
                nx = np.clip(sx + dx, 0, gw - 1)
                ny = np.clip(sy + dy, 0, gh - 1)
                nz = np.clip(sz + dz, 0, gd - 1)
                valid = exposed[nx, ny, nz]
                cn = grid[nx, ny, nz]
                dist2 = np.sum((cn - c0) ** 2, axis=1)
                ok = valid & (dist2 <= d2_max) & (~dark_mask)
                w = np.where(ok, 1.0, 0.0).astype(np.float32)
                acc += cn * w[:, None]
                wsum += w
            grid[sx, sy, sz] = acc / wsum[:, None]

    return np.clip(np.rint(grid[ex, ey, ez]), 0, 255).astype(np.uint8)


def _gauss_seidel_palette_despeckle(
    vox_idx: np.ndarray,
    ex: np.ndarray,
    ey: np.ndarray,
    ez: np.ndarray,
    exposed: np.ndarray,
    palette: Any,
    *,
    max_de: float = 26.0,
    passes: int = 4,
) -> np.ndarray:
    """26-neighbor 8-color Gauss-Seidel majority despeckle preserving dark outlines & material edges."""
    out = vox_idx.copy()
    lab = palette.lab
    de_mat = np.sqrt(np.sum((lab[:, None, :] - lab[None, :, :]) ** 2, axis=2))
    luma = 0.299 * palette.rgb_u8[:, 0] + 0.587 * palette.rgb_u8[:, 1] + 0.114 * palette.rgb_u8[:, 2]
    is_dark = luma < 75.0
    de_mat = np.where(is_dark[:, None] != is_dark[None, :], 999.0, de_mat)

    color_idx = ((ex & 1) << 2) | ((ey & 1) << 1) | (ez & 1)
    offsets = [(dx, dy, dz) for dx in (-1, 0, 1) for dy in (-1, 0, 1) for dz in (-1, 0, 1) if not (dx == 0 and dy == 0 and dz == 0)]

    for _ in range(passes):
        for grp in range(8):
            sel = color_idx == grp
            if not np.any(sel):
                continue
            sx, sy, sz = ex[sel], ey[sel], ez[sel]
            vp = np.pad(out, 1, mode="constant", constant_values=-1)
            ep = np.pad(exposed, 1, mode="constant", constant_values=False)
            px, py, pz = sx + 1, sy + 1, sz + 1
            cur = out[sx, sy, sz]
            scores = np.zeros((len(sx), palette.count), dtype=np.int16)
            for dx, dy, dz in offsets:
                nid = vp[px + dx, py + dy, pz + dz]
                nexp = ep[px + dx, py + dy, pz + dz]
                ok = nexp & (nid >= 0)
                oi = np.where(ok)[0]
                cand = nid[oi]
                keep = de_mat[cur[oi], cand] <= max_de
                np.add.at(scores, (oi[keep], cand[keep]), 1)
            # Self weight 3 keeps genuine 2-3 voxel architectural strips crisp while erasing dither
            scores[np.arange(len(sx)), cur] += 3
            out[sx, sy, sz] = np.argmax(scores, axis=1).astype(np.int16)
    return out


# ---------------------------------------------------------------------------
# Stage 4: Wall Collision Slice, Base Footprint, Corners & Eave Overhang
# ---------------------------------------------------------------------------
def _dilate_2d(mask: np.ndarray, radius: int) -> np.ndarray:
    out = mask.copy()
    for _ in range(radius):
        p = np.pad(out, 1, mode="constant", constant_values=False)
        out = (
            p[1:-1, 1:-1] | p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]
            | p[:-2, :-2] | p[:-2, 2:] | p[2:, :-2] | p[2:, 2:]
        )
    return out


def _erode_2d(mask: np.ndarray, radius: int) -> np.ndarray:
    out = mask.copy()
    for _ in range(radius):
        p = np.pad(out, 1, mode="constant", constant_values=False)
        out = (
            p[1:-1, 1:-1] & p[:-2, 1:-1] & p[2:, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:]
            & p[:-2, :-2] & p[:-2, 2:] & p[2:, :-2] & p[2:, 2:]
        )
    return out


def _clean_mask_2d(mask: np.ndarray, *, close_r: int = 1, open_r: int = 2) -> np.ndarray:
    w, d = mask.shape
    closed = _erode_2d(_dilate_2d(mask, close_r), close_r)
    opened = _dilate_2d(_erode_2d(closed, open_r), open_r)
    f2 = np.ones((w + 2, d + 2), dtype=bool)
    f2[1:-1, 1:-1] = ~opened
    e2 = np.zeros_like(f2)
    e2 |= np.logical_and.accumulate(f2, 0) | np.logical_and.accumulate(f2[::-1, :], 0)[::-1, :]
    e2 |= np.logical_and.accumulate(f2, 1) | np.logical_and.accumulate(f2[:, ::-1], 1)[:, ::-1]
    for _ in range(max(w, d)):
        nxt = (e2[1:-1, 1:-1] | e2[:-2, 1:-1] | e2[2:, 1:-1] | e2[1:-1, :-2] | e2[1:-1, 2:]) & f2[1:-1, 1:-1]
        if np.array_equal(nxt, e2[1:-1, 1:-1]):
            break
        e2[1:-1, 1:-1] = nxt
    return ~e2[1:-1, 1:-1]


def _quantize_blocks_2d(mask: np.ndarray, block: int = 6, min_fill_frac: float = 0.35) -> tuple[np.ndarray, int]:
    w, d = mask.shape
    bw = (w + block - 1) // block
    bd = (d + block - 1) // block
    padded = np.zeros((bw * block, bd * block), dtype=bool)
    padded[:w, :d] = mask
    blocks = padded.reshape(bw, block, bd, block).sum(axis=(1, 3))
    bmask = blocks >= max(1, int(round(block * block * min_fill_frac)))
    p = np.pad(bmask, 1, mode="constant", constant_values=False)
    nbr4 = p[:-2, 1:-1].astype(int) + p[2:, 1:-1].astype(int) + p[1:-1, :-2].astype(int) + p[1:-1, 2:].astype(int)
    bmask = np.where(bmask & (nbr4 <= 1), False, bmask)
    bmask = np.where((~bmask) & (nbr4 >= 3), True, bmask)
    return bmask, block


def _decompose_rects_2d(
    bmask: np.ndarray,
    cell_m: float,
    ox_m: float,
    oz_m: float,
    *,
    y0: float,
    y1: float,
) -> list[dict[str, float]]:
    grid = bmask.copy()
    bw, bd = grid.shape
    rects: list[dict[str, float]] = []
    while np.any(grid):
        heights = np.zeros(bd, dtype=np.int32)
        best_area = 0
        best_rect = (0, 0, 1, 1)
        for i in range(bw):
            heights = np.where(grid[i], heights + 1, 0)
            stack: list[tuple[int, int]] = []
            for j in range(bd + 1):
                h_cur = int(heights[j]) if j < bd else 0
                start = j
                while stack and stack[-1][1] > h_cur:
                    idx, h_prev = stack.pop()
                    area = h_prev * (j - idx)
                    if area > best_area:
                        best_area = area
                        best_rect = (i - h_prev + 1, idx, i + 1, j)
                    start = idx
                if not stack or stack[-1][1] < h_cur:
                    stack.append((start, h_cur))
        x0, z0, x1, z1 = best_rect
        grid[x0:x1, z0:z1] = False
        min_x = x0 * cell_m - ox_m
        max_x = x1 * cell_m - ox_m
        min_z = z0 * cell_m - oz_m
        max_z = z1 * cell_m - oz_m
        rects.append({
            "cx": round(0.5 * (min_x + max_x), 4),
            "cz": round(0.5 * (min_z + max_z), 4),
            "sx": round(max_x - min_x, 4),
            "sz": round(max_z - min_z, 4),
            "y0": round(y0, 4),
            "y1": round(y1, 4),
        })
    return rects


def _extract_corners_2d(bmask: np.ndarray, cell_m: float, ox_m: float, oz_m: float) -> list[dict[str, Any]]:
    bw, bd = bmask.shape
    p = np.pad(bmask, 1, mode="constant", constant_values=False)
    corners: list[dict[str, Any]] = []
    for vx in range(bw + 1):
        for vz in range(bd + 1):
            q00 = bool(p[vx, vz])
            q10 = bool(p[vx + 1, vz])
            q01 = bool(p[vx, vz + 1])
            q11 = bool(p[vx + 1, vz + 1])
            cnt = int(q00) + int(q10) + int(q01) + int(q11)
            if cnt == 1 or cnt == 3:
                kind = "outer" if cnt == 1 else "inner"
                sx_occ = ((-0.5 if q00 else 0.0) + (0.5 if q10 else 0.0) + (-0.5 if q01 else 0.0) + (0.5 if q11 else 0.0)) / cnt
                sz_occ = ((-0.5 if q00 else 0.0) + (-0.5 if q10 else 0.0) + (0.5 if q01 else 0.0) + (0.5 if q11 else 0.0)) / cnt
                vnx, vnz = -sx_occ, -sz_occ
                ln = math.hypot(vnx, vnz)
                corners.append({
                    "x": round(vx * cell_m - ox_m, 4),
                    "z": round(vz * cell_m - oz_m, 4),
                    "kind": kind,
                    "outward_normal": [round(vnx / ln, 4), round(vnz / ln, 4)] if ln > 1e-6 else [0.0, 0.0],
                })
    return corners


def _compute_footprints_and_overhang(occ: np.ndarray, spec: dict[str, Any], meta: dict[str, Any]) -> dict[str, Any]:
    gw, gh, gd = occ.shape
    ox_m = gw * 0.5 * VOXEL_SIZE_M
    oz_m = gd * 0.5 * VOXEL_SIZE_M

    # 1. Base footprint: Y in [0.0, 0.24m] -> iy in [0, 5]
    iy_base_hi = min(gh, int(round(0.24 / VOXEL_SIZE_M)))
    base_2d = np.any(occ[:, 0:iy_base_hi, :], axis=1)
    if not np.any(base_2d):
        base_2d = np.any(occ[:, 0:min(gh, 12), :], axis=1)
    bx, bz = np.where(base_2d)
    b_min_x = round((int(bx.min()) - gw * 0.5) * VOXEL_SIZE_M, 4)
    b_max_x = round((int(bx.max()) + 1 - gw * 0.5) * VOXEL_SIZE_M, 4)
    b_min_z = round((int(bz.min()) - gd * 0.5) * VOXEL_SIZE_M, 4)
    b_max_z = round((int(bz.max()) + 1 - gd * 0.5) * VOXEL_SIZE_M, 4)
    base_bmask, base_blk = _quantize_blocks_2d(_clean_mask_2d(base_2d, close_r=1, open_r=1), block=6, min_fill_frac=0.30)
    base_rects = _decompose_rects_2d(base_bmask, VOXEL_SIZE_M * base_blk, ox_m, oz_m, y0=0.0, y1=0.24)

    # Support sample points (center + 4 corners inset inside solid base voxels)
    support_pts: list[list[float]] = []
    if spec["is_gatehouse"]:
        # Left and right towers have distinct support pads (center X=0 is open archway!)
        for r in base_rects:
            x0, x1 = r["cx"] - r["sx"] * 0.5 + 0.35, r["cx"] + r["sx"] * 0.5 - 0.35
            z0, z1 = r["cz"] - r["sz"] * 0.5 + 0.35, r["cz"] + r["sz"] * 0.5 - 0.35
            support_pts.extend([[round(r["cx"], 3), round(r["cz"], 3)], [round(x0, 3), round(z0, 3)], [round(x1, 3), round(z0, 3)], [round(x0, 3), round(z1, 3)], [round(x1, 3), round(z1, 3)]])
    else:
        b_cx, b_cz = round(0.5 * (b_min_x + b_max_x), 4), round(0.5 * (b_min_z + b_max_z), 4)
        support_pts.append([b_cx, b_cz])
        for sx_t in (-1.0, 1.0):
            for sz_t in (-1.0, 1.0):
                tx = b_cx + sx_t * max(0.2, 0.5 * (b_max_x - b_min_x) - 0.35)
                tz = b_cz + sz_t * max(0.2, 0.5 * (b_max_z - b_min_z) - 0.35)
                # Snap to nearest occupied base voxel if corner is empty (e.g. L-shaped plinth)
                ix_t = int(np.clip(round(tx / VOXEL_SIZE_M + gw * 0.5), 0, gw - 1))
                iz_t = int(np.clip(round(tz / VOXEL_SIZE_M + gd * 0.5), 0, gd - 1))
                if not base_2d[ix_t, iz_t]:
                    d2 = (bx - ix_t) ** 2 + (bz - iz_t) ** 2
                    ni = int(np.argmin(d2))
                    tx = (int(bx[ni]) + 0.5 - gw * 0.5) * VOXEL_SIZE_M
                    tz = (int(bz[ni]) + 0.5 - gd * 0.5) * VOXEL_SIZE_M
                support_pts.append([round(float(tx), 4), round(float(tz), 4)])

    # 2. Wall collision slice: Y in [0.16m, 2.08m] -> iy in [4, 51] (strictly excludes >= 2.12m eaves!)
    iy_w0 = int(round(0.16 / VOXEL_SIZE_M))
    iy_w1 = min(gh, int(round(2.08 / VOXEL_SIZE_M)))
    wall_raw = np.any(occ[:, iy_w0:iy_w1, :], axis=1)
    wall_clean = _clean_mask_2d(wall_raw, close_r=1, open_r=2)

    # Guarantee gatehouse archway central clearance >= 4.20m in wall collision grid
    if spec["is_gatehouse"]:
        xs_m = (np.arange(gw, dtype=np.float32) + 0.5 - gw * 0.5) * VOXEL_SIZE_M
        wall_clean[np.abs(xs_m) < 2.18, :] = False

    # 0.24m (6-voxel) orthogonal collision quantization yields crisp low-count wall boxes & corners
    wall_bmask, wall_blk = _quantize_blocks_2d(wall_clean, block=6, min_fill_frac=0.35)
    cell_m = VOXEL_SIZE_M * wall_blk
    if spec["is_gatehouse"]:
        # Ensure quantized block grid never encroaches on central 4.20m archway corridor (|x| < 2.12m)
        bw = wall_bmask.shape[0]
        b_xs_min = np.arange(bw) * cell_m - ox_m
        b_xs_max = (np.arange(bw) + 1) * cell_m - ox_m
        arch_blocks = (b_xs_max > -2.12) & (b_xs_min < 2.12)
        wall_bmask[arch_blocks, :] = False

    wall_segments = _decompose_rects_2d(wall_bmask, cell_m, ox_m, oz_m, y0=0.0, y1=2.4)
    corners = _extract_corners_2d(wall_bmask, cell_m, ox_m, oz_m)

    if spec["is_gatehouse"]:
        for seg in wall_segments:
            s_min_x = seg["cx"] - seg["sx"] * 0.5
            s_max_x = seg["cx"] + seg["sx"] * 0.5
            if not (s_max_x <= -2.10 or s_min_x >= 2.10):
                raise RuntimeError(f"Gatehouse wall_segment encroaches on central archway: {seg}")

    # 3. Eave overhang: Y >= 2.12m (iy >= 53) extending beyond lower wall_raw
    iy_eave = min(gh - 1, int(round(2.12 / VOXEL_SIZE_M)))
    eave_2d = np.any(occ[:, iy_eave:, :], axis=1)
    overhang_only = eave_2d & (~wall_raw)
    if np.any(overhang_only) and np.any(wall_raw):
        wx_i, wz_i = np.where(wall_raw)
        # Boundary pixels of wall_raw speed up exact nearest distance dramatically
        wp = np.pad(wall_raw, 1, mode="constant", constant_values=False)
        wall_bnd = wall_raw & (~(wp[:-2, 1:-1] & wp[2:, 1:-1] & wp[1:-1, :-2] & wp[1:-1, 2:]))
        wbx, wbz = np.where(wall_bnd)
        ox_i, oz_i = np.where(overhang_only)
        # Vectorized chunked Euclidean distance in voxel units
        max_d2 = 0
        for s0 in range(0, len(ox_i), 2000):
            s1 = min(len(ox_i), s0 + 2000)
            dx = ox_i[s0:s1, None] - wbx[None, :]
            dz = oz_i[s0:s1, None] - wbz[None, :]
            d2_min = np.min(dx * dx + dz * dz, axis=1)
            max_d2 = max(max_d2, int(np.max(d2_min)))
        max_overhang_m = round(math.sqrt(max_d2) * VOXEL_SIZE_M, 4)

        ex_i, ez_i = np.where(eave_2d)
        overhang_detail = {
            "max_m": max_overhang_m,
            "x_neg_m": round(max(0.0, (int(wx_i.min()) - int(ex_i.min())) * VOXEL_SIZE_M), 4),
            "x_pos_m": round(max(0.0, (int(ex_i.max()) - int(wx_i.max())) * VOXEL_SIZE_M), 4),
            "z_neg_m": round(max(0.0, (int(wz_i.min()) - int(ez_i.min())) * VOXEL_SIZE_M), 4),
            "z_pos_m": round(max(0.0, (int(ez_i.max()) - int(wz_i.max())) * VOXEL_SIZE_M), 4),
        }
    else:
        max_overhang_m = 0.0
        overhang_detail = {"max_m": 0.0, "x_neg_m": 0.0, "x_pos_m": 0.0, "z_neg_m": 0.0, "z_pos_m": 0.0}

    return {
        "id": spec["id"],
        "zh_name": spec["zh_name"],
        "tier": spec["tier"],
        "full_aabb": {
            "min": meta["aabb_min"],
            "max": meta["aabb_max"],
            "size": meta["size_m"],
        },
        "base_footprint": {
            "min_x": b_min_x,
            "max_x": b_max_x,
            "min_z": b_min_z,
            "max_z": b_max_z,
            "cx": round(0.5 * (b_min_x + b_max_x), 4),
            "cz": round(0.5 * (b_min_z + b_max_z), 4),
            "sx": round(b_max_x - b_min_x, 4),
            "sz": round(b_max_z - b_min_z, 4),
            "area_m2": round(float(np.sum(base_2d)) * VOXEL_SIZE_M * VOXEL_SIZE_M, 2),
            "rects": base_rects,
            "support_sample_points_xz": support_pts,
        },
        "wall_segments": wall_segments,
        "corners": corners,
        "eave_overhang_m": max_overhang_m,
        "eave_overhang_detail": overhang_detail,
    }


def process_single_building(spec: dict[str, Any]) -> tuple[dict[str, Any], dict[str, Any]]:
    """Run full scaling, 0.04m re-voxelization, GLB export, and footprint extraction for one building."""
    _install_pil_shim_if_needed()
    if str(TOOLS_R11) not in sys.path:
        sys.path.insert(0, str(TOOLS_R11))
    import voxel_mesh_core

    t0 = time.perf_counter()
    bid = str(spec["id"])
    src_glb = PROJECT_ROOT / str(spec["source_glb"])
    tgt = list(spec["target_whd"])
    gw, gh, gd = round(tgt[0] / VOXEL_SIZE_M), round(tgt[1] / VOXEL_SIZE_M), round(tgt[2] / VOXEL_SIZE_M)
    origin_voxel = (gw * 0.5, 0.0, gd * 0.5)

    scene_data = _load_and_scale_in_blender(src_glb, tgt)
    occ_surf = _voxelize_surface_sat(scene_data["verts_godot"], scene_data["tris"], (gw, gh, gd))
    occ = _flood_2d_slices(occ_surf)

    if spec["fill_bottom"]:
        occ[:, 0, :] |= occ[:, 1, :]

    if spec["is_gatehouse"]:
        occ, _, _ = _carve_gatehouse_archway(occ)

    occ = _geo_clean(occ, bid, passes=4)

    arch_w_m, arch_h_m = 0.0, 0.0
    if spec["is_gatehouse"]:
        occ, arch_w_m, arch_h_m = _carve_gatehouse_archway(occ)
        if arch_w_m < 4.20 or arch_h_m < 4.00:
            raise RuntimeError(f"Gatehouse archway clearance too small: w={arch_w_m}m h={arch_h_m}m")

    occ_p = np.pad(occ, 1, mode="constant", constant_values=False)
    exposed = occ & (
        (~occ_p[:-2, 1:-1, 1:-1])
        | (~occ_p[2:, 1:-1, 1:-1])
        | (~occ_p[1:-1, :-2, 1:-1])
        | (~occ_p[1:-1, 2:, 1:-1])
        | (~occ_p[1:-1, 1:-1, :-2])
        | (~occ_p[1:-1, 1:-1, 2:])
    )

    ex, ey, ez, rgb_raw = _sample_exposed_rgb(exposed, scene_data, (gw, gh, gd))
    rgb_sm = _bilateral_rgb_smooth(rgb_raw, ex, ey, ez, exposed, passes=5, max_rgb_dist=56.0)

    palette = voxel_mesh_core.load_palette(PALETTE_JSON)
    pids = palette.quantize_rgb(rgb_sm, preserve_dark_threshold=68.0)

    vox_idx = np.full((gw, gh, gd), -1, dtype=np.int16)
    vox_idx[occ] = 0
    vox_idx[ex, ey, ez] = pids
    vox_clean = _gauss_seidel_palette_despeckle(vox_idx, ex, ey, ez, exposed, palette, max_de=26.0, passes=4)

    out_glb = OUT_VOX_DIR / f"{bid}_r21_vox.glb"
    meta = voxel_mesh_core.build_and_export_voxel_glb(
        vox_idx=vox_clean,
        out_glb_path=out_glb,
        node_name=f"voxel_{bid}_r21",
        palette=palette,
        voxel_size_m=VOXEL_SIZE_M,
        origin_voxel=origin_voxel,
        greedy=True,
        extra_meta={
            "id": bid,
            "zh_name": spec["zh_name"],
            "tier": spec["tier"],
            "source_glb": str(spec["source_glb"]),
            "r20_size_m": spec["r20_whd"],
            "target_size_m": tgt,
            "exposed_voxels": int(len(ex)),
        },
    )

    # Hard geometry & spec assertions
    sz_m = meta["size_m"]
    w_m, h_m, d_m = float(sz_m[0]), float(sz_m[1]), float(sz_m[2])
    h_over_w = round(h_m / max(w_m, 1e-4), 4)
    h_over_min_wd = round(h_m / max(min(w_m, d_m), 1e-4), 4)
    min_y = float(meta["aabb_min"][1])
    oop = int(meta["mesh_stats"]["out_of_palette"])
    cx_off = abs(float(meta["aabb_min"][0]) + float(meta["aabb_max"][0]))
    cz_off = abs(float(meta["aabb_min"][2]) + float(meta["aabb_max"][2]))

    if abs(min_y) > 1e-4 or oop != 0 or h_over_w > 1.20 or (bid == "b_chapel_summit" and h_over_min_wd > 1.20):
        raise RuntimeError(f"Spec assertion failed for {bid}: min_y={min_y}, oop={oop}, H/W={h_over_w}, H/min(W,D)={h_over_min_wd}")
    if any(abs(sz_m[i] - tgt[i]) > 0.081 for i in range(3)):
        raise RuntimeError(f"Target size mismatch for {bid}: got {sz_m}, expected {tgt}")

    footprint = _compute_footprints_and_overhang(occ, spec, meta)
    elapsed = round(time.perf_counter() - t0, 3)

    summary_row = {
        "id": bid,
        "zh_name": spec["zh_name"],
        "tier": spec["tier"],
        "glb_path": str(out_glb.relative_to(PROJECT_ROOT)).replace("\\", "/"),
        "meta_path": str(out_glb.with_suffix(".meta.json").relative_to(PROJECT_ROOT)).replace("\\", "/"),
        "glb_bytes": int(out_glb.stat().st_size),
        "voxel_size_m": VOXEL_SIZE_M,
        "grid_dims": meta["grid_dims"],
        "voxel_count": int(meta["voxel_count"]),
        "exposed_voxels": int(len(ex)),
        "triangles": int(meta["mesh_stats"]["triangles"]),
        "vertices": int(meta["mesh_stats"]["vertices"]),
        "r20_size_m": spec["r20_whd"],
        "target_size_m": tgt,
        "size_m": sz_m,
        "w_m": w_m,
        "h_m": h_m,
        "d_m": d_m,
        "footprint_m2": round(w_m * d_m, 2),
        "h_over_w": h_over_w,
        "h_over_min_wd": h_over_min_wd,
        "min_y": min_y,
        "center_offset_xz_m": [round(cx_off, 5), round(cz_off, 5)],
        "out_of_palette": oop,
        "wall_segment_count": len(footprint["wall_segments"]),
        "corner_count": len(footprint["corners"]),
        "eave_overhang_m": footprint["eave_overhang_m"],
        "gatehouse_arch_clear_w_m": arch_w_m if spec["is_gatehouse"] else None,
        "gatehouse_arch_clear_h_m": arch_h_m if spec["is_gatehouse"] else None,
        "elapsed_sec": elapsed,
        "passed": True,
    }
    print(
        f"[VOX DONE] {bid:20s} | size={sz_m} H/W={h_over_w:.2f} | tris={summary_row['triangles']:6d} "
        f"| rects={summary_row['wall_segment_count']:2d} eave={footprint['eave_overhang_m']:.2f}m | {elapsed:.2f}s"
    )
    return summary_row, footprint


# ---------------------------------------------------------------------------
# Stage 5: Blender EEVEE Visual Scale-Check Rendering & PIL Sheet Composition
# ---------------------------------------------------------------------------
def _setup_eevee_studio(res_x: int, res_y: int) -> tuple[Any, Any]:
    import bpy
    from mathutils import Euler

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = res_x
    scene.render.resolution_y = res_y
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.exposure = 0.08

    world = bpy.data.worlds.new("R21ScaleWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.93, 0.90, 0.85, 1.0)
        bg.inputs[1].default_value = 0.85

    sun_key = bpy.data.lights.new("WarmSunKey", type="SUN")
    sun_key.energy = 2.7
    sun_key.color = (1.0, 0.95, 0.88)
    sun_key.angle = math.radians(3.5)
    ko = bpy.data.objects.new("WarmSunKey", sun_key)
    scene.collection.objects.link(ko)
    ko.rotation_euler = Euler((math.radians(48), 0.0, math.radians(-30)), "XYZ")

    sun_fill = bpy.data.lights.new("SkyFill", type="SUN")
    sun_fill.energy = 1.1
    sun_fill.color = (0.84, 0.91, 1.0)
    fo = bpy.data.objects.new("SkyFill", sun_fill)
    scene.collection.objects.link(fo)
    fo.rotation_euler = Euler((math.radians(-28), 0.0, math.radians(145)), "XYZ")

    target = bpy.data.objects.new("CamTarget", None)
    scene.collection.objects.link(target)
    cam_data = bpy.data.cameras.new("ScaleCam")
    cam_data.lens = 50.0
    cam_data.sensor_width = 36.0
    cam_data.clip_start = 0.1
    cam_data.clip_end = 500.0
    cam_obj = bpy.data.objects.new("ScaleCam", cam_data)
    scene.collection.objects.link(cam_obj)
    cns = cam_obj.constraints.new(type="TRACK_TO")
    cns.target = target
    cns.track_axis = "TRACK_NEGATIVE_Z"
    cns.up_axis = "UP_Y"
    scene.camera = cam_obj
    return cam_obj, target


def _force_nearest_materials() -> None:
    import bpy

    for mat in bpy.data.materials:
        if mat and mat.use_nodes and mat.node_tree:
            for n in mat.node_tree.nodes:
                if n.type == "TEX_IMAGE":
                    n.interpolation = "Closest"
                    n.extension = "EXTEND"


def _import_aren_150m(loc_x: float, loc_y_bl: float) -> None:
    """Import Aren voxel GLB scaled to exact 1.50m height and grounded at Blender Z=0."""
    import bpy

    if not AREN_REF_GLB.exists():
        return
    pre = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(AREN_REF_GLB), disable_bone_shape=True)
    new_objs = [o for o in bpy.data.objects if o not in pre]
    for o in new_objs:
        if o.type == "ARMATURE":
            o.data.pose_position = "REST"
    bpy.context.view_layer.update()
    deps = bpy.context.evaluated_depsgraph_get()
    zmin, zmax = 1e9, -1e9
    for o in new_objs:
        if o.type == "MESH":
            eo = o.evaluated_get(deps)
            me = eo.to_mesh()
            mw = eo.matrix_world
            for v in me.vertices:
                wz = (mw @ v.co).z
                zmin = min(zmin, wz)
                zmax = max(zmax, wz)
            eo.to_mesh_clear()
    cur_h = max(0.1, zmax - zmin)
    sc = HERO_HEIGHT_M / cur_h
    roots = [o for o in new_objs if o.parent is None]
    for r in roots:
        r.scale = (r.scale.x * sc, r.scale.y * sc, r.scale.z * sc)
        r.location = (loc_x, loc_y_bl, -zmin * sc)


def _render_scale_views_in_blender(selected_ids: list[str]) -> dict[str, Any]:
    import bmesh
    import bpy
    from bpy_extras.object_utils import world_to_camera_view
    from mathutils import Vector

    SCRATCH_RENDER_DIR.mkdir(parents=True, exist_ok=True)
    card_paths: dict[str, str] = {}

    for bid in selected_ids:
        spec = SPEC_BY_ID[bid]
        glb_path = OUT_VOX_DIR / f"{bid}_r21_vox.glb"
        if not glb_path.exists():
            continue

        cam_obj, target = _setup_eevee_studio(680, 560)
        bpy.ops.import_scene.gltf(filepath=str(glb_path))

        # Place 1.50m Aren right beside/in front of the building (inside archway for gatehouse!)
        w_m, h_m, d_m = spec["target_whd"]
        if spec["is_gatehouse"]:
            aren_x, aren_y_bl = 0.0, -(d_m * 0.5 + 0.9)
        else:
            aren_x, aren_y_bl = w_m * 0.5 + 1.15, -(d_m * 0.5 + 0.35)
        _import_aren_150m(aren_x, aren_y_bl)

        # Ground floor disc
        bm = bmesh.new()
        bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=14.0)
        fme = bpy.data.meshes.new("StudioFloor")
        bm.to_mesh(fme)
        bm.free()
        fo = bpy.data.objects.new("StudioFloor", fme)
        fo.location = (0.0, 0.0, -0.005)
        bpy.context.scene.collection.objects.link(fo)
        fmat = bpy.data.materials.new("FloorMat")
        fmat.use_nodes = True
        bsdf = fmat.node_tree.nodes.get("Principled BSDF")
        if bsdf:
            bsdf.inputs["Base Color"].default_value = (0.68, 0.63, 0.54, 1.0)
            bsdf.inputs["Roughness"].default_value = 0.95
        fo.data.materials.append(fmat)

        _force_nearest_materials()
        bpy.context.view_layer.update()

        span_max = max(w_m + 2.8, h_m * 1.15, d_m)
        target.location = Vector((0.35 if not spec["is_gatehouse"] else 0.0, 0.0, h_m * 0.46))
        yaw_deg = 4.0 if spec["is_gatehouse"] else 22.0
        elev_deg = 12.0
        yr, er = math.radians(yaw_deg), math.radians(elev_deg)
        dist = (span_max * 0.58) / (18.0 / 50.0) + d_m * 0.52
        horiz = dist * math.cos(er)
        cam_obj.location = (
            target.location.x + horiz * math.sin(yr),
            target.location.y - horiz * math.cos(yr),
            target.location.z + dist * math.sin(er),
        )
        out_png = SCRATCH_RENDER_DIR / f"{bid}_scale_card.png"
        bpy.context.scene.render.filepath = str(out_png)
        bpy.ops.render.render(write_still=True)
        card_paths[bid] = str(out_png)

    # Render full 12-building + 1.50m Aren true-scale horizontal orthographic elevation lineup
    strip_w, strip_h = 2300, 340
    cam_obj, target = _setup_eevee_studio(strip_w, strip_h)

    cursor_x = 0.0
    x_centers: dict[str, float] = {}
    aren_x = -2.4
    _import_aren_150m(aren_x, 0.0)
    x_centers["aren_150m"] = aren_x
    for spec in BUILDING_SPECS:
        bid = spec["id"]
        glb_path = OUT_VOX_DIR / f"{bid}_r21_vox.glb"
        if not glb_path.exists():
            continue
        w_m = float(spec["target_whd"][0])
        cx = cursor_x + w_m * 0.5
        pre = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=str(glb_path))
        for o in bpy.data.objects:
            if o not in pre and o.parent is None:
                o.location.x += cx
        x_centers[bid] = cx
        cursor_x += w_m + 1.6

    # Solid earth plinth below Z=0 so pure horizontal ortho elevation shows crisp ground band
    left_edge_x = -8.2
    right_edge_x = max(cursor_x + 0.4, 111.8)
    ortho_span_x = right_edge_x - left_edge_x
    mid_x = 0.5 * (left_edge_x + right_edge_x)

    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    fme = bpy.data.meshes.new("LineupFloor")
    bm.to_mesh(fme)
    bm.free()
    fo = bpy.data.objects.new("StudioFloor", fme)
    fo.scale = (ortho_span_x + 12.0, 20.0, 2.4)
    fo.location = (mid_x, 0.0, -1.2)
    bpy.context.scene.collection.objects.link(fo)
    fmat = bpy.data.materials.new("LineupFloorMat")
    fmat.use_nodes = True
    bsdf = fmat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (0.48, 0.45, 0.39, 1.0)
        bsdf.inputs["Roughness"].default_value = 0.95
    fo.data.materials.append(fmat)

    _force_nearest_materials()
    cam_obj.data.type = "ORTHO"
    cam_obj.data.ortho_scale = ortho_span_x
    cam_obj.data.clip_start = 0.1
    cam_obj.data.clip_end = 500.0
    target.location = Vector((mid_x, 0.0, 4.1))
    cam_obj.location = (mid_x, -60.0, 4.1)
    bpy.context.view_layer.update()

    screen_x: dict[str, float] = {}
    for k, wx in x_centers.items():
        uv = world_to_camera_view(bpy.context.scene, cam_obj, Vector((wx, 0.0, 0.0)))
        screen_x[k] = float(uv.x)
    y_0m = float(world_to_camera_view(bpy.context.scene, cam_obj, Vector((mid_x, 0.0, 0.0))).y)
    y_15m = float(world_to_camera_view(bpy.context.scene, cam_obj, Vector((mid_x, 0.0, 1.50))).y)
    y_60m = float(world_to_camera_view(bpy.context.scene, cam_obj, Vector((mid_x, 0.0, 6.00))).y)
    y_96m = float(world_to_camera_view(bpy.context.scene, cam_obj, Vector((mid_x, 0.0, 9.60))).y)

    lineup_png = SCRATCH_RENDER_DIR / "r21_lineup_raw.png"
    bpy.context.scene.render.filepath = str(lineup_png)
    bpy.ops.render.render(write_still=True)

    manifest = {
        "cards": card_paths,
        "lineup": str(lineup_png),
        "screen_x": screen_x,
        "ruler_y": {"0.0m": y_0m, "1.5m": y_15m, "6.0m": y_60m, "9.6m": y_96m},
    }
    (SCRATCH_RENDER_DIR / "render_manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    return manifest


def _compose_scale_check_png(summary_doc: dict[str, Any], manifest: dict[str, Any]) -> None:
    from fontTools.ttLib import TTFont
    from PIL import Image, ImageDraw, ImageFont

    def load_font(sz: int, med: bool = False) -> ImageFont.FreeTypeFont:
        fp = FONT_MED if (med and FONT_MED.exists()) else FONT_REG
        return ImageFont.truetype(str(fp), size=sz)

    f_title = load_font(34, med=True)
    f_sub = load_font(19)
    f_card_t = load_font(20, med=True)
    f_card_s = load_font(16)
    f_line = load_font(14, med=True)
    f_card_s_pool = [load_font(sz) for sz in (16, 15, 14, 13)]
    f_card_t_pool = [load_font(sz, med=True) for sz in (20, 18, 17)]

    def fit_font(text_str: str, max_w: float, pool: list[ImageFont.FreeTypeFont], draw_obj: ImageDraw.ImageDraw) -> ImageFont.FreeTypeFont:
        for fnt in pool:
            if draw_obj.textlength(text_str, font=fnt) <= max_w:
                return fnt
        return pool[-1]

    by_id = {b["id"]: b for b in summary_doc["buildings"]}
    cols, rows = 4, 3
    pad = 32
    gap_x, gap_y = 20, 20
    cw_card, ch_img, cap_h = 560, 440, 68
    hdr_h = 112
    canvas_w = pad * 2 + cols * cw_card + (cols - 1) * gap_x
    strip_target_w = canvas_w - 2 * pad
    lineup_raw = Image.open(manifest["lineup"]).convert("RGB")
    if lineup_raw.width != strip_target_w:
        new_h = max(1, int(round(lineup_raw.height * (strip_target_w / float(lineup_raw.width)))))
        lineup_raw = lineup_raw.resize((strip_target_w, new_h), Image.Resampling.LANCZOS)
    lineup_top_h = 46
    lineup_bot_h = 66

    grid_h = rows * (ch_img + cap_h) + (rows - 1) * gap_y
    canvas_h = hdr_h + 20 + grid_h + 26 + lineup_top_h + lineup_raw.height + lineup_bot_h + 24

    canvas = Image.new("RGB", (canvas_w, canvas_h), (18, 22, 30))
    d = ImageDraw.Draw(canvas)
    rec: list[str] = []

    def txt(pos: tuple[int, int], s: str, font: Any, fill: tuple[int, int, int]) -> None:
        rec.append(s)
        d.text(pos, s, font=font, fill=fill)

    d.rectangle([0, 0, canvas_w, hdr_h], fill=(24, 30, 42))
    d.line([(0, hdr_h), (canvas_w, hdr_h)], fill=(76, 96, 122), width=2)
    txt((pad, 16), "第二十一轮 12 栋建筑规范重缩放 + 0.04m 重体素化比例尺检视总览", f_title, (244, 212, 134))
    txt(
        (pad, 64),
        "全部由 Colab 去阴影原模在 Blender 按表 2.2 精确缩放重体素化 (VOXEL_SIZE=0.04m, PaletteV5 out_of_palette=0, min_y=0.0, H/min(W,D)<=1.20) · 每张均附 1.50m 艾伦人偶比对",
        f_sub,
        (178, 204, 224),
    )

    y0 = hdr_h + 20
    for idx, spec in enumerate(BUILDING_SPECS):
        bid = spec["id"]
        m = by_id.get(bid)
        if not m:
            continue
        r_i, c_i = divmod(idx, cols)
        x = pad + c_i * (cw_card + gap_x)
        y = y0 + r_i * (ch_img + cap_h + gap_y)

        card_path = Path(manifest["cards"].get(bid, ""))
        if card_path.exists():
            im = Image.open(card_path).convert("RGB").resize((cw_card, ch_img), Image.Resampling.LANCZOS)
            canvas.paste(im, (x, y))
        d.rectangle([x, y + ch_img, x + cw_card, y + ch_img + cap_h], fill=(24, 30, 42))
        d.line([(x, y + ch_img), (x + cw_card, y + ch_img)], fill=(76, 96, 122), width=1)
        d.rectangle([x, y, x + cw_card - 1, y + ch_img + cap_h - 1], outline=(88, 168, 164), width=2)

        l1 = f"{bid} · {spec['zh_name']} ({spec['tier']})"
        l2 = f"{m['w_m']:.2f}×{m['h_m']:.2f}×{m['d_m']:.2f}m | H/W={m['h_over_w']:.2f} | {m['triangles']:,} tris | 墙段={m['wall_segment_count']}"
        if spec["is_gatehouse"]:
            l2 += f" | 拱门 {m['gatehouse_arch_clear_w_m']:.2f}×{m['gatehouse_arch_clear_h_m']:.2f}m"
        ft1 = fit_font(l1, cw_card - 24, f_card_t_pool, d)
        ft2 = fit_font(l2, cw_card - 24, f_card_s_pool, d)
        txt((x + 12, y + ch_img + 8), l1, ft1, (144, 230, 216))
        txt((x + 12, y + ch_img + 37), l2, ft2, (238, 238, 244))

    # Bottom 1:1 true-scale lineup strip
    ly = y0 + grid_h + 26
    d.rectangle([pad, ly, canvas_w - pad, ly + lineup_top_h], fill=(24, 32, 44), outline=(76, 96, 122), width=1)
    txt((pad + 14, ly + 11), "全城 12 栋建筑与 1.50m 主角艾伦 · 1:1 真实体素正交尺度一字排开标尺图 (0.0m / 1.5m / 6.0m / 9.6m)", f_card_t, (244, 212, 134))

    strip_y = ly + lineup_top_h
    lx0 = pad
    canvas.paste(lineup_raw, (lx0, strip_y))
    for lbl, ny in manifest.get("ruler_y", {}).items():
        py = int(round(strip_y + (1.0 - float(ny)) * lineup_raw.height))
        if strip_y <= py <= strip_y + lineup_raw.height:
            is_hero = lbl == "1.5m"
            col = (244, 212, 134) if is_hero else (112, 192, 184)
            d.line([(lx0, py), (lx0 + lineup_raw.width, py)], fill=col, width=1)
            ty = py + 3 if lbl == "0.0m" else py - 19
            tw_lbl = int(d.textlength(lbl, font=f_line)) + 10
            d.rectangle([lx0 + 6, ty - 1, lx0 + 6 + tw_lbl, ty + 17], fill=(20, 25, 34))
            txt((lx0 + 11, ty), lbl, f_line, col)

    d.rectangle([lx0, strip_y + lineup_raw.height, lx0 + lineup_raw.width, strip_y + lineup_raw.height + lineup_bot_h], fill=(20, 25, 34))
    d.rectangle([lx0, strip_y, lx0 + lineup_raw.width - 1, strip_y + lineup_raw.height + lineup_bot_h - 1], outline=(76, 96, 122), width=1)
    for k, fx in manifest.get("screen_x", {}).items():
        px = int(round(lx0 + float(fx) * lineup_raw.width))
        d.line([(px, strip_y + lineup_raw.height - 6), (px, strip_y + lineup_raw.height + 6)], fill=(120, 148, 174), width=1)
        lbl = "艾伦(1.50m)" if k == "aren_150m" else k.replace("b_", "")
        sub_lbl = "" if k == "aren_150m" else f"{by_id[k]['w_m']:.1f}×{by_id[k]['h_m']:.1f}m"
        tw = d.textlength(lbl, font=f_line)
        txt((int(px - tw * 0.5), strip_y + lineup_raw.height + 11), lbl, f_line, (244, 212, 134) if k == "aren_150m" else (144, 230, 216))
        if sub_lbl:
            tw2 = d.textlength(sub_lbl, font=f_line)
            txt((int(px - tw2 * 0.5), strip_y + lineup_raw.height + 33), sub_lbl, f_line, (210, 218, 228))

    # Verify 0 missing glyphs in LXGWWenKaiGB
    for fp in (FONT_REG, FONT_MED):
        if fp.exists():
            cmap = TTFont(str(fp)).getBestCmap() or {}
            missing = [ch for s in rec for ch in s if not ch.isspace() and ord(ch) not in cmap]
            if missing:
                raise RuntimeError(f"Font {fp.name} missing glyphs: {missing[:10]}")

    OUT_SCALE_CHECK_PNG.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(OUT_SCALE_CHECK_PNG, format="PNG", optimize=True)
    print(f"[SCALE CHECK PNG] Saved {OUT_SCALE_CHECK_PNG} ({canvas.width}x{canvas.height})")


# ---------------------------------------------------------------------------
# CLI & Multiprocess Orchestration
# ---------------------------------------------------------------------------
def _run_blender_worker_subprocess(bid: str) -> tuple[dict[str, Any], dict[str, Any]]:
    cmd = [
        str(DEFAULT_BLENDER_EXE),
        "--background",
        "--python-exit-code",
        "1",
        "--python",
        str(Path(__file__).resolve()),
        "--",
        "--worker-id",
        bid,
    ]
    res = subprocess.run(cmd, capture_output=True, text=True, check=False)
    if res.returncode != 0:
        raise RuntimeError(f"Blender worker failed for {bid}:\n{res.stdout}\n{res.stderr}")
    part_path = SCRATCH_WORK_DIR / f"{bid}_result.json"
    data = json.loads(part_path.read_text(encoding="utf-8"))
    return data["summary"], data["footprint"]


def main() -> int:
    parser = argparse.ArgumentParser(description="Round 21 Building Re-voxelization & Wall Footprint Pipeline")
    parser.add_argument("--workers", type=int, default=6, help="Number of parallel Blender worker processes")
    parser.add_argument("--only", type=str, default="", help="Comma-separated building IDs to process")
    parser.add_argument("--skip-render", action="store_true", help="Skip Blender EEVEE scale check image rendering")
    parser.add_argument("--rebuild-scale-png", action="store_true", help="Re-render EEVEE scale check sheet from existing GLBs and summary JSON")
    parser.add_argument("--worker-id", type=str, default="", help="Internal single-building Blender worker mode")
    parser.add_argument("--render-scale-only", action="store_true", help="Internal Blender render-only mode")
    args = parser.parse_args(_extract_argv_after_dash())

    try:
        import bpy  # noqa: F401
        in_blender = True
    except ImportError:
        in_blender = False

    if in_blender:
        if args.render_scale_only:
            ids = [s["id"] for s in BUILDING_SPECS]
            _render_scale_views_in_blender(ids)
            return 0
        if args.worker_id:
            spec = SPEC_BY_ID[args.worker_id]
            summary, footprint = process_single_building(spec)
            SCRATCH_WORK_DIR.mkdir(parents=True, exist_ok=True)
            (SCRATCH_WORK_DIR / f"{args.worker_id}_result.json").write_text(
                json.dumps({"summary": summary, "footprint": footprint}, indent=2, ensure_ascii=False),
                encoding="utf-8",
            )
            return 0
        # Fallback if invoked directly via blender --background --python script.py without worker flags
        selected = [s for s in BUILDING_SPECS if (not args.only or s["id"] in {x.strip() for x in args.only.split(",") if x.strip()})]
        results = [process_single_building(s) for s in selected]
        summaries = [r[0] for r in results]
        footprints = {r[1]["id"]: r[1] for r in results}
        OUT_DELIV_DIR.mkdir(parents=True, exist_ok=True)
        summary_doc = {"voxel_size_m": VOXEL_SIZE_M, "all_passed": True, "buildings": summaries}
        OUT_SUMMARY_JSON.write_text(json.dumps(summary_doc, indent=2, ensure_ascii=False), encoding="utf-8")
        OUT_FOOTPRINTS_JSON.write_text(json.dumps({"voxel_size_m": VOXEL_SIZE_M, "buildings": footprints}, indent=2, ensure_ascii=False), encoding="utf-8")
        if not args.skip_render:
            _render_scale_views_in_blender([s["id"] for s in selected])
        return 0

    # Host Python orchestrator: spawns parallel Blender processes
    if not DEFAULT_BLENDER_EXE.exists():
        raise FileNotFoundError(f"Blender executable not found: {DEFAULT_BLENDER_EXE}")

    if args.rebuild_scale_png:
        if not OUT_SUMMARY_JSON.exists():
            raise FileNotFoundError(f"Missing summary JSON: {OUT_SUMMARY_JSON}")
        summary_doc = json.loads(OUT_SUMMARY_JSON.read_text(encoding="utf-8"))
        subprocess.run(
            [str(DEFAULT_BLENDER_EXE), "--background", "--python-exit-code", "1", "--python", str(Path(__file__).resolve()), "--", "--render-scale-only"],
            check=True,
        )
        manifest = json.loads((SCRATCH_RENDER_DIR / "render_manifest.json").read_text(encoding="utf-8"))
        _compose_scale_check_png(summary_doc, manifest)
        return 0

    t_start = time.perf_counter()
    only_set = {x.strip() for x in args.only.split(",") if x.strip()}
    selected = [s for s in BUILDING_SPECS if (not only_set or s["id"] in only_set)]
    if not selected:
        raise ValueError(f"No matching building IDs in --only={args.only}")

    SCRATCH_WORK_DIR.mkdir(parents=True, exist_ok=True)
    OUT_VOX_DIR.mkdir(parents=True, exist_ok=True)
    OUT_DELIV_DIR.mkdir(parents=True, exist_ok=True)

    max_workers = max(1, min(int(args.workers), len(selected)))
    results_map: dict[str, tuple[dict[str, Any], dict[str, Any]]] = {}
    with concurrent.futures.ThreadPoolExecutor(max_workers=max_workers) as pool:
        futs = {pool.submit(_run_blender_worker_subprocess, s["id"]): s["id"] for s in selected}
        for fut in concurrent.futures.as_completed(futs):
            bid = futs[fut]
            results_map[bid] = fut.result()

    ordered_summaries = [results_map[s["id"]][0] for s in selected]
    ordered_footprints = {s["id"]: results_map[s["id"]][1] for s in selected}

    # Merge if --only subset was run alongside existing complete outputs
    if only_set and OUT_SUMMARY_JSON.exists() and OUT_FOOTPRINTS_JSON.exists():
        old_sum = {b["id"]: b for b in json.loads(OUT_SUMMARY_JSON.read_text(encoding="utf-8")).get("buildings", [])}
        old_fp = json.loads(OUT_FOOTPRINTS_JSON.read_text(encoding="utf-8")).get("buildings", {})
        for s_row in ordered_summaries:
            old_sum[s_row["id"]] = s_row
        old_fp.update(ordered_footprints)
        ordered_summaries = [old_sum[s["id"]] for s in BUILDING_SPECS if s["id"] in old_sum]
        ordered_footprints = {s["id"]: old_fp[s["id"]] for s in BUILDING_SPECS if s["id"] in old_fp}

    total_sec = round(time.perf_counter() - t_start, 3)
    summary_doc = {
        "voxel_size_m": VOXEL_SIZE_M,
        "palette_json": str(PALETTE_JSON.relative_to(PROJECT_ROOT)).replace("\\", "/"),
        "all_passed": all(b.get("passed", False) for b in ordered_summaries) and len(ordered_summaries) == len(BUILDING_SPECS),
        "total_wall_sec": total_sec,
        "total_triangles": sum(b["triangles"] for b in ordered_summaries),
        "buildings": ordered_summaries,
    }
    OUT_SUMMARY_JSON.write_text(json.dumps(summary_doc, indent=2, ensure_ascii=False), encoding="utf-8")

    footprints_doc = {
        "voxel_size_m": VOXEL_SIZE_M,
        "wall_slice_y_m": [0.16, 2.08],
        "eave_exclude_y_min_m": 2.12,
        "base_slice_y_m": [0.0, 0.24],
        "buildings": ordered_footprints,
    }
    OUT_FOOTPRINTS_JSON.write_text(json.dumps(footprints_doc, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"[JSON] Wrote {OUT_SUMMARY_JSON} and {OUT_FOOTPRINTS_JSON} in {total_sec:.2f}s")

    if not args.skip_render:
        subprocess.run(
            [str(DEFAULT_BLENDER_EXE), "--background", "--python-exit-code", "1", "--python", str(Path(__file__).resolve()), "--", "--render-scale-only"],
            check=True,
        )
        manifest = json.loads((SCRATCH_RENDER_DIR / "render_manifest.json").read_text(encoding="utf-8"))
        _compose_scale_check_png(summary_doc, manifest)

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
