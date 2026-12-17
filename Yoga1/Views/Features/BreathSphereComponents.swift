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
                if BundledAssetRegistry.hasImage(named: breathAsset) {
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
        let radialOffset = -(14.0 + bloomProgress * 22.0)

        ZStack {
            ForEach(0..<8, id: \.self) { index in
                Ellipse()
                    .fill(
                        LinearGradient(
                            colors: [
                                color.opacity(palette.isDark ? 0.30 : 0.24),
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
                    .frame(width: 90, height: 132)
                    .offset(y: radialOffset)
                    .rotationEffect(.degrees(Double(index) * 45.0 + globalTwist))
                    .blendMode(palette.isDark ? .plusLighter : .normal)
            }

            ForEach(0..<8, id: \.self) { index in
                Ellipse()
                    .fill(color.opacity(palette.isDark ? 0.16 : 0.12))
                    .frame(width: 58, height: 84)
                    .offset(y: radialOffset * 0.6)
                    .rotationEffect(.degrees(Double(index) * 45.0 + 22.5 - globalTwist * 0.7))
                    .blendMode(palette.isDark ? .plusLighter : .normal)
            }
        }
        .scaleEffect(scale)
    }
}

/// Blooming 8-petal lotus breath sphere synced with Dual Sanctuary gradients and phase countdown.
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
        let selectedAsset = selected.titleKey.replacingOccurrences(of: ".", with: "_")
        let hasSelectedAsset = BundledAssetRegistry.hasImage(named: selectedAsset)

        ZStack {
            Group {
                Circle()
                    .fill(selected.color.opacity(palette.isDark ? 0.16 : 0.12))
                    .frame(width: 248, height: 248)
                    .blur(radius: 12)
                    .scaleEffect(scale)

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
                    .frame(width: 204, height: 204)
                    .scaleEffect(scale)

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
                    .frame(width: 176, height: 176)
                    .overlay {
                        if hasSelectedAsset {
                            Image(decorative: selectedAsset)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 112, height: 112)
                                .clipShape(Circle())
                                .opacity(0.22)
                        }
                    }
                    .shadow(color: selected.color.opacity(0.26), radius: 18)
                    .scaleEffect(scale)
            }

            VStack(spacing: 4) {
                Text(phase)
                    .font(SanctuaryFont.serifTitle(22))
                    .foregroundStyle(palette.textPrimary)
                    .contentTransition(reduceMotion ? .identity : .opacity)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: phase)

                if let phaseEndDate {
                    BreathPhaseCountdownText(
                        endDate: phaseEndDate,
                        pausedRemaining: pausedRemaining,
                        isPaused: isPaused,
                        accent: selected.color,
                        reduceMotion: reduceMotion
                    )
                }
            }
        }
        .frame(height: 276)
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
                .font(SanctuaryFont.roundedCaption(13).monospacedDigit())
                .foregroundStyle(accent)
                .contentTransition(reduceMotion || isPaused ? .identity : .numericText(countsDown: true))
                .animation(reduceMotion || isPaused ? nil : .linear(duration: 0.08), value: Int((remaining * 10).rounded()))
        }
    }
}

/// Summary card showing inhale/hold/exhale cadence and round count.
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
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }
}
