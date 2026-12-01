#!/usr/bin/env python3
"""Round 35 Phase 1 Core Verification Orchestrator.

Runs:
  1. `python tools/round35/check_r35_balance.py`
  2. CJK glyph coverage check across all Chinese text in
     `godot_project/data/round35/r35_rpg_database.json` and
     `godot_project/data/round35/r35_ui_theme_tokens.json` against
     `LXGWWenKaiGB-Regular.ttf` and `LXGWWenKaiGB-Medium.ttf` (0 missing glyphs).
  3. Godot 4.7.2 console headless `--import --quit` and
     `--script res://scripts/round35_xc_systems/r35_headless_verify.gd`
     (hard timeout 120s each, exit == 0, 0 GDScript errors/warnings).
  4. Saves structured report to `deliverables/round35/phase1_core_verify.json`.
"""

from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
import time
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parents[2]
PROJECT_DIR = ROOT / "godot_project"
DB_JSON_PATH = PROJECT_DIR / "data" / "round35" / "r35_rpg_database.json"
UI_TOKENS_PATH = PROJECT_DIR / "data" / "round35" / "r35_ui_theme_tokens.json"
BALANCE_SCRIPT = ROOT / "tools" / "round35" / "check_r35_balance.py"
VERIFY_SCRIPT_RES = "res://scripts/round35_xc_systems/r35_headless_verify.gd"
REPORT_PATH = ROOT / "deliverables" / "round35" / "phase1_core_verify.json"

FONT_REGULAR_PATH = PROJECT_DIR / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf"
FONT_MEDIUM_PATH = PROJECT_DIR / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"

GODOT_CANDIDATES = [
    Path(r"E:\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe"),
    Path(r"C:\Users\82362\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"),
]

# Detect CJK unified ideographs, compatibility ideographs, and CJK symbols/punctuation.
CJK_CHAR_RE = re.compile(r"[\u3000-\u303F\u3400-\u4DBF\u4E00-\u9FFF\uF900-\uFAFF\uFF00-\uFFEF]")


def find_godot_console() -> Path:
    for cand in GODOT_CANDIDATES:
        if cand.exists():
            return cand
    which_godot = shutil.which("godot")
    if which_godot:
        return Path(which_godot)
    raise FileNotFoundError(f"Godot 4.7.2 console executable not found in {GODOT_CANDIDATES}")


def kill_stray_godot() -> None:
    ps_cmd = (
        "Get-CimInstance Win32_Process | Where-Object { "
        "$_.Name -like 'Godot*' -and $_.CommandLine -like '*jrpg_3d_slice*' "
        "} | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }"
    )
    subprocess.run(
        ["powershell", "-NoProfile", "-Command", ps_cmd],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        timeout=20,
        check=False,
    )


def run_balance_check(timeout_sec: int = 60) -> dict[str, Any]:
    if not BALANCE_SCRIPT.exists():
        return {
            "passed": False,
            "exit_code": -1,
            "elapsed_sec": 0.0,
            "error": f"Missing script: {BALANCE_SCRIPT}",
            "stdout": "",
            "stderr": "",
        }
    t0 = time.time()
    try:
        proc = subprocess.run(
            [sys.executable, str(BALANCE_SCRIPT)],
            cwd=str(ROOT),
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=timeout_sec,
            check=False,
        )
        elapsed = round(time.time() - t0, 3)
        return {
            "passed": proc.returncode == 0,
            "exit_code": proc.returncode,
            "elapsed_sec": elapsed,
            "stdout": proc.stdout,
            "stderr": proc.stderr,
        }
    except subprocess.TimeoutExpired:
        return {
            "passed": False,
            "exit_code": -2,
            "elapsed_sec": round(time.time() - t0, 3),
            "error": f"Balance script timed out after {timeout_sec}s",
            "stdout": "",
            "stderr": "",
        }


def _collect_strings(obj: Any, out: list[str]) -> None:
    if isinstance(obj, str):
        out.append(obj)
    elif isinstance(obj, list):
        for item in obj:
            _collect_strings(item, out)
    elif isinstance(obj, dict):
        for k, v in obj.items():
            if isinstance(k, str):
                out.append(k)
            _collect_strings(v, out)


def run_cjk_glyph_check() -> dict[str, Any]:
    sources: dict[str, Path] = {
        "r35_rpg_database.json": DB_JSON_PATH,
        "r35_ui_theme_tokens.json": UI_TOKENS_PATH,
    }
    missing_files = [name for name, p in sources.items() if not p.exists()]
    if missing_files:
        return {
            "passed": False,
            "error": f"Missing JSON files: {missing_files}",
            "missing_files": missing_files,
        }

    for fp in (FONT_REGULAR_PATH, FONT_MEDIUM_PATH):
        if not fp.exists():
            return {
                "passed": False,
                "error": f"Missing font file: {fp}",
            }

    all_strings: list[str] = []
    per_file_cjk_count: dict[str, int] = {}
    for name, path in sources.items():
        data = json.loads(path.read_text(encoding="utf-8"))
        file_strings: list[str] = []
        _collect_strings(data, file_strings)
        all_strings.extend(file_strings)
        cjk_chars_file = {ch for s in file_strings for ch in s if CJK_CHAR_RE.match(ch)}
        per_file_cjk_count[name] = len(cjk_chars_file)

    # Check ALL non-whitespace characters from strings that contain Chinese text,
    # plus any stray CJK/non-ASCII symbols in any string.
    chars_to_check: set[str] = set()
    cjk_only_chars: set[str] = set()
    for s in all_strings:
        has_cjk = bool(CJK_CHAR_RE.search(s))
        for ch in s:
            if ch.isspace():
                continue
            if CJK_CHAR_RE.match(ch):
                cjk_only_chars.add(ch)
                chars_to_check.add(ch)
            elif has_cjk or ord(ch) > 127:
                chars_to_check.add(ch)

    font_results: dict[str, Any] = {}
    all_fonts_ok = True
    for font_label, font_path in [
        ("LXGWWenKaiGB-Regular.ttf", FONT_REGULAR_PATH),
        ("LXGWWenKaiGB-Medium.ttf", FONT_MEDIUM_PATH),
    ]:
        tt = TTFont(str(font_path), fontNumber=0)
        cmap = tt.getBestCmap() or {}
        missing = sorted(
            f"{ch} (U+{ord(ch):04X})" for ch in chars_to_check if ord(ch) not in cmap
        )
        font_results[font_label] = {
            "path": str(font_path),
            "missing_count": len(missing),
            "missing_glyphs": missing,
            "passed": len(missing) == 0,
        }
        if missing:
            all_fonts_ok = False

    return {
        "passed": all_fonts_ok and len(cjk_only_chars) > 0,
        "per_file_unique_cjk_chars": per_file_cjk_count,
        "unique_chars_checked": len(chars_to_check),
        "unique_cjk_chars_checked": len(cjk_only_chars),
        "fonts": font_results,
    }


def _scan_godot_issues(stdout_text: str, stderr_text: str) -> tuple[list[str], list[str]]:
    combined_lines = (stdout_text + "\n" + stderr_text).splitlines()
    errors: list[str] = []
    warnings: list[str] = []
    for raw_line in combined_lines:
        line = raw_line.strip()
        if not line:
            continue
        upper = line.upper()
        # Ignore our own structured JSON summary line when scanning
        if line.startswith("[R35_VERIFY_JSON]"):
            continue
        if (
            "SCRIPT ERROR" in upper
            or "PARSE ERROR" in upper
            or "USER ERROR" in upper
            or line.startswith("ERROR:")
            or "ERROR: " in upper
        ):
            errors.append(line)
        elif (
            "WARNING:" in upper
            or re.match(r"^W\s+\d+:", line)
            or "GDSCRIPT" in upper and "WARN" in upper
        ):
            warnings.append(line)
    return errors, warnings


def run_godot_headless(
    godot_exe: Path,
    godot_args: list[str],
    timeout_sec: int = 120,
) -> dict[str, Any]:
    cmd = [str(godot_exe), "--headless", "--path", str(PROJECT_DIR), *godot_args]
    t0 = time.time()
    try:
        proc = subprocess.run(
            cmd,
            cwd=str(PROJECT_DIR),
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=timeout_sec,
            check=False,
        )
        elapsed = round(time.time() - t0, 3)
        errors, warnings = _scan_godot_issues(proc.stdout or "", proc.stderr or "")
        return {
            "cmd": cmd,
            "exit_code": proc.returncode,
            "elapsed_sec": elapsed,
            "gdscript_errors": errors,
            "gdscript_warnings": warnings,
            "stdout": proc.stdout or "",
            "stderr": proc.stderr or "",
            "passed": proc.returncode == 0 and len(errors) == 0 and len(warnings) == 0,
        }
    except subprocess.TimeoutExpired:
        kill_stray_godot()
        return {
            "cmd": cmd,
            "exit_code": -2,
            "elapsed_sec": round(time.time() - t0, 3),
            "gdscript_errors": [f"Godot command timed out after {timeout_sec}s"],
            "gdscript_warnings": [],
            "stdout": "",
            "stderr": "",
            "passed": False,
        }


def extract_verify_payload(stdout_text: str) -> dict[str, Any]:
    for line in stdout_text.splitlines():
        s = line.strip()
        if s.startswith("[R35_VERIFY_JSON]"):
            payload_str = s[len("[R35_VERIFY_JSON]"):].strip()
            try:
                parsed = json.loads(payload_str)
                if isinstance(parsed, dict):
                    return parsed
            except json.JSONDecodeError as exc:
                return {"parse_error": str(exc), "raw": payload_str}
    return {}


def main() -> int:
    parser = argparse.ArgumentParser(description="Run Round 35 Phase 1 core verification checks.")
    parser.add_argument("--timeout", type=int, default=120, help="Hard timeout in seconds per Godot call.")
    args = parser.parse_args()

    REPORT_PATH.parent.mkdir(parents=True, exist_ok=True)
    godot_exe = find_godot_console()

    print("[1/4] Running check_r35_balance.py...")
    balance_res = run_balance_check(timeout_sec=60)
    print(f"      balance passed={balance_res['passed']} exit={balance_res['exit_code']}")

    print("[2/4] Running CJK glyph coverage check...")
    glyph_res = run_cjk_glyph_check()
    print(
        f"      glyphs passed={glyph_res.get('passed')} "
        f"cjk_chars={glyph_res.get('unique_cjk_chars_checked', 0)}"
    )

    kill_stray_godot()
    print(f"[3/4] Running Godot headless --import --quit (timeout={args.timeout}s)...")
    import_res = run_godot_headless(godot_exe, ["--import", "--quit"], timeout_sec=args.timeout)
    print(
        f"      import passed={import_res['passed']} exit={import_res['exit_code']} "
        f"errs={len(import_res['gdscript_errors'])} warns={len(import_res['gdscript_warnings'])}"
    )

    print(f"[4/4] Running Godot headless r35_headless_verify.gd (timeout={args.timeout}s)...")
    verify_res = run_godot_headless(
        godot_exe,
        ["--script", VERIFY_SCRIPT_RES],
        timeout_sec=args.timeout,
    )
    kill_stray_godot()

    verify_payload = extract_verify_payload(verify_res.get("stdout", ""))
    verify_script_all_pass = bool(verify_payload.get("all_pass", False))
    verify_passed = bool(verify_res["passed"]) and verify_script_all_pass
    verify_res["passed"] = verify_passed
    verify_res["verify_payload"] = verify_payload
    print(
        f"      verify passed={verify_passed} exit={verify_res['exit_code']} "
        f"checks={verify_payload.get('passed_count', 0)}/{verify_payload.get('total_count', 0)} "
        f"errs={len(verify_res['gdscript_errors'])} warns={len(verify_res['gdscript_warnings'])}"
    )

    all_pass = (
        bool(balance_res["passed"])
        and bool(glyph_res.get("passed", False))
        and bool(import_res["passed"])
        and bool(verify_passed)
    )

    report: dict[str, Any] = {
        "schema_version": "r35_phase1_core_verify_v1",
        "timestamp_utc": datetime.now(timezone.utc).isoformat(),
        "godot_exe": str(godot_exe),
        "all_pass": all_pass,
        "balance_check": balance_res,
        "glyph_check": glyph_res,
        "godot_import": {
            "passed": import_res["passed"],
            "exit_code": import_res["exit_code"],
            "elapsed_sec": import_res["elapsed_sec"],
            "gdscript_errors": import_res["gdscript_errors"],
            "gdscript_warnings": import_res["gdscript_warnings"],
            "stdout_tail": import_res["stdout"].splitlines()[-20:],
            "stderr_tail": import_res["stderr"].splitlines()[-20:],
        },
        "godot_headless_verify": {
            "passed": verify_passed,
            "exit_code": verify_res["exit_code"],
            "elapsed_sec": verify_res["elapsed_sec"],
            "gdscript_errors": verify_res["gdscript_errors"],
            "gdscript_warnings": verify_res["gdscript_warnings"],
            "verify_summary": verify_payload,
            "stdout_lines": verify_res["stdout"].splitlines(),
            "stderr_lines": verify_res["stderr"].splitlines(),
        },
    }

    REPORT_PATH.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"[REPORT] Wrote {REPORT_PATH} (all_pass={all_pass})")

    if not all_pass:
        if not balance_res["passed"]:
            print("[FAIL DETAIL] balance_check stdout:\n" + balance_res.get("stdout", ""))
            print("[FAIL DETAIL] balance_check stderr:\n" + balance_res.get("stderr", ""))
        if not glyph_res.get("passed", False):
            print("[FAIL DETAIL] glyph_check:", json.dumps(glyph_res, ensure_ascii=False))
        if not import_res["passed"]:
            print("[FAIL DETAIL] godot_import errors:", import_res["gdscript_errors"])
            print("[FAIL DETAIL] godot_import warnings:", import_res["gdscript_warnings"])
            print("[FAIL DETAIL] godot_import stderr:\n" + import_res["stderr"])
        if not verify_passed:
            print("[FAIL DETAIL] godot_headless_verify errors:", verify_res["gdscript_errors"])
            print("[FAIL DETAIL] godot_headless_verify warnings:", verify_res["gdscript_warnings"])
            print("[FAIL DETAIL] godot_headless_verify stdout:\n" + verify_res["stdout"])
            print("[FAIL DETAIL] godot_headless_verify stderr:\n" + verify_res["stderr"])
        return 1

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
