#!/usr/bin/env python3
"""Build true stroke-order reveal calligraphy maps for Round 5 Item #8 skill banners.

Uses:
  - MaShanZheng-Regular.ttf (SIL OFL-1.1) for crisp 4x-supersampled alpha masks
  - hanzi-writer-data@2.0.1 stroke medians & SVG bounds (ARPHICPL.TXT) for authentic
    Chinese character stroke order (char -> stroke -> start-to-end brush trajectory)

Channel layout (lossless RGBA PNG):
  R = reveal_time in [0.02, 0.98] mapped to [5..250] (dilated into alpha==0 margin)
  G = interior stroke-core distance strength [0..255] (Euclidean distance to ink edge)
  B = normalized character index [0..255]
  A = MaShanZheng-Regular.ttf 4x-supersampled anti-aliased alpha mask
"""

from __future__ import annotations

import hashlib
import json
import math
import re
from pathlib import Path
from typing import Any

import numpy as np
import requests
from PIL import Image, ImageDraw, ImageFont

PROJECT_ROOT = Path(r"C:\Users\82362\.gemini\antigravity\scratch\jrpg_3d_slice")
GODOT_ROOT = PROJECT_ROOT / "godot_project"
FONTS_DIR = GODOT_ROOT / "assets" / "fonts" / "round5_ui"
MSZ_PATH = FONTS_DIR / "MaShanZheng-Regular.ttf"
WK_MED_PATH = FONTS_DIR / "LXGWWenKaiGB-Medium.ttf"
WK_REG_PATH = FONTS_DIR / "LXGWWenKaiGB-Regular.ttf"

OUT_DIR = GODOT_ROOT / "assets" / "ui_round5" / "skill_banners" / "calligraphy"
CACHE_DIR = PROJECT_ROOT / "scratch" / "round5_ui" / "hanzi_writer_cache"
SCRATCH_DIR = PROJECT_ROOT / "scratch" / "round5_ui"

SKILLS: list[dict[str, Any]] = [
    {"id": "skill_liefengzhan", "name": "烈风斩", "element": "wind", "is_limit": False, "size": (1024, 280), "font_px": 188, "spacing": 28},
    {"id": "skill_xinghuiyuliao", "name": "星辉愈疗", "element": "light", "is_limit": False, "size": (1024, 280), "font_px": 172, "spacing": 20},
    {"id": "skill_tieweizhenji", "name": "铁卫震击", "element": "earth", "is_limit": False, "size": (1024, 280), "font_px": 172, "spacing": 20},
    {"id": "skill_chenfengheji", "name": "晨风合击", "element": "limit", "is_limit": True, "size": (1440, 380), "font_px": 252, "spacing": 34},
    {"id": "skill_huoyanzhan", "name": "火焰斩", "element": "fire", "is_limit": False, "size": (1024, 280), "font_px": 188, "spacing": 28},
    {"id": "skill_hanbingjian", "name": "寒冰箭", "element": "ice", "is_limit": False, "size": (1024, 280), "font_px": 188, "spacing": 28},
    {"id": "skill_leitingshan", "name": "雷霆闪", "element": "lightning", "is_limit": False, "size": (1024, 280), "font_px": 188, "spacing": 28},
    {"id": "skill_shengguangpo", "name": "圣光破", "element": "light", "is_limit": False, "size": (1024, 280), "font_px": 188, "spacing": 28},
]


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def load_char_data(ch: str) -> dict[str, Any]:
    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    p = CACHE_DIR / f"{ch}.json"
    if not p.exists():
        r = requests.get(
            f"https://cdn.jsdelivr.net/npm/hanzi-writer-data@2.0/{ch}.json",
            headers={"User-Agent": "Mozilla/5.0"},
            timeout=20,
        )
        r.raise_for_status()
        p.write_bytes(r.content)
    return json.loads(p.read_text(encoding="utf-8"))


def parse_svg_strokes_bbox(strokes: list[str]) -> tuple[float, float, float, float]:
    """Parse MakeMeAHanzi SVG stroke paths into top-down coordinates (y_topdown = 900 - y_font)."""
    xs: list[float] = []
    ys: list[float] = []
    for path_str in strokes:
        tokens = re.findall(r"[A-Za-z]|-?\d+(?:\.\d+)?", path_str)
        i = 0
        cmd = ""
        while i < len(tokens):
            t = tokens[i]
            if t.isalpha():
                cmd = t
                i += 1
                continue
            if cmd in ("M", "L", "T"):
                xs.append(float(t))
                ys.append(900.0 - float(tokens[i + 1]))
                i += 2
            elif cmd == "Q":
                xs.extend([float(tokens[i]), float(tokens[i + 2])])
                ys.extend([900.0 - float(tokens[i + 1]), 900.0 - float(tokens[i + 3])])
                i += 4
            elif cmd == "C":
                xs.extend([float(tokens[i]), float(tokens[i + 2]), float(tokens[i + 4])])
                ys.extend([900.0 - float(tokens[i + 1]), 900.0 - float(tokens[i + 3]), 900.0 - float(tokens[i + 5])])
                i += 6
            else:
                i += 1
    return min(xs), min(ys), max(xs), max(ys)


def polyline_length(pts: np.ndarray) -> float:
    if len(pts) < 2:
        return 1.0
    diffs = np.diff(pts, axis=0)
    return float(np.sum(np.hypot(diffs[:, 0], diffs[:, 1])))


def point_to_stroke_dist_and_u(
    px: np.ndarray, py: np.ndarray, pts: np.ndarray
) -> tuple[np.ndarray, np.ndarray]:
    """For N ink pixels (px, py), return (min_dist, arc_u in [0, 1]) along polyline pts (K, 2)."""
    if len(pts) < 2:
        d = np.hypot(px - pts[0, 0], py - pts[0, 1])
        return d, np.full_like(d, 0.5)

    segs_a = pts[:-1]  # (S, 2)
    segs_b = pts[1:]   # (S, 2)
    ab = segs_b - segs_a  # (S, 2)
    seg_lens = np.hypot(ab[:, 0], ab[:, 1])
    cum_len = np.concatenate([[0.0], np.cumsum(seg_lens)])
    tot_len = max(1e-5, float(cum_len[-1]))
    ab_len2 = np.maximum(1e-6, ab[:, 0] ** 2 + ab[:, 1] ** 2)  # (S,)

    # Broadcast (N, 1) against (1, S)
    dx = px[:, None] - segs_a[None, :, 0]
    dy = py[:, None] - segs_a[None, :, 1]
    t = (dx * ab[None, :, 0] + dy * ab[None, :, 1]) / ab_len2[None, :]
    t_clamped = np.clip(t, 0.0, 1.0)
    proj_x = segs_a[None, :, 0] + t_clamped * ab[None, :, 0]
    proj_y = segs_a[None, :, 1] + t_clamped * ab[None, :, 1]
    dist2 = (px[:, None] - proj_x) ** 2 + (py[:, None] - proj_y) ** 2

    best_s = np.argmin(dist2, axis=1)
    idx_n = np.arange(len(px))
    best_dist = np.sqrt(dist2[idx_n, best_s])
    best_t = t_clamped[idx_n, best_s]
    arc_pos = cum_len[best_s] + best_t * seg_lens[best_s]
    u = np.clip(arc_pos / tot_len, 0.0, 1.0)
    return best_dist, u


def compute_exact_edge_distance(mask: np.ndarray) -> np.ndarray:
    """Exact Euclidean distance from every True pixel in boolean mask to nearest False pixel."""
    h, w = mask.shape
    if not np.any(mask):
        return np.zeros((h, w), dtype=np.float32)

    # Background pixels directly 4-adjacent to mask
    padded = np.pad(mask, 1, mode="constant", constant_values=False)
    adj_bg = (
        ~padded[:-2, 1:-1]
        | ~padded[2:, 1:-1]
        | ~padded[1:-1, :-2]
        | ~padded[1:-1, 2:]
    )
    edge_bg_y, edge_bg_x = np.where((~mask) & (
        np.pad(mask, 1, mode="constant", constant_values=False)[:-2, 1:-1]
        | np.pad(mask, 1, mode="constant", constant_values=False)[2:, 1:-1]
        | np.pad(mask, 1, mode="constant", constant_values=False)[1:-1, :-2]
        | np.pad(mask, 1, mode="constant", constant_values=False)[1:-1, 2:]
    ))
    ink_y, ink_x = np.where(mask)
    if len(edge_bg_x) == 0:
        return np.zeros((h, w), dtype=np.float32)

    min_d2 = np.full(len(ink_x), np.inf, dtype=np.float32)
    chunk = 1024
    bx = edge_bg_x.astype(np.float32)
    by = edge_bg_y.astype(np.float32)
    for i in range(0, len(ink_x), chunk):
        ix = ink_x[i : i + chunk].astype(np.float32)[:, None]
        iy = ink_y[i : i + chunk].astype(np.float32)[:, None]
        d2 = (ix - bx[None, :]) ** 2 + (iy - by[None, :]) ** 2
        min_d2[i : i + chunk] = np.min(d2, axis=1)

    dist = np.zeros((h, w), dtype=np.float32)
    dist[ink_y, ink_x] = np.sqrt(min_d2)
    return dist


def dilate_rgb_outward(rgb: np.ndarray, alpha: np.ndarray, radius: int = 16) -> np.ndarray:
    """Propagate nearest ink pixel RGB outward into alpha==0 margin to prevent bilinear filtering halo."""
    out = rgb.copy()
    filled = alpha > 4
    h, w = alpha.shape
    for _ in range(radius):
        unfilled = ~filled
        if not np.any(unfilled):
            break
        # 8-neighbor propagation prioritizing cardinal first
        best_found = np.zeros((h, w), dtype=bool)
        new_rgb = out.copy()
        for dy, dx in [(-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (-1, 1), (1, -1), (1, 1)]:
            src_y0 = max(0, -dy)
            src_y1 = h - max(0, dy)
            src_x0 = max(0, -dx)
            src_x1 = w - max(0, dx)
            dst_y0 = max(0, dy)
            dst_y1 = h - max(0, -dy)
            dst_x0 = max(0, dx)
            dst_x1 = w - max(0, -dx)

            take = unfilled[dst_y0:dst_y1, dst_x0:dst_x1] & filled[src_y0:src_y1, src_x0:src_x1] & ~best_found[dst_y0:dst_y1, dst_x0:dst_x1]
            if np.any(take):
                sl_dst = new_rgb[dst_y0:dst_y1, dst_x0:dst_x1]
                sl_src = out[src_y0:src_y1, src_x0:src_x1]
                sl_dst[take] = sl_src[take]
                best_found[dst_y0:dst_y1, dst_x0:dst_x1] |= take
        out = new_rgb
        filled |= best_found
    return out


def build_skill_map(spec: dict[str, Any]) -> dict[str, Any]:
    name: str = spec["name"]
    W, H = spec["size"]
    font_px: int = spec["font_px"]
    spacing: int = spec["spacing"]
    ss = 4  # 4x supersampled rasterization for smooth AA alpha

    font_1x = ImageFont.truetype(str(MSZ_PATH), font_px)
    font_ss = ImageFont.truetype(str(MSZ_PATH), font_px * ss)

    # Measure each char bbox at 1x to compute balanced horizontal layout
    char_boxes = []
    for ch in name:
        bb = font_1x.getbbox(ch)  # (l, t, r, b) relative to (0, 0) baseline origin
        char_boxes.append(bb)

    # Use ink-tight advance + spacing so calligraphic glyphs sit harmoniously balanced
    char_widths = [bb[2] - bb[0] for bb in char_boxes]
    total_w = sum(char_widths) + spacing * (len(name) - 1)
    start_x = (W - total_w) * 0.5

    # Vertical baseline alignment using full word tight bbox centered in H
    word_top = min(bb[1] for bb in char_boxes)
    word_bot = max(bb[3] for bb in char_boxes)
    baseline_y = (H - (word_bot - word_top)) * 0.5 - word_top

    reveal_canvas = np.zeros((H, W), dtype=np.float32)
    core_canvas = np.zeros((H, W), dtype=np.float32)
    char_idx_canvas = np.zeros((H, W), dtype=np.float32)
    alpha_canvas = np.zeros((H, W), dtype=np.float32)

    n_chars = len(name)
    char_overlap = 0.12  # 12% fluent brush transition between consecutive characters
    step = 1.0 - char_overlap
    t_min, t_max = 0.02, 0.98
    w_c = (t_max - t_min) / (1.0 + (n_chars - 1) * step)

    stroke_counts: list[int] = []
    cur_x = start_x

    for ci, ch in enumerate(name):
        bb = char_boxes[ci]
        draw_origin_x = cur_x - bb[0]
        cur_x += (bb[2] - bb[0]) + spacing

        # Render single glyph at 4x supersampling on padded local crop -> Box downsample to 1x
        pad_1x = 12
        gx0_i = max(0, int(math.floor(draw_origin_x + bb[0])) - pad_1x)
        gy0_i = max(0, int(math.floor(baseline_y + bb[1])) - pad_1x)
        gx1_i = min(W, int(math.ceil(draw_origin_x + bb[2])) + pad_1x)
        gy1_i = min(H, int(math.ceil(baseline_y + bb[3])) + pad_1x)
        cw = gx1_i - gx0_i
        ch_h = gy1_i - gy0_i

        im_ss = Image.new("L", (cw * ss, ch_h * ss), 0)
        ImageDraw.Draw(im_ss).text(
            ((draw_origin_x - gx0_i) * ss, (baseline_y - gy0_i) * ss),
            ch,
            font=font_ss,
            fill=255,
        )
        im_1x = im_ss.resize((cw, ch_h), Image.Resampling.BOX)
        a_local = np.asarray(im_1x, dtype=np.float32) / 255.0

        ink_mask = a_local > 0.02
        ys_nz, xs_nz = np.where(a_local > 0.15)
        tx0, ty0, tx1, ty1 = float(xs_nz.min()), float(ys_nz.min()), float(xs_nz.max()), float(ys_nz.max())
        tw = max(1.0, tx1 - tx0)
        th = max(1.0, ty1 - ty0)

        # Compute exact interior edge distance for core ridge & crossing resolution
        dist_bg = compute_exact_edge_distance(a_local > 0.12)
        max_ridge = max(1.0, float(np.percentile(dist_bg[a_local > 0.12], 98)))
        core_local = np.clip(dist_bg / max_ridge, 0.0, 1.0)

        # Load hanzi-writer-data strokes & medians
        cdata = load_char_data(ch)
        sx0, sy0, sx1, sy1 = parse_svg_strokes_bbox(cdata["strokes"])
        sw = max(1.0, sx1 - sx0)
        sh = max(1.0, sy1 - sy0)

        mapped_strokes: list[np.ndarray] = []
        stroke_weights: list[float] = []
        for st in cdata["medians"]:
            pts_list = []
            for mx, my in st:
                my_top = 900.0 - float(my)
                lx = tx0 + (float(mx) - sx0) / sw * tw
                ly = ty0 + (my_top - sy0) / sh * th
                pts_list.append([lx, ly])
            pts = np.asarray(pts_list, dtype=np.float32)
            mapped_strokes.append(pts)
            # Weight duration by sqrt(length) with floor so tiny dots are clearly sequenced
            stroke_weights.append(max(4.5, math.sqrt(max(1.0, polyline_length(pts)))))

        S = len(mapped_strokes)
        stroke_counts.append(S)

        # Character window [c_start, c_end] subdivided sequentially across strokes 0..S-1
        c_start = t_min + ci * step * w_c
        c_end = c_start + w_c
        w_sum = sum(stroke_weights)
        stroke_intervals: list[tuple[float, float]] = []
        acc = 0.0
        for sw_i in stroke_weights:
            s0 = c_start + (acc / w_sum) * (c_end - c_start)
            acc += sw_i
            s1 = c_start + (acc / w_sum) * (c_end - c_start)
            stroke_intervals.append((s0, s1))

        # Assign every ink pixel (a_local > 0.02) to its stroke and arc progress u
        ink_y, ink_x = np.where(ink_mask)
        px_f = ink_x.astype(np.float32)
        py_f = ink_y.astype(np.float32)
        bg_rad = dist_bg[ink_y, ink_x]

        dists = np.zeros((len(px_f), S), dtype=np.float32)
        us = np.zeros((len(px_f), S), dtype=np.float32)
        for s_idx, pts in enumerate(mapped_strokes):
            d_s, u_s = point_to_stroke_dist_and_u(px_f, py_f, pts)
            dists[:, s_idx] = d_s
            us[:, s_idx] = u_s

        min_dist = np.min(dists, axis=1)
        # Crossing resolution: if pixel lies inside stroke s's ink body (<= max(4.0, bg_rad * 1.18 + 2.0)),
        # pick the EARLIEST stroke s so intersections paint cleanly on the first stroke without notches!
        reach_tol = np.maximum(4.0, bg_rad * 1.18 + 2.0)
        inside_stroke = dists <= reach_tol[:, None]
        has_inside = np.any(inside_stroke, axis=1)
        earliest_inside = np.argmax(inside_stroke, axis=1)  # first True along axis=1
        closest_fallback = np.argmin(dists, axis=1)
        chosen_s = np.where(has_inside, earliest_inside, closest_fallback)

        idx_n = np.arange(len(px_f))
        chosen_u = us[idx_n, chosen_s]
        chosen_d = dists[idx_n, chosen_s]

        # Compute exact monotonic reveal_time within each stroke + tiny radial taper for pointed tip
        s0_arr = np.array([iv[0] for iv in stroke_intervals], dtype=np.float32)[chosen_s]
        s1_arr = np.array([iv[1] for iv in stroke_intervals], dtype=np.float32)[chosen_s]
        s_dur = s1_arr - s0_arr
        radial_lag = np.clip(chosen_d / max(1.0, max_ridge * 1.2), 0.0, 1.0) * 0.12
        # Keep strictly inside [s0, s1] so single-char strokes never overlap each other
        u_eff = np.clip(chosen_u * 0.88 + radial_lag, 0.0, 1.0)
        rev_local_vals = s0_arr + u_eff * s_dur

        rev_local = np.zeros((ch_h, cw), dtype=np.float32)
        rev_local[ink_y, ink_x] = rev_local_vals

        # Composite onto full banner canvas (disjoint glyphs, max alpha guard)
        sl_a = alpha_canvas[gy0_i:gy1_i, gx0_i:gx1_i]
        take = a_local > sl_a
        sl_a[take] = a_local[take]
        reveal_canvas[gy0_i:gy1_i, gx0_i:gx1_i][take] = rev_local[take]
        core_canvas[gy0_i:gy1_i, gx0_i:gx1_i][take] = core_local[take]
        char_val = float(ci) / max(1.0, float(n_chars - 1))
        char_idx_canvas[gy0_i:gy1_i, gx0_i:gx1_i][take] = char_val

    # Pack into uint8 RGBA and dilate RGB outward 16px into alpha==0 margin
    r_u8 = np.clip(np.round(reveal_canvas * 255.0), 0, 255).astype(np.uint8)
    g_u8 = np.clip(np.round(core_canvas * 255.0), 0, 255).astype(np.uint8)
    b_u8 = np.clip(np.round(char_idx_canvas * 255.0), 0, 255).astype(np.uint8)
    a_u8 = np.clip(np.round(alpha_canvas * 255.0), 0, 255).astype(np.uint8)

    rgb_raw = np.stack([r_u8, g_u8, b_u8], axis=-1)
    rgb_dilated = dilate_rgb_outward(rgb_raw, a_u8, radius=16)
    rgba = np.dstack([rgb_dilated, a_u8])

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    out_path = OUT_DIR / f"{spec['id']}.png"
    Image.fromarray(rgba, mode="RGBA").save(out_path, format="PNG", compress_level=6)

    return {
        "id": spec["id"],
        "skill_name": name,
        "element": spec["element"],
        "is_limit": spec["is_limit"],
        "filename": out_path.name,
        "godot_res_path": f"res://assets/ui_round5/skill_banners/calligraphy/{out_path.name}",
        "abs_path": out_path.as_posix(),
        "width": W,
        "height": H,
        "char_count": n_chars,
        "stroke_counts": stroke_counts,
        "total_strokes": sum(stroke_counts),
        "bytes": out_path.stat().st_size,
        "sha256": sha256_file(out_path),
    }


def simulate_shader_render(
    rgba_path: Path,
    progress: float,
    *,
    ink_top: tuple[float, float, float],
    ink_bottom: tuple[float, float, float],
    outline_col: tuple[float, float, float, float],
    tip_col: tuple[float, float, float, float],
    outline_px: float = 2.5,
    softness: float = 0.032,
    tip_width: float = 0.045,
    core_bevel: float = 0.25,
) -> Image.Image:
    """Exact CPU replica of ui_brush_stroke_reveal.gdshader for visual verification."""
    arr = np.asarray(Image.open(rgba_path).convert("RGBA"), dtype=np.float32) / 255.0
    h, w, _ = arr.shape
    rev_t = arr[:, :, 0]
    core_s = arr[:, :, 1]
    base_a = arr[:, :, 3]

    def smoothstep(edge0: np.ndarray | float, edge1: np.ndarray | float, x: np.ndarray | float) -> np.ndarray | float:
        t = np.clip((x - edge0) / np.maximum(1e-6, edge1 - edge0), 0.0, 1.0)
        return t * t * (3.0 - 2.0 * t)

    def eval_vis(rt: np.ndarray) -> np.ndarray:
        sg = float(smoothstep(0.0, max(0.006, softness * 0.6), progress))
        return smoothstep(rt - softness, rt + softness * 0.35, progress) * sg

    ink_a = base_a * eval_vis(rev_t)
    outline_max = ink_a.copy()

    if outline_px > 0.05 and outline_col[3] > 0.001:
        dirs = [
            (math.cos(k * math.pi / 6.0), math.sin(k * math.pi / 6.0))
            for k in range(12)
        ]
        # Sample shifted grids with bilinear interpolation via PIL or integer/float shift
        for dx_f, dy_f in dirs:
            sx = int(round(dx_f * outline_px))
            sy = int(round(dy_f * outline_px))
            shifted_r = np.roll(np.roll(rev_t, sy, axis=0), sx, axis=1)
            shifted_a = np.roll(np.roll(base_a, sy, axis=0), sx, axis=1)
            n_vis = eval_vis(shifted_r)
            outline_max = np.maximum(outline_max, shifted_a * n_vis)

    # Vertical gradient + core ridge bevel
    v_coords = np.linspace(0.0, 1.0, h, dtype=np.float32)[:, None]
    grad_t = np.clip((v_coords - 0.14) / 0.72, 0.0, 1.0)
    ink_rgb = np.zeros((h, w, 3), dtype=np.float32)
    for c in range(3):
        ink_rgb[:, :, c] = ink_top[c] * (1.0 - grad_t) + ink_bottom[c] * grad_t

    ridge = smoothstep(0.18, 0.92, core_s)
    bevel_fac = (ridge * core_bevel)[:, :, None]
    ink_bright = ink_rgb * (1.0 + 0.34 * core_bevel) + 0.09 * core_bevel
    ink_rgb = ink_rgb * (1.0 - bevel_fac) + ink_bright * bevel_fac

    active_gate = float(
        smoothstep(0.0, 0.025, progress) * (1.0 - smoothstep(1.0, 1.09, progress))
    )
    tip_dist = (progress - rev_t) / max(0.005, tip_width * 0.55)
    tip_band = np.exp(-(tip_dist ** 2)) * active_gate
    tip_str = np.clip(tip_band * tip_col[3] * 0.92, 0.0, 1.0)[:, :, None]
    tip_rgb = np.array(tip_col[:3], dtype=np.float32)[None, None, :]
    ink_rgb = ink_rgb * (1.0 - tip_str) + tip_rgb * tip_str

    fill_blend = smoothstep(0.15, 0.85, ink_a)[:, :, None]
    out_col_arr = np.array(outline_col[:3], dtype=np.float32)[None, None, :]
    out_rgb = out_col_arr * (1.0 - fill_blend) + ink_rgb * fill_blend
    out_edge_a = np.clip(outline_max * outline_col[3], 0.0, 1.0)
    final_a = np.clip(np.maximum(ink_a, out_edge_a), 0.0, 1.0)

    tip_halo = np.clip(np.maximum(0.0, outline_max - ink_a) * tip_band * tip_col[3] * 0.65, 0.0, 1.0)[:, :, None]
    out_rgb = out_rgb * (1.0 - tip_halo) + tip_rgb * tip_halo

    rgba_out = np.dstack([
        np.clip(np.round(out_rgb * 255.0), 0, 255).astype(np.uint8),
        np.clip(np.round(final_a * 255.0), 0, 255).astype(np.uint8),
    ])
    return Image.fromarray(rgba_out, mode="RGBA")


def build_verify_specimen(entries: list[dict[str, Any]]) -> Path:
    W, H = 2240, 1480
    canvas = Image.new("RGB", (W, H), (24, 20, 17))
    draw = ImageDraw.Draw(canvas)

    f_title = ImageFont.truetype(str(WK_MED_PATH), 34)
    f_sub = ImageFont.truetype(str(WK_REG_PATH), 18)
    f_med = ImageFont.truetype(str(WK_MED_PATH), 20)
    f_sm = ImageFont.truetype(str(WK_REG_PATH), 16)

    draw.rectangle((0, 0, W, 6), fill=(214, 168, 86))
    draw.text(
        (44, 22),
        "第 8 条真·逐笔毛笔写出管线核验：烈风斩（古卷墨迹）& 晨风合击（裂帛金雕）五时刻分解",
        font=f_title,
        fill=(246, 229, 190),
    )
    draw.text(
        (44, 68),
        "MaShanZheng-Regular.ttf (SIL OFL-1.1) + hanzi-writer-data@2.0.1 笔顺 (ARPHICPL.TXT)  |  "
        "严格按「逐字 -> 逐笔 -> 笔锋起收」递增，绝非水平擦除",
        font=f_sub,
        fill=(196, 178, 152),
    )

    progresses = [0.15, 0.35, 0.60, 0.82, 1.00]
    by_id = {e["id"]: e for e in entries}

    # Section 1: 烈风斩 (Parchment style)
    draw.rounded_rectangle([44, 108, W - 44, 610], radius=12, fill=(38, 30, 24), outline=(146, 114, 68), width=2)
    le = by_id["skill_liefengzhan"]
    draw.text(
        (68, 122),
        f"1) 普通技能「烈风斩」（{le['width']}x{le['height']} | 笔画数 {le['stroke_counts']} = {le['total_strokes']} 笔 | 羊皮卷轴深墨 + 青翠湿墨笔锋光）",
        font=f_med,
        fill=(152, 245, 186),
    )
    col_w = 412
    for idx, prog in enumerate(progresses):
        x0 = 64 + idx * (col_w + 18)
        y0 = 160
        draw.rounded_rectangle([x0, y0, x0 + col_w, y0 + 170], radius=10, fill=(238, 222, 186), outline=(128, 92, 54), width=2)
        ren = simulate_shader_render(
            Path(le["abs_path"]),
            prog,
            ink_top=(0.17, 0.12, 0.10),
            ink_bottom=(0.12, 0.08, 0.07),
            outline_col=(0.98, 0.94, 0.84, 0.65),
            tip_col=(0.24, 0.86, 0.56, 0.92),
            outline_px=2.0,
            core_bevel=0.15,
        )
        disp = ren.resize((392, 107), Image.Resampling.LANCZOS)
        bg_tile = Image.new("RGBA", (col_w, 170), (238, 222, 186, 255))
        bg_tile.paste(disp, (10, 14), disp)
        canvas.paste(bg_tile.convert("RGB"), (x0, y0))
        draw.rounded_rectangle([x0, y0, x0 + col_w, y0 + 170], radius=10, outline=(128, 92, 54), width=2)
        draw.text((x0 + col_w // 2, y0 + 144), f"progress = {prog:.2f}", font=f_med, fill=(58, 36, 20), anchor="mm")

    # Also show 1:1 close-up of 烈风斩 at progress=0.35 and 0.60 below in same section
    draw.text((68, 350), "局部 1:1 笔顺特写检视（烈风斩 progress = 0.25 / 0.45 / 0.75 — 清晰可见单笔画逐笔顺序与尖锋入笔）", font=f_sub, fill=(224, 204, 168))
    for idx, prog in enumerate([0.25, 0.45, 0.75]):
        x0 = 64 + idx * 704
        y0 = 382
        ren = simulate_shader_render(
            Path(le["abs_path"]),
            prog,
            ink_top=(0.17, 0.12, 0.10),
            ink_bottom=(0.12, 0.08, 0.07),
            outline_col=(0.98, 0.94, 0.84, 0.65),
            tip_col=(0.24, 0.86, 0.56, 0.92),
            outline_px=2.0,
            core_bevel=0.15,
        )
        crop = ren.crop((170, 20, 854, 232))
        bg_crop = Image.new("RGBA", crop.size, (238, 222, 186, 255))
        bg_crop.paste(crop, (0, 0), crop)
        canvas.paste(bg_crop.convert("RGB"), (x0, y0))
        draw.rectangle([x0, y0, x0 + crop.width, y0 + crop.height], outline=(146, 114, 68), width=2)
        draw.text((x0 + 12, y0 + 8), f"t = {prog:.2f}", font=f_sm, fill=(68, 42, 22))

    # Section 2: 晨风合击 (Limit Burst gold relief on crimson slash)
    draw.rounded_rectangle([44, 628, W - 44, 1138], radius=12, fill=(38, 30, 24), outline=(214, 168, 86), width=2)
    ce = by_id["skill_chenfengheji"]
    draw.text(
        (68, 642),
        f"2) 极限必杀「晨风合击」（{ce['width']}x{ce['height']} | 笔画数 {ce['stroke_counts']} = {ce['total_strokes']} 笔 | 裂帛红金浮雕 + 黑墨粗描边 + 金芒笔锋光）",
        font=f_med,
        fill=(255, 224, 146),
    )
    for idx, prog in enumerate(progresses):
        x0 = 64 + idx * (col_w + 18)
        y0 = 680
        bg_tile = Image.new("RGBA", (col_w, 174), (146, 30, 24, 255))
        ren = simulate_shader_render(
            Path(ce["abs_path"]),
            prog,
            ink_top=(1.0, 0.95, 0.68),
            ink_bottom=(0.86, 0.52, 0.08),
            outline_col=(0.11, 0.06, 0.04, 0.98),
            tip_col=(1.0, 0.96, 0.72, 0.95),
            outline_px=3.5,
            core_bevel=0.45,
        )
        disp = ren.resize((396, 105), Image.Resampling.LANCZOS)
        bg_tile.paste(disp, (8, 16), disp)
        canvas.paste(bg_tile.convert("RGB"), (x0, y0))
        draw.rounded_rectangle([x0, y0, x0 + col_w, y0 + 174], radius=10, outline=(224, 178, 92), width=2)
        draw.text((x0 + col_w // 2, y0 + 148), f"progress = {prog:.2f}", font=f_med, fill=(255, 236, 184), anchor="mm")

    draw.text((68, 874), "局部高倍特写（晨风合击 progress = 0.22 / 0.52 / 0.85 — 验证逐笔书写与中心鎏金立体凸起 G 通道）", font=f_sub, fill=(240, 212, 164))
    for idx, prog in enumerate([0.22, 0.52, 0.85]):
        x0 = 64 + idx * 704
        y0 = 906
        ren = simulate_shader_render(
            Path(ce["abs_path"]),
            prog,
            ink_top=(1.0, 0.95, 0.68),
            ink_bottom=(0.86, 0.52, 0.08),
            outline_col=(0.11, 0.06, 0.04, 0.98),
            tip_col=(1.0, 0.96, 0.72, 0.95),
            outline_px=3.5,
            core_bevel=0.45,
        )
        crop = ren.crop((140, 30, 1300, 345)).resize((684, 186), Image.Resampling.LANCZOS)
        bg_crop = Image.new("RGBA", crop.size, (146, 30, 24, 255))
        bg_crop.paste(crop, (0, 0), crop)
        canvas.paste(bg_crop.convert("RGB"), (x0, y0))
        draw.rectangle([x0, y0, x0 + crop.width, y0 + crop.height], outline=(224, 178, 92), width=2)
        draw.text((x0 + 12, y0 + 8), f"t = {prog:.2f}", font=f_sm, fill=(255, 240, 200))

    # Section 3: Remaining 6 skill maps at progress=1.00 and progress=0.50 quick parity strip
    draw.rounded_rectangle([44, 1156, W - 44, 1450], radius=12, fill=(32, 26, 22), outline=(120, 96, 68), width=2)
    draw.text(
        (68, 1170),
        "3) 其余 6 枚技能贴图全覆盖验证（左半写至 50% / 完整 100% 验证：星辉愈疗、铁卫震击、火焰斩、寒冰箭、雷霆闪、圣光破）",
        font=f_med,
        fill=(246, 229, 190),
    )
    other_ids = [
        "skill_xinghuiyuliao",
        "skill_tieweizhenji",
        "skill_huoyanzhan",
        "skill_hanbingjian",
        "skill_leitingshan",
        "skill_shengguangpo",
    ]
    cw6 = 342
    for idx, oid in enumerate(other_ids):
        e = by_id[oid]
        x0 = 64 + idx * (cw6 + 10)
        y0 = 1212
        # Top half: progress=0.50, bottom half: progress=1.00
        ren_50 = simulate_shader_render(
            Path(e["abs_path"]),
            0.50,
            ink_top=(0.17, 0.12, 0.10),
            ink_bottom=(0.12, 0.08, 0.07),
            outline_col=(0.98, 0.94, 0.84, 0.65),
            tip_col=(0.95, 0.72, 0.25, 0.92),
            outline_px=2.0,
            core_bevel=0.15,
        ).resize((322, 88), Image.Resampling.LANCZOS)
        ren_100 = simulate_shader_render(
            Path(e["abs_path"]),
            1.00,
            ink_top=(0.17, 0.12, 0.10),
            ink_bottom=(0.12, 0.08, 0.07),
            outline_col=(0.98, 0.94, 0.84, 0.65),
            tip_col=(0.95, 0.72, 0.25, 0.92),
            outline_px=2.0,
            core_bevel=0.15,
        ).resize((322, 88), Image.Resampling.LANCZOS)
        tile = Image.new("RGBA", (cw6, 218), (236, 220, 184, 255))
        tile.paste(ren_50, (10, 8), ren_50)
        tile.paste(ren_100, (10, 98), ren_100)
        canvas.paste(tile.convert("RGB"), (x0, y0))
        draw.rounded_rectangle([x0, y0, x0 + cw6, y0 + 218], radius=8, outline=(128, 92, 54), width=2)
        draw.text(
            (x0 + cw6 // 2, y0 + 200),
            f"{e['skill_name']} ({e['total_strokes']}笔)",
            font=f_sm,
            fill=(48, 30, 18),
            anchor="mm",
        )

    out_p = SCRATCH_DIR / "verify_stroke_reveal.png"
    canvas.save(out_p, format="PNG", compress_level=6)
    return out_p


def main() -> None:
    entries = []
    for spec in SKILLS:
        info = build_skill_map(spec)
        entries.append(info)
        print(
            f"[StrokeMap] {info['skill_name']} -> {info['filename']} "
            f"({info['width']}x{info['height']}, strokes={info['stroke_counts']}, {info['bytes']:,} B)"
        )

    manifest = {
        "schema_version": "1.0",
        "font_source": {
            "family": "Ma Shan Zheng v2.003",
            "license_spdx": "OFL-1.1",
            "file": "res://assets/fonts/round5_ui/MaShanZheng-Regular.ttf",
        },
        "stroke_order_source": {
            "dataset": "hanzi-writer-data@2.0.1 (derived from Make Me a Hanzi / Arphic PL)",
            "official_url": "https://github.com/chanind/hanzi-writer-data",
            "license_name": "Arphic Public License (ARPHICPL.TXT)",
            "license_file": "res://assets/fonts/round5_ui/HanziWriterData-ARPHICPL.txt",
        },
        "shader_path": "res://shaders/ui_brush_stroke_reveal.gdshader",
        "channel_layout": {
            "R": "reveal_time in [0.02, 0.98] mapped to 0..255 (strict char -> stroke -> tip order; 12% adjacent char overlap)",
            "G": "normalized interior distance to glyph edge 0..255 (for calligraphic bevel / gold relief)",
            "B": "normalized character index 0..255",
            "A": "4x supersampled MaShanZheng-Regular anti-aliased alpha mask",
        },
        "skills": {e["skill_name"]: e for e in entries},
    }
    manifest_path = OUT_DIR / "calligraphy_manifest.json"
    manifest_path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    print("Wrote", manifest_path)

    verify_path = build_verify_specimen(entries)
    print("Wrote", verify_path)


if __name__ == "__main__":
    main()
