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
