internal import SwiftUI

/// Ambient theme-aware backdrop respecting Day/Night sanctuary palette and Reduce Motion.
struct AnimatedGradientBackground: View {
    @Binding var animate: Bool

    var body: some View {
        SanctuaryBackdropView(animate: animate)
    }
}
