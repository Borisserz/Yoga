internal import SwiftUI
import Vision

// MARK: - PoseOverlayView 2.0

struct PoseOverlayView: View {
    let joints: [VNHumanBodyPoseObservation.JointName: CGPoint]
    var jointStates: [VNHumanBodyPoseObservation.JointName: JointAccuracy] = [:]
    var primaryAngle: AngleArcDiagnostic?
    var isCorrect: Bool = false
    var reduceMotion: Bool = false
    var videoAspectRatio: CGFloat? = 9.0 / 16.0

    private static let jade = Color(hex: 0x3DD6B5)
    private static let warmGold = Color(hex: 0xE5B869)
    private static let warmCoral = Color(hex: 0xE06D53)
    private static let unmeasured = Color.white.opacity(0.45)

    private static let boneSegments: [(VNHumanBodyPoseObservation.JointName, VNHumanBodyPoseObservation.JointName)] = [
        (.neck, .leftShoulder), (.neck, .rightShoulder), (.leftShoulder, .rightShoulder),
        (.leftShoulder, .leftHip), (.rightShoulder, .rightHip), (.leftHip, .rightHip),
        (.leftShoulder, .leftElbow), (.leftElbow, .leftWrist),
        (.rightShoulder, .rightElbow), (.rightElbow, .rightWrist),
        (.leftHip, .leftKnee), (.leftKnee, .leftAnkle),
        (.rightHip, .rightKnee), (.rightKnee, .rightAnkle),
        (.neck, .nose), (.nose, .leftEye), (.nose, .rightEye),
        (.leftEye, .leftEar), (.rightEye, .rightEar)
    ]

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            ZStack {
                Canvas { context, canvasSize in
                    drawBones(in: &context, size: canvasSize)
                    if let angle = primaryAngle {
                        drawAngleArc(angle, in: &context, size: canvasSize)
                    }
                    drawJoints(in: &context, size: canvasSize)
                }

                if let badge = angleBadgeLayout(in: size) {
                    angleDegreePill(degrees: badge.degrees, status: badge.status)
                        .position(badge.position)
                }
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: isCorrect)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Canvas Drawing

    private func drawBones(in context: inout GraphicsContext, size: CGSize) {
        let strokeStyle = StrokeStyle(lineWidth: isCorrect ? 6.5 : 5.5, lineCap: .round, lineJoin: .round)
        let shadowColor = isCorrect ? Self.jade.opacity(0.55) : Color.black.opacity(0.35)
        context.drawLayer { layerContext in
            layerContext.addFilter(.shadow(color: shadowColor, radius: isCorrect ? 6 : 4))
            for (startName, endName) in Self.boneSegments {
                guard let p1 = joints[startName], let p2 = joints[endName] else { continue }
                let start = scaled(p1, in: size)
                let end = scaled(p2, in: size)
                var path = Path()
                path.move(to: start)
                path.addLine(to: end)

                let color = segmentColor(from: startName, to: endName)
                layerContext.stroke(path, with: .color(color.opacity(0.92)), style: strokeStyle)
            }
        }
    }

    private func drawJoints(in context: inout GraphicsContext, size: CGSize) {
        for (name, point) in joints {
            let center = scaled(point, in: size)
            let statusColor = jointColor(for: name)
            let haloRadius: CGFloat = jointStates[name] != nil ? (isCorrect ? 13 : 11) : 8

            let haloRect = CGRect(
                x: center.x - haloRadius,
                y: center.y - haloRadius,
                width: haloRadius * 2,
                height: haloRadius * 2
            )
            context.fill(Path(ellipseIn: haloRect), with: .color(statusColor.opacity(0.28)))

            let ringRadius: CGFloat = 6.5
            let ringRect = CGRect(
                x: center.x - ringRadius,
                y: center.y - ringRadius,
                width: ringRadius * 2,
                height: ringRadius * 2
            )
            context.fill(Path(ellipseIn: ringRect), with: .color(statusColor))

            let coreRadius: CGFloat = 3.2
            let coreRect = CGRect(
                x: center.x - coreRadius,
                y: center.y - coreRadius,
                width: coreRadius * 2,
                height: coreRadius * 2
            )
            context.fill(Path(ellipseIn: coreRect), with: .color(.white))
        }
    }

    private func drawAngleArc(_ angle: AngleArcDiagnostic, in context: inout GraphicsContext, size: CGSize) {
        guard let geometry = resolvedAngleGeometry(angle, in: size) else { return }
        let color = color(for: angle.status)

        var wedge = Path()
        wedge.move(to: geometry.vertex)
        wedge.addArc(
            center: geometry.vertex,
            radius: 30,
            startAngle: .radians(geometry.startAngle),
            endAngle: .radians(geometry.endAngle),
            clockwise: geometry.clockwise
        )
        wedge.closeSubpath()
        context.fill(wedge, with: .color(color.opacity(0.20)))

        var arc = Path()
        arc.addArc(
            center: geometry.vertex,
            radius: 30,
            startAngle: .radians(geometry.startAngle),
            endAngle: .radians(geometry.endAngle),
            clockwise: geometry.clockwise
        )
        context.stroke(arc, with: .color(color), style: StrokeStyle(lineWidth: 3.2, lineCap: .round))
    }

    // MARK: - Angle Helpers

    private struct ResolvedAngleGeometry {
        let vertex: CGPoint
        let startAngle: Double
        let endAngle: Double
        let midAngle: Double
        let clockwise: Bool
    }

    private func resolvedAngleGeometry(_ angle: AngleArcDiagnostic, in size: CGSize) -> ResolvedAngleGeometry? {
        guard let fromPt = joints[angle.from],
              let vertexPt = joints[angle.vertex],
              let toPt = joints[angle.to] else {
            return nil
        }
        let from = scaled(fromPt, in: size)
        let vertex = scaled(vertexPt, in: size)
        let to = scaled(toPt, in: size)

        let a1 = Double(atan2(from.y - vertex.y, from.x - vertex.x))
        let a2 = Double(atan2(to.y - vertex.y, to.x - vertex.x))
        var diff = a2 - a1
        while diff > .pi { diff -= 2 * .pi }
        while diff < -.pi { diff += 2 * .pi }

        return ResolvedAngleGeometry(
            vertex: vertex,
            startAngle: a1,
            endAngle: a1 + diff,
            midAngle: a1 + diff * 0.5,
            clockwise: diff < 0
        )
    }

    private struct AngleBadgeLayout {
        let degrees: Int
        let status: JointAccuracy
        let position: CGPoint
    }

    private func angleBadgeLayout(in size: CGSize) -> AngleBadgeLayout? {
        guard let angle = primaryAngle,
              let geometry = resolvedAngleGeometry(angle, in: size),
              size.width > 40, size.height > 40 else {
            return nil
        }
        let distance: CGFloat = 52
        let rawX = geometry.vertex.x + CGFloat(cos(geometry.midAngle)) * distance
        let rawY = geometry.vertex.y + CGFloat(sin(geometry.midAngle)) * distance
        let clampedX = min(max(rawX, 36), size.width - 36)
        let clampedY = min(max(rawY, 24), size.height - 24)
        return AngleBadgeLayout(
            degrees: Int(angle.degrees.rounded()),
            status: angle.status,
            position: CGPoint(x: clampedX, y: clampedY)
        )
    }

    private func angleDegreePill(degrees: Int, status: JointAccuracy) -> some View {
        let tint = color(for: status)
        return Text("\(degrees)°")
            .font(SanctuaryFont.roundedCaption(13).monospacedDigit())
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color.black.opacity(0.75), in: Capsule())
            .overlay(Capsule().strokeBorder(tint, lineWidth: 1.5))
            .shadow(color: tint.opacity(0.45), radius: 6)
    }

    // MARK: - Color & Projection Mapping

    nonisolated static func scaledPoint(
        _ point: CGPoint,
        in size: CGSize,
        videoAspectRatio: CGFloat? = 9.0 / 16.0
    ) -> CGPoint {
        guard let aspect = videoAspectRatio, aspect > 0, size.width > 0, size.height > 0 else {
            return CGPoint(x: point.x * size.width, y: point.y * size.height)
        }
        let containerAspect = size.width / size.height
        let drawWidth: CGFloat
        let drawHeight: CGFloat
        let xOffset: CGFloat
        let yOffset: CGFloat
        if containerAspect < aspect {
            drawHeight = size.height
            drawWidth = size.height * aspect
            xOffset = (size.width - drawWidth) * 0.5
            yOffset = 0
        } else {
            drawWidth = size.width
            drawHeight = size.width / aspect
            xOffset = 0
            yOffset = (size.height - drawHeight) * 0.5
        }
        return CGPoint(x: xOffset + point.x * drawWidth, y: yOffset + point.y * drawHeight)
    }

    private func scaled(_ point: CGPoint, in size: CGSize) -> CGPoint {
        Self.scaledPoint(point, in: size, videoAspectRatio: videoAspectRatio)
    }

    private func jointColor(for joint: VNHumanBodyPoseObservation.JointName) -> Color {
        guard let status = jointStates[joint] else { return Self.unmeasured }
        return color(for: status)
    }

    private func segmentColor(
        from first: VNHumanBodyPoseObservation.JointName,
        to second: VNHumanBodyPoseObservation.JointName
    ) -> Color {
        switch (jointStates[first], jointStates[second]) {
        case let (lhs?, rhs?):
            return color(for: lhs.severity >= rhs.severity ? lhs : rhs)
        case let (lhs?, nil):
            return color(for: lhs)
        case let (nil, rhs?):
            return color(for: rhs)
        case (nil, nil):
            return Self.unmeasured
        }
    }

    private func color(for status: JointAccuracy) -> Color {
        switch status {
        case .good: return Self.jade
        case .adjust: return Self.warmGold
        case .off: return Self.warmCoral
        }
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        PoseOverlayView(
            joints: [
                .nose: CGPoint(x: 0.5, y: 0.16),
                .neck: CGPoint(x: 0.5, y: 0.24),
                .leftShoulder: CGPoint(x: 0.40, y: 0.28),
                .rightShoulder: CGPoint(x: 0.60, y: 0.28),
                .leftElbow: CGPoint(x: 0.25, y: 0.28),
                .rightElbow: CGPoint(x: 0.75, y: 0.28),
                .leftWrist: CGPoint(x: 0.14, y: 0.28),
                .rightWrist: CGPoint(x: 0.86, y: 0.28),
                .leftHip: CGPoint(x: 0.44, y: 0.50),
                .rightHip: CGPoint(x: 0.56, y: 0.50),
                .leftKnee: CGPoint(x: 0.30, y: 0.66),
                .rightKnee: CGPoint(x: 0.68, y: 0.68),
                .leftAnkle: CGPoint(x: 0.28, y: 0.86),
                .rightAnkle: CGPoint(x: 0.78, y: 0.86)
            ],
            jointStates: [
                .leftHip: .good,
                .leftKnee: .adjust,
                .leftAnkle: .good,
                .rightHip: .good,
                .rightKnee: .good,
                .rightAnkle: .good
            ],
            primaryAngle: AngleArcDiagnostic(
                from: .leftHip,
                vertex: .leftKnee,
                to: .leftAnkle,
                degrees: 104,
                targetMin: 85,
                targetMax: 115,
                status: .adjust
            ),
            isCorrect: false,
            videoAspectRatio: nil
        )
    }
}
