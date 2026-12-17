internal import SwiftUI

struct MainTabView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @State private var tourManager = YogaSpotlightTourManager.shared

    init() {}

    var body: some View {
        @Bindable var app = app
        let palette = themeManager.palette(for: colorScheme)

        ZStack {
            TabView(selection: $app.selectedTab) {
                TodayView()
                    .tabItem { Label("Today", systemImage: "sun.max.fill") }
                    .tag(0)

                ProgramsTabView()
                    .tabItem { Label("Programs", systemImage: "list.bullet.clipboard.fill") }
                    .tag(1)

                SessionStudioView()
                    .tabItem { Label("Practice", systemImage: "figure.yoga") }
                    .tag(2)

                JournalView()
                    .tabItem { Label("Progress", systemImage: "chart.bar.fill") }
                    .tag(3)

                MoreTabView()
                    .tabItem { Label("Profile", systemImage: "person.crop.circle") }
                    .tag(4)
            }
            .tint(palette.primaryAccent)

            YogaSpotlightOverlayView()
        }
        .onPreferenceChange(YogaSpotlightFramePreferenceKey.self) { frames in
            let tourManager = YogaSpotlightTourManager.shared
            guard tourManager.isTourActive else { return }
            for (step, rect) in frames where rect.width > 10 && rect.height > 10 {
                if tourManager.targetFrames[step] != rect {
                    tourManager.targetFrames[step] = rect
                }
            }
        }
        .task {
            try? await Task.sleep(for: .milliseconds(550))
            guard !Task.isCancelled else { return }
            guard app.selectedTab == 0, app.pendingDeepLink == nil else { return }
            YogaSpotlightTourManager.shared.startIfNeeded()
        }
        .onChange(of: tourManager.currentStep) { _, newStep in
            guard tourManager.isTourActive else { return }
            if app.selectedTab != newStep.tabIndex {
                app.selectedTab = newStep.tabIndex
            }
        }
        .onChange(of: tourManager.isTourActive) { _, isActive in
            if isActive {
                let targetTab = tourManager.currentStep.tabIndex
                if app.selectedTab != targetTab {
                    app.selectedTab = targetTab
                }
            } else if app.selectedTab != 0 {
                app.selectedTab = 0
            }
        }
    }
}
