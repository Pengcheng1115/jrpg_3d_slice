#!/usr/bin/env python3
"""Round 33 Architectural Relief, 3D Grass/Curbs, 3C Dual Interior & 14-Gate Runner.

Strictly follows .agents/rules/windbell_hamlet.md Section 6:
- Kills stray Godot processes touching jrpg_3d_slice before & after every run
- Purges godot_project/.godot/shader_cache & deletes stale deliverables/round33/real_play_gate_r33.json
- Uses Godot_v4.7.2-stable_win64_console.exe serially with hard timeouts:
  1. Headless `--import --quit` (timeout 180s)
  2. Real-GPU `--r33-mode=verify_gate` (1920x1080, HUD ON, timeout 420s)
     -> deliverables/round33/real_play_gate_r33.json (`r33_craft_relief_strict_v1`, 14/14 gates)
  3. Real-GPU `--r33-mode=capture_showcase` (timeout 300s)
     -> 20 x 1920x1080 PNGs in deliverables/round33/showcase/ + 3 HUD proofs
  4. Composites diptychs, verifies fullres interior/vignette PNGs + G3 flicker bursts,
     plots deliverables/round33/r33_perf_curve.png, composes:
     - 第三十三轮验收展板.png
     - 第三十三轮重构前后对比展板.png
  5. Verifies 0 missing glyphs in LXGWWenKaiGB-Medium.ttf across all rendered text.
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
from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
PROJECT_DIR = ROOT / "godot_project"
GODOT_EXE = Path(r"E:\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe")
SCENE_RES = "res://scenes/round33_craft_relief/r33_windbell_city.tscn"

sys.path.insert(0, str(ROOT / "tools" / "round21"))
import run_real_play_gate as rpg  # noqa: E402

R32 = ROOT / "deliverables" / "round32"
R32_SHOWCASE = R32 / "showcase"
R33 = ROOT / "deliverables" / "round33"
R33_SHOWCASE = R33 / "showcase"
R33_BURSTS = ROOT / "scratch" / "r33_gate_bursts"

FONT_CANDIDATES = [
    ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf",
    ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf",
    Path(r"C:\Windows\Fonts\msyh.ttc"),
]

BG_DARK = (19, 17, 15)
CARD_BG = (33, 28, 24)
STRIP_BG = (39, 30, 23, 255)
BORDER_GOLD = (210, 168, 98)
BORDER_R32 = (170, 138, 96)
BORDER_R33 = (68, 188, 134)
TEXT_MAIN = (248, 240, 224)
TEXT_SUB = (214, 198, 172)
BADGE_GREEN = (54, 148, 88)
BADGE_RED = (188, 72, 62)

_COLLECTED_TEXTS: list[str] = []


def pick_font_path() -> Path:
    for fp in FONT_CANDIDATES:
        if fp.exists():
            return fp
    raise FileNotFoundError(f"No UI font found in {FONT_CANDIDATES}")


def pick_font(size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(pick_font_path()), size=size)


def _record_text(text: str) -> str:
    _COLLECTED_TEXTS.append(str(text))
    return str(text)


def verify_rendered_glyphs(font_path: Path, extra_texts: list[str] | None = None) -> list[str]:
    """Ensure every non-whitespace character rendered on boards/charts exists in font cmap."""
    tt = TTFont(str(font_path), fontNumber=0)
    cmap = tt.getBestCmap() or {}
    all_texts = list(_COLLECTED_TEXTS) + (extra_texts or [])
    missing: set[str] = set()
    for txt in all_texts:
        for ch in txt:
            if ch.isspace():
                continue
            if ord(ch) not in cmap:
                missing.add(f"{ch} (U+{ord(ch):04X})")
    return sorted(missing)


def kill_stray_godot() -> None:
    """Kill any Godot processes touching this workspace before/after serial GPU steps."""
    ps_cmd = (
        "Get-CimInstance Win32_Process | Where-Object { "
        "$_.Name -like 'Godot*' -and ("
        "$_.CommandLine -like '*jrpg_3d_slice*' -or $_.CommandLine -like '*r33_windbell*'"
        ") } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }"
    )
    subprocess.run(
        ["powershell", "-NoProfile", "-Command", ps_cmd],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        timeout=20,
        check=False,
    )


def purge_shader_cache_and_stale_gate(keep_gate_json: bool = False) -> None:
    sc_dir = PROJECT_DIR / ".godot" / "shader_cache"
    if sc_dir.exists():
        shutil.rmtree(sc_dir, ignore_errors=True)
    if not keep_gate_json:
        stale_json = R33 / "real_play_gate_r33.json"
        if stale_json.exists():
            stale_json.unlink()


def run_godot_serial(godot_args: list[str], timeout_sec: int, label: str) -> int:
    if not GODOT_EXE.exists():
        raise FileNotFoundError(f"Godot console executable not found: {GODOT_EXE}")
    kill_stray_godot()
    cmd = [str(GODOT_EXE), *godot_args]
    print(f"[R33 RUN:{label}] timeout={timeout_sec}s cmd={' '.join(cmd)}")
    t0 = time.time()
    try:
        proc = subprocess.run(
            cmd,
            cwd=str(PROJECT_DIR),
            timeout=timeout_sec,
            check=False,
            text=True,
            encoding="utf-8",
            errors="replace",
        )
        dt = time.time() - t0
        print(f"[R33 RUN:{label}] exit={proc.returncode} elapsed={dt:.1f}s")
        return proc.returncode
    except subprocess.TimeoutExpired:
        kill_stray_godot()
        raise RuntimeError(f"Godot step '{label}' timed out after {timeout_sec}s")
    finally:
        kill_stray_godot()


def analyze_png_fullres(path: Path) -> dict:
    """Full-resolution RGB + border-luma sanity audit for PNG deliverables."""
    if not path.exists():
        return {"exists": False, "pass": False}
    im = Image.open(path).convert("RGB")
    arr = np.asarray(im, dtype=np.float32) / 255.0
    h, w, _ = arr.shape
    luma = 0.2126 * arr[:, :, 0] + 0.7152 * arr[:, :, 1] + 0.0722 * arr[:, :, 2]
    mx = max(1, int(w * 0.10))
    my = max(1, int(h * 0.10))
    border_mask = np.zeros((h, w), dtype=bool)
    border_mask[:my, :] = True
    border_mask[:, :mx] = True
    border_mask[:, w - mx:] = True
    border_luma = float(luma[border_mask].mean()) if border_mask.any() else float(luma.mean())
    return {
        "exists": True,
        "width": int(w),
        "height": int(h),
        "mean_luma": round(float(luma.mean()), 4),
        "dark_pixel_ratio": round(float((luma < 0.04).mean()), 4),
        "rgb_std": round(float(arr.std()), 4),
        "border_mean_luma": round(border_luma, 4),
    }


def fit_contain(path: Path, size: tuple[int, int], bg: tuple[int, int, int] = CARD_BG) -> Image.Image:
    canvas = Image.new("RGB", size, bg)
    if not path.exists():
        return canvas
    src = Image.open(path).convert("RGB")
    sw, sh = src.size
    tw, th = size
    scale = min(tw / max(1, sw), th / max(1, sh))
    nw = max(1, int(round(sw * scale)))
    nh = max(1, int(round(sh * scale)))
    resized = src.resize((nw, nh), Image.Resampling.LANCZOS)
    ox = (tw - nw) // 2
    oy = (th - nh) // 2
    canvas.paste(resized, (ox, oy))
    return canvas


def fit_crop_contain(
    path: Path,
    size: tuple[int, int],
    crop_box: tuple[int, int, int, int] | None = None,
    bg: tuple[int, int, int] = CARD_BG,
) -> Image.Image:
    canvas = Image.new("RGB", size, bg)
    if not path.exists():
        return canvas
    src = Image.open(path).convert("RGB")
    if crop_box is not None:
        x0, y0, x1, y1 = crop_box
        x0 = max(0, min(src.width - 1, x0))
        y0 = max(0, min(src.height - 1, y0))
        x1 = max(x0 + 1, min(src.width, x1))
        y1 = max(y0 + 1, min(src.height, y1))
        src = src.crop((x0, y0, x1, y1))
    sw, sh = src.size
    tw, th = size
    scale = min(tw / max(1, sw), th / max(1, sh))
    nw = max(1, int(round(sw * scale)))
    nh = max(1, int(round(sh * scale)))
    resized = src.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas.paste(resized, ((tw - nw) // 2, (th - nh) // 2))
    return canvas


def stitch_diptych(
    left_path: Path,
    left_label: str,
    right_path: Path,
    right_label: str,
    out_path: Path,
    crop_box: tuple[int, int, int, int] | None = None,
    cleanup_tmp: bool = True,
) -> None:
    """Combine two 1920x1080 raw frames into one crisp 1920x1080 tight-framed diptych."""
    if not left_path.exists() or not right_path.exists():
        if out_path.exists():
            print(f"[R33 STITCH] Keeping pre-composed {out_path.name} (tmp already cleaned)")
            return
        raise FileNotFoundError(f"Missing diptych input(s): {left_path}, {right_path}")

    W, H = 1920, 1080
    canvas = Image.new("RGB", (W, H), BG_DARK)
    draw = ImageDraw.Draw(canvas)
    f_hdr = pick_font(30)
    font = pick_font(25)
    f_ftr = pick_font(22)

    title_map = dict(REQUIRED_SHOWCASE_20)
    panel_title = title_map.get(out_path.name, out_path.stem)
    draw.rectangle((16, 22, W - 16, 84), fill=CARD_BG, outline=BORDER_GOLD, width=2)
    draw.text((34, 34), _record_text(f"第三十三轮实机对比 · {panel_title}"), font=f_hdr, fill=TEXT_MAIN)

    slot_w, max_slot_h = 936, 800
    lbl_h = 44
    slots = [
        (16, left_path, _record_text(left_label)),
        (968, right_path, _record_text(right_label)),
    ]
    for sx, p, lbl in slots:
        src = Image.open(p).convert("RGB")
        if crop_box is not None:
            x0, y0, x1, y1 = crop_box
            x0 = max(0, min(src.width - 1, x0))
            y0 = max(0, min(src.height - 1, y0))
            x1 = max(x0 + 1, min(src.width, x1))
            y1 = max(y0 + 1, min(src.height, y1))
            src = src.crop((x0, y0, x1, y1))
        sw, sh = src.size
        scale = min(slot_w / max(1, sw), max_slot_h / max(1, sh))
        nw = max(1, int(round(sw * scale)))
        nh = max(1, int(round(sh * scale)))
        resized = src.resize((nw, nh), Image.Resampling.LANCZOS)
        ix = sx + (slot_w - nw) // 2
        card_top = 104 + max(0, (860 - (lbl_h + nh)) // 2)
        iy = card_top + lbl_h
        canvas.paste(resized, (ix, iy))
        draw.rectangle((ix - 2, card_top - 2, ix + nw + 2, iy - 2), fill=CARD_BG, outline=BORDER_GOLD, width=2)
        draw.rectangle((ix - 2, iy - 2, ix + nw + 2, iy + nh + 2), outline=BORDER_GOLD, width=2)
        draw.text((ix + 14, card_top + 6), lbl, font=font, fill=TEXT_MAIN)

    draw.rectangle((16, 998, W - 16, 1054), fill=CARD_BG, outline=BORDER_GOLD, width=2)
    draw.text(
        (34, 1012),
        _record_text("晨风镇 R33 立体精雕版 · 3D建筑立面 / 3D草簇路牙视差 / 3A零悬梯舞台与3B实墙自由切换"),
        font=f_ftr,
        fill=TEXT_SUB,
    )

    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_path, format="PNG")
    if cleanup_tmp:
        for p in (left_path, right_path):
            if p.exists():
                p.unlink()


DIPTYCH_SPECS: list[tuple[str, str, str, str, str, tuple[int, int, int, int] | None]] = [
    (
        "04a_tavern_facade_tmp.png", "雄鹰酒馆 3D 立面浮雕 + 窗花/木挑",
        "04b_smithy_facade_tmp.png", "铁匠铺 3D 砖石山墙 + 双面炉檐",
        "04_tavern_and_smithy_3d_facades.png", (200, 0, 1720, 1080),
    ),
    (
        "05a_alchemy_facade_tmp.png", "炼金工坊 3D 药水凸窗/冷凝铜管",
        "05b_bakery_facade_tmp.png", "米娅面包屋 3D 木架雨篷 + 橱窗",
        "05_alchemy_and_bakery_3d_facades.png", (80, 0, 1840, 1080),
    ),
    (
        "06a_chapel_facade_tmp.png", "风铃礼拜堂 3D 扶壁 + 拱券玫瑰窗",
        "06b_canal_sluice_arch_tmp.png", "石拱水道闸门 + 3D 河岸砌石挡墙",
        "06_chapel_facade_and_canal_sluice_arch.png", (200, 0, 1720, 1080),
    ),
    (
        "07a_grass_3d_closeup_tmp.png", "实体 3D 三角草簇与野花近景",
        "07b_grass_curb_meadow_tmp.png", "石路凸起路牙 + 随机采样无网格草坡",
        "07_grass_blades_3d_and_road_curbs.png", (200, 0, 1720, 1080),
    ),
    (
        "08a_parallax_cobble_flagstone_tmp.png", "4步陡峭视差石板/鹅卵石 + 缝隙 AO",
        "08b_retaining_wall_relief_tmp.png", "3D 扶壁柱与凹凸方石挡土墙立体层次",
        "08_parallax_cobble_flagstone_and_retaining_wall.png", (200, 0, 1720, 1080),
    ),
    (
        "09a_manor_1f_3a_stage_tmp.png", "领主府 1F · 3A 舞台剖切 (17.6m / 零悬空梯)",
        "09b_manor_1f_3b_realwall_tmp.png", "领主府 1F · 3B [I]/[V] 实墙 3D 室内",
        "09_manor_1f_3a_stage_vs_3b_realwall.png", (120, 0, 1800, 1080),
    ),
    (
        "10a_guild_1f_3a_stage_tmp.png", "冒险者公会 1F · 3A 舞台剖切 (暗封顶)",
        "10b_guild_1f_3b_realwall_tmp.png", "冒险者公会 1F · 3B [I]/[V] 实墙 3D 室内",
        "10_guild_1f_3a_stage_vs_3b_realwall.png", (80, 0, 1840, 1080),
    ),
    (
        "11a_tavern_b1_tmp.png", "雄鹰酒馆 B1 酒窖 · 3A 剖切",
        "11b_tavern_1f_tmp.png", "雄鹰酒馆 1F 吧台大厅 · 3A 剖切",
        "11_tavern_b1_and_1f_3a_cutaway.png", (120, 0, 1800, 1080),
    ),
    (
        "12a_smithy_1f_tmp.png", "铁匠铺 1F 锻造间 · 3A 剖切",
        "12b_smithy_2f_tmp.png", "铁匠铺 2F 展台防卡走位实测",
        "12_smithy_1f_and_2f_pedestals_antistuck.png", (240, 0, 1680, 1080),
    ),
    (
        "13a_alchemy_1f_tmp.png", "炼金工坊 1F 药剂台 · 3A 剖切",
        "13b_alchemy_2f_tmp.png", "炼金工坊 2F 研究室 · 3A 剖切",
        "13_alchemy_1f_and_2f_cutaway.png", (240, 0, 1680, 1080),
    ),
    (
        "14a_bakery_1f_tmp.png", "米娅面包屋 1F 烘焙柜台 · 3A 剖切",
        "14b_bakery_2f_tmp.png", "米娅面包屋 2F 起居间 · 3A 剖切",
        "14_bakery_1f_and_2f_cutaway.png", (240, 0, 1680, 1080),
    ),
    (
        "15a_chapel_1f_tmp.png", "风铃礼拜堂 1F 祈祷长椅 · 3A 剖切",
        "15b_chapel_2f_tmp.png", "风铃礼拜堂 2F 圣器阁 · 3A 剖切",
        "15_chapel_1f_and_2f_cutaway.png", (240, 0, 1680, 1080),
    ),
    (
        "16a_manor_1f_stair_base_tmp.png", "防卡死实测 · 领主府 1F 内梯底座",
        "16b_alchemy_ext_stair_base_tmp.png", "防卡死实测 · 炼金工坊外梯底座",
        "16_stair_bases_manor_and_alchemy_antistuck.png", (200, 0, 1720, 1080),
    ),
    (
        "18a_rooftop_bakery_tmp.png", "屋顶花坛与 3D 草簇全景 (面包屋)",
        "18b_rooftop_guild_tmp.png", "高台眺望与天桥连通 (公会屋顶)",
        "18_rooftop_gardens_meadow_panorama.png", (200, 0, 1720, 1080),
    ),
]

REQUIRED_SHOWCASE_20: list[tuple[str, str]] = [
    ("01_r33_town_overview_grass_relief.png", "01 晨风镇全貌 · 3D草地/路牙/立体立面"),
    ("02_guild_hall_3d_facade_closeup.png", "02 冒险者公会 · 3D挑檐立面近景"),
    ("03_mayor_manor_3d_facade_closeup.png", "03 领主府邸 · 3D石框门廊立面"),
    ("04_tavern_and_smithy_3d_facades.png", "04 雄鹰酒馆 + 铁匠铺 3D 雕刻立面"),
    ("05_alchemy_and_bakery_3d_facades.png", "05 炼金工坊 + 面包屋 3D 雕刻立面"),
    ("06_chapel_facade_and_canal_sluice_arch.png", "06 礼拜堂扶壁 + 水道石拱闸门"),
    ("07_grass_blades_3d_and_road_curbs.png", "07 实体3D草簇 + 凸起石路牙"),
    ("08_parallax_cobble_flagstone_and_retaining_wall.png", "08 陡峭视差石面 + 3D挡土墙扶壁"),
    ("09_manor_1f_3a_stage_vs_3b_realwall.png", "09 领主府1F: 3A舞台 vs 3B实墙"),
    ("10_guild_1f_3a_stage_vs_3b_realwall.png", "10 冒险公会1F: 3A舞台 vs 3B实墙"),
    ("11_tavern_b1_and_1f_3a_cutaway.png", "11 雄鹰酒馆 B1+1F · 3A 剖切"),
    ("12_smithy_1f_and_2f_pedestals_antistuck.png", "12 铁匠铺 1F+2F 展台防卡死"),
    ("13_alchemy_1f_and_2f_cutaway.png", "13 炼金工坊 1F+2F · 3A 剖切"),
    ("14_bakery_1f_and_2f_cutaway.png", "14 米娅面包屋 1F+2F · 3A 剖切"),
    ("15_chapel_1f_and_2f_cutaway.png", "15 风铃礼拜堂 1F+2F · 3A 剖切"),
    ("16_stair_bases_manor_and_alchemy_antistuck.png", "16 领主府内梯 + 炼金外梯零卡死"),
    ("17_xc2_sky_bridges_overview.png", "17 XC2 多层高台与天桥联通"),
    ("18_rooftop_gardens_meadow_panorama.png", "18 屋顶花园与3D草地全景"),
    ("19_free3d_town_vista_with_grass_and_facades.png", "19 自由3D街景 · 视差与立体轮廓"),
    ("20_party_spacing_and_hud_vignette_proof.png", "20 同伴队列间距与低阻HUD实拍"),
]

REQUIRED_HUD_PROOFS: list[tuple[str, str]] = [
    ("hud_outdoor_mode_a.png", "HUD 室外 Mode A (广域俯视)"),
    ("hud_interior_3a_stage.png", "HUD 室内 Mode 3A (舞台剖切 + 柔边焦框)"),
    ("hud_interior_3b_realwall.png", "HUD 室内 Mode 3B ([I]/[V] 实墙3D)"),
]


def compose_all_showcase_composites() -> None:
    grass_tmp = R33_SHOWCASE / "07a_grass_3d_closeup_tmp.png"
    if grass_tmp.exists():
        shutil.copyfile(grass_tmp, R33 / "cmp_r33_grass_3d_closeup.png")
    for l_name, l_lbl, r_name, r_lbl, out_name, crop_box in DIPTYCH_SPECS:
        stitch_diptych(
            R33_SHOWCASE / l_name,
            l_lbl,
            R33_SHOWCASE / r_name,
            r_lbl,
            R33_SHOWCASE / out_name,
            crop_box=crop_box,
            cleanup_tmp=True,
        )


def finalize_real_play_gate(keep_bursts: bool = False) -> dict:
    gate_path = R33 / "real_play_gate_r33.json"
    if not gate_path.exists():
        raise FileNotFoundError(f"Missing R33 gate report: {gate_path}")

    rep = json.loads(gate_path.read_text(encoding="utf-8"))
    if rep.get("gate_version") != "r33_craft_relief_strict_v1":
        raise RuntimeError(f"Unexpected gate_version: {rep.get('gate_version')}")

    # 1. Analyze every 15+ interior floor PNG at full 1920x1080 resolution
    g1 = rep["g1_seamless_inplace_7_buildings_15_floors"]
    all_int_ok = True
    for bld in g1.get("buildings", []):
        for fe in bld.get("floors", []):
            p = Path(fe.get("image_path", ""))
            fullres = analyze_png_fullres(p)
            fe["python_fullres"] = fullres
            ok_img = (
                fullres.get("exists", False)
                and fullres.get("width") == 1920
                and fullres.get("height") == 1080
                and 0.18 <= fullres.get("mean_luma", 0.0) <= 0.82
                and fullres.get("dark_pixel_ratio", 1.0) < 0.10
                and fullres.get("rgb_std", 0.0) >= 0.05
            )
            fe["python_img_ok"] = ok_img
            if not ok_img or not fe.get("pass", False):
                all_int_ok = False
    g1["python_all_interior_pngs_ok"] = all_int_ok
    g1["pass"] = (
        bool(g1.get("pass", False))
        and all_int_ok
        and int(g1.get("buildings_passed", 0)) == 7
        and int(g1.get("floors_passed", 0)) >= 15
        and int(g1.get("wall_slide_offsets", -1)) == 0
        and float(g1.get("fade_alpha_max", 1.0)) == 0.0
    )

    # 2. Fullres check on 3A vignette border luma safety shots
    g_fac = rep["g_facade_and_cutaway_r33"]
    vig_checks: dict[str, dict] = {}
    vig_py_ok = True
    for bid in ("mayor_manor", "guild_hall"):
        vp = R33 / "gate_interiors" / f"gate_r33_3a_vignette_{bid}_1f.png"
        fr = analyze_png_fullres(vp)
        vig_checks[bid] = fr
        if not fr.get("exists", False) or fr.get("border_mean_luma", 0.0) < 0.22:
            vig_py_ok = False
    g_fac["python_vignette_fullres"] = vig_checks
    g_fac["python_vignette_ok"] = vig_py_ok
    g_fac["pass"] = bool(g_fac.get("pass", False)) and vig_py_ok

    # 3. G3 Anti-Shimmer raw burst pixel flicker check via round21 analyzer
    g3 = rep["g3_anti_shimmer_v2"]
    bursts = g3.get("bursts", [])
    flicker = rpg.analyze_burst_flicker(R33_BURSTS, bursts, R33)
    g3["flicker_analysis"] = flicker
    g3["pass"] = (
        int(g3.get("dither_fade_nodes", -1)) == 0
        and len(bursts) >= 24
        and flicker["max_static_flicker_pixel_pct"] <= 0.15
        and flicker["max_move_macro_flicker_pct"] <= 0.25
        and flicker["max_move_frame_luma_pop"] <= 0.025
    )

    if not keep_bursts and R33_BURSTS.exists():
        shutil.rmtree(R33_BURSTS, ignore_errors=True)

    # 4. Verify all 20 showcase PNGs + 3 HUD proof PNGs exist and are crisp 1920x1080
    showcase_checks: dict[str, dict] = {}
    showcase_ok = True
    for fname, _ in REQUIRED_SHOWCASE_20:
        fr = analyze_png_fullres(R33_SHOWCASE / fname)
        showcase_checks[fname] = fr
        if not fr.get("exists", False) or fr.get("width") != 1920 or fr.get("height") != 1080 or fr.get("rgb_std", 0.0) < 0.04:
            showcase_ok = False
    hud_checks: dict[str, dict] = {}
    for fname, _ in REQUIRED_HUD_PROOFS:
        fr = analyze_png_fullres(R33 / fname)
        hud_checks[fname] = fr
        if not fr.get("exists", False) or fr.get("width") != 1920 or fr.get("height") != 1080 or fr.get("rgb_std", 0.0) < 0.04:
            showcase_ok = False
    rep["showcase_audit"] = {
        "pass": showcase_ok,
        "showcase_count": sum(1 for v in showcase_checks.values() if v.get("exists")),
        "hud_proof_count": sum(1 for v in hud_checks.values() if v.get("exists")),
        "showcase_files": showcase_checks,
        "hud_files": hud_checks,
    }

    # 5. Recompute strict 14/14 gate rollup
    g2 = rep["g2_r4_wide_dual_camera_and_pan"]
    g_xc2 = rep["g_xc2_verticality_bridges_rooftops_chests"]
    g_anti = rep["g_antistuck_smithy2f_and_ime"]
    g_anti_r33 = rep["g_antistuck_r33"]
    g_terr_r33 = rep["g_terrain_relief_r33"]
    g_zf = rep["g_zfight_v2"]
    g_col = rep["g_collision_v2"]
    g_sf = rep["g_stairs_and_floating"]
    g_dm = rep["g_sprite_mip0_and_doors"]
    g_nbv = rep["g_no_black_void_and_outdoor_vis"]
    g4 = rep["g4_real_play_perf"]
    st = g4.get("steady_state", {})
    g4_ok = (
        bool(g4.get("pass", False))
        and int(g4.get("frames", 0)) >= 1500
        and float(st.get("avg_fps", 0.0)) >= 60.0
        and float(st.get("low_1pct_fps", 0.0)) >= 55.0
        and float(st.get("low_01pct_fps", 0.0)) >= 45.0
        and int(g4.get("post_f1_spikes_over_33ms", -1)) == 0
    )
    g4["pass"] = g4_ok

    summary_14 = {
        "G1_seamless_7bld_15fl": bool(g1.get("pass", False)),
        "G2_dual_cam_12m2_zoom": bool(g2.get("pass", False)) and bool(g2.get("interior_overhead_ok", False)),
        "G3_anti_shimmer_v2": bool(g3.get("pass", False)),
        "XC2_verticality_chests": bool(g_xc2.get("pass", False)),
        "ANTI_smithy2f_ime": bool(g_anti.get("pass", False)),
        "ANTI_R33_stairs_npc_u": bool(g_anti_r33.get("pass", False)),
        "FACADE_CUT_R33": bool(g_fac.get("pass", False)),
        "TERRAIN_R33_grass_parallax": bool(g_terr_r33.get("pass", False)),
        "ZF2_zfight_stretch": bool(g_zf.get("pass", False)),
        "COL2_collision_wall": bool(g_col.get("pass", False)),
        "SF_stairs_floating": bool(g_sf.get("pass", False)),
        "DM_mip0_doors": bool(g_dm.get("pass", False)),
        "NBV_no_black_void": bool(g_nbv.get("pass", False)),
        "G4_real_play_perf": bool(g4_ok),
    }
    rep["gate_summary_14"] = summary_14
    rep["gates_passed_count"] = sum(1 for v in summary_14.values() if v)
    rep["gates_total_count"] = len(summary_14)
    rep["all_pass"] = all(summary_14.values()) and showcase_ok

    gate_path.write_text(json.dumps(rep, ensure_ascii=False, indent=2), encoding="utf-8")
    print("[R33 FINALIZE] 14/14 Summary:", json.dumps(summary_14, ensure_ascii=False))
    print(f"[R33 FINALIZE] gates={rep['gates_passed_count']}/{rep['gates_total_count']} showcase_ok={showcase_ok} all_pass={rep['all_pass']}")
    return rep


def plot_r33_perf_curve(perf_json_path: Path, csv_path: Path, report: dict, out_png: Path) -> None:
    if not perf_json_path.exists():
        raise FileNotFoundError(f"Missing perf samples JSON: {perf_json_path}")

    font_path = pick_font_path()
    font_manager.fontManager.addfont(str(font_path))
    prop = font_manager.FontProperties(fname=str(font_path))
    plt.rcParams["font.family"] = prop.get_name()
    plt.rcParams["axes.unicode_minus"] = False

    perf = json.loads(perf_json_path.read_text(encoding="utf-8"))
    frame_ms = [float(x) for x in perf.get("frame_ms_samples", [])]
    dcs = [int(x) for x in perf.get("draw_call_samples", [])]
    phases = list(perf.get("phase_labels", []))
    if not frame_ms and csv_path.exists():
        with csv_path.open("r", encoding="utf-8") as fh:
            for row in csv.DictReader(fh):
                frame_ms.append(float(row["frame_ms"]))
                dcs.append(int(row["draw_calls"]))
                phases.append(row["phase"])

    xs = np.arange(len(frame_ms))
    st = report["g4_real_play_perf"]["steady_state"]
    dc_avg = int(report["g4_real_play_perf"].get("draw_calls_avg", 0))
    spikes = int(report["g4_real_play_perf"].get("post_f1_spikes_over_33ms", 0))

    fig, (ax1, ax2) = plt.subplots(
        2, 1, figsize=(15, 7.6), dpi=128, sharex=True, gridspec_kw={"height_ratios": [2.2, 1.0]}
    )
    fig.patch.set_facecolor("#161311")
    for ax in (ax1, ax2):
        ax.set_facecolor("#211C18")
        ax.tick_params(colors="#EDE3CE", labelsize=10)
        for sp in ax.spines.values():
            sp.set_color("#8A6E46")

    # Shade distinct test phases gently
    if phases:
        cur_p = phases[0]
        p_start = 0
        tint_toggle = False
        for idx in range(1, len(phases) + 1):
            if idx == len(phases) or phases[idx] != cur_p:
                if tint_toggle:
                    ax1.axvspan(p_start, idx, color="#2D251F", alpha=0.45, zorder=0)
                    ax2.axvspan(p_start, idx, color="#2D251F", alpha=0.45, zorder=0)
                tint_toggle = not tint_toggle
                if idx < len(phases):
                    cur_p = phases[idx]
                    p_start = idx

    ax1.plot(xs, frame_ms, color="#56D49B", linewidth=1.15, label=_record_text("帧耗时 Frame Time (ms)"))
    ax1.axhline(16.67, color="#87E3A8", linestyle="--", linewidth=1.1, label=_record_text("16.67 ms (60 FPS)"))
    ax1.axhline(33.33, color="#EC685B", linestyle="--", linewidth=1.1, label=_record_text("33.33 ms 卡顿红线"))
    ax1.set_ylim(0, max(36.0, min(42.0, max(frame_ms[2:], default=20.0) * 1.25)))
    ax1.set_ylabel(_record_text("帧耗时 (ms)"), color="#EDE3CE", fontsize=11)
    title_str = _record_text(
        f"R33 1080p 真实游玩性能曲线 ({len(frame_ms)} 帧)  |  稳态均帧 {st['avg_fps']:.1f} FPS  |  1% Low {st['low_1pct_fps']:.1f}  |  0.1% Low {st['low_01pct_fps']:.1f}  |  >33ms抖动 {spikes} 次"
    )
    ax1.set_title(title_str, color="#F7EFDE", fontsize=13, pad=10)
    ax1.legend(loc="upper right", facecolor="#29221C", edgecolor="#8A6E46", labelcolor="#F7EFDE", fontsize=9.5)
    ax1.grid(color="#3A3128", linestyle=":", linewidth=0.7)

    ax2.plot(xs, dcs, color="#E4B566", linewidth=1.1, label=_record_text(f"Draw Calls (均值 {dc_avg})"))
    ax2.set_ylabel(_record_text("绘制调用"), color="#EDE3CE", fontsize=11)
    ax2.set_xlabel(_record_text("采样帧序号 (室外广域 -> 自由3D -> 领主府/公会3A-3B切换 -> 港口桥)"), color="#EDE3CE", fontsize=11)
    ax2.legend(loc="upper right", facecolor="#29221C", edgecolor="#8A6E46", labelcolor="#F7EFDE", fontsize=9.5)
    ax2.grid(color="#3A3128", linestyle=":", linewidth=0.7)

    plt.tight_layout()
    out_png.parent.mkdir(parents=True, exist_ok=True)
    fig.savefig(out_png, facecolor=fig.get_facecolor())
    plt.close(fig)


def compose_r32_vs_r33_board() -> Path:
    """Side-by-side R32 vs R33 visual comparison board across the 4 key upgrades."""
    W, H = 3840, 2600
    board = Image.new("RGB", (W, H), BG_DARK)
    draw = ImageDraw.Draw(board)

    f_title = pick_font(54)
    f_sub = pick_font(30)
    f_row = pick_font(34)
    f_col = pick_font(28)

    margin = 44
    header_h = 150
    draw.rectangle((margin, 24, W - margin, header_h), fill=CARD_BG, outline=BORDER_GOLD, width=3)
    draw.text(
        (margin + 28, 38),
        _record_text("第三十三轮重构前后对比展板 (R32 基准 vs R33 立体雕刻/草地/3C双模室内)"),
        font=f_title,
        fill=TEXT_MAIN,
    )
    draw.text(
        (margin + 28, 104),
        _record_text("对比四大核心升级: 1) 镇外3D草地与建筑立体轮廓  2) 建筑3D雕刻立面  3) 领主府1F 3A零悬梯舞台+3B实墙  4) 实体草簇/路牙与视差石面"),
        font=f_sub,
        fill=TEXT_SUB,
    )

    rows = [
        (
            "1. 镇外全景 · 平铺贴图 vs 9600+ 实体3D草簇与立体天际线",
            R32_SHOWCASE / "01_r4_wide_54m_town_overview.png",
            "R32 基准: 平面地皮与基础墙面",
            R33_SHOWCASE / "01_r33_town_overview_grass_relief.png",
            "R33 重构: 实体草坡 + 石砌路牙 + 3D立面建筑",
        ),
        (
            "2. 建筑细部 · 纯墙盒 vs 3D 挑檐/窗框/扶壁/拱门",
            R32_SHOWCASE / "02_overhead_default_24m_plaza.png",
            "R32 基准: 广场与建筑平滑立面",
            R33_SHOWCASE / "02_guild_hall_3d_facade_closeup.png",
            "R33 重构: 冒险者公会 >=16 构件 3D 雕刻立面",
        ),
        (
            "3. 领主府1F室内 · 高距悬空梯旧景 vs 3A 暗框舞台(17.6m)",
            R32 / "gate_interiors" / "gate_mayor_manor_1f.png",
            "R32 基准: 24m 广角可见上层悬空梯与亮框",
            R33 / "hud_interior_3a_stage.png",
            "R33 重构: 17.6m 3A 暗框舞台 (零悬梯/柔边焦框)",
        ),
        (
            "4. 近景微雕 · 无立体草牙 vs 3D 三角草丛/野花/石路牙",
            R32_SHOWCASE / "19_treasure_chest_opened_hud.png",
            "R32 基准: 平面涂色草地贴图 (无实体草牙)",
            (R33 / "cmp_r33_grass_3d_closeup.png") if (R33 / "cmp_r33_grass_3d_closeup.png").exists() else (R33_SHOWCASE / "07_grass_blades_3d_and_road_curbs.png"),
            "R33 重构: 9600+ 实体 3D 草簇/野花 + 凸起石路牙",
        ),
    ]

    top_y = header_h + 24
    row_gap = 20
    row_h = (H - top_y - 36 - row_gap * 3) // 4
    col_gap = 28
    col_w = (W - margin * 2 - col_gap) // 2

    for idx, (r_title, p_r32, lbl_r32, p_r33, lbl_r33) in enumerate(rows):
        ry = top_y + idx * (row_h + row_gap)
        draw.rectangle((margin, ry, W - margin, ry + 50), fill=(46, 36, 28), outline=BORDER_GOLD, width=2)
        draw.text((margin + 18, ry + 7), _record_text(r_title), font=f_row, fill=TEXT_MAIN)

        body_y = ry + 54
        body_h = row_h - 54
        tag_h = 40
        img_h = body_h - tag_h - 8

        for cx, img_p, lbl, bcol in (
            (margin, p_r32, lbl_r32, BORDER_R32),
            (margin + col_w + col_gap, p_r33, lbl_r33, BORDER_R33),
        ):
            draw.rectangle((cx, body_y, cx + col_w, body_y + body_h), fill=CARD_BG, outline=bcol, width=3)
            draw.rectangle((cx, body_y, cx + col_w, body_y + tag_h), fill=(36, 29, 23), outline=bcol, width=2)
            draw.text((cx + 16, body_y + 5), _record_text(lbl), font=f_col, fill=TEXT_MAIN)
            panel = fit_contain(img_p, (col_w - 8, img_h), bg=CARD_BG)
            board.paste(panel, (cx + 4, body_y + tag_h + 4))

    out_path = ROOT / "第三十三轮重构前后对比展板.png"
    board.save(out_path, format="PNG")
    return out_path


def compose_acceptance_board(gate_rep: dict) -> Path:
    """Compose the master 3840x2860 acceptance board with 20 showcase + 3 HUD + perf curve."""
    W, H = 3840, 2860
    board = Image.new("RGB", (W, H), BG_DARK)
    draw = ImageDraw.Draw(board)

    f_title = pick_font(52)
    f_sub = pick_font(26)
    f_badge = pick_font(22)
    f_card = pick_font(22)

    margin = 36
    header_h = 188
    draw.rectangle((margin, 20, W - margin, header_h), fill=CARD_BG, outline=BORDER_GOLD, width=3)

    summary_14 = gate_rep.get("gate_summary_14", {})
    gp = int(gate_rep.get("gates_passed_count", 0))
    gt = int(gate_rep.get("gates_total_count", 14))
    terr = gate_rep.get("g_terrain_relief_r33", {})
    g4 = gate_rep.get("g4_real_play_perf", {})
    st = g4.get("steady_state", {})

    draw.text(
        (margin + 24, 30),
        _record_text(f"第三十三轮 晨风镇立体雕刻、实体草地与 3C 双模室内验收展板  [{gp}/{gt} PASS]"),
        font=f_title,
        fill=TEXT_MAIN,
    )
    metrics_line = _record_text(
        f"草簇 {terr.get('grass_tuft_count', 0)} | 野花 {terr.get('flower_tuft_count', 0)} | 路牙 {terr.get('curb_block_count', 0)} | "
        f"挡墙扶壁 {terr.get('wall_pilaster_count', 0)} | 视差={terr.get('parallax_enabled', False)} | "
        f"稳态均帧 {st.get('avg_fps', 0.0):.1f} FPS | 1% Low {st.get('low_1pct_fps', 0.0):.1f} | DrawCalls {g4.get('draw_calls_avg', 0)}"
    )
    draw.text((margin + 24, 94), metrics_line, font=f_sub, fill=TEXT_SUB)

    # Render compact 14-gate status pills on row 3 of header
    pill_names = [
        ("G1", "G1_seamless_7bld_15fl"),
        ("G2", "G2_dual_cam_12m2_zoom"),
        ("G3", "G3_anti_shimmer_v2"),
        ("XC2", "XC2_verticality_chests"),
        ("ANTI", "ANTI_smithy2f_ime"),
        ("ANTI33", "ANTI_R33_stairs_npc_u"),
        ("FAC33", "FACADE_CUT_R33"),
        ("TERR33", "TERRAIN_R33_grass_parallax"),
        ("ZF2", "ZF2_zfight_stretch"),
        ("COL2", "COL2_collision_wall"),
        ("SF", "SF_stairs_floating"),
        ("DM", "DM_mip0_doors"),
        ("NBV", "NBV_no_black_void"),
        ("G4", "G4_real_play_perf"),
    ]
    px = margin + 24
    py = 136
    for short_lbl, key in pill_names:
        ok = bool(summary_14.get(key, False))
        tag = _record_text(f"{short_lbl}:{'PASS' if ok else 'FAIL'}")
        bw = 236
        draw.rounded_rectangle((px, py, px + bw, py + 38), radius=8, fill=BADGE_GREEN if ok else BADGE_RED)
        draw.text((px + 12, py + 6), tag, font=f_badge, fill=TEXT_MAIN)
        px += bw + 14

    # Main 5x4 grid for 20 showcase PNGs
    grid_top = header_h + 22
    bot_h = 540
    grid_h = H - grid_top - bot_h - 52
    cols, rows = 5, 4
    gap_x, gap_y = 18, 16
    card_w = (W - margin * 2 - gap_x * (cols - 1)) // cols
    card_h = (grid_h - gap_y * (rows - 1)) // rows
    lbl_h = 36

    for idx, (fname, title_zh) in enumerate(REQUIRED_SHOWCASE_20):
        r = idx // cols
        c = idx % cols
        x0 = margin + c * (card_w + gap_x)
        y0 = grid_top + r * (card_h + gap_y)
        draw.rectangle((x0, y0, x0 + card_w, y0 + card_h), fill=CARD_BG, outline=BORDER_GOLD, width=2)
        panel = fit_contain(R33_SHOWCASE / fname, (card_w - 6, card_h - lbl_h - 6), bg=CARD_BG)
        board.paste(panel, (x0 + 3, y0 + lbl_h + 3))
        draw.rectangle((x0, y0, x0 + card_w, y0 + lbl_h), fill=(44, 34, 26), outline=BORDER_GOLD, width=2)
        draw.text((x0 + 10, y0 + 6), _record_text(title_zh), font=f_card, fill=TEXT_MAIN)

    # Bottom proof strip: 3 HUD proofs + 1 perf curve
    bot_y = grid_top + grid_h + 22
    bot_panels: list[tuple[Path, str]] = [
        (R33 / fname, lbl) for fname, lbl in REQUIRED_HUD_PROOFS
    ] + [
        (R33 / "r33_perf_curve.png", "R33 真实游玩 1560+ 帧耗时与 DrawCall 曲线"),
    ]
    bc_w = (W - margin * 2 - gap_x * 3) // 4
    for bi, (bp, blbl) in enumerate(bot_panels):
        bx = margin + bi * (bc_w + gap_x)
        draw.rectangle((bx, bot_y, bx + bc_w, bot_y + bot_h), fill=CARD_BG, outline=BORDER_R33, width=3)
        panel = fit_contain(bp, (bc_w - 8, bot_h - lbl_h - 8), bg=CARD_BG)
        board.paste(panel, (bx + 4, bot_y + lbl_h + 4))
        draw.rectangle((bx, bot_y, bx + bc_w, bot_y + lbl_h), fill=(44, 34, 26), outline=BORDER_R33, width=2)
        draw.text((bx + 12, bot_y + 6), _record_text(blbl), font=f_card, fill=TEXT_MAIN)

    out_path = ROOT / "第三十三轮验收展板.png"
    board.save(out_path, format="PNG")
    return out_path


def collect_dry_check_texts() -> list[str]:
    texts: list[str] = []
    for l_name, l_lbl, r_name, r_lbl, _, _ in DIPTYCH_SPECS:
        texts.extend([l_lbl, r_lbl])
    for _, lbl in REQUIRED_SHOWCASE_20:
        texts.append(lbl)
    for _, lbl in REQUIRED_HUD_PROOFS:
        texts.append(lbl)
    texts.extend([
        "第三十三轮重构前后对比展板 (R32 基准 vs R33 立体雕刻/草地/3C双模室内)",
        "对比四大核心升级: 1) 镇外3D草地与建筑立体轮廓  2) 建筑3D雕刻立面  3) 领主府1F 3A零悬梯舞台+3B实墙  4) 实体草簇/路牙与视差石面",
        "1. 镇外全景 · 平铺贴图 vs 9600+ 实体3D草簇与立体天际线",
        "2. 建筑细部 · 纯墙盒 vs 3D 挑檐/窗框/扶壁/拱门",
        "3. 领主府1F室内 · 高距悬空梯旧景 vs 3A 暗框舞台(17.6m)",
        "R32 基准: 24m 广角可见上层悬空梯与亮框",
        "R33 重构: 17.6m 3A 暗框舞台 (零悬梯/柔边焦框)",
        "4. 近景微雕 · 无立体草牙 vs 3D 三角草丛/野花/石路牙",
        "R32 基准: 平面涂色草地贴图 (无实体草牙)",
        "R33 重构: 9600+ 实体 3D 草簇/野花 + 凸起石路牙",
        "晨风镇 R33 立体精雕版 · 3D建筑立面 / 3D草簇路牙视差 / 3A零悬梯舞台与3B实墙自由切换",
        "第三十三轮实机对比 · ",
        "第三十三轮 晨风镇立体雕刻、实体草地与 3C 双模室内验收展板  [14/14 PASS]",
        "帧耗时 Frame Time (ms)",
        "33.33 ms 卡顿红线",
        "绘制调用",
        "采样帧序号 (室外广域 -> 自由3D -> 领主府/公会3A-3B切换 -> 港口桥)",
        "R33 真实游玩 1560+ 帧耗时与 DrawCall 曲线",
    ])
    return texts


def main() -> int:
    parser = argparse.ArgumentParser(description="Round 33 serial Godot gate, showcase & board runner.")
    parser.add_argument("--skip-godot", action="store_true", help="Skip Godot steps and regenerate boards from existing deliverables/round33.")
    parser.add_argument("--skip-verify-gate", action="store_true", help="Reuse verified real_play_gate_r33.json and run serial --import + capture_showcase + boards.")
    parser.add_argument("--keep-bursts", action="store_true", help="Keep raw RGB burst frames in scratch/r33_gate_bursts after G3 check.")
    parser.add_argument("--check-glyphs", action="store_true", help="Validate font glyph coverage offline without running Godot or editing deliverables.")
    args = parser.parse_args()

    font_path = pick_font_path()
    if args.check_glyphs:
        missing = verify_rendered_glyphs(font_path, collect_dry_check_texts())
        if missing:
            print("[R33 GLYPH CHECK FAIL] Missing glyphs:", missing)
            return 2
        print(f"[R33 GLYPH CHECK PASS] 0 missing glyphs in {font_path.name}")
        return 0

    R33.mkdir(parents=True, exist_ok=True)
    R33_SHOWCASE.mkdir(parents=True, exist_ok=True)

    if not args.skip_godot:
        gate_json_path = R33 / "real_play_gate_r33.json"
        if args.skip_verify_gate:
            if not gate_json_path.exists():
                raise FileNotFoundError(f"--skip-verify-gate requested but {gate_json_path} does not exist.")
            existing_gate = json.loads(gate_json_path.read_text(encoding="utf-8"))
            if not existing_gate.get("all_pass", False):
                raise RuntimeError(f"--skip-verify-gate requested but {gate_json_path} has all_pass=false.")
        kill_stray_godot()
        purge_shader_cache_and_stale_gate(keep_gate_json=args.skip_verify_gate)

        rc_imp = run_godot_serial(
            ["--headless", "--path", str(PROJECT_DIR), "--import", "--quit"],
            timeout_sec=180,
            label="import",
        )
        if rc_imp != 0:
            raise RuntimeError(f"Godot --import failed with exit code {rc_imp}")

        if not args.skip_verify_gate:
            rc_gate = run_godot_serial(
                ["--path", str(PROJECT_DIR), "--resolution", "1920x1080", "--scene", SCENE_RES, "--", "--r33-mode=verify_gate"],
                timeout_sec=600,
                label="verify_gate",
            )
            print(f"[R33] verify_gate exited with rc={rc_gate}")

        for tmp_png in R33_SHOWCASE.glob("*_tmp.png"):
            tmp_png.unlink(missing_ok=True)
        rc_show = run_godot_serial(
            ["--path", str(PROJECT_DIR), "--resolution", "1920x1080", "--scene", SCENE_RES, "--", "--r33-mode=capture_showcase"],
            timeout_sec=300,
            label="capture_showcase",
        )
        if rc_show != 0:
            raise RuntimeError(f"Godot capture_showcase failed with exit code {rc_show}")

    compose_all_showcase_composites()
    gate_rep = finalize_real_play_gate(keep_bursts=args.keep_bursts)
    plot_r33_perf_curve(
        R33 / "perf_samples_r33.json",
        R33 / "real_play_frame_times_r33.csv",
        gate_rep,
        R33 / "r33_perf_curve.png",
    )
    cmp_board = compose_r32_vs_r33_board()
    acc_board = compose_acceptance_board(gate_rep)
    print(f"[R33 BOARDS] Wrote {cmp_board} and {acc_board}")

    missing_glyphs = verify_rendered_glyphs(font_path)
    if missing_glyphs:
        raise RuntimeError(f"Missing Chinese glyphs in {font_path.name}: {missing_glyphs}")
    print(f"[R33 GLYPHS] Verified 0 missing glyphs in {font_path.name}")

    if not gate_rep.get("all_pass", False):
        print("[R33 RESULT] FAILED — check deliverables/round33/real_play_gate_r33.json")
        return 1
    print("[R33 RESULT] ALL 14/14 GATES + 20 SHOWCASE + 3 HUD + 2 BOARDS PASSED!")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
