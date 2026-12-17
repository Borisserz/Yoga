#!/usr/bin/env python3
"""Sync generated square watercolor pose PNGs into Assets.xcassets (.heic) and audit pose uniformity."""

from __future__ import annotations

import argparse
import json
import pathlib
import statistics
import subprocess
import tempfile
from PIL import Image, ImageEnhance

BASE_POSES = [
    "happy_baby",
    "malasana",
    "seated_side_stretch",
    "low_lunge",
    "downward_dog",
    "bridge",
    "cat_cow",
    "cobra",
    "corpse",
    "balasana",
    "boat",
    "utkatasana",
    "tadasana",
    "vrksasana",
    "warrior_i",
    "warrior_ii",
    "plank",
    "triangle",
    "half_moon",
    "seated_forward_bend",
    "seated_twist",
    "bakasana",
    "camel",
    "pigeon",
    "thread_the_needle",
    "puppy_pose",
    "lizard_lunge",
    "supine_twist",
    "legs_up_wall",
    "neck_release",
    "sphinx",
    "standing_forward_fold",
]

FRAME_KEYS = [
    f"{k}_{suffix}"
    for k in [
        "balasana",
        "bridge",
        "cat_cow",
        "cobra",
        "corpse",
        "downward_dog",
        "tadasana",
        "vrksasana",
        "warrior_i",
        "warrior_ii",
        "boat",
        "plank",
        "seated_forward_bend",
        "seated_twist",
        "triangle",
    ]
    for suffix in (1, 2)
] + ["utkatasana_1", "half_moon_1"]


def resolve_imageset_file(imageset_dir: pathlib.Path) -> pathlib.Path | None:
    contents = imageset_dir / "Contents.json"
    if not contents.exists():
        return None
    data = json.loads(contents.read_text(encoding="utf-8"))
    for entry in data.get("images", []):
        filename = entry.get("filename")
        if filename:
            return imageset_dir / filename
    return None


def encode_heic(im: Image.Image, dest_heic: pathlib.Path, tmp_dir: pathlib.Path) -> None:
    tmp_png = tmp_dir / f"{dest_heic.stem}.png"
    im.convert("RGB").save(tmp_png, format="PNG")
    subprocess.run(
        [
            "/usr/bin/sips",
            "-s",
            "format",
            "heic",
            "-s",
            "formatOptions",
            "85",
            str(tmp_png),
            "--out",
            str(dest_heic),
        ],
        check=True,
        capture_output=True,
        text=True,
    )


def sample_border_color(im: Image.Image, border: int = 12) -> tuple[int, int, int]:
    w, h = im.size
    pixels = im.load()
    rs: list[int] = []
    gs: list[int] = []
    bs: list[int] = []
    for y in range(h):
        for x in range(w):
            if x < border or x >= w - border or y < border or y >= h - border:
                r, g, b = pixels[x, y]
                rs.append(r)
                gs.append(g)
                bs.append(b)
    return (
        int(statistics.median(rs)),
        int(statistics.median(gs)),
        int(statistics.median(bs)),
    )


def make_exhale_frame(base: Image.Image) -> Image.Image:
    """_1 frame: gentle settle/exhale zoom (97% scaled onto matched cream border canvas)."""
    bg = sample_border_color(base, border=12)
    canvas = Image.new("RGB", (1024, 1024), bg)
    scaled = base.resize((994, 994), Image.Resampling.LANCZOS)
    offset = (1024 - 994) // 2
    canvas.paste(scaled, (offset, offset))
    return canvas


def make_inhale_frame(base: Image.Image) -> Image.Image:
    """_2 frame: gentle inhale/lift zoom (103.5% center crop + +3% warm luminance lift)."""
    scaled = base.resize((1060, 1060), Image.Resampling.LANCZOS)
    left = (1060 - 1024) // 2
    cropped = scaled.crop((left, left, left + 1024, left + 1024))
    return ImageEnhance.Brightness(cropped).enhance(1.03)


def measure_corner_luminance(asset_path: pathlib.Path, tmp_dir: pathlib.Path) -> float:
    tmp_png = tmp_dir / f"audit_{asset_path.stem}.png"
    subprocess.run(
        ["/usr/bin/sips", "-s", "format", "png", str(asset_path), "--out", str(tmp_png)],
        check=True,
        capture_output=True,
        text=True,
    )
    im = Image.open(tmp_png).convert("RGB")
    w, h = im.size
    patch = 24
    boxes = [
        (0, 0, patch, patch),
        (w - patch, 0, w, patch),
        (0, h - patch, patch, h),
        (w - patch, h - patch, w, h),
    ]
    lums: list[float] = []
    for box in boxes:
        crop = im.crop(box)
        for r, g, b in crop.getdata():
            lums.append(0.2126 * r + 0.7152 * g + 0.0722 * b)
    return sum(lums) / len(lums)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--src", type=pathlib.Path, default=pathlib.Path("/tmp/wc_poses"))
    parser.add_argument(
        "--assets",
        type=pathlib.Path,
        default=pathlib.Path("/Users/borisserzhanovich/projects/Yoga1/Yoga1/Assets.xcassets"),
    )
    args = parser.parse_args()

    installed_bases: list[str] = []
    installed_frames: list[str] = []

    with tempfile.TemporaryDirectory() as td:
        tmp_dir = pathlib.Path(td)

        for png_path in sorted(args.src.glob("*.png")):
            pose_key = png_path.stem
            base_dir = args.assets / f"{pose_key}.imageset"
            dest_base = resolve_imageset_file(base_dir)
            if dest_base is None:
                print(f"WARN: missing imageset {base_dir}")
                continue

            base_img = Image.open(png_path).convert("RGB").resize((1024, 1024), Image.Resampling.LANCZOS)
            encode_heic(base_img, dest_base, tmp_dir)
            installed_bases.append(pose_key)

            f1_dir = args.assets / f"{pose_key}_1.imageset"
            dest_f1 = resolve_imageset_file(f1_dir)
            if dest_f1 is not None:
                encode_heic(make_exhale_frame(base_img), dest_f1, tmp_dir)
                installed_frames.append(f"{pose_key}_1")

            f2_dir = args.assets / f"{pose_key}_2.imageset"
            dest_f2 = resolve_imageset_file(f2_dir)
            if dest_f2 is not None:
                encode_heic(make_inhale_frame(base_img), dest_f2, tmp_dir)
                installed_frames.append(f"{pose_key}_2")

        print(f"Installed from {args.src}: {len(installed_bases)} base poses, {len(installed_frames)} transition frames")
        if installed_bases:
            print("  bases:", ", ".join(installed_bases))
        if installed_frames:
            print("  frames:", ", ".join(installed_frames))

        wc_bases: list[str] = []
        dark_bases: list[str] = []
        for k in BASE_POSES:
            p = resolve_imageset_file(args.assets / f"{k}.imageset")
            if p is None or not p.exists():
                dark_bases.append(f"{k}(MISSING)")
                continue
            lum = measure_corner_luminance(p, tmp_dir)
            (wc_bases if lum > 180.0 else dark_bases).append(k)

        wc_frames: list[str] = []
        dark_frames: list[str] = []
        for fk in FRAME_KEYS:
            p = resolve_imageset_file(args.assets / f"{fk}.imageset")
            if p is None or not p.exists():
                dark_frames.append(f"{fk}(MISSING)")
                continue
            lum = measure_corner_luminance(p, tmp_dir)
            (wc_frames if lum > 180.0 else dark_frames).append(fk)

        print(f"\nAUDIT Base Poses: {len(wc_bases)}/{len(BASE_POSES)} watercolor, {len(dark_bases)}/{len(BASE_POSES)} dark/neon remaining")
        print(f"  watercolor ({len(wc_bases)}): {', '.join(wc_bases)}")
        print(f"  remaining  ({len(dark_bases)}): {', '.join(dark_bases)}")
        print(f"\nAUDIT Frames (_1/_2): {len(wc_frames)}/{len(FRAME_KEYS)} watercolor, {len(dark_frames)}/{len(FRAME_KEYS)} dark/neon remaining")
        print(f"  watercolor ({len(wc_frames)}): {', '.join(wc_frames)}")
        print(f"  remaining  ({len(dark_frames)}): {', '.join(dark_frames)}")


if __name__ == "__main__":
    main()
