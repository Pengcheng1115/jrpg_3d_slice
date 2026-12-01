"""Entry script to build all 6 buildings and 10 environment props via Blender 5.2.1."""

from __future__ import annotations

import os
import sys

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
BLENDER_TOOLS_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, ".."))
PROJECT_ROOT = os.path.abspath(os.path.join(BLENDER_TOOLS_DIR, "..", ".."))

if BLENDER_TOOLS_DIR not in sys.path:
    sys.path.insert(0, BLENDER_TOOLS_DIR)

from env.build_buildings import build_all_buildings
from env.build_props import build_all_props


def main() -> None:
    b_res = build_all_buildings(PROJECT_ROOT)
    p_res = build_all_props(PROJECT_ROOT)
    print(f"[ENV_ALL_DONE] buildings={len(b_res)}, props={len(p_res)}")


if __name__ == "__main__":
    main()
