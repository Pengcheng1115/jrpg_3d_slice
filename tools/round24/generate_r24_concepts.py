#!/usr/bin/env python3
"""Generate Round 24 Concepts via Official Vertex AI REST API (gemini-nano-banana-2.1).

Strictly uses official Vertex AI REST API (`gemini-nano-banana-2.1`, ADC OAuth2).
NEVER uses Flow, browser automation, built-in `image-generator`, or commercial images from `美术标杆/`.
Logs every API call, token usage, and USD cost estimate to `deliverables/round24/api_cost_ledger_r24.json`.

Outputs (4 parallel 2K concepts):
  1. deliverables/round24/grand_tavern_concepts/grand_tavern_1f_concept.png (16:9, 2K)
  2. deliverables/round24/grand_tavern_concepts/grand_tavern_2f_concept.png (16:9, 2K)
  3. deliverables/round24/aren_concepts/aren_3view_concept.png (16:9, 2K)
  4. deliverables/round24/aren_concepts/aren_4expressions_concept.png (1:1, 2K)
"""

from __future__ import annotations

import argparse
import base64
import datetime as dt
import io
import json
import os
import pathlib
import shutil
import sys
import threading
import time
from concurrent.futures import ThreadPoolExecutor, as_completed
from typing import Any

import requests
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
DELIV_R24 = ROOT / "deliverables" / "round24"
GRAND_TAVERN_DIR = DELIV_R24 / "grand_tavern_concepts"
AREN_CONCEPT_DIR = DELIV_R24 / "aren_concepts"
TRASH_DIR = ROOT / "_trash" / "round24_concepts_replaced"
LEDGER_PATH = DELIV_R24 / "api_cost_ledger_r24.json"

MODEL_NANO_BANANA = "gemini-nano-banana-2.1"

# Official Vertex AI / Gemini API pricing per 1,000,000 tokens (USD)
PRICING_USD_PER_1M: dict[str, dict[str, float]] = {
    MODEL_NANO_BANANA: {
        "input": 1.50,
        "text_output": 7.50,
        "image_output": 30.00,
        "default_image_tokens_2k": 1680.0,
    },
}

_LEDGER_LOCK = threading.Lock()

GRAND_TAVERN_STYLE = (
    "Ultra-detailed fine-grained 0.04m micro-voxel miniature JRPG architectural cutaway diorama illustration "
    "(crisp stepped micro-voxel craft like handcrafted MagicaVoxel HD-2D storybook diorama, matching Windbell Hamlet's warm European fairytale palette: "
    "warm cream limestone plaster #E6DAC2, warm honey-oak planks #B88450/#8F5E36, rich dark walnut half-timber beams #643F27, burnt terracotta accents #D9663B, "
    "burnished brass gold #D7A94A, crimson-gold rugs #C73B35, and warm golden-hour sunlight with cool indigo shadow contrast). "
    "3/4 elevated architectural cutaway diorama view so the spacious interior layout AND panoramic outdoor town plaza & sunset canyon vista through giant windows are clearly visible together. "
    "Warm late-afternoon golden sunbeams pouring through huge windows alongside cozy fireplace and chandelier lighting. "
    "STRICTLY ZERO UI, ZERO HUD, ZERO text, ZERO letters, ZERO numbers, ZERO labels, ZERO watermarks."
)

AREN_STUDIO_STYLE = (
    "Clean character concept art sheet on a 100% PURE FLAT SOLID WHITE (#FFFFFF) studio background: "
    "NO floor plane, NO cast ground shadow, NO scenery, NO frame border, STRICTLY ZERO UI, ZERO text, ZERO letters, ZERO labels, ZERO numbers, ZERO watermarks. "
    "Warm European fairytale JRPG chibi aesthetic matching Windbell Hamlet palette (chestnut-brown hair #9E532E/#C97442/#6E3A24, warm skin #F3CEB2/#E3B392, "
    "wind-teal/cyan tunic #3FA89A/#7AD8D3/#25786E, cream linen shirt #E6DAC2/#DFD7C4, chestnut leather belt & boots #8F5E36/#643F27, burnished brass gold #D7A94A, "
    "slate-blue shorts #304C78/#2E3440). Clean crisp silhouettes, soft studio lighting, bright expressive anime charm."
)

ASSET_SPECS: list[dict[str, Any]] = [
    {
        "id": "grand_tavern_1f_concept",
        "category": "grand_tavern_concept",
        "out_dir": GRAND_TAVERN_DIR,
        "out_file": "grand_tavern_1f_concept.png",
        "aspect": "16:9",
        "title_zh": "晨风大酒馆 1F 宽敞全景大厅概念图",
        "prompt": (
            f"{GRAND_TAVERN_STYLE} "
            "SUBJECT: Grand 2-story Windbell Tavern 1F ground-floor hall (spacious 13x10m scale, tall 3.5m ceiling height) seen in a 3/4 architectural cutaway diorama view "
            "(upper roof & 2F sliced cleanly away, near walls cut low to show every corner clearly). "
            "Warm cream plaster walls framed with dark walnut half-timber beams. "
            "Along the front-right side: an open colonnaded timber plaza entrance porch with wide open double doors AND huge low-sill floor-to-ceiling panoramic windows "
            "looking straight out onto a golden sunlit cobblestone town plaza with colorful market stalls, while through the huge rear-left panoramic windows stretch a sunlit sunset canyon and a 7-arch stone bridge! "
            "Inside the spacious 1F hall: "
            "(1) A carved oak bar counter with brass beer tap & tankards, backed by tall oak bottle display shelves and stacked brass-hooped oak wine barrels on racks; "
            "(2) A roaring stone hearth fireplace with warm orange flames and iron stew pot; "
            "(3) Four long oak banquet tables with wooden benches set over lush crimson-and-gold woven rugs, spaced cleanly with wide walkways; "
            "(4) Warm glowing brass chandeliers, decorative wooden shields & woven tapestries on the walls, and a wide sturdy oak staircase with turned balusters rising on the right; "
            "(5) 5 to 6 cozy Q-version chibi JRPG patrons and an innkeeper chatting, dining, and relaxing inside."
        ),
    },
    {
        "id": "grand_tavern_2f_concept",
        "category": "grand_tavern_concept",
        "out_dir": GRAND_TAVERN_DIR,
        "out_file": "grand_tavern_2f_concept.png",
        "aspect": "16:9",
        "title_zh": "晨风大酒馆 2F 客房走廊与峡谷露台概念图",
        "prompt": (
            f"{GRAND_TAVERN_STYLE} "
            "SUBJECT: Grand 2-story Windbell Tavern 2F upper guest gallery & canyon-view balcony (spacious 13x10m scale) seen in a 3/4 architectural cutaway diorama view "
            "(roof sliced off cleanly to reveal the cozy 2F layout and scenic overlooks). "
            "Warm honey-oak plank floors, warm cream plaster & dark walnut half-timber walls. "
            "Key landmarks clearly visible: "
            "(1) An open carved oak balustrade gallery & staircase landing on the right overlooking the warm sunlit 1F tavern dining hall below; "
            "(2) Three cozy timber-partitioned guest bed bays furnished with carved oak beds dressed in warm red-and-cream plaid quilts, bedside writing desks with candles & ledgers, carved oak wardrobes with travel chests, and leafy potted plants; "
            "(3) Along the far canyon rim side: giant low-sill floor-to-ceiling panoramic windows AND an open wooden canyon-view terrace balcony with flower boxes overlooking the glowing golden sunset canyon, 7-arch stone viaduct bridge, and distant sunset mountains!"
        ),
    },
    {
        "id": "aren_3view_concept",
        "category": "aren_concept",
        "out_dir": AREN_CONCEPT_DIR,
        "out_file": "aren_3view_concept.png",
        "aspect": "16:9",
        "title_zh": "艾伦 Q版 三视图设定概念图（正面 / 侧面 / 背面）",
        "prompt": (
            f"{AREN_STUDIO_STYLE} "
            "SUBJECT: Clean character turnaround 3-view sheet showing Front view (left), Side profile view (center), and Back view (right) evenly spaced side-by-side, "
            "all three views standing straight in a neat symmetrical A-pose at identical height on a pure solid white (#FFFFFF) background. ZERO text, ZERO labels, ZERO callout lines. "
            "Character: **Aren**, young male wind-adventurer protagonist of Windbell Hamlet — adorable 2.6 head-body ratio Q-version chibi JRPG proportions "
            "(large expressive rounded head, compact heroic chibi torso & sturdy limbs, charming stylized fairytale voxel-friendly silhouette). "
            "Exact design details consistent across Front, Side, and Back views: "
            "- Warm chestnut-brown layered wind-swept hair with soft layered bangs framing forehead, feathered side locks, sculpted layered back hair strands, and a cute small crown cowlick (ahoge); "
            "- Large bright expressive warm amber-gold anime eyes with dark upper lash arches, crisp bright ivory specular catchlights, and subtle rosy cheeks; "
            "- Cream linen collared shirt with rolled sleeve cuffs under a wind-teal/cyan belted adventurer tunic vest featuring subtle vertical fabric pleats, brass-gold hem trim, and a short layered shoulder scarf/capelet; "
            "- Diagonal brown leather chest cross-strap and sturdy brown leather waist belt with a raised burnished gold buckle and small right-hip leather pouch; "
            "- Slate-blue adventurer shorts; "
            "- Cuffed chestnut-leather boots with dark treaded soles, folded ankle cuffs, shin straps, and tiny brass clasps; "
            "- Short wind-crest sword with teal-and-brass guard and bright silver-steel blade held cleanly at his right hand/hip."
        ),
    },
    {
        "id": "aren_4expressions_concept",
        "category": "aren_concept",
        "out_dir": AREN_CONCEPT_DIR,
        "out_file": "aren_4expressions_concept.png",
        "aspect": "1:1",
        "title_zh": "艾伦 Q版 四表情特写图（常态 / 开心 / 惊讶 / 愤怒）",
        "prompt": (
            f"{AREN_STUDIO_STYLE} "
            "SUBJECT: Clean 2x2 grid of four large face close-up portraits of the EXACT same Q-version chibi boy **Aren** "
            "(warm chestnut-brown wind-swept hair with layered bangs and small crown cowlick, warm cream-peach skin, subtle rosy cheeks, "
            "cream shirt collar & wind-teal adventurer scarf at neck) arranged cleanly on a 100% pure solid white (#FFFFFF) background with generous white space between quadrants. "
            "STRICTLY ZERO text, ZERO labels, ZERO grid border lines, ZERO emoji icons. "
            "Exact 4 expressions in the 2x2 layout: "
            "- Top-Left: **Normal** — bright wide expressive warm amber-gold anime eyes with crisp specular catchlights, relaxed gentle brows, calm warm smile; "
            "- Top-Right: **Happy** — cheerful joyful squinting curved ^_^ happy eyes, extra rosy cheeks, bright open beaming smile; "
            "- Bottom-Left: **Surprised** — extra-wide sparkling round amber-gold eyes with bright highlights, high raised arched brows, cute small round 'O' surprised mouth; "
            "- Bottom-Right: **Angry** — sharply angled V-furrowed determined brows, focused narrowed amber-gold eyes, firm determined frowning mouth."
        ),
    },
]


def load_adc_token() -> tuple[str, str]:
    adc_path = pathlib.Path(os.path.expandvars(r"%APPDATA%\gcloud\application_default_credentials.json"))
    if not adc_path.exists():
        raise FileNotFoundError(f"ADC credentials not found at {adc_path}")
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
    if resp.status_code != 200:
        raise RuntimeError(f"OAuth2 token refresh failed ({resp.status_code}): {resp.text[:300]}")
    tok = resp.json().get("access_token", "")
    if not tok:
        raise RuntimeError("Empty access_token in OAuth2 refresh response")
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


def _read_ledger() -> dict[str, Any]:
    if LEDGER_PATH.exists():
        try:
            data = json.loads(LEDGER_PATH.read_text(encoding="utf-8"))
            if isinstance(data, dict) and isinstance(data.get("entries"), list):
                return data
        except Exception:
            pass
    return {"schema_version": 1, "round": 24, "currency": "USD", "entries": [], "summary": {}}


def _append_ledger_entry(entry: dict[str, Any]) -> dict[str, Any]:
    with _LEDGER_LOCK:
        ledger = _read_ledger()
        ledger["entries"].append(entry)
        entries = ledger["entries"]
        ok_entries = [e for e in entries if e.get("status") == "OK"]
        by_model: dict[str, dict[str, Any]] = {}
        total_usd = 0.0
        total_in = 0
        total_img_out = 0
        total_txt_out = 0
        for e in ok_entries:
            m = str(e.get("model", ""))
            c = float(e.get("estimated_cost_usd", 0.0) or 0.0)
            total_usd += c
            total_in += int(e.get("promptTokenCount", 0) or 0)
            total_img_out += int(e.get("imageOutputTokens", 0) or 0)
            total_txt_out += int(e.get("textAndThoughtOutputTokens", 0) or 0)
            bm = by_model.setdefault(m, {"calls": 0, "estimated_cost_usd": 0.0})
            bm["calls"] += 1
            bm["estimated_cost_usd"] = round(bm["estimated_cost_usd"] + c, 6)
        ledger["summary"] = {
            "updated_at": dt.datetime.now().isoformat(timespec="seconds"),
            "total_calls": len(entries),
            "successful_calls": len(ok_entries),
            "total_prompt_tokens": total_in,
            "total_image_output_tokens": total_img_out,
            "total_text_thought_output_tokens": total_txt_out,
            "total_estimated_cost_usd": round(total_usd, 6),
            "by_model": by_model,
        }
        LEDGER_PATH.parent.mkdir(parents=True, exist_ok=True)
        LEDGER_PATH.write_text(json.dumps(ledger, indent=2, ensure_ascii=False), encoding="utf-8")
        return ledger["summary"]


def _current_spent_usd() -> float:
    with _LEDGER_LOCK:
        ledger = _read_ledger()
        return float(ledger.get("summary", {}).get("total_estimated_cost_usd", 0.0) or 0.0)


def _archive_if_exists(path: pathlib.Path) -> None:
    if not path.exists():
        return
    TRASH_DIR.mkdir(parents=True, exist_ok=True)
    ts = dt.datetime.now().strftime("%Y%m%d_%H%M%S")
    dst = TRASH_DIR / f"{path.stem}_{ts}{path.suffix}"
    idx = 1
    while dst.exists():
        dst = TRASH_DIR / f"{path.stem}_{ts}_{idx}{path.suffix}"
        idx += 1
    shutil.move(str(path), str(dst))
    print(f"[ARCHIVE] {path.name} -> {dst.relative_to(ROOT)}")


def _extract_image_bytes(resp_json: dict[str, Any]) -> tuple[bytes | None, str]:
    cands = resp_json.get("candidates") or []
    if not cands:
        return None, f"No candidates in response: {json.dumps(resp_json)[:400]}"
    parts = ((cands[0].get("content") or {}).get("parts")) or []
    texts: list[str] = []
    for p in parts:
        if not isinstance(p, dict):
            continue
        idata = p.get("inlineData") or p.get("inline_data")
        if isinstance(idata, dict) and idata.get("data"):
            return base64.b64decode(idata["data"]), ""
        if "text" in p:
            texts.append(str(p["text"]))
    finish_reason = cands[0].get("finishReason", "")
    return None, f"No inlineData image part (finishReason={finish_reason}, texts={texts[:2]})"


def generate_one(
    spec: dict[str, Any],
    token: str,
    projects: list[str],
    skip_existing: bool,
    force: bool,
    max_usd: float,
) -> dict[str, Any]:
    asset_id = str(spec["id"])
    out_dir = pathlib.Path(spec["out_dir"])
    out_path = out_dir / str(spec["out_file"])
    if out_path.exists() and skip_existing and not force:
        with Image.open(out_path) as im:
            w, h = im.size
        print(f"[SKIP] {out_path.name} ({w}x{h})")
        return {"id": asset_id, "status": "SKIPPED", "path": str(out_path), "width": w, "height": h, "estimated_cost_usd": 0.0}

    spent = _current_spent_usd()
    if spent >= max_usd:
        raise RuntimeError(f"Budget guard triggered: spent ${spent:.4f} >= max ${max_usd:.2f}")

    model = MODEL_NANO_BANANA
    parts = [{"text": str(spec["prompt"])}]
    last_err = ""
    for proj in projects:
        url = f"https://aiplatform.googleapis.com/v1/projects/{proj}/locations/global/publishers/google/models/{model}:generateContent"
        headers = {
            "Authorization": f"Bearer {token}",
            "x-goog-user-project": proj,
            "Content-Type": "application/json",
        }
        proj_failed_hard = False
        for mod_idx, modalities in enumerate((["IMAGE"], ["TEXT", "IMAGE"])):
            body = {
                "contents": [{"role": "user", "parts": parts}],
                "generationConfig": {
                    "responseModalities": modalities,
                    "imageConfig": {
                        "aspectRatio": str(spec["aspect"]),
                        "imageSize": "2K",
                    },
                },
            }
            for delay in (10, 20, 40, 0):
                try:
                    resp = requests.post(url, headers=headers, json=body, timeout=180)
                except requests.RequestException as exc:
                    last_err = f"Network error ({proj}): {exc}"
                    if delay > 0:
                        print(f"[RETRY] {asset_id} net err, sleeping {delay}s: {exc}")
                        time.sleep(delay)
                        continue
                    break

                if resp.status_code == 200:
                    data = resp.json()
                    img_bytes, parse_err = _extract_image_bytes(data)
                    usage = data.get("usageMetadata") or {}
                    cost_info = compute_cost_usd(model, usage)
                    if img_bytes is None:
                        _append_ledger_entry({
                            "timestamp": dt.datetime.now().isoformat(timespec="seconds"),
                            "asset_id": asset_id,
                            "category": spec["category"],
                            "title_zh": spec["title_zh"],
                            "model": model,
                            "project": proj,
                            "status_code": 200,
                            "status": "PARSE_ERROR",
                            "error": parse_err,
                            "usageMetadata": usage,
                            **cost_info,
                        })
                        raise RuntimeError(f"{asset_id} HTTP 200 parse error: {parse_err}")

                    with Image.open(io.BytesIO(img_bytes)) as raw_im:
                        final_im = raw_im.convert("RGB")
                        w, h = final_im.size
                        out_dir.mkdir(parents=True, exist_ok=True)
                        if out_path.exists():
                            _archive_if_exists(out_path)
                        final_im.save(out_path, format="PNG")

                    summary = _append_ledger_entry({
                        "timestamp": dt.datetime.now().isoformat(timespec="seconds"),
                        "asset_id": asset_id,
                        "category": spec["category"],
                        "title_zh": spec["title_zh"],
                        "model": model,
                        "project": proj,
                        "aspect": spec["aspect"],
                        "status_code": 200,
                        "status": "OK",
                        "width": w,
                        "height": h,
                        "out_path": str(out_path.relative_to(ROOT)).replace("\\", "/"),
                        "usageMetadata": usage,
                        **cost_info,
                    })
                    print(
                        f"[OK] {asset_id} -> {out_path.name} ({w}x{h}) [{proj}] | "
                        f"call=${cost_info['estimated_cost_usd']:.6f} | total=${summary['total_estimated_cost_usd']:.6f}"
                    )
                    return {
                        "id": asset_id,
                        "status": "OK",
                        "path": str(out_path),
                        "width": w,
                        "height": h,
                        "estimated_cost_usd": cost_info["estimated_cost_usd"],
                    }

                last_err = f"HTTP {resp.status_code} ({proj}, mod={modalities}): {resp.text[:300]}"
                if resp.status_code in (429, 500, 502, 503, 504) and delay > 0:
                    print(f"[BACKOFF] {asset_id} HTTP {resp.status_code}, waiting {delay}s...")
                    time.sleep(delay)
                    continue
                if resp.status_code == 400 and mod_idx == 0:
                    break
                if resp.status_code in (400, 401, 403, 404):
                    proj_failed_hard = True
                    break
                break
            if proj_failed_hard:
                break

    _append_ledger_entry({
        "timestamp": dt.datetime.now().isoformat(timespec="seconds"),
        "asset_id": asset_id,
        "category": spec["category"],
        "title_zh": spec["title_zh"],
        "model": model,
        "project": ",".join(projects),
        "status": "FAILED",
        "error": last_err,
        "estimated_cost_usd": 0.0,
    })
    raise RuntimeError(f"Failed {asset_id}: {last_err}")


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate Round 24 Grand Tavern & Aren 2D concepts via Vertex AI.")
    parser.add_argument("--only", type=str, default="", help="Comma-separated asset IDs")
    parser.add_argument("--skip-existing", action="store_true", help="Skip already existing output PNGs")
    parser.add_argument("--force", action="store_true", help="Force regenerate existing PNGs (archives old to _trash)")
    parser.add_argument("--workers", type=int, default=4, help="Thread pool concurrency (default 4)")
    parser.add_argument("--max-usd", type=float, default=3.00, help="Hard USD budget guard")
    parser.add_argument("--probe", action="store_true", help="Free countTokens connectivity probe")
    args = parser.parse_args()

    token, quota_proj = load_adc_token()
    env_proj = os.environ.get("GOOGLE_CLOUD_PROJECT", "").strip()
    projects = [p for p in dict.fromkeys([env_proj, quota_proj]) if p]
    if not projects:
        raise RuntimeError("No GCP project configured in GOOGLE_CLOUD_PROJECT or ADC quota_project_id")

    if args.probe:
        for proj in projects:
            u = f"https://aiplatform.googleapis.com/v1/projects/{proj}/locations/global/publishers/google/models/{MODEL_NANO_BANANA}:countTokens"
            r = requests.post(
                u,
                headers={"Authorization": f"Bearer {token}", "x-goog-user-project": proj},
                json={"contents": [{"role": "user", "parts": [{"text": "probe"}]}]},
                timeout=15,
            )
            print(f"[PROBE] {proj} {MODEL_NANO_BANANA} -> {r.status_code}")
        return 0

    only_set = {x.strip() for x in args.only.split(",") if x.strip()}
    selected = [s for s in ASSET_SPECS if (not only_set or s["id"] in only_set)]
    if not selected:
        print("No matching Round 24 asset ids.", file=sys.stderr)
        return 1

    skip_existing = True if (args.skip_existing or not args.force) else False
    max_w = max(1, min(int(args.workers), len(selected)))
    with ThreadPoolExecutor(max_workers=max_w) as pool:
        futs = [
            pool.submit(generate_one, s, token, projects, skip_existing, args.force, args.max_usd)
            for s in selected
        ]
        for fut in as_completed(futs):
            fut.result()

    print("[LEDGER SUMMARY]", json.dumps(_read_ledger().get("summary", {}), ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
