internal import SwiftUI

struct BodyZoneRenderState: Sendable {
    let zone: BodyFocusZone
    let color: Color
    let intensity: Double
    let isSelected: Bool
    let isActive: Bool
}

/// Luminous 7-petal translucent botanical mandala rendering 7-day zone balance or selected focus areas.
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
            drawAmbientAura(context: &context, rect: rect)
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

    private func drawAmbientAura(context: inout GraphicsContext, rect: CGRect) {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let haloRadius = lotusRadius * (isAnimating ? (1.10 + CGFloat(breathScale) * 0.12) : 1.12)
        let haloRect = CGRect(
            x: center.x - haloRadius,
            y: center.y - haloRadius,
            width: haloRadius * 2,
            height: haloRadius * 2
        )

        context.fill(
            Path(ellipseIn: haloRect),
            with: .radialGradient(
                Gradient(colors: [
                    accentColor.opacity(palette.isDark ? 0.20 : 0.13),
                    palette.secondaryAccent.opacity(palette.isDark ? 0.08 : 0.05),
                    .clear
                ]),
                center: center,
                startRadius: 0,
                endRadius: haloRadius
            )
        )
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

        if isLit {
            drawPetalGlow(context: &context, rect: rect, state: state, bloom: bloom)
        }

        let fillColors: [Color] = isLit
            ? [
                Color.white.opacity(palette.isDark ? 0.30 : 0.56),
                state.color.opacity(isFocused ? 0.78 : 0.62),
                state.color.opacity(isFocused ? 0.92 : 0.76)
            ]
            : [
                Color.white.opacity(palette.isDark ? 0.10 : 0.58),
                palette.elevatedSurface.opacity(palette.isDark ? 0.36 : 0.72)
            ]

        context.fill(
            petal,
            with: .linearGradient(Gradient(colors: fillColors), startPoint: start, endPoint: tip)
        )

        let vein = BalanceLotusGeometry.petalVeinPath(for: state.zone, bloomFactor: bloom, in: rect, maxRadius: lotusRadius)
        context.stroke(
            vein,
            with: .color(Color.white.opacity(isLit ? 0.42 : (palette.isDark ? 0.12 : 0.32))),
            style: StrokeStyle(lineWidth: 0.75, lineCap: .round)
        )

        let rimColor: Color = isFocused
            ? Color.white.opacity(palette.isDark ? 0.72 : 0.92)
            : (isLit ? state.color.opacity(0.65) : palette.border.opacity(palette.isDark ? 0.45 : 0.62))
        context.stroke(
            petal,
            with: .color(rimColor),
            style: StrokeStyle(lineWidth: isFocused ? 1.5 : 0.85, lineJoin: .round)
        )
    }

    private func drawPetalGlow(
        context: inout GraphicsContext,
        rect: CGRect,
        state: BodyZoneRenderState,
        bloom: Double
    ) {
        let midRadius = lotusRadius * (0.28 + 0.30 * CGFloat(bloom))
        let glowCenter = BalanceLotusGeometry.point(for: state.zone, radius: midRadius, in: rect)
        let glowRadius = lotusRadius * (state.isSelected || state.zone == focusedZone ? 0.46 : 0.36)
        let glowRect = CGRect(
            x: glowCenter.x - glowRadius,
            y: glowCenter.y - glowRadius,
            width: glowRadius * 2,
            height: glowRadius * 2
        )

        context.fill(
            Path(ellipseIn: glowRect),
            with: .radialGradient(
                Gradient(colors: [
                    state.color.opacity(state.isSelected ? 0.36 : 0.22),
                    state.color.opacity(0.08),
                    .clear
                ]),
                center: glowCenter,
                startRadius: 0,
                endRadius: glowRadius
            )
        )
    }
}
