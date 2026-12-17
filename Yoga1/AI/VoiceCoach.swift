import AVFoundation
import Foundation

@MainActor
final class VoiceCoach: NSObject, AVSpeechSynthesizerDelegate {
    static let shared = VoiceCoach()

    private let synthesizer = AVSpeechSynthesizer()
    private var lastSpokenPhrase: String = ""
    private var lastSpokenCue: YogaVoiceCue?
    private var lastSpokenTime: Date = .distantPast
    private var activeUtterance: AVSpeechUtterance?
    private(set) var isDuckingForSpeech: Bool = false

    private override init() {
        super.init()
        synthesizer.delegate = self
    }

    // Opt out of Swift 6.2 synthesized isolated deinit, which aborts in swift_task_deinitOnExecutorImpl on iOS 26.3 Simulator.
    nonisolated deinit {}

    func speak(_ text: String, force: Bool = false) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let settings = YogaAudioEngine.shared.settings
        let effectiveVolume = YogaAudioEngine.effectiveGain(forSlider: settings.voiceVolume, isMuted: settings.isMuted)
        guard !settings.isMuted, settings.voiceVolume > 0.001, effectiveVolume > 0 else { return }

        // Prevent spamming the same phrase within 3 seconds unless forced
        if !force && trimmed == lastSpokenPhrase && Date().timeIntervalSince(lastSpokenTime) < 3.0 {
            return
        }

        lastSpokenCue = nil
        speakWithSynthesizer(trimmed, volume: effectiveVolume)
    }

    /// Speaks a bundled active-locale studio voice clip when available, falling back to `AVSpeechSynthesizer`
    /// with `fallbackText` in the user's preferred language when no matching studio clip is bundled.
    func speak(cue: YogaVoiceCue, fallbackText: String, force: Bool = false) {
        let settings = YogaAudioEngine.shared.settings
        let effectiveVolume = YogaAudioEngine.effectiveGain(forSlider: settings.voiceVolume, isMuted: settings.isMuted)
        guard !settings.isMuted, settings.voiceVolume > 0.001, effectiveVolume > 0 else { return }

        if !force && lastSpokenCue == cue && Date().timeIntervalSince(lastSpokenTime) < 3.0 {
            return
        }

        stopSynthesizer()

        if YogaAudioEngine.shared.playVoice(cue, fallbackSpeech: nil) {
            lastSpokenCue = cue
            lastSpokenPhrase = fallbackText.trimmingCharacters(in: .whitespacesAndNewlines)
            lastSpokenTime = Date()
            return
        }

        let trimmed = fallbackText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        lastSpokenCue = cue
        speakWithSynthesizer(trimmed, volume: effectiveVolume)
    }

    func stopSpeech() {
        stopSynthesizer()
        YogaAudioEngine.shared.stopVoice()
    }

    func stopSynthesizer() {
        if activeUtterance != nil || synthesizer.isSpeaking {
            activeUtterance = nil
            synthesizer.stopSpeaking(at: .immediate)
        }
        endDuckingForSpeechIfNeeded()
    }

    // MARK: - AVSpeechSynthesizerDelegate

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let box = UncheckedUtteranceBox(utterance)
        Task { @MainActor [weak self] in
            self?.handleUtteranceEnded(box.utterance)
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        let box = UncheckedUtteranceBox(utterance)
        Task { @MainActor [weak self] in
            self?.handleUtteranceEnded(box.utterance)
        }
    }
}

nonisolated private struct UncheckedUtteranceBox: @unchecked Sendable {
    let utterance: AVSpeechUtterance
    init(_ utterance: AVSpeechUtterance) { self.utterance = utterance }
}

// MARK: - Private Helpers

private extension VoiceCoach {
    func speakWithSynthesizer(_ text: String, volume: Float) {
        YogaAudioEngine.shared.stopVoice()
        stopSynthesizer()

        // Let YogaAudioEngine own session policy; configure lazily without .duckOthers only if engine is not yet active.
        if !YogaAudioEngine.shared.isEngineStarted {
            let session = AVAudioSession.sharedInstance()
            try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try? session.setActive(true)
        }

        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = bestAvailableVoice(isRussian: AppLocale.isRussian)
        utterance.rate = 0.48
        utterance.pitchMultiplier = 1.0
        utterance.volume = volume

        activeUtterance = utterance
        beginDuckingForSpeechIfNeeded()
        synthesizer.speak(utterance)

        lastSpokenPhrase = text
        lastSpokenTime = Date()
    }

    func bestAvailableVoice(isRussian: Bool) -> AVSpeechSynthesisVoice? {
        let prefix = isRussian ? "ru" : "en"
        let candidates = AVSpeechSynthesisVoice.speechVoices().filter {
            $0.language.lowercased().hasPrefix(prefix)
        }
        if let premium = candidates.first(where: { $0.quality == .premium }) {
            return premium
        }
        if let enhanced = candidates.first(where: { $0.quality == .enhanced }) {
            return enhanced
        }
        let fallbackCode = isRussian ? "ru-RU" : (Locale.preferredLanguages.first ?? "en-US")
        return AVSpeechSynthesisVoice(language: fallbackCode)
            ?? AVSpeechSynthesisVoice(language: "en-US")
    }

    func handleUtteranceEnded(_ utterance: AVSpeechUtterance) {
        guard activeUtterance === utterance else { return }
        activeUtterance = nil
        endDuckingForSpeechIfNeeded()
    }

    func beginDuckingForSpeechIfNeeded() {
        guard !isDuckingForSpeech else { return }
        isDuckingForSpeech = true
        YogaAudioEngine.shared.beginDucking()
    }

    func endDuckingForSpeechIfNeeded() {
        guard isDuckingForSpeech else { return }
        isDuckingForSpeech = false
        YogaAudioEngine.shared.endDucking()
    }
}
