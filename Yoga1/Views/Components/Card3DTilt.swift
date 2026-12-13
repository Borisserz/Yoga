internal import SwiftUI

internal struct Card3DTiltModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragOffset: CGSize = .zero
    internal let maxTilt: Double
    internal let cornerRadius: CGFloat
    internal let specularGlare: Bool

    internal init(maxTilt: Double = 12.0, cornerRadius: CGFloat = 24.0, specularGlare: Bool = true) {
        self.maxTilt = maxTilt
        self.cornerRadius = cornerRadius
        self.specularGlare = specularGlare
    }

    internal func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            let normX = dragOffset.width / 60.0
            let normY = dragOffset.height / 24.0
            let glareOpacity = specularGlare ? min(0.28, (abs(normX) + abs(normY)) * 0.22 + 0.04) : 0.0

            content
                .overlay {
                    if specularGlare {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [.clear, .white.opacity(glareOpacity), .clear],
                                    startPoint: UnitPoint(x: 0.2 + normX * 0.4, y: 0.1 + normY * 0.3),
                                    endPoint: UnitPoint(x: 0.8 + normX * 0.4, y: 0.9 + normY * 0.3)
                                )
                            )
                            .allowsHitTesting(false)
                    }
                }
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
                .shadow(
                    color: .black.opacity(0.18),
                    radius: 14,
                    x: -dragOffset.width * 0.12,
                    y: 8 - dragOffset.height * 0.12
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
    func card3DTilt(maxTilt: Double = 12.0, cornerRadius: CGFloat = 24.0, specularGlare: Bool = true) -> some View {
        modifier(Card3DTiltModifier(maxTilt: maxTilt, cornerRadius: cornerRadius, specularGlare: specularGlare))
    }
}
