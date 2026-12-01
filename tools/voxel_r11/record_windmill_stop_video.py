#!/usr/bin/env python3
"""Record, mux, verify, and extract keyframes for Round 11 Windmill Stop & Ash-Snow Video.

Outputs:
  - deliverables/round11_voxel_validation/windmill_stop_ash_snow.mp4  (1920x1080 @ 30fps H.264 + AAC)
  - deliverables/round11_voxel_validation/video_keyframes/kf_01_sunny_spinning.png
  - deliverables/round11_voxel_validation/video_keyframes/kf_02_slowing_dusk.png
  - deliverables/round11_voxel_validation/video_keyframes/kf_03_stopped_ash_start.png
  - deliverables/round11_voxel_validation/video_keyframes/kf_04_ash_snow_heavy.png
  - scratch/r11_windmill_video_qa.json
"""

from __future__ import annotations

import argparse
from fractions import Fraction
import json
import math
from pathlib import Path
import subprocess
import sys
import time

import av
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
GODOT_PROJECT = ROOT / "godot_project"
GODOT_EXE = Path(r"E:\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe")

DELIV_DIR = ROOT / "deliverables" / "round11_voxel_validation"
KEYFRAMES_DIR = DELIV_DIR / "video_keyframes"
OUT_MP4 = DELIV_DIR / "windmill_stop_ash_snow.mp4"

SCRATCH_DIR = ROOT / "scratch"
MOVIE_AVI = SCRATCH_DIR / "r11_windmill_movie.avi"
MASTER_WAV = SCRATCH_DIR / "r11_windmill_master.wav"
QA_REPORT = SCRATCH_DIR / "r11_windmill_video_qa.json"

BGM_TOWN_WAV = GODOT_PROJECT / "assets" / "audio" / "bgm_round6" / "bgm_town.wav"
AMB_BIRDS_WAV = GODOT_PROJECT / "assets" / "audio" / "ambient_round6" / "amb_town_birds.wav"
AMB_WIND_WAV = GODOT_PROJECT / "assets" / "audio" / "ambient_round6" / "amb_town_wind.wav"
AMB_FOUNTAIN_WAV = GODOT_PROJECT / "assets" / "audio" / "ambient_round6" / "amb_fountain_water.wav"
SFX_CLINK_OGG = GODOT_PROJECT / "assets" / "audio" / "sfx_round6" / "sfx_block_clink.ogg"

KEYFRAME_SPECS = [
    ("kf_01_sunny_spinning.png", 1.60),
    ("kf_02_slowing_dusk.png", 5.00),
    ("kf_03_stopped_ash_start.png", 7.60),
    ("kf_04_ash_snow_heavy.png", 11.50),
]


def run_cmd(cmd: list[str], label: str) -> float:
    print(f"[RUN] {label}: {' '.join(cmd)}")
    t0 = time.perf_counter()
    proc = subprocess.run(cmd, cwd=str(ROOT), capture_output=False)
    dt = time.perf_counter() - t0
    if proc.returncode != 0:
        raise RuntimeError(f"{label} failed with exit code {proc.returncode}")
    print(f"[OK] {label} finished in {dt:.2f}s")
    return dt


def _decode_audio_to_stereo_48k(path: Path) -> np.ndarray:
    c = av.open(str(path))
    if len(c.streams.audio) == 0:
        c.close()
        return np.zeros((0, 2), dtype=np.float32)
    resampler = av.AudioResampler(format="fltp", layout="stereo", rate=48000)
    chunks: list[np.ndarray] = []
    for af in c.decode(c.streams.audio[0]):
        for rf in resampler.resample(af):
            arr = rf.to_ndarray().astype(np.float32)
            if arr.ndim == 2 and arr.shape[0] <= 8:
                arr = arr.T
            chunks.append(arr)
    for rf in resampler.resample(None):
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


def _loop_or_crop(arr: np.ndarray, target_len: int) -> np.ndarray:
    if len(arr) == 0 or target_len <= 0:
        return np.zeros((max(0, target_len), 2), dtype=np.float32)
    if len(arr) >= target_len:
        return arr[:target_len].copy()
    reps = int(math.ceil(target_len / float(len(arr))))
    return np.tile(arr, (reps, 1))[:target_len].copy()


def _build_project_town_audio_mix(duration_s: float) -> np.ndarray:
    """Fallback deterministic town BGM + ambient + windmill-stop clink mix using project audio assets."""
    sr = 48000
    n_samples = max(sr, int(round(duration_s * sr)))
    mix = np.zeros((n_samples, 2), dtype=np.float32)

    if BGM_TOWN_WAV.exists():
        bgm = _loop_or_crop(_decode_audio_to_stereo_48k(BGM_TOWN_WAV), n_samples)
        mix += bgm * (10.0 ** (-4.5 / 20.0))

    # Town ambient fades smoothly down starting at t=3.2s when the wind stops
    amb_env = np.ones(n_samples, dtype=np.float32)
    fade_start = min(n_samples, int(3.20 * sr))
    fade_end = min(n_samples, int(4.80 * sr))
    if fade_end > fade_start:
        amb_env[fade_start:fade_end] = np.linspace(1.0, 0.0, fade_end - fade_start, dtype=np.float32)
    amb_env[fade_end:] = 0.0

    for amb_p, db_gain in [
        (AMB_BIRDS_WAV, -10.5),
        (AMB_WIND_WAV, -12.5),
        (AMB_FOUNTAIN_WAV, -9.0),
    ]:
        if amb_p.exists():
            amb = _loop_or_crop(_decode_audio_to_stereo_48k(amb_p), n_samples)
            mix += amb * (10.0 ** (db_gain / 20.0)) * amb_env[:, None]

    if SFX_CLINK_OGG.exists():
        clink = _decode_audio_to_stereo_48k(SFX_CLINK_OGG)
        pos = min(n_samples - 1, int(3.22 * sr))
        end = min(n_samples, pos + len(clink))
        if end > pos:
            mix[pos:end] += clink[: end - pos] * (10.0 ** (-5.0 / 20.0))

    # Gentle head/tail fade
    head_n = min(n_samples, int(0.15 * sr))
    tail_n = min(n_samples, int(0.45 * sr))
    if head_n > 0:
        mix[:head_n] *= np.linspace(0.0, 1.0, head_n, dtype=np.float32)[:, None]
    if tail_n > 0:
        mix[-tail_n:] *= np.linspace(1.0, 0.0, tail_n, dtype=np.float32)[:, None]
    return np.clip(mix, -0.92, 0.92)


def _audio_rms(pcm: np.ndarray) -> float:
    if pcm.size == 0:
        return 0.0
    return float(np.sqrt(np.mean(np.square(pcm))))


def mux_and_extract(movie_avi: Path, master_wav: Path, out_mp4: Path) -> tuple[str, list[dict]]:
    if not movie_avi.exists():
        raise FileNotFoundError(f"Expected recorded AVI missing: {movie_avi}")

    in_c = av.open(str(movie_avi))
    if len(in_c.streams.video) == 0:
        in_c.close()
        raise RuntimeError(f"No video stream inside {movie_avi}")

    in_v = in_c.streams.video[0]
    has_avi_audio = len(in_c.streams.audio) > 0

    raw_frames: list[np.ndarray] = []
    for vf in in_c.decode(in_v):
        if vf.width != 1920 or vf.height != 1080:
            vf = vf.reformat(width=1920, height=1080, format="rgb24")
        else:
            vf = vf.reformat(format="rgb24")
        raw_frames.append(vf.to_ndarray())

    avi_pcm = np.zeros((0, 2), dtype=np.float32)
    if has_avi_audio:
        in_c.seek(0)
        res = av.AudioResampler(format="fltp", layout="stereo", rate=48000)
        chunks: list[np.ndarray] = []
        for af in in_c.decode(in_c.streams.audio[0]):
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
        if chunks:
            avi_pcm = np.concatenate(chunks, axis=0)
    in_c.close()

    total_frames = len(raw_frames)
    if total_frames == 0:
        raise RuntimeError(f"Decoded 0 video frames from {movie_avi}")
    video_dur_s = total_frames / 30.0
    target_samples = int(round(video_dur_s * 48000))

    audio_source = "none"
    pcm_final = np.zeros((target_samples, 2), dtype=np.float32)

    if has_avi_audio and _audio_rms(avi_pcm) > 0.003 and len(avi_pcm) >= int(target_samples * 0.75):
        audio_source = "avi_embedded_pcm"
        pcm_final = _loop_or_crop(avi_pcm, target_samples) * 0.85
    elif master_wav.exists():
        wav_pcm = _decode_audio_to_stereo_48k(master_wav)
        if _audio_rms(wav_pcm) > 0.003 and len(wav_pcm) >= int(target_samples * 0.75):
            audio_source = "master_wav_recording"
            pcm_final = _loop_or_crop(wav_pcm, target_samples) * 0.85
        else:
            audio_source = "project_town_audio_mix"
            pcm_final = _build_project_town_audio_mix(video_dur_s)
    else:
        audio_source = "project_town_audio_mix"
        pcm_final = _build_project_town_audio_mix(video_dur_s)

    pcm_final = np.clip(pcm_final, -0.95, 0.95)

    out_mp4.parent.mkdir(parents=True, exist_ok=True)
    if out_mp4.exists():
        out_mp4.unlink()

    out_c = av.open(str(out_mp4), mode="w", options={"movflags": "+faststart"})
    out_v = out_c.add_stream("libx264", rate=30)
    out_v.width = 1920
    out_v.height = 1080
    out_v.pix_fmt = "yuv420p"
    out_v.options = {"crf": "19", "preset": "medium", "maxrate": "14M", "bufsize": "28M"}

    out_a = out_c.add_stream("aac", rate=48000)
    out_a.layout = "stereo"
    out_a.bit_rate = 192000

    for idx, rgb in enumerate(raw_frames):
        vf_out = av.VideoFrame.from_ndarray(rgb, format="rgb24").reformat(format="yuv420p")
        vf_out.pts = idx
        vf_out.time_base = Fraction(1, 30)
        for pkt in out_v.encode(vf_out):
            out_c.mux(pkt)

    chunk_sz = 1024
    cursor = 0
    while cursor < len(pcm_final):
        sl = pcm_final[cursor : cursor + chunk_sz]
        fltp = np.ascontiguousarray(sl.T, dtype=np.float32)
        af_out = av.AudioFrame.from_ndarray(fltp, format="fltp", layout="stereo")
        af_out.sample_rate = 48000
        af_out.pts = cursor
        af_out.time_base = Fraction(1, 48000)
        for pkt in out_a.encode(af_out):
            out_c.mux(pkt)
        cursor += len(sl)

    for pkt in out_v.encode(None):
        out_c.mux(pkt)
    for pkt in out_a.encode(None):
        out_c.mux(pkt)
    out_c.close()

    # Extract 4 representative keyframes directly from decoded frames
    KEYFRAMES_DIR.mkdir(parents=True, exist_ok=True)
    extracted_kfs: list[dict] = []
    for kf_name, t_sec in KEYFRAME_SPECS:
        f_idx = max(0, min(total_frames - 1, int(round(t_sec * 30.0))))
        kf_path = KEYFRAMES_DIR / kf_name
        Image.fromarray(raw_frames[f_idx]).save(kf_path)
        extracted_kfs.append({
            "filename": kf_name,
            "path": str(kf_path.relative_to(ROOT)).replace("\\", "/"),
            "target_sec": t_sec,
            "frame_idx": f_idx,
            "actual_sec": round(f_idx / 30.0, 2),
        })
        print(f"[KEYFRAME] Saved {kf_path.name} (frame {f_idx} @ {f_idx/30.0:.2f}s)")

    return audio_source, extracted_kfs


def verify_mp4(mp4_path: Path, rec_wall_s: float, audio_source: str, keyframes: list[dict]) -> dict:
    if not mp4_path.exists():
        raise FileNotFoundError(f"Output MP4 missing: {mp4_path}")
    size_bytes = mp4_path.stat().st_size
    assert size_bytes > 0, "Output MP4 is empty"

    c = av.open(str(mp4_path))
    assert len(c.streams.video) == 1, f"Expected 1 video stream, got {len(c.streams.video)}"
    assert len(c.streams.audio) == 1, f"Expected 1 audio stream, got {len(c.streams.audio)}"

    vs = c.streams.video[0]
    as_ = c.streams.audio[0]
    dur_s = float(c.duration) / av.time_base if c.duration else 0.0
    width, height = vs.width, vs.height
    fps = float(vs.average_rate) if vs.average_rate else 0.0
    assert width == 1920 and height == 1080, f"Unexpected dimensions: {width}x{height}"
    assert 29.5 <= fps <= 30.5, f"Unexpected FPS: {fps:.3f}"

    luma_samples: list[float] = []
    v_idx = 0
    for frame in c.decode(vs):
        if v_idx % 15 == 0:
            luma_samples.append(float(frame.to_ndarray(format="gray").mean()))
        v_idx += 1

    c.seek(0)
    pcm_chunks: list[np.ndarray] = []
    for af in c.decode(as_):
        arr = af.to_ndarray()
        if arr.ndim == 2 and arr.shape[0] <= 8:
            arr = arr.T
        pcm_chunks.append(arr.astype(np.float32))
    c.close()

    pcm = np.concatenate(pcm_chunks, axis=0) if pcm_chunks else np.zeros((0, 2), dtype=np.float32)
    if pcm.size > 0 and float(np.max(np.abs(pcm))) > 2.0:
        pcm = pcm / 32768.0
    global_rms = _audio_rms(pcm)
    global_peak = float(np.max(np.abs(pcm))) if pcm.size > 0 else 0.0

    seg_names = ["sunny_spinning_0_3.2s", "slowing_dusk_3.2_7.5s", "stopped_ash_snow_7.5_13s"]
    seg_bounds = [(0.0, 3.2), (3.2, 7.5), (7.5, max(7.6, dur_s))]
    seg_stats = []
    for sname, (t0, t1) in zip(seg_names, seg_bounds):
        i0 = min(len(pcm), int(round(t0 * 48000)))
        i1 = min(len(pcm), int(round(t1 * 48000)))
        chunk = pcm[i0:i1]
        s_rms = _audio_rms(chunk)
        s_peak = float(np.max(np.abs(chunk))) if chunk.size > 0 else 0.0
        seg_stats.append({
            "segment": sname,
            "rms": round(s_rms, 5),
            "peak": round(s_peak, 5),
            "db_rms": round(20.0 * math.log10(max(s_rms, 1e-7)), 2),
        })

    min_seg_rms = min(x["rms"] for x in seg_stats) if seg_stats else 0.0
    dark_samples = sum(1 for lm in luma_samples if lm < 8.0)
    fps_ok = 29.5 <= fps <= 30.5
    audio_ok = min_seg_rms > 0.003
    peak_ok = global_peak < 0.995
    dark_ok = dark_samples == 0
    overall_pass = all([fps_ok, audio_ok, peak_ok, dark_ok, size_bytes > 0])

    qa = {
        "overall_status": "PASS" if overall_pass else "FAIL",
        "mp4_path": str(mp4_path.relative_to(ROOT)).replace("\\", "/"),
        "size_bytes": size_bytes,
        "size_mb": round(size_bytes / (1024.0 * 1024.0), 2),
        "video_codec": vs.codec_context.name,
        "audio_codec": as_.codec_context.name,
        "resolution": f"{width}x{height}",
        "fps": round(fps, 3),
        "video_frames": v_idx,
        "duration_s": round(dur_s, 3),
        "sample_rate_hz": as_.sample_rate,
        "channels": as_.channels,
        "audio_source": audio_source,
        "global_rms": round(global_rms, 5),
        "global_peak": round(global_peak, 5),
        "min_segment_rms": round(min_seg_rms, 5),
        "segments": seg_stats,
        "min_luma_sampled": round(min(luma_samples), 2) if luma_samples else 0.0,
        "dark_sampled_frames": dark_samples,
        "record_wall_time_s": round(rec_wall_s, 2),
        "keyframes": keyframes,
    }
    print(
        f"[VIDEO-QA] status={qa['overall_status']} res={qa['resolution']} fps={qa['fps']} "
        f"frames={v_idx} dur={qa['duration_s']}s size={qa['size_mb']}MB "
        f"audio_source={audio_source} min_seg_rms={min_seg_rms:.5f} dark_frames={dark_samples}"
    )
    assert overall_pass, f"MP4 QA failed: {qa}"
    return qa


def main() -> int:
    parser = argparse.ArgumentParser(description="Record & verify Round 11 windmill stop ash-snow video")
    parser.add_argument("--mux-only", action="store_true", help="Skip Godot recording and mux existing AVI")
    args = parser.parse_args()

    DELIV_DIR.mkdir(parents=True, exist_ok=True)
    SCRATCH_DIR.mkdir(parents=True, exist_ok=True)

    rec_wall_s = 0.0
    if not args.mux_only:
        for p in (MOVIE_AVI, MASTER_WAV, OUT_MP4):
            if p.exists():
                p.unlink()
        cmd = [
            str(GODOT_EXE),
            "--path",
            str(GODOT_PROJECT),
            "--scene",
            "res://scenes/voxel_r11/morningwind_plaza_voxel.tscn",
            "--write-movie",
            str(MOVIE_AVI),
            "--fixed-fps",
            "30",
            "--",
            "--voxel-r11-windmill-demo",
            f"--record-master-wav={MASTER_WAV}",
        ]
        rec_wall_s = run_cmd(cmd, "Godot --write-movie --voxel-r11-windmill-demo")

    audio_source, keyframes = mux_and_extract(MOVIE_AVI, MASTER_WAV, OUT_MP4)
    qa = verify_mp4(OUT_MP4, rec_wall_s, audio_source, keyframes)
    QA_REPORT.write_text(json.dumps(qa, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"[VIDEO-QA] Saved report -> {QA_REPORT}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
