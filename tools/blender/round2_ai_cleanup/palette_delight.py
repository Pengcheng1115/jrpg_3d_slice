"""KayKit 32-color palette extraction, AI texture de-lighting, and soft palette quantization (pure NumPy)."""

from __future__ import annotations

import json
import os
from typing import Dict, List, Tuple

import bpy
import numpy as np

# Verified fallback 32-color sRGB palette sampled directly from KayKit UV-mapped meshes
KAYKIT_PALETTE_32_HEX: List[str] = [
    "#E3E5E4", "#171A1C", "#EE7F35", "#2582C0",
    "#5DA63C", "#68233B", "#9BA8AD", "#464657",
    "#FECF4C", "#018858", "#72787A", "#A7CF58",
    "#AC6B4F", "#C2232D", "#232333", "#D8CFC3",
    "#2E7578", "#D9AC7F", "#645E5B", "#91503C",
    "#086152", "#6EB0D8", "#A71A57", "#FBAF3B",
    "#898F91", "#21579C", "#E75255", "#55B26D",
    "#238039", "#BF602E", "#516082", "#ECBD98",
]


def hex_to_srgb(hx: str) -> Tuple[float, float, float]:
    h = hx.lstrip("#")
    return (int(h[0:2], 16) / 255.0, int(h[2:4], 16) / 255.0, int(h[4:6], 16) / 255.0)


def extract_kaykit_palette_32(project_root: str, cache_json: str) -> np.ndarray:
    """Extract 32 representative sRGB colors from actual UV-referenced faces in KayKit GLBs."""
    if os.path.exists(cache_json):
        try:
            with open(cache_json, "r", encoding="utf-8") as f:
                data = json.load(f)
            hexes = data.get("palette_32_hex", [])
            if len(hexes) == 32:
                return np.array([hex_to_srgb(h) for h in hexes], dtype=np.float32)
        except Exception:
            pass

    candidate_dirs = [
        os.path.join(project_root, "godot_project", "assets", "pack_compare", "kaykit"),
        os.path.join(project_root, "godot_project", "assets", "kaykit_library"),
    ]
    sample_glbs: List[str] = []
    for d in candidate_dirs:
        if not os.path.isdir(d):
            continue
        for root, _, files in os.walk(d):
            for fn in sorted(files):
                if fn.lower().endswith(".glb"):
                    sample_glbs.append(os.path.join(root, fn))
    sample_glbs = sample_glbs[:24]

    sampled: List[np.ndarray] = []
    for glb_p in sample_glbs:
        try:
            bpy.ops.wm.read_factory_settings(use_empty=True)
            bpy.ops.import_scene.gltf(filepath=glb_p, disable_bone_shape=True)
            for o in bpy.context.scene.objects:
                if o.type != "MESH" or not o.data.uv_layers:
                    continue
                mesh = o.data
                uvs = mesh.uv_layers.active.data
                mat_imgs: Dict[int, Tuple[int, int, np.ndarray]] = {}
                for idx, m in enumerate(mesh.materials):
                    if m and m.node_tree:
                        for n in m.node_tree.nodes:
                            if n.type == "TEX_IMAGE" and n.image:
                                w, h = n.image.size[0], n.image.size[1]
                                if w > 0 and h > 0:
                                    arr = np.array(n.image.pixels[:], dtype=np.float32).reshape(h, w, 4)[..., :3]
                                    mat_imgs[idx] = (w, h, arr)
                                    break
                if not mat_imgs:
                    continue
                for poly in mesh.polygons:
                    mi = poly.material_index
                    if mi not in mat_imgs:
                        continue
                    w, h, arr = mat_imgs[mi]
                    us = [uvs[li].uv.x for li in poly.loop_indices]
                    vs = [uvs[li].uv.y for li in poly.loop_indices]
                    u = (sum(us) / len(us)) % 1.0
                    v = (sum(vs) / len(vs)) % 1.0
                    px = min(w - 1, max(0, int(u * w)))
                    py = min(h - 1, max(0, int(v * h)))
                    sampled.append(arr[py, px])
        except Exception:
            continue

    if len(sampled) < 64:
        pal = np.array([hex_to_srgb(h) for h in KAYKIT_PALETTE_32_HEX], dtype=np.float32)
        return pal

    pts = np.array(sampled, dtype=np.float32)
    q = np.unique((np.clip(pts, 0.0, 1.0) * 255).round().astype(np.uint8), axis=0).astype(np.float32) / 255.0
    if len(q) <= 32:
        pal = q
    else:
        idx0 = [int(np.argmax(np.sum(q, axis=1)))]
        while len(idx0) < 32:
            d2 = np.min(np.sum((q[:, None, :] - q[idx0][None, :, :]) ** 2, axis=2), axis=1)
            idx0.append(int(np.argmax(d2)))
        centers = q[idx0].copy()
        for _ in range(15):
            d2 = np.sum((pts[:, None, :] - centers[None, :, :]) ** 2, axis=2)
            assign = np.argmin(d2, axis=1)
            for k in range(32):
                mask = assign == k
                if np.any(mask):
                    centers[k] = pts[mask].mean(axis=0)
        pal = np.clip(centers, 0.0, 1.0)

    hex_out = [f"#{int(r * 255):02X}{int(g * 255):02X}{int(b * 255):02X}" for r, g, b in pal]
    os.makedirs(os.path.dirname(cache_json), exist_ok=True)
    with open(cache_json, "w", encoding="utf-8") as f:
        json.dump(
            {
                "source_glb_count": len(sample_glbs),
                "sampled_face_count": int(len(pts)),
                "palette_32_hex": hex_out,
            },
            f,
            ensure_ascii=False,
            indent=2,
        )
    bpy.ops.wm.read_factory_settings(use_empty=True)
    return pal


def dilate_gutter_numpy(rgba: np.ndarray, valid_mask: np.ndarray, passes: int = 10) -> np.ndarray:
    """Propagate edge UV island colors outward into invalid gutter pixels to prevent dark mip seams."""
    out = rgba.copy()
    valid = valid_mask.copy()
    h, w, _ = out.shape

    if not np.any(valid):
        out[..., :3] = 0.62
        out[..., 3] = 1.0
        return out

    # Fill initial far gutter with median valid color as fallback
    med_col = np.median(out[valid, :3], axis=0)
    out[~valid, :3] = med_col
    out[..., 3] = 1.0

    for _ in range(passes):
        if np.all(valid):
            break
        acc = np.zeros((h, w, 3), dtype=np.float32)
        cnt = np.zeros((h, w), dtype=np.float32)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                if dy == 0 and dx == 0:
                    continue
                ys_dst = slice(max(0, dy), h + min(0, dy))
                xs_dst = slice(max(0, dx), w + min(0, dx))
                ys_src = slice(max(0, -dy), h + min(0, -dy))
                xs_src = slice(max(0, -dx), w + min(0, -dx))
                v_shift = valid[ys_src, xs_src]
                acc[ys_dst, xs_dst][v_shift] += out[ys_src, xs_src, :3][v_shift]
                cnt[ys_dst, xs_dst][v_shift] += 1.0
        fill = (~valid) & (cnt > 0.0)
        if not np.any(fill):
            break
        out[fill, :3] = acc[fill] / cnt[fill, None]
        valid = valid | fill

    return out


def delight_and_quantize_srgb(
    rgba_srgb: np.ndarray,
    valid_mask: np.ndarray,
    palette_srgb: np.ndarray,
    palette_blend: float = 0.68,
    chroma_boost: float = 0.96,
) -> Tuple[np.ndarray, Dict[str, float]]:
    """De-light baked shadows/highlights and softly quantize colors to the 32-color KayKit palette."""
    out = rgba_srgb.copy()
    rgb = np.clip(out[..., :3], 0.0, 1.0)
    v_idx = valid_mask
    if not np.any(v_idx):
        v_idx = np.ones(rgb.shape[:2], dtype=bool)

    lum = 0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]
    v_lum = lum[v_idx]
    orig_std = float(np.std(v_lum))
    orig_p05 = float(np.percentile(v_lum, 5))
    med_l = float(np.clip(np.median(v_lum), 0.42, 0.72))

    # 1. Preserve true dark pupils/lines (<0.18), gently lift dark baked AO shadows (0.18..0.50) without darkening bright skin/cream
    lum_lift = np.where(
        lum < 0.18,
        0.14 + lum * 0.45,
        np.where(lum < 0.50, lum + (0.50 - lum) * 0.52, lum),
    )

    # 2. Gentle highlight cap preserving bright skin/plaster albedo while clamping harsh hotspots
    hi_anchor = max(0.58, med_l)
    lum_flat = np.where(lum_lift > hi_anchor, hi_anchor + (lum_lift - hi_anchor) * 0.85, lum_lift)
    lum_flat = np.clip(lum_flat, 0.18, 0.92)

    scale = lum_flat / np.maximum(lum, 1e-4)
    rgb_delit = np.clip(rgb * scale[..., None], 0.0, 1.0)

    # 3. Slight chroma restoration so lifted shadows remain vibrant rather than muddy gray
    lum_after = 0.299 * rgb_delit[..., 0] + 0.587 * rgb_delit[..., 1] + 0.114 * rgb_delit[..., 2]
    rgb_delit = np.clip(lum_after[..., None] + (rgb_delit - lum_after[..., None]) * chroma_boost, 0.0, 1.0)

    delit_v_lum = (0.299 * rgb_delit[..., 0] + 0.587 * rgb_delit[..., 1] + 0.114 * rgb_delit[..., 2])[v_idx]

    # 4. Hue/chroma-preserving soft 2-neighbor palette quantization (prevents warm peach/oak from snapping to gray/teal)
    def _to_ycbcr(arr_rgb: np.ndarray) -> np.ndarray:
        y = 0.299 * arr_rgb[..., 0] + 0.587 * arr_rgb[..., 1] + 0.114 * arr_rgb[..., 2]
        return np.stack([y, arr_rgb[..., 2] - y, arr_rgb[..., 0] - y], axis=-1)

    pal_ycc = _to_ycbcr(palette_srgb)
    ycc_weights = np.array([0.45, 3.2, 3.2], dtype=np.float32)
    flat = rgb_delit.reshape(-1, 3)
    flat_ycc = _to_ycbcr(flat)
    quant_flat = np.empty_like(flat)
    chunk = 65536
    for start in range(0, flat.shape[0], chunk):
        end = min(start + chunk, flat.shape[0])
        blk_ycc = flat_ycc[start:end]
        diff = blk_ycc[:, None, :] - pal_ycc[None, :, :]
        dist = np.sum((diff * diff) * ycc_weights[None, None, :], axis=2)
        top2 = np.argpartition(dist, 2, axis=1)[:, :2]
        d0 = dist[np.arange(len(blk_ycc)), top2[:, 0]]
        d1 = dist[np.arange(len(blk_ycc)), top2[:, 1]]
        # Ensure idx0 is nearest
        swap = d1 < d0
        i0 = np.where(swap, top2[:, 1], top2[:, 0])
        i1 = np.where(swap, top2[:, 0], top2[:, 1])
        dn0 = np.minimum(d0, d1)
        dn1 = np.maximum(d0, d1)
        # Soft interpolation toward 2nd-closest swatch only when genuinely near boundary
        w1 = np.where(dn1 < dn0 * 2.2 + 1e-6, 0.25 * (dn0 / np.maximum(dn1, 1e-6)), 0.0)
        quant_flat[start:end] = palette_srgb[i0] * (1.0 - w1[:, None]) + palette_srgb[i1] * w1[:, None]

    quant_rgb = quant_flat.reshape(rgb.shape)
    blended = np.clip(rgb_delit * (1.0 - palette_blend) + quant_rgb * palette_blend, 0.0, 1.0)
    out[..., :3] = blended
    out[..., 3] = 1.0

    # 5. Clean gutter dilation for seam-free mipmaps
    out = dilate_gutter_numpy(out, valid_mask, passes=10)

    metrics = {
        "orig_lum_p05": round(orig_p05, 4),
        "orig_lum_std": round(orig_std, 4),
        "delit_lum_p05": round(float(np.percentile(delit_v_lum, 5)), 4),
        "delit_lum_std": round(float(np.std(delit_v_lum)), 4),
    }
    return out, metrics
