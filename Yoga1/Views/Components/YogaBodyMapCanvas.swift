internal import SwiftUI

struct BodyZoneRenderState: Sendable {
    let zone: BodyZoneRenderStateZone
    let color: Color
    let intensity: Double
    let isSelected: Bool
    let isActive: Bool
}

typealias BodyZoneRenderStateZone = BodyFocusZone

/// Crisp 7-petal geometric Balance Lotus rendering 7-day zone balance or selected focus areas.
struct BalanceLotusCanvas: View {
    let zoneStates: [BodyZoneRenderState]
    let focusedZone: BodyFocusZone?
    let accentColor: Color
    let palette: SanctuaryPalette
    let lotusRadius: CGFloat
    let breathScale: Double
    let isAnimating: Bool

    var body: some View {
        Canvas { context, size in
            let rect = CGRect(origin: .zero, size: size)
            drawGuideRings(context: &context, rect: rect)

            let sortedStates = zoneStates.sorted { lhs, rhs in
                drawPriority(lhs) < drawPriority(rhs)
            }
            for state in sortedStates {
                drawPetal(context: &context, rect: rect, state: state)
            }
        }
        .accessibilityHidden(true)
    }

    private func drawPriority(_ state: BodyZoneRenderState) -> Int {
        if state.zone == focusedZone { return 3 }
        if state.isSelected { return 2 }
        if state.isActive { return 1 }
        return 0
    }

    private func drawGuideRings(context: inout GraphicsContext, rect: CGRect) {
        let guides = BalanceLotusGeometry.guideRingsPath(in: rect, maxRadius: lotusRadius)
        context.stroke(
            guides,
            with: .color(palette.border.opacity(palette.isDark ? 0.38 : 0.52)),
            style: StrokeStyle(lineWidth: 0.7, lineCap: .round)
        )
    }

    private func drawPetal(context: inout GraphicsContext, rect: CGRect, state: BodyZoneRenderState) {
        let isFocused = (state.zone == focusedZone) || state.isSelected
        let isLit = state.isActive || isFocused
        let baseBloom = BalanceLotusGeometry.bloomFactor(
            intensity: state.intensity,
            isSelected: isFocused,
            isActive: state.isActive
        )
        let breathDelta = isAnimating ? (breathScale - 0.5) * (isFocused ? 0.07 : 0.03) : 0.0
        let bloom = min(1.06, max(0.06, baseBloom + breathDelta))
        let petal = BalanceLotusGeometry.petalPath(for: state.zone, bloomFactor: bloom, in: rect, maxRadius: lotusRadius)
        let start = BalanceLotusGeometry.point(for: state.zone, radius: lotusRadius * 0.12, in: rect)
        let tip = BalanceLotusGeometry.point(
            for: state.zone,
            radius: lotusRadius * (0.12 + 0.44 + 0.44 * CGFloat(bloom)),
            in: rect
        )

        let fillColors: [Color] = isLit
            ? [
                state.color.opacity(isFocused ? 0.36 : 0.24),
                state.color.opacity(isFocused ? 0.80 : 0.62),
                state.color.opacity(isFocused ? 0.96 : 0.84)
            ]
            : [
                palette.subtleFill.opacity(0.65),
                palette.elevatedSurface
            ]

        context.fill(
            petal,
            with: .linearGradient(Gradient(colors: fillColors), startPoint: start, endPoint: tip)
        )

        let vein = BalanceLotusGeometry.petalVeinPath(for: state.zone, bloomFactor: bloom, in: rect, maxRadius: lotusRadius)
        context.stroke(
            vein,
            with: .color(Color.white.opacity(isLit ? 0.38 : (palette.isDark ? 0.10 : 0.28))),
            style: StrokeStyle(lineWidth: 0.75, lineCap: .round)
        )

        let rimColor: Color = isFocused
            ? palette.textPrimary.opacity(palette.isDark ? 0.75 : 0.35)
            : (isLit ? state.color.opacity(0.60) : palette.border.opacity(palette.isDark ? 0.45 : 0.62))
        context.stroke(
            petal,
            with: .color(rimColor),
            style: StrokeStyle(lineWidth: isFocused ? 1.5 : 0.75, lineJoin: .round)
        )
    }
}
