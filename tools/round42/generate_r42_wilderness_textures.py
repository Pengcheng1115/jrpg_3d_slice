#!/usr/bin/env python3
"""Generate crisp HD-2D textures and R42 high-detail inlays for Round 42 Wave 2."""

from pathlib import Path
import math
import random
from PIL import Image


ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = ROOT / "godot_project" / "assets" / "round42" / "textures"


def _clamp_u8(val: float) -> int:
    return max(0, min(255, int(round(val))))


def _mix(c1: tuple[int, int, int], c2: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    t = max(0.0, min(1.0, t))
    return (
        _clamp_u8(c1[0] + (c2[0] - c1[0]) * t),
        _clamp_u8(c1[1] + (c2[1] - c1[1]) * t),
        _clamp_u8(c1[2] + (c2[2] - c1[2]) * t),
    )


def _smoothstep(edge0: float, edge1: float, x: float) -> float:
    t = max(0.0, min(1.0, (x - edge0) / max(1e-6, edge1 - edge0)))
    return t * t * (3.0 - 2.0 * t)


def make_bronze_organ_pipe() -> Image.Image:
    """128x256 rich burnished tarnished antique-bronze/brass organ pipe texture."""
    w, h = 128, 256
    img = Image.new("RGBA", (w, h))
    px = img.load()
    rng = random.Random(4207)

    deep_shadow = (36, 26, 15)
    tarnished = (88, 64, 30)
    warm_brass = (164, 122, 54)
    specular_gold = (234, 198, 114)
    verdigris = (64, 124, 108)
    rivet_hi = (248, 224, 154)
    rivet_sh = (28, 20, 11)

    collar_ys = {24, 25, 26, 27, 28, 92, 93, 94, 95, 96, 178, 179, 180, 181, 182, 234, 235, 236}

    for y in range(h):
        top_soot = 0.22 * max(0.0, 1.0 - y / 24.0)
        for x in range(w):
            u = x / float(w)
            # Strong metallic anisotropic highlight curve across cylinder circumference
            cyl_spec = max(0.0, math.cos((u - 0.30) * math.pi * 2.0)) ** 3.2
            sec_spec = max(0.0, math.cos((u - 0.72) * math.pi * 2.0)) ** 5.0 * 0.48
            flute = math.sin(u * 12.0 * math.pi * 2.0) * 0.5 + 0.5
            grain = (((x * 11 + y * 5) % 9) / 9.0 - 0.5) * 0.06 - rng.random() * 0.04

            lum = 0.24 + flute * 0.22 + cyl_spec * 0.62 + sec_spec + grain - top_soot
            lum = max(0.0, min(1.0, lum))

            if lum < 0.30:
                col = _mix(deep_shadow, tarnished, lum / 0.30)
            elif lum < 0.62:
                col = _mix(tarnished, warm_brass, (lum - 0.30) / 0.32)
            else:
                col = _mix(warm_brass, specular_gold, (lum - 0.62) / 0.38)

            if y in collar_ys:
                col = _mix(col, specular_gold if (y % 5 in (0, 2)) else deep_shadow, 0.58)
            elif (29 <= y <= 38 or 97 <= y <= 108 or 183 <= y <= 194) and ((x * 7 + y * 5) % 13 < 3):
                col = _mix(col, verdigris, 0.42)

            if x in (0, 64):
                col = _mix(col, rivet_sh, 0.52)

            px[x, y] = (*col, 255)

    for ry in (26, 94, 180):
        for rx in range(8, w, 16):
            for dx, dy, rc in ((0, 0, rivet_hi), (1, 0, rivet_hi), (0, 1, rivet_hi), (-1, 1, rivet_sh), (1, 2, rivet_sh), (0, 2, rivet_sh)):
                px[(rx + dx) % w, min(h - 1, ry + dy)] = (*rc, 255)

    return img


def make_wind_rune_mandala() -> Image.Image:
    """1024x1024 crisp anti-aliased carved slate-stone + bronze/teal Wind-Seal mandala."""
    size = 1024
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    cx = cy = (size - 1) * 0.5

    slate_deep = (42, 46, 52)
    slate_mid = (68, 73, 79)
    slate_hi = (98, 102, 104)
    bronze_dark = (112, 84, 44)
    bronze_gold = (196, 158, 86)
    rune_cyan = (104, 224, 232)
    rune_gold = (242, 206, 118)
    moss_dark = (68, 88, 58)

    for py in range(size):
        dy = (py - cy) / (size * 0.5)
        dy2 = dy * dy
        for px_i in range(size):
            dx = (px_i - cx) / (size * 0.5)
            r = math.sqrt(dx * dx + dy2)
            if r > 0.992:
                continue

            ang = math.atan2(dy, dx)
            if ang < 0.0:
                ang += math.tau

            # Subtle natural carved stone grain & radial paving blocks
            grain = 0.5 + 0.28 * math.sin(px_i * 0.08 + py * 0.06) + 0.22 * math.cos(px_i * 0.17 - py * 0.13)
            stone_col = _mix(slate_deep, slate_mid, 0.35 + 0.55 * grain)

            # Soft outer radial alpha feather so inlay melts naturally into flagstones
            alpha_f = 1.0 - _smoothstep(0.84, 0.985, r)
            # Inner stone clearing slightly lighter/translucent so plaza cobbles show softly through
            if r < 0.84:
                inner_tint = 0.68 + 0.18 * math.sin(r * 18.0)
                alpha_f = min(alpha_f, inner_tint)

            # Concentric chiseled stone joints & bronze trim grooves
            ring_outer_bronze = max(0.0, 1.0 - abs(r - 0.865) / 0.011)
            ring_glyph_outer = max(0.0, 1.0 - abs(r - 0.780) / 0.008)
            ring_glyph_inner = max(0.0, 1.0 - abs(r - 0.655) / 0.008)
            ring_mid_bronze = max(0.0, 1.0 - abs(r - 0.485) / 0.010)
            ring_core_glow = max(0.0, 1.0 - abs(r - 0.265) / 0.011)
            ring_center = max(0.0, 1.0 - abs(r - 0.115) / 0.009)

            # Delicate 8-ray & 16-ray wind compass spokes
            d_ang8 = abs(((ang * 8.0 / math.tau) + 0.5) % 1.0 - 0.5) * r * 0.785
            spoke8 = (1.0 - _smoothstep(0.0025, 0.0075, d_ang8)) if (0.12 <= r <= 0.86) else 0.0

            d_ang16 = abs(((ang * 16.0 / math.tau) + 0.5) % 1.0 - 0.5) * r * 0.392
            spoke16 = (1.0 - _smoothstep(0.0020, 0.0060, d_ang16)) if (0.49 <= r <= 0.78) else 0.0

            # Delicate star-petal & interlocking wind curves
            petal_r = 0.565 + 0.068 * math.cos(ang * 8.0)
            petal_curve = max(0.0, 1.0 - abs(r - petal_r) / 0.0065)
            wave_r = 0.375 + 0.045 * math.sin(ang * 12.0)
            wave_curve = max(0.0, 1.0 - abs(r - wave_r) / 0.0055)

            # Ancient carved glyph ticks in rune band (0.675..0.760)
            sector_u = ((ang * 24.0 / math.tau) % 1.0)
            in_band = (0.675 <= r <= 0.760)
            glyph_bar = 0.0
            if in_band:
                radial_bar = 1.0 - _smoothstep(0.10, 0.22, abs(sector_u - 0.5))
                cross_bar = 1.0 - _smoothstep(0.004, 0.010, abs(r - 0.718)) if (0.28 <= sector_u <= 0.72) else 0.0
                diag_bar = 1.0 - _smoothstep(0.004, 0.010, abs((r - 0.680) * 8.0 - (sector_u - 0.25))) if (0.25 <= sector_u <= 0.75) else 0.0
                glyph_bar = max(radial_bar * 0.85, cross_bar, diag_bar * 0.75)

            # Stone bevel highlight & dark recess groove
            if ring_outer_bronze > 0.05 or ring_mid_bronze > 0.05:
                b_amt = max(ring_outer_bronze, ring_mid_bronze)
                bronze_shade = _mix(bronze_dark, bronze_gold, 0.45 + 0.45 * math.sin(ang * 6.0 + r * 10.0))
                stone_col = _mix(stone_col, bronze_shade, b_amt * 0.90)
                alpha_f = max(alpha_f, b_amt * 0.96)

            glow_w = max(
                ring_glyph_outer * 0.82,
                ring_glyph_inner * 0.82,
                ring_core_glow * 0.95,
                ring_center * 0.88,
                petal_curve * 0.88,
                wave_curve * 0.82,
                glyph_bar * 0.88,
                spoke8 * 0.75,
                spoke16 * 0.58,
            )

            if glow_w > 0.02:
                rune_mix = _mix(rune_cyan, rune_gold, 0.22 + 0.58 * (spoke8 + ring_mid_bronze * 0.5))
                if ring_core_glow > 0.35 or ring_center > 0.35:
                    rune_mix = _mix(rune_cyan, (214, 250, 252), 0.35)
                stone_col = _mix(stone_col, rune_mix, min(1.0, glow_w))
                alpha_f = max(alpha_f, min(1.0, 0.58 + glow_w * 0.42))
            elif (0.88 <= r <= 0.94) and ((px_i * 7 + py * 11) % 29 == 0):
                stone_col = _mix(stone_col, moss_dark, 0.45)

            # Crisp rim dark bevel line outside bronze edge
            if abs(r - 0.878) < 0.005:
                stone_col = _mix(stone_col, slate_hi, 0.42)

            px[px_i, py] = (stone_col[0], stone_col[1], stone_col[2], _clamp_u8(alpha_f * 255.0))

    return img


def make_pixel_mountain_cliff() -> Image.Image:
    """256x256 earthy stepped Mediterranean mountain cliff rock (darker crevices, sunlit crags)."""
    w, h = 256, 256
    img = Image.new("RGBA", (w, h))
    px = img.load()

    crevice_dark = (46, 48, 54)
    slate_rock = (78, 79, 82)
    limestone_mid = (114, 108, 94)
    ridge_warm = (146, 136, 118)
    moss_pine = (76, 92, 60)

    for y in range(h):
        qy = (y // 2) * 2
        strata = math.sin(qy * 0.105) * 0.5 + 0.5
        for x in range(w):
            qx = (x // 2) * 2
            ridge = math.sin(qx * 0.075 + qy * 0.045) * 0.5 + 0.5
            crag = math.cos(qx * 0.19 - qy * 0.14) * 0.5 + 0.5
            grain = ((qx * 13 + qy * 29) % 17) / 17.0
            val = 0.36 * strata + 0.34 * ridge + 0.18 * crag + 0.12 * grain
            if val < 0.27:
                col = crevice_dark
            elif val < 0.52:
                col = slate_rock
            elif val < 0.77:
                col = limestone_mid
            else:
                col = ridge_warm

            shelf = (qy + int(math.sin(qx * 0.055) * 7)) % 36
            if shelf in (0, 2, 4):
                col = _mix(col, crevice_dark, 0.58)
            elif shelf in (6, 8) and (qx * 5 + qy) % 7 < 3:
                col = _mix(col, moss_pine, 0.55)

            px[x, y] = (*col, 255)
    return img


def make_pixel_campfire_flame() -> Image.Image:
    """64x64 crisp pixel-art campfire flame quad texture (transparent backdrop)."""
    grid = 32
    small = Image.new("RGBA", (grid, grid), (0, 0, 0, 0))
    px = small.load()

    col_edge = (224, 64, 18)
    col_mid = (248, 146, 32)
    col_hi = (255, 224, 96)
    col_core = (255, 250, 206)

    for y in range(grid):
        ny = (grid - 1 - y) / float(grid - 1)
        for x in range(grid):
            nx = (x - 15.5) / 11.5
            tongue_shift = 0.26 * math.sin(ny * 7.2) * ny
            width = 0.92 * (1.0 - ny ** 1.15) * (0.78 + 0.22 * math.cos(ny * 10.0))
            side_tongue = math.exp(-((nx - 0.36) * 4.6) ** 2 - ((ny - 0.32) * 3.8) ** 2)
            left_tongue = math.exp(-((nx + 0.38) * 4.8) ** 2 - ((ny - 0.24) * 4.2) ** 2)
            dist = abs(nx - tongue_shift) / max(0.06, width)

            heat = max(0.0, 1.0 - dist) + 0.55 * side_tongue + 0.48 * left_tongue
            if ny < 0.04 or ny > 0.95:
                heat *= 0.4

            if heat > 0.98 and ny < 0.54:
                px[x, y] = (*col_core, 255)
            elif heat > 0.72:
                px[x, y] = (*col_hi, 255)
            elif heat > 0.48:
                px[x, y] = (*col_mid, 255)
            elif heat > 0.32:
                px[x, y] = (*col_edge, 255)

    for sx, sy, sc in ((12, 5, col_hi), (19, 3, col_mid), (22, 8, col_hi), (9, 10, col_edge), (16, 1, col_core)):
        px[sx, sy] = (*sc, 255)

    return small.resize((64, 64), Image.Resampling.NEAREST)


def make_pixel_log_bark() -> Image.Image:
    """64x64 seamless weathered pixel bark texture."""
    w, h = 64, 64
    img = Image.new("RGBA", (w, h))
    px = img.load()
    bark_deep = (46, 30, 20)
    bark_mid = (80, 54, 34)
    bark_hi = (112, 80, 52)
    lichen = (94, 106, 74)
    for y in range(h):
        qy = (y // 2) * 2
        for x in range(w):
            qx = (x // 2) * 2
            ridge = math.sin(qx * 0.39 + math.sin(qy * 0.20) * 1.4) * 0.5 + 0.5
            crack = ((qx * 7 + qy * 19) % 13) / 13.0
            v = ridge * 0.68 + crack * 0.32
            col = bark_deep if v < 0.30 else (bark_mid if v < 0.68 else bark_hi)
            if (qx * 17 + qy * 23) % 31 == 0 and v > 0.55:
                col = _mix(col, lichen, 0.55)
            px[x, y] = (*col, 255)
    return img


def make_pixel_log_endgrain() -> Image.Image:
    """64x64 chiseled pixel growth-ring log cross-section."""
    w, h = 64, 64
    img = Image.new("RGBA", (w, h))
    px = img.load()
    bark_rim = (50, 34, 22)
    heart = (114, 76, 44)
    sap_hi = (172, 130, 84)
    sap_mid = (140, 100, 62)
    c = (w - 1) * 0.5
    for y in range(h):
        qy = (y // 2) * 2
        for x in range(w):
            qx = (x // 2) * 2
            dx = (qx - c) / c
            dy = (qy - c) / c
            r = math.hypot(dx, dy)
            ang = math.atan2(dy, dx)
            if r > 0.86:
                col = bark_rim
            else:
                ring = math.sin(r * 28.0 + math.sin(ang * 3.0) * 0.6) * 0.5 + 0.5
                col = _mix(sap_mid, sap_hi, 0.25 + 0.65 * ring)
                if r < 0.28:
                    col = _mix(col, heart, 0.55)
                if abs(ang - 0.85) < 0.055 and r > 0.08:
                    col = bark_rim
            px[x, y] = (*col, 255)
    return img


def make_pixel_ancient_finial_stone() -> Image.Image:
    """64x64 chiseled cream limestone texture for fountain windbell finial."""
    w, h = 64, 64
    img = Image.new("RGBA", (w, h))
    px = img.load()
    base_sh = (118, 114, 106)
    base_mid = (164, 158, 144)
    base_hi = (198, 190, 174)
    moss = (92, 116, 78)
    for y in range(h):
        qy = (y // 2) * 2
        for x in range(w):
            qx = (x // 2) * 2
            flute = math.sin(qx * 0.3927) * 0.5 + 0.5
            grain = ((qx * 11 + qy * 19) % 13) / 13.0
            v = flute * 0.6 + grain * 0.4
            col = _mix(base_sh, base_mid, v * 1.4) if v < 0.55 else _mix(base_mid, base_hi, (v - 0.55) / 0.45)
            if y % 16 in (0, 2):
                col = _mix(col, base_sh, 0.42)
            if (qx * 7 + qy * 13) % 23 == 0 and y > 40:
                col = _mix(col, moss, 0.52)
            px[x, y] = (*col, 255)
    return img


def make_ground_shadow_oval() -> Image.Image:
    """128x128 strong warm-charcoal elliptical ground contact shadow decal."""
    size = 128
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    c = (size - 1) * 0.5
    for y in range(size):
        dy = (y - c) / c
        for x in range(size):
            dx = (x - c) / c
            r = math.hypot(dx, dy)
            if r >= 0.98:
                continue
            core = 1.0 - _smoothstep(0.28, 0.96, r)
            alpha = _clamp_u8(236.0 * (core ** 1.15))
            px[x, y] = (14, 11, 8, alpha)
    return img


def make_soft_wind_orb() -> Image.Image:
    """64x64 luminous cyan-gold soft glowing spirit wind-orb sprite."""
    size = 64
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    c = (size - 1) * 0.5
    for y in range(size):
        dy = (y - c) / c
        for x in range(size):
            dx = (x - c) / c
            r = math.hypot(dx, dy)
            if r >= 0.98:
                continue
            core = math.exp(-(r * r) * 7.5)
            halo = (1.0 - _smoothstep(0.18, 0.96, r)) ** 1.8
            col = _mix((92, 236, 224), (255, 244, 186), min(1.0, core * 1.15))
            alpha = _clamp_u8(255.0 * min(1.0, core * 0.85 + halo * 0.55))
            px[x, y] = (*col, alpha)
    return img


def make_wind_ribbon_arc() -> Image.Image:
    """256x64 luminous swirling Wind-Vein spirit ribbon texture."""
    w, h = 256, 64
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    for y in range(h):
        v = (y / float(h - 1)) * 2.0 - 1.0
        for x in range(w):
            u = x / float(w - 1)
            end_fade = math.sin(u * math.pi) ** 0.75
            band_c = math.sin(u * math.pi * 3.0) * 0.22
            d = abs(v - band_c)
            core = math.exp(-(d * d) * 14.0)
            thread = math.exp(-((abs(v + band_c * 0.6) - 0.34) ** 2) * 32.0) * 0.45
            alpha = min(1.0, (core * 0.92 + thread) * end_fade)
            col = _mix((76, 232, 236), (252, 218, 120), 0.35 + 0.55 * math.sin(u * math.pi * 2.0))
            if core > 0.72:
                col = _mix(col, (236, 255, 252), 0.45)
            px[x, y] = (*col, _clamp_u8(alpha * 225.0))
    return img


def make_shoreline_foam_strip() -> Image.Image:
    """128x32 gentle scalloped white sea-foam strip for harbor quay/pier waterlines."""
    w, h = 128, 32
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    for y in range(h):
        v = y / float(h - 1)
        for x in range(w):
            u = x / float(w - 1)
            wave = 0.48 + 0.22 * math.sin(u * math.tau * 3.0) + 0.14 * math.cos(u * math.tau * 7.0)
            dist = abs(v - wave * 0.65)
            foam = math.exp(-(dist * dist) * 18.0) * (1.0 - v * 0.55)
            edge_a = (1.0 - _smoothstep(0.55, 0.98, v)) * (0.62 * foam + 0.38 * (1.0 - _smoothstep(0.0, 0.38, v)))
            px[x, y] = (232, 246, 252, _clamp_u8(max(0.0, min(1.0, edge_a)) * 210.0))
    return img


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    outputs = {
        "bronze_organ_pipe_pixel.png": make_bronze_organ_pipe(),
        "wind_rune_mandala_pixel.png": make_wind_rune_mandala(),
        "pixel_mountain_cliff.png": make_pixel_mountain_cliff(),
        "pixel_campfire_flame.png": make_pixel_campfire_flame(),
        "pixel_log_bark.png": make_pixel_log_bark(),
        "pixel_log_endgrain.png": make_pixel_log_endgrain(),
        "pixel_ancient_finial_stone.png": make_pixel_ancient_finial_stone(),
        "pixel_ground_shadow_oval.png": make_ground_shadow_oval(),
        "soft_wind_orb.png": make_soft_wind_orb(),
        "wind_ribbon_arc.png": make_wind_ribbon_arc(),
        "shoreline_foam_strip.png": make_shoreline_foam_strip(),
    }
    for fname, im in outputs.items():
        dest = OUT_DIR / fname
        im.save(dest, format="PNG")
        print(f"Wrote {dest.relative_to(ROOT)} ({im.size[0]}x{im.size[1]} {im.mode})")


if __name__ == "__main__":
    main()
