#!/usr/bin/env python3
"""Generate Round 22 Tavern Interior Concepts (2x 16:9 2K) & Route B Props Concepts (16x 1:1 2K) via Vertex AI.

Strictly uses official Vertex AI REST API (`gemini-nano-banana-2.1`, ADC OAuth2).
NEVER uses Flow, browser automation, built-in `image-generator`, or commercial images from `美术标杆/`.
Logs every API call and USD cost estimate to `deliverables/round22/api_cost_ledger_r22.json`.

Outputs:
  - A (2x 16:9 2K): deliverables/round22/tavern_concepts/tavern_{1f,2f}_concept.png
  - B (8x 1:1 2K):  deliverables/round22/tavern_props_concepts/r22_tav_*.png
  - C (8x 1:1 2K):  deliverables/round22/plaza_props_concepts/r22_plaza_*.png
  - Previews:       tavern_concepts_preview.png (+ grid previews for visual check)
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
from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
DELIV_R22 = ROOT / "deliverables" / "round22"
TAVERN_CONCEPT_DIR = DELIV_R22 / "tavern_concepts"
TAVERN_PROPS_DIR = DELIV_R22 / "tavern_props_concepts"
PLAZA_PROPS_DIR = DELIV_R22 / "plaza_props_concepts"
AUDIT_DIR = DELIV_R22 / "route_b_visual_audit"
TRASH_DIR = ROOT / "_trash" / "round22_concepts_replaced"
LEDGER_PATH = DELIV_R22 / "api_cost_ledger_r22.json"

FONT_REG = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf"
FONT_MED = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"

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

TAVERN_DIORAMA_STYLE = (
    "Ultra-detailed fine-grained 0.04m micro-voxel miniature JRPG architectural interior diorama cutaway illustration "
    "(crisp stepped micro-voxel volumetric craft like handcrafted MagicaVoxel HD-2D diorama, matching Windbell Hamlet's warm European fairytale palette: "
    "warm cream limestone plaster #E6DAC2, warm oak wood #B88450/#8F5E36, rich dark walnut beams #643F27, burnt terracotta accents #D9663B, "
    "burnished brass gold #D7A94A, warm hearth amber glow, and subtle cool indigo shadow contrast). "
    "3/4 elevated architectural cutaway diorama view against a soft warm parchment-stone studio mist backdrop (#9C9183) with clean dark walnut section-cut borders. "
    "Warm late-afternoon golden sunbeams streaming through leaded amber windows alongside cozy hearth and lantern point-lighting. "
    "STRICTLY ZERO UI, ZERO HUD, ZERO text, ZERO letters, ZERO numbers, ZERO watermarks."
)

SOLID_ARCH_BG_RULE = (
    "SINGLE ISOLATED 3D GAME PROP / FURNITURE TURNTABLE REFERENCE ON A 100% PURE FLAT SOLID WHITE (#FFFFFF) STUDIO BACKGROUND: "
    "NO floor plane, NO floor slab extending outward, NO cast ground shadow, NO grass patches, NO background walls, NO horizon, NO vignette, NO frame border, "
    "STRICTLY ZERO text, ZERO letters, ZERO numbers, ZERO watermarks, ZERO UI! "
    "Show a clear 3/4 eye-level front-left view (angled ~28 degrees front-left so both front face and side depth are clearly readable) resting squarely on a clean flat horizontal bottom plane. "
    "Leave at least 10% pure solid white (#FFFFFF) margin cleanly around ALL FOUR SIDES so the entire silhouette fits 100% inside the frame. "
    "Crafted in charming European fairytale micro-voxel / chunky hand-painted JRPG storybook style matching Windbell Hamlet C2_03 warm palette "
    "(warm oak #B88450/#8F5E36, dark walnut #643F27, warm sandstone #B59B76, cream plaster #E6DAC2, terracotta #D9663B/#BD4C2E, brass gold #D7A94A, wind-cyan #7AD8D3/#3FA89A). "
    "ALL structural parts, legs, railings, shelves, handles, and tabletop items MUST be thick, chunky, solid cohesive geometry firmly connected together "
    "(STRICTLY NO detached floating parts, NO hanging thin wires, NO thin ropes or chains, NO paper-thin planes, NO transparent glass sheets). "
    "Clean even soft studio lighting with gentle form definition and NO harsh pitch-black cast shadows so Hunyuan3D-2.1 reconstructs cleanly."
)

ASSET_SPECS: list[dict[str, Any]] = [
    # =========================================================================
    # A. Tavern Interior 2D Concept Art (2x 16:9, 2K)
    # =========================================================================
    {
        "id": "tavern_1f_concept",
        "category": "tavern_concept",
        "out_dir": TAVERN_CONCEPT_DIR,
        "out_file": "tavern_1f_concept.png",
        "aspect": "16:9",
        "title_zh": "晨风酒馆 1F 一楼大厅概念图",
        "prompt": (
            f"{TAVERN_DIORAMA_STYLE} "
            "SUBJECT: Ground floor (1F) main tavern hall of Windbell Tavern & Inn seen in a clear 3/4 cutaway diorama view (front & near-right cutaway walls cleanly sliced low so the entire cozy interior layout is readable). "
            "Key landmarks clearly visible inside: "
            "(1) Along the back-center stands a carved oak tavern bar counter topped with an oak beer keg with brass tap, wooden tankards, and a glowing warm lantern, backed by a tall oak bottle & ceramic jug display shelf against the back wall; "
            "(2) On the left stone hearth wall glows a chunky warm sandstone & carved oak fireplace with bright crackling orange log fire, cast-iron stew pot, and glowing embers; "
            "(3) In the left/center dining zone sit two sturdy rustic oak banquet tables with attached wooden benches, laid with ceramic plates, crusty bread loaves, and wooden mugs over a warm crimson-and-gold woven rug; "
            "(4) Near the bar/cellar corner sit stacked brass-hooped oak wine barrels on a 3-tier wooden barrel rack; "
            "(5) Along the right/rear-right side rises a wide, sturdy carved oak-and-walnut wooden staircase with thick solid timber handrails leading cleanly up toward the 2F mezzanine landing; "
            "(6) Overhead hang warm brass chandeliers/lanterns casting golden pools of light, while warm late-afternoon sunlight pours cleanly through mullioned timber-framed leaded glass windows along the walls."
        ),
    },
    {
        "id": "tavern_2f_concept",
        "category": "tavern_concept",
        "out_dir": TAVERN_CONCEPT_DIR,
        "out_file": "tavern_2f_concept.png",
        "aspect": "16:9",
        "title_zh": "晨风酒馆 2F 二楼阁楼客房与走廊概念图",
        "prompt": (
            f"{TAVERN_DIORAMA_STYLE} "
            "SUBJECT: Second floor (2F) cozy loft guestrooms and overlooking mezzanine gallery of Windbell Tavern & Inn seen in a clear 3/4 cutaway diorama view (front & near walls cut low to reveal rooms and balcony gallery). "
            "Key landmarks clearly visible inside: "
            "(1) On the right/rear-right sits the top arrival landing of the sturdy oak staircase coming up from 1F, bordered by a carved wooden balustrade gallery railing overlooking the warm sunlit 1F tavern hall below; "
            "(2) Cozy timber-partitioned loft guestrooms furnished with charming fairytale oak wooden beds dressed in warm terracotta-red & cream plaid/floral quilted bedding with plump cream pillows and warm rugs; "
            "(3) Beside the beds stand carved oak bedside writing desks/nightstands holding brass candlesticks with warm glowing candles and open parchment ledgers; "
            "(4) Against the walls stand carved oak wardrobes paired with brass-bound wooden travel chests; "
            "(5) Exposed dark-walnut loft ceiling beams/trusses along the upper rim and warm golden afternoon daylight streaming warmly through charming leaded-glass dormer/gable windows."
        ),
    },

    # =========================================================================
    # B. Tavern Route B Furniture Props (8x 1:1, 2K, Pure #FFFFFF studio)
    # =========================================================================
    {
        "id": "r22_tav_bar_counter",
        "category": "tavern_prop",
        "out_dir": TAVERN_PROPS_DIR,
        "out_file": "r22_tav_bar_counter.png",
        "aspect": "1:1",
        "title_zh": "酒馆 01 · 橡木雕刻吧台",
        "prompt": (
            f"{SOLID_ARCH_BG_RULE} "
            "SUBJECT: A cozy fairytale carved oak tavern bar counter (rectangular front-facing tavern counter ~3.2m wide proportions): "
            "thick dark-walnut timber base plinth, paneled warm-oak front cabinet face with carved wooden pilasters and a sturdy thick overhanging oak countertop slab. "
            "Resting solidly and flush on top of the counter: one stout brass-hooped oak beer barrel keg lying horizontally on a thick wooden cradle with a chunky brass tap spout, "
            "two chunky wooden beer tankard mugs, a ceramic pitcher, and one stout thick-framed brass-and-amber tabletop lantern sitting firmly on the counter surface."
        ),
    },
    {
        "id": "r22_tav_barrel_rack",
        "category": "tavern_prop",
        "out_dir": TAVERN_PROPS_DIR,
        "out_file": "r22_tav_barrel_rack.png",
        "aspect": "1:1",
        "title_zh": "酒馆 02 · 三层橡木酒桶架",
        "prompt": (
            f"{SOLID_ARCH_BG_RULE} "
            "SUBJECT: A compact 3-tier heavy timber tavern wine-barrel rack stacked solidly with chunky brass-hooped oak wine casks: "
            "thick dark-walnut vertical frame posts and solid horizontal cradle beams resting firmly on the ground, holding 3 horizontal rows (bottom, middle, top) of stout, round, wood-stave oak barrels bound with chunky burnished brass hoops and round wooden tap bungs facing forward."
        ),
    },
    {
        "id": "r22_tav_banquet_table",
        "category": "tavern_prop",
        "out_dir": TAVERN_PROPS_DIR,
        "out_file": "r22_tav_banquet_table.png",
        "aspect": "1:1",
        "title_zh": "酒馆 03 · 乡村橡木长餐桌配长椅",
        "prompt": (
            f"{SOLID_ARCH_BG_RULE} "
            "SUBJECT: A rustic European fairytale oak tavern banquet dining table with two fixed wooden benches attached along front and back sides as ONE solid cohesive wooden furniture unit: "
            "thick carved oak tabletop supported by chunky trestle legs joined at the bottom by stout horizontal oak floor stretcher rails connecting directly to the two fixed long wooden benches on either side. "
            "Resting solidly on the tabletop: two chunky glazed ceramic dinner plates, a golden crusty loaf of bread on a wooden trencher board, and three chunky wooden beer mugs."
        ),
    },
    {
        "id": "r22_tav_fireplace",
        "category": "tavern_prop",
        "out_dir": TAVERN_PROPS_DIR,
        "out_file": "r22_tav_fireplace.png",
        "aspect": "1:1",
        "title_zh": "酒馆 04 · 暖砂岩石砌壁炉与炖锅",
        "prompt": (
            f"{SOLID_ARCH_BG_RULE} "
            "SUBJECT: A thick, chunky, self-contained warm-sandstone masonry tavern hearth fireplace with a carved dark-oak mantelpiece and tapering stone chimney hood: "
            "solid stepped stone hearth slab at the bottom, thick arched sandstone surround framing a softly illuminated glowing firebox (warm orange-amber sculpted stylized flame cluster over stacked firewood logs and glowing embers — NO pitch-black cave), "
            "holding a chunky matte cast-iron stew cauldron resting solidly on a low thick stone/iron hearth stand inside the opening, plus a chunky carved oak mantel shelf displaying ceramic mugs and plates."
        ),
    },
    {
        "id": "r22_tav_bottle_shelf",
        "category": "tavern_prop",
        "out_dir": TAVERN_PROPS_DIR,
        "out_file": "r22_tav_bottle_shelf.png",
        "aspect": "1:1",
        "title_zh": "酒馆 05 · 高大橡木后吧酒瓶陈列柜",
        "prompt": (
            f"{SOLID_ARCH_BG_RULE} "
            "SUBJECT: A tall, sturdy carved oak back-bar tavern bottle and crockery display cabinet with solid wooden back panel and lower cupboard doors: "
            "chunky dark-walnut side pillars and decorative arched top cornice, thick horizontal wooden shelves filled neatly with chunky opaque painted ceramic wine bottles (amber, forest-green, cobalt-teal, terracotta glazes), fat stoneware jugs, wooden tankards, and small stacked casks resting solidly on the shelves (NO transparent glass)."
        ),
    },
    {
        "id": "r22_tav_guest_bed",
        "category": "tavern_prop",
        "out_dir": TAVERN_PROPS_DIR,
        "out_file": "r22_tav_guest_bed.png",
        "aspect": "1:1",
        "title_zh": "酒馆 06 · 温馨橡木旅馆床铺",
        "prompt": (
            f"{SOLID_ARCH_BG_RULE} "
            "SUBJECT: A cozy European fairytale carved oak wooden inn guest bed resting solidly on four chunky turned timber bedposts and a thick solid wood frame: "
            "scalloped carved oak headboard and footboard, plump sculpted cream-white feather mattress and two fluffy cream pillows, dressed with a thick tucked-in warm terracotta-red and honey-cream checkered/floral patterned quilt blanket draping neatly over the mattress sides."
        ),
    },
    {
        "id": "r22_tav_nightstand_desk",
        "category": "tavern_prop",
        "out_dir": TAVERN_PROPS_DIR,
        "out_file": "r22_tav_nightstand_desk.png",
        "aspect": "1:1",
        "title_zh": "酒馆 07 · 橡木写字台与烛台账本",
        "prompt": (
            f"{SOLID_ARCH_BG_RULE} "
            "SUBJECT: A sturdy carved oak inn writing desk / bedside nightstand cabinet with chunky square timber legs, carved brass-knobbed drawer front, and lower wooden shelf: "
            "resting solidly and flat on the tabletop sit an open thick cream-parchment ledger book with leather binding, a chunky ceramic inkwell with stubby quill pen, and a stout solid brass candlestick holding a thick cream wax candle with a compact sculpted warm-amber flame tip."
        ),
    },
    {
        "id": "r22_tav_wardrobe_chest",
        "category": "tavern_prop",
        "out_dir": TAVERN_PROPS_DIR,
        "out_file": "r22_tav_wardrobe_chest.png",
        "aspect": "1:1",
        "title_zh": "酒馆 08 · 雕刻橡木衣柜与旅行箱",
        "prompt": (
            f"{SOLID_ARCH_BG_RULE} "
            "SUBJECT: A cohesive side-by-side inn bedroom furniture duo resting solidly at the same ground level: "
            "on the left, a tall chunky carved oak double-door wardrobe armoire with stepped crown molding, recessed wooden door panels, brass handles, and sturdy short block feet; "
            "tucked right alongside its right flank stands a chunky curved-lid oak travel trunk chest bound with thick burnished brass straps, corner brackets, and a brass front clasp."
        ),
    },

    # =========================================================================
    # C. +24m Main Plaza Route B Props (8x 1:1, 2K, Pure #FFFFFF studio, C2_03 style)
    # =========================================================================
    {
        "id": "r22_plaza_stall_conical",
        "category": "plaza_prop",
        "out_dir": PLAZA_PROPS_DIR,
        "out_file": "r22_plaza_stall_conical.png",
        "aspect": "1:1",
        "title_zh": "广场 01 · C2_03 四色圆锥彩棚集市大摊",
        "prompt": (
            f"{SOLID_ARCH_BG_RULE} "
            "SUBJECT: A festive fairytale octagonal/square conical market pavilion stall strictly matching the signature C2_03 Windbell Hamlet plaza tent: "
            "crowned by a bold, thick, scalloped conical fabric canopy roof divided cleanly into vivid alternating radial wedges of crimson-terracotta red (#D63E2E), sunflower gold (#EBB828), wind-teal cyan (#2E9E8E), and warm cream (#F2E6CC) with a chunky brass finial tip. "
            "The canopy is supported cleanly by 4 thick, sturdy square dark-oak corner posts anchored firmly down to ground level with wide open airy space between the posts (NO solid enclosing wall panels around the sides). "
            "Inside/at the front-center stands a sturdy thick-plank wooden market display counter brimming with chunky wooden crates packed with bright red & green apples, golden cheese wheels, terracotta jars, and folded colorful cloth bolts."
        ),
    },
    {
        "id": "r22_plaza_stall_striped_item",
        "category": "plaza_prop",
        "out_dir": PLAZA_PROPS_DIR,
        "out_file": "r22_plaza_stall_striped_item.png",
        "aspect": "1:1",
        "title_zh": "广场 02 · 红白条纹杂货道具摊",
        "prompt": (
            f"{SOLID_ARCH_BG_RULE} "
            "SUBJECT: A charming European fairytale wooden general-goods & apothecary market stall matching C2_03 plaza style: "
            "featuring a sturdy open-sided timber frame with 4 thick square carved oak corner posts topped by a chunky pitched awning roof with bold thick crimson-red (#C73B35) and warm-cream (#F2E6CC) alternating stripes and scalloped front valance. "
            "Keep the space between the 4 corner posts open and airy above the wooden counter. "
            "Inside stands a detailed oak timber counter display packed neatly with golden crusty honey-bread loaves, chunky tied green herb bundles, glazed terracotta & teal ceramic potion flasks, and woven fruit baskets."
        ),
    },
    {
        "id": "r22_plaza_stall_weapon",
        "category": "plaza_prop",
        "out_dir": PLAZA_PROPS_DIR,
        "out_file": "r22_plaza_stall_weapon.png",
        "aspect": "1:1",
        "title_zh": "广场 03 · 青绿米白条纹武器防具摊",
        "prompt": (
            f"{SOLID_ARCH_BG_RULE} "
            "SUBJECT: A sturdy fairytale wooden blacksmith & armor market stall matching C2_03 plaza style: "
            "built with 4 thick chunky dark-oak corner posts supporting a pitched fabric canopy roof in bold alternating pine-teal green (#2E8668) and warm-cream (#F2E6CC) stripes with open airy clearance beneath the roof beams. "
            "Across the front stands a stout planked oak counter displaying chunky stylized steel broadswords, round oak-and-iron shields, and silver knight helmets resting solidly on thick wooden display blocks, "
            "plus a compact chunky dark-iron blacksmith anvil mounted solidly on a thick oak log block right beside the front-right stall post."
        ),
    },
    {
        "id": "r22_plaza_barrel_crate_a",
        "category": "plaza_prop",
        "out_dir": PLAZA_PROPS_DIR,
        "out_file": "r22_plaza_barrel_crate_a.png",
        "aspect": "1:1",
        "title_zh": "广场 04 · 酒桶果箱面粉袋堆叠组",
        "prompt": (
            f"{SOLID_ARCH_BG_RULE} "
            "SUBJECT: A tightly grouped, cohesive medieval market supply cluster resting solidly on one flat ground plane: "
            "two stout brass-hooped oak wine barrels standing upright side-by-side at the back, "
            "nestled tightly in front by two sturdy slatted wooden cargo crates heaped with bright red apples and golden oranges, "
            "and two plump tied burlap cream-tan flour sacks leaning solidly against the crates and barrels."
        ),
    },
    {
        "id": "r22_plaza_cargo_cart",
        "category": "plaza_prop",
        "out_dir": PLAZA_PROPS_DIR,
        "out_file": "r22_plaza_cargo_cart.png",
        "aspect": "1:1",
        "title_zh": "广场 05 · 双轮木质商队手推货车",
        "prompt": (
            f"{SOLID_ARCH_BG_RULE} "
            "SUBJECT: A charming fairytale two-wheeled wooden merchant handcart / cargo wagon: "
            "chunky planked oak wagon bed with slatted wooden side rails, two thick solid wooden spoked wheels with chunky iron rims resting squarely at the bottom, and two sturdy front wooden pulling shafts/handles. "
            "The cart bed is loaded tightly and solidly with small wooden crates of colorful fruit/veggies, a small brass-hooped oak keg, a tied burlap sack, and bright terracotta/teal rolled bolts of merchant fabric."
        ),
    },
    {
        "id": "r22_plaza_stone_flowerbed",
        "category": "plaza_prop",
        "out_dir": PLAZA_PROPS_DIR,
        "out_file": "r22_plaza_stone_flowerbed.png",
        "aspect": "1:1",
        "title_zh": "广场 06 · 雕花暖砂岩石砌花坛",
        "prompt": (
            f"{SOLID_ARCH_BG_RULE} "
            "SUBJECT: A wide, low, sculpted warm-sandstone plaza flowerbed planter box (#C8B18E / #B59B76): "
            "chunky stepped stone masonry border wall with carved corner stone blocks filled with rich dark soil mounded generously with dense, lush, chunky sculpted meadow-green foliage clusters (#76A340 / #4E7D34) and abundant colorful fairytale blossoms in crimson-pink (#DF738A), sunflower-gold (#E3C14F), sky-cyan (#7AD8D3), and coral-red."
        ),
    },
    {
        "id": "r22_plaza_park_bench",
        "category": "plaza_prop",
        "out_dir": PLAZA_PROPS_DIR,
        "out_file": "r22_plaza_park_bench.png",
        "aspect": "1:1",
        "title_zh": "广场 07 · 雕花橡木广场长椅",
        "prompt": (
            f"{SOLID_ARCH_BG_RULE} "
            "SUBJECT: A sturdy, chunky fairytale European plaza park bench: "
            "thick warm-oak horizontal seat planks and gently curved slatted oak backrest with carved top arch rail, supported by chunky curved wooden armrests and thick, heavy dark-iron-and-walnut sculpted side legs connected solidly underneath by a stout wooden stretcher beam."
        ),
    },
    {
        "id": "r22_plaza_notice_board",
        "category": "plaza_prop",
        "out_dir": PLAZA_PROPS_DIR,
        "out_file": "r22_plaza_notice_board.png",
        "aspect": "1:1",
        "title_zh": "广场 08 · 红瓦顶城镇告示牌亭",
        "prompt": (
            f"{SOLID_ARCH_BG_RULE} "
            "SUBJECT: A charming medieval fairytale wooden town notice board kiosk: "
            "two thick vertical dark-oak posts anchored cleanly into a compact warm-sandstone rectangular plinth base, framing a wide solid oak cork/plank display panel in the middle with three rectangular cream-parchment notice sheets/posters pinned completely flat against the wood (NO text letters, just clean illustrative parchment rectangles with tiny red wax seal dots), "
            "crowned overhead by a cozy overhanging pitched burnt-terracotta clay-tile gable mini-roof (#D9663B)."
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
    return {"schema_version": 1, "round": 22, "currency": "USD", "entries": [], "summary": {}}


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


def _load_font(size: int, medium: bool = False) -> ImageFont.FreeTypeFont:
    fp = FONT_MED if (medium and FONT_MED.exists()) else FONT_REG
    return ImageFont.truetype(str(fp), size=size)


def _verify_font_glyphs(texts: list[str]) -> None:
    for fpath in (FONT_REG, FONT_MED):
        if not fpath.exists():
            continue
        cmap = TTFont(str(fpath)).getBestCmap() or {}
        missing = [ch for t in texts for ch in t if not ch.isspace() and ord(ch) not in cmap]
        if missing:
            raise RuntimeError(f"Font {fpath.name} missing glyphs: {missing[:12]}")


def compose_tavern_concepts_preview() -> list[pathlib.Path]:
    """Compose tavern_concepts_preview.png into tavern_concepts/ and route_b_visual_audit/."""
    ledger = _read_ledger()
    total_usd = float(ledger.get("summary", {}).get("total_estimated_cost_usd", 0.0) or 0.0)
    specs = [s for s in ASSET_SPECS if s["category"] == "tavern_concept"]

    pad = 32
    gap_x = 24
    cw_card = 1120
    ch_img = 630
    cap_h = 64
    hdr_h = 104
    cw = pad * 2 + 2 * cw_card + gap_x
    ch = hdr_h + 22 + ch_img + cap_h + 28
    canvas = Image.new("RGB", (cw, ch), (18, 22, 30))
    d = ImageDraw.Draw(canvas)
    rec: list[str] = []

    f_title = _load_font(32, medium=True)
    f_sub = _load_font(18)
    f_cap_t = _load_font(20, medium=True)
    f_cap_s = _load_font(16)

    d.rectangle([0, 0, cw, hdr_h], fill=(24, 30, 42))
    d.line([(0, hdr_h), (cw, hdr_h)], fill=(76, 96, 122), width=2)
    t1 = "第二十二轮 · 晨风酒馆室内 1F / 2F 微缩体素概念图总览"
    t2 = f"Vertex AI (gemini-nano-banana-2.1 · 16:9 2K · 暖光微缩体素 Diorama) | 本轮累计 API 记账：${total_usd:.4f} USD"
    rec.extend([t1, t2])
    d.text((pad, 16), t1, fill=(244, 212, 134), font=f_title)
    d.text((pad, 60), t2, fill=(180, 204, 224), font=f_sub)

    y0 = hdr_h + 22
    for idx, s in enumerate(specs):
        x = pad + idx * (cw_card + gap_x)
        ip = pathlib.Path(s["out_dir"]) / str(s["out_file"])
        if ip.exists():
            with Image.open(ip) as im:
                card_im = im.convert("RGB").resize((cw_card, ch_img), Image.Resampling.LANCZOS)
            canvas.paste(card_im, (x, y0))
        d.rectangle([x, y0 + ch_img, x + cw_card, y0 + ch_img + cap_h], fill=(24, 30, 42))
        d.line([(x, y0 + ch_img), (x + cw_card, y0 + ch_img)], fill=(76, 96, 122), width=1)
        d.rectangle([x, y0, x + cw_card - 1, y0 + ch_img + cap_h - 1], outline=(88, 168, 164), width=2)
        l1 = f"{s['out_file']} · {s['title_zh']}"
        l2 = f"分辨率：{(ip.stat().st_size // 1024) if ip.exists() else 0} KB | 无 UI / 无文字 · 对齐晨风镇暖色调微缩体素"
        rec.extend([l1, l2])
        d.text((x + 14, y0 + ch_img + 8), l1, fill=(144, 230, 216), font=f_cap_t)
        d.text((x + 14, y0 + ch_img + 36), l2, fill=(232, 234, 240), font=f_cap_s)

    _verify_font_glyphs(rec)
    out_paths = [
        TAVERN_CONCEPT_DIR / "tavern_concepts_preview.png",
        AUDIT_DIR / "tavern_concepts_preview.png",
    ]
    for op in out_paths:
        op.parent.mkdir(parents=True, exist_ok=True)
        canvas.save(op, format="PNG", optimize=True)
        print(f"[PREVIEW] Saved {op} ({canvas.width}x{canvas.height})")
    return out_paths


def compose_props_concept_grid(category: str, out_path: pathlib.Path, header_title: str) -> pathlib.Path:
    """Compose a 4x2 overview grid for quick visual QC before Colab Hunyuan3D."""
    specs = [s for s in ASSET_SPECS if s["category"] == category]
    cols, rows = 4, 2
    pad = 28
    gap_x, gap_y = 20, 20
    cell_w, cell_img_h, cap_h = 540, 540, 58
    hdr_h = 96
    cw = pad * 2 + cols * cell_w + (cols - 1) * gap_x
    ch = hdr_h + 20 + rows * (cell_img_h + cap_h) + (rows - 1) * gap_y + 24
    canvas = Image.new("RGB", (cw, ch), (18, 22, 30))
    d = ImageDraw.Draw(canvas)
    rec: list[str] = [header_title]
    f_title = _load_font(30, medium=True)
    f_cap_t = _load_font(18, medium=True)
    f_cap_s = _load_font(15)

    d.rectangle([0, 0, cw, hdr_h], fill=(24, 30, 42))
    d.line([(0, hdr_h), (cw, hdr_h)], fill=(76, 96, 122), width=2)
    d.text((pad, 28), header_title, fill=(244, 212, 134), font=f_title)

    y0 = hdr_h + 20
    for idx, s in enumerate(specs):
        r_i, c_i = divmod(idx, cols)
        x = pad + c_i * (cell_w + gap_x)
        y = y0 + r_i * (cell_img_h + cap_h + gap_y)
        ip = pathlib.Path(s["out_dir"]) / str(s["out_file"])
        if ip.exists():
            with Image.open(ip) as im:
                canvas.paste(im.convert("RGB").resize((cell_w, cell_img_h), Image.Resampling.LANCZOS), (x, y))
        d.rectangle([x, y + cell_img_h, x + cell_w, y + cell_img_h + cap_h], fill=(24, 30, 42))
        d.line([(x, y + cell_img_h), (x + cell_w, y + cell_img_h)], fill=(76, 96, 122), width=1)
        d.rectangle([x, y, x + cell_w - 1, y + cell_img_h + cap_h - 1], outline=(88, 168, 164), width=2)
        l1 = f"#{idx + 1} {s['id']}"
        l2 = str(s["title_zh"])
        rec.extend([l1, l2])
        d.text((x + 12, y + cell_img_h + 6), l1, fill=(144, 230, 216), font=f_cap_t)
        d.text((x + 12, y + cell_img_h + 31), l2, fill=(232, 234, 240), font=f_cap_s)

    _verify_font_glyphs(rec)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_path, format="PNG", optimize=True)
    print(f"[GRID] Saved {out_path} ({canvas.width}x{canvas.height})")
    return out_path


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate Round 22 Tavern & Plaza Route-B 2D concepts via Vertex AI.")
    parser.add_argument("--only", type=str, default="", help="Comma-separated asset IDs")
    parser.add_argument("--skip-existing", action="store_true", help="Skip already existing output PNGs")
    parser.add_argument("--force", action="store_true", help="Force regenerate existing PNGs (archives old to _trash)")
    parser.add_argument("--workers", type=int, default=4, help="Thread pool concurrency (default 4)")
    parser.add_argument("--max-usd", type=float, default=6.00, help="Hard USD budget guard")
    parser.add_argument("--probe", action="store_true", help="Free countTokens connectivity probe")
    parser.add_argument("--grid-only", action="store_true", help="Only compose preview sheets from existing PNGs")
    args = parser.parse_args()

    if args.grid_only:
        compose_tavern_concepts_preview()
        compose_props_concept_grid("tavern_prop", TAVERN_PROPS_DIR / "tavern_props_concepts_grid.png", "第二十二轮 · 酒馆 Route B 家具 2D 白底参考图（8 件）")
        compose_props_concept_grid("plaza_prop", PLAZA_PROPS_DIR / "plaza_props_concepts_grid.png", "第二十二轮 · 主广场 Route B 道具 2D 白底参考图（8 件）")
        return 0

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
        print("No matching Round 22 asset ids.", file=sys.stderr)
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

    compose_tavern_concepts_preview()
    compose_props_concept_grid(
        "tavern_prop",
        TAVERN_PROPS_DIR / "tavern_props_concepts_grid.png",
        "第二十二轮 · 酒馆 Route B 家具 2D 白底参考图（8 件）",
    )
    compose_props_concept_grid(
        "plaza_prop",
        PLAZA_PROPS_DIR / "plaza_props_concepts_grid.png",
        "第二十二轮 · 主广场 Route B 道具 2D 白底参考图（8 件）",
    )
    print("[LEDGER SUMMARY]", json.dumps(_read_ledger().get("summary", {}), ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
