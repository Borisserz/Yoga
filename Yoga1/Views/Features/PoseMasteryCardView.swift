internal import SwiftUI

// Clean native Pose Mastery grid showcasing authentic pose artwork without ringed borders or glow shadows.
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

        VStack(alignment: .leading, spacing: 14) {
            headerRow(practicedCount: practicedCount, totalPoses: totalPoses, palette: palette)
            SanctuaryProgressBar(
                progress: ratio,
                tint: palette.primaryAccent,
                trackColor: palette.subtleFill,
                height: 5
            )
            poseGrid(practiced: practiced, palette: palette)
        }
        .padding(16)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }

    private func headerRow(
        practicedCount: Int,
        totalPoses: Int,
        palette: SanctuaryPalette
    ) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Pose Mastery")
                    .font(SanctuaryFont.sectionTitle)
                    .foregroundStyle(palette.textPrimary)
                Text("Practice poses to unlock them all")
                    .font(.footnote)
                    .foregroundStyle(palette.textSecondary)
            }
            Spacer()

            Text("\(practicedCount) / \(totalPoses)")
                .font(.system(.footnote, design: .rounded).weight(.semibold).monospacedDigit())
                .foregroundStyle(palette.primaryAccent)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(palette.accentSurface, in: Capsule())
        }
    }

    private func poseGrid(practiced: Set<String>, palette: SanctuaryPalette) -> some View {
        LazyVGrid(columns: columns, spacing: 12) {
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
                    AnimatedPoseView(pose: pose, size: 48, animateFrames: false)
                        .opacity(isPracticed ? 1.0 : 0.42)
                        .saturation(isPracticed ? 1.0 : 0.25)

                    if !isPracticed {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(palette.textSecondary)
                            .padding(4)
                            .background(palette.surface, in: Circle())
                            .offset(x: 2, y: 2)
                    }
                }

                Text(pose.name)
                    .font(.caption)
                    .foregroundStyle(isPracticed ? palette.textPrimary : palette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .multilineTextAlignment(.center)
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
        .accessibilityValue(isPracticed ? L("Practiced") : L("Locked"))
    }
}
