#if canImport(ActivityKit)
import ActivityKit
#endif
import SwiftUI
import WidgetKit

@main
struct Yoga1WidgetsBundle: WidgetBundle {
    var body: some Widget {
        SanctuaryProgressWidget()
        #if canImport(ActivityKit)
        PracticeLiveActivityWidget()
        #endif
    }
}
