# MCP Integration Core

## Scope

The MCP client core is an optional remote-tool integration layer. It does not replace the local command interpreter, terminal renderer, SSH PTY runtime, or SFTP adapter.

## Current implementation

- JSON-RPC 2.0 request/notification envelopes.
- MCP Streamable HTTP POST transport.
- JSON and finite Server-Sent Events response parsing.
- Request/response ID validation.
- Initialize handshake and protocol-version negotiation.
- Protocol-version header is sent only after initialization.
- Optional server session ID propagation and DELETE session termination.
- Tool discovery through `tools/list`, including cursor pagination.
- Tool execution through `tools/call`.
- Connection manager with per-server clients and disconnect cleanup.
- HTTPS-only remote endpoints; localhost is permitted for development.
- Mock transport tests for initialization, tool discovery/call, ping, version mismatch, and connection lifecycle.

## Protocol and security rules

1. Do not send credentials in endpoint URLs or query strings.
2. Remote endpoints must use HTTPS. Plain HTTP is permitted only for localhost development.
3. Authentication headers are supplied at connection time and must come from a secure credential provider; never hard-code tokens in source or commit them.
4. Validate the negotiated protocol version before sending `notifications/initialized`.
5. Match every JSON-RPC response ID to its originating request.
6. Keep tool execution separate from the interactive terminal PTY. MCP tool calls are request/response operations, not a persistent shell.
7. Treat tool schemas and tool output as untrusted data. Require user approval for destructive or privileged operations.
8. Keep filesystem tools confined to the ITermux workspace; reject path traversal and symlink escapes.

## Nova Terminal Command Agent

Registry reference: `co.civai.nova/terminal-command-agent`

Endpoint reference: `https://nova.civai.co/mcp/agents/terminal-command-agent`

The endpoint must be independently verified before enabling execution. An unauthenticated initialization probe from the development sandbox was blocked by Cloudflare with HTTP 403 Error 1010 (browser signature denied). The client must not retry that blocked request automatically. Provider-side access or an approved client identity is required before integration testing can continue.

Do not assume that a discovered tool name or schema is stable. After authorization is available, call `tools/list` and validate the exact tool schema before exposing any command action in SwiftUI.

## Not yet implemented

- OAuth 2.1 authorization-code flow with PKCE.
- Secure token refresh and Keychain-backed credential storage.
- Provider-specific Nova authentication.
- Real Nova tool discovery and Bash execution.
- Interactive PTY support through MCP (not a target; use SSH/PTY for interactive shells).
- End-to-end integration tests against a real MCP server.
- Full iOS Simulator build and physical-device validation.

## Verification status

The MCP sources and mock tests were compiled in an isolated Swift 6.2 package harness on Linux. The three MCP unit tests passed. This is not a substitute for the repository's complete Xcode/iOS build.

The GitHub Actions workflow for the feature branch has reported failure. The connector could retrieve job summaries but not the underlying job logs, so the CI failure cause remains unverified. Do not mark the feature branch as build-green until a successful GitHub Actions run and Xcode simulator build are available.
