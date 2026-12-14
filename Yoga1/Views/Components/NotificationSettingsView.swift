internal import SwiftUI
import UserNotifications

struct NotificationSettingsView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    // WorkoutTracker Settings pattern: toggles persist immediately via UserDefaults.
    @AppStorage(NotificationManager.PrefKey.dailyEnabled) private var dailyRemindersEnabled = true
    @AppStorage(NotificationManager.PrefKey.streakEnabled) private var streakProtectionEnabled = true

    @State private var reminderTime = Date()
    @State private var animateBackground = false
    @State private var permissionStatus: UNAuthorizationStatus = .notDetermined
    @State private var isSaving = false

    private var notifications: NotificationManager { NotificationManager.shared }

    init() {}

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let ctaForeground: Color = palette.isDark ? .black : .white

        ZStack {
            SanctuaryBackdropView(animate: animateBackground)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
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

                    permissionStatusCard(palette: palette)

                    VStack(alignment: .leading, spacing: 16) {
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
                                    let comps = Calendar.current.dateComponents([.hour, .minute], from: newValue)
                                    notifications.reminderHour = comps.hour ?? 8
                                    notifications.reminderMinute = comps.minute ?? 0
                                    applySchedulesFromPrefs()
                                }

                            let habitualHour = notifications.habitualHour(from: app.sessions)
                            Text(String(format: "Your practice sweet-spot is typically around %02d:00.", habitualHour))
                                .font(.caption2)
                                .italic()
                                .foregroundStyle(palette.textSecondary)
                        }
                    }
                    .padding(18)
                    .sanctuaryGlass(cornerRadius: 20)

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

                    Spacer()

                    Button {
                        saveSettings()
                    } label: {
                        HStack {
                            if isSaving {
                                ProgressView()
                                    .tint(ctaForeground)
                                    .padding(.trailing, 8)
                            }
                            Text(isSaving ? "Saving..." : "Save preferences")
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
                .padding()
            }
        }
        .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            animateBackground = true
            loadCurrentSettings()
        }
    }

    private func permissionStatusCard(palette: SanctuaryPalette) -> some View {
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
        }
        .padding(16)
        .sanctuaryGlass(cornerRadius: 18)
    }

    private var permissionIcon: String {
        switch permissionStatus {
        case .authorized, .provisional, .ephemeral: return "checkmark.bell.fill"
        case .denied: return "bell.slash.fill"
        default: return "bell.badge"
        }
    }

    private func permissionColor(palette: SanctuaryPalette) -> Color {
        switch permissionStatus {
        case .authorized, .provisional, .ephemeral: return .green
        case .denied: return .orange
        default: return palette.primaryAccent
        }
    }

    private var permissionTitle: String {
        switch permissionStatus {
        case .authorized, .provisional, .ephemeral: return "Notifications Allowed"
        case .denied: return "Notifications Off"
        default: return "Permission Needed"
        }
    }

    private var permissionSubtitle: String {
        switch permissionStatus {
        case .authorized, .provisional, .ephemeral:
            return "Reminders can be delivered on schedule."
        case .denied:
            return "Enable Yoga in Settings → Notifications to receive reminders."
        default:
            return "Save preferences to request notification access."
        }
    }

    private func loadCurrentSettings() {
        var comps = DateComponents()
        if notifications.hasSavedReminderTime {
            comps.hour = notifications.reminderHour
            comps.minute = notifications.reminderMinute
        } else {
            comps.hour = notifications.habitualHour(from: app.sessions)
            comps.minute = 0
        }
        reminderTime = Calendar.current.date(from: comps) ?? Date()

        Task {
            await notifications.refreshPermissionStatus()
            await MainActor.run {
                permissionStatus = notifications.authorizationStatus
            }
        }
    }

    private func applySchedulesFromPrefs() {
        notifications.refreshSchedules(
            sessions: app.sessions,
            streakDays: app.streakDays,
            practicedToday: app.practicedToday
        )
    }

    private func saveSettings() {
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
            _ = await notifications.requestAuthorization()
            await MainActor.run {
                permissionStatus = notifications.authorizationStatus
                applySchedulesFromPrefs()
                isSaving = false
                HapticsManager.shared.playSuccess()
            }
        }
    }
}
