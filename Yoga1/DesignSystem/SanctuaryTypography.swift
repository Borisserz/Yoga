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
