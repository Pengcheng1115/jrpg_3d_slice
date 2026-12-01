"""Encode Godot Movie Maker PNG frame sequence into 1920x1080 60fps H.264 MP4 using Blender VSE."""

from __future__ import annotations

import argparse
import glob
import os
import sys

import bpy


def encode_frames_to_mp4(frames_dir: str, out_mp4: str, fps: int = 60, width: int = 1920, height: int = 1080) -> int:
    frames = sorted(glob.glob(os.path.join(frames_dir, "*.png")))
    if not frames:
        raise RuntimeError(f"No PNG frames found in {frames_dir}")

    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.resolution_x = width
    sc.render.resolution_y = height
    sc.render.resolution_percentage = 100
    sc.render.fps = fps
    sc.render.fps_base = 1.0

    sc.sequence_editor_create()
    seq = sc.sequence_editor

    # Blender 5.2 ImageStrip creation using first frame + append remaining frames
    strip = seq.strips.new_image(
        name="Frames",
        filepath=frames[0],
        channel=1,
        frame_start=1,
    )
    for fp in frames[1:]:
        strip.elements.append(os.path.basename(fp))

    sc.frame_start = 1
    sc.frame_end = len(frames)

    os.makedirs(os.path.dirname(os.path.abspath(out_mp4)), exist_ok=True)
    sc.render.image_settings.media_type = "VIDEO"
    sc.render.image_settings.file_format = "FFMPEG"
    sc.render.ffmpeg.format = "MPEG4"
    sc.render.ffmpeg.codec = "H264"
    sc.render.ffmpeg.constant_rate_factor = "HIGH"
    sc.render.ffmpeg.ffmpeg_preset = "GOOD"
    sc.render.ffmpeg.gopsize = 18
    sc.render.ffmpeg.audio_codec = "NONE"
    sc.render.filepath = out_mp4

    bpy.ops.render.render(animation=True)
    print(f"[VSE_ENCODE] Encoded {len(frames)} frames @ {fps}fps -> {out_mp4} ({os.path.getsize(out_mp4)} B)")
    return len(frames)


def main() -> int:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--frames-dir", required=True)
    parser.add_argument("--out", required=True)
    parser.add_argument("--fps", type=int, default=60)
    args = parser.parse_args(argv)
    encode_frames_to_mp4(args.frames_dir, args.out, fps=args.fps)
    return 0


if __name__ == "__main__":
    sys.exit(main())
