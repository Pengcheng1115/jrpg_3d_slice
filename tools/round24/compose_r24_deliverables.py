#!/usr/bin/env python3
"""Round 24 Deliverable Post-Processor, Video Encoder & Comparison Board Composer.

Tasks performed:
1. Encode deliverables/round24/r24_dynamics_demo_30s.mp4 from scratch/r24_dynamics_frames/
   and compose 12-panel keyframe strip deliverables/round24/r24_dynamics_30s_keyframes.png,
   then clean scratch/r24_dynamics_frames/.
2. Finalize Grand Tavern showcase metrics & compose:
   deliverables/round24/grand_tavern_showcase/r24_grand_tavern_vs_concept.png
3. Polish aren_02m_4expr_ingame.png (if _ingame_expr_*.png crops present) & compose:
   deliverables/round24/aren_showcase/r24_aren_3way_compare.png
4. Finalize Lookdev metrics & compose 3-pair exact Before/After board:
   deliverables/round24/lookdev_compare/r24_lookdev_3pairs_compare.png
5. Finalize deliverables/round24/real_play_gate/ (full-res G1 checks, G3 burst flicker,
   render real_play_perf_curve.png showing Steady-State & Full-Run Avg / 1% Low / 0.1% Low,
   and clean scratch/r24_gate_bursts/).
6. Compose project-root executive showcase board: 第二十四轮验收展板.png.
"""

from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "round21"))
import run_real_play_gate as rpg  # noqa: E402

R24 = ROOT / "deliverables" / "round24"

FONT_CANDIDATES = [
    ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf",
    Path(r"C:\Windows\Fonts\msyh.ttc"),
    Path(r"C:\Windows\Fonts\simhei.ttf"),
]

BG_DARK = (24, 20, 17)
CARD_BG = (36, 30, 25)
STRIP_BG = (42, 31, 22, 255)
BORDER_GOLD = (196, 154, 92)
TEXT_MAIN = (246, 238, 220)
TEXT_SUB = (210, 194, 168)
BADGE_GREEN = (56, 142, 82)
BADGE_AMBER = (196, 134, 48)


def pick_font(size: int) -> ImageFont.FreeTypeFont:
    for fp in FONT_CANDIDATES:
        if fp.exists():
            return ImageFont.truetype(str(fp), size=size)
    return ImageFont.load_default()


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
    font_size: int = 18,
    strip_h: int = 36,
) -> None:
    """Places title bar strictly OUTSIDE image bounds so UI/characters are NEVER covered."""
    x, y = xy
    w, h = img.size
    dr = ImageDraw.Draw(canvas, "RGBA")
    f = pick_font(font_size)
    dr.rectangle([x, y, x + w - 1, y + strip_h - 1], fill=STRIP_BG, outline=border_col + (255,), width=2)
    dr.text((x + 12, y + max(4, (strip_h - font_size) // 2 - 2)), label, fill=TEXT_MAIN + (255,), font=f)
    canvas.paste(img, (x, y + strip_h))
    dr.rectangle([x, y + strip_h, x + w - 1, y + strip_h + h - 1], outline=border_col + (255,), width=2)


def analyze_fullres_png(path: Path) -> dict:
    if not path.exists():
        return {"exists": False, "mean_luma": 0.0, "dark_ratio": 1.0, "rgb_std": 0.0}
    with Image.open(path) as im:
        arr = np.asarray(im.convert("RGB"), dtype=np.float32) / 255.0
    luma = 0.2126 * arr[:, :, 0] + 0.7152 * arr[:, :, 1] + 0.0722 * arr[:, :, 2]
    return {
        "exists": True,
        "width": int(arr.shape[1]),
        "height": int(arr.shape[0]),
        "mean_luma": round(float(luma.mean()), 4),
        "dark_ratio": round(float((luma < 0.04).mean()), 4),
        "rgb_std": round(float(arr.std()), 4),
    }


# ---------------------------------------------------------------------------
# 1. Encode 30s Dynamics Video + 12-Panel Keyframe Sheet
# ---------------------------------------------------------------------------
def encode_30s_dynamics_and_keyframes(keep_frames: bool = False) -> dict:
    frames_dir = ROOT / "scratch" / "r24_dynamics_frames"
    R24.mkdir(parents=True, exist_ok=True)
    mp4_path = R24 / "r24_dynamics_demo_30s.mp4"
    kf_path = R24 / "r24_dynamics_30s_keyframes.png"
    meta_path = R24 / "r24_dynamics_demo_30s_meta.json"

    meta = json.loads(meta_path.read_text(encoding="utf-8")) if meta_path.exists() else {}
    jpgs = sorted(frames_dir.glob("frame_*.jpg")) if frames_dir.exists() else []
    info = {
        "frames": len(jpgs) if jpgs else int(meta.get("total_frames", 0)),
        "duration_sec": round((len(jpgs) / 30.0), 2) if jpgs else float(meta.get("duration_sec", 0.0)),
        "mp4_ok": mp4_path.exists(),
        "mp4_mb": round(mp4_path.stat().st_size / (1024 * 1024), 2) if mp4_path.exists() else 0.0,
        "keyframes_ok": kf_path.exists(),
    }
    if not jpgs:
        print(f"[R24 VIDEO] No new frames in {frames_dir}; existing mp4_ok={info['mp4_ok']}")
        return info

    # Pick 12 keyframes: 3 per scene across the 4 scenes
    segs = meta.get("segments", [])
    chosen: list[tuple[int, str]] = []
    short_titles = [
        ("主广场 · 喷泉白鸽与飘扬晾衣绳", "主广场 · 风车炊烟与市集布棚", "主广场 · 树影摇曳与动态居民"),
        ("悬崖瀑布 · 高位奔涌水帘", "悬崖瀑布 · 中段飞沫水浪", "悬崖瀑布 · 底部滚滚雾气水花"),
        ("0m 河港 · 波光粼粼与金晖", "0m 河港 · 16叶水车与岸边白沫", "0m 河港 · 帆船轻晃与远山海鸥"),
        ("西麦田 · 金色麦浪阵风波纹", "西峡谷 · 七孔石桥与盘旋飞鸟", "西峡谷 · 移轴微缩全景收尾"),
    ]
    if len(segs) >= 4:
        for si, s in enumerate(segs[:4]):
            sf, ef = int(s["start_frame"]), int(s["end_frame"])
            span = max(1, ef - sf)
            titles = short_titles[si] if si < len(short_titles) else ("片段起点", "片段中段", "片段尾段")
            for k_frac, lbl in zip((0.15, 0.50, 0.85), titles):
                idx = min(len(jpgs) - 1, sf + int(round(span * k_frac)))
                chosen.append((idx, lbl))
    while len(chosen) < 12:
        idx = min(len(jpgs) - 1, int(round(len(chosen) * (len(jpgs) - 1) / 11.0)))
        chosen.append((idx, f"Keyframe #{len(chosen)+1}"))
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
        f"晨风镇第 24 轮 · 30 秒动态世界与移轴全景实录关键帧（{len(jpgs)} 帧 / {len(jpgs)/30.0:.1f}s · 30fps · 1280x720）",
        fill=TEXT_MAIN,
        font=pick_font(25),
    )
    for k, (fi, lbl) in enumerate(chosen):
        col, row = k % 4, k // 4
        x = pad + col * (tw + pad)
        y = hdr + pad + row * (th + strip_h + pad)
        im = fit_contain(jpgs[fi], (tw, th), CARD_BG)
        paste_external_labeled(sheet, im, (x, y), f"#{k+1:02d} [{fi/30.0:.1f}s] {lbl}", font_size=17, strip_h=strip_h)
    sheet.save(kf_path, optimize=True)
    info["keyframes_ok"] = kf_path.exists()
    print(f"[R24 VIDEO] Saved 12-panel keyframes: {kf_path}")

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
            print(f"[R24 VIDEO] Encoded MP4 (ffmpeg): {mp4_path} ({info['mp4_mb']} MB, {len(jpgs)} frames)")
            if not keep_frames:
                shutil.rmtree(frames_dir, ignore_errors=True)
            return info
        print(f"[R24 VIDEO] ffmpeg failed rc={res.returncode}: {res.stderr[-400:]}")

    try:
        import av
    except ImportError as exc:
        print(f"[R24 VIDEO] ERROR: neither ffmpeg CLI nor PyAV available ({exc})")
        return info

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
        print(f"[R24 VIDEO] Encoded MP4 (PyAV libx264): {mp4_path} ({info['mp4_mb']} MB, {len(jpgs)} frames)")
        if not keep_frames:
            shutil.rmtree(frames_dir, ignore_errors=True)
    else:
        print("[R24 VIDEO] ERROR: PyAV encoding produced invalid MP4")
    return info


# ---------------------------------------------------------------------------
# 2. Task 1 Grand Tavern Showcase Board & Metrics
# ---------------------------------------------------------------------------
def compose_grand_tavern_board() -> dict:
    gt_dir = R24 / "grand_tavern_showcase"
    gt_dir.mkdir(parents=True, exist_ok=True)
    shots = [
        ("01_grand_tavern_exterior_plaza.png", "实机外景 · 晨风大酒馆 13.6x13.0m 广场外廊与通透落地窗"),
        ("02_grand_tavern_1f_hall_vista.png", "实机 1F 玩家视角 #1 · 四长桌宴会大厅、吧台与直望峡谷大窗"),
        ("03_grand_tavern_1f_bar_hearth.png", "实机 1F 玩家视角 #2 · 玛尔塔吧台、壁炉炉火与东侧橡木梯"),
        ("04_grand_tavern_2f_gallery_canyon.png", "实机 2F 玩家视角 #3 · 客房区、下望 1F 楼梯井与峡谷全景窗"),
        ("05_grand_tavern_2f_canyon_balcony.png", "实机 2F 峡谷露台 · 自动推门俯瞰麦田梯田、峡谷水面与远山"),
        ("06_house04_preserved_2f.png", "实机复验 · 第 23 轮东侧民居（外梯与绕屋阳台）完好保留"),
    ]
    metrics = {}
    for fn, _lbl in shots:
        metrics[fn.replace(".png", "")] = analyze_fullres_png(gt_dir / fn)
    (gt_dir / "grand_tavern_metrics.json").write_text(
        json.dumps({"resolution": [1920, 1080], "shots": metrics}, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )

    tw, th = 720, 405
    strip_h = 36
    pad, hdr = 16, 76
    W = tw * 4 + pad * 5
    H = hdr + (th + strip_h) * 2 + pad * 3
    board = Image.new("RGB", (W, H), BG_DARK)
    dr = ImageDraw.Draw(board)
    dr.text(
        (pad, 20),
        "晨风镇第 24 轮 · 任务 1：大尺度晨风大酒馆（13.6x13.0m · 3.52m 层高 · 22 扇落地透光窗 · NW 峡谷露台）概念 vs 实机对比",
        fill=TEXT_MAIN,
        font=pick_font(27),
    )

    cells = [
        [
            (R24 / "grand_tavern_concepts" / "grand_tavern_1f_concept.png", "1F 概念图（Vertex AI 2K · 双层开敞大厅）"),
            (gt_dir / shots[0][0], f"{shots[0][1]}  [L={metrics['01_grand_tavern_exterior_plaza']['mean_luma']:.2f}]"),
            (gt_dir / shots[1][0], f"{shots[1][1]}  [L={metrics['02_grand_tavern_1f_hall_vista']['mean_luma']:.2f}]"),
            (gt_dir / shots[2][0], f"{shots[2][1]}  [L={metrics['03_grand_tavern_1f_bar_hearth']['mean_luma']:.2f}]"),
        ],
        [
            (R24 / "grand_tavern_concepts" / "grand_tavern_2f_concept.png", "2F 概念图（Vertex AI 2K · 客房走廊与峡谷露台）"),
            (gt_dir / shots[3][0], f"{shots[3][1]}  [L={metrics['04_grand_tavern_2f_gallery_canyon']['mean_luma']:.2f}]"),
            (gt_dir / shots[4][0], f"{shots[4][1]}  [L={metrics['05_grand_tavern_2f_canyon_balcony']['mean_luma']:.2f}]"),
            (gt_dir / shots[5][0], f"{shots[5][1]}  [L={metrics['06_house04_preserved_2f']['mean_luma']:.2f}]"),
        ],
    ]
    for ri, row in enumerate(cells):
        for ci, (p, lbl) in enumerate(row):
            x = pad + ci * (tw + pad)
            y = hdr + pad + ri * (th + strip_h + pad)
            paste_external_labeled(board, fit_contain(p, (tw, th)), (x, y), lbl, font_size=15, strip_h=strip_h)

    out = gt_dir / "r24_grand_tavern_vs_concept.png"
    board.save(out, optimize=True)
    print(f"[R24 SHEET] Saved {out}")
    return metrics


# ---------------------------------------------------------------------------
# 3. Task 3 0.02m Aren Showcase Board & 4-Expression Polish
# ---------------------------------------------------------------------------
def compose_aren_board() -> dict:
    aren_dir = R24 / "aren_showcase"
    aren_dir.mkdir(parents=True, exist_ok=True)

    # If raw in-game expression crops exist, rebuild aren_02m_4expr_ingame.png with external top labels
    expr_defs = [
        ("normal", "Normal · 明亮微笑双眸"),
        ("happy", "Happy · 开心眯眼 ^_^ 笑容"),
        ("surprised", "Surprised · 惊讶大眼 O 型嘴"),
        ("angry", "Angry · 锐利 V 眉认真神情"),
    ]
    raw_crops = [aren_dir / f"_ingame_expr_{k}.png" for k, _ in expr_defs]
    if all(p.exists() for p in raw_crops):
        cw, ch = 960, 504
        sh = 36
        canvas_4 = Image.new("RGB", (1920, 1080), BG_DARK)
        for i, ((k, lbl), rp) in enumerate(zip(expr_defs, raw_crops)):
            col, row = i % 2, i // 2
            x, y = col * 960, row * (ch + sh)
            paste_external_labeled(canvas_4, fit_contain(rp, (cw, ch)), (x, y), lbl, font_size=18, strip_h=sh)
        canvas_4.save(aren_dir / "aren_02m_4expr_ingame.png", optimize=True)
        for rp in raw_crops:
            rp.unlink(missing_ok=True)

    metrics = {}
    for fn in ["aren_02m_plaza_closeup.png", "aren_old_vs_new_ingame.png", "aren_02m_4expr_ingame.png"]:
        metrics[fn.replace(".png", "")] = analyze_fullres_png(aren_dir / fn)

    tw, th = 760, 428
    strip_h = 36
    pad, hdr = 16, 76
    W = tw * 3 + pad * 4
    H = hdr + (th + strip_h) * 2 + pad * 3
    board = Image.new("RGB", (W, H), BG_DARK)
    dr = ImageDraw.Draw(board)
    dr.text(
        (pad, 20),
        "晨风镇第 24 轮 · 任务 3：0.02m 精细体素艾伦（27,161 体素 · 4 表情 · 暖金边缘光 + 咖啡棕轮廓线）三方对比",
        fill=TEXT_MAIN,
        font=pick_font(27),
    )
    cells = [
        [
            (R24 / "aren_concepts" / "aren_3view_concept.png", "Vertex AI 三视图概念稿（目标发丝/眼睛/领巾/腰带设计）"),
            (aren_dir / "aren_old_vs_new_ingame.png", "实机同框对比：左 旧版 0.04m (3,563体素) vs 右 新版 0.02m (27,161体素)"),
            (aren_dir / "aren_02m_turntable.png", "Blender 5.2.1 四向转盘（正面 / 3/4 / 侧面 / 背面零穿模）"),
        ],
        [
            (aren_dir / "aren_02m_plaza_closeup.png", "Godot 暖阳主广场近景（Hero Rim 光晕 + 咖啡棕勾线实机效果）"),
            (aren_dir / "aren_02m_4expr_ingame.png", "Godot 实机光照 4 表情切换（[F1-F4] Normal / Happy / Surprised / Angry）"),
            (R24 / "aren_concepts" / "aren_4expressions_concept.png", "Vertex AI 四表情参考图（[F1-F4] 对应对照）"),
        ],
    ]
    for ri, row in enumerate(cells):
        for ci, (p, lbl) in enumerate(row):
            x = pad + ci * (tw + pad)
            y = hdr + pad + ri * (th + strip_h + pad)
            paste_external_labeled(board, fit_contain(p, (tw, th)), (x, y), lbl, font_size=16, strip_h=strip_h)

    out = aren_dir / "r24_aren_3way_compare.png"
    board.save(out, optimize=True)
    print(f"[R24 SHEET] Saved {out}")
    return metrics


# ---------------------------------------------------------------------------
# 4. Task 4 Lookdev 3-Pair Exact Same-Camera Before/After Board
# ---------------------------------------------------------------------------
def compose_lookdev_board() -> dict:
    look_dir = R24 / "lookdev_compare"
    look_dir.mkdir(parents=True, exist_ok=True)

    pairs = [
        ("pair1_plaza_before.png", "pair1_plaza_after.png", "场景 1（+24m 黄金主广场 · 同机位）：Before (R23 基线)", "After (R24 C2_03 暖金调色 + 移轴景深 + 微表面纹理)"),
        ("pair2_facade_before.png", "pair2_facade_after.png", "场景 2（广场红瓦木构屋顶近景 · 同机位）：Before (纯平体素色块)", "After (R24 陶瓦砖瓦层次 + 木纹法线凹凸 + 石基质感)"),
        ("pair3_harbor_canyon_before.png", "pair3_harbor_canyon_after.png", "场景 3（+12m/0m 河港峡谷俯瞰 · 同机位）：Before (R23 基线)", "After (R24 岸边白沫浪花 + 暖冷空气感 + 微缩移轴)"),
    ]
    metrics = {}
    for bfn, afn, _, _ in pairs:
        metrics[bfn.replace(".png", "")] = analyze_fullres_png(look_dir / bfn)
        metrics[afn.replace(".png", "")] = analyze_fullres_png(look_dir / afn)
    (look_dir / "lookdev_metrics.json").write_text(
        json.dumps({"resolution": [1920, 1080], "shots": metrics}, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )

    tw, th = 840, 472
    strip_h = 36
    pad, hdr = 16, 76
    W = tw * 2 + pad * 3
    H = hdr + (th + strip_h) * 3 + pad * 4
    board = Image.new("RGB", (W, H), BG_DARK)
    dr = ImageDraw.Draw(board)
    dr.text(
        (pad, 20),
        "晨风镇第 24 轮 · 任务 4：C2_03 质感微表面、移轴微缩景深与河港浪花 Lookdev 三组同机位 Before / After 对比",
        fill=TEXT_MAIN,
        font=pick_font(26),
    )
    for ri, (bfn, afn, blbl, albl) in enumerate(pairs):
        y = hdr + pad + ri * (th + strip_h + pad)
        mb = metrics[bfn.replace(".png", "")]
        ma = metrics[afn.replace(".png", "")]
        paste_external_labeled(
            board, fit_contain(look_dir / bfn, (tw, th)), (pad, y),
            f"{blbl}  [L={mb['mean_luma']:.2f}]", border_col=BADGE_AMBER, font_size=16, strip_h=strip_h,
        )
        paste_external_labeled(
            board, fit_contain(look_dir / afn, (tw, th)), (pad * 2 + tw, y),
            f"{albl}  [L={ma['mean_luma']:.2f}]", border_col=BADGE_GREEN, font_size=16, strip_h=strip_h,
        )

    out = look_dir / "r24_lookdev_3pairs_compare.png"
    board.save(out, optimize=True)
    print(f"[R24 SHEET] Saved {out}")
    return metrics


# ---------------------------------------------------------------------------
# 5. Finalize Real-Play Gate (G1 Full-Res + G3 Burst Flicker + Perf Curve)
# ---------------------------------------------------------------------------
def finalize_real_play_gate() -> dict:
    gate_dir = R24 / "real_play_gate"
    report_path = gate_dir / "real_play_gate_report.json"
    if not report_path.exists():
        print(f"[R24 GATE] Missing {report_path}")
        return {}
    report = json.loads(report_path.read_text(encoding="utf-8"))

    g1 = report["g1_interiors"]
    g1_ok = True
    for sb_r in g1.get("seamless_buildings", []):
        m1 = rpg.analyze_png_fullres(Path(sb_r["image_1f"]))
        m2 = rpg.analyze_png_fullres(Path(sb_r["image_2f"]))
        sb_r["luma_1f"], sb_r["dark_1f"], sb_r["std_1f"] = m1["mean_luma"], m1["dark_pixel_ratio"], m1["rgb_std"]
        sb_r["luma_2f"], sb_r["dark_2f"], sb_r["std_2f"] = m2["mean_luma"], m2["dark_pixel_ratio"], m2["rgb_std"]
        vis_ok = (
            m1["exists"] and m1["mean_luma"] >= 0.16 and m1["dark_pixel_ratio"] < 0.25 and m1["rgb_std"] >= 0.06
            and m2["exists"] and m2["mean_luma"] >= 0.16 and m2["dark_pixel_ratio"] < 0.25 and m2["rgb_std"] >= 0.06
        )
        sb_r["pass"] = bool(sb_r["pass"]) and vis_ok
        if not sb_r["pass"]:
            g1_ok = False

    for r in g1.get("rooms", []):
        m = rpg.analyze_png_fullres(Path(r["image_path"]))
        r.update(m)
        pos_ok = (-85.0 <= r["y_after_enter"] <= -70.0) and (-85.0 <= r["walk_min_y"] <= -70.0) and (-85.0 <= r["walk_max_y"] <= -70.0) and bool(r["no_hotkey_escape"])
        vis_ok = m["exists"] and (m["mean_luma"] >= 0.16) and (m["dark_pixel_ratio"] < 0.25) and (m["rgb_std"] >= 0.06)
        r["pass"] = bool(r["entered_interior"]) and pos_ok and vis_ok and bool(r["exit_ok"])
        if not r["pass"]:
            g1_ok = False

    if not bool(g1.get("locked_doors", {}).get("pass", False)):
        g1_ok = False

    ext = g1["exterior_after_exit"]
    ext_m = rpg.analyze_png_fullres(Path(ext["image_path"]))
    ext.update(ext_m)
    ext["pass"] = (ext["player_y"] > 20.0) and ext_m["exists"] and (ext_m["mean_luma"] >= 0.16) and (ext_m["dark_pixel_ratio"] < 0.25) and (ext_m["rgb_std"] >= 0.06)
    if not ext["pass"]:
        g1_ok = False
    g1["pass"] = g1_ok

    burst_dir = Path(report["burst_dir"])
    g3 = report["g3_flicker_and_zfight"]
    if burst_dir.exists() and list(burst_dir.glob("*.rgb")):
        flick = rpg.analyze_burst_flicker(burst_dir, g3["bursts"], gate_dir)
        g3.update(flick)
        shutil.rmtree(burst_dir, ignore_errors=True)
    g3["pass"] = (
        int(g3["coplanar_zfight_pairs"]) == 0
        and int(g3["binary_visibility_pops"]) == 0
        and 0.0 <= float(g3.get("max_static_flicker_pixel_pct", 99.0)) < 0.15
        and 0.0 <= float(g3.get("max_move_macro_flicker_pct", 99.0)) < 0.15
        and 0.0 <= float(g3.get("max_move_frame_luma_pop", 99.0)) < 0.015
    )

    csv_path = gate_dir / "real_play_frame_times.csv"
    perf_png = gate_dir / "real_play_perf_curve.png"
    if csv_path.exists():
        rpg.plot_real_play_perf(csv_path, report, perf_png, rpg.pick_font_path())
        with Image.open(perf_png) as cim:
            cimg = cim.convert("RGB")
        cdr = ImageDraw.Draw(cimg)
        g4_p = report["g4_real_play_perf"]
        st_p = g4_p["steady_state"]
        cdr.rectangle([0, 0, cimg.width, 66], fill=(21, 25, 34))
        cdr.text(
            (32, 6),
            "晨风镇 Round 24 诚实真玩性能曲线 [大酒馆+动态世界+0.02m艾伦+C2_03后处理 · 1080p无预热]",
            fill=(251, 211, 141),
            font=pick_font(19),
        )
        cdr.text(
            (32, 35),
            (
                f"稳态({st_p['frames']}f): Avg {st_p['avg_fps']:.1f} | 1% Low {st_p['low_1pct_fps']:.1f} | 0.1% Low {st_p['low_01pct_fps']:.1f} FPS"
                f"   ||   全程含冷启({g4_p['frames']}f): Avg {g4_p['avg_fps']:.1f} | 1% Low {g4_p['low_1pct_fps']:.1f} | 0.1% Low {g4_p['low_01pct_fps']:.1f} FPS"
            ),
            fill=(226, 232, 240),
            font=pick_font(16),
        )
        cimg.save(perf_png, optimize=True)

    report["gate_version"] = "r24_real_play_gate_v1"
    report["all_pass"] = bool(g1["pass"]) and bool(report["g2_camera_smoothness"]["pass"]) and bool(g3["pass"]) and bool(report["g4_real_play_perf"]["pass"])
    report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")

    g2 = report["g2_camera_smoothness"]
    g4 = report["g4_real_play_perf"]
    st = g4["steady_state"]
    print(
        f"[R24 REAL_PLAY_GATE] G1={g1['pass']} "
        f"G2={g2['pass']}(frozen={g2['frozen_cam_frames']},jerk={g2['camera_jerk_spikes']}) "
        f"G3={g3['pass']}(zfight={g3['coplanar_zfight_pairs']},pops={g3['binary_visibility_pops']},static_flick={g3.get('max_static_flicker_pixel_pct')}%,move_macro={g3.get('max_move_macro_flicker_pct')}%) "
        f"G4={g4['pass']}(steady_avg={st['avg_fps']}fps,steady_1%={st['low_1pct_fps']}fps,steady_0.1%={st['low_01pct_fps']}fps,full_avg={g4['avg_fps']}fps,post_f1_33ms={g4.get('post_f1_spikes_over_33ms')},dc={g4['draw_calls_avg']}) "
        f"| ALL={report['all_pass']}"
    )
    return report


# ---------------------------------------------------------------------------
# 6. Root Master Acceptance Board (第二十四轮验收展板.png)
# ---------------------------------------------------------------------------
def compose_root_master_board(video_info: dict, gate_rep: dict) -> Path:
    out = ROOT / "第二十四轮验收展板.png"
    W, H = 2880, 1940
    pad = 22
    hdr_h = 136
    ftr_h = 64
    cw = (W - pad * 4) // 3
    ch = (H - hdr_h - ftr_h - pad * 3) // 2

    board = Image.new("RGB", (W, H), BG_DARK)
    dr = ImageDraw.Draw(board)
    dr.rectangle([0, 0, W, hdr_h], fill=(34, 27, 22))
    dr.line([(0, hdr_h - 2), (W, hdr_h - 2)], fill=BORDER_GOLD, width=3)

    dr.text(
        (28, 16),
        "晨风镇物语 · 第二十四轮验收展板（西北峡谷大酒馆 + 动态世界合集 + 0.02m 精细艾伦 + C2_03 Lookdev 质变）",
        fill=TEXT_MAIN,
        font=pick_font(35),
    )

    meta_p = R24 / "r24_dynamics_demo_30s_meta.json"
    vmeta = json.loads(meta_p.read_text(encoding="utf-8")) if meta_p.exists() else {}
    v_frames = vmeta.get("total_frames", video_info.get("frames", 0))
    v_sec = vmeta.get("duration_sec", video_info.get("duration_sec", 0.0))
    v_black = vmeta.get("black_frame_count", "?")

    float_p = R24 / "floating_report.json"
    float_rep = json.loads(float_p.read_text(encoding="utf-8")) if float_p.exists() else {}
    f_cnt = float_rep.get("floating_count", "?")

    g4 = gate_rep.get("g4_real_play_perf", {})
    st = g4.get("steady_state", {})
    g3 = gate_rep.get("g3_flicker_and_zfight", {})
    g2 = gate_rep.get("g2_camera_smoothness", {})
    g3_pass_txt = str(g3.get("pass", False)).upper()
    subtitle = (
        f"零悬空审计: floating={f_cnt} | 30s动态录屏: {v_frames}帧({v_sec}s, {video_info.get('mp4_mb', '?')}MB, 黑帧={v_black}) | "
        f"G1={gate_rep.get('g1_interiors', {}).get('pass', '?')} G2={g2.get('pass', '?')}(jerk={g2.get('camera_jerk_spikes', '?')}) "
        f"G3={g3_pass_txt}(zf={g3.get('coplanar_zfight_pairs', '?')}, static={g3.get('max_static_flicker_pixel_pct', '?')}%, move_macro={g3.get('max_move_macro_flicker_pct', '?')}%) | "
        f"G4稳态 {st.get('avg_fps', '?')}/1% {st.get('low_1pct_fps', '?')}/0.1% {st.get('low_01pct_fps', '?')} FPS | "
        f"全程含冷启 {g4.get('avg_fps', '?')}/1% {g4.get('low_1pct_fps', '?')}/0.1% {g4.get('low_01pct_fps', '?')} (post_f1>33ms={g4.get('post_f1_spikes_over_33ms', '?')})"
    )
    dr.text((28, 78), subtitle, fill=TEXT_SUB, font=pick_font(17))

    panels = [
        (R24 / "grand_tavern_showcase" / "r24_grand_tavern_vs_concept.png", "任务 1 · 晨风大酒馆（13.6x13.0m · 22 透光落地窗 · 峡谷露台）概念 vs 实机"),
        (R24 / "r24_dynamics_30s_keyframes.png", "任务 2 · 动态世界 30 秒实录关键帧（瀑布柔雾/浪花/风麦/白鸽/炊烟/晾衣绳）"),
        (R24 / "aren_showcase" / "r24_aren_3way_compare.png", "任务 3 · 0.02m 精细艾伦（27,161 体素 · 4 表情 · Rim 光晕 + 0.0065m 柔化轮廓）"),
        (R24 / "lookdev_compare" / "r24_lookdev_3pairs_compare.png", "任务 4 · C2_03 暖金调色 · 移轴景深 · 砖瓦木纹微表面 Before / After"),
        (R24 / "grand_tavern_showcase" / "05_grand_tavern_2f_canyon_balcony.png", "亮点实机 · 2F 峡谷露台侧望麦田梯田、峡谷水面、飞鸟与落日远山"),
        (R24 / "real_play_gate" / "real_play_perf_curve.png", "Round 24 诚实真玩性能曲线（1080p 含 HUD · 无作弊预热 · 稳态 vs 全程）"),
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
        "启动器：启动第二十四轮晨风镇.bat（[T]移轴景深 [F1-F4]艾伦表情） | 30s 动态录像：deliverables/round24/r24_dynamics_demo_30s.mp4 | 门禁报告：deliverables/round24/real_play_gate/real_play_gate_report.json",
        fill=TEXT_SUB,
        font=pick_font(19),
    )
    board.save(out, optimize=True)
    print(f"[R24 BOARD] Saved ROOT master board: {out}")
    return out


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--video-only", action="store_true")
    parser.add_argument("--showcases-only", action="store_true")
    parser.add_argument("--gate-only", action="store_true")
    parser.add_argument("--keep-frames", action="store_true")
    args = parser.parse_args()

    run_all = not (args.video_only or args.showcases_only or args.gate_only)
    video_info = {}
    gate_rep = {}

    if run_all or args.video_only:
        video_info = encode_30s_dynamics_and_keyframes(keep_frames=args.keep_frames)
    if run_all or args.showcases_only:
        compose_grand_tavern_board()
        compose_aren_board()
        compose_lookdev_board()
    if run_all or args.gate_only:
        gate_rep = finalize_real_play_gate()
    if run_all:
        if not gate_rep:
            gp = R24 / "real_play_gate" / "real_play_gate_report.json"
            if gp.exists():
                gate_rep = json.loads(gp.read_text(encoding="utf-8"))
        compose_root_master_board(video_info, gate_rep)
    print("[COMPOSE_R24] DONE")
    return 0


if __name__ == "__main__":
    sys.exit(main())
