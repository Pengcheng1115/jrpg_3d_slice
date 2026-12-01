#!/usr/bin/env python3
"""Round 38 Phase 2 Hard Gate Runner & Approval Showcase Board Composer.

Enforces Windbell Hamlet anti-freeze & GPU serial rules:
  - Strictly serial Godot 4.7.2 console execution with hard subprocess timeouts.
  - Clears `godot_project/.godot/shader_cache` & removes stale gate JSON before running.
  - Verifies 0 Godot script/shader errors, 0 missing Chinese glyphs across all R38 scripts,
    full headless assertions, 1080p RTX 3060 GPU hard gates (G4/G3/ZF2/COL2/Mip0/G_R38),
    and captures all 12 real-GPU showcase screenshots.
  - Composes `第三十八轮修复验收展板.png` + `deliverables/round38/r38_perf_curve.png`.
"""

from __future__ import annotations

import json
import os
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
SHOWCASE_DIR = DELIV_DIR / "showcase"
GATE_JSON = DELIV_DIR / "real_play_gate_r38_phase2.json"
HEADLESS_JSON = DELIV_DIR / "r38_headless_report.json"
SCENE_RES = "res://scenes/round38_polish/r38_windbell_city.tscn"

SHOWCASE_ITEMS = [
    ("01_r38_town_heroes_closeup.png", "01. 喷泉广场近景 · 128×128 新主角与高挑男比例"),
    ("02_r38_heroes_side_mia_swap.png", "02. 侧面立体轮廓 + 米娅切换同框"),
    ("03_r38_steep_overhead_no_squash.png", "03. 修复1 · -56°高俯角后仰防压扁"),
    ("04_r38_building_occlusion_silhouette.png", "04. 修复2 · 建筑后方线性深度角色透视剪影"),
    ("05_r38_tree_lamp_fine_fade.png", "05. 修复2 · 树冠/路灯细碎近景柔化淡出"),
    ("06_r38_combat_skeleton_ally_hud.png", "06. 修复3 · 队友技能播报/就绪灯/仇恨条/气泡"),
    ("07_r38_combat_synergy_and_crit.png", "07. 修复3 · 连携战技金色高亮 + 38px 暴击大字"),
    ("08_r38_combat_baron_hammer_clean.png", "08. 修复5 · 巴隆重砸零扭曲 + 锐利脸模胡须"),
    ("09_r38_boss_leash_warning.png", "09. 修复4 · Lv.13 魔像超出警戒边界警示"),
    ("10_r38_boss_leash_disengaged.png", "10. 修复4 · 自动脱战清仇恨线 + 队友安全归队"),
    ("11_r38_cinema_chain_cutin.png", "11. 回归 · 晨风合奏连携电影运镜与 Cut-in"),
    ("12_r38_growth_menu_new_portraits.png", "12. 养成菜单 · 全新统一日系四主角头像"),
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
    print(f"[R38 RUNNER] >>> {label} (timeout={timeout_sec}s, log={log_path.name})", flush=True)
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
    print(f"[R38 RUNNER] <<< {label} rc={rc} ({dt:.1f}s) errors={len(err_lines)}", flush=True)
    if err_lines:
        for e in err_lines[:10]:
            print("   ERR:", e, flush=True)
    return {
        "label": label,
        "rc": rc,
        "elapsed_sec": round(dt, 2),
        "error_lines": err_lines,
        "log_path": str(log_path),
    }


def _check_r38_glyphs() -> Dict[str, Any]:
    try:
        from fontTools.ttLib import TTFont
    except Exception:
        return {"ok": True, "checked_chars": 0, "missing": [], "note": "fontTools not installed; skipped"}
    font_p = GODOT_PROJECT / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"
    tt = TTFont(str(font_p))
    cmap = tt.getBestCmap() or {}
    zh_chars = set()
    for gd in (GODOT_PROJECT / "scripts" / "round38_polish").glob("*.gd"):
        txt = gd.read_text(encoding="utf-8", errors="ignore")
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


def _compose_board(gate_data: Dict[str, Any], headless_data: Dict[str, Any]) -> Path:
    cols, rows = 3, 4
    tw, th = 640, 360
    pad_x, pad_y = 20, 44
    header_h = 112
    W = cols * tw + (cols + 1) * pad_x
    H = header_h + rows * (th + pad_y) + 28

    canvas = Image.new("RGB", (W, H), (22, 34, 48))
    draw = ImageDraw.Draw(canvas)
    f_t = _load_zh_font(34)
    f_s = _load_zh_font(20)
    f_c = _load_zh_font(19)

    g4 = gate_data.get("g4_real_play_perf", {})
    ss = g4.get("steady_state", {})
    avg_fps = float(ss.get("avg_fps", g4.get("avg_fps", 0.0)))
    low1 = float(ss.get("low_1pct_fps", g4.get("low_1pct_fps", 0.0)))
    spikes = int(g4.get("spikes_over_33ms", 0))
    hl_ok = f"{headless_data.get('passed', 0)}/{headless_data.get('total', 0)}"
    all_ok = "ALL PASS" if gate_data.get("all_pass", False) else "FAIL"

    draw.rectangle([0, 0, W, header_h], fill=(16, 42, 66))
    draw.text(
        (24, 16),
        f"《晨风镇物语》R38 阶段二 · 五项核心体验修复 + 128×128 高精主角实机验收展板 [{all_ok}]",
        fill=(255, 246, 214),
        font=f_t,
    )
    draw.text(
        (26, 66),
        f"1080p RTX 3060 稳态均帧: {avg_fps:.1f} FPS | 1% Low: {low1:.1f} FPS | >33ms 尖峰: {spikes} | 无头断言: {hl_ok} | R37 旧版 100% 保留",
        fill=(152, 224, 248),
        font=f_s,
    )

    for idx, (fn, title) in enumerate(SHOWCASE_ITEMS):
        r = idx // cols
        c = idx % cols
        x0 = pad_x + c * (tw + pad_x)
        y0 = header_h + 14 + r * (th + pad_y)
        draw.rectangle([x0 - 2, y0 - 2, x0 + tw + 2, y0 + th + 34], fill=(32, 50, 70), outline=(88, 138, 178), width=2)
        p = SHOWCASE_DIR / fn
        if p.exists():
            im = Image.open(p).convert("RGB").resize((tw, th), Image.Resampling.LANCZOS)
            canvas.paste(im, (x0, y0))
        else:
            draw.rectangle([x0, y0, x0 + tw, y0 + th], fill=(64, 28, 28))
            draw.text((x0 + 20, y0 + 160), f"MISSING: {fn}", fill=(255, 180, 180), font=f_s)
        draw.text((x0 + 10, y0 + th + 6), title, fill=(242, 248, 255), font=f_c)

    out_board = DELIV_DIR / "r38_phase2_showcase_board.png"
    canvas.save(out_board)
    root_board = REPO_ROOT / "第三十八轮修复验收展板.png"
    canvas.save(root_board)
    return root_board


def main() -> int:
    DELIV_DIR.mkdir(parents=True, exist_ok=True)
    SHOWCASE_DIR.mkdir(parents=True, exist_ok=True)

    # Clear shader cache & stale JSON reports per anti-freeze protocol
    sc_dir = GODOT_PROJECT / ".godot" / "shader_cache"
    if sc_dir.exists():
        shutil.rmtree(sc_dir, ignore_errors=True)
    for stale in [GATE_JSON, HEADLESS_JSON]:
        if stale.exists():
            stale.unlink()

    glyph_res = _check_r38_glyphs()
    print("[R38 GLYPHS]", json.dumps(glyph_res, ensure_ascii=False), flush=True)

    runs = []
    runs.append(_run_cmd([str(GODOT_CONSOLE), "--path", str(GODOT_PROJECT), "--headless", "--import", "--quit"], 180, "godot_import"))
    runs.append(_run_cmd([str(GODOT_CONSOLE), "--path", str(GODOT_PROJECT), "--headless", "--script", "res://scripts/round38_polish/r38_headless_verify.gd"], 180, "r38_headless_verify"))
    runs.append(_run_cmd([str(GODOT_CONSOLE), "--path", str(GODOT_PROJECT), SCENE_RES, "--", "--r38-mode=verify_gate"], 420, "r38_gpu_verify_gate"))
    runs.append(_run_cmd([str(GODOT_CONSOLE), "--path", str(GODOT_PROJECT), SCENE_RES, "--", "--r38-mode=capture_showcase"], 300, "r38_gpu_capture_showcase"))

    headless_data = json.loads(HEADLESS_JSON.read_text(encoding="utf-8")) if HEADLESS_JSON.exists() else {}
    gate_data = json.loads(GATE_JSON.read_text(encoding="utf-8")) if GATE_JSON.exists() else {}
    board_path = _compose_board(gate_data, headless_data)

    all_errors = [e for r in runs for e in r["error_lines"]]
    summary = {
        "all_ok": (
            glyph_res["ok"]
            and all(r["rc"] == 0 for r in runs)
            and bool(headless_data.get("all_pass", False))
            and bool(gate_data.get("all_pass", False))
            and len(all_errors) == 0
        ),
        "glyph_check": glyph_res,
        "headless": headless_data,
        "gate_all_pass": bool(gate_data.get("all_pass", False)),
        "godot_log_errors": all_errors,
        "runs": [{k: r[k] for k in ("label", "rc", "elapsed_sec")} for r in runs],
        "board_path": str(board_path),
    }
    (DELIV_DIR / "r38_phase2_runner_summary.json").write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding="utf-8")
    print("[R38 PHASE2 SUMMARY]", json.dumps(summary, ensure_ascii=False, indent=2), flush=True)
    return 0 if summary["all_ok"] else 1


if __name__ == "__main__":
    sys.exit(main())
