#!/usr/bin/env python3
"""Generate Round 21 3 original Town UI style proposals via official Vertex AI REST API.

Strict boundaries:
  - Uses ONLY Vertex AI `:generateContent` with ADC OAuth2 (`gemini-nano-banana-2.1`, 16:9, 2K).
  - NEVER touches Antigravity Flow, browser automation, or built-in `image-generator`.
  - NEVER passes commercial game screenshots (`美术标杆/`) as generation inputs.
  - Preserves the real no-HUD game screenshot (`plaza_r3.png`) and integrates Mayor Morris
    portrait (`morris_0.png`) cleanly into all 3 original UI designs.
  - Archives any replaced PNGs to `_trash/round21_ui_replaced/` (never deletes).
  - Logs exact token counts and USD cost estimates per call in `deliverables/round21/ui_concepts/api_cost_ledger.json`.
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
BASE_SCREENSHOT = ROOT / "deliverables" / "round20_stage3" / "3a_plaza" / "plaza_r3.png"
PORTRAIT_MORRIS = ROOT / "godot_project" / "assets" / "portraits" / "morris_0.png"

OUT_DIR = ROOT / "deliverables" / "round21" / "ui_concepts"
TRASH_DIR = ROOT / "_trash" / "round21_ui_replaced"
LEDGER_PATH = OUT_DIR / "api_cost_ledger.json"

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

COMMON_SCENE_AND_LAYOUT_RULES = (
    "CRITICAL COMPOSITING RULE — PRESERVE THE REAL GAME SCREENSHOT 100% UNDERNEATH: "
    "Image 1 is a real 1920x1080 no-HUD Godot 3D micro-voxel town screenshot of Windbell Hamlet (+24m Golden Main Plaza). "
    "You MUST preserve the exact 3D micro-voxel houses, colossal white-and-red windmill tower, stone chapel, stone arch viaduct, fountain, striped market tents, cobblestone plaza, villagers, mountains, and sunlit sky from Image 1 pixel-faithful and intact underneath — do NOT repaint, blur, stylize, or replace the 3D world! "
    "ONLY overlay crisp, sharp, high-craft 2D JRPG Town UI elements directly on top of Image 1. "
    "PORTRAIT REFERENCE RULE: Use Image 2 (Mayor Morris — silver-white combed hair & beard, warm smile, blue eyes, green coat with brass buttons, cream ascot) cleanly inside the dialogue box's left portrait frame, keeping his exact likeness and warm 2D illustrated look. "
    "ORIGINAL DESIGN RULE: All borders, icons, cursors, and badges MUST be 100% original creations tailored to Windbell Hamlet — NEVER copy trademarked frames, fonts, cursors, or icons from any commercial game. "
    "\n\nMANDATORY 6 UI COMPONENTS (ALL 6 MUST BE CLEARLY PRESENT, NON-OVERLAPPING, WITH CLEAN LEGIBLE SIMPLIFIED CHINESE TEXT, LEAVING THE CENTRAL WINDMILL, FOUNTAIN & PLAZA BUILDINGS OPEN AND VISIBLE):\n"
    "1. TOP-LEFT AREA BANNER (occupying upper-left sky corner ~x:3%..36%, y:4%..13%, NOT touching windmill blades): "
    "Displays exact Simplified Chinese text: 「晨风镇 · 黄金主广场  +24m」.\n"
    "2. TOP-RIGHT MINI-MAP OR COMPASS (occupying upper-right sky corner ~x:80%..97%, y:4%..28%, compact): "
    "Stylized mini-map or compass dial as specified for this style, with a crisp North marker (「北」 or 「N」).\n"
    "3. MIDDLE-LEFT ELEVATOR FLOOR MENU (compact vertical panel on left edge ~x:3%..21%, y:34%..58%, NOT blocking center stalls): "
    "Small header 「升降梯楼层」 and 3 crisp vertical floor options from top to bottom: "
    "「+24m 台地主城（当前）」 (clearly highlighted as the active current floor), 「+12m 崖壁中城」, 「0m 河港下城」.\n"
    "4. FLOATING INTERACTION PROMPT (compact prompt floating cleanly near the brown-haired villager by the purple-striped market tent around x:43%..56%, y:60%..67%, clearly ABOVE the bottom dialogue box): "
    "Displays exact text: 「[E] 对话 / 调查」.\n"
    "5. BOTTOM-CENTER DIALOGUE BOX WITH PORTRAIT (sleek horizontal dialogue window ~x:15%..78%, y:76%..96%, leaving bottom-right corner completely clear): "
    "On its left sits a crisp framed portrait of Mayor Morris matching Image 2. Above or inside top-left of the text area sits a nameplate reading 「镇长 莫里斯」. "
    "Inside the text box are 2 clean, spacious, sharp lines of Simplified Chinese dialogue:\n"
    "「欢迎来到晨风镇，今天广场的风真暖和！」\n"
    "「想游览上下城区，乘升降梯就能轻松直达。」\n"
    "6. BOTTOM-RIGHT COLLAPSED CONTROLS HELP TAB (compact single-line folded pill/tab strictly in the bottom-right corner ~x:81%..97%, y:89%..96%, explicitly COLLAPSED/FOLDED — NEVER an expanded keybind panel!): "
    "Displays exact text: 「[H] 按键帮助 ▸」.\n"
    "\nCHINESE TYPOGRAPHY QUALITY: Render every Chinese character crisp, balanced, high-contrast, sharp-edged, and typo-free with clean spacing and zero garbled strokes."
)

UI_PROPOSALS: list[dict[str, Any]] = [
    {
        "id": "ui_style_A",
        "title_zh": "方案 A · 暖木手账风（Warm Oak & Parchment Storybook）",
        "prompt": (
            f"{COMMON_SCENE_AND_LAYOUT_RULES}\n\n"
            "VISUAL THEME FOR PROPOSAL A — 「Warm Oak & Parchment Storybook (暖木手账风)」:\n"
            "- MATERIAL & PALETTE: Cozy tactile fairytale field-journal aesthetic. Warm cream-ivory parchment panels (#F7EFE0 to #EFE1C8 with subtle paper grain) framed by rounded carved oak-wood borders (#7A4E2D) accented with tiny burnished brass windbell corner rivets (#D9A84E) and delicate inner cream stitching lines.\n"
            "- TYPOGRAPHY & HIGHLIGHT: Rich warm espresso-brown lettering (#3B2314). In the elevator menu, the active row 「+24m 台地主城（当前）」 uses a warm honey-gold parchment highlight band (#F0C96A) with a cute tiny brass windbell pointer icon on its left.\n"
            "- TOP-RIGHT MINI-MAP: A charming circular hand-drawn cartographic parchment mini-map (~15% screen height) framed in a carved oak ring with 4 tiny brass windbell corner studs, showing inked plaza cobblestones, a turquoise fountain dot, warm terracotta roof icons, and a brass 「N」 north marker.\n"
            "- TOP-LEFT BANNER: Oak-and-parchment bookplate ribbon 「晨风镇 · 黄金主广场  +24m」 with a small sculpted brass windbell emblem on the left.\n"
            "- DIALOGUE & INTERACTION: Framed square-rounded oak portrait window for Mayor Morris on the left of the parchment dialogue card with a carved oak-and-brass nameplate tab 「镇长 莫里斯」; floating oak-rimmed parchment tag 「[E] 对话 / 调查」; compact folded leather-and-oak corner tag 「[H] 按键帮助 ▸」 in the bottom-right."
        ),
    },
    {
        "id": "ui_style_B",
        "title_zh": "方案 B · 鎏金罗盘风（Gilded Compass & Amber Glass）",
        "prompt": (
            f"{COMMON_SCENE_AND_LAYOUT_RULES}\n\n"
            "VISUAL THEME FOR PROPOSAL B — 「Gilded Compass & Amber Glass (鎏金罗盘风)」:\n"
            "- MATERIAL & PALETTE: Refined, airy, understated luxury HUD that lets the sunlit voxel town shine through. Panels use low-opacity translucent warm caramel-umber frosted glass (warm deep amber-brown tint at ~70% opacity so plaza textures softly glow behind, NEVER pitch black and NEVER cold blue-teal!), edged with ultra-thin double-line gilded brass geometric hairlines (#E6BF6B) and delicate symmetrical filigree diamond corner ticks.\n"
            "- TYPOGRAPHY & HIGHLIGHT: Crisp warm pearl-ivory Chinese text (#FBF5E6) with champagne-gold accents (#E8CA82). In the elevator menu, the active item 「+24m 台地主城（当前）」 emits a subtle warm golden inner glow and thin luminous gold underline with a delicate four-point brass compass star cursor.\n"
            "- TOP-RIGHT VINTAGE COMPASS: An exquisite translucent amber-glass circular antique brass wind-compass dial in the top-right (fine degree ticks around the rim, glowing warm-gold needle pointing North, clean 「N」「E」「S」「W」 markings, and faint golden waypoint dots for plaza NPCs), paired optionally with a whisper-thin translucent azimuth tick line along the very top edge (never touching the windmill).\n"
            "- TOP-LEFT BANNER: Sleek floating translucent dark-amber glass plaque with thin double-line gilded border and ornamental horizontal hairline rule displaying 「晨风镇 · 黄金主广场  +24m」.\n"
            "- DIALOGUE & INTERACTION: Circular or octagonal filigree gilded frame around Mayor Morris's portrait on the left of the wide airy translucent amber-glass dialogue bar with golden nameplate 「镇长 莫里斯」; sleek slim amber-glass floating prompt 「[E] 对话 / 调查」 with a glowing gold diamond 「E」 key badge; razor-clean slim amber-glass collapsed tab 「[H] 按键帮助 ▸」 in the bottom-right."
        ),
    },
    {
        "id": "ui_style_C",
        "title_zh": "方案 C · 晴空风帆风（Azure Breeze & Angled Cards）",
        "prompt": (
            f"{COMMON_SCENE_AND_LAYOUT_RULES}\n\n"
            "VISUAL THEME FOR PROPOSAL C — 「Azure Breeze & Angled Cards (晴空风帆风)」:\n"
            "- MATERIAL & PALETTE: Crisp, buoyant, clean modern JRPG town HUD structure. Features lightweight slightly-angled/chamfered dual-layer floating capsule cards pairing crisp warm-ivory white foreground plates (#FBF9F4) over vibrant wind-cyan (#42B8B0 / #2A8C94) offset shadow backplates with subtle airy drop shadows and clean modern geometric accents.\n"
            "- TYPOGRAPHY & COLOR-CODED ELEVATION BADGES: Sharp, ultra-readable dark slate-navy lettering (#1C3340) on warm-white cards. The left elevator menu uses clean angled capsule cards with vivid color-coded elevation tags: sunlit gold badge 「+24m」 on the expanded active cyan-bordered pill 「+24m 台地主城（当前）」, warm terracotta-amber badge 「+12m」 for 「+12m 崖壁中城」, and ocean-teal badge 「0m」 for 「0m 河港下城」.\n"
            "- TOP-RIGHT BREEZE MINI-RADAR: A sleek floating circular wind-cyan & warm-white mini-radar capsule with a crisp cyan player view-cone arrow, clean plaza layout dots, and a crisp tilted cyan 「N」 north pill clipped onto its rim.\n"
            "- TOP-LEFT BANNER: Crisp slightly-slanted dual-layer warm-white & wind-cyan ribbon capsule displaying 「晨风镇 · 黄金主广场  +24m」 with a stylized minimalist windmill-sail emblem and bright gold 「+24m」 pill.\n"
            "- DIALOGUE & INTERACTION: Clean chamfered white-and-cyan portrait card for Mayor Morris on the left of a crisp floating dual-layer dialogue card with a wind-cyan nameplate pill 「镇长 莫里斯」; buoyant white floating interaction bubble 「[E] 对话 / 调查」 with a bright wind-cyan 「E」 keycap badge; sleek compact angled white-and-cyan folded pill 「[H] 按键帮助 ▸」 in the bottom-right."
        ),
    },
]

_LEDGER_LOCK = threading.Lock()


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
    return {"schema_version": 1, "currency": "USD", "entries": [], "summary": {}}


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


def _archive_if_exists(path: pathlib.Path) -> pathlib.Path | None:
    if not path.exists():
        return None
    TRASH_DIR.mkdir(parents=True, exist_ok=True)
    ts = dt.datetime.now().strftime("%Y%m%d_%H%M%S")
    dst = TRASH_DIR / f"{path.stem}_{ts}{path.suffix}"
    idx = 1
    while dst.exists():
        dst = TRASH_DIR / f"{path.stem}_{ts}_{idx}{path.suffix}"
        idx += 1
    shutil.move(str(path), str(dst))
    print(f"[ARCHIVE] Moved old {path.name} -> {dst.relative_to(ROOT)}")
    return dst


def _encode_image_b64(img_path: pathlib.Path, max_side: int = 1920) -> str:
    with Image.open(img_path) as raw:
        img = raw.convert("RGB")
        w, h = img.size
        if max(w, h) > max_side:
            scale = max_side / float(max(w, h))
            img = img.resize((max(1, int(round(w * scale))), max(1, int(round(h * scale)))), Image.Resampling.LANCZOS)
        buf = io.BytesIO()
        img.save(buf, format="PNG", optimize=True)
        return base64.b64encode(buf.getvalue()).decode("ascii")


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
    force: bool,
    max_usd: float,
    extra_fix_note: str = "",
) -> dict[str, Any]:
    asset_id = str(spec["id"])
    out_path = OUT_DIR / f"{asset_id}.png"
    if out_path.exists() and not force:
        with Image.open(out_path) as im:
            w, h = im.size
        print(f"[SKIP] {out_path.name} already exists ({w}x{h})")
        return {"id": asset_id, "status": "SKIPPED", "path": str(out_path), "width": w, "height": h}

    spent = _current_spent_usd()
    if spent >= max_usd:
        raise RuntimeError(f"Budget guard triggered: spent ${spent:.4f} >= max ${max_usd:.2f}")

    if not BASE_SCREENSHOT.exists():
        raise FileNotFoundError(f"Missing base screenshot: {BASE_SCREENSHOT}")
    if not PORTRAIT_MORRIS.exists():
        raise FileNotFoundError(f"Missing Mayor Morris portrait: {PORTRAIT_MORRIS}")

    prompt_text = str(spec["prompt"])
    if extra_fix_note.strip():
        prompt_text += f"\n\nREVISION EMPHASIS:\n{extra_fix_note.strip()}"

    parts: list[dict[str, Any]] = [
        {"text": "IMAGE 1 — BASE NO-HUD GAME SCREENSHOT (preserve this 3D voxel plaza scene intact underneath):"},
        {"inlineData": {"mimeType": "image/png", "data": _encode_image_b64(BASE_SCREENSHOT, max_side=1920)}},
        {"text": "IMAGE 2 — MAYOR MORRIS 2D PORTRAIT (use this exact face & green coat inside the dialogue portrait frame):"},
        {"inlineData": {"mimeType": "image/png", "data": _encode_image_b64(PORTRAIT_MORRIS, max_side=512)}},
        {"text": prompt_text},
    ]

    model = MODEL_NANO_BANANA
    modalities_list = [["IMAGE"], ["TEXT", "IMAGE"]]
    last_err = ""
    for proj in projects:
        url = f"https://aiplatform.googleapis.com/v1/projects/{proj}/locations/global/publishers/google/models/{model}:generateContent"
        headers = {
            "Authorization": f"Bearer {token}",
            "x-goog-user-project": proj,
            "Content-Type": "application/json",
        }
        proj_failed_hard = False
        for mod_idx, modalities in enumerate(modalities_list):
            body = {
                "contents": [{"role": "user", "parts": parts}],
                "generationConfig": {
                    "responseModalities": modalities,
                    "imageConfig": {
                        "aspectRatio": "16:9",
                        "imageSize": "2K",
                    },
                },
            }
            for delay in [10, 20, 40, 0]:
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
                            "model": model,
                            "project": proj,
                            "status_code": 200,
                            "status": "PARSE_ERROR",
                            "error": parse_err,
                            "usageMetadata": usage,
                            **cost_info,
                        })
                        raise RuntimeError(f"{asset_id} HTTP 200 but failed parsing image: {parse_err}")

                    with Image.open(io.BytesIO(img_bytes)) as raw_img:
                        final_img = raw_img.convert("RGB")
                        w, h = final_img.size
                        OUT_DIR.mkdir(parents=True, exist_ok=True)
                        archived = _archive_if_exists(out_path) if force else None
                        final_img.save(out_path, format="PNG")

                    summary = _append_ledger_entry({
                        "timestamp": dt.datetime.now().isoformat(timespec="seconds"),
                        "asset_id": asset_id,
                        "title_zh": spec["title_zh"],
                        "model": model,
                        "project": proj,
                        "inputs": [
                            str(BASE_SCREENSHOT.relative_to(ROOT)),
                            str(PORTRAIT_MORRIS.relative_to(ROOT)),
                        ],
                        "replaced_archive": str(archived.relative_to(ROOT)) if archived else None,
                        "status_code": 200,
                        "status": "OK",
                        "width": w,
                        "height": h,
                        "usageMetadata": usage,
                        **cost_info,
                    })
                    print(
                        f"[OK] {asset_id} ({w}x{h}) via {model} [{proj}] | "
                        f"call=${cost_info['estimated_cost_usd']:.5f} | total=${summary['total_estimated_cost_usd']:.5f}"
                    )
                    return {
                        "id": asset_id,
                        "status": "OK",
                        "path": str(out_path),
                        "width": w,
                        "height": h,
                        "estimated_cost_usd": cost_info["estimated_cost_usd"],
                    }

                last_err = f"HTTP {resp.status_code} ({proj}, mod={modalities}): {resp.text[:360]}"
                if resp.status_code in (429, 500, 502, 503, 504) and delay > 0:
                    print(f"[BACKOFF] {asset_id} HTTP {resp.status_code}, waiting {delay}s...")
                    time.sleep(delay)
                    continue
                if resp.status_code == 400 and mod_idx == 0 and ("TEXT" in resp.text or "modalit" in resp.text.lower()):
                    print(f"[FALLBACK] {asset_id} retrying with responseModalities=['TEXT','IMAGE']")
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
        "model": model,
        "project": ",".join(projects),
        "status": "FAILED",
        "error": last_err,
        "estimated_cost_usd": 0.0,
    })
    raise RuntimeError(f"Failed generating {asset_id}: {last_err}")


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate Round 21 3 Town UI proposals via Vertex AI.")
    parser.add_argument("--only", type=str, default="", help="Comma-separated proposal ids (e.g. ui_style_A,ui_style_B)")
    parser.add_argument("--force", action="store_true", help="Regenerate existing images (archives old images to _trash)")
    parser.add_argument("--workers", type=int, default=3, help="Parallel worker count")
    parser.add_argument("--max-usd", type=float, default=1.50, help="Hard USD cap before stopping")
    parser.add_argument("--fix-note", type=str, default="", help="Extra guidance appended on targeted rerun")
    args = parser.parse_args()

    token, quota_proj = load_adc_token()
    env_proj = os.environ.get("GOOGLE_CLOUD_PROJECT", "").strip()
    projects = [p for p in dict.fromkeys([env_proj, quota_proj]) if p]
    if not projects:
        raise RuntimeError("No GCP project configured in GOOGLE_CLOUD_PROJECT or ADC quota_project_id")

    only_set = {x.strip() for x in args.only.split(",") if x.strip()}
    selected = [s for s in UI_PROPOSALS if (not only_set or s["id"] in only_set)]
    if not selected:
        print("No matching proposal ids.", file=sys.stderr)
        return 1

    workers = max(1, min(args.workers, len(selected)))
    with ThreadPoolExecutor(max_workers=workers) as pool:
        futs = [
            pool.submit(generate_one, s, token, projects, args.force, args.max_usd, args.fix_note)
            for s in selected
        ]
        for fut in as_completed(futs):
            fut.result()

    ledger = _read_ledger()
    print("[LEDGER SUMMARY]", json.dumps(ledger.get("summary", {}), ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
