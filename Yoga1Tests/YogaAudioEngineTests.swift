import SwiftUI
import XCTest
@testable import Yoga1

final class YogaAudioEngineTests: XCTestCase {

    private func makeIsolatedDefaults() throws -> UserDefaults {
        let suiteName = "com.borisdev.Yoga1Tests.audio.\(UUID().uuidString)"
        let suite = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        addTeardownBlock {
            UserDefaults.standard.removePersistentDomain(forName: suiteName)
        }
        return suite
    }

    @MainActor
    func testLazyInitializationDoesNotStartEngineDuringInitOrConfiguration() throws {
        let defaults = try makeIsolatedDefaults()
        let engine = YogaAudioEngine(defaults: defaults)
        XCTAssertFalse(engine.isEngineStarted)
        XCTAssertFalse(engine.isAmbiencePlaying)

        engine.settings.ambienceVolume = 0.45
        engine.settings.voiceVolume = 0.65
        engine.settings.sfxVolume = 0.55
        engine.settings.breathCueVolume = 0.85
        engine.settings.selectedSoundscape = .cedarForest
        engine.settings.isMuted = true
        engine.settings.isMuted = false

        engine.beginDucking()
        engine.endDucking()
        engine.updateExternalAudioStatus(isOtherAudioPlaying: true)
        engine.updateExternalAudioStatus(isOtherAudioPlaying: false)
        engine.handleScenePhase(.background)
        engine.handleScenePhase(.active)

        XCTAssertFalse(engine.isEngineStarted)
        XCTAssertFalse(engine.isAmbiencePlaying)
    }

    @MainActor
    func testQuadraticVolumeCurveAndClamping() {
        XCTAssertEqual(YogaAudioEngine.effectiveGain(forSlider: 0.0), 0.0, accuracy: 0.0001)
        XCTAssertEqual(YogaAudioEngine.effectiveGain(forSlider: 0.001), 0.0, accuracy: 0.0001)
        XCTAssertEqual(YogaAudioEngine.effectiveGain(forSlider: 0.5), 0.25, accuracy: 0.0001)
        XCTAssertEqual(YogaAudioEngine.effectiveGain(forSlider: 1.0), 1.0, accuracy: 0.0001)
        XCTAssertEqual(YogaAudioEngine.effectiveGain(forSlider: -0.5), 0.0, accuracy: 0.0001)
        XCTAssertEqual(YogaAudioEngine.effectiveGain(forSlider: 2.0), 1.0, accuracy: 0.0001)

        XCTAssertEqual(YogaAudioEngine.effectiveGain(forSlider: 1.0, isMuted: true), 0.0, accuracy: 0.0001)
        XCTAssertEqual(YogaAudioEngine.effectiveGain(forSlider: 0.5, isMuted: true), 0.0, accuracy: 0.0001)
    }

    @MainActor
    func testDuckingRefCountBalancedAndClampedAtZero() throws {
        let defaults = try makeIsolatedDefaults()
        let engine = YogaAudioEngine(defaults: defaults)

        XCTAssertEqual(engine.duckingRefCount, 0)
        XCTAssertEqual(engine.currentDuckGain, 1.0, accuracy: 0.0001)

        engine.beginDucking()
        XCTAssertEqual(engine.duckingRefCount, 1)
        XCTAssertEqual(engine.currentDuckGain, YogaAudioEngine.duckedAmbienceGain, accuracy: 0.0001)

        engine.beginDucking()
        XCTAssertEqual(engine.duckingRefCount, 2)
        XCTAssertEqual(engine.currentDuckGain, YogaAudioEngine.duckedAmbienceGain, accuracy: 0.0001)

        engine.endDucking()
        XCTAssertEqual(engine.duckingRefCount, 1)
        XCTAssertEqual(engine.currentDuckGain, YogaAudioEngine.duckedAmbienceGain, accuracy: 0.0001)

        engine.endDucking()
        XCTAssertEqual(engine.duckingRefCount, 0)
        XCTAssertEqual(engine.currentDuckGain, 1.0, accuracy: 0.0001)

        engine.endDucking()
        engine.endDucking()
        XCTAssertEqual(engine.duckingRefCount, 0)
        XCTAssertEqual(engine.currentDuckGain, 1.0, accuracy: 0.0001)
    }

    @MainActor
    func testSFXCooldownEnforces45msPerEffect() throws {
        let defaults = try makeIsolatedDefaults()
        let engine = YogaAudioEngine(defaults: defaults)
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)

        XCTAssertTrue(engine.shouldTriggerSFX(.uiTap, now: t0))
        XCTAssertFalse(engine.shouldTriggerSFX(.uiTap, now: t0.addingTimeInterval(0.02)))
        XCTAssertTrue(engine.shouldTriggerSFX(.lockOn, now: t0.addingTimeInterval(0.02)))
        XCTAssertFalse(engine.shouldTriggerSFX(.uiTap, now: t0.addingTimeInterval(0.044)))
        XCTAssertTrue(engine.shouldTriggerSFX(.uiTap, now: t0.addingTimeInterval(0.05)))
        XCTAssertFalse(engine.shouldTriggerSFX(.lockOn, now: t0.addingTimeInterval(0.05)))
        XCTAssertTrue(engine.shouldTriggerSFX(.lockOn, now: t0.addingTimeInterval(0.07)))
    }

    @MainActor
    func testMixerSettingsPersistInUserDefaults() throws {
        let defaults = try makeIsolatedDefaults()
        let engine = YogaAudioEngine(defaults: defaults)

        let expected = AudioMixerSettings(
            ambienceVolume: 0.42,
            voiceVolume: 0.88,
            sfxVolume: 0.61,
            breathCueVolume: 0.53,
            isMuted: true,
            selectedSoundscape: .nightCosmos,
            respectExternalAudio: false
        )
        engine.settings = expected
        XCTAssertFalse(engine.isEngineStarted)

        let reloaded = YogaAudioEngine(defaults: defaults)
        XCTAssertEqual(reloaded.settings, expected)
        XCTAssertEqual(reloaded.activeSoundscape, .nightCosmos)
        XCTAssertFalse(reloaded.isEngineStarted)
    }

    @MainActor
    func testExternalAudioSuppressionMutesAmbienceOnlyWhenEnabled() throws {
        let defaults = try makeIsolatedDefaults()
        let engine = YogaAudioEngine(defaults: defaults)
        engine.settings = AudioMixerSettings(
            ambienceVolume: 0.8,
            isMuted: false,
            respectExternalAudio: true
        )

        XCTAssertEqual(engine.effectiveAmbienceGain, 0.64, accuracy: 0.0001)

        engine.updateExternalAudioStatus(isOtherAudioPlaying: true)
        XCTAssertTrue(engine.isExternalAudioActive)
        XCTAssertEqual(engine.effectiveAmbienceGain, 0.0, accuracy: 0.0001)

        engine.settings.respectExternalAudio = false
        XCTAssertEqual(engine.effectiveAmbienceGain, 0.64, accuracy: 0.0001)

        engine.settings.isMuted = true
        XCTAssertEqual(engine.effectiveAmbienceGain, 0.0, accuracy: 0.0001)

        engine.settings.isMuted = false
        engine.settings.respectExternalAudio = true
        XCTAssertEqual(engine.effectiveAmbienceGain, 0.0, accuracy: 0.0001)

        engine.updateExternalAudioStatus(isOtherAudioPlaying: false)
        XCTAssertEqual(engine.effectiveAmbienceGain, 0.64, accuracy: 0.0001)
    }

    @MainActor
    func testVoiceClipResolverAndVoiceCoachMuteGuard() {
        XCTAssertEqual(
            AudioLocaleResolver.resourceName(for: .pose("balasana"), preferredLanguages: ["en-US"]),
            "voice_en_pose_balasana"
        )
        XCTAssertEqual(
            AudioLocaleResolver.resourceName(for: .pose("pigeon"), preferredLanguages: ["ru-RU"]),
            "voice_ru_pose_pigeon"
        )
        XCTAssertEqual(
            AudioLocaleResolver.resourceName(for: .breathInhale, preferredLanguages: ["ru-RU"]),
            "voice_ru_breath_inhale"
        )
        XCTAssertEqual(
            AudioLocaleResolver.resourceName(for: .meditationIntro("morning_intention"), preferredLanguages: ["en-US"]),
            "voice_en_med_morning_intention_intro"
        )
        XCTAssertEqual(
            AudioLocaleResolver.resourceName(for: .cameraGreatForm, preferredLanguages: ["ru-RU"]),
            "voice_ru_cam_great_form"
        )
        XCTAssertEqual(
            AudioLocaleResolver.resourceName(for: .pose("balasana"), preferredLanguages: ["fr-FR"]),
            "voice_en_pose_balasana"
        )
        XCTAssertEqual(
            AudioLocaleResolver.localizedCandidateNames(for: .pose("pigeon"), preferredLanguages: ["ru-RU"]),
            ["voice_ru_pose_pigeon", "voice_en_pose_pigeon"]
        )

        let sharedEngine = YogaAudioEngine.shared
        let originalSettings = sharedEngine.settings
        let originalStarted = sharedEngine.isEngineStarted
        sharedEngine.stopAll()
        defer {
            sharedEngine.stopAll()
            sharedEngine.settings = originalSettings
        }

        sharedEngine.settings.isMuted = true
        VoiceCoach.shared.speak("Breathe deeply", force: true)
        VoiceCoach.shared.speak(cue: .pose("balasana"), fallbackText: "Child's pose", force: true)
        XCTAssertEqual(sharedEngine.duckingRefCount, 0)
        XCTAssertFalse(VoiceCoach.shared.isDuckingForSpeech)
        XCTAssertEqual(sharedEngine.isEngineStarted, originalStarted)

        sharedEngine.settings.isMuted = false
        sharedEngine.settings.voiceVolume = 0.0
        VoiceCoach.shared.speak("Hold steady", force: true)
        VoiceCoach.shared.speak(cue: .breathInhale, fallbackText: "Inhale", force: true)
        XCTAssertEqual(sharedEngine.duckingRefCount, 0)
        XCTAssertFalse(VoiceCoach.shared.isDuckingForSpeech)
        XCTAssertEqual(sharedEngine.isEngineStarted, originalStarted)
    }

    @MainActor
    // swiftlint:disable:next inclusive_language
    func testAll110MasteredAudioFilesExistInMainBundle() {
        var verifiedResources = Set<String>()

        func assertBundled(_ name: String) {
            let url = AudioResourceLocator.url(forResource: name)
            XCTAssertNotNil(url, "Missing bundled audio resource: \(name).m4a")
            XCTAssertEqual(url?.pathExtension, "m4a", "Unexpected extension for \(name)")
            verifiedResources.insert(name)
        }

        for soundscape in YogaSoundscape.allCases {
            assertBundled(soundscape.rawValue)
        }
        for sfx in YogaSFX.allCases {
            assertBundled(sfx.rawValue)
        }
        let wave5GuideOnlyKeys: Set<String> = [
            "butterfly", "side_plank", "warrior_iii",
            "bow_pose", "wide_legged_fold", "eagle_pose"
        ]
        for pose in YogaLibrary.poses {
            if !wave5GuideOnlyKeys.contains(pose.key) {
                assertBundled(AudioLocaleResolver.resourceName(for: .pose(pose.key), preferredLanguages: ["en-US"]))
                assertBundled(AudioLocaleResolver.resourceName(for: .pose(pose.key), preferredLanguages: ["ru-RU"]))
            }
            assertBundled(AudioLocaleResolver.resourceName(for: .poseGuide(pose.key), preferredLanguages: ["en-US"]))
            assertBundled(AudioLocaleResolver.resourceName(for: .poseGuide(pose.key), preferredLanguages: ["ru-RU"]))
        }

        let flowCues: [YogaVoiceCue] = [
            .breathInhale,
            .breathHold,
            .breathExhale,
            .holdComplete,
            .sessionComplete,
            .cameraStepInFrame,
            .cameraGreatForm,
            .cameraPrepStepBack
        ]
        for cue in flowCues {
            assertBundled(AudioLocaleResolver.resourceName(for: cue, preferredLanguages: ["en-US"]))
            assertBundled(AudioLocaleResolver.resourceName(for: cue, preferredLanguages: ["ru-RU"]))
        }

        let guidedMeditationKeys = MeditationLibrary.all.filter(\.guided).map(\.key)
        XCTAssertEqual(guidedMeditationKeys.count, 12)
        for key in guidedMeditationKeys {
            assertBundled(AudioLocaleResolver.resourceName(for: .meditationIntro(key), preferredLanguages: ["en-US"]))
            assertBundled(AudioLocaleResolver.resourceName(for: .meditationIntro(key), preferredLanguages: ["ru-RU"]))
        }

        XCTAssertEqual(verifiedResources.count, 200)
    }

    @MainActor
    func testHapticsManagerSyncMethodsSafeOnSimulator() {
        let haptics = HapticsManager.shared
        haptics.playBreathInhale(duration: 4.0)
        haptics.playBreathInhale(duration: 0.1)
        haptics.playBreathHold()
        haptics.playBreathExhale(duration: 4.0)
        haptics.playBreathExhale(duration: 15.0)
        haptics.playPoseLockOn()
        haptics.playStageEvolution()
    }
}
