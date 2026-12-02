#!/usr/bin/env python3
"""Round 41 True-Play Verification Gate Runner.

Strictly enforces Windbell Hamlet real-play & anti-regression gates:
  - Serial Godot 4.7.2 execution ONLY (0 concurrent Godot processes), hard timeouts <= 420s.
  - Verifies git immutability against `r40-baseline` via BOTH `git diff --stat r40-baseline`
    AND `git diff --name-status r40-baseline` (FAILS if git fails or any pre-R41 `round*` file changed).
  - Clears `godot_project/.godot/shader_cache` before running performance benchmarks.
  - Drives `godot_project/scenes/round41/r41_gate_runner.tscn` hosting either
    `r40_windbell_city.tscn` or `r41_windbell_city.tscn` in genuine `play` mode.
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
from typing import Any, Dict, List

from render_collision_heatmap import render_heatmap

REPO_ROOT = Path(__file__).resolve().parents[2]
GODOT_PROJECT = REPO_ROOT / "godot_project"
GODOT_CONSOLE = Path(r"E:\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe")
RUNNER_SCENE = "res://scenes/round41/r41_gate_runner.tscn"

PRE_R41_ROUND_RE = re.compile(
    r"^godot_project/(scripts|scenes|data|assets)/(?:round(?!41(?:_|/|\b))[^/]+|voxel_r11|battle|dungeon|qa|visual)/"
)


def _kill_stray_godot() -> None:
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
    changed_files: List[Dict[str, str]] = []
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


def _run_godot(args: List[str], timeout_sec: int, label: str, log_dir: Path) -> Dict[str, Any]:
    _kill_stray_godot()
    log_dir.mkdir(parents=True, exist_ok=True)
    log_path = log_dir / f"log_{label}.txt"
    t0 = time.time()
    print(f"[R41 GATE] >>> {label} (timeout={timeout_sec}s)", flush=True)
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
    print(f"[R41 GATE] <<< {label} rc={rc} elapsed={dt}s script_errors={len(errs)}", flush=True)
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


def _run_pixel_diff(out_dir: Path, ref_dir_arg: str, max_mae_pct: float) -> Dict[str, Any]:
    ref_dir = Path(ref_dir_arg)
    if not ref_dir.is_absolute():
        ref_dir = REPO_ROOT / ref_dir
    cur_dir = out_dir / "fixed_cams"
    diff_dir = out_dir / "pixel_diff"
    diff_dir.mkdir(parents=True, exist_ok=True)
    if not ref_dir.exists() or not cur_dir.exists():
        res = {"all_pass": False, "reason": f"missing_dir ref={ref_dir} cur={cur_dir}", "cameras": []}
        (out_dir / "pixel_diff_report.json").write_text(json.dumps(res, ensure_ascii=False, indent=2), encoding="utf-8")
        return res

    from PIL import Image, ImageChops
    import numpy as np

    ref_pngs = sorted(ref_dir.glob("cam*.png"))
    cams_res: List[Dict[str, Any]] = []
    worst_mae = 0.0
    for rp in ref_pngs:
        cp = cur_dir / rp.name
        if not cp.exists():
            cams_res.append({"name": rp.name, "ok": False, "reason": "missing_target_png"})
            worst_mae = 100.0
            continue
        ri = Image.open(rp).convert("RGB")
        ci = Image.open(cp).convert("RGB")
        size_match = (ri.size == ci.size)
        if not size_match:
            ci_cmp = ci.resize(ri.size, Image.BILINEAR)
        else:
            ci_cmp = ci
        arr_r = np.asarray(ri, dtype=np.float32)
        arr_c = np.asarray(ci_cmp, dtype=np.float32)
        abs_d = np.abs(arr_r - arr_c)
        mae_pct = round(float(abs_d.mean() / 255.0 * 100.0), 4)
        rmse = round(float(np.sqrt(np.mean((arr_r - arr_c) ** 2))), 4)
        max_ch_diff = int(abs_d.max())
        pct_gt2 = round(float((abs_d.max(axis=2) > 2.0).mean() * 100.0), 3)
        diff_vis = ImageChops.multiply(ImageChops.difference(ri, ci_cmp), Image.new("RGB", ri.size, (4, 4, 4)))
        diff_png = diff_dir / f"diff_{rp.name}"
        diff_vis.save(diff_png)
        worst_mae = max(worst_mae, mae_pct)
        cams_res.append({
            "name": rp.name,
            "ok": size_match and mae_pct <= max_mae_pct,
            "size_match": size_match,
            "mean_abs_diff_pct": mae_pct,
            "rmse": rmse,
            "max_channel_diff": max_ch_diff,
            "pct_pixels_diff_gt_2": pct_gt2,
            "diff_png": str(diff_png),
        })
    all_ok = len(ref_pngs) > 0 and all(bool(c.get("ok", False)) for c in cams_res)
    res = {
        "all_pass": all_ok,
        "ref_dir": str(ref_dir),
        "cur_dir": str(cur_dir),
        "max_mae_threshold_pct": max_mae_pct,
        "worst_mean_abs_diff_pct": worst_mae,
        "camera_count": len(cams_res),
        "cameras": cams_res,
    }
    (out_dir / "pixel_diff_report.json").write_text(json.dumps(res, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"[R41 PIXEL_DIFF] pass={all_ok} cams={len(cams_res)} worst_mae={worst_mae:.4f}%", flush=True)
    return res


def _run_wander_task(target_scene: str, out_dir: Path, sim_minutes: float, time_scale: float, log_dir: Path, tag_suffix: str) -> Dict[str, Any]:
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
            label=f"wander_{tag_suffix}_bot{bid}",
            log_dir=log_dir,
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
        "all_pass": (total_sim >= 40.0 and len(stuck_all) == 0 and len(fall_all) == 0 and len(clip_all) == 0 and len(bot_reports) == 4),
        "bots": bot_reports,
        "runs": runs_meta,
    }
    wander_json = out_dir / f"wander_{tag_suffix}.json"
    wander_json.write_text(json.dumps(merged, ensure_ascii=False, indent=2), encoding="utf-8")
    heatmap_png = out_dir / f"collision_heatmap_{tag_suffix}.png"
    hm_res = render_heatmap(wander_json, heatmap_png)
    merged["heatmap"] = hm_res
    return merged


def _run_perf_task(target_scene: str, out_dir: Path, perf_runs: int, log_dir: Path, tag_suffix: str) -> Dict[str, Any]:
    _clear_shader_cache()
    mode_flags = _scene_mode_flags(target_scene)
    runs: List[Dict[str, Any]] = []

    for r_idx in range(1, perf_runs + 1):
        if r_idx > 1:
            print(f"[R41 GATE] Cooling down 15s before perf run {r_idx}...", flush=True)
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
            label=f"perf_{tag_suffix}_run{r_idx}",
            log_dir=log_dir,
        )
        run_data: Dict[str, Any] = {"run_idx": r_idx, "exec": meta}
        if perf_p.exists():
            dst = out_dir / f"perf_{tag_suffix}_run{r_idx}.json"
            shutil.move(str(perf_p), str(dst))
            run_data.update(json.loads(dst.read_text(encoding="utf-8")))
        runs.append(run_data)

    valid = [r for r in runs if "avg_fps" in r]
    if not valid:
        summary = {"all_pass": False, "reason": "no_perf_runs_produced", "runs": runs}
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
    (out_dir / f"perf_{tag_suffix}_summary.json").write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding="utf-8")
    return summary


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--target-scene", default="res://scenes/round40_polish_ch1/r40_windbell_city.tscn")
    ap.add_argument("--out-dir", default="deliverables/round41/r40_baseline")
    ap.add_argument("--tasks", default="fixed_cams,e2e,wander,perf")
    ap.add_argument("--perf-runs", type=int, default=1)
    ap.add_argument("--sim-minutes", type=float, default=10.5)
    ap.add_argument("--time-scale", type=float, default=8.0)
    ap.add_argument("--pixel-diff-against", default="")
    ap.add_argument("--pixel-diff-max-mae", type=float, default=5.0)
    ap.add_argument("--skip-import", action="store_true")
    args = ap.parse_args()

    out_dir = Path(args.out_dir)
    if not out_dir.is_absolute():
        out_dir = REPO_ROOT / out_dir
    out_dir.mkdir(parents=True, exist_ok=True)
    log_dir = out_dir / "logs"

    tag_suffix = "r40" if "r40_" in args.target_scene else "r41"
    requested = [t.strip() for t in args.tasks.split(",") if t.strip()]
    mode_flags = _scene_mode_flags(args.target_scene)
    summary_p = out_dir / f"r41_gate_summary_{tag_suffix}.json"

    # Preserve completed prior task sections in out_dir when re-running a subset of tasks
    results: Dict[str, Any] = {}
    if summary_p.exists():
        try:
            loaded = json.loads(summary_p.read_text(encoding="utf-8"))
            if isinstance(loaded, dict):
                results = loaded
        except Exception:
            results = {}
    if "fixed_cams" not in results and (out_dir / "fixed_cams" / "fixed_cams_manifest.json").exists():
        results["fixed_cams"] = json.loads((out_dir / "fixed_cams" / "fixed_cams_manifest.json").read_text(encoding="utf-8"))
    if "e2e" not in results and (out_dir / "e2e" / "e2e_report.json").exists():
        results["e2e"] = json.loads((out_dir / "e2e" / "e2e_report.json").read_text(encoding="utf-8"))
    if "perf" not in results and (out_dir / f"perf_{tag_suffix}_summary.json").exists():
        results["perf"] = json.loads((out_dir / f"perf_{tag_suffix}_summary.json").read_text(encoding="utf-8"))

    immut = _check_git_immutability(out_dir)
    results["git_immutability"] = immut
    results["target_scene"] = args.target_scene
    if not immut.get("ok"):
        print("[R41 GATE] FAIL: git immutability check failed!", json.dumps(immut, ensure_ascii=False))
        return 1

    if not args.skip_import:
        results["import"] = _run_godot(["--headless", "--import", "--quit"], timeout_sec=180, label=f"import_{tag_suffix}", log_dir=log_dir)

    chk_meta = _run_godot(
        ["--headless", "--check-only", "--script", "res://scripts/round41_gate/r41_true_play_harness.gd", "--quit"],
        timeout_sec=30,
        label=f"check_harness_{tag_suffix}",
        log_dir=log_dir,
    )
    results["harness_parse_check"] = chk_meta
    if chk_meta.get("rc") != 0 or chk_meta.get("script_errors"):
        print("[R41 GATE] FAIL: harness script parse error!", chk_meta, flush=True)
        return 1

    if "fixed_cams" in requested:
        meta = _run_godot(
            [
                "--scene", RUNNER_SCENE,
                "--",
                f"--target-scene={args.target_scene}",
                "--gate-task=fixed_cams",
                f"--out-dir={out_dir.as_posix()}",
            ] + mode_flags,
            timeout_sec=180,
            label=f"fixed_cams_{tag_suffix}",
            log_dir=log_dir,
        )
        fc = {"exec": meta}
        mp = out_dir / "fixed_cams" / "fixed_cams_manifest.json"
        if mp.exists():
            fc.update(json.loads(mp.read_text(encoding="utf-8")))
        results["fixed_cams"] = fc
        if meta.get("rc") == 124 or meta.get("script_errors"):
            (out_dir / f"r41_gate_summary_{tag_suffix}.json").write_text(json.dumps(results, ensure_ascii=False, indent=2), encoding="utf-8")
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
            label=f"hudless_ui_bg_{tag_suffix}",
            log_dir=log_dir,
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
            ] + mode_flags,
            timeout_sec=360,
            label=f"e2e_{tag_suffix}",
            log_dir=log_dir,
        )
        e2e = {"exec": meta}
        ep = out_dir / "e2e" / "e2e_report.json"
        if ep.exists():
            e2e.update(json.loads(ep.read_text(encoding="utf-8")))
        results["e2e"] = e2e

    if "perf" in requested:
        results["perf"] = _run_perf_task(args.target_scene, out_dir, args.perf_runs, log_dir, tag_suffix)

    if "wander" in requested:
        results["wander"] = _run_wander_task(args.target_scene, out_dir, args.sim_minutes, args.time_scale, log_dir, tag_suffix)

    if args.pixel_diff_against.strip():
        results["pixel_diff"] = _run_pixel_diff(out_dir, args.pixel_diff_against.strip(), args.pixel_diff_max_mae)

    summary_p.write_text(json.dumps(results, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"[R41 GATE] Summary written -> {summary_p}", flush=True)

    # Check git immutability one final time after all Godot runs
    immut_post = _check_git_immutability(out_dir)
    if not immut_post.get("ok"):
        print("[R41 GATE] FAIL post-run git immutability!", json.dumps(immut_post, ensure_ascii=False))
        return 1

    ok_flags = [bool(immut_post.get("ok"))]
    if "fixed_cams" in requested:
        ok_flags.append(bool(results.get("fixed_cams", {}).get("all_pass", False)))
    if "hudless_ui_bg" in requested:
        ok_flags.append(bool(results.get("hudless_ui_bg", {}).get("all_pass", False)))
    if "e2e" in requested:
        ok_flags.append(bool(results.get("e2e", {}).get("all_pass", False)))
    if "perf" in requested:
        ok_flags.append(bool(results.get("perf", {}).get("all_pass", False)))
    if "wander" in requested:
        ok_flags.append(bool(results.get("wander", {}).get("all_pass", False)))
    if args.pixel_diff_against.strip():
        ok_flags.append(bool(results.get("pixel_diff", {}).get("all_pass", False)))
    return 0 if all(ok_flags) else 1


if __name__ == "__main__":
    raise SystemExit(main())
