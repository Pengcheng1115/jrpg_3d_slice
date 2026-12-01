#!/usr/bin/env python3
"""Remaster all 16 R25/R26 character sprite sheets for Round 28 HD-2D lighting.

Detects outer-ring #241610 / dark strokes up to 3px (plus connected <=6px
dark-brown outline bridges such as lina (1,1) between hood and staff) per frame
cell, replaces them with uniform warm color-matched sel-out across all 24 frames,
gently lifts dark legs/trousers/interiors on dark sprites (incl. aren & morris)
without creating bright halos, and verifies per-column border spread < 6.0.
"""

from __future__ import annotations

import glob
import sys
from pathlib import Path
import numpy as np
from PIL import Image


PROJECT_ROOT = Path(__file__).resolve().parents[2]
SRC_DIRS = [
    PROJECT_ROOT / "godot_project" / "assets" / "round25_hd2d_xc2" / "sprites" / "chars",
    PROJECT_ROOT / "godot_project" / "assets" / "round26_hd2d_full" / "sprites" / "chars",
]
OUT_DIR = PROJECT_ROOT / "godot_project" / "assets" / "round28_expanded_city" / "sprites" / "chars"

WARM_ACCENT = np.array([78.0, 62.0, 52.0], dtype=np.float32)
FALLBACK_WARM = np.array([105.0, 88.0, 76.0], dtype=np.float32)


def compute_luma(rgb: np.ndarray) -> np.ndarray:
    return 0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]


def detect_grid(filename: str, w: int, h: int) -> tuple[int, int]:
    if filename == "pigeon_sheet.png" or (w == 192 and h == 96):
        return 4, 2
    if w % 6 == 0 and h % 4 == 0:
        return 6, 4
    return 1, 1


def dilate8(mask: np.ndarray) -> np.ndarray:
    p = np.pad(mask, 1, mode="constant", constant_values=False)
    return (
        p[:-2, :-2]
        | p[:-2, 1:-1]
        | p[:-2, 2:]
        | p[1:-1, :-2]
        | p[1:-1, 2:]
        | p[2:, :-2]
        | p[2:, 1:-1]
        | p[2:, 2:]
    )


def box_sum(mask: np.ndarray, radius: int) -> np.ndarray:
    p = np.pad(mask.astype(np.float32), radius, mode="constant", constant_values=0.0)
    pad2 = np.pad(p, ((1, 0), (1, 0)), mode="constant", constant_values=0.0)
    cs = pad2.cumsum(axis=0).cumsum(axis=1)
    k = 2 * radius + 1
    return cs[k:, k:] - cs[:-k, k:] - cs[k:, :-k] + cs[:-k, :-k]


def neighbor_mean_rgb(
    rgb: np.ndarray, valid_mask: np.ndarray, mask_targets: np.ndarray, fallback_rgb: np.ndarray
) -> np.ndarray:
    """For each target pixel, compute mean RGB of nearby valid interior pixels."""
    h, w, _ = rgb.shape
    out = np.zeros_like(rgb)
    ys, xs = np.nonzero(mask_targets)
    if ys.size == 0:
        return out

    valid_f = valid_mask.astype(np.float32)
    weighted = rgb * valid_f[..., None]

    pad_w = np.pad(weighted, ((1, 0), (1, 0), (0, 0)), mode="constant")
    pad_c = np.pad(valid_f, ((1, 0), (1, 0)), mode="constant")
    int_rgb = pad_w.cumsum(axis=0).cumsum(axis=1)
    int_cnt = pad_c.cumsum(axis=0).cumsum(axis=1)

    for idx in range(ys.size):
        y = int(ys[idx])
        x = int(xs[idx])
        found = False
        for radius in (1, 2, 3, 5, 8):
            y0 = max(0, y - radius)
            y1 = min(h, y + radius + 1)
            x0 = max(0, x - radius)
            x1 = min(w, x + radius + 1)
            cnt = int_cnt[y1, x1] - int_cnt[y0, x1] - int_cnt[y1, x0] + int_cnt[y0, x0]
            if cnt >= 0.5:
                s = int_rgb[y1, x1] - int_rgb[y0, x1] - int_rgb[y1, x0] + int_rgb[y0, x0]
                out[y, x] = s / cnt
                found = True
                break
        if not found:
            out[y, x] = fallback_rgb
    return out


def enforce_luma_bounds(
    rgb: np.ndarray, mask: np.ndarray, min_luma: float, max_luma: float | None = None
) -> np.ndarray:
    """Keep sel-out pixels within readable warm bounds (no black edges, no chalky whites)."""
    if not np.any(mask):
        return rgb
    out = rgb.copy()
    sub = out[mask]
    lum = compute_luma(sub)
    low = lum < min_luma
    if np.any(low):
        warm_dir = np.array([1.06, 0.96, 0.88], dtype=np.float32)
        warm_dir_lum = float(0.299 * warm_dir[0] + 0.587 * warm_dir[1] + 0.114 * warm_dir[2])
        deficit = min_luma - lum[low]
        step = (deficit / warm_dir_lum)[:, None] * warm_dir[None, :]
        sub[low] = np.clip(sub[low] + step, 0.0, 255.0)
    if max_luma is not None:
        lum2 = compute_luma(sub)
        hi = lum2 > max_luma
        if np.any(hi):
            excess = lum2[hi] - max_luma
            target = max_luma + 0.25 * excess
            scale = (target / np.maximum(lum2[hi], 1.0))[:, None]
            sub[hi] = np.clip(sub[hi] * scale, 0.0, 255.0)
    out[mask] = sub
    return out


def process_cell(cell_rgba: np.ndarray, sprite_name: str, apply_dark_toe_lift: bool) -> np.ndarray:
    alpha = cell_rgba[..., 3]
    opaque = alpha > 127
    if not np.any(opaque):
        return cell_rgba

    h, w = opaque.shape
    rgb = cell_rgba[..., :3].astype(np.float32)
    luma = compute_luma(rgb)

    # Ring 1: 4-connected outer silhouette within cell.
    pad = np.pad(opaque, 1, mode="constant", constant_values=False)
    has_all4 = pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:]
    ring1 = opaque & (~has_all4)

    # Rings 2 & 3 traced inward from ring1, catching thick 2-3px outlines (luma < 72).
    ring2 = opaque & (~ring1) & dilate8(ring1)
    stroke_r2 = ring2 & (luma < 72.0)

    ring3 = opaque & (~ring1) & (~ring2) & dilate8(stroke_r2)
    stroke_r3 = ring3 & (luma < 72.0)

    # Connected thick dark-brown #241610 stroke blobs (e.g. lina (1,1)/(0,2) staff-hood gap)
    # without eating crisp 1px interior line-art or dark clothing interiors.
    is_dark_stroke = opaque & (luma < 34.0) & (rgb[..., 0] >= rgb[..., 2])
    bright_7 = box_sum(opaque & (luma >= 85.0), 3) >= 10.0
    crevice_core = is_dark_stroke & (box_sum(is_dark_stroke, 1) >= 5.0) & bright_7
    crevice_blob = crevice_core | (
        opaque & (luma < 58.0) & dilate8(crevice_core) & (box_sum(opaque & (luma >= 85.0), 2) >= 3.0)
    )
    bridge = ring1 | (ring2 & is_dark_stroke) | (ring3 & is_dark_stroke) | crevice_blob
    for _ in range(8):
        bridge = bridge | (crevice_core & dilate8(bridge))
    stroke_bridge = bridge & (~ring1) & (~stroke_r2) & (~stroke_r3)

    all_stroke = ring1 | stroke_r2 | stroke_r3 | stroke_bridge
    interior = opaque & (~all_stroke)

    # Lift crushed dark interior pixels on dark-toned sprites (incl. aren & morris legs/trousers/boots).
    if apply_dark_toe_lift and np.any(interior):
        y_grid = np.broadcast_to(np.arange(h)[:, None], opaque.shape)
        if sprite_name in ("aren_sheet.png", "morris_sheet.png"):
            lower_boost = np.where(y_grid >= int(h * 0.44), 1.45, 1.05)
            toe_w = (np.clip((108.0 - luma) / 108.0, 0.0, 1.0) ** 1.25) * lower_boost
            lift = toe_w[..., None] * (0.15 * (255.0 - rgb) * 0.45 + np.array([14.0, 12.0, 10.5], dtype=np.float32))
        else:
            toe_w = np.clip((108.0 - luma) / 108.0, 0.0, 1.0) ** 1.35
            lift = toe_w[..., None] * (0.12 * (255.0 - rgb) * 0.45 + np.array([12.0, 11.0, 10.0], dtype=np.float32))
        rgb = np.where(interior[..., None], np.clip(rgb + lift, 0.0, 255.0), rgb)

    cell_fallback = rgb[interior].mean(axis=0) if np.any(interior) else FALLBACK_WARM
    sample_mask = interior if np.any(interior) else (opaque & (~ring1))

    # Helper to soften inner dark stroke rings without creating a bright halo around dark boots/trousers.
    def soften_inner_ring(mask_r: np.ndarray, inner_w: float, warm_w: float, floor_l: float) -> None:
        nonlocal rgb
        if not np.any(mask_r):
            return
        nb = neighbor_mean_rgb(rgb, sample_mask, mask_r, cell_fallback)
        nb_l = compute_luma(nb)
        # Keep inner ring proportional to neighbor darkness so dark boots never get a light-gray halo.
        sel = np.clip(inner_w * nb + warm_w * WARM_ACCENT[None, None, :], 0.0, 255.0)
        sel = enforce_luma_bounds(sel, mask_r, floor_l)
        cap_to_interior = np.minimum(compute_luma(sel), np.maximum(nb_l * 0.92, 54.0))
        cur_l = compute_luma(sel)
        over = (cur_l > cap_to_interior) & (cur_l > 1.0)
        sel = np.where(over[..., None], sel * (cap_to_interior / np.maximum(cur_l, 1.0))[..., None], sel)
        # Only lift pixels that were darker than target (preserve existing bright interior details).
        rgb = np.where(mask_r[..., None], np.maximum(rgb, sel), rgb)

    soften_inner_ring(stroke_bridge, 0.86, 0.08, 56.0)
    soften_inner_ring(stroke_r3, 0.84, 0.10, 56.0)
    soften_inner_ring(stroke_r2, 0.74, 0.12, 54.0)

    # Uniform outer 1px warm color-matched sel-out (soft cap ~100 keeps white-cloth frames uniform with basket/boots).
    if np.any(ring1):
        in1 = neighbor_mean_rgb(rgb, sample_mask, ring1, cell_fallback)
        sel1 = np.clip(0.54 * in1 + 0.18 * WARM_ACCENT[None, None, :], 0.0, 255.0)
        sel1 = enforce_luma_bounds(sel1, ring1, 52.0, max_luma=96.0)
        rgb = np.where(ring1[..., None], sel1, rgb)

    out = cell_rgba.copy()
    out[..., :3] = np.clip(np.rint(rgb), 0, 255).astype(np.uint8)
    out[..., 3] = alpha
    return out


def analyze_sheet(rgba: np.ndarray, cols: int, rows: int) -> dict:
    h, w, _ = rgba.shape
    cw, ch = w // cols, h // rows
    opaque = rgba[..., 3] > 127
    pad = np.pad(opaque, 1, mode="constant", constant_values=False)
    has_all4 = pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:]
    border_all = opaque & (~has_all4)

    cell_border = np.zeros_like(opaque)
    col_b1_means: list[float] = []
    col_r2_means: list[float] = []

    rgb = rgba[..., :3].astype(np.float32)
    luma = compute_luma(rgb)

    for c in range(cols):
        b1_vals = []
        r2_vals = []
        for r in range(rows):
            sub_a = opaque[r * ch : (r + 1) * ch, c * cw : (c + 1) * cw]
            sub_l = luma[r * ch : (r + 1) * ch, c * cw : (c + 1) * cw]
            spad = np.pad(sub_a, 1, mode="constant", constant_values=False)
            shas4 = spad[:-2, 1:-1] & spad[2:, 1:-1] & spad[1:-1, :-2] & spad[1:-1, 2:]
            sb1 = sub_a & (~shas4)
            sr2 = sub_a & (~sb1) & dilate8(sb1)
            cell_border[r * ch : (r + 1) * ch, c * cw : (c + 1) * cw] = sb1
            if np.any(sb1):
                b1_vals.append(float(sub_l[sb1].mean()))
            if np.any(sr2):
                r2_vals.append(float(sub_l[sr2].mean()))
        col_b1_means.append(round(float(np.mean(b1_vals)), 1) if b1_vals else 0.0)
        col_r2_means.append(round(float(np.mean(r2_vals)), 1) if r2_vals else 0.0)

    b_luma = luma[cell_border]
    inner_mask = opaque & (~cell_border)
    i_luma = luma[inner_mask]
    col_spread = round(max(col_b1_means) - min(col_b1_means), 2) if col_b1_means else 0.0
    return {
        "border_px": int(cell_border.sum()),
        "dark_border_lt42": int((b_luma < 42.0).sum()) if b_luma.size else 0,
        "border_mean_luma": float(b_luma.mean()) if b_luma.size else 0.0,
        "border_min_luma": float(b_luma.min()) if b_luma.size else 0.0,
        "inner_mean_luma": float(i_luma.mean()) if i_luma.size else 0.0,
        "sheet_border_lt42": int((luma[border_all] < 42.0).sum()) if np.any(border_all) else 0,
        "col_b1_means": col_b1_means,
        "col_r2_means": col_r2_means,
        "col_spread": col_spread,
    }


def main() -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    src_files: list[Path] = []
    for sdir in SRC_DIRS:
        src_files.extend(sorted(Path(p) for p in glob.glob(str(sdir / "*.png"))))

    if len(src_files) != 16:
        print(f"[WARN] Expected 16 sprite sheets, found {len(src_files)}", file=sys.stderr)

    failures = 0
    print(f"Remastering {len(src_files)} sprite sheets (uniform multi-ring sel-out) -> {OUT_DIR}")
    for src in src_files:
        im = Image.open(src).convert("RGBA")
        orig = np.array(im, dtype=np.uint8)
        h, w, _ = orig.shape
        cols, rows = detect_grid(src.name, w, h)
        cw, ch = w // cols, h // rows

        before = analyze_sheet(orig, cols, rows)
        apply_toe = float(before["inner_mean_luma"]) < 75.0 or src.name in ("aren_sheet.png", "morris_sheet.png")

        remastered = orig.copy()
        for r in range(rows):
            for c in range(cols):
                y0, y1 = r * ch, (r + 1) * ch
                x0, x1 = c * cw, (c + 1) * cw
                remastered[y0:y1, x0:x1] = process_cell(orig[y0:y1, x0:x1], src.name, apply_toe)

        out_path = OUT_DIR / src.name
        Image.fromarray(remastered, mode="RGBA").save(out_path, optimize=False)

        reloaded = np.array(Image.open(out_path).convert("RGBA"), dtype=np.uint8)
        after = analyze_sheet(reloaded, cols, rows)

        dim_ok = reloaded.shape == orig.shape
        alpha_ok = bool(np.array_equal(reloaded[..., 3], orig[..., 3]))
        border_ok = after["dark_border_lt42"] == 0 and after["sheet_border_lt42"] == 0
        spread_ok = after["col_spread"] < 6.0
        if not (dim_ok and alpha_ok and border_ok and spread_ok):
            failures += 1

        toe_tag = "TOE+LIFT" if apply_toe else "STD     "
        print(
            f"  {src.name:20s} [{toe_tag}] b1_luma={before['border_mean_luma']:4.1f}->{after['border_mean_luma']:4.1f} "
            f"(min={after['border_min_luma']:4.1f}, lt42={after['dark_border_lt42']}, spread={after['col_spread']:4.2f}) "
            f"col_b1={after['col_b1_means']} col_r2={after['col_r2_means']} inner={before['inner_mean_luma']:4.1f}->{after['inner_mean_luma']:4.1f}"
        )

    if failures > 0:
        print(f"[ERROR] {failures} sprite sheet(s) failed verification!", file=sys.stderr)
        return 1
    print(f"[OK] All {len(src_files)} sprite sheets passed (0 dark borders <42, all col_spread < 6.0, 100% alpha match).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
