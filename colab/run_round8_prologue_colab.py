#!/usr/bin/env python3
"""Round 8 Prologue Colab Batch Generator (CGs + 17 Portraits + 2 Concept Refs + 2 Hunyuan3D-2.1 GLBs).

Runs in Google Colab GPU (L4 / A100 / T4 / G4):
  Phase A (outer Colab Python):
    1. Auto-detect HF_TOKEN & model access:
       - If black-forest-labs/FLUX.1-dev or black-forest-labs/FLUX.1-schnell is accessible (and VRAM >= 20GB),
         use FluxPipeline / FluxImg2ImgPipeline (bfloat16 + cpu offload when < 32GB).
       - Otherwise seamlessly use non-gated cagliostrolab/animagine-xl-3.1 + madebyollin/sdxl-vae-fp16-fix.
    2. Generate 6 Prologue Event CGs at 1344x768 (16:9) -> cgs_raw/cg_p0_01..06.png.
    3. Generate 11 derived 512x512 portraits (aren_5,6,7; baron_5,6,7; lina_5,6,7; mia_7; morris_6)
       anchored via img2img to existing *_0.png portraits in /content/round8_inputs.
    4. Generate kai_0 (512x512) first, then derive kai_{1,2,3,5,6} anchored to kai_0.
    5. Generate empty-handed symmetric A-pose 3-head chibi concept refs (1024x1024 pure #FFFFFF bg):
       - concepts/kai_front.png
       - concepts/ranger_captain_front.png
       with automated symmetry / cavity / rib-exposure candidate selection before 3D generation.
    6. Unload diffusion pipeline and clear CUDA VRAM completely.

  Phase B (dedicated Python 3.10 /content/hy310):
    - Reuse or build /content/hy310 + /content/Hunyuan3D-2.1 (matching Round 4 Part 2 exact env).
    - Run Hunyuan3DDiTFlowMatchingPipeline + pymeshlab decimation (17,200 faces) +
      Hunyuan3DPaintPipeline (4096 -> 2048x2048 native PBR) for `kai` and `ranger_captain`.
    - Export models_raw/hunyuan21_kai_2048_raw.glb and models_raw/hunyuan21_ranger_captain_2048_raw.glb.
    - Package everything + metrics_round8_colab.json into /content/round8_ai_outputs.zip.
"""

from __future__ import annotations

import argparse
import gc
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
from typing import Any, Dict, List, Optional, Tuple

REPO_DIR = "/content/Hunyuan3D-2.1"
VENV_DIR = "/content/hy310"
VENV_PY = f"{VENV_DIR}/bin/python"
INPUT_DIR_CANDIDATES = [
    "/content/round8_inputs",
    "/content/round8_prologue_inputs",
    "/content",
]
WORK_DIR = "/content/round8_work"
OUT_DIR = "/content/round8_ai_outputs"
OUT_ZIP = "/content/round8_ai_outputs.zip"
METRICS_FILE = os.path.join(OUT_DIR, "metrics_round8_colab.json")

CG_OUT_DIR = os.path.join(OUT_DIR, "cgs_raw")
PORTRAIT_OUT_DIR = os.path.join(OUT_DIR, "portraits")
CONCEPT_OUT_DIR = os.path.join(OUT_DIR, "concepts")
MODEL_OUT_DIR = os.path.join(OUT_DIR, "models_raw")

# 6 Prologue Event CG specs (strictly <= 70 CLIP tokens so 100% fits in 1 SDXL chunk, Danbooru tag order)
CG_NEG_PROMPT = (
    "text, letters, words, watermark, signature, speech bubble, UI, HUD, "
    "3d render, photo, deformed hands, extra limbs, lowres, blurry"
)

CG_SPECS: List[Dict[str, Any]] = [
    {
        "id": "cg_p0_01_mia_charm",
        "seed": 8115,
        "init_strength": 0.55,
        "neg_extra": "fused hands, interlocking fingers, dark hair boy, brown hair boy, facing away, ugly hands",
        "prompt": (
            "1girl, 1boy, bakery counter interaction, brown double-bun girl in sky-blue dress apron pinning "
            "small wooden windmill charm onto spiky orange-brown-haired boy's silver armor collar, blue scarf, "
            "paper pastry bag with honey-cake and dark loaf on counter, warm stone oven light, anime visual novel CG"
        ),
    },
    {
        "id": "cg_p0_02_wind_resonance",
        "seed": 8215,
        "init_strength": 0.56,
        "neg_extra": (
            "dwarf, disembodied head, floating head, modern clothes, blue hair, white dress, "
            "full face helmet, closed visor, girl holding sword"
        ),
        "prompt": (
            "2boys, 1girl, 2monsters, dynamic wide battle, sunlit green meadow, bearded green knight fiery shield left, "
            "blonde twintail girl in red hooded cape holding wooden staff golden starlight beams, "
            "spiky orange-brown-haired boy silver armor swinging emerald wind crescent slash at slime and skeleton right, "
            "anime visual novel CG"
        ),
    },
    {
        "id": "cg_p0_03_rock_bread_slime",
        "seed": 8313,
        "neg_extra": "1girl, 1boy, human, chibi head, monster girl, face on slime",
        "prompt": (
            "no humans, slime, bread, indoor wooden watermill stone floor, a heavy dark-brown crusty loaf of bread "
            "sitting on top of a comically flattened blue-green slime puddle squashed flat like a pancake on stone floor, "
            "dust puff impact lines, warm lantern glow, timber beams, anime visual novel CG"
        ),
    },
    {
        "id": "cg_p0_04_orpheus_mural",
        "seed": 8414,
        "prompt": (
            "2boys, 1girl, dark indoor underground stone ruin wall, flickering torchlight, large ancient carved stone "
            "wall relief showing five tall vertical pipe-organ pipes side by side on mossy stone bricks, "
            "spiky brown-haired boy touching stone pedestal base with glowing teal light on chest, "
            "knight and blonde girl watching behind, anime visual novel CG"
        ),
    },
    {
        "id": "cg_p0_05_federal_gauge",
        "seed": 8519,
        "init_strength": 0.50,
        "neg_extra": "giant gears over dial, face, full body, needle over hand, red needle overlapping glove, lollipop",
        "prompt": (
            "no human face, hand focus close-up, weathered round brass pressure gauge dial with spiderweb cracked glass "
            "and red pointer needle inside dial, blank brass serial plate below dial, dark rusted cogwheels behind, "
            "steel gauntlet hand gripping outer right rim with soot rag, warm torchlight, anime visual novel CG"
        ),
    },
    {
        "id": "cg_p0_06_kai_lightning_ambush",
        "seed": 8619,
        "init_strength": 0.56,
        "neg_extra": "church, cathedral, stained glass, wizard, magic staff, sky, clouds, sunset, outdoor, gothic arch",
        "prompt": (
            "1boy, indoor dark circular underground stone mill shaft, dramatic low-angle upward view, rusted iron "
            "wall ladder left, dark iron catwalk bridge overhead, crouched hooded silver-haired scout with teal goggles "
            "aiming electric crossbow down, 3 glowing cyan lightning bolts stuck in cracked stone floor below, anime CG"
        ),
    },
]

# Derived 512x512 portrait specs (<= 68 CLIP tokens; expression keywords FIRST!)
DERIVED_PORTRAIT_SPECS: List[Dict[str, Any]] = [
    {
        "id": "aren_5", "anchor": "aren_3.png", "seed": 9115, "strength": 0.38,
        "guidance_scale": 7.5,
        "neg_extra": "open mouth, teeth, bared teeth, shouting, smile, smiling, grin",
        "desc": "1boy, determined fearless expression, intense furrowed brows, amber eyes forward, tightly closed firm lips, subtle glowing teal-gold collar light, spiky chestnut hair, silver armor, blue scarf",
    },
    {
        "id": "aren_6", "anchor": "aren_0.png", "seed": 9116, "strength": 0.48,
        "guidance_scale": 7.5,
        "neg_extra": "smile, smiling, grin, happy, open mouth, teeth, angry, scowl, shouting",
        "desc": "1boy, deep thoughtful contemplative expression, calm amber eyes glancing sideways left, slightly furrowed pensive brow, straight flat closed lips, spiky chestnut hair, silver armor, blue scarf",
    },
    {
        "id": "aren_7", "anchor": "aren_0.png", "seed": 9107, "strength": 0.46,
        "desc": "1boy, awkward embarrassed expression, sheepish wincing eyes, small blue anime sweatdrop on temple, nervous mouth, spiky chestnut hair, silver armor, blue scarf",
    },

    {
        "id": "baron_5", "anchor": "baron_3.png", "seed": 9215, "strength": 0.36,
        "guidance_scale": 7.5,
        "neg_extra": "open mouth, teeth, bared teeth, shouting, glowing eyes, floating droplets, smile",
        "desc": "1boy, bearded knight, stoic fearless determined expression, heavy stern furrowed brows, sharp brown eyes, closed firm lips in beard, open-face green steel helmet, thick brown beard, green gold armor",
    },
    {
        "id": "baron_6", "anchor": "baron_0.png", "seed": 9216, "strength": 0.48,
        "guidance_scale": 7.5,
        "neg_extra": "smile, smiling, grin, happy, open mouth, teeth, angry, scowl, shouting",
        "desc": "1boy, bearded knight, deep thoughtful brooding expression, narrowed eyes glancing sideways, grave furrowed brow, serious closed lips in thick beard, open-face green helmet, thick brown beard, green armor",
    },
    {
        "id": "baron_7", "anchor": "baron_0.png", "seed": 9207, "strength": 0.46,
        "desc": "1boy, bearded knight, deadpan awkward exasperated expression, sideways glance, small blue anime sweatdrop on temple, open-face helmet, thick brown beard, green armor",
    },

    {
        "id": "lina_5", "anchor": "lina_3.png", "seed": 9315, "strength": 0.36,
        "guidance_scale": 7.5,
        "neg_extra": "pouting, puffed cheeks, puffy cheeks, cute pout, smile, smiling, open mouth",
        "desc": "1girl, resolute noble determined expression, fierce unyielding blue eyes, sharp furrowed brows, firm closed lips, composed mature gaze, blonde high twintails, red ribbons, red cloak green clasp, white robe",
    },
    {
        "id": "lina_6", "anchor": "lina_0.png", "seed": 9316, "strength": 0.48,
        "guidance_scale": 7.5,
        "neg_extra": "smile, smiling, grin, happy, open mouth, teeth, angry, scowl",
        "desc": "1girl, thoughtful analytical pensive expression, blue eyes glancing aside, calm subtle pensive brow, straight flat closed mouth, blonde high twintails, red ribbons, red cloak green clasp, white robe",
    },
    {
        "id": "lina_7", "anchor": "lina_0.png", "seed": 9307, "strength": 0.46,
        "desc": "1girl, awkward flustered wry smile, sheepish blue eyes, small blue anime sweatdrop on temple, blonde high twintails, red ribbons, red cloak, white robe",
    },

    {
        "id": "mia_7", "anchor": "mia_0.png", "seed": 9417, "strength": 0.42,
        "guidance_scale": 7.5,
        "neg_extra": "broad grin, carefree laugh, angry",
        "desc": "1girl, awkward embarrassed flustered expression, sheepish amber eyes glancing aside, wavy nervous closed mouth, white flour smudge on cheek, small blue anime sweatdrop on temple, brown double buns, sky-blue dress, apricot apron",
    },

    {
        "id": "morris_6", "anchor": "morris_0.png", "seed": 9506, "strength": 0.44,
        "desc": "1boy, elderly mayor, deep thoughtful grave expression, furrowed brow, worried sideways glance, swept-back silver hair, white beard, blue eyes, green coat, cream cravat",
    },
]

PORTRAIT_STYLE_SUFFIX = (
    "2D cel-shaded anime bust portrait, clean dark lineart, #F3E6CA cream background, no text"
)
PORTRAIT_NEG = (
    "3d render, photorealistic, blurry, text, watermark, frame, border, "
    "multiple characters, extra fingers, dark background, complex background"
)

KAI_BASE_PROMPT = (
    "1boy, solo, upper body, anime bust portrait, wavy silver-white hair, teal brass goggles on hair, "
    "cool blue eyes, pure peach skin forehead, calm guarded expression, charcoal fur-trimmed hood collar, "
    "dark navy ranger cloak, 2D cel-shaded anime, clean dark lineart, cream background"
)
KAI_BASE_NEG = (
    "monochrome, greyscale, grey skin, blue skin, smudge on forehead, forehead bruise, "
    "brown hair, orange hair, knight armor, white pauldrons, dark background, sketch, text, watermark, frame, blurry"
)
KAI_PORTRAIT_NEG = f"{PORTRAIT_NEG}, monochrome, greyscale, grey skin, blue skin, smudge on forehead, forehead bruise, brown hair"

KAI_DERIVED_SPECS: List[Dict[str, Any]] = [
    {"id": "kai_1", "seed": 9611, "strength": 0.48, "guidance_scale": 7.5,
     "desc": "1boy, smug grin, crooked smirk, one eyebrow raised, teasing blue eyes, clean peach forehead, wavy silver-white hair, brass goggles on hair, charcoal fur hood collar, dark navy cloak"},
    {"id": "kai_2", "seed": 9612, "strength": 0.48, "guidance_scale": 7.5,
     "desc": "1boy, shocked wide eyes, open mouth, gasped startled expression, clean peach forehead, wavy silver-white hair, brass goggles on hair, charcoal fur hood collar, dark navy cloak"},
    {"id": "kai_3", "seed": 9613, "strength": 0.48, "guidance_scale": 7.5,
     "desc": "1boy, angry scowl, clenched teeth, glaring blue eyes, heavy furrowed brows, clean peach forehead, wavy silver-white hair, brass goggles on hair, charcoal fur hood collar, dark navy cloak"},
    {"id": "kai_5", "seed": 9615, "strength": 0.48, "guidance_scale": 7.5,
     "neg_extra": "smile, open mouth, shouting",
     "desc": "1boy, serious determined expression, intense narrowed blue eyes, firm closed lips, clean peach forehead, wavy silver-white hair, brass goggles on hair, charcoal fur hood collar, dark navy cloak"},
    {"id": "kai_6", "seed": 9616, "strength": 0.50, "guidance_scale": 7.5,
     "neg_extra": "smile, smiling, grin, angry, scowl, clenched teeth, shouting, open mouth, furrowed angry brows",
     "desc": "1boy, deep thoughtful pensive expression, cool blue eyes looking sideways right, subtle asymmetric pensive brow, straight flat closed mouth, clean peach forehead, wavy silver-white hair, brass goggles on hair, charcoal fur hood collar, dark navy cloak"},
]

CONCEPT_3D_SPECS: List[Dict[str, Any]] = [
    {
        "id": "kai_front",
        "anchor": "aren_front.png",
        "attempts": [
            {"seed": 7104, "strength": 0.58},
            {"seed": 7105, "strength": 0.62},
            {"seed": 7106, "strength": 0.54},
        ],
        "prompt": (
            "1boy, solo, chibi, full body, standing, front view, outstretched arms, a-pose, "
            "wavy silver-white hair, brass goggles on headwear, vibrant blue eyes, aqua eyes, peach skin, "
            "charcoal fur-trimmed hooded ranger mantle over shoulders, dark slate navy tunic, leather belt, brown boots, "
            "open bare hands, simple background, white background"
        ),
        "neg": (
            "yellow eyes, gold eyes, amber eyes, knight pauldrons, silver shoulder armor, white shoulder plates, "
            "brown hair, orange hair, weapon, crossbow, bow, sword, holding object, side view, close-up, cropped, shadow, grey background"
        ),
    },
    {
        "id": "ranger_captain_front",
        "anchor": "skeleton_warrior_front.png",
        "attempts": [
            {"seed": 7201, "strength": 0.62},
            {"seed": 7202, "strength": 0.66},
            {"seed": 7203, "strength": 0.58},
        ],
        "prompt": (
            "solo, chibi, full body, standing, front view, outstretched arms, a-pose, "
            "undead skeleton knight, skull head, hollow black eye sockets, dark green hooded ranger cloak, "
            "open tattered forest-green military coat revealing exposed ivory ribcage, bronze shoulder armor, "
            "bone hands, dark boots, simple background, white background"
        ),
        "neg": (
            "human skin, human face, loincloth, naked legs, closed chestplate hiding ribs, weapon, sword, "
            "shield, bow, holding object, side view, close-up, cropped, dark background"
        ),
    },
]

HY3D_ASSETS: List[Dict[str, Any]] = [
    {"name": "kai", "image": "kai_front.png", "category": "character", "target_faces": 17200},
    {"name": "ranger_captain", "image": "ranger_captain_front.png", "category": "monster", "target_faces": 17200},
]

VERIFY_HY310_CODE = (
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
    return subprocess.run(cmd, cwd=cwd, env=env, shell=isinstance(cmd, str), check=check)


def sha256_file(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def save_metrics(metrics: Dict[str, Any]) -> None:
    os.makedirs(os.path.dirname(METRICS_FILE), exist_ok=True)
    tmp_path = METRICS_FILE + ".tmp"
    with open(tmp_path, "w", encoding="utf-8") as f:
        json.dump(metrics, f, indent=2, ensure_ascii=False)
    os.replace(tmp_path, METRICS_FILE)


def resolve_input_dir() -> Optional[str]:
    for d in INPUT_DIR_CANDIDATES:
        if os.path.isdir(d) and os.path.exists(os.path.join(d, "aren_0.png")):
            return d
    return None


def get_hf_token() -> str:
    tok = os.environ.get("HF_TOKEN", "").strip()
    if tok:
        return tok
    try:
        from google.colab import userdata  # type: ignore

        val = userdata.get("HF_TOKEN")
        if val:
            return str(val).strip()
    except Exception:
        pass
    return ""


def ensure_outer_diffusion_deps() -> None:
    """Install/upgrade lightweight diffusers deps in Colab outer Python without touching /content/hy310."""
    required = {
        "diffusers": "diffusers>=0.31.0",
        "transformers": "transformers>=4.44.0",
        "accelerate": "accelerate>=0.34.0",
        "safetensors": "safetensors",
        "huggingface_hub": "huggingface_hub>=0.25.0",
        "sentencepiece": "sentencepiece",
        "google.protobuf": "protobuf",
        "peft": "peft",
    }
    to_install = []
    for mod, pkg in required.items():
        try:
            __import__(mod)
        except Exception:
            to_install.append(pkg)
    if to_install:
        log(f"Installing outer diffusion deps: {to_install}")
        run_cmd([sys.executable, "-m", "pip", "install", "-q", "--upgrade", *to_install])


def detect_diffusion_backend(hf_token: str, vram_gb: float) -> Dict[str, Any]:
    """Auto-detect FLUX.1-schnell / FLUX.1-dev access; fall back cleanly to animagine-xl-3.1."""
    import requests
    from huggingface_hub import HfApi

    api = HfApi()
    probes: List[Dict[str, Any]] = []
    if vram_gb >= 19.5:
        # Prefer FLUX.1-schnell on L4 (22GB, fast 4-step) or FLUX.1-dev on A100 (>=34GB) when accessible
        candidates = (
            ("black-forest-labs/FLUX.1-dev", "black-forest-labs/FLUX.1-schnell")
            if vram_gb >= 34.0
            else ("black-forest-labs/FLUX.1-schnell", "black-forest-labs/FLUX.1-dev")
        )
        for repo_id in candidates:
            try:
                tok = hf_token if hf_token else None
                info = api.model_info(repo_id, token=tok)
                gated = getattr(info, "gated", False)
                dl_url = f"https://huggingface.co/{repo_id}/resolve/main/model_index.json"
                headers = {"Authorization": f"Bearer {hf_token}"} if hf_token else {}
                r = requests.get(dl_url, headers=headers, timeout=15)
                probes.append({"repo": repo_id, "accessible": r.status_code == 200, "gated": gated, "index_http": int(r.status_code)})
                if r.status_code == 200:
                    return {
                        "backend": "flux",
                        "model_id": repo_id,
                        "is_schnell": "schnell" in repo_id.lower(),
                        "has_hf_token": bool(hf_token),
                        "probes": probes,
                    }
            except Exception as exc:
                probes.append({"repo": repo_id, "accessible": False, "error": repr(exc)[:200]})
    else:
        probes.append({"skipped_flux": f"vram_gb={vram_gb} < 19.5 (prefer SDXL animagine-xl-3.1 on T4/15GB)"})

    return {
        "backend": "animagine_sdxl",
        "model_id": "cagliostrolab/animagine-xl-3.1",
        "vae_id": "madebyollin/sdxl-vae-fp16-fix",
        "has_hf_token": bool(hf_token),
        "probes": probes,
    }


def score_3d_concept_candidate(asset_id: str, pil_img) -> Tuple[float, Dict[str, Any]]:
    """Score symmetry, upright height, clean white bg, and anatomy features for 3D concept refs."""
    import numpy as np
    from PIL import Image

    arr = np.asarray(pil_img.convert("RGB"), dtype=np.float32)
    h, w, _ = arr.shape
    min_c = arr.min(axis=2)
    fg = min_c < 240.0
    ys, xs = np.where(fg)
    if len(xs) < 1000:
        return -10.0, {"reason": "empty_fg"}

    y0, y1 = int(ys.min()), int(ys.max()) + 1
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    bh = y1 - y0
    bw = x1 - x0
    fill_ratio = float(fg.mean())
    height_frac = bh / float(h)

    # Border cleanliness (should be pure white outside subject)
    border_dark = (
        (fg[:8, :].mean() + fg[-8:, :].mean() + fg[:, :8].mean() + fg[:, -8:].mean()) / 4.0
    )

    # Left-right symmetry IoU of foreground bbox
    crop_fg = fg[y0:y1, x0:x1]
    crop_flip = np.fliplr(crop_fg)
    inter = float(np.logical_and(crop_fg, crop_flip).sum())
    union = float(np.logical_or(crop_fg, crop_flip).sum())
    sym_iou = inter / max(1.0, union)

    # Disconnected small floating chunks / giant close-up head rejection
    score = sym_iou * 3.0 - border_dark * 12.0
    if border_dark > 0.05 or fill_ratio > 0.55:
        score -= 8.0
    if not (0.14 <= fill_ratio <= 0.46):
        score -= 2.0
    if height_frac < 0.65:
        score -= 1.5

    diag: Dict[str, Any] = {
        "fill_ratio": round(fill_ratio, 4),
        "height_frac": round(height_frac, 4),
        "bbox_aspect_w_over_h": round(bw / max(1.0, bh), 3),
        "border_fg_frac": round(float(border_dark), 4),
        "symmetry_iou": round(sym_iou, 4),
        "rejected_close_up": bool(border_dark > 0.05 or fill_ratio > 0.55),
    }

    if asset_id == "kai_front":
        sub_eye = arr[304:368, 418:606]
        valid = sub_eye.min(axis=2) < 220.0
        sat_px = sub_eye.min(axis=2) < 108.0
        n_v = max(1.0, float((valid & sat_px).sum()))
        blue_iris = ((sub_eye[:, :, 2] - sub_eye[:, :, 0]) > 22.0) & (sub_eye[:, :, 1] > 60.0) & valid & sat_px
        yellow_iris = ((sub_eye[:, :, 0] - sub_eye[:, :, 2]) > 45.0) & (sub_eye[:, :, 1] > 110.0) & valid & sat_px
        blue_frac = float(blue_iris.sum()) / n_v
        yellow_frac = float(yellow_iris.sum()) / n_v
        diag["blue_eye_frac"] = round(blue_frac, 4)
        diag["yellow_eye_frac"] = round(yellow_frac, 4)
        score += min(0.65, blue_frac) * 3.5 - min(0.65, yellow_frac) * 4.0

    if asset_id == "ranger_captain_front":
        # Check dark skull eye cavities in top 15%..38% of bbox & ivory ribcage in 42%..64% center chest
        sub = arr[y0:y1, x0:x1] / 255.0
        mx = sub.max(axis=2)
        mn = sub.min(axis=2)
        sat = np.where(mx > 1e-5, (mx - mn) / np.maximum(mx, 1e-5), 0.0)

        hy0, hy1 = int(0.14 * bh), int(0.38 * bh)
        hx0, hx1 = int(0.32 * bw), int(0.68 * bw)
        head_fg = crop_fg[hy0:hy1, hx0:hx1]
        dark_socket_frac = float(((mx[hy0:hy1, hx0:hx1] < 0.18) & head_fg).sum()) / max(1.0, float(head_fg.sum()))

        cy0, cy1 = int(0.42 * bh), int(0.64 * bh)
        cx0, cx1 = int(0.38 * bw), int(0.62 * bw)
        chest_fg = crop_fg[cy0:cy1, cx0:cx1]
        ivory_rib_frac = float(
            ((sat[cy0:cy1, cx0:cx1] < 0.28) & (mx[cy0:cy1, cx0:cx1] > 0.68) & chest_fg).sum()
        ) / max(1.0, float(chest_fg.sum()))

        diag["dark_socket_frac"] = round(dark_socket_frac, 4)
        diag["ivory_rib_frac"] = round(ivory_rib_frac, 4)
        score += min(0.25, dark_socket_frac) * 4.0 + min(0.45, ivory_rib_frac) * 3.0

    diag["score"] = round(score, 4)
    return score, diag


def clean_white_studio_bg(pil_img) -> "Image.Image":
    """Border flood-fill exterior light-grey/off-white tint to pure #FFFFFF without touching interior ivory/silver details."""
    from collections import deque
    import numpy as np
    from PIL import Image

    arr = np.asarray(pil_img.convert("RGB"), dtype=np.uint8).copy()
    h, w, _ = arr.shape
    min_c = arr.min(axis=2)
    sat = arr.max(axis=2) - min_c
    cand = (min_c >= 224) & (sat <= 20)
    visited = np.zeros((h, w), dtype=bool)
    q: deque[tuple[int, int]] = deque()
    for x in range(w):
        for y in (0, h - 1):
            if cand[y, x] and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if cand[y, x] and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))
    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and cand[ny, nx] and not visited[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))
    arr[visited] = 255
    return Image.fromarray(arr, mode="RGB")


def normalize_parchment_bg(pil_img) -> "Image.Image":
    """Flood-fill exterior light portrait background to uniform #F3E6CA with soft 2px anti-aliased edge."""
    from collections import deque
    import numpy as np
    from PIL import Image

    im = pil_img.convert("RGB")
    arr = np.asarray(im, dtype=np.float32)
    h, w, _ = arr.shape
    border_px = np.concatenate([
        arr[:3, :, :].reshape(-1, 3),
        arr[:, :3, :].reshape(-1, 3),
        arr[:, -3:, :].reshape(-1, 3),
    ], axis=0)
    bg_med = np.median(border_px, axis=0)
    dist = np.linalg.norm(arr - bg_med[None, None, :], axis=2)
    luma = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]
    cand = (dist <= 34.0) & (luma >= 185.0)

    p_cand = np.pad(cand, 1, mode="constant", constant_values=True)
    ph, pw = p_cand.shape
    ext_bg = np.zeros((ph, pw), dtype=bool)
    q: deque[tuple[int, int]] = deque([(0, 0)])
    ext_bg[0, 0] = True
    while q:
        y, x = q.popleft()
        for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
            if 0 <= ny < ph and 0 <= nx < pw and p_cand[ny, nx] and not ext_bg[ny, nx]:
                ext_bg[ny, nx] = True
                q.append((ny, nx))
    bg_mask = ext_bg[1:-1, 1:-1]

    alpha = np.where(bg_mask, 0.0, 1.0).astype(np.float32)
    pad_bg = np.pad(bg_mask, 1, mode="constant", constant_values=True)
    dil1 = (
        pad_bg[0:-2, 0:-2] | pad_bg[0:-2, 1:-1] | pad_bg[0:-2, 2:]
        | pad_bg[1:-1, 0:-2] | pad_bg[1:-1, 1:-1] | pad_bg[1:-1, 2:]
        | pad_bg[2:, 0:-2] | pad_bg[2:, 1:-1] | pad_bg[2:, 2:]
    )
    aa_band = dil1 & (~bg_mask) & (dist < 44.0) & (luma > 175.0)
    alpha[aa_band] = np.clip((dist[aa_band] - 12.0) / 32.0, 0.0, 1.0)

    parchment = np.array([243.0, 230.0, 202.0], dtype=np.float32)
    out = arr * alpha[:, :, None] + parchment[None, None, :] * (1.0 - alpha[:, :, None])
    return Image.fromarray(np.clip(np.rint(out), 0, 255).astype(np.uint8), mode="RGB")


def _cutout_portrait_rgba(png_path: str, target_h: int, mirror: bool = False, fade_bottom_px: int = 0) -> "Image.Image":
    """Extract foreground RGBA cutout from #F3E6CA parchment portrait via border flood-fill."""
    from collections import deque
    import numpy as np
    from PIL import Image, ImageOps

    im = Image.open(png_path).convert("RGB")
    if mirror:
        im = ImageOps.mirror(im)
    w0, h0 = im.size
    target_w = max(1, int(round(w0 * (target_h / float(h0)))))
    im = im.resize((target_w, target_h), Image.Resampling.LANCZOS)
    arr = np.asarray(im, dtype=np.float32)
    border_px = np.concatenate([
        arr[:3, :, :].reshape(-1, 3),
        arr[:, :3, :].reshape(-1, 3),
        arr[:, -3:, :].reshape(-1, 3),
    ], axis=0)
    bg_med = np.median(border_px, axis=0)
    dist = np.linalg.norm(arr - bg_med[None, None, :], axis=2)
    luma = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]
    cand = (dist <= 34.0) & (luma >= 182.0)

    p_cand = np.pad(cand, 1, mode="constant", constant_values=True)
    ph, pw = p_cand.shape
    ext_bg = np.zeros((ph, pw), dtype=bool)
    q: deque[tuple[int, int]] = deque([(0, 0)])
    ext_bg[0, 0] = True
    while q:
        y, x = q.popleft()
        for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
            if 0 <= ny < ph and 0 <= nx < pw and p_cand[ny, nx] and not ext_bg[ny, nx]:
                ext_bg[ny, nx] = True
                q.append((ny, nx))
    bg_mask = ext_bg[1:-1, 1:-1]
    alpha = np.where(bg_mask, 0.0, 255.0).astype(np.float32)
    if fade_bottom_px > 0:
        row_fade = np.ones((target_h, 1), dtype=np.float32)
        fb = min(fade_bottom_px, target_h)
        row_fade[-fb:, 0] = np.linspace(1.0, 0.2, fb)
        alpha = alpha * row_fade
    rgba = np.zeros((target_h, target_w, 4), dtype=np.uint8)
    rgba[:, :, :3] = np.clip(np.rint(arr), 0, 255).astype(np.uint8)
    rgba[:, :, 3] = np.clip(np.rint(alpha), 0, 255).astype(np.uint8)
    return Image.fromarray(rgba, mode="RGBA")


def _cutout_white_bg_rgba(png_path: str, target_h: int, rotate_deg: float = 0.0) -> "Image.Image":
    """Extract foreground RGBA cutout from pure white studio reference PNG."""
    from collections import deque
    import numpy as np
    from PIL import Image

    im = Image.open(png_path).convert("RGB")
    arr = np.asarray(im, dtype=np.uint8)
    h, w, _ = arr.shape
    min_c = arr.min(axis=2)
    sat = arr.max(axis=2) - min_c
    cand = (min_c >= 232) & (sat <= 24)
    p_cand = np.pad(cand, 1, mode="constant", constant_values=True)
    ph, pw = p_cand.shape
    ext_bg = np.zeros((ph, pw), dtype=bool)
    q: deque[tuple[int, int]] = deque([(0, 0)])
    ext_bg[0, 0] = True
    while q:
        y, x = q.popleft()
        for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
            if 0 <= ny < ph and 0 <= nx < pw and p_cand[ny, nx] and not ext_bg[ny, nx]:
                ext_bg[ny, nx] = True
                q.append((ny, nx))
    bg_mask = ext_bg[1:-1, 1:-1]
    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    rgba[:, :, :3] = arr
    rgba[:, :, 3] = np.where(bg_mask, 0, 255).astype(np.uint8)
    cut = Image.fromarray(rgba, mode="RGBA")
    bbox = cut.getbbox()
    if bbox:
        cut = cut.crop(bbox)
    tw = max(1, int(round(cut.width * (target_h / float(max(1, cut.height))))))
    cut = cut.resize((tw, target_h), Image.Resampling.LANCZOS)
    if abs(rotate_deg) > 0.1:
        cut = cut.rotate(rotate_deg, resample=Image.Resampling.BICUBIC, expand=True)
    return cut


def prepare_cg_init_canvas(cid: str, input_dir: str) -> Optional[Tuple["Image.Image", float]]:
    """Build deterministic 1344x768 Event CG scene-composition init canvases for multi-character & technical CGs."""
    import math
    from PIL import Image, ImageDraw

    W, H = 1344, 768
    if cid == "cg_p0_01_mia_charm":
        canvas = Image.new("RGBA", (W, H), (146, 98, 62, 255))
        dr = ImageDraw.Draw(canvas)
        # Warm stone oven bakery interior, sunlit window glow & wooden shelves
        dr.rectangle([0, 0, W, 560], fill=(178, 126, 82, 255))
        dr.rectangle([500, 30, 860, 355], fill=(252, 224, 152, 255), outline=(112, 72, 42, 255), width=8)
        for sx in (590, 680, 770):
            dr.line([sx, 34, sx, 351], fill=(112, 72, 42, 255), width=5)
        dr.chord([40, 140, 320, 560], 180, 360, fill=(232, 134, 52, 255), outline=(92, 56, 36, 255), width=8)
        dr.rectangle([40, 350, 320, 560], fill=(214, 118, 44, 255), outline=(92, 56, 36, 255), width=8)
        # Right bread shelves
        dr.rectangle([940, 70, 1344, 550], fill=(122, 78, 46, 255))
        for sy in (180, 300, 420):
            dr.rectangle([940, sy, 1344, sy + 18], fill=(88, 54, 30, 255))
            for bx in range(965, 1300, 78):
                dr.ellipse([bx, sy - 44, bx + 66, sy + 4], fill=(216, 150, 74, 255), outline=(110, 64, 32, 255), width=3)

        mia_cut = _cutout_portrait_rgba(os.path.join(input_dir, "mia_1.png"), 500, mirror=False, fade_bottom_px=25)
        aren_cut = _cutout_portrait_rgba(os.path.join(input_dir, "aren_0.png"), 555, mirror=True, fade_bottom_px=25)
        canvas.alpha_composite(mia_cut, (165, 155))
        canvas.alpha_composite(aren_cut, (685, 88))

        dr = ImageDraw.Draw(canvas)
        # Bakery wood counter foreground
        dr.rectangle([0, 575, W, H], fill=(138, 86, 46, 255), outline=(74, 44, 24, 255), width=5)
        # Mia's extended warm peach forearm & gentle fingertips pinning windmill charm onto collar
        dr.line([(475, 550), (630, 522), (735, 505)], fill=(238, 194, 158, 255), width=26)
        dr.ellipse([725, 490, 760, 522], fill=(242, 198, 162, 255), outline=(96, 56, 38, 255), width=2)
        # Wooden 4-blade windmill charm + teal cord on Aren's collar (cx=778, cy=505)
        dr.line([778, 490, 818, 468], fill=(64, 178, 184, 255), width=5)
        dr.ellipse([754, 480, 804, 530], fill=(198, 140, 74, 255), outline=(78, 48, 26, 255), width=3)
        for ang in (20, 110, 200, 290):
            rad = math.radians(ang)
            dr.polygon([
                (778, 505),
                (int(778 + 28 * math.cos(rad - 0.18)), int(505 + 28 * math.sin(rad - 0.18))),
                (int(778 + 28 * math.cos(rad + 0.18)), int(505 + 28 * math.sin(rad + 0.18))),
            ], fill=(224, 172, 102, 255), outline=(86, 52, 28, 255))

        # Kraft paper pastry bag with sweet honey-cake & dark rye loaf on counter
        dr.polygon([(535, 762), (560, 608), (705, 608), (722, 762)], fill=(234, 206, 158, 255), outline=(104, 78, 48, 255))
        dr.ellipse([572, 572, 650, 622], fill=(236, 178, 72, 255), outline=(112, 68, 28, 255), width=3)
        dr.ellipse([632, 576, 712, 626], fill=(122, 76, 44, 255), outline=(62, 36, 22, 255), width=3)
        return canvas.convert("RGB"), 0.56

    if cid == "cg_p0_02_wind_resonance":
        canvas = Image.new("RGBA", (W, H), (132, 198, 240, 255))
        dr = ImageDraw.Draw(canvas)
        dr.rectangle([0, 0, W, 455], fill=(146, 206, 244, 255))
        dr.chord([0, 415, W + 200, 960], 180, 360, fill=(92, 156, 72, 255))
        dr.rectangle([0, 480, W, H], fill=(82, 148, 64, 255))

        baron_cut = _cutout_portrait_rgba(os.path.join(input_dir, "baron_3.png"), 360, mirror=True, fade_bottom_px=75)
        lina_cut = _cutout_portrait_rgba(os.path.join(input_dir, "lina_3.png"), 320, mirror=True, fade_bottom_px=75)
        aren_cut = _cutout_portrait_rgba(os.path.join(input_dir, "aren_3.png"), 400, mirror=False, fade_bottom_px=75)

        dr = ImageDraw.Draw(canvas)
        # Baron (back-left) green armor tunic skirt + fiery shield aura
        dr.ellipse([16, 250, 395, 768], outline=(248, 128, 42, 195), width=14)
        dr.polygon([(55, 515), (345, 515), (370, 768), (38, 768)], fill=(86, 114, 68, 255), outline=(42, 54, 34, 255))
        canvas.alpha_composite(baron_cut, (38, 215))

        # Lina (mid-left) flowing white robe skirt, tapered red cape, wooden mage staff + golden starlight orb
        dr = ImageDraw.Draw(canvas)
        dr.polygon([(380, 445), (540, 445), (585, 735), (338, 735)], fill=(238, 232, 218, 255), outline=(146, 54, 42, 255))
        dr.polygon([(356, 405), (558, 405), (576, 530), (340, 530)], fill=(182, 46, 44, 255))
        dr.line([582, 175, 566, 730], fill=(116, 72, 38, 255), width=11)
        dr.ellipse([546, 122, 622, 198], fill=(255, 224, 96, 255), outline=(218, 152, 40, 255), width=5)
        canvas.alpha_composite(lina_cut, (315, 165))

        # Aren (foreground-center) rounded armor torso + sword + emerald wind crescent + chest seal glow
        dr = ImageDraw.Draw(canvas)
        dr.polygon([(600, 485), (795, 485), (835, 768), (568, 768)], fill=(56, 86, 138, 255), outline=(36, 48, 68, 255))
        dr.polygon([(612, 465), (785, 465), (802, 595), (598, 595)], fill=(192, 202, 216, 255), outline=(54, 62, 74, 255))
        canvas.alpha_composite(aren_cut, (515, 120))
        dr = ImageDraw.Draw(canvas)
        dr.ellipse([678, 522, 734, 578], fill=(74, 238, 204, 255), outline=(245, 216, 98, 255), width=5)
        dr.line([822, 560, 1005, 425], fill=(214, 224, 234, 255), width=16)
        dr.arc([780, 225, 1185, 650], start=295, end=75, fill=(76, 244, 182, 255), width=26)
        dr.arc([795, 240, 1170, 635], start=300, end=70, fill=(246, 232, 118, 255), width=10)

        # Monsters on right: plump teal slime + recoiling skeleton warrior cutout
        dr.ellipse([965, 515, 1130, 645], fill=(64, 198, 168, 255), outline=(34, 92, 82, 255), width=4)
        dr.ellipse([1004, 558, 1020, 582], fill=(28, 32, 38, 255))
        dr.ellipse([1056, 558, 1072, 582], fill=(28, 32, 38, 255))
        skel_p = os.path.join(input_dir, "skeleton_warrior_front.png")
        if os.path.exists(skel_p):
            skel_cut = _cutout_white_bg_rgba(skel_p, 420, rotate_deg=-14.0)
            canvas.alpha_composite(skel_cut, (1010, 225))
        return canvas.convert("RGB"), 0.58

    if cid == "cg_p0_05_federal_gauge":
        canvas = Image.new("RGBA", (W, H), (36, 32, 30, 255))
        dr = ImageDraw.Draw(canvas)
        # Warm stone/torch mill interior gradient + jammed rusted cogwheels behind upper-left
        dr.ellipse([-60, -80, 420, 380], fill=(78, 52, 36, 255), outline=(114, 74, 44, 255), width=10)
        for ang in range(0, 360, 30):
            rad = math.radians(ang)
            tx = int(170 + 185 * math.cos(rad))
            ty = int(145 + 185 * math.sin(rad))
            dr.rectangle([tx - 18, ty - 18, tx + 18, ty + 18], fill=(92, 58, 36, 255))
        dr.ellipse([240, -60, 490, 190], fill=(66, 46, 34, 255), outline=(104, 68, 40, 255), width=8)

        # Round weathered brass-steel pressure gauge at (520, 390), outer r=235, inner r=190
        cx, cy, r_out, r_in = 520, 390, 235, 190
        dr.ellipse([cx - r_out, cy - r_out, cx + r_out, cy + r_out], fill=(146, 114, 62, 255), outline=(48, 34, 20, 255), width=8)
        dr.ellipse([cx - 210, cy - 210, cx + 210, cy + 210], fill=(112, 86, 48, 255), outline=(58, 42, 24, 255), width=4)
        dr.ellipse([cx - r_in, cy - r_in, cx + r_in, cy + r_in], fill=(234, 220, 186, 255), outline=(64, 48, 30, 255), width=4)
        # Redline danger zone arc on right side + scale ticks inside dial
        dr.pieslice([cx - 178, cy - 178, cx + 178, cy + 178], start=-10, end=52, fill=(214, 64, 52, 255))
        dr.ellipse([cx - 142, cy - 142, cx + 142, cy + 142], fill=(234, 220, 186, 255))
        for deg in range(-210, 60, 22):
            rad = math.radians(deg)
            x0, y0 = int(cx + 148 * math.cos(rad)), int(cy + 148 * math.sin(rad))
            x1, y1 = int(cx + 176 * math.cos(rad)), int(cy + 176 * math.sin(rad))
            dr.line([x0, y0, x1, y1], fill=(38, 34, 30, 255), width=5)
        # Red pointer needle strictly inside r<=168 (x<=685, pegged into redline)
        n_rad = math.radians(24)
        nx, ny = int(cx + 166 * math.cos(n_rad)), int(cy + 166 * math.sin(n_rad))
        dr.line([cx, cy, nx, ny], fill=(212, 34, 28, 255), width=11)
        dr.ellipse([cx - 22, cy - 22, cx + 22, cy + 22], fill=(62, 54, 48, 255), outline=(28, 24, 20, 255), width=3)
        # Spiderweb cracked glass lines across upper-left & center of dial
        dr.line([435, 285, 512, 372], fill=(252, 252, 255, 255), width=4)
        dr.line([435, 285, 365, 345], fill=(64, 68, 74, 255), width=3)
        dr.line([435, 285, 545, 232], fill=(248, 250, 255, 255), width=3)
        dr.line([435, 285, 420, 445], fill=(68, 70, 76, 255), width=3)
        # Clean blank brass nameplate at x=435..605, y=555..612
        dr.rounded_rectangle([435, 555, 605, 612], radius=8, fill=(198, 158, 86, 255), outline=(72, 52, 28, 255), width=4)

        # Steel gauntlet gloved hand holding soot rag STRICTLY on outer right bezel rim (x >= 735)
        dr.polygon([(755, 435), (890, 290), (1344, 340), (1344, 675), (840, 560)], fill=(124, 134, 142, 255), outline=(42, 46, 52, 255))
        dr.ellipse([725, 315, 865, 520], fill=(108, 102, 98, 255), outline=(44, 40, 38, 255), width=5)
        dr.rounded_rectangle([738, 352, 820, 412], radius=12, fill=(144, 152, 160, 255), outline=(42, 46, 52, 255), width=4)
        return canvas.convert("RGB"), 0.50

    if cid == "cg_p0_06_kai_lightning_ambush":
        canvas = Image.new("RGBA", (W, H), (22, 28, 42, 255))
        dr = ImageDraw.Draw(canvas)
        # Circular underground stone mill vertical shaft (low-angle upward walls + stone bricks)
        dr.rectangle([0, 0, W, 535], fill=(32, 40, 56, 255))
        for ry in range(40, 520, 68):
            dr.arc([120, ry - 40, W - 120, ry + 140], 180, 360, fill=(52, 64, 84, 255), width=4)
        # Rusted vertical iron ladder on left shaft wall (x=145..225)
        dr.line([152, 0, 152, 620], fill=(82, 58, 44, 255), width=10)
        dr.line([216, 0, 216, 620], fill=(82, 58, 44, 255), width=10)
        for ly in range(36, 600, 52):
            dr.line([152, ly, 216, ly], fill=(96, 68, 52, 255), width=7)

        # Dark iron catwalk bridge overhead across y=165..228
        dr.rectangle([240, 178, 1100, 224], fill=(48, 54, 66, 255), outline=(24, 28, 36, 255), width=4)
        dr.line([240, 128, 1100, 128], fill=(64, 72, 86, 255), width=6)
        for rx in range(260, 1100, 90):
            dr.line([rx, 128, rx, 178], fill=(64, 72, 86, 255), width=5)

        # Crouched hooded northern ranger Kai on overhead catwalk (x=590..770, y=55..205) aiming electric crossbow down
        dr.polygon([(620, 185), (650, 72), (712, 72), (755, 185)], fill=(64, 76, 98, 255), outline=(28, 34, 46, 255))
        dr.ellipse([656, 60, 708, 114], fill=(214, 220, 232, 255), outline=(44, 52, 68, 255), width=3)
        dr.rectangle([662, 74, 702, 88], fill=(56, 228, 245, 255))
        dr.line([622, 148, 738, 180], fill=(96, 228, 255, 255), width=9)

        # Foreground cracked stone shaft floor (y=505..768) + Aren boot left
        dr.polygon([(0, 535), (W, 505), (W, H), (0, H)], fill=(58, 64, 76, 255), outline=(32, 36, 44, 255))
        dr.polygon([(55, 650), (220, 625), (255, 768), (55, 768)], fill=(96, 64, 42, 255), outline=(38, 26, 18, 255))

        # 3 distinct glowing cyan electric crossbow bolts stuck in stone floor
        for bx, by in ((460, 595), (650, 565), (835, 605)):
            dr.line([bx, by, bx + 42, by - 138], fill=(120, 240, 255, 255), width=8)
            dr.line([bx, by, bx + 42, by - 138], fill=(235, 252, 255, 255), width=3)
            dr.ellipse([bx - 26, by - 12, bx + 26, by + 12], outline=(88, 220, 255, 255), width=4)
            dr.line([bx, by, bx - 44, by + 30, bx - 80, by + 18], fill=(116, 238, 255, 255), width=4)
        return canvas.convert("RGB"), 0.56

    return None


def prepare_portrait_expr_init(spec_id: str, anchor_1024: "Image.Image") -> "Image.Image":
    """Deterministically modify anchor mouth/brow/props on 1024x1024 init image so expression img2img locks accurately."""
    import numpy as np
    from PIL import Image, ImageDraw

    im = anchor_1024.convert("RGB").copy()
    arr = np.asarray(im, dtype=np.float32)

    def _fill_box_with_neighbor_skin(x0: int, y0: int, x1: int, y1: int):
        sample = np.concatenate([
            arr[max(0, y0 - 8):y0, x0:x1].reshape(-1, 3),
            arr[y1:min(arr.shape[0], y1 + 8), x0:x1].reshape(-1, 3),
        ], axis=0)
        med = np.median(sample, axis=0) if len(sample) else np.array([232.0, 178.0, 134.0])
        arr[y0:y1, x0:x1] = med[None, None, :]

    if spec_id == "aren_5":
        _fill_box_with_neighbor_skin(528, 588, 646, 634)
        # Soft teal chest-seal light glow near collar without hard wireframe outline
        yy_g, xx_g = np.mgrid[0:1024, 0:1024]
        dist_g = np.sqrt(((xx_g - 595.0) / 110.0) ** 2 + ((yy_g - 915.0) / 95.0) ** 2)
        glow_w = np.clip(1.0 - dist_g, 0.0, 1.0) * 0.42
        teal_c = np.array([76.0, 228.0, 202.0], dtype=np.float32)
        arr = arr * (1.0 - glow_w[:, :, None]) + teal_c[None, None, :] * glow_w[:, :, None]
        im = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGB")
        dr = ImageDraw.Draw(im)
        dr.line([(545, 610), (622, 606)], fill=(96, 48, 34), width=6)
        return im

    if spec_id == "baron_5":
        # Replace open mouth/white teeth in 360..515, 545..612 cleanly with dark moustache brown before drawing closed lip line
        roi = arr[545:612, 360:515]
        bright_teeth = (roi.min(axis=2) > 125) | (roi.max(axis=2) < 42)
        roi[bright_teeth] = np.array([76.0, 38.0, 24.0], dtype=np.float32)
        im = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGB")
        dr = ImageDraw.Draw(im)
        dr.line([(376, 582), (496, 580)], fill=(42, 22, 14), width=6)
        return im

    if spec_id == "lina_5":
        _fill_box_with_neighbor_skin(430, 542, 464, 598)
        return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGB")

    if spec_id == "aren_6":
        _fill_box_with_neighbor_skin(534, 578, 654, 638)
        im = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGB")
        dr = ImageDraw.Draw(im)
        dr.line([(552, 610), (620, 608)], fill=(104, 52, 36), width=5)
        return im

    if spec_id == "lina_6":
        _fill_box_with_neighbor_skin(374, 558, 486, 622)
        im = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGB")
        dr = ImageDraw.Draw(im)
        dr.line([(388, 588), (448, 589)], fill=(112, 54, 40), width=5)
        return im

    if spec_id == "baron_6":
        hair_s = arr[545:560, 390:500].reshape(-1, 3)
        beard_col = tuple(int(v) for v in np.median(hair_s, axis=0))
        im = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGB")
        dr = ImageDraw.Draw(im)
        dr.ellipse([388, 560, 495, 602], fill=beard_col)
        dr.line([(400, 584), (484, 584)], fill=(52, 30, 20), width=6)
        return im

    if spec_id == "kai_6":
        _fill_box_with_neighbor_skin(528, 580, 638, 634)
        im = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGB")
        dr = ImageDraw.Draw(im)
        dr.line([(545, 608), (612, 608)], fill=(96, 54, 42), width=5)
        return im

    if spec_id == "mia_7":
        _fill_box_with_neighbor_skin(395, 545, 505, 624)
        im = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGB")
        dr = ImageDraw.Draw(im)
        dr.arc([405, 574, 470, 598], start=10, end=170, fill=(108, 52, 40), width=5)
        # Cheek flour smudge & temple blue anime sweatdrop
        dr.ellipse([516, 514, 558, 540], fill=(248, 245, 240))
        dr.polygon([(578, 342), (566, 378), (578, 392), (590, 378)], fill=(110, 198, 244), outline=(42, 76, 118))
        return im

    return im


def prepare_kai_portrait_init(aren0_1024) -> "Image.Image":
    """Deterministically recolor aren_0 bust anchor into northern ranger Kai palette + goggles (clean peach forehead)."""
    import numpy as np
    from PIL import Image, ImageDraw

    arr = np.asarray(aren0_1024.convert("RGB"), dtype=np.float32)
    out = arr.copy()
    h, w, _ = arr.shape
    yy, xx = np.mgrid[0:h, 0:w]
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
    max_c = arr.max(axis=2)
    lum = 0.299 * r + 0.587 * g + 0.114 * b

    cream_bg = (r > 222) & (g > 210) & (b > 175) & ((r - b) < 48)
    ink = max_c < 58
    in_face_oval = (((xx - 545.0) / 180.0) ** 2 + ((yy - 515.0) / 215.0) ** 2) <= 1.0
    # Warm peach skin & skin cast shadow must NEVER be recolored grey!
    warm_skin = (yy >= 330) & (xx >= 380) & (xx <= 705) & (r > 175) & (g > 118) & (b > 75) & ((r - g) > 18)
    is_brow_band = (yy >= 418) & (yy <= 452) & (lum < 120)
    is_brown_hair = (
        (yy < 640)
        & (~cream_bg)
        & (~ink)
        & (~warm_skin)
        & (~is_brow_band)
        & (r > g)
        & (g >= b)
        & ((r - b) > 25)
        & ((xx < 462) | (xx > 622) | (yy < 365))
    )
    out[is_brown_hair, 0] = np.clip(0.84 * lum[is_brown_hair] + 44.0, 44, 245)
    out[is_brown_hair, 1] = np.clip(0.87 * lum[is_brown_hair] + 46.0, 48, 248)
    out[is_brown_hair, 2] = np.clip(0.94 * lum[is_brown_hair] + 52.0, 58, 252)

    # Cool blue irises strictly inside L/R eye circles
    eye_l = (((xx - 486.0) / 22.0) ** 2 + ((yy - 482.0) / 22.0) ** 2) <= 1.0
    eye_r = (((xx - 600.0) / 20.0) ** 2 + ((yy - 478.0) / 22.0) ** 2) <= 1.0
    is_amber_eye = (eye_l | eye_r) & (~ink) & (lum < 175) & ((r - b) > 25)
    out[is_amber_eye, 0] = np.clip(lum[is_amber_eye] * 0.40, 20, 130)
    out[is_amber_eye, 1] = np.clip(lum[is_amber_eye] * 0.66, 38, 185)
    out[is_amber_eye, 2] = np.clip(lum[is_amber_eye] * 0.96 + 32.0, 70, 240)

    # Blue scarf -> charcoal-grey fur hood collar; silver pauldrons -> dark slate-navy cloak
    is_scarf = (yy >= 640) & (yy <= 910) & (~cream_bg) & (~ink) & ((b - r) > 10)
    out[is_scarf, 0] = np.clip(lum[is_scarf] * 0.78 + 18.0, 35, 185)
    out[is_scarf, 1] = np.clip(lum[is_scarf] * 0.82 + 20.0, 40, 192)
    out[is_scarf, 2] = np.clip(lum[is_scarf] * 0.88 + 24.0, 46, 205)

    is_skin = (yy >= 300) & (yy <= 760) & (xx >= 260) & (xx <= 740) & (r > 180) & (g > 125) & ((r - b) > 30)
    is_armor = (yy >= 680) & (~cream_bg) & (~ink) & (~is_scarf) & (~is_skin)
    out[is_armor, 0] = np.clip(lum[is_armor] * 0.24, 18, 92)
    out[is_armor, 1] = np.clip(lum[is_armor] * 0.30, 24, 112)
    out[is_armor, 2] = np.clip(lum[is_armor] * 0.40, 34, 142)

    pil_out = Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), mode="RGB")
    dr = ImageDraw.Draw(pil_out)
    # Brass goggles seated high on hair crown (clear of forehead peach skin)
    dr.rectangle([410, 218, 675, 256], fill=(92, 74, 52), outline=(42, 34, 28), width=3)
    dr.rounded_rectangle([442, 206, 524, 268], radius=14, fill=(184, 139, 56), outline=(48, 36, 24), width=4)
    dr.rounded_rectangle([454, 218, 512, 256], radius=10, fill=(98, 182, 203), outline=(40, 65, 82), width=2)
    dr.rounded_rectangle([558, 206, 640, 268], radius=14, fill=(184, 139, 56), outline=(48, 36, 24), width=4)
    dr.rounded_rectangle([570, 218, 628, 256], radius=10, fill=(98, 182, 203), outline=(40, 65, 82), width=2)
    return pil_out


def prepare_kai_concept_init(aren_front_1024) -> "Image.Image":
    """Recolor aren_front A-pose anchor into Kai palette: blue irises (304..368, 418..606), grey fur hood mantle & navy tunic."""
    import numpy as np
    from PIL import Image, ImageDraw

    arr = np.asarray(aren_front_1024.convert("RGB"), dtype=np.float32)
    out = arr.copy()
    h, w, _ = arr.shape
    yy, xx = np.mgrid[0:h, 0:w]
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
    max_c, min_c = arr.max(axis=2), arr.min(axis=2)
    lum = 0.299 * r + 0.587 * g + 0.114 * b

    bg = min_c >= 240
    ink = max_c < 55
    in_face = (((xx - 512.0) / 142.0) ** 2 + ((yy - 315.0) / 108.0) ** 2) <= 1.0

    # Hair -> silver-white/ash-grey
    bright_skin = (r > 215) & (g > 165) & (b > 125)
    is_hair = (
        (yy < 395)
        & (~bg)
        & (~ink)
        & (~bright_skin)
        & (r > g)
        & (g >= b)
        & ((r - b) > 25)
        & ((~in_face) | ((yy < 292) & ((r - b) > 72) & (g < 155) & (lum > 95)))
    )
    out[is_hair, 0] = np.clip(0.84 * lum[is_hair] + 52.0, 50, 242)
    out[is_hair, 1] = np.clip(0.87 * lum[is_hair] + 55.0, 55, 245)
    out[is_hair, 2] = np.clip(0.93 * lum[is_hair] + 62.0, 62, 252)

    # Exact iris pixels measured on aren_front.png (excluding peach skin min_c >= 98) -> cool sky blue
    is_eye = (
        (yy >= 300) & (yy <= 362) & (xx >= 420) & (xx <= 606)
        & (~ink) & (min_c < 98) & (r > 120) & ((r - b) > 55)
    )
    out[is_eye, 0] = np.clip(lum[is_eye] * 0.36, 20, 118)
    out[is_eye, 1] = np.clip(lum[is_eye] * 0.66 + 12.0, 42, 185)
    out[is_eye, 2] = np.clip(lum[is_eye] * 0.96 + 38.0, 82, 245)

    # Drape dark slate-grey hooded ranger mantle + grey fur trim over round shoulder pauldrons (keep cheeks >= 392 clean)
    in_neck_chin = (yy < 416) & (xx >= 440) & (xx <= 584)
    is_mantle = (yy >= 392) & (yy <= 535) & (xx >= 345) & (xx <= 679) & (~bg) & (~ink) & (~in_neck_chin)
    out[is_mantle, 0] = np.clip(lum[is_mantle] * 0.34 + 14.0, 32, 116)
    out[is_mantle, 1] = np.clip(lum[is_mantle] * 0.38 + 16.0, 38, 128)
    out[is_mantle, 2] = np.clip(lum[is_mantle] * 0.46 + 22.0, 48, 148)

    is_fur_trim = (yy >= 395) & (yy <= 452) & (xx >= 390) & (xx <= 634) & (~bg) & (~ink) & (~in_neck_chin)
    out[is_fur_trim, 0] = np.clip(lum[is_fur_trim] * 0.72 + 24.0, 68, 188)
    out[is_fur_trim, 1] = np.clip(lum[is_fur_trim] * 0.74 + 26.0, 72, 194)
    out[is_fur_trim, 2] = np.clip(lum[is_fur_trim] * 0.78 + 28.0, 78, 204)

    # Tunic (keep leather belt 600..655 & boots >= 820 intact)
    is_belt = (yy >= 600) & (yy <= 655) & (xx >= 390) & (xx <= 635)
    is_tunic = (yy >= 485) & (yy < 820) & (xx >= 350) & (xx <= 675) & (~bg) & (~ink) & (~is_belt)
    out[is_tunic, 0] = np.clip(lum[is_tunic] * 0.22 + 12.0, 24, 92)
    out[is_tunic, 1] = np.clip(lum[is_tunic] * 0.29 + 16.0, 32, 114)
    out[is_tunic, 2] = np.clip(lum[is_tunic] * 0.42 + 22.0, 46, 148)

    pil_out = Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), mode="RGB")
    dr = ImageDraw.Draw(pil_out)
    dr.rectangle([428, 200, 594, 226], fill=(92, 74, 52), outline=(42, 34, 28), width=2)
    dr.rounded_rectangle([444, 192, 502, 232], radius=9, fill=(184, 139, 56), outline=(48, 36, 24), width=3)
    dr.rounded_rectangle([453, 200, 493, 224], radius=6, fill=(98, 182, 203))
    dr.rounded_rectangle([520, 192, 578, 232], radius=9, fill=(184, 139, 56), outline=(48, 36, 24), width=3)
    dr.rounded_rectangle([529, 200, 569, 224], radius=6, fill=(98, 182, 203))
    return pil_out


def prepare_ranger_captain_concept_init(skel_front_1024) -> "Image.Image":
    """Drapes tattered forest-green ranger cloak/coat + bronze pauldrons over skeleton_warrior_front while keeping skull & exposed ribs."""
    import numpy as np

    arr = np.asarray(skel_front_1024.convert("RGB"), dtype=np.float32)
    out = arr.copy()
    h, w, _ = arr.shape
    yy, xx = np.mgrid[0:h, 0:w]
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
    max_c, min_c = arr.max(axis=2), arr.min(axis=2)
    lum = 0.299 * r + 0.587 * g + 0.114 * b

    fg = min_c < 238
    ink = max_c < 55
    inner_face = (yy >= 218) & (yy <= 382) & (xx >= 434) & (xx <= 590)
    ribs_core = (yy >= 445) & (yy <= 605) & (xx >= 456) & (xx <= 568)

    # Helmet/hood shell -> dark forest green ranger hood
    is_hood = fg & (~ink) & (~inner_face) & (yy >= 90) & (yy <= 380) & (xx >= 380) & (xx <= 644)
    out[is_hood, 0] = np.clip(lum[is_hood] * 0.24 + 8.0, 18, 80)
    out[is_hood, 1] = np.clip(lum[is_hood] * 0.42 + 14.0, 30, 128)
    out[is_hood, 2] = np.clip(lum[is_hood] * 0.34 + 10.0, 24, 105)

    # Shoulders -> bronze pauldrons
    is_pauldrons = fg & (~ink) & (yy >= 382) & (yy <= 468) & (xx >= 375) & (xx <= 650)
    out[is_pauldrons, 0] = np.clip(lum[is_pauldrons] * 0.62 + 24.0, 58, 175)
    out[is_pauldrons, 1] = np.clip(lum[is_pauldrons] * 0.48 + 18.0, 44, 142)
    out[is_pauldrons, 2] = np.clip(lum[is_pauldrons] * 0.28 + 10.0, 22, 85)

    # Paint open tattered forest-green coat lapels flanking the exposed ribs & coat hem around hips (avoiding arm gaps & leg gap)
    coat_lapel_l = (yy >= 455) & (yy <= 618) & (xx >= 404) & (xx <= 452)
    coat_lapel_r = (yy >= 455) & (yy <= 618) & (xx >= 572) & (xx <= 620)
    leg_gap = (yy > 735) & (xx >= 496) & (xx <= 528)
    coat_skirt = (yy > 618) & (yy <= 795) & (xx >= 402) & (xx <= 622) & (~leg_gap)
    coat_region = (coat_lapel_l | coat_lapel_r | coat_skirt) & (~ribs_core)

    fold_stripe = np.where(((xx // 22) % 2) == 0, 1.0, 0.78)
    new_coat = coat_region & (~fg)
    tint_coat = coat_region & fg & (~ink)
    out[new_coat, 0] = np.clip(36.0 * fold_stripe[new_coat], 18, 60)
    out[new_coat, 1] = np.clip(72.0 * fold_stripe[new_coat], 38, 105)
    out[new_coat, 2] = np.clip(58.0 * fold_stripe[new_coat], 30, 88)
    out[tint_coat, 0] = np.clip(lum[tint_coat] * 0.24 + 8.0, 18, 72)
    out[tint_coat, 1] = np.clip(lum[tint_coat] * 0.44 + 14.0, 32, 118)
    out[tint_coat, 2] = np.clip(lum[tint_coat] * 0.35 + 10.0, 24, 96)

    # Belt band + dark boots
    is_belt_band = (yy >= 596) & (yy <= 632) & (xx >= 410) & (xx <= 614) & coat_region
    out[is_belt_band, 0] = 88.0
    out[is_belt_band, 1] = 62.0
    out[is_belt_band, 2] = 38.0

    is_boots = fg & (~ink) & (yy >= 835) & (xx >= 395) & (xx <= 630)
    out[is_boots, 0] = np.clip(lum[is_boots] * 0.36 + 12.0, 22, 105)
    out[is_boots, 1] = np.clip(lum[is_boots] * 0.28 + 8.0, 18, 86)
    out[is_boots, 2] = np.clip(lum[is_boots] * 0.24 + 6.0, 14, 74)

    from PIL import Image
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), mode="RGB")


def run_phase_2d(metrics: Dict[str, Any], only_set: Optional[set[str]], force: bool) -> None:
    import torch
    from PIL import Image

    os.makedirs(CG_OUT_DIR, exist_ok=True)
    os.makedirs(PORTRAIT_OUT_DIR, exist_ok=True)
    os.makedirs(CONCEPT_OUT_DIR, exist_ok=True)

    ensure_outer_diffusion_deps()
    hf_token = get_hf_token()
    vram_gb = round(torch.cuda.get_device_properties(0).total_memory / (1024**3), 2) if torch.cuda.is_available() else 0.0
    backend_info = detect_diffusion_backend(hf_token, vram_gb)
    metrics["diffusion_backend"] = backend_info
    log(f"Selected diffusion backend: {backend_info}")
    save_metrics(metrics)

    input_dir = resolve_input_dir()
    log(f"Input directory resolved: {input_dir}")

    def should_run(item_id: str, out_path: str) -> bool:
        if only_set is not None and item_id not in only_set:
            return False
        if not force and os.path.exists(out_path) and os.path.getsize(out_path) > 20_000:
            log(f"[2D SKIP] {item_id}: reusing {out_path}")
            return False
        return True

    # Collect pending items first so we don't load diffusion weights unnecessarily
    pending_cgs = [s for s in CG_SPECS if should_run(s["id"], os.path.join(CG_OUT_DIR, f"{s['id']}.png"))]
    pending_derived = [s for s in DERIVED_PORTRAIT_SPECS if should_run(s["id"], os.path.join(PORTRAIT_OUT_DIR, f"{s['id']}.png"))]
    kai0_path = os.path.join(PORTRAIT_OUT_DIR, "kai_0.png")
    need_kai0 = should_run("kai_0", kai0_path)
    pending_kai_derived = [s for s in KAI_DERIVED_SPECS if should_run(s["id"], os.path.join(PORTRAIT_OUT_DIR, f"{s['id']}.png"))]
    pending_concepts = [s for s in CONCEPT_3D_SPECS if should_run(s["id"], os.path.join(CONCEPT_OUT_DIR, f"{s['id']}.png"))]

    if not (pending_cgs or pending_derived or need_kai0 or pending_kai_derived or pending_concepts):
        log("[2D] All 2D targets already exist; skipping diffusion pipeline load.")
        return

    # Load txt2img diffusion pipeline first (all txt2img jobs run before img2img so cpu_offload hooks never clash)
    txt2img_pipe = None
    img2img_pipe = None
    backend = backend_info["backend"]

    def _load_animagine():
        from diffusers import (
            AutoencoderKL,
            EulerAncestralDiscreteScheduler,
            StableDiffusionXLImg2ImgPipeline,
            StableDiffusionXLPipeline,
        )

        t0_a = time.time()
        vae = AutoencoderKL.from_pretrained("madebyollin/sdxl-vae-fp16-fix", torch_dtype=torch.float16)
        p_txt = StableDiffusionXLPipeline.from_pretrained(
            "cagliostrolab/animagine-xl-3.1",
            vae=vae,
            torch_dtype=torch.float16,
            use_safetensors=True,
        )
        p_txt.scheduler = EulerAncestralDiscreteScheduler.from_config(p_txt.scheduler.config)
        p_txt = p_txt.to("cuda")
        p_i2i = StableDiffusionXLImg2ImgPipeline.from_pipe(p_txt)
        metrics["timings_s"]["diffusion_load_s"] = round(time.time() - t0_a, 2)
        log(f"Loaded animagine-xl-3.1 in {metrics['timings_s']['diffusion_load_s']}s")
        return p_txt, p_i2i

    cg_inits: Dict[str, Tuple[Any, float]] = {}
    if input_dir:
        for spec in pending_cgs:
            res = prepare_cg_init_canvas(spec["id"], input_dir)
            if res is not None:
                cg_inits[spec["id"]] = (res[0], spec.get("init_strength", res[1]))

    need_any_txt2img = any(s["id"] not in cg_inits for s in pending_cgs)
    need_any_img2img = bool(cg_inits or pending_derived or need_kai0 or pending_kai_derived or pending_concepts)

    if backend == "flux":
        try:
            from diffusers import FluxPipeline

            model_id = backend_info["model_id"]
            t0 = time.time()
            load_kw: Dict[str, Any] = {"torch_dtype": torch.bfloat16}
            if hf_token:
                load_kw["token"] = hf_token
            if need_any_txt2img:
                txt2img_pipe = FluxPipeline.from_pretrained(model_id, **load_kw)
                if vram_gb < 34.0:
                    txt2img_pipe.enable_model_cpu_offload()
                else:
                    txt2img_pipe = txt2img_pipe.to("cuda")
            metrics["timings_s"]["diffusion_load_s"] = round(time.time() - t0, 2)
            log(f"Loaded FLUX txt2img ({model_id}) in {metrics['timings_s']['diffusion_load_s']}s")
        except Exception as exc:
            err = f"FLUX load failed ({repr(exc)}), falling back to animagine-xl-3.1"
            log(err)
            metrics["failures"].append(err)
            metrics["diffusion_fallback_reason"] = err
            backend = "animagine_sdxl"
            backend_info["active_backend"] = "animagine_sdxl"
            txt2img_pipe = None
            gc.collect()
            torch.cuda.empty_cache()

    if backend != "flux":
        txt2img_pipe, img2img_pipe = _load_animagine()

    save_metrics(metrics)

    def encode_sdxl_long_prompt(pipe, prompt: str, neg_prompt: str):
        """Encode arbitrary-length SDXL prompts in 75-token chunks across CLIP-L & OpenCLIP-bigG without 77-token truncation."""
        tok1, tok2 = pipe.tokenizer, pipe.tokenizer_2
        enc1, enc2 = pipe.text_encoder, pipe.text_encoder_2
        device = enc1.device

        def _tokenize_chunks(tok, text: str) -> List[List[int]]:
            ids = tok(text, truncation=False, add_special_tokens=False).input_ids
            bos = tok.bos_token_id if tok.bos_token_id is not None else 49406
            eos = tok.eos_token_id if tok.eos_token_id is not None else 49407
            pad = tok.pad_token_id if tok.pad_token_id is not None else eos
            chunks = []
            step = 75
            for i in range(0, max(1, len(ids)), step):
                sub = [bos] + ids[i : i + step] + [eos]
                if len(sub) < 77:
                    sub = sub + [pad] * (77 - len(sub))
                chunks.append(sub[:77])
            return chunks

        c1_pos = _tokenize_chunks(tok1, prompt)
        c2_pos = _tokenize_chunks(tok2, prompt)
        c1_neg = _tokenize_chunks(tok1, neg_prompt)
        c2_neg = _tokenize_chunks(tok2, neg_prompt)
        n_chunks = max(len(c1_pos), len(c2_pos), len(c1_neg), len(c2_neg))

        def _pad_chunk_list(chunks: List[List[int]], tok):
            bos = tok.bos_token_id if tok.bos_token_id is not None else 49406
            eos = tok.eos_token_id if tok.eos_token_id is not None else 49407
            pad = tok.pad_token_id if tok.pad_token_id is not None else eos
            empty = [bos, eos] + [pad] * 75
            while len(chunks) < n_chunks:
                chunks.append(empty)
            return torch.tensor(chunks, dtype=torch.long, device=device)

        t1_pos = _pad_chunk_list(c1_pos, tok1)
        t2_pos = _pad_chunk_list(c2_pos, tok2)
        t1_neg = _pad_chunk_list(c1_neg, tok1)
        t2_neg = _pad_chunk_list(c2_neg, tok2)

        with torch.no_grad():
            o1_pos = enc1(t1_pos, output_hidden_states=True).hidden_states[-2]
            o2_pos_out = enc2(t2_pos, output_hidden_states=True)
            o2_pos = o2_pos_out.hidden_states[-2]
            pool_pos = getattr(o2_pos_out, "text_embeds", o2_pos_out[0])[0:1]

            o1_neg = enc1(t1_neg, output_hidden_states=True).hidden_states[-2]
            o2_neg_out = enc2(t2_neg, output_hidden_states=True)
            o2_neg = o2_neg_out.hidden_states[-2]
            pool_neg = getattr(o2_neg_out, "text_embeds", o2_neg_out[0])[0:1]

        emb_pos = torch.cat([o1_pos, o2_pos], dim=-1).reshape(1, n_chunks * 77, -1)
        emb_neg = torch.cat([o1_neg, o2_neg], dim=-1).reshape(1, n_chunks * 77, -1)
        return emb_pos, emb_neg, pool_pos, pool_neg

    def gen_txt2img(prompt: str, neg_prompt: str, width: int, height: int, seed: int, steps: Optional[int] = None):
        gen = torch.Generator(device="cpu").manual_seed(seed)
        if backend == "flux":
            is_schnell = backend_info.get("is_schnell", False)
            n_steps = steps or (4 if is_schnell else 26)
            g_scale = 0.0 if is_schnell else 3.5
            return txt2img_pipe(
                prompt=prompt,
                width=width,
                height=height,
                num_inference_steps=n_steps,
                guidance_scale=g_scale,
                max_sequence_length=512 if not is_schnell else 256,
                generator=gen,
            ).images[0]
        else:
            n_steps = steps or 28
            xl_prompt = f"masterpiece, best quality, {prompt}"
            tok_n = len(txt2img_pipe.tokenizer(xl_prompt, truncation=False).input_ids)
            if tok_n <= 77:
                return txt2img_pipe(
                    prompt=xl_prompt,
                    negative_prompt=neg_prompt,
                    width=width,
                    height=height,
                    num_inference_steps=n_steps,
                    guidance_scale=6.5,
                    generator=gen,
                ).images[0]
            log(f"[SDXL LONG] {tok_n} tokens -> multi-chunk encode")
            pe, npe, ppe, nppe = encode_sdxl_long_prompt(txt2img_pipe, xl_prompt, neg_prompt)
            return txt2img_pipe(
                prompt_embeds=pe,
                negative_prompt_embeds=npe,
                pooled_prompt_embeds=ppe,
                negative_pooled_prompt_embeds=nppe,
                width=width,
                height=height,
                num_inference_steps=n_steps,
                guidance_scale=6.5,
                generator=gen,
            ).images[0]

    def gen_img2img(prompt: str, neg_prompt: str, init_img: Image.Image, strength: float, seed: int, guidance_scale: float = 6.5):
        gen = torch.Generator(device="cpu").manual_seed(seed)
        if backend == "flux":
            is_schnell = backend_info.get("is_schnell", False)
            n_steps = 10 if is_schnell else 28
            g_scale = 0.0 if is_schnell else 3.5
            return img2img_pipe(
                prompt=prompt,
                image=init_img,
                strength=strength,
                num_inference_steps=n_steps,
                guidance_scale=g_scale,
                max_sequence_length=256 if is_schnell else 512,
                generator=gen,
            ).images[0]
        else:
            xl_prompt = f"masterpiece, best quality, {prompt}"
            tok_n = len(img2img_pipe.tokenizer(xl_prompt, truncation=False).input_ids)
            if tok_n <= 77:
                return img2img_pipe(
                    prompt=xl_prompt,
                    negative_prompt=neg_prompt,
                    image=init_img,
                    strength=strength,
                    num_inference_steps=28,
                    guidance_scale=guidance_scale,
                    generator=gen,
                ).images[0]
            log(f"[SDXL LONG img2img] {tok_n} tokens -> multi-chunk encode")
            pe, npe, ppe, nppe = encode_sdxl_long_prompt(img2img_pipe, xl_prompt, neg_prompt)
            return img2img_pipe(
                prompt_embeds=pe,
                negative_prompt_embeds=npe,
                pooled_prompt_embeds=ppe,
                negative_pooled_prompt_embeds=nppe,
                image=init_img,
                strength=strength,
                num_inference_steps=28,
                guidance_scale=guidance_scale,
                generator=gen,
            ).images[0]

    # 1. Generate Event CGs (1344x768): txt2img first, then img2img structured canvases after optional FLUX switch
    cg_metrics = metrics.setdefault("cgs", {})

    def _finish_cg(spec: Dict[str, Any], im: Image.Image, t1: float, mode_tag: str) -> None:
        cid = spec["id"]
        out_p = os.path.join(CG_OUT_DIR, f"{cid}.png")
        im_rgb = im.convert("RGB").resize((1344, 768), Image.Resampling.LANCZOS)
        im_rgb.save(out_p, format="PNG")
        cg_metrics[cid] = {
            "file": f"cgs_raw/{cid}.png",
            "size": list(im_rgb.size),
            "bytes": os.path.getsize(out_p),
            "gen_s": round(time.time() - t1, 2),
            "backend": backend,
            "mode": mode_tag,
        }
        log(f"[CG:{mode_tag}] {cid} ({im_rgb.size}) in {cg_metrics[cid]['gen_s']}s")
        save_metrics(metrics)

    for spec in pending_cgs:
        cid = spec["id"]
        if cid in cg_inits:
            continue
        t1 = time.time()
        neg_p = f"{CG_NEG_PROMPT}, {spec['neg_extra']}" if spec.get("neg_extra") else CG_NEG_PROMPT
        im = gen_txt2img(spec["prompt"], neg_p, 1344, 768, spec["seed"])
        _finish_cg(spec, im, t1, "txt2img")

    # Switch cleanly to img2img pipeline when using FLUX (avoids double accelerate cpu_offload hook crash)
    if backend == "flux" and need_any_img2img:
        if txt2img_pipe is not None:
            del txt2img_pipe
            txt2img_pipe = None
            gc.collect()
            torch.cuda.empty_cache()
        from diffusers import FluxImg2ImgPipeline

        load_kw_i2i: Dict[str, Any] = {"torch_dtype": torch.bfloat16}
        if hf_token:
            load_kw_i2i["token"] = hf_token
        img2img_pipe = FluxImg2ImgPipeline.from_pretrained(backend_info["model_id"], **load_kw_i2i)
        if vram_gb < 34.0:
            img2img_pipe.enable_model_cpu_offload()
        else:
            img2img_pipe = img2img_pipe.to("cuda")

    for spec in pending_cgs:
        cid = spec["id"]
        if cid not in cg_inits:
            continue
        init_cg, strength_cg = cg_inits[cid]
        t1 = time.time()
        neg_p = f"{CG_NEG_PROMPT}, {spec['neg_extra']}" if spec.get("neg_extra") else CG_NEG_PROMPT
        im = gen_img2img(spec["prompt"], neg_p, init_cg, strength_cg, spec["seed"], guidance_scale=7.0)
        _finish_cg(spec, im, t1, "img2img_canvas")

    # 2. Generate 2 3D concept front refs anchored via pre-tinted aren_front / skeleton_warrior_front
    p_metrics = metrics.setdefault("portraits", {})
    c_metrics = metrics.setdefault("concepts", {})
    for spec in pending_concepts:
        cid = spec["id"]
        out_p = os.path.join(CONCEPT_OUT_DIR, f"{cid}.png")
        if not input_dir:
            raise FileNotFoundError(f"Input dir missing for concept anchor {spec['anchor']}")
        anchor_p = os.path.join(input_dir, spec["anchor"])
        if not os.path.exists(anchor_p):
            raise FileNotFoundError(f"Missing 3D concept anchor: {anchor_p}")
        base_im = Image.open(anchor_p).convert("RGB").resize((1024, 1024), Image.Resampling.LANCZOS)
        if cid == "kai_front":
            init_im = prepare_kai_concept_init(base_im)
        elif cid == "ranger_captain_front":
            init_im = prepare_ranger_captain_concept_init(base_im)
        else:
            init_im = base_im

        best_score = -1e9
        best_im = None
        best_diag: Dict[str, Any] = {}
        t1 = time.time()
        candidates = []
        for s_idx, att in enumerate(spec["attempts"]):
            seed = att["seed"]
            strength = att["strength"]
            raw_im = gen_img2img(spec["prompt"], spec["neg"], init_im, strength, seed, guidance_scale=7.5)
            clean_im = clean_white_studio_bg(raw_im)
            sc, diag = score_3d_concept_candidate(cid, clean_im)
            candidates.append({"seed": seed, "strength": strength, **diag})
            log(f"[CONCEPT CANDIDATE] {cid} seed={seed} strength={strength}: score={sc:.3f} diag={diag}")
            if sc > best_score:
                best_score = sc
                best_im = clean_im
                best_diag = {"selected_seed": seed, "selected_strength": strength, **diag}
            if (
                not diag.get("rejected_close_up", False)
                and diag.get("symmetry_iou", 0.0) >= 0.78
                and diag.get("height_frac", 0.0) >= 0.68
                and (cid != "ranger_captain_front" or (diag.get("dark_socket_frac", 0.0) >= 0.03 and diag.get("ivory_rib_frac", 0.0) >= 0.12))
                and (cid != "kai_front" or (diag.get("blue_eye_frac", 0.0) >= 0.10 and diag.get("yellow_eye_frac", 1.0) <= 0.08))
            ):
                break
        assert best_im is not None
        best_im.save(out_p, format="PNG")
        c_metrics[cid] = {
            "file": f"concepts/{cid}.png",
            "anchor": spec["anchor"],
            "size": list(best_im.size),
            "gen_s": round(time.time() - t1, 2),
            "selected": best_diag,
            "candidates": candidates,
        }
        log(f"[CONCEPT] {cid} selected seed={best_diag.get('selected_seed')} in {c_metrics[cid]['gen_s']}s")
        save_metrics(metrics)

    # 3. Generate 11 derived 512x512 portraits anchored to existing *_0.png / *_3.png with deterministic expr guides
    for spec in pending_derived:
        pid = spec["id"]
        if not input_dir:
            raise FileNotFoundError(f"Input dir missing for anchor {spec['anchor']}")
        anchor_p = os.path.join(input_dir, spec["anchor"])
        if not os.path.exists(anchor_p):
            raise FileNotFoundError(f"Missing anchor portrait: {anchor_p}")
        raw_anchor = Image.open(anchor_p).convert("RGB").resize((1024, 1024), Image.Resampling.LANCZOS)
        init_im = prepare_portrait_expr_init(pid, raw_anchor)
        prompt = f"{spec['desc']}, {PORTRAIT_STYLE_SUFFIX}"
        neg_p = f"{PORTRAIT_NEG}, {spec['neg_extra']}" if spec.get("neg_extra") else PORTRAIT_NEG
        gs = float(spec.get("guidance_scale", 6.5))
        t1 = time.time()
        out_im = gen_img2img(prompt, neg_p, init_im, spec["strength"], spec["seed"], guidance_scale=gs)
        out_512 = normalize_parchment_bg(out_im.convert("RGB").resize((512, 512), Image.Resampling.LANCZOS))
        out_p = os.path.join(PORTRAIT_OUT_DIR, f"{pid}.png")
        out_512.save(out_p, format="PNG")
        p_metrics[pid] = {
            "file": f"portraits/{pid}.png",
            "anchor": spec["anchor"],
            "size": list(out_512.size),
            "gen_s": round(time.time() - t1, 2),
        }
        log(f"[PORTRAIT] {pid} from {spec['anchor']} in {p_metrics[pid]['gen_s']}s")
        save_metrics(metrics)

    # 4. Generate kai_0 via img2img anchored on palette-shifted aren_0.png so Kai matches cel-shaded parchment style
    if need_kai0:
        if not input_dir:
            raise FileNotFoundError("Input dir missing for kai_0 anchor aren_0.png")
        aren0_p = os.path.join(input_dir, "aren_0.png")
        if not os.path.exists(aren0_p):
            raise FileNotFoundError(f"Missing kai_0 anchor portrait: {aren0_p}")
        aren0_1024 = Image.open(aren0_p).convert("RGB").resize((1024, 1024), Image.Resampling.LANCZOS)
        kai_init = prepare_kai_portrait_init(aren0_1024)
        t1 = time.time()
        im_k0 = gen_img2img(KAI_BASE_PROMPT, KAI_BASE_NEG, kai_init, 0.56, 9600, guidance_scale=7.5)
        im_k0_512 = normalize_parchment_bg(im_k0.convert("RGB").resize((512, 512), Image.Resampling.LANCZOS))
        im_k0_512.save(kai0_path, format="PNG")
        p_metrics["kai_0"] = {
            "file": "portraits/kai_0.png",
            "anchor": "aren_0.png (palette-shifted)",
            "size": list(im_k0_512.size),
            "gen_s": round(time.time() - t1, 2),
        }
        log(f"[PORTRAIT] kai_0 from palette-shifted aren_0 in {p_metrics['kai_0']['gen_s']}s")
        save_metrics(metrics)

    # 5. Derive kai_{1,2,3,5,6} anchored to kai_0.png
    if pending_kai_derived:
        assert os.path.exists(kai0_path), "kai_0.png must exist before deriving kai_1..6"
        kai0_1024 = Image.open(kai0_path).convert("RGB").resize((1024, 1024), Image.Resampling.LANCZOS)
        for spec in pending_kai_derived:
            pid = spec["id"]
            init_im = prepare_portrait_expr_init(pid, kai0_1024)
            prompt = f"{spec['desc']}, {PORTRAIT_STYLE_SUFFIX}"
            neg_p = f"{KAI_PORTRAIT_NEG}, {spec['neg_extra']}" if spec.get("neg_extra") else KAI_PORTRAIT_NEG
            gs = float(spec.get("guidance_scale", 7.5))
            t1 = time.time()
            out_im = gen_img2img(prompt, neg_p, init_im, spec["strength"], spec["seed"], guidance_scale=gs)
            out_512 = normalize_parchment_bg(out_im.convert("RGB").resize((512, 512), Image.Resampling.LANCZOS))
            out_p = os.path.join(PORTRAIT_OUT_DIR, f"{pid}.png")
            out_512.save(out_p, format="PNG")
            p_metrics[pid] = {
                "file": f"portraits/{pid}.png",
                "anchor": "kai_0.png",
                "size": list(out_512.size),
                "gen_s": round(time.time() - t1, 2),
            }
            log(f"[PORTRAIT] {pid} from kai_0 in {p_metrics[pid]['gen_s']}s")
            save_metrics(metrics)

    # Unload diffusion completely before /content/hy310 Hunyuan3D-2.1
    del img2img_pipe
    del txt2img_pipe
    gc.collect()
    if torch.cuda.is_available():
        torch.cuda.empty_cache()
        free_gb = round(torch.cuda.mem_get_info()[0] / (1024**3), 2)
        log(f"Unloaded diffusion pipeline; free CUDA VRAM: {free_gb} GB")


def ensure_hy310_env(metrics: Dict[str, Any]) -> None:
    """Reuse or build /content/hy310 Python 3.10 venv + Hunyuan3D-2.1 (matching Round 4 Part 2)."""
    t0 = time.time()
    os.makedirs(WORK_DIR, exist_ok=True)
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(MODEL_OUT_DIR, exist_ok=True)

    ckpt_dir = os.path.join(REPO_DIR, "hy3dpaint", "ckpt")
    esrgan_pth = os.path.join(ckpt_dir, "RealESRGAN_x4plus.pth")
    top_ckpt = os.path.join(REPO_DIR, "ckpt")

    if os.path.exists(VENV_PY) and os.path.isdir(REPO_DIR):
        if os.path.exists(esrgan_pth) and os.path.getsize(esrgan_pth) >= 50_000_000:
            if not os.path.exists(top_ckpt) and os.path.exists(ckpt_dir):
                os.symlink(ckpt_dir, top_ckpt)
            probe = subprocess.run([VENV_PY, "-c", VERIFY_HY310_CODE], cwd=REPO_DIR, capture_output=True, text=True)
            if probe.returncode == 0:
                log(f"Reusing existing /content/hy310 environment: {probe.stdout.strip()}")
                metrics["hy310_env_reused"] = True
                metrics["timings_s"]["hy310_env_setup_s"] = round(time.time() - t0, 2)
                return
            log(f"Existing /content/hy310 probe failed, rebuilding: {probe.stderr[-400:]}")
            metrics["failures"].append(f"existing /content/hy310 probe failed: {probe.stderr[-300:]}")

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
        env_cr["TORCH_CUDA_ARCH_LIST"] = "8.9;8.6;8.0;7.5"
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
    metrics["timings_s"]["hy310_env_setup_s"] = round(time.time() - t0, 2)


def run_hy310_worker(only_set: Optional[set[str]], force: bool) -> None:
    """Runs inside /content/hy310/bin/python with cwd=/content/Hunyuan3D-2.1."""
    import bpy  # noqa: F401 - MUST import before pymeshlab/numba so libembree4 binds cleanly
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

    metrics = json.load(open(METRICS_FILE, "r", encoding="utf-8"))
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
        bin_data = data[20 + json_len + 8 :]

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
            raw = bin_data[bv.get("byteOffset", 0) : bv.get("byteOffset", 0) + bv["byteLength"]]
            pil_im = Image.open(io.BytesIO(raw))
            tex_sizes[im.get("name") or f"image_{idx}"] = [int(pil_im.size[0]), int(pil_im.size[1])]

        return {
            "file_bytes": int(len(data)),
            "sha256": sha256_file(glb_path),
            "final_glb_faces": total_faces,
            "final_glb_verts": total_verts,
            "texture": tex_sizes,
            "external_uris": external_uris,
            "has_2048x2048": any(w == 2048 and h == 2048 for (w, h) in tex_sizes.values()),
        }

    def decimate_mesh(dense_glb: str, dec_obj_path: str, target_faces: int) -> Dict[str, Any]:
        t0 = time.time()
        ms = pymeshlab.MeshSet()
        ms.load_new_mesh(dense_glb)
        for fn in ("meshing_remove_connected_component_by_face_number", "remove_isolated_pieces_wrt_face_num"):
            if hasattr(ms, fn):
                try:
                    getattr(ms, fn)(mincomponentsize=60)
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
                ms.save_current_mesh(dec_obj_path)
                dec_done = True
                break
        if not dec_done:
            tm_d = trimesh.load(dense_glb, force="mesh")
            tm_d.simplify_quadric_decimation(face_count=target_faces).export(dec_obj_path)
        dec_tm = trimesh.load(dec_obj_path, force="mesh")
        info = {
            "decimate_s": round(time.time() - t0, 2),
            "decimated_faces": int(len(dec_tm.faces)),
            "decimated_verts": int(len(dec_tm.vertices)),
        }
        del dec_tm
        gc.collect()
        return info

    selected_assets = [a for a in HY3D_ASSETS if only_set is None or a["name"] in only_set]
    models_metrics = metrics.setdefault("models_3d", {})
    pending_rgba, pending_shape = [], []

    for a in selected_assets:
        name = a["name"]
        front_path = os.path.join(CONCEPT_OUT_DIR, a["image"])
        if not os.path.exists(front_path) and resolve_input_dir():
            cand = os.path.join(resolve_input_dir(), a["image"])
            if os.path.exists(cand):
                front_path = cand
        assert os.path.exists(front_path), f"Missing 3D concept input image: {front_path}"
        a["_front_path"] = front_path

        rgba_path = os.path.join(WORK_DIR, f"{name}_front_rgba.png")
        dec_obj_path = os.path.join(WORK_DIR, f"{name}_shape_{a['target_faces']}.obj")
        models_metrics.setdefault(name, {"name": name, "target_faces": a["target_faces"], "status": "pending"})

        if force or not (os.path.exists(rgba_path) and os.path.getsize(rgba_path) > 10_000):
            pending_rgba.append(a)
        if force or not (os.path.exists(dec_obj_path) and os.path.getsize(dec_obj_path) > 50_000):
            pending_shape.append(a)

    if pending_rgba:
        rembg = BackgroundRemover()
        for a in pending_rgba:
            name = a["name"]
            rgba_path = os.path.join(WORK_DIR, f"{name}_front_rgba.png")
            raw_im = Image.open(a["_front_path"]).convert("RGB")
            rgba_im = rembg(raw_im).convert("RGBA")
            arr = np.array(rgba_im)
            arr[arr[:, :, 3] < 24, 3] = 0
            models_metrics[name]["rgba_opaque_pct"] = round(float((arr[:, :, 3] >= 24).mean() * 100.0), 2)
            Image.fromarray(arr).save(rgba_path)
            log(f"[REMBG 3D] {name}: opaque={models_metrics[name]['rgba_opaque_pct']}%")
        del rembg
        gc.collect()
        save_metrics(metrics)

    if pending_shape:
        t_sl = time.time()
        pipe_shape = Hunyuan3DDiTFlowMatchingPipeline.from_pretrained("tencent/Hunyuan3D-2.1")
        metrics["timings_s"]["hy3d_shape_load_s"] = round(time.time() - t_sl, 2)
        for idx, a in enumerate(pending_shape):
            name = a["name"]
            rgba_path = os.path.join(WORK_DIR, f"{name}_front_rgba.png")
            dense_glb = os.path.join(WORK_DIR, f"{name}_shape_dense_raw.glb")
            dec_obj = os.path.join(WORK_DIR, f"{name}_shape_{a['target_faces']}.obj")
            t0 = time.time()
            torch.manual_seed(42 + idx)
            dense_mesh = pipe_shape(image=Image.open(rgba_path).convert("RGBA"))[0]
            dense_mesh.export(dense_glb)
            shape_s = round(time.time() - t0, 2)
            df, dv = int(len(dense_mesh.faces)), int(len(dense_mesh.vertices))
            del dense_mesh
            gc.collect()
            torch.cuda.empty_cache()
            dec_info = decimate_mesh(dense_glb, dec_obj, a["target_faces"])
            models_metrics[name].update({
                "shape_s": shape_s,
                "dense_faces": df,
                "dense_verts": dv,
                **dec_info,
                "shape_status": "ok",
            })
            log(f"[HY3D SHAPE] {name}: {df} -> {dec_info['decimated_faces']} faces in {shape_s}s")
            save_metrics(metrics)
        del pipe_shape
        gc.collect()
        torch.cuda.empty_cache()

    pending_paint = []
    for a in selected_assets:
        name = a["name"]
        out_glb = os.path.join(MODEL_OUT_DIR, f"hunyuan21_{name}_2048_raw.glb")
        if not force and os.path.exists(out_glb) and os.path.getsize(out_glb) > 100_000:
            try:
                info = inspect_glb_payload(out_glb)
                if info["has_2048x2048"] and not info["external_uris"]:
                    models_metrics[name].update(info)
                    models_metrics[name]["status"] = "ok"
                    log(f"[HY3D PAINT SKIP] {name}: reusing valid {out_glb}")
                    continue
            except Exception:
                pass
        pending_paint.append(a)

    if pending_paint:
        t_pl = time.time()
        conf = Hunyuan3DPaintConfig(max_num_view=6, resolution=512)
        conf.render_size = 2048
        conf.texture_size = 4096
        conf.realesrgan_ckpt_path = "hy3dpaint/ckpt/RealESRGAN_x4plus.pth"
        conf.multiview_cfg_path = "hy3dpaint/cfgs/hunyuan-paint-pbr.yaml"
        conf.custom_pipeline = "hy3dpaint/hunyuanpaintpbr"
        paint_pipe = Hunyuan3DPaintPipeline(conf)
        metrics["timings_s"]["hy3d_paint_load_s"] = round(time.time() - t_pl, 2)

        for a in pending_paint:
            name = a["name"]
            rgba_path = os.path.join(WORK_DIR, f"{name}_front_rgba.png")
            dec_obj = os.path.join(WORK_DIR, f"{name}_shape_{a['target_faces']}.obj")
            out_obj = os.path.join(MODEL_OUT_DIR, f"hunyuan21_{name}_2048_raw.obj")
            out_glb = out_obj.replace(".obj", ".glb")
            t0 = time.time()
            paint_pipe(
                mesh_path=dec_obj,
                image_path=rgba_path,
                output_mesh_path=out_obj,
                use_remesh=False,
                save_glb=True,
            )
            info = inspect_glb_payload(out_glb)
            models_metrics[name].update(info)
            models_metrics[name]["paint_s"] = round(time.time() - t0, 2)
            models_metrics[name]["file"] = f"models_raw/hunyuan21_{name}_2048_raw.glb"
            models_metrics[name]["status"] = "ok" if info["has_2048x2048"] else "warning_non_2048"
            log(f"[HY3D PAINT] {name}: {info['final_glb_faces']} tris, tex={info['texture']} in {models_metrics[name]['paint_s']}s")
            gc.collect()
            torch.cuda.empty_cache()
            save_metrics(metrics)

        del paint_pipe
        gc.collect()
        torch.cuda.empty_cache()

    metrics["models_completed"] = sum(1 for a in HY3D_ASSETS if models_metrics.get(a["name"], {}).get("status") == "ok")
    save_metrics(metrics)


def package_outputs(metrics: Dict[str, Any]) -> None:
    save_metrics(metrics)
    with zipfile.ZipFile(OUT_ZIP, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        for root_dir, _, files in os.walk(OUT_DIR):
            for fn in sorted(files):
                if fn.endswith(".obj") or fn.endswith(".mtl") or fn.endswith(".tmp"):
                    continue
                abs_p = os.path.join(root_dir, fn)
                rel_p = os.path.relpath(abs_p, OUT_DIR).replace("\\", "/")
                zf.write(abs_p, arcname=rel_p)
    metrics["zip_path"] = OUT_ZIP
    metrics["zip_bytes"] = int(os.path.getsize(OUT_ZIP))
    metrics["zip_sha256"] = sha256_file(OUT_ZIP)
    save_metrics(metrics)
    log(f"PACKAGED {OUT_ZIP} ({metrics['zip_bytes']} bytes, sha256={metrics['zip_sha256']})")


def main() -> None:
    parser = argparse.ArgumentParser(description="Round 8 Prologue Colab Batch Pipeline")
    parser.add_argument("--stage", default="all", choices=["all", "2d", "3d"])
    parser.add_argument("--only", default="", help="Optional comma-separated asset IDs to force-regenerate")
    parser.add_argument("--force", action="store_true")
    parser.add_argument("--hy310-worker", action="store_true", help=argparse.SUPPRESS)
    args = parser.parse_args()

    only_set = {x.strip() for x in args.only.split(",") if x.strip()} if args.only else None
    force = args.force or (only_set is not None)

    if args.hy310_worker:
        run_hy310_worker(only_set=only_set, force=force)
        return

    t_all0 = time.time()
    os.makedirs(WORK_DIR, exist_ok=True)
    os.makedirs(OUT_DIR, exist_ok=True)

    if os.path.exists(METRICS_FILE):
        try:
            metrics = json.load(open(METRICS_FILE, "r", encoding="utf-8"))
        except Exception:
            metrics = {}
    else:
        metrics = {}

    metrics.setdefault("failures", [])
    metrics.setdefault("timings_s", {})
    metrics["status"] = "running"
    save_metrics(metrics)

    try:
        if args.stage in ("all", "2d"):
            run_phase_2d(metrics, only_set=only_set, force=force)
            metrics = json.load(open(METRICS_FILE, "r", encoding="utf-8"))

        if args.stage in ("all", "3d"):
            ensure_hy310_env(metrics)
            save_metrics(metrics)
            worker_cmd = [VENV_PY, os.path.abspath(__file__), "--hy310-worker"]
            if args.only:
                worker_cmd.extend(["--only", args.only])
            if force:
                worker_cmd.append("--force")
            run_cmd(worker_cmd, cwd=REPO_DIR)
            metrics = json.load(open(METRICS_FILE, "r", encoding="utf-8"))

        metrics["timings_s"]["total_s"] = round(time.time() - t_all0, 2)
        metrics["status"] = "ok"
        save_metrics(metrics)
        package_outputs(metrics)
    except Exception as exc:
        metrics["status"] = "failed"
        metrics["error"] = repr(exc)
        metrics["failures"].append(repr(exc))
        metrics["traceback"] = traceback.format_exc()[-1500:]
        metrics["timings_s"]["total_s"] = round(time.time() - t_all0, 2)
        save_metrics(metrics)
        raise


if __name__ == "__main__":
    main()
