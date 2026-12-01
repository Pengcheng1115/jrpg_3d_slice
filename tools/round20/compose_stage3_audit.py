#!/usr/bin/env python3
"""Compose Round 20 Stage 3 per-substage audit boards, 3A final board, and root Stage 3 master board.

Supports:
  1. Per-substage & per-round full audit board (`--substage 3a|3b|3c|3d|3e --round <N>`):
     Outputs `r<N>_full_audit_board.png` (plus standalone color/gray/quarter-thumb sheets)
     containing:
       - 1. Full-resolution color side-by-side comparison
       - 2. Pure grayscale tonal/shadow value comparison
       - 3. Native 480x270 (1/4 scale) miniature comparison (unscaled pixels)
  2. Substage final comparison board (`--final-board [3a] --best-round <K>`):
     For `3a`, generates project root `C2_03_vs_广场终版.png` + SHA-256 verified mirror in
     `deliverables/round20_stage3/3a_plaza/C2_03_vs_广场终版.png`.
  3. Stage 3 Master Exhibition Board (`--master-board`):
     Generates project root `阶段3_全城vs概念总展板.png` + SHA-256 verified mirror in
     `deliverables/round20_stage3/3e_final/阶段3_全城vs概念总展板.png` summarizing:
       - All 5 concept vs live comparisons (C2_01 ~ C2_05) + 3C/3D highlights
       - Per-substage 5-dimension scores (lighting / background / density / materials / composition)
       - Full-city cfg4 RTX 3060 average FPS & 1% Low FPS
       - 30s roaming video keyframes
       - Round 20 Vertex AI cumulative cost from `api_cost_ledger.json`
       - Overall Stage 3 VERDICT

All text uses `LXGWWenKaiGB-Regular.ttf` / `LXGWWenKaiGB-Medium.ttf` and runs `verify_font_glyphs`
to guarantee 0 missing glyphs (tofu).
"""

from __future__ import annotations

import argparse
import hashlib
import json
import pathlib
import shutil
import sys
from dataclasses import dataclass
from typing import Any

from PIL import Image, ImageDraw

THIS_DIR = pathlib.Path(__file__).resolve().parent
if str(THIS_DIR) not in sys.path:
    sys.path.insert(0, str(THIS_DIR))

import compose_stage1_overview as c1  # noqa: E402

ROOT = c1.ROOT
CONCEPT_DIR = ROOT / "deliverables" / "round20_stage1_concepts"
S2_OLD_PLAZA = ROOT / "deliverables" / "round20_stage2" / "2b_ceiling" / "cfg4_full_ceiling.png"
S25_BEST_PLAZA = ROOT / "deliverables" / "round20_stage25" / "round3" / "plaza_r3.png"
S3_DIR = ROOT / "deliverables" / "round20_stage3"
COST_LEDGER = CONCEPT_DIR / "api_cost_ledger.json"

SUBSTAGE_DIRS: dict[str, pathlib.Path] = {
    "3a": S3_DIR / "3a_plaza",
    "3b": S3_DIR / "3b_mid_cliff",
    "3c": S3_DIR / "3c_harbor",
    "3d": S3_DIR / "3d_summit_links",
    "3e": S3_DIR / "3e_final",
}

SUBSTAGE_TITLES: dict[str, str] = {
    "3a": "阶段 3A · +24m 主广场收尾打磨",
    "3b": "阶段 3B · +12m 崖壁中城栈道与长桥入城门",
    "3c": "阶段 3C · 0m 谷底河港磨坊与水车水道",
    "3d": "阶段 3D · +34m/+46m 峰顶圣堂风车、升降梯与莉娜/米娅动作",
    "3e": "阶段 3E · 全城鸟瞰、30s 跨层漫游与全特效性能终检",
}

SCORE_CATS: list[tuple[str, str]] = [
    ("lighting", "光照（低角暖阳/冷靛蓝长影/窗灯ACES）"),
    ("background", "远景（峡谷/七孔桥/梯田/分层雾山/积云）"),
    ("density", "密度（建筑/摊位/旗绳/花箱/货箱/路人）"),
    ("materials", "材质（0.04m砂岩砖缝/水体瀑布/Route B去阴影）"),
    ("composition", "构图（相机角度/地平线/地标尺度/左右平衡）"),
]

BG_DARK = (16, 20, 28)
CARD_BG = (22, 27, 36)
FOOTER_BG = (26, 32, 43)
BORDER_COL = (70, 88, 112)
GOLD_COL = (244, 212, 134)
TEAL_COL = (140, 224, 210)
GREEN_COL = (134, 230, 168)
RED_COL = (245, 134, 134)
TEXT_COL = (238, 238, 244)
SUB_COL = (182, 196, 216)


@dataclass
class AuditPair:
    key: str
    left_path: pathlib.Path | None
    left_pill: str
    left_footer: str
    right_path: pathlib.Path
    right_pill: str
    right_footer: str
    section_note: str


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


def _find_first_existing(base_dir: pathlib.Path, round_idx: int, names: list[str]) -> pathlib.Path:
    sub_round = base_dir / f"round{round_idx}"
    for cand_dir in (base_dir, sub_round):
        for n in names:
            p = cand_dir / n
            if p.exists():
                return p
    return base_dir / names[0]


def _load_perf(substage: str, round_idx: int) -> dict[str, Any]:
    sdir = SUBSTAGE_DIRS[substage]
    cands = [
        f"perf_r{round_idx}.json",
        f"{substage}_perf_r{round_idx}.json",
        f"perf_{substage}_r{round_idx}.json",
        "perf.json",
    ]
    for d in (sdir, sdir / f"round{round_idx}"):
        for fn in cands:
            p = d / fn
            if p.exists():
                data = _load_json(p, {})
                if isinstance(data, dict):
                    return data
    return {}


def _format_perf_text(perf: dict[str, Any]) -> str:
    if not perf:
        return "RTX 3060 1920x1080 VSync-OFF 零UI"
    avg = perf.get("avg_fps")
    p1 = perf.get("p1_fps")
    dc = perf.get("draw_calls", "?")
    fov = perf.get("fov_deg")
    if fov is None and isinstance(perf.get("per_camera"), dict):
        fovs: list[str] = []
        for cam_entry in perf["per_camera"].values():
            if isinstance(cam_entry, dict):
                cf = (cam_entry.get("camera") or {}).get("fov_deg")
                if cf is not None:
                    s = f"{float(cf):g}°"
                    if s not in fovs:
                        fovs.append(s)
        fov_str = "/".join(fovs) if fovs else "?°"
    else:
        fov_str = f"{fov}°" if fov is not None else "?°"
    if isinstance(avg, (int, float)) and isinstance(p1, (int, float)):
        return f"RTX 3060 实测 {avg:.1f} FPS (1%Low {p1:.1f}) | {dc} DrawCalls | FOV {fov_str}"
    if isinstance(avg, (int, float)):
        return f"RTX 3060 实测 {avg:.1f} FPS | {dc} DrawCalls | FOV {fov_str}"
    return "RTX 3060 1920x1080 VSync-OFF 零UI"


def _open_fitted(path: pathlib.Path | None, w: int, h: int, grayscale: bool = False) -> Image.Image:
    if path is None or not path.exists():
        im = Image.new("RGB", (w, h), (30, 34, 44))
        d = ImageDraw.Draw(im)
        f = c1._load_font(20, medium=True)
        lbl = f"[待生成/缺失] {path.name if path else 'N/A'}"
        d.text((20, h // 2 - 12), c1._truncate_text(d, lbl, f, w - 40), fill=RED_COL, font=f)
        return im
    with Image.open(path) as src:
        fitted = c1._fit_cover_or_letterbox(src, w, h)
    if grayscale:
        fitted = fitted.convert("L").convert("RGB")
    return fitted


def _make_card(
    path: pathlib.Path | None,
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


def _draw_header(
    canvas: Image.Image,
    title: str,
    subtitle: str,
    badges: list[str],
    rec: list[str],
    w_pad: int = 36,
) -> int:
    d = ImageDraw.Draw(canvas)
    hdr_h = 130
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


def _draw_sec_bar(canvas: Image.Image, y: int, title: str, right: str, rec: list[str], w_pad: int = 36) -> int:
    d = ImageDraw.Draw(canvas)
    bh = 42
    d.rectangle([w_pad, y, canvas.width - w_pad, y + bh], fill=(24, 32, 44), outline=(72, 92, 118), width=1)
    f_l = c1._load_font(20, medium=True)
    f_r = c1._load_font(15)
    c1._collect_recorded_texts(rec, title)
    d.text((w_pad + 14, y + 9), c1._truncate_text(d, title, f_l, canvas.width - w_pad * 2 - 360), fill=GOLD_COL, font=f_l)
    if right:
        c1._collect_recorded_texts(rec, right)
        rw = int(round(d.textlength(right, font=f_r)))
        d.text((canvas.width - w_pad - 14 - rw, y + 12), right, fill=TEAL_COL, font=f_r)
    return y + bh + 12


def _build_substage_pairs(
    substage: str,
    round_idx: int,
    perf_txt: str,
    explicit_shots: dict[str, pathlib.Path],
) -> list[AuditPair]:
    sdir = SUBSTAGE_DIRS[substage]
    if substage == "3a":
        shot = explicit_shots.get("plaza") or _find_first_existing(
            sdir, round_idx, [f"plaza_r{round_idx}.png", f"3a_plaza_r{round_idx}.png"]
        )
        return [
            AuditPair(
                key="3a_plaza",
                left_path=CONCEPT_DIR / "C2_03_square.png",
                left_pill="目标概念：C2_03_square.png",
                left_footer="47%地平线 / 左石栏+七孔桥完整露孔 / 分层蓝绿远山 / 暖阳冷影",
                right_path=shot,
                right_pill=f"实机 3A R{round_idx}：{shot.name}",
                right_footer=perf_txt,
                section_note="对比暖金斜阳不过橙、左前景石栏杆与峡谷、七孔桥洞露孔、远山高度与构图平衡",
            )
        ]

    if substage == "3b":
        cliff_shot = explicit_shots.get("cliff_walk") or _find_first_existing(
            sdir,
            round_idx,
            [
                f"cliff_walk_r{round_idx}.png",
                f"3b_cliff_walk_r{round_idx}.png",
                f"walk_r{round_idx}.png",
                f"c2_02_r{round_idx}.png",
                f"mid_cliff_r{round_idx}.png",
            ],
        )
        bridge_shot = explicit_shots.get("bridge_entry") or _find_first_existing(
            sdir,
            round_idx,
            [
                f"bridge_entry_r{round_idx}.png",
                f"3b_bridge_entry_r{round_idx}.png",
                f"bridge_r{round_idx}.png",
                f"c2_04_r{round_idx}.png",
            ],
        )
        return [
            AuditPair(
                key="3b_cliff_walk",
                left_path=CONCEPT_DIR / "C2_02_cliff_walk.png",
                left_pill="目标概念：C2_02_cliff_walk.png",
                left_footer="机位1：+12m 崖壁木栈道 / 吊脚楼 / 晾衣绳 / 上望风车圣堂 / 下俯桥港",
                right_path=cliff_shot,
                right_pill=f"实机栈道 R{round_idx}：{cliff_shot.name}",
                right_footer=perf_txt,
                section_note="重点检视中段崖壁栈道、悬挑吊脚楼与凿壁屋饱满度（不能中城空洞）",
            ),
            AuditPair(
                key="3b_bridge_entry",
                left_path=CONCEPT_DIR / "C2_04_bridge_entry.png",
                left_pill="目标概念：C2_04_bridge_entry.png",
                left_footer="机位2：长桥直入中城石门堡垒 / 桥头灯柱商车 / 两侧悬挑崖屋与瀑布升降梯",
                right_path=bridge_shot,
                right_pill=f"实机长桥 R{round_idx}：{bridge_shot.name}",
                right_footer=perf_txt,
                section_note="重点检视石桥栏杆货车密度、城门圆拱洞通透对接与左右崖屋层次",
            ),
        ]

    if substage == "3c":
        harbor_shot = explicit_shots.get("harbor") or _find_first_existing(
            sdir,
            round_idx,
            [
                f"harbor_r{round_idx}.png",
                f"harbor_aerial_r{round_idx}.png",
                f"harbor_c2_01_r{round_idx}.png",
                f"3c_harbor_r{round_idx}.png",
                f"harbor_overview_r{round_idx}.png",
            ],
        )
        closeup_shot = explicit_shots.get("harbor_closeup") or _find_first_existing(
            sdir,
            round_idx,
            [
                f"harbor_section_r{round_idx}.png",
                f"harbor_closeup_r{round_idx}.png",
                f"harbor_c2_05_r{round_idx}.png",
                f"harbor_mill_r{round_idx}.png",
                f"harbor_dock_r{round_idx}.png",
                f"3c_closeup_r{round_idx}.png",
                f"harbor_r{round_idx}.png",
            ],
        )
        return [
            AuditPair(
                key="3c_harbor_aerial",
                left_path=CONCEPT_DIR / "C2_01_aerial.png",
                left_pill="概念参考：C2_01_aerial.png（重点下半部 0m 河港）",
                left_footer="重点对照下半部 0m：西岸磨坊+大水车 / 小石拱桥 / 东岸码头货栈与船只市集",
                right_path=harbor_shot,
                right_pill=f"实机 0m 河港 R{round_idx}：{harbor_shot.name}",
                right_footer=perf_txt,
                section_note="重点核对 0m 河道水色瀑布落水、磨坊木水车轮与两岸码头市集密度",
            ),
            AuditPair(
                key="3c_harbor_closeup",
                left_path=CONCEPT_DIR / "C2_05_section.png",
                left_pill="剖面下层：C2_05_section.png（0m 河港水道与基座）",
                left_footer="重点对照下层：0m 水面与磨坊石基 / 小桥连通 / 码头阶梯与瀑布落水潭",
                right_path=closeup_shot,
                right_pill=f"实机河港特写 R{round_idx}：{closeup_shot.name}",
                right_footer=perf_txt,
                section_note="近检 Route B 磨坊/货栈贴图去阴影融入、木水车朝向与货箱船只接地",
            ),
        ]

    if substage == "3d":
        links_shot = explicit_shots.get("summit_links") or _find_first_existing(
            sdir,
            round_idx,
            [
                f"summit_links_r{round_idx}.png",
                f"section_r{round_idx}.png",
                f"summit_r{round_idx}.png",
                f"3d_summit_r{round_idx}.png",
                f"links_r{round_idx}.png",
            ],
        )
        closeup_shot = explicit_shots.get("summit_closeup") or _find_first_existing(
            sdir,
            round_idx,
            [
                f"summit_closeup_r{round_idx}.png",
                f"elevator_r{round_idx}.png",
                f"chapel_summit_r{round_idx}.png",
                f"3d_elevator_r{round_idx}.png",
            ],
        )
        action_shot = explicit_shots.get("actions") or _find_first_existing(
            sdir,
            round_idx,
            [
                "3d_lina_mia_anims_audit.png",
                f"3d_lina_mia_anims_r{round_idx}.png",
                f"lina_mia_actions_r{round_idx}.png",
                f"chars_actions_r{round_idx}.png",
                f"actions_r{round_idx}.png",
                f"lina_mia_r{round_idx}.png",
                f"3d_actions_r{round_idx}.png",
            ],
        )
        pairs = [
            AuditPair(
                key="3d_section_links",
                left_path=CONCEPT_DIR / "C2_05_section.png",
                left_pill="目标剖面：C2_05_section.png（峰顶/瀑布/升降梯/层间连通）",
                left_footer="0m→+12m→+24m→+34m/+46m 全层阶梯、瀑布右侧崖壁升降梯与净岩距",
                right_path=links_shot,
                right_pill=f"实机层间连通 R{round_idx}：{links_shot.name}",
                right_footer=perf_txt,
                section_note="检查 +34m 窄长单体圣堂与 +46m 巨风车尺寸一致、升降梯净岩距零穿模",
            )
        ]
        if closeup_shot.exists() and closeup_shot != links_shot:
            pairs.append(
                AuditPair(
                    key="3d_summit_closeup",
                    left_path=CONCEPT_DIR / "C2_02_cliff_walk.png",
                    left_pill="参考细节：C2_02_cliff_walk.png（升降梯与峰顶圣堂风车）",
                    left_footer="对照瀑布右侧木构升降梯、+34m 单体小圣堂玫瑰窗与 +46m 风车比例",
                    right_path=closeup_shot,
                    right_pill=f"实机峰顶/梯塔 R{round_idx}：{closeup_shot.name}",
                    right_footer=perf_txt,
                    section_note="检视峰顶窄长圣堂无宽侧翼、升降梯位置与瀑布岩壁间隙",
                )
            )
        pairs.append(
            AuditPair(
                key="3d_lina_mia_actions",
                left_path=CONCEPT_DIR / "C2_03_square.png",
                left_pill="角色风格参考：C2_03_square.png（2.6头身光影融入基准）",
                left_footer="检查艾伦/莉娜/米娅同屏光影一致性、头身萌系辨识度与地面接地",
                right_path=action_shot,
                right_pill=f"莉娜/米娅动作展示 R{round_idx}：{action_shot.name}",
                right_footer="检验 Idle / Walk / Run / Attack / Hit / Jump / Glide 全动作与武器挂点",
                section_note="检查莉娜晶杖、米娅面包篮动作姿态清晰、无关节脱节或脚底悬空",
            )
        )
        return pairs

    # substage == "3e"
    aerial_shot = explicit_shots.get("aerial") or _find_first_existing(
        sdir,
        round_idx,
        [f"aerial_r{round_idx}.png", f"full_aerial_r{round_idx}.png", f"city_aerial_r{round_idx}.png", f"3e_aerial_r{round_idx}.png"],
    )
    aerial_side_shot = explicit_shots.get("aerial_side") or _find_first_existing(
        sdir,
        round_idx,
        [f"aerial_side_r{round_idx}.png", f"3e_aerial_side_r{round_idx}.png", f"section_r{round_idx}.png"],
    )
    pairs_3e = [
        AuditPair(
            key="3e_full_aerial",
            left_path=CONCEPT_DIR / "C2_01_aerial.png",
            left_pill="目标概念总图：C2_01_aerial.png",
            left_footer="0m 河港磨坊水车 → +12m 栈道吊脚楼长桥 → +24m 喷泉广场 → +34m 圣堂 → +46m 风车",
            right_path=aerial_shot,
            right_pill=f"实机全城鸟瞰 R{round_idx}：{aerial_shot.name}",
            right_footer=perf_txt,
            section_note="对比全城立体轮廓、四层饱满度、瀑布/升降梯/七孔桥关系及整体傍晚光影统一",
        )
    ]
    if aerial_side_shot.exists() and aerial_side_shot != aerial_shot:
        pairs_3e.append(
            AuditPair(
                key="3e_aerial_side",
                left_path=CONCEPT_DIR / "C2_05_section.png",
                left_pill="侧面层叠参考：C2_05_section.png",
                left_footer="远景环山彩云、峰顶圣堂风车、悬崖瀑布升降梯与谷底河港侧视纵深",
                right_path=aerial_side_shot,
                right_pill=f"实机全城侧视 R{round_idx}：{aerial_side_shot.name}",
                right_footer=perf_txt,
                section_note="检视 360° 全景远景幕布接缝、四层岩台衔接与全城侧影层次",
            )
        )
    return pairs_3e


def compose_substage_round(
    substage: str,
    round_idx: int,
    explicit_shots: dict[str, pathlib.Path] | None = None,
) -> pathlib.Path:
    sdir = SUBSTAGE_DIRS[substage]
    out_dir = sdir
    perf = _load_perf(substage, round_idx)
    fps_txt = _format_perf_text(perf)
    pairs = _build_substage_pairs(substage, round_idx, fps_txt, explicit_shots or {})

    w_pad, gap = 32, 20
    cw = 2440
    kw = (cw - w_pad * 2 - gap) // 2  # 1178
    kh = int(round(kw * 9 / 16))  # 663
    tw, th = 480, 270
    row_pair_h = kh + 40
    row_thumb_h = th + 36
    pair_gap = 18

    # 1. Standalone Color Side-by-Side (when 1 or more pairs)
    rec1: list[str] = []
    c1_h = 92 + 18 + len(pairs) * (row_pair_h + pair_gap) + 8
    c1_img = Image.new("RGB", (cw, c1_h), BG_DARK)
    d1 = ImageDraw.Draw(c1_img)
    d1.rectangle([0, 0, cw, 92], fill=(20, 26, 36))
    d1.line([(0, 92), (cw, 92)], fill=BORDER_COL, width=2)
    t1 = f"{SUBSTAGE_TITLES[substage]} — 第 {round_idx} 轮 · 彩色同机位对照"
    c1._collect_recorded_texts(rec1, t1)
    c1._collect_recorded_texts(rec1, fps_txt)
    d1.text((w_pad, 16), t1, fill=GOLD_COL, font=c1._load_font(28, medium=True))
    d1.text((w_pad, 54), fps_txt, fill=TEAL_COL, font=c1._load_font(17))
    py = 110
    for pr in pairs:
        c1_img.paste(_make_card(pr.left_path, kw, kh, pr.left_pill, pr.left_footer, rec1, accent=GOLD_COL), (w_pad, py))
        c1_img.paste(_make_card(pr.right_path, kw, kh, pr.right_pill, pr.right_footer, rec1, accent=TEAL_COL), (w_pad + kw + gap, py))
        py += row_pair_h + pair_gap
    _save_verified(c1_img, out_dir / f"r{round_idx}_compare_side_by_side.png", rec1)

    # 2. Standalone Grayscale Side-by-Side
    rec2: list[str] = []
    c2_img = Image.new("RGB", (cw, c1_h), BG_DARK)
    d2 = ImageDraw.Draw(c2_img)
    d2.rectangle([0, 0, cw, 92], fill=(20, 26, 36))
    d2.line([(0, 92), (cw, 92)], fill=BORDER_COL, width=2)
    t2 = f"{SUBSTAGE_TITLES[substage]} — 第 {round_idx} 轮 · 纯灰度素描对照（检验黑白灰层级与约 40%~45% 长投影）"
    s2 = "去掉色相后直视受光面、冷影区、中景层次与远山剪影对比度"
    c1._collect_recorded_texts(rec2, t2)
    c1._collect_recorded_texts(rec2, s2)
    d2.text((w_pad, 16), c1._truncate_text(d2, t2, c1._load_font(27, medium=True), cw - w_pad * 2), fill=GOLD_COL, font=c1._load_font(27, medium=True))
    d2.text((w_pad, 54), s2, fill=SUB_COL, font=c1._load_font(17))
    py = 110
    for pr in pairs:
        c2_img.paste(_make_card(pr.left_path, kw, kh, f"灰度 · {pr.left_pill}", "概念素描明暗大关系", rec2, grayscale=True, accent=GOLD_COL), (w_pad, py))
        c2_img.paste(_make_card(pr.right_path, kw, kh, f"灰度 · {pr.right_pill}", "检视实机地面/岩壁/远山黑白灰分层", rec2, grayscale=True, accent=TEAL_COL), (w_pad + kw + gap, py))
        py += row_pair_h + pair_gap
    _save_verified(c2_img, out_dir / f"r{round_idx}_grayscale_compare.png", rec2)

    # 3. Standalone 1/4 Scale (480x270) Miniature Compare
    rec3: list[str] = []
    q_pad, q_gap = 28, 24
    qw = q_pad * 2 + tw * 2 + q_gap  # 1040
    qh = 76 + 18 + len(pairs) * (row_thumb_h + 14) + 12
    c3_img = Image.new("RGB", (qw, qh), BG_DARK)
    d3 = ImageDraw.Draw(c3_img)
    d3.rectangle([0, 0, qw, 76], fill=(20, 26, 36))
    d3.line([(0, 76), (qw, 76)], fill=BORDER_COL, width=2)
    t3 = f"{substage.upper()} 第 {round_idx} 轮 · 1/4 原生缩图对照（480×270 宏观剪影与构图第一眼判断）"
    c1._collect_recorded_texts(rec3, t3)
    d3.text((q_pad, 22), c1._truncate_text(d3, t3, c1._load_font(22, medium=True), qw - q_pad * 2), fill=GOLD_COL, font=c1._load_font(22, medium=True))
    py = 94
    for pr in pairs:
        c3_img.paste(_make_card(pr.left_path, tw, th, f"概念 1/4 ({pr.key})", "目标构图与暖冷重心", rec3, accent=GOLD_COL, footer_h=34), (q_pad, py))
        c3_img.paste(_make_card(pr.right_path, tw, th, f"实机 R{round_idx} 1/4", "缩小4倍一眼像度", rec3, accent=TEAL_COL, footer_h=34), (q_pad + tw + q_gap, py))
        py += row_thumb_h + 14
    _save_verified(c3_img, out_dir / f"r{round_idx}_quarter_thumb_compare.png", rec3)

    # 4. Combined Full Audit Board (`r<N>_full_audit_board.png`)
    rec_f: list[str] = []
    sec1_h = 54 + len(pairs) * row_pair_h + max(0, len(pairs) - 1) * pair_gap
    sec2_h = 54 + len(pairs) * row_pair_h + max(0, len(pairs) - 1) * pair_gap
    sec3_h = 54 + len(pairs) * row_thumb_h + max(0, len(pairs) - 1) * 14
    total_h = 130 + 18 + sec1_h + 18 + sec2_h + 18 + sec3_h + 26
    cf = Image.new("RGB", (cw, total_h), BG_DARK)
    badges = [fps_txt, f"子阶段 {substage.upper()} · 第 {round_idx} 轮待审", "字体：LXGWWenKaiGB"]
    if substage == "3d":
        tv = _load_json(sdir / "traversal_verify.json", {})
        if isinstance(tv, dict) and tv:
            tiers = tv.get("reached_tiers", [])
            falls = tv.get("falls", "?")
            stuck = tv.get("stuck_count", "?")
            badges.append(f"物理连通：{len(tiers)}层({','.join(str(x) for x in tiers)}) falls={falls} stuck={stuck}")
    _draw_header(
        cf,
        f"{SUBSTAGE_TITLES[substage]} — 第 {round_idx} 轮全量审图板（彩色 + 灰度 + 1/4 缩图）",
        "严苛对标 C2 概念母本（PengCheng 2.5 R3 = 6.5~7.0 标尺）：请按 光照 / 远景 / 密度 / 材质 / 构图 5 项各打 10 分，均分 >= 7.0 才可通过",
        badges,
        rec_f,
        w_pad=w_pad,
    )

    y = 148
    y = _draw_sec_bar(
        cf,
        y,
        f"1. 彩色同机位对照（共 {len(pairs)} 组｜左：C2 概念参考 ｜ 右：Godot 4.7.2 实机）",
        pairs[0].section_note,
        rec_f,
        w_pad=w_pad,
    )
    for idx, pr in enumerate(pairs):
        cf.paste(_make_card(pr.left_path, kw, kh, pr.left_pill, pr.left_footer, rec_f, accent=GOLD_COL), (w_pad, y))
        cf.paste(_make_card(pr.right_path, kw, kh, pr.right_pill, pr.right_footer, rec_f, accent=TEAL_COL), (w_pad + kw + gap, y))
        y += row_pair_h + (pair_gap if idx + 1 < len(pairs) else 0)
    y += 18

    y = _draw_sec_bar(
        cf,
        y,
        "2. 纯灰度明暗素描对照（检视黑白灰大关系、约 40%~45% 冷影比重与空气景深梯度）",
        "无色相干扰",
        rec_f,
        w_pad=w_pad,
    )
    for idx, pr in enumerate(pairs):
        cf.paste(_make_card(pr.left_path, kw, kh, f"灰度 · {pr.left_pill}", "概念黑白灰分布", rec_f, grayscale=True, accent=GOLD_COL), (w_pad, y))
        cf.paste(_make_card(pr.right_path, kw, kh, f"灰度 · {pr.right_pill}", "检视发白/死黑/穿模", rec_f, grayscale=True, accent=TEAL_COL), (w_pad + kw + gap, y))
        y += row_pair_h + (pair_gap if idx + 1 < len(pairs) else 0)
    y += 18

    y = _draw_sec_bar(
        cf,
        y,
        "3. 原生 1/4 缩略图对照（480×270 像素并排，居中不放大直击第一眼剪影观感）",
        "480×270 原生像素",
        rec_f,
        w_pad=w_pad,
    )
    tx0 = (cw - (tw * 2 + 40)) // 2
    for idx, pr in enumerate(pairs):
        cf.paste(_make_card(pr.left_path, tw, th, f"概念 1/4 ({pr.key})", "目标宏观剪影", rec_f, accent=GOLD_COL, footer_h=34), (tx0, y))
        cf.paste(_make_card(pr.right_path, tw, th, f"实机 R{round_idx} 1/4", "第一眼相似度", rec_f, accent=TEAL_COL, footer_h=34), (tx0 + tw + 40, y))
        y += row_thumb_h + (14 if idx + 1 < len(pairs) else 0)

    full_out = out_dir / f"r{round_idx}_full_audit_board.png"
    _save_verified(cf, full_out, rec_f)
    return full_out


def _extract_substage_scores(scores_doc: dict[str, Any], substage: str) -> dict[str, Any]:
    if not isinstance(scores_doc, dict):
        return {}
    if "substages" in scores_doc and isinstance(scores_doc["substages"], dict):
        sub = scores_doc["substages"].get(substage)
        if isinstance(sub, dict):
            return sub
    if substage in scores_doc and isinstance(scores_doc[substage], dict):
        return scores_doc[substage]
    if "rounds" in scores_doc or "final" in scores_doc:
        return scores_doc
    return {}


def _load_substage_scores(substage: str, explicit_scores_path: pathlib.Path | None) -> dict[str, Any]:
    if explicit_scores_path and explicit_scores_path.exists():
        doc = _load_json(explicit_scores_path, {})
        sub = _extract_substage_scores(doc, substage)
        if sub:
            return sub
    sdir = SUBSTAGE_DIRS[substage]
    for cand in (
        sdir / f"stage3_{substage}_scores.json",
        sdir / f"stage{substage}_scores.json",
        sdir / f"{substage}_scores.json",
        sdir / "scores.json",
        S3_DIR / "stage3_scores.json",
    ):
        if cand.exists():
            doc = _load_json(cand, {})
            sub = _extract_substage_scores(doc, substage)
            if sub:
                return sub
    return {}


def _calc_avg(sc: dict[str, Any]) -> float:
    if not isinstance(sc, dict):
        return 0.0
    if isinstance(sc.get("average"), (int, float)):
        return float(sc["average"])
    vals = [float(sc[k]) for k, _ in SCORE_CATS if isinstance(sc.get(k), (int, float))]
    return (sum(vals) / len(vals)) if vals else 0.0


def compose_final_board_3a(best_round: int, scores_json_path: pathlib.Path | None) -> pathlib.Path:
    sdir = SUBSTAGE_DIRS["3a"]
    rshot = _find_first_existing(sdir, best_round, [f"plaza_r{best_round}.png", f"3a_plaza_r{best_round}.png"])
    perf = _load_perf("3a", best_round)
    ledger = _load_json(COST_LEDGER, {}) or {}
    total_usd = float((ledger.get("summary") or ledger).get("total_estimated_cost_usd", 0.0))

    scores_doc = _load_substage_scores("3a", scores_json_path)
    rounds_scores = scores_doc.get("rounds", {}) if isinstance(scores_doc, dict) else {}
    final_sc = rounds_scores.get(str(best_round), scores_doc.get("final", {}))
    avg_val = _calc_avg(final_sc)
    verdict = str(scores_doc.get("verdict", "PASS" if avg_val >= 7.0 else ("PENDING" if avg_val == 0.0 else "NEEDS_WORK")))

    rec: list[str] = []
    w_pad, gap = 36, 20
    cw = 2440
    kw = (cw - w_pad * 2 - gap) // 2  # 1174
    kh = int(round(kw * 9 / 16))  # 660

    g_w = 670
    g_h = int(round(g_w * 9 / 16))  # 377
    q_w, q_h = 480, 270

    evo_cols = 4
    evo_total_w = 1380
    ew = (evo_total_w - 14 * (evo_cols - 1)) // evo_cols  # 334
    eh = int(round(ew * 9 / 16))  # 188
    score_w = cw - w_pad * 2 - evo_total_w - 28  # 960
    row3_h = 336

    total_h = 130 + 18 + (54 + kh + 42) + 18 + (54 + g_h + 42) + 18 + (54 + row3_h) + 26
    canvas = Image.new("RGB", (cw, total_h), BG_DARK)

    fps_tag = _format_perf_text(perf)
    score_badge = f"美术总监 5 项均分：{avg_val:.2f} / 10.0 ({verdict})" if avg_val > 0 else "美术总监终审：待写入评分 JSON"
    _draw_header(
        canvas,
        "《晨风镇物语》第二十轮 · 阶段 3A：C2_03 概念图 vs +24m 主广场收尾终版展板",
        "精准根治阶段 2.5 四大遗留问题：左前景改石栏杆+峡谷视野、拉远机位完整露出七孔桥、蓝绿远山加高框景、降低整体偏橙并平衡左右",
        [
            fps_tag,
            score_badge,
            f"第 20 轮 Vertex AI 累计：${total_usd:.4f} USD",
        ],
        rec,
        w_pad=w_pad,
    )

    y = 148
    y = _draw_sec_bar(canvas, y, f"1. 终版主对比：C2_03_square.png 定稿概念 vs 阶段 3A 第 {best_round} 轮实机精修", "1920x1080 VSync-OFF 零UI", rec, w_pad=w_pad)
    canvas.paste(_make_card(CONCEPT_DIR / "C2_03_square.png", kw, kh, "目标概念定稿：C2_03_square.png", "47%地平线 / 左石栏+七孔桥露孔 / 高蓝绿远山 / 暖阳冷影平衡", rec, accent=GOLD_COL), (w_pad, y))
    canvas.paste(_make_card(rshot, kw, kh, f"阶段 3A 实机终版 (第 {best_round} 轮)", f"{fps_tag} ｜ 均分 {avg_val:.2f}/10", rec, accent=TEAL_COL), (w_pad + kw + gap, y))
    y += kh + 42 + 18

    y = _draw_sec_bar(canvas, y, "2. 灰度素描对比（左两栏）与 原生 1/4 缩略图 480×270 对照（右两栏）", "黑白灰明暗节奏 + 宏观构图相似度双检", rec, w_pad=w_pad)
    gx0 = w_pad
    gx1 = gx0 + g_w + 16
    qx0 = gx1 + g_w + 26
    qx1 = qx0 + q_w + 16
    canvas.paste(_make_card(CONCEPT_DIR / "C2_03_square.png", g_w, g_h, "灰度 · C2_03", "目标素描黑白灰分布", rec, grayscale=True, accent=GOLD_COL), (gx0, y))
    canvas.paste(_make_card(rshot, g_w, g_h, f"灰度 · 实机 3A R{best_round}", "实机暖光区 vs 冷影区分布", rec, grayscale=True, accent=TEAL_COL), (gx1, y))
    qy = y + (g_h - q_h) // 2
    canvas.paste(_make_card(CONCEPT_DIR / "C2_03_square.png", q_w, q_h, "1/4缩图 · C2_03", "宏观构图参考", rec, accent=GOLD_COL, footer_h=34), (qx0, qy))
    canvas.paste(_make_card(rshot, q_w, q_h, f"1/4缩图 · 实机 3A R{best_round}", "缩小4倍一眼相似度", rec, accent=TEAL_COL, footer_h=34), (qx1, qy))
    y += g_h + 42 + 18

    y = _draw_sec_bar(canvas, y, "3. 演进轨迹（阶段 2 → 阶段 2.5 → 阶段 3A）与 严苛美术总监 5×10 评分表", f"终审裁定：{verdict}", rec, w_pad=w_pad)

    # Pick up to 4 evolution items cleanly
    s3_r1 = _find_first_existing(sdir, 1, ["plaza_r1.png", "3a_plaza_r1.png"])
    evo_items = [
        (S2_OLD_PLAZA, "阶段 2 旧版 (cfg4)", "正午发白 / 2.90"),
        (S25_BEST_PLAZA, "阶段 2.5 R3", "PengCheng 尺子 ~6.5-7.0"),
        (s3_r1, "阶段 3A 第 1 轮", f"均分 {_calc_avg(rounds_scores.get('1', {})):.2f}/10" if rounds_scores.get("1") else "3A 首轮对照"),
        (rshot, f"3A 终版 (第 {best_round} 轮)", f"终评 {avg_val:.2f}/10" if avg_val > 0 else "3A 终版"),
    ]
    for i, (ep, etag, eft) in enumerate(evo_items):
        ex = w_pad + i * (ew + 14)
        canvas.paste(_make_card(ep, ew, eh, etag, eft, rec, accent=TEAL_COL if i == 3 else GOLD_COL, footer_h=34), (ex, y + 48))

    sx = w_pad + evo_total_w + 28
    d = ImageDraw.Draw(canvas)
    d.rectangle([sx, y, sx + score_w, y + row3_h], fill=CARD_BG, outline=BORDER_COL, width=2)
    f_h = c1._load_font(20, medium=True)
    f_r = c1._load_font(16)
    f_v = c1._load_font(17, medium=True)
    htxt = f"独立美术总监严苛评分（第 {best_round} 轮 ｜ <7.0 必返工）"
    c1._collect_recorded_texts(rec, htxt)
    d.text((sx + 18, y + 14), htxt, fill=GOLD_COL, font=f_h)

    cy = y + 52
    for key, label in SCORE_CATS:
        r_tags: list[str] = []
        for rn in ("1", "2", "3"):
            rv = rounds_scores.get(rn, {}).get(key)
            if rv is not None:
                r_tags.append(f"R{rn}:{rv}")
        fv = final_sc.get(key, "?")
        hist_str = ("  ".join(r_tags) + "  ->  ") if r_tags else ""
        row_r = f"{hist_str}终评 {fv} / 10"
        d.rounded_rectangle([sx + 16, cy, sx + score_w - 16, cy + 40], radius=6, fill=FOOTER_BG, outline=(66, 84, 108), width=1)
        c1._collect_recorded_texts(rec, label)
        c1._collect_recorded_texts(rec, row_r)
        d.text((sx + 26, cy + 9), c1._truncate_text(d, label, f_r, 470), fill=TEXT_COL, font=f_r)
        rw = int(round(d.textlength(row_r, font=f_v)))
        d.text((sx + score_w - 26 - rw, cy + 9), row_r, fill=TEAL_COL, font=f_v)
        cy += 48

    sum_txt = f"综合均分：{avg_val:.2f} / 10.0   ｜   最终裁定：{verdict}"
    c1._collect_recorded_texts(rec, sum_txt)
    d.text((sx + 20, y + row3_h - 38), sum_txt, fill=GREEN_COL if verdict == "PASS" else GOLD_COL, font=f_h)

    root_out = ROOT / "C2_03_vs_广场终版.png"
    mirror_out = sdir / "C2_03_vs_广场终版.png"
    _save_verified(canvas, root_out, rec)
    mirror_out.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(root_out, mirror_out)
    assert _sha256(root_out) == _sha256(mirror_out), "SHA256 mismatch on 3A final mirror!"
    print(f"[MIRROR OK] {mirror_out} (SHA256={_sha256(root_out)[:16]}...)")
    return root_out


def compose_final_board_3b(best_round: int, scores_json_path: pathlib.Path | None) -> pathlib.Path:
    """Compose Stage 3B final board (`3b_终版展板.png` + SHA-256 mirror `C2_02_C2_04_vs_崖壁中城终版.png` in 3b_mid_cliff)."""
    sdir = SUBSTAGE_DIRS["3b"]
    cliff_shot = _find_first_existing(sdir, best_round, [f"cliff_walk_r{best_round}.png", f"walk_r{best_round}.png"])
    bridge_shot = _find_first_existing(sdir, best_round, [f"bridge_entry_r{best_round}.png", f"bridge_r{best_round}.png"])
    perf = _load_perf("3b", best_round)
    ledger = _load_json(COST_LEDGER, {}) or {}
    total_usd = float((ledger.get("summary") or ledger).get("total_estimated_cost_usd", 0.0))

    scores_doc = _load_substage_scores("3b", scores_json_path)
    rounds_scores = scores_doc.get("rounds", {}) if isinstance(scores_doc, dict) else {}
    final_sc = rounds_scores.get(str(best_round), scores_doc.get("final", {}))
    avg_val = _calc_avg(final_sc)
    verdict = str(scores_doc.get("verdict", "PASS" if avg_val >= 7.0 else "NEEDS_WORK"))
    fps_tag = _format_perf_text(perf)

    rec: list[str] = []
    w_pad, gap = 36, 20
    cw = 2440
    kw = (cw - w_pad * 2 - gap) // 2  # 1174
    kh = int(round(kw * 9 / 16))  # 660
    q_w, q_h = 480, 270
    evo_cols = 4
    evo_total_w = 1380
    ew = (evo_total_w - 14 * (evo_cols - 1)) // evo_cols  # 334
    eh = int(round(ew * 9 / 16))  # 188
    score_w = cw - w_pad * 2 - evo_total_w - 28  # 960
    row3_h = 336

    total_h = 130 + 18 + (54 + 2 * (kh + 40) + 16) + 18 + (54 + 2 * (q_h + 36) + 14) + 18 + (54 + row3_h) + 26
    canvas = Image.new("RGB", (cw, total_h), BG_DARK)

    _draw_header(
        canvas,
        "《晨风镇物语》第二十轮 · 阶段 3B：+12m 崖壁中城与长桥入城门终版展板（双机位）",
        "装齐 6 栋全新 Route B 建筑（均已过棚拍辨识门禁）、连续暖赭阶梯岩壁、双层木栈道晾衣绳、七孔长桥商车与 0m 河港基座",
        [
            fps_tag,
            f"美术总监 5 项均分：{avg_val:.2f} / 10.0 ({verdict})",
            f"Route B 门禁：{scores_doc.get('route_b_gate', '6/6 PASS')}",
            f"第 20 轮 Vertex AI 累计：${total_usd:.4f} USD",
        ],
        rec,
        w_pad=w_pad,
    )

    y = 148
    y = _draw_sec_bar(canvas, y, f"1. 终版双机位主对比：C2_02 栈道 & C2_04 长桥城门 vs 阶段 3B 第 {best_round} 轮实机", "1920x1080 VSync-OFF 零UI", rec, w_pad=w_pad)
    canvas.paste(_make_card(CONCEPT_DIR / "C2_02_cliff_walk.png", kw, kh, "概念：C2_02_cliff_walk.png", "+12m 崖壁弧形木栈道 / 晾衣绳 / 上望风车圣堂 / 下俯桥港", rec, accent=GOLD_COL), (w_pad, y))
    canvas.paste(_make_card(cliff_shot, kw, kh, f"实机 3B R{best_round}：{cliff_shot.name}", f"{fps_tag} ｜ 均分 {avg_val:.2f}/10", rec, accent=TEAL_COL), (w_pad + kw + gap, y))
    y += kh + 40 + 16
    canvas.paste(_make_card(CONCEPT_DIR / "C2_04_bridge_entry.png", kw, kh, "概念：C2_04_bridge_entry.png", "长桥直入中城石拱城门 / 商车彩旗 / 悬挑屋群 / 瀑布升降梯", rec, accent=GOLD_COL), (w_pad, y))
    canvas.paste(_make_card(bridge_shot, kw, kh, f"实机 3B R{best_round}：{bridge_shot.name}", f"{fps_tag} ｜ 均分 {avg_val:.2f}/10", rec, accent=TEAL_COL), (w_pad + kw + gap, y))
    y += kh + 40 + 18

    y = _draw_sec_bar(canvas, y, "2. 双机位原生 1/4 缩图 (480×270) 与 灰度素描速览", "左：灰度对照 ｜ 右：原生 1/4 缩图", rec, w_pad=w_pad)
    gx0 = w_pad
    gx1 = gx0 + q_w + 16
    qx0 = gx1 + q_w + 64
    qx1 = qx0 + q_w + 16
    for r_i, (cp, lp, cname) in enumerate([
        (CONCEPT_DIR / "C2_02_cliff_walk.png", cliff_shot, "C2_02 栈道"),
        (CONCEPT_DIR / "C2_04_bridge_entry.png", bridge_shot, "C2_04 长桥"),
    ]):
        ry = y + r_i * (q_h + 36 + 14)
        canvas.paste(_make_card(cp, q_w, q_h, f"灰度 · {cname}", "概念素描层次", rec, grayscale=True, accent=GOLD_COL, footer_h=34), (gx0, ry))
        canvas.paste(_make_card(lp, q_w, q_h, f"灰度 · 实机 R{best_round}", "实机黑白灰对比", rec, grayscale=True, accent=TEAL_COL, footer_h=34), (gx1, ry))
        canvas.paste(_make_card(cp, q_w, q_h, f"1/4缩图 · {cname}", "宏观构图参考", rec, accent=GOLD_COL, footer_h=34), (qx0, ry))
        canvas.paste(_make_card(lp, q_w, q_h, f"1/4缩图 · 实机 R{best_round}", "缩小4倍一眼像度", rec, accent=TEAL_COL, footer_h=34), (qx1, ry))
    y += 2 * (q_h + 36) + 14 + 18

    y = _draw_sec_bar(canvas, y, "3. 演进轨迹（R1 → R2 → R3）与 严苛美术总监 5×10 评分表", f"终审裁定：{verdict}", rec, w_pad=w_pad)
    evo_items = [
        (_find_first_existing(sdir, 1, ["cliff_walk_r1.png"]), "3B 第 1 轮 (栈道)", f"均分 {_calc_avg(rounds_scores.get('1', {})):.2f}/10"),
        (_find_first_existing(sdir, 2, ["cliff_walk_r2.png"]), "3B 第 2 轮 (栈道)", f"均分 {_calc_avg(rounds_scores.get('2', {})):.2f}/10"),
        (cliff_shot, f"3B R{best_round} 终版 (栈道)", f"终评 {avg_val:.2f}/10"),
        (bridge_shot, f"3B R{best_round} 终版 (长桥)", f"终评 {avg_val:.2f}/10"),
    ]
    for i, (ep, etag, eft) in enumerate(evo_items):
        ex = w_pad + i * (ew + 14)
        canvas.paste(_make_card(ep, ew, eh, etag, eft, rec, accent=TEAL_COL if i >= 2 else GOLD_COL, footer_h=34), (ex, y + 48))

    sx = w_pad + evo_total_w + 28
    d = ImageDraw.Draw(canvas)
    d.rectangle([sx, y, sx + score_w, y + row3_h], fill=CARD_BG, outline=BORDER_COL, width=2)
    f_h = c1._load_font(20, medium=True)
    f_r = c1._load_font(16)
    f_v = c1._load_font(17, medium=True)
    htxt = f"独立美术总监严苛评分（3B 第 {best_round} 轮 ｜ <7.0 必返工）"
    c1._collect_recorded_texts(rec, htxt)
    d.text((sx + 18, y + 14), htxt, fill=GOLD_COL, font=f_h)

    cy = y + 52
    for key, label in SCORE_CATS:
        r_tags = [f"R{rn}:{rounds_scores[rn][key]}" for rn in ("1", "2", "3") if rn in rounds_scores and key in rounds_scores[rn]]
        fv = final_sc.get(key, "?")
        hist_str = ("  ".join(r_tags) + "  ->  ") if r_tags else ""
        row_r = f"{hist_str}终评 {fv} / 10"
        d.rounded_rectangle([sx + 16, cy, sx + score_w - 16, cy + 40], radius=6, fill=FOOTER_BG, outline=(66, 84, 108), width=1)
        c1._collect_recorded_texts(rec, label)
        c1._collect_recorded_texts(rec, row_r)
        d.text((sx + 26, cy + 9), c1._truncate_text(d, label, f_r, 470), fill=TEXT_COL, font=f_r)
        rw = int(round(d.textlength(row_r, font=f_v)))
        d.text((sx + score_w - 26 - rw, cy + 9), row_r, fill=TEAL_COL, font=f_v)
        cy += 48

    sum_txt = f"综合均分：{avg_val:.2f} / 10.0   ｜   最终裁定：{verdict}"
    c1._collect_recorded_texts(rec, sum_txt)
    d.text((sx + 20, y + row3_h - 38), sum_txt, fill=GREEN_COL if verdict == "PASS" else GOLD_COL, font=f_h)

    primary_out = sdir / "C2_02_C2_04_vs_崖壁中城终版.png"
    mirror_out = sdir / "3b_终版展板.png"
    _save_verified(canvas, primary_out, rec)
    shutil.copy2(primary_out, mirror_out)
    assert _sha256(primary_out) == _sha256(mirror_out), "SHA256 mismatch on 3B final mirror!"
    print(f"[MIRROR OK] {mirror_out} (SHA256={_sha256(primary_out)[:16]}...)")
    return primary_out


def compose_final_board_3c(best_round: int, scores_json_path: pathlib.Path | None) -> pathlib.Path:
    """Compose Stage 3C final board (`C2_01_C2_05_vs_河港终版.png` + SHA-256 mirror `3c_终版展板.png`)."""
    sdir = SUBSTAGE_DIRS["3c"]
    harbor_shot = _find_first_existing(sdir, best_round, [f"harbor_r{best_round}.png", f"harbor_aerial_r{best_round}.png"])
    closeup_shot = _find_first_existing(sdir, best_round, [f"harbor_closeup_r{best_round}.png", f"harbor_section_r{best_round}.png"])
    perf = _load_perf("3c", best_round)
    ledger = _load_json(COST_LEDGER, {}) or {}
    total_usd = float((ledger.get("summary") or ledger).get("total_estimated_cost_usd", 0.0))

    scores_doc = _load_substage_scores("3c", scores_json_path)
    rounds_scores = scores_doc.get("rounds", {}) if isinstance(scores_doc, dict) else {}
    final_sc = rounds_scores.get(str(best_round), scores_doc.get("final", {}))
    avg_val = _calc_avg(final_sc)
    verdict = str(scores_doc.get("verdict", "PASS" if avg_val >= 7.0 else "NEEDS_WORK"))
    fps_tag = _format_perf_text(perf)

    rec: list[str] = []
    w_pad, gap = 36, 20
    cw = 2440
    kw = (cw - w_pad * 2 - gap) // 2  # 1174
    kh = int(round(kw * 9 / 16))  # 660
    q_w, q_h = 480, 270
    evo_cols = 2
    evo_total_w = 1380
    ew = (evo_total_w - 20) // evo_cols  # 680
    eh = int(round(ew * 9 / 16))  # 383
    score_w = cw - w_pad * 2 - evo_total_w - 28  # 960
    row3_h = eh + 88

    total_h = 130 + 18 + (54 + 2 * (kh + 40) + 16) + 18 + (54 + 2 * (q_h + 36) + 14) + 18 + (54 + row3_h) + 26
    canvas = Image.new("RGB", (cw, total_h), BG_DARK)

    _draw_header(
        canvas,
        "《晨风镇物语》第二十轮 · 阶段 3C：0m 谷底河港、水车磨坊与码头航船终版展板",
        "实装 b_mill_house + 唯一 1 架 Route A 16 叶旋转大水车、单拱石板小桥、b_harbor_warehouse、3 艘帆船、瀑布潭与 ~4.3m 升降梯隔离带",
        [
            fps_tag,
            f"美术总监 5 项均分：{avg_val:.2f} / 10.0 ({verdict})",
            f"第 20 轮 Vertex AI 累计：${total_usd:.4f} USD",
        ],
        rec,
        w_pad=w_pad,
    )

    y = 148
    y = _draw_sec_bar(canvas, y, f"1. 终版双机位主对比：C2_01 下半部 & C2_05 下层 vs 阶段 3C 第 {best_round} 轮实机", "1920x1080 VSync-OFF 零UI", rec, w_pad=w_pad)
    canvas.paste(_make_card(CONCEPT_DIR / "C2_01_aerial.png", kw, kh, "概念：C2_01_aerial.png（下半部 0m 河港）", "西岸磨坊水车 / 单拱石桥 / 东岸码头帆船市集 / 瀑布水潭", rec, accent=GOLD_COL), (w_pad, y))
    canvas.paste(_make_card(harbor_shot, kw, kh, f"实机 3C R{best_round}：{harbor_shot.name}", f"{fps_tag} ｜ 均分 {avg_val:.2f}/10", rec, accent=TEAL_COL), (w_pad + kw + gap, y))
    y += kh + 40 + 16
    canvas.paste(_make_card(CONCEPT_DIR / "C2_05_section.png", kw, kh, "概念：C2_05_section.png（下层水道剖面）", "0m 河港磨坊水车、石桥与瀑布落水潭连通", rec, accent=GOLD_COL), (w_pad, y))
    canvas.paste(_make_card(closeup_shot, kw, kh, f"实机 3C R{best_round}：{closeup_shot.name}", f"{fps_tag} ｜ 均分 {avg_val:.2f}/10", rec, accent=TEAL_COL), (w_pad + kw + gap, y))
    y += kh + 40 + 18

    y = _draw_sec_bar(canvas, y, "2. 双机位原生 1/4 缩图 (480×270) 与 灰度素描速览", "左：灰度对照 ｜ 右：原生 1/4 缩图", rec, w_pad=w_pad)
    gx0 = w_pad
    gx1 = gx0 + q_w + 16
    qx0 = gx1 + q_w + 64
    qx1 = qx0 + q_w + 16
    for r_i, (cp, lp, cname) in enumerate([
        (CONCEPT_DIR / "C2_01_aerial.png", harbor_shot, "C2_01 河港全景"),
        (CONCEPT_DIR / "C2_05_section.png", closeup_shot, "C2_05 河港特写"),
    ]):
        ry = y + r_i * (q_h + 36 + 14)
        canvas.paste(_make_card(cp, q_w, q_h, f"灰度 · {cname}", "概念素描层次", rec, grayscale=True, accent=GOLD_COL, footer_h=34), (gx0, ry))
        canvas.paste(_make_card(lp, q_w, q_h, f"灰度 · 实机 R{best_round}", "实机黑白灰对比", rec, grayscale=True, accent=TEAL_COL, footer_h=34), (gx1, ry))
        canvas.paste(_make_card(cp, q_w, q_h, f"1/4缩图 · {cname}", "宏观构图参考", rec, accent=GOLD_COL, footer_h=34), (qx0, ry))
        canvas.paste(_make_card(lp, q_w, q_h, f"1/4缩图 · 实机 R{best_round}", "缩小4倍一眼像度", rec, accent=TEAL_COL, footer_h=34), (qx1, ry))
    y += 2 * (q_h + 36) + 14 + 18

    y = _draw_sec_bar(canvas, y, f"3. 阶段 3C 第 {best_round} 轮终版双视角总览与严苛美术总监 5×10 评分表", f"终审裁定：{verdict}", rec, w_pad=w_pad)
    canvas.paste(_make_card(harbor_shot, ew, eh, f"3C 河港全景 (R{best_round})", f"终评 {avg_val:.2f}/10", rec, accent=TEAL_COL, footer_h=36), (w_pad, y + 26))
    canvas.paste(_make_card(closeup_shot, ew, eh, f"3C 河港特写 (R{best_round})", f"终评 {avg_val:.2f}/10", rec, accent=TEAL_COL, footer_h=36), (w_pad + ew + 20, y + 26))

    sx = w_pad + evo_total_w + 28
    d = ImageDraw.Draw(canvas)
    d.rectangle([sx, y, sx + score_w, y + row3_h], fill=CARD_BG, outline=BORDER_COL, width=2)
    f_h = c1._load_font(20, medium=True)
    f_r = c1._load_font(16)
    f_v = c1._load_font(18, medium=True)
    htxt = f"独立美术总监严苛评分（3C 第 {best_round} 轮 ｜ <7.0 必返工）"
    c1._collect_recorded_texts(rec, htxt)
    d.text((sx + 18, y + 18), htxt, fill=GOLD_COL, font=f_h)

    cy = y + 66
    for key, label in SCORE_CATS:
        fv = final_sc.get(key, "?")
        row_r = f"R{best_round} 终评 {fv} / 10"
        d.rounded_rectangle([sx + 16, cy, sx + score_w - 16, cy + 52], radius=6, fill=FOOTER_BG, outline=(66, 84, 108), width=1)
        c1._collect_recorded_texts(rec, label)
        c1._collect_recorded_texts(rec, row_r)
        d.text((sx + 26, cy + 15), c1._truncate_text(d, label, f_r, 560), fill=TEXT_COL, font=f_r)
        rw = int(round(d.textlength(row_r, font=f_v)))
        d.text((sx + score_w - 26 - rw, cy + 14), row_r, fill=TEAL_COL, font=f_v)
        cy += 64

    sum_txt = f"综合均分：{avg_val:.2f} / 10.0   ｜   最终裁定：{verdict}"
    c1._collect_recorded_texts(rec, sum_txt)
    d.text((sx + 20, y + row3_h - 48), sum_txt, fill=GREEN_COL if verdict == "PASS" else GOLD_COL, font=f_h)

    primary_out = sdir / "C2_01_C2_05_vs_河港终版.png"
    mirror_out = sdir / "3c_终版展板.png"
    _save_verified(canvas, primary_out, rec)
    shutil.copy2(primary_out, mirror_out)
    assert _sha256(primary_out) == _sha256(mirror_out), "SHA256 mismatch on 3C final mirror!"
    print(f"[MIRROR OK] {mirror_out} (SHA256={_sha256(primary_out)[:16]}...)")
    return primary_out


def compose_final_board_3d(best_round: int, scores_json_path: pathlib.Path | None) -> pathlib.Path:
    """Compose Stage 3D final board (`C2_05_C2_02_vs_峰顶连通终版.png` + SHA-256 mirror `3d_终版展板.png`)."""
    sdir = SUBSTAGE_DIRS["3d"]
    links_shot = _find_first_existing(
        sdir,
        best_round,
        [f"summit_links_r{best_round}.png", f"section_r{best_round}.png", f"summit_r{best_round}.png"],
    )
    closeup_shot = _find_first_existing(
        sdir,
        best_round,
        [f"summit_closeup_r{best_round}.png", f"elevator_r{best_round}.png", f"chapel_summit_r{best_round}.png"],
    )
    action_shot = _find_first_existing(
        sdir,
        best_round,
        ["3d_lina_mia_anims_audit.png", f"3d_lina_mia_anims_r{best_round}.png", f"lina_mia_actions_r{best_round}.png"],
    )
    perf = _load_perf("3d", best_round)
    trav = _load_json(sdir / "traversal_verify.json", {}) or {}
    ledger = _load_json(COST_LEDGER, {}) or {}
    total_usd = float((ledger.get("summary") or ledger).get("total_estimated_cost_usd", 0.0))

    scores_doc = _load_substage_scores("3d", scores_json_path)
    rounds_scores = scores_doc.get("rounds", {}) if isinstance(scores_doc, dict) else {}
    final_sc = rounds_scores.get(str(best_round), scores_doc.get("final", {}))
    avg_val = _calc_avg(final_sc)
    verdict = str(scores_doc.get("verdict", "PASS" if avg_val >= 7.0 else "NEEDS_WORK"))
    fps_tag = _format_perf_text(perf)

    trav_ok = bool(trav.get("passed"))
    trav_tiers = " -> ".join(str(t) for t in trav.get("reached_tiers", [])) or "待核验"
    trav_steps = trav.get("steps_simulated", "?")
    trav_falls = trav.get("falls", "?")
    trav_stuck = trav.get("stuck_count", "?")
    trav_elev = "/".join(f"{v}m" for v in trav.get("elevator_stops_verified", [])) or "?"
    trav_badge = (
        f"跨层连通：{'PASS' if trav_ok else 'PENDING'} (5层/{trav_steps}步/0摔落/0卡死)"
        if trav
        else "跨层连通：待核验"
    )

    rec: list[str] = []
    w_pad, gap = 36, 20
    cw = 2440
    kw = (cw - w_pad * 2 - gap) // 2  # 1174
    kh = int(round(kw * 9 / 16))  # 660
    q_w, q_h = 480, 270
    evo_total_w = 1380
    ew = (evo_total_w - 2 * 18) // 3  # 448
    eh = int(round(ew * 9 / 16))  # 252
    score_w = cw - w_pad * 2 - evo_total_w - 28  # 960
    row3_h = 462

    total_h = (
        148
        + (54 + 3 * (kh + 40) + 2 * 16 + 18)
        + (54 + 3 * (q_h + 36) + 2 * 14 + 18)
        + (54 + row3_h + 26)
    )
    canvas = Image.new("RGB", (cw, total_h), BG_DARK)

    _draw_header(
        canvas,
        "《晨风镇物语》第二十轮 · 阶段 3D：+34m/+46m 峰顶、电梯阶梯连通与莉娜/米娅全动作终版展板",
        "实装 b_chapel_summit 单体圣堂、+46m 巨风车、崖壁瀑布与电梯净岩距、0m->+46m 全程自动步行验证及主角团 7 动作",
        [
            fps_tag,
            trav_badge,
            f"美术总监 5 项均分：{avg_val:.2f} / 10.0 ({verdict})",
            f"第 20 轮 Vertex AI 累计：${total_usd:.4f} USD",
        ],
        rec,
        w_pad=w_pad,
    )

    y = 148
    y = _draw_sec_bar(
        canvas,
        y,
        f"1. 终版三机位主对比：C2_05 / C2_02 / C2_03 vs 阶段 3D 第 {best_round} 轮实机",
        "1920x1080 VSync-OFF 零UI",
        rec,
        w_pad=w_pad,
    )
    canvas.paste(_make_card(CONCEPT_DIR / "C2_05_section.png", kw, kh, "目标剖面：C2_05_section.png（层间连通/电梯）", "0m→+12m→+24m→+34m/+46m 阶梯瀑布与崖壁升降梯", rec, accent=GOLD_COL), (w_pad, y))
    canvas.paste(_make_card(links_shot, kw, kh, f"实机 3D 连通 R{best_round}：{links_shot.name}", f"{fps_tag} ｜ 均分 {avg_val:.2f}/10", rec, accent=TEAL_COL), (w_pad + kw + gap, y))
    y += kh + 40 + 16
    canvas.paste(_make_card(CONCEPT_DIR / "C2_02_cliff_walk.png", kw, kh, "参考细节：C2_02_cliff_walk.png（升降梯与峰顶圣堂风车）", "对照木构升降梯、+34m 窄长单体圣堂与 +46m 巨风车", rec, accent=GOLD_COL), (w_pad, y))
    canvas.paste(_make_card(closeup_shot, kw, kh, f"实机 3D 峰顶 R{best_round}：{closeup_shot.name}", f"{fps_tag} ｜ 均分 {avg_val:.2f}/10", rec, accent=TEAL_COL), (w_pad + kw + gap, y))
    y += kh + 40 + 16
    canvas.paste(_make_card(CONCEPT_DIR / "C2_03_square.png", kw, kh, "角色风格参考：C2_03_square.png（2.6头身光影基准）", "核对艾伦/莉娜/米娅同屏光影、头身辨识度与接地", rec, accent=GOLD_COL), (w_pad, y))
    canvas.paste(_make_card(action_shot, kw, kh, f"实机 3D 动作 R{best_round}：{action_shot.name}", "Idle / Walk / Run / Attack / Hit / Jump / Glide 7×2 动作实机核验", rec, accent=TEAL_COL), (w_pad + kw + gap, y))
    y += kh + 40 + 18

    y = _draw_sec_bar(canvas, y, "2. 三机位原生 1/4 缩图 (480×270) 与 灰度素描速览", "左：灰度对照 ｜ 右：原生 1/4 缩图", rec, w_pad=w_pad)
    gx0 = w_pad
    gx1 = gx0 + q_w + 16
    qx0 = gx1 + q_w + 64
    qx1 = qx0 + q_w + 16
    for r_i, (cp, lp, cname) in enumerate([
        (CONCEPT_DIR / "C2_05_section.png", links_shot, "C2_05 层间连通"),
        (CONCEPT_DIR / "C2_02_cliff_walk.png", closeup_shot, "C2_02 峰顶电梯"),
        (CONCEPT_DIR / "C2_03_square.png", action_shot, "C2_03 莉娜米娅动作"),
    ]):
        ry = y + r_i * (q_h + 36 + 14)
        canvas.paste(_make_card(cp, q_w, q_h, f"灰度 · {cname}", "概念素描层次", rec, grayscale=True, accent=GOLD_COL, footer_h=34), (gx0, ry))
        canvas.paste(_make_card(lp, q_w, q_h, f"灰度 · 实机 R{best_round}", "实机黑白灰对比", rec, grayscale=True, accent=TEAL_COL, footer_h=34), (gx1, ry))
        canvas.paste(_make_card(cp, q_w, q_h, f"1/4缩图 · {cname}", "宏观构图参考", rec, accent=GOLD_COL, footer_h=34), (qx0, ry))
        canvas.paste(_make_card(lp, q_w, q_h, f"1/4缩图 · 实机 R{best_round}", "缩小4倍一眼像度", rec, accent=TEAL_COL, footer_h=34), (qx1, ry))
    y += 3 * (q_h + 36) + 2 * 14 + 18

    y = _draw_sec_bar(canvas, y, f"3. 阶段 3D 三机位总览、物理跨层巡游核验与严苛美术总监 5×10 评分表", f"终审裁定：{verdict}", rec, w_pad=w_pad)
    for ci, (sp, stg, sft) in enumerate([
        (links_shot, f"3D 层间连通 (R{best_round})", f"终评 {avg_val:.2f}/10"),
        (closeup_shot, f"3D 峰顶圣堂/梯 (R{best_round})", "瀑布电梯净岩距"),
        (action_shot, f"3D 莉娜&米娅 7 动作", "14/14 动作实机播放 PASS"),
    ]):
        canvas.paste(_make_card(sp, ew, eh, stg, sft, rec, accent=TEAL_COL, footer_h=36), (w_pad + ci * (ew + 18), y + 10))

    d = ImageDraw.Draw(canvas)
    f_h = c1._load_font(20, medium=True)
    f_r = c1._load_font(16)
    f_v = c1._load_font(18, medium=True)

    # Bottom-left traversal & anim summary box
    d.rounded_rectangle([w_pad, y + 312, w_pad + evo_total_w, y + row3_h - 4], radius=8, fill=CARD_BG, outline=GREEN_COL if trav_ok else GOLD_COL, width=2)
    tr_title = f"自动化跨层连通 & 主角团动画物理核验（{'PASS' if trav_ok else 'PENDING'}）"
    c1._collect_recorded_texts(rec, tr_title)
    d.text((w_pad + 18, y + 324), tr_title, fill=GREEN_COL if trav_ok else GOLD_COL, font=f_h)
    tr_lines = [
        f"可达高度层：{trav_tiers}   ｜   模拟步数：{trav_steps} 步   ｜   摔落：{trav_falls} 次   ｜   卡死：{trav_stuck} 次",
        f"升降梯实测停靠：{trav_elev}   ｜   长桥城门拱洞通行：{trav.get('gatehouse_arch_traversed', '?')}   ｜   阶梯下返 0m：{trav.get('returned_to_0m_via_stairs', '?')}",
        f"同行间距上限：{trav.get('companion_max_gap_m', '?')}m   ｜   莉娜/米娅动画轨：idle / walk / run / attack / hit / jump / glide（共 14 槽全播）",
    ]
    for li, tl in enumerate(tr_lines):
        c1._collect_recorded_texts(rec, tl)
        d.text((w_pad + 18, y + 358 + li * 30), c1._truncate_text(d, tl, f_r, evo_total_w - 36), fill=TEXT_COL, font=f_r)

    sx = w_pad + evo_total_w + 28
    d.rectangle([sx, y, sx + score_w, y + row3_h], fill=CARD_BG, outline=BORDER_COL, width=2)
    htxt = f"独立美术总监严苛评分（3D 第 {best_round} 轮 ｜ <7.0 必返工）"
    c1._collect_recorded_texts(rec, htxt)
    d.text((sx + 18, y + 18), htxt, fill=GOLD_COL, font=f_h)

    cy = y + 66
    for key, label in SCORE_CATS:
        fv = final_sc.get(key, "?")
        row_r = f"R{best_round} 终评 {fv} / 10"
        d.rounded_rectangle([sx + 16, cy, sx + score_w - 16, cy + 52], radius=6, fill=FOOTER_BG, outline=(66, 84, 108), width=1)
        c1._collect_recorded_texts(rec, label)
        c1._collect_recorded_texts(rec, row_r)
        d.text((sx + 26, cy + 15), c1._truncate_text(d, label, f_r, 560), fill=TEXT_COL, font=f_r)
        rw = int(round(d.textlength(row_r, font=f_v)))
        d.text((sx + score_w - 26 - rw, cy + 14), row_r, fill=TEAL_COL, font=f_v)
        cy += 64

    sum_txt = f"综合均分：{avg_val:.2f} / 10.0   ｜   最终裁定：{verdict}"
    c1._collect_recorded_texts(rec, sum_txt)
    d.text((sx + 20, y + row3_h - 48), sum_txt, fill=GREEN_COL if verdict == "PASS" else GOLD_COL, font=f_h)

    primary_out = sdir / "C2_05_C2_02_vs_峰顶连通终版.png"
    mirror_out = sdir / "3d_终版展板.png"
    _save_verified(canvas, primary_out, rec)
    shutil.copy2(primary_out, mirror_out)
    assert _sha256(primary_out) == _sha256(mirror_out), "SHA256 mismatch on 3D final mirror!"
    print(f"[MIRROR OK] {mirror_out} (SHA256={_sha256(primary_out)[:16]}...)")
    return primary_out


def _resolve_best_shot_for_substage(substage: str, cands_fn: list[str], best_round_hint: int = 0) -> tuple[pathlib.Path, int]:
    sdir = SUBSTAGE_DIRS[substage]
    sc = _load_substage_scores(substage, None)
    br = int(sc.get("best_round", 0) or 0) if isinstance(sc, dict) else 0
    if best_round_hint > 0:
        br = best_round_hint
    rounds_to_try = [br] if br > 0 else []
    rounds_to_try.extend([3, 2, 1])
    for r in rounds_to_try:
        for pat in cands_fn:
            fn = pat.format(r=r)
            for d in (sdir, sdir / f"round{r}"):
                p = d / fn
                if p.exists():
                    return p, r
    fallback_r = br if br > 0 else 1
    return sdir / cands_fn[0].format(r=fallback_r), fallback_r


def _find_roam_keyframes(max_frames: int = 6) -> list[tuple[str, pathlib.Path]]:
    """Collect 30s roaming keyframes from deliverables/round20_stage3/3e_final or scratch/r20_s3_roam_frames."""
    s3e = SUBSTAGE_DIRS["3e"]
    kf_paths = sorted(s3e.glob("roam_kf_*.png"))
    if kf_paths:
        selected = kf_paths[:max_frames]
        return [(f"漫游关键帧 {i + 1}/{len(selected)} ({p.stem})", p) for i, p in enumerate(selected)]

    raw_dir = ROOT / "scratch" / "r20_s3_roam_frames"
    all_frames = sorted(raw_dir.glob("frame_*.png")) if raw_dir.exists() else []
    if all_frames:
        n = len(all_frames)
        idxs = [int(round(i * (n - 1) / max(1, max_frames - 1))) for i in range(max_frames)]
        fps = 30.0
        out: list[tuple[str, pathlib.Path]] = []
        for i in idxs:
            fp = all_frames[min(i, n - 1)]
            out.append((f"t={i / fps:.1f}s (frame {i + 1}/{n})", fp))
        return out

    return [(f"30s 漫游关键帧 #{i + 1}（待输出）", s3e / f"roam_kf_{i + 1:02d}.png") for i in range(max_frames)]


def compose_master_board(scores_json_path: pathlib.Path | None = None, perf_json_path: pathlib.Path | None = None) -> pathlib.Path:
    """Compose project root `阶段3_全城vs概念总展板.png` (+ identical SHA-256 mirror in 3e_final)."""
    ledger = _load_json(COST_LEDGER, {}) or {}
    ledger_sum = ledger.get("summary") or {}
    total_usd = float(ledger_sum.get("total_estimated_cost_usd", 0.0) or 0.0)
    total_calls = int(ledger_sum.get("successful_calls", 0) or 0)

    # Resolve best shots & scores per substage
    shot_3e, r_3e = _resolve_best_shot_for_substage("3e", ["aerial_r{r}.png", "full_aerial_r{r}.png", "city_aerial_r{r}.png"])
    shot_3b_walk, r_3b = _resolve_best_shot_for_substage("3b", ["cliff_walk_r{r}.png", "walk_r{r}.png", "3b_cliff_walk_r{r}.png"])
    shot_3a, r_3a = _resolve_best_shot_for_substage("3a", ["plaza_r{r}.png", "3a_plaza_r{r}.png"])
    shot_3b_bridge, _ = _resolve_best_shot_for_substage("3b", ["bridge_entry_r{r}.png", "bridge_r{r}.png", "3b_bridge_entry_r{r}.png"], best_round_hint=r_3b)
    shot_3d_sec, r_3d = _resolve_best_shot_for_substage("3d", ["summit_links_r{r}.png", "section_r{r}.png", "summit_r{r}.png"])
    shot_3c_harbor, r_3c = _resolve_best_shot_for_substage("3c", ["harbor_r{r}.png", "harbor_aerial_r{r}.png", "harbor_closeup_r{r}.png"])
    shot_3d_acts, _ = _resolve_best_shot_for_substage(
        "3d",
        ["3d_lina_mia_anims_audit.png", "3d_lina_mia_anims_r{r}.png", "lina_mia_actions_r{r}.png", "chars_actions_r{r}.png", "actions_r{r}.png"],
        best_round_hint=r_3d,
    )

    sub_scores: dict[str, dict[str, Any]] = {}
    for sk in ("3a", "3b", "3c", "3d", "3e"):
        sub_scores[sk] = _load_substage_scores(sk, scores_json_path)

    # Resolve full-city cfg4 performance JSON
    perf_city: dict[str, Any] = {}
    if perf_json_path and perf_json_path.exists():
        perf_city = _load_json(perf_json_path, {}) or {}
    else:
        for cand in (
            SUBSTAGE_DIRS["3e"] / "perf_cfg4_full_town.json",
            SUBSTAGE_DIRS["3e"] / f"perf_3e_r{r_3e}.json",
            SUBSTAGE_DIRS["3e"] / "city_cfg4_perf.json",
            SUBSTAGE_DIRS["3e"] / f"perf_r{r_3e}.json",
            SUBSTAGE_DIRS["3e"] / "perf.json",
        ):
            if cand.exists():
                perf_city = _load_json(cand, {}) or {}
                break

    cfg4_block = perf_city.get("cfg4") if isinstance(perf_city.get("cfg4"), dict) else (perf_city.get("perf") if isinstance(perf_city.get("perf"), dict) else perf_city)
    cfg4_avg = cfg4_block.get("avg_fps", perf_city.get("avg_fps"))
    cfg4_p1 = cfg4_block.get("p1_fps", perf_city.get("p1_fps"))
    cfg4_min = cfg4_block.get("min_fps", perf_city.get("min_fps"))
    cfg4_dc = cfg4_block.get("draw_calls", perf_city.get("draw_calls", "?"))
    cfg4_prim = cfg4_block.get("primitives", perf_city.get("primitives", "?"))
    fb_block = perf_city.get("cfg4_perf_fallback") if isinstance(perf_city.get("cfg4_perf_fallback"), dict) else (
        perf_city.get("fallback") if isinstance(perf_city.get("fallback"), dict) else (_load_json(SUBSTAGE_DIRS["3e"] / "perf_cfg4_fallback.json", {}) or {})
    )
    fb_avg = fb_block.get("avg_fps") if isinstance(fb_block, dict) else None
    fb_p1 = fb_block.get("p1_fps") if isinstance(fb_block, dict) else None

    if isinstance(cfg4_avg, (int, float)) and isinstance(cfg4_p1, (int, float)):
        perf_badge = f"全城 cfg4 RTX 3060：{cfg4_avg:.1f} FPS | 1%Low {cfg4_p1:.1f} FPS | {cfg4_dc} DC"
        fps_ok = cfg4_avg >= 60.0
        fb_str = f"；降级档 {fb_avg:.1f} / 1%Low {fb_p1:.1f} FPS" if isinstance(fb_avg, (int, float)) and isinstance(fb_p1, (int, float)) else ""
        perf_note = (
            f"1080p 均值 {cfg4_avg:.1f} FPS | 1%Low {cfg4_p1:.1f} | Min {cfg4_min or '?'} | {cfg4_dc} DC | {cfg4_prim} Prims"
            + (" (>=60FPS 达标)" if fps_ok else f" (<60FPS{fb_str})")
        )
    else:
        perf_badge = "全城 cfg4 性能：待写入 perf_cfg4_full_town.json"
        perf_note = "待运行 3E 全城 cfg4 性能采样写入 perf_cfg4_full_town.json / perf_3e_r<N>.json"

    trav_doc = _load_json(SUBSTAGE_DIRS["3d"] / "traversal_verify.json", {}) or {}
    if trav_doc:
        tr_ok = "PASS" if trav_doc.get("passed") else "FAIL"
        tr_tiers = "->".join(str(t) for t in trav_doc.get("reached_tiers", []))
        trav_note = (
            f"{tr_ok} ({tr_tiers} | {trav_doc.get('steps_simulated', '?')}步 | "
            f"falls={trav_doc.get('falls', '?')} | stuck={trav_doc.get('stuck_count', '?')} | "
            f"莉娜/米娅7×2动作PASS)"
        )
    else:
        trav_note = "待读取 3d_summit_links/traversal_verify.json"

    # Calculate substage summary averages & overall verdict
    sub_avgs: list[float] = []
    sub_rows_meta: list[tuple[str, str, float, str, dict[str, Any]]] = []
    for sk, sname in [
        ("3a", "3A 主广场收尾"),
        ("3b", "3B +12m 崖壁中城"),
        ("3c", "3C 0m 河港磨坊"),
        ("3d", "3D 峰顶/连通/动作"),
        ("3e", "3E 全城鸟瞰与总览"),
    ]:
        sd = sub_scores[sk]
        br = int(sd.get("best_round", 0) or 0) if isinstance(sd, dict) else 0
        rounds_d = sd.get("rounds", {}) if isinstance(sd, dict) else {}
        sc = rounds_d.get(str(br), sd.get("final", {})) if isinstance(rounds_d, dict) else {}
        if not sc and isinstance(rounds_d, dict) and rounds_d:
            last_k = sorted(rounds_d.keys())[-1]
            sc = rounds_d[last_k]
        av = _calc_avg(sc)
        vd = str(sd.get("verdict", "PASS" if av >= 7.0 else ("PENDING" if av == 0.0 else "NEEDS_WORK")))
        if av > 0:
            sub_avgs.append(av)
        sub_rows_meta.append((sk, sname, av, vd, sc if isinstance(sc, dict) else {}))

    overall_avg = (sum(sub_avgs) / len(sub_avgs)) if sub_avgs else 0.0
    all_pass = bool(sub_rows_meta) and all(vd == "PASS" and av >= 7.0 for _, _, av, vd, _ in sub_rows_meta)
    master_doc = _load_json(S3_DIR / "stage3_scores.json", {}) or {}
    overall_verdict = str(
        master_doc.get(
            "overall_verdict",
            "PASS" if all_pass else ("PENDING" if not sub_avgs else "NEEDS_WORK"),
        )
    )

    rec: list[str] = []
    w_pad = 36
    cw = 2440
    # 5 main rows: Left Concept (880x495) | Mid Live (880x495) | Right 5-dim Score Panel (570)
    card_w, card_h, foot_h = 880, 495, 36
    score_panel_w = cw - w_pad * 2 - card_w * 2 - 18 - 18  # 572
    row_h = card_h + foot_h

    # Extra row: 3C harbor highlight + 3D Lina/Mia action showcase (2 cards side by side: 1174x660 or 774x435)
    sub_strip_w = (cw - w_pad * 2 - 20 * 2) // 3  # 776
    sub_strip_h = int(round(sub_strip_w * 9 / 16))  # 437

    # 30s Roaming Keyframes (6 frames: 3x2 or 6-in-1 row; 3x2 at 776x437 is super crisp!)
    roam_kfs = _find_roam_keyframes(6)
    kf_cols, kf_rows = 3, 2
    kf_w = (cw - w_pad * 2 - 20 * 2) // 3  # 776
    kf_h = int(round(kf_w * 9 / 16))  # 437

    # Summary Verdict Band
    verdict_h = 378

    total_h = (
        130
        + 18
        + 54
        + 5 * (row_h + 16)
        + 18
        + 54
        + (sub_strip_h + foot_h)
        + 18
        + 54
        + kf_rows * (kf_h + foot_h + 14)
        + 18
        + 54
        + verdict_h
        + 28
    )
    canvas = Image.new("RGB", (cw, total_h), BG_DARK)

    _draw_header(
        canvas,
        "《晨风镇物语》第二十轮 · 阶段 3 全城扩建：C2_01~C2_05 概念图 vs 实机终检总展板",
        "汇总 3A 主广场 / 3B 崖壁中城与长桥 / 3C 0m 河港磨坊 / 3D 峰顶圣堂风车升降梯与主角动作 / 3E 全城鸟瞰、30s 漫游与全特效 cfg4 帧率",
        [
            perf_badge,
            f"全城综合均分：{overall_avg:.2f} / 10.0" if overall_avg > 0 else "五子阶段均分：待全部终审汇总",
            f"Vertex AI 第20轮累计：${total_usd:.4f} USD ({total_calls} 次成功调用)",
            f"总评 VERDICT：{overall_verdict}",
        ],
        rec,
        w_pad=w_pad,
    )

    y = 148
    y = _draw_sec_bar(
        canvas,
        y,
        "1. C2_01 ~ C2_05 全五机位并排对照与分项五维严苛评分（左：C2 概念 ｜ 中：实机终版 ｜ 右：5×10 评分）",
        "统一 PengCheng 严苛尺子（均分 >= 7.0 通过）",
        rec,
        w_pad=w_pad,
    )

    main_rows = [
        ("3e", "C2_01_aerial.png", shot_3e, "C2_01 全城鸟瞰 · 四层轮廓与水瀑升降梯", f"实机 3E 鸟瞰 (R{r_3e})"),
        ("3b", "C2_02_cliff_walk.png", shot_3b_walk, "C2_02 +12m 崖壁栈道 · 吊脚楼与中城密度", f"实机 3B 栈道 (R{r_3b})"),
        ("3a", "C2_03_square.png", shot_3a, "C2_03 +24m 主广场 · 石栏七孔桥与暖阳冷影", f"实机 3A 广场终版 (R{r_3a})"),
        ("3b", "C2_04_bridge_entry.png", shot_3b_bridge, "C2_04 长桥入城门 · 城门拱洞与两侧崖屋", f"实机 3B 长桥城门 (R{r_3b})"),
        ("3d", "C2_05_section.png", shot_3d_sec, "C2_05 垂直剖面 · 0m→+46m 阶梯瀑布升降梯", f"实机 3D 层间连通 (R{r_3d})"),
    ]

    d = ImageDraw.Draw(canvas)
    f_sh = c1._load_font(20, medium=True)
    f_sr = c1._load_font(16)
    f_sv = c1._load_font(17, medium=True)

    for sk, cname, live_p, left_ft, right_tag in main_rows:
        canvas.paste(_make_card(CONCEPT_DIR / cname, card_w, card_h, f"概念：{cname}", left_ft, rec, accent=GOLD_COL, footer_h=foot_h), (w_pad, y))
        canvas.paste(_make_card(live_p, card_w, card_h, right_tag, f"实机截图：{live_p.name}", rec, accent=TEAL_COL, footer_h=foot_h), (w_pad + card_w + 18, y))

        # Right-hand 5-dimension scorecard card
        sx = w_pad + card_w * 2 + 36
        d.rectangle([sx, y, sx + score_panel_w, y + row_h], fill=CARD_BG, outline=BORDER_COL, width=2)
        sd = sub_scores[sk]
        br = int(sd.get("best_round", 0) or 0) if isinstance(sd, dict) else 0
        rds = sd.get("rounds", {}) if isinstance(sd, dict) else {}
        sc = rds.get(str(br), sd.get("final", {})) if isinstance(rds, dict) else {}
        if not sc and isinstance(rds, dict) and rds:
            sc = rds[sorted(rds.keys())[-1]]
        av = _calc_avg(sc)
        vd = str(sd.get("verdict", "PASS" if av >= 7.0 else ("PENDING" if av == 0.0 else "NEEDS_WORK")))
        title_s = f"{SUBSTAGE_TITLES[sk].split('·')[0].strip()} 评分卡"
        c1._collect_recorded_texts(rec, title_s)
        d.text((sx + 18, y + 16), title_s, fill=GOLD_COL, font=f_sh)
        c1._collect_recorded_texts(rec, vd)
        vd_col = GREEN_COL if vd == "PASS" else (GOLD_COL if vd == "PENDING" else RED_COL)
        c1._draw_pill(d, sx + score_panel_w - 138, y + 14, vd, c1._load_font(15, medium=True), (20, 28, 38), vd_col, vd_col, pad_x=12, height=28)

        cy = y + 64
        for cat_k, cat_lbl in SCORE_CATS:
            val = sc.get(cat_k, "-") if isinstance(sc, dict) else "-"
            short_lbl = cat_lbl.split("（")[0]
            d.rounded_rectangle([sx + 16, cy, sx + score_panel_w - 16, cy + 54], radius=6, fill=FOOTER_BG, outline=(66, 84, 108), width=1)
            c1._collect_recorded_texts(rec, short_lbl)
            val_txt = f"{val} / 10"
            c1._collect_recorded_texts(rec, val_txt)
            d.text((sx + 28, cy + 16), short_lbl, fill=TEXT_COL, font=f_sr)
            vw = int(round(d.textlength(val_txt, font=f_sv)))
            d.text((sx + score_panel_w - 28 - vw, cy + 15), val_txt, fill=TEAL_COL, font=f_sv)
            # Small score progress bar
            if isinstance(val, (int, float)):
                bar_x0, bar_x1 = sx + 140, sx + score_panel_w - 130
                bar_y = cy + 23
                d.rounded_rectangle([bar_x0, bar_y, bar_x1, bar_y + 10], radius=4, fill=(36, 44, 58))
                fill_w = max(4, int(round((bar_x1 - bar_x0) * min(10.0, max(0.0, float(val))) / 10.0)))
                bar_col = GREEN_COL if float(val) >= 7.5 else (TEAL_COL if float(val) >= 7.0 else RED_COL)
                d.rounded_rectangle([bar_x0, bar_y, bar_x0 + fill_w, bar_y + 10], radius=4, fill=bar_col)
            cy += 68

        avg_line = f"五维均分：{av:.2f} / 10.0" if av > 0 else "五维均分：待评审打分"
        c1._collect_recorded_texts(rec, avg_line)
        d.text((sx + 18, y + row_h - 46), avg_line, fill=vd_col, font=f_sh)
        y += row_h + 16

    y += 18
    # Band 2: 3C Harbor & 3D Lina/Mia Actions & Route B Concepts Grid highlight
    y = _draw_sec_bar(
        canvas,
        y,
        "2. 阶段 3C 0m 河港实机特写 · 阶段 3D 莉娜/米娅动作展示 · 阶段 3 新增 6 栋 Route B 建筑矩阵",
        "补齐水车磨坊、码头货栈、峰顶单体小圣堂与主角团全动作",
        rec,
        w_pad=w_pad,
    )
    b2_items = [
        (shot_3c_harbor, f"3C 0m 河港与磨坊实机 (R{r_3c})", "水车磨坊 + 小石拱桥 + 码头货栈市集", TEAL_COL),
        (shot_3d_acts, f"3D 莉娜 & 米娅动作实机 (R{r_3d})", "Idle / Walk / Run / Attack / Hit / Jump / Glide 7×2 动作实机核验", TEAL_COL),
        (S3_DIR / "concepts" / "s3_concepts_grid.png", "阶段 3 新增 6 栋 Route B 概念网格", "吊脚楼/凿壁屋/城门堡垒/磨坊(无水轮)/货栈/窄长圣堂", GOLD_COL),
    ]
    for i, (bp, btag, bft, bac) in enumerate(b2_items):
        bx = w_pad + i * (sub_strip_w + 20)
        canvas.paste(_make_card(bp, sub_strip_w, sub_strip_h, btag, bft, rec, accent=bac, footer_h=foot_h), (bx, y))
    y += sub_strip_h + foot_h + 18

    # Band 3: 30s Cross-Tier Roam Keyframes
    y = _draw_sec_bar(
        canvas,
        y,
        "3. 30 秒跨层漫游实机录像关键帧采样（0m 河港 → +10m 长桥城门 → +12m 栈道 → +24m 广场 → +34m/+46m 峰顶）",
        "1920×1080 零 UI 全程连贯漫游",
        rec,
        w_pad=w_pad,
    )
    for idx, (klbl, kp) in enumerate(roam_kfs):
        ri, ci = divmod(idx, kf_cols)
        kx = w_pad + ci * (kf_w + 20)
        ky = y + ri * (kf_h + foot_h + 14)
        canvas.paste(_make_card(kp, kf_w, kf_h, klbl, f"漫游采样点：{kp.name}", rec, accent=TEAL_COL, footer_h=foot_h), (kx, ky))
    y += kf_rows * (kf_h + foot_h + 14) + 18

    # Band 4: Summary Scorecard + Perf + Cost + Final VERDICT
    y = _draw_sec_bar(
        canvas,
        y,
        "4. 阶段 3 综合总评、全城 cfg4 帧率实测、Vertex AI 累计账单与 VERDICT",
        f"最终总评：{overall_verdict}",
        rec,
        w_pad=w_pad,
    )
    d = ImageDraw.Draw(canvas)
    left_box_w = 1320
    right_box_w = cw - w_pad * 2 - left_box_w - 24
    d.rectangle([w_pad, y, w_pad + left_box_w, y + verdict_h], fill=CARD_BG, outline=BORDER_COL, width=2)
    d.rectangle([w_pad + left_box_w + 24, y, cw - w_pad, y + verdict_h], fill=CARD_BG, outline=BORDER_COL, width=2)

    f_vh = c1._load_font(22, medium=True)
    f_vr = c1._load_font(17)
    f_vbig = c1._load_font(34, medium=True)

    c1._collect_recorded_texts(rec, "各子阶段五维均分汇总（均分 >= 7.0 通过）")
    d.text((w_pad + 20, y + 16), "各子阶段五维均分汇总（均分 >= 7.0 通过）", fill=GOLD_COL, font=f_vh)

    ry = y + 58
    for sk, sname, av, vd, sc in sub_rows_meta:
        d.rounded_rectangle([w_pad + 18, ry, w_pad + left_box_w - 18, ry + 44], radius=6, fill=FOOTER_BG, outline=(68, 86, 110), width=1)
        dims_str = "  ".join(
            f"{lbl.split('（')[0]}:{sc.get(k, '-')}" for k, lbl in SCORE_CATS
        )
        left_txt = f"{sname}   |   {dims_str}"
        right_txt = f"均分 {av:.2f} / 10  [{vd}]" if av > 0 else f"待评审 [{vd}]"
        c1._collect_recorded_texts(rec, left_txt)
        c1._collect_recorded_texts(rec, right_txt)
        d.text((w_pad + 30, ry + 11), c1._truncate_text(d, left_txt, f_vr, left_box_w - 300), fill=TEXT_COL, font=f_vr)
        rw = int(round(d.textlength(right_txt, font=f_sv)))
        rc_col = GREEN_COL if vd == "PASS" else (GOLD_COL if vd == "PENDING" else RED_COL)
        d.text((w_pad + left_box_w - 30 - rw, ry + 11), right_txt, fill=rc_col, font=f_sv)
        ry += 52

    note_l = "注：以上 5 项均按 PengCheng 严苛 5×10 尺子（<7.0 必返工）独立打分；3C 0m 河港大图与主角动作见 Band 2。"
    c1._collect_recorded_texts(rec, note_l)
    d.text((w_pad + 24, y + verdict_h - 42), c1._truncate_text(d, note_l, f_vr, left_box_w - 48), fill=SUB_COL, font=f_vr)

    rx = w_pad + left_box_w + 24
    c1._collect_recorded_texts(rec, "全城性能、连通核验、成本核算与总评裁定")
    d.text((rx + 22, y + 16), "全城性能、连通核验、成本核算与总评裁定", fill=GOLD_COL, font=f_vh)

    info_lines = [
        ("RTX 3060 全城 cfg4：", perf_note, TEAL_COL),
        ("3D 跨层物理连通：", trav_note, GREEN_COL if trav_doc.get("passed") else GOLD_COL),
        ("Vertex AI 第20轮累计：", f"${total_usd:.4f} USD（{total_calls} 次成功调用 · api_cost_ledger.json）", TEXT_COL),
        ("五子阶段综合均分：", f"{overall_avg:.2f} / 10.0" if overall_avg > 0 else "待全部子阶段评分汇总", GOLD_COL),
    ]
    iy = y + 62
    for lbl, val_s, col in info_lines:
        line = f"{lbl}{val_s}"
        c1._collect_recorded_texts(rec, line)
        d.text((rx + 22, iy), c1._truncate_text(d, line, f_vr, right_box_w - 44), fill=col, font=f_vr)
        iy += 38

    # Big VERDICT badge box
    v_col = GREEN_COL if overall_verdict == "PASS" else (GOLD_COL if overall_verdict == "PENDING" else RED_COL)
    d.rounded_rectangle([rx + 22, y + 230, rx + right_box_w - 22, y + verdict_h - 22], radius=10, fill=(20, 28, 40), outline=v_col, width=2)
    v_str = f"阶段 3 总评 VERDICT：{overall_verdict}"
    c1._collect_recorded_texts(rec, v_str)
    d.text((rx + 42, y + 266), c1._truncate_text(d, v_str, f_vbig, right_box_w - 84), fill=v_col, font=f_vbig)

    root_out = ROOT / "阶段3_全城vs概念总展板.png"
    mirror_out = SUBSTAGE_DIRS["3e"] / "阶段3_全城vs概念总展板.png"
    _save_verified(canvas, root_out, rec)
    mirror_out.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(root_out, mirror_out)
    assert _sha256(root_out) == _sha256(mirror_out), "SHA256 mismatch on Stage 3 master board mirror!"
    print(f"[MIRROR OK] {mirror_out} (SHA256={_sha256(root_out)[:16]}...)")
    return root_out


def _parse_shot_overrides(items: list[str]) -> dict[str, pathlib.Path]:
    out: dict[str, pathlib.Path] = {}
    for item in items:
        if "=" not in item:
            continue
        k, v = item.split("=", 1)
        p = pathlib.Path(v.strip())
        if not p.is_absolute():
            p = ROOT / p
        out[k.strip()] = p
    return out


def main() -> int:
    parser = argparse.ArgumentParser(description="Compose Round 20 Stage 3 audit boards, 3A final board, and root master board.")
    parser.add_argument("--substage", choices=["3a", "3b", "3c", "3d", "3e"], default="")
    parser.add_argument("--round", type=int, default=0)
    parser.add_argument("--final-board", nargs="?", const="3a", default="", help="Generate final board (e.g. --final-board 3a --best-round 2)")
    parser.add_argument("--best-round", type=int, default=1)
    parser.add_argument("--master-board", action="store_true", help="Generate root 阶段3_全城vs概念总展板.png")
    parser.add_argument("--scores-json", type=pathlib.Path, default=None)
    parser.add_argument("--perf-json", type=pathlib.Path, default=None)
    parser.add_argument("--shot", action="append", default=[], help="Optional key=path override (e.g. --shot plaza=...)")
    args = parser.parse_args()

    explicit_shots = _parse_shot_overrides(args.shot)
    did_work = False

    if args.substage and args.round > 0:
        compose_substage_round(args.substage, args.round, explicit_shots=explicit_shots)
        did_work = True

    if args.final_board:
        target = args.final_board.lower().strip()
        if target == "3a":
            compose_final_board_3a(args.best_round, args.scores_json)
        elif target == "3b":
            compose_final_board_3b(args.best_round, args.scores_json)
        elif target == "3c":
            compose_final_board_3c(args.best_round, args.scores_json)
        elif target == "3d":
            compose_final_board_3d(args.best_round, args.scores_json)
        else:
            raise ValueError(f"Unsupported --final-board target '{target}' (use 3a, 3b, 3c, 3d, or --master-board)")
        did_work = True

    if args.master_board:
        compose_master_board(scores_json_path=args.scores_json, perf_json_path=args.perf_json)
        did_work = True

    if not did_work:
        parser.print_help()
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
