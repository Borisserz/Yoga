internal import SwiftUI

/// 7-petal botanical mandala geometry mapping each `BodyFocusZone` to an organic lotus petal
/// radiating evenly around center so every zone is visible at a glance without anatomical figures.
nonisolated enum BalanceLotusGeometry {
    static let orderedZones: [BodyFocusZone] = [
        .calm,
        .neck,
        .shoulders,
        .hamstrings,
        .hips,
        .core,
        .back
    ]

    static func angle(for zone: BodyFocusZone) -> Double {
        let idx = orderedZones.firstIndex(of: zone) ?? 0
        return -Double.pi / 2.0 + Double(idx) * (2.0 * Double.pi / Double(orderedZones.count))
    }

    static func bloomFactor(intensity: Double, isSelected: Bool, isActive: Bool) -> Double {
        let clamped = min(1.0, max(0.0, intensity))
        let activeBloom = isActive ? (0.28 + 0.72 * clamped) : 0.10
        return isSelected ? max(activeBloom, 0.94) : activeBloom
    }

    static func petalPath(
        for zone: BodyFocusZone,
        bloomFactor: Double,
        in rect: CGRect,
        maxRadius: CGFloat
    ) -> Path {
        let clamped = CGFloat(min(1.15, max(0.0, bloomFactor)))
        let theta = angle(for: zone)
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let u0 = maxRadius * 0.12
        let length = maxRadius * (0.44 + 0.44 * clamped)
        let uTip = u0 + length
        let halfWidth = length * 0.36

        var path = Path()
        let base = rotated(u: u0, v: 0, angle: theta, origin: center)
        let tip = rotated(u: uTip, v: 0, angle: theta, origin: center)

        path.move(to: base)
        path.addCurve(
            to: tip,
            control1: rotated(u: u0 + length * 0.34, v: halfWidth * 1.08, angle: theta, origin: center),
            control2: rotated(u: u0 + length * 0.80, v: halfWidth * 0.78, angle: theta, origin: center)
        )
        path.addCurve(
            to: base,
            control1: rotated(u: u0 + length * 0.80, v: -halfWidth * 0.78, angle: theta, origin: center),
            control2: rotated(u: u0 + length * 0.34, v: -halfWidth * 1.08, angle: theta, origin: center)
        )
        path.closeSubpath()
        return path
    }

    static func petalVeinPath(
        for zone: BodyFocusZone,
        bloomFactor: Double,
        in rect: CGRect,
        maxRadius: CGFloat
    ) -> Path {
        let clamped = CGFloat(min(1.15, max(0.0, bloomFactor)))
        let theta = angle(for: zone)
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let u0 = maxRadius * 0.12
        let length = maxRadius * (0.44 + 0.44 * clamped)

        var path = Path()
        path.move(to: rotated(u: u0 + length * 0.16, v: 0, angle: theta, origin: center))
        path.addLine(to: rotated(u: u0 + length * 0.76, v: 0, angle: theta, origin: center))
        return path
    }

    static func point(for zone: BodyFocusZone, radius: CGFloat, in rect: CGRect) -> CGPoint {
        let theta = angle(for: zone)
        return rotated(u: radius, v: 0, angle: theta, origin: CGPoint(x: rect.midX, y: rect.midY))
    }

    static func guideRingsPath(in rect: CGRect, maxRadius: CGFloat) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let factors: [CGFloat] = [0.42, 0.72, 1.0]

        for factor in factors {
            let r = maxRadius * factor
            path.addEllipse(in: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
        }

        for zone in orderedZones {
            path.move(to: point(for: zone, radius: maxRadius * 0.18, in: rect))
            path.addLine(to: point(for: zone, radius: maxRadius, in: rect))
        }

        return path
    }

    static func symbol(for zone: BodyFocusZone) -> String {
        switch zone {
        case .back: return "figure.strengthtraining.functional"
        case .neck: return "person.bust"
        case .hips: return "figure.flexibility"
        case .shoulders: return "figure.arms.open"
        case .core: return "flame.fill"
        case .hamstrings: return "figure.walk"
        case .calm: return "leaf.fill"
        }
    }

    private static func rotated(u: CGFloat, v: CGFloat, angle: Double, origin: CGPoint) -> CGPoint {
        let cosA = CGFloat(cos(angle))
        let sinA = CGFloat(sin(angle))
        return CGPoint(
            x: origin.x + u * cosA - v * sinA,
            y: origin.y + u * sinA + v * cosA
        )
    }
}
