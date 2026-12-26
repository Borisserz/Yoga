internal import SwiftUI

// MARK: - Calm Native Step Emblems (Zero Spinning Wind-Up Widgets or Hardcoded Rainbows)

private struct OnboardingStepEmblem: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let systemImage: String

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        Image(systemName: systemImage)
            .font(.system(size: 28, weight: .semibold))
            .foregroundStyle(palette.primaryAccent)
            .frame(width: 64, height: 64)
            .background(palette.accentSurface, in: RoundedRectangle(cornerRadius: SanctuaryRadius.card, style: .continuous))
    }
}

struct LevelIndicatorView: View {
    var body: some View { OnboardingStepEmblem(systemImage: "gauge.with.dots.needle.33percent") }
}

struct GoalIndicatorView: View {
    var body: some View { OnboardingStepEmblem(systemImage: "target") }
}

struct FocusIndicatorView: View {
    var body: some View { OnboardingStepEmblem(systemImage: "figure.mind.and.body") }
}

struct CadenceIndicatorView: View {
    var body: some View { OnboardingStepEmblem(systemImage: "calendar") }
}

struct TimeIndicatorView: View {
    var body: some View { OnboardingStepEmblem(systemImage: "sun.horizon.fill") }
}

struct LengthIndicatorView: View {
    var body: some View { OnboardingStepEmblem(systemImage: "clock.fill") }
}

struct ProfileIndicatorView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    let avatarIndex: Int

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let preset = avatarPresets[safe: avatarIndex] ?? avatarPresets[0]
        Image(systemName: preset.iconName)
            .font(.system(size: 28, weight: .semibold))
            .foregroundStyle(palette.primaryAccent)
            .frame(width: 72, height: 72)
            .background(palette.accentSurface, in: Circle())
    }
}

struct GeneratingIndicatorView: View {
    let progress: Double
    var body: some View {
        OnboardingStepEmblem(systemImage: "checkmark.circle.fill")
    }
}

// MARK: - Reusable Native Selection Controls

struct StepScaffold<Content: View>: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let title: LocalizedStringKey
    var subtitle: LocalizedStringKey?
    var headerIcon: AnyView?
    @ViewBuilder let content: Content

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        VStack(spacing: 18) {
            if let headerIcon {
                headerIcon
                    .padding(.bottom, 4)
            }
            Text(title)
                .font(.title.bold())
                .foregroundStyle(palette.textPrimary)
                .multilineTextAlignment(.center)
            if let subtitle {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(palette.textSecondary)
                    .multilineTextAlignment(.center)
            }
            content
        }
    }
}

struct SelectRow: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let title: String
    var icon: String?
    let selected: Bool
    let action: () -> Void

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        Button {
            HapticsManager.shared.playSelection()
            action()
        } label: {
            HStack(spacing: 14) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(selected ? palette.onPrimaryAccent : palette.primaryAccent)
                        .frame(width: 24)
                }
                Text(title)
                    .font(.headline)
                Spacer()
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(palette.onPrimaryAccent)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 54)
            .padding(.horizontal, 18)
            .background(
                selected ? palette.primaryAccent : palette.surface,
                in: RoundedRectangle(cornerRadius: SanctuaryRadius.card, style: .continuous)
            )
            .foregroundStyle(selected ? palette.onPrimaryAccent : palette.textPrimary)
        }
        .buttonStyle(.tactile)
    }
}

struct SelectChip: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let title: String
    let icon: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        Button {
            HapticsManager.shared.playSelection()
            action()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(selected ? palette.onPrimaryAccent : palette.primaryAccent)
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
            }
            .frame(maxWidth: .infinity, minHeight: 50)
            .padding(.horizontal, 10)
            .background(
                selected ? palette.primaryAccent : palette.surface,
                in: RoundedRectangle(cornerRadius: SanctuaryRadius.card, style: .continuous)
            )
            .foregroundStyle(selected ? palette.onPrimaryAccent : palette.textPrimary)
        }
        .buttonStyle(.tactile)
    }
}
