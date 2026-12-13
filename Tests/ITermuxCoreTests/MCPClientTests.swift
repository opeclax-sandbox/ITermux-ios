import XCTest
@testable import ITermuxCore

private actor MockMCPTransport: MCPTransport {
    private(set) var methods: [String] = []

    func send(method: String, params: MCPJSONValue?, id: Int) async throws -> MCPJSONValue {
        methods.append(method)
        switch method {
        case "initialize":
            return .object([
                "serverInfo": .object(["name": .string("mock-server"), "version": .string("1.0.0")]),
                "protocolVersion": .string("2025-11-25"),
                "capabilities": .object(["tools": .object([:])])
            ])
        case "tools/list":
            return .object([
                "tools": .array([
                    .object([
                        "name": .string("echo"),
                        "description": .string("Echo text"),
                        "inputSchema": .object(["type": .string("object")])
                    ])
                ])
            ])
        case "tools/call":
            return .object([
                "content": .array([.object(["type": .string("text"), "text": .string("ok")])]),
                "isError": .bool(false)
            ])
        case "ping":
            return .object([:])
        default:
            throw MCPTransportError.invalidResponse
        }
    }

    func notify(method: String, params: MCPJSONValue?) async throws {
        methods.append(method)
    }

    func recordedMethods() -> [String] { methods }
}

final class MCPClientTests: XCTestCase {
    func testInitializeDiscoversAndCallsTool() async throws {
        let transport = MockMCPTransport()
        let client = MCPClient(transport: transport)

        let server = try await client.connect()
        XCTAssertEqual(server.name, "mock-server")

        let tools = try await client.discoverTools()
        XCTAssertEqual(tools.map(\.name), ["echo"])

        let result = try await client.callTool(name: "echo", arguments: ["text": .string("hello")])
        XCTAssertEqual(result.isError, false)

        try await client.ping()
        let methods = await transport.recordedMethods()
        XCTAssertEqual(methods, ["initialize", "notifications/initialized", "tools/list", "tools/call", "ping"])
    }

    func testConnectionManagerLifecycle() async {
        let manager = MCPConnectionManager()
        let client = MCPClient(transport: MockMCPTransport())
        await manager.register(client, for: "mock")
        let registeredIDs = await manager.connectedServerIDs
        XCTAssertEqual(registeredIDs, ["mock"])
        await manager.disconnect(serverID: "mock")
        let remainingIDs = await manager.connectedServerIDs
        XCTAssertTrue(remainingIDs.isEmpty)
    }
}
