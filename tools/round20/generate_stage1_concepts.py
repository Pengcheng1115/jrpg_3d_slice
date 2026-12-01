#!/usr/bin/env python3
"""Generate Round 20 Stage 1 Windbell Hamlet concept art via official Vertex AI REST API.

Strict project boundaries:
  - Uses ONLY Vertex AI `:generateContent` with ADC OAuth2 (`gemini-nano-banana-2.1`, latest GA image model).
  - NEVER touches Antigravity Flow, browser automation, or built-in `image-generator`.
  - NEVER passes commercial game screenshots (`美术标杆/`) as generation inputs.
  - Archives any overwritten PNGs to `_trash/round20_stage1_replaced/` (never deletes).
  - Logs exact token counts and official USD cost estimates per call in `api_cost_ledger.json`.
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
OUT_DIR = ROOT / "deliverables" / "round20_stage1_concepts"
TRASH_DIR = ROOT / "_trash" / "round20_stage1_replaced"
LEDGER_PATH = OUT_DIR / "api_cost_ledger.json"

MODEL_PRO_IMAGE = "gemini-3-pro-image"
MODEL_NANO_BANANA = "gemini-nano-banana-2.1"

# Official Vertex AI / Gemini API pricing per 1,000,000 tokens (USD)
PRICING_USD_PER_1M: dict[str, dict[str, float]] = {
    MODEL_PRO_IMAGE: {
        "input": 2.00,
        "text_output": 12.00,
        "image_output": 120.00,
        "default_image_tokens_2k": 1120.0,
    },
    MODEL_NANO_BANANA: {
        "input": 1.50,
        "text_output": 7.50,
        "image_output": 30.00,
        "default_image_tokens_2k": 1680.0,
    },
}

VOXEL_COMMON_STYLE = (
    "Ultra-detailed fine-grained 0.04m micro-voxel miniature diorama architectural concept art "
    "(crisp stepped micro-voxel geometry made of tiny volumetric bricks and bevelled voxel tiles, "
    "like high-density handcrafted MagicaVoxel HD-2D diorama craft, buildable inside a Godot voxel engine — "
    "NOT coarse 1-meter Minecraft blocks, NOT photorealistic smooth concrete). "
    "Original European fairytale windbell town palette: warm cream limestone plaster (#E6DAC2), "
    "sandstone ashlar walls (#B59B76), rich terracotta tiled roofs (#D9663B / #BD4C2E), oak & walnut half-timber beams (#8F5E36 / #643F27), "
    "brass gold windbells (#D7A94A), alpine forest pines (#2F5829 / #4E7D34), and luminous wind-cyan water & glazing (#7AD8D3 / #5C98C9). "
    "High density medieval fantasy street storytelling clutter: striped linen market awnings, stacked wooden supply crates, "
    "oak wine barrels, window flower boxes, hanging wrought-iron amber lanterns, swinging brass windbells, cloth banners, small cozy wooden cottages. "
    "Dramatic low-angle late afternoon golden sunlight casting crisp cool indigo-blue architectural shadows across 35% of surfaces "
    "with warm amber glow in windows and gentle volumetric light shafts. Clear azure sky with billowing sunlit cumulus clouds and distant blue peaks visible. "
    "STRICTLY ZERO UI, ZERO HUD, ZERO mini-map, ZERO text, ZERO labels, ZERO watermarks."
)

SECTION_COMMON_STYLE = (
    "Clean orthographic architectural vertical cross-section and elevation cutaway illustration rendered in the EXACT same "
    "fine-grained 0.04m micro-voxel miniature diorama style as the reference aerial image, presented cleanly against a soft neutral warm parchment-slate studio backdrop (#D9D2C4 -> #8E9BAE sky band at top). "
    "Shows crisp exposed stone cliff strata, stepped foundation masonry arches, exterior & interior staircases, stone skybridges, "
    "and cliffside mechanical timber elevator shaft connecting every vertical terrace cleanly up to the giant landmark tower. "
    "Sharp directional lighting cleanly separating sunlit facades from cool indigo shadow cuts. "
    "STRICTLY ZERO TEXT, ZERO LETTERS, ZERO NUMBERS, ZERO DIMENSION LINES, ZERO ARROWS, ZERO LABELS, ZERO WATERMARK anywhere in the image."
)

ASSET_SPECS: list[dict[str, Any]] = [
    # --- VERSION A: Wind-Sail Citadel / Mont-Saint-Michel Spiral Windmill Mountain Town ---
    {
        "id": "A_01_aerial",
        "version": "A",
        "view": "aerial",
        "model": MODEL_NANO_BANANA,
        "ref_id": None,
        "title_zh": "方案 A · 鸟瞰总图（风帆圣山 · 螺旋风车山城）",
        "prompt": (
            f"{VOXEL_COMMON_STYLE} "
            "CAMERA: Elevated 3/4 wide aerial establishing diorama shot showing the entire cone-shaped spiral mountain-town island inspired by Mont-Saint-Michel rising heroically toward sunlit cumulus clouds and distant coastal peaks (top 30% of frame shows vivid sky and distant horizon). "
            "LAYOUT: At 0m harbor sea level sit stone piers with docked wooden merchant boats and the southern arched gate; winding cobblestone lanes spiral upward through +8m vaulted market arcades and open bakery/forge courtyards; "
            "at +16m sits a broad sunlit cobblestone Main Windbell Fountain Piazza flanked by half-timbered tavern, guild hall, and low terracotta cottages; "
            "+26m cliffside stone sanctuary chapel terrace with arched skybridges and an exterior cliff-mounted timber-and-gear wind-lift tower linking tiers; "
            "crowning the peak at +42m stands a COLOSSAL Windbell Great Windmill Citadel whose monumental 18-meter oak-and-ivory canvas sails and hanging brass bell rings dominate the entire silhouette and remain visible from every district below."
        ),
    },
    {
        "id": "A_02_square",
        "version": "A",
        "view": "square",
        "model": MODEL_NANO_BANANA,
        "ref_id": "A_01_aerial",
        "title_zh": "方案 A · 视平线：主广场（+16m 喷泉市集仰望巨轮风车）",
        "prompt": (
            f"{VOXEL_COMMON_STYLE} "
            "CONSISTENCY: Match the exact colors, spiraling limestone mountain terraces, terracotta low cottages, and colossal Windbell Windmill Tower shown in the reference aerial view. "
            "CAMERA: Immersive eye-level / gentle 16-degree wide-angle FOV (55-degree human perspective) standing on the sunlit cobblestone +16m Main Fountain Piazza — "
            "foreground ground fills less than 40% of frame while 60% shows lively terraced architecture, stacked upper levels, rising arches, bright azure sky and puffy clouds! "
            "SCENE: In the plaza center stands a carved multi-tier cyan-water windbell fountain surrounded by busy colorful striped awnings, bread stalls, flower carts, barrels, benches, iron streetlamps, and charming tiny townsfolk silhouette dots. "
            "Dramatic low golden sunbeams pierce between tight cozy cottage roofs, illuminating stone steps ascending left and right while the colossal +42m Windbell Windmill Tower and giant white sails soar high above the low cottage sea in deep scale contrast."
        ),
    },
    {
        "id": "A_03_street",
        "version": "A",
        "view": "street",
        "model": MODEL_NANO_BANANA,
        "ref_id": "A_01_aerial",
        "title_zh": "方案 A · 视平线：主街（+8m 窄拱廊市集通往开阔广场）",
        "prompt": (
            f"{VOXEL_COMMON_STYLE} "
            "CONSISTENCY: Strictly matching the architecture, warm limestone/terracotta/oak palette, and colossal Windbell Windmill Citadel from the reference aerial image. "
            "CAMERA: Dramatic human eye-level (~12-degree upward tilt) inside the intimate narrow stepped cobblestone Bazaar Street (+8m vault arcade tier), looking down-axis along a compressed canyon of overhanging walnut-timber balconies toward the open sunlit +16m piazza ahead and clear sky above. "
            "SCALE CONTRAST & LONG SIGHTLINE: Tightly packed blacksmith anvil porch, warm bakery window glowing amber, dangling iron lanterns, colorful bunting strings, striped awnings, barrels and crates frame both sides of the alley in cool indigo shadow; "
            "far ahead the alley bursts open into sunlight at the wide central fountain square with terraced stairways rising up to the towering +42m Windbell Windmill sails high against blue clouds."
        ),
    },
    {
        "id": "A_04_overlook",
        "version": "A",
        "view": "overlook",
        "model": MODEL_NANO_BANANA,
        "ref_id": "A_01_aerial",
        "title_zh": "方案 A · 视平线：上层观景台（+26m 圣台远眺全城屋脊与海港）",
        "prompt": (
            f"{VOXEL_COMMON_STYLE} "
            "CONSISTENCY: Maintain exact visual continuity with the reference aerial diorama — spiraling terracotta town tiers below, colossal oak-and-canvas Windbell Windmill rising immediately beside the upper sanctuary terrace. "
            "CAMERA: Wide 18-degree gentle downward gaze mixed with sweeping horizontal vista from the +26m stone balustrade Cliff Sanctuary Overlook Terrace (plenty of sky and distant mountain bay visible across the upper 35% of frame). "
            "SCENE: Stone windbell shrine pillars, hanging brass chimes, warm glowing lanterns, and timber walkway balustrade frame the foreground cliff deck; "
            "below, cascading clusters of low red-terracotta cottages, arched stone skybridges, zig-zag steps, cliffside wooden wind-lift rails, sunlit harbor piers with tiny sailboats, and distant misty emerald hills stretch under golden volumetric sun shafts and crisp blue shadows."
        ),
    },
    {
        "id": "A_05_section",
        "version": "A",
        "view": "section",
        "model": MODEL_NANO_BANANA,
        "ref_id": "A_01_aerial",
        "title_zh": "方案 A · 垂直剖面结构图（0m→+42m 螺旋台阶/天桥/崖壁升降梯）",
        "prompt": (
            f"{SECTION_COMMON_STYLE} "
            "SUBJECT: Architectural cutaway elevation slice through the Spiral Windmill Mountain Town (Version A reference), cleanly ascending left-to-right across 5 unmistakable vertical tiers: "
            "(1) 0m Harbor quay & outer arched sea gate -> (2) +8m Vaulted arcade workshop avenue -> (3) +16m Broad central fountain square terrace -> "
            "(4) +26m Upper cliffside chapel terrace connected by two delicate stone arch skybridges -> (5) +42m Colossal Windbell Great Windmill Citadel with gigantic turning sails on the summit. "
            "Clearly depict the connecting zig-zag exterior stone stairways, interior archways, dual skybridges, and the cliff-side vertical oak mechanical wind-lift shaft rising straight beside the retaining cliff walls."
        ),
    },

    # --- VERSION B: Amphitheater Cliff Cascade / Positano Coastal Clock Spire Town ---
    {
        "id": "B_01_aerial",
        "version": "B",
        "view": "aerial",
        "model": MODEL_NANO_BANANA,
        "ref_id": None,
        "title_zh": "方案 B · 鸟瞰总图（悬崖叠瀑 · 波西塔诺海湾钟塔山城）",
        "prompt": (
            f"{VOXEL_COMMON_STYLE} "
            "OPEN-WORLD NATURAL ENVIRONMENT RULE: This MUST depict a real expansive outdoor coastal mountain landscape extending seamlessly to misty green mountain ridges and open ocean horizon under a vast natural azure sky — "
            "STRICTLY NO tabletop wooden base, NO dark gray studio room, NO museum display plinth, NO flat blue sky backdrop wall, NO board seams, and NO clouds casting shadows onto the sky! "
            "CAMERA: Elevated 3/4 wide open-air aerial view (like a real world coastal vista rendered in 0.04m fine micro-voxel geometry) overlooking a sweeping horseshoe Positano-style cliff amphitheater cascading down to a deep luminous teal-azure bay and boundless sea horizon (top 30% open sunlit sky, fluffy cumulus clouds, and distant coastal headlands). "
            "LAYOUT: At 0m sit crescent granite harbor quays, triple timber piers, cargo cranes and moored sailboats; cascading up the steep verdant limestone cliff face are tightly nested tiers of low cozy cottages in warm cream plaster, honey yellow, and terracotta tile roofs (+7m lower bazaar promenade); "
            "carved right through the town terraces is a stepped stone aqueduct feeding sparkling cyan cliff waterfalls cascading tier-by-tier into the harbor; "
            "at +15m opens a spacious cliffside terraced Main Plaza with timber vine pergolas and stone windbell fountain; +24m crowns an upper limestone cathedral & manor cliff ridge walk with a twin-track diagonal cliffside funicular lift in the center cliff; "
            "and anchored boldly on the outer right cliff edge amidst low 2-story cottages stands an ultra-tall slender +44m Golden Bell-Clock Spire with illuminated brass clock dials, bronze chime galleries, and a copper-gold spire completely uncropped below the sky."
        ),
    },
    {
        "id": "B_02_square",
        "version": "B",
        "view": "square",
        "model": MODEL_NANO_BANANA,
        "ref_id": "B_01_aerial",
        "title_zh": "方案 B · 视平线：主广场（+15m 悬崖露台广场仰望高耸金钟尖塔）",
        "prompt": (
            f"{VOXEL_COMMON_STYLE} "
            "OPEN SKY & LANDMARK TOPOLOGY RULE: Seamless natural outdoor azure sky extending to oceanic horizon — NO flat sky backdrop wall, NO studio seams, NO shadows cast onto sky! Match the exact spatial positions of the reference aerial view: left/center holds the upper cliff cathedral & diagonal funicular track, while the ultra-tall slender +44m Golden Bell-Clock Spire stands on the right-hand coastal cliff terrace. "
            "CAMERA: Wide-angle 15-degree human eye-level view standing on the stone flagstones of the west side of the +15m Cliff Terrace Main Plaza looking slightly eastward and upward across the bustling plaza toward the right-hand cliff +44m Golden Bell-Clock Spire, the shimmering harbor bay below, and vast natural cumulus sky (top 45% sky, clouds & distant headlands; spire tip completely uncropped). "
            "SCENE: Bustling windbell fountain terrace filled with timber market pergolas, red-and-cream striped awnings, citrus potted trees, stacked crates, bakery/tavern outdoor seating, glowing amber streetlamps, and a tumbling stone waterfall canal flowing past the plaza edge while tiny voxel villagers stroll."
        ),
    },
    {
        "id": "B_03_street",
        "version": "B",
        "view": "street",
        "model": MODEL_NANO_BANANA,
        "ref_id": "B_01_aerial",
        "title_zh": "方案 B · 视平线：主街（+7m 藤蔓石阶商巷穿出悬崖广场与钟塔）",
        "prompt": (
            f"{VOXEL_COMMON_STYLE} "
            "CONSISTENCY: Same pastel-cream/ochre cottages, warm terracotta roofs, vine pergolas, and slender Golden Bell-Clock Spire silhouette seen in the reference aerial image. "
            "CAMERA: Human eye-level view ascending a narrow shaded stepped cobblestone cliff lane at +7m, framed overhead by timber flower trellises and lush cascading vines, looking through cool indigo archway shadows straight out into the bright +15m Cliff Plaza and up to the sky-piercing Golden Bell-Clock Spire. "
            "SCENE: Rich artisan alley clutter — potter shelves, hanging copper kettles, woven baskets, stacked wine casks, hanging glowing lanterns, awnings — compressing the lane tightly before bursting open onto sunlit piazza tiles with a panoramic glimpse of sparkling azure harbor water and distant mountains."
        ),
    },
    {
        "id": "B_04_overlook",
        "version": "B",
        "view": "overlook",
        "model": MODEL_NANO_BANANA,
        "ref_id": "B_01_aerial",
        "title_zh": "方案 B · 视平线：上层观景台（+24m 崖顶长廊俯瞰层叠红瓦与双轨升降梯）",
        "prompt": (
            f"{VOXEL_COMMON_STYLE} "
            "GROUNDED UPPER CLIFF OVERLOOK RULE: Camera MUST stand solidly on the paved upper +24m Cathedral Cliff Promenade stone terrace on the high mountainside (NOT floating out over sea air!), looking DOWN and OUTWARD across the stepped terracotta town toward the bay and open sea horizon. NO tabletop diorama box, NO sky backdrop wall, NO board seams, NO cloud shadows on sky! "
            "CONSISTENCY: Match the coastal amphitheater roofs, cascading cliff aqueduct waterfall, central diagonal double-rail cliff funicular track, crescent harbor piers below, and the right-cliff +44m slender Golden Bell-Clock Spire from the reference aerial view (keep full spire pinnacle uncropped with breathing sky above!). "
            "CAMERA: Grounded 18-degree downward & far horizontal wide vista anchored at the +24m stone balustrade & ornate walnut arcade column beside a hanging brass windbell on the near cliff edge (upper 32% natural blue sky, white clouds & distant misty headland horizon). "
            "SCENE: Immediately below our stone railing cascade terracotta rooftops, stepped vine alleys, the stone aqueduct waterfall, the diagonal funicular track descending to harbor piers and sailboats, and across the lower cove rises the tall Golden Bell-Clock Spire bathed in warm late-afternoon light against cool cliff shadows."
        ),
    },
    {
        "id": "B_05_section",
        "version": "B",
        "view": "section",
        "model": MODEL_NANO_BANANA,
        "ref_id": "B_01_aerial",
        "title_zh": "方案 B · 垂直剖面结构图（0m海港→+44m金钟塔/斜坡升降梯/叠水石渠）",
        "prompt": (
            f"{SECTION_COMMON_STYLE} "
            "SUBJECT: Architectural cutaway elevation slice across the Positano Coastal Cliff Town (Version B reference), stepping dramatically down from a +24m upper cathedral bluff (left) across +15m mid plaza terrace and +7m stepped cliffside bazaar cottages down to 0m stone harbor pier & moored sailboat (right). "
            "Clearly depict the ultra-tall slender +44m Golden Bell-Clock Spire anchored in bedrock amidst low terracotta roofs, the stepped aqueduct waterfall channel dropping cliff by cliff, winding stone staircases between terraces, and the diagonal cable/gear inclined cliff lift running down beside the tiers."
        ),
    },

    # --- VERSION C: Sky-Bridge Isolated Mesa / Civita di Bagnoregio Viaduct Citadel + Twin-Spire Cathedral ---
    {
        "id": "C_01_aerial",
        "version": "C",
        "view": "aerial",
        "model": MODEL_NANO_BANANA,
        "ref_id": None,
        "title_zh": "方案 C · 鸟瞰总图（云桥孤峰 · 白露里治奥天桥城与双尖塔圣堂）",
        "prompt": (
            f"{VOXEL_COMMON_STYLE} "
            "CAMERA: Elevated 3/4 wide aerial miniature diorama showcasing a breathtaking Civita-di-Bagnoregio-inspired citadel perched atop a sheer stratified golden-limestone rock mesa surrounded by mist-filled emerald canyons, forest waterfalls, and sunlit wheat terraces below (upper 32% reveals bright sky, clouds & distant peaks). "
            "LAYOUT: At 0m canyon valley floor sits a caravan camp with spinning wooden waterwheel mill; climbing up from a tall ridge is a sweeping +10m multi-arch stone Sky-Bridge Viaduct spanning open air into an arched fortress city gate; "
            "beyond the gate climb tight dense half-timbered bazaar lanes (+16m) up to a sunlit circular Sunstone Central Plaza (+24m) bordered by cozy cottages and bustling market tents; "
            "an upper sanctuary terrace (+34m) with skybridge gardens leads to the crowning monument: a monumental 48m Twin-Spire Windbell Grand Cathedral (+48m) with flying stone buttresses, glowing stained-glass rose window, and tall brass windbell twin spires soaring above low clustered roofs."
        ),
    },
    {
        "id": "C_02_square",
        "version": "C",
        "view": "square",
        "model": MODEL_NANO_BANANA,
        "ref_id": "C_01_aerial",
        "title_zh": "方案 C · 视平线：主广场（+24m 太阳石广场仰望 48m 双尖塔圣堂）",
        "prompt": (
            f"{VOXEL_COMMON_STYLE} "
            "CONSISTENCY: Strictly matching the sandstone mesa citadel, warm cream plaster & oak cottages, circular stone piazza, and colossal 48m Twin-Spire Cathedral of the reference aerial view. "
            "CAMERA: Low-angle 14-degree wide-angle FOV view from the +24m Sunstone Main Piazza looking slightly upward across colorful market bustle directly toward the colossal Twin-Spire Grand Cathedral dominating the sky above low 2-story roofs (azure sky, sunlit clouds & canyon vistas visible). "
            "SCENE: Around a stepped octagonal windbell fountain sit vibrant striped guild/merchant tents, stacked supply chests, bakery & potion carts, iron streetlamps, stone flower boxes, and cozy tavern gables in cool indigo shadow; "
            "dramatic low sunbeams stream past canyon archways lighting golden banner flags while the colossal +48m Twin-Spire Cathedral rises majestically overhead."
        ),
    },
    {
        "id": "C_03_street",
        "version": "C",
        "view": "street",
        "model": MODEL_NANO_BANANA,
        "ref_id": "C_01_aerial",
        "title_zh": "方案 C · 视平线：主街（+10m/+16m 石拱天桥门洞步入市集望见高塔）",
        "prompt": (
            f"{VOXEL_COMMON_STYLE} "
            "CONSISTENCY: Match the multi-arch stone viaduct entry bridge, limestone cliff gatehouse, warm half-timbered lanes, and soaring 48m Twin-Spire Cathedral seen in the reference aerial image. "
            "CAMERA: Eye-level perspective approaching along the stone viaduct bridge parapet through the vaulted city gate archway into a tight rising bazaar lane (+16m), looking forward and upward so the narrow canyon of shops opens into the sunlit +24m square beneath the monumental Twin-Spire Cathedral towers. "
            "SCENE: Heavy carved stone parapets with hanging windbell lanterns, waiting caravan wagons, stacked grain sacks & barrels, glowing smithy sparks under stone arches, hanging merchant signs, and cool deep bridge shadows contrasting brilliantly against sunlit plaza tiers and clouds beyond."
        ),
    },
    {
        "id": "C_04_overlook",
        "version": "C",
        "view": "overlook",
        "model": MODEL_NANO_BANANA,
        "ref_id": "C_01_aerial",
        "title_zh": "方案 C · 视平线：上层观景台（+34m 悬崖圣台俯瞰凌空石拱大桥与山谷）",
        "prompt": (
            f"{VOXEL_COMMON_STYLE} "
            "CONSISTENCY: Match the mesa cliff plateau, clustered terracotta citadel roofs, sweeping multi-arch stone viaduct bridge across the green chasm, valley waterwheel mill at 0m, and towering +48m Cathedral flank from the reference aerial diorama. "
            "CAMERA: Wide human eye-level / 18-degree overlook view from the +34m Cliff Cathedral Sanctuary Terrace balustrade looking out across terraced town rooftops, down onto the soaring +10m multi-arch viaduct bridge spanning sunlit valley mist, and toward layered blue mountains under high cumulus clouds. "
            "SCENE: Ornate cathedral flying-buttress walkway and cliffside brass windbell shrine frame the side; exterior timber-framed cliff elevator structure clings visually below near the gate bluff as golden afternoon light rays sweep across deep valley shadows."
        ),
    },
    {
        "id": "C_05_section",
        "version": "C",
        "view": "section",
        "model": MODEL_NANO_BANANA,
        "ref_id": "C_01_aerial",
        "title_zh": "方案 C · 垂直剖面结构图（0m峡谷→+10m凌空天桥→+48m孤峰双塔）",
        "prompt": (
            f"{SECTION_COMMON_STYLE} "
            "SUBJECT: Architectural cutaway elevation slice across the Isolated Mesa Viaduct Citadel (Version C reference), showing left-to-right: "
            "(1) 0m Valley caravan camp & mill by stream -> sweeping high +10m multi-arch Stone Sky-Bridge Viaduct spanning open gorge air -> "
            "(2) Sheer cliff bluff with exterior vertical wood-and-iron mechanical lift shaft & vaulted cliff stairs climbing into +16m terraced market lane -> "
            "(3) +24m Broad Sunstone Central Plaza -> (4) +34m Upper overlook terrace -> (5) +48m Twin-Spire Windbell Cathedral rising high above clustered cottages."
        ),
    },

    # --- HAND-PAINTED MOOD PIECE (1 Image for Atmosphere & Lighting Anchor Only) ---
    {
        "id": "mood_01_handpainted_atmosphere",
        "version": "MOOD",
        "view": "atmosphere",
        "model": MODEL_NANO_BANANA,
        "ref_id": None,
        "title_zh": "手绘氛围定调图（经典 JRPG 光束/暖光冷影/抬头天光氛围锚）",
        "prompt": (
            "Lush painterly classical JRPG hand-painted pre-rendered concept art illustration (traditional gouache, oil glaze brushwork, nostalgic warm storybook atmosphere like classic golden-age European fairytale console RPGs — NOT blocky voxel bricks, strictly 2D painterly atmosphere benchmark for lighting and mood only). "
            "CAMERA: Wide 16-degree human-scale view across an elevated cliffside fairytale windbell square looking upward past crooked half-timbered red-tile cottages, vaulted stone archways, glowing bakery windows, and hanging windbells toward a towering distant windbell spire silhouette against luminous turquoise-to-azure clouds. "
            "LIGHTING & STORYTELLING MOOD: Dramatic low-angle golden sunset sunbeams cutting diagonally across deep cool indigo-violet cobblestone shadows; radiant warm amber iron streetlamps and stained glass glow; dense inviting market details (crates, flowerpots, striped awnings, stone fountain mist sparkles, distant mountain valley haze). "
            "STRICTLY ZERO UI, ZERO HUD, ZERO text, ZERO watermarks."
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
        for e in ok_entries:
            m = str(e.get("model", ""))
            c = float(e.get("estimated_cost_usd", 0.0) or 0.0)
            total_usd += c
            bm = by_model.setdefault(m, {"calls": 0, "estimated_cost_usd": 0.0})
            bm["calls"] += 1
            bm["estimated_cost_usd"] = round(bm["estimated_cost_usd"] + c, 6)
        ledger["summary"] = {
            "updated_at": dt.datetime.now().isoformat(timespec="seconds"),
            "total_calls": len(entries),
            "successful_calls": len(ok_entries),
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
    print(f"[ARCHIVE] Moved old {path.name} -> {dst.relative_to(ROOT)}")


def _encode_ref_image_b64(ref_path: pathlib.Path, max_side: int = 1536) -> str:
    with Image.open(ref_path) as raw:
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

    model = str(spec["model"])
    parts: list[dict[str, Any]] = []
    ref_id = spec.get("ref_id")
    if ref_id:
        ref_path = OUT_DIR / f"{ref_id}.png"
        if not ref_path.exists():
            raise FileNotFoundError(f"Reference image missing for {asset_id}: {ref_path}")
        parts.append({"inlineData": {"mimeType": "image/png", "data": _encode_ref_image_b64(ref_path)}})
        parts.append({"text": "ARCHITECTURAL REFERENCE VIEW ABOVE — match its exact town layout, terrain colors, building style, and colossal landmark silhouette cleanly from the requested new camera angle:\n\n" + str(spec["prompt"])})
    else:
        parts.append({"text": str(spec["prompt"])})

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
            for attempt, delay in enumerate([10, 20, 40, 0]):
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
                        if force and out_path.exists():
                            _archive_if_exists(out_path)
                        final_img.save(out_path, format="PNG")

                    summary = _append_ledger_entry({
                        "timestamp": dt.datetime.now().isoformat(timespec="seconds"),
                        "asset_id": asset_id,
                        "title_zh": spec["title_zh"],
                        "model": model,
                        "project": proj,
                        "ref_id": ref_id,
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
    parser = argparse.ArgumentParser(description="Generate Round 20 Stage 1 concept art via Vertex AI.")
    parser.add_argument("--only", type=str, default="", help="Comma-separated asset ids (e.g. A_01_aerial,A_02_square)")
    parser.add_argument("--force", action="store_true", help="Regenerate existing images (archives old images to _trash)")
    parser.add_argument("--workers", type=int, default=2, help="Parallel worker count for non-aerial views")
    parser.add_argument("--max-usd", type=float, default=5.00, help="Hard USD cap before stopping")
    parser.add_argument("--probe", action="store_true", help="Run free :countTokens check without generating")
    args = parser.parse_args()

    token, quota_proj = load_adc_token()
    env_proj = os.environ.get("GOOGLE_CLOUD_PROJECT", "").strip()
    projects = [p for p in dict.fromkeys([env_proj, quota_proj]) if p]
    if not projects:
        raise RuntimeError("No GCP project configured in GOOGLE_CLOUD_PROJECT or ADC quota_project_id")

    if args.probe:
        for proj in projects:
            for m in (MODEL_PRO_IMAGE, MODEL_NANO_BANANA):
                u = f"https://aiplatform.googleapis.com/v1/projects/{proj}/locations/global/publishers/google/models/{m}:countTokens"
                r = requests.post(
                    u,
                    headers={"Authorization": f"Bearer {token}", "x-goog-user-project": proj},
                    json={"contents": [{"role": "user", "parts": [{"text": "probe"}]}]},
                    timeout=15,
                )
                print(f"[PROBE] {proj} {m} -> {r.status_code}")
        return 0

    only_set = {x.strip() for x in args.only.split(",") if x.strip()}
    selected = [s for s in ASSET_SPECS if (not only_set or s["id"] in only_set)]
    if not selected:
        print("No matching asset ids.", file=sys.stderr)
        return 1

    # Stage 1: standalone anchors first (no ref_id), Stage 2: view angles referencing each version's aerial
    phase1 = [s for s in selected if not s.get("ref_id")]
    phase2 = [s for s in selected if s.get("ref_id")]

    if phase1:
        p1_workers = max(1, min(args.workers, len(phase1)))
        with ThreadPoolExecutor(max_workers=p1_workers) as pool:
            futs = [pool.submit(generate_one, s, token, projects, args.force, args.max_usd) for s in phase1]
            for fut in as_completed(futs):
                fut.result()

    if phase2:
        workers = max(1, min(args.workers, len(phase2)))
        with ThreadPoolExecutor(max_workers=workers) as pool:
            futs = [pool.submit(generate_one, s, token, projects, args.force, args.max_usd) for s in phase2]
            for fut in as_completed(futs):
                fut.result()

    ledger = _read_ledger()
    print("[LEDGER SUMMARY]", json.dumps(ledger.get("summary", {}), ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
