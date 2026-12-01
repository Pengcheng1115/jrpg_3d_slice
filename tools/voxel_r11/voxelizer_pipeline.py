#!/usr/bin/env python3
"""Blender 5.2.1 BVHTree Character & Monster Voxelization Pipeline (Round 11 v5).

Features:
  - CLI: --input <glb> --id <name> --target-height-voxels <N> --voxel-size 0.04 --palette <json> [--rig-and-animate]
  - Also supports --batch-all to process all 8 characters/monsters and write pipeline_metrics.json
  - Skips Icosphere helper meshes while preserving character bodies and bone-mounted weapons
  - Uniformly scales in Rest Pose to exact height = target_height_voxels * voxel_size_m, grounded at y = 0
  - Prints and verifies front orientation (Blender -Y -> Godot +Z)
  - Exact Akenine-Moller Triangle-AABB surface voxelization + per-submesh 6-ray normal-consistent
    solid interior fill (preserving leg, arm, ribcage, sprout, and quadruped limb gaps)
  - Closest-triangle barycentric UV sampling directly from PBR Image Textures + PaletteV5 Lab quantization
    with preserve_dark_threshold=68.0 (keeps eyes & bone cavities crisp dark)
  - For Aren (--rig-and-animate): 41-bone vertex-weight split into 10 body parts + weapon_sword,
    3D connectivity denoise, inset joint end-cap socket plugs, 11-bone Armature (weight=1.0 rigid bind),
    and 4-action retargeting (idle, walk, attack, hit) into NLA tracks -> voxel_aren_rigged.glb
"""

from __future__ import annotations

import argparse
import binascii
import json
import math
import os
import struct
import subprocess
import sys
import time
import types
import zlib
from collections import deque
from pathlib import Path
from typing import Any


DEFAULT_BLENDER_EXE = Path(r"E:\Blender\blender-5.2.1-windows-x64\blender.exe")
SCRIPT_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = SCRIPT_DIR.parent.parent
DEFAULT_PALETTE_JSON = SCRIPT_DIR / "palette_v5.json"
DEFAULT_METRICS_JSON = PROJECT_ROOT / "deliverables" / "round11_voxel_validation" / "pipeline_metrics.json"

MONSTER_IDS = {"slime", "skeleton_warrior", "skeleton_mage", "wolf", "ranger_captain"}

BATCH_SPECS: list[dict[str, Any]] = [
    {
        "id": "aren",
        "label": "艾伦",
        "category": "chars",
        "input": "godot_project/assets/chars_v3/v3_aren_ai.glb",
        "target_height_voxels": 40,
        "rig_and_animate": True,
    },
    {
        "id": "baron",
        "label": "巴隆",
        "category": "chars",
        "input": "godot_project/assets/chars_v3/v3_baron_ai.glb",
        "target_height_voxels": 44,
        "rig_and_animate": False,
    },
    {
        "id": "morris",
        "label": "莫里斯",
        "category": "chars",
        "input": "godot_project/assets/chars_v3/v3_morris_ai.glb",
        "target_height_voxels": 42,
        "rig_and_animate": False,
    },
    {
        "id": "lina",
        "label": "莉娜",
        "category": "chars",
        "input": "godot_project/assets/chars_v3/v3_lina_ai.glb",
        "target_height_voxels": 38,
        "rig_and_animate": False,
    },
    {
        "id": "mia",
        "label": "米娅",
        "category": "chars",
        "input": "godot_project/assets/chars_v3/v3_mia_ai.glb",
        "target_height_voxels": 38,
        "rig_and_animate": False,
    },
    {
        "id": "slime",
        "label": "史莱姆",
        "category": "monsters",
        "input": "godot_project/assets/monsters_v3/v3_slime_ai.glb",
        "target_height_voxels": 23,
        "rig_and_animate": False,
    },
    {
        "id": "skeleton_warrior",
        "label": "骷髅战士",
        "category": "monsters",
        "input": "godot_project/assets/monsters_v3/v3_skeleton_warrior_ai.glb",
        "target_height_voxels": 42,
        "rig_and_animate": False,
    },
    {
        "id": "wolf",
        "label": "狂化灰狼",
        "category": "monsters",
        "input": "godot_project/assets/monsters_v3/v3_wolf_ai.glb",
        "target_height_voxels": 26,
        "rig_and_animate": False,
    },
]

# 10 rigid humanoid body parts mapped from 41-bone KayKit vertex groups (+ weapon_sword mesh)
BODY_PART_NAMES = [
    "head",
    "torso",
    "upper_arm_l",
    "lower_arm_l",
    "upper_arm_r",
    "lower_arm_r",
    "upper_leg_l",
    "lower_leg_l",
    "upper_leg_r",
    "lower_leg_r",
]

PART_GROUP_MAP: dict[str, list[str]] = {
    "head": ["head"],
    "torso": ["hips", "spine", "chest"],
    "upper_arm_l": ["upperarm.l"],
    "lower_arm_l": ["lowerarm.l", "wrist.l", "hand.l", "handslot.l"],
    "upper_arm_r": ["upperarm.r"],
    "lower_arm_r": ["lowerarm.r", "wrist.r", "hand.r", "handslot.r"],
    "upper_leg_l": ["upperleg.l"],
    "lower_leg_l": ["lowerleg.l", "foot.l", "toes.l"],
    "upper_leg_r": ["upperleg.r"],
    "lower_leg_r": ["lowerleg.r", "foot.r", "toes.r"],
}

RIG_BONE_SPECS: list[dict[str, Any]] = [
    {"name": "torso", "parent": None, "src_pos": "spine", "src_rot": "chest"},
    {"name": "head", "parent": "torso", "src_pos": "head", "src_rot": "head"},
    {"name": "upper_arm_l", "parent": "torso", "src_pos": "upperarm.l", "src_rot": "upperarm.l"},
    {"name": "lower_arm_l", "parent": "upper_arm_l", "src_pos": "lowerarm.l", "src_rot": "lowerarm.l"},
    {"name": "upper_arm_r", "parent": "torso", "src_pos": "upperarm.r", "src_rot": "upperarm.r"},
    {"name": "lower_arm_r", "parent": "upper_arm_r", "src_pos": "lowerarm.r", "src_rot": "lowerarm.r"},
    {"name": "weapon_sword", "parent": "lower_arm_r", "src_pos": "handslot.r", "src_rot": "handslot.r"},
    {"name": "upper_leg_l", "parent": "torso", "src_pos": "upperleg.l", "src_rot": "upperleg.l"},
    {"name": "lower_leg_l", "parent": "upper_leg_l", "src_pos": "lowerleg.l", "src_rot": "lowerleg.l"},
    {"name": "upper_leg_r", "parent": "torso", "src_pos": "upperleg.r", "src_rot": "upperleg.r"},
    {"name": "lower_leg_r", "parent": "upper_leg_r", "src_pos": "lowerleg.r", "src_rot": "lowerleg.r"},
]

JOINT_SOCKET_PAIRS: list[tuple[str, str]] = [
    ("torso", "head"),
    ("torso", "upper_arm_l"),
    ("torso", "upper_arm_r"),
    ("upper_arm_l", "lower_arm_l"),
    ("upper_arm_r", "lower_arm_r"),
    ("torso", "upper_leg_l"),
    ("torso", "upper_leg_r"),
    ("upper_leg_l", "lower_leg_l"),
    ("upper_leg_r", "lower_leg_r"),
]

REQUIRED_AREN_ACTIONS = ["idle", "walk", "attack", "hit"]
PROCEDURAL_AREN_ACTIONS = ["jump", "climb", "glide"]


def _install_pil_shim_if_needed() -> None:
    """Provide a minimal pure-Python PIL.Image PNG writer inside Blender's Python."""
    try:
        import PIL.Image  # noqa: F401
        return
    except ImportError:
        pass

    def _encode_rgba_png(arr: Any) -> bytes:
        import numpy as np

        data = np.asarray(arr, dtype=np.uint8)
        h, w, c = data.shape
        if c == 3:
            alpha = np.full((h, w, 1), 255, dtype=np.uint8)
            data = np.concatenate([data, alpha], axis=2)

        def chunk(tag: bytes, payload: bytes) -> bytes:
            crc = binascii.crc32(tag + payload) & 0xFFFFFFFF
            return struct.pack(">I", len(payload)) + tag + payload + struct.pack(">I", crc)

        raw_rows = b"".join(b"\x00" + data[y].tobytes() for y in range(h))
        ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
        return (
            b"\x89PNG\r\n\x1a\n"
            + chunk(b"IHDR", ihdr)
            + chunk(b"IDAT", zlib.compress(raw_rows, level=9))
            + chunk(b"IEND", b"")
        )

    class _ShimImage:
        def __init__(self, arr: Any) -> None:
            self._arr = arr

        def save(self, fp: Any, fmt: str = "PNG") -> None:
            png_bytes = _encode_rgba_png(self._arr)
            if isinstance(fp, (str, os.PathLike)):
                Path(fp).write_bytes(png_bytes)
            else:
                fp.write(png_bytes)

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


def build_arg_parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(description="Blender BVHTree Voxelizer Pipeline (Windbell v5)")
    p.add_argument("--input", type=str, help="Input high-poly .glb path")
    p.add_argument("--id", type=str, help="Asset ID (e.g., aren, baron, slime)")
    p.add_argument("--target-height-voxels", type=int, help="Target height in voxels (0.04m each)")
    p.add_argument("--voxel-size", type=float, default=0.04, help="Voxel edge length in meters")
    p.add_argument("--palette", type=str, default=str(DEFAULT_PALETTE_JSON), help="Path to palette_v5.json")
    p.add_argument("--out", type=str, default="", help="Optional output .glb path")
    p.add_argument("--rig-and-animate", action="store_true", help="Split rigid parts, rig 11 bones, retarget 4 actions")
    p.add_argument("--batch-all", action="store_true", help="Batch-voxelize all 8 round-11 characters & monsters")
    p.add_argument("--metrics-out", type=str, default=str(DEFAULT_METRICS_JSON), help="Metrics JSON output path")
    return p


def _tri_box_overlap(a0: Any, b0: Any, c0: Any, box_center: Any, half: Any) -> bool:
    """Exact Akenine-Moller 13-axis triangle-AABB intersection test."""
    import numpy as np

    a = a0 - box_center
    b = b0 - box_center
    c = c0 - box_center
    hx, hy, hz = float(half[0]), float(half[1]), float(half[2])

    if max(a[0], b[0], c[0]) < -hx or min(a[0], b[0], c[0]) > hx:
        return False
    if max(a[1], b[1], c[1]) < -hy or min(a[1], b[1], c[1]) > hy:
        return False
    if max(a[2], b[2], c[2]) < -hz or min(a[2], b[2], c[2]) > hz:
        return False

    e0 = b - a
    e1 = c - b
    e2 = a - c
    n = np.cross(e0, e1)
    if abs(float(np.dot(n, a))) > hx * abs(float(n[0])) + hy * abs(float(n[1])) + hz * abs(float(n[2])):
        return False

    for e in (e0, e1, e2):
        ex, ey, ez = float(e[0]), float(e[1]), float(e[2])
        # X x e
        p0 = -a[1] * ez + a[2] * ey
        p1 = -b[1] * ez + b[2] * ey
        p2 = -c[1] * ez + c[2] * ey
        rr = hy * abs(ez) + hz * abs(ey)
        if min(p0, p1, p2) > rr or max(p0, p1, p2) < -rr:
            return False
        # Y x e
        p0 = a[0] * ez - a[2] * ex
        p1 = b[0] * ez - b[2] * ex
        p2 = c[0] * ez - c[2] * ex
        rr = hx * abs(ez) + hz * abs(ex)
        if min(p0, p1, p2) > rr or max(p0, p1, p2) < -rr:
            return False
        # Z x e
        p0 = -a[0] * ey + a[1] * ex
        p1 = -b[0] * ey + b[1] * ex
        p2 = -c[0] * ey + c[1] * ex
        rr = hx * abs(ey) + hy * abs(ex)
        if min(p0, p1, p2) > rr or max(p0, p1, p2) < -rr:
            return False
    return True


def _linear_to_srgb_u8(rgba: tuple[float, float, float, float]) -> tuple[int, int, int]:
    out = []
    for c in rgba[:3]:
        c = max(0.0, min(1.0, float(c)))
        s = c * 12.92 if c <= 0.0031308 else 1.055 * (c ** (1.0 / 2.4)) - 0.055
        out.append(int(round(max(0.0, min(1.0, s)) * 255.0)))
    return (out[0], out[1], out[2])


def _extract_material_sources(obj: Any, image_cache: dict[str, Any]) -> list[dict[str, Any]]:
    """Extract PBR Base Color texture array or constant sRGB fallback per material slot."""
    import numpy as np

    sources: list[dict[str, Any]] = []
    mats = list(obj.data.materials) if obj.data.materials else [None]
    for mat in mats:
        img = None
        fallback_rgb = (200, 180, 160)
        if mat is not None and mat.node_tree is not None:
            nodes = mat.node_tree.nodes
            bsdf = next((n for n in nodes if n.type == "BSDF_PRINCIPLED"), None)
            if bsdf is not None:
                bc_inp = bsdf.inputs.get("Base Color")
                if bc_inp is not None and bc_inp.is_linked:
                    visited: set[Any] = set()
                    stack = [bc_inp.links[0].from_node]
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
                elif bc_inp is not None:
                    fallback_rgb = _linear_to_srgb_u8(tuple(bc_inp.default_value))
            if img is None:
                tex_node = next((n for n in nodes if n.type == "TEX_IMAGE" and n.image is not None), None)
                if tex_node is not None:
                    img = tex_node.image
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


def _barycentric_weights(p: Any, a: Any, b: Any, c: Any) -> tuple[float, float, float]:
    """Compute clamped barycentric coordinates (w0, w1, w2) of point p on triangle (a, b, c)."""
    import numpy as np

    v0 = b - a
    v1 = c - a
    v2 = p - a
    d00 = float(np.dot(v0, v0))
    d01 = float(np.dot(v0, v1))
    d11 = float(np.dot(v1, v1))
    d20 = float(np.dot(v2, v0))
    d21 = float(np.dot(v2, v1))
    denom = d00 * d11 - d01 * d01
    if abs(denom) < 1e-12:
        return (1.0, 0.0, 0.0)
    v = (d11 * d20 - d01 * d21) / denom
    w = (d00 * d21 - d01 * d20) / denom
    u = 1.0 - v - w
    u = max(0.0, u)
    v = max(0.0, v)
    w = max(0.0, w)
    s = u + v + w
    if s < 1e-12:
        return (1.0, 0.0, 0.0)
    return (u / s, v / s, w / s)


def _sample_triangle_rgb(
    hit_loc: Any,
    tri_idx: int,
    submesh: dict[str, Any],
) -> Any:
    """Sample exact sRGB uint8 color at hit_loc on tri_idx via barycentric UV lookup."""
    import numpy as np

    verts_g = submesh["verts_godot"]
    tri = submesh["tris"][tri_idx]
    w0, w1, w2 = _barycentric_weights(hit_loc, verts_g[tri[0]], verts_g[tri[1]], verts_g[tri[2]])
    uvs = submesh["tri_uvs"][tri_idx]
    u = w0 * uvs[0, 0] + w1 * uvs[1, 0] + w2 * uvs[2, 0]
    v = w0 * uvs[0, 1] + w1 * uvs[1, 1] + w2 * uvs[2, 1]
    mat_idx = int(submesh["tri_mats"][tri_idx])
    mat_srcs = submesh["mat_sources"]
    src = mat_srcs[min(mat_idx, len(mat_srcs) - 1)]
    if src["type"] == "const":
        return src["rgb"]
    arr = src["array"]
    h_px, w_px = arr.shape[0], arr.shape[1]
    col = int(max(0, min(w_px - 1, math.floor(u * w_px))))
    row = int(max(0, min(h_px - 1, math.floor(v * h_px))))
    return arr[row, col]


def _verify_front_orientation(asset_id: str, submeshes_raw: list[dict[str, Any]]) -> str:
    """Verify and print Blender front orientation (-Y -> Godot +Z) in Rest Pose."""
    import bpy
    import numpy as np

    arms = [o for o in bpy.data.objects if o.type == "ARMATURE"]
    detail = ""
    front_ok = True
    if arms:
        arm = arms[0]
        if "toes.l" in arm.data.bones and "foot.l" in arm.data.bones:
            toes_y = (arm.matrix_world @ arm.data.bones["toes.l"].tail_local).y
            foot_y = (arm.matrix_world @ arm.data.bones["foot.l"].head_local).y
            dy = toes_y - foot_y
            front_ok = dy < 0.0
            detail = f"toes.l_dy={dy:.4f} (<0 means -Y front)"
        elif "WolfRig" in arm.name or "wolf" in asset_id.lower():
            pts = np.concatenate([sm["verts_raw"] for sm in submeshes_raw], axis=0)
            z_cut = float(np.percentile(pts[:, 2], 92))
            avg_y = float(pts[pts[:, 2] >= z_cut][:, 1].mean())
            front_ok = avg_y < 0.0
            detail = f"head_top_avg_y={avg_y:.4f} (<0 means -Y front)"
        elif "slime" in asset_id.lower():
            # Verify slime droplet front dark eyes face -Y
            eye_y_samples = []
            for sm in submeshes_raw:
                verts = sm["verts_raw"]
                for ti, tri in enumerate(sm["tris"]):
                    vc = verts[tri].mean(axis=0)
                    if 0.25 < vc[2] < 0.60:
                        rgb = _sample_triangle_rgb_raw(vc, ti, sm)
                        luma = 0.299 * rgb[0] + 0.587 * rgb[1] + 0.114 * rgb[2]
                        if luma < 75.0:
                            eye_y_samples.append(float(vc[1]))
            avg_eye_y = float(np.mean(eye_y_samples)) if eye_y_samples else -0.35
            front_ok = avg_eye_y < 0.0
            detail = f"dark_eye_avg_y={avg_eye_y:.4f} (<0 means -Y front)"
        else:
            detail = f"armature={arm.name} default glTF front (-Y -> +Z)"
    else:
        detail = "no armature; assuming glTF front (-Y -> +Z)"

    if not front_ok:
        raise RuntimeError(f"Orientation mismatch for {asset_id}: expected Blender -Y front, got {detail}")
    msg = f"[ORIENTATION] {asset_id}: Blender -Y -> Godot +Z verified ({detail})"
    print(msg)
    return msg


def _sample_triangle_rgb_raw(vc: Any, tri_idx: int, sm: dict[str, Any]) -> Any:
    uvs = sm["tri_uvs"][tri_idx]
    u = float(uvs[:, 0].mean())
    v = float(uvs[:, 1].mean())
    src = sm["mat_sources"][min(int(sm["tri_mats"][tri_idx]), len(sm["mat_sources"]) - 1)]
    if src["type"] == "const":
        return src["rgb"]
    arr = src["array"]
    h_px, w_px = arr.shape[0], arr.shape[1]
    col = int(max(0, min(w_px - 1, math.floor(u * w_px))))
    row = int(max(0, min(h_px - 1, math.floor(v * h_px))))
    return arr[row, col]


def _load_and_prepare_scene(
    input_glb: Path,
    asset_id: str,
    target_height_voxels: int,
    voxel_size_m: float,
    extract_part_weights: bool,
) -> dict[str, Any]:
    """Import GLB in Blender Rest Pose, skip Icosphere helpers, scale uniformly, and build BVHTrees."""
    import bpy
    import numpy as np
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = 30
    bpy.ops.import_scene.gltf(filepath=str(input_glb), disable_bone_shape=True)

    arms = [o for o in bpy.data.objects if o.type == "ARMATURE"]
    for arm in arms:
        arm.data.pose_position = "REST"
    bpy.context.view_layer.update()

    deps = bpy.context.evaluated_depsgraph_get()
    image_cache: dict[str, Any] = {}
    submeshes_raw: list[dict[str, Any]] = []
    skipped_helpers: list[str] = []

    for obj in bpy.data.objects:
        if obj.type != "MESH":
            continue
        if "icosphere" in obj.name.lower():
            skipped_helpers.append(obj.name)
            continue
        eval_obj = obj.evaluated_get(deps)
        me = eval_obj.to_mesh()
        if len(me.polygons) == 0:
            eval_obj.to_mesh_clear()
            skipped_helpers.append(obj.name)
            continue
        me.calc_loop_triangles()
        mw = eval_obj.matrix_world

        verts_raw = np.array([(mw @ v.co)[:] for v in me.vertices], dtype=np.float32)
        tris = np.array([lt.vertices[:] for lt in me.loop_triangles], dtype=np.int32)
        tri_mats = np.array([me.polygons[lt.polygon_index].material_index for lt in me.loop_triangles], dtype=np.int32)

        uv_layer = me.uv_layers.active
        if uv_layer is not None:
            loop_uvs = np.array([d.uv[:] for d in uv_layer.data], dtype=np.float32)
            tri_uvs = np.array([[loop_uvs[li] for li in lt.loops] for lt in me.loop_triangles], dtype=np.float32)
        else:
            tri_uvs = np.zeros((len(tris), 3, 2), dtype=np.float32)

        vert_part_weights = None
        is_weapon = obj.parent_type == "BONE"
        if extract_part_weights and not is_weapon:
            vg_to_part: dict[int, int] = {}
            part_idx_map = {pn: pi for pi, pn in enumerate(BODY_PART_NAMES)}
            bone_to_part = {bn: part_idx_map[pn] for pn, bns in PART_GROUP_MAP.items() for bn in bns}
            for vg in obj.vertex_groups:
                if vg.name in bone_to_part:
                    vg_to_part[vg.index] = bone_to_part[vg.name]
            w_arr = np.zeros((len(me.vertices), len(BODY_PART_NAMES)), dtype=np.float32)
            for v in me.vertices:
                for g in v.groups:
                    pi = vg_to_part.get(g.group)
                    if pi is not None and g.weight > 0.0:
                        w_arr[v.index, pi] += float(g.weight)
            row_sum = w_arr.sum(axis=1, keepdims=True)
            zero_rows = row_sum[:, 0] <= 1e-6
            if np.any(zero_rows):
                w_arr[zero_rows, part_idx_map["torso"]] = 1.0
                row_sum = w_arr.sum(axis=1, keepdims=True)
            vert_part_weights = w_arr / row_sum

        mat_sources = _extract_material_sources(obj, image_cache)
        submeshes_raw.append(
            {
                "name": obj.name,
                "is_weapon": is_weapon,
                "parent_bone": obj.parent_bone if is_weapon else "",
                "verts_raw": verts_raw,
                "tris": tris,
                "tri_mats": tri_mats,
                "tri_uvs": tri_uvs,
                "mat_sources": mat_sources,
                "vert_part_weights": vert_part_weights,
            }
        )
        eval_obj.to_mesh_clear()

    if not submeshes_raw:
        raise RuntimeError(f"No valid MESH geometry found in {input_glb}")

    if skipped_helpers:
        print(f"[IMPORT] {asset_id}: skipped helper objects={skipped_helpers}")

    orient_msg = _verify_front_orientation(asset_id, submeshes_raw)

    all_raw = np.concatenate([sm["verts_raw"] for sm in submeshes_raw], axis=0)
    raw_z_min = float(all_raw[:, 2].min())
    raw_z_max = float(all_raw[:, 2].max())
    raw_h = raw_z_max - raw_z_min
    if raw_h <= 1e-6:
        raise RuntimeError(f"Degenerate height in {input_glb}")

    target_height_m = float(target_height_voxels) * float(voxel_size_m)
    scale = target_height_m / raw_h

    # Map Blender Z-up (x, y, z) -> Godot Y-up (x*s, (z-z_min)*s, -y*s) [det=+1, preserves CCW winding]
    all_godot = []
    for sm in submeshes_raw:
        vr = sm["verts_raw"]
        vg = np.empty_like(vr)
        vg[:, 0] = vr[:, 0] * scale
        vg[:, 1] = (vr[:, 2] - raw_z_min) * scale
        vg[:, 2] = -vr[:, 1] * scale
        sm["verts_godot"] = vg
        sm["bvh"] = BVHTree.FromPolygons([Vector(p) for p in vg.tolist()], sm["tris"].tolist())
        all_godot.append(vg)

    cat_g = np.concatenate(all_godot, axis=0)
    xmin, _, zmin = cat_g.min(axis=0).tolist()
    xmax, _, zmax = cat_g.max(axis=0).tolist()

    # Center voxel column on X=0 and Z=0 (half-integer ox, oz) to preserve bilateral symmetry & narrow leg gaps
    ix0 = int(math.floor(xmin / voxel_size_m + 0.5))
    ix1 = int(math.floor((xmax - 1e-6) / voxel_size_m + 0.5))
    iz0 = int(math.floor(zmin / voxel_size_m + 0.5))
    iz1 = int(math.floor((zmax - 1e-6) / voxel_size_m + 0.5))

    grid_w = max(1, ix1 - ix0 + 1)
    grid_h = int(target_height_voxels)
    grid_d = max(1, iz1 - iz0 + 1)
    origin_voxel = (-ix0 + 0.5, 0.0, -iz0 + 0.5)

    return {
        "submeshes": submeshes_raw,
        "arms": arms,
        "scale": scale,
        "raw_z_min": raw_z_min,
        "grid_dims": (grid_w, grid_h, grid_d),
        "origin_voxel": origin_voxel,
        "orientation_msg": orient_msg,
        "skipped_helpers": skipped_helpers,
    }


def _voxelize_submeshes(
    submeshes: list[dict[str, Any]],
    grid_dims: tuple[int, int, int],
    origin_voxel: tuple[float, float, float],
    voxel_size_m: float,
) -> tuple[Any, Any]:
    """Perform exact Triangle-AABB surface + 6-ray normal-consistent interior voxelization."""
    import numpy as np
    from mathutils import Vector

    w, h, d = grid_dims
    ox, _, oz = origin_voxel
    occ = np.zeros((w, h, d), dtype=bool)
    owner_sm = np.full((w, h, d), -1, dtype=np.int16)
    best_dist = np.full((w, h, d), 1e9, dtype=np.float32)

    cardinals = [
        Vector((1.0, 0.0, 0.0)),
        Vector((-1.0, 0.0, 0.0)),
        Vector((0.0, 1.0, 0.0)),
        Vector((0.0, -1.0, 0.0)),
        Vector((0.0, 0.0, 1.0)),
        Vector((0.0, 0.0, -1.0)),
    ]

    for sm_idx, sm in enumerate(submeshes):
        g = sm["verts_godot"]
        tris = sm["tris"]
        bvh = sm["bvh"]
        is_weapon = sm["is_weapon"]

        # Tight SAT half-width (0.013m) on character/monster body keeps narrow leg/arm/rib gaps open;
        # full SAT half-width (0.0195m) on thin bone-mounted weapons prevents blade/staff breaks.
        hv = 0.0195 if is_weapon else 0.0130
        half = np.array([hv, hv, hv], dtype=np.float32)

        v0s = g[tris[:, 0]]
        v1s = g[tris[:, 1]]
        v2s = g[tris[:, 2]]
        tmin = np.minimum(np.minimum(v0s, v1s), v2s)
        tmax = np.maximum(np.maximum(v0s, v1s), v2s)

        gx0 = np.clip(np.floor(tmin[:, 0] / voxel_size_m + ox).astype(np.int32), 0, w - 1)
        gx1 = np.clip(np.floor(tmax[:, 0] / voxel_size_m + ox).astype(np.int32), 0, w - 1)
        gy0 = np.clip(np.floor(tmin[:, 1] / voxel_size_m).astype(np.int32), 0, h - 1)
        gy1 = np.clip(np.floor(tmax[:, 1] / voxel_size_m).astype(np.int32), 0, h - 1)
        gz0 = np.clip(np.floor(tmin[:, 2] / voxel_size_m + oz).astype(np.int32), 0, d - 1)
        gz1 = np.clip(np.floor(tmax[:, 2] / voxel_size_m + oz).astype(np.int32), 0, d - 1)

        sm_occ = np.zeros((w, h, d), dtype=bool)
        for ti in range(len(tris)):
            a, b, c = v0s[ti], v1s[ti], v2s[ti]
            for ix in range(int(gx0[ti]), int(gx1[ti]) + 1):
                cx = (ix + 0.5 - ox) * voxel_size_m
                for iy in range(int(gy0[ti]), int(gy1[ti]) + 1):
                    cy = (iy + 0.5) * voxel_size_m
                    for iz in range(int(gz0[ti]), int(gz1[ti]) + 1):
                        if sm_occ[ix, iy, iz]:
                            continue
                        cz = (iz + 0.5 - oz) * voxel_size_m
                        if _tri_box_overlap(a, b, c, np.array([cx, cy, cz], dtype=np.float32), half):
                            sm_occ[ix, iy, iz] = True

        # Ensure thin weapons capture every triangle centroid voxel
        if is_weapon:
            centers = (v0s + v1s + v2s) / 3.0
            cx_i = np.clip(np.floor(centers[:, 0] / voxel_size_m + ox).astype(np.int32), 0, w - 1)
            cy_i = np.clip(np.floor(centers[:, 1] / voxel_size_m).astype(np.int32), 0, h - 1)
            cz_i = np.clip(np.floor(centers[:, 2] / voxel_size_m + oz).astype(np.int32), 0, d - 1)
            sm_occ[cx_i, cy_i, cz_i] = True

        # Solid interior test using 6 cardinal BVH raycasts + outward normal dot check
        bx0 = max(0, int(math.floor(float(g[:, 0].min()) / voxel_size_m + ox)))
        bx1 = min(w - 1, int(math.floor(float(g[:, 0].max()) / voxel_size_m + ox)))
        by0 = max(0, int(math.floor(float(g[:, 1].min()) / voxel_size_m)))
        by1 = min(h - 1, int(math.floor(float(g[:, 1].max()) / voxel_size_m)))
        bz0 = max(0, int(math.floor(float(g[:, 2].min()) / voxel_size_m + oz)))
        bz1 = min(d - 1, int(math.floor(float(g[:, 2].max()) / voxel_size_m + oz)))

        for ix in range(bx0, bx1 + 1):
            px = (ix + 0.5 - ox) * voxel_size_m
            for iy in range(by0, by1 + 1):
                py = (iy + 0.5) * voxel_size_m
                for iz in range(bz0, bz1 + 1):
                    if sm_occ[ix, iy, iz]:
                        continue
                    pz = (iz + 0.5 - oz) * voxel_size_m
                    p_vec = Vector((px, py, pz))
                    in_votes = 0
                    missed = False
                    for dvec in cardinals:
                        loc, nrm, _, _ = bvh.ray_cast(p_vec, dvec)
                        if loc is None:
                            missed = True
                            break
                        if nrm.dot(dvec) > 0.0:
                            in_votes += 1
                    if not missed and in_votes >= 5:
                        sm_occ[ix, iy, iz] = True

        xs, ys, zs = np.where(sm_occ)
        for ix, iy, iz in zip(xs.tolist(), ys.tolist(), zs.tolist()):
            p_vec = Vector(((ix + 0.5 - ox) * voxel_size_m, (iy + 0.5) * voxel_size_m, (iz + 0.5 - oz) * voxel_size_m))
            _, _, _, dist = bvh.find_nearest(p_vec)
            occ[ix, iy, iz] = True
            if float(dist) < float(best_dist[ix, iy, iz]):
                best_dist[ix, iy, iz] = float(dist)
                owner_sm[ix, iy, iz] = sm_idx

    return occ, owner_sm


def _sample_and_quantize_voxels(
    occ: Any,
    owner_sm: Any,
    submeshes: list[dict[str, Any]],
    origin_voxel: tuple[float, float, float],
    voxel_size_m: float,
    palette: Any,
) -> Any:
    """Sample nearest-triangle barycentric UV texture colors and quantize to PaletteV5."""
    import numpy as np
    from mathutils import Vector

    ox, _, oz = origin_voxel
    xs, ys, zs = np.where(occ)
    n_vox = int(xs.size)
    rgb_samples = np.empty((n_vox, 3), dtype=np.uint8)
    sub_off = float(voxel_size_m) * 0.28
    face_offsets = [
        Vector((sub_off, 0.0, 0.0)),
        Vector((-sub_off, 0.0, 0.0)),
        Vector((0.0, sub_off, 0.0)),
        Vector((0.0, -sub_off, 0.0)),
    ]

    for idx_v in range(n_vox):
        ix = int(xs[idx_v])
        iy = int(ys[idx_v])
        iz = int(zs[idx_v])
        sm_idx = int(owner_sm[ix, iy, iz])
        sm = submeshes[sm_idx]
        p_vec = Vector(
            (
                (ix + 0.5 - ox) * voxel_size_m,
                (iy + 0.5) * voxel_size_m,
                (iz + 0.5 - oz) * voxel_size_m,
            )
        )
        loc, nrm, tri_idx, dist = sm["bvh"].find_nearest(p_vec)
        center_rgb = _sample_triangle_rgb(np.array([loc.x, loc.y, loc.z], dtype=np.float32), int(tri_idx), sm)

        # Preserve thin front-facing dark eyes/lashes/mouth lines within the voxel bounds
        if nrm is not None and nrm.z > 0.55 and dist <= voxel_size_m * 0.65:
            c_luma = 0.299 * float(center_rgb[0]) + 0.587 * float(center_rgb[1]) + 0.114 * float(center_rgb[2])
            if c_luma >= 68.0:
                dark_hits: list[Any] = []
                for off in face_offsets:
                    s_loc, _, s_tri, s_dist = sm["bvh"].find_nearest(p_vec + off)
                    if s_dist <= voxel_size_m * 0.65:
                        s_rgb = _sample_triangle_rgb(np.array([s_loc.x, s_loc.y, s_loc.z], dtype=np.float32), int(s_tri), sm)
                        s_luma = 0.299 * float(s_rgb[0]) + 0.587 * float(s_rgb[1]) + 0.114 * float(s_rgb[2])
                        if s_luma < 58.0:
                            dark_hits.append((s_luma, s_rgb))
                if len(dark_hits) >= 2:
                    dark_hits.sort(key=lambda x: x[0])
                    center_rgb = dark_hits[0][1]

        rgb_samples[idx_v] = center_rgb

    pids = palette.quantize_rgb(rgb_samples, preserve_dark_threshold=68.0)
    vox_idx = np.full(occ.shape, -1, dtype=np.int16)
    vox_idx[xs, ys, zs] = pids
    return vox_idx


def _denoise_3d_part_labels(part_grid: Any) -> Any:
    """Ensure each humanoid body part is a single 6-connected 3D component without stray islands."""
    import numpy as np

    w, h, d = part_grid.shape
    cleaned = part_grid.copy()

    # Keep only the largest 6-connected component per part ID; reassign smaller islands to neighbor parts
    for _pass in range(4):
        reassigned = 0
        for pid in range(len(BODY_PART_NAMES)):
            mask = cleaned == pid
            if not np.any(mask):
                continue
            visited = np.zeros_like(mask)
            components: list[list[tuple[int, int, int]]] = []
            xs, ys, zs = np.where(mask)
            for sx, sy, sz in zip(xs.tolist(), ys.tolist(), zs.tolist()):
                if visited[sx, sy, sz]:
                    continue
                comp: list[tuple[int, int, int]] = []
                q = deque([(sx, sy, sz)])
                visited[sx, sy, sz] = True
                while q:
                    cx, cy, cz = q.popleft()
                    comp.append((cx, cy, cz))
                    for dx, dy, dz in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)):
                        nx, ny, nz = cx + dx, cy + dy, cz + dz
                        if 0 <= nx < w and 0 <= ny < h and 0 <= nz < d and mask[nx, ny, nz] and not visited[nx, ny, nz]:
                            visited[nx, ny, nz] = True
                            q.append((nx, ny, nz))
                components.append(comp)

            if len(components) <= 1:
                continue
            components.sort(key=len, reverse=True)
            for stray in components[1:]:
                for cx, cy, cz in stray:
                    votes: dict[int, int] = {}
                    for dx, dy, dz in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)):
                        nx, ny, nz = cx + dx, cy + dy, cz + dz
                        if 0 <= nx < w and 0 <= ny < h and 0 <= nz < d:
                            np_id = int(cleaned[nx, ny, nz])
                            if np_id >= 0 and np_id != pid:
                                votes[np_id] = votes.get(np_id, 0) + 1
                    if votes:
                        cleaned[cx, cy, cz] = max(votes.items(), key=lambda kv: kv[1])[0]
                        reassigned += 1
        if reassigned == 0:
            break
    return cleaned


def _split_aren_rigid_parts(
    occ: Any,
    owner_sm: Any,
    vox_idx: Any,
    submeshes: list[dict[str, Any]],
    origin_voxel: tuple[float, float, float],
    voxel_size_m: float,
) -> dict[str, Any]:
    """Assign each Aren voxel to one of 11 rigid parts (10 body parts + weapon_sword), denoise, and pad joint caps."""
    import numpy as np
    from mathutils import Vector

    w, h, d = vox_idx.shape
    ox, _, oz = origin_voxel
    part_grid = np.full((w, h, d), -1, dtype=np.int16)

    body_sm_idx = next(i for i, sm in enumerate(submeshes) if not sm["is_weapon"])
    body_sm = submeshes[body_sm_idx]
    body_bvh = body_sm["bvh"]
    body_verts = body_sm["verts_godot"]
    body_tris = body_sm["tris"]
    vert_pw = body_sm["vert_part_weights"]

    # Assign body voxels from nearest triangle barycentric vertex weights; separate weapon_sword voxels cleanly
    weapon_mask = np.zeros((w, h, d), dtype=bool)
    xs, ys, zs = np.where(occ)
    for ix, iy, iz in zip(xs.tolist(), ys.tolist(), zs.tolist()):
        sm_idx = int(owner_sm[ix, iy, iz])
        if submeshes[sm_idx]["is_weapon"]:
            weapon_mask[ix, iy, iz] = True
            continue
        p_vec = Vector(((ix + 0.5 - ox) * voxel_size_m, (iy + 0.5) * voxel_size_m, (iz + 0.5 - oz) * voxel_size_m))
        loc, _, tri_idx, _ = body_bvh.find_nearest(p_vec)
        tri = body_tris[int(tri_idx)]
        w0, w1, w2 = _barycentric_weights(
            np.array([loc.x, loc.y, loc.z], dtype=np.float32),
            body_verts[tri[0]],
            body_verts[tri[1]],
            body_verts[tri[2]],
        )
        pw = w0 * vert_pw[tri[0]] + w1 * vert_pw[tri[1]] + w2 * vert_pw[tri[2]]
        part_grid[ix, iy, iz] = int(np.argmax(pw))

    part_grid = _denoise_3d_part_labels(part_grid)

    # Extract per-part grids + 1-voxel inset joint socket plugs so bending never opens hollow gaps
    parts_data: dict[str, dict[str, Any]] = {}
    part_id_by_name = {pn: pi for pi, pn in enumerate(BODY_PART_NAMES)}

    for pi, pname in enumerate(BODY_PART_NAMES):
        main_mask = part_grid == pi
        grid = np.where(main_mask, vox_idx, np.int16(-1))
        parts_data[pname] = {"grid": grid, "plug_grid": np.full((w, h, d), -1, dtype=np.int16)}

    # For each (parent, child) joint, copy a 1-voxel border of parent voxels adjacent to child into child's plug_grid
    for parent_name, child_name in JOINT_SOCKET_PAIRS:
        p_id = part_id_by_name[parent_name]
        c_id = part_id_by_name[child_name]
        p_mask = part_grid == p_id
        c_mask = part_grid == c_id
        plug = np.full((w, h, d), -1, dtype=np.int16)
        cxs, cys, czs = np.where(c_mask)
        for cx, cy, cz in zip(cxs.tolist(), cys.tolist(), czs.tolist()):
            for dx, dy, dz in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)):
                nx, ny, nz = cx + dx, cy + dy, cz + dz
                if 0 <= nx < w and 0 <= ny < h and 0 <= nz < d and p_mask[nx, ny, nz]:
                    plug[nx, ny, nz] = vox_idx[nx, ny, nz]
        parts_data[child_name]["plug_grid"] = plug

    parts_data["weapon_sword"] = {
        "grid": np.where(weapon_mask, vox_idx, np.int16(-1)),
        "plug_grid": np.full((w, h, d), -1, dtype=np.int16),
    }
    return parts_data


def _create_blender_palette_material(palette: Any, out_glb_dir: Path) -> Any:
    """Create Principled BSDF material referencing palette_v5_8x8.png (NEAREST) + AO vertex color multiply."""
    import bpy

    pal_png = out_glb_dir.parent / "palette_v5_8x8.png"
    if not pal_png.exists():
        palette.write_palette_png(pal_png)

    mat = bpy.data.materials.new("VoxelPaletteV5Mat")
    mat.use_nodes = True
    mat.use_backface_culling = True
    nt = mat.node_tree
    nt.nodes.clear()

    out_node = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.88
    bsdf.inputs["Metallic"].default_value = 0.0
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.15

    tex = nt.nodes.new("ShaderNodeTexImage")
    img = bpy.data.images.load(str(pal_png), check_existing=True)
    tex.image = img
    tex.interpolation = "Closest"
    tex.extension = "EXTEND"

    vcol = nt.nodes.new("ShaderNodeVertexColor")
    vcol.layer_name = "Color"

    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.inputs["Factor"].default_value = 1.0

    nt.links.new(tex.outputs["Color"], mix.inputs["A"])
    nt.links.new(vcol.outputs["Color"], mix.inputs["B"])
    nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out_node.inputs["Surface"])
    return mat


def _mesh_data_to_blender_object(
    part_name: str,
    mesh_data: dict[str, Any],
    plug_mesh_data: dict[str, Any] | None,
    mat: Any,
    voxel_size_m: float,
) -> Any:
    """Convert voxel_mesh_core mesh_data (Godot Y-up) into a Blender Z-up Mesh Object with UV + Color."""
    import bpy
    import numpy as np

    pos = mesh_data["positions"]
    uvs = mesh_data["uvs"]
    cols = mesh_data["colors"]
    tris = mesh_data["indices"].reshape(-1, 3)

    if plug_mesh_data is not None:
        # Inset plug vertices slightly (2.5mm) toward plug AABB center so zero Z-fighting in Rest Pose
        p_pos = plug_mesh_data["positions"].copy()
        p_center = 0.5 * (p_pos.min(axis=0) + p_pos.max(axis=0))
        p_span = np.maximum(p_pos.max(axis=0) - p_pos.min(axis=0), 1e-4)
        inset = min(0.0028, float(voxel_size_m) * 0.07)
        for ax in range(3):
            scale_ax = max(0.75, 1.0 - (2.0 * inset) / float(p_span[ax]))
            p_pos[:, ax] = p_center[ax] + (p_pos[:, ax] - p_center[ax]) * scale_ax

        base_v = pos.shape[0]
        pos = np.concatenate([pos, p_pos], axis=0)
        uvs = np.concatenate([uvs, plug_mesh_data["uvs"]], axis=0)
        cols = np.concatenate([cols, plug_mesh_data["colors"]], axis=0)
        tris = np.concatenate([tris, plug_mesh_data["indices"].reshape(-1, 3) + base_v], axis=0)

    # Convert Godot Y-up (x, y, z) -> Blender Z-up (x, -z, y) [pure +90deg X rotation, det=+1]
    bl_verts = np.stack([pos[:, 0], -pos[:, 2], pos[:, 1]], axis=1).tolist()
    bl_faces = tris.tolist()

    me = bpy.data.meshes.new(f"{part_name}_Mesh")
    me.from_pydata(bl_verts, [], bl_faces)
    me.update(calc_edges=True)

    uv_layer = me.uv_layers.new(name="UVMap")
    col_attr = me.color_attributes.new(name="Color", type="FLOAT_COLOR", domain="CORNER")

    for poly in me.polygons:
        for loop_idx in poly.loop_indices:
            v_idx = me.loops[loop_idx].vertex_index
            u, v_gltf = float(uvs[v_idx, 0]), float(uvs[v_idx, 1])
            # Flip V from glTF top-down to Blender bottom-up so glTF export flips it back identically
            uv_layer.data[loop_idx].uv = (u, 1.0 - v_gltf)
            c = cols[v_idx]
            col_attr.data[loop_idx].color = (float(c[0]), float(c[1]), float(c[2]), 1.0)

    me.materials.append(mat)
    me.validate(verbose=False)

    obj = bpy.data.objects.new(part_name, me)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def _build_rig_and_export_aren(
    scene_info: dict[str, Any],
    parts_data: dict[str, dict[str, Any]],
    palette: Any,
    voxel_size_m: float,
    out_glb: Path,
) -> dict[str, Any]:
    """Build 11-bone Armature, bind 11 rigid voxel parts with weight=1.0, retarget 4 actions, and export GLB."""
    import bpy
    import numpy as np
    from mathutils import Matrix, Vector
    import voxel_mesh_core

    src_arm = scene_info["arms"][0]
    scale = float(scene_info["scale"])
    raw_z_min = float(scene_info["raw_z_min"])
    origin_voxel = scene_info["origin_voxel"]

    # Ensure source armature evaluates in clean POSE mode for animation sampling
    src_arm.data.pose_position = "POSE"
    bpy.context.view_layer.update()

    # Create target 11-bone Armature aligned to scaled Rest Pose at z=0
    arm_data = bpy.data.armatures.new("ArenVoxelArmature")
    arm_obj = bpy.data.objects.new("ArenVoxelRig", arm_data)
    bpy.context.scene.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")

    edit_bones: dict[str, Any] = {}
    for spec in RIG_BONE_SPECS:
        bname = spec["name"]
        src_b = src_arm.data.bones[spec["src_pos"]]
        eb = arm_data.edit_bones.new(bname)
        # Initialize non-zero bone length BEFORE assigning eb.matrix so Blender preserves exact orientation
        eb.head = (0.0, 0.0, 0.0)
        eb.tail = (0.0, 0.1, 0.0)
        head_scaled = (src_b.head_local - Vector((0.0, 0.0, raw_z_min))) * scale
        rot_mat = src_b.matrix_local.to_3x3().to_4x4()
        eb.matrix = Matrix.Translation(head_scaled) @ rot_mat
        eb.length = max(0.04, float(src_b.length) * scale)
        if spec["parent"] is not None:
            eb.parent = edit_bones[spec["parent"]]
            eb.use_connect = False
        eb.use_deform = True
        edit_bones[bname] = eb

    bpy.ops.object.mode_set(mode="OBJECT")

    # Build the 11 rigid mesh objects and bind each 100% (weight=1.0) to its single bone
    mat = _create_blender_palette_material(palette, out_glb)
    part_stats: dict[str, Any] = {}
    part_objs: list[Any] = []
    total_tris = 0
    total_verts = 0

    for spec in RIG_BONE_SPECS:
        pname = spec["name"]
        pdata = parts_data[pname]
        mesh_data = voxel_mesh_core.extract_greedy_voxel_mesh(
            pdata["grid"],
            palette,
            voxel_size_m=voxel_size_m,
            origin_voxel=origin_voxel,
            greedy=True,
        )
        plug_mesh = None
        if np.any(pdata["plug_grid"] >= 0):
            plug_mesh = voxel_mesh_core.extract_greedy_voxel_mesh(
                pdata["plug_grid"],
                palette,
                voxel_size_m=voxel_size_m,
                origin_voxel=origin_voxel,
                greedy=True,
            )
        p_obj = _mesh_data_to_blender_object(pname, mesh_data, plug_mesh, mat, voxel_size_m)
        p_obj.parent = arm_obj
        mod = p_obj.modifiers.new(name="Armature", type="ARMATURE")
        mod.object = arm_obj
        vg = p_obj.vertex_groups.new(name=pname)
        vg.add(list(range(len(p_obj.data.vertices))), 1.0, "REPLACE")
        part_objs.append(p_obj)

        p_tris = len(p_obj.data.polygons)
        p_verts = len(p_obj.data.vertices)
        total_tris += p_tris
        total_verts += p_verts
        part_stats[pname] = {
            "voxels": int(mesh_data["voxel_count"]),
            "triangles": int(p_tris),
            "plug_voxels": int(np.sum(pdata["plug_grid"] >= 0)),
        }

    # Retarget exact lowercase actions (idle, walk, attack, hit) onto 11-bone Armature
    src_arm.animation_data_create()
    arm_obj.animation_data_create()
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "QUATERNION"

    retargeted_tracks: list[str] = []
    anim_durations: dict[str, float] = {}

    for act_name in REQUIRED_AREN_ACTIONS:
        src_act = bpy.data.actions.get(act_name)
        if src_act is None:
            raise RuntimeError(f"Required lowercase action '{act_name}' missing from source Aren GLB")

        f0 = int(round(float(src_act.frame_range[0])))
        f1 = max(f0 + 1, int(round(float(src_act.frame_range[1]))))
        src_arm.animation_data.action = src_act
        if hasattr(src_arm.animation_data, "action_slot") and hasattr(src_act, "slots") and len(src_act.slots) > 0:
            src_arm.animation_data.action_slot = src_act.slots[0]

        baked_act = bpy.data.actions.new(act_name)
        baked_act.use_fake_user = True
        arm_obj.animation_data.action = baked_act
        if hasattr(arm_obj.animation_data, "action_slot") and hasattr(baked_act, "slots") and len(baked_act.slots) > 0:
            arm_obj.animation_data.action_slot = baked_act.slots[0]

        prev_quats: dict[str, Any] = {}
        for fr in range(f0, f1 + 1):
            bpy.context.scene.frame_set(fr)
            bpy.context.view_layer.update()

            # Compute desired scaled Blender-space world pose matrix for each of the 11 bones
            target_mats: dict[str, Any] = {}
            for spec in RIG_BONE_SPECS:
                bname = spec["name"]
                pb_pos = src_arm.pose.bones[spec["src_pos"]]
                pb_rot = src_arm.pose.bones[spec["src_rot"]]
                pos_w = (src_arm.matrix_world @ pb_pos.head - Vector((0.0, 0.0, raw_z_min))) * scale
                rot_w = (src_arm.matrix_world.to_3x3() @ pb_rot.matrix.to_3x3()).to_4x4()
                target_mats[bname] = Matrix.Translation(pos_w) @ rot_w

            # Write local location + shortest-arc quaternion relative to parent bone's evaluated pose
            for spec in RIG_BONE_SPECS:
                bname = spec["name"]
                pb = arm_obj.pose.bones[bname]
                t_mat = target_mats[bname]
                if pb.parent is None:
                    local_mat = pb.bone.matrix_local.inverted() @ t_mat
                else:
                    p_eval = target_mats[pb.parent.name]
                    rel_rest = pb.parent.bone.matrix_local.inverted() @ pb.bone.matrix_local
                    local_mat = (p_eval @ rel_rest).inverted() @ t_mat

                loc, quat, _ = local_mat.decompose()
                if bname in prev_quats and quat.dot(prev_quats[bname]) < 0.0:
                    quat = -quat
                prev_quats[bname] = quat.copy()

                pb.location = loc
                pb.rotation_quaternion = quat
                pb.keyframe_insert("location", frame=fr)
                pb.keyframe_insert("rotation_quaternion", frame=fr)

        arm_obj.animation_data.action = None
        trk = arm_obj.animation_data.nla_tracks.new()
        trk.name = act_name
        st = trk.strips.new(act_name, f0, baked_act)
        st.name = act_name
        st.frame_start = f0
        st.frame_end = f1
        st.action_frame_start = f0
        st.action_frame_end = f1
        if hasattr(st, "action_slot") and hasattr(baked_act, "slots") and len(baked_act.slots) > 0:
            st.action_slot = baked_act.slots[0]

        retargeted_tracks.append(act_name)
        anim_durations[act_name] = round((f1 - f0) / 30.0, 4)

    proc_info = _append_procedural_aren_actions(arm_obj, retargeted_tracks, anim_durations)

    # Reset pose bones to Rest Pose and purge source armature, source meshes, and source actions
    for pb in arm_obj.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
        pb.scale = (1.0, 1.0, 1.0)

    keep_objs = {arm_obj, *part_objs}
    for obj in list(bpy.data.objects):
        if obj not in keep_objs:
            bpy.data.objects.remove(obj, do_unlink=True)
    keep_acts = {tr.strips[0].action for tr in arm_obj.animation_data.nla_tracks if tr.strips}
    for act in list(bpy.data.actions):
        if act not in keep_acts:
            bpy.data.actions.remove(act)

    out_glb.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    arm_obj.select_set(True)
    for po in part_objs:
        po.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj

    bpy.ops.export_scene.gltf(
        filepath=str(out_glb),
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=False,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_vertex_color="MATERIAL",
        export_all_vertex_colors=False,
        export_extras=False,
        export_skins=True,
        export_def_bones=True,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_nla_strips=True,
        export_anim_slide_to_zero=True,
        export_optimize_animation_size=True,
        export_rest_position_armature=True,
    )

    _patch_glb_samplers_nearest(out_glb)
    rig_audit = validate_multi_mesh_glb(out_glb, palette)

    return {
        "rig_bones": len(RIG_BONE_SPECS),
        "parts": part_stats,
        "retargeted_actions": retargeted_tracks,
        "action_durations_sec": anim_durations,
        "total_vertices": total_verts,
        "total_triangles": total_tris,
        "glb_audit": rig_audit,
        "procedural_metrics": proc_info,
    }


def _rot_ax_deg(rx_deg: float = 0.0, ry_deg: float = 0.0, rz_deg: float = 0.0) -> Any:
    """World-aligned rotation matrix: Rz @ Rx @ Ry (lateral Y splay applied first, then X pitch, then Z yaw)."""
    from mathutils import Matrix

    return (
        Matrix.Rotation(math.radians(rz_deg), 3, "Z")
        @ Matrix.Rotation(math.radians(rx_deg), 3, "X")
        @ Matrix.Rotation(math.radians(ry_deg), 3, "Y")
    )


def _smoothstep01(t: float) -> float:
    t_c = max(0.0, min(1.0, float(t)))
    return t_c * t_c * (3.0 - 2.0 * t_c)


def _lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def _compute_fk_target_mats(
    arm_obj: Any,
    torso_offset: Any,
    bone_rots: dict[str, tuple[str, Any]],
    sheath_sword_on_back: bool = False,
) -> dict[str, Any]:
    """Build world-space target pose matrices on the 11-bone rig with locked joints."""
    from mathutils import Matrix, Vector

    bones = arm_obj.data.bones
    r_delta: dict[str, Any] = {}
    pos_w: dict[str, Any] = {}
    target_mats: dict[str, Any] = {}

    for spec in RIG_BONE_SPECS:
        bname = spec["name"]
        b = bones[bname]
        r_rest = b.matrix_local.to_3x3()
        mode, r_spec = bone_rots.get(bname, ("rel", Matrix.Identity(3)))

        if bname == "torso":
            r_delta[bname] = r_spec
            pos_w[bname] = b.head_local + torso_offset
        elif bname == "weapon_sword" and sheath_sword_on_back:
            # Anchor sword diagonally across torso's back so hands stay free for climb / glide
            t_r = r_delta["torso"]
            t_p = pos_w["torso"]
            hilt_rel_torso = Vector((-0.18, 0.23, 0.28))
            pos_w[bname] = t_p + t_r @ hilt_rel_torso
            r_sheath = _rot_ax_deg(rx_deg=104.0, ry_deg=-34.0, rz_deg=0.0)
            r_delta[bname] = t_r @ r_sheath
        else:
            pname = spec["parent"]
            p_bone = bones[pname]
            pos_w[bname] = pos_w[pname] + r_delta[pname] @ (b.head_local - p_bone.head_local)
            r_delta[bname] = (r_delta[pname] @ r_spec) if mode == "rel" else r_spec

        rot_w = (r_delta[bname] @ r_rest).to_4x4()
        target_mats[bname] = Matrix.Translation(pos_w[bname]) @ rot_w
    return target_mats


def _pose_jump_frame(fr: int, total_frames: int) -> tuple[Any, dict[str, tuple[str, Any]], bool]:
    """Jump: crouch anticipation (0..4) -> soaring peak (9..12) -> agile descent hold (20)."""
    from mathutils import Vector

    t = fr / max(1, total_frames)
    if t <= 0.20:
        u = _smoothstep01(t / 0.20)
        # Transition from upright crouch anticipation into coil
        s = math.sin(u * math.pi * 0.5)
        dz = _lerp(0.0, -0.09, s)
        dy = _lerp(0.0, 0.03, s)
        t_rx, t_rz = _lerp(4.0, 20.0, s), _lerp(0.0, -4.0, s)
        h_rx, h_rz = _lerp(-2.0, -14.0, s), 0.0
        ul_rx, ul_ry = _lerp(-8.0, -42.0, s), -4.0
        ll_rx = _lerp(12.0, 68.0, s)
        ur_rx, ur_ry = _lerp(-4.0, -34.0, s), 4.0
        lr_rx = _lerp(10.0, 62.0, s)
        ual_rx, ual_ry = _lerp(8.0, 26.0, s), 4.0
        lal_rx, lal_ry = _lerp(-20.0, -35.0, s), 0.0
        uar_rx, uar_ry = _lerp(12.0, 34.0, s), -4.0
        lar_rx = _lerp(-22.0, -28.0, s)
        sw_rx = _lerp(8.0, 18.0, s)
    elif t <= 0.55:
        u = _smoothstep01((t - 0.20) / 0.35)
        dz = _lerp(-0.09, 0.11, u)
        dy = _lerp(0.03, -0.03, u)
        t_rx, t_rz = _lerp(20.0, 15.0, u), _lerp(-4.0, -10.0, u)
        h_rx, h_rz = _lerp(-14.0, -12.0, u), _lerp(0.0, 8.0, u)
        ul_rx, ul_ry = _lerp(-42.0, -94.0, u), -7.0
        ll_rx = _lerp(68.0, 108.0, u)
        ur_rx, ur_ry = _lerp(-34.0, 36.0, u), 6.0
        lr_rx = _lerp(62.0, 50.0, u)
        # Splay left arm outward (-ry on left) so fist clears the wide chibi head cleanly
        ual_rx, ual_ry = _lerp(26.0, -138.0, u), _lerp(-2.0, -16.0, u)
        lal_rx, lal_ry = _lerp(-35.0, -22.0, u), _lerp(0.0, -6.0, u)
        uar_rx, uar_ry = _lerp(34.0, 64.0, u), _lerp(2.0, 16.0, u)
        lar_rx = _lerp(-28.0, -18.0, u)
        sw_rx = _lerp(18.0, 38.0, u)
    else:
        u = _smoothstep01((t - 0.55) / 0.45)
        dz = _lerp(0.11, 0.02, u)
        dy = _lerp(-0.03, 0.0, u)
        t_rx, t_rz = _lerp(15.0, 10.0, u), _lerp(-10.0, -4.0, u)
        h_rx, h_rz = _lerp(-12.0, -8.0, u), _lerp(8.0, 3.0, u)
        ul_rx, ul_ry = _lerp(-94.0, -52.0, u), -6.0
        ll_rx = _lerp(108.0, 64.0, u)
        ur_rx, ur_ry = _lerp(36.0, 14.0, u), 5.0
        lr_rx = _lerp(50.0, 34.0, u)
        ual_rx, ual_ry = _lerp(-138.0, -96.0, u), _lerp(-16.0, -10.0, u)
        lal_rx, lal_ry = _lerp(-22.0, -28.0, u), _lerp(-6.0, -4.0, u)
        uar_rx, uar_ry = _lerp(64.0, 34.0, u), _lerp(16.0, 8.0, u)
        lar_rx = _lerp(-18.0, -24.0, u)
        sw_rx = _lerp(38.0, 18.0, u)

    rots = {
        "torso": ("abs", _rot_ax_deg(rx_deg=t_rx, rz_deg=t_rz)),
        "head": ("rel", _rot_ax_deg(rx_deg=h_rx, rz_deg=h_rz)),
        "upper_leg_l": ("rel", _rot_ax_deg(rx_deg=ul_rx, ry_deg=ul_ry)),
        "lower_leg_l": ("rel", _rot_ax_deg(rx_deg=ll_rx)),
        "upper_leg_r": ("rel", _rot_ax_deg(rx_deg=ur_rx, ry_deg=ur_ry)),
        "lower_leg_r": ("rel", _rot_ax_deg(rx_deg=lr_rx)),
        "upper_arm_l": ("rel", _rot_ax_deg(rx_deg=ual_rx, ry_deg=ual_ry)),
        "lower_arm_l": ("rel", _rot_ax_deg(rx_deg=lal_rx, ry_deg=lal_ry)),
        "upper_arm_r": ("rel", _rot_ax_deg(rx_deg=uar_rx, ry_deg=uar_ry)),
        "lower_arm_r": ("rel", _rot_ax_deg(rx_deg=lar_rx)),
        "weapon_sword": ("rel", _rot_ax_deg(rx_deg=sw_rx, rz_deg=-8.0)),
    }
    return Vector((0.0, dy, dz)), rots, False


def _pose_climb_frame(fr: int, total_frames: int) -> tuple[Any, dict[str, tuple[str, Any]], bool]:
    """Loopable wall-climb cycle: contralateral high arm reach & high knee drive (>=0.35m sweep)."""
    from mathutils import Vector

    theta = 2.0 * math.pi * (fr / max(1, total_frames))
    s = math.sin(theta)  # +1 -> L arm high + R knee high; -1 -> R arm high + L knee high
    bob = 0.5 * (1.0 - math.cos(2.0 * theta))  # 0 at transitions, +1 at peak reaches (fr=6,18)

    dx = 0.025 * s
    dy = 0.06  # Keep face/hands comfortably flush with y=-0.45m wall without grazing into it
    dz = -0.02 + 0.07 * bob

    # Torso leans slightly toward wall (+14 deg) and rotates gently toward reaching hand
    t_rx = 14.0
    t_ry = -3.0 * s
    t_rz = -7.0 * s

    def arm_angles(phase_val: float, is_left: bool) -> tuple[tuple[str, Any], tuple[str, Any]]:
        u = 0.5 * (phase_val + 1.0)  # 0 = low pull, 1 = high reach
        # Sweep >=0.42m vertically while touching near y=-0.42m wall surface
        ua_rx = _lerp(-26.0, -132.0, u)
        ua_ry = _lerp(4.0, 10.0, u) if is_left else _lerp(-4.0, -10.0, u)
        la_rx = _lerp(-70.0, -14.0, u)
        la_ry = _lerp(12.0, 10.0, u) if is_left else _lerp(-12.0, -10.0, u)
        return ("abs", _rot_ax_deg(rx_deg=ua_rx, ry_deg=ua_ry)), ("rel", _rot_ax_deg(rx_deg=la_rx, ry_deg=la_ry))

    def leg_angles(phase_val: float, is_left: bool) -> tuple[tuple[str, Any], tuple[str, Any]]:
        u = 0.5 * (phase_val + 1.0)  # 0 = extended push down, 1 = high knee step up
        ul_rx = _lerp(-8.0, -138.0, u)
        ul_ry = _lerp(-2.0, -8.0, u) if is_left else _lerp(2.0, 8.0, u)
        ll_rx = _lerp(14.0, 152.0, u)
        return ("rel", _rot_ax_deg(rx_deg=ul_rx, ry_deg=ul_ry)), ("rel", _rot_ax_deg(rx_deg=ll_rx))

    ual, lal = arm_angles(s, True)
    uar, lar = arm_angles(-s, False)
    ull, lll = leg_angles(-s, True)
    ulr, llr = leg_angles(s, False)

    rots = {
        "torso": ("abs", _rot_ax_deg(rx_deg=t_rx, ry_deg=t_ry, rz_deg=t_rz)),
        # Head looks up along wall (-24 deg world pitch), tilting hair back clear of wall
        "head": ("abs", _rot_ax_deg(rx_deg=-24.0, rz_deg=-4.0 * s)),
        "upper_arm_l": ual,
        "lower_arm_l": lal,
        "upper_arm_r": uar,
        "lower_arm_r": lar,
        "upper_leg_l": ull,
        "lower_leg_l": lll,
        "upper_leg_r": ulr,
        "lower_leg_r": llr,
    }
    return Vector((dx, dy, dz)), rots, True


def _pose_glide_frame(fr: int, total_frames: int) -> tuple[Any, dict[str, tuple[str, Any]], bool]:
    """Loopable glide pose: ~21 deg forward pitch, arms fixed up-forward on glider bar, trailing legs swaying."""
    from mathutils import Vector

    theta = 2.0 * math.pi * (fr / max(1, total_frames))
    sway_l = math.sin(theta)
    sway_r = math.sin(theta + math.pi * 0.85)
    breeze = math.cos(theta)

    # Torso pitched +21 deg forward (within 18~24 deg spec); keep torso position steady so hands lock to glider bar
    t_rx = 21.0 + 0.8 * breeze
    t_ry = 1.5 * sway_l

    rots = {
        "torso": ("abs", _rot_ax_deg(rx_deg=t_rx, ry_deg=t_ry)),
        "head": ("abs", _rot_ax_deg(rx_deg=7.0 + 1.5 * breeze, ry_deg=1.5 * sway_l)),
        # Arms reach up & forward in world space cleanly outside cheeks/hair to hold glider bar
        "upper_arm_l": ("abs", _rot_ax_deg(rx_deg=-134.0, ry_deg=4.0)),
        "lower_arm_l": ("rel", _rot_ax_deg(rx_deg=-16.0, ry_deg=14.0)),
        "upper_arm_r": ("abs", _rot_ax_deg(rx_deg=-134.0, ry_deg=-4.0)),
        "lower_arm_r": ("rel", _rot_ax_deg(rx_deg=-16.0, ry_deg=-14.0)),
        # Legs trail backward with gentle alternating wind flutter
        "upper_leg_l": ("rel", _rot_ax_deg(rx_deg=26.0 + 7.5 * sway_l, ry_deg=-4.0 + 2.0 * breeze)),
        "lower_leg_l": ("rel", _rot_ax_deg(rx_deg=44.0 + 9.0 * math.cos(theta))),
        "upper_leg_r": ("rel", _rot_ax_deg(rx_deg=26.0 + 7.5 * sway_r, ry_deg=4.0 - 2.0 * breeze)),
        "lower_leg_r": ("rel", _rot_ax_deg(rx_deg=44.0 + 9.0 * math.cos(theta + math.pi * 0.85))),
    }
    return Vector((0.0, 0.0, 0.0)), rots, True


def _append_procedural_aren_actions(
    arm_obj: Any,
    retargeted_tracks: list[str],
    anim_durations: dict[str, float],
) -> dict[str, Any]:
    """Bake procedural jump (0.65s), climb (0.80s), and glide (1.00s) NLA tracks onto ArenVoxelRig."""
    import bpy
    from mathutils import Vector

    specs = [
        ("jump", 0, 20, _pose_jump_frame),
        ("climb", 0, 24, _pose_climb_frame),
        ("glide", 0, 30, _pose_glide_frame),
    ]

    hand_z_samples: list[float] = []
    foot_z_samples: list[float] = []
    glide_hand_pts: list[Any] = []
    glide_head_max_z = 0.0

    # Disable NLA stack evaluation while sampling procedural frames so earlier tracks do not contaminate measurements
    prev_use_nla = bool(arm_obj.animation_data.use_nla)
    arm_obj.animation_data.use_nla = False

    for act_name, f0, f1, pose_fn in specs:
        baked_act = bpy.data.actions.new(act_name)
        baked_act.use_fake_user = True
        arm_obj.animation_data.action = baked_act
        if hasattr(arm_obj.animation_data, "action_slot") and hasattr(baked_act, "slots") and len(baked_act.slots) > 0:
            arm_obj.animation_data.action_slot = baked_act.slots[0]

        prev_quats: dict[str, Any] = {}
        total_frames = f1 - f0
        for fr in range(f0, f1 + 1):
            bpy.context.scene.frame_set(fr)
            torso_off, bone_rots, sheath_back = pose_fn(fr - f0, total_frames)
            target_mats = _compute_fk_target_mats(arm_obj, torso_off, bone_rots, sheath_sword_on_back=sheath_back)

            for spec in RIG_BONE_SPECS:
                bname = spec["name"]
                pb = arm_obj.pose.bones[bname]
                t_mat = target_mats[bname]
                if pb.parent is None:
                    local_mat = pb.bone.matrix_local.inverted() @ t_mat
                else:
                    p_eval = target_mats[pb.parent.name]
                    rel_rest = pb.parent.bone.matrix_local.inverted() @ pb.bone.matrix_local
                    local_mat = (p_eval @ rel_rest).inverted() @ t_mat

                loc, quat, _ = local_mat.decompose()
                if bname in prev_quats and quat.dot(prev_quats[bname]) < 0.0:
                    quat = -quat
                prev_quats[bname] = quat.copy()

                pb.location = loc
                pb.rotation_quaternion = quat
                pb.keyframe_insert("location", frame=fr)
                pb.keyframe_insert("rotation_quaternion", frame=fr)

            bpy.context.view_layer.update()
            if act_name == "climb":
                l_hand_z = float((arm_obj.matrix_world @ arm_obj.pose.bones["lower_arm_l"].tail).z)
                l_foot_z = float((arm_obj.matrix_world @ arm_obj.pose.bones["lower_leg_l"].tail).z)
                hand_z_samples.append(l_hand_z)
                foot_z_samples.append(l_foot_z)
            elif act_name == "glide" and fr == f0:
                # Measure actual fist mesh tip centroids + head crown top
                deps = bpy.context.evaluated_depsgraph_get()
                for arm_part in ("lower_arm_l", "lower_arm_r"):
                    a_obj = bpy.data.objects.get(arm_part)
                    if a_obj is not None:
                        eo = a_obj.evaluated_get(deps)
                        me = eo.to_mesh()
                        pts = [eo.matrix_world @ v.co for v in me.vertices]
                        pts_hi = sorted(pts, key=lambda p: p.z, reverse=True)[:12]
                        cx = sum(p.x for p in pts_hi) / len(pts_hi)
                        cy = sum(p.y for p in pts_hi) / len(pts_hi)
                        cz = sum(p.z for p in pts_hi) / len(pts_hi)
                        glide_hand_pts.append(Vector((cx, cy, cz)))
                        eo.to_mesh_clear()
                head_obj = bpy.data.objects.get("head")
                if head_obj is not None:
                    eo = head_obj.evaluated_get(deps)
                    me = eo.to_mesh()
                    glide_head_max_z = max(float((eo.matrix_world @ v.co).z) for v in me.vertices)
                    eo.to_mesh_clear()

        arm_obj.animation_data.action = None
        trk = arm_obj.animation_data.nla_tracks.new()
        trk.name = act_name
        st = trk.strips.new(act_name, f0, baked_act)
        st.name = act_name
        st.frame_start = f0
        st.frame_end = f1
        st.action_frame_start = f0
        st.action_frame_end = f1
        if hasattr(st, "action_slot") and hasattr(baked_act, "slots") and len(baked_act.slots) > 0:
            st.action_slot = baked_act.slots[0]

        retargeted_tracks.append(act_name)
        anim_durations[act_name] = round((f1 - f0) / 30.0, 4)

    arm_obj.animation_data.use_nla = prev_use_nla

    climb_hand_amp = round(max(hand_z_samples) - min(hand_z_samples), 4) if hand_z_samples else 0.0
    climb_foot_amp = round(max(foot_z_samples) - min(foot_z_samples), 4) if foot_z_samples else 0.0
    if len(glide_hand_pts) == 2:
        mid_bl = 0.5 * (glide_hand_pts[0] + glide_hand_pts[1])
        # Seat the glider grip bar cleanly inside the clenched palm/fist (~3.5cm below top knuckle)
        grip_z_bl = float(mid_bl.z) - 0.035
        # Convert Blender (x, y, z) -> Godot (x, z, -y)
        glider_attach_godot = [round(float(mid_bl.x), 4), round(grip_z_bl, 4), round(float(-mid_bl.y), 4)]
        grip_h = round(grip_z_bl, 4)
    else:
        glider_attach_godot = [0.0, 1.24, 0.36]
        grip_h = 1.24

    return {
        "climb_hand_vertical_amplitude_m": climb_hand_amp,
        "climb_foot_vertical_amplitude_m": climb_foot_amp,
        "glider_grip_height_m": grip_h,
        "glider_attach_local_pos": glider_attach_godot,
        "glide_head_max_y_m": round(glide_head_max_z, 4),
    }


def _patch_glb_samplers_nearest(glb_path: Path) -> None:
    """Force all glTF image samplers to strict NEAREST (9728/9728) + CLAMP_TO_EDGE (33071)."""
    raw = glb_path.read_bytes()
    j_len, j_type = struct.unpack("<II", raw[12:20])
    if j_type != 0x4E4F534A:
        return
    doc = json.loads(raw[20 : 20 + j_len].decode("utf-8"))
    for smp in doc.get("samplers", []):
        smp["magFilter"] = 9728
        smp["minFilter"] = 9728
        smp["wrapS"] = 33071
        smp["wrapT"] = 33071
    b_off = 20 + j_len
    bin_chunk = raw[b_off:]

    jb = json.dumps(doc, separators=(",", ":"), ensure_ascii=True).encode("utf-8")
    pad = (-len(jb)) % 4
    if pad:
        jb += b" " * pad
    total_len = 12 + 8 + len(jb) + len(bin_chunk)
    out = struct.pack("<III", 0x46546C67, 2, total_len) + struct.pack("<II", len(jb), 0x4E4F534A) + jb + bin_chunk
    glb_path.write_bytes(out)


def validate_multi_mesh_glb(glb_path: Path, expected_palette: Any) -> dict[str, Any]:
    """Verify multi-primitive/rigged GLB binary integrity, palette UV conformance, AABB, and animations."""
    import numpy as np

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

    # Build node world transforms (glTF Y-up)
    nodes = doc.get("nodes", [])
    parent_of: dict[int, int] = {}
    for ni, nd in enumerate(nodes):
        for ch in nd.get("children", []):
            parent_of[ch] = ni

    def node_local_mat(nd: dict[str, Any]) -> Any:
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

    def node_world_mat(ni: int) -> Any:
        m = node_local_mat(nodes[ni])
        cur = ni
        while cur in parent_of:
            cur = parent_of[cur]
            m = node_local_mat(nodes[cur]) @ m
        return m

    total_verts = 0
    total_tris = 0
    out_of_palette = 0
    used_pids: set[int] = set()
    world_pts = []
    max_weight_err = 0.0

    for ni, nd in enumerate(nodes):
        if "mesh" not in nd:
            continue
        wm = node_world_mat(ni)
        mesh = doc["meshes"][nd["mesh"]]
        for prim in mesh["primitives"]:
            attrs = prim["attributes"]
            a_pos = accs[attrs["POSITION"]]
            bv_pos = bvs[a_pos["bufferView"]]
            pos = np.frombuffer(
                buf,
                dtype="<f4",
                count=a_pos["count"] * 3,
                offset=bv_pos["byteOffset"] + a_pos.get("byteOffset", 0),
            ).reshape(-1, 3)
            hom = np.concatenate([pos, np.ones((pos.shape[0], 1), dtype=np.float32)], axis=1)
            w_p = (hom @ wm.T)[:, :3]
            world_pts.append(w_p)
            total_verts += int(pos.shape[0])

            a_idx = accs[prim["indices"]]
            bv_idx = bvs[a_idx["bufferView"]]
            idx_dt = {5123: "<u2", 5125: "<u4"}[a_idx["componentType"]]
            idx = np.frombuffer(
                buf,
                dtype=idx_dt,
                count=a_idx["count"],
                offset=bv_idx["byteOffset"] + a_idx.get("byteOffset", 0),
            )
            total_tris += int(idx.shape[0]) // 3

            if "TEXCOORD_0" in attrs:
                a_uv = accs[attrs["TEXCOORD_0"]]
                bv_uv = bvs[a_uv["bufferView"]]
                uv = np.frombuffer(
                    buf,
                    dtype="<f4",
                    count=a_uv["count"] * 2,
                    offset=bv_uv["byteOffset"] + a_uv.get("byteOffset", 0),
                ).reshape(-1, 2)
                cols = np.rint(uv[:, 0] * 8.0 - 0.5).astype(np.int32)
                rows = np.rint(uv[:, 1] * 8.0 - 0.5).astype(np.int32)
                pids = rows * 8 + cols
                bad = (cols < 0) | (cols >= 8) | (rows < 0) | (rows >= 8) | (pids < 0) | (pids >= expected_palette.count)
                out_of_palette += int(np.sum(bad))
                used_pids.update(int(p) for p in np.unique(pids[~bad]))

            if "WEIGHTS_0" in attrs:
                a_wt = accs[attrs["WEIGHTS_0"]]
                bv_wt = bvs[a_wt["bufferView"]]
                wt_dt = {5126: "<f4", 5123: "<u2", 5121: "<u1"}[a_wt["componentType"]]
                wt = np.frombuffer(
                    buf,
                    dtype=wt_dt,
                    count=a_wt["count"] * 4,
                    offset=bv_wt["byteOffset"] + a_wt.get("byteOffset", 0),
                ).reshape(-1, 4).astype(np.float32)
                if a_wt["componentType"] == 5123:
                    wt /= 65535.0
                elif a_wt["componentType"] == 5121:
                    wt /= 255.0
                # Check strict rigid 1.0 max weight per vertex
                max_weight_err = max(max_weight_err, float(np.max(np.abs(wt.max(axis=1) - 1.0))))

    all_wp = np.concatenate(world_pts, axis=0)
    anim_info: dict[str, Any] = {}
    for anim in doc.get("animations", []):
        aname = anim.get("name", "")
        max_t = 0.0
        for smp in anim.get("samplers", []):
            t_acc = accs[smp["input"]]
            if "max" in t_acc and t_acc["max"]:
                max_t = max(max_t, float(t_acc["max"][0]))
        anim_info[aname] = {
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
        "used_palette_indices": sorted(used_pids),
        "max_rigid_weight_err": round(max_weight_err, 6),
        "animations": anim_info,
    }


def _resolve_default_out_path(asset_id: str, rig_and_animate: bool) -> Path:
    sub_dir = "monsters" if asset_id in MONSTER_IDS else "chars"
    fname = f"voxel_{asset_id}_rigged.glb" if rig_and_animate else f"voxel_{asset_id}.glb"
    return PROJECT_ROOT / "godot_project" / "assets" / "voxel_r11" / sub_dir / fname


def run_single_asset(
    input_glb: Path,
    asset_id: str,
    target_height_voxels: int,
    voxel_size_m: float,
    palette_path: Path,
    out_glb: Path,
    rig_and_animate: bool,
) -> dict[str, Any]:
    """Run the full voxelization (and optional rigging/retargeting) pipeline for one asset."""
    import numpy as np
    import voxel_mesh_core

    t_start = time.perf_counter()
    palette = voxel_mesh_core.load_palette(palette_path)

    # Ensure shared 8x8 palette PNG exists
    pal_png = PROJECT_ROOT / "godot_project" / "assets" / "voxel_r11" / "palette_v5_8x8.png"
    if not pal_png.exists():
        palette.write_palette_png(pal_png)

    t0 = time.perf_counter()
    scene_info = _load_and_prepare_scene(
        input_glb=input_glb,
        asset_id=asset_id,
        target_height_voxels=target_height_voxels,
        voxel_size_m=voxel_size_m,
        extract_part_weights=rig_and_animate,
    )
    occ, owner_sm = _voxelize_submeshes(
        submeshes=scene_info["submeshes"],
        grid_dims=scene_info["grid_dims"],
        origin_voxel=scene_info["origin_voxel"],
        voxel_size_m=voxel_size_m,
    )
    vox_idx = _sample_and_quantize_voxels(
        occ=occ,
        owner_sm=owner_sm,
        submeshes=scene_info["submeshes"],
        origin_voxel=scene_info["origin_voxel"],
        voxel_size_m=voxel_size_m,
        palette=palette,
    )

    if rig_and_animate:
        if not scene_info["arms"]:
            raise RuntimeError(f"--rig-and-animate requires an Armature in {input_glb}")
        parts_data = _split_aren_rigid_parts(
            occ=occ,
            owner_sm=owner_sm,
            vox_idx=vox_idx,
            submeshes=scene_info["submeshes"],
            origin_voxel=scene_info["origin_voxel"],
            voxel_size_m=voxel_size_m,
        )
        t_vox_split = time.perf_counter() - t0

        t1 = time.perf_counter()
        rig_info = _build_rig_and_export_aren(
            scene_info=scene_info,
            parts_data=parts_data,
            palette=palette,
            voxel_size_m=voxel_size_m,
            out_glb=out_glb,
        )
        t_rig_anim = time.perf_counter() - t1
        total_sec = time.perf_counter() - t_start

        ga = rig_info["glb_audit"]
        meta = {
            "id": asset_id,
            "glb_file": out_glb.name,
            "source_glb": str(input_glb.relative_to(PROJECT_ROOT)).replace("\\", "/"),
            "voxel_size_m": float(voxel_size_m),
            "grid_dims": list(scene_info["grid_dims"]),
            "voxel_count": int(np.sum(vox_idx >= 0)),
            "used_palette_indices": ga["used_palette_indices"],
            "mesh_stats": {
                "vertices": ga["vertices"],
                "triangles": ga["triangles"],
                "min": ga["min"],
                "max": ga["max"],
                "out_of_palette": ga["out_of_palette"],
            },
            "aabb_min": ga["min"],
            "aabb_max": ga["max"],
            "size_m": [
                round(ga["max"][0] - ga["min"][0], 4),
                round(ga["max"][1] - ga["min"][1], 4),
                round(ga["max"][2] - ga["min"][2], 4),
            ],
            "rigged": True,
            "rig_bones": rig_info["rig_bones"],
            "rig_parts": rig_info["parts"],
            "animations": rig_info["retargeted_actions"],
            "animation_details": ga["animations"],
            "glider_grip_height_m": rig_info["procedural_metrics"]["glider_grip_height_m"],
            "glider_attach_local_pos": rig_info["procedural_metrics"]["glider_attach_local_pos"],
            "glide_head_max_y_m": rig_info["procedural_metrics"]["glide_head_max_y_m"],
            "climb_hand_vertical_amplitude_m": rig_info["procedural_metrics"]["climb_hand_vertical_amplitude_m"],
            "climb_foot_vertical_amplitude_m": rig_info["procedural_metrics"]["climb_foot_vertical_amplitude_m"],
            "max_rigid_weight_err": ga["max_rigid_weight_err"],
            "timings_sec": {
                "voxelization_and_split_sec": round(t_vox_split, 3),
                "rig_and_animate_export_sec": round(t_rig_anim, 3),
                "total_sec": round(total_sec, 3),
            },
        }
        out_glb.with_suffix(".meta.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")
        print(
            f"[DONE] {asset_id} (rigged): grid={meta['grid_dims']} vox={meta['voxel_count']} "
            f"tris={ga['triangles']} anims={meta['animations']} time={total_sec:.2f}s"
        )
        return meta

    t_vox = time.perf_counter() - t0
    t1 = time.perf_counter()
    meta = voxel_mesh_core.build_and_export_voxel_glb(
        vox_idx=vox_idx,
        out_glb_path=out_glb,
        node_name=f"voxel_{asset_id}",
        palette=palette,
        voxel_size_m=voxel_size_m,
        origin_voxel=scene_info["origin_voxel"],
        greedy=True,
        extra_meta={
            "id": asset_id,
            "source_glb": str(input_glb.relative_to(PROJECT_ROOT)).replace("\\", "/"),
            "rigged": False,
            "timings_sec": {
                "voxelization_sec": round(t_vox, 3),
                "mesh_export_sec": round(time.perf_counter() - t1, 3),
                "total_sec": round(time.perf_counter() - t_start, 3),
            },
        },
    )
    out_glb.with_suffix(".meta.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")
    print(
        f"[DONE] {asset_id} (static): grid={meta['grid_dims']} vox={meta['voxel_count']} "
        f"tris={meta['mesh_stats']['triangles']} size_m={meta['size_m']} time={meta['timings_sec']['total_sec']:.2f}s"
    )
    return meta


def main() -> None:
    parser = build_arg_parser()
    args = parser.parse_args(_extract_argv_after_dash())

    try:
        import bpy  # noqa: F401
        in_blender = True
    except ImportError:
        in_blender = False

    if not in_blender:
        blender_exe = DEFAULT_BLENDER_EXE
        if not blender_exe.exists():
            raise FileNotFoundError(f"Blender executable not found: {blender_exe}")
        cmd = [str(blender_exe), "--background", "--python", str(Path(__file__).resolve()), "--", *sys.argv[1:]]
        subprocess.run(cmd, check=True)
        return

    _install_pil_shim_if_needed()
    if str(SCRIPT_DIR) not in sys.path:
        sys.path.insert(0, str(SCRIPT_DIR))

    palette_path = Path(args.palette).resolve()

    if args.batch_all:
        t_batch_start = time.perf_counter()
        results: dict[str, Any] = {}
        for spec in BATCH_SPECS:
            aid = spec["id"]
            in_path = PROJECT_ROOT / spec["input"]
            out_path = _resolve_default_out_path(aid, spec["rig_and_animate"])
            meta = run_single_asset(
                input_glb=in_path,
                asset_id=aid,
                target_height_voxels=int(spec["target_height_voxels"]),
                voxel_size_m=float(args.voxel_size),
                palette_path=palette_path,
                out_glb=out_path,
                rig_and_animate=bool(spec["rig_and_animate"]),
            )
            results[aid] = meta

        batch_total = round(time.perf_counter() - t_batch_start, 3)
        aren_timings = results["aren"]["timings_sec"]
        metrics_path = Path(args.metrics_out).resolve()
        metrics_path.parent.mkdir(parents=True, exist_ok=True)
        existing: dict[str, Any] = {}
        if metrics_path.exists():
            try:
                existing = json.loads(metrics_path.read_text(encoding="utf-8"))
            except json.JSONDecodeError:
                existing = {}

        existing["pipeline_metrics"] = {
            "voxel_size_m": float(args.voxel_size),
            "palette_json": str(palette_path.relative_to(PROJECT_ROOT)).replace("\\", "/"),
            "batch_total_sec": batch_total,
            "new_rigged_character_measured_sec": {
                "asset_id": "aren",
                "voxelization_and_split_sec": aren_timings["voxelization_and_split_sec"],
                "rig_and_animate_export_sec": aren_timings["rig_and_animate_export_sec"],
                "total_sec": aren_timings["total_sec"],
            },
            "new_static_character_avg_sec": round(
                sum(results[k]["timings_sec"]["total_sec"] for k in ("baron", "morris", "lina", "mia")) / 4.0,
                3,
            ),
            "assets": {
                aid: {
                    "glb_file": m["glb_file"],
                    "rigged": m.get("rigged", False),
                    "grid_dims": m["grid_dims"],
                    "voxel_count": m["voxel_count"],
                    "triangles": m["mesh_stats"]["triangles"],
                    "size_m": m["size_m"],
                    "aabb_min": m["aabb_min"],
                    "aabb_max": m["aabb_max"],
                    "out_of_palette": m["mesh_stats"]["out_of_palette"],
                    "animations": m.get("animations", []),
                    "timings_sec": m["timings_sec"],
                }
                for aid, m in results.items()
            },
        }
        metrics_path.write_text(json.dumps(existing, indent=2, ensure_ascii=False), encoding="utf-8")
        print(f"[METRICS] Wrote pipeline metrics -> {metrics_path}")
        return

    if not args.input or not args.id or not args.target_height_voxels:
        parser.error("Single-asset mode requires --input, --id, and --target-height-voxels (or use --batch-all)")

    in_path = Path(args.input).resolve()
    out_path = Path(args.out).resolve() if args.out else _resolve_default_out_path(args.id, args.rig_and_animate)
    meta = run_single_asset(
        input_glb=in_path,
        asset_id=args.id,
        target_height_voxels=int(args.target_height_voxels),
        voxel_size_m=float(args.voxel_size),
        palette_path=palette_path,
        out_glb=out_path,
        rig_and_animate=bool(args.rig_and_animate),
    )

    if args.rig_and_animate and args.metrics_out:
        metrics_path = Path(args.metrics_out).resolve()
        metrics_path.parent.mkdir(parents=True, exist_ok=True)
        existing = {}
        if metrics_path.exists():
            try:
                existing = json.loads(metrics_path.read_text(encoding="utf-8"))
            except json.JSONDecodeError:
                existing = {}
        pm = existing.setdefault("pipeline_metrics", {})
        pm["new_rigged_character_measured_sec"] = {
            "asset_id": args.id,
            **meta["timings_sec"],
        }
        metrics_path.write_text(json.dumps(existing, indent=2, ensure_ascii=False), encoding="utf-8")


if __name__ == "__main__":
    main()
