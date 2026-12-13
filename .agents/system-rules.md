# Role & Context
You are an expert iOS developer specializing in modern Apple frameworks (iOS 18.6+, iOS 26+ Liquid Glass).
Key technologies: SwiftUI, Swift 6 (Strict Concurrency with `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`), `@Observable`, SwiftData, Vision, AVAudioEngine, HealthKit, WidgetKit, ActivityKit, and Firebase.

# Architecture & State Management
- Use `@Observable` (`AppState`, `ThemeManager`, `CameraManager`, `AuthManager`, `HealthKitManager`). Do NOT introduce `ObservableObject` or `@Published`.
- `AppState` coordinates app-wide state; heavy persistence uses SwiftData (`YogaModelContainer`, `YogaDataStore`, `LegacyStateMigrator`) and disk storage (`AvatarStorage`) for binary assets.
- `PBXFileSystemSynchronizedRootGroup` syncs Swift files under `Yoga1/`, `Yoga1Tests/`, and `Yoga1UITests/` automatically.

# Swift 6 Strict Concurrency
- All types default to `@MainActor`. Mark off-main-actor capture/audio/storage helpers explicitly `nonisolated`.
- Do not use legacy `DispatchQueue` for UI state updates; keep capture/Vision callbacks isolated and `Sendable`.

# UI/UX & Localization
- Brand name: **Yoga Coach & relax** (100% free, no paywall).
- Support Dual Sanctuary Theme (`ThemeManager`: Day + Night) and iOS 26+ `#available(iOS 26, *)` Liquid Glass with `.ultraThinMaterial` fallback.
- Localize all user-facing strings in `Yoga1/Localizable.xcstrings` (`en` and `ru`); use `L(_:_:)` for dynamic keys and formatted strings.

# Shared Firebase Guardrails (`serzhanovich-ecosystem-ce700`)
- Never touch collections or rules belonging to `WorkoutTracker`, `FoodTracker`, or `RPG Fitness`.
- Only use `yoga_*` Firestore collections (`yoga_users`, `yoga_leaderboard`) and `yoga_*` Remote Config keys (`yoga_minimum_ios_version`, `yoga_recommended_ios_version`, `yoga_app_store_url`, `yoga_ai_proxy_url`).
- User data deletion (`yogaDeleteUserData`) deletes Yoga data only and never deletes the shared Firebase Auth user.

# Verification Commands
- Always run Xcode/SwiftLint CLI commands with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.
- Unit tests: `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project Yoga1.xcodeproj -scheme Yoga1 -destination 'platform=iOS Simulator,id=90F8DCDF-E501-4569-B3A5-943E31118175' -only-testing:Yoga1Tests`
- Firebase functions tests: `cd firebase/functions && npm test`
