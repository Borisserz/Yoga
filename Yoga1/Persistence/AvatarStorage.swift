import Foundation
import ImageIO
import UIKit

/// Persists the user's custom avatar photo on disk under Application Support
/// instead of embedding raw image bytes in `UserDefaults`.
nonisolated struct AvatarStorage: Sendable {
    static let shared = AvatarStorage()

    private let directoryURL: URL?
    private let fileName = "avatar.jpg"

    init(directoryURL: URL? = nil) {
        self.directoryURL = directoryURL
    }

    /// Downsamples arbitrary image bytes (HEIC/PNG/JPEG) off-main-thread to a bounded JPEG without EXIF metadata.
    static func downsampleToJPEG(
        _ rawData: Data,
        maxPixelSize: CGFloat = 512,
        quality: CGFloat = 0.82
    ) -> Data? {
        let sourceOptions: [CFString: Any] = [kCGImageSourceShouldCache: false]
        guard let source = CGImageSourceCreateWithData(rawData as CFData, sourceOptions as CFDictionary) else {
            return nil
        }
        let thumbOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbOptions as CFDictionary) else {
            return nil
        }
        return UIImage(cgImage: cgImage).jpegData(compressionQuality: quality)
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
        guard let dir = resolvedDirectoryURL(), var url = fileURL() else { return false }
        guard let data else {
            return delete()
        }
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            var resourceValues = URLResourceValues()
            resourceValues.isExcludedFromBackup = true
            try? url.setResourceValues(resourceValues)
            return true
        } catch {
            #if DEBUG
            print("AvatarStorage save failed: \(error.localizedDescription)")
            #endif
            return false
        }
    }

    func saveAsync(_ data: Data?) async -> Bool {
        await Task.detached(priority: .utility) {
            save(data)
        }.value
    }

    func load() -> Data? {
        guard let url = fileURL() else { return nil }
        return try? Data(contentsOf: url)
    }

    func loadAsync() async -> (data: Data, image: UIImage?)? {
        await Task.detached(priority: .userInitiated) {
            guard let data = load() else { return nil }
            return (data, UIImage(data: data))
        }.value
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
