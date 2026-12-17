internal import SwiftUI

// MARK: - Simulator & Permission States

struct CameraSimulatorGuideView: View {
    let palette: SanctuaryPalette
    let pose: YogaPose
    let isFlowMode: Bool
    let totalPoses: Int
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            if isFlowMode {
                Text(L("Pose %lld of %lld", 1, max(1, totalPoses)))
                    .font(SanctuaryFont.roundedCaption(12))
                    .foregroundStyle(palette.primaryAccent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(palette.primaryAccent.opacity(0.14), in: Capsule())
            }
            AnimatedPoseView(pose: pose, size: 96)
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(palette.border, lineWidth: 1.5))
            Text(pose.name)
                .font(SanctuaryFont.serifTitle(22))
                .foregroundStyle(palette.textPrimary)
            if let cue = pose.instructions.first {
                Text(cue)
                    .font(SanctuaryFont.roundedBody(13))
                    .foregroundStyle(palette.textSecondary)
                    .multilineTextAlignment(.center)
            }
            Text("Simulator Not Supported")
                .font(SanctuaryFont.roundedCaption(12))
                .foregroundStyle(palette.secondaryAccent)
            Text("The iOS Simulator does not support the camera. Run on a physical device for pose camera practice.")
                .font(SanctuaryFont.roundedBody(12))
                .multilineTextAlignment(.center)
                .foregroundStyle(palette.textSecondary)
            Button(action: onDismiss) {
                Text(L("Close"))
                    .font(SanctuaryFont.roundedTitle(15))
                    .foregroundStyle(palette.isDark ? .black : .white)
                    .padding(.vertical, 12)
                    .padding(.horizontal, 32)
                    .background(palette.primaryAccent, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(24)
        .sanctuaryGlass(cornerRadius: 28)
        .padding(.horizontal, 24)
    }
}

struct CameraPermissionDeniedView: View {
    let palette: SanctuaryPalette
    var isRestricted: Bool = false
    let onDismiss: () -> Void

    var body: some View {
        let coral = Color(hex: 0xF07167)
        VStack(spacing: 20) {
            Image(systemName: "camera.slash.fill")
                .font(.system(size: 48))
                .foregroundStyle(coral)
                .padding(18)
                .background(coral.opacity(0.14), in: Circle())
            Text(isRestricted ? L("camera.restricted_title") : L("Camera Access Required"))
                .font(SanctuaryFont.serifTitle(22))
                .foregroundStyle(palette.textPrimary)
            Text(isRestricted ? L("camera.restricted_body") : L("Pose practice needs camera access to show your body outline and give form tips when available for this pose. Please enable it in Settings."))
            .font(SanctuaryFont.roundedBody(14))
            .multilineTextAlignment(.center)
            .foregroundStyle(palette.textSecondary)
            if !isRestricted {
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                } label: {
                    Text("Open Settings")
                        .font(SanctuaryFont.roundedTitle(15))
                        .foregroundStyle(palette.isDark ? .black : .white)
                        .frame(minHeight: 44)
                        .padding(.horizontal, 28)
                        .background(palette.primaryAccent, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.tactile)
            }
            Button(action: onDismiss) {
                Text(L("Close"))
                    .font(SanctuaryFont.roundedTitle(14))
                    .foregroundStyle(palette.textSecondary)
                    .frame(minHeight: 44)
                    .padding(.horizontal, 28)
                    .sanctuaryGlass(cornerRadius: 22)
                    .contentShape(Capsule())
            }
            .buttonStyle(.tactile)
        }
        .padding(24)
        .sanctuaryGlass(cornerRadius: 28)
        .padding(.horizontal, 24)
    }
}

// MARK: - Single-Pose Report & ScoreRing

struct SessionReportCard: View {
    let palette: SanctuaryPalette
    let poseName: String
    let score: Int?
    let holdSeconds: Int
    let xpEarned: Int?
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Text(L("Session complete"))
                .font(SanctuaryFont.serifTitle(22))
                .foregroundStyle(palette.textPrimary)
            Text(poseName)
                .font(SanctuaryFont.roundedBody(15))
                .foregroundStyle(palette.textSecondary)
            if let score {
                ScoreRing(score: score).frame(width: 120, height: 120)
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 46)).foregroundStyle(palette.primaryAccent)
                    Text("Guide practice complete")
                        .font(SanctuaryFont.roundedBody(14))
                        .foregroundStyle(palette.textSecondary)
                }
                .frame(height: 120)
            }
            HStack(spacing: 24) {
                ReportStat(title: score != nil ? "Accuracy" : "Mode", value: score.map { L("score.percent", $0) } ?? L("Guide mode"), palette: palette)
                ReportStat(title: "Hold time", value: L("%lld s", holdSeconds), palette: palette)
                if let xpEarned {
                    ReportStat(title: "XP", value: L("xp.earned", xpEarned), palette: palette)
                }
            }
            Button(action: onDone) {
                Text(L("Done"))
                    .font(SanctuaryFont.roundedTitle(15))
                    .foregroundStyle(palette.isDark ? .black : .white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(palette.primaryAccent, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(24)
        .sanctuaryGlass(cornerRadius: 26, tint: palette.surface.opacity(palette.isDark ? 0.72 : 0.90))
        .padding(.horizontal, 18)
        .padding(.bottom, 22)
    }
}

private struct ReportStat: View {
    let title: LocalizedStringKey
    let value: String
    let palette: SanctuaryPalette

    var body: some View {
        VStack(spacing: 4) {
            Text(value).font(SanctuaryFont.roundedMetric(17)).foregroundStyle(palette.primaryAccent)
            Text(title).font(SanctuaryFont.roundedCaption(11)).foregroundStyle(palette.textSecondary)
        }
    }
}

struct ScoreRing: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let score: Int

    private var clampedScore: Int { min(100, max(0, score)) }

    private func tint(for palette: SanctuaryPalette) -> Color {
        switch clampedScore {
        case 80...: return palette.primaryAccent
        case 60..<80: return palette.accessibleTerracotta
        default: return palette.isDark ? Color(hex: 0xF0785A) : Color(hex: 0xB8432A)
        }
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let ringColor = tint(for: palette)

        ZStack {
            Circle().stroke(palette.border, lineWidth: 11)
            Circle()
                .trim(from: 0, to: CGFloat(clampedScore) / 100.0)
                .stroke(ringColor, style: StrokeStyle(lineWidth: 11, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(clampedScore)%")
                .font(SanctuaryFont.roundedMetric(26))
                .foregroundStyle(ringColor)
                .minimumScaleFactor(0.75)
                .lineLimit(1)
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.6), value: clampedScore)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("Accuracy"))
        .accessibilityValue(L("score.percent", clampedScore))
    }
}

#Preview {
    ZStack {
        SanctuaryBackdropView(animate: false)
        SessionReportCard(
            palette: .night,
            poseName: "Warrior II",
            score: 88,
            holdSeconds: 10,
            xpEarned: 27,
            onDone: {}
        )
    }
    .environment(AppState())
    .environment(ThemeManager.shared)
    .environment(YogaAudioEngine.shared)
}
