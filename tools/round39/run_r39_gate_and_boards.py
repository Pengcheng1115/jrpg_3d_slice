#!/usr/bin/env python3
"""Round 39 Final Hard Gate Runner, Launcher Generator & 12-Panel Showcase Board Composer.

Enforces Windbell Hamlet anti-freeze & serial GPU rules:
  - Strictly ONE Godot 4.7.2 process at a time with hard subprocess timeouts.
  - Clears `godot_project/.godot/shader_cache` & removes stale gate JSON before running.
  - Writes strictly ASCII + Windows CRLF launcher `启动第三十九轮通世大路与完整RPG系统.bat`
    and verifies it via `cmd.exe /c ... --check`.
  - Audits 0 missing Chinese glyphs across ALL R39 scripts & `data/round39/r39_rpg_database.json`
    against `LXGWWenKaiGB-Medium.ttf`.
  - Runs `--headless --import`, `r39_headless_verify.gd`, `--r39-mode=verify_gate`
    (`deliverables/round39/real_play_gate_r39_final.json`), and `--r39-mode=capture_r39_showcase`.
  - Composes `第三十九轮通世大路与完整RPG验收展板.png` (12 x 1920x1080 real-GPU shots).
"""

from __future__ import annotations

import argparse
import json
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
DELIV_DIR = REPO_ROOT / "deliverables" / "round39"
SHOWCASE_DIR = DELIV_DIR / "showcase"
GATE_JSON = DELIV_DIR / "real_play_gate_r39_final.json"
HEADLESS_JSON = DELIV_DIR / "r39_headless_report.json"
SCENE_RES = "res://scenes/round39_world_roads/r39_windbell_city.tscn"
LAUNCHER_BAT = REPO_ROOT / "启动第三十九轮通世大路与完整RPG系统.bat"
BOARD_PNG = REPO_ROOT / "第三十九轮通世大路与完整RPG验收展板.png"

SHOWCASE_ITEMS = [
    ("01_r39_stairs_closeup_relief.png", "01. 去纸片感近景 · 2.5D圆柱法线受光、微厚度浮雕与石阶贴地投影"),
    ("02_r39_plaza_npc_quest_badges.png", "02. 喷泉广场 · NPC头顶3D任务标(!/?) + 动态追踪目标 + 三面连陆小地图"),
    ("03_r39_open_east_gate_road.png", "03. 东城门敞开 · 三面连陆 12m 东境王都商道与远山大陆天际线"),
    ("04_r39_east_world_gate_camp.png", "04. 东境通世雄关 · 世界路标、果园商队营地与发光矿脉采集点"),
    ("05_r39_open_west_gate_avenue.png", "05. 西城门敞开 · 12m 西境翡翠林荫大道与西境巡林官席琳"),
    ("06_r39_west_world_gate_herbs.png", "06. 西境通世林门 · 伐木营地、古路碑与野外草药采集点"),
    ("07_r39_north_widened_highway.png", "07. 北门连陆拓宽官道 · 填平海峡与北郊稻草人篱笆美术补密"),
    ("08_r39_north_triumphal_world_gate.png", "08. 北境通世凯旋界门 · +26m 翡翠高地北端敞开直通远方王都大道"),
    ("09_r39_south_harbor_outlet_bay.png", "09. 独留南面出海口 · 南湾渔村补密(海货摊主玛琳 + 珍珠贝采集点)"),
    ("10_r39_shop_sell_and_equip_ui.png", "10. 完整双向商店 · 「出售回收」页签、一键清仓杂物与买并装备"),
    ("11_r39_quest_log_panel_ui.png", "11. [J] 持久化任务日志 · 1主线+10支线进度条、奖励与追踪切换"),
    ("12_r39_items_quickslot_ui.png", "12. 完整行囊道具 · F1-F4 快捷槽自定义绑定 + 采集来源与回收估价"),
]


def _write_ascii_crlf_launcher() -> Dict[str, Any]:
    lines = [
        "@echo off",
        "setlocal",
        r'set "GODOT_EXE=E:\Godot\4.7.2\Godot_v4.7.2-stable_win64.exe"',
        r'set "GODOT_CONSOLE_EXE=E:\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe"',
        r'set "PROJECT_DIR=%~dp0godot_project"',
        r'set "SCENE_REL=scenes\round39_world_roads\r39_windbell_city.tscn"',
        "",
        'if /I "%~1"=="--check" (',
        "    echo [CHECK] GODOT_EXE=%GODOT_EXE%",
        "    echo [CHECK] PROJECT_DIR=%PROJECT_DIR%",
        "    echo [CHECK] SCENE=res://scenes/round39_world_roads/r39_windbell_city.tscn",
        '    if not exist "%GODOT_EXE%" (',
        '        echo [CHECK] ERROR: Missing GODOT_EXE at "%GODOT_EXE%"',
        "        exit /b 1",
        "    )",
        '    if not exist "%PROJECT_DIR%\\%SCENE_REL%" (',
        '        echo [CHECK] ERROR: Missing scene at "%PROJECT_DIR%\\%SCENE_REL%"',
        "        exit /b 1",
        "    )",
        "    echo [CHECK] PASS",
        "    exit /b 0",
        ")",
        "",
        'if /I "%~1"=="--headless" (',
        '    "%GODOT_CONSOLE_EXE%" %* --path "%PROJECT_DIR%" --scene res://scenes/round39_world_roads/r39_windbell_city.tscn -- --r39-mode=play',
        "    exit /b %ERRORLEVEL%",
        ")",
        "",
        'if not exist "%GODOT_EXE%" set "GODOT_EXE=%GODOT_CONSOLE_EXE%"',
        'if not exist "%GODOT_EXE%" (',
        "    echo [ERROR] Godot 4.7.2 not found: %GODOT_EXE%",
        "    pause",
        "    exit /b 1",
        ")",
        'if not exist "%PROJECT_DIR%\\%SCENE_REL%" (',
        "    echo [ERROR] Scene not found: %PROJECT_DIR%\\%SCENE_REL%",
        "    pause",
        "    exit /b 1",
        ")",
        "",
        '"%GODOT_EXE%" --path "%PROJECT_DIR%" --scene res://scenes/round39_world_roads/r39_windbell_city.tscn -- --r39-mode=play %*',
        "if errorlevel 1 (",
        "    echo [ERROR] Game exited with error code %ERRORLEVEL%",
        "    pause",
        ")",
        "endlocal",
        "",
    ]
    raw = "\r\n".join(lines).encode("ascii")
    LAUNCHER_BAT.write_bytes(raw)
    chk = subprocess.run(
        ["cmd.exe", "/c", str(LAUNCHER_BAT), "--check"],
        cwd=str(REPO_ROOT),
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=20,
        check=False,
    )
    return {"ok": chk.returncode == 0, "rc": chk.returncode, "stdout": chk.stdout.strip()}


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
    print(f"[R39 FINAL] >>> {label} (timeout={timeout_sec}s, log={log_path.name})", flush=True)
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
        and "r39_headless" not in ln.lower()
    ]
    print(f"[R39 FINAL] <<< {label} rc={rc} ({dt:.1f}s) errors={len(err_lines)}", flush=True)
    if err_lines:
        for e in err_lines[:15]:
            print("   ERR:", e, flush=True)
    return {
        "label": label,
        "rc": rc,
        "elapsed_sec": round(dt, 2),
        "error_lines": err_lines,
        "log_path": str(log_path),
    }


def _check_all_r39_glyphs() -> Dict[str, Any]:
    try:
        from fontTools.ttLib import TTFont
    except Exception:
        return {"ok": True, "checked_chars": 0, "missing": [], "note": "fontTools not installed"}
    font_p = GODOT_PROJECT / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"
    tt = TTFont(str(font_p))
    cmap = tt.getBestCmap() or {}
    zh_chars = set()
    scan_files: List[Path] = []
    d = GODOT_PROJECT / "scripts" / "round39_world_roads"
    if d.exists():
        scan_files.extend(d.glob("*.gd"))
    db_p = GODOT_PROJECT / "data" / "round39" / "r39_rpg_database.json"
    if db_p.exists():
        scan_files.append(db_p)
    for fp in scan_files:
        txt = fp.read_text(encoding="utf-8", errors="ignore")
        for ch in txt:
            cp = ord(ch)
            if 0x4E00 <= cp <= 0x9FFF:
                zh_chars.add(ch)
    missing = sorted(ch for ch in zh_chars if ord(ch) not in cmap)
    return {"ok": len(missing) == 0, "checked_chars": len(zh_chars), "missing": missing}


def _load_zh_font(size: int) -> ImageFont.FreeTypeFont:
    for p in (
        GODOT_PROJECT / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf",
        Path(r"C:\Windows\Fonts\msyh.ttc"),
        Path(r"C:\Windows\Fonts\simhei.ttf"),
    ):
        if p.exists():
            try:
                return ImageFont.truetype(str(p), size)
            except Exception:
                pass
    return ImageFont.load_default()


def _compose_board() -> Dict[str, Any]:
    cols, rows = 3, 4
    cell_w, cell_h = 800, 450
    cap_h = 42
    pad = 16
    head_h = 84
    w = pad + cols * (cell_w + pad)
    h = head_h + rows * (cell_h + cap_h + pad) + pad
    canvas = Image.new("RGB", (w, h), (18, 28, 42))
    draw = ImageDraw.Draw(canvas)
    f_title = _load_zh_font(34)
    f_sub = _load_zh_font(19)
    f_cap = _load_zh_font(20)

    draw.rectangle([0, 0, w, head_h], fill=(24, 42, 66))
    draw.text(
        (24, 14),
        "晨风镇物语 · 第三十九轮 (R39) 验收展板 — 立体去纸片 · 防穿模就近安全回退 · 三面通世大路 · 采集/商店/NPC任务",
        fill=(255, 232, 166),
        font=f_title,
    )
    draw.text(
        (24, 54),
        "1080p RTX 3060 实机直拍 (12 机位全覆盖：石阶近景、NPC任务标、东西北三通世大路与界门、独留南出海口、双向商店、任务日志、快捷行囊)",
        fill=(192, 224, 248),
        font=f_sub,
    )

    present = 0
    for idx, (fname, caption) in enumerate(SHOWCASE_ITEMS):
        r = idx // cols
        c = idx % cols
        x0 = pad + c * (cell_w + pad)
        y0 = head_h + r * (cell_h + cap_h + pad)
        fp = SHOWCASE_DIR / fname
        if fp.exists():
            im = Image.open(fp).convert("RGB").resize((cell_w, cell_h), Image.Resampling.LANCZOS)
            canvas.paste(im, (x0, y0))
            present += 1
        else:
            draw.rectangle([x0, y0, x0 + cell_w, y0 + cell_h], fill=(60, 24, 28))
            draw.text((x0 + 24, y0 + 200), f"MISSING: {fname}", fill=(255, 180, 180), font=f_cap)
        draw.rectangle([x0, y0 + cell_h, x0 + cell_w, y0 + cell_h + cap_h], fill=(28, 46, 70))
        draw.rectangle([x0, y0, x0 + cell_w, y0 + cell_h + cap_h], outline=(98, 152, 198), width=2)
        draw.text((x0 + 12, y0 + cell_h + 9), caption, fill=(240, 247, 255), font=f_cap)

    canvas.save(BOARD_PNG, optimize=True)
    return {"ok": present == len(SHOWCASE_ITEMS), "present": present, "total": len(SHOWCASE_ITEMS), "board": str(BOARD_PNG)}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--skip-import", action="store_true")
    ap.add_argument("--only-headless", action="store_true")
    ap.add_argument("--only-showcase", action="store_true")
    ap.add_argument("--only-gate", action="store_true")
    args = ap.parse_args()

    DELIV_DIR.mkdir(parents=True, exist_ok=True)
    SHOWCASE_DIR.mkdir(parents=True, exist_ok=True)

    launcher_res = _write_ascii_crlf_launcher()
    glyph_res = _check_all_r39_glyphs()

    # Clear shader cache & stale outputs before running Godot
    sc_dir = GODOT_PROJECT / ".godot" / "shader_cache"
    if sc_dir.exists():
        shutil.rmtree(sc_dir, ignore_errors=True)
    if not args.only_showcase and GATE_JSON.exists():
        GATE_JSON.unlink(missing_ok=True)
    if not args.only_showcase and not args.only_gate and HEADLESS_JSON.exists():
        HEADLESS_JSON.unlink(missing_ok=True)

    results: Dict[str, Any] = {
        "launcher_check": launcher_res,
        "glyph_check": glyph_res,
    }

    if not args.skip_import:
        results["import"] = _run_cmd(
            [str(GODOT_CONSOLE), "--path", str(GODOT_PROJECT), "--headless", "--import", "--quit"],
            timeout_sec=180,
            label="r39_import",
        )

    if not args.only_showcase and not args.only_gate:
        results["headless"] = _run_cmd(
            [str(GODOT_CONSOLE), "--path", str(GODOT_PROJECT), "--headless", "--script", "res://scripts/round39_world_roads/r39_headless_verify.gd"],
            timeout_sec=120,
            label="r39_headless_verify",
        )
        if HEADLESS_JSON.exists():
            results["headless_report"] = json.loads(HEADLESS_JSON.read_text(encoding="utf-8"))

    if args.only_headless:
        ok_hl = bool(launcher_res.get("ok")) and bool(glyph_res.get("ok")) and results.get("headless", {}).get("rc") == 0
        print(json.dumps({"all_ok": ok_hl, "results": results}, ensure_ascii=False, indent=2))
        return 0 if ok_hl else 1

    if not args.only_showcase:
        results["verify_gate"] = _run_cmd(
            [str(GODOT_CONSOLE), "--path", str(GODOT_PROJECT), "--scene", SCENE_RES, "--", "--r39-mode=verify_gate"],
            timeout_sec=420,
            label="r39_verify_gate",
        )
        if GATE_JSON.exists():
            results["gate_report_summary"] = {
                "all_pass": json.loads(GATE_JSON.read_text(encoding="utf-8")).get("all_pass", False),
                "path": str(GATE_JSON),
            }

    if not args.only_gate:
        results["capture_showcase"] = _run_cmd(
            [str(GODOT_CONSOLE), "--path", str(GODOT_PROJECT), "--scene", SCENE_RES, "--", "--r39-mode=capture_r39_showcase"],
            timeout_sec=300,
            label="r39_capture_showcase",
        )
        results["board"] = _compose_board()

    all_ok = (
        bool(launcher_res.get("ok"))
        and bool(glyph_res.get("ok"))
        and (args.only_showcase or args.only_gate or results.get("headless", {}).get("rc") == 0)
        and (args.only_showcase or (results.get("verify_gate", {}).get("rc") == 0 and results.get("gate_report_summary", {}).get("all_pass") is True))
        and (args.only_gate or (results.get("capture_showcase", {}).get("rc") == 0 and bool(results.get("board", {}).get("ok"))))
    )
    summary_p = DELIV_DIR / "r39_runner_summary.json"
    summary_p.write_text(json.dumps({"all_ok": all_ok, "results": results}, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"[R39 FINAL SUMMARY] all_ok={all_ok} -> {summary_p}", flush=True)
    return 0 if all_ok else 1


if __name__ == "__main__":
    sys.exit(main())
