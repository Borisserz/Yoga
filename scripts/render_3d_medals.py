#!/usr/bin/env python3
"""Render 8 sculpted 3D bronze/gold/jade trophy medallions matching Yoga 2.0's Trophy Vault aesthetic
and convert them to .heic inside Yoga1/Assets.xcassets/<name>.imageset/<name>.heic.
"""

from __future__ import annotations

import shutil
import subprocess
import tempfile
from pathlib import Path

from PIL import Image

CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
ASSETS = Path("/Users/borisserzhanovich/projects/Yoga1/Yoga1/Assets.xcassets")

# Each medal: (imageset_name, accent_primary, accent_secondary, center_svg)
MEDALS: list[tuple[str, str, str, str]] = [
    (
        "achievement_first_step",
        "#6EE7CC",
        "#E5B869",
        """
        <circle cx="512" cy="390" r="46" fill="url(#jade)" filter="url(#emboss)"/>
        <path d="M512 448 C462 454, 424 504, 424 562 C424 612, 462 642, 512 642 C562 642, 600 612, 600 562 C600 504, 562 454, 512 448 Z" fill="url(#jade)" filter="url(#emboss)"/>
        <path d="M366 648 C416 616, 470 612, 512 630 C554 612, 608 616, 658 648 C616 676, 562 686, 512 678 C462 686, 408 676, 366 648 Z" fill="url(#goldGem)" filter="url(#emboss)"/>
        """,
    ),
    (
        "achievement_streak_7",
        "#F59E6C",
        "#6EE7CC",
        """
        <path d="M512 316 C560 390, 622 448, 622 544 C622 624, 572 680, 512 680 C452 680, 402 624, 402 544 C402 478, 438 430, 466 392 C472 426, 488 446, 504 452 C494 402, 502 356, 512 316 Z" fill="url(#flameGem)" filter="url(#emboss)"/>
        <path d="M512 466 C542 508, 562 544, 562 586 C562 624, 540 650, 512 650 C484 650, 462 624, 462 586 C462 546, 484 508, 512 466 Z" fill="url(#jade)" opacity="0.92"/>
        """,
    ),
    (
        "achievement_streak_30",
        "#F5CE7A",
        "#6EE7CC",
        """
        <polygon points="544,322 414,522 504,522 476,684 612,478 520,478" fill="url(#goldGem)" stroke="#FFF2C8" stroke-width="6" stroke-linejoin="round" filter="url(#emboss)"/>
        <circle cx="512" cy="512" r="204" fill="none" stroke="url(#jade)" stroke-width="10" stroke-dasharray="18 14" opacity="0.85"/>
        """,
    ),
    (
        "achievement_early_yogi",
        "#F6C770",
        "#5EEAD4",
        """
        <path d="M372 558 A140 140 0 0 1 652 558 Z" fill="url(#goldGem)" filter="url(#emboss)"/>
        <g stroke="url(#goldGem)" stroke-width="14" stroke-linecap="round">
          <line x1="512" y1="336" x2="512" y2="386"/>
          <line x1="388" y1="388" x2="424" y2="424"/>
          <line x1="636" y1="388" x2="600" y2="424"/>
          <line x1="334" y1="508" x2="382" y2="508"/>
          <line x1="690" y1="508" x2="642" y2="508"/>
        </g>
        <path d="M346 592 Q430 564 512 592 T678 592" fill="none" stroke="url(#jade)" stroke-width="18" stroke-linecap="round" filter="url(#emboss)"/>
        <path d="M380 644 Q446 620 512 644 T644 644" fill="none" stroke="url(#jade)" stroke-width="14" stroke-linecap="round" opacity="0.85"/>
        """,
    ),
    (
        "achievement_breath_guru",
        "#6EE7CC",
        "#93C5FD",
        """
        <g fill="none" stroke-linecap="round" filter="url(#emboss)">
          <path d="M344 456 H576 C620 456, 646 426, 646 392 C646 356, 616 334, 582 334 C548 334, 526 358, 526 386" stroke="url(#jade)" stroke-width="24"/>
          <path d="M326 518 H644 C682 518, 704 544, 704 574 C704 606, 678 628, 646 628 C616 628, 594 608, 594 584" stroke="url(#goldGem)" stroke-width="22"/>
          <path d="M368 582 H524 C554 582, 574 604, 574 632 C574 658, 552 678, 524 678" stroke="url(#jade)" stroke-width="20" opacity="0.9"/>
        </g>
        """,
    ),
    (
        "achievement_journal_entry",
        "#E5B869",
        "#6EE7CC",
        """
        <rect x="382" y="346" width="212" height="296" rx="28" fill="url(#jade)" stroke="#E5B869" stroke-width="8" filter="url(#emboss)"/>
        <g stroke="#0E261F" stroke-width="14" stroke-linecap="round" opacity="0.55">
          <line x1="428" y1="424" x2="548" y2="424"/>
          <line x1="428" y1="482" x2="536" y2="482"/>
          <line x1="428" y1="540" x2="502" y2="540"/>
        </g>
        <path d="M652 384 L682 414 L548 548 L504 560 L516 516 Z" fill="url(#goldGem)" stroke="#FFF3CF" stroke-width="5" stroke-linejoin="round" filter="url(#emboss)"/>
        """,
    ),
    (
        "achievement_mastery_5",
        "#6EE7CC",
        "#E5B869",
        """
        <polygon points="512,326 558,444 684,452 586,532 618,656 512,586 406,656 438,532 340,452 466,444" fill="url(#jade)" stroke="#E5B869" stroke-width="10" stroke-linejoin="round" filter="url(#emboss)"/>
        <circle cx="512" cy="516" r="64" fill="url(#goldGem)" filter="url(#emboss)"/>
        """,
    ),
    (
        "achievement_zen",
        "#6EE7CC",
        "#F2CE88",
        """
        <path d="M512 340 C556 418, 568 492, 512 582 C456 492, 468 418, 512 340 Z" fill="url(#jade)" filter="url(#emboss)"/>
        <path d="M404 398 C454 446, 488 514, 502 596 C428 564, 384 494, 404 398 Z" fill="url(#jade)" opacity="0.90" filter="url(#emboss)"/>
        <path d="M620 398 C570 446, 536 514, 522 596 C596 564, 640 494, 620 398 Z" fill="url(#jade)" opacity="0.90" filter="url(#emboss)"/>
        <path d="M342 504 C412 518, 466 560, 502 620 C424 626, 362 580, 342 504 Z" fill="url(#goldGem)" opacity="0.92" filter="url(#emboss)"/>
        <path d="M682 504 C612 518, 558 560, 522 620 C600 626, 662 580, 682 504 Z" fill="url(#goldGem)" opacity="0.92" filter="url(#emboss)"/>
        <circle cx="512" cy="526" r="32" fill="#FFF7DC" opacity="0.9"/>
        """,
    ),
]


def medal_html(accent1: str, accent2: str, center_svg: str) -> str:
    petals = []
    for deg in range(0, 360, 20):
        petals.append(
            f'<path d="M512 206 C532 246, 532 284, 512 310 C492 284, 492 246, 512 206 Z" '
            f'fill="url(#petal)" stroke="#F4D392" stroke-width="2" transform="rotate({deg} 512 512)" opacity="0.88"/>'
        )
    petals_svg = "".join(petals)

    return f"""<!doctype html>
<html>
<head><meta charset="utf-8" />
<style>
  * {{ margin:0; padding:0; box-sizing:border-box; }}
  html, body {{ width:1024px; height:1024px; overflow:hidden; background:#141716; }}
</style></head>
<body>
<svg width="1024" height="1024" viewBox="0 0 1024 1024" xmlns="http://www.w3.org/2000/svg">
  <defs>
    <radialGradient id="bgGrad" cx="50%" cy="46%" r="58%">
      <stop offset="0%" stop-color="#1E2523"/>
      <stop offset="100%" stop-color="#0E1110"/>
    </radialGradient>
    <linearGradient id="obsidianRim" x1="15%" y1="10%" x2="85%" y2="90%">
      <stop offset="0%" stop-color="#343837"/>
      <stop offset="45%" stop-color="#191C1B"/>
      <stop offset="100%" stop-color="#0A0B0B"/>
    </linearGradient>
    <linearGradient id="goldBezel" x1="18%" y1="12%" x2="82%" y2="88%">
      <stop offset="0%" stop-color="#F6D896"/>
      <stop offset="38%" stop-color="#C89348"/>
      <stop offset="72%" stop-color="#8A5B25"/>
      <stop offset="100%" stop-color="#D7A75E"/>
    </linearGradient>
    <radialGradient id="innerField" cx="44%" cy="38%" r="60%">
      <stop offset="0%" stop-color="#22473E"/>
      <stop offset="65%" stop-color="#102520"/>
      <stop offset="100%" stop-color="#081411"/>
    </radialGradient>
    <radialGradient id="innerGlow" cx="50%" cy="48%" r="48%">
      <stop offset="0%" stop-color="{accent1}" stop-opacity="0.34"/>
      <stop offset="65%" stop-color="{accent2}" stop-opacity="0.10"/>
      <stop offset="100%" stop-color="#000000" stop-opacity="0"/>
    </radialGradient>
    <linearGradient id="petal" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#C96F4B"/>
      <stop offset="100%" stop-color="#7B3A23"/>
    </linearGradient>
    <linearGradient id="jade" x1="20%" y1="10%" x2="80%" y2="90%">
      <stop offset="0%" stop-color="#B9F9E9"/>
      <stop offset="48%" stop-color="{accent1}"/>
      <stop offset="100%" stop-color="#277D6B"/>
    </linearGradient>
    <linearGradient id="goldGem" x1="15%" y1="10%" x2="85%" y2="90%">
      <stop offset="0%" stop-color="#FFF0C4"/>
      <stop offset="45%" stop-color="{accent2}"/>
      <stop offset="100%" stop-color="#9B6622"/>
    </linearGradient>
    <linearGradient id="flameGem" x1="20%" y1="0%" x2="80%" y2="100%">
      <stop offset="0%" stop-color="#FFE0A6"/>
      <stop offset="45%" stop-color="#F28C52"/>
      <stop offset="100%" stop-color="#A63F20"/>
    </linearGradient>
    <filter id="drop" x="-20%" y="-20%" width="140%" height="140%">
      <feDropShadow dx="0" dy="22" stdDeviation="24" flood-color="#000000" flood-opacity="0.68"/>
    </filter>
    <filter id="emboss" x="-20%" y="-20%" width="140%" height="140%">
      <feDropShadow dx="0" dy="8" stdDeviation="10" flood-color="#000000" flood-opacity="0.55"/>
    </filter>
  </defs>

  <rect width="1024" height="1024" fill="url(#bgGrad)"/>

  <!-- Outer obsidian rim -->
  <circle cx="512" cy="512" r="418" fill="url(#obsidianRim)" filter="url(#drop)"/>
  <circle cx="512" cy="512" r="416" fill="none" stroke="rgba(255,255,255,0.14)" stroke-width="4"/>

  <!-- Brushed gold outer ring -->
  <circle cx="512" cy="512" r="362" fill="url(#goldBezel)"/>
  <circle cx="512" cy="512" r="334" fill="#171A19"/>

  <!-- Inner engraved lotus field -->
  <circle cx="512" cy="512" r="320" fill="url(#innerField)"/>
  <circle cx="512" cy="512" r="320" fill="url(#innerGlow)"/>
  <g>{petals_svg}</g>
  <circle cx="512" cy="512" r="224" fill="url(#innerField)" stroke="url(#goldBezel)" stroke-width="8"/>
  <circle cx="512" cy="512" r="218" fill="url(#innerGlow)"/>

  <!-- Center sculpted gem emblem -->
  <g>{center_svg}</g>

  <!-- Specular glass sheen across top-left -->
  <path d="M190 380 C250 180, 520 120, 720 210 C550 190, 320 245, 190 380 Z" fill="rgba(255,255,255,0.14)"/>
</svg>
</body>
</html>"""


def main() -> None:
    tmp = Path(tempfile.mkdtemp(prefix="yoga_medals_"))
    try:
        sheet_imgs = []
        for name, a1, a2, svg in MEDALS:
            html_file = tmp / f"{name}.html"
            png_file = tmp / f"{name}.png"
            html_file.write_text(medal_html(a1, a2, svg), encoding="utf-8")
            proc = subprocess.run([
                CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars",
                "--no-sandbox", "--force-device-scale-factor=1",
                "--window-size=1024,1024", f"--screenshot={png_file}", html_file.as_uri(),
            ], capture_output=True, text=True, check=False)
            if proc.returncode != 0 or not png_file.exists():
                raise RuntimeError(f"Chrome failed for {name}: {proc.stderr}")

            rgb_png = tmp / f"{name}_rgb.png"
            with Image.open(png_file) as im:
                im.convert("RGB").save(rgb_png, "PNG")
                sheet_imgs.append((name, im.convert("RGB").resize((290, 290), Image.Resampling.LANCZOS)))

            heic_out = ASSETS / f"{name}.imageset" / f"{name}.heic"
            subprocess.run([
                "/usr/bin/sips", "-s", "format", "heic", "-s", "formatOptions", "85",
                str(rgb_png), "--out", str(heic_out),
            ], check=True, stdout=subprocess.DEVNULL)
            print(f"OK {name}.heic ({heic_out.stat().st_size // 1024}KB)")

        # Add streak_14 reference to contact sheet
        ref_png = tmp / "ref.png"
        subprocess.run([
            "/usr/bin/sips", "-s", "format", "png",
            str(ASSETS / "achievement_streak_14.imageset/achievement_streak_14.heic"),
            "--out", str(ref_png),
        ], check=True, stdout=subprocess.DEVNULL)
        with Image.open(ref_png) as rim:
            sheet_imgs.append(("ref_streak_14", rim.convert("RGB").resize((290, 290), Image.Resampling.LANCZOS)))

        sheet = Image.new("RGB", (900, 900), (16, 18, 17))
        for idx, (_, im) in enumerate(sheet_imgs):
            sheet.paste(im, ((idx % 3) * 300 + 5, (idx // 3) * 300 + 5))
        sheet_out = Path("/Users/borisserzhanovich/.gemini/antigravity/brain/4bfc6c18-635d-48fb-b56b-8e9c463b1271/scratch/audit_check/new_3d_medals_sheet.png")
        sheet_out.parent.mkdir(parents=True, exist_ok=True)
        sheet.save(sheet_out, "PNG")
        print("OK contact sheet:", sheet_out)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


if __name__ == "__main__":
    main()
