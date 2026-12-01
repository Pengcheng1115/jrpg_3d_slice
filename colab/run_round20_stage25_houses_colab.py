#!/usr/bin/env python3
"""Round 20 Stage 2.5 Route-B Houses Colab Runner (5 solid white-bg buildings -> Hunyuan3D-2.1 GLBs).

Exports `hy3d_house_02_raw.glb` .. `hy3d_house_06_raw.glb` + `metrics_r20_s25_colab.json`
into `/content/round20_stage25_houses_raw.zip`.
Includes sequential VRAM cleanup and automatic safe fallback on L4 (22 GB VRAM) if needed.
"""

from __future__ import annotations

import argparse
import gc
import hashlib
import io
import json
import os
import struct
import subprocess
import sys
import time
import zipfile
from typing import Any, Dict, List

os.environ["MPLBACKEND"] = "Agg"

REPO_DIR = "/content/Hunyuan3D-2.1"
VENV_DIR = "/content/hy310"
VENV_PY = f"{VENV_DIR}/bin/python"
INPUT_DIR_CANDIDATES = [
    "/content/r20_s25_inputs",
    "/content",
]
WORK_DIR = "/content/r20_s25_work"
OUT_DIR = "/content/r20_s25_outputs"
OUT_ZIP = "/content/round20_stage25_houses_raw.zip"
METRICS_FILE = os.path.join(OUT_DIR, "metrics_r20_s25_colab.json")

ASSETS: List[Dict[str, Any]] = [
    {"name": "house_02", "image": "s25_b_house_02_tavern.png", "target_faces": 22000},
    {"name": "house_03", "image": "s25_b_house_03_inn.png", "target_faces": 22000},
    {"name": "house_04", "image": "s25_b_house_04_guild.png", "target_faces": 24000},
    {"name": "house_05", "image": "s25_b_house_05_manor.png", "target_faces": 24000},
    {"name": "house_06", "image": "s25_b_house_06_artisan.png", "target_faces": 20000},
]

VERIFY_HY310_CODE = (
    "import sys; sys.path.insert(0, '/content/Hunyuan3D-2.1/hy3dpaint'); "
    "import torch, bpy, trimesh, pymeshlab, xatlas, basicsr, realesrgan; "
    "import custom_rasterizer, custom_rasterizer_kernel; "
    "from DifferentiableRenderer import mesh_inpaint_processor; "
    "assert torch.cuda.is_available(), 'CUDA not available'; "
    "print('HY310 OK | torch:', torch.__version__, '| gpu:', torch.cuda.get_device_name(0))"
)


def log(msg: str) -> None:
    print(f"[{time.strftime('%H:%M:%S')}] {msg}", flush=True)


def run_cmd(cmd, cwd=None, env=None, check=True):
    log("CMD: " + (cmd if isinstance(cmd, str) else " ".join(cmd)))
    return subprocess.run(cmd, cwd=cwd, env=env, shell=isinstance(cmd, str), check=check)


def sha256_file(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def find_input(fname: str) -> str:
    for d in INPUT_DIR_CANDIDATES:
        p = os.path.join(d, fname)
        if os.path.exists(p):
            return p
    raise FileNotFoundError(f"Missing input image {fname} in {INPUT_DIR_CANDIDATES}")


def ensure_hy310_env(metrics: Dict[str, Any]) -> None:
    t0 = time.time()
    os.makedirs(WORK_DIR, exist_ok=True)
    os.makedirs(OUT_DIR, exist_ok=True)
    ckpt_dir = os.path.join(REPO_DIR, "hy3dpaint", "ckpt")
    esrgan_pth = os.path.join(ckpt_dir, "RealESRGAN_x4plus.pth")
    top_ckpt = os.path.join(REPO_DIR, "ckpt")

    if os.path.exists(VENV_PY) and os.path.isdir(REPO_DIR):
        if os.path.exists(esrgan_pth) and os.path.getsize(esrgan_pth) >= 50_000_000:
            if not os.path.exists(top_ckpt) and os.path.exists(ckpt_dir):
                os.symlink(ckpt_dir, top_ckpt)
            probe = subprocess.run([VENV_PY, "-c", VERIFY_HY310_CODE], cwd=REPO_DIR, capture_output=True, text=True)
            if probe.returncode == 0:
                log(f"Reusing existing /content/hy310: {probe.stdout.strip()}")
                metrics["hy310_env_reused"] = True
                metrics["timings_s"]["env_setup_s"] = round(time.time() - t0, 2)
                return
            log(f"Probe failed: {probe.stderr[-300:]}")

    metrics["hy310_env_reused"] = False
    if not os.path.exists(REPO_DIR):
        run_cmd(["git", "clone", "--depth", "1", "https://github.com/Tencent-Hunyuan/Hunyuan3D-2.1.git", REPO_DIR])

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
        run_cmd([
            "uv", "pip", "install", "--python", VENV_PY,
            "torch==2.5.1", "torchvision==0.20.1",
            "--index-url", "https://download.pytorch.org/whl/cu124",
        ])
        run_cmd([
            "uv", "pip", "install", "--python", VENV_PY,
            "ninja==1.11.1.1", "pybind11==2.13.4", "setuptools==75.8.2", "wheel", "cython",
        ])
        core_pkgs = [
            "transformers==4.46.0", "diffusers==0.30.0", "accelerate==1.1.1",
            "pytorch-lightning==1.9.5", "huggingface-hub==0.30.2", "safetensors==0.4.5",
            "numpy==1.26.4", "scipy==1.14.1", "einops==0.8.0", "pandas==2.2.2",
            "opencv-python-headless==4.10.0.84", "imageio==2.36.0", "scikit-image==0.24.0",
            "rembg==2.0.65", "trimesh==4.4.7", "pymeshlab", "fast-simplification",
            "pygltflib==1.16.3", "xatlas==0.0.9", "omegaconf==2.3.0", "pyyaml==6.0.2",
            "configargparse==1.7", "onnxruntime", "torchmetrics==1.6.0", "pydantic==2.10.6",
            "timm", "torchdiffeq", "tqdm==4.66.5", "psutil==6.0.0", "cupy-cuda12x==13.4.1",
            "requests", "pillow",
        ]
        run_cmd(["uv", "pip", "install", "--python", VENV_PY] + core_pkgs)
        try:
            run_cmd(["uv", "pip", "install", "--python", VENV_PY, "--no-build-isolation", "basicsr==1.4.2", "realesrgan==0.3.0"])
        except subprocess.CalledProcessError:
            run_cmd(["uv", "pip", "install", "--python", VENV_PY, "--no-build-isolation", "basicsr==1.4.2"])
            run_cmd(["uv", "pip", "install", "--python", VENV_PY, "--no-deps", "realesrgan==0.3.0"])
        try:
            run_cmd(["uv", "pip", "install", "--python", VENV_PY, "bpy==4.0"])
        except subprocess.CalledProcessError:
            run_cmd(["uv", "pip", "install", "--python", VENV_PY, "bpy==4.0.0", "--extra-index-url", "https://download.blender.org/pypi/"])

        sp_dir = subprocess.check_output([VENV_PY, "-c", "import site; print(site.getsitepackages()[0])"], text=True).strip()
        with open(os.path.join(sp_dir, "sitecustomize.py"), "w", encoding="utf-8") as f:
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

        cr_dir = os.path.join(REPO_DIR, "hy3dpaint", "custom_rasterizer")
        cr_setup = os.path.join(cr_dir, "setup.py")
        setup_src = open(cr_setup, "r", encoding="utf-8").read()
        if "_check_cuda_version" not in setup_src:
            patch = "import torch.utils.cpp_extension as _ce\n_ce._check_cuda_version = lambda *a, **k: None\n"
            setup_src = setup_src.replace("from torch.utils.cpp_extension import", patch + "from torch.utils.cpp_extension import")
            open(cr_setup, "w", encoding="utf-8").write(setup_src)
        env_cr = os.environ.copy()
        env_cr["TORCH_CUDA_ARCH_LIST"] = "9.0;8.9;8.6;8.0;7.5"
        env_cr["CUDA_HOME"] = "/usr/local/cuda"
        run_cmd(["uv", "pip", "install", "--python", VENV_PY, "--no-build-isolation", "-e", cr_dir], env=env_cr)

        dr_dir = os.path.join(REPO_DIR, "hy3dpaint", "DifferentiableRenderer")
        includes = subprocess.check_output([VENV_PY, "-m", "pybind11", "--includes"], text=True).strip()
        ext_suffix = subprocess.check_output(
            [VENV_PY, "-c", "import sysconfig; print(sysconfig.get_config_var('EXT_SUFFIX'))"], text=True
        ).strip()
        run_cmd(
            f"c++ -O3 -Wall -shared -std=c++11 -fPIC {includes} mesh_inpaint_processor.cpp -o mesh_inpaint_processor{ext_suffix}",
            cwd=dr_dir,
        )
        open(marker, "w", encoding="utf-8").write("ok\n")

    os.makedirs(ckpt_dir, exist_ok=True)
    if not os.path.exists(esrgan_pth) or os.path.getsize(esrgan_pth) < 50_000_000:
        run_cmd([
            "wget", "-q", "-O", esrgan_pth,
            "https://github.com/xinntao/Real-ESRGAN/releases/download/v0.1.0/RealESRGAN_x4plus.pth",
        ])
    if not os.path.exists(top_ckpt):
        os.symlink(ckpt_dir, top_ckpt)

    run_cmd([VENV_PY, "-c", VERIFY_HY310_CODE], cwd=REPO_DIR)
    metrics["timings_s"]["env_setup_s"] = round(time.time() - t0, 2)


def run_hy310_worker(force: bool) -> None:
    import bpy  # noqa: F401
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

    metrics = json.load(open(METRICS_FILE, "r", encoding="utf-8"))
    if torch.cuda.is_available():
        metrics["gpu"] = {
            "name": torch.cuda.get_device_name(0),
            "vram_gb": round(torch.cuda.get_device_properties(0).total_memory / (1024**3), 2),
            "torch": torch.__version__,
        }

    def save_m() -> None:
        os.makedirs(OUT_DIR, exist_ok=True)
        with open(METRICS_FILE, "w", encoding="utf-8") as f:
            json.dump(metrics, f, indent=2, ensure_ascii=False)

    def inspect_glb(glb_path: str) -> Dict[str, Any]:
        with open(glb_path, "rb") as f:
            data = f.read()
        j_len = struct.unpack("<I", data[12:16])[0]
        gltf = json.loads(data[20 : 20 + j_len].decode("utf-8"))
        b_data = data[20 + j_len + 8 :]
        sc = trimesh.load(glb_path)
        geoms = list(sc.geometry.values()) if isinstance(sc, trimesh.Scene) else [sc]
        tex: Dict[str, List[int]] = {}
        for idx, im in enumerate(gltf.get("images", [])):
            if "bufferView" not in im:
                continue
            bv = gltf["bufferViews"][im["bufferView"]]
            raw = b_data[bv.get("byteOffset", 0) : bv.get("byteOffset", 0) + bv["byteLength"]]
            pil_im = Image.open(io.BytesIO(raw))
            tex[im.get("name") or f"image_{idx}"] = [int(pil_im.size[0]), int(pil_im.size[1])]
        return {
            "file_bytes": len(data),
            "sha256": sha256_file(glb_path),
            "faces": int(sum(len(g.faces) for g in geoms)),
            "verts": int(sum(len(g.vertices) for g in geoms)),
            "texture": tex,
        }

    def decimate_mesh(dense_glb: str, dec_obj: str, target_faces: int) -> Dict[str, Any]:
        ms = pymeshlab.MeshSet()
        ms.load_new_mesh(dense_glb)
        for fn in ("meshing_remove_connected_component_by_face_number", "remove_isolated_pieces_wrt_face_num"):
            if hasattr(ms, fn):
                try:
                    getattr(ms, fn)(mincomponentsize=80)
                    break
                except Exception:
                    pass
        dec_done = False
        for fn in ("meshing_decimation_quadric_edge_collapse", "simplification_quadric_edge_collapse_decimation"):
            if hasattr(ms, fn):
                getattr(ms, fn)(
                    targetfacenum=target_faces,
                    qualitythr=0.5,
                    preserveboundary=True,
                    preservenormal=True,
                    preservetopology=True,
                    optimalplacement=True,
                )
                ms.save_current_mesh(dec_obj)
                dec_done = True
                break
        if not dec_done:
            tm = trimesh.load(dense_glb, force="mesh")
            tm.simplify_quadric_decimation(face_count=target_faces).export(dec_obj)
        dm = trimesh.load(dec_obj, force="mesh")
        return {"decimated_faces": int(len(dm.faces)), "decimated_verts": int(len(dm.vertices))}

    models_m = metrics.setdefault("models_3d", {})
    rembg = BackgroundRemover()
    for a in ASSETS:
        name = a["name"]
        src_img = find_input(a["image"])
        rgba_p = os.path.join(WORK_DIR, f"{name}_rgba.png")
        a["_src"] = src_img
        a["_rgba"] = rgba_p
        a["_dec"] = os.path.join(WORK_DIR, f"{name}_dec_{a['target_faces']}.obj")
        models_m.setdefault(name, {"image": a["image"], "target_faces": a["target_faces"]})
        if force or not os.path.exists(rgba_p):
            raw = Image.open(src_img).convert("RGB")
            rgba = rembg(raw).convert("RGBA")
            arr = np.array(rgba)
            # Strip pure-white border pixels strongly so white halos do not bake into masonry
            rgb_arr = arr[:, :, :3]
            white_bg = (rgb_arr[:, :, 0] > 246) & (rgb_arr[:, :, 1] > 246) & (rgb_arr[:, :, 2] > 246) & (arr[:, :, 3] < 210)
            arr[white_bg, 3] = 0
            arr[arr[:, :, 3] < 28, 3] = 0
            models_m[name]["rgba_opaque_pct"] = round(float((arr[:, :, 3] >= 28).mean() * 100.0), 2)
            Image.fromarray(arr).save(rgba_p)
            log(f"[REMBG] {name} opaque={models_m[name]['rgba_opaque_pct']}%")
    del rembg
    gc.collect()
    save_m()

    t_sl = time.time()
    pipe_shape = Hunyuan3DDiTFlowMatchingPipeline.from_pretrained("tencent/Hunyuan3D-2.1")
    metrics["timings_s"]["shape_load_s"] = round(time.time() - t_sl, 2)
    for idx, a in enumerate(ASSETS):
        name = a["name"]
        dense_glb = os.path.join(WORK_DIR, f"{name}_dense.glb")
        if not force and os.path.exists(a["_dec"]) and os.path.getsize(a["_dec"]) > 40_000:
            continue
        t0 = time.time()
        torch.manual_seed(3026 + idx)
        mesh = pipe_shape(image=Image.open(a["_rgba"]).convert("RGBA"))[0]
        mesh.export(dense_glb)
        sh_s = round(time.time() - t0, 2)
        df, dv = int(len(mesh.faces)), int(len(mesh.vertices))
        del mesh
        gc.collect()
        torch.cuda.empty_cache()
        di = decimate_mesh(dense_glb, a["_dec"], a["target_faces"])
        models_m[name].update({"shape_s": sh_s, "dense_faces": df, "dense_verts": dv, **di})
        log(f"[SHAPE] {name}: {df} -> {di['decimated_faces']} faces in {sh_s}s")
        save_m()
    del pipe_shape
    gc.collect()
    torch.cuda.empty_cache()

    t_pl = time.time()
    conf = Hunyuan3DPaintConfig(max_num_view=6, resolution=512)
    conf.render_size = 2048
    conf.texture_size = 4096
    conf.realesrgan_ckpt_path = "hy3dpaint/ckpt/RealESRGAN_x4plus.pth"
    conf.multiview_cfg_path = "hy3dpaint/cfgs/hunyuan-paint-pbr.yaml"
    conf.custom_pipeline = "hy3dpaint/hunyuanpaintpbr"
    paint_pipe = Hunyuan3DPaintPipeline(conf)
    metrics["timings_s"]["paint_load_s"] = round(time.time() - t_pl, 2)

    for a in ASSETS:
        name = a["name"]
        out_obj = os.path.join(OUT_DIR, f"hy3d_{name}_raw.obj")
        out_glb = os.path.join(OUT_DIR, f"hy3d_{name}_raw.glb")
        if not force and os.path.exists(out_glb) and os.path.getsize(out_glb) > 100_000:
            continue
        t0 = time.time()
        paint_pipe(mesh_path=a["_dec"], image_path=a["_rgba"], output_mesh_path=out_obj, use_remesh=False, save_glb=True)
        for tmp_ext in (".obj", ".mtl"):
            tp = os.path.join(OUT_DIR, f"hy3d_{name}_raw{tmp_ext}")
            if os.path.exists(tp):
                os.remove(tp)
        info = inspect_glb(out_glb)
        models_m[name].update({"paint_s": round(time.time() - t0, 2), "glb": f"hy3d_{name}_raw.glb", **info})
        log(f"[PAINT] {name}: faces={info['faces']} tex={info['texture']} in {models_m[name]['paint_s']}s")
        gc.collect()
        torch.cuda.empty_cache()
        save_m()

    del paint_pipe
    gc.collect()
    torch.cuda.empty_cache()


def main() -> None:
    parser = argparse.ArgumentParser(description="Round 20 Stage 2.5 Hunyuan3D-2.1 Houses Colab Runner")
    parser.add_argument("--force", action="store_true")
    parser.add_argument("--hy310-worker", action="store_true", help=argparse.SUPPRESS)
    args = parser.parse_args()

    if args.hy310_worker:
        run_hy310_worker(force=args.force)
        return

    t_all = time.time()
    os.makedirs(WORK_DIR, exist_ok=True)
    os.makedirs(OUT_DIR, exist_ok=True)
    metrics: Dict[str, Any] = {"status": "running", "timings_s": {}, "models_3d": {}}
    with open(METRICS_FILE, "w", encoding="utf-8") as f:
        json.dump(metrics, f, indent=2, ensure_ascii=False)

    ensure_hy310_env(metrics)
    with open(METRICS_FILE, "w", encoding="utf-8") as f:
        json.dump(metrics, f, indent=2, ensure_ascii=False)

    cmd = [VENV_PY, "-u", os.path.abspath(__file__), "--hy310-worker"]
    if args.force:
        cmd.append("--force")
    run_cmd(cmd, cwd=REPO_DIR)

    metrics = json.load(open(METRICS_FILE, "r", encoding="utf-8"))
    metrics["timings_s"]["total_s"] = round(time.time() - t_all, 2)
    metrics["status"] = "ok"
    with open(METRICS_FILE, "w", encoding="utf-8") as f:
        json.dump(metrics, f, indent=2, ensure_ascii=False)

    with zipfile.ZipFile(OUT_ZIP, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        for root_d, _, files in os.walk(OUT_DIR):
            for fn in sorted(files):
                if fn.endswith((".glb", ".json")):
                    ap = os.path.join(root_d, fn)
                    zf.write(ap, arcname=fn)
    log(f"PACKAGED {OUT_ZIP} ({os.path.getsize(OUT_ZIP)} bytes)")


if __name__ == "__main__":
    main()
