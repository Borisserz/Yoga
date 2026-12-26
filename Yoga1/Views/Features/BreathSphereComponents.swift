internal import SwiftUI

/// Sculptural 3D travertine/glass ritual card framed on a clean native Apple card.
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
        ].joined(separator: "·")

        Button(action: action) {
            VStack(spacing: 7) {
                if BundledAssetRegistry.hasImage(named: breathAsset) {
                    SanctuaryArtworkPortal(
                        assetName: breathAsset,
                        size: 82,
                        shape: .rounded(10),
                        borderWidth: 0.75
                    )
                } else {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(isActive ? palette.accentSurface : palette.subtleFill)
                            .frame(width: 82, height: 82)
                        Image(systemName: "wind")
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundStyle(palette.breathTeal)
                    }
                }

                Text(pattern.title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(isActive ? palette.primaryAccent : palette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Text(cadence)
                    .font(.system(.caption2, design: .rounded).weight(.medium).monospacedDigit())
                    .foregroundStyle(palette.textSecondary)
            }
            .frame(width: 104)
            .padding(8)
            .background(
                RoundedRectangle(cornerRadius: SanctuaryRadius.card, style: .continuous)
                    .fill(palette.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: SanctuaryRadius.card, style: .continuous)
                    .strokeBorder(isActive ? palette.primaryAccent : Color.clear, lineWidth: 1.75)
            )
        }
        .buttonStyle(.tactile)
    }
}

/// Apple Watch Mindfulness-inspired 8-petal blooming lotus with lush translucent teal/pine depth.
struct BreathLotusMandala: View, Animatable {
    let color: Color
    let palette: SanctuaryPalette
    var scale: CGFloat
    let reduceMotion: Bool

    var animatableData: CGFloat {
        get { scale }
        set { scale = newValue }
    }

    var body: some View {
        let bloomProgress = min(1.0, max(0.0, Double(scale - 0.65) / 0.43))
        let globalTwist = reduceMotion ? 0.0 : bloomProgress * 45.0
        let radialOffset = -(15.0 + bloomProgress * 24.0)

        ZStack {
            Circle()
                .stroke(color.opacity(palette.isDark ? 0.22 : 0.16), lineWidth: 1.0)
                .frame(width: 214, height: 214)

            ForEach(0..<8, id: \.self) { index in
                Ellipse()
                    .fill(
                        (index.isMultiple(of: 2) ? color : palette.primaryAccent)
                            .opacity(palette.isDark ? 0.28 : 0.22)
                    )
                    .frame(width: 92, height: 134)
                    .offset(y: radialOffset)
                    .rotationEffect(.degrees(Double(index) * 45.0 + globalTwist))
            }

            ForEach(0..<8, id: \.self) { index in
                Ellipse()
                    .fill(palette.primaryAccent.opacity(palette.isDark ? 0.20 : 0.14))
                    .frame(width: 58, height: 86)
                    .offset(y: radialOffset * 0.62)
                    .rotationEffect(.degrees(Double(index) * 45.0 + 22.5 - globalTwist * 0.7))
            }
        }
        .scaleEffect(scale)
    }
}

/// High-contrast blooming breath centerpiece on a clean native gallery card.
struct BreathSphereView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let selected: BreathPattern
    let phase: String
    let phaseEndDate: Date?
    let pausedRemaining: Double?
    let isPaused: Bool
    let scale: CGFloat
    let palette: SanctuaryPalette

    init(
        selected: BreathPattern,
        phase: String,
        phaseRemaining: Double? = nil,
        phaseEndDate: Date? = nil,
        isPaused: Bool = false,
        scale: CGFloat,
        palette: SanctuaryPalette
    ) {
        self.selected = selected
        self.phase = phase
        self.isPaused = isPaused
        self.pausedRemaining = phaseRemaining
        self.phaseEndDate = phaseEndDate ?? phaseRemaining.map { Date().addingTimeInterval($0) }
        self.scale = scale
        self.palette = palette
    }

    var body: some View {
        let accent = palette.breathTeal

        VStack(spacing: 14) {
            ZStack {
                BreathLotusMandala(
                    color: accent,
                    palette: palette,
                    scale: scale,
                    reduceMotion: reduceMotion
                )

                Circle()
                    .fill(palette.surface.opacity(palette.isDark ? 0.90 : 0.94))
                    .frame(width: 136, height: 136)
                    .overlay {
                        Circle()
                            .strokeBorder(accent.opacity(0.45), lineWidth: 1.5)
                    }
                    .scaleEffect(0.88 + (scale - 0.65) * 0.26)

                VStack(spacing: 4) {
                    Text(phase)
                        .font(.headline)
                        .foregroundStyle(accent)
                        .contentTransition(reduceMotion ? .identity : .opacity)
                        .animation(SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion), value: phase)

                    if let phaseEndDate {
                        BreathPhaseCountdownText(
                            endDate: phaseEndDate,
                            pausedRemaining: pausedRemaining,
                            isPaused: isPaused,
                            accent: palette.textPrimary,
                            reduceMotion: reduceMotion
                        )
                    } else {
                        Text(selected.title)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(palette.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .padding(.horizontal, 12)
                    }
                }
            }
            .frame(height: 248)

            VStack(spacing: 3) {
                Text(selected.title)
                    .font(.title3.bold())
                    .foregroundStyle(palette.textPrimary)
                Text(
                    L(
                        "%@ s / %@ s / %@ s",
                        BreathPattern.formattedSeconds(selected.inhale),
                        BreathPattern.formattedSeconds(selected.hold),
                        BreathPattern.formattedSeconds(selected.exhale)
                    )
                )
                .font(.footnote)
                .foregroundStyle(palette.textSecondary)
            }
        }
        .padding(.vertical, 18)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.hero)
    }
}

private struct BreathPhaseCountdownText: View {
    @Environment(\.scenePhase) private var scenePhase

    let endDate: Date
    let pausedRemaining: Double?
    let isPaused: Bool
    let accent: Color
    let reduceMotion: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.1, paused: isPaused || scenePhase != .active)) { timeline in
            let remaining: Double = {
                if isPaused, let pausedRemaining {
                    return max(0.1, pausedRemaining)
                }
                return max(0.1, endDate.timeIntervalSince(timeline.date))
            }()
            let formatted = String(format: "%.1f", locale: AppLanguageManager.formattingLocale, remaining)
            Text(L("%@ s", formatted))
                .font(.system(.title2, design: .rounded).bold().monospacedDigit())
                .foregroundStyle(accent)
                .contentTransition(reduceMotion || isPaused ? .identity : .numericText(countsDown: true))
                .animation(reduceMotion || isPaused ? nil : .linear(duration: 0.08), value: Int((remaining * 10).rounded()))
        }
    }
}

/// Clean single-row cadence summary.
struct BreathSummaryCard: View {
    let selected: BreathPattern
    let palette: SanctuaryPalette

    var body: some View {
        let summary = L(
            "%@ s / %@ s / %@ s",
            BreathPattern.formattedSeconds(selected.inhale),
            BreathPattern.formattedSeconds(selected.hold),
            BreathPattern.formattedSeconds(selected.exhale)
        )
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Inhale · Hold · Exhale")
                    .font(.caption)
                    .foregroundStyle(palette.textSecondary)
                Text(summary)
                    .font(.system(.subheadline, design: .rounded).weight(.semibold).monospacedDigit())
                    .foregroundStyle(palette.textPrimary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("Total Cycles")
                    .font(.caption)
                    .foregroundStyle(palette.textSecondary)
                Text(L("%lld Rounds", selected.rounds))
                    .font(.system(.subheadline, design: .rounded).weight(.semibold).monospacedDigit())
                    .foregroundStyle(palette.primaryAccent)
            }
        }
        .padding(16)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }
}
