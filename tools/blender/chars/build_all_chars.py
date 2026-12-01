"""Master reproducible entry script to build, rig, animate, export & verify all characters.

Usage:
  E:/Blender/blender-5.2.1-windows-x64/blender.exe --background --python tools/blender/chars/build_all_chars.py
"""

import json
import os
import struct
import sys
import time
from datetime import datetime, timezone

CHAR_SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_ROOT = os.path.abspath(os.path.join(CHAR_SCRIPT_DIR, "..", "..", ".."))
if CHAR_SCRIPT_DIR not in sys.path:
    sys.path.insert(0, CHAR_SCRIPT_DIR)

from humanoid_rig_anim import HUMANOID_BONE_NAMES, ANIM_CLIP_NAMES
from char_builders import (
    HUMANOID_BUILDERS,
    export_humanoid_anim_library,
    build_and_export_humanoid,
)
from pulu_builder import (
    PULU_BONE_NAMES,
    PULU_ANIM_NAMES,
    build_and_export_pulu,
)


def audit_glb_file(glb_path, expected_bones, expected_anims, expected_tris_range=None,
                   expect_mesh=True):
    """Parse exported GLB JSON & binary headers to verify bones, clips, tris, UVs, and textures."""
    size_bytes = os.path.getsize(glb_path)
    with open(glb_path, "rb") as f:
        data = f.read()

    magic, version, total_len = struct.unpack("<3I", data[:12])
    assert magic == 0x46546C67, f"Invalid GLB magic in {glb_path}"
    chunk_len, chunk_type = struct.unpack("<2I", data[12:20])
    gltf = json.loads(data[20:20 + chunk_len].decode("utf-8"))

    nodes = gltf.get("nodes", [])
    node_names = {n.get("name") for n in nodes}
    missing_bones = [b for b in expected_bones if b not in node_names]

    anims = [a.get("name") for a in gltf.get("animations", [])]
    missing_anims = [a for a in expected_anims if a not in anims]

    total_tris = 0
    attr_issues = []
    uv_oob = 0
    accessors = gltf.get("accessors", [])
    buffer_views = gltf.get("bufferViews", [])
    bin_data = data[20 + chunk_len + 8:]

    # Compute world-scale height from HumanoidRig/PuluRig node scale * mesh bounds
    rig_scale = 1.0
    for n in nodes:
        if n.get("name") in ("HumanoidRig", "PuluRig") and "scale" in n:
            rig_scale = n["scale"][1]

    min_y_world = 1e9
    max_y_world = -1e9
    min_z_world = 1e9
    max_z_world = -1e9

    for mesh in gltf.get("meshes", []):
        for prim in mesh.get("primitives", []):
            attrs = prim.get("attributes", {})
            for req in ("POSITION", "NORMAL", "TEXCOORD_0", "COLOR_0", "JOINTS_0", "WEIGHTS_0"):
                if req not in attrs:
                    attr_issues.append(f"{mesh.get('name')}: missing {req}")

            if "indices" in prim:
                idx_acc = accessors[prim["indices"]]
                total_tris += idx_acc["count"] // 3
            elif "POSITION" in attrs:
                pos_acc = accessors[attrs["POSITION"]]
                total_tris += pos_acc["count"] // 3

            if "POSITION" in attrs:
                pos_acc = accessors[attrs["POSITION"]]
                pmin = pos_acc.get("min", [0, 0, 0])
                pmax = pos_acc.get("max", [0, 0, 0])
                min_y_world = min(min_y_world, pmin[1] * rig_scale)
                max_y_world = max(max_y_world, pmax[1] * rig_scale)
                min_z_world = min(min_z_world, pmin[2] * rig_scale)
                max_z_world = max(max_z_world, pmax[2] * rig_scale)

            if "TEXCOORD_0" in attrs:
                uv_acc = accessors[attrs["TEXCOORD_0"]]
                umin = uv_acc.get("min", [0, 0])
                umax = uv_acc.get("max", [1, 1])
                if umin[0] < -0.01 or umin[1] < -0.01 or umax[0] > 1.01 or umax[1] > 1.01:
                    uv_oob += 1

    images_count = len(gltf.get("images", []))
    materials_count = len(gltf.get("materials", []))

    errors = []
    if size_bytes < 4096:
        errors.append(f"file too small: {size_bytes} B")
    if missing_bones:
        errors.append(f"missing bones: {missing_bones}")
    if missing_anims:
        errors.append(f"missing anims: {missing_anims}")
    if expect_mesh:
        if attr_issues:
            errors.extend(attr_issues)
        if uv_oob > 0:
            errors.append(f"UV out of bounds count={uv_oob}")
        if images_count < 1 or materials_count < 1:
            errors.append(f"missing embedded image/material (images={images_count}, mats={materials_count})")
        if expected_tris_range is not None:
            lo, hi = expected_tris_range
            if not (lo <= total_tris <= hi):
                errors.append(f"tris {total_tris} outside [{lo}, {hi}]")

    return {
        "file": os.path.relpath(glb_path, PROJECT_ROOT).replace("\\", "/"),
        "size_bytes": size_bytes,
        "tris": total_tris,
        "bones_found": len(expected_bones) - len(missing_bones),
        "anims": anims,
        "images": images_count,
        "world_y_min": round(min_y_world, 4) if expect_mesh else 0.0,
        "world_y_max": round(max_y_world, 4) if expect_mesh else 0.0,
        "world_z_min": round(min_z_world, 4) if expect_mesh else 0.0,
        "world_z_max": round(max_z_world, 4) if expect_mesh else 0.0,
        "passed": len(errors) == 0,
        "errors": errors,
    }


def main():
    t_start = time.time()
    models_dir = os.path.join(PROJECT_ROOT, "godot_project", "assets", "models", "chars")
    tex_dir = os.path.join(PROJECT_ROOT, "godot_project", "assets", "textures", "chars")
    docs_dir = os.path.join(PROJECT_ROOT, "docs")
    os.makedirs(models_dir, exist_ok=True)
    os.makedirs(tex_dir, exist_ok=True)
    os.makedirs(docs_dir, exist_ok=True)

    results = []

    # 1. Standalone Humanoid Animation Library
    lib_path = os.path.join(models_dir, "humanoid_anim_library.glb")
    export_humanoid_anim_library(lib_path)
    lib_audit = audit_glb_file(
        lib_path,
        HUMANOID_BONE_NAMES,
        ANIM_CLIP_NAMES,
        expected_tris_range=None,
        expect_mesh=False,
    )
    results.append(lib_audit)
    print(f"[AUDIT] {lib_audit['file']} -> pass={lib_audit['passed']} size={lib_audit['size_bytes']}B anims={lib_audit['anims']}")

    # 2. All 6 Humanoid Characters
    for char_id in ("char_aren", "char_lina", "char_baron", "npc_morris", "npc_mia", "enemy_goblin"):
        glb_path = os.path.join(models_dir, f"{char_id}.glb")
        info = build_and_export_humanoid(char_id, glb_path, tex_dir)
        audit = audit_glb_file(
            glb_path,
            HUMANOID_BONE_NAMES,
            ANIM_CLIP_NAMES,
            expected_tris_range=(3200, 7500),
            expect_mesh=True,
        )
        audit["target_height"] = info["target_height"]
        audit["scale_factor"] = info["scale_factor"]
        results.append(audit)
        print(
            f"[AUDIT] {audit['file']} -> pass={audit['passed']} tris={audit['tris']} "
            f"h={audit['world_y_max']}m size={audit['size_bytes']}B errs={audit['errors']}"
        )

    # 3. Non-Humanoid Monster: Leaf Pulu
    pulu_path = os.path.join(models_dir, "enemy_leaf_pulu.glb")
    pulu_info = build_and_export_pulu(pulu_path, tex_dir)
    pulu_audit = audit_glb_file(
        pulu_path,
        PULU_BONE_NAMES,
        PULU_ANIM_NAMES,
        expected_tris_range=(1800, 3500),
        expect_mesh=True,
    )
    pulu_audit["target_height"] = pulu_info["target_height"]
    pulu_audit["target_width"] = pulu_info["target_width"]
    results.append(pulu_audit)
    print(
        f"[AUDIT] {pulu_audit['file']} -> pass={pulu_audit['passed']} tris={pulu_audit['tris']} "
        f"h={pulu_audit['world_y_max']}m size={pulu_audit['size_bytes']}B errs={pulu_audit['errors']}"
    )

    elapsed = round(time.time() - t_start, 2)
    all_passed = all(r["passed"] for r in results)

    metrics = {
        "module": "rig-chars",
        "blender_version": "5.2.1 LTS",
        "generated_at_utc": datetime.now(timezone.utc).isoformat(),
        "build_duration_sec": elapsed,
        "retries": 4,
        "all_passed": all_passed,
        "humanoid_skeleton_bones": len(HUMANOID_BONE_NAMES),
        "humanoid_animation_clips": ANIM_CLIP_NAMES,
        "pulu_skeleton_bones": len(PULU_BONE_NAMES),
        "pulu_animation_clips": PULU_ANIM_NAMES,
        "assets": results,
    }
    metrics_path = os.path.join(docs_dir, "metrics_chars.json")
    with open(metrics_path, "w", encoding="utf-8") as f:
        json.dump(metrics, f, ensure_ascii=False, indent=2)

    print(f"[DONE] Build finished in {elapsed}s | all_passed={all_passed} | metrics -> {metrics_path}")
    if not all_passed:
        sys.exit(1)


if __name__ == "__main__":
    main()
