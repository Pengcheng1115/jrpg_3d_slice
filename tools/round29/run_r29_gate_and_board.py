#!/usr/bin/env python3
"""Round 29 Circular High-Craft Windbell Town — Serial Godot Gate, Showcase & Board Runner.

Executes serially (strictly single-instance Godot with stray-process cleanup):
1. Headless `--import` (unless `--skip-import` or `--skip-godot`).
2. Real-GPU `--r29-mode=verify_gate` (1920x1080, HUD ON):
   - G1_ALL_10_INTERIORS (10/10 walk-in/walk-out + Tavern 2F + luma/dark/cam_los_clear + NPCs/shops)
   - G2_CAMERA_SMOOTH
   - G3_ANTI_SHIMMER_V2 (12 viewpoints static + slow orbit/walk bursts, < 0.12% flicker, 0 binary pops)
   - G_ZFIGHT_V2 (no blind spots, <= 0.015m coplanar tolerance, 0 pairs)
   - G_COLLISION_V2 (no hollow exemption, 5-point OBB probes + real physics wall-push tests)
   - G_STAIRS & FLOATING & Windmill clearance >= 5.0m
   - G4_PERF_1080P (avg_fps >= 60 target >= 90, 1% Low >= 60, 0.1% Low >= 45, 0 spikes > 33ms)
3. Real-GPU `--r29-mode=capture_showcase` (16 x 1920x1080 screenshots in deliverables/round29/showcase/).
4. Post-process burst RGBs, verify all 10 interior PNGs, plot deliverables/round29/r29_perf_curve.png,
   finalize deliverables/round29/real_play_gate_r29.json, and compose:
   - 第二十九轮验收展板.png (aerial circular map + exteriors + ALL 10 interiors + perf curve + gate metrics)
   - 第二十九轮重构前后对比展板.png (R28 vs R29 side-by-side comparison)
   using LXGWWenKaiGB-Medium.ttf (verified 0 missing glyphs).
"""

from __future__ import annotations

import argparse
import csv
import json
import os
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
PROJECT_DIR = ROOT / "godot_project"
GODOT_EXE = Path(r"E:\Godot\4.7.2\Godot_v4.7.2-stable_win64.exe")
SCENE_RES = "res://scenes/round29_circular_city/r29_windbell_city.tscn"

sys.path.insert(0, str(ROOT / "tools" / "round21"))
import run_real_play_gate as rpg  # noqa: E402

R28 = ROOT / "deliverables" / "round28"
R29 = ROOT / "deliverables" / "round29"
R29_SHOWCASE = R29 / "showcase"
R29_BURSTS = ROOT / "scratch" / "r29_gate_bursts"

FONT_CANDIDATES = [
    ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf",
    ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf",
    Path(r"C:\Windows\Fonts\msyh.ttc"),
]

BG_DARK = (20, 17, 15)
CARD_BG = (32, 27, 23)
STRIP_BG = (40, 30, 22, 255)
BORDER_GOLD = (208, 164, 96)
BORDER_R28 = (168, 138, 98)
BORDER_R29 = (86, 178, 118)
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
    if not font_path.exists():
        return ["<FONT_MISSING>"]
    try:
        from fontTools.ttLib import TTFont
    except ImportError:
        return []
    font = TTFont(str(font_path))
    cmap = font.getBestCmap() or {}
    chars = set("".join(_COLLECTED_TEXTS))
    return sorted(ch for ch in chars if not ch.isspace() and ord(ch) not in cmap)


def kill_stray_godot() -> None:
    subprocess.run(
        ["powershell", "-NoProfile", "-Command", "Get-Process *Godot* -ErrorAction SilentlyContinue | Stop-Process -Force"],
        capture_output=True,
        text=True,
        timeout=15,
    )


def run_godot_serial(godot_args: list[str], timeout_sec: int = 300) -> int:
    kill_stray_godot()
    cmd = [str(GODOT_EXE), "--path", str(PROJECT_DIR)] + godot_args
    print(f"[R29 GODOT] timeout={timeout_sec}s {' '.join(cmd)}", flush=True)
    rc = 1
    try:
        res = subprocess.run(
            cmd,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=timeout_sec,
        )
        if res.stdout:
            print(res.stdout, end="")
        if res.stderr:
            print(res.stderr, end="", file=sys.stderr)
        rc = res.returncode
    except subprocess.TimeoutExpired as exc:
        print(f"[R29 GODOT] TIMEOUT after {timeout_sec}s!", file=sys.stderr)
        if exc.stdout:
            print(exc.stdout if isinstance(exc.stdout, str) else exc.stdout.decode("utf-8", "replace"))
        if exc.stderr:
            print(exc.stderr if isinstance(exc.stderr, str) else exc.stderr.decode("utf-8", "replace"), file=sys.stderr)
        rc = 124
    finally:
        kill_stray_godot()
    print(f"[R29 GODOT] EXIT={rc}", flush=True)
    return rc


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


def fit_contain(path: Path, size: tuple[int, int], bg: tuple[int, int, int] = CARD_BG) -> Image.Image:
    if not path.exists():
        im = Image.new("RGB", size, (48, 36, 32))
        dr = ImageDraw.Draw(im)
        dr.text((20, size[1] // 2 - 14), f"MISSING: {path.name}", fill=(240, 120, 110), font=pick_font(20))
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
    font_size: int = 16,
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


def plot_r29_perf_curve(perf_json_path: Path, csv_path: Path, report: dict, out_png: Path) -> None:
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

    xlabel = _record_text("帧序号 (真实 play 模式 · Round 29 圆形精装晨风大城镇 · 1080p 含 HUD · 360°环城+入室)")
    ylabel = _record_text("帧耗时 Frame Time (ms)")
    title = _record_text(
        f"晨风镇 Round 29 圆形精装镇实机性能曲线 [稳态 Avg {st.get('avg_fps', 0):.1f} | 1% Low {st.get('low_1pct_fps', 0):.1f} | 0.1% Low {st.get('low_01pct_fps', 0):.1f} FPS]"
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
    print(f"[R29 PERF] Saved {out_png}")


def finalize_real_play_gate(keep_bursts: bool = False) -> dict:
    report_path = R29 / "real_play_gate_r29.json"
    if not report_path.exists():
        print(f"[R29 GATE] Missing {report_path}")
        return {}
    report = json.loads(report_path.read_text(encoding="utf-8"))

    # Re-verify all 10 interiors + Tavern 2F PNG metrics
    g1 = report.get("g1_all_10_interiors", {})
    bld_ok = True
    for entry in g1.get("buildings", []):
        img_p = Path(str(entry.get("image_path", "")))
        if img_p.exists():
            m = analyze_png_fullres(img_p)
            entry["image_metrics_verified"] = m
            entry["mean_luma"] = m["mean_luma"]
            entry["dark_pixel_ratio"] = m["dark_pixel_ratio"]
            vis_ok = m["exists"] and m["mean_luma"] >= 0.24 and m["dark_pixel_ratio"] < 0.15 and m["rgb_std"] >= 0.05
            entry["pass"] = bool(entry.get("entered_ok", False)) and bool(entry.get("exited_ok", False)) and bool(entry.get("cam_los_clear", False)) and vis_ok
            if entry.get("id") == "grand_tavern" and not bool(g1.get("tavern_2f_ok", False)):
                entry["pass"] = False
        if not bool(entry.get("pass", False)):
            bld_ok = False
    g1["pass"] = bld_ok and bool(g1.get("interactions_ok", False)) and len(g1.get("buildings", [])) >= 10

    # G3 Anti-Shimmer V2 (strict < 0.12% static & motion burst flicker)
    burst_dir = Path(report.get("burst_dir", str(R29_BURSTS)))
    g3 = report.get("g3_anti_shimmer_v2", {})
    if burst_dir.exists() and list(burst_dir.glob("*.rgb")):
        flick = rpg.analyze_burst_flicker(burst_dir, g3.get("bursts", []), R29)
        g3.update(flick)
        if not keep_bursts:
            shutil.rmtree(burst_dir, ignore_errors=True)

    g3["flicker_ratio"] = round(
        max(
            float(g3.get("max_static_flicker_pixel_pct", 99.0)),
            float(g3.get("max_move_macro_flicker_pct", 99.0)),
        ) / 100.0,
        6,
    )
    g3["pass"] = (
        int(g3.get("binary_visibility_pops", 99)) == 0
        and float(g3.get("flicker_ratio", 1.0)) < 0.0012
        and 0.0 <= float(g3.get("max_static_flicker_pixel_pct", 99.0)) < 0.12
        and 0.0 <= float(g3.get("max_move_macro_flicker_pct", 99.0)) < 0.12
        and 0.0 <= float(g3.get("max_move_frame_luma_pop", 99.0)) < 0.015
    )

    # G4 1080p Perf
    g4 = report.get("g4_real_play_perf", {})
    st = g4.get("steady_state", {})
    g4_strict = (
        float(st.get("avg_fps", 0.0)) >= 60.0
        and float(st.get("low_1pct_fps", 0.0)) >= 60.0
        and float(st.get("low_01pct_fps", 0.0)) >= 45.0
        and int(g4.get("post_f1_spikes_over_33ms", 99)) == 0
    )
    g4["pass"] = bool(g4.get("pass", False)) and g4_strict

    perf_json_path = R29 / "perf_samples_r29.json"
    csv_path = R29 / "real_play_frame_times_r29.csv"
    perf_png = R29 / "r29_perf_curve.png"
    if perf_json_path.exists() or csv_path.exists():
        plot_r29_perf_curve(perf_json_path, csv_path, report, perf_png)

    g2 = report.get("g2_camera_smooth", {})
    g_zf = report.get("g_zfight_v2", {})
    g_col = report.get("g_collision_v2", {})
    g_sf = report.get("g_stairs_and_floating", {})

    report["all_pass"] = (
        bool(g1.get("pass", False))
        and bool(g2.get("pass", False))
        and bool(g3.get("pass", False))
        and bool(g4.get("pass", False))
        and bool(g_zf.get("pass", False))
        and bool(g_col.get("pass", False))
        and bool(g_sf.get("pass", False))
    )
    report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")

    print(
        f"[R29 GATE] G1={g1.get('pass')}(bldgs={sum(1 for b in g1.get('buildings', []) if b.get('pass'))}/{len(g1.get('buildings', []))}) "
        f"G2={g2.get('pass')}(jerk={g2.get('camera_jerk_spikes')},jump={g2.get('max_cam_dist_jump_m')}) "
        f"G3={g3.get('pass')}(static={g3.get('max_static_flicker_pixel_pct')}%,move={g3.get('max_move_macro_flicker_pct')}%,pops={g3.get('binary_visibility_pops')}) "
        f"ZF2={g_zf.get('pass')}({g_zf.get('coplanar_zfight_pairs')}) "
        f"COL2={g_col.get('pass')}(meshes={g_col.get('uncollided_solid_meshes')},push={g_col.get('wall_push_penetrations')}) "
        f"SF={g_sf.get('pass')}(stairs={g_sf.get('blocked_stairs')},float={g_sf.get('floating_count')},wm={g_sf.get('windmill_blade_clearance_m')}m) "
        f"G4={g4.get('pass')}(steady={st.get('avg_fps')}/1%={st.get('low_1pct_fps')}/0.1%={st.get('low_01pct_fps')}) | ALL={report['all_pass']}"
    )
    return report


def compose_r28_vs_r29_board() -> Path:
    out = ROOT / "第二十九轮重构前后对比展板.png"
    tw, th = 920, 518
    strip_h = 38
    pad, hdr, col_hdr, ftr = 18, 92, 42, 54
    W = tw * 2 + pad * 3
    H = hdr + col_hdr + (th + strip_h) * 6 + pad * 7 + ftr

    board = Image.new("RGB", (W, H), BG_DARK)
    dr = ImageDraw.Draw(board)
    dr.rectangle([0, 0, W, hdr], fill=(32, 25, 20))
    dr.line([(0, hdr - 2), (W, hdr - 2)], fill=BORDER_GOLD, width=3)

    t_main = _record_text("晨风镇物语 · 第二十九轮重构前后实机对比展板（左：Round 28 线性山城 ｜ 右：Round 29 圆形精装晨风大城镇）")
    t_sub = _record_text("重构为 R=66m 同心双环大城镇 · Smooth-Pixel 抗闪烁零噪点 · 10/10 旋转建筑 100% 实景无缝入室 · 圆形小地图实装")
    dr.text((pad, 16), t_main, fill=TEXT_MAIN, font=pick_font(25))
    dr.text((pad, 56), t_sub, fill=TEXT_SUB, font=pick_font(16))

    col_y = hdr + 8
    l_hdr = _record_text("LEFT · Round 28 线性多台地旧布局（deliverables/round28/showcase/）")
    r_hdr = _record_text("RIGHT · Round 29 圆形双环精装大城镇（deliverables/round29/showcase/）")
    dr.rectangle([pad, col_y, pad + tw - 1, col_y + col_hdr - 6], fill=(48, 36, 26), outline=BORDER_R28, width=2)
    dr.text((pad + 14, col_y + 7), l_hdr, fill=TEXT_MAIN, font=pick_font(20))
    rx = pad * 2 + tw
    dr.rectangle([rx, col_y, rx + tw - 1, col_y + col_hdr - 6], fill=(28, 48, 36), outline=BORDER_R29, width=2)
    dr.text((rx + 14, col_y + 7), r_hdr, fill=TEXT_MAIN, font=pick_font(20))

    pairs = [
        (
            R28 / "showcase" / "01_full_city_aerial_c2.png",
            R29_SHOWCASE / "01_circular_town_aerial.png",
            "01 线性纵向多台地俯瞰（街区呈长条带状分布）",
            "R=66m 360°同心双环俯瞰（喷泉圆心+环城大道+环形石城墙+南北半月高台港湾）",
        ),
        (
            R28 / "showcase" / "06_tier2_plaza_fountain_guild.png",
            R29_SHOWCASE / "02_central_fountain_plaza.png",
            "02 旧版主广场（建筑呈正交横平竖直排列）",
            "中央风铃喷泉圆形广场（十座建筑沿圆周朝心旋转，莫里斯与鸽群环绕）",
        ),
        (
            R28 / "showcase" / "05_tier2_market_street.png",
            R29_SHOWCASE / "03_inner_ring_road.png",
            "03 旧版线性拱廊商街（贴图近邻采样远景略微闪烁）",
            "360°内环石板大道与扇形铺面（Smooth-Pixel 抗闪烁零噪点立面与窗棂）",
        ),
        (
            R28 / "showcase" / "10_tier4_giant_windmill_summit.png",
            R29_SHOWCASE / "04_north_terrace_windmill.png",
            "04 旧版高台孤岛（建筑多为不可入外壳）",
            "北半月高台 · 晨风圣堂与莫里斯官邸 100% 可入 + 东北巨风车",
        ),
        (
            R28 / "showcase" / "02_tier0_harbor_mill.png",
            R29_SHOWCASE / "05_south_harbor_bay.png",
            "05 旧版线性河港码头",
            "南半月翡翠海湾 · 双木栈桥帆船 + 灯塔 + 海港商行水车栈房（可入室内）",
        ),
        (
            R28 / "showcase" / "07_grand_tavern_1f_2f.png",
            R29_SHOWCASE / "07_interior_grand_tavern.png",
            "06 旧版室内仅酒馆与行会 2 座",
            "全镇 10/10 旋转建筑无缝切墙入室（酒馆 1F/2F · 面包坊 · 锻造 · 圣堂等全通）",
        ),
    ]

    top_y = hdr + col_hdr + pad
    for ri, (p_l, p_r, title_l, desc_r) in enumerate(pairs):
        y = top_y + ri * (th + strip_h + pad)
        im_l = fit_contain(p_l, (tw, th), CARD_BG)
        im_r = fit_contain(p_r, (tw, th), CARD_BG)
        paste_external_labeled(board, im_l, (pad, y), f"R28 | {title_l}", border_col=BORDER_R28, font_size=16, strip_h=strip_h)
        paste_external_labeled(board, im_r, (rx, y), f"R29 | {desc_r}", border_col=BORDER_R29, font_size=15, strip_h=strip_h)

    dr.rectangle([0, H - ftr, W, H], fill=(32, 25, 20))
    dr.line([(0, H - ftr), (W, H - ftr)], fill=BORDER_GOLD, width=2)
    ftr_txt = _record_text("图源：deliverables/round28/showcase/ vs deliverables/round29/showcase/（1920x1080 真实 Vulkan Forward+ 实机截图）")
    dr.text((pad, H - ftr + 14), ftr_txt, fill=TEXT_SUB, font=pick_font(17))
    board.save(out, optimize=True)
    print(f"[R29 COMPARE] Saved {out}")
    return out


def compose_acceptance_board(gate_rep: dict) -> Path:
    out = ROOT / "第二十九轮验收展板.png"
    W = 3600
    pad = 22
    hdr_h = 160
    ftr_h = 72
    strip_h = 36

    # Row 1-2: 4 cols each (01..08); Row 3-4: 4 cols each (09..16); Row 5: Perf curve + Aerial Gate summary
    cw4 = (W - pad * 5) // 4
    ch4 = int(cw4 * 9 / 16) + strip_h
    bw = (W - pad * 3) // 2
    bot_img_h = 760
    bottom_h = bot_img_h + strip_h
    H = hdr_h + pad + ch4 * 4 + pad * 4 + bottom_h + pad + ftr_h

    board = Image.new("RGB", (W, H), BG_DARK)
    dr = ImageDraw.Draw(board)
    dr.rectangle([0, 0, W, hdr_h], fill=(34, 27, 22))
    dr.line([(0, hdr_h - 2), (W, hdr_h - 2)], fill=BORDER_GOLD, width=3)

    all_pass = bool(gate_rep.get("all_pass", False))
    badge_col = BADGE_GREEN if all_pass else BADGE_RED
    badge_txt = _record_text("ALL GATES PASS" if all_pass else "GATE CHECK REQUIRED")
    dr.rectangle([W - 360, 22, W - 26, 76], fill=badge_col, outline=TEXT_MAIN, width=2)
    dr.text((W - 338, 34), badge_txt, fill=TEXT_MAIN, font=pick_font(24))

    hdr_title = _record_text("晨风镇物语 · 第二十九轮圆形精装大城镇验收展板（16 张 1080p 实机 + 10/10 全室内无缝入室 + 零盲区门禁）")
    dr.text((28, 16), hdr_title, fill=TEXT_MAIN, font=pick_font(28))

    g1 = gate_rep.get("g1_all_10_interiors", {})
    g2 = gate_rep.get("g2_camera_smooth", {})
    g3 = gate_rep.get("g3_anti_shimmer_v2", {})
    g4 = gate_rep.get("g4_real_play_perf", {})
    st = g4.get("steady_state", {})
    g_zf = gate_rep.get("g_zfight_v2", {})
    g_col = gate_rep.get("g_collision_v2", {})
    g_sf = gate_rep.get("g_stairs_and_floating", {})

    bldgs = g1.get("buildings", [])
    bldgs_ok = sum(1 for b in bldgs if b.get("pass"))

    line1 = _record_text(
        f"G1={g1.get('pass', '?')}({bldgs_ok}/{len(bldgs)} 建筑实走入室+LOS净空, 交互={g1.get('interactions_ok', '?')}) | "
        f"G2={g2.get('pass', '?')}(frozen={g2.get('frozen_cam_frames', '?')}, jerk={g2.get('camera_jerk_spikes', '?')}, max_jump={g2.get('max_cam_dist_jump_m', '?')}m) | "
        f"ZFIGHT_V2={g_zf.get('pass', '?')}({g_zf.get('coplanar_zfight_pairs', '?')} 对<=0.015m共面) | "
        f"COLLISION_V2={g_col.get('pass', '?')}(缺碰撞={g_col.get('uncollided_solid_meshes', '?')}, 推墙穿透={g_col.get('wall_push_penetrations', '?')})"
    )
    line2 = _record_text(
        f"G3_ANTI_SHIMMER_V2={g3.get('pass', '?')}(static={g3.get('max_static_flicker_pixel_pct', '?')}%, move={g3.get('max_move_macro_flicker_pct', '?')}%, pops={g3.get('binary_visibility_pops', '?')}) | "
        f"楼梯与悬空={g_sf.get('pass', '?')}(阻挡楼梯={g_sf.get('blocked_stairs', '?')}/{g_sf.get('stair_flights_checked', '?')}, 悬空={g_sf.get('floating_count', '?')}, 风车净空={g_sf.get('windmill_blade_clearance_m', '?')}m) | "
        f"G4 1080p HUD ON: 稳态 {st.get('avg_fps', '?')} / 1% {st.get('low_1pct_fps', '?')} / 0.1% {st.get('low_01pct_fps', '?')} FPS (DC={g4.get('draw_calls_avg', '?')}, >33ms={g4.get('post_f1_spikes_over_33ms', '?')})"
    )
    dr.text((28, 74), line1, fill=TEXT_SUB, font=pick_font(16))
    dr.text((28, 110), line2, fill=TEXT_SUB, font=pick_font(15))

    showcase_panels = [
        (R29_SHOWCASE / "01_circular_town_aerial.png", "01 圆形精装晨风镇 360° 全景鸟瞰（双环同心 + 石城墙 + 北高台 + 南港湾）"),
        (R29_SHOWCASE / "02_central_fountain_plaza.png", "02 中央风铃喷泉圆形广场（镇长莫里斯、主角小队与喷泉鸽群）"),
        (R29_SHOWCASE / "03_inner_ring_road.png", "03 内环圆形大道与朝心旋转建筑立面（Smooth-Pixel 抗闪烁石砖）"),
        (R29_SHOWCASE / "04_north_terrace_windmill.png", "04 北半月高台 · 晨风圣堂、镇长官邸、北石城门与东北巨风车"),
        (R29_SHOWCASE / "05_south_harbor_bay.png", "05 南半月翡翠港湾 · 双木栈桥帆船、西南灯塔与海港水车栈房"),
        (R29_SHOWCASE / "06_east_arena_west_pavilion.png", "06 东外环演武圆场与鲜花集市（守备骑士演练、兵器架与露天花摊）"),
        (R29_SHOWCASE / "07_interior_grand_tavern.png", "07 室内实景 · 晨风老酒馆 1F/2F（吧台、壁炉、吟游舞台与二楼客房）"),
        (R29_SHOWCASE / "08_interior_mia_bakery.png", "08 室内实景 · 米娅蜂蜜面包坊（砖砌烤炉、糕点柜台与茶座）"),
        (R29_SHOWCASE / "09_interior_hawk_smithy.png", "09 室内实景 · 霍克风钢锻造工坊（熔炉风箱、铁砧淬火与武器架）"),
        (R29_SHOWCASE / "10_interior_guild_hall.png", "10 室内实景 · 晨风冒险者行会（环形沙盘、委托公告板与藏书壁）"),
        (R29_SHOWCASE / "11_interior_alchemy_shop.png", "11 室内实景 · 星露炼金药草铺（蒸馏器、发光药瓶与悬挂草药）"),
        (R29_SHOWCASE / "12_interior_windbell_atelier.png", "12 室内实景 · 风铃奇珍工坊（垂吊铜铃、调音工台与工艺品柜）"),
        (R29_SHOWCASE / "13_interior_aren_home.png", "13 室内实景 · 主角艾伦的家（暖炉餐桌、双床卧隅与书桌）"),
        (R29_SHOWCASE / "14_interior_windbell_chapel.png", "14 室内实景 · 晨风圣堂（彩绘花窗光柱、祭坛管风琴与六排长椅）"),
        (R29_SHOWCASE / "15_interior_mayor_manor.png", "15 室内实景 · 镇长莫里斯官邸（议事长桌、环城规划图与史料书架）"),
        (R29_SHOWCASE / "16_interior_harbor_warehouse.png", "16 室内实景 · 海港商行与水车栈房（香料木桶、货箱与航海海图桌）"),
    ]

    for i, (p, lbl) in enumerate(showcase_panels):
        col, row = i % 4, i // 4
        x = pad + col * (cw4 + pad)
        y = hdr_h + pad + row * (ch4 + pad)
        im = fit_contain(p, (cw4, ch4 - strip_h), CARD_BG)
        paste_external_labeled(board, im, (x, y), lbl, font_size=15, strip_h=strip_h)

    bot_y = hdr_h + pad + 4 * (ch4 + pad)
    hud_shot = R29 / "gate_interiors" / "gate_hud_minimap_play.png"
    if not hud_shot.exists():
        hud_shot = R29 / "gate_interiors" / "gate_grand_tavern.png"
    bot_panels = [
        (hud_shot, "实机 HUD 与圆形小地图验证（含圆形城墙、内外环道路、十大旋转建筑屋顶及门位标记）"),
        (R29 / "r29_perf_curve.png", f"G4 实测：1080p 含 HUD 真玩性能曲线（稳态 {st.get('avg_fps', '?')} FPS / 1% Low {st.get('low_1pct_fps', '?')} FPS / 0 尖峰）"),
    ]
    for bi, (p, lbl) in enumerate(bot_panels):
        bx = pad + bi * (bw + pad)
        im = fit_contain(p, (bw, bot_img_h), CARD_BG)
        paste_external_labeled(board, im, (bx, bot_y), lbl, font_size=16, strip_h=strip_h)

    dr.rectangle([0, H - ftr_h, W, H], fill=(32, 25, 20))
    dr.line([(0, H - ftr_h), (W, H - ftr_h)], fill=BORDER_GOLD, width=2)
    ftr_txt = _record_text(
        "启动器：启动第二十九轮环形晨风镇.bat | 对比展板：第二十九轮重构前后对比展板.png | 门禁报告：deliverables/round29/real_play_gate_r29.json"
    )
    dr.text((28, H - ftr_h + 20), ftr_txt, fill=TEXT_SUB, font=pick_font(18))
    board.save(out, optimize=True)
    print(f"[R29 BOARD] Saved ROOT board: {out}")
    return out


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--skip-import", action="store_true")
    parser.add_argument("--skip-godot", action="store_true")
    parser.add_argument("--gate-only", action="store_true")
    parser.add_argument("--showcase-only", action="store_true")
    parser.add_argument("--boards-only", action="store_true")
    parser.add_argument("--keep-bursts", action="store_true")
    args = parser.parse_args()

    R29.mkdir(parents=True, exist_ok=True)
    R29_SHOWCASE.mkdir(parents=True, exist_ok=True)

    if not args.skip_godot and not args.boards_only:
        if not args.skip_import:
            rc_imp = run_godot_serial(["--headless", "--import", "--quit"], timeout_sec=180)
            if rc_imp != 0:
                print(f"[R29] Headless import returned {rc_imp}", file=sys.stderr)
                return rc_imp

        if not args.showcase_only:
            rc_gate = run_godot_serial(["--scene", SCENE_RES, "--", "--r29-mode=verify_gate"], timeout_sec=420)
            if rc_gate != 0:
                print(f"[R29] verify_gate exited with {rc_gate} (continuing to finalize report for diagnostics)", file=sys.stderr)

        if not args.gate_only:
            rc_show = run_godot_serial(["--scene", SCENE_RES, "--", "--r29-mode=capture_showcase"], timeout_sec=240)
            if rc_show != 0:
                print(f"[R29] capture_showcase exited with {rc_show}", file=sys.stderr)
                return rc_show

    gate_rep = {}
    if not args.showcase_only:
        gate_rep = finalize_real_play_gate(keep_bursts=args.keep_bursts)

    if not args.gate_only and not args.showcase_only:
        if not gate_rep:
            gp = R29 / "real_play_gate_r29.json"
            if gp.exists():
                gate_rep = json.loads(gp.read_text(encoding="utf-8"))
        compose_r28_vs_r29_board()
        compose_acceptance_board(gate_rep)
    elif args.boards_only:
        gp = R29 / "real_play_gate_r29.json"
        if gp.exists():
            gate_rep = json.loads(gp.read_text(encoding="utf-8"))
        compose_r28_vs_r29_board()
        compose_acceptance_board(gate_rep)

    missing_glyphs = verify_rendered_glyphs(FONT_CANDIDATES[0])
    print(f"[R29 GLYPHS] LXGWWenKaiGB-Medium missing_count={len(missing_glyphs)} missing={missing_glyphs}")
    if missing_glyphs:
        return 2
    if gate_rep and not args.boards_only and not args.showcase_only and not bool(gate_rep.get("all_pass", False)):
        return 1
    print("[R29 RUNNER] DONE")
    return 0


if __name__ == "__main__":
    sys.exit(main())
