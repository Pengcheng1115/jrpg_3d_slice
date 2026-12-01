#!/usr/bin/env python3
"""Round 25 HD-2D Pixelated XC2 Deliverable Post-Processor & Board Composer.

Tasks performed:
1. Encode deliverables/round25/r25_hd2d_demo_35s.mp4 from scratch/r25_demo_frames/
   and compose 12-panel keyframe strip deliverables/round25/r25_demo_35s_keyframes.png,
   then clean scratch/r25_demo_frames/.
2. Finalize deliverables/round25/real_play_gate_r25.json (re-verify full-res PNGs,
   compute 1920x1080 G3 GPU burst flicker metrics from scratch/r25_gate_bursts/,
   plot deliverables/round25/r25_perf_curve.png, and clean burst scratch files).
3. Compose deliverables/round25/r25_vs_r24_vs_concept.png (3-row comparison:
   R25 Concept Target vs R24 Old Voxel vs R25 New HD-2D Pixelated XC2).
4. Compose project-root 第二十五轮HD2D验收展板.png with honest metrics from
   real_play_gate_r25.json and api_cost_ledger_r25.json.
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

R25 = ROOT / "deliverables" / "round25"
R24 = ROOT / "deliverables" / "round24"

FONT_CANDIDATES = [
    ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf",
    Path(r"C:\Windows\Fonts\msyh.ttc"),
    Path(r"C:\Windows\Fonts\simhei.ttf"),
]

BG_DARK = (22, 18, 15)
CARD_BG = (34, 28, 23)
STRIP_BG = (42, 31, 22, 255)
BORDER_GOLD = (204, 160, 96)
TEXT_MAIN = (247, 239, 222)
TEXT_SUB = (214, 198, 172)
BADGE_GREEN = (56, 146, 86)
BADGE_AMBER = (198, 136, 50)
BADGE_RED = (188, 72, 62)


def pick_font(size: int) -> ImageFont.FreeTypeFont:
    for fp in FONT_CANDIDATES:
        if fp.exists():
            return ImageFont.truetype(str(fp), size=size)
    return ImageFont.load_default()


def pick_font_path() -> str:
    for fp in FONT_CANDIDATES:
        if fp.exists():
            return str(fp)
    return ""


def fit_contain(path: Path, size: tuple[int, int], bg: tuple[int, int, int] = CARD_BG) -> Image.Image:
    if not path.exists():
        im = Image.new("RGB", size, (48, 38, 34))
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


def paste_external_labeled(
    canvas: Image.Image,
    img: Image.Image,
    xy: tuple[int, int],
    label: str,
    border_col: tuple[int, int, int] = BORDER_GOLD,
    font_size: int = 17,
    strip_h: int = 36,
) -> None:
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
        return {"exists": False, "mean_luma": 0.0, "dark_pixel_ratio": 1.0, "rgb_std": 0.0}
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


# ---------------------------------------------------------------------------
# 1. Encode 35s Demo Video + 12-Panel Keyframe Strip
# ---------------------------------------------------------------------------
def encode_demo_35s(keep_frames: bool = False) -> dict:
    frames_dir = ROOT / "scratch" / "r25_demo_frames"
    R25.mkdir(parents=True, exist_ok=True)
    mp4_path = R25 / "r25_hd2d_demo_35s.mp4"
    kf_path = R25 / "r25_demo_35s_keyframes.png"
    meta_path = R25 / "r25_demo_35s_meta.json"

    meta = json.loads(meta_path.read_text(encoding="utf-8")) if meta_path.exists() else {}
    jpgs = sorted(frames_dir.glob("frame_*.jpg")) if frames_dir.exists() else []
    info = {
        "frames": len(jpgs) if jpgs else int(meta.get("total_frames", 0)),
        "duration_sec": round(len(jpgs) / 30.0, 2) if jpgs else float(meta.get("duration_sec", 0.0)),
        "mp4_ok": mp4_path.exists(),
        "mp4_mb": round(mp4_path.stat().st_size / (1024 * 1024), 2) if mp4_path.exists() else 0.0,
        "keyframes_ok": kf_path.exists(),
    }
    if not jpgs:
        print(f"[R25 VIDEO] No frames in {frames_dir}; existing mp4_ok={info['mp4_ok']}")
        return info

    segs = meta.get("segments", [])
    chosen: list[tuple[int, str]] = []
    if segs:
        for seg in segs:
            sf, ef = int(seg.get("start_frame", 0)), int(seg.get("end_frame", len(jpgs) - 1))
            lbl = str(seg.get("label", "实录片段"))
            mid = min(len(jpgs) - 1, (sf + ef) // 2)
            chosen.append((mid, lbl))
    while len(chosen) < 12:
        idx = min(len(jpgs) - 1, int(round(len(chosen) * (len(jpgs) - 1) / 11.0)))
        chosen.append((idx, f"实录画面 #{len(chosen) + 1}"))
    chosen = chosen[:12]

    tw, th = 640, 360
    strip_h = 34
    pad, hdr = 14, 74
    W = tw * 4 + pad * 5
    H = hdr + (th + strip_h) * 3 + pad * 4
    sheet = Image.new("RGB", (W, H), BG_DARK)
    dr = ImageDraw.Draw(sheet)
    dr.text(
        (pad, 18),
        f"晨风镇第 25 轮 HD-2D · 35 秒真键游览实录关键帧（{len(jpgs)} 帧 / {len(jpgs)/30.0:.1f}s · 30fps · 1280x720）",
        fill=TEXT_MAIN,
        font=pick_font(25),
    )
    for k, (fi, lbl) in enumerate(chosen):
        col, row = k % 4, k // 4
        x = pad + col * (tw + pad)
        y = hdr + pad + row * (th + strip_h + pad)
        im = fit_contain(jpgs[fi], (tw, th), CARD_BG)
        paste_external_labeled(sheet, im, (x, y), f"#{k+1:02d} [{fi/30.0:.1f}s] {lbl}", font_size=16, strip_h=strip_h)
    sheet.save(kf_path, optimize=True)
    info["keyframes_ok"] = kf_path.exists()
    print(f"[R25 VIDEO] Saved 12-panel keyframes: {kf_path}")

    ffmpeg_exe = shutil.which("ffmpeg")
    if ffmpeg_exe:
        cmd = [
            ffmpeg_exe, "-y",
            "-framerate", "30",
            "-i", str(frames_dir / "frame_%05d.jpg"),
            "-c:v", "libx264", "-preset", "medium", "-crf", "20",
            "-pix_fmt", "yuv420p", "-movflags", "+faststart",
            str(mp4_path),
        ]
        res = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=360)
        if res.returncode == 0 and mp4_path.exists() and mp4_path.stat().st_size > 200_000:
            info["mp4_ok"] = True
            info["mp4_mb"] = round(mp4_path.stat().st_size / (1024 * 1024), 2)
            print(f"[R25 VIDEO] Encoded MP4 (ffmpeg): {mp4_path} ({info['mp4_mb']} MB)")
            if not keep_frames:
                shutil.rmtree(frames_dir, ignore_errors=True)
            return info

    import av
    with Image.open(jpgs[0]) as first_im:
        w, h = first_im.size
    with av.open(str(mp4_path), mode="w", options={"movflags": "faststart"}) as container:
        stream = container.add_stream("libx264", rate=30)
        stream.width = w
        stream.height = h
        stream.pix_fmt = "yuv420p"
        stream.options = {"crf": "20", "preset": "medium"}
        for jp in jpgs:
            with Image.open(jp) as im:
                rgb = im if im.mode == "RGB" else im.convert("RGB")
                frame = av.VideoFrame.from_image(rgb)
            for pkt in stream.encode(frame):
                container.mux(pkt)
        for pkt in stream.encode():
            container.mux(pkt)

    if mp4_path.exists() and mp4_path.stat().st_size > 200_000:
        info["mp4_ok"] = True
        info["mp4_mb"] = round(mp4_path.stat().st_size / (1024 * 1024), 2)
        print(f"[R25 VIDEO] Encoded MP4 (PyAV libx264): {mp4_path} ({info['mp4_mb']} MB)")
        if not keep_frames:
            shutil.rmtree(frames_dir, ignore_errors=True)
    return info


# ---------------------------------------------------------------------------
# 2. Finalize Real-Play Gate + Plot Perf Curve
# ---------------------------------------------------------------------------
def plot_r25_perf_curve(csv_path: Path, report: dict, out_png: Path) -> None:
    frames, ms_vals = [], []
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

    ax.plot(frames, arr, color="#4FD1C5", linewidth=0.9, alpha=0.88, label="单帧耗时 (ms)")
    if len(arr) >= 30:
        ma = np.convolve(arr, np.ones(30) / 30.0, mode="same")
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

    ax.set_xlabel("帧序号 (真实 play 模式 · 1080p 含 HUD · 无作弊预热)", fontproperties=fp, fontsize=12, color="#E2E8F0")
    ax.set_ylabel("帧耗时 Frame Time (ms)", fontproperties=fp, fontsize=12, color="#E2E8F0")
    ax.set_title(
        f"晨风镇 Round 25 HD-2D 诚实真玩性能曲线 [稳态 Avg {st.get('avg_fps', 0):.1f} | 1% Low {st.get('low_1pct_fps', 0):.1f} | 0.1% Low {st.get('low_01pct_fps', 0):.1f} FPS]",
        fontproperties=fp,
        fontsize=14,
        color="#FBD38D",
        pad=14,
    )

    stats_text = (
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


def finalize_real_play_gate(keep_bursts: bool = False) -> dict:
    report_path = R25 / "real_play_gate_r25.json"
    if not report_path.exists():
        print(f"[R25 GATE] Missing {report_path}")
        return {}
    report = json.loads(report_path.read_text(encoding="utf-8"))

    # Re-verify full-res G1 screenshots
    g1 = report.get("g1_interiors", {})
    g1_img_ok = True
    for k, img_p in (g1.get("images", {}) or {}).items():
        m = analyze_png_fullres(Path(img_p))
        g1.setdefault("image_metrics", {})[k] = m
        if not (m["exists"] and m["mean_luma"] >= 0.25 and m["dark_pixel_ratio"] < 0.20 and m["rgb_std"] >= 0.06):
            g1_img_ok = False
    g1["pass"] = bool(g1.get("pass", False)) and g1_img_ok

    # Compute 1920x1080 burst flicker for G3
    burst_dir = Path(report.get("burst_dir", str(ROOT / "scratch" / "r25_gate_bursts")))
    g3 = report.get("g3_flicker_and_zfight", {})
    if burst_dir.exists() and list(burst_dir.glob("*.rgb")):
        flick = rpg.analyze_burst_flicker(burst_dir, g3.get("bursts", []), R25)
        g3.update(flick)
        if not keep_bursts:
            shutil.rmtree(burst_dir, ignore_errors=True)
    g3["pass"] = (
        int(g3.get("binary_visibility_pops", 99)) == 0
        and 0.0 <= float(g3.get("max_static_flicker_pixel_pct", 99.0)) < 0.15
        and 0.0 <= float(g3.get("max_move_macro_flicker_pct", 99.0)) < 0.15
        and 0.0 <= float(g3.get("max_move_frame_luma_pop", 99.0)) < 0.015
    )

    csv_path = R25 / "real_play_frame_times_r25.csv"
    perf_png = R25 / "r25_perf_curve.png"
    if csv_path.exists():
        plot_r25_perf_curve(csv_path, report, perf_png)

    g2 = report.get("g2_camera_smoothness", {})
    g4 = report.get("g4_real_play_perf", {})
    fl = report.get("floating_audit", {})
    report["all_pass"] = bool(g1.get("pass")) and bool(g2.get("pass")) and bool(g3.get("pass")) and bool(g4.get("pass")) and bool(fl.get("pass", True))
    report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")

    st = g4.get("steady_state", {})
    print(
        f"[R25 GATE] G1={g1.get('pass')} G2={g2.get('pass')}(jerk={g2.get('camera_jerk_spikes')}) "
        f"G3={g3.get('pass')}(static={g3.get('max_static_flicker_pixel_pct')}%,move={g3.get('max_move_macro_flicker_pct')}%) "
        f"G4={g4.get('pass')}(steady={st.get('avg_fps')}/1%={st.get('low_1pct_fps')},full={g4.get('avg_fps')},dc={g4.get('draw_calls_avg')}) "
        f"FLOAT={fl.get('floating_count')}(max={fl.get('max_gap_m')}m) | ALL={report['all_pass']}"
    )
    return report


# ---------------------------------------------------------------------------
# 3. Compose R25 Concept vs R24 Old Voxel vs R25 New HD-2D Comparison
# ---------------------------------------------------------------------------
def _crop_hero_front(raw_path: Path, size: tuple[int, int]) -> Image.Image:
    if not raw_path.exists():
        return fit_contain(raw_path, size)
    with Image.open(raw_path) as im:
        rgb = im.convert("RGB")
        # Crop left third (Front orthographic view of Aren) for crisp 16:9 side-by-side comparison
        crop = rgb.crop((0, 0, max(1, rgb.width // 3), rgb.height))
        crop.thumbnail(size, Image.Resampling.LANCZOS)
        canvas = Image.new("RGB", size, (244, 240, 232))
        canvas.paste(crop, ((size[0] - crop.width) // 2, (size[1] - crop.height) // 2))
        return canvas


def compose_vs_board() -> Path:
    out = R25 / "r25_vs_r24_vs_concept.png"
    tw, th = 800, 450
    strip_h = 38
    pad, hdr = 18, 86
    W = tw * 3 + pad * 4
    H = hdr + (th + strip_h) * 3 + pad * 4

    board = Image.new("RGB", (W, H), BG_DARK)
    dr = ImageDraw.Draw(board)
    dr.rectangle([0, 0, W, hdr], fill=(32, 25, 20))
    dr.line([(0, hdr - 2), (W, hdr - 2)], fill=BORDER_GOLD, width=3)
    dr.text(
        (pad, 20),
        "晨风镇第二十五轮（HD-2D 像素化异度2风格）三方对照：R25 概念靶标  vs  R24 旧体素  vs  R25 新 HD-2D 实机",
        fill=TEXT_MAIN,
        font=pick_font(28),
    )

    rows = [
        [
            (fit_contain(R25 / "concepts" / "concept_r25_hd2d_xc2_market.png", (tw, th)), "城镇集市 · R25 概念靶标（异度2拱廊集市 + 金晖喷泉）", BORDER_GOLD),
            (fit_contain(R24 / "lookdev_compare" / "pair1_plaza_after.png", (tw, th)), "城镇集市 · R24 旧版体素（纯体素色块建筑群）", BADGE_AMBER),
            (fit_contain(R25 / "showcase" / "01_arcade_market_vista.png", (tw, th)), "城镇集市 · R25 新 HD-2D 实机（32px/m 像素纹理 + 拱廊商街）", BADGE_GREEN),
        ],
        [
            (fit_contain(R25 / "concepts" / "concept_r25_hd2d_tavern_interior.png", (tw, th)), "大酒馆内景 · R25 概念靶标（22x16m 双层挑高 + 环形二楼）", BORDER_GOLD),
            (fit_contain(R24 / "grand_tavern_showcase" / "02_grand_tavern_1f_hall_vista.png", (tw, th)), "大酒馆内景 · R24 旧版体素（13.6x13.0m 体素室内）", BADGE_AMBER),
            (fit_contain(R25 / "showcase" / "04_grand_tavern_1f_hall.png", (tw, th)), "大酒馆内景 · R25 新 HD-2D 实机（322m² 挑高大厅 + 巨幅采光窗）", BADGE_GREEN),
        ],
        [
            (_crop_hero_front(R25 / "concepts" / "raw_hero_aren_3view.png", (tw, th)), "角色质感 · R25 概念靶标（32-bit HD-2D 像素艾伦原画）", BORDER_GOLD),
            (fit_contain(R24 / "aren_showcase" / "aren_02m_plaza_closeup.png", (tw, th)), "角色质感 · R24 旧版体素（0.02m 立体体素小人）", BADGE_AMBER),
            (fit_contain(R25 / "showcase" / "07_hd2d_party_closeup.png", (tw, th)), "角色质感 · R25 新 HD-2D 实机（4向动态精灵 + 零模糊像素渲染）", BADGE_GREEN),
        ],
    ]

    for ri, row in enumerate(rows):
        for ci, (im, lbl, bcol) in enumerate(row):
            x = pad + ci * (tw + pad)
            y = hdr + pad + ri * (th + strip_h + pad)
            paste_external_labeled(board, im, (x, y), lbl, border_col=bcol, font_size=16, strip_h=strip_h)

    board.save(out, optimize=True)
    print(f"[R25 COMPARE] Saved {out}")
    return out


# ---------------------------------------------------------------------------
# 4. Root Acceptance Overview Board (第二十五轮HD2D验收展板.png)
# ---------------------------------------------------------------------------
def compose_root_board(video_info: dict, gate_rep: dict) -> Path:
    out = ROOT / "第二十五轮HD2D验收展板.png"
    W, H = 2880, 1940
    pad = 22
    hdr_h = 140
    ftr_h = 64
    cw = (W - pad * 4) // 3
    ch = (H - hdr_h - ftr_h - pad * 3) // 2

    board = Image.new("RGB", (W, H), BG_DARK)
    dr = ImageDraw.Draw(board)
    dr.rectangle([0, 0, W, hdr_h], fill=(34, 27, 22))
    dr.line([(0, hdr_h - 2), (W, hdr_h - 2)], fill=BORDER_GOLD, width=3)

    dr.text(
        (28, 16),
        "晨风镇物语 · 第二十五轮 HD-2D 验收展板（异度2拱廊商街 + 22x16m 双层挑高大酒馆 + 4向像素精灵队伍）",
        fill=TEXT_MAIN,
        font=pick_font(34),
    )

    vmeta_p = R25 / "r25_demo_35s_meta.json"
    vmeta = json.loads(vmeta_p.read_text(encoding="utf-8")) if vmeta_p.exists() else {}
    v_frames = vmeta.get("total_frames", video_info.get("frames", 0))
    v_sec = vmeta.get("duration_sec", video_info.get("duration_sec", 0.0))
    v_black = vmeta.get("black_frame_count", "?")

    ledger_p = R25 / "api_cost_ledger_r25.json"
    ledger = json.loads(ledger_p.read_text(encoding="utf-8")) if ledger_p.exists() else {}
    api_usd = ledger.get("summary", {}).get("total_estimated_cost_usd", ledger.get("total_cost_usd", "?"))

    g1 = gate_rep.get("g1_interiors", {})
    g2 = gate_rep.get("g2_camera_smoothness", {})
    g3 = gate_rep.get("g3_flicker_and_zfight", {})
    g4 = gate_rep.get("g4_real_play_perf", {})
    st = g4.get("steady_state", {})
    fl = gate_rep.get("floating_audit", {})

    line1 = (
        f"悬空审计: floating={fl.get('floating_count', '?')} max_gap={fl.get('max_gap_m', '?')}m | "
        f"35s游览录像: {v_frames}帧({v_sec}s, {video_info.get('mp4_mb', '?')}MB, 黑帧={v_black}) | "
        f"Vertex AI 成本: ${api_usd}"
    )
    line2 = (
        f"真玩门禁(1080p HUD ON): G1={g1.get('pass', '?')} | G2={g2.get('pass', '?')}(pi_off={g2.get('camera_physics_interp_off', '?')}, jerk={g2.get('camera_jerk_spikes', '?')}) | "
        f"G3={g3.get('pass', '?')}(static={g3.get('max_static_flicker_pixel_pct', '?')}%, move={g3.get('max_move_macro_flicker_pct', '?')}%) | "
        f"G4={g4.get('pass', '?')} 稳态 {st.get('avg_fps', '?')}/1% {st.get('low_1pct_fps', '?')}/0.1% {st.get('low_01pct_fps', '?')} FPS (dc={g4.get('draw_calls_avg', '?')}, >33ms={g4.get('post_f1_spikes_over_33ms', '?')})"
    )
    dr.text((28, 68), line1, fill=TEXT_SUB, font=pick_font(18))
    dr.text((28, 98), line2, fill=TEXT_SUB, font=pick_font(17))

    panels = [
        (R25 / "r25_vs_r24_vs_concept.png", "三方对照 · 概念靶标 vs R24 体素 vs R25 新 HD-2D 实机"),
        (R25 / "showcase" / "02_arcade_stalls_closeup.png", "南门拱廊商街 · 米娅面包坊 / 霍克铁匠铺 / HD-2D 艾伦三人组"),
        (R25 / "showcase" / "04_grand_tavern_1f_hall.png", "晨风大酒馆 1F · 22x16m 双层挑高大厅、吊灯与透光落地窗"),
        (R25 / "showcase" / "06_grand_tavern_2f_mezzanine.png", "晨风大酒馆 2F · 环形回廊俯瞰大厅与日落峡谷露台"),
        (R25 / "r25_demo_35s_keyframes.png", "35 秒真键游览实录关键帧（拱廊商街 -> 喷泉 -> 大酒馆 1F/2F）"),
        (R25 / "r25_perf_curve.png", "Round 25 诚实真玩性能曲线（1080p 含 HUD · 无作弊预热）"),
    ]
    strip_h = 36
    cell_img_h = ch - strip_h
    for i, (p, lbl) in enumerate(panels):
        col, row = i % 3, i // 3
        x = pad + col * (cw + pad)
        y = hdr_h + pad + row * (ch + pad)
        im = fit_contain(p, (cw, cell_img_h), CARD_BG)
        paste_external_labeled(board, im, (x, y), lbl, font_size=18, strip_h=strip_h)

    dr.rectangle([0, H - ftr_h, W, H], fill=(32, 25, 20))
    dr.line([(0, H - ftr_h), (W, H - ftr_h)], fill=BORDER_GOLD, width=2)
    dr.text(
        (28, H - ftr_h + 16),
        "启动器：启动第二十五轮HD2D晨风镇.bat（[1-5]地标跳转 [T]边缘景深 [E]商店/对话 [B]行囊） | 录像：deliverables/round25/r25_hd2d_demo_35s.mp4 | 门禁：deliverables/round25/real_play_gate_r25.json",
        fill=TEXT_SUB,
        font=pick_font(18),
    )
    board.save(out, optimize=True)
    print(f"[R25 BOARD] Saved ROOT board: {out}")
    return out


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--video-only", action="store_true")
    parser.add_argument("--gate-only", action="store_true")
    parser.add_argument("--keep-frames", action="store_true")
    parser.add_argument("--keep-bursts", action="store_true")
    args = parser.parse_args()

    run_all = not (args.video_only or args.gate_only)
    video_info = {}
    gate_rep = {}

    if run_all or args.video_only:
        video_info = encode_demo_35s(keep_frames=args.keep_frames)
    if run_all or args.gate_only:
        gate_rep = finalize_real_play_gate(keep_bursts=args.keep_bursts)
    if run_all:
        if not gate_rep:
            gp = R25 / "real_play_gate_r25.json"
            if gp.exists():
                gate_rep = json.loads(gp.read_text(encoding="utf-8"))
        compose_vs_board()
        compose_root_board(video_info, gate_rep)
    print("[COMPOSE_R25] DONE")
    return 0


if __name__ == "__main__":
    sys.exit(main())
