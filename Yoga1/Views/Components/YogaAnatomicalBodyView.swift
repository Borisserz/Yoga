internal import SwiftUI

/// Interactive, living anatomical human body map built from MIT open-source muscle SVG vectors.
/// Features organic yoga breathing animation, pulsing active-muscle glow, direct muscle tap inspection,
/// and 3D horizontal swipe/toggle between Front and Back views (Female & Male silhouettes).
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
        let centering = computeCenteringOffset(muscles: muscles, isFront: isFrontView, gender: gender)
        let focusedSlugs: Set<String> = highlightedZone.map { YogaAnatomyData.muscleSlugs(for: $0) } ?? []

        return GeometryReader { geo in
            let scale = min((geo.size.width - 16) / Self.canvasWidth, (geo.size.height - 10) / Self.canvasHeight)
            let breathScaleX = 1.0 + (breath - 0.5) * 0.014
            let breathScaleY = 1.0 + (breath - 0.5) * 0.008
            let breathFloatY = CGFloat((breath - 0.5) * -3.0)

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

                ZStack {
                    ForEach(muscles) { muscle in
                        muscleLayer(
                            muscle: muscle,
                            centeringOffset: centering,
                            focusedSlugs: focusedSlugs,
                            pulse: pulse
                        )
                    }
                }
                .frame(width: Self.canvasWidth, height: Self.canvasHeight)
                .scaleEffect(x: scale * breathScaleX, y: scale * breathScaleY)
                .offset(y: breathFloatY)
                .rotation3DEffect(
                    .degrees(dragYaw),
                    axis: (x: 0, y: 1, z: 0),
                    perspective: 0.42
                )
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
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

    @ViewBuilder
    private func muscleLayer(
        muscle: YogaMuscleRegion,
        centeringOffset: CGFloat,
        focusedSlugs: Set<String>,
        pulse: Double
    ) -> some View {
        let rawPath = YogaSVGPathParser.combinedPath(from: muscle.paths)
        let baseOffset: CGFloat = isFrontView ? 0 : -Self.backXOffset
        let headFix: CGFloat = (!isFrontView && gender == .male && muscle.slug == "head") ? 37.0 : 0.0
        let finalPath = rawPath.offsetBy(dx: baseOffset + centeringOffset + headFix, dy: 0)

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
                ? Color.white.opacity(isStructural ? 0.14 : 0.18)
                : Color.black.opacity(isStructural ? 0.12 : 0.16)
        }()

        ZStack {
            if isActive && !isStructural {
                finalPath
                    .fill(palette.primaryAccent.opacity((palette.isDark ? 0.24 : 0.14) + pulse * 0.12))
                    .blur(radius: 12)
            }

            finalPath.fill(fillColor)

            finalPath.stroke(strokeColor, lineWidth: isTapped ? 4.5 : (isActive ? 2.6 : 1.6))
        }
        .contentShape(finalPath)
        .onTapGesture {
            guard !isStructural else { return }
            HapticsManager.shared.playSelection()
            withAnimation(SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion)) {
                selectedSlug = (selectedSlug == muscle.slug) ? nil : muscle.slug
            }
            onSelectMuscle?(muscle.slug, YogaAnatomyData.focusZone(for: muscle.slug))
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
            return palette.isDark ? Color.white.opacity(0.10) : Color(hex: 0xD6D8D4).opacity(0.72)
        }
        if isTapped {
            return palette.primaryAccent.opacity(0.92)
        }
        if intensity > 0.02 || isZoneFocused {
            let base = max(intensity, isZoneFocused ? 0.72 : 0.35)
            let breathingLift = 0.08 * (pulse - 0.5)
            let alpha = min(0.95, max(0.32, (0.38 + base * 0.50) + breathingLift))
            if base >= 0.78 {
                return palette.primaryAccent.opacity(alpha)
            } else if base >= 0.45 {
                return palette.secondaryAccent.opacity(alpha)
            } else {
                return palette.breathTeal.opacity(alpha)
            }
        }
        return palette.isDark ? Color.white.opacity(0.08) : Color(hex: 0xE2E5E1)
    }

    private func flip(toFront: Bool) {
        guard isFrontView != toFront else { return }
        HapticsManager.shared.playSelection()
        withAnimation(SanctuaryMotion.resolved(SanctuaryMotion.smooth, reduceMotion: reduceMotion)) {
            isFrontView = toFront
            selectedSlug = nil
        }
    }

    private func computeCenteringOffset(
        muscles: [YogaMuscleRegion],
        isFront: Bool,
        gender: YogaAnatomyGender
    ) -> CGFloat {
        var minX: CGFloat = .greatestFiniteMagnitude
        var maxX: CGFloat = -.greatestFiniteMagnitude
        let baseOffset: CGFloat = isFront ? 0 : -Self.backXOffset

        for muscle in muscles {
            let rect = YogaSVGPathParser.combinedPath(from: muscle.paths).boundingRect
            guard !rect.isNull && !rect.isEmpty else { continue }
            let headFix: CGFloat = (!isFront && gender == .male && muscle.slug == "head") ? 37.0 : 0.0
            minX = min(minX, rect.minX + baseOffset + headFix)
            maxX = max(maxX, rect.maxX + baseOffset + headFix)
        }
        guard minX < maxX else { return 0 }
        return (Self.canvasWidth / 2) - ((minX + maxX) / 2)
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
