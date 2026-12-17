internal import SwiftUI

struct ChallengeArenaView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @State private var selectedQuest: ChallengeQuest?
    @State private var pendingPracticeQuest: ChallengeQuest?
    @State private var practiceQuest: ChallengeQuest?

    init() {}

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        ZStack {
            SanctuaryBackdropView(animate: false)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Active Quests")
                            .font(SanctuaryFont.serifDisplay(26))
                            .foregroundStyle(palette.textPrimary)
                        Text("Embark on challenges to earn badges and boost your practice")
                            .font(SanctuaryFont.roundedBody(14))
                            .foregroundStyle(palette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 4)
                    .padding(.top, 4)

                    VStack(spacing: 16) {
                        ForEach(YogaLibrary.quests) { quest in
                            let isDone = app.isQuestCompleted(quest.keyPrefix)

                            Button {
                                HapticsManager.shared.playLightImpact()
                                selectedQuest = quest
                            } label: {
                                QuestRow(quest: quest, isDone: isDone, palette: palette)
                            }
                            .buttonStyle(.tactile)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
        }
        .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
        .navigationTitle("Quest Arena")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(
            item: $selectedQuest,
            onDismiss: {
                if let pending = pendingPracticeQuest {
                    pendingPracticeQuest = nil
                    practiceQuest = pending
                }
            },
            content: { quest in
                QuestDetailSheet(
                    quest: quest,
                    isDone: app.isQuestCompleted(quest.keyPrefix),
                    onStartPractice: {
                        pendingPracticeQuest = quest
                        selectedQuest = nil
                    }
                )
                .environment(app)
            }
        )
        .fullScreenCover(item: $practiceQuest) { quest in
            let plan = Self.practicePlan(for: quest)
            GuidedSessionView(plan: plan) { minutes, completedPoses in
                let majority = max(1, (quest.duration + 1) / 2)
                let allPosesHeld = !plan.poses.isEmpty && completedPoses >= plan.poses.count
                if minutes >= majority || allPosesHeld {
                    app.markQuestCompleted(quest.keyPrefix)
                }
            }
            .environment(app)
        }
    }

    /// Builds a real guided flow sized to the quest duration with distinct themed poses per quest.
    private static func practicePlan(for quest: ChallengeQuest) -> DailyPlan {
        let goal: FlowGoal
        let zones: Set<BodyFocusZone>
        let level: Int
        let includeBreathing: Bool

        switch quest.keyPrefix {
        case "quest.1":
            goal = .energy
            zones = [.core, .shoulders, .back]
            level = 2
            includeBreathing = false
        case "quest.2":
            goal = .stressRelief
            zones = [.calm, .hips, .back]
            level = 1
            includeBreathing = true
        default:
            goal = .strength
            zones = [.core, .hips, .hamstrings]
            level = 3
            includeBreathing = true
        }

        let request = FlowBuilderRequest(
            goal: goal,
            focusZones: zones,
            level: level,
            durationMinutes: quest.duration,
            includeBreathing: includeBreathing,
            customTitle: quest.title
        )
        let generated = FlowBuilderEngine.build(request: request)
        var plan = generated.toDailyPlan()
        plan = DailyPlan(
            title: quest.title,
            focusLabel: quest.subtitle,
            poses: plan.poses,
            breath: plan.breath,
            totalMinutes: quest.duration,
            rationaleChips: [],
            isEaseBack: false,
            intensity: .balanced,
            gradient: quest.palette
        )
        return plan
    }
}

// MARK: - Quest Row Card Component

private struct QuestRow: View {
    let quest: ChallengeQuest
    let isDone: Bool
    let palette: SanctuaryPalette

    var body: some View {
        let questAsset = quest.keyPrefix.replacingOccurrences(of: ".", with: "_")
        let tint = isDone
            ? palette.primaryAccent.opacity(palette.isDark ? 0.18 : 0.12)
            : (quest.palette.first ?? palette.secondaryAccent).opacity(palette.isDark ? 0.14 : 0.09)

        HStack(spacing: 14) {
            questEmblem(assetName: questAsset)

            VStack(alignment: .leading, spacing: 4) {
                Text(quest.title)
                    .font(SanctuaryFont.serifTitle(18))
                    .foregroundStyle(palette.textPrimary)
                Text(quest.subtitle)
                    .font(SanctuaryFont.roundedBody(12))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.82)

                HStack(spacing: 12) {
                    Label("\(quest.duration) min", systemImage: "clock")
                        .font(SanctuaryFont.roundedCaption(11))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)

                    Label(quest.reward, systemImage: "gift.fill")
                        .font(SanctuaryFont.roundedCaption(11))
                        .foregroundStyle(palette.secondaryAccent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                .padding(.top, 2)
            }

            Spacer()

            if isDone {
                Image(systemName: "checkmark.seal.fill")
                    .font(.title3)
                    .foregroundStyle(palette.primaryAccent)
            } else {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(palette.textSecondary)
            }
        }
        .padding(16)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card, tint: tint)
        .overlay(
            RoundedRectangle(cornerRadius: SanctuaryRadius.card, style: .continuous)
                .strokeBorder(isDone ? palette.primaryAccent.opacity(0.45) : Color.clear, lineWidth: 1.4)
        )
    }

    @ViewBuilder
    private func questEmblem(assetName: String) -> some View {
        if BundledAssetRegistry.hasImage(named: assetName) {
            SanctuaryArtworkPortal(assetName: assetName, size: 54, shape: .rounded(16), borderWidth: 1.0, shadowRadius: 6)
        } else {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: quest.palette.map { $0.opacity(0.22) },
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 52, height: 52)
                    .overlay(Circle().strokeBorder(palette.border, lineWidth: 1))
                Image(systemName: quest.icon)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(
                        LinearGradient(colors: quest.palette, startPoint: .top, endPoint: .bottom)
                    )
            }
        }
    }
}

// MARK: - Quest Detail Sheet

private struct QuestDetailSheet: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    let quest: ChallengeQuest
    let isDone: Bool
    let onStartPractice: () -> Void

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let questAsset = quest.keyPrefix.replacingOccurrences(of: ".", with: "_")
        let activeText: Color = palette.isDark ? .black : .white

        ZStack {
            SanctuaryBackdropView(animate: false)

            VStack(spacing: 22) {
                HStack {
                    Spacer()
                    Button {
                        HapticsManager.shared.playLightImpact()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(palette.textPrimary)
                            .frame(width: 34, height: 34)
                            .sanctuaryGlass(cornerRadius: 17)
                    }
                    .accessibilityLabel(L("Close"))
                }
                .padding(.top)

                VStack(spacing: 14) {
                    if BundledAssetRegistry.hasImage(named: questAsset) {
                        SanctuaryArtworkPortal(assetName: questAsset, size: 104, shape: .rounded(26), borderWidth: 1.2, shadowRadius: 10)
                    } else {
                        ZStack {
                            Circle()
                                .fill(
                                    LinearGradient(
                                        colors: quest.palette.map { $0.opacity(0.24) },
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 96, height: 96)
                                .overlay(Circle().strokeBorder(palette.border, lineWidth: 1.5))
                            Image(systemName: quest.icon)
                                .font(.system(size: 38, weight: .bold))
                                .foregroundStyle(
                                    LinearGradient(colors: quest.palette, startPoint: .top, endPoint: .bottom)
                                )
                        }
                    }

                    VStack(spacing: 6) {
                        Text(quest.title)
                            .font(SanctuaryFont.serifTitle(24))
                            .foregroundStyle(palette.textPrimary)
                            .multilineTextAlignment(.center)

                        Text(quest.subtitle)
                            .font(SanctuaryFont.roundedBody(14))
                            .foregroundStyle(palette.textSecondary)
                    }
                }

                VStack(alignment: .leading, spacing: 16) {
                    Text("Quest Details")
                        .font(SanctuaryFont.roundedTitle(15))
                        .foregroundStyle(palette.textPrimary)

                    Text(quest.description)
                        .font(SanctuaryFont.roundedBody(14))
                        .foregroundStyle(palette.textSecondary)
                        .lineSpacing(4)

                    Divider().overlay(palette.border)

                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("DURATION")
                                .font(SanctuaryFont.roundedCaption(10))
                                .foregroundStyle(palette.textSecondary)
                            Label("\(quest.duration) min", systemImage: "clock")
                                .font(SanctuaryFont.roundedTitle(14))
                                .foregroundStyle(palette.textPrimary)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 4) {
                            Text("REWARD")
                                .font(SanctuaryFont.roundedCaption(10))
                                .foregroundStyle(palette.textSecondary)
                            Label(quest.reward, systemImage: "gift.fill")
                                .font(SanctuaryFont.roundedTitle(14))
                                .foregroundStyle(palette.secondaryAccent)
                        }
                    }
                }
                .padding(20)
                .sanctuaryGlass(cornerRadius: 24)

                Spacer()

                Button {
                    if !isDone {
                        HapticsManager.shared.playLightImpact()
                        onStartPractice()
                    }
                } label: {
                    Text(isDone ? "Quest Completed" : "Start Practice")
                        .font(SanctuaryFont.roundedTitle(16))
                        .foregroundStyle(isDone ? palette.textSecondary : activeText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            isDone ? AnyShapeStyle(palette.elevatedSurface) : AnyShapeStyle(palette.primaryAccent),
                            in: Capsule()
                        )
                        .overlay(
                            Capsule().strokeBorder(isDone ? palette.border : Color.clear, lineWidth: 1)
                        )
                        .shadow(color: isDone ? .clear : palette.primaryAccent.opacity(0.32), radius: 10, y: 4)
                }
                .buttonStyle(.tactile)
                .disabled(isDone)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
    }
}
