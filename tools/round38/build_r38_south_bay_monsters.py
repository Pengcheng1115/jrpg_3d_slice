#!/usr/bin/env python3
"""Build Round 38 Phase 3 South Bay Archipelago Sea Monster Sprite Sheets (8-Col x 4-Row, 768x384 RGBA8).

Ingests the 4 Flow-approved 1376x768 #FF00FF chroma-key masters from
`deliverables/round38/south_bay/gen_raw/` using 2D connected-component extraction
(cleanly separating overlapping X-projections like `mon_reef_siren`'s coral trident!):
  - mon_coral_crab_master.jpg     -> mon_coral_crab_sheet.png     (~58px tall, grounded y_max=92)
  - mon_tide_jelly_master.jpg     -> mon_tide_jelly_sheet.png     (~70px tall, hovering y_max=84)
  - mon_reef_siren_master.jpg     -> mon_reef_siren_sheet.png     (~78px tall, grounded y_max=92)
  - mon_tide_leviathan_master.jpg -> mon_tide_leviathan_sheet.png (~88px tall, grounded y_max=92)

Outputs:
  - godot_project/assets/round38_south_bay/sprites/chars/mon_{...}_sheet.png (768x384, Mip-0 RGBA8)
  - deliverables/round38/south_bay/qa/r38_sea_monsters_qa.png (4x nearest-neighbor alongside R38 Aren & Baron)
  - deliverables/round38/south_bay/qa/r38_sea_monsters_metrics.json
"""

from __future__ import annotations

import json
import math
from collections import deque
from pathlib import Path
from typing import Dict, List, Tuple

import numpy as np
from PIL import Image, ImageDraw, ImageFont

REPO_ROOT = Path(__file__).resolve().parents[2]
RAW_DIR = REPO_ROOT / "deliverables" / "round38" / "south_bay" / "gen_raw"
OUT_DIR = REPO_ROOT / "godot_project" / "assets" / "round38_south_bay" / "sprites" / "chars"
R38_HERO_DIR = REPO_ROOT / "godot_project" / "assets" / "round38_heroes" / "sprites" / "chars"
QA_DIR = REPO_ROOT / "deliverables" / "round38" / "south_bay" / "qa"

CELL_W = 96
CELL_H = 96
COLS = 8
ROWS = 4

SPECS = [
    {
        "key": "mon_coral_crab",
        "name_zh": "珊瑚巨螯蟹 (Lv.9 · 1.05m)",
        "raw": "mon_coral_crab_master.jpg",
        "target_h": 58,
        "max_w": 84,
        "foot_y": 92,
        "hover": False,
        "stride_dx": 2.2,
    },
    {
        "key": "mon_tide_jelly",
        "name_zh": "潮汐星水母 (Lv.10 · 1.38m)",
        "raw": "mon_tide_jelly_master.jpg",
        "target_h": 70,
        "max_w": 76,
        "foot_y": 84,
        "hover": True,
        "stride_dx": 2.0,
    },
    {
        "key": "mon_reef_siren",
        "name_zh": "深礁海妖精 (Lv.12 · 1.72m)",
        "raw": "mon_reef_siren_master.jpg",
        "target_h": 78,
        "max_w": 84,
        "foot_y": 92,
        "hover": False,
        "stride_dx": 2.4,
    },
    {
        "key": "mon_tide_leviathan",
        "name_zh": "深渊潮汐巨兽·阿奎拉 (Lv.15 Boss · 2.55m)",
        "raw": "mon_tide_leviathan_master.jpg",
        "target_h": 88,
        "max_w": 88,
        "foot_y": 92,
        "hover": False,
        "stride_dx": 2.2,
    },
]


def _extract_five_poses_2d(img_path: Path, min_area: int = 1200) -> List[np.ndarray]:
    """Border-connected flood-fill chroma-key extraction on #FF00FF so interior pink coral/fins stay 100% solid!"""
    arr = np.asarray(Image.open(img_path).convert("RGB"), dtype=np.uint8)
    h, w, _ = arr.shape
    r = arr[:, :, 0].astype(np.int16)
    g = arr[:, :, 1].astype(np.int16)
    b = arr[:, :, 2].astype(np.int16)

    mag_ex = np.minimum(r, b) - g
    bg_cand = ((r > 148) & (b > 138) & (mag_ex > 38)) | ((mag_ex > 24) & ((r + b) > 190))

    # Border-connected flood-fill: ONLY background reachable from image edges (or large exterior pockets) becomes transparent;
    # interior pink coral highlights (e.g. mon_coral_crab back shell) stay 100% opaque!
    bg = np.zeros((h, w), dtype=bool)
    q_bg = deque()
    for x in range(w):
        if bg_cand[0, x]:
            bg[0, x] = True
            q_bg.append((0, x))
        if bg_cand[h - 1, x]:
            bg[h - 1, x] = True
            q_bg.append((h - 1, x))
    for y in range(1, h - 1):
        if bg_cand[y, 0]:
            bg[y, 0] = True
            q_bg.append((y, 0))
        if bg_cand[y, w - 1]:
            bg[y, w - 1] = True
            q_bg.append((y, w - 1))
    while q_bg:
        cy, cx = q_bg.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not bg[ny, nx] and bg_cand[ny, nx]:
                bg[ny, nx] = True
                q_bg.append((ny, nx))

    # Also clear closed interior PURE-magenta loops (e.g. gap between arm & torso/weapon) using strict pure-magenta threshold
    pure_mag = (r > 195) & (b > 185) & (g < 75) & (mag_ex > 120)
    bg = bg | pure_mag

    fg = ~bg
    # Trim tiny generator corner watermark dots in bottom-right 18x18px
    fg[max(0, h - 18) :, max(0, w - 18) :] = False

    # Remove 1px magenta halo fringe touching bg
    bg_pad = np.pad(bg, 1, mode="constant", constant_values=True)
    near_bg = (
        bg_pad[:-2, 1:-1]
        | bg_pad[2:, 1:-1]
        | bg_pad[1:-1, :-2]
        | bg_pad[1:-1, 2:]
        | bg_pad[:-2, :-2]
        | bg_pad[:-2, 2:]
        | bg_pad[2:, :-2]
        | bg_pad[2:, 2:]
    )
    fg[fg & near_bg & (mag_ex > 14)] = False

    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    rgba[:, :, :3] = arr
    rgba[fg, 3] = 255

    # Despill residual magenta fringe on boundary foreground pixels
    pink_cast = fg & (mag_ex > 10) & near_bg
    if np.any(pink_cast):
        rgba[pink_cast, 0] = np.clip(np.minimum(r[pink_cast], g[pink_cast] + 18), 0, 255).astype(np.uint8)
        rgba[pink_cast, 2] = np.clip(np.minimum(b[pink_cast], g[pink_cast] + 10), 0, 255).astype(np.uint8)

    # 8-connected components via fast BFS
    lbl = np.zeros((h, w), dtype=np.int32)
    cid = 0
    comps: List[Dict] = []
    for yy in range(h):
        xs_row = np.flatnonzero(fg[yy])
        for xx_np in xs_row:
            xx = int(xx_np)
            if lbl[yy, xx] != 0:
                continue
            cid += 1
            q = deque([(yy, xx)])
            lbl[yy, xx] = cid
            cnt = 0
            x0 = x1 = xx
            y0 = y1 = yy
            sum_x = 0.0
            sum_y = 0.0
            while q:
                cy, cx = q.popleft()
                cnt += 1
                sum_x += cx
                sum_y += cy
                if cx < x0:
                    x0 = cx
                if cx > x1:
                    x1 = cx
                if cy < y0:
                    y0 = cy
                if cy > y1:
                    y1 = cy
                y_lo, y_hi = max(0, cy - 1), min(h, cy + 2)
                x_lo, x_hi = max(0, cx - 1), min(w, cx + 2)
                sub_m = fg[y_lo:y_hi, x_lo:x_hi] & (lbl[y_lo:y_hi, x_lo:x_hi] == 0)
                if np.any(sub_m):
                    ny_offs, nx_offs = np.where(sub_m)
                    for dy, dx in zip(ny_offs.tolist(), nx_offs.tolist()):
                        ny, nx = y_lo + dy, x_lo + dx
                        lbl[ny, nx] = cid
                        q.append((ny, nx))
            comps.append(
                {
                    "id": cid,
                    "cnt": cnt,
                    "x0": x0,
                    "y0": y0,
                    "x1": x1,
                    "y1": y1,
                    "cx": sum_x / max(1, cnt),
                    "cy": sum_y / max(1, cnt),
                }
            )

    # Select top 5 largest components as the 5 poses, and merge tiny nearby sparks/spores (<min_area) to nearest pose!
    majors = sorted([c for c in comps if c["cnt"] >= min_area], key=lambda c: c["cnt"], reverse=True)[:5]
    majors.sort(key=lambda c: c["cx"])
    if len(majors) != 5:
        raise RuntimeError(f"{img_path.name}: expected 5 major components, found {len(majors)} (all={len(comps)})")

    major_ids = {m["id"]: idx for idx, m in enumerate(majors)}
    group_ids: List[List[int]] = [[m["id"]] for m in majors]
    for c in comps:
        if c["id"] in major_ids or c["cnt"] < 14:
            continue
        # Merge small detached lightning sparks / detached pearls into nearest major pose if within 95px
        best_i = -1
        best_d = 1e9
        for idx, m in enumerate(majors):
            dx = max(0.0, m["x0"] - c["x1"], c["x0"] - m["x1"])
            dy = max(0.0, m["y0"] - c["y1"], c["y0"] - m["y1"])
            d = math.hypot(dx, dy)
            if d < best_d:
                best_d = d
                best_i = idx
        if best_i >= 0 and best_d <= 65.0:
            group_ids[best_i].append(c["id"])

    poses: List[np.ndarray] = []
    for idx in range(5):
        mask = np.isin(lbl, group_ids[idx])
        ys, xs = np.where(mask)
        y0, y1 = int(ys.min()), int(ys.max())
        x0, x1 = int(xs.min()), int(xs.max())
        crop = np.zeros((y1 - y0 + 1, x1 - x0 + 1, 4), dtype=np.uint8)
        sub_m = mask[y0 : y1 + 1, x0 : x1 + 1]
        crop[sub_m] = rgba[y0 : y1 + 1, x0 : x1 + 1][sub_m]
        poses.append(crop)
    return poses


def _pixelize_pose(crop: np.ndarray, scale: float, max_w: int, max_h: int) -> np.ndarray:
    """Crisp pixel-art downsampling with cluster-aware binary alpha & warm dark-ink outline guard."""
    sh, sw, _ = crop.shape
    eff_s = min(scale, max_w / max(1.0, sw), max_h / max(1.0, sh))
    tw = max(12, int(round(sw * eff_s)))
    th = max(12, int(round(sh * eff_s)))

    # Premultiplied-safe downscale: average RGB only over opaque source pixels (zero black/magenta bleed!)
    alpha_f = (crop[:, :, 3] > 127).astype(np.float32)
    rgb_f = crop[:, :, :3].astype(np.float32) * alpha_f[:, :, None]

    # Box-resample via PIL float images for clean anti-aliased interior color, then binary alpha threshold
    a_im = Image.fromarray((alpha_f * 255.0).astype(np.uint8), mode="L").resize((tw, th), Image.Resampling.BOX)
    a_ds = np.asarray(a_im, dtype=np.float32) / 255.0

    out = np.zeros((th, tw, 4), dtype=np.uint8)
    for ch in range(3):
        c_im = Image.fromarray(np.clip(rgb_f[:, :, ch], 0, 255).astype(np.uint8), mode="L").resize((tw, th), Image.Resampling.BOX)
        c_ds = np.asarray(c_im, dtype=np.float32)
        valid = a_ds >= 0.42
        out[valid, ch] = np.clip(np.rint(c_ds[valid] / np.maximum(a_ds[valid], 0.05)), 0, 255).astype(np.uint8)
    op = a_ds >= 0.42
    out[op, 3] = 255
    out[~op] = (0, 0, 0, 0)

    # Prune tiny detached speck clusters (< 5px area) so crab coral tips & jelly lightning arcs stay crisp with 0 stray dots
    op = out[:, :, 3] > 127
    if np.any(op):
        clbl = np.zeros((th, tw), dtype=np.int32)
        ccid = 0
        for yy in range(th):
            for xx in range(tw):
                if not op[yy, xx] or clbl[yy, xx] != 0:
                    continue
                ccid += 1
                cq = deque([(yy, xx)])
                clbl[yy, xx] = ccid
                pts = [(yy, xx)]
                while cq:
                    cy, cx = cq.popleft()
                    for ny in range(max(0, cy - 1), min(th, cy + 2)):
                        for nx in range(max(0, cx - 1), min(tw, cx + 2)):
                            if op[ny, nx] and clbl[ny, nx] == 0:
                                clbl[ny, nx] = ccid
                                cq.append((ny, nx))
                                pts.append((ny, nx))
                if len(pts) < 5:
                    for py, px in pts:
                        out[py, px] = (0, 0, 0, 0)

    # Subtle warm ink luminance floor on outer silhouette pixels (>= 42 warm luma, binary alpha)
    op = out[:, :, 3] > 127
    if np.any(op):
        p2 = np.pad(op, 1, mode="constant", constant_values=False)
        ring = op & ~(p2[:-2, 1:-1] & p2[2:, 1:-1] & p2[1:-1, :-2] & p2[1:-1, 2:])
        rgb_o = out[:, :, :3].astype(np.float32)
        luma = 0.299 * rgb_o[:, :, 0] + 0.587 * rgb_o[:, :, 1] + 0.114 * rgb_o[:, :, 2]
        # Darken overly bright (>185) silhouette rim pixels slightly toward warm sepia ink so edges stay crisp!
        hi_rim = ring & (luma > 185.0)
        if np.any(hi_rim):
            rgb_o[hi_rim] = rgb_o[hi_rim] * 0.62 + np.array([34.0, 26.0, 20.0]) * 0.38
        lo_rim = ring & (luma < 42.0)
        if np.any(lo_rim):
            warm = np.array([1.06, 0.96, 0.88], dtype=np.float32)
            wl = float(0.299 * warm[0] + 0.587 * warm[1] + 0.114 * warm[2])
            rgb_o[lo_rim] = np.clip(rgb_o[lo_rim] + ((42.0 - luma[lo_rim]) / wl)[:, None] * warm[None, :], 0, 255)
        out[:, :, :3] = np.rint(rgb_o).astype(np.uint8)
    return out


def _place_in_cell(sprite: np.ndarray, foot_y: int, dx: int = 0, dy: int = 0) -> np.ndarray:
    cell = np.zeros((CELL_H, CELL_W, 4), dtype=np.uint8)
    sh, sw, _ = sprite.shape
    op = sprite[:, :, 3] > 127
    if not np.any(op):
        return cell
    ys, xs = np.where(op)
    cx = int(round((xs.min() + xs.max()) * 0.5))
    y_bot = int(ys.max())
    ox = (CELL_W // 2 - cx) + dx
    oy = (foot_y - y_bot) + dy
    # Keep >= 2px inside all borders so zero edge_touch ever happens
    ox = max(2 - int(xs.min()), min((CELL_W - 3) - int(xs.max()), ox))
    oy = max(2 - int(ys.min()), min((CELL_H - 3) - int(ys.max()), oy))
    for y in range(sh):
        ty = oy + y
        if ty < 2 or ty >= CELL_H - 2:
            continue
        for x in range(sw):
            tx = ox + x
            if tx < 2 or tx >= CELL_W - 2:
                continue
            if sprite[y, x, 3] > 127:
                cell[ty, tx] = sprite[y, x]
    return cell


def _smooth_stance_shift(cell: np.ndarray, top_dx: float = 0.0, mid_dy: float = 0.0, hover: bool = False) -> np.ndarray:
    """Continuous foot-anchored (or floating) pixel-accurate motion frame with ZERO horizontal seam tears."""
    op = cell[:, :, 3] > 127
    if not np.any(op):
        return cell.copy()
    ys, _ = np.where(op)
    y_top, y_bot = int(ys.min()), int(ys.max())
    span = max(1.0, float(y_bot - y_top))
    out = np.zeros_like(cell)
    for y in range(2, CELL_H - 2):
        u = 1.0 if hover else max(0.0, min(1.0, (y_bot - y) / span))
        u_curve = u * u if not hover else (0.5 + 0.5 * math.sin(u * math.pi))
        sx_off = int(round(top_dx * u_curve))
        sy_off = int(round(mid_dy * (1.0 if hover else u)))
        src_y = y - sy_off
        if src_y < 0 or src_y >= CELL_H:
            continue
        for x in range(2, CELL_W - 2):
            src_x = x - sx_off
            if 0 <= src_x < CELL_W and cell[src_y, src_x, 3] > 127:
                out[y, x] = cell[src_y, src_x]
    return out


def _build_monster_sheet(spec: Dict) -> Tuple[np.ndarray, Dict]:
    raw_path = RAW_DIR / spec["raw"]
    poses = _extract_five_poses_2d(raw_path)
    p_front, p_back, p_right, p_atk, p_grd = poses

    # Compute ONE shared scale from pose 0 (front idle) so all 5 poses maintain consistent proportions.
    # For tall-weapon attack poses (like Leviathan's raised halberd), allow up to 92px cell height so body doesn't shrink!
    base_scale = spec["target_h"] / max(1.0, float(p_front.shape[0]))
    s_front = _pixelize_pose(p_front, base_scale, spec["max_w"], CELL_H - 6)
    s_back = _pixelize_pose(p_back, base_scale, spec["max_w"], CELL_H - 6)
    s_right = _pixelize_pose(p_right, base_scale, spec["max_w"], CELL_H - 6)
    s_left = s_right[:, ::-1].copy()
    atk_scale = base_scale * (1.12 if spec["key"] == "mon_tide_leviathan" else 1.0)
    s_atk_r = _pixelize_pose(p_atk, atk_scale, spec["max_w"] + 4, CELL_H - 4)
    s_atk_l = s_atk_r[:, ::-1].copy()
    s_grd_f = _pixelize_pose(p_grd, base_scale, spec["max_w"], CELL_H - 6)
    s_grd_l = s_grd_f[:, ::-1].copy()

    foot_y = int(spec["foot_y"])
    hover = bool(spec["hover"])
    sdx = float(spec["stride_dx"])

    sheet = np.zeros((ROWS * CELL_H, COLS * CELL_W, 4), dtype=np.uint8)
    row_bases = [
        (0, s_front, s_atk_r, s_grd_f),   # Row 0: Front / Down
        (1, s_back, s_back, s_back),      # Row 1: Back / Up
        (2, s_right, s_atk_r, s_grd_f),   # Row 2: Right
        (3, s_left, s_atk_l, s_grd_l),    # Row 3: Left
    ]
    for r_idx, base_sp, atk_sp, grd_sp in row_bases:
        c0 = _place_in_cell(base_sp, foot_y)
        c1 = _smooth_stance_shift(c0, top_dx=0.0, mid_dy=-1.2 if hover else -0.8, hover=hover)
        c2 = _smooth_stance_shift(c0, top_dx=sdx, mid_dy=-1.5, hover=hover)
        c3 = _smooth_stance_shift(c0, top_dx=0.0, mid_dy=0.8 if hover else 0.0, hover=hover)
        c4 = _smooth_stance_shift(c0, top_dx=-sdx, mid_dy=-1.5, hover=hover)
        c5 = _smooth_stance_shift(c0, top_dx=0.0, mid_dy=1.0 if hover else 0.0, hover=hover)
        if r_idx == 1:
            # Back attack/guard: smooth foot-anchored lunge & brace without tearing armor/cloaks
            c6 = _smooth_stance_shift(c0, top_dx=2.8, mid_dy=-2.0, hover=hover)
            c7 = _smooth_stance_shift(c0, top_dx=-1.5, mid_dy=1.5, hover=hover)
        else:
            c6 = _place_in_cell(atk_sp, foot_y)
            c7 = _place_in_cell(grd_sp, foot_y)
        for col_i, cell_img in enumerate([c0, c1, c2, c3, c4, c5, c6, c7]):
            sheet[r_idx * CELL_H : (r_idx + 1) * CELL_H, col_i * CELL_W : (col_i + 1) * CELL_W] = cell_img

    # Strict QA metrics
    semi_a = int(np.sum((sheet[:, :, 3] > 0) & (sheet[:, :, 3] < 255)))
    op = sheet[:, :, 3] == 255
    r_c, g_c, b_c = sheet[:, :, 0].astype(np.int16), sheet[:, :, 1].astype(np.int16), sheet[:, :, 2].astype(np.int16)
    mag_cnt = int(np.sum(op & ((np.minimum(r_c, b_c) - g_c) > 45) & (r_c > 150) & (b_c > 150)))
    c0_op = sheet[:CELL_H, :CELL_W, 3] == 255
    ys0, xs0 = np.where(c0_op)
    vis_h = int(ys0.max() - ys0.min() + 1) if len(ys0) else 0
    edge_touch = []
    for ri in range(ROWS):
        for ci in range(COLS):
            sub_a = sheet[ri * CELL_H : (ri + 1) * CELL_H, ci * CELL_W : (ci + 1) * CELL_W, 3] > 127
            if np.any(sub_a[0, :]) or np.any(sub_a[-1, :]) or np.any(sub_a[:, 0]) or np.any(sub_a[:, -1]):
                edge_touch.append(f"r{ri}c{ci}")
    metrics = {
        "key": spec["key"],
        "size": f"{sheet.shape[1]}x{sheet.shape[0]}",
        "visual_h_px": vis_h,
        "foot_y_px": int(ys0.max()) if len(ys0) else 0,
        "semi_alpha": semi_a,
        "magenta": mag_cnt,
        "edge_touch": edge_touch,
    }
    return sheet, metrics


def _load_zh_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for p in [
        REPO_ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf",
        Path("C:/Windows/Fonts/msyhbd.ttc"),
    ]:
        if p.exists():
            try:
                return ImageFont.truetype(str(p), size)
            except Exception:
                pass
    return ImageFont.load_default()


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    QA_DIR.mkdir(parents=True, exist_ok=True)

    all_metrics = []
    sheets: List[Tuple[Dict, np.ndarray]] = []
    for spec in SPECS:
        sheet, m = _build_monster_sheet(spec)
        out_p = OUT_DIR / f"{spec['key']}_sheet.png"
        Image.fromarray(sheet, mode="RGBA").save(out_p)
        all_metrics.append(m)
        sheets.append((spec, sheet))
        print(f"[R38 SOUTH MONSTER] {spec['key']} -> {out_p.name} | {m}")

    # Compose 3x nearest-neighbor QA board showing Front / Back / Right / Attack / Guard alongside R38 Aren & Baron
    scale_q = 3
    tile = CELL_W * scale_q
    pad = 16
    header_h = 84
    cols_show = [("正面待机", 0, 0), ("背面", 1, 0), ("右侧行走", 2, 2), ("攻击招式(Col6)", 2, 6), ("格挡防御(Col7)", 0, 7)]
    W = pad + len(cols_show) * (tile + pad) + 280
    H = header_h + len(sheets) * (tile + 44) + 32
    board = Image.new("RGBA", (W, H), (28, 44, 62, 255))
    draw = ImageDraw.Draw(board)
    ft = _load_zh_font(28)
    fs = _load_zh_font(18)
    draw.rectangle([0, 0, W, header_h], fill=(16, 36, 56, 255))
    draw.text((22, 16), "《晨风镇物语》R38 第三阶段 · 南湾群岛 4 只新海系怪物 96×96 切图验收板（3× 最近邻）", fill=(255, 245, 212), font=ft)
    draw.text((22, 52), "0 点数 Nano Banana 2.1 母版 + 2D 连通域切分 | 与 128×128 重做主角同框比对画风与辨识度", fill=(150, 224, 246), font=fs)

    aren_cell = None
    aren_p = R38_HERO_DIR / "aren_sheet.png"
    if aren_p.exists():
        ai = Image.open(aren_p).convert("RGBA").crop((0, 0, 128, 128)).resize((int(128 * 2.1), int(128 * 2.1)), Image.Resampling.NEAREST)
        aren_cell = ai

    for ri, (spec, sheet) in enumerate(sheets):
        y0 = header_h + 14 + ri * (tile + 44)
        draw.text((pad, y0), f"{spec['name_zh']}  ({all_metrics[ri]['visual_h_px']}px, semi_a={all_metrics[ri]['semi_alpha']}, mag={all_metrics[ri]['magenta']})", fill=(255, 236, 175), font=fs)
        for ci, (lbl_t, r_i, c_i) in enumerate(cols_show):
            x0 = pad + ci * (tile + pad)
            cy0 = y0 + 28
            # Warm beach/stone checkerboard backdrop so transparency & ink outlines pop clearly
            draw.rectangle([x0, cy0, x0 + tile, cy0 + tile], fill=(214, 200, 172, 255), outline=(92, 136, 170, 255), width=2)
            cell = Image.fromarray(sheet[r_i * CELL_H : (r_i + 1) * CELL_H, c_i * CELL_W : (c_i + 1) * CELL_W], mode="RGBA")
            cell_big = cell.resize((tile, tile), Image.Resampling.NEAREST)
            board.alpha_composite(cell_big, (x0, cy0))
            if ri == 0:
                draw.text((x0 + 6, cy0 + 4), lbl_t, fill=(24, 42, 62), font=fs)
        # Reference Aren on far right for style check
        rx0 = pad + len(cols_show) * (tile + pad)
        cy0 = y0 + 28
        draw.rectangle([rx0, cy0, rx0 + 260, cy0 + tile], fill=(196, 186, 164, 255), outline=(228, 194, 112, 255), width=2)
        if aren_cell is not None:
            board.alpha_composite(aren_cell, (rx0 - 4, cy0 + tile - aren_cell.height))
        draw.text((rx0 + 8, cy0 + 4), "风格参照: 新艾伦", fill=(24, 42, 62), font=fs)

    qa_path = QA_DIR / "r38_sea_monsters_qa.png"
    board.convert("RGB").save(qa_path)
    (QA_DIR / "r38_sea_monsters_metrics.json").write_text(json.dumps(all_metrics, ensure_ascii=False, indent=2), encoding="utf-8")
    print("[R38 SOUTH MONSTER QA BOARD]", qa_path)


if __name__ == "__main__":
    main()
