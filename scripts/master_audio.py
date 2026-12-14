#!/usr/bin/env python3
"""Master raw ElevenLabs audio into EBU R128 normalized AAC (.m4a) files in Yoga1/Resources/Audio."""

from __future__ import annotations

import json
import re
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RAW_DIR = ROOT / "assets" / "audio_raw"
OUT_DIR = ROOT / "Yoga1" / "Resources" / "Audio"

CROSSFADE_SECONDS = 1.5


def run(cmd: list[str]) -> subprocess.CompletedProcess[str]:
    return subprocess.run(cmd, check=True, text=True, capture_output=True)


def probe_audio(path: Path) -> tuple[float, str]:
    res = run([
        "ffprobe",
        "-v",
        "error",
        "-show_entries",
        "stream=codec_name:format=duration",
        "-of",
        "json",
        str(path),
    ])
    info = json.loads(res.stdout)
    duration = float(info["format"]["duration"])
    codec = info["streams"][0]["codec_name"]
    return duration, codec


def two_pass_loudnorm(
    src: Path,
    dst: Path,
    *,
    i_target: float,
    tp_target: float,
    lra_target: float,
    bitrate: str,
    pre_filter: str = "",
) -> None:
    measure_filter = f"{pre_filter}," if pre_filter else ""
    measure_filter += f"loudnorm=I={i_target}:TP={tp_target}:LRA={lra_target}:print_format=json"

    proc = subprocess.run(
        ["ffmpeg", "-y", "-hide_banner", "-i", str(src), "-af", measure_filter, "-f", "null", "-"],
        check=True,
        text=True,
        capture_output=True,
    )
    match = re.search(r"\{\s*\"input_i\"[\s\S]*?\}", proc.stderr)
    if not match:
        raise RuntimeError(f"Could not parse loudnorm stats for {src.name}")
    stats = json.loads(match.group(0))

    loudnorm = (
        f"loudnorm=I={i_target}:TP={tp_target}:LRA={lra_target}:"
        f"measured_I={stats['input_i']}:measured_TP={stats['input_tp']}:"
        f"measured_LRA={stats['input_lra']}:measured_thresh={stats['input_thresh']}:"
        f"offset={stats['target_offset']}:linear=true:print_format=summary"
    )
    full_filter = f"{pre_filter},{loudnorm}" if pre_filter else loudnorm

    run([
        "ffmpeg",
        "-y",
        "-hide_banner",
        "-i",
        str(src),
        "-af",
        full_filter,
        "-ar",
        "44100",
        "-ac",
        "2",
        "-c:a",
        "aac",
        "-b:a",
        bitrate,
        "-movflags",
        "+faststart",
        str(dst),
    ])


def master_soundscape(src: Path, dst: Path) -> None:
    dur, _ = probe_audio(src)
    fade = min(CROSSFADE_SECONDS, max(0.5, dur / 4.0))
    with tempfile.TemporaryDirectory() as tmp:
        loop_wav = Path(tmp) / "loop.wav"
        filter_complex = (
            f"[0:a]atrim=start={fade:.3f},asetpts=PTS-STARTPTS[main];"
            f"[0:a]atrim=0:{fade:.3f},asetpts=PTS-STARTPTS[head];"
            f"[main][head]acrossfade=d={fade:.3f}:c1=qsin:c2=qsin[out]"
        )
        run([
            "ffmpeg",
            "-y",
            "-hide_banner",
            "-i",
            str(src),
            "-filter_complex",
            filter_complex,
            "-map",
            "[out]",
            "-ar",
            "44100",
            "-ac",
            "2",
            str(loop_wav),
        ])
        two_pass_loudnorm(
            loop_wav,
            dst,
            i_target=-24.0,
            tp_target=-1.5,
            lra_target=9.0,
            bitrate="64k",
        )


def master_sfx(src: Path, dst: Path) -> None:
    pre = "silenceremove=start_periods=1:start_silence=0.02:start_threshold=-55dB,afade=t=in:ss=0:d=0.008"
    two_pass_loudnorm(
        src,
        dst,
        i_target=-18.0,
        tp_target=-1.0,
        lra_target=7.0,
        bitrate="96k",
        pre_filter=pre,
    )


def master_voice(src: Path, dst: Path) -> None:
    pre = "silenceremove=start_periods=1:start_silence=0.05:start_threshold=-50dB"
    two_pass_loudnorm(
        src,
        dst,
        i_target=-18.0,
        tp_target=-1.0,
        lra_target=7.0,
        bitrate="96k",
        pre_filter=pre,
    )


def main() -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    raw_files = sorted(RAW_DIR.glob("*.mp3"))
    if not raw_files:
        raise RuntimeError(f"No .mp3 files found in {RAW_DIR}")

    total_bytes = 0
    for src in raw_files:
        stem = src.stem
        dst = OUT_DIR / f"{stem}.m4a"
        if stem.startswith("amb_"):
            master_soundscape(src, dst)
        elif stem.startswith("sfx_"):
            master_sfx(src, dst)
        else:
            master_voice(src, dst)

        dur, codec = probe_audio(dst)
        size = dst.stat().st_size
        assert codec == "aac" and dur > 0.1 and size > 1000, f"Invalid {dst}: {codec}, {dur}s, {size}B"
        total_bytes += size
        print(f"MASTERED {dst.name} ({dur:.2f}s, {size // 1024} KB, {codec})")

    print(f"ALL {len(raw_files)} FILES MASTERED — TOTAL {total_bytes / (1024 * 1024):.2f} MB")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
