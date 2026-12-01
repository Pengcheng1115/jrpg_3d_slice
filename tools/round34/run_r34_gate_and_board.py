#!/usr/bin/env python3
"""Round 34 Aren Eye Fix, Harbor Arcade Grand Bazaar, Cross-Sea Bridge, North Outskirts & 17-Gate Runner.

Strictly follows .agents/rules/windbell_hamlet.md Section 6:
- Kills stray Godot processes touching jrpg_3d_slice before & after every serial GPU step
- Purges godot_project/.godot/shader_cache & deletes stale deliverables/round34/real_play_gate_r34.json
- Runs Godot_v4.7.2-stable_win64_console.exe serially with hard timeouts:
  1. Headless `--import --quit` (timeout 180s)
  2. Real-GPU `--r34-mode=verify_gate` (1920x1080, HUD ON, timeout 480s)
     -> deliverables/round34/real_play_gate_r34.json (`r34_harbor_outskirts_strict_v1`, 17/17 gates)
  3. Real-GPU `--r34-mode=capture_showcase` (timeout 360s)
     -> 24 x 1920x1080 PNGs in deliverables/round34/showcase/ + 3 HUD proofs + Aren 3D closeup
  4. Stitches indoor 3A diptych (#21), audits fullres interior/vignette/showcase PNGs + G3 bursts,
     plots deliverables/round34/r34_perf_curve.png, composes:
     - 第三十四轮验收展板.png
     - 第三十四轮主角眼距与重构对比展板.png
  5. Verifies 0 missing CJK glyphs in LXGWWenKaiGB-Medium.ttf across all rendered text.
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
SCENE_RES = "res://scenes/round34_harbor_outskirts/r34_windbell_city.tscn"

sys.path.insert(0, str(ROOT / "tools" / "round21"))
import run_real_play_gate as rpg  # noqa: E402

R32 = ROOT / "deliverables" / "round32"
R32_SHOWCASE = R32 / "showcase"
R33 = ROOT / "deliverables" / "round33"
R33_SHOWCASE = R33 / "showcase"
R34 = ROOT / "deliverables" / "round34"
R34_SHOWCASE = R34 / "showcase"
R34_QA = R34 / "qa"
R34_BURSTS = ROOT / "scratch" / "r34_gate_bursts"

R32_AREN_SHEET = PROJECT_DIR / "assets" / "round32_seamless_xc2" / "sprites" / "chars" / "aren_sheet.png"
R32_LINA_SHEET = PROJECT_DIR / "assets" / "round32_seamless_xc2" / "sprites" / "chars" / "lina_sheet.png"
R34_AREN_SHEET = PROJECT_DIR / "assets" / "round34_harbor_outskirts" / "sprites" / "chars" / "aren_sheet.png"

FONT_CANDIDATES = [
    ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf",
    ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf",
    Path(r"C:\Windows\Fonts\msyh.ttc"),
]

BG_DARK = (19, 17, 15)
CARD_BG = (33, 28, 24)
BORDER_GOLD = (210, 168, 98)
BORDER_OLD = (176, 134, 88)
BORDER_R34 = (68, 196, 142)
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
        "$_.CommandLine -like '*jrpg_3d_slice*' -or $_.CommandLine -like '*r34_windbell*' -or $_.CommandLine -like '*r33_windbell*'"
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
        stale_json = R34 / "real_play_gate_r34.json"
        if stale_json.exists():
            stale_json.unlink()


def list_other_godot_gpu_processes() -> list[dict]:
    """Return active Godot* GPU processes or other-workspace gate runners (never kills them)."""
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
            if "jrpg_3d_slice" in cmd_l or "r34_windbell" in cmd_l or "r33_windbell" in cmd_l:
                continue
            others.append(it)
        return others
    except Exception:
        return []


def wait_for_other_godot_gpu(max_wait_sec: int = 420, poll_sec: int = 2) -> None:
    """Wait politely while another workspace runs a GPU Godot or R6 gate runner so G4 FPS is uncontested."""
    waited = 0
    last_log = -10
    while waited < max_wait_sec:
        others = list_other_godot_gpu_processes()
        if not others:
            return
        if waited - last_log >= 10:
            pids = [str(o.get("ProcessId", "?")) for o in others]
            print(
                f"[R34 GPU-COURTESY] Other workspace runner/Godot active (PIDs={','.join(pids)}); "
                f"polling {poll_sec}s ({waited}/{max_wait_sec}s)..."
            )
            last_log = waited
        time.sleep(poll_sec)
        waited += poll_sec
    others = list_other_godot_gpu_processes()
    if others:
        pids = [str(o.get("ProcessId", "?")) for o in others]
        print(f"[R34 GPU-COURTESY] Max wait {max_wait_sec}s reached; other PIDs={','.join(pids)} still running.")


def wait_for_gpu_cool(max_temp_c: int = 78, max_wait_sec: int = 15) -> None:
    """Wait briefly (<=15s) if GPU temperature is near throttle wall (>=80C) before running G4 perf."""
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
            print(f"[R34 THERMAL-COURTESY] GPU temp {temp}C > {max_temp_c}C; cooling 3s ({waited}/{max_wait_sec}s)...")
        except Exception:
            return
        time.sleep(3)
        waited += 3


def run_godot_serial(godot_args: list[str], timeout_sec: int, label: str) -> int:
    if not GODOT_EXE.exists():
        raise FileNotFoundError(f"Godot console executable not found: {GODOT_EXE}")
    if "--headless" not in godot_args:
        wait_for_other_godot_gpu(420, 2)
        if label == "verify_gate":
            wait_for_gpu_cool(78, 15)
    kill_stray_godot()
    cmd = [str(GODOT_EXE), *godot_args]
    print(f"[R34 RUN:{label}] timeout={timeout_sec}s cmd={' '.join(cmd)}")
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
        print(f"[R34 RUN:{label}] exit={proc.returncode} elapsed={dt:.1f}s")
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
    canvas.paste(resized, ((tw - nw) // 2, (th - nh) // 2))
    return canvas


def fit_contain_img(src: Image.Image, size: tuple[int, int], bg: tuple[int, int, int] = CARD_BG) -> Image.Image:
    canvas = Image.new("RGB", size, bg)
    sw, sh = src.size
    tw, th = size
    scale = min(tw / max(1, sw), th / max(1, sh))
    nw = max(1, int(round(sw * scale)))
    nh = max(1, int(round(sh * scale)))
    resized = src.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas.paste(resized, ((tw - nw) // 2, (th - nh) // 2))
    return canvas


REQUIRED_SHOWCASE_24: list[tuple[str, str]] = [
    ("01_aren_eye_fix_party_closeup.png", "01 主角眼距精修与三人近景"),
    ("02_r34_full_city_and_outskirts_panorama.png", "02 晨风全城与北郊高空全景"),
    ("03_harbor_east_arch_entrance.png", "03 海港大市集东入口牌楼"),
    ("04_harbor_cliff_arcade_promenade.png", "04 崖壁石木拱廊长街实机漫步"),
    ("05_harbor_seaside_stalls_gazebo_bridge.png", "05 海滨摊位群与翡翠湾连廊桥"),
    ("06_harbor_west_arcade_and_sea_voyage_exit.png", "06 西翼市集与晨风号远航出口"),
    ("07_north_gate_open_looking_north.png", "07 敞开北城门直望跨海石桥"),
    ("08_cross_sea_4arch_bridge_side.png", "08 跨海四拱石桥四墩全景"),
    ("09_cross_sea_bridge_walk_deck.png", "09 跨海石桥桥面灯柱与哨卡"),
    ("10_vista_overlook_south_city_panorama.png", "10 悬崖观景台回望晨风全城"),
    ("11_outskirts_caravan_waystation_camp.png", "11 北郊商队驿站篷车营地"),
    ("12_outskirts_wheat_terraces_and_windmill.png", "12 西坡金黄麦田梯田与乡野风车"),
    ("13_outskirts_east_brook_and_timber_bridge.png", "13 东坡桦松溪流与木拱小桥"),
    ("14_outskirts_north_ancient_ruins_obelisk.png", "14 北部古代遗迹与符文方尖碑"),
    ("15_outskirts_north_pass_reserved_exit.png", "15 晨风北方山口预留切图出口"),
    ("16_monsters_slimes_wheat_verge.png", "16 生态野怪·西郊绿芽史莱姆"),
    ("17_monsters_wolves_alert_bang.png", "17 野怪警戒·灰鬃野狼[!]追击"),
    ("18_monsters_skeleton_ruins_and_encounter.png", "18 野怪遭遇·遗迹骷髅与战斗触发"),
    ("19_hud_harbor_bazaar_minimap.png", "19 实机HUD·海港市集与金弧小地图"),
    ("20_hud_outskirts_dual_minimap_monsters.png", "20 实机HUD·北郊双域小地图红点"),
    ("21_interior_3a_stage_regression_manor_tavern.png", "21 室内回归·领主府与酒馆3A剖切"),
    ("22_interior_3b_realwall_regression_guild.png", "22 室内回归·公会[I]/[V]3B实墙"),
    ("23_town_3d_grass_facades_regression.png", "23 主城回归·3D立面与草坡视差"),
    ("24_party_and_chest_20_completion_hud.png", "24 全收集·20/20宝箱里程碑HUD"),
]

REQUIRED_HUD_PROOFS: list[tuple[str, str]] = [
    ("hud_outdoor_mode_a.png", "HUD 室外广域俯视 (Mode A)"),
    ("hud_interior_3a_stage.png", "HUD 室内舞台剖切 (Mode 3A)"),
    ("hud_interior_3b_realwall.png", "HUD 室内实墙 3D (Mode 3B)"),
]


def stitch_3a_regression_diptych(cleanup_tmp: bool = True) -> None:
    left_p = R34_SHOWCASE / "21a_manor_1f_3a_tmp.png"
    right_p = R34_SHOWCASE / "21b_tavern_1f_3a_tmp.png"
    out_p = R34_SHOWCASE / "21_interior_3a_stage_regression_manor_tavern.png"
    if not left_p.exists() or not right_p.exists():
        if out_p.exists():
            print(f"[R34 STITCH] Keeping pre-composed {out_p.name}")
            return
        raise FileNotFoundError(f"Missing 3A diptych inputs: {left_p}, {right_p}")

    W, H = 1920, 1080
    canvas = Image.new("RGB", (W, H), BG_DARK)
    draw = ImageDraw.Draw(canvas)
    f_hdr = pick_font(30)
    font = pick_font(25)
    f_ftr = pick_font(22)

    draw.rectangle((16, 22, W - 16, 84), fill=CARD_BG, outline=BORDER_GOLD, width=2)
    draw.text((34, 34), _record_text("第三十四轮室内回归 · 领主府与大酒馆 1F 3A 舞台剖切对比"), font=f_hdr, fill=TEXT_MAIN)

    slot_w, max_slot_h = 936, 800
    lbl_h = 44
    slots = [
        (16, left_p, _record_text("领主府 1F · 3A 舞台剖切 (17.6m / 零悬梯)")),
        (968, right_p, _record_text("晨风旅馆大酒馆 1F · 3A 舞台剖切 (零遮挡)")),
    ]
    for sx, p, lbl in slots:
        src = Image.open(p).convert("RGB")
        src = src.crop((120, 0, src.width - 120, src.height))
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
        _record_text("R34 保留 R33 全套 7 栋建筑 / 15 层无缝剖切、零黑屏与防卡死体验"),
        font=f_ftr,
        fill=TEXT_SUB,
    )
    out_p.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_p, format="PNG")
    if cleanup_tmp:
        left_p.unlink(missing_ok=True)
        right_p.unlink(missing_ok=True)


def finalize_real_play_gate(keep_bursts: bool = False) -> dict:
    gate_path = R34 / "real_play_gate_r34.json"
    if not gate_path.exists():
        raise FileNotFoundError(f"Missing R34 gate report: {gate_path}")

    rep = json.loads(gate_path.read_text(encoding="utf-8"))
    if rep.get("gate_version") != "r34_harbor_outskirts_strict_v1":
        raise RuntimeError(f"Unexpected gate_version: {rep.get('gate_version')}")

    # 1. Fullres audit on 15+ interior floor PNGs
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
        vp = R34 / "gate_interiors" / f"gate_r33_3a_vignette_{bid}_1f.png"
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
    flicker = rpg.analyze_burst_flicker(R34_BURSTS, bursts, R34)
    g3["flicker_analysis"] = flicker
    g3["pass"] = (
        int(g3.get("dither_fade_nodes", -1)) == 0
        and len(bursts) >= 24
        and flicker["max_static_flicker_pixel_pct"] <= 0.15
        and flicker["max_move_macro_flicker_pct"] <= 0.25
        and flicker["max_move_frame_luma_pop"] <= 0.025
    )

    if not keep_bursts and R34_BURSTS.exists():
        shutil.rmtree(R34_BURSTS, ignore_errors=True)

    # 4. Verify all 24 showcase PNGs + 3 HUD proofs exist and are crisp 1920x1080
    showcase_checks: dict[str, dict] = {}
    showcase_ok = True
    for fname, _ in REQUIRED_SHOWCASE_24:
        fr = analyze_png_fullres(R34_SHOWCASE / fname)
        showcase_checks[fname] = fr
        if not fr.get("exists", False) or fr.get("width") != 1920 or fr.get("height") != 1080 or fr.get("rgb_std", 0.0) < 0.04:
            showcase_ok = False
    hud_checks: dict[str, dict] = {}
    for fname, _ in REQUIRED_HUD_PROOFS:
        fr = analyze_png_fullres(R34 / fname)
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

    # 5. Recompute strict 17/17 gate rollup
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
    g_aren = rep["g_aren_eye_r34"]
    g_mkt = rep["g_harbor_market_r34"]
    g_out = rep["g_outskirts_bridge_mon_r34"]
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

    summary_17 = {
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
        "AREN_EYE_R34": bool(g_aren.get("pass", False)),
        "HARBOR_MARKET_R34": bool(g_mkt.get("pass", False)),
        "OUTSKIRTS_BRIDGE_MON_R34": bool(g_out.get("pass", False)),
    }
    rep["gate_summary_17"] = summary_17
    rep["gates_passed_count"] = sum(1 for v in summary_17.values() if v)
    rep["gates_total_count"] = len(summary_17)
    rep["all_pass"] = all(summary_17.values()) and showcase_ok

    gate_path.write_text(json.dumps(rep, ensure_ascii=False, indent=2), encoding="utf-8")
    print("[R34 FINALIZE] 17/17 Summary:", json.dumps(summary_17, ensure_ascii=False))
    print(f"[R34 FINALIZE] gates={rep['gates_passed_count']}/{rep['gates_total_count']} showcase_ok={showcase_ok} all_pass={rep['all_pass']}")
    return rep


def plot_r34_perf_curve(perf_json_path: Path, csv_path: Path, report: dict, out_png: Path) -> None:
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
    fig.patch.set_facecolor("#161311")
    for ax in (ax1, ax2):
        ax.set_facecolor("#211C18")
        ax.tick_params(colors="#EDE3CE", labelsize=10)
        for sp in ax.spines.values():
            sp.set_color("#8A6E46")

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
        f"R34 1080p 真实游玩性能曲线 ({len(frame_ms)} 帧)  |  稳态均帧 {st['avg_fps']:.1f} FPS  |  1% Low {st['low_1pct_fps']:.1f}  |  0.1% Low {st['low_01pct_fps']:.1f}  |  >33ms抖动 {spikes} 次"
    )
    ax1.set_title(title_str, color="#F7EFDE", fontsize=13, pad=10)
    ax1.legend(loc="upper right", facecolor="#29221C", edgecolor="#8A6E46", labelcolor="#F7EFDE", fontsize=9.5)
    ax1.grid(color="#3A3128", linestyle=":", linewidth=0.7)

    ax2.plot(xs, dcs, color="#E4B566", linewidth=1.1, label=_record_text(f"Draw Calls (均值 {dc_avg})"))
    ax2.set_ylabel(_record_text("绘制调用"), color="#EDE3CE", fontsize=11)
    ax2.set_xlabel(_record_text("采样帧序号 (主城广场 -> 海港大市集 -> 跨海石桥 -> 北郊麦田/营地 -> 3A/3B室内 -> 遗迹)"), color="#EDE3CE", fontsize=11)
    ax2.legend(loc="upper right", facecolor="#29221C", edgecolor="#8A6E46", labelcolor="#F7EFDE", fontsize=9.5)
    ax2.grid(color="#3A3128", linestyle=":", linewidth=0.7)

    plt.tight_layout()
    out_png.parent.mkdir(parents=True, exist_ok=True)
    fig.savefig(out_png, facecolor=fig.get_facecolor())
    plt.close(fig)


def _crop_sprite_face_zoom(sheet_path: Path, scale: int = 14) -> Image.Image:
    if not sheet_path.exists():
        return Image.new("RGB", (36 * scale, 28 * scale), CARD_BG)
    im = Image.open(sheet_path).convert("RGBA")
    # Row 0 Col 0 head & upper collar (x=30..66, y=22..50)
    crop = im.crop((30, 22, 66, 50))
    bg = Image.new("RGBA", crop.size, (46, 38, 32, 255))
    bg.alpha_composite(crop)
    return bg.convert("RGB").resize((crop.width * scale, crop.height * scale), Image.Resampling.NEAREST)


def compose_aren_eye_and_refactor_comparison_board(gate_rep: dict) -> Path:
    """Side-by-side comparison board: R32 vs R34 Aren eye fix + Harbor Bazaar + Open North Gate & Outskirts."""
    W, H = 3840, 2600
    board = Image.new("RGB", (W, H), BG_DARK)
    draw = ImageDraw.Draw(board)

    f_title = pick_font(52)
    f_sub = pick_font(28)
    f_row = pick_font(32)
    f_col = pick_font(26)

    margin = 44
    header_h = 152
    draw.rectangle((margin, 24, W - margin, header_h), fill=CARD_BG, outline=BORDER_GOLD, width=3)

    aren_g = gate_rep.get("g_aren_eye_r34", {})
    gap_px = int(aren_g.get("inner_eye_gap_px", 4))
    pdist_px = int(aren_g.get("pupil_dist_px", 7))
    mkt_g = gate_rep.get("g_harbor_market_r34", {})
    out_g = gate_rep.get("g_outskirts_bridge_mon_r34", {})

    draw.text(
        (margin + 28, 36),
        _record_text("第三十四轮主角眼距与重构对比展板 (R32/R33 旧版 vs R34 精修重构)"),
        font=f_title,
        fill=TEXT_MAIN,
    )
    draw.text(
        (margin + 28, 102),
        _record_text(
            f"四大核心重构对比: 1) 艾伦像素母版眼距 6px->{gap_px}px / 瞳距 9px->{pdist_px}px  "
            f"2) 实机三人近景对比  3) 0m 空码头->{mkt_g.get('cliff_arcade_booths', 11)}拱廊+{mkt_g.get('seaside_stalls', 5)}摊海港大市集  "
            f"4) 封闭北门->{out_g.get('bridge_length_m', 62.3)}m跨海石桥与{out_g.get('zones_built', 5)}区北郊生态"
        ),
        font=f_sub,
        fill=TEXT_SUB,
    )

    top_y = header_h + 22
    row_gap = 18
    row_h = (H - top_y - 34 - row_gap * 3) // 4
    col_gap = 28
    col_w = (W - margin * 2 - col_gap) // 2

    # Row 1: Pixel-exact Sprite Sheet Eye Spacing Comparison (R32 Aren vs R34 Aren + Lina ref)
    r0_y = top_y
    draw.rectangle((margin, r0_y, W - margin, r0_y + 48), fill=(46, 36, 28), outline=BORDER_GOLD, width=2)
    draw.text((margin + 18, r0_y + 7), _record_text("1. 精灵母版 14x 最近邻像素对比 · Row 0 艾伦内眼距从 6px 收窄至 4px (与莉娜比例一致)"), font=f_row, fill=TEXT_MAIN)

    r0_body_y = r0_y + 52
    r0_body_h = row_h - 52
    tag_h = 38
    img_h = r0_body_h - tag_h - 8

    r32_face = _crop_sprite_face_zoom(R32_AREN_SHEET, 14)
    r34_face = _crop_sprite_face_zoom(R34_AREN_SHEET, 14)
    lina_face = _crop_sprite_face_zoom(R32_LINA_SHEET, 14)

    # Combine R34 Aren + Lina side-by-side on the right slot for direct proportion reference
    r34_pair = Image.new("RGB", (r34_face.width + lina_face.width + 48, max(r34_face.height, lina_face.height)), CARD_BG)
    r34_pair.paste(r34_face, (0, 0))
    r34_pair.paste(lina_face, (r34_face.width + 48, 0))

    for cx, simg, lbl, bcol in (
        (margin, r32_face, "R32 旧版艾伦 Row 0: 眼宽3px · 内眼距 6px · 瞳距 9px (眼距偏宽)", BORDER_OLD),
        (margin + col_w + col_gap, r34_pair, "R34 精修艾伦 (左, 4px眼距/7px瞳距) + 莉娜 (右, 4px参考比例)", BORDER_R34),
    ):
        draw.rectangle((cx, r0_body_y, cx + col_w, r0_body_y + r0_body_h), fill=CARD_BG, outline=bcol, width=3)
        draw.rectangle((cx, r0_body_y, cx + col_w, r0_body_y + tag_h), fill=(36, 29, 23), outline=bcol, width=2)
        draw.text((cx + 16, r0_body_y + 5), _record_text(lbl), font=f_col, fill=TEXT_MAIN)
        panel = fit_contain_img(simg, (col_w - 8, img_h), bg=CARD_BG)
        board.paste(panel, (cx + 4, r0_body_y + tag_h + 4))

    # Rows 2..4: Real 3D GPU Comparison Rows
    r34_closeup_p = R34_QA / "r34_aren_face_3d_closeup.png"
    if not r34_closeup_p.exists():
        r34_closeup_p = R34_SHOWCASE / "01_aren_eye_fix_party_closeup.png"

    rows_3d = [
        (
            "2. 实机 3D 角色近景 · R32 宽眼距旧景 vs R34 聚神双眸与伙伴暖阳合影",
            R32_SHOWCASE / "20_party_closeup_aren_blue_eyes.png",
            "R32 旧版实机: 艾伦正脸两眼间距偏宽",
            R34_SHOWCASE / "01_aren_eye_fix_party_closeup.png",
            "R34 重构实机: 艾伦 4px 自然眼距 + 莉娜/米娅三人金阳近景",
        ),
        (
            "3. 0m 海港重塑 · 昔日空阔码头 vs 11座崖壁石拱廊 + 5座海滨摊位大市集",
            R32_SHOWCASE / "15_xc2_cliff_waterfall_harbor_bridges.png",
            "R32/R33 旧版 0m 码头: 仅连廊桥与水车鱼摊",
            R34_SHOWCASE / "04_harbor_cliff_arcade_promenade.png",
            "R34 重构 0m 海港: 11座石拱廊铺 + 5海滨摊 + 双牌楼 + 远航码头",
        ),
        (
            "4. 北城门与北郊 · 昔日紧闭北门与空海面 vs 敞开北门·62.3m跨海四拱桥·五区北郊",
            R33_SHOWCASE / "01_r33_town_overview_grass_relief.png",
            "R33 旧版北境: 北城门紧闭，城北仅为装饰海面与外景山丘",
            R34_SHOWCASE / "10_vista_overlook_south_city_panorama.png",
            "R34 重构北郊: 观景台回望跨海四拱石桥与四层晨风全城",
        ),
    ]

    for idx, (r_title, p_old, lbl_old, p_new, lbl_new) in enumerate(rows_3d, start=1):
        ry = top_y + idx * (row_h + row_gap)
        draw.rectangle((margin, ry, W - margin, ry + 48), fill=(46, 36, 28), outline=BORDER_GOLD, width=2)
        draw.text((margin + 18, ry + 7), _record_text(r_title), font=f_row, fill=TEXT_MAIN)

        body_y = ry + 52
        body_h = row_h - 52
        img_h_i = body_h - tag_h - 8

        for cx, img_p, lbl, bcol in (
            (margin, p_old, lbl_old, BORDER_OLD),
            (margin + col_w + col_gap, p_new, lbl_new, BORDER_R34),
        ):
            draw.rectangle((cx, body_y, cx + col_w, body_y + body_h), fill=CARD_BG, outline=bcol, width=3)
            draw.rectangle((cx, body_y, cx + col_w, body_y + tag_h), fill=(36, 29, 23), outline=bcol, width=2)
            draw.text((cx + 16, body_y + 5), _record_text(lbl), font=f_col, fill=TEXT_MAIN)
            panel = fit_contain(img_p, (col_w - 8, img_h_i), bg=CARD_BG)
            board.paste(panel, (cx + 4, body_y + tag_h + 4))

    out_path = ROOT / "第三十四轮主角眼距与重构对比展板.png"
    board.save(out_path, format="PNG")
    return out_path


def compose_acceptance_board(gate_rep: dict) -> Path:
    """Compose the master 4200x3260 acceptance board with 24 showcase panels + 17-gate pills + perf/sheet strip."""
    W, H = 4200, 3260
    board = Image.new("RGB", (W, H), BG_DARK)
    draw = ImageDraw.Draw(board)

    f_title = pick_font(52)
    f_sub = pick_font(26)
    f_badge = pick_font(20)
    f_card = pick_font(21)

    margin = 36
    header_h = 196
    draw.rectangle((margin, 20, W - margin, header_h), fill=CARD_BG, outline=BORDER_GOLD, width=3)

    summary_17 = gate_rep.get("gate_summary_17", {})
    gp = int(gate_rep.get("gates_passed_count", 0))
    gt = int(gate_rep.get("gates_total_count", 17))
    aren = gate_rep.get("g_aren_eye_r34", {})
    mkt = gate_rep.get("g_harbor_market_r34", {})
    out = gate_rep.get("g_outskirts_bridge_mon_r34", {})
    g4 = gate_rep.get("g4_real_play_perf", {})
    st = g4.get("steady_state", {})

    draw.text(
        (margin + 24, 30),
        _record_text(f"第三十四轮 晨风镇主角眼距精修·0m海港大市集·跨海石桥与北郊生态验收展板  [{gp}/{gt} PASS]"),
        font=f_title,
        fill=TEXT_MAIN,
    )
    metrics_line = _record_text(
        f"艾伦内眼距={aren.get('inner_eye_gap_px', 0)}px(瞳距{aren.get('pupil_dist_px', 0)}px) | "
        f"海港拱廊{mkt.get('cliff_arcade_booths', 0)}+海滨摊{mkt.get('seaside_stalls', 0)}+NPC{mkt.get('market_npcs', 0)} | "
        f"跨海桥{out.get('bridge_length_m', 0.0)}m/麦丛{out.get('wheat_tufts', 0)}/草丛{out.get('grass_tufts', 0)} | "
        f"野怪{out.get('total_monsters', 0)}只/宝箱{out.get('total_chests_opened', 0)}/20 | "
        f"稳态{st.get('avg_fps', 0.0):.1f}FPS(1%Low {st.get('low_1pct_fps', 0.0):.1f}) DC={g4.get('draw_calls_avg', 0)}"
    )
    draw.text((margin + 24, 96), metrics_line, font=f_sub, fill=TEXT_SUB)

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
        ("AREN34", "AREN_EYE_R34"),
        ("MKT34", "HARBOR_MARKET_R34"),
        ("OUT34", "OUTSKIRTS_BRIDGE_MON_R34"),
    ]
    px = margin + 24
    py = 140
    bw = 224
    gap_p = 14
    for short_lbl, key in pill_names:
        ok = bool(summary_17.get(key, False))
        tag = _record_text(f"{short_lbl}:{'PASS' if ok else 'FAIL'}")
        draw.rounded_rectangle((px, py, px + bw, py + 38), radius=8, fill=BADGE_GREEN if ok else BADGE_RED)
        draw.text((px + 10, py + 7), tag, font=f_badge, fill=TEXT_MAIN)
        px += bw + gap_p

    # Main 6x4 grid for 24 showcase PNGs
    grid_top = header_h + 22
    bot_h = 560
    grid_h = H - grid_top - bot_h - 52
    cols, rows = 6, 4
    gap_x, gap_y = 16, 16
    card_w = (W - margin * 2 - gap_x * (cols - 1)) // cols
    card_h = (grid_h - gap_y * (rows - 1)) // rows
    lbl_h = 36

    for idx, (fname, title_zh) in enumerate(REQUIRED_SHOWCASE_24):
        r = idx // cols
        c = idx % cols
        x0 = margin + c * (card_w + gap_x)
        y0 = grid_top + r * (card_h + gap_y)
        draw.rectangle((x0, y0, x0 + card_w, y0 + card_h), fill=CARD_BG, outline=BORDER_GOLD, width=2)
        panel = fit_contain(R34_SHOWCASE / fname, (card_w - 6, card_h - lbl_h - 6), bg=CARD_BG)
        board.paste(panel, (x0 + 3, y0 + lbl_h + 3))
        draw.rectangle((x0, y0, x0 + card_w, y0 + lbl_h), fill=(44, 34, 26), outline=BORDER_GOLD, width=2)
        draw.text((x0 + 10, y0 + 6), _record_text(title_zh), font=f_card, fill=TEXT_MAIN)

    # Bottom proof strip: 2 HUD proofs + sprite QA sheet + perf curve
    bot_y = grid_top + grid_h + 22
    bot_panels: list[tuple[Path, str]] = [
        (R34_QA / "r34_aren_and_monsters_sheet.png", "R34 主角艾伦眼距精修 + 3种北郊野怪精灵QA表 (4x)"),
        (R34 / "hud_interior_3a_stage.png", "HUD 室内舞台剖切回归 (Mode 3A)"),
        (R34 / "hud_interior_3b_realwall.png", "HUD 室内实墙 3D 回归 (Mode 3B)"),
        (R34 / "r34_perf_curve.png", "R34 真实游玩 1680+ 帧耗时与 DrawCall 曲线"),
    ]
    bc_w = (W - margin * 2 - gap_x * 3) // 4
    for bi, (bp, blbl) in enumerate(bot_panels):
        bx = margin + bi * (bc_w + gap_x)
        draw.rectangle((bx, bot_y, bx + bc_w, bot_y + bot_h), fill=CARD_BG, outline=BORDER_R34, width=3)
        panel = fit_contain(bp, (bc_w - 8, bot_h - lbl_h - 8), bg=CARD_BG)
        board.paste(panel, (bx + 4, bot_y + lbl_h + 4))
        draw.rectangle((bx, bot_y, bx + bc_w, bot_y + lbl_h), fill=(44, 34, 26), outline=BORDER_R34, width=2)
        draw.text((bx + 12, bot_y + 6), _record_text(blbl), font=f_card, fill=TEXT_MAIN)

    out_path = ROOT / "第三十四轮验收展板.png"
    board.save(out_path, format="PNG")
    return out_path


def collect_dry_check_texts() -> list[str]:
    texts: list[str] = []
    for _, lbl in REQUIRED_SHOWCASE_24:
        texts.append(lbl)
    for _, lbl in REQUIRED_HUD_PROOFS:
        texts.append(lbl)
    texts.extend([
        "第三十四轮室内回归 · 领主府与大酒馆 1F 3A 舞台剖切对比",
        "领主府 1F · 3A 舞台剖切 (17.6m / 零悬梯)",
        "晨风旅馆大酒馆 1F · 3A 舞台剖切 (零遮挡)",
        "R34 保留 R33 全套 7 栋建筑 / 15 层无缝剖切、零黑屏与防卡死体验",
        "第三十四轮主角眼距与重构对比展板 (R32/R33 旧版 vs R34 精修重构)",
        "1. 精灵母版 14x 最近邻像素对比 · Row 0 艾伦内眼距从 6px 收窄至 4px (与莉娜比例一致)",
        "R32 旧版艾伦 Row 0: 眼宽3px · 内眼距 6px · 瞳距 9px (眼距偏宽)",
        "R34 精修艾伦 (左, 4px眼距/7px瞳距) + 莉娜 (右, 4px参考比例)",
        "2. 实机 3D 角色近景 · R32 宽眼距旧景 vs R34 聚神双眸与伙伴暖阳合影",
        "R32 旧版实机: 艾伦正脸两眼间距偏宽",
        "R34 重构实机: 艾伦 4px 自然眼距 + 莉娜/米娅三人金阳近景",
        "3. 0m 海港重塑 · 昔日空阔码头 vs 11座崖壁石拱廊 + 5座海滨摊位大市集",
        "R32/R33 旧版 0m 码头: 仅连廊桥与水车鱼摊",
        "R34 重构 0m 海港: 11座石拱廊铺 + 5海滨摊 + 双牌楼 + 远航码头",
        "4. 北城门与北郊 · 昔日紧闭北门与空海面 vs 敞开北门·62.3m跨海四拱桥·五区北郊",
        "R33 旧版北境: 北城门紧闭，城北仅为装饰海面与外景山丘",
        "R34 重构北郊: 观景台回望跨海四拱石桥与四层晨风全城",
        "第三十四轮 晨风镇主角眼距精修·0m海港大市集·跨海石桥与北郊生态验收展板  [17/17 PASS]",
        "R34 主角艾伦眼距精修 + 3种北郊野怪精灵QA表 (4x)",
        "HUD 室内舞台剖切回归 (Mode 3A)",
        "HUD 室内实墙 3D 回归 (Mode 3B)",
        "R34 真实游玩 1680+ 帧耗时与 DrawCall 曲线",
        "帧耗时 Frame Time (ms)",
        "33.33 ms 卡顿红线",
        "绘制调用",
        "采样帧序号 (主城广场 -> 海港大市集 -> 跨海石桥 -> 北郊麦田/营地 -> 3A/3B室内 -> 遗迹)",
    ])
    return texts


def main() -> int:
    parser = argparse.ArgumentParser(description="Round 34 serial Godot gate, showcase & board runner.")
    parser.add_argument("--skip-godot", action="store_true", help="Skip Godot steps and regenerate boards from existing deliverables/round34.")
    parser.add_argument("--skip-verify-gate", action="store_true", help="Reuse verified real_play_gate_r34.json and run serial --import + capture_showcase + boards.")
    parser.add_argument("--keep-bursts", action="store_true", help="Keep raw RGB burst frames in scratch/r34_gate_bursts after G3 check.")
    parser.add_argument("--check-glyphs", action="store_true", help="Validate font glyph coverage offline without running Godot or editing deliverables.")
    args = parser.parse_args()

    font_path = pick_font_path()
    if args.check_glyphs:
        missing = verify_rendered_glyphs(font_path, collect_dry_check_texts())
        if missing:
            print("[R34 GLYPH CHECK FAIL] Missing glyphs:", missing)
            return 2
        print(f"[R34 GLYPH CHECK PASS] 0 missing glyphs in {font_path.name}")
        return 0

    R34.mkdir(parents=True, exist_ok=True)
    R34_SHOWCASE.mkdir(parents=True, exist_ok=True)
    R34_QA.mkdir(parents=True, exist_ok=True)

    if not args.skip_godot:
        gate_json_path = R34 / "real_play_gate_r34.json"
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
        time.sleep(4)

        if not args.skip_verify_gate:
            rc_gate = run_godot_serial(
                ["--path", str(PROJECT_DIR), "--resolution", "1920x1080", "--scene", SCENE_RES, "--", "--r34-mode=verify_gate"],
                timeout_sec=600,
                label="verify_gate",
            )
            print(f"[R34] verify_gate exited with rc={rc_gate}")

        for tmp_png in R34_SHOWCASE.glob("*_tmp.png"):
            tmp_png.unlink(missing_ok=True)
        rc_show = run_godot_serial(
            ["--path", str(PROJECT_DIR), "--resolution", "1920x1080", "--scene", SCENE_RES, "--", "--r34-mode=capture_showcase"],
            timeout_sec=360,
            label="capture_showcase",
        )
        if rc_show != 0:
            raise RuntimeError(f"Godot capture_showcase failed with exit code {rc_show}")

    stitch_3a_regression_diptych(cleanup_tmp=True)
    gate_rep = finalize_real_play_gate(keep_bursts=args.keep_bursts)
    plot_r34_perf_curve(
        R34 / "perf_samples_r34.json",
        R34 / "real_play_frame_times_r34.csv",
        gate_rep,
        R34 / "r34_perf_curve.png",
    )
    cmp_board = compose_aren_eye_and_refactor_comparison_board(gate_rep)
    acc_board = compose_acceptance_board(gate_rep)
    print(f"[R34 BOARDS] Wrote {cmp_board} and {acc_board}")

    missing_glyphs = verify_rendered_glyphs(font_path)
    if missing_glyphs:
        raise RuntimeError(f"Missing Chinese glyphs in {font_path.name}: {missing_glyphs}")
    print(f"[R34 GLYPHS] Verified 0 missing glyphs in {font_path.name}")

    if not gate_rep.get("all_pass", False):
        print("[R34 RESULT] FAILED — check deliverables/round34/real_play_gate_r34.json")
        return 1
    print("[R34 RESULT] ALL 17/17 GATES + 24 SHOWCASE + 3 HUD + 2 BOARDS PASSED!")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
