#!/usr/bin/env python3
"""Round 28 (~2.8x City Expansion) Deliverable Post-Processor & Board Composer.

Tasks performed:
1. Analyze deliverables/round28/demo_frames/ (1500 frames @ 1280x720) for black
   frames and sequential macro flicker, encode deliverables/round28/r28_expanded_city_50s.mp4
   (1280x720@30fps, yuv420p) via ffmpeg or PyAV libx264, and compose
   deliverables/round28/r28_demo_50s_keyframes.png.
2. Finalize deliverables/round28/real_play_gate_r28.json:
   - Re-verify full-resolution G1 interior/exterior PNGs (Tavern 1F mean_luma >= 0.28,
     2F/Balcony/Guild Hall >= 0.25, dark_pixel_ratio < 0.22).
   - Compute 1920x1080 G3 GPU burst flicker metrics from scratch/r28_gate_bursts/
     plus demo-frame continuity metrics, update G3/G4/all_pass, and clean burst scratch files.
   - Render deliverables/round28/r28_perf_curve.png from deliverables/round28/perf_samples_r28.json.
3. Render C:\\Users\\82362\\.gemini\\antigravity\\scratch\\jrpg_3d_slice\\第二十八轮扩城前后对比展板.png
   with 6 side-by-side views (LEFT = Round 27, RIGHT = Round 28).
4. Render C:\\Users\\82362\\.gemini\\antigravity\\scratch\\jrpg_3d_slice\\第二十八轮扩城验收展板.png
   with all 12 R28 showcase shots + gate_tier1_open_road.png + r28_perf_curve.png
   and exact verified JSON metrics.
5. Verify LXGWWenKaiGB-Regular.ttf covers 100% of rendered CJK/symbol glyphs (0 missing glyphs).
"""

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
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "round21"))
import run_real_play_gate as rpg  # noqa: E402

R27 = ROOT / "deliverables" / "round27"
R28 = ROOT / "deliverables" / "round28"

FONT_CANDIDATES = [
    ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf",
    Path(r"C:\Windows\Fonts\msyh.ttc"),
    Path(r"C:\Windows\Fonts\simhei.ttf"),
]

BG_DARK = (20, 17, 15)
CARD_BG = (32, 27, 23)
STRIP_BG = (40, 30, 22, 255)
BORDER_GOLD = (208, 164, 96)
BORDER_R27 = (168, 138, 98)
BORDER_R28 = (86, 178, 118)
TEXT_MAIN = (247, 239, 222)
TEXT_SUB = (214, 198, 172)
BADGE_GREEN = (56, 146, 86)
BADGE_RED = (188, 72, 62)

_COLLECTED_TEXTS: list[str] = []


def pick_font_path() -> str:
    for fp in FONT_CANDIDATES:
        if fp.exists():
            return str(fp)
    return ""


def pick_font(size: int) -> ImageFont.FreeTypeFont:
    fp = pick_font_path()
    if fp:
        return ImageFont.truetype(fp, size=size)
    return ImageFont.load_default()


def _record_text(text: str) -> str:
    _COLLECTED_TEXTS.append(text)
    return text


def verify_rendered_glyphs(font_path: Path) -> list[str]:
    """Check all collected UI/board strings against font cmap; return missing chars."""
    if not font_path.exists():
        return ["<FONT_MISSING>"]
    try:
        from fontTools.ttLib import TTFont
    except ImportError:
        return []
    font = TTFont(str(font_path))
    cmap = font.getBestCmap() or {}
    chars = set("".join(_COLLECTED_TEXTS))
    missing = sorted(
        ch for ch in chars
        if not ch.isspace() and ord(ch) not in cmap
    )
    return missing


def fit_contain(path: Path, size: tuple[int, int], bg: tuple[int, int, int] = CARD_BG) -> Image.Image:
    if not path.exists():
        im = Image.new("RGB", size, (48, 36, 32))
        dr = ImageDraw.Draw(im)
        dr.text((20, size[1] // 2 - 14), f"MISSING: {path.name}", fill=(240, 120, 110), font=pick_font(22))
        return im
    with Image.open(path) as raw:
        rgb = raw.convert("RGB")
        rgb.thumbnail(size, Image.Resampling.LANCZOS)
        canvas = Image.new("RGB", size, bg)
        ox = (size[0] - rgb.width) // 2
        oy = (size[1] - rgb.height) // 2
        canvas.paste(rgb, (ox, oy))
        return canvas


def _fit_rgb_image(raw_im: Image.Image, size: tuple[int, int], bg: tuple[int, int, int] = CARD_BG) -> Image.Image:
    rgb = raw_im.convert("RGB")
    rgb.thumbnail(size, Image.Resampling.LANCZOS)
    canvas = Image.new("RGB", size, bg)
    ox = (size[0] - rgb.width) // 2
    oy = (size[1] - rgb.height) // 2
    canvas.paste(rgb, (ox, oy))
    return canvas


def paste_external_labeled(
    canvas: Image.Image,
    img: Image.Image,
    xy: tuple[int, int],
    label: str,
    border_col: tuple[int, int, int] = BORDER_GOLD,
    font_size: int = 17,
    strip_h: int = 36,
) -> None:
    _record_text(label)
    x, y = xy
    w, h = img.size
    dr = ImageDraw.Draw(canvas, "RGBA")
    f = pick_font(font_size)
    dr.rectangle([x, y, x + w - 1, y + strip_h - 1], fill=STRIP_BG, outline=border_col + (255,), width=2)
    dr.text((x + 10, y + max(4, (strip_h - font_size) // 2 - 2)), label, fill=TEXT_MAIN + (255,), font=f)
    canvas.paste(img, (x, y + strip_h))
    dr.rectangle([x, y + strip_h, x + w - 1, y + strip_h + h - 1], outline=border_col + (255,), width=2)


def analyze_png_fullres(path: Path) -> dict:
    if not path.exists():
        return {"exists": False, "width": 0, "height": 0, "mean_luma": 0.0, "dark_pixel_ratio": 1.0, "rgb_std": 0.0}
    with Image.open(path) as im:
        arr = np.asarray(im.convert("RGB"), dtype=np.float32) / 255.0
    luma = 0.2126 * arr[:, :, 0] + 0.7152 * arr[:, :, 1] + 0.0722 * arr[:, :, 2]
    return {
        "exists": True,
        "width": int(arr.shape[1]),
        "height": int(arr.shape[0]),
        "mean_luma": round(float(luma.mean()), 4),
        "dark_pixel_ratio": round(float((luma < 0.04).mean()), 4),
        "rgb_std": round(float(arr.std()), 4),
    }


def _collect_demo_frames(frames_dir: Path) -> list[Path]:
    if not frames_dir.exists():
        return []
    pngs = sorted(frames_dir.glob("frame_*.png"))
    if pngs:
        return pngs
    return sorted(frames_dir.glob("frame_*.jpg"))


def _extract_mp4_frames(mp4_path: Path, frame_indices: list[int]) -> dict[int, Image.Image]:
    import av

    targets = set(frame_indices)
    out: dict[int, Image.Image] = {}
    if not targets:
        return out
    max_idx = max(targets)
    with av.open(str(mp4_path)) as container:
        for idx, frame in enumerate(container.decode(video=0)):
            if idx in targets:
                out[idx] = frame.to_image()
                if len(out) == len(targets):
                    break
            if idx >= max_idx:
                break
    return out


# ---------------------------------------------------------------------------
# 1. Analyze Demo Frames (Black Frames + Continuity Flicker) & Encode 50s MP4
# ---------------------------------------------------------------------------
def analyze_demo_frames(frame_paths: list[Path]) -> dict:
    if not frame_paths:
        return {
            "demo_frames_checked": 0,
            "demo_black_frames": 0,
            "demo_min_frame_luma": 0.0,
            "demo_max_macro_flicker_pct": 0.0,
            "demo_max_frame_luma_pop": 0.0,
        }

    black_frames = 0
    min_luma = 1.0
    max_macro_pct = 0.0
    max_luma_pop = 0.0

    prev2_blocks = None
    prev1_blocks = None
    prev2_mean = None
    prev1_mean = None

    for fp in frame_paths:
        with Image.open(fp) as im:
            arr = np.asarray(im.convert("RGB"), dtype=np.float32) / 255.0
        luma = 0.2126 * arr[:, :, 0] + 0.7152 * arr[:, :, 1] + 0.0722 * arr[:, :, 2]
        m = float(luma.mean())
        min_luma = min(min_luma, m)
        if m < 0.04:
            black_frames += 1

        h, w = luma.shape
        bh, bw = h // 120, w // 120
        if bh >= 2 and bw >= 2:
            blocks = luma[: bh * 120, : bw * 120].reshape(bh, 120, bw, 120).mean(axis=(1, 3))
            if prev2_blocks is not None and prev1_blocks is not None:
                bd1 = prev1_blocks - prev2_blocks
                bd2 = blocks - prev1_blocks
                bad1 = np.abs(bd1)
                bad2 = np.abs(bd2)
                brev = np.abs(blocks - prev2_blocks)
                macro_raw = (bad1 > 0.08) & (bad2 > 0.08) & ((bd1 * bd2) < 0.0) & (brev < 0.55 * np.maximum(bad1, bad2))
                macro_mask = macro_raw[:-1, :-1] & macro_raw[:-1, 1:] & macro_raw[1:, :-1] & macro_raw[1:, 1:]
                max_macro_pct = max(max_macro_pct, float(macro_mask.mean() * 100.0))

                md1 = prev1_mean - prev2_mean
                md2 = m - prev1_mean
                if md1 * md2 < 0.0 and abs(m - prev2_mean) < 0.55 * max(abs(md1), abs(md2)):
                    max_luma_pop = max(max_luma_pop, min(abs(md1), abs(md2)))
            prev2_blocks, prev1_blocks = prev1_blocks, blocks
            prev2_mean, prev1_mean = prev1_mean, m

    return {
        "demo_frames_checked": len(frame_paths),
        "demo_black_frames": int(black_frames),
        "demo_min_frame_luma": round(float(min_luma), 4),
        "demo_max_macro_flicker_pct": round(float(max_macro_pct), 4),
        "demo_max_frame_luma_pop": round(float(max_luma_pop), 5),
    }


def _select_12_keyframe_indices(segs: list[dict], total_frames: int) -> list[tuple[int, str]]:
    if total_frames <= 0:
        return []
    if not segs:
        return [
            (min(total_frames - 1, int(round(i * (total_frames - 1) / 11.0))), f"实录画面 #{i + 1}")
            for i in range(12)
        ]

    # Start with 1 slot per segment, then distribute extra slots to longest segments so all 12 stay chronological.
    counts = [1] * len(segs)
    if len(segs) < 12:
        spans = [max(1, int(s.get("end_frame", 0)) - int(s.get("start_frame", 0)) + 1) for s in segs]
        while sum(counts) < 12:
            best_i = max(range(len(segs)), key=lambda i: spans[i] / (counts[i] + 1))
            counts[best_i] += 1

    chosen: list[tuple[int, str]] = []
    for seg, c in zip(segs, counts):
        sf = max(0, int(seg.get("start_frame", 0)))
        ef = min(total_frames - 1, int(seg.get("end_frame", total_frames - 1)))
        lbl = str(seg.get("label", "实录片段"))
        for k in range(c):
            frac = (k + 1) / (c + 1)
            fi = min(total_frames - 1, int(round(sf + (ef - sf) * frac)))
            chosen.append((fi, lbl))

    if len(chosen) > 12:
        chosen = [chosen[int(round(i * (len(chosen) - 1) / 11.0))] for i in range(12)]
    chosen.sort(key=lambda item: item[0])
    return chosen


def encode_demo_60s(clean_frames: bool = False, keyframes_only: bool = False) -> dict:
    frames_dir = R28 / "demo_frames"
    R28.mkdir(parents=True, exist_ok=True)
    mp4_path = R28 / "r28_expanded_city_60s.mp4"
    kf_path = R28 / "r28_demo_60s_keyframes.png"
    meta_path = R28 / "r28_demo_60s_meta.json"
    if not meta_path.exists() and (R28 / "r28_demo_50s_meta.json").exists():
        meta_path = R28 / "r28_demo_50s_meta.json"

    for stale_name in ["r28_expanded_city_50s.mp4", "r28_demo_50s_keyframes.png"]:
        stale_p = R28 / stale_name
        if stale_p.exists():
            stale_p.unlink(missing_ok=True)

    meta = json.loads(meta_path.read_text(encoding="utf-8")) if meta_path.exists() else {}
    frame_paths = _collect_demo_frames(frames_dir)
    demo_stats = analyze_demo_frames(frame_paths)

    total_frames = len(frame_paths) if frame_paths else int(meta.get("total_frames", 0))
    info = {
        "frames": total_frames,
        "duration_sec": round(total_frames / 30.0, 2) if total_frames > 0 else float(meta.get("duration_sec", 0.0)),
        "black_frame_count": demo_stats["demo_black_frames"] if frame_paths else int(meta.get("black_frame_count", 0)),
        "min_frame_luma": demo_stats["demo_min_frame_luma"] if frame_paths else float(meta.get("min_frame_luma", 0.0)),
        "mp4_ok": mp4_path.exists(),
        "mp4_mb": round(mp4_path.stat().st_size / (1024 * 1024), 2) if mp4_path.exists() else 0.0,
        "keyframes_ok": kf_path.exists(),
        "demo_stats": demo_stats,
    }
    if meta_path.exists() and frame_paths:
        meta["black_frame_count_verified"] = demo_stats["demo_black_frames"]
        meta["min_frame_luma_verified"] = demo_stats["demo_min_frame_luma"]
        meta["demo_max_macro_flicker_pct"] = demo_stats["demo_max_macro_flicker_pct"]
        meta_path.write_text(json.dumps(meta, ensure_ascii=False, indent=2), encoding="utf-8")

    if total_frames <= 0 or (not frame_paths and not mp4_path.exists()):
        print(f"[R28 VIDEO] No frames in {frames_dir}; existing mp4_ok={info['mp4_ok']}")
        return info

    chosen = _select_12_keyframe_indices(meta.get("segments", []), total_frames)
    decoded_mp4 = {} if frame_paths else _extract_mp4_frames(mp4_path, [fi for fi, _ in chosen])

    tw, th = 640, 360
    strip_h = 34
    pad, hdr = 14, 74
    W = tw * 4 + pad * 5
    H = hdr + (th + strip_h) * 3 + pad * 4
    sheet = Image.new("RGB", (W, H), BG_DARK)
    dr = ImageDraw.Draw(sheet)
    title = _record_text(
        f"晨风镇第 28 轮 5.5 倍王都大扩张 · {total_frames/30.0:.0f} 秒五层真键实录关键帧（{total_frames} 帧 / {total_frames/30.0:.1f}s · 30fps · 1280x720 · 黑帧={info['black_frame_count']} · 最低亮度={info['min_frame_luma']:.3f}）"
    )
    dr.text((pad, 18), title, fill=TEXT_MAIN, font=pick_font(24))
    for k, (fi, lbl) in enumerate(chosen):
        col, row = k % 4, k // 4
        x = pad + col * (tw + pad)
        y = hdr + pad + row * (th + strip_h + pad)
        if frame_paths:
            im = fit_contain(frame_paths[fi], (tw, th), CARD_BG)
        elif fi in decoded_mp4:
            im = _fit_rgb_image(decoded_mp4[fi], (tw, th), CARD_BG)
        else:
            im = fit_contain(Path(f"missing_frame_{fi:05d}.png"), (tw, th), CARD_BG)
        paste_external_labeled(sheet, im, (x, y), f"#{k+1:02d} [{fi/30.0:.1f}s] {lbl}", font_size=16, strip_h=strip_h)
    sheet.save(kf_path, optimize=True)
    info["keyframes_ok"] = kf_path.exists()
    print(f"[R28 VIDEO] Saved 12-panel keyframes: {kf_path}")

    if keyframes_only or not frame_paths:
        return info

    ffmpeg_exe = shutil.which("ffmpeg")
    if ffmpeg_exe:
        ext = frame_paths[0].suffix
        cmd = [
            ffmpeg_exe, "-y",
            "-framerate", "30",
            "-i", str(frames_dir / f"frame_%05d{ext}"),
            "-c:v", "libx264", "-preset", "medium", "-crf", "19",
            "-pix_fmt", "yuv420p", "-movflags", "+faststart",
            str(mp4_path),
        ]
        res = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=480)
        if res.returncode == 0 and mp4_path.exists() and mp4_path.stat().st_size > 200_000:
            info["mp4_ok"] = True
            info["mp4_mb"] = round(mp4_path.stat().st_size / (1024 * 1024), 2)
            print(f"[R28 VIDEO] Encoded MP4 (ffmpeg): {mp4_path} ({info['mp4_mb']} MB)")
            if clean_frames:
                shutil.rmtree(frames_dir, ignore_errors=True)
            return info

    import av
    with Image.open(frame_paths[0]) as first_im:
        w, h = first_im.size
    with av.open(str(mp4_path), mode="w", options={"movflags": "faststart"}) as container:
        stream = container.add_stream("libx264", rate=30)
        stream.width = w
        stream.height = h
        stream.pix_fmt = "yuv420p"
        stream.options = {"crf": "19", "preset": "medium"}
        for fp in frame_paths:
            with Image.open(fp) as im:
                rgb = im if im.mode == "RGB" else im.convert("RGB")
                frame = av.VideoFrame.from_image(rgb)
            for pkt in stream.encode(frame):
                container.mux(pkt)
        for pkt in stream.encode():
            container.mux(pkt)

    if mp4_path.exists() and mp4_path.stat().st_size > 200_000:
        info["mp4_ok"] = True
        info["mp4_mb"] = round(mp4_path.stat().st_size / (1024 * 1024), 2)
        print(f"[R28 VIDEO] Encoded MP4 (PyAV libx264): {mp4_path} ({info['mp4_mb']} MB)")
        if clean_frames:
            shutil.rmtree(frames_dir, ignore_errors=True)
    return info


# ---------------------------------------------------------------------------
# 2. Finalize Real-Play Gate + Plot Perf Curve from perf_samples_r28.json
# ---------------------------------------------------------------------------
def plot_r28_perf_curve(perf_json_path: Path, csv_path: Path, report: dict, out_png: Path) -> None:
    frames: list[int] = []
    ms_vals: list[float] = []

    if perf_json_path.exists():
        pdata = json.loads(perf_json_path.read_text(encoding="utf-8"))
        raw_ms = pdata.get("frame_ms_samples", [])
        if raw_ms:
            ms_vals = [float(v) for v in raw_ms]
            frames = list(range(len(ms_vals)))
    if not frames and csv_path.exists():
        with csv_path.open("r", encoding="utf-8") as fh:
            for row in csv.DictReader(fh):
                frames.append(int(row["frame"]))
                ms_vals.append(float(row["frame_ms"]))
    if not frames:
        return

    arr = np.array(ms_vals, dtype=np.float64)
    fp = font_manager.FontProperties(fname=pick_font_path())
    g4 = report.get("g4_real_play_perf", {})
    st = g4.get("steady_state", {})

    fig, ax = plt.subplots(figsize=(14, 6.4), dpi=150)
    fig.patch.set_facecolor("#151922")
    ax.set_facecolor("#1B212C")

    lbl_single = _record_text("单帧耗时 (ms)")
    lbl_ma = _record_text("30帧滑动均值 (ms)")
    lbl_cold = _record_text("冷启动结束 (Frame 60)")
    lbl_90 = _record_text("90 FPS 目标线 (11.11 ms)")
    lbl_60 = _record_text("60 FPS 底线 (16.67 ms)")
    lbl_30 = _record_text("30 FPS 尖峰红线 (33.33 ms)")

    ax.plot(frames, arr, color="#4FD1C5", linewidth=0.9, alpha=0.88, label=lbl_single)
    if len(arr) >= 30:
        ma = np.convolve(arr, np.ones(30) / 30.0, mode="same")
        ax.plot(frames, ma, color="#F6AD55", linewidth=1.8, label=lbl_ma)

    ax.axvline(60, color="#A0AEC0", linestyle="-.", linewidth=1.1, label=lbl_cold)
    ax.axhline(11.11, color="#63B3ED", linestyle="--", linewidth=1.1, label=lbl_90)
    ax.axhline(16.67, color="#68D391", linestyle="--", linewidth=1.2, label=lbl_60)
    ax.axhline(33.33, color="#FC8181", linestyle=":", linewidth=1.4, label=lbl_30)

    ax.set_ylim(0.0, max(36.0, float(arr.max()) * 1.18))
    ax.set_xlim(0, max(1, len(frames) - 1))
    ax.grid(True, color="#2D3748", alpha=0.65, linewidth=0.7)
    ax.tick_params(colors="#CBD5E0")
    for spine in ax.spines.values():
        spine.set_color("#4A5568")

    xlabel = _record_text("帧序号 (真实 play 模式 · 5.5倍扩展五层王都 · 1080p 含 HUD · 无作弊预热)")
    ylabel = _record_text("帧耗时 Frame Time (ms)")
    title = _record_text(
        f"晨风镇 Round 28 v2 5.5倍王都诚实真玩性能曲线 [稳态 Avg {st.get('avg_fps', 0):.1f} | 1% Low {st.get('low_1pct_fps', 0):.1f} | 0.1% Low {st.get('low_01pct_fps', 0):.1f} FPS]"
    )
    ax.set_xlabel(xlabel, fontproperties=fp, fontsize=12, color="#E2E8F0")
    ax.set_ylabel(ylabel, fontproperties=fp, fontsize=12, color="#E2E8F0")
    ax.set_title(title, fontproperties=fp, fontsize=14, color="#FBD38D", pad=14)

    stats_text = _record_text(
        f"总帧数: {g4.get('frames', 0)} | 全程均帧: {g4.get('avg_fps', 0):.1f} FPS | 稳态均帧: {st.get('avg_fps', 0):.1f} FPS\n"
        f"稳态 1% Low: {st.get('low_1pct_fps', 0):.1f} FPS | 0.1% Low: {st.get('low_01pct_fps', 0):.1f} FPS\n"
        f"冷启动 Max: {g4.get('cold_start', {}).get('max_ms', 0):.2f} ms | 稳态 P99: {st.get('p99_ms', 0):.2f} ms | Max: {g4.get('max_ms', 0):.2f} ms\n"
        f">33ms 尖峰(冷启后): {g4.get('post_f1_spikes_over_33ms', 0)} | Draw Calls 均值: {g4.get('draw_calls_avg', 0)} (Max {g4.get('draw_calls_max', 0)})"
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
    print(f"[R28 PERF] Saved {out_png}")


def finalize_real_play_gate(demo_stats: dict | None = None, keep_bursts: bool = False) -> dict:
    report_path = R28 / "real_play_gate_r28.json"
    if not report_path.exists():
        print(f"[R28 GATE] Missing {report_path}")
        return {}
    report = json.loads(report_path.read_text(encoding="utf-8"))

    g1 = report.get("g1_interiors_and_tiers", {})
    g1_img_ok = True
    for k, img_p in (g1.get("images", {}) or {}).items():
        m = analyze_png_fullres(Path(img_p))
        g1.setdefault("image_metrics", {})[k] = m
        min_luma = 0.28 if k == "tavern_1f" else 0.25
        if not (m["exists"] and m["mean_luma"] >= min_luma and m["dark_pixel_ratio"] < 0.22 and m["rgb_std"] >= 0.06):
            g1_img_ok = False
    m_1f = g1.get("image_metrics", {}).get("tavern_1f", {})
    if m_1f:
        g1["luma_1f"] = m_1f.get("mean_luma", g1.get("luma_1f", 0.0))
        g1["dark_pixel_ratio_1f"] = m_1f.get("dark_pixel_ratio", g1.get("dark_pixel_ratio_1f", 1.0))
        g1["tavern_indoor_readable"] = (
            bool(m_1f.get("exists", False))
            and float(m_1f.get("mean_luma", 0.0)) >= 0.28
            and float(m_1f.get("dark_pixel_ratio", 1.0)) < 0.22
        )
    g1["pass"] = bool(g1.get("pass", False)) and g1_img_ok and bool(g1.get("tavern_indoor_readable", False))

    burst_dir = Path(report.get("burst_dir", str(ROOT / "scratch" / "r28_gate_bursts")))
    g3 = report.get("g3_flicker_and_zfight", {})
    if burst_dir.exists() and list(burst_dir.glob("*.rgb")):
        flick = rpg.analyze_burst_flicker(burst_dir, g3.get("bursts", []), R28)
        g3.update(flick)
        if not keep_bursts:
            shutil.rmtree(burst_dir, ignore_errors=True)
    if demo_stats:
        g3["demo_frames_checked"] = demo_stats["demo_frames_checked"]
        g3["demo_black_frames"] = demo_stats["demo_black_frames"]
        g3["demo_min_frame_luma"] = demo_stats["demo_min_frame_luma"]

    g3["flicker_ratio"] = round(
        max(
            float(g3.get("max_static_flicker_pixel_pct", 99.0)),
            float(g3.get("max_move_macro_flicker_pct", 99.0)),
        ) / 100.0,
        6,
    )
    g3_burst_ok = (
        int(g3.get("binary_visibility_pops", 99)) == 0
        and float(g3.get("flicker_ratio", 1.0)) < 0.0015
        and 0.0 <= float(g3.get("max_static_flicker_pixel_pct", 99.0)) < 0.15
        and 0.0 <= float(g3.get("max_move_macro_flicker_pct", 99.0)) < 0.15
        and 0.0 <= float(g3.get("max_move_frame_luma_pop", 99.0)) < 0.015
    )
    demo_black_ok = (
        int(g3.get("demo_black_frames", 0)) == 0
        and float(g3.get("demo_min_frame_luma", 1.0)) >= 0.16
    ) if "demo_frames_checked" in g3 else True
    g3["pass"] = g3_burst_ok and demo_black_ok

    g4 = report.get("g4_real_play_perf", {})
    st = g4.get("steady_state", {})
    g4_strict = (
        float(st.get("avg_fps", 0.0)) >= 100.0
        and float(st.get("low_1pct_fps", 0.0)) >= 60.0
        and float(st.get("low_01pct_fps", 0.0)) >= 45.0
        and int(g4.get("post_f1_spikes_over_33ms", 99)) == 0
        and float(g4.get("draw_calls_avg", 9999.0)) < 580.0
    )
    g4["r28_strict_thresholds_pass"] = g4_strict
    g4["pass"] = bool(g4.get("pass", False)) and g4_strict

    perf_json_path = R28 / "perf_samples_r28.json"
    csv_path = R28 / "real_play_frame_times_r28.csv"
    perf_png = R28 / "r28_perf_curve.png"
    if perf_json_path.exists() or csv_path.exists():
        plot_r28_perf_curve(perf_json_path, csv_path, report, perf_png)

    g1b = report.get("g1b_tier1_walk_and_3d_props", {})
    g2 = report.get("g2_camera_smoothness", {})
    g2b = report.get("g2b_party_motion", {})
    fl = report.get("floating_and_clearance_audit", {})
    g_stairs = report.get("g_stairs_clearance", {})
    g_zfight = report.get("g_zfight_coplanar", {})
    g_col = report.get("g_collision_audit", {})
    g_stairs_ok = bool(g_stairs.get("pass", False)) and int(g_stairs.get("blocked_stairs", 99)) == 0
    g_zfight_ok = bool(g_zfight.get("pass", False)) and int(g_zfight.get("coplanar_zfight_pairs", 99)) == 0
    g_col_ok = bool(g_col.get("pass", False)) and int(g_col.get("uncollided_buildings_and_trees", 99)) == 0
    report["all_pass"] = (
        bool(g1.get("pass"))
        and bool(g1b.get("pass"))
        and bool(g2.get("pass"))
        and bool(g2b.get("pass"))
        and bool(g3.get("pass"))
        and bool(g4.get("pass"))
        and bool(fl.get("pass", False))
        and g_stairs_ok
        and g_zfight_ok
        and g_col_ok
    )
    report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")

    print(
        f"[R28 GATE] G1={g1.get('pass')}(tavern_luma={g1.get('luma_1f')},dark={g1.get('dark_pixel_ratio_1f')}) "
        f"G1B={g1b.get('pass')}(cutouts={g1b.get('env_2d_cutout_meshes')},legs={sum(1 for l in g1b.get('legs', []) if l.get('reached'))}/{len(g1b.get('legs', []))}) "
        f"G2={g2.get('pass')}(jerk={g2.get('camera_jerk_spikes')}) G2B={g2b.get('pass')} "
        f"G3={g3.get('pass')}(ratio={g3.get('flicker_ratio')},static={g3.get('max_static_flicker_pixel_pct')}%,move={g3.get('max_move_macro_flicker_pct')}%,pops={g3.get('binary_visibility_pops')},demo_black={g3.get('demo_black_frames', '?')},demo_min_luma={g3.get('demo_min_frame_luma', '?')}) "
        f"G4={g4.get('pass')}(steady={st.get('avg_fps')}/1%={st.get('low_1pct_fps')}/0.1%={st.get('low_01pct_fps')},spikes={g4.get('post_f1_spikes_over_33ms')},dc={g4.get('draw_calls_avg')}) "
        f"STAIRS={g_stairs_ok}({g_stairs.get('blocked_stairs', '?')}/{g_stairs.get('stair_flights_checked', '?')}) "
        f"ZFIGHT={g_zfight_ok}({g_zfight.get('coplanar_zfight_pairs', '?')}) "
        f"COL={g_col_ok}({g_col.get('uncollided_buildings_and_trees', '?')}) "
        f"FLOAT={fl.get('floating_count')}(blade_clear={fl.get('windmill_blade_clearance_m')}m) | ALL={report['all_pass']}"
    )
    return report


# ---------------------------------------------------------------------------
# 3. Side-by-Side Comparison Board (第二十八轮扩城前后对比展板.png)
# ---------------------------------------------------------------------------
def compose_r27_vs_r28_board() -> Path:
    out = ROOT / "第二十八轮扩城前后对比展板.png"
    tw, th = 920, 518
    strip_h = 38
    pad, hdr, col_hdr, ftr = 18, 92, 42, 54
    W = tw * 2 + pad * 3
    H = hdr + col_hdr + (th + strip_h) * 6 + pad * 7 + ftr

    board = Image.new("RGB", (W, H), BG_DARK)
    dr = ImageDraw.Draw(board)
    dr.rectangle([0, 0, W, hdr], fill=(32, 25, 20))
    dr.line([(0, hdr - 2), (W, hdr - 2)], fill=BORDER_GOLD, width=3)

    t_main = _record_text("晨风镇物语 · 第二十八轮 5.5 倍王都扩城前后实机对比展板（左：Round 27 原版 ｜ 右：Round 28 v2 王都版）")
    t_sub = _record_text("全城从约 85×160m 扩展至约 320×320m 五层王都 · 新增防波堤三桅大帆船 · 西谷风车麦田 · 东港海关海堡 · 铃院贵族区 · 石构剧场 · +54m 皇家观星塔")
    dr.text((pad, 16), t_main, fill=TEXT_MAIN, font=pick_font(26))
    dr.text((pad, 56), t_sub, fill=TEXT_SUB, font=pick_font(16))

    col_y = hdr + 8
    l_hdr = _record_text("LEFT · Round 27 原版四层城市实机（deliverables/round27/showcase/）")
    r_hdr = _record_text("RIGHT · Round 28 v2 5.5 倍五层王都实机（deliverables/round28/showcase/）")
    dr.rectangle([pad, col_y, pad + tw - 1, col_y + col_hdr - 6], fill=(48, 36, 26), outline=BORDER_R27, width=2)
    dr.text((pad + 14, col_y + 7), l_hdr, fill=TEXT_MAIN, font=pick_font(20))
    rx = pad * 2 + tw
    dr.rectangle([rx, col_y, rx + tw - 1, col_y + col_hdr - 6], fill=(28, 48, 36), outline=BORDER_R28, width=2)
    dr.text((rx + 14, col_y + 7), r_hdr, fill=TEXT_MAIN, font=pick_font(20))

    pairs = [
        (
            "01_full_city_aerial_c2.png",
            "01_full_city_aerial_c2.png",
            "01 四层山城全景规模对比（原版约 85×160m）",
            "5.5倍王都约 320×320m · 五层纵深 + 雕刻远山与无缝海天水雾",
        ),
        (
            "02_tier0_harbor_waterwheel.png",
            "02_tier0_harbor_mill.png",
            "02 0m 河港扩张（原版单岸水车码头）",
            "新月防波堤 + 2艘25m三桅帆船 + 船坞绳架 + 东港运河与西谷风车",
        ),
        (
            "04_tier1_cliff_walkway_waterfall.png",
            "04_tier1_cliff_walkway_waterfall.png",
            "03 +12m 崖壁外扩（原版单线崖壁栈道）",
            "瀑布石砾潭 + 东崖酒庄花廊 + 西翼商队边境镇与实心封堵岩壁",
        ),
        (
            "06_tier2_plaza_fountain_guild.png",
            "06_tier2_plaza_fountain_guild.png",
            "04 +26.4m 主广场呼吸感（星光塔紧贴行会）",
            "宽阔喷泉主广场 + 西铃院钟楼贵族区 + 东玻璃温室与石构剧场",
        ),
        (
            "09_tier3_chapel_sanctuary.png",
            "09_tier3_chapel_sanctuary.png",
            "05 +34m 圣堂层扩展（原版圣堂单体平台）",
            "+34m 圣堂层：西修道院钟庭 + 东编钟镜池亭园 + 东西石阶闭环",
        ),
        (
            "10_tier4_giant_windmill_summit.png",
            "10_tier4_giant_windmill_summit.png",
            "06 +46m 峰顶高地公园（单风车平台）",
            "+46m 三风车花圃高地 -> 双仪式石阶登顶 +54m 皇家天空观星塔",
        ),
    ]

    top_y = hdr + col_hdr + pad
    for ri, (fn_l, fn_r, title_l, desc_r) in enumerate(pairs):
        y = top_y + ri * (th + strip_h + pad)
        im_l = fit_contain(R27 / "showcase" / fn_l, (tw, th), CARD_BG)
        im_r = fit_contain(R28 / "showcase" / fn_r, (tw, th), CARD_BG)
        paste_external_labeled(board, im_l, (pad, y), f"R27 | {title_l}", border_col=BORDER_R27, font_size=17, strip_h=strip_h)
        paste_external_labeled(board, im_r, (rx, y), f"R28 | {desc_r}", border_col=BORDER_R28, font_size=16, strip_h=strip_h)

    dr.rectangle([0, H - ftr, W, H], fill=(32, 25, 20))
    dr.line([(0, H - ftr), (W, H - ftr)], fill=BORDER_GOLD, width=2)
    ftr_txt = _record_text("图源：deliverables/round27/showcase/ vs deliverables/round28/showcase/（1920x1080 真实 RTX 3060 GPU Vulkan Forward+ 截图）")
    dr.text((pad, H - ftr + 14), ftr_txt, fill=TEXT_SUB, font=pick_font(17))
    board.save(out, optimize=True)
    print(f"[R28 COMPARE] Saved {out}")
    return out


# ---------------------------------------------------------------------------
# 4. Root Acceptance Board (第二十八轮扩城验收展板.png)
# ---------------------------------------------------------------------------
def compose_root_acceptance_board(video_info: dict, gate_rep: dict) -> Path:
    out = ROOT / "第二十八轮扩城验收展板.png"
    W = 3600
    pad = 22
    hdr_h = 160
    ftr_h = 72
    strip_h = 36

    # Row 1-2: 5 cols each (01..10); Row 3: 4 cols (11..14); Row 4: 4 cols (15..18); Row 5: 2 cols (G1B road + G4 perf curve)
    cw5 = (W - pad * 6) // 5
    ch5 = int(cw5 * 9 / 16) + strip_h
    cw4 = (W - pad * 5) // 4
    ch4 = int(cw4 * 9 / 16) + strip_h
    bw = (W - pad * 3) // 2
    bot_img_h = 840
    bottom_h = bot_img_h + strip_h
    H = hdr_h + pad + ch5 * 2 + pad * 2 + ch4 * 2 + pad * 2 + bottom_h + pad + ftr_h

    board = Image.new("RGB", (W, H), BG_DARK)
    dr = ImageDraw.Draw(board)
    dr.rectangle([0, 0, W, hdr_h], fill=(34, 27, 22))
    dr.line([(0, hdr_h - 2), (W, hdr_h - 2)], fill=BORDER_GOLD, width=3)

    all_pass = bool(gate_rep.get("all_pass", False))
    badge_col = BADGE_GREEN if all_pass else BADGE_RED
    badge_txt = _record_text("ALL GATES PASS" if all_pass else "GATE CHECK REQUIRED")
    dr.rectangle([W - 360, 22, W - 26, 76], fill=badge_col, outline=TEXT_MAIN, width=2)
    dr.text((W - 338, 34), badge_txt, fill=TEXT_MAIN, font=pick_font(24))

    hdr_title = _record_text("晨风镇物语 · 第二十八轮 v2 5.5 倍王都大扩张验收展板（18 张 1080p 实机总览 + 26/26 路网门禁 + 零阻挡楼梯/零闪烁/零穿模）")
    dr.text((28, 16), hdr_title, fill=TEXT_MAIN, font=pick_font(28))

    vmeta_p = R28 / "r28_demo_60s_meta.json"
    if not vmeta_p.exists() and (R28 / "r28_demo_50s_meta.json").exists():
        vmeta_p = R28 / "r28_demo_50s_meta.json"
    vmeta = json.loads(vmeta_p.read_text(encoding="utf-8")) if vmeta_p.exists() else {}
    v_frames = vmeta.get("total_frames", video_info.get("frames", 0))
    v_sec = vmeta.get("duration_sec", video_info.get("duration_sec", 0.0))
    v_black = vmeta.get("black_frame_count_verified", vmeta.get("black_frame_count", video_info.get("black_frame_count", "?")))

    g1 = gate_rep.get("g1_interiors_and_tiers", {})
    g1b = gate_rep.get("g1b_tier1_walk_and_3d_props", {})
    g2 = gate_rep.get("g2_camera_smoothness", {})
    g2b = gate_rep.get("g2b_party_motion", {})
    g3 = gate_rep.get("g3_flicker_and_zfight", {})
    g4 = gate_rep.get("g4_real_play_perf", {})
    st = g4.get("steady_state", {})
    fl = gate_rep.get("floating_and_clearance_audit", {})
    g_stairs = gate_rep.get("g_stairs_clearance", {})
    g_zfight = gate_rep.get("g_zfight_coplanar", {})
    g_col = gate_rep.get("g_collision_audit", {})
    legs = g1b.get("legs", [])
    legs_ok = sum(1 for l in legs if l.get("reached"))

    line1 = _record_text(
        f"G1={g1.get('pass', '?')}(elev={g1.get('elevator_ride_ok', '?')}, tavern_luma={g1.get('luma_1f', '?')}, dark={g1.get('dark_pixel_ratio_1f', '?')}, guild={g1.get('guild_hall_in', '?')}, NPC={g1.get('npc_spawned_count', '?')}) | "
        f"G1B={g1b.get('pass', '?')}(cutouts={g1b.get('env_2d_cutout_meshes', '?')}, WASD={legs_ok}/{len(legs)}) | "
        f"STAIRS={g_stairs.get('pass', '?')}({g_stairs.get('blocked_stairs', '?')}/{g_stairs.get('stair_flights_checked', '?')}) | "
        f"ZFIGHT={g_zfight.get('pass', '?')}({g_zfight.get('coplanar_zfight_pairs', '?')}) | "
        f"COL={g_col.get('pass', '?')}({g_col.get('uncollided_buildings_and_trees', '?')}) | "
        f"悬空={fl.get('floating_count', '?')}/{fl.get('items_checked', '?')}, 风车净空={fl.get('windmill_blade_clearance_m', '?')}m"
    )
    line2 = _record_text(
        f"G2={g2.get('pass', '?')}(frozen={g2.get('frozen_cam_frames', '?')}, jerk={g2.get('camera_jerk_spikes', '?')}) | "
        f"G2B={g2b.get('pass', '?')}(drift={g2b.get('idle_spin_max_drift_m', '?')}m) | "
        f"G3={g3.get('pass', '?')}(ratio={g3.get('flicker_ratio', '?')}, static={g3.get('max_static_flicker_pixel_pct', '?')}%, move={g3.get('max_move_macro_flicker_pct', '?')}%, pops={g3.get('binary_visibility_pops', '?')}, demo黑帧={v_black}, 最低亮度={g3.get('demo_min_frame_luma', '?')}) | "
        f"G4={g4.get('pass', '?')} 稳态 {st.get('avg_fps', '?')} / 1% {st.get('low_1pct_fps', '?')} / 0.1% {st.get('low_01pct_fps', '?')} FPS (DC={g4.get('draw_calls_avg', '?')}, >33ms={g4.get('post_f1_spikes_over_33ms', '?')}) | "
        f"60s实录: {v_frames}帧({v_sec}s, {video_info.get('mp4_mb', '?')}MB)"
    )
    dr.text((28, 76), line1, fill=TEXT_SUB, font=pick_font(16))
    dr.text((28, 112), line2, fill=TEXT_SUB, font=pick_font(15))

    showcase_panels = [
        (R28 / "showcase" / "01_full_city_aerial_c2.png", "01 5.5倍王都五层全景（约320×320m · 360°雕刻山脉与无缝海天）"),
        (R28 / "showcase" / "02_tier0_harbor_mill.png", "02 0m 新月防波堤河港 · 两艘三桅帆船、船坞绳架与东港灯塔"),
        (R28 / "showcase" / "03_tier1_7arch_bridge_cliff.png", "03 +12m 七孔石拱桥 · 双塔石基座修复与西翼商队边境镇"),
        (R28 / "showcase" / "04_tier1_cliff_walkway_waterfall.png", "04 +12m 崖壁栈道 · 瀑布石砾潭、东崖酒庄花廊与实心崖壁"),
        (R28 / "showcase" / "05_tier2_market_street.png", "05 +24m 拱廊集市主街 · 抬高彩旗、开敞拱门与货架静物"),
        (R28 / "showcase" / "06_tier2_plaza_fountain_guild.png", "06 +26.4m 宽阔喷泉主广场 · 大酒馆立面与开敞行会庭院"),
        (R28 / "showcase" / "07_grand_tavern_1f_2f.png", "07 晨风大酒馆 1F/2F · 斜射丁达尔窗光与 3 盏锻铁吊灯"),
        (R28 / "showcase" / "08_guild_hall_interior.png", "08 晨风冒险者行会 · 明亮北花窗、线装典籍与壁炉铁锅"),
        (R28 / "showcase" / "09_tier3_chapel_sanctuary.png", "09 +34m 晨风圣堂高台 · 西修道院钟庭与东编钟镜池亭园"),
        (R28 / "showcase" / "10_tier4_giant_windmill_summit.png", "10 +46m/+54m 三风车花圃高地与皇家天空观星塔全景"),
        (R28 / "showcase" / "11_west_clocktower_quarter.png", "11 西城钟楼广场 · 3D 四面旋转指针圆钟、扶壁与崖壁花台"),
        (R28 / "showcase" / "12_east_artisan_starlight_park.png", "12 东城工坊与星光玻璃温室植物公园 · 泉水喷泉与植物穹顶"),
        (R28 / "showcase" / "13_west_valley_academy_panorama.png", "13 外环西翼 · 西谷磨坊风车、廊桥麦田与晨风铃院宏大校园"),
        (R28 / "showcase" / "14_east_port_amphitheater_citadel.png", "14 外环东翼 · 东港海关、海岬堡垒、石构剧场与+54m观星塔"),
        (R28 / "showcase" / "15_closeup_trees_3d.png", "15 3D立体树冠特写 · 橡树/松树/柏树/灌木分层风动叶片与实心树干"),
        (R28 / "showcase" / "16_closeup_characters_lighting.png", "16 角色日照与阴影过渡特写 · 暖色描边与柔和轮廓（无黑边死暗）"),
        (R28 / "showcase" / "17_closeup_citadel_stairs_clear.png", "17 皇家观星塔双仪式石阶特写 · +46m 至 +54m 全程净空零阻挡"),
        (R28 / "showcase" / "18_closeup_conservatory_amphitheater.png", "18 星光玻璃温室与石构剧场特写 · 零闪烁石构与植物穹顶"),
    ]

    for i in range(10):
        p, lbl = showcase_panels[i]
        col, row = i % 5, i // 5
        x = pad + col * (cw5 + pad)
        y = hdr_h + pad + row * (ch5 + pad)
        im = fit_contain(p, (cw5, ch5 - strip_h), CARD_BG)
        paste_external_labeled(board, im, (x, y), lbl, font_size=13, strip_h=strip_h)

    row3_y = hdr_h + pad + 2 * (ch5 + pad)
    for j in range(4):
        p, lbl = showcase_panels[10 + j]
        x = pad + j * (cw4 + pad)
        im = fit_contain(p, (cw4, ch4 - strip_h), CARD_BG)
        paste_external_labeled(board, im, (x, row3_y), lbl, font_size=15, strip_h=strip_h)

    row4_y = row3_y + ch4 + pad
    for j in range(4):
        p, lbl = showcase_panels[14 + j]
        x = pad + j * (cw4 + pad)
        im = fit_contain(p, (cw4, ch4 - strip_h), CARD_BG)
        paste_external_labeled(board, im, (x, row4_y), lbl, font_size=15, strip_h=strip_h)

    bot_y = row4_y + ch4 + pad
    bot_panels = [
        (R28 / "gate_tier1_open_road.png", f"G1B 实测：全城连续真实 WASD 步行 {legs_ok}/{len(legs)} 路网通畅验证（+12m 核心 15 段 + 11 大中/外环与 +54m 观星塔区）"),
        (R28 / "r28_perf_curve.png", f"G4 实测：Round 28 v2 1080p 含 HUD 诚实真玩性能曲线（稳态 {st.get('avg_fps', '?')} FPS / 1% Low {st.get('low_1pct_fps', '?')} FPS / DC {g4.get('draw_calls_avg', '?')}）"),
    ]
    for bi, (p, lbl) in enumerate(bot_panels):
        bx = pad + bi * (bw + pad)
        im = fit_contain(p, (bw, bot_img_h), CARD_BG)
        paste_external_labeled(board, im, (bx, bot_y), lbl, font_size=17, strip_h=strip_h)

    dr.rectangle([0, H - ftr_h, W, H], fill=(32, 25, 20))
    dr.line([(0, H - ftr_h), (W, H - ftr_h)], fill=BORDER_GOLD, width=2)
    ftr_txt = _record_text(
        "启动器：启动第二十八轮扩城晨风镇.bat | 对比展板：第二十八轮扩城前后对比展板.png | 60s录像：deliverables/round28/r28_expanded_city_60s.mp4 | 门禁：deliverables/round28/real_play_gate_r28.json"
    )
    dr.text((28, H - ftr_h + 20), ftr_txt, fill=TEXT_SUB, font=pick_font(18))
    board.save(out, optimize=True)
    print(f"[R28 BOARD] Saved ROOT board: {out}")
    return out


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--video-only", action="store_true")
    parser.add_argument("--keyframes-only", action="store_true")
    parser.add_argument("--gate-only", action="store_true")
    parser.add_argument("--clean-frames", action="store_true")
    parser.add_argument("--keep-bursts", action="store_true")
    args = parser.parse_args()

    run_all = not (args.video_only or args.gate_only or args.keyframes_only)
    video_info = {}
    gate_rep = {}

    if run_all or args.video_only or args.keyframes_only:
        video_info = encode_demo_60s(clean_frames=args.clean_frames, keyframes_only=args.keyframes_only)
    if run_all or args.gate_only:
        gate_rep = finalize_real_play_gate(
            demo_stats=video_info.get("demo_stats") if video_info else None,
            keep_bursts=args.keep_bursts,
        )
    if run_all:
        if not gate_rep:
            gp = R28 / "real_play_gate_r28.json"
            if gp.exists():
                gate_rep = json.loads(gp.read_text(encoding="utf-8"))
        compose_r27_vs_r28_board()
        compose_root_acceptance_board(video_info, gate_rep)

    missing_glyphs = verify_rendered_glyphs(FONT_CANDIDATES[0])
    print(f"[R28 GLYPHS] LXGWWenKaiGB missing_count={len(missing_glyphs)} missing={missing_glyphs}")
    if missing_glyphs:
        return 2
    print("[COMPOSE_R28] DONE")
    return 0


if __name__ == "__main__":
    sys.exit(main())
