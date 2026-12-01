#!/usr/bin/env python3
"""Record & mux Round 9 3D Prologue E2E gameplay video with audio.

Outputs:
  - Video: deliverables/round9_3d_prologue/prologue_3d_full_run_video.mp4
  - QA report: scratch/round9_video_qa_report.json
"""

from __future__ import annotations

from fractions import Fraction
import json
import math
from pathlib import Path
import subprocess
import sys
import time

import av
import numpy as np

ROOT = Path(__file__).resolve().parent.parent
GODOT_PROJECT = ROOT / "godot_project"
GODOT_EXE = Path(r"E:\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe")

DELIV_DIR = ROOT / "deliverables" / "round9_3d_prologue"
MOVIE_AVI = ROOT / "scratch" / "round9_3d_prologue_movie.avi"
MASTER_WAV = ROOT / "scratch" / "round9_3d_prologue_master.wav"
OUT_MP4 = DELIV_DIR / "prologue_3d_full_run_video.mp4"
QA_REPORT = ROOT / "scratch" / "round9_video_qa_report.json"


def run_cmd(cmd: list[str], label: str) -> float:
    """Execute a subprocess command in ROOT and return elapsed wall seconds."""
    print(f"[RUN] {label}: {' '.join(cmd)}")
    t0 = time.perf_counter()
    proc = subprocess.run(cmd, cwd=str(ROOT), capture_output=False)
    dt = time.perf_counter() - t0
    if proc.returncode != 0:
        raise RuntimeError(f"{label} failed with exit code {proc.returncode}")
    print(f"[OK] {label} finished in {dt:.2f}s")
    return dt


def verify_muxed_mp4(mp4_path: Path, rec_wall_s: float, used_wav_fallback: bool) -> dict:
    """Decode muxed MP4 streams, audit video/audio metrics, and print segment stats."""
    if not mp4_path.exists():
        raise FileNotFoundError(f"Output MP4 missing: {mp4_path}")

    size_bytes = mp4_path.stat().st_size
    assert size_bytes > 0, f"Output MP4 is empty: {mp4_path}"

    c = av.open(str(mp4_path))
    assert len(c.streams.video) == 1, f"Expected 1 video stream, got {len(c.streams.video)}"
    assert len(c.streams.audio) == 1, f"Expected 1 audio stream, got {len(c.streams.audio)}"

    vs = c.streams.video[0]
    as_ = c.streams.audio[0]
    dur_s = float(c.duration) / av.time_base if c.duration else 0.0
    width, height = vs.width, vs.height
    fps = float(vs.average_rate) if vs.average_rate else 0.0
    assert width == 1920 and height == 1080, f"Unexpected dimensions: {width}x{height}"
    assert 29.5 <= fps <= 30.5, f"Unexpected FPS: {fps:.3f} (expected ~30)"

    luma_samples: list[float] = []
    v_idx = 0
    for frame in c.decode(vs):
        if v_idx % 30 == 0:
            arr = frame.to_ndarray(format="gray")
            luma_samples.append(float(arr.mean()))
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
    max_abs = float(np.max(np.abs(pcm))) if pcm.size > 0 else 0.0
    if max_abs > 2.0:
        pcm = pcm / 32768.0
    global_rms = float(np.sqrt(np.mean(np.square(pcm)))) if pcm.size > 0 else 0.0
    global_peak = float(np.max(np.abs(pcm))) if pcm.size > 0 else 0.0

    phase_names = [
        "1_town_p0_s01_morris_mia",
        "2_town_p0_s02_north_gate",
        "3_p0_s03_grassland_battle_cg",
        "4_d1_mill_p0_s04_slime_mural",
        "5_p0_s05_boss_ranger_captain",
        "6_p0_s06_kai_ambush_complete",
    ]
    n_seg = len(phase_names)
    seg_len = max(1, len(pcm) // n_seg)
    seg_stats = []
    for s in range(n_seg):
        i0 = s * seg_len
        i1 = len(pcm) if s == n_seg - 1 else (s + 1) * seg_len
        chunk = pcm[i0:i1]
        s_rms = float(np.sqrt(np.mean(np.square(chunk)))) if len(chunk) > 0 else 0.0
        s_peak = float(np.max(np.abs(chunk))) if len(chunk) > 0 else 0.0
        seg_stats.append({
            "segment": phase_names[s],
            "rms": round(s_rms, 5),
            "peak": round(s_peak, 5),
            "db_rms": round(20.0 * math.log10(max(s_rms, 1e-7)), 2),
        })

    min_seg_rms = min(x["rms"] for x in seg_stats) if seg_stats else 0.0
    dark_seconds = sum(1 for lm in luma_samples if lm < 6.0)
    fps_ok = 29.5 <= fps <= 30.5
    audio_ok = min_seg_rms > 0.005
    peak_ok = global_peak < 0.995
    dark_ok = dark_seconds == 0
    size_ok = size_bytes > 0
    overall_pass = all([fps_ok, audio_ok, peak_ok, dark_ok, size_ok])

    qa = {
        "overall_status": "PASS" if overall_pass else "FAIL",
        "mp4_path": str(mp4_path),
        "size_bytes": size_bytes,
        "size_mb": round(size_bytes / (1024.0 * 1024.0), 2),
        "video_codec": vs.codec_context.name,
        "audio_codec": as_.codec_context.name,
        "width": width,
        "height": height,
        "resolution": f"{width}x{height}",
        "fps": round(fps, 3),
        "video_frames": v_idx,
        "duration_s": round(dur_s, 3),
        "sample_rate_hz": as_.sample_rate,
        "channels": as_.channels,
        "audio_source": "master_wav_fallback" if used_wav_fallback else "avi_embedded_pcm",
        "global_rms": round(global_rms, 5),
        "global_peak": round(global_peak, 5),
        "min_segment_rms": round(min_seg_rms, 5),
        "segments": seg_stats,
        "min_luma_sampled": round(min(luma_samples), 2) if luma_samples else 0.0,
        "dark_sampled_seconds": dark_seconds,
        "record_wall_time_s": round(rec_wall_s, 2),
        "checks": {
            "resolution_1080p": width == 1920 and height == 1080,
            "fps_approx_30": fps_ok,
            "audio_non_silent_all_segments": audio_ok,
            "no_hard_clipping": peak_ok,
            "dark_sampled_seconds_zero": dark_ok,
            "size_nonzero": size_ok,
        },
        "audio_non_silent_all_segments": audio_ok,
        "no_hard_clipping": peak_ok,
    }

    print(
        f"[VIDEO-QA] status={qa['overall_status']} MP4={mp4_path.name} "
        f"res={qa['resolution']} fps={qa['fps']} dur={qa['duration_s']}s size={qa['size_mb']}MB "
        f"frames={v_idx} global_rms={qa['global_rms']} min_seg_rms={qa['min_segment_rms']} "
        f"global_peak={qa['global_peak']} dark_s={dark_seconds}"
    )
    for seg in seg_stats:
        print(
            f"  [SEG] {seg['segment']}: rms={seg['rms']:.5f} "
            f"({seg['db_rms']:.2f} dBFS) peak={seg['peak']:.5f}"
        )

    assert audio_ok, f"Silent audio segment detected: min_segment_rms={min_seg_rms:.5f} <= 0.005"
    assert peak_ok, f"Audio peak clipped/too hot: global_peak={global_peak:.5f} >= 0.995"
    assert dark_ok, f"Dark seconds detected: dark_sampled_seconds={dark_seconds} != 0"
    return qa


def mux_avi_and_wav_to_mp4(movie_avi: Path, master_wav: Path, out_mp4: Path) -> bool:
    """Transcode AVI video + embedded PCM or master WAV into 1080p30 H.264 + 48kHz AAC MP4."""
    if not movie_avi.exists():
        raise FileNotFoundError(f"Expected recorded AVI missing: {movie_avi}")

    in_container = av.open(str(movie_avi))
    in_v = in_container.streams.video[0]
    in_a = in_container.streams.audio[0] if len(in_container.streams.audio) > 0 else None

    use_wav_fallback = in_a is None
    wav_container = av.open(str(master_wav)) if (use_wav_fallback and master_wav.exists()) else None
    if in_a is None and (wav_container is None or len(wav_container.streams.audio) == 0):
        in_container.close()
        raise RuntimeError("Neither AVI embedded audio stream nor master WAV audio stream was found!")

    out_mp4.parent.mkdir(parents=True, exist_ok=True)
    if out_mp4.exists():
        out_mp4.unlink()

    out_container = av.open(str(out_mp4), mode="w", options={"movflags": "+faststart"})
    out_v = out_container.add_stream("libx264", rate=30)
    out_v.width = 1920
    out_v.height = 1080
    out_v.pix_fmt = "yuv420p"
    out_v.options = {"crf": "21", "preset": "medium", "maxrate": "12M", "bufsize": "24M"}

    out_a = out_container.add_stream("aac", rate=48000)
    out_a.layout = "stereo"
    out_a.bit_rate = 192000

    resampler = av.AudioResampler(format="fltp", layout="stereo", rate=48000)

    def _encode_video_frame(frame: av.VideoFrame, frame_idx: int) -> int:
        if frame.width != 1920 or frame.height != 1080:
            frame = frame.reformat(width=1920, height=1080, format="yuv420p")
        else:
            frame = frame.reformat(format="yuv420p")
        frame.pts = frame_idx
        frame.time_base = Fraction(1, 30)
        for out_pkt in out_v.encode(frame):
            out_container.mux(out_pkt)
        return frame_idx + 1

    def _encode_scaled_audio(rframe: av.AudioFrame, sample_cursor: int) -> int:
        arr = rframe.to_ndarray().astype(np.float32) * np.float32(0.80)
        arr = np.clip(arr, -0.95, 0.95)
        nf = av.AudioFrame.from_ndarray(arr, format="fltp", layout="stereo")
        nf.sample_rate = 48000
        nf.pts = sample_cursor
        nf.time_base = Fraction(1, 48000)
        for out_pkt in out_a.encode(nf):
            out_container.mux(out_pkt)
        return sample_cursor + nf.samples

    v_frames = 0
    audio_samples = 0
    if not use_wav_fallback:
        for pkt in in_container.demux(in_v, in_a):
            for frame in pkt.decode():
                if isinstance(frame, av.VideoFrame):
                    v_frames = _encode_video_frame(frame, v_frames)
                elif isinstance(frame, av.AudioFrame):
                    for rframe in resampler.resample(frame):
                        audio_samples = _encode_scaled_audio(rframe, audio_samples)
    else:
        for frame in in_container.decode(in_v):
            v_frames = _encode_video_frame(frame, v_frames)
        for aframe in wav_container.decode(wav_container.streams.audio[0]):
            for rframe in resampler.resample(aframe):
                audio_samples = _encode_scaled_audio(rframe, audio_samples)

    for rframe in resampler.resample(None):
        audio_samples = _encode_scaled_audio(rframe, audio_samples)

    for pkt in out_v.encode(None):
        out_container.mux(pkt)
    for pkt in out_a.encode(None):
        out_container.mux(pkt)

    out_container.close()
    in_container.close()
    if wav_container is not None:
        wav_container.close()

    return use_wav_fallback


def main() -> int:
    DELIV_DIR.mkdir(parents=True, exist_ok=True)
    MOVIE_AVI.parent.mkdir(parents=True, exist_ok=True)

    verify_only = "--verify-only" in sys.argv
    mux_only = "--mux-only" in sys.argv

    if verify_only:
        qa = verify_muxed_mp4(OUT_MP4, 0.0, MASTER_WAV.exists())
        QA_REPORT.write_text(json.dumps(qa, indent=2, ensure_ascii=False), encoding="utf-8")
        print(f"[VIDEO-QA] Saved -> {QA_REPORT}")
        return 0 if qa["overall_status"] == "PASS" else 1

    rec_wall_s = 0.0
    if not mux_only:
        if MOVIE_AVI.exists():
            MOVIE_AVI.unlink()
        if MASTER_WAV.exists():
            MASTER_WAV.unlink()
        if OUT_MP4.exists():
            OUT_MP4.unlink()

        cmd = [
            str(GODOT_EXE),
            "--path",
            str(GODOT_PROJECT),
            "--write-movie",
            str(MOVIE_AVI),
            "--fixed-fps",
            "30",
            "--",
            "--prologue-auto-play",
            "--movie-mode",
            f"--record-master-wav={MASTER_WAV}",
        ]
        rec_wall_s = run_cmd(cmd, "Godot --write-movie --prologue-auto-play")

    use_wav_fallback = mux_avi_and_wav_to_mp4(MOVIE_AVI, MASTER_WAV, OUT_MP4)
    qa = verify_muxed_mp4(OUT_MP4, rec_wall_s, use_wav_fallback)
    QA_REPORT.write_text(json.dumps(qa, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"[VIDEO-QA] Saved -> {QA_REPORT}")
    return 0 if qa["overall_status"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
