internal import SwiftUI

/// Explicit privacy opt-in sheet explaining how Cloud AI flow building and
/// journal reflection work, and allowing the user to enable Cloud AI or stay offline.
struct AIConsentSheet: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(AIProxyService.self) private var aiProxyService
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss

    @State private var animateBackground = false

    private struct PrivacyBullet {
        let symbol: String
        let title: LocalizedStringKey
        let detail: LocalizedStringKey
    }

    private let privacyBullets: [PrivacyBullet] = [
        PrivacyBullet(
            symbol: "sparkles.rectangle.stack",
            title: "Only practice preferences",
            detail: "Only your chosen goal, duration, focus zones, or short mood notes are sent — never your name, email, or account ID."
        ),
        PrivacyBullet(
            symbol: "camera.fill.badge.ellipsis",
            title: "Zero camera data leaves device",
            detail: "Live pose alignment runs 100% on-device. No camera frames, skeletons, or video are ever uploaded."
        ),
        PrivacyBullet(
            symbol: "bolt.slash.fill",
            title: "Always works offline for free",
            detail: "Our local sequence engine builds full flows and reflections instantly without internet or limits."
        ),
        PrivacyBullet(
            symbol: "hand.raised.fill",
            title: "Revocable anytime",
            detail: "Switch back to Offline Only whenever you like in Settings or when creating a flow."
        )
    ]

    init() {}

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        NavigationStack {
            ZStack {
                SanctuaryBackdropView(animate: animateBackground)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 20) {
                        headerCard(palette: palette)
                        privacyCard(palette: palette)
                        actionsSection(palette: palette)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 16)
                }
            }
            .navigationTitle("Cloud AI Privacy")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        HapticsManager.shared.playLightImpact()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(palette.textSecondary)
                    }
                    .accessibilityLabel("Close")
                }
            }
            .onAppear {
                animateBackground = !reduceMotion
            }
        }
    }

    private func headerCard(palette: SanctuaryPalette) -> some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(palette.primaryAccent.opacity(0.16))
                    .frame(width: 64, height: 64)
                Image(systemName: "sparkles")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(palette.primaryAccent)
            }

            Text("Personalize with Cloud AI")
                .font(SanctuaryFont.serifTitle(22))
                .foregroundStyle(palette.textPrimary)
                .multilineTextAlignment(.center)

            Text("Optional AI sequence tailoring and mindful journal reflections, designed with strict data minimization.")
                .font(SanctuaryFont.roundedBody(14))
                .foregroundStyle(palette.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(20)
        .sanctuaryGlass(cornerRadius: 24)
    }

    private func privacyCard(palette: SanctuaryPalette) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(Array(privacyBullets.enumerated()), id: \.offset) { index, bullet in
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: bullet.symbol)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(palette.primaryAccent)
                        .frame(width: 28, height: 28)
                        .background(palette.primaryAccent.opacity(0.12), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                    VStack(alignment: .leading, spacing: 3) {
                        Text(bullet.title)
                            .font(SanctuaryFont.roundedTitle(15))
                            .foregroundStyle(palette.textPrimary)
                        Text(bullet.detail)
                            .font(SanctuaryFont.roundedBody(13))
                            .foregroundStyle(palette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                if index < privacyBullets.count - 1 {
                    Divider().overlay(palette.border)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .sanctuaryGlass(cornerRadius: 24)
    }

    private func actionsSection(palette: SanctuaryPalette) -> some View {
        VStack(spacing: 12) {
            Button {
                HapticsManager.shared.playLightImpact()
                aiProxyService.hasCloudAIConsent = true
                dismiss()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "sparkles")
                    Text("Enable Cloud AI")
                }
                .font(SanctuaryFont.roundedTitle(16))
                .foregroundStyle(palette.isDark ? Color.black : Color.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .background(palette.primaryAccent, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)

            Button {
                HapticsManager.shared.playLightImpact()
                aiProxyService.hasCloudAIConsent = false
                dismiss()
            } label: {
                Text("Use Offline Only")
                    .font(SanctuaryFont.roundedTitle(15))
                    .foregroundStyle(palette.textPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .sanctuaryGlass(cornerRadius: 16)
            }
            .buttonStyle(.plain)
        }
    }
}

#Preview {
    AIConsentSheet()
        .environment(ThemeManager.shared)
        .environment(AIProxyService.shared)
}
