internal import SwiftUI
import UserNotifications

struct NotificationSettingsView: View {
    @Environment(AppState.self) private var app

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
        ZStack {
            AnimatedGradientBackground(animate: $animateBackground)

            ScrollView {
                VStack(spacing: 20) {
                    VStack(spacing: 8) {
                        Image(systemName: "bell.badge.fill")
                            .font(.system(size: 40))
                            .foregroundStyle(.mint)
                        Text("Stay Mindful")
                            .font(.title2.bold())
                            .foregroundStyle(.white)
                        Text("Set quiet reminders to keep your practice regular.")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.6))
                            .multilineTextAlignment(.center)
                    }
                    .padding(.vertical, 10)

                    permissionStatusCard

                    VStack(alignment: .leading, spacing: 16) {
                        Toggle(isOn: $dailyRemindersEnabled) {
                            HStack(spacing: 12) {
                                Image(systemName: "clock.fill")
                                    .foregroundStyle(.mint)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Daily Practice Reminder")
                                        .font(.headline)
                                        .foregroundStyle(.white)
                                    Text("Nudge yourself when it's time to flow")
                                        .font(.caption2)
                                        .foregroundStyle(.white.opacity(0.5))
                                }
                            }
                        }
                        .tint(.mint)
                        .onChange(of: dailyRemindersEnabled) { _, _ in
                            applySchedulesFromPrefs()
                        }

                        if dailyRemindersEnabled {
                            Divider()
                                .background(Color.white.opacity(0.1))

                            DatePicker("Reminder Time", selection: $reminderTime, displayedComponents: .hourAndMinute)
                                .datePickerStyle(.compact)
                                .tint(.mint)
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
                                .foregroundStyle(.white.opacity(0.5))
                        }
                    }
                    .padding(18)
                    .background(Color.white.opacity(0.05))
                    .cornerRadius(20)
                    .overlay(
                        RoundedRectangle(cornerRadius: 20)
                            .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
                    )

                    VStack(alignment: .leading, spacing: 16) {
                        Toggle(isOn: $streakProtectionEnabled) {
                            HStack(spacing: 12) {
                                Image(systemName: "flame.fill")
                                    .foregroundStyle(.orange)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Streak Shield")
                                        .font(.headline)
                                        .foregroundStyle(.white)
                                    Text("Evening nudge if your streak is at risk")
                                        .font(.caption2)
                                        .foregroundStyle(.white.opacity(0.5))
                                }
                            }
                        }
                        .tint(.mint)
                        .onChange(of: streakProtectionEnabled) { _, _ in
                            applySchedulesFromPrefs()
                        }
                    }
                    .padding(18)
                    .background(Color.white.opacity(0.05))
                    .cornerRadius(20)
                    .overlay(
                        RoundedRectangle(cornerRadius: 20)
                            .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
                    )

                    Spacer()

                    Button {
                        saveSettings()
                    } label: {
                        HStack {
                            if isSaving {
                                ProgressView()
                                    .tint(.black)
                                    .padding(.trailing, 8)
                            }
                            Text(isSaving ? "Saving..." : "Save preferences")
                                .font(.headline.bold())
                        }
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.mint, in: Capsule())
                        .shadow(color: Color.mint.opacity(0.3), radius: 8, y: 4)
                    }
                    .buttonStyle(.tactile)
                    .disabled(isSaving)
                    .padding(.top, 10)
                }
                .padding()
            }
        }
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            animateBackground = true
            loadCurrentSettings()
        }
    }

    private var permissionStatusCard: some View {
        HStack(spacing: 14) {
            Image(systemName: permissionIcon)
                .font(.title2)
                .foregroundStyle(permissionColor)
            VStack(alignment: .leading, spacing: 2) {
                Text(permissionTitle)
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)
                Text(permissionSubtitle)
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.55))
            }
            Spacer()
        }
        .padding(16)
        .background(Color.white.opacity(0.05))
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
        )
    }

    private var permissionIcon: String {
        switch permissionStatus {
        case .authorized, .provisional, .ephemeral: return "checkmark.bell.fill"
        case .denied: return "bell.slash.fill"
        default: return "bell.badge"
        }
    }

    private var permissionColor: Color {
        switch permissionStatus {
        case .authorized, .provisional, .ephemeral: return .green
        case .denied: return .orange
        default: return .mint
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
