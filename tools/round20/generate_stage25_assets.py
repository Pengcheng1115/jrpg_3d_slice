#!/usr/bin/env python3
"""Generate Round 20 Stage 2.5 Route-B plaza houses (5x 1:1 white-bg) & golden-hour horizon panorama via Vertex AI.

Strictly uses official Vertex AI `gemini-nano-banana-2.1` (NEVER Flow, browser automation, or image-generator).
Logs every API call and actual cost to `deliverables/round20_stage1_concepts/api_cost_ledger.json`.
"""

from __future__ import annotations

import os
import pathlib
import shutil
import sys
from concurrent.futures import ThreadPoolExecutor, as_completed
from typing import Any

THIS_DIR = pathlib.Path(__file__).resolve().parent
if str(THIS_DIR) not in sys.path:
    sys.path.insert(0, str(THIS_DIR))

import generate_stage1_concepts as g1  # noqa: E402

STAGE25_CONCEPT_DIR = g1.ROOT / "deliverables" / "round20_stage25" / "concepts"
BACKDROP_OUT = g1.ROOT / "godot_project" / "assets" / "round20_stage25" / "backdrop" / "s25_horizon_panorama.png"

SOLID_ARCH_BG_RULE = (
    "SINGLE ISOLATED 3D ARCHITECTURAL MODEL TURNTABLE REFERENCE ON A 100% PURE FLAT SOLID WHITE (#FFFFFF) STUDIO BACKGROUND: "
    "No floor slab extending outward, no cast ground shadow, no grass patches, no trees, no people, no horizon, no vignette, no frame border, "
    "STRICTLY ZERO text, ZERO letters, ZERO numbers, ZERO watermarks, ZERO UI! "
    "Show clear 3/4 eye-level front-left architectural view on a compact flush square stone plinth base. "
    "Leave ~10% pure white margin cleanly around all four sides so every roof ridge, chimney, dormer, and balcony fits 100% inside the frame. "
    "All beams, stairs, balconies, awnings, and shop banners MUST be chunky, thick, solid cohesive wood/stone geometry attached firmly to the walls "
    "(STRICTLY NO detached floating parts, NO thin open wire rails, NO transparent holes or filigree gaps so image-to-3D Hunyuan3D-2.1 reconstructs cleanly)."
)

STAGE25_SPECS: list[dict[str, Any]] = [
    {
        "id": "s25_b_house_02_tavern",
        "out_file": "s25_b_house_02_tavern.png",
        "aspect": "1:1",
        "title_zh": "阶段 2.5 Route B 民居 02 · 西北半木石拱旅店",
        "model": g1.MODEL_NANO_BANANA,
        "prompt": (
            f"{SOLID_ARCH_BG_RULE} "
            "SUBJECT: A 2-story medieval European fairytale half-timbered town tavern building (Windbell Hamlet C2_03 style): "
            "sturdy warm sandstone stone-arcade ground floor with deeply recessed arched oak double doors and warm amber leaded windows, "
            "cantilevered warm cream-plaster upper story (#F2DFB4) with bold thick dark-walnut (#4A3229) X-braced timber beams, "
            "a chunky cantilevered wooden upper balcony with solid plank railing, thick wooden window shutters, colorful solid terracotta flower boxes, "
            "steep burnt-terracotta (#D9602B to #BD4C2E) clay-tile gable roof, and a tall stone-and-brick chimney. Clean even studio illumination with gentle soft shape definition (no harsh black cast shadows)."
        ),
    },
    {
        "id": "s25_b_house_03_inn",
        "out_file": "s25_b_house_03_inn.png",
        "aspect": "1:1",
        "title_zh": "阶段 2.5 Route B 民居 03 · 广场北拱廊宿屋",
        "model": g1.MODEL_NANO_BANANA,
        "prompt": (
            f"{SOLID_ARCH_BG_RULE} "
            "SUBJECT: A 2-story European fairytale eave-front town arcade inn (Windbell Hamlet C2_03 style): "
            "ground floor featuring thick oak colonnade posts, warm arched doorway and amber-lit shop windows with stacked oak barrels and wooden flour sacks tucked flush against the base wall, "
            "upper story in sunlit warm cream stucco with bold dark walnut half-timber framing, thick vertical solid wood banners (crimson red and saffron gold) hanging flush against the timber posts, "
            "flower-filled wooden balcony box, and a steep burnt-terracotta clay-shingle eave roof featuring a centered pitched dormer window and sturdy stone chimney."
        ),
    },
    {
        "id": "s25_b_house_04_guild",
        "out_file": "s25_b_house_04_guild.png",
        "aspect": "1:1",
        "title_zh": "阶段 2.5 Route B 民居 04 · 东侧外梯廊公会屋",
        "model": g1.MODEL_NANO_BANANA,
        "prompt": (
            f"{SOLID_ARCH_BG_RULE} "
            "SUBJECT: A taller 2.5-story European medieval town guildhouse standing on a solid sandstone plinth (Windbell Hamlet C2_03 right-side stepped building): "
            "featuring an attached solid wooden exterior staircase climbing cleanly up one side wall to a full-width overhanging 2nd-floor timber balcony with solid wooden balustrade panels, "
            "two arched ground-floor shop doorways with warm glowing leaded amber windows, striped red-and-cream shop awning, rich walnut half-timbering over warm buff-cream plaster walls, "
            "and a steep burnt-terracotta gable-and-eave roof crowned by a prominent pitched dormer and tall brick chimney."
        ),
    },
    {
        "id": "s25_b_house_05_manor",
        "out_file": "s25_b_house_05_manor.png",
        "aspect": "1:1",
        "title_zh": "阶段 2.5 Route B 民居 05 · 右前景商行大屋",
        "model": g1.MODEL_NANO_BANANA,
        "prompt": (
            f"{SOLID_ARCH_BG_RULE} "
            "SUBJECT: A grand 2.5-story European storybook merchant corner manor standing on a tidy square stone plinth (Windbell Hamlet C2_03 foreground-right building): "
            "ground floor sandstone colonnade shopfront with stout stone piers, soft even studio light inside the arcade revealing warm honey plaster & oak shopfronts (NO pitch-black cave shadows inside arches). "
            "STRICTLY NO hanging signs, NO overhanging iron brackets, NO projecting lanterns, NO wires or protruding hooks extending outside the solid timber-and-plaster silhouette — any painted crimson/gold wooden signboard must be bolted 100% FLAT and FLUSH against the facade wall. "
            "Upper and attic stories in warm honey-cream plaster (#F2DFB4) with bold flush dark-walnut half-timbering, solid rectangular bay windows, attached flower boxes, and a steep front-facing burnt-terracotta gable roof with two chunky roof dormers and twin solid brick chimneys."
        ),
    },
    {
        "id": "s25_b_house_06_artisan",
        "out_file": "s25_b_house_06_artisan.png",
        "aspect": "1:1",
        "title_zh": "阶段 2.5 Route B 民居 06 · 东坡工匠坡顶小屋",
        "model": g1.MODEL_NANO_BANANA,
        "prompt": (
            f"{SOLID_ARCH_BG_RULE} "
            "SUBJECT: A cozy compact 2-story European storybook artisan craft cottage on a tidy stone plinth: "
            "warm cream-ochre stucco facade with dark walnut half-timber crossbeams, scalloped timber front gable bargeboard, glowing amber leaded windows with solid pastel-green shutters and blooming red/yellow flower boxes, "
            "sturdy wooden porch canopy over an arched door, wooden crates tucked cleanly against the lower stone wall, and a steep burnt-terracotta roof with dormer and stone chimney."
        ),
    },
    {
        "id": "s25_horizon_panorama",
        "out_file": "s25_horizon_panorama.png",
        "aspect": "16:9",
        "title_zh": "阶段 2.5 傍晚远景天际全景背景图（对齐 C2_03）",
        "model": g1.MODEL_NANO_BANANA,
        "prompt": (
            "WIDE PAINTERLY JRPG BACKGROUND PANORAMA MATTE PAINTING (16:9), matching late-afternoon golden hour palette of Windbell Hamlet C2_03: "
            "STRICTLY NO FOREGROUND BUILDINGS, NO PLAZA, NO FOUNTAIN, NO WINDMILL, NO CHAPEL, NO BRIDGE, NO PEOPLE, NO TREES CLOSE TO CAMERA, STRICTLY ZERO TEXT OR UI. "
            "COMPOSITION BY VERTICAL BANDS: "
            "Upper Sky (top 48%): deep cerulean cobalt zenith (#0C66B8 - #1880CC) transitioning through crisp sky blue (#47A7DC) into a luminous warm pale aqua & peach-gold sunset mist band right along the center horizon (#BCE5EA blending into #F3DFB5), "
            "flanked on LEFT and RIGHT edges by towering, painterly storybook sculpted cumulus cloud banks with warm cream-gold sunlit rims (#FFF8DE / #FFECC2) and cool periwinkle-grey stepped cloud bellies (#9DB3CC). "
            "Mid Horizon (around 45%-65% height): layered, atmospheric misty alpine mountain ranges in soft cyan-slate and cool blue-violet (#6A8EA8 to #4B6C87) fading gracefully into golden valley mist. "
            "Lower 35% of frame: soft rolling golden-ochre terraced hillsides and shadowy misty canyon valley depths (#587591 to #32506E) fading smoothly down without any sharp foreground edges. Classic painterly Final Fantasy IX / Octopath Traveler hand-crafted background illustration style."
        ),
    },
]


def main() -> int:
    import argparse
    import datetime as dt
    import io
    import time
    import requests
    from PIL import Image

    parser = argparse.ArgumentParser(description="Generate Stage 2.5 Route B house concepts + horizon panorama via Vertex AI.")
    parser.add_argument("--only", type=str, default="")
    parser.add_argument("--force", action="store_true")
    parser.add_argument("--workers", type=int, default=3)
    parser.add_argument("--max-usd", type=float, default=6.00)
    args = parser.parse_args()

    token, quota_proj = g1.load_adc_token()
    env_proj = os.environ.get("GOOGLE_CLOUD_PROJECT", "").strip()
    projects = [p for p in dict.fromkeys([env_proj, quota_proj]) if p]
    if not projects:
        raise RuntimeError("No GCP project configured")

    only_set = {x.strip() for x in args.only.split(",") if x.strip()}
    selected = [s for s in STAGE25_SPECS if (not only_set or s["id"] in only_set)]
    STAGE25_CONCEPT_DIR.mkdir(parents=True, exist_ok=True)
    BACKDROP_OUT.parent.mkdir(parents=True, exist_ok=True)
    trash_dir = g1.ROOT / "_trash" / "round20_stage25_replaced"

    def gen_item(spec: dict[str, Any]) -> None:
        asset_id = spec["id"]
        out_path = STAGE25_CONCEPT_DIR / spec["out_file"]
        if out_path.exists() and not args.force:
            with Image.open(out_path) as im:
                print(f"[SKIP] {out_path.name} ({im.size[0]}x{im.size[1]})")
            if asset_id == "s25_horizon_panorama":
                shutil.copy2(out_path, BACKDROP_OUT)
            return
        if g1._current_spent_usd() >= args.max_usd:
            raise RuntimeError(f"Budget guard triggered (>= ${args.max_usd:.2f})")

        model = str(spec["model"])
        parts = [{"text": str(spec["prompt"])}]
        last_err = ""
        for proj in projects:
            url = f"https://aiplatform.googleapis.com/v1/projects/{proj}/locations/global/publishers/google/models/{model}:generateContent"
            headers = {
                "Authorization": f"Bearer {token}",
                "x-goog-user-project": proj,
                "Content-Type": "application/json",
            }
            for mod_idx, modalities in enumerate((["IMAGE"], ["TEXT", "IMAGE"])):
                body = {
                    "contents": [{"role": "user", "parts": parts}],
                    "generationConfig": {
                        "responseModalities": modalities,
                        "imageConfig": {
                            "aspectRatio": spec["aspect"],
                            "imageSize": "2K",
                        },
                    },
                }
                for delay in (10, 20, 40, 0):
                    resp = requests.post(url, headers=headers, json=body, timeout=180)
                    if resp.status_code == 200:
                        data = resp.json()
                        img_bytes, parse_err = g1._extract_image_bytes(data)
                        usage = data.get("usageMetadata") or {}
                        cost_info = g1.compute_cost_usd(model, usage)
                        if img_bytes is None:
                            raise RuntimeError(f"{asset_id} HTTP 200 parse error: {parse_err}")
                        with Image.open(io.BytesIO(img_bytes)) as raw_im:
                            final_im = raw_im.convert("RGB")
                            w, h = final_im.size
                            if out_path.exists():
                                trash_dir.mkdir(parents=True, exist_ok=True)
                                ts = dt.datetime.now().strftime("%Y%m%d_%H%M%S")
                                shutil.move(str(out_path), str(trash_dir / f"{out_path.stem}_{ts}{out_path.suffix}"))
                            final_im.save(out_path, format="PNG")
                        if asset_id == "s25_horizon_panorama":
                            shutil.copy2(out_path, BACKDROP_OUT)
                        summary = g1._append_ledger_entry({
                            "timestamp": dt.datetime.now().isoformat(timespec="seconds"),
                            "asset_id": asset_id,
                            "title_zh": spec["title_zh"],
                            "model": model,
                            "project": proj,
                            "ref_id": None,
                            "status_code": 200,
                            "status": "OK",
                            "width": w,
                            "height": h,
                            "usageMetadata": usage,
                            **cost_info,
                        })
                        print(f"[OK] {asset_id} -> {out_path.name} ({w}x{h}) | call=${cost_info['estimated_cost_usd']:.6f} | total=${summary['total_estimated_cost_usd']:.6f}")
                        return
                    last_err = f"HTTP {resp.status_code} ({proj}): {resp.text[:300]}"
                    if resp.status_code in (429, 500, 502, 503, 504) and delay > 0:
                        print(f"[BACKOFF] {asset_id} HTTP {resp.status_code}, waiting {delay}s...")
                        time.sleep(delay)
                        continue
                    if resp.status_code == 400 and mod_idx == 0:
                        break
                    break
        raise RuntimeError(f"Failed {asset_id}: {last_err}")

    with ThreadPoolExecutor(max_workers=max(1, min(args.workers, len(selected)))) as pool:
        futs = [pool.submit(gen_item, s) for s in selected]
        for fut in as_completed(futs):
            fut.result()

    print("[LEDGER SUMMARY]", g1._read_ledger().get("summary", {}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
