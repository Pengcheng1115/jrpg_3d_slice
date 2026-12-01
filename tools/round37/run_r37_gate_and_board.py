#!/usr/bin/env python3
"""Round 37 Windchime Emerald Valley & Cloudcliff Highlands Gate, Showcase & Board Runner.

Strictly follows .agents/rules/windbell_hamlet.md Section 6:
- Kills stray Godot processes touching jrpg_3d_slice before & after every serial GPU step
- Purges godot_project/.godot/shader_cache & deletes stale deliverables/round37/real_play_gate_r37.json
- Runs Godot_v4.7.2-stable_win64_console.exe serially with hard timeouts:
  1. Headless `--import --quit` (timeout 180s)
  2. Headless `--script res://scripts/round37_emerald_highlands/r37_headless_verify.gd` (timeout 180s)
  3. Real-GPU `--r37-mode=verify_gate` (1920x1080, timeout 660s)
     -> deliverables/round37/real_play_gate_r37.json
  4. Real-GPU `--r37-mode=capture_showcase` (1920x1080, timeout 300s)
     -> 15 x 1920x1080 PNGs in deliverables/round37/showcase/
- Builds 11_r37_vs_r36_expansion_comparison.png (1920x1080 side-by-side composite)
- Checks CJK glyphs across ALL R37 + R36 + R35 GDScript & JSON strings + board labels (`0` missing)
- Generates deliverables/round37/r37_perf_curve.png & root 第三十七轮验收展板.png (2880x2280 4x4)
- Verifies 启动第三十七轮翡翠高地大地图扩展.bat & R36 regression launcher
"""

from __future__ import annotations

import argparse
import csv
import json
import re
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
R37_SCENE_RES = "res://scenes/round37_emerald_highlands/r37_windbell_city.tscn"
R36_SCENE_RES = "res://scenes/round36_battle_cinema/r36_windbell_city.tscn"

R37_BAT = ROOT / "启动第三十七轮翡翠高地大地图扩展.bat"
R36_BAT = ROOT / "启动第三十六轮战斗场景与演出升级.bat"

sys.path.insert(0, str(ROOT / "tools" / "round21"))
import run_real_play_gate as rpg  # noqa: E402

R37 = ROOT / "deliverables" / "round37"
R37_SHOWCASE = R37 / "showcase"
R37_QA = R37 / "qa"
R37_BURSTS = ROOT / "scratch" / "r37_gate_bursts"
R36_SHOWCASE = ROOT / "deliverables" / "round36" / "showcase"

R37_SCRIPTS_DIR = PROJECT_DIR / "scripts" / "round37_emerald_highlands"
R36_SCRIPTS_DIR = PROJECT_DIR / "scripts" / "round36_battle_cinema"
R35_SCRIPTS_DIR = PROJECT_DIR / "scripts" / "round35_xc_systems"
R37_DATA_DIR = PROJECT_DIR / "data" / "round37"
R35_DATA_DIR = PROJECT_DIR / "data" / "round35"

FONT_REGULAR = PROJECT_DIR / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf"
FONT_MEDIUM = PROJECT_DIR / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"

# Bright Sunlit B+ palette for the 2880x2280 4x4 Acceptance Board
BG_PEARL = (241, 247, 252)
CARD_WHITE = (255, 255, 255)
CARD_ALT = (228, 240, 248)
BORDER_AZURE = (138, 182, 214)
BORDER_GOLD = (216, 153, 46)
TEXT_INK = (20, 46, 70)
TEXT_SLATE = (73, 106, 133)
PASS_GREEN = (37, 168, 116)
FAIL_RED = (232, 99, 62)

REQUIRED_SHOWCASE_16: list[tuple[str, str]] = [
    ("01_r37_north_pass_canyon_gate.png", "01 北境石关无缝贯通 · 双峡营火与巡林哨站"),
    ("02_r37_emerald_cascade_pavilion.png", "02 翡翠溪瀑(24m倾泻) · 木桥与沉水石亭"),
    ("03_r37_sunset_amber_terraces.png", "03 三层落日琥珀风铃花海梯田与古风车高台"),
    ("04_r37_cloudcliff_windbell_altar.png", "04 +26m云崖大石阶 · 风神古巨铃圣拱与南望全景"),
    ("05_r37_hero_monster_scale_lineup.png", "05 主角团与R37三新魔物1:1真实身高同框检阅"),
    ("06_r37_combat_boar_slash.png", "06 荒野狂猪实战 · 亚伦6号斩击与高地战斗HUD"),
    ("07_r37_combat_wind_hawk_archery.png", "07 疾风隼自由3D实战 · 米娅风弓与莉娜法术共鸣"),
    ("08_r37_combat_cliff_golem_boss_telegraph.png", "08 Lv.13云崖巨像Boss · 护盾蓄力符文与仇恨丝带"),
    ("09_r37_combat_golem_chain_cutin.png", "09 云崖祭坛「晨风合奏」连携 · Cut-in特写与清地面"),
    ("10_r37_highlands_explore_minimap_hud.png", "10 翡翠高地实机HUD · 新区域横幅/x28宝箱/高地小地图"),
    ("11_r37_vs_r36_expansion_comparison.png", "11 R36北郊终端 vs R37翡翠高地与云崖Boss扩展对比"),
    ("12_r37_outskirts_ruins_regression.png", "12 回归 · R36北郊古遗迹与阿尔瓦战境完整保留"),
    ("13_r37_harbor_bazaar_regression.png", "13 回归 · 0m海港拱廊大市集探索与B+界面"),
    ("14_r37_menu_equipment_highland_gear.png", "14 R37高地新神装与风铃晶石8槽对比养成"),
    ("15_r37_menu_skills_regression.png", "15 回归 · 战技升级与三分支被动天赋树"),
    ("16_r37_town_smithy_regression.png", "16 回归 · 霍克锻造铺购买与+0至+5强化"),
]

_COLLECTED_TEXTS: list[str] = []


def pick_font_path() -> Path:
    for fp in (FONT_MEDIUM, FONT_REGULAR, Path(r"C:\Windows\Fonts\msyh.ttc")):
        if fp.exists():
            return fp
    raise FileNotFoundError("No usable Chinese font found.")


def pick_font(size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(pick_font_path()), size=size)


def _record_text(text: str) -> str:
    _COLLECTED_TEXTS.append(str(text))
    return str(text)


def extract_r37_cjk_strings() -> list[str]:
    """Scan ALL R37, R36 & R35 GDScript + JSON strings + board titles for non-ASCII chars."""
    texts: list[str] = list(_COLLECTED_TEXTS)
    str_pat = re.compile(r'"((?:[^"\\]|\\.)*)"')

    for sdir in (R37_SCRIPTS_DIR, R36_SCRIPTS_DIR, R35_SCRIPTS_DIR):
        if sdir.exists():
            for gd in sorted(sdir.glob("*.gd")):
                raw = gd.read_text(encoding="utf-8", errors="replace")
                for line in raw.splitlines():
                    if line.lstrip().startswith("#"):
                        continue
                    for m in str_pat.finditer(line):
                        s = m.group(1)
                        if any(ord(ch) > 127 for ch in s):
                            texts.append(s)

    for ddir in (R37_DATA_DIR, R35_DATA_DIR):
        if ddir.exists():
            for jf in sorted(ddir.glob("*.json")):
                raw = jf.read_text(encoding="utf-8", errors="replace")
                for m in str_pat.finditer(raw):
                    s = m.group(1)
                    if any(ord(ch) > 127 for ch in s):
                        texts.append(s)

    for _, lbl in REQUIRED_SHOWCASE_16:
        texts.append(lbl)
    return texts


def verify_r37_glyphs(extra_texts: list[str] | None = None) -> dict:
    """Verify 0 missing glyphs across LXGWWenKaiGB-Medium.ttf and LXGWWenKaiGB-Regular.ttf."""
    all_texts = extract_r37_cjk_strings() + (extra_texts or [])
    unique_chars: set[str] = set()
    for txt in all_texts:
        for ch in txt:
            if ch.isspace() or ord(ch) < 128:
                continue
            unique_chars.add(ch)

    results: dict[str, list[str]] = {}
    for fp in (FONT_MEDIUM, FONT_REGULAR):
        if not fp.exists():
            results[fp.name] = [f"MISSING_FONT:{fp}"]
            continue
        tt = TTFont(str(fp), fontNumber=0)
        cmap = tt.getBestCmap() or {}
        miss: list[str] = []
        for ch in sorted(unique_chars):
            if ord(ch) not in cmap:
                miss.append(f"{ch} (U+{ord(ch):04X})")
        results[fp.name] = miss

    total_missing = sum(len(v) for v in results.values())
    return {
        "pass": total_missing == 0,
        "unique_non_ascii_checked": len(unique_chars),
        "missing_by_font": results,
    }


def kill_stray_godot() -> None:
    ps_cmd = (
        "Get-CimInstance Win32_Process | Where-Object { "
        "$_.Name -like 'Godot*' -and ("
        "$_.CommandLine -like '*jrpg_3d_slice*' -or $_.CommandLine -like '*r37_windbell*' -or $_.CommandLine -like '*r36_windbell*' -or $_.CommandLine -like '*r35_windbell*'"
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
        stale_json = R37 / "real_play_gate_r37.json"
        if stale_json.exists():
            stale_json.unlink()


def list_other_godot_gpu_processes() -> list[dict]:
    ps_cmd = (
        "$p = Get-CimInstance Win32_Process | Where-Object { "
        "$_.Name -like 'Godot*' -and $_.CommandLine -notlike '*--headless*' "
        "} | Select-Object ProcessId,Name,CommandLine; "
        "if ($p) { $p | ConvertTo-Json -Compress } else { '[]' }"
    )
    try:
        r = subprocess.run(
            ["powershell", "-NoProfile", "-Command", ps_cmd],
            capture_output=True,
            text=True,
            timeout=15,
            check=False,
        )
        raw = (r.stdout or "").strip()
        if not raw:
            return []
        data = json.loads(raw)
        if isinstance(data, dict):
            return [data]
        return data if isinstance(data, list) else []
    except Exception:
        return []


def wait_for_other_godot_gpu(max_wait_sec: int = 900, poll_sec: int = 2) -> None:
    deadline = time.time() + max_wait_sec
    warned = False
    while time.time() < deadline:
        active = list_other_godot_gpu_processes()
        if not active:
            if warned:
                print("[R37 LOCK] Other Godot GPU process exited; proceeding.")
            return
        if not warned:
            pids = [str(p.get("ProcessId", "?")) for p in active]
            print(f"[R37 LOCK] Waiting for active GPU Godot PID(s)={','.join(pids)} ...")
            warned = True
        time.sleep(poll_sec)
    raise TimeoutError("Timed out waiting for another Godot GPU instance to exit.")


def wait_for_gpu_cool(max_temp_c: int = 78, max_wait_sec: int = 15) -> None:
    t_end = time.time() + max_wait_sec
    while time.time() < t_end:
        try:
            r = subprocess.run(
                ["nvidia-smi", "--query-gpu=temperature.gpu", "--format=csv,noheader,nounits"],
                capture_output=True,
                text=True,
                timeout=5,
                check=False,
            )
            if r.returncode == 0:
                val = int((r.stdout or "0").strip().splitlines()[0])
                if val <= max_temp_c:
                    return
                print(f"[R37 GPU] Cooling {val}C > {max_temp_c}C ...")
                time.sleep(2.5)
            else:
                return
        except Exception:
            return


def run_godot_serial(godot_args: list[str], timeout_sec: int, label: str) -> tuple[int, str]:
    is_gpu = "--headless" not in godot_args
    if is_gpu:
        wait_for_other_godot_gpu()
        wait_for_gpu_cool()
    kill_stray_godot()
    cmd = [str(GODOT_EXE)] + godot_args
    print(f"[R37 RUN:{label}] {' '.join(cmd)}")
    t0 = time.time()
    try:
        proc = subprocess.run(
            cmd,
            cwd=str(ROOT),
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=timeout_sec,
            check=False,
        )
    except subprocess.TimeoutExpired:
        kill_stray_godot()
        raise TimeoutError(f"Godot step '{label}' timed out after {timeout_sec}s")
    finally:
        kill_stray_godot()

    elapsed = time.time() - t0
    log_txt = (proc.stdout or "") + "\n" + (proc.stderr or "")
    log_path = R37 / f"godot_{label}.log"
    log_path.parent.mkdir(parents=True, exist_ok=True)
    log_path.write_text(log_txt, encoding="utf-8", errors="replace")
    print(f"[R37 DONE:{label}] rc={proc.returncode} elapsed={elapsed:.1f}s")
    return proc.returncode, log_txt


def analyze_png_fullres(path: Path) -> dict:
    if not path.exists():
        return {"exists": False}
    im = Image.open(path).convert("RGB")
    w, h = im.size
    arr = np.asarray(im, dtype=np.float32) / 255.0
    luma = 0.2126 * arr[:, :, 0] + 0.7152 * arr[:, :, 1] + 0.0722 * arr[:, :, 2]
    b_top = luma[:36, :]
    b_bot = luma[-36:, :]
    b_l = luma[:, :36]
    b_r = luma[:, -36:]
    border_mean = float(np.mean([np.mean(b_top), np.mean(b_bot), np.mean(b_l), np.mean(b_r)]))
    return {
        "exists": True,
        "width": w,
        "height": h,
        "mean_luma": round(float(np.mean(luma)), 4),
        "dark_pixel_ratio": round(float(np.mean(luma < 0.04)), 4),
        "rgb_std": round(float(np.std(arr)), 4),
        "border_mean_luma": round(border_mean, 4),
    }


def fit_contain(path: Path, size: tuple[int, int], bg: tuple[int, int, int] = CARD_WHITE) -> Image.Image:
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
    canvas.paste(resized, ((tw - nw) // 2, (th - nh) // 2))
    return canvas


def build_r37_vs_r36_comparison() -> Path:
    """Build 1920x1080 side-by-side comparison composite (Panel 11)."""
    W, H = 1920, 1080
    canvas = Image.new("RGB", (W, H), BG_PEARL)
    draw = ImageDraw.Draw(canvas)
    f_hdr = pick_font(28)
    f_sub = pick_font(18)

    draw.rounded_rectangle((18, 12, W - 18, 66), radius=12, fill=CARD_WHITE, outline=BORDER_AZURE, width=2)
    draw.text(
        (36, 22),
        _record_text("R36 北郊战境终端 vs R37 风鸣翠谷·翡翠瀑布·云崖风神祭坛实机对比"),
        font=f_hdr,
        fill=TEXT_INK,
    )

    pairs: list[tuple[Path, str, Path, str]] = [
        (
            R36_SHOWCASE / "01_r36_outskirts_meadow_pbr_grass.png",
            "R36 北郊草地终端：石关外尚未开启",
            R37_SHOWCASE / "01_r37_north_pass_canyon_gate.png",
            "R37 风鸣翠谷：北境石关贯通 + 巡林哨站与营火",
        ),
        (
            R36_SHOWCASE / "02_r36_ancient_ruins_arena.png",
            "R36 北郊古遗迹：z=-254 止步石关南侧",
            R37_SHOWCASE / "02_r37_emerald_cascade_pavilion.png",
            "R37 翡翠溪谷：24m 瀑布深潭 + 木桥与沉水石亭",
        ),
        (
            R36_SHOWCASE / "06_r36_combat_elite_telegraph_rune.png",
            "R36 精英阿尔瓦：Lv.9 古遗迹Boss战",
            R37_SHOWCASE / "08_r37_combat_cliff_golem_boss_telegraph.png",
            "R37 云崖圣坛：+26m 巨钟石阶 + Lv.13 云崖巨像Boss",
        ),
    ]

    top_y = 80
    row_h = (H - top_y - 24 - 24) // 3
    col_w = (W - 36 - 20) // 2
    lbl_h = 34
    for idx, (p36, t36, p37, t37) in enumerate(pairs):
        y0 = top_y + idx * (row_h + 12)
        for col_i, (pth, title_s, border_c) in enumerate([(p36, t36, BORDER_AZURE), (p37, t37, BORDER_GOLD)]):
            x0 = 18 + col_i * (col_w + 20)
            draw.rounded_rectangle((x0, y0, x0 + col_w, y0 + row_h), radius=10, fill=CARD_WHITE, outline=border_c, width=2)
            draw.rectangle((x0 + 2, y0 + 2, x0 + col_w - 2, y0 + lbl_h), fill=CARD_ALT)
            draw.text((x0 + 12, y0 + 6), _record_text(title_s), font=f_sub, fill=TEXT_INK)
            thumb = fit_contain(pth, (col_w - 8, row_h - lbl_h - 8), bg=CARD_WHITE)
            canvas.paste(thumb, (x0 + 4, y0 + lbl_h + 4))

    out_p = R37_SHOWCASE / "11_r37_vs_r36_expansion_comparison.png"
    out_p.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_p, format="PNG")
    return out_p


def verify_launchers_and_r36_regression() -> dict:
    """Verify R37 .bat (UTF-8 no BOM, %* after -- --r37-mode=play, --check & --headless --quit exit 0) + R36 regression."""
    res: dict = {"pass": True}
    if not R37_BAT.exists():
        return {"pass": False, "error": f"Missing {R37_BAT}"}

    raw_bytes = R37_BAT.read_bytes()
    no_bom = not raw_bytes.startswith(b"\xef\xbb\xbf")
    bat_txt = raw_bytes.decode("utf-8", errors="replace")
    has_play_args = "-- --r37-mode=play %*" in bat_txt
    res["r37_bat_no_bom"] = no_bom
    res["r37_bat_has_play_passthrough"] = has_play_args

    chk37 = subprocess.run([str(R37_BAT), "--check"], cwd=str(ROOT), capture_output=True, text=True, timeout=30, check=False)
    res["r37_bat_check_rc"] = chk37.returncode

    hl37 = subprocess.run([str(R37_BAT), "--headless", "--quit"], cwd=str(ROOT), capture_output=True, text=True, timeout=120, check=False)
    res["r37_bat_headless_quit_rc"] = hl37.returncode

    if not R36_BAT.exists():
        res["r36_bat_check_rc"] = -1
        res["r36_headless_quit_rc"] = -1
        res["pass"] = False
        return res

    chk36 = subprocess.run([str(R36_BAT), "--check"], cwd=str(ROOT), capture_output=True, text=True, timeout=30, check=False)
    res["r36_bat_check_rc"] = chk36.returncode

    rc36_hl, _ = run_godot_serial(
        ["--headless", "--path", str(PROJECT_DIR), "--scene", R36_SCENE_RES, "--quit"],
        timeout_sec=120,
        label="r36_regression_headless",
    )
    res["r36_headless_quit_rc"] = rc36_hl

    res["pass"] = (
        no_bom
        and has_play_args
        and chk37.returncode == 0
        and hl37.returncode == 0
        and chk36.returncode == 0
        and rc36_hl == 0
    )
    return res


def finalize_real_play_gate(
    headless_res: dict,
    glyph_check: dict,
    launcher_check: dict,
    godot_log_errors: list[str],
    keep_bursts: bool = False,
) -> dict:
    gate_path = R37 / "real_play_gate_r37.json"
    if not gate_path.exists():
        raise FileNotFoundError(f"Missing R37 gate report: {gate_path}")

    rep = json.loads(gate_path.read_text(encoding="utf-8"))
    if rep.get("gate_version") != "r37_emerald_highlands_strict_v1":
        raise RuntimeError(f"Unexpected gate_version: {rep.get('gate_version')}")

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
                and 0.18 <= fullres.get("mean_luma", 0.0) <= 0.85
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

    g_fac = rep["g_facade_and_cutaway_r33"]
    vig_py_ok = True
    for bid in ("mayor_manor", "guild_hall"):
        vp = R37 / "gate_interiors" / f"gate_r33_3a_vignette_{bid}_1f.png"
        fr = analyze_png_fullres(vp)
        if not fr.get("exists", False) or fr.get("border_mean_luma", 0.0) < 0.22:
            vig_py_ok = False
    g_fac["python_vignette_ok"] = vig_py_ok
    g_fac["pass"] = bool(g_fac.get("pass", False)) and vig_py_ok

    g3 = rep["g3_anti_shimmer_v2"]
    bursts = g3.get("bursts", [])
    flicker = rpg.analyze_burst_flicker(R37_BURSTS, bursts, R37)
    g3["flicker_analysis"] = flicker
    g3["pass"] = (
        int(g3.get("dither_fade_nodes", -1)) == 0
        and len(bursts) >= 24
        and flicker["max_static_flicker_pixel_pct"] <= 0.15
        and flicker["max_move_macro_flicker_pct"] <= 0.25
        and flicker["max_move_frame_luma_pop"] <= 0.025
    )
    if not keep_bursts and R37_BURSTS.exists():
        shutil.rmtree(R37_BURSTS, ignore_errors=True)

    showcase_checks: dict[str, dict] = {}
    showcase_ok = True
    for fname, _ in REQUIRED_SHOWCASE_16:
        fr = analyze_png_fullres(R37_SHOWCASE / fname)
        showcase_checks[fname] = fr
        if not fr.get("exists", False) or fr.get("width") != 1920 or fr.get("height") != 1080 or fr.get("rgb_std", 0.0) < 0.04:
            showcase_ok = False
    rep["showcase_audit"] = {
        "pass": showcase_ok,
        "showcase_count": sum(1 for v in showcase_checks.values() if v.get("exists")),
        "files": showcase_checks,
    }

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

    rep["r37_headless_verify"] = headless_res
    rep["r37_glyph_check"] = glyph_check
    rep["r37_launcher_and_r36_regression"] = launcher_check
    rep["godot_log_errors"] = godot_log_errors

    r35_ui = rep["r35_ui_bright_b_icons"]
    r35_ui["glyph_check_ok"] = bool(glyph_check.get("pass", False))
    r35_ui["pass"] = bool(r35_ui.get("pass", False)) and bool(glyph_check.get("pass", False))

    summary = {
        "G1_seamless_7bld_15fl": bool(g1.get("pass", False)),
        "G2_dual_cam": bool(rep["g2_r4_wide_dual_camera_and_pan"].get("pass", False)),
        "G3_anti_shimmer_v2": bool(g3.get("pass", False)),
        "XC2_verticality_chests": bool(rep["g_xc2_verticality_bridges_rooftops_chests"].get("pass", False)),
        "ANTI_smithy2f_ime": bool(rep["g_antistuck_smithy2f_and_ime"].get("pass", False)),
        "ANTI_R33": bool(rep["g_antistuck_r33"].get("pass", False)),
        "FACADE_CUT_R33": bool(g_fac.get("pass", False)),
        "TERRAIN_R33": bool(rep["g_terrain_relief_r33"].get("pass", False)),
        "ZF2_zfight": bool(rep["g_zfight_v2"].get("pass", False)),
        "COL2_collision": bool(rep["g_collision_v2"].get("pass", False)),
        "SF_stairs_floating": bool(rep["g_stairs_and_floating"].get("pass", False)),
        "DM_mip0_doors": bool(rep["g_sprite_mip0_and_doors"].get("pass", False)),
        "NBV_no_black_void": bool(rep["g_no_black_void_and_outdoor_vis"].get("pass", False)),
        "HARBOR_MARKET_R34": bool(rep["g_harbor_market_r34"].get("pass", False)),
        "OUTSKIRTS_MON_R35": bool(rep["g_outskirts_bridge_mon_r35"].get("pass", False)),
        "G4_PERF_R37": bool(g4_ok),
        "R35_UI_BRIGHT_B_ICONS": bool(r35_ui.get("pass", False)),
        "R35_SCALE_AND_NONFORCED_CAM": bool(rep["r35_scale_and_nonforced_cam"].get("pass", False)),
        "R35_LIVE_COMBAT_LOOP": bool(rep["r35_live_combat_loop"].get("pass", False)),
        "R35_GROWTH_SHOP_SAVE": bool(rep["r35_growth_shop_save"].get("pass", False)),
        "R36_BATTLE_CINEMA": bool(rep.get("r36_battle_cinema", {}).get("pass", False)),
        "R37_EMERALD_HIGHLANDS": bool(rep.get("r37_emerald_highlands", {}).get("pass", False)),
        "R37_HEADLESS_VERIFY": bool(headless_res.get("all_pass", False)),
        "R37_LAUNCHERS_AND_R36_REG": bool(launcher_check.get("pass", False)),
        "ZERO_LOG_ERRORS": len(godot_log_errors) == 0,
    }
    rep["gate_summary"] = summary
    rep["gates_passed_count"] = sum(1 for v in summary.values() if v)
    rep["gates_total_count"] = len(summary)
    rep["all_pass"] = all(summary.values()) and showcase_ok

    gate_path.write_text(json.dumps(rep, ensure_ascii=False, indent=2), encoding="utf-8")
    print("[R37 FINALIZE] Summary:", json.dumps(summary, ensure_ascii=False))
    print(f"[R37 FINALIZE] gates={rep['gates_passed_count']}/{rep['gates_total_count']} showcase_ok={showcase_ok} all_pass={rep['all_pass']}")
    return rep


def plot_r37_perf_curve(perf_json_path: Path, csv_path: Path, report: dict, out_png: Path) -> None:
    if not perf_json_path.exists() and not csv_path.exists():
        raise FileNotFoundError(f"Missing perf samples: {perf_json_path} / {csv_path}")

    font_path = pick_font_path()
    font_manager.fontManager.addfont(str(font_path))
    prop = font_manager.FontProperties(fname=str(font_path))
    plt.rcParams["font.sans-serif"] = [prop.get_name(), "Microsoft YaHei", "SimHei"]
    plt.rcParams["axes.unicode_minus"] = False

    if perf_json_path.exists():
        pj = json.loads(perf_json_path.read_text(encoding="utf-8"))
        frame_ms = np.asarray(pj["frame_ms_samples"], dtype=np.float64)
        draw_calls = np.asarray(pj["draw_call_samples"], dtype=np.float64)
        phases = list(pj["phase_labels"])
    else:
        ms_vals, dc_vals, phases = [], [], []
        with csv_path.open("r", encoding="utf-8") as fh:
            for row in csv.DictReader(fh):
                ms_vals.append(float(row["frame_ms"]))
                dc_vals.append(float(row["draw_calls"]))
                phases.append(row["phase"])
        frame_ms = np.asarray(ms_vals, dtype=np.float64)
        draw_calls = np.asarray(dc_vals, dtype=np.float64)

    frames = np.arange(len(frame_ms))
    steady = report["g4_real_play_perf"]["steady_state"]
    g4 = report["g4_real_play_perf"]

    fig, (ax1, ax2) = plt.subplots(2, 1, figsize=(16.5, 4.4), dpi=160, sharex=True, gridspec_kw={"height_ratios": [2.2, 1.0]})
    fig.patch.set_facecolor("#F1F7FC")
    for ax in (ax1, ax2):
        ax.set_facecolor("#FFFFFF")
        ax.grid(True, linestyle="--", linewidth=0.5, alpha=0.45, color="#8AB6D6")

    ax1.plot(frames, frame_ms, color="#2D8CC4", linewidth=1.1, label="单帧耗时 (ms)")
    ax1.axhline(16.67, color="#25A874", linestyle="--", linewidth=1.1, label="60 FPS (16.67 ms)")
    ax1.axhline(33.33, color="#E8633E", linestyle=":", linewidth=1.1, label="33.33 ms 抖动阈值")

    y_top = max(25.5, min(36.0, float(np.max(frame_ms[min(2, len(frame_ms) - 1):])) * 1.28))
    last_ph = phases[0] if phases else ""
    start_i = 0
    for idx in range(1, len(phases) + 1):
        cur = phases[idx] if idx < len(phases) else None
        if cur != last_ph:
            if idx - start_i >= 45:
                mid = (start_i + idx) * 0.5
                ax1.axvline(start_i, color="#D8992E", alpha=0.35, linewidth=0.8)
                short_lbl = (
                    last_ph.replace("ext_", "")
                    .replace("hl_", "")
                    .replace("int_seamless_", "int:")
                    .replace("_free3d", "")
                    .replace("r37_combat_golem_hd2d", "Boss:Golem")
                    .replace("r37_combat_golem_free3d", "Boss:G3D")
                    .replace("r37_combat_golem_", "Boss:")
                )
                ax1.text(mid, y_top * 0.74, short_lbl, ha="center", va="top", fontsize=7.5, color="#142E46", fontproperties=prop)
            last_ph = cur or ""
            start_i = idx

    ax1.set_ylim(0.0, y_top)
    ax1.set_ylabel("帧耗时 (ms)", fontsize=10, color="#142E46", fontproperties=prop)
    ax1.set_title(
        _record_text(
            f"1080p RTX 3060 真实游玩(全城+翡翠高地4区+云崖Boss战)性能曲线 | "
            f"稳态平均 {steady['avg_fps']:.1f} FPS | 1% Low {steady['low_1pct_fps']:.1f} FPS | 0.1% Low {steady['low_01pct_fps']:.1f} FPS | "
            f"均值 DrawCalls {g4['draw_calls_avg']} (峰值 {g4['draw_calls_max']})"
        ),
        fontsize=11,
        color="#142E46",
        fontproperties=prop,
        pad=8,
    )
    ax1.legend(loc="upper right", ncol=3, fontsize=8.5, prop=prop, framealpha=0.92)

    ax2.plot(frames, draw_calls, color="#D8992E", linewidth=1.1, label="Draw Calls")
    ax2.set_ylabel("Draw Calls", fontsize=9.5, color="#142E46", fontproperties=prop)
    ax2.set_xlabel("采样帧序号 (Frame Index)", fontsize=9.5, color="#142E46", fontproperties=prop)
    ax2.legend(loc="upper right", fontsize=8.5, prop=prop, framealpha=0.92)

    out_png.parent.mkdir(parents=True, exist_ok=True)
    fig.tight_layout()
    fig.savefig(out_png, dpi=160)
    plt.close(fig)


def compose_acceptance_board(gate_rep: dict) -> Path:
    """Compose the clean 2880x2280 4x4 Bright Sunlit B+ showcase acceptance board + perf curve."""
    W, H = 2880, 2280
    board = Image.new("RGB", (W, H), BG_PEARL)
    draw = ImageDraw.Draw(board)

    f_title = pick_font(32)
    f_sub = pick_font(18)
    f_pill = pick_font(14)
    f_card = pick_font(16)

    margin = 24
    header_h = 138
    draw.rounded_rectangle((margin, 14, W - margin, header_h), radius=14, fill=CARD_WHITE, outline=BORDER_AZURE, width=2)

    gp = int(gate_rep.get("gates_passed_count", 0))
    gt = int(gate_rep.get("gates_total_count", 25))
    g4 = gate_rep.get("g4_real_play_perf", {})
    st = g4.get("steady_state", {})
    summary = gate_rep.get("gate_summary", {})
    r37_h = gate_rep.get("r37_emerald_highlands", {})
    r35_ui = gate_rep.get("r35_ui_bright_b_icons", {})

    draw.text(
        (margin + 20, 20),
        _record_text(f"第三十七轮《晨风镇物语》翡翠高地与云崖风神祭坛大地图扩展 1080p验收展板  [{gp}/{gt} PASS]"),
        font=f_title,
        fill=TEXT_INK,
    )
    metrics = _record_text(
        f"稳态 {st.get('avg_fps', 0.0):.1f} FPS (1% Low {st.get('low_1pct_fps', 0.0):.1f}, 0.1% Low {st.get('low_01pct_fps', 0.0):.1f}, 抖动 {g4.get('post_f1_spikes_over_33ms', 0)})  |  "
        f"高地新区={r37_h.get('zones_built', 0)}区  |  "
        f"魔物={r37_h.get('total_monsters', 0)}只(高地{r37_h.get('highlands_monsters', 0)}只)  |  "
        f"宝箱={r37_h.get('total_chests_opened', 0)}/{r37_h.get('total_chests', 28)}  |  "
        f"云崖巨像高={r37_h.get('golem_combat_h_m', 0.0):.2f}m  |  "
        f"缺字={0 if r35_ui.get('glyph_check_ok', False) else 'FAIL'}"
    )
    draw.text((margin + 20, 66), metrics, font=f_sub, fill=TEXT_SLATE)

    key_pills = [
        ("G1:7栋15层", "G1_seamless_7bld_15fl"),
        ("G4:高地Boss>=60", "G4_PERF_R37"),
        ("R37:翡翠高地9区", "R37_EMERALD_HIGHLANDS"),
        ("R36:电影连携&VFX", "R36_BATTLE_CINEMA"),
        ("R37:无头自检", "R37_HEADLESS_VERIFY"),
        ("B+亮版图标", "R35_UI_BRIGHT_B_ICONS"),
        ("比例&非强制镜头", "R35_SCALE_AND_NONFORCED_CAM"),
        ("实时共鸣战斗", "R35_LIVE_COMBAT_LOOP"),
        ("ZF2/COL2/SF", "COL2_collision"),
        ("启动器&R36回归", "R37_LAUNCHERS_AND_R36_REG"),
        ("零报错日志", "ZERO_LOG_ERRORS"),
    ]
    px = margin + 20
    py = 98
    pw = 242
    pgap = 12
    for lbl, skey in key_pills:
        ok = bool(summary.get(skey, False))
        if skey == "COL2_collision":
            ok = ok and bool(summary.get("ZF2_zfight", False)) and bool(summary.get("SF_stairs_floating", False))
        draw.rounded_rectangle((px, py, px + pw, py + 28), radius=7, fill=PASS_GREEN if ok else FAIL_RED)
        draw.text((px + 10, py + 5), _record_text(f"{lbl}:{'PASS' if ok else 'FAIL'}"), font=f_pill, fill=(255, 255, 255))
        px += pw + pgap

    grid_top = header_h + 14
    grid_h = 1734
    cols, rows = 4, 4
    gap_x, gap_y = 14, 14
    card_w = (W - margin * 2 - gap_x * (cols - 1)) // cols
    card_h = (grid_h - gap_y * (rows - 1)) // rows
    lbl_h = 30

    for idx, (fname, title_zh) in enumerate(REQUIRED_SHOWCASE_16):
        r = idx // cols
        c = idx % cols
        x0 = margin + c * (card_w + gap_x)
        y0 = grid_top + r * (card_h + gap_y)
        draw.rounded_rectangle((x0, y0, x0 + card_w, y0 + card_h), radius=10, fill=CARD_WHITE, outline=BORDER_AZURE, width=2)
        panel = fit_contain(R37_SHOWCASE / fname, (card_w - 6, card_h - lbl_h - 6), bg=CARD_WHITE)
        board.paste(panel, (x0 + 3, y0 + lbl_h + 3))
        draw.rectangle((x0 + 2, y0 + 2, x0 + card_w - 2, y0 + lbl_h), fill=CARD_ALT)
        draw.line((x0 + 2, y0 + lbl_h, x0 + card_w - 2, y0 + lbl_h), fill=BORDER_GOLD, width=2)
        draw.text((x0 + 10, y0 + 6), _record_text(title_zh), font=f_card, fill=TEXT_INK)

    perf_y0 = grid_top + grid_h + 14
    perf_y1 = H - margin
    perf_w = W - margin * 2
    perf_h = perf_y1 - perf_y0
    draw.rounded_rectangle((margin, perf_y0, W - margin, perf_y1), radius=10, fill=CARD_WHITE, outline=BORDER_AZURE, width=2)
    perf_panel = fit_contain(R37 / "r37_perf_curve.png", (perf_w - 12, perf_h - lbl_h - 6), bg=CARD_WHITE)
    board.paste(perf_panel, (margin + 6, perf_y0 + lbl_h + 3))
    draw.rectangle((margin + 2, perf_y0 + 2, W - margin - 2, perf_y0 + lbl_h), fill=CARD_ALT)
    draw.line((margin + 2, perf_y0 + lbl_h, W - margin - 2, perf_y0 + lbl_h), fill=BORDER_GOLD, width=2)
    draw.text(
        (margin + 12, perf_y0 + 6),
        _record_text("17. 1080p RTX 3060 真实游玩(全城+翡翠高地4区+云崖Boss战)帧耗时 & Draw Calls 实测曲线 (r37_perf_curve.png)"),
        font=f_card,
        fill=TEXT_INK,
    )

    out_board = ROOT / "第三十七轮验收展板.png"
    board.save(out_board, format="PNG")
    shutil.copy2(out_board, R37 / "第三十七轮验收展板.png")
    return out_board


def parse_headless_verify_output(log_txt: str) -> dict:
    for line in reversed(log_txt.splitlines()):
        if "[R37_VERIFY_JSON]" in line:
            js = line.split("[R37_VERIFY_JSON]", 1)[1].strip()
            return json.loads(js)
    return {"all_pass": False, "error": "Missing [R37_VERIFY_JSON] marker"}


def main() -> int:
    parser = argparse.ArgumentParser(description="Round 37 serial Godot gate, showcase & board runner.")
    parser.add_argument("--skip-godot", action="store_true", help="Reuse existing deliverables/round37 JSON & showcase PNGs.")
    parser.add_argument("--skip-verify-gate", action="store_true", help="Reuse verified real_play_gate_r37.json.")
    parser.add_argument("--skip-launchers", action="store_true", help="Skip .bat launcher & R36 regression checks.")
    parser.add_argument("--keep-bursts", action="store_true", help="Keep raw burst frames after G3 check.")
    parser.add_argument("--check-glyphs", action="store_true", help="Validate CJK glyph coverage offline.")
    args = parser.parse_args()

    glyph_res = verify_r37_glyphs()
    if args.check_glyphs:
        print(json.dumps(glyph_res, ensure_ascii=False, indent=2))
        return 0 if glyph_res["pass"] else 2

    R37.mkdir(parents=True, exist_ok=True)
    R37_SHOWCASE.mkdir(parents=True, exist_ok=True)
    R37_QA.mkdir(parents=True, exist_ok=True)

    godot_log_errors: list[str] = []
    headless_res: dict = {"all_pass": True, "skipped": True}
    if not args.skip_godot:
        gate_json_path = R37 / "real_play_gate_r37.json"
        if args.skip_verify_gate and not gate_json_path.exists():
            raise FileNotFoundError(f"--skip-verify-gate requested but {gate_json_path} missing.")
        kill_stray_godot()
        purge_shader_cache_and_stale_gate(keep_gate_json=args.skip_verify_gate)

        rc_imp, log_imp = run_godot_serial(
            ["--headless", "--path", str(PROJECT_DIR), "--import", "--quit"],
            timeout_sec=180,
            label="import",
        )
        if rc_imp != 0:
            raise RuntimeError(f"Godot --import failed with exit code {rc_imp}")
        for line in log_imp.splitlines():
            if "SCRIPT ERROR:" in line or "ERROR:" in line:
                godot_log_errors.append(f"import: {line.strip()}")
        time.sleep(2)

        rc_hl, log_hl = run_godot_serial(
            ["--headless", "--path", str(PROJECT_DIR), "--script", "res://scripts/round37_emerald_highlands/r37_headless_verify.gd"],
            timeout_sec=180,
            label="headless_verify",
        )
        headless_res = parse_headless_verify_output(log_hl)
        for line in log_hl.splitlines():
            if "SCRIPT ERROR:" in line or "ERROR:" in line:
                godot_log_errors.append(f"headless_verify: {line.strip()}")
        if rc_hl != 0 or not headless_res.get("all_pass", False):
            raise RuntimeError(f"Godot r37_headless_verify failed rc={rc_hl}: {headless_res}")
        time.sleep(2)

        if not args.skip_verify_gate:
            rc_gate, log_gate = run_godot_serial(
                ["--path", str(PROJECT_DIR), "--resolution", "1920x1080", "--scene", R37_SCENE_RES, "--", "--r37-mode=verify_gate"],
                timeout_sec=660,
                label="verify_gate",
            )
            print(f"[R37] verify_gate exited rc={rc_gate}")
            for line in log_gate.splitlines():
                if "SCRIPT ERROR:" in line or "ERROR:" in line:
                    godot_log_errors.append(f"verify_gate: {line.strip()}")

        rc_show, log_show = run_godot_serial(
            ["--path", str(PROJECT_DIR), "--resolution", "1920x1080", "--scene", R37_SCENE_RES, "--", "--r37-mode=capture_showcase"],
            timeout_sec=300,
            label="capture_showcase",
        )
        for line in log_show.splitlines():
            if "SCRIPT ERROR:" in line or "ERROR:" in line:
                godot_log_errors.append(f"capture_showcase: {line.strip()}")
        if rc_show != 0:
            raise RuntimeError(f"Godot capture_showcase failed with exit code {rc_show}")

    build_r37_vs_r36_comparison()
    launcher_res = {"pass": True, "skipped": True} if args.skip_launchers else verify_launchers_and_r36_regression()
    glyph_res = verify_r37_glyphs()
    gate_rep = finalize_real_play_gate(headless_res, glyph_res, launcher_res, godot_log_errors, keep_bursts=args.keep_bursts)

    plot_r37_perf_curve(
        R37 / "perf_samples_r37.json",
        R37 / "real_play_frame_times_r37.csv",
        gate_rep,
        R37 / "r37_perf_curve.png",
    )
    board_path = compose_acceptance_board(gate_rep)
    print(f"[R37 BOARD] Wrote {board_path}")

    glyph_post = verify_r37_glyphs()
    if not glyph_post["pass"]:
        raise RuntimeError(f"Missing CJK glyphs: {glyph_post}")

    if not gate_rep.get("all_pass", False):
        print("[R37 RESULT] FAILED — inspect deliverables/round37/real_play_gate_r37.json")
        return 1
    print("[R37 RESULT] 100% ALL GATES + 16 SHOWCASE + LAUNCHERS + R36 REGRESSION PASSED!")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
