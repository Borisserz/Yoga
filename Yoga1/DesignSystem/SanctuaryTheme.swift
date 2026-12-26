import Foundation
import Observation
internal import SwiftUI

/// Concentric Apple HIG radius scale: hero(24) - padding(14) = inset(10).
enum SanctuaryRadius {
    static let hero: CGFloat = 24
    static let card: CGFloat = 16
    static let inset: CGFloat = 10
}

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

    var onPrimaryAccent: Color { isDark ? .black : .white }
    var accentSurface: Color { primaryAccent.opacity(isDark ? 0.16 : 0.10) }
    var subtleFill: Color { isDark ? Color(hex: 0x767680, alpha: 0.24) : Color(hex: 0x767680, alpha: 0.12) }
    var textTertiary: Color { isDark ? Color(hex: 0xEBEBF5, alpha: 0.34) : Color(hex: 0x3C3C43, alpha: 0.36) }

    // Semantic Apple Health-aligned accents (domain data only, never decorative gradients)
    var accentGold: Color { isDark ? Color(hex: 0xE5B869) : Color(hex: 0x9E6B1E) }
    var calmIndigo: Color { isDark ? Color(hex: 0x5E5CE6) : Color(hex: 0x5856D6) }
    var breathTeal: Color { isDark ? Color(hex: 0x40CBE0) : Color(hex: 0x1D8FA3) }
    var streakFlame: Color { isDark ? Color(hex: 0xFF9F0A) : Color(hex: 0xD97706) }
    var streakEmber: Color { isDark ? Color(hex: 0x3A3A3C) : Color(hex: 0xC7C7CC) }
    var accessibleTerracotta: Color { isDark ? Color(hex: 0xFF9F0A) : Color(hex: 0xC25E1A) }
    var destructiveRed: Color { isDark ? Color(hex: 0xFF453A) : Color(hex: 0xD70015) }
    var heatLow: Color { primaryAccent.opacity(isDark ? 0.55 : 0.45) }
    var heatMid: Color { primaryAccent }
    var heatHigh: Color { isDark ? Color(hex: 0xFF9F0A) : Color(hex: 0xD96B16) }

    /// Luminous airy Day palette (#F7F7F5 canvas, pure #FFFFFF surfaces, Deep Botanical Pine accent).
    static let day = SanctuaryPalette(
        isDark: false,
        background: Color(hex: 0xF7F7F5),
        secondaryBackground: Color(hex: 0xEFEFED),
        surface: Color(hex: 0xFFFFFF),
        elevatedSurface: Color(hex: 0xF2F2F0),
        primaryAccent: Color(hex: 0x1B6B56),
        secondaryAccent: Color(hex: 0xC26D1F),
        textPrimary: Color(hex: 0x111315),
        textSecondary: Color(hex: 0x3C3C43, alpha: 0.64),
        border: Color(hex: 0x3C3C43, alpha: 0.10),
        glassTint: Color.white.opacity(0.46)
    )

    /// Native iOS OLED Dark grouped palette (#000000 canvas, #1C1C1E/#2C2C2E surfaces, Luminous Eucalyptus accent).
    static let night = SanctuaryPalette(
        isDark: true,
        background: Color(hex: 0x000000),
        secondaryBackground: Color(hex: 0x141416),
        surface: Color(hex: 0x1C1C1E),
        elevatedSurface: Color(hex: 0x2C2C2E),
        primaryAccent: Color(hex: 0x34C698),
        secondaryAccent: Color(hex: 0xFF9F0A),
        textPrimary: Color(hex: 0xFFFFFF),
        textSecondary: Color(hex: 0xEBEBF5, alpha: 0.65),
        border: Color(hex: 0x545458, alpha: 0.45),
        glassTint: Color(hex: 0x34C698).opacity(0.12)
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

    func resetToDefault() {
        appearanceMode = .auto
        defaults.removeObject(forKey: Self.storageKey)
    }

    func palette(for colorScheme: ColorScheme) -> SanctuaryPalette {
        switch appearanceMode {
        case .day: return .day
        case .night: return .night
        case .auto: return colorScheme == .dark ? .night : .day
        }
    }

    /// Circadian automatic color scheme: bright Day mode (06:00–19:59) and true OLED Dark mode at night (20:00–05:59)
    /// when `appearanceMode == .auto`, while respecting explicit `.day` / `.night` overrides.
    func circadianColorScheme(at date: Date = Date()) -> ColorScheme {
        switch appearanceMode {
        case .day: return .light
        case .night: return .dark
        case .auto:
            let hour = Calendar.current.component(.hour, from: date)
            return (hour >= 6 && hour < 20) ? .light : .dark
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
