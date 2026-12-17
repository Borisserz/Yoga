import Foundation
import UIKit

/// Thread-safe registry for checking bundled asset existence once per asset key,
/// avoiding repeated `UIImage(named:)` lookups inside SwiftUI `body` evaluations.
nonisolated final class BundledAssetRegistry: @unchecked Sendable {
    static let shared = BundledAssetRegistry()

    private let lock = NSLock()
    private var existenceCache: [String: Bool] = [:]
    private let thumbnailCache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 48
        cache.totalCostLimit = 12 * 1024 * 1024
        return cache
    }()
    private var memoryWarningObserver: NSObjectProtocol?

    private init() {
        memoryWarningObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.thumbnailCache.removeAllObjects()
        }
    }

    deinit {
        if let memoryWarningObserver {
            NotificationCenter.default.removeObserver(memoryWarningObserver)
        }
    }

    static func hasImage(named name: String) -> Bool {
        shared.hasImageCached(named: name)
    }

    static func cachedThumbnail(forKey key: String) -> UIImage? {
        shared.thumbnailCache.object(forKey: key as NSString)
    }

    static func storeThumbnail(_ image: UIImage, forKey key: String, cost: Int) {
        shared.thumbnailCache.setObject(image, forKey: key as NSString, cost: cost)
    }

    func hasImageCached(named name: String) -> Bool {
        guard !name.isEmpty else { return false }
        if let cached = lock.withLock({ existenceCache[name] }) {
            return cached
        }
        let exists = UIImage(named: name, in: .main, compatibleWith: nil) != nil
        lock.withLock {
            existenceCache[name] = exists
        }
        return exists
    }
}
