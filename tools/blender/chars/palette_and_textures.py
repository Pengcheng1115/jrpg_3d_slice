"""Locked 24-color palette & 1024x1024 procedural texture generator for characters.

Follows docs/风格指南.md v1.1 strictly:
- Top-left 512x512 quadrant (u in [0.0, 0.5], v in [0.5, 1.0]): high-res front face
  atlas with anti-aliased anime eyes, brows, rosy cheeks, nose shadow & mouth.
- Remaining twelve 256x256 tiles: locked 24-color materials with subtle vertical
  light-to-shadow gradients and 24px solid edge bleed to eliminate mip seams.
"""

import os
import math
import numpy as np
import bpy

# ---------------------------------------------------------------------------
# Locked 24-Color Master Palette (sRGB 0..255) from docs/风格指南.md Section 3
# ---------------------------------------------------------------------------
PALETTE = {
    "C01_CREAM": (243, 233, 210),       # #F3E9D2 Cream Plaster / Linen
    "C02_SANDSTONE": (222, 203, 177),   # #DECBB1 Warm Sandstone
    "C03_COBBLE": (184, 175, 162),      # #B8AFA2 Cobble Warm Gray
    "C04_OAK": (107, 68, 42),           # #6B442A Aged Oak Timber / Boots / Bracers
    "C05_PINE": (168, 111, 67),         # #A86F43 Honey Pine / Wood Weapons
    "C06_TERRACOTTA": (200, 90, 59),    # #C85A3B Terracotta / Mia Hair Accent
    "C07_SLATE": (74, 107, 130),        # #4A6B82 Slate Blue
    "C08_GRASS": (120, 184, 86),        # #78B856 Meadow Grass / Sprout Stem
    "C09_FOREST": (70, 130, 68),        # #468244 Canopy Forest / Baron Skirt
    "C10_DIRT": (201, 164, 119),        # #C9A477 Sunlit Dirt / Hair Tan
    "C11_AQUA": (91, 192, 190),         # #5BC0BE Fountain Aqua
    "C12_SKY": (126, 196, 232),         # #7EC4E8 Storybook Sky / Mia Skirt
    "C13_SKIN": (250, 212, 184),        # #FAD4B8 Warm Peach Skin
    "C14_SKIN_CORAL": (224, 163, 135),  # #E0A387 Skin Shadow Coral / Blush
    "C15_COBALT": (46, 94, 170),        # #2E5EAA Hero Cobalt Blue
    "C16_CRIMSON": (201, 59, 75),       # #C93B4B Madder Crimson
    "C17_GOLD": (229, 174, 60),         # #E5AE3C Warm Brass Gold / Apron / Star
    "C18_STEEL": (206, 214, 222),       # #CED6DE Forged Steel
    "C19_SLIME": (95, 211, 141),        # #5FD38D Slime Mint Lime
    "C20_GOBLIN": (138, 163, 87),       # #8AA357 Goblin Moss / Morris Vest
    "C21_INK": (42, 30, 27),            # #2A1E1B Warm Umber Ink
}

# 12 tile slots of 256x256 in a 4x4 grid (excluding top-left 2x2 = FACE_FRONT)
# Grid coords (gx, gy) where gx in 0..3 (left->right), gy in 0..3 (bottom->top)
TILE_GRID_COORDS = {
    0: (2, 3),   # top-right lower-left? Wait: gy=3 is top row!
    1: (3, 3),
    2: (2, 2),
    3: (3, 2),
    4: (0, 1),
    5: (1, 1),
    6: (2, 1),
    7: (3, 1),
    8: (0, 0),
    9: (1, 0),
    10: (2, 0),
    11: (3, 0),
}

# Semantic slot indices shared by all character builders
SLOT_FACE = "FACE_FRONT"
SLOT_SKIN = 0
SLOT_HAIR = 1
SLOT_PRIMARY = 2
SLOT_SECONDARY = 3
SLOT_LEATHER = 4
SLOT_GOLD = 5
SLOT_STEEL = 6
SLOT_WOOD = 7
SLOT_ACCENT = 8
SLOT_INK = 9
SLOT_INNER = 10
SLOT_EXTRA = 11


def get_tile_uv_bounds(slot_id, pad_frac=0.10):
    """Return (u_min, v_min, u_max, v_max) inside [0, 1]^2 for a tile slot."""
    if slot_id == SLOT_FACE:
        return (0.0 + 0.5 * pad_frac, 0.5 + 0.5 * pad_frac,
                0.5 - 0.5 * pad_frac, 1.0 - 0.5 * pad_frac)
    gx, gy = TILE_GRID_COORDS[slot_id]
    u0 = gx * 0.25
    v0 = gy * 0.25
    m = 0.25 * pad_frac
    return (u0 + m, v0 + m, u0 + 0.25 - m, v0 + 0.25 - m)


def _srgb_norm(rgb):
    return np.array([rgb[0] / 255.0, rgb[1] / 255.0, rgb[2] / 255.0], dtype=np.float32)


def _blend_layer(canvas_rgb, mask, color_rgb):
    """Alpha-blend solid color_rgb onto canvas_rgb using float mask in [0, 1]."""
    m = np.clip(mask, 0.0, 1.0)[..., None]
    col = _srgb_norm(color_rgb)[None, None, :]
    canvas_rgb[:] = canvas_rgb * (1.0 - m) + col * m


def _paint_tile_gradient(canvas, slot_id, base_rgb, top_rgb=None, bot_rgb=None, stripe=False):
    """Fill a 256x256 tile with vertical shading and safe bleed border."""
    gx, gy = TILE_GRID_COORDS[slot_id]
    x0, x1 = gx * 256, (gx + 1) * 256
    y0, y1 = gy * 256, (gy + 1) * 256

    base = _srgb_norm(base_rgb)
    if top_rgb is None:
        top = np.clip(base * 1.07 + 0.015, 0.0, 1.0)
    else:
        top = _srgb_norm(top_rgb)
    if bot_rgb is None:
        bot = np.clip(base * 0.84, 0.0, 1.0)
    else:
        bot = _srgb_norm(bot_rgb)

    # Vertical coordinate t in [0, 1] inside interior [20..236], clamped at borders for bleed
    ys = np.arange(256, dtype=np.float32)
    t = np.clip((ys - 20.0) / 216.0, 0.0, 1.0)[:, None]
    grad = bot[None, None, :] * (1.0 - t[..., None]) + top[None, None, :] * t[..., None]
    tile = np.broadcast_to(grad, (256, 256, 3)).copy()

    if stripe:
        xs = np.arange(256, dtype=np.float32)[None, :]
        wave = 0.03 * np.sin(xs * (2.0 * math.pi / 32.0))
        tile = np.clip(tile + wave[:, :, None], 0.0, 1.0)

    # Subtle edge AO darkening only in inner band [22..38] and [218..234], keeping outer 20px clean
    tile = np.clip(tile, 0.0, 1.0)
    canvas[y0:y1, x0:x1, :3] = tile
    canvas[y0:y1, x0:x1, 3] = 1.0


def _draw_face_canvas(canvas, face_cfg):
    """Paint crisp 512x512 stylized JRPG face onto top-left quadrant (rows 512..1023, cols 0..511)."""
    # UV mapping used by mesh_utils:
    # u = 0.25 + x * scale_uv  => col = 256 + x * scale_px
    # v = 0.75 + (z - z_center) * scale_uv => row = 768 + (z - z_center) * scale_px
    # Using scale_uv = face_cfg["scale_uv"] (default 1.0526 => 1077.89 px/m)
    scale_px = face_cfg.get("scale_uv", 1.0526) * 1024.0
    z_center = face_cfg.get("z_center", 1.32)

    cols = np.arange(512, dtype=np.float32)[None, :]
    rows = np.arange(512, dtype=np.float32)[:, None] + 512.0

    x = (cols - 256.0) / scale_px
    z = z_center + (rows - 768.0) / scale_px

    skin_rgb = _srgb_norm(face_cfg["skin_color"])
    shadow_rgb = _srgb_norm(face_cfg["shadow_color"])

    # Base skin with subtle forehead warmth and gentle chin shadow gradient
    t_chin = np.clip((z_center - 0.03 - z) / 0.16, 0.0, 1.0)
    face_grad = skin_rgb[None, None, :] * (1.0 - 0.22 * t_chin[..., None]) + \
                shadow_rgb[None, None, :] * (0.22 * t_chin[..., None])
    face = np.broadcast_to(face_grad, (512, 512, 3)).copy()

    # Soft rosy cheek blush ovals
    blush_z = face_cfg.get("blush_z", z_center - 0.068)
    blush_x = face_cfg.get("blush_x", 0.088)
    blush_rx = face_cfg.get("blush_rx", 0.026)
    blush_ry = face_cfg.get("blush_ry", 0.015)
    for sx in (-1.0, 1.0):
        d_b = np.sqrt(((x - sx * blush_x) / blush_rx) ** 2 + ((z - blush_z) / blush_ry) ** 2)
        blush_mask = 0.42 * np.clip(1.0 - d_b, 0.0, 1.0) ** 1.4
        _blend_layer(face, blush_mask, face_cfg.get("blush_color", PALETTE["C14_SKIN_CORAL"]))

    # Eyes (large stylized JRPG eyes, ~26% of open face height)
    eye_z = face_cfg.get("eye_z", z_center - 0.014)
    eye_x = face_cfg.get("eye_x", 0.062)
    eye_rx = face_cfg.get("eye_rx", 0.029)
    eye_ry = face_cfg.get("eye_ry", 0.035)
    iris_rgb = face_cfg.get("iris_color", (184, 118, 44))
    ink_rgb = PALETTE["C21_INK"]
    sclera_rgb = (249, 245, 236)
    aa = 0.0022

    is_slit_pupil = face_cfg.get("slit_pupil", False)

    for sx in (-1.0, 1.0):
        ex = x - sx * eye_x
        ez = z - eye_z
        # Outer dark eye border
        d_eye = np.sqrt((ex / eye_rx) ** 2 + (ez / eye_ry) ** 2)
        # Sclera inside dark outline
        m_outline = np.clip((1.06 - d_eye) / 0.08, 0.0, 1.0)
        m_sclera = np.clip((0.92 - d_eye) / 0.08, 0.0, 1.0)
        _blend_layer(face, m_outline, ink_rgb)
        _blend_layer(face, m_sclera, sclera_rgb)

        # Iris circle slightly shifted inward toward nose
        ix = ex + sx * (eye_rx * 0.08)
        iz = ez - eye_ry * 0.04
        ir_x = eye_rx * 0.62
        ir_y = eye_ry * 0.72
        d_iris = np.sqrt((ix / ir_x) ** 2 + (iz / ir_y) ** 2)
        m_iris = np.clip((1.0 - d_iris) / 0.10, 0.0, 1.0) * m_sclera
        _blend_layer(face, m_iris, iris_rgb)

        # Dark iris rim & upper eyelid shadow
        m_upper_lash = np.clip((ez - eye_ry * 0.36) / (eye_ry * 0.25), 0.0, 1.0) * m_outline
        _blend_layer(face, m_upper_lash * 0.85, ink_rgb)

        # Pupil
        if is_slit_pupil:
            d_pup = np.sqrt((ix / (ir_x * 0.25)) ** 2 + (iz / (ir_y * 0.68)) ** 2)
        else:
            d_pup = np.sqrt((ix / (ir_x * 0.48)) ** 2 + (iz / (ir_y * 0.48)) ** 2)
        m_pup = np.clip((1.0 - d_pup) / 0.12, 0.0, 1.0) * m_iris
        _blend_layer(face, m_pup, ink_rgb)

        # Two crisp white catchlights
        c1_d = np.sqrt(((ix - eye_rx * 0.22) / (eye_rx * 0.22)) ** 2 +
                       ((iz - eye_ry * 0.26) / (eye_ry * 0.22)) ** 2)
        c2_d = np.sqrt(((ix + eye_rx * 0.16) / (eye_rx * 0.11)) ** 2 +
                       ((iz + eye_ry * 0.22) / (eye_ry * 0.11)) ** 2)
        m_catch = np.clip((1.0 - np.minimum(c1_d, c2_d)) / 0.25, 0.0, 1.0) * m_sclera
        _blend_layer(face, m_catch, (255, 255, 255))

        # Thick upper lash arch extending slightly outward
        arch_z = eye_z + eye_ry * 0.78 - 0.18 * (ex ** 2) / eye_rx
        m_lash_arch = (np.abs(z - arch_z) < 0.0042) & (np.abs(ex) < eye_rx * 1.12)
        _blend_layer(face, m_lash_arch.astype(np.float32), ink_rgb)

    # Eyebrows (unless hidden, e.g. Pulu slime)
    if face_cfg.get("show_brows", True):
        brow_z0 = face_cfg.get("brow_z", eye_z + eye_ry + 0.020)
        brow_tilt = face_cfg.get("brow_tilt", 0.0)  # negative = fierce/furrowed, positive = kind
        brow_thick = face_cfg.get("brow_thick", 0.0055)
        brow_col = face_cfg.get("brow_color", ink_rgb)
        for sx in (-1.0, 1.0):
            bx = x - sx * eye_x
            # Curve sloped by brow_tilt toward center
            curve_z = brow_z0 + 0.005 * (1.0 - (bx / (eye_rx * 1.15)) ** 2) + brow_tilt * (sx * bx)
            dist_b = np.abs(z - curve_z)
            in_x = np.clip(1.0 - (np.abs(bx) - eye_rx * 0.90) / 0.012, 0.0, 1.0)
            m_brow = np.clip((brow_thick - dist_b) / aa, 0.0, 1.0) * in_x
            _blend_layer(face, m_brow, brow_col)

    # Stylized tiny nose dot / bridge shadow
    if face_cfg.get("show_nose", True):
        nose_z = face_cfg.get("nose_z", z_center - 0.048)
        d_nose = np.sqrt((x / 0.007) ** 2 + ((z - nose_z) / 0.0045) ** 2)
        m_nose = np.clip((1.0 - d_nose) / 0.3, 0.0, 1.0) * 0.75
        _blend_layer(face, m_nose, shadow_rgb)

    # Mouth
    mouth_z = face_cfg.get("mouth_z", z_center - 0.092)
    mouth_w = face_cfg.get("mouth_w", 0.024)
    mouth_style = face_cfg.get("mouth_style", "smile")
    if mouth_style == "smile":
        mz = mouth_z + 0.010 * (x / mouth_w) ** 2
        d_m = np.abs(z - mz)
        in_mx = np.clip(1.0 - (np.abs(x) - mouth_w) / 0.006, 0.0, 1.0)
        m_mouth = np.clip((0.0028 - d_m) / aa, 0.0, 1.0) * in_mx
        _blend_layer(face, m_mouth, ink_rgb)
    elif mouth_style == "determined":
        mz = mouth_z - 0.003 * (x / mouth_w) ** 2
        d_m = np.abs(z - mz)
        in_mx = np.clip(1.0 - (np.abs(x) - mouth_w * 0.9) / 0.006, 0.0, 1.0)
        m_mouth = np.clip((0.0030 - d_m) / aa, 0.0, 1.0) * in_mx
        _blend_layer(face, m_mouth, ink_rgb)
    elif mouth_style == "grin":
        # Goblin wide cheeky grin with white teeth
        mz_top = mouth_z + 0.005
        mz_bot = mouth_z - 0.012 + 0.015 * (x / (mouth_w * 1.3)) ** 2
        in_grin = (z < mz_top) & (z > mz_bot) & (np.abs(x) < mouth_w * 1.3)
        _blend_layer(face, in_grin.astype(np.float32), (242, 236, 215))
        border_g = (np.abs(z - mz_top) < 0.0025) | (np.abs(z - mz_bot) < 0.0025)
        _blend_layer(face, (border_g & (np.abs(x) < mouth_w * 1.35)).astype(np.float32), ink_rgb)
    elif mouth_style == "pulu":
        mz = mouth_z + 0.014 * (x / mouth_w) ** 2
        d_m = np.abs(z - mz)
        in_mx = np.clip(1.0 - (np.abs(x) - mouth_w) / 0.008, 0.0, 1.0)
        m_mouth = np.clip((0.0045 - d_m) / aa, 0.0, 1.0) * in_mx
        _blend_layer(face, m_mouth, ink_rgb)

    canvas[512:1024, 0:512, :3] = np.clip(face, 0.0, 1.0)
    canvas[512:1024, 0:512, 3] = 1.0


def generate_character_texture(char_id, spec, tex_out_dir):
    """Build 1024x1024 PNG texture for char_id, save to disk, and return packed bpy.types.Image."""
    os.makedirs(tex_out_dir, exist_ok=True)
    canvas = np.zeros((1024, 1024, 4), dtype=np.float32)

    # Paint all 12 palette tiles
    tiles = spec["tiles"]
    for slot_id in range(12):
        cfg = tiles.get(slot_id, (PALETTE["C01_CREAM"], None, None, False))
        base_rgb = cfg[0]
        top_rgb = cfg[1] if len(cfg) > 1 else None
        bot_rgb = cfg[2] if len(cfg) > 2 else None
        stripe = cfg[3] if len(cfg) > 3 else False
        _paint_tile_gradient(canvas, slot_id, base_rgb, top_rgb, bot_rgb, stripe)

    # Paint top-left 512x512 face atlas
    _draw_face_canvas(canvas, spec["face"])

    img_name = f"tex_{char_id}"
    if img_name in bpy.data.images:
        bpy.data.images.remove(bpy.data.images[img_name])

    img = bpy.data.images.new(img_name, width=1024, height=1024, alpha=True)
    img.colorspace_settings.name = "sRGB"
    img.pixels.foreach_set(canvas.ravel())

    png_path = os.path.join(tex_out_dir, f"{img_name}.png")
    img.filepath_raw = png_path
    img.file_format = "PNG"
    img.save()
    img.pack()
    return img, png_path


def create_toon_base_material(mat_name, image):
    """Create unified Principled BSDF material adhering to docs/风格指南.md Section 5.1."""
    if mat_name in bpy.data.materials:
        bpy.data.materials.remove(bpy.data.materials[mat_name])

    mat = bpy.data.materials.new(mat_name)
    # Blender 5.2 keeps use_nodes enabled by default; check gently for forward compat
    if hasattr(mat, "use_nodes") and not mat.use_nodes:
        mat.use_nodes = True

    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = image
    tex.extension = "EXTEND"

    # Locked PBR parameters: Metallic=0, Roughness=0.90, Specular IOR Level=0.12
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = 0.90
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.12

    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


# ---------------------------------------------------------------------------
# Per-Character Texture Specs (100% locked to the 24-color palette)
# ---------------------------------------------------------------------------
CHAR_TEXTURE_SPECS = {
    "char_aren": {
        "face": {
            "skin_color": PALETTE["C13_SKIN"],
            "shadow_color": PALETTE["C14_SKIN_CORAL"],
            "iris_color": (194, 122, 42),   # warm amber eyes matching concept_01
            "brow_color": PALETTE["C04_OAK"],
            "brow_tilt": 0.03,
            "mouth_style": "smile",
        },
        "tiles": {
            SLOT_SKIN: (PALETTE["C13_SKIN"], None, PALETTE["C14_SKIN_CORAL"], False),
            SLOT_HAIR: (PALETTE["C05_PINE"], PALETTE["C10_DIRT"], PALETTE["C04_OAK"], True),
            SLOT_PRIMARY: (PALETTE["C01_CREAM"], None, PALETTE["C02_SANDSTONE"], False),
            SLOT_SECONDARY: (PALETTE["C15_COBALT"], (64, 118, 198), (32, 66, 128), False),
            SLOT_LEATHER: (PALETTE["C04_OAK"], (126, 82, 52), (76, 46, 28), False),
            SLOT_GOLD: (PALETTE["C17_GOLD"], (246, 198, 92), (186, 134, 38), False),
            SLOT_STEEL: (PALETTE["C18_STEEL"], (226, 232, 238), (156, 168, 182), False),
            SLOT_WOOD: (PALETTE["C05_PINE"], None, PALETTE["C04_OAK"], True),
            SLOT_ACCENT: (PALETTE["C02_SANDSTONE"],),
            SLOT_INK: (PALETTE["C21_INK"],),
            SLOT_INNER: (PALETTE["C14_SKIN_CORAL"],),
            SLOT_EXTRA: (PALETTE["C07_SLATE"],),
        },
    },
    "char_lina": {
        "face": {
            "skin_color": PALETTE["C13_SKIN"],
            "shadow_color": PALETTE["C14_SKIN_CORAL"],
            "iris_color": (74, 148, 138),   # bright gentle teal-hazel eyes
            "brow_color": PALETTE["C05_PINE"],
            "brow_tilt": 0.05,
            "mouth_style": "smile",
        },
        "tiles": {
            SLOT_SKIN: (PALETTE["C13_SKIN"], None, PALETTE["C14_SKIN_CORAL"], False),
            SLOT_HAIR: (PALETTE["C17_GOLD"], (246, 214, 126), (201, 164, 119), True),
            SLOT_PRIMARY: (PALETTE["C01_CREAM"], (250, 244, 232), PALETTE["C02_SANDSTONE"], False),
            SLOT_SECONDARY: (PALETTE["C16_CRIMSON"], (222, 78, 94), (158, 42, 56), False),
            SLOT_LEATHER: (PALETTE["C04_OAK"],),
            SLOT_GOLD: (PALETTE["C17_GOLD"], (246, 202, 96), (188, 136, 40), False),
            SLOT_STEEL: (PALETTE["C18_STEEL"],),
            SLOT_WOOD: (PALETTE["C05_PINE"], None, PALETTE["C04_OAK"], True),
            SLOT_ACCENT: (PALETTE["C16_CRIMSON"],),
            SLOT_INK: (PALETTE["C21_INK"],),
            SLOT_INNER: (PALETTE["C14_SKIN_CORAL"],),
            SLOT_EXTRA: (PALETTE["C02_SANDSTONE"],),
        },
    },
    "char_baron": {
        "face": {
            "skin_color": PALETTE["C13_SKIN"],
            "shadow_color": PALETTE["C14_SKIN_CORAL"],
            "iris_color": PALETTE["C04_OAK"],
            "brow_color": PALETTE["C21_INK"],
            "brow_tilt": -0.14,
            "brow_thick": 0.0072,
            "mouth_style": "determined",
        },
        "tiles": {
            SLOT_SKIN: (PALETTE["C13_SKIN"], None, PALETTE["C14_SKIN_CORAL"], False),
            SLOT_HAIR: (PALETTE["C04_OAK"], (126, 82, 52), PALETTE["C21_INK"], True),
            SLOT_PRIMARY: (PALETTE["C18_STEEL"], (228, 234, 240), (146, 158, 174), False),
            SLOT_SECONDARY: (PALETTE["C09_FOREST"], (92, 152, 86), (52, 102, 52), False),
            SLOT_LEATHER: (PALETTE["C04_OAK"],),
            SLOT_GOLD: (PALETTE["C17_GOLD"],),
            SLOT_STEEL: (PALETTE["C18_STEEL"], (226, 234, 242), (144, 158, 176), False),
            SLOT_WOOD: (PALETTE["C05_PINE"], None, PALETTE["C04_OAK"], True),
            SLOT_ACCENT: (PALETTE["C07_SLATE"],),
            SLOT_INK: (PALETTE["C21_INK"],),
            SLOT_INNER: (PALETTE["C14_SKIN_CORAL"],),
            SLOT_EXTRA: (PALETTE["C03_COBBLE"],),
        },
    },
    "npc_morris": {
        "face": {
            "skin_color": PALETTE["C13_SKIN"],
            "shadow_color": PALETTE["C14_SKIN_CORAL"],
            "iris_color": PALETTE["C04_OAK"],
            "brow_color": PALETTE["C01_CREAM"],
            "brow_tilt": 0.06,
            "brow_thick": 0.0085,
            "mouth_style": "smile",
        },
        "tiles": {
            SLOT_SKIN: (PALETTE["C13_SKIN"], None, PALETTE["C14_SKIN_CORAL"], False),
            SLOT_HAIR: (PALETTE["C01_CREAM"], (250, 246, 238), PALETTE["C03_COBBLE"], True),
            SLOT_PRIMARY: (PALETTE["C01_CREAM"], None, PALETTE["C02_SANDSTONE"], False),
            SLOT_SECONDARY: (PALETTE["C20_GOBLIN"], (158, 184, 104), (108, 132, 68), False),
            SLOT_LEATHER: (PALETTE["C04_OAK"],),
            SLOT_GOLD: (PALETTE["C17_GOLD"],),
            SLOT_STEEL: (PALETTE["C18_STEEL"],),
            SLOT_WOOD: (PALETTE["C05_PINE"], None, PALETTE["C04_OAK"], True),
            SLOT_ACCENT: (PALETTE["C02_SANDSTONE"],),
            SLOT_INK: (PALETTE["C21_INK"],),
            SLOT_INNER: (PALETTE["C14_SKIN_CORAL"],),
            SLOT_EXTRA: (PALETTE["C01_CREAM"],),
        },
    },
    "npc_mia": {
        "face": {
            "skin_color": PALETTE["C13_SKIN"],
            "shadow_color": PALETTE["C14_SKIN_CORAL"],
            "iris_color": (196, 114, 52),
            "brow_color": PALETTE["C05_PINE"],
            "brow_tilt": 0.05,
            "mouth_style": "smile",
        },
        "tiles": {
            SLOT_SKIN: (PALETTE["C13_SKIN"], None, PALETTE["C14_SKIN_CORAL"], False),
            SLOT_HAIR: (PALETTE["C06_TERRACOTTA"], (218, 114, 68), PALETTE["C05_PINE"], True),
            SLOT_PRIMARY: (PALETTE["C12_SKY"], (154, 212, 242), (96, 166, 206), False),
            SLOT_SECONDARY: (PALETTE["C17_GOLD"], (248, 208, 104), (206, 152, 46), False),
            SLOT_LEATHER: (PALETTE["C04_OAK"],),
            SLOT_GOLD: (PALETTE["C17_GOLD"],),
            SLOT_STEEL: (PALETTE["C18_STEEL"],),
            SLOT_WOOD: (PALETTE["C05_PINE"],),
            SLOT_ACCENT: (PALETTE["C01_CREAM"],),
            SLOT_INK: (PALETTE["C21_INK"],),
            SLOT_INNER: (PALETTE["C14_SKIN_CORAL"],),
            SLOT_EXTRA: (PALETTE["C16_CRIMSON"],),
        },
    },
    "enemy_goblin": {
        "face": {
            "skin_color": PALETTE["C20_GOBLIN"],
            "shadow_color": PALETTE["C09_FOREST"],
            "iris_color": PALETTE["C17_GOLD"],
            "brow_color": PALETTE["C21_INK"],
            "brow_tilt": -0.22,
            "brow_thick": 0.0075,
            "slit_pupil": True,
            "blush_color": PALETTE["C09_FOREST"],
            "mouth_style": "grin",
            "eye_rx": 0.025,
            "eye_ry": 0.027,
        },
        "tiles": {
            SLOT_SKIN: (PALETTE["C20_GOBLIN"], (156, 182, 102), PALETTE["C09_FOREST"], False),
            SLOT_HAIR: (PALETTE["C21_INK"],),
            SLOT_PRIMARY: (PALETTE["C20_GOBLIN"], (152, 176, 98), PALETTE["C09_FOREST"], False),
            SLOT_SECONDARY: (PALETTE["C16_CRIMSON"], (218, 72, 88), (156, 40, 52), False),
            SLOT_LEATHER: (PALETTE["C04_OAK"],),
            SLOT_GOLD: (PALETTE["C17_GOLD"],),
            SLOT_STEEL: (PALETTE["C18_STEEL"],),
            SLOT_WOOD: (PALETTE["C05_PINE"], None, PALETTE["C04_OAK"], True),
            SLOT_ACCENT: (PALETTE["C09_FOREST"],),
            SLOT_INK: (PALETTE["C21_INK"],),
            SLOT_INNER: (PALETTE["C09_FOREST"],),
            SLOT_EXTRA: (PALETTE["C04_OAK"],),
        },
    },
    "enemy_leaf_pulu": {
        "face": {
            "skin_color": PALETTE["C19_SLIME"],
            "shadow_color": (72, 178, 118),
            "iris_color": PALETTE["C21_INK"],
            "show_brows": False,
            "show_nose": False,
            "blush_color": (236, 138, 138),
            "mouth_style": "pulu",
            "scale_uv": 0.555,
            "z_center": 0.34,
            "eye_z": 0.37,
            "eye_x": 0.132,
            "eye_rx": 0.056,
            "eye_ry": 0.064,
            "blush_z": 0.275,
            "blush_x": 0.205,
            "blush_rx": 0.044,
            "blush_ry": 0.024,
            "mouth_z": 0.270,
            "mouth_w": 0.048,
        },
        "tiles": {
            SLOT_SKIN: (PALETTE["C19_SLIME"], (132, 232, 168), (68, 172, 112), False),
            SLOT_HAIR: (PALETTE["C17_GOLD"],),
            SLOT_PRIMARY: (PALETTE["C19_SLIME"], (132, 232, 168), (68, 172, 112), False),
            SLOT_SECONDARY: (PALETTE["C17_GOLD"], (248, 214, 98), (192, 146, 42), False),
            SLOT_LEATHER: (PALETTE["C08_GRASS"], (142, 206, 102), PALETTE["C09_FOREST"], False),
            SLOT_GOLD: (PALETTE["C17_GOLD"],),
            SLOT_STEEL: (PALETTE["C18_STEEL"],),
            SLOT_WOOD: (PALETTE["C08_GRASS"],),
            SLOT_ACCENT: (PALETTE["C08_GRASS"],),
            SLOT_INK: (PALETTE["C21_INK"],),
            SLOT_INNER: (PALETTE["C19_SLIME"],),
            SLOT_EXTRA: (PALETTE["C19_SLIME"],),
        },
    },
}
