internal import SwiftUI
import Vision

// MARK: - PoseOverlayView 3.0 (Living Sculpted Anatomical Muscle Silhouette)

/// Renders a live articulated anatomical muscle silhouette over Apple Vision joints
/// (replacing the thin stick-figure skeleton) with tapered muscle bellies, sculpted torso,
/// organic breathing pulse, and clear joint-angle diagnostics.
struct PoseOverlayView: View {
    let joints: [VNHumanBodyPoseObservation.JointName: CGPoint]
    var jointStates: [VNHumanBodyPoseObservation.JointName: JointAccuracy] = [:]
    var primaryAngle: AngleArcDiagnostic?
    var isCorrect: Bool = false
    var reduceMotion: Bool = false
    var videoAspectRatio: CGFloat? = 9.0 / 16.0

    private static let jade = Color(hex: 0x34C698)
    private static let warmGold = Color(hex: 0xFF9F0A)
    private static let warmCoral = Color(hex: 0xFF453A)
    private static let neutralBody = Color.white.opacity(0.68)

    private struct MuscleLimbSpec {
        let start: VNHumanBodyPoseObservation.JointName
        let end: VNHumanBodyPoseObservation.JointName
        let proximalWidthRatio: CGFloat
        let bellyWidthRatio: CGFloat
        let distalWidthRatio: CGFloat
        let bellyPosition: CGFloat
    }

    private static let muscleLimbs: [MuscleLimbSpec] = [
        // Thighs (Quadriceps / Hamstrings)
        MuscleLimbSpec(start: .leftHip, end: .leftKnee, proximalWidthRatio: 0.145, bellyWidthRatio: 0.165, distalWidthRatio: 0.095, bellyPosition: 0.36),
        MuscleLimbSpec(start: .rightHip, end: .rightKnee, proximalWidthRatio: 0.145, bellyWidthRatio: 0.165, distalWidthRatio: 0.095, bellyPosition: 0.36),
        // Lower Legs (Calves / Gastrocnemius)
        MuscleLimbSpec(start: .leftKnee, end: .leftAnkle, proximalWidthRatio: 0.092, bellyWidthRatio: 0.118, distalWidthRatio: 0.052, bellyPosition: 0.32),
        MuscleLimbSpec(start: .rightKnee, end: .rightAnkle, proximalWidthRatio: 0.092, bellyWidthRatio: 0.118, distalWidthRatio: 0.052, bellyPosition: 0.32),
        // Upper Arms (Deltoid -> Biceps/Triceps)
        MuscleLimbSpec(start: .leftShoulder, end: .leftElbow, proximalWidthRatio: 0.115, bellyWidthRatio: 0.105, distalWidthRatio: 0.072, bellyPosition: 0.42),
        MuscleLimbSpec(start: .rightShoulder, end: .rightElbow, proximalWidthRatio: 0.115, bellyWidthRatio: 0.105, distalWidthRatio: 0.072, bellyPosition: 0.42),
        // Forearms (Brachioradialis -> Wrist)
        MuscleLimbSpec(start: .leftElbow, end: .leftWrist, proximalWidthRatio: 0.076, bellyWidthRatio: 0.082, distalWidthRatio: 0.044, bellyPosition: 0.28),
        MuscleLimbSpec(start: .rightElbow, end: .rightWrist, proximalWidthRatio: 0.076, bellyWidthRatio: 0.082, distalWidthRatio: 0.044, bellyPosition: 0.28),
    ]

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size

            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { timeline in
                let t = reduceMotion ? 0.0 : timeline.date.timeIntervalSinceReferenceDate
                let breath = reduceMotion ? 0.5 : (0.5 + 0.5 * sin(t * 2.1))

                ZStack {
                    Canvas { context, canvasSize in
                        let bodyScale = estimatedBodyScale(in: canvasSize)
                        drawAnatomicalTorso(in: &context, size: canvasSize, bodyScale: bodyScale, breath: breath)
                        drawAnatomicalHeadAndNeck(in: &context, size: canvasSize, bodyScale: bodyScale)
                        drawAnatomicalLimbs(in: &context, size: canvasSize, bodyScale: bodyScale, breath: breath)
                        if let angle = primaryAngle {
                            drawAngleArc(angle, in: &context, size: canvasSize)
                        }
                        drawEvaluatedJoints(in: &context, size: canvasSize, breath: breath)
                    }

                    if let badge = angleBadgeLayout(in: size) {
                        angleDegreePill(degrees: badge.degrees, delta: badge.delta, status: badge.status)
                            .position(badge.position)
                    }
                }
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: isCorrect)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Anatomical Scale Estimation

    private func estimatedBodyScale(in size: CGSize) -> CGFloat {
        if let ls = joints[.leftShoulder], let rs = joints[.rightShoulder] {
            let d = hypot(scaled(ls, in: size).x - scaled(rs, in: size).x,
                          scaled(ls, in: size).y - scaled(rs, in: size).y)
            if d > 18 {
                return min(max(d * 1.15, 52), min(size.width, size.height) * 0.42)
            }
        }
        if let lh = joints[.leftHip], let rh = joints[.rightHip] {
            let d = hypot(scaled(lh, in: size).x - scaled(rh, in: size).x,
                          scaled(lh, in: size).y - scaled(rh, in: size).y)
            if d > 14 {
                return min(max(d * 1.45, 52), min(size.width, size.height) * 0.42)
            }
        }
        return min(size.width, size.height) * 0.24
    }

    // MARK: - Sculpted Anatomical Torso (Ribcage, Chest, Core & Obliques)

    private func drawAnatomicalTorso(
        in context: inout GraphicsContext,
        size: CGSize,
        bodyScale: CGFloat,
        breath: Double
    ) {
        guard let lsPt = joints[.leftShoulder],
              let rsPt = joints[.rightShoulder],
              let lhPt = joints[.leftHip],
              let rhPt = joints[.rightHip] else { return }

        let ls = scaled(lsPt, in: size)
        let rs = scaled(rsPt, in: size)
        let lh = scaled(lhPt, in: size)
        let rh = scaled(rhPt, in: size)

        let shoulderMid = CGPoint(x: (ls.x + rs.x) * 0.5, y: (ls.y + rs.y) * 0.5)
        let hipMid = CGPoint(x: (lh.x + rh.x) * 0.5, y: (lh.y + rh.y) * 0.5)
        let torsoColor = torsoStatusColor()

        // Anatomical waist pinch + ribcage taper
        let breathExpand = CGFloat(1.0 + (breath - 0.5) * 0.04)
        let waistCenter = CGPoint(
            x: shoulderMid.x * 0.42 + hipMid.x * 0.58,
            y: shoulderMid.y * 0.42 + hipMid.y * 0.58
        )
        let leftWaist = CGPoint(
            x: waistCenter.x + (ls.x * 0.46 + lh.x * 0.54 - waistCenter.x) * 0.78 * breathExpand,
            y: waistCenter.y + (ls.y * 0.46 + lh.y * 0.54 - waistCenter.y) * 0.78
        )
        let rightWaist = CGPoint(
            x: waistCenter.x + (rs.x * 0.46 + rh.x * 0.54 - waistCenter.x) * 0.78 * breathExpand,
            y: waistCenter.y + (rs.y * 0.46 + rh.y * 0.54 - waistCenter.y) * 0.78
        )

        var torso = Path()
        torso.move(to: ls)
        torso.addQuadCurve(to: rs, control: CGPoint(x: shoulderMid.x, y: shoulderMid.y - bodyScale * 0.05))
        torso.addQuadCurve(to: rh, control: rightWaist)
        torso.addQuadCurve(to: lh, control: CGPoint(x: hipMid.x, y: hipMid.y + bodyScale * 0.07))
        torso.addQuadCurve(to: ls, control: leftWaist)
        torso.closeSubpath()

        let fillOpacity = (isCorrect ? 0.30 : 0.22) + breath * 0.06
        context.drawLayer { layer in
            layer.addFilter(.shadow(color: torsoColor.opacity(isCorrect ? 0.50 : 0.28), radius: isCorrect ? 10 : 5))
            layer.fill(
                torso,
                with: .linearGradient(
                    Gradient(colors: [
                        torsoColor.opacity(fillOpacity + 0.08),
                        torsoColor.opacity(fillOpacity * 0.65)
                    ]),
                    startPoint: shoulderMid,
                    endPoint: hipMid
                )
            )
            layer.stroke(torso, with: .color(torsoColor.opacity(0.85)), style: StrokeStyle(lineWidth: 2.2, lineJoin: .round))
        }

        // Subtle anatomical sternum / linea alba & core contour lines
        var coreLine = Path()
        coreLine.move(to: CGPoint(x: shoulderMid.x * 0.85 + hipMid.x * 0.15, y: shoulderMid.y * 0.85 + hipMid.y * 0.15))
        coreLine.addLine(to: CGPoint(x: shoulderMid.x * 0.18 + hipMid.x * 0.82, y: shoulderMid.y * 0.18 + hipMid.y * 0.82))
        context.stroke(coreLine, with: .color(Color.white.opacity(0.28)), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))

        // Subtle sculpted ribcage / pectoral arc
        let chestL = CGPoint(x: ls.x * 0.72 + lh.x * 0.28, y: ls.y * 0.72 + lh.y * 0.28)
        let chestR = CGPoint(x: rs.x * 0.72 + rh.x * 0.28, y: rs.y * 0.72 + rh.y * 0.28)
        let chestMid = CGPoint(x: (chestL.x + chestR.x) * 0.5, y: (chestL.y + chestR.y) * 0.5 + bodyScale * 0.03)
        var pecArc = Path()
        pecArc.move(to: chestL)
        pecArc.addQuadCurve(to: chestR, control: chestMid)
        context.stroke(pecArc, with: .color(Color.white.opacity(0.26)), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
    }

    // MARK: - Sculpted Anatomical Head & Neck

    private func drawAnatomicalHeadAndNeck(
        in context: inout GraphicsContext,
        size: CGSize,
        bodyScale: CGFloat
    ) {
        guard let neckPt = joints[.neck] else { return }
        let neck = scaled(neckPt, in: size)
        let headColor = jointColor(for: .neck)

        // Determine head center from nose or extend upward from shoulder midpoint -> neck
        let headCenter: CGPoint = {
            if let nosePt = joints[.nose] {
                let nose = scaled(nosePt, in: size)
                return CGPoint(x: nose.x, y: nose.y - bodyScale * 0.04)
            }
            return CGPoint(x: neck.x, y: neck.y - bodyScale * 0.24)
        }()

        // Sculpted neck capsule
        let neckPath = sculptedMusclePath(
            from: neck,
            to: headCenter,
            proximalW: bodyScale * 0.11,
            bellyW: bodyScale * 0.095,
            distalW: bodyScale * 0.085,
            bellyT: 0.45
        )
        context.fill(neckPath, with: .color(headColor.opacity(0.22)))
        context.stroke(neckPath, with: .color(headColor.opacity(0.75)), style: StrokeStyle(lineWidth: 1.8))

        // Organic anatomical head oval
        let headW = bodyScale * 0.26
        let headH = bodyScale * 0.32
        let angle = atan2(headCenter.y - neck.y, headCenter.x - neck.x) + .pi / 2
        let headRect = CGRect(x: -headW * 0.5, y: -headH * 0.5, width: headW, height: headH)
        let headTransform = CGAffineTransform(translationX: headCenter.x, y: headCenter.y)
            .rotated(by: angle)
        let headOval = Path(ellipseIn: headRect).applying(headTransform)

        context.fill(headOval, with: .color(headColor.opacity(0.22)))
        context.stroke(headOval, with: .color(headColor.opacity(0.85)), style: StrokeStyle(lineWidth: 2.0))
    }

    // MARK: - Sculpted Muscle Limbs (Biceps, Forearms, Quads, Calves + Deltoid Caps)

    private func drawAnatomicalLimbs(
        in context: inout GraphicsContext,
        size: CGSize,
        bodyScale: CGFloat,
        breath: Double
    ) {
        let shadowColor = isCorrect ? Self.jade.opacity(0.45) : Color.black.opacity(0.32)

        context.drawLayer { layer in
            layer.addFilter(.shadow(color: shadowColor, radius: isCorrect ? 8 : 4))

            for spec in Self.muscleLimbs {
                guard let p1 = joints[spec.start], let p2 = joints[spec.end] else { continue }
                let start = scaled(p1, in: size)
                let end = scaled(p2, in: size)
                let length = hypot(end.x - start.x, end.y - start.y)
                guard length > 6 else { continue }

                let color = segmentColor(from: spec.start, to: spec.end)
                let isEvaluated = (jointStates[spec.start] != nil || jointStates[spec.end] != nil)
                let pulseBoost = isEvaluated ? (0.06 * breath) : 0.0

                let limbPath = sculptedMusclePath(
                    from: start,
                    to: end,
                    proximalW: max(5, bodyScale * spec.proximalWidthRatio),
                    bellyW: max(6, bodyScale * spec.bellyWidthRatio * CGFloat(1.0 + pulseBoost)),
                    distalW: max(3.5, bodyScale * spec.distalWidthRatio),
                    bellyT: spec.bellyPosition
                )

                layer.fill(
                    limbPath,
                    with: .linearGradient(
                        Gradient(colors: [
                            color.opacity((isEvaluated ? 0.44 : 0.24) + pulseBoost),
                            color.opacity(isEvaluated ? 0.22 : 0.14)
                        ]),
                        startPoint: start,
                        endPoint: end
                    )
                )

                layer.stroke(
                    limbPath,
                    with: .color(color.opacity(isEvaluated ? 0.92 : 0.72)),
                    style: StrokeStyle(lineWidth: isEvaluated ? 2.1 : 1.6, lineJoin: .round)
                )

                // Subtle anatomical muscle-fiber ridge highlight along the belly
                let ridgeStart = CGPoint(x: start.x * 0.80 + end.x * 0.20, y: start.y * 0.80 + end.y * 0.20)
                let ridgeEnd = CGPoint(x: start.x * 0.22 + end.x * 0.78, y: start.y * 0.22 + end.y * 0.78)
                var ridge = Path()
                ridge.move(to: ridgeStart)
                ridge.addLine(to: ridgeEnd)
                layer.stroke(ridge, with: .color(Color.white.opacity(isEvaluated ? 0.34 : 0.18)), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
            }

            // Rounded anatomical deltoid caps on shoulders
            for shoulder in [VNHumanBodyPoseObservation.JointName.leftShoulder, .rightShoulder] {
                guard let pt = joints[shoulder] else { continue }
                let center = scaled(pt, in: size)
                let r = max(6, bodyScale * 0.095)
                let color = jointColor(for: shoulder)
                let cap = Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
                layer.fill(cap, with: .color(color.opacity(0.32)))
                layer.stroke(cap, with: .color(color.opacity(0.85)), style: StrokeStyle(lineWidth: 1.8))
            }
        }
    }

    /// Generates an organic anatomical muscle-belly Bezier silhouette between two joints.
    private func sculptedMusclePath(
        from a: CGPoint,
        to b: CGPoint,
        proximalW: CGFloat,
        bellyW: CGFloat,
        distalW: CGFloat,
        bellyT: CGFloat
    ) -> Path {
        let dx = b.x - a.x
        let dy = b.y - a.y
        let len = max(1, hypot(dx, dy))
        let ux = dx / len
        let uy = dy / len
        // Perpendicular unit vector
        let nx = -uy
        let ny = ux

        let pR = proximalW * 0.5
        let bR = bellyW * 0.5
        let dR = distalW * 0.5

        let aLeft = CGPoint(x: a.x + nx * pR, y: a.y + ny * pR)
        let aRight = CGPoint(x: a.x - nx * pR, y: a.y - ny * pR)
        let bLeft = CGPoint(x: b.x + nx * dR, y: b.y + ny * dR)
        let bRight = CGPoint(x: b.x - nx * dR, y: b.y - ny * dR)

        let bellyCenter = CGPoint(x: a.x + dx * bellyT, y: a.y + dy * bellyT)
        let ctrlLeft = CGPoint(x: bellyCenter.x + nx * bR * 1.32, y: bellyCenter.y + ny * bR * 1.32)
        let ctrlRight = CGPoint(x: bellyCenter.x - nx * bR * 1.32, y: bellyCenter.y - ny * bR * 1.32)

        let capStart = CGPoint(x: a.x - ux * pR * 0.72, y: a.y - uy * pR * 0.72)
        let capEnd = CGPoint(x: b.x + ux * dR * 0.72, y: b.y + uy * dR * 0.72)

        var path = Path()
        path.move(to: aLeft)
        path.addQuadCurve(to: bLeft, control: ctrlLeft)
        path.addQuadCurve(to: bRight, control: capEnd)
        path.addQuadCurve(to: aRight, control: ctrlRight)
        path.addQuadCurve(to: aLeft, control: capStart)
        path.closeSubpath()
        return path
    }

    // MARK: - Precision Alignment Joint Nodes (Only Active / Evaluated Joints)

    private func drawEvaluatedJoints(in context: inout GraphicsContext, size: CGSize, breath: Double) {
        for (name, status) in jointStates {
            guard let point = joints[name] else { continue }
            let center = scaled(point, in: size)
            let statusColor = color(for: status)
            let haloRadius: CGFloat = (isCorrect ? 12 : 10) + CGFloat(breath * 2.5)

            let haloRect = CGRect(x: center.x - haloRadius, y: center.y - haloRadius, width: haloRadius * 2, height: haloRadius * 2)
            context.fill(Path(ellipseIn: haloRect), with: .color(statusColor.opacity(0.24)))

            let ringRadius: CGFloat = 5.5
            let ringRect = CGRect(x: center.x - ringRadius, y: center.y - ringRadius, width: ringRadius * 2, height: ringRadius * 2)
            context.fill(Path(ellipseIn: ringRect), with: .color(statusColor))

            let coreRadius: CGFloat = 2.6
            let coreRect = CGRect(x: center.x - coreRadius, y: center.y - coreRadius, width: coreRadius * 2, height: coreRadius * 2)
            context.fill(Path(ellipseIn: coreRect), with: .color(.white))
        }
    }

    // MARK: - Curved Angle Arc Diagnostic

    private func drawAngleArc(_ angle: AngleArcDiagnostic, in context: inout GraphicsContext, size: CGSize) {
        guard let geometry = resolvedAngleGeometry(angle, in: size) else { return }
        let color = color(for: angle.status)

        var wedge = Path()
        wedge.move(to: geometry.vertex)
        wedge.addArc(
            center: geometry.vertex,
            radius: 32,
            startAngle: .radians(geometry.startAngle),
            endAngle: .radians(geometry.endAngle),
            clockwise: geometry.clockwise
        )
        wedge.closeSubpath()
        context.fill(wedge, with: .color(color.opacity(0.22)))

        var arc = Path()
        arc.addArc(
            center: geometry.vertex,
            radius: 32,
            startAngle: .radians(geometry.startAngle),
            endAngle: .radians(geometry.endAngle),
            clockwise: geometry.clockwise
        )
        context.stroke(arc, with: .color(color), style: StrokeStyle(lineWidth: 3.2, lineCap: .round))
    }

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
        let delta: Int?
        let status: JointAccuracy
        let position: CGPoint
    }

    private func angleBadgeLayout(in size: CGSize) -> AngleBadgeLayout? {
        guard let angle = primaryAngle,
              let geometry = resolvedAngleGeometry(angle, in: size),
              size.width > 40, size.height > 40 else {
            return nil
        }
        let distance: CGFloat = 58
        let rawX = geometry.vertex.x + CGFloat(cos(geometry.midAngle)) * distance
        let rawY = geometry.vertex.y + CGFloat(sin(geometry.midAngle)) * distance
        let clampedX = min(max(rawX, 48), size.width - 48)
        let clampedY = min(max(rawY, 26), size.height - 26)
        let roundedDeg = Int(angle.degrees.rounded())
        let delta: Int? = {
            guard angle.status != .good else { return nil }
            if angle.degrees < angle.targetMin {
                return max(1, Int((angle.targetMin - angle.degrees).rounded()))
            } else if angle.degrees > angle.targetMax {
                return -max(1, Int((angle.degrees - angle.targetMax).rounded()))
            }
            return nil
        }()
        return AngleBadgeLayout(
            degrees: roundedDeg,
            delta: delta,
            status: angle.status,
            position: CGPoint(x: clampedX, y: clampedY)
        )
    }

    private func angleDegreePill(degrees: Int, delta: Int?, status: JointAccuracy) -> some View {
        let tint = color(for: status)
        let label: String = {
            guard let delta else { return "\(degrees)°" }
            let sign = delta > 0 ? "+" : ""
            return "\(degrees)° (\(sign)\(delta)°)"
        }()
        return Text(label)
            .font(.system(.caption, design: .rounded).weight(.semibold).monospacedDigit())
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color.black.opacity(0.76), in: Capsule())
            .overlay(Capsule().strokeBorder(tint, lineWidth: 1.25))
    }

    // MARK: - Projection & Status Colors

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

    private func torsoStatusColor() -> Color {
        let torsoJoints: [VNHumanBodyPoseObservation.JointName] = [.leftShoulder, .rightShoulder, .leftHip, .rightHip]
        let statuses = torsoJoints.compactMap { jointStates[$0] }
        if let worst = statuses.max(by: { $0.severity < $1.severity }) {
            return color(for: worst)
        }
        return isCorrect ? Self.jade : Self.neutralBody
    }

    private func jointColor(for joint: VNHumanBodyPoseObservation.JointName) -> Color {
        guard let status = jointStates[joint] else { return isCorrect ? Self.jade : Self.neutralBody }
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
            return isCorrect ? Self.jade : Self.neutralBody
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
