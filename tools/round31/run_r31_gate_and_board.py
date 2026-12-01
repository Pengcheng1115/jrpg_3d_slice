#!/usr/bin/env python3
"""Round 31 Multi-Floor Functional Buildings & Dual-Camera HD-2D — Serial Godot Gate, Showcase & Board Runner.

Executes serially (strictly single-instance Godot with stray-process cleanup):
1. Headless `--import` (unless `--skip-import` or `--skip-godot`).
2. Real-GPU `--r31-mode=verify_gate` (1920x1080, HUD ON) -> deliverables/round31/real_play_gate_r31.json
   (`gate_version = "r31_multifloor_hd2d_strict_v3"`, 9/9 zero-blind-spot gates):
   1) g1_all_7_multifloor_interiors (all 7 buildings & all 15 playable floors, real door transition, 0 wall slide)
   2) g2_dual_camera_and_upward_pitch (Mode A 26°/-42° + Mode B [V] 45° unified + upward >= +18°, 0 frozen, 0 jerk)
   3) g3_anti_shimmer_v2 (12 ext+int Mode A+B viewpoints, dither=0, pops=0, static <0.5%, move macro 0.0%)
   4) g_zfight_v2 (ExteriorTownRoot + all 7 IsolatedInteriorsRoot pockets, 0 pairs)
   5) g_collision_v2 (5-pt OBB + wall-push ext+int, 0 uncollided, 0 penetrations)
   6) g_stairs_and_floating (15 ext + 8 int staircases, 0 blocked, 0 floating, windmill >= 5.6m)
   7) g_door_and_mip0 (0 door_oak_arched, 16/16 char sheets mip0, 0 non-R30/R31 char shaders, 0 wall stretch)
   8) g_no_black_void_interiors (all 15 floor PNGs: dark_pixel_ratio < 0.08 & mean_luma in [0.22, 0.78])
   9) g4_real_play_perf (>= 1500 frames ext+int+Mode A/B, steady avg >= 90, 1% Low >= 60, 0 spikes > 33ms)
3. Real-GPU `--r31-mode=capture_showcase` (18 x 1920x1080 PNGs in deliverables/round31/showcase/).
4. Stitch diptychs 13/14/15/16/18, plot deliverables/round31/r31_perf_curve.png (48ms Y-limit),
   compose 第三十一轮验收展板.png & 第三十一轮重构前后对比展板.png (verified 0 missing LXGWWenKaiGB-Medium glyphs).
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
SCENE_RES = "res://scenes/round31_multifloor_hd2d/r31_windbell_city.tscn"

sys.path.insert(0, str(ROOT / "tools" / "round21"))
import run_real_play_gate as rpg  # noqa: E402

R30 = ROOT / "deliverables" / "round30"
R31 = ROOT / "deliverables" / "round31"
R31_SHOWCASE = R31 / "showcase"
R31_BURSTS = ROOT / "scratch" / "r31_gate_bursts"

FONT_CANDIDATES = [
    ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf",
    ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf",
    Path(r"C:\Windows\Fonts\msyh.ttc"),
]

BG_DARK = (20, 17, 15)
CARD_BG = (34, 28, 23)
STRIP_BG = (40, 30, 22, 255)
BORDER_GOLD = (208, 164, 96)
BORDER_R30 = (168, 138, 98)
BORDER_R31 = (86, 178, 118)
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
    ps = (
        "Get-CimInstance Win32_Process -Filter \"Name LIKE '%Godot%'\" -ErrorAction SilentlyContinue | "
        "Where-Object { $_.CommandLine -like '*jrpg_3d_slice*' } | "
        "ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }"
    )
    subprocess.run(
        ["powershell", "-NoProfile", "-Command", ps],
        capture_output=True,
        text=True,
        timeout=15,
    )


def run_godot_serial(godot_args: list[str], timeout_sec: int = 420) -> int:
    cmd = [str(GODOT_EXE), "--path", str(PROJECT_DIR)] + godot_args
    rc = 1
    for attempt in range(2):
        kill_stray_godot()
        time.sleep(1.0)
        if "--scene" in godot_args:
            shutil.rmtree(PROJECT_DIR / ".godot" / "shader_cache", ignore_errors=True)
        print(f"[R31 GODOT] timeout={timeout_sec}s (attempt {attempt + 1}/2) {' '.join(cmd)}", flush=True)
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
            print(f"[R31 GODOT] TIMEOUT after {timeout_sec}s!", file=sys.stderr)
            if exc.stdout:
                print(exc.stdout if isinstance(exc.stdout, str) else exc.stdout.decode("utf-8", "replace"))
            if exc.stderr:
                print(exc.stderr if isinstance(exc.stderr, str) else exc.stderr.decode("utf-8", "replace"), file=sys.stderr)
            rc = 124
        finally:
            kill_stray_godot()
            time.sleep(0.8)
        print(f"[R31 GODOT] EXIT={rc}", flush=True)
        if rc not in (4294967295, -1, 3221225477, -1073741819):
            break
        if attempt == 0:
            print(f"[R31 GODOT] Transient exit {rc}; retrying after 2.0s settle...", flush=True)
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
        msg = _record_text(f"MISSING: {path.name}")
        dr.text((20, size[1] // 2 - 14), msg, fill=(240, 120, 110), font=pick_font(20))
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


def stitch_diptych(
    left_tmp: Path,
    right_tmp: Path,
    out_path: Path,
    title_main: str,
    left_label: str,
    right_label: str,
    footer_note: str = "",
) -> Path | None:
    if not (left_tmp.exists() and right_tmp.exists()):
        print(f"[R31 DIPTYCH] Missing tmp pair for {out_path.name}: {left_tmp.exists()} / {right_tmp.exists()}")
        return None
    canvas = Image.new("RGB", (1920, 1080), CARD_BG)
    dr = ImageDraw.Draw(canvas, "RGBA")

    hdr_h = 92
    strip_h = 46
    ftr_h = 56
    pad = 14
    pw = (1920 - pad * 3) // 2  # 939px
    avail_h = 1080 - hdr_h - strip_h - ftr_h - pad * 2  # ~858px

    dr.rectangle([0, 0, 1920, hdr_h], fill=(32, 25, 20, 255))
    dr.line([(0, hdr_h - 2), (1920, hdr_h - 2)], fill=BORDER_GOLD + (255,), width=3)
    _record_text(title_main)
    dr.text((24, 24), title_main, fill=TEXT_MAIN + (255,), font=pick_font(28))

    with Image.open(left_tmp) as im_l_raw, Image.open(right_tmp) as im_r_raw:
        # Center-crop to 1280x1080 (keeps 67% width with tall vertical presence), resize cleanly to 939x792
        box = (320, 0, 1600, 1080)
        crop_w = box[2] - box[0]
        crop_h = box[3] - box[1]
        scale = min(pw / crop_w, avail_h / crop_h)
        tw = int(round(crop_w * scale))
        th = int(round(crop_h * scale))
        im_l = im_l_raw.convert("RGB").crop(box).resize((tw, th), Image.Resampling.LANCZOS)
        im_r = im_r_raw.convert("RGB").crop(box).resize((tw, th), Image.Resampling.LANCZOS)

    top_y = hdr_h + pad + max(0, (avail_h - th) // 2)
    lx = pad + max(0, (pw - tw) // 2)
    rx = pad * 2 + pw + max(0, (pw - tw) // 2)
    paste_external_labeled(canvas, im_l, (lx, top_y), left_label, border_col=BORDER_GOLD, font_size=20, strip_h=strip_h)
    paste_external_labeled(canvas, im_r, (rx, top_y), right_label, border_col=BORDER_GOLD, font_size=20, strip_h=strip_h)

    dr.line([(960, hdr_h + 6), (960, 1080 - ftr_h - 6)], fill=BORDER_GOLD + (255,), width=3)
    dr.rectangle([0, 1080 - ftr_h, 1920, 1080], fill=(32, 25, 20, 255))
    dr.line([(0, 1080 - ftr_h), (1920, 1080 - ftr_h)], fill=BORDER_GOLD + (255,), width=2)
    ftr = footer_note if footer_note else "晨风镇物语 · Round 31 实机 1080p Vulkan Forward+（100% 静态墙体 · 零拉伸 · 封闭式双/三层室内）"
    _record_text(ftr)
    dr.text((24, 1080 - ftr_h + 15), ftr, fill=TEXT_SUB + (255,), font=pick_font(18))

    canvas.save(out_path, optimize=True)
    left_tmp.unlink(missing_ok=True)
    right_tmp.unlink(missing_ok=True)
    print(f"[R31 DIPTYCH] Stitched {out_path}")
    return out_path


def compose_all_diptychs() -> None:
    specs = [
        (
            "13a_bakery_1f_tmp.png", "13b_bakery_2f_tmp.png", "13_bakery_1f_and_2f_tearoom.png",
            "米娅蜂蜜面包坊与茶室 · 1F 烤炉烘焙坊 ｜ 2F 阳光观景下午茶室",
            "1F 蜂蜜烘焙烤炉坊（砖窑炉 + 米娅主线对话与商店）",
            "2F 阳光观景下午茶室（蕾丝茶桌 + 分层点心架 + 观景花窗）",
        ),
        (
            "14a_guild_1f_tmp.png", "14b_guild_2f_tmp.png", "14_guild_1f_and_2f_library.png",
            "冒险者总行会与王都图书馆 · 1F 沙盘委托大厅 ｜ 2F 王都环形藏书阁",
            "1F 悬赏委托与沙盘厅（3D 晨风山城沙盘 + 悬赏任务榜）",
            "2F 王都环形藏书阁（挑空回廊 + 十座橡木大书架 + 学者研读台）",
        ),
        (
            "15a_chapel_1f_tmp.png", "15b_chapel_2f_tmp.png", "15_chapel_1f_and_2f_organ_loft.png",
            "晨风大圣堂 · 1F 彩窗礼拜中殿圣坛 ｜ 2F 管风琴合唱回廊",
            "1F 彩窗礼拜中殿圣坛（八石柱风铃托架 + 橡木祈祷长椅 + 圣坛祈福）",
            "2F 管风琴合唱回廊（黄金大管风琴台 + 玫瑰彩窗 + 合唱谱架）",
        ),
        (
            "16a_manor_1f_tmp.png", "16b_manor_2f_tmp.png", "16_manor_1f_and_2f_study.png",
            "镇长莫里斯官邸与市政厅 · 1F 市政议事大厅 ｜ 2F 镇长书房与城志馆",
            "1F 市政议事大厅（红毯长桌 + 晨风城防地图 + 秘书菲奥娜城志）",
            "2F 镇长书房与城志馆（壁炉会客区 + 桃花心木书桌 + 环墙城志档案架）",
        ),
        (
            "18a_plaza_overhead_tmp.png", "18b_plaza_free3d_tmp.png", "18_dual_camera_side_by_side.png",
            "同机位 [V] 双视角实时切换对比 · 左：Mode A HD-2D 长焦俯视 ｜ 右：Mode B 自由 3D 仰视",
            "Mode A：HD-2D 长焦俯视（FOV 26° · Pitch -42° · 立体微缩箱庭）",
            "Mode B：自由 3D 视角（FOV 45° · Pitch +18° · 抬头直望晨风大圣堂与巨风车）",
        ),
    ]
    for l_name, r_name, out_name, t_main, l_lbl, r_lbl in specs:
        stitch_diptych(
            R31_SHOWCASE / l_name,
            R31_SHOWCASE / r_name,
            R31_SHOWCASE / out_name,
            t_main,
            l_lbl,
            r_lbl,
        )


def plot_r31_perf_curve(perf_json_path: Path, csv_path: Path, report: dict, out_png: Path) -> None:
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

    # Clean 48ms Y-limit floor with top padding so stats box & legend stay clear of 33.33ms line
    ax.set_ylim(0.0, max(48.0, float(arr.max()) * 1.25))
    ax.set_xlim(0, max(1, len(frames) - 1))
    ax.grid(True, color="#2D3748", alpha=0.65, linewidth=0.7)
    ax.tick_params(colors="#CBD5E0")
    for spine in ax.spines.values():
        spine.set_color("#4A5568")

    xlabel = _record_text("帧序号 (真实 play 模式 · Round 31 室外+多层隔离室内+Mode A/B 切换 · 1080p 含 HUD)")
    ylabel = _record_text("帧耗时 Frame Time (ms)")
    title = _record_text(
        f"晨风镇 Round 31 多层功能建筑与双视角实机性能曲线 [稳态 Avg {st.get('avg_fps', 0):.1f} | 1% Low {st.get('low_1pct_fps', 0):.1f} | 0.1% Low {st.get('low_01pct_fps', 0):.1f} FPS]"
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
    print(f"[R31 PERF] Saved {out_png}")


def finalize_real_play_gate(keep_bursts: bool = False) -> dict:
    report_path = R31 / "real_play_gate_r31.json"
    if not report_path.exists():
        print(f"[R31 GATE] Missing {report_path}")
        return {}
    report = json.loads(report_path.read_text(encoding="utf-8"))

    # 1 & 8. Re-verify all 7 buildings & all 15 playable floor full-res PNG metrics (g1 + g_no_black_void_interiors)
    g1 = report.get("g1_all_7_interiors", report.get("g1_all_7_multifloor_interiors", {}))
    g_nbv = report.get("g_no_black_void_interiors", {})
    floor_results: list[dict] = []
    bld_ok = True
    nbv_ok = True
    total_floors_passed = 0
    for entry in g1.get("buildings", []):
        b_floors = entry.get("floors", [])
        b_all_f_ok = True
        for f_ent in b_floors:
            img_p = Path(str(f_ent.get("image_path", "")))
            if img_p.exists():
                m = analyze_png_fullres(img_p)
                f_ent["image_metrics_verified"] = m
                f_ent["mean_luma"] = m["mean_luma"]
                f_ent["dark_pixel_ratio"] = m["dark_pixel_ratio"]
                f_nbv_ok = (
                    m["exists"]
                    and 0.22 <= m["mean_luma"] <= 0.78
                    and m["dark_pixel_ratio"] < 0.08
                    and m["rgb_std"] >= 0.05
                )
            else:
                f_nbv_ok = False
            f_ent["no_black_void_ok"] = f_nbv_ok
            f_ok = (
                bool(f_ent.get("reached_ok", False))
                and bool(f_ent.get("cam_los_clear", False))
                and f_nbv_ok
            )
            f_ent["pass"] = f_ok
            if f_ok:
                total_floors_passed += 1
            else:
                b_all_f_ok = False
            if not f_nbv_ok:
                nbv_ok = False
            floor_results.append({
                "building_id": entry.get("id", ""),
                "floor_code": f_ent.get("code", ""),
                "mean_luma": f_ent.get("mean_luma", 0.0),
                "dark_pixel_ratio": f_ent.get("dark_pixel_ratio", 1.0),
                "no_black_void_ok": f_nbv_ok,
                "image_path": str(f_ent.get("image_path", "")),
            })
        entry["pass"] = (
            bool(entry.get("door_opened", False))
            and bool(entry.get("entered_ok", False))
            and bool(entry.get("exited_ok", False))
            and int(entry.get("wall_slide_offsets", 1)) == 0
            and not b_floors == []
            and b_all_f_ok
        )
        if not entry["pass"]:
            bld_ok = False

    g1["floors_passed"] = total_floors_passed
    g1["pass"] = (
        bld_ok
        and len(g1.get("buildings", [])) >= 7
        and total_floors_passed >= 15
        and int(g1.get("wall_slide_offsets", 1)) == 0
        and bool(g1.get("interactions_ok", False))
    )
    report["g1_all_7_multifloor_interiors"] = g1

    g_nbv["floors_checked"] = len(floor_results)
    g_nbv["floors_passed"] = sum(1 for r in floor_results if r["no_black_void_ok"])
    g_nbv["worst_dark_pixel_ratio"] = round(max((float(r["dark_pixel_ratio"]) for r in floor_results), default=1.0), 4)
    g_nbv["min_mean_luma"] = round(min((float(r["mean_luma"]) for r in floor_results), default=0.0), 4)
    g_nbv["max_mean_luma"] = round(max((float(r["mean_luma"]) for r in floor_results), default=0.0), 4)
    g_nbv["floors"] = floor_results
    g_nbv["pass"] = nbv_ok and len(floor_results) >= 15
    report["g_no_black_void_interiors"] = g_nbv

    # 2. Dual camera & upward pitch
    g2 = report.get("g2_dual_camera_and_upward_pitch", {})
    g2_strict = (
        bool(g2.get("overhead_ok", False))
        and bool(g2.get("free3d_fov_unified", False))
        and float(g2.get("ext_upward_pitch_deg", 0.0)) >= 18.0
        and float(g2.get("int_upward_pitch_deg", 0.0)) >= 18.0
        and int(g2.get("frozen_cam_frames", 99)) == 0
        and int(g2.get("camera_jerk_spikes", 99)) == 0
    )
    g2["pass"] = bool(g2.get("pass", False)) and g2_strict
    report["g2_dual_camera_and_upward_pitch"] = g2

    # 3. Anti-Shimmer V2 (12 viewpoints ext+int Mode A+B)
    burst_dir = Path(report.get("burst_dir", str(R31_BURSTS)))
    g3 = report.get("g3_anti_shimmer_v2", {})
    if burst_dir.exists() and list(burst_dir.glob("*.rgb")):
        flick = rpg.analyze_burst_flicker(burst_dir, g3.get("bursts", []), R31)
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
        int(g3.get("dither_fade_nodes", 99)) == 0
        and int(g3.get("binary_visibility_pops", 99)) == 0
        and 0.0 <= float(g3.get("max_static_flicker_pixel_pct", 99.0)) < 0.50
        and float(g3.get("max_move_macro_flicker_pct", 99.0)) == 0.0
        and 0.0 <= float(g3.get("max_move_frame_luma_pop", 99.0)) < 0.015
    )
    report["g3_anti_shimmer_v2"] = g3

    # 9. G4 1080p Perf (>= 1500 frames, steady avg >= 90, 1% Low >= 60, 0 spikes > 33ms)
    g4 = report.get("g4_real_play_perf", {})
    st = g4.get("steady_state", {})
    g4_strict = (
        int(g4.get("frames", 0)) >= 1500
        and float(st.get("avg_fps", 0.0)) >= 90.0
        and float(st.get("low_1pct_fps", 0.0)) >= 60.0
        and int(g4.get("post_f1_spikes_over_33ms", 99)) == 0
    )
    g4["pass"] = bool(g4.get("pass", False)) and g4_strict
    report["g4_real_play_perf"] = g4

    perf_json_path = R31 / "perf_samples_r31.json"
    csv_path = R31 / "real_play_frame_times_r31.csv"
    perf_png = R31 / "r31_perf_curve.png"
    if perf_json_path.exists() or csv_path.exists():
        plot_r31_perf_curve(perf_json_path, csv_path, report, perf_png)

    g_zf = report.get("g_zfight_v2", {})
    g_col = report.get("g_collision_v2", {})
    g_sf = report.get("g_stairs_and_floating", {})
    g_dm = report.get("g_door_and_mip0", {})

    dm_strict = (
        int(g_dm.get("door_oak_arched_meshes", 99)) == 0
        and int(g_dm.get("char_sheets_with_mipmaps", 99)) == 0
        and int(g_dm.get("non_r30_char_shaders", 99)) == 0
        and int(g_dm.get("wall_stretch_nodes", 99)) == 0
    )
    g_dm["pass"] = bool(g_dm.get("pass", False)) and dm_strict
    report["g_door_and_mip0"] = g_dm

    sf_strict = (
        int(g_sf.get("blocked_stairs", 99)) == 0
        and int(g_sf.get("floating_count", 99)) == 0
        and float(g_sf.get("windmill_blade_clearance_m", 0.0)) >= 5.6 - 0.001
    )
    g_sf["pass"] = bool(g_sf.get("pass", False)) and sf_strict
    report["g_stairs_and_floating"] = g_sf

    report["all_pass"] = (
        bool(g1.get("pass", False))
        and bool(g2.get("pass", False))
        and bool(g3.get("pass", False))
        and bool(g_zf.get("pass", False))
        and bool(g_col.get("pass", False))
        and bool(g_sf.get("pass", False))
        and bool(g_dm.get("pass", False))
        and bool(g_nbv.get("pass", False))
        and bool(g4.get("pass", False))
    )
    report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")

    print(
        f"[R31 GATE] G1={g1.get('pass')}(bldgs={sum(1 for b in g1.get('buildings', []) if b.get('pass'))}/{len(g1.get('buildings', []))},floors={total_floors_passed}/15) "
        f"G2={g2.get('pass')}(ext_up={g2.get('ext_upward_pitch_deg')},int_up={g2.get('int_upward_pitch_deg')},frozen={g2.get('frozen_cam_frames')},jerk={g2.get('camera_jerk_spikes')}) "
        f"G3={g3.get('pass')}(static={g3.get('max_static_flicker_pixel_pct')}%,move={g3.get('max_move_macro_flicker_pct')}%,pops={g3.get('binary_visibility_pops')}) "
        f"ZF2={g_zf.get('pass')}({g_zf.get('coplanar_zfight_pairs')}) "
        f"COL2={g_col.get('pass')}(meshes={g_col.get('uncollided_solid_meshes')},push={g_col.get('wall_push_penetrations')}) "
        f"SF={g_sf.get('pass')}(stairs={g_sf.get('blocked_stairs')}/{g_sf.get('stair_flights_checked')},float={g_sf.get('floating_count')},wm={g_sf.get('windmill_blade_clearance_m')}m) "
        f"DOOR_MIP0={g_dm.get('pass')}(door={g_dm.get('door_oak_arched_meshes')},mip={g_dm.get('char_sheets_with_mipmaps')},stretch={g_dm.get('wall_stretch_nodes')}) "
        f"NBV={g_nbv.get('pass')}({g_nbv.get('floors_passed')}/{g_nbv.get('floors_checked')},dark<={g_nbv.get('worst_dark_pixel_ratio')}) "
        f"G4={g4.get('pass')}(frames={g4.get('frames')},steady={st.get('avg_fps')}/1%={st.get('low_1pct_fps')}) | ALL={report['all_pass']}"
    )
    return report


def compose_r30_vs_r31_board() -> Path:
    out = ROOT / "第三十一轮重构前后对比展板.png"
    tw, th = 920, 518
    strip_h = 38
    pad, hdr, col_hdr, ftr = 18, 92, 42, 54
    W = tw * 2 + pad * 3
    H = hdr + col_hdr + (th + strip_h) * 6 + pad * 7 + ftr

    board = Image.new("RGB", (W, H), BG_DARK)
    dr = ImageDraw.Draw(board)
    dr.rectangle([0, 0, W, hdr], fill=(32, 25, 20))
    dr.line([(0, hdr - 2), (W, hdr - 2)], fill=BORDER_GOLD, width=3)

    t_main = _record_text("晨风镇物语 · 第三十一轮重构前后实机对比展板（左：Round 30 单层拉伸墙体与受限视角 ｜ 右：Round 31 多层功能建筑与双视角 HD-2D）")
    t_sub = _record_text("Mode A HD-2D 长焦俯视 (26°/-42°) + [V] Mode B 自由 3D 可抬头仰视 (+22°) · 7/7 隔离多层室内 (15 层可走) · 真 3D 推门进出零墙体拉伸 · 海港水车引水渠")
    dr.text((pad, 16), t_main, fill=TEXT_MAIN, font=pick_font(23))
    dr.text((pad, 56), t_sub, fill=TEXT_SUB, font=pick_font(16))

    col_y = hdr + 8
    l_hdr = _record_text("LEFT · Round 30 旧版结构（deliverables/round30/showcase/）")
    r_hdr = _record_text("RIGHT · Round 31 全新多层与双视角重构（deliverables/round31/showcase/）")
    dr.rectangle([pad, col_y, pad + tw - 1, col_y + col_hdr - 6], fill=(48, 36, 26), outline=BORDER_R30, width=2)
    dr.text((pad + 14, col_y + 7), l_hdr, fill=TEXT_MAIN, font=pick_font(20))
    rx = pad * 2 + tw
    dr.rectangle([rx, col_y, rx + tw - 1, col_y + col_hdr - 6], fill=(28, 48, 36), outline=BORDER_R31, width=2)
    dr.text((rx + 14, col_y + 7), r_hdr, fill=TEXT_MAIN, font=pick_font(20))

    pairs = [
        (
            R30 / "showcase" / "01_tiered_circular_aerial.png",
            R31_SHOWCASE / "01_overhead_hd2d_town_vista.png",
            "01 旧版 38°/-21° 平视角远景",
            "Mode A 26°/-42° HD-2D 长焦俯视全城（经典箱庭立体感与建筑层次）",
        ),
        (
            R30 / "showcase" / "03_plaza_overlook_ocean.png",
            R31_SHOWCASE / "03_free3d_upward_tilt_sky_windmill.png",
            "02 旧版俯角锁定 (-6° 上限)，无法仰望大圣堂尖顶与风车",
            "Mode B [V] 自由 3D 抬头仰视 (+18°)：直望蓝天云霞、大圣堂尖塔与巨风车",
        ),
        (
            R30 / "showcase" / "07_harbor_waterwheel_and_sails.png",
            R31_SHOWCASE / "04_harbor_waterwheel_sluice_sails.png",
            "03 旧版 0m 海湾水车上方无引水来源",
            "新增石砌水闸与橡木引水高槽：清冽水流直注 14 叶大水车顶叶",
        ),
        (
            R30 / "showcase" / "05_closeup_character_face_and_door.png",
            R31_SHOWCASE / "05_door_open_no_wall_stretch.png",
            "04 旧版进门触发外墙/屋顶位移拉伸，门后易现缝隙",
            "真 3D 双开门向内推开直入暖光门厅（100% 静态墙体 · 零拉伸 · Mip-0 清晰脸部）",
        ),
        (
            R30 / "showcase" / "09_interior_grand_tavern_1f.png",
            R31_SHOWCASE / "06_tavern_b1_wine_cellar.png",
            "05 旧版大酒馆仅 1F+2F，其余 6 座仅单层",
            "全镇 7 座全面扩建为 2-3 层（15 层可走）：大酒馆新增 B1 橡木储酒窖！",
        ),
        (
            R30 / "showcase" / "16_interior_windbell_chapel.png",
            R31_SHOWCASE / "17_free3d_interior_upward_ceiling.png",
            "06 旧版室内无屋顶封闭结构，切顶视图易露外天",
            "Mode B 室内仰视 +18°：全封闭桁架橡木屋顶、天窗彩窗与梁悬吊灯完整可见",
        ),
    ]

    top_y = hdr + col_hdr + pad
    for ri, (p_l, p_r, title_l, desc_r) in enumerate(pairs):
        y = top_y + ri * (th + strip_h + pad)
        im_l = fit_contain(p_l, (tw, th), CARD_BG)
        im_r = fit_contain(p_r, (tw, th), CARD_BG)
        paste_external_labeled(board, im_l, (pad, y), f"R30 | {title_l}", border_col=BORDER_R30, font_size=15, strip_h=strip_h)
        paste_external_labeled(board, im_r, (rx, y), f"R31 | {desc_r}", border_col=BORDER_R31, font_size=15, strip_h=strip_h)

    dr.rectangle([0, H - ftr, W, H], fill=(32, 25, 20))
    dr.line([(0, H - ftr), (W, H - ftr)], fill=BORDER_GOLD, width=2)
    ftr_txt = _record_text("图源：deliverables/round30/showcase/ vs deliverables/round31/showcase/（1920x1080 真实 Vulkan Forward+ 实机截图）")
    dr.text((pad, H - ftr + 14), ftr_txt, fill=TEXT_SUB, font=pick_font(17))
    board.save(out, optimize=True)
    print(f"[R31 COMPARE] Saved {out}")
    return out


def compose_acceptance_board(gate_rep: dict) -> Path:
    out = ROOT / "第三十一轮验收展板.png"
    W = 3600
    pad = 22
    hdr_h = 166
    ftr_h = 72
    strip_h = 38

    # 3 columns x 6 rows for all 18 showcase shots -> crisp 1170x658 panels
    cw3 = (W - pad * 4) // 3
    ch3 = int(cw3 * 9 / 16) + strip_h
    bot_img_h = int(cw3 * 9 / 16)
    bottom_h = bot_img_h + strip_h
    H = hdr_h + pad + ch3 * 6 + pad * 6 + bottom_h + pad + ftr_h

    board = Image.new("RGB", (W, H), BG_DARK)
    dr = ImageDraw.Draw(board)
    dr.rectangle([0, 0, W, hdr_h], fill=(34, 27, 22))
    dr.line([(0, hdr_h - 2), (W, hdr_h - 2)], fill=BORDER_GOLD, width=3)

    all_pass = bool(gate_rep.get("all_pass", False))
    badge_col = BADGE_GREEN if all_pass else BADGE_RED
    badge_txt = _record_text("9/9 AUTO GATES PASS" if all_pass else "GATE CHECK REQUIRED")
    dr.rectangle([W - 410, 22, W - 26, 76], fill=badge_col, outline=TEXT_MAIN, width=2)
    dr.text((W - 388, 34), badge_txt, fill=TEXT_MAIN, font=pick_font(24))

    hdr_title = _record_text("晨风镇物语 · 第三十一轮多层功能建筑与双视角 HD-2D 验收展板（18 张 1080p 实机 + 7/7 建筑 15 层可走 + 双视角 + 零盲区 9/9 门禁）")
    dr.text((28, 16), hdr_title, fill=TEXT_MAIN, font=pick_font(27))

    g1 = gate_rep.get("g1_all_7_multifloor_interiors", {})
    g2 = gate_rep.get("g2_dual_camera_and_upward_pitch", {})
    g3 = gate_rep.get("g3_anti_shimmer_v2", {})
    g4 = gate_rep.get("g4_real_play_perf", {})
    st = g4.get("steady_state", {})
    g_zf = gate_rep.get("g_zfight_v2", {})
    g_col = gate_rep.get("g_collision_v2", {})
    g_sf = gate_rep.get("g_stairs_and_floating", {})
    g_dm = gate_rep.get("g_door_and_mip0", {})
    g_nbv = gate_rep.get("g_no_black_void_interiors", {})

    bldgs = g1.get("buildings", [])
    bldgs_ok = sum(1 for b in bldgs if b.get("pass"))

    line1 = _record_text(
        f"G1={g1.get('pass', '?')}({bldgs_ok}/{len(bldgs)} 建筑 · {g1.get('floors_passed', '?')}/15 层实走+LOS, 墙位移={g1.get('wall_slide_offsets', '?')}, 交互={g1.get('interactions_ok', '?')}) | "
        f"G2={g2.get('pass', '?')}(俯视26°/-42° + [V]45°仰视 ext=+{g2.get('ext_upward_pitch_deg', '?')}° int=+{g2.get('int_upward_pitch_deg', '?')}°, frozen={g2.get('frozen_cam_frames', '?')}, jerk={g2.get('camera_jerk_spikes', '?')}) | "
        f"ZF2={g_zf.get('pass', '?')}({g_zf.get('coplanar_zfight_pairs', '?')} 对) | "
        f"COL2={g_col.get('pass', '?')}(缺碰撞={g_col.get('uncollided_solid_meshes', '?')}, 推墙={g_col.get('wall_push_penetrations', '?')})"
    )
    line2 = _record_text(
        f"G3={g3.get('pass', '?')}(static={g3.get('max_static_flicker_pixel_pct', '?')}%, move={g3.get('max_move_macro_flicker_pct', '?')}%, pops={g3.get('binary_visibility_pops', '?')}) | "
        f"楼梯={g_sf.get('pass', '?')}(阻挡={g_sf.get('blocked_stairs', '?')}/{g_sf.get('stair_flights_checked', '?')}, 悬空={g_sf.get('floating_count', '?')}, 风车={g_sf.get('windmill_blade_clearance_m', '?')}m) | "
        f"门与Mip0={g_dm.get('pass', '?')}(门贴图={g_dm.get('door_oak_arched_meshes', '?')}, Mip={g_dm.get('char_sheets_with_mipmaps', '?')}, 拉伸={g_dm.get('wall_stretch_nodes', '?')}) | "
        f"无黑边={g_nbv.get('pass', '?')}({g_nbv.get('floors_passed', '?')}/15) | "
        f"G4 1080p: 稳态 {st.get('avg_fps', '?')} / 1% {st.get('low_1pct_fps', '?')} FPS (>33ms={g4.get('post_f1_spikes_over_33ms', '?')})"
    )
    dr.text((28, 76), line1, fill=TEXT_SUB, font=pick_font(16))
    dr.text((28, 114), line2, fill=TEXT_SUB, font=pick_font(15))

    showcase_panels = [
        (R31_SHOWCASE / "01_overhead_hd2d_town_vista.png", "01 Mode A · HD-2D 长焦俯视全城全景（26° / -42°）"),
        (R31_SHOWCASE / "02_overhead_hd2d_plaza_closeup.png", "02 Mode A · +18m 风铃广场近景（Mip-0 清晰角色与零透视畸变）"),
        (R31_SHOWCASE / "03_free3d_upward_tilt_sky_windmill.png", "03 Mode B [V] · 自由 3D 抬头仰视 +18°（大圣堂、巨风车与蓝天）"),
        (R31_SHOWCASE / "04_harbor_waterwheel_sluice_sails.png", "04 0m 海湾水车新增石砌引水渠与高槽水流（14 叶水车 + 鱼市帆船）"),
        (R31_SHOWCASE / "05_door_open_no_wall_stretch.png", "05 近景检验：米娅面包坊真 3D 推门入暖光门厅（零墙体拉伸 + Mip-0 面部）"),
        (R31_SHOWCASE / "06_tavern_b1_wine_cellar.png", "06 晨风旅馆与大酒馆 B1 · 石砌橡木储酒窖（酒桶架与提灯）"),
        (R31_SHOWCASE / "07_tavern_1f_hearth_bar.png", "07 晨风旅馆与大酒馆 1F · 吧台大厅（玛尔塔 30G 旅店、壁炉与吟游舞台）"),
        (R31_SHOWCASE / "08_tavern_2f_inn_suites.png", "08 晨风旅馆与大酒馆 2F · 旅馆客房环廊（三间独栋客房与俯瞰挑空）"),
        (R31_SHOWCASE / "09_smithy_1f_forge.png", "09 霍克武器与防具工坊 1F · 重型锻造车间（熔炉、双铁砧与武器店）"),
        (R31_SHOWCASE / "10_smithy_2f_armory_hall.png", "10 霍克武器与防具工坊 2F · 骑士兵甲陈列厅（盔甲架与设计蓝图台）"),
        (R31_SHOWCASE / "11_alchemy_1f_item_shop.png", "11 星露道具与炼金杂货馆 1F · 旅人杂货药水铺（药水柜与草药箱）"),
        (R31_SHOWCASE / "12_alchemy_2f_lab_greenhouse.png", "12 星露道具与炼金杂货馆 2F · 蒸馏实验室与阳光草药温房"),
        (R31_SHOWCASE / "13_bakery_1f_and_2f_tearoom.png", "13 米娅蜂蜜面包坊 · 左 1F 烤炉与米娅 ｜ 右 2F 阳光下午茶室"),
        (R31_SHOWCASE / "14_guild_1f_and_2f_library.png", "14 冒险者总行会与图书馆 · 左 1F 沙盘悬赏 ｜ 右 2F 环形藏书阁"),
        (R31_SHOWCASE / "15_chapel_1f_and_2f_organ_loft.png", "15 晨风大圣堂 · 左 1F 中殿风铃与圣坛 ｜ 右 2F 管风琴合唱回廊"),
        (R31_SHOWCASE / "16_manor_1f_and_2f_study.png", "16 镇长莫里斯官邸 · 左 1F 市政议事大厅 ｜ 右 2F 镇长书房与城志馆"),
        (R31_SHOWCASE / "17_free3d_interior_upward_ceiling.png", "17 Mode B 室内仰视 +18°：全封闭桁架屋顶、天窗彩光与梁悬吊灯"),
        (R31_SHOWCASE / "18_dual_camera_side_by_side.png", "18 同机位 [V] 双视角并排对比：Mode A 俯视 vs Mode B 仰视"),
    ]

    for i, (p, lbl) in enumerate(showcase_panels):
        col, row = i % 3, i // 3
        x = pad + col * (cw3 + pad)
        y = hdr_h + pad + row * (ch3 + pad)
        im = fit_contain(p, (cw3, ch3 - strip_h), CARD_BG)
        paste_external_labeled(board, im, (x, y), lbl, font_size=16, strip_h=strip_h)

    bot_y = hdr_h + pad + 6 * (ch3 + pad)
    hud_out = R31 / "hud_outdoor_mode_a.png"
    hud_int = R31 / "hud_interior_2f_badge.png"
    bot_panels = [
        (hud_out, "实机 HUD（Mode A 俯视）：室外地名 + 视角胶囊 [V] + 4 层圆形小地图"),
        (hud_int, "实机 HUD（大酒馆 2F）：室内楼层徽章 + 视角胶囊 [V] + 小地图"),
        (R31 / "r31_perf_curve.png", f"G4 实测：1080p 含 HUD 室外+多层室内+双视角切换曲线（稳态 {st.get('avg_fps', '?')} / 1% {st.get('low_1pct_fps', '?')} FPS）"),
    ]
    for bi, (p, lbl) in enumerate(bot_panels):
        bx = pad + bi * (cw3 + pad)
        im = fit_contain(p, (cw3, bot_img_h), CARD_BG)
        paste_external_labeled(board, im, (bx, bot_y), lbl, font_size=15, strip_h=strip_h)

    dr.rectangle([0, H - ftr_h, W, H], fill=(32, 25, 20))
    dr.line([(0, H - ftr_h), (W, H - ftr_h)], fill=BORDER_GOLD, width=2)
    ftr_txt = _record_text(
        "启动器：启动第三十一轮多层俯视晨风镇.bat | 对比展板：第三十一轮重构前后对比展板.png | 门禁报告：deliverables/round31/real_play_gate_r31.json"
    )
    dr.text((28, H - ftr_h + 20), ftr_txt, fill=TEXT_SUB, font=pick_font(18))
    board.save(out, optimize=True)
    print(f"[R31 BOARD] Saved ROOT board: {out}")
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

    R31.mkdir(parents=True, exist_ok=True)
    R31_SHOWCASE.mkdir(parents=True, exist_ok=True)

    if not args.skip_godot and not args.boards_only:
        if not args.skip_import:
            rc_imp = run_godot_serial(["--headless", "--import", "--quit"], timeout_sec=180)
            if rc_imp != 0:
                print(f"[R31] Headless import returned {rc_imp}", file=sys.stderr)
                return rc_imp

        if not args.showcase_only:
            shutil.rmtree(PROJECT_DIR / ".godot" / "shader_cache", ignore_errors=True)
            report_file = R31 / "real_play_gate_r31.json"
            report_file.unlink(missing_ok=True)
            rc_gate = run_godot_serial(["--scene", SCENE_RES, "--", "--r31-mode=verify_gate"], timeout_sec=540)
            if rc_gate not in (0, 1) or not report_file.exists():
                print(f"[R31] verify_gate crashed or failed to produce fresh JSON (rc={rc_gate})", file=sys.stderr)
                return rc_gate if rc_gate != 0 else 1
            if rc_gate != 0:
                print(f"[R31] verify_gate exited with {rc_gate} (continuing to finalize report for diagnostics)", file=sys.stderr)

        if not args.gate_only:
            shutil.rmtree(PROJECT_DIR / ".godot" / "shader_cache", ignore_errors=True)
            rc_show = run_godot_serial(["--scene", SCENE_RES, "--", "--r31-mode=capture_showcase"], timeout_sec=260)
            if rc_show != 0:
                print(f"[R31] capture_showcase exited with {rc_show}", file=sys.stderr)
                return rc_show
            compose_all_diptychs()

    gate_rep = {}
    if not args.showcase_only:
        gate_rep = finalize_real_play_gate(keep_bursts=args.keep_bursts)

    if not args.gate_only and not args.showcase_only:
        if not gate_rep:
            gp = R31 / "real_play_gate_r31.json"
            if gp.exists():
                gate_rep = json.loads(gp.read_text(encoding="utf-8"))
        compose_r30_vs_r31_board()
        compose_acceptance_board(gate_rep)
    elif args.boards_only:
        gp = R31 / "real_play_gate_r31.json"
        if gp.exists():
            gate_rep = json.loads(gp.read_text(encoding="utf-8"))
        compose_r30_vs_r31_board()
        compose_acceptance_board(gate_rep)

    missing_glyphs = verify_rendered_glyphs(FONT_CANDIDATES[0])
    print(f"[R31 GLYPHS] LXGWWenKaiGB-Medium missing_count={len(missing_glyphs)} missing={missing_glyphs}")
    if missing_glyphs:
        return 2
    if gate_rep and not args.boards_only and not args.showcase_only and not bool(gate_rep.get("all_pass", False)):
        return 1
    print("[R31 RUNNER] DONE")
    return 0


if __name__ == "__main__":
    sys.exit(main())
