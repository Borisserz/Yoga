# Yoga 2.0 — Wave 3: 4-Bus `YogaAudioEngine`, `CoreHaptics` & ElevenLabs Studio Audio

**Branch:** `feat/v2.0` · **Base:** `62a15f3` · **Target:** iOS `18.6+` (Swift 6 Strict Concurrency)

## Deliverables

1. **ElevenLabs Generation & EBU R128 `ffmpeg` Mastering (`scripts/` + `Yoga1/Resources/Audio/*.m4a`)**
   - `scripts/generate_elevenlabs_yoga.py` & `scripts/master_audio.py`
   - 6 seamless equal-power loop soundscapes (`amb_*`, `-24 LUFS`, `-1.5 dBTP`, 64 kbps AAC `.m4a`)
   - 14 studio SFX (`sfx_*`, `-18 LUFS`, `-1.0 dBTP`, 96 kbps AAC `.m4a`)
   - Studio EN + RU voice cues (`eleven_multilingual_v2`, `-18 LUFS`, 96 kbps AAC `.m4a`): 20×2 pose cues, 5×2 flow/breath cues, and up to 6×2 guided meditation intros.
2. **4-Bus `YogaAudioEngine` & `YogaAudioCatalog` (`Yoga1/Audio/`)**
   - `ambienceMixer -> ambienceDuckMixer`, `voiceMixer`, `sfxMixer`, `breathCueMixer -> mainMixerNode`
   - Lazy boot (`isEngineStarted == false` until playback), equal-power 1.5s crossfades + procedural soundscape fallback, quadratic volume curve (`gain = slider²`), ref-counted ducking (`0.25` `-12 dB`), `±40 cents` SFX jitter + `45 ms` cooldown, external music suppression, `ScenePhase` & audio-session interruption recovery.
   - `AudioManager.swift` kept as compatibility facade over `YogaAudioEngine.shared`.
3. **`HapticsManager` (`CoreHaptics`) & `VoiceCoach 2.0`**
   - Breathing phase haptics, pose camera lock-on pulse, sanctuary evolution celebration, graceful simulator fallback.
   - Studio `.m4a` voice cue priority with `AVSpeechSynthesizer` fallback + balanced ducking guard.
4. **`AudioMixerSheet` & Full App Wiring + Tests (`YogaAudioEngineTests`)**
   - Dual Sanctuary Day/Night `AudioMixerSheet` in More/Meditation/Breathing/Practice/Ambient spaces + `YogaApp` root injection.
   - Unit & bundle integrity tests covering lazy boot, quadratic gains, ducking ref-count, cooldowns, persistence, external-audio suppression, and every bundled `.m4a` asset.
