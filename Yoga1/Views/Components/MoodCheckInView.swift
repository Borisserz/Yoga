internal import SwiftUI

struct MoodCheckInView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    struct MoodOption: Identifiable {
        let id = UUID()
        let key: String
        let systemImage: String
        let color: Color
    }

    private let moodOptions = [
        MoodOption(key: "mood.calm", systemImage: "figure.mind.and.body", color: .mint),
        MoodOption(key: "mood.energized", systemImage: "bolt.fill", color: .orange),
        MoodOption(key: "mood.focused", systemImage: "target", color: .purple),
        MoodOption(key: "mood.relaxed", systemImage: "leaf.fill", color: .teal),
        MoodOption(key: "mood.tired", systemImage: "moon.zzz.fill", color: .indigo),
        MoodOption(key: "mood.happy", systemImage: "sun.max.fill", color: .pink)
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
                            .sanctuaryGlass(cornerRadius: 20)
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

                        Button {
                            withAnimation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.7)) {
                                app.updateMoodKey(option.key)
                            }
                            HapticsManager.shared.playSuccess()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                dismiss()
                            }
                        } label: {
                            VStack(spacing: 12) {
                                Image(systemName: option.systemImage)
                                    .font(.system(size: 28, weight: .semibold))
                                    .foregroundStyle(isSelected ? option.color : palette.textSecondary)
                                    .symbolRenderingMode(.hierarchical)
                                    .accessibilityHidden(true)

                                Text(L(option.key))
                                    .font(SanctuaryFont.roundedTitle(14))
                                    .foregroundStyle(isSelected ? option.color : palette.textPrimary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 20)
                            .sanctuaryGlass(cornerRadius: 24, tint: isSelected ? option.color.opacity(0.18) : nil)
                            .overlay(
                                RoundedRectangle(cornerRadius: 24, style: .continuous)
                                    .strokeBorder(isSelected ? option.color.opacity(0.85) : Color.clear, lineWidth: 2)
                            )
                            .shadow(color: isSelected ? option.color.opacity(0.2) : Color.clear, radius: 10, y: 5)
                            .scaleEffect(isSelected ? 1.03 : 1.0)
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
    }
}

#Preview {
    MoodCheckInView()
        .environment(AppState())
        .environment(ThemeManager.shared)
}
