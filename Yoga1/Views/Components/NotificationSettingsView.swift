internal import SwiftUI
import UserNotifications

struct NotificationSettingsView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // WorkoutTracker Settings pattern: toggles persist immediately via UserDefaults.
    @AppStorage(NotificationManager.PrefKey.dailyEnabled) private var dailyRemindersEnabled = true
    @AppStorage(NotificationManager.PrefKey.streakEnabled) private var streakProtectionEnabled = true

    @State private var reminderTime = Date()
    @State private var animateBackground = false
    @State private var permissionStatus: UNAuthorizationStatus = .notDetermined
    @State private var isSaving = false
    @State private var isHydrating = true
    @State private var savedBannerVisible = false
    @State private var savedBannerTask: Task<Void, Never>?

    private var notifications: NotificationManager { NotificationManager.shared }

    init() {}

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        ZStack {
            SanctuaryBackdropView(animate: animateBackground)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    headerSection(palette: palette)
                    permissionStatusCard(palette: palette)
                    dailyReminderCard(palette: palette)
                    streakShieldCard(palette: palette)

                    if savedBannerVisible {
                        savedConfirmationPill(palette: palette)
                    }

                    Spacer()

                    saveButton(palette: palette)
                }
                .padding()
            }
        }
        .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            animateBackground = !reduceMotion
            loadCurrentSettings()
        }
        .onDisappear {
            savedBannerTask?.cancel()
        }
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .active else { return }
            Task {
                await notifications.refreshPermissionStatus()
                permissionStatus = notifications.authorizationStatus
                applySchedulesFromPrefs()
            }
        }
    }
}

// MARK: - Subviews & Actions

private extension NotificationSettingsView {
    func headerSection(palette: SanctuaryPalette) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "bell.badge.fill")
                .font(.system(size: 40))
                .foregroundStyle(palette.primaryAccent)
            Text("Stay Mindful")
                .font(SanctuaryFont.serifTitle(22))
                .foregroundStyle(palette.textPrimary)
            Text("Set quiet reminders to keep your practice regular.")
                .font(SanctuaryFont.roundedBody(13))
                .foregroundStyle(palette.textSecondary)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 10)
    }

    func dailyReminderCard(palette: SanctuaryPalette) -> some View {
        let habitualHour = notifications.habitualHour(
            from: app.sessions,
            preferredTimeKey: app.preferredTimeKey
        )
        let timeText = String(format: "%02d:00", habitualHour)

        return VStack(alignment: .leading, spacing: 16) {
            Toggle(isOn: $dailyRemindersEnabled) {
                HStack(spacing: 12) {
                    Image(systemName: "clock.fill")
                        .foregroundStyle(palette.primaryAccent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Daily Practice Reminder")
                            .font(SanctuaryFont.roundedTitle(15))
                            .foregroundStyle(palette.textPrimary)
                        Text("Nudge yourself when it's time to flow")
                            .font(SanctuaryFont.roundedBody(12))
                            .foregroundStyle(palette.textSecondary)
                    }
                }
            }
            .tint(palette.primaryAccent)
            .onChange(of: dailyRemindersEnabled) { _, _ in
                applySchedulesFromPrefs()
            }

            if dailyRemindersEnabled {
                Divider().overlay(palette.border)

                DatePicker("Reminder Time", selection: $reminderTime, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.compact)
                    .tint(palette.primaryAccent)
                    .foregroundStyle(palette.textPrimary)
                    .onChange(of: reminderTime) { _, newValue in
                        guard !isHydrating else { return }
                        let comps = Calendar.current.dateComponents([.hour, .minute], from: newValue)
                        notifications.reminderHour = comps.hour ?? 8
                        notifications.reminderMinute = comps.minute ?? 0
                        applySchedulesFromPrefs()
                    }

                Text(L("Your practice sweet-spot is typically around %@.", timeText))
                    .font(.caption2)
                    .italic()
                    .foregroundStyle(palette.textSecondary)
            }
        }
        .padding(18)
        .sanctuaryGlass(cornerRadius: 20)
    }

    func streakShieldCard(palette: SanctuaryPalette) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Toggle(isOn: $streakProtectionEnabled) {
                HStack(spacing: 12) {
                    Image(systemName: "flame.fill")
                        .foregroundStyle(palette.secondaryAccent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Streak Shield")
                            .font(SanctuaryFont.roundedTitle(15))
                            .foregroundStyle(palette.textPrimary)
                        Text("Evening nudge if your streak is at risk")
                            .font(SanctuaryFont.roundedBody(12))
                            .foregroundStyle(palette.textSecondary)
                    }
                }
            }
            .tint(palette.primaryAccent)
            .onChange(of: streakProtectionEnabled) { _, _ in
                applySchedulesFromPrefs()
            }
        }
        .padding(18)
        .sanctuaryGlass(cornerRadius: 20)
    }

    func savedConfirmationPill(palette: SanctuaryPalette) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
            Text("Preferences saved")
                .font(SanctuaryFont.roundedCaption(13))
                .foregroundStyle(palette.textPrimary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .sanctuaryGlass(cornerRadius: 999)
        .transition(.opacity.combined(with: .scale(scale: 0.95)))
    }

    func saveButton(palette: SanctuaryPalette) -> some View {
        let ctaForeground: Color = palette.isDark ? .black : .white

        return Button {
            saveSettings()
        } label: {
            HStack {
                if isSaving {
                    ProgressView()
                        .tint(ctaForeground)
                        .padding(.trailing, 8)
                }
                Text(L(isSaving ? "Saving..." : "Save preferences"))
                    .font(SanctuaryFont.roundedTitle(16))
            }
            .foregroundStyle(ctaForeground)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(palette.primaryAccent, in: Capsule())
            .shadow(color: palette.primaryAccent.opacity(0.3), radius: 8, y: 4)
        }
        .buttonStyle(.tactile)
        .disabled(isSaving)
        .padding(.top, 10)
    }

    func permissionStatusCard(palette: SanctuaryPalette) -> some View {
        HStack(spacing: 14) {
            Image(systemName: permissionIcon)
                .font(.title2)
                .foregroundStyle(permissionColor(palette: palette))
            VStack(alignment: .leading, spacing: 2) {
                Text(permissionTitle)
                    .font(SanctuaryFont.roundedTitle(14))
                    .foregroundStyle(palette.textPrimary)
                Text(permissionSubtitle)
                    .font(SanctuaryFont.roundedBody(12))
                    .foregroundStyle(palette.textSecondary)
            }
            Spacer()
            if permissionStatus == .denied {
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                } label: {
                    Text("Open Settings")
                        .font(SanctuaryFont.roundedCaption(12))
                        .foregroundStyle(palette.isDark ? .black : .white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(palette.primaryAccent, in: Capsule())
                }
                .buttonStyle(.tactile)
            }
        }
        .padding(16)
        .sanctuaryGlass(cornerRadius: 18)
    }

    var permissionIcon: String {
        switch permissionStatus {
        case .authorized, .provisional, .ephemeral: return "checkmark.bell.fill"
        case .denied: return "bell.slash.fill"
        default: return "bell.badge"
        }
    }

    func permissionColor(palette: SanctuaryPalette) -> Color {
        switch permissionStatus {
        case .authorized, .provisional, .ephemeral: return .green
        case .denied: return .orange
        default: return palette.primaryAccent
        }
    }

    var permissionTitle: LocalizedStringKey {
        switch permissionStatus {
        case .authorized, .provisional, .ephemeral: return "Notifications Allowed"
        case .denied: return "Notifications Off"
        default: return "Permission Needed"
        }
    }

    var permissionSubtitle: LocalizedStringKey {
        switch permissionStatus {
        case .authorized, .provisional, .ephemeral:
            return "Reminders can be delivered on schedule."
        case .denied:
            return "Enable Yoga in Settings → Notifications to receive reminders."
        default:
            return "Save preferences to request notification access."
        }
    }

    func loadCurrentSettings() {
        isHydrating = true
        var comps = DateComponents()
        if notifications.hasSavedReminderTime {
            comps.hour = notifications.reminderHour
            comps.minute = notifications.reminderMinute
        } else {
            comps.hour = notifications.habitualHour(
                from: app.sessions,
                preferredTimeKey: app.preferredTimeKey
            )
            comps.minute = 0
        }
        reminderTime = Calendar.current.date(from: comps) ?? Date()
        Task { @MainActor in
            isHydrating = false
        }

        Task {
            await notifications.refreshPermissionStatus()
            permissionStatus = notifications.authorizationStatus
        }
    }

    func applySchedulesFromPrefs() {
        notifications.refreshSchedules(
            sessions: app.sessions,
            streakDays: app.streakDays,
            practicedToday: app.practicedToday,
            preferredTimeKey: app.preferredTimeKey
        )
    }

    func saveSettings() {
        isSaving = true
        HapticsManager.shared.playLightImpact()

        let comps = Calendar.current.dateComponents([.hour, .minute], from: reminderTime)
        notifications.savePreferences(
            dailyEnabled: dailyRemindersEnabled,
            streakEnabled: streakProtectionEnabled,
            hour: comps.hour ?? 8,
            minute: comps.minute ?? 0
        )

        Task {
            let granted = await notifications.requestAuthorization()
            permissionStatus = notifications.authorizationStatus
            applySchedulesFromPrefs()
            isSaving = false

            if granted || (!dailyRemindersEnabled && !streakProtectionEnabled) {
                HapticsManager.shared.playSuccess()
                showSavedBanner()
            } else {
                HapticsManager.shared.playWarning()
            }
        }
    }

    func showSavedBanner() {
        savedBannerTask?.cancel()
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
            savedBannerVisible = true
        }
        savedBannerTask = Task {
            try? await Task.sleep(for: .seconds(2.2))
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                savedBannerVisible = false
            }
        }
    }
}
