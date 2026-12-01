#!/usr/bin/env python3
"""Generate Round 26 Extra 4-Tier HD-2D Raw Pixel Masters via Official Vertex AI REST API.

Strictly uses official Vertex AI REST API (`gemini-nano-banana-2.1`, ADC OAuth2).
Logs every API call, token usage, and USD cost estimate to
`deliverables/round26/api_cost_ledger_r26.json` with a hard USD budget guard (default $0.60).

Outputs (4 parallel 2K sheets in `deliverables/round26/concepts/`):
  1. raw_r26_harbor_chapel_tiles.png   (1:1, 2x2 seamless/framed HD-2D tiles)
  2. raw_r26_extra_props.png           (16:9, 2x4 extra props on pure #FFFFFF)
  3. raw_r26_npcs_tier_3view.png       (16:9, 2x3 Sailor Owen & Sister Clara 3-view)
  4. raw_r26_guard_lookout_3view.png   (16:9, 2x3 Gate Guard Rain & Lookout Harold 3-view)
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
DELIV_R26 = ROOT / "deliverables" / "round26"
CONCEPTS_DIR = DELIV_R26 / "concepts"
TRASH_DIR = ROOT / "_trash" / "round26_concepts_replaced"
LEDGER_PATH = DELIV_R26 / "api_cost_ledger_r26.json"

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

SPRITE_SHEET_STYLE = (
    "Crisp 32-bit HD-2D JRPG pixel-art character sprite sheet in the exact style of Octopath Traveler and Triangle Strategy: "
    "chunky readable pixel-art clusters, ~3 head-to-body ratio (expressive anime pixel head with clear 2-3px eyes & highlights, compact sturdy body), "
    "sharp 1px dark espresso-brown (#241610) pixel outline around silhouettes, ZERO anti-aliasing blur, ZERO soft airbrush gradients. "
    "Rendered on a 100% PURE SOLID FLAT WHITE (#FFFFFF) background with ZERO ground shadows, ZERO floor circles, ZERO drop shadows, "
    "ZERO floating detached sparkles, ZERO grid lines, ZERO frames/boxes, ZERO text, ZERO letters, ZERO numbers, ZERO labels, ZERO watermarks."
)

TILE_ATLAS_STYLE = (
    "Edge-to-edge full-bleed flat 2D orthographic 32-bit HD-2D JRPG pixel-art texture swatch grid (Octopath Traveler / Triangle Strategy style): "
    "hand-painted pixel art brickwork, stained glass, wood planking, or woven canvas with crisp pixel clusters and rich Windbell warm golden-hour palette harmony. "
    "The 2x2 grid fills 100% of the 1:1 square canvas edge-to-edge with 4 equal-sized square cells: STRICTLY ZERO white margins, ZERO frame borders, "
    "ZERO thick grid lines, ZERO shadows across cells, ZERO perspective tilt, ZERO text, ZERO letters, ZERO numbers, ZERO labels, ZERO watermarks."
)

NPC_3VIEW_STYLE = (
    f"{SPRITE_SHEET_STYLE} "
    "EXACT LAYOUT: 2 rows x 3 columns turnaround sheet — STRICTLY 3 sprites per row (exactly 6 sprites total on the entire image, NO extra 3/4 views) "
    "with generous pure solid white (#FFFFFF) spacing between both rows and all 3 columns "
    "(NO overlapping, NO touching, NO grid lines, NO boxes, NO text). "
    "In EACH row, all 3 views of that character stand straight and compact at identical height & straight horizontal foot baseline: "
    "LEFT column = Front view facing straight toward viewer; "
    "CENTER column = Right-side profile view facing straight right; "
    "RIGHT column = Back view facing straight away."
)

ASSET_SPECS: list[dict[str, Any]] = [
    {
        "id": "raw_r26_harbor_chapel_tiles",
        "category": "tiles_atlas_raw",
        "out_dir": CONCEPTS_DIR,
        "out_file": "raw_r26_harbor_chapel_tiles.png",
        "aspect": "1:1",
        "title_zh": "R26 河港与圣堂 HD-2D 像素材质图集（2x2：彩窗 / 码头木板 / 帆布 / 苔石）",
        "prompt": (
            f"{TILE_ATLAS_STYLE} "
            "2x2 GRID OF 4 EQUAL SQUARE 2D PIXEL-ART TEXTURE SWATCHES (filling 100% edge-to-edge, straight-on flat 2D orthographic view, NO gaps/frames): "
            "TOP-LEFT = stained_glass_chapel: ornate cathedral arched lancet & windbell rose stained-glass window glowing warmly in amber-gold, sky-teal & emerald with dark lead mullions (straight-on flat 2D front elevation filling the square); "
            "TOP-RIGHT = harbor_wood_pier: weathered salty dark oak harbor dock planking with iron bolts, subtle salt weathering & barnacle-kissed grain (seamless flat horizontal wood planks); "
            "BOTTOM-LEFT = sail_cloth_cream: stitched warm cream canvas sailcloth with subtle vertical wind-teal border stripes & woven linen grain (flat evenly lit woven cloth); "
            "BOTTOM-RIGHT = water_stone_moss: wet weathered limestone harbor seawall & waterfall cliff masonry blocks with lush emerald moss seams and sunlit damp highlights."
        ),
    },
    {
        "id": "raw_r26_extra_props",
        "category": "props_raw",
        "out_dir": CONCEPTS_DIR,
        "out_file": "raw_r26_extra_props.png",
        "aspect": "16:9",
        "title_zh": "R26 四层全城新增 8 个 HD-2D 像素道具母版（2x4 纯白底）",
        "prompt": (
            "Crisp 32-bit HD-2D JRPG pixel-art environmental prop sheet in the exact style of Octopath Traveler and Triangle Strategy: "
            "chunky readable pixel-art clusters, ZERO anti-aliasing blur, ZERO ground shadows, ZERO floor circles, ZERO grid lines, ZERO boxes, "
            "ZERO text, ZERO letters, ZERO numbers, ZERO watermarks, rendered on a 100% PURE SOLID FLAT WHITE (#FFFFFF) background. "
            "EXACT LAYOUT: 2 rows x 4 columns (8 cleanly separated props with wide pure white #FFFFFF margins horizontally and vertically so none touch or overlap): "
            "ROW 1 (Left to Right, crisp 1px dark espresso-brown #241610 outline): "
            "1) prop_fish_barrel: sturdy oak wooden harbor barrel overflowing with glistening silver-blue harbor fish; "
            "2) prop_anchor_rope: heavy weathered iron ship anchor resting beside neatly coiled golden-tan hemp mooring rope; "
            "3) prop_chapel_banner: tall embroidered ivory-and-wind-teal Windbell Chapel sanctuary vertical banner hanging from a small brass crossbar with an ornate golden windbell emblem (ZERO text or letters); "
            "4) prop_windbell_arch: ornate festive hanging brass windbell cluster suspended with a lush green floral garland and bright warm blossoms. "
            "ROW 2 (Left to Right): "
            "5) prop_elevator_gear: ornate interlocking burnished brass & dark iron mechanical lift gearwheel cog assembly (1px dark espresso outline); "
            "6) prop_wheat_sheaf: tied bundle of golden sunlit wheat stalks beside a small woven wicker harvest basket (1px dark espresso outline); "
            "7) prop_water_mist_puff: soft painterly crisp 32-bit pixel-art billowing cloud cluster of waterfall spray & water mist with luminous seafoam-aqua (#6AC2D4) outer contour shading, pale aqua (#BDECF4) body, and bright ivory-aqua (#F0FCFF) highlights (NO black/brown outline on this mist puff, cleanly distinct from #FFFFFF background); "
            "8) prop_boat_mast_rig: wooden harbor crane hoist beam with iron hook and hanging knotted hemp cargo net & rope coil (1px dark espresso outline)."
        ),
    },
    {
        "id": "raw_r26_npcs_tier_3view",
        "category": "town_npcs_3view_raw",
        "out_dir": CONCEPTS_DIR,
        "out_file": "raw_r26_npcs_tier_3view.png",
        "aspect": "16:9",
        "title_zh": "水手欧文 + 圣堂修女克拉拉 3视图母版（正 / 右侧 / 背）",
        "prompt": (
            f"{NPC_3VIEW_STYLE} "
            "ROW 1 (Sailor Owen — 0m Harbor dockmaster — Front / Right Profile / Back): "
            "Friendly sturdy dockmaster sailor with warm sun-tanned skin, short brown hair, navy-and-cream striped sailor tunic, weathered brown leather vest, "
            "peaked navy sailor cap with brass emblem, dark trousers & sturdy brown boots "
            "(Back view shows back of peaked navy sailor cap, weathered brown vest back & striped sleeves). "
            "ROW 2 (Sister Clara — +34m Windbell Chapel nun — Front / Right Profile / Back): "
            "Gentle kind Windbell Chapel sanctuary nun with warm fair skin, ivory-and-wind-teal layered sanctuary vestments with crisp gold trim, "
            "graceful ivory-and-teal veil framing soft brown hair, modest long teal-and-ivory robe skirt & brown shoes "
            "(Back view shows flowing ivory-and-teal sanctuary veil back & layered gold-trimmed vestments)."
        ),
    },
    {
        "id": "raw_r26_guard_lookout_3view",
        "category": "town_npcs_3view_raw",
        "out_dir": CONCEPTS_DIR,
        "out_file": "raw_r26_guard_lookout_3view.png",
        "aspect": "16:9",
        "title_zh": "城门卫兵雷恩 + 风车守望者哈罗德 3视图母版（正 / 右侧 / 背）",
        "prompt": (
            f"{NPC_3VIEW_STYLE} "
            "ROW 1 (Gate Guard Rain — +12m West Cliff Gatehouse sentry — Front / Right Profile / Back): "
            "Steadfast town gate sentry wearing polished steel shoulder & chest armor over a wind-teal tabard, open-faced light steel helm with a neat teal-ivory plume, "
            "gauntlets & sturdy boots, holding a compact steel halberd/spear upright neatly against his side with tip near helm-plume height "
            "(Back view shows light steel helm with plume, back of steel armor & teal tabard, and vertical spear shaft). "
            "ROW 2 (Lookout Harold — +46m Giant Windmill summit keeper — Front / Right Profile / Back): "
            "Seasoned summit keeper wearing a warm burgundy-brown hooded traveler's cloak with leather chest strap over a cream linen tunic, "
            "neat dark brown cap, sturdy trousers & mountain boots, holding a brass spyglass neatly at his chest/side "
            "(Back view shows brown cap, warm burgundy-brown traveler's cloak back & sturdy mountain boots)."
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
    return {"schema_version": 1, "round": 26, "currency": "USD", "entries": [], "summary": {}}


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
    parser = argparse.ArgumentParser(description="Generate Round 26 Extra HD-2D Pixel Masters via Vertex AI.")
    parser.add_argument("--only", type=str, default="", help="Comma-separated asset IDs")
    parser.add_argument("--skip-existing", action="store_true", help="Skip already existing output PNGs")
    parser.add_argument("--force", action="store_true", help="Force regenerate existing PNGs (archives old to _trash)")
    parser.add_argument("--workers", type=int, default=4, help="Thread pool concurrency (default 4)")
    parser.add_argument("--max-usd", type=float, default=0.60, help="Hard USD budget guard (default $0.60)")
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
        print("No matching Round 26 asset ids.", file=sys.stderr)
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
