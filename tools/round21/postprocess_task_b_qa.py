#!/usr/bin/env python3
"""Post-process Task B QA deliverables:
1. Encode scratch/r21_human_2min_frames/frame_%04d.jpg -> deliverables/round21/task_b_qa/human_gameplay_2min.mp4 (H.264 30fps 1920x1080)
2. Build 8-panel annotated collage deliverables/round21/task_b_qa/human_2min_keyframes.png
3. Plot 60s RTX 3060 smoothness frame-time curve deliverables/round21/task_b_qa/frame_time_curve_60s.png
"""

from __future__ import annotations

import argparse
import csv
import json
import os
import shutil
import sys
from pathlib import Path

import av
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib import font_manager
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
QA_DIR = ROOT / "deliverables" / "round21" / "task_b_qa"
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


def encode_mp4_from_frames(frames_dir: Path, out_mp4: Path, fps: int = 30, expected_frames: int = 3600) -> dict:
    frame_paths = sorted(frames_dir.glob("frame_*.jpg"))
    if not frame_paths:
        raise FileNotFoundError(f"No frame_*.jpg found in {frames_dir}")
    print(f"[POSTPROCESS] Encoding {len(frame_paths)} frames @ {fps}fps -> {out_mp4}", flush=True)

    tmp_mp4 = out_mp4.with_suffix(".tmp.mp4")
    if tmp_mp4.exists():
        tmp_mp4.unlink()

    container = av.open(str(tmp_mp4), mode="w", format="mp4")
    stream = container.add_stream("libx264", rate=fps)
    stream.width = 1920
    stream.height = 1080
    stream.pix_fmt = "yuv420p"
    stream.options = {"crf": "19", "preset": "medium", "movflags": "+faststart"}

    for idx, fpath in enumerate(frame_paths):
        with Image.open(fpath) as im:
            rgb = im.convert("RGB")
            if rgb.size != (1920, 1080):
                rgb = rgb.resize((1920, 1080), Image.Resampling.LANCZOS)
            vf = av.VideoFrame.from_image(rgb)
            vf.pts = idx
            for packet in stream.encode(vf):
                container.mux(packet)

    for packet in stream.encode():
        container.mux(packet)
    container.close()

    if out_mp4.exists():
        out_mp4.unlink()
    tmp_mp4.replace(out_mp4)

    # Strict decode verification via PyAV
    with av.open(str(out_mp4), mode="r") as check_c:
        vstream = check_c.streams.video[0]
        dur_sec = float(check_c.duration / av.time_base) if check_c.duration else 0.0
        decoded_cnt = 0
        for _pkt in check_c.decode(video=0):
            decoded_cnt += 1
        info = {
            "codec": vstream.codec_context.name,
            "width": vstream.codec_context.width,
            "height": vstream.codec_context.height,
            "fps": float(vstream.average_rate) if vstream.average_rate else fps,
            "frames": decoded_cnt,
            "duration_sec": round(dur_sec, 3),
            "size_mb": round(out_mp4.stat().st_size / (1024 * 1024), 2),
        }
    print(f"[POSTPROCESS] Verified MP4: {info}", flush=True)
    if info["frames"] < int(expected_frames * 0.95) or info["duration_sec"] < 115.0:
        raise RuntimeError(f"MP4 verification failed: {info}")
    return info


def build_keyframe_collage(meta_path: Path, out_png: Path, font_path: str) -> None:
    meta = json.loads(meta_path.read_text(encoding="utf-8"))
    frames_dir = Path(meta["frames_dir"])
    all_kfs: list[dict] = meta.get("keyframes", [])
    if len(all_kfs) <= 8:
        chosen = all_kfs
    else:
        # Pick 8 evenly spread representative moments covering awning, eaves/corner, interior cutaway, Morris dialogue, stairs/bridge, harbor waterwheel, elevator 0m->+24m, and +46m summit windmill
        pick_indices = [0, 2, 3, 5, 7, 8, 9, len(all_kfs) - 1]
        used = set()
        chosen = []
        for pi in pick_indices:
            idx = min(max(0, pi), len(all_kfs) - 1)
            if idx not in used:
                used.add(idx)
                chosen.append(all_kfs[idx])
        for i, kf in enumerate(all_kfs):
            if len(chosen) >= 8:
                break
            if i not in used:
                used.add(i)
                chosen.append(kf)

    cols, rows = 2, 4
    tile_w, tile_h = 940, 529
    pad_x, pad_y = 20, 20
    header_h = 84
    canvas_w = cols * tile_w + (cols + 1) * pad_x
    canvas_h = header_h + rows * tile_h + (rows + 1) * pad_y

    canvas = Image.new("RGB", (canvas_w, canvas_h), (20, 24, 31))
    draw = ImageDraw.Draw(canvas)
    title_font = ImageFont.truetype(font_path, 34)
    sub_font = ImageFont.truetype(font_path, 22)
    badge_font = ImageFont.truetype(font_path, 20)

    dur = meta.get("duration_sec", 120.0)
    draw.text(
        (pad_x, 18),
        f"《晨风镇》Round 21 任务 B — 2分钟实机连续操作录像关键帧总览 (1920x1080 · {dur:.1f}s)",
        font=title_font,
        fill=(245, 232, 198),
    )

    for idx, kf in enumerate(chosen[:8]):
        r = idx // cols
        c = idx % cols
        x0 = pad_x + c * (tile_w + pad_x)
        y0 = header_h + pad_y + r * (tile_h + pad_y)
        fidx = int(kf.get("frame", 0))
        fpath = frames_dir / f"frame_{fidx:04d}.jpg"
        if not fpath.exists():
            continue
        with Image.open(fpath) as im:
            tile = im.convert("RGB").resize((tile_w, tile_h), Image.Resampling.LANCZOS)
        canvas.paste(tile, (x0, y0))

        # Subtle dark banner along top of tile for high-legibility Chinese & key caption
        overlay = Image.new("RGBA", (tile_w, 54), (14, 18, 26, 215))
        canvas.paste(overlay.convert("RGB"), (x0, y0))
        draw.rectangle([x0, y0, x0 + tile_w - 1, y0 + tile_h - 1], outline=(218, 178, 102), width=2)

        sec = float(kf.get("sec", fidx / 30.0))
        keys = str(kf.get("keys", "IDLE"))
        tier = str(kf.get("tier", ""))
        spd = float(kf.get("speed_mps", 0.0))
        desc = str(kf.get("desc", ""))
        caption = f"[{idx+1}/8] {sec:5.1f}s | {tier} | 按键:{keys} | {spd:.1f}m/s | {desc}"
        draw.text((x0 + 12, y0 + 12), caption, font=badge_font, fill=(248, 244, 232))

    canvas.save(out_png, optimize=True)
    print(f"[POSTPROCESS] Saved 8-panel keyframe collage -> {out_png}", flush=True)


def plot_smoothness_curve(csv_path: Path, profile_json: Path, out_png: Path, font_path: str) -> None:
    prof = json.loads(profile_json.read_text(encoding="utf-8"))
    frames = []
    ms_vals = []
    with csv_path.open("r", encoding="utf-8") as fh:
        reader = csv.DictReader(fh)
        for row in reader:
            frames.append(int(row["frame"]))
            ms_vals.append(float(row["frame_ms"]))

    arr = np.array(ms_vals, dtype=np.float64)
    fp = font_manager.FontProperties(fname=font_path)

    fig, ax = plt.subplots(figsize=(14, 6.2), dpi=150)
    fig.patch.set_facecolor("#151922")
    ax.set_facecolor("#1B212C")

    ax.plot(frames, arr, color="#4FD1C5", linewidth=0.9, alpha=0.85, label="单帧耗时 (ms)")
    if len(arr) >= 60:
        kernel = np.ones(60) / 60.0
        ma = np.convolve(arr, kernel, mode="same")
        ax.plot(frames, ma, color="#F6AD55", linewidth=1.8, label="60帧滑动均值 (ms)")

    ax.axhline(16.67, color="#68D391", linestyle="--", linewidth=1.2, label="60 FPS 基线 (16.67 ms)")
    ax.axhline(33.33, color="#FC8181", linestyle=":", linewidth=1.3, label="30 FPS 尖峰红线 (33.33 ms)")

    ax.set_ylim(0.0, max(36.0, float(arr.max()) * 1.25))
    ax.set_xlim(0, max(1, len(frames) - 1))
    ax.grid(True, color="#2D3748", alpha=0.65, linewidth=0.7)
    ax.tick_params(colors="#CBD5E0")
    for spine in ax.spines.values():
        spine.set_color("#4A5568")

    ax.set_xlabel("帧序号 (RTX 3060 Forward+ 1920x1080 连续漫游 60 秒)", fontproperties=fp, fontsize=12, color="#E2E8F0")
    ax.set_ylabel("帧耗时 Frame Time (ms)", fontproperties=fp, fontsize=12, color="#E2E8F0")
    ax.set_title(
        f"晨风镇 Round 21 全城实机流畅度压测曲线 (Avg {prof['avg_fps']:.1f} FPS | 1% Low {prof['low_1pct_fps']:.1f} FPS)",
        fontproperties=fp,
        fontsize=15,
        color="#FBD38D",
        pad=14,
    )

    stats_text = (
        f"总帧数: {prof['frames']}  |  时长: {prof['duration_sec']}s\n"
        f"均帧: {prof['avg_fps']:.1f} FPS ({prof['avg_frame_ms']:.2f} ms)\n"
        f"1% Low: {prof['low_1pct_fps']:.1f} FPS\n"
        f"P95: {prof['p95_frame_ms']:.2f} ms  |  P99: {prof['p99_frame_ms']:.2f} ms\n"
        f"Max: {prof['max_frame_ms']:.2f} ms  |  >33ms尖峰: {prof['spikes_over_33ms']}"
    )
    ax.text(
        0.02, 0.96, stats_text,
        transform=ax.transAxes,
        verticalalignment="top",
        fontproperties=fp,
        fontsize=10.5,
        color="#F7FAFC",
        bbox=dict(boxstyle="round,pad=0.45", facecolor="#10141C", edgecolor="#4FD1C5", alpha=0.88),
    )

    leg = ax.legend(loc="upper right", prop=fp, facecolor="#10141C", edgecolor="#4A5568")
    for txt in leg.get_texts():
        txt.set_color("#EDF2F7")

    fig.tight_layout()
    fig.savefig(out_png, facecolor=fig.get_facecolor())
    plt.close(fig)
    print(f"[POSTPROCESS] Saved 60s smoothness curve -> {out_png}", flush=True)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--keep-frames", action="store_true")
    parser.add_argument("--skip-curve", action="store_true")
    parser.add_argument("--skip-video", action="store_true")
    args = parser.parse_args()

    font_path = pick_font_path()
    QA_DIR.mkdir(parents=True, exist_ok=True)

    if not args.skip_curve:
        plot_smoothness_curve(
            QA_DIR / "smoothness_frame_times_60s.csv",
            QA_DIR / "smoothness_profile_60s.json",
            QA_DIR / "frame_time_curve_60s.png",
            font_path,
        )

    if not args.skip_video:
        meta_path = QA_DIR / "human_2min_meta.json"
        meta = json.loads(meta_path.read_text(encoding="utf-8"))
        frames_dir = Path(meta["frames_dir"])
        out_mp4 = QA_DIR / "human_gameplay_2min.mp4"
        mp4_info = encode_mp4_from_frames(frames_dir, out_mp4, int(meta.get("fps", 30)), int(meta.get("total_frames", 3600)))
        meta["mp4_verified"] = mp4_info
        meta_path.write_text(json.dumps(meta, ensure_ascii=False, indent=2), encoding="utf-8")
        build_keyframe_collage(meta_path, QA_DIR / "human_2min_keyframes.png", font_path)
        if not args.keep_frames and frames_dir.exists() and "scratch" in str(frames_dir):
            shutil.rmtree(frames_dir, ignore_errors=True)
            print(f"[POSTPROCESS] Cleaned temporary frames dir: {frames_dir}", flush=True)

    return 0


if __name__ == "__main__":
    sys.exit(main())
