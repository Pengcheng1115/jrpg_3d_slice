#!/usr/bin/env python3
"""
Local inspector for Round 4 Part 2 raw Hunyuan3D-2.1 .glb deliverables.

Checks all 8 models in third_party_packs/round4_ai_raw/:
  - hunyuan21_{lina,baron,morris,mia,skeleton_warrior,skeleton_mage,slime,wolf}_2048_raw.glb
Verifies:
  - File size (bytes) and SHA256
  - Triangle face count & vertex count (parsed directly from glTF binary accessors)
  - Embedded 2048x2048 texture dimensions & 0 external URIs
  - Geometric 4-leg separation audit on wolf (welded 3D connected islands across lower Y bands)
Merges Colab batch timings/retries (if metrics_round4_part2_colab.json exists) and writes
docs/metrics_r4_part2_ai_models.json.
"""

from __future__ import annotations

import argparse
import hashlib
import io
import json
import os
import struct
from typing import Any, Dict, List, Tuple

import numpy as np
from PIL import Image

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
DEFAULT_RAW_DIR = os.path.join(REPO_ROOT, "third_party_packs", "round4_ai_raw")
DEFAULT_OUT_JSON = os.path.join(REPO_ROOT, "docs", "metrics_r4_part2_ai_models.json")

EXPECTED_ASSETS: List[Dict[str, Any]] = [
    {"name": "lina", "category": "character", "target_faces": 17200},
    {"name": "baron", "category": "character", "target_faces": 17200},
    {"name": "morris", "category": "character", "target_faces": 17200},
    {"name": "mia", "category": "character", "target_faces": 17200},
    {"name": "skeleton_warrior", "category": "monster", "target_faces": 17200},
    {"name": "skeleton_mage", "category": "monster", "target_faces": 17200},
    {"name": "slime", "category": "monster", "target_faces": 13500},
    {"name": "wolf", "category": "monster", "target_faces": 17200},
]

COMPONENT_DTYPE = {
    5121: np.uint8,
    5123: np.uint16,
    5125: np.uint32,
}


def sha256_file(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def _apply_node_rotation(pts: np.ndarray, node: Dict[str, Any]) -> np.ndarray:
    if "rotation" in node:
        qx, qy, qz, qw = [float(x) for x in node["rotation"]]
        qv = np.array([qx, qy, qz], dtype=np.float32)
        t = 2.0 * np.cross(qv, pts)
        return pts + qw * t + np.cross(qv, t)
    if "matrix" in node:
        m = np.array(node["matrix"], dtype=np.float32).reshape(4, 4).T
        hom = np.concatenate([pts, np.ones((len(pts), 1), dtype=np.float32)], axis=1)
        return (hom @ m.T)[:, :3]
    return pts


def parse_glb(glb_path: str) -> Dict[str, Any]:
    with open(glb_path, "rb") as f:
        data = f.read()
    if len(data) < 20 or data[:4] != b"glTF":
        raise ValueError(f"Invalid GLB header in {glb_path}")
    json_len = struct.unpack("<I", data[12:16])[0]
    gltf = json.loads(data[20 : 20 + json_len].decode("utf-8"))
    bin_off = 20 + json_len + 8
    bin_data = data[bin_off:]

    # Inspect embedded images & external URIs
    images_info: List[Dict[str, Any]] = []
    external_uris: List[str] = []
    for idx, im in enumerate(gltf.get("images", [])):
        if im.get("uri"):
            external_uris.append(im["uri"])
            continue
        bv = gltf["bufferViews"][im["bufferView"]]
        start = bv.get("byteOffset", 0)
        raw = bin_data[start : start + bv["byteLength"]]
        pil_im = Image.open(io.BytesIO(raw))
        images_info.append({
            "index": idx,
            "name": im.get("name", f"image_{idx}"),
            "mime_type": im.get("mimeType", ""),
            "width": int(pil_im.size[0]),
            "height": int(pil_im.size[1]),
            "mode": pil_im.mode,
            "embedded_bytes": int(bv["byteLength"]),
        })

    # Map mesh_index -> first referencing node for world Y-up transform
    mesh_to_node: Dict[int, Dict[str, Any]] = {}
    for node in gltf.get("nodes", []):
        if "mesh" in node and node["mesh"] not in mesh_to_node:
            mesh_to_node[node["mesh"]] = node

    total_verts = 0
    total_tris = 0
    all_pts: List[np.ndarray] = []
    all_faces: List[np.ndarray] = []
    vert_offset = 0

    for mesh_idx, mesh in enumerate(gltf.get("meshes", [])):
        node = mesh_to_node.get(mesh_idx, {})
        for prim in mesh.get("primitives", []):
            pos_idx = prim["attributes"]["POSITION"]
            pos_acc = gltf["accessors"][pos_idx]
            pos_bv = gltf["bufferViews"][pos_acc["bufferView"]]
            pos_stride = pos_bv.get("byteStride", 12)
            pos_off = pos_bv.get("byteOffset", 0) + pos_acc.get("byteOffset", 0)
            count_v = int(pos_acc["count"])
            if pos_stride == 12:
                pts = np.frombuffer(bin_data[pos_off : pos_off + count_v * 12], dtype=np.float32).reshape(-1, 3).copy()
            else:
                pts = np.array(
                    [
                        struct.unpack_from("<3f", bin_data, pos_off + vi * pos_stride)
                        for vi in range(count_v)
                    ],
                    dtype=np.float32,
                )
            pts = _apply_node_rotation(pts, node)

            idx_acc = gltf["accessors"][prim["indices"]]
            idx_bv = gltf["bufferViews"][idx_acc["bufferView"]]
            idx_off = idx_bv.get("byteOffset", 0) + idx_acc.get("byteOffset", 0)
            dt = COMPONENT_DTYPE[idx_acc["componentType"]]
            elem_sz = np.dtype(dt).itemsize
            faces = np.frombuffer(
                bin_data[idx_off : idx_off + int(idx_acc["count"]) * elem_sz],
                dtype=dt,
            ).reshape(-1, 3).astype(np.int64)

            total_verts += count_v
            total_tris += len(faces)
            all_pts.append(pts)
            all_faces.append(faces + vert_offset)
            vert_offset += count_v

    pts_cat = np.concatenate(all_pts, axis=0) if all_pts else np.zeros((0, 3), dtype=np.float32)
    faces_cat = np.concatenate(all_faces, axis=0) if all_faces else np.zeros((0, 3), dtype=np.int64)

    bmin = pts_cat.min(axis=0).tolist() if len(pts_cat) else [0.0, 0.0, 0.0]
    bmax = pts_cat.max(axis=0).tolist() if len(pts_cat) else [0.0, 0.0, 0.0]
    spans = [round(bmax[i] - bmin[i], 4) for i in range(3)]

    return {
        "file_bytes": int(len(data)),
        "sha256": sha256_file(glb_path),
        "vertex_count": int(total_verts),
        "triangle_count": int(total_tris),
        "embedded_images": images_info,
        "has_2048x2048_embedded": any(im["width"] == 2048 and im["height"] == 2048 for im in images_info),
        "all_textures_2048x2048": bool(images_info) and all(im["width"] == 2048 and im["height"] == 2048 for im in images_info),
        "external_uris": external_uris,
        "bbox_yup_min": [round(float(x), 4) for x in bmin],
        "bbox_yup_max": [round(float(x), 4) for x in bmax],
        "bbox_yup_spans": spans,
        "_pts": pts_cat,
        "_faces": faces_cat,
    }


def check_wolf_leg_islands(pts: np.ndarray, faces: np.ndarray) -> Dict[str, Any]:
    """Count welded 3D vertex-connected islands across lower Y leg slices on a glTF Y-up wolf mesh."""
    if len(pts) == 0 or len(faces) == 0:
        return {"max_leg_islands": 0, "four_legs_separated": False, "bands": {}}

    bmin_y = float(pts[:, 1].min())
    bmax_y = float(pts[:, 1].max())
    h = bmax_y - bmin_y
    tri_yc = pts[faces][:, :, 1].mean(axis=1)
    vq = np.round(pts * 10000.0).astype(np.int64)

    bands: Dict[str, Dict[str, Any]] = {}
    max_islands = 0
    for lo_frac, hi_frac in ((0.10, 0.18), (0.14, 0.22), (0.18, 0.26), (0.22, 0.30)):
        y_lo = bmin_y + lo_frac * h
        y_hi = bmin_y + hi_frac * h
        key = f"{int(lo_frac * 100)}_{int(hi_frac * 100)}"
        sub_faces = faces[(tri_yc >= y_lo) & (tri_yc <= y_hi)]
        adj: Dict[Tuple[int, int, int], set] = {}
        for tri in sub_faces:
            keys = [tuple(int(c) for c in vq[v]) for v in tri]
            for k in keys:
                adj.setdefault(k, set()).update(keys)
        seen = set()
        comp_vert_counts: List[int] = []
        for k in adj:
            if k in seen:
                continue
            stack = [k]
            seen.add(k)
            cnt = 0
            while stack:
                cur = stack.pop()
                cnt += 1
                for nb in adj[cur]:
                    if nb not in seen:
                        seen.add(nb)
                        stack.append(nb)
            if cnt >= 15:
                comp_vert_counts.append(cnt)
        comp_vert_counts.sort(reverse=True)
        bands[key] = {
            "island_count": len(comp_vert_counts),
            "island_welded_verts": comp_vert_counts,
        }
        if len(comp_vert_counts) > max_islands:
            max_islands = len(comp_vert_counts)

    return {
        "max_leg_islands": max_islands,
        "four_legs_separated": max_islands >= 4,
        "bands": bands,
    }


def inspect_directory(raw_dir: str, out_json: str) -> Dict[str, Any]:
    colab_metrics_path = os.path.join(raw_dir, "metrics_round4_part2_colab.json")
    colab_metrics: Dict[str, Any] = {}
    if os.path.exists(colab_metrics_path):
        with open(colab_metrics_path, "r", encoding="utf-8") as f:
            colab_metrics = json.load(f)

    redo_metrics_path = os.path.join(raw_dir, "metrics_monsters_redo_colab.json")
    redo_metrics: Dict[str, Any] = {}
    if os.path.exists(redo_metrics_path):
        with open(redo_metrics_path, "r", encoding="utf-8") as f:
            redo_metrics = json.load(f)

    colab_assets = dict(colab_metrics.get("assets", {}))
    redo_assets = redo_metrics.get("assets", {})
    v1_replaced_history: Dict[str, Any] = {}
    for k, v in redo_assets.items():
        if k in colab_assets:
            v1_replaced_history[k] = {
                "v1_sha256": colab_assets[k].get("sha256"),
                "v1_file_bytes": colab_assets[k].get("file_bytes"),
                "v1_reason": (
                    "slime v1 horizontal elongation (depth/height=3.228x)"
                    if k == "slime"
                    else f"{k} v1 lacked exposed ribcage/bone limbs per visual recognition rule"
                ),
            }
        colab_assets[k] = v

    models_out: Dict[str, Any] = {}
    all_present = True
    all_textured_2048 = True

    for spec in EXPECTED_ASSETS:
        name = spec["name"]
        filename = f"hunyuan21_{name}_2048_raw.glb"
        glb_path = os.path.join(raw_dir, filename)
        rec: Dict[str, Any] = {
            "name": name,
            "category": spec["category"],
            "target_faces": spec["target_faces"],
            "file": f"third_party_packs/round4_ai_raw/{filename}",
        }
        if name in colab_assets:
            ca = colab_assets[name]
            for k in (
                "shape_s",
                "decimate_s",
                "paint_s",
                "dense_faces",
                "dense_verts",
                "decimated_faces",
                "decimated_verts",
                "rgba_opaque_pct",
                "attempts",
                "wolf_leg_check",
                "wolf_leg_check_attempt1",
                "wolf_leg_check_attempt2",
                "wolf_leg_check_selected",
            ):
                if k in ca:
                    rec[k] = ca[k]

        if not os.path.exists(glb_path):
            all_present = False
            all_textured_2048 = False
            rec["present"] = False
            rec["passed"] = False
            models_out[name] = rec
            continue

        parsed = parse_glb(glb_path)
        pts = parsed.pop("_pts")
        faces = parsed.pop("_faces")
        rec["present"] = True
        rec.update(parsed)

        if name == "wolf":
            rec["local_wolf_leg_audit"] = check_wolf_leg_islands(pts, faces)

        spans = rec["bbox_yup_spans"]
        sx, sy, sz = spans[0], max(spans[1], 1e-4), spans[2]
        depth_to_height = round(sz / sy, 3)
        rec["depth_to_height_ratio"] = depth_to_height

        face_ok = abs(rec["triangle_count"] - spec["target_faces"]) <= max(500, int(spec["target_faces"] * 0.05))
        tex_ok = rec["has_2048x2048_embedded"] and len(rec["external_uris"]) == 0
        geometry_warnings: List[str] = []
        if name == "slime" and depth_to_height > 1.8:
            geometry_warnings.append(
                f"horizontal_elongation_anomaly: bbox_yup_spans={spans}, depth/height={depth_to_height}x "
                "(body stretched horizontally along +Z and leaf sprout points backward instead of upright +Y)"
            )
        if name == "wolf" and not rec["local_wolf_leg_audit"]["four_legs_separated"]:
            geometry_warnings.append("wolf_leg_fusion_detected")

        rec["face_target_ok"] = face_ok
        rec["texture_2048_ok"] = tex_ok
        rec["geometry_warnings"] = geometry_warnings
        rec["technical_passed"] = face_ok and tex_ok and rec["file_bytes"] > 100_000
        rec["passed"] = rec["technical_passed"] and len(geometry_warnings) == 0
        if not tex_ok:
            all_textured_2048 = False
        models_out[name] = rec

    preview_rel = "deliverables/round4_part2/r4_p2_raw_ai_models_preview.png"
    preview_abs = os.path.join(REPO_ROOT, preview_rel)
    report = {
        "module": "colab-3d-r4",
        "section": "Round 4 Part 2: 8 Native Hunyuan3D-2.1 AI Models (2048x2048 PBR)",
        "engine": colab_metrics.get("engine", "Hunyuan3D-2.1 (Python 3.10 /content/hy310 native hy3dpaint)"),
        "blender_2d_projection_used": False,
        "gpu": colab_metrics.get("gpu", {}),
        "env_reused": colab_metrics.get("env_reused"),
        "colab_timings_s": colab_metrics.get("timings_s", {}),
        "colab_redo_timings_s": redo_metrics.get("timings_s", {}) if redo_metrics else None,
        "colab_failures": colab_metrics.get("failures", []) + redo_metrics.get("failures", []),
        "v1_replaced_history": v1_replaced_history,
        "preview_collage": preview_rel if os.path.exists(preview_abs) else None,
        "all_8_present": all_present,
        "all_2048x2048_embedded": all_textured_2048,
        "all_technical_passed": all_present and all_textured_2048 and all(m.get("technical_passed", False) for m in models_out.values()),
        "overall_passed": all_present and all_textured_2048 and all(m.get("passed", False) for m in models_out.values()),
        "geometry_anomalies": {
            n: m["geometry_warnings"]
            for n, m in models_out.items()
            if m.get("geometry_warnings")
        },
        "models": models_out,
    }

    os.makedirs(os.path.dirname(out_json), exist_ok=True)
    with open(out_json, "w", encoding="utf-8") as f:
        json.dump(report, f, indent=2, ensure_ascii=False)
    return report


def main() -> None:
    parser = argparse.ArgumentParser(description="Inspect Round 4 Part 2 raw Hunyuan3D-2.1 GLBs")
    parser.add_argument("--raw-dir", default=DEFAULT_RAW_DIR)
    parser.add_argument("--out", default=DEFAULT_OUT_JSON)
    args = parser.parse_args()

    if not os.path.isdir(args.raw_dir):
        print(f"Raw directory does not exist yet: {args.raw_dir}")
        raise SystemExit(2)

    report = inspect_directory(args.raw_dir, args.out)
    print(f"Wrote {args.out} | all_8_present={report['all_8_present']} | overall_passed={report['overall_passed']}")
    for name, m in report["models"].items():
        if m.get("present"):
            imgs = [(im["width"], im["height"]) for im in m.get("embedded_images", [])]
            print(
                f"  {name:18s} | tris={m['triangle_count']:6d} | verts={m['vertex_count']:6d} | "
                f"bytes={m['file_bytes']:9d} | imgs={imgs} | passed={m['passed']}"
            )
            if "local_wolf_leg_audit" in m:
                print(f"    wolf_leg_audit: {m['local_wolf_leg_audit']}")
        else:
            print(f"  {name:18s} | MISSING")


if __name__ == "__main__":
    main()
