#!/usr/bin/env python3
"""Encode Round 20 Stage 2 10-second plaza walk PNG frames into MP4 (1920x1080 H.264+AAC), GIF, and keyframe strip.

Zero brightness/luminance quality judgments. Uses project town BGM + fountain/wind ambient audio.
"""

from __future__ import annotations

import argparse
import pathlib
from fractions import Fraction

import av
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parents[2]
FRAMES_DIR = ROOT / "scratch" / "r20_s2_walk_frames"
OUT_DIR = ROOT / "deliverables" / "round20_stage2"
VIDEO_DIR = OUT_DIR / "2e_walk_video"
FONT_REG = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf"

BGM_TOWN = ROOT / "godot_project" / "assets" / "audio" / "bgm_round6" / "bgm_town.wav"
AMB_BIRDS = ROOT / "godot_project" / "assets" / "audio" / "ambient_round6" / "amb_town_birds.wav"
AMB_WIND = ROOT / "godot_project" / "assets" / "audio" / "ambient_round6" / "amb_town_wind.wav"
AMB_FOUNTAIN = ROOT / "godot_project" / "assets" / "audio" / "ambient_round6" / "amb_fountain_water.wav"


def _decode_stereo_48k(path: pathlib.Path) -> np.ndarray:
    c = av.open(str(path))
    if not c.streams.audio:
        c.close()
        return np.zeros((0, 2), dtype=np.float32)
    res = av.AudioResampler(format="fltp", layout="stereo", rate=48000)
    chunks: list[np.ndarray] = []
    for af in c.decode(c.streams.audio[0]):
        for rf in res.resample(af):
            arr = rf.to_ndarray().astype(np.float32)
            if arr.ndim == 2 and arr.shape[0] <= 8:
                arr = arr.T
            chunks.append(arr)
    for rf in res.resample(None):
        arr = rf.to_ndarray().astype(np.float32)
        if arr.ndim == 2 and arr.shape[0] <= 8:
            arr = arr.T
        chunks.append(arr)
    c.close()
    if not chunks:
        return np.zeros((0, 2), dtype=np.float32)
    pcm = np.concatenate(chunks, axis=0)
    if pcm.ndim == 1:
        pcm = np.stack([pcm, pcm], axis=1)
    return pcm


def _loop_crop(arr: np.ndarray, target_n: int) -> np.ndarray:
    if len(arr) == 0 or target_n <= 0:
        return np.zeros((max(0, target_n), 2), dtype=np.float32)
    if len(arr) >= target_n:
        return arr[:target_n].copy()
    reps = (target_n + len(arr) - 1) // len(arr)
    return np.tile(arr, (reps, 1))[:target_n].copy()


def _build_audio_mix(dur_s: float) -> np.ndarray:
    sr = 48000
    n = max(sr, int(round(dur_s * sr)))
    mix = np.zeros((n, 2), dtype=np.float32)
    for p, gain_db in ((BGM_TOWN, -5.0), (AMB_BIRDS, -12.0), (AMB_WIND, -13.0), (AMB_FOUNTAIN, -10.0)):
        if p.exists():
            mix += _loop_crop(_decode_stereo_48k(p), n) * (10.0 ** (gain_db / 20.0))
    head = min(n, int(0.15 * sr))
    tail = min(n, int(0.45 * sr))
    if head > 0:
        mix[:head] *= np.linspace(0.0, 1.0, head, dtype=np.float32)[:, None]
    if tail > 0:
        mix[-tail:] *= np.linspace(1.0, 0.0, tail, dtype=np.float32)[:, None]
    return np.clip(mix, -0.92, 0.92)


def main() -> int:
    parser = argparse.ArgumentParser(description="Encode 10s Stage 2 plaza walk MP4/GIF/keyframes.")
    parser.add_argument("--fps", type=int, default=30)
    args = parser.parse_args()

    frames = sorted(FRAMES_DIR.glob("frame_*.png"))
    if not frames:
        raise FileNotFoundError(f"No frame_*.png found in {FRAMES_DIR}")

    VIDEO_DIR.mkdir(parents=True, exist_ok=True)
    out_mp4 = OUT_DIR / "r20_stage2_plaza_walk_10s.mp4"
    out_gif = OUT_DIR / "r20_stage2_plaza_walk_10s.gif"
    out_strip = VIDEO_DIR / "walk_video_keyframes.png"

    fps = max(1, int(args.fps))
    dur_s = len(frames) / float(fps)
    pcm = _build_audio_mix(dur_s)

    first_rgb = np.array(Image.open(frames[0]).convert("RGB"))
    h, w, _ = first_rgb.shape
    w -= w % 2
    h -= h % 2

    if out_mp4.exists():
        out_mp4.unlink()
    c = av.open(str(out_mp4), mode="w", options={"movflags": "+faststart"})
    vs = c.add_stream("libx264", rate=fps)
    vs.width = w
    vs.height = h
    vs.pix_fmt = "yuv420p"
    vs.options = {"crf": "19", "preset": "medium", "maxrate": "14M", "bufsize": "28M"}

    as_ = c.add_stream("aac", rate=48000)
    as_.layout = "stereo"
    as_.bit_rate = 192000

    gif_imgs: list[Image.Image] = []
    kf_indices = [int(round(i * (len(frames) - 1) / 5.0)) for i in range(6)]
    kf_set = {idx: slot for slot, idx in enumerate(kf_indices)}
    kf_imgs: list[tuple[int, Image.Image]] = []

    for idx, fpath in enumerate(frames):
        with Image.open(fpath) as raw:
            rgb_im = raw.convert("RGB")
            if rgb_im.size != (w, h):
                rgb_im = rgb_im.resize((w, h), Image.Resampling.LANCZOS)
            arr = np.asarray(rgb_im)
            vf = av.VideoFrame.from_ndarray(arr, format="rgb24").reformat(format="yuv420p")
            vf.pts = idx
            vf.time_base = Fraction(1, fps)
            for pkt in vs.encode(vf):
                c.mux(pkt)
            if idx % 3 == 0:
                gif_imgs.append(rgb_im.resize((960, 540), Image.Resampling.LANCZOS))
            if idx in kf_set:
                kf_imgs.append((idx, rgb_im.resize((640, 360), Image.Resampling.LANCZOS)))
                rgb_im.save(VIDEO_DIR / f"walk_kf_{kf_set[idx] + 1:02d}.png", format="PNG")

    cursor = 0
    while cursor < len(pcm):
        sl = pcm[cursor : cursor + 1024]
        fltp = np.ascontiguousarray(sl.T, dtype=np.float32)
        af = av.AudioFrame.from_ndarray(fltp, format="fltp", layout="stereo")
        af.sample_rate = 48000
        af.pts = cursor
        af.time_base = Fraction(1, 48000)
        for pkt in as_.encode(af):
            c.mux(pkt)
        cursor += len(sl)

    for pkt in vs.encode(None):
        c.mux(pkt)
    for pkt in as_.encode(None):
        c.mux(pkt)
    c.close()

    if gif_imgs:
        gif_imgs[0].save(
            out_gif,
            save_all=True,
            append_images=gif_imgs[1:],
            duration=100,
            loop=0,
            optimize=False,
        )

    # 3x2 keyframe strip (clean visual proof, zero brightness stats)
    font = ImageFont.truetype(str(FONT_REG), size=18)
    cols, rows = 3, 2
    cw, ch = 640, 360
    pad, gap, cap_h, hdr_h = 20, 14, 30, 44
    sw = pad * 2 + cols * cw + (cols - 1) * gap
    sh = hdr_h + pad + rows * (cap_h + ch + gap) + pad
    strip = Image.new("RGB", (sw, sh), (20, 24, 32))
    draw = ImageDraw.Draw(strip)
    draw.rectangle([0, 0, sw, hdr_h], fill=(28, 34, 46))
    draw.text((pad, 10), f"阶段 2 主广场 10 秒实机走动录像关键帧（{len(frames)} 帧 @ {fps}fps | 1920x1080 | 零 UI）", fill=(248, 240, 222), font=font)
    for slot, (fidx, kim) in enumerate(sorted(kf_imgs, key=lambda x: x[0])):
        r_i, c_i = slot // 3, slot % 3
        x0 = pad + c_i * (cw + gap)
        y0 = hdr_h + pad + r_i * (cap_h + ch + gap)
        draw.rectangle([x0, y0, x0 + cw, y0 + cap_h], fill=(34, 41, 55))
        draw.text((x0 + 10, y0 + 4), f"t = {fidx / float(fps):.2f}s (frame {fidx})", fill=(176, 232, 220), font=font)
        strip.paste(kim, (x0, y0 + cap_h))
    strip.save(out_strip, format="PNG")
    print(f"[WALK-VIDEO] Saved {out_mp4} ({len(frames)} frames, {dur_s:.2f}s), {out_gif.name}, {out_strip.name}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
