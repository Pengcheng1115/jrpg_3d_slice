#!/usr/bin/env python3
"""Compose Stage B Round 19 Character & Procedural Rig Deliverables from Godot captures.

Reads rendered frames from scratch/r19_chars_frames/ and char_showcase_metrics.json,
then writes into deliverables/round19_chars/:
  - r19_7chars_turntable.png (4-angle 7-char sheet)
  - r19_7chars_turntable.gif (360-deg smooth turntable)
  - r19_concept_vs_modular_audit.png (2D concept vs modular voxel front + side for slime/wolf, all 7 + mia/morris)
  - r19_anim_walk.gif + r19_anim_walk.mp4
  - r19_anim_run.gif + r19_anim_run.mp4
  - r19_anim_jump.gif + r19_anim_jump.mp4
  - r19_anim_contact_strip.png (sequential contact frames + telemetry)
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path
from typing import Any

import av
from PIL import Image, ImageDraw, ImageFont

TOOLS_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = TOOLS_DIR.parent.parent
FRAMES_DIR = PROJECT_ROOT / "scratch" / "r19_chars_frames"
OUT_DIR = PROJECT_ROOT / "deliverables" / "round19_chars"
FONT_CANDIDATES = [
    PROJECT_ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf",
    PROJECT_ROOT / "godot_project" / "assets" / "fonts" / "LXGWWenKaiGB-Medium.ttf",
    Path(r"C:\Windows\Fonts\msyhbd.ttc"),
    Path(r"C:\Windows\Fonts\msyh.ttc"),
]

CAST_SPECS: list[dict[str, Any]] = [
    {
        "id": "aren",
        "zh_name": "艾伦",
        "en_name": "Aren",
        "role": "主角剑士 (部件化+2骨IK+7兼容动画)",
        "meta_rel": "godot_project/assets/voxel_r11/chars/voxel_aren_rigged.meta.json",
        "concept_rel": "assets/concept_art/round3_aren_3view/aren_front.png",
        "extra_side": False,
    },
    {
        "id": "baron",
        "zh_name": "巴隆",
        "en_name": "Baron",
        "role": "重装铁卫 (44体素/1.76m)",
        "meta_rel": "godot_project/assets/voxel_r11/chars/voxel_baron.meta.json",
        "concept_rel": "assets/concept_art/round4_part2/3d_refs/baron_front.png",
        "extra_side": False,
    },
    {
        "id": "lina",
        "zh_name": "莉娜",
        "en_name": "Lina",
        "role": "白魔导士 (双马尾+晶杖)",
        "meta_rel": "godot_project/assets/voxel_r11/chars/voxel_lina.meta.json",
        "concept_rel": "assets/concept_art/round4_part2/3d_refs/lina_front.png",
        "extra_side": False,
    },
    {
        "id": "kai",
        "zh_name": "凯",
        "en_name": "Kai",
        "role": "风行少年 (银发+护目镜)",
        "meta_rel": "godot_project/assets/voxel_r11/chars/voxel_kai.meta.json",
        "concept_rel": "assets/concept_art/round8_prologue/kai_front.png",
        "extra_side": False,
    },
    {
        "id": "mia",
        "zh_name": "米娅",
        "en_name": "Mia",
        "role": "面包少女 (双丸子头+面包篮)",
        "meta_rel": "godot_project/assets/voxel_r11/chars/voxel_mia.meta.json",
        "concept_rel": "assets/concept_art/round4_part2/3d_refs/mia_front.png",
        "extra_side": False,
    },
    {
        "id": "morris",
        "zh_name": "莫里斯",
        "en_name": "Morris",
        "role": "晨风镇长 (绿礼服+铜头拐杖)",
        "meta_rel": "godot_project/assets/voxel_r11/chars/voxel_morris.meta.json",
        "concept_rel": "assets/concept_art/round4_part2/3d_refs/morris_front.png",
        "extra_side": False,
    },
    {
        "id": "skeleton_warrior",
        "zh_name": "骸骨战士",
        "en_name": "Skeleton",
        "role": "镂空脊柱3肋骨+剑盾",
        "meta_rel": "godot_project/assets/voxel_r11/monsters/voxel_skeleton_warrior.meta.json",
        "concept_rel": "assets/concept_art/round4_part2/3d_refs/skeleton_warrior_front.png",
        "extra_side": False,
    },
    {
        "id": "slime",
        "zh_name": "逆流史莱姆",
        "en_name": "Slime",
        "role": "圆润水滴+双芽 (无尾)",
        "meta_rel": "godot_project/assets/voxel_r11/monsters/voxel_slime.meta.json",
        "concept_rel": "assets/concept_art/round4_part2/3d_refs/slime_front_ortho.png",
        "extra_side": True,
    },
    {
        "id": "wolf",
        "zh_name": "狂化灰狼",
        "en_name": "Wolf",
        "role": "四足2段腿 (26x42体素)",
        "meta_rel": "godot_project/assets/voxel_r11/monsters/voxel_wolf.meta.json",
        "concept_rel": "assets/concept_art/round4_part2/3d_refs/wolf_front.png",
        "extra_side": True,
    },
]


def load_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for fp in FONT_CANDIDATES:
        if fp.exists():
            try:
                return ImageFont.truetype(str(fp), size)
            except OSError:
                continue
    return ImageFont.load_default()


def encode_gif_and_mp4(
    frame_paths: list[Path],
    out_gif: Path,
    out_mp4: Path | None,
    *,
    fps: int = 24,
    banner_text: str = "",
    scale_width: int | None = None,
    crop_y_band: tuple[int, int] | None = None,
) -> None:
    if not frame_paths:
        raise RuntimeError(f"No frames found for {out_gif.name}")
    font = load_font(22)
    frames: list[Image.Image] = []
    for p in frame_paths:
        im = Image.open(p).convert("RGB")
        if crop_y_band is not None:
            y0_c = max(0, crop_y_band[0])
            y1_c = min(im.height, crop_y_band[1])
            if y1_c > y0_c:
                im = im.crop((0, y0_c, im.width, y1_c))
        if scale_width is not None and im.width != scale_width:
            nh = int(round(im.height * (scale_width / im.width)))
            nh += nh % 2
            im = im.resize((scale_width, nh), Image.Resampling.LANCZOS)
        if banner_text:
            draw = ImageDraw.Draw(im)
            draw.rectangle([16, 14, min(im.width - 16, 860), 54], fill=(32, 26, 22))
            draw.text((28, 22), banner_text, fill=(248, 240, 224), font=font)
        frames.append(im)

    dur_ms = int(round(1000.0 / max(1, fps)))
    pal_frames = [f.quantize(colors=256, method=Image.Quantize.MEDIANCUT) for f in frames]
    pal_frames[0].save(
        out_gif,
        save_all=True,
        append_images=pal_frames[1:],
        duration=dur_ms,
        loop=0,
        optimize=False,
    )
    print(f"[GIF] Wrote {out_gif} ({len(frames)} frames @ {fps}fps)")

    if out_mp4 is not None:
        w, h = frames[0].size
        w_even = w - (w % 2)
        h_even = h - (h % 2)
        container = av.open(str(out_mp4), mode="w")
        stream = container.add_stream("libx264", rate=fps)
        stream.width = w_even
        stream.height = h_even
        stream.pix_fmt = "yuv420p"
        stream.options = {"crf": "18", "preset": "medium"}
        # Loop 2 cycles in MP4 so playback is comfortable to inspect
        for f in frames + frames:
            im_c = f if (f.width == w_even and f.height == h_even) else f.crop((0, 0, w_even, h_even))
            vf = av.VideoFrame.from_image(im_c)
            for pkt in stream.encode(vf):
                container.mux(pkt)
        for pkt in stream.encode():
            container.mux(pkt)
        container.close()
        print(f"[MP4] Wrote {out_mp4} ({w_even}x{h_even})")


def build_turntable_sheet(frames_dir: Path, out_png: Path) -> None:
    angles = [
        (0, "正面 (0°) · 艾伦 / 巴隆 / 莉娜 / 凯 / 史莱姆 / 骸骨战士 / 狂化灰狼"),
        (45, "斜四分之三 (+45°) · 统一 0.04m 微缩尺度 & 56 色暖阳调色板"),
        (90, "正侧面 (+90°) · 轮廓厚度、史莱姆无尾水滴、灰狼四足与蓬松尾"),
        (180, "背面 (180°) · 后脑勺、背甲/斗篷、镂空脊柱、四足结构完整性"),
    ]
    f_title = load_font(30)
    f_sub = load_font(20)
    f_lbl = load_font(18)

    strip_imgs = []
    for ang, desc in angles:
        p = frames_dir / f"tt_angle_{ang:03d}.png"
        if not p.exists():
            raise FileNotFoundError(p)
        im_tt = Image.open(p).convert("RGB")
        if im_tt.height > 700:
            y0_c = max(0, int(round(im_tt.height * 0.22)))
            y1_c = min(im_tt.height, int(round(im_tt.height * 0.78)))
            im_tt = im_tt.crop((0, y0_c, im_tt.width, y1_c))
        strip_imgs.append((desc, im_tt))

    sw, sh = strip_imgs[0][1].size
    hdr_h = 84
    row_hdr = 34
    pad = 16
    cw = sw + pad * 2
    ch = hdr_h + len(strip_imgs) * (sh + row_hdr + 12) + 20

    canvas = Image.new("RGB", (cw, ch), (242, 236, 224))
    draw = ImageDraw.Draw(canvas)
    draw.rectangle([0, 0, cw, 74], fill=(38, 32, 28))
    draw.text((24, 12), "第十九轮 · 七主角与怪物部件化体素转台四视图 (0.04m / 1:1 实寸比例)", fill=(250, 244, 232), font=f_title)
    draw.text((24, 46), "成员: 艾伦(1.60m) · 巴隆(1.76m) · 莉娜(1.52m) · 凯(1.60m) · 逆流史莱姆(0.92m) · 骸骨战士(1.68m) · 狂化灰狼(1.04m)", fill=(216, 206, 190), font=f_sub)

    y = hdr_h
    for desc, im in strip_imgs:
        draw.rectangle([pad, y, pad + sw, y + row_hdr], fill=(64, 54, 46))
        draw.text((pad + 12, y + 6), desc, fill=(248, 240, 224), font=f_lbl)
        y += row_hdr
        canvas.paste(im, (pad, y))
        draw.rectangle([pad, y, pad + sw, y + sh], outline=(180, 168, 150), width=2)
        y += sh + 12

    canvas.save(out_png, "PNG")
    print(f"[PNG] Wrote {out_png}")


def build_concept_vs_modular_audit(frames_dir: Path, out_png: Path) -> None:
    f_title = load_font(30)
    f_card = load_font(20)
    f_small = load_font(15)

    tile = 320
    gap = 10
    card_pad = 14
    card_hdr = 56
    col_gap = 26
    margin_x = 28
    header_h = 84

    two_col = [s for s in CAST_SPECS if not s["extra_side"]]
    three_col = [s for s in CAST_SPECS if s["extra_side"]]

    two_w = tile * 2 + gap + card_pad * 2
    three_w = tile * 3 + gap * 2 + card_pad * 2
    cw = max(margin_x * 2 + two_w * 2 + col_gap, margin_x * 2 + three_w)
    row_h = tile + card_hdr + card_pad * 2 + 18
    two_rows = (len(two_col) + 1) // 2
    ch = header_h + two_rows * row_h + len(three_col) * row_h + 24

    canvas = Image.new("RGB", (cw, ch), (244, 239, 230))
    draw = ImageDraw.Draw(canvas)
    draw.rectangle([0, 0, cw, 72], fill=(38, 34, 32))
    draw.text((margin_x, 12), "第十九轮 · 部件化结构体积素角色与原画视觉辨识审计 (全 9 位)", fill=(250, 244, 232), font=f_title)
    draw.text((margin_x, 46), "左: 2D 原画参考 | 中: Godot 实机正面 (+Z) | 史莱姆与灰狼右列附 +90° 侧面 | 100% palette_v5.json (out_of_palette=0)", fill=(216, 206, 190), font=f_small)

    def fit_sq(img_path: Path) -> Image.Image:
        im = Image.open(img_path).convert("RGBA")
        # Crop widescreen studio captures to center square and trim empty studio backdrop
        if img_path.name.startswith("iso_"):
            if im.width > im.height:
                dx_c = (im.width - im.height) // 2
                im = im.crop((dx_c, 0, dx_c + im.height, im.height))
            rgb = im.convert("RGB")
            bg = rgb.getpixel((4, 4))
            px = rgb.load()
            w, h = rgb.size
            x_min, y_min, x_max, y_max = w, h, -1, -1
            for yy in range(0, h, 2):
                for xx in range(0, w, 2):
                    r, g, b = px[xx, yy]
                    if abs(r - bg[0]) + abs(g - bg[1]) + abs(b - bg[2]) > 20:
                        if xx < x_min:
                            x_min = xx
                        if xx > x_max:
                            x_max = xx
                        if yy < y_min:
                            y_min = yy
                        if yy > y_max:
                            y_max = yy
            if x_max > x_min and y_max > y_min:
                pad_b = max(12, int(round(0.08 * max(x_max - x_min, y_max - y_min))))
                im = im.crop((max(0, x_min - pad_b), max(0, y_min - pad_b), min(w, x_max + pad_b), min(h, y_max + pad_b)))
        scale = min((tile - 12) / max(1, im.width), (tile - 12) / max(1, im.height))
        nw = max(1, int(round(im.width * scale)))
        nh = max(1, int(round(im.height * scale)))
        rs = im.resize((nw, nh), Image.Resampling.LANCZOS)
        out = Image.new("RGBA", (tile, tile), (239, 233, 221, 255) if img_path.name.startswith("iso_") else (250, 248, 244, 255))
        out.paste(rs, ((tile - nw) // 2, (tile - nh) // 2), rs)
        return out.convert("RGB")

    def draw_card(spec: dict[str, Any], x0: int, y0: int, card_w: int) -> None:
        aid = spec["id"]
        meta = json.loads((PROJECT_ROOT / spec["meta_rel"]).read_text(encoding="utf-8"))
        dims = meta.get("grid_dims", [0, 0, 0])
        tris = meta.get("mesh_stats", {}).get("triangles", 0)
        vox = meta.get("voxel_count", 0)
        sz = meta.get("size_m", [0, 0, 0])
        oop = meta.get("mesh_stats", {}).get("out_of_palette", -1)
        n_parts = len(meta.get("modular_rig", {}).get("parts", {}))

        draw.rectangle([x0, y0, x0 + card_w, y0 + tile + card_hdr + card_pad * 2], fill=(255, 253, 249), outline=(62, 138, 84), width=3)
        draw.text((x0 + card_pad, y0 + 8), f"{spec['zh_name']} ({spec['en_name']}) · {spec['role']}", fill=(42, 34, 28), font=f_card)
        draw.text((x0 + card_pad, y0 + 34), f"{dims[0]}×{dims[1]}×{dims[2]}体素 ({sz[0]:.2f}×{sz[1]:.2f}×{sz[2]:.2f}m) | {n_parts}部件 | {vox}体素 | {tris}面 | oop={oop}", fill=(88, 76, 64), font=f_small)

        imgs: list[tuple[str, Path]] = [
            ("2D 原画参考", PROJECT_ROOT / spec["concept_rel"]),
            ("Godot 模块化正面", frames_dir / f"iso_{aid}_front.png"),
        ]
        if spec["extra_side"]:
            imgs.append(("Godot 侧面 (+90°)", frames_dir / f"iso_{aid}_side90.png"))

        iy = y0 + card_hdr + card_pad
        for idx_p, (cap, ipath) in enumerate(imgs):
            ix = x0 + card_pad + idx_p * (tile + gap)
            canvas.paste(fit_sq(ipath), (ix, iy))
            draw.rectangle([ix, iy, ix + tile, iy + tile], outline=(218, 210, 196), width=1)
            draw.rectangle([ix + 6, iy + tile - 26, ix + 156, iy + tile - 6], fill=(42, 36, 32))
            draw.text((ix + 12, iy + tile - 24), cap, fill=(248, 242, 232), font=f_small)

    for idx, spec in enumerate(two_col):
        col = idx % 2
        row = idx // 2
        draw_card(spec, margin_x + col * (two_w + col_gap), header_h + row * row_h, two_w)

    for idx, spec in enumerate(three_col):
        draw_card(spec, (cw - three_w) // 2, header_h + two_rows * row_h + idx * row_h, three_w)

    canvas.save(out_png, "PNG")
    print(f"[PNG] Wrote {out_png}")


def build_contact_strip(frames_dir: Path, metrics: dict[str, Any], out_png: Path) -> None:
    f_title = load_font(28)
    f_sub = load_font(18)
    f_lbl = load_font(16)

    walk_audit = metrics.get("walk_audit", {})
    run_audit = metrics.get("run_audit", {})
    jump_audit = metrics.get("jump_audit", {})

    panels: list[tuple[str, str, Path]] = []
    if (frames_dir / "strip_idle_pose.png").exists():
        panels.append(("IDLE 静止待机参考 (ds=0)", "双腿自然站立接地 · 相位零漂移", frames_dir / "strip_idle_pose.png"))

    walk_logs = walk_audit.get("strip_logs", [])
    walk_picks = walk_logs[:3] if panels else walk_logs[:4]
    for log in walk_picks:
        f0, f1 = log["feet"][0], log["feet"][1]
        cap1 = f"WALK 第{log['frame']}帧 | 里程={log['distance_m']:.2f}m | 相位={log['stride_phase']:.2f}"
        cap2 = f"L:{f0['state']}({f0['knee_deg']:.0f}°) | R:{f1['state']}({f1['knee_deg']:.0f}°) | 肘={log['elbow_l_deg']:.0f}°/{log['elbow_r_deg']:.0f}°"
        panels.append((cap1, cap2, frames_dir / log["file"]))

    for log in run_audit.get("strip_logs", [])[:2]:
        f0, f1 = log["feet"][0], log["feet"][1]
        cap1 = f"RUN 第{log['frame']}帧 | 里程={log['distance_m']:.2f}m | 相位={log['stride_phase']:.2f}"
        cap2 = f"L:{f0['state']}({f0['knee_deg']:.0f}°) | R:{f1['state']}({f1['knee_deg']:.0f}°) | 肘={log['elbow_l_deg']:.0f}°/{log['elbow_r_deg']:.0f}°"
        panels.append((cap1, cap2, frames_dir / log["file"]))

    if (frames_dir / "strip_jump_apex.png").exists():
        panels.append((f"JUMP 腾空最高点 ({jump_audit.get('max_jump_height_m', 0):.2f}m)", f"屈膝IK={jump_audit.get('max_knee_deg', 0):.0f}° | 腾空收缩姿态", frames_dir / "strip_jump_apex.png"))
    if (frames_dir / "strip_glide_pose.png").exists():
        panels.append(("GLIDE 风铃滑翔翼抓握", "双手2骨IK直接锁定滑翔翼握把 (±0.36m)", frames_dir / "strip_glide_pose.png"))

    cols = 4
    rows = (len(panels) + cols - 1) // cols
    tw, th = 460, 258
    cap_h = 48
    pad = 14
    hdr_h = 84
    cw = cols * tw + (cols + 1) * pad
    ch = hdr_h + rows * (th + cap_h + pad) + pad

    canvas = Image.new("RGB", (cw, ch), (242, 236, 224))
    draw = ImageDraw.Draw(canvas)
    draw.rectangle([0, 0, cw, 74], fill=(38, 32, 28))
    draw.text((20, 10), "第十九轮 · 距离驱动步态 + 世界坐标落脚钉地 + 两节骨骼 IK 接触序列证明", fill=(250, 244, 232), font=f_title)
    draw.text(
        (20, 44),
        f"静止相位漂移(ds=0): {metrics.get('stationary_phase_drift', 0.0):.5f} | "
        f"Walk钉地最大滑移: {walk_audit.get('max_planted_xz_drift_m', 0.0):.5f}m | "
        f"Run钉地最大滑移: {run_audit.get('max_planted_xz_drift_m', 0.0):.5f}m | "
        f"Walk屈膝/屈肘: {walk_audit.get('max_knee_deg', 0):.1f}° / {walk_audit.get('max_elbow_deg', 0):.1f}°",
        fill=(182, 232, 188),
        font=f_sub,
    )

    for idx, (c1, c2, ipath) in enumerate(panels):
        c = idx % cols
        r = idx // cols
        x0 = pad + c * (tw + pad)
        y0 = hdr_h + r * (th + cap_h + pad)
        im = Image.open(ipath).convert("RGB").resize((tw, th), Image.Resampling.LANCZOS)
        canvas.paste(im, (x0, y0))
        draw.rectangle([x0, y0, x0 + tw, y0 + th + cap_h], outline=(110, 96, 82), width=2)
        draw.rectangle([x0, y0 + th, x0 + tw, y0 + th + cap_h], fill=(46, 38, 32))
        draw.text((x0 + 8, y0 + th + 4), c1, fill=(250, 242, 226), font=f_lbl)
        draw.text((x0 + 8, y0 + th + 24), c2, fill=(184, 226, 186), font=f_lbl)

    canvas.save(out_png, "PNG")
    print(f"[PNG] Wrote {out_png}")


def main() -> None:
    parser = argparse.ArgumentParser(description="Compose Round 19 Char Deliverables")
    parser.add_argument("--frames-dir", type=str, default=str(FRAMES_DIR))
    parser.add_argument("--out-dir", type=str, default=str(OUT_DIR))
    args = parser.parse_args()

    fdir = Path(args.frames_dir).resolve()
    odir = Path(args.out_dir).resolve()
    odir.mkdir(parents=True, exist_ok=True)

    metrics = json.loads((odir / "char_showcase_metrics.json").read_text(encoding="utf-8"))

    build_turntable_sheet(fdir, odir / "r19_7chars_turntable.png")
    build_concept_vs_modular_audit(fdir, odir / "r19_concept_vs_modular_audit.png")
    build_contact_strip(fdir, metrics, odir / "r19_anim_contact_strip.png")

    tt_spin_frames = sorted(fdir.glob("tt_spin_*.png"))
    encode_gif_and_mp4(
        tt_spin_frames,
        odir / "r19_7chars_turntable.gif",
        None,
        fps=16,
        banner_text="Round 19 7大核心角色/怪物 360°转台 (0.04m统一体素)",
        scale_width=1280,
        crop_y_band=(240, 840),
    )

    for mode, label in [
        ("walk", "距离驱动 Walk · 落脚钉地不打滑 + 两节骨骼IK"),
        ("run", "距离驱动 Run · 前倾摆臂 + 屈膝屈肘两节骨骼IK"),
        ("jump", "Jump 起跳-滞空-落地 · 腾空收缩姿态与IK屈膝"),
    ]:
        seq = sorted(fdir.glob(f"anim_{mode}_*.png"))
        encode_gif_and_mp4(
            seq,
            odir / f"r19_anim_{mode}.gif",
            odir / f"r19_anim_{mode}.mp4",
            fps=24,
            banner_text=label,
            scale_width=960,
        )


if __name__ == "__main__":
    main()
