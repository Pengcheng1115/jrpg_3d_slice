"""Master entry script to build, export, and audit all Round 2 characters & monsters.

Usage:
  E:/Blender/blender-5.2.1-windows-x64/blender.exe --background --python tools/blender/round2_chars/build_all_round2_chars.py
"""

import json
import os
import sys
import time
from datetime import datetime, timezone

THIS_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_ROOT = os.path.abspath(os.path.join(THIS_DIR, "..", "..", ".."))
if THIS_DIR not in sys.path:
    sys.path.insert(0, THIS_DIR)

from build_v2_characters import (
    build_v2_aren,
    build_v2_baron,
    build_v2_lina,
    build_v2_npc_mia,
    build_v2_npc_morris,
)
from build_skeletons_v2 import build_v2_skeleton_mage, build_v2_skeleton_warrior
from build_quaternius_monsters import build_quat_legacy_bat, build_quat_legacy_slime


def main():
    t_total_start = time.time()
    chars_dir = os.path.join(PROJECT_ROOT, "godot_project", "assets", "chars_v2")
    tex_dir = os.path.join(chars_dir, "textures")
    monsters_dir = os.path.join(PROJECT_ROOT, "godot_project", "assets", "monsters_v2")
    docs_dir = os.path.join(PROJECT_ROOT, "docs")
    os.makedirs(chars_dir, exist_ok=True)
    os.makedirs(tex_dir, exist_ok=True)
    os.makedirs(monsters_dir, exist_ok=True)
    os.makedirs(docs_dir, exist_ok=True)

    only_filter = None
    for arg in sys.argv:
        if arg.startswith("--only="):
            only_filter = arg.split("=", 1)[1].strip()

    jobs = [
        ("v2_aren", "chars_v2", lambda: build_v2_aren(PROJECT_ROOT, os.path.join(chars_dir, "v2_aren.glb"), tex_dir)),
        ("v2_lina", "chars_v2", lambda: build_v2_lina(PROJECT_ROOT, os.path.join(chars_dir, "v2_lina.glb"), tex_dir)),
        ("v2_baron", "chars_v2", lambda: build_v2_baron(PROJECT_ROOT, os.path.join(chars_dir, "v2_baron.glb"), tex_dir)),
        ("v2_npc_morris", "chars_v2", lambda: build_v2_npc_morris(PROJECT_ROOT, os.path.join(chars_dir, "v2_npc_morris.glb"), tex_dir)),
        ("v2_npc_mia", "chars_v2", lambda: build_v2_npc_mia(PROJECT_ROOT, os.path.join(chars_dir, "v2_npc_mia.glb"), tex_dir)),
        ("v2_skeleton_warrior", "monsters_v2", lambda: build_v2_skeleton_warrior(PROJECT_ROOT, os.path.join(monsters_dir, "v2_skeleton_warrior.glb"))),
        ("v2_skeleton_mage", "monsters_v2", lambda: build_v2_skeleton_mage(PROJECT_ROOT, os.path.join(monsters_dir, "v2_skeleton_mage.glb"))),
        ("quat_legacy_slime", "monsters_v2", lambda: build_quat_legacy_slime(PROJECT_ROOT, os.path.join(monsters_dir, "quat_legacy_slime.glb"))),
        ("quat_legacy_bat", "monsters_v2", lambda: build_quat_legacy_bat(PROJECT_ROOT, os.path.join(monsters_dir, "quat_legacy_bat.glb"))),
    ]

    results = []
    for name, category, fn in jobs:
        if only_filter and only_filter != name:
            continue
        print(f"=== Building {name} ({category}) ===")
        audit = fn()
        audit["id"] = name
        audit["category"] = category
        audit["file_rel"] = os.path.relpath(audit["file"], PROJECT_ROOT).replace("\\", "/")
        results.append(audit)
        print(
            f"[AUDIT] {name:20s} pass={audit['passed']} tris={audit['tris']:5d} bones={audit['bones']:2d} "
            f"anims={audit['animation_count']:2d} min_y={audit['min_y_godot']:.4f} "
            f"bbox={audit['bbox_xyz_godot']} size={audit['size_bytes']}B sec={audit['build_sec']}s "
            f"missing={audit['missing_required_anims']}"
        )

    total_sec = round(time.time() - t_total_start, 2)
    chars_only = [r for r in results if r["category"] == "chars_v2"]
    monsters_only = [r for r in results if r["category"] == "monsters_v2"]
    avg_char_build_sec = round(sum(r["build_sec"] for r in chars_only) / max(len(chars_only), 1), 2)

    if only_filter is None:
        metrics = {
            "module": "char-variants",
            "blender_version": "5.2.1 LTS",
            "generated_at_utc": datetime.now(timezone.utc).isoformat(),
            "forward_convention": {
                "blender_front_axis": "-Y",
                "godot_front_axis": "+Z",
                "note": "All chars_v2 and monsters_v2 match KayKit native forward (+Z in Godot, min_y = 0). Note Round 1 used -Z forward; world-v2 should orient +Z forward.",
            },
            "scale_convention": {
                "chars_v2_height_range_m": [round(min(r["bbox_xyz_godot"][1] for r in chars_only), 3), round(max(r["bbox_xyz_godot"][1] for r in chars_only), 3)],
                "skeletons_height_range_m": [round(min(r["bbox_xyz_godot"][1] for r in monsters_only if "skeleton" in r["id"]), 3), round(max(r["bbox_xyz_godot"][1] for r in monsters_only if "skeleton" in r["id"]), 3)],
                "quat_slime_target_height_m": 0.90,
                "quat_bat_target_height_m": 1.05,
                "note": "KayKit ~2.1 head-to-body native scale (~2.1-2.45m); Slime ~0.90m and Bat ~1.05m proportioned directly to KayKit scale.",
            },
            "timing_summary": {
                "total_script_run_and_export_sec": total_sec,
                "avg_per_new_character_export_sec": avg_char_build_sec,
                "per_character_export_sec": {r["id"]: r["build_sec"] for r in results},
                "authoring_time_note": "Writing reusable Round 2 Blender pipeline modules (tex_palette_utils, hair_and_props_geo, anim_and_export_utils, builders) took ~15 min upfront; once scripted, generating & exporting each new variant character takes ~15-20 seconds.",
            },
            "all_passed": all(r["passed"] for r in results),
            "assets": results,
        }
        metrics_path = os.path.join(docs_dir, "metrics_char_expansion.json")
        with open(metrics_path, "w", encoding="utf-8") as f:
            json.dump(metrics, f, ensure_ascii=False, indent=2)
        print(f"[DONE] Total {total_sec}s | avg char={avg_char_build_sec}s | all_passed={metrics['all_passed']} -> {metrics_path}")

    if not all(r["passed"] for r in results):
        sys.exit(1)


if __name__ == "__main__":
    main()
