#!/usr/bin/env python3
"""Generate remaining botanical watercolor yoga poses and sunlit category art via OpenRouter."""

from __future__ import annotations

import argparse
import base64
import concurrent.futures
import io
import json
import pathlib
import subprocess
import tempfile
import time
import urllib.error
import urllib.request
from PIL import Image

ASSETS_DIR = pathlib.Path("/Users/borisserzhanovich/projects/Yoga1/Yoga1/Assets.xcassets")
MANIFEST_PATH = pathlib.Path("/Users/borisserzhanovich/projects/Yoga1/scripts/watercolor_poses_remaining_23.json")
POSES_OUT_DIR = pathlib.Path("/tmp/wc_poses")
CATEGORIES_OUT_DIR = pathlib.Path("/tmp/wc_categories")
UI_ICONS_OUT_DIR = pathlib.Path("/tmp/wc_ui_icons")

POSE_STYLE_PROMPT = (
    "Soft watercolor and delicate sepia ink illustration strictly matching the exact style, "
    "warm ivory paper wash, muted sage green and dusty terracotta botanical leaf framing on the left "
    "and right edges, light neutral cream yoga mat, and recurring character (woman with hair in a messy bun, "
    "muted terracotta sports bra, soft cream yoga leggings, barefoot) shown in the two reference images. "
    "Demonstrate {pose_desc}. Square 1:1 composition, edge-to-edge cream paper background, "
    "zero text, zero letters, zero watermarks, zero dark borders or frames."
)

CATEGORY_SPECS = [
    (
        "category_balance",
        "Warm sunlit minimalist Zen architectural editorial still life matching the exact palette, lighting, "
        "travertine texture, and refined tactile craft of the reference images. Smooth stacked river stones "
        "topped with a translucent frosted pale sage-jade sphere balanced effortlessly on a warm sandstone plinth "
        "beneath soft travertine archways, gentle golden morning sunlight and soft natural shadows. "
        "Square 1:1 composition, zero text, zero neon, zero dark background.",
    ),
    (
        "category_flexibility",
        "Warm sunlit minimalist Zen architectural editorial still life matching the exact palette, lighting, "
        "travertine texture, and refined tactile craft of the reference images. Flowing translucent frosted "
        "sage-green glass and matte dusty terracotta ribbons gracefully arching and intertwining over smooth "
        "cream limestone spheres in a sunlit travertine studio, soft natural daylight shadows. "
        "Square 1:1 composition, zero text, zero neon, zero dark background.",
    ),
    (
        "category_restorative",
        "Warm sunlit minimalist Zen architectural editorial still life matching the exact palette, lighting, "
        "travertine texture, and refined tactile craft of the reference images. A serene sculpted crescent moon "
        "of warm glowing alabaster and frosted pearl stone resting gently above a calm shallow travertine "
        "reflection pool with smooth pale jade river pebbles in soft golden dusk light. "
        "Square 1:1 composition, zero text, zero neon, zero dark background.",
    ),
    (
        "category_strength",
        "Warm sunlit minimalist Zen architectural editorial still life matching the exact palette, lighting, "
        "travertine texture, and refined tactile craft of the reference images. Grounded architectural "
        "interlocking curved monoliths of matte terracotta sandstone, brushed warm bronze, and a sculpted "
        "frosted sage-jade core resting on a travertine pedestal in crisp warm studio daylight. "
        "Square 1:1 composition, zero text, zero neon, zero dark background.",
    ),
]

UI_ICON_SPECS = [
    (
        "breath_box",
        "Sunlit minimalist Zen architectural editorial still life matching the exact warm travertine palette, "
        "frosted sage glass, and natural daylight of the reference images. A precision-carved translucent frosted "
        "sage-green glass cube resting centered on a smooth cream limestone plinth inside a sunlit travertine "
        "studio with soft geometric daylight caustics. Square 1:1 composition, zero text, zero neon, zero dark background.",
    ),
    (
        "breath_deep",
        "Sunlit minimalist Zen architectural editorial still life matching the exact warm travertine palette "
        "and natural daylight of the reference images. Sculptural smooth concentric waves of translucent pale "
        "sage-jade glass gently cradling a luminous warm alabaster pearl over a calm shallow travertine water "
        "surface in soft morning sunlight. Square 1:1 composition, zero text, zero neon, zero dark background.",
    ),
    (
        "breath_fire",
        "Sunlit minimalist Zen architectural editorial still life matching the exact warm travertine palette "
        "and natural daylight of the reference images. A faceted sculpted warm amber-terracotta crystal flame "
        "suspended calmly inside slender brushed-bronze orbital rings above a travertine stone plinth in golden "
        "sunlit studio light. Square 1:1 composition, zero text, zero neon, zero dark background.",
    ),
    (
        "breath_relax_478",
        "Sunlit minimalist Zen architectural editorial still life matching the exact warm travertine palette "
        "and natural daylight of the reference images. A delicate frosted misty-blue and warm pearl sculpted "
        "glass crescent cradling a smooth translucent orb above calm shallow travertine ripples in soft golden "
        "evening light. Square 1:1 composition, zero text, zero neon, zero dark background.",
    ),
    (
        "breath_coherent",
        "Sunlit minimalist Zen architectural editorial still life matching the exact warm travertine palette "
        "and natural daylight of the reference images. Three concentric smooth frosted sea-glass and cream alabaster "
        "ripple rings resting harmoniously on a still sunlit travertine stone dish with delicate water reflections. "
        "Square 1:1 composition, zero text, zero neon, zero dark background.",
    ),
    (
        "breath_alternate",
        "Sunlit minimalist Zen architectural editorial still life matching the exact warm travertine palette "
        "and natural daylight of the reference images. Two graceful interlocking teardrop halves—one frosted pale "
        "sage-jade glass and one warm matte terracotta sandstone—balanced in gentle yin-yang harmony on a cream "
        "limestone pedestal in soft daylight. Square 1:1 composition, zero text, zero neon, zero dark background.",
    ),
    (
        "med_cat_anxiety",
        "Sunlit minimalist Zen architectural editorial still life matching the exact warm travertine palette "
        "and natural daylight of the reference images. A smooth translucent dusty rose-quartz sphere glowing softly "
        "on a curved warm cream travertine pedestal beneath a soft plaster alcove archway in gentle afternoon "
        "daylight. Square 1:1 composition, zero text, zero neon, zero dark background.",
    ),
    (
        "med_cat_gratitude",
        "Sunlit minimalist Zen architectural editorial still life matching the exact warm travertine palette "
        "and natural daylight of the reference images. A delicate sculpted lotus flower with translucent frosted "
        "pale sage-jade and warm ivory petals with a soft golden glow at its heart resting on a sunlit travertine "
        "stone platter. Square 1:1 composition, zero text, zero neon, zero dark background.",
    ),
    (
        "med_cat_sleep",
        "Sunlit-dusk minimalist Zen architectural editorial still life matching the exact warm travertine palette "
        "and tactile craft of the reference images. A serene sculpted crescent moon of warm luminescent alabaster "
        "with a tiny pearl resting over smooth travertine stones and a calm still shallow basin in soft warm "
        "lavender-sand dusk light. Square 1:1 composition, zero text, zero neon, zero pitch-black background.",
    ),
    (
        "med_cat_stress",
        "Sunlit minimalist Zen architectural editorial still life matching the exact warm travertine palette "
        "and natural daylight of the reference images. Three delicate translucent frosted sage-jade botanical leaves "
        "sprouting gracefully from a shallow carved cream travertine water bowl with soft concentric ripples in "
        "calm morning sunlight. Square 1:1 composition, zero text, zero neon, zero dark background.",
    ),
    (
        "quest_1",
        "Sunlit minimalist Zen architectural editorial still life matching the exact warm travertine palette "
        "and tactile craft of the reference images. A sculpted circular brushed-bronze Zen mandala emblem cradling "
        "a translucent frosted sage-jade and warm terracotta lotus flame centered on a sunlit cream travertine "
        "pedestal. Square 1:1 composition, zero text, zero neon, zero dark background.",
    ),
    (
        "quest_2",
        "Sunlit minimalist Zen architectural editorial still life matching the exact warm travertine palette "
        "and tactile craft of the reference images. A graceful sculpted Möbius torus of frosted pale sage-jade "
        "glass and brushed warm champagne metal resting centered on a sunlit cream limestone plinth. "
        "Square 1:1 composition, zero text, zero neon, zero dark background.",
    ),
    (
        "quest_3",
        "Sunlit minimalist Zen architectural editorial still life matching the exact warm travertine palette "
        "and tactile craft of the reference images. A refined sculpted circular sandstone and brushed warm bronze "
        "crest framing a carved translucent pale sage-jade energy spark resting on a sunlit travertine pedestal. "
        "Square 1:1 composition, zero text, zero neon, zero dark background.",
    ),
]


def get_openrouter_key() -> str:
    return subprocess.check_output(
        [
            "firebase",
            "functions:secrets:access",
            "YOGA_OPENROUTER_API_KEY",
            "--project",
            "serzhanovich-ecosystem-ce700",
        ],
        text=True,
    ).strip()


def resolve_imageset_heic(name: str) -> pathlib.Path:
    imageset = ASSETS_DIR / f"{name}.imageset"
    contents = json.loads((imageset / "Contents.json").read_text(encoding="utf-8"))
    fn = next(e["filename"] for e in contents["images"] if "filename" in e)
    return imageset / fn


def encode_reference_png(source_path: pathlib.Path, max_dim: int = 768) -> str:
    with tempfile.TemporaryDirectory() as td:
        if source_path.suffix.lower() != ".png":
            tmp_png = pathlib.Path(td) / f"{source_path.stem}.png"
            subprocess.run(
                ["/usr/bin/sips", "-s", "format", "png", str(source_path), "--out", str(tmp_png)],
                check=True,
                capture_output=True,
            )
            im = Image.open(tmp_png)
        else:
            im = Image.open(source_path)
        im = im.convert("RGB").resize((max_dim, max_dim), Image.Resampling.LANCZOS)
        buf = io.BytesIO()
        im.save(buf, format="PNG")
        b64 = base64.b64encode(buf.getvalue()).decode("ascii")
        return f"data:image/png;base64,{b64}"


def extract_image_bytes(resp: dict) -> bytes:
    choices = resp.get("choices") or []
    if not choices:
        raise RuntimeError(f"Empty choices in response: {json.dumps(resp)[:400]}")
    msg = choices[0].get("message") or {}

    candidate_urls: list[str] = []
    for img in msg.get("images") or []:
        url = (img.get("image_url") or {}).get("url") or img.get("url")
        if url:
            candidate_urls.append(url)

    content = msg.get("content")
    if isinstance(content, list):
        for part in content:
            if isinstance(part, dict):
                if "image_url" in part and isinstance(part["image_url"], dict):
                    u = part["image_url"].get("url")
                    if u:
                        candidate_urls.append(u)
                elif part.get("type") == "image" and part.get("data"):
                    return base64.b64decode(part["data"])

    if not candidate_urls:
        raise RuntimeError(f"No image returned in message: {json.dumps(msg)[:400]}")

    url = candidate_urls[0]
    if url.startswith("data:"):
        _, b64 = url.split(",", 1)
        return base64.b64decode(b64)

    with urllib.request.urlopen(url, timeout=60) as r:
        return r.read()


def call_openrouter_image(
    api_key: str,
    model: str,
    prompt: str,
    ref_data_uris: list[str],
    out_path: pathlib.Path,
) -> float:
    content = [{"type": "image_url", "image_url": {"url": uri}} for uri in ref_data_uris]
    content.append({"type": "text", "text": prompt})
    payload = {
        "model": model,
        "modalities": ["image", "text"],
        "image_config": {"aspect_ratio": "1:1"},
        "messages": [{"role": "user", "content": content}],
    }
    body = json.dumps(payload).encode("utf-8")

    last_err: Exception | None = None
    for attempt in range(3):
        req = urllib.request.Request(
            "https://openrouter.ai/api/v1/chat/completions",
            data=body,
            headers={
                "Authorization": f"Bearer {api_key}",
                "Content-Type": "application/json",
                "HTTP-Referer": "https://yoga-sanctuary.local",
                "X-Title": "Yoga1 Asset Generator",
            },
            method="POST",
        )
        try:
            with urllib.request.urlopen(req, timeout=120) as resp:
                data = json.loads(resp.read().decode("utf-8"))
            img_bytes = extract_image_bytes(data)
            im = Image.open(io.BytesIO(img_bytes)).convert("RGB").resize((1024, 1024), Image.Resampling.LANCZOS)
            out_path.parent.mkdir(parents=True, exist_ok=True)
            im.save(out_path, format="PNG")
            cost = float((data.get("usage") or {}).get("cost") or 0.0)
            return cost
        except urllib.error.HTTPError as e:
            err_body = e.read().decode("utf-8", errors="ignore")[:300]
            last_err = RuntimeError(f"HTTP {e.code}: {err_body}")
            if e.code in (429, 500, 502, 503, 504) and attempt < 2:
                time.sleep(2 ** (attempt + 1))
                continue
            raise last_err
        except Exception as e:
            last_err = e
            if attempt < 2:
                time.sleep(2)
                continue
            raise
    raise last_err  # type: ignore[misc]


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--kind", choices=["poses", "categories", "ui_icons", "all"], default="all")
    parser.add_argument("--only", default="", help="Comma-separated keys to generate")
    parser.add_argument("--model", default="google/gemini-nano-banana-3")
    parser.add_argument("--workers", type=int, default=4)
    parser.add_argument("--force", action="store_true")
    args = parser.parse_args()

    only_set = {k.strip() for k in args.only.split(",") if k.strip()}
    api_key = get_openrouter_key()

    POSES_OUT_DIR.mkdir(parents=True, exist_ok=True)
    CATEGORIES_OUT_DIR.mkdir(parents=True, exist_ok=True)
    UI_ICONS_OUT_DIR.mkdir(parents=True, exist_ok=True)

    tasks: list[tuple[str, str, list[str], pathlib.Path]] = []

    if args.kind in ("poses", "all"):
        happy_ref = pathlib.Path("/tmp/happy_baby_ref.png")
        dd_ref = POSES_OUT_DIR / "downward_dog.png"
        pose_refs = [
            encode_reference_png(happy_ref if happy_ref.exists() else resolve_imageset_heic("happy_baby")),
            encode_reference_png(dd_ref if dd_ref.exists() else resolve_imageset_heic("downward_dog")),
        ]
        manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
        for item in manifest.get("remaining_poses", []):
            key = item["key"]
            if only_set and key not in only_set:
                continue
            out_path = POSES_OUT_DIR / f"{key}.png"
            if out_path.exists() and not args.force:
                print(f"SKIP {key} (exists at {out_path})")
                continue
            prompt = POSE_STYLE_PROMPT.format(pose_desc=item["pose_desc"])
            tasks.append((key, prompt, pose_refs, out_path))

    if args.kind in ("categories", "all"):
        cat_refs = [
            encode_reference_png(resolve_imageset_heic("program_adaptive")),
            encode_reference_png(resolve_imageset_heic("program_flexibility")),
        ]
        for key, prompt in CATEGORY_SPECS:
            if only_set and key not in only_set:
                continue
            out_path = CATEGORIES_OUT_DIR / f"{key}.png"
            if out_path.exists() and not args.force:
                print(f"SKIP {key} (exists at {out_path})")
                continue
            tasks.append((key, prompt, cat_refs, out_path))

    if args.kind in ("ui_icons", "all"):
        ui_refs = [
            encode_reference_png(resolve_imageset_heic("category_balance")),
            encode_reference_png(resolve_imageset_heic("category_flexibility")),
        ]
        for key, prompt in UI_ICON_SPECS:
            if only_set and key not in only_set:
                continue
            out_path = UI_ICONS_OUT_DIR / f"{key}.png"
            if out_path.exists() and not args.force:
                print(f"SKIP {key} (exists at {out_path})")
                continue
            tasks.append((key, prompt, ui_refs, out_path))

    if not tasks:
        print("Nothing to generate.")
        return

    print(f"Generating {len(tasks)} image(s) with model={args.model} workers={args.workers}...")
    total_cost = 0.0
    failures: list[tuple[str, str]] = []

    with concurrent.futures.ThreadPoolExecutor(max_workers=max(1, args.workers)) as pool:
        future_map = {
            pool.submit(call_openrouter_image, api_key, args.model, prompt, refs, out_path): (key, out_path)
            for key, prompt, refs, out_path in tasks
        }
        for fut in concurrent.futures.as_completed(future_map):
            key, out_path = future_map[fut]
            try:
                cost = fut.result()
                total_cost += cost
                print(f"OK   {key} -> {out_path} (cost=${cost:.4f})")
            except Exception as exc:
                failures.append((key, str(exc)))
                print(f"FAIL {key}: {exc}")

    print(f"DONE total_cost=${total_cost:.4f} succeeded={len(tasks) - len(failures)} failed={len(failures)}")
    if failures:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
