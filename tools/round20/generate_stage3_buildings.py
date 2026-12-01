#!/usr/bin/env python3
"""Generate Round 20 Stage 3 Route-B core building 2D concepts (6x 1:1 2K pure white-bg) via Vertex AI.

Strictly uses official Vertex AI `gemini-nano-banana-2.1` (NEVER Flow, browser automation, or built-in generator).
Logs every API call and actual cost to `deliverables/round20_stage1_concepts/api_cost_ledger.json`.
Also builds `deliverables/round20_stage3/concepts/s3_concepts_grid.png` (3x2 preview grid with zero overlap/clipping).
"""

from __future__ import annotations

import argparse
import datetime as dt
import io
import os
import pathlib
import shutil
import sys
import time
from concurrent.futures import ThreadPoolExecutor, as_completed
from typing import Any

import requests
from PIL import Image, ImageDraw

THIS_DIR = pathlib.Path(__file__).resolve().parent
if str(THIS_DIR) not in sys.path:
    sys.path.insert(0, str(THIS_DIR))

import compose_stage1_overview as c1  # noqa: E402
import generate_stage1_concepts as g1  # noqa: E402

STAGE3_CONCEPT_DIR = g1.ROOT / "deliverables" / "round20_stage3" / "concepts"
BACKDROP_OUT = g1.ROOT / "godot_project" / "assets" / "round20_stage3" / "backdrop" / "s3_horizon_panorama.png"
TRASH_DIR = g1.ROOT / "_trash" / "round20_stage3_replaced"

SOLID_ARCH_BG_RULE = (
    "SINGLE ISOLATED 3D ARCHITECTURAL MODEL TURNTABLE REFERENCE ON A 100% PURE FLAT SOLID WHITE (#FFFFFF) STUDIO BACKGROUND: "
    "No floor slab extending outward, no cast ground shadow, no grass patches, no trees, no people, no horizon, no vignette, no frame border, "
    "STRICTLY ZERO text, ZERO letters, ZERO numbers, ZERO watermarks, ZERO UI! "
    "Show a clear 3/4 eye-level front-left architectural view (angled slightly front-left so both front facade and side depth are clearly readable) on a compact flush plinth base. "
    "Leave at least 10% pure solid white (#FFFFFF) margin cleanly around ALL FOUR SIDES so every roof ridge, chimney, dormer, belfry cross, and prop fits 100% inside the frame. "
    "All beams, stairs, balconies, awnings, railings, and signboards MUST be chunky, thick, solid cohesive wood or stone geometry attached firmly to the walls "
    "(STRICTLY NO detached floating parts, NO hanging thin iron wires, NO suspension ropes, NO swinging chains, NO independent floating lanterns, NO thin open wire railings, NO wrought-iron filigree). "
    "Clean even soft studio illumination with gentle form definition and NO harsh pitch-black cast shadows so Hunyuan3D-2.1 reconstructs cleanly."
)

STAGE3_SPECS: list[dict[str, Any]] = [
    {
        "id": "s3_b_cliff_stilt_a",
        "out_file": "s3_b_cliff_stilt_a.png",
        "aspect": "1:1",
        "short_label": "3B 崖壁悬挑吊脚楼 A",
        "title_zh": "阶段 3 Route B 建筑 01 · 3B 崖壁悬挑吊脚楼 A",
        "model": g1.MODEL_NANO_BANANA,
        "prompt": (
            f"{SOLID_ARCH_BG_RULE} "
            "SUBJECT: A cozy 2-story European fairytale cliffside cantilevered stilt cottage (Windbell Hamlet C2_02/C2_04 mid-cliff style) resting on a compact stepped warm-ochre sandstone cliff-ledge plinth base: "
            "the overhanging upper timber deck is supported underneath by thick, chunky dark-walnut (#4A3229) vertical stilt posts and bold thick diagonal wooden strut braces planted solidly into the stone ledge base. "
            "Across the front runs a chunky overhanging wooden balcony enclosed STRICTLY by thick, solid chunky vertical wooden plank & timber post balustrade railings (STRICTLY NO thin iron rails, NO metal wire railings, NO open wire mesh, NO dangling clotheslines). "
            "Walls in warm honey-cream plaster (#F2DFB4) framed by bold dark-walnut half-timber beams, warm glowing amber leaded-glass windows with solid wooden shutters and compact attached wooden flower boxes bolted flush under sills. "
            "Steep burnt-terracotta (#D9602B to #BD4C2E) clay-tile gable roof with chunky timber bargeboards, one pitched dormer window, and a stout stone-and-brick chimney."
        ),
    },
    {
        "id": "s3_b_cliff_carved_b",
        "out_file": "s3_b_cliff_carved_b.png",
        "aspect": "1:1",
        "short_label": "3B 崖壁凿壁屋 B",
        "title_zh": "阶段 3 Route B 建筑 02 · 3B 崖壁凿壁屋 B",
        "model": g1.MODEL_NANO_BANANA,
        "prompt": (
            f"{SOLID_ARCH_BG_RULE} "
            "SUBJECT: A charming 2-story European storybook cliff-carved rock-framed house (Windbell Hamlet C2_01/C2_04 mid-cliff style): "
            "the 2-story cottage is nestled snugly inside a compact, sculpted warm-ochre stratified cliff-rock frame (#C88E4B to #A77138) wrapping cleanly around the back and upper flanks like a self-contained miniature rock niche "
            "(keep the surrounding ochre cliff rock frame compact and tidy with 10% pure white margin on all 4 sides — NO giant sprawling cliff wall). "
            "Ground floor built of warm sandstone masonry featuring a carved stone arched oak doorway and warm amber leaded window, thick chunky attached wooden flower boxes filled with colorful sculpted blossoms, and a compact stepped stone-stair plinth base in front. "
            "Upper floor in warm cream stucco (#F2DFB4) with bold dark-walnut half-timber beams, shuttered windows, and a steep burnt-terracotta clay-shingle roof tucked cleanly under the sculpted ochre cliff rock crown with a sturdy stone chimney."
        ),
    },
    {
        "id": "s3_b_cliff_gatehouse_c",
        "out_file": "s3_b_cliff_gatehouse_c.png",
        "aspect": "1:1",
        "short_label": "3B 中城石砌城门堡垒塔楼 C",
        "title_zh": "阶段 3 Route B 建筑 03 · 3B 中城石砌城门堡垒塔楼 C",
        "model": g1.MODEL_NANO_BANANA,
        "prompt": (
            f"{SOLID_ARCH_BG_RULE} "
            "SUBJECT: A sturdy, compact, symmetrical medieval European stone fortress city gatehouse tower (Windbell Hamlet C2_04 viaduct bridge entry gatehouse style) shown in a slight 3/4 front-left architectural view (~20 degrees off-axis so both the symmetrical gate facade and solid building depth are clearly shown) on a flat flush stone roadway plinth: "
            "CENTER ARCHWAY: A tall, wide, completely open pass-through round stone archway tunnel running straight through the center front-to-back at roadway level — keep the archway opening 100% open, unobstructed, and softly lit inside showing pure #FFFFFF white background cleanly right through the arch tunnel (STRICTLY NO closed wooden gate doors, NO iron portcullis grate bars, NO chains, NO raised step blocking the archway floor). "
            "Flanked symmetrically on left and right by chunky sandstone stone bastions topped with cozy cream-plaster and dark-walnut half-timbered 2nd-story guardhouse wings with small pitched terracotta tile roofs. "
            "Above the central stone arch rises a thick crenellated stone battlement parapet walkway crowned by a sturdy centered watchtower featuring cream stucco upper walls, dark-walnut timber framing, and a steep burnt-terracotta clay-tile hipped roof. Thick, cohesive, blocky-solid masonry and timber forms."
        ),
    },
    {
        "id": "s3_b_mill_house",
        "out_file": "s3_b_mill_house.png",
        "aspect": "1:1",
        "short_label": "3C 0m 西岸磨坊主屋 (无水轮)",
        "title_zh": "阶段 3 Route B 建筑 04 · 3C 0m 西岸磨坊主屋（无水车轮）",
        "model": g1.MODEL_NANO_BANANA,
        "prompt": (
            f"{SOLID_ARCH_BG_RULE} "
            "SUBJECT: A cozy 2-story European storybook riverbank flour mill and granary main house (Windbell Hamlet C2_01 lower-left waterfront style) on a compact flat sandstone plinth base. "
            "CRITICAL EXCLUSION: STRICTLY NO waterwheel, NO wooden paddle wheel, NO spinning mill wheel, NO millrace gears, and NO water anywhere on or beside the house! Keep the stone side wall cleanly solid and uncluttered so a separate animated wooden wheel can be mounted alongside later. "
            "Ground floor in sturdy warm sandstone ashlar masonry with an arched oak double doorway and warm glowing amber leaded windows. "
            "Attached cleanly along the side/front wall stands a chunky timber-framed wooden grain storage shed awning porch (thick oak posts supporting a terracotta/wood lean-to roof) sheltering chunky stacked burlap flour & grain sacks and stout oak barrels tucked tightly flush against the stone wall and plinth. "
            "Upper granary story in warm cream plaster (#F2DFB4) with bold dark-walnut half-timber crossbeams, wooden loft shutter door, and a steep burnt-terracotta (#D9602B) clay-tile gable roof with a pitched dormer and stout stone chimney."
        ),
    },
    {
        "id": "s3_b_harbor_warehouse",
        "out_file": "s3_b_harbor_warehouse.png",
        "aspect": "1:1",
        "short_label": "3C 0m 东岸码头转角货栈酒馆",
        "title_zh": "阶段 3 Route B 建筑 05 · 3C 0m 东岸码头转角货栈酒馆",
        "model": g1.MODEL_NANO_BANANA,
        "prompt": (
            f"{SOLID_ARCH_BG_RULE} "
            "SUBJECT: A bustling 2-story European harbor corner cargo warehouse & dockside tavern (Windbell Hamlet C2_01 lower harbor quay style) standing on a compact square cobblestone plinth base: "
            "ground floor built of stout warm sandstone masonry with wide stone-arched warehouse & tavern doorways (softly lit inside revealing oak double doors and timber storefront, NO pitch-black cave shadows), warm amber leaded windows, and chunky oak wine barrels plus sturdy banded wooden cargo crates stacked tightly flush against the lower stone wall. "
            "Upper story features a cantilevered dark-walnut wooden balcony jetty wrapping the corner with thick solid wooden plank railings, warm honey-cream plaster walls (#F2DFB4) with bold dark-walnut half-timber framing, a solid crimson painted wooden tavern signboard bolted 100% FLAT and FLUSH against the facade wall (STRICTLY NO hanging hooks or swinging chains), attached flower boxes, and a steep burnt-terracotta clay-tile corner gable roof with a dormer and stout brick-stone chimney."
        ),
    },
    {
        "id": "s3_b_chapel_summit",
        "out_file": "s3_b_chapel_summit.png",
        "aspect": "1:1",
        "short_label": "3D +34m 峰顶单体小圣堂",
        "title_zh": "阶段 3 Route B 建筑 06 · 3D +34m 峰顶小圣堂（窄长高耸单体无偏翼）",
        "model": g1.MODEL_NANO_BANANA,
        "prompt": (
            f"{SOLID_ARCH_BG_RULE} "
            "SUBJECT: A tall, narrow, slender SINGLE-NAVE European storybook summit chapel (Windbell Hamlet C2_03 / C2_04 hilltop chapel style) standing on a compact neat stone step plinth base: "
            "CRITICAL PROPORTIONS & EXCLUSION: Distinctly tall, narrow, vertically elongated single-nave rectangular massing (height clearly taller than width). "
            "STRICTLY SINGLE-NAVE ONLY — STRICTLY NO wide low side wings, NO flanking lower red-tile side roofs, NO side aisles, NO transepts, NO side annexes! Both left and right long walls must remain completely clean, straight, tall, and flush. "
            "Smooth warm ivory-white lime-plaster walls (#F7EFE0) accented with neat pale sandstone corner quoins and tall narrow arched amber leaded lancet windows along the side wall. "
            "Front gable facade centered with a prominent LARGE circular stone-framed stained-glass rose window (glowing warm amber and sky-cyan panes) positioned cleanly above a sturdy stone-arched oak entrance portal with a small solid stone-and-terracotta gable porch hood. "
            "Crowned by ONE steep, tall, pitched burnt-terracotta (#D9602B) clay-tile gable roof, topped near the front roof peak by a compact, chunky, solid stone-and-terracotta little bell-turret belfry housing a solid brass bell and a thick, solid stone cross finial (keep turret pillars and cross thick and chunky for clean 3D reconstruction)."
        ),
    },
]

STAGE3_HORIZON_SPEC: dict[str, Any] = {
    "id": "s3_horizon_panorama",
    "out_file": "s3_horizon_panorama.png",
    "aspect": "16:9",
    "short_label": "阶段 3 强化青绿远山+金边积云全景底图",
    "title_zh": "阶段 3 强化青绿分层远山与金边积云天际全景图（对齐 C2_03）",
    "model": g1.MODEL_NANO_BANANA,
    "prompt": (
        "WIDE PAINTERLY JRPG BACKGROUND PANORAMA MATTE PAINTING (16:9) matching the crisp alpine mountains and golden-hour sky of Windbell Hamlet C2_03: "
        "STRICTLY NO FOREGROUND BUILDINGS, NO HOUSES, NO ROOFS, NO WINDMILL, NO CHAPEL, NO STONE BRIDGE, NO FOUNTAIN, NO WHEAT TERRACES, NO CLOSE-UP TREES, NO PEOPLE, STRICTLY ZERO TEXT OR UI. "
        "EXACT SCREEN-BAND COMPOSITION: "
        "1. TOP SKY & CLOUDS (top 44%): Deep cerulean azure zenith (#0E66B5) grading to crisp sky blue (#47A6DB) and luminous pale aqua horizon mist (#BCE5EA) in the center. "
        "Keep the center sky zone (X=34%..64%) clear open azure blue with only soft wispy mist low near horizon. "
        "Flank the LEFT edge (X=0%..33%, Y=0%..38%) and RIGHT edge (X=64%..100%, Y=0%..28%) with crisp, sculpted storybook billowing cumulus cloud towers featuring bright warm cream-gold sunlit rims (#FFF9E4 / #F4E4C4) and cool slate-periwinkle undersides (#8FA8C6). "
        "2. HIGH ALPINE EMERALD-TEAL MOUNTAIN RIDGES (framing left and right like C2_03): "
        "On the RIGHT side (X=62%..100%), majestic multi-layered emerald-teal alpine mountain peaks (#4A8378 sunlit slopes, #2B5668 cool blue-slate shadow facets, crisp ridgelines) rise boldly high to 22%-28% from the top edge, stepping down smoothly toward the center-right. "
        "On the LEFT side (X=0%..34%), layered rolling emerald-teal & misty sage-blue mountain ridges (#477B74 / #2C5363) rise to 34%-46% from top with dark alpine pine forest silhouettes tucked along the mid-lower slopes. "
        "3. CENTRAL V-VALLEY NOTCH & DEEP MISTY GORGE (X=22%..62%, Y=44%..100%): "
        "In the center-left V-valley notch (X=28%..56%), distant pale cyan-slate mountain silhouettes fade gracefully into golden-aqua twilight haze (#E8D5B2 / #9BC4C9) around Y=46%..54%; "
        "below Y=55% across the lower half (especially X=10%..55%, Y=55%..100%), transition smoothly into a deep, atmospheric cool slate-blue misty canyon gorge abyss (#2A4B64 fading down to deep #152B3E) — STRICTLY NO bright yellow/tan ochre hills in the lower center so bridge arches look deep and airy! "
        "Clean painterly classic JRPG hand-crafted illustration brushwork with crisp layered silhouette planes (NO low-poly geometric cones, NO harsh black outlines, NO vignetting)."
    ),
}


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
    print(f"[ARCHIVE] {path.name} -> {dst.relative_to(g1.ROOT)}")


def generate_building(spec: dict[str, Any], token: str, projects: list[str], force: bool, max_usd: float) -> dict[str, Any]:
    asset_id = str(spec["id"])
    out_path = STAGE3_CONCEPT_DIR / str(spec["out_file"])
    if out_path.exists() and not force:
        with Image.open(out_path) as im:
            w, h = im.size
        print(f"[SKIP] {out_path.name} ({w}x{h})")
        return {"id": asset_id, "status": "SKIPPED", "path": str(out_path), "width": w, "height": h, "estimated_cost_usd": 0.0}

    spent = g1._current_spent_usd()
    if spent >= max_usd:
        raise RuntimeError(f"Budget guard triggered: spent ${spent:.4f} >= max ${max_usd:.2f}")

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
                    img_bytes, parse_err = g1._extract_image_bytes(data)
                    usage = data.get("usageMetadata") or {}
                    cost_info = g1.compute_cost_usd(model, usage)
                    if img_bytes is None:
                        g1._append_ledger_entry({
                            "timestamp": dt.datetime.now().isoformat(timespec="seconds"),
                            "asset_id": asset_id,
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
                        STAGE3_CONCEPT_DIR.mkdir(parents=True, exist_ok=True)
                        if out_path.exists():
                            _archive_if_exists(out_path)
                        final_im.save(out_path, format="PNG")
                        if asset_id == "s3_horizon_panorama":
                            BACKDROP_OUT.parent.mkdir(parents=True, exist_ok=True)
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

    g1._append_ledger_entry({
        "timestamp": dt.datetime.now().isoformat(timespec="seconds"),
        "asset_id": asset_id,
        "title_zh": spec["title_zh"],
        "model": model,
        "project": ",".join(projects),
        "status": "FAILED",
        "error": last_err,
        "estimated_cost_usd": 0.0,
    })
    raise RuntimeError(f"Failed {asset_id}: {last_err}")


def compose_concepts_grid() -> pathlib.Path:
    """Compose a clean 3x2 preview grid `s3_concepts_grid.png` with zero overlap or label clipping."""
    ledger = g1._read_ledger()
    summary = ledger.get("summary", {})
    total_usd = float(summary.get("total_estimated_cost_usd", 0.0) or 0.0)

    cols, rows = 3, 2
    pad = 36
    gap_x, gap_y = 24, 24
    cell_w = 720
    cell_img_h = 720
    cap_h = 66
    cell_total_h = cell_img_h + cap_h
    hdr_h = 124
    footer_h = 44

    cw = pad * 2 + cols * cell_w + (cols - 1) * gap_x
    ch = hdr_h + 24 + rows * cell_total_h + (rows - 1) * gap_y + 24 + footer_h
    canvas = Image.new("RGB", (cw, ch), (18, 22, 30))
    d = ImageDraw.Draw(canvas)

    rec: list[str] = []
    f_title = c1._load_font(34, medium=True)
    f_sub = c1._load_font(19)
    f_pill = c1._load_font(15, medium=True)
    f_cap_t = c1._load_font(20, medium=True)
    f_cap_s = c1._load_font(17)
    f_foot = c1._load_font(16)

    d.rectangle([0, 0, cw, hdr_h], fill=(24, 30, 42))
    d.line([(0, hdr_h), (cw, hdr_h)], fill=(76, 96, 122), width=2)
    t_main = c1._collect_recorded_texts(rec, "阶段 3 核心 Route B 建筑 · Vertex AI (gemini-nano-banana-2.1) 2D 概念图 3×2 门禁预览")
    t_sub = c1._collect_recorded_texts(rec, "1:1 2K 纯白底 (#FFFFFF) 无地面投影/无细铁丝/厚实闭合构型 — 供 @art_critic_s3 做 Hunyuan3D 入炉前视觉审查")
    d.text((pad, 18), c1._truncate_text(d, t_main, f_title, cw - pad * 2), fill=(244, 212, 134), font=f_title)
    d.text((pad, 62), c1._truncate_text(d, t_sub, f_sub, cw - pad * 2), fill=(184, 200, 220), font=f_sub)

    bx = pad
    for btxt in (
        "共 6 栋：3B×3 / 3C×2 / 3D×1",
        "字体：LXGWWenKaiGB (0 缺字校验)",
        f"第 20 轮 Vertex AI 累计：${total_usd:.4f} USD",
    ):
        c1._collect_recorded_texts(rec, btxt)
        bw = c1._draw_pill(d, bx, 90, btxt, f_pill, (24, 38, 52), (90, 174, 168), (144, 230, 216), pad_x=11, height=26)
        bx += bw + 12

    y0 = hdr_h + 24
    for idx, spec in enumerate(STAGE3_SPECS):
        r_i, c_i = divmod(idx, cols)
        x = pad + c_i * (cell_w + gap_x)
        y = y0 + r_i * (cell_total_h + gap_y)

        img_path = STAGE3_CONCEPT_DIR / str(spec["out_file"])
        card = Image.new("RGB", (cell_w, cell_total_h), (255, 255, 255))
        if img_path.exists():
            with Image.open(img_path) as raw:
                fitted = raw.convert("RGB")
                if fitted.size != (cell_w, cell_img_h):
                    fitted = fitted.resize((cell_w, cell_img_h), Image.Resampling.LANCZOS)
                card.paste(fitted, (0, 0))
        else:
            cd = ImageDraw.Draw(card)
            miss_txt = c1._collect_recorded_texts(rec, f"[MISSING] {spec['out_file']}")
            cd.rectangle([0, 0, cell_w, cell_img_h], fill=(40, 40, 50))
            cd.text((24, cell_img_h // 2 - 12), miss_txt, fill=(240, 120, 120), font=f_cap_t)

        cd = ImageDraw.Draw(card)
        cd.rectangle([0, cell_img_h, cell_w, cell_total_h], fill=(24, 30, 42))
        cd.line([(0, cell_img_h), (cell_w, cell_img_h)], fill=(76, 96, 122), width=2)

        tag_pill = c1._collect_recorded_texts(rec, f"#{idx + 1} {spec['out_file']}")
        c1._draw_pill(cd, 12, 12, tag_pill, f_pill, (16, 22, 32), (244, 212, 134), (244, 212, 134), pad_x=10, height=26)

        line1 = c1._collect_recorded_texts(rec, f"{spec['out_file']}  ({img_path.stat().st_size // 1024 if img_path.exists() else 0} KB)")
        line2 = c1._collect_recorded_texts(rec, str(spec["short_label"]))
        cd.text((14, cell_img_h + 8), c1._truncate_text(cd, line1, f_cap_t, cell_w - 28), fill=(144, 230, 216), font=f_cap_t)
        cd.text((14, cell_img_h + 36), c1._truncate_text(cd, line2, f_cap_s, cell_w - 28), fill=(240, 238, 244), font=f_cap_s)
        cd.rectangle([0, 0, cell_w - 1, cell_total_h - 1], outline=(76, 96, 122), width=2)

        canvas.paste(card, (x, y))

    fy = ch - footer_h
    d.rectangle([0, fy, cw, ch], fill=(14, 18, 26))
    d.line([(0, fy), (cw, fy)], fill=(64, 82, 108), width=1)
    ft = c1._collect_recorded_texts(rec, "输出网格：deliverables/round20_stage3/concepts/s3_concepts_grid.png  |  Hunyuan3D 输入清单：3B 吊脚楼/凿壁屋/城门堡垒 + 3C 磨坊(无水轮)/货栈 + 3D 窄长小圣堂")
    d.text((pad, fy + 11), c1._truncate_text(d, ft, f_foot, cw - pad * 2), fill=(176, 192, 212), font=f_foot)

    c1.verify_font_glyphs(rec)
    grid_path = STAGE3_CONCEPT_DIR / "s3_concepts_grid.png"
    grid_path.parent.mkdir(parents=True, exist_ok=True)
    if grid_path.exists():
        _archive_if_exists(grid_path)
    canvas.save(grid_path, format="PNG", optimize=True)
    print(f"[GRID] Saved {grid_path} ({canvas.width}x{canvas.height}, {grid_path.stat().st_size} bytes)")
    return grid_path


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate Stage 3 Route-B building 2D concepts via Vertex AI + 3x2 grid.")
    parser.add_argument("--only", type=str, default="", help="Comma-separated asset ids (e.g. s3_b_mill_house,s3_b_chapel_summit)")
    parser.add_argument("--force", action="store_true", help="Regenerate existing images (archives old to _trash)")
    parser.add_argument("--workers", type=int, default=3)
    parser.add_argument("--max-usd", type=float, default=8.00)
    parser.add_argument("--probe", action="store_true", help="Free countTokens connectivity probe")
    parser.add_argument("--grid-only", action="store_true", help="Only compose s3_concepts_grid.png from existing PNGs")
    parser.add_argument("--horizon", action="store_true", help="Include optional s3_horizon_panorama (not generated by default)")
    args = parser.parse_args()

    STAGE3_CONCEPT_DIR.mkdir(parents=True, exist_ok=True)

    if args.grid_only:
        compose_concepts_grid()
        return 0

    token, quota_proj = g1.load_adc_token()
    env_proj = os.environ.get("GOOGLE_CLOUD_PROJECT", "").strip()
    projects = [p for p in dict.fromkeys([env_proj, quota_proj]) if p]
    if not projects:
        raise RuntimeError("No GCP project configured in GOOGLE_CLOUD_PROJECT or ADC quota_project_id")

    if args.probe:
        for proj in projects:
            u = f"https://aiplatform.googleapis.com/v1/projects/{proj}/locations/global/publishers/google/models/{g1.MODEL_NANO_BANANA}:countTokens"
            r = requests.post(
                u,
                headers={"Authorization": f"Bearer {token}", "x-goog-user-project": proj},
                json={"contents": [{"role": "user", "parts": [{"text": "probe"}]}]},
                timeout=15,
            )
            print(f"[PROBE] {proj} {g1.MODEL_NANO_BANANA} -> {r.status_code}")
        return 0

    all_specs = list(STAGE3_SPECS) + ([STAGE3_HORIZON_SPEC] if (args.horizon or "s3_horizon_panorama" in args.only) else [])
    only_set = {x.strip() for x in args.only.split(",") if x.strip()}
    selected = [s for s in all_specs if (not only_set or s["id"] in only_set)]
    if not selected:
        print("No matching Stage 3 asset ids.", file=sys.stderr)
        return 1

    with ThreadPoolExecutor(max_workers=max(1, min(args.workers, len(selected)))) as pool:
        futs = [pool.submit(generate_building, s, token, projects, args.force, args.max_usd) for s in selected]
        for fut in as_completed(futs):
            fut.result()

    if any(s["id"] != "s3_horizon_panorama" for s in selected):
        compose_concepts_grid()
    print("[LEDGER SUMMARY]", g1._read_ledger().get("summary", {}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
