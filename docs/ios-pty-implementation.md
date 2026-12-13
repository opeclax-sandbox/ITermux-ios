# iOS-compatible SSH PTY implementation path

## Finding

Citadel 0.12.1's convenience methods `withPTY` and `withTTY` are annotated `@available(macOS 15.0, *)`. They cannot be called by this iOS 17+ app. This is a platform availability restriction in Citadel's convenience API, not a restriction in the SSH protocol or in NIOSSH.

The pinned NIOSSH dependency exposes the lower-level primitives needed for an iOS implementation:

1. Open a TCP `Channel` with SwiftNIO's `ClientBootstrap` / `NIOPosix`.
2. Authenticate Citadel on that already-open channel using its public `SSHClient.connect(on:authenticationMethod:hostKeyValidator:)` overload. This keeps the existing Citadel password authentication and ITermux host-key validator.
3. Retain the parent TCP channel. Retrieve the `NIOSSHHandler` from its public NIO channel pipeline.
4. Open a child `.session` channel using `NIOSSHHandler.createChannel`.
5. Send `SSHChannelRequestEvent.PseudoTerminalRequest` with terminal type, columns, rows and `SSHTerminalModes`; wait for the server's channel-success response.
6. Send `SSHChannelRequestEvent.ShellRequest`; wait for acceptance before reporting the PTY ready.
7. Consume `SSHChannelData` from a child-channel inbound handler and forward raw bytes to SwiftTerm. Send user input as channel data.
8. Send `SSHChannelRequestEvent.WindowChangeRequest` when the terminal view changes size.
9. Close the child channel on disconnect, cancellation or transport failure; close the parent SSH client separately.

## Safety and implementation gates

- Do not use Citadel `withTTY` or `withPTY` from the iOS target.
- Do not use an exec request as a substitute for an interactive PTY.
- Do not report the session ready until both PTY and shell requests have been accepted by the server.
- Keep the host-key callback fail-closed. Unknown or changed fingerprints must remain blocked until the user explicitly confirms the displayed fingerprint.
- PTY channel creation, request acknowledgements, byte streaming, resize, cancellation and reconnect still require implementation and CI coverage before this is marked complete.

## Real-world validation still required

- An SSH server with password authentication and PTY enabled (for example OpenSSH with `PermitTTY yes`).
- Verify fingerprint on a trusted out-of-band channel before first trust.
- Exercise interactive shell, ANSI control sequences, resize, Ctrl-C, disconnect and reconnect.
- Test SFTP listing and transfers against the same server, including permission-denied and interrupted-transfer cases.
- Run the signed app on a physical iPhone; simulator CI cannot validate iOS keyboard, touch selection, clipboard or device Keychain behavior.
