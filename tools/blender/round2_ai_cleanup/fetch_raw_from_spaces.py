"""Fetch authentic raw 3D .glb meshes from official HF Spaces (microsoft/TRELLIS.2 and tencent/Hunyuan3D-2.1).

Strictly adheres to licensing and gatekeeping rules:
- Connects ONLY to official Spaces (`microsoft/TRELLIS.2` on zero-a10g and `tencent/Hunyuan3D-2.1` on zero-a10g).
- Never uses unauthorized third-party mirrors or bypasses gated repos.
- Records real per-asset timings, failure/retry counts, exact error strings, triangle counts, and file sizes.
"""

from __future__ import annotations

import argparse
import json
import os
import shutil
import time
from typing import Any, Dict, List

import numpy as np
import trimesh
from gradio_client import Client, handle_file
from PIL import Image

PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
CONCEPT_DIR = os.path.join(PROJECT_ROOT, "assets", "concept_art", "round2_ai")
RAW_OUT_DIR = os.path.join(PROJECT_ROOT, "third_party_packs", "ai_generated_raw")
LOG_JSON_PATH = os.path.join(RAW_OUT_DIR, "spaces_generation_log.json")

ASSETS = [
    {"id": "03_slime", "category": "slime", "image": "03_concept_slime.png"},
    {"id": "04_humanoid", "category": "humanoid", "image": "04_concept_humanoid.png"},
    {"id": "01_building", "category": "building", "image": "01_concept_building.png"},
    {"id": "02_tree", "category": "tree", "image": "02_concept_tree.png"},
]


def _extract_path(val: Any) -> str:
    if isinstance(val, str):
        return val
    if isinstance(val, dict):
        return val.get("path") or val.get("url") or ""
    return str(val)


def _measure_glb(path: str) -> Dict[str, Any]:
    sc = trimesh.load(path)
    if isinstance(sc, trimesh.Scene):
        tris = sum(len(g.faces) for g in sc.geometry.values())
        verts = sum(len(g.vertices) for g in sc.geometry.values())
    else:
        tris = len(sc.faces)
        verts = len(sc.vertices)
    return {
        "file_bytes": os.path.getsize(path),
        "raw_tris": int(tris),
        "raw_verts": int(verts),
    }


def _make_local_rgba_cutout(src_path: str, dst_path: str) -> str:
    """Fallback white-background alpha mask (only used if Space /preprocess_image fails)."""
    im = Image.open(src_path).convert("RGBA")
    arr = np.array(im, dtype=np.uint8)
    # Pure white / near-white floodfill from border
    h, w, _ = arr.shape
    rgb = arr[..., :3].astype(np.int16)
    is_white = (rgb[..., 0] >= 244) & (rgb[..., 1] >= 244) & (rgb[..., 2] >= 244)
    visited = np.zeros((h, w), dtype=bool)
    stack = []
    for x in range(w):
        if is_white[0, x]:
            stack.append((0, x))
        if is_white[h - 1, x]:
            stack.append((h - 1, x))
    for y in range(h):
        if is_white[y, 0]:
            stack.append((y, 0))
        if is_white[y, w - 1]:
            stack.append((y, w - 1))
    while stack:
        cy, cx = stack.pop()
        if visited[cy, cx]:
            continue
        visited[cy, cx] = True
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ny, nx = cy + dy, cx + dx
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and is_white[ny, nx]:
                stack.append((ny, nx))
    arr[visited, 3] = 0
    out_im = Image.fromarray(arr, mode="RGBA")
    bbox = out_im.getbbox()
    if bbox:
        out_im = out_im.crop(bbox)
    size = max(out_im.width, out_im.height)
    pad = int(size * 0.08)
    sq = Image.new("RGBA", (size + 2 * pad, size + 2 * pad), (0, 0, 0, 0))
    sq.paste(out_im, (pad + (size - out_im.width) // 2, pad + (size - out_im.height) // 2), out_im)
    sq = sq.resize((1024, 1024), Image.Resampling.LANCZOS)
    sq.save(dst_path)
    return dst_path


def _save_log(records: List[Dict[str, Any]], meta: Dict[str, Any]) -> None:
    os.makedirs(RAW_OUT_DIR, exist_ok=True)
    with open(LOG_JSON_PATH, "w", encoding="utf-8") as f:
        json.dump({"meta": meta, "records": records}, f, ensure_ascii=False, indent=2)


def run_trellis2_all(assets: List[Dict[str, str]], records: List[Dict[str, Any]], meta: Dict[str, Any], seed: int = 42, max_retries: int = 2) -> None:
    print("[TRELLIS.2] Connecting to official Space microsoft/TRELLIS.2 ...")
    for item in assets:
        aid = item["id"]
        src_img = os.path.join(CONCEPT_DIR, item["image"])
        out_glb = os.path.join(RAW_OUT_DIR, f"trellis2_{aid}_raw.glb")
        if os.path.exists(out_glb) and os.path.getsize(out_glb) > 10000:
            print(f"[TRELLIS.2] Already present, skipping: {out_glb}")
            continue

        failures = 0
        errors: List[str] = []
        t_total0 = time.time()
        success = False

        for attempt in range(max_retries + 1):
            t_try0 = time.time()
            try:
                client = Client("microsoft/TRELLIS.2", verbose=False)
                client.predict(api_name="/start_session")

                t_prep0 = time.time()
                try:
                    prep_res = client.predict(input=handle_file(src_img), api_name="/preprocess_image")
                    prep_path = _extract_path(prep_res)
                    prep_mode = "space_bria_rmbg_2.0"
                except Exception as prep_err:
                    print(f"[TRELLIS.2] /preprocess_image warning ({prep_err}), using local border white-bg alpha mask")
                    local_cut = os.path.join(RAW_OUT_DIR, f"_prep_{aid}.png")
                    prep_path = _make_local_rgba_cutout(src_img, local_cut)
                    prep_mode = "local_border_white_alpha"
                prep_sec = round(time.time() - t_prep0, 2)

                t_gen0 = time.time()
                client.predict(
                    image=handle_file(prep_path),
                    seed=seed,
                    resolution="1024",
                    ss_guidance_strength=7.5,
                    ss_guidance_rescale=0.7,
                    ss_sampling_steps=12,
                    ss_rescale_t=5.0,
                    shape_slat_guidance_strength=7.5,
                    shape_slat_guidance_rescale=0.5,
                    shape_slat_sampling_steps=12,
                    shape_slat_rescale_t=3.0,
                    tex_slat_guidance_strength=1.0,
                    tex_slat_guidance_rescale=0.0,
                    tex_slat_sampling_steps=12,
                    tex_slat_rescale_t=3.0,
                    api_name="/image_to_3d",
                )
                infer_sec = round(time.time() - t_gen0, 2)

                t_ext0 = time.time()
                ext_glb, dl_glb = client.predict(
                    decimation_target=100000,
                    texture_size=1024,
                    api_name="/extract_glb",
                )
                extract_sec = round(time.time() - t_ext0, 2)

                dl_path = _extract_path(dl_glb) or _extract_path(ext_glb)
                shutil.copy2(dl_path, out_glb)
                stats = _measure_glb(out_glb)
                rec = {
                    "engine": "TRELLIS.2",
                    "model_id": "microsoft/TRELLIS.2-4B",
                    "space": "microsoft/TRELLIS.2 (zero-a10g)",
                    "asset_id": aid,
                    "category": item["category"],
                    "source_image": item["image"],
                    "output_glb": os.path.relpath(out_glb, PROJECT_ROOT).replace("\\", "/"),
                    "status": "ok",
                    "preprocess_mode": prep_mode,
                    "preprocess_sec": prep_sec,
                    "inference_sec": infer_sec,
                    "extract_glb_sec": extract_sec,
                    "gen_sec": round(time.time() - t_try0, 2),
                    "total_wall_sec_incl_retries": round(time.time() - t_total0, 2),
                    "failures": failures,
                    "errors": errors,
                    **stats,
                }
                records.append(rec)
                _save_log(records, meta)
                print(f"[TRELLIS.2] SUCCESS {aid}: {rec['gen_sec']}s, {stats['raw_tris']} tris, {stats['file_bytes']} bytes -> {out_glb}")
                success = True
                break
            except Exception as exc:
                failures += 1
                err_str = f"attempt {attempt + 1}: {type(exc).__name__}: {exc}"
                errors.append(err_str)
                print(f"[TRELLIS.2] FAIL {aid} ({err_str})")
                time.sleep(3)

        if not success:
            records.append({
                "engine": "TRELLIS.2",
                "model_id": "microsoft/TRELLIS.2-4B",
                "space": "microsoft/TRELLIS.2 (zero-a10g)",
                "asset_id": aid,
                "category": item["category"],
                "source_image": item["image"],
                "status": "failed",
                "gen_sec": round(time.time() - t_total0, 2),
                "failures": failures,
                "errors": errors,
            })
            _save_log(records, meta)


def run_hunyuan21_all(assets: List[Dict[str, str]], records: List[Dict[str, Any]], meta: Dict[str, Any], seed: int = 42, max_retries: int = 1) -> None:
    print("[Hunyuan3D-2.1] Connecting to official Space tencent/Hunyuan3D-2.1 ...")
    for item in assets:
        aid = item["id"]
        src_img = os.path.join(CONCEPT_DIR, item["image"])
        out_glb = os.path.join(RAW_OUT_DIR, f"hunyuan21_{aid}_raw.glb")
        if os.path.exists(out_glb) and os.path.getsize(out_glb) > 10000:
            print(f"[Hunyuan3D-2.1] Already present, skipping: {out_glb}")
            continue

        failures = 0
        errors: List[str] = []
        t_total0 = time.time()
        success = False

        for attempt in range(max_retries + 1):
            t_try0 = time.time()
            try:
                client = Client("tencent/Hunyuan3D-2.1", verbose=False)
                res = client.predict(
                    image=handle_file(src_img),
                    steps=30,
                    guidance_scale=5.0,
                    seed=seed,
                    octree_resolution=256,
                    check_box_rembg=True,
                    num_chunks=8000,
                    randomize_seed=False,
                    api_name="/generation_all",
                )
                # Returns (white_mesh_file, textured_glb_file, html, stats, seed)
                textured_path = _extract_path(res[1])
                if not textured_path or not os.path.exists(textured_path):
                    textured_path = _extract_path(res[0])
                shutil.copy2(textured_path, out_glb)
                stats = _measure_glb(out_glb)
                space_stats = res[3] if len(res) > 3 and isinstance(res[3], dict) else {}
                rec = {
                    "engine": "Hunyuan3D-2.1",
                    "model_id": "tencent/Hunyuan3D-2.1",
                    "space": "tencent/Hunyuan3D-2.1 (zero-a10g)",
                    "asset_id": aid,
                    "category": item["category"],
                    "source_image": item["image"],
                    "output_glb": os.path.relpath(out_glb, PROJECT_ROOT).replace("\\", "/"),
                    "status": "ok",
                    "gen_sec": round(time.time() - t_try0, 2),
                    "total_wall_sec_incl_retries": round(time.time() - t_total0, 2),
                    "space_internal_stats": space_stats,
                    "failures": failures,
                    "errors": errors,
                    **stats,
                }
                records.append(rec)
                _save_log(records, meta)
                print(f"[Hunyuan3D-2.1] SUCCESS {aid}: {rec['gen_sec']}s, {stats['raw_tris']} tris, {stats['file_bytes']} bytes -> {out_glb}")
                success = True
                break
            except Exception as exc:
                failures += 1
                err_str = f"attempt {attempt + 1}: {type(exc).__name__}: {exc}"
                errors.append(err_str)
                print(f"[Hunyuan3D-2.1] FAIL {aid} ({err_str})")
                time.sleep(3)

        if not success:
            records.append({
                "engine": "Hunyuan3D-2.1",
                "model_id": "tencent/Hunyuan3D-2.1",
                "space": "tencent/Hunyuan3D-2.1 (zero-a10g)",
                "asset_id": aid,
                "category": item["category"],
                "source_image": item["image"],
                "status": "failed",
                "gen_sec": round(time.time() - t_total0, 2),
                "failures": failures,
                "errors": errors,
            })
            _save_log(records, meta)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--engines", default="trellis2,hunyuan21", help="Comma-separated: trellis2,hunyuan21")
    parser.add_argument("--assets", default="", help="Optional comma-separated asset ids (e.g. 03_slime,04_humanoid)")
    args = parser.parse_args()

    os.makedirs(RAW_OUT_DIR, exist_ok=True)
    existing_records: List[Dict[str, Any]] = []
    if os.path.exists(LOG_JSON_PATH):
        try:
            with open(LOG_JSON_PATH, "r", encoding="utf-8") as f:
                existing_records = json.load(f).get("records", [])
        except Exception:
            existing_records = []

    selected_assets = ASSETS
    if args.assets:
        wanted = {a.strip() for a in args.assets.split(",") if a.strip()}
        selected_assets = [a for a in ASSETS if a["id"] in wanted]

    meta = {
        "updated_at": time.strftime("%Y-%m-%dT%H:%M:%S%z"),
        "dinov3_gated_repo": "facebook/dinov3-vitl16-pretrain-lvd1689m",
        "dinov3_unauth_http_status": 401,
    }
    engines = [e.strip().lower() for e in args.engines.split(",") if e.strip()]
    if "trellis2" in engines:
        run_trellis2_all(selected_assets, existing_records, meta)
    if "hunyuan21" in engines:
        run_hunyuan21_all(selected_assets, existing_records, meta)
    print("Finished fetching raw GLBs. Log:", LOG_JSON_PATH)


if __name__ == "__main__":
    main()
