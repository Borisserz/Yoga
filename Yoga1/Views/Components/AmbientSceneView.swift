internal import SwiftUI
import Combine

/// Guided relaxation space. Time is only logged when the user stays ≥ 1 minute.
struct AmbientSceneView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppState.self) private var app
    @State private var breatheIn = false
    @State private var phaseText = L("phase.inhale")
    @State private var drift = false
    @State private var appearedAt = Date()
    @State private var didLogSession = false
    @State private var startedAmbientHere = false

    // Timer to update the guiding text phase every 4 seconds
    private let timer = Timer.publish(every: 4.0, on: .main, in: .common).autoconnect()

    init() {}

    var body: some View {
        ZStack {
            // Dark night sky base
            Color.black.ignoresSafeArea()

            // Dynamic pulsing ambient background glow
            ZStack {
                Circle()
                    .fill(LinearGradient(colors: [.indigo, .purple, .teal], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 420, height: 420)
                    .blur(radius: 90)
                    .scaleEffect(breatheIn ? 1.35 : 0.8)
                    .opacity(breatheIn ? 0.35 : 0.15)
                
                Circle()
                    .fill(RadialGradient(colors: [.white.opacity(0.12), .clear], center: .center, startRadius: 0, endRadius: 150))
                    .frame(width: 280, height: 280)
                    .scaleEffect(breatheIn ? 1.25 : 0.75)
                    .blur(radius: 12)
            }
            .ignoresSafeArea()
            .animation(reduceMotion ? nil : .easeInOut(duration: 4.0).repeatForever(autoreverses: true), value: breatheIn)

            // Drifting ambient cosmic dust (static / fewer when Reduce Motion is on)
            ForEach(0..<(reduceMotion ? 8 : 25), id: \.self) { i in
                Circle()
                    .fill(Color.white.opacity(0.08))
                    .frame(width: CGFloat((i % 5) + 3) * 3)
                    .offset(
                        x: drift ? CGFloat((i * 27) % 320 - 160) : CGFloat((i * 13) % 320 - 160),
                        y: drift ? CGFloat((i * 19) % 640 - 320) : CGFloat((i * 31) % 640 - 320)
                    )
                    .blur(radius: 1.0)
                    .animation(
                        reduceMotion
                        ? nil
                        : .easeInOut(duration: Double((i % 5) + 8))
                            .repeatForever(autoreverses: true),
                        value: drift
                    )
            }

            // Concentric golden guide ring
            Circle()
                .stroke(
                    LinearGradient(colors: [.yellow.opacity(0.35), .clear, .mint.opacity(0.2)], startPoint: .top, endPoint: .bottom),
                    lineWidth: 1.5
                )
                .frame(width: 210)
                .scaleEffect(breatheIn ? 1.12 : 0.88)
                .rotationEffect(.degrees(breatheIn ? 90 : -90))
                .animation(reduceMotion ? nil : .easeInOut(duration: 4.0).repeatForever(autoreverses: true), value: breatheIn)

            VStack(spacing: 40) {
                // Header details
                VStack(spacing: 8) {
                    Text("Relaxation Space")
                        .font(.system(.largeTitle, design: .rounded).bold())
                        .foregroundStyle(.white)
                    
                    Text("Follow the light. Stay a minute or more to log mindful time.")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.6))
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 40)

                Spacer()

                // Centered dynamic instruction
                VStack(spacing: 6) {
                    Text(phaseText)
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.9)))
                        .id(phaseText)
                    
                    Text(phaseText == L("phase.inhale") ? "Inhale as the light expands" : "Exhale as the light contracts")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.45))
                }

                Spacer()

                // Close Button
                Button {
                    HapticsManager.shared.playLightImpact()
                    logIfMeaningfulThenDismiss()
                } label: {
                    Text("Leave Space")
                        .font(.headline.bold())
                        .foregroundStyle(.black)
                        .padding(.horizontal, 36)
                        .padding(.vertical, 16)
                        .background(Color.white, in: Capsule())
                        .shadow(color: .white.opacity(0.3), radius: 10, y: 4)
                }
                .buttonStyle(.tactile)
                .padding(.bottom, 40)
            }
            .padding()
        }
        .onAppear {
            appearedAt = Date()
            didLogSession = false
            if !AudioManager.shared.isPlaying {
                startedAmbientHere = AudioManager.shared.playAmbient()
            }
            if reduceMotion {
                // Static mid-breath visual; phase text still advances for guidance.
                breatheIn = true
                drift = false
            } else {
                drift = true
                withAnimation(.easeInOut(duration: 4.0).repeatForever(autoreverses: true)) {
                    breatheIn = true
                }
            }
        }
        .onDisappear {
            if startedAmbientHere {
                AudioManager.shared.stop()
                startedAmbientHere = false
            }
            // Swipe-to-dismiss / system dismiss — still log if meaningful.
            logIfMeaningful()
        }
        .onReceive(timer) { _ in
            let next = phaseText == L("phase.inhale") ? L("phase.exhale") : L("phase.inhale")
            if reduceMotion {
                phaseText = next
            } else {
                withAnimation(.easeInOut(duration: 0.5)) {
                    phaseText = next
                }
            }
        }
        .accessibilityLabel("Ambient relaxation breathing guide")
    }

    private func logIfMeaningfulThenDismiss() {
        logIfMeaningful()
        dismiss()
    }

    private func logIfMeaningful() {
        guard !didLogSession else { return }
        let elapsed = Date().timeIntervalSince(appearedAt)
        guard elapsed >= 60 else { return }
        didLogSession = true
        let minutes = max(1, Int((elapsed / 60.0).rounded(.down)))
        app.completeSession(minutes: minutes, poseKey: "ambient_relax")
    }
}

#Preview {
    AmbientSceneView()
        .environment(AppState())
}
