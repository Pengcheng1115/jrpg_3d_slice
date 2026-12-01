#!/usr/bin/env python3
"""Round 5 Part 2: Build 128x128 circular turn-order portraits and verify alignment
against turn_slot_{active,ally,enemy}.png, plus import/Theme verification helpers.
"""

from __future__ import annotations

import json
from collections import deque
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw

PROJECT_ROOT = Path("C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice")
GODOT_DIR = PROJECT_ROOT / "godot_project"
PORTRAITS_SRC_DIR = GODOT_DIR / "assets" / "portraits"
MONSTER_REFS_DIR = PROJECT_ROOT / "assets" / "concept_art" / "round4_part2" / "3d_refs"
KIT_DIR = GODOT_DIR / "assets" / "ui_round5" / "kit"
OUT_PORTRAITS_DIR = GODOT_DIR / "assets" / "ui_round5" / "portraits_turn"
SCRATCH_DIR = PROJECT_ROOT / "scratch" / "round5_ui"


def make_warm_parchment_backdrop(size: int) -> Image.Image:
    """Soft warm-ivory radial parchment backdrop matching existing 2D character portraits."""
    yy, xx = np.indices((size, size), dtype=np.float32)
    c = (size - 1) * 0.5
    dist = np.sqrt((xx - c) ** 2 + (yy - c) ** 2) / (size * 0.5)
    t = np.clip(dist, 0.0, 1.0) ** 1.45
    # Center: warm cream (#F5EBD6), Rim: gentle toasted parchment (#E3CFA9)
    center_rgb = np.array([245.0, 235.0, 214.0], dtype=np.float32)
    rim_rgb = np.array([227.0, 207.0, 169.0], dtype=np.float32)
    rgb = center_rgb[None, None, :] * (1.0 - t[:, :, None]) + rim_rgb[None, None, :] * t[:, :, None]
    rgba = np.zeros((size, size, 4), dtype=np.uint8)
    rgba[:, :, :3] = np.clip(np.rint(rgb), 0, 255).astype(np.uint8)
    rgba[:, :, 3] = 255
    return Image.fromarray(rgba, mode="RGBA")


def apply_circular_cutout(img: Image.Image, out_size: int = 128, radius_px: float = 63.0) -> Image.Image:
    """Resize to out_size x out_size and mask cleanly to a circle with 4x supersampled AA."""
    sq = img.convert("RGBA").resize((out_size, out_size), Image.Resampling.LANCZOS)
    ss = out_size * 4
    yy, xx = np.indices((ss, ss), dtype=np.float32)
    c = (ss - 1) * 0.5
    r_ss = radius_px * 4.0
    dist = np.sqrt((xx - c) ** 2 + (yy - c) ** 2)
    # 2px supersampled AA ramp (0.5px in final 128x128)
    mask_hi = np.clip((r_ss + 1.0 - dist) / 2.0, 0.0, 1.0)
    mask_lo = (
        Image.fromarray(np.clip(np.rint(mask_hi * 255.0), 0, 255).astype(np.uint8), mode="L")
        .resize((out_size, out_size), Image.Resampling.BOX)
    )
    arr = np.asarray(sq, dtype=np.uint8).copy()
    m_arr = np.asarray(mask_lo, dtype=np.uint8)
    # Combine existing alpha (always 255 inside backdrop) with circular alpha
    arr[:, :, 3] = ((arr[:, :, 3].astype(np.uint16) * m_arr.astype(np.uint16)) // 255).astype(np.uint8)
    return Image.fromarray(arr, mode="RGBA")


def prepare_human_portrait(
    src_path: Path,
    pad_left: int,
    pad_top: int,
    pad_right: int,
    pad_bottom: int,
) -> Image.Image:
    """Pad existing 512x512 portrait cleanly using its own warm cream edge so hair/helmets fit inside circle."""
    im = Image.open(src_path).convert("RGB")
    arr = np.asarray(im, dtype=np.uint8)
    # Median of top 4 rows as clean warm-ivory fill color
    top_strip = arr[:4, :, :].reshape(-1, 3)
    bg_rgb = np.median(top_strip, axis=0).astype(np.uint8)

    w, h = im.size
    cw = w + pad_left + pad_right
    ch = h + pad_top + pad_bottom
    # Make square canvas
    side = max(cw, ch)
    canvas = np.empty((side, side, 3), dtype=np.uint8)
    canvas[:, :] = bg_rgb

    ox = pad_left + (side - cw) // 2
    oy = pad_top + (side - ch) // 2
    canvas[oy : oy + h, ox : ox + w] = arr

    # Replicate bottom row downward for bottom padding so shoulders never end abruptly
    if oy + h < side:
        bottom_row = arr[-1:, :, :]
        canvas[oy + h :, ox : ox + w] = np.repeat(bottom_row, side - (oy + h), axis=0)
    # Replicate left/right edges below shoulder level if needed
    if ox > 0:
        canvas[oy : oy + h, :ox] = np.repeat(arr[:, :1, :], ox, axis=1)
        if oy + h < side:
            canvas[oy + h :, :ox] = arr[-1, 0]
    if ox + w < side:
        rem = side - (ox + w)
        canvas[oy : oy + h, ox + w :] = np.repeat(arr[:, -1:, :], rem, axis=1)
        if oy + h < side:
            canvas[oy + h :, ox + w :] = arr[-1, -1]

    pil_sq = Image.fromarray(canvas, mode="RGB")
    return apply_circular_cutout(pil_sq, out_size=128, radius_px=63.0)


def flood_fill_white_bg_to_rgba(crop_rgb: Image.Image) -> Image.Image:
    """Remove exterior pure-white studio background via border flood-fill while protecting interior bone/highlights."""
    arr = np.asarray(crop_rgb.convert("RGB"), dtype=np.float32)
    h, w, _ = arr.shape
    # Pad 1px pure white around crop so flood-fill reaches all edges of the subject
    p = np.pad(arr, ((1, 1), (1, 1), (0, 0)), mode="constant", constant_values=255.0)
    ph, pw, _ = p.shape

    min_c = p.min(axis=2)
    max_c = p.max(axis=2)
    sat = max_c - min_c
    # Pure studio white/very light grey exterior candidate
    cand = (min_c > 236.0) & (sat < 16.0)

    ext_bg = np.zeros((ph, pw), dtype=bool)
    q: deque[tuple[int, int]] = deque([(0, 0)])
    ext_bg[0, 0] = True
    while q:
        y, x = q.popleft()
        for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
            if 0 <= ny < ph and 0 <= nx < pw and cand[ny, nx] and not ext_bg[ny, nx]:
                ext_bg[ny, nx] = True
                q.append((ny, nx))

    # Strip 1px padding
    bg_mask = ext_bg[1:-1, 1:-1]

    # Narrow 2px transition band around bg_mask for smooth anti-aliased edge
    pad_bg = np.pad(bg_mask, 1, mode="constant", constant_values=True)
    dil1 = (
        pad_bg[0:-2, 0:-2] | pad_bg[0:-2, 1:-1] | pad_bg[0:-2, 2:]
        | pad_bg[1:-1, 0:-2] | pad_bg[1:-1, 1:-1] | pad_bg[1:-1, 2:]
        | pad_bg[2:, 0:-2] | pad_bg[2:, 1:-1] | pad_bg[2:, 2:]
    )
    pad_d1 = np.pad(dil1, 1, mode="constant", constant_values=True)
    dil2 = (
        pad_d1[0:-2, 0:-2] | pad_d1[0:-2, 1:-1] | pad_d1[0:-2, 2:]
        | pad_d1[1:-1, 0:-2] | pad_d1[1:-1, 1:-1] | pad_d1[1:-1, 2:]
        | pad_d1[2:, 0:-2] | pad_d1[2:, 1:-1] | pad_d1[2:, 2:]
    )
    aa_band = dil2 & (~bg_mask)

    luma = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]
    sat_orig = arr.max(axis=2) - arr.min(axis=2)

    alpha = np.ones((h, w), dtype=np.float32)
    alpha[bg_mask] = 0.0
    # Unmix near-white anti-aliased edge pixels in aa_band
    aa_white = aa_band & (luma > 180.0) & (sat_orig < 24.0)
    alpha[aa_white] = np.clip((248.0 - luma[aa_white]) / (248.0 - 170.0), 0.0, 1.0)

    out_rgb = arr.copy()
    semi = aa_white & (alpha > 0.05) & (alpha < 0.99)
    if np.any(semi):
        a_s = alpha[semi][:, None]
        # C_obs = a * C_fg + (1 - a) * 255 -> C_fg = (C_obs - (1-a)*255) / a
        out_rgb[semi] = np.clip((arr[semi] - (1.0 - a_s) * 255.0) / np.maximum(a_s, 0.15), 0.0, 255.0)

    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    rgba[:, :, :3] = np.clip(np.rint(out_rgb), 0, 255).astype(np.uint8)
    rgba[:, :, 3] = np.clip(np.rint(alpha * 255.0), 0, 255).astype(np.uint8)
    return Image.fromarray(rgba, mode="RGBA")


def prepare_monster_portrait(
    src_path: Path,
    crop_box: tuple[int, int, int, int],
    *,
    trim_bottom_shadow_y: int | None = None,
    ss_size: int = 512,
) -> Image.Image:
    """Crop monster head/body from 1024x1024 white-bg reference, key out exterior white,
    composite over warm-ivory circular backdrop, and cut cleanly to 128x128 RGBA."""
    im = Image.open(src_path).convert("RGB")
    w, h = im.size
    x0, y0, x1, y1 = crop_box
    cw = x1 - x0
    ch = y1 - y0
    assert cw == ch, f"Monster crop must be square, got {cw}x{ch}"

    # Pad source with pure white in case crop extends beyond [0, w/h]
    cropped = Image.new("RGB", (cw, ch), (255, 255, 255))
    sx0 = max(0, x0)
    sy0 = max(0, y0)
    sx1 = min(w, x1)
    sy1 = min(h, y1)
    sub = im.crop((sx0, sy0, sx1, sy1))
    cropped.paste(sub, (sx0 - x0, sy0 - y0))

    if trim_bottom_shadow_y is not None:
        # Softly erase faint grey floor contact shadow below slime base
        rel_y = trim_bottom_shadow_y - y0
        if 0 <= rel_y < ch:
            arr_c = np.asarray(cropped, dtype=np.uint8).copy()
            arr_c[rel_y:, :, :] = 255
            cropped = Image.fromarray(arr_c, mode="RGB")

    fg_rgba = flood_fill_white_bg_to_rgba(cropped).resize((ss_size, ss_size), Image.Resampling.LANCZOS)
    backdrop = make_warm_parchment_backdrop(ss_size)
    backdrop.alpha_composite(fg_rgba, (0, 0))
    return apply_circular_cutout(backdrop, out_size=128, radius_px=63.0)


def build_all_portraits() -> list[dict[str, Any]]:
    OUT_PORTRAITS_DIR.mkdir(parents=True, exist_ok=True)
    SCRATCH_DIR.mkdir(parents=True, exist_ok=True)

    specs: list[tuple[str, Image.Image, str]] = [
        (
            "aren",
            prepare_human_portrait(PORTRAITS_SRC_DIR / "aren_0.png", 26, 36, 26, 16),
            "assets/portraits/aren_0.png",
        ),
        (
            "baron",
            prepare_human_portrait(PORTRAITS_SRC_DIR / "baron_0.png", 28, 46, 28, 12),
            "assets/portraits/baron_0.png",
        ),
        (
            "lina",
            prepare_human_portrait(PORTRAITS_SRC_DIR / "lina_0.png", 14, 18, 14, 10),
            "assets/portraits/lina_0.png",
        ),
        (
            "morris",
            prepare_human_portrait(PORTRAITS_SRC_DIR / "morris_0.png", 18, 28, 18, 10),
            "assets/portraits/morris_0.png",
        ),
        (
            "mia",
            prepare_human_portrait(PORTRAITS_SRC_DIR / "mia_0.png", 16, 16, 16, 16),
            "assets/portraits/mia_0.png",
        ),
        (
            "slime",
            prepare_monster_portrait(
                MONSTER_REFS_DIR / "slime_front_ortho.png",
                (4, -18, 1020, 998),
                trim_bottom_shadow_y=933,
            ),
            "assets/concept_art/round4_part2/3d_refs/slime_front_ortho.png",
        ),
        (
            "skeleton_warrior",
            prepare_monster_portrait(
                MONSTER_REFS_DIR / "skeleton_warrior_front.png",
                (272, 40, 752, 520),
            ),
            "assets/concept_art/round4_part2/3d_refs/skeleton_warrior_front.png",
        ),
        (
            "skeleton_mage",
            prepare_monster_portrait(
                MONSTER_REFS_DIR / "skeleton_mage_front.png",
                (242, 34, 782, 574),
            ),
            "assets/concept_art/round4_part2/3d_refs/skeleton_mage_front.png",
        ),
        (
            "wolf",
            prepare_monster_portrait(
                MONSTER_REFS_DIR / "wolf_front.png",
                (64, 134, 544, 614),
            ),
            "assets/concept_art/round4_part2/3d_refs/wolf_front.png",
        ),
    ]

    results: list[dict[str, Any]] = []
    for pid, pimg, src_rel in specs:
        out_path = OUT_PORTRAITS_DIR / f"{pid}.png"
        pimg.save(out_path, format="PNG")
        arr = np.asarray(pimg)
        results.append(
            {
                "id": pid,
                "path": str(out_path),
                "source": src_rel,
                "size": list(pimg.size),
                "corner_alpha": int(arr[0, 0, 3]),
                "center_alpha": int(arr[64, 64, 3]),
            }
        )
    return results


def build_verification_sheet() -> Path:
    """Render verification sheet overlaying all 9 circular portraits into turn_slot_{active,ally,enemy}.png."""
    manifest = json.loads((KIT_DIR / "kit_manifest.json").read_text(encoding="utf-8"))
    slot_active = Image.open(KIT_DIR / "turn_slot_active.png").convert("RGBA")
    slot_ally = Image.open(KIT_DIR / "turn_slot_ally.png").convert("RGBA")
    slot_enemy = Image.open(KIT_DIR / "turn_slot_enemy.png").convert("RGBA")

    ids = [
        ("aren", "active"),
        ("baron", "ally"),
        ("lina", "ally"),
        ("morris", "ally"),
        ("mia", "ally"),
        ("slime", "enemy"),
        ("skeleton_warrior", "enemy"),
        ("skeleton_mage", "enemy"),
        ("wolf", "enemy"),
    ]

    # Top row: 9 raw 128x128 portraits over dark checkerboard
    # Bottom row: 9 portraits overlaid behind their corresponding turn_slot frame
    cell_w, cell_h = 220, 240
    W = cell_w * len(ids) + 40
    H = 440
    sheet = Image.new("RGBA", (W, H), (32, 26, 22, 255))

    # Draw subtle checkerboard on top row
    for i, (pid, role) in enumerate(ids):
        pimg = Image.open(OUT_PORTRAITS_DIR / f"{pid}.png").convert("RGBA")
        ox = 20 + i * cell_w + (cell_w - 128) // 2
        oy = 28
        # checkerboard behind raw portrait
        cb = Image.new("RGBA", (144, 144), (200, 200, 204, 255))
        cbd = ImageDraw.Draw(cb)
        for y in range(0, 144, 12):
            for x in range(0, 144, 12):
                if ((x // 12) + (y // 12)) % 2 == 1:
                    cbd.rectangle((x, y, x + 11, y + 11), fill=(172, 174, 180, 255))
        sheet.alpha_composite(cb, (ox - 8, oy - 8))
        sheet.alpha_composite(pimg, (ox, oy))

        # Bottom row: overlay behind slot frame centered on inner_hole
        if role == "active":
            slot = slot_active
            hole = manifest["assets"]["turn_slot_active"]["inner_hole"]
        elif role == "ally":
            slot = slot_ally
            hole = manifest["assets"]["turn_slot_ally"]["inner_hole"]
        else:
            slot = slot_enemy
            hole = manifest["assets"]["turn_slot_enemy"]["inner_hole"]

        comp = Image.new("RGBA", slot.size, (0, 0, 0, 0))
        px = int(round(float(hole["center_x"]) - 64.0))
        py = int(round(float(hole["center_y"]) - 64.0))
        comp.alpha_composite(pimg, (px, py))
        comp.alpha_composite(slot, (0, 0))

        bx = 20 + i * cell_w + (cell_w - comp.width) // 2
        by = 195 + (226 - comp.height) // 2
        sheet.alpha_composite(comp, (bx, by))

    out_verify = SCRATCH_DIR / "portraits_turn_verify.png"
    sheet.convert("RGB").save(out_verify, format="PNG")
    return out_verify


if __name__ == "__main__":
    res = build_all_portraits()
    vpath = build_verification_sheet()
    print(json.dumps({"portraits": res, "verify_sheet": str(vpath)}, ensure_ascii=False, indent=2))
