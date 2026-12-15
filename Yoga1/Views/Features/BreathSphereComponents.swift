internal import SwiftUI

/// Selectable breathing cadence chip in `BreathCoachView`.
struct BreathPatternCard: View {
    let pattern: BreathPattern
    let isActive: Bool
    let palette: SanctuaryPalette
    let action: () -> Void

    var body: some View {
        let breathAsset = pattern.titleKey.replacingOccurrences(of: ".", with: "_")
        let cadence = [
            BreathPattern.formattedSeconds(pattern.inhale),
            BreathPattern.formattedSeconds(pattern.hold),
            BreathPattern.formattedSeconds(pattern.exhale)
        ].joined(separator: "-")

        Button(action: action) {
            VStack(spacing: 8) {
                if UIImage(named: breathAsset) != nil {
                    SanctuaryArtworkPortal(assetName: breathAsset, size: 44, shape: .rounded(12))
                } else {
                    ZStack {
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [pattern.color.opacity(isActive ? 0.36 : 0.18), palette.elevatedSurface],
                                    center: .center,
                                    startRadius: 2,
                                    endRadius: 24
                                )
                            )
                            .frame(width: 42, height: 42)
                            .overlay(Circle().strokeBorder(pattern.color.opacity(0.4), lineWidth: 1))
                        Image(systemName: "wind")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(pattern.color)
                    }
                }
                Text(pattern.title)
                    .font(SanctuaryFont.roundedTitle(13))
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                Text(cadence)
                    .font(SanctuaryFont.roundedCaption(10).monospacedDigit())
                    .foregroundStyle(isActive ? pattern.color : palette.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .padding(.horizontal, 6)
            .sanctuaryGlass(cornerRadius: 20, tint: isActive ? pattern.color.opacity(palette.isDark ? 0.24 : 0.16) : nil)
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(isActive ? pattern.color : Color.clear, lineWidth: 1.6))
            .shadow(color: isActive ? pattern.color.opacity(0.24) : .clear, radius: 10, y: 4)
        }
        .buttonStyle(.tactile)
    }
}

/// Apple Mindfulness-inspired 8-petal blooming lotus mandala expanding and rotating with breath scale.
struct BreathLotusMandala: View {
    let color: Color
    let palette: SanctuaryPalette
    let scale: CGFloat
    let reduceMotion: Bool

    var body: some View {
        let bloomProgress = min(1.0, max(0.0, Double(scale - 0.65) / 0.43))
        let globalTwist = reduceMotion ? 0.0 : bloomProgress * 45.0
        let petalWidth = 90 * scale
        let petalHeight = 132 * scale
        let radialOffset = -(14.0 + bloomProgress * 24.0)

        ZStack {
            ForEach(0..<8, id: \.self) { index in
                Ellipse()
                    .fill(
                        LinearGradient(
                            colors: [
                                color.opacity(palette.isDark ? 0.32 : 0.26),
                                palette.primaryAccent.opacity(0.08)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(
                        Ellipse()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [color.opacity(0.42), palette.secondaryAccent.opacity(0.10)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 0.8
                            )
                    )
                    .frame(width: petalWidth, height: petalHeight)
                    .offset(y: radialOffset)
                    .rotationEffect(.degrees(Double(index) * 45.0 + globalTwist))
                    .blendMode(palette.isDark ? .plusLighter : .normal)
            }
        }
    }
}

/// Blooming 8-petal lotus breath sphere synced with Dual Sanctuary gradients and phase countdown.
struct BreathSphereView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let selected: BreathPattern
    let phase: String
    let phaseRemaining: Double?
    let scale: CGFloat
    let palette: SanctuaryPalette

    var body: some View {
        let selectedAsset = selected.titleKey.replacingOccurrences(of: ".", with: "_")

        ZStack {
            Circle()
                .fill(selected.color.opacity(palette.isDark ? 0.16 : 0.12))
                .frame(width: 248 * scale, height: 248 * scale)
                .blur(radius: 12)

            BreathLotusMandala(
                color: selected.color,
                palette: palette,
                scale: scale,
                reduceMotion: reduceMotion
            )

            Circle()
                .stroke(
                    LinearGradient(
                        colors: [selected.color.opacity(0.85), palette.primaryAccent.opacity(0.25)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.8
                )
                .frame(width: 204 * scale, height: 204 * scale)

            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            selected.color.opacity(palette.isDark ? 0.26 : 0.18),
                            palette.elevatedSurface.opacity(0.58)
                        ],
                        center: .center,
                        startRadius: 4,
                        endRadius: 96
                    )
                )
                .frame(width: 176 * scale, height: 176 * scale)
                .overlay {
                    if UIImage(named: selectedAsset) != nil {
                        Image(decorative: selectedAsset)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 112 * scale, height: 112 * scale)
                            .clipShape(Circle())
                            .opacity(0.22)
                    }
                }
                .overlay {
                    VStack(spacing: 4) {
                        Text(phase)
                            .font(SanctuaryFont.serifTitle(22))
                            .foregroundStyle(palette.textPrimary)
                            .contentTransition(reduceMotion ? .identity : .opacity)
                            .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: phase)

                        if let remaining = phaseRemaining {
                            Text(String(format: "%.1fs", max(0.1, remaining)))
                                .font(SanctuaryFont.roundedCaption(13).monospacedDigit())
                                .foregroundStyle(selected.color)
                                .contentTransition(reduceMotion ? .identity : .numericText(countsDown: true))
                                .animation(reduceMotion ? nil : .linear(duration: 0.08), value: remaining)
                        }
                    }
                }
                .shadow(color: selected.color.opacity(0.26), radius: 18)
        }
        .frame(height: 276)
    }
}

/// Summary card showing inhale/hold/exhale cadence and round count.
struct BreathSummaryCard: View {
    let selected: BreathPattern
    let palette: SanctuaryPalette

    var body: some View {
        let summary = "\(BreathPattern.formattedSeconds(selected.inhale))s / " +
            "\(BreathPattern.formattedSeconds(selected.hold))s / " +
            "\(BreathPattern.formattedSeconds(selected.exhale))s"
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("INHALE / HOLD / EXHALE")
                    .font(SanctuaryFont.roundedCaption(10))
                    .foregroundStyle(palette.textSecondary)
                Text(summary)
                    .font(SanctuaryFont.roundedTitle(15).monospacedDigit())
                    .foregroundStyle(palette.textPrimary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text("TOTAL CYCLES")
                    .font(SanctuaryFont.roundedCaption(10))
                    .foregroundStyle(palette.textSecondary)
                Text(L("%lld Rounds", selected.rounds))
                    .font(SanctuaryFont.roundedTitle(15))
                    .foregroundStyle(selected.color)
            }
        }
        .padding(18)
        .sanctuaryGlass(cornerRadius: 22)
    }
}
