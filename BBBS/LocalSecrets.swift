import Foundation
import Security

/// Small values that stay on this device only (Keychain, never synced or backed up):
/// the Worker address, the app password for the Worker, and the child's name.
enum LocalSecrets {
    enum Key: String {
        case workerURL, appToken, childName
    }

    static func get(_ key: Key) -> String {
        let saved = read(key)
        return saved.isEmpty && key == .workerURL ? AppConfig.defaultWorkerURL : saved
    }

    private static func read(_ key: Key) -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key.rawValue,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    static func set(_ value: String, for key: Key) {
        let base: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key.rawValue,
        ]
        SecItemDelete(base as CFDictionary)
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var add = base
        add[kSecValueData as String] = Data(trimmed.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(add as CFDictionary, nil)
    }

    static var isWorkerConfigured: Bool {
        !get(.workerURL).isEmpty && !get(.appToken).isEmpty
    }
}
