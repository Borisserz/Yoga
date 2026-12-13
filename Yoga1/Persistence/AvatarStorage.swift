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

    @discardableResult
    func save(_ data: Data?) -> Bool {
        guard let dir = resolvedDirectoryURL(), let url = fileURL() else { return false }
        guard let data else {
            return delete()
        }
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try data.write(to: url, options: [.atomic])
            return true
        } catch {
            #if DEBUG
            print("AvatarStorage save failed: \(error.localizedDescription)")
            #endif
            return false
        }
    }

    func load() -> Data? {
        guard let url = fileURL() else { return nil }
        return try? Data(contentsOf: url)
    }

    @discardableResult
    func delete() -> Bool {
        guard let url = fileURL() else { return false }
        guard FileManager.default.fileExists(atPath: url.path) else { return true }
        do {
            try FileManager.default.removeItem(at: url)
            return true
        } catch {
            let nsError = error as NSError
            if nsError.domain == NSCocoaErrorDomain && nsError.code == NSFileNoSuchFileError {
                return true
            }
            #if DEBUG
            print("AvatarStorage delete failed: \(error.localizedDescription)")
            #endif
            return false
        }
    }
}
