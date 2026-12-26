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
                Tab("Today", systemImage: "sun.max.fill", value: 0) {
                    TodayView()
                }

                Tab("Programs", systemImage: "rectangle.stack.fill", value: 1) {
                    ProgramsTabView()
                }

                Tab("Practice", systemImage: "figure.yoga", value: 2) {
                    SessionStudioView()
                }

                Tab("Progress", systemImage: "chart.bar.xaxis", value: 3) {
                    JournalView()
                }

                Tab("Profile", systemImage: "person.crop.circle", value: 4) {
                    MoreTabView()
                }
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
