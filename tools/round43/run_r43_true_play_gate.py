#!/usr/bin/env python3
"""Round 43 True-Play Verification Gate Runner (Multi-Project Safe).

Preserves every R42 gate and adds comprehensive Chapter 1 real-input E2E (`ch1_e2e`):
  - Multi-project Godot safety:
      * `_kill_stray_godot()` ONLY terminates Godot processes whose CommandLine contains `jrpg_3d_slice`.
      * `_wait_for_other_godot_gpu(max_wait_sec=240)` waits in 5s intervals before launching ANY
        Godot GPU job if another project is using Godot on this PC.
  - Serial Godot 4.7.2 execution with hard timeouts <= 360s.
  - Enforces `git diff --stat r40-baseline` & `--name-status r40-baseline` immutability
    (allows `round41|round42|round43`; blocks all pre-R41 `round25_*`..`round40_*` files).
  - Verifies locked 8 Morris/Mia original Chinese lines verbatim in `interaction_manager.gd`
    & `mid_interiors_builder.gd`.
  - Audits 0 missing glyphs across `godot_project/core/` AND `godot_project/data/`
    (including `godot_project/data/round43/act1_chapter1.json`) in `LXGWWenKaiGB-Medium.ttf`.
  - Outputs all R43 results under `deliverables/round43/` (default target `r41_windbell_city.tscn`).
  - Supports `--steps all|cams|e2e|ch1_e2e|ui_live|perf|wander|hudless_ui_bg|static` (comma-separated allowed).
"""

from __future__ import annotations

import argparse
import importlib.util
import json
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path
from typing import Any, Dict, Iterable, List, Set

import numpy as np
from fontTools.ttLib import TTFont
from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
TOOLS_R41 = REPO_ROOT / "tools" / "round41"
if str(TOOLS_R41) not in sys.path:
    sys.path.insert(0, str(TOOLS_R41))

from render_collision_heatmap import render_heatmap  # noqa: E402

GODOT_PROJECT = REPO_ROOT / "godot_project"
GODOT_CONSOLE = Path(r"E:\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe")
RUNNER_SCENE = "res://scenes/round43/r43_gate_runner.tscn"
RUNNER_SCRIPT = "res://core/r43_gate_runner.gd"
DEFAULT_TARGET_SCENE = "res://scenes/round41/r41_windbell_city.tscn"
FONT_MAIN_PATH = GODOT_PROJECT / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"

PRE_R41_ROUND_RE = re.compile(
    r"^godot_project/(scripts|scenes|data|assets)/(?:round(?!41(?:_|/|\b)|42(?:_|/|\b)|43(?:_|/|\b))[^/]+|voxel_r11|battle|dungeon|qa|visual)/"
)

EXPECTED_LOCKED_MORRIS_LINES = [
    "欢迎回到晨风镇，艾伦！最近北门外聚集了不少魔物，镇里的商队都暂时停下来了。",
    "你看广场周围——西南边是老酒馆，东北石阶高台上的镇长官邸与风车磨坊今天也在迎风运转呢。",
    "你的同伴莉娜和巴隆已经在北门外先一步侦察了，出发前可以去东南角的面包杂货铺找米娅问问补给。",
    "沿着中央喷泉往北直走穿过石城门就能迎战魔物，祝你们凯旋！",
]
EXPECTED_LOCKED_MORRIS_EXPRS = [1, 0, 2, 1]

EXPECTED_LOCKED_MIA_LINES = [
    "早安，艾伦！刚出炉的蜂蜜面包香气飘满整条街呢，你准备出北门巡逻吗？",
    "我往你的行囊里放好了 4 份治疗草药和 3 瓶魔力以太，战斗中按【道具】就能立刻使用哦。",
    "还有个小诀窍：战斗中全队共享一条【极限槽】，攻击和受伤都会攒满它，100% 时能发动金色合击必杀！",
    "巴隆会用重盾守住前排，莉娜的星辉愈疗能同时治疗全队，快去北门外和他们汇合吧！",
]
EXPECTED_LOCKED_MIA_EXPRS = [1, 0, 2, 3]

EXPECTED_CH1_SHOTS = [
    "ch1_01_levers.png",
    "ch1_02_kai_combat_ally.png",
    "ch1_03_stele_choice.png",
    "ch1_04_night_harbor_vera.png",
    "ch1_05_night_alley_lorne.png",
    "ch1_06_night_council.png",
    "ch1_07_night_campfire.png",
    "ch1_08_dawn_farewell.png",
    "ch1_09_night_ui_readability.png",
]

NIGHT_CH1_SHOTS = {
    "ch1_04_night_harbor_vera.png",
    "ch1_05_night_alley_lorne.png",
    "ch1_06_night_council.png",
    "ch1_07_night_campfire.png",
    "ch1_09_night_ui_readability.png",
}

STEP_ALIASES: Dict[str, List[str]] = {
    "all": ["cams", "e2e", "ch1_e2e", "perf", "wander"],
    "cams": ["cams"],
    "fixed_cams": ["cams"],
    "e2e": ["e2e"],
    "ch1_e2e": ["ch1_e2e"],
    "ui_live": ["ui_live"],
    "perf": ["perf"],
    "wander": ["wander"],
    "hudless_ui_bg": ["hudless_ui_bg"],
    "static": [],
}


def _query_godot_processes() -> List[Dict[str, Any]]:
    ps_cmd = (
        "Get-CimInstance Win32_Process -Filter \"Name like 'Godot%'\" | "
        "Select-Object ProcessId, Name, CommandLine | ConvertTo-Json -Compress"
    )
    proc = subprocess.run(
        ["powershell", "-NoProfile", "-Command", ps_cmd],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=15,
        check=False,
    )
    raw = proc.stdout.strip()
    if proc.returncode != 0 or not raw:
        return []
    try:
        parsed = json.loads(raw)
    except json.JSONDecodeError:
        return []
    if isinstance(parsed, dict):
        return [parsed]
    if isinstance(parsed, list):
        return [item for item in parsed if isinstance(item, dict)]
    return []


def _kill_stray_godot() -> None:
    """Terminate ONLY Godot processes whose CommandLine belongs to `jrpg_3d_slice`."""
    ps_cmd = (
        "Get-CimInstance Win32_Process -Filter \"Name like 'Godot%'\" | "
        "Where-Object { $_.CommandLine -and $_.CommandLine -like '*jrpg_3d_slice*' } | "
        "ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }"
    )
    subprocess.run(
        ["powershell", "-NoProfile", "-Command", ps_cmd],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        timeout=15,
        check=False,
    )


def _get_other_project_godot_processes(gpu_only: bool = True) -> List[Dict[str, Any]]:
    others: List[Dict[str, Any]] = []
    for p in _query_godot_processes():
        cmd = str(p.get("CommandLine") or "")
        low = cmd.lower()
        if "jrpg_3d_slice" in low:
            continue
        if gpu_only and "--headless" in low:
            continue
        others.append(p)
    return others


def _get_other_project_heavy_python_processes() -> List[Dict[str, Any]]:
    ps_cmd = (
        "Get-CimInstance Win32_Process -Filter \"Name like 'python%'\" | "
        "Select-Object ProcessId, Name, CommandLine | ConvertTo-Json -Compress"
    )
    proc = subprocess.run(
        ["powershell", "-NoProfile", "-Command", ps_cmd],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=15,
        check=False,
    )
    raw = proc.stdout.strip()
    if proc.returncode != 0 or not raw:
        return []
    try:
        parsed = json.loads(raw)
    except json.JSONDecodeError:
        return []
    items = [parsed] if isinstance(parsed, dict) else ([x for x in parsed if isinstance(x, dict)] if isinstance(parsed, list) else [])
    heavy: List[Dict[str, Any]] = []
    heavy_re = re.compile(r"(ff6_hd2d|wuxia|medieval|run_.*gate|build_.*|render_.*)", re.I)
    self_pids = {os.getpid(), os.getppid()}
    for p in items:
        try:
            pid = int(p.get("ProcessId", -1))
        except (TypeError, ValueError):
            pid = -1
        if pid in self_pids:
            continue
        cmd = str(p.get("CommandLine") or "")
        low = cmd.lower()
        if "jrpg_3d_slice" in low or "run_r43_true_play_gate" in low:
            continue
        if heavy_re.search(cmd):
            heavy.append(p)
    return heavy


def _get_host_cpu_load_pct() -> int:
    try:
        proc = subprocess.run(
            [
                "powershell",
                "-NoProfile",
                "-Command",
                "Get-CimInstance Win32_Processor | Measure-Object -Property LoadPercentage -Average | Select-Object -ExpandProperty Average",
            ],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=8,
            check=False,
        )
        raw = proc.stdout.strip()
        if proc.returncode == 0 and raw:
            return int(round(float(raw)))
    except Exception:
        pass
    return 0


def _wait_for_other_godot_gpu(
    max_wait_sec: int = 240,
    include_headless: bool = False,
    wait_heavy_python: bool = False,
    max_host_cpu_pct: Optional[int] = None,
) -> None:
    t0 = time.time()
    cpu_wait_t0: Optional[float] = None
    logged_wait = False
    gpu_only = not include_headless
    scope_lbl = "Godot (GPU/headless)/heavy-Python" if wait_heavy_python else ("Godot (GPU/headless)" if include_headless else "Godot GPU")
    cpu_wait_cap = min(90, max(30, max_wait_sec // 3)) if max_host_cpu_pct is not None else 0
    while True:
        others = _get_other_project_godot_processes(gpu_only=gpu_only)
        heavy_py = _get_other_project_heavy_python_processes() if wait_heavy_python else []
        elapsed = time.time() - t0
        if others or heavy_py:
            cpu_wait_t0 = None
            cpu_busy = False
            cpu_pct = 0
        elif max_host_cpu_pct is not None:
            if cpu_wait_t0 is None:
                cpu_wait_t0 = time.time()
            cpu_elapsed = time.time() - cpu_wait_t0
            cpu_pct = _get_host_cpu_load_pct() if cpu_elapsed < cpu_wait_cap else 0
            if cpu_pct <= max_host_cpu_pct and cpu_elapsed < cpu_wait_cap:
                time.sleep(1.5)
                cpu_pct2 = _get_host_cpu_load_pct()
                cpu_pct = max(cpu_pct, cpu_pct2)
                others = _get_other_project_godot_processes(gpu_only=gpu_only)
                heavy_py = _get_other_project_heavy_python_processes() if wait_heavy_python else []
                if others or heavy_py:
                    cpu_wait_t0 = None
                    cpu_busy = False
                else:
                    cpu_busy = cpu_pct > max_host_cpu_pct
            else:
                cpu_busy = (cpu_pct > max_host_cpu_pct and cpu_elapsed < cpu_wait_cap)
        else:
            cpu_pct = 0
            cpu_busy = False

        if not others and not heavy_py and not cpu_busy:
            if logged_wait:
                dt = round(time.time() - t0, 1)
                print(f"[R43 GATE] External {scope_lbl} finished after {dt}s; machine is clear.", flush=True)
            if not include_headless:
                headless_others = [
                    p for p in _get_other_project_godot_processes(gpu_only=False)
                    if "--headless" in str(p.get("CommandLine") or "").lower()
                ]
                if headless_others:
                    hdesc = "; ".join(f"pid={p.get('ProcessId')}" for p in headless_others)
                    print(f"[R43 GATE] Note: external --headless Godot running ({hdesc}); GPU is free.", flush=True)
            if max_host_cpu_pct is not None:
                print(f"[R43 GATE] Pre-perf host CPU load check: {cpu_pct}% (threshold <= {max_host_cpu_pct}%)", flush=True)
            return
        desc_parts = [
            f"godot:pid={p.get('ProcessId')} ({str(p.get('CommandLine') or '')[:85]})"
            for p in others
        ] + [
            f"python:pid={p.get('ProcessId')} ({str(p.get('CommandLine') or '')[:85]})"
            for p in heavy_py
        ]
        if cpu_busy:
            desc_parts.append(f"host_cpu={cpu_pct}%>{max_host_cpu_pct}%")
        desc = "; ".join(desc_parts)
        if elapsed >= max_wait_sec:
            raise RuntimeError(
                f"Timed out after {max_wait_sec}s waiting for external {scope_lbl} process(es): {desc}"
            )
        print(
            f"[R43 GATE] Busy with external {scope_lbl}: {desc} "
            f"— waiting 5s ({int(elapsed)}s/{max_wait_sec}s)...",
            flush=True,
        )
        logged_wait = True
        time.sleep(5.0)


def _check_git_immutability(out_dir: Path) -> Dict[str, Any]:
    try:
        stat_p = subprocess.run(
            ["git", "diff", "--stat", "r40-baseline"],
            cwd=str(REPO_ROOT),
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=20,
            check=False,
        )
        ns_p = subprocess.run(
            ["git", "diff", "--name-status", "r40-baseline"],
            cwd=str(REPO_ROOT),
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=20,
            check=False,
        )
    except Exception as exc:
        res = {"ok": False, "reason": f"git_exec_error: {exc}", "violating_files": []}
        (out_dir / "git_immutability.json").write_text(json.dumps(res, ensure_ascii=False, indent=2), encoding="utf-8")
        return res

    if stat_p.returncode != 0 or ns_p.returncode != 0:
        res = {
            "ok": False,
            "reason": "git_diff_failed",
            "stat_rc": stat_p.returncode,
            "ns_rc": ns_p.returncode,
            "stderr": (stat_p.stderr + "\n" + ns_p.stderr).strip(),
            "violating_files": [],
        }
        (out_dir / "git_immutability.json").write_text(json.dumps(res, ensure_ascii=False, indent=2), encoding="utf-8")
        return res

    violating: List[Dict[str, str]] = []
    changed_files: List[Dict[str, Any]] = []
    for raw in ns_p.stdout.splitlines():
        if not raw.strip():
            continue
        parts = raw.split("\t")
        status = parts[0].strip()
        paths = [p.replace("\\", "/") for p in parts[1:]]
        changed_files.append({"status": status, "paths": paths})
        for p in paths:
            if PRE_R41_ROUND_RE.match(p) or p == "data/dialogue/act1_chapter1.json":
                violating.append({"status": status, "path": p})

    res = {
        "ok": len(violating) == 0,
        "baseline_tag": "r40-baseline",
        "diff_stat": stat_p.stdout.strip(),
        "changed_files": changed_files,
        "violating_count": len(violating),
        "violating_files": violating,
    }
    (out_dir / "git_immutability.json").write_text(json.dumps(res, ensure_ascii=False, indent=2), encoding="utf-8")
    return res


def _extract_gd_string_array_const(src: str, const_name: str) -> List[str]:
    m = re.search(rf"const\s+{re.escape(const_name)}\s*:\s*Array\[String\]\s*=\s*\[(.*?)\]", src, re.S)
    if not m:
        return []
    return re.findall(r'"((?:[^"\\]|\\.)*)"', m.group(1))


def _extract_gd_int_array_const(src: str, const_name: str) -> List[int]:
    m = re.search(rf"const\s+{re.escape(const_name)}\s*:\s*Array\[int\]\s*=\s*\[(.*?)\]", src, re.S)
    if not m:
        return []
    return [int(x.strip()) for x in m.group(1).split(",") if x.strip()]


def _check_locked_morris_mia_lines(out_dir: Path) -> Dict[str, Any]:
    inter_p = GODOT_PROJECT / "core" / "interaction_manager.gd"
    mid_p = GODOT_PROJECT / "core" / "world" / "mid_interiors_builder.gd"
    inter_src = inter_p.read_text(encoding="utf-8")
    mid_src = mid_p.read_text(encoding="utf-8")

    morris_lines = _extract_gd_string_array_const(inter_src, "LOCKED_MORRIS_LINES")
    morris_exprs = _extract_gd_int_array_const(inter_src, "LOCKED_MORRIS_EXPRS")
    mia_lines = _extract_gd_string_array_const(inter_src, "LOCKED_MIA_LINES")
    mia_exprs = _extract_gd_int_array_const(inter_src, "LOCKED_MIA_EXPRS")
    mid_mia_lines = _extract_gd_string_array_const(mid_src, "LOCKED_MIA_LINES")

    ok = (
        morris_lines == EXPECTED_LOCKED_MORRIS_LINES
        and morris_exprs == EXPECTED_LOCKED_MORRIS_EXPRS
        and mia_lines == EXPECTED_LOCKED_MIA_LINES
        and mia_exprs == EXPECTED_LOCKED_MIA_EXPRS
        and mid_mia_lines == EXPECTED_LOCKED_MIA_LINES
    )
    res = {
        "ok": ok,
        "morris_lines_match": morris_lines == EXPECTED_LOCKED_MORRIS_LINES,
        "morris_exprs_match": morris_exprs == EXPECTED_LOCKED_MORRIS_EXPRS,
        "mia_lines_match": mia_lines == EXPECTED_LOCKED_MIA_LINES,
        "mia_exprs_match": mia_exprs == EXPECTED_LOCKED_MIA_EXPRS,
        "mid_interiors_mia_match": mid_mia_lines == EXPECTED_LOCKED_MIA_LINES,
    }
    (out_dir / "locked_lines_audit.json").write_text(json.dumps(res, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"[R43 LOCKED_LINES] ok={ok}", flush=True)
    return res


def _extract_gd_string_literals(src: str) -> List[str]:
    out: List[str] = []
    for ln in src.splitlines():
        i = 0
        n = len(ln)
        in_str = None
        esc = False
        buf: List[str] = []
        while i < n:
            ch = ln[i]
            if esc:
                if in_str:
                    buf.append(ch)
                esc = False
                i += 1
                continue
            if ch == "\\":
                esc = True
                i += 1
                continue
            if in_str:
                if ch == in_str:
                    out.append("".join(buf))
                    buf.clear()
                    in_str = None
                else:
                    buf.append(ch)
                i += 1
                continue
            if ch == "#":
                break
            if ch in ('"', "'"):
                in_str = ch
                buf.clear()
            i += 1
    return out


def _iter_json_strings(obj: Any) -> Iterable[str]:
    if isinstance(obj, str):
        yield obj
    elif isinstance(obj, list):
        for item in obj:
            yield from _iter_json_strings(item)
    elif isinstance(obj, dict):
        for val in obj.values():
            yield from _iter_json_strings(val)


def _check_glyph_coverage(out_dir: Path) -> Dict[str, Any]:
    if not FONT_MAIN_PATH.exists():
        res = {"ok": False, "reason": f"missing_font: {FONT_MAIN_PATH}", "missing_count": -1}
        (out_dir / "glyph_audit.json").write_text(json.dumps(res, ensure_ascii=False, indent=2), encoding="utf-8")
        return res

    tt = TTFont(str(FONT_MAIN_PATH))
    cmap = set((tt.getBestCmap() or {}).keys())

    core_chars: Set[str] = set()
    data_chars: Set[str] = set()
    missing_core: Dict[str, List[str]] = {}
    missing_data: Dict[str, List[str]] = {}

    core_files = sorted((GODOT_PROJECT / "core").rglob("*.gd"))
    for p in core_files:
        rel = p.relative_to(GODOT_PROJECT).as_posix()
        for lit in _extract_gd_string_literals(p.read_text(encoding="utf-8")):
            for ch in lit:
                cp = ord(ch)
                if cp < 128 or cp == 0x00A0:
                    continue
                core_chars.add(ch)
                if cp not in cmap:
                    missing_core.setdefault(ch, []).append(rel)

    data_files = sorted((GODOT_PROJECT / "data").rglob("*.json"))
    for p in data_files:
        rel = p.relative_to(GODOT_PROJECT).as_posix()
        loaded = json.loads(p.read_text(encoding="utf-8"))
        for s in _iter_json_strings(loaded):
            for ch in s:
                cp = ord(ch)
                if cp < 128 or cp == 0x00A0:
                    continue
                data_chars.add(ch)
                if cp not in cmap:
                    missing_data.setdefault(ch, []).append(rel)

    ch1_json = GODOT_PROJECT / "data" / "round43" / "act1_chapter1.json"
    all_missing = sorted(set(missing_core.keys()) | set(missing_data.keys()))
    res = {
        "ok": len(all_missing) == 0,
        "font": FONT_MAIN_PATH.relative_to(REPO_ROOT).as_posix(),
        "core_files_checked": len(core_files),
        "data_files_checked": len(data_files),
        "ch1_json_present": ch1_json.exists(),
        "core_unique_non_ascii": len(core_chars),
        "data_unique_non_ascii": len(data_chars),
        "total_unique_non_ascii": len(core_chars | data_chars),
        "missing_count": len(all_missing),
        "missing_core": {k: sorted(set(v)) for k, v in missing_core.items()},
        "missing_data": {k: sorted(set(v)) for k, v in missing_data.items()},
    }
    (out_dir / "glyph_audit.json").write_text(json.dumps(res, ensure_ascii=False, indent=2), encoding="utf-8")
    print(
        f"[R43 GLYPH] ok={res['ok']} core={len(core_files)} files/{len(core_chars)} chars "
        f"data={len(data_files)} files/{len(data_chars)} chars ch1_json={ch1_json.exists()} missing={len(all_missing)}",
        flush=True,
    )
    return res


def _check_r43_dialogue_lint(out_dir: Path) -> Dict[str, Any]:
    r43_json = GODOT_PROJECT / "data" / "round43" / "act1_chapter1.json"
    lint_mod_path = REPO_ROOT / "tools" / "dialogue" / "lint_dialogue.py"
    if not r43_json.exists() or not lint_mod_path.exists():
        res = {"ok": False, "reason": "missing_r43_json_or_linter", "blocking_errors_count": 1}
        (out_dir / "r43_dialogue_lint.json").write_text(json.dumps(res, ensure_ascii=False, indent=2), encoding="utf-8")
        return res

    spec = importlib.util.spec_from_file_location("r43_lint_dialogue", str(lint_mod_path))
    assert spec is not None and spec.loader is not None
    ld = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(ld)

    data = json.loads(r43_json.read_text(encoding="utf-8"))
    act_id = str(data.get("act_id", "act1_chapter1"))
    blocking_errors: List[Dict[str, Any]] = []
    seen_ids: Set[str] = set()
    stats: Dict[str, int] = {
        "scenes": 0,
        "nodes": 0,
        "lines": 0,
        "new_lines_max_len": 0,
        "new_lines_over_45": 0,
        "max_consecutive_same_speaker": 0,
        "term_violations": 0,
        "address_violations": 0,
        "catchphrase_violations": 0,
        "ui_skill_violations": 0,
        "chronology_violations": 0,
        "graph_violations": 0,
        "expr_violations": 0,
    }

    for sc in data.get("scenes", []):
        stats["scenes"] += 1
        sid = str(sc.get("scene_id", ""))
        nodes = sc.get("nodes", [])
        if not nodes:
            blocking_errors.append({"scene_id": sid, "rule": "empty_scene", "detail": "场景无节点"})
            stats["graph_violations"] += 1
            continue

        for field_name in ("scene_title", "location", "trigger"):
            for hit in ld.check_forbidden(str(sc.get(field_name, "")), f"{sid}.{field_name}"):
                blocking_errors.append(hit)
                stats["term_violations"] += 1

        scene_node_ids: Set[str] = set()
        for n in nodes:
            nid = str(n.get("id", ""))
            if not nid:
                blocking_errors.append({"scene_id": sid, "rule": "missing_id", "detail": "节点缺少 id"})
                stats["graph_violations"] += 1
                continue
            if nid in seen_ids:
                blocking_errors.append({"node_id": nid, "rule": "duplicate_id", "detail": "节点 id 重复"})
                stats["graph_violations"] += 1
            seen_ids.add(nid)
            scene_node_ids.add(nid)

        adjacency: Dict[str, List[str]] = {}
        for n in nodes:
            nid = str(n.get("id", ""))
            ntype = str(n.get("type", ""))
            targets: List[str] = []
            if ntype == "choice":
                choices = n.get("choices", [])
                if not choices:
                    blocking_errors.append({"node_id": nid, "rule": "empty_choices", "detail": "choice 节点缺少 choices"})
                    stats["graph_violations"] += 1
                for ch in choices:
                    t = str(ch.get("next_id", ""))
                    if t != "END_SCENE" and t not in scene_node_ids:
                        blocking_errors.append({"node_id": nid, "rule": "dangling_next_id", "detail": f"选项跳转不存在节点 {t}"})
                        stats["graph_violations"] += 1
                    elif t != "END_SCENE":
                        targets.append(t)
                    lbl = str(ch.get("label", ""))
                    for hit in ld.check_forbidden(lbl, f"{nid}.choice"):
                        blocking_errors.append(hit)
                        stats["term_violations"] += 1
                    for hit in ld.check_non_tutorial_ui_and_skills(sid, nid, "choice", lbl):
                        blocking_errors.append(hit)
                        stats["ui_skill_violations"] += 1
                    for hit in ld.check_chronology(act_id, sid, nid, "choice", lbl):
                        blocking_errors.append(hit)
                        stats["chronology_violations"] += 1
            else:
                t = str(n.get("next_id", ""))
                if t != "END_SCENE" and t not in scene_node_ids:
                    blocking_errors.append({"node_id": nid, "rule": "dangling_next_id", "detail": f"next_id 指向不存在节点 {t}"})
                    stats["graph_violations"] += 1
                elif t != "END_SCENE":
                    targets.append(t)
            adjacency[nid] = targets

        visited: Set[str] = set()
        stack = [str(nodes[0].get("id", ""))]
        while stack:
            cur = stack.pop()
            if cur in visited:
                continue
            visited.add(cur)
            stack.extend(adjacency.get(cur, []))
        unreachable = scene_node_ids - visited
        if unreachable:
            blocking_errors.append({"scene_id": sid, "rule": "unreachable_nodes", "detail": f"存在不可达死节点: {sorted(unreachable)}"})
            stats["graph_violations"] += len(unreachable)

        consec_speaker = None
        consec_count = 0
        prev_next_id = None
        scene_phrase_counts: Dict[Any, int] = {}

        for n in nodes:
            stats["nodes"] += 1
            nid = str(n.get("id", ""))
            ntype = str(n.get("type", ""))
            sp_id = str(n.get("speaker_id", ""))
            text = str(n.get("text", ""))
            expr_idx = n.get("expr_idx", -1)
            fb_idx = n.get("fallback_expr_idx", -1)
            is_legacy = bool(n.get("legacy_verbatim", False))

            if prev_next_id is not None and prev_next_id != nid:
                consec_speaker = None
                consec_count = 0

            if not isinstance(expr_idx, int) or not (0 <= expr_idx <= 7):
                blocking_errors.append({"node_id": nid, "rule": "invalid_expr", "detail": f"非法 expr_idx: {expr_idx}"})
                stats["expr_violations"] += 1
            elif not isinstance(fb_idx, int) or fb_idx not in ld.VALID_EXPR_FALLBACK.get(expr_idx, set()):
                blocking_errors.append({"node_id": nid, "rule": "invalid_fallback_expr", "detail": f"expr_idx={expr_idx} 回退槽 {fb_idx} 非法"})
                stats["expr_violations"] += 1

            for hit in ld.check_forbidden(text, nid):
                blocking_errors.append(hit)
                stats["term_violations"] += 1
            for hit in ld.check_non_tutorial_ui_and_skills(sid, nid, ntype, text):
                blocking_errors.append(hit)
                stats["ui_skill_violations"] += 1
            for hit in ld.check_chronology(act_id, sid, nid, ntype, text):
                blocking_errors.append(hit)
                stats["chronology_violations"] += 1

            if ntype == "line":
                stats["lines"] += 1
                if sp_id == consec_speaker:
                    consec_count += 1
                else:
                    consec_speaker = sp_id
                    consec_count = 1
                stats["max_consecutive_same_speaker"] = max(stats["max_consecutive_same_speaker"], consec_count)
                if consec_count > 3 and not is_legacy:
                    blocking_errors.append({"node_id": nid, "rule": "consecutive_monologue", "detail": f"{sp_id} 连续气泡 {consec_count} 句"})

                if sp_id in ld.CATCHPHRASE_CAPS:
                    for mode, term, max_allowed in ld.CATCHPHRASE_CAPS[sp_id]:
                        cnt = len(ld.KAI_QIE_RE.findall(text)) if mode == "qie" else text.count(term)
                        if cnt:
                            key = (sp_id, term, max_allowed)
                            scene_phrase_counts[key] = scene_phrase_counts.get(key, 0) + cnt

                if not is_legacy:
                    tlen = len(text)
                    stats["new_lines_max_len"] = max(stats["new_lines_max_len"], tlen)
                    if tlen > 45:
                        stats["new_lines_over_45"] += 1
                        blocking_errors.append({"node_id": nid, "rule": "line_too_long", "detail": f"新台词长度 {tlen} > 45: {text}"})
                    addr_errs = ld.check_address_consistency(sp_id, text, nid, act_id, sid)
                    if addr_errs:
                        blocking_errors.extend(addr_errs)
                        stats["address_violations"] += len(addr_errs)
                prev_next_id = n.get("next_id", "")
            else:
                consec_speaker = None
                consec_count = 0
                prev_next_id = None

        for (sp_id, term, max_allowed), total_cnt in scene_phrase_counts.items():
            if total_cnt > max_allowed:
                stats["catchphrase_violations"] += 1
                blocking_errors.append({"scene_id": sid, "rule": "catchphrase_over_limit", "detail": f"{sp_id}「{term}」{total_cnt} > {max_allowed}"})

    res = {
        "ok": len(blocking_errors) == 0,
        "file": r43_json.relative_to(REPO_ROOT).as_posix(),
        "blocking_errors_count": len(blocking_errors),
        "blocking_errors": blocking_errors[:30],
        "stats": stats,
    }
    (out_dir / "r43_dialogue_lint.json").write_text(json.dumps(res, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"[R43 DIALOGUE_LINT] ok={res['ok']} scenes={stats['scenes']} nodes={stats['nodes']} blocking={len(blocking_errors)}", flush=True)
    return res


def _check_prologue_glyphs(out_dir: Path) -> Dict[str, Any]:
    script_p = REPO_ROOT / "tools" / "verify_prologue_glyphs.py"
    if not script_p.exists():
        res = {"ok": False, "reason": "missing_verify_prologue_glyphs.py"}
        return res
    proc = subprocess.run(
        [sys.executable, str(script_p)],
        cwd=str(REPO_ROOT),
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=60,
        check=False,
    )
    parsed: Dict[str, Any] = {}
    try:
        parsed = json.loads(proc.stdout)
    except Exception:
        parsed = {"raw_stdout": proc.stdout[:500]}
    ok = (
        proc.returncode == 0
        and str(parsed.get("overall_status", "")) == "PASS"
        and int(parsed.get("missing_glyphs", -1)) == 0
    )
    res = {
        "ok": ok,
        "rc": proc.returncode,
        "overall_status": parsed.get("overall_status"),
        "missing_glyphs": parsed.get("missing_glyphs"),
        "total_unique_nonspace": (parsed.get("char_counts") or {}).get("total_unique_nonspace"),
    }
    print(f"[R43 PROLOGUE_GLYPHS] ok={ok} status={res['overall_status']} missing={res['missing_glyphs']}", flush=True)
    return res


def _run_godot(
    args: List[str],
    timeout_sec: int,
    label: str,
    log_dir: Path,
    max_gpu_wait: int = 240,
    wait_include_headless: bool = False,
    wait_heavy_python: bool = False,
    max_host_cpu_pct: Optional[int] = None,
) -> Dict[str, Any]:
    is_gpu_job = "--headless" not in args
    if is_gpu_job:
        _wait_for_other_godot_gpu(
            max_wait_sec=max_gpu_wait,
            include_headless=wait_include_headless,
            wait_heavy_python=wait_heavy_python,
            max_host_cpu_pct=max_host_cpu_pct,
        )
    _kill_stray_godot()
    log_dir.mkdir(parents=True, exist_ok=True)
    log_path = log_dir / f"log_{label}.txt"
    t0 = time.time()
    print(f"[R43 GATE] >>> {label} (gpu={is_gpu_job}, timeout={timeout_sec}s)", flush=True)
    with log_path.open("w", encoding="utf-8", errors="replace") as lf:
        try:
            proc = subprocess.run(
                [str(GODOT_CONSOLE), "--path", str(GODOT_PROJECT)] + args,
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
    dt = round(time.time() - t0, 2)
    txt = log_path.read_text(encoding="utf-8", errors="replace") if log_path.exists() else ""
    errs = [
        ln.strip()
        for ln in txt.splitlines()
        if ("SCRIPT ERROR" in ln or "Parse Error" in ln or "SHADER ERROR" in ln)
    ]
    print(f"[R43 GATE] <<< {label} rc={rc} elapsed={dt}s script_errors={len(errs)}", flush=True)
    for e in errs[:10]:
        print("   ERR:", e, flush=True)
    return {"label": label, "rc": rc, "elapsed_sec": dt, "script_errors": errs, "log_path": str(log_path)}


def _clear_shader_cache() -> None:
    sc = GODOT_PROJECT / ".godot" / "shader_cache"
    if sc.exists():
        shutil.rmtree(sc, ignore_errors=True)


def _scene_mode_flags(target_scene: str) -> List[str]:
    if "r40_" in target_scene:
        return ["--r40-mode=play"]
    return ["--mode=play", "--r41-mode=play"]


def _verify_ch1_shots_luma(ch1_dir: Path) -> Dict[str, Any]:
    stats: Dict[str, Any] = {}
    all_ok = True
    for name in EXPECTED_CH1_SHOTS:
        p = ch1_dir / name
        if not p.exists():
            stats[name] = {"exists": False, "ok": False}
            all_ok = False
            continue
        arr = np.asarray(Image.open(p).convert("RGB"), dtype=np.float32) / 255.0
        luma = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]
        mean_l = float(np.mean(luma))
        dark_r = float(np.mean(luma < 0.04))
        is_night = name in NIGHT_CH1_SHOTS
        if is_night:
            shot_ok = (0.16 <= mean_l <= 0.34 and dark_r < 0.25)
        elif name == "ch1_08_dawn_farewell.png":
            shot_ok = (mean_l >= 0.18 and dark_r < 0.25)
        else:
            shot_ok = (mean_l >= 0.16 and dark_r < 0.30)
        if not shot_ok:
            all_ok = False
        stats[name] = {
            "exists": True,
            "is_night": is_night,
            "mean_luma": round(mean_l, 4),
            "dark_ratio": round(dark_r, 4),
            "ok": shot_ok,
        }
    return {"all_ok": all_ok, "shots": stats}


def _run_wander_task(
    target_scene: str,
    out_dir: Path,
    sim_minutes: float,
    time_scale: float,
    log_dir: Path,
    max_gpu_wait: int,
) -> Dict[str, Any]:
    bot_reports: List[Dict[str, Any]] = []
    mode_flags = _scene_mode_flags(target_scene)
    runs_meta: List[Dict[str, Any]] = []

    for bid in range(4):
        meta = _run_godot(
            [
                "--headless",
                "--scene", RUNNER_SCENE,
                "--",
                f"--target-scene={target_scene}",
                "--gate-task=wander",
                f"--out-dir={out_dir.as_posix()}",
                f"--bot-idx={bid}",
                f"--sim-minutes={sim_minutes}",
                f"--time-scale={time_scale}",
            ] + mode_flags,
            timeout_sec=360,
            label=f"wander_r43_bot{bid}",
            log_dir=log_dir,
            max_gpu_wait=max_gpu_wait,
        )
        runs_meta.append(meta)
        bp = out_dir / f"wander_bot_{bid}.json"
        if bp.exists():
            d = json.loads(bp.read_text(encoding="utf-8"))
            bot_reports.extend(d.get("bots", []))

    total_sim = round(sum(float(b.get("sim_minutes", 0.0)) for b in bot_reports), 2)
    stuck_all: List[Dict[str, Any]] = []
    fall_all: List[Dict[str, Any]] = []
    clip_all: List[Dict[str, Any]] = []
    for b in bot_reports:
        stuck_all.extend(b.get("stuck_over_3s", []))
        fall_all.extend(b.get("fell_below_ground", []))
        clip_all.extend(b.get("wall_clip", []))

    merged = {
        "target_scene": target_scene,
        "total_sim_minutes": total_sim,
        "stuck_over_3s_count": len(stuck_all),
        "fell_below_ground_count": len(fall_all),
        "wall_clip_count": len(clip_all),
        "stuck_over_3s": stuck_all,
        "fell_below_ground": fall_all,
        "wall_clip": clip_all,
        "all_pass": (
            total_sim >= 40.0
            and len(stuck_all) == 0
            and len(fall_all) == 0
            and len(clip_all) == 0
            and len(bot_reports) == 4
        ),
        "bots": bot_reports,
        "runs": runs_meta,
    }
    wander_json = out_dir / "wander_r43.json"
    wander_json.write_text(json.dumps(merged, ensure_ascii=False, indent=2), encoding="utf-8")
    heatmap_png = out_dir / "collision_heatmap_r43.png"
    merged["heatmap"] = render_heatmap(wander_json, heatmap_png)
    return merged


def _run_perf_task(
    target_scene: str,
    out_dir: Path,
    perf_runs: int,
    log_dir: Path,
    max_gpu_wait: int,
) -> Dict[str, Any]:
    _clear_shader_cache()
    mode_flags = _scene_mode_flags(target_scene)
    runs: List[Dict[str, Any]] = []

    for r_idx in range(1, perf_runs + 1):
        if r_idx > 1:
            print(f"[R43 GATE] Thermal cooldown 20s before perf run {r_idx}...", flush=True)
            time.sleep(20.0)
        perf_p = out_dir / "perf_run.json"
        if perf_p.exists():
            perf_p.unlink()
        meta = _run_godot(
            [
                "--scene", RUNNER_SCENE,
                "--",
                f"--target-scene={target_scene}",
                "--gate-task=perf",
                f"--out-dir={out_dir.as_posix()}",
            ] + mode_flags,
            timeout_sec=240,
            label=f"perf_r43_run{r_idx}",
            log_dir=log_dir,
            max_gpu_wait=max(max_gpu_wait, 300),
            wait_include_headless=True,
            wait_heavy_python=True,
            max_host_cpu_pct=32,
        )
        run_data: Dict[str, Any] = {"run_idx": r_idx, "exec": meta}
        if perf_p.exists():
            dst = out_dir / f"perf_r43_run{r_idx}.json"
            shutil.move(str(perf_p), str(dst))
            run_data.update(json.loads(dst.read_text(encoding="utf-8")))
        runs.append(run_data)

    valid = [r for r in runs if "avg_fps" in r]
    if not valid:
        summary: Dict[str, Any] = {"all_pass": False, "reason": "no_perf_runs_produced", "runs": runs}
    else:
        worst_avg = min(float(r["avg_fps"]) for r in valid)
        worst_low1 = min(float(r["low_1pct_fps"]) for r in valid)
        worst_low01 = min(float(r["low_01pct_fps"]) for r in valid)
        worst_max_ms = max(float(r["max_ms"]) for r in valid)
        worst_spikes33 = max(int(r["spikes_over_33ms"]) for r in valid)
        worst_dc_max = max(int(r["draw_calls_max"]) for r in valid)
        all_ok = (
            len(valid) == perf_runs
            and worst_avg >= 90.0
            and worst_low1 >= 60.0
            and worst_low01 >= 45.0
            and worst_spikes33 == 0
            and worst_dc_max <= 2000
        )
        summary = {
            "all_pass": all_ok,
            "run_count": len(valid),
            "worst_avg_fps": worst_avg,
            "worst_low_1pct_fps": worst_low1,
            "worst_low_01pct_fps": worst_low01,
            "worst_max_ms": worst_max_ms,
            "worst_spikes_over_33ms": worst_spikes33,
            "worst_draw_calls_max": worst_dc_max,
            "runs": runs,
        }
    (out_dir / "perf_r43_summary.json").write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding="utf-8")
    return summary


def _expand_steps(raw_steps: str) -> List[str]:
    ordered: List[str] = []
    for tok in raw_steps.split(","):
        key = tok.strip().lower()
        if not key:
            continue
        if key not in STEP_ALIASES:
            raise ValueError(f"Unsupported step '{key}'. Allowed: all|cams|e2e|ch1_e2e|ui_live|perf|wander|hudless_ui_bg|static")
        for step in STEP_ALIASES[key]:
            if step not in ordered:
                ordered.append(step)
    return ordered


def main() -> int:
    ap = argparse.ArgumentParser(description="Round 43 True-Play Verification Gate Runner.")
    ap.add_argument("--target-scene", default=DEFAULT_TARGET_SCENE)
    ap.add_argument("--out-dir", default="deliverables/round43")
    ap.add_argument("--steps", default="all", help="all|cams|e2e|ch1_e2e|ui_live|perf|wander|hudless_ui_bg|static")
    ap.add_argument("--perf-runs", type=int, default=3)
    ap.add_argument("--sim-minutes", type=float, default=10.5)
    ap.add_argument("--time-scale", type=float, default=8.0)
    ap.add_argument("--max-gpu-wait", type=int, default=240)
    ap.add_argument("--skip-import", action="store_true")
    ap.add_argument("--skip-glyph-check", action="store_true")
    args = ap.parse_args()

    out_dir = Path(args.out_dir)
    if not out_dir.is_absolute():
        out_dir = REPO_ROOT / out_dir
    out_dir.mkdir(parents=True, exist_ok=True)
    log_dir = out_dir / "logs"

    requested = _expand_steps(args.steps)
    mode_flags = _scene_mode_flags(args.target_scene)
    summary_p = out_dir / "r43_gate_summary.json"

    results: Dict[str, Any] = {}
    if summary_p.exists():
        try:
            loaded = json.loads(summary_p.read_text(encoding="utf-8"))
            if isinstance(loaded, dict):
                results = loaded
        except Exception:
            results = {}

    results.pop("gpu_wait_error", None)
    immut = _check_git_immutability(out_dir)
    results["git_immutability"] = immut
    results["target_scene"] = args.target_scene
    if not immut.get("ok"):
        summary_p.write_text(json.dumps(results, ensure_ascii=False, indent=2), encoding="utf-8")
        print("[R43 GATE] FAIL: git immutability check failed!", json.dumps(immut, ensure_ascii=False), flush=True)
        return 1

    locked_res = _check_locked_morris_mia_lines(out_dir)
    results["locked_lines_audit"] = locked_res
    if not locked_res.get("ok"):
        summary_p.write_text(json.dumps(results, ensure_ascii=False, indent=2), encoding="utf-8")
        print("[R43 GATE] FAIL: locked Morris/Mia 8 lines altered!", json.dumps(locked_res, ensure_ascii=False), flush=True)
        return 1

    if not args.skip_glyph_check:
        glyph_res = _check_glyph_coverage(out_dir)
        results["glyph_audit"] = glyph_res
        if not glyph_res.get("ok"):
            summary_p.write_text(json.dumps(results, ensure_ascii=False, indent=2), encoding="utf-8")
            print("[R43 GATE] FAIL: missing glyphs detected!", json.dumps(glyph_res, ensure_ascii=False), flush=True)
            return 1

    r43_lint_res = _check_r43_dialogue_lint(out_dir)
    results["r43_dialogue_lint"] = r43_lint_res
    if not r43_lint_res.get("ok"):
        summary_p.write_text(json.dumps(results, ensure_ascii=False, indent=2), encoding="utf-8")
        print("[R43 GATE] FAIL: R43 dialogue lint failed!", json.dumps(r43_lint_res, ensure_ascii=False), flush=True)
        return 1

    prologue_glyph_res = _check_prologue_glyphs(out_dir)
    results["prologue_glyph_audit"] = prologue_glyph_res
    if not prologue_glyph_res.get("ok"):
        summary_p.write_text(json.dumps(results, ensure_ascii=False, indent=2), encoding="utf-8")
        print("[R43 GATE] FAIL: prologue glyphs audit failed!", json.dumps(prologue_glyph_res, ensure_ascii=False), flush=True)
        return 1

    if not args.skip_import:
        results["import"] = _run_godot(
            ["--headless", "--import", "--quit"],
            timeout_sec=180,
            label="import_r43",
            log_dir=log_dir,
            max_gpu_wait=args.max_gpu_wait,
        )

    chk_meta = _run_godot(
        ["--headless", "--check-only", "--script", RUNNER_SCRIPT, "--quit"],
        timeout_sec=30,
        label="check_harness_r43",
        log_dir=log_dir,
        max_gpu_wait=args.max_gpu_wait,
    )
    results["harness_parse_check"] = chk_meta
    if chk_meta.get("rc") != 0 or chk_meta.get("script_errors"):
        summary_p.write_text(json.dumps(results, ensure_ascii=False, indent=2), encoding="utf-8")
        print("[R43 GATE] FAIL: harness script parse error!", chk_meta, flush=True)
        return 1

    try:
        if "cams" in requested:
            meta = _run_godot(
                [
                    "--scene", RUNNER_SCENE,
                    "--",
                    f"--target-scene={args.target_scene}",
                    "--gate-task=fixed_cams",
                    f"--out-dir={out_dir.as_posix()}",
                ] + mode_flags,
                timeout_sec=180,
                label="fixed_cams_r43",
                log_dir=log_dir,
                max_gpu_wait=args.max_gpu_wait,
            )
            fc = {"exec": meta}
            mp = out_dir / "fixed_cams" / "fixed_cams_manifest.json"
            if mp.exists():
                fc.update(json.loads(mp.read_text(encoding="utf-8")))
            results["cams"] = fc
            if meta.get("rc") == 124 or meta.get("script_errors"):
                summary_p.write_text(json.dumps(results, ensure_ascii=False, indent=2), encoding="utf-8")
                return 1

        if "hudless_ui_bg" in requested:
            meta = _run_godot(
                [
                    "--scene", RUNNER_SCENE,
                    "--",
                    f"--target-scene={args.target_scene}",
                    "--gate-task=hudless_ui_bg",
                    f"--out-dir={out_dir.as_posix()}",
                ] + mode_flags,
                timeout_sec=180,
                label="hudless_ui_bg_r43",
                log_dir=log_dir,
                max_gpu_wait=args.max_gpu_wait,
            )
            bg = {"exec": meta}
            bp = out_dir / "hudless_ui_bg" / "hudless_ui_bg_manifest.json"
            if bp.exists():
                bg.update(json.loads(bp.read_text(encoding="utf-8")))
            results["hudless_ui_bg"] = bg

        if "e2e" in requested:
            meta = _run_godot(
                [
                    "--scene", RUNNER_SCENE,
                    "--",
                    f"--target-scene={args.target_scene}",
                    "--gate-task=e2e",
                    f"--out-dir={out_dir.as_posix()}",
                    "--r42-capture-extra-ui",
                ] + mode_flags,
                timeout_sec=360,
                label="e2e_r43",
                log_dir=log_dir,
                max_gpu_wait=args.max_gpu_wait,
            )
            e2e = {"exec": meta}
            ep = out_dir / "e2e" / "e2e_report.json"
            if ep.exists():
                e2e.update(json.loads(ep.read_text(encoding="utf-8")))
            results["e2e"] = e2e

        if "ch1_e2e" in requested:
            meta = _run_godot(
                [
                    "--scene", RUNNER_SCENE,
                    "--",
                    f"--target-scene={args.target_scene}",
                    "--gate-task=ch1_e2e",
                    f"--out-dir={out_dir.as_posix()}",
                ] + mode_flags,
                timeout_sec=360,
                label="ch1_e2e_r43",
                log_dir=log_dir,
                max_gpu_wait=args.max_gpu_wait,
            )
            ch1_d: Dict[str, Any] = {"exec": meta}
            cp = out_dir / "ch1_shots" / "ch1_e2e_report.json"
            if cp.exists():
                ch1_d.update(json.loads(cp.read_text(encoding="utf-8")))
            ch1_d["python_luma_audit"] = _verify_ch1_shots_luma(out_dir / "ch1_shots")
            results["ch1_e2e"] = ch1_d

        if "ui_live" in requested:
            meta = _run_godot(
                [
                    "--scene", RUNNER_SCENE,
                    "--",
                    f"--target-scene={args.target_scene}",
                    "--gate-task=ui_live",
                    f"--out-dir={out_dir.as_posix()}",
                ] + mode_flags,
                timeout_sec=180,
                label="ui_live_r43",
                log_dir=log_dir,
                max_gpu_wait=args.max_gpu_wait,
            )
            ul = {"exec": meta}
            up = out_dir / "ui_live" / "ui_live_report.json"
            if up.exists():
                ul.update(json.loads(up.read_text(encoding="utf-8")))
            results["ui_live"] = ul

        if "perf" in requested:
            results["perf"] = _run_perf_task(
                args.target_scene, out_dir, args.perf_runs, log_dir, args.max_gpu_wait
            )

        if "wander" in requested:
            results["wander"] = _run_wander_task(
                args.target_scene, out_dir, args.sim_minutes, args.time_scale, log_dir, args.max_gpu_wait
            )
    except RuntimeError as exc:
        results["gpu_wait_error"] = str(exc)
        summary_p.write_text(json.dumps(results, ensure_ascii=False, indent=2), encoding="utf-8")
        print(f"[R43 GATE] FAIL: {exc}", flush=True)
        return 1

    summary_p.write_text(json.dumps(results, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"[R43 GATE] Summary written -> {summary_p}", flush=True)

    immut_post = _check_git_immutability(out_dir)
    if not immut_post.get("ok"):
        print("[R43 GATE] FAIL post-run git immutability!", json.dumps(immut_post, ensure_ascii=False), flush=True)
        return 1

    ok_flags = [
        bool(immut_post.get("ok")),
        bool(locked_res.get("ok")),
        bool(r43_lint_res.get("ok")),
        bool(prologue_glyph_res.get("ok")),
    ]
    if not args.skip_glyph_check:
        ok_flags.append(bool(results.get("glyph_audit", {}).get("ok", False)))
    if "cams" in requested:
        ok_flags.append(bool(results.get("cams", {}).get("all_pass", False)))
    if "hudless_ui_bg" in requested:
        ok_flags.append(bool(results.get("hudless_ui_bg", {}).get("all_pass", False)))
    if "e2e" in requested:
        ok_flags.append(bool(results.get("e2e", {}).get("all_pass", False)))
        extra_ui = results.get("e2e", {}).get("extra_ui_captures", {})
        if extra_ui:
            ok_flags.append(bool(extra_ui.get("all_pass", False)))
    if "ch1_e2e" in requested:
        ok_flags.append(bool(results.get("ch1_e2e", {}).get("all_pass", False)))
        ok_flags.append(bool(results.get("ch1_e2e", {}).get("python_luma_audit", {}).get("all_ok", False)))
    if "ui_live" in requested:
        ok_flags.append(bool(results.get("ui_live", {}).get("all_pass", False)))
    if "perf" in requested:
        ok_flags.append(bool(results.get("perf", {}).get("all_pass", False)))
    if "wander" in requested:
        ok_flags.append(bool(results.get("wander", {}).get("all_pass", False)))
    return 0 if all(ok_flags) else 1


if __name__ == "__main__":
    raise SystemExit(main())
