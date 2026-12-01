#!/usr/bin/env python3
"""Lightweight GLB 2.0 BaseColor Albedo De-lighting Tool (Round 20 Stage 2.5 Route B).

Parses a binary glTF 2.0 (.glb), locates all PBR baseColorTexture images, gently lifts
over-dark baked AO/shadow bands [0.16..0.54] while preserving dark timber/outline
contrast and crisp highlights, restores warm chroma, and repacks a valid GLB 2.0
preserving all meshes, UVs, materials, extensions, and non-albedo textures verbatim.
"""

from __future__ import annotations

import argparse
import base64
import io
import json
import struct
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image


GLB_MAGIC = 0x46546C67
CHUNK_JSON = 0x4E4F534A
CHUNK_BIN = 0x004E4942


def _smoothstep(edge0: float, edge1: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - edge0) / max(1e-6, edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def delight_srgb_array(
    rgb_u8: np.ndarray,
    *,
    lift: float = 0.52,
    min_floor: float = 0.22,
    warm_boost: float = 1.06,
    shadow_lo: float = 0.16,
    shadow_hi: float = 0.54,
) -> tuple[np.ndarray, dict[str, float]]:
    """Gently lift baked dark shadows [0.16..0.54] without washing highlights or dark timber outlines."""
    rgb = np.asarray(rgb_u8, dtype=np.float32) / 255.0
    rgb = np.clip(rgb, 0.0, 1.0)

    lum = 0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]
    orig_p05 = float(np.percentile(lum, 5))
    orig_p25 = float(np.percentile(lum, 25))
    orig_p50 = float(np.percentile(lum, 50))
    orig_p95 = float(np.percentile(lum, 95))

    # 1. Preserve relative contrast in true dark ink/wood crevices (< shadow_lo)
    dark_base = min(0.10, min_floor * 0.45)
    dark_curve = dark_base + lum * ((min_floor - dark_base) / max(1e-4, shadow_lo))

    # 2. Lift baked shadow band [shadow_lo..shadow_hi] while tapering gently near shadow_lo
    #    so dark walnut timber beams [0.16..0.24] keep rich beam contrast instead of jumping to oak/terracotta.
    taper = _smoothstep(shadow_lo, shadow_lo + 0.14, lum)
    shadow_target = lum + (shadow_hi - lum) * float(lift) * (0.22 + 0.78 * taper)
    # Linear continuation from min_floor at shadow_lo ensures monotonic C1 smoothness
    cont_floor = min_floor + (lum - shadow_lo) * 0.85
    shadow_curve = np.where(lum < shadow_hi, np.maximum(cont_floor, shadow_target), lum)

    lum_lift = np.where(lum < shadow_lo, dark_curve, shadow_curve)

    # 3. Preserve highlights cleanly (soft knee only near 0.90+ so bright plaster stays crisp, never clipped white)
    hi_anchor = 0.88
    lum_out = np.where(lum_lift > hi_anchor, hi_anchor + (lum_lift - hi_anchor) * 0.55, lum_lift)
    lum_out = np.clip(lum_out, dark_base, 0.95)

    # 4. Rescale RGB preserving exact hue without pushing brown wood toward red-orange
    scale = lum_out / np.maximum(lum, 1e-4)
    zero_mask = lum < 0.015
    rgb_scaled = np.where(zero_mask[..., None], lum_out[..., None], rgb * scale[..., None])
    rgb_scaled = np.clip(rgb_scaled, 0.0, 1.0)

    # 5. Gentle chroma & warm vibrancy boost weighted away from already high-saturation wood/red
    lum_after = 0.299 * rgb_scaled[..., 0] + 0.587 * rgb_scaled[..., 1] + 0.114 * rgb_scaled[..., 2]
    max_c = np.max(rgb_scaled, axis=-1)
    min_c = np.min(rgb_scaled, axis=-1)
    sat = (max_c - min_c) / np.maximum(max_c, 1e-4)
    # Apply full warm_boost on muted/greyed shadows, taper gently on already vivid oranges/browns
    sat_taper = 1.0 - 0.65 * _smoothstep(0.35, 0.75, sat)
    chroma_w = 1.0 + (float(warm_boost) - 1.0) * sat_taper
    rgb_chroma = lum_after[..., None] + (rgb_scaled - lum_after[..., None]) * chroma_w[..., None]

    # Subtle warm sunlight lift ONLY on desaturated grey shadows (never tinting saturated beams/roof)
    lift_amt = np.clip((lum_out - lum) / max(1e-4, shadow_hi), 0.0, 1.0)
    warm_delta = max(0.0, float(warm_boost) - 1.0) * (1.0 - _smoothstep(0.25, 0.55, sat))
    if np.any(warm_delta > 0.0):
        r_gain = 1.0 + 0.25 * warm_delta * lift_amt
        b_gain = 1.0 - 0.30 * warm_delta * lift_amt
        rgb_warm = np.stack(
            [
                rgb_chroma[..., 0] * r_gain,
                rgb_chroma[..., 1],
                rgb_chroma[..., 2] * b_gain,
            ],
            axis=-1,
        )
    else:
        rgb_warm = rgb_chroma

    rgb_final = np.clip(rgb_warm, 0.0, 1.0)
    out_u8 = np.clip(np.rint(rgb_final * 255.0), 0, 255).astype(np.uint8)

    lum_final = 0.299 * rgb_final[..., 0] + 0.587 * rgb_final[..., 1] + 0.114 * rgb_final[..., 2]
    stats = {
        "orig_lum_p05": round(orig_p05, 4),
        "orig_lum_p25": round(orig_p25, 4),
        "orig_lum_p50": round(orig_p50, 4),
        "orig_lum_p95": round(orig_p95, 4),
        "delit_lum_p05": round(float(np.percentile(lum_final, 5)), 4),
        "delit_lum_p25": round(float(np.percentile(lum_final, 25)), 4),
        "delit_lum_p50": round(float(np.percentile(lum_final, 50)), 4),
        "delit_lum_p95": round(float(np.percentile(lum_final, 95)), 4),
    }
    return out_u8, stats


def _collect_base_color_image_indices(doc: dict[str, Any]) -> list[int]:
    """Collect unique image indices referenced as PBR baseColorTexture (or legacy diffuseTexture)."""
    textures = doc.get("textures", [])
    img_indices: list[int] = []
    seen: set[int] = set()

    for mat in doc.get("materials", []):
        if not isinstance(mat, dict):
            continue
        tex_refs: list[dict[str, Any]] = []
        pbr = mat.get("pbrMetallicRoughness")
        if isinstance(pbr, dict) and isinstance(pbr.get("baseColorTexture"), dict):
            tex_refs.append(pbr["baseColorTexture"])
        ext = mat.get("extensions", {})
        spec_gloss = ext.get("KHR_materials_pbrSpecularGlossiness") if isinstance(ext, dict) else None
        if isinstance(spec_gloss, dict) and isinstance(spec_gloss.get("diffuseTexture"), dict):
            tex_refs.append(spec_gloss["diffuseTexture"])

        for tref in tex_refs:
            ti = tref.get("index")
            if isinstance(ti, int) and 0 <= ti < len(textures):
                src_i = textures[ti].get("source")
                if isinstance(src_i, int) and src_i not in seen:
                    seen.add(src_i)
                    img_indices.append(src_i)
    return img_indices


def _decode_image_bytes(raw_bytes: bytes) -> tuple[np.ndarray, np.ndarray | None]:
    """Decode PNG/JPEG bytes to uint8 RGB array and optional alpha channel."""
    with Image.open(io.BytesIO(raw_bytes)) as im:
        has_alpha = im.mode in ("RGBA", "LA", "PA") or (im.mode == "P" and "transparency" in im.info)
        if has_alpha:
            rgba = np.asarray(im.convert("RGBA"), dtype=np.uint8)
            return rgba[..., :3], rgba[..., 3]
        rgb = np.asarray(im.convert("RGB"), dtype=np.uint8)
        return rgb, None


def _encode_image_bytes(rgb_u8: np.ndarray, alpha_u8: np.ndarray | None, fmt: str) -> tuple[bytes, str]:
    """Encode RGB(A) array to PNG or JPEG bytes and return (bytes, mimeType)."""
    if alpha_u8 is not None:
        arr = np.concatenate([rgb_u8, alpha_u8[..., None]], axis=-1)
        pil_im = Image.fromarray(arr, mode="RGBA")
        if fmt == "jpeg":
            pil_im = pil_im.convert("RGB")
    else:
        pil_im = Image.fromarray(rgb_u8, mode="RGB")

    buf = io.BytesIO()
    if fmt == "jpeg":
        pil_im.save(buf, format="JPEG", quality=96, subsampling=0)
        return buf.getvalue(), "image/jpeg"
    pil_im.save(buf, format="PNG", optimize=False)
    return buf.getvalue(), "image/png"


def delight_glb_file(
    input_glb: Path,
    output_glb: Path,
    *,
    lift: float = 0.52,
    min_floor: float = 0.22,
    warm_boost: float = 1.06,
    out_format: str = "png",
) -> dict[str, Any]:
    """Read a GLB 2.0, de-light its baseColorTexture images, and write a new GLB 2.0."""
    raw = input_glb.read_bytes()
    if len(raw) < 20:
        raise ValueError(f"File too small to be a GLB: {input_glb}")

    magic, version, total_len = struct.unpack("<III", raw[:12])
    if magic != GLB_MAGIC or version != 2:
        raise ValueError(f"Invalid GLB 2.0 header in {input_glb}: magic={hex(magic)} version={version}")
    if total_len != len(raw):
        raise ValueError(f"GLB length mismatch in {input_glb}: header={total_len} actual={len(raw)}")

    off = 12
    json_chunk: bytes | None = None
    bin_chunk: bytes = b""
    extra_chunks: list[tuple[int, bytes]] = []

    while off < len(raw):
        if off + 8 > len(raw):
            raise ValueError(f"Truncated chunk header at {off} in {input_glb}")
        c_len, c_type = struct.unpack("<II", raw[off : off + 8])
        c_data = raw[off + 8 : off + 8 + c_len]
        if len(c_data) != c_len:
            raise ValueError(f"Truncated chunk payload at {off} in {input_glb}")
        if c_type == CHUNK_JSON and json_chunk is None:
            json_chunk = c_data
        elif c_type == CHUNK_BIN and not bin_chunk:
            bin_chunk = c_data
        else:
            extra_chunks.append((c_type, c_data))
        off += 8 + c_len

    if json_chunk is None:
        raise ValueError(f"Missing JSON chunk in {input_glb}")

    doc: dict[str, Any] = json.loads(json_chunk.decode("utf-8").rstrip(" \x00"))
    images = doc.get("images", [])
    bvs = doc.get("bufferViews", [])
    target_img_indices = _collect_base_color_image_indices(doc)
    if not target_img_indices and images:
        target_img_indices = [0]

    bv_replacements: dict[int, bytes] = {}
    image_reports: list[dict[str, Any]] = []

    for img_idx in target_img_indices:
        img_obj = images[img_idx]
        old_mime = str(img_obj.get("mimeType", "image/png"))
        fmt_use = out_format
        if fmt_use == "auto":
            fmt_use = "jpeg" if "jpeg" in old_mime or "jpg" in old_mime else "png"

        if "bufferView" in img_obj:
            bv_idx = int(img_obj["bufferView"])
            bv = bvs[bv_idx]
            bv_off = int(bv.get("byteOffset", 0))
            bv_len = int(bv["byteLength"])
            orig_bytes = bin_chunk[bv_off : bv_off + bv_len]
            rgb_u8, alpha_u8 = _decode_image_bytes(orig_bytes)
            delit_u8, stats = delight_srgb_array(
                rgb_u8,
                lift=lift,
                min_floor=min_floor,
                warm_boost=warm_boost,
            )
            new_bytes, new_mime = _encode_image_bytes(delit_u8, alpha_u8, fmt_use)
            bv_replacements[bv_idx] = new_bytes
            img_obj["mimeType"] = new_mime
            image_reports.append(
                {
                    "image_index": img_idx,
                    "name": img_obj.get("name", f"image_{img_idx}"),
                    "size": [int(rgb_u8.shape[1]), int(rgb_u8.shape[0])],
                    "old_bytes": len(orig_bytes),
                    "new_bytes": len(new_bytes),
                    "mimeType": new_mime,
                    **stats,
                }
            )
        elif "uri" in img_obj and str(img_obj["uri"]).startswith("data:"):
            uri = str(img_obj["uri"])
            _, b64_part = uri.split(",", 1)
            orig_bytes = base64.b64decode(b64_part)
            rgb_u8, alpha_u8 = _decode_image_bytes(orig_bytes)
            delit_u8, stats = delight_srgb_array(
                rgb_u8,
                lift=lift,
                min_floor=min_floor,
                warm_boost=warm_boost,
            )
            new_bytes, new_mime = _encode_image_bytes(delit_u8, alpha_u8, fmt_use)
            img_obj["uri"] = f"data:{new_mime};base64," + base64.b64encode(new_bytes).decode("ascii")
            img_obj["mimeType"] = new_mime
            image_reports.append(
                {
                    "image_index": img_idx,
                    "name": img_obj.get("name", f"image_{img_idx}"),
                    "size": [int(rgb_u8.shape[1]), int(rgb_u8.shape[0])],
                    "old_bytes": len(orig_bytes),
                    "new_bytes": len(new_bytes),
                    "mimeType": new_mime,
                    **stats,
                }
            )
        else:
            raise ValueError(f"Unsupported external image URI at images[{img_idx}] in {input_glb}")

    # Rebuild BIN chunk safely keeping every non-replaced bufferView byte-for-byte intact
    if bvs:
        new_bin = bytearray()
        # Preserve original bufferView order in binary buffer to maintain clean layout
        indexed_bvs = sorted(range(len(bvs)), key=lambda i: int(bvs[i].get("byteOffset", 0)))
        for bv_idx in indexed_bvs:
            bv = bvs[bv_idx]
            pad = (-len(new_bin)) % 4
            if pad:
                new_bin.extend(b"\x00" * pad)
            if bv_idx in bv_replacements:
                payload = bv_replacements[bv_idx]
            else:
                old_off = int(bv.get("byteOffset", 0))
                old_len = int(bv["byteLength"])
                payload = bin_chunk[old_off : old_off + old_len]
            bv["byteOffset"] = len(new_bin)
            bv["byteLength"] = len(payload)
            new_bin.extend(payload)

        bin_pad = (-len(new_bin)) % 4
        if bin_pad:
            new_bin.extend(b"\x00" * bin_pad)
        out_bin = bytes(new_bin)
    else:
        out_bin = bin_chunk

    if doc.get("buffers"):
        doc["buffers"][0]["byteLength"] = len(out_bin)

    out_json = json.dumps(doc, separators=(",", ":"), ensure_ascii=True).encode("utf-8")
    json_pad = (-len(out_json)) % 4
    if json_pad:
        out_json += b" " * json_pad

    chunks_bytes = bytearray()
    chunks_bytes.extend(struct.pack("<II", len(out_json), CHUNK_JSON))
    chunks_bytes.extend(out_json)
    if out_bin or bin_chunk:
        chunks_bytes.extend(struct.pack("<II", len(out_bin), CHUNK_BIN))
        chunks_bytes.extend(out_bin)
    for c_type, c_data in extra_chunks:
        c_pad = (-len(c_data)) % 4
        padded = c_data + (b"\x00" * c_pad if c_pad else b"")
        chunks_bytes.extend(struct.pack("<II", len(padded), c_type))
        chunks_bytes.extend(padded)

    out_total_len = 12 + len(chunks_bytes)
    output_glb.parent.mkdir(parents=True, exist_ok=True)
    with output_glb.open("wb") as f:
        f.write(struct.pack("<III", GLB_MAGIC, 2, out_total_len))
        f.write(chunks_bytes)

    return {
        "input": str(input_glb),
        "output": str(output_glb),
        "lift": lift,
        "min_floor": min_floor,
        "warm_boost": warm_boost,
        "processed_images": image_reports,
        "out_glb_bytes": out_total_len,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="De-light baseColorTexture inside a GLB 2.0 without modifying geometry/UVs/materials.")
    parser.add_argument("--input", required=True, type=str, help="Input .glb path")
    parser.add_argument("--output", required=True, type=str, help="Output .glb path")
    parser.add_argument("--lift", type=float, default=0.52, help="Shadow lift strength in [0.16..0.54] band (default: 0.52)")
    parser.add_argument("--min-floor", type=float, default=0.22, help="Target luminance floor for lifted shadows (default: 0.22)")
    parser.add_argument("--warm-boost", type=float, default=1.06, help="Chroma restoration & warm lift factor (default: 1.06)")
    parser.add_argument("--format", choices=["png", "jpeg", "auto"], default="png", help="Re-encoded image format (default: png)")
    args = parser.parse_args()

    res = delight_glb_file(
        Path(args.input).resolve(),
        Path(args.output).resolve(),
        lift=float(args.lift),
        min_floor=float(args.min_floor),
        warm_boost=float(args.warm_boost),
        out_format=str(args.format),
    )
    for rep in res["processed_images"]:
        print(
            f"[DELIGHT-GLB] img[{rep['image_index']}] {rep['name']} ({rep['size'][0]}x{rep['size'][1]}) "
            f"lum p05/p25/p50/p95: [{rep['orig_lum_p05']:.3f}, {rep['orig_lum_p25']:.3f}, {rep['orig_lum_p50']:.3f}, {rep['orig_lum_p95']:.3f}] "
            f"-> [{rep['delit_lum_p05']:.3f}, {rep['delit_lum_p25']:.3f}, {rep['delit_lum_p50']:.3f}, {rep['delit_lum_p95']:.3f}]"
        )
    print(f"[DELIGHT-GLB] Wrote {res['output']} ({res['out_glb_bytes']} bytes)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
