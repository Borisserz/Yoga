internal import SwiftUI

// MARK: - Feature status UI
// Patterns adapted from FoodTracker `EmptyStateView` and WorkoutTracker circled-icon
// empties / scanner error+retry: icon → title → description → optional action.

/// Empty placeholder: tinted circle + SF Symbol + title + supporting copy.
struct FeatureEmptyStateView: View {
    let systemImage: String
    let title: String
    let description: String
    var accent: Color = .mint
    var compact: Bool = false

    var body: some View {
        VStack(spacing: compact ? 12 : 16) {
            ZStack {
                Circle()
                    .fill(accent.opacity(0.12))
                    .frame(width: compact ? 64 : 80, height: compact ? 64 : 80)
                Image(systemName: systemImage)
                    .font(.system(size: compact ? 26 : 32, weight: .semibold))
                    .foregroundStyle(accent.opacity(0.9))
            }
            .accessibilityHidden(true)

            VStack(spacing: 8) {
                Text(LocalizedStringKey(title))
                    .font(.system(size: compact ? 15 : 17, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.85))
                    .multilineTextAlignment(.center)

                Text(LocalizedStringKey(description))
                    .font(.system(size: compact ? 12 : 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.45))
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
    let title: String
    var message: String? = nil
    var retryTitle: String = "Try Again"
    var retryAccessibilityHint: String = "Retry"
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(Color.orange.opacity(0.12))
                    .frame(width: 80, height: 80)
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(.orange.opacity(0.9))
            }
            .accessibilityHidden(true)

            VStack(spacing: 8) {
                Text(LocalizedStringKey(title))
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.9))
                    .multilineTextAlignment(.center)

                if let message, !message.isEmpty {
                    Text(message)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.4))
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                }
            }

            Button(action: onRetry) {
                Text(LocalizedStringKey(retryTitle))
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 10)
                    .background(Color.white, in: Capsule())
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
    var label: String = "Loading…"

    var body: some View {
        VStack(spacing: 12) {
            ProgressView()
                .tint(.mint)
                .controlSize(.large)
            Text(LocalizedStringKey(label))
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.5))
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
        .font(.system(size: 12, weight: .semibold, design: .rounded))
        .foregroundStyle(tint)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
        .accessibilityAddTraits(.isStaticText)
    }
}
