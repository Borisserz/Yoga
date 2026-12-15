import Foundation
internal import SwiftUI

/// Interactive 360° spinning 3D trophy medallion inspired by Apple Fitness+ awards.
struct TrophyMedallion3DView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion || !isUnlocked || !interactiveSpin)) { timeline in
            let elapsed = (interactiveSpin && isUnlocked && !reduceMotion)
                ? Float(timeline.date.timeIntervalSince(shimmerStart))
                : 0
            let shouldAutoSway = interactiveSpin && isUnlocked && !reduceMotion && !isDragging && !showingBack
            let idleYaw = shouldAutoSway ? sin(Double(elapsed) * 0.75) * 9.0 : 0.0
            let idlePitch = shouldAutoSway ? cos(Double(elapsed) * 0.55) * 4.0 : 0.0

            medallionBody(palette: palette, elapsed: elapsed, idleYaw: idleYaw, idlePitch: idlePitch)
                .allowsHitTesting(interactiveSpin)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(achievement.title)
        .accessibilityValue(isUnlocked ? String(localized: "Unlocked") : L("score.percent", Int(clampedProgress * 100)))
    }

    private func medallionBody(
        palette: SanctuaryPalette,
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
            frontFace: { frontFace(palette: palette, elapsed: elapsed) },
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

    private func frontFace(palette: SanctuaryPalette, elapsed: Float) -> some View {
        let assetName = achievement.id.replacingOccurrences(of: ".", with: "_")
        return ZStack {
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
            if UIImage(named: assetName) != nil {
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
                Text(isUnlocked ? String(localized: "Unlocked") : L("score.percent", Int(clampedProgress * 100)))
                    .font(.system(size: max(12, size * 0.11), weight: .bold, design: .rounded))
                    .foregroundStyle(palette.textPrimary)
                Text(String(localized: "Yoga Coach & relax"))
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
        return ZStack {
            rimLayers(xFactor: xFactor)
            activeFace
        }
        .frame(width: size, height: size)
        .rotation3DEffect(.degrees(yaw), axis: (x: 0, y: 1, z: 0), perspective: 0.45)
        .rotation3DEffect(.degrees(pitch), axis: (x: 1, y: 0, z: 0), perspective: 0.45)
    }

    private func rimLayers(xFactor: Double) -> some View {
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
