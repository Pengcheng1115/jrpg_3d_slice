#!/usr/bin/env python3
"""Round 23 Deliverable Post-Processor & Comparison Board Composer.

Tasks performed:
1. Encode deliverables/round23/r23_seamless_walkthrough_90s.mp4 from scratch/r23_walkthrough_frames/
   and compose 12-panel labeled keyframe sheet deliverables/round23/r23_walkthrough_90s_keyframes.png.
2. Verify & compose entry/exit before-after sheet (deliverables/round23/entry_exit_compare/r23_entry_exit_before_after.png)
   and compute full-res luma/dark_ratio/rgb_std metrics in entry_exit_metrics.json.
3. Compose interior comparison sheets (with fit_contain + external top title bars so UI is NEVER covered):
   - deliverables/round23/interior_shots/r23_tavern_concept_vs_seamless.png
   - deliverables/round23/interior_shots/r23_two_buildings_6povs.png
4. Post-analyze deliverables/round23/real_play_gate/ (full-res G1 image checks, exact G3 1920x1080
   A->B->A burst flicker, render real_play_perf_curve.png, cleanup scratch/r23_gate_bursts/).
5. Compose project-root showcase board: 第二十三轮验收展板.png.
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

R22 = ROOT / "deliverables" / "round22"
R23 = ROOT / "deliverables" / "round23"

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
    font_size: int = 19,
    strip_h: int = 36,
) -> None:
    """Always places title bar strictly OUTSIDE image bounds so UI is NEVER covered."""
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
# 1. Encode 90s Video + 12-Panel Keyframe Strip
# ---------------------------------------------------------------------------
def encode_90s_video_and_keyframes(keep_frames: bool = False) -> dict:
    frames_dir = ROOT / "scratch" / "r23_walkthrough_frames"
    R23.mkdir(parents=True, exist_ok=True)
    mp4_path = R23 / "r23_seamless_walkthrough_90s.mp4"
    kf_path = R23 / "r23_walkthrough_90s_keyframes.png"
    meta_path = R23 / "r23_walkthrough_90s_meta.json"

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
        print(f"[R23 VIDEO] No new frames in {frames_dir}; existing mp4_ok={info['mp4_ok']}")
        return info

    # Pick 12 representative keyframes covering all 10 segments
    segs = meta.get("segments", [])
    chosen: list[tuple[int, str]] = []
    if len(segs) >= 10:
        for s in segs:
            sf, ef = int(s["start_frame"]), int(s["end_frame"])
            lbl = str(s.get("label", s.get("id", "")))
            if s.get("id") == "03_tavern_1f_tour_and_marta":
                chosen.append((min(len(jpgs) - 1, sf + int((ef - sf) * 0.25)), "酒馆1F大堂环游"))
                chosen.append((min(len(jpgs) - 1, sf + int((ef - sf) * 0.62)), "玛塔对话与同伴跟随"))
            elif s.get("id") == "05_tavern_2f_and_balcony":
                chosen.append((min(len(jpgs) - 1, sf + int((ef - sf) * 0.25)), "酒馆2F客房走廊"))
                chosen.append((min(len(jpgs) - 1, sf + int((ef - sf) * 0.78)), "2F前阳台俯瞰+24m广场"))
            else:
                mid = min(len(jpgs) - 1, sf + int((ef - sf) * 0.55))
                chosen.append((mid, lbl))
    while len(chosen) < 12:
        idx = min(len(jpgs) - 1, int(round(len(chosen) * (len(jpgs) - 1) / 11.0)))
        chosen.append((idx, f"Keyframe #{len(chosen)+1}"))
    chosen = chosen[:12]

    tw, th = 640, 360
    strip_h = 34
    pad, hdr = 14, 72
    W = tw * 4 + pad * 5
    H = hdr + (th + strip_h) * 3 + pad * 4
    sheet = Image.new("RGB", (W, H), BG_DARK)
    dr = ImageDraw.Draw(sheet)
    dr.text(
        (pad, 18),
        f"晨风镇第 23 轮 · 90s 一镜到底真按键全程录像关键帧（{len(jpgs)} 帧 / {len(jpgs)/30.0:.1f}s · 30fps · 1280x720 · 右下实时键位HUD）",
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
    print(f"[R23 VIDEO] Saved 12-panel keyframes: {kf_path}")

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
            print(f"[R23 VIDEO] Encoded MP4 (ffmpeg): {mp4_path} ({info['mp4_mb']} MB, {len(jpgs)} frames)")
            if not keep_frames:
                shutil.rmtree(frames_dir, ignore_errors=True)
        else:
            print(f"[R23 VIDEO] ffmpeg failed rc={res.returncode}: {res.stderr[-400:]}")
        return info

    try:
        import av  # PyAV bundles FFmpeg libx264
    except ImportError as exc:
        print(f"[R23 VIDEO] ERROR: neither ffmpeg CLI nor PyAV available ({exc})")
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
        print(f"[R23 VIDEO] Encoded MP4 (PyAV libx264): {mp4_path} ({info['mp4_mb']} MB, {len(jpgs)} frames)")
        if not keep_frames:
            shutil.rmtree(frames_dir, ignore_errors=True)
    else:
        print("[R23 VIDEO] ERROR: PyAV encoding produced invalid MP4")
    return info


# ---------------------------------------------------------------------------
# 2. Entry/Exit Metrics & Side-by-Side Before-After Comparison Sheet
# ---------------------------------------------------------------------------
def compose_entry_exit_sheet() -> dict:
    ee_dir = R23 / "entry_exit_compare"
    ee_dir.mkdir(parents=True, exist_ok=True)
    metrics_p = ee_dir / "entry_exit_metrics.json"

    shots_meta = [
        ("01_tavern_1f_before_enter.png", "01 · 酒馆 1F 门外准备进入（外景视角）"),
        ("02_tavern_1f_after_enter.png", "02 · 酒馆 1F 自动门进入后（0.50s 过渡至室内机位）"),
        ("03_tavern_2f_inside.png", "03 · 酒馆 2F 客房内准备登阳台"),
        ("04_tavern_2f_balcony_outside.png", "04 · 酒馆 2F 前阳台室外（恢复室外视角俯瞰广场）"),
        ("05_tavern_1f_before_exit.png", "05 · 酒馆 1F 门内准备离开"),
        ("06_tavern_1f_after_exit.png", "06 · 酒馆 1F 走出大门回到 +24m 广场"),
        ("07_house04_2f_balcony_before_enter.png", "07 · 东侧民居 2F 阳台门外（外梯登顶绕屋到达）"),
        ("08_house04_2f_after_enter.png", "08 · 东侧民居 2F 自动门进入卧室后"),
        ("09_house04_1f_before_exit.png", "09 · 东侧民居 1F 客厅门内准备离开"),
        ("10_house04_1f_after_exit.png", "10 · 东侧民居 1F 走出正门回到 +24m 广场"),
        ("11_locked_door_prompt.png", "11 · 锁门建筑近景（木门闩 + 黄铜挂锁 + 挂牌 + 「门锁着」）"),
    ]

    fullres_metrics = {}
    for fn, _lbl in shots_meta:
        fullres_metrics[fn.replace(".png", "")] = analyze_fullres_png(ee_dir / fn)
    pov_dir = R23 / "interior_shots"
    for pfn in [
        "tavern_pov_01_1f_hall.png", "tavern_pov_02_1f_bar_stair.png", "tavern_pov_03_2f_guestroom_window.png",
        "house04_pov_01_2f_entry_bedroom.png", "house04_pov_02_2f_window_stair.png", "house04_pov_03_1f_living_door.png",
    ]:
        fullres_metrics[pfn.replace(".png", "")] = analyze_fullres_png(pov_dir / pfn)

    metrics_p.write_text(
        json.dumps({"resolution": [1920, 1080], "shots": fullres_metrics}, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )

    tw, th = 720, 405
    strip_h = 34
    pad, hdr, col_gap = 14, 72, 26
    # 2 macro-columns x 3 rows -> 5 before/after pairs + 11 locked door (12th cell shows 11_locked_door + metrics)
    W = (tw * 2 + pad) * 2 + col_gap + pad * 2
    H = hdr + (th + strip_h) * 3 + pad * 4
    board = Image.new("RGB", (W, H), BG_DARK)
    dr = ImageDraw.Draw(board)
    dr.text(
        (pad, 18),
        "晨风镇第 23 轮 · 两栋无缝室内进出前后对比 & 锁门特写（1920x1080 实机 · 标题外置零遮挡 UI）",
        fill=TEXT_MAIN,
        font=pick_font(26),
    )

    pairs = [
        (shots_meta[0], shots_meta[1], BADGE_AMBER, BADGE_GREEN),
        (shots_meta[2], shots_meta[3], BADGE_AMBER, BADGE_GREEN),
        (shots_meta[4], shots_meta[5], BADGE_AMBER, BADGE_GREEN),
        (shots_meta[6], shots_meta[7], BADGE_AMBER, BADGE_GREEN),
        (shots_meta[8], shots_meta[9], BADGE_AMBER, BADGE_GREEN),
    ]
    for i, (left_s, right_s, c_l, c_r) in enumerate(pairs):
        mc, row = i // 3, i % 3
        x0 = pad + mc * (tw * 2 + pad + col_gap)
        y0 = hdr + pad + row * (th + strip_h + pad)
        ml = fullres_metrics[left_s[0].replace(".png", "")]
        mr = fullres_metrics[right_s[0].replace(".png", "")]
        paste_external_labeled(
            board, fit_contain(ee_dir / left_s[0], (tw, th)), (x0, y0),
            f"{left_s[1]}  [L={ml['mean_luma']:.2f}]", border_col=c_l, font_size=16, strip_h=strip_h,
        )
        paste_external_labeled(
            board, fit_contain(ee_dir / right_s[0], (tw, th)), (x0 + tw + pad, y0),
            f"{right_s[1]}  [L={mr['mean_luma']:.2f}]", border_col=c_r, font_size=16, strip_h=strip_h,
        )

    # 6th pair slot (bottom right): 11_locked_door_prompt + Metrics Summary Card
    mc, row = 1, 2
    x0 = pad + mc * (tw * 2 + pad + col_gap)
    y0 = hdr + pad + row * (th + strip_h + pad)
    m11 = fullres_metrics["11_locked_door_prompt"]
    paste_external_labeled(
        board, fit_contain(ee_dir / "11_locked_door_prompt.png", (tw, th)), (x0, y0),
        f"{shots_meta[10][1]}  [L={m11['mean_luma']:.2f}]", border_col=BORDER_GOLD, font_size=16, strip_h=strip_h,
    )

    summary_card = Image.new("RGB", (tw, th), CARD_BG)
    sdr = ImageDraw.Draw(summary_card)
    sdr.text((22, 18), "11 张进出/锁门与 6 张室内玩家视角像素亮度实测：", fill=(248, 218, 146), font=pick_font(20))
    yy = 56
    for k_name, mv in fullres_metrics.items():
        if yy > th - 26:
            break
        short_k = k_name[:30]
        line = f"{short_k:<30} luma={mv['mean_luma']:.3f}  dark={mv['dark_ratio']:.3f}  std={mv['rgb_std']:.3f}"
        col = (130, 224, 152) if (mv["exists"] and mv["mean_luma"] >= 0.16 and mv["dark_ratio"] < 0.25) else (240, 118, 108)
        sdr.text((22, yy), line, fill=col, font=pick_font(15))
        yy += 20
    paste_external_labeled(
        board, summary_card, (x0 + tw + pad, y0),
        "全量 1920x1080 像素亮度 / 黑边比例检验汇总", border_col=BORDER_GOLD, font_size=16, strip_h=strip_h,
    )

    out = ee_dir / "r23_entry_exit_before_after.png"
    board.save(out, optimize=True)
    print(f"[R23 SHEET] Saved {out}")
    return fullres_metrics


# ---------------------------------------------------------------------------
# 3. Tavern Concept vs Seamless + Two Buildings 6 Player-POV Sheets
# ---------------------------------------------------------------------------
def compose_interior_sheets() -> None:
    pov_dir = R23 / "interior_shots"
    ee_dir = R23 / "entry_exit_compare"
    pov_dir.mkdir(parents=True, exist_ok=True)

    tw, th = 720, 405
    strip_h = 36
    pad, hdr = 16, 72

    # A. Tavern Concept vs Seamless (3x2)
    W = tw * 3 + pad * 4
    H = hdr + (th + strip_h) * 2 + pad * 3
    board_t = Image.new("RGB", (W, H), BG_DARK)
    dr_t = ImageDraw.Draw(board_t)
    dr_t.text(
        (pad, 18),
        "晨风酒馆：第 22 轮概念图 vs 第 23 轮无缝实机玩家视角（共享世界坐标 · 实时穿窗透光 · 标题外置不遮挡 UI）",
        fill=TEXT_MAIN,
        font=pick_font(25),
    )
    tav_cells = [
        [
            (R22 / "tavern_concepts" / "tavern_1f_concept.png", "1F 概念图（Vertex AI）"),
            (pov_dir / "tavern_pov_01_1f_hall.png", "1F 实机玩家视角 #1 · 大堂宴会桌/壁炉/同伴"),
            (pov_dir / "tavern_pov_02_1f_bar_stair.png", "1F 实机玩家视角 #2 · 吧台玛塔/东侧上楼木梯"),
        ],
        [
            (R22 / "tavern_concepts" / "tavern_2f_concept.png", "2F 概念图（Vertex AI）"),
            (pov_dir / "tavern_pov_03_2f_guestroom_window.png", "2F 实机玩家视角 #3 · 客房/衣柜/透光实窗"),
            (ee_dir / "04_tavern_2f_balcony_outside.png", "2F 前阳台外延视角 · 推门无缝俯瞰 +24m 广场"),
        ],
    ]
    for r_i, row in enumerate(tav_cells):
        for c_i, (p, lbl) in enumerate(row):
            x = pad + c_i * (tw + pad)
            y = hdr + pad + r_i * (th + strip_h + pad)
            paste_external_labeled(board_t, fit_contain(p, (tw, th)), (x, y), lbl, font_size=18, strip_h=strip_h)
    out_tav = pov_dir / "r23_tavern_concept_vs_seamless.png"
    board_t.save(out_tav, optimize=True)
    print(f"[R23 SHEET] Saved {out_tav}")

    # B. Two Buildings 6 Player-POV Interior Shots (3x2)
    board_6 = Image.new("RGB", (W, H), BG_DARK)
    dr_6 = ImageDraw.Draw(board_6)
    dr_6.text(
        (pad, 18),
        "晨风镇第 23 轮 · 两栋无缝室内 6 视角实机玩家镜头（非正交偷拍 · 真实玩家第三人称 4.6m/-44°/FOV44°）",
        fill=TEXT_MAIN,
        font=pick_font(25),
    )
    six_cells = [
        [
            (pov_dir / "tavern_pov_01_1f_hall.png", "酒馆 1F 视角 #1 · 大堂壁炉、长桌与同伴"),
            (pov_dir / "tavern_pov_02_1f_bar_stair.png", "酒馆 1F 视角 #2 · 吧台老板娘与室内橡木梯"),
            (pov_dir / "tavern_pov_03_2f_guestroom_window.png", "酒馆 2F 视角 #3 · 双床客房、窗景与楼梯井"),
        ],
        [
            (pov_dir / "house04_pov_01_2f_entry_bedroom.png", "东侧民居 2F 视角 #1 · 阳台门入室、床铺与书桌"),
            (pov_dir / "house04_pov_02_2f_window_stair.png", "东侧民居 2F 视角 #2 · 透光前窗与西北下楼口"),
            (pov_dir / "house04_pov_03_1f_living_door.png", "东侧民居 1F 视角 #3 · 壁炉客厅、艾琳与正门"),
        ],
    ]
    for r_i, row in enumerate(six_cells):
        for c_i, (p, lbl) in enumerate(row):
            x = pad + c_i * (tw + pad)
            y = hdr + pad + r_i * (th + strip_h + pad)
            paste_external_labeled(board_6, fit_contain(p, (tw, th)), (x, y), lbl, font_size=18, strip_h=strip_h)
    out_6 = pov_dir / "r23_two_buildings_6povs.png"
    board_6.save(out_6, optimize=True)
    print(f"[R23 SHEET] Saved {out_6}")


# ---------------------------------------------------------------------------
# 4. Finalize Real-Play Gate (G1 Full-Res + G3 Burst Flicker + Perf Curve)
# ---------------------------------------------------------------------------
def finalize_real_play_gate() -> dict:
    gate_dir = R23 / "real_play_gate"
    report_path = gate_dir / "real_play_gate_report.json"
    if not report_path.exists():
        print(f"[R23 GATE] Missing {report_path}")
        return {}
    report = json.loads(report_path.read_text(encoding="utf-8"))

    # Re-verify G1 full-res PNGs (legacy + seamless)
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

    # G3 burst flicker analysis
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
        cdr.rectangle([0, 0, cimg.width, 64], fill=(21, 25, 34))
        cdr.text(
            (32, 6),
            "晨风镇 Round 23 诚实真玩性能曲线 [无缝双栋室内+11锁门+HUD · 1080p无预热]",
            fill=(251, 211, 141),
            font=pick_font(19),
        )
        cdr.text(
            (32, 34),
            (
                f"稳态({st_p['frames']}f): Avg {st_p['avg_fps']:.1f} | 1% Low {st_p['low_1pct_fps']:.1f} | 0.1% Low {st_p['low_01pct_fps']:.1f} FPS"
                f"   ||   全程含冷启({g4_p['frames']}f): Avg {g4_p['avg_fps']:.1f} | 1% Low {g4_p['low_1pct_fps']:.1f} | 0.1% Low {g4_p['low_01pct_fps']:.1f} FPS"
            ),
            fill=(226, 232, 240),
            font=pick_font(16),
        )
        cimg.save(perf_png, optimize=True)

    report["gate_version"] = "r23_real_play_gate_v1"
    report["all_pass"] = bool(g1["pass"]) and bool(report["g2_camera_smoothness"]["pass"]) and bool(g3["pass"]) and bool(report["g4_real_play_perf"]["pass"])
    report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")

    g2 = report["g2_camera_smoothness"]
    g4 = report["g4_real_play_perf"]
    st = g4["steady_state"]
    print(
        f"[R23 REAL_PLAY_GATE] G1={g1['pass']} "
        f"G2={g2['pass']}(frozen={g2['frozen_cam_frames']},jerk={g2['camera_jerk_spikes']}) "
        f"G3={g3['pass']}(zfight={g3['coplanar_zfight_pairs']},pops={g3['binary_visibility_pops']},static_flick={g3.get('max_static_flicker_pixel_pct')}%,move_macro={g3.get('max_move_macro_flicker_pct')}%) "
        f"G4={g4['pass']}(avg={st['avg_fps']}fps,1%={st['low_1pct_fps']}fps,0.1%={st['low_01pct_fps']}fps,>33ms={g4['spikes_over_33ms']},dc={g4['draw_calls_avg']}) "
        f"| ALL={report['all_pass']}"
    )
    return report


# ---------------------------------------------------------------------------
# 5. Root Master Acceptance Board (第二十三轮验收展板.png)
# ---------------------------------------------------------------------------
def compose_root_master_board(video_info: dict, gate_rep: dict) -> Path:
    out = ROOT / "第二十三轮验收展板.png"
    W, H = 2880, 1920
    pad = 22
    hdr_h = 134
    ftr_h = 64
    cw = (W - pad * 4) // 3
    ch = (H - hdr_h - ftr_h - pad * 3) // 2

    board = Image.new("RGB", (W, H), BG_DARK)
    dr = ImageDraw.Draw(board)
    dr.rectangle([0, 0, W, hdr_h], fill=(34, 27, 22))
    dr.line([(0, hdr_h - 2), (W, hdr_h - 2)], fill=BORDER_GOLD, width=3)

    dr.text((28, 16), "晨风镇物语 · 第二十三轮验收展板（共享世界坐标双栋无缝室内 · 自动开关门 · 0.50s XC2 转镜 · 11 栋明示锁门）", fill=TEXT_MAIN, font=pick_font(36))

    meta_p = R23 / "r23_walkthrough_90s_meta.json"
    vmeta = json.loads(meta_p.read_text(encoding="utf-8")) if meta_p.exists() else {}
    v_frames = vmeta.get("total_frames", video_info.get("frames", 0))
    v_sec = vmeta.get("duration_sec", video_info.get("duration_sec", 0.0))
    v_black = vmeta.get("black_frame_count", "?")
    ct = vmeta.get("companion_telemetry", {})

    g4 = gate_rep.get("g4_real_play_perf", {})
    st = g4.get("steady_state", {})
    g3 = gate_rep.get("g3_flicker_and_zfight", {})
    g2 = gate_rep.get("g2_camera_smoothness", {})
    subtitle = (
        f"90s一镜到底: {v_frames}帧({v_sec}s, 黑帧={v_black}, 同伴室内最小间距={ct.get('indoor_min_pair_dist_m', '?')}m, 叠头={ct.get('head_stack_frames', '?')}) | "
        f"G1={gate_rep.get('g1_interiors', {}).get('pass', '?')} G2={g2.get('pass', '?')}(jerk={g2.get('camera_jerk_spikes', '?')}) "
        f"G3={g3.get('pass', '?')}(zf={g3.get('coplanar_zfight_pairs', '?')}, flick={g3.get('max_static_flicker_pixel_pct', '?')}%) | "
        f"G4稳态 {st.get('avg_fps', '?')}/1% {st.get('low_1pct_fps', '?')}/0.1% {st.get('low_01pct_fps', '?')} FPS | "
        f"全程含冷启 {g4.get('avg_fps', '?')}/1% {g4.get('low_1pct_fps', '?')}/0.1% {g4.get('low_01pct_fps', '?')} (>33ms={g4.get('spikes_over_33ms', '?')})"
    )
    dr.text((28, 78), subtitle, fill=TEXT_SUB, font=pick_font(20))

    panels = [
        (R23 / "interior_shots" / "r23_tavern_concept_vs_seamless.png", "1 · 晨风酒馆：概念图 vs 无缝实机 1F/2F 与阳台"),
        (R23 / "interior_shots" / "r23_two_buildings_6povs.png", "2 · 双栋无缝室内 6 视角（酒馆 + 东侧带外梯与绕屋阳台民居）"),
        (R23 / "entry_exit_compare" / "r23_entry_exit_before_after.png", "3 · 进出前后对比（零黑屏 + 0.50s 过渡 + 门锁着特写）"),
        (R23 / "entry_exit_compare" / "11_locked_door_prompt.png", "4 · 非进建筑明示锁门（木门闩 + 黄铜挂锁 + 红叉挂牌 + 门锁着）"),
        (R23 / "r23_walkthrough_90s_keyframes.png", f"5 · 90 秒全程真按键一镜到底关键帧（{v_frames} 帧 / {v_sec}s）"),
        (R23 / "real_play_gate" / "real_play_perf_curve.png", "6 · Round 23 诚实真玩性能曲线（1080p 含 HUD · 无作弊预热）"),
    ]
    strip_h = 36
    cell_img_h = ch - strip_h
    for i, (p, lbl) in enumerate(panels):
        col, row = i % 3, i // 3
        x = pad + col * (cw + pad)
        y = hdr_h + pad + row * (ch + pad)
        im = fit_contain(p, (cw, cell_img_h), CARD_BG)
        paste_external_labeled(board, im, (x, y), lbl, font_size=20, strip_h=strip_h)

    dr.rectangle([0, H - ftr_h, W, H], fill=(32, 25, 20))
    dr.line([(0, H - ftr_h), (W, H - ftr_h)], fill=BORDER_GOLD, width=2)
    dr.text(
        (28, H - ftr_h + 16),
        "启动器：启动第二十三轮晨风镇.bat（保留 R22/R21/阶段3/序章） | 90s 录像：deliverables/round23/r23_seamless_walkthrough_90s.mp4 | 门禁报告：deliverables/round23/real_play_gate/real_play_gate_report.json",
        fill=TEXT_SUB,
        font=pick_font(21),
    )
    board.save(out, optimize=True)
    print(f"[R23 BOARD] Saved ROOT master board: {out}")
    return out


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--video-only", action="store_true")
    parser.add_argument("--shots-only", action="store_true")
    parser.add_argument("--gate-only", action="store_true")
    parser.add_argument("--keep-frames", action="store_true")
    args = parser.parse_args()

    run_all = not (args.video_only or args.shots_only or args.gate_only)
    video_info = {}
    gate_rep = {}

    if run_all or args.video_only:
        video_info = encode_90s_video_and_keyframes(keep_frames=args.keep_frames)
    if run_all or args.shots_only:
        compose_entry_exit_sheet()
        compose_interior_sheets()
    if run_all or args.gate_only:
        gate_rep = finalize_real_play_gate()
    if run_all:
        if not gate_rep:
            gp = R23 / "real_play_gate" / "real_play_gate_report.json"
            if gp.exists():
                gate_rep = json.loads(gp.read_text(encoding="utf-8"))
        compose_root_master_board(video_info, gate_rep)
    print("[COMPOSE_R23] DONE")
    return 0


if __name__ == "__main__":
    sys.exit(main())
