#!/usr/bin/env python3
"""Safe single-instance Godot runner with strict timeout & leftover-process cleanup."""

from __future__ import annotations

import os
import subprocess
import sys

GODOT_EXE = r"E:\Godot\4.7.2\Godot_v4.7.2-stable_win64.exe"
PROJECT_DIR = r"C:\Users\82362\.gemini\antigravity\scratch\jrpg_3d_slice\godot_project"


def kill_stray_godot() -> None:
    subprocess.run(
        ["powershell", "-NoProfile", "-Command", "Get-Process *Godot* -ErrorAction SilentlyContinue | Stop-Process -Force"],
        capture_output=True,
        text=True,
        timeout=15,
    )


def main() -> int:
    if len(sys.argv) < 2:
        print("Usage: run_godot_safe.py <godot args...>")
        return 2

    timeout_sec = int(os.environ.get("GODOT_TIMEOUT_SEC", "180"))
    kill_stray_godot()
    cmd = [GODOT_EXE, "--path", PROJECT_DIR] + sys.argv[1:]
    print(f"[RUN_GODOT_SAFE] timeout={timeout_sec}s {' '.join(cmd)}", flush=True)
    rc = 1
    try:
        res = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=timeout_sec)
        if res.stdout:
            print(res.stdout, end="")
        if res.stderr:
            print(res.stderr, end="", file=sys.stderr)
        rc = res.returncode
    except subprocess.TimeoutExpired as exc:
        print(f"[RUN_GODOT_SAFE] TIMEOUT after {timeout_sec}s!", file=sys.stderr)
        if exc.stdout:
            print(exc.stdout if isinstance(exc.stdout, str) else exc.stdout.decode("utf-8", "replace"))
        if exc.stderr:
            print(exc.stderr if isinstance(exc.stderr, str) else exc.stderr.decode("utf-8", "replace"), file=sys.stderr)
        rc = 124
    finally:
        kill_stray_godot()
    print(f"[RUN_GODOT_SAFE] EXIT={rc}", flush=True)
    return rc


if __name__ == "__main__":
    sys.exit(main())
