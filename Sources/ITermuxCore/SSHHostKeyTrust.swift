import CryptoKit
import Foundation

/// OpenSSH-style SHA-256 fingerprint for a server's raw public host-key bytes.
public enum SSHHostKeyFingerprint {
    public static func make(from publicKey: Data) -> String {
        let digest = SHA256.hash(data: publicKey)
        let encoded = Data(digest).base64EncodedString().replacingOccurrences(of: "=", with: "")
        return "SHA256:\(encoded)"
    }
}

/// A mismatch is deliberately distinct from an unknown key. Callers must not
/// silently replace a changed key; the user must explicitly confirm a new trust.
public enum SSHHostKeyTrustDecision: Equatable, Sendable {
    case trusted(fingerprint: String)
    case unknown(fingerprint: String)
    case changed(previous: String, presented: String)
}

public enum SSHHostKeyTrustEvaluator {
    public static func evaluate(
        presented: String,
        previouslyTrusted: String?
    ) -> SSHHostKeyTrustDecision {
        guard let previouslyTrusted else { return .unknown(fingerprint: presented) }
        guard previouslyTrusted == presented else {
            return .changed(previous: previouslyTrusted, presented: presented)
        }
        return .trusted(fingerprint: presented)
    }
}

/// Persists accepted host-key fingerprints in a dedicated device-only Keychain
/// service. The caller must obtain explicit user confirmation before calling trust().
public struct SSHHostKeyTrustStore: Sendable {
    private let keychain: SSHKeychainStore

    public init() {
        keychain = SSHKeychainStore(service: "com.itermux.ssh.hostkeys")
    }

    public func decision(for host: SSHHost, presentedPublicKey: Data) throws -> SSHHostKeyTrustDecision {
        let fingerprint = SSHHostKeyFingerprint.make(from: presentedPublicKey)
        let previous: String?
        do {
            let data = try keychain.load(for: Self.identifier(for: host))
            previous = String(data: data, encoding: .utf8)
        } catch SecureStoreError.missingItem {
            previous = nil
        }
        return SSHHostKeyTrustEvaluator.evaluate(presented: fingerprint, previouslyTrusted: previous)
    }

    /// Persist only after the UI has clearly shown the fingerprint and the user
    /// has confirmed trusting this host (or explicitly replacing a changed key).
    public func trust(_ presentedPublicKey: Data, for host: SSHHost) throws {
        let fingerprint = SSHHostKeyFingerprint.make(from: presentedPublicKey)
        try keychain.save(secret: Data(fingerprint.utf8), for: Self.identifier(for: host))
    }

    public func removeTrust(for host: SSHHost) throws {
        try keychain.delete(for: Self.identifier(for: host))
    }

    private static func identifier(for host: SSHHost) -> String {
        "\(host.hostname.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()):\(host.port)"
    }
}
