internal import SwiftUI

/// Live ticking real-time circadian clock badge with moving analog clock hands (no bullet/sun dot).
/// Tapping cycles appearance mode (Auto → Day → Night) while reflecting live local time every second.
struct CircadianLiveClockPill: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var showsModeLabel: Bool = true
    var showsNextSwitch: Bool = false
    var allowsModeToggle: Bool = true

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        TimelineView(.periodic(from: .now, by: 1.0)) { context in
            let now = context.date
            let content = HStack(spacing: 6) {
                LiveAnalogClockDial(
                    date: now,
                    accent: palette.primaryAccent,
                    handColor: palette.textPrimary,
                    dialBorder: palette.border,
                    showSecondsHand: !reduceMotion
                )
                .frame(width: 18, height: 18)

                Text(formattedTime(now))
                    .font(.system(.footnote, design: .rounded).weight(.semibold).monospacedDigit())
                    .foregroundStyle(palette.textPrimary)
                    .contentTransition(reduceMotion ? .identity : .numericText())

                if showsNextSwitch {
                    Text(nextSwitchCaption(at: now))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(palette.primaryAccent)
                } else if showsModeLabel {
                    Text(modeCaption(at: now))
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(palette.primaryAccent)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(palette.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(palette.border, lineWidth: 1))

            if allowsModeToggle {
                Button {
                    HapticsManager.shared.playSelection()
                    cycleAppearanceMode()
                } label: {
                    content
                }
                .buttonStyle(.tactile)
                .accessibilityLabel(accessibilityText(at: now))
                .accessibilityHint(L("Tap to switch between automatic day and night mode"))
            } else {
                content
                    .accessibilityLabel(accessibilityText(at: now))
            }
        }
    }

    private func formattedTime(_ date: Date) -> String {
        let components = Calendar.current.dateComponents([.hour, .minute, .second], from: date)
        let h = components.hour ?? 0
        let m = components.minute ?? 0
        let s = components.second ?? 0
        return String(format: "%02d:%02d:%02d", h, m, s)
    }

    private func modeCaption(at date: Date) -> String {
        switch themeManager.appearanceMode {
        case .auto:
            let hour = Calendar.current.component(.hour, from: date)
            let isDay = (6..<20).contains(hour)
            return isDay ? L("Day") : L("Night")
        case .day:
            return L("Day")
        case .night:
            return L("Night")
        }
    }

    private func nextSwitchCaption(at date: Date) -> String {
        switch themeManager.appearanceMode {
        case .auto:
            let hour = Calendar.current.component(.hour, from: date)
            let isDay = (6..<20).contains(hour)
            return isDay ? L("Night at 20:00") : L("Day at 06:00")
        case .day:
            return L("Day")
        case .night:
            return L("Night")
        }
    }

    private func accessibilityText(at date: Date) -> String {
        "\(formattedTime(date)), \(modeCaption(at: date))"
    }

    private func cycleAppearanceMode() {
        switch themeManager.appearanceMode {
        case .auto:
            themeManager.appearanceMode = .day
        case .day:
            themeManager.appearanceMode = .night
        case .night:
            themeManager.appearanceMode = .auto
        }
    }
}

/// Crisp minimalist live analog watch dial driven by the current time.
private struct LiveAnalogClockDial: View {
    let date: Date
    let accent: Color
    let handColor: Color
    let dialBorder: Color
    let showSecondsHand: Bool

    var body: some View {
        Canvas { ctx, size in
            drawDial(in: &ctx, size: size)
        }
    }

    private func drawDial(in ctx: inout GraphicsContext, size: CGSize) {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let radius = min(size.width, size.height) / 2 - 1

        let ringRect = CGRect(
            x: center.x - radius,
            y: center.y - radius,
            width: radius * 2,
            height: radius * 2
        )
        let ring = Path(ellipseIn: ringRect)
        ctx.stroke(ring, with: .color(accent.opacity(0.65)), lineWidth: 1.35)

        let cal = Calendar.current
        let hour = Double(cal.component(.hour, from: date) % 12)
        let minute = Double(cal.component(.minute, from: date))
        let second = Double(cal.component(.second, from: date))

        let fullTurn: Double = Double.pi * 2.0
        let topOffset: Double = Double.pi / 2.0
        let hourFraction: Double = (hour + minute / 60.0) / 12.0
        let minuteFraction: Double = (minute + second / 60.0) / 60.0
        let secondFraction: Double = second / 60.0

        let hourAngle: Double = hourFraction * fullTurn - topOffset
        let minuteAngle: Double = minuteFraction * fullTurn - topOffset
        let secondAngle: Double = secondFraction * fullTurn - topOffset

        drawHand(
            in: &ctx,
            center: center,
            angle: hourAngle,
            length: radius * 0.50,
            width: 1.5,
            color: handColor
        )
        drawHand(
            in: &ctx,
            center: center,
            angle: minuteAngle,
            length: radius * 0.72,
            width: 1.25,
            color: handColor
        )
        if showSecondsHand {
            drawHand(
                in: &ctx,
                center: center,
                angle: secondAngle,
                length: radius * 0.78,
                width: 0.9,
                color: accent
            )
        }

        let pivotRect = CGRect(x: center.x - 1.1, y: center.y - 1.1, width: 2.2, height: 2.2)
        let pivot = Path(ellipseIn: pivotRect)
        ctx.fill(pivot, with: .color(accent))
    }

    private func drawHand(
        in ctx: inout GraphicsContext,
        center: CGPoint,
        angle: Double,
        length: CGFloat,
        width: CGFloat,
        color: Color
    ) {
        var path = Path()
        path.move(to: center)
        path.addLine(to: CGPoint(
            x: center.x + CGFloat(cos(angle)) * length,
            y: center.y + CGFloat(sin(angle)) * length
        ))
        ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
    }
}

#Preview {
    CircadianLiveClockPill()
        .padding()
        .environment(ThemeManager.shared)
}

/// Full-width circadian row: live ticking clock on the left, next Day/Night switch time on the right.
struct CircadianSwitchStatusRow: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        TimelineView(.periodic(from: .now, by: 1.0)) { context in
            let now = context.date
            HStack {
                CircadianLiveClockPill(showsModeLabel: false, showsNextSwitch: false, allowsModeToggle: true)

                Spacer()

                Text(switchLabel(at: now))
                    .font(.system(.caption, design: .rounded).weight(.semibold).monospacedDigit())
                    .foregroundStyle(palette.primaryAccent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(palette.accentSurface, in: Capsule())
            }
        }
    }

    private func switchLabel(at date: Date) -> String {
        switch themeManager.appearanceMode {
        case .auto:
            let hour = Calendar.current.component(.hour, from: date)
            let isDay = (6..<20).contains(hour)
            return isDay ? L("Night at 20:00") : L("Day at 06:00")
        case .day:
            return L("Day")
        case .night:
            return L("Night")
        }
    }
}
