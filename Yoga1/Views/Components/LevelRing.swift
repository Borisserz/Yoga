internal import SwiftUI

/// Circular progress ring displaying the user's current Yoga level.
struct LevelRing: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let level: Int
    let progress: Double

    private var clampedProgress: Double {
        progress.isFinite ? min(max(progress, 0), 1) : 0
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        GeometryReader { geo in
            let diameter = max(24, min(geo.size.width, geo.size.height))
            let stroke = max(3.5, min(8.0, diameter * 0.14))
            let fontSize = max(11, diameter * (level >= 10 ? 0.34 : 0.40))

            ZStack {
                Circle()
                    .stroke(palette.accentSurface, lineWidth: stroke)
                Circle()
                    .trim(from: 0, to: CGFloat(clampedProgress))
                    .stroke(palette.primaryAccent, style: StrokeStyle(lineWidth: stroke, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(level)")
                    .font(.system(size: fontSize, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(palette.primaryAccent)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .padding(stroke)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .animation(SanctuaryMotion.resolved(SanctuaryMotion.smooth, reduceMotion: reduceMotion), value: clampedProgress)
    }
}
