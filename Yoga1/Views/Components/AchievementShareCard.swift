internal import SwiftUI

/// A sheet that renders a shareable achievement card to an image and offers a
/// native `ShareLink` so the user can post it to social apps, Messages, etc.
struct AchievementShareSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss

    let achievementKey: String
    @State private var rendered: Image?

    init(achievementKey: String) {
        self.achievementKey = achievementKey
    }

    private var card: AchievementCard {
        AchievementCard(
            achievementKey: achievementKey,
            achievementTitle: AchievementDefinition.resolvedTitle(forKey: achievementKey),
            userName: app.displayName,
            level: app.level,
            streak: app.streakDays,
            minutes: app.completedMinutes
        )
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                card
                    .shadow(color: .black.opacity(0.3), radius: 16, y: 8)
                    .padding(.top, 12)

                if let rendered {
                    ShareLink(item: rendered,
                              preview: SharePreview(L("My yoga achievement"), image: rendered)) {
                        Label("Share", systemImage: "square.and.arrow.up")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(.mint, in: RoundedRectangle(cornerRadius: 16))
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal)
                } else {
                    ProgressView()
                }

                Spacer()
            }
            .padding()
            .navigationTitle("Share Achievement")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear(perform: renderCard)
        }
    }

    @MainActor
    private func renderCard() {
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        if let uiImage = renderer.uiImage {
            rendered = Image(uiImage: uiImage)
        }
    }
}

// MARK: - The card

struct AchievementCard: View {
    let achievementKey: String
    let achievementTitle: String
    let userName: String
    let level: Int
    let streak: Int
    let minutes: Int

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 8) {
                Image(systemName: "figure.yoga")
                Text("Yoga Coach & relax")
                    .font(.headline.bold())
                Spacer()
            }
            .foregroundStyle(.white.opacity(0.9))

            let imageName = achievementKey.replacingOccurrences(of: ".", with: "_")
            if UIImage(named: imageName) != nil {
                Image(imageName)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 120, height: 120)
                    .shadow(color: .black.opacity(0.3), radius: 8)
                    .padding(.top, 4)
            } else {
                Image(systemName: "medal.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(.yellow)
                    .shadow(color: .black.opacity(0.2), radius: 6, y: 3)
                    .padding(.top, 4)
            }

            VStack(spacing: 6) {
                Text("Achievement unlocked")
                    .font(.caption.weight(.semibold))
                    .textCase(.uppercase)
                    .foregroundStyle(.white.opacity(0.7))
                Text(achievementTitle)
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white)
                Text(userName)
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.85))
            }

            HStack(spacing: 14) {
                CardStat(value: "\(level)", label: "Level")
                CardStat(value: "\(streak)", label: "Streak")
                CardStat(value: "\(minutes)", label: "Minutes")
            }
            .padding(.top, 4)

            Spacer(minLength: 0)
        }
        .padding(24)
        .frame(width: 340, height: 420)
        .background(
            LinearGradient(colors: [.purple, .blue, .mint],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .clipShape(RoundedRectangle(cornerRadius: 28))
    }
}

private struct CardStat: View {
    let value: String
    let label: LocalizedStringKey

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title3.bold().monospacedDigit())
                .foregroundStyle(.white)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.75))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(.white.opacity(0.15), in: RoundedRectangle(cornerRadius: 14))
    }
}

struct AchievementDefinition: Identifiable, Hashable, Sendable {
    let id: String
    let icon: String
    let gradient: [Color]
    /// English fallback when String Catalog is missing `id.desc`.
    let fallbackDescription: String

    var title: String { L(id) }

    var description: String {
        let key = id + ".desc"
        let resolved = L(key)
        return resolved == key ? fallbackDescription : resolved
    }

    static func resolvedTitle(forKey key: String) -> String {
        allAchievements.first(where: { $0.id == key })?.title ?? L(key)
    }

    static func resolvedDesc(forKey key: String) -> String {
        allAchievements.first(where: { $0.id == key })?.description ?? L(key + ".desc")
    }

    static let allAchievements: [AchievementDefinition] = [
        AchievementDefinition(
            id: "achievement.first_step",
            icon: "figure.yoga",
            gradient: [.indigo, .cyan],
            fallbackDescription: "Complete your first practice session."
        ),
        AchievementDefinition(
            id: "achievement.streak_7",
            icon: "flame.fill",
            gradient: [.orange, .pink],
            fallbackDescription: "Practice on 7 days in a row."
        ),
        AchievementDefinition(
            id: "achievement.streak_30",
            icon: "bolt.fill",
            gradient: [.purple, .indigo],
            fallbackDescription: "Keep a 30-day practice streak."
        ),
        AchievementDefinition(
            id: "achievement.zen",
            icon: "heart.fill",
            gradient: [.mint, .green],
            fallbackDescription: "Finish a meditation session."
        ),
        AchievementDefinition(
            id: "achievement.mastery_5",
            icon: "checkmark.seal.fill",
            gradient: [.teal, .blue],
            fallbackDescription: "Practice 5 different poses."
        ),
        AchievementDefinition(
            id: "achievement.breath_guru",
            icon: "wind",
            gradient: [.cyan, .blue],
            fallbackDescription: "Complete a full breathing coach pattern."
        ),
        AchievementDefinition(
            id: "achievement.early_yogi",
            icon: "sunrise.fill",
            gradient: [.orange, .yellow],
            fallbackDescription: "Practice before 9 AM."
        ),
        AchievementDefinition(
            id: "achievement.journal_entry",
            icon: "doc.plaintext.fill",
            gradient: [.pink, .purple],
            fallbackDescription: "Write your first journal entry."
        ),
    ]
}
