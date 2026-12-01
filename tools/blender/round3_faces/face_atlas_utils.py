"""Round 3 2048x2048 character texture atlas generator using Nano Banana 4-expression sheets.

Layout (2048x2048 top-down PNG coordinates):
- Top 3 rows (cy = 0..2, rows 0..1536, Blender UV v in [0.25, 1.00]):
  Exact 2x-upscaled KayKit 8x3 swatch cells (each 256x512 px) with all Round 2
  cell_overrides repainted cleanly at 256x512 resolution (zero cross-cell bleed).
- Bottom row (cy = 3, rows 1536..2048, Blender UV v in [0.00, 0.25]):
  4 extracted 512x512 expression tiles placed side-by-side:
    Tile 0 (Neutral   / 普通): cols    0..512  (Blender u in [0.00, 0.25])
    Tile 1 (Happy     / 笑):   cols  512..1024 (Blender u in [0.25, 0.50])
    Tile 2 (Surprised / 惊讶): cols 1024..1536 (Blender u in [0.50, 0.75])
    Tile 3 (Angry     / 生气): cols 1536..2048 (Blender u in [0.75, 1.00])

Each tile's background skin color is measured from its perimeter pixels, smoothly
harmonized into exact PALETTE["SKIN"] (#FAD4B8), and perimeter-feathered so there
is zero rectangular square seam against the surrounding KayKit head skin.
"""

import os
import sys
import numpy as np
import bpy

THIS_DIR = os.path.dirname(os.path.abspath(__file__))
ROUND2_DIR = os.path.abspath(os.path.join(THIS_DIR, "..", "round2_chars"))
if ROUND2_DIR not in sys.path:
    sys.path.insert(0, ROUND2_DIR)

from tex_palette_utils import PALETTE, load_blender_image_rgba_topdown


def _srgb_norm(rgb):
    return np.array([rgb[0] / 255.0, rgb[1] / 255.0, rgb[2] / 255.0], dtype=np.float32)


def _repaint_cell_2k(canvas_topdown_2k, cx, cy, base_rgb, top_rgb=None, bot_rgb=None, edge_strip=True):
    """Paint one 256x512 swatch cell (cx in 0..7, cy in 0..2 top-down) in a 2048x2048 canvas."""
    cw, ch = 256, 512
    x0, x1 = cx * cw, (cx + 1) * cw
    y0, y1 = cy * ch, (cy + 1) * ch

    base = _srgb_norm(base_rgb)
    top = np.clip(base * 1.12 + 0.02, 0.0, 1.0) if top_rgb is None else _srgb_norm(top_rgb)
    bot = np.clip(base * 0.78, 0.0, 1.0) if bot_rgb is None else _srgb_norm(bot_rgb)

    ys = np.arange(ch, dtype=np.float32)[:, None]
    t = 1.0 - (ys / float(ch - 1))  # 1 at top (y=0), 0 at bottom (y=ch-1)
    grad = bot[None, None, :] * (1.0 - t[..., None]) + top[None, None, :] * t[..., None]
    cell = np.broadcast_to(grad, (ch, cw, 3)).copy()

    if edge_strip:
        hi = np.clip(cell[:, 212:236, :] * 1.14 + 0.03, 0.0, 1.0)
        cell[32:480, 212:236, :] = hi[32:480, :, :]

    canvas_topdown_2k[y0:y1, x0:x1, :3] = np.clip(cell, 0.0, 1.0)
    canvas_topdown_2k[y0:y1, x0:x1, 3] = 1.0


def _resample_tile_bilinear(tile_rgb, fit_scale=1.0, pivot=(0.5, 0.5), shift_y=0.0, bg_rgb=None):
    """Uniformly scale and shift a 512x512 tile around pivot using bilinear sampling."""
    if abs(fit_scale - 1.0) < 1e-4 and abs(shift_y) < 1e-4:
        return tile_rgb.copy()

    h, w = tile_rgb.shape[:2]
    if bg_rgb is None:
        perim = np.concatenate([tile_rgb[0, :, :], tile_rgb[-1, :, :], tile_rgb[:, 0, :], tile_rgb[:, -1, :]], axis=0)
        bg_rgb = np.median(perim, axis=0)

    ys = (np.arange(h, dtype=np.float32) + 0.5) / float(h)
    xs = (np.arange(w, dtype=np.float32) + 0.5) / float(w)
    gx, gy = np.meshgrid(xs, ys)

    px, py = pivot
    sx_norm = px + (gx - px) / fit_scale
    sy_norm = py + (gy - py - shift_y) / fit_scale

    sx = sx_norm * float(w) - 0.5
    sy = sy_norm * float(h) - 0.5

    x0 = np.floor(sx).astype(np.int32)
    y0 = np.floor(sy).astype(np.int32)
    x1 = x0 + 1
    y1 = y0 + 1

    fx = (sx - x0)[..., None]
    fy = (sy - y0)[..., None]

    in_bounds = (sx >= 0.0) & (sx <= w - 1.0) & (sy >= 0.0) & (sy <= h - 1.0)

    x0c = np.clip(x0, 0, w - 1)
    x1c = np.clip(x1, 0, w - 1)
    y0c = np.clip(y0, 0, h - 1)
    y1c = np.clip(y1, 0, h - 1)

    c00 = tile_rgb[y0c, x0c]
    c10 = tile_rgb[y0c, x1c]
    c01 = tile_rgb[y1c, x0c]
    c11 = tile_rgb[y1c, x1c]

    interp = (
        c00 * (1.0 - fx) * (1.0 - fy)
        + c10 * fx * (1.0 - fy)
        + c01 * (1.0 - fx) * fy
        + c11 * fx * fy
    )
    out = np.where(in_bounds[..., None], interp, bg_rgb[None, None, :])
    return np.clip(out, 0.0, 1.0).astype(np.float32)


def _harmonize_and_feather_tile(tile_rgb, target_skin_rgb, border_inner_px=8, border_outer_px=28):
    """Harmonize tile skin background to exact target_skin_rgb and feather perimeter smoothly.

    Steps:
    1. Sample the outer 10px perimeter ring of the 512x512 tile to obtain median bg_rgb.
    2. Compute per-pixel RGB distance to bg_rgb (in 0..255 units) and apply a smooth
       exponential weight w_bg so pure skin pixels shift seamlessly to exact target_skin_rgb
       while blush, highlights, irises, and dark ink lines retain full fidelity.
    3. Feather the outer perimeter [border_inner_px .. border_outer_px] into exact
       target_skin_rgb so all 4 tile edges are 100% uniform #FAD4B8 (zero square seam,
       zero mipmap bleed across tiles).
    """
    h, w = tile_rgb.shape[:2]
    perim = np.concatenate([
        tile_rgb[:10, :, :].reshape(-1, 3),
        tile_rgb[-10:, :, :].reshape(-1, 3),
        tile_rgb[:, :10, :].reshape(-1, 3),
        tile_rgb[:, -10:, :].reshape(-1, 3),
    ], axis=0)
    bg_rgb = np.median(perim, axis=0)

    diff_255 = np.sqrt(np.sum(((tile_rgb - bg_rgb[None, None, :]) * 255.0) ** 2, axis=-1))
    # Smooth transition: d <= 5 -> w=1.0, d >= 26 -> w=0.0
    t_d = np.clip((diff_255 - 5.0) / 21.0, 0.0, 1.0)
    w_bg = 1.0 - (t_d * t_d * (3.0 - 2.0 * t_d))

    delta = (target_skin_rgb - bg_rgb)[None, None, :]
    harmonized = np.clip(tile_rgb + w_bg[..., None] * delta, 0.0, 1.0)

    # Outer perimeter feather to exact target_skin_rgb
    yy = np.arange(h, dtype=np.float32)[:, None]
    xx = np.arange(w, dtype=np.float32)[None, :]
    edge_dist = np.minimum(np.minimum(xx, (w - 1) - xx), np.minimum(yy, (h - 1) - yy))
    t_e = np.clip((edge_dist - float(border_inner_px)) / float(max(1, border_outer_px - border_inner_px)), 0.0, 1.0)
    feather = t_e * t_e * (3.0 - 2.0 * t_e)

    final_tile = target_skin_rgb[None, None, :] * (1.0 - feather[..., None]) + harmonized * feather[..., None]
    return np.clip(final_tile, 0.0, 1.0).astype(np.float32), (bg_rgb * 255.0).round(1).tolist()


def build_and_bind_character_texture_2k(
    char_id,
    base_tex_path,
    cell_overrides,
    face_sheet_path,
    out_tex_dir,
    tile_fit_cfg=None,
    skin_rgb=None,
):
    """Build a 2048x2048 character texture with 4 Nano Banana expression tiles along Row 3."""
    os.makedirs(out_tex_dir, exist_ok=True)
    if skin_rgb is None:
        skin_rgb = PALETTE["SKIN"]
    target_skin = _srgb_norm(skin_rgb)

    # 1. Load 1024x1024 base texture and upscale top 3 rows (0..768 -> 0..1536) via 2x2 repeat
    base_1k = load_blender_image_rgba_topdown(base_tex_path)
    canvas_2k = np.zeros((2048, 2048, 4), dtype=np.float32)
    canvas_2k[:1536, :, :] = np.repeat(np.repeat(base_1k[:768, :, :], 2, axis=0), 2, axis=1)
    # Initialize bottom row to exact skin RGB so no stray black/transparent pixels exist anywhere
    canvas_2k[1536:2048, :, :3] = target_skin[None, None, :]
    canvas_2k[1536:2048, :, 3] = 1.0

    # 2. Apply Round 2 cell overrides cleanly at 2048x2048 (preserving 100% of clothing/armor/hair colors)
    for (cx, cy), params in cell_overrides.items():
        if cy >= 3:
            continue
        if isinstance(params, tuple) and len(params) == 3 and isinstance(params[0], int):
            _repaint_cell_2k(canvas_2k, cx, cy, params)
        else:
            _repaint_cell_2k(canvas_2k, cx, cy, *params)

    # 3. Extract 4 expression tiles (0=Neutral, 1=Happy, 2=Surprised, 3=Angry) from 1024x1024 2x2 sheet
    sheet = load_blender_image_rgba_topdown(face_sheet_path)
    sh, sw = sheet.shape[:2]
    assert sw == 1024 and sh == 1024, f"Expected 1024x1024 face sheet, got {sw}x{sh}: {face_sheet_path}"

    fit_cfg = tile_fit_cfg or {}
    fit_scale = float(fit_cfg.get("fit_scale", 1.0))
    pivot = tuple(fit_cfg.get("pivot", (0.5, 0.5)))
    shift_y = float(fit_cfg.get("shift_y", 0.0))
    border_inner = int(fit_cfg.get("border_inner_px", 10))
    border_outer = int(fit_cfg.get("border_outer_px", 28))

    quads = [(0, 0), (0, 1), (1, 0), (1, 1)]  # TL=0, TR=1, BL=2, BR=3
    tile_stats = []
    for idx, (qy, qx) in enumerate(quads):
        raw_tile = sheet[qy * 512:(qy + 1) * 512, qx * 512:(qx + 1) * 512, :3]
        fitted = _resample_tile_bilinear(raw_tile, fit_scale=fit_scale, pivot=pivot, shift_y=shift_y)
        clean_tile, sampled_bg = _harmonize_and_feather_tile(
            fitted,
            target_skin,
            border_inner_px=border_inner,
            border_outer_px=border_outer,
        )
        # Verify exact skin border uniformity along outer 4px perimeter
        perim_err = float(np.max(np.abs(clean_tile[:4, :, :] - target_skin[None, None, :]))) * 255.0
        tile_stats.append({"tile": idx, "sampled_bg_rgb": sampled_bg, "border_max_err_255": round(perim_err, 3)})

        col0 = idx * 512
        canvas_2k[1536:2048, col0:col0 + 512, :3] = clean_tile
        canvas_2k[1536:2048, col0:col0 + 512, 3] = 1.0

    # 4. Pack into Blender image & save PNG
    img_name = f"tex_{char_id}"
    if img_name in bpy.data.images:
        bpy.data.images.remove(bpy.data.images[img_name])

    img = bpy.data.images.new(img_name, width=2048, height=2048, alpha=True)
    img.colorspace_settings.name = "sRGB"
    blender_pixels = np.flipud(canvas_2k).astype(np.float32).ravel()
    img.pixels.foreach_set(blender_pixels)

    png_path = os.path.join(out_tex_dir, f"{img_name}.png")
    img.filepath_raw = png_path
    img.file_format = "PNG"
    img.save()
    img.pack()
    return img, png_path, tile_stats
