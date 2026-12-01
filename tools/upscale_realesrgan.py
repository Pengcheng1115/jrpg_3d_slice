#!/usr/bin/env python3
"""AI Background Super-Resolution Pipeline using Real-ESRGAN Vulkan GPU + AREA Downsampling.

Pipeline:
  1. Run local RTX 3060 Vulkan inference via `realesrgan-ncnn-vulkan.exe` (4x scale: 1376x768 -> 5504x3072).
  2. High-precision AREA (box) downsampling from 5504x3072 -> 2560x1440 (2K QHD) PNG so fine
     hand-painted lines stay razor-sharp without Lanczos/bilinear blur or halo ringing.
  3. Report timing, edge-sharpness gains vs Lanczos, and color-fidelity preservation.
"""

from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
import tempfile
import time
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw

PROJECT_ROOT = Path("C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice")
DEFAULT_REALESRGAN_DIR = PROJECT_ROOT / "tools" / "realesrgan"
DEFAULT_EXE = DEFAULT_REALESRGAN_DIR / "realesrgan-ncnn-vulkan.exe"
DEFAULT_MODELS_DIR = DEFAULT_REALESRGAN_DIR / "models"
VALID_MODELS = ("realesrgan-x4plus-anime", "realesrgan-x4plus", "realesr-animevideov3")


def detect_discrete_vulkan_gpu_id() -> int:
    """Return Vulkan GPU index of the first discrete GPU (e.g. RTX 3060), defaulting to 0."""
    try:
        proc = subprocess.run(
            ["vulkaninfo", "--summary"],
            capture_output=True,
            text=True,
            timeout=10,
            check=False,
        )
        text = (proc.stdout or "") + "\n" + (proc.stderr or "")
        cur_gpu = None
        blocks: list[tuple[int, str, str]] = []
        cur_type = ""
        cur_name = ""
        for line in text.splitlines():
            m = re.match(r"^\s*GPU(\d+)\s*:", line)
            if m:
                if cur_gpu is not None:
                    blocks.append((cur_gpu, cur_type, cur_name))
                cur_gpu = int(m.group(1))
                cur_type = ""
                cur_name = ""
            elif cur_gpu is not None:
                if "deviceType" in line:
                    cur_type = line.split("=", 1)[-1].strip()
                elif "deviceName" in line:
                    cur_name = line.split("=", 1)[-1].strip()
        if cur_gpu is not None:
            blocks.append((cur_gpu, cur_type, cur_name))

        for gid, dtype, dname in blocks:
            if "DISCRETE_GPU" in dtype or "NVIDIA" in dname.upper() or "RTX" in dname.upper():
                return gid
    except Exception:
        pass
    return 0


def compute_sharpness_metrics(img: Image.Image) -> dict[str, float]:
    """Compute gradient sharpness and Laplacian variance on luminance channel."""
    arr = np.asarray(img.convert("RGB"), dtype=np.float32)
    luma = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]
    gx = np.abs(luma[:-1, 1:] - luma[:-1, :-1])
    gy = np.abs(luma[1:, :-1] - luma[:-1, :-1])
    grad = np.hypot(gx, gy)
    lap = (
        luma[1:-1, :-2]
        + luma[1:-1, 2:]
        + luma[:-2, 1:-1]
        + luma[2:, 1:-1]
        - 4.0 * luma[1:-1, 1:-1]
    )
    return {
        "mean_grad": round(float(grad.mean()), 4),
        "p95_grad": round(float(np.percentile(grad, 95)), 4),
        "laplacian_var": round(float(np.var(lap)), 3),
    }


def compute_color_drift(src_img: Image.Image, out_img: Image.Image) -> float:
    """Measure mean sRGB absolute drift after downsampling out_img back to src size."""
    src_rgb = np.asarray(src_img.convert("RGB"), dtype=np.float32)
    out_back = np.asarray(
        out_img.convert("RGB").resize(src_img.size, Image.Resampling.BOX),
        dtype=np.float32,
    )
    return round(float(np.abs(src_rgb - out_back).mean()), 4)


def upscale_one(
    src_path: Path,
    dst_path: Path,
    *,
    model: str = "realesrgan-x4plus-anime",
    target_width: int = 2560,
    target_height: int = 1440,
    gpu_id: int | None = None,
    tile_size: int = 0,
    tta: bool = False,
    exe_path: Path = DEFAULT_EXE,
    models_dir: Path = DEFAULT_MODELS_DIR,
    keep_4x_path: Path | None = None,
) -> dict[str, Any]:
    """Upscale one image 4x with Real-ESRGAN Vulkan GPU, then AREA-downsample to target size."""
    if not src_path.exists():
        raise FileNotFoundError(f"Input image not found: {src_path}")
    if not exe_path.exists():
        raise FileNotFoundError(f"Real-ESRGAN executable not found: {exe_path}")
    if model not in VALID_MODELS:
        raise ValueError(f"Unsupported model '{model}'. Valid: {VALID_MODELS}")

    if gpu_id is None:
        gpu_id = detect_discrete_vulkan_gpu_id()

    src_img = Image.open(src_path).convert("RGB")
    src_w, src_h = src_img.size

    dst_path.parent.mkdir(parents=True, exist_ok=True)
    if keep_4x_path is not None:
        keep_4x_path.parent.mkdir(parents=True, exist_ok=True)

    t_total_start = time.perf_counter()
    with tempfile.TemporaryDirectory(prefix="realesrgan_") as tmp_dir_str:
        tmp_dir = Path(tmp_dir_str)
        # Convert input to lossless PNG first if jpg so ncnn gets clean RGB without path quirks
        tmp_in = tmp_dir / "input.png"
        src_img.save(tmp_in, format="PNG")
        tmp_4x = keep_4x_path if keep_4x_path is not None else (tmp_dir / "out_4x.png")

        cmd = [
            str(exe_path),
            "-i",
            str(tmp_in),
            "-o",
            str(tmp_4x),
            "-s",
            "4",
            "-m",
            str(models_dir),
            "-n",
            model,
            "-g",
            str(gpu_id),
            "-t",
            str(tile_size),
            "-f",
            "png",
        ]
        if tta:
            cmd.append("-x")

        t_esr_start = time.perf_counter()
        proc = subprocess.run(cmd, capture_output=True, text=True, check=False)
        esr_time = time.perf_counter() - t_esr_start
        if proc.returncode != 0 or not tmp_4x.exists():
            raise RuntimeError(
                f"realesrgan-ncnn-vulkan failed (rc={proc.returncode}):\n"
                f"STDOUT: {proc.stdout}\nSTDERR: {proc.stderr}"
            )

        t_down_start = time.perf_counter()
        up4x_img = Image.open(tmp_4x).convert("RGB")
        up4x_w, up4x_h = up4x_img.size
        # Exact continuous area-box downsampling (matches OpenCV INTER_AREA without ringing)
        final_img = up4x_img.resize((target_width, target_height), Image.Resampling.BOX)
        final_img.save(dst_path, format="PNG", compress_level=6)
        down_time = time.perf_counter() - t_down_start

    total_time = time.perf_counter() - t_total_start

    # Baseline Lanczos comparison at the same target dimensions
    lanczos_img = src_img.resize((target_width, target_height), Image.Resampling.LANCZOS)
    esr_metrics = compute_sharpness_metrics(final_img)
    lan_metrics = compute_sharpness_metrics(lanczos_img)

    return {
        "src_path": str(src_path).replace("\\", "/"),
        "dst_path": str(dst_path).replace("\\", "/"),
        "keep_4x_path": str(keep_4x_path).replace("\\", "/") if keep_4x_path else None,
        "model": model,
        "gpu_id": gpu_id,
        "tta": tta,
        "src_resolution": f"{src_w}x{src_h}",
        "upscaled_4x_resolution": f"{up4x_w}x{up4x_h}",
        "final_resolution": f"{final_img.width}x{final_img.height}",
        "dst_bytes": dst_path.stat().st_size,
        "esrgan_4x_time_s": round(esr_time, 3),
        "area_downsample_time_s": round(down_time, 3),
        "total_time_s": round(total_time, 3),
        "color_drift_mean_srgb": compute_color_drift(src_img, final_img),
        "sharpness_realesrgan": esr_metrics,
        "sharpness_lanczos_baseline": lan_metrics,
        "p95_grad_gain_vs_lanczos_pct": round(
            (esr_metrics["p95_grad"] / max(lan_metrics["p95_grad"], 1e-6) - 1.0) * 100.0, 2
        ),
    }


def build_comparison_collage(
    entries: list[tuple[str, Path]],
    out_collage: Path,
    target_size: tuple[int, int] = (2560, 1440),
) -> None:
    """Create a 3-column zoom comparison sheet (Lanczos vs x4plus-anime vs x4plus) across cameras."""
    cols = 3
    tile_w, tile_h = 640, 360
    header_h = 28
    pad = 8
    rows = len(entries)
    canvas = Image.new(
        "RGB",
        (cols * tile_w + (cols + 1) * pad, rows * (tile_h + header_h + pad) + pad),
        (18, 18, 22),
    )
    draw = ImageDraw.Draw(canvas)

    with tempfile.TemporaryDirectory(prefix="esr_cmp_") as tmp_dir_str:
        tmp_dir = Path(tmp_dir_str)
        for r_idx, (cam_label, src_path) in enumerate(entries):
            src_img = Image.open(src_path).convert("RGB")
            lan_img = src_img.resize(target_size, Image.Resampling.LANCZOS)

            anime_out = tmp_dir / f"{cam_label}_anime.png"
            plus_out = tmp_dir / f"{cam_label}_plus.png"
            upscale_one(
                src_path,
                anime_out,
                model="realesrgan-x4plus-anime",
                target_width=target_size[0],
                target_height=target_size[1],
            )
            upscale_one(
                src_path,
                plus_out,
                model="realesrgan-x4plus",
                target_width=target_size[0],
                target_height=target_size[1],
            )
            anime_img = Image.open(anime_out).convert("RGB")
            plus_img = Image.open(plus_out).convert("RGB")

            # Center detail crop (640x360 at native 2560x1440 resolution = 1:1 pixel zoom)
            cx = target_size[0] // 2
            cy = int(target_size[1] * 0.48)
            box = (cx - tile_w // 2, cy - tile_h // 2, cx + tile_w // 2, cy + tile_h // 2)

            y0 = pad + r_idx * (tile_h + header_h + pad)
            variants = [
                (f"{cam_label} | Lanczos 2560x1440", lan_img),
                (f"{cam_label} | RealESRGAN-x4plus-anime -> AREA 2560", anime_img),
                (f"{cam_label} | RealESRGAN-x4plus -> AREA 2560", plus_img),
            ]
            for c_idx, (title, im) in enumerate(variants):
                x0 = pad + c_idx * (tile_w + pad)
                draw.text((x0 + 4, y0 + 6), title, fill=(240, 210, 120))
                canvas.paste(im.crop(box), (x0, y0 + header_h))

    out_collage.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_collage, format="PNG")


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Upscale AI painted backgrounds via Real-ESRGAN Vulkan 4x + AREA 2560x1440."
    )
    parser.add_argument("--input", type=Path, help="Single input image path")
    parser.add_argument("--output", type=Path, help="Single output PNG path")
    parser.add_argument("--input-dir", type=Path, help="Batch input directory")
    parser.add_argument("--output-dir", type=Path, help="Batch output directory")
    parser.add_argument(
        "--manifest",
        type=Path,
        help="JSON file mapping output names or list of {src, dst} jobs",
    )
    parser.add_argument(
        "--model",
        default="realesrgan-x4plus-anime",
        choices=VALID_MODELS,
        help="Real-ESRGAN model name",
    )
    parser.add_argument("--target-width", type=int, default=2560)
    parser.add_argument("--target-height", type=int, default=1440)
    parser.add_argument("--gpu-id", type=int, default=None, help="Vulkan GPU id (default: auto discrete)")
    parser.add_argument("--tile-size", type=int, default=0, help="Tile size (0=auto)")
    parser.add_argument("--tta", action="store_true", help="Enable TTA mode")
    parser.add_argument("--keep-4x-dir", type=Path, default=None, help="Optional dir to keep 5504x3072 4x PNGs")
    parser.add_argument("--metrics-out", type=Path, default=None, help="Write JSON metrics report")
    parser.add_argument("--exe", type=Path, default=DEFAULT_EXE)
    parser.add_argument("--models-dir", type=Path, default=DEFAULT_MODELS_DIR)
    parser.add_argument(
        "--verify-part1",
        action="store_true",
        help="Run benchmark & model comparison on Part 1's 3 raw 1376x768 backgrounds into scratch/",
    )
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    gpu_id = args.gpu_id if args.gpu_id is not None else detect_discrete_vulkan_gpu_id()

    if args.verify_part1:
        p1_metrics_path = PROJECT_ROOT / "docs" / "metrics_r4_part1_bg.json"
        p1_data = json.loads(p1_metrics_path.read_text(encoding="utf-8"))
        out_dir = PROJECT_ROOT / "scratch" / "r4_p2_realesrgan_part1_verify"
        out_dir.mkdir(parents=True, exist_ok=True)
        jobs: list[tuple[str, Path]] = []
        for cam_key in sorted(p1_data["cameras"].keys()):
            src = Path(p1_data["cameras"][cam_key]["src"])
            jobs.append((cam_key, src))

        report: dict[str, Any] = {
            "gpu_id": gpu_id,
            "target_resolution": f"{args.target_width}x{args.target_height}",
            "exe_path": str(args.exe).replace("\\", "/"),
            "models": {},
        }
        for mdl in ("realesrgan-x4plus-anime", "realesrgan-x4plus"):
            mdl_results = []
            for cam_key, src in jobs:
                dst = out_dir / f"{cam_key}_{mdl}_2560x1440.png"
                res = upscale_one(
                    src,
                    dst,
                    model=mdl,
                    target_width=args.target_width,
                    target_height=args.target_height,
                    gpu_id=gpu_id,
                    tile_size=args.tile_size,
                    tta=args.tta,
                    exe_path=args.exe,
                    models_dir=args.models_dir,
                )
                res["camera"] = cam_key
                mdl_results.append(res)
            avg_t = round(sum(r["total_time_s"] for r in mdl_results) / len(mdl_results), 3)
            avg_gain = round(
                sum(r["p95_grad_gain_vs_lanczos_pct"] for r in mdl_results) / len(mdl_results), 2
            )
            report["models"][mdl] = {
                "avg_total_time_s": avg_t,
                "avg_p95_grad_gain_vs_lanczos_pct": avg_gain,
                "results": mdl_results,
            }

        collage_path = out_dir / "part1_realesrgan_compare_sheet.png"
        build_comparison_collage(jobs, collage_path, (args.target_width, args.target_height))
        report["comparison_sheet"] = str(collage_path).replace("\\", "/")

        metrics_path = args.metrics_out or (out_dir / "realesrgan_verify_metrics.json")
        metrics_path.write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding="utf-8")
        print(json.dumps(report, indent=2, ensure_ascii=False))
        return 0

    results: list[dict[str, Any]] = []
    if args.input and args.output:
        k4x = (args.keep_4x_dir / args.output.name) if args.keep_4x_dir else None
        results.append(
            upscale_one(
                args.input,
                args.output,
                model=args.model,
                target_width=args.target_width,
                target_height=args.target_height,
                gpu_id=gpu_id,
                tile_size=args.tile_size,
                tta=args.tta,
                exe_path=args.exe,
                models_dir=args.models_dir,
                keep_4x_path=k4x,
            )
        )
    elif args.input_dir and args.output_dir:
        exts = {".png", ".jpg", ".jpeg", ".webp"}
        inputs = sorted(p for p in args.input_dir.iterdir() if p.is_file() and p.suffix.lower() in exts)
        if not inputs:
            raise SystemExit(f"No images found in {args.input_dir}")
        for src in inputs:
            dst = args.output_dir / f"{src.stem}.png"
            k4x = (args.keep_4x_dir / f"{src.stem}_4x.png") if args.keep_4x_dir else None
            results.append(
                upscale_one(
                    src,
                    dst,
                    model=args.model,
                    target_width=args.target_width,
                    target_height=args.target_height,
                    gpu_id=gpu_id,
                    tile_size=args.tile_size,
                    tta=args.tta,
                    exe_path=args.exe,
                    models_dir=args.models_dir,
                    keep_4x_path=k4x,
                )
            )
    elif args.manifest:
        mdata = json.loads(args.manifest.read_text(encoding="utf-8"))
        items = mdata if isinstance(mdata, list) else mdata.get("jobs", [])
        for item in items:
            src = Path(item["src"])
            dst = Path(item["dst"])
            k4x = (args.keep_4x_dir / f"{dst.stem}_4x.png") if args.keep_4x_dir else None
            results.append(
                upscale_one(
                    src,
                    dst,
                    model=item.get("model", args.model),
                    target_width=int(item.get("target_width", args.target_width)),
                    target_height=int(item.get("target_height", args.target_height)),
                    gpu_id=gpu_id,
                    tile_size=args.tile_size,
                    tta=args.tta,
                    exe_path=args.exe,
                    models_dir=args.models_dir,
                    keep_4x_path=k4x,
                )
            )
    else:
        raise SystemExit("Provide (--input & --output), (--input-dir & --output-dir), --manifest, or --verify-part1")

    payload = {"gpu_id": gpu_id, "count": len(results), "results": results}
    if args.metrics_out:
        args.metrics_out.parent.mkdir(parents=True, exist_ok=True)
        args.metrics_out.write_text(json.dumps(payload, indent=2, ensure_ascii=False), encoding="utf-8")
    print(json.dumps(payload, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
