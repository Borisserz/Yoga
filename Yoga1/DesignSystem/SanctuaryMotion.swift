internal import SwiftUI

/// Critically damped Apple Fluid Interface motion tokens (<300ms for routine UI).
enum SanctuaryMotion {
    static let press: Animation = .spring(duration: 0.18, bounce: 0.0)
    static let snappy: Animation = .spring(duration: 0.24, bounce: 0.0)
    static let smooth: Animation = .spring(duration: 0.30, bounce: 0.0)
    static let celebrate: Animation = .spring(duration: 0.32, bounce: 0.18)

    static func resolved(_ animation: Animation, reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : animation
    }
}
