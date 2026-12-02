#!/usr/bin/env python3
"""Round 42 True-Play Verification Gate Runner (Multi-Project Safe).

Enforces Windbell Hamlet R42 real-play, visual, performance, and glyph gates:
  - Multi-project Godot safety:
      * `_kill_stray_godot()` ONLY terminates Godot processes whose command line contains `jrpg_3d_slice`.
      * `_wait_for_other_godot_gpu(max_wait_sec=240)` waits in 5s intervals before launching ANY
        Godot GPU job if another project is using Godot on this PC.
  - Serial Godot 4.7.2 execution with hard timeouts <= 420s.
  - Enforces `git diff --stat r40-baseline` & `--name-status r40-baseline` immutability.
  - Audits 0 missing glyphs across `godot_project/core/` AND `godot_project/data/` in
    `LXGWWenKaiGB-Medium.ttf`.
  - Outputs all R42 results under `deliverables/round42/` (default target `r41_windbell_city.tscn`).
  - Supports `--steps all|e2e|wander|perf|cams|ui_live` (comma-separated allowed).
"""

from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path
from typing import Any, Dict, Iterable, List, Set

from fontTools.ttLib import TTFont

REPO_ROOT = Path(__file__).resolve().parents[2]
TOOLS_R41 = REPO_ROOT / "tools" / "round41"
if str(TOOLS_R41) not in sys.path:
    sys.path.insert(0, str(TOOLS_R41))

from render_collision_heatmap import render_heatmap  # noqa: E402

GODOT_PROJECT = REPO_ROOT / "godot_project"
GODOT_CONSOLE = Path(r"E:\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe")
RUNNER_SCENE = "res://scenes/round41/r41_gate_runner.tscn"
DEFAULT_TARGET_SCENE = "res://scenes/round41/r41_windbell_city.tscn"
FONT_MAIN_PATH = GODOT_PROJECT / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"

PRE_R41_ROUND_RE = re.compile(
    r"^godot_project/(scripts|scenes|data|assets)/(?:round(?!41(?:_|/|\b)|42(?:_|/|\b))[^/]+|voxel_r11|battle|dungeon|qa|visual)/"
)

STEP_ALIASES: Dict[str, List[str]] = {
    "all": ["cams", "e2e", "perf", "wander"],
    "cams": ["cams"],
    "fixed_cams": ["cams"],
    "e2e": ["e2e"],
    "ui_live": ["ui_live"],
    "perf": ["perf"],
    "wander": ["wander"],
    "hudless_ui_bg": ["hudless_ui_bg"],
}


def _query_godot_processes() -> List[Dict[str, Any]]:
    ps_cmd = (
        "Get-CimInstance Win32_Process -Filter \"Name like 'Godot%'\" | "
        "Select-Object ProcessId, Name, CommandLine | ConvertTo-Json -Compress"
    )
    proc = subprocess.run(
        ["powershell", "-NoProfile", "-Command", ps_cmd],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=15,
        check=False,
    )
    raw = proc.stdout.strip()
    if proc.returncode != 0 or not raw:
        return []
    try:
        parsed = json.loads(raw)
    except json.JSONDecodeError:
        return []
    if isinstance(parsed, dict):
        return [parsed]
    if isinstance(parsed, list):
        return [item for item in parsed if isinstance(item, dict)]
    return []


def _kill_stray_godot() -> None:
    """Terminate ONLY Godot processes whose CommandLine belongs to `jrpg_3d_slice`."""
    ps_cmd = (
        "Get-CimInstance Win32_Process -Filter \"Name like 'Godot%'\" | "
        "Where-Object { $_.CommandLine -and $_.CommandLine -like '*jrpg_3d_slice*' } | "
        "ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }"
    )
    subprocess.run(
        ["powershell", "-NoProfile", "-Command", ps_cmd],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        timeout=15,
        check=False,
    )


def _get_other_project_godot_processes(gpu_only: bool = True) -> List[Dict[str, Any]]:
    others: List[Dict[str, Any]] = []
    for p in _query_godot_processes():
        cmd = str(p.get("CommandLine") or "")
        low = cmd.lower()
        if "jrpg_3d_slice" in low:
            continue
        if gpu_only and "--headless" in low:
            continue
        others.append(p)
    return others


def _wait_for_other_godot_gpu(max_wait_sec: int = 240, include_headless: bool = False) -> None:
    """Block in 5s intervals until no external project Godot process is busy (optionally including headless)."""
    t0 = time.time()
    logged_wait = False
    gpu_only = not include_headless
    scope_lbl = "Godot (GPU/headless)" if include_headless else "Godot GPU"
    while True:
        others = _get_other_project_godot_processes(gpu_only=gpu_only)
        if not others:
            if logged_wait:
                dt = round(time.time() - t0, 1)
                print(f"[R42 GATE] External {scope_lbl} process finished after {dt}s; machine is clear.", flush=True)
            if not include_headless:
                headless_others = [
                    p for p in _get_other_project_godot_processes(gpu_only=False)
                    if "--headless" in str(p.get("CommandLine") or "").lower()
                ]
                if headless_others:
                    hdesc = "; ".join(f"pid={p.get('ProcessId')}" for p in headless_others)
                    print(f"[R42 GATE] Note: external --headless Godot running ({hdesc}); GPU is free.", flush=True)
            return
        elapsed = time.time() - t0
        desc = "; ".join(
            f"pid={p.get('ProcessId')} ({str(p.get('CommandLine') or '')[:90]})"
            for p in others
        )
        if elapsed >= max_wait_sec:
            raise RuntimeError(
                f"Timed out after {max_wait_sec}s waiting for external {scope_lbl} process(es): {desc}"
            )
        print(
            f"[R42 GATE] Busy with external {scope_lbl} process(es): {desc} "
            f"— waiting 5s ({int(elapsed)}s/{max_wait_sec}s)...",
            flush=True,
        )
        logged_wait = True
        time.sleep(5.0)


def _check_git_immutability(out_dir: Path) -> Dict[str, Any]:
    try:
        stat_p = subprocess.run(
            ["git", "diff", "--stat", "r40-baseline"],
            cwd=str(REPO_ROOT),
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=20,
            check=False,
        )
        ns_p = subprocess.run(
            ["git", "diff", "--name-status", "r40-baseline"],
            cwd=str(REPO_ROOT),
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=20,
            check=False,
        )
    except Exception as exc:
        res = {"ok": False, "reason": f"git_exec_error: {exc}", "violating_files": []}
        (out_dir / "git_immutability.json").write_text(json.dumps(res, ensure_ascii=False, indent=2), encoding="utf-8")
        return res

    if stat_p.returncode != 0 or ns_p.returncode != 0:
        res = {
            "ok": False,
            "reason": "git_diff_failed",
            "stat_rc": stat_p.returncode,
            "ns_rc": ns_p.returncode,
            "stderr": (stat_p.stderr + "\n" + ns_p.stderr).strip(),
            "violating_files": [],
        }
        (out_dir / "git_immutability.json").write_text(json.dumps(res, ensure_ascii=False, indent=2), encoding="utf-8")
        return res

    violating: List[Dict[str, str]] = []
    changed_files: List[Dict[str, Any]] = []
    for raw in ns_p.stdout.splitlines():
        if not raw.strip():
            continue
        parts = raw.split("\t")
        status = parts[0].strip()
        paths = [p.replace("\\", "/") for p in parts[1:]]
        changed_files.append({"status": status, "paths": paths})
        for p in paths:
            if PRE_R41_ROUND_RE.match(p):
                violating.append({"status": status, "path": p})

    res = {
        "ok": len(violating) == 0,
        "baseline_tag": "r40-baseline",
        "diff_stat": stat_p.stdout.strip(),
        "changed_files": changed_files,
        "violating_count": len(violating),
        "violating_files": violating,
    }
    (out_dir / "git_immutability.json").write_text(json.dumps(res, ensure_ascii=False, indent=2), encoding="utf-8")
    return res


def _extract_gd_string_literals(src: str) -> List[str]:
    out: List[str] = []
    for ln in src.splitlines():
        i = 0
        n = len(ln)
        in_str = None
        esc = False
        buf: List[str] = []
        while i < n:
            ch = ln[i]
            if esc:
                if in_str:
                    buf.append(ch)
                esc = False
                i += 1
                continue
            if ch == "\\":
                esc = True
                i += 1
                continue
            if in_str:
                if ch == in_str:
                    out.append("".join(buf))
                    buf.clear()
                    in_str = None
                else:
                    buf.append(ch)
                i += 1
                continue
            if ch == "#":
                break
            if ch in ('"', "'"):
                in_str = ch
                buf.clear()
            i += 1
    return out


def _iter_json_strings(obj: Any) -> Iterable[str]:
    if isinstance(obj, str):
        yield obj
    elif isinstance(obj, list):
        for item in obj:
            yield from _iter_json_strings(item)
    elif isinstance(obj, dict):
        for val in obj.values():
            yield from _iter_json_strings(val)


def _check_glyph_coverage(out_dir: Path) -> Dict[str, Any]:
    if not FONT_MAIN_PATH.exists():
        res = {"ok": False, "reason": f"missing_font: {FONT_MAIN_PATH}", "missing_count": -1}
        (out_dir / "glyph_audit.json").write_text(json.dumps(res, ensure_ascii=False, indent=2), encoding="utf-8")
        return res

    tt = TTFont(str(FONT_MAIN_PATH))
    cmap = set((tt.getBestCmap() or {}).keys())

    core_chars: Set[str] = set()
    data_chars: Set[str] = set()
    missing_core: Dict[str, List[str]] = {}
    missing_data: Dict[str, List[str]] = {}

    core_files = sorted((GODOT_PROJECT / "core").rglob("*.gd"))
    for p in core_files:
        rel = p.relative_to(GODOT_PROJECT).as_posix()
        for lit in _extract_gd_string_literals(p.read_text(encoding="utf-8")):
            for ch in lit:
                cp = ord(ch)
                if cp < 128 or cp == 0x00A0:
                    continue
                core_chars.add(ch)
                if cp not in cmap:
                    missing_core.setdefault(ch, []).append(rel)

    data_files = sorted((GODOT_PROJECT / "data").rglob("*.json"))
    for p in data_files:
        rel = p.relative_to(GODOT_PROJECT).as_posix()
        loaded = json.loads(p.read_text(encoding="utf-8"))
        for s in _iter_json_strings(loaded):
            for ch in s:
                cp = ord(ch)
                if cp < 128 or cp == 0x00A0:
                    continue
                data_chars.add(ch)
                if cp not in cmap:
                    missing_data.setdefault(ch, []).append(rel)

    all_missing = sorted(set(missing_core.keys()) | set(missing_data.keys()))
    res = {
        "ok": len(all_missing) == 0,
        "font": FONT_MAIN_PATH.relative_to(REPO_ROOT).as_posix(),
        "core_files_checked": len(core_files),
        "data_files_checked": len(data_files),
        "core_unique_non_ascii": len(core_chars),
        "data_unique_non_ascii": len(data_chars),
        "total_unique_non_ascii": len(core_chars | data_chars),
        "missing_count": len(all_missing),
        "missing_core": {k: sorted(set(v)) for k, v in missing_core.items()},
        "missing_data": {k: sorted(set(v)) for k, v in missing_data.items()},
    }
    (out_dir / "glyph_audit.json").write_text(json.dumps(res, ensure_ascii=False, indent=2), encoding="utf-8")
    print(
        f"[R42 GLYPH] ok={res['ok']} core={len(core_files)} files/{len(core_chars)} chars "
        f"data={len(data_files)} files/{len(data_chars)} chars missing={len(all_missing)}",
        flush=True,
    )
    return res


def _run_godot(
    args: List[str],
    timeout_sec: int,
    label: str,
    log_dir: Path,
    max_gpu_wait: int = 240,
    wait_include_headless: bool = False,
) -> Dict[str, Any]:
    is_gpu_job = "--headless" not in args
    if is_gpu_job:
        _wait_for_other_godot_gpu(max_wait_sec=max_gpu_wait, include_headless=wait_include_headless)
    _kill_stray_godot()
    log_dir.mkdir(parents=True, exist_ok=True)
    log_path = log_dir / f"log_{label}.txt"
    t0 = time.time()
    print(f"[R42 GATE] >>> {label} (gpu={is_gpu_job}, timeout={timeout_sec}s)", flush=True)
    with log_path.open("w", encoding="utf-8", errors="replace") as lf:
        try:
            proc = subprocess.run(
                [str(GODOT_CONSOLE), "--path", str(GODOT_PROJECT)] + args,
                cwd=str(REPO_ROOT),
                stdout=lf,
                stderr=subprocess.STDOUT,
                text=True,
                encoding="utf-8",
                errors="replace",
                timeout=timeout_sec,
            )
            rc = proc.returncode
        except subprocess.TimeoutExpired:
            _kill_stray_godot()
            rc = 124
    _kill_stray_godot()
    dt = round(time.time() - t0, 2)
    txt = log_path.read_text(encoding="utf-8", errors="replace") if log_path.exists() else ""
    errs = [
        ln.strip()
        for ln in txt.splitlines()
        if ("SCRIPT ERROR" in ln or "Parse Error" in ln or "SHADER ERROR" in ln)
    ]
    print(f"[R42 GATE] <<< {label} rc={rc} elapsed={dt}s script_errors={len(errs)}", flush=True)
    for e in errs[:10]:
        print("   ERR:", e, flush=True)
    return {"label": label, "rc": rc, "elapsed_sec": dt, "script_errors": errs, "log_path": str(log_path)}


def _clear_shader_cache() -> None:
    sc = GODOT_PROJECT / ".godot" / "shader_cache"
    if sc.exists():
        shutil.rmtree(sc, ignore_errors=True)


def _scene_mode_flags(target_scene: str) -> List[str]:
    if "r40_" in target_scene:
        return ["--r40-mode=play"]
    return ["--mode=play", "--r41-mode=play"]


def _run_wander_task(
    target_scene: str,
    out_dir: Path,
    sim_minutes: float,
    time_scale: float,
    log_dir: Path,
    max_gpu_wait: int,
) -> Dict[str, Any]:
    bot_reports: List[Dict[str, Any]] = []
    mode_flags = _scene_mode_flags(target_scene)
    runs_meta: List[Dict[str, Any]] = []

    for bid in range(4):
        meta = _run_godot(
            [
                "--headless",
                "--scene", RUNNER_SCENE,
                "--",
                f"--target-scene={target_scene}",
                "--gate-task=wander",
                f"--out-dir={out_dir.as_posix()}",
                f"--bot-idx={bid}",
                f"--sim-minutes={sim_minutes}",
                f"--time-scale={time_scale}",
            ] + mode_flags,
            timeout_sec=360,
            label=f"wander_r42_bot{bid}",
            log_dir=log_dir,
            max_gpu_wait=max_gpu_wait,
        )
        runs_meta.append(meta)
        bp = out_dir / f"wander_bot_{bid}.json"
        if bp.exists():
            d = json.loads(bp.read_text(encoding="utf-8"))
            bot_reports.extend(d.get("bots", []))

    total_sim = round(sum(float(b.get("sim_minutes", 0.0)) for b in bot_reports), 2)
    stuck_all: List[Dict[str, Any]] = []
    fall_all: List[Dict[str, Any]] = []
    clip_all: List[Dict[str, Any]] = []
    for b in bot_reports:
        stuck_all.extend(b.get("stuck_over_3s", []))
        fall_all.extend(b.get("fell_below_ground", []))
        clip_all.extend(b.get("wall_clip", []))

    merged = {
        "target_scene": target_scene,
        "total_sim_minutes": total_sim,
        "stuck_over_3s_count": len(stuck_all),
        "fell_below_ground_count": len(fall_all),
        "wall_clip_count": len(clip_all),
        "stuck_over_3s": stuck_all,
        "fell_below_ground": fall_all,
        "wall_clip": clip_all,
        "all_pass": (
            total_sim >= 40.0
            and len(stuck_all) == 0
            and len(fall_all) == 0
            and len(clip_all) == 0
            and len(bot_reports) == 4
        ),
        "bots": bot_reports,
        "runs": runs_meta,
    }
    wander_json = out_dir / "wander_r42.json"
    wander_json.write_text(json.dumps(merged, ensure_ascii=False, indent=2), encoding="utf-8")
    heatmap_png = out_dir / "collision_heatmap_r42.png"
    merged["heatmap"] = render_heatmap(wander_json, heatmap_png)
    return merged


def _run_perf_task(
    target_scene: str,
    out_dir: Path,
    perf_runs: int,
    log_dir: Path,
    max_gpu_wait: int,
) -> Dict[str, Any]:
    _clear_shader_cache()
    mode_flags = _scene_mode_flags(target_scene)
    runs: List[Dict[str, Any]] = []

    for r_idx in range(1, perf_runs + 1):
        if r_idx > 1:
            print(f"[R42 GATE] Cooling down 20s before perf run {r_idx}...", flush=True)
            time.sleep(20.0)
        perf_p = out_dir / "perf_run.json"
        if perf_p.exists():
            perf_p.unlink()
        meta = _run_godot(
            [
                "--scene", RUNNER_SCENE,
                "--",
                f"--target-scene={target_scene}",
                "--gate-task=perf",
                f"--out-dir={out_dir.as_posix()}",
            ] + mode_flags,
            timeout_sec=240,
            label=f"perf_r42_run{r_idx}",
            log_dir=log_dir,
            max_gpu_wait=max_gpu_wait,
            wait_include_headless=True,
        )
        run_data: Dict[str, Any] = {"run_idx": r_idx, "exec": meta}
        if perf_p.exists():
            dst = out_dir / f"perf_r42_run{r_idx}.json"
            shutil.move(str(perf_p), str(dst))
            run_data.update(json.loads(dst.read_text(encoding="utf-8")))
        runs.append(run_data)

    valid = [r for r in runs if "avg_fps" in r]
    if not valid:
        summary: Dict[str, Any] = {"all_pass": False, "reason": "no_perf_runs_produced", "runs": runs}
    else:
        worst_avg = min(float(r["avg_fps"]) for r in valid)
        worst_low1 = min(float(r["low_1pct_fps"]) for r in valid)
        worst_low01 = min(float(r["low_01pct_fps"]) for r in valid)
        worst_max_ms = max(float(r["max_ms"]) for r in valid)
        worst_spikes33 = max(int(r["spikes_over_33ms"]) for r in valid)
        worst_dc_max = max(int(r["draw_calls_max"]) for r in valid)
        all_ok = (
            len(valid) == perf_runs
            and worst_avg >= 90.0
            and worst_low1 >= 60.0
            and worst_low01 >= 45.0
            and worst_spikes33 == 0
            and worst_dc_max <= 2000
        )
        summary = {
            "all_pass": all_ok,
            "run_count": len(valid),
            "worst_avg_fps": worst_avg,
            "worst_low_1pct_fps": worst_low1,
            "worst_low_01pct_fps": worst_low01,
            "worst_max_ms": worst_max_ms,
            "worst_spikes_over_33ms": worst_spikes33,
            "worst_draw_calls_max": worst_dc_max,
            "runs": runs,
        }
    (out_dir / "perf_r42_summary.json").write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding="utf-8")
    return summary


def _expand_steps(raw_steps: str) -> List[str]:
    ordered: List[str] = []
    for tok in raw_steps.split(","):
        key = tok.strip().lower()
        if not key:
            continue
        if key not in STEP_ALIASES:
            raise ValueError(f"Unsupported step '{key}'. Allowed: all|e2e|wander|perf|cams|ui_live|hudless_ui_bg")
        for step in STEP_ALIASES[key]:
            if step not in ordered:
                ordered.append(step)
    return ordered


def main() -> int:
    ap = argparse.ArgumentParser(description="Round 42 True-Play Verification Gate Runner.")
    ap.add_argument("--target-scene", default=DEFAULT_TARGET_SCENE)
    ap.add_argument("--out-dir", default="deliverables/round42")
    ap.add_argument("--steps", default="all", help="all|e2e|wander|perf|cams|ui_live (comma-separated allowed)")
    ap.add_argument("--perf-runs", type=int, default=3)
    ap.add_argument("--sim-minutes", type=float, default=10.5)
    ap.add_argument("--time-scale", type=float, default=8.0)
    ap.add_argument("--max-gpu-wait", type=int, default=240)
    ap.add_argument("--skip-import", action="store_true")
    ap.add_argument("--skip-glyph-check", action="store_true")
    args = ap.parse_args()

    out_dir = Path(args.out_dir)
    if not out_dir.is_absolute():
        out_dir = REPO_ROOT / out_dir
    out_dir.mkdir(parents=True, exist_ok=True)
    log_dir = out_dir / "logs"

    requested = _expand_steps(args.steps)
    mode_flags = _scene_mode_flags(args.target_scene)
    summary_p = out_dir / "r42_gate_summary.json"

    results: Dict[str, Any] = {}
    if summary_p.exists():
        try:
            loaded = json.loads(summary_p.read_text(encoding="utf-8"))
            if isinstance(loaded, dict):
                results = loaded
        except Exception:
            results = {}

    immut = _check_git_immutability(out_dir)
    results["git_immutability"] = immut
    results["target_scene"] = args.target_scene
    if not immut.get("ok"):
        print("[R42 GATE] FAIL: git immutability check failed!", json.dumps(immut, ensure_ascii=False), flush=True)
        return 1

    if not args.skip_glyph_check:
        glyph_res = _check_glyph_coverage(out_dir)
        results["glyph_audit"] = glyph_res
        if not glyph_res.get("ok"):
            summary_p.write_text(json.dumps(results, ensure_ascii=False, indent=2), encoding="utf-8")
            print("[R42 GATE] FAIL: missing glyphs detected!", json.dumps(glyph_res, ensure_ascii=False), flush=True)
            return 1

    if not args.skip_import:
        results["import"] = _run_godot(
            ["--headless", "--import", "--quit"],
            timeout_sec=180,
            label="import_r42",
            log_dir=log_dir,
            max_gpu_wait=args.max_gpu_wait,
        )

    chk_meta = _run_godot(
        ["--headless", "--check-only", "--script", "res://scripts/round41_gate/r41_true_play_harness.gd", "--quit"],
        timeout_sec=30,
        label="check_harness_r42",
        log_dir=log_dir,
        max_gpu_wait=args.max_gpu_wait,
    )
    results["harness_parse_check"] = chk_meta
    if chk_meta.get("rc") != 0 or chk_meta.get("script_errors"):
        print("[R42 GATE] FAIL: harness script parse error!", chk_meta, flush=True)
        return 1

    try:
        if "cams" in requested:
            meta = _run_godot(
                [
                    "--scene", RUNNER_SCENE,
                    "--",
                    f"--target-scene={args.target_scene}",
                    "--gate-task=fixed_cams",
                    f"--out-dir={out_dir.as_posix()}",
                ] + mode_flags,
                timeout_sec=180,
                label="fixed_cams_r42",
                log_dir=log_dir,
                max_gpu_wait=args.max_gpu_wait,
            )
            fc = {"exec": meta}
            mp = out_dir / "fixed_cams" / "fixed_cams_manifest.json"
            if mp.exists():
                fc.update(json.loads(mp.read_text(encoding="utf-8")))
            results["cams"] = fc
            if meta.get("rc") == 124 or meta.get("script_errors"):
                summary_p.write_text(json.dumps(results, ensure_ascii=False, indent=2), encoding="utf-8")
                return 1

        if "hudless_ui_bg" in requested:
            meta = _run_godot(
                [
                    "--scene", RUNNER_SCENE,
                    "--",
                    f"--target-scene={args.target_scene}",
                    "--gate-task=hudless_ui_bg",
                    f"--out-dir={out_dir.as_posix()}",
                ] + mode_flags,
                timeout_sec=180,
                label="hudless_ui_bg_r42",
                log_dir=log_dir,
                max_gpu_wait=args.max_gpu_wait,
            )
            bg = {"exec": meta}
            bp = out_dir / "hudless_ui_bg" / "hudless_ui_bg_manifest.json"
            if bp.exists():
                bg.update(json.loads(bp.read_text(encoding="utf-8")))
            results["hudless_ui_bg"] = bg

        if "e2e" in requested:
            meta = _run_godot(
                [
                    "--scene", RUNNER_SCENE,
                    "--",
                    f"--target-scene={args.target_scene}",
                    "--gate-task=e2e",
                    f"--out-dir={out_dir.as_posix()}",
                    "--r42-capture-extra-ui",
                ] + mode_flags,
                timeout_sec=360,
                label="e2e_r42",
                log_dir=log_dir,
                max_gpu_wait=args.max_gpu_wait,
            )
            e2e = {"exec": meta}
            ep = out_dir / "e2e" / "e2e_report.json"
            if ep.exists():
                e2e.update(json.loads(ep.read_text(encoding="utf-8")))
            results["e2e"] = e2e

        if "ui_live" in requested:
            meta = _run_godot(
                [
                    "--scene", RUNNER_SCENE,
                    "--",
                    f"--target-scene={args.target_scene}",
                    "--gate-task=ui_live",
                    f"--out-dir={out_dir.as_posix()}",
                ] + mode_flags,
                timeout_sec=180,
                label="ui_live_r42",
                log_dir=log_dir,
                max_gpu_wait=args.max_gpu_wait,
            )
            ul = {"exec": meta}
            up = out_dir / "ui_live" / "ui_live_report.json"
            if up.exists():
                ul.update(json.loads(up.read_text(encoding="utf-8")))
            results["ui_live"] = ul

        if "perf" in requested:
            results["perf"] = _run_perf_task(
                args.target_scene, out_dir, args.perf_runs, log_dir, args.max_gpu_wait
            )

        if "wander" in requested:
            results["wander"] = _run_wander_task(
                args.target_scene, out_dir, args.sim_minutes, args.time_scale, log_dir, args.max_gpu_wait
            )
    except RuntimeError as exc:
        results["gpu_wait_error"] = str(exc)
        summary_p.write_text(json.dumps(results, ensure_ascii=False, indent=2), encoding="utf-8")
        print(f"[R42 GATE] FAIL: {exc}", flush=True)
        return 1

    summary_p.write_text(json.dumps(results, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"[R42 GATE] Summary written -> {summary_p}", flush=True)

    immut_post = _check_git_immutability(out_dir)
    if not immut_post.get("ok"):
        print("[R42 GATE] FAIL post-run git immutability!", json.dumps(immut_post, ensure_ascii=False), flush=True)
        return 1

    ok_flags = [bool(immut_post.get("ok"))]
    if not args.skip_glyph_check:
        ok_flags.append(bool(results.get("glyph_audit", {}).get("ok", False)))
    if "cams" in requested:
        ok_flags.append(bool(results.get("cams", {}).get("all_pass", False)))
    if "hudless_ui_bg" in requested:
        ok_flags.append(bool(results.get("hudless_ui_bg", {}).get("all_pass", False)))
    if "e2e" in requested:
        ok_flags.append(bool(results.get("e2e", {}).get("all_pass", False)))
        extra_ui = results.get("e2e", {}).get("extra_ui_captures", {})
        if extra_ui:
            ok_flags.append(bool(extra_ui.get("all_pass", False)))
    if "ui_live" in requested:
        ok_flags.append(bool(results.get("ui_live", {}).get("all_pass", False)))
    if "perf" in requested:
        ok_flags.append(bool(results.get("perf", {}).get("all_pass", False)))
    if "wander" in requested:
        ok_flags.append(bool(results.get("wander", {}).get("all_pass", False)))
    return 0 if all(ok_flags) else 1


if __name__ == "__main__":
    raise SystemExit(main())
