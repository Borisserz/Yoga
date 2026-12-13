# Yoga 2.0 — Wave 2 (3D Design System, Metal Shaders, Sanctuary & 64-Asset 3D Art Pack) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the Dual Sanctuary `ThemeManager` (Day Warm Mineral/Linen + Night Deep Obsidian/Jade) with iOS 26 Liquid Glass and GPU Metal shaders, create the floating 3D Living `Sanctuary` diorama hub and Apple Fitness+-style spinning `3D Trophy Vault`, generate and bundle a cohesive 64-asset Nano Banana 3D art pack (V3 3D AppIcon, 6 floating 3D Sanctuary dioramas, 4 3D program covers, 3D studio hero, 6 meditation 3D scenes, 3 breathing 3D sculptures, 3 quest 3D emblems, 4 onboarding 3D scenes, 10 sculpted 3D trophy medals, and 24 pose animation frames so 20/20 poses animate), and wire the 3D artwork + Dual Sanctuary palette across every screen.

**Architecture:** New `Yoga1/DesignSystem/`, `Yoga1/Domain/`, and `Yoga1/Views/Sanctuary/` folders sync automatically via `PBXFileSystemSynchronizedRootGroup`. `ThemeManager` is `@MainActor @Observable` with `nonisolated deinit {}` injected via `.environment(themeManager)` from `YogaApp.swift`. Visual depth combines GPU SwiftUI Metal shaders (`SanctuaryShaders.metal`), dynamic specular glare in `Card3DTilt`, interactive 360° spinning `TrophyMedallion3DView`, `#available(iOS 26, *)` `.glassEffect()`, and `TimelineView`/`Canvas` particles — all honoring `accessibilityReduceMotion` with zero third-party UI SDKs.

**Tech Stack:** Swift 6.0 (`SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` on `Yoga1`, `nonisolated` on test targets), SwiftUI (`internal import SwiftUI` for `SWIFT_UPCOMING_FEATURE_MEMBER_IMPORT_VISIBILITY = YES`), Metal Shaders (`[[ stitchable ]]`), Swift Charts, SwiftData, iOS 18.6+ / iOS 26+ Liquid Glass, Nano Banana (`image-generator` subagent).

## Global Constraints

- Platform minimum: **iOS 18.6+**; progressive iOS **26+** Liquid Glass (`#available(iOS 26, *)`) with `.ultraThinMaterial` fallback.
- Swift **6.0** strict concurrency: **0 compiler errors**, **0 compiler warnings** across `Yoga1/`, `Yoga1Tests/`, `Yoga1UITests/`; add `nonisolated deinit {}` to every new `@MainActor @Observable` class instantiated in tests.
- Toolchain prefix: `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` for every `xcodebuild` and `swiftlint` command; Simulator UDID: `90F8DCDF-E501-4569-B3A5-943E31118175` (`iPhone 17 Pro`).
- Brand: **Yoga Coach & relax** (100% free, no paywall); localization `en` + `ru` in `Yoga1/Localizable.xcstrings`.
- Shared Firebase (`serzhanovich-ecosystem-ce700`): untouched in Wave 2.
- Code quality: **0 SwiftLint errors**; every new Swift view file under 300 lines; avoid force unwraps (`force_unwrapping`) and `.count == 0` (`empty_count`).

---

### Task 1: Dual Sanctuary `ThemeManager`, Metal Shaders, Specular 3D Cards & Liquid Glass

**Files:**
- Create: `Yoga1/DesignSystem/SanctuaryTheme.swift`
- Create: `Yoga1/DesignSystem/SanctuaryTypography.swift`
- Create: `Yoga1/DesignSystem/SanctuaryShaders.metal`
- Create: `Yoga1/DesignSystem/SanctuaryGlass.swift`
- Modify: `Yoga1/Views/Components/Card3DTilt.swift`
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
  - Metal shader functions: `sanctuaryAurora`, `specularFoil`, `waterRipple`
  - `View.sanctuaryGlass(cornerRadius: CGFloat = 24, tint: Color? = nil)` and `View.card3DTilt(maxTilt: Double = 12.0, cornerRadius: CGFloat = 24.0, specularGlare: Bool = true)`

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

- [ ] **Step 3: Create `Yoga1/DesignSystem/SanctuaryTheme.swift` and `Yoga1/DesignSystem/SanctuaryTypography.swift`**

`Yoga1/DesignSystem/SanctuaryTheme.swift`:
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

- [ ] **Step 4: Create `Yoga1/DesignSystem/SanctuaryShaders.metal`**

```metal
#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

/// Soft organic silk/aurora wave modulated over the backdrop.
[[ stitchable ]] half4 sanctuaryAurora(
    float2 position,
    half4 currentColor,
    float2 size,
    float time,
    half4 tintPrimary,
    half4 tintSecondary
) {
    float2 uv = position / max(size, float2(1.0));
    float waveA = sin(uv.x * 3.1 + time * 0.45 + cos(uv.y * 2.4 - time * 0.25));
    float waveB = cos(uv.y * 2.8 - time * 0.35 + sin(uv.x * 2.0 + time * 0.3));
    float blend = clamp(0.5 + 0.28 * (waveA + waveB), 0.0, 1.0);
    half4 aurora = mix(tintPrimary, tintSecondary, half(blend));
    return mix(currentColor, aurora, half(0.16) * currentColor.a);
}

/// Diagonal metallic/iridescent foil sweep for 3D cards and unlocked trophy medals.
[[ stitchable ]] half4 specularFoil(
    float2 position,
    half4 currentColor,
    float2 size,
    float time,
    float intensity
) {
    if (currentColor.a <= half(0.01)) {
        return currentColor;
    }
    float2 uv = position / max(size, float2(1.0));
    float diag = uv.x * 0.8 + uv.y * 0.6;
    float sweepPos = fract(time * 0.22);
    float band = exp(-pow((diag - sweepPos) * 7.5, 2.0));
    float rim = smoothstep(0.35, 0.95, length(uv - float2(0.5)));
    half highlight = half(clamp((band * 0.65 + rim * 0.15) * intensity, 0.0, 0.75));
    return half4(currentColor.rgb + highlight * currentColor.a, currentColor.a);
}

/// Gentle water-surface shimmer for floating 3D Sanctuary dioramas.
[[ stitchable ]] float2 waterRipple(
    float2 position,
    float2 size,
    float time,
    float amplitude
) {
    float2 uv = position / max(size, float2(1.0));
    // Restrict subtle shimmer to the lower water/mist portion of the diorama.
    float mask = smoothstep(0.45, 0.95, uv.y);
    float dx = sin(uv.y * 28.0 + time * 1.8) * amplitude * mask;
    float dy = cos(uv.x * 22.0 - time * 1.4) * (amplitude * 0.45) * mask;
    return float2(position.x + dx, position.y + dy);
}
```

- [ ] **Step 5: Create `Yoga1/DesignSystem/SanctuaryGlass.swift` & upgrade `Card3DTilt.swift`**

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
                .overlay(shape.strokeBorder(palette.border, lineWidth: 1))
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

    @State private var startDate = Date()

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let moving = animate && !reduceMotion

        TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: !moving)) { timeline in
            let elapsed = moving ? Float(timeline.date.timeIntervalSince(startDate)) : 0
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
            .visualEffect { content, proxy in
                content.colorEffect(
                    ShaderLibrary.sanctuaryAurora(
                        .float2(proxy.size),
                        .float(elapsed),
                        .color(palette.primaryAccent),
                        .color(palette.secondaryAccent)
                    )
                )
            }
        }
        .ignoresSafeArea()
        .animation(reduceMotion ? nil : .easeInOut(duration: 9).repeatForever(autoreverses: true), value: animate)
    }
}
```

Upgrade `Yoga1/Views/Components/Card3DTilt.swift` to add dynamic specular glare + shadow shift tracking drag tilt:
```swift
internal import SwiftUI

internal struct Card3DTiltModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragOffset: CGSize = .zero
    internal let maxTilt: Double
    internal let cornerRadius: CGFloat
    internal let specularGlare: Bool

    internal init(maxTilt: Double = 12.0, cornerRadius: CGFloat = 24.0, specularGlare: Bool = true) {
        self.maxTilt = maxTilt
        self.cornerRadius = cornerRadius
        self.specularGlare = specularGlare
    }

    internal func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            let normX = dragOffset.width / 60.0
            let normY = dragOffset.height / 24.0
            let glareOpacity = specularGlare ? min(0.28, (abs(normX) + abs(normY)) * 0.22 + 0.04) : 0.0

            content
                .overlay {
                    if specularGlare {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [.clear, .white.opacity(glareOpacity), .clear],
                                    startPoint: UnitPoint(x: 0.2 + normX * 0.4, y: 0.1 + normY * 0.3),
                                    endPoint: UnitPoint(x: 0.8 + normX * 0.4, y: 0.9 + normY * 0.3)
                                )
                            )
                            .allowsHitTesting(false)
                    }
                }
                .rotation3DEffect(
                    .degrees(Double(dragOffset.width / maxTilt)),
                    axis: (x: 0.0, y: 1.0, z: 0.0),
                    anchor: .center,
                    perspective: 0.5
                )
                .rotation3DEffect(
                    .degrees(Double(-dragOffset.height / maxTilt)),
                    axis: (x: 1.0, y: 0.0, z: 0.0),
                    anchor: .center,
                    perspective: 0.5
                )
                .shadow(
                    color: .black.opacity(0.18),
                    radius: 14,
                    x: -dragOffset.width * 0.12,
                    y: 8 - dragOffset.height * 0.12
                )
                .simultaneousGesture(
                    DragGesture(minimumDistance: 28)
                        .onChanged { value in
                            let width = value.translation.width
                            let height = value.translation.height
                            guard abs(width) >= abs(height) * 0.55 else { return }
                            dragOffset = CGSize(
                                width: min(max(width, -60), 60),
                                height: min(max(height * 0.35, -24), 24)
                            )
                        }
                        .onEnded { _ in
                            withAnimation(.spring(response: 0.45, dampingFraction: 0.65)) {
                                dragOffset = .zero
                            }
                        }
                )
        }
    }
}

internal extension View {
    func card3DTilt(maxTilt: Double = 12.0, cornerRadius: CGFloat = 24.0, specularGlare: Bool = true) -> some View {
        modifier(Card3DTiltModifier(maxTilt: maxTilt, cornerRadius: cornerRadius, specularGlare: specularGlare))
    }
}
```

- [ ] **Step 6: Update `AnimatedGradientBackground.swift`, `LevelRing.swift`, and `YogaApp.swift`**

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
(replacing `.preferredColorScheme(.dark)`). Also ensure `#Preview` blocks in modified views inject `.environment(ThemeManager.shared)`.

- [ ] **Step 7: Run tests to verify pass (Metal shaders compile cleanly + `ThemeManagerTests` pass)**

Run:
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project Yoga1.xcodeproj -scheme Yoga1 -destination 'platform=iOS Simulator,id=90F8DCDF-E501-4569-B3A5-943E31118175' -only-testing:Yoga1Tests/ThemeManagerTests
```
Expected: PASS (2/2 tests in `ThemeManagerTests`, 0 Metal/Swift warnings).

- [ ] **Step 8: Commit**

```bash
git add Yoga1/DesignSystem/SanctuaryTheme.swift Yoga1/DesignSystem/SanctuaryTypography.swift Yoga1/DesignSystem/SanctuaryShaders.metal Yoga1/DesignSystem/SanctuaryGlass.swift Yoga1/Views/Components/Card3DTilt.swift Yoga1/Views/Components/AnimatedGradientBackground.swift Yoga1/Views/Components/LevelRing.swift Yoga1/Core/YogaApp.swift Yoga1Tests/ThemeManagerTests.swift
git commit -m "feat(design): add Dual Sanctuary ThemeManager, Metal shaders, specular 3D tilt, and Liquid Glass"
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

- [ ] **Step 3: Create `Yoga1/Domain/SanctuaryStage.swift` & `Yoga1/Domain/AchievementCatalog.swift`**

`Yoga1/Domain/SanctuaryStage.swift`:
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

`Yoga1/Domain/AchievementCatalog.swift`:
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

- [ ] **Step 4: Wire into `AchievementShareCard.swift`, `LegacyStateMigrator.swift`, `AppState.swift`, and `Localizable.xcstrings`**

1. Remove lines 161–234 (`struct AchievementDefinition`) from `Yoga1/Views/Components/AchievementShareCard.swift` and update `AchievementCard` gradient to use Dual Sanctuary colors (`SanctuaryPalette.night.primaryAccent` / `secondaryAccent`).
2. In `Yoga1/Persistence/LegacyStateMigrator.swift`, delegate `sanctuaryStage(forXP:)` to `SanctuaryStage.stage(forXP: xp).rawValue`.
3. In `Yoga1/Core/AppState.swift`, inside `completeSession(...)` after `updateStreak()`, unlock via:
```swift
        for key in AchievementDefinition.newlyUnlockedKeys(for: self) {
            unlockAchievement(key)
        }
```
4. Add complete `en` and `ru` keys in `Yoga1/Localizable.xcstrings` for `theme.mode.auto/day/night`, `sanctuary.stage.1..6.title/subtitle`, `ach.cat.*`, and all 10 new `achievement.*` + `.desc` entries.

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

### Task 3: Floating 3D `SanctuaryView` & Interactive Spinning `3D Trophy Vault`

**Files:**
- Create: `Yoga1/Views/Sanctuary/SanctuaryParticleCanvas.swift`
- Create: `Yoga1/Views/Sanctuary/TrophyMedallion3DView.swift`
- Create: `Yoga1/Views/Sanctuary/SanctuaryView.swift`
- Create: `Yoga1/Views/Sanctuary/TrophyVaultView.swift`

**Interfaces:**
- Consumes: `AppState`, `ThemeManager`, `SanctuaryStage`, `AchievementDefinition`, `AchievementShareSheet`, `SanctuaryShaders.metal` (`specularFoil`, `waterRipple`), `.sanctuaryGlass`, `.card3DTilt`.
- Produces: `TrophyMedallion3DView: View`, `SanctuaryView: View`, `TrophyVaultView: View` (each file < 250 lines, 0 SwiftLint errors).

- [ ] **Step 1: Create `Yoga1/Views/Sanctuary/SanctuaryParticleCanvas.swift`**

`TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion))` + `Canvas` rendering 18 deterministic particles (warm blossom petals in Day mode, luminous firefly sparks in Night mode) with static serene layout when `reduceMotion` is true.

- [ ] **Step 2: Create `Yoga1/Views/Sanctuary/TrophyMedallion3DView.swift` (Interactive 360° Spinning 3D Medal)**

```swift
internal import SwiftUI

/// Interactive 360° spinning 3D trophy medallion inspired by Apple Fitness+ awards.
struct TrophyMedallion3DView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let achievement: AchievementDefinition
    let isUnlocked: Bool
    let progress: Double
    let size: CGFloat
    let interactiveSpin: Bool

    @State private var yawDegrees: Double = 0
    @State private var pitchDegrees: Double = 0
    @State private var shimmerStart = Date()

    init(
        achievement: AchievementDefinition,
        isUnlocked: Bool,
        progress: Double,
        size: CGFloat = 180,
        interactiveSpin: Bool = true
    ) {
        self.achievement = achievement
        self.isUnlocked = isUnlocked
        self.progress = progress
        self.size = size
        self.interactiveSpin = interactiveSpin
    }

    private var normalizedYaw: Double {
        let mod = yawDegrees.truncatingRemainder(dividingBy: 360)
        return mod < 0 ? mod + 360 : mod
    }

    private var showingBack: Bool {
        normalizedYaw > 90 && normalizedYaw < 270
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion || !isUnlocked)) { timeline in
            let elapsed = (isUnlocked && !reduceMotion)
                ? Float(timeline.date.timeIntervalSince(shimmerStart))
                : 0
            ZStack {
                // Multi-layer metallic depth rim
                ForEach(0..<4, id: \.self) { layer in
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: isUnlocked
                                    ? achievement.gradient
                                    : [palette.border, palette.surface],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: size, height: size)
                        .offset(zOffsetForLayer(layer))
                        .opacity(layer == 0 ? 1 : 0.35)
                }

                if showingBack {
                    backFace(palette: palette)
                        .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
                } else {
                    frontFace(palette: palette, elapsed: elapsed)
                }
            }
            .frame(width: size, height: size)
            .rotation3DEffect(.degrees(yawDegrees), axis: (x: 0, y: 1, z: 0), perspective: 0.45)
            .rotation3DEffect(.degrees(pitchDegrees), axis: (x: 1, y: 0, z: 0), perspective: 0.45)
            .shadow(color: (achievement.gradient.first ?? palette.primaryAccent).opacity(isUnlocked ? 0.35 : 0.12), radius: 18, y: 10)
            .gesture(
                interactiveSpin ? DragGesture(minimumDistance: 6)
                    .onChanged { value in
                        yawDegrees += Double(value.translation.width) * 0.08
                        let clampedPitch = min(max(-Double(value.translation.height) * 0.08, -18), 18)
                        pitchDegrees = clampedPitch
                    }
                    .onEnded { value in
                        let velocitySpin = Double(value.predictedEndTranslation.width - value.translation.width) * 0.35
                        withAnimation(.spring(response: 0.6, dampingFraction: 0.72)) {
                            let target = yawDegrees + velocitySpin
                            yawDegrees = (target / 360.0).rounded() * 360.0
                            pitchDegrees = 0
                        }
                        HapticsManager.shared.playLightImpact()
                    } : nil
            )
            .onTapGesture {
                guard interactiveSpin else { return }
                withAnimation(.spring(response: 0.6, dampingFraction: 0.72)) {
                    yawDegrees += 180
                }
                HapticsManager.shared.playLightImpact()
            }
        }
    }

    private func zOffsetForLayer(_ layer: Int) -> CGSize {
        let sign = normalizedYaw > 180 ? -1.0 : 1.0
        return CGSize(width: CGFloat(Double(layer) * 1.4 * sign), height: CGFloat(layer) * 0.8)
    }

    private func frontFace(palette: SanctuaryPalette, elapsed: Float) -> some View {
        let assetName = achievement.id.replacingOccurrences(of: ".", with: "_")
        return ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: isUnlocked
                            ? achievement.gradient.map { $0.opacity(0.26) }
                            : [palette.surface, palette.secondaryBackground],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            if UIImage(named: assetName) != nil {
                Image(assetName)
                    .resizable()
                    .scaledToFit()
                    .padding(size * 0.14)
                    .saturation(isUnlocked ? 1 : 0)
                    .opacity(isUnlocked ? 1 : 0.38)
            } else {
                Image(systemName: achievement.icon)
                    .font(.system(size: size * 0.36, weight: .bold))
                    .foregroundStyle(isUnlocked ? palette.primaryAccent : palette.textSecondary)
            }
            Circle()
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.65), (achievement.gradient.first ?? palette.primaryAccent).opacity(0.45)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 2.5
                )
        }
        .clipShape(Circle())
        .visualEffect { content, proxy in
            content.colorEffect(
                ShaderLibrary.specularFoil(
                    .float2(proxy.size),
                    .float(elapsed),
                    .float(isUnlocked ? 1.0 : 0.0)
                )
            )
        }
    }

    private func backFace(palette: SanctuaryPalette) -> some View {
        ZStack {
            Circle().fill(palette.elevatedSurface)
            Circle().strokeBorder(palette.primaryAccent.opacity(0.45), lineWidth: 2.5)
            VStack(spacing: 6) {
                Text(achievement.category.title.uppercased())
                    .font(.system(size: max(9, size * 0.065), weight: .black, design: .rounded))
                    .tracking(1.2)
                    .foregroundStyle(palette.primaryAccent)
                Text(isUnlocked ? L("Unlocked") : L("%lld%%", Int(progress * 100)))
                    .font(.system(size: max(12, size * 0.11), weight: .bold, design: .rounded))
                    .foregroundStyle(palette.textPrimary)
                Text("Yoga Coach & relax")
                    .font(.system(size: max(8, size * 0.055), weight: .medium, design: .serif))
                    .foregroundStyle(palette.textSecondary)
            }
            .padding(12)
        }
    }
}
```

- [ ] **Step 3: Create `Yoga1/Views/Sanctuary/SanctuaryView.swift` & `Yoga1/Views/Sanctuary/TrophyVaultView.swift`**

1. **`SanctuaryView.swift`**:
   - Floating isometric 3D diorama hero (`sanctuary_stage_<rawValue>` image with subtle levitation float `offset(y:)` + `waterRipple` GPU shader when `!reduceMotion`, `SanctuaryParticleCanvas` overlay, soft ground shadow underneath, and serif stage title + subtitle).
   - Quick Day/Night ambiance preview button inside the diorama header.
   - XP evolution card toward `stage.nextStage`.
   - Horizontal 6-stage diorama strip letting user preview unlocked stages or see XP milestones for locked ones.
   - Prominent `.sanctuaryGlass` entry card into `TrophyVaultView` showing unlocked count (`\(app.earnedAchievements.count) / \(AchievementDefinition.allAchievements.count)`).
2. **`TrophyVaultView.swift`**:
   - Category filter chips (`All` + `AchievementCategory.allCases`).
   - 2-column `LazyVGrid` where each cell renders a compact `TrophyMedallion3DView(size: 86, interactiveSpin: false)` inside a `.sanctuaryGlass` card with `.card3DTilt(maxTilt: 8, cornerRadius: 22, specularGlare: true)` and progress bar.
   - Tapping any badge opens a dedicated 3D inspection sheet featuring the full-size `TrophyMedallion3DView(size: 200, interactiveSpin: true)` (360° drag-to-spin + flip back face) and a `Share` button launching `AchievementShareSheet`.

- [ ] **Step 4: Verify build, SwiftLint, and `Yoga1Tests`**

Run:
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --quiet Yoga1/Views/Sanctuary/ 2>&1 | grep ": error:" || echo "ZERO_SWIFTLINT_ERRORS"
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project Yoga1.xcodeproj -scheme Yoga1 -destination 'platform=iOS Simulator,id=90F8DCDF-E501-4569-B3A5-943E31118175' -only-testing:Yoga1Tests
```
Expected: `ZERO_SWIFTLINT_ERRORS` and `TEST SUCCEEDED`.

- [ ] **Step 5: Commit**

```bash
git add Yoga1/Views/Sanctuary/SanctuaryParticleCanvas.swift Yoga1/Views/Sanctuary/TrophyMedallion3DView.swift Yoga1/Views/Sanctuary/SanctuaryView.swift Yoga1/Views/Sanctuary/TrophyVaultView.swift
git commit -m "feat(ui): build floating 3D Sanctuary diorama and spinning 3D Trophy Vault"
```

---

### Task 4A: Generate & Bundle Core 3D Art Pack (14 Assets: V3 3D AppIcon + 6 Sanctuary 3D Dioramas + 4 Program Covers + Studio Hero)

**Files:**
- Modify: `Yoga1/Assets.xcassets/AppIcon.appiconset/` (`AppIcon.png`, `AppIcon-Dark.png`, `AppIcon-Tinted.png`, `Contents.json`)
- Create: `Yoga1/Assets.xcassets/sanctuary_stage_1.imageset/` … `sanctuary_stage_6.imageset/`
- Create: `Yoga1/Assets.xcassets/program_adaptive.imageset/`, `program_flexibility.imageset/`, `program_strength.imageset/`, `program_calm.imageset/`
- Update: `Yoga1/Assets.xcassets/studio_hero.imageset/`

- [ ] **Step 1: Generate V3 3D AppIcon (`AppIcon.png`, `AppIcon-Dark.png`, `AppIcon-Tinted.png`) via `image-generator` (Nano Banana)**

Sculpted 3D sanctuary aesthetic, zero text:
- `AppIcon.png`: frosted jade glass lotus resting in a smooth warm terracotta & stoneware arch on warm alabaster cream radial backdrop, soft studio rim lighting, centered 1024×1024.
- `AppIcon-Dark.png`: luminous emerald-jade crystal lotus inside matte obsidian stoneware arch with subtle warm gold rim glow on deep charcoal `#0C1110` backdrop.
- `AppIcon-Tinted.png`: clean high-contrast monochrome light-gray/white sculptural lotus silhouette on pure black background for iOS tinted Home Screen rendering.
Update `AppIcon.appiconset/Contents.json` with all 3 entries (`universal`, `dark`, `tinted`).

- [ ] **Step 2: Generate 6 Floating Isometric 3D Sanctuary Dioramas + 4 3D Program Covers + 3D Studio Hero via `image-generator`**

Use unified Cinema4D/Octane 3D miniature diorama style (clay/wood/jade/water/frosted-glass materials, soft volumetric lighting, floating island silhouette with gentle water/mist base for `waterRipple` shader, zero embedded text):
1. `sanctuary_stage_1`: miniature floating moss stone bowl with glowing jade lotus sprout.
2. `sanctuary_stage_2`: isometric 3D Zen stone courtyard floating island with raked sand, lantern, and sage bonsai.
3. `sanctuary_stage_3`: lush isometric 3D bamboo grove floating island with wooden meditation deck and sunlit morning mist.
4. `sanctuary_stage_4`: isometric 3D tranquil lotus pond floating island with pastel lotus blooms, stepping stones, and water reflections.
5. `sanctuary_stage_5`: minimalist open-air 3D cedar yoga pavilion perched over drifting clouds and calm reflecting pool.
6. `sanctuary_stage_6`: eternal 3D sanctuary temple courtyard floating island bathed in twilight jade luminescence and warm golden lanterns.
7. `program_adaptive`, `program_flexibility`, `program_strength`, `program_calm`, `studio_hero`: sculpted 3D studio environments matching each program's focus.

- [ ] **Step 3: Bundle PNGs into `Assets.xcassets` (`1024×1024` or `1280×720` for `studio_hero`) with valid `Contents.json` and verify**

- [ ] **Step 4: Commit**

```bash
git add Yoga1/Assets.xcassets/AppIcon.appiconset Yoga1/Assets.xcassets/sanctuary_stage_*.imageset Yoga1/Assets.xcassets/program_*.imageset Yoga1/Assets.xcassets/studio_hero.imageset
git commit -m "art(assets): bundle V3 3D AppIcon, 6 Sanctuary 3D dioramas, program covers, and studio hero"
```

---

### Task 4B: Generate & Bundle 3D Scenes for Meditation, Breathing, Quests & Onboarding (16 Assets)

**Files:**
- Create: `Yoga1/Assets.xcassets/med_cat_morning.imageset/`, `med_cat_focus.imageset/`, `med_cat_sleep.imageset/`, `med_cat_stress.imageset/`, `med_cat_anxiety.imageset/`, `med_cat_gratitude.imageset/`
- Create: `Yoga1/Assets.xcassets/breath_box.imageset/`, `breath_deep.imageset/`, `breath_fire.imageset/`
- Create: `Yoga1/Assets.xcassets/quest_1.imageset/`, `quest_2.imageset/`, `quest_3.imageset/`
- Create: `Yoga1/Assets.xcassets/onb_welcome.imageset/`, `onb_goal.imageset/`, `onb_sanctuary.imageset/`, `onb_ready.imageset/`

- [ ] **Step 1: Generate 6 Meditation Category 3D Scenes + 3 Breathing 3D Sculptures via `image-generator`**

Cohesive 3D miniature sculpture / environment style (zero text):
- `med_cat_morning`: warm golden sunrise light over ceramic incense bowl and sage hills.
- `med_cat_focus`: floating sapphire-glass crystal prism balanced over smooth dark slate stones.
- `med_cat_sleep`: glowing crescent moonstone resting on velvety indigo clouds and tranquil water.
- `med_cat_stress`: jade leaves floating gently above rippled Zen sand pool.
- `med_cat_anxiety`: soft rose-quartz sphere emitting calm warm amber aura in dark obsidian alcove.
- `med_cat_gratitude`: luminous lotus lantern surrounded by floating golden fireflies.
- `breath_box`: glowing translucent cyan glass cube suspended in calm mist (4-4-4-4 visual metaphor).
- `breath_deep`: smooth layered jade waves flowing around a floating pearl orb.
- `breath_fire`: warm terracotta & amber sculpted flame crystal radiating gentle energy rings.

- [ ] **Step 2: Generate 3 Quest 3D Emblems + 4 Onboarding 3D Hero Scenes via `image-generator`**

- `quest_1`, `quest_2`, `quest_3`: sculpted 3D challenge talismans (flame lotus, wind ribbon crystal, lightning jade crest).
- `onb_welcome`, `onb_goal`, `onb_sanctuary`, `onb_ready`: hero 3D illustrations for onboarding welcome, goal selection, living sanctuary preview, and ready-to-begin screen.

- [ ] **Step 3: Bundle all 16 PNGs into `Assets.xcassets` (`1024×1024`) with valid `Contents.json` and verify non-empty PNGs**

- [ ] **Step 4: Commit**

```bash
git add Yoga1/Assets.xcassets/med_cat_*.imageset Yoga1/Assets.xcassets/breath_*.imageset Yoga1/Assets.xcassets/quest_*.imageset Yoga1/Assets.xcassets/onb_*.imageset
git commit -m "art(assets): bundle 16 3D scenes for Meditation, Breathing, Quests, and Onboarding"
```

---

### Task 4C: Generate & Bundle 10 Sculpted 3D Trophy Medals & 24 Missing Pose Animation Frames (34 Assets)

**Files:**
- Create: 10 trophy `.imageset` folders (`achievement_streak_14`, `achievement_minutes_60`, `achievement_minutes_300`, `achievement_minutes_1000`, `achievement_night_owl`, `achievement_mastery_10`, `achievement_mastery_all`, `achievement_ai_precision_90`, `achievement_sanctuary_grove`, `achievement_sanctuary_eternal`)
- Create: 24 pose animation `.imageset` folders (`<key>_1.imageset` & `<key>_2.imageset`) for: `warrior_i`, `warrior_ii`, `boat`, `plank`, `seated_forward_bend`, `seated_twist`, `triangle`, `utkatasana`, `bakasana`, `camel`, `half_moon`, `pigeon`.

- [ ] **Step 1: Generate 10 Sculpted 3D Trophy Medals via `image-generator` (Nano Banana)**

Match Apple Fitness+ / FoodTracker 3D Trophy Vault emblem aesthetic: brushed gold, frosted jade crystal, terracotta enamel, and obsidian rim circular medallions centered cleanly with zero text.

- [ ] **Step 2: Generate 24 Pose Animation Phase Frames (`<key>_1`, `<key>_2`) for the 12 Static-Only Poses**

Inspect each base `<key>.imageset` image first so `<key>_1` (entry/setup phase) and `<key>_2` (mid-transition phase) match the exact pose figure lighting, palette, and circular framing used by `AnimatedPoseView`.

- [ ] **Step 3: Bundle all 34 PNGs into `Assets.xcassets` and verify 20/20 animated poses + 18/18 trophy medals**

- [ ] **Step 4: Commit**

```bash
git add Yoga1/Assets.xcassets/achievement_*.imageset Yoga1/Assets.xcassets/*_1.imageset Yoga1/Assets.xcassets/*_2.imageset
git commit -m "art(assets): bundle 10 3D Trophy medals and 24 pose animation frames"
```

---

### Task 5: Redesign `MainTabView` & `TodayView` (Dual Sanctuary + Floating Garden Preview + Liquid Glass)

**Files:**
- Modify: `Yoga1/Views/Tabs/MainTabView.swift`
- Modify: `Yoga1/Views/Tabs/TodayView.swift`
- Create: `Yoga1/Views/Tabs/TodayPlanCardView.swift`
- Create: `Yoga1/Views/Tabs/TodayBentoComponents.swift`

- [ ] **Step 1: Update `MainTabView.swift` to use `ThemeManager` tint**

Read `@Environment(ThemeManager.self)` and `@Environment(\.colorScheme)`, set `.tint(palette.primaryAccent)`.

- [ ] **Step 2: Extract `TodayPlanCardView.swift` & `TodayBentoComponents.swift` and apply Dual Sanctuary 3D Design System**

1. `TodayPlanCardView.swift`: serif practice title (`SanctuaryFont.serifTitle(24)`), `.sanctuaryGlass(cornerRadius: 28)`, `.card3DTilt(specularGlare: true)`, Day/Night-adaptive text (`palette.textPrimary` / `palette.textSecondary`), high-contrast CTA button.
2. `TodayBentoComponents.swift`:
   - `SanctuaryPreviewCard`: floating 3D diorama preview (`sanctuary_stage_N`), stage title, XP bar, and `NavigationLink` into `SanctuaryView`.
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
git commit -m "feat(ui): redesign MainTabView and TodayView with Dual Sanctuary and 3D garden preview"
```

---

### Task 6: Redesign Remaining Screens & Wire 3D Art Pack (`Programs`, `Studio`, `Progress`, `Profile`, `Meditation`, `Breathing`, `Quests`, `Onboarding`)

**Files:**
- Modify: `Yoga1/Views/Tabs/ProgramsTabView.swift`
- Modify: `Yoga1/Views/Yoga/SessionStudioView.swift`
- Modify: `Yoga1/Views/Features/JournalView.swift`
- Create: `Yoga1/Views/Features/PoseMasteryCardView.swift`
- Modify: `Yoga1/Views/Tabs/MoreTabView.swift`
- Modify: `Yoga1/Views/Tabs/ProfileStatsGridView.swift`
- Modify: `Yoga1/Views/Tabs/ProfileAchievementsCarouselView.swift`
- Modify: `Yoga1/Views/Meditation/MeditationLibraryView.swift`
- Modify: `Yoga1/Views/Meditation/MeditationPlayerView.swift`
- Modify: `Yoga1/Views/Features/BreathCoachView.swift`
- Modify: `Yoga1/Views/Features/ChallengeArenaView.swift`
- Modify: `Yoga1/Views/Onboarding/OnboardingStepsView.swift`
- Modify: `Yoga1/Localizable.xcstrings`

- [ ] **Step 1: Redesign `ProgramsTabView.swift` & `SessionStudioView.swift`**

1. `ProgramsTabView.swift`: replace solid `Color.black` with `SanctuaryBackdropView`, render `program_adaptive`/`program_flexibility`/`program_strength`/`program_calm` 3D cover headers with `.sanctuaryGlass`, `.card3DTilt`, `SanctuaryFont.serifTitle`, and Day/Night text colors.
2. `SessionStudioView.swift`: apply Dual Sanctuary palette to the refreshed 3D `studio_hero` banner, segmented picker, category filter chips, and pose rows.

- [ ] **Step 2: Redesign `JournalView.swift`, extract `PoseMasteryCardView.swift`, and update `MoreTabView` / `Profile*`**

1. Extract `PoseMasteryCardView.swift` from `JournalView.swift` (using `practicedPoses`/`practicedCount`/`isPracticed` to clear SwiftLint `inclusive_language` warnings), update Swift Charts colors/axes to `SanctuaryPalette`, and add a quick link to `SanctuaryView`.
2. In `MoreTabView.swift`, add the **Appearance** segmented picker (`Auto / Day / Night`) bound to `ThemeManager` and a **Living Sanctuary & 3D Trophy Vault** card linking to `SanctuaryView` and `TrophyVaultView` (`X / 18`). Update `ProfileStatsGridView` and `ProfileAchievementsCarouselView` (using `TrophyMedallion3DView` compact medals) for Day/Night contrast.

- [ ] **Step 3: Wire New 3D Art Pack into `Meditation`, `BreathCoachView`, `ChallengeArenaView` & `OnboardingStepsView`**

1. `MeditationLibraryView.swift` & `MeditationPlayerView.swift`: display `med_cat_<category.rawValue>` 3D scenes on category/featured cards and behind the player's breathing orb + Dual Sanctuary palette.
2. `BreathCoachView.swift`: display `breath_box`/`breath_deep`/`breath_fire` (`pattern.titleKey.replacingOccurrences(of: ".", with: "_")`) 3D artwork on pattern selector cards and integrate `.sanctuaryGlass` + `SanctuaryPalette`.
3. `ChallengeArenaView.swift`: display `quest_1`/`quest_2`/`quest_3` (`quest.keyPrefix.replacingOccurrences(of: ".", with: "_")`) 3D emblems on quest cards with `.card3DTilt(specularGlare: true)` and `.sanctuaryGlass`.
4. `OnboardingStepsView.swift`: wire `onb_welcome`, `onb_goal`, `onb_sanctuary`, and `onb_ready` 3D hero illustrations into the onboarding steps with `SanctuaryFont.serifDisplay`.
5. Update `Localizable.xcstrings` with EN + RU keys for `"Appearance"`, `"Living Sanctuary"`, `"3D Trophy Vault"`, `"Explore Vault"`, `"Next Stage"`, `"Maximum stage reached"`, `"Unlocked"`, `"All"`.

- [ ] **Step 4: Verify `SwiftLint` 0 errors and `Yoga1Tests` pass**

Run:
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --quiet 2>&1 | grep ": error:" || echo "ZERO_SWIFTLINT_ERRORS"
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project Yoga1.xcodeproj -scheme Yoga1 -destination 'platform=iOS Simulator,id=90F8DCDF-E501-4569-B3A5-943E31118175' -only-testing:Yoga1Tests
```
Expected: `ZERO_SWIFTLINT_ERRORS` and `TEST SUCCEEDED`.

- [ ] **Step 5: Commit**

```bash
git add Yoga1/Views/Tabs/ProgramsTabView.swift Yoga1/Views/Yoga/SessionStudioView.swift Yoga1/Views/Features/JournalView.swift Yoga1/Views/Features/PoseMasteryCardView.swift Yoga1/Views/Tabs/MoreTabView.swift Yoga1/Views/Tabs/ProfileStatsGridView.swift Yoga1/Views/Tabs/ProfileAchievementsCarouselView.swift Yoga1/Views/Meditation/MeditationLibraryView.swift Yoga1/Views/Meditation/MeditationPlayerView.swift Yoga1/Views/Features/BreathCoachView.swift Yoga1/Views/Features/ChallengeArenaView.swift Yoga1/Views/Onboarding/OnboardingStepsView.swift Yoga1/Localizable.xcstrings
git commit -m "feat(ui): apply Dual Sanctuary 3D design and 3D art across all tabs and modules"
```

---

### Task 7: Full 64-Asset Integrity Tests & Wave 2 Verification Gate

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

    func testAll6SanctuaryStagesAndProgramAndStudioCoversExist() {
        for stage in SanctuaryStage.allCases {
            XCTAssertNotNil(UIImage(named: stage.assetName), "Missing \(stage.assetName)")
        }
        for cover in ["program_adaptive", "program_flexibility", "program_strength", "program_calm", "studio_hero"] {
            XCTAssertNotNil(UIImage(named: cover), "Missing \(cover)")
        }
    }

    func testAll18AchievementMedalsExist() {
        XCTAssertEqual(AchievementDefinition.allAchievements.count, 18)
        for def in AchievementDefinition.allAchievements {
            let assetName = def.id.replacingOccurrences(of: ".", with: "_")
            XCTAssertNotNil(UIImage(named: assetName), "Missing trophy badge \(assetName)")
        }
    }

    func testAllMeditationBreathingQuestAndOnboarding3DAssetsExist() {
        for category in MeditationCategory.allCases {
            let name = "med_cat_\(category.rawValue)"
            XCTAssertNotNil(UIImage(named: name), "Missing \(name)")
        }
        for pattern in YogaLibrary.breathPatterns {
            let name = pattern.titleKey.replacingOccurrences(of: ".", with: "_")
            XCTAssertNotNil(UIImage(named: name), "Missing \(name)")
        }
        for quest in YogaLibrary.quests {
            let name = quest.keyPrefix.replacingOccurrences(of: ".", with: "_")
            XCTAssertNotNil(UIImage(named: name), "Missing \(name)")
        }
        for onb in ["onb_welcome", "onb_goal", "onb_sanctuary", "onb_ready"] {
            XCTAssertNotNil(UIImage(named: onb), "Missing \(onb)")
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
- All `Yoga1Tests` PASS (`ThemeManagerTests`, `SanctuaryAndAchievementsTests`, `AssetCatalogIntegrityTests`, and all Wave 1 suites)
- `ZERO_APP_WARNINGS`
- `ZERO_SWIFTLINT_ERRORS`
- `firebase/functions` `npm test` 1/1 passed

- [ ] **Step 3: Commit `AssetCatalogIntegrityTests.swift`**

```bash
git add Yoga1Tests/AssetCatalogIntegrityTests.swift
git commit -m "test(assets): verify all 64 new 3D assets, 20 animated poses, and 18 trophy medals"
```
