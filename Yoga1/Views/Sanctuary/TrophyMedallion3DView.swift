import Foundation
internal import SwiftUI

/// Interactive 360° spinning 3D trophy medallion inspired by Apple Fitness+ awards.
struct TrophyMedallion3DView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    let achievement: AchievementDefinition
    let isUnlocked: Bool
    let progress: Double
    let size: CGFloat
    let interactiveSpin: Bool

    @State private var yawDegrees: Double = 0
    @State private var pitchDegrees: Double = 0
    @State private var dragBaseYaw: Double = 0
    @State private var isDragging = false
    @State private var shimmerStart = Date()

    init(
        achievement: AchievementDefinition,
        isUnlocked: Bool,
        progress: Double,
        size: CGFloat = 180,
        interactiveSpin: Bool = true
    ) {
        self.achievement = achievement
        self.isUnlocked = isUnlocked
        self.progress = progress
        self.size = size
        self.interactiveSpin = interactiveSpin
    }

    private var normalizedYaw: Double {
        let mod = yawDegrees.truncatingRemainder(dividingBy: 360)
        return mod < 0 ? mod + 360 : mod
    }

    private var showingBack: Bool {
        normalizedYaw > 90 && normalizedYaw < 270
    }

    private var clampedProgress: Double {
        progress.isFinite ? min(max(progress, 0), 1) : 0
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let assetName = achievement.id.replacingOccurrences(of: ".", with: "_")
        let hasAsset = BundledAssetRegistry.hasImage(named: assetName)

        Group {
            if interactiveSpin {
                let isAnimating = isUnlocked && !reduceMotion && scenePhase == .active
                TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isAnimating)) { timeline in
                    let elapsed = isAnimating
                        ? Float(timeline.date.timeIntervalSince(shimmerStart))
                        : 0
                    let ramp = min(1.0, Double(elapsed) / 0.6)
                    let shouldAutoSway = isAnimating && !isDragging && !showingBack
                    let idleYaw = shouldAutoSway ? sin(Double(elapsed) * 0.75) * 9.0 * ramp : 0.0
                    let idlePitch = shouldAutoSway ? sin(Double(elapsed) * 0.55) * 4.0 * ramp : 0.0

                    medallionBody(palette: palette, assetName: assetName, hasAsset: hasAsset, elapsed: elapsed, idleYaw: idleYaw, idlePitch: idlePitch)
                }
            } else {
                staticBadge(palette: palette, assetName: assetName, hasAsset: hasAsset)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(achievement.title)
        .accessibilityValue(isUnlocked ? L("Unlocked") : L("score.percent", Int(clampedProgress * 100)))
    }

    @ViewBuilder
    private func staticBadge(palette: SanctuaryPalette, assetName: String, hasAsset: Bool) -> some View {
        if hasAsset {
            SanctuaryArtworkPortal(
                assetName: assetName,
                size: size,
                shape: .circle,
                borderWidth: max(1.5, size * 0.025),
                shadowRadius: isUnlocked ? 8 : 3
            )
            .saturation(isUnlocked ? 1 : 0)
            .opacity(isUnlocked ? 1 : 0.42)
        } else {
            ZStack {
                Circle()
                    .fill(palette.elevatedSurface)
                Circle()
                    .fill(
                        LinearGradient(
                            colors: isUnlocked
                                ? achievement.gradient.map { $0.opacity(palette.isDark ? 0.30 : 0.24) }
                                : [palette.surface, palette.secondaryBackground],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                fallbackEmblem(palette: palette)
                Circle()
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(palette.isDark ? 0.45 : 0.78),
                                (achievement.gradient.first ?? palette.primaryAccent).opacity(0.55)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: max(1.5, size * 0.025)
                    )
            }
            .frame(width: size, height: size)
            .shadow(
                color: (achievement.gradient.first ?? palette.primaryAccent).opacity(isUnlocked ? 0.22 : 0.08),
                radius: isUnlocked ? 8 : 3,
                y: 4
            )
        }
    }

    private func medallionBody(
        palette: SanctuaryPalette,
        assetName: String,
        hasAsset: Bool,
        elapsed: Float,
        idleYaw: Double,
        idlePitch: Double
    ) -> some View {
        let base = MedallionSpinSurface(
            yaw: yawDegrees + idleYaw,
            pitch: pitchDegrees + idlePitch,
            size: size,
            isUnlocked: isUnlocked,
            gradient: achievement.gradient,
            palette: palette,
            frontFace: { frontFace(palette: palette, assetName: assetName, hasAsset: hasAsset, elapsed: elapsed) },
            backFace: { backFace(palette: palette) }
        )
        .shadow(
            color: (achievement.gradient.first ?? palette.primaryAccent).opacity(isUnlocked ? 0.35 : 0.12),
            radius: 18,
            y: 10
        )

        return interactiveWrapper(base, idleYaw: idleYaw)
    }

    @ViewBuilder
    private func interactiveWrapper(_ content: some View, idleYaw: Double) -> some View {
        if interactiveSpin {
            content
                .gesture(spinGesture(idleYaw: idleYaw))
                .onTapGesture {
                    shimmerStart = Date()
                    withAnimation(reduceMotion ? nil : .spring(response: 0.6, dampingFraction: 0.72)) {
                        yawDegrees += 180
                    }
                    HapticsManager.shared.playLightImpact()
                }
        } else {
            content
        }
    }

    private func spinGesture(idleYaw: Double) -> some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                if !isDragging {
                    isDragging = true
                    dragBaseYaw = yawDegrees + idleYaw
                }
                yawDegrees = dragBaseYaw + Double(value.translation.width) * 0.65
                pitchDegrees = min(max(-Double(value.translation.height) * 0.12, -18), 18)
            }
            .onEnded { value in
                shimmerStart = Date()
                isDragging = false
                let velocitySpin = Double(value.predictedEndTranslation.width - value.translation.width) * 0.35
                let target = yawDegrees + velocitySpin
                withAnimation(reduceMotion ? nil : .spring(response: 0.6, dampingFraction: 0.72)) {
                    yawDegrees = (target / 180.0).rounded() * 180.0
                    pitchDegrees = 0
                }
                HapticsManager.shared.playLightImpact()
            }
    }

    private func frontFace(palette: SanctuaryPalette, assetName: String, hasAsset: Bool, elapsed: Float) -> some View {
        ZStack {
            Circle()
                .fill(palette.elevatedSurface)
            Circle()
                .fill(
                    LinearGradient(
                        colors: isUnlocked
                            ? achievement.gradient.map { $0.opacity(palette.isDark ? 0.30 : 0.24) }
                            : [palette.surface, palette.secondaryBackground],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            if hasAsset {
                Image(decorative: assetName)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .saturation(isUnlocked ? 1 : 0)
                    .opacity(isUnlocked ? 1 : 0.38)
            } else {
                fallbackEmblem(palette: palette)
            }
            Circle()
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(palette.isDark ? 0.55 : 0.85),
                            (achievement.gradient.first ?? palette.primaryAccent).opacity(0.55)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 2.5
                )
        }
        .clipShape(Circle())
        .visualEffect { content, proxy in
            content.colorEffect(
                ShaderLibrary.specularFoil(
                    .float2(proxy.size),
                    .float(elapsed),
                    .float(isUnlocked ? 1.0 : 0.0)
                )
            )
        }
    }

    private func fallbackEmblem(palette: SanctuaryPalette) -> some View {
        ZStack {
            Circle()
                .strokeBorder(
                    (achievement.gradient.first ?? palette.primaryAccent).opacity(isUnlocked ? 0.32 : 0.14),
                    lineWidth: max(1.2, size * 0.015)
                )
                .padding(size * 0.12)
            Image(systemName: achievement.icon)
                .font(.system(size: size * 0.36, weight: .bold))
                .foregroundStyle(
                    isUnlocked
                        ? LinearGradient(
                            colors: achievement.gradient,
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        : LinearGradient(
                            colors: [palette.textSecondary.opacity(0.55)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                )
                .sanctuarySymbolBounce(value: isUnlocked)
        }
    }

    private func backFace(palette: SanctuaryPalette) -> some View {
        ZStack {
            Circle().fill(palette.elevatedSurface)
            Circle().strokeBorder(palette.primaryAccent.opacity(0.45), lineWidth: 2.5)
            VStack(spacing: 6) {
                Text(achievement.category.title.uppercased())
                    .font(.system(size: max(9, size * 0.065), weight: .black, design: .rounded))
                    .tracking(1.2)
                    .foregroundStyle(palette.primaryAccent)
                Text(isUnlocked ? L("Unlocked") : L("score.percent", Int(clampedProgress * 100)))
                    .font(.system(size: max(12, size * 0.11), weight: .bold, design: .rounded))
                    .foregroundStyle(palette.textPrimary)
                Text(L("Yoga Coach & relax"))
                    .font(.system(size: max(8, size * 0.055), weight: .medium, design: .serif))
                    .foregroundStyle(palette.textSecondary)
            }
            .padding(12)
        }
    }
}

private struct MedallionSpinSurface<Front: View, Back: View>: View, Animatable {
    var yaw: Double
    var pitch: Double
    let size: CGFloat
    let isUnlocked: Bool
    let gradient: [Color]
    let palette: SanctuaryPalette
    @ViewBuilder let frontFace: () -> Front
    @ViewBuilder let backFace: () -> Back

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(yaw, pitch) }
        set {
            yaw = newValue.first
            pitch = newValue.second
        }
    }

    private var normalizedYaw: Double {
        let mod = yaw.truncatingRemainder(dividingBy: 360)
        return mod < 0 ? mod + 360 : mod
    }

    private var isShowingBack: Bool {
        normalizedYaw > 90 && normalizedYaw < 270
    }

    private var rimGradient: LinearGradient {
        LinearGradient(
            colors: isUnlocked ? gradient : [palette.border, palette.surface],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var body: some View {
        let xFactor: Double = sin(yaw * .pi / 180.0)
        let spineWidth = max(6.0, size * 0.055) * abs(xFactor)

        return ZStack {
            Capsule()
                .fill(rimGradient)
                .frame(width: max(2.0, spineWidth), height: size * 0.99)
                .opacity(abs(xFactor) > 0.15 ? 0.95 : 0.0)

            ZStack {
                rimLayers(xFactor: xFactor)
                activeFace
            }
            .rotation3DEffect(.degrees(yaw), axis: (x: 0, y: 1, z: 0), perspective: 0.45)
        }
        .frame(width: size, height: size)
        .rotation3DEffect(.degrees(pitch), axis: (x: 1, y: 0, z: 0), perspective: 0.45)
    }

    private func rimLayers(xFactor: Double) -> some View {
        let edgeWidth = max(4.0, size * 0.065) * abs(xFactor)

        return ZStack {
            Capsule()
                .fill(rimGradient)
                .frame(width: edgeWidth, height: size * 0.98)
                .opacity(edgeWidth > 0.5 ? 0.92 : 0.0)

            ForEach(0..<4, id: \.self) { layer in
                let xOffset: CGFloat = CGFloat(Double(layer) * 2.2 * xFactor)
                let yOffset: CGFloat = CGFloat(layer) * 0.8
                Circle()
                    .fill(rimGradient)
                    .frame(width: size, height: size)
                    .offset(x: xOffset, y: yOffset)
                    .opacity(layer == 0 ? 1 : 0.35)
            }
        }
    }

    @ViewBuilder
    private var activeFace: some View {
        if isShowingBack {
            backFace()
                .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
        } else {
            frontFace()
        }
    }
}
