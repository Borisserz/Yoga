internal import SwiftUI

internal struct Card3DTiltModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @GestureState private var dragOffset: CGSize = .zero
    @State private var motion = MotionParallaxManager.shared
    @State private var isObservingGyro = false

    internal let maxTilt: Double
    internal let cornerRadius: CGFloat
    internal let specularGlare: Bool
    internal let enableGyro: Bool

    internal init(
        maxTilt: Double = 12.0,
        cornerRadius: CGFloat = 24.0,
        specularGlare: Bool = true,
        enableGyro: Bool = true
    ) {
        self.maxTilt = maxTilt
        self.cornerRadius = cornerRadius
        self.specularGlare = specularGlare
        self.enableGyro = enableGyro
    }

    nonisolated static func tiltDegrees(drag: CGFloat, maxDrag: CGFloat, maxTilt: Double) -> Double {
        guard drag.isFinite, maxDrag.isFinite, maxTilt.isFinite, maxDrag > 0 else { return 0 }
        return Double(drag / maxDrag) * maxTilt
    }

    internal func body(content: Content) -> some View {
        Group {
            if reduceMotion {
                content
            } else {
                tiltedContent(content)
            }
        }
        .onAppear { syncGyroObservation() }
        .onDisappear { stopGyroObservation() }
        .onChange(of: reduceMotion) { _, _ in syncGyroObservation() }
        .onChange(of: enableGyro) { _, _ in syncGyroObservation() }
    }

    private func tiltedContent(_ content: Content) -> some View {
        let gyroActive = enableGyro && isObservingGyro
        let gyroDegX = gyroActive ? motion.tiltX * 4.5 : 0.0
        let gyroDegY = gyroActive ? -motion.tiltY * 3.8 : 0.0
        let gyroNormX = gyroActive ? motion.tiltX * 0.45 : 0.0
        let gyroNormY = gyroActive ? motion.tiltY * 0.45 : 0.0

        let normX = Double(dragOffset.width / 60.0) + gyroNormX
        let normY = Double(dragOffset.height / 24.0) + gyroNormY
        let glareMax = colorScheme == .dark ? 0.22 : 0.14
        let glareOpacity = specularGlare ? min(glareMax, (abs(normX) + abs(normY)) * 0.16 + 0.03) : 0.0
        let glareTint = colorScheme == .dark ? Color.white : Color(hex: 0xFFF2D6)

        return content
            .overlay {
                if specularGlare {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [.clear, glareTint.opacity(glareOpacity), .clear],
                                startPoint: UnitPoint(x: 0.2 + normX * 0.4, y: 0.1 + normY * 0.3),
                                endPoint: UnitPoint(x: 0.8 + normX * 0.4, y: 0.9 + normY * 0.3)
                            )
                        )
                        .allowsHitTesting(false)
                }
            }
            .rotation3DEffect(
                .degrees(Self.tiltDegrees(drag: dragOffset.width, maxDrag: 60.0, maxTilt: maxTilt) + gyroDegX),
                axis: (x: 0.0, y: 1.0, z: 0.0),
                anchor: .center,
                perspective: 0.5
            )
            .rotation3DEffect(
                .degrees(Self.tiltDegrees(drag: -dragOffset.height, maxDrag: 24.0, maxTilt: maxTilt * 0.65) + gyroDegY),
                axis: (x: 1.0, y: 0.0, z: 0.0),
                anchor: .center,
                perspective: 0.5
            )
            // Higher minimumDistance + vertical bias gate so ScrollView wins vertical pans.
            .simultaneousGesture(
                DragGesture(minimumDistance: 28)
                    .updating($dragOffset) { value, state, _ in
                        let width = value.translation.width
                        let height = value.translation.height
                        // Let predominantly-vertical drags pass through to scroll.
                        guard abs(width) >= abs(height) * 0.55 else {
                            state = .zero
                            return
                        }
                        state = CGSize(
                            width: min(max(width, -60), 60),
                            height: min(max(height * 0.35, -24), 24)
                        )
                    }
            )
            .animation(.spring(response: 0.45, dampingFraction: 0.65), value: dragOffset)
    }

    private func syncGyroObservation() {
        if enableGyro && !reduceMotion {
            guard !isObservingGyro else { return }
            isObservingGyro = true
            motion.beginObserving()
        } else {
            stopGyroObservation()
        }
    }

    private func stopGyroObservation() {
        guard isObservingGyro else { return }
        isObservingGyro = false
        motion.endObserving()
    }
}

internal extension View {
    func card3DTilt(
        maxTilt: Double = 12.0,
        cornerRadius: CGFloat = 24.0,
        specularGlare: Bool = true,
        enableGyro: Bool = true
    ) -> some View {
        modifier(
            Card3DTiltModifier(
                maxTilt: maxTilt,
                cornerRadius: cornerRadius,
                specularGlare: specularGlare,
                enableGyro: enableGyro
            )
        )
    }
}
