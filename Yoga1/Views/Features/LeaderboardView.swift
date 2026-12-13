internal import SwiftUI

/// Community leaderboard backed by Firestore. Players compete on practice
/// minutes, streak length or total XP; load failures surface as explicit UI states.
struct LeaderboardView: View {
    @Environment(AppState.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var scope: LeaderboardScope = .minutes
    @State private var entries: [LeaderboardEntry] = []
    @State private var isLoading = true
    @State private var fetchStatus: LeaderboardFetchResult.Status = .success
    @State private var selectedAchievement: AchievementDefinition? = nil
    @State private var showingShareSheet = false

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

    private var myRank: Int? {
        entries.firstIndex { $0.id == app.currentUserId }.map { $0 + 1 }
    }

    var body: some View {
        ZStack {
            // Premium background
            Color.black.ignoresSafeArea()

            // Dynamic ambient background glow
            VStack {
                Circle()
                    .fill(LinearGradient(colors: [.purple, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing).opacity(0.12))
                    .frame(width: 300, height: 300)
                    .blur(radius: 80)
                    .offset(x: -60, y: -60)
                Spacer()
            }
            .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 24) {
                    
                    // --- CUSTOM CAPSULE SCOPE PICKER ---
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
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                                    .foregroundStyle(isSelected ? .black : .white.opacity(0.6))
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 10)
                                    .frame(maxWidth: .infinity)
                                    .background(
                                        isSelected ?
                                        AnyShapeStyle(Color.white) :
                                        AnyShapeStyle(Color.clear)
                                    )
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(4)
                    .background(Color.white.opacity(0.06))
                    .clipShape(Capsule())
                    .padding(.horizontal, 4)

                    // --- COMMUNITY CHALLENGE BENTO CARD ---
                    ChallengeBanner(scope: scope, leader: entries.first)

                    // --- ACHIEVEMENTS BENTO GRID SECTION ---
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Achievements Bento Grid")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.6))
                            .padding(.horizontal, 4)
                        
                        // Interactive Asymmetric Bento Grid
                        VStack(spacing: 12) {
                            // Row 1
                            HStack(spacing: 12) {
                                achievementBentoCell(forKey: "achievement.first_step", isLarge: false)
                                achievementBentoCell(forKey: "achievement.streak_7", isLarge: true)
                            }
                            
                            // Row 2
                            HStack(spacing: 12) {
                                achievementBentoCell(forKey: "achievement.streak_30", isLarge: true)
                                achievementBentoCell(forKey: "achievement.zen", isLarge: false)
                            }
                            
                            // Row 3
                            HStack(spacing: 12) {
                                achievementBentoCell(forKey: "achievement.mastery_5", isLarge: true)
                                achievementBentoCell(forKey: "achievement.breath_guru", isLarge: false)
                            }
                            
                            // Row 4
                            HStack(spacing: 12) {
                                achievementBentoCell(forKey: "achievement.early_yogi", isLarge: true)
                                achievementBentoCell(forKey: "achievement.journal_entry", isLarge: false)
                            }
                        }
                    }

                    // --- LEADERBOARD ENTRIES SECTION ---
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Community Standings")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.6))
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

                            if entries.isEmpty {
                                FeatureEmptyStateView(
                                    systemImage: "person.3",
                                    title: "Leaderboard is empty",
                                    description: "Finish a practice to appear here. Community standings show up once other players sync.",
                                    accent: .mint
                                )
                                .background(Color.white.opacity(0.03), in: RoundedRectangle(cornerRadius: 18))
                            } else {
                                VStack(spacing: 10) {
                                    ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                                        LeaderboardRow(
                                            rank: index + 1,
                                            entry: entry,
                                            scope: scope,
                                            isCurrentUser: entry.id == app.currentUserId
                                        )
                                    }
                                }

                                if case .empty = fetchStatus, entries.count <= 1 {
                                    Text("You're first on the board. Keep practicing — the community will catch up.")
                                        .font(.system(size: 12, weight: .medium, design: .rounded))
                                        .foregroundStyle(.white.opacity(0.45))
                                        .multilineTextAlignment(.center)
                                        .frame(maxWidth: .infinity)
                                        .padding(.top, 8)
                                }

                                if let rank = myRank {
                                    Text(L("You're ranked #%lld", rank))
                                        .font(.system(size: 12, weight: .bold, design: .rounded))
                                        .foregroundStyle(.white.opacity(0.4))
                                        .frame(maxWidth: .infinity, alignment: .center)
                                        .padding(.top, 4)
                                }
                            }
                        }
                    }
                }
                .padding()
            }
        }
        .navigationTitle("Leaderboard")
        .navigationBarTitleDisplayMode(.large)
        .task(id: scope) { await load() }
        .sheet(item: $selectedAchievement) { achievement in
            AchievementDetailSheet(achievement: achievement, isUnlocked: app.earnedAchievements.contains(achievement.id))
        }
    }

    private func load() async {
        isLoading = true
        let result = await FirebaseManager.shared.fetchLeaderboard(scope: scope, currentUser: me)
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
            Task { await load() }
        }
        .background(Color.white.opacity(0.03), in: RoundedRectangle(cornerRadius: 18))
    }

    // --- CELL RENDERER ---
    @ViewBuilder
    private func achievementBentoCell(forKey key: String, isLarge: Bool) -> some View {
        if let def = AchievementDefinition.allAchievements.first(where: { $0.id == key }) {
            let isUnlocked = app.earnedAchievements.contains(key)
            
            Button {
                HapticsManager.shared.playLightImpact()
                selectedAchievement = def
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .top) {
                        let imageName = def.id.replacingOccurrences(of: ".", with: "_")
                        if UIImage(named: imageName) != nil {
                            Image(imageName)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(width: 36, height: 36)
                                .saturation(isUnlocked ? 1.0 : 0.0)
                                .opacity(isUnlocked ? 1.0 : 0.4)
                        } else {
                            ZStack {
                                Circle()
                                    .fill(
                                        isUnlocked
                                            ? LinearGradient(
                                                colors: def.gradient.map { $0.opacity(0.2) },
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                            : LinearGradient(
                                                colors: [Color.white.opacity(0.04)],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                    )
                                    .frame(width: 36, height: 36)
                                
                                Image(systemName: def.icon)
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(isUnlocked ? LinearGradient(colors: def.gradient, startPoint: .top, endPoint: .bottom) : LinearGradient(colors: [.white.opacity(0.25)], startPoint: .top, endPoint: .bottom))
                            }
                        }
                        
                        Spacer()
                        
                        if !isUnlocked {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 10))
                                .foregroundStyle(.white.opacity(0.2))
                                .padding(5)
                                .background(Color.white.opacity(0.04), in: Circle())
                        }
                    }
                    
                    Spacer(minLength: 0)
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text(def.title)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(isUnlocked ? .white : .white.opacity(0.4))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        
                        if isLarge {
                            Text(def.description)
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(isUnlocked ? .white.opacity(0.6) : .white.opacity(0.25))
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(12)
                .frame(height: 90)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    isUnlocked ?
                    AnyShapeStyle(
                        LinearGradient(colors: def.gradient.map { $0.opacity(0.08) }, startPoint: .topLeading, endPoint: .bottomTrailing)
                    ) :
                    AnyShapeStyle(Color.white.opacity(0.03))
                )
                .cornerRadius(18)
                .overlay(
                    RoundedRectangle(cornerRadius: 18)
                        .strokeBorder(
                            isUnlocked ?
                            LinearGradient(colors: def.gradient.map { $0.opacity(0.3) }, startPoint: .topLeading, endPoint: .bottomTrailing) :
                            LinearGradient(colors: [Color.white.opacity(0.08)], startPoint: .top, endPoint: .bottom),
                            lineWidth: 1.2
                        )
                )
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Community challenge banner

private struct ChallengeBanner: View {
    let scope: LeaderboardScope
    let leader: LeaderboardEntry?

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
                    .fill(Color.yellow.opacity(0.12))
                    .frame(width: 44, height: 44)
                Image(systemName: "trophy.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(.yellow)
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(leaderLine)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.6))
            }
            Spacer()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color.white.opacity(0.04)
        )
        .cornerRadius(22)
        .overlay(
            RoundedRectangle(cornerRadius: 22)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 1.2)
        )
    }
}

// MARK: - Row

private struct LeaderboardRow: View {
    let rank: Int
    let entry: LeaderboardEntry
    let scope: LeaderboardScope
    let isCurrentUser: Bool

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
            // Rank Number or Medal
            Group {
                if let medal {
                    Text(medal)
                        .font(.system(size: 20))
                } else {
                    Text("\(rank)")
                        .font(.system(size: 14, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.4))
                }
            }
            .frame(width: 32, alignment: .center)

            // User Avatar representation
            ZStack {
                Circle()
                    .fill(isCurrentUser ? Color.mint.opacity(0.2) : Color.white.opacity(0.06))
                    .frame(width: 32, height: 32)
                
                Text(entry.name.prefix(1).uppercased())
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(isCurrentUser ? .mint : .white.opacity(0.6))
            }

            Text(entry.name)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
            
            if isCurrentUser {
                Text("You")
                    .font(.system(size: 8, weight: .bold, design: .rounded))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(Color.mint.opacity(0.18), in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.mint.opacity(0.3), lineWidth: 1))
                    .foregroundStyle(.mint)
            }
            
            Spacer()
            
            Text(metric)
                .font(.system(size: 13, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(isCurrentUser ? .mint : .white.opacity(0.85))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            isCurrentUser ?
            AnyShapeStyle(Color.mint.opacity(0.05)) :
            AnyShapeStyle(Color.white.opacity(0.03))
        )
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(isCurrentUser ? Color.mint.opacity(0.3) : Color.white.opacity(0.06), lineWidth: 1)
        )
    }
}

// MARK: - Achievements Popup Card Detail Sheet

private struct AchievementDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    let achievement: AchievementDefinition
    let isUnlocked: Bool

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            // Glowing background aura
            VStack {
                Circle()
                    .fill(LinearGradient(colors: achievement.gradient, startPoint: .top, endPoint: .bottom).opacity(0.15))
                    .frame(width: 250, height: 250)
                    .blur(radius: 60)
                    .offset(y: -40)
                Spacer()
            }
            .ignoresSafeArea()

            VStack(spacing: 24) {
                // Header Close Button
                HStack {
                    Spacer()
                    Button {
                        HapticsManager.shared.playLightImpact()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.white.opacity(0.6))
                            .padding(8)
                            .background(Color.white.opacity(0.08), in: Circle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 16)
                
                Spacer(minLength: 0)

                // Large Glowing Icon
                let imageName = achievement.id.replacingOccurrences(of: ".", with: "_")
                if UIImage(named: imageName) != nil {
                    Image(imageName)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 120, height: 120)
                        .saturation(isUnlocked ? 1.0 : 0.0)
                        .opacity(isUnlocked ? 1.0 : 0.35)
                        .shadow(color: isUnlocked ? achievement.gradient.first?.opacity(0.5) ?? .clear : .clear, radius: 20)
                } else {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: achievement.gradient.map { $0.opacity(isUnlocked ? 0.25 : 0.04) },
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 120, height: 120)
                            .shadow(color: isUnlocked ? achievement.gradient.first?.opacity(0.4) ?? .clear : .clear, radius: 24)
                        
                        Circle()
                            .stroke(
                                LinearGradient(
                                    colors: achievement.gradient.map { $0.opacity(isUnlocked ? 0.5 : 0.12) },
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 2
                            )
                            .frame(width: 120, height: 120)

                        Image(systemName: achievement.icon)
                            .font(.system(size: 46, weight: .bold))
                            .foregroundStyle(
                                isUnlocked ?
                                AnyShapeStyle(LinearGradient(colors: achievement.gradient, startPoint: .top, endPoint: .bottom)) :
                                AnyShapeStyle(LinearGradient(colors: [.white.opacity(0.2), .white.opacity(0.2)], startPoint: .top, endPoint: .bottom))
                            )
                    }
                }

                // Info text
                VStack(spacing: 8) {
                    Text(isUnlocked ? L("achievement.badge.unlocked") : L("achievement.badge.locked"))
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(isUnlocked ? achievement.gradient.first ?? .yellow : .white.opacity(0.3))
                        .tracking(1.5)

                    Text(achievement.title)
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.top, 4)

                    Text(achievement.description)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white.opacity(0.6))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                        .padding(.top, 4)
                }

                Spacer(minLength: 0)

                // Share link or lock status button
                if isUnlocked {
                    // Custom Share Button opening the Share Card Sheet
                    NavigationLink {
                        AchievementShareSheet(achievementKey: achievement.id)
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "square.and.arrow.up")
                                .font(.system(size: 15, weight: .bold))
                            Text("Share Achievement")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                        }
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            LinearGradient(colors: achievement.gradient, startPoint: .leading, endPoint: .trailing)
                        )
                        .clipShape(Capsule())
                        .shadow(color: achievement.gradient.first?.opacity(0.4) ?? .clear, radius: 10, y: 4)
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 20)
                } else {
                    HStack(spacing: 8) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 12))
                        Text("Keep practicing to unlock")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(.white.opacity(0.4))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Color.white.opacity(0.06))
                    .clipShape(Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.08), lineWidth: 1.2))
                    .padding(.horizontal, 20)
                }
                
                Spacer(minLength: 12)
            }
            .padding()
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
