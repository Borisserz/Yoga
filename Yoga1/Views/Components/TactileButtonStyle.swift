internal import SwiftUI

/// Crisp Apple-native press feedback (0.97 scale, critically damped 180ms spring).
struct TactileButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(reduceMotion ? 1.0 : (configuration.isPressed ? 0.97 : 1.0))
            .opacity(configuration.isPressed ? (reduceMotion ? 0.72 : 0.92) : 1.0)
            .animation(
                SanctuaryMotion.resolved(SanctuaryMotion.press, reduceMotion: reduceMotion),
                value: configuration.isPressed
            )
    }
}

extension ButtonStyle where Self == TactileButtonStyle {
    static var tactile: TactileButtonStyle { TactileButtonStyle() }
}
