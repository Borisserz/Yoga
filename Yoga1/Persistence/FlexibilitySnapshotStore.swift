import Foundation
import Observation
import UIKit

nonisolated enum FlexibilityTimeframe: String, CaseIterable, Identifiable, Sendable {
    case sevenDays
    case month
    case year

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sevenDays: return "7 Days"
        case .month: return "Month"
        case .year: return "Year"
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
    let imageFilename: String?

    init(
        id: UUID = UUID(),
        poseKey: String,
        date: Date = Date(),
        accuracy: Int,
        primaryAngleDegrees: Int? = nil,
        imageFilename: String? = nil
    ) {
        self.id = id
        self.poseKey = poseKey
        self.date = date
        self.accuracy = min(100, max(0, accuracy))
        self.primaryAngleDegrees = primaryAngleDegrees
        self.imageFilename = imageFilename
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

/// 100% private on-device store for Flexibility Stretch Snapshots (local JPEG photos + angles + AI scores).
/// Zero cloud upload; wiped completely when the user deletes their Yoga data.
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
        load()
    }

    nonisolated deinit {}

    @discardableResult
    func saveSnapshot(
        poseKey: String,
        accuracy: Int,
        primaryAngleDegrees: Int? = nil,
        image: UIImage? = nil,
        date: Date = Date()
    ) -> FlexibilitySnapshot {
        ensureDirectory()
        let id = UUID()
        var savedFilename: String?

        if let image, let jpeg = Self.compressedJPEG(from: image) {
            let filename = "stretch_\(id.uuidString).jpg"
            let fileURL = baseDirectory.appendingPathComponent(filename)
            do {
                try jpeg.write(to: fileURL, options: [.atomic, .completeFileProtection])
                savedFilename = filename
            } catch {
                savedFilename = nil
            }
        }

        let record = FlexibilitySnapshot(
            id: id,
            poseKey: poseKey,
            date: date,
            accuracy: accuracy,
            primaryAngleDegrees: primaryAngleDegrees,
            imageFilename: savedFilename
        )

        snapshots.append(record)
        snapshots.sort { $0.date < $1.date }
        trimOverflowIfNeeded()
        persistMetadata()
        return record
    }

    func image(for snapshot: FlexibilitySnapshot) -> UIImage? {
        guard let filename = snapshot.imageFilename else { return nil }
        let fileURL = baseDirectory.appendingPathComponent(filename)
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return UIImage(data: data)
    }

    func deleteSnapshot(_ snapshot: FlexibilitySnapshot) {
        if let filename = snapshot.imageFilename {
            try? FileManager.default.removeItem(at: baseDirectory.appendingPathComponent(filename))
        }
        snapshots.removeAll { $0.id == snapshot.id }
        persistMetadata()
    }

    func deleteAll() {
        snapshots = []
        try? FileManager.default.removeItem(at: baseDirectory)
        ensureDirectory()
    }

    /// Returns chronological flexibility samples (merging local camera snapshots + SessionRecord AI accuracy)
    /// and resolves the best Earlier vs Recent comparison inside the chosen `7 Days / Month / Year` window.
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
                // Skip duplicating a session if a camera snapshot was saved within 90s of it.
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

        // Prefer comparing photo-backed snapshots if at least two exist in this window.
        let photoSamples = snapshotSamples.filter { $0.snapshot?.imageFilename != nil }
        if photoSamples.count >= 2, let firstPhoto = photoSamples.first, let lastPhoto = photoSamples.last {
            return FlexibilityComparison(
                poseKey: poseKey,
                timeframe: timeframe,
                earlier: firstPhoto,
                recent: lastPhoto,
                allSamples: combined
            )
        }

        let earliest = combined.first ?? latest
        return FlexibilityComparison(
            poseKey: poseKey,
            timeframe: timeframe,
            earlier: earliest,
            recent: latest,
            allSamples: combined
        )
    }

    /// Returns ordered pose keys prioritizing poses with real snapshots/AI history, followed by core benchmarks.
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
        let removed = snapshots.prefix(overflow)
        for snap in removed {
            if let filename = snap.imageFilename {
                try? FileManager.default.removeItem(at: baseDirectory.appendingPathComponent(filename))
            }
        }
        snapshots.removeFirst(overflow)
    }

    private static func compressedJPEG(from image: UIImage) -> Data? {
        let maxDimension: CGFloat = 720
        let size = image.size
        let scale = min(1.0, maxDimension / max(1, max(size.width, size.height)))
        let targetSize = CGSize(width: max(1, size.width * scale), height: max(1, size.height * scale))
        let renderer = UIGraphicsImageRenderer(size: targetSize)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
        return resized.jpegData(compressionQuality: 0.78)
    }
}
