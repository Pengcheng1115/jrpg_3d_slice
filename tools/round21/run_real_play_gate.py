#!/usr/bin/env python3
"""Run Round 21 Real-Play Gate (--r21-mode=verify_real_play_gate), compute exact
1920x1080 GPU burst A->B->A flicker & image luma/std assertions, render
real_play_perf_curve.png, and clean temporary burst RGB buffers."""

from __future__ import annotations

import argparse
import csv
import json
import shutil
import subprocess
import sys
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib import font_manager
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
RUN_SAFE = ROOT / "tools" / "round21" / "run_godot_safe.py"
GATE_DIR = ROOT / "deliverables" / "round21" / "real_play_gate"
FONT_CANDIDATES = [
    ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf",
    Path(r"C:\Windows\Fonts\msyh.ttc"),
    Path(r"C:\Windows\Fonts\simhei.ttf"),
]


def pick_font_path() -> str:
    for p in FONT_CANDIDATES:
        if p.exists():
            return str(p)
    raise FileNotFoundError("No CJK TrueType font found")


def analyze_png_fullres(png_path: Path) -> dict:
    if not png_path.exists():
        return {"mean_luma": 0.0, "dark_pixel_ratio": 1.0, "rgb_std": 0.0, "exists": False}
    with Image.open(png_path) as im:
        arr = np.asarray(im.convert("RGB"), dtype=np.float32) / 255.0
    luma = 0.2126 * arr[:, :, 0] + 0.7152 * arr[:, :, 1] + 0.0722 * arr[:, :, 2]
    return {
        "exists": True,
        "mean_luma": round(float(luma.mean()), 4),
        "dark_pixel_ratio": round(float((luma < 0.04).mean()), 4),
        "rgb_std": round(float(arr.std()), 4),
    }


def analyze_burst_flicker(burst_dir: Path, burst_meta: list[dict], out_dir: Path) -> dict:
    max_raw_pct = 0.0
    max_patch_pct = 0.0
    max_static_patch_pct = 0.0
    max_move_macro_pct = 0.0
    max_move_luma_pop = 0.0
    per_burst = []

    for b in burst_meta:
        name = b["name"]
        is_static = name.endswith("_static")
        n_frames = int(b.get("frames", 30))
        w = int(b.get("width", 1920))
        h = int(b.get("height", 1080))
        lumas = []
        for fi in range(n_frames):
            raw_p = burst_dir / f"{name}_{fi:02d}.rgb"
            if not raw_p.exists():
                continue
            buf = np.fromfile(raw_p, dtype=np.uint8)
            if buf.size != w * h * 3:
                continue
            arr = buf.reshape((h, w, 3)).astype(np.float32) / 255.0
            luma = 0.2126 * arr[:, :, 0] + 0.7152 * arr[:, :, 1] + 0.0722 * arr[:, :, 2]
            lumas.append(luma)

        b_max_raw = 0.0
        b_max_patch = 0.0
        b_max_macro = 0.0
        b_max_luma_pop = 0.0
        peak_t = -1
        for t in range(1, len(lumas) - 1):
            l0, l1, l2 = lumas[t - 1], lumas[t], lumas[t + 1]
            d1 = l1 - l0
            d2 = l2 - l1
            ad1 = np.abs(d1)
            ad2 = np.abs(d2)
            rev = np.abs(l2 - l0)
            # High-frequency A -> B -> A oscillation: large jump, immediate reversal, returns near A
            mask = (ad1 > 0.10) & (ad2 > 0.10) & ((d1 * d2) < 0.0) & (rev < 0.55 * np.maximum(ad1, ad2))
            raw_pct = float(mask.mean() * 100.0)
            # 2x2 connected flicker patch (exact pixel check for static bursts)
            patch_mask = mask[:-1, :-1] & mask[:-1, 1:] & mask[1:, :-1] & mask[1:, 1:]
            patch_pct = float(patch_mask.mean() * 100.0)

            # 120x120 macro-block A->B->A flash check (detects popping buildings/walls/surfaces during motion without companion hair parallax false-positives)
            bh, bw = h // 120, w // 120
            b0 = l0[:bh * 120, :bw * 120].reshape(bh, 120, bw, 120).mean(axis=(1, 3))
            b1 = l1[:bh * 120, :bw * 120].reshape(bh, 120, bw, 120).mean(axis=(1, 3))
            b2 = l2[:bh * 120, :bw * 120].reshape(bh, 120, bw, 120).mean(axis=(1, 3))
            bd1 = b1 - b0
            bd2 = b2 - b1
            bad1 = np.abs(bd1)
            bad2 = np.abs(bd2)
            brev = np.abs(b2 - b0)
            macro_raw_mask = (bad1 > 0.08) & (bad2 > 0.08) & ((bd1 * bd2) < 0.0) & (brev < 0.55 * np.maximum(bad1, bad2))
            macro_mask = macro_raw_mask[:-1, :-1] & macro_raw_mask[:-1, 1:] & macro_raw_mask[1:, :-1] & macro_raw_mask[1:, 1:]
            macro_pct = float(macro_mask.mean() * 100.0)

            m0, m1, m2 = float(l0.mean()), float(l1.mean()), float(l2.mean())
            md1, md2 = m1 - m0, m2 - m1
            luma_pop = min(abs(md1), abs(md2)) if (md1 * md2 < 0.0 and abs(m2 - m0) < 0.55 * max(abs(md1), abs(md2))) else 0.0

            b_max_raw = max(b_max_raw, raw_pct)
            if patch_pct > b_max_patch:
                b_max_patch = patch_pct
                if is_static:
                    peak_t = t
            if macro_pct > b_max_macro:
                b_max_macro = macro_pct
                if not is_static:
                    peak_t = t
            b_max_luma_pop = max(b_max_luma_pop, luma_pop)

        max_raw_pct = max(max_raw_pct, b_max_raw)
        if is_static:
            max_static_patch_pct = max(max_static_patch_pct, b_max_patch)
            max_patch_pct = max(max_patch_pct, b_max_patch)
        else:
            max_move_macro_pct = max(max_move_macro_pct, b_max_macro)
            max_move_luma_pop = max(max_move_luma_pop, b_max_luma_pop)
            max_patch_pct = max(max_patch_pct, b_max_macro)
        per_burst.append({
            "name": name,
            "mode": "static" if is_static else "move",
            "frames_analyzed": len(lumas),
            "max_raw_flicker_pct": round(b_max_raw, 4),
            "max_patch_flicker_pct": round(b_max_patch, 4),
            "max_macro_flicker_pct": round(b_max_macro, 4),
            "max_frame_luma_pop": round(b_max_luma_pop, 5),
            "peak_frame_idx": peak_t,
        })

    return {
        "max_raw_flicker_pct": round(max_raw_pct, 4),
        "max_static_flicker_pixel_pct": round(max_static_patch_pct, 4),
        "max_move_macro_flicker_pct": round(max_move_macro_pct, 4),
        "max_move_frame_luma_pop": round(max_move_luma_pop, 5),
        "max_flicker_pixel_pct": round(max_patch_pct, 4),
        "per_burst": per_burst,
    }


def plot_real_play_perf(csv_path: Path, report: dict, out_png: Path, font_path: str) -> None:
    frames = []
    ms_vals = []
    dc_vals = []
    phases = []
    with csv_path.open("r", encoding="utf-8") as fh:
        reader = csv.DictReader(fh)
        for row in reader:
            frames.append(int(row["frame"]))
            ms_vals.append(float(row["frame_ms"]))
            dc_vals.append(int(row["draw_calls"]))
            phases.append(row["phase"])

    arr = np.array(ms_vals, dtype=np.float64)
    fp = font_manager.FontProperties(fname=font_path)
    g4 = report["g4_real_play_perf"]
    st = g4["steady_state"]

    fig, ax = plt.subplots(figsize=(14, 6.4), dpi=150)
    fig.patch.set_facecolor("#151922")
    ax.set_facecolor("#1B212C")

    ax.plot(frames, arr, color="#4FD1C5", linewidth=0.9, alpha=0.88, label="单帧耗时 (ms)")
    if len(arr) >= 30:
        kernel = np.ones(30) / 30.0
        ma = np.convolve(arr, kernel, mode="same")
        ax.plot(frames, ma, color="#F6AD55", linewidth=1.8, label="30帧滑动均值 (ms)")

    ax.axvline(60, color="#A0AEC0", linestyle="-.", linewidth=1.1, label="冷启动结束 (Frame 60)")
    ax.axhline(11.11, color="#63B3ED", linestyle="--", linewidth=1.1, label="90 FPS 目标线 (11.11 ms)")
    ax.axhline(16.67, color="#68D391", linestyle="--", linewidth=1.2, label="60 FPS 底线 (16.67 ms)")
    ax.axhline(33.33, color="#FC8181", linestyle=":", linewidth=1.4, label="30 FPS 尖峰红线 (33.33 ms)")

    ax.set_ylim(0.0, max(36.0, float(arr.max()) * 1.18))
    ax.set_xlim(0, max(1, len(frames) - 1))
    ax.grid(True, color="#2D3748", alpha=0.65, linewidth=0.7)
    ax.tick_params(colors="#CBD5E0")
    for spine in ax.spines.values():
        spine.set_color("#4A5568")

    tag_str = "修复前基线" if report.get("is_baseline") else "修复后实机"
    ax.set_xlabel("帧序号 (真实 play 模式 · 含 HUD · 无作弊预热 · 360° 甩视角 + 进出室内)", fontproperties=fp, fontsize=12, color="#E2E8F0")
    ax.set_ylabel("帧耗时 Frame Time (ms)", fontproperties=fp, fontsize=12, color="#E2E8F0")
    ax.set_title(
        f"晨风镇 Round 21 诚实真玩性能曲线 [{tag_str}] (稳态 Avg {st['avg_fps']:.1f} FPS | 1% Low {st['low_1pct_fps']:.1f} FPS | 0.1% Low {st['low_01pct_fps']:.1f} FPS)",
        fontproperties=fp,
        fontsize=14,
        color="#FBD38D",
        pad=14,
    )

    stats_text = (
        f"总帧数: {g4['frames']} | 全程均帧: {g4['avg_fps']:.1f} FPS | 稳态均帧: {st['avg_fps']:.1f} FPS\n"
        f"稳态 1% Low: {st['low_1pct_fps']:.1f} FPS | 0.1% Low: {st['low_01pct_fps']:.1f} FPS\n"
        f"冷启动 Max: {g4['cold_start']['max_ms']:.2f} ms | 稳态 P99: {st['p99_ms']:.2f} ms | Max: {g4['max_ms']:.2f} ms\n"
        f">33ms 尖峰: {g4['spikes_over_33ms']} | Draw Calls 均值: {g4['draw_calls_avg']} (Max {g4['draw_calls_max']}) | Primitives: {g4['primitives_avg']:,}"
    )
    ax.text(
        0.02, 0.96, stats_text,
        transform=ax.transAxes,
        verticalalignment="top",
        fontproperties=fp,
        fontsize=10.5,
        color="#F7FAFC",
        bbox=dict(boxstyle="round,pad=0.45", facecolor="#10141C", edgecolor="#4FD1C5", alpha=0.90),
    )

    leg = ax.legend(loc="upper right", prop=fp, facecolor="#10141C", edgecolor="#4A5568")
    for txt in leg.get_texts():
        txt.set_color("#EDF2F7")

    fig.tight_layout()
    fig.savefig(out_png, facecolor=fig.get_facecolor())
    plt.close(fig)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--baseline", action="store_true")
    parser.add_argument("--keep-bursts", action="store_true")
    args = parser.parse_args()

    out_dir = (GATE_DIR / "baseline") if args.baseline else GATE_DIR
    out_dir.mkdir(parents=True, exist_ok=True)

    godot_args = [
        sys.executable,
        str(RUN_SAFE),
        "--scene",
        "res://scenes/round21_expanded/c4_windbell_town.tscn",
        "--",
        "--r21-mode=verify_real_play_gate",
    ]
    if args.baseline:
        godot_args.append("--r21-gate-tag=baseline")

    env = dict(**__import__("os").environ)
    env["GODOT_TIMEOUT_SEC"] = "240"
    res = subprocess.run(godot_args, env=env)

    report_path = out_dir / "real_play_gate_report.json"
    if not report_path.exists():
        print(f"[RUN_REAL_PLAY_GATE] ERROR: missing report at {report_path} (godot rc={res.returncode})", file=sys.stderr)
        return 2

    report = json.loads(report_path.read_text(encoding="utf-8"))

    # Re-verify full-resolution 1920x1080 PNG metrics for G1
    g1 = report["g1_interiors"]
    g1_ok = True
    for r in g1["rooms"]:
        m = analyze_png_fullres(Path(r["image_path"]))
        r.update(m)
        pos_ok = (-85.0 <= r["y_after_enter"] <= -70.0) and (-85.0 <= r["walk_min_y"] <= -70.0) and (-85.0 <= r["walk_max_y"] <= -70.0) and bool(r["no_hotkey_escape"])
        vis_ok = m["exists"] and (m["mean_luma"] >= 0.16) and (m["dark_pixel_ratio"] < 0.25) and (m["rgb_std"] >= 0.06)
        r["pass"] = bool(r["entered_interior"]) and pos_ok and vis_ok and bool(r["exit_ok"])
        if not r["pass"]:
            g1_ok = False
    ext = g1["exterior_after_exit"]
    ext_m = analyze_png_fullres(Path(ext["image_path"]))
    ext.update(ext_m)
    ext["pass"] = (ext["player_y"] > 20.0) and ext_m["exists"] and (ext_m["mean_luma"] >= 0.16) and (ext_m["dark_pixel_ratio"] < 0.25) and (ext_m["rgb_std"] >= 0.06)
    if not ext["pass"]:
        g1_ok = False
    g1["pass"] = g1_ok

    # Compute exact 1920x1080 GPU burst flicker metrics for G3
    burst_dir = Path(report["burst_dir"])
    g3 = report["g3_flicker_and_zfight"]
    flick = analyze_burst_flicker(burst_dir, g3["bursts"], out_dir)
    g3.update(flick)
    g3["pass"] = (
        int(g3["coplanar_zfight_pairs"]) == 0
        and int(g3["binary_visibility_pops"]) == 0
        and float(g3["max_static_flicker_pixel_pct"]) < 0.15
        and float(g3["max_move_macro_flicker_pct"]) < 0.15
        and float(g3["max_move_frame_luma_pop"]) < 0.015
    )

    if not args.keep_bursts and burst_dir.exists():
        shutil.rmtree(burst_dir, ignore_errors=True)

    # Render perf curve PNG
    font_path = pick_font_path()
    csv_path = out_dir / "real_play_frame_times.csv"
    perf_png = out_dir / "real_play_perf_curve.png"
    if csv_path.exists():
        plot_real_play_perf(csv_path, report, perf_png, font_path)

    report["all_pass"] = bool(g1["pass"]) and bool(report["g2_camera_smoothness"]["pass"]) and bool(g3["pass"]) and bool(report["g4_real_play_perf"]["pass"])
    report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")

    g2 = report["g2_camera_smoothness"]
    g4 = report["g4_real_play_perf"]
    st = g4["steady_state"]
    print(
        f"[REAL_PLAY_GATE SUMMARY] baseline={args.baseline} | "
        f"G1={g1['pass']} G2={g2['pass']}(frozen={g2['frozen_cam_frames']},jerk={g2['camera_jerk_spikes']}) "
        f"G3={g3['pass']}(zfight={g3['coplanar_zfight_pairs']},pops={g3['binary_visibility_pops']},flicker={g3['max_flicker_pixel_pct']:.4f}%) "
        f"G4={g4['pass']}(avg={st['avg_fps']}fps,1%={st['low_1pct_fps']}fps,>33ms={g4['spikes_over_33ms']},dc={g4['draw_calls_avg']}) "
        f"| ALL={report['all_pass']}"
    )
    return 0 if report["all_pass"] else 1


if __name__ == "__main__":
    sys.exit(main())
