import CoreMotion
import Foundation
import Observation
import UIKit

/// Reference-counted CoreMotion attitude tracker for subtle 3D parallax tilt and specular glare.
@MainActor
@Observable
final class MotionParallaxManager {
    static let shared = MotionParallaxManager()

    private(set) var tiltX: Double = 0
    private(set) var tiltY: Double = 0
    private(set) var activeObserverCount: Int = 0

    #if canImport(CoreMotion) && !os(macOS)
    private let motionManager = CMMotionManager()
    #endif

    init() {}

    // Opt out of Swift 6.2 synthesized isolated deinit, which can abort in swift_task_deinitOnExecutorImpl on Simulator.
    nonisolated deinit {}

    /// Normalizes device roll and pitch (in radians) into clamped `-1...1` tilt axes.
    nonisolated static func normalizedTilt(
        roll: Double,
        pitch: Double,
        referencePitch: Double = 0.65,
        maxRadians: Double = 0.45
    ) -> (x: Double, y: Double) {
        guard roll.isFinite,
              pitch.isFinite,
              referencePitch.isFinite,
              maxRadians.isFinite,
              maxRadians > 0 else {
            return (0, 0)
        }
        let nx = min(1.0, max(-1.0, roll / maxRadians))
        let ny = min(1.0, max(-1.0, (pitch - referencePitch) / maxRadians))
        return (nx, ny)
    }

    /// Registers a visible tilt observer and starts CoreMotion updates on `0 -> 1` when supported.
    func beginObserving() {
        let wasZero = activeObserverCount == 0
        activeObserverCount += 1
        guard wasZero else { return }
        startMotionUpdatesIfAvailable()
    }

    /// Unregisters a tilt observer and stops CoreMotion updates when the last observer disappears.
    func endObserving() {
        activeObserverCount = max(0, activeObserverCount - 1)
        guard activeObserverCount == 0 else { return }
        stopMotionUpdates()
    }

    private func startMotionUpdatesIfAvailable() {
        #if canImport(CoreMotion) && !os(macOS)
        guard !UIAccessibility.isReduceMotionEnabled, motionManager.isDeviceMotionAvailable else { return }
        motionManager.deviceMotionUpdateInterval = 1.0 / 30.0
        motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let motion else { return }
            let roll = motion.attitude.roll
            let pitch = motion.attitude.pitch
            Task { @MainActor [weak self] in
                self?.applyDeviceMotion(roll: roll, pitch: pitch)
            }
        }
        #endif
    }

    private func applyDeviceMotion(roll: Double, pitch: Double) {
        guard activeObserverCount > 0, !UIAccessibility.isReduceMotionEnabled else { return }
        let normalized = Self.normalizedTilt(roll: roll, pitch: pitch)
        let alpha = 0.16
        tiltX += (normalized.x - tiltX) * alpha
        tiltY += (normalized.y - tiltY) * alpha
    }

    private func stopMotionUpdates() {
        #if canImport(CoreMotion) && !os(macOS)
        if motionManager.isDeviceMotionActive {
            motionManager.stopDeviceMotionUpdates()
        }
        #endif
        tiltX = 0
        tiltY = 0
    }
}
