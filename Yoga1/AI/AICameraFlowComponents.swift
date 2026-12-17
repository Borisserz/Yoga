internal import SwiftUI

// MARK: - Flow Summary Data & Math

nonisolated struct CameraFlowPoseScore: Identifiable, Equatable, Sendable {
    let id: UUID
    let poseKey: String
    let poseName: String
    let accuracy: Double?
    let completed: Bool

    init(id: UUID = UUID(), poseKey: String, poseName: String, accuracy: Double?, completed: Bool) {
        self.id = id
        self.poseKey = poseKey
        self.poseName = poseName
        self.accuracy = accuracy
        self.completed = completed
    }
}

nonisolated enum CameraFlowSummaryMath {
    static func averageAccuracy(from scores: [CameraFlowPoseScore]) -> Double? {
        let valid = scores.filter(\.completed).compactMap(\.accuracy)
        guard !valid.isEmpty else { return nil }
        let sum = valid.reduce(0, +)
        return min(1.0, max(0.0, sum / Double(valid.count)))
    }

    static func xpEarned(forSinglePoseScore score: Int?, supportsLiveCheck: Bool) -> Int {
        guard supportsLiveCheck, let score else { return 10 }
        return 10 + Int(Double(min(100, max(0, score))) / 100.0 * 20)
    }

    static func xpEarned(minutes: Int, averageAccuracy: Double?) -> Int {
        guard minutes > 0 else { return 0 }
        let accuracyBonus = Int((averageAccuracy ?? 0) * 20)
        return minutes * 10 + accuracyBonus
    }
}

// MARK: - Camera HUD Top Bar

struct CameraCoachTopBar: View {
    let palette: SanctuaryPalette
    let isFlowMode: Bool
    let poseIndex: Int
    let totalPoses: Int
    let supportsLiveFormCheck: Bool
    let liveScore: Int
    var showHandsFreeToggle: Bool = true
    var canSwitchCamera: Bool = false
    @Binding var handsFreeEnabled: Bool
    var onSwitchCamera: (() -> Void)?
    let onClose: () -> Void

    var body: some View {
        let glassTint = palette.surface.opacity(palette.isDark ? 0.55 : 0.80)

        HStack(spacing: 8) {
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                    .frame(width: 44, height: 44)
                    .sanctuaryGlass(cornerRadius: 22, tint: glassTint, interactive: true)
                    .contentShape(Circle())
            }
            .buttonStyle(.tactile)
            .accessibilityLabel(Text("Close"))

            if isFlowMode {
                Text(L("Pose %lld of %lld", poseIndex + 1, max(1, totalPoses)))
                    .font(SanctuaryFont.roundedCaption(12).monospacedDigit())
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .sanctuaryGlass(cornerRadius: 16, tint: glassTint)
            }

            Spacer(minLength: 4)

            if canSwitchCamera, let onSwitchCamera {
                Button(action: onSwitchCamera) {
                    Image(systemName: "arrow.triangle.2.circlepath.camera.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                        .frame(width: 44, height: 44)
                        .sanctuaryGlass(cornerRadius: 22, tint: glassTint, interactive: true)
                        .contentShape(Circle())
                }
                .buttonStyle(.tactile)
                .accessibilityLabel(L("camera.switch_camera"))
            }

            if showHandsFreeToggle {
                Button {
                    HapticsManager.shared.playLightImpact()
                    handsFreeEnabled.toggle()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: handsFreeEnabled ? "hand.raised.fill" : "hand.raised.slash.fill")
                            .font(.system(size: 12, weight: .bold))
                        Text(handsFreeEnabled ? L("camera.hands_free.on") : L("camera.hands_free.off"))
                            .font(SanctuaryFont.roundedCaption(11))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .foregroundStyle(handsFreeEnabled ? palette.primaryAccent : palette.textSecondary)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 44)
                    .sanctuaryGlass(cornerRadius: 22, tint: glassTint, interactive: true)
                    .contentShape(Capsule())
                }
                .buttonStyle(.tactile)
            }

            HStack(spacing: 5) {
                Image(systemName: supportsLiveFormCheck ? "target" : "book.fill")
                    .font(.system(size: 12, weight: .bold))
                Text(supportsLiveFormCheck ? L("score.percent", liveScore) : L("guide.badge"))
                    .font(SanctuaryFont.roundedCaption(13).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .foregroundStyle(supportsLiveFormCheck ? palette.primaryAccent : palette.secondaryAccent)
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .sanctuaryGlass(cornerRadius: 16, tint: glassTint)
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
    }
}

// MARK: - Step-Back Prep Banner

struct CameraStepBackPrepBanner: View {
    let palette: SanctuaryPalette
    let pose: YogaPose
    let secondsRemaining: Int
    let onSkipPrep: () -> Void

    var body: some View {
        let glassTint = palette.surface.opacity(palette.isDark ? 0.68 : 0.88)

        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .stroke(palette.primaryAccent.opacity(0.35), lineWidth: 2.5)
                    .frame(width: 42, height: 42)
                Text("\(secondsRemaining)")
                    .font(SanctuaryFont.roundedMetric(18))
                    .foregroundStyle(palette.primaryAccent)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(pose.name)
                    .font(SanctuaryFont.roundedTitle(13))
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
                Text(L("camera.prep_step_back"))
                    .font(SanctuaryFont.roundedCaption(11))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.82)
            }

            Spacer(minLength: 4)

            Button(action: onSkipPrep) {
                Text(L("camera.ready_now"))
                    .font(SanctuaryFont.roundedCaption(12))
                    .foregroundStyle(palette.isDark ? .black : .white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .background(palette.primaryAccent, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.tactile)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .sanctuaryGlass(cornerRadius: 22, tint: glassTint)
        .padding(.horizontal, 14)
    }
}

// MARK: - Hands-Free Hold Indicator

struct CameraHandsFreeHoldBanner: View {
    let palette: SanctuaryPalette
    let progress: Double

    var body: some View {
        let clamped = min(1.0, max(0.0, progress))
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .stroke(palette.border, lineWidth: 3)
                Circle()
                    .trim(from: 0, to: clamped)
                    .stroke(Color(hex: 0x3DD6B5), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: "hand.raised.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Color(hex: 0x3DD6B5))
            }
            .frame(width: 28, height: 28)

            Text(L("camera.hold_palm_hint"))
                .font(SanctuaryFont.roundedCaption(12))
                .foregroundStyle(palette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .sanctuaryGlass(cornerRadius: 20, tint: palette.surface.opacity(palette.isDark ? 0.62 : 0.85))
    }
}

// MARK: - Coach HUD Card

struct CameraCoachHUDCard: View {
    let palette: SanctuaryPalette
    let pose: YogaPose
    let poseName: String
    let flowTitle: String?
    let feedbackText: String
    let supportsLiveFormCheck: Bool
    let isCorrect: Bool
    let isPaused: Bool
    let isFlowMode: Bool
    let isLastPose: Bool
    let holdRemainingSeconds: Int
    let holdProgress: Double
    let onTogglePause: () -> Void
    let onSkip: () -> Void

    var body: some View {
        let glassTint = palette.surface.opacity(palette.isDark ? 0.58 : 0.84)
        let ringColor: Color = isCorrect ? Color(hex: 0x3DD6B5) : palette.secondaryAccent

        VStack(spacing: 12) {
            HStack(spacing: 12) {
                AnimatedPoseView(pose: pose, size: 46, animateFrames: false)
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(palette.border, lineWidth: 1))

                holdTimerRing(color: ringColor)

                VStack(alignment: .leading, spacing: 3) {
                    if let flowTitle, !flowTitle.isEmpty {
                        Text(flowTitle)
                            .font(SanctuaryFont.roundedCaption(11))
                            .foregroundStyle(palette.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.78)
                    }
                    Text(poseName)
                        .font(SanctuaryFont.serifTitle(19))
                        .foregroundStyle(palette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text(isPaused ? L("camera.paused") : feedbackText)
                        .font(SanctuaryFont.roundedTitle(15))
                        .foregroundStyle(isPaused ? palette.secondaryAccent : (isCorrect ? Color(hex: 0x3DD6B5) : palette.secondaryAccent))
                        .lineLimit(2)
                        .minimumScaleFactor(0.75)
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 10) {
                Button(action: onTogglePause) {
                    Label(isPaused ? L("Resume") : L("Pause"), systemImage: isPaused ? "play.fill" : "pause.fill")
                        .font(SanctuaryFont.roundedCaption(13))
                        .foregroundStyle(palette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(palette.elevatedSurface.opacity(palette.isDark ? 0.65 : 0.88), in: Capsule())
                        .overlay(Capsule().strokeBorder(palette.border, lineWidth: 1))
                        .contentShape(Capsule())
                }
                .buttonStyle(.tactile)

                if isFlowMode {
                    Button(action: onSkip) {
                        Label(
                            isLastPose ? L("camera.finish_flow") : L("camera.next_pose"),
                            systemImage: isLastPose ? "checkmark" : "forward.fill"
                        )
                        .font(SanctuaryFont.roundedCaption(13))
                        .foregroundStyle(palette.isDark ? .black : .white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(palette.primaryAccent, in: Capsule())
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.tactile)
                }
            }
        }
        .padding(16)
        .sanctuaryGlass(cornerRadius: 24, tint: glassTint)
        .padding(.horizontal, 16)
        .padding(.bottom, 16)
    }

    private func holdTimerRing(color: Color) -> some View {
        ZStack {
            Circle()
                .stroke(palette.border, lineWidth: 4.5)
            Circle()
                .trim(from: 0, to: min(1.0, max(0.0, holdProgress)))
                .stroke(color, style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(L("%lld s", max(0, holdRemainingSeconds)))
                .font(SanctuaryFont.roundedCaption(13).monospacedDigit())
                .foregroundStyle(palette.textPrimary)
        }
        .frame(width: 50, height: 50)
    }
}

// MARK: - Post-Flow Summary Card

struct AICameraFlowSummaryCard: View {
    let palette: SanctuaryPalette
    let flowTitle: String
    let scores: [CameraFlowPoseScore]
    let averageAccuracy: Double?
    let totalMinutes: Int
    let xpEarned: Int?
    let onDone: () -> Void

    var body: some View {
        let averagePercent = averageAccuracy.map { Int(($0 * 100).rounded()) }
        let completedCount = scores.filter(\.completed).count
        let allSkipped = completedCount == 0 && totalMinutes == 0

        VStack(spacing: 16) {
            VStack(spacing: 4) {
                Text(allSkipped ? L("camera.flow_skipped_title") : L("camera.flow_complete"))
                    .font(SanctuaryFont.serifTitle(23))
                    .foregroundStyle(palette.textPrimary)
                Text(allSkipped ? L("camera.all_poses_skipped_msg") : flowTitle)
                    .font(SanctuaryFont.roundedBody(14))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.82)
                    .multilineTextAlignment(.center)
            }

            if allSkipped {
                Image(systemName: "forward.end.circle.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(palette.textSecondary)
                    .frame(height: 90)
            } else if let averagePercent {
                ScoreRing(score: averagePercent)
                    .frame(width: 108, height: 108)
            } else {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(palette.primaryAccent)
                    .frame(height: 90)
            }

            if !allSkipped {
                HStack(spacing: 22) {
                    if let averagePercent {
                        FlowSummaryStat(title: L("camera.avg_accuracy"), value: L("score.percent", averagePercent), palette: palette)
                    }
                    FlowSummaryStat(title: L("camera.total_time"), value: L("%lld min", totalMinutes), palette: palette)
                    if let xpEarned {
                        FlowSummaryStat(title: L("XP"), value: L("xp.earned", xpEarned), palette: palette)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(L("camera.pose_breakdown"))
                    .font(SanctuaryFont.roundedCaption(12))
                    .foregroundStyle(palette.textSecondary)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 6) {
                        ForEach(scores) { item in
                            HStack {
                                Text(item.poseName)
                                    .font(SanctuaryFont.roundedBody(13))
                                    .foregroundStyle(palette.textPrimary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.82)
                                Spacer()
                                if let acc = item.accuracy {
                                    Text(L("score.percent", Int((acc * 100).rounded())))
                                        .font(SanctuaryFont.roundedCaption(13).monospacedDigit())
                                        .foregroundStyle(palette.primaryAccent)
                                } else {
                                    Text(item.completed ? L("guide.badge") : L("camera.skipped"))
                                        .font(SanctuaryFont.roundedCaption(12))
                                        .foregroundStyle(palette.textSecondary)
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(palette.elevatedSurface.opacity(palette.isDark ? 0.55 : 0.82), in: RoundedRectangle(cornerRadius: 12))
                        }
                    }
                }
                .frame(maxHeight: 165)
            }

            Button(action: onDone) {
                Text(L("Done"))
                    .font(SanctuaryFont.roundedTitle(15))
                    .foregroundStyle(palette.isDark ? .black : .white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(palette.primaryAccent, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(22)
        .sanctuaryGlass(cornerRadius: 28, tint: palette.surface.opacity(palette.isDark ? 0.72 : 0.90))
        .padding(.horizontal, 18)
        .padding(.bottom, 20)
    }
}

private struct FlowSummaryStat: View {
    let title: String
    let value: String
    let palette: SanctuaryPalette

    var body: some View {
        VStack(spacing: 3) {
            Text(value)
                .font(SanctuaryFont.roundedMetric(17))
                .foregroundStyle(palette.primaryAccent)
            Text(title)
                .font(SanctuaryFont.roundedCaption(11))
                .foregroundStyle(palette.textSecondary)
        }
    }
}

#Preview {
    ZStack {
        SanctuaryBackdropView(animate: false)
        AICameraFlowSummaryCard(
            palette: .night,
            flowTitle: "Evening Mobility Flow",
            scores: [
                CameraFlowPoseScore(poseKey: "tadasana", poseName: "Mountain", accuracy: 0.92, completed: true),
                CameraFlowPoseScore(poseKey: "warrior_ii", poseName: "Warrior II", accuracy: 0.84, completed: true)
            ],
            averageAccuracy: 0.88,
            totalMinutes: 4,
            xpEarned: 58,
            onDone: {}
        )
    }
    .environment(AppState())
    .environment(ThemeManager.shared)
    .environment(YogaAudioEngine.shared)
}
