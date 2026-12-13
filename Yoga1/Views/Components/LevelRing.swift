internal import SwiftUI

/// Circular progress ring displaying the user's current Yoga level.
struct LevelRing: View {
    let level: Int
    let progress: Double

    var body: some View {
        ZStack {
            Circle()
                .stroke(.white.opacity(0.15), lineWidth: 7)
            Circle()
                .trim(from: 0, to: CGFloat(progress))
                .stroke(Color.mint, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(level)")
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundStyle(.mint)
        }
        .animation(.easeOut(duration: 0.5), value: progress)
    }
}
