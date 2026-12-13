internal import SwiftUI

struct AnimatedPoseView: View {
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
                // Fallback: SF Symbol on a filled circle so the slot never looks empty.
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: pose.gradient.map { $0.opacity(0.55) },
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    Image(systemName: "figure.yoga")
                        .font(.system(size: size * 0.42, weight: .semibold))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.25), radius: 2)
                }
                .frame(width: size, height: size)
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
    private func poseImage(named name: String) -> some View {
        Image(name)
            .resizable()
            .aspectRatio(contentMode: .fill)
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
