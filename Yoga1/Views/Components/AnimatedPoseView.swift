internal import SwiftUI

struct AnimatedPoseView: View {
    @Environment(\.colorScheme) private var colorScheme

    let pose: YogaPose
    let size: CGFloat
    
    @State private var currentFrame = 1
    @State private var animationTask: Task<Void, Never>?
    
    // Check if the animated transition frames exist in Assets
    private var hasAnimationFrames: Bool {
        UIImage(named: "\(pose.key)_1") != nil && UIImage(named: "\(pose.key)_2") != nil
    }
    
    var body: some View {
        ZStack {
            if hasAnimationFrames {
                // If animation frames exist, cycle through them with opacity transitions
                Group {
                    if currentFrame == 1 {
                        poseImage(named: "\(pose.key)_1")
                            .transition(.opacity)
                    } else if currentFrame == 2 {
                        poseImage(named: "\(pose.key)_2")
                            .transition(.opacity)
                    } else {
                        poseImage(named: pose.key)
                            .transition(.opacity)
                    }
                }
                // Use a unique ID based on pose and frame so SwiftUI tracks and transitions them correctly
                .id("\(pose.key)_frame_\(currentFrame)")
            } else if UIImage(named: pose.key) != nil {
                // Fallback: static custom pose image
                poseImage(named: pose.key)
            } else {
                fallbackMedallion
            }
        }
        .frame(width: size, height: size)
        .onAppear {
            startAnimation()
        }
        .onDisappear {
            stopAnimation()
        }
    }

    @ViewBuilder
    private var fallbackMedallion: some View {
        let palette = ThemeManager.shared.palette(for: colorScheme)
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

            Circle()
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(palette.isDark ? 0.34 : 0.65),
                            primary.opacity(0.42),
                            palette.border
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: max(1.0, size * 0.025)
                )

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
    
    private func startAnimation() {
        guard hasAnimationFrames else { return }
        stopAnimation()
        currentFrame = 1
        animationTask = Task { @MainActor in
            var tickIndex = 0
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(600))
                guard !Task.isCancelled else { break }
                tickIndex = (tickIndex + 1) % 5
                withAnimation(.easeInOut(duration: 0.35)) {
                    if tickIndex == 0 {
                        currentFrame = 1 // Prep (0.6s)
                    } else if tickIndex == 1 {
                        currentFrame = 2 // Transition (0.6s)
                    } else {
                        currentFrame = 3 // Hold pose (1.8s total across ticks 2, 3, and 4)
                    }
                }
            }
        }
    }

    private func stopAnimation() {
        animationTask?.cancel()
        animationTask = nil
    }
}
