#!/usr/bin/env python3
"""Compose Round 20 Stage 2.5 per-round visual audit packages & root `C2_03_vs_广场打磨.png`.

Outputs per round `--round N`:
  - `deliverables/round20_stage25/roundN/rN_compare_side_by_side.png`
  - `deliverables/round20_stage25/roundN/rN_grayscale_compare.png`
  - `deliverables/round20_stage25/roundN/rN_quarter_thumb_compare.png`
  - `deliverables/round20_stage25/roundN/rN_full_audit_board.png`

Outputs final master board `--final-board --best-round N --scores-json <path>`:
  - `C2_03_vs_广场打磨.png` (project root) + identical SHA-256 mirror in `deliverables/round20_stage25/`
"""

from __future__ import annotations

import argparse
import hashlib
import json
import pathlib
import shutil
import sys
from typing import Any

from PIL import Image, ImageDraw

THIS_DIR = pathlib.Path(__file__).resolve().parent
if str(THIS_DIR) not in sys.path:
    sys.path.insert(0, str(THIS_DIR))

import compose_stage1_overview as c1  # noqa: E402

ROOT = c1.ROOT
CONCEPT_C2_03 = ROOT / "deliverables" / "round20_stage1_concepts" / "C2_03_square.png"
S2_OLD_PLAZA = ROOT / "deliverables" / "round20_stage2" / "2b_ceiling" / "cfg4_full_ceiling.png"
S25_DIR = ROOT / "deliverables" / "round20_stage25"
COST_LEDGER = ROOT / "deliverables" / "round20_stage1_concepts" / "api_cost_ledger.json"

BG_DARK = (16, 20, 28)
CARD_BG = (22, 27, 36)
FOOTER_BG = (26, 32, 43)
BORDER_COL = (70, 88, 112)
GOLD_COL = (244, 212, 134)
TEAL_COL = (140, 224, 210)
TEXT_COL = (238, 238, 244)
SUB_COL = (182, 196, 216)


def _sha256(path: pathlib.Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def _load_json(path: pathlib.Path, default: Any = None) -> Any:
    if not path.exists():
        return default
    with open(path, "r", encoding="utf-8") as f:
        return json.load(f)


def _open_fitted(path: pathlib.Path, w: int, h: int, grayscale: bool = False) -> Image.Image:
    if not path.exists():
        im = Image.new("RGB", (w, h), (34, 34, 42))
        d = ImageDraw.Draw(im)
        f = c1._load_font(20, medium=True)
        d.text((20, h // 2 - 12), f"[MISSING] {path.name}", fill=(240, 120, 120), font=f)
        return im
    with Image.open(path) as src:
        fitted = c1._fit_cover_or_letterbox(src, w, h)
    if grayscale:
        fitted = fitted.convert("L").convert("RGB")
    return fitted


def _make_card(
    path: pathlib.Path,
    w: int,
    h: int,
    pill: str,
    footer: str | None,
    rec: list[str],
    *,
    grayscale: bool = False,
    accent: tuple[int, int, int] = GOLD_COL,
    footer_h: int = 38,
) -> Image.Image:
    total_h = h + (footer_h if footer else 0)
    card = Image.new("RGB", (w, total_h), CARD_BG)
    im = _open_fitted(path, w, h, grayscale=grayscale)
    card.paste(im, (0, 0))
    d = ImageDraw.Draw(card)
    if pill:
        f_p = c1._load_font(14 if w >= 700 else 13, medium=True)
        c1._collect_recorded_texts(rec, pill)
        c1._draw_pill(d, 10, 10, pill, f_p, (14, 18, 26), accent, accent, pad_x=9, height=26)
    if footer:
        d.rectangle([0, h, w, total_h], fill=FOOTER_BG)
        d.line([(0, h), (w, h)], fill=BORDER_COL, width=1)
        f_f = c1._load_font(15, medium=True)
        c1._collect_recorded_texts(rec, footer)
        d.text((12, h + (footer_h - 19) // 2), c1._truncate_text(d, footer, f_f, w - 24), fill=TEXT_COL, font=f_f)
    d.rectangle([0, 0, w - 1, total_h - 1], outline=BORDER_COL, width=2)
    return card


def _save_verified(canvas: Image.Image, out_path: pathlib.Path, rec: list[str]) -> None:
    c1.verify_font_glyphs(rec)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_path, format="PNG", optimize=True)
    print(f"[SAVED] {out_path} ({canvas.width}x{canvas.height}, {out_path.stat().st_size} bytes)")


def _draw_header(canvas: Image.Image, title: str, subtitle: str, badges: list[str], rec: list[str], w_pad: int = 38) -> int:
    d = ImageDraw.Draw(canvas)
    hdr_h = 128
    d.rectangle([0, 0, canvas.width, hdr_h], fill=(20, 26, 36))
    d.line([(0, hdr_h), (canvas.width, hdr_h)], fill=BORDER_COL, width=2)
    f_t = c1._load_font(32, medium=True)
    f_s = c1._load_font(18)
    f_b = c1._load_font(15, medium=True)
    c1._collect_recorded_texts(rec, title)
    c1._collect_recorded_texts(rec, subtitle)
    d.text((w_pad, 18), c1._truncate_text(d, title, f_t, canvas.width - w_pad * 2), fill=GOLD_COL, font=f_t)
    d.text((w_pad, 60), c1._truncate_text(d, subtitle, f_s, canvas.width - w_pad * 2), fill=SUB_COL, font=f_s)
    bx = w_pad
    for b in badges:
        c1._collect_recorded_texts(rec, b)
        bw = c1._draw_pill(d, bx, 92, b, f_b, (24, 34, 48), (88, 168, 164), TEAL_COL, pad_x=11, height=26)
        bx += bw + 10
    return hdr_h


def _draw_sec_bar(canvas: Image.Image, y: int, title: str, right: str, rec: list[str], w_pad: int = 38) -> int:
    d = ImageDraw.Draw(canvas)
    bh = 42
    d.rectangle([w_pad, y, canvas.width - w_pad, y + bh], fill=(24, 32, 44), outline=(72, 92, 118), width=1)
    f_l = c1._load_font(20, medium=True)
    f_r = c1._load_font(15)
    c1._collect_recorded_texts(rec, title)
    d.text((w_pad + 14, y + 9), title, fill=GOLD_COL, font=f_l)
    if right:
        c1._collect_recorded_texts(rec, right)
        rw = int(round(d.textlength(right, font=f_r)))
        d.text((canvas.width - w_pad - 14 - rw, y + 12), right, fill=TEAL_COL, font=f_r)
    return y + bh + 12


def compose_round(round_idx: int) -> None:
    rdir = S25_DIR / f"round{round_idx}"
    rshot = rdir / f"plaza_r{round_idx}.png"
    perf = _load_json(rdir / f"perf_r{round_idx}.json", {}) or {}
    fps_txt = (
        f"RTX 3060 实测 {perf.get('avg_fps', 0):.1f} FPS (1%Low {perf.get('p1_fps', 0):.1f}) | {perf.get('draw_calls', '?')} DrawCalls | FOV {perf.get('fov_deg', '?')}°"
        if perf
        else "RTX 3060 1920x1080 VSync-OFF"
    )

    # 1. Color side-by-side
    rec1: list[str] = []
    w_pad, gap = 32, 20
    cw = 2440
    kw = (cw - w_pad * 2 - gap) // 2  # 1178
    kh = int(round(kw * 9 / 16))  # 663
    c1_img = Image.new("RGB", (cw, 90 + 18 + kh + 42 + 24), BG_DARK)
    d1 = ImageDraw.Draw(c1_img)
    d1.rectangle([0, 0, cw, 90], fill=(20, 26, 36))
    d1.line([(0, 90), (cw, 90)], fill=BORDER_COL, width=2)
    t1 = f"阶段 2.5 第 {round_idx} 轮 · C2_03 概念定稿 vs 实机同机位彩色对照"
    c1._collect_recorded_texts(rec1, t1)
    c1._collect_recorded_texts(rec1, fps_txt)
    d1.text((w_pad, 16), t1, fill=GOLD_COL, font=c1._load_font(28, medium=True))
    d1.text((w_pad, 54), fps_txt, fill=TEAL_COL, font=c1._load_font(17))
    c1_img.paste(_make_card(CONCEPT_C2_03, kw, kh, "目标概念：C2_03_square.png", "傍晚低角暖阳 + 约45%冷影 + 左侧峡谷石拱桥远山", rec1, accent=GOLD_COL), (w_pad, 108))
    c1_img.paste(_make_card(rshot, kw, kh, f"实机第 {round_idx} 轮：plaza_r{round_idx}.png", fps_txt, rec1, accent=TEAL_COL), (w_pad + kw + gap, 108))
    _save_verified(c1_img, rdir / f"r{round_idx}_compare_side_by_side.png", rec1)

    # 2. Grayscale side-by-side
    rec2: list[str] = []
    c2_img = Image.new("RGB", (cw, 90 + 18 + kh + 42 + 24), BG_DARK)
    d2 = ImageDraw.Draw(c2_img)
    d2.rectangle([0, 0, cw, 90], fill=(20, 26, 36))
    d2.line([(0, 90), (cw, 90)], fill=BORDER_COL, width=2)
    t2 = f"阶段 2.5 第 {round_idx} 轮 · 纯灰度素描对比（检验黑白灰大关系与约40%~45%长投影）"
    s2 = "去掉色相后直接检视明暗焦距：受光地面、冷影区域、暗部建筑与远山剪影层次是否拉稳"
    c1._collect_recorded_texts(rec2, t2)
    c1._collect_recorded_texts(rec2, s2)
    d2.text((w_pad, 16), t2, fill=GOLD_COL, font=c1._load_font(28, medium=True))
    d2.text((w_pad, 54), s2, fill=SUB_COL, font=c1._load_font(17))
    c2_img.paste(_make_card(CONCEPT_C2_03, kw, kh, "概念灰度：C2_03_square", "明暗骨架清晰：亮地面聚光喷泉 + 左下半长投影 + 中景实暗屋脊 + 柔和远山", rec2, grayscale=True, accent=GOLD_COL), (w_pad, 108))
    c2_img.paste(_make_card(rshot, kw, kh, f"实机灰度：plaza_r{round_idx}", "检查是否存在地面发白无影、远山融灰或局部死黑糊块", rec2, grayscale=True, accent=TEAL_COL), (w_pad + kw + gap, 108))
    _save_verified(c2_img, rdir / f"r{round_idx}_grayscale_compare.png", rec2)

    # 3. 1/4 scale (480x270) miniature compare
    rec3: list[str] = []
    tw, th = 480, 270
    q_pad, q_gap = 28, 24
    qw = q_pad * 2 + tw * 2 + q_gap  # 1040
    qh = 76 + 18 + th + 38 + 20
    c3_img = Image.new("RGB", (qw, qh), BG_DARK)
    d3 = ImageDraw.Draw(c3_img)
    d3.rectangle([0, 0, qw, 76], fill=(20, 26, 36))
    d3.line([(0, 76), (qw, 76)], fill=BORDER_COL, width=2)
    t3 = f"第 {round_idx} 轮 · 1/4 原生缩图对照（480×270 宏观剪影与构图第一眼判断）"
    c1._collect_recorded_texts(rec3, t3)
    d3.text((q_pad, 22), t3, fill=GOLD_COL, font=c1._load_font(23, medium=True))
    c3_img.paste(_make_card(CONCEPT_C2_03, tw, th, "C2_03 1/4缩图", "目标构图重心与暖冷分布", rec3, accent=GOLD_COL, footer_h=34), (q_pad, 94))
    c3_img.paste(_make_card(rshot, tw, th, f"R{round_idx} 1/4缩图", "缩小4倍第一眼是否七八成像", rec3, accent=TEAL_COL, footer_h=34), (q_pad + tw + q_gap, 94))
    _save_verified(c3_img, rdir / f"r{round_idx}_quarter_thumb_compare.png", rec3)

    # 4. Combined full audit board for critic
    rec_f: list[str] = []
    total_h = 128 + 18 + (54 + kh + 40) + (54 + kh + 40) + (54 + th + 36) + 24
    cf = Image.new("RGB", (cw, total_h), BG_DARK)
    _draw_header(
        cf,
        f"阶段 2.5 主广场单镜头打磨 — 第 {round_idx} 轮全量审图板（彩色 + 灰度 + 1/4 缩图）",
        "严格对照 C2_03_square.png：请从光照、远景、密度、材质、构图 5 项各打 10 分并给出可落地的坐标/参数清单",
        [fps_txt, f"第 {round_idx} 轮待审"],
        rec_f,
        w_pad=w_pad,
    )
    y = 146
    y = _draw_sec_bar(cf, y, "1. 彩色同机位全尺寸对照（左侧：目标定稿 C2_03 ｜ 右侧：Godot 4.7.2 实机）", "检查暖金色调、斜阳长度、石栏杆外远景、密布房屋与路人", rec_f, w_pad=w_pad)
    cf.paste(_make_card(CONCEPT_C2_03, kw, kh, "目标概念：C2_03_square.png", "47%地平线 / 左侧石栏杆+峡谷七孔桥 / 右侧台阶大屋 / 中右八角喷泉", rec_f, accent=GOLD_COL), (w_pad, y))
    cf.paste(_make_card(rshot, kw, kh, f"实机 R{round_idx}：plaza_r{round_idx}.png", fps_txt, rec_f, accent=TEAL_COL), (w_pad + kw + gap, y))
    y += kh + 40 + 18

    y = _draw_sec_bar(cf, y, "2. 纯灰度明暗对照（直接检视约 40%~45% 地面长影与立体黑白灰层级）", "无色相干扰", rec_f, w_pad=w_pad)
    cf.paste(_make_card(CONCEPT_C2_03, kw, kh, "C2_03 灰度", "明暗聚焦核心：喷泉暖光池 + 左侧长斜影 + 后方深檐建筑轮廓", rec_f, grayscale=True, accent=GOLD_COL), (w_pad, y))
    cf.paste(_make_card(rshot, kw, kh, f"实机 R{round_idx} 灰度", "检视地砖对比、阴影硬度、远山空气感分级", rec_f, grayscale=True, accent=TEAL_COL), (w_pad + kw + gap, y))
    y += kh + 40 + 18

    y = _draw_sec_bar(cf, y, "3. 原生 1/4 缩略图对照（480×270 像素并排，直击大剪影与第一眼观感相似度）", "居中原生像素不放大", rec_f, w_pad=w_pad)
    tx0 = (cw - (tw * 2 + 40)) // 2
    cf.paste(_make_card(CONCEPT_C2_03, tw, th, "C2_03 (480x270)", "概念缩图基准", rec_f, accent=GOLD_COL, footer_h=34), (tx0, y))
    cf.paste(_make_card(rshot, tw, th, f"实机 R{round_idx} (480x270)", "并排眯眼第一眼像度", rec_f, accent=TEAL_COL, footer_h=34), (tx0 + tw + 40, y))

    _save_verified(cf, rdir / f"r{round_idx}_full_audit_board.png", rec_f)


def compose_final_board(best_round: int, scores_json_path: pathlib.Path) -> None:
    scores_doc = _load_json(scores_json_path, {}) or {}
    rshot = S25_DIR / f"round{best_round}" / f"plaza_r{best_round}.png"
    perf = _load_json(S25_DIR / f"round{best_round}" / f"perf_r{best_round}.json", {}) or {}
    ledger = _load_json(COST_LEDGER, {}) or {}
    total_usd = float((ledger.get("summary") or ledger).get("total_estimated_cost_usd", 0.0))

    rounds_scores = scores_doc.get("rounds", {}) if isinstance(scores_doc, dict) else {}
    final_sc = rounds_scores.get(str(best_round), scores_doc.get("final", {}))
    cats = [
        ("lighting", "光照（傍晚低角暖阳/冷长影/薄雾ACES）"),
        ("background", "远景（峡谷/七孔桥/梯田/分层远山/卷云）"),
        ("density", "密度（6栋民居/7彩棚摊/旗帜/花箱/路人）"),
        ("materials", "材质（暖砂岩深缝石板/去阴影体素/边草）"),
        ("composition", "构图（二楼俯平视/Y=47%地平/风车圣堂喷泉）"),
    ]
    avg_val = float(final_sc.get("average", 0.0))
    if not avg_val and all(k in final_sc for k, _ in cats):
        avg_val = sum(float(final_sc[k]) for k, _ in cats) / 5.0
    verdict = str(scores_doc.get("verdict", "PASS" if avg_val >= 7.0 else "NEEDS_WORK"))

    rec: list[str] = []
    w_pad, gap = 36, 20
    cw = 2440
    kw = (cw - w_pad * 2 - gap) // 2  # 1174
    kh = int(round(kw * 9 / 16))  # 660

    # Row 2: 2 grayscale (680w x 382h) + 2 quarter-scale (480w x 270h centered inside 382h slots)
    g_w = 670
    g_h = int(round(g_w * 9 / 16))  # 377
    q_w, q_h = 480, 270

    # Row 3: Left evolution (1400w) + Right scorecard (948w)
    evo_cols = 4
    evo_total_w = 1380
    ew = (evo_total_w - 14 * (evo_cols - 1)) // evo_cols  # 334
    eh = int(round(ew * 9 / 16))  # 188
    score_w = cw - w_pad * 2 - evo_total_w - 28  # 960
    row3_h = 330

    total_h = 128 + 18 + (54 + kh + 42) + 18 + (54 + g_h + 42) + 18 + (54 + row3_h) + 24
    canvas = Image.new("RGB", (cw, total_h), BG_DARK)

    fps_tag = f"终版 RTX 3060 实测 {perf.get('avg_fps', 0):.1f} FPS / {perf.get('draw_calls', '?')} DrawCalls" if perf else "RTX 3060 1920x1080"
    _draw_header(
        canvas,
        f"《晨风镇物语》第二十轮 · 阶段 2.5：C2_03 概念图 vs +24m 主广场单镜头实机打磨终检展板",
        "严格锁定傍晚暖金低角斜阳、二楼挑台低俯视角、左侧雕花石栏与峡谷远景、6 栋去阴影 Route B 民居、7 处彩篷与 10 名萌系路人",
        [
            fps_tag,
            f"美术总监 5 项均分：{avg_val:.2f} / 10.0 ({verdict})",
            f"第 20 轮 Vertex AI 累计：${total_usd:.4f} USD",
        ],
        rec,
        w_pad=w_pad,
    )

    y = 146
    y = _draw_sec_bar(canvas, y, f"1. 终版主对比：C2_03_square.png 定稿概念 vs 阶段 2.5 第 {best_round} 轮实机精修", "1920x1080 VSync-OFF 零UI", rec, w_pad=w_pad)
    canvas.paste(_make_card(CONCEPT_C2_03, kw, kh, "目标概念定稿：C2_03_square.png", "标定基线：低角暖金斜阳 + 长冷影 + 左峡谷七孔桥远山 + 密集彩篷旅人", rec, accent=GOLD_COL), (w_pad, y))
    canvas.paste(_make_card(rshot, kw, kh, f"阶段 2.5 实机终版 (第 {best_round} 轮)", f"{fps_tag} ｜ 均分 {avg_val:.2f}/10", rec, accent=TEAL_COL), (w_pad + kw + gap, y))
    y += kh + 42 + 18

    y = _draw_sec_bar(canvas, y, "2. 灰度素描对比（左两栏）与 原生 1/4 缩略图 480×270 对照（右两栏）", "黑白灰明暗节奏 + 宏观构图相似度双检", rec, w_pad=w_pad)
    gx0 = w_pad
    gx1 = gx0 + g_w + 16
    qx0 = gx1 + g_w + 26
    qx1 = qx0 + q_w + 16
    canvas.paste(_make_card(CONCEPT_C2_03, g_w, g_h, "灰度 · C2_03", "目标素描黑白灰分布", rec, grayscale=True, accent=GOLD_COL), (gx0, y))
    canvas.paste(_make_card(rshot, g_w, g_h, f"灰度 · 实机 R{best_round}", "实机暖光区 vs 冷影区分布", rec, grayscale=True, accent=TEAL_COL), (gx1, y))
    qy = y + (g_h - q_h) // 2
    canvas.paste(_make_card(CONCEPT_C2_03, q_w, q_h, "1/4缩图 · C2_03", "宏观构图参考", rec, accent=GOLD_COL, footer_h=34), (qx0, qy))
    canvas.paste(_make_card(rshot, q_w, q_h, f"1/4缩图 · 实机 R{best_round}", "缩小4倍一眼相似度", rec, accent=TEAL_COL, footer_h=34), (qx1, qy))
    y += g_h + 42 + 18

    y = _draw_sec_bar(canvas, y, "3. 迭代轨迹（阶段 2 旧版 → 阶段 2.5 各轮）与 严苛美术总监 5×10 评分表", f"终审裁定：{verdict}", rec, w_pad=w_pad)
    evo_items = [
        (S2_OLD_PLAZA, "阶段 2 旧版 (cfg4)", "正午发白 / 缺远景无路人"),
        (S25_DIR / "round1" / "plaza_r1.png", "阶段 2.5 第 1 轮", f"均分 {rounds_scores.get('1', {}).get('average', '?')}/10"),
        (S25_DIR / "round2" / "plaza_r2.png", "阶段 2.5 第 2 轮", f"均分 {rounds_scores.get('2', {}).get('average', '?')}/10"),
        (rshot, f"终版 (第 {best_round} 轮)", f"终评 {avg_val:.2f}/10"),
    ]
    for i, (ep, etag, eft) in enumerate(evo_items):
        ex = w_pad + i * (ew + 14)
        canvas.paste(_make_card(ep, ew, eh, etag, eft, rec, accent=TEAL_COL if i == 3 else GOLD_COL, footer_h=34), (ex, y + 48))

    # Draw Scorecard Table cleanly on right
    sx = w_pad + evo_total_w + 28
    d = ImageDraw.Draw(canvas)
    d.rectangle([sx, y, sx + score_w, y + row3_h], fill=CARD_BG, outline=BORDER_COL, width=2)
    f_h = c1._load_font(20, medium=True)
    f_r = c1._load_font(16)
    f_v = c1._load_font(18, medium=True)
    htxt = f"独立美术总监严苛评分（第 {best_round} 轮 ｜ <7.0 必返工）"
    c1._collect_recorded_texts(rec, htxt)
    d.text((sx + 18, y + 14), htxt, fill=GOLD_COL, font=f_h)

    cy = y + 52
    for key, label in cats:
        r1v = rounds_scores.get("1", {}).get(key, "-")
        r2v = rounds_scores.get("2", {}).get(key, "-")
        r3v = rounds_scores.get("3", {}).get(key, "-")
        fv = final_sc.get(key, "?")
        d.rounded_rectangle([sx + 16, cy, sx + score_w - 16, cy + 40], radius=6, fill=FOOTER_BG, outline=(66, 84, 108), width=1)
        row_l = f"{label}"
        row_r = f"R1:{r1v}  R2:{r2v}  R3:{r3v}  ->  终评 {fv} / 10"
        c1._collect_recorded_texts(rec, row_l)
        c1._collect_recorded_texts(rec, row_r)
        d.text((sx + 28, cy + 9), c1._truncate_text(d, row_l, f_r, 470), fill=TEXT_COL, font=f_r)
        rw = int(round(d.textlength(row_r, font=f_v)))
        d.text((sx + score_w - 28 - rw, cy + 8), row_r, fill=TEAL_COL, font=f_v)
        cy += 48

    sum_txt = f"综合均分：{avg_val:.2f} / 10.0   ｜   最终裁定：{verdict}"
    c1._collect_recorded_texts(rec, sum_txt)
    d.text((sx + 20, y + row3_h - 36), sum_txt, fill=GOLD_COL, font=f_h)

    root_out = ROOT / "C2_03_vs_广场打磨.png"
    mirror_out = S25_DIR / "C2_03_vs_广场打磨.png"
    _save_verified(canvas, root_out, rec)
    mirror_out.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(root_out, mirror_out)
    assert _sha256(root_out) == _sha256(mirror_out), "SHA256 mismatch on master mirror!"
    print(f"[MIRROR OK] {mirror_out} (SHA256={_sha256(root_out)[:16]}...)")


def main() -> None:
    parser = argparse.ArgumentParser(description="Compose Stage 2.5 audit sheets and final comparison board.")
    parser.add_argument("--round", type=int, default=0)
    parser.add_argument("--final-board", action="store_true")
    parser.add_argument("--best-round", type=int, default=1)
    parser.add_argument("--scores-json", type=pathlib.Path, default=S25_DIR / "stage25_scores.json")
    args = parser.parse_args()

    if args.round > 0:
        compose_round(args.round)
    if args.final_board:
        compose_final_board(args.best_round, args.scores_json)


if __name__ == "__main__":
    main()
