internal import SwiftUI
import Combine

/// Guided relaxation space. Time is only logged when the user stays ≥ 1 minute.
struct AmbientSceneView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(YogaAudioEngine.self) private var audioEngine

    @State private var breatheIn = false
    @State private var phaseText = L("phase.inhale")
    @State private var drift = false
    @State private var appearedAt = Date()
    @State private var didLogSession = false
    @State private var startedAmbientHere = false
    @State private var showAudioMixer = false

    private let timer = Timer.publish(every: 4.0, on: .main, in: .common).autoconnect()

    init() {}

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        ZStack {
            SanctuaryBackdropView(animate: !reduceMotion)
            ambientGlowLayer(palette: palette)
            floatingDustLayer(palette: palette)

            VStack(spacing: 24) {
                topBar(palette: palette)
                soundscapePillSelector(palette: palette)

                VStack(spacing: 8) {
                    Text("Relaxation Space")
                        .font(SanctuaryFont.serifDisplay(30))
                        .foregroundStyle(palette.textPrimary)

                    Text("Follow the light. Stay a minute or more to log mindful time.")
                        .font(SanctuaryFont.roundedBody(14))
                        .foregroundStyle(palette.textSecondary)
                        .multilineTextAlignment(.center)
                }

                Spacer()

                breathingGuideRing(palette: palette)

                Spacer()

                Button {
                    HapticsManager.shared.playLightImpact()
                    logIfMeaningfulThenDismiss()
                } label: {
                    Text("Leave Space")
                        .font(SanctuaryFont.roundedTitle(16))
                        .foregroundStyle(palette.isDark ? .black : .white)
                        .padding(.horizontal, 36)
                        .padding(.vertical, 16)
                        .background(palette.primaryAccent, in: Capsule())
                        .shadow(color: palette.primaryAccent.opacity(0.32), radius: 12, y: 4)
                }
                .buttonStyle(.tactile)
                .padding(.bottom, 28)
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
        }
        .sheet(isPresented: $showAudioMixer) { AudioMixerSheet() }
        .onAppear {
            appearedAt = Date()
            didLogSession = false
            if !audioEngine.isAmbiencePlaying {
                startedAmbientHere = audioEngine.playAmbience()
            }
            if reduceMotion {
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
                audioEngine.stopAmbience()
                startedAmbientHere = false
            }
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

    private func topBar(palette: SanctuaryPalette) -> some View {
        HStack {
            Spacer()
            Button {
                HapticsManager.shared.playLightImpact()
                showAudioMixer = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 14, weight: .semibold))
                    Text("Sound & Audio Mixer")
                        .font(SanctuaryFont.roundedCaption(12))
                }
                .foregroundStyle(palette.textPrimary)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .sanctuaryGlass(cornerRadius: 20)
            }
            .buttonStyle(.tactile)
        }
    }

    private func soundscapePillSelector(palette: SanctuaryPalette) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(YogaSoundscape.allCases) { scape in
                    let active = audioEngine.settings.selectedSoundscape == scape
                    Button {
                        audioEngine.crossfadeAmbience(to: scape)
                        HapticsManager.shared.playLightImpact()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: scape.symbolName)
                                .font(.system(size: 12, weight: .semibold))
                            Text(L(scape.titleKey))
                                .font(SanctuaryFont.roundedCaption(12))
                        }
                        .foregroundStyle(active ? (palette.isDark ? .black : .white) : palette.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            active ? AnyShapeStyle(palette.primaryAccent) : AnyShapeStyle(palette.surface.opacity(palette.isDark ? 0.45 : 0.72)),
                            in: Capsule()
                        )
                        .overlay(
                            Capsule().strokeBorder(active ? Color.clear : palette.border, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.tactile)
                }
            }
            .padding(.horizontal, 2)
        }
    }

    private func ambientGlowLayer(palette: SanctuaryPalette) -> some View {
        ZStack {
            Circle()
                .fill(LinearGradient(colors: [palette.primaryAccent, palette.secondaryAccent], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 380, height: 380)
                .blur(radius: 90)
                .scaleEffect(breatheIn ? 1.3 : 0.82)
                .opacity(breatheIn ? 0.28 : 0.12)

            Circle()
                .fill(RadialGradient(colors: [palette.primaryAccent.opacity(0.18), .clear], center: .center, startRadius: 0, endRadius: 150))
                .frame(width: 260, height: 260)
                .scaleEffect(breatheIn ? 1.22 : 0.78)
                .blur(radius: 12)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .animation(reduceMotion ? nil : .easeInOut(duration: 4.0).repeatForever(autoreverses: true), value: breatheIn)
    }

    private func floatingDustLayer(palette: SanctuaryPalette) -> some View {
        ForEach(0..<(reduceMotion ? 8 : 20), id: \.self) { i in
            Circle()
                .fill(palette.textPrimary.opacity(palette.isDark ? 0.10 : 0.08))
                .frame(width: CGFloat((i % 5) + 3) * 2.5)
                .offset(
                    x: drift ? CGFloat((i * 27) % 320 - 160) : CGFloat((i * 13) % 320 - 160),
                    y: drift ? CGFloat((i * 19) % 600 - 300) : CGFloat((i * 31) % 600 - 300)
                )
                .blur(radius: 1.0)
                .animation(
                    reduceMotion
                        ? nil
                        : .easeInOut(duration: Double((i % 5) + 8)).repeatForever(autoreverses: true),
                    value: drift
                )
        }
        .allowsHitTesting(false)
    }

    private func breathingGuideRing(palette: SanctuaryPalette) -> some View {
        ZStack {
            Circle()
                .stroke(
                    LinearGradient(
                        colors: [palette.primaryAccent.opacity(0.65), palette.secondaryAccent.opacity(0.3), .clear],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 2
                )
                .frame(width: 224, height: 224)
                .scaleEffect(breatheIn ? 1.12 : 0.88)
                .rotationEffect(.degrees(breatheIn ? 90 : -90))
                .animation(reduceMotion ? nil : .easeInOut(duration: 4.0).repeatForever(autoreverses: true), value: breatheIn)

            VStack(spacing: 6) {
                Text(phaseText)
                    .font(SanctuaryFont.serifTitle(26))
                    .foregroundStyle(palette.textPrimary)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.9)))
                    .id(phaseText)

                Text(phaseText == L("phase.inhale") ? "Inhale as the light expands" : "Exhale as the light contracts")
                    .font(SanctuaryFont.roundedBody(12))
                    .foregroundStyle(palette.textSecondary)
            }
            .padding(24)
            .sanctuaryGlass(cornerRadius: 110)
        }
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
        .environment(ThemeManager.shared)
        .environment(YogaAudioEngine.shared)
}
