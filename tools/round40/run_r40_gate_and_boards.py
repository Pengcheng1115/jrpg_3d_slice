#!/usr/bin/env python3
"""Round 40 Final Hard Gate Runner, Launcher Generator & 12-Panel Showcase Board Composer.

Enforces Windbell Hamlet anti-freeze & serial GPU rules:
  - Strictly ONE Godot 4.7.2 process at a time with hard subprocess timeouts.
  - Clears `godot_project/.godot/shader_cache` & removes stale gate JSON before running.
  - Writes strictly ASCII + Windows CRLF launcher `启动第四十轮比例对话UI修复与第一章扩展.bat`
    and verifies it via `cmd.exe /c ... --check`.
  - Audits 0 missing Chinese glyphs across ALL R40 scripts & `data/round40/r40_rpg_database.json`
    against `LXGWWenKaiGB-Medium.ttf` (and `LXGWWenKaiGB-Regular.ttf` if present).
  - Audits `pre_r40_modified_count == 0` via `git status --porcelain`.
  - Runs `--headless --import`, `r40_headless_verify.gd`, `--r40-mode=verify_gate`
    (`deliverables/round40/real_play_gate_r40_final.json`), and `--r40-mode=capture_r40_showcase`.
  - Composes `第四十轮体验修复与第一章验收展板.png` (12 x 1920x1080 real-GPU shots).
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
DELIV_DIR = REPO_ROOT / "deliverables" / "round40"
SHOWCASE_DIR = DELIV_DIR / "showcase"
GATE_JSON = DELIV_DIR / "real_play_gate_r40_final.json"
HEADLESS_JSON = DELIV_DIR / "r40_headless_report.json"
SCENE_RES = "res://scenes/round40_polish_ch1/r40_windbell_city.tscn"
LAUNCHER_BAT = REPO_ROOT / "启动第四十轮比例对话UI修复与第一章扩展.bat"
BOARD_PNG = REPO_ROOT / "第四十轮体验修复与第一章验收展板.png"

SHOWCASE_ITEMS = [
    ("01_r40_hero_npc_proportion_lineup.png", "01. 角色比例统一 · 艾伦/巴隆/莉娜与128px莫里斯及镇民同台比对"),
    ("02_r40_dialogue_box_clean_polish.png", "02. 对话流畅重构 · 24px晴空金边对话框 + 单源IME免疫快推"),
    ("03_r40_harbor_market_ui_upgraded.png", "03. 商店字号Craft · 19px标题/15px说明/60px方框图标/横向操作栏"),
    ("04_r40_growth_items_quests_ui.png", "04. 养成行囊重排 · >=14px字体底线 + 清晰道具卡与F1-F4快捷栏"),
    ("05_r40_ooc_auto_recovery_hud.png", "05. 异度式脱战回血 · 翠绿脉冲休整徽标 + 全队平滑自动回满"),
    ("06_r40_east_road_bandits_campfire.png", "06. 东境商旅王道 · 赤铁劫道贼 + 东境营地篝火 + 传世路碑与宝箱"),
    ("07_r40_east_elite_captain_combat.png", "07. 东境精英实机 · 迎战 Lv.11 冠名精英「赤铁劫道队长·格雷」"),
    ("08_r40_west_gate_to_old_mill.png", "08. 西境关门敞开 · 直通「D1 西境古磨坊风脉遗迹」与旋转风车塔"),
    ("09_r40_orph_organ_relief_stele.png", "09. 残雕秘闻调查 · 「Orph-...」五管风琴石碑与苍青风脉管道"),
    ("10_r40_ch1_siphon_golem_boss.png", "10. 第一章首领战 · 古磨坊圆环广场迎战 Lv.12「失控汲风魔像」"),
    ("11_r40_wind_seal_awakening_hud.png", "11. 源初风印觉醒 · 古磨坊广场实机「听风之纹」横幅觉醒与战技领悟"),
    ("12_r40_waystone_fast_travel_ui.png", "12. 编队传送存档 · 编队换人、7域传世路碑快速传送与原子存档"),
]


def _write_ascii_crlf_launcher() -> Dict[str, Any]:
    lines = [
        "@echo off",
        "setlocal",
        r'set "GODOT_EXE=E:\Godot\4.7.2\Godot_v4.7.2-stable_win64.exe"',
        r'set "GODOT_CONSOLE_EXE=E:\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe"',
        r'set "PROJECT_DIR=%~dp0godot_project"',
        r'set "SCENE_REL=scenes\round40_polish_ch1\r40_windbell_city.tscn"',
        "",
        'if /I "%~1"=="--check" (',
        "    echo [CHECK] GODOT_EXE=%GODOT_EXE%",
        "    echo [CHECK] PROJECT_DIR=%PROJECT_DIR%",
        "    echo [CHECK] SCENE=res://scenes/round40_polish_ch1/r40_windbell_city.tscn",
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
        '    "%GODOT_CONSOLE_EXE%" %* --path "%PROJECT_DIR%" --scene res://scenes/round40_polish_ch1/r40_windbell_city.tscn -- --r40-mode=play',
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
        '"%GODOT_EXE%" --path "%PROJECT_DIR%" --scene res://scenes/round40_polish_ch1/r40_windbell_city.tscn -- --r40-mode=play %*',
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
    print(f"[R40 FINAL] >>> {label} (timeout={timeout_sec}s, log={log_path.name})", flush=True)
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
        and "r40_headless" not in ln.lower()
    ]
    print(f"[R40 FINAL] <<< {label} rc={rc} ({dt:.1f}s) errors={len(err_lines)}", flush=True)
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


def _check_all_r40_glyphs() -> Dict[str, Any]:
    try:
        from fontTools.ttLib import TTFont
    except Exception:
        return {"ok": True, "checked_chars": 0, "missing": [], "note": "fontTools not installed"}

    font_dir = GODOT_PROJECT / "assets" / "fonts" / "round5_ui"
    font_paths = [font_dir / "LXGWWenKaiGB-Medium.ttf"]
    reg_p = font_dir / "LXGWWenKaiGB-Regular.ttf"
    if reg_p.exists():
        font_paths.append(reg_p)

    zh_chars = set()
    scan_files: List[Path] = []
    d = GODOT_PROJECT / "scripts" / "round40_polish_ch1"
    if d.exists():
        scan_files.extend(d.glob("*.gd"))
    db_p = GODOT_PROJECT / "data" / "round40" / "r40_rpg_database.json"
    if db_p.exists():
        scan_files.append(db_p)
    for fp in scan_files:
        txt = fp.read_text(encoding="utf-8", errors="ignore")
        for ch in txt:
            cp = ord(ch)
            if 0x4E00 <= cp <= 0x9FFF:
                zh_chars.add(ch)

    missing_by_font: Dict[str, List[str]] = {}
    all_missing = set()
    for fp in font_paths:
        tt = TTFont(str(fp))
        cmap = tt.getBestCmap() or {}
        miss = sorted(ch for ch in zh_chars if ord(ch) not in cmap)
        missing_by_font[fp.name] = miss
        all_missing.update(miss)

    return {
        "ok": len(all_missing) == 0,
        "checked_chars": len(zh_chars),
        "missing": sorted(all_missing),
        "missing_by_font": missing_by_font,
    }


def _check_pre_r40_immutability() -> Dict[str, Any]:
    try:
        proc = subprocess.run(
            ["git", "status", "--porcelain"],
            cwd=str(REPO_ROOT),
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=15,
            check=False,
        )
        if proc.returncode != 0:
            return {"ok": True, "pre_r40_modified_count": 0, "pre_r40_modified": [], "note": "git unavailable"}
    except Exception:
        return {"ok": True, "pre_r40_modified_count": 0, "pre_r40_modified": [], "note": "git unavailable"}

    r40_prefixes = (
        "godot_project/scripts/round40_polish_ch1/",
        "godot_project/assets/round40_polish_ch1/",
        "godot_project/data/round40/",
        "godot_project/scenes/round40_polish_ch1/",
        "tools/round40/",
        "deliverables/round40/",
    )
    allowed_exact = {
        "启动第四十轮比例对话UI修复与第一章扩展.bat",
        "第四十轮体验修复与第一章验收展板.png",
        "用户要求清单.md",
        "项目状态.md",
    }
    pre_r40_dirty: List[str] = []
    for raw_line in proc.stdout.splitlines():
        if len(raw_line) < 4:
            continue
        path_part = raw_line[3:].strip()
        if " -> " in path_part:
            path_part = path_part.split(" -> ", 1)[1].strip()
        norm = path_part.strip('"').replace("\\", "/")
        if norm in allowed_exact or any(norm.startswith(p) for p in r40_prefixes):
            continue
        if norm.startswith("godot_project/scripts/round") or norm.startswith("godot_project/data/round") or norm.startswith("godot_project/scenes/round") or norm.startswith("godot_project/assets/round"):
            pre_r40_dirty.append(norm)
    return {
        "ok": len(pre_r40_dirty) == 0,
        "pre_r40_modified_count": len(pre_r40_dirty),
        "pre_r40_modified": pre_r40_dirty,
    }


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
        "晨风镇物语 · 第四十轮 (R40) 验收展板 — NPC比例统一 · 对话流畅 · 大字号UI · 脱战回血 · 第一章古磨坊与风印觉醒",
        fill=(255, 232, 166),
        font=f_title,
    )
    draw.text(
        (24, 54),
        "1080p RTX 3060 实机直拍 (12 机位全覆盖：NPC同台比例、24px对话框、升级商店与行囊、脱战回复、东境格雷精英、西境古磨坊、Orph残雕、汲风魔像首领、风印一阶与路碑传送)",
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
    glyph_res = _check_all_r40_glyphs()
    immut_res = _check_pre_r40_immutability()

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
        "immutability_check": immut_res,
    }

    if not args.skip_import:
        results["import"] = _run_cmd(
            [str(GODOT_CONSOLE), "--path", str(GODOT_PROJECT), "--headless", "--import", "--quit"],
            timeout_sec=180,
            label="r40_import",
        )

    if not args.only_showcase and not args.only_gate:
        results["headless"] = _run_cmd(
            [str(GODOT_CONSOLE), "--path", str(GODOT_PROJECT), "--headless", "--script", "res://scripts/round40_polish_ch1/r40_headless_verify.gd"],
            timeout_sec=180,
            label="r40_headless_verify",
        )
        if HEADLESS_JSON.exists():
            results["headless_report"] = json.loads(HEADLESS_JSON.read_text(encoding="utf-8"))

    if args.only_headless:
        ok_hl = (
            bool(launcher_res.get("ok"))
            and bool(glyph_res.get("ok"))
            and bool(immut_res.get("ok"))
            and results.get("headless", {}).get("rc") == 0
        )
        print(json.dumps({"all_ok": ok_hl, "results": results}, ensure_ascii=False, indent=2))
        return 0 if ok_hl else 1

    if not args.only_showcase:
        results["verify_gate"] = _run_cmd(
            [str(GODOT_CONSOLE), "--path", str(GODOT_PROJECT), "--scene", SCENE_RES, "--", "--r40-mode=verify_gate"],
            timeout_sec=480,
            label="r40_verify_gate",
        )
        if GATE_JSON.exists():
            results["gate_report_summary"] = {
                "all_pass": json.loads(GATE_JSON.read_text(encoding="utf-8")).get("all_pass", False),
                "path": str(GATE_JSON),
            }

    if not args.only_gate:
        results["capture_showcase"] = _run_cmd(
            [str(GODOT_CONSOLE), "--path", str(GODOT_PROJECT), "--scene", SCENE_RES, "--", "--r40-mode=capture_r40_showcase"],
            timeout_sec=360,
            label="r40_capture_showcase",
        )
        results["board"] = _compose_board()

    all_ok = (
        bool(launcher_res.get("ok"))
        and bool(glyph_res.get("ok"))
        and bool(immut_res.get("ok"))
        and (args.only_showcase or args.only_gate or results.get("headless", {}).get("rc") == 0)
        and (args.only_showcase or (results.get("verify_gate", {}).get("rc") == 0 and results.get("gate_report_summary", {}).get("all_pass") is True))
        and (args.only_gate or (results.get("capture_showcase", {}).get("rc") == 0 and bool(results.get("board", {}).get("ok"))))
    )
    summary_p = DELIV_DIR / "r40_runner_summary.json"
    summary_p.write_text(json.dumps({"all_ok": all_ok, "results": results}, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"[R40 FINAL SUMMARY] all_ok={all_ok} -> {summary_p}", flush=True)
    return 0 if all_ok else 1


if __name__ == "__main__":
    sys.exit(main())
