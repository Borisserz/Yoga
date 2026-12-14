import Foundation

/// Backward-compatible ambient playback facade forwarding to `YogaAudioEngine.shared`.
@MainActor
final class AudioManager {
    static let shared = AudioManager()

    private init() {}

    nonisolated deinit {}

    /// True when file ambient or procedural pad can be attempted.
    var isAmbientAvailable: Bool { true }

    /// True when the active soundscape resource is present in the app bundle.
    var hasBundledAmbientFile: Bool {
        AudioResourceLocator.url(forResource: YogaAudioEngine.shared.settings.selectedSoundscape.rawValue) != nil
    }

    var isPlaying: Bool {
        YogaAudioEngine.shared.isAmbiencePlaying
    }

    /// Starts ambient if not already playing. Returns `true` only when audible.
    @discardableResult
    func playAmbient() -> Bool {
        YogaAudioEngine.shared.playAmbience()
    }

    func pauseAmbient() {
        YogaAudioEngine.shared.pauseAmbience()
    }

    /// Toggles ambient loop. Returns `true` only when sound is actively playing.
    @discardableResult
    func toggleAmbientSound() -> Bool {
        if isPlaying {
            pauseAmbient()
            return false
        }
        return playAmbient()
    }

    func stop() {
        YogaAudioEngine.shared.stopAmbience()
    }
}
