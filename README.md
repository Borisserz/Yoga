<p align="center">
  <img src="docs/app-store-screenshots/banners/en/header-banner-wide-2560x1080.png" alt="Yoga Coach &amp; Relax — Daily Yoga, On-Device AI Pose Coach, and Living Sanctuary" width="100%">
</p>

<div align="center">
  <br>
  <img src="Yoga1/Assets.xcassets/AppIcon.appiconset/AppIcon.png" alt="Yoga Coach &amp; Relax App Icon — Terracotta Zen" width="108">
  <h1>Yoga Coach &amp; Relax</h1>
  <p><strong>Adaptive Yoga, On-Device AI Pose Coach &amp; Living Sanctuary for iPhone &amp; iPad</strong></p>
  <p>
    32 poses with on-device Apple Vision · Living Sanctuary 6-stage garden · Smart Flow Builder &amp; 7-zone Balance Lotus · 15 meditations &amp; 6 breathing patterns · Widgets &amp; Live Activities · Free, no subscriptions
  </p>
  <p>
    <a href="https://apps.apple.com/us/app/yoga-coach-relax/id6795662863"><strong>App Store</strong></a>
    &nbsp;·&nbsp;
    <a href="https://github.com/Borisserz/WorkoutTracker">WorkoutTracker</a>
    &nbsp;·&nbsp;
    <a href="https://github.com/Borisserz/FoodTracker">FoodTracker</a>
    &nbsp;·&nbsp;
    <a href="https://github.com/Borisserz/rpg-fitness">FitRPG</a>
    &nbsp;·&nbsp;
    <a href="https://borisserz.github.io/workouttracker-privacy/Privacy%20Policy%20-%20Yoga.html">Privacy Policy</a>
    &nbsp;·&nbsp;
    <a href="https://borisserz.github.io/workouttracker-privacy/Support%20-%20Yoga.html">Support</a>
    &nbsp;·&nbsp;
    <a href="https://apps.apple.com/us/developer/barys-serzhanovich/id6774895109">More Apps</a>
  </p>
  <p>
    <code>iPhone &amp; iPad</code> &nbsp;·&nbsp;
    <code>iOS 18.6+</code> &nbsp;·&nbsp;
    <code>SwiftUI</code> &nbsp;·&nbsp;
    <code>Apple Vision (On-Device)</code> &nbsp;·&nbsp;
    <code>SwiftData</code> &nbsp;·&nbsp;
    <code>WidgetKit + Live Activities</code> &nbsp;·&nbsp;
    <code>HealthKit</code> &nbsp;·&nbsp;
    <code>Firebase Functions + App Check</code>
  </p>
</div>

---

## App Store Visual Showcase (v2.0)

<table>
  <tr>
    <td align="center" width="20%">
      <img src="docs/app-store-screenshots/en/iphone-6.9/01-daily-flow.png" alt="01 Adaptive Daily Flow" width="100%">
      <br><sub><b>01 · Adaptive Daily Flow</b></sub>
    </td>
    <td align="center" width="20%">
      <img src="docs/app-store-screenshots/en/iphone-6.9/02-living-sanctuary.png" alt="02 Living Sanctuary" width="100%">
      <br><sub><b>02 · Living Sanctuary</b></sub>
    </td>
    <td align="center" width="20%">
      <img src="docs/app-store-screenshots/en/iphone-6.9/03-ai-camera-coach.png" alt="03 On-Device AI Coach" width="100%">
      <br><sub><b>03 · On-Device AI Coach</b></sub>
    </td>
    <td align="center" width="20%">
      <img src="docs/app-store-screenshots/en/iphone-6.9/04-flow-builder.png" alt="04 Smart Flow Builder" width="100%">
      <br><sub><b>04 · Smart Flow Builder</b></sub>
    </td>
    <td align="center" width="20%">
      <img src="docs/app-store-screenshots/en/iphone-6.9/05-breathing-coach.png" alt="05 Breathing Coach" width="100%">
      <br><sub><b>05 · Breathing Coach</b></sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="20%">
      <img src="docs/app-store-screenshots/en/iphone-6.9/06-meditation-calm.png" alt="06 Meditation &amp; Sound" width="100%">
      <br><sub><b>06 · Meditation &amp; Sound</b></sub>
    </td>
    <td align="center" width="20%">
      <img src="docs/app-store-screenshots/en/iphone-6.9/07-yoga-journeys.png" alt="07 Yoga Journeys" width="100%">
      <br><sub><b>07 · Yoga Journeys</b></sub>
    </td>
    <td align="center" width="20%">
      <img src="docs/app-store-screenshots/en/iphone-6.9/08-practice-studio.png" alt="08 32-Pose Studio" width="100%">
      <br><sub><b>08 · 32-Pose Studio</b></sub>
    </td>
    <td align="center" width="20%">
      <img src="docs/app-store-screenshots/en/iphone-6.9/09-progress-heatmap.png" alt="09 Balance Heatmap" width="100%">
      <br><sub><b>09 · Balance Heatmap</b></sub>
    </td>
    <td align="center" width="20%">
      <img src="docs/app-store-screenshots/en/iphone-6.9/10-trophy-vault.png" alt="10 3D Trophy Vault" width="100%">
      <br><sub><b>10 · 3D Trophy Vault</b></sub>
    </td>
  </tr>
</table>

<p align="center">
  <em>App Store Search &amp; Featuring promotional artwork — v2.0 Dual Sanctuary editorial direction:</em>
</p>
<p align="center">
  <img src="docs/app-store-screenshots/banners/en/search-banner-1200x628.png" alt="Yoga Coach &amp; Relax App Store Search Banner" width="72%">
</p>

---

## Core Capabilities

| Module | What Yoga Coach Does | Key Components |
| :--- | :--- | :--- |
| **On-Device AI Pose Coach** | Real-time Apple Vision (`VNHumanBodyPoseObservation`) form guidance across 32 yoga poses with isotropic aspect-aware geometry, bilateral confidence tracking, rotation-aware iPhone/iPad support, voice cues, and opt-in hands-free palm gesture — video never leaves your device. | [`AICameraSessionView`](Yoga1/AI/AICameraSessionView.swift), [`CameraManager`](Yoga1/AI/CameraManager.swift), [`YogaPoseAnalyzer`](Yoga1/AI/YogaPoseAnalyzer.swift) |
| **Living Sanctuary &amp; Adaptive Today** | 6-stage evolving botanical garden fueled by consistent practice, adaptive daily flows tuned to level and focus, interactive 7-zone Balance Lotus body map, and Smart Practice Builder with custom sequence assembly. | [`SanctuaryView`](Yoga1/Views/Sanctuary/SanctuaryView.swift), [`PracticeBuilderView`](Yoga1/Views/Builder/PracticeBuilderView.swift), [`YogaBodyMapView`](Yoga1/Views/Components/YogaBodyMapView.swift) |
| **Meditation, Breathwork &amp; Audio Engine** | 15 meditations (12 guided voiced + 3 open-timer), 6 breathing patterns (*Box, Deep, Fire, Relax 4-7-8, Coherent, Alternate Nostril*) with blooming lotus sphere haptics, and 6 bundled ambient soundscapes powered by low-latency `AVAudioEngine`. | [`MeditationPlayerView`](Yoga1/Views/Meditation/MeditationPlayerView.swift), [`BreathCoachView`](Yoga1/Views/Features/BreathCoachView.swift), [`YogaAudioEngine`](Yoga1/Audio/YogaAudioEngine.swift) |
| **Journeys, 32-Pose Studio &amp; Trophy Vault** | Structured multi-day yoga programs, step-by-step Practice Studio with watercolor pose frames, weekly consistency heatmap, reflection journal, 18 sculpted 3D medals, and optional Community Leaderboard with moderation controls. | [`SessionStudioView`](Yoga1/Views/Yoga/SessionStudioView.swift), [`TrophyVaultView`](Yoga1/Views/Sanctuary/TrophyVaultView.swift), [`LeaderboardView`](Yoga1/Views/Features/LeaderboardView.swift) |
| **Widgets, Live Activities &amp; Apple Health** | Home Screen Sanctuary progress widget, Lock Screen &amp; Dynamic Island active practice Live Activity, and optional Apple HealthKit mindful minutes &amp; yoga workout sync. | [`SanctuaryProgressWidget`](Yoga1Widgets/SanctuaryProgressWidget.swift), [`PracticeLiveActivityWidget`](Yoga1Widgets/PracticeLiveActivityWidget.swift), [`HealthKitManager`](Yoga1/Managers/HealthKitManager.swift) |
| **Optional Cloud AI Coach** | Personalized flow suggestions and reflection coaching gated behind an explicit App Store Guideline 5.1.2 consent sheet (OFF by default, revocable anytime in Profile → Cloud AI Privacy). | [`AIProxyService`](Yoga1/Services/AIProxyService.swift), [`yogaAiProxy`](firebase/functions/yogaAiProxy.js) |

> **RU:** Yoga Coach &amp; Relax — нативное iOS/iPadOS-приложение для ежедневной йоги, дыхания и медитации: AI-тренер поз на базе Apple Vision прямо на устройстве (32 позы, видео никуда не отправляется), растущий сад Living Sanctuary (6 стадий), конструктор практик, 15 медитаций, 6 дыхательных техник, виджеты, Live Activities и синхронизация с Apple Health. Бесплатно, без подписок.

---

## Architecture & Privacy by Design

```text
Yoga Coach & Relax (Universal iPhone & iPad, iOS 18.6+, SwiftUI / SwiftData)
├── Local Persistence     SwiftData (`YogaSchemaV1` + `YogaMigrationPlan`) + App Group (`group.com.borisdev.Yoga`)
├── On-Device Frameworks  Apple Vision (`VNHumanBodyPoseObservation`), AVFoundation / `AVAudioEngine`, CoreMotion, HealthKit, WidgetKit, ActivityKit
├── Auth & Telemetry      Firebase Auth (Apple / Google / Anonymous), Firebase App Check (`App Attest`), Crashlytics, Remote Config
└── Cloud Functions Proxy `yogaAiProxy` · `yogaDeleteUserData` (`firebase/functions/`)
        ├── Verified by   Firebase Auth ID Token + App Check + Keychain `X-Device-Install-ID` + rate limits
        └── Security      Strict Firestore Security Rules (`firebase/firestore.rules`) & leaderboard query bounds
```

- **On-Device Camera Privacy:** Pose detection runs 100% locally via Apple Vision; camera frames are never recorded, stored, or uploaded.
- **Explicit Cloud AI Consent (Guideline 5.1.2):** Optional cloud AI features are OFF by default until the user opts in via `AIConsentSheet` disclosing OpenRouter via Google Firebase.
- **Apple HealthKit Privacy:** Mindful minutes and yoga sessions sync locally on-device and are never shared with AI or third-party analytics.
- **One-Tap Account Deletion & Moderation:** [`yogaDeleteUserData`](firebase/functions/index.js) wipes Auth, Firestore profile, leaderboard, and local stores; leaderboard rows provide visible Hide/Report controls.
- **Full EN & RU Localization:** Native String Catalogs ([`Yoga1/Localizable.xcstrings`](Yoga1/Localizable.xcstrings) — 1,419 keys, [`Yoga1Widgets/Localizable.xcstrings`](Yoga1Widgets/Localizable.xcstrings) — 27 keys).

---

## App Store / ASC

| Item | Details |
| :--- | :--- |
| **App Store** | [Yoga Coach &amp; Relax](https://apps.apple.com/us/app/yoga-coach-relax/id6795662863) (`id6795662863`) |
| **Bundle ID** | `com.borisdev.Yoga` · Version `2.0` · Universal (`iPhone + iPad`) |
| **Categories** | Primary **Health &amp; Fitness** · Secondary **Lifestyle** |
| **Monetization** | Free · **No Subscriptions / No IAP** |
| **ASO &amp; Release Docs** | [`ASC_ASO_COPY_EN.md`](docs/ASC_ASO_COPY_EN.md) · [`ASC_ASO_COPY_RU.md`](docs/ASC_ASO_COPY_RU.md) · [`ARCHIVE_APP_STORE.md`](docs/ARCHIVE_APP_STORE.md) · [`app-store-screenshots/README.md`](docs/app-store-screenshots/README.md) |
| **Legal / Support** | [Privacy Policy](https://borisserz.github.io/workouttracker-privacy/Privacy%20Policy%20-%20Yoga.html) · [Support](https://borisserz.github.io/workouttracker-privacy/Support%20-%20Yoga.html) |

---

## Repository Layout

```text
.
├── Yoga1/                           # Native iPhone & iPad SwiftUI app (AI Coach, Audio, Sanctuary, HealthKit, Persistence)
├── Yoga1Widgets/                    # WidgetKit Home Screen widget & ActivityKit Live Activity
├── Yoga1Shared/                     # Shared App Group models & localization helpers
├── Yoga1Tests/                      # XCTest unit suite (175 tests: pose algorithms, camera, privacy, sync)
├── Yoga1UITests/                    # UI & App Store screenshot capture suite
├── firebase/                        # Cloud Functions v2 (`yogaAiProxy`, `yogaDeleteUserData`) & Firestore Security Rules
├── docs/                            # EN/RU App Store ASO copy, 6.9" & 13" screenshots, promotional banners, archive guide
├── scripts/                         # Asset generation, frame sync & App Store capture automation scripts
└── Yoga1/PrivacyInfo.xcprivacy      # iOS Privacy Manifest & Required Reason APIs
```

---

## Local Build & Verification

Requires **Xcode 16+** (verified with Xcode 26.3 / iOS 26.2 SDK) and **iOS 18.6+** deployment target. Physical device required for live Vision camera coach.

```bash
git clone https://github.com/Borisserz/Yoga.git
cd Yoga

# Verify Release iOS compilation
xcodebuild build \
  -project Yoga1.xcodeproj \
  -scheme Yoga1 \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  CODE_SIGNING_ALLOWED=NO

# Run iOS unit test suite (175/175)
xcodebuild test \
  -project Yoga1.xcodeproj \
  -scheme Yoga1 \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' \
  -only-testing:Yoga1Tests

# Run Firebase Cloud Functions tests (14/14)
cd firebase/functions && npm test
```

1. **Firebase Configuration:** Place your valid `GoogleService-Info.plist` locally before Archiving (new copies are gitignored; do not commit private credentials).
2. **Simulator + App Check:** `DEBUG` builds use the Firebase App Check debug provider. Register the console debug token in **Firebase Console → App Check → Manage debug tokens** to test `yogaAiProxy` and `yogaDeleteUserData` from Simulator.

---

## License

Copyright &copy; 2026 **Boris Serzhanovich**. All rights reserved.

This repository is published as a product &amp; engineering showcase. Source code, custom artwork, audio assets, UI design, and backend rules are proprietary — no public commercial use, redistribution, or derivative distribution without written permission.
