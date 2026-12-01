#!/usr/bin/env python3
"""Generate Round 25 HD-2D Concepts & Raw Pixel Sprite Masters via Official Vertex AI REST API.

Strictly uses official Vertex AI REST API (`gemini-nano-banana-2.1`, ADC OAuth2).
Logs every API call, token usage, and USD cost estimate to
`deliverables/round25/api_cost_ledger_r25.json` with a hard USD budget guard (default $2.00).

Outputs (6 parallel 2K 16:9 masters):
  1. deliverables/round25/concepts/concept_r25_hd2d_xc2_market.png
  2. deliverables/round25/concepts/concept_r25_hd2d_tavern_interior.png
  3. deliverables/round25/concepts/raw_hero_aren_3view.png
  4. deliverables/round25/concepts/raw_hero_lina_3view.png
  5. deliverables/round25/concepts/raw_hero_mia_3view.png
  6. deliverables/round25/concepts/raw_town_npcs_6pack.png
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
DELIV_R25 = ROOT / "deliverables" / "round25"
CONCEPTS_DIR = DELIV_R25 / "concepts"
TRASH_DIR = ROOT / "_trash" / "round25_concepts_replaced"
LEDGER_PATH = DELIV_R25 / "api_cost_ledger_r25.json"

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
    "hand-painted pixel art brickwork, grain, weave, foliage, or carved wood with crisp pixel clusters and rich warm golden-hour palette harmony. "
    "The grid fills 100% of the 1:1 square canvas edge-to-edge with equal-sized square cells: STRICTLY ZERO white margins, ZERO frame borders, "
    "ZERO thick grid lines, ZERO shadows across cells, ZERO perspective tilt, ZERO text, ZERO letters, ZERO numbers, ZERO labels, ZERO watermarks."
)

NPC_3VIEW_STYLE = (
    f"{SPRITE_SHEET_STYLE} "
    "LAYOUT: Clean 2 rows x 3 columns turnaround sheet with generous pure solid white (#FFFFFF) spacing between both rows and all 3 columns "
    "(NO overlapping, NO touching, NO grid lines, NO boxes, NO text). "
    "In EACH row, all 3 views of that character stand straight at identical height & straight horizontal foot baseline: "
    "LEFT column = Front view facing straight toward viewer; "
    "CENTER column = Right-side profile view facing straight right; "
    "RIGHT column = Back view facing straight away."
)


ASSET_SPECS: list[dict[str, Any]] = [
    {
        "id": "concept_r25_hd2d_xc2_market",
        "category": "north_star_concept",
        "out_dir": CONCEPTS_DIR,
        "out_file": "concept_r25_hd2d_xc2_market.png",
        "aspect": "16:9",
        "title_zh": "第二十五轮视觉北极星：HD-2D 异度神剑2风 晨风拱廊集市与大酒馆广场",
        "prompt": (
            "Visual North Star game screenshot concept for a modern HD-2D pixelated JRPG (Octopath Traveler / Triangle Strategy pixel-art 3D world "
            "combined with Xenoblade Chronicles 2 Torigoth and Argentum Trade Guild tiered covered arcade market street architecture). "
            "Golden-hour late afternoon warm amber sunlight streaming diagonally across a bustling cobblestone arcade market street and sunlit fountain plaza "
            "leading straight up grand stone stairs to a monumental 2-story timber-and-stone Grand Tavern with warm glowing leaded windows at the far end. "
            "Crisp low-res pixelated stone cobbles, half-timber cream plaster facades, upper wooden skybridge walkways connecting market terraces, "
            "colorful striped red-cream and teal-gold market stall awnings, hanging pixel shop signs (forge, bakery, potion, tavern), wooden fruit & bread crates, "
            "overflowing terracotta flower boxes, warm glowing brass hanging lanterns, banner pennants, and lively 2D pixel-art JRPG heroes & townsfolk sprites "
            "standing cleanly on the cobbles with crisp cast shadows. Subtle optical tilt-shift depth of field on far upper/lower edges while keeping the center market razor sharp. "
            "STRICTLY ZERO UI, ZERO HUD, ZERO dialogue boxes, ZERO text, ZERO letters, ZERO watermarks."
        ),
    },
    {
        "id": "concept_r25_hd2d_tavern_interior",
        "category": "north_star_concept",
        "out_dir": CONCEPTS_DIR,
        "out_file": "concept_r25_hd2d_tavern_interior.png",
        "aspect": "16:9",
        "title_zh": "第二十五轮视觉北极星：HD-2D 晨风大酒馆 22x16m 挑高双层大厅",
        "prompt": (
            "Visual North Star game screenshot concept for a spacious 22x16m double-height HD-2D pixelated JRPG tavern interior "
            "(Octopath Traveler / Triangle Strategy crisp pixel-art textures in 3D architecture with warm golden-hour lighting). "
            "Inside the grand Morningwind Tavern: expansive 1F oak-plank dining hall beneath soaring dark walnut ceiling timber trusses and a three-sided 2F wooden mezzanine gallery "
            "with carved oak balustrades overlooking the main floor. "
            "Left side: monumental stone hearth fireplace with roaring bright orange pixel fire, iron kettle, and a small raised oak bard stage. "
            "Right side: long polished oak bar counter with brass taps, towering backlit oak bottle-display wall, stacked wine barrels, and cheerful innkeeper behind the bar. "
            "Center: five generous oak banquet tables set over crimson-and-gold woven pixel rugs with roast platters, bread loaves, and foamy beer mugs, plus three huge warm brass chandeliers hanging overhead. "
            "Huge panoramic leaded-glass sunlit windows along the walls letting warm golden sunbeams pour in while showing the bustling market plaza outside and glowing sunset canyon beyond. "
            "Crisp 2D pixel-art adventurer party and seated/standing tavern patrons inside with crisp shadows. "
            "STRICTLY ZERO UI, ZERO HUD, ZERO text, ZERO letters, ZERO watermarks."
        ),
    },
    {
        "id": "raw_hero_aren_3view",
        "category": "hero_3view_raw",
        "out_dir": CONCEPTS_DIR,
        "out_file": "raw_hero_aren_3view.png",
        "aspect": "16:9",
        "title_zh": "主角艾伦 HD-2D 像素三视图母版（正 / 右侧 / 背）",
        "prompt": (
            f"{SPRITE_SHEET_STYLE} "
            "LAYOUT: Exactly 3 cleanly separated full-body standing orthographic pixel-art views of the SAME character side-by-side in a horizontal row, "
            "with wide pure white (#FFFFFF) vertical gaps between them and generous pure white margins around all edges, identical height and identical straight horizontal foot baseline: "
            "LEFT = Front view facing straight toward the viewer; "
            "CENTER = Right-side profile view facing straight right; "
            "RIGHT = Back view facing straight away. "
            "Standing straight and compact (arms close to body, feet neat) so the 3 views never touch or overlap. "
            "CHARACTER — AREN (young male wind-adventurer protagonist): "
            "Warm spiky layered chestnut-brown hair with small crown cowlick (ahoge), bright expressive warm amber-gold anime eyes, fair warm skin, "
            "cream collared linen shirt, wind-teal belted adventurer tunic vest with short layered shoulder scarf/capelet, diagonal brown leather chest strap, "
            "sturdy brown leather belt with brass buckle, slate-blue shorts, cuffed chestnut-brown leather boots, and a compact silver-blade wind sword sheathed neatly at his hip."
        ),
    },
    {
        "id": "raw_hero_lina_3view",
        "category": "hero_3view_raw",
        "out_dir": CONCEPTS_DIR,
        "out_file": "raw_hero_lina_3view.png",
        "aspect": "16:9",
        "title_zh": "同伴莉娜 HD-2D 像素三视图母版（正 / 右侧 / 背）",
        "prompt": (
            f"{SPRITE_SHEET_STYLE} "
            "LAYOUT: Exactly 3 cleanly separated full-body standing orthographic pixel-art views of the SAME character side-by-side in a horizontal row, "
            "with wide pure white (#FFFFFF) vertical gaps between them and generous pure white margins around all edges, identical height and identical straight horizontal foot baseline: "
            "LEFT = Front view facing straight toward the viewer; "
            "CENTER = Right-side profile view facing straight right; "
            "RIGHT = Back view facing straight away. "
            "Standing straight and compact so the 3 views never touch or overlap. "
            "CHARACTER — LINA (young female wind-mage / white-mage companion): "
            "Warm golden-blonde hair with neat side braids tied with subtle ribbons, gentle bright emerald-green anime eyes, warm fair skin, "
            "ivory-cream tunic dress under an ivory-and-sage-green hooded white-mage cloak with crisp gold trim and a small green gem clasp, soft brown adventurer boots, "
            "holding a slender vertical carved wooden wind staff topped with a glowing teal crystal close to her body."
        ),
    },
    {
        "id": "raw_hero_mia_3view",
        "category": "hero_3view_raw",
        "out_dir": CONCEPTS_DIR,
        "out_file": "raw_hero_mia_3view.png",
        "aspect": "16:9",
        "title_zh": "同伴米娅 HD-2D 像素三视图母版（正 / 右侧 / 背）",
        "prompt": (
            f"{SPRITE_SHEET_STYLE} "
            "LAYOUT: Exactly 3 cleanly separated full-body standing orthographic pixel-art views of the SAME character side-by-side in a horizontal row, "
            "with wide pure white (#FFFFFF) vertical gaps between them and generous pure white margins around all edges, identical height and identical straight horizontal foot baseline: "
            "LEFT = Front view facing straight toward the viewer; "
            "CENTER = Right-side profile view facing straight right; "
            "RIGHT = Back view facing straight away. "
            "Standing straight and compact so the 3 views never touch or overlap. "
            "CHARACTER — MIA (cheerful young town baker companion): "
            "Warm auburn-chestnut bob hair with a neat cream baker's head-kerchief tied softly at the back, bright cheerful amber anime eyes, warm rosy cheeks, "
            "sky-blue puffed-sleeve village dress covered by a ruffled cream baker's apron, warm brown laced shoes, "
            "carrying a small woven wicker bread basket holding a golden baked bread loaf held neatly against her hip."
        ),
    },
    {
        "id": "raw_town_npcs_6pack",
        "category": "town_npcs_raw",
        "out_dir": CONCEPTS_DIR,
        "out_file": "raw_town_npcs_6pack.png",
        "aspect": "16:9",
        "title_zh": "晨风镇 6 名城镇 NPC HD-2D 像素正面立绘母版（2x3 网格）",
        "prompt": (
            f"{SPRITE_SHEET_STYLE} "
            "LAYOUT: Exactly 6 cleanly separated full-body standing Front-view town NPC sprites arranged in a neat 2 rows x 3 columns grid "
            "with generous pure solid white (#FFFFFF) space separating all 6 characters horizontally and vertically (NO touching, NO overlapping, NO grid lines, NO boxes, NO labels, NO text): "
            "TOP-LEFT = Mayor Morris: distinguished older gentleman with grey-streaked white swept hair, neat white beard & mustache, burgundy velvet tailcoat, cream neck cravat, dark trousers and polished boots; "
            "TOP-CENTER = Innkeeper Marta: warm cheerful woman with tied-back chestnut hair, warm terracotta bodice, crisp cream apron over brown skirt, holding a small foamy wooden beer mug neatly at her chest; "
            "TOP-RIGHT = Blacksmith Hawk: sturdy burly broad-shouldered smith with short dark hair, rolled linen sleeves, heavy dark brown leather smith apron, sturdy boots, holding an iron forging hammer neatly at his side; "
            "BOTTOM-LEFT = Traveling Merchant: friendly traveler wearing a warm ochre-gold hooded travel cloak, cream tunic, dark trousers, leather boots, and a sturdy strapped backpack; "
            "BOTTOM-CENTER = Tavern Bard: charming minstrel in a rich emerald-green tunic, feathered cap, cream breeches, brown boots, cradling a small wooden lute neatly against his torso; "
            "BOTTOM-RIGHT = Townswoman Shopper: cheerful townswoman in a warm lavender-and-cream village dress with shawl, brown shoes, holding a woven basket of bright red apples and fruit."
        ),
    },
    # --- Round 25 v2 High-Craft Props, Texture Atlases & True 3-View NPC Sheets ---
    {
        "id": "raw_props_sheet_a",
        "category": "props_raw",
        "out_dir": CONCEPTS_DIR,
        "out_file": "raw_props_sheet_a.png",
        "aspect": "16:9",
        "title_zh": "HD-2D 像素道具母版 A（招牌 / 灯笼 / 花箱 / 盆栽 / 盛宴）",
        "prompt": (
            f"{SPRITE_SHEET_STYLE} "
            "LAYOUT: Exactly 8 cleanly separated 32-bit HD-2D JRPG pixel-art environmental prop sprites arranged in a neat 2 rows x 4 columns grid "
            "with wide pure solid white (#FFFFFF) margins separating every item horizontally and vertically (NO boxes, NO grid lines, NO cast ground shadows, NO text, NO letters, NO labels): "
            "ROW 1 (Left to Right): "
            "1) Hanging tavern signboard: carved dark-walnut sign hanging from an ornate wrought-iron bracket showing a foamy golden beer tankard & small windbell icon (NO text); "
            "2) Hanging blacksmith signboard: iron wall bracket holding a dark oak shield sign with crossed silver sword & iron anvil icon (NO text); "
            "3) Hanging bakery signboard: warm wood scalloped sign on iron chains showing a golden braided bread loaf, croissant & wheat stalks (NO text); "
            "4) Hanging alchemy signboard: brass-trimmed wooden sign showing a glowing emerald-teal glass potion flask & herb leaf (NO text). "
            "ROW 2 (Left to Right): "
            "5) Ornate wrought-iron street & tavern lantern glowing with a warm golden-amber flame inside leaded glass panes; "
            "6) Carved oak window flower box planter overflowing with colorful red, marigold-gold, and lavender pixel blossoms plus trailing green ivy leaves; "
            "7) Terracotta clay pot holding a lush Mediterranean indoor tavern fern & broadleaf plant; "
            "8) Festive tavern oak wooden platter piled with glazed golden roast chicken, crusty bread loaf, cheese wedge, red apples & a glowing dripping wax brass candle."
        ),
    },
    {
        "id": "raw_props_sheet_b",
        "category": "props_raw",
        "out_dir": CONCEPTS_DIR,
        "out_file": "raw_props_sheet_b.png",
        "aspect": "16:9",
        "title_zh": "HD-2D 像素道具母版 B（酒杯 / 树冠 / 花灌木 / 药草 / 旗帜 / 壁盾 / 炉火 / 鸽子）",
        "prompt": (
            f"{SPRITE_SHEET_STYLE} "
            "LAYOUT: Exactly 8 cleanly separated 32-bit HD-2D JRPG pixel-art prop & critter sprites arranged in a neat 2 rows x 4 columns grid "
            "with wide pure solid white (#FFFFFF) margins separating every item horizontally and vertically (NO boxes, NO grid lines, NO cast ground shadows, NO text, NO letters, NO labels): "
            "ROW 1 (Left to Right): "
            "1) Pair of chunky oak-and-brass tavern beer tankards overflowing with creamy white beer foam & golden ale; "
            "2) Lush painterly sunlit oak tree foliage crown canopy cluster with rich layered pixel leaves, deep olive shadow pockets & dappled golden-hour highlights (no square block look); "
            "3) Rounded flowering cobblestone street garden bush dotted with crisp cream, coral-red and marigold blossoms; "
            "4) Tied hanging bundles of dried lavender, green sage herbs, garlic bulbs & tiny brass windbells hanging from a small wooden peg bar. "
            "ROW 2 (Left to Right): "
            "5) Ornate embroidered crimson, wind-teal & burnished-gold triangular/swallowtail festival bunting pennant flag hanging from a small wooden crossbar; "
            "6) Carved oak & royal-blue guild heater shield mounted with crossed silver steel swords & brass center boss; "
            "7) Organic curling warm orange-gold roaring pixel hearth fire leaping cleanly over glowing ember firewood logs; "
            "8) Cute crisp pixel-art Windbell town dove/pigeon perched facing cleanly right with folded pale slate-blue wings, white breast, dark eye & coral feet."
        ),
    },
    {
        "id": "raw_tiles_ground_wall",
        "category": "tiles_atlas_raw",
        "out_dir": CONCEPTS_DIR,
        "out_file": "raw_tiles_ground_wall.png",
        "aspect": "1:1",
        "title_zh": "HD-2D 像素材质图集 1：地面 / 岩石 / 木板（3x3 无缝正交平铺样本）",
        "prompt": (
            f"{TILE_ATLAS_STYLE} "
            "3x3 GRID OF 9 EQUAL SQUARE 2D PIXEL-ART TEXTURE SWATCHES (filling 100% edge-to-edge with uniform pixel scale, NO gaps/frames): "
            "ROW 1 (Left, Center, Right): "
            "[1,1] cobble_street: warm golden-sandstone & taupe rounded cobblestone street paving with recessed mortar & subtle moss flecks; "
            "[1,2] plaza_flagstone: warm cream-ivory & warm sandstone square/ashlar plaza flagstones with crisp beveled edges; "
            "[1,3] curb_stone: chiseled warm sandstone ashlar curbstone & coping blocks with rich masonry chisel detail. "
            "ROW 2 (Left, Center, Right): "
            "[2,1] dirt_path_moss: warm packed earth & dusty gravel village path with small pebbles & patches of sunlit emerald moss; "
            "[2,2] stone_foundation: sturdy rustic medieval canyon-stone masonry wall blocks with deep slate mortar & warm sunlit rims; "
            "[2,3] cliff_rock_strata: layered golden-ochre & warm umber sedimentary canyon rock cliff strata with crisp pixel crevices. "
            "ROW 3 (Left, Center, Right): "
            "[3,1] grass_terrace_wheat: lush sunlit golden-green meadow turf textured with crisp grass blades, wheat stalks & tiny wildflowers; "
            "[3,2] wood_planks_oak: warm honey-oak interior floorboards with staggered seams, rich wood grain & tiny dark nail heads; "
            "[3,3] wood_deck_bridge: sturdy weathered cedar bridge decking planks with deep plank grooves & iron/brass bolts."
        ),
    },
    {
        "id": "raw_tiles_arch_roof",
        "category": "tiles_atlas_raw",
        "out_dir": CONCEPTS_DIR,
        "out_file": "raw_tiles_arch_roof.png",
        "aspect": "1:1",
        "title_zh": "HD-2D 像素材质图集 2：半木墙 / 屋瓦 / 大梁 / 壁炉石（3x3 无缝正交样本）",
        "prompt": (
            f"{TILE_ATLAS_STYLE} "
            "3x3 GRID OF 9 EQUAL SQUARE 2D PIXEL-ART TEXTURE SWATCHES (filling 100% edge-to-edge with uniform pixel scale, NO gaps/frames): "
            "ROW 1 (Left, Center, Right): "
            "[1,1] plaster_timber_cream: warm cream European limestone stucco plaster wall subtly troweled with top & bottom dark walnut timber trim accents; "
            "[1,2] plaster_warm_ochre: sun-baked warm golden-ochre Mediterranean plaster wall texture with gentle weathered stucco brushwork; "
            "[1,3] plaster_sage_trim: soft sage-green painted wainscot & cream plaster half-timber facade texture. "
            "ROW 2 (Left, Center, Right): "
            "[2,1] tavern_wood_wainscot: rich carved dark honey-oak vertical wainscoted tavern wall paneling with molded horizontal rail; "
            "[2,2] roof_terracotta: overlapping curved burnt-terracotta barrel clay roof tiles in sunlit golden-hour warmth with crisp scalloped shadow lips; "
            "[2,3] roof_slate_blue: overlapping cool coastal slate-blue stone roof shingles with crisp beveled edges & subtle lichen; "
            "ROW 3 (Left, Center, Right): "
            "[3,1] timber_beam_dark: heavy hand-hewn dark walnut structural timber beam wood with rich grain & wrought-iron rivet accents; "
            "[3,2] wood_oak_furniture: fine warm polished honey-oak furniture wood grain for tavern tables, bar counters & chairs; "
            "[3,3] hearth_brick_stone: soot-kissed warm red-brown hearth brick & river-stone fireplace masonry."
        ),
    },
    {
        "id": "raw_tiles_interior_market",
        "category": "tiles_atlas_raw",
        "out_dir": CONCEPTS_DIR,
        "out_file": "raw_tiles_interior_market.png",
        "aspect": "1:1",
        "title_zh": "HD-2D 像素材质图集 3：窗门 / 地毯 / 酒墙 / 摊位箱 / 书架 / 悬赏板（3x3 样本）",
        "prompt": (
            f"{TILE_ATLAS_STYLE} "
            "3x3 GRID OF 9 EQUAL SQUARE 2D PIXEL-ART TEXTURE SWATCHES (filling 100% edge-to-edge, flat straight-on 2D orthographic front view, NO perspective, NO gaps/frames): "
            "ROW 1 (Left, Center, Right): "
            "[1,1] window_warm_leaded: ornate oak-framed diamond leaded-glass tavern window glowing warmly with golden-amber interior candlelight; "
            "[1,2] door_oak_arched: heavy carved arched oak plank tavern double door reinforced with dark wrought-iron strap hinges, studs & stone arch border; "
            "[1,3] rug_crimson_gold: ornate medieval woven crimson-red carpet with intricate burnished-gold & teal geometric diamond borders. "
            "ROW 2 (Left, Center, Right): "
            "[2,1] rug_teal_cream: cozy wind-teal & warm cream woven guest-room rug with golden border embroidery; "
            "[2,2] tavern_bottle_wall: tall backlit dark-oak tavern liquor display shelves densely packed with shimmering emerald, amber, ruby & cobalt wine bottles and tankards; "
            "[2,3] bed_quilt_plaid: cozy tavern guest-room woven red-cream-sage plaid patchwork quilt & tucked linen pillow texture. "
            "ROW 3 (Left, Center, Right): "
            "[3,1] market_fruit_crates: wooden slatted market crates overflowing with crisp pixel bright red apples, golden oranges & baked bread loaves; "
            "[3,2] bookshelf_scrolls: warm oak tavern library shelves tightly packed with colorful leather-bound books & tied parchment scrolls; "
            "[3,3] bounty_board_parchment: oak guild notice board pinned with varied cream parchment quest flyers, red wax seals & small crest (NO readable letters)."
        ),
    },
    {
        "id": "raw_tiles_tapestry_awnings",
        "category": "tiles_atlas_raw",
        "out_dir": CONCEPTS_DIR,
        "out_file": "raw_tiles_tapestry_awnings.png",
        "aspect": "1:1",
        "title_zh": "HD-2D 像素材质图集 4：风铃挂毯与三色条纹布篷（2x2 样本）",
        "prompt": (
            f"{TILE_ATLAS_STYLE} "
            "2x2 GRID OF 4 EQUAL SQUARE 2D PIXEL-ART TEXTURE SWATCHES (filling 100% edge-to-edge, flat straight-on orthographic view, NO gaps/frames): "
            "TOP-LEFT = tapestry_windbell: rich medieval woven royal-navy & crimson wall tapestry featuring an ornate embroidered golden windbell & teal wind-wing crest; "
            "TOP-RIGHT = awning_red_cream: woven linen market awning fabric with crisp vertical alternating crimson-terracotta & warm cream stripes and subtle fabric weave highlights; "
            "BOTTOM-LEFT = awning_teal_gold: woven linen market awning fabric with crisp vertical alternating wind-teal & burnished gold stripes and subtle fabric weave highlights; "
            "BOTTOM-RIGHT = awning_blue_cream: woven linen market awning fabric with crisp vertical alternating azure-slate blue & warm ivory stripes and subtle fabric weave highlights."
        ),
    },
    {
        "id": "raw_npc_morris_marta_3view",
        "category": "town_npcs_3view_raw",
        "out_dir": CONCEPTS_DIR,
        "out_file": "raw_npc_morris_marta_3view.png",
        "aspect": "16:9",
        "title_zh": "镇长莫里斯 + 老板娘玛塔 3视图母版（正 / 右侧 / 背）",
        "prompt": (
            f"{NPC_3VIEW_STYLE} "
            "ROW 1 (Mayor Morris — Front / Right Profile / Back): "
            "Distinguished older gentleman mayor with neatly swept grey-streaked white hair, neat white beard & mustache, burgundy velvet tailcoat with gold buttons, "
            "warm cream neck cravat, dark trousers & polished boots (Back view shows clean swept silver-white hair collar & burgundy coat tails). "
            "ROW 2 (Innkeeper Marta — Front / Right Profile / Back): "
            "Cheerful welcoming tavern innkeeper woman with warm chestnut hair in a braided low bun, warm terracotta bodice, crisp cream apron over chestnut skirt, "
            "holding a foamy wooden beer mug neatly at her chest in Front/Profile (Back view shows neat braided chestnut bun, laced terracotta bodice back & cream apron tie)."
        ),
    },
    {
        "id": "raw_npc_hawk_bard_3view",
        "category": "town_npcs_3view_raw",
        "out_dir": CONCEPTS_DIR,
        "out_file": "raw_npc_hawk_bard_3view.png",
        "aspect": "16:9",
        "title_zh": "铁匠霍克 + 吟游诗人 3视图母版（正 / 右侧 / 背）",
        "prompt": (
            f"{NPC_3VIEW_STYLE} "
            "ROW 1 (Blacksmith Hawk — Front / Right Profile / Back): "
            "Sturdy broad-shouldered master smith with short dark espresso hair, rolled cream linen sleeves, heavy dark-brown leather blacksmith apron with chest strap, "
            "sturdy boots, holding an iron forging hammer neatly at his side (Back view shows short dark hair, cream shirt back & crossed leather apron straps). "
            "ROW 2 (Tavern Bard — Front / Right Profile / Back): "
            "Charming minstrel in a rich emerald-green tunic, emerald feathered cap, cream breeches, brown cuffed boots, cradling a small wooden lute neatly in Front/Profile "
            "(Back view shows back of feathered emerald cap, chestnut hair at nape & emerald tunic back with leather belt)."
        ),
    },
    {
        "id": "raw_npc_townsfolk_3view",
        "category": "town_npcs_3view_raw",
        "out_dir": CONCEPTS_DIR,
        "out_file": "raw_npc_townsfolk_3view.png",
        "aspect": "16:9",
        "title_zh": "旅行商人 + 酒馆常客A（蓝背心旅人）3视图母版（正 / 右侧 / 背）",
        "prompt": (
            f"{NPC_3VIEW_STYLE} "
            "ROW 1 (Traveling Merchant — Front / Right Profile / Back): "
            "Friendly merchant wearing a warm ochre-gold hooded cloak, cream tunic, leather satchel belt, sturdy brown boots, and a strapped leather travel backpack "
            "(Back view shows ochre hood back & detailed leather travel pack with rolled bedroll). "
            "ROW 2 (Cozy Tavern Patron A — Front / Right Profile / Back): "
            "Friendly young male adventurer patron wearing NO hood, tousled sandy-brown hair, cozy slate-blue quilted waistcoat over a warm tan linen shirt, "
            "dark brown trousers & leather boots, holding a small ceramic/wooden tankard neatly at his side (distinct silhouette from merchant, clean hair & blue waistcoat in Back view)."
        ),
    },
    {
        "id": "raw_npc_villager_patronb_3view",
        "category": "town_npcs_3view_raw",
        "out_dir": CONCEPTS_DIR,
        "out_file": "raw_npc_villager_patronb_3view.png",
        "aspect": "16:9",
        "title_zh": "集市女镇民 + 酒馆常客B（绛红背心食客）3视图母版（正 / 右侧 / 背）",
        "prompt": (
            f"{NPC_3VIEW_STYLE} "
            "ROW 1 (Townswoman Shopper — Front / Right Profile / Back): "
            "Cheerful townswoman in a warm lavender-and-cream village dress with shawl, neat chestnut hair bun, brown shoes, carrying a wicker basket with bright red apples "
            "(Back view shows chestnut bun, lavender shawl back & pleated lavender skirt). "
            "ROW 2 (Cozy Tavern Patron B — Front / Right Profile / Back): "
            "Jovial tavern patron wearing a warm crimson-burgundy wool vest over a cream rolled-sleeve shirt, oak-brown trousers, sturdy boots, "
            "friendly short dark-auburn hair & neat short chin beard, holding a crusty bread roll or mug neatly at waist (clean Back view of crimson vest & hair)."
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
    return {"schema_version": 1, "round": 25, "currency": "USD", "entries": [], "summary": {}}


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
    parser = argparse.ArgumentParser(description="Generate Round 25 HD-2D North Star & Raw Pixel Masters via Vertex AI.")
    parser.add_argument("--only", type=str, default="", help="Comma-separated asset IDs")
    parser.add_argument("--skip-existing", action="store_true", help="Skip already existing output PNGs")
    parser.add_argument("--force", action="store_true", help="Force regenerate existing PNGs (archives old to _trash)")
    parser.add_argument("--workers", type=int, default=4, help="Thread pool concurrency (default 4)")
    parser.add_argument("--max-usd", type=float, default=2.00, help="Hard USD budget guard (default $2.00)")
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
        print("No matching Round 25 asset ids.", file=sys.stderr)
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
