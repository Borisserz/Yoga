# Yoga 2.0 — Wave 4: Content Expansion, Hybrid AI Flow Builder & AI Camera Coach 2.0

**Branch:** `feat/v2.0` · **Base:** `e260f7a` · **Target:** iOS `18.6+` (Swift 6 Strict Concurrency)

## Modules & Architecture
1. **Task 1 — Expanded Sanctuary Library:** 32 poses (+12 mobility/office/restorative), 10 programs (adaptive 30-day + 9 curated tracks), 15 meditations (+6 guided), 6 breathing patterns (`4-7-8 Relax`, `Coherent 5.5-5.5`, `Nadi Shodhana`), EN+RU coaching & localization, and crisp Dual Sanctuary pose fallback cards when PNGs are pending.
2. **Task 2 — Offline `FlowBuilderEngine` + `CustomFlowModel` Persistence:** Deterministic warm-up → main → peak → cool-down flow arc respecting goals, body focus zones, experience level, duration (5–45 min), and breathing finale.
3. **Task 3 — Cloud AI Layer (`yogaAiProxy` + `AIProxyService` + `AIConsentSheet`):** DeepSeek Flash Cloud Function (15 req/day rate limit in `yoga_ai_quota`, strict pose/breath allowlist sanitization), Firebase Auth ID token, Remote Config `yoga_ai_proxy_url`, explicit consent sheet, and zero-friction offline fallback.
4. **Task 4 — `PracticeBuilderView` & Journal Weekly Reflection:** Custom builder UI, saved SwiftData flows, entry points on `TodayView` & `ProgramsTabView`, and AI weekly reflection card in `JournalView`.
5. **Task 5 — Modular Bilateral AI Pose Analyzer (32/32 Poses):** Split `YogaPoseAnalyzer.swift` into `Yoga1/AI/Algorithms/` (`PoseAnalysisTypes`, `StandingPoseAlgorithms`, `CoreAndInversionAlgorithms`, `FloorAndMobilityAlgorithms`), level-based `PoseToleranceLevel`, per-joint accuracy & primary angle arc diagnostics, full 32/32 bilateral tests.
6. **Task 6 — `PoseOverlayView 2.0`, Smart Flow Mode & Hands-Free Gestures:** Color-coded joints/bones, live angle arc badge, multi-pose camera auto-advance + post-flow summary card, stride-6 `VNDetectHumanHandPoseRequest` (`1.2s` open palm hold, `2.0s` cooldown).
