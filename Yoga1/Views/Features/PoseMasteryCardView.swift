internal import SwiftUI

// Pose practice tracker card with Dual Sanctuary glass styling and 3D tilt.
// swiftlint:disable:next inclusive_language
struct PoseMasteryCardView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let sessions: [SessionRecord]
    let onSelectPose: (YogaPose) -> Void

    private var practicedPoses: Set<String> {
        AchievementDefinition.practicedStudioPoseKeys(for: sessions)
    }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 4)

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let practiced = practicedPoses
        let practicedCount = practiced.count
        let totalPoses = YogaLibrary.poses.count
        let ratio = min(1.0, max(0.0, totalPoses > 0 ? Double(practicedCount) / Double(totalPoses) : 0.0))

        VStack(alignment: .leading, spacing: 16) {
            headerRow(practicedCount: practicedCount, totalPoses: totalPoses, palette: palette)
            progressTrack(ratio: ratio, palette: palette)
            poseGrid(practiced: practiced, palette: palette)
        }
        .padding(20)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }

    private func headerRow(
        practicedCount: Int,
        totalPoses: Int,
        palette: SanctuaryPalette
    ) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Pose Mastery")
                    .font(SanctuaryFont.serifTitle(20))
                    .foregroundStyle(palette.textPrimary)
                Text("Practice poses to unlock them all")
                    .font(SanctuaryFont.roundedBody(12))
                    .foregroundStyle(palette.textSecondary)
            }
            Spacer()

            Text("\(practicedCount) / \(totalPoses)")
                .font(SanctuaryFont.roundedCaption(13).monospacedDigit())
                .foregroundStyle(palette.primaryAccent)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(palette.primaryAccent.opacity(0.14), in: Capsule())
        }
    }

    private func progressTrack(ratio: Double, palette: SanctuaryPalette) -> some View {
        let clampedRatio = min(1.0, max(0.0, ratio))
        return GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(palette.border)
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [palette.primaryAccent, palette.secondaryAccent],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: clampedRatio > 0 ? max(6, geo.size.width * CGFloat(clampedRatio)) : 0)
            }
        }
        .frame(height: 6)
        .padding(.bottom, 4)
    }

    private func poseGrid(practiced: Set<String>, palette: SanctuaryPalette) -> some View {
        LazyVGrid(columns: columns, spacing: 14) {
            ForEach(YogaLibrary.poses) { pose in
                let isPracticed = practiced.contains(pose.key)
                poseCell(pose: pose, isPracticed: isPracticed, palette: palette)
            }
        }
    }

    private func poseCell(
        pose: YogaPose,
        isPracticed: Bool,
        palette: SanctuaryPalette
    ) -> some View {
        Button {
            HapticsManager.shared.playLightImpact()
            onSelectPose(pose)
        } label: {
            VStack(spacing: 6) {
                ZStack(alignment: .bottomTrailing) {
                    AnimatedPoseView(pose: pose, size: 46, animateFrames: false)
                        .opacity(isPracticed ? 1.0 : 0.45)
                        .saturation(isPracticed ? 1.0 : 0.35)
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    isPracticed ? palette.primaryAccent.opacity(0.45) : palette.border,
                                    lineWidth: 1
                                )
                        )
                        .shadow(
                            color: isPracticed ? (pose.gradient.first?.opacity(0.32) ?? .clear) : .clear,
                            radius: 4,
                            y: 2
                        )

                    if !isPracticed {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(palette.textSecondary)
                            .padding(4)
                            .background(palette.elevatedSurface, in: Circle())
                            .overlay(Circle().strokeBorder(palette.border, lineWidth: 0.8))
                            .offset(x: 2, y: 2)
                    }
                }

                Text(pose.name)
                    .font(SanctuaryFont.roundedCaption(10))
                    .foregroundStyle(isPracticed ? palette.textPrimary : palette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .multilineTextAlignment(.center)
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 4)
            .background(
                isPracticed ? palette.primaryAccent.opacity(0.06) : Color.clear,
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
        }
        .buttonStyle(.plain)
        .accessibilityValue(isPracticed ? L("Practiced") : L("Locked"))
    }
}
