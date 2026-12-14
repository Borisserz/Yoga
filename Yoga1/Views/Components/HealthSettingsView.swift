internal import SwiftUI

struct HealthSettingsView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @State private var healthManager = HealthKitManager.shared
    @State private var animateBackground = false
    @State private var isSyncing = false

    init() {}

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let ctaForeground: Color = palette.isDark ? .black : .white

        ZStack {
            SanctuaryBackdropView(animate: animateBackground)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 24) {
                    VStack(spacing: 12) {
                        Image(systemName: "heart.text.square.fill")
                            .font(.system(size: 60))
                            .foregroundStyle(.pink)
                            .shadow(color: .pink.opacity(0.35), radius: 10)

                        Text("Apple Health")
                            .font(SanctuaryFont.serifTitle(24))
                            .foregroundStyle(palette.textPrimary)

                        Text("Sync your mindfulness sessions and yoga workouts directly with the Apple Health app.")
                            .font(SanctuaryFont.roundedBody(14))
                            .foregroundStyle(palette.textSecondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 10)
                    }
                    .padding(.vertical, 10)

                    statusCard(palette: palette)

                    if healthManager.isAuthorized {
                        autoSyncCard(palette: palette)
                    }

                    VStack(alignment: .leading, spacing: 16) {
                        Text("Sync details")
                            .font(SanctuaryFont.roundedTitle(14))
                            .foregroundStyle(palette.textSecondary)

                        SyncRow(icon: "figure.yoga", title: "Yoga Workouts", desc: "Saves exercise times to your fitness ring.", palette: palette)
                        Divider().overlay(palette.border)
                        SyncRow(icon: "flame.fill", title: "Active Energy", desc: "Logs estimated active calories burnt.", palette: palette)
                        Divider().overlay(palette.border)
                        SyncRow(icon: "brain.headset", title: "Mindful Minutes", desc: "Adds meditation minutes to your mental health stats.", palette: palette)
                    }
                    .padding(18)
                    .sanctuaryGlass(cornerRadius: 22)

                    Spacer()

                    if !healthManager.isAuthorized {
                        Button {
                            requestAccess()
                        } label: {
                            HStack {
                                if isSyncing {
                                    ProgressView()
                                        .tint(ctaForeground)
                                        .padding(.trailing, 8)
                                }
                                Text(connectButtonTitle)
                                    .font(SanctuaryFont.roundedTitle(16))
                            }
                            .foregroundStyle(ctaForeground)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(palette.primaryAccent, in: Capsule())
                            .opacity(healthManager.isAvailable ? 1 : 0.45)
                            .shadow(color: palette.primaryAccent.opacity(healthManager.isAvailable ? 0.3 : 0), radius: 8, y: 4)
                        }
                        .buttonStyle(.tactile)
                        .disabled(isSyncing || !healthManager.isAvailable)
                    } else {
                        Button {
                            triggerManualSync()
                        } label: {
                            HStack {
                                if isSyncing {
                                    ProgressView()
                                        .tint(palette.textPrimary)
                                        .padding(.trailing, 8)
                                }
                                Label(isSyncing ? "Syncing..." : "Sync now", systemImage: "arrow.triangle.2.circlepath")
                                    .font(SanctuaryFont.roundedTitle(16))
                            }
                            .foregroundStyle(palette.textPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .sanctuaryGlass(cornerRadius: 28)
                        }
                        .buttonStyle(.tactile)
                        .disabled(isSyncing)
                    }
                }
                .padding()
            }
        }
        .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
        .navigationTitle("Apple Health")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            animateBackground = true
            // Honest status on every visit (FoodTracker / HK skill).
            healthManager.refreshAuthorizationStatus()
        }
    }

    private var connectButtonTitle: LocalizedStringKey {
        if !healthManager.isAvailable { return "Health Unavailable" }
        return isSyncing ? "Requesting..." : "Connect Apple Health"
    }

    private func statusCard(palette: SanctuaryPalette) -> some View {
        let icon: String
        let iconColor: Color
        let title: LocalizedStringKey
        let subtitle: LocalizedStringKey

        if !healthManager.isAvailable {
            icon = "exclamationmark.triangle.fill"
            iconColor = .orange
            title = "Health Unavailable"
            subtitle = "Apple Health is not available on this device."
        } else if healthManager.isAuthorized {
            icon = "checkmark.shield.fill"
            iconColor = .green
            title = "Synchronization Active"
            subtitle = "Your sessions are syncing smoothly."
        } else {
            icon = "lock.shield.fill"
            iconColor = .orange
            title = "Access Required"
            subtitle = "Enable permissions to sync your progress."
        }

        return HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.title)
                .foregroundStyle(iconColor)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(SanctuaryFont.roundedTitle(15))
                    .foregroundStyle(palette.textPrimary)
                Text(subtitle)
                    .font(SanctuaryFont.roundedBody(12))
                    .foregroundStyle(palette.textSecondary)
            }
            Spacer()
        }
        .padding(18)
        .sanctuaryGlass(cornerRadius: 20, tint: iconColor.opacity(0.08))
    }

    private func requestAccess() {
        guard healthManager.isAvailable else { return }
        isSyncing = true
        HapticsManager.shared.playLightImpact()
        Task {
            await healthManager.requestAuthorization()
            isSyncing = false
            if healthManager.isAuthorized {
                HapticsManager.shared.playSuccess()
            }
        }
    }

    /// Real sync: re-check HK auth, then replay latest session (no fake sleep).
    private func triggerManualSync() {
        isSyncing = true
        HapticsManager.shared.playLightImpact()
        let latest = app.sessions.last
        Task {
            let synced = await healthManager.syncNow(
                replayMinutes: latest?.durationMinutes,
                poseKey: latest?.poseKey,
                sessionId: latest?.id,
                endDate: latest?.date
            )
            isSyncing = false
            if synced && healthManager.isAuthorized {
                HapticsManager.shared.playSuccess()
            }
        }
    }

    private func autoSyncCard(palette: SanctuaryPalette) -> some View {
        Toggle(isOn: $healthManager.autoSyncEnabled) {
            HStack(spacing: 14) {
                Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
                    .font(.title3)
                    .foregroundStyle(palette.primaryAccent)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Auto-Sync Completed Sessions")
                        .font(SanctuaryFont.roundedTitle(15))
                        .foregroundStyle(palette.textPrimary)
                    Text("Automatically save yoga workouts & mindful minutes after each session.")
                        .font(SanctuaryFont.roundedBody(12))
                        .foregroundStyle(palette.textSecondary)
                }
            }
        }
        .tint(palette.primaryAccent)
        .padding(18)
        .sanctuaryGlass(cornerRadius: 20)
    }
}

private struct SyncRow: View {
    let icon: String
    let title: String
    let desc: String
    let palette: SanctuaryPalette

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(palette.primaryAccent)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(SanctuaryFont.roundedTitle(14))
                    .foregroundStyle(palette.textPrimary)
                Text(desc)
                    .font(SanctuaryFont.roundedBody(12))
                    .foregroundStyle(palette.textSecondary)
            }
            Spacer()
        }
    }
}
