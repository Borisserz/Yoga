import Foundation
import Observation

nonisolated enum FlexibilityTimeframe: String, CaseIterable, Identifiable, Sendable {
    case sevenDays
    case month
    case year

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sevenDays: return L("7 Days")
        case .month: return L("Month")
        case .year: return L("Year")
        }
    }

    var lookbackDays: Int {
        switch self {
        case .sevenDays: return 7
        case .month: return 30
        case .year: return 365
        }
    }

    func startDate(relativeTo now: Date = Date(), calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: -lookbackDays, to: now) ?? now.addingTimeInterval(TimeInterval(-lookbackDays * 86_400))
    }
}

nonisolated struct FlexibilitySnapshot: Codable, Identifiable, Equatable, Sendable {
    let id: UUID
    let poseKey: String
    let date: Date
    let accuracy: Int
    let primaryAngleDegrees: Int?

    init(
        id: UUID = UUID(),
        poseKey: String,
        date: Date = Date(),
        accuracy: Int,
        primaryAngleDegrees: Int? = nil
    ) {
        self.id = id
        self.poseKey = poseKey
        self.date = date
        self.accuracy = min(100, max(0, accuracy))
        self.primaryAngleDegrees = primaryAngleDegrees
    }
}

nonisolated struct FlexibilityTrendSample: Identifiable, Equatable, Sendable {
    let id: UUID
    let date: Date
    let accuracy: Int
    let angleDegrees: Int?
    let snapshot: FlexibilitySnapshot?
}

nonisolated struct FlexibilityComparison: Equatable, Sendable {
    let poseKey: String
    let timeframe: FlexibilityTimeframe
    let earlier: FlexibilityTrendSample
    let recent: FlexibilityTrendSample
    let allSamples: [FlexibilityTrendSample]

    var accuracyDelta: Int { recent.accuracy - earlier.accuracy }

    var angleDelta: Int? {
        guard let oldAngle = earlier.angleDegrees, let newAngle = recent.angleDegrees else { return nil }
        return newAngle - oldAngle
    }

    var hasDistinctPair: Bool {
        earlier.id != recent.id
    }
}

/// On-device numeric store for Flexibility Progress metrics (AI accuracy % and joint angle °).
/// Never stores camera video or photos; wiped completely when the user deletes their Yoga data.
@MainActor
@Observable
final class FlexibilitySnapshotStore {
    static let shared = FlexibilitySnapshotStore()

    static let benchmarkPoseKeys: [String] = [
        "downward_dog",
        "standing_forward_fold",
        "warrior_ii",
        "pigeon",
        "cobra",
        "seated_forward_bend"
    ]

    private(set) var snapshots: [FlexibilitySnapshot] = []

    private let baseDirectory: URL
    private let metadataURL: URL
    private let maxStoredSnapshots = 120

    init(directory: URL? = nil) {
        let root: URL
        if let directory {
            root = directory
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            root = appSupport.appendingPathComponent("FlexibilitySnapshots", isDirectory: true)
        }
        self.baseDirectory = root
        self.metadataURL = root.appendingPathComponent("snapshots_v1.json")
        ensureDirectory()
        purgeLegacyImageFiles()
        load()
    }

    nonisolated deinit {}

    @discardableResult
    func saveSnapshot(
        poseKey: String,
        accuracy: Int,
        primaryAngleDegrees: Int? = nil,
        date: Date = Date()
    ) -> FlexibilitySnapshot {
        ensureDirectory()
        let record = FlexibilitySnapshot(
            id: UUID(),
            poseKey: poseKey,
            date: date,
            accuracy: accuracy,
            primaryAngleDegrees: primaryAngleDegrees
        )

        snapshots.append(record)
        snapshots.sort { $0.date < $1.date }
        trimOverflowIfNeeded()
        persistMetadata()
        return record
    }

    func deleteSnapshot(_ snapshot: FlexibilitySnapshot) {
        snapshots.removeAll { $0.id == snapshot.id }
        persistMetadata()
    }

    func deleteAll() {
        snapshots = []
        try? FileManager.default.removeItem(at: baseDirectory)
        ensureDirectory()
    }

    /// Returns chronological flexibility samples (merging local numeric check-ins + SessionRecord AI accuracy)
    /// and resolves the Earlier vs Recent comparison inside the chosen `7 Days / Month / Year` window.
    func comparison(
        for poseKey: String,
        timeframe: FlexibilityTimeframe,
        sessions: [SessionRecord],
        now: Date = Date()
    ) -> FlexibilityComparison? {
        let cutoff = timeframe.startDate(relativeTo: now)

        let windowSnapshots = snapshots
            .filter { $0.poseKey == poseKey && $0.date >= cutoff }
            .sorted { $0.date < $1.date }

        let sessionSamples: [FlexibilityTrendSample] = sessions
            .filter { $0.poseKey == poseKey && $0.date >= cutoff && $0.accuracy != nil }
            .compactMap { session in
                guard let acc = session.accuracy else { return nil }
                let pct = min(100, max(0, Int((acc * 100).rounded())))
                let hasNearbySnapshot = windowSnapshots.contains { abs($0.date.timeIntervalSince(session.date)) < 90 }
                guard !hasNearbySnapshot else { return nil }
                return FlexibilityTrendSample(
                    id: session.id,
                    date: session.date,
                    accuracy: pct,
                    angleDegrees: nil,
                    snapshot: nil
                )
            }

        let snapshotSamples = windowSnapshots.map { snap in
            FlexibilityTrendSample(
                id: snap.id,
                date: snap.date,
                accuracy: snap.accuracy,
                angleDegrees: snap.primaryAngleDegrees,
                snapshot: snap
            )
        }

        let combined = (snapshotSamples + sessionSamples).sorted { $0.date < $1.date }
        guard let latest = combined.last else { return nil }

        let earliest = combined.first ?? latest
        return FlexibilityComparison(
            poseKey: poseKey,
            timeframe: timeframe,
            earlier: earliest,
            recent: latest,
            allSamples: combined
        )
    }

    /// Returns ordered pose keys prioritizing poses with recorded AI history, followed by core benchmarks.
    func availablePoseKeys(sessions: [SessionRecord]) -> [String] {
        var ordered: [String] = []
        var seen: Set<String> = []

        for snap in snapshots.reversed() where !seen.contains(snap.poseKey) {
            if YogaLibrary.poses.contains(where: { $0.key == snap.poseKey }) {
                ordered.append(snap.poseKey)
                seen.insert(snap.poseKey)
            }
        }
        for session in sessions.sorted(by: { $0.date > $1.date }) {
            guard let key = session.poseKey, session.accuracy != nil, !seen.contains(key) else { continue }
            if YogaLibrary.poses.contains(where: { $0.key == key }) {
                ordered.append(key)
                seen.insert(key)
            }
        }
        for key in Self.benchmarkPoseKeys where !seen.contains(key) {
            if YogaLibrary.poses.contains(where: { $0.key == key }) {
                ordered.append(key)
                seen.insert(key)
            }
        }
        return ordered
    }

    // MARK: - Persistence

    private func ensureDirectory() {
        try? FileManager.default.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
    }

    private func purgeLegacyImageFiles() {
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(at: baseDirectory, includingPropertiesForKeys: nil) else { return }
        for url in items where url.pathExtension.lowercased() == "jpg" || url.pathExtension.lowercased() == "jpeg" {
            try? fm.removeItem(at: url)
        }
    }

    private func load() {
        guard let data = try? Data(contentsOf: metadataURL),
              let decoded = try? JSONDecoder().decode([FlexibilitySnapshot].self, from: data) else {
            snapshots = []
            return
        }
        snapshots = decoded.sorted { $0.date < $1.date }
    }

    private func persistMetadata() {
        ensureDirectory()
        guard let data = try? JSONEncoder().encode(snapshots) else { return }
        try? data.write(to: metadataURL, options: [.atomic, .completeFileProtection])
    }

    private func trimOverflowIfNeeded() {
        guard snapshots.count > maxStoredSnapshots else { return }
        let overflow = snapshots.count - maxStoredSnapshots
        snapshots.removeFirst(overflow)
    }
}
