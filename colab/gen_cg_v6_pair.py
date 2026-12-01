#!/usr/bin/env python3
"""Generate v6 harmonized multi-layer anime CGs for cg_p0_02_wind_resonance & cg_p0_06_kai_lightning_ambush.

Also promotes v5 winners for cg_p0_01_mia_charm (c0) and cg_p0_05_federal_gauge (c3) into
/content/round8_ai_outputs/cgs_raw/. Outputs /content/cg_v6_pair/{cid}_c{0..3}.png
and 2x4 contact sheet /content/cs_cg_v6_pair.jpg.
"""

from __future__ import annotations

import gc
import math
import os
import shutil
import time
from collections import deque
from typing import Any, Dict, List, Tuple

import numpy as np
import torch
from diffusers import (
    AutoencoderKL,
    EulerAncestralDiscreteScheduler,
    StableDiffusionXLImg2ImgPipeline,
    StableDiffusionXLPipeline,
)
from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT_DIR = "/content/cg_v6_pair"
LAYER_DIR = "/content/cg_v6_pair/layers"
CGS_RAW_DIR = "/content/round8_ai_outputs/cgs_raw"
V5_DIR = "/content/cg_v5_candidates"
GRID_OUT = "/content/cs_cg_v6_pair.jpg"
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


def run_txt2img(pipe, prompt: str, neg: str, w: int, h: int, seed: int, steps: int = 28, gs: float = 6.5) -> Image.Image:
    gen = torch.Generator(device="cpu").manual_seed(seed)
    tok_n = max(len(pipe.tokenizer(prompt, truncation=False).input_ids), len(pipe.tokenizer_2(prompt, truncation=False).input_ids))
    if tok_n <= 77:
        return pipe(prompt=prompt, negative_prompt=neg, width=w, height=h, num_inference_steps=steps, guidance_scale=gs, generator=gen).images[0]
    ep, en, pp, pn = encode_sdxl_long_prompt(pipe, prompt, neg)
    return pipe(
        prompt_embeds=ep, negative_prompt_embeds=en,
        pooled_prompt_embeds=pp, negative_pooled_prompt_embeds=pn,
        width=w, height=h, num_inference_steps=steps, guidance_scale=gs, generator=gen,
    ).images[0]


def run_img2img(pipe, prompt: str, neg: str, init_im: Image.Image, strength: float, seed: int, steps: int = 28, gs: float = 6.5) -> Image.Image:
    gen = torch.Generator(device="cpu").manual_seed(seed)
    tok_n = max(len(pipe.tokenizer(prompt, truncation=False).input_ids), len(pipe.tokenizer_2(prompt, truncation=False).input_ids))
    if tok_n <= 77:
        return pipe(prompt=prompt, negative_prompt=neg, image=init_im, strength=strength, num_inference_steps=steps, guidance_scale=gs, generator=gen).images[0]
    ep, en, pp, pn = encode_sdxl_long_prompt(pipe, prompt, neg)
    return pipe(
        prompt_embeds=ep, negative_prompt_embeds=en,
        pooled_prompt_embeds=pp, negative_pooled_prompt_embeds=pn,
        image=init_im, strength=strength, num_inference_steps=steps, guidance_scale=gs, generator=gen,
    ).images[0]


def extract_cream_bg_rgba(pil_img: Image.Image, target_h: int, feather_px: float = 6.0) -> Image.Image:
    """Flood-fill exterior studio cream/white background and feather alpha edge cleanly for painting layers."""
    im = pil_img.convert("RGB")
    arr = np.asarray(im, dtype=np.float32)
    h, w, _ = arr.shape
    border = np.concatenate([
        arr[:4, :, :].reshape(-1, 3),
        arr[:, :4, :].reshape(-1, 3),
        arr[:, -4:, :].reshape(-1, 3),
    ], axis=0)
    bg_med = np.median(border, axis=0)
    dist = np.linalg.norm(arr - bg_med[None, None, :], axis=2)
    luma = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]
    sat = arr.max(axis=2) - arr.min(axis=2)
    cand = (dist <= 44.0) | ((luma >= 205.0) & (sat <= 38.0))

    p_cand = np.pad(cand, 1, mode="constant", constant_values=True)
    ph, pw = p_cand.shape
    ext = np.zeros((ph, pw), dtype=bool)
    q: deque[tuple[int, int]] = deque([(0, 0)])
    ext[0, 0] = True
    while q:
        y, x = q.popleft()
        for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
            if 0 <= ny < ph and 0 <= nx < pw and p_cand[ny, nx] and not ext[ny, nx]:
                ext[ny, nx] = True
                q.append((ny, nx))
    fg_u8 = np.where(ext[1:-1, 1:-1], 0, 255).astype(np.uint8)
    alpha_im = Image.fromarray(fg_u8, mode="L").filter(ImageFilter.GaussianBlur(radius=feather_px * 0.5))
    # Multiply inside-only so halo never expands outward onto cream bg
    alpha_arr = np.minimum(np.asarray(alpha_im, dtype=np.float32), fg_u8.astype(np.float32)).astype(np.uint8)

    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    rgba[:, :, :3] = np.asarray(im, dtype=np.uint8)
    rgba[:, :, 3] = alpha_arr
    cut = Image.fromarray(rgba, mode="RGBA")
    bbox = cut.getbbox()
    if bbox:
        cut = cut.crop(bbox)
    tw = max(1, int(round(cut.width * (target_h / float(max(1, cut.height))))))
    return cut.resize((tw, target_h), Image.Resampling.LANCZOS)


def clean_meadow_slime_base(src_path: str) -> Image.Image:
    """Erase solo blonde swordsman (x=340..680) on v5 cg_p0_02_c1 cleanly while preserving giant slime & sky."""
    base = Image.open(src_path).convert("RGB").resize((W, H), Image.Resampling.LANCZOS)
    arr = np.asarray(base, dtype=np.float32)
    # Sample clean left-column sky/meadow strips (x=40..170) smoothly stretched into fill canvas
    fill = np.zeros_like(arr)
    for x in range(W):
        sx = 40 + (x % 120) if ((x // 120) % 2 == 0) else 159 - (x % 120)
        fill[:, x, :] = arr[:, sx, :]
    # Feathered patch over x=330..695, y=150..768
    mask = np.zeros((H, W), dtype=np.float32)
    mask[140:768, 325:685] = 1.0
    # Smooth horizontal feather at left (300..360) and right (645..705) and top (115..165)
    for x in range(300, 360):
        mask[140:768, x] = (x - 300) / 60.0
    for x in range(645, 705):
        mask[140:768, x] = 1.0 - (x - 645) / 60.0
    for y in range(115, 165):
        mask[y, 325:685] = np.minimum(mask[y, 325:685], (y - 115) / 50.0)
    mask_im = Image.fromarray(np.clip(mask * 255.0, 0, 255).astype(np.uint8), mode="L").filter(ImageFilter.GaussianBlur(radius=18))
    w_m = np.asarray(mask_im, dtype=np.float32)[:, :, None] / 255.0
    out = arr * (1.0 - w_m) + fill * w_m
    return Image.fromarray(np.clip(np.rint(out), 0, 255).astype(np.uint8), mode="RGB")


def make_shaft_arch_cloud(seed: int) -> Image.Image:
    """Blurred + noisy no-human architectural guide for cg_p0_06 dark mill vertical shaft & 3 bolt spots."""
    im = Image.new("RGB", (W, H), (22, 28, 44))
    dr = ImageDraw.Draw(im)
    # Curved stone brick vignette walls
    dr.ellipse([80, -180, W - 80, 560], fill=(34, 42, 62))
    # Overhead dark iron catwalk across y=155..235
    dr.rectangle([160, 155, 1180, 235], fill=(24, 28, 38))
    # Left rusted vertical ladder
    dr.rectangle([110, 20, 200, 560], fill=(64, 48, 38))
    # Lower cracked stone floor
    dr.rectangle([0, 500, W, H], fill=(46, 54, 70))
    # Warm faint lantern hint top-right
    dr.ellipse([1050, 20, 1300, 260], fill=(102, 76, 46))
    # 3 cyan electric impact glow pools on floor
    for bx, by in ((450, 590), (650, 565), (850, 600)):
        dr.ellipse([bx - 80, by - 65, bx + 80, by + 55], fill=(68, 212, 252))
    im = im.filter(ImageFilter.GaussianBlur(radius=32))
    arr = np.asarray(im, dtype=np.float32)
    rng = np.random.default_rng(seed)
    arr = arr + rng.normal(0.0, 12.0, size=arr.shape).astype(np.float32)
    return Image.fromarray(np.clip(np.rint(arr), 0, 255).astype(np.uint8), mode="RGB")


def draw_three_electric_bolts(canvas_rgba: Image.Image) -> Image.Image:
    """Paint 3 shaded perspective crossbow bolts buried in flagstones with bright cyan lightning arcs."""
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    solid = canvas_rgba.copy()
    sd = ImageDraw.Draw(solid)

    bolts = [(450, 590, 68, -172), (650, 565, 22, -178), (850, 600, -34, -168)]
    for bx, by, dx, dy in bolts:
        # Stone impact crack shadow
        sd.ellipse([bx - 30, by - 12, bx + 30, by + 12], fill=(24, 28, 38, 230))
        # Multi-layer electric glow on stones
        gd.ellipse([bx - 75, by - 36, bx + 75, by + 36], fill=(56, 204, 255, 135))
        gd.line([(bx, by), (bx + dx, by + dy)], fill=(78, 224, 255, 220), width=18)
        # Shaded bolt shaft + metallic tip + tail fletching
        sd.line([(bx, by), (bx + dx, by + dy)], fill=(195, 245, 255, 255), width=7)
        sd.line([(bx, by), (bx + int(dx * 0.3), by + int(dy * 0.3))], fill=(88, 102, 118, 255), width=8)
        tx, ty = bx + dx, by + dy
        sd.polygon([(tx, ty), (tx - 10, ty + 16), (tx + 12, ty + 14)], fill=(170, 186, 204, 255))
        # Jagged cyan lightning sparks across flagstones
        gd.line([(bx, by), (bx - 42, by + 26), (bx - 88, by + 12), (bx - 125, by + 38)], fill=(120, 242, 255, 245), width=5)
        gd.line([(bx, by), (bx + 46, by - 18), (bx + 92, by + 14)], fill=(120, 242, 255, 245), width=4)

    glow_blur = glow.filter(ImageFilter.GaussianBlur(radius=9))
    # Composite sharp white-hot cores on top of glow
    core = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    cd = ImageDraw.Draw(core)
    for bx, by, dx, dy in bolts:
        cd.line([(bx, by), (bx + dx, by + dy)], fill=(235, 252, 255, 255), width=3)
        cd.line([(bx, by), (bx - 42, by + 26), (bx - 88, by + 12)], fill=(220, 250, 255, 230), width=2)

    out = Image.alpha_composite(solid, glow_blur)
    return Image.alpha_composite(out, core).convert("RGB")


def main() -> None:
    t0 = time.time()
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(LAYER_DIR, exist_ok=True)
    os.makedirs(CGS_RAW_DIR, exist_ok=True)

    # Promote already-passing v5 CGs (01_c0 and 05_c3)
    for src_nm, dst_nm in [
        ("cg_p0_01_mia_charm_c0.png", "cg_p0_01_mia_charm.png"),
        ("cg_p0_05_federal_gauge_c3.png", "cg_p0_05_federal_gauge.png"),
    ]:
        sp = os.path.join(V5_DIR, src_nm)
        dp = os.path.join(CGS_RAW_DIR, dst_nm)
        assert os.path.exists(sp), f"Missing v5 winner {sp}"
        shutil.copy2(sp, dp)
        log(f"[PROMOTE V5 WINNER] {sp} -> {dp}")

    log("Loading animagine-xl-3.1 + sdxl-vae-fp16-fix...")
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
    log(f"Loaded pipelines in {time.time() - t0:.2f}s")

    tiles: List[Tuple[str, str]] = []

    # ------------------------------------------------------------------
    # PART 1: cg_p0_02_wind_resonance (c0..c3) via Solo Hero Layers + Slime Meadow
    # ------------------------------------------------------------------
    meadow_clean = clean_meadow_slime_base(os.path.join(V5_DIR, "cg_p0_02_wind_resonance_c1.png"))
    meadow_clean.save(os.path.join(LAYER_DIR, "02_meadow_clean.png"))

    p02_harm_prompt = (
        "masterpiece, best quality, newest, dynamic anime RPG battle CG, sunlit green grassy hill, "
        "bearded knight in green armor with fire aura on left, blonde twintail mage girl in red cape "
        "casting golden starlight, spiky orange-brown hair boy in silver armor swinging glowing emerald wind sword slash hitting giant green slime monster on right"
    )
    p02_harm_neg = "disembodied head, floating head, extra heads, collage, cutout border, white outline, flat vector, text, blurry"

    for set_idx in (0, 1):
        baron_raw = run_txt2img(
            p_txt,
            "masterpiece, best quality, newest, anime action illustration, 1boy, solo, upper-to-full body dynamic combat stance facing right, muscular older bearded knight in open-face green steel helmet and green gold armor holding heavy shield with glowing orange fire aura, simple cream background",
            "girl, blonde, closed visor, full face mask, dark background, complex background, text",
            1024, 1024, 8260 + set_idx,
        )
        lina_raw = run_txt2img(
            p_txt,
            "masterpiece, best quality, newest, anime action illustration, 1girl, solo, dynamic spellcasting pose facing right, cute mage girl with blonde high twintails and red ribbons wearing red hooded cloak over white robe, raising wooden staff casting bright golden starlight magic, simple cream background",
            "boy, armor, sword, dark background, complex background, text",
            1024, 1024, 8270 + set_idx,
        )
        aren_raw = run_txt2img(
            p_txt,
            "masterpiece, best quality, newest, anime action illustration, 1boy, solo, dynamic lunging sword slash pose facing right, young hero with short spiky orange-brown chestnut hair and amber eyes in silver breastplate and blue scarf, glowing cyan emblem on chest, swinging glowing emerald wind sword, simple cream background",
            "girl, blonde hair, long hair, beard, dark background, complex background, text",
            1024, 1024, 8280 + set_idx,
        )
        baron_raw.save(os.path.join(LAYER_DIR, f"02_baron_s{set_idx}.png"))
        lina_raw.save(os.path.join(LAYER_DIR, f"02_lina_s{set_idx}.png"))
        aren_raw.save(os.path.join(LAYER_DIR, f"02_aren_s{set_idx}.png"))

        baron_cut = extract_cream_bg_rgba(baron_raw, 470, feather_px=6.0)
        lina_cut = extract_cream_bg_rgba(lina_raw, 450, feather_px=6.0)
        aren_cut = extract_cream_bg_rgba(aren_raw, 540, feather_px=6.0)

        comp = meadow_clean.convert("RGBA")
        comp.alpha_composite(baron_cut, (25, 250))
        comp.alpha_composite(lina_cut, (275, 220))
        comp.alpha_composite(aren_cut, (475, 195))

        # Soft additive resonance glow trails tying Trio attacks into emerald slash
        glow = Image.new("RGB", (W, H), (0, 0, 0))
        gd = ImageDraw.Draw(glow)
        gd.arc([30, 260, 320, 650], 290, 70, fill=(220, 95, 25), width=24)
        gd.line([(430, 330), (650, 415), (760, 400)], fill=(235, 195, 70), width=18)
        gd.arc([620, 220, 1040, 620], 295, 75, fill=(65, 225, 155), width=30)
        glow = glow.filter(ImageFilter.GaussianBlur(radius=14))
        comp_rgb = ImageChops.add(comp.convert("RGB"), glow)
        comp_rgb.save(os.path.join(LAYER_DIR, f"02_comp_s{set_idx}.png"))

        for sub_idx, strength in ((0, 0.36), (1, 0.44)):
            cid_idx = set_idx * 2 + sub_idx
            out_im = run_img2img(p_i2i, p02_harm_prompt, p02_harm_neg, comp_rgb, strength, 8290 + cid_idx, steps=28, gs=6.5)
            out_p = os.path.join(OUT_DIR, f"cg_p0_02_wind_resonance_c{cid_idx}.png")
            out_im.convert("RGB").save(out_p, format="PNG")
            tiles.append((f"cg_p0_02_c{cid_idx} (s={strength})", out_p))
            log(f"[V6] cg_p0_02_c{cid_idx} done")

    # ------------------------------------------------------------------
    # PART 2: cg_p0_06_kai_lightning_ambush (c0..c3) via Shaft Layer + Crossbow Kai + 3 Bolts
    # ------------------------------------------------------------------
    p06_harm_prompt = (
        "masterpiece, best quality, newest, anime visual novel CG, 1boy, dark underground stone brick watermill shaft, "
        "low-angle view, silver-haired boy with goggles in dark hooded cloak crouching high on overhead iron catwalk aiming glowing electric crossbow downward, "
        "three glowing cyan electric crossbow bolts stuck in cracked stone floor below with blue lightning sparks"
    )
    p06_harm_neg = "church, cathedral, stained glass, wizard, magic staff, white outline, cutout border, flat vector, text, blurry"

    for set_idx in (0, 1):
        arch_init = make_shaft_arch_cloud(8650 + set_idx)
        shaft_bg = run_img2img(
            p_i2i,
            "masterpiece, best quality, newest, anime background CG, no humans, dark underground circular stone brick watermill shaft, dramatic low-angle view, rusted iron catwalk walkway spanning upper ceiling, cracked dark stone floor below with blue electric lightning sparks, moody torch and moonlight",
            "1boy, 1girl, human, church, cathedral, stained glass, gothic arch, sky, clouds, daylight, text",
            arch_init, 0.82, 8660 + set_idx, steps=30, gs=6.5,
        )
        kai_raw = run_txt2img(
            p_txt,
            "masterpiece, best quality, newest, anime action illustration, 1boy, solo, full body crouching low aiming wooden metal crossbow downward, low-angle view, spiky silver-white hair, teal goggles on head, dark grey fur-trimmed hooded cloak, glowing blue electric arrow loaded on crossbow, simple cream background",
            "magic staff, wand, sword, rifle, standing straight, dark background, complex background, text",
            1024, 1024, 8670 + set_idx,
        )
        shaft_bg.save(os.path.join(LAYER_DIR, f"06_shaft_s{set_idx}.png"))
        kai_raw.save(os.path.join(LAYER_DIR, f"06_kai_s{set_idx}.png"))

        kai_cut = extract_cream_bg_rgba(kai_raw, 245, feather_px=6.0)
        # Match dim shaft lighting (0.78x luma + cool blue-indigo rim tint)
        k_arr = np.asarray(kai_cut, dtype=np.float32).copy()
        k_arr[:, :, 0] *= 0.72
        k_arr[:, :, 1] *= 0.78
        k_arr[:, :, 2] = np.clip(k_arr[:, :, 2] * 0.90 + 10.0, 0, 255)
        kai_dim = Image.fromarray(np.clip(np.rint(k_arr), 0, 255).astype(np.uint8), mode="RGBA")

        comp6 = shaft_bg.convert("RGBA")
        kx = 660 - kai_dim.width // 2
        ky = max(12, 235 - kai_dim.height)
        comp6.alpha_composite(kai_dim, (kx, ky))
        comp6_rgb = draw_three_electric_bolts(comp6)
        comp6_rgb.save(os.path.join(LAYER_DIR, f"06_comp_s{set_idx}.png"))

        for sub_idx, strength in ((0, 0.38), (1, 0.46)):
            cid_idx = set_idx * 2 + sub_idx
            out_im = run_img2img(p_i2i, p06_harm_prompt, p06_harm_neg, comp6_rgb, strength, 8690 + cid_idx, steps=28, gs=6.5)
            out_p = os.path.join(OUT_DIR, f"cg_p0_06_kai_lightning_ambush_c{cid_idx}.png")
            out_im.convert("RGB").save(out_p, format="PNG")
            tiles.append((f"cg_p0_06_c{cid_idx} (s={strength})", out_p))
            log(f"[V6] cg_p0_06_c{cid_idx} done")

    del p_i2i
    del p_txt
    gc.collect()
    torch.cuda.empty_cache()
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
    log(f"DONE V6 PAIR GRID: {GRID_OUT} ({os.path.getsize(GRID_OUT)} bytes) total={time.time() - t0:.2f}s")


if __name__ == "__main__":
    main()
