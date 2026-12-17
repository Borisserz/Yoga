internal import SwiftUI
import UIKit

enum SanctuaryFont {
    private static func scaled(_ base: CGFloat, textStyle: UIFont.TextStyle) -> CGFloat {
        let raw = UIFontMetrics(forTextStyle: textStyle).scaledValue(for: base)
        return min(max(raw, base * 0.9), base * 1.35)
    }

    static func serifDisplay(_ size: CGFloat = 30) -> Font {
        .system(size: scaled(size, textStyle: .largeTitle), weight: .bold, design: .serif)
    }

    static func serifTitle(_ size: CGFloat = 22) -> Font {
        .system(size: scaled(size, textStyle: .title2), weight: .semibold, design: .serif)
    }

    static func serifSubtitle(_ size: CGFloat = 15) -> Font {
        .system(size: scaled(size, textStyle: .subheadline), weight: .medium, design: .serif)
    }

    static func roundedTitle(_ size: CGFloat = 18) -> Font {
        .system(size: scaled(size, textStyle: .headline), weight: .bold, design: .rounded)
    }

    static func roundedMetric(_ size: CGFloat = 20) -> Font {
        .system(size: scaled(size, textStyle: .title3), weight: .bold, design: .rounded).monospacedDigit()
    }

    static func roundedBody(_ size: CGFloat = 14) -> Font {
        .system(size: scaled(size, textStyle: .body), weight: .medium, design: .rounded)
    }

    static func roundedCaption(_ size: CGFloat = 11) -> Font {
        .system(size: scaled(size, textStyle: .caption1), weight: .bold, design: .rounded)
    }
}
