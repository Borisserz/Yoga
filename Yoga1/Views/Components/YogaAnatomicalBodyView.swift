internal import SwiftUI

/// Interactive, living anatomical human body map built from MIT open-source muscle SVG vectors.
/// Renders cleanly via a single GPU-accelerated `Canvas` with organic breathing animation,
/// pulsing active-muscle glow, direct muscle tap inspection, and 3D swipe/toggle between
/// Front and Back views (Female & Male silhouettes).
struct YogaAnatomicalBodyView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    /// Normalized 0...1 activation intensity per anatomical muscle slug.
    let muscleIntensities: [String: Double]
    let highlightedZone: BodyFocusZone?
    let palette: SanctuaryPalette
    var height: CGFloat = 296
    var initialShowBack: Bool = false
    var showGenderToggle: Bool = true
    var isVisible: Bool = true
    var onSelectMuscle: ((String, BodyFocusZone?) -> Void)? = nil

    @State private var isFrontView: Bool
    @State private var gender: YogaAnatomyGender = .female
    @State private var selectedSlug: String?
    @State private var dragYaw: Double = 0

    private static let canvasWidth: CGFloat = 740
    private static let canvasHeight: CGFloat = 1460
    private static let backXOffset: CGFloat = 740

    init(
        muscleIntensities: [String: Double],
        highlightedZone: BodyFocusZone? = nil,
        palette: SanctuaryPalette,
        height: CGFloat = 296,
        initialShowBack: Bool = false,
        showGenderToggle: Bool = true,
        isVisible: Bool = true,
        onSelectMuscle: ((String, BodyFocusZone?) -> Void)? = nil
    ) {
        self.muscleIntensities = muscleIntensities
        self.highlightedZone = highlightedZone
        self.palette = palette
        self.height = height
        self.initialShowBack = initialShowBack
        self.showGenderToggle = showGenderToggle
        self.isVisible = isVisible
        self.onSelectMuscle = onSelectMuscle
        _isFrontView = State(initialValue: !initialShowBack)
    }

    var body: some View {
        let shouldAnimate = isVisible && !reduceMotion && scenePhase == .active

        VStack(spacing: 12) {
            controlsBar

            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !shouldAnimate)) { timeline in
                let t = shouldAnimate ? timeline.date.timeIntervalSinceReferenceDate : 0
                let breath = shouldAnimate ? (0.5 + 0.5 * sin(t * 1.48)) : 0.5
                let pulse = shouldAnimate ? (0.5 + 0.5 * sin(t * 2.15)) : 0.5

                anatomyStage(breath: breath, pulse: pulse)
            }
            .frame(height: height)
        }
    }

    private var controlsBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 2) {
                viewTogglePill(title: L("Front"), active: isFrontView) {
                    flip(toFront: true)
                }
                viewTogglePill(title: L("Back"), active: !isFrontView) {
                    flip(toFront: false)
                }
            }
            .padding(3)
            .background(palette.subtleFill, in: Capsule())

            Spacer()

            if let slug = selectedSlug {
                Text(YogaAnatomyData.localizedMuscleName(for: slug))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.primaryAccent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(palette.accentSurface, in: Capsule())
                    .transition(.opacity.combined(with: .scale(scale: 0.92)))
            } else if showGenderToggle {
                Button {
                    HapticsManager.shared.playSelection()
                    withAnimation(SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion)) {
                        gender = (gender == .female) ? .male : .female
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: gender == .female ? "figure.stand.dress" : "figure.stand")
                            .font(.system(size: 11, weight: .semibold))
                        Text(gender == .female ? L("Female") : L("Male"))
                            .font(.caption.weight(.medium))
                    }
                    .foregroundStyle(palette.textSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(palette.subtleFill, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func viewTogglePill(title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(active ? palette.onPrimaryAccent : palette.textSecondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(active ? palette.primaryAccent : Color.clear, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func anatomyStage(breath: Double, pulse: Double) -> some View {
        let muscles = YogaAnatomyData.muscles(isFront: isFrontView, gender: gender)
        let bounds = computeBounds(muscles: muscles, isFront: isFrontView, gender: gender)
        let focusedSlugs: Set<String> = highlightedZone.map { YogaAnatomyData.muscleSlugs(for: $0) } ?? []

        return GeometryReader { geo in
            let safeW = max(1, geo.size.width - 20)
            let safeH = max(1, geo.size.height - 16)
            let contentW = max(1, bounds.width)
            let contentH = max(1, bounds.height)
            let baseScale = min(safeW / contentW, safeH / contentH)
            let breathScaleX = 1.0 + (breath - 0.5) * 0.014
            let breathScaleY = 1.0 + (breath - 0.5) * 0.008
            let breathFloatY = CGFloat((breath - 0.5) * -2.5)

            ZStack {
                RoundedRectangle(cornerRadius: SanctuaryRadius.inset, style: .continuous)
                    .fill(palette.elevatedSurface.opacity(palette.isDark ? 0.55 : 0.72))

                // Soft radial studio aura breathing gently behind active muscles
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                palette.primaryAccent.opacity((palette.isDark ? 0.16 : 0.10) + pulse * 0.06),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: 10,
                            endRadius: min(geo.size.width, geo.size.height) * 0.48
                        )
                    )
                    .scaleEffect(0.95 + breath * 0.10)
                    .allowsHitTesting(false)

                Canvas { ctx, size in
                    drawMuscles(
                        in: &ctx,
                        size: size,
                        muscles: muscles,
                        bounds: bounds,
                        scaleX: baseScale * breathScaleX,
                        scaleY: baseScale * breathScaleY,
                        floatY: breathFloatY,
                        focusedSlugs: focusedSlugs,
                        pulse: pulse
                    )
                }
                .rotation3DEffect(
                    .degrees(dragYaw),
                    axis: (x: 0, y: 1, z: 0),
                    perspective: 0.42
                )
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .onTapGesture { location in
                handleTap(
                    at: location,
                    in: geo.size,
                    muscles: muscles,
                    bounds: bounds,
                    scale: baseScale
                )
            }
            .gesture(
                DragGesture(minimumDistance: 16)
                    .onChanged { value in
                        dragYaw = max(-55, min(55, Double(value.translation.width) * 0.45))
                    }
                    .onEnded { value in
                        let shouldFlip = abs(value.translation.width) > 48
                        if shouldFlip {
                            HapticsManager.shared.playLightImpact()
                            withAnimation(SanctuaryMotion.resolved(SanctuaryMotion.smooth, reduceMotion: reduceMotion)) {
                                isFrontView.toggle()
                                selectedSlug = nil
                                dragYaw = 0
                            }
                        } else {
                            withAnimation(SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion)) {
                                dragYaw = 0
                            }
                        }
                    }
            )
        }
    }

    private func drawMuscles(
        in ctx: inout GraphicsContext,
        size: CGSize,
        muscles: [YogaMuscleRegion],
        bounds: CGRect,
        scaleX: CGFloat,
        scaleY: CGFloat,
        floatY: CGFloat,
        focusedSlugs: Set<String>,
        pulse: Double
    ) {
        let baseOffset: CGFloat = isFrontView ? 0 : -Self.backXOffset
        ctx.translateBy(x: size.width / 2, y: size.height / 2 + floatY)
        ctx.scaleBy(x: scaleX, y: scaleY)
        ctx.translateBy(x: -bounds.midX, y: -bounds.midY)

        for muscle in muscles {
            let rawPath = YogaSVGPathParser.combinedPath(from: muscle.paths)
            let headFix: CGFloat = (!isFrontView && gender == .male && muscle.slug == "head") ? 37.0 : 0.0
            let finalPath = rawPath.offsetBy(dx: baseOffset + headFix, dy: 0)

            let isStructural = YogaAnatomyData.nonInteractiveSlugs.contains(muscle.slug)
            let intensity = muscleIntensities[muscle.slug] ?? 0
            let isZoneFocused = focusedSlugs.contains(muscle.slug)
            let isTapped = (selectedSlug == muscle.slug)
            let isActive = intensity > 0.02 || isZoneFocused || isTapped

            let fillColor = resolvedFillColor(
                isStructural: isStructural,
                intensity: intensity,
                isZoneFocused: isZoneFocused,
                isTapped: isTapped,
                pulse: pulse
            )

            let strokeColor: Color = {
                if isTapped {
                    return palette.isDark ? .white : palette.textPrimary
                }
                if isActive {
                    return palette.primaryAccent.opacity(palette.isDark ? 0.92 : 0.78)
                }
                return palette.isDark
                    ? Color.white.opacity(isStructural ? 0.14 : 0.22)
                    : Color.black.opacity(isStructural ? 0.14 : 0.18)
            }()

            if isActive && !isStructural {
                ctx.drawLayer { layerCtx in
                    layerCtx.addFilter(.blur(radius: 10))
                    layerCtx.fill(
                        finalPath,
                        with: .color(palette.primaryAccent.opacity((palette.isDark ? 0.28 : 0.18) + pulse * 0.12))
                    )
                }
            }

            ctx.fill(finalPath, with: .color(fillColor))
            ctx.stroke(
                finalPath,
                with: .color(strokeColor),
                lineWidth: isTapped ? 4.5 : (isActive ? 2.6 : 1.8)
            )
        }
    }

    private func handleTap(
        at location: CGPoint,
        in size: CGSize,
        muscles: [YogaMuscleRegion],
        bounds: CGRect,
        scale: CGFloat
    ) {
        guard scale > 0.001 else { return }
        let baseOffset: CGFloat = isFrontView ? 0 : -Self.backXOffset
        let bodyX = ((location.x - size.width / 2) / scale) + bounds.midX
        let bodyY = ((location.y - size.height / 2) / scale) + bounds.midY
        let targetPoint = CGPoint(x: bodyX, y: bodyY)

        for muscle in muscles.reversed() {
            guard !YogaAnatomyData.nonInteractiveSlugs.contains(muscle.slug) else { continue }
            let rawPath = YogaSVGPathParser.combinedPath(from: muscle.paths)
            let headFix: CGFloat = (!isFrontView && gender == .male && muscle.slug == "head") ? 37.0 : 0.0
            let finalPath = rawPath.offsetBy(dx: baseOffset + headFix, dy: 0)
            if finalPath.contains(targetPoint) {
                HapticsManager.shared.playSelection()
                withAnimation(SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion)) {
                    selectedSlug = (selectedSlug == muscle.slug) ? nil : muscle.slug
                }
                onSelectMuscle?(muscle.slug, YogaAnatomyData.focusZone(for: muscle.slug))
                return
            }
        }
    }

    private func resolvedFillColor(
        isStructural: Bool,
        intensity: Double,
        isZoneFocused: Bool,
        isTapped: Bool,
        pulse: Double
    ) -> Color {
        if isStructural {
            return palette.isDark ? Color.white.opacity(0.14) : Color(hex: 0xD0D4CF).opacity(0.85)
        }
        if isTapped {
            return palette.primaryAccent.opacity(0.95)
        }
        if intensity > 0.02 || isZoneFocused {
            let base = max(intensity, isZoneFocused ? 0.72 : 0.35)
            let breathingLift = 0.08 * (pulse - 0.5)
            let alpha = min(0.95, max(0.38, (0.42 + base * 0.48) + breathingLift))
            if base >= 0.78 {
                return palette.primaryAccent.opacity(alpha)
            } else if base >= 0.45 {
                return palette.secondaryAccent.opacity(alpha)
            } else {
                return palette.breathTeal.opacity(alpha)
            }
        }
        return palette.isDark ? Color.white.opacity(0.10) : Color(hex: 0xE2E5E1)
    }

    private func flip(toFront: Bool) {
        guard isFrontView != toFront else { return }
        HapticsManager.shared.playSelection()
        withAnimation(SanctuaryMotion.resolved(SanctuaryMotion.smooth, reduceMotion: reduceMotion)) {
            isFrontView = toFront
            selectedSlug = nil
        }
    }

    private func computeBounds(
        muscles: [YogaMuscleRegion],
        isFront: Bool,
        gender: YogaAnatomyGender
    ) -> CGRect {
        let baseOffset: CGFloat = isFront ? 0 : -Self.backXOffset
        var unionRect = CGRect.null

        for muscle in muscles {
            let rawRect = YogaSVGPathParser.combinedPath(from: muscle.paths).boundingRect
            guard !rawRect.isNull && !rawRect.isEmpty else { continue }
            let headFix: CGFloat = (!isFront && gender == .male && muscle.slug == "head") ? 37.0 : 0.0
            let shifted = rawRect.offsetBy(dx: baseOffset + headFix, dy: 0)
            unionRect = unionRect.isNull ? shifted : unionRect.union(shifted)
        }

        if unionRect.isNull || unionRect.isEmpty {
            return CGRect(x: 0, y: 0, width: Self.canvasWidth, height: Self.canvasHeight)
        }
        return unionRect
    }
}

#Preview {
    YogaAnatomicalBodyView(
        muscleIntensities: [
            "hamstring": 0.92,
            "calves": 0.78,
            "deltoids": 0.85,
            "upper-back": 0.88,
            "gluteal": 0.65,
            "abs": 0.55
        ],
        palette: .day,
        initialShowBack: true
    )
    .padding()
}
