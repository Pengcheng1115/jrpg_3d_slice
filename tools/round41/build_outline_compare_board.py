#!/usr/bin/env python3
"""Generate deliverables/round41/outline_style_compare.png from real R38 hero + R40 NPC sheets."""

import pathlib
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parents[2]
FONT_PATH = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"
PLAZA_SHOT = ROOT / "deliverables" / "round40" / "showcase" / "01_r40_hero_npc_proportion_lineup.png"
OUT_PATH = ROOT / "deliverables" / "round41" / "outline_style_compare.png"

HERO_DIR = ROOT / "godot_project" / "assets" / "round38_heroes" / "sprites" / "chars"
NPC_DIR = ROOT / "godot_project" / "assets" / "round40_polish_ch1" / "sprites" / "chars"

ROSTER = [
    ("aren", "艾伦(主)", HERO_DIR / "aren_sheet.png", True),
    ("baron", "巴隆(主)", HERO_DIR / "baron_sheet.png", True),
    ("lina", "莉娜(主)", HERO_DIR / "lina_sheet.png", True),
    ("mia", "米娅(主)", HERO_DIR / "mia_sheet.png", True),
    ("morris", "莫里斯", NPC_DIR / "morris_sheet.png", False),
    ("hawk", "霍克", NPC_DIR / "hawk_sheet.png", False),
    ("guard_rain", "雷恩", NPC_DIR / "guard_rain_sheet.png", False),
    ("clara", "克拉拉", NPC_DIR / "clara_sheet.png", False),
]

OUTLINE_TINT = np.array([41.0, 31.0, 26.0], dtype=np.float32)  # vec3(0.16, 0.12, 0.10)


def load_frame0(path: pathlib.Path) -> np.ndarray:
    im = Image.open(path).convert("RGBA")
    cw, ch = im.size[0] // 8, im.size[1] // 4
    return np.array(im.crop((0, 0, cw, ch)), dtype=np.uint8)


def apply_outline_mode(cell_u8: np.ndarray, mode: int, is_hero: bool) -> np.ndarray:
    """Apply mode 0 (source R40 raw disparity), mode 1 (1.5px warm ink), or mode 2 (0.8px sel-out)."""
    arr = cell_u8.astype(np.float32)
    h, w, _ = arr.shape
    a = arr[..., 3] > 128

    if mode == 0:
        # Mode 0 preserves actual source sheet ink; R38 heroes carry heavy dark outer ink while R40 NPCs are lighter
        if is_hero:
            luma = 0.299 * arr[..., 0] + 0.587 * arr[..., 1] + 0.114 * arr[..., 2]
            ink = a & (luma < 68.0)
            arr[ink, :3] *= 0.42
            pad_a = np.pad(a, 1, constant_values=False)
            inner_e = a & ~(pad_a[:-2, 1:-1] & pad_a[2:, 1:-1] & pad_a[1:-1, :-2] & pad_a[1:-1, 2:])
            arr[inner_e, :3] = np.array([22.0, 18.0, 20.0], dtype=np.float32)
        return np.clip(arr, 0, 255).astype(np.uint8)

    pad_a = np.pad(a, 1, constant_values=False)
    n4 = pad_a[:-2, 1:-1] & pad_a[2:, 1:-1] & pad_a[1:-1, :-2] & pad_a[1:-1, 2:]
    n8 = (
        n4
        & pad_a[:-2, :-2]
        & pad_a[:-2, 2:]
        & pad_a[2:, :-2]
        & pad_a[2:, 2:]
    )
    inner_edge = a & (~n4)
    has_opaque_nb4 = pad_a[:-2, 1:-1] | pad_a[2:, 1:-1] | pad_a[1:-1, :-2] | pad_a[1:-1, 2:]
    outer_halo = (~a) & has_opaque_nb4

    if mode == 1:
        # Unified crisp 1.5px warm-ink medium outline (#291F1A across ALL heroes & NPCs)
        out = arr.copy()
        out[inner_edge, :3] = out[inner_edge, :3] * 0.10 + OUTLINE_TINT * 0.90
        out[outer_halo, :3] = OUTLINE_TINT
        out[outer_halo, 3] = 228.0  # crisp ~0.5px outer rim -> 1.5px unified weight
        return np.clip(out, 0, 255).astype(np.uint8)

    if mode == 2:
        # Unified fine 0.8px soft Sel-out (selective outlining matched to local cloth/hair/skin hue)
        out = arr.copy()
        interior = a & n4
        pad_rgb = np.pad(arr[..., :3], ((2, 2), (2, 2), (0, 0)), mode="edge")
        pad_int = np.pad(interior.astype(np.float32), 2, constant_values=0.0)
        acc_rgb = np.zeros((h, w, 3), dtype=np.float32)
        acc_w = np.zeros((h, w), dtype=np.float32) + 1e-4
        for dy in (-2, -1, 0, 1, 2):
            for dx in (-2, -1, 0, 1, 2):
                if dx == 0 and dy == 0:
                    continue
                ys, xs = slice(2 + dy, 2 + dy + h), slice(2 + dx, 2 + dx + w)
                wt = pad_int[ys, xs] / (dx * dx + dy * dy)
                acc_rgb += pad_rgb[ys, xs] * wt[..., None]
                acc_w += wt
        inward_col = acc_rgb / acc_w[..., None]
        selout_col = np.clip(OUTLINE_TINT * 0.18 + inward_col * 0.56, 0, 255)
        blended_edge = selout_col * 0.82 + inward_col * 0.18
        out[inner_edge, :3] = blended_edge[inner_edge]
        out[inner_edge, 3] = 236.0
        ring2 = a & (~inner_edge) & (~n8)
        if is_hero:
            luma2 = 0.299 * out[..., 0] + 0.587 * out[..., 1] + 0.114 * out[..., 2]
            harsh2 = ring2 & (luma2 < 58.0)
            out[harsh2, :3] = out[harsh2, :3] * 0.28 + inward_col[harsh2] * 0.55
        return np.clip(out, 0, 255).astype(np.uint8)

    return cell_u8


def build_plaza_strip(w: int, h: int) -> Image.Image:
    """Create a pure character-free sunlit Mediterranean flagstone plaza backdrop from R40 showcase."""
    shot = Image.open(PLAZA_SHOT).convert("RGB")
    # Below characters' feet (y>715), right of stone fountain rim (x>270), left of benches (x<880)
    tile = shot.crop((270, 715, 880, 910))
    scale_h = h
    scale_w = int(tile.width * (scale_h / tile.height))
    tile = tile.resize((scale_w, scale_h), Image.Resampling.BILINEAR)
    strip = Image.new("RGB", (w, h))
    x = 0
    while x < w:
        strip.paste(tile, (x, 0))
        x += tile.width
    return strip


def draw_contact_shadow(canvas: Image.Image, cx: int, cy: int, rx: int, ry: int):
    overlay = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(overlay)
    for k, a in [(1.0, 28), (0.76, 52), (0.50, 78)]:
        d.ellipse(
            [cx - int(rx * k), cy - int(ry * k), cx + int(rx * k), cy + int(ry * k)],
            fill=(26, 24, 38, a),
        )
    canvas.alpha_composite(overlay)


def paste_trimmed_sprite(canvas: Image.Image, cell_u8: np.ndarray, foot_cx: int, foot_y: int, scale: int):
    im = Image.fromarray(cell_u8, mode="RGBA")
    arr = np.array(im)
    ys, xs = np.where(arr[..., 3] > 8)
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    crop = im.crop((x0, y0, x1, y1))
    if scale != 1:
        crop = crop.resize((crop.width * scale, crop.height * scale), Image.Resampling.NEAREST)
    px = foot_cx - crop.width // 2
    py = foot_y - crop.height
    canvas.alpha_composite(crop, (px, py))


def load_font(size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(FONT_PATH), size=size)


def main():
    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    W, H = 2240, 1740
    bg = Image.new("RGBA", (W, H), (24, 29, 38, 255))
    draw = ImageDraw.Draw(bg)

    f_title = load_font(40)
    f_sub = load_font(22)
    f_card_h = load_font(28)
    f_body = load_font(20)
    f_tag = load_font(18)

    # Top Header Banner
    draw.rectangle([0, 0, W, 128], fill=(19, 32, 49, 255))
    draw.rectangle([0, 125, W, 128], fill=(216, 174, 96, 255))
    draw.text(
        (44, 24),
        "晨风镇物语 R41 · 角色像素描边风格统一对比看板（待 PengCheng 二选一拍板）",
        font=f_title,
        fill=(252, 244, 224, 255),
    )
    draw.text(
        (44, 80),
        "实装样本：主角团（艾伦 / 巴隆 / 莉娜 / 米娅）+ 镇民 NPC（莫里斯 / 霍克 / 守卫雷恩 / 克拉拉） · 背景采样自 R40 阳光石板广场",
        font=f_sub,
        fill=(196, 214, 232, 255),
    )

    # Load all source frames
    frames = [(key, cn, load_frame0(path), is_hero) for key, cn, path, is_hero in ROSTER]

    rows = [
        (
            0,
            "现状对照（R40 割裂）",
            (196, 78, 72, 255),
            [
                "• 主角团偏粗重硬黑轮廓（尤其铠甲/盾牌内边）",
                "• R40 镇民 NPC 为偏轻细轮廓（如克拉拉/莫里斯）",
                "• 亮石板广场同框时主角与 NPC 像两套资产，近景割裂感明显",
            ],
            "R40 实机队列切片对照 + 实机视距 1×",
        ),
        (
            1,
            "方案 1：统一清晰深暖描边（1.5px 暖深棕）",
            (218, 162, 74, 255),
            [
                "• 全员统一约 1.5px 暖深棕轮廓（outline_tint = #291F1A）",
                "• 实机视距：人物在石阶/花丛/阳光石板前辨识度最强、最跳脱",
                "• 代价：近景 3× 特写下保留较明显像素外框线（传统 HD-2D 硬朗味）",
            ],
            "全员 8 人 · 1.5px 暖深棕描边（实机视距 1×）",
        ),
        (
            2,
            "方案 2：统一柔和细描边（0.8px 衣色 Sel-out）",
            (84, 178, 152, 255),
            [
                "• 全员统一约 0.8px 跟随衣色/肤色深化的柔和细描边（Sel-out）",
                "• 蓝披风配深蓝边、白裙配暖米灰边，消除硬黑边割裂感",
                "• 代价：强光浅石板下浅色角色（如莉娜/克拉拉）边线略偏柔和",
            ],
            "全员 8 人 · 0.8px 衣色 Sel-out（实机视距 1×）",
        ),
    ]

    plaza_w, plaza_h = 840, 290
    zoom_w, zoom_h = 860, 445
    plaza_base = build_plaza_strip(plaza_w, plaza_h).convert("RGBA")
    zoom_bg_base = build_plaza_strip(zoom_w, zoom_h).convert("RGBA")
    # Crop real R40 lineup excerpt for Row 1 visual evidence
    r40_shot = Image.open(PLAZA_SHOT).convert("RGBA")
    r40_excerpt = r40_shot.crop((315, 425, 1115, 695)).resize((338, 128), Image.Resampling.BILINEAR)

    closeup_chars = [0, 1, 4, 7]  # aren, baron, morris, clara

    y_top = 152
    row_h = 505
    row_gap = 20

    for row_idx, (mode, title, accent, bullets, strip_caption) in enumerate(rows):
        ry = y_top + row_idx * (row_h + row_gap)
        # Card container
        draw.rounded_rectangle([32, ry, W - 32, ry + row_h], radius=14, fill=(33, 41, 54, 255), outline=(66, 82, 104, 255), width=2)
        draw.rectangle([32, ry + 14, 42, ry + row_h - 14], fill=accent)

        # Left column: title & bullets
        draw.text((64, ry + 22), title, font=f_card_h, fill=(250, 246, 236, 255))
        by = ry + 70
        for b in bullets:
            draw.text((64, by), b, font=f_body, fill=(210, 222, 236, 255))
            by += 32

        # Bottom-left area: 1x gameplay lineup strip on sunlit R40 plaza
        sx, sy = 64, ry + 186
        strip = plaza_base.copy()
        strip_draw = ImageDraw.Draw(strip)
        strip_draw.rectangle([0, 0, plaza_w, 30], fill=(16, 22, 32, 185))
        strip_draw.text((14, 4), strip_caption, font=f_tag, fill=(244, 232, 198, 255))

        for i, (key, cn, cell, is_hero) in enumerate(frames):
            proc = apply_outline_mode(cell, mode, is_hero)
            fx = 60 + i * 102
            fy = 248
            draw_contact_shadow(strip, fx, fy - 2, 24, 9)
            paste_trimmed_sprite(strip, proc, fx, fy, scale=1)
            lbl_col = (255, 224, 152, 255) if is_hero else (184, 228, 252, 255)
            strip_draw.rounded_rectangle([fx - 34, fy + 6, fx + 34, fy + 31], radius=5, fill=(14, 20, 29, 195))
            strip_draw.text((fx - 26, fy + 7), cn, font=f_tag, fill=lbl_col)

        bg.alpha_composite(strip, (sx, sy))
        draw.rectangle([sx, sy, sx + plaza_w, sy + plaza_h], outline=accent, width=2)

        # Optional real R40 reference inset on Row 1 right above or beside closeup
        zx, zy = 944, ry + 36
        zcard = zoom_bg_base.copy()
        zdraw = ImageDraw.Draw(zcard)
        zdraw.rectangle([0, 0, zoom_w, 34], fill=(16, 22, 32, 205))
        zdraw.text((16, 6), "3× 像素细节放大（左：主角 艾伦 / 巴隆  ·  右：NPC 莫里斯 / 克拉拉）", font=f_tag, fill=(244, 232, 198, 255))
        # Subtle divider between heroes and NPCs
        zdraw.line([(zoom_w // 2, 42), (zoom_w // 2, zoom_h - 14)], fill=(255, 240, 200, 140), width=2)

        x_slots = [116, 316, 544, 744]
        for idx_c, r_idx in enumerate(closeup_chars):
            key, cn, cell, is_hero = frames[r_idx]
            proc = apply_outline_mode(cell, mode, is_hero)
            cx = x_slots[idx_c]
            cy = 402
            draw_contact_shadow(zcard, cx, cy - 4, 58, 20)
            paste_trimmed_sprite(zcard, proc, cx, cy, scale=3)
            zdraw.rounded_rectangle([cx - 46, cy + 6, cx + 46, cy + 35], radius=6, fill=(14, 20, 29, 205))
            zdraw.text((cx - 34, cy + 7), cn, font=f_body, fill=(255, 238, 192, 255) if is_hero else (196, 236, 255, 255))

        bg.alpha_composite(zcard, (zx, zy))
        draw.rectangle([zx, zy, zx + zoom_w, zy + zoom_h], outline=accent, width=2)

        # Rightmost mini panel (real R40 crop on Row 1, shader uniform specs on Row 2/3)
        rx0 = 1826
        draw.rounded_rectangle([rx0, ry + 36, W - 44, ry + row_h - 24], radius=10, fill=(23, 30, 40, 255), outline=(74, 90, 114, 255), width=2)
        if row_idx == 0:
            draw.text((rx0 + 16, ry + 50), "R40 实机广场队列原图", font=f_tag, fill=(255, 208, 196, 255))
            bg.alpha_composite(r40_excerpt, (rx0 + 16, ry + 86))
            draw.text((rx0 + 16, ry + 236), "观察重点：", font=f_tag, fill=(248, 232, 184, 255))
            draw.text((rx0 + 16, ry + 266), "• 巴隆/艾伦深黑边明显", font=f_tag, fill=(214, 224, 236, 255))
            draw.text((rx0 + 16, ry + 294), "• 莫里斯/莉娜边线较轻", font=f_tag, fill=(214, 224, 236, 255))
            draw.text((rx0 + 16, ry + 322), "• R41 通过统一着色器", font=f_tag, fill=(214, 224, 236, 255))
            draw.text((rx0 + 16, ry + 350), "  实现全员零重绘切换", font=f_tag, fill=(214, 224, 236, 255))
        elif row_idx == 1:
            draw.text((rx0 + 16, ry + 50), "Shader 参数预览", font=f_tag, fill=(248, 212, 132, 255))
            for k, line in enumerate([
                "outline_unify_mode = 1",
                "outline_tint = #291F1A",
                "foot_ao_strength = 0.28",
                "",
                "推荐场景：",
                "• 偏《八方旅人》清晰度",
                "• 远中景战斗/广场跑图",
                "• 角色与复杂石板强烈分离",
            ]):
                draw.text((rx0 + 16, ry + 92 + k * 32), line, font=f_tag, fill=(224, 232, 240, 255))
        else:
            draw.text((rx0 + 16, ry + 50), "Shader 参数预览", font=f_tag, fill=(138, 228, 200, 255))
            for k, line in enumerate([
                "outline_unify_mode = 2",
                "outline_tint = #291F1A",
                "foot_ao_strength = 0.28",
                "",
                "推荐场景：",
                "• 偏绘本插画柔和融合",
                "• 近景对话与城镇漫步",
                "• 消除主角铠甲生硬黑框",
            ]):
                draw.text((rx0 + 16, ry + 92 + k * 32), line, font=f_tag, fill=(224, 232, 240, 255))

    bg.convert("RGB").save(OUT_PATH, quality=95)
    print(f"Wrote {OUT_PATH}: {W}x{H}")


if __name__ == "__main__":
    main()
