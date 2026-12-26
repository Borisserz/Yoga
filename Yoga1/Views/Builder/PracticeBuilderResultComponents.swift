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

        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(plan.title)
                        .font(.title3.bold())
                        .foregroundStyle(palette.textPrimary)
                    Text(plan.rationale)
                        .font(.subheadline)
                        .foregroundStyle(palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Label(
                    plan.isAIGenerated ? "Cloud AI" : "Smart Offline",
                    systemImage: plan.isAIGenerated ? "sparkles" : "cpu"
                )
                .font(.caption.weight(.medium))
                .foregroundStyle(palette.primaryAccent)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(palette.accentSurface, in: Capsule())
            }

            Text("\(L("%lld min", plan.estimatedMinutes)) · \(L("%lld poses", poses.count))")
                .font(.system(.footnote, design: .rounded).weight(.semibold).monospacedDigit())
                .foregroundStyle(palette.primaryAccent)

            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(Array(poses.enumerated()), id: \.element.key) { _, pose in
                        VStack(spacing: 6) {
                            AnimatedPoseView(pose: pose, size: 48, animateFrames: false)
                            Text(pose.name)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(palette.textPrimary)
                                .lineLimit(2)
                                .multilineTextAlignment(.center)
                            Text(L("%lld sec", pose.holdSeconds))
                                .font(.system(.caption, design: .rounded).monospacedDigit())
                                .foregroundStyle(palette.textSecondary)
                        }
                        .frame(width: 88)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 6)
                        .background(palette.subtleFill, in: RoundedRectangle(cornerRadius: SanctuaryRadius.inset, style: .continuous))
                    }
                }
            }
            .scrollIndicators(.hidden)

            if let breath = plan.breathPattern {
                Label(breath.title, systemImage: "wind")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(palette.breathTeal)
            }

            HStack(spacing: 10) {
                Button(action: onSave) {
                    Label(isSaved ? "Saved" : "Save Flow", systemImage: isSaved ? "checkmark.circle.fill" : "bookmark")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isSaved ? palette.primaryAccent : palette.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .background(palette.subtleFill, in: Capsule())
                }
                .disabled(isSaved)
                .buttonStyle(.tactile)

                Button(action: onStart) {
                    Label("Start Practice", systemImage: "play.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.onPrimaryAccent)
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .background(palette.primaryAccent, in: Capsule())
                }
                .buttonStyle(.tactile)
            }

            if !poses.isEmpty {
                Button(action: onStartAICamera) {
                    Label("AI Camera Flow", systemImage: "camera.viewfinder")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.primaryAccent)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(palette.accentSurface, in: Capsule())
                }
                .buttonStyle(.tactile)
            }
        }
        .padding(14)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.hero)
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
                .font(SanctuaryFont.sectionTitle)
                .foregroundStyle(palette.textPrimary)
                .padding(.horizontal, 2)

            if flows.isEmpty {
                Text("No saved flows yet. Generate a practice above and save it for quick access.")
                    .font(.subheadline)
                    .foregroundStyle(palette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(flows.enumerated()), id: \.element.flowId) { index, flow in
                        savedFlowRow(flow)
                        if index < flows.count - 1 {
                            Divider()
                                .overlay(palette.border)
                                .padding(.leading, 62)
                        }
                    }
                }
                .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
            }
        }
    }

    private func savedFlowRow(_ flow: CustomFlowModel) -> some View {
        HStack(spacing: 12) {
            Button {
                onPlay(flow)
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "play.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(palette.primaryAccent)
                        .frame(width: 36, height: 36)
                        .background(palette.accentSurface, in: RoundedRectangle(cornerRadius: SanctuaryRadius.inset, style: .continuous))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(flow.title)
                            .font(.headline)
                            .foregroundStyle(palette.textPrimary)
                            .lineLimit(1)
                        Text("\(L("%lld poses", flow.poseKeys.count)) · \(L("%lld min", flow.totalMinutes))")
                            .font(.footnote)
                            .foregroundStyle(palette.textSecondary)
                            .lineLimit(1)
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
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(palette.primaryAccent)
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("AI Camera Flow")

            Button(role: .destructive) {
                onDelete(flow)
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(palette.destructiveRed)
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Delete")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}
