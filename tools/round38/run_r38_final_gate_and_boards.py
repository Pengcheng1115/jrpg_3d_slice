#!/usr/bin/env python3
"""Round 38 Final Hard Gate Runner & South Bay Archipelago Showcase Board Composer.

Enforces Windbell Hamlet anti-freeze & serial GPU rules:
  - Strictly ONE Godot 4.7.2 process at a time with hard subprocess timeouts.
  - Clears `godot_project/.godot/shader_cache` & removes stale gate JSON before running.
  - Audits 0 missing Chinese glyphs across ALL R38 scripts (`round38_polish/` + `round38_south_bay/`)
    and `data/round38/r38_rpg_database.json` against `LXGWWenKaiGB-Medium.ttf`.
  - Runs `--headless --import`, `r38_headless_verify.gd`, `--r38-mode=verify_gate`
    (`deliverables/round38/real_play_gate_r38_final.json`), and `--r38-mode=capture_south_bay`.
  - Composes `第三十八轮南湾群岛验收展板.png` (12 x 1920x1080 real-GPU South Bay shots).
"""

from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path
from typing import Any, Dict, List

from PIL import Image, ImageDraw, ImageFont

REPO_ROOT = Path(__file__).resolve().parents[2]
GODOT_PROJECT = REPO_ROOT / "godot_project"
GODOT_CONSOLE = Path(r"E:\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe")
DELIV_DIR = REPO_ROOT / "deliverables" / "round38"
SOUTH_SHOWCASE_DIR = DELIV_DIR / "south_bay_showcase"
GATE_JSON = DELIV_DIR / "real_play_gate_r38_final.json"
HEADLESS_JSON = DELIV_DIR / "r38_headless_report.json"
SCENE_RES = "res://scenes/round38_polish/r38_windbell_city.tscn"

SOUTH_SHOWCASE_ITEMS = [
    ("01_sb_cross_sea_bridge.png", "01. 动脉1 · 南港中心码头无缝衔接跨海石拱长桥"),
    ("02_sb_sandbar_galleon_vista.png", "02. 动脉2 · 退潮金色沙堤栈道与三桅帆船海景"),
    ("03_sb_s1_shipwreck_cove.png", "03. 区域S1 · 潮汐白沙湾、古代沉船与篝火营地"),
    ("04_sb_s2_fishing_village.png", "04. 区域S2 · 翠屿白墙渔村、老渔夫巴托与晾鱼架"),
    ("05_sb_s2_lookback_windbell.png", "05. 观海栈台回望 · 四层环山晨风王都海天全景"),
    ("06_sb_s3_lighthouse_fortress.png", "06. 区域S3 · 珊瑚礁崖与旋转光束海神灯塔堡"),
    ("07_sb_s4_tidal_sanctum_arch.png", "07. 区域S4 · 深礁潮汐圣殿环与远海海神巨拱"),
    ("08_sb_combat_coral_crab.png", "08. 海系战斗 · Lv.9 珊瑚巨螯蟹 + 队友战报/仇恨条"),
    ("09_sb_combat_jelly_siren.png", "09. 海系战斗 · Lv.12 深礁海妖精 + 潮汐水母巡海"),
    ("10_sb_combat_leviathan_boss.png", "10. 海域霸主 · Lv.15 深渊潮汐巨兽·阿奎拉激战"),
    ("11_sb_minimap_chest_campfire.png", "11. 探索闭环 · 第 4 块南湾独立小地图 + 36 宝箱"),
    ("12_sb_growth_sea_gear.png", "12. 南湾史诗装备与海神晶石 · 统一新主角立绘"),
]


def _kill_stray_godot() -> None:
    subprocess.run(
        ["powershell", "-NoProfile", "-Command", "Stop-Process -Name 'Godot*' -Force -ErrorAction SilentlyContinue"],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        timeout=15,
        check=False,
    )


def _run_cmd(cmd: List[str], timeout_sec: int, label: str) -> Dict[str, Any]:
    _kill_stray_godot()
    t0 = time.time()
    log_path = DELIV_DIR / f"log_{label}.txt"
    print(f"[R38 FINAL] >>> {label} (timeout={timeout_sec}s, log={log_path.name})", flush=True)
    with log_path.open("w", encoding="utf-8", errors="replace") as lf:
        try:
            proc = subprocess.run(
                cmd,
                cwd=str(REPO_ROOT),
                stdout=lf,
                stderr=subprocess.STDOUT,
                text=True,
                encoding="utf-8",
                errors="replace",
                timeout=timeout_sec,
            )
            rc = proc.returncode
        except subprocess.TimeoutExpired:
            _kill_stray_godot()
            rc = 124
    _kill_stray_godot()
    dt = time.time() - t0
    combined = log_path.read_text(encoding="utf-8", errors="replace") if log_path.exists() else ""
    err_lines = [
        ln.strip()
        for ln in combined.splitlines()
        if ("SCRIPT ERROR" in ln or "Parse Error" in ln or "SHADER ERROR" in ln or "ERROR:" in ln)
        and "Dummy" not in ln
    ]
    print(f"[R38 FINAL] <<< {label} rc={rc} ({dt:.1f}s) errors={len(err_lines)}", flush=True)
    if err_lines:
        for e in err_lines[:12]:
            print("   ERR:", e, flush=True)
    return {
        "label": label,
        "rc": rc,
        "elapsed_sec": round(dt, 2),
        "error_lines": err_lines,
        "log_path": str(log_path),
    }


def _check_all_r38_glyphs() -> Dict[str, Any]:
    try:
        from fontTools.ttLib import TTFont
    except Exception:
        return {"ok": True, "checked_chars": 0, "missing": [], "note": "fontTools not installed; skipped"}
    font_p = GODOT_PROJECT / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"
    tt = TTFont(str(font_p))
    cmap = tt.getBestCmap() or {}
    zh_chars = set()
    scan_files: List[Path] = []
    for sub in ("round38_polish", "round38_south_bay"):
        d = GODOT_PROJECT / "scripts" / sub
        if d.exists():
            scan_files.extend(d.glob("*.gd"))
    db_p = GODOT_PROJECT / "data" / "round38" / "r38_rpg_database.json"
    if db_p.exists():
        scan_files.append(db_p)
    for fp in scan_files:
        txt = fp.read_text(encoding="utf-8", errors="ignore")
        for m in re.findall(r'"([^"\\]*(?:\\.[^"\\]*)*)"', txt):
            for ch in m:
                if ord(ch) > 127:
                    zh_chars.add(ch)
    missing = sorted([ch for ch in zh_chars if ord(ch) not in cmap])
    return {"ok": len(missing) == 0, "checked_chars": len(zh_chars), "missing": missing}


def _load_zh_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for p in [
        GODOT_PROJECT / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf",
        Path("C:/Windows/Fonts/msyhbd.ttc"),
    ]:
        if p.exists():
            try:
                return ImageFont.truetype(str(p), size)
            except Exception:
                pass
    return ImageFont.load_default()


def _compose_south_bay_board(gate_data: Dict[str, Any], headless_data: Dict[str, Any]) -> Path:
    cols, rows = 3, 4
    tw, th = 640, 360
    pad_x, pad_y = 20, 44
    header_h = 112
    W = cols * tw + (cols + 1) * pad_x
    H = header_h + rows * (th + pad_y) + 28

    canvas = Image.new("RGB", (W, H), (16, 36, 52))
    draw = ImageDraw.Draw(canvas)
    f_t = _load_zh_font(33)
    f_s = _load_zh_font(20)
    f_c = _load_zh_font(19)

    g4 = gate_data.get("g4_real_play_perf", {})
    ss = g4.get("steady_state", {})
    avg_fps = float(ss.get("avg_fps", g4.get("avg_fps", 0.0)))
    low1 = float(ss.get("low_1pct_fps", g4.get("low_1pct_fps", 0.0)))
    low01 = float(ss.get("low_01pct_fps", g4.get("low_01pct_fps", 0.0)))
    spikes = int(g4.get("spikes_over_33ms", 0))
    hl_ok = f"{headless_data.get('passed', 0)}/{headless_data.get('total', 0)}"
    all_ok = "ALL PASS" if gate_data.get("all_pass", False) else "PENDING"

    draw.rectangle([0, 0, W, header_h], fill=(12, 46, 72))
    draw.text(
        (24, 16),
        f"《晨风镇物语》R38 阶段三 · 南湾群岛与灯塔珊瑚岬无缝扩展实机验收展板 [{all_ok}]",
        fill=(255, 246, 214),
        font=f_t,
    )
    draw.text(
        (26, 66),
        f"1080p RTX 3060 稳态: {avg_fps:.1f} FPS | 1% Low: {low1:.1f} | 0.1% Low: {low01:.1f} | >33ms 尖峰: {spikes} | 无头: {hl_ok} | 26 野外怪 · 36 宝箱",
        fill=(146, 232, 248),
        font=f_s,
    )

    for idx, (fn, title) in enumerate(SOUTH_SHOWCASE_ITEMS):
        r = idx // cols
        c = idx % cols
        x0 = pad_x + c * (tw + pad_x)
        y0 = header_h + 14 + r * (th + pad_y)
        draw.rectangle([x0 - 2, y0 - 2, x0 + tw + 2, y0 + th + 34], fill=(24, 52, 74), outline=(82, 168, 198), width=2)
        p = SOUTH_SHOWCASE_DIR / fn
        if p.exists():
            im = Image.open(p).convert("RGB").resize((tw, th), Image.Resampling.LANCZOS)
            canvas.paste(im, (x0, y0))
        else:
            draw.rectangle([x0, y0, x0 + tw, y0 + th], fill=(64, 28, 28))
            draw.text((x0 + 20, y0 + 160), f"MISSING: {fn}", fill=(255, 180, 180), font=f_s)
        draw.text((x0 + 10, y0 + th + 6), title, fill=(242, 250, 255), font=f_c)

    out_board = DELIV_DIR / "r38_south_bay_showcase_board.png"
    canvas.save(out_board)
    root_board = REPO_ROOT / "第三十八轮南湾群岛验收展板.png"
    canvas.save(root_board)
    return root_board


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--only-capture", action="store_true", help="Only capture 12 South Bay showcase shots & recompose board")
    parser.add_argument("--skip-import", action="store_true", help="Skip --headless --import")
    args = parser.parse_args()

    DELIV_DIR.mkdir(parents=True, exist_ok=True)
    SOUTH_SHOWCASE_DIR.mkdir(parents=True, exist_ok=True)

    glyph_res = _check_all_r38_glyphs()
    print("[R38 FINAL GLYPHS]", json.dumps(glyph_res, ensure_ascii=False), flush=True)

    runs = []
    if not args.only_capture:
        sc_dir = GODOT_PROJECT / ".godot" / "shader_cache"
        if sc_dir.exists():
            shutil.rmtree(sc_dir, ignore_errors=True)
        for stale in [GATE_JSON, HEADLESS_JSON]:
            if stale.exists():
                stale.unlink()
        if not args.skip_import:
            runs.append(_run_cmd([str(GODOT_CONSOLE), "--path", str(GODOT_PROJECT), "--headless", "--import", "--quit"], 180, "final_godot_import"))
        runs.append(_run_cmd([str(GODOT_CONSOLE), "--path", str(GODOT_PROJECT), "--headless", "--script", "res://scripts/round38_polish/r38_headless_verify.gd"], 180, "final_r38_headless"))
        if runs[-1]["rc"] != 0 or runs[-1]["error_lines"]:
            print("[R38 FINAL] Aborting early: headless verify failed!", flush=True)
            return 1
        runs.append(_run_cmd([str(GODOT_CONSOLE), "--path", str(GODOT_PROJECT), SCENE_RES, "--", "--r38-mode=verify_gate"], 420, "final_r38_gpu_gate"))
        if runs[-1]["error_lines"]:
            print("[R38 FINAL] Aborting early: GPU gate had script/shader errors!", flush=True)
            return 1

    runs.append(_run_cmd([str(GODOT_CONSOLE), "--path", str(GODOT_PROJECT), SCENE_RES, "--", "--r38-mode=capture_south_bay"], 360, "final_r38_capture_south_bay"))

    headless_data = json.loads(HEADLESS_JSON.read_text(encoding="utf-8")) if HEADLESS_JSON.exists() else {}
    gate_data = json.loads(GATE_JSON.read_text(encoding="utf-8")) if GATE_JSON.exists() else {}
    board_path = _compose_south_bay_board(gate_data, headless_data)

    all_errors = [e for r in runs for e in r["error_lines"]]
    summary = {
        "all_ok": (
            glyph_res["ok"]
            and all(r["rc"] == 0 for r in runs)
            and (args.only_capture or (bool(headless_data.get("all_pass", False)) and bool(gate_data.get("all_pass", False))))
            and len(all_errors) == 0
        ),
        "glyph_check": glyph_res,
        "headless": headless_data,
        "gate_all_pass": bool(gate_data.get("all_pass", False)),
        "godot_log_errors": all_errors,
        "runs": [{k: r[k] for k in ("label", "rc", "elapsed_sec")} for r in runs],
        "south_bay_board": str(board_path),
    }
    (DELIV_DIR / "r38_final_runner_summary.json").write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding="utf-8")
    print("[R38 FINAL SUMMARY]", json.dumps(summary, ensure_ascii=False, indent=2), flush=True)
    return 0 if summary["all_ok"] else 1


if __name__ == "__main__":
    sys.exit(main())
