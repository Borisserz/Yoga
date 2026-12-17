internal import SwiftUI

/// Tactile horizontal tape ruler with tick snapping and haptic clicks,
/// adapted for Dual Sanctuary (`SanctuaryPalette` Day/Night).
struct SanctuaryTapeRuler: View {
    let title: LocalizedStringKey
    let unit: LocalizedStringKey
    let range: ClosedRange<Int>
    let step: Int
    @Binding var value: Int
    let palette: SanctuaryPalette

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragOffset: CGFloat = 0.0
    @State private var initialValueOnDrag: Int?

    private let stepWidth: CGFloat = 13.0

    init(
        title: LocalizedStringKey,
        unit: LocalizedStringKey,
        range: ClosedRange<Int>,
        step: Int = 1,
        value: Binding<Int>,
        palette: SanctuaryPalette
    ) {
        self.title = title
        self.unit = unit
        self.range = range
        self.step = max(1, step)
        self._value = value
        self.palette = palette
    }

    nonisolated static func snappedValue(raw: Int, in range: ClosedRange<Int>, step: Int = 1) -> Int {
        let clamped = min(range.upperBound, max(range.lowerBound, raw))
        let safeStep = max(1, step)
        guard safeStep > 1 else { return clamped }
        let offset = clamped - range.lowerBound
        let snappedOffset = Int((Double(offset) / Double(safeStep)).rounded()) * safeStep
        return min(range.upperBound, max(range.lowerBound, range.lowerBound + snappedOffset))
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(SanctuaryFont.roundedTitle(14))
                    .foregroundStyle(palette.textPrimary)

                Spacer()

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(value)")
                        .font(SanctuaryFont.roundedMetric(24))
                        .foregroundStyle(palette.primaryAccent)
                        .contentTransition(reduceMotion ? .identity : .numericText())
                        .animation(reduceMotion ? nil : .snappy(duration: 0.18), value: value)

                    Text(unit)
                        .font(SanctuaryFont.roundedCaption(12))
                        .foregroundStyle(palette.textSecondary)
                }
            }

            ZStack(alignment: .center) {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(palette.secondaryBackground.opacity(palette.isDark ? 0.55 : 0.72))
                    .frame(height: 50)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(palette.border, lineWidth: 1)
                    )

                GeometryReader { geo in
                    let center = geo.size.width / 2

                    HStack(alignment: .top, spacing: stepWidth - 2) {
                        ForEach(range, id: \.self) { tick in
                            let isMajor = tick % 5 == 0
                            let isSuperMajor = tick % 10 == 0

                            VStack(spacing: 3) {
                                Capsule()
                                    .fill(tickColor(for: tick, isMajor: isMajor, isSuperMajor: isSuperMajor))
                                    .frame(
                                        width: tick == value ? 2.5 : (isMajor ? 1.6 : 1.1),
                                        height: isSuperMajor ? 16 : (isMajor ? 11 : 6)
                                    )
                                    .frame(height: 16, alignment: .top)

                                if isSuperMajor || tick == range.lowerBound || tick == range.upperBound {
                                    Text("\(tick)")
                                        .font(SanctuaryFont.roundedCaption(9).monospacedDigit())
                                        .foregroundStyle(palette.textSecondary.opacity(0.82))
                                        .fixedSize(horizontal: true, vertical: false)
                                }
                            }
                            .frame(width: 2, height: 32, alignment: .top)
                        }
                    }
                    .frame(maxHeight: .infinity, alignment: .center)
                    .offset(x: center - CGFloat(value - range.lowerBound) * stepWidth + dragOffset)
                }
                .frame(height: 50)
                .clipped()
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.0),
                            .init(color: .black, location: 0.14),
                            .init(color: .black, location: 0.86),
                            .init(color: .clear, location: 1.0)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )

                VStack(spacing: 0) {
                    Capsule()
                        .fill(palette.primaryAccent)
                        .frame(width: 2.5, height: 24)
                    Circle()
                        .fill(palette.primaryAccent)
                        .frame(width: 5, height: 5)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 8)
                    .onChanged { gesture in
                        let startVal: Int
                        if let existing = initialValueOnDrag {
                            startVal = existing
                        } else {
                            initialValueOnDrag = value
                            startVal = value
                        }

                        let rawTarget = startVal + Int((-gesture.translation.width / stepWidth).rounded())
                        let snapped = Self.snappedValue(raw: rawTarget, in: range, step: step)

                        if snapped != value {
                            if reduceMotion {
                                value = snapped
                            } else {
                                withAnimation(.snappy(duration: 0.18)) {
                                    value = snapped
                                }
                            }
                            HapticsManager.shared.playSelection()
                        }

                        if rawTarget <= range.lowerBound && gesture.translation.width > 0 {
                            dragOffset = 0
                        } else if rawTarget >= range.upperBound && gesture.translation.width < 0 {
                            dragOffset = 0
                        } else {
                            dragOffset = gesture.translation.width + CGFloat(value - startVal) * stepWidth
                        }
                    }
                    .onEnded { _ in
                        initialValueOnDrag = nil
                        if reduceMotion {
                            dragOffset = 0
                        } else {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.74)) {
                                dragOffset = 0
                            }
                        }
                    }
            )
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(Text("\(value) ") + Text(unit))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment:
                let next = Self.snappedValue(raw: value + step, in: range, step: step)
                if next != value {
                    value = next
                    HapticsManager.shared.playSelection()
                }
            case .decrement:
                let prev = Self.snappedValue(raw: value - step, in: range, step: step)
                if prev != value {
                    value = prev
                    HapticsManager.shared.playSelection()
                }
            @unknown default:
                break
            }
        }
    }

    private func tickColor(for tick: Int, isMajor: Bool, isSuperMajor: Bool) -> Color {
        if tick == value {
            return palette.primaryAccent
        }
        if isSuperMajor {
            return palette.textPrimary.opacity(0.65)
        }
        if isMajor {
            return palette.textSecondary.opacity(0.55)
        }
        return palette.border.opacity(1.2)
    }
}
