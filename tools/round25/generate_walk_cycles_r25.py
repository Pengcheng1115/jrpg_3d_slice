#!/usr/bin/env python3
"""Generate genuine HD-2D pixel-art walk-cycle keyframes for Aren, Lina, Mia
via Official Vertex AI REST API (`gemini-nano-banana-2.1`) conditioned on each
hero's existing `raw_hero_<key>_3view.png` master so visual identity matches 100%.

Outputs (3 parallel 2K 16:9 sheets on pure #FFFFFF):
  - deliverables/round25/concepts/raw_hero_aren_walk_cycle.png
  - deliverables/round25/concepts/raw_hero_lina_walk_cycle.png
  - deliverables/round25/concepts/raw_hero_mia_walk_cycle.png
Logs exact token & USD cost into `deliverables/round25/api_cost_ledger_r25.json`.
"""

from __future__ import annotations

import argparse
import base64
import datetime as dt
import io
import json
import os
import pathlib
import sys
import threading
import time
from concurrent.futures import ThreadPoolExecutor, as_completed
from typing import Any

import requests
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
CONCEPTS_DIR = ROOT / "deliverables" / "round25" / "concepts"
LEDGER_PATH = ROOT / "deliverables" / "round25" / "api_cost_ledger_r25.json"

MODEL_NANO_BANANA = "gemini-nano-banana-2.1"
PRICING_USD_PER_1M = {
    MODEL_NANO_BANANA: {
        "input": 1.50,
        "text_output": 7.50,
        "image_output": 30.00,
        "default_image_tokens_2k": 1680.0,
    }
}
_LEDGER_LOCK = threading.Lock()

WALK_COMMON_RULES = (
    "STRICT PIXEL-ART SPRITE SHEET STYLE: Authentic 32-bit HD-2D JRPG pixel art "
    "(Octopath Traveler / Triangle Strategy style, ~3 head-body ratio, sharp readable eyes, "
    "clean 1px dark espresso outline, ZERO anti-aliasing blur, ZERO soft painterly glow). "
    "BACKGROUND: 100% PURE FLAT SOLID WHITE (#FFFFFF) with ZERO ground shadow, ZERO floor line, "
    "ZERO grid lines, ZERO frames, ZERO text, ZERO numbers, ZERO labels, ZERO arrows. "
    "EXACT LAYOUT — 2 ROWS x 4 COLUMNS (8 cleanly separated full-body sprites of IDENTICAL scale and proportion, "
    "with generous pure white margin between every sprite and between rows, every sprite matching the EXACT character "
    "design, hair, eyes, colors, outfit, and gear shown in the attached reference 3-view image): "
    "ROW 1 (4 columns — COMPLETE 4-FRAME WALK CYCLE FACING RIGHT in clean side profile, walking smoothly to the right): "
    "  - Row 1 Col 1 (Contact A): Right profile walking right, far leg striding boldly forward, near leg extended back, opposite arms swinging naturally, hair/cape trailing gently; "
    "  - Row 1 Col 2 (Passing A): Right profile mid-stride passing pose, back knee bent lifting forward past the planted leg, body 1-2 pixels taller; "
    "  - Row 1 Col 3 (Contact B): Right profile opposite stride, near leg striding boldly forward, far leg pushed back on toe, arms swapped in natural opposite swing; "
    "  - Row 1 Col 4 (Passing B): Right profile opposite mid-stride passing pose, opposite knee lifting cleanly past planted leg, body 1-2 pixels taller. "
    "ROW 2 (4 columns — FRONT & BACK WALK STRIDE KEYFRAMES, cleanly centered & evenly spaced): "
    "  - Row 2 Col 1 (Front Walk Left): Facing straight toward viewer (Down/Front), left leg clearly stepping forward/bent with boot raised slightly, right arm swinging forward; "
    "  - Row 2 Col 2 (Front Walk Right): Facing straight toward viewer (Down/Front), right leg clearly stepping forward/bent with boot raised slightly, left arm swinging forward; "
    "  - Row 2 Col 3 (Back Walk Left): Facing straight away (Up/Back), left leg stepping forward, right boot heel lifted showing sole, arms swinging naturally; "
    "  - Row 2 Col 4 (Back Walk Right): Facing straight away (Up/Back), right leg stepping forward, left boot heel lifted showing sole, arms swinging naturally."
)

HERO_SPECS: list[dict[str, str]] = [
    {
        "id": "raw_hero_aren_walk_cycle",
        "char_key": "aren",
        "ref_file": "raw_hero_aren_3view.png",
        "out_file": "raw_hero_aren_walk_cycle.png",
        "title_zh": "主角艾伦 HD-2D 真实像素走路循环帧母版（2x4：右向4帧 + 正背各2迈步帧）",
        "desc": (
            "Character: **Aren** from the attached reference sheet — young male wind-adventurer with chestnut-brown layered hair & crown ahoge, "
            "amber-gold eyes, cream shirt, wind-teal belted tunic & short shoulder scarf/capelet, brown leather belt/strap, slate-blue shorts, "
            "cuffed chestnut boots, and silver wind sword at hip. Keep his sword, scarf, and hair proportions 100% consistent across all 8 walk frames!"
        ),
    },
    {
        "id": "raw_hero_lina_walk_cycle",
        "char_key": "lina",
        "ref_file": "raw_hero_lina_3view.png",
        "out_file": "raw_hero_lina_walk_cycle.png",
        "title_zh": "同伴莉娜 HD-2D 真实像素走路循环帧母版（2x4：右向4帧 + 正背各2迈步帧）",
        "desc": (
            "Character: **Lina** from the attached reference sheet — gentle white mage with warm golden-blonde hair & side braids, emerald eyes, "
            "ivory-and-sage-green hooded cloak with gold trim, long pleated skirt flowing cleanly around striding boots, holding her wooden wind staff with glowing teal crystal. "
            "Keep her staff upright/naturally swinging, cloak flowing smoothly, and legs striding clearly beneath her hem across all 8 walk frames!"
        ),
    },
    {
        "id": "raw_hero_mia_walk_cycle",
        "char_key": "mia",
        "ref_file": "raw_hero_mia_3view.png",
        "out_file": "raw_hero_mia_walk_cycle.png",
        "title_zh": "同伴米娅 HD-2D 真实像素走路循环帧母版（2x4：右向4帧 + 正背各2迈步帧）",
        "desc": (
            "Character: **Mia** from the attached reference sheet — cheerful baker girl with warm auburn-chestnut bob hair and cream head-kerchief, "
            "amber eyes, sky-blue dress with ruffled cream baker's apron, brown lace-up shoes, holding her small woven bread basket with loaves cleanly while striding briskly. "
            "Keep her apron, basket, and skirt swinging naturally with crisp full leg strides across all 8 walk frames!"
        ),
    },
]


def load_adc_token() -> tuple[str, str]:
    adc_path = pathlib.Path(os.path.expandvars(r"%APPDATA%\gcloud\application_default_credentials.json"))
    adc = json.loads(adc_path.read_text(encoding="utf-8"))
    resp = requests.post(
        "https://oauth2.googleapis.com/token",
        data={
            "client_id": adc["client_id"],
            "client_secret": adc["client_secret"],
            "refresh_token": adc["refresh_token"],
            "grant_type": "refresh_token",
        },
        timeout=20,
    )
    resp.raise_for_status()
    tok = resp.json().get("access_token", "")
    if not tok:
        raise RuntimeError("Empty access_token")
    return tok, str(adc.get("quota_project_id", "") or "")


def compute_cost_usd(model: str, usage: dict[str, Any]) -> dict[str, Any]:
    rates = PRICING_USD_PER_1M[model]
    in_tok = int(usage.get("promptTokenCount", 0) or 0)
    cand_tok = int(usage.get("candidatesTokenCount", 0) or 0)
    thought_tok = int(usage.get("thoughtsTokenCount", 0) or 0)
    img_out_tok = 0
    txt_out_tok = 0
    details = usage.get("candidatesTokensDetails") or []
    if isinstance(details, list) and details:
        for item in details:
            if not isinstance(item, dict):
                continue
            mod = str(item.get("modality", "")).upper()
            cnt = int(item.get("tokenCount", 0) or 0)
            if mod == "IMAGE":
                img_out_tok += cnt
            else:
                txt_out_tok += cnt
        if img_out_tok == 0:
            img_out_tok = int(rates["default_image_tokens_2k"])
    else:
        img_out_tok = int(rates["default_image_tokens_2k"])
        txt_out_tok = max(0, cand_tok - img_out_tok)
    text_and_thought_tok = txt_out_tok + thought_tok
    in_usd = in_tok * rates["input"] / 1_000_000.0
    txt_usd = text_and_thought_tok * rates["text_output"] / 1_000_000.0
    img_usd = img_out_tok * rates["image_output"] / 1_000_000.0
    total_usd = in_usd + txt_usd + img_usd
    return {
        "promptTokenCount": in_tok,
        "candidatesTokenCount": cand_tok,
        "thoughtsTokenCount": thought_tok,
        "imageOutputTokens": img_out_tok,
        "textAndThoughtOutputTokens": text_and_thought_tok,
        "costBreakdownUsd": {
            "input": round(in_usd, 6),
            "text_thought_output": round(txt_usd, 6),
            "image_output": round(img_usd, 6),
        },
        "estimated_cost_usd": round(total_usd, 6),
    }


def _append_ledger(entry: dict[str, Any]) -> dict[str, Any]:
    with _LEDGER_LOCK:
        ledger = json.loads(LEDGER_PATH.read_text(encoding="utf-8")) if LEDGER_PATH.exists() else {
            "schema_version": 1, "round": 25, "currency": "USD", "entries": [], "summary": {}
        }
        ledger["entries"].append(entry)
        ok_entries = [e for e in ledger["entries"] if e.get("status") == "OK"]
        by_model: dict[str, dict[str, Any]] = {}
        total_usd = 0.0
        total_in = total_img = total_txt = 0
        for e in ok_entries:
            m = str(e.get("model", ""))
            c = float(e.get("estimated_cost_usd", 0.0) or 0.0)
            total_usd += c
            total_in += int(e.get("promptTokenCount", 0) or 0)
            total_img += int(e.get("imageOutputTokens", 0) or 0)
            total_txt += int(e.get("textAndThoughtOutputTokens", 0) or 0)
            bm = by_model.setdefault(m, {"calls": 0, "estimated_cost_usd": 0.0})
            bm["calls"] += 1
            bm["estimated_cost_usd"] = round(bm["estimated_cost_usd"] + c, 6)
        ledger["summary"] = {
            "updated_at": dt.datetime.now().isoformat(timespec="seconds"),
            "total_calls": len(ledger["entries"]),
            "successful_calls": len(ok_entries),
            "total_prompt_tokens": total_in,
            "total_image_output_tokens": total_img,
            "total_text_thought_output_tokens": total_txt,
            "total_estimated_cost_usd": round(total_usd, 6),
            "by_model": by_model,
        }
        LEDGER_PATH.write_text(json.dumps(ledger, indent=2, ensure_ascii=False), encoding="utf-8")
        return ledger["summary"]


def _extract_image_bytes(resp_json: dict[str, Any]) -> tuple[bytes | None, str]:
    cands = resp_json.get("candidates") or []
    if not cands:
        return None, "no candidates"
    for p in ((cands[0].get("content") or {}).get("parts")) or []:
        if not isinstance(p, dict):
            continue
        idata = p.get("inlineData") or p.get("inline_data")
        if isinstance(idata, dict) and idata.get("data"):
            return base64.b64decode(idata["data"]), ""
    return None, f"no inlineData (finish={cands[0].get('finishReason')})"


def generate_one(spec: dict[str, str], token: str, projects: list[str], force: bool) -> dict[str, Any]:
    out_path = CONCEPTS_DIR / spec["out_file"]
    if out_path.exists() and not force:
        print(f"[SKIP] {out_path.name}")
        return {"id": spec["id"], "status": "SKIPPED"}

    ref_path = CONCEPTS_DIR / spec["ref_file"]
    with Image.open(ref_path) as rim:
        rim_rgb = rim.convert("RGB")
        # Downscale reference slightly to ~1376x768 to keep prompt tokens super lean while crystal clear
        rim_rgb.thumbnail((1376, 768), Image.Resampling.LANCZOS)
        buf = io.BytesIO()
        rim_rgb.save(buf, format="PNG")
        ref_b64 = base64.b64encode(buf.getvalue()).decode("ascii")

    parts = [
        {"inlineData": {"mimeType": "image/png", "data": ref_b64}},
        {"text": f"{WALK_COMMON_RULES} {spec['desc']}"},
    ]

    last_err = ""
    for proj in projects:
        url = f"https://aiplatform.googleapis.com/v1/projects/{proj}/locations/global/publishers/google/models/{MODEL_NANO_BANANA}:generateContent"
        headers = {
            "Authorization": f"Bearer {token}",
            "x-goog-user-project": proj,
            "Content-Type": "application/json",
        }
        for modalities in (["IMAGE"], ["TEXT", "IMAGE"]):
            body = {
                "contents": [{"role": "user", "parts": parts}],
                "generationConfig": {
                    "responseModalities": modalities,
                    "imageConfig": {"aspectRatio": "16:9", "imageSize": "2K"},
                },
            }
            for delay in (8, 20, 0):
                try:
                    resp = requests.post(url, headers=headers, json=body, timeout=180)
                except requests.RequestException as exc:
                    last_err = str(exc)
                    if delay > 0:
                        time.sleep(delay)
                        continue
                    break
                if resp.status_code == 200:
                    data = resp.json()
                    img_bytes, perr = _extract_image_bytes(data)
                    usage = data.get("usageMetadata") or {}
                    cost_info = compute_cost_usd(MODEL_NANO_BANANA, usage)
                    if img_bytes is None:
                        raise RuntimeError(f"{spec['id']} parse err: {perr}")
                    with Image.open(io.BytesIO(img_bytes)) as im:
                        im_rgb = im.convert("RGB")
                        w, h = im_rgb.size
                        out_path.parent.mkdir(parents=True, exist_ok=True)
                        im_rgb.save(out_path, format="PNG")
                    summary = _append_ledger({
                        "timestamp": dt.datetime.now().isoformat(timespec="seconds"),
                        "asset_id": spec["id"],
                        "category": "hero_walk_cycle_raw",
                        "title_zh": spec["title_zh"],
                        "model": MODEL_NANO_BANANA,
                        "project": proj,
                        "aspect": "16:9",
                        "status_code": 200,
                        "status": "OK",
                        "width": w,
                        "height": h,
                        "out_path": str(out_path.relative_to(ROOT)).replace("\\", "/"),
                        "usageMetadata": usage,
                        **cost_info,
                    })
                    print(f"[OK] {spec['id']} ({w}x{h}) call=${cost_info['estimated_cost_usd']:.6f} total=${summary['total_estimated_cost_usd']:.6f}")
                    return {"id": spec["id"], "status": "OK", "cost": cost_info["estimated_cost_usd"]}
                last_err = f"HTTP {resp.status_code}: {resp.text[:250]}"
                if resp.status_code in (429, 500, 502, 503, 504) and delay > 0:
                    time.sleep(delay)
                    continue
                break
    raise RuntimeError(f"Failed {spec['id']}: {last_err}")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--force", action="store_true")
    args = ap.parse_args()
    token, quota_proj = load_adc_token()
    env_proj = os.environ.get("GOOGLE_CLOUD_PROJECT", "").strip()
    projects = [p for p in dict.fromkeys([env_proj, quota_proj, "project-267944cf-f224-4d8e-80a"]) if p]
    with ThreadPoolExecutor(max_workers=3) as pool:
        futs = [pool.submit(generate_one, s, token, projects, args.force) for s in HERO_SPECS]
        for fut in as_completed(futs):
            fut.result()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
