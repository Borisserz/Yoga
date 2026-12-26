internal import SwiftUI

enum YogaBodyMapMode {
    case selector(selected: Set<BodyFocusZone>, onToggle: (BodyFocusZone) -> Void)
    case heatmap(summary: WeeklyBodyHeatmapSummary, selectedZone: BodyFocusZone?, onSelect: (BodyFocusZone) -> Void)
}

/// Interactive 7-petal Balance Lotus Mandala supporting focus-zone selection
/// and 7-day anatomical balance inspection (zero ThemeManager environment dependency for standalone testability).
struct YogaBodyMapView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    let mode: YogaBodyMapMode
    let palette: SanctuaryPalette
    var height: CGFloat = 264
    var isVisible: Bool = true

    @State private var medallionBump = false

    private var medallionSelectionToken: String {
        switch mode {
        case .selector(let selected, _):
            return selected.map(\.rawValue).sorted().joined(separator: ",")
        case .heatmap(let summary, let selectedZone, _):
            return "\(summary.totalActiveZones)-\(selectedZone?.rawValue ?? "none")"
        }
    }

    private var externalSelectedZone: BodyFocusZone? {
        guard case .heatmap(_, let selected, _) = mode else { return nil }
        return selected
    }

    private var activeTintColor: Color {
        if let zone = externalSelectedZone, let state = renderStates.first(where: { $0.zone == zone }), state.isActive {
            return state.color
        }
        return renderStates.first(where: { $0.isSelected })?.color ?? palette.primaryAccent
    }

    var body: some View {
        let states = renderStates
        let focused = externalSelectedZone

        GeometryReader { geo in
            let cardWidth = max(240, geo.size.width)
            let rect = CGRect(x: 0, y: 0, width: cardWidth, height: height)
            let lotusRadius = min(max(54, (cardWidth - 168) * 0.5), max(54, (height - 74) * 0.5))

            ZStack {
                BalanceLotusCanvas(
                    zoneStates: states,
                    focusedZone: focused,
                    accentColor: activeTintColor,
                    palette: palette,
                    lotusRadius: lotusRadius,
                    breathScale: 0.45,
                    isAnimating: false
                )
                .frame(width: cardWidth, height: height)

                petalHitTargets(rect: rect, lotusRadius: lotusRadius)
                perimeterLabelsLayer(states: states, rect: rect, lotusRadius: lotusRadius)
                centerMedallion(rect: rect)
            }
            .frame(width: cardWidth, height: height)
        }
        .frame(height: height)
        .sensoryFeedback(.selection, trigger: medallionSelectionToken)
    }

    private func centerMedallion(rect: CGRect) -> some View {
        ZStack {
            Circle()
                .fill(palette.surface)
                .overlay {
                    Circle()
                        .strokeBorder(palette.border, lineWidth: 0.75)
                }

            switch mode {
            case .heatmap(let summary, _, _):
                Text("\(summary.totalActiveZones)/\(BodyFocusZone.allCases.count)")
                    .font(.system(.caption, design: .rounded).bold().monospacedDigit())
                    .foregroundStyle(palette.textPrimary)
                    .contentTransition(reduceMotion ? .identity : .numericText())
            case .selector(let selected, _):
                if selected.isEmpty {
                    Image(systemName: "leaf.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(palette.primaryAccent)
                } else {
                    Text("\(selected.count)")
                        .font(.system(.headline, design: .rounded).bold().monospacedDigit())
                        .foregroundStyle(activeTintColor)
                        .contentTransition(reduceMotion ? .identity : .numericText())
                }
            }
        }
        .frame(width: 44, height: 44)
        .scaleEffect(medallionBump && !reduceMotion ? 1.08 : 1.0)
        .position(x: rect.midX, y: rect.midY)
        .allowsHitTesting(false)
        .onChange(of: medallionSelectionToken) { _, _ in
            guard !reduceMotion else { return }
            withAnimation(SanctuaryMotion.press) {
                medallionBump = true
            } completion: {
                withAnimation(SanctuaryMotion.snappy) {
                    medallionBump = false
                }
            }
        }
    }

    private func petalHitTargets(rect: CGRect, lotusRadius: CGFloat) -> some View {
        let hitDiameter = (lotusRadius + 8) * 2
        return Circle()
            .fill(Color.clear)
            .frame(width: hitDiameter, height: hitDiameter)
            .contentShape(Circle())
            .gesture(
                SpatialTapGesture(coordinateSpace: .local)
                    .onEnded { value in
                        let radius = lotusRadius + 8
                        let dx = value.location.x - radius
                        let dy = value.location.y - radius
                        let dist = hypot(dx, dy)
                        guard dist >= 22 && dist <= radius else { return }
                        let tapAngle = atan2(dy, dx)
                        if let zone = nearestZone(toAngle: tapAngle) {
                            handleTap(zone)
                        }
                    }
            )
            .position(x: rect.midX, y: rect.midY)
            .accessibilityHidden(true)
    }

    private func nearestZone(toAngle tapAngle: Double) -> BodyFocusZone? {
        BalanceLotusGeometry.orderedZones.min { lhs, rhs in
            angularDistance(tapAngle, BalanceLotusGeometry.angle(for: lhs))
                < angularDistance(tapAngle, BalanceLotusGeometry.angle(for: rhs))
        }
    }

    private func angularDistance(_ a: Double, _ b: Double) -> Double {
        var diff = (a - b).truncatingRemainder(dividingBy: 2 * .pi)
        if diff > .pi { diff -= 2 * .pi }
        if diff < -.pi { diff += 2 * .pi }
        return abs(diff)
    }

    private func perimeterLabelsLayer(states: [BodyZoneRenderState], rect: CGRect, lotusRadius: CGFloat) -> some View {
        let labelRadius = lotusRadius + 30
        return ZStack {
            ForEach(states, id: \.zone) { state in
                let raw = BalanceLotusGeometry.point(for: state.zone, radius: labelRadius, in: rect)
                let clampedX = min(max(raw.x, 56), max(56, rect.width - 56))
                let clampedY = min(max(raw.y, 18), max(18, rect.height - 18))
                zoneLabelPill(state: state)
                    .position(x: clampedX, y: clampedY)
            }
        }
    }

    private func zoneLabelPill(state: BodyZoneRenderState) -> some View {
        let isFocused = (state.zone == externalSelectedZone) || state.isSelected
        let focusedBg: Color = (state.intensity > 0.01 && state.intensity < 0.40) ? palette.primaryAccent : state.color
        let pillBg = isFocused ? focusedBg : palette.subtleFill
        let labelFg = isFocused ? palette.onPrimaryAccent : palette.textPrimary

        return Button {
            handleTap(state.zone)
        } label: {
            HStack(spacing: 4) {
                if !isFocused && state.isActive {
                    Circle()
                        .fill(state.color)
                        .frame(width: 6, height: 6)
                }
                Text(FlowBuilderEngine.focusZoneLabel(state.zone))
                    .font(.caption.weight(isFocused ? .semibold : .medium))
                    .foregroundStyle(labelFg)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: 96)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(Capsule().fill(pillBg))
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(FlowBuilderEngine.focusZoneLabel(state.zone))
        .accessibilityValue(accessibilityValue(for: state.zone))
        .accessibilityAddTraits(state.isSelected ? [.isSelected] : [])
    }

    // MARK: - Mode Resolution

    private var renderStates: [BodyZoneRenderState] {
        BalanceLotusGeometry.orderedZones.map(stateForZone)
    }

    private func stateForZone(_ zone: BodyFocusZone) -> BodyZoneRenderState {
        switch mode {
        case .selector(let selected, _):
            let isSelected = selected.contains(zone)
            let activeColor = (zone == .calm) ? palette.breathTeal : palette.primaryAccent
            return BodyZoneRenderState(
                zone: zone,
                color: isSelected ? activeColor : palette.elevatedSurface,
                intensity: isSelected ? 0.85 : 0.0,
                isSelected: isSelected,
                isActive: isSelected
            )

        case .heatmap(let summary, let selectedZone, _):
            let load = summary.load(for: zone)
            let isSelected = (selectedZone == zone)
            let intensity = load.normalizedIntensity
            guard intensity > 0.01 else {
                return BodyZoneRenderState(
                    zone: zone,
                    color: isSelected ? palette.primaryAccent : palette.elevatedSurface,
                    intensity: 0.0,
                    isSelected: isSelected,
                    isActive: isSelected
                )
            }
            let heatColor: Color = intensity >= 0.75
                ? palette.heatHigh
                : (intensity >= 0.40 ? palette.heatMid : palette.heatLow)
            return BodyZoneRenderState(
                zone: zone,
                color: heatColor,
                intensity: intensity,
                isSelected: isSelected,
                isActive: true
            )
        }
    }

    private func handleTap(_ zone: BodyFocusZone) {
        let anim = SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion)
        withAnimation(anim) {
            switch mode {
            case .selector(_, let onToggle):
                onToggle(zone)
            case .heatmap(_, _, let onSelect):
                onSelect(zone)
            }
        }
    }

    private func accessibilityValue(for zone: BodyFocusZone) -> String {
        switch mode {
        case .selector(let selected, _):
            return selected.contains(zone) ? L("Selected") : L("Not selected")
        case .heatmap(let summary, _, _):
            let load = summary.load(for: zone)
            return "\(L("%lld sessions", load.sessionHits)) · \(L("%lld min", load.minutes))"
        }
    }
}
