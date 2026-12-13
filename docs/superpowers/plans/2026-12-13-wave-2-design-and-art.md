# Yoga 2.0 — Wave 2 (Design System, Screens, Sanctuary & Art Pack) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the Dual Sanctuary `ThemeManager` (Day Warm Mineral/Linen + Night Deep Obsidian/Jade) with iOS 26 Liquid Glass, implement the 6-stage Living `Sanctuary` hub and 18-badge `3D Trophy Vault`, generate and bundle a cohesive Nano Banana art pack (V3 AppIcon, 6 Sanctuary stages, 10 new trophy badges, 4 program covers, refreshed studio hero, and 24 pose animation frames so 20/20 poses animate), and redesign all 5 main tabs to adapt seamlessly to Day & Night themes.

**Architecture:** New `Yoga1/DesignSystem/`, `Yoga1/Domain/`, and `Yoga1/Views/Sanctuary/` folders sync automatically via `PBXFileSystemSynchronizedRootGroup`. `ThemeManager` is `@MainActor @Observable` with `nonisolated deinit {}` and is injected into the SwiftUI environment from `YogaApp.swift`. All animations use native SwiftUI (`Canvas`, `TimelineView`, `MeshGradient`, `#available(iOS 26, *)` `.glassEffect()`) respecting `accessibilityReduceMotion` with zero third-party UI SDKs.

**Tech Stack:** Swift 6.0 (`SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` on `Yoga1`, `nonisolated` on test targets), SwiftUI (`internal import SwiftUI` for `SWIFT_UPCOMING_FEATURE_MEMBER_IMPORT_VISIBILITY = YES`), Swift Charts, SwiftData, iOS 18.6+ / iOS 26+ Liquid Glass, Nano Banana (`image-generator` subagent).

## Global Constraints

- Platform minimum: **iOS 18.6+**; progressive iOS **26+** Liquid Glass (`#available(iOS 26, *)`) with `.ultraThinMaterial` fallback.
- Swift **6.0** strict concurrency: **0 compiler errors**, **0 compiler warnings** across `Yoga1/`, `Yoga1Tests/`, `Yoga1UITests/`; add `nonisolated deinit {}` to every new `@MainActor @Observable` class instantiated in tests.
- Toolchain prefix: `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` for every `xcodebuild` and `swiftlint` command; Simulator UDID: `90F8DCDF-E501-4569-B3A5-943E31118175` (`iPhone 17 Pro`).
- Brand: **Yoga Coach & relax** (100% free, no paywall); localization `en` + `ru` in `Yoga1/Localizable.xcstrings`.
- Shared Firebase (`serzhanovich-ecosystem-ce700`): untouched in Wave 2.
- Code quality: **0 SwiftLint errors**; every new Swift view file under 300 lines; avoid force unwraps (`force_unwrapping`) and `.count == 0` (`empty_count`).

---

### Task 1: Dual Sanctuary `ThemeManager`, Palette Tokens, Typography & Liquid Glass Modifiers

**Files:**
- Create: `Yoga1/DesignSystem/SanctuaryTheme.swift`
- Create: `Yoga1/DesignSystem/SanctuaryTypography.swift`
- Create: `Yoga1/DesignSystem/SanctuaryGlass.swift`
- Modify: `Yoga1/Views/Components/AnimatedGradientBackground.swift`
- Modify: `Yoga1/Views/Components/LevelRing.swift`
- Modify: `Yoga1/Core/YogaApp.swift`
- Test: `Yoga1Tests/ThemeManagerTests.swift`

**Interfaces:**
- Produces:
  - `enum ThemeAppearanceMode: String, CaseIterable, Identifiable, Sendable` (`.auto`, `.day`, `.night`)
  - `struct SanctuaryPalette: Sendable` (`isDark`, `background`, `secondaryBackground`, `surface`, `elevatedSurface`, `primaryAccent`, `secondaryAccent`, `textPrimary`, `textSecondary`, `border`, `glassTint`, `glowA`, `glowB`, `glowC`)
  - `@MainActor @Observable final class ThemeManager` (`static let shared`, `init(defaults: UserDefaults = .standard)`, `appearanceMode`, `preferredColorScheme`, `palette(for colorScheme: ColorScheme) -> SanctuaryPalette`, `nonisolated deinit {}`)
  - `enum SanctuaryFont` (`serifDisplay`, `serifTitle`, `serifSubtitle`, `roundedTitle`, `roundedMetric`, `roundedBody`, `roundedCaption`)
  - `View.sanctuaryGlass(cornerRadius: CGFloat = 24, tint: Color? = nil)` and `SanctuaryBackdropView`

- [ ] **Step 1: Write the failing test in `Yoga1Tests/ThemeManagerTests.swift`**

```swift
import XCTest
import SwiftUI
@testable import Yoga1

final class ThemeManagerTests: XCTestCase {

    @MainActor
    func testAppearanceModePersistsAndMapsColorScheme() {
        let suiteName = "com.borisdev.Yoga.theme.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName) ?? .standard
        defer { UserDefaults.standard.removePersistentDomain(forName: suiteName) }

        let manager = ThemeManager(defaults: defaults)
        XCTAssertEqual(manager.appearanceMode, .auto)
        XCTAssertNil(manager.preferredColorScheme)

        manager.appearanceMode = .day
        XCTAssertEqual(manager.preferredColorScheme, .light)

        let reloaded = ThemeManager(defaults: defaults)
        XCTAssertEqual(reloaded.appearanceMode, .day)
        XCTAssertFalse(reloaded.palette(for: .dark).isDark)

        reloaded.appearanceMode = .night
        XCTAssertEqual(reloaded.preferredColorScheme, .dark)
        XCTAssertTrue(reloaded.palette(for: .light).isDark)
    }

    @MainActor
    func testAutoModeRespectsSystemColorScheme() {
        let suiteName = "com.borisdev.Yoga.theme.auto.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName) ?? .standard
        defer { UserDefaults.standard.removePersistentDomain(forName: suiteName) }

        let manager = ThemeManager(defaults: defaults)
        XCTAssertFalse(manager.palette(for: .light).isDark)
        XCTAssertTrue(manager.palette(for: .dark).isDark)
    }
}
```

- [ ] **Step 2: Run test to verify it fails**

Run:
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project Yoga1.xcodeproj -scheme Yoga1 -destination 'platform=iOS Simulator,id=90F8DCDF-E501-4569-B3A5-943E31118175' -only-testing:Yoga1Tests/ThemeManagerTests
```
Expected: FAIL with compile error (`cannot find 'ThemeManager' in scope`).

- [ ] **Step 3: Create `Yoga1/DesignSystem/SanctuaryTheme.swift`**

```swift
import Foundation
import Observation
internal import SwiftUI

enum ThemeAppearanceMode: String, CaseIterable, Identifiable, Sendable {
    case auto
    case day
    case night

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .auto: return "theme.mode.auto"
        case .day: return "theme.mode.day"
        case .night: return "theme.mode.night"
        }
    }
}

struct SanctuaryPalette: Sendable, Equatable {
    let isDark: Bool
    let background: Color
    let secondaryBackground: Color
    let surface: Color
    let elevatedSurface: Color
    let primaryAccent: Color
    let secondaryAccent: Color
    let textPrimary: Color
    let textSecondary: Color
    let border: Color
    let glassTint: Color
    let glowA: Color
    let glowB: Color
    let glowC: Color

    static let day = SanctuaryPalette(
        isDark: false,
        background: Color(hex: 0xF6F1E9),
        secondaryBackground: Color(hex: 0xEDE4D6),
        surface: Color(hex: 0xFFFDF9),
        elevatedSurface: Color(hex: 0xFBF6EE),
        primaryAccent: Color(hex: 0x4F7A65),
        secondaryAccent: Color(hex: 0xC96F4B),
        textPrimary: Color(hex: 0x1E2421),
        textSecondary: Color(hex: 0x5E665F),
        border: Color(hex: 0x1E2421).opacity(0.09),
        glassTint: Color(hex: 0x4F7A65).opacity(0.10),
        glowA: Color(hex: 0x4F7A65).opacity(0.22),
        glowB: Color(hex: 0xC96F4B).opacity(0.18),
        glowC: Color(hex: 0xD8C3A5).opacity(0.32)
    )

    static let night = SanctuaryPalette(
        isDark: true,
        background: Color(hex: 0x0C1110),
        secondaryBackground: Color(hex: 0x111917),
        surface: Color(hex: 0x151D1B),
        elevatedSurface: Color(hex: 0x1C2724),
        primaryAccent: Color(hex: 0x3DD6B5),
        secondaryAccent: Color(hex: 0xE5B869),
        textPrimary: Color(hex: 0xF4F7F5),
        textSecondary: Color(hex: 0x9FB0AA),
        border: Color.white.opacity(0.10),
        glassTint: Color(hex: 0x3DD6B5).opacity(0.12),
        glowA: Color(hex: 0x3DD6B5).opacity(0.26),
        glowB: Color(hex: 0xE5B869).opacity(0.18),
        glowC: Color(hex: 0x264D59).opacity(0.34)
    )
}

@MainActor
@Observable
final class ThemeManager {
    static let shared = ThemeManager()

    private static let storageKey = "yoga.theme.appearanceMode"
    private let defaults: UserDefaults

    var appearanceMode: ThemeAppearanceMode {
        didSet {
            defaults.set(appearanceMode.rawValue, forKey: Self.storageKey)
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let raw = defaults.string(forKey: Self.storageKey) ?? ThemeAppearanceMode.auto.rawValue
        self.appearanceMode = ThemeAppearanceMode(rawValue: raw) ?? .auto
    }

    nonisolated deinit {}

    var preferredColorScheme: ColorScheme? {
        switch appearanceMode {
        case .auto: return nil
        case .day: return .light
        case .night: return .dark
        }
    }

    func palette(for colorScheme: ColorScheme) -> SanctuaryPalette {
        switch appearanceMode {
        case .day: return .day
        case .night: return .night
        case .auto: return colorScheme == .dark ? .night : .day
        }
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}
```

- [ ] **Step 4: Create `Yoga1/DesignSystem/SanctuaryTypography.swift` and `Yoga1/DesignSystem/SanctuaryGlass.swift`**

`Yoga1/DesignSystem/SanctuaryTypography.swift`:
```swift
internal import SwiftUI

enum SanctuaryFont {
    static func serifDisplay(_ size: CGFloat = 30) -> Font {
        .system(size: size, weight: .bold, design: .serif)
    }

    static func serifTitle(_ size: CGFloat = 22) -> Font {
        .system(size: size, weight: .semibold, design: .serif)
    }

    static func serifSubtitle(_ size: CGFloat = 15) -> Font {
        .system(size: size, weight: .medium, design: .serif)
    }

    static func roundedTitle(_ size: CGFloat = 18) -> Font {
        .system(size: size, weight: .bold, design: .rounded)
    }

    static func roundedMetric(_ size: CGFloat = 20) -> Font {
        .system(size: size, weight: .bold, design: .rounded).monospacedDigit()
    }

    static func roundedBody(_ size: CGFloat = 14) -> Font {
        .system(size: size, weight: .medium, design: .rounded)
    }

    static func roundedCaption(_ size: CGFloat = 11) -> Font {
        .system(size: size, weight: .bold, design: .rounded)
    }
}
```

`Yoga1/DesignSystem/SanctuaryGlass.swift`:
```swift
internal import SwiftUI

struct SanctuaryGlassModifier: ViewModifier {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let cornerRadius: CGFloat
    let tint: Color?

    func body(content: Content) -> some View {
        let palette = themeManager.palette(for: colorScheme)
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let appliedTint = tint ?? palette.glassTint

        if #available(iOS 26, *) {
            content
                .background(palette.surface.opacity(palette.isDark ? 0.52 : 0.72), in: shape)
                .glassEffect(.regular.tint(appliedTint), in: shape)
                .overlay(
                    shape.strokeBorder(palette.border, lineWidth: 1)
                )
        } else {
            content
                .background(palette.surface.opacity(palette.isDark ? 0.55 : 0.82), in: shape)
                .background(.ultraThinMaterial, in: shape)
                .overlay(
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(palette.isDark ? 0.22 : 0.7),
                                palette.border
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.1
                    )
                )
        }
    }
}

extension View {
    func sanctuaryGlass(cornerRadius: CGFloat = 24, tint: Color? = nil) -> some View {
        modifier(SanctuaryGlassModifier(cornerRadius: cornerRadius, tint: tint))
    }
}

struct SanctuaryBackdropView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let animate: Bool

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let moving = animate && !reduceMotion

        ZStack {
            palette.background.ignoresSafeArea()

            Circle()
                .fill(palette.glowA)
                .frame(width: 340, height: 340)
                .blur(radius: 105)
                .offset(x: moving ? 90 : -90, y: moving ? -180 : -60)

            Circle()
                .fill(palette.glowB)
                .frame(width: 300, height: 300)
                .blur(radius: 100)
                .offset(x: moving ? -100 : 100, y: moving ? 190 : 40)

            Circle()
                .fill(palette.glowC)
                .frame(width: 260, height: 260)
                .blur(radius: 90)
                .offset(x: moving ? 40 : -40, y: moving ? 30 : 180)
        }
        .ignoresSafeArea()
        .animation(reduceMotion ? nil : .easeInOut(duration: 9).repeatForever(autoreverses: true), value: animate)
    }
}
```

- [ ] **Step 5: Update `AnimatedGradientBackground.swift`, `LevelRing.swift`, and `YogaApp.swift`**

`Yoga1/Views/Components/AnimatedGradientBackground.swift`:
```swift
internal import SwiftUI

/// Ambient theme-aware backdrop respecting Day/Night sanctuary palette and Reduce Motion.
struct AnimatedGradientBackground: View {
    @Binding var animate: Bool

    var body: some View {
        SanctuaryBackdropView(animate: animate)
    }
}
```

`Yoga1/Views/Components/LevelRing.swift`:
```swift
internal import SwiftUI

/// Circular progress ring displaying the user's current Yoga level.
struct LevelRing: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    let level: Int
    let progress: Double

    private var clampedProgress: Double {
        min(max(progress, 0), 1)
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        ZStack {
            Circle()
                .stroke(palette.primaryAccent.opacity(0.18), lineWidth: 7)
            Circle()
                .trim(from: 0, to: CGFloat(clampedProgress))
                .stroke(palette.primaryAccent, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(level)")
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(palette.primaryAccent)
        }
        .animation(.easeOut(duration: 0.5), value: clampedProgress)
    }
}
```

In `Yoga1/Core/YogaApp.swift`:
Add `@State private var themeManager = ThemeManager.shared` in `YogaApp`, pass `themeManager` into `RootContainerView`, and on `RootContainerView`'s `ContentView()`:
```swift
            .environment(app)
            .environment(authManager)
            .environment(themeManager)
            .preferredColorScheme(themeManager.preferredColorScheme)
```
(removing `.preferredColorScheme(.dark)`). Also pass `.environment(ThemeManager.shared)` in `#Preview` blocks of any modified views if needed.

- [ ] **Step 6: Run tests to verify pass**

Run:
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project Yoga1.xcodeproj -scheme Yoga1 -destination 'platform=iOS Simulator,id=90F8DCDF-E501-4569-B3A5-943E31118175' -only-testing:Yoga1Tests/ThemeManagerTests
```
Expected: PASS (2/2 tests in `ThemeManagerTests`).

- [ ] **Step 7: Commit**

```bash
git add Yoga1/DesignSystem/SanctuaryTheme.swift Yoga1/DesignSystem/SanctuaryTypography.swift Yoga1/DesignSystem/SanctuaryGlass.swift Yoga1/Views/Components/AnimatedGradientBackground.swift Yoga1/Views/Components/LevelRing.swift Yoga1/Core/YogaApp.swift Yoga1Tests/ThemeManagerTests.swift
git commit -m "feat(design): add Dual Sanctuary ThemeManager, typography, and Liquid Glass modifiers"
```

---

### Task 2: Living Sanctuary Domain Model (`SanctuaryStage` 1–6) & 18-Achievement Catalog (`AchievementCatalog`)

**Files:**
- Create: `Yoga1/Domain/SanctuaryStage.swift`
- Create: `Yoga1/Domain/AchievementCatalog.swift`
- Modify: `Yoga1/Views/Components/AchievementShareCard.swift`
- Modify: `Yoga1/Persistence/LegacyStateMigrator.swift`
- Modify: `Yoga1/Core/AppState.swift`
- Modify: `Yoga1/Localizable.xcstrings`
- Test: `Yoga1Tests/SanctuaryAndAchievementsTests.swift`

**Interfaces:**
- Consumes: `AppState`, `YogaLibrary.poses`
- Produces:
  - `enum SanctuaryStage: Int, CaseIterable, Identifiable, Sendable` (`seedling = 1` ... `eternalSanctuary = 6`, `minimumXP`, `nextStage`, `progress(forXP:)`, `stage(forXP:)`, `assetName`, `titleKey`, `subtitleKey`, `symbolName`)
  - `enum AchievementCategory: String, CaseIterable, Identifiable, Sendable`
  - `struct AchievementDefinition: Identifiable, Hashable, Sendable` (`allAchievements` with 18 items, `progress(for app: AppState) -> Double`, `newlyUnlockedKeys(for app: AppState, at date: Date = Date()) -> [String]`)

- [ ] **Step 1: Write the failing test in `Yoga1Tests/SanctuaryAndAchievementsTests.swift`**

```swift
import XCTest
@testable import Yoga1

final class SanctuaryAndAchievementsTests: XCTestCase {

    func testSanctuaryStageThresholdsAndProgress() {
        XCTAssertEqual(SanctuaryStage.allCases.count, 6)
        XCTAssertEqual(SanctuaryStage.stage(forXP: 0), .seedling)
        XCTAssertEqual(SanctuaryStage.stage(forXP: 99), .seedling)
        XCTAssertEqual(SanctuaryStage.stage(forXP: 100), .stoneCourtyard)
        XCTAssertEqual(SanctuaryStage.stage(forXP: 350), .bambooGrove)
        XCTAssertEqual(SanctuaryStage.stage(forXP: 700), .lotusPond)
        XCTAssertEqual(SanctuaryStage.stage(forXP: 1200), .mistPavilion)
        XCTAssertEqual(SanctuaryStage.stage(forXP: 2000), .eternalSanctuary)

        XCTAssertEqual(SanctuaryStage.seedling.progress(forXP: 50), 0.5, accuracy: 0.001)
        XCTAssertEqual(SanctuaryStage.eternalSanctuary.progress(forXP: 2500), 1.0, accuracy: 0.001)
        XCTAssertEqual(SanctuaryStage.lotusPond.assetName, "sanctuary_stage_4")
    }

    func testAchievementCatalogHas18UniqueAchievements() {
        let all = AchievementDefinition.allAchievements
        XCTAssertEqual(all.count, 18)
        XCTAssertEqual(Set(all.map(\.id)).count, 18)
    }

    @MainActor
    func testCompletingSessionsUnlocksNewV2Achievements() {
        let suiteName = "com.borisdev.Yoga.ach.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName) ?? .standard
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {
            UserDefaults.standard.removePersistentDomain(forName: suiteName)
            try? FileManager.default.removeItem(at: tempDir)
        }

        let app = AppState(defaults: defaults, avatarStorage: AvatarStorage(directoryURL: tempDir))
        app.completeSession(minutes: 60, poseKey: "vrksasana", accuracy: 0.92)

        XCTAssertTrue(app.earnedAchievements.contains("achievement.first_step"))
        XCTAssertTrue(app.earnedAchievements.contains("achievement.minutes_60"))
        XCTAssertTrue(app.earnedAchievements.contains("achievement.ai_precision_90"))
        XCTAssertTrue(app.earnedAchievements.contains("achievement.sanctuary_grove"))
    }
}
```

- [ ] **Step 2: Run test to verify it fails**

Run:
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project Yoga1.xcodeproj -scheme Yoga1 -destination 'platform=iOS Simulator,id=90F8DCDF-E501-4569-B3A5-943E31118175' -only-testing:Yoga1Tests/SanctuaryAndAchievementsTests
```
Expected: FAIL (`cannot find 'SanctuaryStage' in scope`, `count` is 8 instead of 18).

- [ ] **Step 3: Create `Yoga1/Domain/SanctuaryStage.swift`**

```swift
import Foundation
internal import SwiftUI

enum SanctuaryStage: Int, CaseIterable, Identifiable, Sendable {
    case seedling = 1
    case stoneCourtyard = 2
    case bambooGrove = 3
    case lotusPond = 4
    case mistPavilion = 5
    case eternalSanctuary = 6

    var id: Int { rawValue }

    var minimumXP: Int {
        switch self {
        case .seedling: return 0
        case .stoneCourtyard: return 100
        case .bambooGrove: return 350
        case .lotusPond: return 700
        case .mistPavilion: return 1200
        case .eternalSanctuary: return 2000
        }
    }

    var nextStage: SanctuaryStage? {
        SanctuaryStage(rawValue: rawValue + 1)
    }

    var assetName: String {
        "sanctuary_stage_\(rawValue)"
    }

    var titleKey: String { "sanctuary.stage.\(rawValue).title" }
    var subtitleKey: String { "sanctuary.stage.\(rawValue).subtitle" }
    var title: String { L(titleKey) }
    var subtitle: String { L(subtitleKey) }

    var symbolName: String {
        switch self {
        case .seedling: return "leaf.fill"
        case .stoneCourtyard: return "square.grid.3x3.fill"
        case .bambooGrove: return "tree.fill"
        case .lotusPond: return "drop.fill"
        case .mistPavilion: return "building.columns.fill"
        case .eternalSanctuary: return "sparkles"
        }
    }

    var fallbackColors: [Color] {
        switch self {
        case .seedling: return [Color(hex: 0x4F7A65), Color(hex: 0x89B09A)]
        case .stoneCourtyard: return [Color(hex: 0x6B7F78), Color(hex: 0xB89F7D)]
        case .bambooGrove: return [Color(hex: 0x2F6F5E), Color(hex: 0x70B79B)]
        case .lotusPond: return [Color(hex: 0x3D8B89), Color(hex: 0xC96F4B)]
        case .mistPavilion: return [Color(hex: 0x2E5C6E), Color(hex: 0xE5B869)]
        case .eternalSanctuary: return [Color(hex: 0x3DD6B5), Color(hex: 0xE5B869)]
        }
    }

    static func stage(forXP xp: Int) -> SanctuaryStage {
        allCases.last { xp >= $0.minimumXP } ?? .seedling
    }

    func progress(forXP xp: Int) -> Double {
        guard let next = nextStage else { return 1.0 }
        let span = max(1, next.minimumXP - minimumXP)
        let current = max(0, xp - minimumXP)
        return min(1.0, Double(current) / Double(span))
    }
}
```

- [ ] **Step 4: Create `Yoga1/Domain/AchievementCatalog.swift` (18 trophies) and update `AchievementShareCard.swift`, `LegacyStateMigrator.swift`, `AppState.swift`**

Create `Yoga1/Domain/AchievementCatalog.swift`:
```swift
import Foundation
internal import SwiftUI

enum AchievementCategory: String, CaseIterable, Identifiable, Sendable {
    case consistency
    case practice
    case mindfulness
    case sanctuary

    var id: String { rawValue }
    var title: String { L("ach.cat.\(rawValue)") }
}

struct AchievementDefinition: Identifiable, Hashable, Sendable {
    let id: String
    let category: AchievementCategory
    let icon: String
    let gradient: [Color]
    let fallbackTitle: String
    let fallbackDescription: String

    var title: String {
        let resolved = L(id)
        return resolved == id ? fallbackTitle : resolved
    }

    var description: String {
        let key = id + ".desc"
        let resolved = L(key)
        return resolved == key ? fallbackDescription : resolved
    }

    static func resolvedTitle(forKey key: String) -> String {
        allAchievements.first { $0.id == key }?.title ?? L(key)
    }

    static func resolvedDesc(forKey key: String) -> String {
        allAchievements.first { $0.id == key }?.description ?? L(key + ".desc")
    }

    static let allAchievements: [AchievementDefinition] = [
        AchievementDefinition(
            id: "achievement.first_step",
            category: .practice,
            icon: "figure.yoga",
            gradient: [.indigo, .cyan],
            fallbackTitle: "First Step",
            fallbackDescription: "Complete your first practice session."
        ),
        AchievementDefinition(
            id: "achievement.streak_7",
            category: .consistency,
            icon: "flame.fill",
            gradient: [.orange, .pink],
            fallbackTitle: "7-Day Spark",
            fallbackDescription: "Practice on 7 days in a row."
        ),
        AchievementDefinition(
            id: "achievement.streak_14",
            category: .consistency,
            icon: "flame.circle.fill",
            gradient: [.orange, .red],
            fallbackTitle: "Two-Week Flow",
            fallbackDescription: "Practice on 14 days in a row."
        ),
        AchievementDefinition(
            id: "achievement.streak_30",
            category: .consistency,
            icon: "bolt.fill",
            gradient: [.purple, .indigo],
            fallbackTitle: "30-Day Devotion",
            fallbackDescription: "Keep a 30-day practice streak."
        ),
        AchievementDefinition(
            id: "achievement.early_yogi",
            category: .consistency,
            icon: "sunrise.fill",
            gradient: [.orange, .yellow],
            fallbackTitle: "Early Yogi",
            fallbackDescription: "Practice before 9 AM."
        ),
        AchievementDefinition(
            id: "achievement.night_owl",
            category: .consistency,
            icon: "moon.stars.fill",
            gradient: [.indigo, .blue],
            fallbackTitle: "Moonlight Mat",
            fallbackDescription: "Unwind with a practice after 9 PM."
        ),
        AchievementDefinition(
            id: "achievement.minutes_60",
            category: .practice,
            icon: "clock.fill",
            gradient: [.mint, .teal],
            fallbackTitle: "First Hour",
            fallbackDescription: "Accumulate 60 minutes of practice."
        ),
        AchievementDefinition(
            id: "achievement.minutes_300",
            category: .practice,
            icon: "hourglass.circle.fill",
            gradient: [.teal, .blue],
            fallbackTitle: "Five Hours in Flow",
            fallbackDescription: "Accumulate 300 minutes of practice."
        ),
        AchievementDefinition(
            id: "achievement.minutes_1000",
            category: .practice,
            icon: "crown.fill",
            gradient: [.yellow, .orange],
            fallbackTitle: "Thousand-Minute Sage",
            fallbackDescription: "Accumulate 1,000 minutes of practice."
        ),
        AchievementDefinition(
            id: "achievement.mastery_5",
            category: .practice,
            icon: "checkmark.seal.fill",
            gradient: [.teal, .blue],
            fallbackTitle: "5-Pose Explorer",
            fallbackDescription: "Practice 5 different poses."
        ),
        AchievementDefinition(
            id: "achievement.mastery_10",
            category: .practice,
            icon: "star.circle.fill",
            gradient: [.mint, .indigo],
            fallbackTitle: "10-Pose Adept",
            fallbackDescription: "Practice 10 different poses."
        ),
        AchievementDefinition(
            id: "achievement.mastery_all",
            category: .practice,
            icon: "sparkles",
            gradient: [.purple, .pink],
            fallbackTitle: "Complete Studio",
            fallbackDescription: "Practice every pose in the studio."
        ),
        AchievementDefinition(
            id: "achievement.ai_precision_90",
            category: .practice,
            icon: "camera.viewfinder",
            gradient: [.mint, .cyan],
            fallbackTitle: "Precision Alignment",
            fallbackDescription: "Score 90% or higher with the AI coach."
        ),
        AchievementDefinition(
            id: "achievement.zen",
            category: .mindfulness,
            icon: "heart.fill",
            gradient: [.mint, .green],
            fallbackTitle: "Inner Calm",
            fallbackDescription: "Finish a meditation session."
        ),
        AchievementDefinition(
            id: "achievement.breath_guru",
            category: .mindfulness,
            icon: "wind",
            gradient: [.cyan, .blue],
            fallbackTitle: "Breath Guide",
            fallbackDescription: "Complete a full breathing coach pattern."
        ),
        AchievementDefinition(
            id: "achievement.journal_entry",
            category: .mindfulness,
            icon: "doc.plaintext.fill",
            gradient: [.pink, .purple],
            fallbackTitle: "Mindful Notes",
            fallbackDescription: "Write your first journal entry."
        ),
        AchievementDefinition(
            id: "achievement.sanctuary_grove",
            category: .sanctuary,
            icon: "tree.fill",
            gradient: [Color(hex: 0x4F7A65), Color(hex: 0x3DD6B5)],
            fallbackTitle: "Bamboo Keeper",
            fallbackDescription: "Grow your Living Sanctuary to Stage 3."
        ),
        AchievementDefinition(
            id: "achievement.sanctuary_eternal",
            category: .sanctuary,
            icon: "building.columns.fill",
            gradient: [Color(hex: 0x3DD6B5), Color(hex: 0xE5B869)],
            fallbackTitle: "Eternal Sanctuary",
            fallbackDescription: "Reach Stage 6 in your Living Sanctuary."
        )
    ]

    @MainActor
    func progress(for app: AppState) -> Double {
        if app.earnedAchievements.contains(id) { return 1.0 }
        let uniquePoses = Set(app.sessions.compactMap(\.poseKey)).count
        let totalPoses = max(1, YogaLibrary.poses.count)
        switch id {
        case "achievement.first_step": return app.sessions.isEmpty ? 0 : 1
        case "achievement.streak_7": return min(1, Double(app.streakDays) / 7.0)
        case "achievement.streak_14": return min(1, Double(app.streakDays) / 14.0)
        case "achievement.streak_30": return min(1, Double(app.streakDays) / 30.0)
        case "achievement.minutes_60": return min(1, Double(app.completedMinutes) / 60.0)
        case "achievement.minutes_300": return min(1, Double(app.completedMinutes) / 300.0)
        case "achievement.minutes_1000": return min(1, Double(app.completedMinutes) / 1000.0)
        case "achievement.mastery_5": return min(1, Double(uniquePoses) / 5.0)
        case "achievement.mastery_10": return min(1, Double(uniquePoses) / 10.0)
        case "achievement.mastery_all": return min(1, Double(uniquePoses) / Double(totalPoses))
        case "achievement.ai_precision_90": return min(1, Double(app.lastSessionScore) / 90.0)
        case "achievement.sanctuary_grove": return min(1, Double(app.totalXP) / Double(SanctuaryStage.bambooGrove.minimumXP))
        case "achievement.sanctuary_eternal": return min(1, Double(app.totalXP) / Double(SanctuaryStage.eternalSanctuary.minimumXP))
        case "achievement.journal_entry": return app.journalEntries.isEmpty ? 0 : 1
        default: return 0
        }
    }

    @MainActor
    static func newlyUnlockedKeys(for app: AppState, at date: Date = Date()) -> [String] {
        var keys: [String] = []
        if !app.sessions.isEmpty { keys.append("achievement.first_step") }
        let uniquePoses = Set(app.sessions.compactMap(\.poseKey)).count
        if uniquePoses >= 5 { keys.append("achievement.mastery_5") }
        if uniquePoses >= 10 { keys.append("achievement.mastery_10") }
        if uniquePoses >= YogaLibrary.poses.count { keys.append("achievement.mastery_all") }
        if app.completedMinutes >= 60 { keys.append("achievement.minutes_60") }
        if app.completedMinutes >= 300 { keys.append("achievement.minutes_300") }
        if app.completedMinutes >= 1000 { keys.append("achievement.minutes_1000") }
        if app.streakDays >= 7 { keys.append("achievement.streak_7") }
        if app.streakDays >= 14 { keys.append("achievement.streak_14") }
        if app.streakDays >= 30 { keys.append("achievement.streak_30") }
        if app.lastSessionScore >= 90 { keys.append("achievement.ai_precision_90") }
        if !app.journalEntries.isEmpty { keys.append("achievement.journal_entry") }
        let stage = SanctuaryStage.stage(forXP: app.totalXP)
        if stage.rawValue >= SanctuaryStage.bambooGrove.rawValue { keys.append("achievement.sanctuary_grove") }
        if stage == .eternalSanctuary { keys.append("achievement.sanctuary_eternal") }
        let hour = Calendar.current.component(.hour, from: date)
        if !app.sessions.isEmpty {
            if hour < 9 { keys.append("achievement.early_yogi") }
            if hour >= 21 { keys.append("achievement.night_owl") }
        }
        return keys.filter { !app.earnedAchievements.contains($0) }
    }
}
```

In `Yoga1/Views/Components/AchievementShareCard.swift`, remove lines 161–234 (`struct AchievementDefinition`), and update `AchievementCard` background to use Dual Sanctuary colors (`SanctuaryPalette.night` / `ThemeManager.shared`).
In `Yoga1/Persistence/LegacyStateMigrator.swift`, delegate `sanctuaryStage(forXP:)` to `SanctuaryStage.stage(forXP: xp).rawValue`.
In `Yoga1/Core/AppState.swift`, inside `completeSession(...)` after `updateStreak()`, call:
```swift
        for key in AchievementDefinition.newlyUnlockedKeys(for: self) {
            unlockAchievement(key)
        }
```
And in `Localizable.xcstrings`, add EN + RU entries for `theme.mode.auto/day/night`, `sanctuary.stage.1..6.title/subtitle`, `ach.cat.*`, and all 10 new `achievement.*` + `.desc` keys.

- [ ] **Step 5: Run tests to verify pass**

Run:
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project Yoga1.xcodeproj -scheme Yoga1 -destination 'platform=iOS Simulator,id=90F8DCDF-E501-4569-B3A5-943E31118175' -only-testing:Yoga1Tests/SanctuaryAndAchievementsTests
```
Expected: PASS (3/3 tests in `SanctuaryAndAchievementsTests`).

- [ ] **Step 6: Commit**

```bash
git add Yoga1/Domain/SanctuaryStage.swift Yoga1/Domain/AchievementCatalog.swift Yoga1/Views/Components/AchievementShareCard.swift Yoga1/Persistence/LegacyStateMigrator.swift Yoga1/Core/AppState.swift Yoga1/Localizable.xcstrings Yoga1Tests/SanctuaryAndAchievementsTests.swift
git commit -m "feat(domain): add 6-stage SanctuaryStage and 18-achievement catalog"
```

---

### Task 3: Living `SanctuaryView` & `3D Trophy Vault` (`TrophyVaultView`)

**Files:**
- Create: `Yoga1/Views/Sanctuary/SanctuaryParticleCanvas.swift`
- Create: `Yoga1/Views/Sanctuary/SanctuaryView.swift`
- Create: `Yoga1/Views/Sanctuary/TrophyVaultView.swift`

**Interfaces:**
- Consumes: `AppState`, `ThemeManager`, `SanctuaryStage`, `AchievementDefinition`, `AchievementShareSheet`, `.sanctuaryGlass`, `.card3DTilt`.
- Produces: `SanctuaryView: View` and `TrophyVaultView: View` (all files < 250 lines, 0 SwiftLint errors).

- [ ] **Step 1: Create `Yoga1/Views/Sanctuary/SanctuaryParticleCanvas.swift`**

Implement a `TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion))` + `Canvas` rendering 18 deterministic particles (warm soft petals in Day mode, firefly sparks in Night mode) with graceful static fallback when `reduceMotion` is true.

- [ ] **Step 2: Create `Yoga1/Views/Sanctuary/SanctuaryView.swift`**

Build `SanctuaryView` displaying:
1. Hero Living Sanctuary card (`sanctuary_stage_<rawValue>` image with `fallbackColors` gradient backdrop, overlaid with `SanctuaryParticleCanvas`, stage pill, serif title & subtitle).
2. XP progress card toward `stage.nextStage` (or `"Maximum stage reached"` at Stage 6).
3. Horizontal interactive 6-stage evolution strip (`ScrollView(.horizontal)`) allowing inspection of any unlocked stage preview and showing XP milestones for locked stages.
4. Entry banner into `TrophyVaultView` showing unlocked count (`\(app.earnedAchievements.count) / \(AchievementDefinition.allAchievements.count)`).

- [ ] **Step 3: Create `Yoga1/Views/Sanctuary/TrophyVaultView.swift`**

Build `TrophyVaultView` displaying:
1. Filter capsule strip (`All` + `AchievementCategory.allCases`).
2. 2-column `LazyVGrid` of 3D tilt cards (`.card3DTilt(maxTilt: 8, cornerRadius: 22)` + `.sanctuaryGlass`), showing badge image (`UIImage(named:)`) or SF Symbol, title, lock/progress bar (`achievement.progress(for: app)`), and tap action opening detail sheet + `AchievementShareSheet` when unlocked.

- [ ] **Step 4: Verify build, SwiftLint, and `Yoga1Tests`**

Run:
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --quiet Yoga1/Views/Sanctuary/ 2>&1 | grep ": error:" || echo "ZERO_SWIFTLINT_ERRORS"
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project Yoga1.xcodeproj -scheme Yoga1 -destination 'platform=iOS Simulator,id=90F8DCDF-E501-4569-B3A5-943E31118175' -only-testing:Yoga1Tests
```
Expected: `ZERO_SWIFTLINT_ERRORS` and `TEST SUCCEEDED`.

- [ ] **Step 5: Commit**

```bash
git add Yoga1/Views/Sanctuary/SanctuaryParticleCanvas.swift Yoga1/Views/Sanctuary/SanctuaryView.swift Yoga1/Views/Sanctuary/TrophyVaultView.swift
git commit -m "feat(ui): build Living Sanctuary scene and 18-badge 3D Trophy Vault"
```

---

### Task 4A: Generate & Bundle Core Visual Art Pack (V3 AppIcon + 6 Sanctuary Stages + 4 Program Covers + Studio Hero)

**Files:**
- Modify: `Yoga1/Assets.xcassets/AppIcon.appiconset/` (`AppIcon.png`, `AppIcon-Dark.png`, `AppIcon-Tinted.png`, `Contents.json`)
- Create: `Yoga1/Assets.xcassets/sanctuary_stage_1.imageset/` … `sanctuary_stage_6.imageset/`
- Create: `Yoga1/Assets.xcassets/program_adaptive.imageset/`, `program_flexibility.imageset/`, `program_strength.imageset/`, `program_calm.imageset/`
- Update: `Yoga1/Assets.xcassets/studio_hero.imageset/`

- [ ] **Step 1: Generate V3 AppIcon variants (`AppIcon.png`, `AppIcon-Dark.png`, `AppIcon-Tinted.png`) via `image-generator` (Nano Banana)**

Use cohesive minimalist V3 vector/3D sanctuary aesthetic:
- **Light (`AppIcon.png`, 1024×1024):** stylized lotus / flowing figure silhouette in deep sage green & warm terracotta on warm alabaster/sand radial backdrop, crisp centered composition, no text.
- **Dark (`AppIcon-Dark.png`, 1024×1024):** same silhouette in luminous jade & warm gold on deep obsidian backdrop, no text.
- **Tinted (`AppIcon-Tinted.png`, 1024×1024):** high-contrast monochrome white-on-black/transparent silhouette suitable for iOS tinted icon mode.
Update `AppIcon.appiconset/Contents.json` to reference `AppIcon.png`, `AppIcon-Dark.png`, and `AppIcon-Tinted.png`.

- [ ] **Step 2: Generate 6 Sanctuary Stage illustrations (`sanctuary_stage_1`…`6`), 4 Program Covers (`program_adaptive`, `program_flexibility`, `program_strength`, `program_calm`), and `studio_hero` via `image-generator` (Nano Banana)**

Consistent editorial 3D sanctuary style (soft volumetric lighting, calm sage/sand/jade/gold palette, zero embedded text):
1. `sanctuary_stage_1`: young lotus sprout in a mossy ceramic bowl on sunlit stone.
2. `sanctuary_stage_2`: serene Japanese stone courtyard with raked sand and moss lantern.
3. `sanctuary_stage_3`: peaceful bamboo grove with soft morning light rays and wooden deck.
4. `sanctuary_stage_4`: tranquil lotus pond with blooming pastel lotuses and stepping stones.
5. `sanctuary_stage_5`: minimalist open-air wooden yoga pavilion floating above soft mist.
6. `sanctuary_stage_6`: eternal sanctuary temple courtyard bathed in golden twilight and jade glow.
7. `program_adaptive`, `program_flexibility`, `program_strength`, `program_calm`, `studio_hero`: atmospheric wide editorial sanctuary scenes matching each program's focus.

- [ ] **Step 3: Install & resize PNGs into `.imageset` folders with valid `Contents.json` and verify**

Run a Python Pillow script to normalize every image to square `1024×1024` (or `1280×720` for `studio_hero`), write `Contents.json` (`1x` universal scale), and verify all 11 imagesets + 3 AppIcon files exist and are valid non-empty PNGs.

- [ ] **Step 4: Commit**

```bash
git add Yoga1/Assets.xcassets/AppIcon.appiconset Yoga1/Assets.xcassets/sanctuary_stage_*.imageset Yoga1/Assets.xcassets/program_*.imageset Yoga1/Assets.xcassets/studio_hero.imageset
git commit -m "art(assets): bundle V3 AppIcon, 6 Sanctuary stages, program covers, and studio hero"
```

---

### Task 4B: Generate & Bundle 10 New Trophy Vault Badges & 24 Missing Pose Animation Frames (`_1`, `_2`)

**Files:**
- Create: 10 trophy `.imageset` folders (`achievement_streak_14`, `achievement_minutes_60`, `achievement_minutes_300`, `achievement_minutes_1000`, `achievement_night_owl`, `achievement_mastery_10`, `achievement_mastery_all`, `achievement_ai_precision_90`, `achievement_sanctuary_grove`, `achievement_sanctuary_eternal`)
- Create: 24 pose animation `.imageset` folders (`<key>_1.imageset` & `<key>_2.imageset`) for: `warrior_i`, `warrior_ii`, `boat`, `plank`, `seated_forward_bend`, `seated_twist`, `triangle`, `utkatasana`, `bakasana`, `camel`, `half_moon`, `pigeon`.

- [ ] **Step 1: Generate 10 Trophy Vault emblem PNGs via `image-generator` (Nano Banana)**

Match existing 8 trophy badges (`achievement_*`): sculpted matte-glass & brushed-metal meditation medal emblems on clean dark/transparent-friendly centered circular composition, zero text.

- [ ] **Step 2: Generate 24 pose animation phase images (`<key>_1`, `<key>_2`) for the 12 static-only poses**

Inspect the existing `<key>.imageset` base image style for each of the 12 poses first so `_1` (entry/prep phase) and `_2` (mid-transition phase) match the exact silhouette/lighting/color style of the existing base pose image (`AnimatedPoseView` cycles `_1` → `_2` → base `<key>`).

- [ ] **Step 3: Bundle into `Assets.xcassets` and verify 20/20 poses have base + `_1` + `_2` and 18/18 achievements have badge assets**

Run Python asset audit confirming:
- `20/20` animated poses (`base`, `_1`, `_2` = 60 imagesets)
- `18/18` achievement badges (`achievement_*` = 18 imagesets)
- `6/6` Sanctuary stages (`sanctuary_stage_1...6`)
- `4/4` program covers (`program_*`)

- [ ] **Step 4: Commit**

```bash
git add Yoga1/Assets.xcassets/achievement_*.imageset Yoga1/Assets.xcassets/*_1.imageset Yoga1/Assets.xcassets/*_2.imageset
git commit -m "art(assets): bundle 10 Trophy Vault badges and 24 pose animation frames"
```

---

### Task 5: Redesign `MainTabView` & `TodayView` (Dual Sanctuary + Living Garden Preview + Liquid Glass)

**Files:**
- Modify: `Yoga1/Views/Tabs/MainTabView.swift`
- Modify: `Yoga1/Views/Tabs/TodayView.swift`
- Create: `Yoga1/Views/Tabs/TodayPlanCardView.swift`
- Create: `Yoga1/Views/Tabs/TodayBentoComponents.swift`

- [ ] **Step 1: Update `MainTabView.swift` to use `ThemeManager` tint**

Read `@Environment(ThemeManager.self)` and `@Environment(\.colorScheme)`, set `.tint(palette.primaryAccent)`.

- [ ] **Step 2: Extract `TodayPlanCardView.swift` and `TodayBentoComponents.swift` and apply Dual Sanctuary Design System**

1. `TodayPlanCardView.swift`: serif practice title (`SanctuaryFont.serifTitle(24)`), `.sanctuaryGlass(cornerRadius: 28)`, theme-adaptive text (`palette.textPrimary` / `palette.textSecondary`), Day/Night-balanced primary CTA button (`palette.primaryAccent` + contrasting label).
2. `TodayBentoComponents.swift`:
   - `SanctuaryPreviewCard`: compact interactive banner showing current `SanctuaryStage` thumbnail (`sanctuary_stage_N`), stage title, XP bar, and `NavigationLink` into `SanctuaryView`.
   - `IntensitySelector3D`, `ProgressHub3D`, `BentoStatsCard`, `BentoQuickActionsRow` (including direct `NavigationLink` to `TrophyVaultView`), all themed via `SanctuaryPalette` and `.sanctuaryGlass`.
3. `TodayView.swift` stays concise (< 150 lines) composing the greeting, `TodayPlanCardView`, `SanctuaryPreviewCard`, `BentoQuickActionsRow`, `IntensitySelector3D`, `ProgressHub3D`, and `BentoStatsCard`.

- [ ] **Step 3: Verify `SwiftLint` 0 errors and `Yoga1Tests` pass**

Run:
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --quiet Yoga1/Views/Tabs/ 2>&1 | grep ": error:" || echo "ZERO_SWIFTLINT_ERRORS"
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project Yoga1.xcodeproj -scheme Yoga1 -destination 'platform=iOS Simulator,id=90F8DCDF-E501-4569-B3A5-943E31118175' -only-testing:Yoga1Tests
```
Expected: `ZERO_SWIFTLINT_ERRORS` and `TEST SUCCEEDED`.

- [ ] **Step 4: Commit**

```bash
git add Yoga1/Views/Tabs/MainTabView.swift Yoga1/Views/Tabs/TodayView.swift Yoga1/Views/Tabs/TodayPlanCardView.swift Yoga1/Views/Tabs/TodayBentoComponents.swift
git commit -m "feat(ui): redesign MainTabView and TodayView with Dual Sanctuary and garden preview"
```

---

### Task 6: Redesign `ProgramsTabView`, `SessionStudioView`, `JournalView` & `MoreTabView` (with Theme Picker)

**Files:**
- Modify: `Yoga1/Views/Tabs/ProgramsTabView.swift`
- Modify: `Yoga1/Views/Yoga/SessionStudioView.swift`
- Modify: `Yoga1/Views/Features/JournalView.swift`
- Create: `Yoga1/Views/Features/PoseMasteryCardView.swift`
- Modify: `Yoga1/Views/Tabs/MoreTabView.swift`
- Modify: `Yoga1/Views/Tabs/ProfileStatsGridView.swift`
- Modify: `Yoga1/Views/Tabs/ProfileAchievementsCarouselView.swift`
- Modify: `Yoga1/Localizable.xcstrings`

- [ ] **Step 1: Redesign `ProgramsTabView.swift`**

Replace solid `Color.black` background with `SanctuaryBackdropView`, add `program_*` cover thumbnails (`program_adaptive`, `program_flexibility`, `program_strength`, `program_calm`) with safe fallback, apply `SanctuaryFont.serifTitle` and `.sanctuaryGlass`, and adapt all text colors to `palette.textPrimary` / `palette.textSecondary`.

- [ ] **Step 2: Redesign `SessionStudioView.swift`**

Apply Dual Sanctuary palette to the `studio_hero` banner (readable contrast in both Day and Night), segmented picker, category filter chips, and pose rows.

- [ ] **Step 3: Redesign `JournalView.swift` & extract `PoseMasteryCardView.swift`**

1. Extract the Pose Mastery section into `Yoga1/Views/Features/PoseMasteryCardView.swift` (also replacing `mastered*` identifier names that triggered SwiftLint `inclusive_language` warnings with `practicedPoses` / `practicedCount` / `isPracticed`).
2. Adapt `JournalView` `Swift Charts` bar gradient, axis grid lines, labels, and journal entry cards to `SanctuaryPalette` + `.sanctuaryGlass`, and add a quick header button to `SanctuaryView`.

- [ ] **Step 4: Update `MoreTabView.swift`, `ProfileStatsGridView.swift`, and `ProfileAchievementsCarouselView.swift`**

1. Add an **Appearance** selector (`Auto` / `Day` / `Night`) in `MoreTabView` bound to `@Bindable var themeManager = themeManager`.
2. Add a **Living Sanctuary & 3D Trophy Vault** navigation card linking to `SanctuaryView` and `TrophyVaultView` showing unlocked `X / 18` badges.
3. Update `MoreTabView`, `ProfileStatsGridView`, and `ProfileAchievementsCarouselView` colors, borders, and text contrast to use `SanctuaryPalette` and `.sanctuaryGlass` (adapting cleanly to both Day and Night).
4. Add EN + RU keys in `Localizable.xcstrings` for `"Appearance"`, `"Living Sanctuary"`, `"3D Trophy Vault"`, `"Explore Vault"`, `"Next Stage"`, `"Maximum stage reached"`.

- [ ] **Step 5: Verify `SwiftLint` 0 errors and `Yoga1Tests` pass**

Run:
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --quiet 2>&1 | grep ": error:" || echo "ZERO_SWIFTLINT_ERRORS"
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project Yoga1.xcodeproj -scheme Yoga1 -destination 'platform=iOS Simulator,id=90F8DCDF-E501-4569-B3A5-943E31118175' -only-testing:Yoga1Tests
```
Expected: `ZERO_SWIFTLINT_ERRORS` and `TEST SUCCEEDED`.

- [ ] **Step 6: Commit**

```bash
git add Yoga1/Views/Tabs/ProgramsTabView.swift Yoga1/Views/Yoga/SessionStudioView.swift Yoga1/Views/Features/JournalView.swift Yoga1/Views/Features/PoseMasteryCardView.swift Yoga1/Views/Tabs/MoreTabView.swift Yoga1/Views/Tabs/ProfileStatsGridView.swift Yoga1/Views/Tabs/ProfileAchievementsCarouselView.swift Yoga1/Localizable.xcstrings
git commit -m "feat(ui): apply Dual Sanctuary design across Programs, Studio, Progress, and Profile"
```

---

### Task 7: Asset Integrity Tests & Wave 2 Verification Gate

**Files:**
- Create: `Yoga1Tests/AssetCatalogIntegrityTests.swift`

- [ ] **Step 1: Write `Yoga1Tests/AssetCatalogIntegrityTests.swift`**

```swift
import XCTest
import UIKit
@testable import Yoga1

final class AssetCatalogIntegrityTests: XCTestCase {

    func testAll20PosesHaveBaseAndAnimationFrames() {
        XCTAssertEqual(YogaLibrary.poses.count, 20)
        for pose in YogaLibrary.poses {
            XCTAssertNotNil(UIImage(named: pose.key), "Missing base image for \(pose.key)")
            XCTAssertNotNil(UIImage(named: "\(pose.key)_1"), "Missing _1 frame for \(pose.key)")
            XCTAssertNotNil(UIImage(named: "\(pose.key)_2"), "Missing _2 frame for \(pose.key)")
        }
    }

    func testAll6SanctuaryStagesAndProgramCoversExist() {
        for stage in SanctuaryStage.allCases {
            XCTAssertNotNil(UIImage(named: stage.assetName), "Missing \(stage.assetName)")
        }
        for cover in ["program_adaptive", "program_flexibility", "program_strength", "program_calm", "studio_hero"] {
            XCTAssertNotNil(UIImage(named: cover), "Missing \(cover)")
        }
    }

    func testAll18AchievementBadgesExist() {
        XCTAssertEqual(AchievementDefinition.allAchievements.count, 18)
        for def in AchievementDefinition.allAchievements {
            let assetName = def.id.replacingOccurrences(of: ".", with: "_")
            XCTAssertNotNil(UIImage(named: assetName), "Missing trophy badge \(assetName)")
        }
    }
}
```

- [ ] **Step 2: Run full Wave 2 verification gate**

Run:
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test \
  -project Yoga1.xcodeproj \
  -scheme Yoga1 \
  -destination 'platform=iOS Simulator,id=90F8DCDF-E501-4569-B3A5-943E31118175' \
  -only-testing:Yoga1Tests 2>&1 | tee /tmp/yoga_wave2_test.log

grep -E "/Users/borisserzhanovich/projects/Yoga1/(Yoga1|Yoga1Tests|Yoga1UITests)/.*: warning:" /tmp/yoga_wave2_test.log || echo "ZERO_APP_WARNINGS"
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --quiet 2>&1 | grep ": error:" || echo "ZERO_SWIFTLINT_ERRORS"
(cd firebase/functions && npm test)
```
Expected:
- All `Yoga1Tests` PASS (including `ThemeManagerTests`, `SanctuaryAndAchievementsTests`, `AssetCatalogIntegrityTests`, and all Wave 1 suites)
- `ZERO_APP_WARNINGS`
- `ZERO_SWIFTLINT_ERRORS`
- `firebase/functions` `npm test` 1/1 passed

- [ ] **Step 3: Commit `AssetCatalogIntegrityTests.swift`**

```bash
git add Yoga1Tests/AssetCatalogIntegrityTests.swift
git commit -m "test(assets): verify 20 animated poses, 6 Sanctuary stages, and 18 trophy badges"
```
