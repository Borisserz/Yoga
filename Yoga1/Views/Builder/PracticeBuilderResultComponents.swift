internal import SwiftUI
import SwiftData

// MARK: - Generated Flow Preview Card

struct BuilderGeneratedFlowPreviewCard: View {
    let plan: GeneratedFlowPlan
    let isSaved: Bool
    let palette: SanctuaryPalette
    let onSave: () -> Void
    let onStart: () -> Void
    let onStartAICamera: () -> Void

    var body: some View {
        let poses = plan.poses
        let activeFg: Color = palette.isDark ? .black : .white

        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(plan.title)
                        .font(SanctuaryFont.serifTitle(20))
                        .foregroundStyle(palette.textPrimary)
                    Text(plan.rationale)
                        .font(SanctuaryFont.roundedBody(13))
                        .foregroundStyle(palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                engineBadge
            }

            HStack(spacing: 8) {
                Label(L("%lld min", plan.estimatedMinutes), systemImage: "clock")
                Text("•")
                Text(L("%lld poses", poses.count))
            }
            .font(SanctuaryFont.roundedCaption(12))
            .foregroundStyle(palette.primaryAccent)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(Array(poses.enumerated()), id: \.element.key) { _, pose in
                        VStack(spacing: 6) {
                            AnimatedPoseView(pose: pose, size: 46, animateFrames: false)
                                .clipShape(Circle())
                                .overlay(Circle().strokeBorder(palette.border, lineWidth: 1))
                            Text(pose.name)
                                .font(SanctuaryFont.roundedCaption(11))
                                .foregroundStyle(palette.textPrimary)
                                .lineLimit(2)
                                .minimumScaleFactor(0.78)
                                .multilineTextAlignment(.center)
                            Text(L("%lld sec", pose.holdSeconds))
                                .font(SanctuaryFont.roundedCaption(10).monospacedDigit())
                                .foregroundStyle(palette.textSecondary)
                        }
                        .frame(width: 96)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 6)
                        .background(palette.elevatedSurface.opacity(palette.isDark ? 0.55 : 0.75), in: RoundedRectangle(cornerRadius: 14))
                    }
                }
            }

            if let breath = plan.breathPattern {
                HStack(spacing: 8) {
                    Image(systemName: "wind")
                        .foregroundStyle(breath.color)
                    Text(breath.title)
                        .font(SanctuaryFont.roundedCaption(12))
                        .foregroundStyle(palette.textPrimary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(palette.elevatedSurface.opacity(palette.isDark ? 0.55 : 0.78), in: Capsule())
                .overlay(Capsule().strokeBorder(palette.border, lineWidth: 1))
            }

            HStack(spacing: 10) {
                Button(action: onSave) {
                    Label(isSaved ? "Saved" : "Save Flow", systemImage: isSaved ? "checkmark.circle.fill" : "bookmark")
                        .font(SanctuaryFont.roundedTitle(14))
                        .foregroundStyle(isSaved ? palette.primaryAccent : palette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(palette.elevatedSurface.opacity(palette.isDark ? 0.65 : 0.85), in: Capsule())
                        .overlay(Capsule().strokeBorder(palette.border, lineWidth: 1))
                }
                .disabled(isSaved)
                .buttonStyle(.tactile)

                Button(action: onStart) {
                    Label("Start Practice", systemImage: "play.fill")
                        .font(SanctuaryFont.roundedTitle(14))
                        .foregroundStyle(activeFg)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(palette.primaryAccent, in: Capsule())
                }
                .buttonStyle(.tactile)
            }

            if !poses.isEmpty {
                Button(action: onStartAICamera) {
                    Label("AI Camera Flow", systemImage: "camera.viewfinder")
                        .font(SanctuaryFont.roundedTitle(14))
                        .foregroundStyle(palette.secondaryAccent)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(palette.secondaryAccent.opacity(palette.isDark ? 0.16 : 0.12), in: Capsule())
                        .overlay(Capsule().strokeBorder(palette.secondaryAccent.opacity(0.35), lineWidth: 1))
                }
                .buttonStyle(.tactile)
            }
        }
        .padding(18)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.hero, tint: palette.primaryAccent.opacity(palette.isDark ? 0.14 : 0.10))
    }

    private var engineBadge: some View {
        Label(
            plan.isAIGenerated ? "Cloud AI" : "Smart Offline",
            systemImage: plan.isAIGenerated ? "sparkles" : "cpu"
        )
        .font(SanctuaryFont.roundedCaption(10))
        .foregroundStyle(plan.isAIGenerated ? palette.secondaryAccent : palette.primaryAccent)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(palette.elevatedSurface.opacity(0.85), in: Capsule())
        .overlay(Capsule().strokeBorder(palette.border, lineWidth: 1))
    }
}

// MARK: - Saved Custom Flows Section

struct BuilderSavedFlowsSection: View {
    let flows: [CustomFlowModel]
    let palette: SanctuaryPalette
    let onPlay: (CustomFlowModel) -> Void
    let onStartAICamera: (CustomFlowModel) -> Void
    let onDelete: (CustomFlowModel) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Saved Custom Flows")
                .font(SanctuaryFont.serifTitle(19))
                .foregroundStyle(palette.textPrimary)
                .padding(.horizontal, 4)

            if flows.isEmpty {
                Text("No saved flows yet. Generate a practice above and save it for quick access.")
                    .font(SanctuaryFont.roundedBody(13))
                    .foregroundStyle(palette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
            } else {
                ForEach(flows, id: \.flowId) { flow in
                    savedFlowRow(flow)
                }
            }
        }
    }

    private func savedFlowRow(_ flow: CustomFlowModel) -> some View {
        let destructiveTint = palette.isDark ? Color(hex: 0xF0785A) : Color(hex: 0xB8432A)
        return HStack(spacing: 12) {
            Button {
                onPlay(flow)
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(palette.primaryAccent.opacity(0.15))
                            .frame(width: 40, height: 40)
                        Image(systemName: "play.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(palette.primaryAccent)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(flow.title)
                            .font(SanctuaryFont.roundedTitle(15))
                            .foregroundStyle(palette.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.78)

                        HStack(spacing: 6) {
                            Text(L("%lld poses", flow.poseKeys.count))
                            Text("•")
                            Text(L("%lld min", flow.totalMinutes))
                            Text("•")
                            Text(flow.isAIGenerated ? "Cloud AI" : "Smart Offline")
                        }
                        .font(SanctuaryFont.roundedCaption(11))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                    }
                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                onStartAICamera(flow)
            } label: {
                Image(systemName: "camera.viewfinder")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(palette.secondaryAccent)
                    .frame(width: 40, height: 40)
                    .background(palette.secondaryAccent.opacity(0.12), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("AI Camera Flow")

            Button(role: .destructive) {
                onDelete(flow)
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(destructiveTint)
                    .frame(width: 40, height: 40)
                    .background(destructiveTint.opacity(0.12), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Delete")
        }
        .padding(14)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }
}
