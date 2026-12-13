# Yoga 2.0 — Wave 1 (Foundation & Refactoring) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fix all 8 audited bugs, migrate local user state (sessions, journal, sanctuary XP, file-backed avatar) into SwiftData with idempotent v1→v2 migration, remove dead code, eliminate all 14 SwiftLint errors, and enable Swift 6 strict concurrency across `Yoga1` on branch `feat/v2.0`.

**Architecture:** `Yoga1.xcodeproj` uses `PBXFileSystemSynchronizedRootGroup` for `Yoga1/`, `Yoga1Tests/`, and `Yoga1UITests/`, so file additions, renames, and deletions sync automatically without editing `.pbxproj` file lists. All targets use `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, so background/off-actor helpers (`AvatarStorage`, `FrameCounter`, `VisionProcessor`, `AnalyticsManager`) are explicitly marked `nonisolated`. `AppState` remains the `@Observable` coordinator while `YogaDataStore` / `LegacyStateMigrator` handle SwiftData persistence and v1 `UserDefaults` migration idempotently.

**Tech Stack:** Swift 6.0, SwiftUI, `@Observable`, SwiftData, Vision (`VNDetectHumanBodyPoseRequest`), AVFoundation, HealthKit (`HKWorkoutBuilder`), Firebase (`Auth`, `Firestore`, `Functions`, `RemoteConfig`, `Analytics`, `Crashlytics`), XCTest.

## Global Constraints

- Platform minimum: **iOS 18.6+**; Swift **6.0** strict concurrency (`SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`).
- Build/test/lint toolchain prefix: `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` for every `xcodebuild` and `swiftlint` command.
- Simulator UDID for unit tests: `90F8DCDF-E501-4569-B3A5-943E31118175` (`iPhone 17 Pro`, iOS 26.3).
- Shared Firebase (`serzhanovich-ecosystem-ce700`): keep `yoga_*` prefixes only; do NOT modify `firebase/firestore.rules` or `firebase/functions/` in Wave 1; never delete the shared Firebase Auth user.
- Monetization & brand: **100% free** (no paywall), unified brand **`Yoga Coach & relax`** (remove all `"Yoga Epic"` occurrences).
- Code quality: **0 SwiftLint errors**, **0 compiler warnings** in `Yoga1/` sources, all `Yoga1Tests` and `firebase/functions` tests passing before completing Wave 1.

---

### Task 1: `AvatarStorage` & `AppState` Persistence Fixes (`displayName`, `reset()`, `pendingDeletionResult`)

**Files:**
- Create: `Yoga1/Persistence/AvatarStorage.swift`
- Modify: `Yoga1/Core/AppState.swift:40-63, 240-365`
- Test: `Yoga1Tests/AppStatePersistenceTests.swift`

**Interfaces:**
- Consumes: `YogaCloudDeletionResult` from `Yoga1/Managers/FirebaseManager.swift`.
- Produces:
  - `nonisolated struct AvatarStorage: Sendable` with `static let shared`, `init(directoryURL: URL? = nil)`, `func save(_ data: Data?)`, `func load() -> Data?`, `func delete()`.
  - `AppState.init(defaults: UserDefaults = .standard, avatarStorage: AvatarStorage = .shared)`
  - `AppState.pendingDeletionResult: YogaCloudDeletionResult?`
  - `AppState.Snapshot` persisting `displayName: String?` (without storing raw `avatarData` bytes in `UserDefaults`).

- [ ] **Step 1: Write the failing test in `Yoga1Tests/AppStatePersistenceTests.swift`**

```swift
import XCTest
@testable import Yoga1

@MainActor
final class AppStatePersistenceTests: XCTestCase {

    private var suiteName: String!
    private var defaults: UserDefaults!
    private var tempDir: URL!
    private var avatarStorage: AvatarStorage!

    override func setUpWithError() throws {
        suiteName = "com.borisdev.Yoga.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("YogaAvatarTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        avatarStorage = AvatarStorage(directoryURL: tempDir)
    }

    override func tearDownWithError() throws {
        if let suiteName {
            UserDefaults.standard.removePersistentDomain(forName: suiteName)
        }
        if let tempDir {
            try? FileManager.default.removeItem(at: tempDir)
        }
    }

    func testDisplayNamePersistsAcrossRestarts() {
        let first = AppState(defaults: defaults, avatarStorage: avatarStorage)
        first.updateProfile(name: "  Maya  ", avatarData: nil, avatarPresetIndex: 2)

        let reloaded = AppState(defaults: defaults, avatarStorage: avatarStorage)
        XCTAssertEqual(reloaded.displayName, "Maya")
        XCTAssertEqual(reloaded.avatarPresetIndex, 2)
    }

    func testAvatarDataSavesToFileAndNotUserDefaultsSnapshot() throws {
        let sampleImage = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        let first = AppState(defaults: defaults, avatarStorage: avatarStorage)
        first.updateProfile(name: "Boris", avatarData: sampleImage, avatarPresetIndex: 0)

        let reloaded = AppState(defaults: defaults, avatarStorage: avatarStorage)
        XCTAssertEqual(reloaded.avatarData, sampleImage)

        let rawJSON = try XCTUnwrap(defaults.data(forKey: "yoga_app_state_v2"))
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: rawJSON) as? [String: Any])
        XCTAssertNil(object["avatarData"], "Avatar binary should live on disk, not inside UserDefaults JSON")
    }

    func testLegacyAvatarDataInUserDefaultsMigratesToFileOnLoad() throws {
        let legacyBytes = Data([1, 2, 3, 4, 5])
        let legacyPayload: [String: Any] = [
            "hasCompletedOnboarding": true,
            "earnedAchievements": [],
            "completedMinutes": 15,
            "streakDays": 2,
            "moodKey": "mood.calm",
            "journalEntries": [],
            "sessions": [],
            "totalXP": 150,
            "lastSessionScore": 0,
            "onboardingLevelKey": "onb.level.beginner",
            "onboardingGoalKey": "onb.goal.flexibility",
            "avatarData": legacyBytes.base64EncodedString()
        ]
        let encoded = try JSONSerialization.data(withJSONObject: legacyPayload)
        defaults.set(encoded, forKey: "yoga_app_state_v2")

        let app = AppState(defaults: defaults, avatarStorage: avatarStorage)
        XCTAssertEqual(app.avatarData, legacyBytes)
        XCTAssertEqual(avatarStorage.load(), legacyBytes)
    }

    func testResetClearsDisplayNameMoodKeyAndAvatarFile() {
        let sampleImage = Data([10, 20, 30])
        let app = AppState(defaults: defaults, avatarStorage: avatarStorage)
        app.updateProfile(name: "Elena", avatarData: sampleImage, avatarPresetIndex: 4)
        app.updateMoodKey("mood.energized")
        app.completeSession(minutes: 10, poseKey: "tadasana", accuracy: 0.9)

        app.reset()

        XCTAssertFalse(app.hasCompletedOnboarding)
        XCTAssertEqual(app.displayName, "Yogi")
        XCTAssertEqual(app.moodKey, "mood.calm")
        XCTAssertNil(app.avatarData)
        XCTAssertNil(avatarStorage.load())
        XCTAssertEqual(app.completedMinutes, 0)
        XCTAssertEqual(app.totalXP, 0)
    }
}
```

- [ ] **Step 2: Run the test to verify it fails**

Run:
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project Yoga1.xcodeproj -scheme Yoga1 -destination 'platform=iOS Simulator,id=90F8DCDF-E501-4569-B3A5-943E31118175' -only-testing:Yoga1Tests/AppStatePersistenceTests
```
Expected: FAIL with compile error (`cannot find 'AvatarStorage' in scope`, `extra arguments at call` on `AppState`).

- [ ] **Step 3: Create `Yoga1/Persistence/AvatarStorage.swift`**

```swift
import Foundation

/// Persists the user's custom avatar photo on disk under Application Support
/// instead of embedding raw image bytes in `UserDefaults`.
nonisolated struct AvatarStorage: Sendable {
    static let shared = AvatarStorage()

    private let directoryURL: URL?
    private let fileName = "avatar.jpg"

    init(directoryURL: URL? = nil) {
        self.directoryURL = directoryURL
    }

    private func resolvedDirectoryURL() -> URL? {
        if let directoryURL { return directoryURL }
        return FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first?
            .appendingPathComponent("Yoga", isDirectory: true)
    }

    private func fileURL() -> URL? {
        resolvedDirectoryURL()?.appendingPathComponent(fileName)
    }

    func save(_ data: Data?) {
        guard let dir = resolvedDirectoryURL(), let url = fileURL() else { return }
        guard let data else {
            delete()
            return
        }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try? data.write(to: url, options: [.atomic])
    }

    func load() -> Data? {
        guard let url = fileURL() else { return nil }
        return try? Data(contentsOf: url)
    }

    func delete() {
        guard let url = fileURL() else { return }
        try? FileManager.default.removeItem(at: url)
    }
}
```

- [ ] **Step 4: Update `Yoga1/Core/AppState.swift` to use `AvatarStorage`, persist `displayName`, reset completely, and hold `pendingDeletionResult`**

Modify `Yoga1/Core/AppState.swift`:
1. Around lines 40–62, add `var pendingDeletionResult: YogaCloudDeletionResult?` and injectable dependencies (`defaults`, `avatarStorage`):

```swift
    // MARK: Transient UI state (not persisted)
    var selectedTab: Int = 0
    var activePose: YogaPose?
    var pulseAnimation: Bool = false
    var pendingDeletionResult: YogaCloudDeletionResult?

    /// Set by `AuthManager` once Firebase resolves the user.
    var currentUserId: String = "local_user"
    var displayName: String = "Yogi"

    // MARK: Avatar properties
    var avatarData: Data?
    var avatarPresetIndex: Int = 0

    private let storageKey = "yoga_app_state_v2"
    private let defaults: UserDefaults
    private let avatarStorage: AvatarStorage

    init(defaults: UserDefaults = .standard, avatarStorage: AvatarStorage = .shared) {
        self.defaults = defaults
        self.avatarStorage = avatarStorage
        load()
        // UI tests can force the main shell without walking the 10-step onboarding.
        let args = ProcessInfo.processInfo.arguments
        let env = ProcessInfo.processInfo.environment
        if args.contains("-skip-onboarding") || env["UITEST_SKIP_ONBOARDING"] == "1" {
            hasCompletedOnboarding = true
        }
    }
```

2. Update `updateProfile`, `reset()`, `Snapshot`, `persist()`, and `load()` (lines 240–365):

```swift
    func updateProfile(name: String, avatarData: Data?, avatarPresetIndex: Int) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.displayName = trimmed.isEmpty ? "Yogi" : trimmed
        self.avatarData = avatarData
        self.avatarPresetIndex = avatarPresetIndex
        avatarStorage.save(avatarData)
        persist()
    }
```

```swift
    func reset() {
        hasCompletedOnboarding = false
        earnedAchievements = []
        completedMinutes = 0
        streakDays = 0
        lastSessionDate = nil
        moodKey = "mood.calm"
        journalEntries = []
        sessions = []
        totalXP = 0
        lastSessionScore = 0
        onboardingLevelKey = "onb.level.beginner"
        onboardingGoalKey = "onb.goal.flexibility"
        completedQuestKeys = []
        focusAreaKeys = []
        weeklyTargetDays = 3
        preferredTimeKey = "onb.time.morning"
        sessionLengthMinutes = 10
        selectedTab = 0
        displayName = "Yogi"
        avatarData = nil
        avatarPresetIndex = 0
        avatarStorage.delete()
        defaults.removeObject(forKey: storageKey)
    }
```

```swift
    private struct Snapshot: Codable {
        var hasCompletedOnboarding: Bool
        var earnedAchievements: [String]
        var completedMinutes: Int
        var streakDays: Int
        var lastSessionDate: Date?
        var moodKey: String
        var journalEntries: [JournalEntry]
        var sessions: [SessionRecord]
        var totalXP: Int
        var lastSessionScore: Int
        var onboardingLevelKey: String
        var onboardingGoalKey: String
        var focusAreaKeys: [String]?
        var weeklyTargetDays: Int?
        var preferredTimeKey: String?
        var sessionLengthMinutes: Int?
        var displayName: String?
        var avatarData: Data?
        var avatarPresetIndex: Int?
        var completedQuestKeys: [String]?
    }

    private func persist() {
        let snapshot = Snapshot(
            hasCompletedOnboarding: hasCompletedOnboarding,
            earnedAchievements: earnedAchievements,
            completedMinutes: completedMinutes,
            streakDays: streakDays,
            lastSessionDate: lastSessionDate,
            moodKey: moodKey,
            journalEntries: journalEntries,
            sessions: sessions,
            totalXP: totalXP,
            lastSessionScore: lastSessionScore,
            onboardingLevelKey: onboardingLevelKey,
            onboardingGoalKey: onboardingGoalKey,
            focusAreaKeys: focusAreaKeys,
            weeklyTargetDays: weeklyTargetDays,
            preferredTimeKey: preferredTimeKey,
            sessionLengthMinutes: sessionLengthMinutes,
            displayName: displayName,
            avatarData: nil,
            avatarPresetIndex: avatarPresetIndex,
            completedQuestKeys: completedQuestKeys
        )
        if let data = try? JSONEncoder().encode(snapshot) {
            defaults.set(data, forKey: storageKey)
        }
    }

    private func load() {
        guard let data = defaults.data(forKey: storageKey),
              let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) else {
            hasCompletedOnboarding = defaults.bool(forKey: "hasCompletedOnboarding")
            avatarData = avatarStorage.load()
            return
        }
        hasCompletedOnboarding = snapshot.hasCompletedOnboarding
        earnedAchievements = snapshot.earnedAchievements
        completedMinutes = snapshot.completedMinutes
        streakDays = snapshot.streakDays
        lastSessionDate = snapshot.lastSessionDate
        moodKey = snapshot.moodKey
        journalEntries = snapshot.journalEntries
        sessions = snapshot.sessions
        totalXP = snapshot.totalXP
        lastSessionScore = snapshot.lastSessionScore
        onboardingLevelKey = snapshot.onboardingLevelKey
        onboardingGoalKey = snapshot.onboardingGoalKey
        focusAreaKeys = snapshot.focusAreaKeys ?? []
        weeklyTargetDays = snapshot.weeklyTargetDays ?? 3
        preferredTimeKey = snapshot.preferredTimeKey ?? "onb.time.morning"
        sessionLengthMinutes = snapshot.sessionLengthMinutes ?? 10
        let loadedName = snapshot.displayName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        displayName = loadedName.isEmpty ? "Yogi" : loadedName
        avatarPresetIndex = snapshot.avatarPresetIndex ?? 0
        completedQuestKeys = snapshot.completedQuestKeys ?? []

        if let diskAvatar = avatarStorage.load() {
            avatarData = diskAvatar
        } else if let legacyAvatar = snapshot.avatarData {
            avatarStorage.save(legacyAvatar)
            avatarData = legacyAvatar
            persist()
        }
    }
```

- [ ] **Step 5: Run tests to verify they pass**

Run:
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project Yoga1.xcodeproj -scheme Yoga1 -destination 'platform=iOS Simulator,id=90F8DCDF-E501-4569-B3A5-943E31118175' -only-testing:Yoga1Tests/AppStatePersistenceTests
```
Expected: PASS (4/4 tests in `AppStatePersistenceTests`).

- [ ] **Step 6: Commit**

```bash
git add Yoga1/Persistence/AvatarStorage.swift Yoga1/Core/AppState.swift Yoga1Tests/AppStatePersistenceTests.swift
git commit -m "fix(persistence): persist displayName, move avatar to disk, and reset completely"
```

---

### Task 2: SwiftData Models (`YogaPersistenceModels`) & Idempotent v1→v2 Migration (`LegacyStateMigrator`)

**Files:**
- Create: `Yoga1/Persistence/YogaPersistenceModels.swift`
- Create: `Yoga1/Persistence/LegacyStateMigrator.swift`
- Modify: `Yoga1/Core/AppState.swift:50-65, 170-286`
- Test: `Yoga1Tests/LegacyStateMigrationTests.swift`

**Interfaces:**
- Consumes: `YogaCourse`, `CourseDay` from `Yoga1/Models/CourseModels.swift`; `SessionRecord`, `JournalEntry` from `Yoga1/Models/YogaModels.swift`; `AppState` from Task 1.
- Produces:
  - `SessionRecordModel`, `JournalEntryModel`, `CustomFlowModel`, `SanctuaryStateModel` (`@Model` classes)
  - `YogaModelContainer.makeSchema() -> Schema`, `YogaModelContainer.makeContainer(inMemory: Bool = false) throws -> ModelContainer`
  - `LegacyStateMigrator.migrateIfNeeded(app: AppState, context: ModelContext, defaults: UserDefaults = .standard)`
  - `AppState.attachModelContext(_ context: ModelContext)`

- [ ] **Step 1: Write the failing test in `Yoga1Tests/LegacyStateMigrationTests.swift`**

```swift
import XCTest
import SwiftData
@testable import Yoga1

@MainActor
final class LegacyStateMigrationTests: XCTestCase {

    private var suiteName: String!
    private var defaults: UserDefaults!
    private var tempDir: URL!
    private var avatarStorage: AvatarStorage!
    private var container: ModelContainer!

    override func setUpWithError() throws {
        suiteName = "com.borisdev.Yoga.migration.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("YogaMigration-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        avatarStorage = AvatarStorage(directoryURL: tempDir)
        container = try YogaModelContainer.makeContainer(inMemory: true)
    }

    override func tearDownWithError() throws {
        if let suiteName {
            UserDefaults.standard.removePersistentDomain(forName: suiteName)
        }
        if let tempDir {
            try? FileManager.default.removeItem(at: tempDir)
        }
    }

    func testMigrationCopiesSessionsJournalAndSanctuaryXPIdempotently() throws {
        let app = AppState(defaults: defaults, avatarStorage: avatarStorage)
        app.completeSession(minutes: 12, poseKey: "vrksasana", accuracy: 0.85)
        app.addEntry("Felt grounded after tree pose.")
        let context = ModelContext(container)

        LegacyStateMigrator.migrateIfNeeded(app: app, context: context, defaults: defaults)
        LegacyStateMigrator.migrateIfNeeded(app: app, context: context, defaults: defaults)

        let sessions = try context.fetch(FetchDescriptor<SessionRecordModel>())
        let entries = try context.fetch(FetchDescriptor<JournalEntryModel>())
        let sanctuary = try context.fetch(FetchDescriptor<SanctuaryStateModel>())

        XCTAssertEqual(sessions.count, 1)
        XCTAssertEqual(sessions.first?.durationMinutes, 12)
        XCTAssertEqual(sessions.first?.poseKey, "vrksasana")
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries.first?.text, "Felt grounded after tree pose.")
        XCTAssertEqual(sanctuary.count, 1)
        XCTAssertEqual(sanctuary.first?.gardenXP, app.totalXP)
        XCTAssertTrue(defaults.bool(forKey: LegacyStateMigrator.migratedFlagKey))
    }

    func testAttachedContextMirrorsNewSessionsAndEntriesAndClearsOnReset() throws {
        let app = AppState(defaults: defaults, avatarStorage: avatarStorage)
        let context = ModelContext(container)
        app.attachModelContext(context, defaults: defaults)

        app.completeSession(minutes: 8, poseKey: "plank", accuracy: 0.9)
        app.addEntry("Steady plank hold.")

        XCTAssertEqual(try context.fetch(FetchDescriptor<SessionRecordModel>()).count, 1)
        XCTAssertEqual(try context.fetch(FetchDescriptor<JournalEntryModel>()).count, 1)
        XCTAssertEqual(try context.fetch(FetchDescriptor<SanctuaryStateModel>()).first?.gardenXP, app.totalXP)

        app.reset()

        XCTAssertEqual(try context.fetch(FetchDescriptor<SessionRecordModel>()).count, 0)
        XCTAssertEqual(try context.fetch(FetchDescriptor<JournalEntryModel>()).count, 0)
        XCTAssertEqual(try context.fetch(FetchDescriptor<SanctuaryStateModel>()).count, 0)
    }
}
```

- [ ] **Step 2: Run the test to verify it fails**

Run:
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project Yoga1.xcodeproj -scheme Yoga1 -destination 'platform=iOS Simulator,id=90F8DCDF-E501-4569-B3A5-943E31118175' -only-testing:Yoga1Tests/LegacyStateMigrationTests
```
Expected: FAIL with compile errors (`YogaModelContainer` and `LegacyStateMigrator` not found).

- [ ] **Step 3: Create `Yoga1/Persistence/YogaPersistenceModels.swift`**

```swift
import Foundation
import SwiftData

@Model
final class SessionRecordModel {
    var recordId: UUID
    var date: Date
    var durationMinutes: Int
    var poseKey: String?
    var programId: UUID?
    var accuracy: Double?
    var source: String

    init(
        recordId: UUID = UUID(),
        date: Date = Date(),
        durationMinutes: Int,
        poseKey: String? = nil,
        programId: UUID? = nil,
        accuracy: Double? = nil,
        source: String = "practice"
    ) {
        self.recordId = recordId
        self.date = date
        self.durationMinutes = durationMinutes
        self.poseKey = poseKey
        self.programId = programId
        self.accuracy = accuracy
        self.source = source
    }
}

@Model
final class JournalEntryModel {
    var entryId: UUID
    var date: Date
    var text: String
    var moodKey: String
    var aiReflection: String?

    init(
        entryId: UUID = UUID(),
        date: Date = Date(),
        text: String,
        moodKey: String = "mood.calm",
        aiReflection: String? = nil
    ) {
        self.entryId = entryId
        self.date = date
        self.text = text
        self.moodKey = moodKey
        self.aiReflection = aiReflection
    }
}

@Model
final class CustomFlowModel {
    var flowId: UUID
    var title: String
    var poseKeys: [String]
    var breathKey: String?
    var totalMinutes: Int
    var createdAt: Date
    var isAIGenerated: Bool

    init(
        flowId: UUID = UUID(),
        title: String,
        poseKeys: [String],
        breathKey: String? = nil,
        totalMinutes: Int,
        createdAt: Date = Date(),
        isAIGenerated: Bool = false
    ) {
        self.flowId = flowId
        self.title = title
        self.poseKeys = poseKeys
        self.breathKey = breathKey
        self.totalMinutes = totalMinutes
        self.createdAt = createdAt
        self.isAIGenerated = isAIGenerated
    }
}

@Model
final class SanctuaryStateModel {
    var stage: Int
    var gardenXP: Int
    var selectedDecorIds: [String]
    var seasonTheme: String

    init(
        stage: Int = 1,
        gardenXP: Int = 0,
        selectedDecorIds: [String] = [],
        seasonTheme: String = "auto"
    ) {
        self.stage = stage
        self.gardenXP = gardenXP
        self.selectedDecorIds = selectedDecorIds
        self.seasonTheme = seasonTheme
    }
}

enum YogaModelContainer {
    static let models: [any PersistentModel.Type] = [
        YogaCourse.self,
        CourseDay.self,
        SessionRecordModel.self,
        JournalEntryModel.self,
        CustomFlowModel.self,
        SanctuaryStateModel.self
    ]

    static func makeSchema() -> Schema {
        Schema(models)
    }

    static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let config = ModelConfiguration(schema: makeSchema(), isStoredInMemoryOnly: inMemory)
        return try ModelContainer(for: makeSchema(), configurations: [config])
    }
}
```

- [ ] **Step 4: Create `Yoga1/Persistence/LegacyStateMigrator.swift`**

```swift
import Foundation
import SwiftData

/// Idempotent v1 (`UserDefaults`) -> v2 (`SwiftData`) migrator.
/// Leaves the v1 snapshot intact until SwiftData saves cleanly, and deduplicates by UUID.
enum LegacyStateMigrator {
    static let migratedFlagKey = "didMigrateToSwiftDataV2"

    static func migrateIfNeeded(
        app: AppState,
        context: ModelContext,
        defaults: UserDefaults = .standard
    ) {
        guard !defaults.bool(forKey: migratedFlagKey) else { return }

        let existingSessionIDs = Set(
            ((try? context.fetch(FetchDescriptor<SessionRecordModel>())) ?? []).map(\.recordId)
        )
        for session in app.sessions where !existingSessionIDs.contains(session.id) {
            context.insert(
                SessionRecordModel(
                    recordId: session.id,
                    date: session.date,
                    durationMinutes: session.durationMinutes,
                    poseKey: session.poseKey,
                    accuracy: session.accuracy
                )
            )
        }

        let existingEntryIDs = Set(
            ((try? context.fetch(FetchDescriptor<JournalEntryModel>())) ?? []).map(\.entryId)
        )
        for entry in app.journalEntries where !existingEntryIDs.contains(entry.id) {
            context.insert(
                JournalEntryModel(
                    entryId: entry.id,
                    date: entry.date,
                    text: entry.text,
                    moodKey: app.moodKey
                )
            )
        }

        let existingSanctuary = (try? context.fetch(FetchDescriptor<SanctuaryStateModel>())) ?? []
        if existingSanctuary.isEmpty {
            let stage = sanctuaryStage(forXP: app.totalXP)
            context.insert(SanctuaryStateModel(stage: stage, gardenXP: app.totalXP))
        }

        do {
            if context.hasChanges {
                try context.save()
            }
            defaults.set(true, forKey: migratedFlagKey)
        } catch {
            #if DEBUG
            print("SwiftData migration failed: \(error.localizedDescription)")
            #endif
        }
    }

    static func sanctuaryStage(forXP xp: Int) -> Int {
        switch xp {
        case 2000...: return 6
        case 1200...: return 5
        case 700...: return 4
        case 350...: return 3
        case 100...: return 2
        default: return 1
        }
    }
}
```

- [ ] **Step 5: Hook `ModelContext` syncing into `Yoga1/Core/AppState.swift`**

In `Yoga1/Core/AppState.swift`:
1. Add `import SwiftData` at the top and a private property `private var modelContext: ModelContext?`.
2. Add `attachModelContext(_:defaults:)`:

```swift
    func attachModelContext(_ context: ModelContext, defaults: UserDefaults? = nil) {
        self.modelContext = context
        LegacyStateMigrator.migrateIfNeeded(app: self, context: context, defaults: defaults ?? self.defaults)
    }
```

3. Inside `completeSession(minutes:poseKey:accuracy:)` (right after `let record = SessionRecord(...)`):

```swift
        let record = SessionRecord(durationMinutes: awarded, poseKey: poseKey, accuracy: accuracy)
        sessions.append(record)
        if let modelContext {
            modelContext.insert(
                SessionRecordModel(
                    recordId: record.id,
                    date: record.date,
                    durationMinutes: awarded,
                    poseKey: poseKey,
                    accuracy: accuracy
                )
            )
        }
```
And right after `totalXP += awarded * 10 + accuracyBonus`:
```swift
        syncSanctuaryXP()
```
With helper:
```swift
    private func syncSanctuaryXP() {
        guard let modelContext else { return }
        let states = (try? modelContext.fetch(FetchDescriptor<SanctuaryStateModel>())) ?? []
        let targetStage = LegacyStateMigrator.sanctuaryStage(forXP: totalXP)
        if let state = states.first {
            state.gardenXP = totalXP
            state.stage = max(state.stage, targetStage)
        } else {
            modelContext.insert(SanctuaryStateModel(stage: targetStage, gardenXP: totalXP))
        }
        try? modelContext.save()
    }
```

4. Inside `addEntry(_ text: String)`:
```swift
        let entry = JournalEntry(text: trimmed)
        journalEntries.insert(entry, at: 0)
        if let modelContext {
            modelContext.insert(
                JournalEntryModel(
                    entryId: entry.id,
                    date: entry.date,
                    text: trimmed,
                    moodKey: moodKey
                )
            )
            try? modelContext.save()
        }
```

5. Inside `reset()`, delete SwiftData records if `modelContext` is attached and clear the migration flag:
```swift
        if let modelContext {
            clearSwiftDataRecords(in: modelContext)
        }
        defaults.removeObject(forKey: LegacyStateMigrator.migratedFlagKey)
```
With helper:
```swift
    private func clearSwiftDataRecords(in context: ModelContext) {
        ((try? context.fetch(FetchDescriptor<SessionRecordModel>())) ?? []).forEach(context.delete)
        ((try? context.fetch(FetchDescriptor<JournalEntryModel>())) ?? []).forEach(context.delete)
        ((try? context.fetch(FetchDescriptor<CustomFlowModel>())) ?? []).forEach(context.delete)
        ((try? context.fetch(FetchDescriptor<SanctuaryStateModel>())) ?? []).forEach(context.delete)
        let days = (try? context.fetch(FetchDescriptor<CourseDay>())) ?? []
        for day in days {
            day.isCompleted = false
        }
        try? context.save()
    }
```

- [ ] **Step 6: Run tests to verify they pass**

Run:
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project Yoga1.xcodeproj -scheme Yoga1 -destination 'platform=iOS Simulator,id=90F8DCDF-E501-4569-B3A5-943E31118175' -only-testing:Yoga1Tests/LegacyStateMigrationTests
```
Expected: PASS (2/2 tests in `LegacyStateMigrationTests`).

- [ ] **Step 7: Commit**

```bash
git add Yoga1/Persistence/YogaPersistenceModels.swift Yoga1/Persistence/LegacyStateMigrator.swift Yoga1/Core/AppState.swift Yoga1Tests/LegacyStateMigrationTests.swift
git commit -m "feat(persistence): add SwiftData v2 models and idempotent v1->v2 migrator"
```

---

### Task 3: Refactor `CameraManager` (`@Observable`, Swift 6 Vision Pipeline, Remove Unused 30fps Hand-Pose & `force_cast`)

**Files:**
- Modify: `Yoga1/AI/CameraManager.swift:1-285`
- Modify: `Yoga1/AI/AICameraSessionView.swift:5-15`
- Test: `Yoga1Tests/CameraManagerTests.swift`

**Interfaces:**
- Produces:
  - `@Observable final class CameraManager` with observable `joints`, `isAuthorized`, `authorizationStatus`, `isSimulator`.
  - `nonisolated final class FrameCounter: @unchecked Sendable` (`incrementAndCheck(stride:) -> Bool`, `reset()`).
  - `nonisolated final class VisionProcessor: @unchecked Sendable` (`process(sampleBuffer:) throws -> [VNHumanBodyPoseObservation.JointName: CGPoint]`).

- [ ] **Step 1: Write the failing test in `Yoga1Tests/CameraManagerTests.swift`**

```swift
import XCTest
import AVFoundation
@testable import Yoga1

final class CameraManagerTests: XCTestCase {

    func testFrameCounterRespectsStrideAndResets() {
        let counter = FrameCounter()
        XCTAssertFalse(counter.incrementAndCheck(stride: 2))
        XCTAssertTrue(counter.incrementAndCheck(stride: 2))
        XCTAssertFalse(counter.incrementAndCheck(stride: 2))
        XCTAssertTrue(counter.incrementAndCheck(stride: 2))

        counter.reset()
        XCTAssertFalse(counter.incrementAndCheck(stride: 2))
        XCTAssertTrue(counter.incrementAndCheck(stride: 2))
    }

    @MainActor
    func testCameraManagerStartsWithSafeDefaults() {
        let manager = CameraManager()
        XCTAssertTrue(manager.joints.isEmpty)
        XCTAssertFalse(manager.isAuthorized)
        XCTAssertEqual(manager.authorizationStatus, AVCaptureDevice.authorizationStatus(for: .video))
    }
}
```

- [ ] **Step 2: Run the test to verify it fails (with Swift 6 actor warnings or `CameraManager` API mismatch)**

Run:
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project Yoga1.xcodeproj -scheme Yoga1 -destination 'platform=iOS Simulator,id=90F8DCDF-E501-4569-B3A5-943E31118175' -only-testing:Yoga1Tests/CameraManagerTests
```
Expected: Fails or hits Swift 6 main-actor isolation issues on `FrameCounter` (`SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` makes `FrameCounter.incrementAndCheck` main-actor isolated unless `nonisolated`).

- [ ] **Step 3: Refactor `Yoga1/AI/CameraManager.swift`**

Replace lines 1–281 of `Yoga1/AI/CameraManager.swift` with `@Observable`, explicit `nonisolated` background Vision types, iOS 17+ `videoRotationAngle`, and safe optional `AVCaptureVideoPreviewLayer` cast (keep `PoseOverlayView` intact at bottom of file):

```swift
internal import SwiftUI
import AVFoundation
import Vision
import Observation

// MARK: - CameraManager

@MainActor
@Observable
final class CameraManager {
    var joints: [VNHumanBodyPoseObservation.JointName: CGPoint] = [:]
    var isAuthorized = false
    var authorizationStatus: AVAuthorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
    var isSimulator = false

    let session = AVCaptureSession()
    private let videoOutput = AVCaptureVideoDataOutput()
    private let sessionQueue = DispatchQueue(label: "com.yoga1.sessionQueue", qos: .userInitiated)
    private let cameraQueue = DispatchQueue(label: "com.yoga1.cameraQueue", qos: .userInitiated)
    private var cameraDelegate: CameraDelegate?

    init() {
        #if targetEnvironment(simulator)
        isSimulator = true
        #endif
    }

    func checkPermission() {
        #if targetEnvironment(simulator)
        isSimulator = true
        return
        #else
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        authorizationStatus = status

        switch status {
        case .authorized:
            isAuthorized = true
            setupSession()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.authorizationStatus = granted ? .authorized : .denied
                    self.isAuthorized = granted
                    if granted { self.setupSession() }
                }
            }
        default:
            isAuthorized = false
        }
        #endif
    }

    private func setupSession() {
        guard !session.isRunning else { return }
        session.beginConfiguration()
        session.sessionPreset = .hd1280x720

        guard let videoDevice = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
              let videoInput = try? AVCaptureDeviceInput(device: videoDevice),
              session.canAddInput(videoInput) else {
            session.commitConfiguration()
            return
        }

        try? videoDevice.lockForConfiguration()
        if videoDevice.isFocusModeSupported(.continuousAutoFocus) {
            videoDevice.focusMode = .continuousAutoFocus
        }
        if videoDevice.isExposureModeSupported(.continuousAutoExposure) {
            videoDevice.exposureMode = .continuousAutoExposure
        }
        videoDevice.unlockForConfiguration()

        session.addInput(videoInput)

        let smoother = JointSmoother(alpha: 0.3)
        let delegate = CameraDelegate { [weak self] newJoints in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.joints = smoother.smooth(newJoints)
            }
        }
        self.cameraDelegate = delegate

        videoOutput.alwaysDiscardsLateVideoFrames = true
        videoOutput.setSampleBufferDelegate(delegate, queue: cameraQueue)

        if session.canAddOutput(videoOutput) {
            session.addOutput(videoOutput)
            if let connection = videoOutput.connection(with: .video) {
                if connection.isVideoRotationAngleSupported(90) {
                    connection.videoRotationAngle = 90
                }
                if connection.isVideoMirroringSupported {
                    connection.isVideoMirrored = true
                }
            }
        }

        session.commitConfiguration()
        let captureSession = session
        sessionQueue.async {
            if !captureSession.isRunning {
                captureSession.startRunning()
            }
        }
    }

    func stopSession() {
        videoOutput.setSampleBufferDelegate(nil, queue: nil)
        let captureSession = session
        sessionQueue.async {
            if captureSession.isRunning {
                captureSession.stopRunning()
            }
        }
    }
}

// MARK: - JointSmoother

@MainActor
private final class JointSmoother {
    private var smoothed: [VNHumanBodyPoseObservation.JointName: CGPoint] = [:]
    private let alpha: CGFloat

    init(alpha: CGFloat) {
        self.alpha = alpha
    }

    func smooth(_ newJoints: [VNHumanBodyPoseObservation.JointName: CGPoint]) -> [VNHumanBodyPoseObservation.JointName: CGPoint] {
        for (key, newPoint) in newJoints {
            if let existing = smoothed[key] {
                smoothed[key] = CGPoint(
                    x: existing.x + alpha * (newPoint.x - existing.x),
                    y: existing.y + alpha * (newPoint.y - existing.y)
                )
            } else {
                smoothed[key] = newPoint
            }
        }
        smoothed = smoothed.filter { newJoints.keys.contains($0.key) }
        return smoothed
    }
}

// MARK: - FrameCounter

nonisolated final class FrameCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0

    func incrementAndCheck(stride: Int) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        count += 1
        return count % max(1, stride) == 0
    }

    func reset() {
        lock.lock()
        defer { lock.unlock() }
        count = 0
    }
}

// MARK: - VisionProcessor

nonisolated final class VisionProcessor: @unchecked Sendable {
    private let bodyRequest = VNDetectHumanBodyPoseRequest()

    func process(sampleBuffer: CMSampleBuffer) throws -> [VNHumanBodyPoseObservation.JointName: CGPoint] {
        let handler = VNImageRequestHandler(cmSampleBuffer: sampleBuffer, orientation: .up, options: [:])
        try handler.perform([bodyRequest])

        guard let body = bodyRequest.results?.first,
              let recognizedPoints = try? body.recognizedPoints(.all) else {
            return [:]
        }

        var normalizedJoints: [VNHumanBodyPoseObservation.JointName: CGPoint] = [:]
        for (key, point) in recognizedPoints where point.confidence > 0.2 {
            normalizedJoints[key] = CGPoint(x: point.location.x, y: 1.0 - point.location.y)
        }
        return normalizedJoints
    }
}

// MARK: - CameraDelegate

nonisolated final class CameraDelegate: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    private let onUpdate: @Sendable ([VNHumanBodyPoseObservation.JointName: CGPoint]) -> Void
    private let bodyFrameCounter = FrameCounter()
    private let visionProcessor = VisionProcessor()

    init(onUpdate: @escaping @Sendable ([VNHumanBodyPoseObservation.JointName: CGPoint]) -> Void) {
        self.onUpdate = onUpdate
        super.init()
    }

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        guard bodyFrameCounter.incrementAndCheck(stride: 2) else { return }

        do {
            let joints = try visionProcessor.process(sampleBuffer: sampleBuffer)
            onUpdate(joints)
        } catch {
            if (error as NSError).code != -10810 {
                print("⚠️ Vision request failed: \(error.localizedDescription)")
            }
        }
    }
}

// MARK: - CameraPreview

struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    class VideoPreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var videoPreviewLayer: AVCaptureVideoPreviewLayer? { layer as? AVCaptureVideoPreviewLayer }
    }

    func makeUIView(context: Context) -> VideoPreviewView {
        let view = VideoPreviewView()
        view.videoPreviewLayer?.session = session
        view.videoPreviewLayer?.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: VideoPreviewView, context: Context) {}
}
```

- [ ] **Step 4: Update `Yoga1/AI/AICameraSessionView.swift` line 8**

Change `@StateObject private var cameraManager = CameraManager()` to:

```swift
    @State private var cameraManager = CameraManager()
```

- [ ] **Step 5: Run tests to verify they pass**

Run:
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project Yoga1.xcodeproj -scheme Yoga1 -destination 'platform=iOS Simulator,id=90F8DCDF-E501-4569-B3A5-943E31118175' -only-testing:Yoga1Tests/CameraManagerTests
```
Expected: PASS (2/2 tests in `CameraManagerTests`).

- [ ] **Step 6: Commit**

```bash
git add Yoga1/AI/CameraManager.swift Yoga1/AI/AICameraSessionView.swift Yoga1Tests/CameraManagerTests.swift
git commit -m "refactor(ai): convert CameraManager to @Observable and Swift 6 nonisolated Vision"
```

---

### Task 4: Make `DownwardDog`, `Tadasana`, `Utkatasana`, and `Bakasana` Bilateral

**Files:**
- Modify: `Yoga1/AI/YogaPoseAnalyzer.swift:89-289, 319-348`
- Test: `Yoga1Tests/PoseAlgorithmTests.swift`

**Interfaces:**
- Consumes: `YogaPoseAlgorithm`, `SidePoints`, `bestSide(_:)` in `Yoga1/AI/YogaPoseAnalyzer.swift`.
- Produces: bilateral joint detection (`left` preferred, `right` fallback) in `DownwardDogAlgorithm`, `TadasanaAlgorithm`, `UtkatasanaAlgorithm`, and `BakasanaAlgorithm`.

- [ ] **Step 1: Write the failing bilateral tests in `Yoga1Tests/PoseAlgorithmTests.swift`**

Append to `Yoga1Tests/PoseAlgorithmTests.swift`:

```swift
    func testDownwardDogWorksFromRightSide() {
        let joints: Joints = [
            .rightWrist: CGPoint(x: 0.20, y: 0.85),
            .rightShoulder: CGPoint(x: 0.35, y: 0.65),
            .rightHip: CGPoint(x: 0.55, y: 0.35),
            .rightAnkle: CGPoint(x: 0.80, y: 0.85)
        ]
        XCTAssertTrue(DownwardDogAlgorithm().analyze(joints: joints).isCorrect)
    }

    func testTadasanaWorksFromRightSide() {
        let joints: Joints = [
            .rightShoulder: CGPoint(x: 0.50, y: 0.20),
            .rightHip: CGPoint(x: 0.50, y: 0.50),
            .rightKnee: CGPoint(x: 0.50, y: 0.75),
            .rightAnkle: CGPoint(x: 0.50, y: 0.95),
            .leftAnkle: CGPoint(x: 0.52, y: 0.95)
        ]
        XCTAssertTrue(TadasanaAlgorithm().analyze(joints: joints).isCorrect)
    }

    func testUtkatasanaWorksFromRightSide() {
        let joints: Joints = [
            .rightWrist: CGPoint(x: 0.65, y: 0.15),
            .rightShoulder: CGPoint(x: 0.55, y: 0.35),
            .rightHip: CGPoint(x: 0.42, y: 0.60),
            .rightKnee: CGPoint(x: 0.62, y: 0.72),
            .rightAnkle: CGPoint(x: 0.58, y: 0.95)
        ]
        XCTAssertTrue(UtkatasanaAlgorithm().analyze(joints: joints).isCorrect)
    }

    func testBakasanaWorksFromRightSide() {
        let joints: Joints = [
            .rightWrist: CGPoint(x: 0.40, y: 0.85),
            .rightElbow: CGPoint(x: 0.42, y: 0.68),
            .rightKnee: CGPoint(x: 0.48, y: 0.65),
            .rightAnkle: CGPoint(x: 0.68, y: 0.68)
        ]
        XCTAssertTrue(BakasanaAlgorithm().analyze(joints: joints).isCorrect)
    }
```

- [ ] **Step 2: Run the test to verify it fails**

Run:
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project Yoga1.xcodeproj -scheme Yoga1 -destination 'platform=iOS Simulator,id=90F8DCDF-E501-4569-B3A5-943E31118175' -only-testing:Yoga1Tests/PoseAlgorithmTests
```
Expected: FAIL on all 4 new `WorksFromRightSide` tests (`XCTAssertTrue failed`).

- [ ] **Step 3: Update `DownwardDogAlgorithm`, `TadasanaAlgorithm`, `UtkatasanaAlgorithm`, and `BakasanaAlgorithm` in `Yoga1/AI/YogaPoseAnalyzer.swift`**

Add a partial-side helper right next to `bestSide` and update the 4 algorithms:

```swift
// MARK: - Downward Dog (Адхо Мукха Шванасана)

struct DownwardDogAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "downward_dog"

    init() {}

    func analyze(joints: [VNHumanBodyPoseObservation.JointName: CGPoint]) -> (isCorrect: Bool, feedback: String) {
        let resolved: (wrist: CGPoint, shoulder: CGPoint, hip: CGPoint, ankle: CGPoint)? = {
            if let wr = joints[.leftWrist], let sh = joints[.leftShoulder],
               let hp = joints[.leftHip], let an = joints[.leftAnkle] {
                return (wr, sh, hp, an)
            }
            if let wr = joints[.rightWrist], let sh = joints[.rightShoulder],
               let hp = joints[.rightHip], let an = joints[.rightAnkle] {
                return (wr, sh, hp, an)
            }
            return nil
        }()

        guard let side = resolved else {
            return (false, String(localized: "Turn sideways to the camera"))
        }

        let hipAngle = side.shoulder.angle(to: side.hip, p3: side.ankle)
        if hipAngle > 110 {
            return (false, String(localized: "Lift your hips higher to sharpen the angle"))
        }
        if hipAngle < 45 {
            return (false, String(localized: "Widen your stance, the angle is too sharp"))
        }

        let armAngle = side.wrist.angle(to: side.shoulder, p3: side.hip)
        if armAngle < 150 {
            return (false, String(localized: "Straighten your arms and lengthen your back"))
        }

        return (true, String(localized: "Perfect downward dog!"))
    }
}

// MARK: - Tadasana

struct TadasanaAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "tadasana"

    init() {}

    func analyze(joints: [VNHumanBodyPoseObservation.JointName: CGPoint]) -> (isCorrect: Bool, feedback: String) {
        let legAndTorso: (ankle: CGPoint, knee: CGPoint, hip: CGPoint, shoulder: CGPoint)? = {
            if let an = joints[.leftAnkle], let kn = joints[.leftKnee],
               let hp = joints[.leftHip], let sh = joints[.leftShoulder] {
                return (an, kn, hp, sh)
            }
            if let an = joints[.rightAnkle], let kn = joints[.rightKnee],
               let hp = joints[.rightHip], let sh = joints[.rightShoulder] {
                return (an, kn, hp, sh)
            }
            return nil
        }()

        guard let leftAnkle = joints[.leftAnkle],
              let rightAnkle = joints[.rightAnkle],
              let s = legAndTorso else {
            return (false, String(localized: "Step fully into the frame"))
        }

        let kneeAngle = s.hip.angle(to: s.knee, p3: s.ankle)
        if kneeAngle < 165 {
            return (false, String(localized: "Straighten your knees"))
        }

        let feetDistance = abs(leftAnkle.x - rightAnkle.x)
        if feetDistance > 0.2 {
            return (false, String(localized: "Bring your feet closer together"))
        }

        let spineAngle = s.knee.angle(to: s.hip, p3: s.shoulder)
        if spineAngle < 165 {
            return (false, String(localized: "Straighten your back and open your shoulders"))
        }

        return (true, String(localized: "Great, hold mountain pose!"))
    }
}

// MARK: - Utkatasana

struct UtkatasanaAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "utkatasana"

    init() {}

    func analyze(joints: [VNHumanBodyPoseObservation.JointName: CGPoint]) -> (isCorrect: Bool, feedback: String) {
        let resolved: (ankle: CGPoint, knee: CGPoint, hip: CGPoint, shoulder: CGPoint, wrist: CGPoint)? = {
            if let an = joints[.leftAnkle], let kn = joints[.leftKnee],
               let hp = joints[.leftHip], let sh = joints[.leftShoulder], let wr = joints[.leftWrist] {
                return (an, kn, hp, sh, wr)
            }
            if let an = joints[.rightAnkle], let kn = joints[.rightKnee],
               let hp = joints[.rightHip], let sh = joints[.rightShoulder], let wr = joints[.rightWrist] {
                return (an, kn, hp, sh, wr)
            }
            return nil
        }()

        guard let s = resolved else {
            return (false, String(localized: "Turn sideways to the camera"))
        }

        let kneeAngle = s.hip.angle(to: s.knee, p3: s.ankle)
        if kneeAngle > 140 {
            return (false, String(localized: "Sit lower, bend your knees"))
        }
        if kneeAngle < 70 {
            return (false, String(localized: "Don't squat so deep"))
        }

        let hipAngle = s.knee.angle(to: s.hip, p3: s.shoulder)
        if hipAngle < 90 {
            return (false, String(localized: "Lift your chest, don't lean too far forward"))
        }

        if s.wrist.y > s.shoulder.y {
            return (false, String(localized: "Raise your arms overhead"))
        }

        return (true, String(localized: "Powerful pose! Hold it!"))
    }
}
```
And for `BakasanaAlgorithm`:
```swift
struct BakasanaAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "bakasana"

    init() {}

    func analyze(joints: [VNHumanBodyPoseObservation.JointName: CGPoint]) -> (isCorrect: Bool, feedback: String) {
        let resolved: (wrist: CGPoint, elbow: CGPoint, knee: CGPoint, ankle: CGPoint)? = {
            if let wr = joints[.leftWrist], let el = joints[.leftElbow],
               let kn = joints[.leftKnee], let an = joints[.leftAnkle] {
                return (wr, el, kn, an)
            }
            if let wr = joints[.rightWrist], let el = joints[.rightElbow],
               let kn = joints[.rightKnee], let an = joints[.rightAnkle] {
                return (wr, el, kn, an)
            }
            return nil
        }()

        guard let s = resolved else {
            return (false, String(localized: "The camera must see your full body from the side"))
        }

        if s.ankle.y > s.wrist.y - 0.05 {
            return (false, String(localized: "Lift your feet off the floor"))
        }

        let kneeElbowDist = hypot(s.knee.x - s.elbow.x, s.knee.y - s.elbow.y)
        if kneeElbowDist > 0.2 {
            return (false, String(localized: "Draw your knees higher toward your armpits"))
        }

        return (true, String(localized: "Great balance! You're flying!"))
    }
}
```

- [ ] **Step 4: Run tests to verify they pass**

Run:
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project Yoga1.xcodeproj -scheme Yoga1 -destination 'platform=iOS Simulator,id=90F8DCDF-E501-4569-B3A5-943E31118175' -only-testing:Yoga1Tests/PoseAlgorithmTests
```
Expected: PASS (all 16 tests in `PoseAlgorithmTests`).

- [ ] **Step 5: Commit**

```bash
git add Yoga1/AI/YogaPoseAnalyzer.swift Yoga1Tests/PoseAlgorithmTests.swift
git commit -m "fix(ai): make DownwardDog, Tadasana, Utkatasana, and Bakasana bilateral"
```

---

### Task 5: Fix Auth Bootstrapping, Deletion Confirmation Flow, `TodayView` Double-Localization & SDK Warnings

**Files:**
- Create: `Yoga1/Core/YogaApp.swift`
- Delete: `Yoga1/Core/YogaEpicApp .swift`
- Modify: `Yoga1/Managers/AuthManager.swift:30-47`
- Modify: `Yoga1/Core/ContentView.swift:1-20`
- Modify: `Yoga1/Views/Tabs/MoreTabView.swift:541-580`
- Modify: `Yoga1/Views/Tabs/TodayView.swift:123, 183`
- Modify: `Yoga1/Managers/AnalyticsManager.swift:15-47`
- Modify: `Yoga1/Managers/RemoteConfigManager.swift:40-56`
- Modify: `Yoga1/AI/VoiceCoach.swift:1-42`
- Modify: `Yoga1/Managers/HealthKitManager.swift:108-135`
- Test: `Yoga1Tests/AdaptivePlanEngineTests.swift`

**Interfaces:**
- Consumes: `YogaModelContainer` (Task 2), `AppState.pendingDeletionResult` & `AppState.attachModelContext(_:)` (Tasks 1–2).
- Produces:
  - `YogaApp` (`@main` struct replacing `YogaEpicApp`, attaches `modelContext` and calls `authManager.ensureSignedInAnonymously()`).
  - `AuthManager.ensureSignedInAnonymously()`.
  - `nonisolated final class AnalyticsManager: @unchecked Sendable`.
  - Clean `HealthKitManager.saveYogaWorkout` using `HKWorkoutBuilder`.

- [ ] **Step 1: Write the failing test in `Yoga1Tests/AdaptivePlanEngineTests.swift`**

```swift
import XCTest
@testable import Yoga1

@MainActor
final class AdaptivePlanEngineTests: XCTestCase {

    private var suiteName: String!
    private var defaults: UserDefaults!
    private var tempDir: URL!
    private var avatarStorage: AvatarStorage!

    override func setUpWithError() throws {
        suiteName = "com.borisdev.Yoga.plan.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("YogaPlan-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        avatarStorage = AvatarStorage(directoryURL: tempDir)
    }

    override func tearDownWithError() throws {
        if let suiteName {
            UserDefaults.standard.removePersistentDomain(forName: suiteName)
        }
        if let tempDir {
            try? FileManager.default.removeItem(at: tempDir)
        }
    }

    func testRecommendedIntensityEasesBackAfterGap() {
        let app = AppState(defaults: defaults, avatarStorage: avatarStorage)
        app.sessions = [
            SessionRecord(
                date: Calendar.current.date(byAdding: .day, value: -3, to: Date()) ?? Date(),
                durationMinutes: 10
            )
        ]
        app.lastSessionDate = app.sessions.first?.date

        XCTAssertEqual(AdaptivePlanEngine.recommendedIntensity(for: app), .restore)
    }

    func testRecommendedIntensityEnergizesAfterHighAccuracy() {
        let app = AppState(defaults: defaults, avatarStorage: avatarStorage)
        app.completeSession(minutes: 10, poseKey: "tadasana", accuracy: 0.90)

        XCTAssertEqual(AdaptivePlanEngine.recommendedIntensity(for: app), .energize)
    }

    func testDailyPlanIsDeterministicWithinSameDayAndContainsPoses() {
        let app = AppState(defaults: defaults, avatarStorage: avatarStorage)
        let fixedDate = Date(timeIntervalSince1970: 1_760_000_000)

        let plan1 = AdaptivePlanEngine.plan(for: app, date: fixedDate)
        let plan2 = AdaptivePlanEngine.plan(for: app, date: fixedDate)

        XCTAssertEqual(plan1.poses.map(\.key), plan2.poses.map(\.key))
        XCTAssertGreaterThanOrEqual(plan1.poses.count, 3)
        XCTAssertFalse(plan1.title.isEmpty)
        XCTAssertFalse(plan1.rationaleChips.isEmpty)
    }
}
```

- [ ] **Step 2: Run the test to establish baseline**

Run:
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project Yoga1.xcodeproj -scheme Yoga1 -destination 'platform=iOS Simulator,id=90F8DCDF-E501-4569-B3A5-943E31118175' -only-testing:Yoga1Tests/AdaptivePlanEngineTests
```
Expected: PASS (verifies `AdaptivePlanEngine` behavior before updating `TodayView` and app lifecycle).

- [ ] **Step 3: Add `ensureSignedInAnonymously()` to `Yoga1/Managers/AuthManager.swift`**

After `signInAnonymously()` in `Yoga1/Managers/AuthManager.swift`, add:

```swift
    func ensureSignedInAnonymously() {
        #if canImport(FirebaseAuth)
        if Auth.auth().currentUser == nil {
            signInAnonymously()
        }
        #else
        if currentUserId == "Unknown" || currentUserId.isEmpty {
            currentUserId = "local_user"
        }
        #endif
    }
```

- [ ] **Step 4: Create `Yoga1/Core/YogaApp.swift` and remove `Yoga1/Core/YogaEpicApp .swift`**

```swift
internal import SwiftUI
import SwiftData

#if canImport(FirebaseCore)
import FirebaseCore
#endif

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        true
    }
}

@main
struct YogaApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate

    @State private var app: AppState
    @State private var authManager: AuthManager
    @State private var versionManager = VersionManager.shared
    @Environment(\.scenePhase) private var scenePhase

    private let modelContainer: ModelContainer

    init() {
        #if canImport(FirebaseCore)
        if FirebaseApp.app() == nil {
            FirebaseApp.configure()
        }
        CrashlyticsBootstrap.configure()
        #endif

        do {
            modelContainer = try YogaModelContainer.makeContainer()
        } catch {
            fatalError("Failed to initialize SwiftData ModelContainer: \(error.localizedDescription)")
        }

        _app = State(wrappedValue: AppState())
        _authManager = State(wrappedValue: AuthManager())
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if versionManager.updateRequirement == .hardUpdate {
                    ForceUpdateView()
                } else {
                    RootContainerView(
                        app: app,
                        authManager: authManager,
                        versionManager: versionManager,
                        scenePhase: scenePhase
                    )
                }
            }
            .task {
                await versionManager.checkForUpdates()
            }
        }
        .modelContainer(modelContainer)
    }
}

private struct RootContainerView: View {
    @Environment(\.modelContext) private var modelContext
    let app: AppState
    let authManager: AuthManager
    let versionManager: VersionManager
    let scenePhase: ScenePhase

    var body: some View {
        @Bindable var versionManager = versionManager
        ContentView()
            .environment(app)
            .environment(authManager)
            .preferredColorScheme(.dark)
            .alert(L("update.soft.title"), isPresented: Binding(
                get: {
                    versionManager.updateRequirement == .softUpdate
                        && !versionManager.hasDismissedSoftUpdate
                },
                set: { if !$0 { versionManager.hasDismissedSoftUpdate = true } }
            )) {
                Button("Update Now") { versionManager.openAppStore() }
                Button("Later", role: .cancel) {
                    versionManager.hasDismissedSoftUpdate = true
                }
            } message: {
                Text(L("update.soft.body"))
            }
            .onAppear {
                app.attachModelContext(modelContext)
                authManager.ensureSignedInAnonymously()
                app.refreshReminders()
            }
            .onChange(of: authManager.currentUserId) { _, newValue in
                app.currentUserId = newValue
                AnalyticsManager.shared.setUser(id: newValue)
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active {
                    authManager.ensureSignedInAnonymously()
                    app.refreshReminders()
                    Task { await versionManager.checkForUpdates() }
                }
            }
    }
}
```
Remove `Yoga1/Core/YogaEpicApp .swift` with `rm "Yoga1/Core/YogaEpicApp .swift"`.

- [ ] **Step 5: Update `Yoga1/Core/ContentView.swift` & `Yoga1/Views/Tabs/MoreTabView.swift` for deletion confirmation alert**

Replace `Yoga1/Core/ContentView.swift`:
```swift
internal import SwiftUI

struct ContentView: View {
    @Environment(AppState.self) private var app

    init() {}

    var body: some View {
        ZStack {
            if !app.hasCompletedOnboarding {
                OnboardingFlowView()
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else {
                MainTabView()
                    .transition(.opacity)
            }
        }
        .animation(.default, value: app.hasCompletedOnboarding)
        .alert(
            "Yoga data deletion",
            isPresented: Binding(
                get: { app.pendingDeletionResult != nil },
                set: { if !$0 { app.pendingDeletionResult = nil } }
            )
        ) {
            Button("OK", role: .cancel) {
                app.pendingDeletionResult = nil
            }
        } message: {
            Text(deletionMessage(for: app.pendingDeletionResult))
        }
    }

    private func deletionMessage(for outcome: YogaCloudDeletionResult?) -> String {
        switch outcome {
        case .deleted:
            return String(localized: "Your Yoga leaderboard entry and Yoga cloud statistics were deleted. Local data and reminders were cleared. Data from other apps was not affected.")
        case .failed(let message):
            return L("Data was not deleted: %@ Check your connection and try again.", message)
        case .unavailable, nil:
            return String(localized: "Local data and reminders were cleared, but Yoga cloud deletion is currently unavailable.")
        }
    }
}
```

In `Yoga1/Views/Tabs/MoreTabView.swift`, update `deleteYogaData()` (lines 552–565) so success routes through `app.pendingDeletionResult` while failure shows the local alert on `MoreTabView`:
```swift
    /// Deletes Yoga-only cloud documents before replacing this device's anonymous session.
    private func deleteYogaData() async {
        let outcome = await FirebaseManager.shared.deleteYogaCloudData()
        resetOutcome = outcome
        if case .failed = outcome {
            isResetting = false
            showResetSuccess = true
            return
        }
        resetCourseProgressLocally()
        NotificationManager.shared.clearYogaNotifications()
        await authManager.startFreshAnonymousSession()
        isResetting = false
        app.reset()
        app.pendingDeletionResult = outcome
    }
```

- [ ] **Step 6: Fix `TodayView.swift` double-localization, `AnalyticsManager`, `RemoteConfigManager`, `VoiceCoach`, and `HealthKitManager`**

1. In `Yoga1/Views/Tabs/TodayView.swift`:
   - Line 123: `Text(plan.title)` (instead of `Text(L(plan.title))`)
   - Line 183: `Text(chip)` (instead of `Text(L(chip))`)

2. In `Yoga1/Managers/AnalyticsManager.swift`: mark `nonisolated final class AnalyticsManager: @unchecked Sendable` so actor contexts can call `log`/`record`/`setUser` without `await` warnings:
```swift
nonisolated final class AnalyticsManager: @unchecked Sendable {
    static let shared = AnalyticsManager()
    private init() {}
```

3. In `Yoga1/Managers/RemoteConfigManager.swift`:
   - Line 45 stays `AnalyticsManager.shared.record(error: error)` (now warning-free because `AnalyticsManager` is `nonisolated`).
   - Line 52: change `return remoteConfig.configValue(forKey: key).stringValue ?? ""` to `return remoteConfig.configValue(forKey: key).stringValue`.

4. In `Yoga1/AI/VoiceCoach.swift`: mark `@MainActor final class VoiceCoach: NSObject, AVSpeechSynthesizerDelegate` (remove any implicit `Sendable` warning on `AVSpeechSynthesizer` and delegate methods stay `nonisolated` or `@MainActor`). Replace `VoiceCoach.swift`:
```swift
import Foundation
import AVFoundation

@MainActor
final class VoiceCoach: NSObject, AVSpeechSynthesizerDelegate {
    static let shared = VoiceCoach()
    private let synthesizer = AVSpeechSynthesizer()
    private var lastSpokenPhrase: String = ""
    private var lastSpokenTime: Date = .distantPast

    private override init() {
        super.init()
        synthesizer.delegate = self
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: [.mixWithOthers, .duckOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    func speak(_ text: String, force: Bool = false) {
        if !force && text == lastSpokenPhrase && Date().timeIntervalSince(lastSpokenTime) < 3.0 {
            return
        }

        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .word)
        }

        let utterance = AVSpeechUtterance(string: text)
        let preferred = Locale.preferredLanguages.first ?? "en-US"
        utterance.voice = AVSpeechSynthesisVoice(language: preferred)
            ?? AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = 0.5
        utterance.pitchMultiplier = 1.1

        synthesizer.speak(utterance)

        lastSpokenPhrase = text
        lastSpokenTime = Date()
    }
}
```

5. In `Yoga1/Managers/HealthKitManager.swift` lines 108–135: replace deprecated `HKWorkout.init` with `HKWorkoutBuilder`:
```swift
    func saveYogaWorkout(durationMinutes: Int, calories: Double, startDate: Date, endDate: Date) async {
        refreshAuthorizationStatus()
        guard isAuthorized else { return }
        guard healthStore.authorizationStatus(for: workoutType) == .sharingAuthorized else { return }

        let config = HKWorkoutConfiguration()
        config.activityType = .yoga
        config.locationType = .indoor

        let builder = HKWorkoutBuilder(healthStore: healthStore, configuration: config, device: .local())
        do {
            try await builder.beginCollection(at: startDate)
            if calories > 0 {
                let energy = HKQuantity(unit: .kilocalorie(), doubleValue: calories)
                let sample = HKCumulativeQuantitySample(
                    type: activeEnergyType,
                    quantity: energy,
                    start: startDate,
                    end: endDate
                )
                try await builder.addSamples([sample])
            }
            try await builder.endCollection(at: endDate)
            _ = try await builder.finishWorkout()
            #if DEBUG
            print("Successfully saved yoga workout (\(durationMinutes) min).")
            #endif
        } catch {
            #if DEBUG
            print("Error saving yoga workout: \(error.localizedDescription)")
            #endif
            refreshAuthorizationStatus()
        }
    }
```

- [ ] **Step 7: Build & run tests to verify pass and check compiler warnings**

Run:
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project Yoga1.xcodeproj -scheme Yoga1 -destination 'platform=iOS Simulator,id=90F8DCDF-E501-4569-B3A5-943E31118175' -only-testing:Yoga1Tests
```
Expected: PASS (all unit tests pass; 0 compiler warnings in `Yoga1/`).

- [ ] **Step 8: Commit**

```bash
git add -A
git commit -m "fix(core): fix auth bootstrap, deletion alert, TodayView l10n, and SDK warnings"
```

---

### Task 6: Unify Branding to `"Yoga Coach & relax"` & Live App Store URL

**Files:**
- Modify: `Yoga1/Managers/VersionManager.swift:25-32, 53`
- Modify: `Yoga1/Views/Components/AchievementShareCard.swift:87`
- Modify: `Yoga1/Views/Onboarding/OnboardingFlowView.swift:252`
- Modify: `Yoga1/InfoPlist.xcstrings:11, 17`
- Modify: `Yoga1/Localizable.xcstrings` (update `"Yoga Epic"` strings & add `"Welcome to Yoga Coach & relax"`)
- Modify: `Yoga1.xcodeproj/project.pbxproj:512, 554`
- Modify: `Yoga1UITests/YogaSmokeUITests.swift:17`
- Test: `Yoga1Tests/VersionManagerTests.swift`

**Interfaces:**
- Produces:
  - `VersionManager.fallbackAppStoreURLString = "https://apps.apple.com/app/yoga-coach-relax/id6795662863"`
  - `VersionManager.evaluate(current: String, minimum: String, recommended: String) -> UpdateRequirement` (internal for unit testing).

- [ ] **Step 1: Write the failing test in `Yoga1Tests/VersionManagerTests.swift`**

```swift
import XCTest
@testable import Yoga1

@MainActor
final class VersionManagerTests: XCTestCase {

    func testFallbackAppStoreURLPointsToLiveListing() {
        XCTAssertEqual(
            VersionManager.fallbackAppStoreURLString,
            "https://apps.apple.com/app/yoga-coach-relax/id6795662863"
        )
    }

    func testEvaluateReturnsHardSoftAndNoUpdate() {
        let vm = VersionManager.shared
        XCTAssertEqual(vm.evaluate(current: "1.0.0", minimum: "1.1.0", recommended: "1.2.0"), .hardUpdate)
        XCTAssertEqual(vm.evaluate(current: "1.1.0", minimum: "1.1.0", recommended: "1.2.0"), .softUpdate)
        XCTAssertEqual(vm.evaluate(current: "1.2.0", minimum: "1.1.0", recommended: "1.2.0"), .noUpdate)
        XCTAssertEqual(vm.evaluate(current: "2.0", minimum: "", recommended: ""), .noUpdate)
    }
}
```

- [ ] **Step 2: Run the test to verify it fails**

Run:
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project Yoga1.xcodeproj -scheme Yoga1 -destination 'platform=iOS Simulator,id=90F8DCDF-E501-4569-B3A5-943E31118175' -only-testing:Yoga1Tests/VersionManagerTests
```
Expected: FAIL with compile errors (`VersionManager` has no member `fallbackAppStoreURLString`, `evaluate` is inaccessible due to `private`).

- [ ] **Step 3: Update `Yoga1/Managers/VersionManager.swift`**

Add `static let fallbackAppStoreURLString = "https://apps.apple.com/app/yoga-coach-relax/id6795662863"`, use it on line 30 (`appStoreURL = URL(string: Self.fallbackAppStoreURLString)`), and change `private func evaluate(...)` on line 53 to `func evaluate(...)`.

- [ ] **Step 4: Replace remaining `"Yoga Epic"` occurrences**

1. `Yoga1/Views/Components/AchievementShareCard.swift:87`:
   `Text("Yoga Coach & relax")`
2. `Yoga1/Views/Onboarding/OnboardingFlowView.swift:252`:
   `Text("Welcome to Yoga Coach & relax")`
3. `Yoga1UITests/YogaSmokeUITests.swift:17`:
   `next.waitForExistence(timeout: 8) || app.staticTexts["Welcome to Yoga Coach & relax"].exists,`
4. `Yoga1/InfoPlist.xcstrings:11, 17`:
   Set `"CFBundleDisplayName"` `"en"` and `"ru"` values to `"Yoga Coach & relax"`.
5. `Yoga1.xcodeproj/project.pbxproj:512, 554`:
   Replace `INFOPLIST_KEY_CFBundleDisplayName = "Yoga & Relax ";` with `INFOPLIST_KEY_CFBundleDisplayName = "Yoga Coach & relax";`.
6. Update `Yoga1/Localizable.xcstrings` via Python script to replace `"Yoga Epic"` in update copy and add `"Welcome to Yoga Coach & relax"` (`en` + `ru`):
   ```bash
   python3 - <<'EOF'
   import json
   path = "Yoga1/Localizable.xcstrings"
   with open(path, "r", encoding="utf-8") as f:
       cat = json.load(f)
   s = cat["strings"]
   for k, v in s.items():
       for lang, unit in v.get("localizations", {}).items():
           val = unit.get("stringUnit", {}).get("value", "")
           if "Yoga Epic" in val:
               unit["stringUnit"]["value"] = val.replace("Yoga Epic", "Yoga Coach & relax")
   s["Welcome to Yoga Coach & relax"] = {
       "extractionState": "manual",
       "localizations": {
           "en": {"stringUnit": {"state": "translated", "value": "Welcome to Yoga Coach & relax"}},
           "ru": {"stringUnit": {"state": "translated", "value": "Добро пожаловать в Yoga Coach & relax"}}
       }
   }
   with open(path, "w", encoding="utf-8") as f:
       json.dump(cat, f, ensure_ascii=False, indent=2)
   EOF
   ```

- [ ] **Step 5: Run `VersionManagerTests` to verify it passes**

Run:
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project Yoga1.xcodeproj -scheme Yoga1 -destination 'platform=iOS Simulator,id=90F8DCDF-E501-4569-B3A5-943E31118175' -only-testing:Yoga1Tests/VersionManagerTests
```
Expected: PASS (2/2 tests in `VersionManagerTests`).

- [ ] **Step 6: Commit**

```bash
git add Yoga1/Managers/VersionManager.swift Yoga1/Views/Components/AchievementShareCard.swift Yoga1/Views/Onboarding/OnboardingFlowView.swift Yoga1/InfoPlist.xcstrings Yoga1/Localizable.xcstrings Yoga1.xcodeproj/project.pbxproj Yoga1UITests/YogaSmokeUITests.swift Yoga1Tests/VersionManagerTests.swift
git commit -m "chore(branding): unify app branding to Yoga Coach & relax and live App Store URL"
```

---

### Task 7: Remove Dead Code & Update `.agents/system-rules.md`

**Files:**
- Delete: `Yoga1/Views/Tabs/HomeDashboardView.swift`
- Delete: `Yoga1/Assets.xcassets/achievement_vip.imageset/`
- Modify: `Yoga1/Models/YogaLibrary.swift:27-31`
- Modify: `.agents/system-rules.md`

- [ ] **Step 1: Delete unused files and dead properties**

Run:
```bash
rm -f Yoga1/Views/Tabs/HomeDashboardView.swift
rm -rf Yoga1/Assets.xcassets/achievement_vip.imageset
```

In `Yoga1/Models/YogaLibrary.swift`, remove lines 27–30 (`starterFlow` and `visionIdeaKeys`), leaving `poses`, `breathPatterns`, `quests`, `poses(forLevel:)`, and `displayName(forKey:)`.

- [ ] **Step 2: Rewrite `.agents/system-rules.md` for Yoga1**

Replace `.agents/system-rules.md` with accurate Yoga1 rules:

```markdown
# Role & Context
You are an expert iOS developer specializing in modern Apple frameworks (iOS 18.6+, iOS 26+ Liquid Glass).
Key technologies: SwiftUI, Swift 6 (Strict Concurrency with `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`), `@Observable`, SwiftData, Vision, AVAudioEngine, HealthKit, WidgetKit, ActivityKit, and Firebase.

# Architecture & State Management
- Use `@Observable` (`AppState`, `ThemeManager`, `CameraManager`, `AuthManager`, `HealthKitManager`). Do NOT introduce `ObservableObject` or `@Published`.
- `AppState` coordinates app-wide state; heavy persistence uses SwiftData (`YogaModelContainer`, `YogaDataStore`, `LegacyStateMigrator`) and disk storage (`AvatarStorage`) for binary assets.
- `PBXFileSystemSynchronizedRootGroup` syncs Swift files under `Yoga1/`, `Yoga1Tests/`, and `Yoga1UITests/` automatically.

# Swift 6 Strict Concurrency
- All types default to `@MainActor`. Mark off-main-actor capture/audio/storage helpers explicitly `nonisolated`.
- Do not use legacy `DispatchQueue` for UI state updates; keep capture/Vision callbacks isolated and `Sendable`.

# UI/UX & Localization
- Brand name: **Yoga Coach & relax** (100% free, no paywall).
- Support Dual Sanctuary Theme (`ThemeManager`: Day + Night) and iOS 26+ `#available(iOS 26, *)` Liquid Glass with `.ultraThinMaterial` fallback.
- Localize all user-facing strings in `Yoga1/Localizable.xcstrings` (`en` and `ru`); use `L(_:_:)` for dynamic keys and formatted strings.

# Shared Firebase Guardrails (`serzhanovich-ecosystem-ce700`)
- Never touch collections or rules belonging to `WorkoutTracker`, `FoodTracker`, or `RPG Fitness`.
- Only use `yoga_*` Firestore collections (`yoga_users`, `yoga_leaderboard`) and `yoga_*` Remote Config keys (`yoga_minimum_ios_version`, `yoga_recommended_ios_version`, `yoga_app_store_url`, `yoga_ai_proxy_url`).
- User data deletion (`yogaDeleteUserData`) deletes Yoga data only and never deletes the shared Firebase Auth user.

# Verification Commands
- Always run Xcode/SwiftLint CLI commands with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.
- Unit tests: `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project Yoga1.xcodeproj -scheme Yoga1 -destination 'platform=iOS Simulator,id=90F8DCDF-E501-4569-B3A5-943E31118175' -only-testing:Yoga1Tests`
- Firebase functions tests: `cd firebase/functions && npm test`
```

- [ ] **Step 3: Verify tests still pass after dead-code removal**

Run:
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project Yoga1.xcodeproj -scheme Yoga1 -destination 'platform=iOS Simulator,id=90F8DCDF-E501-4569-B3A5-943E31118175' -only-testing:Yoga1Tests
```
Expected: PASS.

- [ ] **Step 4: Commit**

```bash
git add -A
git commit -m "chore(cleanup): remove dead views/assets and align system-rules.md with Yoga1"
```

---

### Task 8: Decompose Oversized Files & Eliminate All SwiftLint Errors

**Files:**
- Modify: `Yoga1/Models/YogaPoseAIContent.swift`
- Create: `Yoga1/Models/YogaPoseAIContent+EN.swift`, `Yoga1/Models/YogaPoseAIContent+RU.swift`
- Modify: `Yoga1/Views/Onboarding/OnboardingFlowView.swift`
- Create: `Yoga1/Views/Onboarding/OnboardingStepsView.swift`, `Yoga1/Views/Onboarding/OnboardingComponents.swift`
- Modify: `Yoga1/Views/Tabs/MoreTabView.swift`
- Create: `Yoga1/Views/Tabs/ProfileStatsGridView.swift`, `Yoga1/Views/Tabs/ProfileAchievementsCarouselView.swift`
- Modify: `Yoga1/Views/Yoga/AIPoseGuideView.swift`
- Create: `Yoga1/Views/Yoga/AIPoseAnalysisSections.swift`
- Modify: `Yoga1/Views/Yoga/GuidedSessionView.swift`
- Create: `Yoga1/Views/Yoga/GuidedSessionCompletionCard.swift`
- Modify: `Yoga1/Views/Features/LeaderboardView.swift:240-249`

- [ ] **Step 1: Verify current SwiftLint error list**

Run:
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --quiet 2>&1 | grep ": error:"
```
Expected: Shows errors only in `YogaPoseAIContent.swift`, `AIPoseGuideView.swift`, `MoreTabView.swift`, `GuidedSessionView.swift`, `LeaderboardView.swift:242`, `OnboardingFlowView.swift`.

- [ ] **Step 2: Split `YogaPoseAIContent.swift` into `YogaPoseAIContent.swift`, `+EN.swift`, `+RU.swift`**

1. Keep `AIPoseAnalysisData`, `AICategoryAnalysisData`, `enum YogaPoseAIContent` (`getAnalysis(for:)`, `getCategoryAnalysis(for:)`, `defaultEn(_:)`, `defaultRu(_:)`) in `Yoga1/Models/YogaPoseAIContent.swift` (<120 lines).
2. Move `enData` and `categoryEnData` into `extension YogaPoseAIContent` inside `Yoga1/Models/YogaPoseAIContent+EN.swift`, wrapping every string literal > 160 chars across multiple lines or concatenated literals so every line is ≤ 160 chars.
3. Move `ruData` and `categoryRuData` into `extension YogaPoseAIContent` inside `Yoga1/Models/YogaPoseAIContent+RU.swift`, wrapping every line ≤ 160 chars.

- [ ] **Step 3: Wrap line 242 in `Yoga1/Views/Features/LeaderboardView.swift`**

Replace lines 241–247 of `Yoga1/Views/Features/LeaderboardView.swift`:
```swift
                                Circle()
                                    .fill(
                                        isUnlocked
                                            ? LinearGradient(
                                                colors: def.gradient.map { $0.opacity(0.2) },
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                            : LinearGradient(
                                                colors: [Color.white.opacity(0.04)],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                    )
                                    .frame(width: 36, height: 36)
```

- [ ] **Step 4: Extract `GuidedSessionCompletionCard.swift` from `GuidedSessionView.swift`**

Move `completionCard` logic (lines 288–376) and `StatBox` (lines 449–482) into a focused view `struct GuidedSessionCompletionCard: View` in `Yoga1/Views/Yoga/GuidedSessionCompletionCard.swift`, and render `GuidedSessionCompletionCard(plan: plan, completedPoseCount: completedPoseCount, awardedMinutes: awardedMinutes, streakDays: app.streakDays, onDone: { dismiss() })` inside `GuidedSessionView`.

- [ ] **Step 5: Extract `AIPoseAnalysisSections.swift` from `AIPoseGuideView.swift`**

Move the 4 analysis carousel cards (Technique, Pro Tip, Benefits & Risks, Category Style, lines 290–433 of `AIPoseGuideView.swift`) into `struct AIPoseAnalysisCarousel: View` in `Yoga1/Views/Yoga/AIPoseAnalysisSections.swift`, reducing `AIPoseGuideView` body well below 250 lines.

- [ ] **Step 6: Extract `ProfileStatsGridView.swift` and `ProfileAchievementsCarouselView.swift` from `MoreTabView.swift`**

1. Move the 2×2 Stats Dashboard Grid (lines 201–356 of `MoreTabView.swift`) into `struct ProfileStatsGridView: View` in `Yoga1/Views/Tabs/ProfileStatsGridView.swift` receiving `app: AppState`, `onTapMinutes: () -> Void`, `onTapAI: () -> Void`, `onTapStreak: () -> Void`.
2. Move the Achievements Carousel + `AchievementCarouselCard` (lines 393–433 and 659–771 of `MoreTabView.swift`) into `struct ProfileAchievementsCarouselView: View` in `Yoga1/Views/Tabs/ProfileAchievementsCarouselView.swift` receiving `earnedAchievements: [String]`, `onShare: (String) -> Void`.

- [ ] **Step 7: Extract `OnboardingStepsView.swift` and `OnboardingComponents.swift` from `OnboardingFlowView.swift`**

1. Move `StepScaffold`, `SelectRow`, `SelectChip`, and the 8 indicator views (`LevelIndicatorView`…`GeneratingIndicatorView`, lines 591–1033) into `Yoga1/Views/Onboarding/OnboardingComponents.swift` (using `internal` access instead of `private`).
2. Move the individual step content views (`welcome`, `levelStep`…`summary`, lines 235–566) into `OnboardingStepViews` in `Yoga1/Views/Onboarding/OnboardingStepsView.swift`, keeping `OnboardingFlowView.swift` under 300 lines.

- [ ] **Step 8: Verify 0 SwiftLint errors and run tests**

Run:
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --quiet 2>&1 | grep ": error:" || echo "ZERO_SWIFTLINT_ERRORS"
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project Yoga1.xcodeproj -scheme Yoga1 -destination 'platform=iOS Simulator,id=90F8DCDF-E501-4569-B3A5-943E31118175' -only-testing:Yoga1Tests
```
Expected: `ZERO_SWIFTLINT_ERRORS` and `TEST SUCCEEDED`.

- [ ] **Step 9: Commit**

```bash
git add -A
git commit -m "refactor(ui,models): split oversized views/content and resolve all SwiftLint errors"
```

---

### Task 9: Enable Swift 6 Language Mode & Wave 1 Verification Gate

**Files:**
- Modify: `Yoga1.xcodeproj/project.pbxproj:332, 353, 375, 537, 578, 599` (`SWIFT_VERSION = 5.0;` -> `SWIFT_VERSION = 6.0;`)

- [ ] **Step 1: Upgrade `SWIFT_VERSION` to `6.0` across all configurations in `project.pbxproj`**

Run:
```bash
python3 - <<'EOF'
path = "Yoga1.xcodeproj/project.pbxproj"
with open(path, "r", encoding="utf-8") as f:
    text = f.read()
assert text.count("SWIFT_VERSION = 5.0;") == 6, f"Unexpected count: {text.count('SWIFT_VERSION = 5.0;')}"
text = text.replace("SWIFT_VERSION = 5.0;", "SWIFT_VERSION = 6.0;")
with open(path, "w", encoding="utf-8") as f:
    f.write(text)
EOF
grep -n "SWIFT_VERSION" Yoga1.xcodeproj/project.pbxproj
```
Expected: All 6 lines show `SWIFT_VERSION = 6.0;`.

- [ ] **Step 2: Run full Wave 1 verification gate (Build + Unit Tests + Warnings check + SwiftLint + Firebase tests)**

Run:
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test \
  -project Yoga1.xcodeproj \
  -scheme Yoga1 \
  -destination 'platform=iOS Simulator,id=90F8DCDF-E501-4569-B3A5-943E31118175' \
  -only-testing:Yoga1Tests 2>&1 | tee /tmp/yoga_wave1_test.log

grep -E "/Users/borisserzhanovich/projects/Yoga1/Yoga1/.*: warning:" /tmp/yoga_wave1_test.log || echo "ZERO_APP_WARNINGS"
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --quiet 2>&1 | grep ": error:" || echo "ZERO_SWIFTLINT_ERRORS"
(cd firebase/functions && npm test)
```
Expected:
- `** TEST SUCCEEDED **` with all unit tests passing (`GeometryTests` 3 + `PoseAlgorithmTests` 16 + `AppStatePersistenceTests` 4 + `LegacyStateMigrationTests` 2 + `CameraManagerTests` 2 + `AdaptivePlanEngineTests` 3 + `VersionManagerTests` 2 = 32 tests).
- `ZERO_APP_WARNINGS`
- `ZERO_SWIFTLINT_ERRORS`
- `firebase/functions` `npm test` 1/1 passed.

- [ ] **Step 3: Commit Swift 6 switch**

```bash
git add Yoga1.xcodeproj/project.pbxproj
git commit -m "chore(build): enable Swift 6.0 strict concurrency across all targets"
```
