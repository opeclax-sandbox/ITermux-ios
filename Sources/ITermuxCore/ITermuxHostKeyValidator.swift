import Citadel
import Foundation
import NIO
import NIOSSH

public enum SSHHostKeyRejection: Error, Equatable, Sendable {
    case unknown(fingerprint: String)
    case changed(previous: String, presented: String)
}

/// Holds the first-use or changed-key challenge so the UI can show the exact
/// SHA-256 fingerprint. It does not trust or persist a key on its own.
public final class SSHHostKeyChallengeState: @unchecked Sendable {
    public struct Challenge: Sendable, Equatable {
        public let publicKeyData: Data
        public let decision: SSHHostKeyTrustDecision
    }

    private let lock = NSLock()
    private var storedChallenge: Challenge?

    public init() {}

    public func pendingChallenge() -> Challenge? {
        lock.lock()
        defer { lock.unlock() }
        return storedChallenge
    }

    public func clear() {
        lock.lock()
        defer { lock.unlock() }
        storedChallenge = nil
    }

    fileprivate func record(publicKeyData: Data, decision: SSHHostKeyTrustDecision) {
        lock.lock()
        defer { lock.unlock() }
        storedChallenge = Challenge(publicKeyData: publicKeyData, decision: decision)
    }
}

/// Bridges Citadel/NIOSSH host-key callbacks to ITermux's Keychain pin store.
/// Unknown or changed keys always fail the handshake; the UI must obtain
/// explicit confirmation, persist the challenge, and retry the connection.
public final class ITermuxHostKeyValidator: NIOSSHClientServerAuthenticationDelegate, @unchecked Sendable {
    private let host: SSHHost
    private let trustStore: SSHHostKeyTrustStore
    private let challengeState: SSHHostKeyChallengeState

    public init(
        host: SSHHost,
        trustStore: SSHHostKeyTrustStore = SSHHostKeyTrustStore(),
        challengeState: SSHHostKeyChallengeState
    ) {
        self.host = host
        self.trustStore = trustStore
        self.challengeState = challengeState
    }

    public func validateHostKey(
        hostKey: NIOSSHPublicKey,
        validationCompletePromise: EventLoopPromise<Void>
    ) {
        var buffer = ByteBufferAllocator().buffer(capacity: 256)
        hostKey.write(to: &buffer)
        let keyData = Data(buffer.readableBytesView)

        do {
            switch try trustStore.decision(for: host, presentedPublicKey: keyData) {
            case .trusted:
                challengeState.clear()
                validationCompletePromise.succeed(())
            case .unknown(let fingerprint):
                challengeState.record(
                    publicKeyData: keyData,
                    decision: .unknown(fingerprint: fingerprint)
                )
                validationCompletePromise.fail(SSHHostKeyRejection.unknown(fingerprint: fingerprint))
            case .changed(let previous, let presented):
                challengeState.record(
                    publicKeyData: keyData,
                    decision: .changed(previous: previous, presented: presented)
                )
                validationCompletePromise.fail(
                    SSHHostKeyRejection.changed(previous: previous, presented: presented)
                )
            }
        } catch {
            validationCompletePromise.fail(error)
        }
    }
}

public enum ITermuxSSHHostKeyValidator {
    public static func make(
        for host: SSHHost,
        trustStore: SSHHostKeyTrustStore = SSHHostKeyTrustStore(),
        challengeState: SSHHostKeyChallengeState
    ) -> Citadel.SSHHostKeyValidator {
        .custom(
            ITermuxHostKeyValidator(
                host: host,
                trustStore: trustStore,
                challengeState: challengeState
            )
        )
    }
}
