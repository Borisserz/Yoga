internal import SwiftUI

/// Explicit privacy opt-in sheet explaining how Cloud AI flow building and
/// journal reflection work, and allowing the user to enable Cloud AI or stay offline.
struct AIConsentSheet: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(AIProxyService.self) private var aiProxyService
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    private struct PrivacyBullet {
        let symbol: String
        let title: LocalizedStringKey
        let detail: LocalizedStringKey
    }

    private let privacyBullets: [PrivacyBullet] = [
        PrivacyBullet(
            symbol: "sparkles.rectangle.stack",
            title: "Sent to OpenRouter via Firebase",
            detail: "ai_consent.proxy.detail"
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
            detail: "Switch back to Offline Only whenever you like in Profile Settings or when creating a flow."
        )
    ]

    init() {}

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 24) {
                    headerSection(palette: palette)
                    privacyCard(palette: palette)
                    actionsSection(palette: palette)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 20)
            }
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("Cloud AI Privacy")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        HapticsManager.shared.playLightImpact()
                        dismiss()
                    }
                    .foregroundStyle(palette.primaryAccent)
                }
            }
        }
    }

    private func headerSection(palette: SanctuaryPalette) -> some View {
        VStack(spacing: 10) {
            Image(systemName: "sparkles")
                .font(.system(size: 36, weight: .medium))
                .foregroundStyle(palette.primaryAccent)
                .symbolRenderingMode(.hierarchical)
                .accessibilityHidden(true)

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
        .padding(.horizontal, 8)
    }

    private func privacyCard(palette: SanctuaryPalette) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(privacyBullets.enumerated()), id: \.offset) { index, bullet in
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: bullet.symbol)
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(palette.primaryAccent)
                        .frame(width: 24, alignment: .center)
                        .padding(.top, 2)
                        .accessibilityHidden(true)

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
        .padding(16)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }

    private func actionsSection(palette: SanctuaryPalette) -> some View {
        VStack(spacing: 12) {
            Button {
                HapticsManager.shared.playLightImpact()
                aiProxyService.hasCloudAIConsent = true
                dismiss()
            } label: {
                Label("Enable Cloud AI", systemImage: "sparkles")
                    .font(SanctuaryFont.roundedTitle(16))
                    .foregroundStyle(palette.onPrimaryAccent)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(palette.primaryAccent, in: Capsule())
            }
            .buttonStyle(.tactile)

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
                    .background(palette.surface, in: Capsule())
            }
            .buttonStyle(.tactile)
        }
    }
}

#Preview {
    AIConsentSheet()
        .environment(ThemeManager.shared)
        .environment(AIProxyService.shared)
}
