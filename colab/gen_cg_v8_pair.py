#!/usr/bin/env python3
"""Generate v8 surgical-fix anime CGs for cg_p0_02_wind_resonance & cg_p0_06_kai_lightning_ambush.

Reuses cached v7 raw cutouts/backgrounds in /content/cg_v7_pair/layers/ and /content/isnet-anime.onnx
to address every single visual defect identified by Visual Asset Auditor in cs_cg_v7_pair.jpg.
Outputs /content/cg_v8_pair/{cid}_c{0..3}.png, /content/cg_v8_pair/layers/v8_layers_check.jpg,
and 2x4 grid /content/cs_cg_v8_pair.jpg.
"""

from __future__ import annotations

import gc
import math
import os
import random
import shutil
import time
from typing import Dict, List, Optional, Tuple

import numpy as np
import torch
from diffusers import (
    AutoencoderKL,
    EulerAncestralDiscreteScheduler,
    StableDiffusionXLImg2ImgPipeline,
    StableDiffusionXLInpaintPipeline,
    StableDiffusionXLPipeline,
)
from PIL import Image, ImageDraw, ImageFilter

V7_LAYER_DIR = "/content/cg_v7_pair/layers"
V5_DIR = "/content/cg_v5_candidates"
CGS_RAW_DIR = "/content/round8_ai_outputs/cgs_raw"
OUT_DIR = "/content/cg_v8_pair"
LAYER_DIR = "/content/cg_v8_pair/layers"
GRID_OUT = "/content/cs_cg_v8_pair.jpg"
LAYERS_GRID_OUT = "/content/cg_v8_pair/layers/v8_layers_check.jpg"
ISNET_PATH = "/content/isnet-anime.onnx"
W, H = 1344, 768


def log(msg: str) -> None:
    print(f"[{time.strftime('%H:%M:%S')}] {msg}", flush=True)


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


def _needs_long(pipe, prompt: str, neg: str) -> bool:
    return max(
        len(pipe.tokenizer(prompt, truncation=False).input_ids),
        len(pipe.tokenizer_2(prompt, truncation=False).input_ids),
        len(pipe.tokenizer(neg, truncation=False).input_ids),
        len(pipe.tokenizer_2(neg, truncation=False).input_ids),
    ) > 77


def run_img2img(pipe, prompt: str, neg: str, init_im: Image.Image, strength: float, seed: int, steps: int = 26, gs: float = 6.5) -> Image.Image:
    gen = torch.Generator(device="cpu").manual_seed(seed)
    if not _needs_long(pipe, prompt, neg):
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
    steps: int = 26,
    gs: float = 6.5,
) -> Image.Image:
    gen = torch.Generator(device="cpu").manual_seed(seed)
    w, h = init_im.size
    if not _needs_long(pipe, prompt, neg):
        return pipe(
            prompt=prompt, negative_prompt=neg, image=init_im, mask_image=mask_im,
            width=w, height=h, strength=strength, num_inference_steps=steps, guidance_scale=gs, generator=gen,
        ).images[0]
    ep, en, pp, pn = encode_sdxl_long_prompt(pipe, prompt, neg)
    return pipe(
        prompt_embeds=ep, negative_prompt_embeds=en,
        pooled_prompt_embeds=pp, negative_pooled_prompt_embeds=pn,
        image=init_im, mask_image=mask_im, width=w, height=h,
        strength=strength, num_inference_steps=steps, guidance_scale=gs, generator=gen,
    ).images[0]


def load_isnet_session():
    import onnxruntime as ort
    assert os.path.exists(ISNET_PATH), f"Missing {ISNET_PATH}"
    return ort.InferenceSession(ISNET_PATH, providers=["CPUExecutionProvider"])


def neural_cutout_raw(sess, pil_img: Image.Image) -> Tuple[Image.Image, np.ndarray]:
    """Run IS-Net neural matting, return tight-cropped RGBA and full-image normalized mask."""
    im_rgb = pil_img.convert("RGB")
    inp = sess.get_inputs()[0]
    mh, mw = int(inp.shape[2]), int(inp.shape[3])
    resized = im_rgb.resize((mw, mh), Image.Resampling.BILINEAR)
    arr_in = np.asarray(resized, dtype=np.float32) / 255.0 - 0.5
    tensor_in = np.transpose(arr_in, (2, 0, 1))[None, :, :, :].astype(np.float32)
    pred = np.squeeze(sess.run(None, {inp.name: tensor_in})[0]).astype(np.float32)
    if pred.ndim == 3:
        pred = pred[0]
    pred_norm = (pred - float(pred.min())) / max(1e-6, float(pred.max()) - float(pred.min()))

    mask_u8 = np.clip(np.rint(pred_norm * 255.0), 0, 255).astype(np.uint8)
    mask_im = Image.fromarray(mask_u8).resize(im_rgb.size, Image.Resampling.BILINEAR)
    a_arr = np.asarray(mask_im, dtype=np.uint8).copy()
    a_arr[a_arr < 36] = 0

    a_im = Image.fromarray(a_arr)
    a_erode = a_im.filter(ImageFilter.MinFilter(3))
    a_blur = a_erode.filter(ImageFilter.GaussianBlur(radius=1.5))
    alpha_f = np.minimum(np.asarray(a_erode, dtype=np.float32), np.asarray(a_blur, dtype=np.float32))
    alpha_u8 = np.clip(np.rint(alpha_f), 0, 255).astype(np.uint8)

    rgb_u8 = np.asarray(im_rgb, dtype=np.uint8)
    core_mask = alpha_f >= 210.0
    if core_mask.any():
        core_f = core_mask.astype(np.float32)
        core_rgb = (rgb_u8.astype(np.float32) * core_f[:, :, None]).astype(np.uint8)
        bleed_rgb = np.asarray(Image.fromarray(core_rgb).filter(ImageFilter.GaussianBlur(radius=3.5)), dtype=np.float32)
        bleed_w = np.asarray(Image.fromarray(np.clip(core_f * 255.0, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius=3.5)), dtype=np.float32) / 255.0
        bleed_col = bleed_rgb / np.maximum(bleed_w[:, :, None], 1e-4)
        valid_bleed = (bleed_w > 0.02)[:, :, None]
        rim = ((alpha_f > 0.0) & (alpha_f < 225.0))[:, :, None] & valid_bleed
        rgb_clean = np.where(rim, np.clip(np.rint(bleed_col), 0, 255).astype(np.uint8), rgb_u8)
    else:
        rgb_clean = rgb_u8

    rgba = np.zeros((im_rgb.height, im_rgb.width, 4), dtype=np.uint8)
    rgba[:, :, :3] = rgb_clean
    rgba[:, :, 3] = alpha_u8
    return Image.fromarray(rgba, mode="RGBA"), pred_norm


def resize_and_crop_cutout(rgba: Image.Image, target_h: int, max_w: Optional[int] = None) -> Image.Image:
    a_u8 = np.asarray(rgba.getchannel("A"), dtype=np.uint8)
    bbox = Image.fromarray(np.where(a_u8 >= 24, 255, 0).astype(np.uint8)).getbbox()
    cut = rgba.crop(bbox) if bbox else rgba
    scale = target_h / float(max(1, cut.height))
    if max_w is not None and cut.width * scale > max_w:
        scale = max_w / float(max(1, cut.width))
    return cut.resize((max(1, int(round(cut.width * scale))), max(1, int(round(cut.height * scale)))), Image.Resampling.LANCZOS)


# ------------------------------------------------------------------
# ROW 1 HELPERS (cg_p0_02_wind_resonance)
# ------------------------------------------------------------------

def fix_meadow_slime_crown(p_inp) -> Image.Image:
    """Replace blocky top slime tower spire on 02_meadow_bg with a rounded organic translucent dome + eyes."""
    base = Image.open(os.path.join(V7_LAYER_DIR, "02_meadow_bg.png")).convert("RGB").resize((W, H), Image.Resampling.LANCZOS)
    init = base.copy()
    dr = ImageDraw.Draw(init)

    # Smooth sky sweep over old tall spire top (x=730..1075, y=0..115)
    for y in range(118):
        t = y / 118.0
        col = (int(round(68 * (1 - t) + 128 * t)), int(round(138 * (1 - t) + 190 * t)), int(round(224 * (1 - t) + 236 * t)))
        dr.line([(720, y), (1080, y)], fill=col)

    # Rounded translucent emerald slime dome crown sitting cleanly over main slime mass
    dr.ellipse([782, 95, 1022, 305], fill=(42, 174, 134))
    dr.ellipse([808, 108, 976, 224], fill=(104, 224, 182))
    dr.ellipse([838, 122, 922, 168], fill=(182, 252, 226))
    # Two soft glowing oval monster eyes
    dr.ellipse([858, 198, 886, 232], fill=(252, 246, 176))
    dr.ellipse([918, 198, 946, 232], fill=(252, 246, 176))
    # Soft feather paint area only
    init_blur = init.filter(ImageFilter.GaussianBlur(radius=9))
    base_arr = np.asarray(base, dtype=np.float32)
    init_arr = np.asarray(init_blur, dtype=np.float32)

    mask = np.zeros((H, W), dtype=np.float32)
    mask[0:285, 725:1070] = 1.0
    mask_im = Image.fromarray(np.clip(mask * 255.0, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius=14))
    mw = np.asarray(mask_im, dtype=np.float32)[:, :, None] / 255.0
    blended_init = Image.fromarray(np.clip(np.rint(base_arr * (1.0 - mw) + init_arr * mw), 0, 255).astype(np.uint8))

    out = run_inpaint(
        p_inp,
        "masterpiece, best quality, newest, giant round translucent emerald-green slime monster with smooth curved dome body, glowing oval monster eyes and small crystal spikes on sunlit green hill, bright blue sky with white clouds, anime RPG battle art",
        "square head, cube, rectangular block, tower, chimney, building, robot, human, text",
        blended_init,
        mask_im,
        strength=0.72,
        seed=8901,
        steps=26,
        gs=6.5,
    )
    out = out.convert("RGB")
    out.save(os.path.join(LAYER_DIR, "02_meadow_bg_v8.png"))
    return out


def prepare_baron_v8(sess) -> Tuple[Image.Image, int]:
    """Build bearded Baron from 02_baron_raw_s1, strip top-left grey smoke, paint blazing orange shield flames."""
    raw = Image.open(os.path.join(V7_LAYER_DIR, "02_baron_raw_s1.png")).convert("RGB")
    rgba, _ = neural_cutout_raw(sess, raw)
    cut = resize_and_crop_cutout(rgba, target_h=490, max_w=305)

    # Strip faint pale-grey top-left smoke patch if present
    arr = np.asarray(cut, dtype=np.float32).copy()
    ch, cw, _ = arr.shape
    xs = np.arange(cw, dtype=np.float32)[None, :]
    ys = np.arange(ch, dtype=np.float32)[:, None]
    rgb = arr[:, :, :3]
    sat = rgb.max(axis=2) - rgb.min(axis=2)
    luma = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    smoke = (xs < 0.36 * cw) & (ys < 0.28 * ch) & (sat < 34.0) & (luma > 130.0)
    arr[smoke, 3] = 0.0
    a_im = Image.fromarray(np.clip(np.rint(arr[:, :, 3]), 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius=1.0))
    arr[:, :, 3] = np.minimum(arr[:, :, 3], np.asarray(a_im, dtype=np.float32))
    cut_clean = resize_and_crop_cutout(Image.fromarray(np.clip(np.rint(arr), 0, 255).astype(np.uint8), mode="RGBA"), target_h=490, max_w=305)

    bw, bh = cut_clean.width, cut_clean.height
    pad_t, pad_r, pad_b = 26, 56, 18
    pw, ph = bw + pad_r, bh + pad_t + pad_b

    glow = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    tongues = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
    td = ImageDraw.Draw(tongues)
    core = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
    cd = ImageDraw.Draw(core)

    # Curved blazing orange-gold flame aura along right kite-shield rim
    shield_pts = [
        (int(bw * 0.72), pad_t + int(bh * 0.24)),
        (int(bw * 0.88), pad_t + int(bh * 0.16)),
        (int(bw * 0.99), pad_t + int(bh * 0.36)),
        (int(bw * 0.98), pad_t + int(bh * 0.60)),
        (int(bw * 0.84), pad_t + int(bh * 0.82)),
        (int(bw * 0.68), pad_t + int(bh * 0.91)),
    ]
    gd.line(shield_pts, fill=(235, 88, 20, 220), width=36)
    gd.ellipse([int(bw * 0.66), pad_t + int(bh * 0.16), int(bw * 1.12), pad_t + int(bh * 0.86)], fill=(235, 92, 22, 110))

    # Flame tongues licking upward & outward from top/right rim of shield
    for fx, fy, ang, ln in [
        (int(bw * 0.76), pad_t + int(bh * 0.22), -1.05, 58),
        (int(bw * 0.88), pad_t + int(bh * 0.20), -0.85, 72),
        (int(bw * 0.96), pad_t + int(bh * 0.34), -0.55, 64),
        (int(bw * 0.97), pad_t + int(bh * 0.52), -0.32, 54),
        (int(bw * 0.88), pad_t + int(bh * 0.72), -0.25, 48),
    ]:
        tx = int(round(fx + math.cos(ang) * ln))
        ty = int(round(fy + math.sin(ang) * ln))
        px, py = -math.sin(ang), math.cos(ang)
        outer = [(fx - int(px * 14), fy - int(py * 14)), (tx, ty), (fx + int(px * 14), fy + int(py * 14))]
        inner = [(fx - int(px * 7), fy - int(py * 7)), (int(round(fx + math.cos(ang) * ln * 0.68)), int(round(fy + math.sin(ang) * ln * 0.68))), (fx + int(px * 7), fy + int(py * 7))]
        td.polygon(outer, fill=(255, 168, 38, 235))
        cd.polygon(inner, fill=(255, 238, 145, 240))

    td.line(shield_pts, fill=(255, 168, 38, 235), width=14)
    cd.line(shield_pts, fill=(255, 238, 145, 245), width=6)

    canvas = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
    canvas.alpha_composite(cut_clean, (0, pad_t))
    canvas = Image.alpha_composite(canvas, glow.filter(ImageFilter.GaussianBlur(radius=10)))
    canvas = Image.alpha_composite(canvas, tongues.filter(ImageFilter.GaussianBlur(radius=2.5)))
    canvas = Image.alpha_composite(canvas, core.filter(ImageFilter.GaussianBlur(radius=1.0)))
    return canvas, pad_t + bh


def prepare_lina_v8(sess) -> Tuple[Image.Image, int, int]:
    """Build clear-faced Lina from 02_lina_raw_s1 with ornate golden star-crystal mage staff."""
    raw = Image.open(os.path.join(V7_LAYER_DIR, "02_lina_raw_s1.png")).convert("RGB")
    rgba, _ = neural_cutout_raw(sess, raw)
    cut = resize_and_crop_cutout(rgba, target_h=395, max_w=265)
    lw, lh = cut.width, cut.height

    pad_t, pad_r, pad_b = 70, 90, 20
    pw, ph = lw + pad_r, lh + pad_t + pad_b

    # Hand grip coordinate in padded space + slanted staff endpoints
    hx, hy = int(round(lw * 0.86)), pad_t + int(round(lh * 0.45))
    sx0, sy0 = int(round(lw * 0.50)), pad_t + int(round(lh * 0.92))
    sx1, sy1 = int(round(lw * 1.04)), pad_t + int(round(lh * 0.14))

    staff = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
    sd = ImageDraw.Draw(staff)
    glow = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)

    # Polished wooden shaft + golden filigree bands
    sd.line([(sx0, sy0), (sx1, sy1)], fill=(96, 52, 26, 255), width=9)
    sd.line([(sx0 - 1, sy0), (sx1 - 1, sy1)], fill=(154, 96, 52, 255), width=3)
    vx, vy = sx1 - sx0, sy1 - sy0
    vlen = math.hypot(vx, vy)
    ux, uy = vx / vlen, vy / vlen
    px, py = -uy, ux
    for frac in (0.72, 0.80, 0.88):
        bx = sx0 + vx * frac
        by = sy0 + vy * frac
        sd.line([(int(bx - px * 7), int(by - py * 7)), (int(bx + px * 7), int(by + py * 7))], fill=(238, 194, 72, 255), width=4)

    # Ornate golden sun-ring cage + glowing cyan-gold star crystal orb at staff finial (sx1, sy1)
    gd.ellipse([sx1 - 44, sy1 - 44, sx1 + 44, sy1 + 44], fill=(255, 224, 108, 170))
    sd.ellipse([sx1 - 24, sy1 - 24, sx1 + 24, sy1 + 24], outline=(245, 202, 74, 255), width=5)
    sd.ellipse([sx1 - 13, sy1 - 13, sx1 + 13, sy1 + 13], fill=(92, 245, 232, 255), outline=(255, 246, 178, 255), width=2)
    # Four-point starlight flare & golden wings on ring sides
    sd.polygon([(sx1 - 36, sy1 + 4), (sx1 - 22, sy1 - 10), (sx1 - 18, sy1 + 8)], fill=(248, 212, 92, 255))
    sd.polygon([(sx1 + 36, sy1 + 4), (sx1 + 22, sy1 - 10), (sx1 + 18, sy1 + 8)], fill=(248, 212, 92, 255))
    gd.line([(sx1 - 34, sy1), (sx1 + 34, sy1)], fill=(255, 248, 198, 230), width=4)
    gd.line([(sx1, sy1 - 34), (sx1, sy1 + 34)], fill=(255, 248, 198, 230), width=4)

    canvas = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
    canvas.alpha_composite(cut, (0, pad_t))
    canvas = Image.alpha_composite(canvas, glow.filter(ImageFilter.GaussianBlur(radius=8)))
    canvas = Image.alpha_composite(canvas, staff)
    return canvas, lw // 2, pad_t + lh


def prepare_aren_v8_a(sess) -> Tuple[Image.Image, int, int]:
    """Clean-shaven Aren from 02_aren_raw_s0 with broad luminous emerald wind greatsword on forward gauntlet."""
    raw = Image.open(os.path.join(V7_LAYER_DIR, "02_aren_raw_s0.png")).convert("RGB")
    rgba, _ = neural_cutout_raw(sess, raw)
    cut = resize_and_crop_cutout(rgba, target_h=510, max_w=410)
    aw, ah = cut.width, cut.height

    # Erase thin backward cyan needle on his left-back
    arr = np.asarray(cut, dtype=np.uint8).copy()
    xs = np.arange(aw)[None, :]
    ys = np.arange(ah)[:, None]
    arr[(xs < int(0.24 * aw)) & (ys > int(0.48 * ah)), 3] = 0
    cut = Image.fromarray(arr, mode="RGBA")

    pad_t, pad_r, pad_b = 28, 115, 16
    pw, ph = aw + pad_r, ah + pad_t + pad_b

    # Hilt near forward hand -> sweeping diagonal blade up-right
    hx, hy = int(round(aw * 0.80)), pad_t + int(round(ah * 0.56))
    tx, ty = int(round(aw * 1.18)), pad_t + int(round(ah * 0.14))
    vx, vy = tx - hx, ty - hy
    vlen = math.hypot(vx, vy)
    ux, uy = vx / vlen, vy / vlen
    px, py = -uy, ux

    glow = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    sword = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
    sd = ImageDraw.Draw(sword)

    # Broad tapered emerald-cyan blade (26px base tapering cleanly to point)
    b0x, b0y = hx + ux * 16.0, hy + uy * 16.0
    b_mid_x, b_mid_y = hx + vx * 0.78, hy + vy * 0.78
    blade_poly = [
        (int(round(b0x - px * 13.0)), int(round(b0y - py * 13.0))),
        (int(round(b_mid_x - px * 10.0)), int(round(b_mid_y - py * 10.0))),
        (tx, ty),
        (int(round(b_mid_x + px * 10.0)), int(round(b_mid_y + py * 10.0))),
        (int(round(b0x + px * 13.0)), int(round(b0y + py * 13.0))),
    ]
    gd.polygon(blade_poly, fill=(65, 245, 195, 210))
    gd.line([(int(b0x), int(b0y)), (tx, ty)], fill=(120, 255, 218, 220), width=26)
    sd.polygon(blade_poly, fill=(68, 240, 188, 250), outline=(228, 255, 246, 255))
    sd.line([(int(b0x), int(b0y)), (tx - int(ux * 10), ty - int(uy * 10))], fill=(238, 255, 250, 255), width=6)

    # Silver crossguard + pommel gripping right gauntlet
    gx0 = int(round(hx - px * 26.0))
    gy0 = int(round(hy - py * 26.0))
    gx1 = int(round(hx + px * 26.0))
    gy1 = int(round(hy + py * 26.0))
    sd.line([(gx0, gy0), (gx1, gy1)], fill=(208, 220, 232, 255), width=10)
    sd.line([(int(hx - ux * 28), int(hy - uy * 28)), (hx, hy)], fill=(64, 76, 92, 255), width=10)
    sd.ellipse([int(hx - ux * 32) - 7, int(hy - uy * 32) - 7, int(hx - ux * 32) + 7, int(hy - uy * 32) + 7], fill=(104, 248, 224, 255))

    canvas = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
    canvas.alpha_composite(cut, (0, pad_t))
    canvas = Image.alpha_composite(canvas, glow.filter(ImageFilter.GaussianBlur(radius=11)))
    canvas = Image.alpha_composite(canvas, sword)
    return canvas, aw // 2, pad_t + ah


def prepare_aren_v8_b(p_inp, sess) -> Tuple[Image.Image, Image.Image]:
    """Generate clean-shaven Aren from 02_aren_raw_s1 via face-crop jaw inpainting."""
    raw = Image.open(os.path.join(V7_LAYER_DIR, "02_aren_raw_s1.png")).convert("RGB")
    _, pred = neural_cutout_raw(sess, raw)
    raw_arr = np.asarray(raw, dtype=np.float32).copy()

    # Locate skin pixels on central upper face cleanly
    xs = np.arange(1024)[None, :]
    ys = np.arange(1024)[:, None]
    fg = pred >= 0.5
    skin = (
        fg
        & (ys > 80) & (ys < 470)
        & (xs > 320) & (xs < 740)
        & (raw_arr[:, :, 0] > 145)
        & (raw_arr[:, :, 0] > raw_arr[:, :, 1])
        & ((raw_arr[:, :, 0] - raw_arr[:, :, 2]) > 20)
    )
    sy, sx = np.where(skin)
    fcx = int(np.median(sx)) if len(sx) > 20 else 640
    fcy = int(np.median(sy)) if len(sy) > 20 else 285
    crop_s = 384
    x0 = max(0, min(1024 - crop_s, fcx - crop_s // 2))
    y0 = max(0, min(1024 - crop_s, fcy - crop_s // 2 + 24))

    crop = raw.crop((x0, y0, x0 + crop_s, y0 + crop_s)).convert("RGB")
    c_arr = np.asarray(crop, dtype=np.float32).copy()
    lcx = fcx - x0
    lcy = fcy - y0

    # Paint smooth anime skin over dark facial hair on lower jaw (below eye line lcy+10)
    cxs = np.arange(crop_s)[None, :]
    cys = np.arange(crop_s)[:, None]
    luma = 0.299 * c_arr[:, :, 0] + 0.587 * c_arr[:, :, 1] + 0.114 * c_arr[:, :, 2]
    jaw_zone = (((cxs - lcx) / 56.0) ** 2 + ((cys - (lcy + 42)) / 42.0) ** 2) <= 1.0
    beard_px = jaw_zone & (luma < 110.0)
    c_arr[beard_px] = np.array([232.0, 186.0, 156.0], dtype=np.float32)

    jaw_mask = np.where((((cxs - lcx) / 68.0) ** 2 + ((cys - (lcy + 44)) / 50.0) ** 2) <= 1.0, 255.0, 0.0)
    mask_512 = Image.fromarray(np.clip(jaw_mask, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius=8)).resize((512, 512), Image.Resampling.BILINEAR)
    init_512 = Image.fromarray(np.clip(np.rint(c_arr), 0, 255).astype(np.uint8)).resize((512, 512), Image.Resampling.LANCZOS)

    shaved_512 = run_inpaint(
        p_inp,
        "masterpiece, best quality, newest, handsome young clean-shaven teenage anime boy face, smooth skin chin and jawline, determined expression, amber eyes, short spiky chestnut brown hair",
        "beard, mustache, stubble, facial hair, goatee, old man, shadow on chin",
        init_512,
        mask_512,
        strength=0.68,
        seed=8915,
        steps=24,
        gs=6.5,
    )
    shaved_384 = np.asarray(shaved_512.convert("RGB").resize((crop_s, crop_s), Image.Resampling.LANCZOS), dtype=np.float32)
    orig_crop = np.asarray(crop, dtype=np.float32)
    # Cosine blend within circular mask back into raw 1024 frame
    m_blend = np.asarray(mask_512.resize((crop_s, crop_s), Image.Resampling.BILINEAR), dtype=np.float32)[:, :, None] / 255.0
    blended_crop = np.clip(np.rint(orig_crop * (1.0 - m_blend) + shaved_384 * m_blend), 0, 255).astype(np.uint8)
    raw_shaved = raw.copy()
    raw_shaved.paste(Image.fromarray(blended_crop, mode="RGB"), (x0, y0))
    raw_shaved.save(os.path.join(LAYER_DIR, "02_aren_s1_shaved.png"))

    rgba_s1, _ = neural_cutout_raw(sess, raw_shaved)
    cut_s1 = resize_and_crop_cutout(rgba_s1, target_h=515, max_w=400)
    return cut_s1, Image.fromarray(blended_crop, mode="RGB")


def soft_clamp_left_alpha(cut_rgba: Image.Image, canvas_x0: int, fade_start_x: int = 465, fade_end_x: int = 492) -> Image.Image:
    arr = np.asarray(cut_rgba, dtype=np.float32).copy()
    for lx in range(arr.shape[1]):
        cx = canvas_x0 + lx
        if cx <= fade_start_x:
            arr[:, lx, 3] = 0.0
        elif cx < fade_end_x:
            t = (cx - fade_start_x) / float(fade_end_x - fade_start_x)
            arr[:, lx, 3] *= 0.5 * (1.0 - math.cos(math.pi * t))
    return Image.fromarray(np.clip(np.rint(arr), 0, 255).astype(np.uint8), mode="RGBA")


def paint_foreground_grass_grounding(
    comp_rgba: Image.Image,
    boots: List[Tuple[int, int, int, int]],
    draw_extra_wind_arc: bool,
) -> Image.Image:
    """Paint dense layered wind-swept tall grass tufts (45-95px tall) + dust/wind wisps overlapping lower legs/boots."""
    canvas = comp_rgba.copy()

    # Cast dark-olive contact shadows
    shad = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shad)
    for cx, by, rx, _ in boots:
        sd.ellipse([cx - rx - 14, by - 16, cx + rx + 14, by + 16], fill=(24, 52, 22, 165))
    canvas = Image.alpha_composite(canvas, shad.filter(ImageFilter.GaussianBlur(radius=11)))

    # Multi-layered curved meadow grass tufts covering bottom 35..55px of legs/boots
    grass = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd = ImageDraw.Draw(grass)
    rng = random.Random(8920)
    palette = [
        (38, 86, 34, 240),
        (54, 118, 42, 245),
        (76, 148, 52, 245),
        (114, 178, 66, 235),
    ]
    for cx, by, rx, max_h in boots:
        for _ in range(52):
            bx = rng.randint(cx - rx - 40, cx + rx + 40)
            y_base = min(H - 1, by + rng.randint(2, 20))
            bh = rng.randint(45, max_h)
            bend = rng.randint(10, 32)
            bw = rng.randint(5, 11)
            col = rng.choice(palette)
            pts = [
                (bx - bw // 2, y_base),
                (bx + bend, y_base - bh),
                (bx + bw // 2 + 2, y_base),
            ]
            gd.polygon(pts, fill=col)

    # Extra sunlit grass mound band along very bottom (y=720..768) under Baron & Aren
    for _ in range(85):
        bx = rng.randint(0, 880)
        y_base = H - 1
        bh = rng.randint(26, 62)
        bend = rng.randint(8, 24)
        gd.polygon([(bx - 4, y_base), (bx + bend, y_base - bh), (bx + 4, y_base)], fill=rng.choice(palette))

    canvas = Image.alpha_composite(canvas, grass)

    # Soft wind-swept emerald & golden pollen glow streaks across lower ground + optional wind slash arc
    fx = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    fd = ImageDraw.Draw(fx)
    for gy in (560, 700, 728):
        fd.line([(80, gy), (480, gy - 14), (920, gy - 26)], fill=(192, 248, 172, 68), width=14)
    if draw_extra_wind_arc:
        fd.arc([775, 170, 1110, 560], start=290, end=62, fill=(75, 245, 195, 195), width=28)
        fd.arc([795, 192, 1095, 542], start=300, end=56, fill=(224, 255, 246, 225), width=9)
    # Overhead starlight motes curving smoothly from Lina's crystal tip (y~160) well above heads (y~95..145)
    for mx, my in [(475, 145), (555, 115), (650, 96), (745, 108), (835, 148)]:
        fd.ellipse([mx - 10, my - 10, mx + 10, my + 10], fill=(255, 238, 142, 165))
    canvas = Image.alpha_composite(canvas, fx.filter(ImageFilter.GaussianBlur(radius=8)))
    return canvas.convert("RGB")


def seam_inpaint_02(p_inp, comp_rgb: Image.Image, seed: int) -> Image.Image:
    """Inpaint ONLY boot/grass seams, shield flames, crystal staff tip & slime wind impact while keeping ALL 3 faces untouched (mask=0)."""
    mask = np.zeros((H, W), dtype=np.float32)
    # Lina lower-leg grass overlap (y=515..610, x=280..500)
    mask[515:610, 280:500] = 1.0
    # Baron & Aren lower-leg grass overlap (y=650..768, x=15..865)
    mask[650:768, 15:865] = 1.0
    # Baron flame shield rim (x=185..345, y=260..665)
    mask[260:665, 185:345] = 1.0
    # Lina crystal staff head (x=425..550, y=125..285)
    mask[125:285, 425:550] = 1.0
    # Aren emerald wind blade + slime impact (x=765..1110, y=160..620)
    mask[160:620, 765:1110] = 1.0

    # Hard protect all 3 character head/face zones (0.0 weight)
    mask[235:395, 100:220] = 0.0   # Baron face
    mask[160:330, 315:435] = 0.0   # Lina head
    mask[205:375, 585:735] = 0.0   # Aren head

    mask_im = Image.fromarray(np.clip(mask * 255.0, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius=14))
    out = run_inpaint(
        p_inp,
        "masterpiece, best quality, newest, seamless anime battle painting, tall wind-swept sunlit green grass overlapping boots, blazing orange fire aura on green knight shield, glowing golden crystal mage staff, broad luminous emerald wind sword slash hitting giant green slime",
        "cutout border, flat patch, broom, dark shadow box, text, blurry",
        comp_rgb,
        mask_im,
        strength=0.44,
        seed=seed,
        steps=24,
        gs=6.5,
    )
    return out.convert("RGB")


# ------------------------------------------------------------------
# ROW 2 HELPERS (cg_p0_06_kai_lightning_ambush)
# ------------------------------------------------------------------

def shade_kai_for_mill(kai_rgba: Image.Image) -> Image.Image:
    arr = np.asarray(kai_rgba, dtype=np.float32).copy()
    h = arr.shape[0]
    arr[:, :, 0] *= 0.78
    arr[:, :, 1] *= 0.84
    arr[:, :, 2] = np.clip(arr[:, :, 2] * 0.96 + 10.0, 0.0, 255.0)
    ys = np.linspace(0.15, 1.0, h, dtype=np.float32)[:, None]
    rim = (ys ** 1.6) * 28.0
    arr[:, :, 1] = np.clip(arr[:, :, 1] + rim * 0.55, 0.0, 255.0)
    arr[:, :, 2] = np.clip(arr[:, :, 2] + rim, 0.0, 255.0)
    return Image.fromarray(np.clip(np.rint(arr), 0, 255).astype(np.uint8), mode="RGBA")


def build_06_catwalk_and_kai(kai_cut_rgba: Image.Image) -> Image.Image:
    """Paint solid iron+timber catwalk behind & in front of Kai's boots + glowing cyan downward crossbow."""
    bg = Image.open(os.path.join(V7_LAYER_DIR, "06_shaft_s0.png")).convert("RGBA").resize((W, H), Image.Resampling.LANCZOS)

    # 1. Behind Kai: back iron handrail bar (y=178..184) + vertical stanchions + dark oak walkway deck (y=226..248)
    back = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    bd = ImageDraw.Draw(back)
    for sx in range(45, W, 150):
        bd.rectangle([sx - 4, 178, sx + 4, 246], fill=(24, 29, 39, 245))
    bd.rectangle([0, 178, W, 184], fill=(34, 41, 54, 245))
    bd.rectangle([0, 204, W, 208], fill=(28, 34, 46, 235))
    # Perspective weathered timber plank deck (y=226..248)
    bd.rectangle([0, 226, W, 248], fill=(54, 42, 34, 255))
    for px in range(0, W, 68):
        bd.line([(px + 12, 226), (px - 6, 248)], fill=(26, 21, 18, 230), width=3)
    bd.line([(0, 226), (W, 226)], fill=(78, 92, 114, 160), width=2)
    bd.line([(0, 237), (W, 237)], fill=(38, 31, 26, 220), width=2)
    bg = Image.alpha_composite(bg, back)

    # 2. Contact shadows under Kai's boots on timber deck (y=236..250)
    shad = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shad)
    sd.ellipse([672 - 96, 234, 672 + 96, 252], fill=(8, 11, 18, 220))
    bg = Image.alpha_composite(bg, shad.filter(ImageFilter.GaussianBlur(radius=6)))

    # 3. Kai crouched firmly ON timber deck (bottom_y=246)
    kai_shaded = shade_kai_for_mill(kai_cut_rgba)
    kx = 672 - kai_shaded.width // 2
    ky = max(6, 246 - kai_shaded.height)
    bg.alpha_composite(kai_shaded, (kx, ky))

    # 4. Crisp downward-aimed glowing cyan electric crossbow over Kai's front arms/torso
    cb_glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    cbg = ImageDraw.Draw(cb_glow)
    cb_solid = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    cbs = ImageDraw.Draw(cb_solid)
    cb_core = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    cbc = ImageDraw.Draw(cb_core)

    # Dark gunmetal stock aimed straight forward-down over bridge rim
    cbs.line([(668, 146), (668, 232)], fill=(36, 44, 58, 255), width=14)
    cbs.line([(664, 146), (664, 232)], fill=(86, 102, 124, 255), width=4)
    # Swept mechanical bow prod limbs with cyan rune inlays
    limb_pts = [(584, 188), (622, 206), (668, 218), (714, 206), (752, 188)]
    cbs.line(limb_pts, fill=(44, 56, 74, 255), width=12)
    cbs.line(limb_pts, fill=(92, 224, 255, 220), width=4)
    # Taut glowing cyan bowstring drawn back to trigger catch
    string_pts = [(588, 190), (668, 158), (748, 190)]
    cbg.line(string_pts, fill=(65, 228, 255, 220), width=8)
    cbc.line(string_pts, fill=(225, 252, 255, 255), width=3)
    # Loaded glowing cyan electric crossbow bolt pointing downward over rail edge + muzzle flare
    cbg.line([(668, 158), (668, 260)], fill=(58, 228, 255, 235), width=18)
    cbg.ellipse([646, 222, 690, 266], fill=(92, 240, 255, 195))
    cbs.line([(668, 158), (668, 256)], fill=(140, 240, 255, 255), width=6)
    cbc.line([(668, 158), (668, 262)], fill=(242, 254, 255, 255), width=3)
    cbc.polygon([(668, 268), (660, 248), (676, 248)], fill=(230, 254, 255, 255))
    cbc.line([(646, 244), (690, 244)], fill=(232, 252, 255, 220), width=2)

    bg = Image.alpha_composite(bg, cb_glow.filter(ImageFilter.GaussianBlur(radius=9)))
    bg = Image.alpha_composite(bg, cb_solid)
    bg = Image.alpha_composite(bg, cb_core)

    # 5. Front riveted steel I-beam girder + diagonal wall struts + left/right guardrails OVER Kai's boot toes (y=244..284)
    front = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    fd = ImageDraw.Draw(front)
    # Diagonal heavy iron wall struts bolted into side stone walls
    fd.line([(0, 395), (250, 282)], fill=(24, 29, 39, 255), width=20)
    fd.line([(0, 391), (250, 278)], fill=(56, 66, 82, 255), width=4)
    fd.line([(W, 395), (1094, 282)], fill=(24, 29, 39, 255), width=20)
    fd.line([(W, 391), (1094, 278)], fill=(56, 66, 82, 255), width=4)

    # Full-width riveted I-beam girder (y=244..284) + deep under-shadow (y=284..318)
    fd.rectangle([0, 284, W, 318], fill=(10, 13, 20, 145))
    fd.rectangle([0, 244, W, 251], fill=(56, 66, 82, 255))    # top steel flange overlapping boot bottoms by 2px
    fd.line([(0, 244), (W, 244)], fill=(96, 128, 158, 210), width=2)
    fd.rectangle([0, 251, W, 276], fill=(32, 38, 50, 255))    # steel web
    fd.rectangle([0, 276, W, 284], fill=(20, 24, 34, 255))    # bottom flange
    for sx in range(40, W, 120):
        fd.rectangle([sx - 6, 251, sx + 6, 276], fill=(42, 50, 64, 255))
        for ry in (257, 269):
            fd.ellipse([sx - 2, ry - 2, sx + 2, ry + 2], fill=(82, 96, 116, 255))

    # Left & right front iron safety guardrails (framing ambush center gap x=545..795)
    for rx0, rx1, posts in [
        (0, 545, [90, 240, 390, 545]),
        (795, W, [795, 950, 1100, 1250]),
    ]:
        fd.rectangle([rx0, 186, rx1, 193], fill=(46, 54, 68, 255))
        fd.line([(rx0, 186), (rx1, 186)], fill=(86, 108, 134, 220), width=2)
        fd.rectangle([rx0, 215, rx1, 220], fill=(36, 43, 55, 255))
        for px in posts:
            fd.rectangle([px - 5, 184, px + 5, 250], fill=(40, 48, 62, 255))
            fd.rectangle([px - 8, 240, px + 8, 251], fill=(58, 68, 84, 255))

    bg = Image.alpha_composite(bg, front)

    # 6. Paint 3 staggered perspective feathered electric crossbow bolts + craters + floor lightning arcs
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    solid = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sld = ImageDraw.Draw(solid)
    core = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    cd = ImageDraw.Draw(core)

    bolts = [
        (425, 650, 486, 446),  # left close
        (668, 558, 669, 382),  # center mid
        (905, 622, 848, 430),  # right foreground
    ]
    for idx, (tx, ty, nx, ny) in enumerate(bolts):
        vx, vy = nx - tx, ny - ty
        length = math.hypot(vx, vy)
        ux, uy = vx / length, vy / length
        px, py = -uy, ux

        gd.ellipse([tx - 82, ty - 35, tx + 82, ty + 35], fill=(42, 202, 255, 125))
        sld.ellipse([tx - 26, ty - 11, tx + 26, ty + 11], fill=(16, 20, 30, 245))
        for ang in (-2.5, -1.8, -0.7, 0.4, 1.5, 2.4):
            cx1 = int(round(tx + math.cos(ang) * 44.0))
            cy1 = int(round(ty + math.sin(ang) * 17.0))
            sld.line([(tx, ty), (cx1, cy1)], fill=(14, 18, 28, 230), width=2)

        gd.line([(tx, ty), (nx, ny)], fill=(58, 224, 255, 170), width=18)
        sld.line([(tx, ty), (nx, ny)], fill=(52, 62, 76, 255), width=12)
        cx_c, cy_c = int(round(tx + ux * 28.0)), int(round(ty + uy * 28.0))
        sld.line([(tx, ty), (cx_c, cy_c)], fill=(142, 160, 178, 255), width=13)
        cd.line([(tx + int(round(ux * 10)), ty + int(round(uy * 10))), (nx - int(round(ux * 6)), ny - int(round(uy * 6)))], fill=(188, 246, 255, 240), width=3)

        vane_bx = nx - ux * 38.0
        vane_by = ny - uy * 38.0
        tip_x = nx + ux * 6.0
        tip_y = ny + uy * 6.0
        for side in (-1.0, 1.0):
            poly = [
                (int(round(tip_x)), int(round(tip_y))),
                (int(round(tip_x - ux * 10.0 + px * side * 15.0)), int(round(tip_y - uy * 10.0 + py * side * 15.0))),
                (int(round(vane_bx + px * side * 13.0)), int(round(vane_by + py * side * 13.0))),
                (int(round(vane_bx)), int(round(vane_by))),
            ]
            sld.polygon(poly, fill=(134, 238, 255, 245))
            gd.polygon(poly, fill=(75, 228, 255, 195))
            cd.line(
                [(nx, ny), (int(round(vane_bx + px * side * 11.0)), int(round(vane_by + py * side * 11.0)))],
                fill=(240, 253, 255, 255),
                width=2,
            )

        rng = random.Random(8990 + idx * 31)
        for arm in range(4):
            ang = -math.pi * 0.15 + arm * (math.pi * 0.42) + rng.uniform(-0.25, 0.25)
            pts = [(tx, ty)]
            px_c, py_c = float(tx), float(ty)
            for _ in range(4):
                sr = rng.uniform(22.0, 38.0)
                px_c += math.cos(ang) * sr + rng.uniform(-10.0, 10.0)
                py_c += math.sin(ang) * sr * 0.45 + rng.uniform(-8.0, 8.0)
                pts.append((int(round(px_c)), int(round(py_c))))
            gd.line(pts, fill=(72, 228, 255, 230), width=6)
            cd.line(pts, fill=(235, 253, 255, 250), width=2)

    pts_link = [(425, 650), (505, 616), (578, 594), (668, 558), (748, 596), (828, 608), (905, 622)]
    gd.line(pts_link, fill=(78, 230, 255, 210), width=6)
    cd.line(pts_link, fill=(232, 252, 255, 240), width=2)

    out = Image.alpha_composite(bg, glow.filter(ImageFilter.GaussianBlur(radius=10)))
    out = Image.alpha_composite(out, solid)
    out = Image.alpha_composite(out, core)
    return out.convert("RGB")


def save_v8_layers_check(items: List[Tuple[str, Image.Image]]) -> None:
    tw, th = 448, 256
    cols = 3
    rows = max(1, (len(items) + cols - 1) // cols)
    canvas = Image.new("RGB", (cols * tw, rows * (th + 24)), (22, 22, 26))
    dr = ImageDraw.Draw(canvas)
    for i, (lbl, im) in enumerate(items):
        r, c = divmod(i, cols)
        x0, y0 = c * tw, r * (th + 24)
        if im.mode == "RGBA":
            bg = Image.new("RGB", (tw, th), (170, 175, 182))
            fit = im.copy()
            fit.thumbnail((tw - 10, th - 10), Image.Resampling.LANCZOS)
            bg_rgba = bg.convert("RGBA")
            bg_rgba.alpha_composite(fit, ((tw - fit.width) // 2, (th - fit.height) // 2))
            canvas.paste(bg_rgba.convert("RGB"), (x0, y0 + 24))
        else:
            fit = im.convert("RGB")
            if abs((fit.width / float(max(1, fit.height))) - (W / float(H))) < 0.15:
                fit = fit.resize((tw, th), Image.Resampling.LANCZOS)
            else:
                fit.thumbnail((tw, th), Image.Resampling.LANCZOS)
                tile = Image.new("RGB", (tw, th), (28, 28, 32))
                tile.paste(fit, ((tw - fit.width) // 2, (th - fit.height) // 2))
                fit = tile
            canvas.paste(fit, (x0, y0 + 24))
        dr.text((x0 + 6, y0 + 4), lbl, fill=(242, 242, 242))
    canvas.save(LAYERS_GRID_OUT, format="JPEG", quality=90)
    log(f"Saved v8 diagnostic sheet: {LAYERS_GRID_OUT}")


def main() -> None:
    t0 = time.time()
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(LAYER_DIR, exist_ok=True)
    os.makedirs(CGS_RAW_DIR, exist_ok=True)

    # Promote approved v5 winners idempotently
    for src_nm, dst_nm in [
        ("cg_p0_01_mia_charm_c0.png", "cg_p0_01_mia_charm.png"),
        ("cg_p0_05_federal_gauge_c3.png", "cg_p0_05_federal_gauge.png"),
    ]:
        sp = os.path.join(V5_DIR, src_nm)
        dp = os.path.join(CGS_RAW_DIR, dst_nm)
        assert os.path.exists(sp), f"Missing v5 winner {sp}"
        shutil.copy2(sp, dp)
        log(f"[PROMOTE V5] {sp} -> {dp}")

    sess = load_isnet_session()
    log("Loading animagine-xl-3.1 + sdxl-vae-fp16-fix (img2img + inpaint, zero extra weights)...")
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
    log(f"Loaded pipelines in {time.time() - t0:.2f}s")

    # ------------------------------------------------------------------
    # PART 1: cg_p0_02_wind_resonance (c0..c3)
    # ------------------------------------------------------------------
    meadow_v8 = fix_meadow_slime_crown(p_inp)
    baron_v8, _ = prepare_baron_v8(sess)
    lina_v8, lina_cx, _ = prepare_lina_v8(sess)
    aren_v8_a, aren_a_cx, _ = prepare_aren_v8_a(sess)
    aren_v8_b, aren_b_face = prepare_aren_v8_b(p_inp, sess)

    p02_harm_prompt = (
        "masterpiece, best quality, newest, dynamic anime JRPG battle CG, sunlit green grassy hillside, "
        "bearded knight in green armor with blazing orange fire shield on left, blonde twintail mage girl in red cape "
        "holding golden crystal starlight mage staff in mid-left, clean-shaven spiky chestnut-haired teenage boy "
        "in silver armor and blue scarf lunging right slashing broad glowing emerald wind sword into round giant green slime monster on right"
    )
    p02_harm_neg = (
        "beard on young swordsman, mustache on boy, closed visor on knight, broom, mop, "
        "disembodied head, cutout border, rectangle, sticker, square slime head, text, blurry"
    )

    lx = 390 - lina_cx
    ly = 560 - lina_v8.height
    bx = max(8, 165 - baron_v8.width // 2)
    by = 735 - baron_v8.height

    # Variant A composite (c0, c1): clean-shaven aren_s0 + broad painted emerald wind sword
    ax_a = 680 - aren_a_cx
    ay_a = 740 - aren_v8_a.height
    aren_a_clamped = soft_clamp_left_alpha(aren_v8_a, ax_a, fade_start_x=465, fade_end_x=492)
    comp_a = meadow_v8.convert("RGBA")
    comp_a.alpha_composite(lina_v8, (lx, ly))
    comp_a.alpha_composite(baron_v8, (bx, by))
    comp_a.alpha_composite(aren_a_clamped, (ax_a, ay_a))
    boots_a = [
        (390, 554, 48, 72),
        (165, 728, 66, 86),
        (680, 732, 76, 94),
    ]
    comp_a_rgb = paint_foreground_grass_grounding(comp_a, boots_a, draw_extra_wind_arc=True)
    comp_a_inpainted = seam_inpaint_02(p_inp, comp_a_rgb, seed=8925)
    comp_a_inpainted.save(os.path.join(LAYER_DIR, "02_comp_a.png"))

    # Variant B composite (c2, c3): clean-shaved aren_s1 with huge glowing cyan sword
    ax_b = 680 - aren_v8_b.width // 2
    ay_b = 740 - aren_v8_b.height
    aren_b_clamped = soft_clamp_left_alpha(aren_v8_b, ax_b, fade_start_x=465, fade_end_x=492)
    comp_b = meadow_v8.convert("RGBA")
    comp_b.alpha_composite(lina_v8, (lx, ly))
    comp_b.alpha_composite(baron_v8, (bx, by))
    comp_b.alpha_composite(aren_b_clamped, (ax_b, ay_b))
    boots_b = [
        (390, 554, 48, 72),
        (165, 728, 66, 86),
        (680, 732, 76, 94),
    ]
    comp_b_rgb = paint_foreground_grass_grounding(comp_b, boots_b, draw_extra_wind_arc=False)
    comp_b_inpainted = seam_inpaint_02(p_inp, comp_b_rgb, seed=8926)
    comp_b_inpainted.save(os.path.join(LAYER_DIR, "02_comp_b.png"))

    tiles: List[Tuple[str, str]] = []
    for cid_idx, (src_comp, s, seed) in enumerate([
        (comp_a_inpainted, 0.19, 8930),
        (comp_a_inpainted, 0.25, 8931),
        (comp_b_inpainted, 0.19, 8932),
        (comp_b_inpainted, 0.25, 8933),
    ]):
        out_im = run_img2img(p_i2i, p02_harm_prompt, p02_harm_neg, src_comp, s, seed, steps=26, gs=6.5)
        out_p = os.path.join(OUT_DIR, f"cg_p0_02_wind_resonance_c{cid_idx}.png")
        out_im.convert("RGB").save(out_p, format="PNG")
        tiles.append((f"cg_p0_02_c{cid_idx} (s={s})", out_p))
        log(f"[V8] cg_p0_02_c{cid_idx} done")

    # ------------------------------------------------------------------
    # PART 2: cg_p0_06_kai_lightning_ambush (c0..c3)
    # ------------------------------------------------------------------
    kai_raw = Image.open(os.path.join(V7_LAYER_DIR, "06_kai_raw_s0.png")).convert("RGB")
    kai_rgba, _ = neural_cutout_raw(sess, kai_raw)
    kai_cut = resize_and_crop_cutout(kai_rgba, target_h=236, max_w=290)
    comp6 = build_06_catwalk_and_kai(kai_cut)
    comp6.save(os.path.join(LAYER_DIR, "06_comp.png"))

    p06_prompt = (
        "masterpiece, best quality, newest, anime visual novel CG, 1boy, dark medieval stone brick watermill interior, "
        "solid riveted steel iron and wooden catwalk bridge walkway overhead with guardrails and wall struts, "
        "silver-haired boy with goggles in dark hooded cloak crouching firmly on top of catwalk deck aiming glowing cyan electric crossbow downward, "
        "three feathered glowing cyan electric crossbow arrows stuck diagonally in cracked dark stone floor below with blue lightning sparks"
    )
    p06_neg = (
        "floating in midair, no walkway, levitating, turret, cauldron, curved pipe, arch, hoop, "
        "hanging rack, hoverboard, upright bow, orange fire, text, blurry"
    )

    save_v8_layers_check([
        ("02_meadow_bg_v8", meadow_v8),
        ("baron_v8_flame", baron_v8),
        ("lina_v8_staff", lina_v8),
        ("aren_v8_a_sword", aren_v8_a),
        ("02_aren_s1_shaved", aren_b_face),
        ("02_comp_a", comp_a_inpainted),
        ("02_comp_b", comp_b_inpainted),
        ("06_comp_catwalk", comp6),
    ])

    # c0 (s=0.18), c1 (s=0.24)
    for idx, s, seed in [(0, 0.18, 8940), (1, 0.24, 8941)]:
        out_im = run_img2img(p_i2i, p06_prompt, p06_neg, comp6, s, seed, steps=26, gs=6.5)
        out_p = os.path.join(OUT_DIR, f"cg_p0_06_kai_lightning_ambush_c{idx}.png")
        out_im.convert("RGB").save(out_p, format="PNG")
        tiles.append((f"cg_p0_06_c{idx} (s={s})", out_p))
        log(f"[V8] cg_p0_06_c{idx} done")

    # c2: targeted inpaint (0.34) over catwalk + crossbow + 3 floor bolts (protecting Kai head/face x=610..735, y=10..115), then global s=0.18
    mask6 = np.zeros((H, W), dtype=np.float32)
    mask6[130:320, :] = 1.0          # catwalk bridge + rails + downward crossbow muzzle
    mask6[365:730, 260:1080] = 1.0   # 3 floor crossbow bolts + lightning zone
    mask6[10:120, 600:745] = 0.0     # strictly preserve Kai's face/goggles/hair
    mask6_im = Image.fromarray(np.clip(mask6 * 255.0, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius=12))
    c2_inp = run_inpaint(
        p_inp,
        p06_prompt,
        p06_neg,
        comp6,
        mask6_im,
        strength=0.34,
        seed=8942,
        steps=26,
        gs=6.5,
    )
    c2_out = run_img2img(p_i2i, p06_prompt, p06_neg, c2_inp, 0.18, 8943, steps=26, gs=6.5)
    c2_p = os.path.join(OUT_DIR, "cg_p0_06_kai_lightning_ambush_c2.png")
    c2_out.convert("RGB").save(c2_p, format="PNG")
    tiles.append(("cg_p0_06_c2 (inp+0.18)", c2_p))
    log("[V8] cg_p0_06_c2 done")

    # c3: global s=0.29
    c3_out = run_img2img(p_i2i, p06_prompt, p06_neg, comp6, 0.29, 8944, steps=26, gs=6.5)
    c3_p = os.path.join(OUT_DIR, "cg_p0_06_kai_lightning_ambush_c3.png")
    c3_out.convert("RGB").save(c3_p, format="PNG")
    tiles.append(("cg_p0_06_c3 (s=0.29)", c3_p))
    log("[V8] cg_p0_06_c3 done")

    del p_inp
    del p_i2i
    del p_txt
    gc.collect()
    torch.cuda.empty_cache()
    if torch.cuda.is_available():
        log(f"Unloaded diffusion; free VRAM={torch.cuda.mem_get_info()[0] / (1024**3):.2f} GB")

    # 2x4 contact sheet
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
    log(f"DONE V8 PAIR GRID: {GRID_OUT} ({os.path.getsize(GRID_OUT)} bytes) total={time.time() - t0:.2f}s")


if __name__ == "__main__":
    main()
