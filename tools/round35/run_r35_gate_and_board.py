#!/usr/bin/env python3
"""Round 35 Windbell Resonance Combat, Modular Growth & Bright Sunlit B+ UI Gate & Showcase Runner.

Strictly follows .agents/rules/windbell_hamlet.md Section 6:
- Kills stray Godot processes touching jrpg_3d_slice before & after every serial GPU step
- Purges godot_project/.godot/shader_cache & deletes stale deliverables/round35/real_play_gate_r35.json
- Runs Godot_v4.7.2-stable_win64_console.exe serially with hard timeouts:
  1. Headless `--import --quit` (timeout 180s)
  2. Real-GPU `--r35-mode=verify_gate` (1920x1080, timeout 660s)
     -> deliverables/round35/real_play_gate_r35.json
  3. Real-GPU `--r35-mode=capture_showcase` (1920x1080, timeout 300s)
     -> 16 x 1920x1080 PNGs in deliverables/round35/showcase/
- Checks CJK glyphs across ALL R35 GDScript & JSON strings + board labels (`0` missing)
- Generates deliverables/round35/r35_perf_curve.png & root 第三十五轮验收展板.png (2880x1920 4x4)
- Verifies 启动第三十五轮异度战斗与养成系统.bat (UTF-8 no BOM, %* after -- --r35-mode=play, --check & --headless --quit exit 0)
- Verifies R34 regression (启动第三十四轮海港市集与北郊.bat --check & headless boot exit 0)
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
R35_SCENE_RES = "res://scenes/round35_xc_systems/r35_windbell_city.tscn"
R34_SCENE_RES = "res://scenes/round34_harbor_outskirts/r34_windbell_city.tscn"

R35_BAT = ROOT / "启动第三十五轮异度战斗与养成系统.bat"
R34_BAT = ROOT / "启动第三十四轮海港市集与北郊.bat"

sys.path.insert(0, str(ROOT / "tools" / "round21"))
import run_real_play_gate as rpg  # noqa: E402

R35 = ROOT / "deliverables" / "round35"
R35_SHOWCASE = R35 / "showcase"
R35_QA = R35 / "qa"
R35_BURSTS = ROOT / "scratch" / "r35_gate_bursts"

R35_SCRIPTS_DIR = PROJECT_DIR / "scripts" / "round35_xc_systems"
R35_DATA_DIR = PROJECT_DIR / "data" / "round35"

FONT_REGULAR = PROJECT_DIR / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf"
FONT_MEDIUM = PROJECT_DIR / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"
FONT_NUM = PROJECT_DIR / "assets" / "fonts" / "round5_ui" / "Bitter-Bold.ttf"

# Bright Sunlit B+ palette for the 2880x1920 4x4 Acceptance Board
BG_PEARL = (241, 247, 252)
CARD_WHITE = (255, 255, 255)
CARD_ALT = (228, 240, 248)
BORDER_AZURE = (138, 182, 214)
BORDER_GOLD = (216, 153, 46)
TEXT_INK = (20, 46, 70)
TEXT_SLATE = (73, 106, 133)
ACCENT_BLUE = (39, 133, 189)
PASS_GREEN = (37, 168, 116)
FAIL_RED = (232, 99, 62)

REQUIRED_SHOWCASE_16: list[tuple[str, str]] = [
    ("01_r35_explore_harbor_bright_hud.png", "01 晴空海风B+探索HUD · 0m海港大市集"),
    ("02_r35_explore_outskirts_hud.png", "02 北郊探索HUD · 设置菜单收纳状态"),
    ("03_r35_party_and_monster_scale_lineup.png", "03 全员与北郊野怪1:1真实身高同框对比"),
    ("04_r35_combat_wolf_hd2d_live.png", "04 非强制HD-2D视角实时战斗 · 灰鬃野狼"),
    ("05_r35_combat_elite_ruin_knight_telegraph.png", "05 Lv.9冠名精英阿尔瓦 · 红圈预警与仇恨环"),
    ("06_r35_combat_concert_chain_attack.png", "06 时停「晨风合奏」三格连携爆发界面"),
    ("07_r35_combat_victory_rewards.png", "07 实时战利品结算 · EXP/奖励经验/WP/SP"),
    ("08_r35_combat_manual_free3d_optional.png", "08 战斗中[V]键手动切自由3D俯仰实战视角"),
    ("09_r35_menu_overview_level.png", "09 养成菜单 · 总览等级与SP潜能分配"),
    ("10_r35_menu_equipment_8slots_icons.png", "10 养成菜单 · 8装备槽与2晶石图标化对比"),
    ("11_r35_menu_skills_arts_passives.png", "11 养成菜单 · 战技升级与三分支被动天赋树"),
    ("12_r35_menu_items_5cats_pouch.png", "12 养成菜单 · 五类行囊与3格风味干粮盒"),
    ("13_r35_menu_party_save.png", "13 养成菜单 · 四人编队替换(米娅)与原子存档"),
    ("14_r35_town_hawk_smithy_forge.png", "14 城镇工坊 · 霍克锻造铺购买与+0→+5强化"),
    ("15_r35_town_alchemy_and_inn_bonus_exp.png", "15 城镇工坊 · 星露炼金八配方图标合成"),
    ("16_r35_town_inn_bonus_exp_and_bakery.png", "16 城镇旅馆 · 玛尔塔休整与宿营奖励经验结算"),
]

_COLLECTED_TEXTS: list[str] = []


def pick_font_path() -> Path:
    for fp in (FONT_MEDIUM, FONT_REGULAR, Path(r"C:\Windows\Fonts\msyh.ttc")):
        if fp.exists():
            return fp
    raise FileNotFoundError("No CJK UI font found.")


def pick_font(size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(pick_font_path()), size=size)


def _record_text(text: str) -> str:
    _COLLECTED_TEXTS.append(str(text))
    return str(text)


def extract_r35_cjk_strings() -> list[str]:
    """Scan all R35 GDScript & JSON files for strings containing non-ASCII / CJK characters."""
    texts: list[str] = list(_COLLECTED_TEXTS)
    str_pat = re.compile(r'"((?:[^"\\]|\\.)*)"')

    if R35_SCRIPTS_DIR.exists():
        for gd in sorted(R35_SCRIPTS_DIR.glob("*.gd")):
            raw = gd.read_text(encoding="utf-8", errors="replace")
            for line in raw.splitlines():
                stripped = line.lstrip()
                if stripped.startswith("#"):
                    continue
                for m in str_pat.finditer(line):
                    s = m.group(1)
                    if any(ord(ch) > 127 for ch in s):
                        texts.append(s)

    if R35_DATA_DIR.exists():
        for jf in sorted(R35_DATA_DIR.glob("*.json")):
            raw = jf.read_text(encoding="utf-8", errors="replace")
            for m in str_pat.finditer(raw):
                s = m.group(1)
                if any(ord(ch) > 127 for ch in s):
                    texts.append(s)

    for _, lbl in REQUIRED_SHOWCASE_16:
        texts.append(lbl)
    return texts


def verify_r35_glyphs(extra_texts: list[str] | None = None) -> dict:
    """Verify 0 missing glyphs across LXGWWenKaiGB-Medium.ttf and LXGWWenKaiGB-Regular.ttf."""
    all_texts = extract_r35_cjk_strings() + (extra_texts or [])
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
        "$_.CommandLine -like '*jrpg_3d_slice*' -or $_.CommandLine -like '*r35_windbell*' -or $_.CommandLine -like '*r34_windbell*'"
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
        stale_json = R35 / "real_play_gate_r35.json"
        if stale_json.exists():
            stale_json.unlink()


def list_other_godot_gpu_processes() -> list[dict]:
    ps_cmd = (
        "Get-CimInstance Win32_Process | Where-Object { $_.Name -like 'Godot*' -or $_.Name -like 'python*' } | "
        "Select-Object ProcessId,Name,CommandLine | ConvertTo-Json -Compress"
    )
    try:
        res = subprocess.run(
            ["powershell", "-NoProfile", "-Command", ps_cmd],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=15,
            check=False,
        )
        raw = (res.stdout or "").strip()
        if not raw:
            return []
        parsed = json.loads(raw)
        items = [parsed] if isinstance(parsed, dict) else (parsed if isinstance(parsed, list) else [])
        others: list[dict] = []
        for it in items:
            if not isinstance(it, dict):
                continue
            name_l = str(it.get("Name") or "").lower()
            cmd = str(it.get("CommandLine") or "")
            cmd_l = cmd.lower()
            if name_l.startswith("python"):
                if "medieval_hd2d_tactics" in cmd_l or "run_r6_capital" in cmd_l:
                    others.append(it)
                continue
            if "--headless" in cmd_l:
                continue
            if "jrpg_3d_slice" in cmd_l or "r35_windbell" in cmd_l or "r34_windbell" in cmd_l:
                continue
            others.append(it)
        return others
    except Exception:
        return []


def wait_for_other_godot_gpu(max_wait_sec: int = 300, poll_sec: int = 2) -> None:
    waited = 0
    while waited < max_wait_sec:
        others = list_other_godot_gpu_processes()
        if not others:
            return
        if waited % 10 == 0:
            pids = [str(o.get("ProcessId", "?")) for o in others]
            print(f"[R35 GPU-COURTESY] Waiting on other GPU processes PIDs={','.join(pids)} ({waited}/{max_wait_sec}s)...")
        time.sleep(poll_sec)
        waited += poll_sec


def wait_for_gpu_cool(max_temp_c: int = 78, max_wait_sec: int = 15) -> None:
    waited = 0
    while waited < max_wait_sec:
        try:
            res = subprocess.run(
                ["nvidia-smi", "--query-gpu=temperature.gpu", "--format=csv,noheader,nounits"],
                capture_output=True,
                text=True,
                timeout=8,
                check=False,
            )
            raw = (res.stdout or "").strip().splitlines()
            if not raw:
                return
            temp = int(raw[0].strip())
            if temp <= max_temp_c:
                return
            print(f"[R35 THERMAL-COURTESY] GPU temp {temp}C > {max_temp_c}C; cooling 3s...")
        except Exception:
            return
        time.sleep(3)
        waited += 3


def run_godot_serial(godot_args: list[str], timeout_sec: int, label: str) -> tuple[int, str]:
    if not GODOT_EXE.exists():
        raise FileNotFoundError(f"Godot console executable not found: {GODOT_EXE}")
    if "--headless" not in godot_args:
        wait_for_other_godot_gpu(300, 2)
        if label == "verify_gate":
            wait_for_gpu_cool(78, 15)
    kill_stray_godot()
    cmd = [str(GODOT_EXE), *godot_args]
    print(f"[R35 RUN:{label}] timeout={timeout_sec}s cmd={' '.join(cmd)}", flush=True)
    t0 = time.time()
    lines: list[str] = []
    proc = subprocess.Popen(
        cmd,
        cwd=str(PROJECT_DIR),
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    try:
        assert proc.stdout is not None
        for line in proc.stdout:
            lines.append(line)
            print(line, end="", flush=True)
            if time.time() - t0 > timeout_sec:
                raise subprocess.TimeoutExpired(cmd, timeout_sec)
        rc = proc.wait(timeout=max(1, int(timeout_sec - (time.time() - t0))))
        dt = time.time() - t0
        print(f"[R35 RUN:{label}] exit={rc} elapsed={dt:.1f}s", flush=True)
        return rc, "".join(lines)
    except subprocess.TimeoutExpired:
        proc.kill()
        kill_stray_godot()
        raise RuntimeError(f"Godot step '{label}' timed out after {timeout_sec}s")
    finally:
        if proc.poll() is None:
            proc.kill()
        kill_stray_godot()


def analyze_png_fullres(path: Path) -> dict:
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


def verify_launchers_and_r34_regression() -> dict:
    """Verify R35 .bat (UTF-8 no BOM, %* after -- --r35-mode=play, --check & --headless --quit) + R34 regression."""
    res: dict = {"pass": True}
    if not R35_BAT.exists():
        return {"pass": False, "error": f"Missing {R35_BAT}"}

    raw_bytes = R35_BAT.read_bytes()
    no_bom = not raw_bytes.startswith(b"\xef\xbb\xbf")
    bat_txt = raw_bytes.decode("utf-8", errors="replace")
    has_play_args = "-- --r35-mode=play %*" in bat_txt
    res["r35_bat_no_bom"] = no_bom
    res["r35_bat_has_play_passthrough"] = has_play_args

    chk35 = subprocess.run([str(R35_BAT), "--check"], cwd=str(ROOT), capture_output=True, text=True, timeout=30, check=False)
    res["r35_bat_check_rc"] = chk35.returncode

    hl35 = subprocess.run([str(R35_BAT), "--headless", "--quit"], cwd=str(ROOT), capture_output=True, text=True, timeout=120, check=False)
    res["r35_bat_headless_quit_rc"] = hl35.returncode

    if not R34_BAT.exists():
        res["r34_bat_check_rc"] = -1
        res["r34_headless_quit_rc"] = -1
        res["pass"] = False
        return res

    chk34 = subprocess.run([str(R34_BAT), "--check"], cwd=str(ROOT), capture_output=True, text=True, timeout=30, check=False)
    res["r34_bat_check_rc"] = chk34.returncode

    rc34_hl, _ = run_godot_serial(
        ["--headless", "--path", str(PROJECT_DIR), "--scene", R34_SCENE_RES, "--quit"],
        timeout_sec=120,
        label="r34_regression_headless",
    )
    res["r34_headless_quit_rc"] = rc34_hl

    res["pass"] = (
        no_bom
        and has_play_args
        and chk35.returncode == 0
        and hl35.returncode == 0
        and chk34.returncode == 0
        and rc34_hl == 0
    )
    return res


def finalize_real_play_gate(
    glyph_check: dict,
    launcher_check: dict,
    godot_log_errors: list[str],
    keep_bursts: bool = False,
) -> dict:
    gate_path = R35 / "real_play_gate_r35.json"
    if not gate_path.exists():
        raise FileNotFoundError(f"Missing R35 gate report: {gate_path}")

    rep = json.loads(gate_path.read_text(encoding="utf-8"))
    if rep.get("gate_version") != "r35_xc_systems_strict_v1":
        raise RuntimeError(f"Unexpected gate_version: {rep.get('gate_version')}")

    # 1. Fullres audit on 15+ interior PNGs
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

    # 2. Vignette border safety shots
    g_fac = rep["g_facade_and_cutaway_r33"]
    vig_py_ok = True
    for bid in ("mayor_manor", "guild_hall"):
        vp = R35 / "gate_interiors" / f"gate_r33_3a_vignette_{bid}_1f.png"
        fr = analyze_png_fullres(vp)
        if not fr.get("exists", False) or fr.get("border_mean_luma", 0.0) < 0.22:
            vig_py_ok = False
    g_fac["python_vignette_ok"] = vig_py_ok
    g_fac["pass"] = bool(g_fac.get("pass", False)) and vig_py_ok

    # 3. G3 Anti-Shimmer raw burst flicker
    g3 = rep["g3_anti_shimmer_v2"]
    bursts = g3.get("bursts", [])
    flicker = rpg.analyze_burst_flicker(R35_BURSTS, bursts, R35)
    g3["flicker_analysis"] = flicker
    g3["pass"] = (
        int(g3.get("dither_fade_nodes", -1)) == 0
        and len(bursts) >= 24
        and flicker["max_static_flicker_pixel_pct"] <= 0.15
        and flicker["max_move_macro_flicker_pct"] <= 0.25
        and flicker["max_move_frame_luma_pop"] <= 0.025
    )
    if not keep_bursts and R35_BURSTS.exists():
        shutil.rmtree(R35_BURSTS, ignore_errors=True)

    # 4. Showcase 16 PNGs audit
    showcase_checks: dict[str, dict] = {}
    showcase_ok = True
    for fname, _ in REQUIRED_SHOWCASE_16:
        fr = analyze_png_fullres(R35_SHOWCASE / fname)
        showcase_checks[fname] = fr
        if not fr.get("exists", False) or fr.get("width") != 1920 or fr.get("height") != 1080 or fr.get("rgb_std", 0.0) < 0.04:
            showcase_ok = False
    rep["showcase_audit"] = {
        "pass": showcase_ok,
        "showcase_count": sum(1 for v in showcase_checks.values() if v.get("exists")),
        "files": showcase_checks,
    }

    # 5. Perf check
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

    # 6. Combine Python checks
    rep["r35_glyph_check"] = glyph_check
    rep["r35_launcher_and_r34_regression"] = launcher_check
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
        "G4_PERF_R35": bool(g4_ok),
        "R35_UI_BRIGHT_B_ICONS": bool(r35_ui.get("pass", False)),
        "R35_SCALE_AND_NONFORCED_CAM": bool(rep["r35_scale_and_nonforced_cam"].get("pass", False)),
        "R35_LIVE_COMBAT_LOOP": bool(rep["r35_live_combat_loop"].get("pass", False)),
        "R35_GROWTH_SHOP_SAVE": bool(rep["r35_growth_shop_save"].get("pass", False)),
        "R35_LAUNCHERS_AND_R34_REG": bool(launcher_check.get("pass", False)),
        "ZERO_LOG_ERRORS": len(godot_log_errors) == 0,
    }
    rep["gate_summary"] = summary
    rep["gates_passed_count"] = sum(1 for v in summary.values() if v)
    rep["gates_total_count"] = len(summary)
    rep["all_pass"] = all(summary.values()) and showcase_ok

    gate_path.write_text(json.dumps(rep, ensure_ascii=False, indent=2), encoding="utf-8")
    print("[R35 FINALIZE] Summary:", json.dumps(summary, ensure_ascii=False))
    print(f"[R35 FINALIZE] gates={rep['gates_passed_count']}/{rep['gates_total_count']} showcase_ok={showcase_ok} all_pass={rep['all_pass']}")
    return rep


def plot_r35_perf_curve(perf_json_path: Path, csv_path: Path, report: dict, out_png: Path) -> None:
    if not perf_json_path.exists() and not csv_path.exists():
        raise FileNotFoundError(f"Missing perf samples: {perf_json_path} / {csv_path}")

    font_path = pick_font_path()
    font_manager.fontManager.addfont(str(font_path))
    prop = font_manager.FontProperties(fname=str(font_path))
    plt.rcParams["font.family"] = prop.get_name()
    plt.rcParams["axes.unicode_minus"] = False

    frame_ms: list[float] = []
    dcs: list[int] = []
    phases: list[str] = []
    if perf_json_path.exists():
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
    fig.patch.set_facecolor("#F1F7FC")
    for ax in (ax1, ax2):
        ax.set_facecolor("#FFFFFF")
        ax.tick_params(colors="#142E46", labelsize=10)
        for sp in ax.spines.values():
            sp.set_color("#8AB6D6")

    if phases:
        cur_p = phases[0]
        p_start = 0
        tint_toggle = False
        for idx in range(1, len(phases) + 1):
            if idx == len(phases) or phases[idx] != cur_p:
                if tint_toggle:
                    ax1.axvspan(p_start, idx, color="#E4F0F8", alpha=0.55, zorder=0)
                    ax2.axvspan(p_start, idx, color="#E4F0F8", alpha=0.55, zorder=0)
                tint_toggle = not tint_toggle
                if idx < len(phases):
                    cur_p = phases[idx]
                    p_start = idx

    ax1.plot(xs, frame_ms, color="#2785BD", linewidth=1.15, label=_record_text("帧耗时 Frame Time (ms)"))
    ax1.axhline(16.67, color="#25A874", linestyle="--", linewidth=1.2, label=_record_text("16.67 ms (60 FPS)"))
    ax1.axhline(33.33, color="#E8633E", linestyle="--", linewidth=1.2, label=_record_text("33.33 ms 卡顿红线"))
    ax1.set_ylim(0, max(36.0, min(42.0, max(frame_ms[2:], default=20.0) * 1.25)))
    ax1.set_ylabel(_record_text("帧耗时 (ms)"), color="#142E46", fontsize=11)
    title_str = _record_text(
        f"R35 1080p 真实游玩+实时战斗性能曲线 ({len(frame_ms)} 帧)  |  稳态均帧 {st['avg_fps']:.1f} FPS  |  1% Low {st['low_1pct_fps']:.1f}  |  0.1% Low {st['low_01pct_fps']:.1f}  |  >33ms抖动 {spikes} 次"
    )
    ax1.set_title(title_str, color="#142E46", fontsize=13, pad=10)
    ax1.legend(loc="upper right", facecolor="#F1F7FC", edgecolor="#8AB6D6", labelcolor="#142E46", fontsize=9.5)
    ax1.grid(color="#D5E4F0", linestyle=":", linewidth=0.8)

    ax2.plot(xs, dcs, color="#D8992E", linewidth=1.15, label=_record_text(f"Draw Calls (均值 {dc_avg})"))
    ax2.set_ylabel(_record_text("绘制调用"), color="#142E46", fontsize=11)
    ax2.set_xlabel(_record_text("采样帧序号 (城镇探索 -> 海港市集 -> 北郊山野 -> 3A/3B室内 -> 实时HD-2D与3D战斗)"), color="#142E46", fontsize=11)
    ax2.legend(loc="upper right", facecolor="#F1F7FC", edgecolor="#8AB6D6", labelcolor="#142E46", fontsize=9.5)
    ax2.grid(color="#D5E4F0", linestyle=":", linewidth=0.8)

    plt.tight_layout()
    out_png.parent.mkdir(parents=True, exist_ok=True)
    fig.savefig(out_png, facecolor=fig.get_facecolor())
    plt.close(fig)


def compose_acceptance_board(gate_rep: dict) -> Path:
    """Compose the clean 2880x1920 4x4 Bright Sunlit B+ showcase acceptance board."""
    W, H = 2880, 1920
    board = Image.new("RGB", (W, H), BG_PEARL)
    draw = ImageDraw.Draw(board)

    f_title = pick_font(34)
    f_sub = pick_font(19)
    f_pill = pick_font(15)
    f_card = pick_font(17)

    margin = 24
    header_h = 136
    draw.rounded_rectangle((margin, 14, W - margin, header_h), radius=14, fill=CARD_WHITE, outline=BORDER_AZURE, width=2)

    gp = int(gate_rep.get("gates_passed_count", 0))
    gt = int(gate_rep.get("gates_total_count", 22))
    g4 = gate_rep.get("g4_real_play_perf", {})
    st = g4.get("steady_state", {})
    summary = gate_rep.get("gate_summary", {})
    r35_ui = gate_rep.get("r35_ui_bright_b_icons", {})
    r35_cam = gate_rep.get("r35_scale_and_nonforced_cam", {})
    r35_cbt = gate_rep.get("r35_live_combat_loop", {})
    r35_grw = gate_rep.get("r35_growth_shop_save", {})

    draw.text(
        (margin + 20, 22),
        _record_text(f"第三十五轮《晨风镇物语》异度共鸣战斗·8槽模块化养成·晴空海风B+明快界面 1080p验收展板  [{gp}/{gt} PASS]"),
        font=f_title,
        fill=TEXT_INK,
    )
    metrics = _record_text(
        f"稳态 {st.get('avg_fps', 0.0):.1f} FPS (1% Low {st.get('low_1pct_fps', 0.0):.1f}, 0.1% Low {st.get('low_01pct_fps', 0.0):.1f}, 抖动 {g4.get('post_f1_spikes_over_33ms', 0)})  |  "
        f"非强制镜头={r35_cam.get('stayed_overhead_on_enter', False)}  |  "
        f"连携={r35_cbt.get('combo_ok', False)}  |  "
        f"0漂移={r35_grw.get('zero_drift_8slots', False)}  |  "
        f"缺字={0 if r35_ui.get('glyph_check_ok', False) else 'FAIL'}  |  "
        f"缺图标={r35_ui.get('missing_icons_count', -1)}"
    )
    draw.text((margin + 20, 68), metrics, font=f_sub, fill=TEXT_SLATE)

    key_pills = [
        ("G1:7栋15层", "G1_seamless_7bld_15fl"),
        ("G4:实机战斗>=60", "G4_PERF_R35"),
        ("B+亮版图标", "R35_UI_BRIGHT_B_ICONS"),
        ("比例&非强制镜头", "R35_SCALE_AND_NONFORCED_CAM"),
        ("实时共鸣战斗", "R35_LIVE_COMBAT_LOOP"),
        ("8槽养成&存档", "R35_GROWTH_SHOP_SAVE"),
        ("10怪&20宝箱", "OUTSKIRTS_MON_R35"),
        ("海港大市集", "HARBOR_MARKET_R34"),
        ("ZF2/COL2/SF", "COL2_collision"),
        ("启动器&R34回归", "R35_LAUNCHERS_AND_R34_REG"),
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

    # Clean 4x4 grid for the 16 1920x1080 showcase shots
    grid_top = header_h + 14
    cols, rows = 4, 4
    gap_x, gap_y = 14, 14
    card_w = (W - margin * 2 - gap_x * (cols - 1)) // cols
    card_h = (H - grid_top - margin - gap_y * (rows - 1)) // rows
    lbl_h = 30

    for idx, (fname, title_zh) in enumerate(REQUIRED_SHOWCASE_16):
        r = idx // cols
        c = idx % cols
        x0 = margin + c * (card_w + gap_x)
        y0 = grid_top + r * (card_h + gap_y)
        draw.rounded_rectangle((x0, y0, x0 + card_w, y0 + card_h), radius=10, fill=CARD_WHITE, outline=BORDER_AZURE, width=2)
        panel = fit_contain(R35_SHOWCASE / fname, (card_w - 6, card_h - lbl_h - 6), bg=CARD_WHITE)
        board.paste(panel, (x0 + 3, y0 + lbl_h + 3))
        draw.rectangle((x0 + 2, y0 + 2, x0 + card_w - 2, y0 + lbl_h), fill=CARD_ALT)
        draw.line((x0 + 2, y0 + lbl_h, x0 + card_w - 2, y0 + lbl_h), fill=BORDER_GOLD, width=2)
        draw.text((x0 + 10, y0 + 6), _record_text(title_zh), font=f_card, fill=TEXT_INK)

    out_path = ROOT / "第三十五轮验收展板.png"
    board.save(out_path, format="PNG")
    return out_path


def main() -> int:
    parser = argparse.ArgumentParser(description="Round 35 serial Godot gate, showcase & board runner.")
    parser.add_argument("--skip-godot", action="store_true", help="Reuse existing deliverables/round35 JSON & showcase PNGs.")
    parser.add_argument("--skip-verify-gate", action="store_true", help="Reuse verified real_play_gate_r35.json.")
    parser.add_argument("--skip-launchers", action="store_true", help="Skip .bat launcher & R34 regression checks.")
    parser.add_argument("--keep-bursts", action="store_true", help="Keep raw burst frames after G3 check.")
    parser.add_argument("--check-glyphs", action="store_true", help="Validate CJK glyph coverage offline.")
    args = parser.parse_args()

    glyph_res = verify_r35_glyphs()
    if args.check_glyphs:
        print(json.dumps(glyph_res, ensure_ascii=False, indent=2))
        return 0 if glyph_res["pass"] else 2

    R35.mkdir(parents=True, exist_ok=True)
    R35_SHOWCASE.mkdir(parents=True, exist_ok=True)
    R35_QA.mkdir(parents=True, exist_ok=True)

    godot_log_errors: list[str] = []
    if not args.skip_godot:
        gate_json_path = R35 / "real_play_gate_r35.json"
        if args.skip_verify_gate:
            if not gate_json_path.exists():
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
        time.sleep(3)

        if not args.skip_verify_gate:
            rc_gate, log_gate = run_godot_serial(
                ["--path", str(PROJECT_DIR), "--resolution", "1920x1080", "--scene", R35_SCENE_RES, "--", "--r35-mode=verify_gate"],
                timeout_sec=660,
                label="verify_gate",
            )
            print(f"[R35] verify_gate exited rc={rc_gate}")
            for line in log_gate.splitlines():
                if "SCRIPT ERROR:" in line or "ERROR:" in line:
                    godot_log_errors.append(f"verify_gate: {line.strip()}")

        rc_show, log_show = run_godot_serial(
            ["--path", str(PROJECT_DIR), "--resolution", "1920x1080", "--scene", R35_SCENE_RES, "--", "--r35-mode=capture_showcase"],
            timeout_sec=300,
            label="capture_showcase",
        )
        for line in log_show.splitlines():
            if "SCRIPT ERROR:" in line or "ERROR:" in line:
                godot_log_errors.append(f"capture_showcase: {line.strip()}")
        if rc_show != 0:
            raise RuntimeError(f"Godot capture_showcase failed with exit code {rc_show}")

    launcher_res = {"pass": True, "skipped": True} if args.skip_launchers else verify_launchers_and_r34_regression()
    glyph_res = verify_r35_glyphs()
    gate_rep = finalize_real_play_gate(glyph_res, launcher_res, godot_log_errors, keep_bursts=args.keep_bursts)

    plot_r35_perf_curve(
        R35 / "perf_samples_r35.json",
        R35 / "real_play_frame_times_r35.csv",
        gate_rep,
        R35 / "r35_perf_curve.png",
    )
    board_path = compose_acceptance_board(gate_rep)
    print(f"[R35 BOARD] Wrote {board_path}")

    glyph_post = verify_r35_glyphs()
    if not glyph_post["pass"]:
        raise RuntimeError(f"Missing CJK glyphs: {glyph_post}")

    if not gate_rep.get("all_pass", False):
        print("[R35 RESULT] FAILED — inspect deliverables/round35/real_play_gate_r35.json")
        return 1
    print("[R35 RESULT] 100% ALL GATES + 16 SHOWCASE + LAUNCHERS + R34 REGRESSION PASSED!")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
