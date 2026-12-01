#!/usr/bin/env python3
"""Generate v7 neural-matted multi-layer anime CGs for cg_p0_02_wind_resonance & cg_p0_06_kai_lightning_ambush.

Also promotes v5 winners for cg_p0_01_mia_charm (c0) and cg_p0_05_federal_gauge (c3) into
/content/round8_ai_outputs/cgs_raw/. Outputs /content/cg_v7_pair/{cid}_c{0..3}.png,
/content/cg_v7_pair/layers/cutouts_check.jpg, and 2x4 grid /content/cs_cg_v7_pair.jpg.
"""

from __future__ import annotations

import gc
import math
import os
import random
import shutil
import subprocess
import sys
import time
import urllib.request
from typing import Any, Dict, List, Optional, Tuple

import numpy as np
import torch
from diffusers import (
    AutoencoderKL,
    EulerAncestralDiscreteScheduler,
    StableDiffusionXLImg2ImgPipeline,
    StableDiffusionXLInpaintPipeline,
    StableDiffusionXLPipeline,
)
from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT_DIR = "/content/cg_v7_pair"
LAYER_DIR = "/content/cg_v7_pair/layers"
CGS_RAW_DIR = "/content/round8_ai_outputs/cgs_raw"
V5_DIR = "/content/cg_v5_candidates"
GRID_OUT = "/content/cs_cg_v7_pair.jpg"
CUTOUTS_GRID_OUT = "/content/cg_v7_pair/layers/cutouts_check.jpg"
W, H = 1344, 768

ONNX_CANDIDATES = [
    (
        "/content/isnet-anime.onnx",
        "https://github.com/danielgatis/rembg/releases/download/v0.0.0/isnet-anime.onnx",
    ),
    (
        "/content/isnet-general-use.onnx",
        "https://github.com/danielgatis/rembg/releases/download/v0.0.0/isnet-general-use.onnx",
    ),
    (
        "/content/u2net.onnx",
        "https://github.com/danielgatis/rembg/releases/download/v0.0.0/u2net.onnx",
    ),
]


def log(msg: str) -> None:
    print(f"[{time.strftime('%H:%M:%S')}] {msg}", flush=True)


def ensure_onnx_matting_session():
    try:
        import onnxruntime as ort
    except ImportError:
        log("Installing onnxruntime for neural anime matting...")
        subprocess.check_call([sys.executable, "-m", "pip", "install", "-q", "onnxruntime"])
        import onnxruntime as ort

    providers = ["CPUExecutionProvider"]
    for local_path, url in ONNX_CANDIDATES:
        if not os.path.exists(local_path) or os.path.getsize(local_path) < 5_000_000:
            try:
                log(f"Downloading matting model {os.path.basename(local_path)}...")
                urllib.request.urlretrieve(url, local_path)
            except Exception as exc:
                log(f"[WARN] Failed download {url}: {exc}")
                continue
        if os.path.exists(local_path) and os.path.getsize(local_path) >= 5_000_000:
            try:
                sess = ort.InferenceSession(local_path, providers=providers)
                log(f"Loaded neural matting model: {local_path} ({os.path.getsize(local_path)} bytes)")
                return sess, os.path.basename(local_path)
            except Exception as exc:
                log(f"[WARN] Failed InferenceSession on {local_path}: {exc}")
    raise RuntimeError("Unable to load any IS-Net/U2-Net ONNX matting model")


def encode_sdxl_long_prompt(pipe, prompt: str, neg_prompt: str):
    tok1, tok2 = pipe.tokenizer, pipe.tokenizer_2
    enc1, enc2 = pipe.text_encoder, pipe.text_encoder_2
    device = enc1.device

    def _chunks(tok, text: str) -> List[List[int]]:
        ids = tok(text, truncation=False, add_special_tokens=False).input_ids
        bos = tok.bos_token_id if tok.bos_token_id is not None else 49406
        eos = tok.eos_token_id if tok.eos_token_id is not None else 49407
        pad = tok.pad_token_id if tok.pad_token_id is not None else eos
        res = []
        for i in range(0, max(1, len(ids)), 75):
            sub = [bos] + ids[i : i + 75] + [eos]
            if len(sub) < 77:
                sub += [pad] * (77 - len(sub))
            res.append(sub[:77])
        return res

    c1p, c2p = _chunks(tok1, prompt), _chunks(tok2, prompt)
    c1n, c2n = _chunks(tok1, neg_prompt), _chunks(tok2, neg_prompt)
    n_chunks = max(len(c1p), len(c2p), len(c1n), len(c2n))

    def _pad(ch, tok):
        bos = tok.bos_token_id if tok.bos_token_id is not None else 49406
        eos = tok.eos_token_id if tok.eos_token_id is not None else 49407
        pad = tok.pad_token_id if tok.pad_token_id is not None else eos
        empty = [bos, eos] + [pad] * 75
        while len(ch) < n_chunks:
            ch.append(empty)
        return torch.tensor(ch, dtype=torch.long, device=device)

    with torch.no_grad():
        o1p = enc1(_pad(c1p, tok1), output_hidden_states=True).hidden_states[-2]
        o2po = enc2(_pad(c2p, tok2), output_hidden_states=True)
        o2p = o2po.hidden_states[-2]
        pp = getattr(o2po, "text_embeds", o2po[0])[0:1]

        o1n = enc1(_pad(c1n, tok1), output_hidden_states=True).hidden_states[-2]
        o2no = enc2(_pad(c2n, tok2), output_hidden_states=True)
        o2n = o2no.hidden_states[-2]
        pn = getattr(o2no, "text_embeds", o2no[0])[0:1]

    ep = torch.cat([o1p, o2p], dim=-1).reshape(1, n_chunks * 77, -1)
    en = torch.cat([o1n, o2n], dim=-1).reshape(1, n_chunks * 77, -1)
    return ep, en, pp, pn


def _needs_long_prompt(pipe, prompt: str, neg: str) -> bool:
    return max(
        len(pipe.tokenizer(prompt, truncation=False).input_ids),
        len(pipe.tokenizer_2(prompt, truncation=False).input_ids),
        len(pipe.tokenizer(neg, truncation=False).input_ids),
        len(pipe.tokenizer_2(neg, truncation=False).input_ids),
    ) > 77


def run_txt2img(pipe, prompt: str, neg: str, w: int, h: int, seed: int, steps: int = 28, gs: float = 6.5) -> Image.Image:
    gen = torch.Generator(device="cpu").manual_seed(seed)
    if not _needs_long_prompt(pipe, prompt, neg):
        return pipe(
            prompt=prompt, negative_prompt=neg, width=w, height=h,
            num_inference_steps=steps, guidance_scale=gs, generator=gen,
        ).images[0]
    ep, en, pp, pn = encode_sdxl_long_prompt(pipe, prompt, neg)
    return pipe(
        prompt_embeds=ep, negative_prompt_embeds=en,
        pooled_prompt_embeds=pp, negative_pooled_prompt_embeds=pn,
        width=w, height=h, num_inference_steps=steps, guidance_scale=gs, generator=gen,
    ).images[0]


def run_img2img(pipe, prompt: str, neg: str, init_im: Image.Image, strength: float, seed: int, steps: int = 28, gs: float = 6.5) -> Image.Image:
    gen = torch.Generator(device="cpu").manual_seed(seed)
    if not _needs_long_prompt(pipe, prompt, neg):
        return pipe(
            prompt=prompt, negative_prompt=neg, image=init_im, strength=strength,
            num_inference_steps=steps, guidance_scale=gs, generator=gen,
        ).images[0]
    ep, en, pp, pn = encode_sdxl_long_prompt(pipe, prompt, neg)
    return pipe(
        prompt_embeds=ep, negative_prompt_embeds=en,
        pooled_prompt_embeds=pp, negative_pooled_prompt_embeds=pn,
        image=init_im, strength=strength, num_inference_steps=steps, guidance_scale=gs, generator=gen,
    ).images[0]


def run_inpaint(
    pipe,
    prompt: str,
    neg: str,
    init_im: Image.Image,
    mask_im: Image.Image,
    strength: float,
    seed: int,
    steps: int = 32,
    gs: float = 6.5,
) -> Image.Image:
    gen = torch.Generator(device="cpu").manual_seed(seed)
    w, h = init_im.size
    if not _needs_long_prompt(pipe, prompt, neg):
        return pipe(
            prompt=prompt, negative_prompt=neg, image=init_im, mask_image=mask_im,
            width=w, height=h, strength=strength, num_inference_steps=steps,
            guidance_scale=gs, generator=gen,
        ).images[0]
    ep, en, pp, pn = encode_sdxl_long_prompt(pipe, prompt, neg)
    return pipe(
        prompt_embeds=ep, negative_prompt_embeds=en,
        pooled_prompt_embeds=pp, negative_pooled_prompt_embeds=pn,
        image=init_im, mask_image=mask_im, width=w, height=h,
        strength=strength, num_inference_steps=steps, guidance_scale=gs, generator=gen,
    ).images[0]


def neural_anime_cutout(
    sess,
    pil_img: Image.Image,
    target_h: int,
    max_w: Optional[int] = None,
) -> Tuple[Image.Image, Dict[str, float]]:
    """Run IS-Net neural matting, clean fringes, crop tight bbox, and return metrics."""
    im_rgb = pil_img.convert("RGB")
    inp = sess.get_inputs()[0]
    in_name = inp.name
    in_shape = inp.shape
    mh = int(in_shape[2]) if isinstance(in_shape[2], int) else 1024
    mw = int(in_shape[3]) if isinstance(in_shape[3], int) else 1024

    resized = im_rgb.resize((mw, mh), Image.Resampling.BILINEAR)
    arr_in = np.asarray(resized, dtype=np.float32) / 255.0 - 0.5
    tensor_in = np.transpose(arr_in, (2, 0, 1))[None, :, :, :].astype(np.float32)
    out = sess.run(None, {in_name: tensor_in})[0]
    pred = np.squeeze(out).astype(np.float32)
    if pred.ndim == 3:
        pred = pred[0]
    pmin, pmax = float(pred.min()), float(pred.max())
    pred_norm = (pred - pmin) / max(1e-6, pmax - pmin)

    raw_bin = pred_norm >= 0.5
    opaque_ratio = float(raw_bin.mean())
    top_b = float(raw_bin[:6, :].mean())
    left_b = float(raw_bin[:, :6].mean())
    right_b = float(raw_bin[:, -6:].mean())
    border_max = max(top_b, left_b, right_b)

    mask_u8 = np.clip(np.rint(pred_norm * 255.0), 0, 255).astype(np.uint8)
    mask_im = Image.fromarray(mask_u8, mode="L").resize(im_rgb.size, Image.Resampling.BILINEAR)
    a_arr = np.asarray(mask_im, dtype=np.uint8).copy()
    a_arr[a_arr < 36] = 0

    a_im = Image.fromarray(a_arr, mode="L")
    a_erode = a_im.filter(ImageFilter.MinFilter(3))
    a_blur = a_erode.filter(ImageFilter.GaussianBlur(radius=1.5))
    alpha_f = np.minimum(np.asarray(a_erode, dtype=np.float32), np.asarray(a_blur, dtype=np.float32))
    alpha_u8 = np.clip(np.rint(alpha_f), 0, 255).astype(np.uint8)

    # Interior-to-edge RGB de-fringing (pulls solid interior foreground color onto translucent rim)
    rgb_u8 = np.asarray(im_rgb, dtype=np.uint8)
    core_mask = alpha_f >= 210.0
    if core_mask.any():
        core_f = core_mask.astype(np.float32)
        core_rgb = (rgb_u8.astype(np.float32) * core_f[:, :, None]).astype(np.uint8)
        bleed_rgb = np.asarray(
            Image.fromarray(core_rgb, mode="RGB").filter(ImageFilter.GaussianBlur(radius=3.5)),
            dtype=np.float32,
        )
        bleed_w = np.asarray(
            Image.fromarray(np.clip(core_f * 255.0, 0, 255).astype(np.uint8), mode="L").filter(
                ImageFilter.GaussianBlur(radius=3.5)
            ),
            dtype=np.float32,
        ) / 255.0
        bleed_col = bleed_rgb / np.maximum(bleed_w[:, :, None], 1e-4)
        valid_bleed = (bleed_w > 0.02)[:, :, None]
        rim = ((alpha_f > 0.0) & (alpha_f < 225.0))[:, :, None] & valid_bleed
        rgb_clean = np.where(rim, np.clip(np.rint(bleed_col), 0, 255).astype(np.uint8), rgb_u8)
    else:
        rgb_clean = rgb_u8

    rgba = np.zeros((im_rgb.height, im_rgb.width, 4), dtype=np.uint8)
    rgba[:, :, :3] = rgb_clean
    rgba[:, :, 3] = alpha_u8
    cut = Image.fromarray(rgba, mode="RGBA")

    bbox_mask = Image.fromarray(np.where(alpha_u8 >= 24, 255, 0).astype(np.uint8), mode="L")
    bbox = bbox_mask.getbbox()
    if bbox:
        cut = cut.crop(bbox)

    scale = target_h / float(max(1, cut.height))
    if max_w is not None and cut.width * scale > max_w:
        scale = max_w / float(max(1, cut.width))
    tw = max(1, int(round(cut.width * scale)))
    th = max(1, int(round(cut.height * scale)))
    cut_resized = cut.resize((tw, th), Image.Resampling.LANCZOS)

    metrics = {
        "opaque_ratio": round(opaque_ratio, 4),
        "border_max": round(border_max, 4),
        "top_b": round(top_b, 4),
        "left_b": round(left_b, 4),
        "right_b": round(right_b, 4),
    }
    return cut_resized, metrics


def generate_gated_hero_cutout(
    p_txt,
    sess,
    name: str,
    prompt: str,
    neg: str,
    base_seed: int,
    target_h: int,
    max_w: Optional[int] = None,
    max_tries: int = 4,
) -> Tuple[Image.Image, Image.Image, Dict[str, float], int]:
    """Generate a solo character on neutral grey and pass neural matting quality gate with retry."""
    best_pack = None
    best_score = -1e9
    for attempt in range(max_tries):
        s = base_seed + attempt * 17
        raw_im = run_txt2img(p_txt, prompt, neg, 1024, 1024, s, steps=28, gs=6.5)
        cut_im, m = neural_anime_cutout(sess, raw_im, target_h, max_w=max_w)
        passed = (0.09 <= m["opaque_ratio"] <= 0.66) and (m["border_max"] < 0.015)
        score = -m["border_max"] * 10.0 - abs(m["opaque_ratio"] - 0.30)
        log(f"[CUTOUT {name}] try={attempt} seed={s} opaque={m['opaque_ratio']:.3f} border_max={m['border_max']:.4f} pass={passed}")
        if passed:
            return raw_im, cut_im, m, s
        if score > best_score:
            best_score = score
            best_pack = (raw_im, cut_im, m, s)
    assert best_pack is not None
    log(f"[CUTOUT {name}] using best fallback attempt seed={best_pack[3]}")
    return best_pack


def build_clean_meadow_slime_bg(p_inp, src_path: str) -> Image.Image:
    """Erase left/center blonde swordsman cleanly via SDXL inpainting while keeping giant right slime untouched."""
    base = Image.open(src_path).convert("RGB").resize((W, H), Image.Resampling.LANCZOS)
    arr = np.asarray(base, dtype=np.float32).copy()

    # Smooth cosine mask: 1.0 over x=0..745, feather 1.0 -> 0.0 across x=745..815
    mask_x = np.zeros(W, dtype=np.float32)
    mask_x[:745] = 1.0
    for x in range(745, 815):
        t = (x - 745) / 70.0
        mask_x[x] = 0.5 * (1.0 + math.cos(math.pi * t))
    mask_2d = np.repeat(mask_x[None, :], H, axis=0)

    # Synthetic sky-to-horizon-to-meadow vertical gradient + subtle noise on x=0..775 so old sword/glow cannot leak
    synth = np.zeros((H, W, 3), dtype=np.float32)
    sky_top = np.array([118.0, 172.0, 232.0], dtype=np.float32)
    horizon = np.array([236.0, 224.0, 188.0], dtype=np.float32)
    grass_top = np.array([112.0, 174.0, 84.0], dtype=np.float32)
    grass_bot = np.array([86.0, 152.0, 68.0], dtype=np.float32)
    for y in range(H):
        if y <= 430:
            t = y / 430.0
            synth[y, :, :] = sky_top * (1.0 - t) + horizon * t
        else:
            t = (y - 430) / float(H - 1 - 430)
            synth[y, :, :] = grass_top * (1.0 - t) + grass_bot * t

    rng = np.random.default_rng(8701)
    synth += rng.normal(0.0, 12.0, size=synth.shape).astype(np.float32)
    blend_x = np.zeros(W, dtype=np.float32)
    blend_x[:740] = 1.0
    for x in range(740, 795):
        t = (x - 740) / 55.0
        blend_x[x] = 0.5 * (1.0 + math.cos(math.pi * t))
    bx = blend_x[None, :, None]
    init_arr = np.clip(np.rint(arr * (1.0 - bx) + synth * bx), 0, 255).astype(np.uint8)

    init_im = Image.fromarray(init_arr, mode="RGB")
    mask_im = Image.fromarray(np.clip(np.rint(mask_2d * 255.0), 0, 255).astype(np.uint8), mode="L")
    init_im.save(os.path.join(LAYER_DIR, "02_meadow_inpaint_init.png"))
    mask_im.save(os.path.join(LAYER_DIR, "02_meadow_inpaint_mask.png"))

    out = run_inpaint(
        p_inp,
        "masterpiece, best quality, newest, anime background art, no humans, sunlit lush green grassy hillside meadow on left and center, distant blue fantasy mountains, bright blue sky with soft white cumulus clouds, wind-swept grass",
        "1boy, 1girl, human, character, knight, armor, sword, green beam on left, brown pillar, wooden block, wall, building, text",
        init_im,
        mask_im,
        strength=0.96,
        seed=8701,
        steps=32,
        gs=6.5,
    )
    return out.convert("RGB")


def soft_clamp_left_alpha(cut_rgba: Image.Image, canvas_x0: int, fade_start_x: int = 480, fade_end_x: int = 505) -> Image.Image:
    """Fade any leftmost stray alpha before canvas_x=505 so Aren never clips Lina's face."""
    arr = np.asarray(cut_rgba, dtype=np.float32).copy()
    for lx in range(arr.shape[1]):
        cx = canvas_x0 + lx
        if cx <= fade_start_x:
            arr[:, lx, 3] = 0.0
        elif cx < fade_end_x:
            t = (cx - fade_start_x) / float(fade_end_x - fade_start_x)
            arr[:, lx, 3] *= 0.5 * (1.0 - math.cos(math.pi * t))
    return Image.fromarray(np.clip(np.rint(arr), 0, 255).astype(np.uint8), mode="RGBA")


def paint_02_ground_and_fx(comp_rgba: Image.Image, boots: List[Tuple[int, int, int]]) -> Image.Image:
    """Add soft olive boot shadows, sunlit grass blade strokes, and strictly non-face-covering wind/starlight VFX."""
    canvas = comp_rgba.copy()

    # 1. Soft dark-olive contact shadows under boots
    shad = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shad)
    for cx, by, rx in boots:
        sd.ellipse([cx - rx, by - 14, cx + rx, by + 10], fill=(30, 56, 26, 138))
    shad = shad.filter(ImageFilter.GaussianBlur(radius=9))
    canvas = Image.alpha_composite(canvas, shad)

    # 2. Wind-swept sunlit grass blades over bottom ~14px of boots
    grass = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd = ImageDraw.Draw(grass)
    rng = random.Random(8742)
    for cx, by, rx in boots:
        for _ in range(28):
            bx = rng.randint(cx - rx - 15, cx + rx + 15)
            h_b = rng.randint(12, 24)
            col = (rng.randint(76, 118), rng.randint(152, 198), rng.randint(54, 88), 225)
            gd.line([(bx, by + 6), (bx + rng.randint(4, 14), by + 6 - h_b)], fill=col, width=rng.randint(2, 4))
    canvas = Image.alpha_composite(canvas, grass)

    # 3. Clean emerald-cyan wind crescent slash strictly x=770..1075, y=210..595 + high gold starlight motes y=95..175
    fx = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    fd = ImageDraw.Draw(fx)
    fd.arc([770, 210, 1075, 595], start=285, end=72, fill=(72, 238, 178, 175), width=26)
    fd.arc([788, 226, 1062, 580], start=295, end=66, fill=(190, 255, 228, 200), width=10)
    # Starlight motes from Lina's staff tip region curving strictly ABOVE hero heads (y=95..175)
    mote_pts = [(465, 195), (520, 152), (590, 122), (668, 104), (745, 114), (810, 154), (860, 240)]
    for mx, my in mote_pts:
        fd.ellipse([mx - 12, my - 12, mx + 12, my + 12], fill=(255, 234, 132, 160))
    fx_blur = fx.filter(ImageFilter.GaussianBlur(radius=9))

    core = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    cd = ImageDraw.Draw(core)
    cd.arc([794, 232, 1054, 574], start=300, end=62, fill=(228, 255, 244, 215), width=4)
    for mx, my in mote_pts:
        cd.ellipse([mx - 4, my - 4, mx + 4, my + 4], fill=(255, 250, 210, 230))
        cd.line([(mx - 9, my), (mx + 9, my)], fill=(255, 245, 180, 190), width=2)
        cd.line([(mx, my - 9), (mx, my + 9)], fill=(255, 245, 180, 190), width=2)

    out = Image.alpha_composite(canvas, fx_blur)
    return Image.alpha_composite(out, core).convert("RGB")


def make_rectilinear_mill_guide(seed: int) -> Image.Image:
    """Create a strictly rectilinear dark watermill color guide (NO ellipses, NO glowing floor blobs)."""
    arr = np.zeros((H, W, 3), dtype=np.float32)

    # Stone brick back wall (y=0..495) with faint cool-indigo gradient
    for y in range(495):
        t = y / 495.0
        col = np.array([20.0 + 10.0 * t, 25.0 + 12.0 * t, 39.0 + 16.0 * t], dtype=np.float32)
        if (y // 44) % 2 == 0:
            col += np.array([2.0, 2.5, 3.5], dtype=np.float32)
        arr[y, :, :] = col

    # Perspective dark stone flagstone floor (y=495..768)
    for y in range(495, H):
        t = (y - 495) / float(H - 1 - 495)
        arr[y, :, :] = np.array([36.0 + 12.0 * t, 43.0 + 13.0 * t, 60.0 + 16.0 * t], dtype=np.float32)

    im = Image.fromarray(np.clip(np.rint(arr), 0, 255).astype(np.uint8), mode="RGB")
    dr = ImageDraw.Draw(im)
    # Far-left and far-right vertical iron-stone support columns
    dr.rectangle([55, 0, 110, 520], fill=(32, 34, 42))
    dr.rectangle([1235, 0, 1290, 520], fill=(32, 34, 42))
    # Edge-to-edge straight horizontal dark iron-and-timber catwalk bridge across upper third (y=258..312)
    dr.rectangle([0, 258, W, 286], fill=(56, 44, 34))   # timber deck
    dr.rectangle([0, 286, W, 312], fill=(26, 30, 40))   # steel I-beam girder
    dr.rectangle([0, 220, W, 226], fill=(38, 44, 54))   # thin top handrail bar

    im = im.filter(ImageFilter.GaussianBlur(radius=22))
    out_arr = np.asarray(im, dtype=np.float32)
    rng = np.random.default_rng(seed)
    out_arr += rng.normal(0.0, 12.0, size=out_arr.shape).astype(np.float32)
    return Image.fromarray(np.clip(np.rint(out_arr), 0, 255).astype(np.uint8), mode="RGB")


def shade_kai_for_mill(kai_rgba: Image.Image) -> Image.Image:
    """Apply cool dark-indigo ambient lighting + subtle cyan bottom rim from electric floor bolts."""
    arr = np.asarray(kai_rgba, dtype=np.float32).copy()
    h = arr.shape[0]
    arr[:, :, 0] *= 0.76
    arr[:, :, 1] *= 0.82
    arr[:, :, 2] = np.clip(arr[:, :, 2] * 0.94 + 8.0, 0.0, 255.0)
    # Cyan under-rim bounce light stronger near bottom third (crossbow & boots)
    ys = np.linspace(0.12, 1.0, h, dtype=np.float32)[:, None]
    rim = (ys ** 1.7) * 26.0
    arr[:, :, 1] = np.clip(arr[:, :, 1] + rim * 0.55, 0.0, 255.0)
    arr[:, :, 2] = np.clip(arr[:, :, 2] + rim, 0.0, 255.0)
    return Image.fromarray(np.clip(np.rint(arr), 0, 255).astype(np.uint8), mode="RGBA")


def draw_staggered_electric_bolts(canvas_rgba: Image.Image) -> Image.Image:
    """Paint 3 non-collinear perspective feathered crossbow bolts embedded in stone floor + jagged cyan arcs."""
    base = canvas_rgba.copy()
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    solid = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sd = ImageDraw.Draw(solid)
    core = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    cd = ImageDraw.Draw(core)

    # Staggered vertical nock heights (y=446, 382, 430) & radial trajectories aimed from Kai's crossbow (672, 205)
    bolts = [
        (425, 650, 486, 446),  # left foreground close
        (668, 558, 669, 382),  # center midground
        (905, 622, 848, 430),  # right foreground
    ]

    for idx, (tx, ty, nx, ny) in enumerate(bolts):
        vx, vy = nx - tx, ny - ty
        length = math.hypot(vx, vy)
        ux, uy = vx / length, vy / length      # unit along shaft toward nock
        px, py = -uy, ux                       # perpendicular unit

        # Soft cyan bounce pool + dark cracked stone crater around buried tip
        gd.ellipse([tx - 78, ty - 34, tx + 78, ty + 32], fill=(42, 198, 255, 118))
        sd.ellipse([tx - 24, ty - 10, tx + 24, ty + 10], fill=(18, 22, 32, 240))
        for ang in (-2.5, -1.8, -0.7, 0.4, 1.5, 2.4):
            cx1 = int(round(tx + math.cos(ang) * 42.0))
            cy1 = int(round(ty + math.sin(ang) * 16.0))
            sd.line([(tx, ty), (cx1, cy1)], fill=(16, 20, 30, 225), width=2)

        # Glowing aura along arrow shaft
        gd.line([(tx, ty), (nx, ny)], fill=(58, 224, 255, 165), width=16)

        # Dark wood/gunmetal cylindrical shaft (width=10) + steel broadhead collar near tip + crisp cyan groove highlight
        sd.line([(tx, ty), (nx, ny)], fill=(52, 62, 76, 255), width=10)
        cx_c, cy_c = int(round(tx + ux * 26.0)), int(round(ty + uy * 26.0))
        sd.line([(tx, ty), (cx_c, cy_c)], fill=(138, 156, 174, 255), width=11)
        cd.line([(tx + int(round(ux * 10)), ty + int(round(uy * 10))), (nx - int(round(ux * 6)), ny - int(round(uy * 6)))], fill=(185, 245, 255, 235), width=3)

        # Splayed distinct V-shaped glowing cyan-white arrow fletching vanes at the nock
        vane_base_x = nx - ux * 36.0
        vane_base_y = ny - uy * 36.0
        tip_x = nx + ux * 6.0
        tip_y = ny + uy * 6.0
        for side in (-1.0, 1.0):
            poly = [
                (int(round(tip_x)), int(round(tip_y))),
                (int(round(tip_x - ux * 10.0 + px * side * 14.0)), int(round(tip_y - uy * 10.0 + py * side * 14.0))),
                (int(round(vane_base_x + px * side * 12.0)), int(round(vane_base_y + py * side * 12.0))),
                (int(round(vane_base_x)), int(round(vane_base_y))),
            ]
            sd.polygon(poly, fill=(130, 235, 255, 240))
            gd.polygon(poly, fill=(75, 228, 255, 190))
            cd.line(
                [(nx, ny), (int(round(vane_base_x + px * side * 10.0)), int(round(vane_base_y + py * side * 10.0)))],
                fill=(238, 252, 255, 250),
                width=2,
            )

        # Jagged cyan-white electric arcs crackling across flagstones around each impact
        rng = random.Random(8890 + idx * 31)
        for arm in range(4):
            ang = -math.pi * 0.15 + arm * (math.pi * 0.42) + rng.uniform(-0.25, 0.25)
            pts = [(tx, ty)]
            px_cur, py_cur = float(tx), float(ty)
            for _seg in range(4):
                step_r = rng.uniform(22.0, 38.0)
                px_cur += math.cos(ang) * step_r + rng.uniform(-10.0, 10.0)
                py_cur += math.sin(ang) * step_r * 0.45 + rng.uniform(-8.0, 8.0)
                pts.append((int(round(px_cur)), int(round(py_cur))))
            gd.line(pts, fill=(72, 228, 255, 230), width=6)
            cd.line(pts, fill=(235, 253, 255, 250), width=2)

    # Inter-bolt floor arc linking craters cleanly
    pts_link = [(425, 650), (505, 616), (578, 594), (668, 558), (748, 596), (828, 608), (905, 622)]
    gd.line(pts_link, fill=(78, 230, 255, 210), width=6)
    cd.line(pts_link, fill=(232, 252, 255, 240), width=2)

    glow_blur = glow.filter(ImageFilter.GaussianBlur(radius=10))
    out = Image.alpha_composite(base, glow_blur)
    out = Image.alpha_composite(out, solid)
    out = Image.alpha_composite(out, core)
    return out.convert("RGB")


def save_cutouts_check_sheet(
    hero_entries: List[Tuple[str, Image.Image, Dict[str, float]]],
    bg_entries: List[Tuple[str, Image.Image]],
) -> None:
    """Save checkerboard contact sheet of all neural cutouts + pre-harmonize bases for QA."""
    tw, th = 336, 336
    # Build checkerboard tile
    chk = Image.new("RGB", (tw, th), (195, 198, 204))
    cd = ImageDraw.Draw(chk)
    cell = 24
    for y in range(0, th, cell):
        for x in range(0, tw, cell):
            if ((x // cell) + (y // cell)) % 2 == 1:
                cd.rectangle([x, y, x + cell - 1, y + cell - 1], fill=(150, 154, 162))

    cols = 4
    rows = 3
    canvas = Image.new("RGB", (cols * tw, rows * (th + 26)), (22, 22, 26))
    dr = ImageDraw.Draw(canvas)

    for i, (lbl, cut_im, m) in enumerate(hero_entries):
        r, c = divmod(i, cols)
        x0, y0 = c * tw, r * (th + 26)
        tile = chk.copy().convert("RGBA")
        fit = cut_im.copy()
        fit.thumbnail((tw - 16, th - 16), Image.Resampling.LANCZOS)
        tile.alpha_composite(fit, ((tw - fit.width) // 2, (th - fit.height) // 2))
        canvas.paste(tile.convert("RGB"), (x0, y0 + 26))
        dr.text((x0 + 6, y0 + 5), f"{lbl} op={m['opaque_ratio']:.2f} brd={m['border_max']:.3f}", fill=(240, 240, 240))

    for j, (lbl, bg_im) in enumerate(bg_entries):
        x0 = j * tw
        y0 = 2 * (th + 26)
        fit_bg = bg_im.convert("RGB").resize((tw, int(round(tw * H / float(W)))), Image.Resampling.LANCZOS)
        canvas.paste(fit_bg, (x0, y0 + 26 + (th - fit_bg.height) // 2))
        dr.text((x0 + 6, y0 + 5), lbl, fill=(240, 240, 240))

    canvas.save(CUTOUTS_GRID_OUT, format="JPEG", quality=90)
    log(f"Saved diagnostic cutout check sheet: {CUTOUTS_GRID_OUT}")


def main() -> None:
    t0 = time.time()
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(LAYER_DIR, exist_ok=True)
    os.makedirs(CGS_RAW_DIR, exist_ok=True)

    # 1. Promote already-approved v5 winners (01_c0 & 05_c3)
    for src_nm, dst_nm in [
        ("cg_p0_01_mia_charm_c0.png", "cg_p0_01_mia_charm.png"),
        ("cg_p0_05_federal_gauge_c3.png", "cg_p0_05_federal_gauge.png"),
    ]:
        sp = os.path.join(V5_DIR, src_nm)
        dp = os.path.join(CGS_RAW_DIR, dst_nm)
        assert os.path.exists(sp), f"Missing v5 winner {sp}"
        shutil.copy2(sp, dp)
        log(f"[PROMOTE V5 WINNER] {sp} -> {dp}")

    # 2. Load neural anime matting model + SDXL pipelines (shared weights, zero extra VRAM)
    mat_sess, mat_name = ensure_onnx_matting_session()
    log(f"Loading animagine-xl-3.1 + sdxl-vae-fp16-fix (matting={mat_name})...")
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
    p_inp = StableDiffusionXLInpaintPipeline.from_pipe(p_txt)
    log(f"Loaded txt2img + img2img + inpaint pipelines in {time.time() - t0:.2f}s")

    tiles: List[Tuple[str, str]] = []
    hero_checks: List[Tuple[str, Image.Image, Dict[str, float]]] = []
    bg_checks: List[Tuple[str, Image.Image]] = []

    # ------------------------------------------------------------------
    # PART 1: cg_p0_02_wind_resonance (c0..c3) via Inpainted Meadow + Neural-Matted Solo Heroes
    # ------------------------------------------------------------------
    meadow_bg = build_clean_meadow_slime_bg(p_inp, os.path.join(V5_DIR, "cg_p0_02_wind_resonance_c1.png"))
    meadow_bg.save(os.path.join(LAYER_DIR, "02_meadow_bg.png"))
    bg_checks.append(("02_meadow_bg", meadow_bg))

    p02_harm_prompt = (
        "masterpiece, best quality, newest, dynamic anime JRPG battle CG, sunlit green grassy hillside, "
        "bearded knight in green armor with fiery shield on left, blonde twintail mage girl in red cape "
        "with crystal staff in mid-left, spiky brown-haired boy in silver armor and blue scarf lunging right "
        "slashing emerald wind sword into giant green slime monster on right"
    )
    p02_harm_neg = (
        "disembodied head, blurred face, faceless, extra limbs, cutout border, rectangle, broom, "
        "female swordsman, skirt, horns, text"
    )

    baron_prompt = (
        "masterpiece, best quality, newest, anime action illustration, 1boy, solo, mature muscular bearded male knight, "
        "open-face green steel helmet showing face and brown beard, forest-green and gold plate armor, "
        "dynamic guard stance facing right, holding heavy kite shield with warm orange flame rim on shield edge, "
        "flat neutral grey background, simple background, no ground"
    )
    baron_neg = "1girl, female, blonde, closed visor, full face mask, huge background explosion, wall, floor, text"

    lina_prompt = (
        "masterpiece, best quality, newest, anime action illustration, 1girl, solo, dynamic spellcasting pose facing right, "
        "cute young mage girl with bright blonde high twintails and red hair ribbons, red hooded cape over white trim tunic, "
        "holding ornate wooden crystal mage staff angled forward-right, clear expressive face, "
        "flat neutral grey background, simple background, no ground"
    )
    lina_neg = "1boy, armor, broom, mop, brush, face covered, glare over face, brown pillar, bookshelf, wall, floor, text"

    aren_prompt = (
        "masterpiece, best quality, newest, anime action illustration, 1boy, solo, handsome young male swordsman, "
        "masculine teenage boy face, short spiky chestnut orange-brown hair, amber eyes, "
        "silver steel breastplate and pauldrons over dark tunic, brown trousers and steel greaves, "
        "fluttering blue scarf, glowing cyan crest on chest, dynamic lunging sword slash pose facing right "
        "swinging glowing emerald-cyan wind sword toward right, flat neutral grey background, simple background, no ground"
    )
    aren_neg = (
        "1girl, female, girl, feminine, skirt, dress, bare thighs, shorts, horns, headdress, tiara, "
        "blonde hair, long hair, radial background rays, wall, floor, text"
    )

    p02_strengths = (0.25, 0.32)
    for set_idx in (0, 1):
        baron_raw, baron_cut, baron_m, _ = generate_gated_hero_cutout(
            p_txt, mat_sess, f"baron_s{set_idx}", baron_prompt, baron_neg, 8710 + set_idx, target_h=485, max_w=300
        )
        lina_raw, lina_cut, lina_m, _ = generate_gated_hero_cutout(
            p_txt, mat_sess, f"lina_s{set_idx}", lina_prompt, lina_neg, 8720 + set_idx, target_h=420, max_w=270
        )
        aren_raw, aren_cut, aren_m, _ = generate_gated_hero_cutout(
            p_txt, mat_sess, f"aren_s{set_idx}", aren_prompt, aren_neg, 8730 + set_idx, target_h=515, max_w=400
        )
        baron_raw.save(os.path.join(LAYER_DIR, f"02_baron_raw_s{set_idx}.png"))
        lina_raw.save(os.path.join(LAYER_DIR, f"02_lina_raw_s{set_idx}.png"))
        aren_raw.save(os.path.join(LAYER_DIR, f"02_aren_raw_s{set_idx}.png"))
        hero_checks.extend([
            (f"baron_s{set_idx}", baron_cut, baron_m),
            (f"lina_s{set_idx}", lina_cut, lina_m),
            (f"aren_s{set_idx}", aren_cut, aren_m),
        ])

        lx = 395 - lina_cut.width // 2
        ly = 568 - lina_cut.height
        bx = max(8, 165 - baron_cut.width // 2)
        by = 733 - baron_cut.height
        ax = 685 - aren_cut.width // 2
        ay = 737 - aren_cut.height

        aren_clamped = soft_clamp_left_alpha(aren_cut, ax, fade_start_x=480, fade_end_x=505)

        comp = meadow_bg.convert("RGBA")
        comp.alpha_composite(lina_cut, (lx, ly))
        comp.alpha_composite(baron_cut, (bx, by))
        comp.alpha_composite(aren_clamped, (ax, ay))

        boots = [
            (lx + lina_cut.width // 2, ly + lina_cut.height - 6, 48),
            (bx + baron_cut.width // 2, by + baron_cut.height - 6, 62),
            (ax + aren_cut.width // 2, ay + aren_cut.height - 6, 72),
        ]
        comp_rgb = paint_02_ground_and_fx(comp, boots)
        comp_rgb.save(os.path.join(LAYER_DIR, f"02_comp_s{set_idx}.png"))
        if set_idx == 0:
            bg_checks.append(("02_comp_s0", comp_rgb))

        for sub_idx, strength in enumerate(p02_strengths):
            cid_idx = set_idx * 2 + sub_idx
            out_im = run_img2img(p_i2i, p02_harm_prompt, p02_harm_neg, comp_rgb, strength, 8740 + cid_idx, steps=28, gs=6.5)
            out_p = os.path.join(OUT_DIR, f"cg_p0_02_wind_resonance_c{cid_idx}.png")
            out_im.convert("RGB").save(out_p, format="PNG")
            tiles.append((f"cg_p0_02_c{cid_idx} (s={strength})", out_p))
            log(f"[V7] cg_p0_02_c{cid_idx} done")

    # ------------------------------------------------------------------
    # PART 2: cg_p0_06_kai_lightning_ambush (c0..c3) via Rectilinear Mill + Neural Kai + 3 Staggered Bolts
    # ------------------------------------------------------------------
    kai_prompt = (
        "masterpiece, best quality, newest, anime action illustration, 1boy, solo, full body crouching low on one knee, "
        "front three-quarter angle looking down toward viewer, spiky silver-white hair, teal goggles on forehead, sharp blue eyes, "
        "dark grey fur-trimmed hooded ranger cloak, aiming a medieval crossbow loaded with glowing cyan electric arrow downward, "
        "flat neutral grey background, simple background, no ground"
    )
    kai_neg = (
        "cat ears, animal ears, chibi blob, back view, facing away, hoverboard, surfboard, stone pedestal, "
        "magic staff, rifle, gun, orange fire, blurry face, text"
    )

    p06_harm_prompt = (
        "masterpiece, best quality, newest, anime visual novel CG, 1boy, dark medieval stone brick watermill interior, "
        "straight iron catwalk overhead, silver-haired boy with goggles in dark hooded cloak crouching on upper catwalk "
        "aiming glowing cyan crossbow downward, three feathered electric crossbow arrows stuck in cracked stone floor below with blue lightning sparks"
    )
    p06_harm_neg = (
        "turret, machine, pedestal, cauldron, curved pipe, arch, hoop, hanging bar, hoverboard, cat ears, orange lightning, text, blurry"
    )

    shaft_bgs: List[Image.Image] = []
    comp6_bases: List[Image.Image] = []
    for set_idx in (0, 1):
        guide_im = make_rectilinear_mill_guide(8800 + set_idx)
        shaft_bg = run_img2img(
            p_i2i,
            "masterpiece, best quality, newest, anime background art, no humans, dark medieval stone brick watermill interior, straight horizontal rusted iron and wooden catwalk bridge across upper third of frame, empty flat cracked dark stone flagstone floor in lower foreground, dim moonlight",
            "1boy, 1girl, human, turret, machine, pedestal, cauldron, pot, reactor, circular tunnel, curved pipe, arch, hoop, ring, chandelier, hanging lamps, furniture, clutter, orange fire, text",
            guide_im,
            strength=0.78,
            seed=8810 + set_idx,
            steps=30,
            gs=6.5,
        )
        shaft_bg.save(os.path.join(LAYER_DIR, f"06_shaft_s{set_idx}.png"))
        shaft_bgs.append(shaft_bg)

        kai_raw, kai_cut, kai_m, _ = generate_gated_hero_cutout(
            p_txt, mat_sess, f"kai_s{set_idx}", kai_prompt, kai_neg, 8820 + set_idx, target_h=280, max_w=320
        )
        kai_raw.save(os.path.join(LAYER_DIR, f"06_kai_raw_s{set_idx}.png"))
        hero_checks.append((f"kai_s{set_idx}", kai_cut, kai_m))

        kai_shaded = shade_kai_for_mill(kai_cut)
        comp6 = shaft_bg.convert("RGBA")

        # Contact shadow on horizontal catwalk deck (y~282)
        c_shad = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        csd = ImageDraw.Draw(c_shad)
        csd.ellipse([672 - 78, 272, 672 + 78, 294], fill=(10, 14, 22, 185))
        c_shad = c_shad.filter(ImageFilter.GaussianBlur(radius=6))
        comp6 = Image.alpha_composite(comp6, c_shad)

        kx = 672 - kai_shaded.width // 2
        ky = max(4, 282 - kai_shaded.height)
        comp6.alpha_composite(kai_shaded, (kx, ky))

        comp6_rgb = draw_staggered_electric_bolts(comp6)
        comp6_rgb.save(os.path.join(LAYER_DIR, f"06_comp_s{set_idx}.png"))
        comp6_bases.append(comp6_rgb)
        if set_idx == 0:
            bg_checks.extend([("06_shaft_s0", shaft_bg), ("06_comp_s0", comp6_rgb)])

    save_cutouts_check_sheet(hero_checks, bg_checks)

    # Generate 06 candidates c0..c3
    # c0, c1 from set 0 (strength 0.24, 0.31)
    for sub_idx, strength in ((0, 0.24), (1, 0.31)):
        out_im = run_img2img(p_i2i, p06_harm_prompt, p06_harm_neg, comp6_bases[0], strength, 8840 + sub_idx, steps=28, gs=6.5)
        out_p = os.path.join(OUT_DIR, f"cg_p0_06_kai_lightning_ambush_c{sub_idx}.png")
        out_im.convert("RGB").save(out_p, format="PNG")
        tiles.append((f"cg_p0_06_c{sub_idx} (s={strength})", out_p))
        log(f"[V7] cg_p0_06_c{sub_idx} done")

    # c2: set 1 lower-floor local arrow+spark inpaint first (y=405..768, feathered 385..430), then global pass s=0.22
    floor_mask = np.zeros((H, W), dtype=np.float32)
    floor_mask[430:, :] = 1.0
    for y in range(385, 430):
        t = (y - 385) / 45.0
        floor_mask[y, :] = 0.5 * (1.0 - math.cos(math.pi * t))
    floor_mask_im = Image.fromarray(np.clip(np.rint(floor_mask * 255.0), 0, 255).astype(np.uint8), mode="L")
    c2_floor = run_inpaint(
        p_inp,
        "three medieval feathered crossbow arrows stuck diagonally into cracked dark stone floor with crackling blue electric lightning sparks, close-up foreground",
        "hanging bar, rack, turret, machine, cauldron, laser, human, orange fire",
        comp6_bases[1],
        floor_mask_im,
        strength=0.40,
        seed=8842,
        steps=28,
        gs=6.5,
    )
    c2_out = run_img2img(p_i2i, p06_harm_prompt, p06_harm_neg, c2_floor, 0.22, 8843, steps=28, gs=6.5)
    c2_p = os.path.join(OUT_DIR, "cg_p0_06_kai_lightning_ambush_c2.png")
    c2_out.convert("RGB").save(c2_p, format="PNG")
    tiles.append(("cg_p0_06_c2 (inp+0.22)", c2_p))
    log("[V7] cg_p0_06_c2 done")

    # c3: set 1 direct global harmonize s=0.28
    c3_out = run_img2img(p_i2i, p06_harm_prompt, p06_harm_neg, comp6_bases[1], 0.28, 8844, steps=28, gs=6.5)
    c3_p = os.path.join(OUT_DIR, "cg_p0_06_kai_lightning_ambush_c3.png")
    c3_out.convert("RGB").save(c3_p, format="PNG")
    tiles.append(("cg_p0_06_c3 (s=0.28)", c3_p))
    log("[V7] cg_p0_06_c3 done")

    del p_inp
    del p_i2i
    del p_txt
    gc.collect()
    torch.cuda.empty_cache()
    if torch.cuda.is_available():
        log(f"Unloaded diffusion; free VRAM={torch.cuda.mem_get_info()[0] / (1024**3):.2f} GB")

    # 2 rows x 4 cols contact sheet
    cols, tw, th = 4, 480, 270
    rows = 2
    canvas = Image.new("RGB", (cols * tw, rows * (th + 24)), (22, 22, 26))
    dr = ImageDraw.Draw(canvas)
    for i, (lbl, p) in enumerate(tiles):
        r, c = divmod(i, cols)
        x0, y0 = c * tw, r * (th + 24)
        im = Image.open(p).convert("RGB").resize((tw, th), Image.Resampling.LANCZOS)
        canvas.paste(im, (x0, y0 + 24))
        dr.text((x0 + 6, y0 + 4), lbl, fill=(242, 242, 242))
    canvas.save(GRID_OUT, format="JPEG", quality=90)
    log(f"DONE V7 PAIR GRID: {GRID_OUT} ({os.path.getsize(GRID_OUT)} bytes) total={time.time() - t0:.2f}s")


if __name__ == "__main__":
    main()
