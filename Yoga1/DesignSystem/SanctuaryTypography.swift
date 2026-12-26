internal import SwiftUI

/// Native Apple SF Pro Dynamic Type hierarchy with SF Rounded reserved strictly for live metrics & timers.
enum SanctuaryFont {
    static func serifDisplay(_ size: CGFloat = 30) -> Font {
        if size >= 28 {
            return .largeTitle.bold()
        } else if size >= 22 {
            return .title2.bold()
        }
        return .title3.bold()
    }

    static func serifTitle(_ size: CGFloat = 22) -> Font {
        if size >= 22 {
            return .title2.bold()
        } else if size >= 18 {
            return .title3.weight(.semibold)
        }
        return .headline
    }

    static func serifSubtitle(_ size: CGFloat = 15) -> Font {
        size >= 15 ? .subheadline : .footnote
    }

    static func roundedTitle(_ size: CGFloat = 18) -> Font {
        if size >= 17 {
            return .headline
        } else if size >= 14 {
            return .subheadline.weight(.semibold)
        }
        return .footnote.weight(.semibold)
    }

    static func roundedMetric(_ size: CGFloat = 20) -> Font {
        if size >= 34 {
            return .system(.largeTitle, design: .rounded).bold().monospacedDigit()
        } else if size >= 20 {
            return .system(.title2, design: .rounded).bold().monospacedDigit()
        } else if size >= 16 {
            return .system(.title3, design: .rounded).weight(.semibold).monospacedDigit()
        }
        return .system(.subheadline, design: .rounded).weight(.semibold).monospacedDigit()
    }

    static func roundedBody(_ size: CGFloat = 14) -> Font {
        if size >= 15 {
            return .body
        } else if size >= 13 {
            return .subheadline
        }
        return .footnote
    }

    static func roundedCaption(_ size: CGFloat = 11) -> Font {
        size >= 12 ? .footnote.weight(.medium) : .caption.weight(.medium)
    }

    static let heroTitle: Font = .title2.bold()
    static let sectionTitle: Font = .title3.bold()
    static let rowTitle: Font = .headline
    static let rowSubtitle: Font = .subheadline
    static let metadata: Font = .footnote
    static let metricHero: Font = .system(.largeTitle, design: .rounded).bold().monospacedDigit()
}
