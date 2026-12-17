import AVFoundation
import Foundation
import Observation
internal import SwiftUI
import UIKit

/// 4-bus studio audio engine (Ambience, Voice, SFX, Breath Cues) with lazy `AVAudioEngine`
/// startup, equal-power soundscape crossfades, smooth ref-counted ducking, and external music respect.
@MainActor
@Observable
final class YogaAudioEngine {
    static let shared = YogaAudioEngine()

    static let storageKey = "yoga_audio_mixer_v3"
    static let sfxCooldown: TimeInterval = YogaSFX.defaultCooldown
    static let duckedAmbienceGain: Float = 0.25
    static let duckDownDuration: TimeInterval = 0.18
    static let duckUpDuration: TimeInterval = 0.45
    static let ambienceCrossfadeDuration: TimeInterval = 1.5

    var settings: AudioMixerSettings {
        didSet {
            guard settings != oldValue else { return }
            settings.save(to: defaults, key: Self.storageKey)
            if settings.isMuted && !oldValue.isMuted {
                VoiceCoach.shared.stopSynthesizer()
                stopVoice()
            }
            applyMixerVolumes()
        }
    }

    private(set) var isEngineStarted: Bool = false
    private(set) var isAmbiencePlaying: Bool = false
    private(set) var activeSoundscape: YogaSoundscape
    private(set) var isExternalAudioActive: Bool = false
    private(set) var duckingRefCount: Int = 0
    private(set) var currentDuckGain: Float = 1.0

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var graph: AudioGraphBundle?
    @ObservationIgnored private var activeAmbienceSlotIndex: Int = 0
    @ObservationIgnored private var ambienceSlotHasBuffer: [Bool] = [false, false]
    @ObservationIgnored private var proceduralSourceNode: AVAudioSourceNode?
    @ObservationIgnored private var slotCursors: [PitchedBusKind: Int] = [.voice: 0, .sfx: 0, .breath: 0]
    @ObservationIgnored private var bufferCache: [String: AVAudioPCMBuffer] = [:]
    @ObservationIgnored private var lastSFXTriggerTime: [YogaSFX: Date] = [:]
    @ObservationIgnored private var wasPlayingBeforeInterruption: Bool = false
    @ObservationIgnored private var resumeAmbienceOnForeground: Bool = false
    @ObservationIgnored private var pausedByRouteChange: Bool = false

    @ObservationIgnored nonisolated(unsafe) private var observerTokens: [NSObjectProtocol] = []
    @ObservationIgnored nonisolated(unsafe) private var crossfadeTask: Task<Void, Never>?
    @ObservationIgnored nonisolated(unsafe) private var duckTask: Task<Void, Never>?
    @ObservationIgnored nonisolated(unsafe) private var ambienceLoadTask: Task<Void, Never>?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let loaded = AudioMixerSettings.load(from: defaults, key: Self.storageKey)
        self.settings = loaded
        self.activeSoundscape = loaded.selectedSoundscape
    }

    nonisolated deinit {
        observerTokens.forEach { NotificationCenter.default.removeObserver($0) }
        crossfadeTask?.cancel()
        duckTask?.cancel()
        ambienceLoadTask?.cancel()
    }

    // MARK: - Pure Volume & Cooldown Math

    static func effectiveGain(forSlider slider: Double, isMuted: Bool = false) -> Float {
        if isMuted { return 0 }
        let clamped = min(max(slider, 0), 1)
        return clamped <= 0.001 ? 0 : Float(clamped * clamped)
    }

    var effectiveAmbienceGain: Float {
        if settings.respectExternalAudio && isExternalAudioActive { return 0 }
        return Self.effectiveGain(forSlider: settings.ambienceVolume, isMuted: settings.isMuted)
    }

    func shouldTriggerSFX(_ sfx: YogaSFX, now: Date = Date()) -> Bool {
        if let last = lastSFXTriggerTime[sfx], now.timeIntervalSince(last) < sfx.cooldown { return false }
        lastSFXTriggerTime[sfx] = now
        return true
    }

    // MARK: - Ducking & Lifecycle

    func beginDucking() {
        duckingRefCount += 1
        updateDuckTarget(duration: Self.duckDownDuration)
    }

    func endDucking() {
        duckingRefCount = max(0, duckingRefCount - 1)
        updateDuckTarget(duration: Self.duckUpDuration)
    }

    func updateExternalAudioStatus(isOtherAudioPlaying: Bool) {
        isExternalAudioActive = isOtherAudioPlaying
        applyMixerVolumes()
    }

    func handleScenePhase(_ phase: ScenePhase) {
        if phase == .background {
            if isAmbiencePlaying {
                resumeAmbienceOnForeground = true
                pauseAmbience()
            }
            crossfadeTask?.cancel()
            duckTask?.cancel()
            ambienceLoadTask?.cancel()
            VoiceCoach.shared.stopSynthesizer()
            graph?.stopAllPitchedPools()
            duckingRefCount = 0
            currentDuckGain = 1.0
            applyDuckVolume()
            if isEngineStarted {
                graph?.engine.pause()
                isEngineStarted = false
                try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            }
        } else if phase == .active {
            if resumeAmbienceOnForeground {
                resumeAmbienceOnForeground = false
                resumePausedAmbienceIfPossible()
            } else if isEngineStarted {
                _ = ensureEngineStarted()
                let session = AVAudioSession.sharedInstance()
                updateExternalAudioStatus(isOtherAudioPlaying: session.isOtherAudioPlaying || session.secondaryAudioShouldBeSilencedHint)
            }
        }
    }

    private func resumePausedAmbienceIfPossible() {
        guard ensureEngineStarted(), let graph, graph.engine.isRunning else { return }
        if graph.ambiencePlayers.indices.contains(activeAmbienceSlotIndex),
           ambienceSlotHasBuffer.indices.contains(activeAmbienceSlotIndex),
           ambienceSlotHasBuffer[activeAmbienceSlotIndex],
           proceduralSourceNode == nil {
            let player = graph.ambiencePlayers[activeAmbienceSlotIndex]
            player.volume = 1.0
            player.play()
            isAmbiencePlaying = true
            applyMixerVolumes()
            return
        }
        _ = playAmbience(activeSoundscape)
    }

    // MARK: - Playback Controls

    @discardableResult
    func playAmbience(_ soundscape: YogaSoundscape? = nil) -> Bool {
        pausedByRouteChange = false
        let target = soundscape ?? settings.selectedSoundscape
        if settings.selectedSoundscape != target { settings.selectedSoundscape = target }
        guard ensureEngineStarted(), let graph, graph.engine.isRunning else { return false }

        if isAmbiencePlaying {
            if activeSoundscape != target { crossfadeAmbience(to: target) }
            return true
        }
        crossfadeTask?.cancel()
        ambienceLoadTask?.cancel()
        detachProceduralSource()
        activeSoundscape = target

        let otherIndex = 1 - activeAmbienceSlotIndex
        if graph.ambiencePlayers.indices.contains(otherIndex) {
            graph.ambiencePlayers[otherIndex].stop()
            graph.ambiencePlayers[otherIndex].volume = 0
            ambienceSlotHasBuffer[otherIndex] = false
        }
        isAmbiencePlaying = true
        applyMixerVolumes()
        scheduleAmbienceSlot(activeAmbienceSlotIndex, soundscape: target, initialVolume: 1.0)
        return true
    }

    func crossfadeAmbience(to target: YogaSoundscape, duration: TimeInterval = ambienceCrossfadeDuration) {
        if settings.selectedSoundscape != target { settings.selectedSoundscape = target }
        guard ensureEngineStarted(), let graph, graph.engine.isRunning else { return }
        if !isAmbiencePlaying { _ = playAmbience(target); return }
        if activeSoundscape == target && proceduralSourceNode == nil { return }

        crossfadeTask?.cancel()
        ambienceLoadTask?.cancel()
        detachProceduralSource()
        activeSoundscape = target

        let outgoingIndex = activeAmbienceSlotIndex
        let incomingIndex = 1 - outgoingIndex
        guard graph.ambiencePlayers.indices.contains(outgoingIndex),
              graph.ambiencePlayers.indices.contains(incomingIndex) else { return }

        activeAmbienceSlotIndex = incomingIndex
        isAmbiencePlaying = true

        let formatBox = UncheckedAudioFormatBox(graph.format)
        let soundscapeName = target.rawValue
        ambienceLoadTask = Task { @MainActor [weak self] in
            guard let self else { return }
            let loadedBuffer: AVAudioPCMBuffer?
            if let cached = self.bufferCache[soundscapeName] {
                loadedBuffer = cached
            } else {
                let box = await Task.detached(priority: .userInitiated) {
                    UncheckedAudioBufferBox(
                        AudioBufferLoader.loadPCMBuffer(named: soundscapeName, targetFormat: formatBox.format)
                    )
                }.value
                loadedBuffer = box.buffer
                if let loadedBuffer {
                    self.bufferCache[soundscapeName] = loadedBuffer
                }
            }

            guard !Task.isCancelled,
                  let graph = self.graph,
                  self.isAmbiencePlaying,
                  self.activeSoundscape == target,
                  graph.engine.isRunning,
                  graph.ambiencePlayers.indices.contains(outgoingIndex),
                  graph.ambiencePlayers.indices.contains(incomingIndex) else {
                return
            }

            let outgoingPlayer = graph.ambiencePlayers[outgoingIndex]
            let incomingPlayer = graph.ambiencePlayers[incomingIndex]

            guard let buffer = loadedBuffer else {
                outgoingPlayer.stop()
                outgoingPlayer.volume = 0
                self.ambienceSlotHasBuffer[outgoingIndex] = false
                self.scheduleProceduralDrone(for: target, on: graph)
                return
            }

            self.scheduleLoopingBuffer(buffer, on: incomingPlayer, slotIndex: incomingIndex, initialVolume: 0)
            self.startEqualPowerCrossfade(
                outgoingPlayer: outgoingPlayer,
                outgoingIndex: outgoingIndex,
                incomingPlayer: incomingPlayer,
                duration: duration
            )
        }
    }

    private func startEqualPowerCrossfade(
        outgoingPlayer: AVAudioPlayerNode,
        outgoingIndex: Int,
        incomingPlayer: AVAudioPlayerNode,
        duration: TimeInterval
    ) {
        let outgoingStart = outgoingPlayer.volume
        let steps = max(1, Int((max(0.05, duration) * 30).rounded()))
        let stepNs = UInt64((max(0.05, duration) / Double(steps)) * 1_000_000_000)
        crossfadeTask = Task { @MainActor [weak self] in
            for step in 1...steps {
                try? await Task.sleep(nanoseconds: stepNs)
                guard !Task.isCancelled, self != nil else { return }
                let angle = (Double(step) / Double(steps)) * (.pi * 0.5)
                incomingPlayer.volume = Float(sin(angle))
                outgoingPlayer.volume = outgoingStart * Float(cos(angle))
            }
            guard !Task.isCancelled, let self else { return }
            incomingPlayer.volume = 1.0
            outgoingPlayer.volume = 0.0
            outgoingPlayer.stop()
            if self.ambienceSlotHasBuffer.indices.contains(outgoingIndex) {
                self.ambienceSlotHasBuffer[outgoingIndex] = false
            }
        }
    }

    func pauseAmbience() {
        crossfadeTask?.cancel()
        ambienceLoadTask?.cancel()
        if let players = graph?.ambiencePlayers {
            let otherIndex = 1 - activeAmbienceSlotIndex
            if players.indices.contains(otherIndex) {
                players[otherIndex].stop()
                players[otherIndex].volume = 0
                if ambienceSlotHasBuffer.indices.contains(otherIndex) {
                    ambienceSlotHasBuffer[otherIndex] = false
                }
            }
            if players.indices.contains(activeAmbienceSlotIndex) {
                players[activeAmbienceSlotIndex].volume = 1.0
                players[activeAmbienceSlotIndex].pause()
            }
        }
        detachProceduralSource()
        isAmbiencePlaying = false
    }

    func stopAmbience() {
        crossfadeTask?.cancel()
        ambienceLoadTask?.cancel()
        resumeAmbienceOnForeground = false
        graph?.ambiencePlayers.forEach { $0.stop(); $0.volume = 0 }
        ambienceSlotHasBuffer = [false, false]
        detachProceduralSource()
        isAmbiencePlaying = false
    }

    @discardableResult
    func playVoice(_ cue: YogaVoiceCue, fallbackSpeech: String? = nil) -> Bool {
        guard !settings.isMuted, Self.effectiveGain(forSlider: settings.voiceVolume) > 0 else { return false }
        let primaryName = AudioLocaleResolver.resourceName(for: cue)
        if let buffer = loadBuffer(named: primaryName, cacheable: cue.isCacheable), ensureEngineStarted() {
            VoiceCoach.shared.stopSynthesizer()
            stopVoice()
            playBuffer(buffer, on: .voice, pitchCents: 0, ducksAmbience: true)
            return true
        }
        if let fallbackSpeech, !fallbackSpeech.isEmpty { VoiceCoach.shared.speak(fallbackSpeech) }
        return false
    }

    func stopVoice() {
        guard var pool = graph?.pitchedPools[.voice] else { return }
        for idx in pool.indices {
            let wasDucking = pool[idx].isDucking
            pool[idx].generation &+= 1; pool[idx].player.stop(); pool[idx].isDucking = false
            if wasDucking { endDucking() }
        }
        graph?.pitchedPools[.voice] = pool
    }

    func playSFX(_ sfx: YogaSFX) {
        guard !settings.isMuted else { return }
        let slider = sfx.usesBreathBus ? settings.breathCueVolume : settings.sfxVolume
        guard Self.effectiveGain(forSlider: slider) > 0, shouldTriggerSFX(sfx) else { return }
        guard let buffer = loadBuffer(named: sfx.rawValue, cacheable: true), ensureEngineStarted() else { return }
        let jitter: Float = sfx.allowsPitchJitter ? Float.random(in: -40...40) : 0
        playBuffer(buffer, on: sfx.usesBreathBus ? .breath : .sfx, pitchCents: jitter, ducksAmbience: sfx.ducksAmbience)
    }

    func stopAll() {
        stopAmbience()
        VoiceCoach.shared.stopSynthesizer()
        duckTask?.cancel()
        graph?.stopAllPitchedPools()
        duckingRefCount = 0
        currentDuckGain = 1.0
        applyDuckVolume()
    }

    func resetToDefaults() {
        stopAll()
        bufferCache.removeAll()
        settings = AudioMixerSettings()
        defaults.removeObject(forKey: Self.storageKey)
        activeSoundscape = settings.selectedSoundscape
    }
}

// MARK: - Graph, Scheduling & Session Notifications

private extension YogaAudioEngine {
    func ensureEngineStarted() -> Bool {
        if let graph, graph.engine.isRunning, isEngineStarted { return true }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
            updateExternalAudioStatus(isOtherAudioPlaying: session.isOtherAudioPlaying || session.secondaryAudioShouldBeSilencedHint)
            if graph == nil {
                graph = AudioGraphBundle.build()
                observerTokens.forEach { NotificationCenter.default.removeObserver($0) }
                observerTokens = []
            }
            guard let graph else { return false }
            setupObserversIfNeeded()
            if !graph.engine.isRunning { try graph.engine.start() }
            isEngineStarted = graph.engine.isRunning
            applyMixerVolumes()
            applyDuckVolume()
            return isEngineStarted
        } catch {
            #if DEBUG
            print("YogaAudioEngine start failed: \(error.localizedDescription)")
            #endif
            return false
        }
    }

    func scheduleAmbienceSlot(_ index: Int, soundscape: YogaSoundscape, initialVolume: Float) {
        guard let graph, graph.ambiencePlayers.indices.contains(index), graph.engine.isRunning else { return }
        if let cached = bufferCache[soundscape.rawValue] {
            let player = graph.ambiencePlayers[index]
            scheduleLoopingBuffer(cached, on: player, slotIndex: index, initialVolume: initialVolume)
            return
        }

        let formatBox = UncheckedAudioFormatBox(graph.format)
        let soundscapeName = soundscape.rawValue
        ambienceLoadTask?.cancel()
        ambienceLoadTask = Task { @MainActor [weak self] in
            let bufferBox = await Task.detached(priority: .userInitiated) {
                UncheckedAudioBufferBox(
                    AudioBufferLoader.loadPCMBuffer(named: soundscapeName, targetFormat: formatBox.format)
                )
            }.value
            guard !Task.isCancelled, let self, let graph = self.graph,
                  self.isAmbiencePlaying, self.activeSoundscape == soundscape,
                  graph.engine.isRunning, graph.ambiencePlayers.indices.contains(index) else {
                return
            }

            if let loadedBuffer = bufferBox.buffer {
                self.bufferCache[soundscapeName] = loadedBuffer
                let player = graph.ambiencePlayers[index]
                self.scheduleLoopingBuffer(loadedBuffer, on: player, slotIndex: index, initialVolume: initialVolume)
            } else {
                self.scheduleProceduralDrone(for: soundscape, on: graph)
            }
        }
    }

    private func scheduleProceduralDrone(for soundscape: YogaSoundscape, on graph: AudioGraphBundle) {
        detachProceduralSource()
        let format = graph.engine.outputNode.inputFormat(forBus: 0)
        guard let source = ProceduralDroneFactory.makeSourceNode(for: soundscape, format: format) else { return }
        graph.engine.attach(source)
        graph.engine.connect(source, to: graph.ambienceMixer, format: format)
        proceduralSourceNode = source
    }

    private func scheduleLoopingBuffer(
        _ buffer: AVAudioPCMBuffer,
        on player: AVAudioPlayerNode,
        slotIndex: Int,
        initialVolume: Float
    ) {
        player.stop()
        player.volume = initialVolume
        player.scheduleBuffer(buffer, at: nil, options: .loops, completionHandler: nil)
        if ambienceSlotHasBuffer.indices.contains(slotIndex) {
            ambienceSlotHasBuffer[slotIndex] = true
        }
        player.play()
    }

    func detachProceduralSource() {
        guard let source = proceduralSourceNode else { return }
        graph?.engine.detach(source)
        proceduralSourceNode = nil
    }

    func playBuffer(_ buffer: AVAudioPCMBuffer, on bus: PitchedBusKind, pitchCents: Float, ducksAmbience: Bool) {
        guard let graph, graph.engine.isRunning,
              var pool = graph.pitchedPools[bus], !pool.isEmpty else { return }
        let index = (slotCursors[bus] ?? 0) % pool.count
        slotCursors[bus] = (index + 1) % pool.count

        let wasDucking = pool[index].isDucking
        pool[index].generation &+= 1
        let expectedGeneration = pool[index].generation

        let player = pool[index].player
        player.stop()
        pool[index].timePitch.pitch = pitchCents
        pool[index].isDucking = ducksAmbience
        self.graph?.pitchedPools[bus] = pool

        if ducksAmbience && !wasDucking { beginDucking() } else if !ducksAmbience && wasDucking { endDucking() }

        player.scheduleBuffer(buffer, at: nil, options: [], completionCallbackType: .dataPlayedBack) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.releaseDuckIfMatching(bus: bus, slotIndex: index, generation: expectedGeneration)
            }
        }
        player.play()
    }

    func releaseDuckIfMatching(bus: PitchedBusKind, slotIndex: Int, generation: UInt64) {
        guard var pool = graph?.pitchedPools[bus], pool.indices.contains(slotIndex) else { return }
        guard pool[slotIndex].generation == generation, pool[slotIndex].isDucking else { return }
        pool[slotIndex].isDucking = false
        graph?.pitchedPools[bus] = pool
        endDucking()
    }

    func loadBuffer(named name: String, cacheable: Bool) -> AVAudioPCMBuffer? {
        if cacheable, let cached = bufferCache[name] { return cached }
        guard let format = graph?.format ?? AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 2),
              let buffer = AudioBufferLoader.loadPCMBuffer(named: name, targetFormat: format) else { return nil }
        if cacheable { bufferCache[name] = buffer }
        return buffer
    }

    func applyMixerVolumes() {
        guard isEngineStarted, let graph else { return }
        graph.ambienceMixer.outputVolume = effectiveAmbienceGain
        graph.voiceMixer.outputVolume = Self.effectiveGain(forSlider: settings.voiceVolume, isMuted: settings.isMuted)
        graph.sfxMixer.outputVolume = Self.effectiveGain(forSlider: settings.sfxVolume, isMuted: settings.isMuted)
        graph.breathCueMixer.outputVolume = Self.effectiveGain(forSlider: settings.breathCueVolume, isMuted: settings.isMuted)
    }

    func applyDuckVolume() {
        if isEngineStarted { graph?.ambienceDuckMixer.outputVolume = currentDuckGain }
    }

    func updateDuckTarget(duration: TimeInterval) {
        let target: Float = duckingRefCount > 0 ? Self.duckedAmbienceGain : 1.0
        duckTask?.cancel()
        guard isEngineStarted else { currentDuckGain = target; return }
        let startGain = currentDuckGain
        if abs(target - startGain) < 0.005 { currentDuckGain = target; applyDuckVolume(); return }

        let steps = max(1, Int((duration * 30).rounded()))
        let stepNs = UInt64((duration / Double(steps)) * 1_000_000_000)
        duckTask = Task { @MainActor [weak self] in
            for step in 1...steps {
                try? await Task.sleep(nanoseconds: stepNs)
                guard !Task.isCancelled, let self else { return }
                self.currentDuckGain = startGain + (target - startGain) * (Float(step) / Float(steps))
                self.applyDuckVolume()
            }
        }
    }

    func setupObserversIfNeeded() {
        guard observerTokens.isEmpty else { return }
        let center = NotificationCenter.default
        var tokens: [NSObjectProtocol] = [
            center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
                let typeRaw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
                let optsRaw = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt
                Task { @MainActor [weak self] in self?.handleInterruption(typeRaw: typeRaw, optionsRaw: optsRaw) }
            },
            center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] note in
                let reasonRaw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
                Task { @MainActor [weak self] in
                    guard let self, let reasonRaw,
                          AVAudioSession.RouteChangeReason(rawValue: reasonRaw) == .oldDeviceUnavailable else { return }
                    self.pausedByRouteChange = true
                    VoiceCoach.shared.stopSpeech()
                    self.stopVoice()
                    if self.isAmbiencePlaying {
                        self.pauseAmbience()
                    }
                }
            },
            center.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in self?.handleMediaServicesReset() }
            },
            center.addObserver(forName: AVAudioSession.silenceSecondaryAudioHintNotification, object: nil, queue: .main) { [weak self] note in
                let hintRaw = note.userInfo?[AVAudioSessionSilenceSecondaryAudioHintTypeKey] as? UInt
                Task { @MainActor [weak self] in
                    if let hintRaw, let hint = AVAudioSession.SilenceSecondaryAudioHintType(rawValue: hintRaw) {
                        self?.updateExternalAudioStatus(isOtherAudioPlaying: hint == .begin)
                    }
                }
            },
            center.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.bufferCache.removeAll()
                }
            }
        ]
        if let engine = graph?.engine {
            tokens.append(
                center.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
                    Task { @MainActor [weak self] in self?.handleEngineConfigurationChange() }
                }
            )
        }
        observerTokens = tokens
    }

    func handleEngineConfigurationChange() {
        guard let engine = graph?.engine else { return }
        if !engine.isRunning {
            let shouldResume = isAmbiencePlaying && !pausedByRouteChange
            detachProceduralSource()
            ambienceSlotHasBuffer = [false, false]
            isEngineStarted = false
            isAmbiencePlaying = false
            if shouldResume {
                Task { @MainActor [weak self] in
                    await Task.yield()
                    guard let self, !self.pausedByRouteChange, !self.settings.isMuted else { return }
                    _ = self.playAmbience(self.activeSoundscape)
                }
            }
        }
    }

    func handleInterruption(typeRaw: UInt?, optionsRaw: UInt?) {
        guard let typeRaw, let type = AVAudioSession.InterruptionType(rawValue: typeRaw) else { return }
        if type == .began {
            wasPlayingBeforeInterruption = isAmbiencePlaying
            if isAmbiencePlaying { pauseAmbience() }
            duckTask?.cancel()
            VoiceCoach.shared.stopSynthesizer()
            graph?.stopAllPitchedPools()
            duckingRefCount = 0
            currentDuckGain = 1.0
            applyDuckVolume()
            graph?.engine.pause()
            isEngineStarted = false
        } else if type == .ended {
            guard ensureEngineStarted() else { return }
            let shouldResume = optionsRaw.map { AVAudioSession.InterruptionOptions(rawValue: $0).contains(.shouldResume) } ?? false
            if wasPlayingBeforeInterruption && shouldResume && isEngineStarted {
                _ = playAmbience(activeSoundscape)
            }
            wasPlayingBeforeInterruption = false
        }
    }

    func handleMediaServicesReset() {
        crossfadeTask?.cancel()
        duckTask?.cancel()
        ambienceLoadTask?.cancel()
        VoiceCoach.shared.stopSynthesizer()
        graph?.engine.stop()
        graph = nil
        proceduralSourceNode = nil
        ambienceSlotHasBuffer = [false, false]
        isEngineStarted = false
        isAmbiencePlaying = false
        duckingRefCount = 0
        currentDuckGain = 1.0
    }
}

nonisolated private struct UncheckedAudioFormatBox: @unchecked Sendable {
    let format: AVAudioFormat
    init(_ format: AVAudioFormat) { self.format = format }
}

nonisolated private struct UncheckedAudioBufferBox: @unchecked Sendable {
    let buffer: AVAudioPCMBuffer?
    init(_ buffer: AVAudioPCMBuffer?) { self.buffer = buffer }
}
