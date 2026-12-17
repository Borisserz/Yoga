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

    private struct HourMinute: Equatable {
        let hour: Int
        let minute: Int
    }

    @State private var reminderTime = Date()
    @State private var permissionStatus: UNAuthorizationStatus = .notDetermined
    @State private var isSaving = false
    @State private var hydratedHourMinute: HourMinute?
    @State private var savedBannerVisible = false
    @State private var savedBannerTask: Task<Void, Never>?
    @State private var permissionTask: Task<Void, Never>?
    @State private var saveTask: Task<Void, Never>?
    @State private var isDisappeared = false

    private var notifications: NotificationManager { NotificationManager.shared }

    init() {}

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        ZStack {
            SanctuaryBackdropView(animate: false)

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
            isDisappeared = false
            loadCurrentSettings()
        }
        .onDisappear {
            isDisappeared = true
            permissionTask?.cancel()
            saveTask?.cancel()
            savedBannerTask?.cancel()
        }
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .active else { return }
            let appState = app
            permissionTask?.cancel()
            permissionTask = Task {
                await notifications.refreshPermissionStatus()
                guard !Task.isCancelled, !isDisappeared else { return }
                permissionStatus = notifications.authorizationStatus
                appState.refreshReminders()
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
                .accessibilityHidden(true)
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
        let sweetSpotDate = Calendar.current.date(
            bySettingHour: habitualHour,
            minute: 0,
            second: 0,
            of: Date()
        ) ?? Date()
        let timeText = sweetSpotDate.formatted(date: .omitted, time: .shortened)

        return VStack(alignment: .leading, spacing: 16) {
            Toggle(isOn: $dailyRemindersEnabled) {
                HStack(spacing: 12) {
                    Image(systemName: "clock.fill")
                        .foregroundStyle(palette.primaryAccent)
                        .accessibilityHidden(true)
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
            .onChange(of: dailyRemindersEnabled) { _, isOn in
                handleToggleChanged(isOn: isOn)
            }

            if dailyRemindersEnabled {
                Divider().overlay(palette.border)

                DatePicker("Reminder Time", selection: $reminderTime, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.compact)
                    .tint(palette.primaryAccent)
                    .foregroundStyle(palette.textPrimary)
                    .onChange(of: reminderTime) { _, newValue in
                        let comps = Calendar.current.dateComponents([.hour, .minute], from: newValue)
                        let hour = comps.hour ?? 8
                        let minute = comps.minute ?? 0
                        let selected = HourMinute(hour: hour, minute: minute)
                        if hydratedHourMinute == selected { return }
                        hydratedHourMinute = selected
                        notifications.reminderHour = hour
                        notifications.reminderMinute = minute
                        applySchedulesFromPrefs()
                    }

                Text(L("Your practice sweet-spot is typically around %@.", timeText))
                    .font(.caption2)
                    .italic()
                    .foregroundStyle(palette.textSecondary)
            }
        }
        .padding(18)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }

    func streakShieldCard(palette: SanctuaryPalette) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Toggle(isOn: $streakProtectionEnabled) {
                HStack(spacing: 12) {
                    Image(systemName: "flame.fill")
                        .foregroundStyle(palette.secondaryAccent)
                        .accessibilityHidden(true)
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
            .onChange(of: streakProtectionEnabled) { _, isOn in
                handleToggleChanged(isOn: isOn)
            }
        }
        .padding(18)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }

    func savedConfirmationPill(palette: SanctuaryPalette) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .accessibilityHidden(true)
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
                .accessibilityHidden(true)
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
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .background(palette.primaryAccent, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.tactile)
            }
        }
        .padding(16)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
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
        let hour = notifications.hasSavedReminderTime
            ? notifications.reminderHour
            : notifications.habitualHour(from: app.sessions, preferredTimeKey: app.preferredTimeKey)
        let minute = notifications.hasSavedReminderTime ? notifications.reminderMinute : 0
        hydratedHourMinute = HourMinute(hour: hour, minute: minute)
        reminderTime = Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date()

        permissionTask?.cancel()
        permissionTask = Task {
            await notifications.refreshPermissionStatus()
            guard !Task.isCancelled, !isDisappeared else { return }
            permissionStatus = notifications.authorizationStatus
        }
    }

    func handleToggleChanged(isOn: Bool) {
        if isOn && permissionStatus == .notDetermined {
            Task {
                _ = await notifications.requestAuthorization()
                guard !Task.isCancelled, !isDisappeared else { return }
                permissionStatus = notifications.authorizationStatus
                applySchedulesFromPrefs()
            }
        } else {
            applySchedulesFromPrefs()
        }
    }

    func applySchedulesFromPrefs() {
        app.refreshReminders()
    }

    func saveSettings() {
        guard !isSaving else { return }
        let appState = app
        isSaving = true
        HapticsManager.shared.playLightImpact()

        let comps = Calendar.current.dateComponents([.hour, .minute], from: reminderTime)
        notifications.savePreferences(
            dailyEnabled: dailyRemindersEnabled,
            streakEnabled: streakProtectionEnabled,
            hour: comps.hour ?? 8,
            minute: comps.minute ?? 0
        )

        let needsPermission = dailyRemindersEnabled || streakProtectionEnabled
        saveTask?.cancel()
        saveTask = Task {
            let granted: Bool
            if needsPermission {
                granted = await notifications.requestAuthorization()
            } else {
                await notifications.refreshPermissionStatus()
                granted = true
            }
            guard !Task.isCancelled, !isDisappeared else { return }
            permissionStatus = notifications.authorizationStatus
            appState.refreshReminders()
            isSaving = false

            if granted {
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
        AccessibilityNotification.Announcement(L("Preferences saved")).post()
        savedBannerTask = Task {
            try? await Task.sleep(for: .seconds(2.2))
            guard !Task.isCancelled, !isDisappeared else { return }
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                savedBannerVisible = false
            }
        }
    }
}
