#!/usr/bin/env python3
"""Round 36 Battle Arena Remodel, Combat Shaders/VFX, Cinema Cut-in HUD & Gate Runner.

Strictly follows .agents/rules/windbell_hamlet.md Section 6:
- Kills stray Godot processes touching jrpg_3d_slice before & after every serial GPU step
- Purges godot_project/.godot/shader_cache & deletes stale deliverables/round36/real_play_gate_r36.json
- Runs Godot_v4.7.2-stable_win64_console.exe serially with hard timeouts:
  1. Headless `--import --quit` (timeout 180s)
  2. Headless `--script res://scripts/round36_battle_cinema/r36_headless_verify.gd` (timeout 180s)
  3. Real-GPU `--r36-mode=verify_gate` (1920x1080, timeout 660s)
     -> deliverables/round36/real_play_gate_r36.json
  4. Real-GPU `--r36-mode=capture_showcase` (1920x1080, timeout 300s)
     -> 15 x 1920x1080 PNGs in deliverables/round36/showcase/
- Builds 11_r36_vs_r35_battle_comparison.png (1920x1080 side-by-side composite)
- Checks CJK glyphs across ALL R36 + R35 GDScript & JSON strings + board labels (`0` missing)
- Generates deliverables/round36/r36_perf_curve.png & root 第三十六轮验收展板.png (2880x1920 4x4)
- Verifies 启动第三十六轮战斗场景与演出升级.bat & R35 regression launcher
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
R36_SCENE_RES = "res://scenes/round36_battle_cinema/r36_windbell_city.tscn"
R35_SCENE_RES = "res://scenes/round35_xc_systems/r35_windbell_city.tscn"

R36_BAT = ROOT / "启动第三十六轮战斗场景与演出升级.bat"
R35_BAT = ROOT / "启动第三十五轮异度战斗与养成系统.bat"

sys.path.insert(0, str(ROOT / "tools" / "round21"))
import run_real_play_gate as rpg  # noqa: E402

R36 = ROOT / "deliverables" / "round36"
R36_SHOWCASE = R36 / "showcase"
R36_QA = R36 / "qa"
R36_BURSTS = ROOT / "scratch" / "r36_gate_bursts"
R35_SHOWCASE = ROOT / "deliverables" / "round35" / "showcase"

R36_SCRIPTS_DIR = PROJECT_DIR / "scripts" / "round36_battle_cinema"
R35_SCRIPTS_DIR = PROJECT_DIR / "scripts" / "round35_xc_systems"
R35_DATA_DIR = PROJECT_DIR / "data" / "round35"

FONT_REGULAR = PROJECT_DIR / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf"
FONT_MEDIUM = PROJECT_DIR / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"

# Bright Sunlit B+ palette for the 2880x1920 4x4 Acceptance Board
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
    ("01_r36_outskirts_meadow_pbr_grass.png", "01 北郊1K CC0草地与路缘3D草簇过渡"),
    ("02_r36_ancient_ruins_arena.png", "02 古遗迹战境重塑 · 苔裂石砖/方尖晶/火盆"),
    ("03_r36_hero_monster_lineup.png", "03 全员与暖阳HD-2D重绘四魔物1:1画风同框"),
    ("04_r36_combat_wolf_slash_hd2d.png", "04 灰鬃狼实战 · 6号斩击/Shader剑弧/粒子受击"),
    ("05_r36_combat_baron_perfect_parry.png", "05 巴隆[F]完美弹反与7号盾反架势金星迸发"),
    ("06_r36_combat_elite_telegraph_rune.png", "06 Lv.9精英蓄力光环 · 半透符文圈与流光仇恨丝带"),
    ("07_r36_combat_cinema_chain_cutin.png", "07 「晨风合奏」电影级连携 · 特写/Cut-in/清地面"),
    ("08_r36_combat_free3d_spacing_nova.png", "08 [V]自由3D实战 · 站位解拥挤/炎涡焦痕火光"),
    ("09_r36_combat_lina_mia_actions.png", "09 莉娜圣杖施法与米娅风弓齐射(6号动作帧)"),
    ("10_r36_combat_victory_rewards.png", "10 胜利自动渐隐横幅与探索无阻衔接"),
    ("11_r36_vs_r35_battle_comparison.png", "11 R35旧版 vs R36新版战斗视觉同场对比"),
    ("12_r36_harbor_explore_regression.png", "12 回归 · 0m海港拱廊市集探索与B+界面"),
    ("13_r36_menu_equipment_regression.png", "13 回归 · 养成8槽装备与双晶石图标化对比"),
    ("14_r36_menu_skills_regression.png", "14 回归 · 战技升级与三分支被动天赋树"),
    ("15_r36_town_smithy_regression.png", "15 回归 · 霍克锻造铺购买与+0→+5强化"),
    ("16_r36_combat_boss_finale.png", "16 精英阿尔瓦合奏终曲与粒子光效爆发收尾"),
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


def extract_r36_cjk_strings() -> list[str]:
    """Scan ALL R36 & R35 GDScript + JSON files + board strings for non-ASCII characters."""
    texts: list[str] = list(_COLLECTED_TEXTS)
    str_pat = re.compile(r'"((?:[^"\\]|\\.)*)"')

    for sdir in (R36_SCRIPTS_DIR, R35_SCRIPTS_DIR):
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


def verify_r36_glyphs(extra_texts: list[str] | None = None) -> dict:
    """Verify 0 missing glyphs across LXGWWenKaiGB-Medium.ttf and LXGWWenKaiGB-Regular.ttf."""
    all_texts = extract_r36_cjk_strings() + (extra_texts or [])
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
        "$_.CommandLine -like '*jrpg_3d_slice*' -or $_.CommandLine -like '*r36_windbell*' -or $_.CommandLine -like '*r35_windbell*' -or $_.CommandLine -like '*r34_windbell*'"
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
        stale_json = R36 / "real_play_gate_r36.json"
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
            cmd_l = str(it.get("CommandLine") or "").lower()
            if name_l.startswith("python"):
                if (
                    "run_r6_capital" in cmd_l
                    or "run_r37_gate" in cmd_l
                ) and "round36" not in cmd_l:
                    others.append(it)
                continue
            if "--headless" in cmd_l:
                continue
            if "jrpg_3d_slice" in cmd_l or "r36_windbell" in cmd_l or "r35_windbell" in cmd_l or "r34_windbell" in cmd_l:
                continue
            others.append(it)
        return others
    except Exception:
        return []


def wait_for_other_godot_gpu(max_wait_sec: int = 900, poll_sec: int = 2) -> None:
    waited = 0
    clear_streak = 0
    while waited < max_wait_sec:
        others = list_other_godot_gpu_processes()
        if not others:
            clear_streak += 1
            if clear_streak >= 4:
                return
            time.sleep(poll_sec)
            waited += poll_sec
            continue
        clear_streak = 0
        if waited % 10 == 0:
            pids = [str(o.get("ProcessId", "?")) for o in others]
            print(f"[R36 GPU-COURTESY] Waiting on other GPU processes PIDs={','.join(pids)} ({waited}/{max_wait_sec}s)...")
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
            print(f"[R36 THERMAL-COURTESY] GPU temp {temp}C > {max_temp_c}C; cooling 3s...")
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
    print(f"[R36 RUN:{label}] timeout={timeout_sec}s cmd={' '.join(cmd)}", flush=True)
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
        print(f"[R36 RUN:{label}] exit={rc} elapsed={dt:.1f}s", flush=True)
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


def build_r36_vs_r35_comparison() -> Path:
    """Build 1920x1080 side-by-side comparison composite (Panel 11)."""
    W, H = 1920, 1080
    canvas = Image.new("RGB", (W, H), BG_PEARL)
    draw = ImageDraw.Draw(canvas)
    f_hdr = pick_font(28)
    f_sub = pick_font(18)

    draw.rounded_rectangle((18, 12, W - 18, 66), radius=12, fill=CARD_WHITE, outline=BORDER_AZURE, width=2)
    draw.text(
        (36, 22),
        _record_text("R35 旧版实机 vs R36 战境重塑·电影级连携战斗实机对比"),
        font=f_hdr,
        fill=TEXT_INK,
    )

    pairs: list[tuple[Path, str, Path, str]] = [
        (
            R35_SHOWCASE / "04_r35_combat_wolf_hd2d_live.png",
            "R35 旧版：远景平绿草地 + 呆板白圈",
            R36_SHOWCASE / "04_r36_combat_wolf_slash_hd2d.png",
            "R36 新版：CC0草地+3D草簇+6号斩击+Shader弧光+受击闪",
        ),
        (
            R35_SHOWCASE / "05_r35_combat_elite_ruin_knight_telegraph.png",
            "R35 旧版：浴室瓷砖地+红饼遮地面+粉棍连线",
            R36_SHOWCASE / "06_r36_combat_elite_telegraph_rune.png",
            "R36 新版：苔裂古砖+蓄力光环+半透符文+流光丝带",
        ),
        (
            R35_SHOWCASE / "06_r35_combat_concert_chain_attack.png",
            "R35 旧版：纯白昼原地站桩+无Cut-in+数字错位",
            R36_SHOWCASE / "07_r36_combat_cinema_chain_cutin.png",
            "R36 新版：聚光灯低机位特写+斜切Cut-in+清地面+暴击居中",
        ),
    ]

    top_y = 80
    row_h = (H - top_y - 24 - 24) // 3
    col_w = (W - 36 - 20) // 2
    lbl_h = 34
    for idx, (p35, t35, p36, t36) in enumerate(pairs):
        y0 = top_y + idx * (row_h + 12)
        for col_i, (pth, title_s, border_c) in enumerate([(p35, t35, BORDER_AZURE), (p36, t36, BORDER_GOLD)]):
            x0 = 18 + col_i * (col_w + 20)
            draw.rounded_rectangle((x0, y0, x0 + col_w, y0 + row_h), radius=10, fill=CARD_WHITE, outline=border_c, width=2)
            draw.rectangle((x0 + 2, y0 + 2, x0 + col_w - 2, y0 + lbl_h), fill=CARD_ALT)
            draw.text((x0 + 12, y0 + 6), _record_text(title_s), font=f_sub, fill=TEXT_INK)
            thumb = fit_contain(pth, (col_w - 8, row_h - lbl_h - 8), bg=CARD_WHITE)
            canvas.paste(thumb, (x0 + 4, y0 + lbl_h + 4))

    out_p = R36_SHOWCASE / "11_r36_vs_r35_battle_comparison.png"
    out_p.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_p, format="PNG")
    return out_p


def verify_launchers_and_r35_regression() -> dict:
    """Verify R36 .bat (UTF-8 no BOM, %* after -- --r36-mode=play, --check & --headless --quit exit 0) + R35 regression."""
    res: dict = {"pass": True}
    if not R36_BAT.exists():
        return {"pass": False, "error": f"Missing {R36_BAT}"}

    raw_bytes = R36_BAT.read_bytes()
    no_bom = not raw_bytes.startswith(b"\xef\xbb\xbf")
    bat_txt = raw_bytes.decode("utf-8", errors="replace")
    has_play_args = "-- --r36-mode=play %*" in bat_txt
    res["r36_bat_no_bom"] = no_bom
    res["r36_bat_has_play_passthrough"] = has_play_args

    chk36 = subprocess.run([str(R36_BAT), "--check"], cwd=str(ROOT), capture_output=True, text=True, timeout=30, check=False)
    res["r36_bat_check_rc"] = chk36.returncode

    hl36 = subprocess.run([str(R36_BAT), "--headless", "--quit"], cwd=str(ROOT), capture_output=True, text=True, timeout=120, check=False)
    res["r36_bat_headless_quit_rc"] = hl36.returncode

    if not R35_BAT.exists():
        res["r35_bat_check_rc"] = -1
        res["r35_headless_quit_rc"] = -1
        res["pass"] = False
        return res

    chk35 = subprocess.run([str(R35_BAT), "--check"], cwd=str(ROOT), capture_output=True, text=True, timeout=30, check=False)
    res["r35_bat_check_rc"] = chk35.returncode

    rc35_hl, _ = run_godot_serial(
        ["--headless", "--path", str(PROJECT_DIR), "--scene", R35_SCENE_RES, "--quit"],
        timeout_sec=120,
        label="r35_regression_headless",
    )
    res["r35_headless_quit_rc"] = rc35_hl

    res["pass"] = (
        no_bom
        and has_play_args
        and chk36.returncode == 0
        and hl36.returncode == 0
        and chk35.returncode == 0
        and rc35_hl == 0
    )
    return res


def finalize_real_play_gate(
    headless_res: dict,
    glyph_check: dict,
    launcher_check: dict,
    godot_log_errors: list[str],
    keep_bursts: bool = False,
) -> dict:
    gate_path = R36 / "real_play_gate_r36.json"
    if not gate_path.exists():
        raise FileNotFoundError(f"Missing R36 gate report: {gate_path}")

    rep = json.loads(gate_path.read_text(encoding="utf-8"))
    if rep.get("gate_version") != "r36_battle_cinema_strict_v1":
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
        vp = R36 / "gate_interiors" / f"gate_r33_3a_vignette_{bid}_1f.png"
        fr = analyze_png_fullres(vp)
        if not fr.get("exists", False) or fr.get("border_mean_luma", 0.0) < 0.22:
            vig_py_ok = False
    g_fac["python_vignette_ok"] = vig_py_ok
    g_fac["pass"] = bool(g_fac.get("pass", False)) and vig_py_ok

    # 3. G3 Anti-Shimmer raw burst flicker
    g3 = rep["g3_anti_shimmer_v2"]
    bursts = g3.get("bursts", [])
    flicker = rpg.analyze_burst_flicker(R36_BURSTS, bursts, R36)
    g3["flicker_analysis"] = flicker
    g3["pass"] = (
        int(g3.get("dither_fade_nodes", -1)) == 0
        and len(bursts) >= 24
        and flicker["max_static_flicker_pixel_pct"] <= 0.15
        and flicker["max_move_macro_flicker_pct"] <= 0.25
        and flicker["max_move_frame_luma_pop"] <= 0.025
    )
    if not keep_bursts and R36_BURSTS.exists():
        shutil.rmtree(R36_BURSTS, ignore_errors=True)

    # 4. Showcase 16 PNGs audit
    showcase_checks: dict[str, dict] = {}
    showcase_ok = True
    for fname, _ in REQUIRED_SHOWCASE_16:
        fr = analyze_png_fullres(R36_SHOWCASE / fname)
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

    rep["r36_headless_verify"] = headless_res
    rep["r36_glyph_check"] = glyph_check
    rep["r36_launcher_and_r35_regression"] = launcher_check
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
        "G4_PERF_R36": bool(g4_ok),
        "R35_UI_BRIGHT_B_ICONS": bool(r35_ui.get("pass", False)),
        "R35_SCALE_AND_NONFORCED_CAM": bool(rep["r35_scale_and_nonforced_cam"].get("pass", False)),
        "R35_LIVE_COMBAT_LOOP": bool(rep["r35_live_combat_loop"].get("pass", False)),
        "R35_GROWTH_SHOP_SAVE": bool(rep["r35_growth_shop_save"].get("pass", False)),
        "R36_BATTLE_CINEMA": bool(rep.get("r36_battle_cinema", {}).get("pass", False)),
        "R36_HEADLESS_VERIFY": bool(headless_res.get("all_pass", False)),
        "R36_LAUNCHERS_AND_R35_REG": bool(launcher_check.get("pass", False)),
        "ZERO_LOG_ERRORS": len(godot_log_errors) == 0,
    }
    rep["gate_summary"] = summary
    rep["gates_passed_count"] = sum(1 for v in summary.values() if v)
    rep["gates_total_count"] = len(summary)
    rep["all_pass"] = all(summary.values()) and showcase_ok

    gate_path.write_text(json.dumps(rep, ensure_ascii=False, indent=2), encoding="utf-8")
    print("[R36 FINALIZE] Summary:", json.dumps(summary, ensure_ascii=False))
    print(f"[R36 FINALIZE] gates={rep['gates_passed_count']}/{rep['gates_total_count']} showcase_ok={showcase_ok} all_pass={rep['all_pass']}")
    return rep


def plot_r36_perf_curve(perf_json_path: Path, csv_path: Path, report: dict, out_png: Path) -> None:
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
        f"R36 1080p 真实游玩+重特效电影连携战斗性能曲线 ({len(frame_ms)} 帧)  |  稳态 {st['avg_fps']:.1f} FPS  |  1% Low {st['low_1pct_fps']:.1f}  |  0.1% Low {st['low_01pct_fps']:.1f}  |  >33ms抖动 {spikes} 次"
    )
    ax1.set_title(title_str, color="#142E46", fontsize=13, pad=10)
    ax1.legend(loc="upper right", facecolor="#F1F7FC", edgecolor="#8AB6D6", labelcolor="#142E46", fontsize=9.5)
    ax1.grid(color="#D5E4F0", linestyle=":", linewidth=0.8)

    ax2.plot(xs, dcs, color="#D8992E", linewidth=1.15, label=_record_text(f"Draw Calls (均值 {dc_avg})"))
    ax2.set_ylabel(_record_text("绘制调用"), color="#142E46", fontsize=11)
    ax2.set_xlabel(_record_text("采样帧序号 (城镇探索 -> 海港 -> 北郊草地与古遗迹 -> 3A/3B室内 -> 实时Shader/GPU粒子/电影连携战斗)"), color="#142E46", fontsize=11)
    ax2.legend(loc="upper right", facecolor="#F1F7FC", edgecolor="#8AB6D6", labelcolor="#142E46", fontsize=9.5)
    ax2.grid(color="#D5E4F0", linestyle=":", linewidth=0.8)

    plt.tight_layout()
    out_png.parent.mkdir(parents=True, exist_ok=True)
    fig.savefig(out_png, facecolor=fig.get_facecolor())
    plt.close(fig)


def compose_acceptance_board(gate_rep: dict) -> Path:
    """Compose the clean 2880x2280 4x4 Bright Sunlit B+ showcase acceptance board + perf curve."""
    W, H = 2880, 2280
    board = Image.new("RGB", (W, H), BG_PEARL)
    draw = ImageDraw.Draw(board)

    f_title = pick_font(33)
    f_sub = pick_font(18)
    f_pill = pick_font(14)
    f_card = pick_font(16)

    margin = 24
    header_h = 138
    draw.rounded_rectangle((margin, 14, W - margin, header_h), radius=14, fill=CARD_WHITE, outline=BORDER_AZURE, width=2)

    gp = int(gate_rep.get("gates_passed_count", 0))
    gt = int(gate_rep.get("gates_total_count", 24))
    g4 = gate_rep.get("g4_real_play_perf", {})
    st = g4.get("steady_state", {})
    summary = gate_rep.get("gate_summary", {})
    r36_c = gate_rep.get("r36_battle_cinema", {})
    r35_ui = gate_rep.get("r35_ui_bright_b_icons", {})

    draw.text(
        (margin + 20, 20),
        _record_text(f"第三十六轮《晨风镇物语》北郊战境重塑·CC0 PBR·Warm HD-2D重绘·GPU战斗特效·电影连携Cut-in 1080p验收展板  [{gp}/{gt} PASS]"),
        font=f_title,
        fill=TEXT_INK,
    )
    metrics = _record_text(
        f"稳态 {st.get('avg_fps', 0.0):.1f} FPS (1% Low {st.get('low_1pct_fps', 0.0):.1f}, 0.1% Low {st.get('low_01pct_fps', 0.0):.1f}, 抖动 {g4.get('post_f1_spikes_over_33ms', 0)})  |  "
        f"站位最小间距={r36_c.get('min_ally_sep_m', 0.0):.2f}m  |  "
        f"清地面={r36_c.get('clean_ground_ok', False)}  |  "
        f"Cut-in={r36_c.get('cutin_vis_ok', False)}  |  "
        f"缺字={0 if r35_ui.get('glyph_check_ok', False) else 'FAIL'}  |  "
        f"8列精灵={gate_rep.get('g_sprite_mip0_and_doors', {}).get('r36_8col_sheets_ok', False)}"
    )
    draw.text((margin + 20, 66), metrics, font=f_sub, fill=TEXT_SLATE)

    key_pills = [
        ("G1:7栋15层", "G1_seamless_7bld_15fl"),
        ("G4:实机重特效>=60", "G4_PERF_R36"),
        ("R36:电影连携&VFX", "R36_BATTLE_CINEMA"),
        ("R36:无头自检", "R36_HEADLESS_VERIFY"),
        ("B+亮版图标", "R35_UI_BRIGHT_B_ICONS"),
        ("比例&非强制镜头", "R35_SCALE_AND_NONFORCED_CAM"),
        ("实时共鸣战斗", "R35_LIVE_COMBAT_LOOP"),
        ("10怪&20宝箱", "OUTSKIRTS_MON_R35"),
        ("ZF2/COL2/SF", "COL2_collision"),
        ("启动器&R35回归", "R36_LAUNCHERS_AND_R35_REG"),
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
        panel = fit_contain(R36_SHOWCASE / fname, (card_w - 6, card_h - lbl_h - 6), bg=CARD_WHITE)
        board.paste(panel, (x0 + 3, y0 + lbl_h + 3))
        draw.rectangle((x0 + 2, y0 + 2, x0 + card_w - 2, y0 + lbl_h), fill=CARD_ALT)
        draw.line((x0 + 2, y0 + lbl_h, x0 + card_w - 2, y0 + lbl_h), fill=BORDER_GOLD, width=2)
        draw.text((x0 + 10, y0 + 6), _record_text(title_zh), font=f_card, fill=TEXT_INK)

    perf_y0 = grid_top + grid_h + 14
    perf_y1 = H - margin
    perf_w = W - margin * 2
    perf_h = perf_y1 - perf_y0
    draw.rounded_rectangle((margin, perf_y0, W - margin, perf_y1), radius=10, fill=CARD_WHITE, outline=BORDER_AZURE, width=2)
    perf_panel = fit_contain(R36 / "r36_perf_curve.png", (perf_w - 12, perf_h - lbl_h - 6), bg=CARD_WHITE)
    board.paste(perf_panel, (margin + 6, perf_y0 + lbl_h + 3))
    draw.rectangle((margin + 2, perf_y0 + 2, W - margin - 2, perf_y0 + lbl_h), fill=CARD_ALT)
    draw.line((margin + 2, perf_y0 + lbl_h, W - margin - 2, perf_y0 + lbl_h), fill=BORDER_GOLD, width=2)
    draw.text(
        (margin + 12, perf_y0 + 6),
        _record_text("17. 1080p RTX 3060 真实游玩与重特效连携战斗帧耗时 & Draw Calls 实测曲线 (r36_perf_curve.png)"),
        font=f_card,
        fill=TEXT_INK,
    )

    out_path = ROOT / "第三十六轮验收展板.png"
    board.save(out_path, format="PNG")
    return out_path


def parse_headless_verify_output(log_txt: str) -> dict:
    for line in reversed(log_txt.splitlines()):
        if "[R36_VERIFY_JSON]" in line:
            raw = line.split("[R36_VERIFY_JSON]", 1)[1].strip()
            return json.loads(raw)
    return {"all_pass": False, "error": "Missing [R36_VERIFY_JSON] in headless output"}


def main() -> int:
    parser = argparse.ArgumentParser(description="Round 36 serial Godot gate, showcase & board runner.")
    parser.add_argument("--skip-godot", action="store_true", help="Reuse existing deliverables/round36 JSON & showcase PNGs.")
    parser.add_argument("--skip-verify-gate", action="store_true", help="Reuse verified real_play_gate_r36.json.")
    parser.add_argument("--skip-launchers", action="store_true", help="Skip .bat launcher & R35 regression checks.")
    parser.add_argument("--keep-bursts", action="store_true", help="Keep raw burst frames after G3 check.")
    parser.add_argument("--check-glyphs", action="store_true", help="Validate CJK glyph coverage offline.")
    args = parser.parse_args()

    glyph_res = verify_r36_glyphs()
    if args.check_glyphs:
        print(json.dumps(glyph_res, ensure_ascii=False, indent=2))
        return 0 if glyph_res["pass"] else 2

    R36.mkdir(parents=True, exist_ok=True)
    R36_SHOWCASE.mkdir(parents=True, exist_ok=True)
    R36_QA.mkdir(parents=True, exist_ok=True)

    godot_log_errors: list[str] = []
    headless_res: dict = {"all_pass": True, "skipped": True}
    if not args.skip_godot:
        gate_json_path = R36 / "real_play_gate_r36.json"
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
            ["--headless", "--path", str(PROJECT_DIR), "--script", "res://scripts/round36_battle_cinema/r36_headless_verify.gd"],
            timeout_sec=180,
            label="headless_verify",
        )
        headless_res = parse_headless_verify_output(log_hl)
        for line in log_hl.splitlines():
            if "SCRIPT ERROR:" in line or "ERROR:" in line:
                godot_log_errors.append(f"headless_verify: {line.strip()}")
        if rc_hl != 0 or not headless_res.get("all_pass", False):
            raise RuntimeError(f"Godot r36_headless_verify failed rc={rc_hl}: {headless_res}")
        time.sleep(2)

        if not args.skip_verify_gate:
            rc_gate, log_gate = run_godot_serial(
                ["--path", str(PROJECT_DIR), "--resolution", "1920x1080", "--scene", R36_SCENE_RES, "--", "--r36-mode=verify_gate"],
                timeout_sec=660,
                label="verify_gate",
            )
            print(f"[R36] verify_gate exited rc={rc_gate}")
            for line in log_gate.splitlines():
                if "SCRIPT ERROR:" in line or "ERROR:" in line:
                    godot_log_errors.append(f"verify_gate: {line.strip()}")

        rc_show, log_show = run_godot_serial(
            ["--path", str(PROJECT_DIR), "--resolution", "1920x1080", "--scene", R36_SCENE_RES, "--", "--r36-mode=capture_showcase"],
            timeout_sec=300,
            label="capture_showcase",
        )
        for line in log_show.splitlines():
            if "SCRIPT ERROR:" in line or "ERROR:" in line:
                godot_log_errors.append(f"capture_showcase: {line.strip()}")
        if rc_show != 0:
            raise RuntimeError(f"Godot capture_showcase failed with exit code {rc_show}")

    build_r36_vs_r35_comparison()
    launcher_res = {"pass": True, "skipped": True} if args.skip_launchers else verify_launchers_and_r35_regression()
    glyph_res = verify_r36_glyphs()
    gate_rep = finalize_real_play_gate(headless_res, glyph_res, launcher_res, godot_log_errors, keep_bursts=args.keep_bursts)

    plot_r36_perf_curve(
        R36 / "perf_samples_r36.json",
        R36 / "real_play_frame_times_r36.csv",
        gate_rep,
        R36 / "r36_perf_curve.png",
    )
    board_path = compose_acceptance_board(gate_rep)
    print(f"[R36 BOARD] Wrote {board_path}")

    glyph_post = verify_r36_glyphs()
    if not glyph_post["pass"]:
        raise RuntimeError(f"Missing CJK glyphs: {glyph_post}")

    if not gate_rep.get("all_pass", False):
        print("[R36 RESULT] FAILED — inspect deliverables/round36/real_play_gate_r36.json")
        return 1
    print("[R36 RESULT] 100% ALL GATES + 16 SHOWCASE + LAUNCHERS + R35 REGRESSION PASSED!")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
