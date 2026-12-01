#!/usr/bin/env python3
"""Generate Round 20 C2 (4-tier continuous canyon windmill town) concept art via official Vertex AI REST API.

Locked Revision Policy (Round 20 C2 rev3):
  - `C2_01_aerial.png` is LOCKED PASS — NEVER overwrite or regenerate unless explicitly forced via `--only C2_01_aerial`.
  - `C2_02_cliff_walk`, `C2_03_square`, `C2_04_bridge_entry` use pure Text-to-Image (`ref_specs=[]`) with shared
    `C2_LOCKED_EYE_LEVEL_VOCAB` matching `C2_01_aerial.png`, escaping image-editing camera lock onto aerial view.
  - `C2_05_section` references `C2_01_aerial.png` with seamless full-bleed studio gradient (no right-side beige bar).
"""

from __future__ import annotations

import argparse
import datetime as dt
import io
import os
import pathlib
import sys
import time
from concurrent.futures import ThreadPoolExecutor, as_completed
from typing import Any

import requests
from PIL import Image

THIS_DIR = pathlib.Path(__file__).resolve().parent
if str(THIS_DIR) not in sys.path:
    sys.path.insert(0, str(THIS_DIR))

import generate_stage1_concepts as g1  # noqa: E402

MODEL = g1.MODEL_NANO_BANANA
OUT_DIR = g1.OUT_DIR

OPEN_WORLD_CANYON_RULE = (
    "OPEN-WORLD EXPANSIVE NATURAL CANYON ENVIRONMENT: Seamless outdoor European fairytale mountain gorge extending to "
    "distant misty emerald-blue peaks, terraced golden wheat hillsides on the left/outer ridges, and a vast bright azure sky "
    "filled with luminous sunlit cumulus clouds — "
    "STRICTLY NO tabletop wooden base, NO diorama box, NO dark gray studio background, NO flat painted sky backdrop wall, NO board seams, "
    "and NO ocean bay or island sea!"
)

C2_LOCKED_LAYOUT = (
    "STRICTLY FIXED 4-TIER VERTICAL ARCHITECTURE & LANDMARK POSITIONS (maintain identical coordinates across every view): "
    "(1) 0m VALLEY LOWER TOWN (solid bustling base along the turquoise canyon river): "
    "Stone-and-timber river harbor quays with 2-3 moored wooden riverboats, ONE single large turning wooden waterwheel grain mill on the left-center riverside, "
    "a low stone crossing arch bridge, warm cozy dockside taverns/warehouses, striped market tents, crates, barrels, and glowing amber lanterns. "
    "(2) +12m MID-CLIFF BRIDGE & +8~18m CLIFFSIDE HANGING TOWN (hero middle band covering 55-60% of the cliff height): "
    "CRITICAL ELEVATION: The sweeping 4-arch stone sky-bridge viaduct spans across the gorge from the left terraced wheat ridge at MID-CLIFF HEIGHT (+12m, halfway up the rock mesa with short stout piers over the 0m river harbor) "
    "and pierces directly into a vaulted mid-cliff city gatehouse in the MIDDLE WAIST of the cliff! Both below AND rising steeply above the bridge deck stand populated cliff town walls and buildings. "
    "Flanking the +12m gatehouse across left, center, and right cliff terraces cling clusters of 2-story rock-cut cliff houses with carved window niches, "
    "wood-braced cantilevered balconies & stilt houses jutting out over the gorge, interconnected cantilevered timber boardwalk walkways with railings and amber lamps, "
    "colorful fluttering laundry clotheslines between balconies, zig-zag stone cliff staircases, and ONE SINGLE tall timber-and-iron cliffside elevator shaft tower positioned STRICTLY on the RIGHT flank next to the main cliff waterfall. "
    "(3) RHYTHMIC BARE ROCK & WATERFALL BREATHING ROOM (40-45% natural rock): "
    "Do NOT cover 100% of the rock wall — keep bold sculpted vertical ribs of golden-ochre stratified limestone cliff exposed between house clusters, plus ONE prominent foaming main cliff waterfall plunging right beside the right-flank cliff elevator down into the 0m river bay. "
    "(4) +24m PLATEAU MAIN TOWN (sitting well ABOVE the +12m bridge & cliff-town waist): "
    "Broad sunlit circular cobblestone bastion Main Plaza with windbell fountain, colorful striped bazaar tents, and low cozy 2-story half-timbered red terracotta shopfronts (plus a small stone arch bridge linking a quiet left cliff garden terrace). "
    "(5) SUMMIT PEAK (+34m to +46m — Giant Windmill #1 Hero): "
    "Crowning the summit plateau is ONE COLOSSAL +46m 4-blade Windbell Great Windmill Tower (tall warm limestone-and-oak cylindrical tower with red conical roof and 4 huge ivory-and-oak canvas sails, with small brass windbells hanging ONLY underneath the stationary circular wooden gallery balcony around its upper tower waist — NEVER attached onto the spinning sail blades!), "
    "clearly dominating the skyline completely uncropped with generous sky above; tucked politely at +34m to its side stands ONE noticeably SMALLER modest single-roof red-tile Windbell Chapel (less than half the windmill's height, NEVER a huge twin-spire cathedral)."
)

# Shared locked architectural vocabulary for pure text-to-image eye-level views (`C2_02`, `C2_03`, `C2_04`)
C2_LOCKED_EYE_LEVEL_VOCAB = (
    "0.04m fine-grained handcrafted micro-voxel miniature JRPG diorama craft (like high-craft MagicaVoxel HD-2D scene — "
    "NOT coarse 1m Minecraft blocks, NOT smooth photorealism, NOT a tabletop display box), warm late-afternoon golden sunlight "
    "with crisp cool indigo-blue canyon shadows, lush billowing backlit sunlit white cumulus clouds and misty blue-green mountain peaks. "
    "SHARED TOWN LANDMARKS (keep exact architectural identity across every camera angle): "
    "- SUMMIT #1 HERO LANDMARK (+46m): ONE giant cylindrical white-cream plaster windmill tower with a conical red terracotta roof, "
    "four massive cream-canvas & oak wooden sails, and small brass windbells hanging ONLY underneath the stationary circular wooden gallery balcony around its upper tower waist (STRICTLY ZERO bells attached onto the spinning sail blades!). "
    "- SUMMIT SIDEKICK (+34m): ONE noticeably smaller, modest white-walled red-terracotta-roofed single-gable Windbell Chapel with a round oculus window and tiny bell turret tucked politely beside the giant windmill. "
    "- PLATEAU MAIN PIAZZA (+24m): Semicircular cobblestone bastion upper plaza with a tiered turquoise stone fountain, colorful conical & striped market tents (red, yellow, blue, green), and cozy low 2-story half-timbered terracotta shops. "
    "- MID-CLIFF HANGING TOWN (+8~18m): Ochre layered voxel sandstone cliff face with rock-cut arched dwellings, cantilevered timber boardwalks & wooden stilt balconies, colorful fluttering laundry clotheslines, zig-zag stone cliff staircases, exposed bare sunlit ochre sandstone cliff ribs, ONE foaming turquoise-white main cliff waterfall on the right cliff flank, and ONE tall timber cliff elevator tower strictly beside that waterfall. "
    "- VALLEY LOWER TOWN (0m): Turquoise canyon river harbor with stone quays, wooden dock stairs, 3 moored wooden sailboats, a low stone canal arch bridge, ONE single large turning wooden waterwheel grain mill, cozy dockside striped market stalls & warm glowing timber tavern windows. "
    "- OUTER CANYON: Golden terraced voxel wheatfields and alpine pine ridges on the opposite valley ridge, with a sweeping 4-arch stone bridge spanning at mid-cliff height (+12m) directly into the vaulted mid-cliff city gatehouse. "
    "STRICTLY ZERO UI, ZERO HUD, ZERO mini-map, ZERO text, ZERO labels, ZERO watermarks."
)

C2_SPECS: list[dict[str, Any]] = [
    {
        "id": "C2_01_aerial",
        "version": "C2",
        "view": "aerial",
        "model": MODEL,
        "ref_specs": [],
        "title_zh": "方案 C2 · 鸟瞰总图（四层连续峡谷风车山城 · 长桥直入崖壁中城）",
        "prompt": (
            f"{g1.VOXEL_COMMON_STYLE} "
            f"{OPEN_WORLD_CANYON_RULE} "
            f"{C2_LOCKED_LAYOUT} "
            "CAMERA: Elevated 3/4 wide open-air establishing aerial view looking across the entire sandstone mesa canyon town (top 28% shows bright blue sky, luminous backlit cumulus clouds, and hazy mountain peaks; keep the red roof tip and all four windmill sails 100% uncropped with plenty of sky margin above). "
            "CRITICAL VISUAL CHECK: Make the 0m riverside harbor & docks unmistakably rich and wide, make the +12m stone viaduct bridge enter CLEARLY AT HALF-HEIGHT of the cliff wall with dense cantilevered stilt houses, boardwalks, zig-zag stairs, clotheslines, bare golden cliff ribs, and the right-side main waterfall clearly filling the middle band below the high +24m bastion plaza, and crown the summit with the giant 4-blade windmill tower towering over a modest small chapel!"
        ),
    },
    {
        "id": "C2_02_cliff_walk",
        "version": "C2",
        "view": "cliff_walk",
        "model": MODEL,
        "ref_specs": [],
        "title_zh": "方案 C2 · 视平线 1：崖壁中城栈道（+12m 栈道同时看清上下两层城区）",
        "prompt": (
            f"{C2_LOCKED_EYE_LEVEL_VOCAB} "
            f"{OPEN_WORLD_CANYON_RULE} "
            "CAMERA (TRUE FIRST/THIRD-PERSON JRPG CLIFF BOARDWALK PERSPECTIVE — NOT AN AERIAL OVERVIEW, DO NOT SHOW A FULL DISTANT ISOLATED ISLAND): "
            "Human eye-level wide-angle camera standing right ON the long curving cantilevered timber boardwalk walkway bolted directly along the vertical ochre sandstone cliff face at +12m mid-cliff height! "
            "BOTH LOWER & UPPER TOWN TIERS VISIBLE IN ONE COHESIVE VIEW: "
            "(1) FOREGROUND & RIGHT SIDE (hugging main sandstone cliff): Warm oak-planked boardwalk supported by heavy diagonal timber struts, wooden railing with glowing amber lanterns, stacked wooden supply crates, flower boxes, rock-cut stone doorways & half-timbered stilt dwellings clinging beside us, colorful fluttering laundry clotheslines stretched overhead across the walkway, steep zig-zag stone cliff steps, glistening waterfall spray beside the timber cliff elevator tower, and tiny micro-voxel townsfolk walking the boardwalk. "
            "(2) LOOKING DOWN LEFT OVER THE BOARDWALK RAILING (lower-left third): Deep below drops the gorge directly onto the bustling 0m Valley Lower Town — stone river harbor quays with 3 moored wooden sailboats, stone canal arch bridge, ONE huge turning wooden waterwheel mill, striped dockside market tents, and turquoise canyon river! "
            "(3) MID-DISTANCE LEFT: Across the sunlit canyon gorge spans the 4-arch stone viaduct bridge arriving from terraced golden wheatfields directly into the vaulted +12m mid-cliff gatehouse ahead along our cliff corridor! "
            "(4) LOOKING UPWARD & SKYWARD (upper half): Above our boardwalk jut overhanging upper cliff houses, the +24m semicircular stone plaza wall eaves & colorful bazaar tents, and towering high into bright azure cumulus clouds rises the 100% UNCROPPED giant +46m 4-blade Windbell Windmill Tower beside the noticeably smaller modest red-roofed chapel!"
        ),
    },
    {
        "id": "C2_03_square",
        "version": "C2",
        "view": "square",
        "model": MODEL,
        "ref_specs": [],
        "title_zh": "方案 C2 · 视平线 2：台地主广场（+24m 阳光市集仰望完整巨轮风车与小圣堂）",
        "prompt": (
            f"{C2_LOCKED_EYE_LEVEL_VOCAB} "
            f"{OPEN_WORLD_CANYON_RULE} "
            "CAMERA (TRUE EYE-LEVEL WIDE-ANGLE JRPG STREET CAMERA STANDING INSIDE THE +24m SEMICIRCULAR MAIN PLAZA — NOT AN AERIAL OVERVIEW!): "
            "Wide 15-degree gentle upward camera stepped back near the outer cobblestone rim of the sunlit +24m semicircular Main Piazza, keeping foreground flagstones under 36% of frame while leaving at least 18% CLEAR BLUE SKY AND SUNLIT WHITE CUMULUS CLOUDS ABOVE THE HIGHEST POINT OF THE GIANT WINDMILL! "
            "SCENE & STRICT SCALE HIERARCHY: Right in front of us bustles the tiered turquoise-water brass windbell fountain ringed by vibrant red, yellow, blue and green conical & striped bazaar tents, stacked bread/fruit crates, potion carts, oak barrels, flower boxes, warm amber streetlamps, and charming tiny micro-voxel villagers. "
            "Low 2-story half-timbered terracotta shops border the plaza; through cliffside stone balustrade gaps on the left overlook terraced golden wheat hillsides, green pine canyon slopes, and misty distant peaks. "
            "Soaring squarely above the low cottage skyline — 100% UNCROPPED including its red conical roof cap and all four giant cream-canvas oak sails — stands the colossal +46m Windbell Great Windmill Tower (remember: small brass windbells hang ONLY under its stationary circular wooden gallery eaves, NEVER attached to the blades!), accompanied to its side by the noticeably smaller, modest red-tile chapel."
        ),
    },
    {
        "id": "C2_04_bridge_entry",
        "version": "C2",
        "view": "bridge_entry",
        "model": MODEL,
        "ref_specs": [],
        "title_zh": "方案 C2 · 视平线 3：长桥入中城（+12m 石拱大桥横跨河港直入崖壁中段城门）",
        "prompt": (
            f"{C2_LOCKED_EYE_LEVEL_VOCAB} "
            f"{OPEN_WORLD_CANYON_RULE} "
            "CAMERA (TRUE EYE-LEVEL JRPG BRIDGE APPROACH PERSPECTIVE STANDING ON THE +12m FOUR-ARCH STONE VIADUCT ROADWAY — NOT AN AERIAL VIEW!): "
            "Stand directly on the cobblestone roadway between the heavy carved stone parapets and glowing amber lanterns of the long stone bridge, looking straight ahead and gently upward toward the vaulted mid-cliff fortress gatehouse embedded squarely in the MIDDLE WAIST (+12m) of the giant layered sandstone cliff town! "
            "CRITICAL 4-TIER DEPTH VISIBLE FROM THE BRIDGE: "
            "(1) FOREGROUND BRIDGE DECK: Laden merchant wagons, grain sacks, oak barrels, fluttering banners, and micro-voxel travelers walking toward the mid-cliff gate, with terraced golden wheat hillsides framing behind/beside our ridge approach. "
            "(2) LOOKING DOWN LEFT & RIGHT BELOW THE BRIDGE PARAPET: Deep beneath the stone arches lies the busy 0m Valley Lower Town — stone river harbor quays with moored wooden boats, ONE single large turning wooden waterwheel mill (strictly only ONE waterwheel!), market stalls, and turquoise river. "
            "(3) MID-HEIGHT CLIFF TOWN AROUND & ABOVE THE GATEHOUSE: Noticeably rising BOTH beside and HIGH ABOVE the +12m stone gatehouse roof climb 2-3 dense tiers of rock-cut cliff houses, cantilevered timber stilt balconies, wooden boardwalks with fluttering laundry clotheslines, zig-zag cliff stairs, bold sculpted ochre bare rock ribs, and on the RIGHT cliff flank ONE foaming white cliff waterfall beside ONE tall wooden cliff elevator tower! "
            "(4) UPPER PLATEAU & SUMMIT SKYLINE: High overhead sit the +24m bastion plaza wall & colorful market tent roofs, crowned by the 100% UNCROPPED colossal +46m 4-blade Windbell Great Windmill Tower beside the noticeably smaller modest red-roofed chapel against bright blue clouds."
        ),
    },
    {
        "id": "C2_05_section",
        "version": "C2",
        "view": "section",
        "model": MODEL,
        "ref_specs": [
            (
                "C2_01_aerial",
                "MASTER ARCHITECTURAL BLUEPRINT (C2 AERIAL ABOVE) — Convert this EXACT 4-tier town cleanly into an orthographic vertical architectural cross-section elevation slice, keeping its +12m mid-height 4-arch stone bridge arriving into the mid-cliff gate, expanded 0m river harbor + single waterwheel mill, lush rhythmic +8~18m mid-cliff town + right-flank waterfall + SINGLE cliff elevator shaft on the right beside the waterfall, +24m upper plaza well ABOVE the bridge deck, and uncropped +46m giant windmill + smaller modest +34m chapel.",
            ),
        ],
        "title_zh": "方案 C2 · 垂直剖面结构图（0m河港磨坊→+12m长桥入崖壁中城→+24m广场→+46m巨风车）",
        "prompt": (
            f"{g1.SECTION_COMMON_STYLE} "
            "SEAMLESS CONTINUOUS STUDIO BACKDROP RULE: Use ONE smooth, edge-to-edge continuous soft sky-blue (#8E9BAE) transitioning gently down to warm light parchment-slate (#D9D2C4) backdrop spanning 100% cleanly from the left edge to the right edge of the frame — "
            "STRICTLY NO vertical beige split strip, NO hard vertical border edge, NO studio wall seam on the right side! Leave generous clean backdrop above the topmost windmill sail tip so the red roof & all sails are 100% uncropped. "
            "EXACT VERTICAL TIER PROPORTIONS (bottom to top): "
            "(1) Bottom 0m~22% height — 0m Valley Lower Town: turquoise river channel cutaway, stone quay with moored sailboat, ONE single turning waterwheel grain mill, and dockside cellar sheds; "
            "(2) Middle 22%~58% height — +12m Mid-Cliff Stone Bridge & +8~18m Hanging Cliff Town: the 4-arch stone viaduct arrives horizontally from the left hillside straight into the mid-cliff gatehouse at HALFWAY UP THE CLIFF (+12m); clearly stack rock-cut rooms, cantilevered stilt balconies, zig-zag cliff stairs, bare sandstone strata ribs, and on the RIGHT cliff flank the main foaming waterfall with ONLY ONE continuous vertical timber cliff elevator shaft running 0m -> +12m -> +24m right beside/right of that waterfall; "
            "(3) Upper-mid 58%~74% height — +24m Plateau Main Plaza & cozy 2-story shops clearly high ABOVE the +12m bridge; "
            "(4) Top 74%~94% height — smaller modest +34m chapel tucked beside the dominant +46m 4-blade Windbell Great Windmill Tower (gears sliced inside, full sails & conical roof tip completely uncropped). "
            "STRICTLY ZERO TEXT, ZERO LETTERS, ZERO NUMBERS, ZERO DIMENSION LINES anywhere inside the generated image."
        ),
    },
]


def _encode_ref_parts(spec: dict[str, Any]) -> list[dict[str, Any]]:
    ref_specs = spec.get("ref_specs") or []
    if not ref_specs:
        return [{"text": str(spec["prompt"])}]
    parts: list[dict[str, Any]] = []
    for ref_id, label in ref_specs:
        ref_path = OUT_DIR / f"{ref_id}.png"
        if not ref_path.exists():
            raise FileNotFoundError(f"Reference image missing for {spec['id']}: {ref_path}")
        parts.append({"text": label})
        parts.append({"inlineData": {"mimeType": "image/png", "data": g1._encode_ref_image_b64(ref_path)}})
    parts.append({"text": "NOW GENERATE THE TARGET IMAGE FOLLOWING ALL RULES ABOVE:\n\n" + str(spec["prompt"])})
    return parts


def generate_c2_one(
    spec: dict[str, Any],
    token: str,
    projects: list[str],
    force: bool,
    max_usd: float,
) -> dict[str, Any]:
    asset_id = str(spec["id"])
    out_path = OUT_DIR / f"{asset_id}.png"
    if out_path.exists() and not force:
        with Image.open(out_path) as im:
            w, h = im.size
        print(f"[SKIP] {out_path.name} already exists ({w}x{h})")
        return {"id": asset_id, "status": "SKIPPED", "path": str(out_path), "width": w, "height": h}

    spent = g1._current_spent_usd()
    if spent >= max_usd:
        raise RuntimeError(f"Budget guard triggered: spent ${spent:.4f} >= max ${max_usd:.2f}")

    model = str(spec["model"])
    parts = _encode_ref_parts(spec)
    ref_summary = "+".join(r[0] for r in (spec.get("ref_specs") or [])) or None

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
                    img_bytes, parse_err = g1._extract_image_bytes(data)
                    usage = data.get("usageMetadata") or {}
                    cost_info = g1.compute_cost_usd(model, usage)
                    if img_bytes is None:
                        g1._append_ledger_entry({
                            "timestamp": dt.datetime.now().isoformat(timespec="seconds"),
                            "asset_id": asset_id,
                            "model": model,
                            "project": proj,
                            "ref_id": ref_summary,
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
                        if force and out_path.exists():
                            g1._archive_if_exists(out_path)
                        final_img.save(out_path, format="PNG")

                    summary = g1._append_ledger_entry({
                        "timestamp": dt.datetime.now().isoformat(timespec="seconds"),
                        "asset_id": asset_id,
                        "title_zh": spec["title_zh"],
                        "model": model,
                        "project": proj,
                        "ref_id": ref_summary,
                        "status_code": 200,
                        "status": "OK",
                        "width": w,
                        "height": h,
                        "usageMetadata": usage,
                        **cost_info,
                    })
                    print(
                        f"[OK] {asset_id} ({w}x{h}) via {model} [{proj}] | "
                        f"call=${cost_info['estimated_cost_usd']:.4f} | total=${summary['total_estimated_cost_usd']:.4f}"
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

    g1._append_ledger_entry({
        "timestamp": dt.datetime.now().isoformat(timespec="seconds"),
        "asset_id": asset_id,
        "model": model,
        "project": ",".join(projects),
        "ref_id": ref_summary,
        "status": "FAILED",
        "error": last_err,
        "estimated_cost_usd": 0.0,
    })
    raise RuntimeError(f"Failed generating {asset_id}: {last_err}")


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate Round 20 C2 concept images via Vertex AI gemini-nano-banana-2.1.")
    parser.add_argument("--only", type=str, default="", help="Comma-separated asset ids")
    parser.add_argument("--force", action="store_true", help="Regenerate existing images (archives old to _trash)")
    parser.add_argument("--workers", type=int, default=2, help="Parallel worker count")
    parser.add_argument("--max-usd", type=float, default=5.00, help="Hard cumulative USD cap")
    args = parser.parse_args()

    token, quota_proj = g1.load_adc_token()
    env_proj = os.environ.get("GOOGLE_CLOUD_PROJECT", "").strip()
    projects = [p for p in dict.fromkeys([env_proj, quota_proj]) if p]
    if not projects:
        raise RuntimeError("No GCP project configured in GOOGLE_CLOUD_PROJECT or ADC quota_project_id")

    only_set = {x.strip() for x in args.only.split(",") if x.strip()}
    selected = [s for s in C2_SPECS if (not only_set or s["id"] in only_set)]
    if not selected:
        print("No matching asset ids.", file=sys.stderr)
        return 1

    phase1 = [s for s in selected if s["id"] == "C2_01_aerial"]
    phase2 = [s for s in selected if s["id"] != "C2_01_aerial"]

    for spec in phase1:
        generate_c2_one(spec, token, projects, force=args.force, max_usd=args.max_usd)

    if phase2:
        workers = max(1, min(args.workers, len(phase2)))
        with ThreadPoolExecutor(max_workers=workers) as pool:
            futs = [pool.submit(generate_c2_one, s, token, projects, args.force, args.max_usd) for s in phase2]
            for fut in as_completed(futs):
                fut.result()

    ledger = g1._read_ledger()
    print("[LEDGER SUMMARY]", ledger.get("summary", {}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
