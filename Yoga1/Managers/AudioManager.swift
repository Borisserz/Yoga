import Foundation
import AVFoundation

/// Ambient loop playback. Prefers bundled `ambient.mp3`; otherwise a soft
/// original procedural pad via `AVAudioEngine` (no third-party audio).
final class AudioManager {
    static let shared = AudioManager()

    private var audioPlayer: AVAudioPlayer?
    private var engine: AVAudioEngine?
    private var sourceNode: AVAudioSourceNode?
    private var reverb: AVAudioUnitReverb?
    private var proceduralPlaying = false

    private init() {}

    /// True when file ambient or procedural pad can be attempted.
    var isAmbientAvailable: Bool { true }

    /// True when bundled `ambient.mp3` is present (App Store asset path).
    var hasBundledAmbientFile: Bool {
        Bundle.main.url(forResource: "ambient", withExtension: "mp3") != nil
    }

    var isPlaying: Bool {
        if proceduralPlaying { return true }
        return audioPlayer?.isPlaying == true
    }

    /// Starts ambient if not already playing. Returns `true` only when audible.
    @discardableResult
    func playAmbient() -> Bool {
        if isPlaying { return true }
        if let player = audioPlayer {
            player.play()
            return player.isPlaying
        }
        if let url = Bundle.main.url(forResource: "ambient", withExtension: "mp3") {
            return startFileAmbient(url: url)
        }
        return startProceduralAmbient()
    }

    func pauseAmbient() {
        if proceduralPlaying {
            stopProcedural()
            return
        }
        audioPlayer?.pause()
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
        audioPlayer?.stop()
        audioPlayer?.currentTime = 0
        stopProcedural()
    }

    // MARK: - File

    private func startFileAmbient(url: URL) -> Bool {
        stopProcedural()
        do {
            try configureSessionIfNeeded()
            if audioPlayer == nil {
                audioPlayer = try AVAudioPlayer(contentsOf: url)
                audioPlayer?.numberOfLoops = -1
                audioPlayer?.prepareToPlay()
            }
            guard let player = audioPlayer else { return false }
            player.play()
            return player.isPlaying
        } catch {
            #if DEBUG
            print("Error playing ambient.mp3: \(error.localizedDescription)")
            #endif
            return startProceduralAmbient()
        }
    }

    // MARK: - Procedural pad (original soft drones)

    private func startProceduralAmbient() -> Bool {
        stop()
        do {
            try configureSessionIfNeeded()

            let engine = AVAudioEngine()
            let reverb = AVAudioUnitReverb()
            reverb.loadFactoryPreset(.largeHall)
            reverb.wetDryMix = 55

            let outputFormat = engine.outputNode.inputFormat(forBus: 0)
            let sampleRate = Float(outputFormat.sampleRate)
            guard sampleRate > 0, outputFormat.channelCount > 0 else { return false }

            // Soft consonant drones (A2 + E3) with a slow breath LFO — original, royalty-free.
            // Mutable oscillator state lives in an unchecked box: the render callback runs on the audio thread.
            final class OscState: @unchecked Sendable {
                var phaseA: Float = 0
                var phaseE: Float = 0
                var lfoPhase: Float = 0
            }
            let osc = OscState()
            let freqA: Float = 110
            let freqE: Float = 164.81
            let twoPi = Float.pi * 2

            let source = AVAudioSourceNode(format: outputFormat) { _, _, frameCount, audioBufferList -> OSStatus in
                let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
                let frames = Int(frameCount)
                for frame in 0..<frames {
                    osc.lfoPhase += twoPi * 0.08 / sampleRate
                    if osc.lfoPhase > twoPi { osc.lfoPhase -= twoPi }
                    let breath = 0.55 + 0.45 * (0.5 + 0.5 * sin(osc.lfoPhase))
                    let amp: Float = 0.028 * breath

                    let sample = sin(osc.phaseA) * amp * 0.65 + sin(osc.phaseE) * amp * 0.35
                    osc.phaseA += twoPi * freqA / sampleRate
                    osc.phaseE += twoPi * freqE / sampleRate
                    if osc.phaseA > twoPi { osc.phaseA -= twoPi }
                    if osc.phaseE > twoPi { osc.phaseE -= twoPi }

                    for buffer in abl {
                        guard let data = buffer.mData?.assumingMemoryBound(to: Float.self) else { continue }
                        data[frame] = sample
                    }
                }
                return noErr
            }

            engine.attach(source)
            engine.attach(reverb)
            engine.connect(source, to: reverb, format: outputFormat)
            engine.connect(reverb, to: engine.mainMixerNode, format: outputFormat)
            engine.mainMixerNode.outputVolume = 0.85

            try engine.start()
            self.engine = engine
            self.sourceNode = source
            self.reverb = reverb
            self.proceduralPlaying = true
            return true
        } catch {
            #if DEBUG
            print("Procedural ambient failed: \(error.localizedDescription)")
            #endif
            stopProcedural()
            return false
        }
    }

    private func stopProcedural() {
        if engine?.isRunning == true {
            engine?.stop()
        }
        if let source = sourceNode {
            engine?.detach(source)
        }
        if let reverb {
            engine?.detach(reverb)
        }
        engine = nil
        sourceNode = nil
        self.reverb = nil
        proceduralPlaying = false
    }

    private func configureSessionIfNeeded() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try session.setActive(true)
    }
}
