internal import SwiftUI

// MARK: - Feature status UI
// Patterns adapted from FoodTracker `EmptyStateView` and WorkoutTracker circled-icon
// empties / scanner error+retry: icon -> title -> description -> optional action.

/// Empty placeholder: tinted circle + SF Symbol + title + supporting copy.
struct FeatureEmptyStateView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let systemImage: String
    let title: String
    let description: String
    var accent: Color = .mint
    var compact: Bool = false

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        VStack(spacing: compact ? 12 : 16) {
            ZStack {
                Circle()
                    .fill(accent.opacity(0.14))
                    .frame(width: compact ? 64 : 80, height: compact ? 64 : 80)
                Image(systemName: systemImage)
                    .font(.system(size: compact ? 26 : 32, weight: .semibold))
                    .foregroundStyle(accent)
            }
            .accessibilityHidden(true)

            VStack(spacing: 8) {
                Text(LocalizedStringKey(title))
                    .font(SanctuaryFont.roundedTitle(compact ? 15 : 17))
                    .foregroundStyle(palette.textPrimary)
                    .multilineTextAlignment(.center)

                Text(LocalizedStringKey(description))
                    .font(SanctuaryFont.roundedBody(compact ? 12 : 13))
                    .foregroundStyle(palette.textSecondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.vertical, compact ? 22 : 30)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// Error placeholder with retry — mirrors FoodTracker scanner not-found + Workout retry CTA.
struct FeatureErrorStateView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let title: String
    var message: String?
    var retryTitle: String = "Try Again"
    var retryAccessibilityHint: String = "Retry"
    let onRetry: () -> Void

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let ctaForeground: Color = palette.isDark ? .black : .white

        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(Color.orange.opacity(0.14))
                    .frame(width: 80, height: 80)
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(.orange)
            }
            .accessibilityHidden(true)

            VStack(spacing: 8) {
                Text(LocalizedStringKey(title))
                    .font(SanctuaryFont.roundedTitle(17))
                    .foregroundStyle(palette.textPrimary)
                    .multilineTextAlignment(.center)

                if let message, !message.isEmpty {
                    Text(message)
                        .font(SanctuaryFont.roundedBody(12))
                        .foregroundStyle(palette.textSecondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                }
            }

            Button(action: onRetry) {
                Text(LocalizedStringKey(retryTitle))
                    .font(SanctuaryFont.roundedTitle(14))
                    .foregroundStyle(ctaForeground)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 10)
                    .background(palette.primaryAccent, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityHint(LocalizedStringKey(retryAccessibilityHint))
        }
        .padding(.vertical, 30)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
    }
}

/// Labeled loading block — FoodTracker scanner / Workout overlay ProgressView pattern.
struct FeatureLoadingStateView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    var label: String = "Loading…"

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        VStack(spacing: 12) {
            ProgressView()
                .tint(palette.primaryAccent)
                .controlSize(.large)
            Text(LocalizedStringKey(label))
                .font(SanctuaryFont.roundedCaption(13))
                .foregroundStyle(palette.textSecondary)
        }
        .padding(.vertical, 30)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// Compact status strip for offline / warning context (leaderboard unavailable, etc.).
struct FeatureStatusBanner: View {
    let text: String
    var systemImage: String = "wifi.slash"
    var tint: Color = .orange

    var body: some View {
        Label {
            Text(LocalizedStringKey(text))
        } icon: {
            Image(systemName: systemImage)
        }
        .font(SanctuaryFont.roundedCaption(12))
        .foregroundStyle(tint)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(tint.opacity(0.25), lineWidth: 1)
        )
        .accessibilityAddTraits(.isStaticText)
    }
}
