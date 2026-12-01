#!/usr/bin/env python3
"""Generate Round 20 Stage 2 Route-B isolated 3/4 white-background asset concepts via official Vertex AI API.

Assets (matching Route-A counterparts in `bakery_vox`, `market_stall_amber_vox`, `oak_tree_vox`):
  - `stage2_b_house`: European fairytale half-timbered 2-story bakery cottage
  - `stage2_b_stall`: European striped-awning wooden market stall brimming with bread, barrels, crates
  - `stage2_b_tree`: Lush gnarled storybook oak tree with sculpted volumetric foliage clusters

Logs exact costs directly into `deliverables/round20_stage1_concepts/api_cost_ledger.json` via `generate_stage1_concepts`.
Uses ONLY Vertex AI `gemini-nano-banana-2.1` (NEVER Flow, browser automation, or `image-generator`).
"""

from __future__ import annotations

import os
import pathlib
import sys
from concurrent.futures import ThreadPoolExecutor, as_completed
from typing import Any

THIS_DIR = pathlib.Path(__file__).resolve().parent
if str(THIS_DIR) not in sys.path:
    sys.path.insert(0, str(THIS_DIR))

import generate_stage1_concepts as g1  # noqa: E402
import generate_c2_concepts as gc2  # noqa: E402

STAGE2_ASSET_DIR = g1.ROOT / "deliverables" / "round20_stage2" / "2c_ab_assets"

ISOLATED_BG_RULE = (
    "SINGLE ISOLATED 3D ASSET TURNTABLE REFERENCE ON A 100% PURE FLAT SOLID WHITE (#FFFFFF) STUDIO BACKGROUND: "
    "No floor plane, no ground shadow, no grass base, no surrounding terrain, no horizon, no vignette, no frame border, "
    "STRICTLY ZERO text, ZERO letters, ZERO watermarks, ZERO UI! "
    "Leave ~12% pure white margin cleanly around all four sides so every spire, chimney, awning corner, and root tip fits 100% inside the frame. "
    "Show clear 3/4 isometric-perspective eye-level front-left angle with solid sculptural silhouettes and crisp readable forms ideal for image-to-3D reconstruction (Hunyuan3D-2.1) and subsequent 0.04m voxelization."
)

STAGE2_ASSET_SPECS: list[dict[str, Any]] = [
    {
        "id": "stage2_b_house",
        "out_file": "asset_b_house_concept.png",
        "title_zh": "阶段 2 Route B 概念 · 半木双层面包屋（对照 bakery_vox）",
        "model": g1.MODEL_NANO_BANANA,
        "ref_specs": [],
        "prompt": (
            f"{ISOLATED_BG_RULE} "
            "SUBJECT: A charming European fairytale 2-story half-timbered town bakery cottage (matching Windbell Hamlet warm palette: warm cream limestone plaster walls, rich terracotta clay-shingle gable & dormer roof with tall brick stone chimney, exposed dark walnut timber framing, arched stone doorway, warm glowing amber leaded-glass windows with flower boxes, striped red-and-cream shopfront awning over a wooden bread display counter with crusty loaves, stacked flour sacks & oak cask beside a tidy stone plinth base)."
        ),
    },
    {
        "id": "stage2_b_stall",
        "out_file": "asset_b_stall_concept.png",
        "title_zh": "阶段 2 Route B 概念 · 条纹篷集市货摊（对照 market_stall_amber_vox）",
        "model": g1.MODEL_NANO_BANANA,
        "ref_specs": [],
        "prompt": (
            f"{ISOLATED_BG_RULE} "
            "SUBJECT: A rich, detailed European fantasy wooden market vendor stall (NO separate floating detached parts — built on one cohesive sturdy oak timber deck/frame): thick carved oak corner posts, scalloped amber-gold and warm-cream striped fabric canopy awning overhead with hanging brass bell & iron amber lantern on the front beam, stacked wooden display shelves & counter brimming with golden bread loaves, woven baskets of red/green apples, terracotta pottery jars, stacked burlap grain sacks, a wooden supply crate and a stout oak barrel tucked neatly against the lower counter frame."
        ),
    },
    {
        "id": "stage2_b_tree",
        "out_file": "asset_b_tree_concept.png",
        "title_zh": "阶段 2 Route B 概念 · 奇幻苍劲古橡树（对照 oak_tree_vox）",
        "model": g1.MODEL_NANO_BANANA,
        "ref_specs": [],
        "prompt": (
            f"{ISOLATED_BG_RULE} "
            "SUBJECT: A majestic stylized fantasy oak tree in classic European storybook JRPG style: thick sculptural gnarly walnut-brown trunk with sturdy spreading surface roots, strong crooked primary boughs branching cleanly, crowned by lush, thick, volumetric sculpted foliage cloud clusters (deep alpine moss-green undersides transitioning to bright sunlit chartreuse-emerald tops). Keep foliage clumps solid, continuous, and chunky-sculptural (NO tiny wispy floating single leaves or thin hairlike twigs) so 3D reconstruction preserves full volume cleanly."
        ),
    },
]


def _run_one(spec: dict[str, Any], token: str, projects: list[str], force: bool, max_usd: float) -> pathlib.Path:
    # Temporarily redirect OUT_DIR write target by moving after generation or patching OUT_DIR inside helper
    out_target = STAGE2_ASSET_DIR / spec["out_file"]
    STAGE2_ASSET_DIR.mkdir(parents=True, exist_ok=True)
    if out_target.exists() and not force:
        print(f"[SKIP] {out_target.name} already exists")
        return out_target

    orig_out_dir = gc2.OUT_DIR
    # Note: generate_c2_one writes OUT_DIR / f"{asset_id}.png"; run sequentially or write via custom path wrapper
    raise NotImplementedError("Use direct generate_to_path helper")


def main() -> int:
    import argparse
    import datetime as dt
    import io
    import shutil
    import requests
    from PIL import Image

    parser = argparse.ArgumentParser(description="Generate Stage 2 Route B white-bg asset concepts via Vertex AI.")
    parser.add_argument("--only", type=str, default="")
    parser.add_argument("--force", action="store_true")
    parser.add_argument("--workers", type=int, default=2)
    parser.add_argument("--max-usd", type=float, default=5.00)
    args = parser.parse_args()

    token, quota_proj = g1.load_adc_token()
    env_proj = os.environ.get("GOOGLE_CLOUD_PROJECT", "").strip()
    projects = [p for p in dict.fromkeys([env_proj, quota_proj]) if p]
    if not projects:
        raise RuntimeError("No GCP project configured")

    only_set = {x.strip() for x in args.only.split(",") if x.strip()}
    selected = [s for s in STAGE2_ASSET_SPECS if (not only_set or s["id"] in only_set)]
    STAGE2_ASSET_DIR.mkdir(parents=True, exist_ok=True)
    trash_dir = g1.ROOT / "_trash" / "round20_stage2_replaced"

    def gen_item(spec: dict[str, Any]) -> None:
        asset_id = spec["id"]
        out_path = STAGE2_ASSET_DIR / spec["out_file"]
        if out_path.exists() and not args.force:
            with Image.open(out_path) as im:
                print(f"[SKIP] {out_path.name} ({im.size[0]}x{im.size[1]})")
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
                            "aspectRatio": "1:1",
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
                        print(f"[OK] {asset_id} -> {out_path.name} ({w}x{h}) | call=${cost_info['estimated_cost_usd']:.4f} | total=${summary['total_estimated_cost_usd']:.4f}")
                        return
                    last_err = f"HTTP {resp.status_code} ({proj}): {resp.text[:300]}"
                    if resp.status_code in (429, 500, 502, 503, 504) and delay > 0:
                        import time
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
