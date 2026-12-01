#!/usr/bin/env python3
"""
Round 4 Part 2 Colab Batch Runner:
Single-load batch generation of 8 native Hunyuan3D-2.1 3D models (4 characters + 4 monsters)
in dedicated Python 3.10 (/content/hy310) with native hy3dpaint (2048x2048 PBR UV textures).

Inputs expected in /content/monsters_redo_inputs (or auto-detected fallback paths):
  - Characters (target 17,200 faces): lina_front.png, baron_front.png, morris_front.png, mia_front.png
  - Monsters: skeleton_warrior_front.png (17200), skeleton_mage_front.png (17200),
              slime_front.png (13500), wolf_front.png (17200)

Outputs in /content/round4_ai_outputs:
  - hunyuan21_{name}_2048_raw.glb (for all 8 assets)
  - metrics_monsters_redo_colab.json
And packaged zip at /content/round4_ai_outputs.zip
"""

from __future__ import annotations

import hashlib
import inspect
import json
import os

os.environ["MPLBACKEND"] = "Agg"

import shutil
import struct
import subprocess
import sys
import time
import traceback
import zipfile
from typing import Any, Dict, List, Optional

REPO_DIR = "/content/Hunyuan3D-2.1"
VENV_DIR = "/content/hy310"
VENV_PY = f"{VENV_DIR}/bin/python"
INPUT_DIR_CANDIDATES = [
    "/content/monsters_redo_inputs",
    "/content/round4_part2_inputs",
    "/content",
]
WORK_DIR = "/content/round4_monsters_work"
OUT_DIR = "/content/round4_monsters_out"
OUT_ZIP = "/content/monsters_redo_outputs.zip"
METRICS_FILE = os.path.join(OUT_DIR, "metrics_monsters_redo_colab.json")

ASSETS: List[Dict[str, Any]] = [
    {"name": "skeleton_warrior", "image": "skeleton_warrior_front.png", "category": "monster", "target_faces": 17200},
    {"name": "skeleton_mage", "image": "skeleton_mage_front.png", "category": "monster", "target_faces": 17200},
    {"name": "slime", "image": "slime_front.png", "category": "monster", "target_faces": 13500},
]

VERIFY_CODE = (
    "import sys; sys.path.insert(0, '/content/Hunyuan3D-2.1/hy3dpaint'); "
    "import torch, bpy, trimesh, pymeshlab, xatlas, basicsr, realesrgan; "
    "import custom_rasterizer, custom_rasterizer_kernel; "
    "from DifferentiableRenderer import mesh_inpaint_processor; "
    "assert torch.cuda.is_available(), 'CUDA not available'; "
    "print('HY310 VERIFY OK | torch:', torch.__version__, '| bpy:', bpy.app.version_string, "
    "'| gpu:', torch.cuda.get_device_name(0))"
)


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


def resolve_input_dir() -> str:
    for d in INPUT_DIR_CANDIDATES:
        if os.path.isdir(d) and all(os.path.exists(os.path.join(d, a["image"])) for a in ASSETS):
            return d
    for d in INPUT_DIR_CANDIDATES:
        if os.path.isdir(d) and any(os.path.exists(os.path.join(d, a["image"])) for a in ASSETS):
            return d
    raise FileNotFoundError(
        f"Could not find input *_front.png files in any of: {INPUT_DIR_CANDIDATES}"
    )


def sha256_file(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def ensure_system_and_repo(metrics: Dict[str, Any]) -> None:
    t0 = time.time()
    os.makedirs(WORK_DIR, exist_ok=True)
    os.makedirs(OUT_DIR, exist_ok=True)

    ckpt_dir = os.path.join(REPO_DIR, "hy3dpaint", "ckpt")
    esrgan_pth = os.path.join(ckpt_dir, "RealESRGAN_x4plus.pth")
    top_ckpt = os.path.join(REPO_DIR, "ckpt")

    # Fast check if existing /content/hy310 + /content/Hunyuan3D-2.1 survived from earlier session
    if os.path.exists(VENV_PY) and os.path.isdir(REPO_DIR):
        if os.path.exists(esrgan_pth) and os.path.getsize(esrgan_pth) >= 50_000_000:
            if not os.path.exists(top_ckpt) and os.path.exists(ckpt_dir):
                os.symlink(ckpt_dir, top_ckpt)
            probe = subprocess.run(
                [VENV_PY, "-c", VERIFY_CODE],
                cwd=REPO_DIR,
                capture_output=True,
                text=True,
            )
            if probe.returncode == 0:
                log(f"Reusing existing /content/hy310 environment: {probe.stdout.strip()}")
                metrics["env_reused"] = True
                metrics["timings_s"]["env_setup_s"] = round(time.time() - t0, 2)
                return
            else:
                log(f"Existing /content/hy310 probe failed, rebuilding cleanly: {probe.stderr[-500:]}")
                metrics["failures"].append(f"existing /content/hy310 probe failed: {probe.stderr[-300:]}")

    metrics["env_reused"] = False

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

    marker = os.path.join(VENV_DIR, ".hy310_ready_v1")
    if not os.path.exists(marker):
        # Stage 1: PyTorch cu124 + build tools (pin setuptools==75.8.2 for pytorch_lightning pkg_resources)
        run_cmd([
            "uv", "pip", "install", "--python", VENV_PY,
            "torch==2.5.1", "torchvision==0.20.1",
            "--index-url", "https://download.pytorch.org/whl/cu124",
        ])
        run_cmd([
            "uv", "pip", "install", "--python", VENV_PY,
            "ninja==1.11.1.1", "pybind11==2.13.4", "setuptools==75.8.2", "wheel", "cython",
        ])

        # Stage 2: Core runtime packages matching Hunyuan3D-2.1 (numpy<2 for bpy 4.0 / basicsr)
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

        # bpy==4.0 wheel (Blender official extra-index fallback)
        try:
            run_cmd(["uv", "pip", "install", "--python", VENV_PY, "bpy==4.0"])
        except subprocess.CalledProcessError:
            metrics["failures"].append("bpy==4.0 default PyPI miss; using download.blender.org/pypi")
            run_cmd([
                "uv", "pip", "install", "--python", VENV_PY,
                "bpy==4.0.0", "--extra-index-url", "https://download.blender.org/pypi/",
            ])

        # sitecustomize.py shim for torchvision.transforms.functional_tensor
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

        # Patch custom_rasterizer/setup.py to bypass CUDA 13.0 vs cu124 check and compile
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

        with open(marker, "w", encoding="utf-8") as f:
            f.write("ok\n")

    # Ensure RealESRGAN_x4plus.pth & top-level ckpt symlink exist
    os.makedirs(ckpt_dir, exist_ok=True)
    if not os.path.exists(esrgan_pth) or os.path.getsize(esrgan_pth) < 50_000_000:
        run_cmd([
            "wget", "-q", "-O", esrgan_pth,
            "https://github.com/xinntao/Real-ESRGAN/releases/download/v0.1.0/RealESRGAN_x4plus.pth",
        ])
    if not os.path.exists(top_ckpt):
        os.symlink(ckpt_dir, top_ckpt)

    run_cmd([VENV_PY, "-c", VERIFY_CODE], cwd=REPO_DIR)
    metrics["timings_s"]["env_setup_s"] = round(time.time() - t0, 2)


def save_metrics(metrics: Dict[str, Any]) -> None:
    tmp_path = METRICS_FILE + ".tmp"
    with open(tmp_path, "w", encoding="utf-8") as f:
        json.dump(metrics, f, indent=2, ensure_ascii=False)
    os.replace(tmp_path, METRICS_FILE)


def run_worker_payload() -> None:
    """Runs inside /content/hy310/bin/python with cwd=/content/Hunyuan3D-2.1."""
    # CRITICAL: Import bpy FIRST before pymeshlab/numba so Blender's bundled libembree4 binds first.
    import bpy  # noqa: F401
    import gc
    import io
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

    input_dir = resolve_input_dir()
    metrics = json.load(open(METRICS_FILE, "r", encoding="utf-8"))
    metrics["input_dir"] = input_dir
    if torch.cuda.is_available():
        metrics["gpu"] = {
            "name": torch.cuda.get_device_name(0),
            "vram_gb": round(torch.cuda.get_device_properties(0).total_memory / (1024**3), 2),
            "torch": torch.__version__,
        }
    save_metrics(metrics)

    def inspect_glb_payload(glb_path: str) -> Dict[str, Any]:
        with open(glb_path, "rb") as f:
            data = f.read()
        if len(data) < 20 or data[:4] != b"glTF":
            raise ValueError(f"Invalid GLB header: {glb_path}")
        json_len = struct.unpack("<I", data[12:16])[0]
        gltf = json.loads(data[20 : 20 + json_len].decode("utf-8"))
        bin_off = 20 + json_len + 8
        bin_data = data[bin_off:]

        sc = trimesh.load(glb_path)
        geoms = list(sc.geometry.values()) if isinstance(sc, trimesh.Scene) else [sc]
        total_faces = int(sum(len(g.faces) for g in geoms))
        total_verts = int(sum(len(g.vertices) for g in geoms))

        tex_sizes: Dict[str, List[int]] = {}
        external_uris: List[str] = []
        for idx, im in enumerate(gltf.get("images", [])):
            if "uri" in im and im["uri"]:
                external_uris.append(im["uri"])
                continue
            bv = gltf["bufferViews"][im["bufferView"]]
            start = bv.get("byteOffset", 0)
            raw = bin_data[start : start + bv["byteLength"]]
            pil_im = Image.open(io.BytesIO(raw))
            key = im.get("name") or f"image_{idx}"
            tex_sizes[key] = [int(pil_im.size[0]), int(pil_im.size[1])]

        for g_idx, g in enumerate(geoms):
            vis = getattr(g, "visual", None)
            mat = getattr(vis, "material", None)
            if mat is not None:
                for attr in ("baseColorTexture", "image", "metallicRoughnessTexture", "normalTexture"):
                    im = getattr(mat, attr, None)
                    if im is not None and hasattr(im, "size"):
                        tex_sizes[f"geom{g_idx}_{attr}"] = [int(im.size[0]), int(im.size[1])]

        return {
            "file_bytes": int(len(data)),
            "sha256": sha256_file(glb_path),
            "final_glb_faces": total_faces,
            "final_glb_verts": total_verts,
            "texture": tex_sizes,
            "external_uris": external_uris,
            "has_2048x2048": any(w == 2048 and h == 2048 for (w, h) in tex_sizes.values()),
        }

    def check_wolf_leg_separation(mesh_path: str) -> Dict[str, Any]:
        """Slice lower leg bands along the Y-up axis to check if the 4 legs separated cleanly."""
        tm = trimesh.load(mesh_path, force="mesh")
        verts = np.asarray(tm.vertices)
        faces = np.asarray(tm.faces)
        bmin = verts.min(axis=0)
        bmax = verts.max(axis=0)
        spans = bmax - bmin
        # hy3dshape OBJ is Y-up (axis 1: bottom=-Y, top=+Y)
        up_axis = 1
        h = float(spans[up_axis])
        tri_centers_up = verts[faces][:, :, up_axis].mean(axis=1)
        band_counts: Dict[str, int] = {}
        band_sizes: Dict[str, List[int]] = {}
        for lo_frac, hi_frac in ((0.10, 0.18), (0.14, 0.22), (0.18, 0.26), (0.22, 0.30)):
            y_lo = bmin[up_axis] + lo_frac * h
            y_hi = bmin[up_axis] + hi_frac * h
            key = f"{int(lo_frac * 100)}_{int(hi_frac * 100)}"
            mask = (tri_centers_up >= y_lo) & (tri_centers_up <= y_hi)
            sub_faces = faces[mask]
            if len(sub_faces) == 0:
                band_counts[key] = 0
                band_sizes[key] = []
                continue
            sub_tm = trimesh.Trimesh(vertices=verts, faces=sub_faces, process=False)
            sizes = sorted([int(len(c.faces)) for c in sub_tm.split(only_watertight=False) if len(c.faces) >= 20], reverse=True)
            band_counts[key] = int(len(sizes))
            band_sizes[key] = sizes
        max_leg_islands = max(band_counts.values()) if band_counts else 0
        return {
            "bbox_spans_xyz": [round(float(x), 4) for x in spans],
            "leg_band_island_counts": band_counts,
            "leg_band_island_faces": band_sizes,
            "max_leg_islands": int(max_leg_islands),
            "four_legs_separated": max_leg_islands >= 4,
        }

    def decimate_mesh(dense_glb: str, dec_obj_path: str, target_faces: int) -> Dict[str, Any]:
        t_dec0 = time.time()
        ms = pymeshlab.MeshSet()
        ms.load_new_mesh(dense_glb)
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
        for dec_fn in (
            "meshing_decimation_quadric_edge_collapse",
            "simplification_quadric_edge_collapse_decimation",
        ):
            if hasattr(ms, dec_fn):
                getattr(ms, dec_fn)(
                    targetfacenum=target_faces,
                    qualitythr=0.5,
                    preserveboundary=True,
                    preservenormal=True,
                    preservetopology=True,
                    optimalplacement=True,
                )
                ms.save_current_mesh(dec_obj_path)
                dec_done = True
                break

        if not dec_done:
            tm_dense = trimesh.load(dense_glb, force="mesh")
            tm_dec = tm_dense.simplify_quadric_decimation(face_count=target_faces)
            tm_dec.export(dec_obj_path)

        dec_tm = trimesh.load(dec_obj_path, force="mesh")
        dec_s = round(time.time() - t_dec0, 2)
        info = {
            "decimate_s": dec_s,
            "decimated_faces": int(len(dec_tm.faces)),
            "decimated_verts": int(len(dec_tm.vertices)),
        }
        del dec_tm
        gc.collect()
        return info

    # Ensure per-asset dict exists in metrics
    assets_metrics: Dict[str, Dict[str, Any]] = metrics.setdefault("assets", {})
    for a in ASSETS:
        name = a["name"]
        rec = assets_metrics.setdefault(name, {})
        rec.update({
            "name": name,
            "image": a["image"],
            "category": a["category"],
            "target_faces": a["target_faces"],
        })
        rec.setdefault("attempts", [])
        rec.setdefault("status", "pending")

    # =========================================================================
    # STAGE 1: Background removal + Single-load ShapeGen + PyMeshLab Decimation
    # =========================================================================
    pending_rgba = []
    pending_shape = []
    for a in ASSETS:
        name = a["name"]
        front_path = os.path.join(input_dir, a["image"])
        assert os.path.exists(front_path), f"Missing input image: {front_path}"
        rgba_path = os.path.join(WORK_DIR, f"{name}_front_rgba.png")
        dec_obj_path = os.path.join(WORK_DIR, f"{name}_shape_{a['target_faces']}.obj")
        if not (os.path.exists(rgba_path) and os.path.getsize(rgba_path) > 10_000):
            pending_rgba.append(a)
        if not (os.path.exists(dec_obj_path) and os.path.getsize(dec_obj_path) > 50_000):
            pending_shape.append(a)
        else:
            rec = assets_metrics[name]
            if "decimated_faces" not in rec:
                dec_tm = trimesh.load(dec_obj_path, force="mesh")
                rec["decimated_faces"] = int(len(dec_tm.faces))
                rec["decimated_verts"] = int(len(dec_tm.vertices))
                del dec_tm
            log(f"[STAGE1 SKIP] {name}: reusing {dec_obj_path} ({rec.get('decimated_faces')} faces)")

    if pending_rgba:
        log(f"Instantiating BackgroundRemover() once for {len(pending_rgba)} image(s)...")
        rembg = BackgroundRemover()
        for a in pending_rgba:
            name = a["name"]
            front_path = os.path.join(input_dir, a["image"])
            rgba_path = os.path.join(WORK_DIR, f"{name}_front_rgba.png")
            t_bg = time.time()
            raw_img = Image.open(front_path).convert("RGB")
            rgba_img = rembg(raw_img).convert("RGBA")
            arr = np.array(rgba_img)
            arr[arr[:, :, 3] < 24, 3] = 0
            opaque_pct = round(float((arr[:, :, 3] >= 24).mean() * 100.0), 2)
            Image.fromarray(arr).save(rgba_path)
            assets_metrics[name]["rgba_s"] = round(time.time() - t_bg, 2)
            assets_metrics[name]["rgba_opaque_pct"] = opaque_pct
            log(f"[REMBG] {name}: opaque={opaque_pct}% in {assets_metrics[name]['rgba_s']}s")
        del rembg
        gc.collect()
        save_metrics(metrics)

    if pending_shape:
        log(f"Loading Hunyuan3DDiTFlowMatchingPipeline ONCE for {len(pending_shape)} model(s)...")
        t_sload = time.time()
        pipeline_shapegen = Hunyuan3DDiTFlowMatchingPipeline.from_pretrained("tencent/Hunyuan3D-2.1")
        shape_pipe_sig = inspect.signature(pipeline_shapegen.__call__)
        metrics["timings_s"]["shape_pipeline_load_s"] = round(time.time() - t_sload, 2)
        log(f"Shape pipeline loaded in {metrics['timings_s']['shape_pipeline_load_s']}s")
        save_metrics(metrics)

        for idx, a in enumerate(pending_shape):
            name = a["name"]
            target_faces = a["target_faces"]
            rgba_path = os.path.join(WORK_DIR, f"{name}_front_rgba.png")
            dense_raw_glb = os.path.join(WORK_DIR, f"{name}_shape_dense_raw.glb")
            dec_obj_path = os.path.join(WORK_DIR, f"{name}_shape_{target_faces}.obj")
            rec = assets_metrics[name]

            try:
                rgba_img = Image.open(rgba_path).convert("RGBA")
                t_shape0 = time.time()
                torch.manual_seed(42 + idx)
                dense_mesh = pipeline_shapegen(image=rgba_img)[0]
                dense_mesh.export(dense_raw_glb)
                shape_s = round(time.time() - t_shape0, 2)
                dense_faces = int(len(dense_mesh.faces))
                dense_verts = int(len(dense_mesh.vertices))
                del dense_mesh
                gc.collect()
                torch.cuda.empty_cache()

                dec_info = decimate_mesh(dense_raw_glb, dec_obj_path, target_faces)
                rec.update({
                    "shape_s": shape_s,
                    "dense_faces": dense_faces,
                    "dense_verts": dense_verts,
                    **dec_info,
                    "shape_status": "ok",
                })
                log(
                    f"[STAGE1] {name}: shape_s={shape_s}s, decimate_s={dec_info['decimate_s']}s, "
                    f"faces={dense_faces} -> {dec_info['decimated_faces']}"
                )

                if name == "wolf":
                    leg_diag = check_wolf_leg_separation(dec_obj_path)
                    rec["wolf_leg_check_attempt1"] = leg_diag
                    log(f"[WOLF LEG CHECK] attempt1: {leg_diag}")
                    if not leg_diag["four_legs_separated"]:
                        # Retry once with a higher octree_resolution (if supported) & alternate seed
                        retry_reason = (
                            f"attempt1 max_leg_islands={leg_diag['max_leg_islands']} < 4 "
                            f"({leg_diag['leg_band_island_counts']})"
                        )
                        rec["attempts"].append({"stage": "shape", "attempt": 1, "note": retry_reason})
                        metrics["failures"].append(f"wolf leg fusion detected on attempt 1: {retry_reason}")
                        log(f"[WOLF RETRY] {retry_reason}; retrying once...")
                        t_r0 = time.time()
                        torch.manual_seed(142)
                        call_kw: Dict[str, Any] = {"image": rgba_img}
                        if "octree_resolution" in shape_pipe_sig.parameters:
                            call_kw["octree_resolution"] = 384
                        if "num_inference_steps" in shape_pipe_sig.parameters:
                            call_kw["num_inference_steps"] = 50
                        retry_mesh = pipeline_shapegen(**call_kw)[0]
                        retry_dense = os.path.join(WORK_DIR, "wolf_shape_dense_retry.glb")
                        retry_dec = os.path.join(WORK_DIR, f"wolf_shape_{target_faces}_retry.obj")
                        retry_mesh.export(retry_dense)
                        r_shape_s = round(time.time() - t_r0, 2)
                        r_dense_faces = int(len(retry_mesh.faces))
                        r_dense_verts = int(len(retry_mesh.vertices))
                        del retry_mesh
                        gc.collect()
                        torch.cuda.empty_cache()

                        r_dec_info = decimate_mesh(retry_dense, retry_dec, target_faces)
                        leg_diag2 = check_wolf_leg_separation(retry_dec)
                        rec["wolf_leg_check_attempt2"] = leg_diag2
                        rec["attempts"].append({
                            "stage": "shape",
                            "attempt": 2,
                            "shape_s": r_shape_s,
                            "decimate_s": r_dec_info["decimate_s"],
                            "leg_check": leg_diag2,
                        })
                        log(f"[WOLF LEG CHECK] attempt2: {leg_diag2}")
                        if leg_diag2["max_leg_islands"] > leg_diag["max_leg_islands"]:
                            shutil.copy2(retry_dec, dec_obj_path)
                            shutil.copy2(retry_dense, dense_raw_glb)
                            rec.update({
                                "shape_s": r_shape_s,
                                "dense_faces": r_dense_faces,
                                "dense_verts": r_dense_verts,
                                **r_dec_info,
                                "wolf_leg_check_selected": "attempt2",
                                "wolf_leg_check": leg_diag2,
                            })
                        else:
                            rec["wolf_leg_check_selected"] = "attempt1"
                            rec["wolf_leg_check"] = leg_diag
                    else:
                        rec["wolf_leg_check_selected"] = "attempt1"
                        rec["wolf_leg_check"] = leg_diag

                if name == "slime":
                    import trimesh
                    _sm = trimesh.load(dec_obj_path, force="mesh")
                    _sp = _sm.bounds[1] - _sm.bounds[0]
                    _max_zw = float(_sp[2] / max(_sp[0], 1e-6))
                    _max_zh = float(_sp[2] / max(_sp[1], 1e-6))
                    log(f"[SLIME SHAPE CHECK] attempt1 spans_xyz={[round(float(x),4) for x in _sp]} depth/w={_max_zw:.3f} depth/h={_max_zh:.3f}")
                    rec["slime_shape_check_attempt1"] = {"spans_xyz": [round(float(x),4) for x in _sp], "depth_to_width": round(_max_zw,3), "depth_to_height": round(_max_zh,3)}
                    if _max_zw > 1.25 or _max_zh > 1.35:
                        log("[SLIME RETRY] Elongated Z detected; retrying with slime_front_ortho.png + seed=2048...")
                        ortho_p = os.path.join(input_dir, "slime_front_ortho.png")
                        ortho_img = prepare_clean_rgba(ortho_p, os.path.join(WORK_DIR, "slime_ortho_rgba.png"))["rgba"]
                        torch.manual_seed(2048)
                        kw2 = {"image": ortho_img}
                        if "octree_resolution" in shape_pipe_sig.parameters:
                            kw2["octree_resolution"] = 384
                        if "num_inference_steps" in shape_pipe_sig.parameters:
                            kw2["num_inference_steps"] = 50
                        _m2 = pipeline_shapegen(**kw2)[0]
                        _d2 = os.path.join(WORK_DIR, "slime_dense_retry.glb")
                        _o2 = os.path.join(WORK_DIR, f"slime_shape_{target_faces}_retry.obj")
                        _m2.export(_d2)
                        del _m2
                        gc.collect()
                        torch.cuda.empty_cache()
                        decimate_mesh(_d2, _o2, target_faces)
                        _sm2 = trimesh.load(_o2, force="mesh")
                        _sp2 = _sm2.bounds[1] - _sm2.bounds[0]
                        _r2 = max(float(_sp2[2] / max(_sp2[0], 1e-6)), float(_sp2[2] / max(_sp2[1], 1e-6)))
                        _r1 = max(_max_zw, _max_zh)
                        log(f"[SLIME SHAPE CHECK] attempt2 spans_xyz={[round(float(x),4) for x in _sp2]} ratio={_r2:.3f}")
                        rec["slime_shape_check_attempt2"] = {"spans_xyz": [round(float(x),4) for x in _sp2], "ratio": round(_r2,3)}
                        if _r2 < _r1:
                            shutil.copy2(_o2, dec_obj_path)
                            _sm, _sp = _sm2, _sp2
                            rgba_path = os.path.join(WORK_DIR, "slime_ortho_rgba.png")
                        if float(_sp[2] / max(_sp[0], 1e-6)) > 1.25:
                            target_z = float(_sp[0]) * 0.96
                            z_scale = target_z / max(float(_sp[2]), 1e-6)
                            zc = 0.5 * float(_sm.bounds[0][2] + _sm.bounds[1][2])
                            _v = _sm.vertices.copy()
                            _v[:, 2] = (_v[:, 2] - zc) * z_scale
                            _sm.vertices = _v
                            _sm.export(dec_obj_path)
                            rec["slime_z_normalized_before_paint"] = round(z_scale, 4)
                            log(f"[SLIME GUARD] Normalized Z span * {z_scale:.4f} -> plump circular base before Stage 2 paint")
                save_metrics(metrics)
            except Exception as exc:
                err_msg = f"Stage1 {name} failed: {repr(exc)}"
                log(err_msg)
                traceback.print_exc()
                rec["shape_status"] = "failed"
                rec["shape_error"] = err_msg
                rec["status"] = "failed"
                metrics["failures"].append(err_msg)
                gc.collect()
                torch.cuda.empty_cache()
                save_metrics(metrics)

        # Unload ShapeGen pipeline and clear VRAM before Stage 2
        del pipeline_shapegen
        gc.collect()
        torch.cuda.empty_cache()
        if torch.cuda.is_available():
            free_gb = round(torch.cuda.mem_get_info()[0] / (1024**3), 2)
            log(f"Unloaded shape pipeline; free CUDA VRAM: {free_gb} GB")

    # =========================================================================
    # STAGE 2: Single-load Hunyuan3DPaintPipeline (4096 -> 2048x2048 native PBR)
    # =========================================================================
    pending_paint = []
    for a in ASSETS:
        name = a["name"]
        dec_obj_path = os.path.join(WORK_DIR, f"{name}_shape_{a['target_faces']}.obj")
        out_glb_path = os.path.join(OUT_DIR, f"hunyuan21_{name}_2048_raw.glb")
        if not os.path.exists(dec_obj_path):
            log(f"[STAGE2 SKIP] {name}: missing decimated shape {dec_obj_path}")
            continue
        if os.path.exists(out_glb_path) and os.path.getsize(out_glb_path) > 100_000:
            try:
                info = inspect_glb_payload(out_glb_path)
                if info["has_2048x2048"] and not info["external_uris"]:
                    rec = assets_metrics[name]
                    rec.update(info)
                    rec["textured"] = True
                    rec["paint_status"] = "ok"
                    rec["status"] = "ok"
                    log(f"[STAGE2 SKIP] {name}: reusing valid {out_glb_path} ({info['final_glb_faces']} tris)")
                    continue
            except Exception as exc:
                log(f"[STAGE2] existing {out_glb_path} invalid ({exc}); regenerating")
        pending_paint.append(a)

    if pending_paint:
        log(f"Loading Hunyuan3DPaintPipeline ONCE for {len(pending_paint)} model(s)...")
        t_pload = time.time()
        conf = Hunyuan3DPaintConfig(max_num_view=6, resolution=512)
        conf.render_size = 2048
        # MeshRender.save_mesh(..., downsample=True) divides texture_size by 2 -> 4096 // 2 = 2048x2048
        conf.texture_size = 4096
        conf.realesrgan_ckpt_path = "hy3dpaint/ckpt/RealESRGAN_x4plus.pth"
        conf.multiview_cfg_path = "hy3dpaint/cfgs/hunyuan-paint-pbr.yaml"
        conf.custom_pipeline = "hy3dpaint/hunyuanpaintpbr"

        paint_pipeline = Hunyuan3DPaintPipeline(conf)
        metrics["timings_s"]["paint_pipeline_load_s"] = round(time.time() - t_pload, 2)
        log(f"Paint pipeline loaded in {metrics['timings_s']['paint_pipeline_load_s']}s")
        save_metrics(metrics)

        for a in pending_paint:
            name = a["name"]
            rgba_path = os.path.join(WORK_DIR, f"{name}_front_rgba.png")
            dec_obj_path = os.path.join(WORK_DIR, f"{name}_shape_{a['target_faces']}.obj")
            out_obj_path = os.path.join(OUT_DIR, f"hunyuan21_{name}_2048_raw.obj")
            out_glb_path = out_obj_path.replace(".obj", ".glb")
            rec = assets_metrics[name]

            for attempt in (1, 2):
                t_paint0 = time.time()
                try:
                    paint_pipeline(
                        mesh_path=dec_obj_path,
                        image_path=rgba_path,
                        output_mesh_path=out_obj_path,
                        use_remesh=False,
                        save_glb=True,
                    )
                    paint_s = round(time.time() - t_paint0, 2)
                    assert os.path.exists(out_glb_path), f"Missing output GLB: {out_glb_path}"
                    info = inspect_glb_payload(out_glb_path)
                    rec.update(info)
                    rec["paint_s"] = paint_s
                    rec["textured"] = len(info["texture"]) > 0
                    rec["paint_status"] = "ok"
                    rec["status"] = "ok" if info["has_2048x2048"] else "warning_non_2048"
                    log(
                        f"[STAGE2] {name}: paint_s={paint_s}s | faces={info['final_glb_faces']} | "
                        f"bytes={info['file_bytes']} | tex={info['texture']}"
                    )
                    gc.collect()
                    torch.cuda.empty_cache()
                    save_metrics(metrics)
                    break
                except Exception as exc:
                    err_msg = f"Stage2 {name} attempt {attempt} failed: {repr(exc)}"
                    log(err_msg)
                    traceback.print_exc()
                    metrics["failures"].append(err_msg)
                    rec["attempts"].append({"stage": "paint", "attempt": attempt, "error": repr(exc)})
                    gc.collect()
                    torch.cuda.empty_cache()
                    if attempt == 2:
                        rec["paint_status"] = "failed"
                        rec["paint_error"] = err_msg
                        rec["status"] = "failed"
                    save_metrics(metrics)

        del paint_pipeline
        gc.collect()
        torch.cuda.empty_cache()

    ok_count = sum(1 for a in ASSETS if assets_metrics.get(a["name"], {}).get("status") == "ok")
    metrics["completed_count"] = ok_count
    metrics["total_count"] = len(ASSETS)
    metrics["status"] = "ok" if ok_count == len(ASSETS) else "partial"
    save_metrics(metrics)
    log(f"Worker finished: {ok_count}/{len(ASSETS)} models status=ok")


def main() -> None:
    if "--worker" in sys.argv:
        run_worker_payload()
        return

    t_all0 = time.time()
    os.makedirs(WORK_DIR, exist_ok=True)
    os.makedirs(OUT_DIR, exist_ok=True)

    # Preserve existing metrics checkpoint if resuming
    if os.path.exists(METRICS_FILE):
        try:
            metrics = json.load(open(METRICS_FILE, "r", encoding="utf-8"))
            log(f"Resuming from existing metrics checkpoint: {METRICS_FILE}")
        except Exception:
            metrics = {}
    else:
        metrics = {}

    metrics.setdefault("engine", "Hunyuan3D-2.1 (Python 3.10 /content/hy310 native hy3dpaint)")
    metrics.setdefault("blender_2d_projection_used", False)
    metrics.setdefault("manual_steps", 0)
    metrics.setdefault("failures", [])
    metrics.setdefault("timings_s", {})
    metrics.setdefault("assets", {})
    metrics["status"] = "running"

    try:
        ensure_system_and_repo(metrics)
        save_metrics(metrics)

        run_cmd([VENV_PY, os.path.abspath(__file__), "--worker"], cwd=REPO_DIR)

        metrics = json.load(open(METRICS_FILE, "r", encoding="utf-8"))
        metrics["timings_s"]["total_batch_s"] = round(time.time() - t_all0, 2)
        metrics["failure_count"] = len(metrics.get("failures", []))
        save_metrics(metrics)

        # Package ONLY the 8 final .glb files + metrics JSON for fast, reliable download
        with zipfile.ZipFile(OUT_ZIP, "w", compression=zipfile.ZIP_DEFLATED) as zf:
            for a in ASSETS:
                glb_name = f"hunyuan21_{a['name']}_2048_raw.glb"
                glb_path = os.path.join(OUT_DIR, glb_name)
                if os.path.isfile(glb_path):
                    zf.write(glb_path, arcname=glb_name)
            if os.path.isfile(METRICS_FILE):
                zf.write(METRICS_FILE, arcname=os.path.basename(METRICS_FILE))

        zip_bytes = os.path.getsize(OUT_ZIP)
        zip_sha = sha256_file(OUT_ZIP)
        metrics["zip_path"] = OUT_ZIP
        metrics["zip_bytes"] = int(zip_bytes)
        metrics["zip_sha256"] = zip_sha
        save_metrics(metrics)
        log(f"PACKAGED {OUT_ZIP} ({zip_bytes} bytes, sha256={zip_sha}) | total_batch_s={metrics['timings_s']['total_batch_s']}")
    except Exception as exc:
        metrics["status"] = "failed"
        metrics["error"] = repr(exc)
        metrics["failures"].append(repr(exc))
        metrics["failure_count"] = len(metrics["failures"])
        metrics["timings_s"]["total_batch_s"] = round(time.time() - t_all0, 2)
        save_metrics(metrics)
        raise


if __name__ == "__main__":
    main()
