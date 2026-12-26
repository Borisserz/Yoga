internal import SwiftUI
import SwiftData

private enum ProfileSheet: Identifiable {
    case editProfile
    case streakDetail
    case aiDetail
    case minutesDetail
    case audioMixer
    case aiConsent
    case shareAchievement(String)

    var id: String {
        switch self {
        case .editProfile: return "editProfile"
        case .streakDetail: return "streakDetail"
        case .aiDetail: return "aiDetail"
        case .minutesDetail: return "minutesDetail"
        case .audioMixer: return "audioMixer"
        case .aiConsent: return "aiConsent"
        case .shareAchievement(let key): return "share-\(key)"
        }
    }
}

/// 100% Native iOS Inset-Grouped Profile & Settings list (replaces 10-card mosaic and 18-dot carousel).
struct MoreTabView: View {
    @Environment(AppState.self) private var app
    @Environment(AuthManager.self) private var authManager
    @Environment(ThemeManager.self) private var themeManager
    @Environment(YogaAudioEngine.self) private var audioEngine
    @Environment(AIProxyService.self) private var aiProxy
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openURL) private var openURL

    @State private var languageManager = AppLanguageManager.shared
    @State private var activeSheet: ProfileSheet?
    @State private var showResetConfirmation = false
    @State private var showResetSuccess = false
    @State private var resetOutcome: YogaCloudDeletionResult = .unavailable
    @State private var isResetting = false

    private static let supportURL = URL(string: "https://borisserz.github.io/workouttracker-privacy/Support%20-%20Yoga.html")
    private static let privacyPolicyURL = URL(string: "https://borisserz.github.io/workouttracker-privacy/Privacy%20Policy%20-%20Yoga.html")

    init() {}

    var body: some View {
        @Bindable var theme = themeManager
        let palette = themeManager.palette(for: colorScheme)
        let stage = SanctuaryStage.stage(forXP: app.totalXP)

        NavigationStack {
            List {
                Section {
                    ProfileIdentityRow(app: app, palette: palette) {
                        activeSheet = .editProfile
                    }
                }

                Section("Appearance") {
                    Picker("Appearance", selection: $theme.appearanceMode) {
                        ForEach(ThemeAppearanceMode.allCases) { mode in
                            Text(L(mode.titleKey)).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .sensoryFeedback(.selection, trigger: theme.appearanceMode)
                    .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))

                    Button {
                        HapticsManager.shared.playLightImpact()
                        activeSheet = .audioMixer
                    } label: {
                        LabeledContent {
                            Text(audioEngine.settings.isMuted ? L("Muted") : L(audioEngine.settings.selectedSoundscape.titleKey))
                                .foregroundStyle(palette.textSecondary)
                        } label: {
                            Label("Sound & Audio Mixer", systemImage: "slider.horizontal.3")
                        }
                    }
                    .foregroundStyle(palette.textPrimary)
                }

                Section("Sanctuary") {
                    NavigationLink {
                        SanctuaryView()
                    } label: {
                        LabeledContent {
                            Text(L("%lld XP", app.totalXP))
                                .font(.system(.subheadline, design: .rounded).weight(.medium).monospacedDigit())
                                .foregroundStyle(palette.textSecondary)
                        } label: {
                            Label(stage.title, systemImage: stage.symbolName)
                        }
                    }

                    NavigationLink {
                        TrophyVaultView()
                    } label: {
                        LabeledContent {
                            Text("\(app.earnedAchievements.count) / \(AchievementDefinition.allAchievements.count)")
                                .font(.system(.subheadline, design: .rounded).weight(.medium).monospacedDigit())
                                .foregroundStyle(palette.textSecondary)
                        } label: {
                            Label("Trophy Vault", systemImage: "trophy")
                        }
                    }

                    NavigationLink {
                        LeaderboardView()
                    } label: {
                        Label("Leaderboard & Challenges", systemImage: "chart.line.uptrend.xyaxis")
                    }

                    Button {
                        activeSheet = .minutesDetail
                    } label: {
                        LabeledContent {
                            Text(L("%lld min", app.completedMinutes))
                                .font(.system(.subheadline, design: .rounded).weight(.medium).monospacedDigit())
                                .foregroundStyle(palette.textSecondary)
                        } label: {
                            Label("Total Practice", systemImage: "clock")
                        }
                    }
                    .foregroundStyle(palette.textPrimary)

                    Button {
                        activeSheet = .streakDetail
                    } label: {
                        LabeledContent {
                            Text(L("%lld days", app.streakDays))
                                .font(.system(.subheadline, design: .rounded).weight(.medium).monospacedDigit())
                                .foregroundStyle(palette.textSecondary)
                        } label: {
                            Label("Consistency", systemImage: "flame")
                        }
                    }
                    .foregroundStyle(palette.textPrimary)

                    Button {
                        activeSheet = .aiDetail
                    } label: {
                        LabeledContent {
                            Text(app.lastSessionScore > 0 ? L("score.percent", app.lastSessionScore) : "—")
                                .font(.system(.subheadline, design: .rounded).weight(.medium).monospacedDigit())
                                .foregroundStyle(palette.textSecondary)
                        } label: {
                            Label("Last AI Accuracy", systemImage: "camera.viewfinder")
                        }
                    }
                    .foregroundStyle(palette.textPrimary)
                }

                Section {
                    NavigationLink {
                        NotificationSettingsView()
                    } label: {
                        Label("Notifications", systemImage: "bell")
                    }

                    NavigationLink {
                        HealthSettingsView()
                    } label: {
                        Label("Apple Health", systemImage: "heart.text.square")
                    }

                    Button {
                        HapticsManager.shared.playLightImpact()
                        activeSheet = .aiConsent
                    } label: {
                        LabeledContent {
                            Text(LocalizedStringKey(aiProxy.hasCloudAIConsent ? "Cloud AI" : "Offline Only"))
                                .foregroundStyle(palette.textSecondary)
                        } label: {
                            Label("Cloud AI Privacy", systemImage: "lock.shield")
                        }
                    }
                    .foregroundStyle(palette.textPrimary)

                    Picker(selection: $languageManager.selectedLanguage) {
                        ForEach(AppLanguage.allCases) { language in
                            Text(L(language.titleKey)).tag(language)
                        }
                    } label: {
                        Label("Language", systemImage: "globe")
                    }
                    .onChange(of: languageManager.selectedLanguage) { _, _ in
                        app.refreshReminders()
                        app.syncWidgetSnapshot()
                    }

                    Button {
                        HapticsManager.shared.playLightImpact()
                        app.popTodayToRoot()
                        app.selectedTab = 0
                        Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(350))
                            YogaSpotlightTourManager.shared.restartTour()
                        }
                    } label: {
                        Label("Replay App Tour", systemImage: "sparkles.rectangle.stack")
                    }
                    .foregroundStyle(palette.textPrimary)
                }

                Section {
                    if let reviewURL = AppReviewManager.writeReviewURL {
                        Link(destination: reviewURL) {
                            Label("Rate Yoga Coach", systemImage: "star")
                        }
                    }
                    if let supportURL = Self.supportURL {
                        Link(destination: supportURL) {
                            Label("Support", systemImage: "questionmark.circle")
                        }
                    }
                    if let privacyPolicyURL = Self.privacyPolicyURL {
                        Link(destination: privacyPolicyURL) {
                            Label("Privacy Policy", systemImage: "hand.raised")
                        }
                    }
                } footer: {
                    Text(L("wellness.disclaimer.short"))
                }

                Section("More Apps by Boris") {
                    ForEach(EcosystemAppsCatalog.apps) { item in
                        Button {
                            HapticsManager.shared.playLightImpact()
                            openURL(item.appStoreURL)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: item.iconSymbol)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(palette.primaryAccent)
                                    .frame(width: 24)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(verbatim: item.name)
                                        .font(.body)
                                        .foregroundStyle(palette.textPrimary)
                                    Text(L(item.taglineKey))
                                        .font(.footnote)
                                        .foregroundStyle(palette.textSecondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Image(systemName: "arrow.up.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(palette.textTertiary)
                            }
                        }
                    }
                }

                Section {
                    Button("Delete my Yoga data", role: .destructive) {
                        HapticsManager.shared.playWarning()
                        showResetConfirmation = true
                    }
                    .disabled(isResetting)
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(palette.background.ignoresSafeArea())
            .tint(palette.primaryAccent)
            .navigationTitle("Profile")
            .navigationBarTitleDisplayMode(.large)
            .alert("Delete Yoga data?", isPresented: $showResetConfirmation) {
                Button("Cancel", role: .cancel) {}
                Button("Delete", role: .destructive) {
                    isResetting = true
                    Task { await deleteYogaData() }
                }
            } message: {
                Text(L("delete.yoga_data.message"))
            }
            .alert("Yoga data deletion", isPresented: $showResetSuccess) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(resetOutcome.localizedMessage)
            }
        }
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .editProfile:
                EditProfileSheet(app: app)
            case .streakDetail:
                StreakDetailView()
            case .aiDetail:
                AIDetailView()
            case .minutesDetail:
                MinutesStatsDetailView()
            case .audioMixer:
                AudioMixerSheet()
            case .aiConsent:
                AIConsentSheet()
            case .shareAchievement(let key):
                AchievementShareSheet(achievementKey: key)
            }
        }
    }

    private func deleteYogaData() async {
        let outcome = await FirebaseManager.shared.deleteYogaCloudData()
        resetOutcome = outcome
        if case .failed = outcome {
            isResetting = false
            showResetSuccess = true
            return
        }
        UserDefaults.standard.set(true, forKey: AppState.pendingLocalWipeKey)
        FlexibilitySnapshotStore.shared.deleteAll()
        NotificationManager.shared.clearYogaNotifications()
        LiveActivityManager.shared.endAllIfNeeded()
        AnalyticsManager.shared.resetAnalyticsData()
        await FirebaseManager.shared.clearOfflineFirestoreCache()
        authManager.signOut()
        isResetting = false
        app.reset()
        app.pendingDeletionResult = outcome
    }
}

private struct ProfileIdentityRow: View {
    let app: AppState
    let palette: SanctuaryPalette
    let onEdit: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            avatarView

            VStack(alignment: .leading, spacing: 3) {
                Text(app.displayName)
                    .font(.title3.bold())
                    .foregroundStyle(palette.textPrimary)
                Text("All Features Available")
                    .font(.footnote)
                    .foregroundStyle(palette.textSecondary)
            }

            Spacer(minLength: 8)

            Button("Edit") {
                HapticsManager.shared.playLightImpact()
                onEdit()
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(palette.primaryAccent)
            .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private var avatarView: some View {
        if let uiImage = app.avatarImage {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
                .frame(width: 56, height: 56)
                .clipShape(Circle())
        } else {
            let preset = avatarPresets[safe: app.avatarPresetIndex] ?? avatarPresets[0]
            ZStack {
                Circle()
                    .fill(palette.accentSurface)
                    .frame(width: 56, height: 56)
                Image(systemName: preset.iconName)
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(palette.primaryAccent)
            }
        }
    }
}
