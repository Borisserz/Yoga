internal import SwiftUI

/// Ambient animated gradient backdrop with drifting stardust particles.
struct AnimatedGradientBackground: View {
    @Binding var animate: Bool

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            Circle()
                .fill(Color.purple.opacity(0.7))
                .frame(width: 300)
                .blur(radius: 120)
                .offset(x: animate ? 100 : -100, y: animate ? -200 : 0)

            Circle()
                .fill(Color.blue.opacity(0.6))
                .frame(width: 300)
                .blur(radius: 120)
                .offset(x: animate ? -100 : 100, y: animate ? 200 : 0)

            Circle()
                .fill(Color.mint.opacity(0.5))
                .frame(width: 250)
                .blur(radius: 100)
                .offset(x: animate ? 50 : -50, y: animate ? 0 : 200)

            // Drifting ambient stardust particles
            ForEach(0..<15, id: \.self) { i in
                Circle()
                    .fill(Color.white.opacity(0.08))
                    .frame(width: CGFloat((i % 3) + 3) * 2)
                    .blur(radius: 0.5)
                    .offset(
                        x: animate ? CGFloat((i * 27) % 320 - 160) : CGFloat((i * 13) % 320 - 160),
                        y: animate ? CGFloat((i * 19) % 600 - 300) : CGFloat((i * 31) % 600 - 300)
                    )
                    .animation(
                        .easeInOut(duration: Double((i % 5) + 6))
                        .repeatForever(autoreverses: true),
                        value: animate
                    )
            }
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 8).repeatForever(autoreverses: true), value: animate)
    }
}
