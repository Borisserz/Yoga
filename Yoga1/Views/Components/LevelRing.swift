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
        .animation(reduceMotion ? nil : .easeOut(duration: 0.5), value: clampedProgress)
    }
}
