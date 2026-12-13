import Foundation
import Security

public enum SecureStoreError: Error, LocalizedError {
    case keychainStatus(OSStatus)
    case missingItem

    public var errorDescription: String? {
        switch self {
        case .keychainStatus(let status): return "Keychain operation failed (\(status))."
        case .missingItem: return "The requested secret was not found in Keychain."
        }
    }
}

/// Stores private-key material or passwords in the device Keychain.
/// Secrets are device-only and never written to UserDefaults or app files.
public struct SSHKeychainStore: Sendable {
    private let service: String

    public init(service: String = "com.itermux.ssh") {
        self.service = service
    }

    public func save(secret: Data, for identifier: String) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: identifier
        ]
        let updates: [String: Any] = [
            kSecValueData as String: secret,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        let updateStatus = SecItemUpdate(query as CFDictionary, updates as CFDictionary)
        if updateStatus == errSecItemNotFound {
            var attributes = query
            updates.forEach { attributes[$0.key] = $0.value }
            let addStatus = SecItemAdd(attributes as CFDictionary, nil)
            guard addStatus == errSecSuccess else {
                throw SecureStoreError.keychainStatus(addStatus)
            }
        } else if updateStatus != errSecSuccess {
            throw SecureStoreError.keychainStatus(updateStatus)
        }
    }

    public func load(for identifier: String) throws -> Data {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: identifier,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status != errSecItemNotFound else { throw SecureStoreError.missingItem }
        guard status == errSecSuccess, let data = result as? Data else {
            throw SecureStoreError.keychainStatus(status)
        }
        return data
    }

    public func delete(for identifier: String) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: identifier
        ]
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw SecureStoreError.keychainStatus(status)
        }
    }
}

public enum SSHHostValidationError: Error, Equatable, Sendable {
    case emptyName
    case emptyHostname
    case invalidPort
    case emptyUsername
    case emptyCredentialIdentifier
}

public struct SSHHost: Codable, Sendable, Identifiable, Equatable {
    public var id: UUID
    public var name: String
    public var hostname: String
    public var port: Int
    public var username: String
    public var credentialIdentifier: String

    public init(
        id: UUID = UUID(),
        name: String,
        hostname: String,
        port: Int = 22,
        username: String,
        credentialIdentifier: String
    ) {
        self.id = id
        self.name = name
        self.hostname = hostname
        self.port = port
        self.username = username
        self.credentialIdentifier = credentialIdentifier
    }

    public func validate() throws {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw SSHHostValidationError.emptyName
        }
        guard !hostname.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw SSHHostValidationError.emptyHostname
        }
        guard (1...65_535).contains(port) else {
            throw SSHHostValidationError.invalidPort
        }
        guard !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw SSHHostValidationError.emptyUsername
        }
        guard !credentialIdentifier.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw SSHHostValidationError.emptyCredentialIdentifier
        }
    }
}

/// Transport boundary: implement with a maintained SSH stack (e.g. Citadel/SwiftNIO SSH).
/// PTY output is streamed as raw bytes so SwiftTerm can decode terminal control sequences.
public protocol SSHTransport: Sendable {
    func connect(to host: SSHHost, privateKey: Data?) async throws
    func openPTY(columns: Int, rows: Int) async throws -> any PTYSession
    func disconnect() async
}

public protocol PTYSession: Sendable {
    var output: AsyncThrowingStream<[UInt8], Error> { get }
    func send(_ bytes: [UInt8]) async throws
    func resize(columns: Int, rows: Int) async throws
    func close() async
}

public struct SFTPEntry: Sendable, Identifiable, Equatable {
    public var id: String { path }
    public let name: String
    public let path: String
    public let isDirectory: Bool
    public let size: Int64
}

public protocol SFTPClient: Sendable {
    func listDirectory(at path: String) async throws -> [SFTPEntry]
    func upload(localFile: URL, to remotePath: String) async throws
    func download(remotePath: String, to localFile: URL) async throws
    func rename(remotePath: String, to newRemotePath: String) async throws
    func remove(remotePath: String, isDirectory: Bool) async throws
}
