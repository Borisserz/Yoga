internal import SwiftUI

/// Studio audio mixer sheet for selecting ambient soundscapes, tuning the
/// 4 independent audio buses, and managing master mute / external music ducking.
struct AudioMixerSheet: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(YogaAudioEngine.self) private var audioEngine
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss

    @State private var animateBackground = false

    private let gridColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    init() {}

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        NavigationStack {
            ZStack {
                SanctuaryBackdropView(animate: animateBackground)
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 20) {
                        soundscapesSection(palette: palette)
                        volumeSection(palette: palette)
                        controlsSection(palette: palette)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                }
            }
            .navigationTitle("Sound & Audio Mixer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        HapticsManager.shared.playLightImpact()
                        dismiss()
                    }
                    .font(SanctuaryFont.roundedTitle(15))
                    .foregroundStyle(palette.primaryAccent)
                }
            }
            .onAppear {
                animateBackground = !reduceMotion
            }
        }
    }

    private func soundscapesSection(palette: SanctuaryPalette) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Soundscapes")
                    .font(SanctuaryFont.serifTitle(18))
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                Button {
                    HapticsManager.shared.playLightImpact()
                    if audioEngine.isAmbiencePlaying {
                        audioEngine.pauseAmbience()
                    } else {
                        if audioEngine.settings.isMuted {
                            audioEngine.settings.isMuted = false
                        }
                        _ = audioEngine.playAmbience()
                    }
                } label: {
                    Label(
                        audioEngine.isAmbiencePlaying ? "Pause Ambience" : "Play Ambience",
                        systemImage: audioEngine.isAmbiencePlaying ? "pause.fill" : "play.fill"
                    )
                    .font(SanctuaryFont.roundedCaption(12))
                    .foregroundStyle(palette.primaryAccent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(palette.primaryAccent.opacity(0.14), in: Capsule())
                }
                .buttonStyle(.tactile)
            }

            LazyVGrid(columns: gridColumns, spacing: 12) {
                ForEach(YogaSoundscape.allCases) { scape in
                    SoundscapeTile(
                        soundscape: scape,
                        isSelected: audioEngine.settings.selectedSoundscape == scape,
                        palette: palette
                    ) {
                        if audioEngine.settings.isMuted {
                            audioEngine.settings.isMuted = false
                        }
                        audioEngine.crossfadeAmbience(to: scape)
                        HapticsManager.shared.playLightImpact()
                    }
                }
            }
        }
    }

    private func volumeSection(palette: SanctuaryPalette) -> some View {
        @Bindable var audio = audioEngine
        let muted = audio.settings.isMuted

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Volume Channels")
                    .font(SanctuaryFont.serifTitle(18))
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                if muted {
                    Text("Muted")
                        .font(SanctuaryFont.roundedCaption(11))
                        .foregroundStyle(palette.secondaryAccent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(palette.secondaryAccent.opacity(0.14), in: Capsule())
                }
            }

            VStack(spacing: 16) {
                MixerVolumeSliderRow(
                    titleKey: "Ambience",
                    symbol: "waveform",
                    value: $audio.settings.ambienceVolume,
                    isMuted: muted,
                    palette: palette
                )
                Divider().overlay(palette.border)
                MixerVolumeSliderRow(
                    titleKey: "Voice Coach",
                    symbol: "speaker.wave.2.fill",
                    value: $audio.settings.voiceVolume,
                    isMuted: muted,
                    palette: palette
                )
                Divider().overlay(palette.border)
                MixerVolumeSliderRow(
                    titleKey: "Singing Bowls & SFX",
                    symbol: "bell.fill",
                    value: $audio.settings.sfxVolume,
                    isMuted: muted,
                    palette: palette
                )
                Divider().overlay(palette.border)
                MixerVolumeSliderRow(
                    titleKey: "Breathing Cues",
                    symbol: "wind",
                    value: $audio.settings.breathCueVolume,
                    isMuted: muted,
                    palette: palette
                )
            }
            .padding(16)
            .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
            .opacity(muted ? 0.45 : 1.0)
            .disabled(muted)
        }
    }

    private func controlsSection(palette: SanctuaryPalette) -> some View {
        @Bindable var audio = audioEngine

        return VStack(spacing: 14) {
            VStack(spacing: 0) {
                Toggle(isOn: $audio.settings.isMuted) {
                    Label("Master Mute", systemImage: audio.settings.isMuted ? "speaker.slash.fill" : "speaker.wave.3.fill")
                        .font(SanctuaryFont.roundedTitle(15))
                        .foregroundStyle(palette.textPrimary)
                }
                .tint(palette.primaryAccent)
                .padding(16)
                .onChange(of: audio.settings.isMuted) { _, _ in
                    HapticsManager.shared.playLightImpact()
                }

                Divider().overlay(palette.border)

                VStack(alignment: .leading, spacing: 6) {
                    Toggle(isOn: $audio.settings.respectExternalAudio) {
                        Label("Respect External Music", systemImage: "music.note")
                            .font(SanctuaryFont.roundedTitle(15))
                            .foregroundStyle(palette.textPrimary)
                    }
                    .tint(palette.primaryAccent)
                    .onChange(of: audio.settings.respectExternalAudio) { _, _ in
                        HapticsManager.shared.playLightImpact()
                    }

                    if audio.isExternalAudioActive {
                        HStack(spacing: 6) {
                            Image(systemName: "waveform.badge.mic")
                                .font(.system(size: 11, weight: .semibold))
                            Text("External music active")
                                .font(SanctuaryFont.roundedCaption(11))
                        }
                        .foregroundStyle(palette.secondaryAccent)
                    }
                }
                .padding(16)
            }
            .sanctuaryCard(cornerRadius: SanctuaryRadius.card)

            Button {
                HapticsManager.shared.playLightImpact()
                if audio.settings.isMuted {
                    audio.settings.isMuted = false
                }
                audio.playSFX(.bowlStart)
            } label: {
                Label("Test Singing Bowl", systemImage: "bell.and.waves.left.and.right.fill")
                    .font(SanctuaryFont.roundedTitle(15))
                    .foregroundStyle(palette.isDark ? .black : .white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(palette.primaryAccent, in: Capsule())
                    .shadow(color: palette.primaryAccent.opacity(0.28), radius: 10, y: 4)
            }
            .buttonStyle(.tactile)
        }
        .padding(.bottom, 12)
    }
}

private struct SoundscapeTile: View {
    let soundscape: YogaSoundscape
    let isSelected: Bool
    let palette: SanctuaryPalette
    let action: () -> Void

    var body: some View {
        let theme = SoundscapeVisualTheme.theme(for: soundscape)

        Button(action: action) {
            ZStack(alignment: .bottomLeading) {
                Image(decorative: theme.artworkName)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity, minHeight: 84, maxHeight: 84)
                    .clipped()

                LinearGradient(
                    colors: [
                        theme.scrimTop.opacity(0.24),
                        theme.scrimBottom.opacity(0.86)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Image(systemName: soundscape.symbolName)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(isSelected ? .black : .white)
                            .frame(width: 30, height: 30)
                            .background(
                                isSelected ? theme.accent : Color.black.opacity(0.38),
                                in: Circle()
                            )

                        Spacer()

                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(theme.accent)
                                .background(Color.black.opacity(0.4), in: Circle())
                        }
                    }

                    Spacer(minLength: 4)

                    Text(L(soundscape.titleKey))
                        .font(SanctuaryFont.roundedTitle(13))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                }
                .padding(10)
            }
            .frame(maxWidth: .infinity, minHeight: 84, maxHeight: 84)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(
                        isSelected ? theme.accent : palette.border,
                        lineWidth: isSelected ? 2.0 : 1.0
                    )
            )
            .shadow(color: isSelected ? theme.accent.opacity(0.28) : .clear, radius: 8, y: 3)
        }
        .buttonStyle(.tactile)
    }
}

private struct MixerVolumeSliderRow: View {
    let titleKey: LocalizedStringKey
    let symbol: String
    @Binding var value: Double
    let isMuted: Bool
    let palette: SanctuaryPalette

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(isMuted ? palette.textSecondary : palette.primaryAccent)
                    .frame(width: 20)
                Text(titleKey)
                    .font(SanctuaryFont.roundedTitle(14))
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                Text("\(Int((value * 100).rounded()))%")
                    .font(SanctuaryFont.roundedCaption(12).monospacedDigit())
                    .foregroundStyle(palette.textSecondary)
            }
            Slider(value: $value, in: 0...1, step: 0.01)
                .tint(palette.primaryAccent)
        }
    }
}

#Preview {
    AudioMixerSheet()
        .environment(ThemeManager.shared)
        .environment(YogaAudioEngine.shared)
}
