import Foundation
import Security

public enum KeychainServiceError: Error, Sendable, Equatable {
    case encodingFailed
    case unexpectedStatus(OSStatus)
}

/// Device-only Keychain storage via Security.framework (`kSecClassGenericPassword`,
/// `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`, zero iCloud sync).
/// Used exclusively for replaceable app secrets (BYOK Gemini key/model, folder bookmarks),
/// never as the sole recovery path for `.axisbackup` passphrases.
public actor KeychainService {
    public static let shared = KeychainService()

    public enum Account {
        public static let geminiAPIKey = "gemini_api_key"
        public static let geminiModelID = "gemini_model_id"
        public static let backupFolderBookmark = "backup_folder_bookmark"
    }

    private let serviceIdentifier: String

    public init(serviceIdentifier: String = "com.axisfi.axis") {
        self.serviceIdentifier = serviceIdentifier
    }

    public func save(string value: String, forAccount account: String) throws {
        guard let data = value.data(using: .utf8) else {
            throw KeychainServiceError.encodingFailed
        }
        try save(data: data, forAccount: account)
    }

    public func save(data: Data, forAccount account: String) throws {
        let baseQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceIdentifier,
            kSecAttrAccount as String: account,
        ]

        let attributesToUpdate: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]

        let updateStatus = SecItemUpdate(baseQuery as CFDictionary, attributesToUpdate as CFDictionary)
        if updateStatus == errSecSuccess {
            return
        }

        if updateStatus == errSecItemNotFound {
            var addQuery = baseQuery
            addQuery[kSecValueData as String] = data
            addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            addQuery[kSecAttrSynchronizable as String] = kCFBooleanFalse

            let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
            guard addStatus == errSecSuccess else {
                throw KeychainServiceError.unexpectedStatus(addStatus)
            }
            return
        }

        throw KeychainServiceError.unexpectedStatus(updateStatus)
    }

    public func loadData(account: String) throws -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceIdentifier,
            kSecAttrAccount as String: account,
            kSecReturnData as String: kCFBooleanTrue as Any,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound {
            return nil
        }
        guard status == errSecSuccess else {
            throw KeychainServiceError.unexpectedStatus(status)
        }
        return result as? Data
    }

    public func loadString(account: String) throws -> String? {
        guard let data = try loadData(account: account) else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    public func hasValue(account: String) -> Bool {
        (try? loadData(account: account)) != nil
    }

    public func delete(account: String) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceIdentifier,
            kSecAttrAccount as String: account,
        ]
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainServiceError.unexpectedStatus(status)
        }
    }
}
