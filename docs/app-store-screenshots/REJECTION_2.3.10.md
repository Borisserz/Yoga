# Rejection 2.3.10 — Accurate Metadata (screenshots)

**App:** Yoga Coach & relax (Yoga1)  
**Guideline:** 2.3.10 Accurate Metadata  
**Apple message (summary):** revise screenshots to remove non-iOS device images; screenshots must accurately reflect the app on supported iOS/iPadOS devices. May need Media Manager → View All Sizes.

**Status:** action plan only — not an approval prediction.

## Why rejected

Current marketing sets are promotional composites, not plain device captures:

| Set | Path | Size | Count |
|-----|------|------|-------|
| iPhone 6.9" | `docs/app-store-screenshots/iphone-6.9/` | 1320×2868 | 10 |
| iPad 13" | `docs/app-store-screenshots/ipad-13/` | 2064×2752 | 9 |

**Spot-check (visual):**

- `iphone-6.9/01-find-your-flow.png` — tilted phone mockup + 3D mascot on cloud; thin generic bezel; marketing headline outside the UI.
- `iphone-6.9/02-smart-ai-coach.png` — same pattern: tilted generic phone + floating 3D robot mascot.
- `ipad-13/01-smart-ai-coach.png` — tilted generic tablet frame + mascot; not a clear Apple iPad bezel.

Apple treats such frames as **non-iOS / generic device images** under 2.3.10, even if the UI inside is real.

## Safest fix (pick one)

### Option A — safest (recommended)

**Real Simulator or device screenshots** of the actual app UI:

- No phone/tablet mockup chrome at all, **or**
- Only unmistakable Apple iPhone / iPad bezels (straight-on, not tilted 3D props).
- No Android frames, no generic “all-screen” mockups, no floating device-in-scene composites.
- 3D mascots and big marketing headlines are risky if they sit *around* a fake device; safer to put marketing text as overlay on **full-bleed UI** (Option B).

Capture at required sizes (or export and scale carefully to ASC specs):

- iPhone: **6.9"** (primary) — current files are 1320×2868
- iPad (if iPad supported): **13"** — current files are 2064×2752

### Option B — marketing-friendly, still usually accepted

**Full-bleed UI** filling the entire screenshot canvas:

- Real app screens edge-to-edge.
- Optional short marketing title/subtitle as text overlay.
- **No device frame / chrome / tilted mockup.**
- Avoid composing the UI inside a fake phone/tablet.

### Option C — framed (only if carefully done)

If you keep a device frame:

- Must look like a real **iPhone** or **iPad** (recognizable Apple bezels).
- Prefer flat, front-facing, no dramatic 3D tilt.
- Prefer no overlapping mascots that make the frame look like a product render.

**Avoid:** tilted generic bezels + mascots (current style) — that is what triggered 2.3.10.

## New binary needed?

**Usually NO** — this is metadata/screenshots only.

- Replace screenshots in App Store Connect.
- Resubmit for review (same build is fine unless Apple also cited binary issues).
- Upload a new binary only if you have other code/privacy/IAP fixes in the same rejection letter.

## App Store Connect steps

1. Open **App Store Connect** → app → version that was rejected.
2. **Screenshots:** replace iPhone 6.9" and iPad 13" sets (and any other sizes Media Manager shows as required).
3. If Apple mentioned **Media Manager → View All Sizes**: open Media Manager, check every required size/localization, replace any leftover promotional composites.
4. Save.
5. **Resolution Center** (optional short reply in Russian or English), e.g.:

   > We removed promotional device mockups and replaced all App Store screenshots with captures that show the actual app UI on supported iOS/iPadOS devices (no non-iOS/generic frames). Same binary; metadata-only update.

6. **Submit for Review** again.

## Checklist before resubmit

- [ ] No tilted/generic phone or tablet mockups in any locale
- [ ] iPhone 6.9" set replaced end-to-end
- [ ] iPad 13" set replaced if iPad is supported
- [ ] Media Manager → View All Sizes reviewed for leftover old assets
- [ ] Optional reply in Resolution Center
- [ ] Resubmit (no new binary unless other issues)

## Related guideline note

Skill `app-store-review`: Guideline **2.3** — screenshots must show the actual app UI; text overlays/frames are allowed only if they do not misrepresent the interface or look like non-Apple devices.
