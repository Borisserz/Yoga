internal import SwiftUI
import SwiftData

private struct PersistedWeeklyReflection: Codable, Equatable {
    let reflection: String
    let suggestedFocus: String?
    let isAIGenerated: Bool
    let updatedAt: Date
}

/// Clean native weekly reflection card for `JournalView` (zero nested borders).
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
                Label(LocalizedStringKey(noticeKey), systemImage: "info.circle")
                    .font(.footnote)
                    .foregroundStyle(palette.textSecondary)
            }

            if !networkMonitor.isConnected {
                Label("Offline — Smart Offline reflections active", systemImage: "wifi.slash")
                    .font(.footnote)
                    .foregroundStyle(palette.textSecondary)
            }

            actionsRow
        }
        .padding(16)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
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
            VStack(alignment: .leading, spacing: 2) {
                Text("AI Weekly Reflection")
                    .font(.headline)
                    .foregroundStyle(palette.textPrimary)
                Text(entries.isEmpty ? "Based on your current mood" : "Based on your recent check-ins")
                    .font(.footnote)
                    .foregroundStyle(palette.textSecondary)
            }

            Spacer(minLength: 4)

            Button {
                HapticsManager.shared.playLightImpact()
                pendingCloudReflect = false
                showAIConsent = true
            } label: {
                Label("Privacy", systemImage: "lock.shield")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(palette.primaryAccent)
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private var reflectionBody: some View {
        if let saved = savedReflection {
            Divider().overlay(palette.border)

            VStack(alignment: .leading, spacing: 10) {
                Text(saved.reflection)
                    .font(.subheadline)
                    .foregroundStyle(palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .lineSpacing(3)

                HStack(spacing: 8) {
                    if let focus = saved.suggestedFocus, !focus.isEmpty {
                        Label(focus, systemImage: "leaf.fill")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(palette.primaryAccent)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(palette.accentSurface, in: Capsule())
                    }

                    Spacer(minLength: 4)

                    Label(
                        saved.isAIGenerated ? "Cloud AI" : "Smart Offline",
                        systemImage: saved.isAIGenerated ? "sparkles" : "cpu"
                    )
                    .font(.caption)
                    .foregroundStyle(palette.textSecondary)
                }
            }
        } else {
            Text("Summarize themes from your recent check-ins and get a mindful focus for your next practice.")
                .font(.subheadline)
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var actionsRow: some View {
        HStack(spacing: 10) {
            Button {
                Task { await runReflection() }
            } label: {
                HStack(spacing: 8) {
                    if isReflecting {
                        ProgressView()
                            .tint(palette.onPrimaryAccent)
                        Text("Reflecting...")
                    } else {
                        Image(systemName: "sparkles")
                        Text("Reflect on Week")
                    }
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(palette.onPrimaryAccent)
                .lineLimit(1)
                .minimumScaleFactor(0.82)
                .frame(maxWidth: .infinity, minHeight: 44)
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
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.primaryAccent)
                        .lineLimit(1)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .background(palette.accentSurface, in: Capsule())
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
        let anim = SanctuaryMotion.resolved(SanctuaryMotion.smooth, reduceMotion: reduceMotion)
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
