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
    @ObservationIgnored nonisolated(unsafe) private var resignObserver: NSObjectProtocol?
    @ObservationIgnored nonisolated(unsafe) private var activeObserver: NSObjectProtocol?

    init() {
        resignObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.willResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.stopMotionUpdates()
            }
        }
        activeObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.activeObserverCount > 0 else { return }
                self.startMotionUpdatesIfAvailable()
            }
        }
    }

    // Opt out of Swift 6.2 synthesized isolated deinit, which can abort in swift_task_deinitOnExecutorImpl on Simulator.
    nonisolated deinit {
        if let resignObserver {
            NotificationCenter.default.removeObserver(resignObserver)
        }
        if let activeObserver {
            NotificationCenter.default.removeObserver(activeObserver)
        }
    }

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

    private var baselinePitch: Double?
    private var reduceMotionObserver: NSObjectProtocol?

    private func startMotionUpdatesIfAvailable() {
        #if canImport(CoreMotion) && !os(macOS)
        guard !UIAccessibility.isReduceMotionEnabled,
              !motionManager.isDeviceMotionActive,
              motionManager.isDeviceMotionAvailable else { return }
        baselinePitch = nil
        if reduceMotionObserver == nil {
            reduceMotionObserver = NotificationCenter.default.addObserver(
                forName: UIAccessibility.reduceMotionStatusDidChangeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated {
                    if UIAccessibility.isReduceMotionEnabled {
                        self?.stopMotionUpdates()
                    }
                }
            }
        }
        motionManager.deviceMotionUpdateInterval = 1.0 / 30.0
        motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let motion else { return }
            let roll = motion.attitude.roll
            let pitch = motion.attitude.pitch
            MainActor.assumeIsolated {
                self?.applyDeviceMotion(roll: roll, pitch: pitch)
            }
        }
        #endif
    }

    private func applyDeviceMotion(roll: Double, pitch: Double) {
        guard activeObserverCount > 0, !UIAccessibility.isReduceMotionEnabled else { return }
        if baselinePitch == nil {
            baselinePitch = pitch
        }
        let normalized = Self.normalizedTilt(
            roll: roll,
            pitch: pitch,
            referencePitch: baselinePitch ?? 0.52
        )
        let alpha = 0.16
        let nextX = tiltX + (normalized.x - tiltX) * alpha
        let nextY = tiltY + (normalized.y - tiltY) * alpha
        if abs(nextX - tiltX) > 0.0025 {
            tiltX = nextX
        }
        if abs(nextY - tiltY) > 0.0025 {
            tiltY = nextY
        }
    }

    private func stopMotionUpdates() {
        #if canImport(CoreMotion) && !os(macOS)
        if motionManager.isDeviceMotionActive {
            motionManager.stopDeviceMotionUpdates()
        }
        #endif
        if let observer = reduceMotionObserver {
            NotificationCenter.default.removeObserver(observer)
            reduceMotionObserver = nil
        }
        baselinePitch = nil
        tiltX = 0
        tiltY = 0
    }
}
