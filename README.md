<p align="center">
  <img src="./assets/readme/hero.svg" width="100%" alt="Yoga Coach and relax: daily yoga, breath, and calm on your iPhone">
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Swift-5.9+-F05138?logo=swift&logoColor=white" alt="Swift 5.9+">
  <img src="https://img.shields.io/badge/iOS-18.6+-000000?logo=apple&logoColor=white" alt="iOS 18.6+">
  <img src="https://img.shields.io/badge/UI-SwiftUI-2EC4B6?logo=swift&logoColor=white" alt="SwiftUI">
  <img src="https://img.shields.io/badge/App%20Store-Coming%20soon-8B949E" alt="App Store coming soon">
</p>

<p align="center">
  <strong>Yoga Coach &amp; relax</strong> is a free iOS yoga companion for home practice.<br>
  Adaptive daily flows, on-device camera pose guidance, meditation, breathing, and a quiet progress loop.
</p>

---

## Screens

Real App Store marketing frames from `docs/app-store-screenshots/iphone-6.9/`.

<p align="center">
  <img src="./docs/app-store-screenshots/iphone-6.9/01-find-your-flow.png" width="220" alt="Today: Find Your Flow daily practice plan">
  &nbsp;
  <img src="./docs/app-store-screenshots/iphone-6.9/02-smart-ai-coach.png" width="220" alt="Smart AI Coach: on-device posture feedback">
  &nbsp;
  <img src="./docs/app-store-screenshots/iphone-6.9/06-practice-studio.png" width="220" alt="Practice Studio: pose library and guided holds">
</p>

<details>
<summary>More screens (meditation, programs, breathing, progress, quests)</summary>

<p align="center">
  <img src="./docs/app-store-screenshots/iphone-6.9/03-challenges-plans.png" width="180" alt="Programs and challenges">
  &nbsp;
  <img src="./docs/app-store-screenshots/iphone-6.9/04-meditate-sleep.png" width="180" alt="Meditation and sleep">
  &nbsp;
  <img src="./docs/app-store-screenshots/iphone-6.9/09-breathing-coach.png" width="180" alt="Breathing coach">
  &nbsp;
  <img src="./docs/app-store-screenshots/iphone-6.9/07-progress-journal.png" width="180" alt="Progress journal">
</p>

<p align="center">
  <img src="./docs/app-store-screenshots/iphone-6.9/05-quests-rewards.png" width="180" alt="Quests and rewards">
  &nbsp;
  <img src="./docs/app-store-screenshots/iphone-6.9/08-asana-directory.png" width="180" alt="Asana directory">
  &nbsp;
  <img src="./docs/app-store-screenshots/iphone-6.9/10-custom-difficulty.png" width="180" alt="Custom difficulty and profile">
</p>

</details>

---

<p align="center">
  <img src="./assets/readme/features.svg" width="100%" alt="Inside the app: Today, Programs, Practice Studio, AI camera coach, Meditation, Breathing, Progress, Quests">
</p>

## What it does

Open the app, finish a short onboarding, and start **Today’s** adaptive practice. From there you can deepen into poses, programs, breath work, or meditation without a subscription wall.

| Area | What you get |
|------|----------------|
| Today | Adaptive daily flow matched to level, focus, and available time |
| Programs | Multi-day plans for flexibility, strength, and calm |
| Practice Studio | Pose library with guided holds and step-by-step cues |
| AI camera coach | On-device Vision pose feedback (video is not saved or uploaded) |
| Meditation | Guided sessions for focus, calm, and sleep |
| Breathing | Box, deep, and fire patterns with haptics and ambient audio |
| Progress | History, streaks, journal, weekly activity |
| Quests | Challenges, badges, and soft habit loops |

Optional Apple Health write for mindful minutes. English and Russian via String Catalog.

## Stack

| Layer | Choice |
|-------|--------|
| UI | SwiftUI, `@Observable` |
| Persistence | SwiftData (courses) + local progress storage |
| Pose coach | Apple Vision (`VNHumanBodyPoseObservation`) |
| Backend | Firebase Auth, Firestore (optional sync / leaderboard) |
| Ops | Crashlytics, Analytics, Remote Config |
| Health | HealthKit mindful minutes / yoga workouts |

Bundle ID: `com.borisdev.Yoga` · Version `1.0` · Deployment target **iOS 18.6**

## Build it

1. Clone this repo and open `Yoga1.xcodeproj` in **Xcode 16+**.
2. Select the `Yoga1` scheme and an iOS 18.6+ simulator or device.
3. Add your own `GoogleService-Info.plist` if you want Firebase features (the file is gitignored for new copies; do not commit secrets).
4. Build and run.

The camera coach needs a physical device. On Simulator, use standard (non-camera) practice for the hold timer.

```bash
git clone https://github.com/Borisserz/Yoga.git
cd Yoga
open Yoga1.xcodeproj
```

## Docs

| Doc | Purpose |
|-----|---------|
| [App Store copy (EN)](docs/ASC_ASO_COPY_EN.md) | ASC name, subtitle, description, keywords, review notes |
| [Screenshot upload guide](docs/app-store-screenshots/README.md) | iPhone 6.9" and iPad 13" sizes and file order |
| [Archive → ASC](docs/ARCHIVE_APP_STORE.md) | Xcode archive and export notes |
| [Support](https://borisserz.github.io/workouttracker-privacy/Support%20-%20Yoga.html) | Support page |
| [Privacy](https://borisserz.github.io/workouttracker-privacy/Privacy%20Policy%20-%20Yoga.html) | Privacy policy |

App Store listing is in progress (Apple ID `6795662863`). No public store badge yet.

## Architecture notes

- `AppState` is the `@Observable` source of truth for progress.
- `YogaLibrary` holds static poses, breathing patterns, and quests.
- `YogaPoseAnalyzer` plugs per-pose algorithms (Tree, Warrior, Plank, Cobra, and more).
- Static UI strings live in `Yoga1/Localizable.xcstrings`; dynamic strings use `L(_:_:)`.

Unit coverage for geometry helpers and pose algorithms lives under `Yoga1Tests/`.

## License

All rights reserved © 2026 Boris Serzhanovich.

Source is published for portfolio and review. Redistribution or App Store republication without permission is not allowed.
