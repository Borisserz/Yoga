import AVFoundation
import Foundation
import Observation
internal import SwiftUI

/// Plays step-by-step Qwen3-TTS studio audio walkthroughs for every yoga pose
/// with real Play/Pause/Seek controls, progress tracking, and ambience ducking.
@MainActor
@Observable
final class PoseAudioGuidePlayer: NSObject, AVAudioPlayerDelegate {
    static let shared = PoseAudioGuidePlayer()

    private(set) var activePoseKey: String?
    private(set) var isPlaying: Bool = false
    private(set) var currentTime: TimeInterval = 0
    private(set) var duration: TimeInterval = 0

    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var progressTask: Task<Void, Never>?
    @ObservationIgnored private var isDuckingAmbience: Bool = false
    @ObservationIgnored private var usingSynthesizerFallback: Bool = false

    private override init() {
        super.init()
    }

    nonisolated deinit {}

    var progress: Double {
        guard duration > 0.05 else { return 0 }
        return min(max(currentTime / duration, 0), 1)
    }

    func isPlaying(poseKey: String) -> Bool {
        activePoseKey == poseKey && isPlaying
    }

    func isActive(poseKey: String) -> Bool {
        activePoseKey == poseKey
    }

    func togglePlay(for pose: YogaPose) {
        if activePoseKey == pose.key {
            if isPlaying {
                pause()
            } else {
                resume(for: pose)
            }
            return
        }
        play(pose: pose)
    }

    func play(pose: YogaPose) {
        stop()

        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.mixWithOthers])
        try? session.setActive(true)

        if let url = resolvedAudioURL(for: pose.key) {
            do {
                let audioPlayer = try AVAudioPlayer(contentsOf: url)
                audioPlayer.delegate = self
                let settings = YogaAudioEngine.shared.settings
                let gain = YogaAudioEngine.effectiveGain(forSlider: settings.voiceVolume, isMuted: settings.isMuted)
                audioPlayer.volume = gain > 0.01 ? gain : 0.9
                audioPlayer.prepareToPlay()

                player = audioPlayer
                activePoseKey = pose.key
                duration = audioPlayer.duration
                currentTime = 0
                usingSynthesizerFallback = false

                if audioPlayer.play() {
                    isPlaying = true
                    beginDuckingIfNeeded()
                    startProgressPolling()
                    return
                }
            } catch {
                #if DEBUG
                print("PoseAudioGuidePlayer failed to load \(pose.key): \(error.localizedDescription)")
                #endif
            }
        }

        // Fallback to VoiceCoach speech if a bundled guide file is missing.
        let spoken = Self.spokenScript(for: pose)
        activePoseKey = pose.key
        usingSynthesizerFallback = true
        duration = max(10, Double(spoken.count) / 14.0)
        currentTime = 0
        isPlaying = true
        VoiceCoach.shared.speak(spoken, force: true)
        startProgressPolling()
    }

    func pause() {
        if usingSynthesizerFallback {
            stop()
            return
        }
        player?.pause()
        isPlaying = false
        stopProgressPolling()
        endDuckingIfNeeded()
    }

    func resume(for pose: YogaPose) {
        if usingSynthesizerFallback || player == nil {
            play(pose: pose)
            return
        }
        if let player {
            if player.currentTime >= max(0, player.duration - 0.15) {
                player.currentTime = 0
                currentTime = 0
            }
            if player.play() {
                isPlaying = true
                beginDuckingIfNeeded()
                startProgressPolling()
            }
        }
    }

    func seek(to fraction: Double) {
        guard let player, duration > 0.1 else { return }
        let clamped = min(max(fraction, 0), 1)
        let target = clamped * duration
        player.currentTime = target
        currentTime = target
    }

    func stop() {
        stopProgressPolling()
        if usingSynthesizerFallback {
            VoiceCoach.shared.stopSpeech()
        }
        player?.stop()
        player = nil
        activePoseKey = nil
        isPlaying = false
        currentTime = 0
        duration = 0
        usingSynthesizerFallback = false
        endDuckingIfNeeded()
    }

    static func spokenScript(for pose: YogaPose) -> String {
        let steps = pose.instructions.joined(separator: " ")
        return "\(pose.name). \(steps)"
    }

    static func formattedDuration(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded()))
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    // MARK: - AVAudioPlayerDelegate

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let finishedPlayerID = ObjectIdentifier(player)
        Task { @MainActor [weak self] in
            guard let self, let activePlayer = self.player, ObjectIdentifier(activePlayer) == finishedPlayerID else { return }
            self.stopProgressPolling()
            self.isPlaying = false
            self.currentTime = self.duration
            self.endDuckingIfNeeded()
        }
    }

    // MARK: - Private Helpers

    private func resolvedAudioURL(for poseKey: String) -> URL? {
        let lang = AudioLocaleResolver.languageCode()
        let candidates = [
            "voice_\(lang)_guide_\(poseKey)",
            "voice_en_guide_\(poseKey)",
            "voice_\(lang)_pose_\(poseKey)",
            "voice_en_pose_\(poseKey)"
        ]
        for name in candidates {
            if let url = AudioResourceLocator.url(forResource: name) {
                return url
            }
        }
        return nil
    }

    private func startProgressPolling() {
        stopProgressPolling()
        progressTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(120))
                guard !Task.isCancelled, let self, self.isPlaying else { break }
                if let player = self.player {
                    self.currentTime = player.currentTime
                    self.duration = max(self.duration, player.duration)
                    if !player.isPlaying {
                        self.isPlaying = false
                        self.endDuckingIfNeeded()
                        break
                    }
                } else if self.usingSynthesizerFallback {
                    self.currentTime = min(self.duration, self.currentTime + 0.12)
                    if self.currentTime >= self.duration {
                        self.isPlaying = false
                        break
                    }
                }
            }
        }
    }

    private func stopProgressPolling() {
        progressTask?.cancel()
        progressTask = nil
    }

    private func beginDuckingIfNeeded() {
        guard !isDuckingAmbience else { return }
        isDuckingAmbience = true
        YogaAudioEngine.shared.beginDucking()
    }

    private func endDuckingIfNeeded() {
        guard isDuckingAmbience else { return }
        isDuckingAmbience = false
        YogaAudioEngine.shared.endDucking()
    }
}

// MARK: - Reusable Native Audio Guide UI Components

/// Full native audio walkthrough player card embedded inside Pose Guide & Course Day sheets.
struct PoseAudioGuideCard: View {
    let pose: YogaPose
    let palette: SanctuaryPalette

    @State private var audioGuide = PoseAudioGuidePlayer.shared

    var body: some View {
        let isThisPose = audioGuide.isActive(poseKey: pose.key)
        let isPlayingThis = audioGuide.isPlaying(poseKey: pose.key)
        let progress = isThisPose ? audioGuide.progress : 0
        let elapsed = isThisPose ? audioGuide.currentTime : 0
        let total = isThisPose && audioGuide.duration > 0 ? audioGuide.duration : estimatedDuration

        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Button {
                    HapticsManager.shared.playLightImpact()
                    audioGuide.togglePlay(for: pose)
                } label: {
                    Image(systemName: isPlayingThis ? "pause.fill" : "play.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(palette.onPrimaryAccent)
                        .frame(width: 44, height: 44)
                        .background(palette.primaryAccent, in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.tactile)
                .accessibilityLabel(isPlayingThis ? L("Pause audio guide") : L("Play audio guide"))

                VStack(alignment: .leading, spacing: 2) {
                    Text("Audio Guide")
                        .font(.headline)
                        .foregroundStyle(palette.textPrimary)

                    Text(L("Listen to the exact technique"))
                        .font(.footnote)
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.88)
                }

                Spacer(minLength: 4)

                if isThisPose {
                    Button {
                        HapticsManager.shared.playLightImpact()
                        audioGuide.stop()
                    } label: {
                        Image(systemName: "stop.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(palette.textSecondary)
                            .frame(width: 34, height: 34)
                            .background(palette.subtleFill, in: Circle())
                    }
                    .buttonStyle(.tactile)
                    .accessibilityLabel(L("Stop audio guide"))
                } else {
                    Image(systemName: "waveform")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(palette.primaryAccent)
                        .frame(width: 34, height: 34)
                        .background(palette.accentSurface, in: Circle())
                }
            }

            VStack(spacing: 6) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(palette.subtleFill)
                            .frame(height: 5)

                        Capsule()
                            .fill(palette.primaryAccent)
                            .frame(width: max(0, geo.size.width * progress), height: 5)
                    }
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                guard isThisPose, geo.size.width > 0 else { return }
                                audioGuide.seek(to: Double(value.location.x / geo.size.width))
                            }
                    )
                }
                .frame(height: 18)

                HStack {
                    Text(PoseAudioGuidePlayer.formattedDuration(elapsed))
                    Spacer()
                    Text(PoseAudioGuidePlayer.formattedDuration(total))
                }
                .font(.system(.caption2, design: .rounded).monospacedDigit())
                .foregroundStyle(palette.textSecondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }

    private var estimatedDuration: TimeInterval {
        let count = PoseAudioGuidePlayer.spokenScript(for: pose).count
        return max(14, Double(count) / 14.5)
    }
}

/// Compact inline listen button placed directly on pose library & daily plan rows.
struct PoseInlineAudioButton: View {
    let pose: YogaPose
    let palette: SanctuaryPalette

    @State private var audioGuide = PoseAudioGuidePlayer.shared

    var body: some View {
        let isPlayingThis = audioGuide.isPlaying(poseKey: pose.key)

        Button {
            HapticsManager.shared.playLightImpact()
            audioGuide.togglePlay(for: pose)
        } label: {
            Image(systemName: isPlayingThis ? "stop.fill" : "speaker.wave.2.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(isPlayingThis ? palette.onPrimaryAccent : palette.primaryAccent)
                .frame(width: 34, height: 34)
                .background(isPlayingThis ? palette.primaryAccent : palette.accentSurface, in: Circle())
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.tactile)
        .accessibilityLabel(isPlayingThis ? L("Stop audio guide") : L("Play audio guide"))
    }
}
