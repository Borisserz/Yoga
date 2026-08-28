#!/usr/bin/env python3
"""Compose App Store screenshots: full-bleed real UI + caption. No device chrome (2.3.10)."""

from __future__ import annotations

import os
from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont

SRC = Path(
    "/Users/borisserzhanovich/.cursor/projects/Users-borisserzhanovich-projects-Yoga1/assets"
)
OUT_IPHONE = Path("/Users/borisserzhanovich/projects/Yoga1/docs/app-store-screenshots/iphone-6.9")
OUT_IPAD = Path("/Users/borisserzhanovich/projects/Yoga1/docs/app-store-screenshots/ipad-13")

IPHONE = (1320, 2868)
IPAD = (2064, 2752)

# SF Pro if present, else Helvetica Neue / system
FONT_BOLD = "/System/Library/Fonts/Supplemental/Arial Bold.ttf"
FONT_REG = "/System/Library/Fonts/Supplemental/Arial.ttf"
if not os.path.exists(FONT_BOLD):
    FONT_BOLD = "/Library/Fonts/Arial Bold.ttf"
if not os.path.exists(FONT_REG):
    FONT_REG = "/Library/Fonts/Arial.ttf"


def pick_font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    path = FONT_BOLD if bold else FONT_REG
    if os.path.exists(path):
        return ImageFont.truetype(path, size=size)
    return ImageFont.load_default()


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def vertical_gradient(size, top, bottom):
    w, h = size
    band = Image.new("RGB", (1, h))
    px = band.load()
    for y in range(h):
        px[0, y] = lerp(top, bottom, y / max(h - 1, 1))
    return band.resize((w, h), Image.Resampling.BILINEAR)


def radial_glow(size, color, cx, cy, radius, strength=0.55):
    # Tiny source + upscale blur — avoid huge per-pixel ellipses (segfault risk).
    sw, sh = max(64, size[0] // 8), max(64, size[1] // 8)
    overlay = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    draw = ImageDraw.Draw(overlay)
    sx, sy, sr = cx * sw / size[0], cy * sh / size[1], radius * sw / size[0]
    r, g, b = color
    steps = 12
    for i in range(steps, 0, -1):
        t = i / steps
        rr = sr * t
        a = int(255 * strength * (1 - t) ** 1.6)
        draw.ellipse((sx - rr, sy - rr, sx + rr, sy + rr), fill=(r, g, b, a))
    overlay = overlay.filter(ImageFilter.GaussianBlur(radius=8))
    return overlay.resize(size, Image.Resampling.BILINEAR)


def fit_width(img: Image.Image, tw: int, th: int) -> Image.Image:
    """Scale to width, then crop/pad height so the full UI (incl. tab bar) stays."""
    w, h = img.size
    scale = tw / w
    nw, nh = tw, int(round(h * scale))
    resized = img.resize((nw, nh), Image.Resampling.LANCZOS)
    if nh >= th:
        # keep top (status + content); crop a little bottom only if still too tall
        top = 0
        return resized.crop((0, top, tw, top + th))
    canvas = Image.new("RGB", (tw, th), (8, 8, 12))
    canvas.paste(resized, (0, (th - nh) // 2))
    return canvas


def rounded_shadow(ui: Image.Image, radius: int, shadow: int = 36) -> Image.Image:
    pad = shadow * 2
    canvas = Image.new("RGBA", (ui.width + pad, ui.height + pad), (0, 0, 0, 0))
    mask = Image.new("L", ui.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, ui.width - 1, ui.height - 1), radius=radius, fill=255)
    ui_rgba = ui.convert("RGBA")
    clipped = Image.new("RGBA", ui.size, (0, 0, 0, 0))
    clipped.paste(ui_rgba, (0, 0), mask)

    sh = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    sm = Image.new("L", ui.size, 0)
    ImageDraw.Draw(sm).rounded_rectangle((0, 0, ui.width - 1, ui.height - 1), radius=radius, fill=180)
    sh.paste((0, 0, 0, 180), (pad // 2, pad // 2 + 10), sm)
    sh = sh.filter(ImageFilter.GaussianBlur(shadow // 2))
    canvas = Image.alpha_composite(canvas, sh)
    canvas.paste(clipped, (pad // 2, pad // 2), clipped)
    return canvas


def wrap_text(draw, text, font, max_w):
    words = text.split()
    lines, cur = [], ""
    for w in words:
        trial = (cur + " " + w).strip()
        if draw.textlength(trial, font=font) <= max_w:
            cur = trial
        else:
            if cur:
                lines.append(cur)
            cur = w
    if cur:
        lines.append(cur)
    return lines


def compose(src_path: Path, out_path: Path, canvas_size, headline: str, sub: str, accent, top_rgb, bottom_rgb):
    W, H = canvas_size
    is_phone = W < 1600
    caption_h = int(H * (0.16 if is_phone else 0.15))
    side = int(W * (0.045 if is_phone else 0.055))
    bottom_m = int(H * (0.018 if is_phone else 0.028))
    ui_w = W - side * 2
    ui_h = H - caption_h - bottom_m

    ui = Image.open(src_path).convert("RGB")
    ui = ImageEnhance.Color(ui).enhance(1.08)
    ui = ImageEnhance.Contrast(ui).enhance(1.06)
    ui = fit_width(ui, ui_w, ui_h)

    bg = vertical_gradient((W, H), top_rgb, bottom_rgb).convert("RGBA")
    glow1 = radial_glow((W, H), accent, W // 2, int(H * 0.18), int(W * 0.7), 0.42)
    glow2 = radial_glow((W, H), accent, int(W * 0.15), int(H * 0.72), int(W * 0.45), 0.28)
    glow3 = radial_glow((W, H), (255, 255, 255), W // 2, int(H * 0.08), int(W * 0.35), 0.12)
    bg = Image.alpha_composite(bg, glow1)
    bg = Image.alpha_composite(bg, glow2)
    bg = Image.alpha_composite(bg, glow3)

    radius = 56 if is_phone else 28
    card = rounded_shadow(ui, radius=radius, shadow=42 if is_phone else 32)
    # scale card to fit ui slot
    max_card_w = ui_w + 84
    max_card_h = ui_h + 84
    cw, ch = card.size
    scale = min(max_card_w / cw, max_card_h / ch, 1.0)
    if scale < 1:
        card = card.resize((int(cw * scale), int(ch * scale)), Image.Resampling.LANCZOS)
    cx = (W - card.width) // 2
    cy = caption_h + (H - caption_h - bottom_m - card.height) // 2 + 8
    bg.paste(card, (cx, cy), card)

    draw = ImageDraw.Draw(bg)
    title_size = 78 if is_phone else 72
    sub_size = 30 if is_phone else 30
    # shrink title until it fits one or two lines
    max_text = W - side * 2
    font_title = pick_font(title_size, bold=True)
    while draw.textlength(headline, font=font_title) > max_text * 1.85 and title_size > 54:
        title_size -= 4
        font_title = pick_font(title_size, bold=True)
    font_sub = pick_font(sub_size, bold=False)

    title_lines = wrap_text(draw, headline.upper(), font_title, max_text)
    y = int(H * (0.038 if is_phone else 0.038))
    for line in title_lines[:2]:
        tw = draw.textlength(line, font=font_title)
        x = (W - tw) / 2
        # glow
        for ox, oy in ((0, 2), (0, -1), (2, 0), (-2, 0)):
            draw.text((x + ox, y + oy), line, font=font_title, fill=(*accent, 90))
        draw.text((x, y), line, font=font_title, fill=(255, 255, 255, 255))
        y += title_size + 6

    sub_lines = wrap_text(draw, sub, font_sub, max_text)
    y += 6
    for line in sub_lines[:2]:
        tw = draw.textlength(line, font=font_sub)
        x = (W - tw) / 2
        draw.text((x, y), line, font=font_sub, fill=(220, 228, 235, 230))
        y += sub_size + 4

    # accent underline
    bar_w = int(W * 0.18)
    by = y + 10
    draw.rounded_rectangle(
        ((W - bar_w) / 2, by, (W + bar_w) / 2, by + 6),
        radius=3,
        fill=(*accent, 220),
    )

    out = bg.convert("RGB")
    assert out.size == canvas_size, (out.size, canvas_size)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out.save(out_path, "PNG", optimize=True)
    print(f"OK {out_path.name} {out.size[0]}x{out.size[1]}")


IPHONE_SHOTS = [
    (
        "Simulator_Screenshot_-_iPhone_17_Pro_-_2026-08-14_at_21.35.54-2ad7b9ac-388d-4f8d-a66a-0aa42d2282e2.png",
        "01-daily-flow.png",
        "Your daily flow",
        "A 10-minute practice, ready when you are",
        (0, 214, 214),
        (18, 8, 42),
        (4, 6, 12),
    ),
    (
        "Simulator_Screenshot_-_iPhone_17_Pro_-_2026-08-14_at_21.36.14-581b3676-181c-4810-8833-c62653096a83.png",
        "02-meditation.png",
        "Meditate & sleep",
        "Guided sessions for calm, focus, and rest",
        (168, 92, 255),
        (28, 10, 48),
        (4, 4, 12),
    ),
    (
        "Simulator_Screenshot_-_iPhone_17_Pro_-_2026-08-14_at_21.36.23-eb96cc75-f239-41bc-b940-21dd49d38ad9.png",
        "03-morning-intention.png",
        "Start with intention",
        "Short guided meditations. Real XP. Real habit.",
        (255, 120, 72),
        (42, 12, 18),
        (6, 4, 8),
    ),
    (
        "Simulator_Screenshot_-_iPhone_17_Pro_-_2026-08-14_at_21.36.32-365b83f9-b123-45e8-99eb-1871c10f0ec1.png",
        "04-breathing-coach.png",
        "Breathe on purpose",
        "Box, deep, and fire patterns with a live coach",
        (40, 220, 210),
        (8, 28, 48),
        (4, 8, 16),
    ),
    (
        "Simulator_Screenshot_-_iPhone_17_Pro_-_2026-08-14_at_21.36.51-10227ca8-f0da-491e-a488-9562a510eb2b.png",
        "05-yoga-journeys.png",
        "Journeys that stick",
        "14- and 30-day programs for flexibility, strength, calm",
        (255, 140, 60),
        (40, 16, 8),
        (6, 4, 6),
    ),
    (
        "Simulator_Screenshot_-_iPhone_17_Pro_-_2026-08-14_at_21.36.57-bbbff912-9091-4cb5-bda3-108e573634a0.png",
        "06-program-days.png",
        "One pose a day",
        "Unlock the next session as you complete the last",
        (255, 90, 40),
        (32, 10, 8),
        (6, 4, 8),
    ),
    (
        "Simulator_Screenshot_-_iPhone_17_Pro_-_2026-08-14_at_21.37.08-d7c5058c-dbaf-46e9-819a-1cd14ab9e74d.png",
        "07-practice-studio.png",
        "Practice studio",
        "AI guidance, filters, and 100+ poses in one place",
        (80, 255, 180),
        (6, 28, 24),
        (4, 8, 10),
    ),
    (
        "Simulator_Screenshot_-_iPhone_17_Pro_-_2026-08-14_at_21.37.25-8ae894ae-29cf-4a37-ae95-76b69ffb41ff.png",
        "08-pose-guide.png",
        "Camera coach",
        "On-device posture feedback. Video never leaves your phone.",
        (120, 90, 255),
        (16, 10, 48),
        (4, 4, 14),
    ),
]

IPAD_SHOTS = [
    (
        "Simulator_Screenshot_-_iPad_Air_13-inch__M3__-_2026-08-14_at_21.36.01-65529b0a-9e1d-4383-bfad-77a363a65325.png",
        "01-daily-flow.png",
        "Your daily flow",
        "A 10-minute practice on the big screen",
        (0, 214, 214),
        (18, 8, 42),
        (4, 6, 12),
    ),
    (
        "Simulator_Screenshot_-_iPad_Air_13-inch__M3__-_2026-08-14_at_21.36.15-fdb2b93d-a26f-4c56-a892-bb75d8c1a987.png",
        "02-meditation.png",
        "Find your calm",
        "Guided sessions for mornings, sleep, and stress",
        (168, 92, 255),
        (28, 10, 48),
        (4, 4, 12),
    ),
    (
        "Simulator_Screenshot_-_iPad_Air_13-inch__M3__-_2026-08-14_at_21.36.24-b99d8df1-af4a-4340-8c07-53e6ca190f1a.png",
        "03-grounding.png",
        "Ground in minutes",
        "A quick practice for anxious moments — plus XP",
        (255, 90, 140),
        (42, 8, 28),
        (8, 4, 10),
    ),
    (
        "Simulator_Screenshot_-_iPad_Air_13-inch__M3__-_2026-08-14_at_21.36.53-d57a3cf2-94f4-4eae-9e21-3ca221c69b57.png",
        "04-yoga-journeys.png",
        "Journeys that stick",
        "Structured programs from beginner to intermediate",
        (255, 140, 60),
        (40, 16, 8),
        (6, 4, 6),
    ),
    (
        "Simulator_Screenshot_-_iPad_Air_13-inch__M3__-_2026-08-14_at_21.37.00-74e4ee2e-4424-4582-987a-2c283fe3c178.png",
        "05-program-days.png",
        "Day-by-day progress",
        "Cobra, Downward Dog, and the path unlocked as you go",
        (255, 90, 40),
        (32, 10, 8),
        (6, 4, 8),
    ),
    (
        "Simulator_Screenshot_-_iPad_Air_13-inch__M3__-_2026-08-14_at_21.37.07-e7ca2fe5-73d3-49e3-a996-7fe59dae17fb.png",
        "06-practice-studio.png",
        "Studio on iPad",
        "Browse every pose. Practice with camera or a timer.",
        (80, 255, 180),
        (6, 28, 24),
        (4, 8, 10),
    ),
    (
        "Simulator_Screenshot_-_iPad_Air_13-inch__M3__-_2026-08-14_at_21.37.28-8f37511d-b4cc-45a2-9d1c-b7205ddca617.png",
        "07-camera-coach.png",
        "Camera coach",
        "Live posture cues — processed on device, never uploaded",
        (40, 255, 140),
        (8, 32, 22),
        (4, 8, 10),
    ),
]


def main():
    # archive old mockup set so we don't mix styles
    for folder in (OUT_IPHONE, OUT_IPAD):
        folder.mkdir(parents=True, exist_ok=True)
        for p in folder.glob("*.png"):
            p.unlink()

    for src, name, h, s, acc, top, bot in IPHONE_SHOTS:
        compose(SRC / src, OUT_IPHONE / name, IPHONE, h, s, acc, top, bot)
    for src, name, h, s, acc, top, bot in IPAD_SHOTS:
        compose(SRC / src, OUT_IPAD / name, IPAD, h, s, acc, top, bot)
    print(f"iPhone {len(IPHONE_SHOTS)} → {OUT_IPHONE}")
    print(f"iPad {len(IPAD_SHOTS)} → {OUT_IPAD}")


if __name__ == "__main__":
    main()
