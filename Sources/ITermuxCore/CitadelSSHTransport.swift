@preconcurrency import Citadel
import Foundation

public enum CitadelSSHTransportError: Error, LocalizedError, Sendable {
    case alreadyConnected
    case notConnected
    case invalidPasswordEncoding
    case unsupportedPrivateKeyAuthentication
    case ptyUnavailableInPinnedCitadelRelease

    public var errorDescription: String? {
        switch self {
        case .alreadyConnected:
            return "An SSH session is already connected."
        case .notConnected:
            return "No SSH session is connected."
        case .invalidPasswordEncoding:
            return "The saved password is not valid UTF-8."
        case .unsupportedPrivateKeyAuthentication:
            return "Private-key authentication is not implemented in this build."
        case .ptyUnavailableInPinnedCitadelRelease:
            return "Citadel 0.12.1 marks its interactive PTY API as macOS-only. ITermux will not silently downgrade to a non-interactive shell."
        }
    }
}

/// Concrete authenticated Citadel connection. Host keys are always checked by
/// ITermuxHostKeyValidator; unknown and changed keys fail closed and create a
/// challenge for the UI. This adapter intentionally does not accept host keys
/// automatically.
public actor CitadelSSHTransport: SSHTransport {
    private let keychain: SSHKeychainStore
    private let trustStore: SSHHostKeyTrustStore
    private let challengeState: SSHHostKeyChallengeState
    private var client: SSHClient?

    public init(
        keychain: SSHKeychainStore = SSHKeychainStore(),
        trustStore: SSHHostKeyTrustStore = SSHHostKeyTrustStore(),
        challengeState: SSHHostKeyChallengeState = SSHHostKeyChallengeState()
    ) {
        self.keychain = keychain
        self.trustStore = trustStore
        self.challengeState = challengeState
    }

    public func connect(to host: SSHHost, privateKey: Data?) async throws {
        guard client == nil else { throw CitadelSSHTransportError.alreadyConnected }
        try host.validate()

        // v0.2 currently provisions password credentials in Keychain. Private
        // key authentication remains unavailable until its key format and
        // signing flow are implemented explicitly.
        guard privateKey == nil else {
            throw CitadelSSHTransportError.unsupportedPrivateKeyAuthentication
        }
        let secret = try keychain.load(for: host.credentialIdentifier)
        guard let password = String(data: secret, encoding: .utf8), !password.isEmpty else {
            throw CitadelSSHTransportError.invalidPasswordEncoding
        }

        let validator = ITermuxSSHHostKeyValidator.make(
            for: host,
            trustStore: trustStore,
            challengeState: challengeState
        )
        let connected = try await SSHClient.connect(
            host: host.hostname,
            port: host.port,
            authenticationMethod: .passwordBased(username: host.username, password: password),
            hostKeyValidator: validator,
            reconnect: .never
        )
        client = connected
    }

    public func openPTY(columns: Int, rows: Int) async throws -> any PTYSession {
        guard client != nil else { throw CitadelSSHTransportError.notConnected }
        // Citadel 0.12.1 exposes withPTY only under macOS 15 availability.
        // Do not fake an interactive session on iOS; PTY is gated until the
        // dependency exposes a supported iOS API or a NIOSSH channel adapter
        // is implemented and device-tested.
        throw CitadelSSHTransportError.ptyUnavailableInPinnedCitadelRelease
    }

    public func disconnect() async {
        guard let active = client else { return }
        client = nil
        try? await active.close()
    }

    public func pendingHostKeyChallenge() -> SSHHostKeyChallengeState.Challenge? {
        challengeState.pendingChallenge()
    }

    /// Call only after the UI has shown the fingerprint and the user confirms.
    public func trustPendingHostKey(for host: SSHHost) throws {
        guard let challenge = challengeState.pendingChallenge() else { return }
        try trustStore.trust(challenge.publicKeyData, for: host)
        challengeState.clear()
    }
}
