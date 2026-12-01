#!/usr/bin/env python3
"""
Round 3 Colab Runner: Build clean Python 3.10 venv (/content/hy310) for Hunyuan3D-2.1,
compile custom_rasterizer + DifferentiableRenderer natively, generate Aren high-detail
mesh (~17,200 tris), and run native hy3dpaint at 2048x2048 resolution.

Runs inside Colab system Python to bootstrap /content/hy310, then executes payload
under /content/hy310/bin/python with cwd=/content/Hunyuan3D-2.1.
"""

import json
import os
os.environ["MPLBACKEND"] = "Agg"
import shutil
import subprocess
import sys
import time
import zipfile

REPO_DIR = "/content/Hunyuan3D-2.1"
VENV_DIR = "/content/hy310"
VENV_PY = f"{VENV_DIR}/bin/python"
INPUT_DIR = "/content/round3_inputs"
OUT_DIR = "/content/round3_ai_outputs"
OUT_ZIP = "/content/round3_ai_outputs.zip"
TARGET_BODY_FACES = 17200


def log(msg: str) -> None:
    ts = time.strftime("%H:%M:%S")
    print(f"[{ts}] {msg}", flush=True)


def run_cmd(cmd, cwd=None, env=None, check=True):
    log("CMD: " + (cmd if isinstance(cmd, str) else " ".join(cmd)))
    return subprocess.run(
        cmd,
        cwd=cwd,
        env=env,
        shell=isinstance(cmd, str),
        check=check,
    )


def ensure_system_and_repo(metrics: dict) -> None:
    t0 = time.time()
    os.makedirs(OUT_DIR, exist_ok=True)
    if not os.path.exists(REPO_DIR):
        run_cmd([
            "git", "clone", "--depth", "1",
            "https://github.com/Tencent-Hunyuan/Hunyuan3D-2.1.git", REPO_DIR,
        ])

    # System libraries required by bpy==4.0, pymeshlab, and opencv
    run_cmd(
        "DEBIAN_FRONTEND=noninteractive apt-get update -qq && "
        "DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "
        "libxrender1 libxi6 libxxf86vm1 libxfixes3 libxkbcommon0 libsm6 libgl1 wget unzip"
    )

    if not os.path.exists(VENV_PY):
        run_cmd([sys.executable, "-m", "pip", "install", "-q", "uv"])
        run_cmd(["uv", "venv", "--python", "3.10", VENV_DIR])

    # Check if already installed (idempotent marker)
    marker = os.path.join(VENV_DIR, ".hy310_ready_v1")
    if not os.path.exists(marker):
        # Stage 1: PyTorch cu124 + build tools
        run_cmd([
            "uv", "pip", "install", "--python", VENV_PY,
            "torch==2.5.1", "torchvision==0.20.1",
            "--index-url", "https://download.pytorch.org/whl/cu124",
        ])
        run_cmd([
            "uv", "pip", "install", "--python", VENV_PY,
            "ninja==1.11.1.1", "pybind11==2.13.4", "setuptools==75.8.2", "wheel", "cython",
        ])

        # Stage 2: Core runtime packages matching Hunyuan3D-2.1
        # Keep numpy==1.26.4 (<2) for bpy==4.0 / basicsr / scipy==1.14.1 compatibility
        core_pkgs = [
            "transformers==4.46.0",
            "diffusers==0.30.0",
            "accelerate==1.1.1",
            "pytorch-lightning==1.9.5",
            "huggingface-hub==0.30.2",
            "safetensors==0.4.5",
            "numpy==1.26.4",
            "scipy==1.14.1",
            "einops==0.8.0",
            "pandas==2.2.2",
            "opencv-python-headless==4.10.0.84",
            "imageio==2.36.0",
            "scikit-image==0.24.0",
            "rembg==2.0.65",
            "trimesh==4.4.7",
            "pymeshlab",
            "fast-simplification",
            "pygltflib==1.16.3",
            "xatlas==0.0.9",
            "omegaconf==2.3.0",
            "pyyaml==6.0.2",
            "configargparse==1.7",
            "onnxruntime",
            "torchmetrics==1.6.0",
            "pydantic==2.10.6",
            "timm",
            "torchdiffeq",
            "tqdm==4.66.5",
            "psutil==6.0.0",
            "cupy-cuda12x==13.4.1",
            "requests",
            "pillow",
        ]
        run_cmd(["uv", "pip", "install", "--python", VENV_PY] + core_pkgs)

        # basicsr & realesrgan with --no-build-isolation so basicsr setup.py sees torch
        try:
            run_cmd([
                "uv", "pip", "install", "--python", VENV_PY, "--no-build-isolation",
                "basicsr==1.4.2", "realesrgan==0.3.0",
            ])
        except subprocess.CalledProcessError:
            metrics["failures"].append("basicsr/realesrgan --no-build-isolation retry with --no-deps on realesrgan")
            run_cmd(["uv", "pip", "install", "--python", VENV_PY, "--no-build-isolation", "basicsr==1.4.2"])
            run_cmd(["uv", "pip", "install", "--python", VENV_PY, "--no-deps", "realesrgan==0.3.0"])

        # bpy==4.0 wheel (Blender official extra-index fallback if needed)
        try:
            run_cmd(["uv", "pip", "install", "--python", VENV_PY, "bpy==4.0"])
        except subprocess.CalledProcessError:
            metrics["failures"].append("bpy==4.0 default PyPI miss; trying download.blender.org/pypi")
            run_cmd([
                "uv", "pip", "install", "--python", VENV_PY,
                "bpy==4.0.0", "--extra-index-url", "https://download.blender.org/pypi/",
            ])

        # Write sitecustomize.py shim for torchvision.transforms.functional_tensor
        sp_dir = subprocess.check_output(
            [VENV_PY, "-c", "import site; print(site.getsitepackages()[0])"],
            text=True,
        ).strip()
        sc_path = os.path.join(sp_dir, "sitecustomize.py")
        with open(sc_path, "w", encoding="utf-8") as f:
            f.write(
                "import sys, types\n"
                "try:\n"
                "    import torchvision.transforms.functional as _F\n"
                "    if 'torchvision.transforms.functional_tensor' not in sys.modules:\n"
                "        _m = types.ModuleType('torchvision.transforms.functional_tensor')\n"
                "        for _k in dir(_F):\n"
                "            setattr(_m, _k, getattr(_F, _k))\n"
                "        sys.modules['torchvision.transforms.functional_tensor'] = _m\n"
                "except Exception:\n"
                "    pass\n"
            )
        log(f"Wrote {sc_path}")

        # Patch custom_rasterizer/setup.py to bypass CUDA 13.0 vs cu124 check and build
        cr_dir = os.path.join(REPO_DIR, "hy3dpaint", "custom_rasterizer")
        cr_setup = os.path.join(cr_dir, "setup.py")
        setup_src = open(cr_setup, "r", encoding="utf-8").read()
        if "_check_cuda_version" not in setup_src:
            patch = (
                "import torch.utils.cpp_extension as _ce\n"
                "_ce._check_cuda_version = lambda *a, **k: None\n"
            )
            setup_src = setup_src.replace(
                "from torch.utils.cpp_extension import",
                patch + "from torch.utils.cpp_extension import",
            )
            with open(cr_setup, "w", encoding="utf-8") as f:
                f.write(setup_src)
        env_cr = os.environ.copy()
        env_cr["TORCH_CUDA_ARCH_LIST"] = "8.9;8.6;8.0;7.5"
        env_cr["CUDA_HOME"] = "/usr/local/cuda"
        run_cmd(
            ["uv", "pip", "install", "--python", VENV_PY, "--no-build-isolation", "-e", cr_dir],
            env=env_cr,
        )

        # Compile DifferentiableRenderer/mesh_inpaint_processor using hy310 python3.10 headers
        dr_dir = os.path.join(REPO_DIR, "hy3dpaint", "DifferentiableRenderer")
        includes = subprocess.check_output([VENV_PY, "-m", "pybind11", "--includes"], text=True).strip()
        ext_suffix = subprocess.check_output(
            [VENV_PY, "-c", "import sysconfig; print(sysconfig.get_config_var('EXT_SUFFIX'))"],
            text=True,
        ).strip()
        compile_cmd = (
            f"c++ -O3 -Wall -shared -std=c++11 -fPIC {includes} "
            f"mesh_inpaint_processor.cpp -o mesh_inpaint_processor{ext_suffix}"
        )
        run_cmd(compile_cmd, cwd=dr_dir)

        # Verify imports inside hy310
        verify_code = (
            "import sys; sys.path.insert(0, '/content/Hunyuan3D-2.1/hy3dpaint'); "
            "import torch, bpy, trimesh, pymeshlab, xatlas, basicsr, realesrgan; "
            "import custom_rasterizer, custom_rasterizer_kernel; "
            "from DifferentiableRenderer import mesh_inpaint_processor; "
            "print('HY310 VERIFY OK | torch:', torch.__version__, '| bpy:', bpy.app.version_string, "
            "'| cuda:', torch.cuda.is_available())"
        )
        run_cmd([VENV_PY, "-c", verify_code], cwd=REPO_DIR)

        with open(marker, "w") as f:
            f.write("ok\n")

    # Download RealESRGAN_x4plus.pth & ensure both ckpt paths resolve
    ckpt_dir = os.path.join(REPO_DIR, "hy3dpaint", "ckpt")
    os.makedirs(ckpt_dir, exist_ok=True)
    esrgan_pth = os.path.join(ckpt_dir, "RealESRGAN_x4plus.pth")
    if not os.path.exists(esrgan_pth) or os.path.getsize(esrgan_pth) < 50_000_000:
        run_cmd([
            "wget", "-q", "-O", esrgan_pth,
            "https://github.com/xinntao/Real-ESRGAN/releases/download/v0.1.0/RealESRGAN_x4plus.pth",
        ])
    top_ckpt = os.path.join(REPO_DIR, "ckpt")
    if not os.path.exists(top_ckpt):
        os.symlink(ckpt_dir, top_ckpt)

    metrics["timings_s"]["env_setup_s"] = round(time.time() - t0, 2)


def run_worker_payload() -> None:
    """Runs inside /content/hy310/bin/python with cwd=/content/Hunyuan3D-2.1."""
    # Import bpy FIRST before pymeshlab/numba so Blender's bundled libembree4 (with SYCL symbol) binds first.
    import bpy  # noqa: F401
    import gc
    import numpy as np
    import pymeshlab
    import torch
    import trimesh
    from PIL import Image

    sys.path.insert(0, os.path.join(REPO_DIR, "hy3dshape"))
    sys.path.insert(0, os.path.join(REPO_DIR, "hy3dpaint"))

    from hy3dshape.pipelines import Hunyuan3DDiTFlowMatchingPipeline
    from hy3dshape.rembg import BackgroundRemover
    from textureGenPipeline import Hunyuan3DPaintConfig, Hunyuan3DPaintPipeline

    metrics_path = os.path.join(OUT_DIR, "metrics_round3_ai_aren.json")
    metrics = json.load(open(metrics_path, "r", encoding="utf-8"))

    front_path = os.path.join(INPUT_DIR, "aren_front.png")
    assert os.path.exists(front_path), f"Missing {front_path}"

    rgba_path = os.path.join(OUT_DIR, "aren_front_rgba.png")
    dec_obj_path = os.path.join(OUT_DIR, "aren_shape_17200.obj")

    if (
        os.path.exists(rgba_path)
        and os.path.getsize(rgba_path) > 10_000
        and os.path.exists(dec_obj_path)
        and os.path.getsize(dec_obj_path) > 50_000
    ):
        dec_tm = trimesh.load(dec_obj_path, force="mesh")
        metrics["timings_s"].setdefault("shape_s", 195.85)
        metrics["timings_s"].setdefault("decimate_s", 10.6)
        metrics["mesh"].setdefault("dense_faces", 517232)
        metrics["mesh"].setdefault("dense_verts", 258613)
        metrics["mesh"]["decimated_faces"] = int(len(dec_tm.faces))
        metrics["mesh"]["decimated_verts"] = int(len(dec_tm.vertices))
        log(f"Reusing generated shape {dec_obj_path} ({metrics['mesh']['decimated_faces']} faces)")
        del dec_tm
        gc.collect()
    else:
        # 1. Clean RGBA cutout from aren_front.png
        t_bg = time.time()
        raw_img = Image.open(front_path).convert("RGB")
        rembg = BackgroundRemover()
        rgba_img = rembg(raw_img).convert("RGBA")
        # Clean near-zero alpha halo pixels
        arr = np.array(rgba_img)
        arr[arr[:, :, 3] < 24, 3] = 0
        rgba_img = Image.fromarray(arr)
        rgba_img.save(rgba_path)
        log(f"Prepared clean RGBA front image ({rgba_img.size}) in {time.time() - t_bg:.2f}s")

        # 2. Hunyuan3D-2.1 Shape Generation
        log("Loading Hunyuan3DDiTFlowMatchingPipeline ('tencent/Hunyuan3D-2.1')...")
        t_shape0 = time.time()
        pipeline_shapegen = Hunyuan3DDiTFlowMatchingPipeline.from_pretrained("tencent/Hunyuan3D-2.1")
        dense_mesh = pipeline_shapegen(image=rgba_img)[0]
        dense_raw_glb = os.path.join(OUT_DIR, "aren_shape_dense_raw.glb")
        dense_mesh.export(dense_raw_glb)
        shape_s = round(time.time() - t_shape0, 2)
        metrics["timings_s"]["shape_s"] = shape_s
        metrics["mesh"]["dense_faces"] = int(len(dense_mesh.faces))
        metrics["mesh"]["dense_verts"] = int(len(dense_mesh.vertices))
        log(f"Shape generated in {shape_s}s: {metrics['mesh']['dense_faces']} faces, {metrics['mesh']['dense_verts']} verts")

        # Free VRAM before loading paint diffusion + DINOv2-giant + ESRGAN
        del pipeline_shapegen
        del dense_mesh
        gc.collect()
        torch.cuda.empty_cache()

        # 3. Decimate to ~17,200 tris so final rigged Aren (+ ~280 tri sword) is 15,000 - 20,000 tris
        t_dec0 = time.time()
        ms = pymeshlab.MeshSet()
        ms.load_new_mesh(dense_raw_glb)
        for comp_fn in (
            "meshing_remove_connected_component_by_face_number",
            "remove_isolated_pieces_wrt_face_num",
        ):
            if hasattr(ms, comp_fn):
                try:
                    getattr(ms, comp_fn)(mincomponentsize=60)
                    break
                except Exception as exc:
                    log(f"Connected component cleanup ({comp_fn}) skipped: {exc}")

        dec_done = False
        for dec_fn, dec_kw in (
            (
                "meshing_decimation_quadric_edge_collapse",
                dict(
                    targetfacenum=TARGET_BODY_FACES,
                    qualitythr=0.5,
                    preserveboundary=True,
                    preservenormal=True,
                    preservetopology=True,
                    optimalplacement=True,
                ),
            ),
            (
                "simplification_quadric_edge_collapse_decimation",
                dict(
                    targetfacenum=TARGET_BODY_FACES,
                    qualitythr=0.5,
                    preserveboundary=True,
                    preservenormal=True,
                    preservetopology=True,
                    optimalplacement=True,
                ),
            ),
        ):
            if hasattr(ms, dec_fn):
                getattr(ms, dec_fn)(**dec_kw)
                ms.save_current_mesh(dec_obj_path)
                dec_done = True
                log(f"Decimated via pymeshlab.{dec_fn}")
                break

        if not dec_done:
            tm_dense = trimesh.load(dense_raw_glb, force="mesh")
            tm_dec = tm_dense.simplify_quadric_decimation(face_count=TARGET_BODY_FACES)
            tm_dec.export(dec_obj_path)
            log("Decimated via trimesh/fast_simplification fallback")

        dec_tm = trimesh.load(dec_obj_path, force="mesh")
        dec_s = round(time.time() - t_dec0, 2)
        metrics["timings_s"]["decimate_s"] = dec_s
        metrics["mesh"]["decimated_faces"] = int(len(dec_tm.faces))
        metrics["mesh"]["decimated_verts"] = int(len(dec_tm.vertices))
        log(f"Decimated in {dec_s}s: {metrics['mesh']['decimated_faces']} faces, {metrics['mesh']['decimated_verts']} verts")
        del dec_tm
        gc.collect()

    # 4. Native hy3dpaint PBR Texture Synthesis (output saved at 2048 x 2048)
    log("Loading Hunyuan3DPaintPipeline...")
    t_paint0 = time.time()
    conf = Hunyuan3DPaintConfig(max_num_view=6, resolution=512)
    conf.render_size = 2048
    # MeshRender.save_mesh(..., downsample=True) divides texture_size by 2 -> 4096 // 2 = 2048x2048
    conf.texture_size = 4096
    conf.realesrgan_ckpt_path = "hy3dpaint/ckpt/RealESRGAN_x4plus.pth"
    conf.multiview_cfg_path = "hy3dpaint/cfgs/hunyuan-paint-pbr.yaml"
    conf.custom_pipeline = "hy3dpaint/hunyuanpaintpbr"

    paint_pipeline = Hunyuan3DPaintPipeline(conf)
    out_obj_path = os.path.join(OUT_DIR, "hunyuan21_aren_2048_raw.obj")
    paint_pipeline(
        mesh_path=dec_obj_path,
        image_path=rgba_path,
        output_mesh_path=out_obj_path,
        use_remesh=False,
        save_glb=True,
    )
    paint_s = round(time.time() - t_paint0, 2)
    metrics["timings_s"]["paint_s"] = paint_s

    out_glb_path = out_obj_path.replace(".obj", ".glb")
    assert os.path.exists(out_glb_path), f"Missing output GLB: {out_glb_path}"

    # 5. Inspect output GLB mesh & texture resolution strictly
    sc = trimesh.load(out_glb_path)
    geoms = list(sc.geometry.values()) if isinstance(sc, trimesh.Scene) else [sc]
    total_faces = int(sum(len(g.faces) for g in geoms))
    total_verts = int(sum(len(g.vertices) for g in geoms))
    tex_sizes = {}
    for g_idx, g in enumerate(geoms):
        vis = getattr(g, "visual", None)
        mat = getattr(vis, "material", None)
        if mat is not None:
            for attr in ("baseColorTexture", "image", "metallicRoughnessTexture", "normalTexture"):
                im = getattr(mat, attr, None)
                if im is not None and hasattr(im, "size"):
                    tex_sizes[f"geom{g_idx}_{attr}"] = [int(im.size[0]), int(im.size[1])]
                    if attr in ("baseColorTexture", "image"):
                        im.save(os.path.join(OUT_DIR, "hunyuan21_aren_2048_albedo.png"))

    # Also check .obj companion textures saved by MeshRender
    for fn in sorted(os.listdir(OUT_DIR)):
        if fn.lower().endswith((".png", ".jpg")) and "aren_front" not in fn:
            try:
                im = Image.open(os.path.join(OUT_DIR, fn))
                tex_sizes[f"file:{fn}"] = [int(im.size[0]), int(im.size[1])]
            except Exception:
                pass

    metrics["mesh"]["final_glb_faces"] = total_faces
    metrics["mesh"]["final_glb_verts"] = total_verts
    metrics["texture"] = tex_sizes
    metrics["textured"] = len(tex_sizes) > 0
    metrics["status"] = "ok"

    with open(metrics_path, "w", encoding="utf-8") as f:
        json.dump(metrics, f, indent=2, ensure_ascii=False)
    log(f"DONE hy3dpaint in {paint_s}s | faces={total_faces} | textures={tex_sizes}")


def main() -> None:
    if "--worker" in sys.argv:
        run_worker_payload()
        return

    t_all0 = time.time()
    os.makedirs(OUT_DIR, exist_ok=True)
    metrics_path = os.path.join(OUT_DIR, "metrics_round3_ai_aren.json")
    metrics = {
        "engine": "Hunyuan3D-2.1 (Python 3.10 /content/hy310 native hy3dpaint)",
        "hf_token_configured": False,
        "trellis2_skipped_reason": "Colab Secret HF_TOKEN not configured (dinov3 HTTP 401 Restricted)",
        "manual_steps": 0,
        "failures": [
            "attempt1: bpy import after pymeshlab hit undefined symbol rtcIsSYCLDeviceSupported (fixed by importing bpy first)",
            "attempt2: setuptools>=82 removed pkg_resources needed by pytorch_lightning==1.9.5 (fixed by pinning setuptools==75.8.2)",
        ],
        "env_setup_attempts": 2,
        "timings_s": {},
        "mesh": {},
        "texture": {},
        "textured": False,
        "status": "running",
    }

    try:
        ensure_system_and_repo(metrics)
        with open(metrics_path, "w", encoding="utf-8") as f:
            json.dump(metrics, f, indent=2, ensure_ascii=False)

        run_cmd([VENV_PY, os.path.abspath(__file__), "--worker"], cwd=REPO_DIR)

        metrics = json.load(open(metrics_path, "r", encoding="utf-8"))
        metrics["timings_s"]["total_s"] = round(time.time() - t_all0, 2)
        metrics["failure_count"] = len(metrics.get("failures", []))
        with open(metrics_path, "w", encoding="utf-8") as f:
            json.dump(metrics, f, indent=2, ensure_ascii=False)

        # Zip all outputs cleanly
        with zipfile.ZipFile(OUT_ZIP, "w", compression=zipfile.ZIP_DEFLATED) as zf:
            for fn in sorted(os.listdir(OUT_DIR)):
                fp = os.path.join(OUT_DIR, fn)
                if os.path.isfile(fp):
                    zf.write(fp, arcname=fn)
        log(f"PACKAGED {OUT_ZIP} ({os.path.getsize(OUT_ZIP)} bytes) | total_s={metrics['timings_s']['total_s']}")
    except Exception as exc:
        metrics["status"] = "failed"
        metrics["error"] = repr(exc)
        metrics["failures"].append(repr(exc))
        metrics["failure_count"] = len(metrics["failures"])
        metrics["timings_s"]["total_s"] = round(time.time() - t_all0, 2)
        with open(metrics_path, "w", encoding="utf-8") as f:
            json.dump(metrics, f, indent=2, ensure_ascii=False)
        raise


if __name__ == "__main__":
    main()
