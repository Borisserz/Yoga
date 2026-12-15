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
        glassTint: Color(hex: 0xFFFDF9).opacity(0.46),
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
