#!/usr/bin/env python3
"""Generate v5 painted anime CG candidates (4 CGs x 4 candidates = 16 at 1344x768) on Colab L4.

c0, c1: Native animagine-xl-3.1 txt2img (28 steps, guidance=6.5) with corrected Danbooru tags.
c2, c3: High-strength (0.85-0.86 / 0.82-0.83, 32 steps) img2img over Gaussian-blurred (r=40)
        and Gaussian-noisy (sigma=14) macro color-cloud underpaintings (no vector lines/cutouts).
Outputs /content/cg_v5_candidates/{cid}_c{0..3}.png and 4x4 grid /content/cs_cg_v5_grid.jpg.
"""

from __future__ import annotations

import gc
import os
import time
from typing import Any, Dict, List

import numpy as np
import torch
from diffusers import (
    AutoencoderKL,
    EulerAncestralDiscreteScheduler,
    StableDiffusionXLImg2ImgPipeline,
    StableDiffusionXLPipeline,
)
from PIL import Image, ImageDraw, ImageFilter

OUT_DIR = "/content/cg_v5_candidates"
GRID_OUT = "/content/cs_cg_v5_grid.jpg"
W, H = 1344, 768

SPECS: List[Dict[str, Any]] = [
    {
        "id": "cg_p0_01_mia_charm",
        "neg": (
            "text, watermark, signature, dark brown hair boy, black hair boy, long hair boy, "
            "palm to palm, interlocking fingers, deformed hands, modern clothes, flat vector, 3d, lowres, blurry"
        ),
        "candidates": [
            {
                "mode": "txt2img", "seed": 8131,
                "prompt": (
                    "masterpiece, best quality, newest, anime visual novel CG, 1girl, 1boy, warm medieval bakery interior, "
                    "bread baskets, morning sunlight through window, cheerful brown-haired girl with double buns in sky-blue dress "
                    "and cream apron handing a small wooden pinwheel charm on string and paper pastry bag across wooden counter "
                    "to boy with short spiky orange-brown hair, amber eyes, silver shoulder armor, blue scarf"
                ),
            },
            {
                "mode": "txt2img", "seed": 8132,
                "prompt": (
                    "masterpiece, best quality, newest, anime visual novel CG, 1girl, 1boy, warm medieval bakery interior, "
                    "bread baskets, morning sunlight through window, cheerful brown-haired girl with double buns in sky-blue dress "
                    "and cream apron handing a small wooden pinwheel charm on string and paper pastry bag across wooden counter "
                    "to boy with short spiky orange-brown hair, amber eyes, silver shoulder armor, blue scarf"
                ),
            },
            {
                "mode": "img2img", "seed": 8133, "strength": 0.86,
                "prompt": (
                    "masterpiece, best quality, newest, anime visual novel CG, 1girl, 1boy, warm medieval bakery interior, "
                    "bread baskets, morning sunlight through window, cheerful brown-haired girl with double buns in sky-blue dress "
                    "and cream apron handing a small wooden pinwheel charm on string and paper pastry bag across wooden counter "
                    "to boy with short spiky orange-brown hair, amber eyes, silver shoulder armor, blue scarf"
                ),
            },
            {
                "mode": "img2img", "seed": 8134, "strength": 0.83,
                "prompt": (
                    "masterpiece, best quality, newest, anime visual novel CG, 1girl, 1boy, warm medieval bakery interior, "
                    "bread baskets, morning sunlight through window, cheerful brown-haired girl with double buns in sky-blue dress "
                    "and cream apron handing a small wooden pinwheel charm on string and paper pastry bag across wooden counter "
                    "to boy with short spiky orange-brown hair, amber eyes, silver shoulder armor, blue scarf"
                ),
            },
        ],
    },
    {
        "id": "cg_p0_02_wind_resonance",
        "neg": (
            "text, watermark, disembodied head, floating head, dwarf, tiny head in grass, white dress, "
            "long hair boy, extra heads, flat vector, collage, 3d, lowres, blurry"
        ),
        "candidates": [
            {
                "mode": "txt2img", "seed": 8231,
                "prompt": (
                    "masterpiece, best quality, newest, dynamic anime RPG battle CG, sunlit green grassy meadow, "
                    "spiky orange-brown hair boy in silver breastplate and blue cape with glowing cyan chest emblem "
                    "unleashing giant emerald-gold wind crescent sword slash against green slimes and skeleton warrior on right, "
                    "blonde twintail mage girl in red cape casting golden starlight and bearded knight in green armor behind"
                ),
            },
            {
                "mode": "txt2img", "seed": 8232,
                "prompt": (
                    "masterpiece, best quality, newest, dynamic anime action CG, sunlit grassy hill, foreground boy with "
                    "short spiky orange-brown hair in silver armor and blue scarf swinging glowing emerald wind sword arc "
                    "slicing green slime monster, blonde twintail girl in red hooded cloak with wooden staff and "
                    "bearded green-armored knight channeling fire and starlight aura"
                ),
            },
            {
                "mode": "img2img", "seed": 8233, "strength": 0.86,
                "prompt": (
                    "masterpiece, best quality, newest, dynamic anime RPG battle CG, sunlit green grassy meadow, "
                    "spiky orange-brown hair boy in silver breastplate and blue cape with glowing cyan chest emblem "
                    "unleashing giant emerald-gold wind crescent sword slash against green slimes and skeleton warrior on right, "
                    "blonde twintail mage girl in red cape casting golden starlight and bearded knight in green armor behind"
                ),
            },
            {
                "mode": "img2img", "seed": 8234, "strength": 0.83,
                "prompt": (
                    "masterpiece, best quality, newest, dynamic anime action CG, sunlit grassy hill, foreground boy with "
                    "short spiky orange-brown hair in silver armor and blue scarf swinging glowing emerald wind sword arc "
                    "slicing green slime monster, blonde twintail girl in red hooded cloak with wooden staff and "
                    "bearded green-armored knight channeling fire and starlight aura"
                ),
            },
        ],
    },
    {
        "id": "cg_p0_05_federal_gauge",
        "neg": (
            "face, head, full body, needle outside dial, red rod over fingers, needle overlapping hand, "
            "lollipop, flat vector, minimalist, diagram, cartoon, text, letters, blurry"
        ),
        "candidates": [
            {
                "mode": "txt2img", "seed": 8531,
                "prompt": (
                    "masterpiece, best quality, newest, anime visual novel CG, no human face, dramatic close-up object focus, "
                    "armored leather-gloved hand gripping outer left rim of an antique weathered round brass industrial pressure gauge, "
                    "cracked glass face, small red pointer needle inside dial face pointing right, black oil soot, "
                    "dark watermill room with rusted iron cogwheels behind, warm torchlight"
                ),
            },
            {
                "mode": "txt2img", "seed": 8532,
                "prompt": (
                    "masterpiece, best quality, newest, anime visual novel CG, no human face, dramatic close-up object focus, "
                    "armored leather-gloved hand gripping outer left rim of an antique weathered round brass industrial pressure gauge, "
                    "cracked glass face, small red pointer needle inside dial face pointing right, black oil soot, "
                    "dark watermill room with rusted iron cogwheels behind, warm torchlight"
                ),
            },
            {
                "mode": "img2img", "seed": 8533, "strength": 0.85,
                "prompt": (
                    "masterpiece, best quality, newest, anime visual novel CG, no human face, dramatic close-up object focus, "
                    "armored leather-gloved hand gripping outer left rim of an antique weathered round brass industrial pressure gauge, "
                    "cracked glass face, small red pointer needle inside dial face pointing right, black oil soot, "
                    "dark watermill room with rusted iron cogwheels behind, warm torchlight"
                ),
            },
            {
                "mode": "img2img", "seed": 8534, "strength": 0.82,
                "prompt": (
                    "masterpiece, best quality, newest, anime visual novel CG, no human face, dramatic close-up object focus, "
                    "armored leather-gloved hand gripping outer left rim of an antique weathered round brass industrial pressure gauge, "
                    "cracked glass face, small red pointer needle inside dial face pointing right, black oil soot, "
                    "dark watermill room with rusted iron cogwheels behind, warm torchlight"
                ),
            },
        ],
    },
    {
        "id": "cg_p0_06_kai_lightning_ambush",
        "neg": (
            "church, cathedral, stained glass, gothic arch, wizard, magic staff, robe, "
            "standing on ground, sky, clouds, vertical lightning beam from sky, flat vector, diagram, text, blurry"
        ),
        "candidates": [
            {
                "mode": "txt2img", "seed": 8631,
                "prompt": (
                    "masterpiece, best quality, newest, anime visual novel CG, 1boy, dramatic low-angle worm's-eye view, "
                    "dark underground stone brick watermill chamber, rusted iron catwalk bridge high overhead, "
                    "silver-haired boy with goggles and dark grey fur-trimmed hooded cloak crouching on high iron walkway "
                    "aiming glowing blue electric crossbow downward, three glowing cyan electric arrows stuck in cracked stone floor in foreground with blue lightning sparks"
                ),
            },
            {
                "mode": "txt2img", "seed": 8632,
                "prompt": (
                    "masterpiece, best quality, newest, anime visual novel CG, 1boy, dramatic low-angle worm's-eye view, "
                    "dark underground stone brick watermill chamber, rusted iron catwalk bridge high overhead, "
                    "silver-haired boy with goggles and dark grey fur-trimmed hooded cloak crouching on high iron walkway "
                    "aiming glowing blue electric crossbow downward, three glowing cyan electric arrows stuck in cracked stone floor in foreground with blue lightning sparks"
                ),
            },
            {
                "mode": "img2img", "seed": 8633, "strength": 0.85,
                "prompt": (
                    "masterpiece, best quality, newest, anime visual novel CG, 1boy, dramatic low-angle worm's-eye view, "
                    "dark underground stone brick watermill chamber, rusted iron catwalk bridge high overhead, "
                    "silver-haired boy with goggles and dark grey fur-trimmed hooded cloak crouching on high iron walkway "
                    "aiming glowing blue electric crossbow downward, three glowing cyan electric arrows stuck in cracked stone floor in foreground with blue lightning sparks"
                ),
            },
            {
                "mode": "img2img", "seed": 8634, "strength": 0.82,
                "prompt": (
                    "masterpiece, best quality, newest, anime visual novel CG, 1boy, dramatic low-angle worm's-eye view, "
                    "dark underground stone brick watermill chamber, rusted iron catwalk bridge high overhead, "
                    "silver-haired boy with goggles and dark grey fur-trimmed hooded cloak crouching on high iron walkway "
                    "aiming glowing blue electric crossbow downward, three glowing cyan electric arrows stuck in cracked stone floor in foreground with blue lightning sparks"
                ),
            },
        ],
    },
]


def log(msg: str) -> None:
    print(f"[{time.strftime('%H:%M:%S')}] {msg}", flush=True)


def make_soft_color_cloud(cid: str, seed: int) -> Image.Image:
    """Create Gaussian-blurred (r=40) + Gaussian-noisy (sigma=14) painterly color-cloud underpainting."""
    im = Image.new("RGB", (W, H), (36, 30, 26))
    dr = ImageDraw.Draw(im)

    if cid == "cg_p0_01_mia_charm":
        im = Image.new("RGB", (W, H), (143, 91, 56))
        dr = ImageDraw.Draw(im)
        dr.ellipse([440, -40, 920, 380], fill=(252, 228, 156))  # morning window sunlight
        dr.ellipse([60, 120, 310, 480], fill=(224, 134, 58))    # bakery stone oven glow
        dr.ellipse([1020, 120, 1320, 490], fill=(186, 126, 68)) # bread shelf amber
        # Mia (left): brown buns, sky-blue dress, cream apron
        dr.ellipse([210, 175, 430, 380], fill=(166, 98, 66))
        dr.ellipse([175, 340, 515, 650], fill=(104, 166, 212))
        dr.ellipse([240, 420, 485, 690], fill=(242, 224, 184))
        # Aren (right): spiky orange-brown hair, peach skin, silver armor, blue scarf
        dr.ellipse([780, 120, 1050, 355], fill=(204, 118, 52))
        dr.ellipse([735, 350, 1105, 680], fill=(190, 200, 216))
        dr.ellipse([780, 345, 960, 465], fill=(64, 118, 178))
        # Center gift counter, paper pastry bag, small wooden pinwheel charm
        dr.ellipse([515, 425, 765, 725], fill=(238, 206, 146))
        dr.rectangle([0, 575, W, H], fill=(116, 70, 38))

    elif cid == "cg_p0_02_wind_resonance":
        im = Image.new("RGB", (W, H), (126, 192, 238))
        dr = ImageDraw.Draw(im)
        dr.rectangle([0, 405, W, H], fill=(91, 164, 70))       # sunlit meadow
        dr.ellipse([560, 20, 880, 290], fill=(248, 228, 152))   # warm sunlit haze
        # Left: bearded green knight + fiery orange glow
        dr.ellipse([65, 255, 335, 695], fill=(82, 124, 68))
        dr.ellipse([45, 290, 325, 620], fill=(240, 136, 54))
        # Mid-left: blonde twintails + red cape + golden starlight
        dr.ellipse([335, 195, 515, 375], fill=(242, 208, 96))
        dr.ellipse([315, 325, 555, 675], fill=(184, 52, 48))
        dr.ellipse([445, 145, 585, 315], fill=(255, 234, 132))
        # Center: orange-brown hair boy, silver armor, blue cape, emerald-gold wind arc
        dr.ellipse([610, 145, 835, 345], fill=(208, 118, 52))
        dr.ellipse([545, 325, 895, 695], fill=(188, 202, 218))
        dr.ellipse([525, 355, 745, 695], fill=(56, 108, 178))
        dr.arc([680, 200, 1120, 640], start=280, end=80, fill=(84, 240, 172), width=70)
        # Right: teal slime + bone-white skeleton warrior
        dr.ellipse([995, 485, 1155, 645], fill=(68, 196, 166))
        dr.ellipse([1065, 245, 1285, 635], fill=(226, 222, 206))

    elif cid == "cg_p0_05_federal_gauge":
        im = Image.new("RGB", (W, H), (38, 30, 24))
        dr = ImageDraw.Draw(im)
        dr.ellipse([860, -60, 1360, 440], fill=(184, 107, 46))  # warm torchlight glow
        dr.ellipse([-40, -60, 480, 420], fill=(78, 52, 36))     # dark rusted mill cogwheel mass
        # Lower-left dark steel-leather gauntlet mass
        dr.ellipse([55, 310, 465, 745], fill=(92, 98, 108))
        # Center-right weathered brass bezel + aged cream dial + crimson danger hint
        dr.ellipse([505, 150, 975, 620], fill=(162, 124, 64))
        dr.ellipse([550, 195, 930, 575], fill=(232, 218, 184))
        dr.ellipse([755, 335, 895, 425], fill=(206, 58, 48))

    elif cid == "cg_p0_06_kai_lightning_ambush":
        im = Image.new("RGB", (W, H), (27, 34, 52))
        dr = ImageDraw.Draw(im)
        dr.rectangle([0, 495, W, H], fill=(48, 56, 72))        # dark cracked flagstone floor
        dr.rectangle([160, 155, 1180, 245], fill=(38, 44, 58))  # overhead dark iron catwalk mass
        dr.rectangle([120, 40, 210, 540], fill=(64, 50, 42))    # rusted ladder cloud
        # Silver-haired hooded ranger silhouette on catwalk
        dr.ellipse([575, 55, 775, 235], fill=(92, 102, 118))
        dr.ellipse([630, 55, 725, 135], fill=(208, 216, 228))
        # 3 cyan electric bolt impact clouds on lower stone floor
        for bx, by in ((450, 590), (650, 565), (850, 600)):
            dr.ellipse([bx - 85, by - 75, bx + 85, by + 55], fill=(66, 208, 250))

    im = im.filter(ImageFilter.GaussianBlur(radius=40))
    arr = np.asarray(im, dtype=np.float32)
    rng = np.random.default_rng(seed)
    arr = arr + rng.normal(0.0, 14.0, size=arr.shape).astype(np.float32)
    return Image.fromarray(np.clip(np.rint(arr), 0, 255).astype(np.uint8), mode="RGB")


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


def main() -> None:
    t0 = time.time()
    os.makedirs(OUT_DIR, exist_ok=True)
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

    tile_paths: List[tuple[str, str]] = []
    for sp in SPECS:
        cid = sp["id"]
        neg = sp["neg"]
        for idx, cand in enumerate(sp["candidates"]):
            out_p = os.path.join(OUT_DIR, f"{cid}_c{idx}.png")
            prompt = cand["prompt"]
            seed = cand["seed"]
            gen = torch.Generator(device="cpu").manual_seed(seed)
            ts = time.time()
            tok_n = max(
                len(p_txt.tokenizer(prompt, truncation=False).input_ids),
                len(p_txt.tokenizer_2(prompt, truncation=False).input_ids),
            )
            if cand["mode"] == "txt2img":
                if tok_n <= 77:
                    im = p_txt(
                        prompt=prompt, negative_prompt=neg,
                        width=W, height=H, num_inference_steps=28, guidance_scale=6.5, generator=gen,
                    ).images[0]
                else:
                    ep, en, pp, pn = encode_sdxl_long_prompt(p_txt, prompt, neg)
                    im = p_txt(
                        prompt_embeds=ep, negative_prompt_embeds=en,
                        pooled_prompt_embeds=pp, negative_pooled_prompt_embeds=pn,
                        width=W, height=H, num_inference_steps=28, guidance_scale=6.5, generator=gen,
                    ).images[0]
            else:
                init_im = make_soft_color_cloud(cid, seed)
                if tok_n <= 77:
                    im = p_i2i(
                        prompt=prompt, negative_prompt=neg, image=init_im,
                        strength=cand["strength"], num_inference_steps=32, guidance_scale=7.0, generator=gen,
                    ).images[0]
                else:
                    ep, en, pp, pn = encode_sdxl_long_prompt(p_i2i, prompt, neg)
                    im = p_i2i(
                        prompt_embeds=ep, negative_prompt_embeds=en,
                        pooled_prompt_embeds=pp, negative_pooled_prompt_embeds=pn,
                        image=init_im, strength=cand["strength"], num_inference_steps=32,
                        guidance_scale=7.0, generator=gen,
                    ).images[0]
            im.convert("RGB").save(out_p, format="PNG")
            tile_paths.append((f"{cid}_c{idx} ({cand['mode']}, s={seed})", out_p))
            log(f"[V5 CAND] {cid}_c{idx} mode={cand['mode']} tok={tok_n} in {time.time() - ts:.2f}s")

    del p_i2i
    del p_txt
    gc.collect()
    torch.cuda.empty_cache()
    free_gb = torch.cuda.mem_get_info()[0] / (1024**3)
    log(f"Unloaded diffusion; free VRAM={free_gb:.2f} GB")

    # Compose 4 cols x 4 rows contact sheet (480x270 per tile + 24px label bar)
    cols, tw, th = 4, 480, 270
    rows = 4
    canvas = Image.new("RGB", (cols * tw, rows * (th + 24)), (22, 22, 26))
    dr = ImageDraw.Draw(canvas)
    for i, (lbl, p) in enumerate(tile_paths):
        r, c = divmod(i, cols)
        x0, y0 = c * tw, r * (th + 24)
        im = Image.open(p).convert("RGB").resize((tw, th), Image.Resampling.LANCZOS)
        canvas.paste(im, (x0, y0 + 24))
        dr.text((x0 + 6, y0 + 4), lbl, fill=(242, 242, 242))
    canvas.save(GRID_OUT, format="JPEG", quality=90)
    log(f"DONE V5 GRID: {GRID_OUT} ({os.path.getsize(GRID_OUT)} bytes) total={time.time() - t0:.2f}s")


if __name__ == "__main__":
    main()
