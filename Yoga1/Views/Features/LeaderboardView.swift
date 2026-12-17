internal import SwiftUI

/// Community leaderboard backed by Firestore. Players compete on practice
/// minutes, streak length or total XP; load failures surface as explicit UI states.
struct LeaderboardView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Environment(\.openURL) private var openURL

    private static let hiddenUsersDefaultsKey = "yoga_hidden_leaderboard_users_v1"

    @State private var scope: LeaderboardScope = .minutes
    @State private var entries: [LeaderboardEntry] = []
    @State private var hiddenUserIDs: Set<String> = Set(
        UserDefaults.standard.stringArray(forKey: hiddenUsersDefaultsKey) ?? []
    )
    @State private var isLoading = true
    @State private var fetchStatus: LeaderboardFetchResult.Status = .success
    @State private var selectedAchievement: AchievementDefinition?
    @State private var reloadToken = UUID()
    @Namespace private var scopeNamespace

    private var me: LeaderboardEntry {
        LeaderboardEntry(
            id: app.currentUserId,
            name: app.displayName,
            minutes: app.completedMinutes,
            streak: app.streakDays,
            xp: app.totalXP,
            level: app.level
        )
    }

    private var visibleEntries: [LeaderboardEntry] {
        entries.filter { $0.id == app.currentUserId || !hiddenUserIDs.contains($0.id) }
    }

    private var myRank: Int? {
        visibleEntries.firstIndex { $0.id == app.currentUserId }.map { $0 + 1 }
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let activeForeground: Color = palette.isDark ? .black : .white

        ZStack {
            SanctuaryBackdropView(animate: false)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 24) {
                    scopePicker(palette: palette, activeForeground: activeForeground)
                    ChallengeBanner(scope: scope, leader: visibleEntries.first, palette: palette)
                    achievementsBentoSection(palette: palette)
                    standingsSection(palette: palette)
                }
                .padding()
            }
        }
        .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
        .navigationTitle("Leaderboard")
        .navigationBarTitleDisplayMode(.large)
        .task(id: "\(scope.rawValue)-\(reloadToken)") { await load() }
        .sheet(item: $selectedAchievement) { achievement in
            AchievementDetailSheet(achievement: achievement, isUnlocked: app.earnedAchievements.contains(achievement.id))
        }
    }

    private func scopePicker(palette: SanctuaryPalette, activeForeground: Color) -> some View {
        HStack(spacing: 4) {
            ForEach(LeaderboardScope.allCases) { s in
                let isSelected = (scope == s)
                Button {
                    if reduceMotion {
                        scope = s
                    } else {
                        withAnimation(.spring(response: 0.38, dampingFraction: 0.76)) {
                            scope = s
                        }
                    }
                    HapticsManager.shared.playLightImpact()
                } label: {
                    Text(s.title)
                        .font(SanctuaryFont.roundedCaption(13))
                        .foregroundStyle(isSelected ? activeForeground : palette.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(palette.primaryAccent)
                                    .matchedGeometryEffect(id: "leaderboardScopePill", in: scopeNamespace)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .sanctuaryGlass(cornerRadius: 24, interactive: true)
        .padding(.horizontal, 4)
    }

    private func achievementsBentoSection(palette: SanctuaryPalette) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Achievements Bento Grid")
                .font(SanctuaryFont.roundedTitle(14))
                .foregroundStyle(palette.textSecondary)
                .padding(.horizontal, 4)

            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    achievementBentoCell(forKey: "achievement.first_step", isLarge: false, palette: palette)
                    achievementBentoCell(forKey: "achievement.streak_7", isLarge: true, palette: palette)
                }
                HStack(spacing: 12) {
                    achievementBentoCell(forKey: "achievement.streak_30", isLarge: true, palette: palette)
                    achievementBentoCell(forKey: "achievement.zen", isLarge: false, palette: palette)
                }
                HStack(spacing: 12) {
                    achievementBentoCell(forKey: "achievement.mastery_5", isLarge: true, palette: palette)
                    achievementBentoCell(forKey: "achievement.breath_guru", isLarge: false, palette: palette)
                }
                HStack(spacing: 12) {
                    achievementBentoCell(forKey: "achievement.early_yogi", isLarge: true, palette: palette)
                    achievementBentoCell(forKey: "achievement.journal_entry", isLarge: false, palette: palette)
                }
            }
        }
    }

    private func standingsSection(palette: SanctuaryPalette) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Community Standings")
                .font(SanctuaryFont.roundedTitle(14))
                .foregroundStyle(palette.textSecondary)
                .padding(.horizontal, 4)

            if isLoading {
                FeatureLoadingStateView(label: "Loading leaderboard")
            } else if case .failed = fetchStatus {
                leaderboardErrorState
            } else {
                if case .unavailable = fetchStatus {
                    FeatureStatusBanner(
                        text: "Offline: showing only your standings",
                        systemImage: "wifi.slash",
                        tint: .orange
                    )
                }

                if visibleEntries.isEmpty {
                    FeatureEmptyStateView(
                        systemImage: "person.3",
                        title: "Leaderboard is empty",
                        description: "Finish a practice to appear here. Community standings show up once other players sync.",
                        accent: palette.primaryAccent
                    )
                    .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
                } else {
                    VStack(spacing: 10) {
                        ForEach(Array(visibleEntries.enumerated()), id: \.element.id) { index, entry in
                            let isSelf = (entry.id == app.currentUserId)
                            LeaderboardRow(
                                rank: index + 1,
                                entry: entry,
                                scope: scope,
                                isCurrentUser: isSelf,
                                palette: palette,
                                onHide: isSelf ? nil : { hideUser(entry.id) },
                                onReport: isSelf ? nil : { reportDisplayName(entry) }
                            )
                            .contextMenu {
                                if !isSelf {
                                    Button(role: .destructive) {
                                        hideUser(entry.id)
                                    } label: {
                                        Label(L("Hide User"), systemImage: "eye.slash")
                                    }
                                    Button {
                                        reportDisplayName(entry)
                                    } label: {
                                        Label(L("Report Display Name"), systemImage: "flag")
                                    }
                                }
                            }
                        }
                    }

                    if case .empty = fetchStatus, visibleEntries.count <= 1 {
                        Text("You're first on the board. Keep practicing — the community will catch up.")
                            .font(SanctuaryFont.roundedBody(12))
                            .foregroundStyle(palette.textSecondary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 8)
                    }

                    if let rank = myRank {
                        Text(L("You're ranked #%lld", rank))
                            .font(SanctuaryFont.roundedCaption(12))
                            .foregroundStyle(palette.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 4)
                    }
                }
            }
        }
    }

    private func hideUser(_ userID: String) {
        HapticsManager.shared.playLightImpact()
        hiddenUserIDs.insert(userID)
        UserDefaults.standard.set(Array(hiddenUserIDs).sorted(), forKey: Self.hiddenUsersDefaultsKey)
    }

    private func reportDisplayName(_ entry: LeaderboardEntry) {
        HapticsManager.shared.playLightImpact()
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = "supportworkouttracker@gmail.com"
        components.queryItems = [
            URLQueryItem(name: "subject", value: "Yoga Leaderboard Report"),
            URLQueryItem(name: "body", value: "Reporting display name \"\(entry.name)\" (user ID: \(entry.id)).")
        ]
        if let url = components.url {
            openURL(url)
        }
    }

    private func load() async {
        let requestedScope = scope
        isLoading = true
        let result = await FirebaseManager.shared.fetchLeaderboard(scope: requestedScope, currentUser: me)
        guard !Task.isCancelled, requestedScope == scope else { return }
        entries = result.entries
        fetchStatus = result.status
        isLoading = false
    }

    private var leaderboardErrorState: some View {
        let detail: String? = {
            if case .failed(let message) = fetchStatus { return message }
            return nil
        }()
        return FeatureErrorStateView(
            title: "Couldn't load the leaderboard",
            message: detail,
            retryTitle: "Try Again",
            retryAccessibilityHint: "Retry loading the leaderboard"
        ) {
            HapticsManager.shared.playLightImpact()
            reloadToken = UUID()
        }
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }

    @ViewBuilder
    private func achievementBentoCell(forKey key: String, isLarge: Bool, palette: SanctuaryPalette) -> some View {
        if let def = AchievementDefinition.allAchievements.first(where: { $0.id == key }) {
            let isUnlocked = app.earnedAchievements.contains(key)
            let tint = isUnlocked ? (def.gradient.first ?? palette.primaryAccent).opacity(0.10) : nil

            Button {
                HapticsManager.shared.playLightImpact()
                selectedAchievement = def
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .top) {
                        let imageName = def.id.replacingOccurrences(of: ".", with: "_")
                        if BundledAssetRegistry.hasImage(named: imageName) {
                            SanctuaryArtworkPortal(
                                assetName: imageName,
                                size: 36,
                                shape: .circle,
                                saturation: isUnlocked ? 1 : 0,
                                opacity: isUnlocked ? 1 : 0.45,
                                borderWidth: 1.0,
                                shadowRadius: isUnlocked ? 6 : 2
                            )
                        } else {
                            ZStack {
                                Circle()
                                    .fill(
                                        isUnlocked
                                            ? LinearGradient(colors: def.gradient.map { $0.opacity(0.22) }, startPoint: .top, endPoint: .bottom)
                                            : LinearGradient(colors: [palette.elevatedSurface], startPoint: .top, endPoint: .bottom)
                                    )
                                    .frame(width: 36, height: 36)

                                Image(systemName: def.icon)
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(
                                        isUnlocked
                                            ? LinearGradient(colors: def.gradient, startPoint: .top, endPoint: .bottom)
                                            : LinearGradient(colors: [palette.textSecondary.opacity(0.5)], startPoint: .top, endPoint: .bottom)
                                    )
                            }
                        }

                        Spacer()

                        if !isUnlocked {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 10))
                                .foregroundStyle(palette.textSecondary)
                                .padding(5)
                                .background(palette.elevatedSurface, in: Circle())
                        }
                    }

                    Spacer(minLength: 0)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(def.title)
                            .font(SanctuaryFont.roundedTitle(12))
                            .foregroundStyle(isUnlocked ? palette.textPrimary : palette.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)

                        if isLarge {
                            Text(def.description)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(palette.textSecondary)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(12)
                .frame(minHeight: 108)
                .frame(maxWidth: .infinity, alignment: .leading)
                .sanctuaryCard(cornerRadius: SanctuaryRadius.inset, tint: tint)
                .opacity(isUnlocked ? 1.0 : 0.78)
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Community challenge banner

private struct ChallengeBanner: View {
    let scope: LeaderboardScope
    let leader: LeaderboardEntry?
    let palette: SanctuaryPalette

    private var title: String {
        switch scope {
        case .minutes: return L("challenge.minutes")
        case .streak:  return L("challenge.streak")
        case .xp:      return L("challenge.xp")
        }
    }

    private var leaderLine: String {
        guard let leader else {
            return L("challenge.active")
        }

        switch scope {
        case .minutes:
            return L("challenge.leads.minutes", leader.name, leader.minutes)
        case .streak:
            return L("challenge.leads.streak", leader.name, leader.streak)
        case .xp:
            return L("challenge.leads.xp", leader.name, leader.xp)
        }
    }

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(palette.secondaryAccent.opacity(0.16))
                    .frame(width: 44, height: 44)
                Image(systemName: "trophy.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(palette.secondaryAccent)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(SanctuaryFont.roundedTitle(15))
                    .foregroundStyle(palette.textPrimary)
                Text(leaderLine)
                    .font(SanctuaryFont.roundedBody(12))
                    .foregroundStyle(palette.textSecondary)
            }
            Spacer()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }
}

// MARK: - Row

private struct LeaderboardRow: View {
    let rank: Int
    let entry: LeaderboardEntry
    let scope: LeaderboardScope
    let isCurrentUser: Bool
    let palette: SanctuaryPalette
    var onHide: (() -> Void)?
    var onReport: (() -> Void)?

    private var metric: String {
        switch scope {
        case .minutes:
            return L("metric.minutes", entry.minutes)
        case .streak:
            return L("metric.streak", entry.streak)
        case .xp:
            return L("metric.xp", entry.xp)
        }
    }

    private var medal: String? {
        switch rank {
        case 1: return "🥇"
        case 2: return "🥈"
        case 3: return "🥉"
        default: return nil
        }
    }

    var body: some View {
        HStack(spacing: 14) {
            Group {
                if let medal {
                    Text(medal)
                        .font(.system(size: 20))
                } else {
                    Text("\(rank)")
                        .font(SanctuaryFont.roundedCaption(14).monospacedDigit())
                        .foregroundStyle(palette.textSecondary)
                }
            }
            .frame(width: 32, alignment: .center)

            ZStack {
                Circle()
                    .fill(isCurrentUser ? palette.primaryAccent.opacity(0.2) : palette.elevatedSurface)
                    .frame(width: 32, height: 32)

                Text(entry.name.prefix(1).uppercased())
                    .font(SanctuaryFont.roundedCaption(12))
                    .foregroundStyle(isCurrentUser ? palette.primaryAccent : palette.textSecondary)
            }

            Text(entry.name)
                .font(SanctuaryFont.roundedTitle(14))
                .foregroundStyle(palette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)

            if isCurrentUser {
                Text("You")
                    .font(SanctuaryFont.roundedCaption(9))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(palette.primaryAccent.opacity(0.18), in: Capsule())
                    .overlay(Capsule().strokeBorder(palette.primaryAccent.opacity(0.3), lineWidth: 1))
                    .foregroundStyle(palette.primaryAccent)
            }

            Spacer()

            Text(metric)
                .font(SanctuaryFont.roundedCaption(13).monospacedDigit())
                .foregroundStyle(isCurrentUser ? palette.primaryAccent : palette.textPrimary)

            if !isCurrentUser, let onHide, let onReport {
                Menu {
                    Button(role: .destructive, action: onHide) {
                        Label(L("Hide User"), systemImage: "eye.slash")
                    }
                    Button(action: onReport) {
                        Label(L("Report Display Name"), systemImage: "flag")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(palette.textSecondary)
                        .frame(width: 36, height: 36)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(L("More options"))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.inset, tint: isCurrentUser ? palette.primaryAccent.opacity(0.12) : nil)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(isCurrentUser ? palette.primaryAccent.opacity(0.35) : Color.clear, lineWidth: 1)
        )
    }
}

// MARK: - Achievements Popup Card Detail Sheet

private struct AchievementDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let achievement: AchievementDefinition
    let isUnlocked: Bool

    @State private var showShareSheet = false

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let ctaForeground: Color = palette.isDark ? .black : .white

        ZStack {
            SanctuaryBackdropView(animate: false)

            VStack(spacing: 24) {
                HStack {
                    Spacer()
                    Button {
                        HapticsManager.shared.playLightImpact()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(palette.textSecondary)
                            .padding(8)
                            .sanctuaryGlass(cornerRadius: 16)
                    }
                    .buttonStyle(.plain)
            .accessibilityLabel(L("Close"))
                }
                .padding(.top, 16)

                Spacer(minLength: 0)

                let imageName = achievement.id.replacingOccurrences(of: ".", with: "_")
                if BundledAssetRegistry.hasImage(named: imageName) {
                    SanctuaryArtworkPortal(
                        assetName: imageName,
                        size: 120,
                        shape: .circle,
                        saturation: isUnlocked ? 1 : 0,
                        opacity: isUnlocked ? 1 : 0.45,
                        borderWidth: 1.0,
                        shadowRadius: isUnlocked ? 6 : 2
                    )
                } else {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: achievement.gradient.map { $0.opacity(isUnlocked ? 0.25 : 0.06) },
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 120, height: 120)

                        Circle()
                            .stroke(
                                LinearGradient(
                                    colors: achievement.gradient.map { $0.opacity(isUnlocked ? 0.5 : 0.15) },
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 2
                            )
                            .frame(width: 120, height: 120)

                        Image(systemName: achievement.icon)
                            .font(.system(size: 46, weight: .bold))
                            .foregroundStyle(
                                isUnlocked
                                    ? AnyShapeStyle(LinearGradient(colors: achievement.gradient, startPoint: .top, endPoint: .bottom))
                                    : AnyShapeStyle(palette.textSecondary.opacity(0.45))
                            )
                    }
                }

                VStack(spacing: 8) {
                    Text(isUnlocked ? L("achievement.badge.unlocked") : L("achievement.badge.locked"))
                        .font(SanctuaryFont.roundedCaption(10))
                        .foregroundStyle(isUnlocked ? palette.primaryAccent : palette.textSecondary)
                        .tracking(1.5)

                    Text(achievement.title)
                        .font(SanctuaryFont.serifTitle(26))
                        .foregroundStyle(palette.textPrimary)
                        .padding(.top, 4)

                    Text(achievement.description)
                        .font(SanctuaryFont.roundedBody(14))
                        .foregroundStyle(palette.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                        .padding(.top, 4)
                }

                Spacer(minLength: 0)

                if isUnlocked {
                    Button {
                        HapticsManager.shared.playLightImpact()
                        showShareSheet = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "square.and.arrow.up")
                                .font(.system(size: 15, weight: .bold))
                            Text("Share Achievement")
                                .font(SanctuaryFont.roundedTitle(15))
                        }
                        .foregroundStyle(ctaForeground)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(palette.primaryAccent, in: Capsule())
                        .shadow(color: palette.primaryAccent.opacity(0.32), radius: 10, y: 4)
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 20)
                } else {
                    HStack(spacing: 8) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 12))
                        Text("Keep practicing to unlock")
                            .font(SanctuaryFont.roundedCaption(13))
                    }
                    .foregroundStyle(palette.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .sanctuaryGlass(cornerRadius: 28)
                    .padding(.horizontal, 20)
                }

                Spacer(minLength: 12)
            }
            .padding()
        }
        .sheet(isPresented: $showShareSheet) {
            AchievementShareSheet(achievementKey: achievement.id)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
