"""KayKit texture repainter and high-resolution JRPG face atlas painter.

Each KayKit Adventurers texture is a 1024x1024 RGBA image divided into an 8x4 grid
of 128x256 swatch cells:
- Cell (cx, cy): cx in 0..7 (left->right), cy in 0..3 (top->bottom in PNG space).
- Row cy=3 (bottom 256px in PNG, GLTF UV v in [0.0, 0.25]) is unused by all
  character bodies/heads/weapons we keep, so we repurpose the left 512x256 block
  (cells (0,3)..(3,3), GLTF UV u in [0.0, 0.5], v in [0.0, 0.25]) as a dedicated
  high-res painted front-face atlas with generous skin-toned bleed margins.
"""

import math
import os
import numpy as np
import bpy


# Locked 24-Color Master Palette (sRGB 0..255) from docs/风格指南.md
PALETTE = {
    "CREAM": (243, 233, 210),        # #F3E9D2
    "WARM_WHITE": (246, 240, 230),   # #F6F0E6
    "SANDSTONE": (222, 203, 177),    # #DECBB1
    "COBBLE": (184, 175, 162),       # #B8AFA2
    "OAK": (107, 68, 42),            # #6B442A
    "DARK_OAK": (74, 46, 28),        # #4A2E1C
    "PINE": (168, 111, 67),          # #A86F43
    "AMBER_HAIR": (176, 108, 56),    # #B06C38
    "BLONDE_HAIR": (236, 198, 108),  # #ECC66C
    "ORANGE_HAIR": (204, 96, 56),    # #CC6038
    "WHITE_HAIR": (240, 236, 228),   # #F0ECE4
    "CHESTNUT": (94, 58, 36),        # #5E3A24
    "TERRACOTTA": (200, 90, 59),     # #C85A3B
    "SLATE": (74, 107, 130),         # #4A6B82
    "GRASS": (120, 184, 86),         # #78B856
    "FOREST": (70, 130, 68),         # #468244
    "OLIVE": (126, 152, 76),         # #7E984C
    "DIRT": (201, 164, 119),         # #C9A477
    "AQUA": (91, 192, 190),          # #5BC0BE
    "SKY": (126, 196, 232),          # #7EC4E8
    "SKIN": (250, 212, 184),         # #FAD4B8
    "SKIN_SHADOW": (224, 163, 135),  # #E0A387
    "COBALT": (46, 94, 170),         # #2E5EAA
    "DEEP_NAVY": (42, 62, 104),      # #2A3E68
    "CRIMSON": (201, 59, 75),        # #C93B4B
    "GOLD": (229, 174, 60),          # #E5AE3C
    "APRICOT": (240, 188, 72),       # #F0BC48
    "STEEL": (206, 214, 222),        # #CED6DE
    "WARM_SILVER": (232, 234, 236),  # #E8EAEC
    "BRONZE": (182, 126, 62),        # #B67E3E
    "BRONZE_DARK": (122, 82, 38),    # #7A5226
    "SLIME": (95, 211, 141),         # #5FD38D
    "INK": (42, 30, 27),             # #2A1E1B
}


def _srgb_norm(rgb):
    return np.array([rgb[0] / 255.0, rgb[1] / 255.0, rgb[2] / 255.0], dtype=np.float32)


def load_blender_image_rgba_topdown(png_path):
    """Load a PNG via bpy.data.images into a top-down (H, W, 4) float32 sRGB array."""
    img = bpy.data.images.load(png_path, check_existing=True)
    w, h = img.size[0], img.size[1]
    arr = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    # Blender stores rows bottom-to-top; flip vertically so row 0 is image top (UV v=1)
    topdown = np.flipud(arr).copy()
    bpy.data.images.remove(img)
    return topdown


def repaint_cell(canvas_topdown, cx, cy, base_rgb, top_rgb=None, bot_rgb=None, edge_strip=True):
    """Paint one 128x256 swatch cell (cx in 0..7, cy in 0..3 top-down) matching KayKit style."""
    x0, x1 = cx * 128, (cx + 1) * 128
    y0, y1 = cy * 256, (cy + 1) * 256

    base = _srgb_norm(base_rgb)
    top = np.clip(base * 1.12 + 0.02, 0.0, 1.0) if top_rgb is None else _srgb_norm(top_rgb)
    bot = np.clip(base * 0.78, 0.0, 1.0) if bot_rgb is None else _srgb_norm(bot_rgb)

    ys = np.arange(256, dtype=np.float32)[:, None]
    t = 1.0 - (ys / 255.0)  # 1 at top (y=0), 0 at bottom (y=255)
    grad = bot[None, None, :] * (1.0 - t[..., None]) + top[None, None, :] * t[..., None]
    cell = np.broadcast_to(grad, (256, 128, 3)).copy()

    if edge_strip:
        # Subtle KayKit-style vertical highlight strip near right margin of swatch cell
        hi = np.clip(cell[:, 106:118, :] * 1.14 + 0.03, 0.0, 1.0)
        cell[16:240, 106:118, :] = hi[16:240, :, :]

    canvas_topdown[y0:y1, x0:x1, :3] = np.clip(cell, 0.0, 1.0)
    canvas_topdown[y0:y1, x0:x1, 3] = 1.0


def _blend_layer(canvas_rgb, mask, color_rgb):
    m = np.clip(mask, 0.0, 1.0)[..., None]
    col = _srgb_norm(color_rgb)[None, None, :]
    canvas_rgb[:] = canvas_rgb * (1.0 - m) + col * m


def paint_face_atlas_row3(canvas_topdown, face_cfg):
    """Paint a crisp 512x256 front face atlas into row 3 left half (PNG rows 768..1024, cols 0..512).

    UV projection mapping used on Head front faces (Blender coords, -Y is front):
      u = 0.25 + (x / FACE_W) * 0.44   => x in [-0.43, +0.43] maps to u in [0.03, 0.47]
      v = 0.125 + ((z - Z_CENTER) / FACE_H) * 0.21  => z in [Z_CENTER - 0.36, Z_CENTER + 0.36]
    Remember: in topdown PNG coords, v=0.25 is row 768, v=0.0 is row 1024.
    """
    face_w = face_cfg.get("face_w", 0.86)
    face_h = face_cfg.get("face_h", 0.72)
    z_center = face_cfg.get("z_center", 1.56)

    cols = np.arange(512, dtype=np.float32)[None, :]
    # row_png goes 768..1023 => v goes 0.25 -> 0.0
    rows_png = np.arange(768, 1024, dtype=np.float32)[:, None]
    u = cols / 1024.0
    v = 1.0 - (rows_png / 1024.0)

    x = ((u - 0.25) / 0.44) * face_w
    z = z_center + ((v - 0.125) / 0.21) * face_h

    skin_rgb = _srgb_norm(face_cfg.get("skin_color", PALETTE["SKIN"]))
    shadow_rgb = _srgb_norm(face_cfg.get("shadow_color", PALETTE["SKIN_SHADOW"]))

    # Smooth skin base matching cell (0, 0) closely at edges for zero seam
    t_chin = np.clip((z_center - 0.08 - z) / 0.28, 0.0, 1.0) * np.clip(1.0 - np.abs(x) / 0.42, 0.0, 1.0)
    face = np.broadcast_to(skin_rgb[None, None, :], (256, 512, 3)).copy()
    face = face * (1.0 - 0.14 * t_chin[..., None]) + shadow_rgb[None, None, :] * (0.14 * t_chin[..., None])

    # Rosy cheeks
    blush_z = face_cfg.get("blush_z", z_center - 0.11)
    blush_x = face_cfg.get("blush_x", 0.245)
    blush_rx = face_cfg.get("blush_rx", 0.072)
    blush_ry = face_cfg.get("blush_ry", 0.040)
    blush_strength = face_cfg.get("blush_strength", 0.44)
    for sx in (-1.0, 1.0):
        d_b = np.sqrt(((x - sx * blush_x) / blush_rx) ** 2 + ((z - blush_z) / blush_ry) ** 2)
        m_b = blush_strength * (np.clip(1.0 - d_b, 0.0, 1.0) ** 1.5)
        _blend_layer(face, m_b, face_cfg.get("blush_color", PALETTE["SKIN_SHADOW"]))

    # Eyes (large expressive anime/JRPG eyes flanking the 3D nose)
    eye_z = face_cfg.get("eye_z", z_center + 0.045)
    eye_x = face_cfg.get("eye_x", 0.190)
    eye_rx = face_cfg.get("eye_rx", 0.068)
    eye_ry = face_cfg.get("eye_ry", 0.082)
    iris_rgb = face_cfg.get("iris_color", (184, 118, 44))
    ink_rgb = PALETTE["INK"]
    sclera_rgb = (250, 247, 240)
    aa = 0.0055

    eye_style = face_cfg.get("eye_style", "open")
    if eye_style == "gentle_crescent":
        # Warm smiling elder eyes with friendly twinkle + soft lower arc
        for sx in (-1.0, 1.0):
            ex = x - sx * eye_x
            ez = z - eye_z
            # Warm gentle crescent arch + soft pupil dot underneath
            d_sclera = np.sqrt((ex / (eye_rx * 0.85)) ** 2 + (ez / (eye_ry * 0.62)) ** 2)
            m_sc = np.clip((0.95 - d_sclera) / 0.12, 0.0, 1.0)
            _blend_layer(face, m_sc, sclera_rgb)
            # Thick happy upper crescent lash
            arch_z = eye_z + eye_ry * 0.18 - 0.35 * (ex ** 2) / eye_rx
            m_arc = np.clip((0.014 - np.abs(z - arch_z)) / aa, 0.0, 1.0) * np.clip(1.0 - (np.abs(ex) - eye_rx * 0.72) / 0.02, 0.0, 1.0)
            _blend_layer(face, m_arc, ink_rgb)
            # Warm iris peeking below happy lid
            d_ir = np.sqrt((ex / (eye_rx * 0.48)) ** 2 + ((ez + eye_ry * 0.08) / (eye_ry * 0.42)) ** 2)
            m_ir = np.clip((1.0 - d_ir) / 0.15, 0.0, 1.0) * m_sc
            _blend_layer(face, m_ir, iris_rgb)
            d_pu = np.sqrt((ex / (eye_rx * 0.24)) ** 2 + ((ez + eye_ry * 0.08) / (eye_ry * 0.24)) ** 2)
            _blend_layer(face, np.clip((1.0 - d_pu) / 0.15, 0.0, 1.0) * m_ir, ink_rgb)
            c1 = np.sqrt(((ex - eye_rx * 0.16) / (eye_rx * 0.16)) ** 2 + ((ez - eye_ry * 0.02) / (eye_ry * 0.16)) ** 2)
            _blend_layer(face, np.clip((1.0 - c1) / 0.25, 0.0, 1.0) * m_sc, (255, 255, 255))
    else:
        for sx in (-1.0, 1.0):
            ex = x - sx * eye_x
            ez = z - eye_z
            d_eye = np.sqrt((ex / eye_rx) ** 2 + (ez / eye_ry) ** 2)
            m_outline = np.clip((1.07 - d_eye) / 0.09, 0.0, 1.0)
            m_sclera = np.clip((0.92 - d_eye) / 0.09, 0.0, 1.0)
            _blend_layer(face, m_outline, ink_rgb)
            _blend_layer(face, m_sclera, sclera_rgb)

            # Iris centered slightly inward toward nose
            ix = ex + sx * (eye_rx * 0.07)
            iz = ez - eye_ry * 0.04
            ir_x = eye_rx * 0.65
            ir_y = eye_ry * 0.74
            d_iris = np.sqrt((ix / ir_x) ** 2 + (iz / ir_y) ** 2)
            m_iris = np.clip((1.0 - d_iris) / 0.10, 0.0, 1.0) * m_sclera
            _blend_layer(face, m_iris, iris_rgb)

            # Darker upper iris band for depth
            m_top_iris = np.clip((iz - ir_y * 0.18) / (ir_y * 0.35), 0.0, 1.0) * m_iris
            dark_iris = tuple(max(15, int(c * 0.55)) for c in iris_rgb)
            _blend_layer(face, m_top_iris * 0.75, dark_iris)

            # Pupil
            d_pup = np.sqrt((ix / (ir_x * 0.48)) ** 2 + (iz / (ir_y * 0.48)) ** 2)
            m_pup = np.clip((1.0 - d_pup) / 0.12, 0.0, 1.0) * m_iris
            _blend_layer(face, m_pup, ink_rgb)

            # Twin crisp white catchlights
            c1_d = np.sqrt(((ix - eye_rx * 0.22) / (eye_rx * 0.22)) ** 2 +
                           ((iz - eye_ry * 0.26) / (eye_ry * 0.22)) ** 2)
            c2_d = np.sqrt(((ix + eye_rx * 0.16) / (eye_rx * 0.12)) ** 2 +
                           ((iz + eye_ry * 0.22) / (eye_ry * 0.12)) ** 2)
            m_catch = np.clip((1.0 - np.minimum(c1_d, c2_d)) / 0.25, 0.0, 1.0) * m_sclera
            _blend_layer(face, m_catch, (255, 255, 255))

            # Crisp upper lash line
            arch_z = eye_z + eye_ry * 0.74 - 0.16 * (ex ** 2) / eye_rx
            m_lash = np.clip((0.011 - np.abs(z - arch_z)) / aa, 0.0, 1.0) * np.clip(1.0 - (np.abs(ex) - eye_rx * 0.95) / 0.025, 0.0, 1.0)
            _blend_layer(face, m_lash, ink_rgb)

    # Eyebrows (unless handled by 3D sculpted brows like Morris)
    if face_cfg.get("show_brows", True):
        brow_z0 = face_cfg.get("brow_z", eye_z + eye_ry + 0.048)
        brow_tilt = face_cfg.get("brow_tilt", 0.0)
        brow_thick = face_cfg.get("brow_thick", 0.014)
        brow_col = face_cfg.get("brow_color", ink_rgb)
        for sx in (-1.0, 1.0):
            bx = x - sx * eye_x
            curve_z = brow_z0 + 0.012 * (1.0 - (bx / (eye_rx * 1.15)) ** 2) + brow_tilt * (sx * bx)
            dist_b = np.abs(z - curve_z)
            in_x = np.clip(1.0 - (np.abs(bx) - eye_rx * 0.92) / 0.025, 0.0, 1.0)
            m_brow = np.clip((brow_thick - dist_b) / aa, 0.0, 1.0) * in_x
            _blend_layer(face, m_brow, brow_col)

    # Subtle laugh/wisdom lines for elder Morris
    if face_cfg.get("elder_lines", False):
        for sx in (-1.0, 1.0):
            lx = x - sx * (eye_x + eye_rx * 0.92)
            lz = z - (eye_z - 0.02)
            d_l = np.abs(lz - (-0.015 * sx * lx / 0.04))
            m_l = np.clip((0.004 - d_l) / aa, 0.0, 1.0) * np.clip(1.0 - np.abs(lx) / 0.035, 0.0, 1.0)
            _blend_layer(face, m_l * 0.55, shadow_rgb)

    # Mouth (positioned cleanly below the 3D nose at z ~ 1.395)
    if face_cfg.get("show_mouth", True):
        mouth_z = face_cfg.get("mouth_z", z_center - 0.165)
        mouth_w = face_cfg.get("mouth_w", 0.078)
        mouth_style = face_cfg.get("mouth_style", "smile")
        if mouth_style == "smile":
            mz = mouth_z + 0.028 * (x / mouth_w) ** 2
            d_m = np.abs(z - mz)
            in_mx = np.clip(1.0 - (np.abs(x) - mouth_w) / 0.018, 0.0, 1.0)
            m_mouth = np.clip((0.013 - d_m) / aa, 0.0, 1.0) * in_mx
            _blend_layer(face, m_mouth, ink_rgb)
            # Soft warm lip tint right under smile for extra readability
            d_lip = np.sqrt((x / (mouth_w * 0.65)) ** 2 + ((z - (mouth_z - 0.015)) / 0.014) ** 2)
            _blend_layer(face, 0.35 * np.clip(1.0 - d_lip, 0.0, 1.0), (222, 128, 120))
        elif mouth_style == "open_smile":
            # Energetic cheerful open smile (Mia)
            mz_top = mouth_z + 0.012 - 0.008 * (x / mouth_w) ** 2
            mz_bot = mouth_z - 0.036 + 0.048 * (x / mouth_w) ** 2
            in_m = (z <= mz_top) & (z >= mz_bot) & (np.abs(x) <= mouth_w)
            _blend_layer(face, in_m.astype(np.float32), (186, 72, 78))
            in_t = (z <= mouth_z - 0.008) & (z >= mz_bot) & (np.abs(x) <= mouth_w * 0.62)
            _blend_layer(face, in_t.astype(np.float32), (232, 126, 124))
            b_m = ((np.abs(z - mz_top) < 0.009) | (np.abs(z - mz_bot) < 0.009)) & (np.abs(x) <= mouth_w * 1.06)
            _blend_layer(face, b_m.astype(np.float32), ink_rgb)
        elif mouth_style == "determined":
            mz = mouth_z + 0.012 * (x / mouth_w) ** 2 - 0.008 * (x / mouth_w)
            d_m = np.abs(z - mz)
            in_mx = np.clip(1.0 - (np.abs(x) - mouth_w * 0.92) / 0.018, 0.0, 1.0)
            m_mouth = np.clip((0.013 - d_m) / aa, 0.0, 1.0) * in_mx
            _blend_layer(face, m_mouth, ink_rgb)

    canvas_topdown[768:1024, 0:512, :3] = np.clip(face, 0.0, 1.0)
    canvas_topdown[768:1024, 0:512, 3] = 1.0


def build_and_bind_character_texture(char_id, base_tex_path, cell_overrides, face_cfg, out_tex_dir):
    """Repaint base KayKit 1024x1024 texture, draw custom face atlas, save PNG, and pack into Blender."""
    os.makedirs(out_tex_dir, exist_ok=True)
    canvas = load_blender_image_rgba_topdown(base_tex_path)

    for (cx, cy), params in cell_overrides.items():
        if isinstance(params, tuple) and len(params) == 3 and isinstance(params[0], int):
            repaint_cell(canvas, cx, cy, params)
        else:
            repaint_cell(canvas, cx, cy, *params)

    if face_cfg is not None:
        paint_face_atlas_row3(canvas, face_cfg)

    img_name = f"tex_{char_id}"
    if img_name in bpy.data.images:
        bpy.data.images.remove(bpy.data.images[img_name])

    img = bpy.data.images.new(img_name, width=1024, height=1024, alpha=True)
    img.colorspace_settings.name = "sRGB"
    # Flip back to Blender bottom-up pixel order
    blender_pixels = np.flipud(canvas).astype(np.float32).ravel()
    img.pixels.foreach_set(blender_pixels)

    png_path = os.path.join(out_tex_dir, f"{img_name}.png")
    img.filepath_raw = png_path
    img.file_format = "PNG"
    img.save()
    img.pack()
    return img, png_path


def create_kaykit_toon_material(mat_name, image):
    """Create unified Principled BSDF material adhering to Style Guide (Metallic=0, Rough=0.90)."""
    if mat_name in bpy.data.materials:
        bpy.data.materials.remove(bpy.data.materials[mat_name])

    mat = bpy.data.materials.new(mat_name)
    if hasattr(mat, "use_nodes") and not mat.use_nodes:
        mat.use_nodes = True

    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = image
    tex.extension = "EXTEND"

    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = 0.90
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.12

    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat
