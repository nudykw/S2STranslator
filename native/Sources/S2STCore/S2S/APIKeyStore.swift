import Foundation
import Security

/// Storage for the Gemini API key used by direct speech-to-speech
/// (P03_07 Stage 3). The key lives only in the Keychain — never in
/// `config.yaml`, logs or git. Abstracted behind a protocol so tests
/// can use an in-memory implementation.
public protocol APIKeyStore: AnyObject, Sendable {
    func key() -> String?
    func save(_ key: String) throws
    func delete() throws
    var hasKey: Bool { get }
}

/// Keychain-backed store (service `local.s2st.translator`,
/// account `gemini-api-key`).
public final class KeychainAPIKeyStore: APIKeyStore, @unchecked Sendable {
    public static let service = "local.s2st.translator"
    public static let account = "gemini-api-key"

    private let service: String
    private let account: String
    private let lock = NSLock()

    public init(service: String = KeychainAPIKeyStore.service,
                account: String = KeychainAPIKeyStore.account) {
        self.service = service
        self.account = account
    }

    private var query: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }

    public func key() -> String? {
        lock.lock()
        defer { lock.unlock() }
        var item: CFTypeRef?
        var query = self.query
        query[kSecReturnData as String] = true
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data,
              let value = String(data: data, encoding: .utf8),
              !value.isEmpty else { return nil }
        return value
    }

    public func save(_ key: String) throws {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw APIKeyStoreError.emptyKey
        }
        let data = Data(trimmed.utf8)
        lock.lock()
        defer { lock.unlock() }
        // Plain ACL (no kSecAttrAccessControl): that requires the
        // keychain-access-groups entitlement, unavailable to a
        // self-signed app. Access is instead shared by signing both
        // binaries with the same identity (see scripts/sign_cli.sh).
        var query = self.query
        query[kSecValueData as String] = data
        let status = SecItemAdd(query as CFDictionary, nil)
        if status == errSecDuplicateItem {
            var update = self.query
            update[kSecValueData as String] = data
            let updated = SecItemUpdate(update as CFDictionary, update as CFDictionary)
            guard updated == errSecSuccess else {
                throw APIKeyStoreError.keychain(OSStatus(updated))
            }
        } else if status != errSecSuccess {
            throw APIKeyStoreError.keychain(status)
        }
    }

    public func delete() throws {
        lock.lock()
        defer { lock.unlock() }
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw APIKeyStoreError.keychain(status)
        }
    }

    public var hasKey: Bool { key() != nil }
}

public enum APIKeyStoreError: Error, LocalizedError, Sendable {
    case emptyKey
    case keychain(OSStatus)

    public var errorDescription: String? {
        switch self {
        case .emptyKey:
            return "The API key is empty."
        case .keychain(let status):
            return "Keychain error (\(status))."
        }
    }
}

/// In-memory store for tests.
public final class InMemoryAPIKeyStore: APIKeyStore, @unchecked Sendable {
    private let lock = NSLock()
    private var stored: String?

    public init() {}

    public func key() -> String? {
        lock.lock()
        defer { lock.unlock() }
        return stored
    }

    public func save(_ key: String) throws {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw APIKeyStoreError.emptyKey }
        lock.lock()
        defer { lock.unlock() }
        stored = trimmed
    }

    public func delete() throws {
        lock.lock()
        defer { lock.unlock() }
        stored = nil
    }

    public var hasKey: Bool { key() != nil }
}
