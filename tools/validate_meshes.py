"""Validate all .glb assets under godot_project/assets/models/ using Blender Python.

Can be invoked either directly with system Python (auto-reinvokes Blender 5.2.1)
or directly via:
  blender.exe --background --python tools/validate_meshes.py -- [--out docs/mesh_audit_report.json]
"""

from __future__ import annotations

import argparse
import json
import math
import os
import struct
import subprocess
import sys
import time
from typing import Any, Dict, List, Tuple

DEFAULT_BLENDER_EXE = r"E:\Blender\blender-5.2.1-windows-x64\blender.exe"


def _ensure_blender_runtime() -> None:
    try:
        import bpy  # noqa: F401
        return
    except ImportError:
        blender_exe = os.environ.get("BLENDER_EXE", DEFAULT_BLENDER_EXE)
        if not os.path.exists(blender_exe):
            raise RuntimeError(f"Blender executable not found at {blender_exe}")
        cmd = [blender_exe, "--background", "--python", os.path.abspath(__file__), "--"] + sys.argv[1:]
        proc = subprocess.run(cmd, check=False)
        sys.exit(proc.returncode)


_ensure_blender_runtime()

import bmesh
import bpy
from mathutils import Vector


def _read_glb_header_metadata(glb_path: str) -> Dict[str, Any]:
    """Parse glTF 2.0 binary JSON chunk directly to inspect images, animations, and accessors."""
    with open(glb_path, "rb") as f:
        data = f.read()
    if len(data) < 20 or data[:4] != b"glTF":
        raise ValueError(f"Invalid GLB header in {glb_path}")
    json_len = struct.unpack("<I", data[12:16])[0]
    gltf = json.loads(data[20 : 20 + json_len].decode("utf-8"))
    images = gltf.get("images", [])
    animations = [a.get("name", "") for a in gltf.get("animations", [])]
    nodes = [n.get("name", "") for n in gltf.get("nodes", [])]
    return {
        "file_bytes": len(data),
        "glb_image_count": len(images),
        "glb_image_mimes": [im.get("mimeType", "") for im in images],
        "glb_animations": animations,
        "glb_nodes": nodes,
    }


def _classify_asset(rel_path: str) -> Tuple[str, int, int]:
    """Return (category, min_tris, max_tris) based on 风格指南.md."""
    norm = rel_path.replace("\\", "/")
    name = os.path.basename(norm).lower()
    if "humanoid_anim_library" in name:
        return ("anim_library", 0, 10000)
    if norm.startswith("env/bld_") or name.startswith("bld_"):
        return ("building", 2000, 5000)
    if norm.startswith("env/prop_") or name.startswith("prop_"):
        return ("env_prop", 10, 1500)
    if "leaf_pulu" in name:
        return ("monster_non_humanoid", 500, 3500)
    if norm.startswith("chars/") or name.startswith(("char_", "npc_", "enemy_")):
        return ("character_humanoid", 3000, 8000)
    return ("generic_prop", 10, 5000)


def _check_uv_quality(mesh: bpy.types.Mesh) -> Dict[str, Any]:
    """Verify UV existence, finiteness, zero-area degeneracy, and per-triangle aspect stretch."""
    if not mesh.uv_layers:
        return {
            "has_uv": False,
            "uv_valid": False,
            "degenerate_uv_faces": len(mesh.polygons),
            "stretch_p95_ratio": 999.0,
            "reason": "missing uv_layers",
        }
    uv_layer = mesh.uv_layers.active.data
    verts = mesh.vertices

    total_3d_area = 0.0
    total_uv_area = 0.0
    aspect_stretches: List[float] = []
    degenerate_faces = 0
    invalid_coords = 0

    for poly in mesh.polygons:
        if poly.loop_total < 3:
            continue
        area_3d = poly.area
        uvs = []
        pts = []
        for li in poly.loop_indices:
            uv = uv_layer[li].uv
            if not (math.isfinite(uv.x) and math.isfinite(uv.y)):
                invalid_coords += 1
            uvs.append((uv.x, uv.y))
            pts.append(verts[mesh.loops[li].vertex_index].co)

        area_uv = 0.0
        for i in range(len(uvs)):
            x1, y1 = uvs[i]
            x2, y2 = uvs[(i + 1) % len(uvs)]
            area_uv += x1 * y2 - x2 * y1
        area_uv = abs(area_uv) * 0.5

        if area_3d > 1e-6:
            total_3d_area += area_3d
            total_uv_area += area_uv
            if area_uv < 1e-10:
                degenerate_faces += 1
            else:
                # Per-face edge scale spread (measures actual UV aspect distortion independent of atlas tile size)
                edge_scales = []
                for i in range(len(pts)):
                    d3 = (pts[(i + 1) % len(pts)] - pts[i]).length
                    du = math.hypot(uvs[(i + 1) % len(uvs)][0] - uvs[i][0], uvs[(i + 1) % len(uvs)][1] - uvs[i][1])
                    if d3 > 1e-5 and du > 1e-7:
                        edge_scales.append(du / d3)
                if len(edge_scales) >= 2:
                    aspect_stretches.append(max(edge_scales) / max(min(edge_scales), 1e-9))

    if invalid_coords > 0:
        return {
            "has_uv": True,
            "uv_valid": False,
            "degenerate_uv_faces": degenerate_faces,
            "stretch_p95_ratio": 999.0,
            "reason": f"{invalid_coords} non-finite UV coords",
        }

    if aspect_stretches:
        sorted_s = sorted(aspect_stretches)
        p95_aspect = sorted_s[min(len(sorted_s) - 1, int(len(sorted_s) * 0.95))]
    else:
        p95_aspect = 999.0

    out_of_bounds = 0
    for d in uv_layer:
        if d.uv.x < -0.05 or d.uv.x > 1.05 or d.uv.y < -0.05 or d.uv.y > 1.05:
            out_of_bounds += 1

    uv_ok = (
        degenerate_faces == 0
        and total_uv_area > 1e-4
        and p95_aspect < 8.0
        and out_of_bounds == 0
    )
    return {
        "has_uv": True,
        "uv_valid": uv_ok,
        "degenerate_uv_faces": degenerate_faces,
        "out_of_bounds_uvs": out_of_bounds,
        "uv_coverage": round(total_uv_area, 4),
        "stretch_p95_ratio": round(p95_aspect, 3),
    }


def _check_normals_consistency(mesh: bpy.types.Mesh) -> Dict[str, Any]:
    """Verify outward normal consistency on closed shells and finite unit face normals."""
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bm.faces.ensure_lookup_table()
    bm.edges.ensure_lookup_table()

    bad_normals = 0
    orig_normals = []
    for f in bm.faces:
        n = f.normal
        if not (math.isfinite(n.x) and math.isfinite(n.y) and math.isfinite(n.z)) or n.length < 0.9:
            bad_normals += 1
        orig_normals.append(n.copy())

    # Check closed manifold connected components for outward orientation
    visited = set()
    flipped_closed_faces = 0
    closed_components = 0

    for seed in bm.faces:
        if seed.index in visited:
            continue
        stack = [seed]
        comp = []
        visited.add(seed.index)
        while stack:
            cur = stack.pop()
            comp.append(cur)
            for e in cur.edges:
                for lf in e.link_faces:
                    if lf.index not in visited:
                        visited.add(lf.index)
                        stack.append(lf)

        is_closed = all(len(e.link_faces) == 2 for f in comp for e in f.edges)
        if is_closed:
            closed_components += 1
            # Test signed volume of closed shell
            vol = 0.0
            for f in comp:
                if len(f.verts) >= 3:
                    v0 = f.verts[0].co
                    for k in range(1, len(f.verts) - 1):
                        v1 = f.verts[k].co
                        v2 = f.verts[k + 1].co
                        vol += v0.dot(v1.cross(v2)) / 6.0
            if vol < -1e-5:
                flipped_closed_faces += len(comp)

    has_outline_color = any(
        ca.data_type in ("FLOAT_COLOR", "BYTE_COLOR")
        for ca in mesh.color_attributes
    )

    bm.free()
    return {
        "normals_valid": bad_normals == 0 and flipped_closed_faces == 0,
        "degenerate_normals": bad_normals,
        "closed_components": closed_components,
        "flipped_closed_faces": flipped_closed_faces,
        "has_vertex_color_normals": has_outline_color,
    }


def _check_materials_and_textures(obj: bpy.types.Object) -> Dict[str, Any]:
    """Check every assigned material slot has valid PBR and an existing packed/valid texture image."""
    if not obj.data.materials:
        return {
            "materials_valid": False,
            "reason": "no materials assigned",
            "material_count": 0,
            "textures": [],
        }

    textures = []
    missing_tex_mats = []
    pbr_issues = []

    for mat in obj.data.materials:
        if mat is None or not mat.node_tree:
            missing_tex_mats.append(getattr(mat, "name", "None"))
            continue
        tex_found = False
        for node in mat.node_tree.nodes:
            if node.type == "TEX_IMAGE" and node.image is not None:
                img = node.image
                w, h = img.size[0], img.size[1]
                if w > 0 and h > 0:
                    tex_found = True
                    textures.append({"name": img.name, "width": w, "height": h, "packed": img.packed_file is not None})
            elif node.type == "BSDF_PRINCIPLED":
                met = float(node.inputs["Metallic"].default_value)
                rgh = float(node.inputs["Roughness"].default_value)
                if met > 0.15:
                    pbr_issues.append(f"{mat.name}: Metallic={met:.2f}>0.15")
                if rgh < 0.70:
                    pbr_issues.append(f"{mat.name}: Roughness={rgh:.2f}<0.70")
        if not tex_found:
            missing_tex_mats.append(mat.name)

    return {
        "materials_valid": len(missing_tex_mats) == 0 and len(textures) > 0,
        "material_count": len(obj.data.materials),
        "missing_texture_materials": missing_tex_mats,
        "pbr_warnings": pbr_issues,
        "textures": textures,
    }


def audit_single_glb(glb_path: str, models_root: str) -> Dict[str, Any]:
    rel_path = os.path.relpath(glb_path, models_root).replace("\\", "/")
    category, min_tris, max_tris = _classify_asset(rel_path)

    glb_meta = _read_glb_header_metadata(glb_path)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=glb_path, disable_bone_shape=True)

    mesh_objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    armature_objs = [o for o in bpy.context.scene.objects if o.type == "ARMATURE"]

    if category == "anim_library":
        passed = len(glb_meta["glb_animations"]) >= 7
        return {
            "asset": rel_path,
            "category": category,
            "passed": passed,
            "tris": 0,
            "animations": glb_meta["glb_animations"],
            "nodes": glb_meta["glb_nodes"],
            "file_bytes": glb_meta["file_bytes"],
            "errors": [] if passed else [f"Expected >=7 clips, got {glb_meta['glb_animations']}"],
        }

    total_tris = 0
    total_verts = 0
    uv_reports = []
    norm_reports = []
    mat_reports = []
    world_pts: List[Vector] = []

    bpy.context.view_layer.update()
    for obj in mesh_objs:
        mesh = obj.data
        tris = sum(max(0, len(p.vertices) - 2) for p in mesh.polygons)
        total_tris += tris
        total_verts += len(mesh.vertices)

        uv_reports.append(_check_uv_quality(mesh))
        norm_reports.append(_check_normals_consistency(mesh))
        mat_reports.append(_check_materials_and_textures(obj))

        mw = obj.matrix_world
        for v in mesh.vertices:
            world_pts.append(mw @ v.co)

    if world_pts:
        xs = [p.x for p in world_pts]
        ys = [p.y for p in world_pts]
        zs = [p.z for p in world_pts]
        dims = {
            "width_x": round(max(xs) - min(xs), 3),
            "depth_z": round(max(ys) - min(ys), 3),
            "height_y": round(max(zs) - min(zs), 3),
            "min_y": round(min(zs), 4),
        }
    else:
        dims = {"width_x": 0.0, "depth_z": 0.0, "height_y": 0.0, "min_y": 0.0}

    errors: List[str] = []
    if not mesh_objs:
        errors.append("No mesh objects found in GLB")
    if total_tris < min_tris or total_tris > max_tris:
        errors.append(f"Tri count {total_tris} outside [{min_tris}, {max_tris}]")
    if glb_meta["glb_image_count"] < 1:
        errors.append("No embedded image inside GLB binary")
    if not all(r["uv_valid"] for r in uv_reports):
        errors.append(f"UV check failed: {uv_reports}")
    if not all(r["normals_valid"] for r in norm_reports):
        errors.append(f"Normals consistency failed: {norm_reports}")
    if not all(r["materials_valid"] for r in mat_reports):
        errors.append(f"Materials/textures check failed: {mat_reports}")
    if abs(dims["min_y"]) > 0.08:
        errors.append(f"Origin bottom min_y={dims['min_y']}m too far from Y=0")

    # Building-specific extra checks
    if "windmill" in rel_path.lower():
        if not any("WindmillBlades" in n for n in glb_meta["glb_nodes"]):
            errors.append("bld_05_windmill missing WindmillBlades child node")

    return {
        "asset": rel_path,
        "category": category,
        "passed": len(errors) == 0,
        "tris": total_tris,
        "tri_budget": [min_tris, max_tris],
        "verts": total_verts,
        "dimensions_godot_m": dims,
        "normals_valid": all(r["normals_valid"] for r in norm_reports),
        "has_vertex_color_normals": all(r["has_vertex_color_normals"] for r in norm_reports),
        "uv_valid": all(r["uv_valid"] for r in uv_reports),
        "uv_stretch_p95": max((r.get("stretch_p95_ratio", 0.0) for r in uv_reports), default=0.0),
        "materials_valid": all(r["materials_valid"] for r in mat_reports),
        "glb_image_count": glb_meta["glb_image_count"],
        "animations": glb_meta["glb_animations"],
        "armature_count": len(armature_objs),
        "nodes": glb_meta["glb_nodes"],
        "file_bytes": glb_meta["file_bytes"],
        "errors": errors,
    }


def main() -> int:
    # Support arguments passed after `--` when executed under Blender
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser(description="Audit all GLB assets in godot_project/assets/models/")
    project_root = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
    parser.add_argument(
        "--models-dir",
        default=os.path.join(project_root, "godot_project", "assets", "models"),
    )
    parser.add_argument(
        "--out",
        default=os.path.join(project_root, "docs", "mesh_audit_report.json"),
    )
    parser.add_argument(
        "--filter",
        default="",
        help="Optional substring filter (e.g. 'env/' to check only environment models)",
    )
    args = parser.parse_args(argv)

    t0 = time.time()
    glb_files: List[str] = []
    for root, _, files in os.walk(args.models_dir):
        for fn in sorted(files):
            if fn.lower().endswith(".glb"):
                full = os.path.join(root, fn)
                rel = os.path.relpath(full, args.models_dir).replace("\\", "/")
                if args.filter and args.filter not in rel:
                    continue
                glb_files.append(full)

    results = [audit_single_glb(p, args.models_dir) for p in sorted(glb_files)]
    passed_count = sum(1 for r in results if r["passed"])
    failed_count = len(results) - passed_count

    report = {
        "generated_at": time.strftime("%Y-%m-%dT%H:%M:%S%z"),
        "models_dir": args.models_dir.replace("\\", "/"),
        "filter": args.filter or "all",
        "total_assets": len(results),
        "passed_count": passed_count,
        "failed_count": failed_count,
        "all_passed": failed_count == 0 and len(results) > 0,
        "elapsed_sec": round(time.time() - t0, 2),
        "assets": results,
    }

    os.makedirs(os.path.dirname(args.out), exist_ok=True)
    with open(args.out, "w", encoding="utf-8") as f:
        json.dump(report, f, ensure_ascii=False, indent=2)

    for r in results:
        status = "PASS" if r["passed"] else "FAIL"
        print(f"[{status}] {r['asset']:36s} tris={r['tris']:5d} uv={r.get('uv_valid', True)} norm={r.get('normals_valid', True)} err={r['errors']}")

    print(f"[AUDIT_SUMMARY] passed={passed_count}/{len(results)}, elapsed={report['elapsed_sec']}s -> {args.out}")
    return 0 if report["all_passed"] else 1


if __name__ == "__main__":
    sys.exit(main())
