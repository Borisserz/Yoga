internal import SwiftUI
import SwiftData

private struct ShareableAchievement: Identifiable { let id: String }

struct MoreTabView: View {
    @Environment(AppState.self) private var app
    @Environment(AuthManager.self) private var authManager
    @Environment(ThemeManager.self) private var themeManager
    @Environment(YogaAudioEngine.self) private var audioEngine
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var shareAchievement: ShareableAchievement?
    @State private var animateBackground = false
    @State private var showEditProfile = false
    @State private var pulseAvatar = false
    @State private var showStreakDetail = false
    @State private var showAIDetail = false
    @State private var showMinutesDetail = false
    @State private var showAudioMixer = false
    @State private var showResetConfirmation = false
    @State private var showResetSuccess = false
    @State private var resetOutcome: YogaCloudDeletionResult = .unavailable
    @State private var isResetting = false
    private static let supportURL = URL(string: "https://borisserz.github.io/workouttracker-privacy/Support%20-%20Yoga.html")
    private static let privacyPolicyURL = URL(string: "https://borisserz.github.io/workouttracker-privacy/Privacy%20Policy%20-%20Yoga.html")
    init() {}
    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        NavigationStack {
            profileContent(palette: palette)
                .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
                .navigationTitle("Profile")
                .alert("Delete Yoga data?", isPresented: $showResetConfirmation) {
                    Button("Cancel", role: .cancel) {}
                    Button("Delete", role: .destructive) { isResetting = true; Task { await deleteYogaData() } }
                } message: {
                    Text(L("delete.yoga_data.message"))
                }
                .alert("Yoga data deletion", isPresented: $showResetSuccess) { Button("OK", role: .cancel) {} } message: {
                    Text(resetOutcome.localizedMessage)
                }
                .onAppear {
                    animateBackground = !reduceMotion
                    if !reduceMotion { withAnimation(.easeInOut(duration: 2).repeatForever(autoreverses: true)) { pulseAvatar = true } }
                }
                .onDisappear { animateBackground = false }
        }
        .sheet(item: $shareAchievement) { item in AchievementShareSheet(achievementKey: item.id) }
        .sheet(isPresented: $showEditProfile) { EditProfileSheet(app: app) }
        .sheet(isPresented: $showStreakDetail) { StreakDetailView() }
        .sheet(isPresented: $showAIDetail) { AIDetailView() }
        .sheet(isPresented: $showMinutesDetail) { MinutesStatsDetailView() }
        .sheet(isPresented: $showAudioMixer) { AudioMixerSheet() }
    }
    private func profileContent(palette: SanctuaryPalette) -> some View {
        ZStack {
            SanctuaryBackdropView(animate: animateBackground)
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    ProfileIdentityCard(app: app, pulseAvatar: pulseAvatar, palette: palette) { showEditProfile = true }
                    ProfileAppearanceCard(palette: palette)
                    audioMixerRow(palette: palette)
                    ProfileSanctuaryVaultCard(totalXP: app.totalXP, earnedCount: app.earnedAchievements.count, palette: palette)
                    ProfileWeeklyStreakCard(app: app, palette: palette) { showStreakDetail = true }
                    ProfileStatsGridView(
                        app: app,
                        onTapMinutes: { showMinutesDetail = true },
                        onTapAI: { showAIDetail = true },
                        onTapStreak: { showStreakDetail = true }
                    )
                    ProfileLeaderboardRow(palette: palette)
                    ProfileAchievementsCarouselView(earnedAchievements: app.earnedAchievements) { achievementId in
                        HapticsManager.shared.playLightImpact()
                        shareAchievement = ShareableAchievement(id: achievementId)
                    }
                    ProfileSettingsLegalSection(supportURL: Self.supportURL, privacyPolicyURL: Self.privacyPolicyURL, palette: palette)
                    ProfileEcosystemAppsCard(palette: palette)
                    deleteDataButton(palette: palette)
                }
                .padding(.horizontal, 16).padding(.vertical, 12)
            }
        }
    }

    private func audioMixerRow(palette: SanctuaryPalette) -> some View {
        let status = audioEngine.settings.isMuted ? L("Muted") : L(audioEngine.settings.selectedSoundscape.titleKey)
        return Button { HapticsManager.shared.playLightImpact(); showAudioMixer = true } label: {
            HStack(spacing: 14) {
                Circle().fill(palette.primaryAccent.opacity(0.14)).frame(width: 34, height: 34)
                    .overlay(Image(systemName: "slider.horizontal.3").font(.system(size: 14, weight: .semibold)).foregroundStyle(palette.primaryAccent))
                Text("Sound & Audio Mixer").font(SanctuaryFont.roundedTitle(15)).foregroundStyle(palette.textPrimary)
                    .lineLimit(1).minimumScaleFactor(0.8)
                Spacer()
                Text(status).font(SanctuaryFont.roundedCaption(12)).foregroundStyle(palette.textSecondary)
                    .lineLimit(1).minimumScaleFactor(0.78)
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold)).foregroundStyle(palette.textSecondary)
            }
            .padding(16).contentShape(Rectangle()).sanctuaryCard(cornerRadius: SanctuaryRadius.card)
        }.buttonStyle(.tactile)
    }

    private func deleteDataButton(palette: SanctuaryPalette) -> some View {
        let destructiveTint = palette.isDark ? Color(hex: 0xF0785A) : Color(hex: 0xB8432A)
        return Button(role: .destructive) { HapticsManager.shared.playWarning(); showResetConfirmation = true } label: {
            Text("Delete my Yoga data").font(SanctuaryFont.roundedTitle(15)).foregroundStyle(destructiveTint)
                .frame(maxWidth: .infinity).padding(.vertical, 16)
                .background(destructiveTint.opacity(palette.isDark ? 0.14 : 0.10), in: Capsule())
                .overlay(Capsule().strokeBorder(destructiveTint.opacity(0.28), lineWidth: 1.2))
        }.buttonStyle(.tactile).disabled(isResetting).padding(.top, 6)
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

private struct ProfileAppearanceCard: View {
    @Environment(ThemeManager.self) private var themeManager
    let palette: SanctuaryPalette

    var body: some View {
        @Bindable var theme = themeManager
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                ZStack {
                    Circle().fill(palette.primaryAccent.opacity(0.14)).frame(width: 32, height: 32)
                    Image(systemName: "circle.lefthalf.filled").font(.system(size: 15, weight: .semibold)).foregroundStyle(palette.primaryAccent)
                }
                Text("Appearance").font(SanctuaryFont.roundedTitle(15)).foregroundStyle(palette.textPrimary)
                Spacer()
                Text(L(theme.appearanceMode.titleKey)).font(SanctuaryFont.roundedCaption(12)).foregroundStyle(palette.textSecondary)
            }
            Picker("Appearance", selection: $theme.appearanceMode) {
                ForEach(ThemeAppearanceMode.allCases) { mode in Text(L(mode.titleKey)).tag(mode) }
            }
            .pickerStyle(.segmented)
        }
        .padding(16)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }
}

private struct ProfileSanctuaryVaultCard: View {
    let totalXP: Int
    let earnedCount: Int
    let palette: SanctuaryPalette

    var body: some View {
        let stage = SanctuaryStage.stage(forXP: totalXP)
        let nextStageSubtitle = stage.nextStage.map { next in
            L("%lld XP to %@", max(0, next.minimumXP - totalXP), next.title)
        } ?? L("Maximum stage reached")

        VStack(spacing: 0) {
            NavigationLink { SanctuaryView() } label: {
                HStack(spacing: 14) {
                    if BundledAssetRegistry.hasImage(named: stage.assetName) {
                        SanctuaryArtworkPortal(assetName: stage.assetName, size: 48, shape: .rounded(14), borderWidth: 1.0, shadowRadius: 4)
                    } else {
                        ZStack {
                            Circle().fill(palette.primaryAccent.opacity(0.15)).frame(width: 48, height: 48)
                            Image(systemName: stage.symbolName).font(.system(size: 20, weight: .semibold)).foregroundStyle(palette.primaryAccent)
                        }
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Living Sanctuary").font(SanctuaryFont.serifTitle(17)).foregroundStyle(palette.textPrimary)
                            .lineLimit(1).minimumScaleFactor(0.82)
                        Text("\(stage.title) • \(nextStageSubtitle)").font(SanctuaryFont.roundedBody(12)).foregroundStyle(palette.textSecondary)
                            .lineLimit(1).minimumScaleFactor(0.78)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(palette.textSecondary)
                }
                .padding(16).contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Divider().overlay(palette.border)

            NavigationLink { TrophyVaultView() } label: {
                HStack(spacing: 14) {
                    ZStack {
                        Circle().fill(palette.secondaryAccent.opacity(0.16)).frame(width: 48, height: 48)
                        Image(systemName: "trophy.fill").font(.system(size: 20, weight: .bold)).foregroundStyle(palette.secondaryAccent)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text("3D Trophy Vault").font(SanctuaryFont.serifTitle(17)).foregroundStyle(palette.textPrimary)
                        Text("Explore Vault").font(SanctuaryFont.roundedBody(12)).foregroundStyle(palette.textSecondary)
                    }
                    Spacer()
                    Text("\(earnedCount) / \(AchievementDefinition.allAchievements.count)")
                        .font(SanctuaryFont.roundedCaption(12).monospacedDigit()).foregroundStyle(palette.primaryAccent)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(palette.primaryAccent.opacity(0.14), in: Capsule())
                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(palette.textSecondary)
                }
                .padding(16).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }
}

private struct ProfileLeaderboardRow: View {
    let palette: SanctuaryPalette

    var body: some View {
        NavigationLink { LeaderboardView() } label: {
            HStack(spacing: 16) {
                ZStack {
                    Circle().fill(palette.secondaryAccent.opacity(0.16)).frame(width: 46, height: 46)
                    Image(systemName: "trophy.fill").font(.system(size: 18)).foregroundStyle(palette.secondaryAccent)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("Leaderboard & Challenges").font(SanctuaryFont.roundedTitle(15)).foregroundStyle(palette.textPrimary)
                    Text("Compete with yogis worldwide").font(SanctuaryFont.roundedBody(12)).foregroundStyle(palette.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(palette.textSecondary)
            }
            .padding(16).sanctuaryCard(cornerRadius: SanctuaryRadius.card)
        }
        .buttonStyle(.plain)
    }
}

private struct ProfileSettingsLegalSection: View {
    @Environment(AppState.self) private var app
    @Environment(AIProxyService.self) private var aiProxy
    @State private var languageManager = AppLanguageManager.shared
    @State private var showAIConsent = false
    let supportURL: URL?
    let privacyPolicyURL: URL?
    let palette: SanctuaryPalette

    var body: some View {
        VStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 0) {
                NavigationLink { NotificationSettingsView() } label: {
                    ProfileLinkRow(icon: "bell.fill", color: palette.primaryAccent, trailingIcon: "chevron.right", title: "Notifications", palette: palette)
                }
                .buttonStyle(.plain)
                Divider().overlay(palette.border)
                NavigationLink { HealthSettingsView() } label: {
                    ProfileLinkRow(icon: "heart.text.square.fill", color: palette.accessibleTerracotta, trailingIcon: "chevron.right", title: "Apple Health", palette: palette)
                }
                .buttonStyle(.plain)
                Divider().overlay(palette.border)
                Button {
                    HapticsManager.shared.playLightImpact()
                    showAIConsent = true
                } label: {
                    HStack(spacing: 16) {
                        ZStack {
                            Circle().fill(palette.primaryAccent.opacity(0.14)).frame(width: 32, height: 32)
                            Image(systemName: "sparkles").font(.system(size: 14, weight: .semibold)).foregroundStyle(palette.primaryAccent)
                        }
                        Text("Cloud AI Privacy").font(SanctuaryFont.roundedTitle(15)).foregroundStyle(palette.textPrimary)
                            .lineLimit(1).minimumScaleFactor(0.82)
                        Spacer()
                        Text(LocalizedStringKey(aiProxy.hasCloudAIConsent ? "Cloud AI" : "Offline Only"))
                            .font(SanctuaryFont.roundedCaption(12))
                            .foregroundStyle(palette.textSecondary)
                            .lineLimit(1).minimumScaleFactor(0.78)
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold)).foregroundStyle(palette.textSecondary)
                    }
                    .padding(16)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Divider().overlay(palette.border)
                Button {
                    HapticsManager.shared.playLightImpact()
                    app.popTodayToRoot()
                    app.selectedTab = 0
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(350))
                        YogaSpotlightTourManager.shared.restartTour()
                    }
                } label: {
                    ProfileLinkRow(icon: "sparkles.rectangle.stack", color: palette.secondaryAccent, trailingIcon: "chevron.right", title: "Replay App Tour", palette: palette)
                }
                .buttonStyle(.plain)
                Divider().overlay(palette.border)
                HStack(spacing: 16) {
                    ZStack {
                        Circle().fill(palette.calmIndigo.opacity(0.14)).frame(width: 32, height: 32)
                        Image(systemName: "globe").font(.system(size: 14, weight: .semibold)).foregroundStyle(palette.calmIndigo)
                    }
                    Text(LocalizedStringKey("Language")).font(SanctuaryFont.roundedTitle(15)).foregroundStyle(palette.textPrimary)
                    Spacer()
                    Picker("Language", selection: $languageManager.selectedLanguage) {
                        ForEach(AppLanguage.allCases) { language in
                            Text(L(language.titleKey)).tag(language)
                        }
                    }
                    .labelsHidden()
                    .tint(palette.primaryAccent)
                    .onChange(of: languageManager.selectedLanguage) { _, _ in
                        app.refreshReminders()
                        app.syncWidgetSnapshot()
                    }
                }
                .padding(16)
            }
            .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
            .sheet(isPresented: $showAIConsent) {
                AIConsentSheet()
            }

            VStack(alignment: .leading, spacing: 0) {
                if let reviewURL = AppReviewManager.writeReviewURL {
                    Link(destination: reviewURL) {
                        ProfileLinkRow(icon: "star.fill", color: palette.accentGold,
                                       trailingIcon: "arrow.up.right.square.fill", title: "Rate Yoga Coach", palette: palette)
                    }
                    Divider().overlay(palette.border)
                }
                if let supportURL {
                    Link(destination: supportURL) {
                        ProfileLinkRow(icon: "questionmark.circle.fill", color: palette.textSecondary,
                                       trailingIcon: "arrow.up.right.square.fill", title: "Support", palette: palette)
                    }
                    Divider().overlay(palette.border)
                }
                if let privacyPolicyURL {
                    Link(destination: privacyPolicyURL) {
                        ProfileLinkRow(icon: "lock.fill", color: palette.textSecondary,
                                       trailingIcon: "arrow.up.right.square.fill", title: "Privacy Policy", palette: palette)
                    }
                }
            }
            .sanctuaryCard(cornerRadius: SanctuaryRadius.card)

            Text(L("wellness.disclaimer.short"))
                .font(SanctuaryFont.roundedBody(11))
                .foregroundStyle(palette.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)
        }
    }
}

private struct ProfileIdentityCard: View {
    let app: AppState
    let pulseAvatar: Bool
    let palette: SanctuaryPalette
    let onEdit: () -> Void
    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle().fill(LinearGradient(colors: [palette.primaryAccent.opacity(0.24), palette.secondaryAccent.opacity(0.14)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 72, height: 72).scaleEffect(pulseAvatar ? 1.06 : 0.98)
                Circle()
                    .strokeBorder(LinearGradient(colors: [palette.primaryAccent, palette.secondaryAccent],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 2)
                    .frame(width: 72, height: 72)
                avatarView
            }.shadow(color: palette.primaryAccent.opacity(0.28), radius: 10)
            VStack(alignment: .leading, spacing: 6) {
                Text(app.displayName).font(SanctuaryFont.serifTitle(22)).foregroundStyle(palette.textPrimary)
                HStack(spacing: 5) {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 10))
                    Text("All Features Available").font(SanctuaryFont.roundedCaption(10))
                        .lineLimit(1).minimumScaleFactor(0.78)
                }
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(palette.primaryAccent.opacity(0.14), in: Capsule()).foregroundStyle(palette.primaryAccent)
            }
            Spacer()
            Button { HapticsManager.shared.playLightImpact(); onEdit() } label: {
                HStack(spacing: 4) { Image(systemName: "pencil").font(.system(size: 11, weight: .bold)); Text("Edit").font(SanctuaryFont.roundedCaption(11)) }
                    .foregroundStyle(palette.primaryAccent).padding(.horizontal, 12).padding(.vertical, 7)
                    .background(palette.primaryAccent.opacity(0.12), in: Capsule())
                    .overlay(Capsule().strokeBorder(palette.primaryAccent.opacity(0.28), lineWidth: 1))
            }.buttonStyle(.tactile)
        }
        .padding(20).sanctuaryGlass(cornerRadius: 28)
    }
    @ViewBuilder private var avatarView: some View {
        if let uiImage = app.avatarImage {
            Image(uiImage: uiImage).resizable().scaledToFill().frame(width: 68, height: 68).clipShape(Circle())
        } else {
            let preset = avatarPresets[safe: app.avatarPresetIndex] ?? avatarPresets[0]
            ZStack {
                Circle().fill(LinearGradient(colors: preset.gradient, startPoint: .topLeading, endPoint: .bottomTrailing)).frame(width: 68, height: 68)
                Image(systemName: preset.iconName).font(.system(size: 28)).foregroundStyle(.white)
            }
        }
    }
}

private struct ProfileWeeklyStreakCard: View {
    let app: AppState; let palette: SanctuaryPalette; let onTap: () -> Void
    var body: some View {
        Button { HapticsManager.shared.playLightImpact(); onTap() } label: {
            VStack(spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("WEEKLY CONSISTENCY").font(SanctuaryFont.roundedCaption(10)).foregroundStyle(palette.textSecondary).tracking(1.4)
                        HStack(spacing: 6) {
                            Image(systemName: "flame.fill").font(.system(size: 16)).foregroundStyle(palette.secondaryAccent)
                            Text(L("%lld Day Streak", app.streakDays)).font(SanctuaryFont.roundedTitle(16)).foregroundStyle(palette.textPrimary)
                        }
                    }
                    Spacer()
                    Text(L("%lld / %lld days", app.sessionsThisWeek, app.weeklyTargetDays))
                        .font(SanctuaryFont.roundedCaption(12).monospacedDigit()).foregroundStyle(palette.primaryAccent)
                        .padding(.horizontal, 10).padding(.vertical, 5).background(palette.primaryAccent.opacity(0.14), in: Capsule())
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(palette.border).frame(height: 8)
                        Capsule().fill(LinearGradient(colors: [palette.primaryAccent, palette.secondaryAccent], startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(8, geo.size.width * CGFloat(app.weeklyGoalProgress)), height: 8)
                    }
                }.frame(height: 8)
                HStack(spacing: 8) {
                    ForEach(app.weeklyActivity, id: \.label) { day in
                        VStack(spacing: 6) {
                            Text(day.label).font(SanctuaryFont.roundedCaption(10)).foregroundStyle(palette.textSecondary)
                            ZStack {
                                Circle().fill(day.minutes > 0 ? palette.primaryAccent.opacity(0.18) : palette.elevatedSurface).frame(width: 28, height: 28)
                                    .overlay(Circle().strokeBorder(day.minutes > 0 ? palette.primaryAccent.opacity(0.5) : palette.border, lineWidth: 1))
                                if day.minutes > 0 {
                                    Image(systemName: "checkmark").font(.system(size: 10, weight: .black)).foregroundStyle(palette.primaryAccent)
                                } else { Circle().fill(palette.border).frame(width: 4, height: 4) }
                            }
                        }.frame(maxWidth: .infinity)
                    }
                }.padding(.top, 4)
            }.padding(20).sanctuaryCard(cornerRadius: SanctuaryRadius.card).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}

private struct ProfileLinkRow: View {
    let icon: String; let color: Color; let trailingIcon: String; let title: String; let palette: SanctuaryPalette
    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle().fill(color == palette.textSecondary ? palette.elevatedSurface : color.opacity(0.14)).frame(width: 32, height: 32)
                Image(systemName: icon).font(.system(size: 14, weight: .semibold)).foregroundStyle(color)
            }
            Text(LocalizedStringKey(title)).font(SanctuaryFont.roundedTitle(15)).foregroundStyle(palette.textPrimary)
            Spacer()
            Image(systemName: trailingIcon).font(.system(size: 11, weight: .bold)).foregroundStyle(palette.textSecondary)
        }.padding(16).contentShape(Rectangle())
    }
}
