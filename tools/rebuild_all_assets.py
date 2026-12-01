"""One-click rebuild of all Blender 3D environment & character assets plus mesh validation.

Usage:
  python tools/rebuild_all_assets.py [--env-only] [--chars-only] [--skip-validate]
"""

from __future__ import annotations

import argparse
import os
import subprocess
import sys
import time
from typing import List

DEFAULT_BLENDER_EXE = r"E:\Blender\blender-5.2.1-windows-x64\blender.exe"


def _run_blender_script(blender_exe: str, script_path: str, extra_args: List[str] | None = None) -> float:
    t0 = time.time()
    cmd = [blender_exe, "--background", "--python", script_path]
    if extra_args:
        cmd.append("--")
        cmd.extend(extra_args)
    print(f"[REBUILD] Running: {' '.join(cmd)}")
    proc = subprocess.run(cmd, check=False)
    elapsed = round(time.time() - t0, 2)
    if proc.returncode != 0:
        raise RuntimeError(f"Script failed ({proc.returncode}): {script_path}")
    print(f"[REBUILD] Finished {os.path.basename(script_path)} in {elapsed}s")
    return elapsed


def main() -> int:
    parser = argparse.ArgumentParser(description="Rebuild all Windbell Hamlet 3D assets and run mesh audit.")
    parser.add_argument("--blender", default=os.environ.get("BLENDER_EXE", DEFAULT_BLENDER_EXE))
    parser.add_argument("--env-only", action="store_true", help="Only rebuild environment buildings and props")
    parser.add_argument("--chars-only", action="store_true", help="Only rebuild character/monster assets")
    parser.add_argument("--skip-validate", action="store_true", help="Skip validate_meshes.py audit step")
    args = parser.parse_args()

    if not os.path.exists(args.blender):
        raise FileNotFoundError(f"Blender 5.2.1 not found at: {args.blender}")

    project_root = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
    env_script = os.path.join(project_root, "tools", "blender", "env", "build_all_env.py")
    chars_script = os.path.join(project_root, "tools", "blender", "chars", "build_all_chars.py")
    validate_script = os.path.join(project_root, "tools", "validate_meshes.py")

    t_start = time.time()
    timings = {}

    if not args.chars_only:
        timings["env_sec"] = _run_blender_script(args.blender, env_script)

    if not args.env_only:
        if os.path.exists(chars_script):
            timings["chars_sec"] = _run_blender_script(args.blender, chars_script)
        else:
            print(f"[REBUILD] Note: character builder not yet present at {chars_script}, skipping chars step.")

    if not args.skip_validate:
        extra = ["--filter", "env/"] if args.env_only else (["--filter", "chars/"] if args.chars_only else [])
        timings["validate_sec"] = _run_blender_script(args.blender, validate_script, extra_args=extra)

    print(f"[REBUILD_COMPLETE] total_sec={round(time.time() - t_start, 2)} details={timings}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
