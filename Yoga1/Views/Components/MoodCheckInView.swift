internal import SwiftUI

struct MoodCheckInView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var dismissTask: Task<Void, Never>?

    struct MoodOption: Identifiable {
        var id: String { key }
        let key: String
        let systemImage: String

        func color(in palette: SanctuaryPalette) -> Color {
            switch key {
            case "mood.calm": return palette.primaryAccent
            case "mood.energized": return palette.streakFlame
            case "mood.focused": return palette.calmIndigo
            case "mood.relaxed": return palette.heatLow
            case "mood.tired": return palette.textSecondary
            default: return palette.accessibleTerracotta
            }
        }
    }

    private let moodOptions = [
        MoodOption(key: "mood.calm", systemImage: "figure.mind.and.body"),
        MoodOption(key: "mood.energized", systemImage: "bolt.fill"),
        MoodOption(key: "mood.focused", systemImage: "target"),
        MoodOption(key: "mood.relaxed", systemImage: "leaf.fill"),
        MoodOption(key: "mood.tired", systemImage: "moon.zzz.fill"),
        MoodOption(key: "mood.happy", systemImage: "sun.max.fill")
    ]

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        ZStack {
            SanctuaryBackdropView(animate: false)

            VStack(spacing: 24) {
                HStack {
                    Spacer()
                    Button {
                        HapticsManager.shared.playLightImpact()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(palette.textSecondary)
                            .padding(10)
                            .sanctuaryGlass(cornerRadius: 20, interactive: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close")
                }
                .padding(.top)
                .padding(.horizontal)

                VStack(spacing: 8) {
                    Text("How do you feel?")
                        .font(SanctuaryFont.serifTitle(26))
                        .foregroundStyle(palette.textPrimary)
                    Text("Select your current state to tune your practice")
                        .font(SanctuaryFont.roundedBody(14))
                        .foregroundStyle(palette.textSecondary)
                }

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)], spacing: 16) {
                    ForEach(moodOptions) { option in
                        let isSelected = (app.moodKey == option.key)
                        let accent = option.color(in: palette)

                        Button {
                            withAnimation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.7)) {
                                app.updateMoodKey(option.key)
                            }
                            HapticsManager.shared.playSuccess()
                            dismissTask?.cancel()
                            dismissTask = Task { @MainActor in
                                try? await Task.sleep(for: .milliseconds(280))
                                guard !Task.isCancelled else { return }
                                dismiss()
                            }
                        } label: {
                            VStack(spacing: 12) {
                                Image(systemName: option.systemImage)
                                    .font(.system(size: 28, weight: .semibold))
                                    .foregroundStyle(isSelected ? accent : palette.textSecondary)
                                    .symbolRenderingMode(.hierarchical)
                                    .accessibilityHidden(true)

                                Text(L(option.key))
                                    .font(SanctuaryFont.roundedTitle(14))
                                    .foregroundStyle(isSelected ? accent : palette.textPrimary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 20)
                            .sanctuaryCard(
                                cornerRadius: SanctuaryRadius.card,
                                elevated: isSelected,
                                tint: isSelected ? accent : nil
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: SanctuaryRadius.card, style: .continuous)
                                    .strokeBorder(isSelected ? accent.opacity(0.85) : Color.clear, lineWidth: 2)
                            )
                            .scaleEffect(isSelected && !reduceMotion ? 1.03 : 1.0)
                        }
                        .buttonStyle(.tactile)
                        .accessibilityLabel(L(option.key))
                        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                    }
                }
                .padding(.horizontal)

                Spacer()
            }
        }
        .onDisappear {
            dismissTask?.cancel()
            dismissTask = nil
        }
    }
}

#Preview {
    MoodCheckInView()
        .environment(AppState())
        .environment(ThemeManager.shared)
}
