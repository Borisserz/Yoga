import Foundation
import Security

nonisolated enum DeviceInstallIdentifier {
    private static let service = "com.borisdev.Yoga.deviceInstall"
    private static let account = "deviceInstallId"
    private static let lock = NSLock()
    nonisolated(unsafe) private static var cachedId: String?

    static var current: String {
        lock.withLock {
            if let cachedId {
                return cachedId
            }
            if let existing = readFromKeychain() {
                cachedId = existing
                return existing
            }
            let generated = UUID().uuidString
            cachedId = generated
            saveToKeychain(generated)
            return generated
        }
    }

    private static func readFromKeychain() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let id = String(data: data, encoding: .utf8),
              !id.isEmpty else {
            return nil
        }
        return id
    }

    private static func saveToKeychain(_ id: String) {
        guard let data = id.data(using: .utf8) else { return }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
            kSecValueData as String: data
        ]
        let status = SecItemAdd(query as CFDictionary, nil)
        if status == errSecDuplicateItem {
            let matchQuery: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: service,
                kSecAttrAccount as String: account
            ]
            SecItemUpdate(matchQuery as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        }
    }
}
