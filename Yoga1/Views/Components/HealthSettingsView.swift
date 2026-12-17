internal import SwiftUI

struct HealthSettingsView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    @State private var healthManager = HealthKitManager.shared
    @State private var isSyncing = false
    @State private var syncFeedbackKey: String?
    @State private var activeTask: Task<Void, Never>?

    init() {}

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let ctaForeground: Color = palette.isDark ? .black : .white

        ZStack {
            SanctuaryBackdropView(animate: false)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 24) {
                    VStack(spacing: 12) {
                        Image(systemName: "heart.text.square.fill")
                            .font(.system(size: 60))
                            .foregroundStyle(palette.accessibleTerracotta)
                            .shadow(color: palette.accessibleTerracotta.opacity(0.3), radius: 10)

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
                    .sanctuaryCard(cornerRadius: SanctuaryRadius.card)

                    Spacer()

                    if !healthManager.isAuthorized {
                        if healthManager.isAllDenied {
                            Button {
                                HapticsManager.shared.playLightImpact()
                                if let url = URL(string: UIApplication.openSettingsURLString) {
                                    UIApplication.shared.open(url)
                                }
                            } label: {
                                Label("Open Settings", systemImage: "gearshape.fill")
                                    .font(SanctuaryFont.roundedTitle(16))
                                    .foregroundStyle(ctaForeground)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 16)
                                    .background(palette.primaryAccent, in: Capsule())
                                    .shadow(color: palette.primaryAccent.opacity(0.3), radius: 8, y: 4)
                            }
                            .buttonStyle(.tactile)
                        } else {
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
                        }
                    } else {
                        VStack(spacing: 10) {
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
                                .sanctuaryGlass(cornerRadius: 28, interactive: true)
                            }
                            .buttonStyle(.tactile)
                            .disabled(isSyncing)

                            if let syncFeedbackKey {
                                Text(LocalizedStringKey(syncFeedbackKey))
                                    .font(SanctuaryFont.roundedCaption(12))
                                    .foregroundStyle(palette.textSecondary)
                            }
                        }
                    }
                }
                .padding()
            }
        }
        .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
        .navigationTitle("Apple Health")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            // Honest status on every visit (FoodTracker / HK skill).
            healthManager.refreshAuthorizationStatus()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                healthManager.refreshAuthorizationStatus()
            }
        }
        .onDisappear {
            activeTask?.cancel()
            activeTask = nil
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
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card, tint: iconColor.opacity(0.08))
    }

    private func requestAccess() {
        guard healthManager.isAvailable else { return }
        activeTask?.cancel()
        isSyncing = true
        HapticsManager.shared.playLightImpact()
        activeTask = Task {
            await healthManager.requestAuthorization()
            guard !Task.isCancelled else { return }
            isSyncing = false
            if healthManager.isAuthorized {
                HapticsManager.shared.playSuccess()
            }
        }
    }

    /// Real sync: re-check HK auth once, then replay recent unsynced sessions (deduped via UUID).
    private func triggerManualSync() {
        let recentSessions = Array(app.sessions.suffix(10))
        guard !recentSessions.isEmpty else {
            syncFeedbackKey = "health.sync_empty"
            return
        }
        activeTask?.cancel()
        isSyncing = true
        syncFeedbackKey = nil
        HapticsManager.shared.playLightImpact()
        activeTask = Task {
            let report = await healthManager.syncSessions(recentSessions)
            guard !Task.isCancelled else { return }
            isSyncing = false
            if report.failed > 0 {
                syncFeedbackKey = report.newlySynced > 0 ? "health.sync_partial" : "health.sync_denied_some"
                HapticsManager.shared.playWarning()
            } else if healthManager.isAuthorized && (report.newlySynced > 0 || report.alreadySynced > 0) {
                syncFeedbackKey = "health.sync_done"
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
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }
}

private struct SyncRow: View {
    let icon: String
    let title: LocalizedStringKey
    let desc: LocalizedStringKey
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
