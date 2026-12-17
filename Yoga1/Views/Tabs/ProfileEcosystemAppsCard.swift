internal import SwiftUI

struct ProfileEcosystemAppsCard: View {
    @Environment(\.openURL) private var openURL
    let palette: SanctuaryPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("More Apps by Boris")
                    .font(SanctuaryFont.serifTitle(18))
                    .foregroundStyle(palette.textPrimary)

                Spacer()

                Button {
                    HapticsManager.shared.playLightImpact()
                    openURL(EcosystemAppsCatalog.developerProfileURL)
                } label: {
                    HStack(spacing: 4) {
                        Text("All Apps")
                            .font(SanctuaryFont.roundedCaption(12))
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .foregroundStyle(palette.primaryAccent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 4)

            VStack(spacing: 0) {
                ForEach(Array(EcosystemAppsCatalog.apps.enumerated()), id: \.element.id) { index, item in
                    Button {
                        HapticsManager.shared.playLightImpact()
                        openURL(item.appStoreURL)
                    } label: {
                        rowContent(for: item)
                    }
                    .buttonStyle(.plain)

                    if index < EcosystemAppsCatalog.apps.count - 1 {
                        Divider().overlay(palette.border)
                    }
                }
            }
            .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
        }
    }

    private func rowContent(for item: EcosystemAppItem) -> some View {
        let accent = accentColor(for: item.accentHex, fallback: palette.primaryAccent)
        return HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(accent.opacity(0.16))
                .frame(width: 40, height: 40)
                .overlay(
                    Image(systemName: item.iconSymbol)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(accent)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(accent.opacity(0.28), lineWidth: 1)
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: item.name)
                    .font(SanctuaryFont.roundedTitle(14))
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
                Text(L(item.taglineKey))
                    .font(SanctuaryFont.roundedBody(12))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.82)
            }

            Spacer()

            Image(systemName: "arrow.up.right")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(palette.textSecondary)
        }
        .padding(14)
        .contentShape(Rectangle())
    }

    private func accentColor(for hex: String, fallback: Color) -> Color {
        let trimmed = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleaned = trimmed.hasPrefix("#") ? String(trimmed.dropFirst()) : trimmed
        guard cleaned.count == 6, let value = UInt32(cleaned, radix: 16) else { return fallback }
        return Color(hex: value)
    }
}
