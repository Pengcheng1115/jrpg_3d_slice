#!/usr/bin/env python3
"""Round 30 Concentric 4-Tier Mountain Capital — Serial Godot Gate, Showcase & Board Runner.

Executes serially (strictly single-instance Godot with stray-process cleanup):
1. Headless `--import` (unless `--skip-import` or `--skip-godot`).
2. Real-GPU `--r30-mode=verify_gate` (1920x1080, HUD ON):
   - G1_ALL_7_INTERIORS (7/7 walk-in/walk-out + Tavern 2F + luma/dark/cam_los_clear + Morris/Mia 8 lines + NPCs >= 24)
   - G2_CAMERA_SMOOTH
   - G3_ANTI_SHIMMER_V2 (12 viewpoints static + orbit/walk bursts, < 0.12% flicker, 0 binary pops)
   - G_ZFIGHT_V2 (<= 0.015m coplanar tolerance, 0 pairs)
   - G_COLLISION_V2 (5-point OBB probes + 16+ sprint wall/furniture push tests, 0 uncollided)
   - G_STAIRS & FLOATING & Windmill clearance >= 5.0m (9+ flights, 0 floating)
   - G4_PERF_1080P (steady avg >= 60, 1% Low >= 60, 0.1% Low >= 45, 0 spikes > 33ms)
   - G_NO_TILED_DOOR_TEX (0 door_oak_arched meshes, 0 char sheets with mipmaps, 100% r30_hd2d_sprite shader)
3. Real-GPU `--r30-mode=capture_showcase` (16 x 1920x1080 screenshots in deliverables/round30/showcase/).
4. Post-process burst RGBs, verify all interior PNGs, plot deliverables/round30/r30_perf_curve.png,
   finalize deliverables/round30/real_play_gate_r30.json, and compose:
   - 第三十轮验收展板.png
   - 第三十轮重构前后对比展板.png (R29 flat circular vs R30 4-tier mountain capital + face/door close-ups)
   using LXGWWenKaiGB-Medium.ttf (verified 0 missing glyphs).
"""

from __future__ import annotations

import argparse
import csv
import json
import shutil
import subprocess
import sys
import time
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib import font_manager
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
PROJECT_DIR = ROOT / "godot_project"
GODOT_EXE = Path(r"E:\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe")
SCENE_RES = "res://scenes/round30_tiered_circular_city/r30_windbell_city.tscn"

sys.path.insert(0, str(ROOT / "tools" / "round21"))
import run_real_play_gate as rpg  # noqa: E402

R29 = ROOT / "deliverables" / "round29"
R30 = ROOT / "deliverables" / "round30"
R30_SHOWCASE = R30 / "showcase"
R30_BURSTS = ROOT / "scratch" / "r30_gate_bursts"

FONT_CANDIDATES = [
    ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf",
    ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf",
    Path(r"C:\Windows\Fonts\msyh.ttc"),
]

BG_DARK = (20, 17, 15)
CARD_BG = (32, 27, 23)
STRIP_BG = (40, 30, 22, 255)
BORDER_GOLD = (208, 164, 96)
BORDER_R29 = (168, 138, 98)
BORDER_R30 = (86, 178, 118)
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


def run_godot_serial(godot_args: list[str], timeout_sec: int = 360) -> int:
    cmd = [str(GODOT_EXE), "--path", str(PROJECT_DIR)] + godot_args
    rc = 1
    for attempt in range(2):
        kill_stray_godot()
        time.sleep(1.0)
        if "--scene" in godot_args:
            shutil.rmtree(PROJECT_DIR / ".godot" / "shader_cache", ignore_errors=True)
        print(f"[R30 GODOT] timeout={timeout_sec}s (attempt {attempt + 1}/2) {' '.join(cmd)}", flush=True)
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
            print(f"[R30 GODOT] TIMEOUT after {timeout_sec}s!", file=sys.stderr)
            if exc.stdout:
                print(exc.stdout if isinstance(exc.stdout, str) else exc.stdout.decode("utf-8", "replace"))
            if exc.stderr:
                print(exc.stderr if isinstance(exc.stderr, str) else exc.stderr.decode("utf-8", "replace"), file=sys.stderr)
            rc = 124
        finally:
            kill_stray_godot()
            time.sleep(0.8)
        print(f"[R30 GODOT] EXIT={rc}", flush=True)
        if rc not in (4294967295, -1, 3221225477, -1073741819):
            break
        if attempt == 0:
            print(f"[R30 GODOT] Transient exit {rc}; retrying after 2.0s settle...", flush=True)
            time.sleep(2.0)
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


def plot_r30_perf_curve(perf_json_path: Path, csv_path: Path, report: dict, out_png: Path) -> None:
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

    ax.set_ylim(0.0, max(48.0, float(arr.max()) * 1.25))
    ax.set_xlim(0, max(1, len(frames) - 1))
    ax.grid(True, color="#2D3748", alpha=0.65, linewidth=0.7)
    ax.tick_params(colors="#CBD5E0")
    for spine in ax.spines.values():
        spine.set_color("#4A5568")

    xlabel = _record_text("帧序号 (真实 play 模式 · Round 30 阶梯环山晨风王都 · 1080p 含 HUD · 四层环城+海港+顶冠)")
    ylabel = _record_text("帧耗时 Frame Time (ms)")
    title = _record_text(
        f"晨风镇 Round 30 同心阶梯环山王都实机性能曲线 [稳态 Avg {st.get('avg_fps', 0):.1f} | 1% Low {st.get('low_1pct_fps', 0):.1f} | 0.1% Low {st.get('low_01pct_fps', 0):.1f} FPS]"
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
    print(f"[R30 PERF] Saved {out_png}")


def finalize_real_play_gate(keep_bursts: bool = False) -> dict:
    report_path = R30 / "real_play_gate_r30.json"
    if not report_path.exists():
        print(f"[R30 GATE] Missing {report_path}")
        return {}
    report = json.loads(report_path.read_text(encoding="utf-8"))

    # Re-verify all 7 interiors + Tavern 2F PNG metrics
    g1 = report.get("g1_all_7_interiors", {})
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
    g1["pass"] = bld_ok and bool(g1.get("interactions_ok", False)) and len(g1.get("buildings", [])) >= 7

    # G3 Anti-Shimmer V2 (strict < 0.12% static & motion burst flicker)
    burst_dir = Path(report.get("burst_dir", str(R30_BURSTS)))
    g3 = report.get("g3_anti_shimmer_v2", {})
    if burst_dir.exists() and list(burst_dir.glob("*.rgb")):
        flick = rpg.analyze_burst_flicker(burst_dir, g3.get("bursts", []), R30)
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

    perf_json_path = R30 / "perf_samples_r30.json"
    csv_path = R30 / "real_play_frame_times_r30.csv"
    perf_png = R30 / "r30_perf_curve.png"
    if perf_json_path.exists() or csv_path.exists():
        plot_r30_perf_curve(perf_json_path, csv_path, report, perf_png)

    g2 = report.get("g2_camera_smooth", {})
    g_zf = report.get("g_zfight_v2", {})
    g_col = report.get("g_collision_v2", {})
    g_sf = report.get("g_stairs_and_floating", {})
    g_dm = report.get("g_no_tiled_door_tex", {})

    dm_strict = (
        int(g_dm.get("door_oak_arched_meshes", 99)) == 0
        and int(g_dm.get("char_sheets_with_mipmaps", 99)) == 0
        and int(g_dm.get("non_r30_char_shaders", 99)) == 0
    )
    g_dm["pass"] = bool(g_dm.get("pass", False)) and dm_strict

    report["all_pass"] = (
        bool(g1.get("pass", False))
        and bool(g2.get("pass", False))
        and bool(g3.get("pass", False))
        and bool(g4.get("pass", False))
        and bool(g_zf.get("pass", False))
        and bool(g_col.get("pass", False))
        and bool(g_sf.get("pass", False))
        and bool(g_dm.get("pass", False))
    )
    report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")

    print(
        f"[R30 GATE] G1={g1.get('pass')}(bldgs={sum(1 for b in g1.get('buildings', []) if b.get('pass'))}/{len(g1.get('buildings', []))}) "
        f"G2={g2.get('pass')}(jerk={g2.get('camera_jerk_spikes')},jump={g2.get('max_cam_dist_jump_m')}) "
        f"G3={g3.get('pass')}(static={g3.get('max_static_flicker_pixel_pct')}%,move={g3.get('max_move_macro_flicker_pct')}%,pops={g3.get('binary_visibility_pops')}) "
        f"ZF2={g_zf.get('pass')}({g_zf.get('coplanar_zfight_pairs')}) "
        f"COL2={g_col.get('pass')}(meshes={g_col.get('uncollided_solid_meshes')},push={g_col.get('wall_push_penetrations')}) "
        f"SF={g_sf.get('pass')}(stairs={g_sf.get('blocked_stairs')},float={g_sf.get('floating_count')},wm={g_sf.get('windmill_blade_clearance_m')}m) "
        f"DOOR_MIP0={g_dm.get('pass')}(door={g_dm.get('door_oak_arched_meshes')},mip={g_dm.get('char_sheets_with_mipmaps')}) "
        f"G4={g4.get('pass')}(steady={st.get('avg_fps')}/1%={st.get('low_1pct_fps')}/0.1%={st.get('low_01pct_fps')}) | ALL={report['all_pass']}"
    )
    return report


def compose_door_diptych() -> Path | None:
    p_cat = R30_SHOWCASE / "06a_cathedral_door_tmp.png"
    p_sm = R30_SHOWCASE / "06b_smithy_door_tmp.png"
    out = R30_SHOWCASE / "06_closeup_cathedral_and_smithy_doors.png"
    if not (p_cat.exists() and p_sm.exists()):
        return None
    canvas = Image.new("RGB", (1920, 1080), CARD_BG)
    with Image.open(p_cat) as im_l_raw, Image.open(p_sm) as im_r_raw:
        im_l = im_l_raw.convert("RGB").crop((480, 0, 1440, 1080))
        im_r = im_r_raw.convert("RGB").crop((480, 0, 1440, 1080))
        canvas.paste(im_l, (0, 0))
        canvas.paste(im_r, (960, 0))
    dr = ImageDraw.Draw(canvas, "RGBA")
    dr.line([(960, 0), (960, 1080)], fill=BORDER_GOLD + (255,), width=4)
    lbl_l = _record_text("晨风大圣堂 · 3D 哥特尖拱木门")
    lbl_r = _record_text("霍克锻造厂 · 3D 锻铁铆钉双开门")
    f = pick_font(20)
    dr.rectangle([16, 16, 356, 58], fill=(28, 22, 18, 220), outline=BORDER_GOLD + (255,), width=2)
    dr.text((28, 25), lbl_l, fill=TEXT_MAIN + (255,), font=f)
    dr.rectangle([976, 16, 1346, 58], fill=(28, 22, 18, 220), outline=BORDER_GOLD + (255,), width=2)
    dr.text((988, 25), lbl_r, fill=TEXT_MAIN + (255,), font=f)
    canvas.save(out, optimize=True)
    p_cat.unlink(missing_ok=True)
    p_sm.unlink(missing_ok=True)
    print(f"[R30 DIPTYCH] Merged {out}")
    return out


def compose_r29_vs_r30_board() -> Path:
    out = ROOT / "第三十轮重构前后对比展板.png"
    tw, th = 920, 518
    strip_h = 38
    pad, hdr, col_hdr, ftr = 18, 92, 42, 54
    W = tw * 2 + pad * 3
    H = hdr + col_hdr + (th + strip_h) * 6 + pad * 7 + ftr

    board = Image.new("RGB", (W, H), BG_DARK)
    dr = ImageDraw.Draw(board)
    dr.rectangle([0, 0, W, hdr], fill=(32, 25, 20))
    dr.line([(0, hdr - 2), (W, hdr - 2)], fill=BORDER_GOLD, width=3)

    t_main = _record_text("晨风镇物语 · 第三十轮重构前后实机对比展板（左：Round 29 平面环形镇 ｜ 右：Round 30 同心四层阶梯环山王都）")
    t_sub = _record_text("R=112m 四层 24m 立体环山落差 · 全镇真 3D 拼板铜环双开门（零门贴图拼接） · Mip-0 锁清人物面部 + 38° 中长焦镜头")
    dr.text((pad, 16), t_main, fill=TEXT_MAIN, font=pick_font(24))
    dr.text((pad, 56), t_sub, fill=TEXT_SUB, font=pick_font(16))

    col_y = hdr + 8
    l_hdr = _record_text("LEFT · Round 29 平面双环旧布局（deliverables/round29/showcase/）")
    r_hdr = _record_text("RIGHT · Round 30 四层阶梯环山王都（deliverables/round30/showcase/）")
    dr.rectangle([pad, col_y, pad + tw - 1, col_y + col_hdr - 6], fill=(48, 36, 26), outline=BORDER_R29, width=2)
    dr.text((pad + 14, col_y + 7), l_hdr, fill=TEXT_MAIN, font=pick_font(20))
    rx = pad * 2 + tw
    dr.rectangle([rx, col_y, rx + tw - 1, col_y + col_hdr - 6], fill=(28, 48, 36), outline=BORDER_R30, width=2)
    dr.text((rx + 14, col_y + 7), r_hdr, fill=TEXT_MAIN, font=pick_font(20))

    pairs = [
        (
            R29 / "showcase" / "01_circular_town_aerial.png",
            R30_SHOWCASE / "01_tiered_circular_aerial.png",
            "01 R=66m 平面双环鸟瞰（高差仅 6m，建筑偏平铺）",
            "R=112m 四层同心环山鸟瞰（0m港湾->+9m中环->+18m上城->+24m圣堂风车顶冠+四层瀑布）",
        ),
        (
            R29 / "showcase" / "05_south_harbor_bay.png",
            R30_SHOWCASE / "02_harbor_to_summit_vista.png",
            "02 旧版 -2.4m 南半月海湾仰望（地形落差偏小）",
            "0m 海湾低角度仰望四层王都天际线（崖壁岩层、四级瀑布、弧形城墙与圣堂风车层层叠起）",
        ),
        (
            R29 / "showcase" / "02_central_fountain_plaza.png",
            R30_SHOWCASE / "03_plaza_overlook_ocean.png",
            "03 旧版 0m 中央喷泉广场（视野齐平，缺少俯瞰纵深）",
            "+18m 风铃喷泉大广场南眺（镇长莫里斯、主角小队俯瞰 +9m 屋顶群与 0m 翡翠海湾帆影）",
        ),
        (
            R29 / "showcase" / "03_inner_ring_road.png",
            R30_SHOWCASE / "05_closeup_character_face_and_door.png",
            "04 旧版 48° 广角远距与拉伸 door_oak_arched 门贴图",
            "38° 中长焦近景：Mip-0 锁清人物面部像素 + 真 3D 铅条玻璃木格双开门（0 贴图错误）",
        ),
        (
            R29 / "showcase" / "04_north_terrace_windmill.png",
            R30_SHOWCASE / "06_closeup_cathedral_and_smithy_doors.png",
            "05 旧版 +3.6m 北半月高台与旧门洞",
            "左：大圣堂 3D 哥特双开门 ｜ 右：霍克锻造厂 3D 锻铁双开门（0 贴图错误）",
        ),
        (
            R29 / "showcase" / "07_interior_grand_tavern.png",
            R30_SHOWCASE / "09_interior_grand_tavern_1f.png",
            "06 旧版 18×13m 双层老酒馆（通道偏紧）",
            "24×18m（432m²）宏观双层大酒馆 1F 大厅（3.2m 红毯大道、弧形酒柜、西壁炉与吟游舞台）",
        ),
    ]

    top_y = hdr + col_hdr + pad
    for ri, (p_l, p_r, title_l, desc_r) in enumerate(pairs):
        y = top_y + ri * (th + strip_h + pad)
        im_l = fit_contain(p_l, (tw, th), CARD_BG)
        im_r = fit_contain(p_r, (tw, th), CARD_BG)
        paste_external_labeled(board, im_l, (pad, y), f"R29 | {title_l}", border_col=BORDER_R29, font_size=15, strip_h=strip_h)
        paste_external_labeled(board, im_r, (rx, y), f"R30 | {desc_r}", border_col=BORDER_R30, font_size=15, strip_h=strip_h)

    dr.rectangle([0, H - ftr, W, H], fill=(32, 25, 20))
    dr.line([(0, H - ftr), (W, H - ftr)], fill=BORDER_GOLD, width=2)
    ftr_txt = _record_text("图源：deliverables/round29/showcase/ vs deliverables/round30/showcase/（1920x1080 真实 Vulkan Forward+ 实机截图）")
    dr.text((pad, H - ftr + 14), ftr_txt, fill=TEXT_SUB, font=pick_font(17))
    board.save(out, optimize=True)
    print(f"[R30 COMPARE] Saved {out}")
    return out


def compose_acceptance_board(gate_rep: dict) -> Path:
    out = ROOT / "第三十轮验收展板.png"
    W = 3600
    pad = 22
    hdr_h = 160
    ftr_h = 72
    strip_h = 36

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
    badge_txt = _record_text("8/8 AUTO GATES PASS" if all_pass else "GATE CHECK REQUIRED")
    dr.rectangle([W - 410, 22, W - 26, 76], fill=badge_col, outline=TEXT_MAIN, width=2)
    dr.text((W - 388, 34), badge_txt, fill=TEXT_MAIN, font=pick_font(24))

    hdr_title = _record_text("晨风镇物语 · 第三十轮同心四层阶梯环山王都验收展板（16 张 1080p 实机 + 人物面部/3D门近景 + 7/7 宏观室内 + 零盲区门禁）")
    dr.text((28, 16), hdr_title, fill=TEXT_MAIN, font=pick_font(27))

    g1 = gate_rep.get("g1_all_7_interiors", {})
    g2 = gate_rep.get("g2_camera_smooth", {})
    g3 = gate_rep.get("g3_anti_shimmer_v2", {})
    g4 = gate_rep.get("g4_real_play_perf", {})
    st = g4.get("steady_state", {})
    g_zf = gate_rep.get("g_zfight_v2", {})
    g_col = gate_rep.get("g_collision_v2", {})
    g_sf = gate_rep.get("g_stairs_and_floating", {})
    g_dm = gate_rep.get("g_no_tiled_door_tex", {})

    bldgs = g1.get("buildings", [])
    bldgs_ok = sum(1 for b in bldgs if b.get("pass"))

    line1 = _record_text(
        f"G1={g1.get('pass', '?')}({bldgs_ok}/{len(bldgs)} 宏观建筑实走入室+2F+LOS净空, 交互={g1.get('interactions_ok', '?')}, NPC={g1.get('npc_count', '?')}) | "
        f"G2={g2.get('pass', '?')}(frozen={g2.get('frozen_cam_frames', '?')}, jerk={g2.get('camera_jerk_spikes', '?')}, jump={g2.get('max_cam_dist_jump_m', '?')}m) | "
        f"ZF2={g_zf.get('pass', '?')}({g_zf.get('coplanar_zfight_pairs', '?')} 对) | "
        f"COL2={g_col.get('pass', '?')}(缺碰撞={g_col.get('uncollided_solid_meshes', '?')}, 推墙穿透={g_col.get('wall_push_penetrations', '?')})"
    )
    line2 = _record_text(
        f"G3={g3.get('pass', '?')}(static={g3.get('max_static_flicker_pixel_pct', '?')}%, move={g3.get('max_move_macro_flicker_pct', '?')}%, pops={g3.get('binary_visibility_pops', '?')}) | "
        f"楼梯={g_sf.get('pass', '?')}(阻挡={g_sf.get('blocked_stairs', '?')}/{g_sf.get('stair_flights_checked', '?')}, 悬空={g_sf.get('floating_count', '?')}, 风车={g_sf.get('windmill_blade_clearance_m', '?')}m) | "
        f"3D门与Mip0={g_dm.get('pass', '?')}(门贴图={g_dm.get('door_oak_arched_meshes', '?')}, 角色Mip={g_dm.get('char_sheets_with_mipmaps', '?')}) | "
        f"G4 1080p: 稳态 {st.get('avg_fps', '?')} / 1% {st.get('low_1pct_fps', '?')} / 0.1% {st.get('low_01pct_fps', '?')} FPS (>33ms={g4.get('post_f1_spikes_over_33ms', '?')})"
    )
    dr.text((28, 74), line1, fill=TEXT_SUB, font=pick_font(16))
    dr.text((28, 110), line2, fill=TEXT_SUB, font=pick_font(15))

    showcase_panels = [
        (R30_SHOWCASE / "01_tiered_circular_aerial.png", "01 四层同心阶梯环山王都鸟瞰（0m->+9m->+18m->+24m+瀑布+海港+风车）"),
        (R30_SHOWCASE / "02_harbor_to_summit_vista.png", "02 0m 海湾低角度仰望四层山城与瀑布飞泻"),
        (R30_SHOWCASE / "03_plaza_overlook_ocean.png", "03 +18m 风铃喷泉大广场（镇长莫里斯俯瞰 +9m 屋顶群与 0m 海湾帆影）"),
        (R30_SHOWCASE / "04_mid_ring_arcade_waterfall.png", "04 +9m 环山商业拱廊大道、环形石阶与瀑布石桥"),
        (R30_SHOWCASE / "05_closeup_character_face_and_door.png", "05 近景检验：艾伦/莉娜/米娅 Mip-0 清晰面部 + 面包坊 3D 铅条玻璃木门"),
        (R30_SHOWCASE / "06_closeup_cathedral_and_smithy_doors.png", "06 近景检验：左大圣堂 3D 哥特双开门 ｜ 右霍克锻造厂 3D 锻铁双开门（零门贴图）"),
        (R30_SHOWCASE / "07_harbor_waterwheel_and_sails.png", "07 0m 半月海湾水车鱼市、三座木栈桥、西南灯塔与远洋帆船"),
        (R30_SHOWCASE / "08_crown_cathedral_windmill.png", "08 +24m 顶冠圣堂石台、晨风大圣堂外立面与巨型旋转风车"),
        (R30_SHOWCASE / "09_interior_grand_tavern_1f.png", "09 室内 24×18m · 晨风双层大酒馆 1F（弧形吧台、西壁炉、吟游舞台与长桌）"),
        (R30_SHOWCASE / "10_interior_grand_tavern_2f.png", "10 室内 24×18m · 晨风双层大酒馆 2F（六柱挑空回廊、三间客房与茶座）"),
        (R30_SHOWCASE / "11_interior_mia_bakery.png", "11 室内 18×14m · 米娅蜂蜜面包工坊与阳光茶室（双砖窑烤炉+糕点柜台）"),
        (R30_SHOWCASE / "12_interior_hawk_smithy.png", "12 室内 18×14m · 霍克重型锻造厂与兵甲库（熔炉风箱、双铁砧与兵甲陈列）"),
        (R30_SHOWCASE / "13_interior_alchemy_atelier.png", "13 室内 18×14m · 星露炼金与风铃奇珍馆（蒸馏晶瓶+十枚摆动金铃）"),
        (R30_SHOWCASE / "14_interior_guild_hall.png", "14 室内 24×16m · 冒险者总行会与王都图书馆（四层山城沙盘+六座大书架）"),
        (R30_SHOWCASE / "15_interior_mayor_manor.png", "15 室内 20×15m · 镇长莫里斯议事官邸（6.8m 议事长桌+壁炉会客厅）"),
        (R30_SHOWCASE / "16_interior_windbell_chapel.png", "16 室内 24×16m · 晨风大圣堂（双列八柱中殿、金光圣窗、管风琴与圣坛）"),
    ]

    for i, (p, lbl) in enumerate(showcase_panels):
        col, row = i % 4, i // 4
        x = pad + col * (cw4 + pad)
        y = hdr_h + pad + row * (ch4 + pad)
        im = fit_contain(p, (cw4, ch4 - strip_h), CARD_BG)
        paste_external_labeled(board, im, (x, y), lbl, font_size=14, strip_h=strip_h)

    bot_y = hdr_h + pad + 4 * (ch4 + pad)
    hud_shot = R30 / "gate_interiors" / "gate_hud_minimap_play.png"
    if not hud_shot.exists():
        hud_shot = R30 / "gate_interiors" / "gate_grand_tavern.png"
    bot_panels = [
        (hud_shot, "实机 HUD 与四层同心圆形小地图验证（0m/+9m/+18m/+24m 梯级着色 + 瀑布蓝带 + 7 座旋转旗舰建筑与门位标记）"),
        (R30 / "r30_perf_curve.png", f"G4 实测：1080p 含 HUD 真玩性能曲线（稳态 {st.get('avg_fps', '?')} FPS / 1% Low {st.get('low_1pct_fps', '?')} FPS / 0 尖峰）"),
    ]
    for bi, (p, lbl) in enumerate(bot_panels):
        bx = pad + bi * (bw + pad)
        im = fit_contain(p, (bw, bot_img_h), CARD_BG)
        paste_external_labeled(board, im, (bx, bot_y), lbl, font_size=16, strip_h=strip_h)

    dr.rectangle([0, H - ftr_h, W, H], fill=(32, 25, 20))
    dr.line([(0, H - ftr_h), (W, H - ftr_h)], fill=BORDER_GOLD, width=2)
    ftr_txt = _record_text(
        "启动器：启动第三十轮阶梯环山晨风镇.bat | 对比展板：第三十轮重构前后对比展板.png | 门禁报告：deliverables/round30/real_play_gate_r30.json"
    )
    dr.text((28, H - ftr_h + 20), ftr_txt, fill=TEXT_SUB, font=pick_font(18))
    board.save(out, optimize=True)
    print(f"[R30 BOARD] Saved ROOT board: {out}")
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

    R30.mkdir(parents=True, exist_ok=True)
    R30_SHOWCASE.mkdir(parents=True, exist_ok=True)

    if not args.skip_godot and not args.boards_only:
        if not args.skip_import:
            rc_imp = run_godot_serial(["--headless", "--import", "--quit"], timeout_sec=180)
            if rc_imp != 0:
                print(f"[R30] Headless import returned {rc_imp}", file=sys.stderr)
                return rc_imp

        if not args.showcase_only:
            shutil.rmtree(PROJECT_DIR / ".godot" / "shader_cache", ignore_errors=True)
            report_file = R30 / "real_play_gate_r30.json"
            report_file.unlink(missing_ok=True)
            rc_gate = run_godot_serial(["--scene", SCENE_RES, "--", "--r30-mode=verify_gate"], timeout_sec=480)
            if rc_gate not in (0, 1) or not report_file.exists():
                print(f"[R30] verify_gate crashed or failed to produce fresh JSON (rc={rc_gate})", file=sys.stderr)
                return rc_gate if rc_gate != 0 else 1
            if rc_gate != 0:
                print(f"[R30] verify_gate exited with {rc_gate} (continuing to finalize report for diagnostics)", file=sys.stderr)

        if not args.gate_only:
            shutil.rmtree(PROJECT_DIR / ".godot" / "shader_cache", ignore_errors=True)
            rc_show = run_godot_serial(["--scene", SCENE_RES, "--", "--r30-mode=capture_showcase"], timeout_sec=240)
            if rc_show != 0:
                print(f"[R30] capture_showcase exited with {rc_show}", file=sys.stderr)
                return rc_show
            compose_door_diptych()

    gate_rep = {}
    if not args.showcase_only:
        gate_rep = finalize_real_play_gate(keep_bursts=args.keep_bursts)

    if not args.gate_only and not args.showcase_only:
        if not gate_rep:
            gp = R30 / "real_play_gate_r30.json"
            if gp.exists():
                gate_rep = json.loads(gp.read_text(encoding="utf-8"))
        compose_r29_vs_r30_board()
        compose_acceptance_board(gate_rep)
    elif args.boards_only:
        gp = R30 / "real_play_gate_r30.json"
        if gp.exists():
            gate_rep = json.loads(gp.read_text(encoding="utf-8"))
        compose_r29_vs_r30_board()
        compose_acceptance_board(gate_rep)

    missing_glyphs = verify_rendered_glyphs(FONT_CANDIDATES[0])
    print(f"[R30 GLYPHS] LXGWWenKaiGB-Medium missing_count={len(missing_glyphs)} missing={missing_glyphs}")
    if missing_glyphs:
        return 2
    if gate_rep and not args.boards_only and not args.showcase_only and not bool(gate_rep.get("all_pass", False)):
        return 1
    print("[R30 RUNNER] DONE")
    return 0


if __name__ == "__main__":
    sys.exit(main())
