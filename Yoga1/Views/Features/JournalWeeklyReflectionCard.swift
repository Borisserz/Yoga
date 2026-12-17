internal import SwiftUI
import SwiftData

private struct PersistedWeeklyReflection: Codable, Equatable {
    let reflection: String
    let suggestedFocus: String?
    let isAIGenerated: Bool
    let updatedAt: Date
}

/// Weekly AI & Smart Offline reflection card displayed at the top of `JournalView`.
struct JournalWeeklyReflectionCard: View {
    @Environment(AIProxyService.self) private var aiProxy
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let entries: [(moodKey: String, text: String)]
    let latestEntryModel: JournalEntryModel?
    let palette: SanctuaryPalette

    @State private var savedReflection: PersistedWeeklyReflection?
    @State private var isReflecting = false
    @State private var showAIConsent = false
    @State private var pendingCloudReflect = false
    @State private var networkMonitor = NetworkMonitor.shared

    private static let storageKey = "yoga_journal_weekly_reflection_v1"

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            headerRow
            reflectionBody
            if let noticeKey = aiProxy.lastFallbackReason, !noticeKey.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "info.circle.fill")
                        .foregroundStyle(palette.secondaryAccent)
                    Text(LocalizedStringKey(noticeKey))
                        .font(SanctuaryFont.roundedCaption(12))
                        .foregroundStyle(palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(palette.elevatedSurface.opacity(palette.isDark ? 0.65 : 0.9), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(palette.border, lineWidth: 1))
            }
            if !networkMonitor.isConnected {
                HStack(spacing: 8) {
                    Image(systemName: "wifi.slash")
                        .foregroundStyle(palette.secondaryAccent)
                    Text("Offline — Smart Offline reflections active")
                        .font(SanctuaryFont.roundedCaption(12))
                        .foregroundStyle(palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(palette.elevatedSurface.opacity(palette.isDark ? 0.65 : 0.9), in: Capsule())
                .overlay(Capsule().strokeBorder(palette.border, lineWidth: 1))
            }
            actionsRow
        }
        .padding(18)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card, tint: palette.primaryAccent.opacity(palette.isDark ? 0.14 : 0.09))
        .sheet(
            isPresented: $showAIConsent,
            onDismiss: {
                if !aiProxy.hasCloudAIConsent {
                    pendingCloudReflect = false
                }
            },
            content: {
                AIConsentSheet()
            }
        )
        .onChange(of: aiProxy.hasCloudAIConsent) { _, granted in
            if granted && pendingCloudReflect {
                pendingCloudReflect = false
                Task { await runReflection() }
            } else if !granted {
                pendingCloudReflect = false
            }
        }
        .onAppear {
            loadPersistedReflection()
        }
    }

    private var headerRow: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(palette.primaryAccent.opacity(0.15))
                    .frame(width: 34, height: 34)
                Image(systemName: "sparkles")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(palette.primaryAccent)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("AI Weekly Reflection")
                    .font(SanctuaryFont.serifTitle(18))
                    .foregroundStyle(palette.textPrimary)
                Text(entries.isEmpty ? "Based on your current mood" : "Based on your recent check-ins")
                    .font(SanctuaryFont.roundedCaption(11))
                    .foregroundStyle(palette.textSecondary)
            }

            Spacer(minLength: 4)

            Button {
                HapticsManager.shared.playLightImpact()
                pendingCloudReflect = false
                showAIConsent = true
            } label: {
                Label("Privacy", systemImage: "lock.shield")
                    .font(SanctuaryFont.roundedCaption(11))
                    .foregroundStyle(palette.primaryAccent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(palette.primaryAccent.opacity(0.12), in: Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private var reflectionBody: some View {
        if let saved = savedReflection {
            VStack(alignment: .leading, spacing: 10) {
                Text(saved.reflection)
                    .font(SanctuaryFont.roundedBody(14))
                    .foregroundStyle(palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .lineSpacing(3)

                HStack(spacing: 8) {
                    if let focus = saved.suggestedFocus, !focus.isEmpty {
                        Label(focus, systemImage: "leaf.fill")
                            .font(SanctuaryFont.roundedCaption(11))
                            .foregroundStyle(palette.secondaryAccent)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(palette.secondaryAccent.opacity(0.13), in: Capsule())
                    }

                    Spacer(minLength: 4)

                    Label(
                        saved.isAIGenerated ? "Cloud AI" : "Smart Offline",
                        systemImage: saved.isAIGenerated ? "sparkles" : "cpu"
                    )
                    .font(SanctuaryFont.roundedCaption(10))
                    .foregroundStyle(palette.textSecondary)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.elevatedSurface.opacity(palette.isDark ? 0.56 : 0.78), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(palette.border, lineWidth: 1))
        } else {
            Text("Summarize themes from your recent check-ins and get a mindful focus for your next practice.")
                .font(SanctuaryFont.roundedBody(13))
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var actionsRow: some View {
        let fg: Color = palette.isDark ? .black : .white

        return HStack(spacing: 10) {
            Button {
                Task { await runReflection() }
            } label: {
                HStack(spacing: 8) {
                    if isReflecting {
                        ProgressView()
                            .tint(fg)
                        Text("Reflecting...")
                    } else {
                        Image(systemName: "sparkles")
                        Text("Reflect on Week")
                    }
                }
                .font(SanctuaryFont.roundedTitle(14))
                .foregroundStyle(fg)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(palette.primaryAccent, in: Capsule())
            }
            .disabled(isReflecting)
            .buttonStyle(.tactile)

            if !aiProxy.hasCloudAIConsent {
                Button {
                    HapticsManager.shared.playLightImpact()
                    pendingCloudReflect = true
                    showAIConsent = true
                } label: {
                    Label("Cloud AI", systemImage: "cloud")
                        .font(SanctuaryFont.roundedTitle(13))
                        .foregroundStyle(palette.primaryAccent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(palette.elevatedSurface.opacity(palette.isDark ? 0.65 : 0.85), in: Capsule())
                        .overlay(Capsule().strokeBorder(palette.border, lineWidth: 1))
                }
                .buttonStyle(.tactile)
            }
        }
    }

    private func runReflection() async {
        guard !isReflecting else { return }
        isReflecting = true
        HapticsManager.shared.playLightImpact()

        let localeCode = AppLocale.languageCode
        let result = await aiProxy.reflectOnJournal(
            entries: Array(entries.prefix(7)),
            localeCode: localeCode
        )
        let summary = PersistedWeeklyReflection(
            reflection: result.reflection,
            suggestedFocus: result.suggestedFocus,
            isAIGenerated: result.isAIGenerated,
            updatedAt: Date()
        )
        let anim: Animation? = reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.8)
        withAnimation(anim) {
            savedReflection = summary
        }
        persistReflection(summary)
        isReflecting = false
        HapticsManager.shared.playSuccess()
    }

    private func loadPersistedReflection() {
        if let data = UserDefaults.standard.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode(PersistedWeeklyReflection.self, from: data) {
            savedReflection = decoded
        } else if let latest = latestEntryModel?.aiReflection, !latest.isEmpty {
            savedReflection = PersistedWeeklyReflection(
                reflection: latest,
                suggestedFocus: nil,
                isAIGenerated: false,
                updatedAt: latestEntryModel?.date ?? Date()
            )
        }
    }

    private func persistReflection(_ summary: PersistedWeeklyReflection) {
        if let data = try? JSONEncoder().encode(summary) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
        if let latestEntryModel {
            latestEntryModel.aiReflection = summary.reflection
            try? modelContext.save()
        }
    }
}
