#!/usr/bin/env python3
"""Forge all Round 25 v2 HD-2D Pixel Assets from 2K Vertex AI Masters.

Reads `godot_project/data/round25/r25_contract.json` and produces:
  1. 11 Character Sprite Sheets (576x384 RGBA = 6x4 of 96x96 cells, feet at y=93, height 78..84px)
     + pigeon_sheet.png (192x96 RGBA = 4x2 of 48x48 cells)
     ALL derived from true 3-view AI turnaround masters & AI pigeon master.
  2. 31 Seamless 128x128 World Textures (+ _normal.png + _rough.png = 93 PNGs)
     derived from 4 2K Vertex AI texture atlases with toroidal seamless wrapping
     (wrap_diff_h <= 10.0 & wrap_diff_v <= 10.0 on all 27 repeating tiles).
  3. 15 Crisp 2.5D Pixel Cutout Prop Sprites
     sliced from 2K Vertex AI prop masters (`raw_props_sheet_a.png`, `raw_props_sheet_b.png`).
  4. Visual Audit Contact Sheet & Manifest:
     `deliverables/round25/asset_audit/r25_sprites_and_tiles_sheet.png`
     `deliverables/round25/asset_audit/r25_asset_manifest.json`
"""

from __future__ import annotations

import json
import pathlib
from collections import deque
from typing import Any

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

TOOLS_R25 = pathlib.Path(__file__).resolve().parent
ROOT = TOOLS_R25.parent.parent
CONTRACT_PATH = ROOT / "godot_project" / "data" / "round25" / "r25_contract.json"
CONCEPTS_DIR = ROOT / "deliverables" / "round25" / "concepts"
AUDIT_DIR = ROOT / "deliverables" / "round25" / "asset_audit"

OUTLINE_RGBA = np.array([36, 22, 16, 255], dtype=np.uint8)  # #241610
FOOT_Y_PX = 93


# ---------------------------------------------------------------------------
# Generic Segmentation, Background Keying, Island Filtering & Pixel Snapping
# ---------------------------------------------------------------------------

def _intervals_1d(mask_1d: np.ndarray, min_len: int = 35) -> list[tuple[int, int]]:
    res: list[tuple[int, int]] = []
    in_seg = False
    start = 0
    for i, val in enumerate(mask_1d):
        if val and not in_seg:
            in_seg = True
            start = i
        elif not val and in_seg:
            in_seg = False
            if i - start >= min_len:
                res.append((start, i))
    if in_seg and len(mask_1d) - start >= min_len:
        res.append((start, len(mask_1d)))
    return res


def _segment_grid_sprites(
    path: pathlib.Path,
    expected_rows: int,
    min_len_y: int = 40,
    min_len_x: int = 35,
) -> list[list[np.ndarray]]:
    """Segment a pure-white background multi-row sprite/prop sheet into RGB crops per row."""
    arr = np.array(Image.open(path).convert("RGB"))
    fg = np.any(arr < 245, axis=-1)
    rows = _intervals_1d(fg.any(axis=1), min_len=min_len_y)
    if len(rows) != expected_rows:
        raise RuntimeError(f"Expected {expected_rows} rows in {path.name}, found {len(rows)}: {rows}")
    out_rows: list[list[np.ndarray]] = []
    for y0, y1 in rows:
        cols = _intervals_1d(fg[y0:y1, :].any(axis=0), min_len=min_len_x)
        row_crops: list[np.ndarray] = []
        for x0, x1 in cols:
            sub_fg = fg[y0:y1, x0:x1]
            ys = np.where(sub_fg.any(axis=1))[0]
            sy0 = y0 + int(ys[0])
            sy1 = y0 + int(ys[-1]) + 1
            row_crops.append(arr[sy0:sy1, x0:x1].copy())
        out_rows.append(row_crops)
    return out_rows


def _key_white_background(
    rgb: np.ndarray,
    punch_lower_holes: bool = True,
    hole_y_frac: float = 0.44,
    hole_min_area: int = 420,
) -> np.ndarray:
    """Flood-fill background ONLY from outer border, cleanly remove large pure-white interior gaps & halos."""
    h, w, _ = rgb.shape
    padded = np.pad(rgb, ((1, 1), (1, 1), (0, 0)), constant_values=255)
    ph, pw, _ = padded.shape
    pmin = padded.min(axis=-1)
    pmax = padded.max(axis=-1)
    bg_cand = (pmin >= 232) & ((pmax - pmin) <= 20)

    vis = np.zeros((ph, pw), dtype=bool)
    q = deque([(0, 0)])
    vis[0, 0] = True
    while q:
        y, x = q.popleft()
        for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
            if 0 <= ny < ph and 0 <= nx < pw and not vis[ny, nx] and bg_cand[ny, nx]:
                vis[ny, nx] = True
                q.append((ny, nx))

    fg_mask = ~vis[1:-1, 1:-1]
    rmin = rgb.min(axis=-1)
    rmax = rgb.max(axis=-1)

    if punch_lower_holes:
        # Remove interior pure-white gaps (between legs, handles, bracket gaps)
        # while NEVER touching eyes (upper head) or warm cream aprons/foam/shirts
        bright_pure = fg_mask & (rmin >= 249) & ((rmax - rmin) <= 5)
        seen = np.zeros((h, w), dtype=bool)
        for sy, sx in zip(*np.where(bright_pure)):
            if seen[sy, sx]:
                continue
            q = deque([(int(sy), int(sx))])
            seen[sy, sx] = True
            pts: list[tuple[int, int]] = []
            while q:
                y, x = q.popleft()
                pts.append((y, x))
                for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
                    if 0 <= ny < h and 0 <= nx < w and not seen[ny, nx] and bright_pure[ny, nx]:
                        seen[ny, nx] = True
                        q.append((ny, nx))
            min_y = min(p[0] for p in pts)
            if len(pts) >= hole_min_area and min_y >= int(hole_y_frac * h):
                for py, px in pts:
                    fg_mask[py, px] = False

    # Strip 1 pass of anti-aliased light-neutral edge fringe adjacent to background
    p_fg = np.pad(fg_mask, 1, mode="constant", constant_values=False)
    has_bg_nbr = (
        (~p_fg[0:h, 1 : w + 1])
        | (~p_fg[2 : h + 2, 1 : w + 1])
        | (~p_fg[1 : h + 1, 0:w])
        | (~p_fg[1 : h + 1, 2 : w + 2])
    )
    fringe = fg_mask & has_bg_nbr & (rmin >= 188) & ((rmax - rmin) <= 24)
    fg_mask[fringe] = False

    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    rgba[:, :, :3] = rgb
    rgba[:, :, 3] = np.where(fg_mask, 255, 0).astype(np.uint8)
    return rgba


def _tight_crop_rgba(rgba: np.ndarray) -> np.ndarray:
    fg = rgba[:, :, 3] > 127
    ys = np.where(fg.any(axis=1))[0]
    xs = np.where(fg.any(axis=0))[0]
    return rgba[int(ys[0]) : int(ys[-1]) + 1, int(xs[0]) : int(xs[-1]) + 1].copy()


def _filter_islands(rgba: np.ndarray, min_area: int = 14) -> np.ndarray:
    """Keep main connected body + any 8-connected component >= min_area; drop stray floating dots."""
    arr = rgba.copy()
    h, w, _ = arr.shape
    fg = arr[:, :, 3] > 127
    seen = np.zeros((h, w), dtype=bool)
    comps: list[list[tuple[int, int]]] = []
    for sy, sx in zip(*np.where(fg)):
        if seen[sy, sx]:
            continue
        q = deque([(int(sy), int(sx))])
        seen[sy, sx] = True
        pts: list[tuple[int, int]] = []
        while q:
            y, x = q.popleft()
            pts.append((y, x))
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    if dy == 0 and dx == 0:
                        continue
                    ny, nx = y + dy, x + dx
                    if 0 <= ny < h and 0 <= nx < w and not seen[ny, nx] and fg[ny, nx]:
                        seen[ny, nx] = True
                        q.append((ny, nx))
        comps.append(pts)
    if not comps:
        return arr
    largest = max(len(c) for c in comps)
    for c in comps:
        if len(c) < min_area and len(c) < largest:
            for py, px in c:
                arr[py, px] = 0
    return arr


def _apply_clean_outline(rgba: np.ndarray) -> np.ndarray:
    arr = rgba.copy()
    h, w, _ = arr.shape
    alpha = arr[:, :, 3] > 127
    p = np.pad(alpha, 1, mode="constant", constant_values=False)
    nbr = p[0:h, 1 : w + 1] | p[2 : h + 2, 1 : w + 1] | p[1 : h + 1, 0:w] | p[1 : h + 1, 2 : w + 2]
    edge = (~alpha) & nbr
    arr[edge] = OUTLINE_RGBA
    return arr


def _snap_to_pixel_grid(
    rgba: np.ndarray,
    target_h: int,
    target_w: int | None = None,
    sharpen_head_frac: float = 0.0,
    colors: int = 48,
    min_island: int = 14,
) -> np.ndarray:
    """Crisp pixel-grid snap + optional upper-head eye sharpening + palette quant + 1px outline."""
    cropped = _tight_crop_rgba(rgba)
    sh, sw, _ = cropped.shape

    if sharpen_head_frac > 0.0:
        head_h = max(8, int(round(sh * sharpen_head_frac)))
        head_rgb = Image.fromarray(cropped[:head_h, :, :3], mode="RGB")
        head_sharp = head_rgb.filter(ImageFilter.UnsharpMask(radius=1.6, percent=115, threshold=4))
        cropped[:head_h, :, :3] = np.array(head_sharp, dtype=np.uint8)

    # Reserve 2px for clean 1px espresso outer border
    inner_h = max(12, target_h - 2)
    if target_w is None:
        inner_w = max(8, int(round(sw * (inner_h / float(sh)))))
    else:
        inner_w = max(8, target_w - 2)

    out = np.zeros((inner_h, inner_w, 4), dtype=np.uint8)
    cell_h = sh / float(inner_h)
    cell_w = sw / float(inner_w)

    for ty in range(inner_h):
        sy0 = int(np.floor(ty * cell_h))
        sy1 = max(sy0 + 1, int(np.ceil((ty + 1) * cell_h)))
        cy0 = sy0 + int((sy1 - sy0) * 0.22)
        cy1 = max(cy0 + 1, sy1 - int((sy1 - sy0) * 0.22))
        for tx in range(inner_w):
            sx0 = int(np.floor(tx * cell_w))
            sx1 = max(sx0 + 1, int(np.ceil((tx + 1) * cell_w)))
            cx0 = sx0 + int((sx1 - sx0) * 0.22)
            cx1 = max(cx0 + 1, sx1 - int((sx1 - sx0) * 0.22))

            patch = cropped[cy0:cy1, cx0:cx1]
            fg = patch[:, :, 3] > 127
            if float(np.mean(fg)) < 0.42:
                continue
            pts = patch[fg][:, :3]
            luma = pts[:, 0].astype(np.int32) * 3 + pts[:, 1].astype(np.int32) * 5 + pts[:, 2].astype(np.int32) * 2
            med_idx = int(np.argsort(luma)[len(luma) // 2])
            out[ty, tx, :3] = pts[med_idx]
            out[ty, tx, 3] = 255

    # Adaptive palette quantization preserving crisp eye highlights
    fg_mask = out[:, :, 3] > 127
    luma_full = out[:, :, :3].mean(axis=-1)
    bright_eye = fg_mask & (luma_full >= 232)
    saved_bright = out[bright_eye].copy()

    rgb_im = Image.fromarray(out[:, :, :3], mode="RGB")
    q_im = rgb_im.quantize(colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    out[:, :, :3] = np.array(q_im, dtype=np.uint8)
    out[bright_eye] = saved_bright
    out[~fg_mask] = 0

    out = _filter_islands(out, min_area=min_island)
    padded = np.pad(out, ((1, 1), (1, 1), (0, 0)), mode="constant", constant_values=0)
    outlined = _apply_clean_outline(padded)
    return _filter_islands(outlined, min_area=min_island)


# ---------------------------------------------------------------------------
# Character Sprite Animation Synthesis (Octopath-style integer stride, zero tears)
# ---------------------------------------------------------------------------

def _place_on_cell(sprite: np.ndarray, cell_w: int = 96, cell_h: int = 96, foot_y: int = FOOT_Y_PX) -> np.ndarray:
    trimmed = _tight_crop_rgba(sprite)
    sh, sw, _ = trimmed.shape
    cell = np.zeros((cell_h, cell_w, 4), dtype=np.uint8)
    x0 = (cell_w - sw) // 2
    y0 = foot_y - sh + 1
    sy0 = max(0, -y0)
    dy0 = max(0, y0)
    copy_h = min(sh - sy0, cell_h - dy0)
    sx0 = max(0, -x0)
    dx0 = max(0, x0)
    copy_w = min(sw - sx0, cell_w - dx0)
    cell[dy0 : dy0 + copy_h, dx0 : dx0 + copy_w] = trimmed[sy0 : sy0 + copy_h, sx0 : sx0 + copy_w]
    return _filter_islands(cell, min_area=14)


def _synthesize_6_frames_v2(sprite: np.ndarray, direction: str) -> list[np.ndarray]:
    """Octopath-style clean integer-pixel breathing + foot-lift walk cycle (no skirt shearing, no stray dots)."""
    base = _tight_crop_rgba(sprite)
    sh, sw, _ = base.shape
    cx = sw // 2
    breath_y = int(round(sh * 0.65))
    foot_band_y = int(round(sh * 0.88))

    # 1. idle_0
    idle0 = _place_on_cell(base)

    # 2. idle_1: 1px vertical breathing on upper 65% of sprite; lower 35% feet rock-solid grounded!
    breath = np.zeros_like(base)
    breath[breath_y:sh, :] = base[breath_y:sh, :]
    for y in range(breath_y - 1, -1, -1):
        for x in range(sw):
            if base[y, x, 3] > 127:
                breath[y + 1, x] = base[y, x]
    idle1 = _place_on_cell(_apply_clean_outline(breath))

    # 3..6 walk_0..walk_3
    walks: list[np.ndarray] = []
    if direction in ("down", "up"):
        for step_idx in range(4):
            if step_idx in (1, 3):
                # Passing contact pose (grounded at y=93)
                frame = base.copy()
                if step_idx == 3:
                    # Subtle 1px upper-chest breathing settle without horizontal shearing
                    frame = breath.copy()
                walks.append(_place_on_cell(_apply_clean_outline(frame)))
                continue

            # walk_0 (left foot lift) / walk_2 (right foot lift) + 1px upper-body hop
            canvas = np.zeros((sh + 4, sw + 2, 4), dtype=np.uint8)
            ox, oy = 1, 2
            lift_left = (step_idx == 0)

            # First place upper body (above foot_band_y) hopped cleanly -1px up as a solid unbroken unit
            for y in range(0, foot_band_y):
                for x in range(sw):
                    if base[y, x, 3] > 127:
                        canvas[oy + y - 1, ox + x] = base[y, x]

            # Handle bottom 12% foot band cleanly:
            # Planted half stays down at oy + y (bridging 1px row at foot_band_y from row above);
            # Lifted half lifts up by 2px (oy + y - 2) overwriting cleanly with zero gap!
            for y in range(foot_band_y, sh):
                for x in range(sw):
                    if base[y, x, 3] <= 127:
                        continue
                    is_lifted = (x < cx) if lift_left else (x >= cx)
                    if is_lifted:
                        canvas[oy + y - 2, ox + x] = base[y, x]
                    else:
                        if y == foot_band_y:
                            canvas[oy + y - 1, ox + x] = base[y, x]
                        canvas[oy + y, ox + x] = base[y, x]

            walks.append(_place_on_cell(_apply_clean_outline(canvas), foot_y=FOOT_Y_PX))
    else:
        # Sideways profile walk (`right` / `left`):
        # Clean 1px body hop + alternating 1..2px front/back toe-lift in bottom 10% + subtle torso lean (never slices skirts/staves!)
        fwd = 1 if direction == "right" else -1
        toe_y = int(round(sh * 0.90))
        foot_half_span = max(7, int(round(sw * 0.28)))
        for step_idx in range(4):
            if step_idx in (1, 3):
                walks.append(_place_on_cell(base))
                continue

            canvas = np.zeros((sh + 4, sw + 4, 4), dtype=np.uint8)
            ox, oy = 2, 2
            lift_front = (step_idx == 0)
            lean_x = fwd if step_idx == 0 else 0

            # Upper torso/head/skirt above toe_y moves as a single solid piece (-1px hop + lean_x on upper half)
            upper_lean_y = int(round(sh * 0.50))
            for y in range(0, toe_y):
                dx = lean_x if y < upper_lean_y else 0
                for x in range(sw):
                    if base[y, x, 3] > 127:
                        canvas[oy + y - 1, ox + x + dx] = base[y, x]

            # Alternating toe-lift strictly on inner foot region (keeps Lina's outer staff planted cleanly!)
            for y in range(toe_y, sh):
                for x in range(sw):
                    if base[y, x, 3] <= 127:
                        continue
                    if abs(x - cx) > foot_half_span:
                        canvas[oy + y - 1, ox + x] = base[y, x]
                        continue
                    is_front = (x >= cx) if fwd > 0 else (x < cx)
                    is_lifted = is_front if lift_front else (not is_front)
                    if is_lifted:
                        # Lift 2px up & nudge 1px in stride direction
                        nudge = fwd if is_front else -fwd
                        canvas[oy + y - 2, ox + x + nudge] = base[y, x]
                    else:
                        if y == toe_y:
                            canvas[oy + y - 1, ox + x] = base[y, x]
                        canvas[oy + y, ox + x] = base[y, x]

            walks.append(_place_on_cell(_apply_clean_outline(canvas), foot_y=FOOT_Y_PX))

    return [idle0, idle1, *walks]


def build_character_sheet(views_4dir: dict[str, np.ndarray], out_path: pathlib.Path) -> None:
    sheet = np.zeros((384, 576, 4), dtype=np.uint8)
    for r_idx, dir_key in enumerate(["down", "up", "right", "left"]):
        frames = _synthesize_6_frames_v2(views_4dir[dir_key], dir_key)
        for c_idx, cell in enumerate(frames):
            sheet[r_idx * 96 : (r_idx + 1) * 96, c_idx * 96 : (c_idx + 1) * 96] = cell
    out_path.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(sheet, mode="RGBA").save(out_path, format="PNG")


def _make_idle_pair(base: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """Return (idle_0, idle_1) with clean 1px vertical breathing on upper 65% and planted feet."""
    base_c = _tight_crop_rgba(base)
    sh, sw, _ = base_c.shape
    breath_y = int(round(sh * 0.65))
    idle0 = _place_on_cell(base_c)
    breath = np.zeros_like(base_c)
    breath[breath_y:sh, :] = base_c[breath_y:sh, :]
    for y in range(breath_y - 1, -1, -1):
        for x in range(sw):
            if base_c[y, x, 3] > 127:
                breath[y + 1, x] = base_c[y, x]
    idle1 = _place_on_cell(_apply_clean_outline(breath))
    return idle0, idle1


def _mirror_lower_legs_only(
    sprite: np.ndarray,
    split_frac: float = 0.66,
    preserve_left_px: int = 0,
    preserve_right_px: int = 0,
) -> np.ndarray:
    """Keep upper torso/hair/weapon/scarf untouched while horizontally mirroring only lower legs
    inside [preserve_left_px : sw - preserve_right_px] so Front/Back Left-step & Right-step alternate
    cleanly without flipping hanging swords or staves."""
    base = _tight_crop_rgba(sprite)
    sh, sw, _ = base.shape
    split_y = int(round(sh * split_frac))
    out = base.copy()
    x0 = max(0, min(preserve_left_px, sw - 6))
    x1 = max(x0 + 4, sw - max(0, preserve_right_px))
    leg_band = base[split_y:sh, x0:x1]
    xs = np.where(leg_band[:, :, 3] > 127)[1]
    if len(xs) >= 4:
        lx0, lx1 = int(xs.min()), int(xs.max()) + 1
        out[split_y:sh, x0 + lx0 : x0 + lx1] = leg_band[:, lx0:lx1][:, ::-1, :]
    else:
        out[split_y:sh, x0:x1] = leg_band[:, ::-1, :]
    return _filter_islands(_apply_clean_outline(out), min_area=14)


def _measure_head_width(rgba: np.ndarray, head_frac: float = 0.32) -> int:
    ys, xs = np.where(rgba[:, :, 3] > 127)
    if len(ys) == 0:
        return 1
    y0, y1 = int(ys.min()), int(ys.max())
    hy1 = y0 + max(4, int(round((y1 - y0 + 1) * head_frac)))
    hxs = np.where(rgba[y0:hy1, :, 3] > 127)[1]
    return int(hxs.max() - hxs.min() + 1) if len(hxs) else int(xs.max() - xs.min() + 1)


def _snap_walk_crop(crop_rgb: np.ndarray, target_h: int, ref_idle_px: np.ndarray | None = None) -> np.ndarray:
    """Snap walk crop to crisp pixel grid while matching idle head-width & height so walking
    NEVER makes characters look fatter or shorter ('变粗变矮') compared to idle!"""
    keyed = _key_white_background(crop_rgb)
    cropped = _tight_crop_rgba(keyed)
    if ref_idle_px is not None:
        ch, cw, _ = cropped.shape
        raw_hd_w = _measure_head_width(cropped, head_frac=0.32)
        ref_hd_w = _measure_head_width(ref_idle_px, head_frac=0.32)
        # Scale X independently so head/torso thickness matches idle within <= 1px while keeping stride natural
        scale_y = float(target_h) / max(1.0, float(ch))
        pred_hd_w = float(raw_hd_w) * scale_y
        if pred_hd_w > float(ref_hd_w) + 0.5:
            x_ratio = max(0.76, float(ref_hd_w) / pred_hd_w)
            new_w = max(8, int(round(cw * x_ratio)))
            im_c = Image.fromarray(cropped, mode="RGBA").resize((new_w, ch), Image.Resampling.LANCZOS)
            cropped = np.asarray(im_c, dtype=np.uint8)
    return _snap_to_pixel_grid(cropped, target_h=target_h, sharpen_head_frac=0.38)


def _build_hero_with_walk_sheet(
    key: str,
    three_view_path: pathlib.Path,
    walk_sheet_path: pathlib.Path,
    target_h: int,
    out_path: pathlib.Path,
) -> dict[str, Any]:
    """Assemble 6x4 (576x384) hero sprite sheet using true 3-view idles + genuine AI walk keyframes."""
    rows_3v = _segment_grid_sprites(three_view_path, expected_rows=1, min_len_y=80, min_len_x=60)
    if len(rows_3v[0]) != 3:
        raise RuntimeError(f"Expected 3 views in {three_view_path.name}, got {len(rows_3v[0])}")
    front_raw, right_raw, back_raw = rows_3v[0]
    front_idle_px = _snap_walk_crop(front_raw, target_h)
    right_idle_px = _snap_walk_crop(right_raw, target_h)
    back_idle_px = _snap_walk_crop(back_raw, target_h)
    left_idle_px = right_idle_px[:, ::-1, :].copy()

    w_rows = _segment_grid_sprites(walk_sheet_path, expected_rows=2, min_len_y=60, min_len_x=40)
    if len(w_rows) != 2 or len(w_rows[0]) != 4 or len(w_rows[1]) != 4:
        raise RuntimeError(f"Expected 2x4 walk sheet in {walk_sheet_path.name}, got {[len(r) for r in w_rows]}")

    r0 = w_rows[0]
    r1 = w_rows[1]
    pass_h = min(84, target_h + 1)

    if key == "aren":
        # Row 0: match exact idle height (NEVER shorter!) and head width to right_idle_px
        right_walks = [
            _snap_walk_crop(r0[0], target_h, right_idle_px),
            _snap_walk_crop(r0[1], pass_h, right_idle_px),
            _snap_walk_crop(r0[2], target_h, right_idle_px),
            _snap_walk_crop(r0[3], pass_h, right_idle_px),
        ]
        # Row 1: keep EXACT target_h (never target_h - 2!) and match head width to front/back idle!
        # Sword scabbard ends above 0.80 -> split_frac=0.81 mirrors ONLY the two clean legs/boots!
        front_r = _snap_walk_crop(r1[0], target_h, front_idle_px)
        front_l = _mirror_lower_legs_only(front_r, split_frac=0.81, preserve_left_px=0, preserve_right_px=0)
        back_r = _snap_walk_crop(r1[2], target_h, back_idle_px)
        back_l = _mirror_lower_legs_only(back_r, split_frac=0.81, preserve_left_px=0, preserve_right_px=0)
        down_walks = [front_l, front_idle_px, front_r, front_idle_px]
        up_walks = [back_l, back_idle_px, back_r, back_idle_px]
    elif key == "lina":
        right_walks = [
            _snap_walk_crop(r0[0], target_h, right_idle_px),
            _snap_walk_crop(r0[1], pass_h, right_idle_px),
            _snap_walk_crop(r0[2], target_h, right_idle_px),
            _snap_walk_crop(r0[3], pass_h, right_idle_px),
        ]
        front_r = _snap_walk_crop(r1[0], target_h, front_idle_px)
        front_l = _mirror_lower_legs_only(front_r, split_frac=0.75, preserve_left_px=11, preserve_right_px=2)
        back_r = _snap_walk_crop(r1[2], target_h, back_idle_px)
        back_l = _snap_walk_crop(r1[3], target_h, back_idle_px)
        down_walks = [front_l, front_idle_px, front_r, front_idle_px]
        up_walks = [back_l, back_idle_px, back_r, back_idle_px]
    elif key == "mia":
        p_pass_a = _snap_walk_crop(r0[3], pass_h, right_idle_px)
        p_pass_b = _snap_walk_crop(r0[3], target_h, right_idle_px)
        right_walks = [
            _snap_walk_crop(r0[0], target_h, right_idle_px),
            p_pass_a,
            _snap_walk_crop(r0[2], target_h, right_idle_px),
            p_pass_b,
        ]
        front_l = _snap_walk_crop(r1[0], target_h, front_idle_px)
        front_r = _snap_walk_crop(r1[1], target_h, front_idle_px)
        back_r = _snap_walk_crop(r1[2], target_h, back_idle_px)
        back_l = _snap_walk_crop(r1[3], target_h, back_idle_px)
        down_walks = [front_l, front_idle_px, front_r, front_idle_px]
        up_walks = [back_l, back_idle_px, back_r, back_idle_px]
    else:
        raise ValueError(f"Unsupported hero key: {key}")

    left_walks = [w[:, ::-1, :].copy() for w in right_walks]

    dir_data = {
        "down": (front_idle_px, down_walks),
        "up": (back_idle_px, up_walks),
        "right": (right_idle_px, right_walks),
        "left": (left_idle_px, left_walks),
    }

    sheet = np.zeros((384, 576, 4), dtype=np.uint8)
    for r_idx, dir_key in enumerate(["down", "up", "right", "left"]):
        idle_px, walk_list = dir_data[dir_key]
        idle0, idle1 = _make_idle_pair(idle_px)
        row_cells = [idle0, idle1] + [_place_on_cell(w, foot_y=FOOT_Y_PX) for w in walk_list]
        for c_idx, cell in enumerate(row_cells):
            sheet[r_idx * 96 : (r_idx + 1) * 96, c_idx * 96 : (c_idx + 1) * 96] = cell

    out_path.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(sheet, mode="RGBA").save(out_path, format="PNG")
    return {"size": [576, 384], "target_h": target_h, "source": f"{three_view_path.name} + {walk_sheet_path.name}"}


def _compose_hero_walk_strip(chars_dir: pathlib.Path, out_path: pathlib.Path) -> None:
    """Render full 6x4 zoomed audit contact sheet of Aren, Lina, and Mia walk cycles."""
    W, H = 1920, 1420
    board = Image.new("RGB", (W, H), (26, 22, 20))
    drw = ImageDraw.Draw(board)
    f_hdr = _get_font(20)
    f_lbl = _get_font(14)
    drw.rectangle([0, 0, W, 56], fill=(44, 34, 28))
    drw.text((24, 14), "ROUND 25 v3 HERO REAL WALK-CYCLE AUDIT (AREN / LINA / MIA — ALL 4 DIRS x 6 FRAMES @ NEAREST)", fill=(250, 232, 188), font=f_hdr)

    col_names = ["IDLE_0", "IDLE_1", "WALK_0", "WALK_1", "WALK_2", "WALK_3"]
    row_names = ["DOWN", "UP", "RIGHT", "LEFT"]
    y0 = 72
    for hkey in ("aren", "lina", "mia"):
        sh = Image.open(chars_dir / f"{hkey}_sheet.png").convert("RGBA")
        drw.text((24, y0), f"{hkey.upper()} (576x384 -> 96px cells)", fill=(242, 204, 126), font=f_lbl)
        y0 += 22
        for r in range(4):
            drw.text((24, y0 + 36), row_names[r], fill=(200, 212, 205), font=f_lbl)
            for c in range(6):
                cell = sh.crop((c * 96, r * 96, (c + 1) * 96, (r + 1) * 96))
                px = 96 + c * 116
                drw.rectangle([px, y0, px + 96, y0 + 96], fill=(176, 160, 138), outline=(92, 78, 62))
                board.paste(cell, (px, y0), cell)
                if r == 0:
                    drw.text((px + 20, y0 - 18), col_names[c], fill=(195, 190, 180), font=f_lbl)
            # Also draw 2x enlarged walk strip on right side for crystal-clear stride check
            if r in (0, 2):
                for wc_i, wc in enumerate([2, 3, 4, 5]):
                    big = sh.crop((wc * 96, r * 96, (wc + 1) * 96, (r + 1) * 96)).resize((192, 192), Image.Resampling.NEAREST)
                    bx = 840 + wc_i * 204
                    by = y0 if r == 0 else y0 - 2
                    drw.rectangle([bx, by, bx + 192, by + 192], fill=(176, 160, 138), outline=(140, 114, 78))
                    board.paste(big, (bx, by), big)
                    drw.text((bx + 6, by + 4), f"{row_names[r]} W{wc_i}", fill=(32, 24, 18), font=f_lbl)
            y0 += 102
        y0 += 22
    out_path.parent.mkdir(parents=True, exist_ok=True)
    board.save(out_path, format="PNG")


def _build_all_characters(chars_dir: pathlib.Path, char_keys: list[str], heroes_only: bool = False) -> dict[str, dict[str, Any]]:
    stats: dict[str, dict[str, Any]] = {}

    # 1. Three Party Heroes (true 3-view idles + genuine AI 2x4 walk cycles!)
    hero_specs = {
        "aren": (CONCEPTS_DIR / "raw_hero_aren_3view.png", CONCEPTS_DIR / "raw_hero_aren_walk_cycle.png", 81),
        "lina": (CONCEPTS_DIR / "raw_hero_lina_3view.png", CONCEPTS_DIR / "raw_hero_lina_walk_cycle.png", 78),
        "mia": (CONCEPTS_DIR / "raw_hero_mia_3view.png", CONCEPTS_DIR / "raw_hero_mia_walk_cycle.png", 78),
    }
    for key, (raw_path, walk_path, target_h) in hero_specs.items():
        if walk_path.exists():
            stats[key] = _build_hero_with_walk_sheet(key, raw_path, walk_path, target_h, chars_dir / f"{key}_sheet.png")
        else:
            rows = _segment_grid_sprites(raw_path, expected_rows=1, min_len_y=80, min_len_x=60)
            front_raw, right_raw, back_raw = rows[0]
            front_px = _snap_to_pixel_grid(_key_white_background(front_raw), target_h=target_h, sharpen_head_frac=0.38)
            right_px = _snap_to_pixel_grid(_key_white_background(right_raw), target_h=target_h, sharpen_head_frac=0.38)
            back_px = _snap_to_pixel_grid(_key_white_background(back_raw), target_h=target_h, sharpen_head_frac=0.38)
            left_px = right_px[:, ::-1, :].copy()
            build_character_sheet({"down": front_px, "up": back_px, "right": right_px, "left": left_px}, chars_dir / f"{key}_sheet.png")
            stats[key] = {"size": [576, 384], "target_h": target_h, "source": raw_path.name}

    if heroes_only:
        return stats

    # 2. All 8 Town NPCs from True 3-View Turnaround Sheets (Front / Right Profile / Back)
    # Note: raw_npc_townsfolk_3view & raw_npc_villager_patronb_3view generated 5 views per row:
    #   [0]=Front, [1]=Left/3-4, [2]=Right Profile, [3]=Back, [4]=Back variant
    npc_sources: dict[str, tuple[pathlib.Path, int, tuple[int, int, int], int]] = {
        "morris": (CONCEPTS_DIR / "raw_npc_morris_marta_3view.png", 0, (0, 1, 2), 81),
        "marta": (CONCEPTS_DIR / "raw_npc_morris_marta_3view.png", 1, (0, 1, 2), 79),
        "hawk": (CONCEPTS_DIR / "raw_npc_hawk_bard_3view.png", 0, (0, 1, 2), 80),
        "bard": (CONCEPTS_DIR / "raw_npc_hawk_bard_3view.png", 1, (0, 1, 2), 80),
        "merchant": (CONCEPTS_DIR / "raw_npc_townsfolk_3view.png", 0, (0, 2, 4), 80),
        "patron_a": (CONCEPTS_DIR / "raw_npc_townsfolk_3view.png", 1, (0, 2, 3), 80),
        "villager_f": (CONCEPTS_DIR / "raw_npc_villager_patronb_3view.png", 0, (0, 2, 3), 79),
        "patron_b": (CONCEPTS_DIR / "raw_npc_villager_patronb_3view.png", 1, (0, 2, 3), 81),
    }

    sheet_cache: dict[pathlib.Path, list[list[np.ndarray]]] = {}
    for key in char_keys:
        if key in hero_specs:
            continue
        raw_path, row_idx, (c_front, c_right, c_back), target_h = npc_sources[key]
        if raw_path not in sheet_cache:
            sheet_cache[raw_path] = _segment_grid_sprites(raw_path, expected_rows=2, min_len_y=45, min_len_x=35)
        row_crops = sheet_cache[raw_path][row_idx]
        front_px = _snap_to_pixel_grid(_key_white_background(row_crops[c_front]), target_h=target_h, sharpen_head_frac=0.38)
        right_px = _snap_to_pixel_grid(_key_white_background(row_crops[c_right]), target_h=target_h, sharpen_head_frac=0.38)
        back_px = _snap_to_pixel_grid(_key_white_background(row_crops[c_back]), target_h=target_h, sharpen_head_frac=0.38)
        left_px = right_px[:, ::-1, :].copy()
        build_character_sheet({"down": front_px, "up": back_px, "right": right_px, "left": left_px}, chars_dir / f"{key}_sheet.png")
        stats[key] = {"size": [576, 384], "target_h": target_h, "source": raw_path.name}

    return stats


# ---------------------------------------------------------------------------
# Prop Cutout Extraction + Hearth Fire & Pigeon Animation
# ---------------------------------------------------------------------------

def _animate_hearth_fire_4frames(fire_rgb: np.ndarray) -> Image.Image:
    """Snap AI hearth fire into 64x64 frame 0, then build 4 organic flickering flame frames (256x64)."""
    keyed = _key_white_background(fire_rgb, punch_lower_holes=True, hole_y_frac=0.20, hole_min_area=180)
    base64 = _snap_to_pixel_grid(keyed, target_h=62, target_w=62, colors=48, min_island=14)
    sh, sw, _ = base64.shape
    sheet = Image.new("RGBA", (256, 64), (0, 0, 0, 0))
    log_y = int(round(sh * 0.68))

    phases = [0.0, 1.57, 3.14, 4.71]
    for f_idx, ph in enumerate(phases):
        if f_idx == 0:
            frame = base64.copy()
        else:
            # Backward wave sampling so ZERO scanline gaps ever appear
            frame = np.zeros_like(base64)
            frame[log_y:sh, :] = base64[log_y:sh, :]
            for y in range(0, log_y):
                t_up = 1.0 - (y / float(max(1, log_y)))
                dx = int(round(np.sin(y * 0.22 + ph) * (0.9 + 1.5 * t_up)))
                dy = 1 if (f_idx in (1, 3) and t_up > 0.45 and y + 1 < log_y) else 0
                sy = min(log_y - 1, max(0, y + dy))
                for x in range(sw):
                    sx = x - dx
                    if 0 <= sx < sw and base64[sy, sx, 3] > 127:
                        pix = base64[sy, sx].copy()
                        if pix[0] > 210 and pix[1] > 110 and ((x + y + f_idx) % 5 == 0):
                            pix[1] = min(255, int(pix[1]) + 16)
                        frame[y, x] = pix
            frame = _filter_islands(_apply_clean_outline(frame), min_area=12)

        cell = np.zeros((64, 64, 4), dtype=np.uint8)
        x0 = (64 - sw) // 2
        y0 = 63 - sh
        cell[y0 : y0 + sh, x0 : x0 + sw] = frame
        sheet.paste(Image.fromarray(cell, mode="RGBA"), (f_idx * 64, 0))
    return sheet


def _build_pigeon_sheet_from_ai(pigeon_rgb: np.ndarray, out_path: pathlib.Path) -> None:
    """Extract AI pixel dove into 192x96 (4x2 of 48x48): Row0=ground peck/step, Row1=aerial flap."""
    keyed = _key_white_background(pigeon_rgb, punch_lower_holes=True, hole_y_frac=0.60, hole_min_area=120)
    # Snap without adding double outline first; outline once cleanly per frame
    base = _snap_to_pixel_grid(keyed, target_h=30, colors=32, min_island=12)
    bh, bw, _ = base.shape
    foot_y = 45
    sheet = Image.new("RGBA", (192, 96), (0, 0, 0, 0))

    def _paste_pigeon(col: int, row: int, arr: np.ndarray, fy: int = foot_y, add_outline: bool = False) -> None:
        if add_outline:
            arr = _apply_clean_outline(arr)
        arr = _filter_islands(arr, min_area=10)
        trimmed = _tight_crop_rgba(arr)
        th, tw, _ = trimmed.shape
        cell = np.zeros((48, 48, 4), dtype=np.uint8)
        cx0 = max(0, (48 - tw) // 2)
        cy0 = max(0, fy - th + 1)
        ch = min(th, 48 - cy0)
        cw = min(tw, 48 - cx0)
        cell[cy0 : cy0 + ch, cx0 : cx0 + cw] = trimmed[:ch, :cw]
        sheet.paste(Image.fromarray(cell, mode="RGBA"), (col * 48, row * 48))

    # Row 0: ground frames (0=idle, 1=peck_down, 2=step, 3=peck_mid)
    leg_y = int(round(bh * 0.80))
    head_y = int(round(bh * 0.45))
    head_x = int(round(bw * 0.52))
    _paste_pigeon(0, 0, base, add_outline=False)

    # Peck down: tilt head/breast forward +2px, down +3px and bridge neck column cleanly
    peck = np.zeros((bh + 6, bw + 6, 4), dtype=np.uint8)
    peck[2 + leg_y - 2 : 2 + bh, 2 : 2 + bw] = base[leg_y - 2 : bh, :]
    for y in range(0, leg_y):
        for x in range(bw):
            if base[y, x, 3] <= 127:
                continue
            dy = 3 if (x >= head_x and y <= head_y + 2) else 1
            dx = 2 if x >= head_x else 0
            if x >= head_x:
                # Bridge gap between body and forward-shifted head
                for bx in range(0, dx + 1):
                    peck[2 + y + dy, 2 + x + bx] = base[y, x]
            else:
                peck[2 + y + dy, 2 + x] = base[y, x]
    _paste_pigeon(1, 0, peck, add_outline=True)

    # Step: lift front foot 2px, bounce body -1px
    step = np.zeros((bh + 4, bw + 4, 4), dtype=np.uint8)
    for y in range(0, leg_y):
        for x in range(bw):
            if base[y, x, 3] > 127:
                step[2 + y - 1, 2 + x] = base[y, x]
    for y in range(leg_y, bh):
        for x in range(bw):
            if base[y, x, 3] > 127:
                is_front = x >= (bw // 2)
                dy = -2 if is_front else 0
                dx = 1 if is_front else -1
                if y == leg_y and not is_front:
                    step[2 + y - 1, 2 + x + dx] = base[y, x]
                step[2 + y + dy, 2 + x + dx] = base[y, x]
    _paste_pigeon(2, 0, step, add_outline=True)

    # Peck up/bob (bridge 1px neck shift cleanly)
    bob = np.zeros((bh + 4, bw + 4, 4), dtype=np.uint8)
    bob[2 + leg_y : 2 + bh, 2 : 2 + bw] = base[leg_y:bh, :]
    for y in range(0, leg_y + 1):
        for x in range(bw):
            if base[y, x, 3] <= 127:
                continue
            if x >= head_x:
                bob[2 + y + 1, 2 + x] = base[y, x]
                bob[2 + y + 1, 2 + x + 1] = base[y, x]
            else:
                bob[2 + y + 1, 2 + x] = base[y, x]
    _paste_pigeon(3, 0, bob, add_outline=True)

    # Row 1: 4 aerial flapping frames using dove's slate-blue & ivory wing palette
    wing_hi = np.array([232, 240, 248, 255], dtype=np.uint8)
    wing_mid = np.array([154, 174, 200, 255], dtype=np.uint8)
    wing_lo = np.array([104, 122, 148, 255], dtype=np.uint8)
    for f_idx in range(4):
        fl = np.zeros((44, 44, 4), dtype=np.uint8)
        ox, oy = (44 - bw) // 2, 11 + (-2 if f_idx == 0 else (2 if f_idx == 2 else 0))
        for y in range(0, leg_y):
            for x in range(bw):
                if base[y, x, 3] > 127:
                    fl[oy + y, ox + x] = base[y, x]
        for y in range(leg_y, bh):
            for x in range(bw):
                if base[y, x, 3] > 127:
                    fl[oy + y - 2, max(0, ox + x - 2)] = base[y, x]
        drw_im = Image.fromarray(fl, mode="RGBA")
        drw = ImageDraw.Draw(drw_im)
        sx, sy = ox + int(bw * 0.36), oy + int(bh * 0.45)
        if f_idx == 0:
            drw.polygon([(sx - 2, sy), (sx - 10, sy - 14), (sx + 3, sy - 11), (sx + 5, sy + 1)], fill=tuple(wing_mid))
            drw.polygon([(sx - 1, sy - 1), (sx - 8, sy - 12), (sx + 2, sy - 9), (sx + 3, sy)], fill=tuple(wing_hi))
        elif f_idx == 1:
            drw.polygon([(sx - 2, sy), (sx - 11, sy - 7), (sx + 4, sy - 6), (sx + 5, sy + 2)], fill=tuple(wing_mid))
            drw.polygon([(sx, sy - 1), (sx - 8, sy - 6), (sx + 3, sy - 4), (sx + 3, sy + 1)], fill=tuple(wing_hi))
        elif f_idx == 2:
            drw.polygon([(sx - 2, sy + 1), (sx - 7, sy + 13), (sx + 4, sy + 11), (sx + 5, sy + 1)], fill=tuple(wing_lo))
            drw.polygon([(sx, sy + 1), (sx - 5, sy + 10), (sx + 2, sy + 8), (sx + 3, sy + 1)], fill=tuple(wing_mid))
        else:
            drw.polygon([(sx - 2, sy), (sx - 9, sy - 10), (sx + 4, sy - 8), (sx + 5, sy + 1)], fill=tuple(wing_mid))
            drw.polygon([(sx, sy - 1), (sx - 7, sy - 8), (sx + 3, sy - 6), (sx + 3, sy)], fill=tuple(wing_hi))
        _paste_pigeon(f_idx, 1, np.array(drw_im, dtype=np.uint8), fy=39, add_outline=True)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path, format="PNG")


def _build_all_props(props_dir: pathlib.Path, chars_dir: pathlib.Path) -> dict[str, tuple[int, int]]:
    props_dir.mkdir(parents=True, exist_ok=True)
    rows_a = _segment_grid_sprites(CONCEPTS_DIR / "raw_props_sheet_a.png", expected_rows=2, min_len_y=40, min_len_x=35)
    rows_b = _segment_grid_sprites(CONCEPTS_DIR / "raw_props_sheet_b.png", expected_rows=2, min_len_y=40, min_len_x=35)
    if len(rows_a[0]) != 4 or len(rows_a[1]) != 4 or len(rows_b[0]) != 4 or len(rows_b[1]) != 4:
        raise RuntimeError(f"Unexpected prop sheet grid counts: A={[len(r) for r in rows_a]}, B={[len(r) for r in rows_b]}")

    prop_specs: list[tuple[str, np.ndarray, int, int | None, bool, int]] = [
        # (key, rgb_crop, target_h, target_w, punch_holes, hole_min_area)
        ("prop_sign_tavern", rows_a[0][0], 80, None, True, 200),
        ("prop_sign_forge", rows_a[0][1], 80, None, True, 200),
        ("prop_sign_bakery", rows_a[0][2], 80, None, True, 200),
        ("prop_sign_alchemy", rows_a[0][3], 80, None, True, 200),
        ("prop_lantern_warm", rows_a[1][0], 84, None, True, 200),
        ("prop_flower_box", rows_a[1][1], 72, None, True, 240),
        ("prop_potted_plant", rows_a[1][2], 88, None, True, 240),
        ("prop_food_feast", rows_a[1][3], 68, None, True, 300),
        ("prop_beer_mugs", rows_b[0][0], 72, None, True, 320),
        ("prop_tree_canopy", rows_b[0][1], 128, None, True, 320),
        ("prop_shrub_flowers", rows_b[0][2], 72, None, True, 320),
        ("prop_hanging_herbs", rows_b[0][3], 72, None, True, 200),
        ("prop_pennant_banner", rows_b[1][0], 96, None, True, 240),
        ("prop_wall_shield", rows_b[1][1], 88, None, True, 240),
    ]

    sizes: dict[str, tuple[int, int]] = {}
    for pkey, crop_rgb, th, tw, punch, h_area in prop_specs:
        keyed = _key_white_background(crop_rgb, punch_lower_holes=punch, hole_y_frac=0.10, hole_min_area=h_area)
        snapped = _snap_to_pixel_grid(keyed, target_h=th, target_w=tw, colors=48, min_island=14)
        im = Image.fromarray(snapped, mode="RGBA")
        im.save(props_dir / f"{pkey}.png", format="PNG")
        sizes[pkey] = im.size

    fire_sheet = _animate_hearth_fire_4frames(rows_b[1][2])
    fire_sheet.save(props_dir / "prop_hearth_fire_sheet.png", format="PNG")
    sizes["prop_hearth_fire_sheet"] = fire_sheet.size

    _build_pigeon_sheet_from_ai(rows_b[1][3], chars_dir / "pigeon_sheet.png")
    return sizes


# ---------------------------------------------------------------------------
# World Textures: AI Atlas Slicing, Toroidal Seamless Wrapping, Normals & Rough
# ---------------------------------------------------------------------------

FRAMED_PANELS = {
    "window_warm_leaded",
    "door_oak_arched",
    "bounty_board_parchment",
    "tapestry_windbell",
}

DIR_HORIZONTAL_ONLY = {
    "plaster_timber_cream",
    "plaster_sage_trim",
    "tavern_wood_wainscot",
    "tavern_bottle_wall",
    "bookshelf_scrolls",
    "rug_crimson_gold",
    "rug_teal_cream",
}

ROUGHNESS_PROFILES: dict[str, tuple[float, float]] = {
    "window_warm_leaded": (0.20, 0.70),
    "tavern_bottle_wall": (0.24, 0.72),
    "wood_oak_furniture": (0.48, 0.68),
    "wood_planks_oak": (0.52, 0.74),
    "door_oak_arched": (0.46, 0.74),
    "roof_terracotta": (0.56, 0.78),
    "roof_slate_blue": (0.54, 0.78),
    "tavern_wood_wainscot": (0.54, 0.76),
    "bookshelf_scrolls": (0.58, 0.80),
    "market_fruit_crates": (0.54, 0.82),
    "plaza_flagstone": (0.62, 0.86),
    "cobble_street": (0.64, 0.88),
    "curb_stone": (0.66, 0.88),
    "wood_deck_bridge": (0.66, 0.86),
    "timber_beam_dark": (0.64, 0.84),
    "stone_foundation": (0.70, 0.92),
    "hearth_brick_stone": (0.72, 0.92),
    "cliff_rock_strata": (0.74, 0.92),
    "bounty_board_parchment": (0.72, 0.88),
    "dirt_path_moss": (0.78, 0.94),
    "grass_terrace_wheat": (0.80, 0.94),
    "plaster_timber_cream": (0.78, 0.92),
    "plaster_warm_ochre": (0.80, 0.92),
    "plaster_sage_trim": (0.78, 0.92),
    "awning_red_cream": (0.82, 0.92),
    "awning_teal_gold": (0.82, 0.92),
    "awning_blue_cream": (0.82, 0.92),
    "rug_crimson_gold": (0.84, 0.94),
    "rug_teal_cream": (0.84, 0.94),
    "bed_quilt_plaid": (0.82, 0.93),
    "tapestry_windbell": (0.82, 0.93),
}


def _snap_tile_128(crop_rgb: np.ndarray, size: int = 128) -> np.ndarray:
    """Crisp center-patch pixel downsample of an AI texture cell to 128x128 RGB."""
    sh, sw, _ = crop_rgb.shape
    out = np.zeros((size, size, 3), dtype=np.uint8)
    ch = sh / float(size)
    cw = sw / float(size)
    for ty in range(size):
        sy0 = int(np.floor(ty * ch))
        sy1 = max(sy0 + 1, int(np.ceil((ty + 1) * ch)))
        cy0 = sy0 + int((sy1 - sy0) * 0.25)
        cy1 = max(cy0 + 1, sy1 - int((sy1 - sy0) * 0.25))
        for tx in range(size):
            sx0 = int(np.floor(tx * cw))
            sx1 = max(sx0 + 1, int(np.ceil((tx + 1) * cw)))
            cx0 = sx0 + int((sx1 - sx0) * 0.25)
            cx1 = max(cx0 + 1, sx1 - int((sx1 - sx0) * 0.25))
            pts = crop_rgb[cy0:cy1, cx0:cx1].reshape(-1, 3)
            luma = pts[:, 0].astype(np.int32) * 3 + pts[:, 1].astype(np.int32) * 5 + pts[:, 2].astype(np.int32) * 2
            out[ty, tx] = pts[int(np.argsort(luma)[len(luma) // 2])]
    return out


def _best_toroidal_shift(arr_f: np.ndarray, axis: int, min_s: int = 36, max_s: int = 92) -> int:
    """Find shift near half-width (64px) aligning phase AND placing outer edge on smooth pixels."""
    best_s = 64
    best_score = 1e18
    for s in range(min_s, max_s + 1, 2):
        rolled = np.roll(arr_f, s, axis=axis)
        if axis == 1:
            mismatch = float(np.mean(np.abs(arr_f[:, 44:84] - rolled[:, 44:84])))
            edge_gap = float(np.mean(np.abs(rolled[:, 0] - rolled[:, -1])))
        else:
            mismatch = float(np.mean(np.abs(arr_f[44:84, :] - rolled[44:84, :])))
            edge_gap = float(np.mean(np.abs(rolled[0, :] - rolled[-1, :])))
        score = mismatch + edge_gap * 1.8
        if score < best_score:
            best_score = score
            best_s = s
    return best_s


def _tie_periodic_rim(arr_f: np.ndarray, do_h: bool, do_v: bool, width: int = 4) -> np.ndarray:
    """Smoothly tie outermost periodic border rows/cols so quantized wrap_diff <= 8.0."""
    out = arr_f.copy()
    if do_h:
        for k in range(width):
            a = 1.0 - (k / float(width))
            avg_lr = 0.5 * (out[:, k] + out[:, 127 - k])
            out[:, k] = out[:, k] * (1.0 - a) + avg_lr * a
            out[:, 127 - k] = out[:, 127 - k] * (1.0 - a) + avg_lr * a
    if do_v:
        for k in range(width):
            a = 1.0 - (k / float(width))
            avg_tb = 0.5 * (out[k, :] + out[127 - k, :])
            out[k, :] = out[k, :] * (1.0 - a) + avg_tb * a
            out[127 - k, :] = out[127 - k, :] * (1.0 - a) + avg_tb * a
    return out


def _quantize_48_preserving_rim(arr_f: np.ndarray, tie_h: bool, tie_v: bool) -> np.ndarray:
    im = Image.fromarray(np.clip(arr_f + 0.5, 0, 255).astype(np.uint8), mode="RGB")
    q = im.quantize(colors=48, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    out = np.array(q, dtype=np.uint8)
    # Snap outermost 1px edge pair cleanly if quantization picked two slightly different bins
    if tie_h:
        avg_lr = ((out[:, 0].astype(np.int32) + out[:, -1].astype(np.int32)) // 2).astype(np.uint8)
        diff_lr = np.abs(out[:, 0].astype(np.int32) - out[:, -1].astype(np.int32)).mean(axis=-1) > 8.0
        out[diff_lr, 0] = avg_lr[diff_lr]
        out[diff_lr, -1] = avg_lr[diff_lr]
    if tie_v:
        avg_tb = ((out[0, :].astype(np.int32) + out[-1, :].astype(np.int32)) // 2).astype(np.uint8)
        diff_tb = np.abs(out[0, :].astype(np.int32) - out[-1, :].astype(np.int32)).mean(axis=-1) > 8.0
        out[0, diff_tb] = avg_tb[diff_tb]
        out[-1, diff_tb] = avg_tb[diff_tb]
    return out


def _dp_vertical_seam_mask(cost: np.ndarray) -> np.ndarray:
    """Find minimum-error vertical seam across (H, W) cost band; returns boolean mask (left of seam)."""
    h, w = cost.shape
    dp = np.zeros_like(cost, dtype=np.float32)
    dp[0] = cost[0]
    for y in range(1, h):
        prev = dp[y - 1]
        p_pad = np.pad(prev, 1, mode="edge")
        best_prev = np.minimum(p_pad[:-2], np.minimum(p_pad[1:-1], p_pad[2:]))
        dp[y] = cost[y] + best_prev
    seam_x = np.zeros(h, dtype=np.int32)
    seam_x[-1] = int(np.argmin(dp[-1]))
    for y in range(h - 2, -1, -1):
        cx = seam_x[y + 1]
        lo = max(0, cx - 1)
        hi = min(w - 1, cx + 1)
        seam_x[y] = lo + int(np.argmin(dp[y, lo : hi + 1]))
    xx = np.arange(w)[None, :]
    # Crisp 2px feather around DP seam to preserve pixel edges without blurry ghosting
    dist = xx - seam_x[:, None]
    return np.clip(0.5 + dist * 0.35, 0.0, 1.0).astype(np.float32)


def _quilt_seam_1d(a: np.ndarray, b: np.ndarray, axis: int, band_lo: int, band_hi: int) -> np.ndarray:
    """Cut from `a` to `b` along minimum-error DP seam inside [band_lo, band_hi] along `axis`."""
    diff = np.mean(np.abs(a - b), axis=-1)
    if axis == 1:
        w_band = _dp_vertical_seam_mask(diff[:, band_lo:band_hi])
        mask = np.zeros((128, 128), dtype=np.float32)
        mask[:, band_lo:band_hi] = w_band
        mask[:, band_hi:] = 1.0
    else:
        w_band = _dp_vertical_seam_mask(diff[band_lo:band_hi, :].T).T
        mask = np.zeros((128, 128), dtype=np.float32)
        mask[band_lo:band_hi, :] = w_band
        mask[band_hi:, :] = 1.0
    return a * (1.0 - mask[:, :, None]) + b * mask[:, :, None]


def _flatten_shading_for_awning(rgb_u8: np.ndarray) -> np.ndarray:
    """Remove low-frequency diagonal lighting gradient across awnings while keeping crisp weave & stripes."""
    f = rgb_u8.astype(np.float32)
    # Row-wise brightness normalization preserves vertical stripes & pixel weave while removing diagonal drape shadow
    row_mean = np.mean(f, axis=(1, 2), keepdims=True)
    global_mean = np.mean(f, keepdims=True)
    leveled = f * (global_mean / np.maximum(row_mean, 20.0))
    return np.clip(leveled + 0.5, 0, 255).astype(np.uint8)


def _make_seamless_2d(rgb_u8: np.ndarray, is_awning: bool = False) -> np.ndarray:
    """Image-Quilting DP minimum-error toroidal wrap: razor-sharp stones/stripes, ZERO ghosting!"""
    if is_awning:
        rgb_u8 = _flatten_shading_for_awning(rgb_u8)
    f = rgb_u8.astype(np.float32)
    sx = _best_toroidal_shift(f, axis=1)
    # Horizontal wrap: roll x by sx so x=0/127 seam sits near center, then DP quilt left->rolled->right
    rolled_x = np.roll(f, sx, axis=1)
    # Start with `rolled_x` on outer margins (continuous across x=0/127), quilt into `f` in [14..42], quilt back to `rolled_x` in [86..114]
    h_pass = _quilt_seam_1d(rolled_x, f, axis=1, band_lo=14, band_hi=42)
    h_pass = _quilt_seam_1d(h_pass, rolled_x, axis=1, band_lo=86, band_hi=114)

    # Vertical wrap: roll y by sy so y=0/127 seam sits near center, then DP quilt top->h_pass->bottom
    sy = _best_toroidal_shift(h_pass, axis=0)
    rolled_y = np.roll(h_pass, sy, axis=0)
    v_pass = _quilt_seam_1d(rolled_y, h_pass, axis=0, band_lo=14, band_hi=42)
    v_pass = _quilt_seam_1d(v_pass, rolled_y, axis=0, band_lo=86, band_hi=114)

    tied = _tie_periodic_rim(v_pass, do_h=True, do_v=True, width=3)
    return _quantize_48_preserving_rim(tied, tie_h=True, tie_v=True)


def _make_seamless_horiz_plus_vrim(rgb_u8: np.ndarray, rim_only: bool = False) -> np.ndarray:
    """Horizontal DP quilt wrap (for wall/shelf elevations) or symmetric edge rim tie (for rugs)."""
    f = rgb_u8.astype(np.float32)
    if not rim_only:
        sx = _best_toroidal_shift(f, axis=1)
        rolled_x = np.roll(f, sx, axis=1)
        f = _quilt_seam_1d(rolled_x, f, axis=1, band_lo=14, band_hi=42)
        f = _quilt_seam_1d(f, rolled_x, axis=1, band_lo=86, band_hi=114)
    tied = _tie_periodic_rim(f, do_h=True, do_v=True, width=4)
    return _quantize_48_preserving_rim(tied, tie_h=True, tie_v=True)


def _compute_normal_and_rough(rgb_u8: np.ndarray, key: str) -> tuple[np.ndarray, np.ndarray]:
    """Derive seamless OpenGL tangent-space normal map & calibrated roughness from pixel albedo."""
    f = rgb_u8.astype(np.float32) / 255.0
    luma = 0.299 * f[:, :, 0] + 0.587 * f[:, :, 1] + 0.114 * f[:, :, 2]

    # Enhance dark mortar/seam crevices & emphasize relief edges cleanly
    crevice = np.clip((0.28 - luma) * 2.5, 0.0, 1.0)
    height = np.clip(luma * 0.85 + 0.15 - crevice * 0.45, 0.0, 1.0)

    # Periodic Sobel gradients
    tl = np.roll(np.roll(height, 1, axis=0), 1, axis=1)
    tc = np.roll(height, 1, axis=0)
    tr = np.roll(np.roll(height, 1, axis=0), -1, axis=1)
    ml = np.roll(height, 1, axis=1)
    mr = np.roll(height, -1, axis=1)
    bl = np.roll(np.roll(height, -1, axis=0), 1, axis=1)
    bc = np.roll(height, -1, axis=0)
    br = np.roll(np.roll(height, -1, axis=0), -1, axis=1)

    dhdx = ((tr + 2.0 * mr + br) - (tl + 2.0 * ml + bl)) * 0.25
    dhdy_img = ((bl + 2.0 * bc + br) - (tl + 2.0 * tc + tr)) * 0.25

    strength = 2.0 if key in ("plaster_warm_ochre", "plaster_timber_cream", "awning_red_cream", "awning_teal_gold", "awning_blue_cream") else 3.3
    nx = -dhdx * strength
    ny = dhdy_img * strength
    nz = np.ones_like(height, dtype=np.float32)
    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    nrm_rgb = np.stack([(nx * inv_len) * 0.5 + 0.5, (ny * inv_len) * 0.5 + 0.5, (nz * inv_len) * 0.5 + 0.5], axis=-1)
    nrm_u8 = np.clip(nrm_rgb * 255.0 + 0.5, 0, 255).astype(np.uint8)

    r_lo, r_hi = ROUGHNESS_PROFILES.get(key, (0.65, 0.88))
    if key == "window_warm_leaded":
        # Bright golden panes are smooth reflective glass (~0.20), dark mullions are rough wood (~0.70)
        rough = np.where(luma > 0.45, r_lo, r_hi)
    elif key == "tavern_bottle_wall":
        # Colored glass bottles (~0.24..0.38) vs dark oak shelves (~0.72)
        sat = f.max(axis=-1) - f.min(axis=-1)
        rough = np.where(sat > 0.22, r_lo, r_hi)
    else:
        rough = r_hi - (r_hi - r_lo) * np.clip(luma, 0.0, 1.0)
    rgh_u8 = np.clip(rough * 255.0 + 0.5, 0, 255).astype(np.uint8)
    return nrm_u8, rgh_u8


def _slice_atlas_cells(path: pathlib.Path, n: int, keys_grid: list[list[str]]) -> dict[str, np.ndarray]:
    arr = np.array(Image.open(path).convert("RGB"))
    h, w, _ = arr.shape
    cell_h = h / float(n)
    cell_w = w / float(n)
    out: dict[str, np.ndarray] = {}
    for r in range(n):
        for c in range(n):
            key = keys_grid[r][c]
            y0, y1 = r * cell_h, (r + 1) * cell_h
            x0, x1 = c * cell_w, (c + 1) * cell_w
            inset_frac = 0.014 if key in FRAMED_PANELS else 0.045
            iy = int(round(cell_h * inset_frac))
            ix = int(round(cell_w * inset_frac))
            crop = arr[int(round(y0)) + iy : int(round(y1)) - iy, int(round(x0)) + ix : int(round(x1)) - ix]
            if key == "bed_quilt_plaid":
                # Isolate cozy woven plaid quilt patch below headboard/pillow (y in 45%..98%)
                ch = crop.shape[0]
                crop = crop[int(round(ch * 0.46)) : int(round(ch * 0.98)), :]
            out[key] = crop.copy()
    return out


def _build_all_textures(tex_dir: pathlib.Path, keys: list[str]) -> dict[str, dict[str, float]]:
    tex_dir.mkdir(parents=True, exist_ok=True)

    crops: dict[str, np.ndarray] = {}
    crops.update(
        _slice_atlas_cells(
            CONCEPTS_DIR / "raw_tiles_ground_wall.png",
            3,
            [
                ["cobble_street", "plaza_flagstone", "curb_stone"],
                ["dirt_path_moss", "stone_foundation", "cliff_rock_strata"],
                ["grass_terrace_wheat", "wood_planks_oak", "wood_deck_bridge"],
            ],
        )
    )
    crops.update(
        _slice_atlas_cells(
            CONCEPTS_DIR / "raw_tiles_arch_roof.png",
            3,
            [
                ["plaster_timber_cream", "plaster_warm_ochre", "plaster_sage_trim"],
                ["tavern_wood_wainscot", "roof_terracotta", "roof_slate_blue"],
                ["timber_beam_dark", "wood_oak_furniture", "hearth_brick_stone"],
            ],
        )
    )
    crops.update(
        _slice_atlas_cells(
            CONCEPTS_DIR / "raw_tiles_interior_market.png",
            3,
            [
                ["window_warm_leaded", "door_oak_arched", "rug_crimson_gold"],
                ["rug_teal_cream", "tavern_bottle_wall", "bed_quilt_plaid"],
                ["market_fruit_crates", "bookshelf_scrolls", "bounty_board_parchment"],
            ],
        )
    )
    crops.update(
        _slice_atlas_cells(
            CONCEPTS_DIR / "raw_tiles_tapestry_awnings.png",
            2,
            [
                ["tapestry_windbell", "awning_red_cream"],
                ["awning_teal_gold", "awning_blue_cream"],
            ],
        )
    )

    report: dict[str, dict[str, float]] = {}
    for key in keys:
        if key not in crops:
            raise KeyError(f"Missing texture crop for key: {key}")
        snapped = _snap_tile_128(crops[key], size=128)
        if key in FRAMED_PANELS:
            im = Image.fromarray(snapped, mode="RGB")
            q = im.quantize(colors=48, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
            final_rgb = np.array(q, dtype=np.uint8)
        elif key in ("rug_crimson_gold", "rug_teal_cream"):
            final_rgb = _make_seamless_horiz_plus_vrim(snapped, rim_only=True)
        elif key in DIR_HORIZONTAL_ONLY:
            final_rgb = _make_seamless_horiz_plus_vrim(snapped, rim_only=False)
        else:
            final_rgb = _make_seamless_2d(snapped, is_awning=key.startswith("awning_"))

        nrm_u8, rgh_u8 = _compute_normal_and_rough(final_rgb, key)
        Image.fromarray(final_rgb, mode="RGB").save(tex_dir / f"{key}.png", format="PNG")
        Image.fromarray(nrm_u8, mode="RGB").save(tex_dir / f"{key}_normal.png", format="PNG")
        Image.fromarray(rgh_u8, mode="L").save(tex_dir / f"{key}_rough.png", format="PNG")

        edge_h = float(np.mean(np.abs(final_rgb[:, 0].astype(np.float32) - final_rgb[:, -1].astype(np.float32))))
        edge_v = float(np.mean(np.abs(final_rgb[0, :].astype(np.float32) - final_rgb[-1, :].astype(np.float32))))
        report[key] = {
            "framed_panel": key in FRAMED_PANELS,
            "mean_luma": round(float(np.mean(final_rgb)) / 255.0, 4),
            "mean_rough": round(float(np.mean(rgh_u8)) / 255.0, 4),
            "wrap_diff_h": round(edge_h, 2),
            "wrap_diff_v": round(edge_v, 2),
        }
    return report


# ---------------------------------------------------------------------------
# Visual Audit Contact Sheet + Contract Verification
# ---------------------------------------------------------------------------

def _get_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for p in ("C:/Windows/Fonts/consola.ttf", "C:/Windows/Fonts/arial.ttf", "C:/Windows/Fonts/segoeui.ttf"):
        if pathlib.Path(p).exists():
            try:
                return ImageFont.truetype(p, size=size)
            except Exception:
                pass
    return ImageFont.load_default()


def _compose_audit_contact_sheet(
    chars_dir: pathlib.Path,
    props_dir: pathlib.Path,
    tex_dir: pathlib.Path,
    contract: dict[str, Any],
    out_path: pathlib.Path,
) -> None:
    W, H = 1920, 1740
    board = Image.new("RGB", (W, H), (28, 24, 22))
    drw = ImageDraw.Draw(board)
    f_hdr = _get_font(20)
    f_sec = _get_font(16)
    f_lbl = _get_font(13)

    drw.rectangle([0, 0, W, 62], fill=(44, 34, 28))
    drw.text((24, 10), "ROUND 25 v2 HD-2D PIXEL ASSET AUDIT SHEET (AI-CRAFTED CHARS 78-84PX + PROPS + 31 SEAMLESS TILES)", fill=(250, 232, 188), font=f_hdr)
    drw.text((24, 36), "True 3-View Heroes & NPCs | Integer-Pixel Stride | Zero Stray Islands | Toroidal Seamless Wrap (diff<=10) | Normal+Rough", fill=(186, 208, 198), font=f_lbl)

    # Band 1: Heroes
    drw.text((24, 74), "1. PARTY HEROES (AREN / LINA / MIA) - 4-DIR (DOWN / UP / RIGHT / LEFT) + WALK0 (78-84px)", fill=(242, 204, 126), font=f_sec)
    y_cur = 100
    x_cur = 24
    for hkey in ("aren", "lina", "mia"):
        sh = Image.open(chars_dir / f"{hkey}_sheet.png").convert("RGBA")
        samples = [(0, 0), (1, 0), (2, 0), (3, 0), (2, 2)]
        drw.rectangle([x_cur, y_cur, x_cur + 590, y_cur + 216], fill=(56, 52, 49), outline=(140, 114, 78))
        drw.text((x_cur + 10, y_cur + 5), f"{hkey.upper()} (96x96 -> 114px preview)", fill=(244, 234, 210), font=f_lbl)
        for i, (r, c) in enumerate(samples):
            cell = sh.crop((c * 96, r * 96, (c + 1) * 96, (r + 1) * 96)).resize((114, 114), Image.Resampling.NEAREST)
            px = x_cur + 8 + i * 116
            py = y_cur + 28
            drw.rectangle([px, py, px + 114, py + 114], fill=(178, 162, 138))
            board.paste(cell, (px, py), cell)
            lbl = ["DOWN", "UP", "RIGHT", "LEFT", "WALK0"][i]
            drw.text((px + 34, py + 122), lbl, fill=(214, 210, 198), font=f_lbl)
        x_cur += 616

    # Band 2: 8 Town NPCs
    y_cur = 332
    drw.text((24, y_cur), "2. TOWN NPCS (TRUE 3-VIEW TURNAROUNDS: DOWN / UP / RIGHT / WALK0)", fill=(242, 204, 126), font=f_sec)
    y_cur += 24
    npc_keys = ["morris", "marta", "hawk", "merchant", "bard", "villager_f", "patron_a", "patron_b"]
    for idx, nkey in enumerate(npc_keys):
        col, row = idx % 4, idx // 4
        bx = 24 + col * 468
        by = y_cur + row * 144
        drw.rectangle([bx, by, bx + 452, by + 132], fill=(54, 49, 46), outline=(122, 102, 74))
        drw.text((bx + 8, by + 4), nkey.upper(), fill=(242, 224, 184), font=f_lbl)
        sh = Image.open(chars_dir / f"{nkey}_sheet.png").convert("RGBA")
        for s_i, (r, c) in enumerate([(0, 0), (1, 0), (2, 0), (0, 2)]):
            cell = sh.crop((c * 96, r * 96, (c + 1) * 96, (r + 1) * 96)).resize((104, 104), Image.Resampling.NEAREST)
            px = bx + 8 + s_i * 109
            py = by + 22
            drw.rectangle([px, py, px + 104, py + 104], fill=(175, 160, 138))
            board.paste(cell, (px, py), cell)

    # Band 3: 15 Props + Pigeon
    y_cur += 296
    drw.text((24, y_cur), "3. 15 AI-CRAFTED CUTOUT PIXEL PROPS + PIGEON SHEET (NEAREST)", fill=(242, 204, 126), font=f_sec)
    y_cur += 24
    prop_items: list[tuple[str, Image.Image]] = []
    for pkey in contract["prop_sprite_keys"]:
        prop_items.append((pkey.replace("prop_", ""), Image.open(props_dir / f"{pkey}.png").convert("RGBA")))
    prop_items.append(("pigeon_sheet", Image.open(chars_dir / "pigeon_sheet.png").convert("RGBA")))

    for idx, (label, pim) in enumerate(prop_items):
        col, row = idx % 8, idx // 8
        bx = 24 + col * 234
        by = y_cur + row * 122
        drw.rectangle([bx, by, bx + 224, by + 112], fill=(52, 48, 46), outline=(110, 96, 76))
        drw.rectangle([bx + 4, by + 4, bx + 220, by + 90], fill=(154, 144, 128))
        scale = min(210.0 / pim.width, 80.0 / pim.height)
        tw = max(16, int(round(pim.width * scale)))
        th = max(16, int(round(pim.height * scale)))
        zoom = pim.resize((tw, th), Image.Resampling.NEAREST)
        board.paste(zoom, (bx + 112 - tw // 2, by + 47 - th // 2), zoom)
        drw.text((bx + 6, by + 93), label[:24], fill=(228, 220, 204), font=f_lbl)

    # Band 4: 6x6 Grid of 31 Seamless 128x128 World Textures
    y_cur += 252
    drw.text((24, y_cur), "4. ALL 31 AI-CRAFTED 128x128 WORLD TEXTURES (ALBEDO | NORMAL | ROUGHNESS)", fill=(242, 204, 126), font=f_sec)
    y_cur += 24
    for idx, tkey in enumerate(list(contract["texture_keys"])):
        col, row = idx % 6, idx // 6
        bx = 24 + col * 312
        by = y_cur + row * 124
        drw.rectangle([bx, by, bx + 302, by + 116], fill=(48, 43, 40), outline=(105, 92, 74))
        alb = Image.open(tex_dir / f"{tkey}.png").convert("RGB").resize((88, 88), Image.Resampling.NEAREST)
        nrm = Image.open(tex_dir / f"{tkey}_normal.png").convert("RGB").resize((88, 88), Image.Resampling.NEAREST)
        rgh = Image.open(tex_dir / f"{tkey}_rough.png").convert("RGB").resize((88, 88), Image.Resampling.NEAREST)
        board.paste(alb, (bx + 6, by + 6))
        board.paste(nrm, (bx + 106, by + 6))
        board.paste(rgh, (bx + 206, by + 6))
        drw.text((bx + 8, by + 97), tkey, fill=(235, 225, 202), font=f_lbl)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    board.save(out_path, format="PNG")


def _count_small_islands(cell_rgba: np.ndarray, min_area: int = 14) -> int:
    h, w, _ = cell_rgba.shape
    fg = cell_rgba[:, :, 3] > 127
    seen = np.zeros((h, w), dtype=bool)
    small = 0
    for sy, sx in zip(*np.where(fg)):
        if seen[sy, sx]:
            continue
        q = deque([(int(sy), int(sx))])
        seen[sy, sx] = True
        cnt = 0
        while q:
            y, x = q.popleft()
            cnt += 1
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    if dy == 0 and dx == 0:
                        continue
                    ny, nx = y + dy, x + dx
                    if 0 <= ny < h and 0 <= nx < w and not seen[ny, nx] and fg[ny, nx]:
                        seen[ny, nx] = True
                        q.append((ny, nx))
        if cnt < min_area:
            small += 1
    return small


def verify_contract_assets(contract: dict[str, Any], tex_report: dict[str, dict[str, float]]) -> dict[str, Any]:
    tex_dir = ROOT / "godot_project" / "assets" / "round25_hd2d_xc2" / "textures"
    chars_dir = ROOT / "godot_project" / "assets" / "round25_hd2d_xc2" / "sprites" / "chars"
    props_dir = ROOT / "godot_project" / "assets" / "round25_hd2d_xc2" / "sprites" / "props"

    missing: list[str] = []
    errors: list[str] = []

    for tk in contract["texture_keys"]:
        for suffix in ("", "_normal", "_rough"):
            p = tex_dir / f"{tk}{suffix}.png"
            if not p.exists():
                missing.append(str(p))
                continue
            with Image.open(p) as im:
                if im.size != (128, 128):
                    errors.append(f"{p.name}: expected 128x128, got {im.size}")
                if int(np.array(im).max()) == 0:
                    errors.append(f"{p.name}: all zero pixels")
        if tk not in FRAMED_PANELS:
            tr = tex_report.get(tk, {})
            if tr.get("wrap_diff_h", 999.0) > 10.0 or tr.get("wrap_diff_v", 999.0) > 10.0:
                errors.append(f"{tk}: wrap_diff too high (h={tr.get('wrap_diff_h')}, v={tr.get('wrap_diff_v')})")

    for pk in contract["prop_sprite_keys"]:
        p = props_dir / f"{pk}.png"
        if not p.exists():
            missing.append(str(p))
            continue
        with Image.open(p) as im:
            if im.mode != "RGBA":
                errors.append(f"{p.name}: expected RGBA, got {im.mode}")
            if int((np.array(im)[:, :, 3] > 127).sum()) < 40:
                errors.append(f"{p.name}: too few opaque pixels")

    for ck in contract["char_sprite_keys"]:
        p = chars_dir / f"{ck}_sheet.png"
        if not p.exists():
            missing.append(str(p))
            continue
        with Image.open(p) as im:
            if im.size != (576, 384) or im.mode != "RGBA":
                errors.append(f"{p.name}: expected 576x384 RGBA, got {im.size} {im.mode}")
                continue
            arr = np.array(im)
            for r in range(4):
                for c in range(6):
                    cell = arr[r * 96 : (r + 1) * 96, c * 96 : (c + 1) * 96]
                    fg = cell[:, :, 3] > 127
                    if int(fg.sum()) < 200:
                        errors.append(f"{p.name} cell ({r},{c}): empty/tiny")
                        continue
                    ys = np.where(fg.any(axis=1))[0]
                    char_h = int(ys[-1] - ys[0] + 1)
                    if not (78 <= char_h <= 84):
                        errors.append(f"{p.name} cell ({r},{c}): height {char_h} outside [78..84]")
                    if int(ys[-1]) != FOOT_Y_PX:
                        errors.append(f"{p.name} cell ({r},{c}): foot y={int(ys[-1])} != {FOOT_Y_PX}")
                    small_isl = _count_small_islands(cell, min_area=14)
                    if small_isl > 0:
                        errors.append(f"{p.name} cell ({r},{c}): {small_isl} stray island(s) < 14px")

    pig = chars_dir / "pigeon_sheet.png"
    if not pig.exists():
        missing.append(str(pig))
    else:
        with Image.open(pig) as im:
            if im.size != (192, 96) or im.mode != "RGBA":
                errors.append(f"pigeon_sheet.png: expected 192x96 RGBA, got {im.size} {im.mode}")
            else:
                parr = np.array(im)
                for r in range(2):
                    for c in range(4):
                        cell = parr[r * 48 : (r + 1) * 48, c * 48 : (c + 1) * 48]
                        if int((cell[:, :, 3] > 127).sum()) < 40:
                            errors.append(f"pigeon_sheet.png cell ({r},{c}): empty")

    if missing or errors:
        raise RuntimeError(f"Asset verification failed! missing={missing}, errors={errors[:15]}")

    repeating_wrap_h = [v["wrap_diff_h"] for k, v in tex_report.items() if k not in FRAMED_PANELS]
    repeating_wrap_v = [v["wrap_diff_v"] for k, v in tex_report.items() if k not in FRAMED_PANELS]
    return {
        "textures_files": len(contract["texture_keys"]) * 3,
        "props_files": len(contract["prop_sprite_keys"]),
        "char_sheets": len(contract["char_sprite_keys"]) + 1,
        "total_files_verified": len(contract["texture_keys"]) * 3 + len(contract["prop_sprite_keys"]) + len(contract["char_sprite_keys"]) + 1,
        "repeating_tiles_count": len(repeating_wrap_h),
        "max_repeating_wrap_diff_h": max(repeating_wrap_h) if repeating_wrap_h else 0.0,
        "max_repeating_wrap_diff_v": max(repeating_wrap_v) if repeating_wrap_v else 0.0,
        "errors": 0,
    }


def main() -> int:
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument("--heroes-only", action="store_true", help="Rebuild only Aren/Lina/Mia sprite sheets + walk audit strip")
    args = ap.parse_args()

    contract = json.loads(CONTRACT_PATH.read_text(encoding="utf-8"))
    assets_root = ROOT / "godot_project" / "assets" / "round25_hd2d_xc2"
    tex_dir = assets_root / "textures"
    chars_dir = assets_root / "sprites" / "chars"
    props_dir = assets_root / "sprites" / "props"

    if args.heroes_only:
        print("[HEROES-ONLY] Re-forging Aren / Lina / Mia with genuine AI walk cycles...")
        char_stats = _build_all_characters(chars_dir, list(contract["char_sprite_keys"]), heroes_only=True)
        walk_strip = AUDIT_DIR / "r25_hero_walk_cycles_strip.png"
        _compose_hero_walk_strip(chars_dir, walk_strip)
        audit_sheet = AUDIT_DIR / "r25_sprites_and_tiles_sheet.png"
        _compose_audit_contact_sheet(chars_dir, props_dir, tex_dir, contract, audit_sheet)
        for k in ("aren", "lina", "mia"):
            im = np.asarray(Image.open(chars_dir / f"{k}_sheet.png").convert("RGBA"))
            islands = sum(_count_small_islands(im[r*96:(r+1)*96, c*96:(c+1)*96]) for r in range(4) for c in range(6))
            print(f"  -> {k}_sheet.png {im.shape[1]}x{im.shape[0]} stray_islands={islands}")
        print("[OK] Saved:", walk_strip.relative_to(ROOT))
        return 0

    print("[1/4] Building all 31 128x128 AI pixel world textures + seamless wrap + normal/rough...")
    tex_report = _build_all_textures(tex_dir, list(contract["texture_keys"]))
    print(f"  -> Built {len(tex_report) * 3} texture files.")

    print("[2/4] Slicing & pixel-snapping 15 AI cutout props + AI pigeon sheet...")
    prop_sizes = _build_all_props(props_dir, chars_dir)
    print(f"  -> Built {len(prop_sizes)} prop files + pigeon_sheet.png.")

    print("[3/4] Forging 11 character sprite sheets (78-84px, true 3-view NPCs, genuine hero walk cycles)...")
    char_stats = _build_all_characters(chars_dir, list(contract["char_sprite_keys"]))
    _compose_hero_walk_strip(chars_dir, AUDIT_DIR / "r25_hero_walk_cycles_strip.png")
    print(f"  -> Built {len(char_stats)} character sheets.")

    print("[4/4] Verifying contract, island filters & wrap_diff <= 10 + composing audit sheet...")
    verify_res = verify_contract_assets(contract, tex_report)
    audit_sheet = AUDIT_DIR / "r25_sprites_and_tiles_sheet.png"
    _compose_audit_contact_sheet(chars_dir, props_dir, tex_dir, contract, audit_sheet)

    manifest = {
        "version": "v2_ai_forged",
        "verification": verify_res,
        "audit_sheet": str(audit_sheet.relative_to(ROOT)).replace("\\", "/"),
        "characters": char_stats,
        "props": {k: list(v) for k, v in prop_sizes.items()},
        "textures": tex_report,
    }
    manifest_path = AUDIT_DIR / "r25_asset_manifest.json"
    manifest_path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    print("[VERIFIED]", json.dumps(verify_res, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
