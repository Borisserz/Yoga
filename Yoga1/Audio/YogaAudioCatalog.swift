@preconcurrency import AVFoundation
import Foundation

/// Curated ambient soundscapes bundled in `Yoga1/Resources/Audio/`.
enum YogaSoundscape: String, CaseIterable, Identifiable, Codable, Sendable {
    case templeRain = "amb_temple_rain"
    case cedarForest = "amb_cedar_forest"
    case tibetanBowls = "amb_tibetan_bowls"
    case oceanDusk = "amb_ocean_dusk"
    case morningBirds = "amb_morning_birds"
    case nightCosmos = "amb_night_cosmos"

    var id: String { rawValue }

    var titleKey: String {
        "audio.soundscape.\(rawValue.replacingOccurrences(of: "amb_", with: ""))"
    }

    var title: String { L(titleKey) }

    var symbolName: String {
        switch self {
        case .templeRain: return "cloud.rain.fill"
        case .cedarForest: return "tree.fill"
        case .tibetanBowls: return "bell.fill"
        case .oceanDusk: return "water.waves"
        case .morningBirds: return "sun.horizon.fill"
        case .nightCosmos: return "moon.stars.fill"
        }
    }

    /// Fallback dual-oscillator drone frequencies (Hz) used if an audio file cannot be loaded.
    var proceduralFrequencies: (Float, Float) {
        switch self {
        case .templeRain: return (110.0, 164.81)
        case .cedarForest: return (98.0, 146.83)
        case .tibetanBowls: return (130.81, 196.0)
        case .oceanDusk: return (82.41, 123.47)
        case .morningBirds: return (146.83, 220.0)
        case .nightCosmos: return (65.41, 98.0)
        }
    }
}

/// Bundled sound effects routed to either the SFX bus or Breath Cue bus.
enum YogaSFX: String, CaseIterable, Sendable {
    case bowlStart = "sfx_bowl_start"
    case bowlEnd = "sfx_bowl_end"
    case woodChime = "sfx_wood_chime"
    case lockOn = "sfx_lock_on"
    case holdComplete = "sfx_hold_complete"
    case breathInhale = "sfx_breath_inhale"
    case breathHold = "sfx_breath_hold"
    case breathExhale = "sfx_breath_exhale"
    case stageUp = "sfx_stage_up"
    case trophyUnlock = "sfx_trophy_unlock"
    case uiTap = "sfx_ui_tap"
    case uiToggle = "sfx_ui_toggle"
    case sessionComplete = "sfx_session_complete"
    case countdownTick = "sfx_countdown_tick"

    static let defaultCooldown: TimeInterval = 0.045

    var ducksAmbience: Bool {
        switch self {
        case .bowlStart, .bowlEnd, .holdComplete, .stageUp, .trophyUnlock, .sessionComplete:
            return true
        case .woodChime, .lockOn, .breathInhale, .breathHold, .breathExhale, .uiTap, .uiToggle, .countdownTick:
            return false
        }
    }

    var usesBreathBus: Bool {
        switch self {
        case .breathInhale, .breathHold, .breathExhale:
            return true
        default:
            return false
        }
    }

    var allowsPitchJitter: Bool {
        switch self {
        case .woodChime, .lockOn, .uiTap, .uiToggle, .countdownTick:
            return true
        case .bowlStart, .bowlEnd, .holdComplete, .breathInhale, .breathHold, .breathExhale,
             .stageUp, .trophyUnlock, .sessionComplete:
            return false
        }
    }

    var cooldown: TimeInterval { Self.defaultCooldown }
}

/// Spoken guidance cues bundled in `en` and `ru`.
enum YogaVoiceCue: Equatable, Hashable, Sendable {
    case pose(String)
    case poseGuide(String)
    case breathInhale
    case breathHold
    case breathExhale
    case holdComplete
    case sessionComplete
    case meditationIntro(String)
    case cameraStepInFrame
    case cameraGreatForm
    case cameraPrepStepBack

    var suffix: String {
        switch self {
        case .pose(let key): return "pose_\(key)"
        case .poseGuide(let key): return "guide_\(key)"
        case .breathInhale: return "breath_inhale"
        case .breathHold: return "breath_hold"
        case .breathExhale: return "breath_exhale"
        case .holdComplete: return "hold_complete"
        case .sessionComplete: return "session_complete"
        case .meditationIntro(let key): return "med_\(key)_intro"
        case .cameraStepInFrame: return "cam_step_in_frame"
        case .cameraGreatForm: return "cam_great_form"
        case .cameraPrepStepBack: return "cam_prep_step_back"
        }
    }

    var isCacheable: Bool {
        switch self {
        case .breathInhale, .breathHold, .breathExhale,
             .holdComplete, .sessionComplete,
             .cameraStepInFrame, .cameraGreatForm, .cameraPrepStepBack:
            return true
        case .pose, .poseGuide, .meditationIntro:
            return false
        }
    }
}

/// Resolves localized voice asset names from preferred system languages.
enum AudioLocaleResolver {
    static func languageCode(for preferredLanguages: [String]? = nil) -> String {
        if let preferredLanguages {
            guard let first = preferredLanguages.first?.lowercased() else { return "en" }
            return first.hasPrefix("ru") ? "ru" : "en"
        }
        return AppLocale.languageCode
    }

    static func resourceName(for cue: YogaVoiceCue, preferredLanguages: [String]? = nil) -> String {
        "voice_\(languageCode(for: preferredLanguages))_\(cue.suffix)"
    }

    static func localizedCandidateNames(
        for cue: YogaVoiceCue,
        preferredLanguages: [String]? = nil
    ) -> [String] {
        let primary = resourceName(for: cue, preferredLanguages: preferredLanguages)
        let english = "voice_en_\(cue.suffix)"
        return primary == english ? [english] : [primary, english]
    }
}

/// Locates bundled audio files across root and audio subdirectories.
nonisolated enum AudioResourceLocator {
    static func url(forResource name: String, withExtension ext: String = "m4a", in bundle: Bundle = .main) -> URL? {
        if let rootURL = bundle.url(forResource: name, withExtension: ext) { return rootURL }
        if let nestedURL = bundle.url(forResource: name, withExtension: ext, subdirectory: "Resources/Audio") { return nestedURL }
        if let audioURL = bundle.url(forResource: name, withExtension: ext, subdirectory: "Audio") { return audioURL }
        return nil
    }
}

/// Persisted mixer levels and audio preferences.
struct AudioMixerSettings: Codable, Equatable, Sendable {
    var ambienceVolume: Double
    var voiceVolume: Double
    var sfxVolume: Double
    var breathCueVolume: Double
    var isMuted: Bool
    var selectedSoundscape: YogaSoundscape
    var respectExternalAudio: Bool

    init(
        ambienceVolume: Double = 0.72,
        voiceVolume: Double = 0.90,
        sfxVolume: Double = 0.80,
        breathCueVolume: Double = 0.78,
        isMuted: Bool = false,
        selectedSoundscape: YogaSoundscape = .templeRain,
        respectExternalAudio: Bool = true
    ) {
        self.ambienceVolume = ambienceVolume
        self.voiceVolume = voiceVolume
        self.sfxVolume = sfxVolume
        self.breathCueVolume = breathCueVolume
        self.isMuted = isMuted
        self.selectedSoundscape = selectedSoundscape
        self.respectExternalAudio = respectExternalAudio
    }

    static func load(from defaults: UserDefaults, key: String) -> AudioMixerSettings {
        guard let data = defaults.data(forKey: key),
              let decoded = try? JSONDecoder().decode(AudioMixerSettings.self, from: data) else {
            return AudioMixerSettings()
        }
        return decoded
    }

    func save(to defaults: UserDefaults, key: String) {
        if let data = try? JSONEncoder().encode(self) {
            defaults.set(data, forKey: key)
        }
    }
}

// MARK: - Graph, Decoding & Procedural Fallback Helpers

enum PitchedBusKind: Hashable {
    case voice
    case sfx
    case breath
}

struct PitchedSlotState {
    let player = AVAudioPlayerNode()
    let timePitch = AVAudioUnitTimePitch()
    var isDucking = false
    var generation: UInt64 = 0
}

@MainActor
struct AudioGraphBundle {
    let engine: AVAudioEngine
    let ambienceMixer: AVAudioMixerNode
    let ambienceDuckMixer: AVAudioMixerNode
    let voiceMixer: AVAudioMixerNode
    let sfxMixer: AVAudioMixerNode
    let breathCueMixer: AVAudioMixerNode
    let ambiencePlayers: [AVAudioPlayerNode]
    var pitchedPools: [PitchedBusKind: [PitchedSlotState]]
    let format: AVAudioFormat

    static func build() -> AudioGraphBundle? {
        guard let stereo44k = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 2) else { return nil }
        let engine = AVAudioEngine()
        let ambMixer = AVAudioMixerNode()
        let duckMixer = AVAudioMixerNode()
        let vMixer = AVAudioMixerNode()
        let sMixer = AVAudioMixerNode()
        let bMixer = AVAudioMixerNode()
        [ambMixer, duckMixer, vMixer, sMixer, bMixer].forEach { engine.attach($0) }

        let main = engine.mainMixerNode
        engine.connect(ambMixer, to: duckMixer, format: nil)
        engine.connect(duckMixer, to: main, format: nil)
        engine.connect(vMixer, to: main, format: nil)
        engine.connect(sMixer, to: main, format: nil)
        engine.connect(bMixer, to: main, format: nil)

        let ambNodes: [AVAudioPlayerNode] = (0..<2).map { _ in
            let node = AVAudioPlayerNode()
            engine.attach(node)
            engine.connect(node, to: ambMixer, format: stereo44k)
            return node
        }

        let pools: [PitchedBusKind: [PitchedSlotState]] = [
            .voice: makePitchedSlots(count: 2, engine: engine, mixer: vMixer, format: stereo44k),
            .sfx: makePitchedSlots(count: 4, engine: engine, mixer: sMixer, format: stereo44k),
            .breath: makePitchedSlots(count: 2, engine: engine, mixer: bMixer, format: stereo44k)
        ]

        return AudioGraphBundle(
            engine: engine,
            ambienceMixer: ambMixer,
            ambienceDuckMixer: duckMixer,
            voiceMixer: vMixer,
            sfxMixer: sMixer,
            breathCueMixer: bMixer,
            ambiencePlayers: ambNodes,
            pitchedPools: pools,
            format: stereo44k
        )
    }

    mutating func stopAllPitchedPools() {
        for (bus, var slots) in pitchedPools {
            for idx in slots.indices {
                slots[idx].player.stop()
                slots[idx].isDucking = false
                slots[idx].generation &+= 1
            }
            pitchedPools[bus] = slots
        }
    }

    private static func makePitchedSlots(
        count: Int,
        engine: AVAudioEngine,
        mixer: AVAudioMixerNode,
        format: AVAudioFormat
    ) -> [PitchedSlotState] {
        (0..<count).map { _ in
            let state = PitchedSlotState()
            engine.attach(state.player)
            engine.attach(state.timePitch)
            engine.connect(state.player, to: state.timePitch, format: format)
            engine.connect(state.timePitch, to: mixer, format: format)
            return state
        }
    }
}

private nonisolated final class ProceduralOscState: @unchecked Sendable {
    var phaseA: Float = 0
    var phaseB: Float = 0
    var lfoPhase: Float = 0
}

private nonisolated final class ConversionInputState: @unchecked Sendable {
    var didConsume = false
}

nonisolated enum AudioBufferLoader {
    static func loadPCMBuffer(named name: String, targetFormat: AVAudioFormat) -> AVAudioPCMBuffer? {
        guard let url = AudioResourceLocator.url(forResource: name) else { return nil }
        do {
            let file = try AVAudioFile(forReading: url)
            let frameCount = AVAudioFrameCount(file.length)
            guard frameCount > 0,
                  let sourceBuffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: frameCount) else {
                return nil
            }
            try file.read(into: sourceBuffer)
            return file.processingFormat == targetFormat
                ? sourceBuffer
                : convert(sourceBuffer, from: file.processingFormat, to: targetFormat)
        } catch {
            #if DEBUG
            print("Audio buffer load failed for \(name): \(error.localizedDescription)")
            #endif
            return nil
        }
    }

    private static func convert(
        _ source: AVAudioPCMBuffer,
        from sourceFormat: AVAudioFormat,
        to targetFormat: AVAudioFormat
    ) -> AVAudioPCMBuffer? {
        guard let converter = AVAudioConverter(from: sourceFormat, to: targetFormat) else { return nil }
        let capacity = AVAudioFrameCount((Double(source.frameLength) * targetFormat.sampleRate / max(1, sourceFormat.sampleRate)).rounded(.up)) + 64
        guard let output = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: capacity) else { return nil }

        let state = ConversionInputState()
        var error: NSError?
        let status = converter.convert(to: output, error: &error) { _, outStatus in
            if state.didConsume {
                outStatus.pointee = .endOfStream
                return nil
            }
            state.didConsume = true
            outStatus.pointee = .haveData
            return source
        }
        guard error == nil, status != .error, output.frameLength > 0 else { return nil }
        return output
    }
}

enum ProceduralDroneFactory {
    static func makeSourceNode(for soundscape: YogaSoundscape, format: AVAudioFormat) -> AVAudioSourceNode? {
        let sampleRate = Float(format.sampleRate)
        guard sampleRate > 0, format.channelCount > 0 else { return nil }

        let (freqA, freqB) = soundscape.proceduralFrequencies
        let osc = ProceduralOscState()
        let twoPi = Float.pi * 2

        return AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList -> OSStatus in
            let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
            for frame in 0..<Int(frameCount) {
                osc.lfoPhase += twoPi * 0.08 / sampleRate
                if osc.lfoPhase > twoPi { osc.lfoPhase -= twoPi }
                let amp: Float = 0.028 * (0.55 + 0.45 * (0.5 + 0.5 * sin(osc.lfoPhase)))
                let sample = sin(osc.phaseA) * amp * 0.65 + sin(osc.phaseB) * amp * 0.35

                osc.phaseA += twoPi * freqA / sampleRate
                osc.phaseB += twoPi * freqB / sampleRate
                if osc.phaseA > twoPi { osc.phaseA -= twoPi }
                if osc.phaseB > twoPi { osc.phaseB -= twoPi }

                for buffer in abl {
                    guard let data = buffer.mData?.assumingMemoryBound(to: Float.self) else { continue }
                    data[frame] = sample
                }
            }
            return noErr
        }
    }
}
