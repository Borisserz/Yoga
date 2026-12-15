internal import SwiftUI

struct AnimatedPoseView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let pose: YogaPose
    let size: CGFloat

    @State private var frameIndex = 0
    @State private var animationTask: Task<Void, Never>?

    nonisolated static func preferredAssetNames(for poseKey: String, exists: (String) -> Bool) -> [String] {
        let f1 = "\(poseKey)_1"
        let f2 = "\(poseKey)_2"
        if exists(f1) && exists(f2) {
            return exists(poseKey) ? [f1, f2, poseKey] : [f1, f2]
        } else if exists(f1) {
            return [f1]
        } else if exists(poseKey) {
            return [poseKey]
        } else {
            return []
        }
    }

    var body: some View {
        let frames = Self.preferredAssetNames(for: pose.key) { UIImage(named: $0) != nil }

        ZStack {
            if frames.count > 1 {
                let activeName = reduceMotion ? frames[0] : frames[min(frameIndex, frames.count - 1)]
                poseImage(named: activeName)
                    .transition(.opacity)
                    .id("\(pose.key)_frame_\(activeName)")
            } else if frames.count == 1 {
                poseImage(named: frames[0])
            } else {
                fallbackMedallion
            }
        }
        .frame(width: size, height: size)
        .task(id: "\(pose.key)_\(reduceMotion)") {
            stopAnimation()
            startAnimation(frameCount: frames.count)
        }
        .onDisappear {
            stopAnimation()
        }
    }

    @ViewBuilder
    private var fallbackMedallion: some View {
        let palette = themeManager.palette(for: colorScheme)
        let primary = pose.gradient.first ?? palette.primaryAccent
        let secondary = pose.gradient.last ?? palette.secondaryAccent
        let gradient = LinearGradient(
            colors: [primary, secondary],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        let sanskritTag = pose.sanskrit.split(separator: " ").first.map(String.init) ?? pose.sanskrit

        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            primary.opacity(palette.isDark ? 0.42 : 0.28),
                            secondary.opacity(palette.isDark ? 0.22 : 0.14),
                            palette.elevatedSurface.opacity(0.85)
                        ],
                        center: .topLeading,
                        startRadius: 2,
                        endRadius: size * 0.72
                    )
                )

            Circle()
                .fill(.ultraThinMaterial)
                .opacity(palette.isDark ? 0.45 : 0.55)

            VStack(spacing: size >= 68 ? 3 : 0) {
                Image(systemName: pose.category.icon)
                    .font(.system(size: size * (size >= 68 ? 0.34 : 0.42), weight: .semibold))
                    .foregroundStyle(gradient)
                    .shadow(color: primary.opacity(0.30), radius: 3, y: 1)

                if size >= 68 {
                    Text(sanskritTag)
                        .font(.system(size: max(8, size * 0.11), weight: .semibold, design: .serif).italic())
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                        .padding(.horizontal, 6)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .shadow(color: primary.opacity(0.24), radius: 4, y: 2)
    }

    @ViewBuilder
    private func poseImage(named name: String) -> some View {
        Image(name)
            .resizable()
            .scaledToFill()
            .frame(width: size, height: size)
            .clipShape(Circle())
            .shadow(color: pose.gradient.first?.opacity(0.25) ?? .clear, radius: 4)
    }

    private func startAnimation(frameCount: Int) {
        stopAnimation()
        frameIndex = 0
        guard frameCount > 1, !reduceMotion else { return }
        animationTask = Task { @MainActor in
            var tickIndex = 0
            let cycleLength = frameCount + 2
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(600))
                guard !Task.isCancelled else { break }
                tickIndex = (tickIndex + 1) % cycleLength
                let nextIndex = min(tickIndex, frameCount - 1)
                withAnimation(.easeInOut(duration: 0.35)) {
                    frameIndex = nextIndex
                }
            }
        }
    }

    private func stopAnimation() {
        animationTask?.cancel()
        animationTask = nil
    }
}
