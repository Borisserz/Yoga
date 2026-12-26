internal import SwiftUI

/// Lightweight flat capsule progress bar with zero GeometryReader overhead.
struct SanctuaryProgressBar: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let progress: Double
    let tint: Color
    let trackColor: Color
    var height: CGFloat = 6

    private var clamped: CGFloat {
        guard progress.isFinite else { return 0 }
        return CGFloat(min(max(progress, 0), 1))
    }

    var body: some View {
        Capsule()
            .fill(trackColor)
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(tint)
                    .scaleEffect(x: clamped, y: 1, anchor: .leading)
            }
            .clipShape(Capsule())
            .frame(height: height)
            .animation(SanctuaryMotion.resolved(SanctuaryMotion.smooth, reduceMotion: reduceMotion), value: clamped)
    }
}
