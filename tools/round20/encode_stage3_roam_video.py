"""Encode Round 20 Stage 3 30-second full-town roaming PNG frames into H.264+AAC MP4 and 6-frame check sheet."""

from __future__ import annotations

import argparse
from fractions import Fraction
import json
import pathlib
import re
import sys

import av
import numpy as np
from PIL import Image, ImageDraw

THIS_DIR = pathlib.Path(__file__).resolve().parent
if str(THIS_DIR) not in sys.path:
    sys.path.insert(0, str(THIS_DIR))

import compose_stage1_overview as c1  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parents[2]
DEFAULT_FRAMES_DIR = ROOT / "scratch" / "r20_s3_roam_frames"
DEFAULT_OUT_DIR = ROOT / "deliverables" / "round20_stage3" / "3e_final"

BGM_TOWN = ROOT / "godot_project" / "assets" / "audio" / "bgm_round6" / "bgm_town.wav"
AMB_BIRDS = ROOT / "godot_project" / "assets" / "audio" / "ambient_round6" / "amb_town_birds.wav"
AMB_WIND = ROOT / "godot_project" / "assets" / "audio" / "ambient_round6" / "amb_town_wind.wav"
AMB_FOUNTAIN = ROOT / "godot_project" / "assets" / "audio" / "ambient_round6" / "amb_fountain_water.wav"


def _natural_frame_key(p: pathlib.Path) -> tuple[int, int | str, str]:
    m = re.search(r"(\d+)(?!.*\d)", p.stem)
    if m:
        return (0, int(m.group(1)), p.name)
    return (1, p.name, p.name)


def _decode_stereo_48k(path: pathlib.Path) -> np.ndarray:
    with av.open(str(path)) as container:
        audio_streams = [s for s in container.streams if s.type == "audio"]
        if not audio_streams:
            return np.zeros((2, 0), dtype=np.float32)
        astream = audio_streams[0]
        resampler = av.AudioResampler(format="fltp", layout="stereo", rate=48000)
        chunks: list[np.ndarray] = []
        for frame in container.decode(astream):
            for rf in resampler.resample(frame):
                arr = rf.to_ndarray()
                if arr.ndim == 1:
                    arr = np.stack([arr, arr], axis=0)
                elif arr.shape[0] == 1:
                    arr = np.repeat(arr, 2, axis=0)
                chunks.append(arr.astype(np.float32, copy=False))
        for rf in resampler.resample(None):
            arr = rf.to_ndarray()
            if arr.ndim == 1:
                arr = np.stack([arr, arr], axis=0)
            elif arr.shape[0] == 1:
                arr = np.repeat(arr, 2, axis=0)
            chunks.append(arr.astype(np.float32, copy=False))
    if not chunks:
        return np.zeros((2, 0), dtype=np.float32)
    return np.concatenate(chunks, axis=1)


def _loop_crop(buf: np.ndarray, total_samples: int, db: float) -> np.ndarray:
    if buf.shape[1] == 0 or total_samples <= 0:
        return np.zeros((2, max(0, total_samples)), dtype=np.float32)
    gain = float(10.0 ** (db / 20.0))
    reps = (total_samples + buf.shape[1] - 1) // buf.shape[1]
    tiled = np.tile(buf, (1, reps))[:, :total_samples]
    return tiled * gain


def _build_audio_mix(dur_s: float) -> np.ndarray:
    sr = 48000
    total_samples = max(1, int(round(dur_s * sr)))
    mix = np.zeros((2, total_samples), dtype=np.float32)

    layers = [
        (BGM_TOWN, -5.0),
        (AMB_BIRDS, -12.0),
        (AMB_WIND, -13.0),
        (AMB_FOUNTAIN, -10.0),
    ]
    loaded_any = False
    for wav_path, db in layers:
        if not wav_path.exists():
            print(f"[WARN] Audio file missing, skipping: {wav_path}")
            continue
        buf = _decode_stereo_48k(wav_path)
        mix += _loop_crop(buf, total_samples, db)
        loaded_any = True

    if not loaded_any:
        print("[WARN] No audio tracks loaded; encoding silent stereo track.")
        return mix

    fade_in_n = min(total_samples, int(round(0.15 * sr)))
    fade_out_n = min(total_samples, int(round(0.45 * sr)))
    if fade_in_n > 0:
        mix[:, :fade_in_n] *= np.linspace(0.0, 1.0, fade_in_n, dtype=np.float32)[None, :]
    if fade_out_n > 0:
        mix[:, -fade_out_n:] *= np.linspace(1.0, 0.0, fade_out_n, dtype=np.float32)[None, :]
    return np.clip(mix, -0.92, 0.92)


def _build_keyframes_check(
    frame_paths: list[pathlib.Path],
    fps: int,
    kf_dir: pathlib.Path,
    out_check: pathlib.Path,
) -> list[pathlib.Path]:
    kf_dir.mkdir(parents=True, exist_ok=True)
    out_check.parent.mkdir(parents=True, exist_ok=True)
    n = len(frame_paths)
    if n >= 6:
        indices = [int(round(i * (n - 1) / 5.0)) for i in range(6)]
    else:
        indices = list(range(n))

    cw, ch = 640, 360
    pad, gap, cap_h, hdr_h = 20, 14, 30, 44
    cols, rows = 3, 2
    sheet_w = pad * 2 + cols * cw + (cols - 1) * gap  # 1988
    sheet_h = hdr_h + pad + rows * (ch + cap_h) + (rows - 1) * gap + pad
    sheet = Image.new("RGB", (sheet_w, sheet_h), (18, 22, 30))
    d = ImageDraw.Draw(sheet)

    rec: list[str] = []
    f_hdr = c1._load_font(20, medium=True)
    f_cap = c1._load_font(15, medium=False)

    dur_s = n / float(fps)
    hdr_txt = f"《晨风镇物语》第二十轮 · 阶段 3 全城 30 秒漫游实机视频关键帧抽检（{n} 帧 / {dur_s:.2f}s @ {fps}fps）"
    c1._collect_recorded_texts(rec, hdr_txt)
    d.rectangle([0, 0, sheet_w, hdr_h], fill=(28, 34, 46))
    d.text((pad, 10), hdr_txt, fill=(242, 206, 128), font=f_hdr)

    kf_outs: list[pathlib.Path] = []
    for k_i, frame_idx in enumerate(indices):
        fp = frame_paths[frame_idx]
        with Image.open(fp) as im:
            rgb_im = im.convert("RGB")
        kf_path = kf_dir / f"roam_kf_{k_i + 1:02d}.png"
        rgb_im.save(kf_path, format="PNG")
        kf_outs.append(kf_path)

        thumb = rgb_im.resize((cw, ch), Image.Resampling.LANCZOS)
        r_i, c_i = divmod(k_i, cols)
        x = pad + c_i * (cw + gap)
        y = hdr_h + pad + r_i * (ch + cap_h + gap)
        sheet.paste(thumb, (x, y))
        d.rectangle([x, y, x + cw - 1, y + ch + cap_h - 1], outline=(76, 94, 118), width=1)
        d.rectangle([x, y + ch, x + cw - 1, y + ch + cap_h - 1], fill=(26, 31, 42))

        t_sec = frame_idx / float(fps)
        cap_txt = f"KF{k_i + 1} · {t_sec:.1f}s · 帧 {frame_idx + 1}/{n} · {fp.name}"
        c1._collect_recorded_texts(rec, cap_txt)
        d.text((x + 8, y + ch + 6), c1._truncate_text(d, cap_txt, f_cap, cw - 16), fill=(224, 232, 242), font=f_cap)

    c1.verify_font_glyphs(rec)
    sheet.save(out_check, format="PNG", optimize=True)
    return kf_outs


def encode_roam_video(
    frames_dir: pathlib.Path,
    pattern: str,
    fps: int,
    out_mp4: pathlib.Path,
    out_check: pathlib.Path,
    kf_dir: pathlib.Path,
    include_audio: bool = True,
) -> dict[str, object]:
    if not frames_dir.exists():
        raise FileNotFoundError(f"Frames directory does not exist: {frames_dir}")

    frame_paths = sorted(frames_dir.glob(pattern), key=_natural_frame_key)
    if not frame_paths:
        raise FileNotFoundError(f"No frames matching '{pattern}' found in {frames_dir}")

    with Image.open(frame_paths[0]) as first_im:
        width, height = first_im.convert("RGB").size

    dur_s = len(frame_paths) / float(fps)
    out_mp4.parent.mkdir(parents=True, exist_ok=True)

    mix = _build_audio_mix(dur_s) if include_audio else None

    with av.open(str(out_mp4), mode="w", options={"movflags": "+faststart"}) as container:
        vstream = container.add_stream("libx264", rate=fps)
        vstream.width = width
        vstream.height = height
        vstream.pix_fmt = "yuv420p"
        vstream.options = {
            "crf": "19",
            "preset": "medium",
            "maxrate": "14M",
            "bufsize": "28M",
        }
        vstream.time_base = Fraction(1, fps)

        astream = None
        if mix is not None:
            astream = container.add_stream("aac", rate=48000, layout="stereo")
            astream.bit_rate = 192000
            astream.time_base = Fraction(1, 48000)

        for idx, fp in enumerate(frame_paths):
            with Image.open(fp) as im:
                rgb_im = im.convert("RGB")
                if rgb_im.size != (width, height):
                    rgb_im = rgb_im.resize((width, height), Image.Resampling.LANCZOS)
                arr = np.asarray(rgb_im, dtype=np.uint8)
            vframe = av.VideoFrame.from_ndarray(arr, format="rgb24")
            vframe.pts = idx
            vframe.time_base = Fraction(1, fps)
            for pkt in vstream.encode(vframe):
                container.mux(pkt)

        for pkt in vstream.encode():
            container.mux(pkt)

        if astream is not None and mix is not None:
            total_samples = mix.shape[1]
            chunk_sz = 1024
            for pos in range(0, total_samples, chunk_sz):
                chunk = np.ascontiguousarray(mix[:, pos : pos + chunk_sz], dtype=np.float32)
                aframe = av.AudioFrame.from_ndarray(chunk, format="fltp", layout="stereo")
                aframe.sample_rate = 48000
                aframe.pts = pos
                aframe.time_base = Fraction(1, 48000)
                for pkt in astream.encode(aframe):
                    container.mux(pkt)
            for pkt in astream.encode():
                container.mux(pkt)

    kf_outs = _build_keyframes_check(frame_paths, fps, kf_dir, out_check)

    summary = {
        "frames_dir": str(frames_dir),
        "frame_count": len(frame_paths),
        "fps": fps,
        "duration_sec": round(dur_s, 3),
        "resolution": [width, height],
        "include_audio": include_audio,
        "out_mp4": str(out_mp4),
        "mp4_bytes": out_mp4.stat().st_size,
        "out_check": str(out_check),
        "keyframes": [str(p) for p in kf_outs],
    }
    print(json.dumps(summary, ensure_ascii=False, indent=2))
    return summary


def main() -> int:
    parser = argparse.ArgumentParser(description="Encode Stage 3 30s roaming PNG sequence into MP4 and keyframe contact sheet.")
    parser.add_argument("--frames-dir", type=pathlib.Path, default=DEFAULT_FRAMES_DIR)
    parser.add_argument("--pattern", type=str, default="*.png")
    parser.add_argument("--fps", type=int, default=30)
    parser.add_argument("--out-mp4", type=pathlib.Path, default=DEFAULT_OUT_DIR / "windbell_town_roam_30s.mp4")
    parser.add_argument("--out-check", type=pathlib.Path, default=DEFAULT_OUT_DIR / "roam_video_keyframes_check.png")
    parser.add_argument("--kf-dir", type=pathlib.Path, default=DEFAULT_OUT_DIR)
    parser.add_argument("--no-audio", action="store_true")
    args = parser.parse_args()

    encode_roam_video(
        frames_dir=args.frames_dir,
        pattern=args.pattern,
        fps=args.fps,
        out_mp4=args.out_mp4,
        out_check=args.out_check,
        kf_dir=args.kf_dir,
        include_audio=not args.no_audio,
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
