# App Store Screenshots & Marketing Banners — Yoga Coach & relax v2.0

Guideline **2.3.10-safe** full-resolution App Store marketing kit rendered from **real iOS/iPadOS 26.3 Simulator captures** (`iPhone 17 Pro Max` and `iPad Pro 13-inch M5`) in **Editorial Asymmetric + Floating Glass Callouts** style, paired with the **Terracotta Zen** App Icon (`AppIcon.appiconset`).

- **Zero tilted mockups, zero fake/non-Apple bezels, zero mascots** (all 40 screenshots + 18 banners + 3 AppIcons validated as `RGB` without alpha channel).
- **Primary ASO copy:** [EN-US (`docs/ASC_ASO_COPY_EN.md`)](../ASC_ASO_COPY_EN.md) · [RU (`docs/ASC_ASO_COPY_RU.md`)](../ASC_ASO_COPY_RU.md)

---

## Folder Structure

```text
docs/app-store-screenshots/
├── en/
│   ├── iphone-6.9/   # 10 PNGs · 1320 × 2868 · RGB (App Store EN-US)
│   └── ipad-13/      # 10 PNGs · 2064 × 2752 · RGB (App Store EN-US)
├── ru/
│   ├── iphone-6.9/   # 10 PNGs · 1320 × 2868 · RGB (App Store RU)
│   └── ipad-13/      # 10 PNGs · 2064 × 2752 · RGB (App Store RU)
├── banners/
│   ├── en/           # Header (5244×2950, 3840×1646, 1920×1080, 2560×1080), Search (3840×2560, 1920×1280, 1200×628, 1080×1920, 3-up)
│   └── ru/           # RU Header, Search & In-App Event banners
├── iphone-6.9/       # Synced mirror of en/iphone-6.9/ (for README & direct links)
├── ipad-13/          # Synced mirror of en/ipad-13/
└── render_appstore_kit.py
```

---

## Upload Order (App Store Connect)

Upload all 10 PNGs in numbered order for **both English (U.S.) and Russian** under **6.9" Display** (`1320×2868`) and **13" Display** (`2064×2752`):

1. `01-daily-flow.png` — Adaptive Daily Flow (`Today`)
2. `02-living-sanctuary.png` — **Growing 6-Stage Living Tree & Sanctuary** (`Sanctuary`)
3. `03-ai-camera-coach.png` — On-Device AI Pose Guide & Camera Coach
4. `04-flow-builder.png` — Smart Practice Builder + 7-Petal Balance Lotus
5. `05-breathing-coach.png` — Guided Breathing Coach & Blooming Lotus Sphere
6. `06-meditation-calm.png` — 15 Guided Meditations & Sleep Soundscapes
7. `07-yoga-journeys.png` — Multi-Day Yoga Programs & Journeys
8. `08-practice-studio.png` — 32-Pose Practice Studio (Voiced Step by Step)
9. `09-progress-heatmap.png` — Weekly Consistency Chart & 7-Zone Balance Lotus Heatmap
10. `10-trophy-vault.png` — 3D Trophy Vault (18 Sculpted Medals)

> **Search Conversion Strategy:** Screenshots #1–#3 are visible directly in App Store Search results. #1 shows the instant daily flow, #2 highlights the signature 6-stage growing Living Sanctuary tree/garden, and #3 showcases the private on-device AI posture coach.

---

## Header & Search Banners (`banners/en/` & `banners/ru/`)

| Asset | Dimensions | Usage |
|---|---|---|
| `header-banner-5244x2950.png` | `5244 × 2950` (16:9) | **App Store Connect Header** & Search Results (primary 5K) |
| `header-banner-wide-3840x1646.png` | `3840 × 1646` (21:9) | **App Store Connect Header** (4K ultrawide) |
| `search-banner-3840x2560.png` | `3840 × 2560` (3:2) | **App Store Connect Search Results** (primary 4K 3:2) |
| `search-banner-1920x1280.png` | `1920 × 1280` (3:2) | **App Store Connect Search Results** (HD 3:2) |
| `header-banner-1920x1080.png` | `1920 × 1080` (16:9) | App Store In-App Event Card, Feature Header, Landing Hero |
| `header-banner-wide-2560x1080.png` | `2560 × 1080` (21:9) | Wide Editorial Header, Social/GitHub/Promo Banner |
| `search-banner-1200x628.png` | `1200 × 628` | Apple Search Ads / Social Search Card |
| `search-event-details-1080x1920.png` | `1080 × 1920` (9:16) | App Store In-App Event Details / Vertical Search Promo |
| `search-results-3up-preview.png` | `1320 × 1760` | Visual QA preview of Search Results trio (#1–#3) |

---

## Regenerate End-to-End

1. Capture fresh localized raw screenshots from `iPhone 17 Pro Max` & `iPad Pro 13-inch (M5)` Simulators:
   ```bash
   python3 scripts/capture_appstore_raw.py iphone-6.9 ipad-13
   ```
2. Render all 40 App Store screenshots + 10 Header/Search banners (`RGB` PNGs):
   ```bash
   python3 docs/app-store-screenshots/render_appstore_kit.py
   ```
