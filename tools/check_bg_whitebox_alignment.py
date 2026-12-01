"""Overlay whitebox lineart & occluder edges onto candidate pre-rendered backgrounds.

Used to verify pixel-accurate perspective lock between 3D Godot whitebox passes
and AI-generated 1920x1080 painted backgrounds (Nano Banana vs SDXL ControlNet).
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image


def compute_mask_edges(rgb: np.ndarray) -> np.ndarray:
    """Return boolean edge map where adjacent pixels differ in occluder ID color."""
    diff_h = np.any(np.abs(rgb[:, 1:].astype(np.int16) - rgb[:, :-1].astype(np.int16)) > 12, axis=2)
    diff_v = np.any(np.abs(rgb[1:, :].astype(np.int16) - rgb[:-1, :].astype(np.int16)) > 12, axis=2)
    edges = np.zeros(rgb.shape[:2], dtype=bool)
    edges[:, 1:] |= diff_h
    edges[:, :-1] |= diff_h
    edges[1:, :] |= diff_v
    edges[:-1, :] |= diff_v
    return edges


def check_one(
    bg_path: Path,
    lineart_path: Path,
    occluder_path: Path,
    out_overlay_path: Path,
) -> dict:
    """Create overlay PNG and compute quantitative structural edge alignment stats."""
    bg_img = Image.open(bg_path).convert("RGB")
    raw_size = bg_img.size
    if bg_img.size != (1920, 1080):
        bg_img = bg_img.resize((1920, 1080), Image.Resampling.LANCZOS)

    line_img = Image.open(lineart_path).convert("L").resize((1920, 1080), Image.Resampling.NEAREST)
    occ_img = Image.open(occluder_path).convert("RGB").resize((1920, 1080), Image.Resampling.NEAREST)

    bg = np.asarray(bg_img, dtype=np.float32)
    line = np.asarray(line_img, dtype=np.uint8)
    occ = np.asarray(occ_img, dtype=np.uint8)

    line_mask = line < 180
    occ_edges = compute_mask_edges(occ)

    # Measure background image luminance gradients around whitebox edges.
    luma = 0.299 * bg[:, :, 0] + 0.587 * bg[:, :, 1] + 0.114 * bg[:, :, 2]
    gx = np.abs(np.diff(luma, axis=1, prepend=luma[:, :1]))
    gy = np.abs(np.diff(luma, axis=0, prepend=luma[:1, :]))
    grad = np.hypot(gx, gy)

    # Dilate gradient map slightly (3px radius) to see whether an edge sits right near whitebox edge.
    dilated_grad = grad.copy()
    for dy in (-3, -2, -1, 0, 1, 2, 3):
        for dx in (-3, -2, -1, 0, 1, 2, 3):
            if dx == 0 and dy == 0:
                continue
            shifted = np.roll(np.roll(grad, dy, axis=0), dx, axis=1)
            dilated_grad = np.maximum(dilated_grad, shifted)

    bg_has_edge = dilated_grad > 14.0
    occ_count = int(occ_edges.sum())
    occ_recall_3px = float(bg_has_edge[occ_edges].mean()) if occ_count > 0 else 0.0
    line_count = int(line_mask.sum())
    line_recall_3px = float(bg_has_edge[line_mask].mean()) if line_count > 0 else 0.0

    # Render semi-transparent overlay: darken BG slightly, tint lineart cyan, occluder borders magenta.
    overlay = bg * 0.85
    overlay[line_mask] = np.array([0.0, 235.0, 255.0], dtype=np.float32)
    overlay[occ_edges] = np.array([255.0, 40.0, 220.0], dtype=np.float32)
    out_overlay_path.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(np.clip(overlay, 0, 255).astype(np.uint8), mode="RGB").save(out_overlay_path)

    return {
        "bg_path": str(bg_path).replace("\\", "/"),
        "raw_width": raw_size[0],
        "raw_height": raw_size[1],
        "overlay_path": str(out_overlay_path).replace("\\", "/"),
        "line_edge_pixels": line_count,
        "occluder_edge_pixels": occ_count,
        "line_edge_recall_within_3px": round(line_recall_3px, 4),
        "occluder_edge_recall_within_3px": round(occ_recall_3px, 4),
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--cam", required=True, help="cam_01, cam_02, cam_03, or all")
    parser.add_argument("--bg", help="Candidate background image path (when --cam != all)")
    parser.add_argument("--bg-dir", help="Directory containing <cam>_bg.png (when --cam all)")
    parser.add_argument(
        "--passes-dir",
        default="C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round4_part1/whitebox_passes",
    )
    parser.add_argument("--out-suffix", default="alignment_overlay")
    args = parser.parse_args()

    passes_dir = Path(args.passes_dir)
    cams = ["cam_01", "cam_02", "cam_03"] if args.cam == "all" else [args.cam]
    results = []
    for cam in cams:
        bg_path = Path(args.bg) if args.bg else Path(args.bg_dir) / f"{cam}_bg.png"
        out_overlay = passes_dir / f"{cam}_{args.out_suffix}.png"
        res = check_one(
            bg_path=bg_path,
            lineart_path=passes_dir / f"{cam}_lineart.png",
            occluder_path=passes_dir / f"{cam}_occluder.png",
            out_overlay_path=out_overlay,
        )
        results.append(res)
    print(json.dumps(results if len(results) > 1 else results[0], indent=2))


if __name__ == "__main__":
    main()
