internal import SwiftUI

internal struct Card3DTiltModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragOffset: CGSize = .zero
    internal let maxTilt: Double
    internal let cornerRadius: CGFloat

    internal init(maxTilt: Double = 12.0, cornerRadius: CGFloat = 24.0) {
        self.maxTilt = maxTilt
        self.cornerRadius = cornerRadius
    }

    internal func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            content
                .rotation3DEffect(
                    .degrees(Double(dragOffset.width / maxTilt)),
                    axis: (x: 0.0, y: 1.0, z: 0.0),
                    anchor: .center,
                    perspective: 0.5
                )
                .rotation3DEffect(
                    .degrees(Double(-dragOffset.height / maxTilt)),
                    axis: (x: 1.0, y: 0.0, z: 0.0),
                    anchor: .center,
                    perspective: 0.5
                )
                // Higher minimumDistance + vertical bias gate so ScrollView wins vertical pans.
                .simultaneousGesture(
                    DragGesture(minimumDistance: 28)
                        .onChanged { value in
                            let width = value.translation.width
                            let height = value.translation.height
                            // Let predominantly-vertical drags pass through to scroll.
                            guard abs(width) >= abs(height) * 0.55 else { return }
                            dragOffset = CGSize(
                                width: min(max(width, -60), 60),
                                height: min(max(height * 0.35, -24), 24)
                            )
                        }
                        .onEnded { _ in
                            withAnimation(.spring(response: 0.45, dampingFraction: 0.65)) {
                                dragOffset = .zero
                            }
                        }
                )
        }
    }
}

internal extension View {
    func card3DTilt(maxTilt: Double = 12.0, cornerRadius: CGFloat = 24.0) -> some View {
        self.modifier(Card3DTiltModifier(maxTilt: maxTilt, cornerRadius: cornerRadius))
    }
}
