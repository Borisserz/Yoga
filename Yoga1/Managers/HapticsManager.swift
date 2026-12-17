import CoreHaptics
import UIKit

@MainActor
final class HapticsManager {
    static let shared = HapticsManager()

    private var engine: CHHapticEngine?
    private var activePlayer: CHHapticPatternPlayer?
    private var engineLifecycleToken: UInt64 = 0
    private(set) var isEngineStarted: Bool = false

    private init() {}

    // Opt out of Swift 6.2 synthesized isolated deinit, which aborts in swift_task_deinitOnExecutorImpl on iOS 26.3 Simulator.
    nonisolated deinit {}

    // MARK: - Legacy UIKit Haptics

    func playSelection() {
        let generator = UISelectionFeedbackGenerator()
        generator.prepare()
        generator.selectionChanged()
    }

    func playLightImpact() {
        triggerImpact(.light)
    }

    func playMediumImpact() {
        triggerImpact(.medium)
    }

    func playHeavyImpact() {
        triggerImpact(.heavy)
    }

    func playSuccess() {
        triggerNotification(.success)
    }

    func playWarning() {
        triggerNotification(.warning)
    }

    // MARK: - CoreHaptics Synchronized Patterns

    func playBreathInhale(duration: TimeInterval) {
        let clamped = max(0.4, min(duration, 10.0))
        let event = CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.15)
            ],
            relativeTime: 0,
            duration: clamped
        )
        let intensityCurve = CHHapticParameterCurve(
            parameterID: .hapticIntensityControl,
            controlPoints: [
                .init(relativeTime: 0, value: 0.15),
                .init(relativeTime: clamped, value: 0.55)
            ],
            relativeTime: 0
        )
        let sharpnessCurve = CHHapticParameterCurve(
            parameterID: .hapticSharpnessControl,
            controlPoints: [
                .init(relativeTime: 0, value: 0.0),
                .init(relativeTime: clamped, value: 0.20)
            ],
            relativeTime: 0
        )
        playPattern(events: [event], parameterCurves: [intensityCurve, sharpnessCurve]) { [weak self] in
            self?.playLightImpact()
        }
    }

    func playBreathHold() {
        let event = CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.35),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.20)
            ],
            relativeTime: 0
        )
        playPattern(events: [event], parameterCurves: []) { [weak self] in
            self?.playLightImpact()
        }
    }

    func playBreathExhale(duration: TimeInterval) {
        let clamped = max(0.4, min(duration, 10.0))
        let event = CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.30)
            ],
            relativeTime: 0,
            duration: clamped
        )
        let intensityCurve = CHHapticParameterCurve(
            parameterID: .hapticIntensityControl,
            controlPoints: [
                .init(relativeTime: 0, value: 0.50),
                .init(relativeTime: clamped, value: 0.10)
            ],
            relativeTime: 0
        )
        let sharpnessCurve = CHHapticParameterCurve(
            parameterID: .hapticSharpnessControl,
            controlPoints: [
                .init(relativeTime: 0, value: 0.0),
                .init(relativeTime: clamped, value: -0.20)
            ],
            relativeTime: 0
        )
        playPattern(events: [event], parameterCurves: [intensityCurve, sharpnessCurve]) { [weak self] in
            self?.playLightImpact()
        }
    }

    func playPoseLockOn() {
        let crispEdge = CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.55),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.70)
            ],
            relativeTime: 0
        )
        let warmSettle = CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.85),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.45)
            ],
            relativeTime: 0.085
        )
        playPattern(events: [crispEdge, warmSettle], parameterCurves: []) { [weak self] in
            self?.playMediumImpact()
        }
    }

    func playStageEvolution() {
        let tap1 = CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.45),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.35)
            ],
            relativeTime: 0
        )
        let tap2 = CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.68),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.55)
            ],
            relativeTime: 0.11
        )
        let tap3 = CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.92),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.75)
            ],
            relativeTime: 0.22
        )
        let sustain = CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.45)
            ],
            relativeTime: 0.25,
            duration: 0.45
        )
        let sustainEnvelope = CHHapticParameterCurve(
            parameterID: .hapticIntensityControl,
            controlPoints: [
                .init(relativeTime: 0.0, value: 1.0),
                .init(relativeTime: 0.249, value: 1.0),
                .init(relativeTime: 0.25, value: 0.65),
                .init(relativeTime: 0.70, value: 0.05)
            ],
            relativeTime: 0
        )
        playPattern(events: [tap1, tap2, tap3, sustain], parameterCurves: [sustainEnvelope]) { [weak self] in
            self?.playSuccess()
        }
    }
}

// MARK: - Private Engine & Fallback Helpers

private extension HapticsManager {
    func triggerImpact(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.prepare()
        generator.impactOccurred()
    }

    func triggerNotification(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(type)
    }

    func ensureEngineReady() -> CHHapticEngine? {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return nil }
        if engine == nil {
            do {
                let newEngine = try CHHapticEngine()
                newEngine.playsHapticsOnly = true
                newEngine.isAutoShutdownEnabled = true
                newEngine.resetHandler = { [weak self] in
                    Task { @MainActor [weak self] in
                        self?.handleEngineReset()
                    }
                }
                engine = newEngine
            } catch {
                return nil
            }
        }
        guard let engine else { return nil }
        if !isEngineStarted {
            do {
                try startEngine(engine)
            } catch {
                isEngineStarted = false
                return nil
            }
        }
        return engine
    }

    func startEngine(_ engine: CHHapticEngine) throws {
        engineLifecycleToken &+= 1
        let token = engineLifecycleToken
        engine.stoppedHandler = { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleEngineStopped(token: token)
            }
        }
        try engine.start()
        isEngineStarted = true
    }

    func playPattern(
        events: [CHHapticEvent],
        parameterCurves: [CHHapticParameterCurve],
        fallback: () -> Void
    ) {
        guard let engine = ensureEngineReady() else {
            fallback()
            return
        }
        do {
            try? activePlayer?.stop(atTime: CHHapticTimeImmediate)
            let pattern = try CHHapticPattern(events: events, parameterCurves: parameterCurves)
            let player = try engine.makePlayer(with: pattern)
            activePlayer = player
            do {
                try player.start(atTime: CHHapticTimeImmediate)
            } catch {
                try startEngine(engine)
                try player.start(atTime: CHHapticTimeImmediate)
            }
        } catch {
            isEngineStarted = false
            activePlayer = nil
            fallback()
        }
    }

    func handleEngineReset() {
        isEngineStarted = false
        activePlayer = nil
        guard let engine else { return }
        do {
            try startEngine(engine)
        } catch {
            isEngineStarted = false
        }
    }

    func handleEngineStopped(token: UInt64) {
        guard token == engineLifecycleToken else { return }
        isEngineStarted = false
        activePlayer = nil
    }
}
